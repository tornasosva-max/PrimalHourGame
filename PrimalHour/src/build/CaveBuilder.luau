-- CaveBuilder (v113, edit-time): the Deep Mines, a big maze carved into the south mountain of the
-- Magma Fields (Config.Mining.Cave).
--
--   CaveBuilder.Carve()        terrain: fills the mountain solid, carves the maze, the chambers and
--                              the ramp down from the Magma Fields. Run after TerrainBuilder.
--   CaveBuilder.Build(world)   parts: ore veins (tag "OreNode"), crystals, lanterns, timber, the
--                              Pickaxe Stand (tag "PickaxeStand") and the cave-dino spawn points.
--   CaveBuilder.BuildAll()     both.
--
-- The maze is a seeded recursive-backtracker grid with a few loops braided in and big domed
-- chambers. Ore rarity follows the walking distance from the entrance (Mining.DepthBands).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Mining = require(Shared.Config.Mining)
local WorldShape = require(Shared.Modules.WorldShape)
local ItemModels = require(Shared.Modules.ItemModels)
local Kit = require(script.Parent.Kit)

local CaveBuilder = {}

local C = Mining.Cave
local COLS = math.floor((C.Max.X - C.Min.X) / C.Cell)
local ROWS = math.floor((C.Max.Y - C.Min.Y) / C.Cell)
local W, H = C.Width, C.Height

local Air = Enum.Material.Air
local WALL = Enum.Material.Limestone
local FLOOR = Enum.Material.Cobblestone
local VEIN = Enum.Material.Glacier

local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local WOOD = Color3.fromRGB(105, 72, 45)
local WOOD_DARK = Color3.fromRGB(70, 48, 32)
local IRON = Color3.fromRGB(70, 72, 78)
local LAMP = Color3.fromRGB(255, 180, 90)

-- Maze ------------------------------------------------------------------------------------------------

local function cellKey(i: number, j: number): number
	return j * 100 + i
end
local function edgeKey(a: number, b: number): number
	if a > b then
		a, b = b, a
	end
	return a * 10000 + b
end
local function cellPos(i: number, j: number): Vector3
	return Vector3.new(C.Min.X + (i - 0.5) * C.Cell, C.Floor, C.Max.Y - (j - 0.5) * C.Cell)
end
local DIRS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

local entranceI = math.floor((C.Entrance.X - C.Min.X) / C.Cell) + 1

-- Returns { Edges = set, Depth = {[key]=0..1}, Chambers = { {i, j, center, radius, deepest} } }
local mazeCache = nil
function CaveBuilder.Maze()
	if mazeCache then
		return mazeCache
	end
	local rng = Random.new(C.Seed)
	local edges: { [number]: boolean } = {}
	local visited = {}
	local stack = { { entranceI, 1 } }
	visited[cellKey(entranceI, 1)] = true
	local lastDir = nil
	while #stack > 0 do
		local top = stack[#stack]
		local options = {}
		for d, v in DIRS do
			local ni, nj = top[1] + v[1], top[2] + v[2]
			if ni >= 1 and ni <= COLS and nj >= 1 and nj <= ROWS and not visited[cellKey(ni, nj)] then
				table.insert(options, d)
				-- longer straight runs read better as tunnels
				if d == lastDir then
					table.insert(options, d)
				end
			end
		end
		if #options == 0 then
			table.remove(stack)
			lastDir = nil
		else
			local d = options[rng:NextInteger(1, #options)]
			local ni, nj = top[1] + DIRS[d][1], top[2] + DIRS[d][2]
			edges[edgeKey(cellKey(top[1], top[2]), cellKey(ni, nj))] = true
			visited[cellKey(ni, nj)] = true
			table.insert(stack, { ni, nj })
			lastDir = d
		end
	end
	local function degree(i, j)
		local n = 0
		for _, v in DIRS do
			if edges[edgeKey(cellKey(i, j), cellKey(i + v[1], j + v[2]))] then
				n += 1
			end
		end
		return n
	end
	-- braid: open up some dead ends into loops (a maze you can get lost in, not a single path)
	for j = 1, ROWS do
		for i = 1, COLS do
			if degree(i, j) == 1 and rng:NextNumber() < 0.28 and not (i == entranceI and j == 1) then
				local options = {}
				for _, v in DIRS do
					local ni, nj = i + v[1], j + v[2]
					if ni >= 1 and ni <= COLS and nj >= 1 and nj <= ROWS and not edges[edgeKey(cellKey(i, j), cellKey(ni, nj))] then
						table.insert(options, { ni, nj })
					end
				end
				if #options > 0 then
					local n = options[rng:NextInteger(1, #options)]
					edges[edgeKey(cellKey(i, j), cellKey(n[1], n[2]))] = true
				end
			end
		end
	end
	local function bfs()
		local dist = { [cellKey(entranceI, 1)] = 0 }
		local queue = { { entranceI, 1 } }
		local head, maxD = 1, 1
		while head <= #queue do
			local c = queue[head]
			head += 1
			local d0 = dist[cellKey(c[1], c[2])]
			for _, v in DIRS do
				local ni, nj = c[1] + v[1], c[2] + v[2]
				local k = cellKey(ni, nj)
				if dist[k] == nil and edges[edgeKey(cellKey(c[1], c[2]), k)] then
					dist[k] = d0 + 1
					maxD = math.max(maxD, d0 + 1)
					table.insert(queue, { ni, nj })
				end
			end
		end
		return dist, maxD
	end
	local dist, maxD = bfs()
	-- chambers: 2x2 blocks of cells opened into a domed hall at set depths
	local chambers = {}
	local taken = {}
	for n, target in { 0.32, 0.55, 0.72, 0.86, 1.0 } do
		local best, bestScore = nil, math.huge
		for j = 1, ROWS - 1 do
			for i = 1, COLS - 1 do
				local free = true
				for _, o in { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } do
					if taken[cellKey(i + o[1], j + o[2])] then
						free = false
					end
				end
				-- keep chambers apart
				for _, ch in chambers do
					if math.abs(ch.I - i) < 4 and math.abs(ch.J - j) < 4 then
						free = false
					end
				end
				if free and j > 1 then
					local f = (dist[cellKey(i, j)] or 0) / maxD
					local score = math.abs(f - target) + rng:NextNumber() * 0.03
					if score < bestScore then
						best, bestScore = { i, j }, score
					end
				end
			end
		end
		if best then
			local i, j = best[1], best[2]
			for _, o in { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } do
				taken[cellKey(i + o[1], j + o[2])] = true
			end
			edges[edgeKey(cellKey(i, j), cellKey(i + 1, j))] = true
			edges[edgeKey(cellKey(i, j + 1), cellKey(i + 1, j + 1))] = true
			edges[edgeKey(cellKey(i, j), cellKey(i, j + 1))] = true
			edges[edgeKey(cellKey(i + 1, j), cellKey(i + 1, j + 1))] = true
			local center = (cellPos(i, j) + cellPos(i + 1, j + 1)) / 2
			table.insert(chambers, { I = i, J = j, Center = center, Radius = if n == 5 then 36 else 28 + rng:NextNumber() * 4, Deepest = n == 5, Index = n })
		end
	end
	dist, maxD = bfs()
	-- depth = rank by walking distance (0 = nearest the entrance, 1 = the furthest cell), so each
	-- band of Mining.DepthBands covers that share of the maze
	local order = {}
	for k in dist do
		table.insert(order, k)
	end
	table.sort(order, function(a, b)
		if dist[a] ~= dist[b] then
			return dist[a] < dist[b]
		end
		return a < b
	end)
	local depth = {}
	for rank, k in order do
		depth[k] = (rank - 1) / math.max(1, #order - 1)
	end
	local chamberOf = {}
	for _, ch in chambers do
		for _, o in { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } do
			chamberOf[cellKey(ch.I + o[1], ch.J + o[2])] = ch
		end
	end
	mazeCache = { Edges = edges, Depth = depth, Chambers = chambers, ChamberOf = chamberOf }
	return mazeCache
end

local function isOpen(i, j, ni, nj): boolean
	return CaveBuilder.Maze().Edges[edgeKey(cellKey(i, j), cellKey(ni, nj))] == true
end

-- Ramp from the Magma Fields down to the entrance cell -------------------------------------------------

local RAMP_TOP = Vector3.new(C.Entrance.X, 0, C.Entrance.Z)
local RAMP_BOTTOM_Z = C.Max.Y - 12
local function rampPoint(t: number): Vector3
	local z = RAMP_TOP.Z + (RAMP_BOTTOM_Z - RAMP_TOP.Z) * t
	local x = C.Entrance.X + math.sin(t * math.pi) * 9
	local top = C.Entrance.Y + 0.5
	local y = top + (C.Floor - top) * (t * t * (3 - 2 * t))
	return Vector3.new(x, y, z)
end

-- Where the ramp goes under the rock (the mine mouth)
local function mouthT(): number
	for t = 0, 1, 0.01 do
		local p = rampPoint(t)
		if WorldShape.Height(p.X, p.Z) > p.Y + H - 1 then
			return t
		end
	end
	return 0.5
end

-- Terrain ---------------------------------------------------------------------------------------------

function CaveBuilder.ApplyColors()
	local terrain = workspace.Terrain
	terrain:SetMaterialColor(WALL, Color3.fromRGB(64, 58, 70))
	terrain:SetMaterialColor(FLOOR, Color3.fromRGB(84, 76, 78))
	terrain:SetMaterialColor(VEIN, Color3.fromRGB(110, 70, 170))
end

function CaveBuilder.Carve()
	local terrain = workspace.Terrain
	CaveBuilder.ApplyColors()
	local maze = CaveBuilder.Maze()
	-- 1. the mountain is a hollow shell in the voxel build: fill it solid under the whole mine area
	local x0, x1 = C.Min.X - 32, C.Max.X + 32
	local z0, z1 = C.Min.Y - 40, C.Entrance.Z + 16
	local S = 8
	for x = x0, x1, S do
		for z = z0, z1, S do
			local h = math.min(WorldShape.Height(x, z), WorldShape.Height(x + S, z), WorldShape.Height(x, z + S), WorldShape.Height(x + S, z + S))
			local top = math.min(h - 4, 150)
			local bottom = C.Floor - 24
			if top > bottom then
				terrain:FillBlock(CFrame.new(x + S / 2, (top + bottom) / 2, z + S / 2), Vector3.new(S, top - bottom, S), WALL)
			end
		end
		task.wait()
	end
	-- 2. corridors: every cell, and every open passage between two cells
	local rng = Random.new(C.Seed + 1)
	for j = 1, ROWS do
		for i = 1, COLS do
			local p = cellPos(i, j)
			terrain:FillBlock(CFrame.new(p + Vector3.new(0, H / 2, 0)), Vector3.new(W, H, W), Air)
			for _, v in { { 1, 0 }, { 0, 1 } } do
				if isOpen(i, j, i + v[1], j + v[2]) then
					local q = cellPos(i + v[1], j + v[2])
					local mid = (p + q) / 2 + Vector3.new(0, H / 2, 0)
					local size = if v[1] ~= 0 then Vector3.new(C.Cell + W, H, W) else Vector3.new(W, H, C.Cell + W)
					terrain:FillBlock(CFrame.new(mid), size, Air)
					-- round the tunnel out a little
					terrain:FillBall(mid + Vector3.new(rng:NextNumber(-2, 2), H * 0.2, rng:NextNumber(-2, 2)), W * 0.62, Air)
				end
			end
			-- lumpy ceilings
			terrain:FillBall(p + Vector3.new(rng:NextNumber(-3, 3), H * 0.55 + rng:NextNumber(-1, 3), rng:NextNumber(-3, 3)), W * 0.7, Air)
		end
		task.wait()
	end
	-- 3. domed chambers with a flat floor
	for _, ch in maze.Chambers do
		local r = ch.Radius
		terrain:FillBall(ch.Center + Vector3.new(0, r * 0.62, 0), r, Air)
		terrain:FillCylinder(CFrame.new(ch.Center - Vector3.new(0, 10, 0)), 20, r + 2, WALL)
		task.wait()
	end
	-- 4. the ramp down from the Magma Fields
	local steps = 60
	for s = 0, steps do
		local t = s / steps
		local p = rampPoint(t)
		local q = rampPoint(math.min(1, t + 1 / steps))
		local dir = Vector3.new(q.X - p.X, 0, q.Z - p.Z)
		local cf = CFrame.lookAt(p, p + (if dir.Magnitude > 0.01 then dir else Vector3.new(0, 0, -1)))
		terrain:FillBlock(cf * CFrame.new(0, H / 2 + 1, 0), Vector3.new(W + 2, H + 2, 6), Air)
		terrain:FillBlock(cf * CFrame.new(0, -2, 0), Vector3.new(W + 2, 4, 6), FLOOR)
	end
	-- a wide, tall mouth where the ramp goes into the cliff (reads as a cave from far away)
	local mt = mouthT()
	local mp = rampPoint(mt)
	for k = 0, 3 do
		local p = rampPoint(math.min(1, mt + k * 0.035))
		terrain:FillBall(p + Vector3.new(0, 12 - k * 1.5, -2), 13 - k * 1.5, Air)
	end
	terrain:FillBlock(CFrame.new(mp - Vector3.new(0, 2, 0)), Vector3.new(W + 8, 4, 16), FLOOR)
	task.wait()
	-- 5. floors, stalactites and crystal veins
	for j = 1, ROWS do
		for i = 1, COLS do
			local p = cellPos(i, j)
			terrain:FillBlock(CFrame.new(p - Vector3.new(0, 1.5, 0)), Vector3.new(W + 4, 3, W + 4), FLOOR)
			for _, v in { { 1, 0 }, { 0, 1 } } do
				if isOpen(i, j, i + v[1], j + v[2]) then
					local q = cellPos(i + v[1], j + v[2])
					local size = if v[1] ~= 0 then Vector3.new(C.Cell, 3, W + 4) else Vector3.new(W + 4, 3, C.Cell)
					terrain:FillBlock(CFrame.new((p + q) / 2 - Vector3.new(0, 1.5, 0)), size, FLOOR)
				end
			end
			local depth = maze.Depth[cellKey(i, j)] or 0
			-- stalactites hanging from the ceiling
			if rng:NextNumber() < 0.55 then
				local top = p + Vector3.new(rng:NextNumber(-5, 5), H + 1, rng:NextNumber(-5, 5))
				local len = rng:NextInteger(3, 5)
				for k = 0, len do
					terrain:FillBall(top - Vector3.new(0, k * 2, 0), 2.6 * (1 - k / (len + 1)) + 0.6, WALL)
				end
			end
			-- deep tunnels get glowing crystal veins in the walls
			if depth > 0.55 and rng:NextNumber() < 0.35 then
				local v = DIRS[rng:NextInteger(1, 4)]
				local wall = p + Vector3.new(v[1] * (W / 2 + 1.5), rng:NextNumber(4, H - 4), v[2] * (W / 2 + 1.5))
				terrain:FillBall(wall, 3.4, VEIN)
			end
		end
		task.wait()
	end
	-- chamber stalagmites round the edges
	for _, ch in maze.Chambers do
		for k = 1, 7 do
			local a = k / 7 * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
			local base = ch.Center + Vector3.new(math.cos(a), 0, math.sin(a)) * (ch.Radius - 6)
			local len = rng:NextInteger(3, 6)
			for s = 0, len do
				terrain:FillBall(base + Vector3.new(0, s * 2.2, 0), 3 * (1 - s / (len + 1)) + 0.5, WALL)
			end
		end
	end
end

-- Parts -----------------------------------------------------------------------------------------------

local function part(parent: Instance, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material, extra: { [string]: any }?): BasePart
	local props: { [string]: any } = { Name = "Part", CFrame = cf, Size = size, Color = color, Material = material, Parent = parent, CastShadow = size.Magnitude > 4 }
	for k, v in extra or {} do
		props[k] = v
	end
	return Kit.Part(props)
end

local function deco(parent: Instance, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material, extra: { [string]: any }?): BasePart
	local e = extra or {}
	e.CanCollide = false
	e.CanQuery = false
	e.CanTouch = false
	return part(parent, cf, size, color, material, e)
end

local function light(p: BasePart, range: number, brightness: number, color: Color3)
	local l = Instance.new("PointLight")
	l.Range = range
	l.Brightness = brightness
	l.Color = color
	l.Shadows = false
	l.Parent = p
	return l
end

local function bigSign(p: BasePart, face: Enum.NormalId, text: string, fg: Color3, bg: Color3, stroke: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.1
	gui.Parent = p
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = bg
	frame.Parent = gui
	local s = Instance.new("UIStroke")
	s.Thickness = 10
	s.Color = stroke
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = frame
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(0.04, 0.08)
	label.Size = UDim2.fromScale(0.92, 0.84)
	label.FontFace = FONT
	label.Text = text
	label.TextColor3 = fg
	label.TextScaled = true
	label.TextWrapped = true
	label.Parent = frame
	local ts = Instance.new("UIStroke")
	ts.Thickness = 5
	ts.Color = stroke
	ts.Parent = label
end

-- A pointed crystal standing on `base`, pointing along `dir`. Returns the body.
local function crystal(parent: Instance, base: Vector3, dir: Vector3, length: number, width: number, color: Color3, material: Enum.Material, spin: number, tag: string?): BasePart
	dir = dir.Unit
	local right = dir:Cross(Vector3.new(0.3, 0, 1).Unit)
	if right.Magnitude < 0.1 then
		right = dir:Cross(Vector3.xAxis)
	end
	right = right.Unit
	local back = right:Cross(dir).Unit
	local frame = CFrame.fromMatrix(base, right, dir, back) * CFrame.Angles(0, spin, 0)
	local body = deco(parent, frame * CFrame.new(0, length * 0.36, 0), Vector3.new(width, length * 0.72, width), color, material, { Reflectance = if material == Enum.Material.Glass then 0.15 else 0 })
	-- two wedges back to back make the pointed tip
	local tipH = length * 0.32
	local tipCf = frame * CFrame.new(0, length * 0.72 + tipH / 2 - 0.02, 0)
	local t1 = deco(parent, tipCf * CFrame.new(0, 0, -width / 4), Vector3.new(width, tipH, width / 2), color, material, { ClassName = "WedgePart" })
	local t2 = deco(parent, tipCf * CFrame.new(0, 0, width / 4) * CFrame.Angles(0, math.pi, 0), Vector3.new(width, tipH, width / 2), color, material, { ClassName = "WedgePart" })
	if tag then
		for _, p in { body, t1, t2 } do
			CollectionService:AddTag(p, tag)
		end
	end
	return body
end

-- Ore veins ---------------------------------------------------------------------------------------------

local function oreNode(parent: Instance, oreId: string, ground: Vector3, normal: Vector3, rng: Random, index: number)
	local ore = Mining.Ores[oreId]
	local tier = table.find(Mining.OreOrder, oreId) or 1
	local m = Kit.Model(`Ore_{oreId}_{index}`, parent)
	m:SetAttribute("NodeType", "Ore")
	m:SetAttribute("OreId", oreId)
	m:SetAttribute("Tier", tier)
	m:SetAttribute("Ground", ground)
	local flat = Vector3.new(normal.X, 0, normal.Z).Unit
	local F = CFrame.lookAt(ground, ground + flat) -- -Z points out of the wall into the tunnel
	local base = part(m, F * CFrame.new(0, 1.2, -1.5), Vector3.new(2, 2, 2), ore.Rock, Enum.Material.Slate, { Name = "Base", Transparency = 1, CanCollide = false, CanQuery = false })
	m.PrimaryPart = base
	-- the rock mound it grows out of, pushed into the wall
	for k = 1, 4 do
		local s = rng:NextNumber(2.6, 4.2) * (1 + tier * 0.06)
		part(m, F * CFrame.new(rng:NextNumber(-1.8, 1.8), s * 0.25, rng:NextNumber(0, 1.6)) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), rng:NextNumber(0, 6)), Vector3.new(s, s * 0.8, s), ore.Rock, Enum.Material.Slate, { Name = "Rock" })
	end
	local center = F * CFrame.new(0, 1.6, -0.4)
	local out = F.LookVector -- (out of the wall, into the tunnel)
	if oreId == "Ironstone" then
		-- rusty metal nuggets studding the rock
		for k = 1, 9 do
			local p = center * CFrame.new(rng:NextNumber(-2, 2), rng:NextNumber(-1, 1.6), rng:NextNumber(-0.8, 0.8))
			local s = rng:NextNumber(0.7, 1.4)
			local nug = deco(m, p * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0), Vector3.new(s, s * 0.8, s), if k % 3 == 0 then ore.Glow else ore.Color, if k % 3 == 0 then Enum.Material.Neon else Enum.Material.CorrodedMetal, { Name = "Nugget" })
			CollectionService:AddTag(nug, "OreCrystal")
		end
		light(base, 9, 0.6, ore.Glow)
	else
		local count = 4 + math.min(tier, 4)
		local size = 0.85 + tier * 0.22
		for k = 1, count do
			local a = (k / count) * math.pi * 2 + rng:NextNumber(-0.4, 0.4)
			local spread = Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(0.25, 0.7)
			local dir = (out * 0.55 + Vector3.yAxis * 0.9 + spread).Unit
			local L = size * rng:NextNumber(1.8, 3.4)
			local Wd = size * rng:NextNumber(0.45, 0.7)
			local mat = if k == 1 then Enum.Material.Neon else Enum.Material.Glass
			local col = if oreId == "Voidcrystal" and k > 1 then Color3.fromRGB(45, 20, 60) else ore.Color
			crystal(m, center.Position + spread * 1.6 + out * 0.4, dir, L, Wd, col, mat, rng:NextNumber(0, 6), "OreCrystal")
		end
		-- a big central crystal
		local main = crystal(m, center.Position + out * 0.6, (out * 0.35 + Vector3.yAxis).Unit, size * 4.2, size * 0.95, ore.Color, Enum.Material.Glass, rng:NextNumber(0, 6), "OreCrystal")
		light(main, 9 + tier * 2, 0.9 + tier * 0.15, ore.Glow)
		if oreId == "Sunstone" or oreId == "Voidcrystal" then
			local heart = deco(m, center * CFrame.new(0, 0.6, -0.8), Vector3.one * (1.4 + tier * 0.1), ore.Glow, Enum.Material.Neon, { Shape = Enum.PartType.Ball, Name = "Heart" })
			CollectionService:AddTag(heart, "OreCrystal")
			local sparkle = Instance.new("ParticleEmitter")
			sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			sparkle.Color = ColorSequence.new(ore.Glow)
			sparkle.LightEmission = 1
			sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
			sparkle.Lifetime = NumberRange.new(1, 2)
			sparkle.Rate = 6
			sparkle.Speed = NumberRange.new(1, 2.5)
			sparkle.SpreadAngle = Vector2.new(180, 180)
			sparkle.Parent = heart
		end
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d:SetAttribute("BaseTransparency", d.Transparency)
		end
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "MinePrompt"
	prompt.ActionText = "Mine"
	prompt.ObjectText = ore.Name
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 11
	prompt.RequiresLineOfSight = false
	prompt.Parent = base
	CollectionService:AddTag(m, "OreNode")
	return m
end

local function pickOre(depth: number, rng: Random): string
	for _, band in Mining.DepthBands do
		if depth <= band.Upto then
			local total = 0
			for _, w in band.Ores do
				total += w
			end
			local roll = rng:NextNumber() * total
			for _, id in Mining.OreOrder do
				local w = band.Ores[id]
				if w then
					roll -= w
					if roll <= 0 then
						return id
					end
				end
			end
		end
	end
	return "Ironstone"
end

local function bandColor(depth: number): Color3
	for _, band in Mining.DepthBands do
		if depth <= band.Upto then
			local best, bw = "Ironstone", -1
			for id, w in band.Ores do
				if w > bw then
					best, bw = id, w
				end
			end
			return Mining.Ores[best].Glow
		end
	end
	return Color3.fromRGB(200, 120, 255)
end

-- Timber + lanterns ----------------------------------------------------------------------------------

local function lantern(parent: Instance, cf: CFrame, bright: number?)
	deco(parent, cf * CFrame.new(0, 0.9, 0), Vector3.new(0.12, 1.4, 0.12), IRON, Enum.Material.Metal)
	local box = deco(parent, cf, Vector3.new(1, 1.2, 1), IRON, Enum.Material.Metal, { Transparency = 0.2 })
	local glow = deco(parent, cf, Vector3.new(0.7, 0.85, 0.7), LAMP, Enum.Material.Neon)
	deco(parent, cf * CFrame.new(0, 0.72, 0), Vector3.new(1.3, 0.25, 1.3), IRON, Enum.Material.Metal)
	light(glow, 24, bright or 1.3, LAMP)
	return box
end

-- A timber support frame across a tunnel. F: centre on the floor, -Z along the tunnel.
local function support(parent: Instance, F: CFrame, width: number, height: number, withLamp: boolean)
	local m = Kit.Model("Support", parent)
	for _, s in { -1, 1 } do
		part(m, F * CFrame.new(s * (width / 2 - 0.6), height / 2, 0) * CFrame.Angles(0, 0, s * 0.04), Vector3.new(1.1, height, 1.1), WOOD, Enum.Material.Wood)
		-- angled brace
		deco(m, F * CFrame.new(s * (width / 2 - 2.2), height - 1.9, 0) * CFrame.Angles(0, 0, s * math.rad(45)), Vector3.new(0.6, 3.6, 0.6), WOOD_DARK, Enum.Material.Wood)
	end
	part(m, F * CFrame.new(0, height + 0.5, 0), Vector3.new(width, 1.1, 1.2), WOOD, Enum.Material.Wood)
	if withLamp then
		lantern(m, F * CFrame.new(width * 0.18, height - 1.6, 0))
	end
	return m
end

-- Mine rails along the ramp (two rails + sleepers between points a and b on the floor)
local function rails(parent: Instance, a: Vector3, b: Vector3)
	local dir = b - a
	local F = CFrame.lookAt(a, b)
	for _, s in { -1.2, 1.2 } do
		Kit.Plank(a + F.RightVector * s + Vector3.new(0, 0.35, 0), b + F.RightVector * s + Vector3.new(0, 0.35, 0), 0.25, 0.3, { Color = Color3.fromRGB(110, 100, 95), Material = Enum.Material.Metal, CanCollide = false, CanQuery = false, Parent = parent, Name = "Rail" })
	end
	local n = math.floor(dir.Magnitude / 2.2)
	for k = 0, n do
		local p = a:Lerp(b, k / math.max(n, 1))
		deco(parent, CFrame.lookAt(p, p + dir) * CFrame.new(0, 0.12, 0), Vector3.new(3.6, 0.25, 0.7), WOOD_DARK, Enum.Material.Wood)
	end
end

local function cart(parent: Instance, cf: CFrame, oreColor: Color3)
	local m = Kit.Model("MineCart", parent)
	part(m, cf * CFrame.new(0, 1.6, 0), Vector3.new(3, 1.8, 4.2), Color3.fromRGB(90, 70, 55), Enum.Material.CorrodedMetal)
	deco(m, cf * CFrame.new(0, 2.55, 0), Vector3.new(3.2, 0.2, 4.4), IRON, Enum.Material.Metal)
	for _, x in { -1.3, 1.3 } do
		for _, z in { -1.3, 1.3 } do
			deco(m, cf * CFrame.new(x, 0.55, z) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(0.3, 1.1, 1.1), IRON, Enum.Material.Metal, { Shape = Enum.PartType.Cylinder })
		end
	end
	for k = 1, 7 do
		deco(m, cf * CFrame.new((k % 3 - 1) * 0.8, 2.7, (k % 4 - 1.5) * 0.8) * CFrame.Angles(k, k * 2, 0), Vector3.one * 0.9, if k % 2 == 0 then oreColor else Color3.fromRGB(80, 75, 78), if k % 2 == 0 then Enum.Material.Neon else Enum.Material.Slate)
	end
end

-- The Pickaxe Stand -------------------------------------------------------------------------------------

local STAND_POS = Vector2.new(C.Entrance.X + 34, C.Entrance.Z + 6)

local function item(parent: Instance, id: string, cf: CFrame, scale: number?)
	local ok, model = pcall(ItemModels.Build, id)
	if not ok or not model then
		return
	end
	if scale and scale ~= 1 then
		pcall(function()
			model:ScaleTo(scale)
		end)
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	model:PivotTo(cf)
	model.Parent = parent
end

local function buildStand(parent: Instance)
	local gx, gz = STAND_POS.X, STAND_POS.Y
	local top = -math.huge
	for x = -10, 10, 2.5 do
		for z = -8, 8, 2.5 do
			top = math.max(top, Kit.GroundY(gx + x, gz + z))
		end
	end
	local floorY = top + 0.6
	-- faces the Magma Fields (north, +Z) and the ramp a little
	local F = CFrame.lookAt(Vector3.new(gx, floorY, gz), Vector3.new(gx - 6, floorY, gz + 20))
	local m = Kit.Model("PickaxeStand", parent)
	-- stone platform reaching down into the ground
	part(m, F * CFrame.new(0, -1.6, 1), Vector3.new(20, 3.2, 15), Color3.fromRGB(70, 62, 60), Enum.Material.Slate)
	part(m, F * CFrame.new(0, -0.05, 1), Vector3.new(19, 0.3, 14), Color3.fromRGB(120, 92, 60), Enum.Material.WoodPlanks)
	-- back wall of logs + posts
	for k = 0, 6 do
		part(m, F * CFrame.new(0, 0.7 + k * 1.35, 7.6) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(1.3, 18, 1.3), if k % 2 == 0 then WOOD else WOOD_DARK, Enum.Material.Wood, { Shape = Enum.PartType.Cylinder })
	end
	for _, x in { -8.8, 8.8 } do
		for _, z in { -5.2, 7.6 } do
			part(m, F * CFrame.new(x, 5.2, z), Vector3.new(1.2, 10.4, 1.2), WOOD_DARK, Enum.Material.Wood)
		end
	end
	-- striped slanted roof
	local ang = math.rad(14)
	for k = 0, 6 do
		local x = -9.6 + 1.4 + k * 2.8
		part(m, F * CFrame.new(x, 11.3, 1.2) * CFrame.Angles(ang, 0, 0), Vector3.new(2.8, 0.5, 15.2), if k % 2 == 0 then Color3.fromRGB(210, 120, 40) else Color3.fromRGB(70, 50, 40), Enum.Material.Fabric)
	end
	part(m, F * CFrame.new(0, 10.5, -5.6), Vector3.new(19.6, 0.8, 0.8), WOOD_DARK, Enum.Material.Wood)
	-- counter with the prompt
	local counter = part(m, F * CFrame.new(0, 1.8, -3.4), Vector3.new(12, 3.6, 2), WOOD, Enum.Material.WoodPlanks)
	counter.Name = "Counter"
	part(m, F * CFrame.new(0, 3.75, -3.4), Vector3.new(12.6, 0.3, 2.6), Color3.fromRGB(150, 110, 70), Enum.Material.Wood)
	local board = deco(m, F * CFrame.new(-2.8, 2.1, -4.45), Vector3.new(5.6, 2, 0.1), Color3.fromRGB(40, 30, 26), Enum.Material.SmoothPlastic)
	bigSign(board, Enum.NormalId.Back, "PICKAXES\n& FORGE", Color3.fromRGB(255, 200, 80), Color3.fromRGB(40, 30, 26), Color3.fromRGB(20, 12, 8))
	local press = deco(m, F * CFrame.new(3.4, 2.1, -4.45), Vector3.new(3.6, 1.4, 0.1), Color3.fromRGB(40, 30, 26), Enum.Material.SmoothPlastic)
	bigSign(press, Enum.NormalId.Back, "PRESS E", Color3.fromRGB(255, 230, 120), Color3.fromRGB(40, 30, 26), Color3.fromRGB(20, 12, 8))
	m.PrimaryPart = counter
	CollectionService:AddTag(m, "PickaxeStand")
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PickaxeStand"
	prompt.ActionText = "Open Stand"
	prompt.ObjectText = "PICKAXE STAND"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.UIOffset = Vector2.new(0, 40)
	prompt.Parent = counter
	-- every pickaxe on the back wall
	-- every pickaxe on the back wall, two rows of three, heads crossed sideways like on a rack
	for i, id in Mining.PickaxeOrder do
		local col = (i - 1) % 3
		local row = math.floor((i - 1) / 3)
		local x = -4.6 + col * 4.6
		local y = 8.2 - row * 4.6
		-- (shifted so the middle of the pick sits on the hook)
		item(m, id, F * CFrame.new(x, y, 6.7) * CFrame.Angles(math.rad(90), 0, 0) * CFrame.Angles(0, 0, math.rad(90)) * CFrame.new(0, 0, 1.4), 1)
		local pick = Mining.Pickaxes[id]
		deco(m, F * CFrame.new(x, y - 2.5, 6.9), Vector3.new(2.6, 0.4, 0.12), pick.Glow or pick.Head, if pick.Glow then Enum.Material.Neon else Enum.Material.SmoothPlastic)
	end
	-- forge: stone hearth with glowing coals, and an anvil
	local hearth = F * CFrame.new(-6.4, 0, 3.6)
	part(m, hearth * CFrame.new(0, 1.3, 0), Vector3.new(4, 2.6, 3.4), Color3.fromRGB(80, 74, 72), Enum.Material.Cobblestone)
	local coals = deco(m, hearth * CFrame.new(0, 2.65, 0), Vector3.new(3.2, 0.3, 2.6), Color3.fromRGB(255, 110, 30), Enum.Material.Neon)
	light(coals, 16, 1.6, Color3.fromRGB(255, 130, 50))
	local fire = Instance.new("Fire")
	fire.Size = 3
	fire.Heat = 4
	fire.Color = Color3.fromRGB(255, 120, 40)
	fire.SecondaryColor = Color3.fromRGB(255, 220, 90)
	fire.Parent = coals
	part(m, hearth * CFrame.new(0, 5.2, 1.2), Vector3.new(1.6, 6, 1.6), Color3.fromRGB(70, 64, 62), Enum.Material.Cobblestone) -- chimney
	local anvil = F * CFrame.new(-2, 0, 3.2)
	part(m, anvil * CFrame.new(0, 0.8, 0), Vector3.new(1.4, 1.6, 1.4), WOOD_DARK, Enum.Material.Wood)
	part(m, anvil * CFrame.new(0, 1.9, 0), Vector3.new(1.2, 0.6, 2.6), IRON, Enum.Material.Metal)
	part(m, anvil * CFrame.new(0, 2.05, -1.6), Vector3.new(0.7, 0.35, 0.8), IRON, Enum.Material.Metal, { ClassName = "WedgePart" })
	-- crates of ore at the front corners
	local rng = Random.new(77)
	for n, spot in { { 7.6, -6.2 }, { -9.4, -6.6 }, { 10.2, -2.6 } } do
		local cf = F * CFrame.new(spot[1], 1.1, spot[2]) * CFrame.Angles(0, rng:NextNumber(-0.4, 0.4), 0)
		part(m, cf, Vector3.new(2.4, 2.2, 2.4), Color3.fromRGB(130, 95, 60), Enum.Material.WoodPlanks)
		local ore = Mining.Ores[Mining.OreOrder[n + 1]]
		for k = 1, 4 do
			deco(m, cf * CFrame.new((k % 2 - 0.5) * 0.9, 1.25, (math.floor(k / 2) % 2 - 0.5) * 0.9) * CFrame.Angles(k, k * 1.7, 0), Vector3.one * 0.85, ore.Color, if k == 1 then Enum.Material.Neon else Enum.Material.Glass)
		end
	end
	-- lanterns
	lantern(m, F * CFrame.new(-8.8, 8.6, -6.2))
	lantern(m, F * CFrame.new(8.8, 8.6, -6.2))
	-- a tall sign post toward the camp
	local post = F * CFrame.new(-11.5, 0, -8)
	part(m, post * CFrame.new(0, 4, 0), Vector3.new(0.8, 8, 0.8), WOOD_DARK, Enum.Material.Wood)
	local sign = part(m, post * CFrame.new(0, 7.2, 0) * CFrame.Angles(0, math.rad(20), 0), Vector3.new(7, 2.2, 0.4), Color3.fromRGB(40, 30, 26), Enum.Material.Wood)
	bigSign(sign, Enum.NormalId.Back, "DEEP MINES ↓", Color3.fromRGB(200, 140, 255), Color3.fromRGB(40, 30, 26), Color3.fromRGB(20, 12, 8))
	bigSign(sign, Enum.NormalId.Front, "DEEP MINES ↓", Color3.fromRGB(200, 140, 255), Color3.fromRGB(40, 30, 26), Color3.fromRGB(20, 12, 8))
	Kit.Reserve(gx, gz, 18)
end

-- Remove plants / props that ended up on the ramp or the stand.
local function clearArea(test: (Vector3) -> boolean)
	local world = workspace:FindFirstChild("World")
	if not world then
		return 0
	end
	local n = 0
	local function walk(folder: Instance)
		for _, c in folder:GetChildren() do
			if c.Name == "Mines" then
				continue
			end
			if c:IsA("Folder") then
				walk(c)
			elseif c:IsA("Model") then
				local cf, size = c:GetBoundingBox()
				if size.Magnitude < 60 and test(cf.Position) then
					c:Destroy()
					n += 1
				end
			elseif c:IsA("BasePart") and c.Size.Magnitude < 60 and test(c.Position) then
				c:Destroy()
				n += 1
			end
		end
	end
	walk(world)
	return n
end

function CaveBuilder.Reserve()
	for t = 0, 0.5, 0.1 do
		local p = rampPoint(t)
		Kit.Reserve(p.X, p.Z, 16)
	end
	Kit.Reserve(STAND_POS.X, STAND_POS.Y, 18)
end

function CaveBuilder.Build(world: Instance)
	local folder = Kit.Folder("Mines", world)
	local maze = CaveBuilder.Maze()
	local rng = Random.new(C.Seed + 2)
	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = folder
	local nodes = Instance.new("Folder")
	nodes.Name = "Ores"
	nodes.Parent = folder
	local spawns = Instance.new("Folder")
	spawns.Name = "CaveSpawns"
	spawns.Parent = folder

	-- clear the surface props off the ramp and the stand
	local rampTop = rampPoint(0)
	clearArea(function(p)
		local onRamp = math.abs(p.X - C.Entrance.X - 4) < 16 and p.Z < rampTop.Z + 8 and p.Z > C.Max.Y - 10
		local onStand = (Vector2.new(p.X, p.Z) - STAND_POS).Magnitude < 16
		return onRamp or onStand
	end)

	-- the ramp: rails, timber frames, a mouth with a big sign
	local mt = mouthT()
	local prev = nil
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Include
	rayParams.FilterDescendantsInstances = { workspace.Terrain }
	local function onFloor(p: Vector3): Vector3
		local hit = workspace:Raycast(p + Vector3.new(0, 8, 0), Vector3.new(0, -16, 0), rayParams)
		return if hit then hit.Position else p
	end
	for s = 0, 24 do
		local t = s / 24
		local p = onFloor(rampPoint(t))
		if prev then
			rails(decor, prev, p)
		end
		prev = p
		if t >= mt - 0.02 and s % 3 == 0 then
			local q = rampPoint(math.min(1, t + 0.02))
			local F = CFrame.lookAt(p, Vector3.new(q.X, p.Y, q.Z))
			support(decor, F, W + 1, H - 3, s % 6 == 0)
		end
	end
	-- the mouth
	do
		local p = onFloor(rampPoint(mt))
		local q = rampPoint(mt + 0.03)
		local F = CFrame.lookAt(p, Vector3.new(q.X, p.Y, q.Z))
		local m = support(decor, F, W + 3, H - 2, true)
		m.Name = "Mouth"
		local sign = part(m, F * CFrame.new(0, H + 0.6, -0.8), Vector3.new(14, 3.2, 0.5), Color3.fromRGB(40, 30, 26), Enum.Material.Wood)
		bigSign(sign, Enum.NormalId.Back, "THE DEEP MINES", Color3.fromRGB(210, 150, 255), Color3.fromRGB(40, 30, 26), Color3.fromRGB(15, 8, 20))
		local warn = part(m, F * CFrame.new(-W / 2 + 0.6, 6, -1.4) * CFrame.Angles(0, 0, math.rad(-6)), Vector3.new(4.2, 2.4, 0.3), Color3.fromRGB(240, 200, 40), Enum.Material.Wood)
		bigSign(warn, Enum.NormalId.Back, "DANGER!\nDINOS IN THE DARK", Color3.fromRGB(30, 20, 10), Color3.fromRGB(240, 200, 40), Color3.fromRGB(30, 20, 10))
		for _, s in { -1, 1 } do
			lantern(decor, F * CFrame.new(s * (W / 2 + 2.5), 7, 2) , 1.6)
			part(decor, F * CFrame.new(s * (W / 2 + 2.5), 3.2, 2), Vector3.new(0.6, 6.4, 0.6), WOOD_DARK, Enum.Material.Wood)
		end
		cart(decor, F * CFrame.new(-W / 2 + 3, 0, 6) * CFrame.Angles(0, math.rad(8), 0), Mining.Ores.Jade.Color)
	end
	task.wait()

	-- the maze: supports in the shallow part, crystals deeper, ore veins along the walls
	local index = 0
	local counts = {}
	for j = 1, ROWS do
		for i = 1, COLS do
			local k = cellKey(i, j)
			local depth = maze.Depth[k] or 0
			local p = cellPos(i, j)
			local chamber = maze.ChamberOf[k]
			-- which sides are solid wall
			local walls = {}
			for _, v in DIRS do
				if not isOpen(i, j, i + v[1], j + v[2]) then
					table.insert(walls, Vector3.new(v[1], 0, v[2]))
				end
			end
			-- spawn point for cave dinos (not near the entrance)
			if depth > 0.14 then
				local sp = part(spawns, CFrame.new(p + Vector3.new(0, 3, 0)), Vector3.one, Color3.new(1, 0, 0), Enum.Material.SmoothPlastic, { Name = "Spawn", Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
				sp:SetAttribute("Depth", depth)
				game:GetService("CollectionService"):AddTag(sp, "CaveSpawn")
			end
			if not chamber then
				-- ore veins: dead ends always have one (a reward for exploring), other cells sometimes
				local want = if #walls >= 3 then 2 elseif rng:NextNumber() < 0.42 then 1 else 0
				if i == entranceI and j <= 2 then
					want = math.min(want, 1)
				end
				local used = {}
				for _ = 1, want do
					if #walls == 0 then
						break
					end
					local wi = rng:NextInteger(1, #walls)
					if used[wi] then
						continue
					end
					used[wi] = true
					local wdir = walls[wi]
					local side = Vector3.new(wdir.Z, 0, -wdir.X) * rng:NextNumber(-3.5, 3.5)
					local ground = p + wdir * (W / 2 - 1.2) + side
					index += 1
					local oreId = pickOre(depth, rng)
					counts[oreId] = (counts[oreId] or 0) + 1
					oreNode(nodes, oreId, ground, -wdir, rng, index)
				end
				-- shallow tunnels: old timber supports and lanterns
				if depth < 0.22 and rng:NextNumber() < 0.55 then
					local along = if isOpen(i, j, i + 1, j) or isOpen(i, j, i - 1, j) then Vector3.xAxis else Vector3.zAxis
					local F = CFrame.lookAt(p, p + along)
					support(decor, F, W + 1, H - 3, rng:NextNumber() < 0.6)
				elseif rng:NextNumber() < 0.55 then
					-- glowing crystal cluster on a wall or the ceiling
					local col = bandColor(depth)
					local onCeil = rng:NextNumber() < 0.35 or #walls == 0
					local base, dir
					if onCeil then
						base = p + Vector3.new(rng:NextNumber(-4, 4), H - 0.5, rng:NextNumber(-4, 4))
						dir = -Vector3.yAxis
					else
						local wdir = walls[rng:NextInteger(1, #walls)]
						base = p + wdir * (W / 2 - 0.2) + Vector3.new(0, rng:NextNumber(3, H - 6), 0)
						dir = -wdir
					end
					local cl = Kit.Model("Crystals", decor)
					local main
					for n = 1, rng:NextInteger(3, 5) do
						local d = (dir + Vector3.new(rng:NextNumber(-0.6, 0.6), rng:NextNumber(-0.4, 0.6), rng:NextNumber(-0.6, 0.6))).Unit
						local c = crystal(cl, base, d, rng:NextNumber(1.6, 3.2), rng:NextNumber(0.45, 0.8), col, if n == 1 then Enum.Material.Neon else Enum.Material.Glass, rng:NextNumber(0, 6))
						main = main or c
					end
					light(main, 18, 0.9, col)
				end
				-- glowing mushrooms near the entrance
				if depth < 0.4 and rng:NextNumber() < 0.3 and #walls > 0 then
					local wdir = walls[rng:NextInteger(1, #walls)]
					local base = p + wdir * (W / 2 - 1.5) + Vector3.new(wdir.Z, 0, -wdir.X) * rng:NextNumber(-4, 4)
					local glow = Color3.fromRGB(90, 240, 210)
					for n = 1, 3 do
						local h = rng:NextNumber(0.8, 2)
						local q = base + Vector3.new(rng:NextNumber(-1.2, 1.2), 0, rng:NextNumber(-1.2, 1.2))
						deco(decor, CFrame.new(q + Vector3.new(0, h / 2, 0)), Vector3.new(0.3, h, 0.3), Color3.fromRGB(220, 215, 200), Enum.Material.SmoothPlastic)
						local cap = deco(decor, CFrame.new(q + Vector3.new(0, h, 0)), Vector3.new(1.3, 0.6, 1.3) * rng:NextNumber(0.8, 1.3), glow, Enum.Material.Neon, { Shape = Enum.PartType.Ball })
						if n == 1 then
							light(cap, 10, 0.6, glow)
						end
					end
				end
			end
		end
		task.wait()
	end
	-- chambers: rich ore round the walls and a big glowing centrepiece
	for _, ch in maze.Chambers do
		local depth = maze.Depth[cellKey(ch.I, ch.J)] or 0.5
		local n = if ch.Deepest then 9 else 6
		for k = 1, n do
			local a = k / n * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			local ground = ch.Center + out * (ch.Radius - 10)
			index += 1
			local oreId = if ch.Deepest then (if k % 2 == 0 then "Voidcrystal" else "Sunstone") else pickOre(math.min(1, depth + 0.12), rng)
			counts[oreId] = (counts[oreId] or 0) + 1
			oreNode(nodes, oreId, ground, -out, rng, index)
		end
		-- centrepiece: a huge crystal formation
		local col = if ch.Deepest then Mining.Ores.Voidcrystal.Glow else bandColor(math.min(1, depth + 0.1))
		local cl = Kit.Model(if ch.Deepest then "VoidHeart" else "GiantCrystals", decor)
		local main
		for k = 1, if ch.Deepest then 9 else 6 do
			local d = (Vector3.yAxis + Vector3.new(rng:NextNumber(-0.5, 0.5), 0, rng:NextNumber(-0.5, 0.5))).Unit
			local c = crystal(cl, ch.Center + Vector3.new(rng:NextNumber(-2, 2), -0.5, rng:NextNumber(-2, 2)), d, rng:NextNumber(6, 14), rng:NextNumber(1.4, 2.6), if ch.Deepest and k % 2 == 0 then Color3.fromRGB(40, 20, 55) else col, if k == 1 then Enum.Material.Neon else Enum.Material.Glass, rng:NextNumber(0, 6))
			c.CanCollide = true
			main = main or c
		end
		light(main, 40, 1.6, col)
		-- a giant hanging crystal from the dome
		local hang = crystal(cl, ch.Center + Vector3.new(0, ch.Radius * 1.5, 0), -Vector3.yAxis, 10, 2.4, col, Enum.Material.Glass, 0)
		light(hang, 30, 0.9, col)
		if ch.Deepest then
			-- old bones of something that didn't make it out
			local bone = Color3.fromRGB(220, 210, 190)
			local skullAt = ch.Center + Vector3.new(ch.Radius * 0.45, 0, -ch.Radius * 0.2)
			deco(decor, CFrame.new(skullAt + Vector3.new(0, 1.6, 0)) * CFrame.Angles(0, 0.6, 0.2), Vector3.new(3.4, 2.6, 5), bone, Enum.Material.Limestone)
			deco(decor, CFrame.new(skullAt + Vector3.new(1.6, 0.8, 2.4)) * CFrame.Angles(0, 0.6, 0), Vector3.new(2.2, 1.2, 3.2), bone, Enum.Material.Limestone)
			for r = 1, 6 do
				deco(decor, CFrame.new(skullAt + Vector3.new(-4 - r * 1.3, 1.2, r * 0.6)) * CFrame.Angles(0, 0.6, math.rad(70)), Vector3.new(0.5, 4.4, 0.5), bone, Enum.Material.Limestone)
			end
		end
		task.wait()
	end
	folder:SetAttribute("OreCounts", game:GetService("HttpService"):JSONEncode(counts))
	buildStand(folder)
	return counts
end

function CaveBuilder.BuildAll()
	CaveBuilder.Carve()
	local world = workspace:FindFirstChild("World") or Instance.new("Folder")
	world.Name = "World"
	world.Parent = workspace
	return CaveBuilder.Build(world)
end

return CaveBuilder
