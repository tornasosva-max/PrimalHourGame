-- CraftingApp (v94): the screen of the Crafting Station stall in the base (next to the Salvage
-- Trader). Turns the Scrap and materials you get from dinos, digs and supply drops into heals,
-- bombs, traps, turrets (Config.Loot.Recipes) and armour (Config.Loot.Armor).
--  * top: how much of each material you carry, with pictures
--  * tabs: KITS (consumables) and ARMOUR
--  * left: cards, right: the selected recipe with a tick or cross per material
-- You can look from anywhere, but crafting only works standing at the station (the server checks).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Loot = require(Shared.Config.Loot)
local Consumables = require(Shared.Config.Consumables)
local Items = require(Shared.Modules.Items)
local ArmorModels = require(Shared.Modules.ArmorModels)

local UI = script.Parent.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local UIKit = require(UI.UIKit)
local ShopKit = require(UI.ShopKit)
local Cartoon = require(UI.Cartoon)
local Theme = UIKit.Theme

local CraftingApp = {}

local GOOD = Color3.fromRGB(120, 230, 140)
local BAD = Color3.fromRGB(255, 120, 110)

-- the everyday materials shown in the strip (boss materials live in the Inventory)
local STRIP = { "Scrap", "Hide", "Bone", "Scales", "AncientResin", "ApexTooth" }
-- cartoon icon per material (others get a coloured gem)
local MAT_ICON = { Scrap = "Scrap", Bone = "Bone", AncientResin = "Amber" }
local SHORT = { Scrap = "Scrap", Hide = "Hide", Bone = "Bone", Scales = "Scales", AncientResin = "Resin", ApexTooth = "Apex Tooth" }

local strip: Frame
local grid: ScrollingFrame
local detail: ScrollingFrame
local statusPill: Frame
local statusText: TextLabel
local tab = "Kits"
local selected = { Kits = "Bandage", Armor = "HideVest" }
local atStation = false
local watch: RBXScriptConnection?

local function mats()
	return ClientData.Get("Materials") or {}
end

local function credits(): number
	return Players.LocalPlayer:GetAttribute("Credits") or 0
end

local function nearStation(): boolean
	local char = Players.LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return hrp ~= nil and Loot.NearStation(hrp.Position)
end

local function canAfford(cost): boolean
	local have = mats()
	for id, n in cost do
		if id == "Credits" then
			if credits() < n then
				return false
			end
		elseif (have[id] or 0) < n then
			return false
		end
	end
	return true
end

-- "3 Hide · 1 Scrap" in material order
local function costText(cost): string
	local parts = {}
	for _, mid in Loot.MaterialOrder do
		if cost[mid] then
			table.insert(parts, `{cost[mid]} {SHORT[mid] or Loot.Materials[mid].Name}`)
		end
	end
	if cost.Credits then
		table.insert(parts, `{cost.Credits} CR`)
	end
	return table.concat(parts, " · ")
end

local function materialIcon(parent: Instance, mid: string, size: number): GuiObject
	local icon = MAT_ICON[mid]
	if icon then
		return Cartoon.Icon(parent, icon, size)
	end
	local def = Loot.Materials[mid]
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(size, size)
	holder.Parent = parent
	local gem = Instance.new("Frame")
	gem.AnchorPoint = Vector2.new(0.5, 0.5)
	gem.Position = UDim2.fromScale(0.5, 0.5)
	gem.Size = UDim2.fromOffset(size * 0.62, size * 0.62)
	gem.Rotation = 45
	gem.BackgroundColor3 = def and def.Color or Theme.TextDim
	gem.Parent = holder
	UIKit.Corner(gem, 4)
	UIKit.Stroke(gem, Cartoon.INK, 2.5, 0)
	local shine = Instance.new("UIGradient")
	shine.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 150))
	shine.Rotation = -45
	shine.Parent = gem
	return holder
end

-- Status pill -------------------------------------------------------------------------------------------

local function refreshStatus()
	if not statusPill then
		return
	end
	statusPill.BackgroundColor3 = if atStation then Color3.fromRGB(60, 170, 80) else Color3.fromRGB(225, 130, 40)
	statusText.Text = if atStation then "AT THE CRAFTING STATION ✓" else "WALK TO THE CRAFTING STATION TO CRAFT"
end

-- Materials strip ---------------------------------------------------------------------------------------

local function renderStrip()
	for _, c in strip:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local have = mats()
	for i, mid in STRIP do
		local def = Loot.Materials[mid]
		local n = have[mid] or 0
		-- v141: glossy clay chips (faded when you have none)
		local chip = Cartoon.Card(strip, Color3.fromRGB(86, 67, 57), {
			Name = mid,
			LayoutOrder = i,
			Size = UDim2.fromOffset(128, 42),
			SliceScale = 0.2,
			ImageTransparency = if n > 0 then 0 else 0.35,
		})
		local icon = materialIcon(chip, mid, 32)
		icon.Position = UDim2.fromOffset(5, 5)
		Cartoon.Text(chip, "x" .. n, 17, { TextColor3 = if n > 0 then Color3.new(1, 1, 1) else Color3.fromRGB(190, 175, 160), Position = UDim2.fromOffset(42, 3), Size = UDim2.new(1, -46, 0, 20) })
		Cartoon.BodyText(chip, def.Name, 10, { TextColor3 = Color3.fromRGB(225, 205, 185), TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(42, 23), Size = UDim2.new(1, -46, 0, 14) })
	end
end

-- Recipe detail ---------------------------------------------------------------------------------------

local function renderDetail()
	detail:ClearAllChildren()
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = detail
	local order = 0
	local function line(text: string, color: Color3?, size: number?, font: Font?)
		order += 1
		local s = size or 13
		return UIKit.Label({ Text = text, TextSize = s, FontFace = font or Theme.MonoRegular, TextColor3 = color or Cartoon.CREAM, TextStrokeColor3 = Cartoon.INK, TextStrokeTransparency = if s >= 15 then 0 else 1, TextWrapped = true, LayoutOrder = order, Size = UDim2.new(1, -4, 0, s + 3), AutomaticSize = Enum.AutomaticSize.Y, Parent = detail })
	end
	local function costRow(mid: string, need: number)
		order += 1
		local have = if mid == "Credits" then credits() else (mats()[mid] or 0)
		local ok = have >= need
		-- v141: each cost is a little dark bar, green when you have enough
		local row = Instance.new("Frame")
		row.BackgroundColor3 = if ok then Color3.fromRGB(46, 70, 40) else Color3.fromRGB(58, 45, 40)
		row.LayoutOrder = order
		row.Size = UDim2.new(1, -6, 0, 32)
		row.Parent = detail
		UIKit.Corner(row, 9)
		UIKit.Stroke(row, Cartoon.INK, 2, 0)
		if mid ~= "Credits" then
			local ic = materialIcon(row, mid, 26)
			ic.Position = UDim2.fromOffset(4, 3)
		else
			Cartoon.Icon(row, "Coin", 24, { Position = UDim2.fromOffset(5, 4) })
		end
		local name = if mid == "Credits" then "Credits" else Loot.Materials[mid].Name
		Cartoon.Text(row, `{name}`, 13, { Position = UDim2.fromOffset(36, 0), Size = UDim2.new(1, -116, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd })
		Cartoon.Text(row, `{if ok then "✓" else "X"} {have}/{need}`, 15, { TextColor3 = if ok then GOOD else BAD, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(1, -84, 0, 0), Size = UDim2.fromOffset(76, 32) })
	end

	local id = selected[tab]
	if tab == "Kits" then
		local r = Loot.Recipes[id]
		local item = Consumables[id]
		if not r or not item then
			return
		end
		line(string.upper(item.Name), (Items.RarityColors[item.Rarity or "Common"] or Theme.Accent):Lerp(Color3.new(1, 1, 1), 0.25), 21, Theme.Title)
		line(`Makes {r.Gives or 1}  ·  you carry {(ClientData.Get("Consumables") or {})[id] or 0}/{item.MaxStack}`, GOOD, 13, Theme.Mono)
		if item.Description then
			line(item.Description, Theme.TextDim, 12)
		end
		line("YOU NEED", Color3.fromRGB(255, 214, 110), 17, Theme.Title)
		for _, mid in Loot.MaterialOrder do
			if r.Cost[mid] then
				costRow(mid, r.Cost[mid])
			end
		end
	else
		local def = Loot.Armor[id]
		if not def then
			return
		end
		line(string.upper(def.Name), (Items.RarityColors[def.Rarity or "Common"] or Theme.Accent):Lerp(Color3.new(1, 1, 1), 0.25), 21, Theme.Title)
		local dr = if def.DR > 0 then `   -{math.floor(def.DR * 100 + 0.5)}% damage taken` else ""
		line(`+{def.HP} MAX HP{dr}`, GOOD, 13, Theme.Mono)
		line(def.Desc, Theme.TextDim, 12)
		line("YOU NEED", Color3.fromRGB(255, 214, 110), 17, Theme.Title)
		for _, mid in Loot.MaterialOrder do
			if def.Cost[mid] then
				costRow(mid, def.Cost[mid])
			end
		end
		if def.Cost.Credits then
			costRow("Credits", def.Cost.Credits)
		end
	end
	if not atStation then
		line("Crafting happens at the Crafting Station in the base, across the runway from the Salvage Trader.", Color3.fromRGB(255, 180, 90), 12)
	end
end

-- Cards ---------------------------------------------------------------------------------------------

local function select(id: string)
	selected[tab] = id
	renderDetail()
end

local function renderGrid()
	ShopKit.BeginCards(grid) -- v145: cards update in place, the list keeps its scroll spot
	if tab == "Kits" then
		local carried = ClientData.Get("Consumables") or {}
		for i, id in Loot.RecipeOrder do
			local r = Loot.Recipes[id]
			local item = Consumables[id]
			if not r or not item then
				continue
			end
			local have = carried[id] or 0
			local full = have >= (item.MaxStack or 99)
			local afford = canAfford(r.Cost)
			local text = if full then "POUCH FULL" elseif not afford then "NEED MATERIALS" elseif not atStation then "GO TO STATION" else `CRAFT  x{r.Gives or 1}`
			ShopKit.Card(grid, {
				Id = id,
				Title = string.upper(item.Name),
				Subtitle = costText(r.Cost),
				Rarity = item.Rarity,
				Model = function() return ShopKit.ItemModel(id) end,
				ButtonText = text,
				ButtonEnabled = afford and not full and atStation,
				Owned = have > 0,
				LayoutOrder = i,
				OnClick = function()
					if ShopKit.Invoke("Craft", "Kit", id).Ok then
						pcall(function()
							require(Controllers.SfxController).Fx("ArmorEquip")
						end)
					end
				end,
				OnSelect = function()
					select(id)
				end,
			})
		end
	else
		local a = ClientData.Get("Armor") or { Owned = {}, Equipped = "" }
		local equipped = a.Equipped or ""
		for i, id in Loot.ArmorOrder do
			local def = Loot.Armor[id]
			local owned = a.Owned and a.Owned[id]
			local text, enabled, onClick
			if owned and equipped == id then
				text, enabled = "WEARING (TAKE OFF)", true
				onClick = function()
					ShopKit.Invoke("Craft", "Unequip", id)
				end
			elseif owned then
				text, enabled = "WEAR", true
				onClick = function()
					ShopKit.Invoke("Craft", "Equip", id)
				end
			else
				local afford = canAfford(def.Cost)
				text = if not afford then "NEED MATERIALS" elseif not atStation then "GO TO STATION" else "CRAFT"
				enabled = afford and atStation
				onClick = function()
					ShopKit.Invoke("Craft", "Craft", id)
				end
			end
			ShopKit.Card(grid, {
				Id = id,
				Title = string.upper(def.Name),
				Subtitle = `+{def.HP} HP · {def.Tier} armour`,
				Rarity = def.Rarity,
				Model = function() return ArmorModels.Build(id) end,
				ButtonText = text,
				ButtonEnabled = enabled,
				Owned = owned == true,
				LayoutOrder = i,
				OnClick = onClick,
				OnSelect = function()
					select(id)
				end,
			})
		end
	end
	ShopKit.EndCards(grid)
end

local function renderAll()
	if not grid then
		return
	end
	refreshStatus()
	renderStrip()
	renderGrid()
	renderDetail()
end

function CraftingApp.Build(container: Frame)
	Cartoon.TitleText(container, "CRAFTING STATION", 24, { TextColor3 = Cartoon.Colors.Crafting:Lerp(Color3.new(1, 1, 1), 0.45), Position = UDim2.fromOffset(14, 6), Size = UDim2.new(0.45, 0, 0, 28) })

	statusPill = Instance.new("Frame")
	statusPill.AnchorPoint = Vector2.new(1, 0)
	statusPill.Position = UDim2.new(1, -14, 0, 6)
	statusPill.Size = UDim2.fromOffset(330, 26)
	statusPill.Parent = container
	UIKit.Corner(statusPill, 13)
	UIKit.Stroke(statusPill, Cartoon.INK, 2, 0)
	statusText = UIKit.Label({ Text = "", FontFace = Theme.Display, TextSize = 13, TextColor3 = Color3.new(1, 1, 1), TextStrokeColor3 = Cartoon.INK, TextStrokeTransparency = 0, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = statusPill })

	strip = Instance.new("Frame")
	strip.BackgroundTransparency = 1
	strip.Position = UDim2.fromOffset(14, 38)
	strip.Size = UDim2.new(1, -28, 0, 40)
	strip.Parent = container
	local sl = Instance.new("UIListLayout")
	sl.FillDirection = Enum.FillDirection.Horizontal
	sl.SortOrder = Enum.SortOrder.LayoutOrder
	sl.Padding = UDim.new(0, 6)
	sl.Parent = strip

	local _, selectTab = Cartoon.TabRow(container, {
		{ "Kits", "HEALS & BOMBS", "Consumables" },
		{ "Armor", "ARMOUR", "Armor" },
	}, function(id)
		tab = id
		if grid then
			grid.CanvasPosition = Vector2.zero
			renderGrid()
			renderDetail()
		end
	end, { Position = UDim2.fromOffset(16, 86), Width = 230, Height = 36 })

	grid = ShopKit.Grid(container, Vector2.new(160, 150))
	grid.Position = UDim2.fromOffset(10, 136)
	grid.Size = UDim2.new(0.64, -10, 1, -144)

	-- v141: the recipe sits on a glossy clay card
	local box = Cartoon.Card(container, Color3.fromRGB(86, 67, 57), { Name = "RecipeCard", Position = UDim2.new(0.64, 4, 0, 136), Size = UDim2.new(0.36, -16, 1, -144), SliceScale = 0.35 })
	detail = Instance.new("ScrollingFrame")
	detail.BackgroundTransparency = 1
	detail.BorderSizePixel = 0
	detail.ScrollBarThickness = 4
	detail.ScrollBarImageColor3 = Color3.fromRGB(255, 205, 80)
	detail.AutomaticCanvasSize = Enum.AutomaticSize.Y
	detail.CanvasSize = UDim2.new()
	detail.Position = UDim2.fromOffset(12, 12)
	detail.Size = UDim2.new(1, -20, 1, -24)
	detail.Parent = box

	atStation = nearStation()
	selectTab(tab)
	renderAll()
	ClientData.Changed:Connect(function(key)
		-- v145: redraw only while on screen (OnOpen catches up)
		if (key == "Materials" or key == "Armor" or key == "Consumables") and require(UI.Tablet).Showing("Crafting") then
			renderAll()
		end
	end)
end

function CraftingApp.OnOpen()
	atStation = nearStation()
	renderAll()
	-- walking up to / away from the station flips the buttons live
	if watch then
		watch:Disconnect()
	end
	local t = 0
	watch = RunService.Heartbeat:Connect(function(dt)
		t += dt
		if t < 0.5 then
			return
		end
		t = 0
		local now = nearStation()
		if now ~= atStation then
			atStation = now
			renderAll()
		end
	end)
end

function CraftingApp.OnClose()
	if watch then
		watch:Disconnect()
		watch = nil
	end
end

return {
	Id = "Crafting",
	Title = "Crafting",
	Order = 4.6,
	Build = CraftingApp.Build,
	OnOpen = CraftingApp.OnOpen,
	OnClose = CraftingApp.OnClose,
}
