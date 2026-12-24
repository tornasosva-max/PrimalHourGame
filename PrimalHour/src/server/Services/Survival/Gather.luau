-- Survival/Gather (v174): your axe and pickaxe, everything they break, chests, and the gear you find.
--   * the axe fells trees (logs, sometimes a seed), the pickaxe cracks amber rocks, both take scrap piles apart
--   * chests get better the deeper they are in the map: Wood, Iron, Gold
--   * a better axe, pickaxe, sack, flashlight or armour always replaces the old one
--   * the flashlight runs on batteries
--   * planted seeds grow into trees you can chop again

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Survival)
local Consumables = require(Shared.Config.Consumables)
local LootConfig = require(Shared.Config.Loot)
local Weapons = require(Shared.Config.Weapons)
local Net = require(Shared.Modules.Net)
local RunShape = require(Shared.Modules.RunShape)
local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local DownedService = require(Services.DownedService)
local ItemService = require(Services.ItemService)
local WeaponService = require(Services.WeaponService)
local Loose = require(Services.Survival.Loose)

local Gather = {}

local FLAT = Vector3.new(1, 0, 1)
local rng = Random.new()
local Run: any
type Break = { Kind: string, Model: Instance, Pos: Vector3, Radius: number, Health: number, Max: number, Full: boolean, Count: number, Big: number? }
local breaks: { Break } = {}
local chests: { any } = {}
local saplings: { any } = {}
local token = 0

local function tell(player: Player, kind: string, data: any?)
	Net.Get("Run"):FireClient(player, kind, data or {})
end
local function all(kind: string, data: any?)
	Net.Get("Run"):FireAllClients(kind, data or {})
end

-- Things that break ---------------------------------------------------------------------------------------------

local TREES = { -- hits (x5 health), logs, how thick the trunk is
	FW_Tree_A = { 1, 3, 1.6 }, FW_Tree_B = { 1, 3, 1.6 }, FW_Tree_C = { 0.8, 2, 1.2 }, FW_Tree_Tall = { 1.4, 5, 1.6 },
	FW_TreeFern_A = { 0.6, 2, 1.1 }, FW_TreeFern_B = { 0.6, 2, 1.1 },
}

local function addTree(m: BasePart)
	local def = TREES[m.Name]
	if not def then
		return
	end
	local pos = m:GetPivot().Position
	if (pos * FLAT).Magnitude > RunShape.Radius or RunShape.CellAt(pos.X, pos.Z).Kind == "wall" then
		return -- (the green edge on top of the cliffs)
	end
	local hp = math.ceil(Config.Breaks.Tree.Health * def[1])
	table.insert(breaks, { Kind = "Tree", Model = m, Pos = pos, Radius = def[3], Health = hp, Max = hp, Full = true, Count = def[2] })
end

local function show(b: Break, full: boolean)
	b.Full = full
	b.Health = b.Max
	for _, d in b.Model:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Gem" then
			d.Transparency = if full then 0 else 1
		end
	end
end

local function fell(b: Break, player: Player)
	-- the client lets it fall over; the logs lie where it lands (v175: a big tree gives one big log for two small ones)
	table.remove(breaks, table.find(breaks, b) :: number)
	local root = Run.Root(player)
	local dir = if root then ((b.Pos - root.Position) * FLAT) else Vector3.xAxis
	dir = if dir.Magnitude > 0.1 then dir.Unit else Vector3.xAxis
	local collider = b.Model:FindFirstChild("TrunkCollider")
	if collider then
		collider:Destroy()
	end
	all("TreeDown", { Model = b.Model, Pos = b.Pos, Dir = dir })
	Debris:AddItem(b.Model, 1.25)
	local stump = Instance.new("Part")
	stump.Name = "Stump"
	stump.Anchored, stump.CanTouch = true, false
	stump.Size = Vector3.new(b.Radius * 1.8, 1.1, b.Radius * 1.8)
	stump.CFrame = CFrame.new(b.Pos + Vector3.new(0, 0.5, 0))
	stump.Color, stump.Material = Color3.fromRGB(206, 160, 100), Enum.Material.SmoothPlastic
	stump.Parent = workspace:FindFirstChild("RunNodes")
	local mine = token
	task.delay(0.95, function()
		if token == mine then
			local big = if b.Count >= 5 then 2 elseif b.Count >= 3 and rng:NextNumber() < 0.35 then 1 else 0
			Loose.Burst("Wood", b.Count - big * 2, b.Pos + dir * 6 + Vector3.new(0, 1, 0), 0.55)
			if big > 0 then
				Loose.Burst("BigWood", big, b.Pos + dir * 8 + Vector3.new(0, 1, 0), 0.45)
			end
			if rng:NextNumber() < Config.Breaks.Tree.Seed then
				Loose.Burst("Seed", 1, b.Pos + Vector3.new(0, 1, 0), 0.7)
			end
		end
	end)
end

local function crack(b: Break, player: Player)
	if b.Kind == "Tree" then
		fell(b, player)
		return
	end
	show(b, false)
	all("Broke", { Kind = b.Kind, Pos = b.Pos + Vector3.new(0, 2, 0) })
	Loose.Burst(Config.Breaks[b.Kind].Gives, b.Count, b.Pos + Vector3.new(0, 1.5, 0))
end

local lastHint: { [Player]: number } = {}

-- a swing of the axe or the pickaxe also hits what stands in front of you
local function onSwing(player: Player, weaponId: string)
	local def = Weapons.List[weaponId]
	local root = Run.Root(player)
	if not def or not def.Tool or not root or Run.State ~= "Play" then
		return
	end
	local look = (root.CFrame.LookVector * FLAT)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
	local best: Break?, score = nil, math.huge
	for _, b in breaks do
		if b.Full then
			local to = (b.Pos - root.Position) * FLAT
			local gap = to.Magnitude - b.Radius
			if gap < Config.ToolReach and math.abs(b.Pos.Y - root.Position.Y) < 12 then
				local side = if to.Magnitude > 0.1 then look:Dot(to.Unit) else 1
				if side > 0.45 or gap < 1.5 then
					local s = gap - side * 5
					if s < score then
						best, score = b, s
					end
				end
			end
		end
	end
	local b = best
	if not b then
		return
	end
	local rule = Config.Breaks[b.Kind]
	if rule.Tool and rule.Tool ~= def.Tool then
		if os.clock() - (lastHint[player] or 0) > 3 then
			lastHint[player] = os.clock()
			tell(player, "WrongTool", { Need = rule.Tool })
		end
		return
	end
	b.Health -= Config.ToolPower[def.ToolTier]
	local toMe = (root.Position - b.Pos) * FLAT
	local hitAt = b.Pos + (if toMe.Magnitude > 0.1 then toMe.Unit * b.Radius else Vector3.zero) + Vector3.new(0, 3, 0)
	all("Hit", { Kind = b.Kind, Model = b.Model, Pos = hitAt, Left = math.max(0, b.Health / b.Max), By = player.UserId })
	if b.Health <= 0 then
		crack(b, player)
	end
end

-- grows back at sunrise
function Gather.Regrow()
	for _, b in breaks do
		if not b.Full and rng:NextNumber() < (if b.Kind == "Amber" then Config.Nodes.RefillAmber else Config.Nodes.Refill) then
			show(b, true)
		end
	end
end

-- Seeds -----------------------------------------------------------------------------------------------------------

local SPROUTS = { "FW_Tree_A", "FW_Tree_B", "FW_Tree_C" }

local function growStep(s: any)
	local PropKit = require(ServerStorage.Build.Voxel.PropKit)
	if s.Model then
		s.Model:Destroy()
	end
	s.Model = PropKit.Place("Fernwood", s.Name, s.CFrame, workspace.World:FindFirstChild("Nature") or workspace.World, nil, s.Scale)
	if s.Model and s.Scale < 1 then
		local c = s.Model:FindFirstChild("TrunkCollider")
		if c then
			c:Destroy()
		end
	end
end

function Gather.Plant(pos: Vector3): boolean
	local cell = RunShape.CellAt(pos.X, pos.Z)
	local r = (pos * FLAT).Magnitude
	if cell.Kind ~= "ground" or r < 24 or r > RunShape.Radius or #saplings > 60 then
		return false
	end
	for _, b in breaks do
		if ((b.Pos - pos) * FLAT).Magnitude < 5 then
			return false
		end
	end
	for _, s in saplings do
		if ((s.CFrame.Position - pos) * FLAT).Magnitude < 5 then
			return false
		end
	end
	local s = { Name = SPROUTS[rng:NextInteger(1, #SPROUTS)], CFrame = CFrame.new(pos.X, cell.H, pos.Z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), Scale = 0.16, NextAt = os.clock() + Config.GrowSeconds / 5 }
	table.insert(saplings, s)
	growStep(s)
	return true
end

function Gather.Step()
	for i = #saplings, 1, -1 do
		local s = saplings[i]
		if os.clock() > s.NextAt then
			s.Scale = math.min(1, s.Scale + 0.17)
			s.NextAt = os.clock() + Config.GrowSeconds / 5
			growStep(s)
			if s.Scale >= 0.99 then
				table.remove(saplings, i)
				if s.Model then
					addTree(s.Model)
				end
			end
		end
	end
end

-- Gear ---------------------------------------------------------------------------------------------------------------

local FIELD = { Axe = "Axe", Pick = "Pick", Sack = "SackTier", Light = "Light", Armor = "Armor" }
Gather.Max = { Axe = 3, Pick = 3, Sack = #Config.Sacks, Light = #Config.Lights, Armor = #Config.Armor }

function Gather.Tier(player: Player, what: string): number
	return Run.P(player)[FIELD[what]]
end

local function gearCard(what: string, tier: number): any
	if what == "Axe" or what == "Pick" then
		local id = Config.Tools[what][tier]
		return { Item = id, Name = Weapons.List[id].Name, Title = if what == "Axe" then "NEW AXE!" else "NEW PICKAXE!" }
	elseif what == "Sack" then
		return { Item = Config.SackPictures[tier], Name = `HOLDS {Config.Sacks[tier]}`, Title = "BIGGER SACK!" }
	elseif what == "Light" then
		return { Item = Config.Lights[tier].Id, Name = Config.Lights[tier].Name, Title = "NEW FLASHLIGHT!" }
	end
	local id = Config.Armor[tier].Id
	return { Item = id, Name = LootConfig.Armor[id].Name, Title = "NEW ARMOR!" }
end

function Gather.WearArmor(player: Player)
	local tier = Run.P(player).Armor
	local def = Config.Armor[tier]
	local data = DataService.GetData(player)
	local character = player.Character
	if not def or not data or not character then
		return
	end
	data.Armor = { Owned = { [def.Id] = true }, Equipped = def.Id }
	require(Services.LootService).ApplyArmor(player)
	player:SetAttribute("ArmorHP", def.HP)
	player:SetAttribute("ArmorDR", def.DR)
	require(Services.ClassService).ApplyToCharacter(player, character)
	character:SetAttribute("Armor", tier * 20)
end

-- true when it is better than what you have
function Gather.Give(player: Player, what: string, tier: number, quiet: boolean?): boolean
	local p = Run.P(player)
	local field = FIELD[what]
	if p[field] >= tier then
		return false
	end
	local old = p[field]
	p[field] = tier
	if what == "Axe" or what == "Pick" then
		local data = DataService.GetData(player)
		if data then
			local was, is = Config.Tools[what][old], Config.Tools[what][tier]
			data.Weapons[was] = nil
			data.Weapons[is] = { Tier = 1 }
			local slots = table.clone(data.Hotbar)
			local at = table.find(slots, was) or table.find(slots, "") or (if what == "Axe" then 1 else 2)
			slots[at] = is
			DataService.Replicate(player, "Weapons")
			WeaponService.SetHotbar(player, slots)
		end
	elseif what == "Light" then
		p.Battery = 100
	elseif what == "Armor" then
		Gather.WearArmor(player)
	end
	Run.PublishPlayer(player)
	if not quiet then
		tell(player, "Prize", gearCard(what, tier))
	end
	return true
end

-- a better tool or armour as a prize: whatever helps this player most
function Gather.Prize(player: Player, ring: number): any?
	local p = Run.P(player)
	local order = { "Axe", "Armor", "Sack" } -- (v177: pickaxes are at the mines)
	if p.Light > 0 then
		table.insert(order, "Light")
	end
	table.sort(order, function(a, b)
		return p[FIELD[a]] / Gather.Max[a] < p[FIELD[b]] / Gather.Max[b]
	end)
	for _, what in order do
		local tier = p[FIELD[what]] + 1
		if tier <= Gather.Max[what] and tier <= ring + 1 and Gather.Give(player, what, tier, true) then
			return gearCard(what, tier)
		end
	end
	return nil
end

-- Flashlight -------------------------------------------------------------------------------------------------------------

function Gather.AddBattery(player: Player)
	local p = Run.P(player)
	if p.Battery <= 4 then
		p.Battery = 100
	else
		p.Spare += 1
	end
	Run.PublishPlayer(player)
end

function Gather.SetLight(player: Player, on: any)
	local p = Run.P(player)
	if p.Light < 1 then
		if on then
			tell(player, "NoLight")
		end
		return
	end
	if on and p.Battery <= 0 then
		if p.Spare > 0 then
			p.Spare -= 1
			p.Battery = 100
		else
			tell(player, "NoBattery")
			on = false
		end
	end
	p.On = on == true and not p.Dead
	Run.PublishPlayer(player)
end

function Gather.Drain(player: Player, dt: number)
	local p = Run.P(player)
	if not p.On then
		return
	end
	if p.Dead or DownedService.IsDowned(player) then
		p.On = false
	else
		p.Battery = math.max(0, p.Battery - 100 / Config.Lights[p.Light].Seconds * dt)
		if p.Battery <= 0 then
			if p.Spare > 0 then
				p.Spare -= 1
				p.Battery = 100
				tell(player, "NewBattery")
			else
				p.On = false
				tell(player, "NoBattery")
			end
		end
	end
	Run.PublishPlayer(player)
end

-- true when this player's flashlight shines on the spot (v177: the same cone you can see in the air)
function Gather.Shines(player: Player, pos: Vector3): boolean
	local p = Run.P(player)
	local root = Run.Root(player)
	if not p.On or not root then
		return false
	end
	local def = Config.Lights[p.Light]
	local to = (pos - root.Position) * FLAT
	local look = root.CFrame.LookVector * FLAT
	if not def or look.Magnitude < 0.01 or to.Magnitude > def.Range + 3 then
		return false
	end
	local ahead = to:Dot(look.Unit)
	return ahead > 0 and (to - look.Unit * ahead).Magnitude < math.tan(math.rad(def.Angle / 2)) * ahead + 2.5
end

-- Chests ----------------------------------------------------------------------------------------------------------------------

local function pick(list: { any }): any
	local total = 0
	for _, e in list do
		total += e.W
	end
	local roll = rng:NextNumber() * total
	for _, e in list do
		roll -= e.W
		if roll <= 0 then
			return e
		end
	end
	return list[#list]
end

local function openChest(c: any, player: Player)
	if c.Open or DownedService.IsDowned(player) or Run.P(player).Dead or Run.State ~= "Play" then
		return
	end
	c.Open = true
	c.Prompt.Enabled = false
	c.Model:SetAttribute("Open", true)
	local def = Config.Chests[c.Tier]
	local pos = c.Model:GetPivot().Position + Vector3.new(0, 2, 0)
	local seen = {}
	local big = false -- (one big card per chest, the rest hops out)
	for _ = 1, def.Rolls do
		local e
		for _ = 1, 8 do
			e = pick(def.Table)
			if (not seen[e] or e.Kind == "Junk") and not (big and (e.Kind == "Tool" or e.Kind == "Armor" or e.Kind == "Gun")) then
				break
			end
		end
		seen[e] = true
		local ok = false
		if e.Kind == "Item" then
			if ItemService.GiveConsumable(player, e.Id, e.N) then
				tell(player, "Loot", { Item = e.Id, N = e.N, Name = Consumables[e.Id].Name, Pos = pos })
				ok = true
			end
		elseif e.Kind == "Tool" or e.Kind == "Armor" then
			ok = Gather.Give(player, e.Id or "Armor", e.Tier)
			big = big or ok
		elseif e.Kind == "Gun" then
			local gun = Run.GiveGun(player, Config.Guns[e.Ring])
			if gun then
				tell(player, "Prize", { Item = gun, Name = Weapons.List[gun].Name, Title = "NEW GUN!" })
				ok, big = true, true
			end
		elseif e.Kind == "Loose" then
			Loose.Burst(e.Id, e.N, pos, 0.8)
			ok = true
		elseif e.Kind == "Junk" then
			for _ = 1, e.N do
				Loose.Burst(Loose.Junk(e.Ring), 1, pos, 0.8)
			end
			ok = true
		end
		if not ok then
			Loose.Burst("Scrap", 1, pos, 0.8) -- (had something better already)
		end
	end
end

function Gather.ChestTier(pos: Vector3): string
	local r = (pos * FLAT).Magnitude
	return if r < Config.ChestRings[1] then "Wood" elseif r < Config.ChestRings[2] then "Iron" else "Gold"
end

local function addChest(folder: Instance, cf: CFrame)
	local RunProps = require(ServerStorage.Build.Run.RunProps)
	local tier = Gather.ChestTier(cf.Position)
	local m = RunProps.Chest(folder, cf, tier)
	CollectionService:AddTag(m, "RunChest")
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText = "OPEN", Config.Chests[tier].Name
	prompt.HoldDuration = 0.6
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = m.PrimaryPart
	local c = { Model = m, Tier = tier, Prompt = prompt, Open = false }
	prompt.Triggered:Connect(function(player)
		openChest(c, player)
	end)
	table.insert(chests, c)
end

Gather.AddChest = addChest

function Gather.AddAmber(folder: Instance, p: Vector3)
	local def = Config.Breaks.Amber
	local model = require(ServerStorage.Build.Run.RunProps).AmberNode(folder, p, rng)
	table.insert(breaks, { Kind = "Amber", Model = model, Pos = p, Radius = 2.2, Health = def.Health, Max = def.Health, Full = true, Count = def.Count })
end

-- A new map -----------------------------------------------------------------------------------------------------------------------

function Gather.Setup(map: any, folder: Instance)
	local RunProps = require(ServerStorage.Build.Run.RunProps)
	for _, m in workspace.World.Nature:GetChildren() do
		if m:IsA("BasePart") then
			addTree(m)
		end
	end
	for _, p in map.Spots.Amber do
		Gather.AddAmber(folder, p)
	end
	for _, p in map.Spots.Scrap do
		table.insert(breaks, { Kind = "Scrap", Model = RunProps.ScrapPile(folder, p, rng), Pos = p, Radius = 2, Health = Config.Breaks.Scrap.Health, Max = Config.Breaks.Scrap.Health, Full = true, Count = Config.Breaks.Scrap.Count })
	end
	for _, p in map.Spots.Chests do
		addChest(folder, CFrame.new(p) * CFrame.Angles(0, rng:NextInteger(0, 3) * math.pi / 2, 0))
	end
	for _, l in map.Landmarks do
		if l.Small then
			addChest(folder, l.Small)
		end
	end
	for _, p in map.Spots.Battery do
		Loose.Place("Battery", p.X, p.Z)
	end
	for _, p in map.Spots.Fuel do
		Loose.Place("FuelCan", p.X, p.Z)
	end
	for _, p in map.Spots.Junk do
		local r = (p * FLAT).Magnitude
		Loose.Place(Loose.Junk(if r < Config.ChestRings[1] then 1 elseif r < Config.ChestRings[2] then 2 else 3), p.X, p.Z)
	end
	-- a few logs right outside the camp: something to drag in the first minute
	for i = 1, 6 do
		local a = i / 6 * math.pi * 2 + 0.4
		local r = rng:NextNumber(34, 44)
		local x, z = math.cos(a) * r, math.sin(a) * r
		if RunShape.CellAt(x, z).Kind == "ground" then
			Loose.Place(if i == 3 then "BigWood" else "Wood", x, z)
		end
	end
end

function Gather.Clear()
	token += 1
	table.clear(breaks)
	table.clear(chests)
	table.clear(saplings)
end

function Gather.Init(run: any)
	Run = run
	WeaponService.Fired:Connect(function(player: Player, weaponId: string)
		onSwing(player, weaponId)
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		lastHint[player] = nil
	end)
end

Gather.Breaks = breaks -- (tests)
Gather.Chests = chests
Gather.Open = openChest
Gather.Swing = onSwing

return Gather
