-- Net: one place that defines every RemoteEvent/RemoteFunction.
-- The server creates them; clients wait for them. Server handlers get a
-- per-player rate limit so spammed requests are dropped before any logic runs.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local IS_SERVER = RunService:IsServer()

-- name -> "Event" | "Function"
local DEFINITIONS = {
	DataSnapshot = "Event", -- server -> client: full replicated profile snapshot
	DataChanged = "Event", -- server -> client: (path, value)
	CameraShake = "Event", -- server -> client: (position, intensity, radius)
	Announce = "Event", -- server -> client: server-wide announcement banner
	DebugCommand = "Event", -- client -> server: Studio-only debug commands
	Notify = "Event", -- server -> client: { Kind, Text, Credits?, Amber?, FossilShards? } pickup chips / toasts
	LandmarkDiscovered = "Event", -- server -> client: (landmarkId, rewardTable)
	FieldLogOpened = "Event", -- server -> client: (logId, isNew)
	FossilDigStart = "Event", -- server -> client: (token, zoneSize, hitsNeeded)
	FossilDigResult = "Event", -- client -> server: (token, hits)
	AmberMineStart = "Event", -- server -> client: (token, hitsNeeded, depositPosition)
	AmberMineHit = "Event", -- client -> server: (token) one pickaxe swing
	AmberMineEnd = "Event", -- server -> client: (token, success, amount?)
	Feed = "Event", -- server -> all: kill/capture feed { Text, Color? }
	PlayerDied = "Event", -- server -> client: (killerSpecies?, respawnSeconds)
	GiveUp = "Event", -- client -> server: skip the bleed-out timer while downed
	ResetCharacter = "Event", -- client -> server: the Roblox menu's Reset Character button
	Lobby = "Event", -- v170 (LobbyService) c->s "Go" | "Friends" | "Leave" | "Rejoin"; s->c "Launch" | "Back" | "Bump" | "Board"
	Run = "Event", -- v171 (SurvivalService) c->s "Craft" id | "Grab" / "Take" thing | "LetGo" | "Drop" kind? | "Light" on | "Ready" | "Again" | "Lobby"; s->c kind, data
	-- Combat
	EquipSlot = "Event", -- c->s (slot 1..5)
	Fire = "Event", -- c->s (origin, direction, seed, charge)
	Reload = "Event", -- c->s ()
	WeaponAlt = "Event", -- c->s (action, origin?, direction?, charge?)
	UseItem = "Event", -- c->s (slot, aimPosition)
	SetHotbar = "Event", -- c->s ({5 ids})
	UpgradeWeapon = "Event", -- c->s (weaponId)
	AmmoUpdate = "Event", -- s->c (weaponId, ammo, magazine, reloadSeconds?)
	HitConfirm = "Event", -- s->c (position, damage, weak, killed)
	ShotFx = "Event", -- s->all (shooter, weaponId, from, to | {to...})
	ProjectileFx = "Event", -- s->all (weaponId, origin, velocity, gravity, lifetime)
	ItemFx = "Event", -- s->all (kind, position, data)
	-- Dinos / journal
	Photo = "Event", -- c->s (dinoModel)
	Capture = "Event", -- c->s (dinoModel) after holding E next to a sleeping dino
	-- Shops / vehicles
	Shop = "Function", -- c->s (action, id, extra) -> { Ok, Message, Missing? }
	Vehicle = "Function", -- c->s (action, id, extra) -> { Ok, Message }
	VehicleFire = "Event", -- c->s (origin, direction) mounted jeep gun
	VehicleInput = "Event", -- c->s (action) horn / flip / exit
	VehicleShove = "Event", -- s->c (fromPos, force) a big dino hit the vehicle you're driving
	Nursery = "Function", -- c->s ("BuyEgg" species | "Hatch" nest | "Feed" petId | "Toggle" petId) -> { Ok, Message }
	Retention = "Function", -- c->s ("ClaimCrate") -> { Ok, Message, Rewards? }
	SkyRing = "Event", -- c->s (ringId) flew through a wingsuit sky ring; s->c (ringId, readyAgainIn) collected
	-- Classes
	ClassAction = "Function", -- c->s (action, id) -> { Ok, Message, Missing? }
	UseUltimate = "Event", -- c->s (aimPosition)
	-- Dino Mode
	DinoMode = "Function", -- c->s (action, species) -> { Ok, Message, Missing? }
	DinoAbility = "Event", -- c->s (slot 0..3, aimPosition)
	-- Quests / leaderboards
	Quest = "Function", -- c->s (action, index) -> { Ok, Message }
	Leaderboards = "Event", -- s->all ({ [boardId] = { {Name, Value}... } })
	-- Store / monetization
	Store = "Function", -- c->s (action, id) -> { Ok, Message }
	Trader = "Function", -- c->s ("CashIn" | "SellAll") -> { Ok, Message }
	PlayerHit = "Event", -- s->c (fromPosition, damage, attackerSize) red flash + shake + knockback
	JournalUpdate = "Event", -- s->c (species, entry, discoveredNow)
	QuickUse = "Event", -- c->s ("Throw" | "Heal", aimPosition)
	SaveSettings = "Event", -- c->s ({ [settingKey] = value }) Settings app
	Tutorial = "Event", -- c->s ("Skip" | "Opened", appId | "Restart"); s->c ("StepDone", step)
	Intro = "Event", -- v144 c->s: "Start" | "Done" (the opening cutscene; IntroService)
	Journey = "Event", -- v138 c->s ("Skip") an optional step; s->c ("StepDone", chapter, step, reward) | ("ChapterDone", chapter, bonus)
	Rebirth = "Function", -- v138 c->s ("Rebirth" | "Buy", itemId | "Equip", itemId) -> { Ok, Message }
	GrappleFx = "Event", -- c->s (target, pullTime) relayed to the other players as ItemFx "Grapple"
	Craft = "Function", -- c->s ("Craft" | "Equip" | "Unequip", armorId) -> { Ok, Message, Missing? }
	Admin = "Function", -- c->s (action, args) -> { Ok, Message, Data? }; server checks the caller is an admin
	-- Fishing (v107)
	Fishing = "Function", -- c->s ("Cast", pos | "Hook" | "Land" | "Lose" | "Stop" | "Buy"/"Craft"/"Equip", rodId | "Sell", fishId|"All") -> { Ok, Message, ... }
	FishingEvent = "Event", -- s->c ("Bite", { Rarity, Kind }) | ("Escaped") | ("Stopped", reason)
	-- Mining (v113, Config.Mining)
	Mining = "Function", -- c->s ("Start", oreModel | "Strike", { Token, Quality } | "Stop" | "Buy"/"Craft"/"Equip", pickId | "Forge", weaponId | "Sell", materialId|"All") -> { Ok, Message, ... }
	MiningEvent = "Event", -- s->c ("Start", session) | ("Hit", { Hp, Max, Quality }) | ("Done", { ... }) | ("Ended", reason)
}

local Net = {}

local folder: Folder
if IS_SERVER then
	folder = ReplicatedStorage:FindFirstChild("Remotes") :: Folder
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
	end
	for name, kind in DEFINITIONS do
		if not folder:FindFirstChild(name) then
			local remote = Instance.new(kind == "Function" and "RemoteFunction" or "RemoteEvent")
			remote.Name = name
			remote.Parent = folder
		end
	end
else
	folder = ReplicatedStorage:WaitForChild("Remotes") :: Folder
end

function Net.Get(name: string): any
	assert(DEFINITIONS[name], `[Net] Unknown remote '{name}'. Add it to DEFINITIONS.`)
	return if IS_SERVER then folder:FindFirstChild(name) else folder:WaitForChild(name)
end

-- Rejects NaN / infinite numbers and vectors (a classic exploit to break server math).
local function finite(n: number): boolean
	return n == n and n ~= math.huge and n ~= -math.huge
end
function Net.ArgsAreSane(...): boolean
	for i = 1, select("#", ...) do
		local v = select(i, ...)
		local t = typeof(v)
		if t == "number" then
			if not finite(v) then
				return false
			end
		elseif t == "Vector3" then
			if not (finite(v.X) and finite(v.Y) and finite(v.Z)) then
				return false
			end
		elseif t == "CFrame" then
			if not (finite(v.X) and finite(v.Y) and finite(v.Z)) then
				return false
			end
		elseif t == "string" and #v > 200 then
			return false
		end
	end
	return true
end

-- Server only: connect a handler with a token-bucket rate limit per player.
-- maxPerSecond: sustained rate; burst: how many can arrive at once.
function Net.OnServerEvent(name: string, maxPerSecond: number, burst: number, handler: (Player, ...any) -> ())
	assert(IS_SERVER, "Net.OnServerEvent is server-only")
	local buckets: { [Player]: { tokens: number, last: number } } = {}
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		buckets[player] = nil
	end)
	return Net.Get(name).OnServerEvent:Connect(function(player: Player, ...)
		local now = os.clock()
		local bucket = buckets[player]
		if not bucket then
			bucket = { tokens = burst, last = now }
			buckets[player] = bucket
		end
		bucket.tokens = math.min(burst, bucket.tokens + (now - bucket.last) * maxPerSecond)
		bucket.last = now
		if bucket.tokens < 1 then
			return -- rate limited: silently drop
		end
		bucket.tokens -= 1
		if not Net.ArgsAreSane(...) then
			return
		end
		handler(player, ...)
	end)
end

-- Server only: RemoteFunction handler with the same rate limit + argument checks.
-- Rejected calls get { Ok = false, Message = "Slow down." }.
function Net.OnServerInvoke(name: string, maxPerSecond: number, burst: number, handler: (Player, ...any) -> any)
	assert(IS_SERVER, "Net.OnServerInvoke is server-only")
	local buckets: { [Player]: { tokens: number, last: number } } = {}
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		buckets[player] = nil
	end)
	Net.Get(name).OnServerInvoke = function(player: Player, ...)
		local now = os.clock()
		local bucket = buckets[player]
		if not bucket then
			bucket = { tokens = burst, last = now }
			buckets[player] = bucket
		end
		bucket.tokens = math.min(burst, bucket.tokens + (now - bucket.last) * maxPerSecond)
		bucket.last = now
		if bucket.tokens < 1 then
			return { Ok = false, Message = "Slow down." }
		end
		bucket.tokens -= 1
		if not Net.ArgsAreSane(...) then
			return { Ok = false, Message = "Invalid request." }
		end
		return handler(player, ...)
	end
end

return Net
