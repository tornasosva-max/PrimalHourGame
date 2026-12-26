-- SurvivalService (v171): one co-op survival run. A new random map, a camp with a campfire, and thirty days.
-- Rules in short:
--   * v174: you start with an axe, a pickaxe, a flashlight and a sack for five things, and no gun. Trees, amber
--     rocks and scrap piles break into real pieces (Survival/Gather, Survival/Loose): carry or drag them to
--     the campfire (fuel) or the grinder (scrap, the money of the workbench). Chests far away hold better gear.
--   * v175: the campfire burns down all the time. Feed it until it is FULL and it goes up a level by itself:
--     more light, and the wall of dark fog moves back. Nobody gets through the wall.
--   * v178: the wild ones are peaceful or grumpy dinos of their own kinds (v179). Meat only comes from them. Everybody
--     drops something of its own that the trader may want (Survival/Trader).
--   * nights: a small attack on the first, a BIG one on every third (told the day before), and on the others an
--     event (Survival/Events). The attackers are the Husks, the pack of the Stalker, in squads of runners, throwers
--     and brutes. The Stalker (Survival/Stalker) hunts whoever leaves the light. No fire = no safe place.
--   * beds at the workbench: every night counts one day more for each of them.
--   * down: a friend can pick you up. Dead: you're back at sunrise, or at once while the team has hearts
--     left. Everybody down = the run is over.
--   * v181: somebody who drops out can come back, and a whole run can go on on a new server (Survival/Keep).
--   * every sunrise pays coins into the real save (DataService.GetSave); everything else is only for the run.
-- Numbers: Config.Survival. The client side is SurvivalController + RunUI, over the "Run" remote and the
-- ReplicatedStorage / Player attributes that start with Run_.

local CollectionService = game:GetService("CollectionService")
local DataStoreService = game:GetService("DataStoreService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Survival)
local Consumables = require(Shared.Config.Consumables)
local RunClasses = require(Shared.Config.RunClasses)
local Weapons = require(Shared.Config.Weapons)
local Net = require(Shared.Modules.Net)
local RunShape = require(Shared.Modules.RunShape)
local WorldShape = require(Shared.Modules.WorldShape)

local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local DayNightService = require(Services.DayNightService)
local DinoService = require(Services.DinoService)
local DownedService = require(Services.DownedService)
local EffectsService = require(Services.EffectsService)
local HuntService = require(Services.HuntService)

local MapPinService = require(Services.MapPinService)
local RewardService = require(Services.RewardService)
local Builds = require(Services.Survival.Builds)
local Chests = require(Services.Survival.Chests)
local DamageService = require(Services.DamageService)
local Events = require(Services.Survival.Events)
local Fighters = require(Services.Survival.Fighters)
local Gather = require(Services.Survival.Gather)
local Keep = require(Services.Survival.Keep)
local Loose = require(Services.Survival.Loose)
local Helpers = require(Services.Survival.Helpers)
local Lost = require(Services.Survival.Lost)
local Places = require(Services.Survival.Places)
local Raids = require(Services.Survival.Raids)
local Stalker = require(Services.Survival.Stalker)
local Trader = require(Services.Survival.Trader)

local SurvivalService = {}

local RS = ReplicatedStorage
local rng = Random.new()
local V3, FLAT = Vector3.new, Vector3.new(1, 0, 1)

-- The run ---------------------------------------------------------------------------------------------------

local Run: any = {
	Token = 0, -- goes up with every new run (old loops stop)
	State = "Build", -- Build > Wait (first player watches the arrival) > Play > Over
	Night = 1, -- the day we are in (with beds a night can count more than one)
	Nights = 1, -- which real night comes next / is on now
	NightKind = "Small", -- Small | Big | the name of an event in Config.Events (see planNight)
	Perks = {}, -- what the scientists at home do for you (Config.Lost: Heal, Fire, Tools, Light)
	Beds = 0, Found = 0, BossDone = 0, Endless = false, -- (Found = lost scientists who are home, v177)
	IsNight = false,
	Dark = false, -- the campfire is out
	Level = 1, Fuel = 0, Gears = 0, Lives = 0,
	Bench = 1, -- the workbench's own level (v176)
	Has = {}, -- what stands in the camp: Has.Pot, Has.Clock ...
	Skip = false, -- the next night is jumped over
	BossPast = false, -- the first boss is over: beds can be built (v181)
	Stats = { Kills = 0, Raids = 0 },
}
SurvivalService.Run = Run

local map: any = nil -- RunBuilder's result
local ring: Model? = nil
local pouch: { [number]: any } = {} -- [UserId] = { Sack, gear tiers, Battery, Food, Coins, Dead }
local runMobs: { [Model]: string } = {} -- "Wild" | "Attack" | "Boss"
local drops: { [Model]: any } = {}
local nodes: { any } = {}
local ready: { [Player]: boolean } = {}
local again: { [Player]: boolean } = {}
local spawnIndex = 0

local function fire(kind: string, data: any?)
	Net.Get("Run"):FireAllClients(kind, data or {})
end

Run.Fire = fire

local function toast(player: Player, text: string, kind: string?)
	Net.Get("Notify"):FireClient(player, { Kind = kind or "Info", Text = text })
end

function Run.Root(player: Player): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function P(player: Player): any
	local p = pouch[player.UserId]
	if not p then
		p = {
			Sack = {}, SackTier = 1, Axe = 1, Pick = 1, Armor = 0,
			Light = 0, Battery = 100, Spare = 0, On = false, -- (v177: the first flashlight is in the light tower)
			Food = Config.Hunger.Max, Coins = 0, Dead = false, Serum = 0,
		}
		pouch[player.UserId] = p
	end
	return p
end
Run.P = P

-- v179: what the class of this player does in a run (Config.RunClasses)
local NO_CLASS = { Kit = {}, Stats = {} }
function Run.Class(player: Player): any
	return RunClasses.List[player:GetAttribute("ActiveClass") or ""] or NO_CLASS
end

function Run.Alive(): { Player }
	local out = {}
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		if c and h and h.Health > 0 and not c:GetAttribute("Dead") and not P(p).Dead then
			table.insert(out, p)
		end
	end
	return out
end

local function standing(): { Player }
	local out = {}
	for _, p in Run.Alive() do
		if not DownedService.IsDowned(p) then
			table.insert(out, p)
		end
	end
	return out
end

local function gen()
	return Config.Generator[Run.Level]
end

function Run.LightRadius(): number
	return if Run.Dark then 0 else gen().Light
end

function Run.Lit(pos: Vector3): boolean
	return (pos * FLAT).Magnitude < Run.LightRadius() + 2 or Builds.Lit(pos) or Raids.Within(pos)
end

-- how far you can build (also while the fire is out)
function Run.CampLight(): number
	return gen().Light
end

function Run.Open(): number
	return gen().Open
end

local function publish()
	RS:SetAttribute("Run_State", Run.State)
	RS:SetAttribute("Run_Night", Run.Night)
	RS:SetAttribute("Run_Fuel", math.round(Run.Fuel * 2) / 2)
	RS:SetAttribute("Run_FuelMax", gen().Fuel)
	RS:SetAttribute("Run_Level", Run.Level)
	RS:SetAttribute("Run_Light", Run.LightRadius())
	RS:SetAttribute("Run_Open", Run.Open())
	RS:SetAttribute("Run_Gears", Run.Gears)
	RS:SetAttribute("Run_Lives", Run.Lives)
	RS:SetAttribute("Run_Dark", Run.Dark)
	RS:SetAttribute("Run_Beds", Run.Beds + Run.Found) -- (extra days a night)
	RS:SetAttribute("Run_Bench", Run.Bench)
	RS:SetAttribute("Run_BossPast", Run.BossPast)
	local board = map and map.Camp.Bench:FindFirstChild("Board")
	local sign = board and board:FindFirstChild("Counter", true)
	if sign then
		sign.Text = `🔩 {Run.Gears}`
	end
end

local function publishPlayer(player: Player)
	local p = P(player)
	player:SetAttribute("Run_Sack", table.concat(p.Sack, ","))
	player:SetAttribute("Run_Bag", Config.Sacks[p.SackTier])
	player:SetAttribute("Run_Axe", p.Axe)
	player:SetAttribute("Run_Pick", p.Pick)
	player:SetAttribute("Run_Light", p.Light)
	player:SetAttribute("Run_LightOn", p.On)
	player:SetAttribute("Run_Battery", math.ceil(p.Battery))
	player:SetAttribute("Run_Spare", p.Spare)
	player:SetAttribute("Run_Serum", p.Serum)
	player:SetAttribute("Food", math.round(p.Food))
	player:SetAttribute("Run_Dead", p.Dead or nil)
end
Run.PublishPlayer = publishPlayer
Run.Plant = Gather.Plant
Run.AddBattery = Gather.AddBattery
Run.Shines = Gather.Shines
Run.Equip = Gather.Equip
Run.IntoCrate = Builds.IntoCrate

-- v180: the more players, the harder (Config.Team): 1 alone, a bit more for every other player on the server
function Run.Team(what: string): number
	return 1 + Config.Team[what] * (math.max(1, #Players:GetPlayers()) - 1)
end

-- Campfire -------------------------------------------------------------------------------------------------

local function groundFor(x: number, z: number): number?
	local c = RunShape.CellAt(x, z)
	if c.Kind == "water" or c.Kind == "wall" or RunShape.TrailDist(x, z) < 6 then
		return nil
	end
	return c.H
end

local function setLamps(on: boolean)
	for _, d in map.Camp.Fire:GetDescendants() do
		if d:IsA("PointLight") then
			d.Enabled = on
		elseif d:IsA("ParticleEmitter") and d.Name == "Sparks" then
			d.Enabled = on
		elseif d:IsA("BasePart") and d.Name == "Flame" then
			d.Transparency = if on then 0 else 1
		elseif d:IsA("BasePart") and d.Name == "Glow" then
			d.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end
	if ring then
		for _, d in ring:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "Bulb" then
				d.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
				d.Color = if on then Color3.fromRGB(255, 206, 110) else Color3.fromRGB(80, 76, 84)
			end
		end
	end
end

-- the flames are as high as the fire is full
local shownFuel = -1
local function showFuel(now: boolean?)
	local f = math.clamp(Run.Fuel / gen().Fuel, 0, 1)
	if not now and math.abs(f - shownFuel) < 0.03 then
		return
	end
	shownFuel = f
	local core = map.Camp.Fire:FindFirstChildWhichIsA("PointLight", true)
	if core then
		core.Brightness = (if Run.IsNight then 2 else 0.7) * (0.6 + 0.4 * f) -- (in the daytime it only bleached the grass)
	end
	for _, flame in map.Camp.Fire:GetChildren() do
		local full = flame:GetAttribute("Full")
		if full then
			local size = full * V3(0.55 + 0.45 * f, 0.3 + 0.7 * f, 0.55 + 0.45 * f)
			flame.Size = size
			flame.CFrame = CFrame.new(flame.Position.X, flame:GetAttribute("Foot") + size.Y / 2, flame.Position.Z) * flame.CFrame.Rotation
		end
	end
end

local function setLevel(level: number)
	local RunProps = require(ServerStorage.Build.Run.RunProps)
	Run.Level = level
	local camp = map.Camp
	camp.Fire:Destroy()
	camp.Fire = RunProps.Campfire(camp.Model, camp.CFrame, level)
	if ring then
		ring:Destroy()
	end
	ring = RunProps.EdgeStones(camp.Model, camp.CFrame, gen().Light, groundFor)
	setLamps(not Run.Dark)
	showFuel(true)
	Raids.Reveal(gen().Open)
	publish()
end

local function setDark(on: boolean)
	if Run.Dark == on then
		return
	end
	Run.Dark = on
	setLamps(not on)
	publish()
	fire(if on then "LightsOut" else "LightsOn")
end

function Run.FuelMax(): number
	return gen().Fuel
end

-- the biggest fire there is, and full
function Run.FireFull(): boolean
	return Run.Level >= #Config.Generator and Run.Fuel >= gen().Fuel - 1
end

-- v175: a full fire goes up a level by itself, and the wall of fog moves back
function Run.AddFuel(n: number)
	Run.Fuel += n
	if Run.Fuel > 0 and Run.Dark then
		setDark(false)
	end
	if Run.Fuel >= gen().Fuel and Run.Level < #Config.Generator then
		local over = Run.Fuel - gen().Fuel
		local before = gen().Open
		local nextFuel = Config.Generator[Run.Level + 1].Fuel
		Run.Fuel = math.min(nextFuel * Config.AfterLevel + over, nextFuel - 1)
		setLevel(Run.Level + 1)
		EffectsService.ShakeAt(Vector3.zero, 0.5, 160)
		fire("LevelUp", { Level = Run.Level, Open = gen().Open, Bigger = gen().Open > before })
		return
	end
	Run.Fuel = math.min(Run.Fuel, gen().Fuel)
	showFuel()
	publish()
end

function Run.AddGears(n: number)
	Run.Gears += n
	publish()
end

local function burn(dt: number)
	local n = math.max(1, #Players:GetPlayers())
	local rate = (if Run.IsNight then Config.Burn.Night else Config.Burn.Day)
	rate *= (1 + Config.Burn.PerPlayer * (n - 1)) * (1 + Config.Burn.PerNight * (Run.Night - 1)) * (1 + Config.Burn.PerLevel * (Run.Level - 1))
	rate *= Events.Burn() * (if Run.Perks.Fire then 0.8 else 1)
	Run.Fuel = math.max(0, Run.Fuel - rate * dt)
	if Run.Fuel <= 0 then
		setDark(true)
	end
	showFuel()
	publish()
end


-- Prizes -----------------------------------------------------------------------------------------------------

-- coins for the real save (shown in the summary at the end)
function Run.Bank(player: Player, coins: number)
	local save = DataService.GetSave(player)
	if save then
		save.Currencies.Credits += math.floor(coins)
		P(player).Coins += math.floor(coins)
	end
end

-- v180: a gun out of this list that this player doesn't have yet, if there is one (it falls to the ground as a thing)
function Run.NewGun(player: Player?, pool: { string }): string
	local data = player and DataService.GetData(player)
	local free = {}
	for _, id in pool do
		if Weapons.List[id] and not (data and data.Weapons[id]) then
			table.insert(free, id)
		end
	end
	if #free == 0 then
		free = pool
	end
	return free[rng:NextInteger(1, #free)]
end

-- v180: the serum of the Dino Lab: keep it as long as you want. Which dino you become is luck (Config.Serum)
function Run.AddSerum(player: Player, n: number)
	local p = P(player)
	p.Serum += n
	publishPlayer(player)
end

local function drinkSerum(player: Player)
	local p = P(player)
	if p.Serum <= 0 or p.Dead or Run.State ~= "Play" or DownedService.IsDowned(player) or player:GetAttribute("DinoSpecies") then
		return
	end
	local total = 0
	for _, d in Config.Serum.Dinos do
		total += d.W
	end
	local roll, pick = rng:NextNumber() * total, Config.Serum.Dinos[1]
	for _, d in Config.Serum.Dinos do
		roll -= d.W
		if roll <= 0 then
			pick = d
			break
		end
	end
	local seconds = Config.Serum.Seconds[pick.Luck]
	if require(Services.DinoModeService).RunTurn(player, pick.Id, seconds) then
		p.Serum -= 1
		publishPlayer(player)
		fire("DinoTurn", { Player = player, Species = pick.Id, Luck = pick.Luck, Seconds = seconds })
	else
		toast(player, "Not now!")
	end
end

-- DNA: walk over it (everything else is a real thing, Survival/Loose) ------------------------------------------------

local LOOK = {
	DNA = { Color3.fromRGB(214, 96, 255), Enum.Material.Neon, V3(1.3, 2.6, 1.3) },
}
local dropFolder: Folder

function Run.Drop(kind: string, pos: Vector3, amount: number, extra: any?)
	if Config.Items[kind] then
		Loose.Burst(kind, amount, pos)
		return
	end
	local look = LOOK[kind]
	for i = 1, amount do
		local count = 0
		for _ in drops do
			count += 1
		end
		if count > 70 then
			return
		end
		local a, r = rng:NextNumber(0, math.pi * 2), if amount == 1 and kind ~= "DNA" then 1.5 else rng:NextNumber(3, 8)
		local x, z = pos.X + math.cos(a) * r, pos.Z + math.sin(a) * r
		local m = Instance.new("Model")
		m.Name = "Drop_" .. kind
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Material, p.Color, p.Size = look[2], look[1], look[3]
		p.CFrame = CFrame.new(x, math.max(pos.Y, WorldShape.Height(x, z)) + 1.6, z)
		p.Parent = m
		if kind == "DNA" then
			local cap = p:Clone()
			cap.Color, cap.Material, cap.Size = Color3.fromRGB(240, 240, 250), Enum.Material.SmoothPlastic, V3(1.6, 0.5, 1.6)
			cap.CFrame = p.CFrame * CFrame.new(0, 1.4, 0)
			cap.Parent = m
		end
		m.PrimaryPart = p
		m:SetAttribute("From", pos)
		CollectionService:AddTag(m, "RunDrop") -- (the client spins it and makes it hop out)
		m.Parent = dropFolder
		drops[m] = { Kind = kind, Pos = p.Position, At = os.clock(), Extra = extra }
		if i % 10 == 0 then
			task.wait()
		end
	end
end


local function eat(player: Player, amount: number)
	local p = P(player)
	p.Food = math.min(Config.Hunger.Max, p.Food + amount)
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if h and h.Health > 0 and not DownedService.IsDowned(player) then
		h.Health = math.min(h.MaxHealth, h.Health + 12)
	end
	publishPlayer(player)
end

function Run.Eat(player: Player, amount: number): boolean
	if P(player).Food > Config.Hunger.Max - 5 then
		toast(player, "You are full!")
		return false
	end
	eat(player, amount)
	return true
end

local function pickUps()
	local t = os.clock()
	for m, d in drops do
		if t - d.At > 0.7 then
			for _, player in standing() do
				local root = Run.Root(player)
				if root and (root.Position - d.Pos).Magnitude < 7.5 then
					drops[m] = nil
					m:Destroy()
					Run.AddSerum(player, 1)
					break
				end
			end
		end
	end
end

-- Berries (the rest of what lies on the map: Survival/Gather) -------------------------------------------------------

local function setNode(node: any, full: boolean)
	node.Full = full
	node.Prompt.Enabled = full
	for _, d in node.Model:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Gem" then
			d.Transparency = if full then 0 else 1
		end
	end
end

local function grab(node: any, player: Player)
	if not node.Full or DownedService.IsDowned(player) or P(player).Dead then
		return
	end
	local pos = node.Model:GetPivot().Position + V3(0, 2, 0)
	if not Run.Eat(player, Config.Hunger.Berry) then
		return
	end
	setNode(node, false)
	Net.Get("Run"):FireClient(player, "Got", { Kind = "Berries", Pos = pos, N = 1 })
end

local function placeNodes()
	local RunProps = require(ServerStorage.Build.Run.RunProps)
	local folder = Instance.new("Folder")
	folder.Name = "RunNodes"
	folder.Parent = workspace
	local function add(kind: string, model: Model)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText, prompt.ObjectText = "EAT", "Berries"
		prompt.HoldDuration = 0.35
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Parent = model.PrimaryPart
		local node = { Kind = kind, Model = model, Prompt = prompt, Full = true }
		prompt.Triggered:Connect(function(player)
			grab(node, player)
		end)
		table.insert(nodes, node)
	end
	for _, p in map.Spots.Berries do
		add("Berries", RunProps.BerryBush(folder, p, rng))
	end
	Gather.Setup(map, folder)
end

local function regrow()
	for _, node in nodes do
		if not node.Full and rng:NextNumber() < Config.Nodes.Refill then
			setNode(node, true)
		end
	end
	Gather.Regrow()
end

-- Dinos --------------------------------------------------------------------------------------------------------

function Run.SpawnDino(species: string, pos: Vector3, o: { Group: any?, Index: number?, Health: number?, Bite: number?, Kind: string?, Floor: boolean? }): Model?
	-- (v177: nothing in a run is a giant)
	local def = require(Shared.Config.Dinos).List[species]
	local size = if def and def.Size > Config.Fight.MaxSize then Config.Fight.MaxSize else nil
	local m = DinoService.Spawn(species, pos, { Group = o.Group, GroupIndex = o.Index, Size = size, Floor = o.Floor })
	if not m then
		return nil
	end
	local k = Config.Fight.Kinds[species] -- (v176: made for an axe, not for guns)
	-- v180: tougher and biting harder the more players there are
	local hp = math.max(12, math.floor((k and k.Health or m:GetAttribute("MaxHealth") or 50) * (o.Health or 1) * Run.Team("Health")))
	o.Bite = (o.Bite or 1) * Run.Team("Bite")
	m:SetAttribute("MaxHealth", hp)
	m:SetAttribute("Health", hp)
	if k and k.Role then
		m:SetAttribute("Power", 1)
		m:SetAttribute("Role", k.Role)
		Fighters.Attach(m, o.Bite or 1)
	else
		m:SetAttribute("Power", 1 + ((o.Bite or 1) - 1) / 0.6) -- (DinoService.damagePlayer: bite x (1 + (Power - 1) x 0.6))
	end
	if o.Kind then
		runMobs[m] = o.Kind
	end
	return m
end

local function countMobs(kind: string): number
	local n = 0
	for m, k in runMobs do
		if not m.Parent or (m:GetAttribute("Health") or 0) <= 0 then
			runMobs[m] = nil
		elseif k == kind then
			n += 1
		end
	end
	return n
end

local function randomPoint(r0: number, r1: number, around: Vector3?): Vector3?
	for _ = 1, 40 do
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(r0, r1)
		local p = (around or Vector3.zero) + V3(math.cos(a) * r, 0, math.sin(a) * r)
		if (p * FLAT).Magnitude < RunShape.Radius - 14 and RunShape.Open(p.X, p.Z) then
			return p
		end
	end
	return nil
end

-- a few wild ones by day, out of sight of everybody. None before the light has been made bigger once (v174)
local function wild()
	if Run.IsNight then
		return
	end
	local W = Config.Wild
	local most = W.Count[Run.Level]
	if most == 0 or countMobs("Wild") >= math.floor(most + W.PerPlayer * (#Players:GetPlayers() - 1)) then
		return
	end
	-- (v177: the map is big: near somebody who is out there, else nobody would ever meet one)
	local out = {}
	for _, player in Run.Alive() do
		local root = Run.Root(player)
		if root and (root.Position * FLAT).Magnitude > 60 then
			table.insert(out, root.Position * FLAT)
		end
	end
	local p = if #out > 0 then randomPoint(80, 150, out[rng:NextInteger(1, #out)]) else randomPoint(80, math.min(Run.Open() - 8, 230))
	if not p or (p * FLAT).Magnitude < 78 or (p * FLAT).Magnitude > Run.Open() - 8 then
		return
	end
	for _, l in RunShape.Layout().Places do -- (never at a place: those have their own)
		if (l.Pos - Vector2.new(p.X, p.Z)).Magnitude < l.Pad + 14 then
			return
		end
	end
	for _, player in Run.Alive() do
		local root = Run.Root(player)
		if root and ((root.Position - p) * FLAT).Magnitude < 75 then
			return
		end
	end
	local list, total = {}, 0
	for _, w in W.Table do
		if Run.Level >= (w.From or 1) then
			table.insert(list, w)
			total += w.W
		end
	end
	local roll = rng:NextNumber() * total
	for _, w in list do
		roll -= w.W
		if roll <= 0 then
			local group = {}
			for i = 1, if (w.Group or 1) > 1 then rng:NextInteger(1, w.Group) else 1 do
				Run.SpawnDino(w.Id, p + V3(i * 4, 0, 0), { Group = group, Index = i, Kind = "Wild", Health = 1 + 0.03 * (Run.Night - 1), Bite = 0.85 + 0.02 * Run.Night })
			end
			return
		end
	end
end

-- some of the attackers don't care about you: they chew on the generator
local function chewer(m: Model, bored: boolean?)
	local d = DinoService.Get(m)
	if not d then
		return
	end
	local lastBite = 0
	local drain = Config.DinoDrain * 1.4 * (if m:GetAttribute("Species") == "HuskPup" then 0.5 else 1)
	d.Chewer = true
	d.Task = function(dd): boolean
		-- nothing left to chew on (or it only came here because nobody was standing): back to the hunt
		if (Run.Dark or bored) and #standing() > 0 then
			dd.Task = nil
			return false
		end
		if (m:GetAttribute("HurtAt") or 0) > workspace:GetServerTimeNow() - 1 then
			dd.Task = nil -- (hit it and it goes for you)
			local who = Players:GetPlayerByUserId(m:GetAttribute("LastAttacker") or 0)
			if who then
				DinoService.Hunt(m, who)
			end
			return false
		end
		local pos = dd.Root.Position * FLAT
		local reach = 5 + (m:GetAttribute("Size") or 6) * 0.5
		if pos.Magnitude > reach + 1.5 then
			local k = Config.Fight.Kinds[dd.Species]
			Fighters.Go(dd, pos.Unit * reach, k and k.Speed or 12)
		else
			DinoService.Stop(dd)
			DinoService.Face(dd, Vector3.zero)
			if os.clock() - lastBite > 1.4 then
				lastBite = os.clock()
				m:SetAttribute("AttackStyle", "Bite")
				m:SetAttribute("AttackAt", workspace:GetServerTimeNow())
				if not Run.Dark and not bored then
					Run.Fuel = math.max(0, Run.Fuel - drain)
					fire("Chew", { Pos = dd.Root.Position })
				end
			end
		end
		return true
	end
end

local attack = { Points = 0, NextAt = 0, Total = 0 }

-- the boss that is due: the latest one whose day has come
local function bossDue(): (any, number)
	for day = math.min(Run.Night, Config.Nights), Run.BossDone + 1, -1 do
		if Config.Bosses[day] then
			return Config.Bosses[day], day
		end
	end
	return nil, 0
end

local function bossNow(boss: any): Model?
	local p = randomPoint(gen().Light + 45, gen().Light + 70) or V3(0, 0, -120)
	local m = DinoService.SpawnNightBoss(boss.Id, false, { Pos = p, Health = math.floor(boss.Health * Run.Team("PerBoss")), Subtext = "Fight it together!", Size = Config.Fight.BossSize })
	if m then
		runMobs[m] = "Boss"
		m:SetAttribute("BossBaseHealth", nil) -- (its health is already made for everybody here)
		m:SetAttribute("Power", (m:GetAttribute("Power") or 1) * Config.Fight.BossHit)
		m:SetAttribute("BossDamage", (m:GetAttribute("BossDamage") or 1) * Config.Fight.BossHit)
		local alive = standing()
		if alive[1] then
			DinoService.Hunt(m, alive[rng:NextInteger(1, #alive)])
		end
	end
	return m
end

-- what the coming night brings, and the one after it (RunUI: the warning under the day)
local function planNight()
	local function kind(real: number, day: number): string
		if real == 1 then
			return "Small"
		elseif real % Config.Attack.Every == 0 or (day + 1 + Run.Beds + Run.Found > Config.Nights and not Run.Endless) then
			return "Big"
		end
		return "Event"
	end
	Run.NightKind = kind(Run.Nights, Run.Night)
	if Run.NightKind == "Event" then -- (drawn once for every night, it doesn't change when a bed is built)
		if Run.EventFor ~= Run.Nights then
			Run.EventFor, Run.Event = Run.Nights, Events.Pick(Run.Night)
		end
		Run.NightKind = Run.Event
	end
	RS:SetAttribute("Run_Tonight", Run.NightKind)
	RS:SetAttribute("Run_Tomorrow", kind(Run.Nights + 1, Run.Night + 1 + Run.Beds + Run.Found))
	-- v180: when the next boss comes: Run_BossIn nights from now (0 = tonight), on day Run_BossDay
	local real, day = Run.Nights, Run.Night
	local found, at, on = nil, nil, nil
	for i = 0, 40 do
		if kind(real, day) == "Big" then
			for d = math.min(day, Config.Nights), Run.BossDone + 1, -1 do
				if not found and Config.Bosses[d] and not (i == 0 and Run.IsNight) then
					found, at, on = Config.Bosses[d], i, day
				end
			end
		end
		if found then
			break
		end
		real, day = real + 1, day + 1 + Run.Beds + Run.Found
	end
	RS:SetAttribute("Run_BossId", found and found.Id)
	RS:SetAttribute("Run_BossIn", at)
	RS:SetAttribute("Run_BossDay", on)
end

-- a lost scientist came home (Survival/Lost)
function Run.SetFound(n: number)
	Run.Found = n
	planNight()
	publish()
end

function Run.SetBeds(n: number)
	Run.Beds = n
	planNight()
	publish()
end

local function startNight(blood: boolean)
	local A = Config.Attack
	local n = math.max(1, #Players:GetPlayers())
	local event = Config.Events[Run.NightKind]
	local big = Run.NightKind == "Big"
	attack.Points = (A.Points + A.PerNight * (Run.Night - 1)) * (1 + A.PerPlayer * (n - 1)) * (if blood then 1.5 else 1)
	attack.Points *= if big then A.Big elseif event then event.Points else 1 -- (v178: something always comes)
	attack.Only = event and event.Only
	if event then
		Events.Start(Run.NightKind)
	end
	local boss, day = nil, 0
	if big then
		boss, day = bossDue()
	end
	attack.Small = boss ~= nil -- (v178: the boss is the big one tonight, only little ones come along)
	if boss then
		attack.Points *= 0.45
	end
	attack.NextAt = os.clock() + 5
	local token = Run.Token
	Run.BossBefore = Run.BossDone
	if boss then
		Run.BossDone = day
		planNight() -- (the warning looks at the next one now)
		task.delay(9, function()
			if Run.Token == token and Run.IsNight then
				bossNow(boss)
			end
		end)
	end
end

-- the Stalker rests this much shorter tonight (Survival/Stalker)
function Run.RestK(): number
	local e = Events.Now and Config.Events[Events.Now]
	return e and e.Rest or 1
end

local function sendPack()
	local A = Config.Attack
	local n = math.max(1, #Players:GetPlayers())
	if countMobs("Attack") >= math.min(A.AliveMax, math.min(A.AliveTop, A.Alive + A.AlivePerNight * Run.Night) + A.AlivePerPlayer * (n - 1)) then
		return
	end
	-- v178: a squad = a few who chase, some who throw from far away, a slow big one
	local squads = {}
	for _, q in A.Squads do
		local heavy = q.Group.HuskBrute or q.Group.HuskHunter
		if Run.Night >= q.From and (attack.Small or Run.Night <= (q.To or 99)) and q.Cost <= attack.Points + 1.5 and not (attack.Small and heavy) then
			table.insert(squads, q)
		end
	end
	local squad = if attack.Only then { Cost = 1.8, Group = { [attack.Only] = 3 } } else squads[rng:NextInteger(1, math.max(1, #squads))]
	if not squad then
		attack.Points = 0
		return
	end
	local p = randomPoint(gen().Light + 38, gen().Light + 62)
	if not p then
		return
	end
	-- the next pack: spread over the whole night, a bit irregular
	local info = DayNightService.GetPhaseInfo()
	local left = math.max(0, 0.8 - (info.Progress or 0)) * Config.Clock.Night
	attack.NextAt = os.clock() + math.clamp(left * squad.Cost / math.max(attack.Points, 1), 4, 20) * rng:NextNumber(0.7, 1.1)
	attack.Points -= squad.Cost
	local members, lead = {}, nil
	for id, count in squad.Group do
		for _ = 1, count do
			table.insert(members, id)
		end
		if not lead or (Config.Fight.Kinds[id].Health or 0) > (Config.Fight.Kinds[lead].Health or 0) then
			lead = id
		end
	end
	local group = {}
	local alive = standing()
	for i, id in members do
		local m = Run.SpawnDino(id, p + V3(rng:NextNumber(-5, 5), 0, rng:NextNumber(-5, 5)), {
			Group = group, Index = i, Kind = "Attack",
			Health = A.Health + A.HealthPerNight * (Run.Night - 1), Bite = A.Bite + A.BitePerNight * (Run.Night - 1),
		})
		if m then
			local target = alive[rng:NextInteger(1, math.max(1, #alive))]
			if target then
				DinoService.Hunt(m, target)
			end
			-- (throwers keep their distance and aim at you, the fire is for the others)
			if not target or (Config.Fight.Kinds[id].Role ~= "Shoot" and rng:NextNumber() < A.AtFire) then
				chewer(m)
			end
		end
	end
	fire("Pack", { Pos = p, Species = lead })
end

-- how many are eating the light right now (the client shows them over the machine)
local function countChewers()
	local n = 0
	for m, kind in runMobs do
		local d = kind ~= "Wild" and DinoService.Get(m)
		if d and not d.Dead and d.Task and d.Chewer and (d.Root.Position * FLAT).Magnitude < 13 + (m:GetAttribute("Size") or 6) * 0.45 then
			n += 1
		end
	end
	RS:SetAttribute("Run_Chewers", n)
end

local function hunters()
	local alive = standing()
	for m, kind in runMobs do
		local d = kind ~= "Wild" and DinoService.Get(m)
		if d and not d.Dead and not d.Task and (not d.Target or not DinoService.ValidTarget(d.Target, d)) then
			local best, bd = nil, math.huge
			for _, p in alive do
				local r = Run.Root(p)
				local dist = r and (r.Position - d.Root.Position).Magnitude or math.huge
				if dist < bd then
					best, bd = p, dist
				end
			end
			if best then
				DinoService.Hunt(m, best)
			elseif kind == "Attack" and not Run.Dark then
				chewer(m, true)
			end
		end
	end
end

local function onKill(target: Model, killer: Player?, d: any)
	local kind = runMobs[target]
	runMobs[target] = nil
	Run.Stats.Kills += 1
	if killer then
		killer:SetAttribute("Run_Kills", (killer:GetAttribute("Run_Kills") or 0) + 1)
		HuntService.Killed:Fire(killer, d.Species, Run.IsNight, false)
	end
	local pos = target:GetPivot().Position
	if kind == "Boss" then
		Run.BossPast = true
		publish()
		local cfg = require(Shared.Config.NightBosses).List[target:GetAttribute("Boss")]
		Net.Get("Announce"):FireAllClients({ Icon = "Sun", Text = string.upper(target:GetAttribute("DisplayName") or "THE BOSS") .. " IS BEATEN!", Subtext = "Big prizes for everybody!", Color = Color3.fromRGB(255, 214, 60) })
		-- v180: everything falls out as a real thing: a gun and an upgrade for every player. Equip it, or give it away
		local loot, taken = Config.BossLoot, {}
		for _, p in Players:GetPlayers() do
			for _ = 1, loot.Guns do
				Run.Drop(`Gun:{Run.NewGun(p, if Run.Night < 15 then Config.Guns[3] else Config.BossGuns)}:1`, pos, 1)
			end
			for _ = 1, loot.Upgrades do
				Run.Drop(Gather.Upgrade(5, taken) or "Kit:MedSyringe:2", pos, 1)
			end
			Run.Bank(p, Config.Pay.Boss)
			local save = DataService.GetSave(p)
			if save and cfg then
				local base = (require(Shared.Config.Dinos).List[cfg.Species] or {}).Base or "TyrannusRex"
				save.DinoDNA[base] = (save.DinoDNA[base] or 0) + Config.Pay.BossDNA
			end
			Net.Get("Run"):FireClient(p, "Prize", { Title = "BOSS BEATEN!", Name = "Grab the loot!", Coins = Config.Pay.Boss, Color = Color3.fromRGB(255, 90, 70) })
		end
		Run.Drop("Scrap", pos, loot.Scrap)
		Run.Drop("Amber", pos, loot.Amber)
		Run.Drop("BruteHorn", pos, 1)
		return
	end
	local bag = target:GetAttribute("Bag") -- (a thief: what it took comes back, and one more for you)
	if bag then
		Run.AddGears(bag + 1)
		fire("GotBack", { Pos = pos, N = bag + 1 })
	end
	-- v178: everybody drops something of its own, meat only comes from the wild dinos
	local drop = Config.Drops[d.Species]
	if not drop then
		return
	end
	if drop.Meat and rng:NextNumber() < (drop.MeatChance or 1) then
		Run.Drop(drop.Meat, pos, 1 + (killer and Run.Class(killer).Meat or 0))
	end
	if drop.Id and rng:NextNumber() < (drop.Chance or 1) * (if target:GetAttribute("Raid") then Config.RaidDrops else 1) then
		Run.Drop(drop.Id, pos, 1)
	end
end

-- Workbench ----------------------------------------------------------------------------------------------------

local function costOf(player: Player, entry: any): number?
	if entry.Costs then
		return entry.Costs[Gather.Tier(player, entry.Id)]
	elseif entry.Id == "Gun" then
		local id = require(Services.WeaponService).GetEquipped(player)
		local data = DataService.GetData(player)
		local w = id and data and data.Weapons[id]
		if not w or (w.Tier or 1) >= 5 or Weapons.List[id].Tool then
			return nil
		end
		return entry.Cost * (w.Tier or 1)
	end
	return entry.Cost
end

local function craft(player: Player, id: any)
	local root = Run.Root(player)
	if Run.State ~= "Play" or type(id) ~= "string" or not root or DownedService.IsDowned(player) or P(player).Dead then
		return
	end
	if (root.Position - map.Camp.Bench:GetPivot().Position).Magnitude > 22 then
		return
	end
	if id == "BenchUp" then -- v176: the bench itself gets better and can make more
		local price = Config.BenchLevels[Run.Bench]
		if price and Run.Gears >= price then
			Run.Gears -= price
			Run.Bench += 1
			publish()
			fire("BenchUp", { Level = Run.Bench })
		end
		return
	end
	local entry
	for _, e in Config.Bench do
		if e.Id == id then
			entry = e
		end
	end
	local cost = entry and costOf(player, entry)
	if not cost or entry.Build or entry.Hammer or Run.Bench < (entry.Bench or 1) then
		return
	end
	if Run.Gears < cost then
		toast(player, "You need more scrap!", "Warning")
		return
	end
	Run.Gears -= cost
	if entry.Item then
		Gather.GiveKit(player, entry.Item, entry.Give) -- (what you can't carry falls down next to you)
	elseif entry.Costs then
		local ok, old = Gather.Equip(player, `{id}:{Gather.Tier(player, id) + 1}`)
		if ok and old then
			Run.Drop(old, root.Position + root.CFrame.LookVector * 3, 1) -- (the old one is for a friend)
		end
	elseif id == "Gun" then
		local gun = require(Services.WeaponService).GetEquipped(player)
		local data = DataService.GetData(player)
		if gun and data and data.Weapons[gun] then
			data.Weapons[gun].Tier = (data.Weapons[gun].Tier or 1) + 1
			DataService.Replicate(player, "Weapons")
		end
	end
	publish()
	Net.Get("Run"):FireClient(player, "Built", { Id = id })
end

-- Down, dead, over ----------------------------------------------------------------------------------------------

local startRun: () -> ()

local function putAtCamp(player: Player)
	local c = player.Character
	if not c or not map then
		return
	end
	spawnIndex += 1
	player:SetAttribute("MoveGraceUntil", workspace:GetServerTimeNow() + 4)
	c:PivotTo(map.Camp.Spawns[spawnIndex % #map.Camp.Spawns + 1])
end

local function respawn(player: Player)
	if player.Parent ~= Players then
		return
	end
	local p = P(player)
	p.Dead = false
	p.Food = math.max(p.Food, 60)
	publishPlayer(player)
	player:LoadCharacter()
	task.wait()
	putAtCamp(player)
	if player.Character and Run.State == "Over" then
		player.Character:SetAttribute("SafeUntil", math.huge)
	elseif player.Character then
		local field = Instance.new("ForceField") -- (a moment to find your feet)
		field.Parent = player.Character
		player.Character:SetAttribute("SafeUntil", workspace:GetServerTimeNow() + 5)
		Debris:AddItem(field, 5)
	end
	fire("Back", { Player = player })
end

-- v179: the start kit of the class, once a run
local function giveKit(player: Player)
	local p = P(player)
	if p.Kit or Run.State ~= "Play" then
		return
	end
	p.Kit = true
	DataService.WaitForData(player)
	for id, n in Run.Class(player).Kit do
		if id == "Gears" then
			Run.AddGears(n)
		else
			Gather.GiveKit(player, id, n)
		end
	end
	player:SetAttribute("UltCharge", RunClasses.Charge.Start)
end

-- class experience for the real save: your class ranks up from runs too (the points wait for you in the lobby)
local function payXP(player: Player, survived: number)
	local save = DataService.GetSave(player)
	local entry = save and save.Classes.Owned[save.Classes.Active]
	if not entry then
		return
	end
	local X = RunClasses.XP
	local kills = player:GetAttribute("Run_Kills") or 0
	local p = P(player)
	local new = math.min(X.KillMax, kills - (p.PaidKills or 0))
	p.PaidKills = kills
	local rules = require(Shared.Config.Classes).Progression
	entry.XP += X.Dawn + X.PerNight * survived + X.Kill * math.max(0, new)
	local up = 0
	while entry.Level < rules.MaxLevel and entry.XP >= rules.XPForLevel(entry.Level) do
		entry.XP -= rules.XPForLevel(entry.Level)
		entry.Level += 1
		entry.Points += rules.SkillPointsPerLevel
		up += 1
	end
	if up > 0 then
		player:SetAttribute("ClassLevel", entry.Level)
		local root = Run.Root(player)
		Net.Get("ItemFx"):FireAllClients("RangerLevelUp", if root then root.Position else Vector3.zero, {
			Player = player, Level = entry.Level, Class = require(Shared.Config.Classes).List[save.Classes.Active].Name,
		})
	end
end

local function summary(player: Player, won: boolean)
	local p = P(player)
	return { Won = won, Nights = math.min(Run.Night - 1, if Run.Endless then 9999 else Config.Nights), Kills = player:GetAttribute("Run_Kills") or 0, Raids = Run.Stats.Raids, Coins = p.Coins, Best = (DataService.GetSave(player) or { Survival = {} }).Survival.BestNight or 0 }
end

local function saveBest(player: Player, nights: number)
	local save = DataService.GetSave(player)
	if not save then
		return
	end
	if nights > save.Survival.BestNight then
		save.Survival.BestNight = nights
		task.spawn(function()
			pcall(function()
				DataStoreService:GetOrderedDataStore("PH_LB_BestNight"):SetAsync(tostring(player.UserId), nights)
			end)
		end)
	end
end

local function finish(won: boolean)
	if Run.State ~= "Play" then
		return
	end
	Run.State = "Over"
	publish()
	task.spawn(Keep.Forget)
	table.clear(again)
	for m, kind in runMobs do
		if kind ~= "Wild" then
			DinoService.SendHome(m)
		end
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			p.Character:SetAttribute("SafeUntil", math.huge) -- (nothing bites behind the end screen)
		end
		local save = DataService.GetSave(p)
		if save then
			save.Survival.Runs += 1
			save.Survival.Raids += Run.Stats.Raids
			if won then
				save.Survival.Wins += 1
			end
		end
		Net.Get("Run"):FireClient(p, "Over", summary(p, won))
	end
end

local function checkOver()
	if Run.State == "Play" and #Players:GetPlayers() > 0 and #standing() == 0 and Run.Lives <= 0 then
		-- (somebody may just be between two bodies)
		for _, p in Players:GetPlayers() do
			if not P(p).Dead and not (p.Character and DownedService.IsDowned(p)) then
				return
			end
		end
		finish(false)
	end
end

local function onDied(player: Player)
	local p = P(player)
	if p.Dead or Run.State ~= "Play" then
		if Run.State ~= "Play" then
			task.delay(2, respawn, player)
		end
		return
	end
	p.Dead = true
	p.On = false
	-- what you carried stays where you fell
	local root = Run.Root(player)
	Loose.Spill(player, if root then root.Position else Vector3.zero)
	local life = Run.Lives > 0
	if life then
		Run.Lives -= 1
		publish()
	end
	Net.Get("Run"):FireClient(player, "Died", { Life = life, Wait = Config.RespawnSeconds, Lives = Run.Lives })
	fire("Fell", { Player = player })
	if life then
		local token = Run.Token
		task.delay(Config.RespawnSeconds, function()
			if Run.Token == token then
				respawn(player)
			end
		end)
	end
	checkOver()
end

local function onDowned(player: Player)
	-- nobody left who could help: don't make them wait
	local token = Run.Token
	task.delay(1.6, function()
		if Run.Token == token and #standing() == 0 then
			for _, p in Players:GetPlayers() do
				if DownedService.IsDowned(p) then
					DownedService.Kill(p)
				end
			end
		end
	end)
end

-- Days -------------------------------------------------------------------------------------------------------

local function onDawn()
	local gain = 1 + Run.Beds + Run.Found -- (v175: every bed lets the night count one day more; v177: every scientist too)
	local survived = Run.Night + gain - 1
	-- the sun sends them home
	for m, kind in runMobs do
		if kind ~= "Wild" then
			DinoService.SendHome(m)
		end
	end
	attack.Points = 0
	Events.Stop()
	Run.BossPast = Run.BossPast or Run.BossDone > 0
	Run.Night += gain
	Run.Nights += 1
	planNight()
	regrow()
	Builds.Dawn()
	Raids.Reveal(Run.Open())
	Trader.Day(Run.Night)
	for _, p in Players:GetPlayers() do
		local coins = Config.Pay.Coins + Config.Pay.PerNight * survived
		Run.Bank(p, coins)
		payXP(p, survived)
		saveBest(p, survived)
		Net.Get("Run"):FireClient(p, "Dawn", { Day = Run.Night, Gain = gain, Coins = coins, Of = Config.Nights })
		if P(p).Dead then
			task.spawn(respawn, p)
		end
	end
	publish()
	if survived >= Config.Nights and not Run.Endless then
		finish(true)
	end
end

local function onPhase(phase: string, old: string?, blood: boolean)
	if Run.State ~= "Play" then
		return
	end
	local was = Run.IsNight
	Run.IsNight = phase == "Night"
	if map then
		showFuel(true)
	end
	if phase == "Night" and Run.Skip then
		Run.Skip = false
		fire("Skipped")
		task.delay(1.5, function() -- (the time gate: straight to the morning)
			if Run.State == "Play" and Run.IsNight then
				DayNightService.SetPhase("Dawn", 0)
			end
		end)
	elseif phase == "Night" then
		startNight(blood)
	elseif was then
		onDawn()
	elseif phase == "Dusk" then
		Trader.Leave()
		if Run.NightKind == "Big" and Run.Nights % (Config.Attack.Every * Config.BloodMoonEvery) == 0 and not bossDue() then
			DayNightService.TriggerBloodMoon(false)
		end
		fire("Dusk", { Kind = Run.NightKind })
	end
end

-- A run from start to end --------------------------------------------------------------------------------------

local function clearRun()
	Raids.Clear()
	Places.Clear()
	Lost.Clear()
	Events.Clear()
	Chests.Clear()
	Builds.Setup(Run)
	Fighters.Setup(Run, Builds)
	Stalker.Clear()
	Trader.Clear()
	Loose.Clear()
	Gather.Clear()
	for m in DinoService.All() do
		DinoService.Despawn(m)
	end
	table.clear(runMobs)
	for m in drops do
		m:Destroy()
	end
	table.clear(drops)
	table.clear(nodes)
	for _, name in { "RunNodes" } do
		local f = workspace:FindFirstChild(name)
		if f then
			f:Destroy()
		end
	end
	ring = nil
end

-- the invisible floor under the spawn point: solid only while there is no map
local function holdFloor(on: boolean)
	local floor = workspace:FindFirstChild("RunSpawn")
	if floor then
		floor.CanCollide = on
	end
end

local lastPlaces: { any }? = nil -- where everything stood on the last map

local function build()
	holdFloor(true)
	Run.State = "Build"
	RS:SetAttribute("Run_State", "Build")
	clearRun()
	for _, m in game:GetService("CollectionService"):GetTagged("RunBuilt") do
		m:Destroy()
	end
	-- a new random map every run (a fixed one only for tests in Studio, never in the real game)
	local old = if Run.Token == 0 then Keep.Load() else nil -- (v181: this server goes on with a saved run)
	local seed = (old and old.Seed) or (RunService:IsStudio() and RS:GetAttribute("RunSeedForce")) or RunShape.NewSeed(lastPlaces, function()
		return rng:NextInteger(1, 2 ^ 30)
	end)
	map = require(ServerStorage.Build.Run.RunBuilder).BuildAsync(seed)
	Run.Seed = seed
	lastPlaces = RunShape.Layout().Places
	print(`[Survival] map {seed}: {map.Report.Blocks} blocks, {map.Report.Plants} plants, {map.Report.Seconds} s`)
	local RunProps = require(ServerStorage.Build.Run.RunProps)
	Run.Perks = {}
	Run.EventFor = 0
	Run.Nights = 1
	Chests.Setup(Run)
	Events.Setup(Run)
	Raids.Setup(Run, map.Landmarks, RunProps.Chest)
	Stalker.Setup(Run)
	Loose.Setup(Run)
	Trader.Setup(Run, map)
	placeNodes()
	Places.Setup(Run, map.Places, workspace.RunNodes)
	Run.Found = 0
	Lost.Setup(Run, map)
	Run.Night, Run.Level, Run.Fuel, Run.Gears = 1, 1, Config.StartFuel, 0
	Run.Nights, Run.Beds, Run.BossDone, Run.Endless, Run.BossPast, Run.BossBefore = 1, 0, 0, false, false, 0
	Run.Bench = 1
	planNight()
	RS:SetAttribute("Run_Chewers", 0)
	Run.Dark, Run.IsNight = false, false
	Run.Stats = { Kills = 0, Raids = 0 }
	attack.Points = 0
	setLevel(1)
	local bench = map.Camp.Bench:FindFirstChild("Prompt")
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Bench"
	prompt.ActionText, prompt.ObjectText = "BUILD", "Workbench"
	prompt.MaxActivationDistance = 11
	prompt.RequiresLineOfSight = false
	prompt.Parent = bench
	prompt.Triggered:Connect(function(player)
		Net.Get("Run"):FireClient(player, "Bench")
	end)
	Run.Old = old
	if old then
		local ok, err = pcall(Keep.Apply, old)
		if not ok then
			warn("[Survival] could not put everything back:", err)
		end
		planNight()
		showFuel(true)
		print(`[Survival] the run goes on: day {Run.Night}, {#Builds.List} things in the camp`)
	end
	RS:SetAttribute("Run_Old", old ~= nil or nil)
	holdFloor(false)
	Run.State = "Wait"
	publish()
end

startRun = function()
	if Run.State ~= "Wait" then
		return
	end
	Run.Token += 1
	Run.State = "Play"
	Run.Lives = Config.Lives[math.clamp(#Players:GetPlayers(), 1, #Config.Lives)]
	local old = Run.Old
	Run.Old = nil
	if old then
		Run.Lives = old.Lives
		DayNightService.SetPhase(old.Phase or "Day", old.Progress or 0)
	else
		DayNightService.SetPhase("Day", 0)
	end
	Run.IsNight = false
	publish()
	fire("Go", { Night = Run.Night, Of = Config.Nights, Again = old ~= nil })
	task.delay(3, Keep.Save)
	for _, p in Players:GetPlayers() do
		task.spawn(giveKit, p)
	end
end

local restarting = false
local function restart()
	if restarting or Run.State ~= "Over" then
		return
	end
	restarting = true
	fire("Loading")
	task.wait(1.2)
	for _, p in Players:GetPlayers() do
		local root = Run.Root(p)
		if root then
			root.Anchored = true -- (nobody falls while the old map is taken away)
		end
	end
	Run.Token += 1
	table.clear(pouch)
	DataService.ResetRun()
	build()
	for _, p in Players:GetPlayers() do
		p:SetAttribute("Run_Kills", nil)
		for _, a in { "ArmorHP", "ArmorDR", "ArmorId" } do
			p:SetAttribute(a, nil)
		end
		task.spawn(respawn, p)
	end
	task.wait(1)
	startRun()
	restarting = false
end

local function slowStep(dt: number)
	-- hunger
	for _, player in standing() do
		local p = P(player)
		local before = math.round(p.Food)
		p.Food = math.max(0, p.Food - Config.Hunger.Max / Config.Hunger.Seconds * dt)
		if p.Food <= 0 then
			local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if h then
				h:TakeDamage(Config.Hunger.Starve * dt)
			end
		end
		if math.round(p.Food) ~= before then
			player:SetAttribute("Food", math.round(p.Food))
		end
	end
	for _, player in Players:GetPlayers() do
		Gather.Drain(player, dt)
	end
	Gather.Step()
	burn(dt)
	wild()
end

function SurvivalService.Init()
	dropFolder = Instance.new("Folder")
	dropFolder.Name = "RunDrops"
	dropFolder.Parent = workspace
	Gather.Init(Run)
	Fighters.Init()
	Run.Phase = DayNightService.GetPhaseInfo
	Events.Init()
	Keep.Init({
		Run = Run, Pouch = pouch, RunData = DataService.RunData, Phase = DayNightService.GetPhaseInfo, SetLevel = setLevel, Height = WorldShape.Height,
		Lost = Lost, Builds = Builds, Chests = Chests, Raids = Raids, Gather = Gather, Loose = Loose,
	})
	build()

	HuntService.RunKill = onKill
	DownedService.Died:Connect(onDied)
	DownedService.Downed:Connect(onDowned)
	DayNightService.PhaseChanged:Connect(onPhase)

	local function onPlayer(player: Player)
		-- v181: back in a run they were in already (the same server, or a new one that goes on with it)
		local was = pouch[player.UserId] and pouch[player.UserId].Seen
		local saved = not was and Keep.Player(player.UserId)
		local mine = P(player)
		for k, v in saved and saved.P or {} do
			mine[k] = v
		end
		if player.Parent ~= Players then
			return
		end
		if was or saved then
			player:SetAttribute("Run_Return", true) -- (no arrival film again)
			player:SetAttribute("Run_Kills", mine.Kills)
			task.delay(4, function()
				fire("Returned", { Player = player })
			end)
		end
		mine.Seen = true
		publishPlayer(player)
		task.spawn(giveKit, player) -- (somebody who joins later)
		player.CharacterAdded:Connect(function(character)
			task.wait()
			local root = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
			-- (a dino turn ends where it was; everybody else starts at the camp)
			if root and (root.Position * FLAT).Magnitude < 16 and Run.State ~= "Build" then
				putAtCamp(player)
			end
			task.wait(0.5) -- (after ClassService has set the health)
			if character.Parent then
				Gather.WearArmor(player)
			end
		end)
		if player.Character then
			putAtCamp(player)
		end
		if Run.State == "Play" and P(player).Dead then
			-- came back after leaving while dead: still dead until sunrise
			task.delay(3, function()
				if P(player).Dead and player.Character then
					player.Character:BreakJoints()
				end
			end)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayer, p)
	end
	Players.PlayerRemoving:Connect(function(player)
		ready[player], again[player] = nil, nil
		task.spawn(Keep.Left, player)
		task.delay(0.5, checkOver)
	end)

	Net.OnServerEvent("Run", 12, 20, function(player, what, id, x, z, yaw)
		if what == "Craft" then
			craft(player, id)
		elseif what == "Place" then
			Builds.Place(player, id, x, z, yaw)
		elseif what == "Unbuild" then
			Builds.Unbuild(player, id)
		elseif what == "Grab" then
			Loose.Grab(player, id)
		elseif what == "LetGo" then
			Loose.LetGo(player)
		elseif what == "Take" then
			Loose.Take(player, id)
		elseif what == "Equip" then
			Loose.Equip(player, id)
		elseif what == "Serum" then
			drinkSerum(player)
		elseif what == "Move" then -- (crate: Move, crate, into the crate?, kind or nothing = all)
			Builds.Move(player, id, x, z)
		elseif what == "Drop" then
			Loose.Drop(player, id)
		elseif what == "Cook" then
			Loose.Cook(player)
		elseif what == "Eat" then
			Loose.Eat(player, id)
		elseif what == "Trade" then
			Trader.Trade(player, id)
		elseif what == "Light" then
			Gather.SetLight(player, id)
		elseif what == "Ready" then
			-- the first one through the arrival starts the clock
			ready[player] = true
			if Run.State == "Wait" then
				startRun()
			end
		elseif what == "Again" and Run.State == "Over" then
			again[player] = true
			local n = 0
			for _ in again do
				n += 1
			end
			fire("Votes", { N = n, Of = #Players:GetPlayers() })
			if n >= #Players:GetPlayers() then
				restart()
			else
				task.delay(12, restart)
			end
		elseif what == "KeepGoing" and Run.State == "Over" and Run.Night > Config.Nights then
				Run.State = "Play"
				Run.Endless = true
				planNight()
			for _, p in Players:GetPlayers() do
				if p.Character then
					p.Character:SetAttribute("SafeUntil", nil)
				end
			end
			publish()
			fire("Go", { Night = Run.Night, Endless = true })
		elseif what == "Lobby" then
			local Travel = require(Services.TravelService)
			if Travel.CanGo("Lobby") then
				Travel.Go({ player }, "Lobby")
			else
				toast(player, "The lobby works in the real game!")
			end
		end
	end)

	-- the clock of the run
	local acc, slow, fast = 0, 0, 0
	RunService.Heartbeat:Connect(function(dt)
		if Run.State ~= "Play" then
			return
		end
		fast += dt
		acc += dt
		slow += dt
		if fast >= 0.2 then
			fast = 0
			pickUps()
			Loose.Step(0.2)
			Builds.Step()
			Helpers.Step(0.2)
			for _, player in standing() do
				local root = Run.Root(player)
				if root and root.Position.Y < -30 then
					putAtCamp(player) -- (fell out of the world)
				elseif root and (root.Position * FLAT).Magnitude > Run.Open() + 7 then
					-- v175: nobody gets past the wall of fog (the client has a solid one; this is for the rest)
					local flat = (root.Position * FLAT).Unit * (Run.Open() - 6)
					player:SetAttribute("MoveGraceUntil", workspace:GetServerTimeNow() + 2)
					player.Character:PivotTo(CFrame.new(flat.X, WorldShape.Height(flat.X, flat.Z) + 4, flat.Z) * root.CFrame.Rotation)
				end
			end
		end
		if acc >= 0.5 then
			local step = acc
			acc = 0
			Raids.Step()
			Chests.Step()
			Lost.Step()
			Events.Step(step)
			Stalker.Step(step)
			countChewers()
			if Run.IsNight then
				hunters()
				local info = DayNightService.GetPhaseInfo()
				if attack.Points > 0 and os.clock() > attack.NextAt and (info.Progress or 0) < 0.82 then
					attack.NextAt = os.clock() + 3 -- (camp full: look again soon)
					sendPack()
				end
			end
		end
		if slow >= 1 then
			local step = slow
			slow = 0
			slowStep(step)
		end
	end)
end

-- Tests (Studio): SurvivalService.Test.Give(player, 10, 10) ...
SurvivalService.Test = {
	Give = function(_player: Player, fuel: number, gears: number)
		Run.AddFuel(fuel)
		Run.AddGears(gears)
	end,
	Sack = function(player: Player, list: { string })
		P(player).Sack = list
		publishPlayer(player)
	end,
	Gear = function(player: Player, what: string, tier: number)
		return Gather.Give(player, what, tier)
	end,
	Loose = function(kind: string, pos: Vector3, n: number)
		Loose.Burst(kind, n, pos)
	end,
	Count = function()
		local kinds = {}
		for _, t in Loose.All() do
			kinds[t.Kind] = (kinds[t.Kind] or 0) + 1
		end
		local b = {}
		for _, x in Gather.Breaks do
			b[x.Kind] = (b[x.Kind] or 0) + 1
		end
		local c = {}
		for _, x in Chests.All do
			c[x.Tier] = (c[x.Tier] or 0) + 1
		end
		return { Loose = kinds, Breaks = b, Chests = c }
	end,
	Nearest = function(kind: string, from: Vector3)
		local best, bd = nil, math.huge
		for _, x in Gather.Breaks do
			local d = (x.Pos - from).Magnitude
			if x.Kind == kind and x.Full and d < bd then
				best, bd = x.Pos, d
			end
		end
		return best
	end,
	OpenChest = function(player: Player, tier: string)
		for _, c in Chests.All do
			if c.Tier == tier and not c.Open then
				Chests.OpenNow(c, player)
				return c.Model:GetPivot().Position
			end
		end
		return nil
	end,
	TouchChest = function(player: Player, tier: string)
		for _, c in Chests.All do
			if c.Tier == tier and not c.Open then
				Chests.Touch(c, player)
				return c.Model:GetPivot().Position
			end
		end
		return nil
	end,
	Event = function(id: string) -- (now, whatever the time is)
		Run.IsNight = true
		Events.Start(id)
	end,
	Glimpse = function(player: Player)
		Stalker.Glimpse(player)
	end,
	Prowl = function(player: Player)
		Stalker.SpawnFor(player, true)
	end,
	Plant = Gather.Plant,
	RaidWinWave = function(id: string)
		local r = Raids.Get(id)
		for _, m in r and r.Mobs or {} do
			DinoService.Despawn(m)
		end
	end,
	RaidInfo = function(id: string?)
		local out = {}
		for _, r in Raids.All() do
			if not id or r.Info.Id == id then
				table.insert(out, { Id = r.Info.Id, Ring = r.Info.Ring, State = r.State, Phase = r.Phase, Mobs = #r.Mobs, Level = r.Level, CFrame = r.Info.CFrame, Chest = r.Info.Chest, Back = r.BackAt - os.clock() })
			end
		end
		return out
	end,
	RaidRaw = Raids.Get, -- (the raid itself, only for tests on the server)
	RaidSkip = function(id: string) -- the 20 minutes are over
		local r = Raids.Get(id)
		if r then
			r.BackAt = 0
		end
	end,
	Places = function()
		local out = {}
		for _, info in map.Places do
			table.insert(out, { Id = info.Id, CFrame = info.CFrame, Shelf = info.Shelf and info.Shelf.At.Position, Items = info.Shelf and #info.Shelf.Items, Chests = #info.Chests })
		end
		return out
	end,
	Lost = function()
		local out = {}
		for i, p in Lost.People do
			local n = 0
			for _, k in p.Left do
				n += k
			end
			out[i] = { State = p.State, Name = p.Def.Name, Center = p.Center, Last = p.Last, Left = n, Lock = p.Cage.At.Position, Task = p.Task, Hard = p.Hard, Done = p.Done, Line = p.Sign.Text, Prompt = p.Lock, Take = p.Prompt, Order = p.Job.Order, Lamps = p.Job.Lamps }
		end
		return out
	end,
	Boss = function(day: number)
		return bossNow(Config.Bosses[day])
	end,
	Power = function(m: Model, name: string, player: Player)
		return DinoService.ForceBossPower(m, player, name)
	end,
	Press = function(prompt: ProximityPrompt, player: Player)
		return require(Services.Survival.Press).Test(prompt, player)
	end,
	LostDo = function(what: string, i: number, player: Player)
		if what == "Open" then
			Lost.OpenCage(Lost.People[i], player)
		elseif what == "Carry" then
			Lost.Carry(Lost.People[i], player)
		else
			Lost.OnBoard(player, i)
		end
	end,
	-- a real hit on every dino around somebody (or in a raid)
	HitAll = function(player: Player, amount: number, studs: number?): number
		local n = 0
		local root = Run.Root(player)
		for m in DinoService.All() do
			local d = DinoService.Get(m)
			if root and d and not d.Dead and (d.Root.Position - root.Position).Magnitude < (studs or 45) then
				DamageService.Apply(m, amount, { Player = player, Kind = "Melee", Zone = "Body" })
				n += 1
			end
		end
		return n
	end,
	Build = function(player: Player, id: string, x: number, z: number, yaw: number)
		Builds.Place(player, id, x, z, yaw)
		return #Builds.List
	end,
	Unbuild = Builds.Unbuild,
	Builds = function()
		local out = {}
		for _, b in Builds.List do
			table.insert(out, { Id = b.Id, Health = b.Health, Model = b.Model, Items = b.Items and #b.Items })
		end
		return out
	end,
	Bench = function(n: number)
		Run.Bench = n
		publish()
	end,
	Hunt = function(m: Model, player: Player)
		DinoService.Hunt(m, player)
	end,
	Chew = function(m: Model)
		runMobs[m] = "Attack"
		chewer(m)
	end,
	Helper = function(what: string, i: number, ...)
		local h = Helpers.List[i]
		if what == "Bring" then
			Lost.Bring(i)
		elseif what == "Hurt" and h then
			Helpers.Hurt(h, ...)
		elseif what == "Press" and h then
			Helpers.Press(h, ...)
		elseif what == "Now" and h then
			h.NextAct = 0
		elseif h then
			return { Pos = h.Pos, Health = h.Health, Down = h.Down, Job = h.Job, Load = h.Load, With = h.With and h.With.Name, Goal = h.Goal, Prompt = h.Prompt.Enabled and h.Prompt.ActionText }
		end
		return nil
	end,
	Keep = function(what: string, ...)
		return (Keep :: any)[what](...)
	end,
	RunState = function(key: string)
		return Run[key]
	end,
	Phase = function(name: string, progress: number?)
		DayNightService.SetPhase(name, progress or 0)
	end,
	Night = function(n: number)
		Run.Night = n
		planNight()
		publish()
	end,
	Nights = function(n: number)
		Run.Nights = n
		planNight()
		return Run.NightKind
	end,
	Trader = function(day: number?)
		Trader.Day(day or 2)
	end,
	Fuel = function(n: number)
		Run.Fuel = n
	end,
	Stalk = function(player: Player)
		Stalker.SpawnFor(player)
	end,
	Spawn = function(species: string, pos: Vector3, kind: string?)
		return Run.SpawnDino(species, pos, { Kind = kind or "Wild" })
	end,
	State = function()
		local mobs = {}
		for m, k in runMobs do
			table.insert(mobs, `{k}:{m:GetAttribute("Species") or m.Name}:{math.round(m:GetAttribute("Health") or 0)}@{math.round(m:GetPivot().Position.X)},{math.round(m:GetPivot().Position.Y)},{math.round(m:GetPivot().Position.Z)}`)
		end
		return { State = Run.State, Night = Run.Night, Nights = Run.Nights, Kind = Run.NightKind, Beds = Run.Beds, Level = Run.Level, Fuel = Run.Fuel, Gears = Run.Gears, Chewers = RS:GetAttribute("Run_Chewers"), Lives = Run.Lives, Dark = Run.Dark, Points = attack.Points, Mobs = mobs }
	end,
	Class = function(player: Player, id: string) -- (v179: play as this class, power full)
		require(Services.ClassService).TestClass(player, id)
		player:SetAttribute("UltCharge", 1)
	end,
	Kit = function(player: Player)
		P(player).Kit = nil
		giveKit(player)
	end,
	Level = setLevel, Finish = finish, Respawn = respawn, Pack = sendPack, Map = function()
		return map
	end, Pouch = P, Publish = publish, Craft = craft, Restart = restart, Nodes = nodes, Mobs = runMobs, Drops = drops,
}

if RunService:IsStudio() then -- (test scripts can reach a running game only through an object)
	local hook = Instance.new("BindableFunction")
	hook.Name = "RunTest"
	hook.OnInvoke = function(name: string, ...)
		return (SurvivalService.Test :: any)[name](...)
	end
	hook.Parent = ServerStorage
end

return SurvivalService
