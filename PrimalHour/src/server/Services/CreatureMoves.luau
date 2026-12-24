-- CreatureMoves (v132): every wild creature has its own signature moves, so a fight is more than "it
-- runs at you and bites". Triceratops trample, ankylosaurs spin their clubs and bat boulders, raptor
-- packs howl and pounce, compys latch onto your back, pteranodons snatch you into the sky, crocs death-roll...
--
-- Every move is TELEGRAPHED (like boss powers, but smaller): the creature shouts the move's name (CreatureFx
-- shows it over its head, in its own voice), crouches / rears up, and a warning circle or lane appears on
-- the ground before it lands. Dodge a charge and the creature crashes: it stands DIZZY for a moment and
-- takes extra damage (DamageService) - the reward for reading the move.
--
-- v137: leaps, dives, throws, charges and shots LOCK ON: their warning follows you while the creature winds
-- up, then stops dead (a flash and a ping) a moment before the hit, so you still get a beat to dodge
-- (Lib.Track). And every creature has its OWN moveset now - no two species share a move, and the themed
-- variants in the fantasy biomes (Gummy / Toy / Woolly / Shipwreck Bay) each have a signature move of their
-- own (SETS["Theme_Species"]): burrowing ambushes, sweeping beams, boomerangs, homing stampedes, chasing
-- clouds, mines, icy tethers, rolling powder kegs...
--
-- DinoService.think calls CreatureMoves.Think(api, d, target, dist): true when a move started this tick
-- (the dino then skips its plain chase / bite). Themed biomes recolour (and some rename) the moves; Woolly
-- (Ice Age) creatures' hits also chill you (slow). Bosses / Apex use BossPowers instead; pets, summoned
-- minions and cave dinos (which have their own abilities) don't use these.
-- Client side: Controllers/CreatureFx ("CreatureMove", "CreatureImpact", "CreatureBlast", "CreatureSlash",
-- "CreatureSplat", v137 "CreatureShot" / "CreatureBeam" / "CreatureDig" / "CreatureOrbit" / "CreatureCloud")
-- and BossFx for the ground warnings (Quiet telegraphs, v137 tracked ones).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Modules.Net)
local BossPowers = require(script.Parent.BossPowers)
local Lib = BossPowers.Lib

local CreatureMoves = {}

local C = Color3.fromRGB
local THEME_COLOR = { Candy = C(255, 90, 170), Toy = C(70, 140, 255), Ice = C(150, 225, 255), Pirate = C(60, 170, 255) }
local YELLOW = C(255, 210, 60)
local ORANGE = C(255, 150, 40)
local RED = C(255, 60, 40)
local VENOM = C(150, 230, 60)
local SHADOW = C(150, 40, 200)
local GLOW = C(80, 255, 220)
local WATER = C(60, 170, 255)
local GHOST = C(170, 255, 140)
local FIRE = C(255, 110, 20)
local SAND = C(220, 190, 130)
local PINK = C(255, 110, 170)
local GRAPE = C(200, 120, 255)
local TOYRED = C(255, 70, 60)
local TOYYELLOW = C(255, 210, 50)
local TOYBLUE = C(70, 140, 255)
local ICE = C(150, 225, 255)
local SNOW = C(235, 245, 255)
local ASH = C(120, 110, 110)
local LAVA = C(255, 120, 30)
local FERN = C(110, 200, 80)
local CHOCOLATE = C(120, 70, 40)

local rng = Random.new()

local function now(): number
	return workspace:GetServerTimeNow()
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function fx(kind: string, pos: Vector3, data)
	Net.Get("ItemFx"):FireAllClients(kind, pos, data)
end

local function telegraph(kind: string, data)
	data.Kind = kind
	data.Quiet = true
	fx("BossTelegraph", data.Position or Vector3.zero, data)
end

-- v136: one creature sound (a Config.Audio.Fx key) at the creature, now or after `delay` seconds
local function sound(api, d, key: string, delay: number?)
	local function go()
		if api.Alive(d) then
			fx("CreatureSound", d.Root.Position, { Model = d.Model, Sound = key })
		end
	end
	if delay and delay > 0 then
		task.delay(delay, go)
	else
		go()
	end
end

local function size(d): number
	return d.Model:GetAttribute("Size") or d.Def.Size or 6
end

local function hip(d): number
	return d.Model:GetAttribute("HipHeight") or 3
end

local function theme(d): string?
	return d.Model:GetAttribute("Theme")
end

local function attack(d, style: string)
	d.Model:SetAttribute("AttackStyle", style)
	d.Model:SetAttribute("AttackAt", now())
end

local function dirTo(api, d, target: Player): Vector3?
	local r = api.Root(target)
	local v = r and flat(r.Position - d.Root.Position)
	return if v and v.Magnitude > 0.5 then v.Unit else nil
end

-- the creature hurts a player (Woolly creatures' hits also chill)
local function hit(api, d, p: Player, amount: number)
	api.Hit(d, p, amount)
	if theme(d) == "Ice" then
		Lib.Slow(api, p, 1.5, 0.6, THEME_COLOR.Ice)
	end
end

local function knockAway(api, p: Player, from: Vector3, speed: number, up: number, fallback: Vector3?)
	local r = api.Root(p)
	if not r then
		return
	end
	local away = flat(r.Position - from)
	local dir = if away.Magnitude > 0.1 then away.Unit else (fallback or Vector3.xAxis)
	api.Knock(p, dir * speed + Vector3.new(0, up, 0))
end

-- whoever stands within `radius` of `pos` gets hit (and knocked away from it)
local function strike(api, d, pos: Vector3, radius: number, damage: number, knock: number?, up: number?, onHit: ((Player) -> ())?)
	for _, p in Lib.PlayersNear(api, d, pos, radius) do
		hit(api, d, p, damage)
		if (knock or 0) > 0 or (up or 0) > 0 then
			knockAway(api, p, pos, knock or 0, up or 0)
		end
		if onHit then
			onHit(p)
		end
	end
end

-- stand still (facing `dir`) for a moment: wind-ups, roars, spins
local function hold(d, dir: Vector3?, seconds: number)
	d.Scripted = true
	d.Align.Position = d.Root.Position
	d.Align.MaxVelocity = 0.01
	if dir and flat(dir).Magnitude > 0.1 then
		d.Orient.CFrame = CFrame.lookAt(Vector3.zero, flat(dir).Unit)
	end
	local token = {}
	d.HoldToken = token
	task.delay(seconds, function()
		if d.HoldToken == token then
			d.Scripted = false
		end
	end)
end

local function release(d, token)
	if d.HoldToken == token then
		d.HoldToken = nil
		d.Scripted = false
	end
end

-- crashed into nothing: stars over its head, can't move, takes extra damage (DamageService DizzyUntil)
local function dizzy(api, d, seconds: number)
	if not api.Alive(d) then
		return
	end
	local t = now() + seconds
	d.Model:SetAttribute("StunnedUntil", math.max(d.Model:GetAttribute("StunnedUntil") or 0, t))
	d.Model:SetAttribute("DizzyUntil", t)
	fx("CreatureMove", d.Root.Position, { Model = d.Model, Name = "DIZZY!", Color = YELLOW, Dizzy = seconds })
end

-- everyone in a cone in front (along `dir`, or where it's looking)
local function cone(api, d, range: number, angle: number, dir: Vector3?, fn: (Player, Vector3) -> ())
	local look = flat(dir or d.Root.CFrame.LookVector)
	if look.Magnitude < 0.1 then
		return
	end
	look = look.Unit
	local cosA = math.cos(math.rad(angle / 2))
	for _, p in Lib.PlayersNear(api, d, d.Root.Position, range) do
		local pr = api.Root(p)
		local v = pr and flat(pr.Position - d.Root.Position)
		if v and (v.Magnitude < 2.5 or v.Unit:Dot(look) >= cosA) then
			fn(p, if v.Magnitude > 0.1 then v.Unit else look)
		end
	end
end

-- distance from a point to a lane (segment from `from` along `dir`, `length` long), flat
local function laneDist(pos: Vector3, from: Vector3, dir: Vector3, length: number): number
	local v = flat(pos - from)
	local along = math.clamp(v:Dot(dir), 0, length)
	return (v - dir * along).Magnitude
end

-- how far the lane runs before a cliff / steep step or the outpost (never charge off a ledge or into base)
local function clearLength(api, from: Vector3, dir: Vector3, length: number): number
	local lastY = api.GroundY(from.X, from.Z)
	for dist = 4, length, 4 do
		local p = from + dir * dist
		local y = api.GroundY(p.X, p.Z)
		if math.abs(y - lastY) > 5 or (api.Safe and api.Safe(p)) then
			return dist - 4
		end
		lastY = y
	end
	return length
end

local function hurtBelow(d, frac: number): boolean
	local hp, max = d.Model:GetAttribute("Health") or 1, d.Model:GetAttribute("MaxHealth") or 1
	return hp / math.max(max, 1) < frac
end

local function hurtRecently(d, seconds: number): boolean
	return (d.Model:GetAttribute("HurtAt") or 0) > now() - seconds
end

local function heal(d, amount: number)
	local hp, max = d.Model:GetAttribute("Health") or 0, d.Model:GetAttribute("MaxHealth") or 0
	if hp > 0 then
		d.Model:SetAttribute("Health", math.min(max, hp + amount))
	end
end

-- first player standing in a lane (from `from` along `dir`), and how far along it they are
local function firstInLane(api, d, from: Vector3, dir: Vector3, length: number, width: number): (Player?, number)
	local best, bestAlong = nil, length
	for _, p in Lib.PlayersNear(api, d, from, length + 2) do
		local pr = api.Root(p)
		if pr and laneDist(pr.Position, from, dir, length) < width then
			local along = flat(pr.Position - from):Dot(dir)
			if along < bestAlong then
				best, bestAlong = p, math.max(along, 1)
			end
		end
	end
	return best, bestAlong
end

-- v137: a soft creature warning that follows the target, then locks (Lib.Track)
local function follow(api, target: Player, o: any): any
	o.Quiet = true
	return Lib.Track(api, target, o)
end

-- turn a flat direction round the up axis (degrees; same maths as CreatureFx)
local function rotY(v: Vector3, deg: number): Vector3
	return CFrame.Angles(0, math.rad(deg), 0) * v
end

-- turn `cur` towards `want` by at most `maxA` radians (flat)
local function turnToward(cur: Vector3, want: Vector3, maxA: number): Vector3
	local a = math.atan2(cur.X, cur.Z)
	local b = math.atan2(want.X, want.Z)
	local diff = (b - a + math.pi) % (math.pi * 2) - math.pi
	local na = a + math.clamp(diff, -maxA, maxA)
	return Vector3.new(math.sin(na), 0, math.cos(na))
end

local function fanDirs(dir: Vector3, n: number, spread: number): { Vector3 }
	local out = {}
	for i = 1, n do
		local a = if n == 1 then 0 else math.rad(-spread + (i - 1) * (spread * 2 / (n - 1)))
		table.insert(out, (CFrame.Angles(0, a, 0) * dir).Unit)
	end
	return out
end

-- spots for lobbed things: right on the target plus `extra` round it (they follow the target: lob())
local function spotsAround(api, target: Player, extra: number, spread: number): { Vector3 }
	local r = api.Root(target)
	if not r then
		return {}
	end
	local spots = { Lib.Ground(api, r.Position) }
	for _ = 1, extra do
		local a = rng:NextNumber(0, math.pi * 2)
		table.insert(spots, Lib.Ground(api, r.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(spread * 0.5, spread)))
	end
	return spots
end

-- Charges ------------------------------------------------------------------------------------------------

type RushOpts = {
	Windup: number, Speed: number, Width: number, Damage: number, Knock: number, Up: number,
	Over: number?, Min: number?, Max: number, Dizzy: number?, Color: Color3, Style: string?, Stop: boolean?,
	Trail: ((Vector3) -> ())?, OnHit: ((Player) -> ())?,
	NoTrack: boolean?, -- v137: a fixed lane (the old way)
	Done: ((boolean) -> ())?, -- v137: after the run (true = it hit someone): for chained charges
}

-- A telegraphed run along a lane at the target. v137: the lane follows you while it winds up and locks
-- just before it goes - sidestep THEN. Rams everyone in the way; one that hits nobody crashes, dizzy.
local function rush(api, d, target: Player, o: RushOpts): boolean
	local r = api.Root(target)
	if not r then
		return false
	end
	local from = d.Root.Position
	local v = flat(r.Position - from)
	if v.Magnitude < 3 then
		return false
	end
	local dir = v.Unit
	local over, minL = o.Over or 12, o.Min or 16
	local length = clearLength(api, from, dir, math.clamp(v.Magnitude + over, minL, o.Max))
	if length < 10 then
		return false
	end
	local tr = if o.NoTrack then nil else follow(api, target, {
		Kind = "Line", From = from, Width = o.Width, Duration = o.Windup, Lock = math.min(0.42, o.Windup * 0.55),
		Color = o.Color, Over = over, MinLength = minL, MaxLength = o.Max, Speed = 32,
	})
	if not tr then
		telegraph("Line", { Position = Lib.Ground(api, from), Direction = dir, Length = length, Width = o.Width, Duration = o.Windup, Color = o.Color })
	end
	Lib.Pose(d, "Windup", o.Windup)
	d.HoldToken = nil
	d.Scripted = true
	d.Orient.CFrame = CFrame.lookAt(Vector3.zero, dir)
	d.Align.Position = d.Root.Position
	d.Align.MaxVelocity = 0.01
	if tr then
		-- (turns with the lane while it follows you)
		task.spawn(function()
			while not tr.Locked and api.Alive(d) and d.Scripted do
				d.Orient.CFrame = CFrame.lookAt(Vector3.zero, tr.Dir)
				task.wait(0.05)
			end
		end)
	end
	task.delay(o.Windup, function()
		if not api.Alive(d) then
			d.Scripted = false
			return
		end
		if tr then
			dir = tr.Dir
			length = clearLength(api, from, dir, tr.Length)
			d.Orient.CFrame = CFrame.lookAt(Vector3.zero, dir)
		end
		attack(d, o.Style or "Headbutt")
		sound(api, d, "DashWhoosh")
		local duration = math.max(length, 4) / o.Speed
		Lib.Pose(d, "Charge", duration + 0.15)
		local hits = {}
		local any = false
		local start = os.clock()
		local lastTrail = 0
		local h = hip(d)
		local reach = o.Width * 0.6 + size(d) * 0.15
		while os.clock() - start < duration and api.Alive(d) do
			local p = from + dir * length * ((os.clock() - start) / duration)
			d.Align.Position = Vector3.new(p.X, api.GroundY(p.X, p.Z) + h, p.Z)
			d.Align.MaxVelocity = o.Speed * 1.3
			for _, pl in Lib.PlayersNear(api, d, d.Root.Position, reach) do
				if not hits[pl] then
					hits[pl] = true
					any = true
					hit(api, d, pl, o.Damage)
					if o.Knock > 0 or o.Up > 0 then
						api.Knock(pl, dir * o.Knock + Vector3.new(0, o.Up, 0))
					end
					if o.OnHit then
						o.OnHit(pl)
					end
				end
			end
			if any and o.Stop then
				break
			end
			if o.Trail and os.clock() - lastTrail > 0.3 then
				lastTrail = os.clock()
				o.Trail(Lib.Ground(api, d.Root.Position))
			end
			task.wait(0.05)
		end
		d.Align.Position = d.Root.Position
		d.LastAttack = os.clock()
		if not d.HoldToken then
			d.Scripted = false
		end
		if not any and o.Dizzy and api.Alive(d) then
			api.Shake(d.Root.Position, 0.35, 60)
			dizzy(api, d, o.Dizzy)
		end
		if o.Done and api.Alive(d) then
			o.Done(any)
		end
	end)
	return true
end

type HopOpts = {
	Radius: number, Windup: number, Air: number, Height: number, Damage: number, Color: Color3,
	Knock: number?, Up: number?, Style: string?, OnHit: ((Player) -> ())?, After: (() -> ())?,
	Sound: string?, -- v136: Audio.Fx key played on landing
	Track: Player?, -- v137: the landing spot follows this player, then locks `Lock` s before it lands
	Lock: number?, Offset: Vector3?, Speed: number?,
}

-- Crouch, then leap onto a spot (warning circle first); whoever is under it when it lands gets hit.
local function hop(api, d, at: Vector3, o: HopOpts)
	local tr = o.Track and follow(api, o.Track, { Radius = o.Radius, Duration = o.Windup + o.Air, Lock = o.Lock or 0.45, Color = o.Color, Speed = o.Speed or 34, Offset = o.Offset })
	if tr then
		at = tr.Pos
	else
		telegraph("Circle", { Position = at, Radius = o.Radius, Duration = o.Windup + o.Air, Color = o.Color })
	end
	hold(d, at - d.Root.Position, o.Windup + o.Air + 2)
	local token = d.HoldToken
	Lib.Pose(d, "Windup", o.Windup)
	if tr then
		task.spawn(function()
			local t0 = os.clock()
			while os.clock() - t0 < o.Windup and api.Alive(d) and d.HoldToken == token do
				local f = flat(tr.Pos - d.Root.Position)
				if f.Magnitude > 0.5 then
					d.Orient.CFrame = CFrame.lookAt(Vector3.zero, f.Unit)
				end
				task.wait(0.05)
			end
		end)
	end
	task.delay(o.Windup, function()
		if not api.Alive(d) or d.HoldToken ~= token then
			return
		end
		Lib.Pose(d, "Pounce", o.Air + 0.3)
		sound(api, d, "LeapWhoosh")
		local from = d.Root.Position
		local h = hip(d)
		local t0 = os.clock()
		while os.clock() - t0 < o.Air and api.Alive(d) do
			if tr then
				at = tr.Pos
			end
			local k = (os.clock() - t0) / o.Air
			d.Align.Position = from:Lerp(at + Vector3.new(0, h, 0), k) + Vector3.new(0, o.Height * 4 * k * (1 - k), 0)
			d.Align.MaxVelocity = 300
			RunService.Heartbeat:Wait()
		end
		if api.Alive(d) then
			if tr then
				at = tr.Pos
			end
			d.Align.Position = at + Vector3.new(0, h, 0)
			attack(d, o.Style or "Bite")
			fx("CreatureImpact", at, { Radius = o.Radius, Color = o.Color, Sound = o.Sound })
			for _, p in Lib.PlayersNear(api, d, at, o.Radius) do
				hit(api, d, p, o.Damage)
				if (o.Knock or 0) > 0 or (o.Up or 0) > 0 then
					knockAway(api, p, at, o.Knock or 0, o.Up or 0, flat(d.Root.CFrame.LookVector))
				end
				if o.OnHit then
					o.OnHit(p)
				end
			end
			d.LastAttack = os.clock()
			if o.After then
				o.After()
			end
		end
		task.wait(0.2)
		-- (a move that took over from here - a latch, the next bounce - owns the dino now)
		release(d, token)
	end)
end

type DiveOpts = {
	Radius: number, Windup: number, Time: number, Damage: number, Color: Color3, Lock: number?,
	Knock: number?, Up: number?, OnHit: ((Player) -> ())?, Rise: number?, Sound: string?,
}

-- v137: a flyer marks you, then dives - the mark follows you and locks just before it hits. `after`
-- (optional) runs once it has pulled back up (a second dive).
local function dive(api, d, target: Player, o: DiveOpts, after: (() -> ())?): boolean
	local tr = follow(api, target, { Radius = o.Radius, Duration = o.Windup + o.Time, Lock = o.Lock or 0.45, Color = o.Color, Speed = 36 })
	if not tr then
		return false
	end
	hold(d, tr.Pos - d.Root.Position, o.Windup + o.Time + 1.2)
	local token = d.HoldToken
	task.delay(o.Windup, function()
		if not api.Alive(d) or d.HoldToken ~= token then
			return
		end
		Lib.Pose(d, "Dive", o.Time + 0.1)
		sound(api, d, "WindRush")
		local from = d.Root.Position
		local t0 = os.clock()
		while os.clock() - t0 < o.Time and api.Alive(d) do
			local k = ((os.clock() - t0) / o.Time) ^ 1.6
			d.Align.Position = from:Lerp(tr.Pos + Vector3.new(0, 2.5, 0), k)
			d.Align.MaxVelocity = 280
			local f = flat(tr.Pos - d.Root.Position)
			if f.Magnitude > 1 then
				d.Orient.CFrame = CFrame.lookAt(Vector3.zero, f.Unit)
			end
			RunService.Heartbeat:Wait()
		end
		if not api.Alive(d) then
			return
		end
		local at = tr.Pos
		attack(d, "Bite")
		fx("CreatureImpact", at, { Radius = o.Radius, Color = o.Color, Sound = o.Sound })
		api.Shake(at, 0.35, 60)
		strike(api, d, at, o.Radius, o.Damage, o.Knock or 35, o.Up or 45, o.OnHit)
		d.LastAttack = os.clock()
		local up = flat(at - from)
		d.Align.Position = at + Vector3.new(0, o.Rise or 28, 0) + (if up.Magnitude > 0.1 then up.Unit * 25 else Vector3.zero)
		d.Align.MaxVelocity = 60
		task.wait(0.5)
		if after and api.Alive(d) and d.HoldToken == token then
			after()
			return
		end
		release(d, token)
	end)
	return true
end

type LobOpts = {
	Extra: number?, Spread: number?, Spots: { Vector3 }?, Radius: number, Delay: number?, Fly: number?,
	Damage: number, Color: Color3, Projectile: string?, Blast: string?, BlastStyle: string?, High: number?,
	OnBlast: ((Vector3) -> ())?, OnHit: ((Player, Vector3) -> ())?,
}

-- v137: lobbed things. The circles follow you while it winds up, lock as it throws, and land a beat later.
local function lob(api, d, target: Player, o: LobOpts): boolean
	local spots = o.Spots or spotsAround(api, target, o.Extra or 0, o.Spread or 12)
	if #spots == 0 then
		return false
	end
	local delay = o.Delay or 1.5
	local fly = o.Fly or 0.55
	hold(d, dirTo(api, d, target), delay - fly + 0.35)
	Lib.Pose(d, "Windup", delay - fly)
	Lib.Quiet(Lib.Circles, api, d, {
		Spots = spots, Track = target, Radius = o.Radius, Delay = delay, Fly = fly, Damage = o.Damage, Color = o.Color,
		Projectile = o.Projectile, Blast = o.Blast, BlastStyle = o.BlastStyle,
		From = d.Root.Position + Vector3.new(0, size(d) * (o.High or 0.6), 0), OnBlast = o.OnBlast, OnHit = o.OnHit,
	})
	task.delay(delay - fly, function()
		if api.Alive(d) then
			attack(d, "Swipe")
			sound(api, d, "Throw")
		end
	end)
	return true
end

type ShotOpts = {
	Count: number, Interval: number?, Aim: number?, Speed: number, Range: number, Radius: number?, Damage: number,
	Style: string, Color: Color3, Size: number?, Fan: number?, Spread: number?, Return: boolean?, Pierce: boolean?,
	OnHit: ((Player, Vector3) -> ())?, Sound: string?, Lane: number?,
}

-- one straight shot flying along `dir` (out and back for boomerangs): hits the first player it touches
local function flyShot(api, d, launch: Vector3, dir: Vector3, o: ShotOpts)
	task.spawn(function()
		local hits = {}
		local pos = launch
		local out = true
		local gone = 0
		local rad = o.Radius or 3
		local t0 = os.clock()
		local last = t0
		while api.Alive(d) and os.clock() - t0 < 6 do
			task.wait(0.03)
			local step = o.Speed * (os.clock() - last)
			last = os.clock()
			if out then
				pos += dir * step
				gone += step
				if gone >= o.Range then
					if not o.Return then
						break
					end
					out = false
				end
			else
				local v = d.Root.Position - pos
				if v.Magnitude <= step + 2 then
					break
				end
				pos += v.Unit * step
			end
			for _, p in Lib.PlayersNear(api, d, pos, rad) do
				local pr = api.Root(p)
				if pr and not hits[p] and math.abs(pr.Position.Y - pos.Y) < rad + 4 then
					hits[p] = true
					hit(api, d, p, o.Damage)
					if o.OnHit then
						o.OnHit(p, pos)
					end
					if not o.Pierce and not o.Return then
						fx("CreatureSplat", pos, { Radius = 2, Color = o.Color })
						return
					end
				end
			end
		end
	end)
end

-- v137: straight shots (spit, darts, icicles, wisps, boomerang claws). Each shot's aim line follows you,
-- locks for a blink, then the shot flies straight down it: strafe to dodge.
local function shots(api, d, target: Player, o: ShotOpts): boolean
	if not api.Root(target) then
		return false
	end
	local interval, aim = o.Interval or 0.45, o.Aim or 0.6
	hold(d, dirTo(api, d, target), aim + (o.Count - 1) * interval + 0.4)
	local token = d.HoldToken
	Lib.Pose(d, "Windup", aim)
	task.spawn(function()
		for i = 1, o.Count do
			if not api.Alive(d) or d.HoldToken ~= token then
				return
			end
			local from = d.Root.Position
			local wait = if i == 1 then aim else interval
			local tr = follow(api, target, {
				Kind = "Line", From = from, Width = o.Lane or 3, Duration = wait, Lock = math.min(0.22, wait * 0.5), Color = o.Color,
				Over = o.Range, MinLength = o.Range, MaxLength = o.Range, Speed = 70,
			})
			if not tr then
				return
			end
			local t0 = os.clock()
			while os.clock() - t0 < wait and api.Alive(d) do
				d.Orient.CFrame = CFrame.lookAt(Vector3.zero, tr.Dir)
				task.wait(0.05)
			end
			if not api.Alive(d) then
				return
			end
			local dir = tr.Dir
			attack(d, "Bite")
			local launch = Vector3.new(from.X, Lib.Ground(api, from).Y + math.clamp(size(d) * 0.35, 2.5, 5), from.Z) + dir * (size(d) * 0.4)
			local dirs = if (o.Fan or 1) > 1 then fanDirs(dir, o.Fan :: number, o.Spread or 20) else { dir }
			fx("CreatureShot", launch, { Dirs = dirs, Speed = o.Speed, Range = o.Range, Style = o.Style, Color = o.Color, Size = o.Size or 2, Return = o.Return, Pierce = o.Pierce, Radius = o.Radius or 3, Model = d.Model })
			if o.Sound then
				sound(api, d, o.Sound)
			end
			for _, sd in dirs do
				flyShot(api, d, launch, sd, o)
			end
		end
	end)
	return true
end

type BeamOpts = {
	Windup: number, Duration: number, Range: number, Width: number, Damage: number, Color: Color3,
	Sweep: number?, -- degrees it sweeps across (centred on you when it starts)
	AimSpeed: number?, -- degrees a second it turns after you (a tracking beam)
	Style: string?, OnHit: ((Player) -> ())?, Every: number?,
}

-- v137: a beam out of the creature (laser eyes, glowing breath, a licorice whip): it sweeps across an arc,
-- or turns after you a little slower than you can walk sideways.
local function beam(api, d, target: Player, o: BeamOpts): boolean
	local dir = dirTo(api, d, target)
	if not dir then
		return false
	end
	local from = Lib.Ground(api, d.Root.Position)
	hold(d, dir, o.Windup + o.Duration + 0.3)
	local token = d.HoldToken
	Lib.Pose(d, "Power", o.Windup + o.Duration)
	local tr
	if o.Sweep then
		for _, l in fanDirs(dir, 3, o.Sweep / 2) do
			telegraph("Line", { Position = from, Direction = l, Length = o.Range, Width = o.Width, Duration = o.Windup, Color = o.Color })
		end
	else
		tr = follow(api, target, {
			Kind = "Line", From = from, Width = o.Width, Duration = o.Windup, Lock = math.min(0.3, o.Windup * 0.4), Color = o.Color,
			Over = o.Range, MinLength = o.Range, MaxLength = o.Range, Speed = 50,
		})
	end
	task.delay(o.Windup, function()
		if not api.Alive(d) or d.HoldToken ~= token then
			return
		end
		local cur = if o.Sweep then rotY(dir, -o.Sweep / 2) elseif tr then tr.Dir else dir
		local start = cur
		fx("CreatureBeam", d.Root.Position, {
			Model = d.Model, Direction = cur, Sweep = o.Sweep, Follow = if o.AimSpeed then target.Character else nil, AimSpeed = o.AimSpeed,
			Duration = o.Duration, Range = o.Range, Color = o.Color, Width = o.Width, Style = o.Style,
		})
		sound(api, d, if o.Style == "Whip" then "MeleeWhoosh" else "BeamHum")
		local t0 = os.clock()
		local last = t0
		local lastHit = {}
		local every = o.Every or 0.35
		while os.clock() - t0 < o.Duration and api.Alive(d) do
			local dt = os.clock() - last
			last = os.clock()
			if o.Sweep then
				cur = rotY(start, o.Sweep * math.min((os.clock() - t0) / o.Duration, 1))
			elseif o.AimSpeed then
				local want = dirTo(api, d, target)
				if want then
					cur = turnToward(cur, want, math.rad(o.AimSpeed) * dt)
				end
			end
			d.Orient.CFrame = CFrame.lookAt(Vector3.zero, cur)
			local origin = Lib.Ground(api, d.Root.Position)
			for _, p in Lib.PlayersNear(api, d, origin, o.Range + 2) do
				local pr = api.Root(p)
				if pr and laneDist(pr.Position, origin, cur, o.Range) < o.Width * 0.5 + 1.2 and os.clock() - (lastHit[p] or 0) > every then
					lastHit[p] = os.clock()
					hit(api, d, p, o.Damage)
					if o.OnHit then
						o.OnHit(p)
					end
				end
			end
			task.wait(0.05)
		end
	end)
	return true
end

type ChainOpts = {
	Count: number, Interval: number, Radius: number, Duration: number, Lock: number, Color: Color3, Speed: number?,
	Offset: ((number) -> Vector3?)?, OnLock: ((Vector3, number) -> ())?, Land: (Vector3, number) -> (),
}

-- v137: strikes one after another, each one hunting you down: a warning follows you, locks, lands - and
-- the next one is already on its way. Keep moving!
local function chain(api, d, target: Player, o: ChainOpts)
	task.spawn(function()
		for i = 1, o.Count do
			if not api.Alive(d) or not api.Root(target) then
				return
			end
			local tr = follow(api, target, { Radius = o.Radius, Duration = o.Duration, Lock = o.Lock, Color = o.Color, Speed = o.Speed or 30, Offset = if o.Offset then o.Offset(i) else nil })
			if tr then
				if o.OnLock then
					task.delay(o.Duration - o.Lock + 0.06, function()
						if api.Alive(d) then
							o.OnLock(tr.Pos, i)
						end
					end)
				end
				task.delay(o.Duration, function()
					if api.Alive(d) then
						o.Land(tr.Pos, i)
					end
				end)
			end
			task.wait(o.Interval)
		end
	end)
end

type BurrowOpts = {
	Radius: number, Time: number, Lock: number, Speed: number, Damage: number, Up: number, Knock: number,
	Color: Color3, Style: string, OnHit: ((Player) -> ())?, After: ((Vector3) -> ())?,
}

-- v137: dives under the ground (or into its shadow), a trail of churned earth races after you, then it
-- bursts up right under you. The spot follows you (faster than you walk, slower than you sprint) and locks.
local function burrow(api, d, target: Player, o: BurrowOpts): boolean
	if not api.Root(target) then
		return false
	end
	hold(d, dirTo(api, d, target), o.Time + 2.2)
	local token = d.HoldToken
	Lib.Pose(d, "Dive", 0.5)
	local g0 = Lib.Ground(api, d.Root.Position)
	fx("CreatureDig", g0, { Big = true, Color = o.Color, Style = o.Style })
	sound(api, d, "DirtBurst")
	task.delay(0.45, function()
		if not api.Alive(d) or d.HoldToken ~= token then
			return
		end
		local tr = follow(api, target, { Radius = o.Radius, Duration = o.Time, Lock = o.Lock, Color = o.Color, Speed = o.Speed })
		if not tr then
			release(d, token)
			return
		end
		d.Model:SetAttribute("VanishUntil", now() + o.Time + 0.5)
		local depth = size(d) + 3
		local mound = g0
		local t0 = os.clock()
		local last = t0
		local lastDig = 0
		sound(api, d, "Burrow")
		while os.clock() - t0 < o.Time and api.Alive(d) do
			local dt = os.clock() - last
			last = os.clock()
			local v = flat(tr.Pos - mound)
			local step = math.min(v.Magnitude, o.Speed * 1.7 * dt)
			if v.Magnitude > 0.1 then
				mound = Lib.Ground(api, mound + v.Unit * step)
			end
			d.Align.Position = mound - Vector3.new(0, depth, 0)
			d.Align.MaxVelocity = 140
			if os.clock() - lastDig > 0.18 then
				lastDig = os.clock()
				fx("CreatureDig", mound, { Color = o.Color, Style = o.Style })
			end
			task.wait(0.05)
		end
		if not api.Alive(d) then
			return
		end
		-- burst out
		local at = tr.Pos
		local look = flat(at - g0)
		if look.Magnitude > 0.5 then
			d.Orient.CFrame = CFrame.lookAt(Vector3.zero, look.Unit)
		end
		d.Align.Position = at + Vector3.new(0, hip(d), 0)
		d.Align.MaxVelocity = 180
		d.Model:SetAttribute("VanishUntil", nil)
		attack(d, "Bite")
		Lib.Pose(d, "Pounce", 0.5)
		fx("CreatureDig", at, { Big = true, Color = o.Color, Style = o.Style })
		fx("CreatureImpact", at, { Radius = o.Radius, Color = o.Color, Style = o.Style, Sound = "DirtBurst" })
		api.Shake(at, 0.5, 80)
		strike(api, d, at, o.Radius, o.Damage, o.Knock, o.Up, o.OnHit)
		if o.After then
			o.After(at)
		end
		d.LastAttack = os.clock()
		task.wait(0.55)
		release(d, token)
	end)
	return true
end

type RollOpts = {
	From: Vector3, Dirs: { Vector3 }, Length: number, Width: number, Speed: number, Damage: number, Style: string,
	Color: Color3, Knock: number?, Up: number?, OnHit: ((Player, Vector3) -> ())?, OnEnd: ((Vector3) -> ())?,
}

-- things rolling along lanes from a spot (boulders, snowballs, a wave, a powder keg) - no warning of its own
local function roll(api, d, o: RollOpts)
	local from = Lib.Ground(api, o.From)
	fx("BossRoll", from, { Dirs = o.Dirs, Length = o.Length, Speed = o.Speed, Size = o.Width, Style = o.Style, Color = o.Color })
	task.spawn(function()
		local hits = {}
		local t0 = os.clock()
		local dur = o.Length / o.Speed
		while os.clock() - t0 < dur and api.Alive(d) do
			local dist = (os.clock() - t0) * o.Speed
			for _, dir in o.Dirs do
				local at = from + dir * dist
				for _, p in Lib.PlayersNear(api, d, at, o.Width * 0.6) do
					if not hits[p] then
						hits[p] = true
						hit(api, d, p, o.Damage)
						api.Knock(p, dir * (o.Knock or 55) + Vector3.new(0, o.Up or 35, 0))
						if o.OnHit then
							o.OnHit(p, at)
						end
					end
				end
			end
			task.wait(0.05)
		end
		if o.OnEnd and api.Alive(d) then
			for _, dir in o.Dirs do
				o.OnEnd(Lib.Ground(api, from + dir * o.Length))
			end
		end
	end)
end

type ChaseOpts = { Radius: number, Speed: number, Duration: number, Color: Color3, Style: string, Every: number?, Tick: (Player, Vector3) -> () }

-- v137: a hazard that drifts after you (a cotton-candy cloud, a whirlwind) - keep moving
local function chaser(api, d, target: Player, o: ChaseOpts)
	local look = flat(d.Root.CFrame.LookVector)
	local start = Lib.Ground(api, d.Root.Position + (if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis) * (size(d) * 0.5 + 4))
	fx("CreatureCloud", start, { Follow = target.Character, Speed = o.Speed, Duration = o.Duration, Radius = o.Radius, Color = o.Color, Style = o.Style })
	task.spawn(function()
		local pos = start
		local t0 = os.clock()
		local last = t0
		local tick = 0
		local every = o.Every or 0.4
		while os.clock() - t0 < o.Duration and api.Alive(d) do
			task.wait(0.1)
			local dt = os.clock() - last
			last = os.clock()
			local r = api.Root(target)
			if r then
				local want = Lib.Ground(api, r.Position)
				local v = flat(want - pos)
				local step = o.Speed * dt
				pos = if v.Magnitude <= step then want else Lib.Ground(api, pos + v.Unit * step)
			end
			tick += dt
			if tick >= every then
				tick = 0
				for _, p in Lib.PlayersNear(api, d, pos, o.Radius) do
					o.Tick(p, pos)
				end
			end
		end
	end)
end

-- Moves ---------------------------------------------------------------------------------------------------

type Move = {
	Name: string,
	Names: { [string]: string }?, -- per theme
	Color: Color3,
	Cooldown: number,
	Min: number?,
	Max: number?,
	When: ((api: any, d: any, target: Player, dist: number) -> boolean)?,
	Run: (api: any, d: any, target: Player, dist: number, color: Color3) -> boolean?,
	Sound: string?, -- v136: Audio.Fx key played as the move starts (on top of the creature's voice)
	KeepColor: boolean?, -- v137: its own colour even in a themed biome (fire stays fire, wisps stay green)
}

local M: { [string]: Move } = {}

-- Parasaurolophus ------------------------------------------------------------------------------------------

-- blows its crest - a sonic honk that throws you back and rings your ears
M.HonkBlast = {
	Name = "HONK BLAST", Names = { Pirate = "PENGUIN SQUAWK", Candy = "GUMMY HONK", Ice = "FROST HONK" },
	Color = C(255, 200, 90), Cooldown = 10, Max = 24, Sound = "Boom",
	Run = function(api, d, target, dist, color)
		local dir = dirTo(api, d, target)
		if not dir then
			return false
		end
		hold(d, dir, 1.05)
		Lib.Pose(d, "Power", 0.95)
		telegraph("Line", { Position = Lib.Ground(api, d.Root.Position), Direction = dir, Length = 28, Width = 20, Duration = 0.8, Color = color })
		task.delay(0.8, function()
			if not api.Alive(d) then
				return
			end
			fx("CreatureBlast", d.Root.Position, { Kind = "Honk", Model = d.Model, Direction = dir, Range = 28, Color = color })
			cone(api, d, 28, 75, dir, function(p, away)
				hit(api, d, p, 8)
				api.Knock(p, away * 65 + Vector3.new(0, 28, 0))
				api.Stun(p, 0.8)
			end)
		end)
		return true
	end,
}

-- three sonic booms, one after another, each one hunting you down
M.EchoBoom = {
	Name = "ECHO BOOM", Color = C(255, 200, 90), Cooldown = 13, Min = 8, Max = 50, Sound = "Boom",
	Run = function(api, d, target, dist, color)
		if not api.Root(target) then
			return false
		end
		hold(d, dirTo(api, d, target), 1.2)
		Lib.Pose(d, "Power", 1.0)
		chain(api, d, target, {
			Count = 3, Interval = 0.6, Radius = 7, Duration = 1.1, Lock = 0.45, Color = color,
			Land = function(at)
				fx("CreatureImpact", at, { Radius = 7, Color = color, Style = "Sonic", Sound = "Boom" })
				api.Shake(at, 0.3, 50)
				strike(api, d, at, 7, 8, 20, 30, function(p)
					api.Stun(p, 0.35)
				end)
			end,
		})
		return true
	end,
}

-- Colossus Penguin (Shipwreck Bay): flops on its belly and toboggans at you - miss and it skids round for another go
M.PenguinBowl = {
	Name = "PENGUIN BOWLING", Color = C(60, 170, 255), Cooldown = 12, Min = 10, Max = 50, Sound = "WindRush", KeepColor = true,
	Run = function(api, d, target, dist, color)
		local function go(n: number): boolean
			return rush(api, d, target, {
				Windup = if n == 1 then 0.8 else 0.5, Speed = 70, Width = 8, Damage = 14, Knock = 75, Up = 30, Over = 14, Max = 50, Color = color,
				Dizzy = if n >= 2 then 2 else nil,
				OnHit = function(p)
					api.Stun(p, 0.6)
				end,
				Done = function(any)
					if not any and n < 2 then
						task.delay(0.1, function()
							if api.Alive(d) then
								go(n + 1)
							end
						end)
					end
				end,
			})
		end
		return go(1)
	end,
}

-- Gallimimus ------------------------------------------------------------------------------------------------

-- kicks a cloud of sand back at whoever chases it
M.SandKick = {
	Name = "SAND KICK", Names = { Candy = "SUGAR KICK", Ice = "SNOW KICK" },
	Color = SAND, Cooldown = 8, Max = 16, Sound = "DirtBurst",
	Run = function(api, d, target, dist, color)
		local dir = dirTo(api, d, target)
		if not dir then
			return false
		end
		attack(d, "TailWhip")
		local blind = if theme(d) == "Ice" then C(235, 245, 255) else color
		task.delay(0.3, function()
			if not api.Alive(d) then
				return
			end
			fx("CreatureBlast", d.Root.Position, { Kind = "Sand", Direction = dir, Range = 16, Color = blind })
			cone(api, d, 17, 80, dir, function(p)
				hit(api, d, p, 4)
				Lib.Blind(api, p, 1.8, blind)
			end)
		end)
		return true
	end,
}

-- (cornered) darts back and forth across you - three quick kicking dashes
M.ZigzagDash = {
	Name = "ZIGZAG DASH", Names = { Pirate = "BEAK DASH" }, Color = ORANGE, Cooldown = 11, Max = 30, Sound = "DashWhoosh",
	When = function(api, d)
		return hurtRecently(d, 6)
	end,
	Run = function(api, d, target, dist, color)
		if not api.Root(target) then
			return false
		end
		hold(d, dirTo(api, d, target), 3)
		local token = d.HoldToken
		task.spawn(function()
			local side = if rng:NextNumber() < 0.5 then 1 else -1
			for _ = 1, 3 do
				local r = api.Root(target)
				if not r or not api.Alive(d) or d.HoldToken ~= token then
					break
				end
				local from = d.Root.Position
				local fwd = flat(r.Position - from)
				fwd = if fwd.Magnitude > 1 then fwd.Unit else flat(d.Root.CFrame.LookVector).Unit
				local across = Vector3.new(-fwd.Z, 0, fwd.X) * side
				local leg = flat(r.Position + across * 6 + fwd * 7 - from)
				if leg.Magnitude < 4 then
					break
				end
				local dir = leg.Unit
				local len = clearLength(api, from, dir, leg.Magnitude)
				if len < 6 then
					break
				end
				telegraph("Line", { Position = Lib.Ground(api, from), Direction = dir, Length = len, Width = 5, Duration = 0.4, Color = color })
				d.Orient.CFrame = CFrame.lookAt(Vector3.zero, dir)
				Lib.Pose(d, "Windup", 0.35)
				task.wait(0.4)
				if not api.Alive(d) then
					break
				end
				attack(d, "Swipe")
				sound(api, d, "DashWhoosh")
				Lib.Pose(d, "Charge", 0.3)
				local hits = {}
				local t0 = os.clock()
				local dur = len / 90
				while os.clock() - t0 < dur and api.Alive(d) do
					local p = from + dir * len * ((os.clock() - t0) / dur)
					d.Align.Position = Vector3.new(p.X, api.GroundY(p.X, p.Z) + hip(d), p.Z)
					d.Align.MaxVelocity = 120
					for _, pl in Lib.PlayersNear(api, d, d.Root.Position, 4.5) do
						if not hits[pl] then
							hits[pl] = true
							hit(api, d, pl, 8)
							api.Knock(pl, across * 35 + Vector3.new(0, 22, 0))
						end
					end
					task.wait(0.03)
				end
				side = -side
			end
			d.LastAttack = os.clock()
			release(d, token)
		end)
		return true
	end,
}

-- Terror Bird (Shipwreck Bay): a flurry of pecks, stepping in with each one - the last one launches you
M.BeakBarrage = {
	Name = "BEAK BARRAGE", Color = ORANGE, Cooldown = 9, Max = 14, Sound = "ClawSlash", KeepColor = true,
	Run = function(api, d, target, dist, color)
		local dir = dirTo(api, d, target)
		if not dir then
			return false
		end
		hold(d, dir, 0.35 + 5 * 0.18 + 0.3)
		Lib.Pose(d, "Windup", 0.35)
		task.delay(0.35, function()
			for i = 1, 5 do
				if not api.Alive(d) then
					return
				end
				local aim = dirTo(api, d, target) or dir
				d.Orient.CFrame = CFrame.lookAt(Vector3.zero, aim)
				local step = d.Root.Position + aim * 2.5
				d.Align.Position = Vector3.new(step.X, api.GroundY(step.X, step.Z) + hip(d), step.Z)
				d.Align.MaxVelocity = 40
				attack(d, "Bite")
				fx("CreatureSlash", d.Root.Position + aim * (size(d) * 0.5 + 2), { Direction = aim, Radius = 4, Color = color, Flip = i % 2 == 0 })
				cone(api, d, 8 + size(d) * 0.3, 90, aim, function(p, away)
					hit(api, d, p, 4)
					if i == 5 then
						api.Knock(p, away * 30 + Vector3.new(0, 70, 0))
					end
				end)
				task.wait(0.18)
			end
		end)
		return true
	end,
}

-- Pachycephalosaurus ------------------------------------------------------------------------------------------

-- paws the ground, then a full-speed dome ram. Miss and it bonks itself silly.
M.DomeRam = {
	Name = "DOME RAM", Names = { Toy = "WIND-UP RAM", Candy = "GUMDROP RAM", Ice = "WOOLLY RAM" },
	Color = ORANGE, Cooldown = 8, Min = 9, Max = 45, Sound = "Snort",
	Run = function(api, d, target, dist, color)
		return rush(api, d, target, {
			Windup = 0.9, Speed = 70, Width = 7, Damage = 16, Knock = 75, Up = 45, Over = 12, Max = 50, Dizzy = 2.5, Color = color,
			OnHit = function(p)
				api.Stun(p, 0.6)
			end,
		})
	end,
}

-- three quick skull-first bounces after you - every landing is marked, follows you, then locks
local function bounce(api, d, target: Player, i: number, color: Color3)
	if not api.Alive(d) then
		return
	end
	hop(api, d, Lib.Ground(api, d.Root.Position), {
		Track = target, Radius = 5, Windup = if i == 1 then 0.55 else 0.25, Air = 0.45, Height = 9, Damage = if i == 3 then 12 else 7, Color = color,
		Lock = 0.32, Style = "Headbutt", Sound = "Bonk", Knock = 20, Up = if i == 3 then 55 else 25,
		OnHit = if i == 3 then function(p)
			api.Stun(p, 0.5)
		end else nil,
		After = if i < 3 then function()
			bounce(api, d, target, i + 1, color)
		end else nil,
	})
end
M.SkullBounce = {
	Name = "SKULL BOUNCE", Names = { Candy = "GUMDROP BOUNCE", Ice = "SNOWBALL BOUNCE" }, Color = ORANGE, Cooldown = 11, Min = 6, Max = 35, Sound = "Boing",
	Run = function(api, d, target, dist, color)
		if not api.Root(target) then
			return false
		end
		bounce(api, d, target, 1, color)
		return true
	end,
}

-- Toy Pachycephalosaurus: a ram that ricochets - miss and it bounces off and comes again (three times)
local function ricochet(api, d, target: Player, color: Color3, n: number): boolean
	return rush(api, d, target, {
		Windup = if n == 1 then 0.8 else 0.45, Speed = 78, Width = 7, Damage = 14, Knock = 70, Up = 40, Over = 12, Max = 45, Color = color,
		Dizzy = if n >= 3 then 2.5 else nil,
		Done = function(any)
			if not any and n < 3 then
				sound(api, d, "Boing")
				task.delay(0.05, function()
					if api.Alive(d) then
						ricochet(api, d, target, color, n + 1)
					end
				end)
			end
		end,
	})
end
M.PinballRam = {
	Name = "PINBALL RAM", Color = TOYYELLOW, Cooldown = 13, Min = 9, Max = 45, Sound = "ToyClack", KeepColor = true,
	Run = function(api, d, target, dist, color)
		return ricochet(api, d, target, color, 1)
	end,
}

-- Triceratops ---------------------------------------------------------------------------------------------------

-- lowers its horns and stampedes AFTER you: it steers towards you as it runs but can't turn sharply -
-- sidestep at the last moment and it thunders past (and crashes, dizzy)
M.Trample = {
	Name = "TRAMPLE", Names = { Pirate = "SHELL RAM", Candy = "GUMMY STAMPEDE", Toy = "TOY TRUCK CHARGE", Ice = "WOOLLY STAMPEDE" },
	Color = RED, Cooldown = 12, Min = 14, Max = 70, Sound = "Snort",
	Run = function(api, d, target, dist, color)
		if not api.Root(target) then
			return false
		end
		local tr = follow(api, target, { Kind = "Line", From = d.Root.Position, Width = 12, Duration = 1.0, Lock = 0.3, Color = color, Over = 10, MinLength = 20, MaxLength = 45, Speed = 40 })
		if not tr then
			return false
		end
		Lib.Pose(d, "Windup", 1.0)
		hold(d, tr.Dir, 3.4)
		local token = d.HoldToken
		task.spawn(function()
			local t0 = os.clock()
			while os.clock() - t0 < 1.0 and api.Alive(d) do
				d.Orient.CFrame = CFrame.lookAt(Vector3.zero, tr.Dir)
				task.wait(0.05)
			end
			if not api.Alive(d) or d.HoldToken ~= token then
				return
			end
			attack(d, "Headbutt")
			sound(api, d, "DashWhoosh")
			Lib.Pose(d, "Charge", 1.8)
			local dir = tr.Dir
			local hits, any = {}, false
			local speed, turn = 50, math.rad(60)
			local reach = 6 + size(d) * 0.3
			local h = hip(d)
			local start = os.clock()
			local last = start
			while os.clock() - start < 1.7 and api.Alive(d) do
				local dt = os.clock() - last
				last = os.clock()
				local want = dirTo(api, d, target)
				-- (steers only while you're ahead of it: once it's past you it can't turn round)
				if want and want:Dot(dir) > 0.2 then
					dir = turnToward(dir, want, turn * dt)
				end
				local pos = d.Root.Position
				local ahead = pos + dir * 6
				if math.abs(api.GroundY(ahead.X, ahead.Z) - api.GroundY(pos.X, pos.Z)) > 6 or (api.Safe and api.Safe(ahead)) then
					break
				end
				local goal = pos + dir * speed * 0.25
				d.Align.Position = Vector3.new(goal.X, api.GroundY(goal.X, goal.Z) + h, goal.Z)
				d.Align.MaxVelocity = speed
				d.Orient.CFrame = CFrame.lookAt(Vector3.zero, dir)
				for _, pl in Lib.PlayersNear(api, d, pos, reach) do
					if not hits[pl] then
						hits[pl] = true
						any = true
						hit(api, d, pl, 28)
						api.Knock(pl, dir * 85 + Vector3.new(0, 45, 0))
					end
				end
				if any then
					break
				end
				task.wait(0.04)
			end
			d.Align.Position = d.Root.Position
			d.LastAttack = os.clock()
			if not any and api.Alive(d) then
				api.Shake(d.Root.Position, 0.35, 60)
				dizzy(api, d, 2.5)
			end
			release(d, token)
		end)
		return true
	end,
}

-- scoops you up on its horns and flings you into the air
M.HornToss = {
	Name = "HORN TOSS", Color = ORANGE, Cooldown = 7, Max = 19, Sound = "Snort",
	Run = function(api, d, target, dist, color)
		local dir = dirTo(api, d, target)
		if not dir then
			return false
		end
		local at = Lib.Ground(api, d.Root.Position + dir * (size(d) * 0.5 + 3))
		hold(d, dir, 1.0)
		Lib.Pose(d, "Windup", 0.6)
		telegraph("Circle", { Position = at, Radius = 7.5, Duration = 0.6, Color = color })
		task.delay(0.6, function()
			if not api.Alive(d) then
				return
			end
			attack(d, "Headbutt")
			fx("CreatureImpact", at, { Radius = 7.5, Color = color, Sound = "Bonk" })
			for _, p in Lib.PlayersNear(api, d, at, 7.5) do
				hit(api, d, p, 18)
				api.Knock(p, dir * 25 + Vector3.new(0, 85, 0))
			end
		end)
		return true
	end,
}

-- Gummy Triceratops: shakes its frill and a storm of sprinkles rains down round you
M.SprinkleStorm = {
	Name = "SPRINKLE STORM", Color = C(255, 120, 200), Cooldown = 14, Max = 60, Sound = "Sparkle", KeepColor = true,
	Run = function(api, d, target, dist, color)
		if not api.Root(target) then
			return false
		end
		hold(d, dirTo(api, d, target), 1.4)
		Lib.Pose(d, "Power", 1.2)
		chain(api, d, target, {
			Count = 8, Interval = 0.22, Radius = 4.5, Duration = 0.95, Lock = 0.45, Color = color, Speed = 26,
			Offset = function(i)
				if i % 3 == 1 then
					return nil
				end
				local a = rng:NextNumber(0, math.pi * 2)
				return Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(4, 9)
			end,
			OnLock = function(at)
				fx("BossVolley", at + Vector3.new(rng:NextNumber(-6, 6), 60, rng:NextNumber(-6, 6)), { Spots = { at }, Time = 0.39, Style = "Sprinkle", Color = color })
			end,
			Land = function(at)
				fx("CreatureImpact", at, { Radius = 4.5, Color = color, Style = "Candy" })
				strike(api, d, at, 4.5, 7, 15, 20)
			end,
		})
		return true
	end,
}

-- Archelon (Shipwreck Bay): rears up and slams down - one huge wave wall rolls at you
M.TidalWave = {
	Name = "TIDAL WAVE", Color = WATER, Cooldown = 14, Max = 60, Sound = "Splash", KeepColor = true,
	Run = function(api, d, target, dist, color)
		local from = d.Root.Position
		local tr = follow(api, target, { Kind = "Line", From = from, Width = 26, Duration = 1.2, Lock = 0.45, Color = color, Over = 20, MinLength = 40, MaxLength = 65, Speed = 26 })
		if not tr then
			return false
		end
		hold(d, tr.Dir, 1.6)
		Lib.Pose(d, "Power", 1.1)
		task.delay(1.2, function()
			if not api.Alive(d) then
				return
			end
			d.Model:SetAttribute("StompAt", now())
			roll(api, d, { From = from, Dirs = { tr.Dir }, Length = tr.Length, Width = 26, Speed = 34, Damage = 18, Style = "Wave", Color = color, Knock = 70, Up = 30 })
		end)
		return true
	end,
}

-- Ankylosaurus -----------------------------------------------------------------------------------------------

-- spins on the spot, club out - get clear!
M.ClubSpin = {
	Name = "CLUB SPIN", Names = { Toy = "SPINNING TOP", Candy = "LOLLIPOP SPIN" },
	Color = ORANGE, Cooldown = 11, Max = 18, Sound = "Whirr",
	Run = function(api, d, target, dist, color)
		hold(d, nil, 2.6)
		Lib.Quiet(Lib.Spin, api, d, 1.6, 15, 12, color, 0.4)
		return true
	end,
}

-- swings its club like a bat: a boulder comes rolling down a lane at you (the lane follows you, then locks)
M.BoulderBat = {
	Name = "BOULDER BAT", Names = { Ice = "SNOWBALL BAT" },
	Color = C(230, 150, 60), Cooldown = 12, Min = 10, Max = 50, Sound = "Rubble",
	Run = function(api, d, target, dist, color)
		local from = d.Root.Position
		local tr = follow(api, target, { Kind = "Line", From = from, Width = 9, Duration = 1.0, Lock = 0.4, Color = color, Over = 20, MinLength = 30, MaxLength = 60, Speed = 30 })
		if not tr then
			return false
		end
		hold(d, tr.Dir, 1.6)
		local token = d.HoldToken
		Lib.Pose(d, "Windup", 1.0)
		task.spawn(function()
			local t0 = os.clock()
			while os.clock() - t0 < 1.0 and api.Alive(d) do
				d.Orient.CFrame = CFrame.lookAt(Vector3.zero, tr.Dir)
				task.wait(0.05)
			end
			if not api.Alive(d) or d.HoldToken ~= token then
				return
			end
			d.Model:SetAttribute("SweepAt", now())
			attack(d, "TailWhip")
			sound(api, d, "TailWhack")
			roll(api, d, {
				From = from, Dirs = { tr.Dir }, Length = tr.Length, Width = 9, Speed = 46, Damage = 22,
				Style = if theme(d) == "Ice" then "Snowball" else "Boulder", Color = color, Knock = 70, Up = 40,
			})
		end)
		return true
	end,
}

-- hurt, it hunkers down and its armour bristles: spikes burst out round it, and shots barely scratch it
M.SpikeShell = {
	Name = "SPIKE SHELL!", Names = { Candy = "HARD CANDY SHELL!", Toy = "PLASTIC SHELL!", Ice = "FROST SHELL!" },
	Color = C(200, 200, 220), Cooldown = 22, Sound = "ShellClack",
	When = function(api, d)
		return hurtRecently(d, 1.5) and hurtBelow(d, 0.75)
	end,
	Run = function(api, d, target, dist, color)
		hold(d, nil, 1.4)
		Lib.Pose(d, "Power", 0.8)
		Lib.Shell(d, 4, 0.7, color)
		local style = if theme(d) == "Ice" then "Ice" elseif theme(d) == "Candy" then "Candy" else "Obsidian"
		local center = Lib.Ground(api, d.Root.Position)
		local rad = size(d) * 0.55 + 5
		telegraph("Circle", { Position = center, Radius = rad, Duration = 0.55, Color = color })
		task.delay(0.55, function()
			if not api.Alive(d) then
				return
			end
			for i = 1, 8 do
				local a = i / 8 * math.pi * 2
				Lib.SpikeBurst(Lib.Ground(api, center + Vector3.new(math.cos(a), 0, math.sin(a)) * (rad - 2)), 4, style)
			end
			sound(api, d, "Shatter")
			strike(api, d, center, rad, 14, 50, 30)
		end)
		return true
	end,
}

-- Gummy Ankylosaurus: flings a glob of taffy - where it lands the ground goes so sticky you can barely move
M.TaffyTrap = {
	Name = "TAFFY TRAP", Color = C(255, 120, 190), Cooldown = 13, Min = 8, Max = 45, Sound = "GummySquish", KeepColor = true,
	Run = function(api, d, target, dist, color)
		return lob(api, d, target, {
			Radius = 9, Delay = 1.5, Fly = 0.6, Damage = 8, Color = color, Projectile = "Gumdrop", Blast = "CreatureSplat",
			OnBlast = function(s)
				Lib.Patch(api, d, s, 9, 3.5, 0, color, "Goo", 0.22)
			end,
		})
	end,
}

-- Woolly Ankylosaurus: its spot follows you, then ice crystals burst up there and freeze whoever's caught
M.IcePrison = {
	Name = "ICE PRISON", Color = ICE, Cooldown = 14, Max = 45, Sound = "Freeze", KeepColor = true,
	Run = function(api, d, target, dist, color)
		local tr = follow(api, target, { Radius = 7, Duration = 1.4, Lock = 0.5, Color = color, Speed = 30 })
		if not tr then
			return false
		end
		hold(d, dirTo(api, d, target), 1.5)
		d.Model:SetAttribute("StompAt", now() + 0.9)
		Lib.Pose(d, "Power", 1.3)
		task.delay(1.4, function()
			if not api.Alive(d) then
				return
			end
			Lib.SpikeBurst(tr.Pos, 7, "Ice")
			fx("CreatureImpact", tr.Pos, { Radius = 7, Color = color, Style = "Ice", Sound = "Shatter" })
			strike(api, d, tr.Pos, 7, 10, 0, 0, function(p)
				Lib.Freeze(api, p, 1.6)
			end)
		end)
		return true
	end,
}

-- Dilophosaurus -----------------------------------------------------------------------------------------------

-- frill flares open and it sprays venom in a cone (blinds)
M.FrillFlare = {
	Name = "FRILL FLARE", Names = { Candy = "GUMMY GOO", Ice = "FROST SPRAY" },
	Color = VENOM, Cooldown = 10, Max = 16, Sound = "Hiss",
	Run = function(api, d, target, dist, color)
		local blinded = {}
		Lib.Quiet(Lib.Breath, api, d, target, 18, 35, 1.0, 14, color, function(p)
			if not blinded[p] then
				blinded[p] = true
				Lib.Blind(api, p, 1.4, color)
			end
		end)
		return true
	end,
}

-- three venom spits, one after another (each one aimed at you a moment before it flies)
M.VenomSpit = {
	Name = "VENOM SPIT", Color = VENOM, Cooldown = 10, Min = 8, Max = 45, Sound = "Hiss",
	Run = function(api, d, target, dist, color)
		return shots(api, d, target, {
			Count = 3, Aim = 0.7, Interval = 0.45, Speed = 70, Range = 48, Radius = 3, Damage = 8, Style = "Glob", Color = color, Size = 1.8, Sound = "Spit",
			OnHit = function(p, at)
				Lib.Slow(api, p, 1.6, 0.65, color)
				Lib.Patch(api, d, Lib.Ground(api, at), 4, 2.5, 6, color)
			end,
		})
	end,
}

-- Gummy Dilophosaurus: a shotgun spray of jelly beans, twice
M.JellyBeanBlast = {
	Name = "JELLY BEAN BLAST", Color = PINK, Cooldown = 11, Min = 6, Max = 40, Sound = "Fizz", KeepColor = true,
	Run = function(api, d, target, dist, color)
		return shots(api, d, target, { Count = 2, Aim = 0.7, Interval = 0.7, Speed = 65, Range = 40, Radius = 2.5, Damage = 6, Style = "Candy", Color = color, Size = 1.4, Fan = 5, Spread = 24, Sound = "Spit" })
	end,
}

-- Woolly Dilophosaurus: a long aim, then one very fast icicle - it freezes whoever it hits
M.IcicleSnipe = {
	Name = "ICICLE SNIPE", Color = C(170, 230, 255), Cooldown = 11, Min = 10, Max = 65, Sound = "Freeze", KeepColor = true,
	Run = function(api, d, target, dist, color)
		return shots(api, d, target, {
			Count = 1, Aim = 1.1, Speed = 120, Range = 65, Radius = 2.6, Damage = 14, Style = "Ice", Color = color, Size = 2.4, Lane = 4, Sound = "Shatter",
			OnHit = function(p)
				Lib.Freeze(api, p, 1.1)
			end,
		})
	end,
}

-- Compsognathus -------------------------------------------------------------------------------------------------

-- chirps for backup - two more compys burst out of the undergrowth
-- per-pack call cooldown, kept OUTSIDE the pack list (the list is iterated as members)
local callAt: { [any]: number } = setmetatable({}, { __mode = "k" }) :: any
M.SwarmCall = {
	Name = "SWARM CALL", Names = { Candy = "SUGAR RUSH", Toy = "WIND-UP SQUAD", Ice = "SNOW SQUAD" },
	Color = C(150, 230, 90), Cooldown = 30, Max = 45, Sound = "DirtBurst",
	When = function(api, d)
		local g = d.Group
		if not g or os.clock() < (callAt[g] or 0) then
			return false
		end
		local alive = 0
		for _, o in g do
			if not o.Dead then
				alive += 1
			end
		end
		return alive < 7 and alive >= 2
	end,
	Run = function(api, d, target, dist, color)
		if d.Group then
			callAt[d.Group] = os.clock() + 40
		end
		hold(d, dirTo(api, d, target), 0.7)
		Lib.Pose(d, "Power", 0.6)
		for i = 1, 2 do
			task.delay(0.4 + i * 0.25, function()
				if not api.Alive(d) then
					return
				end
				local a = rng:NextNumber(0, math.pi * 2)
				local pos = d.Root.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(10, 18)
				local m = api.Spawn("Compsognathus", pos, { Group = d.Group, GroupIndex = #d.Group + 1, TargetPlayer = target })
				if m then
					m:SetAttribute("Minion", true) -- no reward for summoned ones (no farming)
					fx("CreatureImpact", Lib.Ground(api, pos), { Radius = 4, Color = C(110, 170, 70), Leaves = true })
					task.delay(30, function()
						if m.Parent then
							api.Despawn(m)
						end
					end)
				end
			end)
		end
		return true
	end,
}

-- leaps onto your back and nibbles. Jump to shake it off!
local latched: { [Player]: any } = {}
M.NibbleLatch = {
	Name = "NIBBLE LATCH", Names = { Candy = "GUMMY CHOMP", Toy = "CLACKER LATCH" },
	Color = C(255, 170, 60), Cooldown = 14, Max = 10,
	When = function(api, d, target)
		return latched[target] == nil
	end,
	Run = function(api, d, target, dist, color)
		local r = api.Root(target)
		if not r then
			return false
		end
		latched[target] = d
		hop(api, d, Lib.Ground(api, r.Position), {
			Track = target, Lock = 0.3, Radius = 4, Windup = 0.45, Air = 0.4, Height = 5, Damage = 3, Color = color,
			OnHit = function(p)
				if p ~= target then
					return
				end
				local mine = {}
				d.HoldToken = mine
				d.Scripted = true
				task.defer(function()
					fx("CreatureMove", d.Root.Position, { Model = d.Model, Name = "JUMP TO SHAKE IT OFF!", Color = color, To = target, NoVoice = true })
					local hp0 = d.Model:GetAttribute("Health") or 0
					local t0 = os.clock()
					local lastBite = os.clock()
					while os.clock() - t0 < 2.6 and api.Alive(d) and api.Valid(target, d) do
						local pr = api.Root(target)
						if not pr then
							break
						end
						d.Align.Position = pr.Position - pr.CFrame.LookVector * 1.3 + Vector3.new(0, 1.4, 0)
						d.Align.MaxVelocity = 250
						d.Orient.CFrame = pr.CFrame.Rotation
						-- shaken off by a jump (or by being shot)
						local jumping = pr.AssemblyLinearVelocity.Y > 12 or pr.Position.Y - api.GroundY(pr.Position.X, pr.Position.Z) > 5.5
						if (jumping and os.clock() - t0 > 0.35) or (d.Model:GetAttribute("Health") or 0) < hp0 - 0.5 then
							break
						end
						if os.clock() - lastBite > 0.5 then
							lastBite = os.clock()
							attack(d, "Bite")
							api.Hit(d, target, 2)
							Lib.Slow(api, target, 0.7, 0.65, color)
						end
						RunService.Heartbeat:Wait()
					end
					latched[target] = nil
					if api.Alive(d) then
						local back = flat(d.Root.CFrame.LookVector)
						d.Align.Position = d.Root.Position - (if back.Magnitude > 0.1 then back.Unit else Vector3.xAxis) * 7
						d.Align.MaxVelocity = 60
						d.MoveLockUntil = os.clock() + 0.5
					end
					release(d, mine)
				end)
			end,
		})
		task.delay(3.8, function()
			if latched[target] == d then
				latched[target] = nil
			end
		end)
		return true
	end,
}

-- Woolly Compsognathus: belly-slides across the ice at you and bowls you over
M.BellySlide = {
	Name = "BELLY SLIDE", Color = ICE, Cooldown = 10, Min = 6, Max = 30, Sound = "WindRush", KeepColor = true,
	Run = function(api, d, target, dist, color)
		return rush(api, d, target, {
			Windup = 0.55, Speed = 60, Width = 4, Damage = 4, Knock = 30, Up = 20, Over = 10, Max = 32, Color = color,
			OnHit = function(p)
				Lib.Slow(api, p, 1.4, 0.6, color)
			end,
		})
	end,
}

-- Pteranodon ------------------------------------------------------------------------------------------------

-- marks you, screeches and dives - whoever it catches is snatched up and flung high into the air
M.SkySnatch = {
	Name = "SKY SNATCH", Names = { Pirate = "PARROT DIVE", Toy = "CLAW MACHINE GRAB", Candy = "SPRINKLE DIVE" },
	Color = RED, Cooldown = 10, Max = 95, Sound = "WindRush",
	Run = function(api, d, target, dist, color)
		return dive(api, d, target, {
			Radius = 7, Windup = 0.6, Time = 0.7, Damage = 12, Color = color, Knock = 10, Up = 95, Sound = "WingFlap",
			OnHit = function(p)
				api.Stun(p, 0.4)
			end,
		})
	end,
}

-- hovers and beats its wings - a gust that blows you right back
M.WingGust = {
	Name = "WING GUST", Names = { Pirate = "FEATHER GUST", Ice = "BLIZZARD GUST" },
	Color = C(200, 230, 255), Cooldown = 12, Max = 40, Sound = "WindRush",
	Run = function(api, d, target, dist, color)
		local dir = dirTo(api, d, target)
		if not dir then
			return false
		end
		local from = Lib.Ground(api, d.Root.Position)
		hold(d, dir, 1.5)
		telegraph("Line", { Position = from, Direction = dir, Length = 42, Width = 16, Duration = 0.8, Color = color })
		task.delay(0.8, function()
			if not api.Alive(d) then
				return
			end
			fx("CreatureBlast", from, { Kind = "Gust", Model = d.Model, Direction = dir, Range = 42, Color = color })
			for _, p in Lib.PlayersNear(api, d, from, 44) do
				local pr = api.Root(p)
				if pr and laneDist(pr.Position, from, dir, 42) < 8 then
					hit(api, d, p, 4)
					api.Knock(p, dir * 95 + Vector3.new(0, 20, 0))
				end
			end
		end)
		return true
	end,
}

-- Toy Pteranodon: winds its key and dive-bombs you twice in a row
M.WindupDive = {
	Name = "WIND-UP DIVE", Color = TOYBLUE, Cooldown = 13, Max = 95, Sound = "WindUp", KeepColor = true,
	Run = function(api, d, target, dist, color)
		return dive(api, d, target, { Radius = 7, Windup = 0.55, Time = 0.6, Damage = 11, Color = color, Knock = 40, Up = 35, Sound = "ToyClack", Rise = 18 }, function()
			sound(api, d, "WindUp")
			dive(api, d, target, { Radius = 7, Windup = 0.45, Time = 0.55, Damage = 11, Color = color, Knock = 40, Up = 35, Sound = "ToyClack" })
		end)
	end,
}

-- Giant Parrot (Shipwreck Bay): flaps up a whirlwind that drifts after you and drags you in
M.Whirlwind = {
	Name = "WHIRLWIND", Color = C(200, 230, 255), Cooldown = 15, Max = 60, Sound = "WindRush", KeepColor = true,
	Run = function(api, d, target, dist, color)
		if not api.Root(target) then
			return false
		end
		hold(d, dirTo(api, d, target), 1.2)
		Lib.Pose(d, "Power", 1.0)
		chaser(api, d, target, {
			Radius = 10, Speed = 12, Duration = 4.5, Color = color, Style = "Wind", Every = 0.3,
			Tick = function(p, at)
				local pr = api.Root(p)
				local v = pr and flat(at - pr.Position)
				if v and v.Magnitude > 3 then
					api.Knock(p, v.Unit * 18 + Vector3.new(0, 6, 0))
				elseif v then
					hit(api, d, p, 4)
					api.Knock(p, Vector3.new(0, 45, 0))
				end
			end,
		})
		return true
	end,
}

-- Velociraptor ---------------------------------------------------------------------------------------------

-- pack leader: a howl - the whole pack goes into a frenzy (faster, bites quicker) for a while
M.PackHowl = {
	Name = "PACK HOWL", Names = { Toy = "ALARM CLOCK HOWL", Candy = "SUGAR HOWL" },
	Color = RED, Cooldown = 28, Max = 60,
	When = function(api, d)
		if not d.Group then
			return false
		end
		local alive, first = 0, nil
		for _, o in d.Group do
			if not o.Dead then
				alive += 1
				first = first or o
			end
		end
		return alive >= 2 and first == d
	end,
	Run = function(api, d, target, dist, color)
		hold(d, dirTo(api, d, target), 1.1)
		Lib.Pose(d, "Power", 1.0)
		task.delay(0.35, function()
			if not api.Alive(d) then
				return
			end
			fx("CreatureBlast", d.Root.Position, { Kind = "Howl", Model = d.Model, Color = color })
			for _, o in d.Group do
				if not o.Dead and o.Model.Parent then
					o.Model:SetAttribute("FrenzyUntil", now() + 7)
				end
			end
		end)
		return true
	end,
}

-- a marked leap (it follows you, then locks) that pins you to the ground for a moment
M.PouncePin = {
	Name = "POUNCE PIN", Names = { Candy = "GUMMY POUNCE" },
	Color = RED, Cooldown = 9, Min = 9, Max = 26,
	Run = function(api, d, target, dist, color)
		local r = api.Root(target)
		if not r then
			return false
		end
		hop(api, d, Lib.Ground(api, r.Position), {
			Track = target, Lock = 0.38, Radius = 5, Windup = 0.55, Air = 0.45, Height = 7, Damage = 9, Color = color, Style = "Swipe", Sound = "ClawSlash",
			OnHit = function(p)
				api.Stun(p, 0.7)
			end,
		})
		return true
	end,
}

-- Toy Velociraptor: a jack-in-the-box springs up under you (its spot follows you, then locks), throwing you
-- in the air - and the raptor leaps out after you
M.JackInTheBox = {
	Name = "JACK-IN-THE-BOX", Color = TOYYELLOW, Cooldown = 12, Max = 40, Sound = "WindUp", KeepColor = true,
	Run = function(api, d, target, dist, color)
		local tr = follow(api, target, { Radius = 6, Duration = 1.4, Lock = 0.45, Color = color, Speed = 28 })
		if not tr then
			return false
		end
		hold(d, dirTo(api, d, target), 1.6)
		Lib.Pose(d, "Windup", 1.3)
		task.delay(1.4, function()
			if not api.Alive(d) then
				return
			end
			fx("BossJack", tr.Pos, {})
			sound(api, d, "Boing")
			strike(api, d, tr.Pos, 6, 10, 10, 75)
			task.wait(0.15)
			if api.Alive(d) then
				hop(api, d, tr.Pos, { Radius = 5, Windup = 0.15, Air = 0.45, Height = 10, Damage = 8, Color = color, Style = "Swipe", Sound = "ClawSlash" })
			end
		end)
		return true
	end,
}

-- Utahraptor ----------------------------------------------------------------------------------------------

-- three fast slashes stepping forward, the last one knocks you flying
M.ClawCombo = {
	Name = "CLAW COMBO", Names = { Pirate = "CUTLASS COMBO", Candy = "CANDY CLAWS" },
	Color = RED, Cooldown = 8, Max = 13, Sound = "ClawSlash",
	Run = function(api, d, target, dist, color)
		local dir = dirTo(api, d, target)
		if not dir then
			return false
		end
		hold(d, dir, 0.4 + 3 * 0.32 + 0.3)
		Lib.Pose(d, "Windup", 0.4)
		task.delay(0.4, function()
			for i = 1, 3 do
				if not api.Alive(d) then
					return
				end
				local aim = dirTo(api, d, target) or dir
				d.Orient.CFrame = CFrame.lookAt(Vector3.zero, aim)
				local step = d.Root.Position + aim * 4
				d.Align.Position = Vector3.new(step.X, api.GroundY(step.X, step.Z) + hip(d), step.Z)
				d.Align.MaxVelocity = 40
				attack(d, "Swipe")
				fx("CreatureSlash", d.Root.Position + aim * (size(d) * 0.5 + 2), { Direction = aim, Radius = 6, Color = color, Flip = i % 2 == 0 })
				cone(api, d, 10 + size(d) * 0.3, 110, aim, function(p, away)
					hit(api, d, p, 7)
					if i == 3 then
						api.Knock(p, away * 55 + Vector3.new(0, 22, 0))
					end
				end)
				task.wait(0.32)
			end
		end)
		return true
	end,
}

-- leaps over you to land BEHIND you (the circle at your back follows you, then locks), then slashes
M.FlankLeap = {
	Name = "FLANK LEAP", Names = { Toy = "SPRING FLIP" },
	Color = RED, Cooldown = 11, Min = 8, Max = 28,
	Run = function(api, d, target, dist, color)
		local r = api.Root(target)
		if not r then
			return false
		end
		local look = flat(r.CFrame.LookVector)
		local back = if look.Magnitude > 0.1 then -look.Unit else (dirTo(api, d, target) or Vector3.zAxis)
		hop(api, d, Lib.Ground(api, r.Position + back * 7), {
			Track = target, Offset = back * 7, Lock = 0.4, Radius = 6, Windup = 0.5, Air = 0.55, Height = 12, Damage = 10, Color = color, Style = "Swipe", Sound = "ClawSlash",
			After = function()
				local aim = dirTo(api, d, target)
				if aim then
					d.Orient.CFrame = CFrame.lookAt(Vector3.zero, aim)
					fx("CreatureSlash", d.Root.Position + aim * 4, { Direction = aim, Radius = 6, Color = color })
				end
			end,
		})
		return true
	end,
}

-- Gummy Utahraptor: cracks a licorice whip in a wide arc in front of it
M.LicoriceWhip = {
	Name = "LICORICE WHIP", Color = C(220, 40, 60), Cooldown = 9, Max = 18, Sound = "MeleeWhoosh", KeepColor = true,
	Run = function(api, d, target, dist, color)
		return beam(api, d, target, {
			Windup = 0.55, Duration = 0.4, Range = 20, Width = 3, Damage = 12, Color = color, Sweep = 150, Style = "Whip", Every = 1,
			OnHit = function(p)
				knockAway(api, p, d.Root.Position, 55, 25)
			end,
		})
	end,
}

-- Toy Utahraptor: five suction darts in quick succession - they sting and slow
M.DartVolley = {
	Name = "DART VOLLEY", Color = C(255, 140, 40), Cooldown = 10, Min = 8, Max = 45, Sound = "ToyClack", KeepColor = true,
	Run = function(api, d, target, dist, color)
		return shots(api, d, target, {
			Count = 5, Aim = 0.7, Interval = 0.22, Speed = 85, Range = 50, Radius = 2.5, Damage = 5, Style = "Dart", Color = color, Size = 1.2, Sound = "Throw",
			OnHit = function(p)
				Lib.Slow(api, p, 1.2, 0.7, color)
			end,
		})
	end,
}

-- Bone Buccaneer (Shipwreck Bay): rolls a lit powder keg at you - it blows up where the lane ends
M.PowderKeg = {
	Name = "POWDER KEG", Color = C(255, 150, 50), Cooldown = 13, Min = 8, Max = 50, Sound = "Hiss", KeepColor = true,
	Run = function(api, d, target, dist, color)
		local from = d.Root.Position
		local tr = follow(api, target, { Kind = "Line", From = from, Width = 6, Duration = 0.9, Lock = 0.35, Color = color, Over = 2, MinLength = 10, MaxLength = 50, Speed = 34 })
		if not tr then
			return false
		end
		hold(d, tr.Dir, 1.3)
		Lib.Pose(d, "Windup", 0.9)
		task.delay(0.9, function()
			if not api.Alive(d) then
				return
			end
			attack(d, "Swipe")
			local len = tr.Length
			telegraph("Circle", { Position = Lib.Ground(api, from + tr.Dir * len), Radius = 9, Duration = len / 36, Color = RED })
			roll(api, d, {
				From = from, Dirs = { tr.Dir }, Length = len, Width = 5, Speed = 36, Damage = 6, Style = "Keg", Color = color, Knock = 20, Up = 15,
				OnEnd = function(at)
					fx("CreatureImpact", at, { Radius = 9, Color = color, Style = "Boom", Sound = "Explosion" })
					api.Shake(at, 0.7, 90)
					strike(api, d, at, 9, 22, 60, 45)
				end,
			})
		end)
		return true
	end,
}

-- Shadowback Allosaurus -------------------------------------------------------------------------------------

-- melts into the shadows: a dark pool hunts you down (faster than you walk - sprint!), stops, and the
-- Shadowback bursts out of it jaws first
M.ShadowAmbush = {
	Name = "SHADOW AMBUSH", Names = { Candy = "CHOCOLATE AMBUSH" }, Color = SHADOW, Cooldown = 15, Min = 14, Max = 70, Sound = "Hiss", KeepColor = true,
	Run = function(api, d, target, dist, color)
		local candy = theme(d) == "Candy"
		return burrow(api, d, target, {
			Radius = 8, Time = 1.8, Lock = 0.5, Speed = 21, Damage = 30, Up = 55, Knock = 30,
			Color = if candy then CHOCOLATE else color, Style = if candy then "Chocolate" else "Shadow",
			After = if candy then function(at)
				Lib.Patch(api, d, at, 8, 3, 0, CHOCOLATE, "Goo", 0.5)
			end else nil,
		})
	end,
}

-- a sudden lunge with its jaws open. Dodge it and it stumbles.
M.JawLunge = {
	Name = "JAW LUNGE", Names = { Toy = "CHOMPER LUNGE" }, Color = RED, Cooldown = 9, Min = 12, Max = 40, Sound = "DinoBite",
	Run = function(api, d, target, dist, color)
		return rush(api, d, target, { Windup = 0.8, Speed = 85, Width = 10, Damage = 36, Knock = 55, Up = 25, Over = 6, Max = 45, Dizzy = 2, Color = color, Style = "Bite", Stop = true })
	end,
}

-- Gummy Shadowback: gumdrops slam down in a ring round you, caging you in - then it lunges into the cage
M.GumdropCage = {
	Name = "GUMDROP CAGE", Color = C(255, 90, 150), Cooldown = 15, Min = 10, Max = 50, Sound = "GummyPop", KeepColor = true,
	Run = function(api, d, target, dist, color)
		local tr = follow(api, target, { Radius = 10, Duration = 1.1, Lock = 0.45, Color = color, Speed = 30 })
		if not tr then
			return false
		end
		hold(d, dirTo(api, d, target), 1.2)
		Lib.Pose(d, "Power", 1.0)
		task.delay(1.1, function()
			if not api.Alive(d) then
				return
			end
			local c = tr.Pos
			for i = 1, 10 do
				local a = i / 10 * math.pi * 2
				Lib.SpikeBurst(Lib.Ground(api, c + Vector3.new(math.cos(a), 0, math.sin(a)) * 10), 4, "Candy")
			end
			sound(api, d, "GummyPop")
			for _, p in Lib.PlayersNear(api, d, c, 12.5) do
				local pr = api.Root(p)
				local off = pr and flat(pr.Position - c)
				if off and off.Magnitude > 7.5 then
					-- standing on the bars: bounced back in
					hit(api, d, p, 8)
					api.Knock(p, -off.Unit * 30 + Vector3.new(0, 20, 0))
				end
				Lib.Slow(api, p, 1.6, 0.5, color)
			end
			task.wait(0.35)
			if api.Alive(d) then
				rush(api, d, target, { Windup = 0.55, Speed = 80, Width = 9, Damage = 26, Knock = 55, Up = 25, Over = 6, Max = 50, Dizzy = 1.5, Color = color, Style = "Bite", Stop = true })
			end
		end)
		return true
	end,
}

-- Toy Shadowback: giant toy blocks drop on you (they follow you, then lock) and stay a while as walls
M.BlockDrop = {
	Name = "BLOCK DROP", Color = TOYYELLOW, Cooldown = 15, Max = 70, Sound = "ToyClack", KeepColor = true,
	Run = function(api, d, target, dist, color)
		if not api.Root(target) then
			return false
		end
		hold(d, dirTo(api, d, target), 1.3)
		Lib.Pose(d, "Power", 1.2)
		Lib.Quiet(Lib.ToyBlocks, api, d, 2, target)
		return true
	end,
}

-- Glowjaw Spinosaurus ----------------------------------------------------------------------------------------

-- its lure flashes - a glowing whirl drags you towards its jaws
M.LureFlash = {
	Name = "LURE FLASH", Color = GLOW, Cooldown = 15, Max = 40, Sound = "Sparkle", KeepColor = true,
	Run = function(api, d, target, dist, color)
		local dir = dirTo(api, d, target) or flat(d.Root.CFrame.LookVector).Unit
		hold(d, dir, 3.2)
		Lib.Pose(d, "Power", 0.8)
		fx("CreatureBlast", d.Root.Position, { Kind = "Lure", Model = d.Model, Color = color })
		local center = Lib.Ground(api, d.Root.Position + dir * (size(d) * 0.45))
		Lib.Quiet(Lib.Vortex, api, d, center, 30, 2.2, 26, 22, color, 0.8)
		return true
	end,
}

-- a glowing beam out of its jaws that sweeps across in front of it
M.GlowBeam = {
	Name = "GLOW BEAM", Names = { Ice = "BLIZZARD BEAM" }, Color = GLOW, Cooldown = 13, Min = 8, Max = 40, Sound = "BeamHum",
	Run = function(api, d, target, dist, color)
		return beam(api, d, target, { Windup = 0.9, Duration = 1.3, Range = 42, Width = 5, Damage = 9, Color = color, Sweep = 80, Style = "Glow" })
	end,
}

-- a tail slap that sends waves rolling at you
M.TailSplash = {
	Name = "TAIL SPLASH", Color = WATER, Cooldown = 12, Max = 45, Sound = "Splash",
	Run = function(api, d, target, dist, color)
		local dir = dirTo(api, d, target)
		if not dir then
			return false
		end
		hold(d, dir, 1.4)
		d.Model:SetAttribute("SweepAt", now())
		Lib.Quiet(Lib.Rollers, api, d, { Dirs = fanDirs(dir, 3, 22), Length = 45, Width = 9, Speed = 42, Damage = 16, Style = "Wave", Color = color })
		return true
	end,
}

-- Woolly Glowjaw: icebergs burst out of the snow one after another in a line that steers after you
M.IcebergBreach = {
	Name = "ICEBERG BREACH", Color = ICE, Cooldown = 14, Min = 8, Max = 60, Sound = "IceCrack", KeepColor = true,
	Run = function(api, d, target, dist, color)
		local dir = dirTo(api, d, target)
		if not dir then
			return false
		end
		hold(d, dir, 1.0)
		d.Model:SetAttribute("StompAt", now())
		Lib.Pose(d, "Power", 0.9)
		local first = Lib.Ground(api, d.Root.Position + dir * (size(d) * 0.5 + 3))
		telegraph("Circle", { Position = first, Radius = 5, Duration = 0.7, Color = color })
		task.delay(0.7, function()
			local pos = first
			local cur = dir
			local hits = {}
			for _ = 1, 14 do
				if not api.Alive(d) then
					return
				end
				local r = api.Root(target)
				local v = r and flat(r.Position - pos)
				if v and v.Magnitude > 1 then
					cur = turnToward(cur, v.Unit, math.rad(16))
				end
				pos = Lib.Ground(api, pos + cur * 4.5)
				Lib.SpikeBurst(pos, 3.5, "Ice")
				for _, p in Lib.PlayersNear(api, d, pos, 4) do
					if not hits[p] then
						hits[p] = true
						hit(api, d, p, 16)
						api.Knock(p, cur * 15 + Vector3.new(0, 60, 0))
					end
				end
				task.wait(0.11)
			end
		end)
		return true
	end,
}

-- Therizinosaurus ------------------------------------------------------------------------------------------

-- three long scythe-claw slashes fanned out in front (stand between the lanes!)
M.ScytheSlash = {
	Name = "SCYTHE SLASH", Names = { Toy = "SCISSOR SNIP" }, Color = RED, Cooldown = 8, Max = 24, Sound = "ClawSlash",
	Run = function(api, d, target, dist, color)
		local dir = dirTo(api, d, target)
		if not dir then
			return false
		end
		local from = Lib.Ground(api, d.Root.Position)
		local lanes = fanDirs(dir, 3, 28)
		for _, l in lanes do
			telegraph("Line", { Position = from, Direction = l, Length = 26, Width = 5, Duration = 0.8, Color = color })
		end
		hold(d, dir, 1.3)
		Lib.Pose(d, "Windup", 0.8)
		task.delay(0.8, function()
			if not api.Alive(d) then
				return
			end
			attack(d, "Swipe")
			for i, l in lanes do
				fx("CreatureSlash", from + l * 12 + Vector3.new(0, 3, 0), { Direction = l, Radius = 12, Color = color, Flip = i == 2 })
			end
			for _, p in Lib.PlayersNear(api, d, from, 27) do
				local pr = api.Root(p)
				if pr then
					for _, l in lanes do
						if laneDist(pr.Position, from, l, 26) < 3.5 then
							hit(api, d, p, 20)
							api.Knock(p, l * 50 + Vector3.new(0, 15, 0))
							break
						end
					end
				end
			end
		end)
		return true
	end,
}

-- flings its huge claws like boomerangs: out at you and back again
M.ClawBoomerang = {
	Name = "CLAW BOOMERANG", Color = RED, Cooldown = 12, Min = 8, Max = 45, Sound = "Whirr",
	Run = function(api, d, target, dist, color)
		return shots(api, d, target, { Count = 2, Aim = 0.8, Interval = 0.55, Speed = 50, Range = 40, Radius = 3.5, Damage = 14, Style = "Blade", Color = color, Size = 4, Return = true, Lane = 4, Sound = "Whirr" })
	end,
}

-- Toy Therizinosaurus: winds itself up and spins like a top, wandering after you with its claws out
M.SpinningTop = {
	Name = "SPINNING TOP", Color = TOYBLUE, Cooldown = 14, Max = 30, Sound = "WindUp", KeepColor = true,
	Run = function(api, d, target, dist, color)
		hold(d, nil, 4.2)
		local token = d.HoldToken
		telegraph("Circle", { Position = Lib.Ground(api, d.Root.Position), Radius = 13, Duration = 0.8, Color = color })
		task.delay(0.8, function()
			if not api.Alive(d) or d.HoldToken ~= token then
				return
			end
			sound(api, d, "Whirr")
			Lib.Pose(d, "Spin", 2.6)
			d.Model:SetAttribute("SpinUntil", now() + 2.6)
			local t0 = os.clock()
			local lastHit = {}
			while os.clock() - t0 < 2.6 and api.Alive(d) do
				local r = api.Root(target)
				if r then
					local v = flat(r.Position - d.Root.Position)
					if v.Magnitude > 2 then
						local step = d.Root.Position + v.Unit * math.min(v.Magnitude, 4)
						if not (api.Safe and api.Safe(step)) then
							d.Align.Position = Vector3.new(step.X, api.GroundY(step.X, step.Z) + hip(d), step.Z)
							d.Align.MaxVelocity = 13
						end
					end
				end
				d.Model:SetAttribute("SweepAt", now())
				for _, p in Lib.PlayersNear(api, d, d.Root.Position, 12) do
					if os.clock() - (lastHit[p] or 0) > 0.5 then
						lastHit[p] = os.clock()
						hit(api, d, p, 10)
						knockAway(api, p, d.Root.Position, 45, 20)
					end
				end
				task.wait(0.1)
			end
			d.Align.Position = d.Root.Position
			-- spun itself silly: free shots!
			if api.Alive(d) then
				dizzy(api, d, 1.5)
			end
			release(d, token)
		end)
		return true
	end,
}

-- Gigantopithecus (Shipwreck Bay): beats the ground - shockwaves to jump
M.GroundPound = {
	Name = "GROUND POUND", Color = C(190, 130, 70), Cooldown = 12, Max = 30, Sound = "BigThud",
	Run = function(api, d, target, dist, color)
		hold(d, dirTo(api, d, target), 2.6)
		Lib.Quiet(Lib.ShockRings, api, d, 2, 36, 14, color)
		return true
	end,
}

-- Gigantopithecus: hurls cannonballs it found in the wreck (they follow you until it throws)
M.CannonballToss = {
	Name = "CANNONBALL TOSS", Color = C(255, 170, 70), Cooldown = 11, Min = 14, Max = 60, Sound = "CannonBoom",
	Run = function(api, d, target, dist, color)
		return lob(api, d, target, { Extra = 1, Spread = 10, Radius = 7, Delay = 1.5, Fly = 0.6, Damage = 18, Color = color, Projectile = "Cannonball" })
	end,
}

-- Ashborn Carnotaurus -------------------------------------------------------------------------------------

-- a charge that leaves a trail of fire behind it
M.BlazingCharge = {
	Name = "BLAZING CHARGE", Color = FIRE, Cooldown = 12, Min = 14, Max = 70, Sound = "FireBreath", KeepColor = true,
	Run = function(api, d, target, dist, color)
		return rush(api, d, target, {
			Windup = 0.9, Speed = 78, Width = 11, Damage = 30, Knock = 70, Up = 35, Over = 18, Max = 70, Dizzy = 2, Color = color,
			Trail = function(pos)
				Lib.Patch(api, d, pos, 6, 3, 10, FIRE)
			end,
		})
	end,
}

-- stamps the ground: lava geysers erupt under you one after another, each one hunting you down
M.MagmaSteps = {
	Name = "MAGMA STEPS", Color = FIRE, Cooldown = 14, Max = 60, Sound = "Sizzle", KeepColor = true,
	Run = function(api, d, target, dist, color)
		if not api.Root(target) then
			return false
		end
		hold(d, dirTo(api, d, target), 1.1)
		d.Model:SetAttribute("StompAt", now())
		Lib.Pose(d, "Power", 1.0)
		chain(api, d, target, {
			Count = 4, Interval = 0.55, Radius = 6, Duration = 1.0, Lock = 0.42, Color = color, Speed = 30,
			Land = function(at)
				fx("BossGeyser", at, { Radius = 6, Style = "Lava", Color = color })
				api.Shake(at, 0.35, 60)
				strike(api, d, at, 6, 16, 10, 60)
				Lib.Patch(api, d, at, 5, 2.5, 8, color, "Lava")
			end,
		})
		return true
	end,
}

-- Deinosuchus -------------------------------------------------------------------------------------------

-- a lunge that grabs you and rolls - you're stuck until it lets go
M.DeathRoll = {
	Name = "DEATH ROLL", Color = RED, Cooldown = 13, Max = 22, Sound = "DinoBite",
	Run = function(api, d, target, dist, color)
		return rush(api, d, target, {
			Windup = 0.7, Speed = 70, Width = 8, Damage = 12, Knock = 0, Up = 0, Over = 4, Max = 28, Color = color, Style = "Bite", Stop = true,
			OnHit = function(p)
				api.Stun(p, 1.6)
				task.defer(function()
					hold(d, nil, 1.7)
					Lib.Pose(d, "BiteShake", 1.6)
					for _ = 1, 3 do
						task.wait(0.5)
						if not api.Alive(d) or not api.Valid(p, d) then
							return
						end
						local pr = api.Root(p)
						if pr then
							fx("CreatureSplat", pr.Position, { Color = WATER, Water = true })
						end
						hit(api, d, p, 9)
					end
				end)
			end,
		})
	end,
}

-- slips under the mud: a ripple races after you, stops, and the jaws burst up under you
M.Submerge = {
	Name = "SUBMERGE", Names = { Pirate = "LAND SHARK" }, Color = WATER, Cooldown = 14, Min = 12, Max = 60, Sound = "Splash",
	Run = function(api, d, target, dist, color)
		return burrow(api, d, target, { Radius = 7.5, Time = 1.9, Lock = 0.5, Speed = 19, Damage = 26, Up = 60, Knock = 25, Color = color, Style = "Water" })
	end,
}

-- Woolly Deinosuchus: swims under the ice after you, then smashes up through it - freezing you
M.UnderIce = {
	Name = "UNDER THE ICE", Color = ICE, Cooldown = 14, Min = 12, Max = 60, Sound = "IceCrack", KeepColor = true,
	Run = function(api, d, target, dist, color)
		return burrow(api, d, target, {
			Radius = 8, Time = 1.8, Lock = 0.5, Speed = 19, Damage = 22, Up = 55, Knock = 20, Color = color, Style = "Ice",
			OnHit = function(p)
				Lib.Freeze(api, p, 1.0)
			end,
			After = function(at)
				for i = 1, 6 do
					local a = i / 6 * math.pi * 2
					Lib.SpikeBurst(Lib.Ground(api, at + Vector3.new(math.cos(a), 0, math.sin(a)) * 8), 3, "Ice")
				end
			end,
		})
	end,
}

-- Megalodon (Shipwreck Bay): a feeding frenzy - three snapping lunges in a row
M.SharkFrenzy = {
	Name = "FEEDING FRENZY", Color = RED, Cooldown = 13, Min = 8, Max = 40, Sound = "DinoBite", KeepColor = true,
	Run = function(api, d, target, dist, color)
		local function go(n: number): boolean
			return rush(api, d, target, {
				Windup = if n == 1 then 0.7 else 0.42, Speed = 80, Width = 8, Damage = 12, Knock = 30, Up = 15, Over = 6, Max = 35, Color = color, Style = "Bite", Stop = true,
				Dizzy = if n == 3 then 1.5 else nil,
				Done = function()
					if n < 3 then
						task.delay(0.15, function()
							if api.Alive(d) then
								go(n + 1)
							end
						end)
					end
				end,
			})
		end
		return go(1)
	end,
}

-- Mire Wraith ------------------------------------------------------------------------------------------

-- will-o'-wisps circle it, then fly at you one by one
M.WispSwarm = {
	Name = "WISP SWARM", Color = GHOST, Cooldown = 13, Min = 8, Max = 50, Sound = "Sparkle", KeepColor = true,
	Run = function(api, d, target, dist, color)
		if not api.Root(target) then
			return false
		end
		fx("CreatureOrbit", d.Root.Position, { Model = d.Model, Count = 4, Radius = 4.5, Release = 1.0, Every = 0.3, Color = color })
		return shots(api, d, target, {
			Count = 4, Aim = 1.0, Interval = 0.3, Speed = 55, Range = 50, Radius = 3, Damage = 7, Style = "Wisp", Color = color, Size = 1.6, Sound = "ElectricZap",
			OnHit = function(p)
				Lib.Blind(api, p, 0.8, color)
			end,
		})
	end,
}

-- fades away and strikes from behind
M.FadeStrike = {
	Name = "FADE STRIKE", Color = GHOST, Cooldown = 12, Min = 14, Max = 45, Sound = "Hiss", KeepColor = true,
	Run = function(api, d, target, dist, color)
		Lib.Quiet(Lib.GhostStep, api, d, target, 14, color)
		return true
	end,
}

-- Gummy Wraith: a cotton-candy cloud drifts after you - inside it you can't see and it stings
M.CottonCloud = {
	Name = "COTTON CANDY CLOUD", Color = C(255, 170, 220), Cooldown = 16, Max = 60, Sound = "Fizz", KeepColor = true,
	Run = function(api, d, target, dist, color)
		if not api.Root(target) then
			return false
		end
		hold(d, dirTo(api, d, target), 1)
		Lib.Pose(d, "Power", 0.9)
		chaser(api, d, target, {
			Radius = 9, Speed = 11, Duration = 5, Color = color, Style = "Cloud",
			Tick = function(p)
				hit(api, d, p, 3)
				Lib.Blind(api, p, 0.7, color)
				Lib.Slow(api, p, 0.6, 0.7, color)
			end,
		})
		return true
	end,
}

-- Woolly Wraith: an icy tether locks onto you - still in range when it ends and you freeze solid. Run!
M.SoulFreeze = {
	Name = "SOUL FREEZE", Color = C(170, 220, 255), Cooldown = 15, Max = 34, Sound = "Freeze", KeepColor = true,
	Run = function(api, d, target, dist, color)
		if not api.Root(target) then
			return false
		end
		hold(d, dirTo(api, d, target), 2.4)
		Lib.Pose(d, "Power", 2.2)
		fx("CreatureBeam", d.Root.Position, { Model = d.Model, Tether = true, Follow = target.Character, Duration = 2.1, Range = 40, Color = color, Width = 0.8, Style = "Tether" })
		fx("CreatureMove", d.Root.Position, { Model = d.Model, Name = "RUN! GET OUT OF RANGE!", Color = color, To = target, NoVoice = true })
		task.spawn(function()
			local t0 = os.clock()
			local lastTick = 0
			while os.clock() - t0 < 2.1 do
				if not api.Alive(d) then
					return
				end
				local r = api.Root(target)
				if not r or (r.Position - d.Root.Position).Magnitude > 40 then
					return -- broke free
				end
				if os.clock() - lastTick > 0.5 then
					lastTick = os.clock()
					hit(api, d, target, 2)
				end
				task.wait(0.1)
			end
			if api.Alive(d) and api.Root(target) then
				Lib.Freeze(api, target, 1.6)
				hit(api, d, target, 10)
				sound(api, d, "Shatter")
			end
		end)
		return true
	end,
}

-- v135 biome creatures ------------------------------------------------------------------------------------
-- (not dinosaurs: Config.Dinos Creature = true; they never get a biome theme, so their own colours always show)

-- Glyptodon: tucks into its shell and bowls along a lane (it follows you, then locks) like a boulder
M.RollOut = {
	Name = "ROLL OUT", Color = C(230, 190, 120), Cooldown = 10, Min = 10, Max = 55, Sound = "ShellClack",
	Run = function(api, d, target, dist, color)
		local ok = rush(api, d, target, { Windup = 1.0, Speed = 72, Width = 11, Damage = 24, Knock = 80, Up = 40, Over = 16, Max = 60, Dizzy = 2.5, Color = color })
		if ok then
			-- the roll pose replaces the charge pose once it sets off
			task.delay(1.0, function()
				if api.Alive(d) then
					Lib.Pose(d, "Roll", 1.0)
					sound(api, d, "RockRoll")
				end
			end)
		end
		return ok
	end,
}

-- Glyptodon: hurt, it pulls everything into its shell (shots barely scratch it for a few seconds)
M.ShellHide = {
	Name = "SHELL HIDE!", Color = C(240, 220, 170), Cooldown = 20, Sound = "ShellClack",
	When = function(api, d)
		return hurtRecently(d, 1.5) and hurtBelow(d, 0.7)
	end,
	Run = function(api, d, target, dist, color)
		hold(d, nil, 4)
		Lib.Pose(d, "Windup", 3.8)
		Lib.Shell(d, 4, 0.75, color)
		return true
	end,
}

-- Glyptodon: thumps its spiked tail club - shockwaves to jump
M.ClubThump = {
	Name = "CLUB THUMP", Color = C(220, 160, 90), Cooldown = 13, Max = 30, Sound = "TailWhack",
	Run = function(api, d, target, dist, color)
		hold(d, dirTo(api, d, target), 2.2)
		d.Model:SetAttribute("SweepAt", now())
		Lib.Quiet(Lib.ShockRings, api, d, 1, 28, 14, color)
		return true
	end,
}

-- Smilodon: melts into the ferns (see-through) and prowls closer... then pounces out of nowhere
M.Prowl = {
	Name = "PROWL", Color = FERN, Cooldown = 15, Min = 10, Max = 45, Sound = "TigerPurr",
	Run = function(api, d, target, dist, color)
		fx("CreatureImpact", Lib.Ground(api, d.Root.Position), { Radius = 5, Color = color, Leaves = true })
		d.Model:SetAttribute("VanishUntil", now() + 2.4)
		task.delay(1.9, function()
			if not api.Alive(d) or d.Scripted then
				return
			end
			local r = api.Root(target)
			if not r or (r.Position - d.Root.Position).Magnitude > 45 then
				d.Model:SetAttribute("VanishUntil", nil)
				return
			end
			hop(api, d, Lib.Ground(api, r.Position), {
				Track = target, Lock = 0.4, Radius = 6, Windup = 0.4, Air = 0.5, Height = 10, Damage = 20, Color = RED, Style = "Swipe", Sound = "ClawSlash",
				OnHit = function(p)
					api.Stun(p, 0.8)
				end,
				After = function()
					d.Model:SetAttribute("VanishUntil", nil)
				end,
			})
		end)
		return true
	end,
}

-- Smilodon: a blur of a dash right through you, sabres first - it leaves you bleeding
M.SabreRend = {
	Name = "SABRE REND", Color = RED, Cooldown = 9, Min = 8, Max = 30, Sound = "ClawSlash",
	Run = function(api, d, target, dist, color)
		return rush(api, d, target, {
			Windup = 0.6, Speed = 95, Width = 7, Damage = 16, Knock = 25, Up = 15, Over = 10, Max = 34, Color = color, Style = "Swipe",
			OnHit = function(p)
				local pr = api.Root(p)
				if pr then
					fx("CreatureSlash", pr.Position, { Direction = flat(d.Root.CFrame.LookVector), Radius = 6, Color = color })
					fx("CreatureSlash", pr.Position, { Direction = flat(d.Root.CFrame.RightVector), Radius = 6, Color = color, Flip = true })
				end
				task.spawn(function()
					for _ = 1, 3 do
						task.wait(0.6)
						if not api.Valid(p, d) then
							return
						end
						hit(api, d, p, 3)
						local q = api.Root(p)
						if q then
							fx("CreatureSplat", q.Position, { Radius = 1.5, Color = C(200, 30, 30) })
						end
					end
				end)
			end,
		})
	end,
}

-- Gummy Bear: jumps high and lands belly first (the spot follows you, then locks) - a big wobbly splat
M.BellyFlop = {
	Name = "BELLY FLOP", Color = PINK, Cooldown = 10, Max = 34,
	Run = function(api, d, target, dist, color)
		local r = api.Root(target)
		if not r then
			return false
		end
		hop(api, d, Lib.Ground(api, r.Position), {
			Track = target, Lock = 0.5, Speed = 28,
			Radius = 10, Windup = 0.7, Air = 0.75, Height = 16, Damage = 20, Color = color, Knock = 45, Up = 35, Style = "Headbutt", Sound = "GummySquish",
			After = function()
				local at = Lib.Ground(api, d.Root.Position)
				api.Shake(at, 0.5, 90)
				Lib.Patch(api, d, at, 9, 4, 0, color, "Goo", 0.5)
			end,
		})
		return true
	end,
}

-- Gummy Bear: lobs gumdrops that splat into sticky puddles
M.GumdropToss = {
	Name = "GUMDROP TOSS", Color = PINK, Cooldown = 12, Min = 12, Max = 50, Sound = "Throw",
	Run = function(api, d, target, dist, color)
		return lob(api, d, target, {
			Extra = 2, Spread = 12, Radius = 5.5, Delay = 1.5, Fly = 0.6, Damage = 12, Color = color, Projectile = "Gumdrop", Blast = "CreatureSplat",
			OnBlast = function(s)
				Lib.Patch(api, d, s, 5, 3, 0, color, "Goo", 0.55)
			end,
		})
	end,
}

-- Gummy Bear: badly hurt, it wobbles and splits - two little gummy bears pop off and join the fight
M.GummySplit = {
	Name = "GUMMY SPLIT!", Color = PINK, Cooldown = 999, Sound = "GummyPop",
	When = function(api, d)
		return not d.Split and hurtBelow(d, 0.5)
	end,
	Run = function(api, d, target, dist, color)
		d.Split = true
		hold(d, nil, 1.0)
		Lib.Pose(d, "Power", 0.8)
		for i = 1, 2 do
			task.delay(0.5 + i * 0.15, function()
				if not api.Alive(d) then
					return
				end
				local side = flat(d.Root.CFrame.RightVector)
				local pos = d.Root.Position + (if side.Magnitude > 0.1 then side.Unit else Vector3.xAxis) * (if i == 1 then 9 else -9)
				local m = api.Spawn("GummyBear", pos, { Size = 4.5, TargetPlayer = target, Enraged = true })
				if m then
					m:SetAttribute("Minion", true) -- no reward for split-offs (no farming)
					m:SetAttribute("Health", 110)
					m:SetAttribute("MaxHealth", 110)
					m:SetAttribute("DisplayName", "Mini Gummy Bear")
					fx("CreatureSplat", Lib.Ground(api, pos), { Radius = 5, Color = color })
					fx("CreatureSound", pos, { Sound = "GummyPop" })
					task.delay(30, function()
						if m.Parent then
							api.Despawn(m)
						end
					end)
				end
			end)
		end
		return true
	end,
}

-- Jelly Bat: a screech you can see - rings that leave you dizzy and seeing purple
M.SonicScreech = {
	Name = "SONIC SCREECH", Color = GRAPE, Cooldown = 12, Max = 45, Sound = "WindRush",
	Run = function(api, d, target, dist, color)
		local dir = dirTo(api, d, target)
		if not dir then
			return false
		end
		local from = Lib.Ground(api, d.Root.Position)
		hold(d, dir, 1.1)
		Lib.Pose(d, "Power", 0.9)
		telegraph("Line", { Position = from, Direction = dir, Length = 34, Width = 18, Duration = 0.75, Color = color })
		task.delay(0.75, function()
			if not api.Alive(d) then
				return
			end
			fx("CreatureBlast", d.Root.Position, { Kind = "Screech", Model = d.Model, Direction = dir, Range = 34, Color = color })
			for _, p in Lib.PlayersNear(api, d, from, 35) do
				local pr = api.Root(p)
				if pr and laneDist(pr.Position, from, dir, 34) < 9 then
					hit(api, d, p, 5)
					api.Stun(p, 0.6)
					Lib.Blind(api, p, 1.3, color)
				end
			end
		end)
		return true
	end,
}

-- Jelly Bat: a low bombing run along a lane (it follows you, then locks), raining sticky jelly - every
-- blob that hits drinks a bit of your health back into the bat
M.JellyRain = {
	Name = "JELLY RAIN", Color = C(255, 90, 160), Cooldown = 11, Max = 70, Sound = "Fizz",
	Run = function(api, d, target, dist, color)
		local from = d.Root.Position
		local tr = follow(api, target, { Kind = "Line", From = from, Width = 9, Duration = 1.0, Lock = 0.35, Color = color, Over = 18, MinLength = 30, MaxLength = 60, Speed = 32 })
		if not tr then
			return false
		end
		hold(d, tr.Dir, 2.8)
		local token = d.HoldToken
		task.delay(1.0, function()
			if not api.Alive(d) or d.HoldToken ~= token then
				return
			end
			local start = Lib.Ground(api, from)
			local dir, len = tr.Dir, tr.Length
			Lib.Pose(d, "Dive", 1.2)
			sound(api, d, "WingFlap")
			local hits = {}
			local t0 = os.clock()
			local lastDrop = 0
			local dur = len / 45
			while os.clock() - t0 < dur and api.Alive(d) do
				local k = (os.clock() - t0) / dur
				local g = Lib.Ground(api, start + dir * len * k)
				d.Align.Position = g + Vector3.new(0, 9, 0)
				d.Align.MaxVelocity = 70
				d.Orient.CFrame = CFrame.lookAt(Vector3.zero, dir)
				if os.clock() - lastDrop > 0.16 then
					lastDrop = os.clock()
					fx("CreatureSplat", g, { Radius = 4, Color = color })
					for _, p in Lib.PlayersNear(api, d, g, 5) do
						if not hits[p] then
							hits[p] = true
							hit(api, d, p, 10)
							heal(d, 15)
							Lib.Slow(api, p, 1.5, 0.55, color)
						end
					end
				end
				task.wait(0.03)
			end
			d.Align.Position = d.Root.Position + Vector3.new(0, 20, 0)
			d.Align.MaxVelocity = 50
			task.wait(0.4)
			release(d, token)
		end)
		return true
	end,
}

-- Squeaky Toad: BOING - a huge bounce from far away onto a marked spot (it follows you, then locks)
M.BoingHop = {
	Name = "BOING!", Color = C(255, 210, 60), Cooldown = 8, Min = 10, Max = 45,
	Run = function(api, d, target, dist, color)
		local r = api.Root(target)
		if not r then
			return false
		end
		hop(api, d, Lib.Ground(api, r.Position), {
			Track = target, Lock = 0.5, Radius = 8, Windup = 0.55, Air = 0.8, Height = 20, Damage = 14, Color = color, Up = 55, Knock = 20, Style = "Headbutt", Sound = "BigThud",
		})
		sound(api, d, "Boing", 0.5) -- the spring goes as it leaves the ground
		return true
	end,
}

-- Squeaky Toad: a long sticky tongue shoots down a lane (it follows you, then locks) and yanks you in
M.TongueYank = {
	Name = "TONGUE YANK", Color = PINK, Cooldown = 10, Min = 8, Max = 30, Sound = "Spit",
	Run = function(api, d, target, dist, color)
		local from = Lib.Ground(api, d.Root.Position)
		local tr = follow(api, target, { Kind = "Line", From = from, Width = 5, Duration = 0.7, Lock = 0.28, Color = color, Over = 4, MinLength = 12, MaxLength = 32, Speed = 40 })
		if not tr then
			return false
		end
		hold(d, tr.Dir, 1.4)
		Lib.Pose(d, "Windup", 0.7)
		task.delay(0.7, function()
			if not api.Alive(d) then
				return
			end
			local dir, len = tr.Dir, tr.Length
			d.Orient.CFrame = CFrame.lookAt(Vector3.zero, dir)
			attack(d, "Bite")
			local p, along = firstInLane(api, d, from, dir, len, 3)
			fx("CreatureBlast", d.Root.Position, { Kind = "Tongue", Model = d.Model, Direction = dir, Range = if p then along else len, Color = color })
			if p then
				hit(api, d, p, 8)
				api.Stun(p, 0.6)
				local pr = api.Root(p)
				local pull = pr and flat(d.Root.Position - pr.Position)
				if pull and pull.Magnitude > 4 then
					api.Knock(p, pull.Unit * math.clamp(pull.Magnitude * 2.4, 30, 85) + Vector3.new(0, 24, 0))
				end
			end
		end)
		return true
	end,
}

-- Tin Robot: a rack of toy rockets on warning circles (they follow you until launch)
M.RocketVolley = {
	Name = "ROCKET VOLLEY", Color = TOYRED, Cooldown = 12, Min = 10, Max = 70, Sound = "RocketLaunch",
	Run = function(api, d, target, dist, color)
		return lob(api, d, target, { Extra = 3, Spread = 14, Radius = 6, Delay = 1.6, Fly = 0.6, Damage = 14, Color = color, Projectile = "Rocket", High = 0.7 })
	end,
}

-- Tin Robot: its eyes glow, then a laser beam that turns after you (a bit slower than you can strafe)
M.LaserEyes = {
	Name = "LASER EYES", Color = C(255, 50, 50), Cooldown = 12, Min = 8, Max = 60, Sound = "RobotBeep",
	Run = function(api, d, target, dist, color)
		return beam(api, d, target, { Windup = 0.85, Duration = 1.7, Range = 58, Width = 3, Damage = 8, Color = color, AimSpeed = 42, Style = "Laser" })
	end,
}

-- Tin Robot: scatters wind-up spring traps round you - step near one and it pops
M.SpringTraps = {
	Name = "SPRING TRAPS", Color = TOYYELLOW, Cooldown = 15, Max = 45, Sound = "WindUp",
	Run = function(api, d, target, dist, color)
		local r = api.Root(target)
		if not r then
			return false
		end
		hold(d, dirTo(api, d, target), 1.0)
		Lib.Pose(d, "Power", 0.9)
		local c = r.Position + flat(r.AssemblyLinearVelocity) * 0.5 -- (round where you're heading)
		for i = 1, 3 do
			local a = (i / 3) * math.pi * 2 + rng:NextNumber(0, 1)
			local spot = Lib.Ground(api, c + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(5, 9))
			local life = 6
			telegraph("Circle", { Position = spot, Radius = 5, Duration = life, Color = color })
			task.spawn(function()
				task.wait(0.7)
				local t0 = os.clock()
				while os.clock() - t0 < life - 0.7 do
					if not api.Alive(d) then
						return
					end
					if #Lib.PlayersNear(api, d, spot, 4.5) > 0 then
						break
					end
					task.wait(0.1)
				end
				fx("BossJack", spot, {})
				strike(api, d, spot, 5.5, 16, 15, 70)
			end)
		end
		sound(api, d, "ToyClack")
		return true
	end,
}

-- Woolly Rhino: a charge (the lane follows you, then locks) that ploughs a trail of slippery ice behind it
M.SnowPlow = {
	Name = "SNOW PLOW", Color = ICE, Cooldown = 11, Min = 12, Max = 70, Sound = "SnowThump",
	Run = function(api, d, target, dist, color)
		return rush(api, d, target, {
			Windup = 1.0, Speed = 66, Width = 12, Damage = 26, Knock = 80, Up = 40, Over = 18, Max = 70, Dizzy = 3, Color = color,
			Trail = function(pos)
				Lib.Patch(api, d, pos, 6, 4, 0, color, "Ice", 0.55)
			end,
			OnHit = function(p)
				Lib.Slow(api, p, 2, 0.6, color)
			end,
		})
	end,
}

-- Woolly Rhino: scoops up snow on its horn and flings three snowballs rolling at you
M.HornFling = {
	Name = "HORN FLING", Color = SNOW, Cooldown = 12, Max = 45, Sound = "SnowThump",
	Run = function(api, d, target, dist, color)
		local dir = dirTo(api, d, target)
		if not dir then
			return false
		end
		hold(d, dir, 1.4)
		attack(d, "Headbutt")
		Lib.Quiet(Lib.Rollers, api, d, {
			Dirs = fanDirs(dir, 3, 20), Length = 45, Width = 7, Speed = 40, Damage = 14, Style = "Snowball", Color = color,
			OnHit = function(p)
				Lib.Slow(api, p, 2, 0.6, ICE)
			end,
		})
		return true
	end,
}

-- Yeti: hurls one GIANT snowball at you (it follows you until the throw) - it bursts into three that roll on
M.GiantSnowball = {
	Name = "GIANT SNOWBALL", Color = SNOW, Cooldown = 12, Min = 10, Max = 60, Sound = "SnowThump",
	Run = function(api, d, target, dist, color)
		return lob(api, d, target, {
			Radius = 9, Delay = 1.6, Fly = 0.65, Damage = 18, Color = color, Projectile = "Snowball", Blast = "CreatureSplat", High = 0.8,
			OnHit = function(p)
				Lib.Slow(api, p, 1.5, 0.6, ICE)
			end,
			OnBlast = function(s)
				local a = rng:NextNumber(0, math.pi * 2)
				local dirs = {}
				for i = 1, 3 do
					local b = a + i / 3 * math.pi * 2
					table.insert(dirs, Vector3.new(math.cos(b), 0, math.sin(b)))
				end
				for _, dd in dirs do
					telegraph("Line", { Position = s, Direction = dd, Length = 24, Width = 5, Duration = 0.35, Color = color })
				end
				task.delay(0.35, function()
					if api.Alive(d) then
						roll(api, d, { From = s, Dirs = dirs, Length = 24, Width = 5, Speed = 34, Damage = 9, Style = "Snowball", Color = color, Knock = 40, Up = 25 })
					end
				end)
			end,
		})
	end,
}

-- Yeti: a roar so cold it freezes you solid (break out by waiting)
M.FrostRoar = {
	Name = "FROST ROAR", Color = ICE, Cooldown = 15, Max = 26, Sound = "Freeze",
	Run = function(api, d, target, dist, color)
		local dir = dirTo(api, d, target)
		if not dir then
			return false
		end
		hold(d, dir, 1.3)
		Lib.Pose(d, "Power", 1.1)
		d.Model:SetAttribute("RoarAt", now() + 0.6)
		telegraph("Line", { Position = Lib.Ground(api, d.Root.Position), Direction = dir, Length = 26, Width = 20, Duration = 0.9, Color = color })
		task.delay(0.9, function()
			if not api.Alive(d) then
				return
			end
			fx("CreatureBlast", d.Root.Position, { Kind = "Honk", Model = d.Model, Direction = dir, Range = 26, Color = color })
			cone(api, d, 26, 70, dir, function(p)
				hit(api, d, p, 10)
				Lib.Freeze(api, p, 1.3)
			end)
			sound(api, d, "IceCrack")
		end)
		return true
	end,
}

-- Yeti: slams the snow - lines of ice spikes burst out towards you
M.IceSpikes = {
	Name = "ICE SPIKES", Color = ICE, Cooldown = 13, Max = 45, Sound = "IceCrack",
	Run = function(api, d, target, dist, color)
		local dir = dirTo(api, d, target)
		if not dir then
			return false
		end
		hold(d, dir, 2)
		d.Model:SetAttribute("StompAt", now())
		Lib.Quiet(Lib.SpikeLines, api, d, { Dirs = fanDirs(dir, 3, 25), Length = 40, Damage = 18, Style = "Ice", Color = color })
		return true
	end,
}

-- Ember Hog: sprints a full circle round you leaving a ring of fire - you're fenced in - then charges in
M.FireCircle = {
	Name = "FIRE CIRCLE", Color = FIRE, Cooldown = 14, Min = 6, Max = 40, Sound = "PigSqueal",
	Run = function(api, d, target, dist, color)
		local r = api.Root(target)
		if not r then
			return false
		end
		local c = Lib.Ground(api, r.Position)
		local rad = 15
		if api.Safe and api.Safe(c) then
			return false
		end
		hold(d, nil, 3.5)
		local token = d.HoldToken
		telegraph("Circle", { Position = c, Radius = rad + 3, Duration = 0.5, Color = color })
		task.delay(0.5, function()
			if not api.Alive(d) or d.HoldToken ~= token then
				return
			end
			sound(api, d, "DashWhoosh")
			Lib.Pose(d, "Charge", 1.7)
			local here = flat(d.Root.Position - c)
			local a0 = math.atan2(here.Z, here.X)
			local turn = if rng:NextNumber() < 0.5 then 1 else -1
			local lastSeg = -1
			local hits = {}
			local t0 = os.clock()
			local dur = 1.5
			while os.clock() - t0 < dur and api.Alive(d) do
				local k = (os.clock() - t0) / dur
				local a = a0 + turn * k * math.pi * 2
				local p = c + Vector3.new(math.cos(a), 0, math.sin(a)) * rad
				d.Align.Position = Vector3.new(p.X, api.GroundY(p.X, p.Z) + hip(d), p.Z)
				d.Align.MaxVelocity = 90
				d.Orient.CFrame = CFrame.lookAt(Vector3.zero, Vector3.new(-math.sin(a), 0, math.cos(a)) * turn)
				local seg = math.floor(k * 10)
				if seg ~= lastSeg then
					lastSeg = seg
					Lib.Patch(api, d, Lib.Ground(api, p), 4.5, 4, 8, FIRE)
				end
				for _, pl in Lib.PlayersNear(api, d, d.Root.Position, 5) do
					if not hits[pl] then
						hits[pl] = true
						hit(api, d, pl, 10)
						knockAway(api, pl, d.Root.Position, 40, 20)
					end
				end
				task.wait(0.03)
			end
			release(d, token)
			task.wait(0.15)
			-- ...then straight in at you
			if api.Alive(d) and not d.Scripted then
				rush(api, d, target, { Windup = 0.55, Speed = 75, Width = 8, Damage = 22, Knock = 65, Up = 30, Over = 10, Max = 40, Dizzy = 2, Color = color })
			end
		end)
		return true
	end,
}

-- Ember Hog: sneezes a row of embers across your path (they follow you until it sneezes) - little fires
M.EmberSneeze = {
	Name = "EMBER SNEEZE", Color = ASH, Cooldown = 11, Min = 6, Max = 40, Sound = "Snort",
	Run = function(api, d, target, dist, color)
		local r = api.Root(target)
		local dir = dirTo(api, d, target)
		if not r or not dir then
			return false
		end
		local side = Vector3.new(-dir.Z, 0, dir.X)
		local c = Lib.Ground(api, r.Position)
		local spots = {}
		for i = -2, 2 do
			table.insert(spots, Lib.Ground(api, c + side * i * 6.5))
		end
		return lob(api, d, target, {
			Spots = spots, Radius = 4, Delay = 1.2, Fly = 0.5, Damage = 10, Color = FIRE, Projectile = "Ember", High = 0.4,
			OnBlast = function(s)
				Lib.Patch(api, d, s, 4, 3, 8, FIRE)
			end,
		})
	end,
}

-- Magma Golem: punches the ground - lava shockwaves roll out and a lava pool is left where it hit
M.LavaFist = {
	Name = "LAVA FIST", Color = LAVA, Cooldown = 12, Max = 32, Sound = "Rubble",
	Run = function(api, d, target, dist, color)
		local dir = dirTo(api, d, target)
		hold(d, dir, 2.6)
		Lib.Quiet(Lib.ShockRings, api, d, 2, 32, 16, color)
		task.delay(1.2, function()
			if api.Alive(d) then
				local look = flat(d.Root.CFrame.LookVector)
				local at = d.Root.Position + (if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis) * (size(d) * 0.45)
				Lib.Patch(api, d, Lib.Ground(api, at), 7, 5, 10, color, "Lava")
				sound(api, d, "LavaBloop")
			end
		end)
		return true
	end,
}

-- Magma Golem: raises its fists - meteors rain down one after another, each one hunting you down
M.MeteorCall = {
	Name = "METEOR CALL", Color = LAVA, Cooldown = 15, Max = 70, Sound = "Rubble",
	Run = function(api, d, target, dist, color)
		if not api.Root(target) then
			return false
		end
		hold(d, dirTo(api, d, target), 1.4)
		Lib.Pose(d, "Power", 1.3)
		chain(api, d, target, {
			Count = 5, Interval = 0.5, Radius = 7, Duration = 1.3, Lock = 0.6, Color = color, Speed = 28,
			OnLock = function(at)
				fx("BossVolley", at + Vector3.new(rng:NextNumber(-15, 15), 90, rng:NextNumber(-15, 15)), { Spots = { at }, Time = 0.54, Style = "Meteor", Color = color })
			end,
			Land = function(at)
				fx("CreatureImpact", at, { Radius = 7, Color = color, Style = "Lava", Sound = "Explosion" })
				api.Shake(at, 0.5, 80)
				strike(api, d, at, 7, 18, 35, 35)
				Lib.Patch(api, d, at, 5, 3, 8, color, "Lava")
			end,
		})
		return true
	end,
}

-- Magma Golem: hurt, its core goes critical - it hardens, glows... and blows up round itself. Get away!
M.MoltenCore = {
	Name = "MOLTEN CORE!", Color = C(255, 160, 80), Cooldown = 24, Sound = "Sizzle",
	When = function(api, d)
		return hurtRecently(d, 1.5) and hurtBelow(d, 0.65)
	end,
	Run = function(api, d, target, dist, color)
		hold(d, nil, 2.0)
		Lib.Pose(d, "Power", 1.8)
		Lib.Shell(d, 2.2, 0.6, color)
		local c = Lib.Ground(api, d.Root.Position)
		local rad = 22
		telegraph("Rings", { Position = c, Radius = rad, Duration = 1.6, Color = color })
		task.delay(1.6, function()
			if not api.Alive(d) then
				return
			end
			fx("BossBlast", c, { Radius = rad, Color = color })
			fx("CreatureImpact", c, { Radius = 10, Color = color, Style = "Lava", Sound = "Explosion" })
			api.Shake(c, 0.9, 120)
			strike(api, d, c, rad, 26, 70, 40)
			for i = 1, 4 do
				local a = i / 4 * math.pi * 2 + 0.4
				Lib.Patch(api, d, Lib.Ground(api, c + Vector3.new(math.cos(a), 0, math.sin(a)) * 11), 5, 4, 10, color, "Lava")
			end
		end)
		return true
	end,
}

-- Who has which moves. v137: no move is shared between species, and every themed variant (Theme_Species)
-- has a signature move of its own on top of one of its species' moves.
local SETS: { [string]: { Move } } = {
	Parasaurolophus = { M.HonkBlast, M.EchoBoom },
	Pirate_Parasaurolophus = { M.HonkBlast, M.PenguinBowl },
	Gallimimus = { M.SandKick, M.ZigzagDash },
	Pirate_Gallimimus = { M.BeakBarrage, M.ZigzagDash },
	Pachycephalosaurus = { M.DomeRam, M.SkullBounce },
	Toy_Pachycephalosaurus = { M.DomeRam, M.PinballRam },
	Triceratops = { M.Trample, M.HornToss },
	Candy_Triceratops = { M.Trample, M.SprinkleStorm },
	Pirate_Triceratops = { M.Trample, M.TidalWave },
	Ankylosaurus = { M.ClubSpin, M.BoulderBat, M.SpikeShell },
	Candy_Ankylosaurus = { M.ClubSpin, M.TaffyTrap, M.SpikeShell },
	Ice_Ankylosaurus = { M.BoulderBat, M.IcePrison, M.SpikeShell },
	Dilophosaurus = { M.FrillFlare, M.VenomSpit },
	Candy_Dilophosaurus = { M.FrillFlare, M.JellyBeanBlast },
	Ice_Dilophosaurus = { M.FrillFlare, M.IcicleSnipe },
	Compsognathus = { M.SwarmCall, M.NibbleLatch },
	Ice_Compsognathus = { M.SwarmCall, M.BellySlide },
	Pteranodon = { M.SkySnatch, M.WingGust },
	Toy_Pteranodon = { M.SkySnatch, M.WindupDive },
	Pirate_Pteranodon = { M.SkySnatch, M.Whirlwind },
	Velociraptor = { M.PackHowl, M.PouncePin },
	Toy_Velociraptor = { M.PackHowl, M.JackInTheBox },
	Utahraptor = { M.ClawCombo, M.FlankLeap },
	Candy_Utahraptor = { M.ClawCombo, M.LicoriceWhip },
	Toy_Utahraptor = { M.FlankLeap, M.DartVolley },
	Pirate_Utahraptor = { M.ClawCombo, M.PowderKeg },
	ShadowbackAllosaurus = { M.ShadowAmbush, M.JawLunge },
	Candy_ShadowbackAllosaurus = { M.ShadowAmbush, M.GumdropCage },
	Toy_ShadowbackAllosaurus = { M.JawLunge, M.BlockDrop },
	GlowjawSpinosaurus = { M.LureFlash, M.GlowBeam, M.TailSplash },
	Ice_GlowjawSpinosaurus = { M.LureFlash, M.GlowBeam, M.IcebergBreach },
	Therizinosaurus = { M.ScytheSlash, M.ClawBoomerang },
	Toy_Therizinosaurus = { M.ScytheSlash, M.SpinningTop },
	Pirate_Therizinosaurus = { M.GroundPound, M.CannonballToss },
	AshbornCarnotaurus = { M.BlazingCharge, M.MagmaSteps },
	Deinosuchus = { M.DeathRoll, M.Submerge },
	Ice_Deinosuchus = { M.DeathRoll, M.UnderIce },
	Pirate_Deinosuchus = { M.Submerge, M.SharkFrenzy },
	MireWraith = { M.WispSwarm, M.FadeStrike },
	Candy_MireWraith = { M.CottonCloud, M.FadeStrike },
	Ice_MireWraith = { M.SoulFreeze, M.FadeStrike },
	-- v135 biome creatures
	Glyptodon = { M.RollOut, M.ShellHide, M.ClubThump },
	Smilodon = { M.Prowl, M.SabreRend },
	GummyBear = { M.BellyFlop, M.GumdropToss, M.GummySplit },
	JellyBat = { M.SonicScreech, M.JellyRain },
	SqueakyToad = { M.BoingHop, M.TongueYank },
	TinRobot = { M.RocketVolley, M.LaserEyes, M.SpringTraps },
	WoollyRhino = { M.SnowPlow, M.HornFling },
	Yeti = { M.GiantSnowball, M.FrostRoar, M.IceSpikes },
	EmberHog = { M.FireCircle, M.EmberSneeze },
	MagmaGolem = { M.LavaFist, M.MeteorCall, M.MoltenCore },
}

local function setFor(d): { Move }?
	local t = theme(d)
	return (t and SETS[`{t}_{d.Species}`]) or SETS[d.Species]
end

function CreatureMoves.Has(d): boolean
	if d.Model:GetAttribute("Role") then
		return false -- (v176, survival: Survival/Fighters is all they do; nothing that throws or grabs you)
	end
	return setFor(d) ~= nil and not d.Owner and not d.Def.Cave and not d.Model:GetAttribute("Boss") and not d.Model:GetAttribute("Minion")
end

function CreatureMoves.NameOf(d, move: Move): string
	local t = theme(d)
	return (t and move.Names and move.Names[t]) or move.Name
end

-- a server-wide budget, so a big night fight can't fill a phone's screen with warnings
local recent: { number } = {}
local function budget(): boolean
	local t = os.clock()
	for i = #recent, 1, -1 do
		if t - recent[i] > 3 then
			table.remove(recent, i)
		end
	end
	return #recent < 8
end

local function start(api, d, target: Player, dist: number, move: Move): boolean
	-- themed biomes recolour the moves, except where a move's own colour IS the move (fire, wisps, shadow)
	local color = if move.KeepColor then move.Color else (THEME_COLOR[theme(d) or ""] or move.Color)
	local ok, started = pcall(move.Run, api, d, target, dist, color)
	if not ok then
		warn("[CreatureMoves]", move.Name, started)
		d.Scripted = false
		return false
	end
	if started == false then
		return false
	end
	fx("CreatureMove", d.Root.Position, { Model = d.Model, Name = CreatureMoves.NameOf(d, move), Color = color, Sound = move.Sound })
	local cd = if d.Enraged or (d.Model:GetAttribute("FrenzyUntil") or 0) > now() then 0.7 else 1
	d.MoveCooldowns[move.Name] = os.clock() + move.Cooldown * cd * rng:NextNumber(0.85, 1.15)
	d.NextMoveAt = os.clock() + (rng:NextNumber(3, 5.5) + size(d) * 0.08) * cd
	d.MoveBusyUntil = os.clock() + 2.5
	table.insert(recent, os.clock())
	return true
end

-- Try one of the creature's moves on `target` (dist = distance to it). True when one started.
function CreatureMoves.Think(api, d, target: Player, dist: number): boolean
	if d.Scripted or not CreatureMoves.Has(d) then
		return false
	end
	if not d.NextMoveAt then
		-- just started fighting: a short beat before the first move
		d.NextMoveAt = os.clock() + rng:NextNumber(1.2, 3)
		d.MoveCooldowns = {}
		return false
	end
	if os.clock() < d.NextMoveAt or not budget() then
		return false
	end
	if (d.Model:GetAttribute("StunnedUntil") or 0) > now() or (d.Model:GetAttribute("SleepingUntil") or 0) > now() then
		return false
	end
	-- (a Smilodon prowling unseen saves its next move for the pounce)
	if (d.Model:GetAttribute("VanishUntil") or 0) > now() then
		return false
	end
	-- one pack member at a time
	if d.Group then
		for _, o in d.Group do
			if o ~= d and not o.Dead and os.clock() < (o.MoveBusyUntil or 0) then
				return false
			end
		end
	end
	local list = table.clone(setFor(d) :: { Move })
	for i = #list, 2, -1 do
		local j = rng:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
	-- reactive moves (they have a When) get first say
	table.sort(list, function(a, b)
		return (a.When and 1 or 0) > (b.When and 1 or 0)
	end)
	for _, move in list do
		if os.clock() >= (d.MoveCooldowns[move.Name] or 0) and dist >= (move.Min or 0) and dist <= (move.Max or math.huge)
			and (not move.When or move.When(api, d, target, dist))
		then
			if start(api, d, target, dist, move) then
				return true
			end
		end
	end
	return false
end

-- Debug: force a named move (by Name or table key) now. Returns whether it started.
function CreatureMoves.Force(api, d, target: Player, name: string): boolean
	local move = M[name]
	if not move then
		for _, m in M do
			if m.Name == name then
				move = m
				break
			end
		end
	end
	if not move or d.Scripted then
		return false
	end
	d.MoveCooldowns = d.MoveCooldowns or {}
	local r = api.Root(target)
	local dist = if r then (r.Position - d.Root.Position).Magnitude else 0
	return start(api, d, target, dist, move)
end

Players.PlayerRemoving:Connect(function(p)
	latched[p] = nil
end)

return CreatureMoves
