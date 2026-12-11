-- BiomeLockService (v138): you can see a locked biome, you just can't go in.
--
-- The gateway arches into a locked biome get a glowing barrier on YOUR screen (BiomeLockController:
-- every player has different unlocks). This service holds the real lock: the channels can be swum
-- across, and there are wingsuits, vehicles and the grapple. About twice a second it checks where each
-- player is; anyone inside a biome they haven't opened (LevelService.BiomeOpen) is put back on the last
-- safe spot they stood on, with a friendly message.
--
-- Friend pass: you may go into a locked biome while you stay near a friend or party member who has it
-- open. You earn XP and loot there, but your own unlock still needs the level.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Levels = require(Shared.Config.Levels)
local Mining = require(Shared.Config.Mining)
local WorldShape = require(Shared.Modules.WorldShape)
local Net = require(Shared.Modules.Net)

local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local LevelService = require(Services.LevelService)

local BiomeLockService = {}

local TICK = 0.5
local PASS_RANGE = 110 -- studs from a buddy who has the biome open
local HISTORY = 8 -- safe spots remembered (about 4 s)
local FALLBACK = Vector3.new(0, 30, 760) -- the meadow in front of the outpost gate

type Spot = { Pos: Vector3, Seat: boolean }
local safe: { [Player]: { Spot } } = {}
local lastWarn: { [Player]: number } = {}
local friends: { [Player]: { [number]: boolean } } = {}

-- The biome a position counts as: a cave belongs to its biome, wherever the maze runs.
function BiomeLockService.BiomeOf(pos: Vector3): string
	local cave = Mining.CaveAt(pos)
	if cave then
		return cave.Biome
	end
	return WorldShape.BiomeAt(pos.X, pos.Z)
end

-- The gateway arches (ReplicatedStorage.GateSpots, made by Build/Voxel/Bridges): [biome] = { arch CFrames }.
-- LookVector points through the arch into the biome.
local arches: { [string]: { CFrame } } = {}
local function loadArches()
	local folder = ReplicatedStorage:FindFirstChild("GateSpots")
	if not folder then
		warn("[BiomeLockService] no ReplicatedStorage.GateSpots: run the world build (Bridges) once")
		return
	end
	for _, p in folder:GetChildren() do
		local b = p:GetAttribute("Biome")
		if p:IsA("BasePart") and type(b) == "string" then
			arches[b] = arches[b] or {}
			table.insert(arches[b], p.CFrame)
		end
	end
end

-- On a bridge, outside the arch of `biome`: the deck is neutral ground (the barrier stands in the arch).
local function onBridgeSide(pos: Vector3, biome: string): boolean
	for _, cf in arches[biome] or {} do
		local d = pos - cf.Position
		local along = d:Dot(cf.LookVector) -- > 0: through the arch, inside the biome
		if along < 1.5 and along > -150 and math.abs(d:Dot(cf.RightVector)) < 20 and math.abs(d.Y) < 40 then
			return true
		end
	end
	return false
end

local function partyOf(p: Player): string
	local ok, id = pcall(function()
		return (p :: any).PartyId
	end)
	return if ok and type(id) == "string" then id else ""
end

local function buddies(a: Player, b: Player): boolean
	local pa = partyOf(a)
	if pa ~= "" and pa == partyOf(b) then
		return true
	end
	local f = friends[a]
	return f ~= nil and f[b.UserId] == true
end

local function rootOf(p: Player): BasePart?
	local c = p.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- A buddy close by who has this biome open?
function BiomeLockService.Pass(player: Player, biome: string, pos: Vector3): Player?
	for _, other in Players:GetPlayers() do
		if other ~= player and buddies(player, other) and LevelService.BiomeOpen(other, biome) then
			local r = rootOf(other)
			if r and (r.Position - pos).Magnitude < PASS_RANGE then
				return other
			end
		end
	end
	return nil
end

-- May this player be here right now (own unlock, the friend pass, or on a bridge deck)?
function BiomeLockService.Allowed(player: Player, pos: Vector3): boolean
	local biome = BiomeLockService.BiomeOf(pos)
	return LevelService.BiomeOpen(player, biome) or onBridgeSide(pos, biome) or BiomeLockService.Pass(player, biome, pos) ~= nil
end

-- Locked biomes this player may walk into right now with a buddy (the client opens those barriers).
local LOCKABLE = table.clone(Levels.BiomeOrder)
table.insert(LOCKABLE, "Fracture")
local function passList(player: Player, pos: Vector3): string
	local list = {}
	for _, b in LOCKABLE do
		if not LevelService.BiomeOpen(player, b) and BiomeLockService.Pass(player, b, pos) then
			table.insert(list, b)
		end
	end
	return table.concat(list, ",")
end

local function remember(player: Player, pos: Vector3, seated: boolean)
	local list = safe[player]
	if not list then
		list = {}
		safe[player] = list
	end
	local last = list[#list]
	if last and (last.Pos - pos).Magnitude < 3 then
		return
	end
	table.insert(list, { Pos = pos, Seat = seated })
	if #list > HISTORY then
		table.remove(list, 1)
	end
end

-- The newest remembered spot that is well clear of where they are now.
local function backSpot(player: Player, pos: Vector3): Vector3?
	local list = safe[player]
	if not list then
		return nil
	end
	for i = #list, 1, -1 do
		if (list[i].Pos - pos).Magnitude > 14 then
			return list[i].Pos
		end
	end
	return if #list > 0 then list[1].Pos else nil
end

local function vehicleOf(humanoid: Humanoid): Model?
	local seat = humanoid.SeatPart
	if not seat then
		return nil
	end
	local m = seat:FindFirstAncestorWhichIsA("Model")
	while m and m.Parent and m.Parent:IsA("Model") do
		m = m.Parent
	end
	return m
end

local function warnLocked(player: Player, biome: string, pos: Vector3)
	if os.clock() - (lastWarn[player] or 0) < 3 then
		return
	end
	lastWarn[player] = os.clock()
	local text
	if biome == "Fracture" then
		text = "A strange force pushes you back. Help beat a Magma night boss to open THE FRACTURE."
	else
		local need = Levels.Biomes[biome] or 1
		text = `{string.upper(Levels.BiomeName(biome))} opens at Explorer Level {need}. You're Level {LevelService.Level(player)}: keep exploring!`
	end
	Net.Get("Notify"):FireClient(player, { Kind = "Warning", Text = text })
	Net.Get("ItemFx"):FireClient(player, "BiomeLocked", pos, { Biome = biome, Level = Levels.Biomes[biome] })
end

local function pushBack(player: Player, humanoid: Humanoid, root: BasePart, biome: string)
	local pos = root.Position
	player:SetAttribute("MoveGraceUntil", workspace:GetServerTimeNow() + 2) -- (AntiExploit: a server move, not a cheat)
	local to = backSpot(player, pos) or FALLBACK
	local look = root.CFrame.LookVector
	local away = Vector3.new(to.X - pos.X, 0, to.Z - pos.Z)
	if away.Magnitude > 0.5 then
		look = away.Unit -- face back the way you came
	end
	local vehicle = vehicleOf(humanoid)
	if vehicle and vehicle.PrimaryPart then
		vehicle:PivotTo(CFrame.lookAt(to + Vector3.new(0, 3, 0), to + Vector3.new(0, 3, 0) + look))
		for _, d in vehicle:GetDescendants() do
			if d:IsA("BasePart") then
				d.AssemblyLinearVelocity = Vector3.zero
				d.AssemblyAngularVelocity = Vector3.zero
			end
		end
	else
		local character = player.Character
		if character then
			character:PivotTo(CFrame.lookAt(to + Vector3.new(0, 3, 0), to + Vector3.new(0, 3, 0) + look))
		end
		root.AssemblyLinearVelocity = Vector3.zero
	end
	warnLocked(player, biome, pos)
end

local function tick(player: Player)
	if not DataService.GetData(player) then
		return
	end
	local root = rootOf(player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return
	end
	local pos = root.Position
	local passes = if #Players:GetPlayers() > 1 then passList(player, pos) else ""
	if (player:GetAttribute("PassBiomes") or "") ~= passes then
		player:SetAttribute("PassBiomes", passes)
	end
	local biome = BiomeLockService.BiomeOf(pos)
	if LevelService.BiomeOpen(player, biome) or onBridgeSide(pos, biome) then
		player:SetAttribute("PassBiome", nil)
	else
		local buddy = BiomeLockService.Pass(player, biome, pos)
		if not buddy then
			pushBack(player, humanoid, root, biome)
			return
		end
		if player:GetAttribute("PassBiome") ~= biome then
			player:SetAttribute("PassBiome", biome)
			Net.Get("Notify"):FireClient(player, { Kind = "Info", Text = `FRIEND PASS: you can explore {Levels.BiomeName(biome)} while you stay near {buddy.DisplayName}.` })
		end
	end
	-- a safe spot: standing on something (or riding), not falling or swimming
	local floor = humanoid.FloorMaterial
	local seated = humanoid.SeatPart ~= nil
	if seated or (floor ~= Enum.Material.Air and floor ~= Enum.Material.Water) then
		remember(player, pos, seated)
	end
end

local function cacheFriends(player: Player)
	friends[player] = friends[player] or {}
	for _, other in Players:GetPlayers() do
		if other ~= player then
			task.spawn(function()
				local ok, yes = pcall(function()
					return player:IsFriendsWith(other.UserId)
				end)
				if ok and yes then
					friends[player] = friends[player] or {}
					friends[player][other.UserId] = true
					friends[other] = friends[other] or {}
					friends[other][player.UserId] = true
				end
			end)
		end
	end
end

function BiomeLockService.Init()
	loadArches()
	Players.PlayerAdded:Connect(cacheFriends)
	for _, p in Players:GetPlayers() do
		task.spawn(cacheFriends, p)
	end
	Players.PlayerRemoving:Connect(function(p)
		safe[p] = nil
		lastWarn[p] = nil
		friends[p] = nil
	end)
	-- a respawn or a teleport starts a fresh history (no pulling you back across the map)
	local function onCharacter(p: Player)
		p.CharacterAdded:Connect(function()
			safe[p] = nil
		end)
	end
	Players.PlayerAdded:Connect(onCharacter)
	for _, p in Players:GetPlayers() do
		onCharacter(p)
	end
	task.spawn(function()
		while true do
			task.wait(TICK)
			for _, p in Players:GetPlayers() do
				local ok, err = pcall(tick, p)
				if not ok then
					warn("[BiomeLockService]", err)
				end
			end
		end
	end)
end

-- Teleports (fast travel, rebirth, admin) call this so the history doesn't drag them back.
function BiomeLockService.Forget(player: Player)
	safe[player] = nil
end

return BiomeLockService
