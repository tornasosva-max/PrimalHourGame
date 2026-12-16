-- LevelService (v138): the Explorer Level (Config.Levels). One level for the whole account, 1 to 40.
--
--  * Every activity gives Explorer XP. Kills and captures give the same XP they give your class
--    (ProgressionService passes it on); mining, fishing, exploring, drops, nights, bosses, contracts
--    and the Journey come in through the hooks below.
--  * Every few levels a biome opens (BiomeLockService keeps you out until then) and new gear appears in
--    the shops (Check: the shops ask before selling anything).
--  * Players who already played get a one-time catch-up (migrate): all the class XP they ever earned
--    plus their mining, fishing and exploring at the new rates, and every biome they had already been to
--    stays open whatever their level.
--
-- Player attributes for the client: ExplorerLevel, ExplorerXP, ExplorerNeed, OpenBiomes ("Fernwood,...").
-- The level-up moment is ItemFx "ExplorerLevelUp" (LevelUI draws the cards).

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Levels = require(Shared.Config.Levels)
local Classes = require(Shared.Config.Classes)
local Mining = require(Shared.Config.Mining)
local Fishing = require(Shared.Config.Fishing)
local Landmarks = require(Shared.Config.Landmarks)
local FieldLogs = require(Shared.Config.FieldLogs)
local Biomes = require(Shared.Config.Biomes)
local WorldConfig = require(Shared.Config.World)
local WorldShape = require(Shared.Modules.WorldShape)
local Net = require(Shared.Modules.Net)
local Signal = require(Shared.Modules.Signal)

local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local DayNightService = require(Services.DayNightService)

local LevelService = {}
LevelService.LeveledUp = Signal.new() -- (player, newLevel, oldLevel)
LevelService.Gained = Signal.new() -- (player, amount, reason)
LevelService.BiomeUnlocked = Signal.new() -- (player, biome)

-- XP multipliers (the rebirth bonus): fn(player) -> number
LevelService.Modifiers = {} :: { (Player) -> number }

local GOLD = Color3.fromRGB(255, 205, 70)

local function explorer(data)
	local e = data.Explorer
	if type(e) ~= "table" then
		e = { Level = 1, XP = 0, Total = 0, Unlocked = {}, Migrated = true }
		data.Explorer = e
	end
	e.Level = math.clamp(math.floor(tonumber(e.Level) or 1), 1, Levels.Max)
	e.XP = tonumber(e.XP) or 0
	e.Total = tonumber(e.Total) or 0
	if type(e.Unlocked) ~= "table" then
		e.Unlocked = {}
	end
	return e
end
LevelService.Explorer = explorer

function LevelService.Level(player: Player): number
	local data = DataService.GetData(player)
	if data then
		return explorer(data).Level
	end
	return player:GetAttribute("ExplorerLevel") or 1
end

function LevelService.Has(player: Player, level: number): boolean
	return LevelService.Level(player) >= level
end

-- Can this player buy / use this id yet? Returns ok, message.
function LevelService.Check(player: Player, id: string): (boolean, string?)
	local need = Levels.GateFor(id)
	if LevelService.Level(player) >= need then
		return true, nil
	end
	return false, `{Levels.ItemName(id)} unlocks at Explorer Level {need}. Keep exploring to level up!`
end

-- A level-gated feature ("Nursery", "Contracts").
function LevelService.CheckFeature(player: Player, feature: string, label: string?): (boolean, string?)
	local need = Levels.Features[feature] or 1
	if LevelService.Level(player) >= need then
		return true, nil
	end
	return false, `{label or feature} unlocks at Explorer Level {need}.`
end

-- Is the biome open for this player (on their own; BiomeLockService adds the friend pass)?
function LevelService.BiomeOpen(player: Player, biome: string): boolean
	local data = DataService.GetData(player)
	if not data then
		return true -- not loaded yet: don't push anyone around
	end
	local e = explorer(data)
	if biome == "Fracture" then
		return e.Unlocked.Fracture == true
	end
	local need = Levels.Biomes[biome]
	if not need then
		return true
	end
	return e.Level >= need or e.Unlocked[biome] == true
end

local function mirror(player: Player, data)
	local e = explorer(data)
	player:SetAttribute("ExplorerLevel", e.Level)
	player:SetAttribute("ExplorerXP", math.floor(e.XP))
	player:SetAttribute("ExplorerNeed", Levels.XPFor(e.Level))
	local open = {}
	for _, b in Levels.BiomeOrder do
		if LevelService.BiomeOpen(player, b) then
			table.insert(open, b)
		end
	end
	if e.Unlocked.Fracture then
		table.insert(open, "Fracture")
	end
	player:SetAttribute("OpenBiomes", table.concat(open, ","))
end
LevelService.Mirror = mirror

local function cheer(player: Player)
	if player.Character then
		player.Character:SetAttribute("CheerKind", "Level")
		player.Character:SetAttribute("CheerAt", workspace:GetServerTimeNow())
	end
end

local function onLevelUp(player: Player, data, old: number, new: number)
	DataService.Replicate(player, "Explorer")
	local unlocks = {}
	for l = old + 1, new do
		local u = Levels.Unlocks[l]
		if u then
			table.insert(unlocks, { Level = l, Biome = u.Biome, Items = u.Items, Features = u.Features })
		end
	end
	cheer(player)
	-- analytics: one funnel step per level, per run (a rebirth starts a new run)
	local run = (type(data.Rebirth) == "table" and tonumber(data.Rebirth.Count)) or 0
	for l = old + 1, new do
		pcall(function()
			AnalyticsService:LogFunnelStepEvent(player, "ExplorerLevel", `{player.UserId}:run{run}`, l, `Level {l}`)
		end)
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	Net.Get("ItemFx"):FireAllClients("ExplorerLevelUp", if root then root.Position else Vector3.zero, {
		Player = player,
		Level = new,
		Old = old,
		Unlocks = unlocks,
	})
	for l = old + 1, new do
		local u = Levels.Unlocks[l]
		if u and u.Biome then
			Net.Get("Feed"):FireAllClients({ Text = `{player.DisplayName} unlocked {string.upper(Levels.BiomeName(u.Biome))}!`, Color = GOLD })
			LevelService.BiomeUnlocked:Fire(player, u.Biome)
			-- v153: a "new place" gift so the new area's gear is in reach (it cost more than players
			-- had saved by then: Tar Pits' cheapest gun is 8,000 at Level 6)
			task.delay(4, function()
				if player.Parent then
					require(Services.RewardService).Grant(player, { Credits = 250 * l }, "NewBiome", { TimeOfDay = false, Text = `NEW PLACE GIFT: {Levels.BiomeName(u.Biome)}` })
				end
			end)
		end
	end
	if new >= Levels.Max then
		Net.Get("Announce"):FireAllClients({
			Icon = "Star",
			Text = `{string.upper(player.DisplayName)} REACHED LEVEL {Levels.Max}!`,
			Subtext = "A true Legend of the valley.",
			Color = GOLD,
		})
	elseif new % 5 == 0 then
		Net.Get("Feed"):FireAllClients({ Text = `{player.DisplayName} reached Explorer Level {new}!`, Color = GOLD })
	end
	LevelService.LeveledUp:Fire(player, new, old)
end

-- Adds Explorer XP. Returns what was added.
--   opts.Raw      fixed rewards (Journey, contracts, nights, bosses): no night multiplier
--   opts.Already  the amount was already multiplied (class XP from ProgressionService)
function LevelService.AddXP(player: Player, amount: number, reason: string?, opts: { Raw: boolean?, Already: boolean? }?): number
	local data = DataService.GetData(player)
	if not data or type(amount) ~= "number" or amount ~= amount or amount <= 0 or amount > 1e9 then
		return 0
	end
	local o = opts or {}
	local mult = 1
	if not o.Already then
		if not o.Raw then
			mult *= DayNightService.GetRewardMultiplier()
		end
		for _, fn in LevelService.Modifiers do
			local ok, m = pcall(fn, player)
			if ok and type(m) == "number" and m > 0 then
				mult *= m
			end
		end
	end
	amount = math.floor(amount * mult + 0.5)
	if amount <= 0 then
		return 0
	end
	local e = explorer(data)
	e.Total += amount
	local old = e.Level
	if e.Level < Levels.Max then
		e.XP += amount
		while e.Level < Levels.Max and e.XP >= Levels.XPFor(e.Level) do
			e.XP -= Levels.XPFor(e.Level)
			e.Level += 1
		end
	end
	if e.Level >= Levels.Max then
		e.XP = 0
	end
	mirror(player, data)
	LevelService.Gained:Fire(player, amount, reason or "")
	if e.Level > old then
		onLevelUp(player, data, old, e.Level)
	end
	return amount
end

-- Admin / debug / rebirth: put a player straight on a level (no fanfare unless loud).
function LevelService.SetLevel(player: Player, level: number, loud: boolean?)
	local data = DataService.GetData(player)
	if not data then
		return
	end
	local e = explorer(data)
	local old = e.Level
	e.Level = math.clamp(math.floor(level), 1, Levels.Max)
	e.XP = 0
	e.Total = math.max(e.Total, Levels.TotalTo(e.Level))
	mirror(player, data)
	DataService.Replicate(player, "Explorer")
	if loud and e.Level > old then
		onLevelUp(player, data, old, e.Level)
	end
end

-- Opens a biome outside the level rule (The Fracture after a Magma boss).
function LevelService.UnlockBiome(player: Player, biome: string, why: string?)
	local data = DataService.GetData(player)
	if not data then
		return
	end
	local e = explorer(data)
	if e.Unlocked[biome] then
		return
	end
	e.Unlocked[biome] = true
	mirror(player, data)
	DataService.Replicate(player, "Explorer")
	Net.Get("ItemFx"):FireClient(player, "BiomeUnlocked", Vector3.zero, { Biome = biome, Why = why })
	Net.Get("Feed"):FireAllClients({ Text = `{player.DisplayName} unlocked {string.upper(Levels.BiomeName(biome))}!`, Color = GOLD })
	LevelService.BiomeUnlocked:Fire(player, biome)
end

-- The one-time catch-up for players who already played ------------------------------------------------

local function classTotal(entry): number
	local P = Classes.Progression
	local t = tonumber(entry.XP) or 0
	for l = 1, math.max(1, math.floor(tonumber(entry.Level) or 1)) - 1 do
		t += P.XPForLevel(l)
	end
	return t
end

local function fishXP(id: string): number
	local def = Fishing.Fish[id]
	return if def then Levels.XP.Fish[def.Rarity] or 0 else 0
end

-- Biomes this save has been to: map cells revealed there, landmarks, field logs and caves found.
local function visitedBiomes(data): { [string]: boolean }
	local counts = {}
	local s = data.MapRevealed
	local grid = WorldConfig.Map.Grid
	local half = WorldShape.Half
	if type(s) == "string" and #s == grid * grid then
		for i = 1, #s do
			if string.byte(s, i) == 49 then
				local idx = i - 1
				local cx, cz = idx % grid, idx // grid
				local x = (cx + 0.5) / grid * 2 * half - half
				local z = (cz + 0.5) / grid * 2 * half - half
				local b = WorldShape.BiomeAt(x, z)
				counts[b] = (counts[b] or 0) + 1
			end
		end
	end
	local seen = {}
	for b, n in counts do
		-- (a few cells over the water from a border don't count: you have to have walked around in it)
		if n >= 10 or (b == "Fracture" and n >= 3) then
			seen[b] = true
		end
	end
	for _, def in Landmarks do
		if data.Landmarks and data.Landmarks[def.Id] then
			seen[def.Biome] = true
		end
	end
	for id in data.FieldLogs or {} do
		local def = FieldLogs.ById and FieldLogs.ById[id]
		if def and def.Biome then
			seen[def.Biome] = true
		end
	end
	for caveId in (data.Mining and data.Mining.Found) or {} do
		local c = Mining.CaveById[caveId]
		if c then
			seen[c.Biome] = true
		end
	end
	return seen
end

local function migrate(player: Player, data)
	local e = explorer(data)
	if data.Explorer.Migrated then
		return
	end
	e.Migrated = true
	local xp = 0
	for _, entry in (data.Classes and data.Classes.Owned) or {} do
		if type(entry) == "table" then
			xp += classTotal(entry)
		end
	end
	for oreId, n in (data.Mining and data.Mining.Mined) or {} do
		local ore = Mining.Ores[oreId]
		if ore and type(n) == "number" then
			xp += n * (ore.XP or 0) * Levels.XP.OreMult -- (Mined counts veins broken)
		end
	end
	for fishId, n in (data.Fishing and data.Fishing.Caught) or {} do
		if type(n) == "number" then
			xp += n * fishXP(fishId)
		end
	end
	local function count(t): number
		local n = 0
		for _ in t or {} do
			n += 1
		end
		return n
	end
	xp += count(data.Landmarks) * Levels.XP.Landmark
	xp += count(data.FieldLogs) * Levels.XP.FieldLog
	xp += count(data.Mining and data.Mining.Found) * Levels.XP.Cave
	xp += ((data.Stats and data.Stats.NightsSurvived) or 0) * Levels.XP.NightSurvived
	xp = math.floor(xp)
	e.Total = xp
	e.Level = 1
	e.XP = xp
	while e.Level < Levels.Max and e.XP >= Levels.XPFor(e.Level) do
		e.XP -= Levels.XPFor(e.Level)
		e.Level += 1
	end
	if e.Level >= Levels.Max then
		e.XP = 0
	end
	-- every biome they had already been to stays open
	local kept = {}
	for b in visitedBiomes(data) do
		local need = Levels.Biomes[b]
		if b == "Fracture" or (need and need > e.Level) then
			e.Unlocked[b] = true
			table.insert(kept, Levels.BiomeName(b))
		end
	end
	player:SetAttribute("ExplorerMigratedXP", xp)
	if xp > 0 then
		task.delay(8, function()
			if player.Parent == Players then
				Net.Get("Notify"):FireClient(player, {
					Kind = "Reward",
					Text = `NEW: EXPLORER LEVEL! Your adventures so far put you at Level {e.Level}.`
						.. (if #kept > 0 then ` Biomes you already explored stay open.` else ""),
				})
			end
		end)
	end
end

LevelService.Migrate = migrate

-- XP hooks --------------------------------------------------------------------------------------------

local function hook()
	local X = Levels.XP
	local function try(fn)
		local ok, err = pcall(fn)
		if not ok then
			warn("[LevelService] hook failed:", err)
		end
	end
	try(function()
		require(Services.MiningService).Mined:Connect(function(player, oreId)
			local ore = Mining.Ores[oreId]
			if ore then
				LevelService.AddXP(player, (ore.XP or 6) * X.OreMult, "Mining")
			end
		end)
		require(Services.MiningService).GuardianBeaten:Connect(function(player)
			LevelService.AddXP(player, X.Guardian, "Guardian", { Raw = true })
		end)
	end)
	try(function()
		require(Services.FishingService).Caught:Connect(function(player, catch)
			if type(catch) ~= "table" then
				return
			end
			local amount = 0
			if catch.Kind == "Fish" then
				amount = fishXP(catch.Id)
			elseif catch.Kind == "Material" then
				amount = if catch.Boss then X.BossMaterial else X.Material
			elseif catch.Kind == "Treasure" then
				amount = X.Treasure
			elseif catch.Kind == "Gun" then
				amount = X.FishGun
			end
			LevelService.AddXP(player, amount, "Fishing")
		end)
	end)
	try(function()
		local R = require(Services.ResourceService)
		R.FossilDug:Connect(function(player)
			LevelService.AddXP(player, X.Fossil, "Fossil")
		end)
		R.AmberMined:Connect(function(player)
			LevelService.AddXP(player, X.Amber, "Amber")
		end)
		R.EggStolen:Connect(function(player)
			LevelService.AddXP(player, X.Egg, "Egg")
		end)
	end)
	try(function()
		local E = require(Services.ExplorationService)
		E.LandmarkDiscovered:Connect(function(player)
			LevelService.AddXP(player, X.Landmark, "Landmark", { Raw = true })
		end)
		E.FieldLogFound:Connect(function(player)
			LevelService.AddXP(player, X.FieldLog, "Field Log", { Raw = true })
		end)
		E.CaveDiscovered:Connect(function(player)
			LevelService.AddXP(player, X.Cave, "Cave", { Raw = true })
		end)
	end)
	try(function()
		require(Services.SupplyDropService).DropOpened:Connect(function(player)
			LevelService.AddXP(player, X.SupplyDrop, "Supply Drop")
		end)
	end)
	try(function()
		require(Services.DownedService).Revived:Connect(function(_, reviver)
			if typeof(reviver) == "Instance" and reviver:IsA("Player") then
				LevelService.AddXP(reviver, X.Revive, "Revive")
			end
		end)
	end)
end

-- Helping beat a night boss (HuntService): bonus XP by biome tier, and a Magma boss opens The Fracture.
function LevelService.BossBeaten(player: Player, bossId: string, biome: string?)
	local tier = (biome and Biomes.List[biome] and Biomes.List[biome].Tier) or 1
	LevelService.AddXP(player, Levels.XP.Boss[math.clamp(tier, 1, #Levels.XP.Boss)], "Boss", { Raw = true })
	pcall(function()
		require(Services.JourneyService).BossBeaten(player)
	end)
	if Levels.FractureBosses[bossId] then
		LevelService.UnlockBiome(player, "Fracture", "You helped beat a Magma boss. Something cracked open in the far corner of the map...")
	end
end

function LevelService.Init()
	local function loaded(player: Player, data)
		migrate(player, data)
		mirror(player, data)
		DataService.Replicate(player, "Explorer")
	end
	DataService.ProfileLoaded:Connect(loaded)
	for _, p in Players:GetPlayers() do
		local data = DataService.GetData(p)
		if data then
			loaded(p, data)
		end
	end
	-- hook the activity signals once every service is up (some load after this one)
	task.spawn(function()
		while not ReplicatedStorage:GetAttribute("ServerReady") do
			task.wait(0.2)
		end
		hook()
	end)
end

return LevelService
