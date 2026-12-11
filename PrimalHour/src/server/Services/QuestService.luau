-- QuestService: daily contracts (3/day, same for everyone), the weekly expedition chain,
-- the daily login streak, nights survived, and the squad bonus (+10% Credits per friend
-- in the server, capped at +30%).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Quests = require(Shared.Config.Quests)
local DinosConfig = require(Shared.Config.Dinos)
local Net = require(Shared.Modules.Net)

local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local RewardService = require(Services.RewardService)
local DayNightService = require(Services.DayNightService)

local QuestService = {}
QuestService.NightSurvived = require(Shared.Modules.Signal).new() -- (player) v138 (Journey)

local DAY = 86400

local function today(): number
	return math.floor(os.time() / DAY)
end

local function thisWeek(): number
	return math.floor((os.time() + 3 * DAY) / (7 * DAY)) -- weeks start on Monday
end

-- Same 3 contracts for everyone on a given day.
local function rollDaily(day: number): { number }
	local rng = Random.new(day * 7919)
	local picks = {}
	while #picks < Quests.DailyCount do
		local i = rng:NextInteger(1, #Quests.DailyPool)
		if not table.find(picks, i) then
			table.insert(picks, i)
		end
	end
	return picks
end

local function ensureFresh(data)
	local day = today()
	if data.Contracts.Day ~= day then
		data.Contracts.Day = day
		data.Contracts.List = {}
		for _, poolIndex in rollDaily(day) do
			table.insert(data.Contracts.List, { Pool = poolIndex, Progress = 0, Done = false, Claimed = false, Seen = {} })
		end
	end
	local week = thisWeek()
	if data.Weekly.Week ~= week then
		data.Weekly = { Week = week, Step = 1, Progress = 0, Claimed = false }
	end
end

local function matches(def, kind: string, info): boolean
	if def.Type ~= kind then
		return false
	end
	if def.Species and def.Species ~= info.Species then
		return false
	end
	if def.Night and not info.Night then
		return false
	end
	if def.Ore and def.Ore ~= info.Ore then
		return false
	end
	if def.Danger and info.Species then
		local d = DinosConfig.List[info.Species]
		if not d or d.Danger ~= def.Danger then
			return false
		end
	end
	return true
end

-- Record progress for a player. info: { Species?, Night?, Amount? }
function QuestService.Record(player: Player, kind: string, info: { [string]: any }?)
	info = info or {}
	local data = DataService.GetData(player)
	if not data then
		return
	end
	ensureFresh(data)
	local amount = info.Amount or 1
	local changed = false
	-- v138: Daily Contracts open at Explorer Level 2 (Config.Levels.Features)
	local contractsOpen = (data.Explorer and data.Explorer.Level or 1) >= (require(Shared.Config.Levels).Features.Contracts or 1)
	for _, c in data.Contracts.List do
		local def = Quests.DailyPool[c.Pool]
		if contractsOpen and def and not c.Done and matches(def, kind, info) then
			-- "3 different dinos" photo contracts count each species once
			if def.Type == "Photo" and not def.Species and info.Species then
				c.Seen = c.Seen or {}
				if c.Seen[info.Species] then
					continue
				end
				c.Seen[info.Species] = true
			end
			c.Progress = math.min(def.Need, c.Progress + amount)
			changed = true
			if c.Progress >= def.Need then
				c.Done = true
				RewardService.Toast(player, `CONTRACT COMPLETE: {def.Text}. Claim it in the Quests app.`, "Reward")
			end
		end
	end
	local w = data.Weekly
	local step = Quests.Weekly.Steps[w.Step]
	if step and matches(step, kind, info) then
		w.Progress = math.min(step.Need, w.Progress + amount)
		changed = true
		if w.Progress >= step.Need then
			w.Step += 1
			w.Progress = 0
			RewardService.Toast(player, `EXPEDITION STEP DONE: {step.Text}`, "Reward")
		end
	end
	if changed then
		DataService.Replicate(player, "Contracts")
		DataService.Replicate(player, "Weekly")
	end
end

-- Login streak ----------------------------------------------------------------------------------------

-- Daily supply: which streak day is next, and can it be claimed today?
local function streakState(data): (number, boolean)
	local day = today()
	local s = data.DailyStreak
	if s.LastClaimDay == day then
		return s.Count, false
	end
	-- missing a day resets the streak
	return if s.LastClaimDay == day - 1 then s.Count + 1 else 1, true
end

local function publishStreak(player: Player, data)
	local nextCount, claimable = streakState(data)
	player:SetAttribute("StreakDay", (nextCount - 1) % #Quests.Streak + 1)
	player:SetAttribute("StreakCount", nextCount)
	player:SetAttribute("StreakClaimable", claimable)
end

function QuestService.RefreshStreak(player: Player)
	local data = DataService.GetData(player)
	if data then
		publishStreak(player, data)
	end
end

local function claimStreak(player: Player, data)
	local nextCount, claimable = streakState(data)
	if not claimable then
		return false, "Already claimed today. Come back tomorrow."
	end
	local s = data.DailyStreak
	s.Count = nextCount
	s.LastClaimDay = today()
	local reward = Quests.Streak[(s.Count - 1) % #Quests.Streak + 1]
	local currencies = {}
	for _, k in { "Credits", "Amber", "FossilShards" } do
		if reward[k] then
			currencies[k] = reward[k]
		end
	end
	-- items: whatever doesn't fit in your stack is paid out in Credits instead
	local ItemService = require(script.Parent.ItemService)
	local Consumables = require(Shared.Config.Consumables)
	for id, n in reward.Items or {} do
		local def = Consumables[id]
		for _ = 1, n do
			if not ItemService.GiveConsumable(player, id, 1) and def then
				currencies.Credits = (currencies.Credits or 0) + def.Cost
			end
		end
	end
	RewardService.Grant(player, currencies, "Streak", { TimeOfDay = false, Exact = true, Text = `DAILY SUPPLY · DAY {s.Count}` })
	if reward.Cosmetic and not data.Cosmetics.Owned[reward.Cosmetic] then
		data.Cosmetics.Owned[reward.Cosmetic] = true
		DataService.Replicate(player, "Cosmetics")
		RewardService.Toast(player, "Chronos Cache: Amber Stalker outfit unlocked!", "Reward")
	end
	DataService.Replicate(player, "DailyStreak")
	publishStreak(player, data)
	return true, `Day {s.Count} supply claimed: {reward.Text}.`
end
-- Nights survived ------------------------------------------------------------------------------------------

local nightRoster: { [Player]: boolean } = {}

-- Squad bonus ------------------------------------------------------------------------------------------------

local friendCache: { [Player]: { [number]: boolean } } = {}

local function countFriends(player: Player): number
	local n = 0
	local cache = friendCache[player]
	if not cache then
		return 0
	end
	for _, other in Players:GetPlayers() do
		if other ~= player and cache[other.UserId] then
			n += 1
		end
	end
	return n
end

local function refreshFriends()
	for _, player in Players:GetPlayers() do
		friendCache[player] = friendCache[player] or {}
		for _, other in Players:GetPlayers() do
			if other ~= player and friendCache[player][other.UserId] == nil then
				local ok, isFriend = pcall(function()
					return player:IsFriendsWith(other.UserId)
				end)
				friendCache[player][other.UserId] = ok and isFriend == true
			end
		end
		local bonus = math.min(Quests.SquadBonusCap, countFriends(player) * Quests.SquadBonusPerFriend)
		player:SetAttribute("SquadBonus", bonus)
	end
end

-- Actions -----------------------------------------------------------------------------------------------------

local function result(ok, message)
	return { Ok = ok, Message = message }
end

local function claim(player: Player, index: any)
	local data = DataService.GetData(player)
	if not data then
		return result(false, "Unavailable.")
	end
	ensureFresh(data)
	if index == "Weekly" then
		local w = data.Weekly
		if w.Step <= #Quests.Weekly.Steps then
			return result(false, "Finish every expedition step first.")
		end
		if w.Claimed then
			return result(false, "Already claimed this week.")
		end
		w.Claimed = true
		RewardService.Grant(player, Quests.Weekly.Reward, "Weekly", { TimeOfDay = false, Text = "EXPEDITION COMPLETE" })
		require(Services.LevelService).AddXP(player, require(Shared.Config.Levels).XP.Weekly, "Weekly", { Raw = true })
		DataService.Replicate(player, "Weekly")
		return result(true, "Expedition reward claimed!")
	end
	local c = type(index) == "number" and data.Contracts.List[index]
	if not c then
		return result(false, "Unknown contract.")
	end
	if not c.Done then
		return result(false, "Not finished yet.")
	end
	if c.Claimed then
		return result(false, "Already claimed.")
	end
	c.Claimed = true
	local def = Quests.DailyPool[c.Pool]
	RewardService.Grant(player, def.Reward, "Contract", { TimeOfDay = false, Text = "CONTRACT PAID" })
	require(Services.LevelService).AddXP(player, require(Shared.Config.Levels).XP.Contract, "Contract", { Raw = true })
	DataService.Replicate(player, "Contracts")
	return result(true, "Contract paid.")
end

function QuestService.Init()
	DataService.ProfileLoaded:Connect(function(player, data)
		ensureFresh(data)
		DataService.Replicate(player, "Contracts")
		DataService.Replicate(player, "Weekly")
		publishStreak(player, data)
	end)

	Net.OnServerInvoke("Quest", 4, 10, function(player, action, index)
		if action == "Claim" then
			return claim(player, index)
		elseif action == "ClaimStreak" then
			local data = DataService.GetData(player)
			if not data then
				return result(false, "Unavailable.")
			end
			local ok, message = claimStreak(player, data)
			return result(ok, message)
		end
		return result(false, "Unknown action.")
	end)

	-- event hooks
	local HuntService = require(Services.HuntService)
	local ExplorationService = require(Services.ExplorationService)
	local ResourceService = require(Services.ResourceService)
	local SupplyDropService = require(Services.SupplyDropService)
	local DamageService = require(Services.DamageService)
	local DownedService = require(Services.DownedService)

	HuntService.Killed:Connect(function(player, species, isNight)
		QuestService.Record(player, "Kill", { Species = species, Night = isNight })
	end)
	HuntService.Captured:Connect(function(player, species, isNight)
		QuestService.Record(player, "Capture", { Species = species, Night = isNight })
	end)
	HuntService.Photographed:Connect(function(player, species)
		QuestService.Record(player, "Photo", { Species = species })
	end)
	SupplyDropService.DropOpened:Connect(function(player, _, isNight)
		QuestService.Record(player, "SupplyDrop", { Night = isNight })
	end)
	ExplorationService.LandmarkDiscovered:Connect(function(player)
		QuestService.Record(player, "Landmark")
	end)
	ExplorationService.FieldLogFound:Connect(function(player)
		QuestService.Record(player, "FieldLog")
	end)
	ResourceService.AmberMined:Connect(function(player)
		QuestService.Record(player, "Amber")
	end)
	ResourceService.FossilDug:Connect(function(player)
		QuestService.Record(player, "Fossil")
	end)
	-- v116 cave contracts
	local MiningService = require(Services.MiningService)
	MiningService.Mined:Connect(function(player, oreId)
		QuestService.Record(player, "Mine", { Ore = oreId })
	end)
	MiningService.Perfect:Connect(function(player)
		QuestService.Record(player, "Perfect")
	end)
	MiningService.GuardianBeaten:Connect(function(player)
		QuestService.Record(player, "Guardian")
	end)
	ExplorationService.CaveDiscovered:Connect(function(player)
		QuestService.Record(player, "Cave")
	end)
	RewardService.Granted:Connect(function(player, granted)
		if granted.Credits then
			QuestService.Record(player, "EarnCredits", { Amount = granted.Credits })
		end
	end)
	DamageService.Damaged:Connect(function(target, amount, info)
		local species = target:GetAttribute("Species")
		local def = species and DinosConfig.List[species]
		if info.Player and def and def.Danger == "Apex" then
			QuestService.Record(info.Player, "ApexDamage", { Amount = math.floor(amount) })
		end
	end)

	-- nights survived: in the server for the whole night without dying
	DayNightService.PhaseChanged:Connect(function(phase)
		if phase == "Night" then
			table.clear(nightRoster)
			for _, p in Players:GetPlayers() do
				nightRoster[p] = true
			end
		elseif phase == "Dawn" then
			for p in nightRoster do
				local data = p.Parent and DataService.GetData(p)
				if data then
					data.Stats.NightsSurvived += 1
					QuestService.Record(p, "SurviveNight")
					RewardService.Toast(p, `NIGHT SURVIVED ({data.Stats.NightsSurvived} total)`, "Reward")
					-- v138: Explorer XP, and the Journey's "survive a night" steps
					require(Services.LevelService).AddXP(p, require(Shared.Config.Levels).XP.NightSurvived, "Night", { Raw = true })
					QuestService.NightSurvived:Fire(p)
				end
			end
			table.clear(nightRoster)
		end
	end)
	DownedService.Died:Connect(function(player)
		nightRoster[player] = nil
	end)

	-- squad bonus on Credits
	RewardService.AddModifier(function(player, kind)
		if kind == "Credits" then
			return 1 + (player:GetAttribute("SquadBonus") or 0)
		end
		return 1
	end)
	Players.PlayerAdded:Connect(function()
		task.delay(3, refreshFriends)
	end)
	Players.PlayerRemoving:Connect(function(player)
		friendCache[player] = nil
		nightRoster[player] = nil
		task.defer(refreshFriends)
	end)
	task.delay(3, refreshFriends)
end

return QuestService
