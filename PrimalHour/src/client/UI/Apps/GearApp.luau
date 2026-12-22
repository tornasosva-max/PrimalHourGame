-- GearApp: gadgets, heals & bombs, backpacks, and your weapons.
-- v110: equipping is ONE click. Every card has EQUIP (or "ON YOUR BAR") and it happens right away -
-- no slots to pick first, no SAVE button. The strip at the bottom shows your real gun bar with
-- pictures; click a gun there to take it off, or click a slot first to choose which one a new gun
-- replaces. Heals, bombs and gadgets go on the UTILITY bar by themselves (arrow next to the quick bar).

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
local Loadout = require(UI.Loadout)
local Theme = UIKit.Theme

local GearApp = {}

local GADGET_ORDER = { "FossilBrush", "MotionScanner", "ScentMask", "DinoCall", "NightVision", "GrappleHook" }
local CONSUMABLE_ORDER = { "Bandage", "MedSyringe", "Adrenaline", "MeatBait", "FernBundle", "SmokeBomb", "Flashbang", "TarGrenade", "TripwireSnare", "FencePost", "AutoTurret" }
local RANK = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6, Rebirth = 7 }

local grid: ScrollingFrame
local hint: TextLabel
local slotFrames: { any } = {}
local replaceSlot: number? = nil -- a gun-bar slot the player picked to swap into
local tab = "Weapons"
local busy = false

local render: () -> ()
local refreshStrip: () -> ()

local function run(fn: () -> ())
	if busy then
		return
	end
	busy = true
	fn()
	busy = false
	refreshStrip()
	render()
end

local function keyOf(slot: number): number
	return (slot - 1) % Items.BarSize + 1
end

render = function()
	if not grid then
		return
	end
	-- v145: cards update in place (no rebuild, the list keeps its scroll spot)
	ShopKit.BeginCards(grid)
	local data = ClientData.Data or {}
	if tab == "Gadgets" then
		for i, id in GADGET_ORDER do
			local def = Gadgets[id]
			local owned = (data.Gadgets or {})[id] == true
			local slot = owned and Loadout.SlotOf(id)
			ShopKit.Card(grid, {
				Id = id, Title = string.upper(def.Name), Subtitle = def.Description, Rarity = def.Rarity,
				Model = function() return ShopKit.ItemModel(id) end, Owned = owned, LayoutOrder = i,
				ButtonText = if not owned then `BUY  {def.Cost} CR` elseif def.Passive then "WORKS ON ITS OWN" elseif slot then `ON UTILITY BAR · KEY {keyOf(slot)}` else "EQUIP",
				ButtonEnabled = not owned or (not def.Passive and not slot),
				OnClick = function()
					if owned then
						run(function()
							Loadout.Equip(id)
						end)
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
			local slot = count > 0 and Loadout.SlotOf(id)
			ShopKit.Card(grid, {
				Id = id, Title = string.upper(def.Name),
				Subtitle = if slot then `Carrying {count}/{def.MaxStack} · on utility bar, key {keyOf(slot)}` else `Carrying {count}/{def.MaxStack}`,
				Rarity = def.Rarity, Model = function() return ShopKit.ItemModel(id) end, Owned = count > 0, LayoutOrder = i,
				ButtonText = if count < def.MaxStack then `BUY 1  {def.Cost} CR` else "FULL",
				ButtonEnabled = count < def.MaxStack,
				OnClick = function()
					ShopKit.Invoke("Shop", "BuyConsumable", id, 1)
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
				Model = function() return BackpackBuilder.Build(id) end, Owned = has, LayoutOrder = i,
				ButtonText = if wearing == id then "WEARING" elseif has then "WEAR" else `BUY  {def.Cost} CR`,
				ButtonEnabled = wearing ~= id,
				OnClick = function()
					ShopKit.Invoke("Shop", if has then "EquipBackpack" else "BuyBackpack", id)
				end,
			})
		end
	else -- Weapons: every gun you own, best first, one-click EQUIP
		local list = {}
		for id in data.Weapons or {} do
			local info = Items.Get(id)
			if info then
				table.insert(list, info)
			end
		end
		table.sort(list, function(a, b)
			local ra, rb = RANK[a.Def.Rarity] or 0, RANK[b.Def.Rarity] or 0
			if ra ~= rb then
				return ra > rb
			end
			return a.Def.Name < b.Def.Name
		end)
		for i, info in list do
			local id = info.Id
			local slot = Loadout.SlotOf(id)
			ShopKit.Card(grid, {
				Id = id, Title = string.upper(info.Def.Name), Subtitle = info.Def.Category, Rarity = info.Def.Rarity,
				Model = function() return ShopKit.ItemModel(id) end, Owned = true, LayoutOrder = i,
				ButtonText = if slot then `ON YOUR BAR · KEY {slot}` elseif replaceSlot then `SWAP INTO SLOT {replaceSlot}` else "EQUIP",
				ButtonEnabled = slot == nil,
				OnClick = function()
					run(function()
						Loadout.Equip(id, { Replace = replaceSlot })
						replaceSlot = nil
					end)
				end,
			})
		end
	end
	ShopKit.EndCards(grid)
end

-- The gun-bar strip ------------------------------------------------------------------------------------

refreshStrip = function()
	local bar = ClientData.Get("Hotbar") or {}
	for i, s in slotFrames do
		local id = bar[i] or ""
		local info = Items.Get(id)
		if s.Id ~= id then
			s.Id = id
			if s.Preview then
				s.Preview:Destroy()
				s.Preview = nil
			end
			if info then
				s.Preview = ShopKit.Preview(s.Art, ShopKit.ItemModel(id), 0.8)
				s.Preview.ZIndex = 3
			end
		end
		s.Name.Text = if info then info.Def.Name else "EMPTY"
		s.Name.TextColor3 = if info then (Items.RarityColors[info.Def.Rarity] or Theme.Text):Lerp(Color3.new(1, 1, 1), 0.3) else Theme.TextDim
		s.Remove.Visible = info ~= nil
		local picked = replaceSlot == i
		s.Stroke.Color = if picked then Color3.fromRGB(255, 210, 60) else UIKit.INK
		s.Stroke.Thickness = if picked then 3.5 else 2.5
	end
	if hint then
		hint.Text = if replaceSlot then `Now press SWAP on a gun above to put it in slot {replaceSlot}.`
			else "Press EQUIP on a gun to put it on your bar. Click a slot to choose which one it replaces."
	end
end

function GearApp.Build(container: Frame)
	UIKit.Label({ Text = "GEAR", FontFace = Theme.Title, TextSize = 24, TextColor3 = Color3.fromRGB(255, 214, 110), TextStrokeColor3 = UIKit.INK, TextStrokeTransparency = 0, Position = UDim2.fromOffset(14, 6), Size = UDim2.new(0.5, 0, 0, 24), Parent = container })

	local Cartoon = require(UI.Cartoon)
	local _, selectTab = Cartoon.TabRow(container, {
		{ "Weapons", "MY GUNS", "Weapons" },
		{ "Gadgets", "GADGETS", "Gadgets" },
		{ "Consumables", "HEALS & BOMBS", "Consumables" },
		{ "Backpacks", "BACKPACKS", "Backpacks" },
	}, function(id)
		if tab ~= id and grid then
			grid.CanvasPosition = Vector2.zero -- a new tab starts at the top
		end
		tab = id
		render()
	end, { Position = UDim2.fromOffset(16, 38), Width = 168, Height = 36 })

	grid = ShopKit.Grid(container, Vector2.new(160, 150))
	grid.Position = UDim2.fromOffset(10, 90)
	grid.Size = UDim2.new(1, -20, 1, -212)

	-- the gun bar, as pictures
	-- v141: the gun bar sits on a glossy clay card
	local strip = Cartoon.Card(container, Color3.fromRGB(107, 59, 38), {
		Name = "GunBar",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 10, 1, -10),
		Size = UDim2.new(1, -20, 0, 110),
		SliceScale = 0.3,
	})
	Cartoon.TitleText(strip, "YOUR GUN BAR", 17, { TextColor3 = Color3.fromRGB(160, 235, 120), Position = UDim2.fromOffset(14, 6), Size = UDim2.fromOffset(170, 22) })
	hint = Cartoon.BodyText(strip, "", 12, { TextColor3 = Color3.fromRGB(230, 210, 190), TextWrapped = false, Position = UDim2.fromOffset(180, 8), Size = UDim2.new(1, -194, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd })
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromOffset(12, 30)
	row.Size = UDim2.new(1, -24, 0, 72)
	row.Parent = strip
	local rl = Instance.new("UIListLayout")
	rl.FillDirection = Enum.FillDirection.Horizontal
	rl.Padding = UDim.new(0, 8)
	rl.Parent = row
	for i = 1, Items.BarSize do
		local b = Instance.new("TextButton")
		b.Text = ""
		b.AutoButtonColor = false
		b.BackgroundColor3 = Color3.fromRGB(64, 35, 23)
		b.Size = UDim2.fromOffset(118, 72)
		b.LayoutOrder = i
		b.Parent = row
		UIKit.Corner(b, 10)
		local stroke = UIKit.Stroke(b, UIKit.INK, 2.5, 0)
		local slotGrad = Instance.new("UIGradient")
		slotGrad.Rotation = 90
		slotGrad.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(168, 141, 129))
		slotGrad.Parent = b
		Cartoon.Bouncy(b, 1.05, 0.95)
		local art = Instance.new("Frame")
		art.BackgroundTransparency = 1
		art.Position = UDim2.fromOffset(4, 4)
		art.Size = UDim2.new(1, -8, 1, -24)
		art.Parent = b
		local key = Cartoon.Text(b, tostring(i), 14, { TextXAlignment = Enum.TextXAlignment.Center,
			BackgroundTransparency = 0, BackgroundColor3 = Cartoon.GREEN, Position = UDim2.fromOffset(5, 5), Size = UDim2.fromOffset(22, 22), ZIndex = 4 })
		UIKit.Corner(key, 11)
		UIKit.Stroke(key, UIKit.INK, 2, 0)
		local name = Cartoon.Text(b, "", 11, { TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd,
			AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 4, 1, -3), Size = UDim2.new(1, -8, 0, 16), ZIndex = 4 })
		local remove = Instance.new("TextButton")
		remove.Text = ""
		remove.AutoButtonColor = false
		remove.BackgroundColor3 = Cartoon.RED
		remove.AnchorPoint = Vector2.new(1, 0)
		remove.Position = UDim2.new(1, -4, 0, 4)
		remove.Size = UDim2.fromOffset(24, 24)
		remove.ZIndex = 5
		remove.Parent = b
		UIKit.Corner(remove, 12)
		UIKit.Stroke(remove, UIKit.INK, 2, 0)
		Cartoon.Icon(remove, "Close", 14, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 6 })
		Cartoon.Bouncy(remove, 1.15, 0.9)
		local s = { Art = art, Name = name, Remove = remove, Stroke = stroke, Id = nil, Preview = nil }
		slotFrames[i] = s
		remove.Activated:Connect(function()
			local id = (ClientData.Get("Hotbar") or {})[i]
			if id and id ~= "" then
				run(function()
					Loadout.Remove(id)
				end)
			end
		end)
		b.Activated:Connect(function()
			replaceSlot = if replaceSlot == i then nil else i
			if tab ~= "Weapons" then
				selectTab("Weapons")
			end
			refreshStrip()
			render()
		end)
	end

	selectTab(tab)
	refreshStrip()
	ClientData.Changed:Connect(function(key)
		-- v145: nothing is redrawn while the app is closed (OnOpen redraws); equipping a gun from the
		-- hotbar used to rebuild every card here in the background
		if not require(UI.Tablet).Showing("Gear") then
			return
		end
		if key == "Hotbar" or key == "UtilityBar" then
			refreshStrip()
			render()
		elseif key == "Gadgets" or key == "Consumables" or key == "Weapons" or key == "Backpacks" or key == "Backpack" then
			render()
		end
	end)
end

function GearApp.OnOpen()
	replaceSlot = nil
	if #slotFrames > 0 then
		refreshStrip()
		render()
	end
end

return {
	Id = "Gear",
	Title = "Gear",
	Order = 4,
	Build = GearApp.Build,
	OnOpen = GearApp.OnOpen,
}
