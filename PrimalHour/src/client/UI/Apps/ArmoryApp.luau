-- ArmoryApp: buy weapons (Credits, some need a Field Log blueprint) and upgrade them
-- with Amber (tiers I–V). The detail panel shows the weapon's role, stats and Tier V perk.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Weapons = require(Shared.Config.Weapons)
local FieldLogs = require(Shared.Config.FieldLogs)
local Levels = require(Shared.Config.Levels)

local UI = script.Parent.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local UIKit = require(UI.UIKit)
local ShopKit = require(UI.ShopKit)
local Cartoon = require(UI.Cartoon)
local Theme = UIKit.Theme
local CLAY = Color3.fromRGB(86, 67, 57)
local GOLD_TEXT = Color3.fromRGB(255, 214, 110)
local DIM = Color3.fromRGB(215, 195, 175)
local STAT_NAMES = { Damage = "Damage", BlastDamage = "Blast damage", FireRate = "Fire rate", Magazine = "Magazine", Reload = "Reload", Range = "Range", Sedation = "Sedation", Pellets = "Pellets" }

local ArmoryApp = {}

-- v143 Biome Arsenal: the shop weapons come biome by biome (Config.Weapons.ShopOrder), then the drops
local ORDER = table.clone(Weapons.ShopOrder)
for _, id in {
	-- boss drops (v92)
	"TyrantCleaver", "QuakeMaul", "EmberLance", "ShadowfangSMG", "Tidebreaker",
	-- fishing drops (v107)
	"ReefRepeater", "RiptideRifle", "LeviathanRailgun",
	-- mining drops (v113)
	"GeodeCarbine", "PrismScatter", "SunstoneSaber", "VoidheartRailgun",
} do
	table.insert(ORDER, id)
end

local grid: ScrollingFrame
local detail: Frame
local selected = "BambooPopper"
local filter = "All" -- v94 tabs: All / Guns / Melee / Boss

local function blueprintLog(weaponId: string): string?
	for _, log in FieldLogs.Logs do
		if log.Blueprint == weaponId then
			return log.Title
		end
	end
	return nil
end

local function fmt(n: number): string
	local s = tostring(math.floor(n))
	return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

local function showDetail(id: string)
	selected = id
	detail:ClearAllChildren()
	local def = Weapons.List[id]
	local owned = (ClientData.Get("Weapons") or {})[id]
	local tier = owned and owned.Tier or 1
	local stats = Weapons.StatsFor(id, tier)
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 5)
	layout.Parent = detail
	local order = 0
	local function line(text: string, color: Color3?, size: number?, font: Font?)
		order += 1
		local s = size or 14
		UIKit.Label({ Text = text, TextSize = s, FontFace = font or Theme.MonoRegular, TextColor3 = color or Cartoon.CREAM, TextStrokeColor3 = UIKit.INK, TextStrokeTransparency = if s >= 15 then 0 else 1, TextWrapped = true, LayoutOrder = order, Size = UDim2.new(1, -4, 0, s + 2), AutomaticSize = Enum.AutomaticSize.Y, Parent = detail })
	end
	-- v141: each stat is a little dark bar with the number in gold
	local function stat(name: string, value: string)
		order += 1
		local row = Instance.new("Frame")
		row.Name = name
		row.BackgroundColor3 = Color3.fromRGB(58, 45, 40)
		row.Size = UDim2.new(1, -6, 0, 24)
		row.LayoutOrder = order
		row.Parent = detail
		UIKit.Corner(row, 8)
		UIKit.Stroke(row, UIKit.INK, 2, 0)
		Cartoon.Text(row, string.upper(name), 12, { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0.6, -10, 1, 0) })
		Cartoon.Text(row, value, 13, { TextColor3 = GOLD_TEXT, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(0.6, 0, 0, 0), Size = UDim2.new(0.4, -10, 1, 0) })
	end
	line(string.upper(def.Name), GOLD_TEXT, 22, Theme.Title)
	line(`{def.Category} · {def.Mode} · {def.Rarity}`, DIM, 13, Theme.Display)
	if def.Biome then
		local gate = Levels.GateFor(id)
		line(`{Weapons.BiomeLabels[def.Biome] or Levels.BiomeName(def.Biome)} WEAPON` .. (if gate > 1 then ` · LEVEL {gate}` else ""), Levels.BiomeColors[def.Biome] or DIM, 15, Theme.Title)
	end
	line(def.Role)
	if owned then
		line(`TIER {Weapons.Upgrades.Tiers[tier]}  {string.rep("★", tier)}{string.rep("☆", 5 - tier)}`, GOLD_TEXT, 16, Theme.Title)
	end
	local keys = { "Damage", "BlastDamage", "FireRate", "Magazine", "Reload", "Range", "Sedation", "Pellets" }
	-- (rebirth weapons: the damage they do at your level right now)
	local scale = if def.Rebirth then require(Shared.Config.Rebirth).PowerAt(Players.LocalPlayer:GetAttribute("ExplorerLevel") or 1) else 1
	for _, k in keys do
		if stats[k] then
			local v = if k == "Damage" then stats[k] * scale else stats[k]
			stat(STAT_NAMES[k] or k, tostring(math.floor(v * 10 + 0.5) / 10))
		end
	end
	line("TIER V: " .. def.TierV, if stats.TierV then Color3.fromRGB(130, 235, 150) else DIM)
	if def.BossDrop then
		local chance = require(Shared.Config.Loot).Boss.WeaponChance * 100
		line(`BOSS DROP: {chance}% from {def.BossDrop}`, Color3.fromRGB(255, 90, 100), 13, Theme.Mono)
	end
	if def.FishDrop then
		line(`FISHING ONLY: {def.FishDrop}. Better rods = better odds.`, Color3.fromRGB(90, 200, 255), 13, Theme.Mono)
	end
	if def.MineDrop then
		line(`MINING ONLY: {def.MineDrop}. Or forge it at the Pickaxe Stand.`, Color3.fromRGB(200, 140, 255), 13, Theme.Mono)
	end
	if def.Rebirth then
		-- v139: rebirth weapons grow with your Explorer Level
		local Rebirth = require(Shared.Config.Rebirth)
		local power = math.floor(Rebirth.PowerAt(Players.LocalPlayer:GetAttribute("ExplorerLevel") or 1) * 100 + 0.5)
		line(`REBIRTH GEAR: {power}% power at your level (full power from Level {Rebirth.FullPowerLevel}).`, Rebirth.Color, 13, Theme.Mono)
	end
	if def.Blueprint then
		local have = (ClientData.Get("Blueprints") or {})[id]
		line(if have then "BLUEPRINT: unlocked" else `BLUEPRINT: find the Field Log "{blueprintLog(id) or "?"}"`, if have then Color3.fromRGB(110, 220, 140) else Color3.fromRGB(120, 200, 255))
	end
	if owned and tier < 5 then
		line(`NEXT TIER: {Weapons.Upgrades.AmberCost[tier + 1]} AMB + {fmt(Weapons.Upgrades.CreditCost[tier + 1])} CR`, GOLD_TEXT, 13, Theme.Display)
	end
end

local function render()
	ShopKit.BeginCards(grid) -- v145: cards update in place, the list keeps its scroll spot
	local weapons = ClientData.Get("Weapons") or {}
	local blueprints = ClientData.Get("Blueprints") or {}
	local firstShown
	local shown = {}
	-- v139: rebirth weapons you own come first (they're only in the REBIRTH app's shop)
	local list = {}
	for _, item in require(Shared.Config.Rebirth).Items do
		if item.Kind == "Weapon" and weapons[item.Id] then
			table.insert(list, item.Id)
		end
	end
	for _, id in ORDER do
		table.insert(list, id)
	end
	for i, id in list do
		local def = Weapons.List[id]
		local show = filter == "All"
			or (filter == "Boss" and (def.BossDrop ~= nil or def.FishDrop ~= nil or def.MineDrop ~= nil))
			or (filter == "Guns" and not def.BossDrop and not def.FishDrop and not def.MineDrop and def.Category ~= "Melee")
			or (filter == "Melee" and not def.BossDrop and not def.FishDrop and not def.MineDrop and def.Category == "Melee")
		if not show then
			continue
		end
		firstShown = firstShown or id
		shown[id] = true
		local owned = weapons[id]
		local locked = def.Blueprint and not blueprints[id] and not Players.LocalPlayer:GetAttribute("PassBlueprintArchive")
		local buttonText, enabled, onClick
		if owned then
			local tier = owned.Tier or 1
			if tier >= 5 then
				buttonText, enabled = "TIER V  MAX", false
			else
				buttonText = `UPGRADE → {Weapons.Upgrades.Tiers[tier + 1]}  ({Weapons.Upgrades.AmberCost[tier + 1]} AMB)`
				enabled = true
				onClick = function()
					ShopKit.Invoke("Shop", "UpgradeWeapon", id)
				end
			end
		elseif def.BossDrop then
			buttonText, enabled = "BOSS DROP ONLY", false
		elseif def.FishDrop then
			buttonText, enabled = "FISHING CATCH ONLY", false
		elseif def.MineDrop then
			buttonText, enabled = "MINE OR FORGE IT", false
		elseif Levels.GateFor(id) > (Players.LocalPlayer:GetAttribute("ExplorerLevel") or 1) then
			buttonText, enabled = `REACH LEVEL {Levels.GateFor(id)}`, false
		elseif locked then
			buttonText, enabled = "BLUEPRINT NEEDED", false
		else
			local price = if def.Cost == 0 then "FREE" else fmt(def.Cost) .. " CR"
			if def.AmberCost then
				price ..= ` + {def.AmberCost} AMB`
			end
			buttonText, enabled = "BUY  " .. price, true
			onClick = function()
				ShopKit.Invoke("Shop", "BuyWeapon", id)
			end
		end
		ShopKit.Card(grid, {
			Id = id,
			Title = string.upper(def.Name),
			Subtitle = if owned then `Tier {Weapons.Upgrades.Tiers[owned.Tier or 1]}` elseif def.Biome then `{Weapons.BiomeLabels[def.Biome] or ""} {if def.Category == "Melee" then "MELEE" else "WEAPON"}` else def.Category,
			Rarity = def.Rarity,
			Model = function() return ShopKit.ItemModel(id) end,
			ButtonText = buttonText,
			ButtonEnabled = enabled,
			Owned = owned ~= nil,
			LayoutOrder = i,
			OnClick = onClick,
			OnSelect = function()
				showDetail(id)
			end,
		})
	end
	ShopKit.EndCards(grid)
	showDetail(if shown[selected] then selected else (firstShown or selected))
end

function ArmoryApp.Build(container: Frame)
	UIKit.Label({ Text = "ARMORY", FontFace = Theme.Title, TextSize = 24, TextColor3 = Color3.fromRGB(255, 214, 110), TextStrokeColor3 = UIKit.INK, TextStrokeTransparency = 0, Position = UDim2.fromOffset(14, 6), Size = UDim2.new(0.5, 0, 0, 24), Parent = container })
	Cartoon.BodyText(container, "Buy at an outpost terminal. Upgrades cost Amber.", 13, { TextColor3 = Color3.fromRGB(230, 210, 190), TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(0.4, 0, 0, 12), Size = UDim2.new(0.6, -14, 0, 18) })
	-- v94: big picture tabs so it's obvious what each group is
	local _, selectTab = Cartoon.TabRow(container, {
		{ "All", "ALL", "All" },
		{ "Guns", "GUNS", "Guns" },
		{ "Melee", "MELEE", "Melee" },
		{ "Boss", "BOSS DROPS", "Boss" },
	}, function(id)
		filter = id
		if grid then
			grid.CanvasPosition = Vector2.zero
			render()
		end
	end, { Position = UDim2.fromOffset(16, 38), Width = 158, Height = 36 })
	grid = ShopKit.Grid(container, Vector2.new(170, 150))
	grid.Position = UDim2.fromOffset(10, 90)
	grid.Size = UDim2.new(0.66, -10, 1, -100)
	-- v141: the weapon's details on a glossy clay card (scrolls when the list is long)
	local detailCard = Cartoon.Card(container, CLAY, { Name = "DetailCard", Position = UDim2.new(0.66, 4, 0, 90), Size = UDim2.new(0.34, -16, 1, -100), SliceScale = 0.35 })
	detail = Instance.new("ScrollingFrame")
	detail.BackgroundTransparency = 1
	detail.BorderSizePixel = 0
	detail.ScrollBarThickness = 4
	detail.ScrollBarImageColor3 = Color3.fromRGB(255, 205, 80)
	detail.AutomaticCanvasSize = Enum.AutomaticSize.Y
	detail.CanvasSize = UDim2.new()
	detail.Position = UDim2.fromOffset(12, 12)
	detail.Size = UDim2.new(1, -20, 1, -24)
	detail.Parent = detailCard
	selectTab(filter)
	ClientData.Changed:Connect(function(key)
		-- v145: redraw only while on screen (OnOpen catches up)
		if (key == "Weapons" or key == "Blueprints") and require(UI.Tablet).Showing("Armory") then
			render()
		end
	end)
	Players.LocalPlayer:GetAttributeChangedSignal("ExplorerLevel"):Connect(function()
		if not require(UI.Tablet).Showing("Armory") then
			return
		end
		if grid and grid.Parent then
			render() -- (level-locked weapons open up)
		elseif detail and detail.Parent then
			showDetail(selected)
		end
	end)
end

return {
	Id = "Armory",
	Title = "Armory",
	Order = 3,
	Build = ArmoryApp.Build,
	OnOpen = function()
		if grid then
			render()
		end
	end,
}
