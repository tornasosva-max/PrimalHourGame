-- Survival/Traps (v180): what the traps of the camp do. Built and paid like everything else (Survival/Builds, which calls
-- Traps.Step for every one of them five times a second); numbers: Config.Survival.Builds (Trap = which one).
--   Spikes   shoot up under a dino                     Tar      a black pool that makes them crawl. Burns next to fire!
--   Boom     a barrel that blows up once               Log      a trunk with spikes swings through them
--   Saw      a blade that runs up and down a rail       Flame    a fire pit that spits flames for a while
--   Darts    a stone face that shoots the nearest       Zapper   lightning that jumps from one to the next
--   Freezer  breathes ice: everybody near stands still
-- Every use wears them down a little; a new day mends them. The client (Controllers/RunTraps) shows it: event "Trap".

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Net = require(ReplicatedStorage.Shared.Modules.Net)
local Services = ServerScriptService.Server.Services
local DamageService = require(Services.DamageService)
local DinoService = require(Services.DinoService)

local Traps = {}

local FLAT = Vector3.new(1, 0, 1)

local function show(b: any, data: { [string]: any }?)
	local d = data or {}
	d.K, d.Model, d.At = b.Id, b.Model, b.CFrame.Position
	Net.Get("Run"):FireAllClients("Trap", d)
end

export type Foe = { M: Model, D: any, O: Vector3, Reach: number, Far: number }

-- living dinos near this thing: O = where they are, seen from it. Reach = half their body
local function foes(b: any, radius: number): { Foe }
	local out = {}
	for m in DinoService.All() do
		local d = DinoService.Get(m)
		if d and not d.Dead and (m:GetAttribute("Health") or 0) > 0 and not m:GetAttribute("Friendly") then
			local off = (d.Root.Position - b.CFrame.Position) * FLAT
			local reach = (m:GetAttribute("Size") or 4) * 0.15
			if off.Magnitude < radius + reach then
				table.insert(out, { M = m, D = d, O = b.CFrame:PointToObjectSpace(d.Root.Position), Reach = reach, Far = off.Magnitude })
			end
		end
	end
	table.sort(out, function(p, q)
		return p.Far < q.Far
	end)
	return out
end

local function on(b: any, f: Foe, more: number?): boolean
	local k = f.Reach + (more or 0)
	return not f.D.Def.Flyer and math.abs(f.O.X) < b.Half.X + k and math.abs(f.O.Z) < b.Half.Z + k
end

local function hurt(b: any, f: Foe, amount: number)
	DamageService.Apply(f.M, amount, { Kind = "Trap", Zone = "Body" })
end

local function wear(b: any, n: number?)
	b.Health = (b.Health :: number) - (n or b.Def.Wear)
end

local DO: { [string]: (any, any, number) -> () } = {}

function DO.Spikes(b, def, t)
	local hit = false
	for _, f in foes(b, 8) do
		if on(b, f) then
			hit = true
			hurt(b, f, def.Hurt)
			DamageService.Slow(f.M, 0.5, 1)
			wear(b)
		end
	end
	if hit then
		b.Next = t + def.Every
		show(b)
	end
end

function DO.Tar(b, def, t)
	b.Next = t + def.Every
	for _, f in foes(b, 9) do
		if on(b, f, -1) then
			DamageService.Slow(f.M, def.Slow, 0.8)
			wear(b)
			if b.BurnUntil and t < b.BurnUntil then
				hurt(b, f, def.Burn)
			end
		end
	end
end

-- (fire next to tar: the whole pool burns)
local function light(list: { any }, at: Vector3, studs: number, t: number)
	for _, o in list do
		if o.Id == "Tar" and ((o.CFrame.Position - at) * FLAT).Magnitude < studs + 5 and t > (o.BurnUntil or 0) - 1 then
			if t > (o.BurnUntil or 0) then
				show(o, { Time = 5 })
			end
			o.BurnUntil = t + 5
		end
	end
end

function DO.Boom(b, def, t, list)
	for _, f in foes(b, def.Range) do
		b.Next = math.huge
		show(b, { Fuse = 0.7 })
		task.delay(0.7, function()
			if not b.Model.Parent then
				return
			end
			for _, g in foes(b, def.Blast) do
				hurt(b, g, def.Hurt * (1 - 0.5 * math.clamp(g.Far / def.Blast, 0, 1)))
				DamageService.Stagger(g.M, 1)
			end
			light(list, b.CFrame.Position, def.Blast, os.clock())
			b.Health = 0 -- (Builds.Step takes it away; Next stays huge, so it can't go off twice)
		end)
		return
	end
end

function DO.Log(b, def, t)
	for _, f in foes(b, 9) do
		if on(b, f, 1) then
			b.Next = t + def.Every
			local dir = if f.O.Z > 0 then 1 else -1
			show(b, { Dir = dir })
			task.delay(0.22, function() -- (when the trunk is down there)
				for _, g in foes(b, 10) do
					if b.Model.Parent and on(b, g, 1.5) then
						hurt(b, g, def.Hurt)
						DamageService.Knockback(g.M, b.CFrame * Vector3.new(g.O.X, 0, -dir * 6), 34)
						DamageService.Stagger(g.M, 0.8)
					end
				end
			end)
			wear(b)
			return
		end
	end
end

function DO.Saw(b, def, t)
	b.Next = t + def.Every
	local hit
	for _, f in foes(b, 8) do
		if on(b, f, 0.6) then
			hurt(b, f, def.Hurt)
			wear(b)
			hit = f.D.Root.Position
		end
	end
	if hit then
		show(b, { Hit = hit })
	end
end

function DO.Flame(b, def, t, list)
	if b.Until and t < b.Until then
		b.Next = t + def.Every
		for _, f in foes(b, 8) do
			if on(b, f, 0.5) then
				hurt(b, f, def.Hurt)
				DamageService.AddDot(f.M, "Burn", 5, 2)
				wear(b)
			end
		end
		light(list, b.CFrame.Position, 5, t)
	else
		for _, f in foes(b, 8) do
			if on(b, f) then
				b.Until = t + def.Burst
				b.Next = t + 0.25
				show(b, { Time = def.Burst })
				task.delay(def.Burst, function()
					b.Next = math.max(b.Next, os.clock() + def.Rest)
				end)
				return
			end
		end
	end
end

function DO.Darts(b, def, t)
	for _, f in foes(b, def.Range) do
		-- in front of it, a wide fan
		local flat = f.O * FLAT
		if flat.Magnitude > 1 and -flat.Unit.Z > 0.45 then
			b.Next = t + def.Every
			show(b, { To = f.D.Root.Position })
			task.delay(math.min(0.4, f.Far / 90), function()
				if f.M.Parent then
					hurt(b, f, def.Hurt)
				end
			end)
			wear(b)
			return
		end
	end
end

function DO.Zapper(b, def, t)
	local near = foes(b, def.Range)
	if not near[1] then
		return
	end
	b.Next = t + def.Every
	local path = {}
	for i = 1, math.min(def.Chain, #near) do
		table.insert(path, near[i].D.Root.Position)
		hurt(b, near[i], def.Hurt)
		DamageService.Stagger(near[i].M, 0.45)
	end
	show(b, { Path = path })
	wear(b)
end

function DO.Freezer(b, def, t)
	local near = foes(b, def.Range)
	if not near[1] then
		return
	end
	b.Next = t + def.Every
	for _, f in near do
		local boss = f.M:GetAttribute("Boss") or f.M:GetAttribute("NightBoss")
		DamageService.Freeze(f.M, if boss then def.Freeze * 0.35 else def.Freeze)
	end
	show(b, { Range = def.Range })
	wear(b)
end

-- one trap, one moment. list = everything that stands in the camp
function Traps.Step(b: any, t: number, list: { any })
	if t > b.Next then
		DO[b.Def.Trap](b, b.Def, t, list)
	end
end

return Traps
