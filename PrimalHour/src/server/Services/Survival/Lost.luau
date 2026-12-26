-- Survival/Lost (v177): the four lost scientists. Each one sits in a cage somewhere on the map with dinos asleep around
-- it. The board at the camp shows who is missing; a click on a picture shows everybody the way.
--   * v180: every cage has its own job, four out of these six, in another order every run (TASKS):
--       Key     one of the guards carries the key, beat that one      Seals   smash the dark stones round the cage
--       Wheel   turn it again and again while they run at you         Hold    start the lock breaker and stay with it
--       Runes   press the coloured stones in the right order          Thief   little dinos stole the keys, catch them
--   * v180: the more of them are home, the harder the next one: stronger guards, longer jobs, a bigger pack on the
--     way home (Config.LostHard, step = how many are safe)
--   * take the scientist on your back and carry them to the campfire. The pack smells it and comes after you
--   * fall on the way and they sit down where you fell: somebody has to pick them up again
--   * every scientist who is home lets each night count one day more (like a bed), so thirty days go by faster, and
--     does something for you as well (Perk: the fire burns slower, stronger tools, longer light)
--   * v181: once they are home they walk around and work for you, each in their own way (Survival/Helpers)
-- Who they are and who guards them: Config.Survival.Lost.
-- ReplicatedStorage: Run_Found (how many are safe), Run_FindPos / Run_FindName (where the board points).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Survival)
local Net = require(Shared.Modules.Net)
local WorldShape = require(Shared.Modules.WorldShape)
local Services = ServerScriptService.Server.Services
local DinoService = require(Services.DinoService)
local DownedService = require(Services.DownedService)
local Events = require(Services.Survival.Events)
local Helpers = require(Services.Survival.Helpers)
local Press = require(Services.Survival.Press)

local Lost = {}

local RS = ReplicatedStorage
local FLAT = Vector3.new(1, 0, 1)
-- State: Cage (locked in), Free (sits there, waiting), Carried, Safe
type Person = {
	Index: number, Def: any, State: string, Model: Model, Cage: any, Center: Vector3, Prompt: ProximityPrompt, Lock: ProximityPrompt,
	Left: { [string]: number }, Mobs: { [Model]: string }, By: Player?, Weld: Weld?, Last: Vector3,
	NextHunt: number, Hunters: { Model }, NextSay: number,
	-- v180 the job: Task = which one, Done = the lock is free, Things = what stands there for it
	Task: string, Done: boolean, Hard: number, Things: { Instance }, Job: any, Sign: TextLabel, Origin: CFrame, Harder: boolean?,
}
local HARD = Config.LostHard
local SAY = {
	Free = { "You found me!", "Take me home!", "Is it safe now?" },
	Stay = { "Don't leave me here!", "Stay with me!", "It is working!" },
	Run = { "They are behind us!", "Run, run, run!", "Don't look back!", "I can see the fire!", "You are so strong!", "Faster, please!" },
}
local rng = Random.new()
local people: { [number]: Person } = {}
local Run: any
local board: any = nil
local shownFor: number? = nil
-- where they arrive in the camp
local HOME = { Vector3.new(13, 0, 15), Vector3.new(4, 0, 19), Vector3.new(-7, 0, 18), Vector3.new(-17, 0, 10) }

local function count(): number
	local n = 0
	for _, p in people do
		if p.State == "Safe" then
			n += 1
		end
	end
	return n
end

local function tell(player: Player, kind: string, data: any?)
	Net.Get("Run"):FireClient(player, kind, data or {})
end

local function find(i: number?)
	shownFor = i
	local p = i and people[i]
	RS:SetAttribute("Run_FindName", p and p.Def.Name or nil)
	RS:SetAttribute("Run_FindPos", p and p.Last or nil)
end

local function onBoard(player: Player, i: number)
	local p = people[i]
	if not p or Run.State ~= "Play" then
		return
	end
	if p.State == "Safe" then
		tell(player, "LostSafe", { Name = p.Def.Name })
	elseif (p.Last * FLAT).Magnitude > Run.Open() then
		tell(player, "LostFar", { Name = p.Def.Name })
	else
		find(i)
		Run.Fire("LostFind", { Name = p.Def.Name, Hard = count() })
	end
end

-- a few words over the head of the scientist (the client draws the bubble)
local function say(p: Person, kind: string)
	local list = SAY[kind]
	Run.Fire("LostSay", { Model = p.Model, Text = list[rng:NextInteger(1, #list)] })
end

-- some of the pack come running at this player
local function wake(p: Person, player: Player, list: { string }, at: Vector3, spread: number)
	local group = {}
	for i, id in list do
		local a = rng:NextNumber(0, math.pi * 2)
		local pos = at + Vector3.new(math.cos(a), 0, math.sin(a)) * spread
		local m = Run.SpawnDino(id, pos, { Group = group, Index = i, Kind = "Curse", Health = 0.75 + p.Hard * 0.12, Bite = 0.75 + p.Hard * 0.1 })
		if m then
			Run.Fire("Rise", { Pos = pos })
			table.insert(p.Hunters, m)
			DinoService.Hunt(m, player)
		end
	end
end

local function hunting(p: Person): number
	for i = #p.Hunters, 1, -1 do
		local m = p.Hunters[i]
		if not m.Parent or (m:GetAttribute("Health") or 0) <= 0 then
			table.remove(p.Hunters, i)
		end
	end
	return #p.Hunters
end

-- (one rig: only its root is anchored, everything else hangs on it)
local function setAnchored(m: Model, on: boolean)
	(m.PrimaryPart :: BasePart).Anchored = on
end

local function pose(p: Person, name: string)
	p.Model:SetAttribute("Pose", name)
end

local function hard(p: Person): any
	return HARD[math.clamp(p.Hard + 1, 1, #HARD)]
end

-- what to do here, big over the cage
local function line(p: Person, icon: string, text: string)
	local s = `{icon} {text}`
	if p.Sign.Text ~= s then
		p.Sign.Text = s
	end
end

local function nearest(at: Vector3, studs: number): Player?
	local best, bd = nil, studs
	for _, player in Run.Alive() do
		local root = Run.Root(player)
		local d = root and ((root.Position - at) * FLAT).Magnitude or math.huge
		if d < bd then
			best, bd = player, d
		end
	end
	return best
end

local function prompt(parent: Instance, action: string, object: string, hold: number): ProximityPrompt
	local q = Instance.new("ProximityPrompt")
	q.ActionText, q.ObjectText, q.HoldDuration = action, object, hold
	q.MaxActivationDistance = 11
	q.RequiresLineOfSight = false
	q.Parent = parent
	return q
end

local function free(p: Person)
	if p.Done then
		return
	end
	p.Done = true
	p.Lock.ActionText, p.Lock.ObjectText, p.Lock.HoldDuration, p.Lock.Enabled = "OPEN", "Cage", 0.8, true
	line(p, "\u{1F513}", "Open the cage!")
	Run.Fire("LostClear", { Name = p.Def.Name, Pos = p.Last })
end

-- The six jobs ----------------------------------------------------------------------------------------------------------
-- Begin = put it there, Lock = somebody holds the prompt on the lock, Step = twice a second while somebody is near

local TASKS: { [string]: { Begin: ((Person) -> ())?, Lock: ((Person, Player) -> ())?, Step: ((Person, Player) -> ())? } } = {}

TASKS.Key = {
	Begin = function(p)
		p.Lock.Enabled = false
		line(p, "\u{1F511}", "Beat the one with the key!")
	end,
}

TASKS.Seals = {
	Begin = function(p)
		p.Lock.Enabled = false
		local h = hard(p)
		p.Job.Left = h.Seals
		local function show()
			line(p, "\u{1F5FF}", `Smash the dark stones! {h.Seals - p.Job.Left}/{h.Seals}`)
		end
		show()
		for k = 1, h.Seals do
			local a = k / h.Seals * math.pi * 2 + math.pi / 2 + (if h.Seals % 2 == 0 then math.pi / h.Seals else 0)
			local at = p.Origin * Vector3.new(math.cos(a) * 10, 0, math.sin(a) * 10)
			local seal = Events.Totem(CFrame.lookAt(at, p.Origin.Position), h.SealHealth, p.Model.Parent)
			seal:SetAttribute("Seal", true)
			seal:SetAttribute("DisplayName", "Dark Seal")
			table.insert(p.Things, seal)
			local gone = false
			seal:GetAttributeChangedSignal("Health"):Connect(function()
				if gone or (seal:GetAttribute("Health") or 0) > 0 or p.State ~= "Cage" then
					return
				end
				gone = true
				p.Job.Left -= 1
				show()
				Run.Fire("LostSeal", { Pos = seal:GetPivot().Position, Left = p.Job.Left })
				local who = game:GetService("Players"):GetPlayerByUserId(seal:GetAttribute("LastAttacker") or 0) or Run.Alive()[1]
				if p.Job.Left <= 0 then
					free(p)
				elseif who then
					wake(p, who, h.Wave, seal:GetPivot().Position, 7)
				end
			end)
		end
	end,
}

TASKS.Wheel = {
	Begin = function(p)
		p.Job.N = 0
		p.Lock.ActionText, p.Lock.ObjectText, p.Lock.HoldDuration = "TURN", "Wheel", 1.8
		line(p, "\u{2699}\u{FE0F}", `Turn the wheel! 0/{hard(p).Turns}`)
	end,
	Lock = function(p, player)
		local h = hard(p)
		p.Job.N += 1
		Run.Fire("LostTurn", { Pos = p.Center, N = p.Job.N, Of = h.Turns })
		line(p, "\u{2699}\u{FE0F}", `Turn the wheel! {p.Job.N}/{h.Turns}`)
		if p.Job.N >= h.Turns then
			free(p)
			return
		end
		local door = p.Cage.Door :: Model
		door:PivotTo(door:GetPivot() * CFrame.Angles(0, math.rad(20 / h.Turns), 0)) -- (a crack is open)
		wake(p, player, h.Wave, p.Center, 24)
	end,
}

TASKS.Hold = {
	Begin = function(p)
		p.Job.K = 0
		p.Lock.ActionText, p.Lock.ObjectText, p.Lock.HoldDuration = "START", "Lock breaker", 0.6
		line(p, "\u{1F4A3}", "Start the lock breaker!")
	end,
	Lock = function(p, player)
		p.Job.On, p.Job.Next = true, 0
		p.Lock.Enabled = false
		Run.Fire("LostTurn", { Pos = p.Center, N = 0, Of = 0 })
		say(p, "Stay")
	end,
	Step = function(p, player)
		if not p.Job.On then
			return
		end
		local h = hard(p)
		local root = Run.Root(player)
		local close = root and ((root.Position - p.Center) * FLAT).Magnitude < 17
		p.Job.K = math.clamp(p.Job.K + (if close then 0.5 / h.Hold else -0.02), 0, 1)
		line(p, "\u{1F4A3}", if close then `Stay close! {math.floor(p.Job.K * 100)}%` else "Come back to the cage!")
		if p.Job.K >= 1 then
			free(p)
		elseif close and os.clock() > p.Job.Next and hunting(p) < 3 + p.Hard * 2 then
			p.Job.Next = os.clock() + 7
			wake(p, player, h.Wave, p.Center, 26)
		end
	end,
}

local RUNES = {
	{ "\u{1F534}", Color3.fromRGB(255, 70, 60) }, { "\u{1F535}", Color3.fromRGB(70, 140, 255) }, { "\u{1F7E2}", Color3.fromRGB(80, 220, 90) },
	{ "\u{1F7E1}", Color3.fromRGB(255, 214, 60) }, { "\u{1F7E3}", Color3.fromRGB(180, 90, 255) }, { "\u{1F7E0}", Color3.fromRGB(255, 146, 40) },
}
TASKS.Runes = {
	Begin = function(p)
		p.Lock.Enabled = false
		local h = hard(p)
		local RunPlaces = require(ServerStorage.Build.Run.RunPlaces)
		local job = p.Job
		job.N, job.Order, job.Shown = 0, {}, true
		for k = 1, h.Runes do
			job.Order[k] = k
		end
		rng:Shuffle(job.Order)
		local spots = table.clone(job.Order) -- (where a stone stands says nothing about its number)
		rng:Shuffle(spots)
		job.Lamps = {}
		for k = 1, h.Runes do
			local a = -math.pi / 2 + (k - (h.Runes + 1) / 2) * (2.9 / h.Runes)
			local at = p.Origin * Vector3.new(math.cos(a) * 12, 0, math.sin(a) * 12)
			local id = spots[k]
			local stone = RunPlaces.Rune(p.Model.Parent, CFrame.lookAt(at, at + (at - p.Origin.Position) * FLAT), RUNES[id][2])
			table.insert(p.Things, stone)
			job.Lamps[id] = stone:FindFirstChild("Lamp")
			local q = prompt(stone.PrimaryPart :: Instance, "PRESS", RUNES[id][1], 0)
			q.MaxActivationDistance = 7
			Press.On(q, function(player)
				if p.State ~= "Cage" or p.Done then
					return
				end
				local pos = stone:GetPivot().Position + Vector3.new(0, 3, 0)
				if job.Order[job.N + 1] == id then
					job.N += 1
					job.Lamps[id].Material = Enum.Material.Neon
					job.Lamps[id].PointLight.Enabled = true
					Run.Fire("LostRune", { Pos = pos, N = job.N, Good = true })
					if job.N >= h.Runes then
						free(p)
					end
				elseif not job.Lamps[id].PointLight.Enabled then
					job.N = 0
					for _, l in job.Lamps do
						l.Material = Enum.Material.Slate
						l.PointLight.Enabled = false
					end
					Run.Fire("LostRune", { Pos = pos, N = 0 })
					wake(p, player, h.Wave, p.Center, 24)
				end
			end)
		end
	end,
	Step = function(p)
		if p.Done then
			return
		end
		-- (with two of them home the order is only shown for a moment, then you have to remember it)
		local see = p.Hard < 2 or os.clock() % 9 < 4.5
		local s = ""
		for k, id in p.Job.Order do
			s ..= if k <= p.Job.N then "\u{2705}" elseif see then RUNES[id][1] else "\u{2753}"
		end
		line(p, "Press:", s)
	end,
}

TASKS.Thief = {
	Begin = function(p)
		p.Lock.Enabled = false
		p.Job.Left, p.Job.Mobs = hard(p).Thieves, {}
		line(p, "\u{1F511}", "Little dinos have the keys! Catch them!")
	end,
	Step = function(p, player)
		if p.Done then
			return
		end
		local job, h = p.Job, hard(p)
		for i = #job.Mobs, 1, -1 do
			local m = job.Mobs[i]
			local d = m.Parent and DinoService.Get(m)
			if (m:GetAttribute("Health") or 0) <= 0 then
				table.remove(job.Mobs, i)
				job.Left -= 1
				Run.Fire("LostKey", { Name = p.Def.Name, Pos = p.Last, Left = job.Left })
				wake(p, player, h.Wave, p.Center, 20)
			elseif not d then
				table.remove(job.Mobs, i)
			elseif ((d.Root.Position - p.Center) * FLAT).Magnitude > 85 then
				DinoService.Flee(d, d.Root.Position + (d.Root.Position - p.Center) * FLAT, 14) -- (back to the cage)
			end
		end
		if job.Left <= 0 then
			free(p)
			return
		end
		line(p, "\u{1F511}", `Catch the little key thieves! {h.Thieves - job.Left}/{h.Thieves}`)
		while #job.Mobs < job.Left do
			local a = rng:NextNumber(0, math.pi * 2)
			local m = Run.SpawnDino("Microceratus", p.Center + Vector3.new(math.cos(a), 0, math.sin(a)) * 13, { Health = h.ThiefHealth })
			if not m then
				break
			end
			m:SetAttribute("Keeper", true)
			m:SetAttribute("Guard", true)
			m:AddTag("RunKeeper") -- (the client hangs a key over it)
			table.insert(job.Mobs, m)
		end
	end,
}

-- everything of its job new, as hard as it has to be now
local function setTask(p: Person)
	for _, x in p.Things do
		x:Destroy()
	end
	table.clear(p.Things)
	for m in p.Mobs do
		DinoService.Despawn(m)
	end
	for _, m in p.Job and p.Job.Mobs or {} do
		DinoService.Despawn(m)
	end
	table.clear(p.Mobs)
	p.Hard = count()
	p.Done, p.Job = false, {}
	local h = hard(p)
	p.Left = table.clone(h.Guards)
	-- (one more for every second extra player)
	local more = math.floor(#game:GetService("Players"):GetPlayers() / 2)
	p.Left.HuskRunner = (p.Left.HuskRunner or 0) + more
	p.Lock.Enabled, p.Lock.ActionText, p.Lock.ObjectText, p.Lock.HoldDuration = true, "OPEN", "Cage", 1
	local begin = TASKS[p.Task].Begin
	if begin then
		begin(p)
	end
end

local function openCage(p: Person, player: Player)
	if p.State ~= "Cage" then
		return
	end
	if not p.Done then
		local lock = TASKS[p.Task].Lock
		if lock then
			lock(p, player)
		end
		return
	end
	local door = p.Cage.Door :: Model
	pose(p, "Free")
	p.Sign.Parent.Enabled = false
	p.State = "Free"
	p.Lock.Enabled = false
	Run.Fire("LostOpen", { Name = p.Def.Name, Pos = p.Last })
	say(p, "Free")
	local from = door:GetPivot()
	task.spawn(function()
		for k = 1, 14 do
			if not door.Parent then
				return
			end
			door:PivotTo(from * CFrame.Angles(0, math.rad(110) * k / 14, 0))
			task.wait(0.04)
		end
		if p.State == "Free" then
			p.Prompt.Enabled = true
		end
	end)
end

local function drop(p: Person)
	local player = p.By
	if p.Weld then
		p.Weld:Destroy()
		p.Weld = nil
	end
	setAnchored(p.Model, true)
	p.By, p.State = nil, "Free"
	-- (never inside a wall of the fog, never under the ground)
	local at = p.Last
	p.Model:PivotTo(CFrame.new(at.X, math.max(WorldShape.Height(at.X, at.Z), at.Y - 3), at.Z))
	pose(p, "Free")
	p.Prompt.Enabled = true
	if player and player.Parent then
		player:SetAttribute("Run_Carry", nil)
	end
	if shownFor == nil then
		find(p.Index)
	end
end

local function carry(p: Person, player: Player)
	local root = Run.Root(player)
	if p.State ~= "Free" or not root or Run.State ~= "Play" or DownedService.IsDowned(player) or Run.P(player).Dead then
		return
	end
	if player:GetAttribute("DinoSpecies") or player:GetAttribute("Run_Carry") then
		return
	end
	p.State, p.By = "Carried", player
	p.Prompt.Enabled = false
	-- over the left shoulder, head behind you: so you still see where you are going
	local main = p.Model.PrimaryPart :: BasePart
	p.Model:PivotTo(root.CFrame * CFrame.new(-1.3, 2, 0.1) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(-1.5, 0, 0) * main.PivotOffset)
	pose(p, "Carry")
	local w = Instance.new("Weld")
	w.Part0, w.Part1 = root, main
	w.C0 = root.CFrame:ToObjectSpace(main.CFrame)
	w.Parent = main
	p.Weld = w
	setAnchored(p.Model, false)
	player:SetAttribute("Run_Carry", p.Def.Name)
	if shownFor == p.Index then
		find(nil)
	end
	tell(player, "LostCarry", { Name = p.Def.Name })
	p.NextHunt = os.clock() + 7
	p.NextSay = os.clock() + 4
end

-- the way home: every now and then a few of them come out of the dark behind you
local function chase(p: Person, player: Player, root: BasePart)
	local pos = root.Position * FLAT
	if os.clock() > p.NextSay then
		p.NextSay = os.clock() + rng:NextNumber(8, 13)
		say(p, "Run")
	end
	if os.clock() < p.NextHunt or pos.Magnitude < Run.CampLight() + 24 then
		return
	end
	local h = hard(p)
	p.NextHunt = os.clock() + h.ChaseEvery + rng:NextNumber(0, 4)
	if hunting(p) >= 3 + p.Hard then
		return
	end
	local back = if pos.Magnitude > 1 then pos.Unit else Vector3.xAxis
	local at = pos + CFrame.Angles(0, rng:NextNumber(-0.9, 0.9), 0):VectorToWorldSpace(back) * 46
	if at.Magnitude > Run.Open() - 6 then
		at = at.Unit * (Run.Open() - 6)
	end
	wake(p, player, h.Chase, at, 4)
	tell(player, "LostHunt")
end

-- quiet = was home already (a run that goes on on a new server, Survival/Keep); hp = how they were
local function home(p: Person, quiet: boolean?, hp: number?)
	local player = p.By
	if p.Weld then
		p.Weld:Destroy()
		p.Weld = nil
	end
	setAnchored(p.Model, true)
	p.State, p.By = "Safe", nil
	pose(p, "Home")
	local at = HOME[p.Index]
	local y = WorldShape.Height(at.X, at.Z)
	p.Model:PivotTo(CFrame.lookAt(Vector3.new(at.X, y, at.Z), Vector3.new(0, y, 0)))
	p.Prompt.Enabled = false
	Helpers.Add(p.Index, p.Def, p.Model, hp)
	if player then
		player:SetAttribute("Run_Carry", nil)
	end
	if shownFor == p.Index then
		find(nil)
	end
	local plate = board and board.Plates[p.Index]
	local safe = plate and plate:FindFirstChild("Safe", true)
	if safe then
		safe.Visible = true
	end
	for _, m in p.Hunters do -- (they don't dare to come to the fire)
		if m.Parent then
			DinoService.SendHome(m)
		end
	end
	table.clear(p.Hunters)
	Run.Perks[p.Def.Perk] = true
	local n = count()
	RS:SetAttribute("Run_Found", n)
	Run.SetFound(n)
	for _, q in if quiet then {} else game:GetService("Players"):GetPlayers() do
		Run.Bank(q, 40)
	end
	if not quiet then
		Run.Fire("LostHome", { Name = p.Def.Name, Perk = p.Def.PerkText, N = n, Of = #Config.Lost, Pos = p.Model:GetPivot().Position })
	end
	-- the others are guarded better from now on (not under somebody's feet: Lost.Step does it when nobody is near)
	for _, q in people do
		q.Harder = q.State == "Cage"
	end
end

-- v181: they were home when the run was saved
function Lost.Restore(all: { any })
	for _, e in all do
		local h = Helpers.List[e[1]]
		if h then
			h.Health, h.Down = e[2], e[2] <= 0
			Helpers.Show(h)
		end
	end
end
function Lost.Keep(): { any }
	local out = {}
	for i, h in Helpers.List do
		table.insert(out, { i, math.round(h.Health) })
	end
	return out
end
function Lost.Bring(i: number, quiet: boolean?)
	local p = people[i]
	if not p or p.State ~= "Cage" then
		return
	end
	p.Done, p.Lock.Enabled, p.Sign.Parent.Enabled = true, false, false
	for _, x in p.Things do
		x:Destroy()
	end
	table.clear(p.Things)
	for m in p.Mobs do
		DinoService.Despawn(m)
	end
	table.clear(p.Mobs)
	local door = p.Cage.Door :: Model
	door:PivotTo(door:GetPivot() * CFrame.Angles(0, math.rad(110), 0))
	home(p, quiet)
end

-- the guards are only there while somebody is near (they sleep on the server otherwise)
local function stepGuards(p: Person)
	if p.State ~= "Cage" then
		return
	end
	for m, species in p.Mobs do
		if not m.Parent or (m:GetAttribute("Health") or 0) <= 0 then
			if (m:GetAttribute("Health") or 0) <= 0 then
				p.Left[species] = math.max(0, (p.Left[species] or 0) - 1)
				if m == p.Job.Keeper and not p.Done then
					Run.Fire("LostKey", { Name = p.Def.Name, Pos = p.Last })
					free(p)
				end
			end
			p.Mobs[m] = nil
		end
	end
	local near = false
	for _, player in Run.Alive() do
		local root = Run.Root(player)
		near = near or (root ~= nil and ((root.Position - p.Center) * FLAT).Magnitude < 115)
	end
	if not near then
		if p.Harder then
			p.Harder = nil
			setTask(p)
		end
		return
	end
	local step = TASKS[p.Task].Step
	local who = step and not p.Done and nearest(p.Center, 115)
	if step and who then
		step(p, who)
	end
	local group, i = {}, 0
	-- (the strongest guard carries the key)
	local strong = nil
	for species, n in p.Left do
		if n > 0 and (not strong or Config.Fight.Kinds[species].Health > Config.Fight.Kinds[strong].Health) then
			strong = species
		end
	end
	for species, n in p.Left do
		local here = 0
		for _, s in p.Mobs do
			if s == species then
				here += 1
			end
		end
		for _ = 1, n do
			i += 1
			if here > 0 then
				here -= 1
				continue
			end
			local spot = p.Cage.Guards[(i - 1) % #p.Cage.Guards + 1]
			local m = Run.SpawnDino(species, spot, { Group = group, Index = i, Health = 0.95 + p.Hard * 0.15, Bite = 0.85 + p.Hard * 0.1 })
			if m then
				m:SetAttribute("Guard", true)
				p.Mobs[m] = species
				if p.Task == "Key" and not p.Done and species == strong and not (p.Job.Keeper and p.Job.Keeper.Parent) then
					p.Job.Keeper = m
					m:SetAttribute("Keeper", true)
					m:AddTag("RunKeeper") -- (the client hangs a key over it)
				end
			end
		end
	end
end

-- twice a second
function Lost.Step()
	for _, p in people do
		stepGuards(p)
		if p.State == "Carried" then
			local player = p.By :: Player
			local root = player.Parent and Run.Root(player)
			if not root or not p.Weld or not p.Weld.Parent or DownedService.IsDowned(player) or Run.P(player).Dead or player:GetAttribute("DinoSpecies") then
				drop(p)
			else
				p.Last = root.Position
				chase(p, player, root)
				if (root.Position * FLAT).Magnitude < Config.LostHome then
					home(p)
				end
			end
		end
	end
end

function Lost.Setup(run: any, map: any)
	Run = run
	Lost.Clear()
	Helpers.Setup(run)
	local RunPlaces = require(ServerStorage.Build.Run.RunPlaces)
	local folder = workspace:FindFirstChild("RunLost") or Instance.new("Folder")
	folder.Name = "RunLost"
	folder.Parent = workspace
	-- four of the six jobs, mixed up
	local jobs = { "Key", "Seals", "Wheel", "Hold", "Runes", "Thief" }
	rng:Shuffle(jobs)
	for _, info in map.Places do
		local c = info.Cage
		if not c then
			continue
		end
		local def = Config.Lost[c.Index]
		local model = RunPlaces.Scientist(folder, c.Seat, c.Index)
		local sign = Instance.new("BillboardGui")
		sign.Name = "Job"
		sign.Size, sign.StudsOffsetWorldSpace = UDim2.fromOffset(280, 34), Vector3.new(0, 10, 0)
		sign.MaxDistance, sign.LightInfluence, sign.AlwaysOnTop = 95, 0, true
		local text = Instance.new("TextLabel")
		text.BackgroundTransparency, text.Size = 1, UDim2.fromScale(1, 1)
		text.FontFace = require(Shared.Config.Game).Theme.Title
		text.TextSize, text.TextColor3, text.TextStrokeTransparency = 20, Color3.new(1, 1, 1), 0.2
		text.Parent = sign
		sign.Parent = c.At
		local p = {
			Index = c.Index, Def = def, State = "Cage", Model = model, Cage = c, Center = info.CFrame.Position, Origin = info.CFrame, Left = {}, Mobs = {},
			By = nil, Weld = nil, Last = info.CFrame.Position + Vector3.new(0, 3, 0),
			Prompt = prompt(model.PrimaryPart :: Instance, "CARRY", def.Name, 0.5), Lock = prompt(c.At, "OPEN", "Cage", 1),
			Task = jobs[(c.Index - 1) % #jobs + 1], Done = false, Hard = 0, Things = {}, Job = {}, Sign = text,
			NextHunt = 0, NextSay = 0, Hunters = {},
		} :: Person
		p.Prompt.Enabled = false
		Press.On(p.Prompt, function(player)
			carry(p, player)
		end)
		Press.On(p.Lock, function(player)
			openCage(p, player)
		end)
		setTask(p)
		people[c.Index] = p
	end
	board = map.Board
	for i, plate in board.Plates do
		local click = Instance.new("ClickDetector")
		click.MaxActivationDistance = 26
		click.Parent = plate
		click.MouseClick:Connect(function(player)
			onBoard(player, i)
		end)
	end
	prompt(board.At, "FIND", "Lost Scientists", 0).Triggered:Connect(function(player)
		-- the first one who is still out there
		for i = 1, #Config.Lost do
			if people[i] and people[i].State ~= "Safe" and people[i].State ~= "Carried" then
				onBoard(player, i)
				return
			end
		end
		tell(player, "LostSafe", {})
	end)
	RS:SetAttribute("Run_Found", 0)
end

function Lost.Clear()
	for _, p in people do
		if p.By and p.By.Parent then
			p.By:SetAttribute("Run_Carry", nil)
		end
		p.Model:Destroy()
		for _, x in p.Things do
			x:Destroy()
		end
	end
	table.clear(people)
	board = nil
	find(nil)
	RS:SetAttribute("Run_Found", 0)
end

-- for tests
Lost.People = people
Lost.Carry = carry
Lost.OpenCage = openCage
Lost.OnBoard = onBoard
Lost.Free = free

return Lost