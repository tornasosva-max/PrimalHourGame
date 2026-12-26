-- LobbyService (v170, lobby place only): the play pads, the open-world portal and the best-nights board.
--
-- Pads (Models tagged LobbyPad, attribute Slots): stand on one to join its team. The first one on it is
-- the leader. A countdown runs; when it ends (or the leader presses GO) the team goes to its own survival
-- server together (TravelService). State is written on the pad's attributes for the clients:
--   Count, Members ("id,id"), Leader (UserId), GoAt (server time, 0 = nobody there), Friends, Leaving
-- v181: somebody who dropped out of a run gets a card with BACK TO YOUR RUN (Survival/Keep knows which one).
-- Remote "Lobby": c->s "Go" | "Friends" | "Leave" | "Rejoin";
--                 s->c "Launch" ({ Ids, Place }) | "Back" (text) | "Bump" (text) | "Board" (rows) | "Rejoin" ({ Night } or nil)

local CollectionService = game:GetService("CollectionService")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Net = require(ReplicatedStorage.Shared.Modules.Net)
local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local TravelService = require(Services.TravelService)
local Keep = require(Services.Survival.Keep)

local LobbyService = {}

local WAIT = 15 -- seconds after the first player steps on
local WAIT_SOLO = 6
local WAIT_FULL = 4 -- a full team doesn't have to wait
local TUNNEL = 5 -- the fall through time plays at least this long before the teleport is asked for

type Pad = { Model: Model, Zone: BasePart, Slots: number, List: { Player }, GoAt: number, Friends: boolean, Busy: boolean }
local pads: { Pad } = {}
local padOf: { [Player]: Pad } = {}
local bumpedAt: { [Player]: number } = {}
local travelling: { [Player]: boolean } = {}
local friendCache: { [string]: boolean } = {}
local board: { { Name: string, Value: number } } = {}

local function rootOf(player: Player): BasePart?
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	return if c and hum and hum.Health > 0 then c:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

local function publish(pad: Pad)
	local ids = {}
	for _, p in pad.List do
		table.insert(ids, tostring(p.UserId))
	end
	local m = pad.Model
	m:SetAttribute("Count", #pad.List)
	m:SetAttribute("Members", table.concat(ids, ","))
	m:SetAttribute("Leader", if pad.List[1] then pad.List[1].UserId else 0)
	m:SetAttribute("GoAt", pad.GoAt)
	m:SetAttribute("Friends", pad.Friends)
	m:SetAttribute("Leaving", pad.Busy)
end

local function areFriends(a: Player, b: Player): boolean
	local key = math.min(a.UserId, b.UserId) .. ":" .. math.max(a.UserId, b.UserId)
	if friendCache[key] == nil then
		local ok, yes = pcall(function()
			return a:IsFriendsWithAsync(b.UserId)
		end)
		if not ok then
			return false -- (asked again next time)
		end
		friendCache[key] = yes
	end
	return friendCache[key]
end

-- step off the platform, back onto the walkway
local function stepOff(player: Player, pad: Pad)
	local root = rootOf(player)
	if root then
		local z = pad.Zone.Position
		root.CFrame = CFrame.lookAt(Vector3.new(z.X * 0.35, root.Position.Y, z.Z), Vector3.new(z.X, root.Position.Y, z.Z))
		root.AssemblyLinearVelocity = Vector3.zero
	end
end

local function bump(player: Player, pad: Pad, text: string)
	stepOff(player, pad)
	if os.clock() - (bumpedAt[player] or 0) > 1.5 then
		bumpedAt[player] = os.clock()
		Net.Get("Lobby"):FireClient(player, "Bump", text)
	end
end

local function remove(player: Player)
	local pad = padOf[player]
	padOf[player] = nil
	if not pad then
		return
	end
	local i = table.find(pad.List, player)
	if i then
		table.remove(pad.List, i)
	end
	if #pad.List == 0 then
		pad.GoAt = 0
		pad.Friends = false
	end
	publish(pad)
end

local function join(player: Player, pad: Pad)
	if #pad.List >= pad.Slots then
		bump(player, pad, "This team is full!")
		return
	end
	local leader = pad.List[1]
	if leader and pad.Friends and not areFriends(leader, player) then
		bump(player, pad, "Friends only!")
		return
	end
	if pad.Busy or padOf[player] or player.Parent ~= Players or #pad.List >= pad.Slots then -- (areFriends may yield)
		return
	end
	padOf[player] = pad
	table.insert(pad.List, player)
	local now = workspace:GetServerTimeNow()
	if #pad.List == 1 then
		pad.GoAt = now + (if pad.Slots == 1 then WAIT_SOLO else WAIT)
	elseif #pad.List == pad.Slots then
		pad.GoAt = math.min(pad.GoAt, now + WAIT_FULL)
	else
		pad.GoAt = math.max(pad.GoAt, now + 6) -- a new friend: a moment for the next one
	end
	publish(pad)
end

local function freeze(player: Player, on: boolean)
	local root = rootOf(player)
	if root then
		root.Anchored = on
	end
end

local function comeBack(player: Player, text: string?)
	travelling[player] = nil
	player:SetAttribute("Travelling", nil)
	freeze(player, false)
	local root = rootOf(player)
	if root then
		root.CFrame = CFrame.new(math.random(-6, 6), 4, 14)
	end
	Net.Get("Lobby"):FireClient(player, "Back", text or "Oops! Try again!")
end

local function launch(pad: Pad)
	pad.Busy = true
	publish(pad)
	local team = table.clone(pad.List)
	local ids = {}
	for _, p in team do
		travelling[p] = true
		p:SetAttribute("Travelling", true)
		table.insert(ids, p.UserId)
		freeze(p, true)
		padOf[p] = nil
	end
	for _, p in team do
		Net.Get("Lobby"):FireClient(p, "Launch", { Ids = ids, Place = "Survival" })
	end
	table.clear(pad.List)
	pad.GoAt, pad.Friends = 0, false
	task.delay(2.5, function() -- the pad is free again once the floor has closed
		pad.Busy = false
		publish(pad)
	end)
	task.wait(TUNNEL)
	if not TravelService.CanGo("Survival") then
		for _, p in team do
			if p.Parent == Players then
				comeBack(p, "Survival opens soon!")
			end
		end
		return
	end
	TravelService.Go(team, "Survival", { RunId = HttpService:GenerateGUID(false), Data = { Team = ids } })
end

local function openWorld(player: Player)
	travelling[player] = true
	player:SetAttribute("Travelling", true)
	remove(player)
	freeze(player, true)
	Net.Get("Lobby"):FireClient(player, "Launch", { Ids = { player.UserId }, Place = "World" })
	task.wait(1.6)
	if not TravelService.CanGo("World") then
		comeBack(player, "The portal works in the real game!")
		return
	end
	TravelService.Go({ player }, "World")
end

-- v181: back into the run this player dropped out of
local looking: { [Player]: boolean } = {}
local function rejoin(player: Player)
	if travelling[player] or looking[player] then
		return
	end
	looking[player] = true
	local run = Keep.Find(player.UserId)
	looking[player] = nil
	if player.Parent ~= Players or travelling[player] then
		return
	end
	if not run then
		Net.Get("Lobby"):FireClient(player, "Rejoin", nil)
		Net.Get("Lobby"):FireClient(player, "Bump", "That run is over!")
		return
	end
	travelling[player] = true
	player:SetAttribute("Travelling", true)
	remove(player)
	freeze(player, true)
	Net.Get("Lobby"):FireClient(player, "Launch", { Ids = { player.UserId }, Place = "Survival", Title = `BACK TO DAY {run.Night}` })
	task.wait(2.5)
	if not TravelService.CanGo("Survival") then
		comeBack(player, "This works in the real game!")
		return
	end
	TravelService.Go({ player }, "Survival", { RunId = run.RunId })
end

-- The board ------------------------------------------------------------------------------------------------

local function refreshBoard()
	local ok, page = pcall(function()
		return DataStoreService:GetOrderedDataStore("PH_LB_BestNight"):GetSortedAsync(false, 8):GetCurrentPage()
	end)
	local rows = {}
	if ok then
		for _, e in page do
			local id = tonumber(e.key) or 0
			local okName, name = pcall(function()
				return Players:GetNameFromUserIdAsync(id)
			end)
			table.insert(rows, { Name = if okName then name else "Ranger", Value = e.value })
		end
	end
	board = rows
	Net.Get("Lobby"):FireAllClients("Board", board)
end

local function step(portal: BasePart?)
	local now = workspace:GetServerTimeNow()
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if travelling[player] then
			continue
		end
		local on: Pad? = nil
		if root and DataService.GetData(player) then
			local pos = root.Position
			for _, pad in pads do
				local d = pos - pad.Zone.Position
				local reach = if padOf[player] == pad then 7.4 else 6.4 -- (a little slack at the edge)
				if math.abs(d.X) < reach and math.abs(d.Z) < reach and math.abs(d.Y) < 7 then
					on = pad
					break
				end
			end
			if portal and pos.Z < portal.Position.Z + 4 and math.abs(pos.X - portal.Position.X) < 15 then
				task.spawn(openWorld, player)
				continue
			end
		end
		if padOf[player] and padOf[player] ~= on then
			remove(player)
		end
		if on and not padOf[player] and not on.Busy then
			task.spawn(join, player, on)
		end
	end
	for _, pad in pads do
		if not pad.Busy and #pad.List > 0 and pad.GoAt > 0 and now >= pad.GoAt then
			task.spawn(launch, pad)
		end
	end
end

function LobbyService.Init()
	for _, m in CollectionService:GetTagged("LobbyPad") do
		local zone = m:FindFirstChild("Zone")
		if m:IsA("Model") and zone and m:IsDescendantOf(workspace) then
			local pad: Pad = { Model = m, Zone = zone, Slots = m:GetAttribute("Slots") or 1, List = {}, GoAt = 0, Friends = false, Busy = false }
			table.insert(pads, pad)
			publish(pad)
		end
	end

	local function hook(player: Player)
		player:SetAttribute("IntroSeen", true) -- (the open world's own opening cutscene plays there, not here)
		player:SetAttribute("InMainBase", true) -- (classes can be changed in the lobby)
		player.CameraMaxZoomDistance = 26
		player.CameraMinZoomDistance = 6
		player.CharacterAdded:Connect(function()
			remove(player)
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, p in Players:GetPlayers() do
		hook(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		remove(player)
		travelling[player], bumpedAt[player], looking[player] = nil, nil, nil
	end)
	DataService.ProfileLoaded:Connect(function(player)
		Net.Get("Lobby"):FireClient(player, "Board", board)
		-- (the run may still be writing down that this player is gone: look again a bit later)
		for _, wait in { 0, 12 } do
			task.wait(wait)
			if player.Parent ~= Players or travelling[player] then
				return
			end
			local run = Keep.Find(player.UserId)
			if run then
				Net.Get("Lobby"):FireClient(player, "Rejoin", run)
				return
			end
		end
	end)
	TravelService.Failed:Connect(function(player)
		if travelling[player] then
			comeBack(player)
		end
	end)

	Net.OnServerEvent("Lobby", 4, 8, function(player, action)
		if action == "Rejoin" then
			rejoin(player)
			return
		end
		local pad = padOf[player]
		if not pad or pad.Busy then
			return
		end
		if action == "Leave" then
			remove(player)
			stepOff(player, pad)
		elseif pad.List[1] == player and action == "Go" then
			pad.GoAt = math.min(pad.GoAt, workspace:GetServerTimeNow() + 0.5)
			publish(pad)
		elseif pad.List[1] == player and action == "Friends" then
			pad.Friends = not pad.Friends
			publish(pad)
			if pad.Friends then
				for _, p in table.clone(pad.List) do
					if p ~= player and not areFriends(player, p) then
						remove(p)
						bump(p, pad, "Friends only!")
					end
				end
			end
		end
	end)

	local portal = CollectionService:GetTagged("LobbyPortal")[1]
	task.spawn(function()
		while true do
			task.wait(0.15)
			local ok, err = pcall(step, portal)
			if not ok then
				warn("[LobbyService]", err)
			end
		end
	end)
	task.spawn(function()
		while true do
			refreshBoard()
			task.wait(120)
		end
	end)
end

return LobbyService
