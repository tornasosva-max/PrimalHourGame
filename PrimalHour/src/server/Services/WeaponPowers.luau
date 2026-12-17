-- WeaponPowers (v143 Biome Arsenal): the special trick of every biome weapon (Config.Weapons Trick).
-- WeaponService does the usual checks (owned, equipped, fire rate, ammo, origin) and then asks in here:
--   Fire(...)     the whole shot for tricks that don't fire like a normal gun (bow, beam, flame, ...)
--   Swing(...)    extras on a melee swing (leaf waves, anchor spins, ice spikes, lava fissures)
--   PreHit(...)   a damage multiplier before a hit lands (purple jelly beans)
--   OnHit(...)    extras after a hit lands (chill, flavours, ricochets, eruptions, sugar rush)
--   AfterShot(...) extras after a normal hitscan shot (the Bamboo Popper's giant seed)
-- Everything that hurts is decided here on the server; the look is drawn by every client from ItemFx
-- events (client WeaponFx) and ProjectileFx (with extra options for homing / bouncing / piercing).
-- Not a service in Main's ORDER: WeaponService requires it and calls Bind(ctx) once.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Weapons = require(Shared.Config.Weapons)
local Net = require(Shared.Modules.Net)

local Services = ServerScriptService.Server.Services
local DamageService = require(Services.DamageService)

local Powers = {}

-- helpers handed over by WeaponService (Bind)
local ctx: any = nil
local SMALL_DINO = 6

-- per-player trick state
type State = {
	Shots: { [string]: number },
	Flavor: number?,
	Rainbow: boolean?,
	Bonk: boolean?,
	RushAt: number?,
	Haymaker: boolean?,
	BeamTarget: Model?,
	BeamStart: number?,
	BeamLast: number?,
	FlameTicks: number?,
	BurnAt: { [Model]: number },
	Walkers: number?,
}
local states: { [Player]: State } = {}
Players.PlayerRemoving:Connect(function(p)
	states[p] = nil
end)

local function stateOf(player: Player): State
	local s = states[player]
	if not s then
		s = { Shots = {}, BurnAt = setmetatable({}, { __mode = "k" }) :: any }
		states[player] = s
	end
	return s
end

local function fx(kind: string, position: Vector3, data: { [string]: any }?)
	Net.Get("ItemFx"):FireAllClients(kind, position, data or {})
end

local function now(): number
	return workspace:GetServerTimeNow()
end

local function sizeOf(target: Model): number
	return target:GetAttribute("Size") or 5
end

local function posOf(target: Model): Vector3
	return target:GetPivot().Position
end

local function rootOf(player: Player): BasePart?
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- One bit of extra damage (blasts, bees, ricochets ...). Returns (dealt, killed).
local function hit(player: Player, weaponId: string, target: Model, amount: number, kind: string, at: Vector3?): (number, boolean)
	if not DamageService.IsAlive(target) or amount <= 0 then
		return 0, false
	end
	local dealt, killed, weak = DamageService.Apply(target, amount * ctx.damageMult(player, weaponId, target), { Player = player, Weapon = weaponId, Kind = kind })
	if dealt > 0 then
		ctx.confirm(player, at or posOf(target), dealt, weak, killed)
	end
	if killed then
		Powers.OnKill(player, weaponId, target)
	end
	return dealt, killed
end

-- Everything in a radius. each(target) runs for every target still alive after the hit.
local function blast(player: Player, weaponId: string, position: Vector3, radius: number, damage: number, kind: string, each: ((Model) -> ())?, skip: Model?)
	for _, target in DamageService.TargetsInRadius(position, radius) do
		if target ~= skip then
			local _, killed = hit(player, weaponId, target, damage, kind)
			if each and not killed and DamageService.IsAlive(target) then
				each(target)
			end
		end
	end
end

-- The living target nearest to a point (optionally not in `except`), within range.
local function nearest(position: Vector3, range: number, except: { [Model]: boolean }?): Model?
	local best, bestD = nil, math.huge
	for _, target in DamageService.TargetsInRadius(position, range) do
		if not (except and except[target]) and not target:GetAttribute("Captured") then
			local d = (posOf(target) - position).Magnitude
			if d < bestD then
				best, bestD = target, d
			end
		end
	end
	return best
end

local function groundBelow(position: Vector3, depth: number?): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = {}
	for _, inst in CollectionService:GetTagged("Damageable") do
		table.insert(ignore, inst)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = false
	local r = workspace:Raycast(position + Vector3.new(0, 4, 0), Vector3.new(0, -((depth or 30) + 4), 0), params)
	return r and r.Position
end

-- A target near the aim ray (beam / homing aim assist): the one closest along the ray whose body is
-- within `slack` studs of it.
local function targetOnRay(origin: Vector3, dir: Vector3, range: number, slack: number): Model?
	local best, bestAlong = nil, math.huge
	for _, target in DamageService.TargetsInRadius(origin + dir * range * 0.5, range * 0.5 + 10) do
		local to = posOf(target) - origin
		local along = to:Dot(dir)
		if along > 0 and along <= range then
			local perp = (to - dir * along).Magnitude
			if perp <= sizeOf(target) * 0.5 + slack and along < bestAlong then
				best, bestAlong = target, along
			end
		end
	end
	return best
end

-- Projectiles ------------------------------------------------------------------------------------------
-- A server-simulated shot with optional piercing, homing and bouncing. Every client draws it from
-- ProjectileFx (extra options in the last argument) with the same rules.
type LaunchOpts = {
	Gravity: number?,
	MaxRange: number?,
	Pierce: number?, -- dinos it can fly through before it stops
	Target: Model?, -- homing target
	Turn: number?, -- homing turn rate (radians / s)
	Bounces: number?, -- ground bounces before it stops
	OnTarget: ((Model, string, Vector3, Vector3) -> ())?, -- (target, zone, position, velocity)
	OnGround: ((Vector3, Vector3, number) -> ())?, -- (position, normal, bouncesLeft) for every ground hit
	OnEnd: ((Vector3, Model?) -> ())?, -- where it finally stopped (and the dino if it stopped in one)
	Fx: { [string]: any }?,
}

local function launch(player: Player, weaponId: string, origin: Vector3, velocity: Vector3, o: LaunchOpts)
	local gravity = o.Gravity or 0
	local maxRange = o.MaxRange or 200
	local pierce = o.Pierce or 0
	local bounces = o.Bounces or 0
	local params = ctx.rayParams(player)
	local pos = origin
	local traveled = 0
	local speed = velocity.Magnitude
	local fxOpts = table.clone(o.Fx or {})
	fxOpts.Target = o.Target
	fxOpts.Turn = o.Turn
	fxOpts.Bounces = bounces
	fxOpts.Pierce = pierce
	fxOpts.MaxRange = maxRange
	Net.Get("ProjectileFx"):FireAllClients(weaponId, origin, velocity, gravity, math.min(12, maxRange / math.max(speed, 1) + bounces * 1.5 + 1), player, fxOpts)
	local conn
	conn = RunService.Heartbeat:Connect(function(dt)
		-- homing: turn toward the target
		local target = o.Target
		if target and o.Turn and DamageService.IsAlive(target) then
			local want = (posOf(target) - pos)
			if want.Magnitude > 0.5 then
				local cur = velocity.Unit
				local goal = want.Unit
				local angle = math.acos(math.clamp(cur:Dot(goal), -1, 1))
				local maxTurn = o.Turn * dt
				local dir = if angle <= maxTurn or angle < 1e-3 then goal else cur:Lerp(goal, maxTurn / angle).Unit
				velocity = dir * speed
			end
		end
		local nextVel = velocity - Vector3.new(0, gravity * dt, 0)
		local step = (velocity + nextVel) * 0.5 * dt
		local result = workspace:Raycast(pos, step, params)
		local flyer, flyerPos = nil, nil
		if not (result and DamageService.TargetFromPart(result.Instance)) then
			flyer, flyerPos = ctx.flyerAssist(pos, if result then result.Position else pos + step)
		end
		velocity = nextVel
		traveled += step.Magnitude
		local hitTarget, zone, hitPos = nil, "Body", nil
		if flyer then
			hitTarget, hitPos = flyer, flyerPos
		elseif result then
			local t, z = DamageService.TargetFromPart(result.Instance)
			hitTarget, zone, hitPos = t, z, result.Position
		end
		if hitTarget then
			if o.OnTarget then
				o.OnTarget(hitTarget, zone, hitPos :: Vector3, velocity)
			end
			if pierce > 0 then
				pierce -= 1
				params:AddToFilter(hitTarget)
				pos = hitPos :: Vector3
				return
			end
			conn:Disconnect()
			if o.OnEnd then
				o.OnEnd(hitPos :: Vector3, hitTarget)
			end
			return
		end
		if result then
			local p = result.Position
			if o.OnGround then
				o.OnGround(p, result.Normal, bounces)
			end
			if bounces > 0 then
				bounces -= 1
				-- skip: bounce off like a stone on water (keep going forward, lose some speed)
				local n = result.Normal
				local v = velocity - 2 * velocity:Dot(n) * n
				v = Vector3.new(v.X * 0.8, math.max(math.abs(v.Y) * 0.6, 22), v.Z * 0.8)
				velocity = v
				speed = v.Magnitude
				pos = p + n * 0.6
				return
			end
			conn:Disconnect()
			if o.OnEnd then
				o.OnEnd(p, nil)
			end
			return
		end
		if traveled > maxRange then
			conn:Disconnect()
			if o.OnEnd then
				o.OnEnd(pos + step, nil)
			end
			return
		end
		pos += step
	end)
end
Powers.Launch = launch

-- Fire: whole shots ---------------------------------------------------------------------------------
-- Returns true when the shot was fully handled here.
local FIRE: { [string]: (Player, string, any, any, Vector3, Vector3, number, number) -> boolean } = {}

-- JUNGLE: Thorn Bow. Hold to draw; the longer the pull, the harder (and faster) the arrow.
FIRE.Bow = function(player, weaponId, def, stats, origin, dir, seed, charge)
	local k = charge ^ 1.2
	local damage = stats.Damage + (stats.FullDamage - stats.Damage) * k
	local full = charge >= 0.95
	local speed = stats.Speed * (0.55 + 0.45 * charge)
	local arrows = if full and stats.TierV then { -4, 0, 4 } else { 0 }
	for _, yaw in arrows do
		local d = if yaw == 0 then dir else (CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles(0, math.rad(yaw), 0)).LookVector
		local s2 = table.clone(stats)
		s2.Damage = damage
		launch(player, weaponId, origin, d * speed, {
			Gravity = stats.Gravity * (1.3 - 0.5 * charge),
			MaxRange = stats.Range,
			Pierce = if full then stats.Pierce else 0,
			Fx = { Charge = charge },
			OnTarget = function(target, zone, at)
				ctx.onHitTarget(player, weaponId, s2, target, zone, at, origin)
			end,
		})
	end
	return true
end

-- JUNGLE: Beehive Launcher. The hive bursts into bees that chase the nearest dinos.
local function releaseBees(player: Player, weaponId: string, stats, at: Vector3)
	local count = stats.Bees + (if stats.TierV then 3 else 0)
	local targets = DamageService.TargetsInRadius(at, stats.BeeRange)
	table.sort(targets, function(a, b)
		return (posOf(a) - at).Magnitude < (posOf(b) - at).Magnitude
	end)
	local list, delays = {}, {}
	if #targets > 0 then
		for i = 1, count do
			local target = targets[(i - 1) % #targets + 1]
			local delay = 0.35 + (posOf(target) - at).Magnitude / 26 + i * 0.07
			table.insert(list, target)
			table.insert(delays, delay)
			task.delay(delay, function()
				local _, killed = hit(player, weaponId, target, stats.BeeDamage, "Bee")
				if not killed and DamageService.IsAlive(target) then
					DamageService.AddDot(target, "Poison", stats.PoisonDps, stats.PoisonTime, player)
				end
			end)
		end
	end
	fx("Bees", at, { Targets = list, Delays = delays, Count = count })
end

FIRE.Hive = function(player, weaponId, def, stats, origin, dir)
	launch(player, weaponId, origin, dir * stats.Speed, {
		Gravity = stats.Gravity,
		MaxRange = stats.Range,
		OnTarget = function(target, zone, at)
			ctx.onHitTarget(player, weaponId, stats, target, zone, at, origin)
		end,
		OnEnd = function(at)
			releaseBees(player, weaponId, stats, at)
		end,
	})
	return true
end

-- SHIPWRECK: Lullaby Conch. A cone of sleepy music.
-- v156: the song puts ONE dino to sleep (the one you aim at most directly), not the whole herd: it used
-- to sedate every dino in the cone, so one player cleared fights by capturing everything instead of
-- fighting. And a dino has to be worn down first: at full health the song works at half strength, on a
-- badly hurt dino at full strength or a bit more. Fight it, THEN sing it to sleep.
FIRE.Lullaby = function(player, weaponId, def, stats, origin, dir)
	local half = math.rad(stats.ConeAngle / 2)
	local best, bestScore = nil, math.huge
	for _, target in DamageService.TargetsInRadius(origin, stats.Range) do
		local to = posOf(target) - origin
		-- v152: up close the narrow cone missed a dino right in front of you (the muzzle sits off to the
		-- side), so anything near and roughly ahead always hears the song
		local near = to.Magnitude < 12 + sizeOf(target) * 0.6 and to.Magnitude > 0.1 and to.Unit:Dot(dir) > 0.35
		local angle = if to.Magnitude > 0.1 then math.acos(math.clamp(to.Unit:Dot(dir), -1, 1)) else math.pi
		if near or angle <= half then
			-- closest to the aim line wins, distance breaks ties
			local score = angle * 60 + to.Magnitude
			if score < bestScore then
				best, bestScore = target, score
			end
		end
	end
	if best then
		local _, killed = hit(player, weaponId, best, stats.Damage, "Sedate")
		if not killed then
			local hp = best:GetAttribute("Health") or 1
			local maxHp = math.max(best:GetAttribute("MaxHealth") or 1, 1)
			local worn = 0.5 + (1 - math.clamp(hp / maxHp, 0, 1)) * 0.75 -- 0.5 at full health, 1.25 near death
			DamageService.Sedate(best, stats.Sedation * worn * (1 + (player:GetAttribute("PerkSedationPower") or 0)), player, stats.TierV)
			DamageService.Slow(best, stats.Slow, 1.6)
		end
	end
	fx("Lullaby", origin, { Direction = dir, Range = stats.Range, Angle = stats.ConeAngle })
	return true
end

-- SHIPWRECK: Skipping Cannon. Blows up on every bounce.
FIRE.Skipper = function(player, weaponId, def, stats, origin, dir)
	local radius = stats.BlastRadius * (if stats.TierV then 1.3 else 1)
	local function boom(at: Vector3, skip: Model?, big: boolean)
		blast(player, weaponId, at, radius * (if big then 1.2 else 1), stats.BlastDamage * (if big then 1.3 else 1), "Explosion", function(t)
			if sizeOf(t) <= SMALL_DINO then
				DamageService.Knockback(t, at, 30)
			end
		end, skip)
		fx("SkipBoom", at, { Radius = radius, Big = big })
	end
	launch(player, weaponId, origin, dir * stats.Speed, {
		Gravity = stats.Gravity,
		MaxRange = stats.Range,
		Bounces = stats.Bounces + (if stats.TierV then 1 else 0),
		OnTarget = function(target, zone, at)
			ctx.onHitTarget(player, weaponId, stats, target, zone, at, origin)
			boom(at, target, true)
		end,
		OnGround = function(at, _, left)
			boom(at, nil, left <= 0)
		end,
	})
	return true
end

-- CANDY: Candy Bomb. Sticks, then pops into jelly bombs.
FIRE.Sticky = function(player, weaponId, def, stats, origin, dir)
	local function explode(at: Vector3)
		blast(player, weaponId, at, stats.BlastRadius, stats.BlastDamage, "Explosion", function(t)
			if sizeOf(t) <= SMALL_DINO then
				DamageService.Knockback(t, at, 35)
			end
		end)
		local n = stats.Bomblets + (if stats.TierV then 3 else 0)
		local spots = {}
		local rng = Random.new()
		for i = 1, n do
			local a = (i / n) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
			local r = rng:NextNumber(5, 10)
			local p = at + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			table.insert(spots, groundBelow(p + Vector3.new(0, 6, 0), 20) or p)
		end
		fx("CandyBoom", at, { Radius = stats.BlastRadius, Spots = spots })
		task.delay(0.6, function()
			for _, p in spots do
				blast(player, weaponId, p, 5, stats.BombletDamage, "Explosion")
			end
		end)
	end
	launch(player, weaponId, origin, dir * stats.Speed, {
		Gravity = stats.Gravity,
		MaxRange = stats.Range,
		OnTarget = function(target, zone, at)
			ctx.onHitTarget(player, weaponId, stats, target, zone, at, origin)
		end,
		OnEnd = function(at, target)
			-- stuck: ride along on the dino (or sit on the ground) until the fuse burns down
			local offset = if target then target:GetPivot():PointToObjectSpace(at) else nil
			fx("CandyStick", at, { Model = target, Offset = offset, Fuse = stats.FuseTime })
			task.delay(stats.FuseTime, function()
				local p = at
				if target and target.Parent and offset then
					p = target:GetPivot():PointToWorldSpace(offset)
				end
				explode(p)
			end)
		end,
	})
	return true
end

-- TOY BOX: Bottle Rocket. Locks onto the dino nearest your aim.
FIRE.Homing = function(player, weaponId, def, stats, origin, dir)
	local target = targetOnRay(origin, dir, stats.Range, 10)
	local function finale(at: Vector3, skip: Model?)
		blast(player, weaponId, at, stats.BlastRadius, stats.BlastDamage, "Explosion", nil, skip)
		local minis = {}
		if stats.TierV then
			local rng = Random.new()
			for _ = 1, 3 do
				local p = at + Vector3.new(rng:NextNumber(-8, 8), rng:NextNumber(2, 6), rng:NextNumber(-8, 8))
				table.insert(minis, p)
			end
			task.delay(0.45, function()
				for _, p in minis do
					blast(player, weaponId, p, 5, stats.BlastDamage * 0.4, "Explosion")
				end
			end)
		end
		fx("Confetti", at, { Radius = stats.BlastRadius, Minis = minis })
	end
	launch(player, weaponId, origin, dir * stats.Speed, {
		Gravity = stats.Gravity,
		MaxRange = stats.Range * 1.4,
		Target = target,
		Turn = stats.Turn,
		OnTarget = function(t, zone, at)
			ctx.onHitTarget(player, weaponId, stats, t, zone, at, origin)
		end,
		OnEnd = function(at, t)
			finale(at, t)
		end,
	})
	return true
end

-- TOY BOX: Wind-Up Walker. Lands, winds up, marches to the nearest dino and explodes.
local walkerIds = 0
FIRE.Walker = function(player, weaponId, def, stats, origin, dir)
	local st = stateOf(player)
	local count = if stats.TierV then 2 else 1
	for n = 1, count do
		local d = if count == 1 then dir else (CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles(0, math.rad(if n == 1 then 6 else -6), 0)).LookVector
		launch(player, weaponId, origin, d * stats.Speed, {
			Gravity = stats.Gravity,
			MaxRange = stats.Range,
			OnEnd = function(at)
				walkerIds += 1
				local id = walkerIds
				st.Walkers = (st.Walkers or 0) + 1
				local pos = groundBelow(at + Vector3.new(0, 2, 0), 12) or at
				local started = os.clock()
				local target = nearest(pos, 80)
				fx("Walker", pos, { Id = id, Target = target, Speed = stats.WalkSpeed, Time = stats.WalkTime })
				local function boom()
					st.Walkers = math.max(0, (st.Walkers or 1) - 1)
					blast(player, weaponId, pos, stats.BlastRadius, stats.BlastDamage, "Explosion", function(t)
						DamageService.Stun(t, stats.StunTime)
					end)
					fx("WalkerBoom", pos, { Id = id, Radius = stats.BlastRadius })
				end
				task.spawn(function()
					task.wait(0.5) -- winding up
					while os.clock() - started < stats.WalkTime do
						if not target or not DamageService.IsAlive(target) then
							target = nearest(pos, 80)
							if target then
								fx("WalkerTarget", pos, { Id = id, Target = target })
							end
						end
						if target then
							local to = posOf(target) - pos
							local flat = Vector3.new(to.X, 0, to.Z)
							if flat.Magnitude <= sizeOf(target) * 0.5 + 3 then
								break
							end
							pos += flat.Unit * math.min(stats.WalkSpeed * 0.1, flat.Magnitude)
							pos = groundBelow(pos + Vector3.new(0, 3, 0), 10) or pos
						end
						task.wait(0.1)
					end
					boom()
				end)
			end,
		})
	end
	return true
end

-- ICE AGE: Glacier Lance. A frozen rail through several dinos.
FIRE.Pierce = function(player, weaponId, def, stats, origin, dir, seed)
	local params = ctx.rayParams(player)
	local from = origin
	local left = stats.Range
	local hits = 0
	local final = origin + dir * stats.Range
	local chill = stats.Chill * (if stats.TierV then 2 else 1)
	while left > 0 and hits < stats.Pierce do
		local r = workspace:Raycast(from, dir * left, params)
		local target, zone = nil, "Body"
		local at = if r then r.Position else from + dir * left
		if r then
			target, zone = DamageService.TargetFromPart(r.Instance)
		end
		if not target then
			local flyer, fp = ctx.flyerAssist(from, at)
			if flyer and fp then
				target, at = flyer, fp
			end
		end
		if target then
			hits += 1
			local _, killed = ctx.onHitTarget(player, weaponId, stats, target, zone, at, origin)
			if not killed then
				DamageService.Chill(target, chill, player)
			end
			params:AddToFilter(target)
			left -= (at - from).Magnitude
			from = at
		else
			final = at
			break
		end
	end
	for _, other in Players:GetPlayers() do
		if other ~= player then
			Net.Get("ShotFx"):FireClient(other, player, weaponId, origin, { final })
		end
	end
	return true
end

-- ICE AGE: Blizzard Cannon. A snowball that leaves a blizzard.
FIRE.Blizzard = function(player, weaponId, def, stats, origin, dir)
	launch(player, weaponId, origin, dir * stats.Speed, {
		Gravity = stats.Gravity,
		MaxRange = stats.Range,
		OnTarget = function(target, zone, at)
			ctx.onHitTarget(player, weaponId, stats, target, zone, at, origin)
		end,
		OnEnd = function(at)
			local ground = groundBelow(at + Vector3.new(0, 2, 0), 14) or at
			blast(player, weaponId, at, stats.BlastRadius, stats.BlastDamage, "Explosion", function(t)
				DamageService.Chill(t, 25, player)
			end)
			local time = stats.StormTime * (if stats.TierV then 2 else 1)
			fx("Blizzard", ground, { Radius = stats.StormRadius, Time = time })
			local stop = os.clock() + time
			task.spawn(function()
				while os.clock() < stop do
					task.wait(0.5)
					for _, t in DamageService.TargetsInRadius(ground, stats.StormRadius) do
						local _, killed = hit(player, weaponId, t, stats.StormDps * 0.5, "Frost")
						if not killed then
							DamageService.Chill(t, stats.StormChill * 0.5, player)
							DamageService.Slow(t, 0.55, 0.7)
						end
					end
				end
			end)
		end,
	})
	return true
end

-- ICE AGE: Aurora Beam. A beam of northern lights that jumps between dinos and ramps up.
FIRE.Beam = function(player, weaponId, def, stats, origin, dir)
	local st = stateOf(player)
	local params = ctx.rayParams(player)
	local r = workspace:Raycast(origin, dir * stats.Range, params)
	local endPos = if r then r.Position else origin + dir * stats.Range
	local target = nil
	if r then
		target = DamageService.TargetFromPart(r.Instance)
	end
	if not target then
		local t2 = targetOnRay(origin, dir, if r then (r.Position - origin).Magnitude + 2 else stats.Range, 2.5)
		if t2 then
			target = t2
			endPos = posOf(t2)
		end
	end
	local points = { endPos }
	if target then
		local t = os.clock()
		if st.BeamTarget ~= target or t - (st.BeamLast or 0) > 0.35 then
			st.BeamTarget, st.BeamStart = target, t
		end
		st.BeamLast = t
		local ramp = 1 + (stats.RampMax - 1) * math.clamp((t - (st.BeamStart or t)) / stats.RampTime, 0, 1)
		local _, killed = hit(player, weaponId, target, stats.Damage * ramp, "Beam", endPos)
		if not killed then
			DamageService.Chill(target, stats.Chill, player)
		end
		-- jump to the next dinos
		local done = { [target] = true }
		local from = posOf(target)
		for _ = 1, stats.Chain + (if stats.TierV then 2 else 0) do
			local nextT = nearest(from, stats.ChainRange, done)
			if not nextT then
				break
			end
			done[nextT] = true
			local p = posOf(nextT)
			table.insert(points, p)
			local _, k2 = hit(player, weaponId, nextT, stats.Damage * stats.ChainDamage * ramp, "Beam", p)
			if not k2 then
				DamageService.Chill(nextT, stats.Chill, player)
			end
			from = p
		end
		fx("Aurora", origin, { Player = player, Points = points, Ramp = (ramp - 1) / math.max(stats.RampMax - 1, 0.01) })
	else
		st.BeamTarget = nil
		fx("Aurora", origin, { Player = player, Points = points, Ramp = 0 })
	end
	return true
end

-- MAGMA: Dragon's Breath. A river of fire in front of you.
FIRE.Flame = function(player, weaponId, def, stats, origin, dir)
	local st = stateOf(player)
	local half = math.rad(stats.ConeAngle / 2)
	local t = os.clock()
	for _, target in DamageService.TargetsInRadius(origin, stats.Range) do
		local to = posOf(target) - origin
		if to.Magnitude > 0.1 and math.acos(math.clamp(to.Unit:Dot(dir), -1, 1)) <= half + math.atan(sizeOf(target) * 0.5 / math.max(to.Magnitude, 1)) then
			local _, killed = hit(player, weaponId, target, stats.Damage, "Burn")
			-- the burn is topped up once a second (not stacked every tick)
			if not killed and t - (st.BurnAt[target] or 0) >= 1 then
				st.BurnAt[target] = t
				DamageService.AddDot(target, "Burn", stats.BurnDps, stats.BurnTime, player)
			end
		end
	end
	st.FlameTicks = (st.FlameTicks or 0) + 1
	if st.FlameTicks % 8 == 0 then
		local params = ctx.rayParams(player)
		local reach = stats.Range * 0.75
		local r = workspace:Raycast(origin, dir * reach, params)
		local spot = groundBelow(if r then r.Position else origin + dir * reach, 16)
		if spot then
			DamageService.Patch(spot, if stats.TierV then 8 else 4.5, stats.PatchTime, { Dps = stats.PatchDps, Player = player })
		end
	end
	return true -- (Cone mode: WeaponService tells the other players to draw / hear it)
end

-- MAGMA: Meteor Mortar. A burning marker rock calls down a meteor shower.
FIRE.Meteor = function(player, weaponId, def, stats, origin, dir)
	launch(player, weaponId, origin, dir * stats.Speed, {
		Gravity = stats.Gravity,
		MaxRange = stats.Range,
		OnTarget = function(target, zone, at)
			ctx.onHitTarget(player, weaponId, stats, target, zone, at, origin)
		end,
		OnEnd = function(at)
			local center = groundBelow(at + Vector3.new(0, 2, 0), 16) or at
			local count = stats.Meteors + (if stats.TierV then 4 else 0)
			fx("MeteorCall", center, { Radius = stats.ShowerRadius, Time = stats.ShowerTime + 0.6 })
			local rng = Random.new()
			for i = 1, count do
				local big = stats.TierV and i == count
				local delay = 0.35 + (i - 1) / count * stats.ShowerTime + (if big then 0.4 else 0)
				task.delay(delay, function()
					local a = rng:NextNumber(0, math.pi * 2)
					local r = if big then 0 else math.sqrt(rng:NextNumber()) * stats.ShowerRadius
					local spot = center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
					spot = groundBelow(spot + Vector3.new(0, 10, 0), 30) or spot
					local fall = 0.55
					fx("Meteor", spot, { Fall = fall, Big = big, Radius = stats.MeteorRadius * (if big then 1.8 else 1) })
					task.delay(fall, function()
						blast(player, weaponId, spot, stats.MeteorRadius * (if big then 1.8 else 1), stats.MeteorDamage * (if big then 2.5 else 1), "Explosion", function(t)
							DamageService.AddDot(t, "Burn", stats.BurnDps, stats.BurnTime, player)
						end)
					end)
				end)
			end
		end,
	})
	return true
end

-- Flavours (jelly beans) are rolled from the shot's seed, so every client paints the same colour.
-- 1 red burn, 2 green poison, 3 blue slow, 4 yellow zap, 5 purple power; rainbow = all five (Tier V).
function Powers.Flavor(seed: number, tierV: boolean): (number, boolean)
	local s = math.floor(math.abs(seed))
	return s % 5 + 1, tierV and s % 15 == 0
end

-- Returns true when WeaponPowers handled the whole shot.
function Powers.Fire(player: Player, weaponId: string, def, stats, origin: Vector3, dir: Vector3, seed: number, charge: number): boolean
	local st = stateOf(player)
	if def.Trick == "Flavors" then
		st.Flavor, st.Rainbow = Powers.Flavor(seed, stats.TierV == true)
		return false -- a normal hitscan shot; OnHit adds the flavour
	end
	local fn = FIRE[def.Trick or ""]
	if fn then
		return fn(player, weaponId, def, stats, origin, dir, seed, charge)
	end
	return false
end

-- Valid bow charge: no more than the time since the last shot allows.
function Powers.ClampCharge(def, stats, charge: number, sinceLast: number): number
	if def.Trick ~= "Bow" then
		return charge
	end
	return math.min(charge, sinceLast / math.max(stats.ChargeTime, 0.05))
end

-- After a normal hitscan shot (the Bamboo Popper's giant seed every 5th shot).
function Powers.AfterShot(player: Player, weaponId: string, def, stats, ends: { Vector3 })
	if def.Trick ~= "Pop" then
		return
	end
	local st = stateOf(player)
	st.Shots[weaponId] = (st.Shots[weaponId] or 0) + 1
	if st.Shots[weaponId] % stats.PopEvery ~= 0 or not ends[1] then
		return
	end
	local at = ends[1]
	blast(player, weaponId, at, stats.PopRadius, stats.PopDamage, "Explosion")
	fx("SeedPop", at, { Radius = stats.PopRadius, Thorns = stats.TierV == true })
	if stats.TierV then
		-- Overgrowth: a thorn patch that slows for 4 s
		local spot = groundBelow(at + Vector3.new(0, 2, 0), 10) or at
		local stop = os.clock() + 4
		task.spawn(function()
			while os.clock() < stop do
				for _, t in DamageService.TargetsInRadius(spot, 6) do
					DamageService.Slow(t, 0.55, 0.6)
				end
				task.wait(0.5)
			end
		end)
	end
end

-- Melee extras ----------------------------------------------------------------------------------------
-- Returns true when the trick replaced the normal hit box this swing.
function Powers.Swing(player: Player, weaponId: string, def, stats, combo: number, combos: number, root: BasePart): boolean
	local trick = def.Trick
	local st = stateOf(player)
	local finisher = combo == combos
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
	local origin = root.Position
	st.Bonk, st.Haymaker, st.RushAt = nil, nil, nil
	if trick == "LeafWave" and finisher then
		-- a spinning leaf blade flies forward through every dino in a line
		fx("LeafWave", origin, { Direction = look, Range = stats.WaveRange })
		for _, target in DamageService.TargetsInRadius(origin + look * stats.WaveRange * 0.5, stats.WaveRange * 0.5 + 4) do
			local to = posOf(target) - origin
			local along = to:Dot(look)
			local side = (to - look * along).Magnitude
			if along > 0 and along <= stats.WaveRange and side <= stats.WaveWidth * 0.5 + sizeOf(target) * 0.4 then
				task.delay(along / 70, function()
					local _, killed = hit(player, weaponId, target, stats.WaveDamage, "Melee")
					if stats.TierV and not killed then
						DamageService.AddDot(target, "Bleed", 6, 3, player)
					end
				end)
			end
		end
	elseif trick == "Anchor" and finisher then
		-- the anchor swings all the way round
		fx("AnchorSpin", origin, { Radius = stats.SpinRadius })
		for _, target in DamageService.TargetsInRadius(origin, stats.SpinRadius) do
			if stats.TierV then
				DamageService.Knockback(target, origin + (origin - posOf(target)) * 2, 20) -- pull in first
			end
			local _, killed = hit(player, weaponId, target, stats.Damage * 1.35, "Melee")
			if not killed then
				task.delay(if stats.TierV then 0.25 else 0, function()
					if DamageService.IsAlive(target) then
						DamageService.Knockback(target, origin, stats.Knockback * 1.3)
						if sizeOf(target) <= SMALL_DINO then
							DamageService.Stagger(target, stats.Stagger)
						end
					end
				end)
			end
		end
		return true
	elseif trick == "Lolly" then
		st.Bonk = finisher
	elseif trick == "Spring" then
		fx("SpringGlove", origin + Vector3.new(0, 1, 0), { Direction = look, Range = stats.Range, Player = player })
		st.Haymaker = finisher and stats.TierV == true
	elseif trick == "Frost" and finisher then
		-- slam: a ring of ice spikes bursts up around you and freezes everything in it
		fx("IceSpikes", origin, { Radius = stats.SpikeRadius })
		for _, target in DamageService.TargetsInRadius(origin, stats.SpikeRadius) do
			local wasFrozen = (target:GetAttribute("FrozenUntil") or 0) > now()
			local _, killed = hit(player, weaponId, target, stats.Damage * 1.2, "Melee")
			if not killed then
				if wasFrozen and stats.TierV then
					Powers.Shatter(player, weaponId, stats, target)
				else
					DamageService.Chill(target, 100, player)
				end
			end
		end
		return true
	elseif trick == "Fissure" then
		-- the ground splits: eruptions race forward from your feet
		local length = stats.FissureLength * (if finisher then 1.6 else 1)
		local dmg = stats.FissureDamage * (if finisher then 1.5 else 1)
		local radius = stats.FissureRadius * (if finisher then 1.25 else 1)
		local stepLen = 4.5
		local n = math.floor(length / stepLen)
		local spots = {}
		for i = 1, n do
			local p = origin + look * (i * stepLen + 2)
			table.insert(spots, groundBelow(p + Vector3.new(0, 4, 0), 14) or (p - Vector3.new(0, 2.5, 0)))
		end
		fx("Fissure", origin, { Spots = spots, Big = finisher, Radius = radius })
		local struck = {}
		for i, p in spots do
			task.delay(i * 0.06, function()
				for _, target in DamageService.TargetsInRadius(p, radius) do
					if not struck[target] then
						struck[target] = true
						local _, killed = hit(player, weaponId, target, dmg, "Explosion")
						if not killed then
							DamageService.AddDot(target, "Burn", stats.BurnDps, 2, player)
						end
					end
				end
				if stats.TierV and i % 2 == 0 then
					DamageService.Patch(p, 3.5, 3, { Dps = 14, Player = player })
				end
			end)
		end
	end
	return false
end

-- Frostbite Tier V: smashing a frozen dino bursts the ice into the dinos around it.
function Powers.Shatter(player: Player, weaponId: string, stats, target: Model)
	local at = posOf(target)
	target:SetAttribute("FrozenUntil", 0)
	fx("Shatter", at, { Radius = 9 })
	blast(player, weaponId, at, 9, 120, "Shatter", function(t)
		DamageService.Chill(t, 40, player)
	end)
end

-- Hits ------------------------------------------------------------------------------------------------------
function Powers.PreHit(player: Player, weaponId: string, def, stats, target: Model): number
	if def.Trick == "Flavors" then
		local st = stateOf(player)
		if st.Rainbow or st.Flavor == 5 then
			return 1.6
		end
	end
	return 1
end

function Powers.OnHit(player: Player, weaponId: string, def, stats, target: Model, zone: string, position: Vector3, origin: Vector3, dealt: number, killed: boolean)
	local trick = def.Trick
	if not trick then
		return
	end
	local st = stateOf(player)
	if killed then
		Powers.OnKill(player, weaponId, target)
		if trick ~= "Ricochet" then
			return
		end
	end
	if trick == "Flavors" then
		local f, rainbow = st.Flavor or 1, st.Rainbow
		if rainbow or f == 1 then
			DamageService.AddDot(target, "Burn", 6, 2, player)
		end
		if rainbow or f == 2 then
			DamageService.AddDot(target, "Poison", 4, 3, player)
		end
		if rainbow or f == 3 then
			DamageService.Slow(target, 0.65, 1.5)
		end
		if rainbow or f == 4 then
			local other = nearest(posOf(target), 20, { [target] = true })
			if other then
				fx("Zap", position, { To = { posOf(other) }, Candy = true })
				hit(player, weaponId, other, stats.Damage, "Zap")
			end
		end
	elseif trick == "Ricochet" then
		-- the gumball bounces on to the next dinos
		local done = { [target] = true }
		local from = position
		local points = { position }
		local dmg = stats.Damage
		local fromModel = target
		for i = 1, stats.Ricochet do
			local nextT = nearest(posOf(fromModel), stats.RicochetRange, done)
			if not nextT then
				break
			end
			done[nextT] = true
			dmg *= if stats.TierV then 1 else stats.Falloff
			local p = posOf(nextT) + Vector3.new(0, sizeOf(nextT) * 0.25, 0)
			table.insert(points, p)
			local amount = dmg
			task.delay(i * 0.09, function()
				hit(player, weaponId, nextT, amount, "Ricochet", p)
			end)
			from = p
			fromModel = nextT
		end
		if #points > 1 then
			fx("Gumball", points[1], { Points = points, Seed = math.random(1, 1000) })
		end
	elseif trick == "Lolly" then
		if not st.RushAt then
			st.RushAt = os.clock()
			Net.Get("ItemFx"):FireClient(player, "SugarRush", position, { Multiplier = stats.RushSpeed, Duration = stats.RushTime })
		end
		if st.Bonk then
			DamageService.Stun(target, stats.StunTime)
			target:SetAttribute("DizzyUntil", now() + stats.StunTime)
			fx("Bonk", posOf(target) + Vector3.new(0, sizeOf(target) * 0.6, 0), { Size = sizeOf(target) })
			if stats.TierV then
				local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				if hum and hum.Health > 0 then
					hum.Health = math.min(hum.MaxHealth, hum.Health + 15)
				end
			end
		end
	elseif trick == "Spring" then
		if st.Haymaker then
			DamageService.Stun(target, 1)
		end
	elseif trick == "Frost" then
		if stats.TierV and (target:GetAttribute("FrozenUntil") or 0) > now() then
			Powers.Shatter(player, weaponId, stats, target)
		else
			DamageService.Chill(target, stats.Chill, player)
		end
	elseif trick == "Blunder" then
		if stats.TierV and (position - origin).Magnitude < 10 then
			DamageService.AddDot(target, "Burn", 8, 3, player)
		end
	end
end

-- Molten Core: a dino it finishes erupts and blasts its neighbours (and they can erupt too).
function Powers.OnKill(player: Player, weaponId: string, target: Model)
	local def = Weapons.List[weaponId]
	if not def or def.Trick ~= "Molten" or target:GetAttribute("Erupted") then
		return
	end
	target:SetAttribute("Erupted", true)
	local stats = ctx.statsOf(player, weaponId)
	local at = posOf(target)
	task.delay(0.15, function()
		fx("Erupt", at, { Radius = stats.EruptRadius })
		blast(player, weaponId, at, stats.EruptRadius, stats.EruptDamage, "Explosion", function(t)
			DamageService.AddDot(t, "Burn", stats.BurnDps, stats.BurnTime, player)
		end, target)
		if stats.TierV then
			local g = groundBelow(at + Vector3.new(0, 2, 0), 12)
			if g then
				DamageService.Patch(g, 5, 3, { Dps = 16, Player = player })
			end
		end
	end)
end

function Powers.Bind(context)
	ctx = context
end

return Powers
