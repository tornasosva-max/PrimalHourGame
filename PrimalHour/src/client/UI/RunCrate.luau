-- RunCrate (v180): the window of a storage crate. Left the crate, right your sack: tap a picture and it goes over to the
-- other side. Two big buttons move everything at once. The server owns both lists (Survival/Builds.Move).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Survival)
local Net = require(Shared.Modules.Net)
local RunGear = require(Shared.Modules.RunGear)
local RunItems = require(Shared.Modules.RunItems)
local Controllers = script.Parent.Parent.Controllers
local SfxController = require(Controllers.SfxController)
local State = require(Controllers.State)
local Plain = require(script.Parent.Plain)

local RunCrate = {}

local player = Players.LocalPlayer
local open: any = nil
local SLOT = Color3.fromRGB(52, 55, 70)

local function split(text: any): { string }
	return if type(text) == "string" and text ~= "" then string.split(text, ",") else {}
end

function RunCrate.Close()
	if open then
		open.Loop:Disconnect()
		open.Window.Frame:Destroy()
		open = nil
		State.SetMouseFree("Crate", false)
	end
end

local function send(into: boolean, kind: string?)
	Net.Get("Run"):FireServer("Move", open.Model, into, kind)
	SfxController.Fx(if into then "PlaceDown" else "Pickup", nil, 0.5, 1.1)
end

-- one side: same things lie on one tile, with their number
local function fill(side: any, list: { string }, holds: number, into: boolean)
	side.Count.Text = `{#list}/{holds}`
	side.Count.TextColor3 = if #list >= holds then Plain.RED else Plain.WHITE
	local key = table.concat(list, ",")
	if side.Key == key then
		return
	end
	side.Key = key
	for _, c in side.Grid:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local by, order = {}, {}
	for _, kind in list do
		if not by[kind] then
			by[kind] = 0
			table.insert(order, kind)
		end
		by[kind] += 1
	end
	for i, kind in order do
		local def = Config.Items[kind]
		if not def then
			continue
		end
		local b = Plain.Button(side.Grid, 9, SLOT, { LayoutOrder = i, BackgroundTransparency = 0.25 })
		if def.Gear or def.Star then
			Plain.Line(b, RunGear.Color(def), 2)
		end
		RunItems.Picture(b, kind, 48, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 1), ZIndex = 2 })
		Plain.Text(b, def.Name, 10, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 2, 1, -2), Size = UDim2.new(1, -4, 0, 12), TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 })
		if by[kind] > 1 then
			Plain.Text(b, `x{by[kind]}`, 14, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 2), Size = UDim2.fromOffset(34, 16), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4 })
		end
		b.Activated:Connect(function()
			if open then
				send(into, kind)
			end
		end)
	end
	side.Empty.Visible = #order == 0
end

local function makeSide(body: Instance, x: number, title: string, empty: string, all: string, color: Color3, into: boolean): any
	local f = Plain.Glass(body, 10, { Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(250, 236), BackgroundTransparency = 0.5 })
	Plain.Text(f, title, 16, { Position = UDim2.fromOffset(12, 6), Size = UDim2.fromOffset(150, 20), TextXAlignment = Enum.TextXAlignment.Left })
	local count = Plain.Text(f, "", 15, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 6), Size = UDim2.fromOffset(70, 20), TextXAlignment = Enum.TextXAlignment.Right })
	local grid = Instance.new("ScrollingFrame")
	grid.BackgroundTransparency, grid.BorderSizePixel = 1, 0
	grid.Position, grid.Size = UDim2.fromOffset(10, 32), UDim2.fromOffset(234, 150)
	grid.ScrollBarThickness = 4
	grid.CanvasSize = UDim2.new()
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.ScrollingDirection = Enum.ScrollingDirection.Y
	grid.Parent = f
	local g = Instance.new("UIGridLayout")
	g.CellSize = UDim2.fromOffset(70, 66)
	g.CellPadding = UDim2.fromOffset(6, 6)
	g.SortOrder = Enum.SortOrder.LayoutOrder
	g.Parent = grid
	local none = Plain.Text(f, empty, 14, { Position = UDim2.fromOffset(20, 80), Size = UDim2.new(1, -40, 0, 40), TextColor3 = Plain.GREY, TextWrapped = true })
	local b = Plain.Button(f, 9, color, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -20, 0, 38) })
	Plain.Text(b, all, 15, { Size = UDim2.fromScale(1, 1), ZIndex = 3 })
	b.Activated:Connect(function()
		if open then
			send(into, nil)
		end
	end)
	return { Grid = grid, Count = count, Empty = none, Key = "?" }
end

function RunCrate.Open(top: Instance, model: Model)
	RunCrate.Close()
	if typeof(model) ~= "Instance" or not model.Parent then
		return
	end
	local w = Plain.Window(top, "CRATE", 544, 304, RunCrate.Close)
	open = { Window = w, Model = model }
	State.SetMouseFree("Crate", true)
	local crate = makeSide(w.Body, 0, "In the crate", "Empty. Tap things in your sack!", "TAKE ALL", Plain.ORANGE, false)
	local sack = makeSide(w.Body, 262, "Your sack", "Your sack is empty.", "PUT ALL IN", Plain.GREEN, true)
	open.Loop = RunService.Heartbeat:Connect(function()
		local c = player.Character
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not model.Parent or not root or State.Downed or (root.Position - model:GetPivot().Position).Magnitude > 15 then
			RunCrate.Close()
			return
		end
		fill(crate, split(model:GetAttribute("Items")), model:GetAttribute("Holds") or 0, false)
		fill(sack, split(player:GetAttribute("Run_Sack")), player:GetAttribute("Run_Bag") or 5, true)
	end)
	SfxController.Fx("TabletOpen", nil, 0.5)
end

return RunCrate
