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
local Theme = UIKit.Theme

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
	local function label(text, color, size, order)
		UIKit.Label({ Text = text, TextColor3 = color or Theme.Text, TextSize = size or 13, TextWrapped = true, LayoutOrder = order, Size = UDim2.new(1, 0, 0, (size or 13) + 4), AutomaticSize = Enum.AutomaticSize.Y, Parent = custom })
	end
	label(string.upper(def.Name), Theme.Accent, 18, 1)
	label(def.Description, Theme.Text, 13, 2)
	if def.MaxSpeed then
		label(`Speed {def.MaxSpeed} · Seats {def.Seats} · Armor {def.Health}`, Theme.TextDim, 12, 3)
	end
	if not owned or selected == "Wingsuit" then
		return
	end
	label("PAINT  (" .. Vehicles.PaintCost .. " CR)", Theme.TextDim, 12, 4)
	local swatches = Instance.new("Frame")
	swatches.BackgroundTransparency = 1
	swatches.Size = UDim2.new(1, 0, 0, 30)
	swatches.LayoutOrder = 5
	swatches.Parent = custom
	local sl = Instance.new("UIListLayout")
	sl.FillDirection = Enum.FillDirection.Horizontal
	sl.Padding = UDim.new(0, 4)
	sl.Parent = swatches
	for _, name in PAINT_ORDER do
		local b = Instance.new("TextButton")
		b.Text = ""
		b.BackgroundColor3 = Vehicles.Paints[name]
		b.Size = UDim2.fromOffset(26, 26)
		b.Parent = swatches
		UIKit.Corner(b, 13)
		UIKit.Stroke(b, if owned.Paint == name then Theme.Accent else Color3.new(0, 0, 0), if owned.Paint == name then 2.5 else 1, 0.2)
		b.Activated:Connect(function()
			ShopKit.Invoke("Vehicle", "Paint", selected, name, owned.Stripe)
		end)
	end
	label("STRIPES", Theme.TextDim, 12, 6)
	local stripes = Instance.new("Frame")
	stripes.BackgroundTransparency = 1
	stripes.Size = UDim2.new(1, 0, 0, 26)
	stripes.LayoutOrder = 7
	stripes.Parent = custom
	local st = Instance.new("UIListLayout")
	st.FillDirection = Enum.FillDirection.Horizontal
	st.Padding = UDim.new(0, 4)
	st.Parent = stripes
	for _, name in Vehicles.Stripes do
		local b = Instance.new("TextButton")
		b.Text = string.upper(name)
		b.FontFace = Theme.Mono
		b.TextSize = 10
		b.BackgroundColor3 = if owned.Stripe == name then Theme.Accent else Theme.PanelLight
		b.TextColor3 = if owned.Stripe == name then Theme.Panel else Theme.Text
		b.Size = UDim2.fromOffset(64, 24)
		b.Parent = stripes
		UIKit.Corner(b, 5)
		b.Activated:Connect(function()
			ShopKit.Invoke("Vehicle", "Paint", selected, owned.Paint, name)
		end)
	end
	local recall = Instance.new("TextButton")
	recall.Text = "RECALL ACTIVE VEHICLE"
	recall.FontFace = Theme.Mono
	recall.TextSize = 12
	recall.BackgroundColor3 = Theme.PanelLight
	recall.TextColor3 = Theme.Text
	recall.Size = UDim2.new(1, 0, 0, 28)
	recall.LayoutOrder = 8
	recall.Parent = custom
	UIKit.Corner(recall, 6)
	recall.Activated:Connect(function()
		ShopKit.Invoke("Vehicle", "Recall", "")
	end)
	label("In a vehicle: WASD / stick to drive, F flip, H horn. Jeep rear seat fires the mounted gun.", Theme.TextDim, 11, 9)
end

local function render()
	for _, c in grid:GetChildren() do
		if c:IsA("GuiButton") then
			c:Destroy()
		end
	end
	local owned = ClientData.Get("Vehicles") or {}
	for i, id in ORDER do
		local def = Vehicles.List[id]
		local mine = owned[id]
		ShopKit.Card(grid, {
			Id = id,
			Title = string.upper(def.Name),
			Subtitle = if def.Seats > 0 then `{def.Seats} seat(s) · {def.Terrain}` else "Gadget-vehicle",
			Rarity = def.Rarity,
			Model = previewModel(id, mine and mine.Paint, mine and mine.Stripe),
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
	renderCustom()
end

function GarageApp.Build(container: Frame)
	UIKit.Label({ Text = "GARAGE", FontFace = Theme.Display, TextSize = 20, TextColor3 = Theme.Accent, Position = UDim2.fromOffset(14, 8), Size = UDim2.new(0.5, 0, 0, 24), Parent = container })
	grid = ShopKit.Grid(container, Vector2.new(190, 160))
	grid.Position = UDim2.fromOffset(10, 40)
	grid.Size = UDim2.new(0.62, -10, 1, -50)
	custom = Instance.new("Frame")
	custom.BackgroundTransparency = 1
	custom.Position = UDim2.new(0.62, 10, 0, 40)
	custom.Size = UDim2.new(0.38, -24, 1, -50)
	custom.Parent = container
	render()
	ClientData.Changed:Connect(function(key)
		if key == "Vehicles" then
			render()
		end
	end)
end

return {
	Id = "Garage",
	Title = "Garage",
	Order = 5,
	Build = GarageApp.Build,
}
