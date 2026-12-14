-- GarageApp: buy vehicles, deploy / recall them, and customise paint + stripes.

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
local Theme = UIKit.Theme
local CLAY = Color3.fromRGB(86, 67, 57)
local GOLD_TEXT = Color3.fromRGB(255, 214, 110)

local GarageApp = {}

local ORDER = { "MudRunner", "SwampAirboat", "Wingsuit", "RangerJeep", "HaulerTruck" }
local PAINT_ORDER = { "Olive", "Sand", "Rust", "Arctic", "Midnight", "Safety", "Jungle", "Crimson" }

local grid: ScrollingFrame
local custom: Frame
local selected = "MudRunner"

local function fmt(n: number): string
	local s = tostring(math.floor(n))
	return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

local function previewModel(id: string, paint: string?, stripe: string?): Model?
	if id == "Wingsuit" then
		return ShopKit.ItemModel("Wingsuit") -- v128: the suit spread out (ItemModels)
	end
	return VehicleBuilder.Build(id, paint, stripe)
end

local function renderCustom()
	custom:ClearAllChildren()
	local owned = (ClientData.Get("Vehicles") or {})[selected]
	local def = Vehicles.List[selected]
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = custom
	local function label(text, color, size, order, font)
		local s = size or 13
		UIKit.Label({ Text = text, TextColor3 = color or Cartoon.CREAM, FontFace = font or Theme.Mono, TextSize = s, TextWrapped = true, TextStrokeColor3 = UIKit.INK, TextStrokeTransparency = if s >= 15 then 0 else 1, LayoutOrder = order, Size = UDim2.new(1, 0, 0, s + 4), AutomaticSize = Enum.AutomaticSize.Y, Parent = custom })
	end
	label(string.upper(def.Name), GOLD_TEXT, 22, 1, Theme.Title)
	label(def.Description, Cartoon.CREAM, 15, 2)
	if def.MaxSpeed then
		label(`Speed {def.MaxSpeed} · Seats {def.Seats} · Armor {def.Health}`, Color3.fromRGB(225, 205, 185), 13, 3)
	end
	if not owned or selected == "Wingsuit" then
		return
	end
	label("PAINT  (" .. Vehicles.PaintCost .. " CR)", GOLD_TEXT, 16, 4, Theme.Title)
	-- v141: glossy round paint blobs (white ring = the one on now) and chunky stripe chips
	local swatches = Instance.new("Frame")
	swatches.BackgroundTransparency = 1
	swatches.Size = UDim2.new(1, 0, 0, 34)
	swatches.LayoutOrder = 5
	swatches.Parent = custom
	local sl = Instance.new("UIListLayout")
	sl.FillDirection = Enum.FillDirection.Horizontal
	sl.VerticalAlignment = Enum.VerticalAlignment.Center
	sl.Padding = UDim.new(0, 5)
	sl.Parent = swatches
	for _, name in PAINT_ORDER do
		local on = owned.Paint == name
		local b = Instance.new("TextButton")
		b.Text = ""
		b.AutoButtonColor = false
		b.BackgroundColor3 = Vehicles.Paints[name]
		b.Size = UDim2.fromOffset(28, 28)
		b.Parent = swatches
		UIKit.Corner(b, 14)
		UIKit.Stroke(b, if on then Color3.new(1, 1, 1) else UIKit.INK, if on then 3.5 else 2.5, 0)
		local gloss = Instance.new("UIGradient")
		gloss.Rotation = 90
		gloss.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 170))
		gloss.Parent = b
		Cartoon.Bouncy(b, 1.15, 0.9)
		b.Activated:Connect(function()
			ShopKit.Invoke("Vehicle", "Paint", selected, name, owned.Stripe)
		end)
	end
	label("STRIPES", GOLD_TEXT, 16, 6, Theme.Title)
	local stripes = Instance.new("Frame")
	stripes.BackgroundTransparency = 1
	stripes.Size = UDim2.new(1, 0, 0, 30)
	stripes.LayoutOrder = 7
	stripes.Parent = custom
	local st = Instance.new("UIListLayout")
	st.FillDirection = Enum.FillDirection.Horizontal
	st.Padding = UDim.new(0, 5)
	st.Parent = stripes
	for _, name in Vehicles.Stripes do
		local on = owned.Stripe == name
		local b = Cartoon.Card(stripes, if on then Color3.fromRGB(255, 186, 50) else Color3.fromRGB(120, 100, 90), { Name = name, Size = UDim2.fromOffset(64, 28), SliceScale = 0.16 }, true) :: any
		Cartoon.Bouncy(b, 1.08, 0.94)
		Cartoon.Text(b, string.upper(name), 11, { TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), TextScaled = true })
		b.Activated:Connect(function()
			ShopKit.Invoke("Vehicle", "Paint", selected, owned.Paint, name)
		end)
	end
	local recall = Cartoon.GlossButton({
		Parent = custom,
		Name = "Recall",
		Text = "RECALL ACTIVE VEHICLE",
		Color = Cartoon.BLUE,
		Size = UDim2.new(1, 0, 0, 38),
		TextSize = 14,
		LayoutOrder = 8,
	})
	recall.Activated:Connect(function()
		ShopKit.Invoke("Vehicle", "Recall", "")
	end)
	label("In a vehicle: WASD / stick to drive, F flip, H horn. Jeep rear seat fires the mounted gun.", Color3.fromRGB(215, 195, 175), 11, 9)
end

local function render()
	ShopKit.BeginCards(grid) -- v145: cards update in place, the list keeps its scroll spot
	local owned = ClientData.Get("Vehicles") or {}
	for i, id in ORDER do
		local def = Vehicles.List[id]
		local mine = owned[id]
		ShopKit.Card(grid, {
			Id = id,
			Title = string.upper(def.Name),
			Subtitle = if def.Seats > 0 then `{def.Seats} seat(s) · {def.Terrain}` else "Gadget-vehicle",
			Rarity = def.Rarity,
			Model = function() return previewModel(id, mine and mine.Paint, mine and mine.Stripe) end,
			Key = if mine then `{mine.Paint or ""}/{mine.Stripe or ""}` else "",
			Owned = mine ~= nil,
			LayoutOrder = i,
			ButtonText = if mine then (if id == "Wingsuit" then "EQUIPPED" else "DEPLOY") else `BUY  {fmt(def.Cost)} CR`,
			ButtonEnabled = not (mine and id == "Wingsuit"),
			OnClick = function()
				if mine then
					ShopKit.Invoke("Vehicle", "Deploy", id)
				else
					ShopKit.Invoke("Vehicle", "Buy", id)
				end
			end,
			OnSelect = function()
				selected = id
				renderCustom()
			end,
		})
	end
	ShopKit.EndCards(grid)
	renderCustom()
end

function GarageApp.Build(container: Frame)
	UIKit.Label({ Text = "GARAGE", FontFace = Theme.Title, TextSize = 24, TextColor3 = Color3.fromRGB(255, 214, 110), TextStrokeColor3 = UIKit.INK, TextStrokeTransparency = 0, Position = UDim2.fromOffset(14, 6), Size = UDim2.new(0.5, 0, 0, 24), Parent = container })
	grid = ShopKit.Grid(container, Vector2.new(190, 160))
	grid.Position = UDim2.fromOffset(10, 40)
	grid.Size = UDim2.new(0.62, -10, 1, -50)
	-- v141: the paint shop sits on a glossy clay card
	local customCard = Cartoon.Card(container, CLAY, { Name = "CustomCard", Position = UDim2.new(0.62, 4, 0, 40), Size = UDim2.new(0.38, -16, 1, -50), SliceScale = 0.35 })
	custom = Instance.new("Frame")
	custom.BackgroundTransparency = 1
	custom.Position = UDim2.fromOffset(14, 12)
	custom.Size = UDim2.new(1, -28, 1, -24)
	custom.Parent = customCard
	render()
	ClientData.Changed:Connect(function(key)
		if key == "Vehicles" and require(UI.Tablet).Showing("Garage") then -- (v145: only while on screen)
			render()
		end
	end)
end

return {
	Id = "Garage",
	Title = "Garage",
	Order = 5,
	Build = GarageApp.Build,
	OnOpen = function()
		if grid then
			render()
		end
	end,
}
