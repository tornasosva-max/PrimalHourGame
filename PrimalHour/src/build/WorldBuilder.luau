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

local function clear(x: number, z: number): boolean
	local o = WorldConfig.Outpost
	local nearOutpost = x > o.Min.X - 45 and x < o.Max.X + 45 and z > o.Min.Y - 45 and z < o.Max.Y + 45
	return not nearOutpost and not nearLandmark(x, z, 40) and not CampBuilder.Near(x, z, 6)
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

local VEGETATION = {
	Fernwood = { { Flora.CanopyTree, 150 }, { Flora.Araucaria, 70 }, { Flora.TreeFern, 90 }, { Flora.Cycad, 140 }, { Flora.Fern, 320 }, { Flora.Boulder, 40 }, { Flora.GrassTuft, 380 }, { Flora.Flowers, 90 } },
	Riverbend = { { Flora.CanopyTree, 40 }, { Flora.Araucaria, 15 }, { Flora.TreeFern, 30 }, { Flora.Reeds, 260 }, { Flora.Fern, 80 }, { Flora.Cycad, 40 }, { Flora.GrassTuft, 160 }, { Flora.Flowers, 40 } },
	TarPits = { { Flora.DeadTree, 90 }, { Flora.Bones, 25 }, { Flora.Boulder, 50 }, { Flora.Cycad, 30 } },
	Redstone = { { Flora.Boulder, 90 }, { Flora.DeadTree, 40 }, { Flora.Cycad, 30 } },
	Mirelight = { { Flora.Cypress, 150 }, { Flora.GlowFungus, 220 }, { Flora.Reeds, 120 }, { Flora.Fern, 60 } },
	Cinder = { { Flora.Obsidian, 110 }, { Flora.DeadTree, 50 }, { Flora.Boulder, 40 } },
	Fracture = { { Flora.Crystal, 45 } },
	Outpost = {},
}

local function buildVegetation(world: Instance)
	local folder = Kit.Folder("Vegetation", world)
	local rng = Random.new(777)
	for biome, list in VEGETATION do
		local def = Biomes[biome]
		local biomeFolder = Kit.Folder(biome, folder)
		for _, entry in list do
			local builder, count = entry[1], entry[2]
			for i = 1, count do
				local spot = Kit.RandomSpot(rng, biome, def.Center, def.Radius * 1.25, clear)
				if spot then
					local ground = Kit.Ground(spot.X, spot.Y)
					if builder == Flora.Boulder then
						local color = if biome == "Redstone" then Color3.fromRGB(176, 88, 56) elseif biome == "Cinder" then Color3.fromRGB(42, 38, 40) else nil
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
	-- River reeds along the banks everywhere
	for _ = 1, 140 do
		local z = rng:NextNumber(-1000, 1000)
		local side = if rng:NextNumber() > 0.5 then 1 else -1
		local x = WorldShape.RiverX(z) + side * rng:NextNumber(38, 52)
		if Kit.Buildable(x, z, 0.8) then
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

local function methaneVent(parent: Instance, ground: Vector3, rng: Random)
	local m = Kit.Model("MethaneVent", parent)
	for i = 1, 6 do
		local a = i / 6 * math.pi * 2
		Flora.Boulder(m, ground + Vector3.new(math.cos(a) * 3, 0, math.sin(a) * 3), rng, Color3.fromRGB(40, 36, 34), Enum.Material.Basalt).Size = Vector3.new(2.5, 2, 2.5)
	end
	local vent = Part({ Name = "Vent", Size = Vector3.new(3, 1, 3), CFrame = CFrame.new(ground + Vector3.new(0, 0.5, 0)), Transparency = 1, CanCollide = false, Parent = m })
	CollectionService:AddTag(vent, "MethaneVent")
end

local function buildCollectibles(world: Instance)
	local rng = Random.new(31337)

	-- Field Logs: each log goes to a random dry spot in its biome.
	local logs = Kit.Folder("FieldLogs", world)
	-- Outpost logs sit at hand-picked spots so they never end up inside a wall.
	local outpostSpots = { Vector2.new(-40, 870), Vector2.new(48, 888), Vector2.new(-20, 975), Vector2.new(30, 975), Vector2.new(-55, 820) }
	local outpostIndex = 0
	for _, log in FieldLogs.Logs do
		local def = Biomes[log.Biome]
		local spot
		if log.Biome == "Outpost" then
			outpostIndex += 1
			spot = outpostSpots[outpostIndex]
		else
			spot = Kit.RandomSpot(rng, log.Biome, def.Center, def.Radius, clear)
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
		local spot = Kit.RandomSpot(rng, biome, Biomes[biome].Center, Biomes[biome].Radius, clear)
		if spot then
			NodeBuilder.Amber(nodes, Kit.Ground(spot.X, spot.Y), rng, i)
		end
	end
	local fossilBiomes = richnessList(WorldConfig.Fossil.Count)
	for i = 1, #fossilBiomes do
		local biome = fossilBiomes[i]
		local spot = Kit.RandomSpot(rng, biome, Biomes[biome].Center, Biomes[biome].Radius, clear)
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
		local spot = Kit.RandomSpot(rng, biome, Biomes[biome].Center, Biomes[biome].Radius, clear)
		if spot then
			nest(nests, Kit.Ground(spot.X, spot.Y), rng, i, biome)
		end
	end
	-- keep the nests readable: no plants growing in or right beside them
	local veg = world:FindFirstChild("Vegetation")
	if veg then
		local plants = {}
		for _, v in veg:GetChildren() do
			if v:IsA("Model") then
				table.insert(plants, v)
			else
				for _, w in v:GetChildren() do
					if w:IsA("Model") then
						table.insert(plants, w)
					end
				end
			end
		end
		local centers = {}
		for _, n in nests:GetChildren() do
			table.insert(centers, n:GetPivot().Position)
		end
		for _, v in plants do
			local p = v:GetPivot().Position
			for _, c in centers do
				if Vector2.new(p.X - c.X, p.Z - c.Z).Magnitude < 10 then
					v:Destroy()
					break
				end
			end
		end
	end

	-- Methane vents in the Tar Pits
	local hazards = Kit.Folder("Hazards", world)
	for _ = 1, 10 do
		local spot = Kit.RandomSpot(rng, "TarPits", Biomes.TarPits.Center, Biomes.TarPits.Radius, clear)
		if spot then
			methaneVent(hazards, Kit.Ground(spot.X, spot.Y), rng)
		end
	end
	-- Glow along the lava rivers so they read at night
	local c = Biomes.Cinder.Center
	for _, a in { 0.6, 2.4, 4.3 } do
		for d = 70, 290, 40 do
			local x, z = c.X + math.cos(a) * d, c.Y + math.sin(a) * d
			local g = Kit.Ground(x, z)
			local glow = Part({ Name = "LavaGlow", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(g + Vector3.new(0, 3, 0)), Transparency = 1, CanCollide = false, CanQuery = false, Parent = hazards })
			local l = Instance.new("PointLight")
			l.Color = Color3.fromRGB(255, 110, 30)
			l.Range = 40
			l.Brightness = 3
			l.Parent = glow
		end
	end
	local crater = Kit.Ground(c.X, c.Y)
	local craterGlow = Part({ Name = "CraterGlow", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(crater + Vector3.new(0, 10, 0)), Transparency = 1, CanCollide = false, CanQuery = false, Parent = hazards })
	local cl = Instance.new("PointLight")
	cl.Color = Color3.fromRGB(255, 100, 20)
	cl.Range = 60
	cl.Brightness = 6
	cl.Parent = craterGlow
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
	progress("Vegetation")
	buildVegetation(world)
	progress("Collectibles")
	buildCollectibles(world)
	progress("Textures")
	local MaterialSkins = require(game:GetService("ReplicatedStorage").Shared.Modules.MaterialSkins)
	MaterialSkins.Apply()
	MaterialSkins.TintParts(world)
	progress("Polish")
	local Polish = require(script.Parent.Polish)
	Polish.RegisterGroups()
	local fixes = Polish.FixZFighting(world)
	local props = Polish.TagProps(world)
	world:SetAttribute("ZFixes", fixes)
	world:SetAttribute("Props", props)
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
	return n
end

return WorldBuilder