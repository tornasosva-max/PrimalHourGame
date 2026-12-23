-- GarageApp (rebuilt v161 "pictures first"): big picture tiles of every ride, and one panel that says what
-- the picked one does (FAST / TOUGH bars, seats, land or water) with ONE button: BUY IT!, DRIVE IT! or
-- the thing that's missing. Under a ride you own: tap a colour or a stripe to paint it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Vehicles = require(Shared.Config.Vehicles)
local VehicleBuilder = require(Shared.Modules.VehicleBuilder)

local UI = script.Parent.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local UIKit = require(UI.UIKit)
local ShopKit = require(UI.ShopKit)
local Cartoon = require(UI.Cartoon)
local PicKit = require(UI.PicKit)

local player = Players.LocalPlayer

local GarageApp = {}

local ORDER = { "MudRunner", "Wingsuit", "SwampAirboat", "RangerJeep", "HaulerTruck" }
local PAINT_ORDER = { "Olive", "Sand", "Rust", "Arctic", "Midnight", "Safety", "Jungle", "Crimson" }
local GOES = { Land = { "Map", "LAND" }, Water = { "Map", "WATER + LAND" }, Air = { "Rocket", "SKY" } }
-- one short line each
local BLURB = {
	MudRunner = "A super fast dirt bike!",
	Wingsuit = "Jump off a cliff, then press JUMP again to fly!",
	SwampAirboat = "Zooms on water! Drive into floating TREASURE for coins!",
	RangerJeep = "Bring 3 friends! It has a big gun on the back.",
	HaulerTruck = "Smashes dinos! Catch one next to it: +25% coins.",
}

local list: any
local panel: any
local paint: Frame
local selected: string? = nil

local function ownedOf(id: string): any
	return (ClientData.Get("Vehicles") or {})[id]
end

local function modelOf(id: string): () -> Model?
	return function()
		if id == "Wingsuit" then
			return ShopKit.ItemModel("Wingsuit")
		end
		local mine = ownedOf(id)
		return VehicleBuilder.Build(id, mine and mine.Paint, mine and mine.Stripe)
	end
end

local function styleKey(id: string): string
	local mine = ownedOf(id)
	return if mine then `{mine.Paint or ""}/{mine.Stripe or ""}` else ""
end

-- the paint shop under the panel (only for a ride you own)
local function drawPaint(id: string, mine: any)
	for _, c in paint:GetChildren() do
		c:Destroy()
	end
	local card = Cartoon.Card(paint, PicKit.CLAY, { Name = "PaintCard", Size = UDim2.fromScale(1, 1), SliceScale = 0.35, Studs = "Top" })
	Cartoon.TitleText(card, "PAINT IT!", 22, { TextColor3 = Color3.fromRGB(255, 222, 130), Position = UDim2.fromOffset(14, 10), Size = UDim2.fromOffset(130, 26), ZIndex = 3 })
	PicKit.Pic(card, "Credits", 24, { Position = UDim2.new(1, -74, 0, 11), ZIndex = 3 })
	Cartoon.Text(card, tostring(Vehicles.PaintCost), 18, { Position = UDim2.new(1, -47, 0, 11), Size = UDim2.fromOffset(40, 24), ZIndex = 3 })
	for i, name in PAINT_ORDER do
		local on = mine.Paint == name
		local b = Instance.new("TextButton")
		b.Name = name
		b.Text = ""
		b.AutoButtonColor = false
		b.BackgroundColor3 = Vehicles.Paints[name]
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = UDim2.fromOffset(28 + (i - 1) * 33, 59)
		b.Size = UDim2.fromOffset(29, 29)
		b.ZIndex = 3
		b.Parent = card
		UIKit.Corner(b, 9)
		UIKit.Stroke(b, if on then Color3.new(1, 1, 1) else UIKit.INK, if on then 3.5 else 2.5, 0)
		if on then
			Cartoon.Icon(b, "Check", 20, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 4 })
		end
		Cartoon.Bouncy(b, 1.15, 0.9)
		b.Activated:Connect(function()
			if not on then
				ShopKit.Invoke("Vehicle", "Paint", id, name, mine.Stripe)
			end
		end)
	end
	for i, name in Vehicles.Stripes do
		local on = mine.Stripe == name
		local b = Cartoon.Card(card, if on then Color3.fromRGB(255, 186, 50) else Color3.fromRGB(59, 76, 177), { Name = name, Position = UDim2.fromOffset(12 + (i - 1) * 67, 84), Size = UDim2.fromOffset(63, 34), SliceScale = 0.18, ZIndex = 3 }, true) :: any
		Cartoon.Bouncy(b, 1.08, 0.94)
		Cartoon.Text(b, if name == "None" then "PLAIN" else string.upper(name), 13, { TextScaled = true, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(5, 7), Size = UDim2.new(1, -10, 1, -15), ZIndex = 4 })
		b.Activated:Connect(function()
			if not on then
				ShopKit.Invoke("Vehicle", "Paint", id, mine.Paint, name)
			end
		end)
	end
end

local function show(id: string)
	selected = id -- (stay on it after buying)
	local def = Vehicles.List[id]
	local mine = ownedOf(id)
	local lock = ShopKit.LockedUntil(id)
	local needs, button, button2
	if mine then
		if id == "Wingsuit" then
			button = { Text = "ALWAYS ON!", Icon = "Check", Color = PicKit.GO }
		else
			button = { Text = "DRIVE IT!", Icon = "Garage", Color = PicKit.GO, Shine = true, OnTap = function()
				if ShopKit.Invoke("Vehicle", "Deploy", id).Ok then
					require(UI.Tablet).Close()
				end
			end }
			button2 = { Text = "PUT MY RIDE AWAY", Icon = "Close", Color = PicKit.OFF, OnTap = function()
				ShopKit.Invoke("Vehicle", "Recall", "")
			end }
		end
	else
		local canPay, missing
		local cost = { Credits = def.Cost }
		needs, canPay, missing = PicKit.Cost(cost)
		if lock then
			button = { Text = `LEVEL {lock}`, Icon = "Lock", Color = PicKit.OFF }
		else
			local function buy()
				if ShopKit.Invoke("Vehicle", "Buy", id).Ok then
					PicKit.Yay({ Title = string.upper(def.Name) .. "!", Sub = if id == "Wingsuit" then "Jump off a cliff to fly!" else "It's yours! Go drive it!", Model = modelOf(id), Color = PicKit.Rarity(def.Rarity) })
				end
			end
			if canPay then
				button = { Text = "BUY IT!", Pic = "Credits", Color = PicKit.GO, Shine = true, OnTap = buy }
			else
				button = PicKit.FindButton(missing :: string, cost[missing])
				button2 = PicKit.TopUp(needs, buy)
			end
		end
	end
	local canPaint = mine ~= nil and id ~= "Wingsuit"
	paint.Visible = canPaint
	panel:SetHeight(if canPaint then 358 else 496)
	if canPaint then
		drawPaint(id, mine)
	end
	local facts = { GOES[def.Terrain] or GOES.Land }
	if def.Seats > 0 then
		table.insert(facts, 1, { "Garage", `{def.Seats} SEAT{if def.Seats == 1 then "" else "S"}` })
	end
	panel:Show({
		Key = id .. styleKey(id), Name = string.upper(def.Name), Color = PicKit.Rarity(def.Rarity), Model = modelOf(id),
		Tag = if mine then "YOURS" else nil, TagColor = Cartoon.GREEN,
		Facts = facts,
		Bars = if def.Health
			then { { "Lightning", "FAST", def.MaxSpeed / 115, Color3.fromRGB(80, 190, 255) }, { "Armor", "TOUGH", def.Health / 1400, Cartoon.GREEN } }
			else { { "Lightning", "FAST", def.MaxSpeed / 115, Color3.fromRGB(80, 190, 255) } },
		Need = needs, NeedTitle = "IT COSTS",
		Note = if canPaint then nil else BLURB[id],
		Button = button, Button2 = button2,
	})
end

local function render()
	if not list then
		return
	end
	local coins = player:GetAttribute("Credits") or 0
	local groups: { [string]: { string } } = { Mine = {}, Ready = {}, Save = {}, Later = {} }
	for _, id in ORDER do
		local g = if ownedOf(id) then "Mine" elseif ShopKit.LockedUntil(id) then "Later" elseif coins >= Vehicles.List[id].Cost then "Ready" else "Save"
		table.insert(groups[g], id)
	end
	local first = groups.Mine[1] or groups.Ready[1] or groups.Save[1] or groups.Later[1]
	list:Begin()
	for _, s in { { "Mine", "YOURS: TAP TO DRIVE", PicKit.MINE, "Garage" }, { "Ready", "BUY NOW!", PicKit.GO, "Check" }, { "Save", "SAVE UP COINS", PicKit.FIND, "Coin" }, { "Later", "LATER", PicKit.OFF, "Lock" } } do
		list:Section(s[1], s[2], s[3], s[4])
		for _, id in groups[s[1]] do
			local def = Vehicles.List[id]
			list:Tile({
				Id = id, Name = string.upper(def.Name), Color = PicKit.Rarity(def.Rarity), Model = modelOf(id), Key = styleKey(id),
				Look = if s[1] == "Save" then "Plain" else s[1],
				Level = if s[1] == "Later" then ShopKit.LockedUntil(id) else nil,
				Price = if s[1] == "Mine" then nil else { "Credits", PicKit.Num(def.Cost), coins >= def.Cost },
				OnTap = function()
					selected = id
					list:Select(id)
					show(id)
				end,
			})
		end
	end
	list:End()
	local id = selected or first
	if id then
		list:Select(id)
		show(id)
	end
end

function GarageApp.Build(container: Frame)
	list = PicKit.List(container, { Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -316, 1, -14), Cell = Vector2.new(222, 160) })
	panel = PicKit.Panel(container, { Position = UDim2.new(1, -298, 0, 12), Width = 288, Height = 496 })
	paint = Instance.new("Frame")
	paint.Name = "Paint"
	paint.BackgroundTransparency = 1
	paint.Position = UDim2.new(1, -298, 0, 378)
	paint.Size = UDim2.fromOffset(288, 130)
	paint.Visible = false
	paint.Parent = container
	render()
	local function refresh()
		if require(UI.Tablet).Showing("Garage") then -- (v145: only while on screen)
			render()
		end
	end
	ClientData.Changed:Connect(function(key)
		if key == "Vehicles" then
			refresh()
		end
	end)
	for _, a in { "Credits", "ExplorerLevel" } do
		player:GetAttributeChangedSignal(a):Connect(refresh)
	end
end

return {
	Id = "Garage",
	Title = "Garage",
	Order = 5,
	Build = GarageApp.Build,
	OnOpen = function()
		render()
	end,
}
