-- BossPowers: signature powers for night bosses and Apex dinos (called from DinoService's
-- attack state). Every power is TELEGRAPHED: clients get a red warning on the ground first
-- ("BossTelegraph": circles, lines and rings), then it lands. Dodgeable, but it hurts.
-- Below half health a boss ENRAGES: powers come faster and some get an extra wave.
--
-- Damage numbers here are final-ish (api.Hit undoes the biome/boss Power multiplier).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Modules.Net)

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

local RED = Color3.fromRGB(255, 40, 30)
local FIRE = Color3.fromRGB(255, 120, 20)
local TOXIC = Color3.fromRGB(80, 255, 200)
local SHADOW = Color3.fromRGB(150, 40, 200)

local function now(): number
	return workspace:GetServerTimeNow()
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function telegraph(kind: string, data)
	data.Kind = kind
	Net.Get("ItemFx"):FireAllClients("BossTelegraph", data.Position or Vector3.zero, data)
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
	Net.Get("ItemFx"):FireAllClients("BossPower", d.Root.Position, { Name = text, Color = color or RED, Model = d.Model })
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

-- Red circles at (or near) players' feet; after `delay` each one erupts.
local function circlesOnPlayers(api: Api, d, radius: number, delay: number, damage: number, color: Color3, extraPerPlayer: number, onBlast: ((Vector3) -> ())?)
	local spots = {}
	for _, p in playersNear(api, d, d.Root.Position, 120) do
		local r = api.Root(p)
		if r then
			table.insert(spots, ground(api, r.Position + flat(r.AssemblyLinearVelocity) * 0.4))
			for _ = 1, extraPerPlayer do
				local a = math.random() * math.pi * 2
				table.insert(spots, ground(api, r.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * math.random(8, 18)))
			end
		end
	end
	for _, s in spots do
		telegraph("Circle", { Position = s, Radius = radius, Duration = delay, Color = color })
	end
	task.delay(delay, function()
		if not api.Alive(d) then
			return
		end
		for _, s in spots do
			Net.Get("ItemFx"):FireAllClients("BossBlast", s, { Radius = radius, Color = color })
			api.Shake(s, 0.5, radius * 4)
			for _, p in playersNear(api, d, s, radius) do
				api.Hit(d, p, damage)
			end
			if onBlast then
				onBlast(s)
			end
		end
	end)
end

-- A burning / toxic patch that hurts whoever stands in it.
local function patch(api: Api, d, pos: Vector3, radius: number, seconds: number, dps: number, color: Color3)
	Net.Get("ItemFx"):FireAllClients("BossPatch", pos, { Radius = radius, Duration = seconds, Color = color })
	task.spawn(function()
		local t = 0
		while t < seconds and api.Alive(d) do
			for _, p in playersNear(api, d, pos, radius) do
				api.Hit(d, p, dps * 0.5)
			end
			task.wait(0.5)
			t += 0.5
		end
	end)
end

-- Telegraphed charge along a line at the target. Rams everyone in the way.
local function charge(api: Api, d, target: Player, damage: number, speed: number, trail: ((Vector3) -> ())?)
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
	local width = math.max(10, (d.Model:GetAttribute("Size") or 10) * 0.6)
	telegraph("Line", { Position = ground(api, from), Direction = dir, Length = length, Width = width, Duration = 1.1, Color = RED })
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
			d.Align.Position = Vector3.new(p.X, api.GroundY(p.X, p.Z) + (d.Model:GetAttribute("HipHeight") or 3), p.Z)
			d.Align.MaxVelocity = speed * 1.2
			for _, pl in playersNear(api, d, d.Root.Position, width * 0.8) do
				if not hit[pl] then
					hit[pl] = true
					api.Hit(d, pl, damage)
					api.Knock(pl, dir * 70 + Vector3.new(0, 45, 0))
				end
			end
			if trail and os.clock() - lastTrail > 0.25 then
				lastTrail = os.clock()
				trail(ground(api, d.Root.Position))
			end
			task.wait(0.05)
		end
		api.Shake(d.Root.Position, 0.6, 120)
		d.Scripted = false
	end)
end

-- Summons minions that hunt the boss's target, gone after `seconds`.
local function summon(api: Api, d, species: string, count: number, seconds: number, target: Player, size: number?)
	for i = 1, count do
		local a = (i / count) * math.pi * 2
		local pos = d.Root.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * 14
		local m = api.Spawn(species, pos, { Enraged = true, TargetPlayer = target, Size = size })
		if m then
			m:SetAttribute("Minion", true)
			Net.Get("ItemFx"):FireAllClients("BossBlast", pos, { Radius = 6, Color = SHADOW })
			task.delay(seconds, function()
				if m.Parent then
					api.Despawn(m)
				end
			end)
		end
	end
end

-- Expanding shockwave rings from the boss. Jump over them (airborne players are safe).
local function shockRings(api: Api, d, rings: number, maxRadius: number, damage: number)
	local center = ground(api, d.Root.Position)
	telegraph("Rings", { Position = center, Radius = maxRadius, Duration = 1.2, Rings = rings, Color = RED })
	d.Model:SetAttribute("StompAt", now())
	task.delay(1.2, function()
		for ring = 1, rings do
			if not api.Alive(d) then
				return
			end
			Net.Get("ItemFx"):FireAllClients("BossShockwave", center, { Radius = maxRadius, Speed = 45, Color = RED })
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

-- Power tables ------------------------------------------------------------------------------------------

type Power = { Name: string, Cooldown: number, Range: number?, Run: (api: Api, d: any, target: Player, enraged: boolean) -> () }

local P = {}

P.TyrantCharge = { Name = "TYRANT CHARGE", Cooldown = 14, Run = function(api, d, target, enraged)
	charge(api, d, target, if enraged then 60 else 45, 75)
end }

P.QuakeRoar = { Name = "QUAKE ROAR", Cooldown = 20, Run = function(api, d, _, enraged)
	d.Model:SetAttribute("RoarAt", now())
	api.Shake(d.Root.Position, 1, 200)
	for _, p in playersNear(api, d, d.Root.Position, 60) do
		api.Stun(p, 1.4)
	end
	circlesOnPlayers(api, d, 9, 1.3, 35, RED, if enraged then 2 else 1)
end }

P.CallThePack = { Name = "CALL THE PACK", Cooldown = 40, Run = function(api, d, target, enraged)
	d.Model:SetAttribute("RoarAt", now())
	summon(api, d, "Utahraptor", if enraged then 4 else 3, 25, target)
end }

P.Earthsplitter = { Name = "EARTHSPLITTER", Cooldown = 18, Run = function(api, d, _, enraged)
	shockRings(api, d, if enraged then 3 else 2, 90, 40)
end }

P.BoulderRain = { Name = "BOULDER RAIN", Cooldown = 16, Run = function(api, d, _, enraged)
	d.Model:SetAttribute("RoarAt", now())
	circlesOnPlayers(api, d, 10, 1.5, 45, Color3.fromRGB(200, 150, 90), if enraged then 3 else 2, function(s)
		Net.Get("ItemFx"):FireAllClients("BossBoulder", s, {})
	end)
end }

P.Firestorm = { Name = "FIRESTORM", Cooldown = 16, Run = function(api, d, _, enraged)
	circlesOnPlayers(api, d, 9, 1.4, 30, FIRE, if enraged then 3 else 2, function(s)
		patch(api, d, s, 9, 6, 14, FIRE)
	end)
end }

P.EmberDive = { Name = "EMBER DIVE", Cooldown = 12, Run = function(api, d, target, enraged)
	local r = api.Root(target)
	if not r then
		return
	end
	local at = ground(api, r.Position)
	telegraph("Circle", { Position = at, Radius = 18, Duration = 1.4, Color = FIRE })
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
		Net.Get("ItemFx"):FireAllClients("BossBlast", at, { Radius = 18, Color = FIRE })
		api.Shake(at, 1, 150)
		for _, p in playersNear(api, d, at, 18) do
			api.Hit(d, p, if enraged then 60 else 45)
			api.Knock(p, flat((api.Root(p) :: BasePart).Position - at).Unit * 50 + Vector3.new(0, 40, 0))
		end
		patch(api, d, at, 12, 5, 16, FIRE)
		task.wait(0.3)
		d.Scripted = false
	end)
end }

P.VanishStrike = { Name = "VANISH STRIKE", Cooldown = 14, Run = function(api, d, target, enraged)
	local r = api.Root(target)
	if not r then
		return
	end
	d.Model:SetAttribute("VanishUntil", now() + 1.2)
	Net.Get("ItemFx"):FireAllClients("BossBlast", d.Root.Position, { Radius = 8, Color = SHADOW })
	task.delay(0.6, function()
		local tr = api.Root(target)
		if not tr or not api.Alive(d) then
			return
		end
		-- reappear right behind the target
		local behind = tr.Position - tr.CFrame.LookVector * 14
		local g = ground(api, behind)
		d.Model:PivotTo(CFrame.lookAt(g + Vector3.new(0, d.Model:GetAttribute("HipHeight") or 4, 0), Vector3.new(tr.Position.X, g.Y + (d.Model:GetAttribute("HipHeight") or 4), tr.Position.Z)))
		d.Align.Position = d.Root.Position
		Net.Get("ItemFx"):FireAllClients("BossBlast", g, { Radius = 8, Color = SHADOW })
		telegraph("Circle", { Position = ground(api, tr.Position), Radius = 10, Duration = 0.7, Color = SHADOW })
		task.wait(0.7)
		d.Model:SetAttribute("AttackAt", now())
		for _, p in playersNear(api, d, tr.Position, 10) do
			api.Hit(d, p, if enraged then 70 else 55)
		end
	end)
end }

P.ShadowClones = { Name = "SHADOW CLONES", Cooldown = 35, Run = function(api, d, target, enraged)
	summon(api, d, "ShadowbackAllosaurus", if enraged then 3 else 2, 20, target, 9)
end }

P.TerrorHowl = { Name = "TERROR HOWL", Cooldown = 24, Run = function(api, d)
	d.Model:SetAttribute("RoarAt", now())
	telegraph("Circle", { Position = ground(api, d.Root.Position), Radius = 55, Duration = 0.9, Color = SHADOW })
	task.delay(0.9, function()
		for _, p in playersNear(api, d, d.Root.Position, 55) do
			api.Blind(p, 2.5)
			api.Stun(p, 0.8)
		end
	end)
end }

P.HypnoticLure = { Name = "HYPNOTIC LURE", Cooldown = 22, Run = function(api, d, _, enraged)
	local center = d.Root.Position
	telegraph("Circle", { Position = ground(api, center), Radius = 70, Duration = 2.2, Color = TOXIC })
	pose(d, "Hum", 2.2)
	Net.Get("ItemFx"):FireAllClients("BossBlast", center, { Radius = 12, Color = TOXIC })
	task.spawn(function()
		for _ = 1, 6 do
			for _, p in playersNear(api, d, center, 70) do
				local r = api.Root(p)
				if r then
					api.Knock(p, flat(center - r.Position).Unit * 32 + Vector3.new(0, 6, 0))
				end
			end
			task.wait(0.35)
		end
		if api.Alive(d) then
			d.Model:SetAttribute("AttackAt", now())
			Net.Get("ItemFx"):FireAllClients("BossBlast", d.Root.Position, { Radius = 16, Color = TOXIC })
			for _, p in playersNear(api, d, d.Root.Position, 16) do
				api.Hit(d, p, if enraged then 65 else 50)
			end
		end
	end)
end }

P.AbyssalPools = { Name = "ABYSSAL POOLS", Cooldown = 18, Run = function(api, d, _, enraged)
	circlesOnPlayers(api, d, 11, 1.2, 15, TOXIC, if enraged then 2 else 1, function(s)
		patch(api, d, s, 11, 8, 12, TOXIC)
	end)
end }

P.SpinFortress = { Name = "SPIN FORTRESS", Cooldown = 18, Run = function(api, d, _, enraged)
	local radius = math.max(18, (d.Model:GetAttribute("Size") or 20) * 0.7)
	telegraph("Circle", { Position = ground(api, d.Root.Position), Radius = radius, Duration = 0.9, Color = RED })
	task.delay(0.9, function()
		d.Model:SetAttribute("DinoResist", 0.7)
		d.Model:SetAttribute("SpinUntil", now() + 3)
		pose(d, "Spin", 3)
		local t = 0
		while t < 3 and api.Alive(d) do
			d.Model:SetAttribute("SweepAt", now())
			for _, p in playersNear(api, d, d.Root.Position, radius) do
				api.Hit(d, p, if enraged then 22 else 16)
				local r = api.Root(p)
				if r then
					api.Knock(p, flat(r.Position - d.Root.Position).Unit * 45 + Vector3.new(0, 20, 0))
				end
			end
			task.wait(0.5)
			t += 0.5
		end
		d.Model:SetAttribute("DinoResist", nil)
	end)
end }

P.IronHide = { Name = "IRON HIDE", Cooldown = 28, Run = function(_, d)
	d.Model:SetAttribute("DinoResist", 0.5)
	d.Model:SetAttribute("IronHideUntil", now() + 7)
	task.delay(7, function()
		if d.Model.Parent and (d.Model:GetAttribute("SpinUntil") or 0) < now() then
			d.Model:SetAttribute("DinoResist", nil)
		end
	end)
end }

P.Bulldoze = { Name = "BULLDOZE", Cooldown = 13, Run = function(api, d, target, enraged)
	charge(api, d, target, if enraged then 55 else 42, 60)
end }

P.BurningCharge = { Name = "BURNING CHARGE", Cooldown = 12, Run = function(api, d, target, enraged)
	charge(api, d, target, if enraged then 55 else 42, 80, function(at)
		patch(api, d, at, 7, 5, 12, FIRE)
	end)
end }

P.MagmaEruption = { Name = "MAGMA ERUPTION", Cooldown = 17, Run = function(api, d, _, enraged)
	circlesOnPlayers(api, d, 10, 1.3, 40, FIRE, if enraged then 2 else 1, function(s)
		patch(api, d, s, 8, 5, 14, FIRE)
	end)
end }

P.Swarm = { Name = "SWARM", Cooldown = 32, Run = function(api, d, target, enraged)
	summon(api, d, "MireWraith", if enraged then 5 else 3, 22, target)
end }

P.PhasePounce = { Name = "PHASE POUNCE", Cooldown = 12, Run = function(api, d, _, enraged)
	-- leaps onto the farthest Ranger in range
	local best, bestD = nil, 0
	for _, p in playersNear(api, d, d.Root.Position, 110) do
		local r = api.Root(p)
		local dist = r and (r.Position - d.Root.Position).Magnitude or 0
		if dist > bestD then
			best, bestD = p, dist
		end
	end
	local r = best and api.Root(best)
	if not r then
		return
	end
	local at = ground(api, r.Position)
	telegraph("Circle", { Position = at, Radius = 14, Duration = 1.2, Color = SHADOW })
	task.delay(1.2, function()
		if not api.Alive(d) then
			return
		end
		d.Model:PivotTo(CFrame.new(at + Vector3.new(0, d.Model:GetAttribute("HipHeight") or 4, 0)) * d.Root.CFrame.Rotation)
		d.Align.Position = d.Root.Position
		pose(d, "Pounce", 0.9)
		d.Model:SetAttribute("AttackStyle", "Swipe")
		d.Model:SetAttribute("AttackAt", now())
		Net.Get("ItemFx"):FireAllClients("BossBlast", at, { Radius = 14, Color = SHADOW })
		for _, p in playersNear(api, d, at, 14) do
			api.Hit(d, p, if enraged then 60 else 45)
		end
	end)
end }

P.MimicScream = { Name = "MIMIC SCREAM", Cooldown = 22, Run = function(api, d)
	d.Model:SetAttribute("RoarAt", now())
	for _, p in playersNear(api, d, d.Root.Position, 60) do
		api.Blind(p, 2)
		api.Stun(p, 1.2)
	end
end }

-- Which powers each boss gets (night boss id first, then Apex species)
local SETS: { [string]: { Power } } = {
	RedKing = { P.TyrantCharge, P.QuakeRoar, P.CallThePack },
	TyrannusRex = { P.TyrantCharge, P.QuakeRoar, P.CallThePack },
	HollowColossus = { P.Earthsplitter, P.BoulderRain, P.QuakeRoar },
	HollowTitan = { P.Earthsplitter, P.BoulderRain, P.QuakeRoar },
	AshTyrant = { P.Firestorm, P.EmberDive, P.TerrorHowl },
	Cinderwing = { P.Firestorm, P.EmberDive, P.TerrorHowl },
	ShadowAlpha = { P.VanishStrike, P.ShadowClones, P.TerrorHowl },
	AbyssJaw = { P.HypnoticLure, P.AbyssalPools, P.TyrantCharge },
	IronMatriarch = { P.SpinFortress, P.IronHide, P.Bulldoze },
	Warlord = { P.BurningCharge, P.MagmaEruption, P.QuakeRoar },
	WraithQueen = { P.Swarm, P.PhasePounce, P.MimicScream },
}

function BossPowers.Has(d): boolean
	local id = d.Model:GetAttribute("Boss")
	return (type(id) == "string" and SETS[id] ~= nil) or (d.Def.Danger == "Apex" and SETS[d.Species] ~= nil)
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
	if enraged and not d.Model:GetAttribute("BossEnraged") then
		d.Model:SetAttribute("BossEnraged", true)
		d.Model:SetAttribute("SpeedMult", (d.Model:GetAttribute("SpeedMult") or 1) * 1.15)
		d.Model:SetAttribute("RoarAt", now())
		Net.Get("Feed"):FireAllClients({ Text = `{d.Model:GetAttribute("DisplayName") or d.Def.DisplayName} is ENRAGED!`, Color = RED })
		Net.Get("ItemFx"):FireAllClients("BossPower", d.Root.Position, { Name = "ENRAGED", Color = RED, Model = d.Model })
	end
	d.PowerCooldowns = d.PowerCooldowns or {}
	if os.clock() < (d.NextPower or 0) then
		return
	end
	-- pick the first ready power in a shuffled order
	local order = table.clone(set)
	for i = #order, 2, -1 do
		local j = math.random(1, i)
		order[i], order[j] = order[j], order[i]
	end
	local cdMul = if enraged then 0.65 else 1
	for _, power in order do
		if os.clock() >= (d.PowerCooldowns[power.Name] or 0) then
			d.PowerCooldowns[power.Name] = os.clock() + power.Cooldown * cdMul
			d.NextPower = os.clock() + (if enraged then 3.5 else 5.5)
			announce(d, power.Name)
			local ok, err = pcall(power.Run, api, d, target, enraged)
			if not ok then
				warn("[BossPowers]", power.Name, err)
				d.Scripted = false
			end
			return
		end
	end
end

return BossPowers
