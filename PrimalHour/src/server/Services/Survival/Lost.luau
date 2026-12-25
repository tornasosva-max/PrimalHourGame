-- Survival/Lost (v177): the four lost scientists. Each one sits in a cage somewhere on the map with dinos asleep around
-- it. The board at the camp shows who is missing; a click on a picture shows everybody the way.
--   * v178: every cage has its own lock. Key: one of the guards carries the key, beat that one. Seals: smash three dark
--     stones round the cage, each one wakes somebody up. Wheel: turn it three times while they run at you
--   * take the scientist on your back and carry them to the campfire. The pack smells it and comes after you
--   * fall on the way and they sit down where you fell: somebody has to pick them up again
--   * every scientist who is home lets each night count one day more (like a bed), so thirty days go by faster, and
--     does something for you as well (Perk: the fire heals, it burns slower, stronger tools, longer light)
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

local Lost = {}

local RS = ReplicatedStorage
local FLAT = Vector3.new(1, 0, 1)
-- State: Cage (locked in), Free (sits there, waiting), Carried, Safe
type Person = {
	Index: number, Def: any, State: string, Model: Model, Cage: any, Center: Vector3, Prompt: ProximityPrompt, Lock: ProximityPrompt,
	Left: { [string]: number }, Mobs: { [Model]: string }, By: Player?, Weld: Weld?, Last: Vector3,
	Keeper: Model?, Key: boolean, Seals: { Model }?, Turns: number, NextHunt: number, Hunters: { Model }, NextSay: number,
}
local TURNS = 3
local SAY = {
	Free = { "You found me!", "Take me home!", "Is it safe now?" },
	Run = { "They are behind us!", "Run, run, run!", "Don't look back!", "I can see the fire!", "You are so strong!", "Faster, please!" },
}
local rng = Random.new()
local people: { [number]: Person } = {}
local Run: any
local board: any = nil
local shownFor: number? = nil
-- where they sit at the camp
local HOME = { Vector3.new(9.4, 0, 9), Vector3.new(5.6, 0, 11.8), Vector3.new(1.2, 0, 13), Vector3.new(-5, 0, 12.4) }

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
		Run.Fire("LostFind", { Name = p.Def.Name })
	end
end

local function guardsLeft(p: Person): number
	local n = 0
	for _, k in p.Left do
		n += k
	end
	return n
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
		local m = Run.SpawnDino(id, pos, { Group = group, Index = i, Kind = "Curse", Health = 0.7 + p.Index * 0.1, Bite = 0.7 + p.Index * 0.08 })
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

local function sealsLeft(p: Person): number
	local n = 0
	for _, m in p.Seals or {} do
		if m.Parent and (m:GetAttribute("Health") or 0) > 0 then
			n += 1
		end
	end
	return n
end

local function setAnchored(m: Model, on: boolean)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = on
		end
	end
end

local function openCage(p: Person, player: Player)
	if p.State ~= "Cage" then
		return
	end
	local task_ = p.Def.Task
	if task_ == "Key" and not p.Key then
		tell(player, "LostGuards", { Task = "Key" })
		return
	elseif task_ == "Seals" and sealsLeft(p) > 0 then
		tell(player, "LostGuards", { Task = "Seals", N = sealsLeft(p) })
		return
	end
	local door = p.Cage.Door :: Model
	if task_ == "Wheel" and p.Turns < TURNS then
		p.Turns += 1
		Run.Fire("LostTurn", { Pos = p.Center, N = p.Turns, Of = TURNS })
		if p.Turns < TURNS then
			door:PivotTo(door:GetPivot() * CFrame.Angles(0, math.rad(9), 0)) -- (a crack is open)
			wake(p, player, if p.Turns == 1 then { "HuskPup", "HuskPup" } else { "HuskRunner", "HuskPup" }, p.Center, 24)
			return
		end
	end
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
	local offset = CFrame.new(-1.35, 1.65, -0.4) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(-1.75, 0, 0)
	p.Model:PivotTo(root.CFrame * offset)
	local main = p.Model.PrimaryPart :: BasePart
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
	p.NextHunt = os.clock() + rng:NextNumber(14, 18)
	if hunting(p) >= 4 then
		return
	end
	local back = if pos.Magnitude > 1 then pos.Unit else Vector3.xAxis
	local at = pos + CFrame.Angles(0, rng:NextNumber(-0.9, 0.9), 0):VectorToWorldSpace(back) * 46
	if at.Magnitude > Run.Open() - 6 then
		at = at.Unit * (Run.Open() - 6)
	end
	local list = if p.Index == 1
		then { "HuskPup", "HuskPup" }
		elseif rng:NextNumber() < 0.4 then { "HuskRunner", "HuskThrower" }
		else { "HuskRunner", "HuskPup" }
	wake(p, player, list, at, 4)
	tell(player, "LostHunt")
end

local function count(): number
	local n = 0
	for _, p in people do
		if p.State == "Safe" then
			n += 1
		end
	end
	return n
end

local function home(p: Person)
	local player = p.By
	if p.Weld then
		p.Weld:Destroy()
		p.Weld = nil
	end
	setAnchored(p.Model, true)
	p.State, p.By = "Safe", nil
	local at = HOME[p.Index]
	local y = WorldShape.Height(at.X, at.Z)
	p.Model:PivotTo(CFrame.lookAt(Vector3.new(at.X, y, at.Z), Vector3.new(0, y, 0)))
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
	for _, q in game:GetService("Players"):GetPlayers() do
		Run.Bank(q, 40)
	end
	Run.Fire("LostHome", { Name = p.Def.Name, Perk = p.Def.PerkText, N = n, Of = #Config.Lost, Pos = p.Model:GetPivot().Position })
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
				if m == p.Keeper and not p.Key then
					p.Key = true
					Run.Fire("LostKey", { Name = p.Def.Name, Pos = p.Last })
				elseif guardsLeft(p) == 0 and p.Def.Task ~= "Key" then
					Run.Fire("LostClear", { Name = p.Def.Name, Pos = p.Last })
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
		return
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
			local m = Run.SpawnDino(species, spot, { Group = group, Index = i, Health = 0.9 + p.Index * 0.1, Bite = 0.8 + p.Index * 0.08 })
			if m then
				m:SetAttribute("Guard", true)
				p.Mobs[m] = species
				if p.Def.Task == "Key" and not p.Key and species == strong and not (p.Keeper and p.Keeper.Parent) then
					p.Keeper = m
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

local function prompt(parent: Instance, action: string, object: string, hold: number): ProximityPrompt
	local q = Instance.new("ProximityPrompt")
	q.ActionText, q.ObjectText, q.HoldDuration = action, object, hold
	q.MaxActivationDistance = 11
	q.RequiresLineOfSight = false
	q.Parent = parent
	return q
end

function Lost.Setup(run: any, map: any)
	Run = run
	Lost.Clear()
	local RunPlaces = require(ServerStorage.Build.Run.RunPlaces)
	local folder = workspace:FindFirstChild("RunLost") or Instance.new("Folder")
	folder.Name = "RunLost"
	folder.Parent = workspace
	for _, info in map.Places do
		local c = info.Cage
		if not c then
			continue
		end
		local def = Config.Lost[c.Index]
		local model = RunPlaces.Scientist(folder, c.Seat, c.Index)
		local p = {
			Index = c.Index, Def = def, State = "Cage", Model = model, Cage = c, Center = info.CFrame.Position, Left = table.clone(def.Guards), Mobs = {},
			By = nil, Weld = nil, Last = info.CFrame.Position + Vector3.new(0, 3, 0),
			Prompt = prompt(model.PrimaryPart :: Instance, "CARRY", def.Name, 0.5), Lock = prompt(c.At, "OPEN", "Cage", 1),
		} :: Person
		p.Key, p.Turns, p.NextHunt, p.NextSay, p.Hunters = false, 0, 0, 0, {}
		p.Prompt.Enabled = false
		p.Prompt.Triggered:Connect(function(player)
			carry(p, player)
		end)
		if def.Task == "Wheel" then
			p.Lock.ActionText, p.Lock.ObjectText, p.Lock.HoldDuration = "TURN", "Wheel", 2
		elseif def.Task == "Seals" then
			p.Seals = {}
			for k = 1, 3 do
				local a = k / 3 * math.pi * 2 + math.pi / 2
				local at = info.CFrame * Vector3.new(math.cos(a) * 9.5, 0, math.sin(a) * 9.5)
				local seal = Events.Totem(CFrame.lookAt(at, info.CFrame.Position), 45, folder)
				seal:SetAttribute("Seal", true)
				seal:SetAttribute("DisplayName", "Dark Seal")
				table.insert(p.Seals :: any, seal)
				seal:GetAttributeChangedSignal("Health"):Connect(function()
					if (seal:GetAttribute("Health") or 0) > 0 or p.State ~= "Cage" then
						return
					end
					local left = sealsLeft(p)
					Run.Fire("LostSeal", { Pos = seal:GetPivot().Position, Left = left })
					local who = game:GetService("Players"):GetPlayerByUserId(seal:GetAttribute("LastAttacker") or 0) or Run.Alive()[1]
					if who and left > 0 then
						wake(p, who, { "HuskPup", "HuskPup" }, seal:GetPivot().Position, 7)
					end
				end)
			end
		end
		p.Lock.Triggered:Connect(function(player)
			openCage(p, player)
		end)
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
		for _, m in p.Seals or {} do
			m:Destroy()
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

return Lost