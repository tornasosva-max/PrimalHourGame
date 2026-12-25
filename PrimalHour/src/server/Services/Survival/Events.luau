-- Survival/Events (v178): no night is empty any more. A night without a big attack gets one of these, drawn like cards
-- from a deck, so a run sees all of them before one comes back:
--   Hunt     the Stalker comes again and again
--   Thieves  quick little Husks grab bolts from your pile and run: kill them and they drop them
--   Stars    amber falls from the sky out in the dark: do you dare to go and get it?
--   Totems   dark stones grow round the camp and eat the fire until you smash them
--   Cold     the fire burns twice as fast
--   Pups     an awful lot of little ones
-- Numbers and texts: Config.Survival.Events. What you see: client/Controllers/RunNight.
-- ReplicatedStorage: Run_Event (the one that runs right now).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Survival)
local RunShape = require(Shared.Modules.RunShape)
local Services = ServerScriptService.Server.Services
local DamageService = require(Services.DamageService)
local DinoService = require(Services.DinoService)
local Fighters = require(Services.Survival.Fighters)
local Loose = require(Services.Survival.Loose)

local Events = {}

local RS = ReplicatedStorage
local FLAT = Vector3.new(1, 0, 1)
local rng = Random.new()
local Run: any
local deck: { string } = {}
local last = ""
local token = 0
local totems: { [Model]: boolean } = {}
local beacons: { [Model]: number } = {}

Events.Now = nil :: string?

-- which one comes tonight (day = day of the run)
function Events.Pick(day: number): string
	for _ = 1, 2 do
		for i, id in deck do
			if Config.Events[id].From <= day and id ~= last then
				table.remove(deck, i)
				last = id
				return id
			end
		end
		table.clear(deck)
		for id in Config.Events do
			table.insert(deck, id)
		end
		rng:Shuffle(deck)
	end
	return "Hunt"
end

-- open ground between two circles round the camp
local function spot(r0: number, r1: number): Vector3?
	for _ = 1, 50 do
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(r0, r1)
		local x, z = math.cos(a) * r, math.sin(a) * r
		if RunShape.Open(x, z) then
			return Vector3.new(x, RunShape.CellAt(x, z).H, z)
		end
	end
	return nil
end

-- Thieves -----------------------------------------------------------------------------------------------------------

local function thief(i: number)
	local at = spot(Run.CampLight() + 30, Run.CampLight() + 50)
	local m = at and Run.SpawnDino("HuskPup", at, { Kind = "Thief", Index = i, Health = 0.8 })
	local d = m and DinoService.Get(m)
	if not m or not d then
		return
	end
	CollectionService:AddTag(m, "RunThief") -- (the client hangs a sack over it)
	local pile = Config.Grinder.Pos * FLAT + Vector3.new(i % 3 - 1, 0, 3)
	local grabAt: number? = nil
	local out: Vector3? = nil
	d.Task = function(dd): boolean
		local pos = dd.Root.Position * FLAT
		if out then -- off with it
			Fighters.Go(dd, out, 17)
			if pos.Magnitude > Run.CampLight() + 90 then
				Run.Fire("ThiefGone", { Pos = dd.Root.Position, N = m:GetAttribute("Bag") or 0 })
				task.defer(DinoService.Despawn, m)
			end
			return true
		end
		if (pos - pile).Magnitude > 4 then
			Fighters.Go(dd, pile, 15)
			return true
		end
		DinoService.Stop(dd)
		DinoService.Face(dd, Config.Grinder.Pos)
		grabAt = grabAt or os.clock() + 1.6
		m:SetAttribute("Grabbing", true)
		if os.clock() > (grabAt :: number) then
			local n = math.min(Config.Events.Thieves.Steal + math.floor(Run.Gears * 0.12), Run.Gears)
			if n > 0 then
				Run.AddGears(-n)
			end
			m:SetAttribute("Grabbing", nil)
			m:SetAttribute("Bag", n)
			Run.Fire("Stolen", { Pos = dd.Root.Position, N = n })
			local a = rng:NextNumber(0, math.pi * 2)
			out = Vector3.new(math.cos(a), 0, math.sin(a)) * (Run.CampLight() + 130)
		end
		return true
	end
end

-- Falling stars ------------------------------------------------------------------------------------------------------

local function beacon(at: Vector3)
	local m = Instance.new("Model")
	m.Name = "Star"
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Transparency = true, false, false, false, 1
	p.Size, p.CFrame = Vector3.one, CFrame.new(at)
	p.Parent = m
	m.PrimaryPart = p
	CollectionService:AddTag(m, "RunBeacon") -- (the client: a crater and a pillar of light you can see from the camp)
	m.Parent = workspace:FindFirstChild("RunNodes") or workspace
	beacons[m] = os.clock()
end

local function star()
	local at = spot(Run.CampLight() + 34, math.min(Run.Open() - 16, Run.CampLight() + 120))
	if not at then
		return
	end
	local mine = token
	Run.Fire("Star", { Pos = at, Time = 2.4 })
	task.delay(2.4, function()
		if token == mine then
			beacon(at)
			Loose.Burst("Amber", Config.Events.Stars.Amber, at + Vector3.new(0, 2, 0), 0.6)
		end
	end)
end

-- Dark totems ----------------------------------------------------------------------------------------------------------

local function totem(i: number, n: number)
	local base = rng:NextNumber(0, math.pi * 2)
	for k = 0, 12 do
		local a = base + i / n * math.pi * 2 + k * 0.4
		local r = Run.CampLight() + rng:NextNumber(14, 26)
		local x, z = math.cos(a) * r, math.sin(a) * r
		if RunShape.Open(x, z) then
			local at = CFrame.lookAt(Vector3.new(x, RunShape.CellAt(x, z).H, z), Vector3.new(0, RunShape.CellAt(x, z).H, 0))
			totems[Events.Totem(at, Config.Events.Totems.Health * (1 + 0.05 * Run.Night), workspace:FindFirstChild("RunNodes"))] = true
			return
		end
	end
end

-- a dark stone you can smash (Survival/Lost puts them round a cage as well)
function Events.Totem(at: CFrame, health: number, parent: Instance?): Model
	local m = require(ServerStorage.Build.Run.RunProps).Totem(parent or workspace, at)
	local hp = math.floor(health)
	m:SetAttribute("Health", hp)
	m:SetAttribute("MaxHealth", hp)
	m:SetAttribute("DisplayName", "Dark Totem")
	CollectionService:AddTag(m, "Damageable")
	CollectionService:AddTag(m, "RunTotem")
	if Run.State == "Play" then
		Run.Fire("Rise", { Pos = at.Position })
	end
	return m
end

function Events.TotemsLeft(): number
	local n = 0
	for m in totems do
		if m.Parent then
			n += 1
		end
	end
	return n
end

-- One night --------------------------------------------------------------------------------------------------------------

function Events.Start(id: string)
	Events.Stop()
	local def = Config.Events[id]
	if not def then
		return
	end
	Events.Now = id
	RS:SetAttribute("Run_Event", id)
	local mine = token
	local n = #game:GetService("Players"):GetPlayers()
	local night = Config.Clock.Night
	local function later(t: number, f: () -> ())
		task.delay(t, function()
			if token == mine and Run.State == "Play" and Run.IsNight then
				f()
			end
		end)
	end
	if id == "Thieves" then
		local count = def.Count + def.PerPlayer * (n - 1)
		for i = 1, count do
			later(night * (0.08 + 0.6 * (i - 1) / count) + rng:NextNumber(0, 5), function()
				thief(i)
			end)
		end
	elseif id == "Stars" then
		for i = 1, def.Count + (if n > 2 then 1 else 0) do
			later(night * (0.08 + 0.2 * (i - 1)) + rng:NextNumber(0, 5), star)
		end
	elseif id == "Totems" then
		local count = def.Count + (if n > 2 then 1 else 0)
		for i = 1, count do
			later(5 + i * 0.7, function()
				totem(i, count)
			end)
		end
	end
end

-- the fire burns this much faster tonight
function Events.Burn(): number
	return if Events.Now == "Cold" then Config.Events.Cold.Burn else 1
end

-- twice a second
function Events.Step(dt: number)
	local eat = 0
	for m in totems do
		if m.Parent then
			eat += Config.Events.Totems.Drain * dt
		else
			totems[m] = nil
		end
	end
	if eat > 0 and not Run.Dark then
		Run.Fuel = math.max(0, Run.Fuel - eat)
	end
	for m, at in beacons do
		-- the light goes out when the amber is gone (or after a while)
		local old = os.clock() - at
		if old > 150 or (old > 3 and not Loose.Near("Amber", m:GetPivot().Position, 16)) then
			beacons[m] = nil
			m:Destroy()
		end
	end
end

function Events.Stop()
	token += 1
	Events.Now = nil
	RS:SetAttribute("Run_Event", nil)
	for m in totems do
		if m.Parent then
			CollectionService:RemoveTag(m, "Damageable")
			m:Destroy()
		end
	end
	table.clear(totems)
end

function Events.Setup(run: any)
	Run = run
	Events.Stop()
	table.clear(deck)
	last = ""
end

function Events.Clear()
	token += 1
	for m in beacons do
		m:Destroy()
	end
	table.clear(beacons)
end

function Events.Init()
	DamageService.Killed:Connect(function(target: Model, player: Player?)
		if target:HasTag("RunTotem") then
			local at = target:GetPivot().Position
			if not target:GetAttribute("Seal") then -- (Survival/Lost tells about its own)
				totems[target] = nil
				Run.Fire("TotemDown", { Pos = at, Left = Events.TotemsLeft() })
			end
			Loose.Burst("Scrap", 2, at + Vector3.new(0, 2, 0), 0.7)
			target:Destroy()
		end
	end)
end

return Events