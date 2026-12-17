-- RetentionService (v99): reasons to come back tomorrow.
--  * Free supply crate every Quests.FreeCrate.Hours (real time). Credits, maybe Amber / Shards and
--    a chance of a free nursery egg. Player attribute CrateReadyAt (unix time) drives the HUD timer.
--  * Boss Calendar bounty: the first time each day you help kill TODAY's featured boss
--    (Modules/Calendar.BossToday) you also get Quests.BossBounty and a double boss material.
--    ReplicatedStorage attributes BossToday / BossTomorrow / BossNext for the UI.
--  * Weekly stats (data.WeeklyStats) for the weekly leaderboards; they reset each Monday 00:00 UTC.
--    Top 10 on a board last week get Quests.WeeklyPrizes the next time they join.
--  * Friends: a "your friend is here" toast for both, and a rescue reward for reviving someone
--    (bigger when it's your friend). The Credits bonus itself is QuestService's SquadBonus.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Quests = require(Shared.Config.Quests)
local DinosConfig = require(Shared.Config.Dinos)
local Nursery = require(Shared.Config.Nursery)
local Calendar = require(Shared.Modules.Calendar)
local Net = require(Shared.Modules.Net)

local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local RewardService = require(Services.RewardService)

local RetentionService = {}

local function result(ok: boolean, message: string, extra: { [string]: any }?)
	local r = { Ok = ok, Message = message }
	for k, v in extra or {} do
		r[k] = v
	end
	return r
end

-- Weekly stats -------------------------------------------------------------------------------------------

local function weekly(data)
	local w = data.WeeklyStats
	local week = Calendar.Week()
	if w.Week ~= week then
		-- (last week's prizes are checked on join before this reset happens)
		w.Week = week
		w.Kills, w.BiggestKill, w.BossDamage, w.Rings = 0, 0, 0, 0
	end
	return w
end

function RetentionService.Record(player: Player, stat: string, amount: number)
	local data = DataService.GetData(player)
	if not data then
		return
	end
	local w = weekly(data)
	if stat == "BiggestKill" then
		w.BiggestKill = math.max(w.BiggestKill, amount)
	else
		w[stat] = (w[stat] or 0) + amount
	end
end

-- Prize for last week's top 10 (needs DataStores; quietly skipped in Studio without API access).
local function payWeeklyPrizes(player: Player, data)
	local w = data.WeeklyStats
	local lastWeek = w.Week
	if lastWeek == 0 or lastWeek >= Calendar.Week() or w.RewardedWeek == lastWeek then
		return
	end
	w.RewardedWeek = lastWeek
	local best: number? = nil
	local bestBoard = ""
	for _, board in Quests.WeeklyBoards do
		local ok, page = pcall(function()
			local store = DataStoreService:GetOrderedDataStore(`PH_LBW_{board.Id}_{lastWeek}`)
			return store:GetSortedAsync(false, 10):GetCurrentPage()
		end)
		if ok then
			for rank, entry in page do
				if tonumber(entry.key) == player.UserId and (entry.value or 0) > 0 and (not best or rank < best) then
					best, bestBoard = rank, board.Title
				end
			end
		end
	end
	if not best then
		return
	end
	for _, prize in Quests.WeeklyPrizes do
		if best <= prize.Rank then
			task.delay(6, function()
				if player.Parent then
					RewardService.Grant(player, prize.Reward, "WeeklyPrize", { TimeOfDay = false, Exact = true, Text = `LAST WEEK: #{best} {bestBoard}!` })
				end
			end)
			break
		end
	end
end

-- Free crate -------------------------------------------------------------------------------------------------

local function pickEgg(): string
	local total = 0
	for _, e in Quests.FreeCrate.Eggs do
		total += e[2]
	end
	local roll = math.random() * total
	for _, e in Quests.FreeCrate.Eggs do
		roll -= e[2]
		if roll <= 0 then
			return e[1]
		end
	end
	return Quests.FreeCrate.Eggs[1][1]
end

local function claimCrate(player: Player)
	local data = DataService.GetData(player)
	if not data then
		return result(false, "Unavailable.")
	end
	local now = os.time()
	if now < data.FreeCrate.NextAt then
		return result(false, `Next free crate in {Calendar.Format(data.FreeCrate.NextAt - now)}.`)
	end
	local cfg = Quests.FreeCrate
	data.FreeCrate.NextAt = now + cfg.Hours * 3600
	player:SetAttribute("CrateReadyAt", data.FreeCrate.NextAt)

	local grant = { Credits = math.random(cfg.Credits[1], cfg.Credits[2]) }
	local lines = { { Kind = "Credits", Text = `{grant.Credits} Credits` } }
	if math.random() < cfg.Amber[1] then
		grant.Amber = math.random(cfg.Amber[2], cfg.Amber[3])
		table.insert(lines, { Kind = "Amber", Text = `{grant.Amber} Amber` })
	end
	if math.random() < cfg.FossilShards[1] then
		grant.FossilShards = math.random(cfg.FossilShards[2], cfg.FossilShards[3])
		table.insert(lines, { Kind = "FossilShards", Text = `{grant.FossilShards} Fossil Shards` })
	end
	if math.random() < cfg.EggChance then
		local species = pickEgg()
		local NurseryService = require(Services.NurseryService)
		local name = "Dino"
		for _, e in Nursery.Eggs do
			if e.Species == species then
				name = e.Name
			end
		end
		if NurseryService.GiveEgg(player, species) then
			NurseryService.Publish(player)
			table.insert(lines, { Kind = "Egg", Text = `A {string.upper(name)} EGG! It's in your Nursery.`, Rare = true })
		else
			grant.Credits += cfg.EggFallbackCredits
			table.insert(lines, { Kind = "Egg", Text = `A {name} egg (nests full: +{cfg.EggFallbackCredits} Credits)`, Rare = true })
		end
	end
	RewardService.Grant(player, grant, "FreeCrate", { TimeOfDay = false, Exact = true, Text = "FREE SUPPLY CRATE" })
	return result(true, "", { Rewards = lines, NextAt = data.FreeCrate.NextAt })
end

-- Playtime gifts (v154) ----------------------------------------------------------------------------------------
-- Quests.PlayGifts: the longer you play today, the more gifts. Time counts while you're in the game with a
-- character (Roblox kicks idle players after 20 minutes, so AFK can't farm it). Resets each UTC day.
-- Player attributes: GiftIndex (next gift number, nil when all are open) and GiftReadyAt (server time).

local function giftState(data)
	local g = data.PlayGifts
	local day = os.time() // 86400
	if g.Day ~= day then
		g.Day, g.Seconds, g.Claimed = day, 0, 0
	end
	return g
end

local function publishGift(player: Player, data)
	local g = giftState(data)
	-- (v154 rewards window: every gift's timer = GiftStart + its minutes; GiftClaimed = gifts opened today)
	player:SetAttribute("GiftClaimed", g.Claimed)
	local start = workspace:GetServerTimeNow() - g.Seconds
	local oldStart = player:GetAttribute("GiftStart")
	if type(oldStart) ~= "number" or math.abs(oldStart - start) > 2 then
		player:SetAttribute("GiftStart", start)
	end
	local nextGift = Quests.PlayGifts[g.Claimed + 1]
	if not nextGift then
		player:SetAttribute("GiftIndex", nil)
		player:SetAttribute("GiftReadyAt", nil)
		return
	end
	player:SetAttribute("GiftIndex", g.Claimed + 1)
	local at = workspace:GetServerTimeNow() + math.max(0, nextGift.Minutes * 60 - g.Seconds)
	local old = player:GetAttribute("GiftReadyAt")
	if type(old) ~= "number" or math.abs(old - at) > 2 then
		player:SetAttribute("GiftReadyAt", at)
	end
end

local GIFT_NAMES = { Credits = "Credits", Amber = "Amber", FossilShards = "Fossil Shards" }
local function claimGift(player: Player)
	local data = DataService.GetData(player)
	if not data then
		return result(false, "Unavailable.")
	end
	local g = giftState(data)
	local gift = Quests.PlayGifts[g.Claimed + 1]
	if not gift then
		return result(false, "That's every gift for today! Come back tomorrow.")
	end
	if g.Seconds < gift.Minutes * 60 - 6 then -- (time is counted in 5 s steps)
		return result(false, "Not yet! Keep playing.")
	end
	g.Claimed += 1
	local grant, lines = {}, {}
	for _, kind in { "Credits", "Amber", "FossilShards" } do
		if gift[kind] then
			grant[kind] = gift[kind]
			table.insert(lines, { Kind = kind, Text = `{gift[kind]} {GIFT_NAMES[kind]}` })
		end
	end
	RewardService.Grant(player, grant, "PlayGift", { TimeOfDay = false, Exact = true, Text = `GIFT {g.Claimed}/{#Quests.PlayGifts}` })
	publishGift(player, data)
	return result(true, "", { Rewards = lines, Index = g.Claimed })
end

local function giftLoop()
	local STEP = 5
	while true do
		task.wait(STEP)
		for _, player in Players:GetPlayers() do
			local data = DataService.GetData(player)
			if data then
				local g = giftState(data)
				if player.Character and Quests.PlayGifts[g.Claimed + 1] then
					g.Seconds += STEP
				end
				publishGift(player, data)
			end
		end
	end
end

-- Boss Calendar ------------------------------------------------------------------------------------------------

local function publishCalendar()
	local day = Calendar.Day()
	ReplicatedStorage:SetAttribute("BossToday", Calendar.BossFor(day))
	ReplicatedStorage:SetAttribute("BossTomorrow", Calendar.BossFor(day + 1))
	ReplicatedStorage:SetAttribute("BossNext", Calendar.BossFor(day + 2))
end

function RetentionService.BossKilled(player: Player, bossId: string, bossName: string)
	local data = DataService.GetData(player)
	if not data or bossId ~= Calendar.BossToday() then
		return
	end
	local day = Calendar.Day()
	if data.BossBounty.Day == day then
		return
	end
	data.BossBounty.Day = day
	DataService.Replicate(player, "BossBounty")
	task.delay(3, function()
		if not player.Parent then
			return
		end
		RewardService.Grant(player, Quests.BossBounty, "BossBounty", { TimeOfDay = false, Exact = true, Text = `DAILY BOUNTY: {string.upper(bossName)}` })
		-- the featured boss's material, doubled
		pcall(function()
			local Loot = require(Shared.Config.Loot)
			local mat = Loot.BossMaterial[bossId]
			if mat then
				require(Services.LootService).AddMaterials(player, { [mat] = Loot.Boss.MaterialMin }, "BossBounty")
			end
		end)
	end)
end

-- Friends ------------------------------------------------------------------------------------------------------

local function areFriends(a: Player, b: Player): boolean
	local ok, yes = pcall(function()
		return a:IsFriendsWith(b.UserId)
	end)
	return ok and yes == true
end

function RetentionService.Init()
	Net.OnServerInvoke("Retention", 2, 4, function(player, action)
		if action == "ClaimCrate" then
			return claimCrate(player)
		elseif action == "ClaimGift" then
			return claimGift(player)
		end
		return result(false, "Unknown action.")
	end)
	task.spawn(giftLoop)

	DataService.ProfileLoaded:Connect(function(player, data)
		player:SetAttribute("CrateReadyAt", data.FreeCrate.NextAt)
		publishGift(player, data)
		task.spawn(function()
			pcall(payWeeklyPrizes, player, data)
			weekly(data)
		end)
		DataService.Replicate(player, "BossBounty")
	end)

	-- weekly stats
	local HuntService = require(Services.HuntService)
	HuntService.Killed:Connect(function(player, species)
		RetentionService.Record(player, "Kills", 1)
		local def = DinosConfig.List[species]
		if def then
			RetentionService.Record(player, "BiggestKill", def.Size)
		end
	end)
	require(Services.DamageService).Damaged:Connect(function(target, dealt, info)
		if info and info.Player and target:GetAttribute("Boss") and dealt > 0 then
			RetentionService.Record(info.Player, "BossDamage", math.floor(dealt))
		end
	end)

	-- boss calendar (refresh every 10 min so it rolls over at midnight UTC)
	publishCalendar()
	task.spawn(function()
		while true do
			task.wait(600)
			publishCalendar()
		end
	end)

	-- friends: hello toasts + rescue rewards
	Players.PlayerAdded:Connect(function(player)
		task.wait(6)
		if not player.Parent then
			return
		end
		local pct = math.floor(Quests.SquadBonusPerFriend * 100 + 0.5)
		for _, other in Players:GetPlayers() do
			if other ~= player and areFriends(player, other) then
				RewardService.Toast(player, `Your friend {other.DisplayName} is here! +{pct}% Credits while you play together.`, "Reward")
				RewardService.Toast(other, `Your friend {player.DisplayName} just joined! +{pct}% Credits while you play together.`, "Reward")
			end
		end
	end)
	local DownedService = require(Services.DownedService)
	DownedService.Revived:Connect(function(player, reviver)
		if typeof(reviver) ~= "Instance" or not reviver:IsA("Player") or reviver == player then
			return
		end
		local friends = areFriends(player, reviver)
		local amount = math.floor(Quests.RescueReward * (if friends then Quests.RescueFriendMult else 1))
		RewardService.Grant(reviver, { Credits = amount }, "Rescue", { TimeOfDay = false, Exact = true, Text = if friends then "SAVED YOUR FRIEND!" else "RESCUE BONUS" })
		RewardService.Toast(player, `{reviver.DisplayName} saved you!`, "Reward")
	end)
end

return RetentionService
