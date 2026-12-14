-- WorldBuilder (edit-time): dresses the generated terrain.
--   require(game.ServerStorage.Build.WorldBuilder).BuildAsync()
-- Creates Workspace.World with Outpost, Landmarks, Vegetation, FieldLogs, Nodes, Nests.
-- Deterministic (seeded), so rebuilding gives the same world.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage.Shared
local Biomes = require(Shared.Config.Biomes).List
local Landmarks = require(Shared.Config.Landmarks)
local FieldLogs = require(Shared.Config.FieldLogs)
local WorldConfig = require(Shared.Config.World)
local WorldShape = require(Shared.Modules.WorldShape)

local Kit = require(script.Parent.Kit)
local Flora = require(script.Parent.Flora)
local OutpostBuilder = require(script.Parent.OutpostBuilder)
local CampBuilder = require(script.Parent.CampBuilder)
local LandmarkBuilder = require(script.Parent.LandmarkBuilder)
local NodeBuilder = require(script.Parent.NodeBuilder)
local FantasyObjects = require(script.Parent.Voxel.FantasyObjects)
local MagmaProps = require(script.Parent.Voxel.MagmaProps)
local Part = Kit.Part

local WorldBuilder = {}

local function progress(step: string)
	ServerStorage:SetAttribute("WorldBuildStep", step)
end

-- Keep props away from landmarks so they stay readable.
local function nearLandmark(x: number, z: number, radius: number): boolean
	for _, l in Landmarks do
		if (l.Pos - Vector2.new(x, z)).Magnitude < radius then
			return true
		end
	end
	return false
end

local Network = require(script.Parent.Voxel.Network)

local function clear(x: number, z: number): boolean
	local o = WorldConfig.Outpost
	local nearOutpost = x > o.Min.X - 45 and x < o.Max.X + 45 and z > o.Min.Y - 45 and z < o.Max.Y + 45
	-- (v123: nothing on the car roads either)
	return not nearOutpost and not nearLandmark(x, z, 40) and not CampBuilder.Near(x, z, 6) and Network.RoadDist(x, z) > Network.RoadHalf + 5
end

-- Spread `total` nodes over biomes in proportion to their Richness, as a repeating list.
local function richnessList(total: number): { string }
	local weights, sum = {}, 0
	for name, def in Biomes do
		if def.Richness then
			weights[name] = def.Richness
			sum += def.Richness
		end
	end
	local list = {}
	for name, w in weights do
		for _ = 1, math.max(1, math.floor(total * w / sum + 0.5)) do
			table.insert(list, name)
		end
	end
	table.sort(list) -- deterministic order, then interleave
	local rng = Random.new(99)
	for i = #list, 2, -1 do
		local j = rng:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
	return list
end

-- Vegetation ----------------------------------------------------------------------------

-- { builder, count, footprint radius }. Big things first so they get room; every prop keeps
-- its footprint clear of every other prop (Kit.SpacedSpot), so nothing grows into anything.
-- v121: Fernwood is dressed by Build.Voxel.Scatter with the Blender kit instead (see buildVegetation).
local VEGETATION = {
	-- (v123: Magma's big trees are block trees now - Build.Voxel.BlockTrees; v124: Riverbend is
	-- Shipwreck Bay, dressed by Build.Voxel.Scatter.Pirate with its own Blender kit)
	-- v122: TarPits (Candy Land), Redstone (Toy Box) and Mirelight (Ice Age) are dressed by
	-- Build.Voxel.Scatter with their own Blender kits (no old Flora there any more).
	-- v133: the Magma Fields are dressed in studded blocks too (Build.Voxel.MagmaProps)
	Cinder = {
		{ MagmaProps.Basalt, 42, 6.5 }, { MagmaProps.MagmaRock, 40, 5 }, { MagmaProps.Vent, 22, 5 }, { MagmaProps.Obsidian, 46, 4 },
		{ MagmaProps.Skull, 12, 4.5 }, { MagmaProps.FireFlowers, 70, 2.6 },
	},
	Fracture = { { Flora.FloatingRock, 12, 6 }, { Flora.Crystal, 45, 3.5 } },
	Outpost = {},
}
local VEG_ORDER = { "Cinder", "Fracture" }

-- Lily pads float on open water (river delta + swamp).
local function lilyPads(rng: Random, parent: Instance, biome: string, count: number)
	local def = Biomes[biome]
	for i = 1, count do
		for _ = 1, 40 do
			local a = rng:NextNumber(0, math.pi * 2)
			local r = def.Radius * 1.1 * math.sqrt(rng:NextNumber())
			local x, z = def.Center.X + math.cos(a) * r, def.Center.Y + math.sin(a) * r
			if WorldShape.BiomeAt(x, z) == biome and clear(x, z) and Kit.IsFree(x, z, 5) then
				local h = WorldShape.Height(x, z)
				local water = WorldShape.WaterLevel(x, z, h)
				if water and water - h > 0.8 then
					Kit.Reserve(x, z, 5)
					Flora.LilyPads(parent, Vector3.new(x, water, z), rng)
					break
				end
			end
		end
		if i % 20 == 0 then
			task.wait()
		end
	end
end

-- v105 gap filler: the scatter above samples a circle around each biome's centre, which leaves the
-- irregular outer parts of a biome bare. This walks the WHOLE map on a grid and, wherever a patch is
-- still empty, plants something that belongs to that biome (weighted pick, same spacing rules).
local function redBoulder(parent: Instance, ground: Vector3, rng: Random)
	Flora.Boulder(parent, ground, rng, Color3.fromRGB(212, 106, 62), Enum.Material.Sandstone)
end
local FILLER = { -- { builder, weight, footprint }
	-- v106: weighted toward light props (rocks, cycads, ferns ~5-12 parts) over heavy trees
	-- (canopy ~55, cypress ~41, tree fern ~22 parts) to keep the part count down.
	Cinder = { { MagmaProps.Basalt, 1, 6 }, { MagmaProps.MagmaRock, 3, 5 }, { MagmaProps.Obsidian, 3, 4 }, { MagmaProps.Vent, 1, 5 }, { MagmaProps.FireFlowers, 3, 2.6 } },
	Fracture = { { Flora.Crystal, 3, 3.5 }, { Flora.FloatingRock, 1, 6 } },
}
local FILL_STEP = 34 -- grid spacing (studs)
local FILL_EMPTY = 16 -- a patch counts as empty if nothing is reserved within this many studs

local function fillGaps(parent: Instance, rng: Random): number
	local folders = {}
	local totals = {}
	for biome, list in FILLER do
		local w = 0
		for _, e in list do
			w += e[2]
		end
		totals[biome] = w
	end
	local placed = 0
	local H = WorldShape.Half
	local row = 0
	for gx = -H, H, FILL_STEP do
		row += 1
		for gz = -H, H, FILL_STEP do
			local x = gx + rng:NextNumber(-FILL_STEP * 0.4, FILL_STEP * 0.4)
			local z = gz + rng:NextNumber(-FILL_STEP * 0.4, FILL_STEP * 0.4)
			local biome = WorldShape.BiomeAt(x, z)
			local list = biome and FILLER[biome]
			if list and Kit.IsFree(x, z, FILL_EMPTY) and Kit.Buildable(x, z) and clear(x, z) then
				local pick = rng:NextNumber(0, totals[biome])
				local entry = list[#list]
				for _, e in list do
					pick -= e[2]
					if pick <= 0 then
						entry = e
						break
					end
				end
				Kit.Reserve(x, z, entry[3])
				local folder = folders[biome]
				if not folder then
					folder = Kit.Folder(biome, parent)
					folders[biome] = folder
				end
				entry[1](folder, Kit.Ground(x, z), rng)
				placed += 1
			end
		end
		if row % 2 == 0 then
			task.wait()
		end
	end
	return placed
end

local function buildVegetation(world: Instance)
	local folder = Kit.Folder("Vegetation", world)
	local rng = Random.new(777)
	-- v121: blocky biomes first (their Blender kits), then the not-yet-converted ones with Flora
	local Scatter = require(script.Parent.Voxel.Scatter)
	-- v123: the big trees of every biome first (procedural block trees, each one different), so the
	-- kit scatter below fills in around them
	local forest = require(script.Parent.Voxel.BlockTrees).Forest(folder)
	local counts = {}
	for b, n in forest do
		table.insert(counts, `{b}={n}`)
	end
	table.sort(counts)
	folder:SetAttribute("BlockTrees", table.concat(counts, " "))
	-- v133: a light scatter of the same trees along the valley walls' lower terraces
	folder:SetAttribute("LedgeTrees", require(script.Parent.Voxel.Ledges).Build(folder))
	-- v134: each biome's own things on the mountains: kit props on the terraces, vines / icicles /
	-- icing drips / bunting / lava falls hanging off the cliff lips, waterfalls, smoking Magma peaks
	local mountains = require(script.Parent.Voxel.Mountains).Build(folder)
	folder:SetAttribute("MountainProps", mountains.props)
	folder:SetAttribute("MountainHangs", mountains.hangs)
	-- v123: each biome's own effect spots (spore pods, leaping fish, cupcakes, cannons, frost vents,
	-- lava spouts), in the space the trees left
	folder:SetAttribute("BiomeFx", require(script.Parent.Voxel.BiomeFx).Build(folder))
	local scatter = Scatter.Fernwood(folder)
	folder:SetAttribute("FernwoodProps", scatter.props)
	folder:SetAttribute("CandyProps", Scatter.Candy(folder).props)
	folder:SetAttribute("ToyProps", Scatter.Toy(folder).props)
	folder:SetAttribute("IceProps", Scatter.Ice(folder).props)
	local pirate = Scatter.Pirate(folder)
	folder:SetAttribute("PirateProps", pirate.props)
	folder:SetAttribute("PirateTorches", pirate.torches)
	for _, biome in VEG_ORDER do
		local list = VEGETATION[biome]
		local def = Biomes[biome]
		local biomeFolder = Kit.Folder(biome, folder)
		for _, entry in list do
			local builder, count, footprint = entry[1], entry[2], entry[3]
			for i = 1, count do
				local spot = Kit.SpacedSpot(rng, biome, def.Center, def.Radius * 1.25, footprint, clear)
				if spot then
					local ground = Kit.Ground(spot.X, spot.Y)
					if builder == Flora.Boulder then
						local color = if biome == "Redstone" then Color3.fromRGB(212, 106, 62) else nil
						Flora.Boulder(biomeFolder, ground, rng, color, if biome == "Redstone" then Enum.Material.Sandstone else nil)
					else
						builder(biomeFolder, ground, rng)
					end
				end
				if i % 25 == 0 then
					task.wait()
				end
			end
		end
	end
	folder:SetAttribute("GapFill", fillGaps(Kit.Folder("Filler", folder), Random.new(31337)))
	-- (v124: no lily pads or reeds in Shipwreck Bay any more; the reeds stay on Magma / Fracture banks)
	_ = lilyPads
	-- River reeds on the low bank ledges (v121: the river is ~13 studs wide each side; Fernwood
	-- banks are dressed by its own kit)
	for _ = 1, 140 do
		local z = rng:NextNumber(-1000, 1000)
		local side = if rng:NextNumber() > 0.5 then 1 else -1
		local x = WorldShape.RiverX(z) + side * rng:NextNumber(15, 24)
		local cell = WorldShape.CellAt(x, z)
		if cell.Kind == "bank" and (cell.Biome == "Cinder" or cell.Biome == "Fracture") and Kit.IsFree(x, z, 2.5) then
			Kit.Reserve(x, z, 2.5)
			Flora.Reeds(folder, Kit.Ground(x, z), rng)
		end
	end
end

-- Collectibles ----------------------------------------------------------------------------

local ORANGE = Color3.fromRGB(255, 122, 26)

local function prompt(parent: Instance, action: string, object: string, hold: number, distance: number?)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold
	p.MaxActivationDistance = distance or 10
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

local function fieldLogRecorder(parent: Instance, ground: Vector3, id: string, rng: Random)
	local m = Kit.Model(id, parent)
	local theme = FantasyObjects.Theme(WorldShape.BiomeAt(ground.X, ground.Z))
	if theme then
		-- v122: a block recorder in the fantasy biome's colours
		local body = FantasyObjects.Recorder(m, CFrame.new(ground + Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), theme)
		m.PrimaryPart = body
		m:SetAttribute("LogId", id)
		CollectionService:AddTag(m, "FieldLog")
		prompt(body, "Listen", "Field Log", 0.5)
		return
	end
	local cf = CFrame.new(ground + Vector3.new(0, 0.9, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), rng:NextNumber(-0.2, 0.2))
	local body = Part({ Name = "Recorder", Size = Vector3.new(2.2, 1.2, 1.4), CFrame = cf, Color = Color3.fromRGB(52, 58, 44), Material = Enum.Material.Metal, Parent = m })
	Part({ Name = "Stripe", Size = Vector3.new(2.25, 0.3, 1.45), CFrame = cf * CFrame.new(0, 0.2, 0), Color = ORANGE, Material = Enum.Material.SmoothPlastic, Parent = m })
	Part({ Name = "Antenna", Size = Vector3.new(0.12, 2.4, 0.12), CFrame = cf * CFrame.new(0.8, 1.6, 0) * CFrame.Angles(0, 0, -0.2), Color = Color3.fromRGB(150, 150, 150), Material = Enum.Material.Metal, Parent = m })
	local led = Part({ Name = "LED", Shape = Enum.PartType.Ball, Size = Vector3.new(0.4, 0.4, 0.4), CFrame = cf * CFrame.new(-0.7, 0.7, 0), Color = ORANGE, Material = Enum.Material.Neon, CanCollide = false, Parent = m })
	local l = Instance.new("PointLight")
	l.Color = ORANGE
	l.Range = 8
	l.Brightness = 1.5
	l.Parent = led
	m.PrimaryPart = body
	m:SetAttribute("LogId", id)
	CollectionService:AddTag(m, "FieldLog")
	prompt(body, "Listen", "Field Log", 0.5)
end

local function nest(parent: Instance, ground: Vector3, rng: Random, i: number, biome: string)
	local m = Kit.Model("Nest_" .. i, parent)
	local theme = FantasyObjects.Theme(biome)
	if theme then
		-- v122: a block nest (cookie / toy blocks / snow) with block eggs
		local base = FantasyObjects.Nest(m, ground, rng, theme, WorldConfig.Nests.EggsPerNest)
		m.PrimaryPart = base
		m:SetAttribute("Species", WorldConfig.Nests.Species[biome] or "Gallimimus")
		m:SetAttribute("Biome", biome)
		CollectionService:AddTag(m, "Nest")
		prompt(base, "Steal Egg", "Nest", 1.5, 10)
		return
	end
	for s = 1, 12 do
		local a = s / 12 * math.pi * 2
		Kit.Beam(ground + Vector3.new(math.cos(a) * 3.5, 0.4, math.sin(a) * 3.5), ground + Vector3.new(math.cos(a + 0.8) * 3.5, 0.9, math.sin(a + 0.8) * 3.5), 0.6, { Name = "Stick", Color = Color3.fromRGB(110, 84, 56), Material = Enum.Material.Wood, Parent = m })
	end
	local base = Part({ Name = "Base", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 7, 7), CFrame = CFrame.new(ground + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(120, 100, 70), Material = Enum.Material.Grass, Parent = m })
	for e = 1, WorldConfig.Nests.EggsPerNest do
		local a = e / WorldConfig.Nests.EggsPerNest * math.pi * 2
		local egg = Part({ Name = "Egg" .. e, Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.9, 1.4), CFrame = CFrame.new(ground + Vector3.new(math.cos(a) * 1.4, 1.2, math.sin(a) * 1.4)), Color = Color3.fromRGB(226, 220, 190), Material = Enum.Material.SmoothPlastic, Parent = m })
		CollectionService:AddTag(egg, "NestEgg")
	end
	m.PrimaryPart = base
	m:SetAttribute("Species", WorldConfig.Nests.Species[biome] or "Gallimimus")
	m:SetAttribute("Biome", biome)
	CollectionService:AddTag(m, "Nest")
	prompt(base, "Steal Egg", "Nest", 1.5, 10)
end

-- v122: in Candy Land the old methane vents are soda vents: a ring of candy blocks round a fizzy
-- pink hole. Same hazard (tag MethaneVent); the Soda attribute makes the clients draw a foam burst.
local function methaneVent(parent: Instance, ground: Vector3, rng: Random)
	local m = Kit.Model("SodaVent", parent)
	local ring = { Color3.fromRGB(246, 186, 208), Color3.fromRGB(176, 228, 206), Color3.fromRGB(250, 240, 226) }
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2 + rng:NextNumber(-0.1, 0.1)
		local h = 1 + (i % 2) * 0.6
		local b = Part({ Name = "CandyBlock", Size = Vector3.new(2, h, 2), CFrame = CFrame.new(ground + Vector3.new(math.cos(a) * 3.2, h / 2, math.sin(a) * 3.2)) * CFrame.Angles(0, -a, 0), Color = ring[i % 3 + 1], Material = Enum.Material.Plastic, Parent = m })
		b.TopSurface = Enum.SurfaceType.Studs
	end
	Part({ Name = "Fizz", Size = Vector3.new(4, 0.3, 4), CFrame = CFrame.new(ground + Vector3.new(0, 0.15, 0)), Color = Color3.fromRGB(214, 96, 140), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })
	for k = 1, 4 do
		Part({ Name = "Bubble", Size = Vector3.new(0.5, 0.5, 0.5), CFrame = CFrame.new(ground + Vector3.new(rng:NextNumber(-1.4, 1.4), 0.5, rng:NextNumber(-1.4, 1.4))), Color = Color3.fromRGB(255, 226, 236), Material = Enum.Material.Neon, CanCollide = false, Parent = m })
	end
	local vent = Part({ Name = "Vent", Size = Vector3.new(3, 1, 3), CFrame = CFrame.new(ground + Vector3.new(0, 0.5, 0)), Transparency = 1, CanCollide = false, Parent = m })
	vent:SetAttribute("Soda", true)
	CollectionService:AddTag(vent, "MethaneVent")
end

local function buildCollectibles(world: Instance)
	local rng = Random.new(31337)

	-- Field Logs: each log goes to a random dry spot in its biome.
	local logs = Kit.Folder("FieldLogs", world)
	-- Outpost logs sit at hand-picked spots so they never end up inside a wall.
	-- (v130 base: open paving / lawn spots, clear of the buildings and dressing)
	local outpostSpots = { Vector2.new(-40, 870), Vector2.new(48, 888), Vector2.new(-20, 975), Vector2.new(30, 975), Vector2.new(-40, 818) }
	local outpostIndex = 0
	for _, log in FieldLogs.Logs do
		local def = Biomes[log.Biome]
		local spot
		if log.Biome == "Outpost" then
			outpostIndex += 1
			spot = outpostSpots[outpostIndex]
		else
			spot = Kit.SpacedSpot(rng, log.Biome, def.Center, def.Radius, 4, clear)
		end
		if spot and log.Biome == "Outpost" then
			fieldLogRecorder(logs, Vector3.new(spot.X, WorldConfig.Base.FloorY, spot.Y), log.Id, rng)
		elseif spot then
			fieldLogRecorder(logs, Kit.Ground(spot.X, spot.Y), log.Id, rng)
		else
			warn("[WorldBuilder] no spot for log", log.Id)
		end
	end
	task.wait()

	-- Resource nodes, weighted toward higher-tier biomes.
	local nodes = Kit.Folder("Nodes", world)
	local amberBiomes = richnessList(WorldConfig.Amber.Count)
	for i = 1, #amberBiomes do
		local biome = amberBiomes[i]
		local spot = Kit.SpacedSpot(rng, biome, Biomes[biome].Center, Biomes[biome].Radius, 6, clear)
		if spot then
			NodeBuilder.Amber(nodes, Kit.Ground(spot.X, spot.Y), rng, i)
		end
	end
	local fossilBiomes = richnessList(WorldConfig.Fossil.Count)
	for i = 1, #fossilBiomes do
		local biome = fossilBiomes[i]
		local spot = Kit.SpacedSpot(rng, biome, Biomes[biome].Center, Biomes[biome].Radius, 6, clear)
		if spot then
			NodeBuilder.Fossil(nodes, Kit.Ground(spot.X, spot.Y), rng, i)
		end
	end
	task.wait()

	-- Nests
	local nests = Kit.Folder("Nests", world)
	local nestBiomes = { "Fernwood", "Riverbend", "TarPits", "Redstone", "Redstone", "Mirelight", "Cinder", "Fernwood", "Riverbend", "Redstone", "Mirelight", "TarPits" }
	for i = 1, WorldConfig.Nests.Count do
		local biome = nestBiomes[(i - 1) % #nestBiomes + 1]
		local spot = Kit.SpacedSpot(rng, biome, Biomes[biome].Center, Biomes[biome].Radius, 10, clear)
		if spot then
			nest(nests, Kit.Ground(spot.X, spot.Y), rng, i, biome)
		end
	end
	-- (nests are placed before the plants and reserve their space, so nothing grows in them)

	-- Methane vents in the Tar Pits
	local hazards = Kit.Folder("Hazards", world)
	for _ = 1, 10 do
		local spot = Kit.SpacedSpot(rng, "TarPits", Biomes.TarPits.Center, Biomes.TarPits.Radius, 6, clear)
		if spot then
			methaneVent(hazards, Kit.Ground(spot.X, spot.Y), rng)
		end
	end
	-- Magma Fields: glow lights over the lava (lake, rivers, pools) so it reads at night
	local function lavaGlow(name: string, x: number, z: number, range: number, brightness: number)
		local g = Kit.Ground(x, z)
		local glow = Part({ Name = name, Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(g + Vector3.new(0, 5, 0)), Transparency = 1, CanCollide = false, CanQuery = false, Parent = hazards })
		local l = Instance.new("PointLight")
		l.Color = Color3.fromRGB(255, 110, 30)
		l.Range = range
		l.Brightness = brightness
		l.Shadows = false
		l.Parent = glow
	end
	local c = Biomes.Cinder.Center
	lavaGlow("LakeGlow", c.X, c.Y, 60, 5)
	for _, a in WorldShape.MagmaRivers do
		for d = 70, 250, 45 do
			-- follow the river's bend (scan sideways for the lava)
			for off = -24, 24, 3 do
				local ang = a + off / d
				local x, z = c.X + math.cos(ang) * d, c.Y + math.sin(ang) * d
				if WorldShape.MagmaLava(x, z) > 0.5 then
					lavaGlow("LavaGlow", x, z, 34, 2.5)
					break
				end
			end
		end
	end
	for _, pool in WorldShape.MagmaPools do
		lavaGlow("PoolGlow", pool[1].X, pool[1].Y, 30, 2.5)
	end
	-- v121: the lava itself is Neon ground blocks (Build.Voxel.Ground). Embers rise off the lake.
	local lake = Part({ Name = "LavaLakeEmbers", Size = Vector3.new(70, 0.2, 70), CFrame = CFrame.new(c.X, WorldShape.MagmaLevel + 0.2, c.Y), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Parent = hazards })
	local embers = Instance.new("ParticleEmitter")
	embers.Name = "Embers"
	embers.Texture = require(Shared.Config.VfxTextures).Glow
	embers.Color = ColorSequence.new(Color3.fromRGB(255, 220, 140), Color3.fromRGB(255, 80, 20))
	embers.LightEmission = 1
	embers.Brightness = 3
	embers.LightInfluence = 0
	embers.Size = NumberSequence.new(0.5, 0)
	embers.Lifetime = NumberRange.new(2, 4)
	embers.Rate = 6
	embers.Speed = NumberRange.new(3, 8)
	embers.EmissionDirection = Enum.NormalId.Top
	embers.SpreadAngle = Vector2.new(25, 25)
	embers.Parent = lake
	-- keep lava clear of props
	Kit.Reserve(c.X, c.Y, 40)
	-- v133: the volcanoes: a glow over each lava crater, a slow plume of smoke and rising sparks
	for _, v in WorldShape.Volcanoes do
		local vc, R, top = v[1], v[2], v[3]
		local crater = (WorldShape.Level.Cinder or 26) + math.floor(top / WorldShape.VolcanoStep) * WorldShape.VolcanoStep - 4
		lavaGlow("CraterGlow", vc.X, vc.Y, 46, 3)
		local vent = Part({ Name = "VolcanoPlume", Size = Vector3.new(R * 0.3, 0.2, R * 0.3), CFrame = CFrame.new(vc.X, crater + 1, vc.Y), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Parent = hazards })
		local smoke = Instance.new("ParticleEmitter")
		smoke.Name = "Smoke"
		smoke.Texture = require(Shared.Config.VfxTextures).Smoke
		smoke.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		smoke.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		smoke.Color = ColorSequence.new(Color3.fromRGB(96, 84, 92), Color3.fromRGB(52, 46, 54))
		smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.7, 0.75), NumberSequenceKeypoint.new(1, 1) })
		smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 8), NumberSequenceKeypoint.new(1, 30) })
		smoke.Lifetime = NumberRange.new(8, 12)
		smoke.Rate = 2.5
		smoke.Speed = NumberRange.new(6, 10)
		smoke.SpreadAngle = Vector2.new(10, 10)
		smoke.Acceleration = Vector3.new(2, 0.5, 0) -- (drifts off with the wind)
		smoke.EmissionDirection = Enum.NormalId.Top
		smoke.Rotation = NumberRange.new(0, 360)
		smoke.RotSpeed = NumberRange.new(-10, 10)
		smoke.LightInfluence = 0.5
		smoke.Parent = vent
		local sparks = embers:Clone()
		sparks.Rate = 5
		sparks.Speed = NumberRange.new(6, 14)
		sparks.Parent = vent
	end
end

-- Reserve the spots that are built later or at runtime (geyser pads), so no prop lands there.
local function reserveFixedSpots()
	local Vehicles = require(Shared.Config.Vehicles)
	for _, u in Vehicles.SkyCourse.Updrafts do
		Kit.Reserve(u.Pos.X, u.Pos.Y, (u.Radius or 10) + 10)
	end
	require(script.Parent.FishingBuilder).Reserve()
	require(script.Parent.CaveBuilder).Reserve()
	-- v123: the giant gateways (and their giant props) at both ends of every border bridge
	for _, br in Network.Get().Bridges do
		local a, b = Vector2.new(br.A.Pos.X, br.A.Pos.Z), Vector2.new(br.B.Pos.X, br.B.Pos.Z)
		local d = (b - a).Unit
		Kit.Reserve(a.X - d.X * 8, a.Y - d.Y * 8, 34)
		Kit.Reserve(b.X + d.X * 8, b.Y + d.Y * 8, 34)
	end
end

function WorldBuilder.BuildAsync()
	local world = workspace:FindFirstChild("World") or Instance.new("Folder")
	world.Name = "World"
	world.Parent = workspace

	progress("Outpost")
	OutpostBuilder.Build(world)
	task.wait()
	progress("Camps")
	CampBuilder.Build(world)
	progress("Landmarks")
	LandmarkBuilder.Build(world)
	-- collectibles first (they matter for gameplay), then plants fill the space around them
	Kit.ResetSpacing()
	reserveFixedSpots()
	progress("Collectibles")
	buildCollectibles(world)
	progress("Vegetation")
	buildVegetation(world)
	progress("Fishing")
	require(script.Parent.FishingBuilder).Build(world)
	progress("Mines")
	require(script.Parent.CaveBuilder).Build(world)
	progress("Textures")
	local MaterialSkins = require(game:GetService("ReplicatedStorage").Shared.Modules.MaterialSkins)
	MaterialSkins.Apply()
	MaterialSkins.TintParts(world)
	progress("Polish")
	local Polish = require(script.Parent.Polish)
	Polish.RegisterGroups()
	-- (v133: the ground blocks too - props, paving and bridges sat flush with them - ground kept still)
	local land = workspace:FindFirstChild("Landscape")
	local fixes = Polish.FixZFighting(if land then { world, land } else { world }, if land then { land } else nil)
	local props = Polish.TagProps(world)
	world:SetAttribute("ZFixes", fixes)
	world:SetAttribute("Props", props)
	-- v145: one light per spot, every light and glow particle capped (no stacked white-outs)
	progress("Lights")
	local lights = require(script.Parent.LightBudget).Apply(if land then { world, land } else { world })
	world:SetAttribute("LightsMerged", lights.Merged)
	progress("Done")
end

-- Rebuild every amber deposit and fossil site in place with the current NodeBuilder look
-- (keeps their positions). Run from the Studio command bar after changing NodeBuilder.
function WorldBuilder.RebuildNodes()
	local world = workspace:FindFirstChild("World")
	local nodes = world and world:FindFirstChild("Nodes")
	if not nodes then
		return 0
	end
	local rng = Random.new(4242)
	local n = 0
	for _, m in nodes:GetChildren() do
		local kind = m:GetAttribute("NodeType")
		if m:IsA("Model") and (kind == "Amber" or kind == "Fossil") then
			local g = m:GetAttribute("Ground")
			if typeof(g) ~= "Vector3" then
				local p = m:GetPivot().Position
				g = Kit.Ground(p.X, p.Z)
			end
			local index = tonumber(string.match(m.Name, "_(%d+)$")) or n
			m:Destroy()
			if kind == "Amber" then
				NodeBuilder.Amber(nodes, g, rng, index)
			else
				NodeBuilder.Fossil(nodes, g, rng, index)
			end
			n += 1
		end
	end
	local MaterialSkins = require(game:GetService("ReplicatedStorage").Shared.Modules.MaterialSkins)
	MaterialSkins.TintParts(nodes)
	require(script.Parent.Polish).FinishWorld() -- (v145) no flicker / light stacks
	return n
end

return WorldBuilder