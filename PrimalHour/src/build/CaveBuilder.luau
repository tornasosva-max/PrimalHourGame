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

local function maze(K: Ctx)
	if K.Maze then
		return K.Maze
	end
	local COLS, ROWS = K.Cols, K.Rows
	local cave = K.Cave
	local rng = Random.new(cave.Seed)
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
			table.insert(chambers, { I = i, J = j, Center = center, Radius = if deepest then 44 else 36 + rng:NextNumber() * 4, Deepest = deepest, Index = n })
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
	K.Maze = { Edges = edges, Depth = depth, Chambers = chambers, ChamberOf = chamberOf }
	return K.Maze
end

local function isOpen(K: Ctx, i, j, ni, nj): boolean
	return maze(K).Edges[edgeKey(cellKey(i, j), cellKey(ni, nj))] == true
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
		for k, rp in e.Ramp do
			if (Vector3.new(rp.X, 0, rp.Z) - p).Magnitude < W / 2 + 9 then
				local t = (k - 1) / 60
				best = math.max(best or -math.huge, rp.Y + (if t <= e.MouthT + 0.2 then 32 else H + 5))
			end
		end
	end
	return best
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

local function carveCave(K: Ctx)
	local terrain = workspace.Terrain
	local cave = K.Cave
	local WALL, FLOOR = K.Theme.Wall, K.Theme.Floor
	local m = maze(K)
	-- 1. fill the mountain solid under the whole cave (+ the ramp)
	local corners = {
		cave.Base + cave.Right * (cave.HalfW + 48) + cave.InDir * (cave.Depth + 48),
		cave.Base - cave.Right * (cave.HalfW + 48) + cave.InDir * (cave.Depth + 48),
		cave.Base + cave.Right * (cave.HalfW + 48) - cave.InDir * (cave.Start + 16),
		cave.Base - cave.Right * (cave.HalfW + 48) - cave.InDir * (cave.Start + 16),
	}
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, p in corners do
		x0, x1 = math.min(x0, p.X), math.max(x1, p.X)
		z0, z1 = math.min(z0, p.Z), math.max(z1, p.Z)
	end
	local S = 8
	local bottom = cave.Floor - 24
	for x = x0, x1, S do
		for z = z0, z1, S do
			-- v122: the lowest ground within one cell around, not just under the corners: smooth terrain
			-- bulges ~1 stud past its voxels, so rock filled right up to a cliff's hollow block face
			-- showed through it as a grey coat; now the rock stays a cell back from every face
			local h = math.huge
			for ox = -S, 2 * S, S do
				for oz = -S, 2 * S, S do
					h = math.min(h, WorldShape.Height(x + ox, z + oz))
				end
			end
			local top = math.min(h - 6, 160) -- (6 under the ground blocks: the drawn rock bulges past its voxels)
			if top > bottom then
				terrain:FillBlock(CFrame.new(x + S / 2, (top + bottom) / 2, z + S / 2), Vector3.new(S, top - bottom, S), WALL)
			end
		end
		task.wait()
	end
	-- 2. corridors: every cell, every open passage between two cells
	local rng = Random.new(cave.Seed + 1)
	for j = 1, K.Rows do
		for i = 1, K.Cols do
			local p = cellPos(K, i, j)
			terrain:FillBlock(CFrame.new(p + Vector3.new(0, H / 2, 0)), Vector3.new(W, H, W), Air)
			for _, v in { { 1, 0 }, { 0, 1 } } do
				if isOpen(K, i, j, i + v[1], j + v[2]) then
					local q = cellPos(K, i + v[1], j + v[2])
					local d = q - p
					local mid = (p + q) / 2 + Vector3.new(0, H / 2, 0)
					local size = if math.abs(d.X) > 1 then Vector3.new(CELL + W, H, W) else Vector3.new(W, H, CELL + W)
					terrain:FillBlock(CFrame.new(mid), size, Air)
					terrain:FillBall(mid + Vector3.new(rng:NextNumber(-2, 2), H * 0.22, rng:NextNumber(-2, 2)), W * 0.62, Air)
				end
			end
			-- lumpy, rounded ceilings and wider "rooms" where corridors cross
			terrain:FillBall(p + Vector3.new(rng:NextNumber(-3, 3), H * 0.55 + rng:NextNumber(-1, 3), rng:NextNumber(-3, 3)), W * 0.75, Air)
		end
		task.wait()
	end
	-- 3. domed chambers with a flat floor
	for _, ch in m.Chambers do
		local r = ch.Radius
		terrain:FillBall(ch.Center + Vector3.new(0, r * 0.6, 0), r, Air)
		terrain:FillCylinder(CFrame.new(ch.Center - Vector3.new(0, 10, 0)), 20, r + 2, WALL)
		task.wait()
	end
	-- 4. the ramp down from the valley
	local steps = 60
	for s = 0, steps do
		local t = s / steps
		local p = rampPoint(K, t)
		local q = rampPoint(K, math.min(1, t + 1 / steps))
		local dir = Vector3.new(q.X - p.X, 0, q.Z - p.Z)
		local cf = CFrame.lookAt(p, p + (if dir.Magnitude > 0.01 then dir else cave.InDir))
		terrain:FillBlock(cf * CFrame.new(0, H / 2 + 1, 0), Vector3.new(W + 2, H + 2, 6), Air)
		terrain:FillBlock(cf * CFrame.new(0, -2, 0), Vector3.new(W + 2, 4, 6), FLOOR)
	end
	local mt = mouthT(K)
	local mp = rampPoint(K, mt)
	for k = 0, 3 do
		local p = rampPoint(K, math.min(1, mt + k * 0.035))
		terrain:FillBall(p + Vector3.new(0, 14 - k * 1.5, 0) - cave.InDir * 2, 15 - k * 1.5, Air)
	end
	terrain:FillBlock(CFrame.lookAt(mp, mp + cave.InDir) * CFrame.new(0, -2, 0), Vector3.new(W + 8, 4, 16), FLOOR)
	task.wait()
	-- 5. floors, stalactites, crystal veins, theme touches
	for j = 1, K.Rows do
		for i = 1, K.Cols do
			local p = cellPos(K, i, j)
			terrain:FillBlock(CFrame.new(p - Vector3.new(0, 1.5, 0)), Vector3.new(W + 4, 3, W + 4), FLOOR)
			for _, v in { { 1, 0 }, { 0, 1 } } do
				if isOpen(K, i, j, i + v[1], j + v[2]) then
					local q = cellPos(K, i + v[1], j + v[2])
					local d = q - p
					local size = if math.abs(d.X) > 1 then Vector3.new(CELL, 3, W + 4) else Vector3.new(W + 4, 3, CELL)
					terrain:FillBlock(CFrame.new((p + q) / 2 - Vector3.new(0, 1.5, 0)), size, FLOOR)
				end
			end
			local depth = m.Depth[cellKey(i, j)] or 0
			if rng:NextNumber() < 0.5 then
				local top = p + Vector3.new(rng:NextNumber(-6, 6), H + 1, rng:NextNumber(-6, 6))
				local len = rng:NextInteger(3, 6)
				for k = 0, len do
					terrain:FillBall(top - Vector3.new(0, k * 2.2, 0), 2.8 * (1 - k / (len + 1)) + 0.6, WALL)
				end
			end
			if depth > 0.45 and rng:NextNumber() < 0.35 then
				local v = DIRS[rng:NextInteger(1, 4)]
				local wall = p + stepDir(K, v) * (W / 2 + 1.5) + Vector3.new(0, rng:NextNumber(4, H - 5), 0)
				terrain:FillBall(wall, 3.6, VEIN)
			end
			-- Magma Depths: glowing lava cracks along the floor edges
			if K.Theme.Decor == "Lava" and rng:NextNumber() < 0.5 then
				local v = DIRS[rng:NextInteger(1, 4)]
				if not isOpen(K, i, j, i + v[1], j + v[2]) then
					local side = stepDir(K, v)
					local along = Vector3.new(side.Z, 0, -side.X)
					for k = -2, 2 do
						terrain:FillBall(p + side * (W / 2 - 1.5) + along * (k * 2.2 + rng:NextNumber(-0.6, 0.6)) - Vector3.new(0, 0.6, 0), 1.5, Enum.Material.CrackedLava)
					end
				end
			end
		end
		task.wait()
	end
	-- chambers: stalagmites; water pools in the Drowned Grotto
	for _, ch in m.Chambers do
		for k = 1, 8 do
			local a = k / 8 * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
			local base = ch.Center + Vector3.new(math.cos(a), 0, math.sin(a)) * (ch.Radius - 7)
			local len = rng:NextInteger(3, 7)
			for s = 0, len do
				terrain:FillBall(base + Vector3.new(0, s * 2.2, 0), 3.2 * (1 - s / (len + 1)) + 0.5, WALL)
			end
		end
		if K.Theme.Decor == "Water" then
			terrain:FillCylinder(CFrame.new(ch.Center + Vector3.new(ch.Radius * 0.35, -1.2, 0)), 2.4, ch.Radius * 0.4, Air)
			terrain:FillCylinder(CFrame.new(ch.Center + Vector3.new(ch.Radius * 0.35, -1.6, 0)), 1.6, ch.Radius * 0.4, Enum.Material.Water)
		elseif K.Theme.Decor == "Lava" then
			terrain:FillCylinder(CFrame.new(ch.Center + Vector3.new(-ch.Radius * 0.4, -0.9, ch.Radius * 0.2)), 2, ch.Radius * 0.26, Enum.Material.CrackedLava)
		end
	end
end

function CaveBuilder.Carve()
	CaveBuilder.ApplyColors()
	-- (v121: TerrainBuilder clears all terrain first, so no old mine needs filling back in)
	for _, cave in Mining.Caves do
		carveCave(ctxOf(cave))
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

-- v118: the tunnel roofs are carved lumpy (balls of air above the corridor), so the roof is rarely at
-- exactly H. Anything that hangs from it asks the terrain where the rock really is (no floating rock).
local TERRAIN_ONLY = RaycastParams.new()
TERRAIN_ONLY.FilterType = Enum.RaycastFilterType.Include
TERRAIN_ONLY.FilterDescendantsInstances = { workspace.Terrain }
TERRAIN_ONLY.IgnoreWater = true

-- the roof straight above `p` (pushed `sink` studs up into the rock), or `p` if there is none
local function roofAt(p: Vector3, sink: number?): Vector3
	local from = Vector3.new(p.X, p.Y - 12, p.Z)
	local hit = workspace:Raycast(from, Vector3.new(0, 70, 0), TERRAIN_ONLY)
	return if hit then hit.Position + Vector3.new(0, sink or 0.5, 0) else p
end

-- the floor straight below `p` (pulled `sink` studs down into the ground), or `p` if there is none
local function floorAt(p: Vector3, sink: number?): Vector3
	local hit = workspace:Raycast(p + Vector3.new(0, 5, 0), Vector3.new(0, -16, 0), TERRAIN_ONLY)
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

-- A cut gem: a glassy eight-sided prism with a glowing core and a pointed tip. Returns the body.
local function gem(parent: Instance, base: Vector3, dir: Vector3, length: number, width: number, color: Color3, glow: Color3?, spin: number, tag: string?, opts: { Octo: boolean?, Mat: Enum.Material? }?): BasePart
	local o = opts or {}
	local mat = o.Mat or Enum.Material.Glass
	local frame = frameAlong(base, dir, spin)
	local bodyH = length * 0.7
	local glass = { Transparency = if mat == Enum.Material.Glass then 0.22 else 0, Reflectance = if mat == Enum.Material.Glass then 0.12 else 0 }
	local parts = {}
	local body = deco(parent, frame * CFrame.new(0, bodyH / 2, 0), Vector3.new(width, bodyH, width), color, mat, table.clone(glass))
	table.insert(parts, body)
	if o.Octo then
		table.insert(parts, deco(parent, frame * CFrame.new(0, bodyH / 2, 0) * CFrame.Angles(0, math.rad(45), 0), Vector3.new(width * 0.98, bodyH * 0.98, width * 0.98), color, mat, table.clone(glass)))
	end
	if glow then
		table.insert(parts, deco(parent, frame * CFrame.new(0, bodyH * 0.48, 0), Vector3.new(width * 0.42, bodyH * 0.86, width * 0.42), glow, Enum.Material.Neon))
	end
	-- the tip: two crossed roofs = a four-sided point
	local tipH = length * 0.3
	local tipCf = frame * CFrame.new(0, bodyH + tipH / 2 - 0.02, 0)
	for _, rot in { 0, math.pi / 2 } do
		local r = tipCf * CFrame.Angles(0, rot, 0)
		table.insert(parts, deco(parent, r * CFrame.new(0, 0, -width / 4), Vector3.new(width, tipH, width / 2), color, mat, { ClassName = "WedgePart", Transparency = glass.Transparency, Reflectance = glass.Reflectance }))
		table.insert(parts, deco(parent, r * CFrame.new(0, 0, width / 4) * CFrame.Angles(0, math.pi, 0), Vector3.new(width, tipH, width / 2), color, mat, { ClassName = "WedgePart", Transparency = glass.Transparency, Reflectance = glass.Reflectance }))
	end
	if tag then
		for _, p in parts do
			CollectionService:AddTag(p, tag)
		end
	end
	return body
end

-- Ore veins ---------------------------------------------------------------------------------------------
-- v114: every ore looks like its own thing, big and shiny, so it's worth walking over to:
--   Ironstone  a rusty boulder studded with metal nuggets and glowing orange seams
--   Jade       smooth green jade pebbles bulging out of a mossy rock, a few small points
--   Sapphire   a fan of tall blue crystal spires with icy cores
--   Amethyst   a cracked-open geode: a rock shell full of purple points
--   Sunstone   golden crystals around a floating little sun with a halo
--   Voidcrystal obsidian spikes with pink veins round a hovering void orb and floating shards

local function rock(m: Model, cf: CFrame, s: number, color: Color3, rng: Random)
	return part(m, cf * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), rng:NextNumber(0, 6)), Vector3.new(s, s * rng:NextNumber(0.7, 0.95), s * rng:NextNumber(0.8, 1.1)), color, Enum.Material.Slate, { Name = "Rock" })
end

local function seam(m: Model, cf: CFrame, len: number, color: Color3)
	local p = deco(m, cf, Vector3.new(0.22, len, 0.22), color, Enum.Material.Neon, { Name = "Seam" })
	CollectionService:AddTag(p, "OreCrystal")
	return p
end

local function oreNode(parent: Instance, oreId: string, ground: Vector3, normal: Vector3, rng: Random, index: number, caveId: string)
	local ore = Mining.Ores[oreId]
	local tier = table.find(Mining.OreOrder, oreId) or 1
	-- v114: sit on the real (smoothed) terrain floor, not the cell's nominal height, so veins never
	-- sink into the floor or hide in the grass
	do
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { workspace.Terrain }
		local probe = ground + Vector3.new(normal.X, 0, normal.Z).Unit * 2
		local hit = workspace:Raycast(probe + Vector3.new(0, 8, 0), Vector3.new(0, -16, 0), params)
		if hit then
			ground = Vector3.new(ground.X, hit.Position.Y - 0.2, ground.Z)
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
	local out = F.LookVector
	local up = Vector3.yAxis
	local center = F * CFrame.new(0, 1.8, -0.6)
	local glints = nil
	-- loose pebbles round the foot of every vein
	for k = 1, 4 do
		local s = rng:NextNumber(0.5, 1.1)
		deco(m, F * CFrame.new(rng:NextNumber(-3, 3), s * 0.3, rng:NextNumber(-3.2, -1)) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0), Vector3.new(s, s * 0.7, s), if k % 2 == 0 then ore.Rock else ore.Color:Lerp(ore.Rock, 0.5), Enum.Material.Slate)
	end
	if oreId == "Ironstone" then
		for k = 1, 4 do
			local s = rng:NextNumber(3.2, 4.6)
			rock(m, F * CFrame.new(rng:NextNumber(-2, 2), s * 0.3, rng:NextNumber(-0.5, 1.6)), s, ore.Rock:Lerp(Color3.fromRGB(120, 80, 60), 0.25), rng)
		end
		for k = 1, 10 do
			local p = center * CFrame.new(rng:NextNumber(-2.2, 2.2), rng:NextNumber(-1.2, 1.8), rng:NextNumber(-1.1, 0.2))
			local s = rng:NextNumber(0.7, 1.4)
			local nug = deco(m, p * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0), Vector3.new(s, s * 0.75, s), if k % 3 == 0 then Color3.fromRGB(205, 210, 215) else ore.Color, if k % 3 == 0 then Enum.Material.Metal else Enum.Material.CorrodedMetal, { Name = "Nugget", Reflectance = if k % 3 == 0 then 0.25 else 0 })
			CollectionService:AddTag(nug, "OreCrystal")
		end
		for k = 1, 3 do
			seam(m, center * CFrame.new(rng:NextNumber(-1.6, 1.6), rng:NextNumber(-0.6, 1), -1.15) * CFrame.Angles(0, 0, rng:NextNumber(-1, 1)), rng:NextNumber(1.6, 2.6), ore.Glow)
		end
		light(base, 11, 0.8, ore.Glow)
		glints = sparkles(base, Color3.fromRGB(255, 230, 200), 1.5)
	elseif oreId == "Jade" then
		for k = 1, 3 do
			local s = rng:NextNumber(3, 4.2)
			rock(m, F * CFrame.new(rng:NextNumber(-1.8, 1.8), s * 0.3, rng:NextNumber(0, 1.6)), s, ore.Rock, rng)
		end
		for k = 1, 6 do
			local s = rng:NextNumber(1, 1.9)
			local p = center * CFrame.new(rng:NextNumber(-2, 2), rng:NextNumber(-1, 1.5), rng:NextNumber(-1.2, 0))
			local lump = deco(m, p, Vector3.new(s, s * 0.85, s), ore.Color, Enum.Material.Glass, { Shape = Enum.PartType.Ball, Name = "Jade", Transparency = 0.15, Reflectance = 0.1 })
			CollectionService:AddTag(lump, "OreCrystal")
			local core = deco(m, p, Vector3.one * s * 0.45, ore.Glow, Enum.Material.Neon, { Shape = Enum.PartType.Ball })
			CollectionService:AddTag(core, "OreCrystal")
		end
		for k = 1, 3 do
			gem(m, center.Position + out * 0.3 + Vector3.new(rng:NextNumber(-1.5, 1.5), 0.5, rng:NextNumber(-1, 1)), (out * 0.5 + up + Vector3.new(rng:NextNumber(-0.4, 0.4), 0, rng:NextNumber(-0.4, 0.4))).Unit, rng:NextNumber(1.8, 2.6), 0.6, ore.Color, ore.Glow, rng:NextNumber(0, 6), "OreCrystal")
		end
		light(base, 12, 0.9, ore.Glow)
		glints = sparkles(base, ore.Glow, 2)
	elseif oreId == "Amethyst" then
		-- a cracked-open geode: a cup of rock with the open side facing the tunnel
		local gc = F * CFrame.new(0, 2.2, -0.4)
		for k = 0, 7 do
			local a = k / 8 * math.pi * 2
			local cf = gc * CFrame.Angles(0, 0, a) * CFrame.new(0, 2.4, 0.4) * CFrame.Angles(math.rad(-25), 0, 0)
			part(m, cf, Vector3.new(2.6, 1.3, 2.6), ore.Rock, Enum.Material.Slate, { Name = "Shell" })
		end
		part(m, gc * CFrame.new(0, 0, 1.3), Vector3.new(5, 5, 1.2), ore.Rock, Enum.Material.Slate, { Name = "Back" })
		deco(m, gc * CFrame.new(0, 0, 0.6), Vector3.new(4.2, 4.2, 0.3), ore.Color:Lerp(Color3.new(1, 1, 1), 0.15), Enum.Material.Neon, { Name = "Lining" })
		for k = 1, 9 do
			local a = rng:NextNumber(0, math.pi * 2)
			local r = rng:NextNumber(0.4, 1.8)
			local at = (gc * CFrame.new(math.cos(a) * r, math.sin(a) * r, 0.4)).Position
			local dir = (out * 1.2 + (at - gc.Position) * 0.6).Unit
			gem(m, at, dir, rng:NextNumber(1.3, 2.4), rng:NextNumber(0.45, 0.7), ore.Color, if k % 3 == 1 then ore.Glow else nil, rng:NextNumber(0, 6), "OreCrystal")
		end
		local lining = m:FindFirstChild("Lining") :: BasePart
		CollectionService:AddTag(lining, "OreCrystal")
		light(lining, 14, 1.3, ore.Glow)
		glints = sparkles(base, ore.Glow, 3)
	else
		-- crystal clusters (Sapphire, Sunstone, Voidcrystal)
		local void = oreId == "Voidcrystal"
		local sun = oreId == "Sunstone"
		local rockColor = if void then Color3.fromRGB(30, 22, 38) else ore.Rock
		for k = 1, 4 do
			local s = rng:NextNumber(2.6, 4) * (1 + tier * 0.05)
			rock(m, F * CFrame.new(rng:NextNumber(-1.8, 1.8), s * 0.25, rng:NextNumber(0, 1.6)), s, rockColor, rng)
		end
		local count = 5 + math.min(tier - 2, 3)
		local size = 0.9 + tier * 0.2
		for k = 1, count do
			local a = (k / count) * math.pi * 2 + rng:NextNumber(-0.4, 0.4)
			local spread = Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(0.25, 0.75)
			local dir = (out * 0.55 + up * 0.95 + spread).Unit
			local col = if void and k % 2 == 0 then Color3.fromRGB(40, 22, 55) else ore.Color
			gem(m, center.Position + spread * 1.6 + out * 0.4 - Vector3.new(0, 0.6, 0), dir, size * rng:NextNumber(1.8, 3.2), size * rng:NextNumber(0.5, 0.7), col, if k % 2 == 1 then ore.Glow else nil, rng:NextNumber(0, 6), "OreCrystal")
		end
		local main = gem(m, center.Position + out * 0.6 - Vector3.new(0, 0.6, 0), (out * 0.3 + up).Unit, size * 4.4, size * 1.05, ore.Color, ore.Glow, rng:NextNumber(0, 6), "OreCrystal", { Octo = true })
		light(main, 11 + tier * 2, 1 + tier * 0.15, ore.Glow)
		glints = sparkles(base, ore.Glow, 1.5 + tier * 0.6, 0.55)
		if void then
			for k = 1, 3 do
				seam(m, center * CFrame.new(rng:NextNumber(-1.8, 1.8), rng:NextNumber(-1.2, 0.2), -0.8) * CFrame.Angles(0, 0, rng:NextNumber(-1.2, 1.2)), rng:NextNumber(1.4, 2.4), ore.Glow)
			end
		end
		if sun or void then
			-- a floating heart above the cluster (it bobs and turns: CaveController)
			local hp = center * CFrame.new(0, 3.6 + tier * 0.2, -1.4)
			local heart = deco(m, hp, Vector3.one * (1.3 + tier * 0.1), if void then Color3.fromRGB(35, 10, 45) else ore.Glow, if void then Enum.Material.Glass else Enum.Material.Neon, { Shape = Enum.PartType.Ball, Name = "Heart", Transparency = if void then 0.1 else 0 })
			CollectionService:AddTag(heart, "OreCrystal")
			CollectionService:AddTag(heart, "OreFloat")
			local inner = deco(m, hp, Vector3.one * (0.7 + tier * 0.05), ore.Glow, Enum.Material.Neon, { Shape = Enum.PartType.Ball, Name = "HeartCore" })
			CollectionService:AddTag(inner, "OreCrystal")
			CollectionService:AddTag(inner, "OreFloat")
			-- a thin glowing halo round it
			local halo = deco(m, hp * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(0.08, 3.2, 3.2), ore.Glow, Enum.Material.Neon, { Shape = Enum.PartType.Cylinder, Name = "Halo", Transparency = 0.45 })
			CollectionService:AddTag(halo, "OreCrystal")
			CollectionService:AddTag(halo, "OreFloat")
			sparkles(heart, ore.Glow, 8, 0.6)
			light(heart, 16, 1.6, ore.Glow)
			if void then
				for k = 1, 4 do
					local a = k / 4 * math.pi * 2
					local sh = deco(m, hp * CFrame.new(math.cos(a) * 2.2, math.sin(a * 2) * 0.4, math.sin(a) * 2.2) * CFrame.Angles(a, a * 2, 0), Vector3.new(0.35, 0.9, 0.35), ore.Color, Enum.Material.Neon, { Name = "Shard" })
					CollectionService:AddTag(sh, "OreCrystal")
					CollectionService:AddTag(sh, "OreFloat")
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
		local cap = deco(parent, CFrame.new(q + Vector3.new(0, h, 0)), Vector3.new(1.3, 0.6, 1.3) * rng:NextNumber(0.8, 1.3) * (if big then 2 else 1), glow, Enum.Material.Neon, { Shape = Enum.PartType.Ball })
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
	local p = deco(parent, CFrame.new(at + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(0.12, r * 2, r * 2), Color3.fromRGB(18, 14, 16), Enum.Material.Glass, { Shape = Enum.PartType.Cylinder, Reflectance = 0.25 })
	return p
end

local function lavaPool(parent: Instance, at: Vector3, r: number)
	local p = deco(parent, CFrame.new(at + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(0.14, r * 2, r * 2), Color3.fromRGB(255, 110, 30), Enum.Material.Neon, { Shape = Enum.PartType.Cylinder })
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
		local bulb = deco(parent, CFrame.new(q - Vector3.new(0, len, 0)), Vector3.one * 0.6, glow, Enum.Material.Neon, { Shape = Enum.PartType.Ball })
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
end

local function standPos(K: Ctx): Vector3
	local c = K.Cave
	return c.Entrance + c.Right * 34 - c.InDir * 6
end

local function buildStand(K: Ctx, parent: Instance)
	local c = K.Cave
	local sp = standPos(K)
	local gx, gz = sp.X, sp.Z
	local top = -math.huge
	for x = -10, 10, 2.5 do
		for z = -8, 8, 2.5 do
			top = math.max(top, Kit.GroundY(gx + x, gz + z))
		end
	end
	local floorY = top + 0.6
	-- faces out into the valley (and a little toward the ramp)
	local face = Vector3.new(gx, floorY, gz) - c.InDir * 20 - c.Right * 6
	local F = CFrame.lookAt(Vector3.new(gx, floorY, gz), face)
	local m = Kit.Model("PickaxeStand", parent)
	m:SetAttribute("Cave", c.Id)
	part(m, F * CFrame.new(0, -1.6, 1), Vector3.new(20, 3.2, 15), Color3.fromRGB(70, 62, 60), Enum.Material.Slate)
	part(m, F * CFrame.new(0, -0.05, 1), Vector3.new(19, 0.3, 14), Color3.fromRGB(120, 92, 60), Enum.Material.WoodPlanks)
	for k = 0, 6 do
		part(m, F * CFrame.new(0, 0.7 + k * 1.35, 7.6) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(1.3, 18, 1.3), if k % 2 == 0 then WOOD else WOOD_DARK, Enum.Material.Wood, { Shape = Enum.PartType.Cylinder })
	end
	for _, x in { -8.8, 8.8 } do
		for _, z in { -5.2, 7.6 } do
			part(m, F * CFrame.new(x, 5.2, z), Vector3.new(1.2, 10.4, 1.2), WOOD_DARK, Enum.Material.Wood)
		end
	end
	local ang = math.rad(14)
	for k = 0, 6 do
		local x = -9.6 + 1.4 + k * 2.8
		part(m, F * CFrame.new(x, 11.3, 1.2) * CFrame.Angles(ang, 0, 0), Vector3.new(2.8, 0.5, 15.2), if k % 2 == 0 then Color3.fromRGB(210, 120, 40) else Color3.fromRGB(70, 50, 40), Enum.Material.Fabric)
	end
	part(m, F * CFrame.new(0, 10.5, -5.6), Vector3.new(19.6, 0.8, 0.8), WOOD_DARK, Enum.Material.Wood)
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
	for i, id in Mining.PickaxeOrder do
		local col = (i - 1) % 3
		local row = math.floor((i - 1) / 3)
		local x = -4.6 + col * 4.6
		local y = 8.2 - row * 4.6
		item(m, id, F * CFrame.new(x, y, 6.7) * CFrame.Angles(math.rad(90), 0, 0) * CFrame.Angles(0, 0, math.rad(90)) * CFrame.new(0, 0, 1.4), 1)
		local pick = Mining.Pickaxes[id]
		deco(m, F * CFrame.new(x, y - 2.5, 6.9), Vector3.new(2.6, 0.4, 0.12), pick.Glow or pick.Head, if pick.Glow then Enum.Material.Neon else Enum.Material.SmoothPlastic)
	end
	local hearth = F * CFrame.new(-6.4, 0, 3.6)
	part(m, hearth * CFrame.new(0, 1.3, 0), Vector3.new(4, 2.6, 3.4), Color3.fromRGB(80, 74, 72), Enum.Material.Cobblestone)
	local coals = deco(m, hearth * CFrame.new(0, 2.65, 0), Vector3.new(3.2, 0.3, 2.6), Color3.fromRGB(255, 110, 30), Enum.Material.Neon)
	light(coals, 16, 1.6, Color3.fromRGB(255, 130, 50))
	VfxEmitters.Fire(coals, 1.1, nil, { Volume = true, NoSmoke = true })
	part(m, hearth * CFrame.new(0, 5.2, 1.2), Vector3.new(1.6, 6, 1.6), Color3.fromRGB(70, 64, 62), Enum.Material.Cobblestone)
	local anvil = F * CFrame.new(-2, 0, 3.2)
	part(m, anvil * CFrame.new(0, 0.8, 0), Vector3.new(1.4, 1.6, 1.4), WOOD_DARK, Enum.Material.Wood)
	part(m, anvil * CFrame.new(0, 1.9, 0), Vector3.new(1.2, 0.6, 2.6), IRON, Enum.Material.Metal)
	part(m, anvil * CFrame.new(0, 2.05, -1.6), Vector3.new(0.7, 0.35, 0.8), IRON, Enum.Material.Metal, { ClassName = "WedgePart" })
	local rng = Random.new(77)
	for n, spot in { { 7.6, -6.2 }, { -9.4, -6.6 }, { 10.2, -2.6 } } do
		local cf = F * CFrame.new(spot[1], 1.1, spot[2]) * CFrame.Angles(0, rng:NextNumber(-0.4, 0.4), 0)
		part(m, cf, Vector3.new(2.4, 2.2, 2.4), Color3.fromRGB(130, 95, 60), Enum.Material.WoodPlanks)
		local ore = Mining.Ores[Mining.OreOrder[n + 1]]
		for k = 1, 4 do
			deco(m, cf * CFrame.new((k % 2 - 0.5) * 0.9, 1.25, (math.floor(k / 2) % 2 - 0.5) * 0.9) * CFrame.Angles(k, k * 1.7, 0), Vector3.one * 0.85, ore.Color, if k == 1 then Enum.Material.Neon else Enum.Material.Glass)
		end
	end
	lantern(m, F * CFrame.new(-8.8, 8.6, -6.2))
	lantern(m, F * CFrame.new(8.8, 8.6, -6.2))
	local post = F * CFrame.new(-11.5, 0, -8)
	part(m, post * CFrame.new(0, 4, 0), Vector3.new(0.8, 8, 0.8), WOOD_DARK, Enum.Material.Wood)
	local sign = part(m, post * CFrame.new(0, 7.2, 0) * CFrame.Angles(0, math.rad(20), 0), Vector3.new(8, 2.2, 0.4), Color3.fromRGB(40, 30, 26), Enum.Material.Wood)
	bigSign(sign, Enum.NormalId.Back, c.Name .. " ↓", c.Crystal, Color3.fromRGB(40, 30, 26), Color3.fromRGB(20, 12, 8))
	bigSign(sign, Enum.NormalId.Front, c.Name .. " ↓", c.Crystal, Color3.fromRGB(40, 30, 26), Color3.fromRGB(20, 12, 8))
	-- v122: in the fantasy biomes the stand is built from the biome's blocks
	local th = FantasyObjects.Theme(WorldShape.BiomeAt(gx, gz))
	if th then
		FantasyObjects.Restyle(m, th)
	end
	Kit.Reserve(gx, gz, 18)
end

-- v122: in the fantasy biomes no old rock shows from the surface. The open cut down to the mouth is
-- walled with courses of the biome's blocks up to the ground beside it, a block facade covers the
-- hillside over the opening, and the first ~40 studs of the tunnel get block walls, roof and floor
-- (chocolate / toy bricks / frosted stone, biscuit / beech / log roof, biscuit / sand / snow floor).
local function lineEntrance(K: Ctx, parent: Instance, th, mt: number): number
	local cave = K.Cave
	-- the blocks live under workspace.Landscape (CaveEntrances.<cave id>), so every ground raycast
	-- (GroundFilter, Kit.GroundY) stands dinos, drops and props on them; the old set is replaced
	local land0 = workspace:FindFirstChild("Landscape")
	local holder: Instance = parent
	if land0 then
		local f = land0:FindFirstChild("CaveEntrances")
		if not f then
			f = Instance.new("Folder")
			f.Name = "CaveEntrances"
			f.Parent = land0
		end
		local old = f:FindFirstChild(cave.Id)
		if old then
			old:Destroy()
		end
		holder = f
	end
	local m = Kit.Model(if land0 then cave.Id else "EntranceBlocks", holder)
	m:SetAttribute("Cave", cave.Id)
	local n = 0
	local function blk(cf: CFrame, size: Vector3, color: Color3)
		local p = part(m, cf, size, color, Enum.Material.Plastic)
		p.TopSurface = Enum.SurfaceType.Studs
		n += 1
		return p
	end
	local walls, roof, floors = th.Pile, th.Wood, { th.Dirt, th.Dirt2 }
	local COURSE = 4
	local OUT = W / 2 + 9.5 -- CutAt keeps ground blocks out this far either side of the ramp line
	local tEnd = math.min(1, mt + 0.42)
	-- a column of block courses from y0 to y1, `w` wide (across) and `len` long, centred at F * (x, 0, 0)
	local function courses(F: CFrame, x: number, w: number, len: number, y0: number, y1: number, k: number, cap: Color3?)
		local c = 0
		local y = y0
		while y < y1 - 0.2 do
			local h = math.min(COURSE, y1 - y)
			local last = y + h >= y1 - 0.2
			local col = if last and cap then cap else walls[(k + c) % #walls + 1]
			blk(F * CFrame.new(x, y + h / 2, 0), Vector3.new(w, h, len), col)
			y += h
			c += 1
		end
	end
	local k = 0
	local t = 0
	while t < tEnd - 1e-3 do
		local tb = math.min(tEnd, t + 0.04)
		local a, b = rampPoint(K, t), rampPoint(K, tb)
		local flat = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		if flat.Magnitude < 0.01 then
			flat = cave.InDir
		end
		local mid = (a + b) / 2
		local len = flat.Magnitude + 0.3
		local base = Vector3.new(mid.X, 0, mid.Z)
		local F = CFrame.lookAt(base, base + flat) -- yaw only, so walls stand straight
		local low = math.min(a.Y, b.Y) - 1.2
		local inside = t >= mt - 1e-3
		-- clear the rock a full terrain voxel (4 studs) behind the blocks first: smooth terrain rounds
		-- partly-cut voxels inward by up to ~2 studs, which would poke through the walls and roof
		local boxW = (if inside then W + 2.4 else W) + 8
		local boxTop = math.max(a.Y, b.Y) + H + 6.6
		-- (the rock floor goes too: the block floor below is the ground here, and drawn rock bulges
		-- a stud or two past where raycasts find it, so rock just under the blocks showed through)
		local boxLow = low - 5
		workspace.Terrain:FillBlock(F * CFrame.new(0, (boxLow + boxTop) / 2, 0), Vector3.new(boxW, boxTop - boxLow, len + 0.6), Enum.Material.Air)
		if inside then
			-- inside the hill: a block wall each side and a roof of planks
			local top = math.max(a.Y, b.Y) + H + 1.4
			for _, s in { -1, 1 } do
				courses(F, s * (W / 2 + 0.6), 1.2, len, low, top, k + (if s > 0 then 1 else 0))
			end
			blk(F * CFrame.new(0, top + 0.6, 0), Vector3.new(W + 2.4, 1.2, len), roof[k % #roof + 1])
		else
			-- the open cut: courses from the ramp up to the ground beside it, capped with the biome's top
			for _, s in { -1, 1 } do
				local edge = F * Vector3.new(s * (OUT + 1.5), 0, 0)
				local ground = math.min(Kit.GroundY(edge.X, edge.Z), mid.Y + 33)
				if ground > low + 1 then
					local w = OUT - W / 2 + 0.5
					courses(F, s * (W / 2 + w / 2), w, len, low, ground, k + (if s > 0 then 1 else 0), th.Top)
				end
			end
		end
		-- the floor follows the slope, flush with the ramp so the rails stay on top
		local d = b - a
		local Fs = CFrame.lookAt(mid, mid + (if d.Magnitude > 0.01 then d else cave.InDir))
		blk(Fs * CFrame.new(0, -0.58, 0), Vector3.new(W + 2.4, 1.2, d.Magnitude + 0.3), floors[k % 2 + 1])
		t = tb
		k += 1
	end
	-- no rock right under the valley blocks in front of the entrance either (it bulged through them)
	-- (only the cave's own rock: the invisible swimming water must stay)
	do
		local e = cave.Entrance
		local a1 = e - cave.InDir * 25 - cave.Right * (W / 2 + 12)
		local a2 = e + cave.InDir * 1 + cave.Right * (W / 2 + 12)
		local lo = Vector3.new(math.min(a1.X, a2.X), e.Y - 6, math.min(a1.Z, a2.Z))
		local hi = Vector3.new(math.max(a1.X, a2.X), e.Y + 30, math.max(a1.Z, a2.Z))
		local region = Region3.new(lo, hi):ExpandToGrid(4)
		for _, mat in { K.Theme.Wall, K.Theme.Floor } do
			workspace.Terrain:ReplaceMaterial(region, 4, mat, Enum.Material.Air)
		end
	end
	-- the facade over the opening, from the tunnel roof up to the ground blocks
	local mp = rampPoint(K, mt)
	local F = CFrame.lookAt(Vector3.new(mp.X, 0, mp.Z), Vector3.new(mp.X, 0, mp.Z) + cave.InDir)
	local y0 = mp.Y + H + 1.4
	local y1 = math.max(y0 + COURSE, math.min(Kit.GroundY(mp.X + cave.InDir.X * 8, mp.Z + cave.InDir.Z * 8), mp.Y + 36))
	courses(F * CFrame.new(0, 0, 1.5), 0, OUT * 2 + 1, 3.2, y0, y1, 0, th.Top)
	-- any rock still open to the sky around the cut gets a block column, coloured like the ground
	-- blocks next to it and reaching down as far as its lowest neighbour (so no rock side shows)
	local land = workspace:FindFirstChild("Landscape")
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = if land then { workspace.Terrain, land, m } else { workspace.Terrain, m }
	params.IgnoreWater = true
	local function surf(x: number, z: number): RaycastResult?
		return workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -600, 0), params)
	end
	local landOnly = RaycastParams.new()
	landOnly.FilterType = Enum.RaycastFilterType.Include
	landOnly.FilterDescendantsInstances = if land then { land } else {}
	local landParams = OverlapParams.new()
	landParams.FilterType = Enum.RaycastFilterType.Include
	landParams.FilterDescendantsInstances = if land then { land } else {}
	local rampPts = {}
	for s = 0, 60 do
		table.insert(rampPts, rampPoint(K, s / 60))
	end
	-- the top of the rock in the 4x4 voxel column at (x, z) between y0 and y1, or nil if there is none
	local function rockColumn(x: number, z: number, y0: number, y1: number): number?
		local reg = Region3.new(Vector3.new(x - 2, y0, z - 2), Vector3.new(x + 2, y1, z + 2)):ExpandToGrid(4)
		local mats, occ = workspace.Terrain:ReadVoxels(reg, 4)
		local size = mats.Size
		local base = reg.CFrame.Position.Y - reg.Size.Y / 2
		local top: number? = nil
		for yy = 1, size.Y do
			for xx = 1, size.X do
				for zz = 1, size.Z do
					local mat = mats[xx][yy][zz]
					if mat ~= Enum.Material.Air and mat ~= Enum.Material.Water and occ[xx][yy][zz] > 0.2 then
						top = base + yy * 4
					end
				end
			end
		end
		return top
	end
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for s = 0, 20 do
		local p = rampPoint(K, math.min(1, (mt + 0.2) * s / 20))
		x0, x1 = math.min(x0, p.X), math.max(x1, p.X)
		z0, z1 = math.min(z0, p.Z), math.max(z1, p.Z)
	end
	local G, R = 4, OUT + 18
	local fills = {}
	for x = math.floor((x0 - R) / G) * G, x1 + R, G do
		for z = math.floor((z0 - R) / G) * G, z1 + R, G do
			local cx, cz = x + G / 2, z + G / 2
			local hit = surf(cx, cz)
			if hit and hit.Instance == workspace.Terrain then
				local top = hit.Position.Y
				local bottom = top
				for _, o in { { G, 0 }, { -G, 0 }, { 0, G }, { 0, -G } } do
					local nh = surf(cx + o[1], cz + o[2])
					if nh then
						bottom = math.min(bottom, nh.Position.Y)
					end
				end
				-- the colour of the nearest ground block (searching outward in rings)
				local col: Color3? = nil
				if land then
					for _, r in { 4, 8, 12, 16, 24, 32, 44 } do
						for k = 0, 7 do
							local ang = k * math.pi / 4
							local nh = surf(cx + math.cos(ang) * r, cz + math.sin(ang) * r)
							if nh and nh.Instance:IsDescendantOf(land) and not nh.Instance:IsDescendantOf(m) then
								col = (nh.Instance :: BasePart).Color
								break
							end
						end
						if col then
							break
						end
					end
				end
				bottom = math.max(bottom, top - 48) - 1
				table.insert(fills, { cx, cz, bottom, top + 0.6, col })
			elseif hit and land and hit.Instance:IsDescendantOf(land) and not hit.Instance:IsDescendantOf(m) then
				-- ground blocks cut from below beside the cut (CaveBuilder.CutAt) leave rock walls under
				-- an overhang: fill them up to the overhang's underside, in the overhang's colour
				local bestD, bestI = math.huge, 1
				for i, rp in rampPts do
					local dd = Vector2.new(rp.X - cx, rp.Z - cz).Magnitude
					if dd < bestD then
						bestD, bestI = dd, i
					end
				end
				if bestD > W / 2 + 3.3 and bestD < W / 2 + 13 and (bestI - 1) / 60 <= mt + 0.25 then
					local floorY = math.min(rampPts[bestI].Y, cave.Entrance.Y)
					local rockTop = rockColumn(cx, cz, floorY, floorY + 64)
					if rockTop and rockTop > floorY + 1 then
						local under = workspace:Raycast(Vector3.new(cx, floorY + 0.5, cz), Vector3.new(0, 80, 0), landOnly)
						local top = if under then math.min(rockTop + 0.5, under.Position.Y + 0.05) else rockTop + 0.5
						local col = if under then (under.Instance :: BasePart).Color else (hit.Instance :: BasePart).Color
						table.insert(fills, { cx, cz, floorY - 2, top, col })
					end
				end
			end
		end
		task.wait()
	end
	for i, f in fills do
		local h = f[4] - f[3]
		blk(CFrame.new(f[1], (f[3] + f[4]) / 2, f[2]), Vector3.new(G, h, G), f[5] or walls[i % #walls + 1])
	end
	task.wait()

	-- near a mouth the ground's cliff faces stop short (CutAt keeps the cut open) and the rock behind
	-- them shows through the gap: carry every hanging ground block beside the cut down to the floor,
	-- in its own colour (never over the walkway)
	if land then
		local opL = OverlapParams.new()
		opL.FilterType = Enum.RaycastFilterType.Include
		opL.FilterDescendantsInstances = { land }
		local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
		local near = workspace:GetPartBoundsInBox(CFrame.new(cx, cave.Entrance.Y + 40, cz), Vector3.new(x1 - x0 + 2 * R, 110, z1 - z0 + 2 * R), opL)
		for _, p in near do
			if not p:IsA("BasePart") or p.Transparency > 0.5 or p:IsDescendantOf(m) then
				continue
			end
			local pos, size = p.Position, p.Size
			local bottom = pos.Y - size.Y / 2
			local bestD, bestI = math.huge, 1
			for i, rp in rampPts do
				local dd = Vector2.new(rp.X - pos.X, rp.Z - pos.Z).Magnitude
				if dd < bestD then
					bestD, bestI = dd, i
				end
			end
			local half = math.sqrt(size.X * size.X + size.Z * size.Z) / 2
			local floorY = math.min(rampPts[bestI].Y, cave.Entrance.Y) - 1
			if bottom > floorY + 1.5 and bestD - half > W / 2 + 1.3 and bestD - half < W / 2 + 14 then
				local below = workspace:GetPartBoundsInBox(CFrame.new(pos.X, bottom - 0.6, pos.Z), Vector3.new(math.max(size.X - 0.4, 0.2), 0.8, math.max(size.Z - 0.4, 0.2)), opL)
				if #below == 0 then
					blk(CFrame.new(pos.X, (floorY + bottom) / 2, pos.Z), Vector3.new(size.X, bottom - floorY, size.Z), p.Color)
				end
			end
		end
		task.wait()
	end

	-- last: every rock voxel still at the surface around the mouth (above the valley floor, outside the
	-- walkway and the cave behind it, and not already inside a block) becomes a stud block, and that
	-- rock is removed, so no smooth rock shows anywhere around the entrance
	local VX = 4
	local bx0, bx1 = math.floor((x0 - 48) / VX) * VX, math.ceil((x1 + 48) / VX) * VX
	local bz0, bz1 = math.floor((z0 - 48) / VX) * VX, math.ceil((z1 + 48) / VX) * VX
	local by0 = math.floor((cave.Entrance.Y - 2) / VX) * VX
	local by1 = math.ceil((cave.Entrance.Y + 72) / VX) * VX
	local reg = Region3.new(Vector3.new(bx0, by0, bz0), Vector3.new(bx1, by1, bz1))
	local mats, occ = workspace.Terrain:ReadVoxels(reg, VX)
	local SX, SY, SZ = mats.Size.X, mats.Size.Y, mats.Size.Z
	local function centre(x: number, y: number, z: number): Vector3
		return Vector3.new(bx0 + (x - 0.5) * VX, by0 + (y - 0.5) * VX, bz0 + (z - 0.5) * VX)
	end
	local function rock(x: number, y: number, z: number): boolean
		if x < 1 or y < 1 or z < 1 or x > SX or y > SY or z > SZ then
			return true -- (outside the box counts as rock, so the box's own faces are not "surface")
		end
		local mat = mats[x][y][z]
		return mat ~= Enum.Material.Air and mat ~= Enum.Material.Water and occ[x][y][z] > 0.05
	end
	local inside = OverlapParams.new()
	inside.FilterType = Enum.RaycastFilterType.Include
	inside.FilterDescendantsInstances = if land then { land, m } else { m }
	-- the walkway (and the tunnel past the lining, a little wider) and the cave behind stay rock
	local function keep(c: Vector3): boolean
		for i, rp in rampPts do
			local lim = if (i - 1) / 60 > tEnd then W / 2 + 8 else W / 2 + 2
			if Vector2.new(rp.X - c.X, rp.Z - c.Z).Magnitude < lim then
				return true
			end
		end
		local flat = Vector3.new(c.X - cave.Entrance.X, 0, c.Z - cave.Entrance.Z)
		return flat:Dot(cave.InDir) > cave.Start - 16
	end
	local N6 = { { 1, 0, 0 }, { -1, 0, 0 }, { 0, 1, 0 }, { 0, -1, 0 }, { 0, 0, 1 }, { 0, 0, -1 } }
	-- open cells: no rock and no block through the middle (a rock voxel next to one can show, even
	-- when the voxel itself sits inside a block: smooth rock bulges out past block faces)
	local open = {}
	for x = 1, SX do
		for y = 1, SY do
			for z = 1, SZ do
				if not rock(x, y, z) then
					open[(x - 1) * SY * SZ + (y - 1) * SZ + z] = #workspace:GetPartBoundsInBox(CFrame.new(centre(x, y, z)), Vector3.new(1.6, 1.6, 1.6), inside) == 0
				end
			end
		end
		if x % 4 == 0 then
			task.wait()
		end
	end
	local function isOpen(x: number, y: number, z: number): boolean
		if x < 1 or y < 1 or z < 1 or x > SX or y > SY or z > SZ then
			return false
		end
		return open[(x - 1) * SY * SZ + (y - 1) * SZ + z] == true
	end
	local nSkin = 0
	for x = 1, SX do
		for z = 1, SZ do
			local c0 = centre(x, 1, z)
			if keep(c0) then
				continue
			end
			-- rock voxels in this column that touch open air
			local ys = {}
			for y = 1, SY do
				if rock(x, y, z) then
					for _, d in N6 do
						if isOpen(x + d[1], y + d[2], z + d[3]) then
							table.insert(ys, y)
							break
						end
					end
				end
			end
			if #ys > 0 then
				-- the colour of the nearest real ground block
				local col: Color3? = nil
				if land then
					local probe = Vector3.new(c0.X, by0 + (ys[1] - 0.5) * VX, c0.Z)
					for _, r in { 4, 8, 12, 16, 24, 32 } do
						for _, f in workspace:GetPartBoundsInRadius(probe, r, landParams) do
							if not f:IsDescendantOf(m) and f.Transparency < 0.5 then
								col = (f :: BasePart).Color
								break
							end
						end
						if col then
							break
						end
					end
				end
				local runStart = ys[1]
				for k2 = 1, #ys do
					if k2 == #ys or ys[k2 + 1] ~= ys[k2] + 1 then
						local ya, yb = by0 + (runStart - 1) * VX, by0 + ys[k2] * VX
						local cf = CFrame.new(c0.X, (ya + yb) / 2, c0.Z)
						workspace.Terrain:FillBlock(cf, Vector3.new(VX, yb - ya, VX), Enum.Material.Air)
						blk(cf, Vector3.new(VX + 0.2, yb - ya + 0.2, VX + 0.2), col or walls[(x + z) % #walls + 1])
						nSkin += 1
						if k2 < #ys then
							runStart = ys[k2 + 1]
						end
					end
				end
			end
		end
		if x % 3 == 0 then
			task.wait()
		end
	end
	m:SetAttribute("SkinBlocks", nSkin)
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

local function buildCave(K: Ctx, folder: Instance, counts)
	local cave = K.Cave
	local theme = K.Theme.Decor
	local m = maze(K)
	local rng = Random.new(cave.Seed + 2)
	local caveFolder = Instance.new("Folder")
	caveFolder.Name = cave.Id
	caveFolder.Parent = folder
	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = caveFolder
	local nodes = Instance.new("Folder")
	nodes.Name = "Ores"
	nodes.Parent = caveFolder
	local spawns = Instance.new("Folder")
	spawns.Name = "CaveSpawns"
	spawns.Parent = caveFolder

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
	rayParams.FilterDescendantsInstances = { workspace.Terrain }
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
		local p = onFloor(rampPoint(K, mt))
		local q = rampPoint(K, mt + 0.03)
		local F = CFrame.lookAt(p, Vector3.new(q.X, p.Y, q.Z))
		local mouth = support(decor, F, W + 3, H - 3, true)
		mouth.Name = "Mouth"
		local sign = part(mouth, F * CFrame.new(0, H - 1.4, -0.8), Vector3.new(16, 3.4, 0.5), Color3.fromRGB(40, 30, 26), Enum.Material.Wood)
		bigSign(sign, Enum.NormalId.Back, cave.Name, cave.Crystal, Color3.fromRGB(40, 30, 26), Color3.fromRGB(15, 8, 20))
		local warn = part(mouth, F * CFrame.new(-W / 2 + 0.8, 6, -1.4) * CFrame.Angles(0, 0, math.rad(-6)), Vector3.new(4.4, 2.4, 0.3), Color3.fromRGB(240, 200, 40), Enum.Material.Wood)
		bigSign(warn, Enum.NormalId.Back, "DANGER!\nDINOS IN THE DARK", Color3.fromRGB(30, 20, 10), Color3.fromRGB(240, 200, 40), Color3.fromRGB(30, 20, 10))
		for _, s in { -1, 1 } do
			lantern(decor, F * CFrame.new(s * (W / 2 + 2.5), 7, 2), 1.6)
			part(decor, F * CFrame.new(s * (W / 2 + 2.5), 3.2, 2), Vector3.new(0.6, 6.4, 0.6), WOOD_DARK, Enum.Material.Wood)
		end
		cart(decor, F * CFrame.new(-W / 2 + 3.5, 0, 6) * CFrame.Angles(0, math.rad(8), 0), cave.Crystal)
		-- v122: in the fantasy biomes the entrance (mouth, timbers, ramp, cart) above ground is
		-- restyled into the biome's blocks; the cave itself keeps its own look
		local th = FantasyObjects.Theme(WorldShape.BiomeAt(p.X, p.Z))
		if th then
			for _, d in decor:GetChildren() do
				local ok, at = pcall(function()
					return if d:IsA("Model") then d:GetPivot() else (d :: BasePart).CFrame
				end)
				if ok and at.Position.Y > p.Y - 8 then
					FantasyObjects.Restyle(d, th)
				end
			end
			lineEntrance(K, decor, th, mt)
		end
	end
	task.wait()

	local index = 0
	local drng = Random.new(cave.Seed + 117)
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
						local hit = workspace:Raycast(mid, wdir * (W + 10), TERRAIN_ONLY)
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
			if d:IsA("Part") and d.Material == Enum.Material.Glass and d.Shape == Enum.PartType.Cylinder and d.Color.R < 0.15 then
				d.Material = Enum.Material.SmoothPlastic
				d.Reflectance = 0
				d.Color = fth.Wood[2]
			end
		end
	end
	buildStand(K, caveFolder)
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
end

function CaveBuilder.Build(world: Instance)
	local folder = Kit.Folder("Mines", world)
	local counts = {}
	local perCave = {}
	for _, cave in Mining.Caves do
		local before = 0
		for _, v in counts do
			before += v
		end
		buildCave(ctxOf(cave), folder, counts)
		local after = 0
		for _, v in counts do
			after += v
		end
		perCave[cave.Id] = after - before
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
