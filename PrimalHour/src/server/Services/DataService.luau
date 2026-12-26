-- DataService: session-locked player data via ProfileStore.
-- Every change to money/items goes through this module, on the server only.
-- Currencies are mirrored to Player attributes so the HUD can read them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Server = ServerScriptService.Server
local Shared = ReplicatedStorage.Shared

local ProfileStore = require(Server.Packages.ProfileStore)
local Template = require(Server.Data.Template)
local GameConfig = require(Shared.Config.Game)
local Net = require(Shared.Modules.Net)
local Signal = require(Shared.Modules.Signal)

local DataService = {}
DataService.ProfileLoaded = Signal.new() -- (player, data)
DataService.CurrencyChanged = Signal.new() -- (player, kind, newValue, delta, reason)
DataService.Replicated = Signal.new() -- (player, path) after a part of the data was sent to the client

-- Keys never sent to the client.
local PRIVATE_KEYS = { GrantedReceipts = true }

-- v171 survival: everybody starts a run with nothing, so in the survival place every system works on a
-- throwaway copy (runData). The real save is only touched by DataService.GetSave (SurvivalService pays the
-- prizes into it every sunrise). Kept by UserId, so somebody who drops out gets their things back.
local SURVIVAL = require(Shared.Modules.Place).IsSurvival
local runData: { [number]: any } = {}

local store = ProfileStore.New(GameConfig.DataStoreName, Template)
local profiles: { [Player]: any } = {}
local loadedWaiters: { [Player]: { thread } } = {}

local function deepCopy(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in value do
		copy[k] = deepCopy(v)
	end
	return copy
end

local function snapshot(data)
	local out = {}
	for key, value in data do
		if not PRIVATE_KEYS[key] then
			out[key] = deepCopy(value)
		end
	end
	return out
end

local function freshRun(save)
	local data = deepCopy(Template)
	data.Classes = deepCopy(save.Classes)
	data.Explorer = deepCopy(save.Explorer)
	data.Settings = save.Settings -- (shared on purpose: volume changes are kept)
	data.Tutorial = 6
	data.IntroSeen = true
	data.DinoFreeUsed = true
	data.DinoTried = true
	-- v174: no guns at the start of a run, only an old axe and an old pickaxe
	data.Weapons = { RunAxe1 = { Tier = 1 }, RunPick1 = { Tier = 1 } }
	data.Hotbar = { "RunAxe1", "RunPick1", "", "", "" }
	data.ToolsOnBar = { Pickaxe = true, FishingRod = true }
	return data
end

local function mirrorCurrencies(player: Player, data)
	for kind in GameConfig.Currencies do
		player:SetAttribute(kind, data.Currencies[kind] or 0)
	end
end

local function onPlayerAdded(player: Player)
	local profile = store:StartSessionAsync(`Player_{player.UserId}`, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})

	if profile == nil then
		-- Could not load (another server holds the lock, or DataStores are down).
		if player.Parent == Players then
			player:Kick("PRIMAL HOUR couldn't load your save. Please rejoin in a moment.")
		end
		return
	end

	profile:AddUserId(player.UserId) -- GDPR
	profile:Reconcile()
	DataService.MigrateWeapons(profile.Data)

	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		if player.Parent == Players then
			player:Kick("Your save was opened on another server. Please rejoin.")
		end
	end)

	if player.Parent ~= Players then
		profile:EndSession() -- left while loading
		return
	end

	profiles[player] = profile
	player:SetAttribute("SessionStart", os.time())
	if SURVIVAL then
		if not runData[player.UserId] then
			-- v181: this server may go on with a run that was saved (Survival/Keep): what they had then
			local old = require(script.Parent.Survival.Keep).Player(player.UserId)
			local data = freshRun(profile.Data)
			for key, value in old and old.Data or {} do
				data[key] = value
			end
			runData[player.UserId] = data
		end
	end
	local live = if SURVIVAL then runData[player.UserId] else profile.Data

	mirrorCurrencies(player, live)
	player:SetAttribute("DataLoaded", true)
	Net.Get("DataSnapshot"):FireClient(player, snapshot(live))

	local waiters = loadedWaiters[player]
	loadedWaiters[player] = nil
	if waiters then
		for _, thread in waiters do
			task.spawn(thread, live)
		end
	end
	DataService.ProfileLoaded:Fire(player, live)
end

local function onPlayerRemoving(player: Player)
	local profile = profiles[player]
	if profile then
		local started = player:GetAttribute("SessionStart")
		if typeof(started) == "number" then
			profile.Data.Stats.PlayTime += os.time() - started
		end
		profile:EndSession()
	end
	profiles[player] = nil
	local waiters = loadedWaiters[player]
	loadedWaiters[player] = nil
	if waiters then
		for _, thread in waiters do
			task.spawn(thread, nil)
		end
	end
end

-- v143 Biome Arsenal: the old shop weapons became new biome weapons (Config.Weapons.Renamed). A save
-- that still has an old id gets the new weapon at the same upgrade tier (the higher one if two old guns
-- turn into the same new one); quick bars, loadouts and Field Log blueprints are moved over too. Runs on
-- every load, does nothing once a save holds no old ids.
function DataService.MigrateWeapons(data)
	local WeaponsConfig = require(Shared.Config.Weapons)
	local renamed = WeaponsConfig.Renamed
	local function remap(id)
		return if type(id) == "string" and renamed[id] then renamed[id] else id
	end
	if type(data.Weapons) == "table" then
		for old, new in renamed do
			local entry = data.Weapons[old]
			if entry ~= nil then
				data.Weapons[old] = nil
				local tier = if type(entry) == "table" then entry.Tier or 1 else 1
				local have = data.Weapons[new]
				data.Weapons[new] = { Tier = math.max(tier, if type(have) == "table" then have.Tier or 1 else 0) }
			end
		end
		-- the starter is always yours
		if data.Weapons.BambooPopper == nil then
			data.Weapons.BambooPopper = { Tier = 1 }
		end
	end
	local function remapBar(bar)
		if type(bar) ~= "table" then
			return
		end
		for i, id in bar do
			bar[i] = remap(id)
		end
		-- two old guns that became one new gun: keep the first slot only
		local seen = {}
		for i, id in bar do
			if id ~= "" and seen[id] then
				bar[i] = ""
			end
			seen[id] = true
		end
	end
	remapBar(data.Hotbar)
	for _, loadout in (type(data.Loadouts) == "table" and data.Loadouts) or {} do
		if type(loadout) == "table" then
			remapBar(loadout.Slots)
		end
	end
	if type(data.Blueprints) == "table" then
		for old, new in WeaponsConfig.RenamedBlueprints do
			if data.Blueprints[old] then
				data.Blueprints[old] = nil
				data.Blueprints[new] = true
			end
		end
	end
end

-- Public API ------------------------------------------------------------------

-- Returns the live data table, or nil if not loaded. Never hand this to the client.
function DataService.GetData(player: Player)
	local profile = profiles[player]
	if SURVIVAL then
		return profile and runData[player.UserId]
	end
	return profile and profile.Data
end

-- The real save (the same thing as GetData outside of a survival run).
function DataService.GetSave(player: Player)
	local profile = profiles[player]
	return profile and profile.Data
end

-- A new run: everybody's run things are gone.
function DataService.RunData(userId: number): any? -- (also of somebody who is away)
	return runData[userId]
end

function DataService.ResetRun()
	table.clear(runData)
	for player, profile in profiles do
		runData[player.UserId] = freshRun(profile.Data)
		mirrorCurrencies(player, runData[player.UserId])
		Net.Get("DataSnapshot"):FireClient(player, snapshot(runData[player.UserId]))
	end
end

function DataService.GetProfile(player: Player)
	return profiles[player]
end

-- Yields until the player's data is loaded (or they leave). Returns data or nil.
function DataService.WaitForData(player: Player)
	local data = DataService.GetData(player)
	if data then
		return data
	end
	if player.Parent ~= Players then
		return nil
	end
	loadedWaiters[player] = loadedWaiters[player] or {}
	table.insert(loadedWaiters[player], coroutine.running())
	return coroutine.yield()
end

local function validAmount(amount: any): boolean
	return type(amount) == "number" and amount == amount and amount > 0 and amount < 1e12 and amount % 1 == 0
end

-- Adds currency. amount must be a positive whole number. Returns the new balance or nil.
function DataService.AddCurrency(player: Player, kind: string, amount: number, reason: string?): number?
	local data = DataService.GetData(player)
	if not data or GameConfig.Currencies[kind] == nil or not validAmount(amount) then
		return nil
	end
	local newValue = data.Currencies[kind] + amount
	data.Currencies[kind] = newValue
	if kind == "Credits" then
		data.Stats.CreditsEarned += amount
	end
	player:SetAttribute(kind, newValue)
	DataService.CurrencyChanged:Fire(player, kind, newValue, amount, reason or "Unknown")
	return newValue
end

-- Removes currency if the player can afford it. Returns true on success.
function DataService.SpendCurrency(player: Player, kind: string, amount: number, reason: string?): boolean
	local data = DataService.GetData(player)
	if not data or GameConfig.Currencies[kind] == nil or not validAmount(amount) then
		return false
	end
	local balance = data.Currencies[kind]
	if balance < amount then
		return false
	end
	data.Currencies[kind] = balance - amount
	player:SetAttribute(kind, balance - amount)
	DataService.CurrencyChanged:Fire(player, kind, balance - amount, -amount, reason or "Unknown")
	return true
end

-- Spends several currencies atomically: either all are paid or none.
function DataService.SpendCosts(player: Player, costs: { [string]: number }, reason: string?): boolean
	local data = DataService.GetData(player)
	if not data then
		return false
	end
	for kind, amount in costs do
		if GameConfig.Currencies[kind] == nil or (amount ~= 0 and not validAmount(amount)) then
			return false
		end
		if data.Currencies[kind] < amount then
			return false
		end
	end
	for kind, amount in costs do
		if amount > 0 then
			DataService.SpendCurrency(player, kind, amount, reason)
		end
	end
	return true
end

-- Tell the client a part of its data changed (path like "Weapons.Machete").
function DataService.Replicate(player: Player, path: string)
	local data = DataService.GetData(player)
	if not data then
		return
	end
	local value = data
	for key in string.gmatch(path, "[^%.]+") do
		if PRIVATE_KEYS[key] then
			return
		end
		value = type(value) == "table" and value[key] or nil
	end
	Net.Get("DataChanged"):FireClient(player, path, deepCopy(value))
	DataService.Replicated:Fire(player, path)
end

function DataService.Init()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return DataService
