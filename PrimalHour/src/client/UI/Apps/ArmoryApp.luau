-- ArmoryApp: buy weapons (Credits, some need a Field Log blueprint) and upgrade them
-- with Amber (tiers I–V). The detail panel shows the weapon's role, stats and Tier V perk.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Weapons = require(Shared.Config.Weapons)
local FieldLogs = require(Shared.Config.FieldLogs)

local UI = script.Parent.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local UIKit = require(UI.UIKit)
local ShopKit = require(UI.ShopKit)
local Theme = UIKit.Theme

local ArmoryApp = {}

local ORDER = {
	"SurveyPistol", "Machete", "FlareRevolver", "BoneClub", "TranqRifle", "ObsidianSpear", "HarpoonGun",
	"ScatterBlaster", "BolaLauncher", "VolcanicRepeater", "SonicEmitter", "RaptorClaws", "ChronoRifle", "BigGameExpress", "AmberCannon",
	-- boss drops (v92)
	"TyrantCleaver", "QuakeMaul", "EmberLance", "ShadowfangSMG", "Tidebreaker",
	-- fishing drops (v107)
	"ReefRepeater", "RiptideRifle", "LeviathanRailgun",
	-- mining drops (v113)
	"GeodeCarbine", "PrismScatter", "SunstoneSaber", "VoidheartRailgun",
}

local grid: ScrollingFrame
local detail: Frame
local selected = "SurveyPistol"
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
		UIKit.Label({ Text = text, TextSize = size or 13, FontFace = font or Theme.MonoRegular, TextColor3 = color or Theme.Text, TextWrapped = true, LayoutOrder = order, Size = UDim2.new(1, 0, 0, (size or 13) + 2), AutomaticSize = Enum.AutomaticSize.Y, Parent = detail })
	end
	line(string.upper(def.Name), Theme.Accent, 20, Theme.Display)
	line(`{def.Category} · {def.Mode} · {def.Rarity}`, Theme.TextDim)
	line(def.Role)
	if owned then
		line(`TIER {Weapons.Upgrades.Tiers[tier]}  {string.rep("★", tier)}{string.rep("☆", 5 - tier)}`, Theme.Accent, 14, Theme.Mono)
	end
	local keys = { "Damage", "FireRate", "Magazine", "Reload", "Range", "Sedation", "Pellets" }
	-- (rebirth weapons: the damage they do at your level right now)
	local scale = if def.Rebirth then require(Shared.Config.Rebirth).PowerAt(Players.LocalPlayer:GetAttribute("ExplorerLevel") or 1) else 1
	for _, k in keys do
		if stats[k] then
			local v = if k == "Damage" then stats[k] * scale else stats[k]
			line(`{k}: {math.floor(v * 10 + 0.5) / 10}`, Theme.Text)
		end
	end
	line("TIER V: " .. def.TierV, if stats.TierV then Color3.fromRGB(110, 220, 140) else Theme.TextDim)
	if def.BossDrop then
		local chance = require(Shared.Config.Loot).Boss.WeaponChance * 100
		line(`BOSS DROP: {chance}% from {def.BossDrop}`, Color3.fromRGB(255, 90, 100), 13, Theme.Mono)
	end
	if def.FishDrop then
		line(`FISHING ONLY: {def.FishDrop}. Better rods = better odds.`, Color3.fromRGB(90, 200, 255), 13, Theme.Mono)
	end
	if def.MineDrop then
		line("MINING ONLY: {def.MineDrop}. Or forge it at the Pickaxe Stand.", Color3.fromRGB(200, 140, 255), 13, Theme.Mono)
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
		line(`NEXT TIER: {Weapons.Upgrades.AmberCost[tier + 1]} AMB + {fmt(Weapons.Upgrades.CreditCost[tier + 1])} CR`, Theme.Accent)
	end
end

local function render()
	for _, c in grid:GetChildren() do
		if c:IsA("GuiButton") then
			c:Destroy()
		end
	end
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
			Subtitle = if owned then `Tier {Weapons.Upgrades.Tiers[owned.Tier or 1]}` else def.Category,
			Rarity = def.Rarity,
			Model = ShopKit.ItemModel(id),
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
	showDetail(if shown[selected] then selected else (firstShown or selected))
end

function ArmoryApp.Build(container: Frame)
	UIKit.Label({ Text = "ARMORY", FontFace = Theme.Display, TextSize = 20, TextColor3 = Theme.Accent, Position = UDim2.fromOffset(14, 8), Size = UDim2.new(0.5, 0, 0, 24), Parent = container })
	UIKit.Label({ Text = "Buy at an outpost terminal. Upgrades cost Amber.", TextSize = 12, TextColor3 = Theme.TextDim, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(0.4, 0, 0, 12), Size = UDim2.new(0.6, -14, 0, 18), Parent = container })
	-- v94: big picture tabs so it's obvious what each group is
	local Cartoon = require(UI.Cartoon)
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
	detail = Instance.new("Frame")
	detail.BackgroundTransparency = 1
	detail.Position = UDim2.new(0.66, 10, 0, 90)
	detail.Size = UDim2.new(0.34, -24, 1, -100)
	detail.Parent = container
	selectTab(filter)
	ClientData.Changed:Connect(function(key)
		if key == "Weapons" or key == "Blueprints" then
			render()
		end
	end)
	Players.LocalPlayer:GetAttributeChangedSignal("ExplorerLevel"):Connect(function()
		if detail and detail.Parent then
			showDetail(selected)
		end
	end)
end

return {
	Id = "Armory",
	Title = "Armory",
	Order = 3,
	Build = ArmoryApp.Build,
}
