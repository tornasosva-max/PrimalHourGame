-- CreatureMoves (v132): every wild creature has its own signature moves, so a fight is more than "it
-- runs at you and bites". Triceratops charge, ankylosaurs spin their clubs and shake the ground, raptor
-- packs howl and pounce, compys latch onto your back, pteranodons dive-bomb, crocs death-roll...
--
-- Every move is TELEGRAPHED (like boss powers, but smaller): the creature shouts the move's name (CreatureFx
-- shows it over its head, in its own voice), crouches / rears up, and a warning circle or lane appears on
-- the ground before it lands. Dodge a charge and the creature crashes: it stands DIZZY for a moment and
-- takes extra damage (DamageService) - the reward for reading the move.
--
-- DinoService.think calls CreatureMoves.Think(api, d, target, dist): true when a move started this tick
-- (the dino then skips its plain chase / bite). Themed biomes recolour (and some rename) the moves; Woolly
-- (Ice Age) creatures' hits also chill you (slow). Bosses / Apex use BossPowers instead; pets, summoned
-- minions and cave dinos (which have their own abilities) don't use these.
-- Client side: Controllers/CreatureFx ("CreatureMove", "CreatureImpact", "CreatureBlast", "CreatureSlash",
-- "CreatureSplat") and BossFx for the ground warnings (Quiet telegraphs).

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

-- Charges ------------------------------------------------------------------------------------------------

type RushOpts = {
	Windup: number, Speed: number, Width: number, Damage: number, Knock: number, Up: number,
	Over: number?, Min: number?, Max: number, Dizzy: number?, Color: Color3, Style: string?, Stop: boolean?,
	Trail: ((Vector3) -> ())?, OnHit: ((Player) -> ())?,
}

-- A telegraphed run along a lane at the target (the lane is fixed when it's shown: sidestep it!).
-- Rams everyone in the way; one that hits nobody crashes and stands dizzy.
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
	local length = clearLength(api, from, dir, math.clamp(v.Magnitude + (o.Over or 12), o.Min or 16, o.Max))
	if length < 10 then
		return false
	end
	telegraph("Line", { Position = Lib.Ground(api, from), Direction = dir, Length = length, Width = o.Width, Duration = o.Windup, Color = o.Color })
	Lib.Pose(d, "Windup", o.Windup)
	d.HoldToken = nil
	d.Scripted = true
	d.Orient.CFrame = CFrame.lookAt(Vector3.zero, dir)
	d.Align.Position = d.Root.Position
	d.Align.MaxVelocity = 0.01
	task.delay(o.Windup, function()
		if not api.Alive(d) then
			d.Scripted = false
			return
		end
		attack(d, o.Style or "Headbutt")
		local duration = length / o.Speed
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
	end)
	return true
end

type HopOpts = {
	Radius: number, Windup: number, Air: number, Height: number, Damage: number, Color: Color3,
	Knock: number?, Up: number?, Style: string?, OnHit: ((Player) -> ())?, After: (() -> ())?,
	Sound: string?, -- v136: Audio.Fx key played on landing
}

-- Crouch, then leap onto a spot (warning circle first); whoever is under it when it lands gets hit.
local function hop(api, d, at: Vector3, o: HopOpts)
	telegraph("Circle", { Position = at, Radius = o.Radius, Duration = o.Windup + o.Air, Color = o.Color })
	hold(d, at - d.Root.Position, o.Windup + o.Air + 2)
	local token = d.HoldToken
	Lib.Pose(d, "Windup", o.Windup)
	task.delay(o.Windup, function()
		if not api.Alive(d) then
			return
		end
		Lib.Pose(d, "Pounce", o.Air + 0.3)
		local from = d.Root.Position
		local to = at + Vector3.new(0, hip(d), 0)
		local t0 = os.clock()
		while os.clock() - t0 < o.Air and api.Alive(d) do
			local k = (os.clock() - t0) / o.Air
			d.Align.Position = from:Lerp(to, k) + Vector3.new(0, o.Height * 4 * k * (1 - k), 0)
			d.Align.MaxVelocity = 300
			RunService.Heartbeat:Wait()
		end
		if api.Alive(d) then
			d.Align.Position = to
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
		-- (a move that took over from here - a latch - owns the dino now)
		if d.HoldToken == token then
			d.HoldToken = nil
			d.Scripted = false
		end
	end)
end

-- spots for lobbed things: on the target (where it's running to) plus `extra` round it
local function spotsAround(api, target: Player, extra: number, spread: number): { Vector3 }
	local r = api.Root(target)
	if not r then
		return {}
	end
	local spots = { Lib.Ground(api, r.Position + flat(r.AssemblyLinearVelocity) * 0.35) }
	for _ = 1, extra do
		local a = rng:NextNumber(0, math.pi * 2)
		table.insert(spots, Lib.Ground(api, r.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(spread * 0.5, spread)))
	end
	return spots
end

local function fanDirs(dir: Vector3, n: number, spread: number): { Vector3 }
	local out = {}
	for i = 1, n do
		local a = if n == 1 then 0 else math.rad(-spread + (i - 1) * (spread * 2 / (n - 1)))
		table.insert(out, (CFrame.Angles(0, a, 0) * dir).Unit)
	end
	return out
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
}

local M: { [string]: Move } = {}

-- Parasaurolophus: blows its crest - a sonic honk that throws you back and rings your ears
M.HonkBlast = {
	Name = "HONK BLAST", Names = { Pirate = "PENGUIN SQUAWK", Candy = "GUMMY HONK", Ice = "FROST HONK" },
	Color = C(255, 200, 90), Cooldown = 10, Max = 24,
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

-- Gallimimus: kicks a cloud of sand back at whoever chases it
M.SandKick = {
	Name = "SAND KICK", Names = { Candy = "SUGAR KICK", Ice = "SNOW KICK" },
	Color = SAND, Cooldown = 8, Max = 16,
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

-- Gallimimus (cornered) / Terror Bird: a blur of a dash straight through you, kicking on the way past
M.DashKick = {
	Name = "DASH KICK", Names = { Pirate = "BEAK DASH" },
	Color = ORANGE, Cooldown = 11, Max = 24,
	When = function(api, d)
		return (d.Model:GetAttribute("HurtAt") or 0) > now() - 6
	end,
	Run = function(api, d, target, dist, color)
		return rush(api, d, target, { Windup = 0.6, Speed = 85, Width = 6, Damage = 10, Knock = 45, Up = 25, Over = 18, Max = 45, Color = color, Style = "Swipe" })
	end,
}

-- Pachycephalosaurus: paws the ground, then a full-speed dome ram. Miss and it bonks itself silly.
M.DomeRam = {
	Name = "DOME RAM", Names = { Toy = "WIND-UP RAM", Candy = "GUMDROP RAM", Ice = "WOOLLY RAM" },
	Color = ORANGE, Cooldown = 8, Min = 9, Max = 45,
	Run = function(api, d, target, dist, color)
		return rush(api, d, target, {
			Windup = 0.9, Speed = 70, Width = 7, Damage = 16, Knock = 75, Up = 45, Over = 12, Max = 50, Dizzy = 2.5, Color = color,
			OnHit = function(p)
				api.Stun(p, 0.6)
			end,
		})
	end,
}

-- Triceratops / Archelon: the big one - a long, heavy charge. Sidestep and it crashes, dizzy.
M.HornCharge = {
	Name = "HORN CHARGE", Names = { Pirate = "SHELL RAM", Candy = "GUMMY STAMPEDE", Toy = "TOY TRUCK CHARGE", Ice = "WOOLLY STAMPEDE" },
	Color = RED, Cooldown = 11, Min = 14, Max = 70,
	Run = function(api, d, target, dist, color)
		return rush(api, d, target, { Windup = 1.1, Speed = 62, Width = 12, Damage = 28, Knock = 85, Up = 45, Over = 20, Max = 75, Dizzy = 3, Color = color })
	end,
}

-- Triceratops: scoops you up on its horns and flings you into the air
M.HornToss = {
	Name = "HORN TOSS", Names = { Pirate = "FLIPPER FLING" },
	Color = ORANGE, Cooldown = 7, Max = 19,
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
			fx("CreatureImpact", at, { Radius = 7.5, Color = color })
			for _, p in Lib.PlayersNear(api, d, at, 7.5) do
				hit(api, d, p, 18)
				api.Knock(p, dir * 25 + Vector3.new(0, 85, 0))
			end
		end)
		return true
	end,
}

-- Ankylosaurus: spins on the spot, club out - get clear!
M.ClubSpin = {
	Name = "CLUB SPIN", Names = { Toy = "SPINNING TOP", Candy = "LOLLIPOP SPIN" },
	Color = ORANGE, Cooldown = 11, Max = 18,
	Run = function(api, d, target, dist, color)
		hold(d, nil, 2.6)
		Lib.Quiet(Lib.Spin, api, d, 1.6, 15, 12, color, 0.4)
		return true
	end,
}

-- Ankylosaurus: slams the club down - a shockwave races out across the ground. Jump it!
M.TailQuake = {
	Name = "TAIL QUAKE", Names = { Ice = "ICE QUAKE" },
	Color = C(230, 150, 60), Cooldown = 13, Min = 8, Max = 40,
	Run = function(api, d, target, dist, color)
		hold(d, dirTo(api, d, target), 2.2)
		Lib.Quiet(Lib.ShockRings, api, d, 1, 34, 14, color)
		return true
	end,
}

-- Ankylosaurus: hurt, it hunkers down behind its armour for a few seconds (glows; shots barely scratch it)
M.ArmorUp = {
	Name = "ARMOR UP!", Names = { Candy = "HARD CANDY SHELL!", Toy = "PLASTIC SHELL!" },
	Color = C(200, 200, 220), Cooldown = 22,
	When = function(api, d)
		local hp, max = d.Model:GetAttribute("Health") or 1, d.Model:GetAttribute("MaxHealth") or 1
		return (d.Model:GetAttribute("HurtAt") or 0) > now() - 1.5 and hp / math.max(max, 1) < 0.75
	end,
	Run = function(api, d, target, dist, color)
		hold(d, nil, 1.4)
		Lib.Pose(d, "Power", 0.8)
		Lib.Shell(d, 4, 0.7, color)
		return true
	end,
}

-- Dilophosaurus: frill flares open and it sprays venom in a cone (blinds)
M.FrillFlare = {
	Name = "FRILL FLARE", Names = { Candy = "GUMMY GOO", Ice = "FROST SPRAY" },
	Color = VENOM, Cooldown = 10, Max = 16,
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

-- Dilophosaurus: lobs three venom globs that leave stinging puddles
M.VenomVolley = {
	Name = "VENOM VOLLEY", Names = { Candy = "JELLY BEAN BARRAGE", Ice = "ICICLE VOLLEY" },
	Color = VENOM, Cooldown = 12, Min = 12, Max = 40,
	Run = function(api, d, target, dist, color)
		local spots = spotsAround(api, target, 2, 12)
		if #spots == 0 then
			return false
		end
		hold(d, dirTo(api, d, target), 0.8)
		attack(d, "Bite")
		local style = if theme(d) == "Candy" then "Gumdrop" elseif theme(d) == "Ice" then "Icicle" else nil
		Lib.Quiet(Lib.Circles, api, d, {
			Spots = spots, Radius = 5, Delay = 1.2, Damage = 10, Color = color, Projectile = style or "Glob",
			Blast = "CreatureSplat", From = d.Root.Position + Vector3.new(0, size(d) * 0.5, 0),
			OnBlast = function(s)
				Lib.Patch(api, d, s, 5, 3, 6, color)
			end,
		})
		return true
	end,
}

-- Compsognathus: chirps for backup - two more compys burst out of the undergrowth
-- per-pack call cooldown, kept OUTSIDE the pack list (the list is iterated as members)
local callAt: { [any]: number } = setmetatable({}, { __mode = "k" }) :: any
M.SwarmCall = {
	Name = "SWARM CALL", Names = { Candy = "SUGAR RUSH", Toy = "WIND-UP SQUAD" },
	Color = C(150, 230, 90), Cooldown = 30, Max = 45,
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

-- Compsognathus: leaps onto your back and nibbles. Jump to shake it off!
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
			Radius = 4, Windup = 0.45, Air = 0.4, Height = 5, Damage = 3, Color = color,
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
					if d.HoldToken == mine then
						d.HoldToken = nil
						d.Scripted = false
					end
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

-- Pteranodon / Giant Parrot: a marked spot, a screech, then a dive-bomb onto it
M.DiveBomb = {
	Name = "DIVE BOMB", Names = { Pirate = "PARROT DIVE", Candy = "SPRINKLE DIVE" },
	Color = RED, Cooldown = 9, Max = 95,
	Run = function(api, d, target, dist, color)
		local r = api.Root(target)
		if not r then
			return false
		end
		local spot = Lib.Ground(api, r.Position)
		telegraph("Circle", { Position = spot, Radius = 8, Duration = 1.25, Color = color })
		hold(d, spot - d.Root.Position, 3)
		task.delay(0.55, function()
			if not api.Alive(d) then
				return
			end
			Lib.Pose(d, "Dive", 0.8)
			local from = d.Root.Position
			local to = spot + Vector3.new(0, 2.5, 0)
			local t0 = os.clock()
			while os.clock() - t0 < 0.7 and api.Alive(d) do
				local k = ((os.clock() - t0) / 0.7) ^ 1.6
				d.Align.Position = from:Lerp(to, k)
				d.Align.MaxVelocity = 260
				RunService.Heartbeat:Wait()
			end
			if not api.Alive(d) then
				return
			end
			attack(d, "Bite")
			fx("CreatureImpact", spot, { Radius = 8, Color = color })
			api.Shake(spot, 0.35, 60)
			for _, p in Lib.PlayersNear(api, d, spot, 8) do
				hit(api, d, p, 14)
				knockAway(api, p, spot, 35, 45)
			end
			local up = flat(to - from)
			d.Align.Position = to + Vector3.new(0, 28, 0) + (if up.Magnitude > 0.1 then up.Unit * 25 else Vector3.zero)
			d.Align.MaxVelocity = 60
			task.wait(0.5)
			d.HoldToken = nil
			d.Scripted = false
		end)
		return true
	end,
}

-- Pteranodon / Giant Parrot: hovers and beats its wings - a gust that blows you right back
M.WingGust = {
	Name = "WING GUST", Names = { Pirate = "FEATHER GUST", Ice = "BLIZZARD GUST" },
	Color = C(200, 230, 255), Cooldown = 12, Max = 40,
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

-- Velociraptor pack leader: a howl - the whole pack goes into a frenzy (faster, bites quicker) for a while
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

-- Velociraptor: a marked leap that pins you to the ground for a moment
M.PouncePin = {
	Name = "POUNCE PIN", Names = { Toy = "SPRING POUNCE", Candy = "GUMMY POUNCE" },
	Color = RED, Cooldown = 9, Min = 9, Max = 24,
	Run = function(api, d, target, dist, color)
		local r = api.Root(target)
		if not r then
			return false
		end
		hop(api, d, Lib.Ground(api, r.Position), {
			Radius = 5, Windup = 0.55, Air = 0.45, Height = 7, Damage = 9, Color = color, Style = "Swipe",
			OnHit = function(p)
				api.Stun(p, 0.7)
			end,
		})
		return true
	end,
}

-- Utahraptor / Bone Buccaneer: three fast slashes stepping forward, the last one knocks you flying
M.ClawCombo = {
	Name = "CLAW COMBO", Names = { Pirate = "CUTLASS COMBO" },
	Color = RED, Cooldown = 8, Max = 13,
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

-- Utahraptor: leaps over you to land BEHIND you (watch the circle at your back), then slashes
M.FlankLeap = {
	Name = "FLANK LEAP", Names = { Pirate = "BOARDING LEAP" },
	Color = RED, Cooldown = 11, Min = 8, Max = 28,
	Run = function(api, d, target, dist, color)
		local r = api.Root(target)
		if not r then
			return false
		end
		local behind = r.Position - flat(r.CFrame.LookVector).Unit * 7
		hop(api, d, Lib.Ground(api, behind), {
			Radius = 6, Windup = 0.5, Air = 0.55, Height = 12, Damage = 10, Color = color, Style = "Swipe",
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

-- Shadowback: melts into the dark and comes out right behind you
M.ShadowAmbush = {
	Name = "SHADOW AMBUSH", Color = SHADOW, Cooldown = 15, Min = 18, Max = 80,
	Run = function(api, d, target, dist, color)
		Lib.Quiet(Lib.GhostStep, api, d, target, 38, color)
		return true
	end,
}

-- Shadowback: a sudden lunge with its jaws open. Dodge it and it stumbles.
M.JawLunge = {
	Name = "JAW LUNGE", Color = RED, Cooldown = 9, Min = 12, Max = 40,
	Run = function(api, d, target, dist, color)
		return rush(api, d, target, { Windup = 0.8, Speed = 85, Width = 10, Damage = 36, Knock = 55, Up = 25, Over = 6, Max = 45, Dizzy = 2, Color = color, Style = "Bite", Stop = true })
	end,
}

-- Glowjaw: its lure flashes - a glowing whirl drags you towards its jaws
M.LureFlash = {
	Name = "LURE FLASH", Color = GLOW, Cooldown = 15, Max = 40,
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

-- Glowjaw / Deinosuchus: a tail slap that sends waves rolling at you
M.TailSplash = {
	Name = "TAIL SPLASH", Names = { Pirate = "TIDAL SLAP" },
	Color = WATER, Cooldown = 12, Max = 45,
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

-- Therizinosaurus: whirls with its huge claws out
M.ClawWhirl = {
	Name = "CLAW WHIRL", Color = RED, Cooldown = 12, Max = 18,
	Run = function(api, d, target, dist, color)
		hold(d, nil, 2.6)
		Lib.Quiet(Lib.Spin, api, d, 1.6, 16, 12, color, 0.3)
		return true
	end,
}

-- Therizinosaurus: three long scythe-claw slashes fanned out in front (stand between the lanes!)
M.ScytheSlash = {
	Name = "SCYTHE SLASH", Color = RED, Cooldown = 8, Max = 24,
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

-- Gigantopithecus (Shipwreck Bay): beats the ground - shockwaves to jump
M.GroundPound = {
	Name = "GROUND POUND", Color = C(190, 130, 70), Cooldown = 12, Max = 30,
	Run = function(api, d, target, dist, color)
		hold(d, dirTo(api, d, target), 2.6)
		Lib.Quiet(Lib.ShockRings, api, d, 2, 36, 14, color)
		return true
	end,
}

-- Gigantopithecus: hurls cannonballs it found in the wreck
M.CannonballToss = {
	Name = "CANNONBALL TOSS", Color = C(255, 170, 70), Cooldown = 11, Min = 14, Max = 60,
	Run = function(api, d, target, dist, color)
		local spots = spotsAround(api, target, 1, 10)
		if #spots == 0 then
			return false
		end
		hold(d, dirTo(api, d, target), 1.0)
		attack(d, "Swipe")
		Lib.Quiet(Lib.Circles, api, d, { Spots = spots, Radius = 7, Delay = 1.3, Damage = 18, Color = color, Projectile = "Cannonball", From = d.Root.Position + Vector3.new(0, size(d) * 0.6, 0) })
		return true
	end,
}

-- Ashborn Carnotaurus: a charge that leaves a trail of fire behind it
M.BlazingCharge = {
	Name = "BLAZING CHARGE", Color = FIRE, Cooldown = 12, Min = 14, Max = 70,
	Run = function(api, d, target, dist, color)
		return rush(api, d, target, {
			Windup = 0.9, Speed = 78, Width = 11, Damage = 30, Knock = 70, Up = 35, Over = 18, Max = 70, Dizzy = 2, Color = color,
			Trail = function(pos)
				Lib.Patch(api, d, pos, 6, 3, 10, FIRE)
			end,
		})
	end,
}

-- Deinosuchus / Megalodon: a lunge that grabs you and rolls - you're stuck until it lets go
M.DeathRoll = {
	Name = "DEATH ROLL", Names = { Pirate = "SHARK BITE" },
	Color = RED, Cooldown = 13, Max = 22,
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

-- Mire Wraith: will-o'-wisps flicker round you, then pop
M.WispLights = {
	Name = "WISP LIGHTS", Color = GHOST, Cooldown = 14, Max = 50,
	Run = function(api, d, target, dist, color)
		local spots = spotsAround(api, target, 2, 10)
		if #spots == 0 then
			return false
		end
		Lib.Pose(d, "Power", 0.7)
		Lib.Quiet(Lib.Circles, api, d, {
			Spots = spots, Radius = 5, Delay = 1.4, Damage = 12, Color = color, Blast = "CreatureSplat", BlastStyle = "Wisp",
			OnHit = function(p)
				Lib.Blind(api, p, 1, color)
			end,
		})
		return true
	end,
}

-- Mire Wraith: fades away and strikes from behind
M.FadeStrike = {
	Name = "FADE STRIKE", Color = GHOST, Cooldown = 12, Min = 14, Max = 45,
	Run = function(api, d, target, dist, color)
		Lib.Quiet(Lib.GhostStep, api, d, target, 14, color)
		return true
	end,
}

-- v135 biome creatures ------------------------------------------------------------------------------------
-- (not dinosaurs: Config.Dinos Creature = true; they never get a biome theme, so their own colours always show)

local PINK = C(255, 110, 170)
local GRAPE = C(200, 120, 255)
local TOYRED = C(255, 70, 60)
local ICE = C(150, 225, 255)
local SNOW = C(235, 245, 255)
local ASH = C(120, 110, 110)
local LAVA = C(255, 120, 30)
local FERN = C(110, 200, 80)

local function hurtBelow(d, frac: number): boolean
	local hp, max = d.Model:GetAttribute("Health") or 1, d.Model:GetAttribute("MaxHealth") or 1
	return hp / math.max(max, 1) < frac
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

-- Glyptodon: tucks into its shell and bowls along a lane like a boulder. Sidestep it and it rolls into a daze.
M.RollOut = {
	Name = "ROLL OUT", Color = C(230, 190, 120), Cooldown = 10, Min = 10, Max = 55,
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
		return (d.Model:GetAttribute("HurtAt") or 0) > now() - 1.5 and hurtBelow(d, 0.7)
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
	Name = "CLUB THUMP", Color = C(220, 160, 90), Cooldown = 13, Max = 30,
	Run = function(api, d, target, dist, color)
		hold(d, dirTo(api, d, target), 2.2)
		d.Model:SetAttribute("SweepAt", now())
		Lib.Quiet(Lib.ShockRings, api, d, 1, 28, 14, color)
		return true
	end,
}

-- Smilodon: melts into the ferns and comes out right behind you
M.Prowl = {
	Name = "PROWL", Color = FERN, Cooldown = 14, Min = 12, Max = 70, Sound = "TigerPurr",
	Run = function(api, d, target, dist, color)
		fx("CreatureImpact", Lib.Ground(api, d.Root.Position), { Radius = 5, Color = color, Leaves = true })
		Lib.Quiet(Lib.GhostStep, api, d, target, 20, color)
		return true
	end,
}

-- Smilodon: a huge marked pounce; whoever it lands on is pinned under its paws
M.SabrePounce = {
	Name = "SABRE POUNCE", Color = RED, Cooldown = 9, Min = 8, Max = 30,
	Run = function(api, d, target, dist, color)
		local r = api.Root(target)
		if not r then
			return false
		end
		hop(api, d, Lib.Ground(api, r.Position + flat(r.AssemblyLinearVelocity) * 0.25), {
			Radius = 6, Windup = 0.6, Air = 0.5, Height = 10, Damage = 16, Color = color, Style = "Swipe",
			OnHit = function(p)
				api.Stun(p, 1.0)
				local pr = api.Root(p)
				if pr then
					fx("CreatureSlash", pr.Position, { Direction = flat(d.Root.CFrame.LookVector), Radius = 5, Color = color })
				end
			end,
		})
		return true
	end,
}

-- Gummy Bear: jumps high and lands belly first - a big wobbly splat that leaves sticky jelly behind
M.BellyFlop = {
	Name = "BELLY FLOP", Color = PINK, Cooldown = 10, Max = 34,
	Run = function(api, d, target, dist, color)
		local r = api.Root(target)
		if not r then
			return false
		end
		local at = Lib.Ground(api, r.Position)
		hop(api, d, at, {
			Radius = 10, Windup = 0.7, Air = 0.75, Height = 16, Damage = 20, Color = color, Knock = 45, Up = 35, Style = "Headbutt", Sound = "GummySquish",
			After = function()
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
		local spots = spotsAround(api, target, 2, 12)
		if #spots == 0 then
			return false
		end
		hold(d, dirTo(api, d, target), 0.9)
		attack(d, "Swipe")
		Lib.Quiet(Lib.Circles, api, d, {
			Spots = spots, Radius = 5.5, Delay = 1.3, Damage = 12, Color = color, Projectile = "Gumdrop", Blast = "CreatureSplat",
			From = d.Root.Position + Vector3.new(0, size(d) * 0.6, 0),
			OnBlast = function(s)
				Lib.Patch(api, d, s, 5, 3, 0, color, "Goo", 0.55)
			end,
		})
		return true
	end,
}

-- Gummy Bear: badly hurt, it wobbles and splits - two little gummy bears pop off and join the fight
M.GummySplit = {
	Name = "GUMMY SPLIT!", Color = PINK, Cooldown = 999,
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
	Name = "SONIC SCREECH", Color = GRAPE, Cooldown = 12, Max = 45,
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

-- Jelly Bat: a swooping bite that drinks a bit of your health back into the bat
M.SugarSwoop = {
	Name = "SUGAR SWOOP", Color = C(255, 90, 160), Cooldown = 9, Max = 95,
	Run = function(api, d, target, dist, color)
		local r = api.Root(target)
		if not r then
			return false
		end
		local spot = Lib.Ground(api, r.Position)
		telegraph("Circle", { Position = spot, Radius = 6, Duration = 1.1, Color = color })
		hold(d, spot - d.Root.Position, 3)
		task.delay(0.5, function()
			if not api.Alive(d) then
				return
			end
			Lib.Pose(d, "Dive", 0.8)
			local from = d.Root.Position
			local to = spot + Vector3.new(0, 2.5, 0)
			local t0 = os.clock()
			while os.clock() - t0 < 0.6 and api.Alive(d) do
				d.Align.Position = from:Lerp(to, ((os.clock() - t0) / 0.6) ^ 1.6)
				d.Align.MaxVelocity = 260
				RunService.Heartbeat:Wait()
			end
			if not api.Alive(d) then
				return
			end
			attack(d, "Bite")
			fx("CreatureImpact", spot, { Radius = 6, Color = color })
			for _, p in Lib.PlayersNear(api, d, spot, 6) do
				hit(api, d, p, 10)
				heal(d, 20)
				local pr = api.Root(p)
				if pr then
					fx("CreatureSplat", pr.Position, { Radius = 3, Color = color })
				end
			end
			local up = flat(to - from)
			d.Align.Position = to + Vector3.new(0, 26, 0) + (if up.Magnitude > 0.1 then up.Unit * 22 else Vector3.zero)
			d.Align.MaxVelocity = 60
			task.wait(0.5)
			d.HoldToken = nil
			d.Scripted = false
		end)
		return true
	end,
}

-- Squeaky Toad: BOING - a huge bounce from far away onto a marked spot
M.BoingHop = {
	Name = "BOING!", Color = C(255, 210, 60), Cooldown = 8, Min = 10, Max = 45,
	Run = function(api, d, target, dist, color)
		local r = api.Root(target)
		if not r then
			return false
		end
		hop(api, d, Lib.Ground(api, r.Position + flat(r.AssemblyLinearVelocity) * 0.3), {
			Radius = 8, Windup = 0.55, Air = 0.8, Height = 20, Damage = 14, Color = color, Up = 55, Knock = 20, Style = "Headbutt",
		})
		sound(api, d, "Boing", 0.5) -- the spring goes as it leaves the ground
		return true
	end,
}

-- Squeaky Toad: a long sticky tongue shoots down a lane and yanks the first person it touches right in
M.TongueYank = {
	Name = "TONGUE YANK", Color = PINK, Cooldown = 10, Min = 8, Max = 30,
	Run = function(api, d, target, dist, color)
		local dir = dirTo(api, d, target)
		if not dir then
			return false
		end
		local from = Lib.Ground(api, d.Root.Position)
		local len = math.clamp(dist + 4, 12, 32)
		hold(d, dir, 1.3)
		Lib.Pose(d, "Windup", 0.6)
		telegraph("Line", { Position = from, Direction = dir, Length = len, Width = 5, Duration = 0.6, Color = color })
		task.delay(0.6, function()
			if not api.Alive(d) then
				return
			end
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

-- Tin Robot: a rack of toy rockets on warning circles
M.RocketVolley = {
	Name = "ROCKET VOLLEY", Color = TOYRED, Cooldown = 12, Min = 10, Max = 70, Sound = "RocketLaunch",
	Run = function(api, d, target, dist, color)
		local spots = spotsAround(api, target, 3, 14)
		if #spots == 0 then
			return false
		end
		hold(d, dirTo(api, d, target), 1.2)
		Lib.Pose(d, "Power", 1.0)
		Lib.Quiet(Lib.Circles, api, d, { Spots = spots, Radius = 6, Delay = 1.4, Damage = 14, Color = color, Projectile = "Rocket", From = d.Root.Position + Vector3.new(0, size(d) * 0.7, 0) })
		return true
	end,
}

-- Tin Robot: its eyes glow, then fire a laser beam down a lane
M.LaserEyes = {
	Name = "LASER EYES", Color = C(255, 50, 50), Cooldown = 11, Min = 8, Max = 60, Sound = "RobotBeep",
	Run = function(api, d, target, dist, color)
		local dir = dirTo(api, d, target)
		if not dir then
			return false
		end
		local from = Lib.Ground(api, d.Root.Position)
		hold(d, dir, 1.7)
		Lib.Pose(d, "Power", 0.9)
		telegraph("Line", { Position = from, Direction = dir, Length = 55, Width = 5, Duration = 0.9, Color = color })
		task.delay(0.9, function()
			if not api.Alive(d) then
				return
			end
			fx("CreatureBlast", d.Root.Position, { Kind = "Laser", Model = d.Model, Direction = dir, Range = 55, Color = color })
			for _, p in Lib.PlayersNear(api, d, from, 57) do
				local pr = api.Root(p)
				if pr and laneDist(pr.Position, from, dir, 55) < 3.5 then
					hit(api, d, p, 20)
					api.Knock(p, dir * 30 + Vector3.new(0, 18, 0))
				end
			end
		end)
		return true
	end,
}

-- Tin Robot: winds itself up and whirls with its clamp hands out
M.WindupWhirl = {
	Name = "WIND-UP WHIRL", Color = C(70, 140, 255), Cooldown = 12, Max = 18, Sound = "WindUp",
	Run = function(api, d, target, dist, color)
		hold(d, nil, 2.8)
		Lib.Quiet(Lib.Spin, api, d, 1.8, 14, 11, color, 0.4)
		sound(api, d, "RobotServo", 0.4)
		return true
	end,
}

-- Woolly Rhino: a charge that ploughs a trail of slippery ice behind it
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

-- Yeti: hurls a barrage of snowballs at you and round you
M.SnowballBarrage = {
	Name = "SNOWBALL BARRAGE", Color = SNOW, Cooldown = 11, Min = 10, Max = 60, Sound = "Throw",
	Run = function(api, d, target, dist, color)
		local spots = spotsAround(api, target, 3, 13)
		if #spots == 0 then
			return false
		end
		hold(d, dirTo(api, d, target), 1.2)
		attack(d, "Swipe")
		Lib.Quiet(Lib.Circles, api, d, {
			Spots = spots, Radius = 6, Delay = 1.3, Damage = 13, Color = color, Projectile = "Snowball", Blast = "CreatureSplat",
			From = d.Root.Position + Vector3.new(0, size(d) * 0.7, 0),
			OnHit = function(p)
				Lib.Slow(api, p, 1.5, 0.6, ICE)
			end,
		})
		return true
	end,
}

-- Yeti: a roar so cold it freezes you solid (break out by waiting)
M.FrostRoar = {
	Name = "FROST ROAR", Color = ICE, Cooldown = 15, Max = 26,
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

-- Ember Hog: a tusk-first charge that leaves fire behind it
M.TuskCharge = {
	Name = "MOLTEN TUSK CHARGE", Color = FIRE, Cooldown = 11, Min = 12, Max = 65, Sound = "PigSqueal",
	Run = function(api, d, target, dist, color)
		return rush(api, d, target, {
			Windup = 0.9, Speed = 76, Width = 9, Damage = 22, Knock = 70, Up = 35, Over = 16, Max = 65, Dizzy = 2.5, Color = color,
			Trail = function(pos)
				Lib.Patch(api, d, pos, 5, 3, 8, FIRE)
			end,
		})
	end,
}

-- Ember Hog: snorts a cloud of hot ash (blinds)
M.AshSnort = {
	Name = "ASH SNORT", Color = ASH, Cooldown = 10, Max = 18, Sound = "Snort",
	Run = function(api, d, target, dist, color)
		local blinded = {}
		Lib.Quiet(Lib.Breath, api, d, target, 18, 35, 1.0, 12, color, function(p)
			if not blinded[p] then
				blinded[p] = true
				Lib.Blind(api, p, 1.6, C(70, 64, 64))
			end
		end)
		return true
	end,
}

-- Magma Golem: punches the ground - lava shockwaves roll out and a lava pool is left where it hit
M.LavaFist = {
	Name = "LAVA FIST", Color = LAVA, Cooldown = 12, Max = 32,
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

-- Magma Golem: lobs glowing magma bombs that leave burning pools
M.MagmaBombs = {
	Name = "MAGMA BOMBS", Color = LAVA, Cooldown = 13, Min = 12, Max = 65, Sound = "LavaBloop",
	Run = function(api, d, target, dist, color)
		local spots = spotsAround(api, target, 2, 13)
		if #spots == 0 then
			return false
		end
		hold(d, dirTo(api, d, target), 1.2)
		Lib.Pose(d, "Power", 1.0)
		Lib.Quiet(Lib.Circles, api, d, {
			Spots = spots, Radius = 7, Delay = 1.4, Damage = 18, Color = color, Projectile = "Meteor",
			From = d.Root.Position + Vector3.new(0, size(d) * 0.7, 0),
			OnBlast = function(s)
				Lib.Patch(api, d, s, 6, 4, 10, color, "Lava")
			end,
		})
		return true
	end,
}

-- Magma Golem: hurt, its rock hardens - shots barely chip it for a few seconds
M.RockArmor = {
	Name = "ROCK ARMOR!", Color = C(255, 160, 80), Cooldown = 22, Sound = "Rubble",
	When = function(api, d)
		return (d.Model:GetAttribute("HurtAt") or 0) > now() - 1.5 and hurtBelow(d, 0.7)
	end,
	Run = function(api, d, target, dist, color)
		hold(d, nil, 1.4)
		Lib.Pose(d, "Power", 0.9)
		Lib.Shell(d, 5, 0.7, color)
		return true
	end,
}

-- Who has which moves (themed variants keep their species' moves unless listed as Theme_Species)
local SETS: { [string]: { Move } } = {
	Parasaurolophus = { M.HonkBlast },
	Gallimimus = { M.SandKick, M.DashKick },
	Pachycephalosaurus = { M.DomeRam },
	Triceratops = { M.HornCharge, M.HornToss },
	Ankylosaurus = { M.ClubSpin, M.TailQuake, M.ArmorUp },
	Dilophosaurus = { M.FrillFlare, M.VenomVolley },
	Compsognathus = { M.SwarmCall, M.NibbleLatch },
	Pteranodon = { M.DiveBomb, M.WingGust },
	Velociraptor = { M.PackHowl, M.PouncePin },
	Utahraptor = { M.ClawCombo, M.FlankLeap },
	ShadowbackAllosaurus = { M.ShadowAmbush, M.JawLunge },
	GlowjawSpinosaurus = { M.LureFlash, M.TailSplash },
	Therizinosaurus = { M.ClawWhirl, M.ScytheSlash },
	Pirate_Therizinosaurus = { M.GroundPound, M.CannonballToss },
	AshbornCarnotaurus = { M.BlazingCharge },
	Deinosuchus = { M.DeathRoll, M.TailSplash },
	MireWraith = { M.WispLights, M.FadeStrike },
	-- v135 biome creatures
	Glyptodon = { M.RollOut, M.ShellHide, M.ClubThump },
	Smilodon = { M.Prowl, M.SabrePounce, M.ClawCombo },
	GummyBear = { M.BellyFlop, M.GumdropToss, M.GummySplit },
	JellyBat = { M.SonicScreech, M.SugarSwoop },
	SqueakyToad = { M.BoingHop, M.TongueYank },
	TinRobot = { M.RocketVolley, M.LaserEyes, M.WindupWhirl },
	WoollyRhino = { M.SnowPlow, M.HornFling },
	Yeti = { M.SnowballBarrage, M.FrostRoar, M.IceSpikes },
	EmberHog = { M.TuskCharge, M.AshSnort },
	MagmaGolem = { M.LavaFist, M.MagmaBombs, M.RockArmor },
}

local function setFor(d): { Move }?
	local t = theme(d)
	return (t and SETS[`{t}_{d.Species}`]) or SETS[d.Species]
end

function CreatureMoves.Has(d): boolean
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
	local color = THEME_COLOR[theme(d) or ""] or move.Color
	-- dino-specific colours where the theme colour would hide what it is (fire stays fire, venom stays green)
	if move == M.BlazingCharge or move == M.LureFlash or move == M.ShadowAmbush or move == M.WispLights or move == M.FadeStrike then
		color = move.Color
	end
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
	local cd =if d.Enraged or (d.Model:GetAttribute("FrenzyUntil") or 0) > now() then 0.7 else 1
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
