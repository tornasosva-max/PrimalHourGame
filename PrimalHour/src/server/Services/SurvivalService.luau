-- SurvivalService (v171): one co-op survival run. A new random map, a camp with an amber generator, and
-- thirty nights. Rules in short:
--   * by day find amber (fuel), scrap (to build), berries and chests; walk up to the generator and your bag
--     empties itself. Raid landmarks (Survival/Raids) hold the good guns.
--   * the generator makes a circle of light and holds the dark fog back. Level it up at the workbench: more
--     light, and the fog lets go of more land.
--   * at night dinos storm the camp (some only want to chew on the generator). Fuel gone = lights out, and
--     then the Stalker (Survival/Stalker) comes.
--   * down: a friend can pick you up. Dead: you're back at sunrise, or at once while the team has hearts
--     left. Everybody down = the run is over.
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
local ItemService = require(Services.ItemService)
local MapPinService = require(Services.MapPinService)
local RewardService = require(Services.RewardService)
local Raids = require(Services.Survival.Raids)
local Stalker = require(Services.Survival.Stalker)

local SurvivalService = {}

local RS = ReplicatedStorage
local rng = Random.new()
local V3, FLAT = Vector3.new, Vector3.new(1, 0, 1)

-- The run ---------------------------------------------------------------------------------------------------

local Run: any = {
	Token = 0, -- goes up with every new run (old loops stop)
	State = "Build", -- Build > Wait (first player watches the arrival) > Play > Over
	Night = 1, -- the night that comes next / is on now
	IsNight = false,
	Dark = false, -- the generator is out
	Level = 1, Fuel = 0, Amber = 0, Scrap = 0, Lives = 0,
	Stats = { Kills = 0, Raids = 0 },
}
SurvivalService.Run = Run

local map: any = nil -- RunBuilder's result
local ring: Model? = nil
local pouch: { [number]: any } = {} -- [UserId] = { Amber, Scrap, Bag, Food, Coins, Dead, DeadAt }
local runMobs: { [Model]: string } = {} -- "Wild" | "Attack" | "Boss"
local drops: { [Model]: any } = {}
local nodes: { any } = {}
local ready: { [Player]: boolean } = {}
local again: { [Player]: boolean } = {}
local spawnIndex = 0

local function fire(kind: string, data: any?)
	Net.Get("Run"):FireAllClients(kind, data or {})
end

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
		p = { Amber = 0, Scrap = 0, Bag = Config.Bag.Size, Food = Config.Hunger.Max, Coins = 0, Dead = false }
		pouch[player.UserId] = p
	end
	return p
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
	return (pos * FLAT).Magnitude < Run.LightRadius() + 2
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
	RS:SetAttribute("Run_Amber", Run.Amber)
	RS:SetAttribute("Run_Scrap", Run.Scrap)
	RS:SetAttribute("Run_Lives", Run.Lives)
	RS:SetAttribute("Run_Dark", Run.Dark)
end

local function publishPlayer(player: Player)
	local p = P(player)
	player:SetAttribute("Run_Amber", p.Amber)
	player:SetAttribute("Run_Scrap", p.Scrap)
	player:SetAttribute("Run_Bag", p.Bag)
	player:SetAttribute("Food", math.round(p.Food))
	player:SetAttribute("Run_Dead", p.Dead or nil)
end

-- Generator ------------------------------------------------------------------------------------------------

local function groundFor(x: number, z: number): number?
	local c = RunShape.CellAt(x, z)
	if c.Kind == "water" or c.Kind == "wall" or RunShape.TrailDist(x, z) < 6 then
		return nil
	end
	return c.H
end

local function setLamps(on: boolean)
	local g = map.Camp.Generator
	for _, d in g:GetDescendants() do
		if d:IsA("PointLight") then
			d.Enabled = on
		elseif d:IsA("BasePart") and (d.Name == "Lamp" or d.Name == "LampSide" or d.Name == "Glow") then
			d.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end
	if ring then
		for _, d in ring:GetDescendants() do
			if d:IsA("PointLight") then
				d.Enabled = on
			elseif d:IsA("BasePart") and d.Name == "Bulb" then
				d.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
				d.Color = if on then Color3.fromRGB(255, 206, 110) else Color3.fromRGB(80, 76, 84)
			end
		end
	end
end

local function showFuel()
	local core = map.Camp.Generator:FindFirstChild("Core")
	if core then
		local f = math.clamp(Run.Fuel / gen().Fuel, 0.03, 1)
		local h = 4.6 * f
		core.Size = V3(3.1, h, 3.1)
		core.CFrame = CFrame.new(core.Position.X, core:GetAttribute("Bottom") + h / 2, core.Position.Z) * core.CFrame.Rotation
	end
end

local function setLevel(level: number)
	local RunProps = require(ServerStorage.Build.Run.RunProps)
	Run.Level = level
	local camp = map.Camp
	camp.Generator:Destroy()
	camp.Generator = RunProps.Generator(camp.Model, camp.CFrame, level)
	if ring then
		ring:Destroy()
	end
	ring = RunProps.LampRing(camp.Model, camp.CFrame, gen().Light, groundFor)
	setLamps(not Run.Dark)
	showFuel()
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

-- amber from the pile goes into the tank whenever there is room for a whole lump
local function feed()
	local max = gen().Fuel
	while Run.Amber > 0 and Run.Fuel <= max - Config.AmberFuel do
		Run.Amber -= 1
		Run.Fuel += Config.AmberFuel
	end
	if Run.Fuel > 0 and Run.Dark then
		setDark(false)
	end
end

local function burn(dt: number)
	local n = math.max(1, #Players:GetPlayers())
	local rate = (if Run.IsNight then Config.Burn.Night else Config.Burn.Day)
	rate *= (1 + Config.Burn.PerPlayer * (n - 1)) * (1 + Config.Burn.PerNight * (Run.Night - 1))
	Run.Fuel = math.max(0, Run.Fuel - rate * dt)
	feed()
	if Run.Fuel <= 0 then
		setDark(true)
	end
	showFuel()
	publish()
end

-- walk up to the generator and your bag empties itself
local function dropOff(player: Player)
	local p = P(player)
	if p.Amber + p.Scrap <= 0 then
		return
	end
	local amber, scrap = p.Amber, p.Scrap
	Run.Amber += amber
	Run.Scrap += scrap
	p.Amber, p.Scrap = 0, 0
	feed()
	showFuel()
	publish()
	publishPlayer(player)
	fire("DropOff", { Player = player, Amber = amber, Scrap = scrap })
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

function Run.GiveGun(player: Player, pool: { string }): string?
	local data = DataService.GetData(player)
	if not data then
		return nil
	end
	local free = {}
	for _, id in pool do
		if not data.Weapons[id] and Weapons.List[id] then
			table.insert(free, id)
		end
	end
	if #free == 0 then
		-- has them all: the gun in hand gets a level instead
		for id, w in data.Weapons do
			if (w.Tier or 1) < 5 then
				w.Tier = (w.Tier or 1) + 1
				DataService.Replicate(player, "Weapons")
				return id
			end
		end
		return nil
	end
	local id = free[rng:NextInteger(1, #free)]
	data.Weapons[id] = { Tier = 1 }
	DataService.Replicate(player, "Weapons")
	return id
end

-- Things on the ground: walk over them ------------------------------------------------------------------------

local LOOK = {
	Amber = { Color3.fromRGB(240, 128, 24), Enum.Material.Neon, V3(1.1, 1.5, 1.1) },
	Scrap = { Color3.fromRGB(140, 150, 168), Enum.Material.Metal, V3(1.4, 0.6, 1.4) },
	Meat = { Color3.fromRGB(198, 66, 52), Enum.Material.SmoothPlastic, V3(1.9, 1.1, 1.3) },
	DNA = { Color3.fromRGB(214, 96, 255), Enum.Material.Neon, V3(1.3, 2.6, 1.3) },
}
local dropFolder: Folder

function Run.Drop(kind: string, pos: Vector3, amount: number, extra: any?)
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
		if kind == "Meat" then -- the bone
			local b = p:Clone()
			b.Color, b.Size = Color3.fromRGB(240, 230, 205), V3(3.2, 0.5, 0.5)
			b.Parent = m
		elseif kind == "DNA" then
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

local function room(p: any): number
	return p.Bag - p.Amber - p.Scrap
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

local function pickUps()
	local t = os.clock()
	for m, d in drops do
		if t - d.At > 150 then
			drops[m] = nil
			m:Destroy()
		elseif t - d.At > 0.7 then
			for _, player in standing() do
				local root = Run.Root(player)
				if root and (root.Position - d.Pos).Magnitude < 7.5 then
					local p = P(player)
					local took = false
					if d.Kind == "Amber" or d.Kind == "Scrap" then
						if room(p) > 0 then
							p[d.Kind] += 1
							took = true
						elseif t - (p.FullAt or 0) > 5 then
							p.FullAt = t
							Net.Get("Run"):FireClient(player, "Full")
						end
					elseif d.Kind == "Meat" then
						if p.Food < Config.Hunger.Max - 8 then
							eat(player, Config.Hunger.Meat)
							took = true
						end
					elseif d.Kind == "DNA" and not player:GetAttribute("DinoSpecies") then
						took = require(Services.DinoModeService).RunTurn(player, d.Extra or "Velociraptor", Config.DinoTurn)
						if took then
							fire("DinoTurn", { Player = player, Species = d.Extra or "Velociraptor" })
						end
					end
					if took then
						drops[m] = nil
						m:Destroy()
						publishPlayer(player)
						Net.Get("Run"):FireClient(player, "Got", { Kind = d.Kind, Pos = d.Pos, N = 1 })
						break
					end
				end
			end
		end
	end
end

-- Amber, scrap, berries, chests on the map -----------------------------------------------------------------------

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
	local p = P(player)
	local pos = node.Model:GetPivot().Position + V3(0, 2, 0)
	if node.Kind == "Berries" then
		if p.Food > Config.Hunger.Max - 5 then
			toast(player, "You are full!")
			return
		end
		eat(player, Config.Hunger.Berry)
		setNode(node, false)
		Net.Get("Run"):FireClient(player, "Got", { Kind = "Berries", Pos = pos, N = 1 })
		return
	elseif node.Kind == "Chests" then
		setNode(node, false)
		node.Model:SetAttribute("Open", true)
		local id = Config.SmallLoot[rng:NextInteger(1, #Config.SmallLoot)]
		if not ItemService.GiveConsumable(player, id, 1) then
			id = "Bandage"
			ItemService.GiveConsumable(player, id, 1)
		end
		Net.Get("Run"):FireClient(player, "Loot", { Item = id, Pos = pos })
		Run.Drop("Scrap", pos, rng:NextInteger(2, 4))
		Run.Drop("Amber", pos, rng:NextInteger(1, 3))
		return
	end
	local n = math.min(room(p), if node.Kind == "Amber" then Config.Nodes.AmberEach else Config.Nodes.ScrapEach)
	if n <= 0 then
		Net.Get("Run"):FireClient(player, "Full")
		return
	end
	p[node.Kind] += n
	setNode(node, false)
	publishPlayer(player)
	Net.Get("Run"):FireClient(player, "Got", { Kind = node.Kind, Pos = pos, N = n })
end

local function placeNodes()
	local RunProps = require(ServerStorage.Build.Run.RunProps)
	local folder = Instance.new("Folder")
	folder.Name = "RunNodes"
	folder.Parent = workspace
	local WORDS = { Amber = { "GRAB", "Amber" }, Scrap = { "GRAB", "Scrap" }, Berries = { "EAT", "Berries" }, Chests = { "OPEN", "Chest" } }
	local function add(kind: string, model: Model)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText, prompt.ObjectText = WORDS[kind][1], WORDS[kind][2]
		prompt.HoldDuration = if kind == "Chests" then 0.6 else 0.35
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Parent = model.PrimaryPart
		local node = { Kind = kind, Model = model, Prompt = prompt, Full = true }
		prompt.Triggered:Connect(function(player)
			grab(node, player)
		end)
		table.insert(nodes, node)
	end
	for _, p in map.Spots.Amber do
		add("Amber", RunProps.AmberNode(folder, p, rng))
	end
	for _, p in map.Spots.Scrap do
		add("Scrap", RunProps.ScrapPile(folder, p, rng))
	end
	for _, p in map.Spots.Berries do
		add("Berries", RunProps.BerryBush(folder, p, rng))
	end
	for _, p in map.Spots.Chests do
		local m = RunProps.Chest(folder, CFrame.new(p) * CFrame.Angles(0, rng:NextInteger(0, 3) * math.pi / 2, 0), "Wood")
		CollectionService:AddTag(m, "RunChest")
		add("Chests", m)
	end
	for _, l in map.Landmarks do
		if l.Small then
			local m = RunProps.Chest(folder, l.Small, "Wood")
			CollectionService:AddTag(m, "RunChest")
			add("Chests", m)
		end
	end
end

local function regrow()
	for _, node in nodes do
		if not node.Full and node.Kind ~= "Chests" and rng:NextNumber() < Config.Nodes.Refill then
			setNode(node, true)
		end
	end
end

-- Dinos --------------------------------------------------------------------------------------------------------

function Run.SpawnDino(species: string, pos: Vector3, o: { Group: any?, Index: number?, Health: number?, Bite: number?, Kind: string? }): Model?
	local m = DinoService.Spawn(species, pos, { Group = o.Group, GroupIndex = o.Index })
	if not m then
		return nil
	end
	local hp = math.max(12, math.floor((m:GetAttribute("MaxHealth") or 50) * (o.Health or 1)))
	m:SetAttribute("MaxHealth", hp)
	m:SetAttribute("Health", hp)
	m:SetAttribute("Power", 1 + ((o.Bite or 1) - 1) / 0.6) -- (DinoService.damagePlayer: bite x (1 + (Power - 1) x 0.6))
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

-- a few wild ones by day, out of sight of everybody
local function wild()
	if Run.IsNight then
		return
	end
	local W = Config.Wild
	if countMobs("Wild") >= W.Base + W.PerPlayer * (#Players:GetPlayers() - 1) then
		return
	end
	local p = randomPoint(85, Run.Open() - 8)
	if not p then
		return
	end
	for _, player in Run.Alive() do
		local root = Run.Root(player)
		if root and ((root.Position - p) * FLAT).Magnitude < 75 then
			return
		end
	end
	local total = 0
	for _, w in W.Table do
		total += w
	end
	local roll = rng:NextNumber() * total
	for id, w in W.Table do
		roll -= w
		if roll <= 0 then
			local group = {}
			for i = 1, if id == "Compsognathus" then 3 elseif id == "Velociraptor" and Run.Night > 3 then 2 else 1 do
				Run.SpawnDino(id, p + V3(i * 3, 0, 0), { Group = group, Index = i, Kind = "Wild", Health = 0.65 + 0.03 * Run.Night, Bite = 0.6 + 0.02 * Run.Night })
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
	d.Brain = function(dd): boolean
		-- nothing left to chew on (or it only came here because nobody was standing): back to the hunt
		if (Run.Dark or bored) and #standing() > 0 then
			dd.Brain = nil
			return false
		end
		if (m:GetAttribute("HurtAt") or 0) > workspace:GetServerTimeNow() - 1 then
			dd.Brain = nil -- (hit it and it goes for you)
			local who = Players:GetPlayerByUserId(m:GetAttribute("LastAttacker") or 0)
			if who then
				DinoService.Hunt(m, who)
			end
			return false
		end
		local pos = dd.Root.Position * FLAT
		local reach = 8.5 + (m:GetAttribute("Size") or 6) * 0.45
		if pos.Magnitude > reach + 1.5 then
			DinoService.MoveTo(dd, pos.Unit * reach, dd.Def.Speed.Run * 0.85)
		else
			DinoService.Stop(dd)
			DinoService.Face(dd, Vector3.zero)
			if os.clock() - lastBite > 1.4 then
				lastBite = os.clock()
				m:SetAttribute("AttackStyle", "Bite")
				m:SetAttribute("AttackAt", workspace:GetServerTimeNow())
				if not Run.Dark and not bored then
					Run.Fuel = math.max(0, Run.Fuel - Config.DinoDrain * 1.4)
					fire("Chew", { Pos = dd.Root.Position })
				end
			end
		end
		return true
	end
end

local attack = { Points = 0, NextAt = 0, Total = 0 }

local function startNight(blood: boolean)
	local A = Config.Attack
	local n = math.max(1, #Players:GetPlayers())
	attack.Points = (A.Points + A.PerNight * (Run.Night - 1)) * (1 + A.PerPlayer * (n - 1)) * (if blood then 1.7 else 1)
	if Config.Bosses[Run.Night] then
		attack.Points *= 0.55
	end
	attack.NextAt = os.clock() + 5
	local token = Run.Token
	local boss = Config.Bosses[Run.Night]
	if boss then
		task.delay(9, function()
			if Run.Token ~= token or not Run.IsNight then
				return
			end
			local p = randomPoint(gen().Light + 45, gen().Light + 70) or V3(0, 0, -120)
			local m = DinoService.SpawnNightBoss(boss.Id, false, { Pos = p, Health = boss.Health, Subtext = "Fight it together!" })
			if m then
				runMobs[m] = "Boss"
				local alive = standing()
				if alive[1] then
					DinoService.Hunt(m, alive[rng:NextInteger(1, #alive)])
				end
			end
		end)
	end
end

local function sendPack()
	local A = Config.Attack
	local n = math.max(1, #Players:GetPlayers())
	if countMobs("Attack") >= math.min(A.AliveMax, math.min(A.AliveTop, A.Alive + A.AlivePerNight * Run.Night) + A.AlivePerPlayer * (n - 1)) then
		return
	end
	local kinds = {}
	for _, k in A.Kinds do
		if Run.Night >= k.From and Run.Night <= (k.To or 99) then
			table.insert(kinds, k)
		end
	end
	local k = kinds[rng:NextInteger(1, #kinds)]
	local size = math.min(k.Pack, math.max(1, math.floor(attack.Points / k.Cost + 0.5)))
	local p = randomPoint(gen().Light + 38, gen().Light + 62)
	if not p then
		return
	end
	-- the next pack: spread over the whole night, a bit irregular
	local info = DayNightService.GetPhaseInfo()
	local left = math.max(0, 0.8 - (info.Progress or 0)) * Config.Clock.Night
	attack.NextAt = os.clock() + math.clamp(left * size * k.Cost / math.max(attack.Points, 1), 4, 20) * rng:NextNumber(0.7, 1.1)
	attack.Points -= size * k.Cost
	local group = {}
	local alive = standing()
	for i = 1, size do
		local m = Run.SpawnDino(k.Id, p + V3(rng:NextNumber(-5, 5), 0, rng:NextNumber(-5, 5)), {
			Group = group, Index = i, Kind = "Attack",
			Health = A.Health + A.HealthPerNight * (Run.Night - 1), Bite = A.Bite + A.BitePerNight * (Run.Night - 1),
		})
		if m then
			local target = alive[rng:NextInteger(1, math.max(1, #alive))]
			if target then
				DinoService.Hunt(m, target)
			end
			if not target or rng:NextNumber() < 0.4 then
				chewer(m)
			end
		end
	end
	fire("Pack", { Pos = p, Species = k.Id })
end

local function hunters()
	local alive = standing()
	for m, kind in runMobs do
		local d = kind ~= "Wild" and DinoService.Get(m)
		if d and not d.Dead and not d.Brain and (not d.Target or not DinoService.ValidTarget(d.Target, d)) then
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
	local size = d.Def.Size or 5
	if kind == "Boss" then
		local cfg = require(Shared.Config.NightBosses).List[target:GetAttribute("Boss")]
		Net.Get("Announce"):FireAllClients({ Icon = "Sun", Text = string.upper(target:GetAttribute("DisplayName") or "THE BOSS") .. " IS BEATEN!", Subtext = "Big prizes for everybody!", Color = Color3.fromRGB(255, 214, 60) })
		for _, p in Players:GetPlayers() do
			local gun = Run.GiveGun(p, if Run.Night < 15 then Config.Guns[3] else Config.BossGuns)
			Run.Bank(p, Config.Pay.Boss)
			local save = DataService.GetSave(p)
			if save and cfg then
				local base = (require(Shared.Config.Dinos).List[cfg.Species] or {}).Base or "TyrannusRex"
				save.DinoDNA[base] = (save.DinoDNA[base] or 0) + Config.Pay.BossDNA
			end
			Net.Get("Run"):FireClient(p, "Prize", { Gun = gun, Raid = "BOSS PRIZE", Coins = Config.Pay.Boss, Color = Color3.fromRGB(255, 90, 70) })
		end
		Run.Drop("Scrap", pos, 16)
		Run.Drop("Amber", pos, 14)
		return
	end
	if target:GetAttribute("Raid") then
		return -- (their prize is in the chest)
	end
	if kind == "Wild" and rng:NextNumber() < Config.Wild.MeatChance then
		Run.Drop("Meat", pos, if size > 9 then 2 else 1)
	elseif kind == "Attack" then
		if rng:NextNumber() < (if size < 4 then 0.3 else 0.75) then
			Run.Drop("Scrap", pos, if size > 11 then 3 else 1)
		end
		if rng:NextNumber() < (if size < 4 then 0.12 else 0.4) then
			Run.Drop("Amber", pos, 1)
		end
		if rng:NextNumber() < 0.12 then
			Run.Drop("Meat", pos, 1)
		end
	end
end

-- Workbench ----------------------------------------------------------------------------------------------------

local function costOf(player: Player, entry: any): number?
	if entry.Id == "Light" then
		return gen().Cost
	elseif entry.Id == "Bag" then
		return if P(player).Bag >= Config.Bag.Max then nil else entry.Cost
	elseif entry.Id == "Gun" then
		local id = require(Services.WeaponService).GetEquipped(player)
		local data = DataService.GetData(player)
		local w = id and data and data.Weapons[id]
		if not w or (w.Tier or 1) >= 5 then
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
	local entry
	for _, e in Config.Bench do
		if e.Id == id then
			entry = e
		end
	end
	local cost = entry and costOf(player, entry)
	if not cost then
		return
	end
	if Run.Scrap < cost then
		toast(player, "Not enough scrap!", "Warning")
		return
	end
	if entry.Item and not ItemService.GiveConsumable(player, entry.Item, entry.Give) then
		toast(player, "You can't carry more!", "Warning")
		return
	end
	Run.Scrap -= cost
	if id == "Light" then
		setLevel(Run.Level + 1)
		EffectsService.ShakeAt(Vector3.zero, 0.5, 160)
		fire("LevelUp", { Level = Run.Level, By = player.DisplayName, Open = gen().Open })
	elseif id == "Bag" then
		P(player).Bag += Config.Bag.Step
		publishPlayer(player)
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

local function summary(player: Player, won: boolean)
	local p = P(player)
	return { Won = won, Nights = Run.Night - 1, Kills = player:GetAttribute("Run_Kills") or 0, Raids = Run.Stats.Raids, Coins = p.Coins, Best = (DataService.GetSave(player) or { Survival = {} }).Survival.BestNight or 0 }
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
	-- what you carried stays where you fell
	local root = Run.Root(player)
	local at = if root then root.Position else Vector3.zero
	local amber, scrap = p.Amber, p.Scrap
	p.Amber, p.Scrap = 0, 0
	publishPlayer(player)
	Run.Drop("Amber", at, math.min(amber, 12))
	Run.Drop("Scrap", at, math.min(scrap, 12))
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

local function setBoard()
	for _, t in map.Camp.NightText do
		t.Text = `NIGHT {Run.Night}`
	end
end

local function onDawn()
	local survived = Run.Night
	-- the sun sends them home
	for m, kind in runMobs do
		if kind ~= "Wild" then
			DinoService.SendHome(m)
		end
	end
	attack.Points = 0
	Run.Night += 1
	setBoard()
	regrow()
	for _, p in Players:GetPlayers() do
		local coins = Config.Pay.Coins + Config.Pay.PerNight * survived
		Run.Bank(p, coins)
		saveBest(p, survived)
		Net.Get("Run"):FireClient(p, "Dawn", { Survived = survived, Coins = coins, Of = Config.Nights })
		if P(p).Dead then
			task.spawn(respawn, p)
		end
	end
	publish()
	if survived == Config.Nights then
		finish(true)
	end
end

local function onPhase(phase: string, old: string?, blood: boolean)
	if Run.State ~= "Play" then
		return
	end
	local was = Run.IsNight
	Run.IsNight = phase == "Night"
	if phase == "Night" then
		startNight(blood)
	elseif was then
		onDawn()
	elseif phase == "Dusk" then
		if Run.Night % Config.BloodMoonEvery == 0 and not Config.Bosses[Run.Night] then
			DayNightService.TriggerBloodMoon(false)
		end
	end
end

-- A run from start to end --------------------------------------------------------------------------------------

local function clearRun()
	Raids.Clear()
	Stalker.Clear()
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

local function build()
	holdFloor(true)
	Run.State = "Build"
	RS:SetAttribute("Run_State", "Build")
	clearRun()
	for _, m in game:GetService("CollectionService"):GetTagged("RunBuilt") do
		m:Destroy()
	end
	local seed = RS:GetAttribute("RunSeedForce") or rng:NextInteger(1, 2 ^ 30)
	map = require(ServerStorage.Build.Run.RunBuilder).BuildAsync(seed)
	print(`[Survival] map {seed}: {map.Report.Blocks} blocks, {map.Report.Plants} plants, {map.Report.Seconds} s`)
	local RunProps = require(ServerStorage.Build.Run.RunProps)
	Raids.Setup(Run, map.Landmarks, RunProps.Chest)
	Stalker.Setup(Run)
	placeNodes()
	Run.Night, Run.Level, Run.Fuel, Run.Amber, Run.Scrap = 1, 1, Config.StartFuel, 0, 0
	Run.Dark, Run.IsNight = false, false
	Run.Stats = { Kills = 0, Raids = 0 }
	attack.Points = 0
	setLevel(1)
	setBoard()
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
	DayNightService.SetPhase("Day", 0)
	Run.IsNight = false
	publish()
	fire("Go", { Night = 1, Of = Config.Nights })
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
	burn(dt)
	wild()
end

function SurvivalService.Init()
	dropFolder = Instance.new("Folder")
	dropFolder.Name = "RunDrops"
	dropFolder.Parent = workspace
	build()

	HuntService.RunKill = onKill
	DownedService.Died:Connect(onDied)
	DownedService.Downed:Connect(onDowned)
	DayNightService.PhaseChanged:Connect(onPhase)

	local function onPlayer(player: Player)
		publishPlayer(player)
		player.CharacterAdded:Connect(function(character)
			task.wait()
			local root = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
			-- (a dino turn ends where it was; everybody else starts at the camp)
			if root and (root.Position * FLAT).Magnitude < 16 and Run.State ~= "Build" then
				putAtCamp(player)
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
		task.delay(0.5, checkOver)
	end)

	Net.OnServerEvent("Run", 5, 8, function(player, what, id)
		if what == "Craft" then
			craft(player, id)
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
				Run.State = "Play" -- (endless)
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
			for _, player in standing() do
				local root = Run.Root(player)
				if root and (root.Position * FLAT).Magnitude < 14 then
					dropOff(player)
				elseif root and root.Position.Y < -30 then
					putAtCamp(player) -- (fell out of the world)
				end
			end
		end
		if acc >= 0.5 then
			local step = acc
			acc = 0
			Raids.Step()
			Stalker.Step(step)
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
	Give = function(player: Player, amber: number, scrap: number)
		Run.Amber += amber
		Run.Scrap += scrap
		feed()
		publish()
	end,
	RaidWinWave = function(id: string)
		local r = Raids.Get(id)
		for _, m in r and r.Mobs or {} do
			DinoService.Despawn(m)
		end
	end,
	RaidStart = function(id: string, player: Player)
		local r = Raids.Get(id)
		if r then
			Raids.Start(r, player)
		end
	end,
	Phase = function(name: string, progress: number?)
		DayNightService.SetPhase(name, progress or 0)
	end,
	Night = function(n: number)
		Run.Night = n
		publish()
	end,
	Fuel = function(n: number)
		Run.Fuel = n
	end,
	State = function()
		local mobs = {}
		for m, k in runMobs do
			table.insert(mobs, `{k}:{m:GetAttribute("Species") or m.Name}:{math.round(m:GetAttribute("Health") or 0)}@{math.round(m:GetPivot().Position.X)},{math.round(m:GetPivot().Position.Y)},{math.round(m:GetPivot().Position.Z)}`)
		end
		return { State = Run.State, Night = Run.Night, Fuel = Run.Fuel, Amber = Run.Amber, Scrap = Run.Scrap, Lives = Run.Lives, Dark = Run.Dark, Points = attack.Points, Mobs = mobs }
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
