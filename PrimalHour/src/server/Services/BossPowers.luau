-- BossPowers: signature powers for the night bosses and Apex dinos (called from DinoService's attack
-- state). Every power is TELEGRAPHED: clients get a warning on the ground first ("BossTelegraph":
-- circles, lines and rings), then it lands. Dodgeable, but it hurts.
-- Below half health a boss ENRAGES: powers come faster and its Rage power (the big one) unlocks.
--
-- v131: two bosses per biome, each with powers that fit its biome: thorns, spores and falling logs in
-- Fernwood; cannonballs, tidal waves and whirlpools in Shipwreck Bay; gumdrop bombs and candy-cane
-- spikes in Candy Land; toy rockets, falling building blocks and marbles in the Toy Box; avalanches,
-- icicles and freezing breath in the Ice Age; meteors, lava geysers and fissures in the Magma Fields.
-- Client visuals: Controllers/BossFx (BossVolley, BossRoll, BossSpikes, BossVortex, BossGeyser, ...).
--
-- Damage numbers here are final-ish: api.Hit undoes the bite Power multiplier and applies the boss's
-- BossDamage (deeper biomes hit harder, Config.NightBosses.PowerDamage).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Modules.Net)
local SURVIVAL = require(ReplicatedStorage.Shared.Modules.Place).IsSurvival

local BossPowers = {}

export type Api = {
	Hit: (d: any, player: Player, amount: number) -> (),
	Root: (player: Player) -> BasePart?,
	Valid: (player: Player, d: any) -> boolean,
	GroundY: (x: number, z: number) -> number,
	Spawn: (species: string, position: Vector3, opts: any) -> Model?,
	Despawn: (model: Model) -> (),
	Shake: (position: Vector3, intensity: number, radius: number) -> (),
	Stun: (player: Player, seconds: number) -> (),
	Blind: (player: Player, seconds: number) -> (),
	Knock: (player: Player, velocity: Vector3) -> (),
	Alive: (d: any) -> boolean,
}

local C = Color3.fromRGB
local RED = C(255, 40, 30)
local FIRE = C(255, 120, 20)
local SHADOW = C(150, 40, 200)
local THORN = C(70, 190, 60)
local SPORE = C(200, 230, 90)
local BARK = C(150, 105, 60)
local SEA = C(60, 170, 255)
local GHOST = C(120, 255, 200)
local CANNON = C(255, 170, 70)
local CANDY = C(255, 90, 170)
local CARAMEL = C(215, 135, 45)
local GOLD = C(255, 205, 60)
local TOY = C(70, 140, 255)
local TOYRED = C(240, 70, 50)
local TOYYELLOW = C(255, 210, 50)
local ICE = C(150, 225, 255)
local SNOW = C(235, 245, 255)

local function now(): number
	return workspace:GetServerTimeNow()
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function fx(kind: string, pos: Vector3, data)
	Net.Get("ItemFx"):FireAllClients(kind, pos, data)
end

-- v132: regular creatures borrow these helpers (CreatureMoves); their warnings are Quiet (softer warn sound)
local quiet = 0

local function telegraph(kind: string, data)
	data.Kind = kind
	if quiet > 0 then
		data.Quiet = true
	end
	fx("BossTelegraph", data.Position or Vector3.zero, data)
end

-- Drive a DinoClient pose on the boss (Power, Windup, Charge, Spin, Dive, Pounce, Hum...).
local function pose(d, kind: string, duration: number)
	d.Model:SetAttribute("AbilityKind", kind)
	d.Model:SetAttribute("AbilityDuration", duration)
	d.Model:SetAttribute("AbilityAt", now())
end

local function announce(d, text: string, color: Color3?)
	pose(d, "Power", 0.9) -- rears up and roars before every signature power
	d.Model:SetAttribute("RoarAt", now())
	d.Model:SetAttribute("BossPowerAt", now())
	d.Model:SetAttribute("BossPowerName", text)
	fx("BossPower", d.Root.Position, { Name = text, Color = color or RED, Model = d.Model })
end

local function playersNear(api: Api, d, pos: Vector3, radius: number): { Player }
	local out = {}
	for _, p in Players:GetPlayers() do
		local r = api.Root(p)
		if r and api.Valid(p, d) and (flat(r.Position) - flat(pos)).Magnitude <= radius then
			table.insert(out, p)
		end
	end
	return out
end

local function ground(api: Api, pos: Vector3): Vector3
	return Vector3.new(pos.X, api.GroundY(pos.X, pos.Z), pos.Z)
end

local function hip(d): number
	return d.Model:GetAttribute("HipHeight") or 4
end

local function size(d): number
	return d.Model:GetAttribute("Size") or 20
end

-- the top of the boss (where volleys are fired from)
local function top(d): Vector3
	return d.Root.Position + Vector3.new(0, size(d) * 0.45, 0)
end

local function slow(api: Api, p: Player, seconds: number, mult: number, color: Color3?)
	local r = api.Root(p)
	Net.Get("ItemFx"):FireClient(p, "BossSlow", if r then r.Position else Vector3.zero, { Duration = seconds, Multiplier = mult, Color = color })
end

local function freeze(api: Api, p: Player, seconds: number)
	local r = api.Root(p)
	api.Stun(p, seconds)
	fx("BossFreeze", if r then r.Position else Vector3.zero, { Character = p.Character, Duration = seconds })
end

local function blind(api: Api, p: Player, seconds: number, color: Color3)
	local r = api.Root(p)
	Net.Get("ItemFx"):FireClient(p, "Blind", if r then r.Position else Vector3.zero, { Duration = seconds, Color = color })
end

local function knockUp(api: Api, p: Player, up: number)
	api.Knock(p, Vector3.new(0, up, 0))
end

local function randomPlayer(api: Api, d, range: number): Player?
	local list = playersNear(api, d, d.Root.Position, range)
	return if #list > 0 then list[math.random(1, #list)] else nil
end

-- Spots on (or near, where they're running to) every player in range, plus `extra` random spots round each.
local function spotsOnPlayers(api: Api, d, extra: number, range: number): { Vector3 }
	local spots = {}
	for _, p in playersNear(api, d, d.Root.Position, range) do
		local r = api.Root(p)
		if r then
			table.insert(spots, ground(api, r.Position + flat(r.AssemblyLinearVelocity) * 0.4))
			for _ = 1, extra do
				local a = math.random() * math.pi * 2
				table.insert(spots, ground(api, r.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * math.random(8, 18)))
			end
		end
	end
	return spots
end

local function radial(n: number, offset: number?): { Vector3 }
	local out = {}
	local o = offset or math.random() * math.pi * 2
	for i = 1, n do
		local a = o + i / n * math.pi * 2
		table.insert(out, Vector3.new(math.cos(a), 0, math.sin(a)))
	end
	return out
end

local function dirsToPlayers(api: Api, d, range: number, extra: number?): { Vector3 }
	local out = {}
	local from = d.Root.Position
	for _, p in playersNear(api, d, from, range) do
		local r = api.Root(p)
		local v = r and flat(r.Position - from)
		if v and v.Magnitude > 2 then
			table.insert(out, v.Unit)
		end
	end
	for _ = 1, extra or 0 do
		local a = math.random() * math.pi * 2
		table.insert(out, Vector3.new(math.cos(a), 0, math.sin(a)))
	end
	return out
end

-- v137 Tracking warnings -------------------------------------------------------------------------------------
-- Leaps, dives, throws and charges aim at where you ARE now, not where you stood when they started: the
-- warning slides after you (at most `Speed` studs a second) and then LOCKS - it stops dead and flashes -
-- `Lock` seconds before the hit, so there is still a moment to dodge. The server keeps the real spot
-- (t.Pos) and tells every client where it locked (BossTelegraphLock), so what you see is where it lands.
export type Track = { Pos: Vector3, Dir: Vector3, Length: number, Locked: boolean }
type TrackOpts = {
	Kind: string?, -- "Circle" (default) or "Line" (a lane from `From` towards the player)
	Radius: number?, Duration: number, Lock: number, Color: Color3, Speed: number?,
	Offset: Vector3?, -- a circle that keeps this far from the player (the outer spots of a volley)
	From: Vector3?, Width: number?, Over: number?, MinLength: number?, MaxLength: number?,
	Quiet: boolean?,
}
local trackSeq = 0
local function track(api: Api, target: Player, o: TrackOpts): Track?
	local r = api.Root(target)
	if not r then
		return nil
	end
	trackSeq += 1
	local id = trackSeq
	local offset = o.Offset or Vector3.zero
	local speed = o.Speed or 40
	local line = o.Kind == "Line"
	local from = ground(api, o.From or r.Position)
	local over, minL, maxL = o.Over or 12, o.MinLength or 16, o.MaxLength or 80
	local t: Track = { Pos = ground(api, r.Position + offset), Dir = Vector3.zAxis, Length = 0, Locked = false }
	local function shape()
		if line then
			local v = flat(t.Pos - from)
			if v.Magnitude > 0.5 then
				t.Dir = v.Unit
			end
			t.Length = math.clamp(v.Magnitude + over, minL, maxL)
		end
	end
	shape()
	local lockIn = math.max(o.Duration - o.Lock, 0)
	local data = {
		Position = if line then from else t.Pos, Radius = o.Radius, Duration = o.Duration, Color = o.Color,
		Direction = t.Dir, Length = t.Length, Width = o.Width, Over = over, MinLength = minL, MaxLength = maxL,
		Track = id, Follow = target.Character, Offset = offset, Speed = speed, LockAt = now() + lockIn,
		Quiet = if o.Quiet then true else nil,
	}
	telegraph(if line then "Line" else "Circle", data)
	task.spawn(function()
		local stopAt = os.clock() + lockIn
		local last = os.clock()
		while os.clock() < stopAt do
			task.wait(0.05)
			local dt = os.clock() - last
			last = os.clock()
			local rr = api.Root(target)
			if rr then
				local want = ground(api, rr.Position + offset)
				local v = flat(want - t.Pos)
				local step = speed * dt
				t.Pos = if v.Magnitude <= step then want else ground(api, t.Pos + v.Unit * step)
				shape()
			end
		end
		t.Locked = true
		fx("BossTelegraphLock", t.Pos, { Track = id, Direction = t.Dir, Length = t.Length })
	end)
	return t
end

-- spots on every player in range (+ `extra` round each), remembering whose they are (so they can follow them)
local function anchorsOnPlayers(api: Api, d, extra: number, range: number): { { Pos: Vector3, Player: Player } }
	local out = {}
	for _, p in playersNear(api, d, d.Root.Position, range) do
		local r = api.Root(p)
		if r then
			table.insert(out, { Pos = ground(api, r.Position), Player = p })
			for _ = 1, extra do
				local a = math.random() * math.pi * 2
				table.insert(out, { Pos = ground(api, r.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * math.random(8, 18)), Player = p })
			end
		end
	end
	return out
end

-- Generic helpers ------------------------------------------------------------------------------------------

type CircleOpts = {
	Radius: number, Delay: number?, Damage: number, Color: Color3, Extra: number?, Range: number?,
	Spots: { Vector3 }?, From: Vector3?, Projectile: string?, Blast: string?, BlastStyle: string?,
	OnBlast: ((Vector3) -> ())?, OnHit: ((Player, Vector3) -> ())?,
	Track: (Player | boolean)?, -- v137: the circles follow a player (Spots given) / their players (no Spots) until the throw
	Fly: number?, -- v137: how long the lobbed things are in the air (the circles lock as they're thrown)
	Lock: number?, -- v137: (no projectile) how long before landing the circles lock
}

-- Warning circles (on players, or given spots); optionally something is lobbed at each (BossVolley:
-- cannonballs, gumdrops, rockets, icicles, meteors, anchors...); after the delay each one lands.
-- v137: circles on players follow them until the throw (Track), then lock where they are.
local function circles(api: Api, d, o: CircleOpts)
	local delay = o.Delay or 1.3
	local fly = if o.Projectile then (o.Fly or math.min(0.95, delay * 0.7)) else 0
	local lock = if o.Projectile then fly else (o.Lock or 0.55)
	local soft = quiet > 0
	local spots: { Vector3 }
	local tracks: { Track }? = nil
	if o.Spots and typeof(o.Track) == "Instance" then
		local r = api.Root(o.Track :: Player)
		spots = o.Spots
		if r then
			local center = ground(api, r.Position)
			tracks = {}
			for _, s in spots do
				local tr = track(api, o.Track :: Player, { Radius = o.Radius, Duration = delay, Lock = lock, Color = o.Color, Offset = flat(s - center), Quiet = soft })
				if tr then
					table.insert(tracks, tr)
				end
			end
		end
	elseif not o.Spots and o.Track ~= false then
		-- (bosses) every player's circles follow that player
		local anchors = anchorsOnPlayers(api, d, o.Extra or 0, o.Range or 120)
		spots = {}
		tracks = {}
		for _, a in anchors do
			table.insert(spots, a.Pos)
			local r = api.Root(a.Player)
			local tr = r and track(api, a.Player, { Radius = o.Radius, Duration = delay, Lock = lock, Color = o.Color, Offset = flat(a.Pos - ground(api, r.Position)), Quiet = soft })
			if tr then
				table.insert(tracks :: { Track }, tr)
			end
		end
	else
		spots = o.Spots or spotsOnPlayers(api, d, o.Extra or 0, o.Range or 120)
	end
	if #spots == 0 then
		return
	end
	if not tracks or #tracks == 0 then
		tracks = nil
		for _, s in spots do
			telegraph("Circle", { Position = s, Radius = o.Radius, Duration = delay, Color = o.Color })
		end
	end
	local function current(): { Vector3 }
		if tracks then
			local out = {}
			for i, tr in tracks do
				out[i] = tr.Pos
			end
			return out
		end
		return spots
	end
	if o.Projectile then
		-- (thrown just after the circles lock, so the throw goes where the lock is)
		task.delay(delay - fly + 0.06, function()
			if api.Alive(d) then
				fx("BossVolley", o.From or top(d), { Spots = current(), Time = math.max(fly - 0.06, 0.2), Style = o.Projectile, Color = o.Color })
			end
		end)
	end
	task.delay(delay, function()
		if not api.Alive(d) then
			return
		end
		for _, s in current() do
			if o.Blast then
				fx(o.Blast, s, { Radius = o.Radius, Color = o.Color, Style = o.BlastStyle })
			else
				fx("BossBlast", s, { Radius = o.Radius, Color = o.Color })
			end
			api.Shake(s, 0.45, o.Radius * 4)
			for _, p in playersNear(api, d, s, o.Radius) do
				api.Hit(d, p, o.Damage)
				if o.OnHit then
					o.OnHit(p, s)
				end
			end
			if o.OnBlast then
				o.OnBlast(s)
			end
		end
	end)
end

-- A burning / gooey / icy patch that hurts (and maybe slows) whoever stands in it.
local function patch(api: Api, d, pos: Vector3, radius: number, seconds: number, dps: number, color: Color3, style: string?, slowMult: number?)
	fx("BossPatch", pos, { Radius = radius, Duration = seconds, Color = color, Style = style })
	task.spawn(function()
		local t = 0
		while t < seconds and api.Alive(d) do
			for _, p in playersNear(api, d, pos, radius) do
				if dps > 0 then
					api.Hit(d, p, dps * 0.5)
				end
				if slowMult then
					slow(api, p, 0.7, slowMult, color)
				end
			end
			task.wait(0.5)
			t += 0.5
		end
	end)
end

-- Telegraphed charge along a line at the target. Rams everyone in the way.
local function charge(api: Api, d, target: Player, damage: number, speed: number, trail: ((Vector3) -> ())?, color: Color3?)
	local r = api.Root(target)
	if not r then
		return
	end
	local from = d.Root.Position
	local dir = flat(r.Position - from)
	if dir.Magnitude < 5 then
		return
	end
	dir = dir.Unit
	local length = math.clamp((flat(r.Position - from)).Magnitude + 25, 40, 110)
	local width = math.max(10, size(d) * 0.6)
	telegraph("Line", { Position = ground(api, from), Direction = dir, Length = length, Width = width, Duration = 1.1, Color = color or RED })
	pose(d, "Windup", 1.1) -- crouches and paws the ground while the line fills
	d.Scripted = true
	d.Orient.CFrame = CFrame.lookAt(Vector3.zero, dir)
	d.Align.MaxVelocity = 0.01
	task.delay(1.1, function()
		if not api.Alive(d) then
			d.Scripted = false
			return
		end
		d.Model:SetAttribute("AttackStyle", "Headbutt")
		d.Model:SetAttribute("AttackAt", now())
		local hit = {}
		local start = os.clock()
		local duration = length / speed
		pose(d, "Charge", duration + 0.2)
		local lastTrail = 0
		while os.clock() - start < duration and api.Alive(d) do
			local k = (os.clock() - start) / duration
			local p = from + dir * length * k
			d.Align.Position = Vector3.new(p.X, api.GroundY(p.X, p.Z) + hip(d), p.Z)
			d.Align.MaxVelocity = speed * 1.2
			for _, pl in playersNear(api, d, d.Root.Position, width * 0.8) do
				if not hit[pl] then
					hit[pl] = true
					api.Hit(d, pl, damage)
					api.Knock(pl, dir * 70 + Vector3.new(0, 45, 0))
				end
			end
			if trail and os.clock() - lastTrail > 0.3 then
				lastTrail = os.clock()
				trail(ground(api, d.Root.Position))
			end
			task.wait(0.05)
		end
		api.Shake(d.Root.Position, 0.6, 120)
		d.Scripted = false
	end)
end

-- Several charges back to back, each at whoever is closest to the line next.
local function chargeChain(api: Api, d, target: Player, times: number, damage: number, speed: number, trail: ((Vector3) -> ())?, color: Color3?)
	task.spawn(function()
		for i = 1, times do
			if not api.Alive(d) then
				return
			end
			local t = if i == 1 then target else (randomPlayer(api, d, 120) or target)
			charge(api, d, t, damage, speed, trail, color)
			task.wait(0.1)
			while d.Scripted and api.Alive(d) do
				task.wait(0.1)
			end
			task.wait(0.35)
		end
	end)
end

-- Summons minions that hunt the boss's target, gone after `seconds`. (DinoService dresses them for the
-- biome: in Shipwreck Bay raptors come as Bone Buccaneers, in the Toy Box as wind-up toys.)
local function summon(api: Api, d, species: string, count: number, seconds: number, target: Player, color: Color3?)
	if SURVIVAL then -- (v178: in a run its helpers are the Stalker's little ones, and fewer of them)
		species, count = "HuskPup", math.min(count, 2)
	end
	for i = 1, count do
		local a = (i / count) * math.pi * 2
		local pos = d.Root.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * (size(d) * 0.5 + 8)
		local m = api.Spawn(species, pos, { Enraged = true, TargetPlayer = target })
		if m then
			m:SetAttribute("Minion", true)
			fx("BossBlast", ground(api, pos), { Radius = 6, Color = color or SHADOW })
			task.delay(seconds, function()
				if m.Parent then
					api.Despawn(m)
				end
			end)
		end
	end
end

-- Expanding shockwave rings from the boss. Jump over them (airborne players are safe).
local function shockRings(api: Api, d, rings: number, maxRadius: number, damage: number, color: Color3?)
	local col = color or RED
	local center = ground(api, d.Root.Position)
	telegraph("Rings", { Position = center, Radius = maxRadius, Duration = 1.2, Rings = rings, Color = col })
	d.Model:SetAttribute("StompAt", now())
	task.delay(1.2, function()
		for _ = 1, rings do
			if not api.Alive(d) then
				return
			end
			fx("BossShockwave", center, { Radius = maxRadius, Speed = 45, Color = col })
			api.Shake(center, 0.9, maxRadius * 2)
			local hit = {}
			local start = os.clock()
			while os.clock() - start < maxRadius / 45 do
				local r = (os.clock() - start) * 45
				for _, p in Players:GetPlayers() do
					local root = api.Root(p)
					if root and not hit[p] and api.Valid(p, d) then
						local dist = (flat(root.Position) - flat(center)).Magnitude
						local airborne = root.Position.Y - api.GroundY(root.Position.X, root.Position.Z) > 4.2
						if math.abs(dist - r) < 4 and not airborne then
							hit[p] = true
							api.Hit(d, p, damage)
							api.Knock(p, flat(root.Position - center).Unit * 40 + Vector3.new(0, 30, 0))
						end
					end
				end
				task.wait(0.05)
			end
			task.wait(0.35)
		end
	end)
end

type RollOpts = { Dirs: { Vector3 }, Length: number, Width: number, Speed: number, Damage: number, Style: string, Color: Color3, Delay: number?, KnockUp: number?, OnHit: ((Player) -> ())? }

-- Things rolling out from the boss along warning lines (logs, snowballs, marbles, jawbreakers, a wave).
local function rollers(api: Api, d, o: RollOpts)
	if #o.Dirs == 0 then
		return
	end
	local from = ground(api, d.Root.Position)
	local delay = o.Delay or 1.1
	for _, dir in o.Dirs do
		telegraph("Line", { Position = from, Direction = dir, Length = o.Length, Width = o.Width, Duration = delay, Color = o.Color })
	end
	task.delay(delay, function()
		if not api.Alive(d) then
			return
		end
		fx("BossRoll", from, { Dirs = o.Dirs, Length = o.Length, Speed = o.Speed, Size = o.Width, Style = o.Style, Color = o.Color })
		local hit = {}
		local t0 = os.clock()
		local dur = o.Length / o.Speed
		while os.clock() - t0 < dur do
			local dist = (os.clock() - t0) * o.Speed
			for _, dir in o.Dirs do
				for _, p in playersNear(api, d, from + dir * dist, o.Width * 0.6) do
					if not hit[p] then
						hit[p] = true
						api.Hit(d, p, o.Damage)
						api.Knock(p, dir * 55 + Vector3.new(0, o.KnockUp or 35, 0))
						if o.OnHit then
							o.OnHit(p)
						end
					end
				end
			end
			task.wait(0.05)
		end
	end)
end

type SpikeOpts = { Dirs: { Vector3 }, Length: number, Step: number?, Width: number?, Interval: number?, Damage: number, Style: string, Color: Color3, Delay: number?, OnHit: ((Player) -> ())?, OnSpot: ((Vector3) -> ())? }

-- Spikes (ice, candy canes, obsidian, thorns) erupting one after another along lines from the boss.
local function spikeLines(api: Api, d, o: SpikeOpts)
	if #o.Dirs == 0 then
		return
	end
	local from = ground(api, d.Root.Position)
	local step, width, interval = o.Step or 6, o.Width or 7, o.Interval or 0.06
	local delay = o.Delay or 1.1
	for _, dir in o.Dirs do
		telegraph("Line", { Position = from, Direction = dir, Length = o.Length, Width = width, Duration = delay, Color = o.Color })
	end
	task.delay(delay, function()
		if not api.Alive(d) then
			return
		end
		fx("BossSpikes", from, { Dirs = o.Dirs, Length = o.Length, Step = step, Interval = interval, Style = o.Style, Color = o.Color, Width = width })
		local hit = {}
		local start = math.max(1, math.floor(size(d) * 0.25 / step))
		for i = start, math.floor(o.Length / step) do
			if not api.Alive(d) then
				return
			end
			for _, dir in o.Dirs do
				local at = from + dir * (i * step)
				for _, p in playersNear(api, d, at, width * 0.6) do
					if not hit[p] then
						hit[p] = true
						api.Hit(d, p, o.Damage)
						api.Knock(p, dir * 15 + Vector3.new(0, 55, 0))
						if o.OnHit then
							o.OnHit(p)
						end
					end
				end
				if o.OnSpot and i % 3 == 0 then
					o.OnSpot(ground(api, at))
				end
			end
			task.wait(interval)
		end
	end)
end

-- A swirling pull towards a point; the middle hurts.
local function vortex(api: Api, d, center: Vector3, radius: number, seconds: number, pull: number, dps: number, color: Color3, warn: number?)
	telegraph("Circle", { Position = center, Radius = radius, Duration = warn or 1, Color = color })
	task.delay(warn or 1, function()
		if not api.Alive(d) then
			return
		end
		fx("BossVortex", center, { Radius = radius, Duration = seconds, Color = color })
		local t = 0
		while t < seconds and api.Alive(d) do
			for _, p in playersNear(api, d, center, radius) do
				local r = api.Root(p)
				if r then
					local v = flat(center - r.Position)
					if v.Magnitude > 4 then
						api.Knock(p, v.Unit * pull + Vector3.new(0, 5, 0))
					end
					if v.Magnitude < radius * 0.35 then
						api.Hit(d, p, dps * 0.35)
					end
				end
			end
			task.wait(0.35)
			t += 0.35
		end
	end)
end

-- The boss spins on the spot; anyone close gets battered and thrown out.
local function spin(api: Api, d, seconds: number, radius: number, damage: number, color: Color3, resist: number?)
	telegraph("Circle", { Position = ground(api, d.Root.Position), Radius = radius, Duration = 0.9, Color = color })
	task.delay(0.9, function()
		if not api.Alive(d) then
			return
		end
		if resist then
			d.Model:SetAttribute("DinoResist", resist)
		end
		d.Model:SetAttribute("SpinUntil", now() + seconds)
		pose(d, "Spin", seconds)
		local t = 0
		while t < seconds and api.Alive(d) do
			d.Model:SetAttribute("SweepAt", now())
			for _, p in playersNear(api, d, d.Root.Position, radius) do
				api.Hit(d, p, damage)
				local r = api.Root(p)
				if r then
					api.Knock(p, flat(r.Position - d.Root.Position).Unit * 45 + Vector3.new(0, 20, 0))
				end
			end
			task.wait(0.5)
			t += 0.5
		end
		if resist and (d.Model:GetAttribute("ShellUntil") or 0) < now() then
			d.Model:SetAttribute("DinoResist", nil)
		end
	end)
end

-- A tough shell for a while (takes much less damage) with a glow so players can see it.
local function shell(d, seconds: number, resist: number, color: Color3)
	d.Model:SetAttribute("DinoResist", resist)
	d.Model:SetAttribute("ShellUntil", now() + seconds)
	local h = Instance.new("Highlight")
	h.Name = "BossShell"
	h.FillColor = color
	h.OutlineColor = color:Lerp(Color3.new(1, 1, 1), 0.5)
	h.FillTransparency = 0.5
	h.OutlineTransparency = 0.1
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = d.Model
	task.delay(seconds, function()
		h:Destroy()
		if d.Model.Parent and (d.Model:GetAttribute("SpinUntil") or 0) < now() then
			d.Model:SetAttribute("DinoResist", nil)
		end
	end)
end

-- A cone of breath (frost) out of the mouth at the target.
local function breath(api: Api, d, target: Player, range: number, angle: number, seconds: number, dps: number, color: Color3, onHit: ((Player) -> ())?)
	local r = api.Root(target)
	if not r then
		return
	end
	local dir = flat(r.Position - d.Root.Position)
	if dir.Magnitude < 1 then
		return
	end
	dir = dir.Unit
	d.Scripted = true
	d.Orient.CFrame = CFrame.lookAt(Vector3.zero, dir)
	d.Align.Position = d.Root.Position
	telegraph("Line", { Position = ground(api, d.Root.Position), Direction = dir, Length = range, Width = range * 0.75, Duration = 0.8, Color = color })
	task.delay(0.8, function()
		if not api.Alive(d) then
			d.Scripted = false
			return
		end
		pose(d, "Power", seconds)
		fx("Breath", d.Root.Position, { Model = d.Model, Duration = seconds, Range = range, Color = color })
		local t = 0
		local cosA = math.cos(math.rad(angle))
		while t < seconds and api.Alive(d) do
			local look = flat(d.Root.CFrame.LookVector).Unit
			for _, p in playersNear(api, d, d.Root.Position, range) do
				local pr = api.Root(p)
				local v = pr and flat(pr.Position - d.Root.Position)
				if v and v.Magnitude > 0.1 and v.Unit:Dot(look) >= cosA then
					api.Hit(d, p, dps * 0.25)
					if onHit then
						onHit(p)
					end
				end
			end
			task.wait(0.25)
			t += 0.25
		end
		d.Scripted = false
	end)
end

-- The boss jumps (or dives) onto a spot and lands with a blast.
-- v137: given `follow`, the landing spot follows that player and locks 0.5 s before it lands.
local function leap(api: Api, d, at: Vector3, radius: number, damage: number, color: Color3, height: number?, onLand: (() -> ())?, follow: Player?)
	local tr = follow and track(api, follow, { Radius = radius, Duration = 1.2, Lock = 0.5, Color = color, Speed = 34, Quiet = quiet > 0 })
	if not tr then
		telegraph("Circle", { Position = at, Radius = radius, Duration = 1.2, Color = color })
	end
	pose(d, "Windup", 0.6)
	d.Scripted = true
	task.delay(0.5, function()
		if not api.Alive(d) then
			d.Scripted = false
			return
		end
		pose(d, "Pounce", 0.9)
		local from = d.Root.Position
		if tr then
			at = tr.Pos
		end
		local to = at + Vector3.new(0, hip(d), 0)
		local h = height or math.max(25, size(d) * 1.2)
		local dir = flat(to - from)
		if dir.Magnitude > 1 then
			d.Orient.CFrame = CFrame.lookAt(Vector3.zero, dir.Unit)
		end
		d.Align.MaxVelocity = 400
		local t0, dur = os.clock(), 0.7
		while os.clock() - t0 < dur and api.Alive(d) do
			local k = (os.clock() - t0) / dur
			if tr then
				at = tr.Pos -- (still following for the first moment of the jump, then locked)
				to = at + Vector3.new(0, hip(d), 0)
			end
			d.Align.Position = from:Lerp(to, k) + Vector3.new(0, h * 4 * k * (1 - k), 0)
			RunService.Heartbeat:Wait()
		end
		if tr then
			at = tr.Pos
			to = at + Vector3.new(0, hip(d), 0)
		end
		d.Align.Position = to
		task.wait(0.05)
		if api.Alive(d) then
			fx("BossBlast", at, { Radius = radius, Color = color })
			api.Shake(at, 1, radius * 8)
			d.Model:SetAttribute("StompAt", now())
			for _, p in playersNear(api, d, at, radius) do
				api.Hit(d, p, damage)
				local pr = api.Root(p)
				if pr then
					api.Knock(p, flat(pr.Position - at).Unit * 50 + Vector3.new(0, 40, 0))
				end
			end
			if onLand then
				onLand()
			end
		end
		task.wait(0.3)
		d.Scripted = false
	end)
end

-- Vanish in a puff and reappear right behind the target, then strike.
local function ghostStep(api: Api, d, target: Player, damage: number, color: Color3)
	if not api.Root(target) then
		return
	end
	d.Model:SetAttribute("VanishUntil", now() + 1.2)
	fx("BossBlast", d.Root.Position, { Radius = 8, Color = color })
	task.delay(0.6, function()
		local tr = api.Root(target)
		if not tr or not api.Alive(d) then
			return
		end
		local behind = tr.Position - tr.CFrame.LookVector * (size(d) * 0.4 + 8)
		local g = ground(api, behind)
		d.Model:PivotTo(CFrame.lookAt(g + Vector3.new(0, hip(d), 0), Vector3.new(tr.Position.X, g.Y + hip(d), tr.Position.Z)))
		d.Align.Position = d.Root.Position
		fx("BossBlast", g, { Radius = 8, Color = color })
		telegraph("Circle", { Position = ground(api, tr.Position), Radius = 11, Duration = 0.7, Color = color })
		task.wait(0.7)
		if not api.Alive(d) then
			return
		end
		d.Model:SetAttribute("AttackStyle", "Swipe")
		d.Model:SetAttribute("AttackAt", now())
		fx("BossBlast", ground(api, tr.Position), { Radius = 11, Color = color })
		for _, p in playersNear(api, d, tr.Position, 11) do
			api.Hit(d, p, damage)
		end
	end)
end

-- Toy Box: giant building blocks drop out of the sky on warning circles and stay a while as walls.
local BLOCK_COLORS = { TOYRED, TOY, TOYYELLOW, C(80, 200, 90), C(170, 90, 230) }
local LETTERS = { "A", "B", "C", "D", "P", "H" }
local function toyBlocks(api: Api, d, extra: number, follow: Player?)
	-- v137: every player's blocks follow them, then lock half a second before they drop (`follow` = only that
	-- player: the Toy Shadowback's BLOCK DROP)
	local anchors = if follow then {} else anchorsOnPlayers(api, d, extra, 120)
	if follow then
		local r = api.Root(follow)
		if r then
			table.insert(anchors, { Pos = ground(api, r.Position), Player = follow })
			for _ = 1, extra do
				local a = math.random() * math.pi * 2
				table.insert(anchors, { Pos = ground(api, r.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * math.random(9, 15)), Player = follow })
			end
		end
	end
	if #anchors == 0 then
		return
	end
	local tracks = {}
	for _, a in anchors do
		local r = api.Root(a.Player)
		local tr = r and track(api, a.Player, { Radius = 6.5, Duration = 1.4, Lock = 0.5, Color = TOYYELLOW, Offset = flat(a.Pos - ground(api, r.Position)), Speed = 30, Quiet = quiet > 0 })
		if tr then
			table.insert(tracks, tr)
		end
	end
	task.delay(1.4, function()
		if not api.Alive(d) then
			return
		end
		local spots = {}
		for _, tr in tracks do
			table.insert(spots, tr.Pos)
		end
		local parts = {}
		for i, s in spots do
			local col = BLOCK_COLORS[(i - 1) % #BLOCK_COLORS + 1]
			local block = Instance.new("Part")
			block.Name = "ToyBlock"
			block.Anchored = true
			block.Size = Vector3.new(10, 10, 10)
			block.Color = col
			block.Material = Enum.Material.SmoothPlastic
			block.TopSurface = Enum.SurfaceType.Studs
			block:SetAttribute("BossProp", true)
			local studs = {}
			for sx = -1, 1, 2 do
				for sz = -1, 1, 2 do
					local st = Instance.new("Part")
					st.Shape = Enum.PartType.Cylinder
					st.Anchored = true
					st.CanCollide = false
					st.Size = Vector3.new(1.4, 3.4, 3.4)
					st.Color = col
					st.Material = Enum.Material.SmoothPlastic
					st.Parent = block
					table.insert(studs, { Part = st, Off = CFrame.new(sx * 2.5, 5.7, sz * 2.5) * CFrame.Angles(0, 0, math.rad(90)) })
				end
			end
			local letter = LETTERS[math.random(1, #LETTERS)]
			for _, face in { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right } do
				local gui = Instance.new("SurfaceGui")
				gui.Face = face
				gui.CanvasSize = Vector2.new(100, 100)
				gui.LightInfluence = 1
				local l = Instance.new("TextLabel")
				l.BackgroundTransparency = 1
				l.Size = UDim2.fromScale(1, 1)
				l.Text = letter
				l.TextScaled = true
				l.FontFace = require(game:GetService("ReplicatedStorage").Shared.Config.Game).Theme.Body
				l.TextColor3 = Color3.new(1, 1, 1)
				l.TextStrokeTransparency = 0.4
				l.Parent = gui
				gui.Parent = block
			end
			local spin = CFrame.Angles(0, math.random() * math.pi, 0)
			local landed = CFrame.new(s + Vector3.new(0, 5, 0)) * spin
			table.insert(parts, { Block = block, Studs = studs, Land = landed, Spot = s })
			block.CFrame = landed + Vector3.new(0, 60, 0)
			block.Parent = workspace
		end
		-- fall (server-side, a handful of anchored parts) and squash whoever is under
		local t0 = os.clock()
		while os.clock() - t0 < 0.35 do
			local k = ((os.clock() - t0) / 0.35) ^ 2
			for _, e in parts do
				local cf = e.Land + Vector3.new(0, 60 * (1 - k), 0)
				e.Block.CFrame = cf
				for _, st in e.Studs do
					st.Part.CFrame = cf * st.Off
				end
			end
			RunService.Heartbeat:Wait()
		end
		for _, e in parts do
			e.Block.CFrame = e.Land
			for _, st in e.Studs do
				st.Part.CFrame = e.Land * st.Off
			end
			fx("BossBoulder", e.Spot, { Landed = true })
			api.Shake(e.Spot, 0.6, 80)
			for _, p in playersNear(api, d, e.Spot, 7) do
				api.Hit(d, p, 36)
				local pr = api.Root(p)
				if pr then
					local away = flat(pr.Position - e.Spot)
					api.Knock(p, (if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis) * 60 + Vector3.new(0, 30, 0))
				end
			end
			task.delay(8, function()
				if e.Block.Parent then
					e.Block:Destroy()
				end
			end)
		end
	end)
end

-- Power tables ------------------------------------------------------------------------------------------

type Power = { Name: string, Cooldown: number, Color: Color3?, Rage: boolean?, Run: (api: Api, d: any, target: Player, enraged: boolean) -> () }

local P = {}

-- Apex dinos (TyrannusRex / HollowTitan / Cinderwing) keep their classic powers ----------------------------

P.TyrantCharge = { Name = "TYRANT CHARGE", Cooldown = 14, Run = function(api, d, target, enraged)
	charge(api, d, target, if enraged then 60 else 45, 75)
end }

P.QuakeRoar = { Name = "QUAKE ROAR", Cooldown = 20, Run = function(api, d, _, enraged)
	api.Shake(d.Root.Position, 1, 200)
	for _, p in playersNear(api, d, d.Root.Position, 60) do
		api.Stun(p, 1.4)
	end
	circles(api, d, { Radius = 9, Delay = 1.3, Damage = 35, Color = RED, Extra = if enraged then 2 else 1 })
end }

P.CallThePack = { Name = "CALL THE PACK", Cooldown = 40, Run = function(api, d, target, enraged)
	summon(api, d, "Utahraptor", if enraged then 4 else 3, 25, target)
end }

P.Earthsplitter = { Name = "EARTHSPLITTER", Cooldown = 18, Run = function(api, d, _, enraged)
	shockRings(api, d, if enraged then 3 else 2, 90, 40)
end }

P.BoulderRain = { Name = "BOULDER RAIN", Cooldown = 16, Run = function(api, d, _, enraged)
	circles(api, d, { Radius = 10, Delay = 1.5, Damage = 45, Color = C(200, 150, 90), Extra = if enraged then 3 else 2, OnBlast = function(s)
		fx("BossBoulder", s, {})
	end })
end }

P.Firestorm = { Name = "FIRESTORM", Cooldown = 16, Run = function(api, d, _, enraged)
	circles(api, d, { Radius = 9, Delay = 1.4, Damage = 30, Color = FIRE, Extra = if enraged then 3 else 2, OnBlast = function(s)
		patch(api, d, s, 9, 6, 14, FIRE)
	end })
end }

local function dive(api: Api, d, target: Player, radius: number, damage: number, color: Color3, after: ((Vector3) -> ())?)
	local r = api.Root(target)
	if not r then
		return
	end
	local at = ground(api, r.Position)
	telegraph("Circle", { Position = at, Radius = radius, Duration = 1.4, Color = color })
	d.Scripted = true
	task.delay(1.0, function()
		if not api.Alive(d) then
			d.Scripted = false
			return
		end
		pose(d, "Dive", 0.6)
		d.Align.Position = at + Vector3.new(0, 4, 0)
		d.Align.MaxVelocity = 160
		task.wait(0.4)
		fx("BossBlast", at, { Radius = radius, Color = color })
		api.Shake(at, 1, 150)
		for _, p in playersNear(api, d, at, radius) do
			api.Hit(d, p, damage)
			local pr = api.Root(p)
			if pr then
				api.Knock(p, flat(pr.Position - at).Unit * 50 + Vector3.new(0, 40, 0))
			end
		end
		if after then
			after(at)
		end
		task.wait(0.3)
		d.Scripted = false
	end)
end

P.EmberDive = { Name = "EMBER DIVE", Cooldown = 12, Run = function(api, d, target, enraged)
	dive(api, d, target, 18, if enraged then 60 else 45, FIRE, function(at)
		patch(api, d, at, 12, 5, 16, FIRE)
	end)
end }

P.TerrorHowl = { Name = "TERROR HOWL", Cooldown = 24, Run = function(api, d)
	telegraph("Circle", { Position = ground(api, d.Root.Position), Radius = 55, Duration = 0.9, Color = SHADOW })
	task.delay(0.9, function()
		for _, p in playersNear(api, d, d.Root.Position, 55) do
			api.Blind(p, 2.5)
			api.Stun(p, 0.8)
		end
	end)
end }

-- Fernwood Jungle -------------------------------------------------------------------------------------------

-- Thornjaw Rex
P.VineSnare = { Name = "VINE SNARE", Cooldown = 15, Color = THORN, Run = function(api, d, _, enraged)
	circles(api, d, { Radius = 8, Delay = 1.3, Damage = 18, Color = THORN, Extra = if enraged then 2 else 1, Blast = "BossSpikeBurst", BlastStyle = "Thorn",
		OnHit = function(p)
			api.Stun(p, 1.6) -- vines wrap round your legs
		end })
end }

P.ThornVolley = { Name = "THORN VOLLEY", Cooldown = 13, Color = THORN, Run = function(api, d, _, enraged)
	circles(api, d, { Radius = 7, Delay = 1.4, Damage = 24, Color = THORN, Extra = if enraged then 3 else 2, Projectile = "Thorn" })
end }

P.RaptorCall = { Name = "RAPTOR CALL", Cooldown = 38, Color = THORN, Run = function(api, d, target, enraged)
	summon(api, d, "Velociraptor", if enraged then 4 else 3, 25, target, THORN)
end }

P.JungleStampede = { Name = "JUNGLE STAMPEDE", Cooldown = 22, Color = THORN, Rage = true, Run = function(api, d, target)
	chargeChain(api, d, target, 3, 40, 82, function(at)
		fx("BossSpikeBurst", at, { Radius = 6, Style = "Thorn", Color = THORN })
	end, THORN)
end }

-- Mossback Matriarch
P.SporeBloom = { Name = "SPORE BLOOM", Cooldown = 15, Color = SPORE, Run = function(api, d, _, enraged)
	circles(api, d, { Radius = 10, Delay = 1.3, Damage = 14, Color = SPORE, Extra = if enraged then 2 else 1,
		OnHit = function(p)
			blind(api, p, 2, SPORE)
		end,
		OnBlast = function(s)
			patch(api, d, s, 10, 6, 8, SPORE, "Spores")
		end })
end }

P.Timber = { Name = "TIMBER!", Cooldown = 14, Color = BARK, Run = function(api, d, _, enraged)
	rollers(api, d, { Dirs = dirsToPlayers(api, d, 110, if enraged then 2 else 0), Length = 100, Width = 10, Speed = 46, Damage = 30, Style = "Log", Color = BARK })
end }

P.RootQuake = { Name = "ROOT QUAKE", Cooldown = 18, Color = BARK, Run = function(api, d, _, enraged)
	shockRings(api, d, if enraged then 3 else 2, 85, 26, C(120, 170, 70))
end }

P.ForestsWrath = { Name = "FOREST'S WRATH", Cooldown = 26, Color = THORN, Rage = true, Run = function(api, d)
	shell(d, 8, 0.5, BARK)
	rollers(api, d, { Dirs = radial(8), Length = 95, Width = 10, Speed = 44, Damage = 30, Style = "Log", Color = BARK, Delay = 1.3 })
end }

-- Shipwreck Bay ---------------------------------------------------------------------------------------------

-- Captain Snapjaw
P.CannonBarrage = { Name = "CANNON BARRAGE", Cooldown = 13, Color = CANNON, Run = function(api, d, _, enraged)
	circles(api, d, { Radius = 8, Delay = 1.5, Damage = 26, Color = CANNON, Extra = if enraged then 3 else 2, Projectile = "Cannonball" })
end }

P.TidalWave = { Name = "TIDAL WAVE", Cooldown = 17, Color = SEA, Run = function(api, d)
	local dirs = dirsToPlayers(api, d, 110)
	if #dirs > 2 then
		dirs = { dirs[1], dirs[2] }
	end
	rollers(api, d, { Dirs = dirs, Length = 110, Width = 34, Speed = 40, Damage = 22, Style = "Wave", Color = SEA, KnockUp = 30, Delay = 1.3 })
end }

P.CrewToMe = { Name = "CREW, TO ME!", Cooldown = 38, Color = CANNON, Run = function(api, d, target, enraged)
	summon(api, d, "Utahraptor", if enraged then 4 else 3, 25, target, SEA)
end }

P.DeathRoll = { Name = "DEATH ROLL", Cooldown = 24, Color = SEA, Rage = true, Run = function(api, d)
	local radius = math.max(16, size(d) * 0.9)
	vortex(api, d, ground(api, d.Root.Position), radius * 2.4, 3.6, 22, 0, SEA, 0.9)
	spin(api, d, 3.5, radius, 16, SEA, 0.5)
end }

-- The Ghostsail
P.Whirlpool = { Name = "WHIRLPOOL", Cooldown = 18, Color = SEA, Run = function(api, d, target, enraged)
	local r = api.Root(target)
	if r then
		vortex(api, d, ground(api, r.Position), if enraged then 36 else 30, 4.5, 28, 16, SEA, 1.1)
	end
end }

P.GeyserBurst = { Name = "GEYSER BURST", Cooldown = 14, Color = SEA, Run = function(api, d, _, enraged)
	circles(api, d, { Radius = 8, Delay = 1.2, Damage = 20, Color = SEA, Extra = if enraged then 3 else 2, Blast = "BossGeyser", BlastStyle = "Water",
		OnHit = function(p)
			knockUp(api, p, 90)
		end })
end }

P.GhostStep = { Name = "GHOST STEP", Cooldown = 13, Color = GHOST, Run = function(api, d, target, enraged)
	ghostStep(api, d, target, if enraged then 40 else 32, GHOST)
end }

P.AnchorStorm = { Name = "ANCHOR STORM", Cooldown = 20, Color = GHOST, Rage = true, Run = function(api, d)
	circles(api, d, { Radius = 9, Delay = 1.6, Damage = 32, Color = GHOST, Extra = 3, Projectile = "Anchor" })
end }

-- Candy Land ------------------------------------------------------------------------------------------------

-- The Gummy King
P.GumdropBombs = { Name = "GUMDROP BOMBS", Cooldown = 13, Color = CANDY, Run = function(api, d, _, enraged)
	circles(api, d, { Radius = 8, Delay = 1.4, Damage = 22, Color = CANDY, Extra = if enraged then 2 else 1, Projectile = "Gumdrop",
		OnBlast = function(s)
			-- they bounce once and go off again
			local a = math.random() * math.pi * 2
			local s2 = ground(api, s + Vector3.new(math.cos(a), 0, math.sin(a)) * math.random(9, 14))
			circles(api, d, { Spots = { s2 }, From = s + Vector3.new(0, 2, 0), Radius = 6, Delay = 0.8, Damage = 16, Color = CANDY, Projectile = "Gumdrop" })
		end })
end }

P.CaramelFlood = { Name = "CARAMEL FLOOD", Cooldown = 16, Color = CARAMEL, Run = function(api, d, _, enraged)
	circles(api, d, { Radius = 12, Delay = 1.2, Damage = 10, Color = CARAMEL, Extra = if enraged then 2 else 1,
		OnBlast = function(s)
			patch(api, d, s, 12, 7, 6, CARAMEL, "Goo", 0.45) -- sticky: slows you right down
		end })
end }

P.RoyalStomp = { Name = "ROYAL STOMP", Cooldown = 15, Color = GOLD, Run = function(api, d, target)
	local r = api.Root(target)
	if r then
		leap(api, d, ground(api, r.Position), 16, 34, GOLD, nil, function()
			shockRings(api, d, 1, 50, 20, GOLD)
		end, target)
	end
end }

P.SugarRush = { Name = "SUGAR RUSH", Cooldown = 22, Color = CANDY, Rage = true, Run = function(api, d, target)
	chargeChain(api, d, target, 3, 34, 96, function(at)
		patch(api, d, at, 6, 4, 8, CANDY, "Goo")
	end, CANDY)
end }

-- Sir Jawbreaker
P.CandyCaneSpikes = { Name = "CANDY CANE SPIKES", Cooldown = 14, Color = CANDY, Run = function(api, d, _, enraged)
	spikeLines(api, d, { Dirs = radial(if enraged then 10 else 8), Length = 62, Step = 6, Width = 7, Damage = 26, Style = "Candy", Color = C(255, 70, 90) })
end }

P.SprinkleStorm = { Name = "SPRINKLE STORM", Cooldown = 13, Color = CANDY, Run = function(api, d, _, enraged)
	circles(api, d, { Radius = 5, Delay = 1.3, Damage = 14, Color = CANDY, Extra = if enraged then 5 else 4, Projectile = "Sprinkle" })
end }

P.HardCandyShell = { Name = "HARD CANDY SHELL", Cooldown = 26, Color = CANDY, Run = function(api, d)
	shell(d, 7, 0.7, C(255, 150, 210))
	-- the shell snaps shut with a shove
	fx("BossBlast", ground(api, d.Root.Position), { Radius = 14, Color = CANDY })
	for _, p in playersNear(api, d, d.Root.Position, size(d) * 0.6 + 10) do
		local pr = api.Root(p)
		if pr then
			api.Knock(p, flat(pr.Position - d.Root.Position).Unit * 60 + Vector3.new(0, 25, 0))
		end
	end
end }

P.JawbreakerRoll = { Name = "JAWBREAKER ROLL", Cooldown = 22, Color = CANDY, Rage = true, Run = function(api, d)
	rollers(api, d, { Dirs = dirsToPlayers(api, d, 120, 2), Length = 115, Width = 14, Speed = 55, Damage = 34, Style = "Jawbreaker", Color = CANDY })
	task.delay(2.2, function()
		if api.Alive(d) then
			rollers(api, d, { Dirs = dirsToPlayers(api, d, 120, 2), Length = 115, Width = 14, Speed = 55, Damage = 34, Style = "Jawbreaker", Color = CANDY })
		end
	end)
end }

-- Toy Box ---------------------------------------------------------------------------------------------------

-- Wind-Up Tyrant
P.ToyRockets = { Name = "TOY ROCKETS", Cooldown = 13, Color = TOYRED, Run = function(api, d, _, enraged)
	circles(api, d, { Radius = 8, Delay = 1.5, Damage = 24, Color = TOYRED, Extra = if enraged then 3 else 2, Projectile = "Rocket" })
end }

P.BlockDrop = { Name = "BLOCK DROP", Cooldown = 17, Color = TOYYELLOW, Run = function(api, d, _, enraged)
	toyBlocks(api, d, if enraged then 2 else 1)
end }

P.MarchOfTheToys = { Name = "MARCH OF THE TOYS", Cooldown = 38, Color = TOY, Run = function(api, d, target, enraged)
	summon(api, d, "Velociraptor", if enraged then 4 else 3, 25, target, TOY)
end }

P.WindupRush = { Name = "WIND-UP RUSH", Cooldown = 22, Color = TOY, Rage = true, Run = function(api, d, target)
	d.Model:SetAttribute("WindUpAt", now()) -- the key on its back spins like mad (BossFx)
	chargeChain(api, d, target, 3, 36, 100, nil, TOY)
end }

-- Boingo the Bouncy
P.MarbleAvalanche = { Name = "MARBLE AVALANCHE", Cooldown = 14, Color = TOY, Run = function(api, d, _, enraged)
	rollers(api, d, { Dirs = radial(if enraged then 12 else 8), Length = 90, Width = 6, Speed = 50, Damage = 18, Style = "Marble", Color = TOY })
end }

P.JackInTheBox = { Name = "JACK-IN-THE-BOX", Cooldown = 14, Color = TOYYELLOW, Run = function(api, d, _, enraged)
	circles(api, d, { Radius = 8, Delay = 1.3, Damage = 20, Color = TOYYELLOW, Extra = if enraged then 3 else 2, Blast = "BossJack",
		OnHit = function(p)
			knockUp(api, p, 95)
		end })
end }

P.TailSpin = { Name = "TAIL SPIN", Cooldown = 17, Color = TOY, Run = function(api, d)
	spin(api, d, 3, math.max(20, size(d) * 0.75), 15, TOY)
end }

P.MegaBounce = { Name = "MEGA BOUNCE", Cooldown = 24, Color = TOYYELLOW, Rage = true, Run = function(api, d, target)
	task.spawn(function()
		for i = 1, 3 do
			if not api.Alive(d) then
				return
			end
			local t = if i == 1 then target else (randomPlayer(api, d, 120) or target)
			local r = api.Root(t)
			if not r then
				return
			end
			leap(api, d, ground(api, r.Position), 20, 30, TOYYELLOW, 55, function()
				shockRings(api, d, 1, 45, 18, TOYYELLOW)
			end, t)
			task.wait(0.2)
			while d.Scripted and api.Alive(d) do
				task.wait(0.1)
			end
			task.wait(0.6)
		end
	end)
end }

-- Ice Age ---------------------------------------------------------------------------------------------------

local function chill(api: Api)
	return function(p: Player)
		slow(api, p, 2.5, 0.5, ICE)
	end
end

-- Big Frostbite
P.Avalanche = { Name = "AVALANCHE", Cooldown = 15, Color = SNOW, Run = function(api, d, _, enraged)
	rollers(api, d, { Dirs = dirsToPlayers(api, d, 110, if enraged then 3 else 2), Length = 105, Width = 12, Speed = 40, Damage = 24, Style = "Snowball", Color = SNOW, OnHit = chill(api) })
end }

P.IceSpikes = { Name = "ICE SPIKES", Cooldown = 13, Color = ICE, Run = function(api, d, _, enraged)
	spikeLines(api, d, { Dirs = dirsToPlayers(api, d, 110, if enraged then 2 else 1), Length = 75, Step = 6, Width = 7, Interval = 0.07, Damage = 24, Style = "Ice", Color = ICE, OnHit = chill(api) })
end }

P.BlizzardBreath = { Name = "BLIZZARD BREATH", Cooldown = 16, Color = ICE, Run = function(api, d, target)
	breath(api, d, target, 46, 35, 2.4, 20, ICE, chill(api))
end }

P.DeepFreeze = { Name = "DEEP FREEZE", Cooldown = 22, Color = ICE, Rage = true, Run = function(api, d)
	circles(api, d, { Radius = 11, Delay = 1.5, Damage = 16, Color = ICE, Extra = 1,
		OnHit = function(p)
			freeze(api, p, 2.5)
		end })
end }

-- Frostwing
P.IcicleRain = { Name = "ICICLE RAIN", Cooldown = 12, Color = ICE, Run = function(api, d, _, enraged)
	circles(api, d, { Radius = 6, Delay = 1.3, Damage = 20, Color = ICE, Extra = if enraged then 4 else 3, Projectile = "Icicle" })
end }

P.FrostDive = { Name = "FROST DIVE", Cooldown = 13, Color = ICE, Run = function(api, d, target, enraged)
	dive(api, d, target, 16, if enraged then 40 else 32, ICE, function(at)
		patch(api, d, at, 14, 5, 0, ICE, "Ice", 0.5)
	end)
end }

P.Whiteout = { Name = "WHITEOUT", Cooldown = 24, Color = SNOW, Run = function(api, d)
	telegraph("Circle", { Position = ground(api, d.Root.Position), Radius = 80, Duration = 1, Color = SNOW })
	task.delay(1, function()
		for _, p in playersNear(api, d, d.Root.Position, 80) do
			blind(api, p, 3, SNOW)
			slow(api, p, 3, 0.6, SNOW)
		end
	end)
end }

P.IcePrison = { Name = "ICE PRISON", Cooldown = 22, Color = ICE, Rage = true, Run = function(api, d)
	circles(api, d, { Radius = 9, Delay = 1.4, Damage = 18, Color = ICE,
		OnHit = function(p)
			freeze(api, p, 3)
		end })
end }

-- Magma Fields ----------------------------------------------------------------------------------------------

local function lavaTrail(api: Api, d)
	return function(at: Vector3)
		patch(api, d, at, 7, 4, 10, FIRE)
	end
end

-- Volcano Rex
P.MeteorShower = { Name = "METEOR SHOWER", Cooldown = 14, Color = FIRE, Run = function(api, d, _, enraged)
	circles(api, d, { Radius = 9, Delay = 1.6, Damage = 26, Color = FIRE, Extra = if enraged then 3 else 2, Projectile = "Meteor",
		OnBlast = function(s)
			patch(api, d, s, 8, 4, 10, FIRE)
		end })
end }

P.LavaCharge = { Name = "LAVA CHARGE", Cooldown = 13, Color = FIRE, Run = function(api, d, target, enraged)
	charge(api, d, target, if enraged then 44 else 36, 80, lavaTrail(api, d), FIRE)
end }

P.MagmaRoar = { Name = "MAGMA ROAR", Cooldown = 19, Color = FIRE, Run = function(api, d, _, enraged)
	for _, p in playersNear(api, d, d.Root.Position, 45) do
		api.Stun(p, 1)
	end
	shockRings(api, d, if enraged then 3 else 2, 80, 22, FIRE)
end }

P.Eruption = { Name = "ERUPTION", Cooldown = 24, Color = FIRE, Rage = true, Run = function(api, d)
	local spots = spotsOnPlayers(api, d, 1, 120)
	for _ = 1, 10 do
		local a, r = math.random() * math.pi * 2, math.random(15, 70)
		table.insert(spots, ground(api, d.Root.Position + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)))
	end
	circles(api, d, { Spots = spots, Radius = 9, Delay = 1.8, Damage = 28, Color = FIRE, Projectile = "Meteor",
		OnBlast = function(s)
			patch(api, d, s, 8, 4, 10, FIRE)
		end })
end }

-- Obsidian Trike
P.MoltenCharge = { Name = "MOLTEN CHARGE", Cooldown = 12, Color = FIRE, Run = function(api, d, target, enraged)
	charge(api, d, target, if enraged then 46 else 38, 85, if enraged then lavaTrail(api, d) else nil, FIRE)
end }

P.LavaGeysers = { Name = "LAVA GEYSERS", Cooldown = 14, Color = FIRE, Run = function(api, d, _, enraged)
	circles(api, d, { Radius = 8, Delay = 1.3, Damage = 22, Color = FIRE, Extra = if enraged then 3 else 2, Blast = "BossGeyser", BlastStyle = "Lava",
		OnHit = function(p)
			knockUp(api, p, 85)
		end,
		OnBlast = function(s)
			patch(api, d, s, 6, 3, 10, FIRE)
		end })
end }

P.ObsidianShell = { Name = "OBSIDIAN SHELL", Cooldown = 26, Color = FIRE, Run = function(api, d)
	shell(d, 7, 0.6, C(255, 110, 30))
	shockRings(api, d, 1, 45, 16, FIRE)
end }

P.Fissure = { Name = "FISSURE", Cooldown = 20, Color = FIRE, Rage = true, Run = function(api, d)
	spikeLines(api, d, { Dirs = dirsToPlayers(api, d, 120, 2), Length = 85, Step = 7, Width = 8, Damage = 28, Style = "Obsidian", Color = FIRE,
		OnSpot = function(at)
			patch(api, d, at, 6, 4, 10, FIRE)
		end })
end }

-- Survival runs (v180) ----------------------------------------------------------------------------------------
-- One set for each boss of a run, in the colour of its light. (summon() always brings the Stalker's pups there)
local EMBER, GRAVE, BLOOD = C(255, 122, 42), C(74, 255, 176), C(255, 58, 90)
local CANDLE, VIOLET, GOLDEN = C(90, 180, 255), C(176, 106, 255), C(255, 194, 58)

-- The Bone King (night 5)
P.KingsCharge = { Name = "KING'S CHARGE", Cooldown = 13, Color = EMBER, Run = function(api, d, target, enraged)
	charge(api, d, target, if enraged then 36 else 30, 74, nil, EMBER)
end }

P.FlyingBones = { Name = "FLYING BONES", Cooldown = 12, Color = EMBER, Run = function(api, d, _, enraged)
	circles(api, d, { Radius = 7, Delay = 1.5, Damage = 20, Color = EMBER, Extra = if enraged then 2 else 1, Projectile = "Bone" })
end }

P.KingsCall = { Name = "KING'S CALL", Cooldown = 38, Color = EMBER, Run = function(api, d, target, enraged)
	summon(api, d, "HuskPup", if enraged then 4 else 3, 30, target, EMBER)
end }

P.RoyalRampage = { Name = "ROYAL STAMPEDE", Cooldown = 24, Color = EMBER, Rage = true, Run = function(api, d, target)
	chargeChain(api, d, target, 3, 32, 76, function(at)
		fx("BossSpikeBurst", at, { Radius = 6, Style = "Bone", Color = EMBER })
	end, EMBER)
end }

-- Gravehorn (night 10)
P.WarDrums = { Name = "WAR DRUMS", Cooldown = 17, Color = GRAVE, Run = function(api, d, _, enraged)
	shockRings(api, d, if enraged then 3 else 2, 75, 22, GRAVE)
end }

P.HornCharge = { Name = "HORN CHARGE", Cooldown = 12, Color = GRAVE, Run = function(api, d, target, enraged)
	charge(api, d, target, if enraged then 38 else 32, 78, nil, GRAVE)
end }

P.BoneSpikes = { Name = "BONE SPIKES", Cooldown = 14, Color = GRAVE, Run = function(api, d, _, enraged)
	spikeLines(api, d, { Dirs = dirsToPlayers(api, d, 110, if enraged then 2 else 1), Length = 75, Step = 6, Width = 7, Interval = 0.07, Damage = 24, Style = "Bone", Color = GRAVE })
end }

P.LastFlag = { Name = "WAR ROLL", Cooldown = 24, Color = GRAVE, Rage = true, Run = function(api, d)
	rollers(api, d, { Dirs = radial(7), Length = 85, Width = 10, Speed = 42, Damage = 26, Style = "Boulder", Color = GRAVE, Delay = 1.4 })
end }

-- Blood Sail (night 15)
P.BloodStep = { Name = "BLOOD STEP", Cooldown = 12, Color = BLOOD, Run = function(api, d, target, enraged)
	ghostStep(api, d, target, if enraged then 36 else 30, BLOOD)
end }

P.RedPit = { Name = "RED PIT", Cooldown = 18, Color = BLOOD, Run = function(api, d, target, enraged)
	local r = api.Root(target)
	if r then
		vortex(api, d, ground(api, r.Position), if enraged then 32 else 26, 4, 24, 12, BLOOD, 1.2)
	end
end }

P.SailSpin = { Name = "SAIL SPIN", Cooldown = 16, Color = BLOOD, Run = function(api, d)
	spin(api, d, 2.6, math.max(15, size(d) * 0.8), 14, BLOOD)
end }

P.BloodRain = { Name = "BLOOD RAIN", Cooldown = 22, Color = BLOOD, Rage = true, Run = function(api, d)
	circles(api, d, { Radius = 7, Delay = 1.5, Damage = 24, Color = BLOOD, Extra = 3, Projectile = "Bone",
		OnBlast = function(s)
			patch(api, d, s, 7, 4, 8, BLOOD)
		end })
end }

-- Tombback (night 20)
P.FallingTombs = { Name = "FALLING TOMBS", Cooldown = 13, Color = CANDLE, Run = function(api, d, _, enraged)
	circles(api, d, { Radius = 8, Delay = 1.6, Damage = 28, Color = CANDLE, Extra = if enraged then 3 else 2, Projectile = "Tomb" })
end }

P.GraveHands = { Name = "GRAVE HANDS", Cooldown = 15, Color = CANDLE, Run = function(api, d)
	circles(api, d, { Radius = 8, Delay = 1.4, Damage = 16, Color = CANDLE, Extra = 1, Blast = "BossSpikeBurst", BlastStyle = "Bone",
		OnHit = function(p)
			api.Stun(p, 1.4)
		end })
end }

P.GraveQuake = { Name = "GRAVE QUAKE", Cooldown = 18, Color = CANDLE, Run = function(api, d, _, enraged)
	shockRings(api, d, if enraged then 3 else 2, 80, 26, CANDLE)
end }

P.Graveyard = { Name = "GRAVEYARD", Cooldown = 26, Color = CANDLE, Rage = true, Run = function(api, d)
	shell(d, 6, 0.55, CANDLE)
	spikeLines(api, d, { Dirs = radial(8), Length = 70, Step = 7, Width = 8, Interval = 0.08, Damage = 28, Style = "Bone", Color = CANDLE, Delay = 1.4 })
end }

-- Old Bonecoat (night 25)
P.GhostBreath = { Name = "GHOST BREATH", Cooldown = 15, Color = VIOLET, Run = function(api, d, target)
	breath(api, d, target, 46, 34, 2.4, 20, VIOLET, function(p)
		slow(api, p, 2, 0.6, VIOLET)
	end)
end }

P.TuskSpikes = { Name = "TUSK SPIKES", Cooldown = 13, Color = VIOLET, Run = function(api, d, _, enraged)
	spikeLines(api, d, { Dirs = dirsToPlayers(api, d, 115, if enraged then 3 else 2), Length = 85, Step = 6, Width = 8, Interval = 0.06, Damage = 28, Style = "Bone", Color = VIOLET })
end }

P.BigStomp = { Name = "BIG STOMP", Cooldown = 17, Color = VIOLET, Run = function(api, d, target)
	local r = api.Root(target)
	if r then
		leap(api, d, ground(api, r.Position), 17, 32, VIOLET, 20, nil, target)
	end
end }

P.BoneCoat = { Name = "BONE COAT", Cooldown = 26, Color = VIOLET, Rage = true, Run = function(api, d)
	shell(d, 7, 0.5, VIOLET)
	circles(api, d, { Radius = 8, Delay = 1.6, Damage = 28, Color = VIOLET, Extra = 3, Projectile = "Bone" })
end }

-- The Hollow Lord (night 30)
P.Scythe = { Name = "GREAT SCYTHE", Cooldown = 13, Color = GOLDEN, Run = function(api, d)
	spin(api, d, 2.4, 19, 20, GOLDEN)
end }

P.FallingStars = { Name = "FALLING STARS", Cooldown = 13, Color = GOLDEN, Run = function(api, d, _, enraged)
	circles(api, d, { Radius = 8, Delay = 1.6, Damage = 28, Color = GOLDEN, Extra = if enraged then 3 else 2, Projectile = "Star" })
end }

P.LordStep = { Name = "DARK STEP", Cooldown = 14, Color = GOLDEN, Run = function(api, d, target, enraged)
	ghostStep(api, d, target, if enraged then 42 else 34, GOLDEN)
end }

P.LordsCall = { Name = "LAST CALL", Cooldown = 36, Color = GOLDEN, Run = function(api, d, target, enraged)
	summon(api, d, "HuskPup", if enraged then 4 else 3, 30, target, GOLDEN)
end }

P.BurningCrown = { Name = "BURNING CROWN", Cooldown = 24, Color = GOLDEN, Rage = true, Run = function(api, d)
	spikeLines(api, d, { Dirs = radial(8), Length = 80, Step = 7, Width = 8, Interval = 0.07, Damage = 30, Style = "Obsidian", Color = GOLDEN, Delay = 1.4 })
	task.delay(2.2, function()
		if api.Alive(d) then
			shockRings(api, d, 2, 80, 26, GOLDEN)
		end
	end)
end }

-- Which powers each boss gets (night boss id first, then Apex species). The Rage one only once enraged.
local SETS: { [string]: { Power } } = {
	ThornjawRex = { P.VineSnare, P.ThornVolley, P.RaptorCall, P.JungleStampede },
	MossbackMatriarch = { P.SporeBloom, P.Timber, P.RootQuake, P.ForestsWrath },
	CaptainSnapjaw = { P.CannonBarrage, P.TidalWave, P.CrewToMe, P.DeathRoll },
	GhostsailSpino = { P.Whirlpool, P.GeyserBurst, P.GhostStep, P.AnchorStorm },
	GummyKing = { P.GumdropBombs, P.CaramelFlood, P.RoyalStomp, P.SugarRush },
	SirJawbreaker = { P.CandyCaneSpikes, P.SprinkleStorm, P.HardCandyShell, P.JawbreakerRoll },
	WindupTyrant = { P.ToyRockets, P.BlockDrop, P.MarchOfTheToys, P.WindupRush },
	BoingoBronto = { P.MarbleAvalanche, P.JackInTheBox, P.TailSpin, P.MegaBounce },
	FrostbiteMammoth = { P.Avalanche, P.IceSpikes, P.BlizzardBreath, P.DeepFreeze },
	Frostwing = { P.IcicleRain, P.FrostDive, P.Whiteout, P.IcePrison },
	VolcanoRex = { P.MeteorShower, P.LavaCharge, P.MagmaRoar, P.Eruption },
	ObsidianTrike = { P.MoltenCharge, P.LavaGeysers, P.ObsidianShell, P.Fissure },
	-- survival runs (v180)
	HuskKing = { P.KingsCharge, P.FlyingBones, P.KingsCall, P.RoyalRampage },
	HuskHorn = { P.WarDrums, P.HornCharge, P.BoneSpikes, P.LastFlag },
	HuskSail = { P.BloodStep, P.RedPit, P.SailSpin, P.BloodRain },
	HuskTomb = { P.FallingTombs, P.GraveHands, P.GraveQuake, P.Graveyard },
	HuskBone = { P.GhostBreath, P.TuskSpikes, P.BigStomp, P.BoneCoat },
	HuskLord = { P.Scythe, P.FallingStars, P.LordStep, P.LordsCall, P.BurningCrown },
	-- Apex dinos
	TyrannusRex = { P.TyrantCharge, P.QuakeRoar, P.CallThePack },
	HollowTitan = { P.Earthsplitter, P.BoulderRain, P.QuakeRoar },
	Cinderwing = { P.Firestorm, P.EmberDive, P.TerrorHowl },
}

BossPowers.Sets = SETS

function BossPowers.Has(d): boolean
	local id = d.Model:GetAttribute("Boss")
	return (type(id) == "string" and SETS[id] ~= nil) or (d.Def.Danger == "Apex" and SETS[d.Species] ~= nil)
end

-- Run one power by name right now (admin / debug testing).
function BossPowers.Force(api: Api, d, target: Player, name: string): boolean
	local id = d.Model:GetAttribute("Boss")
	local set = (type(id) == "string" and SETS[id]) or SETS[d.Species]
	for _, power in set or {} do
		if power.Name == name or string.upper(name) == power.Name then
			announce(d, power.Name, power.Color)
			local ok, err = pcall(power.Run, api, d, target, d.Model:GetAttribute("BossEnraged") == true)
			if not ok then
				warn("[BossPowers]", power.Name, err)
				d.Scripted = false
			end
			return ok
		end
	end
	return false
end

-- Called every think tick while the boss is fighting `target`.
function BossPowers.Think(api: Api, d, target: Player, dist: number)
	if d.Scripted or (d.Model:GetAttribute("StunnedUntil") or 0) > now() then
		return
	end
	local id = d.Model:GetAttribute("Boss")
	local set = (type(id) == "string" and SETS[id]) or SETS[d.Species]
	if not set or dist > 130 then
		return
	end
	local hp = (d.Model:GetAttribute("Health") or 1) / math.max(1, d.Model:GetAttribute("MaxHealth") or 1)
	local enraged = hp < 0.5
	d.PowerCooldowns = d.PowerCooldowns or {}
	if enraged and not d.Model:GetAttribute("BossEnraged") then
		d.Model:SetAttribute("BossEnraged", true)
		d.Model:SetAttribute("SpeedMult", (d.Model:GetAttribute("SpeedMult") or 1) * 1.15)
		d.Model:SetAttribute("RoarAt", now())
		Net.Get("Feed"):FireAllClients({ Text = `{d.Model:GetAttribute("DisplayName") or d.Def.DisplayName} is ENRAGED!`, Color = RED })
		fx("BossPower", d.Root.Position, { Name = "ENRAGED", Color = RED, Model = d.Model })
		d.NextPower = os.clock() + 1.5 -- the rage power comes right after
	end
	if os.clock() < (d.NextPower or 0) then
		return
	end
	-- the rage power first whenever it's ready, otherwise the first ready power in a shuffled order
	local order = {}
	for _, power in set do
		if not power.Rage or enraged then
			table.insert(order, power)
		end
	end
	for i = #order, 2, -1 do
		local j = math.random(1, i)
		order[i], order[j] = order[j], order[i]
	end
	table.sort(order, function(a, b)
		return (a.Rage and 1 or 0) > (b.Rage and 1 or 0)
	end)
	local cdMul = if enraged then 0.65 else 1
	for _, power in order do
		if os.clock() >= (d.PowerCooldowns[power.Name] or 0) then
			d.PowerCooldowns[power.Name] = os.clock() + power.Cooldown * cdMul
			d.NextPower = os.clock() + (if enraged then 3.5 else 5.5)
			announce(d, power.Name, power.Color)
			local ok, err = pcall(power.Run, api, d, target, enraged)
			if not ok then
				warn("[BossPowers]", power.Name, err)
				d.Scripted = false
			end
			return
		end
	end
end

-- v132: the building blocks, for regular creatures' moves (CreatureMoves). Lib.Quiet(fn, ...) runs a
-- helper with soft warnings (the boss warn sound is for bosses).
BossPowers.Lib = {
	Telegraph = telegraph, Pose = pose, PlayersNear = playersNear, Ground = ground, Slow = slow, Freeze = freeze,
	Blind = blind, Circles = circles, Patch = patch, Charge = charge, ShockRings = shockRings, Rollers = rollers,
	Vortex = vortex, Spin = spin, Shell = shell, Breath = breath, Leap = leap, GhostStep = ghostStep,
	SpikeLines = spikeLines, -- v135 (the Yeti's ice spikes)
	Track = track, -- v137 warnings that follow a player, then lock
	ToyBlocks = toyBlocks, -- v137 (the Toy Shadowback's BLOCK DROP)
	SpikeBurst = function(pos: Vector3, radius: number, style: string)
		fx("BossSpikeBurst", pos, { Radius = radius, Style = style })
	end,
	Quiet = function(fn, ...)
		quiet += 1
		local ok, err = pcall(fn, ...)
		quiet -= 1
		if not ok then
			warn("[CreatureMoves]", err)
		end
	end,
}

return BossPowers
