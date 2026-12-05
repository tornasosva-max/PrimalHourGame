-- GearApp: gadgets and consumables, plus the quick-bar loadout editor.
-- Loadout: click a slot (1–5), then click an owned item to put it there; Save.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Gadgets = require(Shared.Config.Gadgets)
local Consumables = require(Shared.Config.Consumables)
local Items = require(Shared.Modules.Items)
local Backpacks = require(Shared.Config.Backpacks)
local BackpackBuilder = require(Shared.Modules.BackpackBuilder)

local UI = script.Parent.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local UIKit = require(UI.UIKit)
local ShopKit = require(UI.ShopKit)
local Theme = UIKit.Theme

local GearApp = {}

local GADGET_ORDER = { "Pickaxe", "FossilBrush", "MotionScanner", "ScentMask", "DinoCall", "NightVision", "GrappleHook" }
local CONSUMABLE_ORDER = { "Bandage", "MedSyringe", "Adrenaline", "MeatBait", "FernBundle", "SmokeBomb", "Flashbang", "TarGrenade", "TripwireSnare", "FencePost", "AutoTurret" }

local grid: ScrollingFrame
local slotButtons: { TextButton } = {}
local pending: { string } = { "", "", "", "", "" }
local activeSlot = 1
local tab = "Gadgets"

local function loadPending()
	local hotbar = ClientData.Get("Hotbar") or {}
	for i = 1, 5 do
		pending[i] = hotbar[i] or ""
	end
end

local function refreshSlots()
	for i, b in slotButtons do
		local info = Items.Get(pending[i])
		b.Text = `{i}\n{if info then (info.Def.Short or info.Def.Name) else "—"}`
		b.BackgroundColor3 = if i == activeSlot then Theme.Accent else Theme.PanelLight
		b.TextColor3 = if i == activeSlot then Theme.Panel else Theme.Text
	end
end

local function assign(id: string)
	-- an item can only sit in one slot
	for i = 1, 5 do
		if pending[i] == id then
			pending[i] = ""
		end
	end
	pending[activeSlot] = id
	activeSlot = activeSlot % 5 + 1
	refreshSlots()
end

local function render()
	for _, c in grid:GetChildren() do
		if c:IsA("GuiButton") then
			c:Destroy()
		end
	end
	local data = ClientData.Data or {}
	if tab == "Gadgets" then
		for i, id in GADGET_ORDER do
			local def = Gadgets[id]
			local owned = (data.Gadgets or {})[id] == true
			ShopKit.Card(grid, {
				Id = id, Title = string.upper(def.Name), Subtitle = def.Description, Rarity = def.Rarity,
				Model = ShopKit.ItemModel(id), Owned = owned, LayoutOrder = i,
				ButtonText = if owned then (if def.Passive then "OWNED (PASSIVE)" else "PUT IN SLOT " .. activeSlot) else `BUY  {def.Cost} CR`,
				ButtonEnabled = not (owned and def.Passive),
				OnClick = function()
					if owned then
						assign(id)
					else
						ShopKit.Invoke("Shop", "BuyGadget", id)
					end
				end,
			})
		end
	elseif tab == "Consumables" then
		for i, id in CONSUMABLE_ORDER do
			local def = Consumables[id]
			local count = (data.Consumables or {})[id] or 0
			ShopKit.Card(grid, {
				Id = id, Title = string.upper(def.Name), Subtitle = `Carrying {count}/{def.MaxStack}`, Rarity = def.Rarity,
				Model = ShopKit.ItemModel(id), Owned = count > 0, LayoutOrder = i,
				ButtonText = `BUY 1  {def.Cost} CR`,
				ButtonEnabled = count < def.MaxStack,
				OnClick = function()
					ShopKit.Invoke("Shop", "BuyConsumable", id, 1)
				end,
				OnSelect = function()
					if count > 0 then
						assign(id)
					end
				end,
			})
		end
	elseif tab == "Backpacks" then
		local owned = data.Backpacks or { FieldSatchel = true }
		local wearing = data.Backpack or "FieldSatchel"
		for i, id in Backpacks.Order do
			local def = Backpacks.List[id]
			local has = owned[id] == true
			ShopKit.Card(grid, {
				Id = id, Title = string.upper(def.Name), Subtitle = `{def.Amber} Amber · {def.Fossils} fossils`, Rarity = def.Rarity,
				Model = BackpackBuilder.Build(id), Owned = has, LayoutOrder = i,
				ButtonText = if wearing == id then "WEARING" elseif has then "WEAR" else `BUY  {def.Cost} CR`,
				ButtonEnabled = wearing ~= id,
				OnClick = function()
					ShopKit.Invoke("Shop", if has then "EquipBackpack" else "BuyBackpack", id)
				end,
			})
		end
	else -- Weapons tab: just for slotting owned weapons
		local i = 0
		for id in data.Weapons or {} do
			i += 1
			local info = Items.Get(id)
			ShopKit.Card(grid, {
				Id = id, Title = string.upper(info.Def.Name), Subtitle = info.Def.Category, Rarity = info.Def.Rarity,
				Model = ShopKit.ItemModel(id), Owned = true, LayoutOrder = i,
				ButtonText = "PUT IN SLOT " .. activeSlot,
				OnClick = function()
					assign(id)
				end,
			})
		end
	end
end

function GearApp.Build(container: Frame)
	UIKit.Label({ Text = "GEAR & LOADOUT", FontFace = Theme.Display, TextSize = 20, TextColor3 = Theme.Accent, Position = UDim2.fromOffset(14, 8), Size = UDim2.new(0.5, 0, 0, 24), Parent = container })

	-- tabs
	local tabs = Instance.new("Frame")
	tabs.BackgroundTransparency = 1
	tabs.Position = UDim2.fromOffset(14, 38)
	tabs.Size = UDim2.new(1, -28, 0, 26)
	tabs.Parent = container
	local tl = Instance.new("UIListLayout")
	tl.FillDirection = Enum.FillDirection.Horizontal
	tl.Padding = UDim.new(0, 6)
	tl.Parent = tabs
	local tabButtons = {}
	for _, name in { "Weapons", "Gadgets", "Consumables", "Backpacks" } do
		local b = Instance.new("TextButton")
		b.Text = string.upper(name)
		b.FontFace = Theme.Mono
		b.TextSize = 12
		b.Size = UDim2.fromOffset(130, 26)
		b.Parent = tabs
		UIKit.Corner(b, 6)
		tabButtons[name] = b
		b.Activated:Connect(function()
			tab = name
			for n, tb in tabButtons do
				tb.BackgroundColor3 = if n == tab then Theme.Accent else Theme.PanelLight
				tb.TextColor3 = if n == tab then Theme.Panel else Theme.Text
			end
			render()
		end)
	end
	for n, tb in tabButtons do
		tb.BackgroundColor3 = if n == tab then Theme.Accent else Theme.PanelLight
		tb.TextColor3 = if n == tab then Theme.Panel else Theme.Text
	end

	grid = ShopKit.Grid(container, Vector2.new(160, 150))
	grid.Position = UDim2.fromOffset(10, 72)
	grid.Size = UDim2.new(1, -20, 1, -150)

	-- loadout bar
	local bar = Instance.new("Frame")
	bar.BackgroundTransparency = 1
	bar.AnchorPoint = Vector2.new(0, 1)
	bar.Position = UDim2.new(0, 14, 1, -10)
	bar.Size = UDim2.new(1, -28, 0, 62)
	bar.Parent = container
	local bl = Instance.new("UIListLayout")
	bl.FillDirection = Enum.FillDirection.Horizontal
	bl.Padding = UDim.new(0, 8)
	bl.VerticalAlignment = Enum.VerticalAlignment.Center
	bl.Parent = bar
	UIKit.Label({ Text = "QUICK BAR", TextSize = 12, TextColor3 = Theme.TextDim, Size = UDim2.fromOffset(80, 20), Parent = bar })
	for i = 1, 5 do
		local b = Instance.new("TextButton")
		b.FontFace = Theme.Mono
		b.TextSize = 12
		b.Size = UDim2.fromOffset(84, 52)
		b.Parent = bar
		UIKit.Corner(b, 6)
		b.Activated:Connect(function()
			activeSlot = i
			refreshSlots()
			render()
		end)
		slotButtons[i] = b
	end
	local clear = Instance.new("TextButton")
	clear.Text = "CLEAR SLOT"
	clear.FontFace = Theme.Mono
	clear.TextSize = 12
	clear.BackgroundColor3 = Theme.PanelLight
	clear.TextColor3 = Theme.Text
	clear.Size = UDim2.fromOffset(100, 40)
	clear.Parent = bar
	UIKit.Corner(clear, 6)
	clear.Activated:Connect(function()
		pending[activeSlot] = ""
		refreshSlots()
	end)
	local save = Instance.new("TextButton")
	save.Text = "SAVE LOADOUT"
	save.FontFace = Theme.Mono
	save.TextSize = 12
	save.BackgroundColor3 = Theme.Accent
	save.TextColor3 = Theme.Panel
	save.Size = UDim2.fromOffset(120, 40)
	save.Parent = bar
	UIKit.Corner(save, 6)
	save.Activated:Connect(function()
		ShopKit.Invoke("Shop", "SetHotbar", nil, pending)
	end)

	loadPending()
	refreshSlots()
	render()
	ClientData.Changed:Connect(function(key)
		if key == "Hotbar" then
			loadPending()
			refreshSlots()
		elseif key == "Gadgets" or key == "Consumables" or key == "Weapons" or key == "Backpacks" or key == "Backpack" then
			render()
		end
	end)
end

function GearApp.OnOpen()
	loadPending()
	if #slotButtons > 0 then
		refreshSlots()
	end
end

return {
	Id = "Gear",
	Title = "Gear",
	Order = 4,
	Build = GearApp.Build,
	OnOpen = GearApp.OnOpen,
}
