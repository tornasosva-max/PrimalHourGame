-- Survival/Keep (v181): nobody loses a run to a bad connection any more.
--   * one friend drops out: the server goes on, everything they had waits for them (SurvivalService pouch, DataService
--     runData). The lobby finds their run here and offers BACK TO YOUR RUN (LobbyService), the same RunId leads to the
--     same private server (TravelService).
--   * everybody drops out: Roblox closes the server. The run is saved (every SAVE seconds, and when the last one is
--     gone), and the next server of this RunId builds the same map and puts everything back: day, fire, scrap, base,
--     crates, scientists, opened chests, beaten raids, things on the ground, and what every player had.
-- Two kinds of keys: World_<run id> (nobody's name in it; the lobby made the id up, it travels with the players) and Run_<user id> (what that player had).
-- A run is kept for KEEP seconds after the last save, and thrown away when it is lost or won.
-- In Studio there is no store: a table instead (ServerStorage.KeepTest = a StringValue with the JSON of Keep.Dump()).

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Place = require(ReplicatedStorage.Shared.Modules.Place)

local Keep = {}

local STUDIO = RunService:IsStudio()
local KEEP = 45 * 60
Keep.SaveEvery = 45
-- what a player has in a run, out of DataService's throwaway copy
local DATA = { "Weapons", "Hotbar", "UtilityBar", "ToolsOnBar", "Consumables", "Gadgets", "Armor", "Backpacks", "Backpack" }

local runId: string? = if STUDIO then "studio" else nil -- (the id the lobby made up for this team)
local S: any = nil -- what SurvivalService lends us
local ended = false

-- The store ---------------------------------------------------------------------------------------------------------------

local fake: { [string]: any } = {}
if STUDIO then
	local v = ServerStorage:FindFirstChild("KeepTest")
	if v and v:IsA("StringValue") and v.Value ~= "" then
		fake = HttpService:JSONDecode(v.Value)
	end
end
local store = if STUDIO then nil else DataStoreService:GetDataStore("PH_Runs")

local function try(what: string, fn: () -> any): (boolean, any)
	for i = 1, 3 do
		local ok, res = pcall(fn)
		if ok then
			return true, res
		end
		warn("[Keep]", what, res)
		task.wait(i)
	end
	return false, nil
end

local function read(key: string): any
	if not store then
		return fake[key]
	end
	local _, value = try("read", function()
		return (store:GetAsync(key))
	end)
	return value
end

local function write(key: string, value: any, userId: number?): boolean
	if not store then
		fake[key] = HttpService:JSONDecode(HttpService:JSONEncode(value))
		return true
	end
	return (try("write", function()
		store:SetAsync(key, value, if userId then { userId } else {})
	end))
end

local function erase(key: string)
	if not store then
		fake[key] = nil
		return
	end
	try("erase", function()
		store:RemoveAsync(key)
	end)
end

function Keep.Dump(): string -- (tests)
	return HttpService:JSONEncode(fake)
end

-- The lobby asks ------------------------------------------------------------------------------------------------------------

-- the run this player can go back to: { RunId, Night } or nil
function Keep.Find(userId: number): any?
	local mine = read("Run_" .. userId)
	if type(mine) ~= "table" or type(mine.RunId) ~= "string" or type(mine.World) ~= "string" then
		return nil
	end
	local world = read("World_" .. mine.World)
	if type(world) ~= "table" or os.time() - (world.At or 0) > KEEP then
		erase("Run_" .. userId) -- (over, or too long ago)
		if world then
			erase("World_" .. mine.World)
		end
		return nil
	end
	return { RunId = mine.RunId, Night = world.Night or 1 }
end

-- which id did the lobby give this team? (the data travels from server to server)
local function learn(player: Player)
	if runId then
		return
	end
	local ok, join = pcall(function()
		return player:GetJoinData()
	end)
	local data = ok and join and join.TeleportData
	local id = type(data) == "table" and data.Run
	if type(id) == "string" and #id > 8 and #id < 64 then
		runId = id
	end
end

-- What a player had -----------------------------------------------------------------------------------------------------------

local asked: { [number]: any } = {}

-- what this player had in this very run, if this server is a new one for an old run (yields; asked once)
function Keep.Player(userId: number): any?
	if not Place.IsSurvival then
		return nil
	end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		learn(player)
	end
	if not runId then
		return nil
	end
	while asked[userId] == "wait" do
		task.wait(0.1)
	end
	if asked[userId] == nil then
		asked[userId] = "wait"
		local mine = read("Run_" .. userId)
		asked[userId] = if type(mine) == "table" and mine.World == runId then mine else false
	end
	return asked[userId] or nil
end

-- only plain values (and lists of them) go into a save
local function plain(t: any): any
	local out = {}
	for k, v in t do
		local kind = type(v)
		if type(k) == "string" and (kind == "number" or kind == "string" or kind == "boolean") then
			out[k] = v
		elseif type(k) == "string" and kind == "table" and (#v > 0 or next(v) == nil) then
			out[k] = table.clone(v)
		end
	end
	return out
end

local function savePlayer(userId: number)
	if not runId then
		return
	end
	local pouch = S.Pouch[userId]
	local all = S.RunData(userId)
	if not pouch or not all then
		return
	end
	local data = {}
	for _, key in DATA do
		data[key] = all[key]
	end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		pouch.Kills = player:GetAttribute("Run_Kills") or pouch.Kills
	end
	write("Run_" .. userId, { RunId = runId, World = runId, At = os.time(), P = plain(pouch), Data = data }, userId)
end

-- The run --------------------------------------------------------------------------------------------------------------------

local function round(x: number): number
	return math.round(x * 10) / 10
end

function Keep.Take(): any
	local Run = S.Run
	local phase = S.Phase()
	local w = {
		V = 1, At = os.time(), Seed = Run.Seed, Night = Run.Night, Nights = Run.Nights, Level = Run.Level, Fuel = math.round(Run.Fuel),
		Gears = Run.Gears, Lives = Run.Lives, Bench = Run.Bench, Endless = Run.Endless, BossDone = Run.BossDone, BossPast = Run.BossPast,
		Kills = Run.Stats.Kills, RaidsWon = Run.Stats.Raids, Phase = phase.Name, Progress = round(phase.Progress or 0),
		Found = {}, Builds = {}, Chests = {}, Raids = {}, Rocks = {}, Loose = {}, Helpers = S.Lost.Keep and S.Lost.Keep() or nil,
	}
	if Run.IsNight then
		-- (a night starts again from sunset, with its boss)
		w.Phase, w.Progress, w.BossDone = "Dusk", 0.2, Run.BossBefore or Run.BossDone
	end
	for i, p in S.Lost.People do
		if p.State == "Safe" then
			table.insert(w.Found, i)
		end
	end
	for _, b in S.Builds.List do
		local _, yaw = b.CFrame:ToOrientation()
		table.insert(w.Builds, { b.Id, round(b.CFrame.X), round(b.CFrame.Z), math.round(yaw * 1000) / 1000, math.round(b.Health or 0), b.Cost, table.concat(b.Items or {}, ",") })
	end
	for i, c in S.Chests.All do
		if c.Open then
			table.insert(w.Chests, i)
		end
	end
	for i, r in S.Raids.All() do
		w.Raids[i] = { r.Level, if r.State == "Done" then math.max(1, math.round(r.BackAt - os.clock())) else 0 }
	end
	local i = 0
	for _, b in S.Gather.Breaks do
		if b.Kind ~= "Tree" then
			i += 1
			if not b.Full then
				table.insert(w.Rocks, i)
			end
		end
	end
	for _, t in S.Loose.All() do
		if t.Root.Parent then
			local p = t.Root.Position
			table.insert(w.Loose, { t.Kind, round(p.X), round(p.Y), round(p.Z) })
		end
	end
	return w
end

local saving, savedAt = false, 0
function Keep.Save()
	if not S or ended or saving or S.Run.State ~= "Play" or not runId then
		return
	end
	saving, savedAt = true, os.clock()
	local ok, err = pcall(function()
		write("World_" .. runId, Keep.Take())
		for _, p in Players:GetPlayers() do
			savePlayer(p.UserId)
		end
	end)
	saving = false
	if not ok then
		warn("[Keep] save failed:", err)
	end
end

-- somebody left: what they had, right now (once: they may start another run meanwhile)
function Keep.Left(player: Player)
	if S and not ended and S.Run.State == "Play" then
		local p = S.Pouch[player.UserId]
		if p then
			p.Kills = player:GetAttribute("Run_Kills") or p.Kills
		end
		savePlayer(player.UserId)
		if os.clock() - savedAt > 6 then -- (the lobby looks for the run in a moment)
			Keep.Save()
		end
	end
end

-- the run is lost or won: nothing to go back to
function Keep.Forget()
	if not runId then
		return
	end
	while saving do
		task.wait(0.1)
	end
	erase("World_" .. runId)
	for _, p in Players:GetPlayers() do
		erase("Run_" .. p.UserId)
	end
end

-- a new server for an old run? (asked once, before the map is built)
function Keep.Load(): any?
	-- (the first player brings the id along; a server only starts because somebody is coming)
	local t0 = os.clock()
	while not runId and os.clock() - t0 < 12 do
		for _, p in Players:GetPlayers() do
			learn(p)
		end
		task.wait(0.1)
	end
	if not runId then
		return nil
	end
	local w = read("World_" .. runId)
	if type(w) ~= "table" or w.V ~= 1 or not w.Seed or os.time() - (w.At or 0) > KEEP then
		return nil
	end
	return w
end

-- everything back to where it was (the map of the same seed stands already)
function Keep.Apply(w: any)
	local Run = S.Run
	Run.Night, Run.Nights, Run.Gears, Run.Bench = w.Night, w.Nights, w.Gears, w.Bench
	Run.BossDone, Run.BossPast, Run.Endless = w.BossDone, w.BossPast == true, w.Endless == true
	Run.Stats = { Kills = w.Kills or 0, Raids = w.RaidsWon or 0 }
	S.SetLevel(math.clamp(w.Level, 1, 5))
	Run.Fuel = w.Fuel
	for _, i in w.Chests do
		local c = S.Chests.All[i]
		if c then
			S.Chests.Empty(c)
		end
	end
	for i, r in S.Raids.All() do
		local e = w.Raids[i]
		if e then
			S.Raids.Sleep(r, e[1], e[2])
		end
	end
	local gone = {}
	for _, i in w.Rocks do
		gone[i] = true
	end
	local i = 0
	for _, b in S.Gather.Breaks do
		if b.Kind ~= "Tree" then
			i += 1
			if gone[i] then
				S.Gather.Show(b, false)
			end
		end
	end
	S.Loose.Clear()
	for n, t in w.Loose do
		pcall(S.Loose.Spawn, t[1], CFrame.new(t[2], t[3], t[4]))
		if n % 40 == 0 then
			task.wait()
		end
	end
	for _, b in w.Builds do
		pcall(S.Builds.Put, b[1], CFrame.new(b[2], S.Height(b[2], b[3]), b[3]) * CFrame.Angles(0, b[4], 0), b[5], b[6], if b[7] ~= "" then string.split(b[7], ",") else nil)
	end
	for _, k in w.Found do
		S.Lost.Bring(k, true)
	end
	if S.Lost.Restore and w.Helpers then
		S.Lost.Restore(w.Helpers)
	end
end

function Keep.Init(lent: any)
	S = lent
	Players.PlayerAdded:Connect(learn)
	for _, p in Players:GetPlayers() do
		learn(p)
	end
	task.spawn(function()
		while true do
			task.wait(Keep.SaveEvery)
			Keep.Save()
		end
	end)
	game:BindToClose(function()
		Keep.Save()
		ended = true
	end)
end

return Keep
