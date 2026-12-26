-- Survival/Fighters (v176): how the dinos of a run fight. Every kind has a role (Config.Survival.Fight.Kinds):
--   Chase  runs after you and bites. Always slower than you, so you can walk away and catch your breath
--   Shoot  stays far away and spits. The spit flies: step aside. Run at it and it gets scared for a moment
--   Ram    puts its head down (a red stripe shows where), then storms along it. Missed: it sees stars
--   Tank   slow, takes a lot, and slams the ground (a red circle shows where)
-- Nobody is ever pushed around by a hit. All of them stop at things you built and break them (Survival/Builds),
-- and inside a raid building they find the doors.
-- DinoService asks Fighters.Brain before its own AI; true = this file has moved the dino.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Survival)
local Weapons = require(Shared.Config.Weapons)
local Net = require(Shared.Modules.Net)
local WorldShape = require(Shared.Modules.WorldShape)
local Services = ServerScriptService.Server.Services
local DamageService = require(Services.DamageService)
local DinoService = require(Services.DinoService)
local EffectsService = require(Services.EffectsService)
local WeaponService = require(Services.WeaponService)

local Fighters = {}

local FLAT = Vector3.new(1, 0, 1)
local KINDS = Config.Fight.Kinds
local rng = Random.new()
local Run: any
local Builds: any
local turn: { [Player]: number } = {} -- (one bite at a time, however many there are)

local function all(kind: string, data: any)
	Net.Get("Run"):FireAllClients(kind, data)
end

local function now(): number
	return workspace:GetServerTimeNow()
end

local function alive(d: any): boolean
	return not d.Dead and d.Model.Parent ~= nil and (d.Model:GetAttribute("Health") or 0) > 0
end

-- walls, rocks, trunks and what players built
local solid = RaycastParams.new()
solid.FilterType = Enum.RaycastFilterType.Include
solid.RespectCanCollide = true
local function cast(from: Vector3, to: Vector3): RaycastResult?
	solid.FilterDescendantsInstances = { workspace:FindFirstChild("World"), workspace:FindFirstChild("Landscape") } :: any
	return workspace:Raycast(from, to - from, solid)
end
Fighters.Cast = cast

local function chest(d: any): Vector3
	local skull = d.Model:FindFirstChild("Skull", true)
	local y = if skull and skull:IsA("BasePart") then math.min(skull.Position.Y, d.Root.Position.Y + 5) else d.Root.Position.Y + 1.5
	return Vector3.new(d.Root.Position.X, y, d.Root.Position.Z)
end

-- v181: the scientists of the camp can be bitten too (Survival/Helpers fills these in)
Fighters.Prey = nil :: any -- (d) -> the one it goes for instead of a player, or nil
Fighters.Splash = nil :: any -- (pos, radius, amount) -> did it hit one of them?
Fighters.HurtPrey = nil :: any

local function hurt(d: any, player: Player, amount: number)
	DinoService.Hurt(d, player, amount * (d.BiteK or 1))
end

-- Finding the way ------------------------------------------------------------------------------------------------


local function smash(d: any, b: any, point: Vector3, speed: number)
	local size = d.Model:GetAttribute("Size") or 5
	local gap = ((point - d.Root.Position) * FLAT).Magnitude
	if gap > size * 0.42 + 2.4 then
		local ghost = d.Ghost
		d.Ghost = true -- (straight at it, not round it)
		DinoService.MoveTo(d, point, speed)
		d.Ghost = ghost
		return
	end
	DinoService.Stop(d)
	DinoService.Face(d, point)
	local t = os.clock()
	if t > (d.NextSmash or 0) then
		d.NextSmash = t + 1.35
		d.Model:SetAttribute("AttackStyle", "Bite")
		d.Model:SetAttribute("AttackAt", now())
		local k = KINDS[d.Species]
		Builds.Hit(b, (k and k.Bite or 10) * (d.BiteK or 1) * Config.Fight.Smash, point)
	end
end

-- walk to a point: through the doors of the building it lives in, and through what players built if there is no way round
function Fighters.Go(d: any, goal: Vector3, speed: number)
	local pos = d.Root.Position
	if d.Fort then
		-- (v177: up and down the stairs of a raid building)
		local way, stairs = d.Fort.Way(pos, goal)
		if stairs then
			local ghost = d.Ghost
			d.Ghost = true -- (a stair looks like a wall to its eyes: straight on)
			DinoService.MoveTo(d, way or goal, speed)
			d.Ghost = ghost
			return
		end
		goal = way or d.Fort.Keep(pos, goal)
	elseif Builds then
		local to = (goal - pos) * FLAT
		if to.Magnitude > 0.5 then
			local size = d.Model:GetAttribute("Size") or 5
			local look = math.min(to.Magnitude, 9 + size * 0.4)
			local b, point = Builds.InWay(pos, to.Unit, look)
			if b then
				local free = false
				for _, deg in { 40, -40, 75, -75 } do
					if not Builds.InWay(pos, (CFrame.Angles(0, math.rad(deg), 0) * to.Unit), look + 5) then
						free = true
						break
					end
				end
				if not free or (point - pos).Magnitude < size * 0.42 + 2 then
					smash(d, b, point, speed)
					return
				end
			end
		end
	end
	DinoService.MoveTo(d, goal, speed)
end

-- The roles ------------------------------------------------------------------------------------------------------

local function wind(d: any, seconds: number, style: string)
	local at = now()
	d.Model:SetAttribute("AttackStyle", style)
	d.Model:SetAttribute("AttackSlowAt", if seconds >= 0.42 then at else nil)
	d.Model:SetAttribute("AttackAt", at)
	d.MoveLockUntil = os.clock() + seconds + 0.12
end

-- v178 the jump: it crouches (you see where it will land), then it flies at that spot. Step aside and it stumbles
local function leap(d: any, k: any, player: Player, root: BasePart, gap: number, t: number): boolean
	local L = k.Leap
	local pos = d.Root.Position
	if math.abs(root.Position.Y - pos.Y) > 5 or cast(chest(d), root.Position) or t < (turn[player] or 0) then
		return false
	end
	d.NextLeap = t + L.Every * rng:NextNumber(0.85, 1.3)
	turn[player] = t + Config.Fight.Turn + 0.3
	local dir = ((root.Position - pos) * FLAT).Unit
	local far = gap + 2
	local wall = cast(pos, pos + dir * (far + 3))
	if wall then
		far = math.max(4, wall.Distance - 3)
	end
	local to = pos + dir * far
	local hip = d.Model:GetAttribute("HipHeight") or 3
	DinoService.Stop(d)
	DinoService.Face(d, to)
	d.Scripted = true
	d.Model:SetAttribute("CrouchUntil", now() + L.Wind)
	all("Leap", { Model = d.Model, From = pos - Vector3.new(0, hip, 0), To = to - Vector3.new(0, hip, 0), Time = L.Wind, Fly = far / L.Speed })
	task.spawn(function()
		task.wait(L.Wind)
		local hit = false
		local t0 = os.clock()
		local ghost = d.Ghost
		d.Ghost = true
		if alive(d) then
			d.Model:SetAttribute("AttackStyle", "Swipe")
			d.Model:SetAttribute("AttackAt", now())
		end
		while alive(d) and os.clock() - t0 < far / L.Speed + 0.12 and ((to - d.Root.Position) * FLAT).Magnitude > 1.5 do
			DinoService.MoveTo(d, to, L.Speed)
			for _, p in Run.Alive() do
				local r = Run.Root(p)
				if r and not hit and ((r.Position - d.Root.Position) * FLAT).Magnitude < 4 and math.abs(r.Position.Y - d.Root.Position.Y) < 7 then
					hit = true
					hurt(d, p, k.Bite * 1.2)
					Net.Get("ItemFx"):FireAllClients("CreatureHit", r.Position, { Style = "Swipe", Size = d.Def.Size, From = d.Root.Position })
				end
			end
			task.wait(0.05)
		end
		d.Ghost, d.Scripted = ghost, false
		if alive(d) then
			DinoService.Stop(d)
			d.NextBite = os.clock() + 0.7
			if not hit then
				d.Model:SetAttribute("DizzyUntil", now() + 1.1)
				DamageService.Stagger(d.Model, 1)
			end
		end
	end)
	return true
end

local function chase(d: any, k: any, player: Player, root: BasePart, gap: number, t: number)
	-- after a bite the quick ones jump back for a moment (that is when you hit them)
	if d.HopUntil and t < d.HopUntil then
		local away = (d.Root.Position - root.Position) * FLAT
		away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
		local goal = d.Root.Position + (CFrame.Angles(0, d.HopSide, 0) * away) * 9
		DinoService.MoveTo(d, if d.Fort then d.Fort.Keep(d.Root.Position, goal) else goal, k.Speed * 0.9)
		return
	end
	if k.Leap and gap > k.Leap.Near and gap < k.Leap.Far and t > (d.NextLeap or 0) and leap(d, k, player, root, gap, t) then
		return
	end
	if gap <= k.Reach then
		DinoService.Stop(d)
		DinoService.Face(d, root.Position)
		if t > (d.NextBite or 0) and t > (turn[player] or 0) then
			turn[player] = t + Config.Fight.Turn
			d.NextBite = t + k.Every * rng:NextNumber(0.9, 1.25)
			wind(d, k.Wind, if k.Claws and rng:NextNumber() < 0.5 then "Swipe" else "Bite")
			task.delay(k.Wind, function()
				if k.Hop and alive(d) then
					d.HopUntil = os.clock() + 0.25 + k.Hop
					d.HopSide = rng:NextNumber(-0.7, 0.7)
				end
				if alive(d) and root.Parent and ((root.Position - d.Root.Position) * FLAT).Magnitude <= k.Reach + 1.2 and math.abs(root.Position.Y - d.Root.Position.Y) < 9 then
					hurt(d, player, k.Bite)
					Net.Get("ItemFx"):FireAllClients("CreatureHit", root.Position, { Style = d.Model:GetAttribute("AttackStyle"), Size = d.Def.Size, From = d.Root.Position })
				end
			end)
		end
		return
	end
	-- a pack comes from different sides
	local goal = root.Position
	if gap > k.Reach + 5 and d.GroupIndex > 1 then
		local a = d.GroupIndex * 2.4
		goal += Vector3.new(math.cos(a), 0, math.sin(a)) * math.min(7, gap * 0.4)
	end
	Fighters.Go(d, goal, k.Speed)
end

local swung: { [Player]: number } = {} -- when they last swung something
local GOLD = Color3.fromRGB(255, 210, 90)
local function tellBack(p: Player)
	Net.Get("Run"):FireClient(p, "HitBack")
end

-- something that flies: straight, slow enough to step aside, stopped by walls
-- (v178: swing at it at the right moment and it flies back to the one who threw it)
local function shoot(d: any, k: any, target: Vector3, turned: number?)
	local from = chest(d) + Vector3.new(0, 1.2, 0)
	local dir = CFrame.Angles(0, turned or 0, 0):VectorToWorldSpace((target - from).Unit)
	from += dir * 2
	all("Shot", { From = from, Dir = dir, Speed = k.Shot, Range = 62, Color = k.Color })
	local pos, flown = from, 0
	while flown < 62 do
		for p, at in swung do
			local r = os.clock() - at < 0.32 and p.Parent and Run.Root(p)
			local off = r and pos - r.Position
			if off and off.Magnitude < 9 and (off.Magnitude < 3 or (r.CFrame.LookVector * FLAT).Unit:Dot(((off * FLAT).Magnitude > 0.1 and (off * FLAT) or FLAT).Unit) > 0.1) then
				local back = chest(d)
				local home = back - pos
				all("ShotHit", { Pos = pos, Color = GOLD })
				all("Shot", { From = pos, Dir = home.Unit, Speed = 75, Range = home.Magnitude, Color = GOLD })
				tellBack(p)
				task.delay(home.Magnitude / 75, function()
					all("ShotHit", { Pos = back, Color = GOLD })
					if alive(d) then
						DamageService.Apply(d.Model, Config.Fight.Back, { Player = p, Zone = "Body", Kind = "Bullet" } :: any)
						DamageService.Stagger(d.Model, 1.2)
					end
				end)
				return
			end
		end
		local dt = RunService.Heartbeat:Wait()
		local step = dir * k.Shot * dt
		local hit = cast(pos, pos + step)
		if hit then
			local b = Builds and Builds.Of(hit.Instance)
			if b then
				Builds.Hit(b, k.Bite * Config.Fight.Smash * 0.6, hit.Position)
			end
			break
		end
		pos += step
		flown += step.Magnitude
		for _, p in Run.Alive() do
			local r = Run.Root(p)
			local off = r and r.Position - pos
			if off and (off * FLAT).Magnitude < 2.3 and math.abs(off.Y) < 3.6 then
				if not d.Dead then
					hurt(d, p, k.Bite)
				end
				all("ShotHit", { Pos = pos, Color = k.Color })
				return
			end
		end
		if Fighters.Splash and Fighters.Splash(pos, 2.3, k.Bite * (d.BiteK or 1)) then
			break
		end
	end
	all("ShotHit", { Pos = pos, Color = k.Color })
end

local function shooter(d: any, k: any, root: BasePart, gap: number, t: number)
	local pos = d.Root.Position
	local see = cast(chest(d), root.Position + Vector3.new(0, 1, 0)) == nil
	if gap < k.Near and t > (d.ScaredRest or 0) then
		-- you got close: it runs for a moment, then it is out of breath
		d.ScaredFrom = d.ScaredFrom or t
		if t - d.ScaredFrom > 1.8 then
			d.ScaredFrom, d.ScaredRest = nil, t + 3.2
		else
			local away = (pos - root.Position) * FLAT
			away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
			local goal = pos + away * 14
			if cast(pos, pos + away * 7) then -- (a wall behind it: along the wall)
				local side = Vector3.new(-away.Z, 0, away.X)
				goal = pos + (if cast(pos, pos + side * 9) then -side else side) * 14
			end
			DinoService.MoveTo(d, if d.Fort then d.Fort.Keep(pos, goal) else goal, k.Speed)
			return
		end
	end
	if see and gap < k.Far + 8 and t > (d.NextBite or 0) then
		d.NextBite = t + k.Every * rng:NextNumber(0.9, 1.3)
		DinoService.Stop(d)
		DinoService.Face(d, root.Position)
		d.Model:SetAttribute("AbilityKind", "Spit")
		d.Model:SetAttribute("AbilityDuration", 0.6)
		d.Model:SetAttribute("AbilityAt", now())
		d.MoveLockUntil = os.clock() + 0.75
		task.delay(0.55, function()
			if alive(d) and root.Parent then
				for i = 1, k.Volley or 1 do -- (the witch: three side by side)
					task.spawn(shoot, d, k, root.Position, (i - ((k.Volley or 1) + 1) / 2) * 0.24)
				end
			end
		end)
	elseif not see or gap > k.Far then
		Fighters.Go(d, root.Position, k.Speed)
	else
		-- walks sideways in between
		if t > (d.SideAt or 0) then
			d.SideAt = t + rng:NextNumber(1.2, 2.2)
			d.Side = rng:NextInteger(-1, 1)
		end
		local to = ((root.Position - pos) * FLAT).Unit
		if d.Side == 0 then
			DinoService.Stop(d)
			DinoService.Face(d, root.Position)
		else
			local goal = pos + Vector3.new(-to.Z, 0, to.X) * (d.Side or 1) * 9
			DinoService.MoveTo(d, if d.Fort then d.Fort.Keep(pos, goal) else goal, k.Speed * 0.55)
		end
	end
end

local function slam(d: any, k: any)
	DinoService.Stop(d)
	local size = d.Model:GetAttribute("Size") or 8
	local at = d.Root.Position + d.Root.CFrame.LookVector * size * 0.35
	at = Vector3.new(at.X, d.Root.Position.Y - (d.Model:GetAttribute("HipHeight") or 3), at.Z)
	d.MoveLockUntil = os.clock() + k.Wind + 0.45
	all("Slam", { Pos = at, Radius = k.Radius, Time = k.Wind })
	task.delay(math.max(0, k.Wind - 0.8), function()
		if alive(d) then
			d.Model:SetAttribute("StompAt", now())
		end
	end)
	task.delay(k.Wind, function()
		if not alive(d) then
			return
		end
		if k.Tired then -- (v178: out of breath, hit it now)
			d.Model:SetAttribute("DizzyUntil", now() + k.Tired)
			d.MoveLockUntil = os.clock() + k.Tired
			d.NextBite = math.max(d.NextBite or 0, os.clock() + k.Tired + 0.3)
		end
		EffectsService.ShakeAt(at, 0.5, 60)
		Net.Get("ItemFx"):FireAllClients("Stomp", at, { Radius = k.Radius })
		for _, p in Run.Alive() do
			local r = Run.Root(p)
			if r and ((r.Position - at) * FLAT).Magnitude < k.Radius + 0.8 and r.Position.Y - at.Y < 8 then
				hurt(d, p, k.Bite)
			end
		end
		if Fighters.Splash then
			Fighters.Splash(at, k.Radius, k.Bite * (d.BiteK or 1))
		end
		if Builds then
			Builds.HitNear(at, k.Radius, k.Bite * (d.BiteK or 1) * Config.Fight.Smash)
		end
	end)
end

local function tank(d: any, k: any, root: BasePart, gap: number, t: number)
	if gap <= k.Reach then
		DinoService.Face(d, root.Position)
		if t > (d.NextBite or 0) then
			d.NextBite = t + k.Every * rng:NextNumber(0.9, 1.2)
			slam(d, k)
		else
			DinoService.Stop(d)
		end
	else
		Fighters.Go(d, root.Position, k.Speed)
	end
end

local function ram(d: any, k: any, player: Player, root: BasePart, gap: number, t: number)
	local pos = d.Root.Position
	if gap > 7 and gap < 24 and t > (d.NextRam or 0) and not cast(chest(d), root.Position) then
		d.NextRam = t + rng:NextNumber(4.5, 6.5)
		local dir = ((root.Position - pos) * FLAT).Unit
		local far = gap + 7
		local wall = cast(pos, pos + dir * (far + 3))
		if wall then
			far = math.max(4, wall.Distance - 3)
		end
		local to = pos + dir * far
		local hip = d.Model:GetAttribute("HipHeight") or 3
		DinoService.Stop(d)
		DinoService.Face(d, to)
		d.Model:SetAttribute("RoarAt", now())
		all("Dash", { From = pos - Vector3.new(0, hip, 0), To = to - Vector3.new(0, hip, 0), Width = 5, Time = k.Wind })
		d.Scripted = true
		task.spawn(function()
			task.wait(k.Wind)
			local hit = false
			local t0 = os.clock()
			local ghost = d.Ghost
			d.Ghost = true
			while alive(d) and os.clock() - t0 < far / k.Dash + 0.15 and ((to - d.Root.Position) * FLAT).Magnitude > 1.5 do
				DinoService.MoveTo(d, to, k.Dash)
				for _, p in Run.Alive() do
					local r = Run.Root(p)
					if r and not hit and ((r.Position - d.Root.Position) * FLAT).Magnitude < 4.6 and math.abs(r.Position.Y - d.Root.Position.Y) < 8 then
						hit = true
						d.Model:SetAttribute("AttackStyle", "Headbutt")
						d.Model:SetAttribute("AttackAt", now())
						hurt(d, p, k.Bite * 1.4)
					end
				end
				task.wait(0.05)
			end
			d.Ghost, d.Scripted = ghost, false
			if alive(d) then
				DinoService.Stop(d)
				if not hit then
					d.Model:SetAttribute("DizzyUntil", now() + 1.9) -- (hits count more while it sees stars)
					DamageService.Stagger(d.Model, 1.8)
				end
			end
		end)
		return
	end
	chase(d, k, player, root, gap, t)
end

-- One step -------------------------------------------------------------------------------------------------------

-- after a scientist
local function hound(d: any, k: any, h: any)
	local t = os.clock()
	local at = h.Pos + Vector3.new(0, 3, 0)
	local gap = ((h.Pos - d.Root.Position) * FLAT).Magnitude
	if t < (d.MoveLockUntil or 0) then
		return
	end
	if k.Role == "Shoot" and gap < k.Far and not cast(chest(d), at) then
		DinoService.Stop(d)
		DinoService.Face(d, at)
		if t > (d.NextBite or 0) then
			d.NextBite = t + k.Every * 1.2
			d.Model:SetAttribute("AbilityKind", "Spit")
			d.Model:SetAttribute("AbilityDuration", 0.6)
			d.Model:SetAttribute("AbilityAt", now())
			d.MoveLockUntil = t + 0.75
			task.delay(0.55, function()
				if alive(d) then
					shoot(d, k, at)
				end
			end)
		end
	elseif gap > k.Reach then
		Fighters.Go(d, h.Pos, k.Speed)
	elseif k.Role == "Tank" then
		DinoService.Face(d, at)
		if t > (d.NextBite or 0) then
			d.NextBite = t + k.Every * 1.2
			slam(d, k)
		else
			DinoService.Stop(d)
		end
	else
		DinoService.Stop(d)
		DinoService.Face(d, at)
		if t > (d.NextBite or 0) then
			d.NextBite = t + k.Every * 1.2
			wind(d, k.Wind, "Bite")
			task.delay(k.Wind, function()
				if alive(d) and ((h.Pos - d.Root.Position) * FLAT).Magnitude < k.Reach + 1.5 then
					Fighters.HurtPrey(h, k.Bite * (d.BiteK or 1))
				end
			end)
		end
	end
end

function Fighters.Brain(d: any): boolean
	local kind = KINDS[d.Species]
	if Fighters.Prey and kind and kind.Role and not d.Fort and not d.Leave then
		local h = Fighters.Prey(d)
		if h then
			hound(d, kind, h)
			return true
		end
	end
	if d.Task then -- (busy with the campfire)
		if d.Task(d) then
			return true
		end
	end
	local k = KINDS[d.Species]
	local player = d.Target
	if not k or not k.Role or not player then
		if d.Fort then
			DinoService.Stop(d)
			return true
		end
		return false
	end
	local root = Run.Root(player)
	if not root or not DinoService.ValidTarget(player, d) then
		d.Target = nil
		return d.Fort ~= nil
	end
	local t = os.clock()
	local off = root.Position - d.Root.Position
	local gap = (off * FLAT).Magnitude
	if gap < 38 then
		d.LastSeenTarget = t
	end
	if not d.Hunter and (gap > 62 or t - d.LastSeenTarget > 7) then
		d.Target = nil
		DinoService.SetState(d, "Return")
		return false
	end
	if d.State ~= "Attack" then
		DinoService.SetState(d, "Attack")
	end
	if d.Leave then -- (out of its den first)
		if ((d.Leave - d.Root.Position) * FLAT).Magnitude > 2.5 and t < d.LeaveBy then
			d.Ghost = true
			DinoService.MoveTo(d, d.Leave, math.max(k.Speed, 11))
			return true
		end
		d.Leave, d.Ghost = nil, nil
	end
	if d.Fort and (math.abs(off.Y) > 9.5 or d.Fort.Apart(d.Root.Position, root.Position)) then
		Fighters.Go(d, root.Position, math.max(k.Speed, 9)) -- (on another floor: come and get them)
	elseif k.Role == "Shoot" then
		shooter(d, k, root, gap, t)
	elseif k.Role == "Tank" then
		tank(d, k, root, gap, t)
	elseif k.Role == "Ram" then
		ram(d, k, player, root, gap, t)
	else
		chase(d, k, player, root, gap, t)
	end
	return true
end

function Fighters.Attach(m: Model, bite: number)
	local d = DinoService.Get(m) :: any
	if d then
		d.BiteK = bite
		d.Brain = Fighters.Brain
	end
end

function Fighters.Setup(run: any, builds: any)
	Run, Builds = run, builds
end

function Fighters.Init()
	-- a hit makes the light ones stop for a blink, so you see that it hurt
	DamageService.Damaged:Connect(function(target: Model, _amount: number, info: any)
		local d = info.Player and DinoService.Get(target) :: any
		local k = d and KINDS[d.Species]
		if k and k.Role ~= "Tank" and not d.Scripted and os.clock() > (d.NextFlinch or 0) then
			d.NextFlinch = os.clock() + 1.1
			DamageService.Stagger(target, 0.3)
		end
	end)
	WeaponService.Fired:Connect(function(player: Player, weaponId: string)
		local def = Weapons.List[weaponId]
		if def and def.Category == "Melee" then
			swung[player] = os.clock()
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		turn[p], swung[p] = nil, nil
	end)
end

-- the height of the ground under a point (tests, Raids)
Fighters.Ground = WorldShape.Height

return Fighters