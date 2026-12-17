-- JourneyService (v138): the Journey (Config.Journey). Once the tutorial is done there is always ONE
-- goal: hunt here, find that landmark, explore this cave, reach Level N to open the next biome.
--
-- data.Journey = { Chapter, Step, Progress } is mirrored to the player attribute "Journey"
-- ("chapter:step:progress", or "done"); TutorialUI turns into the Journey tracker and marker.
-- Every step pays its chapter's Reward (Explorer XP + Credits), every chapter its Bonus.
-- Net "Journey": c->s ("Skip") skips an optional step; s->c ("StepDone", chapter, step, reward) and
-- ("ChapterDone", chapter, bonus).
-- A rebirth starts the Journey over (RebirthService calls JourneyService.Reset).

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Journey = require(Shared.Config.Journey)
local Mining = require(Shared.Config.Mining)
local Net = require(Shared.Modules.Net)

local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local RewardService = require(Services.RewardService)

local JourneyService = {}

local CHAPTERS = #Journey.Chapters

-- the analytics step number of every step, counted across all chapters (Journey funnel, max 100)
local FLAT = {} :: { [string]: number }
do
	local n = 0
	for c, chapter in Journey.Chapters do
		for s in chapter.Steps do
			n += 1
			FLAT[c .. ":" .. s] = n
		end
	end
end

local function tutorialDone(data): boolean
	return (tonumber(data.Tutorial) or 0) > #require(Services.TutorialService).Steps
end

local function state(data)
	local j = data.Journey
	if type(j) ~= "table" then
		j = { Chapter = 1, Step = 1, Progress = 0 }
		data.Journey = j
	end
	j.Chapter = math.clamp(math.floor(tonumber(j.Chapter) or 1), 1, CHAPTERS + 1)
	j.Step = math.max(1, math.floor(tonumber(j.Step) or 1))
	j.Progress = math.max(0, math.floor(tonumber(j.Progress) or 0))
	return j
end

local function mirror(player: Player, data)
	if not tutorialDone(data) then
		player:SetAttribute("Journey", nil)
		return
	end
	local j = state(data)
	player:SetAttribute("Journey", if j.Chapter > CHAPTERS then "done" else `{j.Chapter}:{j.Step}:{j.Progress}`)
end

local function level(player: Player): number
	return require(Services.LevelService).Level(player)
end

local function owns(data, def): boolean
	local function any(list, want: string, skip: string?): boolean
		for id, v in list or {} do
			if v and id ~= skip and (want == "Any" or want == id) then
				return true
			end
		end
		return false
	end
	if def.Rod then
		return any(data.Fishing and data.Fishing.Rods, def.Rod)
	elseif def.Pick then
		return any(data.Mining and data.Mining.Pickaxes, def.Pick, "StonePick")
	elseif def.Weapon then
		return data.Weapons and data.Weapons[def.Weapon] ~= nil
	elseif def.Gadget then
		return data.Gadgets and data.Gadgets[def.Gadget] == true
	end
	return false
end

-- Goals that are about how things ARE (not something you do) are done the moment they're true.
local function satisfied(player: Player, data, def): boolean
	local kind = def.Kind
	if kind == "Level" then
		return level(player) >= def.Level
	elseif kind == "Landmark" then
		return data.Landmarks ~= nil and data.Landmarks[def.Id] ~= nil
	elseif kind == "Cave" then
		return data.Mining ~= nil and data.Mining.Found ~= nil and data.Mining.Found[def.Id] ~= nil
	elseif kind == "Own" then
		return owns(data, def)
	elseif kind == "Biome" then
		return player:GetAttribute("Biome") == def.Biome
	elseif kind == "Dino" then
		return def.Biome == nil and data.DinoTried == true
	end
	return false
end

local function logStep(player: Player, data, chapter: number, step: number, def)
	local n = FLAT[chapter .. ":" .. step]
	if not n then
		return
	end
	local run = (type(data.Rebirth) == "table" and tonumber(data.Rebirth.Count)) or 0
	pcall(function()
		AnalyticsService:LogFunnelStepEvent(player, "Journey", `{player.UserId}:run{run}`, n, `{Journey.Chapters[chapter].Id} {step}: {def.Title}`)
	end)
end

local settle -- (forward)

local function pay(player: Player, r)
	if not r then
		return
	end
	if r.Credits and r.Credits > 0 then
		RewardService.Grant(player, { Credits = r.Credits }, "Journey", { TimeOfDay = false, Silent = true })
	end
	if r.XP and r.XP > 0 then
		-- (this can level you up, which settles the NEXT step: the state has already moved on)
		require(Services.LevelService).AddXP(player, r.XP, "Journey", { Raw = true })
	end
end

-- Finish the current step (skipped = no reward) and move on.
local function complete(player: Player, data, skipped: boolean?)
	local j = state(data)
	local c0, s0 = j.Chapter, j.Step
	local chapter = Journey.Chapters[c0]
	local def = chapter and chapter.Steps[s0]
	if not def then
		return
	end
	logStep(player, data, c0, s0, def)
	-- move on first, so anything the rewards set off sees the new goal
	local chapterDone = s0 >= #chapter.Steps
	if chapterDone then
		j.Chapter += 1
		j.Step = 1
	else
		j.Step += 1
	end
	j.Progress = 0
	mirror(player, data)
	if not skipped then
		pay(player, chapter.Reward)
		Net.Get("Journey"):FireClient(player, "StepDone", c0, s0, chapter.Reward)
	end
	if chapterDone then
		pay(player, chapter.Bonus)
		Net.Get("Journey"):FireClient(player, "ChapterDone", c0, chapter.Bonus)
	end
	settle(player, data)
end

-- Done straight away if the new goal is already true (you own a rod, you found that cave...).
function settle(player: Player, data)
	if not tutorialDone(data) then
		return
	end
	local j = state(data)
	local c, s = j.Chapter, j.Step
	local def = Journey.Step(c, s)
	-- v152: the capture goal hands you the tool for it. Kids got stuck here: "capture a dino" with
	-- nothing that captures and a 3,500 Credit price tag. The Lullaby Conch lands on your gun bar.
	if def and def.Kind == "Capture" then
		data.Weapons = data.Weapons or {}
		if data.Weapons.LullabyConch == nil then
			data.Weapons.LullabyConch = { Tier = 1 }
			DataService.Replicate(player, "Weapons")
			Net.Get("Notify"):FireClient(player, { Kind = "Pickup", Items = { { "LullabyConch", 1 } }, Sub = "A gift for your Journey", Text = "Lullaby Conch" })
			RewardService.Toast(player, "FREE: a Lullaby Conch! Its song puts dinos to sleep so you can capture them", "Reward")
		end
	end
	if def and satisfied(player, data, def) then
		task.delay(0.6, function()
			-- a row of finished goals pops one by one, not all in the same frame
			local now = state(data)
			if now.Chapter == c and now.Step == s and player.Parent == Players and satisfied(player, data, def) then
				complete(player, data)
			end
		end)
	end
end

-- Something happened: count it if it is the current goal.
--   info: Biome, Species, Night (kills), Cave (mining / guardians), Zone (fishing)
function JourneyService.Progress(player: Player, kind: string, amount: number?, info: { [string]: any }?)
	local data = DataService.GetData(player)
	if not data or not tutorialDone(data) then
		return
	end
	local j = state(data)
	local def = Journey.Step(j.Chapter, j.Step)
	if not def or def.Kind ~= kind then
		return
	end
	local i = info or {}
	if def.Biome and kind ~= "Biome" and i.Biome ~= def.Biome then
		return
	end
	if def.Species and i.Species ~= def.Species then
		return
	end
	if def.Night and not i.Night then
		return
	end
	if def.Cave and i.Cave ~= def.Cave then
		return
	end
	if def.Zone and i.Zone ~= def.Zone then
		return
	end
	j.Progress += math.max(1, math.floor(amount or 1))
	if j.Progress >= Journey.Need(def) then
		complete(player, data)
	else
		mirror(player, data)
	end
end

-- Check the current goal again (levels, landmarks, caves, owned gear, biome).
function JourneyService.Check(player: Player)
	local data = DataService.GetData(player)
	if data then
		settle(player, data)
	end
end

-- A rebirth: back to chapter 1.
function JourneyService.Reset(player: Player)
	local data = DataService.GetData(player)
	if not data then
		return
	end
	data.Journey = { Chapter = 1, Step = 1, Progress = 0 }
	mirror(player, data)
	settle(player, data)
end

-- Players who levelled before the Journey existed: skip the chapters they have outgrown.
local function catchUp(player: Player, data)
	local j = state(data)
	local lv = level(player)
	while j.Chapter <= CHAPTERS and Journey.Chapters[j.Chapter].EndLevel <= lv do
		j.Chapter += 1
		j.Step = 1
		j.Progress = 0
	end
end

local function hook()
	local function try(fn)
		local ok, err = pcall(fn)
		if not ok then
			warn("[JourneyService] hook failed:", err)
		end
	end
	local function biomeOf(player: Player): string?
		return player:GetAttribute("Biome")
	end
	local function caveOf(player: Player): string?
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local cave = root and Mining.CaveAt(root.Position)
		return cave and cave.Id
	end
	try(function()
		local Hunt = require(Services.HuntService)
		Hunt.Killed:Connect(function(player, species, isNight)
			JourneyService.Progress(player, "Kill", 1, { Biome = biomeOf(player), Species = species, Night = isNight })
		end)
		Hunt.Captured:Connect(function(player, species, isNight)
			JourneyService.Progress(player, "Capture", 1, { Species = species, Night = isNight })
		end)
	end)
	try(function()
		local M = require(Services.MiningService)
		M.Mined:Connect(function(player)
			JourneyService.Progress(player, "Mine", 1, { Cave = caveOf(player) })
		end)
		M.GuardianBeaten:Connect(function(player, caveId)
			JourneyService.Progress(player, "Guardian", 1, { Cave = caveId })
		end)
	end)
	try(function()
		require(Services.FishingService).Caught:Connect(function(player, catch)
			if type(catch) == "table" and catch.Kind == "Fish" then
				JourneyService.Progress(player, "Fish", 1, { Zone = catch.Zone })
			end
		end)
	end)
	try(function()
		require(Services.ResourceService).FossilDug:Connect(function(player)
			JourneyService.Progress(player, "Fossil", 1)
		end)
	end)
	try(function()
		local E = require(Services.ExplorationService)
		E.LandmarkDiscovered:Connect(JourneyService.Check)
		E.CaveDiscovered:Connect(JourneyService.Check)
		E.BiomeChanged:Connect(JourneyService.Check)
	end)
	try(function()
		require(Services.QuestService).NightSurvived:Connect(function(player)
			JourneyService.Progress(player, "Night", 1)
		end)
	end)
	try(function()
		local L = require(Services.LevelService)
		L.LeveledUp:Connect(JourneyService.Check)
	end)
	try(function()
		-- bought or crafted something (rods, pickaxes, weapons, gadgets): "Own" goals
		DataService.Replicated:Connect(function(player, path)
			local top = type(path) == "string" and string.match(path, "^[^%.]+") -- ("Weapons.Machete" -> "Weapons")
			if top == "Fishing" or top == "Mining" or top == "Weapons" or top == "Gadgets" then
				local data = DataService.GetData(player)
				local j = data and state(data)
				local def = j and Journey.Step(j.Chapter, j.Step)
				if def and def.Kind == "Own" then
					JourneyService.Check(player)
				end
			end
		end)
	end)
end

-- Night bosses beaten (HuntService via LevelService.BossBeaten).
function JourneyService.BossBeaten(player: Player)
	JourneyService.Progress(player, "Boss", 1)
end

function JourneyService.Init()
	local function loaded(player: Player, data)
		state(data)
		catchUp(player, data)
		mirror(player, data)
		settle(player, data)
	end
	DataService.ProfileLoaded:Connect(loaded)
	for _, p in Players:GetPlayers() do
		local data = DataService.GetData(p)
		if data then
			loaded(p, data)
		end
	end
	-- the tutorial just finished (or was skipped): the Journey starts
	local function watch(player: Player)
		player:GetAttributeChangedSignal("TutorialStep"):Connect(function()
			local data = DataService.GetData(player)
			if data and tutorialDone(data) and player:GetAttribute("Journey") == nil then
				catchUp(player, data)
				mirror(player, data)
				settle(player, data)
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Net.Get("Journey").OnServerEvent:Connect(function(player, action)
		local data = DataService.GetData(player)
		if not data or not tutorialDone(data) then
			return
		end
		if action == "Skip" then
			local j = state(data)
			local def = Journey.Step(j.Chapter, j.Step)
			if def and def.Optional then
				complete(player, data, true)
			end
		end
	end)
	task.spawn(function()
		while not ReplicatedStorage:GetAttribute("ServerReady") do
			task.wait(0.2)
		end
		hook()
	end)
end

return JourneyService
