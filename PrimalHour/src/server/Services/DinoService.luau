-- DinoService: spawning (biome x time-of-day tables, groups, Apex bosses) and AI.
--
-- Each dino is a DinoBuilder model whose invisible Root is moved by AlignPosition /
-- AlignOrientation (server-owned physics, so movement replicates smoothly). Visual parts
-- are animated procedurally on clients.
--
-- AI states: Wander/Graze -> Alerted -> Stalk -> Attack -> Flee/Regroup, plus Charge
-- (territorial), Return (go home), Retreat (night dinos at dawn), Bait (lured), Sleep.

local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local DinosConfig = require(Shared.Config.Dinos)
local SpawnTables = require(Shared.Config.SpawnTables)
local BiomesConfig = require(Shared.Config.Biomes)
local DayNightConfig = require(Shared.Config.DayNight)
local Mining = require(Shared.Config.Mining)
local WorldShape = require(Shared.Modules.WorldShape)
local GroundFilter = require(Shared.Modules.GroundFilter)
local DinoBuilder = require(Shared.Modules.DinoBuilder)
local Net = require(Shared.Modules.Net)
local Signal = require(Shared.Modules.Signal)

local Services = ServerScriptService.Server.Services
local DamageService = require(Services.DamageService)
local DayNightService = require(Services.DayNightService)
local EffectsService = require(Services.EffectsService)
local MapPinService = require(Services.MapPinService)
local HazardService = require(Services.HazardService)
local WeatherService = require(Services.WeatherService)

local Dinos = DinosConfig.List

local DinoService = {}
DinoService.Spawned = Signal.new() -- (model)
DinoService.Despawned = Signal.new() -- (model)

export type Dino = {
	Model: Model,
	Root: BasePart,
	Def: any,
	Species: string,
	Biome: string,
	Home: Vector3,
	State: string,
	StateSince: number,
	Target: Player?,
	Goal: Vector3?,
	Path: { Vector3 }?,
	PathIndex: number,
	PathAt: number,
	LastAttack: number,
	LastSpecial: { [string]: number },
	NextThink: number,
	Group: { Dino }?,
	GroupIndex: number,
	Align: AlignPosition,
	Orient: AlignOrientation,
	LastSeenTarget: number,
	FarSince: number?,
	Enraged: boolean,
	BossPhase: number,
	Altitude: number,
	Dead: boolean,
	Owner: Player?, -- set for allied pets
	AllyTarget: any?,
	AvoidSide: number?,
	AvoidUntil: number?,
	PowerCooldowns: { [string]: number }?, -- BossPowers
	NextPower: number?,
	Scripted: boolean?, -- driven by an ultimate (stampede), AI skipped
	MoveLockUntil: number?, -- a dodge / pounce / back-off in progress (small dino skirmish moves)
	LastHurtSeen: number?,
	Hunter: boolean?, -- v171 survival: sent by the run, never gives up
	Brain: ((any) -> boolean)?, -- v171 survival: runs before the normal AI; true = it handled this step
}

local dinos: { [Model]: Dino } = {}
local folder: Folder
local apexPins: { [Model]: string } = {}
local heardShots: { { Pos: Vector3, At: number } } = {}
local rng = Random.new()

local THINK = 0.2
local SMALL = DinosConfig.SmallSize

local function now(): number
	return workspace:GetServerTimeNow()
end

-- World helpers -------------------------------------------------------------------------------------

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.IgnoreWater = true

local function groundY(x: number, z: number): number
	groundParams.FilterDescendantsInstances = GroundFilter.List()
	local hit = workspace:Raycast(Vector3.new(x, 600, z), Vector3.new(0, -800, 0), groundParams)
	return if hit then hit.Position.Y else WorldShape.Height(x, z)
end

-- v113 cave dinos: the floor just under a point inside the Deep Mines (the mountain is above them,
-- so the usual sky-down ray would land on the summit).
local function caveGround(x: number, z: number, fromY: number): number?
	-- (v159: the cave floors are blocks in workspace.World.CaveRock; GroundFilter lists them)
	groundParams.FilterDescendantsInstances = GroundFilter.List()
	local hit = workspace:Raycast(Vector3.new(x, fromY + 8, z), Vector3.new(0, -40, 0), groundParams)
	return if hit then hit.Position.Y else nil
end

local SURVIVAL = require(ReplicatedStorage.Shared.Modules.Place).IsSurvival -- v171

local function isWater(x: number, z: number): boolean
	if SURVIVAL then
		return false -- (the run's rivers are knee deep: dinos wade through)
	end
	return WorldShape.WaterLevel(x, z, WorldShape.Height(x, z)) ~= nil
end

-- No-spawn zone: the base, its surroundings and the camps.
local function inOutpost(pos: Vector3): boolean
	return HazardService.IsInSafeZone(pos) or HazardService.InCamp(pos, 30) or WorldShape.BiomeAt(pos.X, pos.Z) == "Outpost"
end

local BaseService -- required lazily (BaseService loads after us)
local function base()
	BaseService = BaseService or require(Services.BaseService)
	return BaseService
end

local losParams = RaycastParams.new()
losParams.FilterType = Enum.RaycastFilterType.Include
local function lineOfSight(from: Vector3, to: Vector3): boolean
	losParams.FilterDescendantsInstances = GroundFilter.List()
	return workspace:Raycast(from, to - from, losParams) == nil
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Obstacles: collidable world geometry (buildings, rocks, trunks, walls, props).
local obstacleParams = RaycastParams.new()
obstacleParams.FilterType = Enum.RaycastFilterType.Include
obstacleParams.RespectCanCollide = true
local function worldFolders(): { Instance }
	local list = {}
	for _, name in { "World", "Map", "Outpost" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	return list
end

-- Keep wild spawns and wander goals off the base hill and its surroundings.
local BASE_BUFFER = { MinX = -110 - 110, MaxX = 110 + 110, MinZ = 800 - 70, MaxZ = 1000 + 400 }
local function nearBase(p: Vector3): boolean
	return p.X > BASE_BUFFER.MinX and p.X < BASE_BUFFER.MaxX and p.Z > BASE_BUFFER.MinZ and p.Z < BASE_BUFFER.MaxZ
end

-- Flat-enough open ground with nothing built on it.
local function goodGround(p: Vector3, maxSlope: number): boolean
	local h = WorldShape.Height(p.X, p.Z)
	for _, o in { Vector3.new(8, 0, 0), Vector3.new(-8, 0, 0), Vector3.new(0, 0, 8), Vector3.new(0, 0, -8) } do
		if math.abs(WorldShape.Height(p.X + o.X, p.Z + o.Z) - h) > maxSlope then
			return false
		end
	end
	obstacleParams.FilterDescendantsInstances = worldFolders()
	local hit = workspace:Raycast(Vector3.new(p.X, h + 80, p.Z), Vector3.new(0, -78, 0), obstacleParams)
	return hit == nil
end

local function charRoot(player: Player): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- d (optional): the dino asking. Camps are always safe. The main base is safe only while
-- the gate is shut, unless the dino is already inside the walls.
local function validTarget(player: Player, d: any?): boolean
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not c or not h or h.Health <= 0 or c:GetAttribute("Downed") or c:GetAttribute("Dead") then
		return false
	end
	-- dino players (Guardian or Rogue) are fair game for wild dinos: predators hunt them and
	-- anything they bite bites back
	if c:GetAttribute("IsDino") then
		return (c:GetAttribute("Health") or 0) > 0 and not (d and d.Owner == player)
	end
	if player:GetAttribute("InCamp") then
		return false
	end
	-- v171: by day the wild ones leave the camp alone (attackers and raid guards are Hunters)
	if SURVIVAL and d ~= nil and not d.Hunter and ReplicatedStorage:GetAttribute("DN_Phase") ~= "Night" then
		local r = c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r and Vector3.new(r.Position.X, 0, r.Position.Z).Magnitude < 42 then
			return false
		end
	end
	-- v156: a cave Elder only fights Rangers inside its own chamber, it never follows you out
	if d ~= nil and d.Model ~= nil then
		local lair = d.Model:GetAttribute("LairCenter")
		local r = c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if typeof(lair) == "Vector3" and r then
			local flat = Vector3.new(r.Position.X - lair.X, 0, r.Position.Z - lair.Z).Magnitude
			if flat > (d.Model:GetAttribute("LairRadius") or 42) or math.abs(r.Position.Y - lair.Y) > 30 then
				return false
			end
		end
	end
	if player:GetAttribute("InMainBase") then
		local dinoInside = d ~= nil and d.Root ~= nil and HazardService.InMainBase(d.Root.Position)
		if not dinoInside and not base().IsGateOpen() then
			return false
		end
		-- with the gate open, only dinos fairly close to the base notice you inside
		if not dinoInside and d ~= nil and d.Root ~= nil and (d.Root.Position - base().GateOutside()).Magnitude > 160 then
			return false
		end
	end
	return true
end

local function smokeCovers(pos: Vector3): boolean
	for _, cloud in CollectionService:GetTagged("SmokeCloud") do
		if cloud:IsA("BasePart") and (cloud.Position - pos).Magnitude < (cloud:GetAttribute("Radius") or 10) then
			return true
		end
	end
	return false
end

-- Status -----------------------------------------------------------------------------------------------

local function status(d: Dino, attr: string): boolean
	return (d.Model:GetAttribute(attr) or 0) > now()
end

local function speedFactor(d: Dino): number
	local f = 1
	if status(d, "SlowUntil") then
		f *= d.Model:GetAttribute("SlowFactor") or 1
	end
	if d.Enraged then
		f *= 1.3
	end
	if d.BossPhase >= 2 then
		f *= 1.15
	end
	-- v132: a raptor pack howl (CreatureMoves PackHowl) sends the pack into a frenzy
	if status(d, "FrenzyUntil") then
		f *= 1.3
	end
	-- badly hurt wild dinos limp (the client animates it): a little slower, never for bosses
	if not d.Model:GetAttribute("Boss") then
		local hp, maxHp = d.Model:GetAttribute("Health") or 1, d.Model:GetAttribute("MaxHealth") or 1
		if hp / math.max(maxHp, 1) < 0.3 then
			f *= 0.82
		end
	end
	f *= d.Model:GetAttribute("SpeedMult") or 1
	-- v152: a sleepy dino (Lullaby Conch) gets slower and slower: half speed just before it drops
	local sedation = d.Model:GetAttribute("Sedation") or 0
	if sedation > 0 and not d.Model:GetAttribute("Boss") then
		f *= 1 - 0.5 * math.clamp(sedation / 100, 0, 1)
	end
	return f
end

local function immobile(d: Dino): boolean
	return status(d, "SleepingUntil") or status(d, "StunnedUntil") or status(d, "WakingUntil") or status(d, "RootedUntil") or status(d, "EncasedUntil") or status(d, "StaggerUntil")
end

-- Movement ----------------------------------------------------------------------------------------------

-- v131 anti-stacking: only a few dinos fight one player up close at a time (weight 3; a big dino counts
-- double). The rest prowl in a ring round the fight and take a turn when a slot frees up, so a night pack
-- doesn't pile into one heap on top of you. Bosses, Apex and enraged parents ignore the limit.
local SLOT_MAX = 3
local slots: { [Player]: { [any]: number } } = {}

local function releaseSlot(d: any)
	local p = d.SlotOf
	if p then
		local s = slots[p]
		if s then
			s[d] = nil
		end
		d.SlotOf = nil
	end
end

local function takeSlot(d: any, player: Player): boolean
	if d.SlotOf == player then
		return true
	end
	releaseSlot(d)
	local s = slots[player]
	if not s then
		s = {}
		slots[player] = s
	end
	local used = 0
	for o, w in s do
		if o.Dead or o.State ~= "Attack" or o.Target ~= player or not o.Model.Parent or (o.Model:GetAttribute("Health") or 0) <= 0 then
			s[o] = nil
			if o.SlotOf == player then
				o.SlotOf = nil
			end
		else
			used += w
		end
	end
	local w = if (d.Def.Size or 0) >= 12 then 2 else 1
	if used > 0 and used + w > SLOT_MAX then
		return false
	end
	s[d] = w
	d.SlotOf = player
	return true
end

local function setState(d: Dino, state: string)
	if d.State ~= state and state ~= "Attack" then
		releaseSlot(d)
	end
	if d.State ~= state then
		d.State = state
		d.StateSince = os.clock()
		d.Path = nil
		d.Model:SetAttribute("State", state)
	end
end

-- v177 the floors and stairs of a survival raid building (Build/Run/RunForts: everything in the folder "Floors").
-- The ray starts at the dino's own feet, so it stays on its floor
local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Include
local function fortFloor(floors: Instance, x: number, fromY: number, z: number): number?
	floorParams.FilterDescendantsInstances = { floors }
	local hit = workspace:Raycast(Vector3.new(x, fromY + 7.5, z), Vector3.new(0, -20, 0), floorParams)
	return if hit then hit.Position.Y else nil
end

local function hoverY(d: Dino, x: number, z: number): number
	local fort = (d :: any).Fort
	if fort then
		local hip = d.Model:GetAttribute("HipHeight") or 3
		local here = d.Root.Position.Y - hip
		local floor = fortFloor(fort.Floors, x, here, z)
		if not floor and (flat(d.Root.Position) - flat(fort.CFrame.Position)).Magnitude > 49 then
			floor = groundY(x, z) -- (it ran out of the building)
		end
		return (floor or here) + hip
	end
	if d.Def.Cave then
		local hip = d.Model:GetAttribute("HipHeight") or 3
		local here = d.Root.Position.Y - hip
		return (caveGround(x, z, here + 3) or here) + hip
	end
	local g = groundY(x, z)
	if d.Def.Aquatic then
		local water = WorldShape.WaterLevel(x, z, WorldShape.Height(x, z))
		if water then
			return water - 0.4 + (d.Model:GetAttribute("HipHeight") or 2) * 0.3
		end
	end
	if d.Def.Flyer then
		return g + d.Altitude
	end
	return g + (d.Model:GetAttribute("HipHeight") or 3)
end

-- Request a path when the straight line crosses steep terrain (cliffs, mesas).
local function needsPath(from: Vector3, to: Vector3): boolean
	local steps = math.clamp(math.floor((to - from).Magnitude / 12), 2, 12)
	local last = WorldShape.Height(from.X, from.Z)
	for i = 1, steps do
		local p = from:Lerp(to, i / steps)
		local h = WorldShape.Height(p.X, p.Z)
		if math.abs(h - last) > 9 then
			return true
		end
		last = h
	end
	return false
end

local function computePath(d: Dino, to: Vector3)
	if os.clock() - d.PathAt < 3 then
		return
	end
	d.PathAt = os.clock()
	task.spawn(function()
		local size = d.Model:GetAttribute("Size") or 4
		local path = PathfindingService:CreatePath({
			AgentRadius = math.clamp(size * 0.3, 2, 12),
			AgentHeight = math.clamp(size * 0.6, 4, 30),
			AgentCanJump = false,
			WaypointSpacing = 12,
		})
		local ok = pcall(function()
			path:ComputeAsync(d.Root.Position, to)
		end)
		if ok and path.Status == Enum.PathStatus.Success and dinos[d.Model] then
			local points = {}
			for _, wp in path:GetWaypoints() do
				table.insert(points, wp.Position)
			end
			d.Path = points
			d.PathIndex = 2
		end
	end)
end

local function bodyRadius(d: Dino): number
	local s = d.Model:GetAttribute("Size") or 4
	local form = d.Def.Form
	if form == "Sauropod" then
		return s * 0.35
	end
	return s * 0.45
end

-- Push away from other ground dinos that are too close. Returns a flat vector (0..~1.5).
local function separation(d: Dino): Vector3
	local pos = d.Root.Position
	local r = bodyRadius(d)
	local push = Vector3.zero
	for _, other in dinos do
		if other ~= d and not other.Dead and not other.Def.Flyer and other.Root then
			local off = flat(pos - other.Root.Position)
			local need = r + bodyRadius(other)
			local dist = off.Magnitude
			if dist < need then
				local away = if dist > 0.05 then off.Unit else Vector3.new(math.cos(d.GroupIndex), 0, math.sin(d.GroupIndex))
				push += away * (1 - dist / need)
			end
		end
	end
	return push
end

-- Find a clear heading near `dir` for a step of `len`. Returns nil if boxed in.
local function steer(d: Dino, dir: Vector3, len: number): Vector3?
	if (d :: any).Ghost then
		return dir -- (v171: the Stalker: nothing in the woods stops it)
	end
	local pos = d.Root.Position
	local hip = d.Model:GetAttribute("HipHeight") or 3
	local radius = bodyRadius(d) * 0.8
	local cave = d.Def.Cave == true
	local ground = if cave or (d :: any).Fort then pos.Y - hip else WorldShape.Height(pos.X, pos.Z)
	local origin = Vector3.new(pos.X, math.max(ground + math.clamp(hip * 0.45, 1.6, 9), pos.Y - hip + 1.6), pos.Z)
	local filter = worldFolders()
	if cave then
		table.insert(filter, workspace.Terrain) -- (old terrain mazes; v159 block walls are in World.CaveRock)
	end
	obstacleParams.FilterDescendantsInstances = filter
	local reach = radius + len + 1
	local side = d.AvoidSide or 1
	for _, deg in { 0, 30, -30, 60, -60, 95, -95, 135, -135 } do
		local a = math.rad(deg * side)
		local c, s = math.cos(a), math.sin(a)
		local v = Vector3.new(dir.X * c - dir.Z * s, 0, dir.X * s + dir.Z * c)
		local hit = workspace:Raycast(origin, v * reach, obstacleParams)
		-- low walls/rocks a big dino can step over don't count
		if hit and hit.Instance and hit.Instance ~= workspace.Terrain and (hit.Instance.Position.Y + hit.Instance.Size.Y * 0.5) < ground + hip * 0.35 then
			hit = nil
		end
		if not hit then
			if deg ~= 0 then
				d.AvoidUntil = os.clock() + 1.2
			elseif (d.AvoidUntil or 0) < os.clock() then
				d.AvoidSide = if rng:NextNumber() < 0.5 then 1 else -1
			end
			return v
		end
	end
	if SURVIVAL and d.Hunter then
		return dir -- (boxed in between trees: an attack must never get stuck)
	end
	return nil
end

-- Move toward a point at the given speed. Returns horizontal distance remaining.
local function moveTo(d: Dino, goal: Vector3, speed: number): number
	local pos = d.Root.Position
	local target = goal
	-- Getting into / out of the main base means going through the gate.
	local insideNow = HazardService.InMainBase(pos)
	local goalInside = HazardService.InMainBase(goal)
	local routed = false
	if insideNow ~= goalInside and not d.Def.Flyer then
		local B = base()
		local outPt, inPt = B.GateOutside(), B.GateInside()
		local open = B.IsGateOpen()
		if insideNow then
			if not open then
				-- trapped inside: stay in the yard
				local inner = require(Shared.Config.World).Base.Inner
				goal = Vector3.new(math.clamp(goal.X, inner.Min.X + 9, inner.Max.X - 9), goal.Y, math.clamp(goal.Z, inner.Min.Y + 9, inner.Max.Y - 9))
				target = goal
			elseif B.InGatePassage(pos) or pos.Z < inPt.Z - 2 then
				target = outPt
			elseif (flat(inPt) - flat(pos)).Magnitude > 5 then
				target = inPt
			else
				target = outPt
			end
		else
			local gateX = outPt.X
			local o = require(Shared.Config.World).Outpost
			if pos.Z > o.Max.Y and math.abs(pos.X) < o.Max.X + 15 then
				target = Vector3.new(if pos.X >= gateX then o.Max.X + 18 else o.Min.X - 18, pos.Y, o.Max.Y + 15) -- behind: round the back corner
			elseif pos.Z > o.Min.Y - 10 and math.abs(pos.X) > o.Max.X - 2 then
				target = Vector3.new(if pos.X >= gateX then o.Max.X + 18 else o.Min.X - 18, pos.Y, o.Min.Y - 20) -- beside: round the front corner
			elseif B.InGatePassage(pos) then
				target = if open then inPt else outPt
			elseif (flat(outPt) - flat(pos)).Magnitude > 5 then
				target = outPt + (if open then Vector3.zero else Vector3.new(d.GroupIndex * 4 - 6, 0, -10))
			else
				target = if open then inPt else outPt
			end
			if not open then
				goal = target -- locked out: wait in front of the gate
			end
		end
		routed = true
		d.Path = nil
	end
	if not routed and d.Path and d.PathIndex <= #d.Path then
		target = d.Path[d.PathIndex]
		if (flat(target) - flat(pos)).Magnitude < 6 then
			d.PathIndex += 1
		end
	elseif not routed and d.Def.Cave and (flat(goal) - flat(pos)).Magnitude > 10 and not lineOfSight(pos, goal + Vector3.new(0, 2, 0)) then
		computePath(d, goal) -- round the maze corners
	elseif not routed and not d.Def.Flyer and not d.Def.Cave and (flat(goal) - flat(pos)).Magnitude > 40 and needsPath(pos, goal) then
		computePath(d, goal)
	end
	local to = flat(target) - flat(pos)
	local dist = (flat(goal) - flat(pos)).Magnitude
	if to.Magnitude < 0.5 then
		d.Align.MaxVelocity = 0.01
		return dist
	end
	local dir = to.Unit
	if not d.Def.Flyer then
		-- spread out from packmates so the herd doesn't merge into one blob
		local push = separation(d)
		if push.Magnitude > 0 then
			local mixed = dir + push * 1.4
			if mixed.Magnitude > 0.05 then
				dir = mixed.Unit
			end
		end
		-- steer around buildings, rocks and trees instead of walking through them
		local free = steer(d, dir, math.min(to.Magnitude, speed * 0.6))
		if not free then
			d.Goal = nil
			d.Path = nil
			d.Align.MaxVelocity = 0.01
			return dist
		end
		dir = free
	end
	local step = dir * math.min(to.Magnitude, speed * 0.6)
	local nextPos = pos + step
	-- Land dinos avoid water; aquatic dinos stay in it.
	if not d.Def.Flyer and not d.Def.Cave then
		local wet = isWater(nextPos.X, nextPos.Z)
		if (d.Def.Aquatic and not wet and not d.Target) or (not d.Def.Aquatic and wet and d.State ~= "Attack") then
			d.Goal = nil
			d.Align.MaxVelocity = 0.01
			return dist
		end
	end
	-- walls: only through the open gate; camps: never (pets go anywhere)
	if not d.Owner and not base().CanCross(pos, nextPos) then
		if HazardService.InCamp(nextPos, 2) then
			d.Goal = nil
			setState(d, "Return")
		end
		d.Align.MaxVelocity = 0.01
		return dist
	end
	d.Align.Position = Vector3.new(nextPos.X, hoverY(d, nextPos.X, nextPos.Z), nextPos.Z)
	d.Align.MaxVelocity = speed * speedFactor(d)
	d.Orient.CFrame = CFrame.lookAt(Vector3.zero, dir)
	return dist
end

local function stop(d: Dino)
	local pos = d.Root.Position
	if not d.Def.Flyer then
		-- standing still but overlapping a packmate: shuffle apart
		local push = separation(d)
		if push.Magnitude > 0.08 then
			local free = steer(d, push.Unit, 2)
			if free then
				local p = pos + free * 2
				d.Align.Position = Vector3.new(p.X, hoverY(d, p.X, p.Z), p.Z)
				d.Align.MaxVelocity = math.max(3, d.Def.Speed.Walk * 0.5)
				return
			end
		end
	end
	-- v175: a dino that stopped halfway up (or down) a step stayed half in the ground: let it settle on its feet
	local y = hoverY(d, pos.X, pos.Z)
	d.Align.Position = Vector3.new(pos.X, y, pos.Z)
	d.Align.MaxVelocity = if d.Def.Flyer or math.abs(y - pos.Y) < 0.08 then 0.01 else math.clamp(math.abs(y - pos.Y) * 6, 2, 14)
end

local function face(d: Dino, at: Vector3)
	local dir = flat(at - d.Root.Position)
	if dir.Magnitude > 0.1 then
		d.Orient.CFrame = CFrame.lookAt(Vector3.zero, dir.Unit)
	end
end

-- Perception --------------------------------------------------------------------------------------------

local function detectionRange(d: Dino, player: Player): number
	local range = d.Def.Sight
	local phase = DayNightService.GetPhase()
	local weather = WeatherService.Get(d.Biome)
	local vis = (DayNightConfig.Weather.Types[weather] or {}).VisibilityMultiplier or 1
	range *= vis
	if phase == "Night" and not (d.Def.Times and table.find(d.Def.Times, "Night")) then
		range *= 0.6 -- day dinos see poorly at night
	end
	local c = player.Character
	if c and (c:GetAttribute("ScentMaskUntil") or 0) > now() then
		range *= 0.35
	end
	if c and (c:GetAttribute("StealthUntil") or 0) > now() then
		range *= 0.4
	end
	if c and (c:GetAttribute("VanishUntil") or 0) > now() then
		return 0
	end
	if SURVIVAL and not d.Hunter then
		range = math.min(range, require(ReplicatedStorage.Shared.Config.Survival).Wild.Sight) -- v174: they leave you alone until you come close
	end
	if c then
		range *= 1 - math.clamp(c:GetAttribute("Stealth") or 0, 0, 0.6)
	end
	return range
end

-- v156 fair fights: how many wild hunters may be on one player at a time. A starter used to get
-- jumped by ~15 dinos at once at night. Grows a little with the player's level.
local HUNT_STATES = { Stalk = true, Attack = true, Charge = true, Defend = true }
local LevelService
local function hunterCap(player: Player): number
	LevelService = LevelService or require(Services.LevelService)
	local ok, lv = pcall(LevelService.Level, player)
	lv = if ok and type(lv) == "number" then lv else 1
	return if lv < 8 then 3 elseif lv < 20 then 4 else 5
end
local function huntersOn(player: Player, except: any?): number
	local n = 0
	for _, o in dinos do
		if o ~= except and o.Target == player and not o.Dead and not o.Owner and HUNT_STATES[o.State] then
			n += 1
		end
	end
	return n
end
-- v156: a few seconds' head start after stepping out of the outpost (the night used to be over
-- the moment the gate opened)
local GATE_GRACE = 8
local function inGateGrace(player: Player): boolean
	return now() - (player:GetAttribute("LeftBaseAt") or -100) < GATE_GRACE
end
-- may `d` start hunting `player` now? (one it's already on, or one that shot it, always counts)
local function roomToHunt(d: any, player: Player): boolean
	if d.Target == player or d.Model:GetAttribute("Boss") or d.Def.Danger == "Apex" then
		return true
	end
	if inGateGrace(player) then
		return false
	end
	return huntersOn(player, d) < hunterCap(player)
end

-- Returns the best visible/heard player, or nil.
local function perceive(d: Dino): Player?
	local pos = d.Root.Position
	local best, bestDist = nil, math.huge
	local hearing = DayNightService.GetHearingMultiplier()
	for _, player in Players:GetPlayers() do
		if validTarget(player, d) and roomToHunt(d, player) then
			local root = charRoot(player)
			if root then
				local dist = (root.Position - pos).Magnitude
				local range = detectionRange(d, player)
				local seen = dist < range and not smokeCovers(root.Position) and lineOfSight(pos + Vector3.new(0, 2, 0), root.Position)
				local sprinting = root.AssemblyLinearVelocity.Magnitude > 20
				local heard = sprinting and dist < range * 0.5 * hearing
				local touching = dist < 12 and range > 0
				if (seen or heard or touching) and dist < bestDist then
					best, bestDist = player, dist
				end
			end
		end
	end
	-- gunshots
	if not best then
		for i = #heardShots, 1, -1 do
			local shot = heardShots[i]
			if now() - shot.At > 2 then
				table.remove(heardShots, i)
			elseif (shot.Pos - pos).Magnitude < 160 * hearing then
				d.Goal = shot.Pos
				d.Model:SetAttribute("AlertedAt", now())
			end
		end
	end
	return best
end

-- Combat ------------------------------------------------------------------------------------------------

local function damagePlayer(d: Dino, player: Player, amount: number)
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 then
		return
	end
	-- v118: an Elder's entrance is playing for them - no free bites while the camera is away
	if (c:GetAttribute("SafeUntil") or 0) > workspace:GetServerTimeNow() then
		return
	end
	if d.Enraged then
		amount *= 1.5
	end
	-- a player dino: its health lives in the Health attribute (DamageService handles resist)
	if c:GetAttribute("IsDino") then
		if d.BossPhase >= 2 then
			amount *= 1.25
		end
		amount *= 1 + ((d.Model:GetAttribute("Power") or 1) - 1) * 0.6
		c:SetAttribute("LastHitBy", d.Def.DisplayName)
		DamageService.Apply(c, amount * 1.1, { Kind = "DinoBite", Zone = "Body" })
		Net.Get("PlayerHit"):FireClient(player, d.Root.Position, amount, d.Model:GetAttribute("Size") or d.Def.Size)
		return
	end
	if d.BossPhase >= 2 then
		amount *= 1.25
	end
	-- biome power bites harder, but less than 1:1 (Fracture x1.6 instead of x2)
	amount *= 1 + ((d.Model:GetAttribute("Power") or 1) - 1) * 0.6
	-- Riders: the vehicle soaks the hit, and big dinos can flip it
	local seat = h.SeatPart
	local vehicle = seat and seat.Parent
	if vehicle and vehicle:IsA("Model") and vehicle:GetAttribute("VehicleId") and not vehicle:GetAttribute("Wrecked") then
		local VehicleService = require(Services.VehicleService)
		local flip = d.Def.Size >= require(Shared.Config.Vehicles).FlipDamageThreshold
		VehicleService.Damage(vehicle, amount * 2.5, if flip then d.Root.Position else nil, if flip then 25 else nil)
		amount *= 0.25
	end
	-- class perks / Fortitude ultimate
	local reduction = c:GetAttribute("DamageReduction") or 0
	if (c:GetAttribute("FortitudeUntil") or 0) > now() then
		reduction = math.max(reduction, c:GetAttribute("FortitudeAmount") or 0)
	end
	amount *= 1 - math.clamp(reduction, 0, 0.8)
	c:SetAttribute("LastHitBy", d.Def.DisplayName)
	h:TakeDamage(amount)
	-- hit feedback on the victim's screen (flash, shake, knockback away from the dino)
	if amount > 0.5 then
		Net.Get("PlayerHit"):FireClient(player, d.Root.Position, amount, d.Model:GetAttribute("Size") or d.Def.Size)
	end
end

-- v137: how fast a player is getting away from the dino (studs a second, flat; 0 when coming closer)
local function retreatSpeed(d: Dino, r: BasePart): number
	local away = flat(r.Position - d.Root.Position)
	if away.Magnitude < 0.1 then
		return 0
	end
	return math.max(0, flat(r.AssemblyLinearVelocity):Dot(away.Unit))
end

-- v137: walking away used to be a free escape (a lot of dinos run slower than you walk, and every bite
-- missed). A hunter now picks up just enough speed to beat a walking player; sprinting still gets away
-- from most of them.
local function chaseSpeed(d: Dino, r: BasePart): number
	local run = d.Def.Speed.Run
	if SURVIVAL and not d.Model:GetAttribute("Boss") then
		return math.min(run, 14) -- (v176: in a run you can always walk away from them)
	end
	local leaving = retreatSpeed(d, r)
	if leaving > 4 and not d.Owner then
		return math.max(run, math.min(leaving + 6, 23))
	end
	return run
end

-- v137: how close a dino walks up to you before it stops (big ones stop short instead of standing right
-- over you with their legs round your head)
-- v169: a player who IS a big dino has a big body: count it in, or everything that attacks you ends up inside
-- your belly, where you can't see it
local function bulk(player: Player?): number
	local form = player and player.Character and player.Character:FindFirstChild("DinoForm")
	return if form then math.min((form:GetAttribute("Size") or 0) * 0.4, 16) else 0
end

local function reachTo(d: Dino, player: Player?): number
	return d.Def.AttackRange + (d.Model:GetAttribute("Size") or d.Def.Size) * 0.35 + bulk(player)
end

local function standOff(d: Dino): number
	local near = math.max(3, (d.Model:GetAttribute("Size") or d.Def.Size) * 0.45)
	local b = bulk(d.Target)
	return if b > 0 then math.min(near + b * 1.5, reachTo(d, d.Target) - 2) else near
end

local function tryAttack(d: Dino, player: Player): boolean
	local root = charRoot(player)
	if not root then
		return false
	end
	local reach = reachTo(d, player)
	local dist = (root.Position - d.Root.Position).Magnitude
	local cooldown = d.Def.AttackCooldown * (if status(d, "FrenzyUntil") then 0.7 else 1)
	local slow = (d.Model:GetAttribute("Size") or d.Def.Size) >= 10 and not d.Owner
	local windup = if slow then 0.45 else 0.3
	-- v137: someone walking away gets bitten a stride sooner (the bite lunges after them, below)
	local leaving = if d.Owner then 0 else retreatSpeed(d, root)
	local extra = math.min(leaving * windup, 7)
	if dist > reach + extra or os.clock() - d.LastAttack < cooldown or status(d, "StunnedUntil") or status(d, "WakingUntil") then
		return false
	end
	-- packs take turns (v102): about one bite per 0.9 s from one group, so a raptor pack circles
	-- and harasses you instead of all chewing at once
	if d.Group and #d.Group > 1 and not d.Model:GetAttribute("Boss") then
		local recent = 0
		for _, o in d.Group do
			if o ~= d and not o.Dead and os.clock() - o.LastAttack < 0.9 then
				recent += 1
			end
		end
		if recent >= 1 then
			return false
		end
	end
	d.LastAttack = os.clock()
	-- v132 hit and run: mid-size creatures often back off and circle after a bite (regroup) instead of
	-- standing in your face chewing, then come again
	local bodySize = d.Model:GetAttribute("Size") or d.Def.Size
	if not d.Owner and not d.Model:GetAttribute("Boss") and d.Def.Danger ~= "Apex" and not d.Def.Flyer and not d.Def.Aquatic
		and bodySize > 6.5 and bodySize < 20 and rng:NextNumber() < 0.45
	then
		local dd = d :: any
		dd.RegroupAt = os.clock() + 0.5 -- let the bite land first
		dd.RegroupUntil = os.clock() + 0.5 + rng:NextNumber(1.3, 2.3)
	end
	-- vary the move so fights don't look like the same bite over and over (DinoClient poses)
	local look = d.Def.Look or {}
	local style = "Bite"
	local roll = rng:NextNumber()
	if look.Club and roll < 0.5 then
		style = "TailWhip"
	elseif look.BigClaws and roll < 0.7 then
		style = "Swipe"
	elseif (look.Horns or look.Dome) and roll < 0.6 then
		style = "Headbutt"
	elseif d.Def.Form == "Biped" and not look.BigHead and roll < 0.4 then
		style = "Swipe"
	elseif (d.Model:GetAttribute("Size") or d.Def.Size) >= 14 and roll < 0.22 then
		style = "TailWhip"
	end
	d.Model:SetAttribute("AttackStyle", style)
	-- v117: big dinos wind up longer (a readable tell, so you can dodge); DinoClient stretches the pose
	-- to match when AttackSlowAt == AttackAt
	local at = now()
	d.Model:SetAttribute("AttackSlowAt", if slow then at else nil)
	d.Model:SetAttribute("AttackAt", at)
	face(d, root.Position)
	-- v137 lunge: the bite carries it forward to where you'll be at the end of the wind-up, instead of
	-- standing still while you walk out of reach (it still stops short of you)
	if not d.Owner and not d.Def.Flyer and not immobile(d) then
		local ahead = root.Position + flat(root.AssemblyLinearVelocity) * windup
		local v = flat(ahead - d.Root.Position)
		local travel = math.clamp(v.Magnitude - math.max(reach * 0.55, standOff(d)), 0, 6 + bodySize * 0.4)
		if travel > 1 then
			local to = d.Root.Position + v.Unit * travel
			if base().CanCross(d.Root.Position, to) and not isWater(to.X, to.Z) then
				d.Align.Position = Vector3.new(to.X, hoverY(d, to.X, to.Z), to.Z)
				d.Align.MaxVelocity = math.max(travel / windup * 1.15, d.Def.Speed.Run) * speedFactor(d)
				d.Orient.CFrame = CFrame.lookAt(Vector3.zero, v.Unit)
				d.MoveLockUntil = os.clock() + windup
			end
		end
	end
	task.delay(windup, function()
		local r = charRoot(player)
		if r and dinos[d.Model] and not d.Dead and (r.Position - d.Root.Position).Magnitude <= reach + 3 + math.min(leaving * 0.2, 2) then
			damagePlayer(d, player, d.Def.Damage)
			-- v132: everyone sees how it hit (claw marks, a bonk with stars, a tail whack, a chomp) - CreatureFx
			Net.Get("ItemFx"):FireAllClients("CreatureHit", r.Position, { Style = style, Size = d.Def.Size, From = d.Root.Position })
			if d.Def.Size >= 12 then
				EffectsService.ShakeAt(r.Position, 0.35, 40)
			end
		end
	end)
	return true
end

-- Special abilities (spit, breath, roar, stomp, tail sweep, mimic)
local function special(d: Dino, name: string, cooldown: number): boolean
	local last = d.LastSpecial[name] or 0
	if os.clock() - last < cooldown then
		return false
	end
	d.LastSpecial[name] = os.clock()
	return true
end

local function coneHits(d: Dino, range: number, angle: number): { Player }
	local out = {}
	local look = d.Root.CFrame.LookVector
	for _, p in Players:GetPlayers() do
		local r = charRoot(p)
		if r and validTarget(p, d) then
			local to = r.Position - d.Root.Position
			if to.Magnitude < range and math.deg(math.acos(math.clamp(flat(to).Unit:Dot(flat(look).Unit), -1, 1))) < angle / 2 then
				table.insert(out, p)
			end
		end
	end
	return out
end

local function useAbilities(d: Dino, player: Player, dist: number)
	local def = d.Def
	if status(d, "StunnedUntil") or status(d, "WakingUntil") then -- (v117 WakingUntil: an Elder's entrance)
		return
	end
	if def.Spit and dist < def.Spit.Range and dist > def.AttackRange + 2 and special(d, "Spit", def.Spit.Cooldown) then
		local r = charRoot(player)
		if r then
			face(d, r.Position)
			d.Model:SetAttribute("AttackAt", now())
			Net.Get("ItemFx"):FireAllClients("Spit", d.Root.Position, { To = r.Position, Color = def.Spit.Color })
			task.delay(0.4, function()
				damagePlayer(d, player, def.Spit.Damage)
				Net.Get("ItemFx"):FireClient(player, "Blind", r.Position, { Duration = def.Spit.Blind, Color = def.Spit.Color })
			end)
		end
	end
	if def.Breath and dist < def.Breath.Range and special(d, "Breath", def.Breath.Cooldown) then
		local r = charRoot(player)
		if r then
			face(d, r.Position)
			Net.Get("ItemFx"):FireAllClients("Breath", d.Root.Position, { Model = d.Model, Duration = def.Breath.Duration, Range = def.Breath.Range })
			task.spawn(function()
				local t = 0
				while t < def.Breath.Duration and dinos[d.Model] and not d.Dead do
					for _, p in coneHits(d, def.Breath.Range, def.Breath.Angle) do
						damagePlayer(d, p, def.Breath.Dps * 0.25)
					end
					task.wait(0.25)
					t += 0.25
				end
			end)
		end
	end
	if def.Roar and special(d, "Roar", def.Roar.Cooldown) then
		d.Model:SetAttribute("RoarAt", now())
		EffectsService.ShakeAt(d.Root.Position, 0.9, def.Roar.Radius * 2)
		for _, p in Players:GetPlayers() do
			local r = charRoot(p)
			if r and (r.Position - d.Root.Position).Magnitude < def.Roar.Radius then
				Net.Get("ItemFx"):FireClient(p, "Stun", r.Position, { Duration = def.Roar.Stun })
			end
		end
	end
	if def.TailSweep and dist < def.TailSweep.Radius and special(d, "TailSweep", def.TailSweep.Cooldown) then
		d.Model:SetAttribute("SweepAt", now())
		task.delay(0.5, function()
			for _, p in Players:GetPlayers() do
				local r = charRoot(p)
				if r and validTarget(p, d) and (r.Position - d.Root.Position).Magnitude < def.TailSweep.Radius then
					damagePlayer(d, p, def.TailSweep.Damage)
				end
			end
		end)
	end
	if def.Stomp and dist < def.Stomp.Radius and special(d, "Stomp", def.Stomp.Cooldown) then
		d.Model:SetAttribute("StompAt", now())
		task.delay(0.8, function()
			EffectsService.ShakeAt(d.Root.Position, 1, def.Stomp.Radius * 3)
			Net.Get("ItemFx"):FireAllClients("Stomp", d.Root.Position - Vector3.new(0, d.Model:GetAttribute("HipHeight") or 0, 0), { Radius = def.Stomp.Radius })
			for _, p in Players:GetPlayers() do
				local r = charRoot(p)
				if r and validTarget(p, d) and (r.Position - d.Root.Position).Magnitude < def.Stomp.Radius then
					damagePlayer(d, p, def.Stomp.Damage)
				end
			end
		end)
	end
	-- v114 cave abilities --------------------------------------------------------------------------
	-- FireSpit: a lobbed magma glob; leaves a burning puddle where it lands (dodge it!).
	if def.FireSpit and dist < def.FireSpit.Range and dist > def.AttackRange + 2 and not d.Scripted and special(d, "FireSpit", def.FireSpit.Cooldown) then
		local r = charRoot(player)
		if r and lineOfSight(d.Root.Position + Vector3.new(0, 2, 0), r.Position) then
			local at = r.Position
			face(d, at)
			d.Model:SetAttribute("AbilityKind", "Spit")
			d.Model:SetAttribute("AbilityDuration", 0.5)
			d.Model:SetAttribute("AbilityAt", now())
			Net.Get("ItemFx"):FireAllClients("Spit", d.Root.Position + Vector3.new(0, 1.5, 0), { To = at, Fire = true })
			task.delay(0.45, function()
				if not dinos[d.Model] or d.Dead then
					return
				end
				local floorY = (caveGround(at.X, at.Z, at.Y) or groundY(at.X, at.Z))
				local spot = Vector3.new(at.X, floorY, at.Z)
				local radius = def.FireSpit.Radius or 5
				Net.Get("ItemFx"):FireAllClients("BossPatch", spot, { Radius = radius, Duration = def.FireSpit.Burn or 3, Color = Color3.fromRGB(255, 110, 20) })
				local r2 = charRoot(player)
				if r2 and (flat(r2.Position) - flat(spot)).Magnitude < radius + 1.5 then
					damagePlayer(d, player, def.FireSpit.Damage)
				end
				task.spawn(function()
					local t = 0
					while t < (def.FireSpit.Burn or 3) and dinos[d.Model] and not d.Dead do
						task.wait(0.5)
						t += 0.5
						for _, p in Players:GetPlayers() do
							local pr = charRoot(p)
							if pr and validTarget(p, d) and (flat(pr.Position) - flat(spot)).Magnitude < radius and math.abs(pr.Position.Y - spot.Y) < 8 then
								damagePlayer(d, p, def.FireSpit.Damage * 0.15)
							end
						end
					end
				end)
			end)
		end
	end
	-- Pounce: crouch, then leap onto the target in an arc.
	if def.Pounce and dist > def.AttackRange + 3 and dist < def.Pounce.Range and not d.Scripted and special(d, "Pounce", def.Pounce.Cooldown) then
		local r = charRoot(player)
		if r and lineOfSight(d.Root.Position + Vector3.new(0, 2, 0), r.Position) then
			face(d, r.Position)
			d.Model:SetAttribute("AbilityKind", "Pounce")
			d.Model:SetAttribute("AbilityDuration", 0.8)
			d.Model:SetAttribute("AbilityAt", now())
			d.Scripted = true
			d.Align.MaxVelocity = 0.01
			local from = d.Root.Position
			local dir = flat(r.Position - from)
			local to = r.Position - (if dir.Magnitude > 0.1 then dir.Unit * 3 else Vector3.zero)
			task.spawn(function()
				task.wait(0.3) -- crouch tell
				local t0 = os.clock()
				local dur = 0.45
				while os.clock() - t0 < dur and dinos[d.Model] and not d.Dead do
					local k = math.min(1, (os.clock() - t0) / dur)
					local p = from:Lerp(to, k)
					d.Align.Position = Vector3.new(p.X, hoverY(d, p.X, p.Z) + math.sin(k * math.pi) * 5, p.Z)
					d.Align.MaxVelocity = 140
					task.wait()
				end
				d.Scripted = false
				local r2 = charRoot(player)
				if r2 and dinos[d.Model] and not d.Dead and (r2.Position - d.Root.Position).Magnitude < def.AttackRange + 5 + bulk(player) then
					d.Model:SetAttribute("AttackStyle", "Swipe")
					d.Model:SetAttribute("AttackAt", now())
					damagePlayer(d, player, def.Pounce.Damage)
				end
			end)
		end
	end
	-- Eruption: a lava stomp; the ground around it burns for a moment.
	if def.Eruption and dist < def.Eruption.Radius and not d.Scripted and special(d, "Eruption", def.Eruption.Cooldown) then
		d.Model:SetAttribute("StompAt", now())
		task.delay(0.8, function()
			if not dinos[d.Model] or d.Dead then
				return
			end
			local feet = d.Root.Position - Vector3.new(0, d.Model:GetAttribute("HipHeight") or 0, 0)
			EffectsService.ShakeAt(d.Root.Position, 1, def.Eruption.Radius * 3)
			Net.Get("ItemFx"):FireAllClients("Stomp", feet, { Radius = def.Eruption.Radius, Fire = true })
			Net.Get("ItemFx"):FireAllClients("BossPatch", feet, { Radius = def.Eruption.Radius * 0.7, Duration = 3, Color = Color3.fromRGB(255, 90, 20) })
			for _, p in Players:GetPlayers() do
				local r = charRoot(p)
				if r and validTarget(p, d) and (r.Position - d.Root.Position).Magnitude < def.Eruption.Radius then
					damagePlayer(d, p, def.Eruption.Damage)
				end
			end
		end)
	end
	if def.Mimic and dist < 70 and dist > 25 and special(d, "Mimic", 20) then
		local names = {}
		for _, p in Players:GetPlayers() do
			if p ~= player then
				table.insert(names, p.DisplayName)
			end
		end
		local who = names[rng:NextInteger(1, math.max(1, #names))] or "Ranger"
		Net.Get("Notify"):FireClient(player, { Kind = "Danger", Text = `{who}: "...over here... help me..."` })
	end
end

-- Boss powers (BossPowers module): the hooks it needs into this service.
local BossPowers = require(Services.BossPowers)
local bossApi: BossPowers.Api = {
	Hit = function(d, p, amount)
		-- powers are tuned as final damage: undo the Power multiplier damagePlayer adds; deeper-biome
		-- night bosses hit harder with their powers (BossDamage, Config.NightBosses.PowerDamage)
		local power = 1 + ((d.Model:GetAttribute("Power") or 1) - 1) * 0.6
		damagePlayer(d, p, amount * (d.Model:GetAttribute("BossDamage") or 1) / power)
	end,
	Root = charRoot,
	Valid = validTarget,
	GroundY = groundY,
	Spawn = function(species, position, opts)
		return DinoService.Spawn(species, position, opts)
	end,
	Despawn = function(model)
		DinoService.Despawn(model)
	end,
	Shake = function(position, intensity, radius)
		EffectsService.ShakeAt(position, intensity, radius)
	end,
	Stun = function(p, seconds)
		local r = charRoot(p)
		Net.Get("ItemFx"):FireClient(p, "Stun", if r then r.Position else Vector3.zero, { Duration = seconds })
	end,
	Blind = function(p, seconds)
		local r = charRoot(p)
		Net.Get("ItemFx"):FireClient(p, "Blind", if r then r.Position else Vector3.zero, { Duration = seconds })
	end,
	Knock = function(p, velocity)
		Net.Get("ItemFx"):FireClient(p, "Knock", Vector3.zero, { Velocity = velocity })
	end,
	Alive = function(d)
		return dinos[d.Model] ~= nil and not d.Dead and (d.Model:GetAttribute("Health") or 0) > 0
	end,
}

-- v132: regular creatures' signature moves (CreatureMoves) use the same hooks, but hit like the creature
-- itself (biome power, enraged) and never charge into the outpost
local CreatureMoves = require(Services.CreatureMoves)
local creatureApi = table.clone(bossApi) :: any
creatureApi.Hit = function(d, p, amount)
	damagePlayer(d, p, amount)
end
creatureApi.Safe = function(pos: Vector3): boolean
	return HazardService.IsInSafeZone(pos) or nearBase(pos) or WorldShape.BiomeAt(pos.X, pos.Z) == "Outpost"
end

-- Small-dino skirmishing (v102): raptors, compys, pachys and the like used to walk straight at you and
-- stand still to be shot. Now they weave in, pounce from a few strides away, dart sideways when hit
-- and hop back after a bite, so a fight with them is a real (but fair, kid-friendly) scrap.
local function isSkirmisher(d: Dino): boolean
	return not d.Def.Flyer and not d.Def.Aquatic and not d.Owner and not d.Model:GetAttribute("Boss")
		and (d.Model:GetAttribute("Size") or d.Def.Size) <= 6.5 and (d.Def.Damage or 0) > 0
end

local function burstTo(d: Dino, to: Vector3, speed: number, seconds: number)
	d.Align.Position = Vector3.new(to.X, hoverY(d, to.X, to.Z), to.Z)
	d.Align.MaxVelocity = speed * speedFactor(d)
	d.MoveLockUntil = os.clock() + seconds
end

-- Returns true when it moved the dino itself this tick (the caller then skips its plain chase).
local function skirmish(d: Dino, player: Player, r: BasePart, dist: number): boolean
	if not isSkirmisher(d) or immobile(d) then
		return false
	end
	local pos = d.Root.Position
	local toTarget = flat(r.Position - pos)
	local fwd = if toTarget.Magnitude > 0.1 then toTarget.Unit else d.Root.CFrame.LookVector
	local side = Vector3.new(-fwd.Z, 0, fwd.X)
	local run = d.Def.Speed.Run
	local reach = reachTo(d, player)
	local hurtAt = d.Model:GetAttribute("HurtAt") or 0

	-- just got shot: dart sideways (not every time, so they're still hittable)
	if hurtAt ~= (d.LastHurtSeen or 0) then
		d.LastHurtSeen = hurtAt
		if dist > reach and rng:NextNumber() < 0.55 and special(d, "Dodge", 2.2) then
			local dir = side * (if rng:NextNumber() < 0.5 then 1 else -1)
			local free = steer(d, dir, 9) or dir
			burstTo(d, pos + free * 9 + fwd * 3, run * 1.6, 0.45)
			d.Orient.CFrame = CFrame.lookAt(Vector3.zero, fwd)
			return true
		end
	end

	-- hop back after biting, then come again (v137: only once the bite has landed - hopping back during
	-- the wind-up made every bite miss)
	local since = os.clock() - d.LastAttack
	if since > 0.32 and since < 0.9 and dist < reach + 2 and retreatSpeed(d, r) < 6 and special(d, "BackOff", 1.4) then
		local free = steer(d, -fwd, 7) or -fwd
		burstTo(d, pos + free * 7 + side * rng:NextNumber(-3, 3), run * 1.2, 0.5)
		d.Orient.CFrame = CFrame.lookAt(Vector3.zero, fwd)
		return true
	end

	-- pounce from a few strides out: a fast leap that lands a bite. Fair for kids: it waits for the
	-- normal bite cooldown, and only one dino of a pack pounces at a time.
	local packPounced = false
	if d.Group then
		for _, o in d.Group do
			if o ~= d and os.clock() - (o.LastSpecial.Pounce or 0) < 1.5 then
				packPounced = true
				break
			end
		end
	end
	if dist > reach + 1.5 and dist < 20 and not packPounced and os.clock() - d.LastAttack > d.Def.AttackCooldown
		and os.clock() - (d.LastSpecial.Pounce or 0) > 5 + (d.GroupIndex % 3) and special(d, "Pounce", 5) then
		local land = r.Position - fwd * math.max(reach * 0.6, 1.5)
		burstTo(d, land, run * 2.2, 0.55)
		d.Orient.CFrame = CFrame.lookAt(Vector3.zero, fwd)
		local look = d.Def.Look or {}
		d.Model:SetAttribute("AttackStyle", if look.Dome or look.Horns then "Headbutt" else "Bite")
		d.Model:SetAttribute("PounceAt", now())
		task.delay(0.4, function()
			local rr = charRoot(player)
			if rr and dinos[d.Model] and not d.Dead and (rr.Position - d.Root.Position).Magnitude <= reach + 3 then
				d.LastAttack = os.clock()
				d.Model:SetAttribute("AttackAt", now())
				damagePlayer(d, player, d.Def.Damage)
				local push = flat(rr.Position - d.Root.Position)
				if push.Magnitude > 0.1 then
					Net.Get("ItemFx"):FireClient(player, "Knock", Vector3.zero, { Velocity = push.Unit * 22 + Vector3.new(0, 10, 0) })
				end
			end
		end)
		return true
	end

	-- weave in instead of running a straight line (harder to hit, more alive)
	if dist > reach + 2 then
		local weave = math.sin(os.clock() * 3.2 + d.GroupIndex * 1.7) * math.clamp(dist * 0.35, 2, 7)
		moveTo(d, r.Position + side * weave, chaseSpeed(d, r))
		return true
	end
	return false
end

-- v132 hit and run: after a bite (tryAttack sets RegroupUntil) it backs off and circles you for a moment
local function regroup(d: Dino, r: BasePart): boolean
	local dd = d :: any
	if not dd.RegroupUntil or os.clock() > dd.RegroupUntil or os.clock() < (dd.RegroupAt or 0) or immobile(d) then
		return false
	end
	-- v137: you're walking off - forget the circling and come after you
	if retreatSpeed(d, r) > 6 then
		dd.RegroupUntil = nil
		return false
	end
	dd.OrbitDir = dd.OrbitDir or (if rng:NextNumber() < 0.5 then -1 else 1)
	local here = flat(d.Root.Position - r.Position)
	local ang = math.atan2(here.Z, here.X) + 0.45 * dd.OrbitDir
	local rad = reachTo(d, d.Target) + 10
	moveTo(d, r.Position + Vector3.new(math.cos(ang), 0, math.sin(ang)) * rad, d.Def.Speed.Run * 0.75)
	return true
end

-- Behaviours -------------------------------------------------------------------------------------------
local function wander(d: Dino)
	if d.Def.Cave and (not d.Goal or (flat(d.Goal) - flat(d.Root.Position)).Magnitude < 6 or os.clock() - d.StateSince > 25) then
		-- prowl between the cave's spawn points near home
		local options = {}
		for _, p in CollectionService:GetTagged("CaveSpawn") do
			if p:IsA("BasePart") and (p.Position - d.Home).Magnitude < 110 then
				table.insert(options, p.Position)
			end
		end
		d.Goal = if #options > 0 then options[rng:NextInteger(1, #options)] else d.Home
		d.StateSince = os.clock()
	end
	if not d.Goal or (flat(d.Goal) - flat(d.Root.Position)).Magnitude < 6 or os.clock() - d.StateSince > 25 then
		for _ = 1, 10 do
			local radius = if d.Def.Flyer then 120 else 60
			local a = rng:NextNumber(0, math.pi * 2)
			local p = d.Home + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(10, radius)
			local wet = isWater(p.X, p.Z)
			local okGround = d.Def.Flyer or d.Def.Aquatic or d.Owner or (not nearBase(p) and goodGround(p, 9))
			if (d.Def.Aquatic == true) == wet and not inOutpost(p) and okGround then
				d.Goal = p
				break
			end
		end
		d.StateSince = os.clock()
	end
	if d.Goal then
		-- graze: pause now and then
		if not d.Def.Flyer and (os.clock() % 12) < 3 then
			stop(d)
			d.Model:SetAttribute("Grazing", true)
		else
			d.Model:SetAttribute("Grazing", false)
			moveTo(d, d.Goal, d.Def.Speed.Walk)
		end
	end
end

local function flee(d: Dino, from: Vector3, speed: number?)
	local away = flat(d.Root.Position - from)
	if away.Magnitude < 0.1 then
		away = Vector3.new(1, 0, 0)
	end
	moveTo(d, d.Root.Position + away.Unit * 40, speed or d.Def.Speed.Run)
end

-- v152 "they just run away": a running dino now runs a bit slower than you sprint (27), gives up
-- after a few seconds and stops to catch its breath, and the bigger gentle ones turn round and fight.
local FLEE_CAP = 18 -- studs/s (a Gallimimus used to bolt at 34; you sprint at 27)
local FLEE_BURST = 3.5 -- seconds of running before it gets tired
local TIRED_TIME = 3.5 -- seconds it stands panting (a free shot / a free song)
local function fleeSpeed(d: Dino): number
	return math.min(d.Def.Speed.Run, if SURVIVAL then 14 else FLEE_CAP)
end

-- Stampede: when one herd member is hurt, the whole herd flees.
local function alertGroup(d: Dino, state: string, target: Player?)
	if d.Group then
		for _, other in d.Group do
			if other ~= d and not other.Dead and dinos[other.Model] then
				-- (v156: packmates only pile on while there's room under the hunter cap; the rest hang back)
				if target and HUNT_STATES[state] and not roomToHunt(other, target) then
					continue
				end
				other.Target = target or other.Target
				setState(other, state)
			end
		end
	end
end

local function nearestBait(d: Dino): Instance?
	if d.Def.Diet ~= "Carnivore" and d.Def.Diet ~= "Piscivore" then
		return nil
	end
	for _, tag in { "Bait", "Lure" } do
		for _, b in CollectionService:GetTagged(tag) do
			if b:IsA("BasePart") and (b:GetAttribute("Until") or 0) > now() and (b:GetAttribute("Attracts") == nil or b:GetAttribute("Attracts") == "Carnivore") then
				if (b.Position - d.Root.Position).Magnitude < (b:GetAttribute("Radius") or 100) then
					return b
				end
			end
		end
	end
	return nil
end

local function calmed(d: Dino): boolean
	if d.Def.Diet ~= "Herbivore" then
		return false
	end
	for _, b in CollectionService:GetTagged("Bait") do
		if b:IsA("BasePart") and b:GetAttribute("Calms") == "Herbivore" and (b.Position - d.Root.Position).Magnitude < (b:GetAttribute("Radius") or 60) then
			return true
		end
	end
	return false
end

-- Ally pets (Beastmaster companion, Wrangler tames, summoned packs) --------------------------------

-- Follow formation behind the owner, (right, back) in studs: two at the shoulders, then a row of three.
local FOLLOW_SLOTS = {
	Vector2.new(4.5, 6),
	Vector2.new(-4.5, 6),
	Vector2.new(0, 11),
	Vector2.new(9, 11),
	Vector2.new(-9, 11),
	Vector2.new(4.5, 16),
	Vector2.new(-4.5, 16),
}

local function allyThink(d: Dino)
	local owner = d.Owner :: Player
	local root = owner.Parent and charRoot(owner)
	if not root then
		stop(d)
		return
	end
	local model = d.Model
	-- Pets of a dino player (Pack Call) hunt Rangers instead of dinos
	local ownerChar = owner.Character
	-- a Rogue dino player's pack hunts Rangers; a Guardian's pack fights wild dinos like normal pets
	if ownerChar and ownerChar:GetAttribute("IsDino") and ownerChar:GetAttribute("DinoSide") ~= "Good" then
		local best, bestDist = nil, 60
		for _, p in Players:GetPlayers() do
			local r = charRoot(p)
			if p ~= owner and r and validTarget(p, d) then
				local dist = (r.Position - d.Root.Position).Magnitude
				if dist < bestDist then
					best, bestDist = p, dist
				end
			end
		end
		if best then
			local r = charRoot(best) :: BasePart
			moveTo(d, r.Position, d.Def.Speed.Run)
			if bestDist < d.Def.AttackRange + 3 and os.clock() - d.LastAttack > 1.4 then
				d.LastAttack = os.clock()
				model:SetAttribute("AttackAt", now())
				local h = best.Character and best.Character:FindFirstChildOfClass("Humanoid")
				if h then
					best.Character:SetAttribute("LastHitBy", `{owner.DisplayName}'s pack`)
					h:TakeDamage(model:GetAttribute("PetDamage") or 8)
				end
			end
			return
		end
	end
	-- pick a target: whatever is hunting the owner, or what the owner is shooting
	local target: Dino? = d.AllyTarget
	if target and (target.Dead or not dinos[target.Model] or (target.Root.Position - root.Position).Magnitude > 70) then
		target = nil
	end
	if not target then
		local best, bestDist = nil, 55
		local t = now()
		for _, other in dinos do
			if not other.Owner and not other.Dead then
				local dist = (other.Root.Position - root.Position).Magnitude
				local engaged = other.Target == owner or (other.Model:GetAttribute("LastAttacker") == owner.UserId and (other.Model:GetAttribute("AlertedAt") or 0) > t - 8)
				if engaged and dist < bestDist then
					best, bestDist = other, dist
				end
			end
		end
		target = best
	end
	d.AllyTarget = target
	if target then
		local dist = moveTo(d, target.Root.Position, d.Def.Speed.Run * 1.1)
		local reach = d.Def.AttackRange + (target.Model:GetAttribute("Size") or 4) * 0.5 + (model:GetAttribute("Size") or 3) * 0.3
		if dist <= reach and os.clock() - d.LastAttack > 1.1 then
			d.LastAttack = os.clock()
			model:SetAttribute("AttackAt", now())
			face(d, target.Root.Position)
			local dmg = (model:GetAttribute("PetDamage") or 10) * (model:GetAttribute("PetDamageMult") or 1) * (1 + (owner:GetAttribute("PerkPetDamage") or 0))
			local dealt = DamageService.Apply(target.Model, dmg, { Player = owner, Kind = "Pet", Weapon = "Pet", Pet = model })
			local c = owner.Character
			if c and (c:GetAttribute("FeralLinkUntil") or 0) > now() then
				local h = c:FindFirstChildOfClass("Humanoid")
				if h and h.Health > 0 then
					h.Health = math.min(h.MaxHealth, h.Health + dealt * 0.3)
				end
			end
		end
		return
	end
	-- follow in a tidy formation behind the owner: every ally of this owner gets its own slot,
	-- ordered by GroupIndex (companion, nursery pets, then summons/tames in spawn order)
	local rank = 1
	for _, o in dinos do
		if o ~= d and o.Owner == owner and not o.Dead and not o.Scripted and o.GroupIndex < d.GroupIndex then
			rank += 1
		end
	end
	local slot = FOLLOW_SLOTS[rank]
	if not slot then
		local k = rank - #FOLLOW_SLOTS - 1
		local side = if k % 2 == 0 then 1 else -1
		slot = Vector2.new(side * (4 + (k // 2 % 3) * 8), 18 + (k // 6) * 4)
	end
	local spread = math.clamp((model:GetAttribute("Size") or 4) / 4, 1, 2.5)
	local ownerBack = if ownerChar and ownerChar:GetAttribute("IsDino") then root.Size.Z * 0.5 else 0 -- big dino owners
	local goal = root.Position - root.CFrame.LookVector * (slot.Y * spread + ownerBack) + root.CFrame.RightVector * slot.X * spread
	local dist = (flat(goal) - flat(d.Root.Position)).Magnitude
	if dist > 60 then
		d.Model:PivotTo(CFrame.new(goal + Vector3.new(0, hoverY(d, goal.X, goal.Z) - goal.Y, 0)))
	elseif dist > 2.5 then
		moveTo(d, goal, if dist > 20 then d.Def.Speed.Run else d.Def.Speed.Walk * 1.3)
	else
		stop(d)
		face(d, d.Root.Position + root.CFrame.LookVector)
	end
end

local function think(d: Dino)
	local model = d.Model
	if d.Dead or d.Scripted then
		return
	end
	if d.Owner then
		allyThink(d)
		return
	end
	if model:GetAttribute("Health") <= 0 then
		return
	end
	-- Boss phases
	if d.Def.Phases then
		local frac = model:GetAttribute("Health") / model:GetAttribute("MaxHealth")
		local phase = 1
		for i, threshold in d.Def.Phases do
			if frac <= threshold then
				phase = i + 1
			end
		end
		if phase > d.BossPhase then
			d.BossPhase = phase
			model:SetAttribute("BossPhase", phase)
			d.LastSpecial.Roar = 0 -- roar on phase change
		end
	end
	if immobile(d) then
		stop(d)
		d.MoveLockUntil = nil
		return
	end
	if d.MoveLockUntil and os.clock() < d.MoveLockUntil then
		return -- a dodge / pounce / hop-back is still playing out
	end
	-- Getting shot always gets a reaction, however far away the shooter is.
	local hurtAt = model:GetAttribute("HurtAt") or 0
	local hurtRecently = hurtAt > now() - 2 and model:GetAttribute("LastAttacker")
	local provoked = hurtAt > now() - 15
	if hurtRecently then
		local attacker = Players:GetPlayerByUserId(model:GetAttribute("LastAttacker"))
		if attacker and validTarget(attacker, d) then
			if not d.Target or not validTarget(d.Target, d) or not charRoot(d.Target) then
				d.Target = attacker
			end
			if d.Target == attacker then
				d.LastSeenTarget = os.clock()
			end
		end
		if d.State == "Charge" then
			d.StateSince = os.clock() -- keep charging while the hits keep coming
			-- (v152: not running any more - a runner gets tired after a few seconds even under fire)
		end
	end

	-- v131 day creatures and night creatures: day dinos head home when night falls, night dinos at dawn
	-- (bosses, cave dinos, summoned minions and enraged egg parents stay; bosses leave at dawn on their own)
	local phase = DayNightService.GetPhase()
	-- (v152: not in the middle of a fight - it used to run off and vanish while you were hunting it)
	if d.State ~= "Retreat" and (phase == "Night" or phase == "Dawn") and not table.find(d.Def.Times, phase)
		and d.Def.Danger ~= "Apex" and not d.Def.Cave and not d.Enraged and not model:GetAttribute("Boss") and not model:GetAttribute("Minion")
		and not d.Hunter
		and not provoked and (model:GetAttribute("Sedation") or 0) <= 0
	then
		d.Target = nil
		setState(d, "Retreat")
	end
	if d.State == "Retreat" then
		-- run away from the nearest player (bosses: away from the outpost), then vanish
		local p = d.Root.Position
		local nearest, nd = nil, 170
		for _, pl in Players:GetPlayers() do
			local r = charRoot(pl)
			if r and (r.Position - p).Magnitude < nd then
				nearest, nd = r, (r.Position - p).Magnitude
			end
		end
		local from = if nearest and not model:GetAttribute("Boss") then nearest.Position
			else Vector3.new(BiomesConfig.List.Outpost.Center.X, p.Y, BiomesConfig.List.Outpost.Center.Y)
		local away = flat(p - from)
		if away.Magnitude < 0.1 then
			away = flat(d.Root.CFrame.LookVector)
		end
		moveTo(d, p + away.Unit * 60, d.Def.Speed.Run * 0.8)
		local t = os.clock() - d.StateSince
		if t > 14 or (not nearest and t > 2) then
			DinoService.Despawn(model)
		end
		return
	end

	if status(d, "ScaredUntil") then
		flee(d, d.Target and charRoot(d.Target) and charRoot(d.Target).Position or d.Root.Position + d.Root.CFrame.LookVector)
		return
	end

	-- v171: a survival run can take the wheel (dinos chewing on the generator, the Stalker)
	if d.Brain and d.Brain(d) then
		return
	end

	-- night bosses always hunt like Apex predators, whatever species they're built on
	-- (v171: so does everything a survival run sends at the camp)
	local danger = if model:GetAttribute("Boss") then "Apex" elseif d.Hunter then "Predator" else d.Def.Danger
	local bait = nearestBait(d)
	if bait and not hurtRecently then
		local dist = moveTo(d, (bait :: BasePart).Position, d.Def.Speed.Run * 0.8)
		if dist < 6 then
			stop(d)
		end
		return
	end

	if danger == "Docile" then
		local seen = perceive(d)
		local sleepy = (model:GetAttribute("Sedation") or 0) >= 50
		-- v152: the big gentle ones (a parasaur) stand their ground when hurt and fight back for a bit
		local brave = (d.Def.Damage or 0) > 0 and (model:GetAttribute("Size") or d.Def.Size) >= 8
		local near = seen and charRoot(seen) and (charRoot(seen).Position - d.Root.Position).Magnitude < 12
		if hurtRecently and d.State ~= "Flee" and d.State ~= "Tired" and d.State ~= "Defend" then
			d.Target = d.Target or seen
			if brave and not sleepy then
				setState(d, "Defend")
				if special(d, "DefendRoar", 10) then
					model:SetAttribute("RoarAt", now()) -- (a bellow so you know it's coming for you)
				end
			else
				setState(d, "Flee")
				alertGroup(d, "Flee", d.Target)
			end
		elseif near and d.State ~= "Flee" and d.State ~= "Tired" and d.State ~= "Defend" and d.State ~= "Shy" then
			-- (v152: someone walking up only makes it trot off a little, it doesn't bolt any more)
			d.Target = d.Target or seen
			setState(d, "Shy")
		end
		local r = d.Target and charRoot(d.Target)
		local dist = if r then (r.Position - d.Root.Position).Magnitude else math.huge
		if d.State == "Defend" then
			if not r or not validTarget(d.Target :: Player, d) or os.clock() - d.StateSince > 7 then
				setState(d, "Tired")
				return
			end
			if CreatureMoves.Think(creatureApi, d, d.Target :: Player, dist) then
				return
			end
			if dist > standOff(d) then
				moveTo(d, r.Position, math.min(chaseSpeed(d, r), FLEE_CAP))
			else
				stop(d)
				face(d, r.Position)
			end
			tryAttack(d, d.Target :: Player)
			return
		elseif d.State == "Shy" then
			if r then
				flee(d, r.Position, d.Def.Speed.Walk)
			end
			if os.clock() - d.StateSince > 2 or dist > 20 then
				setState(d, "Wander")
			end
			return
		elseif d.State == "Tired" then
			-- out of breath: stands still for a moment (the client shows it panting, head down)
			stop(d)
			model:SetAttribute("Grazing", true)
			if os.clock() - d.StateSince > TIRED_TIME then
				model:SetAttribute("Grazing", false)
				if hurtAt > now() - TIRED_TIME then
					setState(d, if brave and not sleepy then "Defend" else "Flee")
				else
					d.Target = nil
					setState(d, "Wander")
					d.Home = d.Root.Position
				end
			end
			return
		elseif d.State == "Flee" then
			-- v132: even the gentle ones fight back - a parasaur honks you away, a gallimimus kicks sand in your eyes
			if r and validTarget(d.Target :: Player, d) and CreatureMoves.Think(creatureApi, d, d.Target :: Player, dist) then
				return
			end
			-- a docile dino that can kick lashes out at anyone who gets right on top of it
			if r and (d.Def.Damage or 0) > 0 and dist < d.Def.AttackRange + 3 and tryAttack(d, d.Target :: Player) then
				local away = flat(d.Root.Position - r.Position)
				if away.Magnitude > 0.1 then
					burstTo(d, d.Root.Position + away.Unit * 10, fleeSpeed(d) * 1.3, 0.5)
				end
				return
			end
			-- too sleepy to run: it only stumbles off at a walk
			flee(d, if r then r.Position else d.Root.Position + d.Root.CFrame.LookVector, if sleepy then d.Def.Speed.Walk else fleeSpeed(d))
			if os.clock() - d.StateSince > FLEE_BURST then
				setState(d, "Tired")
			end
		else
			wander(d)
		end
		return
	end

	if calmed(d) and not hurtRecently then
		wander(d)
		return
	end

	-- Territorial: charge intruders, then go home
	if danger == "Territorial" then
		local territory = d.Def.Territory or 30
		if d.State ~= "Charge" then
			local seen = perceive(d)
			local r = seen and charRoot(seen)
			-- small scrappers (pachys, compys) come at anyone they spot nearby, not only in their patch
			local spotted = r and isSkirmisher(d) and (r.Position - d.Root.Position).Magnitude < d.Def.Sight * 0.7
			if hurtRecently or spotted or (r and (r.Position - d.Home).Magnitude < territory) then
				d.Target = d.Target or seen
				setState(d, "Charge")
				alertGroup(d, "Charge", d.Target)
			end
		end
		if d.State == "Charge" then
			local r = d.Target and validTarget(d.Target, d) and charRoot(d.Target)
			local leash = if provoked then math.max(territory * 2.5, d.Def.Sight * 4, 260) else territory * 2.5
			if not r or (r.Position - d.Home).Magnitude > leash or os.clock() - d.StateSince > (if provoked then 22 else 14) then
				d.Target = nil
				setState(d, "Return")
			else
				local dist = (r.Position - d.Root.Position).Magnitude
				-- v132 signature moves (horn charge, club spin, dome ram...)
				if CreatureMoves.Think(creatureApi, d, d.Target :: Player, dist) then
					return
				end
				if regroup(d, r) then
					-- backing off for a moment after a hit
				elseif not skirmish(d, d.Target :: Player, r, dist) then
					if (flat(r.Position) - flat(d.Root.Position)).Magnitude > standOff(d) then
						moveTo(d, r.Position, chaseSpeed(d, r))
					else
						stop(d)
						face(d, r.Position)
					end
				end
				tryAttack(d, d.Target :: Player)
			end
		elseif d.State == "Return" then
			if moveTo(d, d.Home, d.Def.Speed.Walk) < 8 then
				setState(d, "Wander")
			end
		else
			wander(d)
		end
		return
	end

	-- Predators, Mutants, Apex
	local target = d.Target
	if target and (not validTarget(target, d) or not charRoot(target)) then
		target = nil
		d.Target = nil
	end
	if not target then
		local seen = perceive(d)
		if seen then
			d.Target = seen
			target = seen
			d.LastSeenTarget = os.clock()
			setState(d, if danger == "Apex" then "Attack" else "Stalk")
			alertGroup(d, "Stalk", seen)
			-- v115: cave dinos give themselves away with a screech when they spot you (fair warning
			-- in the dark), then hold back a moment before the rush
			if d.Def.Cave and special(d, "Spotted", 14) then
				model:SetAttribute("RoarAt", now())
			end
		end
	end
	if not target then
		if d.State == "Return" then
			if moveTo(d, d.Home, d.Def.Speed.Walk) < 8 then
				setState(d, "Wander")
			end
		elseif d.Goal and d.State == "Investigate" then
			if moveTo(d, d.Goal, d.Def.Speed.Walk * 1.4) < 8 then
				d.Goal = nil
				setState(d, "Wander")
			end
		else
			if d.Goal and model:GetAttribute("AlertedAt") and (model:GetAttribute("AlertedAt") or 0) > now() - 1 then
				setState(d, "Investigate")
			end
			wander(d)
		end
		return
	end

	local r = charRoot(target :: Player) :: BasePart
	local dist = (r.Position - d.Root.Position).Magnitude
	if lineOfSight(d.Root.Position + Vector3.new(0, 2, 0), r.Position) then
		d.LastSeenTarget = os.clock()
	end
	if not d.Hunter and (os.clock() - d.LastSeenTarget > 12 or (dist > d.Def.Sight * 2.5 and not provoked)) then
		d.Target = nil
		setState(d, "Return")
		return
	end
	-- Predators (not mutants/apex) break off when badly hurt. v152: only at the very end (12%, was 20%),
	-- and they limp away at a walk, so you can still finish the fight instead of chasing it across the map
	if danger == "Predator" and not d.Hunter and model:GetAttribute("Health") / model:GetAttribute("MaxHealth") < 0.12 then
		setState(d, "Flee")
		flee(d, r.Position, d.Def.Speed.Walk * 1.3)
		return
	end

	if d.State == "Stalk" then
		-- creep in at walk speed; pack members spread to flank
		local goal = r.Position
		if d.Group and #d.Group > 1 and d.GroupIndex > 1 then
			local angle = (d.GroupIndex - 1) * (math.pi * 2 / #d.Group)
			goal = r.Position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 16
		end
		moveTo(d, goal, d.Def.Speed.Walk * 1.3)
		local held = d.Def.Cave and os.clock() - d.StateSince < 1.6
		-- (v137: someone walking away from a stalker gets chased now, not followed at a crawl)
		local leaving = retreatSpeed(d, r) > 6 and os.clock() - d.StateSince > 1.5
		if not held and (dist < 32 or leaving or os.clock() - d.StateSince > 8) then
			setState(d, "Attack")
			alertGroup(d, "Attack", target)
		end
	else
		setState(d, "Attack")
		-- v132 signature moves: telegraphed pounces, charges, dives, howls... (also from the waiting ring,
		-- so creatures waiting for a turn still do something)
		if CreatureMoves.Think(creatureApi, d, target :: Player, dist) then
			return
		end
		if d.Def.Flyer then
			-- circle, then dive
			local t = os.clock() - d.StateSince
			if t % 6 < 4 then
				d.Altitude = 30
				local a = t * 0.8 + d.GroupIndex
				moveTo(d, r.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * 25, d.Def.Speed.Walk)
			else
				d.Altitude = 3
				moveTo(d, r.Position, d.Def.Speed.Run)
				tryAttack(d, target :: Player)
			end
		else
			local free = danger == "Apex" or d.Enraged or model:GetAttribute("Boss") ~= nil
			if not free and not takeSlot(d, target :: Player) then
				-- no room in the fight yet: prowl round it facing in, ready to step in when a slot frees up
				local dd = d :: any
				dd.OrbitDir = dd.OrbitDir or (if rng:NextNumber() < 0.5 then -1 else 1)
				local here = flat(d.Root.Position - r.Position)
				local ang = math.atan2(here.Z, here.X) + 0.28 * dd.OrbitDir
				local rad = 20 + (d.GroupIndex % 3) * 4 + math.min(d.Def.Size, 12) * 0.4
				moveTo(d, r.Position + Vector3.new(math.cos(ang), 0, math.sin(ang)) * rad, d.Def.Speed.Walk * 1.3)
				return
			end
			local goal = r.Position
			if d.Group and #d.Group > 1 and d.GroupIndex > 1 and dist > 10 then
				local angle = (d.GroupIndex - 1) * (math.pi * 2 / #d.Group)
				goal = r.Position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 6
			end
			if regroup(d, r) then
				-- backing off and circling for a moment after a bite
			elseif skirmish(d, target :: Player, r, dist) then
				-- weaving / pouncing / dodging
			elseif (flat(r.Position) - flat(d.Root.Position)).Magnitude > standOff(d) then
				moveTo(d, goal, chaseSpeed(d, r))
			else
				stop(d)
				face(d, r.Position)
			end
			tryAttack(d, target :: Player)
		end
		useAbilities(d, target :: Player, dist)
		if BossPowers.Has(d) then
			BossPowers.Think(bossApi, d, target :: Player, dist)
		end
	end
end

-- Spawning -----------------------------------------------------------------------------------------------

-- v122: the fantasy biomes spawn themed versions of their dinos (ReplicatedStorage.DinoModels.<Theme>_<Species>)
-- v124: Shipwreck Bay's creatures aren't dinosaurs at all any more, so they get their own names
-- (same species underneath: same stats, AI and drops)
-- v158: the tables live in Config.DinoForms (the Gene Lab shows and plays the same looks)
local DinoFormsConfig = require(game:GetService("ReplicatedStorage").Shared.Config.DinoForms)
local BIOME_THEME = DinoFormsConfig.BiomeTheme
local THEME_PREFIX = DinoFormsConfig.ThemePrefix
local THEME_NAMES = DinoFormsConfig.ThemeNames
local function themedName(theme: string, species: string, plain: string): string
	local names = THEME_NAMES[theme]
	if names and names[species] then
		return names[species]
	end
	local prefix = THEME_PREFIX[theme]
	return if prefix then `{prefix} {plain}` else plain
end

local function count(): number
	local n = 0
	for _ in dinos do
		n += 1
	end
	return n
end

function DinoService.Spawn(species: string, position: Vector3, opts: { Group: { Dino }?, GroupIndex: number?, Enraged: boolean?, TargetPlayer: Player?, Owner: Player?, Size: number?, PetDamage: number?, Floor: boolean? }?): Model?
	opts = opts or {}
	local def = Dinos[species]
	if not def then
		return nil
	end
	local biome = WorldShape.BiomeAt(position.X, position.Z)
	-- fantasy biomes dress their wild dinos (Gummy / Toy / Woolly models); pets and cave dinos stay normal
	local theme = if opts.Owner or def.Cave or def.NightBoss then nil else BIOME_THEME[biome]
	local model = DinoBuilder.Build(species, opts.Size, theme)
	local themed = model:GetAttribute("Theme") ~= nil
	local tier = (BiomesConfig.List[biome] and BiomesConfig.List[biome].Tier) or 1
	local level = DinosConfig.LevelForTier(tier)
	-- Richer biomes breed tougher dinos (Config.Biomes[*].DinoPower: health and bite)
	local power = if opts.Owner then 1 else ((BiomesConfig.List[biome] and BiomesConfig.List[biome].DinoPower) or 1)
	-- (softened: deep biomes were bullet sponges; Fracture went from 3.5x to ~2.5x health)
	local healthScale = (1 + math.max(tier - 1, 0) * 0.08) * (1 + (power - 1) * 0.8)
	model:SetAttribute("Health", def.Health * healthScale)
	model:SetAttribute("MaxHealth", def.Health * healthScale)
	model:SetAttribute("Level", level + math.floor((power - 1) * 10))
	model:SetAttribute("Power", power)
	model:SetAttribute("Danger", def.Danger)
	model:SetAttribute("DisplayName", if themed then themedName(theme :: string, species, def.DisplayName) else def.DisplayName)
	model:SetAttribute("Flyer", def.Flyer == true)
	model:SetAttribute("SedationResist", def.SedationResist)
	model:SetAttribute("Biome", biome)
	if def.NightStealth then
		CollectionService:AddTag(model, "NightStealth")
	end
	if def.Size >= 12 then
		model:SetAttribute("ShakeSize", def.Size)
		model:SetAttribute("StepInterval", math.clamp(def.Size / 30, 0.5, 1.4))
		CollectionService:AddTag(model, "BigFootsteps")
	end

	local root = model.PrimaryPart :: BasePart
	local hip = model:GetAttribute("HipHeight") or 3
	local altitude = if def.Flyer then 30 else 0
	local y = if opts.Floor then position.Y + hip -- (v177: upstairs in a raid building: exactly here)
		elseif def.Cave then (caveGround(position.X, position.Z, position.Y) or position.Y) + hip
		else groundY(position.X, position.Z) + (if def.Flyer then altitude else hip)
	model:PivotTo(CFrame.new(position.X, y, position.Z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
	local att = Instance.new("Attachment")
	att.Parent = root
	local align = Instance.new("AlignPosition")
	align.Mode = Enum.PositionAlignmentMode.OneAttachment
	align.Attachment0 = att
	align.MaxForce = math.huge
	align.MaxVelocity = 0.01
	align.Responsiveness = 30
	align.Position = root.Position
	align.Parent = root
	local orient = Instance.new("AlignOrientation")
	orient.Mode = Enum.OrientationAlignmentMode.OneAttachment
	orient.Attachment0 = att
	orient.MaxTorque = math.huge
	orient.Responsiveness = 14
	orient.CFrame = root.CFrame.Rotation
	orient.Parent = root
	root.Massless = false
	if opts.Owner then
		-- pets can't be shot and don't give rewards
		model:SetAttribute("Ally", true)
		model:SetAttribute("OwnerId", opts.Owner.UserId)
		model:SetAttribute("PetDamage", opts.PetDamage or 10)
		model:SetAttribute("Danger", "Docile")
		CollectionService:AddTag(model, "ShotIgnore")
	else
		CollectionService:AddTag(model, "Damageable")
	end
	CollectionService:AddTag(model, "Dino")
	model.Parent = folder
	pcall(function()
		root:SetNetworkOwner(nil)
	end)

	local d: Dino = {
		Model = model, Root = root, Def = def, Species = species, Biome = biome, Home = position,
		State = "Wander", StateSince = os.clock(), Target = opts.TargetPlayer, Goal = nil, Path = nil, PathIndex = 1, PathAt = 0,
		LastAttack = 0, LastSpecial = {}, NextThink = os.clock() + rng:NextNumber(0, THINK), Group = opts.Group, GroupIndex = opts.GroupIndex or 1,
		Align = align, Orient = orient, LastSeenTarget = os.clock(), FarSince = nil, Enraged = opts.Enraged == true, BossPhase = 1,
		Altitude = altitude, Dead = false, Owner = opts.Owner, AllyTarget = nil,
	}
	if d.Enraged then
		model:SetAttribute("Enraged", true)
		d.State = "Attack"
	end
	dinos[model] = d
	if opts.Group then
		table.insert(opts.Group, d)
		-- v137: pack / herd members step much more quietly (SfxController), or a raptor pack sounds like a stampede
		if def.GroupSize and (def.GroupSize[2] or 1) > 1 then
			model:SetAttribute("Pack", true)
		end
	end
	DinoService.Spawned:Fire(model)
	return model
end

function DinoService.Despawn(model: Model)
	local d = dinos[model]
	dinos[model] = nil
	if apexPins[model] then
		MapPinService.Remove(apexPins[model])
		apexPins[model] = nil
	end
	if d then
		d.Dead = true
		releaseSlot(d)
	end
	DinoService.Despawned:Fire(model)
	model:Destroy()
end

function DinoService.Get(model: Model): Dino?
	return dinos[model]
end

function DinoService.All(): { [Model]: Dino }
	return dinos
end

local function weightedPick(weights: { [string]: number }, filter: (string) -> boolean): string?
	local total = 0
	for id, w in weights do
		if filter(id) then
			total += w
		end
	end
	if total <= 0 then
		return nil
	end
	local roll = rng:NextNumber() * total
	for id, w in weights do
		if filter(id) then
			roll -= w
			if roll <= 0 then
				return id
			end
		end
	end
	return nil
end

local function pickSpecies(biome: string): string?
	local tables = SpawnTables.Biomes[biome]
	if not tables then
		return nil
	end
	-- v131: day creatures by day (dawn to dusk), night creatures only at night - no more mixing at dusk
	local phase = DayNightService.GetPhase()
	local list = if phase == "Night" then tables.NightTable else tables.DayTable
	return weightedPick(list, function(id)
		local def = Dinos[id]
		return def ~= nil and table.find(def.Times, phase) ~= nil
	end) or weightedPick(list, function()
		return true
	end)
end

local function spawnPoint(around: Vector3, aquatic: boolean?): Vector3?
	for _ = 1, 30 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(140, 260)
		local p = around + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local land = aquatic or (not nearBase(p) and goodGround(p, 5))
		if math.abs(p.X) < 1080 and math.abs(p.Z) < 1080 and not inOutpost(p) and land and (isWater(p.X, p.Z) == (aquatic == true)) then
			local biome = WorldShape.BiomeAt(p.X, p.Z)
			if biome ~= "Outpost" and biome ~= "Fracture" then
				return Vector3.new(p.X, 0, p.Z)
			end
		end
	end
	return nil
end

local function spawnGroupNear(player: Player, room: number)
	local root = charRoot(player)
	if not root then
		return
	end
	local point = spawnPoint(root.Position)
	if not point then
		return
	end
	local biome = WorldShape.BiomeAt(point.X, point.Z)
	local species = pickSpecies(biome)
	if not species then
		return
	end
	local def = Dinos[species]
	if def.Aquatic then
		point = spawnPoint(root.Position, true)
		if not point then
			return
		end
	end
	if def.Danger == "Apex" or def.NightBoss then
		return
	end
	-- v131: a whole pack used to land on top of the cap (6 nearby + a pack of 4 = 10 on one player)
	local n = math.min(rng:NextInteger(def.GroupSize[1], def.GroupSize[2]), math.max(room, 1))
	local group = {}
	-- spread the group in a loose ring so nobody spawns inside a packmate
	local spacing = math.max(3, def.Size * 1.0)
	local start = rng:NextNumber(0, math.pi * 2)
	for i = 1, n do
		local spot = point
		if i > 1 then
			for _ = 1, 6 do
				local a = start + (i - 1) * (math.pi * 2 / (n - 1)) + rng:NextNumber(-0.3, 0.3)
				local r = spacing * rng:NextNumber(1, 1.6)
				local p = point + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
				if def.Aquatic or goodGround(p, 6) then
					spot = p
					break
				end
				start += 0.7
			end
		end
		DinoService.Spawn(species, spot, { Group = group, GroupIndex = i })
	end
end

function DinoService.SpawnApex(species: string?)
	local candidates = {}
	for id, def in Dinos do
		if def.Danger == "Apex" and not def.NightBoss and #def.Biomes > 0 and (species == nil or id == species) then
			table.insert(candidates, id)
		end
	end
	local id = species or candidates[rng:NextInteger(1, #candidates)]
	local def = Dinos[id]
	if not def then
		return
	end
	local biome = def.Biomes[rng:NextInteger(1, #def.Biomes)]
	local center = BiomesConfig.List[biome].Center
	local pos = Vector3.new(center.X + rng:NextNumber(-80, 80), 0, center.Y + rng:NextNumber(-80, 80))
	local model = DinoService.Spawn(id, pos)
	if model then
		apexPins[model] = MapPinService.Add("Apex", pos, { Label = def.DisplayName, Color = Color3.fromRGB(200, 20, 40) })
		Net.Get("Announce"):FireAllClients({
			Icon = "BloodMoon",
			Text = string.upper(def.DisplayName) .. " IS AWAKE!",
			Subtext = `Go to {BiomesConfig.List[biome].DisplayName}! Bring friends!`,
			Color = Color3.fromRGB(220, 40, 50),
		})
	end
	return model
end

-- Night bosses ---------------------------------------------------------------------------------------------
-- v131: two bosses per biome, each spawning in its own biome (Config.NightBosses). Health is set for ONE
-- hunter and grows as more players join the fight (every player who hit it in the last HunterWindow s).

local NightBosses = require(Shared.Config.NightBosses)
local nightBoss: Model? = nil
local nightBossPin: string? = nil
local lastBossId: string? = nil
local lastInBiome: { [string]: string } = {}
local hunters: { [number]: number } = {} -- UserId -> os.clock() of their last hit on the boss

function DinoService.GetNightBoss(): Model?
	return nightBoss
end

-- Debug / admin: make a boss use one of its powers on `target` right now (BossPowers.Sets names).
function DinoService.ForceBossPower(model: Model, target: Player, name: string): boolean
	local d = dinos[model]
	return d ~= nil and BossPowers.Force(bossApi, d, target, name)
end

-- v132 debug: make a creature use one of its moves now (CreatureMoves key or move name)
function DinoService.ForceCreatureMove(model: Model, target: Player, name: string): boolean
	local d = dinos[model]
	return d ~= nil and CreatureMoves.Force(creatureApi, d, target, name)
end

local function clearNightBoss()
	if nightBossPin then
		MapPinService.Remove(nightBossPin)
		nightBossPin = nil
	end
	nightBoss = nil
	table.clear(hunters)
	ReplicatedStorage:SetAttribute("NightBossAlive", false)
	ReplicatedStorage:SetAttribute("NightBossPos", nil)
end

local function spotOk(x: number, z: number, biome: string?): boolean
	local b = WorldShape.BiomeAt(x, z)
	if b == "Outpost" or b == "Fracture" or (biome and b ~= biome) then
		return false
	end
	local outpost = BiomesConfig.List.Outpost.Center
	if (Vector2.new(x, z) - outpost).Magnitude <= NightBosses.MinDistanceFromOutpost
		or HazardService.InCamp(Vector3.new(x, 0, z), NightBosses.MinDistanceFromCamps) or isWater(x, z) or math.abs(x) > 1000 or math.abs(z) > 1000
	then
		return false
	end
	local h = WorldShape.Height(x, z)
	return math.abs(WorldShape.Height(x + 10, z) - h) <= 8 and math.abs(WorldShape.Height(x, z + 10) - h) <= 8
end

-- A dry, fairly flat spot inside the boss's own biome, away from the outpost and the camps.
local function bossSpot(biome: string?): Vector3?
	local b = biome and BiomesConfig.List[biome]
	for i = 1, 200 do
		local x, z
		if b then
			local a, r = rng:NextNumber(0, math.pi * 2), math.sqrt(rng:NextNumber()) * b.Radius * (if i < 120 then 0.8 else 1.1)
			x, z = b.Center.X + math.cos(a) * r, b.Center.Y + math.sin(a) * r
		else
			x, z = rng:NextNumber(-950, 950), rng:NextNumber(-950, 950)
		end
		if spotOk(x, z, biome) then
			return Vector3.new(x, 0, z)
		end
	end
	-- nothing passed: any dry spot in the biome, then anywhere
	if b then
		for _ = 1, 80 do
			local a, r = rng:NextNumber(0, math.pi * 2), math.sqrt(rng:NextNumber()) * b.Radius
			local x, z = b.Center.X + math.cos(a) * r, b.Center.Y + math.sin(a) * r
			if WorldShape.BiomeAt(x, z) == biome and not isWater(x, z) then
				return Vector3.new(x, 0, z)
			end
		end
		return bossSpot(nil)
	end
	return nil
end

-- Tonight's boss: the Calendar's featured boss if it didn't come last night; otherwise a biome (where
-- players are counts 3x more) and then whichever of its two didn't come last time there.
local function pickBoss(): string?
	local featured = require(Shared.Modules.Calendar).BossToday()
	if NightBosses.List[featured] and featured ~= lastBossId then
		return featured
	end
	local weights = {}
	for _, b in NightBosses.BiomeOrder do
		weights[b] = 1
	end
	for _, p in Players:GetPlayers() do
		local r = charRoot(p)
		local b = r and WorldShape.BiomeAt(r.Position.X, r.Position.Z)
		if b and weights[b] then
			weights[b] += 3
		end
	end
	local biome = weightedPick(weights, function()
		return true
	end)
	local ids = {}
	for id, cfg in NightBosses.List do
		if cfg.Biome == biome and id ~= lastBossId and not cfg.Run then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	for _, id in ids do
		if id ~= lastInBiome[biome :: string] then
			return id
		end
	end
	return ids[1]
end

-- (Re)size the boss for how many players are fighting it; the health bar keeps its fraction.
local function rescaleBoss(model: Model, announce: boolean)
	local id = model:GetAttribute("Boss")
	local cfg = id and NightBosses.List[id]
	local base = model:GetAttribute("BossBaseHealth")
	if not cfg or not base then
		return
	end
	local t = os.clock()
	local n = 0
	for userId, at in hunters do
		if t - at > NightBosses.HunterWindow or not Players:GetPlayerByUserId(userId) then
			hunters[userId] = nil
		else
			n += 1
		end
	end
	n = math.max(1, n)
	if n == model:GetAttribute("BossHunters") then
		return
	end
	local grew = n > (model:GetAttribute("BossHunters") or 1)
	local hp, max = model:GetAttribute("Health") or 0, model:GetAttribute("MaxHealth") or 1
	if hp <= 0 then
		return
	end
	local newMax = math.floor(base * (1 + (cfg.PerHunter or 0.8) * (n - 1)))
	model:SetAttribute("MaxHealth", newMax)
	model:SetAttribute("Health", math.max(1, hp / max * newMax))
	model:SetAttribute("BossHunters", n)
	if announce and grew then
		Net.Get("Feed"):FireAllClients({ Text = `{cfg.DisplayName} grows stronger: {n} hunters!`, Color = cfg.Color })
	end
end

function DinoService.SpawnNightBoss(id: string?, bloodMoon: boolean?, run: { Pos: Vector3, Health: number, Subtext: string, Size: number? }?): Model?
	if nightBoss and nightBoss.Parent and (nightBoss:GetAttribute("Health") or 0) > 0 then
		return nil -- only one boss at a time
	end
	id = id or pickBoss()
	local cfg = id and NightBosses.List[id]
	local def = cfg and Dinos[cfg.Species]
	if not cfg or not def then
		return nil
	end
	local pos = if run then run.Pos else bossSpot(cfg.Biome)
	if not pos then
		warn("[DinoService] no spot for the night boss")
		return nil
	end
	local size = if run and run.Size then run.Size else def.Size -- (v177: no giants in a survival run)
	local model = DinoService.Spawn(cfg.Species, pos, { Size = size })
	if not model then
		return nil
	end
	lastBossId = id
	lastInBiome[cfg.Biome] = id
	nightBoss = model
	table.clear(hunters)
	local hp = math.floor((if run then run.Health else cfg.Health) * (if bloodMoon then NightBosses.BloodMoonHealth else 1))
	model:SetAttribute("Boss", id)
	model:SetAttribute("DisplayName", cfg.DisplayName)
	model:SetAttribute("Danger", "Apex")
	model:SetAttribute("BossBaseHealth", hp)
	model:SetAttribute("BossHunters", 1)
	model:SetAttribute("Health", hp)
	model:SetAttribute("MaxHealth", hp)
	model:SetAttribute("Level", 60)
	model:SetAttribute("Power", cfg.Damage)
	model:SetAttribute("BossDamage", cfg.PowerDamage or 1)
	model:SetAttribute("SpeedMult", cfg.Speed)
	model:SetAttribute("Size", size)
	model:SetAttribute("BossPayout", math.floor(cfg.Payout * (if bloodMoon then NightBosses.BloodMoonPayout else 1)))
	model:SetAttribute("BossShards", cfg.Shards)
	model:SetAttribute("SedationResist", 1) -- can't be tranquilized
	CollectionService:AddTag(model, "NightBoss")
	if def.Size >= 12 then
		model:SetAttribute("ShakeSize", size)
		CollectionService:AddTag(model, "BigFootsteps")
	end
	-- every player who lands a hit joins the hunt (and the boss gets tougher for the squad)
	model:GetAttributeChangedSignal("HurtAt"):Connect(function()
		local uid = model:GetAttribute("LastAttacker")
		if type(uid) == "number" then
			local fresh = hunters[uid] == nil
			hunters[uid] = os.clock()
			if fresh then
				rescaleBoss(model, true)
			end
		end
	end)

	-- glowing when it first appears (seen through walls), then it fades
	local glow = Instance.new("Highlight")
	glow.Name = "BossGlow"
	glow.FillColor = cfg.Color
	glow.OutlineColor = Color3.fromRGB(255, 240, 230)
	glow.FillTransparency = 0.45
	glow.OutlineTransparency = 0
	glow.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	glow.Parent = model
	task.delay(NightBosses.HighlightSeconds, function()
		if glow.Parent then
			local tween = game:GetService("TweenService"):Create(glow, TweenInfo.new(3), { FillTransparency = 1, OutlineTransparency = 1 })
			tween.Completed:Once(function()
				glow:Destroy()
			end)
			tween:Play()
		end
	end)

	local biomeName = BiomesConfig.List[cfg.Biome] and BiomesConfig.List[cfg.Biome].DisplayName or cfg.Biome
	nightBossPin = MapPinService.Add("Boss", pos, { Label = cfg.DisplayName, Color = cfg.Color })
	ReplicatedStorage:SetAttribute("NightBossAlive", true)
	ReplicatedStorage:SetAttribute("NightBossName", cfg.DisplayName)
	ReplicatedStorage:SetAttribute("NightBossId", id) -- the boss bar's loot panel (v92)
	ReplicatedStorage:SetAttribute("NightBossPos", pos)
	Net.Get("Announce"):FireAllClients({
		Icon = "BloodMoon",
		Text = string.upper(cfg.DisplayName) .. " IS HERE!",
		Subtext = if run then run.Subtext else `Go to {biomeName}! Bring friends!`,
		Color = cfg.Color,
	})
	if not run then
		Net.Get("Feed"):FireAllClients({ Text = `NIGHT BOSS: {cfg.DisplayName} is in {biomeName}!`, Color = cfg.Color })
	end
	EffectsService.ShakeAt(pos, 0.6, 2000)
	-- the boss roars as it rises (DinoClient / SfxController react to RoarAt)
	task.delay(1.5, function()
		if model.Parent then
			model:SetAttribute("RoarAt", now())
		end
	end)
	return model
end

-- keep the map pin + music position on the boss, its size in step with the hunters; clear it when it dies / leaves
local function trackNightBoss()
	if not nightBoss then
		return
	end
	if not nightBoss.Parent or (nightBoss:GetAttribute("Health") or 0) <= 0 or nightBoss:GetAttribute("Dead") then
		clearNightBoss()
		return
	end
	rescaleBoss(nightBoss, false)
	local root = nightBoss.PrimaryPart
	if root then
		ReplicatedStorage:SetAttribute("NightBossPos", root.Position)
		if nightBossPin then
			MapPinService.Move(nightBossPin, root.Position)
		end
	end
end

-- v113 Deep Mines: cave dinos come out of the dark from spawn points out of sight. Gloomstalker packs
-- anywhere past the first stretch, Crystalback Geodons only in the deeper half.
-- v114: every cave has its own dinos (Config.Mining.Caves[...].Dinos, with an optional MinDepth).
local function caveSpecies(cave, depth: number): string?
	local total = 0
	for _, e in cave.Dinos do
		if depth >= (e.MinDepth or 0) and Dinos[e.Id] then
			total += e.Weight
		end
	end
	local roll = rng:NextNumber() * total
	for _, e in cave.Dinos do
		if depth >= (e.MinDepth or 0) and Dinos[e.Id] then
			roll -= e.Weight
			if roll <= 0 then
				return e.Id
			end
		end
	end
	return nil
end
-- v115: a calm moment when you walk in (no spawns for the first stretch), and never right by the mouth
local CAVE_GRACE = 25
local ENTRANCE_SAFE = 110
local caveEnteredAt: { [Player]: number } = {}
local function spawnCaveNear(root: BasePart, player: Player?)
	local cave = Mining.CaveAt(root.Position)
	if not cave then
		return
	end
	if player and os.clock() - (caveEnteredAt[player] or 0) < CAVE_GRACE then
		return
	end
	local fromMouth = (Vector3.new(root.Position.X, 0, root.Position.Z) - Vector3.new(cave.Entrance.X, 0, cave.Entrance.Z)).Magnitude
	if fromMouth < ENTRANCE_SAFE * 0.6 then
		return -- still in the entrance tunnel
	end
	local near = 0
	for _, d in dinos do
		if d.Def.Cave and (d.Root.Position - root.Position).Magnitude < 320 then
			near += 1
		end
	end
	if near >= 5 or rng:NextNumber() < 0.5 then -- at most ~5 nearby, and they trickle in
		return
	end
	local options = {}
	for _, p in CollectionService:GetTagged("CaveSpawn") do
		if p:IsA("BasePart") and p:GetAttribute("Cave") == cave.Id then
			local dist = (p.Position - root.Position).Magnitude
			local mouth = (Vector3.new(p.Position.X, 0, p.Position.Z) - Vector3.new(cave.Entrance.X, 0, cave.Entrance.Z)).Magnitude
			if dist > 75 and dist < 190 and mouth > ENTRANCE_SAFE and not lineOfSight(root.Position, p.Position) then
				table.insert(options, p)
			end
		end
	end
	if #options == 0 then
		return
	end
	local sp = options[rng:NextInteger(1, #options)]
	local depth = sp:GetAttribute("Depth") or 0
	local species = caveSpecies(cave, depth)
	local def = species and Dinos[species]
	if not species or not def then
		return
	end
	local n = rng:NextInteger(def.GroupSize[1], def.GroupSize[2])
	local group = {}
	for i = 1, n do
		local off = if i == 1 then Vector3.zero else Vector3.new(rng:NextNumber(-5, 5), 0, rng:NextNumber(-5, 5))
		DinoService.Spawn(species, sp.Position + off, { Group = group, GroupIndex = i })
	end
end

local function spawnLoop()
	while true do
		task.wait(2)
		local total = count()
		for _, player in Players:GetPlayers() do
			local root = charRoot(player)
			if not (root and Mining.InCave(root.Position)) then
				caveEnteredAt[player] = nil
			end
			if root and Mining.InCave(root.Position) then
				if not caveEnteredAt[player] then
					caveEnteredAt[player] = os.clock()
				end
				if total < SpawnTables.MaxDinosServer then
					spawnCaveNear(root, player)
					total = count()
				end
			-- v156: nothing spawns for someone safe inside the outpost or a camp. Dinos used to keep
			-- spawning round you while you waited for the night to pass, piled up outside the walls,
			-- and all jumped you at once when the gate opened.
			elseif root and total < SpawnTables.MaxDinosServer and not player:GetAttribute("InSafeZone") then
				local near = 0
				for _, d in dinos do
					-- (pets, bosses and retreating dinos don't count against the wild ones near you)
					if not d.Owner and d.State ~= "Retreat" and not d.Model:GetAttribute("Boss") and (d.Root.Position - root.Position).Magnitude < 320 then
						-- (v153: tiny ones like a Compy flock count as half, so one flock doesn't fill your area)
						near += if (d.Def.Size or 5) < 3 then 0.5 else 1
					end
				end
				if near < SpawnTables.MaxDinosPerPlayer - 0.5 then
					spawnGroupNear(player, math.floor(SpawnTables.MaxDinosPerPlayer - near))
					total = count()
				end
			end
		end
		-- despawn far-away dinos
		for model, d in dinos do
			local close = false
			for _, player in Players:GetPlayers() do
				local root = charRoot(player)
				if root and (root.Position - d.Root.Position).Magnitude < 480 then
					close = true
					break
				end
			end
			if close or d.Def.Danger == "Apex" or d.Owner or d.Model:GetAttribute("Boss") then
				d.FarSince = nil
			else
				d.FarSince = d.FarSince or os.clock()
				if os.clock() - d.FarSince > 25 then
					DinoService.Despawn(model)
				end
			end
		end
	end
end

-- Threat meter: player attribute "Threat" (0..1) when a predator+ is stalking them.
local function updateThreat()
	for _, player in Players:GetPlayers() do
		local root = charRoot(player)
		local threat = 0
		if root then
			for _, d in dinos do
				if d.Target == player and (d.State == "Stalk" or d.State == "Attack" or d.State == "Charge") then
					local dist = (d.Root.Position - root.Position).Magnitude
					local danger = DinosConfig.DangerClasses[d.Def.Danger].Order
					if danger >= 3 and dist < 90 then
						threat = math.max(threat, 1 - dist / 90 + 0.3)
					end
				end
			end
		end
		player:SetAttribute("Threat", math.clamp(threat, 0, 1))
	end
end

-- v171 what a survival run needs to drive dinos itself (Services/SurvivalService)
DinoService.MoveTo = moveTo
DinoService.Stop = stop
DinoService.Face = face
DinoService.Bite = tryAttack
DinoService.Hurt = damagePlayer
DinoService.Flee = flee
DinoService.SetState = setState
DinoService.ValidTarget = validTarget
function DinoService.Hunt(model: Model, player: Player)
	local d = dinos[model]
	if d and not d.Dead then
		d.Hunter = true
		d.Target = player
		d.LastSeenTarget = os.clock()
		if d.State ~= "Attack" and d.State ~= "Stalk" then
			setState(d, "Attack")
		end
	end
end
function DinoService.SendHome(model: Model)
	local d = dinos[model]
	if d and not d.Dead then
		d.Hunter, d.Brain, d.Target = nil, nil, nil
		(d :: any).Task, (d :: any).Fort = nil, nil
		setState(d, "Retreat")
	end
end

function DinoService.Init()
	folder = Instance.new("Folder")
	folder.Name = "Dinos"
	folder.Parent = workspace

	RunService.Heartbeat:Connect(function()
		local t = os.clock()
		for _, d in dinos do
			if t >= d.NextThink then
				-- bosses and big apex dinos think twice as often: smoother chasing and turning in a fight
				local fast = d.Target ~= nil and (d.Def.Danger == "Apex" or d.Model:GetAttribute("Boss") ~= nil or (d.Def.Size <= 6.5 and not d.Owner))
				d.NextThink = t + (if fast then THINK * 0.5 else THINK)
				local ok, err = pcall(think, d)
				if not ok then
					warn("[DinoService] think error", d.Species, err)
					d.NextThink = t + 2
				end
			end
		end
	end)
	if not SURVIVAL then -- (a run decides itself what lives on its map)
		task.spawn(spawnLoop)
	end
	task.spawn(function()
		while true do
			task.wait(0.5)
			updateThreat()
			trackNightBoss()
		end
	end)

	-- Gunshots are heard (louder at night)
	local WeaponService = require(Services.WeaponService)
	WeaponService.Fired:Connect(function(_, _, origin)
		table.insert(heardShots, { Pos = origin, At = now() })
		if #heardShots > 30 then
			table.remove(heardShots, 1)
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		slots[player] = nil
	end)

	-- One night boss every nightfall (Config.NightBosses: one of the two from a biome, in that biome)
	DayNightService.PhaseChanged:Connect(function(phase, _, bloodMoon)
		if phase == "Night" and #Players:GetPlayers() > 0 then
			if not SURVIVAL then
				DinoService.SpawnNightBoss(nil, bloodMoon)
			end
		elseif phase == "Dawn" or phase == "Day" then -- (Day too: an admin can skip straight to it)
			for model, d in dinos do
				if d.Def.Danger == "Apex" or d.Model:GetAttribute("Boss") then
					setState(d, "Retreat")
				end
			end
		end
	end)

	-- Stolen eggs: the parent comes back enraged
	local ResourceService = require(Services.ResourceService)
	ResourceService.EggStolen:Connect(function(player, nest, species)
		local def = Dinos[species]
		if not def then
			return
		end
		local p = nest:GetPivot().Position
		local a = rng:NextNumber(0, math.pi * 2)
		DinoService.Spawn(species, p + Vector3.new(math.cos(a) * 50, 0, math.sin(a) * 50), { Enraged = true, TargetPlayer = player })
	end)

	-- Supply drop beacons attract nearby carnivores for a while
	local SupplyDropService = require(Services.SupplyDropService)
	SupplyDropService.DropLanded:Connect(function(position)
		for _, d in dinos do
			if (d.Def.Diet == "Carnivore") and (d.Root.Position - position).Magnitude < 260 and not d.Target then
				d.Goal = position
				setState(d, "Investigate")
			end
		end
	end)
end

return DinoService
