-- Survival/Helpers (v181): what the scientists do once they are home (Survival/Lost brings them). Each has a job:
--   Heal    Dr. Rosa throws heals at whoever is hurt. A throw that lands on you (or next to you) heals you
--   Food    Dr. Finn goes out by day, finds meat and brings it to the fire, where it cooks on its own
--   Gather  Dr. Mei chops trees and breaks scrap piles, feeds the fire and the grinder, and plants a new tree
--   Fight   Dr. Otto shoots at everything that attacks. He guards the camp, or comes along with you (COME / STAY)
-- They walk by themselves, at night all of them stay in the light. Dinos bite them (Survival/Fighters asks Prey and
-- Splash). They never heal alone: a bandage heals them, and a bandage gets them up again when they are knocked out.
-- The server only knows where they stand (attributes At and Yaw, five times a second); the walking you see is made by
-- Controllers/RunPeople. Other attributes: Role, Health, MaxHealth, Down, Pose, Load (what they carry), ActAt.
-- Numbers: Config.Survival.Helpers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Survival)
local Net = require(Shared.Modules.Net)
local WorldShape = require(Shared.Modules.WorldShape)
local Services = ServerScriptService.Server.Services
local DamageService = require(Services.DamageService)
local DataService = require(Services.DataService)
local DinoService = require(Services.DinoService)
local DownedService = require(Services.DownedService)
local Builds = require(Services.Survival.Builds)
local Fighters = require(Services.Survival.Fighters)
local Gather = require(Services.Survival.Gather)
local Loose = require(Services.Survival.Loose)
local Press = require(Services.Survival.Press)
local Raids = require(Services.Survival.Raids)

local Helpers = {}

local H = Config.Helpers
local FLAT = Vector3.new(1, 0, 1)
local rng = Random.new()
local Run: any

type Helper = {
	Index: number, Name: string, Role: string, Model: Model, Root: BasePart, Pos: Vector3, Yaw: number, Health: number, Down: boolean,
	Prompt: ProximityPrompt, Job: string, Goal: Vector3?, Thing: any, Load: { string }, WaitTill: number, NextAct: number, NextSay: number,
	Side: number, Near: number, NearAt: number, GhostTill: number, With: Player?, Turn: boolean?, Foe: any,
}
local list: { [number]: Helper } = {}
Helpers.List = list

local SAY = {
	Heal = { "Catch!", "This will help!", "Good as new!" },
	Food = { "Dinner is coming!", "I found meat!", "Who is hungry?" },
	Gather = { "Wood for the fire!", "Look what I found!", "I planted a new tree!" },
	Fight = { "Take that!", "Get away from us!", "I got this one!" },
	Hurt = { "Ouch!", "Help me!", "I need a bandage!" },
	Up = { "Thank you!", "I'm back!", "Let's go on!" },
}
local function say(h: Helper, what: string)
	if os.clock() > h.NextSay then
		h.NextSay = os.clock() + 7
		local words = SAY[what]
		Run.Fire("LostSay", { Model = h.Model, Text = words[rng:NextInteger(1, #words)] })
	end
end

local function pose(h: Helper, name: string)
	if h.Model:GetAttribute("Pose") ~= name then
		h.Model:SetAttribute("Pose", name)
	end
end

local function carry(h: Helper, load: { string })
	h.Load = load
	h.Model:SetAttribute("Load", load[1])
end

local function act(h: Helper)
	h.Model:SetAttribute("ActAt", workspace:GetServerTimeNow())
end

local function flat(a: Vector3, b: Vector3): number
	return ((a - b) * FLAT).Magnitude
end

local function face(h: Helper, at: Vector3)
	local to = (at - h.Pos) * FLAT
	if to.Magnitude > 0.1 then
		h.Yaw = math.atan2(-to.X, -to.Z)
	end
end

local function put(h: Helper)
	h.Pos = Vector3.new(h.Pos.X, WorldShape.Height(h.Pos.X, h.Pos.Z), h.Pos.Z)
	h.Root.CFrame = CFrame.new(h.Pos) * CFrame.Angles(0, h.Yaw, 0) * h.Root.PivotOffset:Inverse()
	h.Model:SetAttribute("At", h.Pos)
	h.Model:SetAttribute("Yaw", h.Yaw)
end

-- Walking ---------------------------------------------------------------------------------------------------------------

local UP = Vector3.new(0, 2.6, 0)
local TURNS = { 0, 32, -32, 62, -62, 95, -95 }

local function blocked(h: Helper, dir: Vector3): boolean
	local to = h.Pos + dir * 3.4
	if to.Magnitude > Run.Open() - 5 or WorldShape.CellAt(to.X, to.Z).Kind == "wall" then
		return true
	end
	local fire = (to * FLAT).Magnitude
	if fire < 5.6 and fire < (h.Pos * FLAT).Magnitude then
		return true
	end
	return Builds.InWay(h.Pos, dir, 3.4) ~= nil or Fighters.Cast(h.Pos + UP, h.Pos + UP + dir * 3.4) ~= nil
end

-- one step towards a point, round what stands in the way. true = there
local function walk(h: Helper, goal: Vector3, speed: number, dt: number, close: number?): boolean
	local to = (goal - h.Pos) * FLAT
	local gap = to.Magnitude
	if gap < (close or 1.6) then
		return true
	end
	local t = os.clock()
	if h.Goal ~= goal or gap < h.Near - 2 then
		h.Goal, h.Near, h.NearAt = goal, gap, t
	elseif t - h.NearAt > 5 then
		h.NearAt, h.GhostTill = t, t + 1.6 -- (stuck: straight through, better than standing there for ever)
	end
	local dir = to.Unit
	if t > h.GhostTill then
		for _, deg in TURNS do
			local d = CFrame.Angles(0, math.rad(deg * h.Side), 0):VectorToWorldSpace(to.Unit)
			if not blocked(h, d) then
				dir = d
				if deg < 0 then
					h.Side = -h.Side -- (keeps going round on the same side)
				end
				break
			end
		end
	end
	h.Yaw = math.atan2(-dir.X, -dir.Z)
	h.Pos += dir * math.min(gap, speed * dt)
	put(h)
	return false
end

-- a little walk round the camp, a look at the fire, on again
local function stroll(h: Helper, dt: number)
	if h.Job ~= "Stroll" then
		h.Job, h.Thing = "Stroll", nil
		h.WaitTill = 0
	end
	if h.Thing then
		if walk(h, h.Thing, H.Walk, dt) then
			h.Thing = nil
			h.WaitTill = os.clock() + rng:NextNumber(2, 6)
			face(h, Vector3.zero)
			put(h)
		end
	elseif os.clock() > h.WaitTill then
		local far = math.min(Run.CampLight() - 8, 40)
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(9, if h.Role == "Fight" then far else far * 0.7)
		h.Thing = Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
	end
end

-- Who is dangerous --------------------------------------------------------------------------------------------------------

local function hostile(d: any): boolean
	if d.Dead or d.Owner or d.Fort or not d.Model.Parent or (d.Model:GetAttribute("Health") or 0) <= 0 then
		return false
	end
	if d.Target or d.Task or d.Hunter then
		return true
	end
	return not d.Model:GetAttribute("Guard") and (string.sub(d.Species, 1, 4) == "Husk" or d.Species == "Deinonychus")
end

local function nearestFoe(at: Vector3, studs: number): any
	local best, bd = nil, studs
	for _, d in DinoService.All() :: any do
		local gap = flat(d.Root.Position, at)
		if gap < bd and hostile(d) then
			best, bd = d, gap
		end
	end
	return best, bd
end

-- a dino asks: is one of them easier to get than the player I am after? (Survival/Fighters)
local function prey(d: any): any
	local t = os.clock()
	local h = d.Prey
	if h and (h.Down or not list[h.Index] or t > (d.PreyTill or 0) or flat(h.Pos, d.Root.Position) > 45) then
		h, d.Prey = nil, nil
	end
	if h or t < (d.PreyLook or 0) then
		return h
	end
	d.PreyLook = t + rng:NextNumber(0.8, 1.4)
	if next(list) == nil or not hostile(d) then
		return nil
	end
	local target = d.Target and Run.Root(d.Target)
	local limit = math.min(H.Notice, if target then flat(target.Position, d.Root.Position) - 4 else math.huge)
	for _, x in list do
		local gap = flat(x.Pos, d.Root.Position)
		if not x.Down and gap < limit then
			local after = 0
			for _, o in DinoService.All() :: any do
				after += if o.Prey == x and not o.Dead then 1 else 0
			end
			if after < H.Hunters then
				h, limit = x, gap
			end
		end
	end
	if h then
		d.Prey, d.PreyTill = h, t + 7
	end
	return h
end

-- Heal, hurt, get up --------------------------------------------------------------------------------------------------------

local function show(h: Helper)
	h.Model:SetAttribute("Health", math.ceil(h.Health))
	h.Model:SetAttribute("Down", h.Down or nil)
	local q = h.Prompt
	if h.Down then
		q.ActionText, q.ObjectText, q.HoldDuration, q.Enabled = "REVIVE", "1 Bandage", 1.6, true
	elseif h.Health < H.Health * 0.8 then
		q.ActionText, q.ObjectText, q.HoldDuration, q.Enabled = "HEAL", "1 Bandage", 0.5, true
	elseif h.Role == "Fight" then
		q.ActionText, q.ObjectText, q.HoldDuration, q.Enabled = if h.With then "STAY HERE" else "COME WITH ME", h.Name, 0, true
	else
		q.Enabled = false
	end
end

function Helpers.Show(h: Helper)
	pose(h, if h.Down then "Down" else "Home")
	show(h)
end

function Helpers.Hurt(h: Helper, amount: number)
	if h.Down or list[h.Index] ~= h or Run.State ~= "Play" then
		return
	end
	h.Health = math.max(0, h.Health - amount)
	h.Model:SetAttribute("HurtAt", workspace:GetServerTimeNow())
	if h.Health <= 0 then
		h.Down, h.With, h.Job, h.Thing = true, nil, "", nil
		for _, kind in h.Load do -- (what they carried falls down)
			Loose.Burst(kind, 1, h.Pos + UP, 0.5)
		end
		carry(h, {})
		pose(h, "Down")
		Run.Fire("HelperDown", { Name = h.Name, Pos = h.Pos })
	else
		say(h, "Hurt")
	end
	show(h)
end

local function bandage(player: Player): boolean
	local data = DataService.GetData(player)
	local n = data and data.Consumables.Bandage or 0
	if n <= 0 then
		Net.Get("Notify"):FireClient(player, { Kind = "Warning", Text = "You need a bandage!" })
		return false
	end
	data.Consumables.Bandage = if n > 1 then n - 1 else nil
	DataService.Replicate(player, "Consumables")
	return true
end

function Helpers.Press(h: Helper, player: Player)
	local root = Run.Root(player)
	if Run.State ~= "Play" or list[h.Index] ~= h or not root or DownedService.IsDowned(player) or Run.P(player).Dead or flat(root.Position, h.Pos) > 16 then
		return
	end
	if h.Down or h.Health < H.Health * 0.8 then
		if not bandage(player) then
			return
		end
		local was = h.Down
		h.Down = false
		h.Health = math.min(H.Health, h.Health + H.Bandage)
		h.WaitTill, h.NextSay = 0, 0
		pose(h, "Home")
		say(h, "Up")
		Run.Fire("HelperUp", { Name = h.Name, Pos = h.Pos, Up = was })
	elseif h.Role == "Fight" then
		h.With = if h.With then nil else player
		h.Job, h.Thing = "", nil
		Run.Fire("LostSay", { Model = h.Model, Text = if h.With then "I'm coming with you!" else "I guard the camp!" })
	end
	show(h)
end

-- something hits the ground, or flies by: true = it hit one of them (Survival/Fighters)
local function splash(at: Vector3, radius: number, amount: number): boolean
	local hit = false
	for _, h in list do
		if not h.Down and flat(h.Pos, at) < radius and math.abs(at.Y - h.Pos.Y) < 8 then
			hit = true
			Helpers.Hurt(h, amount)
		end
	end
	return hit
end

-- The four jobs -----------------------------------------------------------------------------------------------------------------

local JOBS: { [string]: (Helper, number) -> () } = {}

local function health(player: Player): (Humanoid?, number)
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	return hum, if hum and hum.Health > 0 then hum.Health / hum.MaxHealth else 1
end

function JOBS.Heal(h, dt)
	local who, low = nil, 0.86
	for _, p in Run.Alive() do
		local root = Run.Root(p)
		local _, k = health(p)
		if root and k < low and not DownedService.IsDowned(p) and flat(root.Position, Vector3.zero) < Run.CampLight() + 30 then
			who, low = p, k
		end
	end
	local root = who and Run.Root(who)
	if not root then
		stroll(h, dt)
		return
	end
	h.Job = "Heal"
	if flat(root.Position, h.Pos) > H.ThrowFar then
		walk(h, root.Position, H.Run, dt)
		return
	end
	face(h, root.Position)
	put(h)
	if os.clock() < h.NextAct then
		return
	end
	h.NextAct = os.clock() + H.ThrowEvery
	act(h)
	say(h, "Heal")
	local from = h.Pos + Vector3.new(0, 5, 0)
	local fly = math.clamp((root.Position - from).Magnitude / 38, 0.35, 1.3)
	-- (where you will be: run on and it hits you, turn round and it misses)
	local at = root.Position + root.AssemblyLinearVelocity * FLAT * fly
	local token = Run.Token
	task.delay(0.25, function()
		Run.Fire("HealToss", { From = from, To = at, Time = fly })
		task.wait(fly)
		if Run.Token ~= token or Run.State ~= "Play" then
			return
		end
		local hit = {}
		for _, p in Run.Alive() do
			local r = Run.Root(p)
			local hum = health(p)
			if r and hum and hum.Health > 0 and not DownedService.IsDowned(p) and (r.Position - at).Magnitude < H.ThrowHit then
				hum.Health = math.min(hum.MaxHealth, hum.Health + H.ThrowHeal)
				table.insert(hit, p.UserId)
			end
		end
		Run.Fire("HealHit", { Pos = at, Ids = hit, N = H.ThrowHeal })
	end)
end

-- by day, and early enough to be back before dark
local function mayGoOut(): boolean
	local info = Run.Phase()
	return not Run.IsNight and info.Name == "Day" and (info.Progress or 0) < 0.72
end

local function quiet(pos: Vector3, studs: number): boolean
	for _, p in Run.Alive() do
		local r = Run.Root(p)
		if r and flat(r.Position, pos) < studs then
			return false
		end
	end
	return true
end

-- everything they carry flies in, one after the other
local function deliver(h: Helper, where: string)
	local load = h.Load
	carry(h, {})
	act(h)
	local from, token = h.Pos + Vector3.new(0, 4.5, 0), Run.Token
	task.spawn(function()
		for _, kind in load do
			if Run.Token ~= token then
				return
			end
			if not Loose.Feed(where, kind, from) and not Loose.Feed(if where == "Fire" then "Grinder" else "Fire", kind, from) then
				Loose.Burst(kind, 1, from, 0.4)
			end
			task.wait(0.35)
		end
	end)
	h.Job, h.WaitTill = "", 0
	h.NextAct = os.clock() + rng:NextNumber(H.Rest[1], H.Rest[2])
end

-- (they all come home when it gets dark or something is after them)
local function goHome(h: Helper, dt: number)
	local where = "Fire"
	if #h.Load > 0 and h.Role == "Gather" and (Config.Items[h.Load[1]].Fire == nil or Run.Fuel > Run.FuelMax() * 0.7) then
		where = "Grinder"
	end
	local goal = if where == "Fire" then Vector3.zero else Config.Grinder.Pos
	if walk(h, goal, if #h.Load > 0 then H.Walk * 1.2 else H.Run, dt, 8.5) then
		if #h.Load > 0 then
			face(h, goal)
			put(h)
			say(h, h.Role)
			deliver(h, where)
		else
			h.Job = ""
		end
	end
end

local function randomSpot(r0: number, r1: number): Vector3?
	for _ = 1, 20 do
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(r0, r1)
		local p = Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local kind = WorldShape.CellAt(p.X, p.Z).Kind
		if kind ~= "wall" and kind ~= "water" and kind ~= "bank" and not Raids.Within(p) then
			return p
		end
	end
	return nil
end

-- food in the camp that nobody has eaten yet
local function leftovers(): number
	local n = 0
	for _, t in Loose.All() :: any do
		if Config.Items[t.Kind].Food and t.Root.Parent and (t.Root.Position * FLAT).Magnitude < 40 then
			n += 1
		end
	end
	return n
end

function JOBS.Food(h, dt)
	if h.Job == "Out" then
		if not mayGoOut() then
			h.Job = "Back"
		elseif walk(h, h.Thing.Pos, H.Out, dt, 2.5) then
			h.Job, h.WaitTill = "Work", os.clock() + (if h.Thing.Model then 1 else H.HuntSeconds)
		end
	elseif h.Job == "Work" then
		pose(h, "Work")
		if os.clock() > h.WaitTill then
			pose(h, "Home")
			local thing = h.Thing
			if not thing.Model then
				carry(h, { if rng:NextNumber() < 0.3 then "MeatM" else "MeatS" })
			elseif (Loose.All() :: any)[thing.Model] and not (Loose.All() :: any)[thing.Model].Held then
				carry(h, { (Loose.All() :: any)[thing.Model].Kind })
				Loose.Remove(thing.Model)
			end
			h.Job = "Back"
		end
	elseif h.Job == "Back" then
		goHome(h, dt)
	elseif os.clock() > h.NextAct and mayGoOut() and leftovers() < 2 + #Players:GetPlayers() then
		-- meat that lies around and nobody took, else a hunt of their own
		local best, bd = nil, H.Far
		for m, t in Loose.All() :: any do
			if Config.Items[t.Kind].Cook and not t.Held and t.Root.Parent and os.clock() - t.At > 15 then
				local gap = flat(t.Root.Position, Vector3.zero)
				if gap < math.min(bd, Run.Open() - 12) and quiet(t.Root.Position, 16) then
					best, bd = { Pos = t.Root.Position, Model = m }, gap
				end
			end
		end
		local spot = if best then nil else randomSpot(Run.CampLight() + 22, math.min(Run.Open() - 14, Run.CampLight() + 70))
		h.Thing = best or (spot and { Pos = spot })
		h.Job = if h.Thing then "Out" else ""
	else
		stroll(h, dt)
	end
end

function JOBS.Gather(h, dt)
	if h.Job == "Out" then
		if not mayGoOut() or not h.Thing.Full then
			h.Job = "Back"
		elseif walk(h, h.Thing.Pos, H.Out, dt, h.Thing.Radius + 2.8) then
			face(h, h.Thing.Pos)
			put(h)
			h.Job, h.WaitTill = "Work", os.clock() + H.WorkSeconds
		end
	elseif h.Job == "Work" then
		pose(h, "Work")
		if not h.Thing.Full or os.clock() > h.WaitTill then
			pose(h, "Home")
			if h.Thing.Full then
				local tree = h.Thing.Kind == "Tree"
				carry(h, Gather.Harvest(h.Thing, h.Pos, H.Carry))
				if tree then -- (a new one for the old one, so the forest stays)
					Gather.Plant(h.Pos + Vector3.new(rng:NextNumber(-4, 4), 0, rng:NextNumber(-4, 4)))
				end
			end
			h.Job = "Back"
		end
	elseif h.Job == "Back" then
		goHome(h, dt)
	elseif os.clock() > h.NextAct and mayGoOut() then
		h.Turn = not h.Turn -- wood, scrap, wood, scrap ...
		local want = if h.Turn then "Tree" else "Scrap"
		local best, bd = nil, H.Far
		for _, b in Gather.Breaks do
			if b.Kind == want and b.Full then
				local gap = flat(b.Pos, Vector3.zero)
				if gap > Run.CampLight() + 4 and gap < math.min(bd, Run.Open() - 12) and quiet(b.Pos, 14) and not Raids.Within(b.Pos) then
					best, bd = b, gap
				end
			end
		end
		h.Thing = best
		h.Job = if best then "Out" else ""
	else
		stroll(h, dt)
	end
end

function JOBS.Fight(h, dt)
	local p = h.With
	local root = p and p.Parent == Players and not Run.P(p).Dead and Run.Root(p) or nil
	if p and not root then
		h.With = nil
		show(h)
	end
	local home = if root then root.Position * FLAT else Vector3.zero
	-- (stays with one until it is down)
	local foe, gap = h.Foe, 0
	if foe and hostile(foe) and flat(foe.Root.Position, h.Pos) < H.Shoot + 4 then
		gap = flat(foe.Root.Position, h.Pos)
	else
		foe, gap = nearestFoe(h.Pos, H.Shoot + 14)
		h.Foe = foe
	end
	if foe and flat(foe.Root.Position, home) < (if root then 50 else Run.CampLight() + 30) then
		h.Job = "Fight"
		if gap > H.Shoot or Fighters.Cast(h.Pos + UP, foe.Root.Position) then
			walk(h, foe.Root.Position, H.Run, dt)
			return
		end
		face(h, foe.Root.Position)
		if gap < 8 then -- (a step back, still looking at it)
			local back = h.Pos + ((h.Pos - foe.Root.Position) * FLAT).Unit * H.Walk * dt
			if WorldShape.CellAt(back.X, back.Z).Kind ~= "wall" and not Fighters.Cast(h.Pos + UP, back + UP) then
				h.Pos = back
			end
		end
		put(h)
		if os.clock() > h.NextAct then
			h.NextAct = os.clock() + H.ShootEvery
			act(h)
			local from = h.Pos + Vector3.new(0, 4, 0)
			local to = foe.Root.Position
			local fly = (to - from).Magnitude / 90
			Run.Fire("Shot", { From = from, Dir = (to - from).Unit, Speed = 90, Range = (to - from).Magnitude, Color = Color3.fromRGB(110, 220, 255) })
			task.delay(fly, function()
				if hostile(foe) then
					Run.Fire("ShotHit", { Pos = foe.Root.Position, Color = Color3.fromRGB(110, 220, 255) })
					local _, dead = DamageService.Apply(foe.Model, H.Damage + H.DamagePerNight * (Run.Night - 1), { Zone = "Body", Kind = "Bullet" } :: any)
					if dead then
						say(h, "Fight")
					elseif not foe.Prey and rng:NextNumber() < 0.35 then
						foe.Prey, foe.PreyTill = h, os.clock() + 6 -- (now it is angry)
					end
				end
			end)
		end
		return
	end
	if not root then
		stroll(h, dt)
		return
	end
	h.Job = "Follow"
	-- (inside a building of the raids there are stairs and gates: waits at the door)
	if not Raids.Within(root.Position) then
		local far = flat(root.Position, h.Pos)
		if far > 110 then
			h.Pos = root.Position - root.CFrame.LookVector * 9
			put(h)
		elseif far > 9 then
			walk(h, root.Position, if far > 22 then 24 else H.Out, dt, 7)
		end
	end
end

-- five times a second
function Helpers.Step(dt: number)
	for _, h in list do
		if h.Down or not h.Model.Parent then
			continue
		end
		if h.Role ~= "Fight" then
			local foe, gap = nearestFoe(h.Pos, 11)
			if foe then -- run! To the fire, and round it
				pose(h, "Home")
				if h.Job == "Work" or h.Job == "Out" then
					h.Job = "Back"
				end
				local away = ((h.Pos - foe.Root.Position) * FLAT)
				away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
				local in_ = -(h.Pos * FLAT)
				local goal = h.Pos + (away + (if in_.Magnitude > 14 then in_.Unit * 0.8 else Vector3.new(-away.Z, 0, away.X))).Unit * 10
				h.GhostTill = 0
				walk(h, goal, if gap < 7 then H.Run else H.Out, dt)
				continue
			end
		end
		JOBS[h.Role](h, dt)
	end
end

-- somebody new is home (Survival/Lost): from now on this file moves the model
function Helpers.Add(index: number, def: any, model: Model, hp: number?)
	local root = model.PrimaryPart :: BasePart
	local prompt = Instance.new("ProximityPrompt")
	prompt.MaxActivationDistance, prompt.RequiresLineOfSight = 9, false
	prompt.Enabled = false
	prompt.Parent = root
	local at = model:GetPivot()
	local _, yaw = at:ToOrientation()
	local h: any = {
		Index = index, Name = def.Name, Role = def.Role, Model = model, Root = root, Pos = at.Position, Yaw = yaw, Health = math.min(H.Health, hp or H.Health),
		Down = hp ~= nil and hp <= 0, Prompt = prompt, Job = "", Load = {}, WaitTill = 0, NextAct = os.clock() + 6 + index * 3, NextSay = 0,
		Side = 1, Near = math.huge, NearAt = os.clock(), GhostTill = 0,
	}
	list[index] = h
	model:SetAttribute("MaxHealth", H.Health)
	model:SetAttribute("Name", def.Name)
	model:SetAttribute("Role", def.Role)
	pose(h, if h.Down then "Down" else "Home")
	put(h)
	show(h)
	Press.On(prompt, function(player)
		Helpers.Press(h, player)
	end)
end

function Helpers.Setup(run: any)
	Run = run
	table.clear(list) -- (the models belong to Survival/Lost)
	Fighters.Prey, Fighters.Splash, Fighters.HurtPrey = prey, splash, Helpers.Hurt
end

Helpers.Jobs = JOBS -- (tests)

return Helpers
