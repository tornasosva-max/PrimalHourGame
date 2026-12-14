-- InventoryApp (v92): crafting materials (dino kills, fossils, amber, night bosses) and armour.
-- Left: material stash + the selected armour's recipe. Right: armour cards to craft / equip.
-- The server (LootService, "Craft" remote) checks everything.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Loot = require(Shared.Config.Loot)
local NightBosses = require(Shared.Config.NightBosses)
local Items = require(Shared.Modules.Items)
local ArmorModels = require(Shared.Modules.ArmorModels)

local UI = script.Parent.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local UIKit = require(UI.UIKit)
local ShopKit = require(UI.ShopKit)
local Cartoon = require(UI.Cartoon)
local Theme = UIKit.Theme

local InventoryApp = {}

local matGrid: ScrollingFrame
local armorGrid: ScrollingFrame
local recipe: Frame
local equippedLabel: TextLabel
local selected = "HideVest"

local function fmt(n: number): string
	local s = tostring(math.floor(n))
	return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

local function rarityColor(r: string?): Color3
	return Items.RarityColors[r or "Common"] or Theme.TextDim
end

local function mats()
	return ClientData.Get("Materials") or {}
end

local function armor()
	return ClientData.Get("Armor") or { Owned = {}, Equipped = "" }
end

local function credits(): number
	return Players.LocalPlayer:GetAttribute("Credits") or 0
end

-- HP and DR as they work for you right now (v139: rebirth armour grows with your Explorer Level)
local function armorStats(def): (number, number)
	if def.Rebirth then
		return require(Shared.Config.Rebirth).Armor(def, Players.LocalPlayer:GetAttribute("ExplorerLevel") or 1)
	end
	return def.HP, def.DR
end

local function canAfford(def): boolean
	local have = mats()
	for id, n in def.Cost do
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

-- Materials --------------------------------------------------------------------------------------------

local function materialTile(id: string, order: number)
	local def = Loot.Materials[id]
	local count = mats()[id] or 0
	local color = rarityColor(def.Rarity)
	local have = count > 0
	-- v141: a glossy card in the material's rarity colour (faded grey while you have none)
	local tile = Cartoon.Card(matGrid, if have then color:Lerp(Color3.fromRGB(60, 45, 40), 0.45) else Color3.fromRGB(96, 86, 80), {
		Name = id,
		LayoutOrder = order,
		SliceScale = 0.22,
		ImageTransparency = if have then 0 else 0.2,
	})
	-- gem icon: rotated square with the material colour, a shine and an ink outline
	local gem = Instance.new("Frame")
	gem.AnchorPoint = Vector2.new(0.5, 0.5)
	gem.Position = UDim2.new(0.5, 0, 0, 30)
	gem.Size = UDim2.fromOffset(28, 28)
	gem.Rotation = 45
	gem.BackgroundColor3 = def.Color
	gem.BackgroundTransparency = if have then 0 else 0.5
	gem.ZIndex = 2
	gem.Parent = tile
	UIKit.Corner(gem, 6)
	UIKit.Stroke(gem, UIKit.INK, 2, if have then 0 else 0.4)
	local shine = Instance.new("UIGradient")
	shine.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 150))
	shine.Rotation = -45
	shine.Parent = gem
	Cartoon.Text(tile, "x" .. count, 14, {
		TextColor3 = if have then Color3.new(1, 1, 1) else Color3.fromRGB(210, 200, 190),
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -6, 0, 4),
		Size = UDim2.fromOffset(40, 16),
		ZIndex = 3,
	})
	local nameLabel = Cartoon.Text(tile, def.Name, 11, {
		TextScaled = true,
		TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.6),
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.new(0, 4, 1, -31),
		Size = UDim2.new(1, -8, 0, 13),
		ZIndex = 3,
	})
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 11
	cap.MinTextSize = 7
	cap.Parent = nameLabel
	local source = if def.Boss and NightBosses.List[def.Boss] then NightBosses.List[def.Boss].DisplayName else def.Rarity
	Cartoon.BodyText(tile, source, 10, {
		TextColor3 = Color3.fromRGB(240, 226, 210),
		TextWrapped = false,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.new(0, 4, 1, -17),
		Size = UDim2.new(1, -8, 0, 12),
		ZIndex = 3,
	})
end

local shownCounts: { [string]: number } = {}
local function renderMaterials()
	-- v145: only tiles whose count changed are rebuilt (the list keeps its scroll spot)
	local keep = matGrid.CanvasPosition
	local have = mats()
	for i, id in Loot.MaterialOrder do
		local n = have[id] or 0
		local tile = matGrid:FindFirstChild(id)
		if not tile or shownCounts[id] ~= n then
			if tile then
				tile:Destroy()
			end
			materialTile(id, i)
			shownCounts[id] = n
		end
	end
	matGrid.CanvasPosition = keep
end

-- Recipe panel -------------------------------------------------------------------------------------------

local function renderRecipe()
	recipe:ClearAllChildren()
	local def = Loot.Armor[selected]
	if not def then
		return
	end
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 3)
	layout.Parent = recipe
	local order = 0
	local function line(text: string, color: Color3?, size: number?, font: Font?)
		order += 1
		return UIKit.Label({ Text = text, TextSize = size or 12, FontFace = font or Theme.MonoRegular, TextColor3 = color or Theme.Text, TextWrapped = true, LayoutOrder = order, Size = UDim2.new(1, 0, 0, (size or 12) + 3), AutomaticSize = Enum.AutomaticSize.Y, Parent = recipe })
	end
	local head = line(string.upper(def.Name), rarityColor(def.Rarity):Lerp(Color3.new(1, 1, 1), 0.3), 19, Theme.Title or Theme.Display)
	head.TextStrokeColor3 = UIKit.INK
	head.TextStrokeTransparency = 0
	local hp, drv = armorStats(def)
	local dr = if drv > 0 then `   -{math.floor(drv * 100 + 0.5)}% damage taken` else ""
	line(`+{hp} MAX HP{dr}`, Color3.fromRGB(120, 230, 140), 13, Theme.Mono)
	line(def.Desc, Theme.TextDim)
	if def.Rebirth then
		local Rebirth = require(Shared.Config.Rebirth)
		local power = math.floor(Rebirth.PowerAt(Players.LocalPlayer:GetAttribute("ExplorerLevel") or 1) * 100 + 0.5)
		line("REBIRTH GEAR", Rebirth.Color, 12, Theme.Mono)
		line(`Grows with your Explorer Level: {power}% power now, full power (+{def.HP} HP) from Level {Rebirth.FullPowerLevel}. Only from the REBIRTH app.`, Theme.TextDim)
		return
	end
	line("RECIPE", Color3.fromRGB(255, 214, 110), 13, Theme.Display)
	local have = mats()
	for _, mid in Loot.MaterialOrder do
		local need = def.Cost[mid]
		if need then
			local n = have[mid] or 0
			local ok = n >= need
			line(`{if ok then "✓" else "X"} {Loot.Materials[mid].Name}   {n}/{need}`, if ok then Color3.fromRGB(140, 230, 150) else Color3.fromRGB(255, 120, 110))
		end
	end
	if def.Cost.Credits then
		local ok = credits() >= def.Cost.Credits
		line(`{if ok then "✓" else "X"} Credits   {fmt(def.Cost.Credits)}`, if ok then Color3.fromRGB(140, 230, 150) else Color3.fromRGB(255, 120, 110))
	end
	if def.Boss and NightBosses.List[def.Boss] then
		line(`Boss material from {NightBosses.List[def.Boss].DisplayName} (night boss).`, Color3.fromRGB(255, 120, 120))
	end
end

-- Armour cards -------------------------------------------------------------------------------------------

local function renderArmor()
	-- v145: cards update in place (equipping no longer rebuilds every card or scrolls to the top)
	ShopKit.BeginCards(armorGrid)
	local a = armor()
	local equipped = a.Equipped or ""
	-- v139: rebirth armour you own comes first (it's never crafted)
	local order = {}
	for _, id in Loot.RebirthArmorOrder or {} do
		if a.Owned and a.Owned[id] then
			table.insert(order, id)
		end
	end
	for _, id in Loot.ArmorOrder do
		table.insert(order, id)
	end
	for i, id in order do
		local def = Loot.Armor[id]
		local owned = a.Owned and a.Owned[id]
		local buttonText, enabled, onClick
		if owned and equipped == id then
			buttonText, enabled = "EQUIPPED  (REMOVE)", true
			onClick = function()
				ShopKit.Invoke("Craft", "Unequip", id)
			end
		elseif owned then
			buttonText, enabled = "EQUIP", true
			onClick = function()
				if ShopKit.Invoke("Craft", "Equip", id).Ok then
					require(Controllers.SfxController).Fx("ArmorEquip")
				end
			end
		else
			local afford = canAfford(def)
			local char = Players.LocalPlayer.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local here = hrp ~= nil and Loot.NearStation(hrp.Position)
			buttonText = if not afford then "NEED MATERIALS" elseif here then "CRAFT" else "CRAFT AT STATION"
			enabled = afford
			onClick = function()
				if here then
					ShopKit.Invoke("Craft", "Craft", id)
				else
					-- v140: crafting only happens at the Crafting Station stand
					require(UI.NotifyUI).Toast("Walk to the CRAFTING stand at the Outpost and press E to craft it!", "Info")
				end
			end
		end
		local hp, drv = armorStats(def)
		local dr = if drv > 0 then ` · -{math.floor(drv * 100 + 0.5)}% dmg` else ""
		ShopKit.Card(armorGrid, {
			Id = id,
			Title = string.upper(def.Name),
			Subtitle = `+{hp} HP{dr}\n{def.Tier} armour`,
			Rarity = def.Rarity,
			Model = function() return ArmorModels.Build(id) end,
			ButtonText = buttonText,
			ButtonEnabled = enabled,
			Owned = owned == true,
			LayoutOrder = i,
			OnClick = onClick,
			OnSelect = function()
				selected = id
				renderRecipe()
			end,
		})
	end
	ShopKit.EndCards(armorGrid)
	local def = Loot.Armor[equipped]
	equippedLabel.Text = if def then `WEARING: {string.upper(def.Name)}  (+{(armorStats(def))} HP)` else "WEARING: NO ARMOUR"
end

local function renderAll()
	renderMaterials()
	renderArmor()
	renderRecipe()
end

function InventoryApp.Build(container: Frame)
	UIKit.Label({ Text = "INVENTORY", FontFace = Theme.Title, TextSize = 24, TextColor3 = Color3.fromRGB(255, 214, 110), TextStrokeColor3 = UIKit.INK, TextStrokeTransparency = 0, Position = UDim2.fromOffset(14, 6), Size = UDim2.new(0.4, 0, 0, 24), Parent = container })
	equippedLabel = Cartoon.Text(container, "", 13, { TextColor3 = Color3.fromRGB(140, 240, 150), TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(0.4, 0, 0, 11), Size = UDim2.new(0.6, -14, 0, 18) })

	-- left column
	Cartoon.BodyText(container, "MATERIALS  ·  kills, fossils, amber and night bosses", 12, { TextColor3 = Color3.fromRGB(235, 215, 195), TextWrapped = false, Position = UDim2.fromOffset(12, 35), Size = UDim2.new(0.42, -12, 0, 15) })
	matGrid = Instance.new("ScrollingFrame")
	matGrid.BackgroundTransparency = 1
	matGrid.BorderSizePixel = 0
	matGrid.ScrollBarThickness = 4
	matGrid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	matGrid.CanvasSize = UDim2.new()
	matGrid.Position = UDim2.fromOffset(10, 54)
	matGrid.Size = UDim2.new(0.42, -14, 0.5, -46)
	matGrid.Parent = container
	local g = Instance.new("UIGridLayout")
	g.CellSize = UDim2.fromOffset(78, 78)
	g.CellPadding = UDim2.fromOffset(6, 6)
	g.SortOrder = Enum.SortOrder.LayoutOrder
	g.Parent = matGrid
	local gp = Instance.new("UIPadding")
	gp.PaddingTop = UDim.new(0, 3)
	gp.PaddingLeft = UDim.new(0, 3)
	gp.Parent = matGrid

	-- v141: the recipe sits on a glossy clay card
	local recipeBox = Cartoon.Card(container, Color3.fromRGB(86, 67, 57), {
		Name = "Recipe",
		Position = UDim2.new(0, 10, 0.5, 14),
		Size = UDim2.new(0.42, -14, 0.5, -24),
		SliceScale = 0.3,
	})
	recipe = Instance.new("ScrollingFrame")
	recipe.BackgroundTransparency = 1
	recipe.BorderSizePixel = 0
	recipe.ScrollBarThickness = 5
	recipe.ScrollBarImageColor3 = Color3.fromRGB(255, 205, 80)
	recipe.AutomaticCanvasSize = Enum.AutomaticSize.Y
	recipe.CanvasSize = UDim2.new()
	recipe.Position = UDim2.fromOffset(12, 9)
	recipe.Size = UDim2.new(1, -20, 1, -18)
	recipe.Parent = recipeBox

	-- right column: armour
	Cartoon.BodyText(container, "ARMOUR  ·  tap a card for its recipe", 12, { TextColor3 = Color3.fromRGB(235, 215, 195), TextWrapped = false, Position = UDim2.new(0.42, 6, 0, 35), Size = UDim2.new(0.58, -20, 0, 15) })
	armorGrid = ShopKit.Grid(container, Vector2.new(130, 120))
	armorGrid.Position = UDim2.new(0.42, 2, 0, 54)
	armorGrid.Size = UDim2.new(0.58, -12, 1, -62)

	renderAll()
	ClientData.Changed:Connect(function(key)
		-- v145: only while on screen (OnOpen redraws) - every kill that dropped a material used to
		-- rebuild all the armour cards (3D models) behind the closed tablet
		if (key == "Materials" or key == "Armor") and require(UI.Tablet).Showing("Inventory") then
			renderAll()
		end
	end)
	Players.LocalPlayer:GetAttributeChangedSignal("Credits"):Connect(function()
		if container.Visible ~= false and container.Parent then
			renderRecipe()
		end
	end)
end

return {
	Id = "Inventory",
	Title = "Inventory",
	Order = 4.5,
	Build = InventoryApp.Build,
	OnOpen = function()
		if matGrid then
			renderAll()
		end
	end,
}
