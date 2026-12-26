-- Survival/Gather (v174): your axe and pickaxe, everything they break, chests, and the gear you find.
--   * the axe fells trees (logs, sometimes a seed), the pickaxe cracks amber rocks, both take scrap piles apart
--   * a better axe, pickaxe, sack, flashlight or armour always replaces the old one
--   * the flashlight runs on batteries
--   * planted seeds grow into trees you can chop again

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
local RunGear = require(Shared.Modules.RunGear)
local RunShape = require(Shared.Modules.RunShape)
local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local DownedService = require(Services.DownedService)
local WeaponService = require(Services.WeaponService)
local Loose = require(Services.Survival.Loose)

local Gather = {}

local FLAT = Vector3.new(1, 0, 1)
local rng = Random.new()
local Run: any
type Break = { Kind: string, Model: Instance, Pos: Vector3, Radius: number, Health: number, Max: number, Full: boolean, Count: number, Big: number? }
local breaks: { Break } = {}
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

Gather.Show = show

-- the tree falls over and leaves a stump
local function topple(b: Break, from: Vector3?): Vector3
	table.remove(breaks, table.find(breaks, b) :: number)
	b.Full = false
	local dir = if from then ((b.Pos - from) * FLAT) else Vector3.xAxis
	-- the client lets it fall over; the logs lie where it lands (v175: a big tree gives one big log for two small ones)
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
	return dir
end

-- v181: a scientist takes it (Survival/Helpers): the pieces are in their hands, not on the ground
function Gather.Harvest(b: Break, from: Vector3, most: number): { string }
	local kind = Config.Breaks[b.Kind].Gives
	if b.Kind == "Tree" then
		topple(b, from)
	else
		show(b, false)
		all("Broke", { Kind = b.Kind, Pos = b.Pos + Vector3.new(0, 2, 0) })
	end
	return table.create(math.min(most, b.Count), kind)
end

local function fell(b: Break, player: Player)
	local root = Run.Root(player)
	local dir = topple(b, root and root.Position)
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
	b.Health -= Config.ToolPower[def.ToolTier] * (if Run.Perks.Tools then 1.35 else 1) * (Run.Class(player).Tools or 1) -- (v178: Dr. Mei makes the tools better)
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
		return { Item = Config.SackPictures[tier], Name = `Sack for {Config.Sacks[tier]}`, Title = "BIGGER SACK!" }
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

Gather.Card = gearCard

-- v180: a gun for the bar. Full bar: the gun in your hand (or the last one) makes room
local function equipGun(player: Player, def: any): (boolean, string?, string?)
	local data = DataService.GetData(player)
	if not data then
		return false
	end
	local own = data.Weapons[def.Id]
	if own and (own.Tier or 1) >= def.Tier then
		return false, nil, "You have it! Give it to a friend!"
	elseif own then
		local old = `Gun:{def.Id}:{own.Tier or 1}`
		own.Tier = def.Tier
		DataService.Replicate(player, "Weapons")
		return true, old
	end
	local slots = {}
	for i = 1, 5 do
		slots[i] = data.Hotbar[i] or ""
	end
	local at, out = table.find(slots, ""), nil
	if not at then
		local hand = WeaponService.GetEquipped(player)
		at = hand and Weapons.List[hand] and not Weapons.List[hand].Tool and table.find(slots, hand)
		for i = 5, 1, -1 do
			local w = Weapons.List[slots[i]]
			if not at and w and not w.Tool then
				at = i
			end
		end
		if not at then
			return false, nil, "Your bar is full!"
		end
		local old = slots[at]
		out = `Gun:{old}:{(data.Weapons[old] or {}).Tier or 1}`
		data.Weapons[old] = nil
	end
	data.Weapons[def.Id] = { Tier = def.Tier }
	slots[at :: number] = def.Id
	DataService.Replicate(player, "Weapons")
	WeaponService.SetHotbar(player, slots)
	return true, out
end

-- v180: put on a piece of gear from the ground. Returns done?, what falls out for it, and why not
function Gather.Equip(player: Player, kind: string): (boolean, string?, string?)
	local def = RunGear.Def(kind)
	if not def then
		return false
	elseif def.Gear == "Kit" then
		local data = DataService.GetData(player)
		local n = data and math.min(def.N, Consumables[def.Id].MaxStack - (data.Consumables[def.Id] or 0)) or 0
		if n <= 0 then
			return false, nil, "You can't carry more! Give it to a friend!"
		end
		require(Services.ItemService).GiveConsumable(player, def.Id, n)
		return true, if n < def.N then `Kit:{def.Id}:{def.N - n}` else nil
	elseif def.Gear == "Gun" then
		return equipGun(player, def)
	end
	local old = Gather.Tier(player, def.Gear)
	if old >= def.Tier then
		return false, nil, if old == def.Tier then "You have one! Give it to a friend!" else "Yours is better! Give it to a friend!"
	end
	Gather.Give(player, def.Gear, def.Tier, true)
	return true, if old > 0 then `{def.Gear}:{old}` else nil
end

-- helpers for the bar (bench, trader, start kit): what doesn't fit falls down in front of you, nothing is ever lost
function Gather.GiveKit(player: Player, id: string, n: number)
	local ok, rest = Gather.Equip(player, `Kit:{id}:{n}`)
	if not ok then
		rest = `Kit:{id}:{n}`
	end
	local root = Run.Root(player)
	if rest and root then
		Loose.Burst(rest, 1, root.Position + root.CFrame.LookVector * 3, 0.5)
	end
end

-- the kind of a better piece of gear for the team (bosses, raids): one step over what somebody still has, never the
-- same twice in `taken`. top = the best tier it may be
function Gather.Upgrade(top: number, taken: { [string]: boolean }): string?
	local list = {}
	for what, field in FIELD do
		local low = math.huge
		for _, p in Run.Alive() do
			low = math.min(low, Run.P(p)[field])
		end
		local tier = low + 1
		if low < math.huge and tier <= Gather.Max[what] and tier <= top and (what ~= "Light" or low > 0) and not taken[what] then
			table.insert(list, { What = what, Tier = tier, Part = low / Gather.Max[what] + rng:NextNumber(0, 0.4) })
		end
	end
	table.sort(list, function(a, b)
		return a.Part < b.Part
	end)
	if not list[1] then
		return nil
	end
	taken[list[1].What] = true
	return `{list[1].What}:{list[1].Tier}`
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
		p.Battery = math.max(0, p.Battery - 100 / Config.Lights[p.Light].Seconds * dt * (if Run.Perks.Light then 0.55 else 1) * (Run.Class(player).Light or 1))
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

-- (chests: Survival/Chests, which fills this in)
Gather.AddChest = nil :: any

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
		Gather.AddChest(folder, CFrame.new(p) * CFrame.Angles(0, rng:NextInteger(0, 3) * math.pi / 2, 0))
	end
	for _, l in map.Landmarks do
		if l.Small then
			Gather.AddChest(folder, l.Small)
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
Gather.Swing = onSwing

return Gather
