-- CargoUI: the "cargo bag" readout (Amber + fossils you're carrying, not banked yet) and the
-- trader window you get at a camp or the outpost's Salvage Trader.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local WorldConfig = require(Shared.Config.World)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local State = require(Controllers.State)
local UIKit = require(UI.UIKit)
local ShopKit = require(UI.ShopKit)
local Theme = UIKit.Theme

local player = Players.LocalPlayer

local CargoUI = {}

local gui: ScreenGui
local pill: Frame
local pillText: TextLabel
local window: Frame?

local function cargo()
	return {
		Amber = player:GetAttribute("CargoAmber") or 0,
		Fossils = player:GetAttribute("CargoFossils") or 0,
		Shards = player:GetAttribute("CargoShards") or 0,
		Value = player:GetAttribute("CargoValue") or 0,
	}
end

local barFill: Frame
local barText: TextLabel
local fossilText: TextLabel
local pillBase = 1
local function refreshPill()
	local c = cargo()
	local capA = player:GetAttribute("PackAmber") or 40
	local capF = player:GetAttribute("PackFossils") or 2
	local k = math.clamp(c.Amber / math.max(1, capA), 0, 1)
	local full = c.Amber >= capA or c.Fossils >= capF
	pill.Visible = true
	barFill.Size = UDim2.fromScale(k, 1)
	barFill.BackgroundColor3 = if full then Color3.fromRGB(230, 70, 60) elseif k > 0.75 then Color3.fromRGB(255, 190, 60) else Color3.fromRGB(255, 150, 30)
	barText.Text = `{c.Amber} / {capA}`
	local extra = `{c.Fossils} / {capF} fossils`
	if c.Value > 0 then
		extra ..= `  ·  ~{c.Value} CR`
	end
	fossilText.Text = if full then (if pillBase < 1 then "FULL! GO SELL" else "BAG FULL! SELL AT A TRADER") else extra
	fossilText.TextColor3 = if full then Color3.fromRGB(255, 150, 140) else Color3.new(1, 1, 1)
	-- little bump around the pill's own size (v112: it used to snap phones back to full size)
	local scale = pill:FindFirstChildOfClass("UIScale") :: UIScale
	scale.Scale = pillBase * 1.06
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = pillBase }):Play()
end
local function closeWindow()
	if window then
		window:Destroy()
		window = nil
		State.SetMouseFree("Trader", false)
	end
end

local function button(parent: Instance, text: string, y: number, color: Color3, onClick)
	local b = Instance.new("TextButton")
	b.FontFace = Theme.Mono
	b.TextSize = 13
	b.Text = text
	b.BackgroundColor3 = color
	b.TextColor3 = if color == Theme.Accent then Theme.Panel else Theme.Text
	b.Position = UDim2.new(0, 16, 0, y)
	b.Size = UDim2.new(1, -32, 0, 34)
	b.Parent = parent
	UIKit.Corner(b, 6)
	b.Activated:Connect(onClick)
	return b
end

function CargoUI.OpenTrader()
	closeWindow()
	local c = cargo()
	local w = UIKit.Panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(380, 262), Parent = gui })
	window = w
	UIKit.Stroke(w, Theme.Accent, 2, 0)
	State.SetMouseFree("Trader", true)
	UIKit.Label({ Text = "SALVAGE TRADER", FontFace = Theme.Display, TextSize = 20, TextColor3 = Theme.Accent, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 10), Size = UDim2.new(1, 0, 0, 24), Parent = w })
	local fossilCr = c.Value - c.Amber * WorldConfig.Cargo.AmberSellPrice
	local lines = {
		`Fossils: {c.Fossils}   →  {fossilCr} CR`,
		`Amber: {c.Amber}   →  {c.Amber} Amber  or  {c.Amber * WorldConfig.Cargo.AmberSellPrice} CR`,
		`Fossil Shards: {c.Shards}`,
	}
	for i, line in lines do
		UIKit.Label({ Text = line, TextSize = 13, Position = UDim2.fromOffset(18, 40 + (i - 1) * 22), Size = UDim2.new(1, -36, 0, 18), Parent = w })
	end
	local empty = c.Amber <= 0 and c.Fossils <= 0 and c.Shards <= 0
	if empty then
		UIKit.Label({ Text = "Your bag is empty. Dig fossils, mine Amber and loot dinos out in the valley, then bring it back here.", TextSize = 11, TextWrapped = true, TextColor3 = Theme.TextDim, Position = UDim2.fromOffset(18, 112), Size = UDim2.new(1, -36, 0, 34), Parent = w })
	else
		button(w, "CASH IN  (fossils → CR, keep the Amber)", 112, Theme.Accent, function()
			local res = ShopKit.Invoke("Trader", "CashIn")
			if res.Ok then
				closeWindow()
			end
		end)
		button(w, "SELL EVERYTHING FOR CREDITS", 154, Color3.fromRGB(70, 110, 60), function()
			local res = ShopKit.Invoke("Trader", "SellAll")
			if res.Ok then
				closeWindow()
			end
		end)
	end
	button(w, "LEAVE", 212, Color3.fromRGB(60, 62, 56), closeWindow)
end

function CargoUI.Init()
	-- the satchel you dropped when you died isn't yours to take back: hide its prompt for you
	-- (local change; other players still see it and can loot it)
	local me = game:GetService("Players").LocalPlayer.UserId
	local function hideOwn(inst: Instance)
		if inst:IsA("ProximityPrompt") and inst:GetAttribute("OwnerId") == me then
			inst.Enabled = false
		end
	end
	workspace.DescendantAdded:Connect(function(d)
		if d:IsA("ProximityPrompt") then
			task.defer(hideOwn, d)
		end
	end)
	for _, d in workspace:GetDescendants() do
		hideOwn(d)
	end

	gui = Instance.new("ScreenGui")
	gui.Name = "PH_Cargo"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 40
	gui.Parent = player:WaitForChild("PlayerGui")

	-- v104: a leather-brown slab with a backpack medallion, an amber row (amber picture + bar) and
	-- a fossil row (fossil picture + count).
	local Cartoon = require(UI.Cartoon)
	local Icons = require(Shared.Config.Icons)
	pill = Instance.new("Frame")
	pill.Name = "BackpackPill"
	pill.BackgroundTransparency = 1
	pill.AnchorPoint = Vector2.new(1, 0)
	pill.Position = UDim2.new(1, -16, 0, 96)
	pill.Size = UDim2.fromOffset(250, 70)
	pill.Visible = false
	pill.Parent = gui
	local slab = Cartoon.Slab(pill, Color3.fromRGB(150, 95, 55), 0.42)
	slab.AnchorPoint = Vector2.new(1, 0.5)
	slab.Position = UDim2.new(1, 0, 0.5, 0)
	slab.Size = UDim2.new(1, -22, 1, -4)
	local medal = Cartoon.ItemMedal(pill, 60, Color3.fromRGB(150, 95, 55), "Backpack")
	medal.AnchorPoint = Vector2.new(0, 0.5)
	medal.Position = UDim2.new(0, -6, 0.5, 0)
	local function miniIcon(id: string, y: number)
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromOffset(22, 22)
		img.Position = UDim2.fromOffset(60, y)
		img.ZIndex = 4
		Icons.ItemImage(img, id)
		img.Parent = pill
		return img
	end
	local pillScale = Instance.new("UIScale")
	pillScale.Parent = pill
	local mobilePill = require(script.Parent.Parent.Controllers.Device).IsMobile()
	if mobilePill then
		-- phones: left side, right under the stats panel (clear of the action buttons on the right).
		-- v112: about half size (it took a third of a small phone's width); the rows get bigger
		-- numbers and no title below, so it stays readable when shrunk.
		pill.AnchorPoint = Vector2.new(0, 0)
		local function fit()
			local h = workspace.CurrentCamera.ViewportSize.Y
			pillBase = 0.56 * math.clamp(h / 340, 1, 1.6)
			pillScale.Scale = pillBase
		end
		fit()
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
		game:GetService("RunService").Heartbeat:Connect(function()
			local hud = player.PlayerGui:FindFirstChild("PH_HUD")
			local vitals = hud and hud:FindFirstChild("Root") and hud.Root:FindFirstChild("Vitals")
			local dino = player.PlayerGui:FindFirstChild("PH_DinoHUD")
			local anchor = if dino and dino.Enabled then dino:FindFirstChildWhichIsA("Frame") else vitals
			if anchor and anchor:IsA("GuiObject") then
				-- both guis measure from below the top bar, so the bottom edge maps straight across
				local bottom = anchor.AbsolutePosition.Y + anchor.AbsoluteSize.Y
				pill.Position = UDim2.fromOffset(8, bottom + 4)
			end
		end)
	end
	local pillTitle = Cartoon.Text(pill, "BACKPACK", 12, { TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 225, 180), Position = UDim2.fromOffset(62, 4), Size = UDim2.new(1, -74, 0, 14), ZIndex = 4 })
	local amberIcon = miniIcon("Amber", 19)
	local track = Instance.new("Frame")
	track.BackgroundColor3 = Cartoon.INK
	track.BackgroundTransparency = 0.15
	track.BorderSizePixel = 0
	track.Position = UDim2.fromOffset(86, 22)
	track.Size = UDim2.new(1, -98, 0, 16)
	track.ZIndex = 4
	track.Parent = pill
	UIKit.Corner(track, 8)
	barFill = Instance.new("Frame")
	barFill.BorderSizePixel = 0
	barFill.Size = UDim2.fromScale(0, 1)
	barFill.ZIndex = 5
	barFill.Parent = track
	UIKit.Corner(barFill, 8)
	barText = Cartoon.Text(track, "", 12, { TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 6 })
	local fossilIcon = miniIcon("Fossil", 43)
	fossilText = Cartoon.Text(pill, "", 12, { TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(88, 46), Size = UDim2.new(1, -100, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4 })
	if mobilePill then
		pillTitle.Visible = false
		amberIcon.Size = UDim2.fromOffset(26, 26)
		amberIcon.Position = UDim2.fromOffset(58, 6)
		track.Position = UDim2.fromOffset(88, 8)
		track.Size = UDim2.new(1, -98, 0, 22)
		barText.TextSize = 18
		fossilIcon.Size = UDim2.fromOffset(26, 26)
		fossilIcon.Position = UDim2.fromOffset(58, 38)
		fossilText.TextSize = 18
		fossilText.Position = UDim2.fromOffset(88, 38)
		fossilText.Size = UDim2.new(1, -96, 0, 26)
	end
	for _, attr in { "CargoAmber", "CargoFossils", "CargoShards", "PackAmber", "PackFossils" } do
		player:GetAttributeChangedSignal(attr):Connect(refreshPill)
	end	refreshPill()

	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		local node = prompt.Parent
		while node and node ~= workspace do
			if CollectionService:HasTag(node, "Trader") then
				CargoUI.OpenTrader()
				return
			end
			node = node.Parent
		end
	end)
	-- walk away and the window closes
	game:GetService("RunService").Heartbeat:Connect(function()
		if window and player:GetAttribute("InSafeZone") ~= true then
			closeWindow()
		end
	end)
end

return CargoUI
