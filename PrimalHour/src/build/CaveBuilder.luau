-- CaveBuilder (v114, edit-time): the caves of the valley (Config.Mining.Caves), one carved into the
-- mountain wall of every biome. Each is its own maze with roomy tunnels, lots of loops and domed
-- chambers, and its own look (moss, water, bones, rust, glowing roots, lava).
--
--   CaveBuilder.Carve()        terrain: fills the mountain solid, carves every maze, chamber and ramp.
--                              Run after TerrainBuilder.
--   CaveBuilder.Build(world)   parts: ore veins (tag "OreNode"), crystals and decor, a Pickaxe Stand at
--                              every mouth (tag "PickaxeStand") and cave-dino spawn points ("CaveSpawn").
--   CaveBuilder.BuildAll()     both.
--
-- The maze is a seeded recursive-backtracker grid, then heavily braided (most dead ends opened up
-- and extra walls knocked through) so it's a web of loops, not one long path. Ore rarity follows the
-- walking distance from the entrance (the cave's Bands).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Mining = require(Shared.Config.Mining)
local WorldShape = require(Shared.Modules.WorldShape)
local ItemModels = require(Shared.Modules.ItemModels)
local VfxEmitters = require(Shared.Modules.VfxEmitters)
local VfxTextures = require(Shared.Config.VfxTextures)
local Kit = require(script.Parent.Kit)
local FantasyObjects = require(script.Parent.Voxel.FantasyObjects)
local Network = require(script.Parent.Voxel.Network)
local VoxelKit = require(script.Parent.Voxel.VoxelKit)
local Polish = require(script.Parent.Polish)

local CaveBuilder = {}

local CELL, W, H = Mining.Cell, Mining.Width, Mining.Height

local Air = Enum.Material.Air
-- v122: crystal veins are Ice (Glacier is now the Toy Chest Vaults' plastic-blue rock)
local VEIN = Enum.Material.Ice

local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local WOOD = Color3.fromRGB(105, 72, 45)
local WOOD_DARK = Color3.fromRGB(70, 48, 32)
local IRON = Color3.fromRGB(70, 72, 78)
local LAMP = Color3.fromRGB(255, 180, 90)
local BONE = Color3.fromRGB(225, 215, 195)

-- the look of each cave: terrain wall / floor materials, decor theme
-- v122: the three fantasy caves use plain (untextured) materials that no other cave or the overworld
-- uses, each with its own colour in ApplyColors: gumdrop-pink Cobblestone (Candy), plastic-blue
-- Glacier (Toy), Ice (Ice Age), and white Snow floors. (Asphalt is out: terrain Asphalt is tar.)
local THEMES = {
	MossyHollow = { Wall = Enum.Material.Limestone, Floor = Enum.Material.LeafyGrass, Decor = "Moss" },
	DrownedGrotto = { Wall = Enum.Material.Slate, Floor = Enum.Material.Slate, Decor = "Water" },
	BonepitCaverns = { Wall = Enum.Material.Cobblestone, Floor = Enum.Material.Snow, Decor = "Bones" },
	RustVaults = { Wall = Enum.Material.Glacier, Floor = Enum.Material.Snow, Decor = "Rust" },
	GlowrootCaverns = { Wall = Enum.Material.Ice, Floor = Enum.Material.Snow, Decor = "Roots" },
	MagmaDepths = { Wall = Enum.Material.Basalt, Floor = Enum.Material.Basalt, Decor = "Lava" },
}

local DIRS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
local OFFS = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }

local function cellKey(i: number, j: number): number
	return j * 100 + i
end
local function edgeKey(a: number, b: number): number
	if a > b then
		a, b = b, a
	end
	return a * 10000 + b
end

-- Per-cave context -------------------------------------------------------------------------------------

type Ctx = {
	Cave: any,
	Cols: number,
	Rows: number,
	EntranceI: number,
	Theme: any,
	Maze: any?,
}

local contexts: { [string]: Ctx } = {}
local function ctxOf(cave): Ctx
	local k = contexts[cave.Id]
	if k then
		return k
	end
	k = {
		Cave = cave,
		Cols = cave.Cols,
		Rows = cave.Rows,
		EntranceI = math.floor(cave.Cols / 2) + 1,
		Theme = THEMES[cave.Id] or THEMES.BonepitCaverns,
	}
	contexts[cave.Id] = k
	return k
end

local function cellPos(K: Ctx, i: number, j: number): Vector3
	local c = K.Cave
	return c.Base + c.Right * ((i - 0.5) * CELL - c.HalfW) + c.InDir * ((j - 0.5) * CELL)
end

-- The maze ---------------------------------------------------------------------------------------------

-- v159: any seed makes its own maze (the place is built with the cave's own Seed; every server rolls a
-- new one at start, MiningService -> CaveBuilder.Generate)
local function buildMaze(K: Ctx, seed: number)
	local COLS, ROWS = K.Cols, K.Rows
	local cave = K.Cave
	local rng = Random.new(seed)
	local edges: { [number]: boolean } = {}
	local visited = {}
	local stack = { { K.EntranceI, 1 } }
	visited[cellKey(K.EntranceI, 1)] = true
	local lastDir = nil
	while #stack > 0 do
		local top = stack[#stack]
		local options = {}
		for d, v in DIRS do
			local ni, nj = top[1] + v[1], top[2] + v[2]
			if ni >= 1 and ni <= COLS and nj >= 1 and nj <= ROWS and not visited[cellKey(ni, nj)] then
				table.insert(options, d)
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
	local function inside(i, j)
		return i >= 1 and i <= COLS and j >= 1 and j <= ROWS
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
	-- braid hard (v114): most dead ends open into a loop...
	for j = 1, ROWS do
		for i = 1, COLS do
			if degree(i, j) == 1 and rng:NextNumber() < 0.7 and not (i == K.EntranceI and j == 1) then
				local options = {}
				for _, v in DIRS do
					local ni, nj = i + v[1], j + v[2]
					if inside(ni, nj) and not edges[edgeKey(cellKey(i, j), cellKey(ni, nj))] then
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
	-- ...and extra walls are knocked through all over, so there are many ways round
	for j = 1, ROWS do
		for i = 1, COLS do
			for _, v in { { 1, 0 }, { 0, 1 } } do
				local ni, nj = i + v[1], j + v[2]
				if inside(ni, nj) and rng:NextNumber() < 0.13 then
					edges[edgeKey(cellKey(i, j), cellKey(ni, nj))] = true
				end
			end
		end
	end
	local function bfs()
		local dist = { [cellKey(K.EntranceI, 1)] = 0 }
		local queue = { { K.EntranceI, 1 } }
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
	-- chambers: 2x2 blocks of cells opened into a domed hall, spread over the depths
	local chambers = {}
	local taken = {}
	local count = cave.Chambers or 3
	for n = 1, count do
		local target = if n == count then 1 else 0.25 + 0.6 * (n - 1) / math.max(1, count - 1)
		local best, bestScore = nil, math.huge
		for j = 2, ROWS - 1 do
			for i = 1, COLS - 1 do
				local free = true
				for _, o in OFFS do
					if taken[cellKey(i + o[1], j + o[2])] then
						free = false
					end
				end
				for _, ch in chambers do
					if math.abs(ch.I - i) < 4 and math.abs(ch.J - j) < 4 then
						free = false
					end
				end
				if free then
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
			for _, o in OFFS do
				taken[cellKey(i + o[1], j + o[2])] = true
			end
			edges[edgeKey(cellKey(i, j), cellKey(i + 1, j))] = true
			edges[edgeKey(cellKey(i, j + 1), cellKey(i + 1, j + 1))] = true
			edges[edgeKey(cellKey(i, j), cellKey(i, j + 1))] = true
			edges[edgeKey(cellKey(i + 1, j), cellKey(i + 1, j + 1))] = true
			local center = (cellPos(K, i, j) + cellPos(K, i + 1, j + 1)) / 2
			local deepest = n == count
			-- (v159: a chamber stays inside its 2x2 block of cells: radius <= 38)
			table.insert(chambers, { I = i, J = j, Center = center, Radius = if deepest then 38 else 33 + rng:NextNumber() * 4, Deepest = deepest, Index = n })
		end
	end
	dist, maxD = bfs()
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
		for _, o in OFFS do
			chamberOf[cellKey(ch.I + o[1], ch.J + o[2])] = ch
		end
	end
	return { Edges = edges, Depth = depth, Chambers = chambers, ChamberOf = chamberOf, Seed = seed }
end

-- the place's own layout (the cave's Seed): the ground builder plans round this one
local function maze(K: Ctx)
	if not K.Maze then
		K.Maze = buildMaze(K, K.Cave.Seed)
	end
	return K.Maze
end

local function mazeOpen(mz, i, j, ni, nj): boolean
	return mz.Edges[edgeKey(cellKey(i, j), cellKey(ni, nj))] == true
end

local function isOpen(K: Ctx, i, j, ni, nj): boolean
	return mazeOpen(maze(K), i, j, ni, nj)
end

-- world direction of a grid step (columns run along Right, rows along In)
local function stepDir(K: Ctx, v): Vector3
	return K.Cave.Right * v[1] + K.Cave.InDir * v[2]
end

-- The ramp from the valley floor down to the entrance cell ---------------------------------------------

local function rampPoint(K: Ctx, t: number): Vector3
	local c = K.Cave
	local a = c.Entrance
	local b = cellPos(K, K.EntranceI, 1) - c.InDir * (CELL * 0.4)
	local p = a:Lerp(b, t) + c.Right * (math.sin(t * math.pi) * 8)
	local top = a.Y + 0.5
	local y = top + (c.Floor - top) * (t * t * (3 - 2 * t))
	return Vector3.new(p.X, y, p.Z)
end

local function mouthT(K: Ctx): number
	for t = 0, 1, 0.01 do
		local p = rampPoint(K, t)
		if WorldShape.Height(p.X, p.Z) > p.Y + H - 1 then
			return t
		end
	end
	return 0.5
end

-- v121 blocky ground: the lowest y the ground blocks above (x, z) may reach without sealing a cave
-- (maze, chambers, ramp and mouth), or nil when no cave is under this column.
local cuts: { any }? = nil
function CaveBuilder.CutAt(x: number, z: number): number?
	if not cuts then
		local list = {}
		for _, cave in Mining.Caves do
			local K = ctxOf(cave)
			local ramp = {}
			for s = 0, 60 do
				table.insert(ramp, rampPoint(K, s / 60))
			end
			table.insert(list, { Cave = cave, Chambers = maze(K).Chambers, Ramp = ramp, MouthT = mouthT(K) })
		end
		cuts = list
	end
	local best: number? = nil
	local p = Vector3.new(x, 0, z)
	for _, e in cuts :: any do
		local c = e.Cave
		local v = p - Vector3.new(c.Base.X, 0, c.Base.Z)
		local along, side = v:Dot(c.InDir), math.abs(v:Dot(c.Right))
		if along > -14 and along < c.Depth + 14 and side < c.HalfW + 14 then
			best = math.max(best or -math.huge, c.Floor + H + 14) -- lumpy ceilings reach ~Floor + 36
		end
		for _, ch in e.Chambers do
			if (Vector3.new(ch.Center.X, 0, ch.Center.Z) - p).Magnitude < ch.Radius + 6 then
				best = math.max(best or -math.huge, ch.Center.Y + ch.Radius * 1.6 + 4)
			end
		end
		-- (v133: the ramp no longer cuts the cliff open - the block sleeve below is the entrance)
	end
	return best
end

-- v133 THE BLOCK SLEEVE: the entrance of every mine is built from ground blocks (Build.Voxel.Ground
-- asks SleeveAt for every 4x4 column), from the cliff face down the ramp to the first maze cell:
-- a solid block mountain round a 24-wide, 26-high tunnel that follows the ramp in 1-stud-ish steps.
-- Its walls are 14 studs thick and reach right up under the ground caps, so the hollow under the
-- blocks and the cave's smooth rock can never be seen or reached from the tunnel or the valley.
-- The terrain inside the sleeve is cleared (CaveBuilder.Carve), so no smooth rock pokes through.
local SLEEVE_WALL = 14
local SLEEVE_CH = 26 -- tunnel height
CaveBuilder.SleeveHeight = SLEEVE_CH
local sleeves: { any }? = nil
local function getSleeves(): { any }
	if not sleeves then
		local list = {}
		for _, cave in Mining.Caves do
			local K = ctxOf(cave)
			local b = cellPos(K, K.EntranceI, 1) - cave.InDir * (CELL * 0.4)
			local rampLen = (b - cave.Entrance):Dot(cave.InDir)
			table.insert(list, { Cave = cave, K = K, RampLen = rampLen, Len = cave.Start + 6 })
		end
		sleeves = list
	end
	return sleeves :: any
end
-- For the 4x4 column at (x, z): nil outside every sleeve, else (bottom, floor, top): the column is solid
-- from `bottom` up to the ground cap, except the tunnel between `floor` and `top` (both nil for the
-- solid side walls). Also returns the cave id.
function CaveBuilder.SleeveAt(x: number, z: number): (number?, number?, number?, string?)
	for _, s in getSleeves() do
		local c = s.Cave
		local vx, vz = x - c.Entrance.X, z - c.Entrance.Z
		local along = vx * c.InDir.X + vz * c.InDir.Z
		if along >= 4 and along <= s.Len then
			local side = vx * c.Right.X + vz * c.Right.Z
			local t = math.clamp(along / s.RampLen, 0, 1)
			local rp = rampPoint(s.K, t)
			local centre = (rp.X - c.Entrance.X) * c.Right.X + (rp.Z - c.Entrance.Z) * c.Right.Z
			local off = math.abs(side - centre)
			if off < W / 2 + SLEEVE_WALL then
				local floor = math.floor(rp.Y + 0.5)
				if off < W / 2 then
					return floor - 10, floor, floor + SLEEVE_CH, c.Id
				end
				return floor - 10, nil, nil, c.Id
			end
		end
	end
	return nil
end
-- world x / z bounds of a cave's sleeve
function CaveBuilder.SleeveBox(cave): (number, number, number, number)
	local s
	for _, e in getSleeves() do
		if e.Cave == cave then
			s = e
		end
	end
	local lo, hi = math.huge, -math.huge
	for k = 0, 40 do
		local rp = rampPoint(s.K, k / 40)
		local side = (rp.X - cave.Entrance.X) * cave.Right.X + (rp.Z - cave.Entrance.Z) * cave.Right.Z
		lo, hi = math.min(lo, side), math.max(hi, side)
	end
	local reach = W / 2 + SLEEVE_WALL + 4
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, along in { 0, s.Len + 4 } do
		for _, side in { lo - reach, hi + reach } do
			local p = cave.Entrance + cave.InDir * along + cave.Right * side
			x0, x1 = math.min(x0, p.X), math.max(x1, p.X)
			z0, z1 = math.min(z0, p.Z), math.max(z1, p.Z)
		end
	end
	return x0, x1, z0, z1
end

-- the cliff face over a mine mouth: how far in (along the ramp) the first tunnel roof starts
function CaveBuilder.FaceAlong(cave): number
	for along = 4, 80, 4 do
		-- (scan across: the ramp drifts sideways towards the maze's first cell, so the tunnel is rarely
		-- straight in front of the entrance. The face is where the whole width has a roof: the edge of
		-- the entrance pad is round, so the roof starts a little sooner on one side)
		local row = cave.Entrance + cave.InDir * (along + 2)
		local tunnel, roofed = 0, 0
		for k = -48, 48, 4 do
			local q = row + cave.Right * k
			local px, pz = math.floor(q.X / 4) * 4 + 2, math.floor(q.Z / 4) * 4 + 2 -- (that cell's centre)
			local _, floor, top = CaveBuilder.SleeveAt(px, pz)
			if floor and top then
				tunnel += 1
				if WorldShape.Height(px, pz) - 2 >= top then
					roofed += 1
				end
			end
		end
		if tunnel > 0 and roofed == tunnel then
			return along
		end
	end
	warn(`[CaveBuilder] no cliff face found over {cave.Id}'s tunnel`)
	return 4
end

-- Terrain ---------------------------------------------------------------------------------------------

function CaveBuilder.ApplyColors()
	local terrain = workspace.Terrain
	terrain:SetMaterialColor(Enum.Material.Limestone, Color3.fromRGB(64, 58, 70))
	-- v122 fantasy cave rock (see THEMES); Ice doubles as the crystal veins of every cave
	terrain:SetMaterialColor(Enum.Material.Cobblestone, Color3.fromRGB(236, 158, 196))
	terrain:SetMaterialColor(Enum.Material.Glacier, Color3.fromRGB(84, 136, 214))
	terrain:SetMaterialColor(Enum.Material.Ice, Color3.fromRGB(176, 214, 240))
	terrain:SetMaterialColor(Enum.Material.Snow, Color3.fromRGB(244, 247, 252))
end

-- v159: the caves are BLOCKS now (CaveBuilder.Generate builds them). The smooth terrain rock that used to be
-- carved into a maze is cleared out of every cave's box; the block sleeve and the ground blocks stay.
function CaveBuilder.ClearTerrain()
	local terrain = workspace.Terrain
	for _, cave in Mining.Caves do
		local reach = cave.HalfW + 56
		local S = 32
		for u = -reach, reach - 1, S do
			for v = -4, cave.Depth + 56, S do
				local p = cave.Base + cave.Right * (u + S / 2) + cave.InDir * (v + S / 2)
				terrain:FillBlock(CFrame.new(p.X, cave.Floor + 85, p.Z), Vector3.new(S, 230, S), Air)
			end
			task.wait()
		end
	end
end

function CaveBuilder.Carve()
	CaveBuilder.ApplyColors()
	CaveBuilder.ClearTerrain()
end

-- Parts -----------------------------------------------------------------------------------------------

local function part(parent: Instance, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material, extra: { [string]: any }?): BasePart
	local props: { [string]: any } = { Name = "Part", CFrame = cf, Size = size, Color = color, Material = material, Parent = parent, CastShadow = size.Magnitude > 4 }
	for k, v in extra or {} do
		props[k] = v
	end
	return Kit.Part(props)
end

-- v118: the tunnel roofs are carved lumpy (balls of air above the corridor), so the roof is rarely at
-- exactly H. Anything that hangs from it asks the terrain where the rock really is (no floating rock).
-- v159: the cave walls are blocks in workspace.World.CaveRock (CaveBuilder.Generate)
local TERRAIN_ONLY = RaycastParams.new()
TERRAIN_ONLY.FilterType = Enum.RaycastFilterType.Include
TERRAIN_ONLY.FilterDescendantsInstances = { workspace.Terrain }
TERRAIN_ONLY.IgnoreWater = true
local function rockParams(): RaycastParams
	local world = workspace:FindFirstChild("World")
	local rock = world and world:FindFirstChild("CaveRock")
	TERRAIN_ONLY.FilterDescendantsInstances = if rock then { rock } else { workspace.Terrain }
	return TERRAIN_ONLY
end

-- the roof straight above `p` (pushed `sink` studs up into the rock), or `p` if there is none
local function roofAt(p: Vector3, sink: number?): Vector3
	local from = Vector3.new(p.X, p.Y - 12, p.Z)
	local hit = workspace:Raycast(from, Vector3.new(0, 70, 0), rockParams())
	return if hit then hit.Position + Vector3.new(0, sink or 0.5, 0) else p
end

-- the floor straight below `p` (pulled `sink` studs down into the ground), or `p` if there is none
local function floorAt(p: Vector3, sink: number?): Vector3
	local hit = workspace:Raycast(p + Vector3.new(0, 5, 0), Vector3.new(0, -16, 0), rockParams())
	return if hit then hit.Position - Vector3.new(0, sink or 0.3, 0) else p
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

local function sparkles(p: BasePart, color: Color3, rate: number, size: number?)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Glint"
	e.Texture = VfxTextures.Star
	e.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.35), color)
	e.LightEmission = 0.75
	e.Brightness = 3
	e.LightInfluence = 0
	e.Rotation = NumberRange.new(-25, 25)
	e.RotSpeed = NumberRange.new(-60, 60)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, size or 0.45), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.6, 1.4)
	e.Rate = rate
	e.Speed = NumberRange.new(0.2, 1)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Parent = p
	return e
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

-- a frame standing on `base` with +Y pointing along `dir`
local function frameAlong(base: Vector3, dir: Vector3, spin: number): CFrame
	dir = dir.Unit
	local right = dir:Cross(Vector3.new(0.3, 0, 1).Unit)
	if right.Magnitude < 0.1 then
		right = dir:Cross(Vector3.xAxis)
	end
	right = right.Unit
	local back = right:Cross(dir).Unit
	return CFrame.fromMatrix(base, right, dir, back) * CFrame.Angles(0, spin, 0)
end

-- v159 VOXEL CRYSTAL: a square column with a stepped tip (two smaller blocks on top), studded like the
-- rest of the map. The tip glows when `glow` is given. Returns the body.
local STUDS = Enum.SurfaceType.Studs
local function gem(parent: Instance, base: Vector3, dir: Vector3, length: number, width: number, color: Color3, glow: Color3?, spin: number, tag: string?, opts: { Octo: boolean?, Mat: Enum.Material? }?): BasePart
	local o = opts or {}
	local mat = o.Mat or Enum.Material.Plastic
	-- snap the spin to quarter turns and the tilt to 15 degree steps: crooked blocks, not crooked shards
	local frame = frameAlong(base, dir, math.floor(spin / (math.pi / 2) + 0.5) * math.pi / 2)
	local bodyH = length * 0.62
	local stepH = length * 0.2
	local parts = {}
	local body = deco(parent, frame * CFrame.new(0, bodyH / 2, 0), Vector3.new(width, bodyH, width), color, mat, { TopSurface = STUDS, Name = "Crystal" })
	table.insert(parts, body)
	local tipColor = if glow then glow else color:Lerp(Color3.new(1, 1, 1), 0.18)
	local tipMat = if glow then Enum.Material.Neon else mat
	table.insert(parts, deco(parent, frame * CFrame.new(0, bodyH + stepH / 2, 0), Vector3.new(width * 0.7, stepH, width * 0.7), color:Lerp(tipColor, 0.5), mat, { TopSurface = STUDS }))
	table.insert(parts, deco(parent, frame * CFrame.new(0, bodyH + stepH + stepH * 0.45, 0), Vector3.new(width * 0.4, stepH * 0.9, width * 0.4), tipColor, tipMat))
	if o.Octo then
		-- a second, shorter column hugging the main one
		table.insert(parts, deco(parent, frame * CFrame.new(width * 0.55, bodyH * 0.32, width * 0.2), Vector3.new(width * 0.6, bodyH * 0.64, width * 0.6), color, mat, { TopSurface = STUDS }))
	end
	if tag then
		for _, p in parts do
			CollectionService:AddTag(p, tag)
		end
	end
	return body
end

-- Ore veins ---------------------------------------------------------------------------------------------
-- v159 VOXEL ORE: every vein is a pile of studded rock blocks against the wall with its ore growing out of
-- it as blocks, bigger for rarer ore, so you can tell them apart from across a tunnel:
--   Ironstone  grey boulder studded with rusty-orange and silver cubes, a glowing seam
--   Jade       mossy rock with a heap of see-through green cubes
--   Sapphire   a fan of tall blue block columns with icy tips
--   Amethyst   a cracked-open geode: a square rock frame full of purple block points and a glowing back
--   Sunstone   golden columns round a floating glowing cube with a square halo
--   Voidcrystal black obsidian columns, pink neon cubes and a floating void cube with orbiting shards

local function vblock(m: Instance, cf: CFrame, size: Vector3, color: Color3, opts: { [string]: any }?): BasePart
	local o = opts or {}
	local mat = o.Mat or Enum.Material.Plastic
	local extra: { [string]: any } = { Name = o.Name or "Block", TopSurface = if mat == Enum.Material.Plastic then STUDS else Enum.SurfaceType.Smooth }
	if o.Transparency then
		extra.Transparency = o.Transparency
	end
	if o.Reflectance then
		extra.Reflectance = o.Reflectance
	end
	local p = if o.Solid then part(m, cf, size, color, mat, extra) else deco(m, cf, size, color, mat, extra)
	if o.Crystal then
		CollectionService:AddTag(p, "OreCrystal")
	end
	if o.Float then
		CollectionService:AddTag(p, "OreFloat")
	end
	return p
end

local function rock(m: Model, cf: CFrame, s: number, color: Color3, rng: Random)
	local q = math.floor(rng:NextNumber(0, 4)) * math.pi / 2
	return vblock(m, cf * CFrame.Angles(0, q, 0), Vector3.new(s, s * rng:NextNumber(0.7, 0.95), s * rng:NextNumber(0.8, 1.05)), color, { Name = "Rock", Solid = true })
end

local function seam(m: Model, cf: CFrame, len: number, color: Color3)
	return vblock(m, cf, Vector3.new(len, 0.35, 0.35), color, { Name = "Seam", Mat = Enum.Material.Neon, Crystal = true })
end

local function oreNode(parent: Instance, oreId: string, ground: Vector3, normal: Vector3, rng: Random, index: number, caveId: string)
	local ore = Mining.Ores[oreId]
	local tier = table.find(Mining.OreOrder, oreId) or 1
	-- sit on the real floor (the cave's blocks)
	do
		local probe = ground + Vector3.new(normal.X, 0, normal.Z).Unit * 2
		local hit = workspace:Raycast(probe + Vector3.new(0, 8, 0), Vector3.new(0, -16, 0), rockParams())
		if hit then
			ground = Vector3.new(ground.X, hit.Position.Y - 0.05, ground.Z)
		end
	end
	local m = Kit.Model(`Ore_{oreId}_{index}`, parent)
	m:SetAttribute("NodeType", "Ore")
	m:SetAttribute("OreId", oreId)
	m:SetAttribute("Tier", tier)
	m:SetAttribute("Ground", ground)
	m:SetAttribute("Cave", caveId)
	local flat = Vector3.new(normal.X, 0, normal.Z).Unit
	local F = CFrame.lookAt(ground, ground + flat) -- -Z points out of the wall into the tunnel
	local base = part(m, F * CFrame.new(0, 1.4, -1.6), Vector3.new(2, 2, 2), ore.Rock, Enum.Material.Slate, { Name = "Base", Transparency = 1, CanCollide = false, CanQuery = false })
	m.PrimaryPart = base
	local sc = 1 + (tier - 1) * 0.12 -- rarer ore = a bigger vein
	local rockCol = if oreId == "Voidcrystal" then Color3.fromRGB(34, 26, 44) else ore.Rock
	local light2 = rockCol:Lerp(Color3.new(1, 1, 1), 0.12)
	-- the rock pile against the wall
	local bigW, bigH = 5.2 * sc, 3.6 * sc
	vblock(m, F * CFrame.new(0, bigH / 2, 1.3), Vector3.new(bigW, bigH, 3.4), rockCol, { Name = "Rock", Solid = true })
	vblock(m, F * CFrame.new(-bigW / 2 - 0.6, 1.2 * sc, 0.5), Vector3.new(2.4, 2.4, 2.6) * sc, light2, { Name = "Rock", Solid = true })
	vblock(m, F * CFrame.new(bigW / 2 + 0.4, 0.9 * sc, 0.8), Vector3.new(2, 1.8, 2.2) * sc, rockCol:Lerp(Color3.new(0, 0, 0), 0.12), { Name = "Rock", Solid = true })
	vblock(m, F * CFrame.new(-0.6, bigH + 0.8 * sc, 1.6), Vector3.new(3, 1.6, 2.4) * sc, light2, { Name = "Rock" })
	-- loose pebble blocks round its foot
	for k = 1, 3 do
		local s = rng:NextNumber(0.6, 1.1)
		vblock(m, F * CFrame.new(rng:NextNumber(-3.5, 3.5), s / 2, rng:NextNumber(-3.4, -1.6)), Vector3.one * s, if k == 2 then ore.Color else rockCol)
	end
	local front = F * CFrame.new(0, 0, 1.3 - 3.4 / 2) -- the face of the big block (toward the tunnel)
	local glints
	if oreId == "Ironstone" then
		for k = 1, 7 do
			local s = rng:NextNumber(0.8, 1.3) * sc
			local silver = k % 3 == 0
			vblock(m, front * CFrame.new(rng:NextNumber(-bigW / 2 + 0.8, bigW / 2 - 0.8), rng:NextNumber(0.8, bigH - 0.6), -s * 0.3), Vector3.one * s,
				if silver then Color3.fromRGB(205, 210, 218) else ore.Color, { Name = "Nugget", Mat = if silver then Enum.Material.Metal else nil, Reflectance = if silver then 0.2 else nil, Crystal = true })
		end
		seam(m, front * CFrame.new(0, bigH * 0.45, -0.1), bigW * 0.8, ore.Glow)
		seam(m, front * CFrame.new(0.6, bigH * 0.75, -0.1), bigW * 0.45, ore.Glow)
		light(base, 11, 0.8, ore.Glow)
		glints = sparkles(base, Color3.fromRGB(255, 230, 200), 1.5)
	elseif oreId == "Jade" then
		-- moss on top, then the jade cubes heaped up the front
		vblock(m, F * CFrame.new(0, bigH + 0.2, 1.3), Vector3.new(bigW * 0.9, 0.4, 3), Color3.fromRGB(90, 150, 70), { Name = "Moss" })
		for k = 1, 7 do
			local s = rng:NextNumber(1, 1.8) * sc
			vblock(m, front * CFrame.new(rng:NextNumber(-bigW / 2 + 0.8, bigW / 2 - 0.8), rng:NextNumber(0.6, bigH), -s * 0.35), Vector3.one * s,
				ore.Color:Lerp(ore.Glow, rng:NextNumber(0, 0.4)), { Name = "Jade", Mat = Enum.Material.Glass, Transparency = 0.12, Reflectance = 0.08, Crystal = true })
		end
		for k = 1, 2 do
			vblock(m, front * CFrame.new(rng:NextNumber(-1.5, 1.5), rng:NextNumber(1, bigH - 0.5), -0.9), Vector3.one * 0.6, ore.Glow, { Name = "JadeCore", Mat = Enum.Material.Neon, Crystal = true })
		end
		light(base, 12, 0.9, ore.Glow)
		glints = sparkles(base, ore.Glow, 2)
	elseif oreId == "Amethyst" then
		-- a square geode frame facing the tunnel, purple points inside, a glowing back
		local gc = front * CFrame.new(0, bigH * 0.55, -1.2)
		local R = 2.6 * sc
		vblock(m, gc * CFrame.new(0, R, 0), Vector3.new(R * 2 + 1.2, 1.2, 2.2), rockCol, { Name = "Shell", Solid = true })
		vblock(m, gc * CFrame.new(0, -R, 0), Vector3.new(R * 2 + 1.2, 1.2, 2.2), rockCol, { Name = "Shell", Solid = true })
		vblock(m, gc * CFrame.new(-R, 0, 0), Vector3.new(1.2, R * 2 - 1.2, 2.2), light2, { Name = "Shell", Solid = true })
		vblock(m, gc * CFrame.new(R, 0, 0), Vector3.new(1.2, R * 2 - 1.2, 2.2), light2, { Name = "Shell", Solid = true })
		local lining = vblock(m, gc * CFrame.new(0, 0, 0.8), Vector3.new(R * 2 - 1, R * 2 - 1, 0.4), ore.Color:Lerp(Color3.new(1, 1, 1), 0.15), { Name = "Lining", Mat = Enum.Material.Neon, Crystal = true })
		for k = 1, 7 do
			local at = (gc * CFrame.new(rng:NextNumber(-R + 1.2, R - 1.2), rng:NextNumber(-R + 1.2, R - 1.2), 0.5)).Position
			gem(m, at, (F.LookVector + Vector3.new(rng:NextNumber(-0.3, 0.3), rng:NextNumber(-0.2, 0.4), rng:NextNumber(-0.3, 0.3))).Unit, rng:NextNumber(1.4, 2.4) * sc, rng:NextNumber(0.5, 0.75), ore.Color, if k % 3 == 1 then ore.Glow else nil, rng:NextNumber(0, 6), "OreCrystal")
		end
		light(lining, 14, 1.3, ore.Glow)
		glints = sparkles(base, ore.Glow, 3)
	else
		-- block columns (Sapphire, Sunstone, Voidcrystal)
		local void = oreId == "Voidcrystal"
		local sun = oreId == "Sunstone"
		local count = 4 + math.min(tier - 2, 3)
		local size = 0.9 + tier * 0.2
		local top = F * CFrame.new(0, bigH, 0.6)
		for k = 1, count do
			local x = (k - (count + 1) / 2) * (bigW / count)
			local lean = (Vector3.yAxis * 1.2 - F.LookVector * -0.25 + F.RightVector * (x / bigW) * 0.9).Unit
			local col = if void and k % 2 == 0 then Color3.fromRGB(40, 22, 55) else ore.Color
			gem(m, (top * CFrame.new(x, -0.3, rng:NextNumber(-0.6, 0.6))).Position, lean, size * rng:NextNumber(1.8, 3) , size * rng:NextNumber(0.6, 0.8), col, if k % 2 == 1 then ore.Glow else nil, rng:NextNumber(0, 6), "OreCrystal")
		end
		local main = gem(m, (top * CFrame.new(0, -0.3, -0.4)).Position, Vector3.yAxis, size * 4.2, size * 1.1, ore.Color, ore.Glow, 0, "OreCrystal", { Octo = true })
		-- and a few cubes of it on the rock face
		for k = 1, 3 do
			local s = rng:NextNumber(0.7, 1.1) * sc
			vblock(m, front * CFrame.new(rng:NextNumber(-bigW / 2 + 1, bigW / 2 - 1), rng:NextNumber(0.6, bigH - 0.8), -s * 0.3), Vector3.one * s, ore.Color, { Name = "Chip", Crystal = true })
		end
		light(main, 11 + tier * 2, 1 + tier * 0.15, ore.Glow)
		glints = sparkles(base, ore.Glow, 1.5 + tier * 0.6, 0.55)
		if void then
			seam(m, front * CFrame.new(-0.4, bigH * 0.4, -0.1) * CFrame.Angles(0, 0, math.rad(25)), bigW * 0.6, ore.Glow)
			seam(m, front * CFrame.new(0.8, bigH * 0.7, -0.1) * CFrame.Angles(0, 0, math.rad(-20)), bigW * 0.4, ore.Glow)
		end
		if sun or void then
			-- a floating cube heart above the columns, with a square halo (it bobs and turns: CaveController)
			local hp = F * CFrame.new(0, bigH + size * 4.6 + 1.6, -1.2)
			local hs = 1.4 + tier * 0.1
			local heart = vblock(m, hp * CFrame.Angles(math.rad(45), math.rad(45), 0), Vector3.one * hs, if void then Color3.fromRGB(35, 10, 45) else ore.Glow,
				{ Name = "Heart", Mat = if void then Enum.Material.Glass else Enum.Material.Neon, Transparency = if void then 0.1 else nil, Crystal = true, Float = true })
			vblock(m, hp, Vector3.one * (hs * 0.55), ore.Glow, { Name = "HeartCore", Mat = Enum.Material.Neon, Crystal = true, Float = true })
			local hr = 1.7 + tier * 0.1
			for k = 0, 3 do
				local side = CFrame.Angles(0, 0, k * math.pi / 2) * CFrame.new(0, hr, 0)
				vblock(m, hp * side, Vector3.new(hr * 2 + 0.25, 0.25, 0.25), ore.Glow, { Name = "Halo", Mat = Enum.Material.Neon, Transparency = 0.35, Crystal = true, Float = true })
			end
			sparkles(heart, ore.Glow, 8, 0.6)
			light(heart, 16, 1.6, ore.Glow)
			if void then
				for k = 1, 4 do
					local a = k / 4 * math.pi * 2
					vblock(m, hp * CFrame.new(math.cos(a) * 2.4, math.sin(a * 2) * 0.4, math.sin(a) * 2.4) * CFrame.Angles(0, a, 0), Vector3.new(0.45, 0.9, 0.45), ore.Color,
						{ Name = "Shard", Mat = Enum.Material.Neon, Crystal = true, Float = true })
				end
			end
		end
	end
	if glints then
		glints:SetAttribute("BaseRate", glints.Rate)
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
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = base
	CollectionService:AddTag(m, "OreNode")
	return m
end

local function pickOre(bands, depth: number, rng: Random): string
	for _, band in bands do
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

-- v156: MiningService re-rolls the veins at run time (a new ore in each spot every server and every
-- regrow), so these two are shared with it
CaveBuilder.OreNode = oreNode
CaveBuilder.PickOre = pickOre

local function bandColor(K: Ctx, depth: number): Color3
	for _, band in K.Cave.Bands do
		if depth <= band.Upto then
			local best, bw = "Ironstone", -1
			for id, w in band.Ores do
				if w > bw then
					best, bw = id, w
				end
			end
			return Mining.Ores[best].Glow:Lerp(K.Cave.Crystal, 0.4)
		end
	end
	return K.Cave.Crystal
end

-- Timber, lanterns, carts -------------------------------------------------------------------------------

local function lantern(parent: Instance, cf: CFrame, bright: number?)
	deco(parent, cf * CFrame.new(0, 0.9, 0), Vector3.new(0.12, 1.4, 0.12), IRON, Enum.Material.Metal)
	local box = deco(parent, cf, Vector3.new(1, 1.2, 1), IRON, Enum.Material.Metal, { Transparency = 0.2 })
	local glow = deco(parent, cf, Vector3.new(0.7, 0.85, 0.7), LAMP, Enum.Material.Neon)
	deco(parent, cf * CFrame.new(0, 0.72, 0), Vector3.new(1.3, 0.25, 1.3), IRON, Enum.Material.Metal)
	light(glow, 26, bright or 1.3, LAMP)
	return box
end

local function support(parent: Instance, F: CFrame, width: number, height: number, withLamp: boolean)
	local m = Kit.Model("Support", parent)
	for _, s in { -1, 1 } do
		part(m, F * CFrame.new(s * (width / 2 - 0.6), height / 2, 0) * CFrame.Angles(0, 0, s * 0.04), Vector3.new(1.2, height, 1.2), WOOD, Enum.Material.Wood)
		deco(m, F * CFrame.new(s * (width / 2 - 2.4), height - 2.1, 0) * CFrame.Angles(0, 0, s * math.rad(45)), Vector3.new(0.6, 4, 0.6), WOOD_DARK, Enum.Material.Wood)
	end
	part(m, F * CFrame.new(0, height + 0.55, 0), Vector3.new(width, 1.2, 1.3), WOOD, Enum.Material.Wood)
	if withLamp then
		lantern(m, F * CFrame.new(width * 0.18, height - 1.6, 0))
	end
	return m
end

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

-- Theme decor -------------------------------------------------------------------------------------------

local function mushrooms(parent: Instance, base: Vector3, rng: Random, glow: Color3, big: boolean?)
	for n = 1, 3 do
		local h = rng:NextNumber(0.8, 2) * (if big then 2.2 else 1)
		local q = base + Vector3.new(rng:NextNumber(-1.4, 1.4), 0, rng:NextNumber(-1.4, 1.4))
		deco(parent, CFrame.new(q + Vector3.new(0, h / 2, 0)), Vector3.new(0.3, h, 0.3) * (if big then 1.8 else 1), Color3.fromRGB(220, 215, 200), Enum.Material.SmoothPlastic)
		local cs = rng:NextNumber(0.8, 1.3) * (if big then 2 else 1)
		local cap = deco(parent, CFrame.new(q + Vector3.new(0, h, 0)), Vector3.new(1.4, 0.5, 1.4) * cs, glow, Enum.Material.Neon)
		deco(parent, CFrame.new(q + Vector3.new(0, h + 0.4 * cs, 0)), Vector3.new(0.8, 0.35, 0.8) * cs, glow:Lerp(Color3.new(1, 1, 1), 0.3), Enum.Material.Neon)
		if n == 1 then
			light(cap, if big then 16 else 10, 0.7, glow)
		end
	end
end

local function bones(parent: Instance, at: Vector3, rng: Random, yaw: number)
	local F = CFrame.new(at) * CFrame.Angles(0, yaw, 0)
	-- a skull and a ribcage half sunk in the floor
	deco(parent, F * CFrame.new(0, 1, 0) * CFrame.Angles(0.2, 0, 0.15), Vector3.new(2.4, 1.8, 3.4), BONE, Enum.Material.Limestone)
	deco(parent, F * CFrame.new(0, 0.5, -2.2), Vector3.new(1.6, 0.8, 1.8), BONE, Enum.Material.Limestone)
	for r = 1, 5 do
		local z = 3 + r * 1.2
		for _, s in { -1, 1 } do
			deco(parent, F * CFrame.new(s * 1.2, 1.2, z) * CFrame.Angles(0, 0, s * math.rad(35)), Vector3.new(0.4, 3.2 - r * 0.2, 0.4), BONE, Enum.Material.Limestone)
		end
	end
	deco(parent, F * CFrame.new(0, 0.3, 6), Vector3.new(0.6, 0.6, 8), BONE, Enum.Material.Limestone)
end

-- v117 decor ---------------------------------------------------------------------------------------------

local ROCK_TINT = {
	Moss = Color3.fromRGB(120, 125, 110), Water = Color3.fromRGB(95, 110, 120), Bones = Color3.fromRGB(150, 140, 120),
	Rust = Color3.fromRGB(150, 110, 80), Roots = Color3.fromRGB(80, 90, 95), Lava = Color3.fromRGB(55, 45, 45),
}

-- a little group of rock spikes hanging from the ceiling, sometimes with one growing up to meet them
local function stalactites(parent: Instance, top: Vector3, floor: Vector3, rng: Random, color: Color3, tipGlow: Color3?)
	for n = 1, rng:NextInteger(2, 4) do
		local at = roofAt(top + Vector3.new(rng:NextNumber(-3, 3), 0, rng:NextNumber(-3, 3)), 0.8)
		local len = rng:NextNumber(2.2, 5.5)
		gem(parent, at, -Vector3.yAxis + Vector3.new(rng:NextNumber(-0.1, 0.1), 0, rng:NextNumber(-0.1, 0.1)), len, rng:NextNumber(0.7, 1.4), color:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.2)), if n == 1 then tipGlow else nil, rng:NextNumber(0, 6), nil, { Mat = Enum.Material.Slate })
	end
	if rng:NextNumber() < 0.4 then
		gem(parent, floorAt(floor + Vector3.new(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2)), 0.4), Vector3.yAxis, rng:NextNumber(1.8, 3.2), rng:NextNumber(0.9, 1.5), color, nil, rng:NextNumber(0, 6), nil, { Mat = Enum.Material.Slate })
	end
end

local function crate(parent: Instance, cf: CFrame, s: number)
	local c = part(parent, cf * CFrame.new(0, s / 2, 0), Vector3.one * s, WOOD, Enum.Material.WoodPlanks, { Name = "Crate" })
	for _, y in { -0.42, 0.42 } do
		deco(parent, cf * CFrame.new(0, s / 2 + y * s, 0), Vector3.new(s * 1.02, s * 0.1, s * 1.02), WOOD_DARK, Enum.Material.Wood)
	end
	return c
end

-- an abandoned miners' camp: crates, a bedroll, a lamp, a pick left leaning on the crates and a
-- cart that's lost a wheel
local function minerCamp(parent: Instance, center: Vector3, along: Vector3, rng: Random, oreColor: Color3)
	local m = Kit.Model("MinerCamp", parent)
	local side = Vector3.new(along.Z, 0, -along.X)
	local crates = center + side * 4.2
	crate(m, CFrame.new(crates) * CFrame.Angles(0, rng:NextNumber(0, 1), 0), 2.4)
	crate(m, CFrame.new(crates + along * 2.6) * CFrame.Angles(0, rng:NextNumber(0, 1), 0), 2)
	crate(m, CFrame.new(crates + Vector3.new(0, 2.4, 0) + along * 0.3) * CFrame.Angles(0, rng:NextNumber(0, 1), 0), 1.6)
	lantern(m, CFrame.new(crates + Vector3.new(0, 4.6, 0) + along * 0.3), 1.1)
	-- the pick, leaning on the crates
	local lean = CFrame.lookAt(crates - side * 1.5, crates) * CFrame.Angles(math.rad(-20), 0, 0)
	deco(m, lean * CFrame.new(0, 1.4, 0), Vector3.new(0.25, 2.8, 0.25), WOOD, Enum.Material.Wood)
	deco(m, lean * CFrame.new(0, 2.8, 0) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(0.3, 1.9, 0.3), IRON, Enum.Material.Metal)
	-- bedroll and a blanket
	local bed = center - side * 3.5
	deco(m, CFrame.lookAt(bed, bed + along) * CFrame.new(0, 0.25, 0), Vector3.new(2.2, 0.5, 5), Color3.fromRGB(120, 60, 50), Enum.Material.Fabric)
	deco(m, CFrame.lookAt(bed, bed + along) * CFrame.new(0, 0.55, -1.9), Vector3.new(1.8, 0.5, 1), Color3.fromRGB(200, 190, 160), Enum.Material.Fabric)
	-- a cold fire ring
	local fire = center + along * 3
	for k = 1, 7 do
		local a = k / 7 * math.pi * 2
		deco(m, CFrame.new(fire + Vector3.new(math.cos(a) * 1.3, 0.25, math.sin(a) * 1.3)) * CFrame.Angles(k, k * 2, 0), Vector3.new(0.7, 0.5, 0.6), Color3.fromRGB(90, 85, 85), Enum.Material.Slate)
	end
	local ember = deco(m, CFrame.new(fire + Vector3.new(0, 0.12, 0)), Vector3.new(1.6, 0.2, 1.6), Color3.fromRGB(255, 120, 40), Enum.Material.Neon, { Transparency = 0.3 })
	light(ember, 12, 0.6, Color3.fromRGB(255, 140, 60))
	-- the broken cart, tipped over with a wheel lying beside it
	local cartAt = center - along * 3.2 + side * 1.5
	cart(m, CFrame.lookAt(cartAt, cartAt + side) * CFrame.Angles(0, 0, math.rad(14)), oreColor)
	deco(m, CFrame.new(cartAt + side * 3 + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(0.3, 1.1, 1.1), IRON, Enum.Material.Metal, { Shape = Enum.PartType.Cylinder })
	return m
end

local function tarPuddle(parent: Instance, at: Vector3, r: number)
	local p = deco(parent, CFrame.new(at + Vector3.new(0, 0.08, 0)), Vector3.new(r * 1.8, 0.12, r * 1.8), Color3.fromRGB(18, 14, 16), Enum.Material.Glass, { Reflectance = 0.25 })
	return p
end

local function lavaPool(parent: Instance, at: Vector3, r: number)
	local p = deco(parent, CFrame.new(at + Vector3.new(0, 0.12, 0)), Vector3.new(r * 1.8, 0.14, r * 1.8), Color3.fromRGB(255, 110, 30), Enum.Material.Neon)
	light(p, r * 4 + 8, 1.4, Color3.fromRGB(255, 120, 50))
	local e = Instance.new("ParticleEmitter") -- glowing embers drifting off the lava
	e.Texture = VfxTextures.Glow
	e.Color = ColorSequence.new(Color3.fromRGB(255, 225, 160), Color3.fromRGB(255, 120, 40))
	e.LightEmission = 1
	e.Brightness = 3
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(1, 2)
	e.Rate = 4
	e.Speed = NumberRange.new(2, 4)
	e.SpreadAngle = Vector2.new(20, 20)
	e.EmissionDirection = Enum.NormalId.Right
	e.Parent = p
	return p
end

local function hangingRoots(parent: Instance, top: Vector3, rng: Random, glow: Color3)
	for n = 1, 4 do
		local len = rng:NextNumber(3, 7)
		local q = roofAt(top + Vector3.new(rng:NextNumber(-2.5, 2.5), 0, rng:NextNumber(-2.5, 2.5)), 0.3)
		deco(parent, CFrame.new(q - Vector3.new(0, len / 2, 0)) * CFrame.Angles(rng:NextNumber(-0.15, 0.15), 0, rng:NextNumber(-0.15, 0.15)), Vector3.new(0.25, len, 0.25), Color3.fromRGB(70, 90, 60), Enum.Material.Wood)
		local bulb = deco(parent, CFrame.new(q - Vector3.new(0, len, 0)), Vector3.one * 0.6, glow, Enum.Material.Neon)
		if n == 1 then
			light(bulb, 12, 0.7, glow)
		end
	end
end

-- The Pickaxe Stand (one at every cave mouth) ------------------------------------------------------------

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
	return model
end

-- v133: the stand goes on the first spot beside the mouth where its whole footprint is ONE flat piece
-- of open ground (no cliff, water, lava, crack, trail, road or the mine cutting under any corner).
-- It used to take the highest ground under its corners, and one corner touching the cliff lifted
-- the whole stand ~33 studs up onto a wall ledge.
local standCache: { [string]: Vector3 } = {}
local function flatSpot(p: Vector3): number?
	local h: number? = nil
	for ox = -14, 14, 4 do
		for oz = -14, 14, 4 do
			local x, z = p.X + ox, p.Z + oz
			local cell = WorldShape.CellAt(x, z)
			if (cell.Kind ~= "ground" and cell.Kind ~= "pad") or cell.Crack or cell.Volcano then
				return nil
			end
			if h and cell.H ~= h then
				return nil
			end
			h = cell.H
			if CaveBuilder.SleeveAt(x, z) or Network.PathDist(x, z) < 5 or Network.OnBridge(x, z, 2) then
				return nil
			end
		end
	end
	return h
end
local function standPos(K: Ctx): Vector3
	local c = K.Cave
	local hit = standCache[c.Id]
	if hit then
		return hit
	end
	local best: Vector3? = nil
	for _, back in { 16, 22, 28, 34, 42, 50 } do
		for _, side in { 40, -40, 48, -48, 56, -56, 34, -34, 64, -64, 72, -72 } do
			local p = c.Entrance + c.Right * side - c.InDir * back
			local h = flatSpot(p)
			if h then
				best = Vector3.new(p.X, h, p.Z)
				break
			end
		end
		if best then
			break
		end
	end
	if not best then
		warn(`[CaveBuilder] no flat spot for the {c.Id} pickaxe stand`)
		local p = c.Entrance + c.Right * 40 - c.InDir * 24
		best = Vector3.new(p.X, WorldShape.Height(p.X, p.Z), p.Z)
	end
	standCache[c.Id] = best :: Vector3
	return best :: Vector3
end
CaveBuilder.StandPos = function(caveId: string): Vector3?
	local cave = Mining.CaveById[caveId]
	return if cave then standPos(ctxOf(cave)) else nil
end

-- v157: the Pickaxe Stand is a market stall in the base's voxel style: a striped stepped awning, a
-- studded plank deck, the base's stand shell for the counter (Stands.Custom), the pickaxes on a rack on
-- the back wall, a block forge and an anvil beside the counter, crates of ore at the front.
local function buildStand(K: Ctx, parent: Instance)
	local c = K.Cave
	local sp = standPos(K)
	local gx, gz = sp.X, sp.Z
	local floorY = sp.Y + 0.6 -- (the base block sits 2.6 studs into the flat ground blocks)
	-- faces out into the valley (and a little toward the ramp)
	local face = Vector3.new(gx, floorY, gz) - c.InDir * 20 - c.Right * 6
	local F = CFrame.lookAt(Vector3.new(gx, floorY, gz), face)
	local Outpost = require(script.Parent.OutpostBuilder)
	local Stands = require(script.Parent.Stands)
	local P = Outpost.Pieces
	local C = P.Palette
	local m = Kit.Model("PickaxeStand", parent)
	m:SetAttribute("Cave", c.Id)
	m:SetAttribute("StandPos", sp)
	-- stone footing (hides small gaps under the deck), then the stall
	P.fbox(m, F, -14, -3, -9, 14, 0.2, 9, C.STONE_DARK[1], { name = "Footing" })
	P.stall(m, F, 26, 16, { C.RED_ROOF[1], C.CREAM }, "PICKAXES & FORGE", C.RED_ROOF[2])

	-- the counter (the base's stand shell) with the pickaxe rack on its back wall
	local stand, prompt = Stands.Custom(m, "Counter", F * CFrame.new(0, 0.8, 2.8), "PICKAXE STAND", { Accent = c.Crystal or C.ORANGE[1] }, function(s, SF)
		P.fbox(s, SF, -6.8, 2.4, 3.9, 6.8, 10.6, 4.3, C.WOOD[3], P.deco({ name = "PickRack" }))
		for i, id in Mining.PickaxeOrder do
			local col = (i - 1) % 3
			local row = math.floor((i - 1) / 3)
			local x = -4.5 + col * 4.5
			local y = 8.4 - row * 4.2
			local model = item(s, id, SF * CFrame.new(x, y, 3.55) * CFrame.Angles(math.rad(90), 0, 0) * CFrame.Angles(0, 0, math.rad(90)) * CFrame.new(0, 0, 1.4), 1)
			if model then
				model:SetAttribute("Showcase", true)
			end
			local pick = Mining.Pickaxes[id]
			P.fbox(s, SF, x - 1.3, y - 2.5, 3.75, x + 1.3, y - 2.1, 3.9, pick.Glow or pick.Head, P.deco({ name = "PickTag", studs = false, mat = if pick.Glow then Enum.Material.Neon else nil }))
		end
	end)
	prompt.Name = "PickaxeStand"
	prompt.ActionText = "Open Stand"
	prompt.ObjectText = "PICKAXE STAND"
	prompt.UIOffset = Vector2.new(0, 40)
	m.PrimaryPart = stand.PrimaryPart
	CollectionService:AddTag(m, "PickaxeStand")

	-- the forge (left of the counter): stone hearth, glowing coals, a stepped stone hood
	local fg = F * CFrame.new(-10.2, 0.8, 1.4)
	P.blk(m, Vector3.new(4.4, 2.8, 4.4), fg * CFrame.new(0, 1.4, 0), C.STONE[3], { name = "Forge" })
	P.blk(m, Vector3.new(4.8, 0.6, 4.8), fg * CFrame.new(0, 3.1, 0), C.STONE_DARK[1], { name = "ForgeRim" })
	local coals = P.blk(m, Vector3.new(3.2, 0.4, 3.2), fg * CFrame.new(0, 3.5, -0.2), Color3.fromRGB(255, 110, 30), P.deco({ name = "Coals", mat = Enum.Material.Neon, studs = false }))
	light(coals, 16, 1.4, Color3.fromRGB(255, 130, 50))
	VfxEmitters.Fire(coals, 1.0, nil, { Volume = true, NoSmoke = true })
	P.blk(m, Vector3.new(4.4, 1.2, 1.6), fg * CFrame.new(0, 4.3, 1.4), C.STONE[1], { name = "ForgeBack" })
	P.blk(m, Vector3.new(3.6, 1.2, 1.6), fg * CFrame.new(0, 5.5, 1.4), C.STONE[2], { name = "ForgeHood" })
	P.blk(m, Vector3.new(2.4, 5.2, 1.6), fg * CFrame.new(0, 8.7, 1.4), C.STONE[3], { name = "ForgeChimney" })
	-- bellows: a wooden block with a dark band, leaning on the hearth
	P.blk(m, Vector3.new(1.4, 1.2, 2.4), fg * CFrame.new(2.9, 0.6, -0.6), C.WOOD[2], { name = "Bellows" })
	P.blk(m, Vector3.new(1.5, 0.3, 2.5), fg * CFrame.new(2.9, 0.75, -0.6), C.IRON, P.deco({ name = "BellowsBand", studs = false }))

	-- the anvil (right of the counter) on a stump, a hammer resting on it
	local av = F * CFrame.new(10.2, 0.8, 0.6)
	P.blk(m, Vector3.new(2, 1.8, 2), av * CFrame.new(0, 0.9, 0), C.WOOD[3], { name = "Stump" })
	P.blk(m, Vector3.new(1, 0.8, 1.4), av * CFrame.new(0, 2.2, 0), C.IRON, { name = "Anvil" })
	P.blk(m, Vector3.new(1.6, 0.7, 3), av * CFrame.new(0, 2.95, 0), C.IRON, { name = "Anvil" })
	P.blk(m, Vector3.new(0.8, 0.5, 1), av * CFrame.new(0, 3.05, -2), C.IRON_LIGHT, { name = "AnvilHorn", studs = false })
	P.blk(m, Vector3.new(0.3, 0.3, 2.2), av * CFrame.new(0.3, 3.45, 0.5), C.WOOD[1], P.deco({ name = "HammerHandle", studs = false }))
	P.blk(m, Vector3.new(0.9, 0.6, 0.6), av * CFrame.new(0.3, 3.55, -0.6), C.IRON_LIGHT, P.deco({ name = "HammerHead" }))

	-- crates of ore at the front corners of the deck
	for n, x in { -10.6, 10.6 } do
		local cf = F * CFrame.new(x, 0.8, -6)
		P.crate(m, cf, 2.4)
		local ore = Mining.Ores[Mining.OreOrder[n + 2]] or Mining.Ores[Mining.OreOrder[1]]
		for k = 0, 3 do
			local ox, oz = (k % 2 - 0.5) * 1, (math.floor(k / 2) - 0.5) * 1
			P.blk(m, Vector3.new(0.9, 0.7, 0.9), cf * CFrame.new(ox, 2.75, oz), ore.Color, P.deco({ name = "Ore", mat = if k == 0 then Enum.Material.Neon else nil }))
		end
	end

	-- a sign post at the front pointing down into the cave
	local post = F * CFrame.new(12, 0, -11)
	P.blk(m, Vector3.new(1.6, 1, 1.6), post * CFrame.new(0, 0.5, 0), C.STONE_DARK[1], { name = "PostFoot" })
	P.blk(m, Vector3.new(0.8, 7, 0.8), post * CFrame.new(0, 4.5, 0), C.WOOD[3], { name = "SignPost" })
	P.board(m, post, 0, 6.6, -0.6, 7, 1.8, string.upper(c.Name) .. " ↓", C.WOOD[3], C.WOOD[2], c.Crystal)

	Kit.Reserve(gx, gz, 18)
end

-- v157: rebuild only the Pickaxe Stands in place (Edit mode). Each new stand goes where the old one
-- stood (its StandPos, or worked back from the old slate base), so nothing else moves.
function CaveBuilder.RebuildStands(): number
	local mines = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Mines")
	assert(mines, "no workspace.World.Mines")
	local n = 0
	for _, cave in Mining.Caves do
		local f = mines:FindFirstChild(cave.Id)
		if not f then
			continue
		end
		local old = f:FindFirstChild("PickaxeStand")
		if old then
			local at = old:GetAttribute("StandPos")
			if typeof(at) ~= "Vector3" then
				for _, p in old:GetChildren() do
					if p:IsA("BasePart") and (p.Size - Vector3.new(20, 3.2, 15)).Magnitude < 0.01 then
						local F = p.CFrame * CFrame.new(0, 1.6, -1) -- (it sat at F * (0, -1.6, 1))
						at = F.Position - Vector3.new(0, 0.6, 0)
						break
					end
				end
			end
			if typeof(at) == "Vector3" then
				standCache[cave.Id] = at
			end
			old:Destroy()
		end
		buildStand(ctxOf(cave), f)
		Polish.FixZFighting(f)
		n += 1
	end
	return n
end

-- Remove plants / props that ended up on a ramp or a stand.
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
	for _, cave in Mining.Caves do
		local K = ctxOf(cave)
		for t = 0, 0.5, 0.1 do
			local p = rampPoint(K, t)
			Kit.Reserve(p.X, p.Z, 18)
		end
		local sp = standPos(K)
		Kit.Reserve(sp.X, sp.Z, 18)
	end
end

-- v159 THE BLOCK CAVE ----------------------------------------------------------------------------------------
-- Every cave is built from studded blocks like the rest of the map, on a 4-stud grid in the cave's own frame:
--   floors     a 4-stud slab under every open tile, in clustered colour patches (studs on top)
--   ceilings   from the tile's ceiling up to ROOF: 26-32 in the tunnels (stepped by noise), a stepped
--              dome up to 38 in the chambers, so the roof reads as stacked blocks
--   walls      only the closed tiles that touch an open one (nothing hidden is built), in three bands:
--              a dark skirting, then two colour bands; the outer tile of a passage pokes in now and then
--              so the tunnels aren't ruler-straight; ledge blocks stick out of the walls here and there
-- The front edge starts exactly where the entrance's block sleeve ends (no overlap, no gap).
-- ROOF stays under the ground blocks' lowest skirts over a maze (CutAt: Floor + 42).
local T = 4
local ROOF = 41
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local ROCK = {
	Moss = { Wall = { rgb(92, 100, 86), rgb(108, 116, 98), rgb(80, 88, 76) }, Base = rgb(60, 66, 58), Floor = { rgb(86, 138, 70), rgb(74, 122, 62), rgb(100, 150, 80) }, Ceil = { rgb(70, 76, 68), rgb(62, 68, 60) } },
	Water = { Wall = { rgb(72, 92, 116), rgb(86, 108, 134), rgb(62, 80, 102) }, Base = rgb(46, 58, 74), Floor = { rgb(104, 118, 128), rgb(90, 104, 116), rgb(78, 132, 140) }, Ceil = { rgb(54, 66, 84), rgb(46, 58, 74) } },
	Bones = { Wall = { rgb(236, 158, 196), rgb(222, 138, 182), rgb(246, 186, 214) }, Base = rgb(190, 110, 150), Floor = { rgb(250, 240, 244), rgb(248, 214, 228), rgb(255, 232, 176) }, Ceil = { rgb(206, 124, 166), rgb(190, 110, 150) } },
	Rust = { Wall = { rgb(84, 136, 214), rgb(70, 118, 196), rgb(246, 196, 60) }, Base = rgb(214, 66, 60), Floor = { rgb(236, 238, 244), rgb(220, 224, 236) }, Ceil = { rgb(60, 100, 170), rgb(50, 86, 150) } },
	Roots = { Wall = { rgb(176, 214, 240), rgb(152, 198, 232), rgb(204, 230, 248) }, Base = rgb(120, 166, 206), Floor = { rgb(244, 247, 252), rgb(226, 238, 250) }, Ceil = { rgb(130, 178, 216), rgb(116, 162, 204) } },
	Lava = { Wall = { rgb(64, 54, 54), rgb(78, 64, 62), rgb(52, 44, 46) }, Base = rgb(40, 34, 36), Floor = { rgb(72, 60, 56), rgb(60, 50, 48) }, Ceil = { rgb(44, 36, 38), rgb(36, 30, 32) } },
}
local CRACK = rgb(255, 110, 40)

-- how far into the maze the entrance's block sleeve reaches (its last row of 4x4 ground columns)
local function sleeveEndV(cave): number
	local len = cave.Start + 6
	local horiz = math.abs(cave.InDir.X) > 0.5
	local s = if horiz then cave.InDir.X else cave.InDir.Z
	local e = if horiz then cave.Entrance.X else cave.Entrance.Z
	local best = 4
	local a, b = e + s * (len - 12), e + s * (len + 12)
	for g = math.floor(math.min(a, b) / 4) * 4 - 4, math.max(a, b) + 4, 4 do
		local along = (g + 2 - e) * s
		if along >= 4 and along <= len then
			best = math.max(best, along + 2)
		end
	end
	return best - cave.Start
end

-- which tiles are open (and how high their ceiling is) for a maze
local function caveLayout(K: Ctx, mz, seed: number)
	local cave = K.Cave
	local hw = W / 2
	local u0 = -cave.HalfW - 8
	local na = math.floor((2 * cave.HalfW + 16) / T)
	local v0 = sleeveEndV(cave)
	local vA = math.floor(v0 / T) * T
	local nb = math.ceil((cave.Depth + 8 - vA) / T)
	local open: { [number]: number } = {}
	local kinds: { [number]: string } = {}
	local chambers = {}
	for _, ch in mz.Chambers do
		local d = ch.Center - cave.Base
		table.insert(chambers, { U = d:Dot(cave.Right), V = d:Dot(cave.InDir), R = ch.Radius })
	end
	local noiseZ = (seed % 997) + 0.37
	for b = 1, nb do
		local lo, hi = math.max(v0, vA + (b - 1) * T), vA + b * T
		if hi - lo < 0.05 then
			continue
		end
		local v = (lo + hi) / 2
		for a = 1, na do
			local u = u0 + (a - 0.5) * T
			local ceil: number? = nil
			local kind = nil
			for _, ch in chambers do
				local dist = math.sqrt((u - ch.U) ^ 2 + (v - ch.V) ^ 2)
				-- (the front rows stay rock: only the throat may open onto the entrance sleeve)
				if dist <= ch.R and v >= v0 + 2 * T then
					local f = 1 - dist / ch.R
					ceil = math.max(ceil or 0, 28 + 2 * math.floor(f * 5.5))
					kind = "Chamber"
				end
			end
			local i = math.floor((u + cave.HalfW) / CELL) + 1
			local j = math.floor(v / CELL) + 1
			if not ceil and i >= 1 and i <= K.Cols and j >= 1 and j <= K.Rows then
				local du = u - ((i - 0.5) * CELL - cave.HalfW)
				local dv = v - ((j - 0.5) * CELL)
				local adu, adv = math.abs(du), math.abs(dv)
				local o = false
				if adu <= hw and adv <= hw then
					o, kind = true, "Core"
				elseif adv <= hw and du > hw then
					o, kind = mazeOpen(mz, i, j, i + 1, j), "PassU"
				elseif adv <= hw and du < -hw then
					o, kind = mazeOpen(mz, i, j, i - 1, j), "PassU"
				elseif adu <= hw and dv > hw then
					o, kind = mazeOpen(mz, i, j, i, j + 1), "PassV"
				elseif adu <= hw and dv < -hw then
					if j == 1 and i == K.EntranceI then
						o, kind = true, "Throat"
					else
						o, kind = mazeOpen(mz, i, j, i, j - 1), "PassV"
					end
				end
				if o then
					if kind == "Throat" then
						ceil = 26
					else
						local n = math.noise(u / 22, v / 22, noiseZ)
						ceil = 26 + 2 * math.clamp(math.floor((n + 0.5) * 4), 0, 3)
					end
					-- jagged walls: the outermost tile of a passage pokes in now and then
					if kind == "PassU" and adv > hw - T and VoxelKit.Hash(a, b, seed % 9973) < 0.3 then
						ceil = nil
					elseif kind == "PassV" and adu > hw - T and VoxelKit.Hash(a, b, seed % 9973 + 3) < 0.3 then
						ceil = nil
					end
				end
			end
			if ceil then
				local idx = (b - 1) * na + a
				open[idx] = math.min(ceil, 38)
				kinds[idx] = kind
			end
		end
	end
	return { Open = open, Kind = kinds, NA = na, NB = nb, U0 = u0, V0 = v0, VA = vA }
end

local function buildShell(K: Ctx, L, folder: Instance, seed: number): number
	local cave = K.Cave
	local pal = ROCK[K.Theme.Decor] or ROCK.Moss
	local na, nb = L.NA, L.NB
	local Fy = cave.Floor
	local count = 0
	local function openAt(a: number, b: number): number?
		if a < 1 or a > na or b < 1 or b > nb then
			return nil
		end
		return L.Open[(b - 1) * na + a]
	end
	local function boundary(a: number, b: number): boolean
		if a < 1 or a > na or b < 1 or b > nb or openAt(a, b) then
			return false
		end
		for da = -1, 1 do
			for db = -1, 1 do
				if openAt(a + da, b + db) then
					return true
				end
			end
		end
		return false
	end
	local function worldAt(a: number, b: number): Vector3
		local u, v = L.U0 + (a - 0.5) * T, L.VA + (b - 0.5) * T
		return cave.Base + cave.Right * u + cave.InDir * v
	end
	local chunk = Instance.new("Folder")
	local function flush()
		chunk.Parent = folder
		chunk = Instance.new("Folder")
		task.wait()
	end
	local function place(a: number, b: number, w: number, d: number, y0: number, y1: number, color: Color3, mat: Enum.Material?, name: string)
		local ulo = L.U0 + (a - 1) * T
		local uhi = ulo + w * T
		local vlo = math.max(L.V0, L.VA + (b - 1) * T)
		local vhi = L.VA + (b - 1 + d) * T
		if vhi - vlo < 0.05 then
			return
		end
		local pos = cave.Base + cave.Right * ((ulo + uhi) / 2) + cave.InDir * ((vlo + vhi) / 2)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Size = Vector3.new(uhi - ulo, y1 - y0, vhi - vlo)
		p.CFrame = CFrame.fromMatrix(Vector3.new(pos.X, (y0 + y1) / 2, pos.Z), cave.Right, Vector3.yAxis)
		p.Color = color
		p.Material = mat or Enum.Material.Plastic
		p.TopSurface = if p.Material == Enum.Material.Plastic then STUDS else Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CastShadow = false
		p.Parent = chunk
		count += 1
		if count % 400 == 0 then
			flush()
		end
	end
	local function colorIndex(n: number, a: number, b: number, scale: number, salt: number): number
		local w = worldAt(a, b)
		return VoxelKit.ClusterIndex(n, w.X, w.Z, scale, (seed % 991) + salt)
	end
	local lava = K.Theme.Decor == "Lava"
	-- floors
	for _, r in VoxelKit.Greedy(na, nb, function(a, b)
		if not openAt(a, b) then
			return nil
		end
		if lava and VoxelKit.Hash(a, b, seed % 9973 + 11) < 0.07 then
			for _, o in DIRS do
				if not openAt(a + o[1], b + o[2]) then
					return 0 -- a glowing crack in the floor along a wall
				end
			end
		end
		return colorIndex(#pal.Floor, a, b, 14, 1)
	end) do
		local k = r[5]
		if k == 0 then
			place(r[1], r[2], r[3], r[4], Fy - 4, Fy, CRACK, Enum.Material.Neon, "Crack")
		else
			place(r[1], r[2], r[3], r[4], Fy - 4, Fy, pal.Floor[k], nil, "Floor")
		end
	end
	flush()
	-- ceilings (stepped: one block from each tile's height up to the roof)
	for _, r in VoxelKit.Greedy(na, nb, function(a, b)
		local c = openAt(a, b)
		if not c then
			return nil
		end
		return c * 10 + colorIndex(#pal.Ceil, a, b, 18, 2)
	end) do
		local c = math.floor(r[5] / 10)
		place(r[1], r[2], r[3], r[4], Fy + c, Fy + ROOF, pal.Ceil[r[5] % 10], nil, "Ceiling")
	end
	flush()
	-- walls: three bands
	local bands = { { Fy - 4, Fy + 3, 0 }, { Fy + 3, Fy + 15, 16 }, { Fy + 15, Fy + ROOF, 22 } }
	for n, band in bands do
		for _, r in VoxelKit.Greedy(na, nb, function(a, b)
			if not boundary(a, b) then
				return nil
			end
			return if band[3] == 0 then 1 else colorIndex(#pal.Wall, a, b, band[3], 3 + n)
		end) do
			local color = if band[3] == 0 then pal.Base else pal.Wall[r[5]]
			place(r[1], r[2], r[3], r[4], band[1], band[2], color, nil, "Wall")
		end
		flush()
	end
	-- ledges: small studded blocks sticking out of the walls (a voxel cliff, not a flat wall)
	for b = 1, nb do
		for a = 1, na do
			if boundary(a, b) and VoxelKit.Hash(a, b, seed % 9973 + 21) < 0.16 then
				for _, o in DIRS do
					if openAt(a + o[1], b + o[2]) and L.Kind[(b + o[2] - 1) * na + a + o[1]] ~= "Throat" then
						local w = worldAt(a, b)
						local out = cave.Right * o[1] + cave.InDir * o[2]
						local along = Vector3.new(out.Z, 0, -out.X)
						local y = Fy + 3 + math.floor(VoxelKit.Hash(b, a, seed % 9973 + 5) * 6) * 3
						local depth = 1 + math.floor(VoxelKit.Hash(a + 7, b, seed % 9973) * 2)
						local p = Instance.new("Part")
						p.Name = "Ledge"
						p.Anchored = true
						p.Size = Vector3.new(T, 2, depth)
						p.CFrame = CFrame.fromMatrix(Vector3.new(w.X, y + 1, w.Z) + out * (T / 2 + depth / 2), along, Vector3.yAxis)
						p.Color = pal.Wall[1 + (a + b) % #pal.Wall]:Lerp(Color3.new(1, 1, 1), 0.08)
						p.Material = Enum.Material.Plastic
						p.TopSurface = STUDS
						p.BottomSurface = Enum.SurfaceType.Smooth
						p.CastShadow = false
						p.CanCollide = false
						p.Parent = chunk
						count += 1
						break
					end
				end
			end
		end
	end
	flush()
	return count
end

-- v159: the entrance (ramp rails and timbers, the portal at the cliff) and the Pickaxe Stand. Built once,
-- in the place; it never changes.
local function buildOutside(K: Ctx, caveFolder: Instance)
	local cave = K.Cave
	local decor = Kit.Folder("Entrance", caveFolder)

	-- clear the surface props off the ramp and the stand
	local sp = standPos(K)
	clearArea(function(p)
		local d = p - cave.Base
		local u, v = d:Dot(cave.Right), d:Dot(cave.InDir)
		local onRamp = math.abs(u) < 18 and v > -cave.Start - 10 and v < 10
		local onStand = (Vector2.new(p.X, p.Z) - Vector2.new(sp.X, sp.Z)).Magnitude < 16
		return onRamp or onStand
	end)

	-- the ramp: rails, timber frames, a mouth with a big sign
	local mt = mouthT(K)
	local prev = nil
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Include
	-- (v133: the ramp floor is ground blocks now - the block sleeve - so the rails ask those too)
	local land = workspace:FindFirstChild("Landscape")
	rayParams.FilterDescendantsInstances = if land then { workspace.Terrain, land } else { workspace.Terrain }
	local function onFloor(p: Vector3): Vector3
		local hit = workspace:Raycast(p + Vector3.new(0, 8, 0), Vector3.new(0, -16, 0), rayParams)
		return if hit then hit.Position else p
	end
	for s = 0, 24 do
		local t = s / 24
		local p = onFloor(rampPoint(K, t))
		if prev then
			rails(decor, prev, p)
		end
		prev = p
		if t >= mt - 0.02 and s % 3 == 0 then
			local q = rampPoint(K, math.min(1, t + 0.02))
			local F = CFrame.lookAt(p, Vector3.new(q.X, p.Y, q.Z))
			support(decor, F, W + 1, H - 4, s % 6 == 0)
		end
	end
	do
		-- v133 THE PORTAL: a block frame where the tunnel enters the cliff (the block sleeve's face):
		-- stacked stone pillars either side, a timber lintel with the cave's name and a keystone, two
		-- lanterns, the danger sign and a cart of ore out front. All of it stands just outside the face
		-- and is sunk half a stud into the rock, so no face of it lies on a face of the cliff.
		local th = FantasyObjects.Theme(WorldShape.BiomeAt(cave.Entrance.X, cave.Entrance.Z)) or FantasyObjects.Plain
		local along = CaveBuilder.FaceAlong(cave)
		local row = cave.Entrance + cave.InDir * (along + 2)
		local lo, hi, floorY = math.huge, -math.huge, cave.Entrance.Y
		for k = -48, 48, 4 do
			local q = row + cave.Right * k
			local cx, cz = math.floor(q.X / 4) * 4 + 2, math.floor(q.Z / 4) * 4 + 2
			local _, f = CaveBuilder.SleeveAt(cx, cz)
			if f then
				local s = (Vector3.new(cx, 0, cz) - cave.Entrance):Dot(cave.Right)
				lo, hi, floorY = math.min(lo, s - 2), math.max(hi, s + 2), f
			end
		end
		if lo > hi then
			lo, hi = -W / 2, W / 2
		end
		local w = hi - lo
		local top = floorY + SLEEVE_CH
		local O = cave.Entrance + cave.InDir * along + cave.Right * ((lo + hi) / 2)
		O = Vector3.new(O.X, floorY, O.Z)
		local F = CFrame.lookAt(O, O + cave.InDir) -- looks into the mountain: +Z is out to the valley
		local mouth = Kit.Model("Mouth", decor)
		local function blk(cf: CFrame, size: Vector3, color: Color3)
			local b = part(mouth, cf, size, color, Enum.Material.Plastic)
			b.TopSurface = Enum.SurfaceType.Studs
			return b
		end
		local stone = th.Stone or th.Pile
		for _, s in { -1, 1 } do
			-- pillar: 4-stud courses, alternating the theme's stone, a wider cap block on top
			local x = s * (w / 2 + 1)
			local y, k = -1, 0
			while y < top - floorY - 0.5 do
				local hgt = math.min(4, top - floorY - y)
				blk(F * CFrame.new(x, y + hgt / 2, 1.5), Vector3.new(3.4, hgt, 3.6), stone[(k + (if s > 0 then 1 else 0)) % #stone + 1])
				y += hgt
				k += 1
			end
			blk(F * CFrame.new(x, top - floorY + 0.6, 1.6), Vector3.new(4.8, 1.2, 4.6), th.Wood[2])
		end
		-- the lintel across the top of the opening, with a keystone
		local lintel = blk(F * CFrame.new(0, top - floorY - 1.1, 1.75), Vector3.new(w + 6.4, 3.6, 3.9), th.Wood[1])
		lintel.Name = "Lintel"
		blk(F * CFrame.new(0, top - floorY + 1.65, 1.95), Vector3.new(5, 2, 4.3), stone[1])
		local sign = part(mouth, F * CFrame.new(0, top - floorY - 1.1, 3.95), Vector3.new(16, 3, 0.5), Color3.fromRGB(40, 30, 26), Enum.Material.SmoothPlastic)
		bigSign(sign, Enum.NormalId.Back, cave.Name, cave.Crystal, Color3.fromRGB(40, 30, 26), Color3.fromRGB(15, 8, 20))
		local warn = part(mouth, F * CFrame.new(-(w / 2 + 1), 7, 3.45) * CFrame.Angles(0, 0, math.rad(-6)), Vector3.new(4.4, 2.4, 0.3), Color3.fromRGB(240, 200, 40), Enum.Material.SmoothPlastic)
		bigSign(warn, Enum.NormalId.Back, "DANGER!\nDINOS IN THE DARK", Color3.fromRGB(30, 20, 10), Color3.fromRGB(240, 200, 40), Color3.fromRGB(30, 20, 10))
		for _, s in { -1, 1 } do
			lantern(decor, F * CFrame.new(s * (w / 2 + 1), 13, 3.9), 1.6)
		end
		cart(decor, F * CFrame.new(-w / 2 + 4, 0, 7) * CFrame.Angles(0, math.rad(8), 0), cave.Crystal)
		-- the timbers, rails and cart above ground are restyled into the biome's blocks (the cave
		-- itself keeps its own look)
		for _, d in decor:GetChildren() do
			local ok, at = pcall(function()
				return if d:IsA("Model") then d:GetPivot() else (d :: BasePart).CFrame
			end)
			if ok and at.Position.Y > floorY - 14 and d ~= mouth then
				FantasyObjects.Restyle(d, th)
			end
		end
	end
	task.wait()
	buildStand(K, caveFolder)
end

-- v159: everything inside the mountain, for one maze: the block shell (workspace.World.CaveRock.<id>), dino
-- spawn points, ore veins, crystals and decor, and the map attributes. Run in the place (the cave's own
-- Seed) and again at every server start with a random seed (MiningService), so no two servers share a cave.
local function buildInside(K: Ctx, mz, caveFolder: Instance, counts, seed: number)
	local cave = K.Cave
	local theme = K.Theme.Decor
	local m = mz
	local rng = Random.new(seed + 2)
	local function isOpen(_: any, i: number, j: number, ni: number, nj: number): boolean
		return mazeOpen(mz, i, j, ni, nj)
	end
	-- the rock first (the decor below asks it where the walls and roofs are)
	local world = caveFolder:FindFirstAncestor("World") or workspace:FindFirstChild("World")
	local rockRoot = world:FindFirstChild("CaveRock")
	if not rockRoot then
		rockRoot = Instance.new("Folder")
		rockRoot.Name = "CaveRock"
		rockRoot.Parent = world
	end
	local oldRock = rockRoot:FindFirstChild(cave.Id)
	local rockF = Instance.new("Folder")
	rockF.Name = cave.Id .. "_new"
	rockF.Parent = rockRoot
	local L = caveLayout(K, mz, seed)
	local blocks = buildShell(K, L, rockF, seed)
	if oldRock then
		oldRock:Destroy()
	end
	rockF.Name = cave.Id
	rockF:SetAttribute("Blocks", blocks)
	rockF:SetAttribute("Seed", seed)
	for _, n in { "Decor", "Ores", "CaveSpawns", "DeepLift" } do
		local old = caveFolder:FindFirstChild(n)
		if old then
			old:Destroy()
		end
	end
	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = caveFolder
	local nodes = Instance.new("Folder")
	nodes.Name = "Ores"
	nodes.Parent = caveFolder
	local spawns = Instance.new("Folder")
	spawns.Name = "CaveSpawns"
	spawns.Parent = caveFolder

	local index = 0
	local drng = Random.new(seed + 117)
	local camps = 0
	for j = 1, K.Rows do
		for i = 1, K.Cols do
			local k = cellKey(i, j)
			local depth = m.Depth[k] or 0
			local p = cellPos(K, i, j)
			local chamber = m.ChamberOf[k]
			local walls = {}
			for _, v in DIRS do
				if not isOpen(K, i, j, i + v[1], j + v[2]) then
					table.insert(walls, stepDir(K, v))
				end
			end
			if depth > 0.12 then
				local s = part(spawns, CFrame.new(p + Vector3.new(0, 3, 0)), Vector3.one, Color3.new(1, 0, 0), Enum.Material.SmoothPlastic, { Name = "Spawn", Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
				s:SetAttribute("Depth", depth)
				s:SetAttribute("Cave", cave.Id)
				CollectionService:AddTag(s, "CaveSpawn")
			end
			if not chamber then
				-- ore veins: dead ends always get two (a reward for exploring), other cells sometimes
				local want = if #walls >= 3 then 2 elseif rng:NextNumber() < 0.36 then 1 else 0
				if i == K.EntranceI and j <= 1 then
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
					local side = Vector3.new(wdir.Z, 0, -wdir.X) * rng:NextNumber(-5, 5)
					local ground = p + wdir * (W / 2 - 1.4) + side
					index += 1
					local oreId = pickOre(cave.Bands, depth, rng)
					counts[oreId] = (counts[oreId] or 0) + 1
					oreNode(nodes, oreId, ground, -wdir, rng, index, cave.Id)
				end
				-- shallow tunnels: old timber; the Rust Vaults are timbered all the way down
				local timber = if theme == "Rust" then 0.45 else (if depth < 0.22 then 0.5 else 0)
				if rng:NextNumber() < timber then
					local along = if isOpen(K, i, j, i + 1, j) or isOpen(K, i, j, i - 1, j) then cave.Right else cave.InDir
					support(decor, CFrame.lookAt(p, p + along), W + 1, H - 4, rng:NextNumber() < 0.6)
				elseif rng:NextNumber() < 0.5 then
					-- a glowing crystal cluster on a wall or the ceiling
					local col = bandColor(K, depth)
					local onCeil = rng:NextNumber() < 0.35 or #walls == 0
					local base, dir
					if onCeil then
						base = roofAt(p + Vector3.new(rng:NextNumber(-5, 5), H - 1, rng:NextNumber(-5, 5)), 0.6)
						dir = -Vector3.yAxis
					else
						local wdir = walls[rng:NextInteger(1, #walls)]
						base = p + wdir * (W / 2 - 0.2) + Vector3.new(0, rng:NextNumber(3, H - 7), 0)
						dir = -wdir
						-- v118: the walls bulge (carved balls), so find where the rock really is
						local mid = Vector3.new(p.X, base.Y, p.Z)
						local hit = workspace:Raycast(mid, wdir * (W + 10), rockParams())
						if hit then
							base = hit.Position + wdir * 0.5
						end
					end
					local cl = Kit.Model("Crystals", decor)
					local main
					for n = 1, rng:NextInteger(3, 5) do
						local d = (dir + Vector3.new(rng:NextNumber(-0.6, 0.6), rng:NextNumber(-0.4, 0.6), rng:NextNumber(-0.6, 0.6))).Unit
						local c = gem(cl, base, d, rng:NextNumber(1.8, 3.6), rng:NextNumber(0.5, 0.85), col, if n == 1 then col:Lerp(Color3.new(1, 1, 1), 0.3) else nil, rng:NextNumber(0, 6))
						main = main or c
					end
					light(main, 20, 0.9, col)
				end
				-- theme touches
				if #walls > 0 then
					local wdir = walls[rng:NextInteger(1, #walls)]
					local along = Vector3.new(wdir.Z, 0, -wdir.X)
					local at = p + wdir * (W / 2 - 2) + along * rng:NextNumber(-5, 5)
					local roll = rng:NextNumber()
					if theme == "Moss" and roll < 0.45 then
						mushrooms(decor, at, rng, Color3.fromRGB(90, 240, 210))
					elseif theme == "Roots" and roll < 0.5 then
						if rng:NextNumber() < 0.5 then
							mushrooms(decor, at, rng, Color3.fromRGB(140, 255, 160), rng:NextNumber() < 0.35)
						else
							hangingRoots(decor, p + Vector3.new(rng:NextNumber(-5, 5), H - 0.5, rng:NextNumber(-5, 5)), rng, Color3.fromRGB(150, 255, 190))
						end
					elseif theme == "Bones" and roll < 0.25 then
						if rng:NextNumber() < 0.5 then
							bones(decor, at - wdir * 2, rng, rng:NextNumber(0, 6))
						else
							tarPuddle(decor, p + Vector3.new(rng:NextNumber(-5, 5), 0, rng:NextNumber(-5, 5)), rng:NextNumber(2, 4))
						end
					elseif theme == "Lava" and roll < 0.22 and depth > 0.15 then
						lavaPool(decor, at - wdir * 1.5, rng:NextNumber(1.6, 3))
					elseif theme == "Water" and roll < 0.3 then
						-- drips of light: pale blue glow-worms on the ceiling
						local top = p + Vector3.new(rng:NextNumber(-6, 6), H - 0.3, rng:NextNumber(-6, 6))
						for n = 1, 6 do
							local len = rng:NextNumber(1, 3)
							local q = roofAt(top + Vector3.new(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2)), 0.2)
							local w = deco(decor, CFrame.new(q - Vector3.new(0, len / 2, 0)), Vector3.new(0.08, len, 0.08), Color3.fromRGB(170, 230, 255), Enum.Material.Neon)
							if n == 1 then
								light(w, 12, 0.6, Color3.fromRGB(130, 200, 255))
							end
						end
					elseif theme == "Rust" and roll < 0.12 then
						cart(decor, CFrame.lookAt(p, p + cave.Right) * CFrame.new(rng:NextNumber(-3, 3), 0, 0), cave.Crystal)
					end
				end
				-- v117 (own random stream, so the ore layout above stays exactly the same)
				local tint = ROCK_TINT[theme] or Color3.fromRGB(110, 105, 100)
				if drng:NextNumber() < 0.45 then
					stalactites(decor, p + Vector3.new(drng:NextNumber(-4, 4), H - 0.4, drng:NextNumber(-4, 4)), p + Vector3.new(drng:NextNumber(-4, 4), 0, drng:NextNumber(-4, 4)), drng, tint,
						if theme == "Lava" then Color3.fromRGB(255, 110, 40) elseif theme == "Water" then Color3.fromRGB(150, 220, 255) else nil)
				end
				if (theme == "Water" or theme == "Bones" or theme == "Rust") and #walls > 0 and drng:NextNumber() < 0.12 then
					local wdir = walls[drng:NextInteger(1, #walls)]
					mushrooms(decor, p + wdir * (W / 2 - 2.2) + Vector3.new(wdir.Z, 0, -wdir.X) * drng:NextNumber(-4, 4), drng,
						if theme == "Water" then Color3.fromRGB(120, 200, 255) elseif theme == "Bones" then Color3.fromRGB(255, 200, 120) else Color3.fromRGB(255, 160, 90))
				end
				if #walls >= 3 and camps < 2 and depth > 0.15 and depth < 0.75 and drng:NextNumber() < 0.45 then
					camps += 1
					local open = cave.InDir
					for _, v in DIRS do
						if isOpen(K, i, j, i + v[1], j + v[2]) then
							open = stepDir(K, v)
						end
					end
					minerCamp(decor, p - open * 1.5, open, drng, cave.Crystal)
				end
			end
		end
		task.wait()
	end
	-- chambers: a ring of rich ore and a big glowing centrepiece
	for _, ch in m.Chambers do
		local depth = m.Depth[cellKey(ch.I, ch.J)] or 0.5
		local n = if ch.Deepest then 10 else 7
		for k = 1, n do
			local a = k / n * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			local ground = ch.Center + out * (ch.Radius - 11)
			index += 1
			local oreId = pickOre(cave.Bands, if ch.Deepest then 1 else math.min(1, depth + 0.15), rng)
			counts[oreId] = (counts[oreId] or 0) + 1
			oreNode(nodes, oreId, ground, -out, rng, index, cave.Id)
		end
		local col = bandColor(K, math.min(1, depth + 0.1))
		local cl = Kit.Model(if ch.Deepest then "HeartCrystal" else "GiantCrystals", decor)
		local main
		for k = 1, if ch.Deepest then 9 else 6 do
			local d = (Vector3.yAxis + Vector3.new(rng:NextNumber(-0.5, 0.5), 0, rng:NextNumber(-0.5, 0.5))).Unit
			local c = gem(cl, ch.Center + Vector3.new(rng:NextNumber(-2, 2), -0.5, rng:NextNumber(-2, 2)), d, rng:NextNumber(7, 15), rng:NextNumber(1.6, 2.8), col, if k <= 2 then col:Lerp(Color3.new(1, 1, 1), 0.35) else nil, rng:NextNumber(0, 6), nil, { Octo = k == 1 })
			c.CanCollide = true
			main = main or c
		end
		light(main, 44, 1.6, col)
		local hang = gem(cl, ch.Center + Vector3.new(0, ch.Radius * 1.45, 0), -Vector3.yAxis, 11, 2.6, col, col, 0)
		light(hang, 32, 0.9, col)
		if theme == "Bones" or (ch.Deepest and theme ~= "Moss") then
			bones(decor, ch.Center + Vector3.new(ch.Radius * 0.45, 0, -ch.Radius * 0.2), rng, rng:NextNumber(0, 6))
		end
		-- v117: crystal clusters growing out of the chamber floor between the ore veins
		for k = 1, if ch.Deepest then 5 else 3 do
			local a = (k + 0.5) / (if ch.Deepest then 5 else 3) * math.pi * 2 + drng:NextNumber(-0.3, 0.3)
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			local base = ch.Center + out * (ch.Radius - 5)
			local cl = Kit.Model("ChamberCrystals", decor)
			local main
			for n = 1, drng:NextInteger(3, 5) do
				local d = (Vector3.yAxis * 1.3 - out * 0.4 + Vector3.new(drng:NextNumber(-0.5, 0.5), 0, drng:NextNumber(-0.5, 0.5))).Unit
				local c = gem(cl, base + Vector3.new(drng:NextNumber(-1.2, 1.2), -0.3, drng:NextNumber(-1.2, 1.2)), d, drng:NextNumber(2.5, 6), drng:NextNumber(0.7, 1.3), col, if n == 1 then col:Lerp(Color3.new(1, 1, 1), 0.3) else nil, drng:NextNumber(0, 6))
				main = main or c
			end
			light(main, 18, 0.8, col)
		end
		-- the lair: old bones scattered round the Elder's den, whatever the cave
		if ch.Deepest then
			for k = 1, 3 do
				local a = k / 3 * math.pi * 2 + 0.6
				local at = ch.Center + Vector3.new(math.cos(a), 0, math.sin(a)) * (ch.Radius * 0.62)
				if k == 1 and theme ~= "Bones" then
					bones(decor, at, drng, drng:NextNumber(0, 6))
				else
					for n = 1, 5 do -- loose bones and a small skull
						deco(decor, CFrame.new(at + Vector3.new(drng:NextNumber(-2.5, 2.5), 0.2, drng:NextNumber(-2.5, 2.5))) * CFrame.Angles(0, drng:NextNumber(0, 6), math.rad(90)), Vector3.new(0.35, drng:NextNumber(1.6, 3), 0.35), BONE, Enum.Material.Limestone)
					end
					deco(decor, CFrame.new(at + Vector3.new(0, 0.55, 0)) * CFrame.Angles(0.2, drng:NextNumber(0, 6), 0), Vector3.new(1.2, 1, 1.6), BONE, Enum.Material.Limestone)
				end
			end
		end
		if theme == "Lava" then
			lavaPool(decor, ch.Center + Vector3.new(-ch.Radius * 0.4, 0, ch.Radius * 0.2), ch.Radius * 0.26)
		elseif theme == "Roots" or theme == "Moss" then
			for k = 1, 3 do
				local a = rng:NextNumber(0, 6)
				mushrooms(decor, ch.Center + Vector3.new(math.cos(a), 0, math.sin(a)) * (ch.Radius * 0.55), rng, if theme == "Moss" then Color3.fromRGB(90, 240, 210) else Color3.fromRGB(140, 255, 160), true)
			end
		end
		task.wait()
	end
	-- v122: inside the fantasy caves too, every old-style prop (timbers, carts, ore rocks, stalactites,
	-- bones, miner camps) becomes the biome's studded blocks; crystals, lamps and signs stay as they are
	local fth = FantasyObjects.Theme(WorldShape.BiomeAt(cave.Entrance.X, cave.Entrance.Z))
	if fth then
		FantasyObjects.Restyle(decor, fth)
		FantasyObjects.Restyle(nodes, fth)
		-- black tar puddles -> flat puddles of the theme's dark (chocolate / toy paint / meltwater)
		for _, d in decor:GetChildren() do
			if d:IsA("Part") and d.Material == Enum.Material.Glass and d.Size.Y < 0.2 and d.Color.R < 0.15 then
				d.Material = Enum.Material.SmoothPlastic
				d.Reflectance = 0
				d.Color = fth.Wood[2]
			end
		end
	end
	-- v115: the maze layout for the cave map (CaveMapUI). One char per cell, rows j = 1..Rows joined
	-- by "/": a hex digit with bit 1 = open towards i+1, 2 = open towards j+1, 4 = chamber,
	-- 8 = the deepest chamber (the guardian's lair).
	local rowsOut = {}
	for j = 1, K.Rows do
		local row = {}
		for i = 1, K.Cols do
			local k = cellKey(i, j)
			local v = 0
			if isOpen(K, i, j, i + 1, j) then
				v += 1
			end
			if isOpen(K, i, j, i, j + 1) then
				v += 2
			end
			local ch = m.ChamberOf[k]
			if ch then
				v += 4
				if ch.Deepest then
					v += 8
				end
			end
			table.insert(row, string.format("%x", v))
		end
		table.insert(rowsOut, table.concat(row))
	end
	caveFolder:SetAttribute("Map", table.concat(rowsOut, "/"))
	caveFolder:SetAttribute("EntranceI", K.EntranceI)
	for _, ch in m.Chambers do
		if ch.Deepest then
			caveFolder:SetAttribute("LairCenter", ch.Center)
			caveFolder:SetAttribute("LairRadius", ch.Radius)
		end
	end
	caveFolder:SetAttribute("Seed", seed)
end

-- v159: the place's old caves kept the portal, rails and timbers in Decor; move them to Entrance so a
-- fresh inside never takes them away
local function splitEntrance(cave, caveFolder: Instance)
	local decor = caveFolder:FindFirstChild("Decor")
	if not decor then
		return
	end
	local ent = caveFolder:FindFirstChild("Entrance")
	if not ent then
		ent = Instance.new("Folder")
		ent.Name = "Entrance"
		ent.Parent = caveFolder
	end
	for _, d in decor:GetChildren() do
		local ok, at = pcall(function()
			return if d:IsA("Model") then d:GetPivot().Position elseif d:IsA("BasePart") then d.Position else nil
		end)
		if ok and at and (at - cave.Base):Dot(cave.InDir) < 6 then
			d.Parent = ent
		end
	end
end

-- Builds a cave's inside for `seed` (default: the cave's own Seed). Returns the ore counts.
function CaveBuilder.Generate(cave, seed: number?): { [string]: number }
	seed = seed or cave.Seed
	local K = ctxOf(cave)
	local world = workspace:FindFirstChild("World")
	local mines = world and world:FindFirstChild("Mines")
	local caveFolder = mines and mines:FindFirstChild(cave.Id)
	assert(caveFolder, `no workspace.World.Mines.{cave.Id}`)
	splitEntrance(cave, caveFolder)
	local mz = if seed == cave.Seed then maze(K) else buildMaze(K, seed :: number)
	local counts = {}
	buildInside(K, mz, caveFolder, counts, seed :: number)
	-- (the flicker pass runs after everything else is in: MiningService, or Polish.FinishWorld in Edit)
	return counts
end

function CaveBuilder.Build(world: Instance)
	local folder = world:FindFirstChild("Mines")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Mines"
		folder.Parent = world
	end
	local counts = {}
	local perCave = {}
	for _, cave in Mining.Caves do
		local K = ctxOf(cave)
		local caveFolder = folder:FindFirstChild(cave.Id)
		if not caveFolder then
			caveFolder = Instance.new("Folder")
			caveFolder.Name = cave.Id
			caveFolder.Parent = folder
		end
		if not caveFolder:FindFirstChild("PickaxeStand") then
			buildOutside(K, caveFolder)
		end
		local c = CaveBuilder.Generate(cave, cave.Seed)
		local n = 0
		for id, v in c do
			counts[id] = (counts[id] or 0) + v
			n += v
		end
		perCave[cave.Id] = n
	end
	folder:SetAttribute("OreCounts", game:GetService("HttpService"):JSONEncode(counts))
	folder:SetAttribute("PerCave", game:GetService("HttpService"):JSONEncode(perCave))
	return counts, perCave
end

function CaveBuilder.BuildAll()
	CaveBuilder.Carve()
	local world = workspace:FindFirstChild("World") or Instance.new("Folder")
	world.Name = "World"
	world.Parent = workspace
	return CaveBuilder.Build(world)
end

return CaveBuilder
