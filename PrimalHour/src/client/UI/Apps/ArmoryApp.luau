-- ArmoryApp (rebuilt v161 "pictures first"): buy weapons and power them up.
--  left:  YOURS, BUY NOW! (you can pay for it), SAVE UP, LUCKY FINDS (bosses, fishing, mining), LOCKED
--  right: the weapon you tapped, big and spinning: HURTS / SPEED / REACH bars, what it does in one
--         line, what it costs as pictures, and one button: BUY IT! / POWER UP! / FIND COINS
-- Prices, blueprints, level gates and upgrade tiers: Config.Weapons / Levels, checked by the server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Weapons = require(Shared.Config.Weapons)
local FieldLogs = require(Shared.Config.FieldLogs)
local Levels = require(Shared.Config.Levels)
local Rebirth = require(Shared.Config.Rebirth)

local UI = script.Parent.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local ShopKit = require(UI.ShopKit)
local Cartoon = require(UI.Cartoon)
local PicKit = require(UI.PicKit)

local player = Players.LocalPlayer

local ArmoryApp = {}

local DROPS = {
	-- boss drops (v92)
	"TyrantCleaver", "QuakeMaul", "EmberLance", "ShadowfangSMG", "Tidebreaker",
	-- fishing drops (v107)
	"ReefRepeater", "RiptideRifle", "LeviathanRailgun",
	-- mining drops (v113)
	"GeodeCarbine", "PrismScatter", "SunstoneSaber", "VoidheartRailgun",
}
-- v143 Biome Arsenal: the shop weapons come biome by biome (Config.Weapons.ShopOrder), then the drops
local ORDER = table.clone(Weapons.ShopOrder)
for _, id in DROPS do
	table.insert(ORDER, id)
end

local list: any
local panel: any
local selected: string? = nil
local filter = "All"

local function level(): number
	return player:GetAttribute("ExplorerLevel") or 1
end

local function model(id: string)
	return function()
		return ShopKit.ItemModel(id)
	end
end

local function isDrop(def): boolean
	return def.BossDrop ~= nil or def.FishDrop ~= nil or def.MineDrop ~= nil
end

local function blueprintLog(id: string): string?
	for _, log in FieldLogs.Logs do
		if log.Blueprint == id then
			return log.Title
		end
	end
	return nil
end

-- Bars: how much it hurts per second, how fast it is, how far it reaches (0..1 against the best one)
local function numbers(id: string, tier: number): (number, number, number)
	local def = Weapons.List[id]
	local s = Weapons.StatsFor(id, tier)
	local rate = s.FireRate or (if s.SwingTime then 1 / s.SwingTime else 1)
	local hit = math.max((s.Damage or 0) * (s.Pellets or 1), s.FullDamage or 0) + (s.BlastDamage or 0)
	if def.Rebirth then
		hit *= Rebirth.PowerAt(level())
	end
	return hit * rate, rate, s.Range or 8
end
local TOP = { 1, 1, 1 }
for id in Weapons.List do
	local ok, a, b, c = pcall(numbers, id, 5)
	if ok then
		TOP[1], TOP[2], TOP[3] = math.max(TOP[1], a), math.max(TOP[2], b), math.max(TOP[3], c)
	end
end

local function price(def): { [string]: number }
	return { Credits = def.Cost or 0, Amber = def.AmberCost or 0 }
end

local function upgradePrice(tier: number): { [string]: number }
	return { Amber = Weapons.Upgrades.AmberCost[tier + 1], Credits = Weapons.Upgrades.CreditCost[tier + 1] }
end

-- "Yours" | "Ready" | "Save" | "Lucky" | "Locked"
local function stateOf(id: string): string
	local def = Weapons.List[id]
	if (ClientData.Get("Weapons") or {})[id] then
		return "Yours"
	elseif isDrop(def) then
		return "Lucky"
	elseif Levels.GateFor(id) > level() then
		return "Locked"
	elseif def.Blueprint and not (ClientData.Get("Blueprints") or {})[id] and not player:GetAttribute("PassBlueprintArchive") then
		return "Locked"
	end
	local _, ok = PicKit.Cost(price(def))
	return if ok then "Ready" else "Save"
end

local function where(def): (string, string)
	if def.BossDrop then
		return "Boss", `A lucky drop from {def.BossDrop}. Beat it at night!`
	elseif def.FishDrop then
		return "Fishing", "A super lucky catch. Better fishing rods find it more often!"
	end
	return "Pickaxe", "A super lucky find when you mine. Or forge it at the Pickaxe Stand!"
end

local function show(id: string)
	local def = Weapons.List[id]
	local owned = (ClientData.Get("Weapons") or {})[id]
	local tier = owned and owned.Tier or 1
	local state = stateOf(id)
	local color = PicKit.Rarity(def.Rarity)
	local hurt, speed, reach = numbers(id, tier)
	local needLevel = Levels.GateFor(id)
	local facts, need, needTitle, button, button2
	local note = string.match(def.Role or "", "^[^%.!]+[%.!]") or def.Role
	if state == "Yours" then
		facts = { { "Lightning", `POWER {tier} OF 5`, Color3.fromRGB(190, 120, 30) } }
		if tier < 5 then
			local cost = upgradePrice(tier)
			local ok, missing
			need, ok, missing = PicKit.Cost(cost)
			needTitle = `POWER UP TO {tier + 1}`
			button = if ok then { Text = "POWER UP!", Icon = "Lightning", Color = PicKit.GO, Shine = true, OnTap = function()
				if ShopKit.Invoke("Shop", "UpgradeWeapon", id).Ok then
					PicKit.Yay({ Title = `POWER {tier + 1}!`, Sub = def.Name .. " hits harder now!", Model = model(id), Color = color })
				end
			end } else PicKit.FindButton(missing :: string, cost[missing])
			if not ok then
				button2 = PicKit.TopUp(need, function()
					ShopKit.Invoke("Shop", "UpgradeWeapon", id)
				end)
			end
			note = nil -- (the bars and the price need the room)
			if tier == 4 then
				needTitle = "POWER 5: A NEW TRICK!"
			end
		else
			facts = { { "Crown", "MAX POWER!", Color3.fromRGB(190, 120, 30) } }
			note = def.TierV
			button = { Text = "ALL DONE!", Icon = "Crown", Color = PicKit.MINE }
		end
	elseif state == "Lucky" then
		local icon
		icon, note = where(def)
		facts = { { "Sparkle", "LUCKY FIND", Color3.fromRGB(150, 70, 180) } }
		button = if def.BossDrop then { Text = "BEAT THE BOSS", Icon = icon, Color = PicKit.OFF }
			elseif def.FishDrop then { Text = "GO FISHING", Icon = icon, Color = PicKit.FIND, OnTap = function()
				require(UI.FindIt).Start("FishBone")
			end }
			else { Text = "GO MINING", Icon = icon, Color = PicKit.FIND, OnTap = function()
				require(UI.FindIt).Start("IronOre")
			end }
	elseif needLevel > level() then
		button = { Text = `OPENS AT LEVEL {needLevel}`, Icon = "Lock", Color = PicKit.OFF }
	elseif state == "Locked" then
		note = `You need its blueprint! Find the book page "{blueprintLog(id) or "?"}" out in the world.`
		button = { Text = "NEEDS BLUEPRINT", Icon = "Blueprint", Color = PicKit.OFF }
	else
		local cost = price(def)
		local ok, missing
		need, ok, missing = PicKit.Cost(cost)
		needTitle = "IT COSTS"
		local function buy()
			if ShopKit.Invoke("Shop", "BuyWeapon", id).Ok then
				PicKit.Yay({ Title = string.upper(def.Name) .. "!", Sub = "Put it on your bar in your BAG!", Model = model(id), Color = color })
			end
		end
		button = if ok then { Text = if def.Cost == 0 then "GET IT FREE!" else "BUY IT!", Icon = "Weapons", Color = PicKit.GO, Shine = true, OnTap = buy }
			else PicKit.FindButton(missing :: string, cost[missing])
		button2 = if ok then nil else PicKit.TopUp(need, buy)
	end
	panel:Show({
		Key = id, Name = string.upper(def.Name), Color = color, Model = model(id), Zoom = 0.66,
		Tag = if state == "Yours" then "YOURS" elseif def.Rarity == "Legendary" or def.Rarity == "Mythic" then "WOW!" else nil,
		TagColor = if state == "Yours" then Cartoon.GREEN else nil,
		Facts = facts,
		Bars = {
			{ "Target", "HURTS", math.sqrt(hurt / TOP[1]), Cartoon.RED },
			{ "Lightning", "SPEED", math.sqrt(speed / TOP[2]), Color3.fromRGB(255, 190, 50) },
			{ "Map", "REACH", math.sqrt(reach / TOP[3]), Color3.fromRGB(90, 190, 255) },
		},
		Need = need, NeedTitle = needTitle,
		OnMissing = function(mid: string, n: number)
			require(UI.FindIt).Start(mid, n)
		end,
		Note = note,
		Button = button, Button2 = button2,
	})
end

local function select(id: string)
	selected = id
	list:Select(id)
	show(id)
end

local GROUPS = {
	{ "Yours", "YOURS", PicKit.MINE, "Backpacks" },
	{ "Ready", "BUY NOW!", PicKit.GO, "Check" },
	{ "Save", "SAVE UP!", PicKit.ALMOST, "CoinStack" },
	{ "Lucky", "LUCKY FINDS", Color3.fromRGB(200, 110, 230), "Sparkle" },
	{ "Locked", "LATER", Color3.fromRGB(214, 172, 255), "Lock" },
}

local function render()
	if not list then
		return
	end
	local weapons = ClientData.Get("Weapons") or {}
	local hotbar = ClientData.Get("Hotbar") or {}
	local groups: { [string]: { string } } = { Yours = {}, Ready = {}, Save = {}, Lucky = {}, Locked = {} }
	local function add(id: string)
		local def = Weapons.List[id]
		local melee = def.Category == "Melee"
		if filter == "All" or (filter == "Boss" and isDrop(def)) or (filter == "Guns" and not melee) or (filter == "Melee" and melee) then
			table.insert(groups[stateOf(id)], id)
		end
	end
	-- v139: rebirth weapons you own come first (they're only in the REBIRTH shop)
	for _, item in Rebirth.Items do
		if item.Kind == "Weapon" and weapons[item.Id] then
			add(item.Id)
		end
	end
	for _, id in ORDER do
		add(id)
	end
	-- (the next ones to open come first)
	table.sort(groups.Locked, function(a, b)
		local la, lb = Levels.GateFor(a), Levels.GateFor(b)
		if la ~= lb then
			return la < lb
		end
		return (table.find(ORDER, a) or 0) < (table.find(ORDER, b) or 0)
	end)
	local first: string? = groups.Ready[1] or groups.Save[1]
	list:Begin()
	for _, g in GROUPS do
		list:Section(g[1], g[2], g[3], g[4])
		for _, id in groups[g[1]] do
			local def = Weapons.List[id]
			first = first or id
			local gate = Levels.GateFor(id)
			local owned = weapons[id]
			local _, ok = PicKit.Cost(price(def))
			list:Tile({
				Id = id, Name = string.upper(def.Name), Color = PicKit.Rarity(def.Rarity), Model = model(id), Zoom = 0.62,
				Look = if g[1] == "Yours" then (if table.find(hotbar, id) then "On" else "Mine") elseif g[1] == "Ready" then "Ready" elseif g[1] == "Lucky" then "Plain" elseif g[1] == "Save" then "Plain" else "Later",
				Count = if owned and (owned.Tier or 1) > 1 then `POWER {owned.Tier}` else nil,
				Level = if g[1] == "Locked" and gate > level() then gate else nil,
				Price = if g[1] == "Ready" or g[1] == "Save" then { "Credits", if def.Cost == 0 then "FREE" else PicKit.Num(def.Cost), ok } else nil,
				OnTap = function()
					select(id)
				end,
			})
		end
	end
	list:End()
	if not list:Has(selected) then
		selected = first
	end
	if selected then
		select(selected)
	end
end

function ArmoryApp.Build(container: Frame)
	local _, selectTab = Cartoon.TabRow(container, {
		{ "All", "ALL", "All" },
		{ "Guns", "GUNS", "Guns" },
		{ "Melee", "SWORDS", "Melee" },
		{ "Boss", "LUCKY", "Boss" },
	}, function(id)
		filter = id
		if list then
			list:Top()
			render()
		end
	end, { Position = UDim2.fromOffset(12, 4), Width = 110, Height = 44 })
	list = PicKit.List(container, { Position = UDim2.fromOffset(8, 56), Size = UDim2.new(1, -316, 1, -62), Cell = Vector2.new(144, 142) })
	panel = PicKit.Panel(container, { Position = UDim2.new(1, -298, 0, 12), Width = 288, Height = 496 })
	selectTab(filter)
	local function refresh()
		-- v145: redraw only while on screen (OnOpen catches up)
		if require(UI.Tablet).Showing("Armory") then
			render()
		end
	end
	ClientData.Changed:Connect(function(key)
		if key == "Weapons" or key == "Blueprints" or key == "Hotbar" then
			refresh()
		end
	end)
	player:GetAttributeChangedSignal("ExplorerLevel"):Connect(refresh)
	player:GetAttributeChangedSignal("Credits"):Connect(refresh)
end

return {
	Id = "Armory",
	Title = "Armory",
	Order = 3,
	Build = ArmoryApp.Build,
	OnOpen = render,
}
