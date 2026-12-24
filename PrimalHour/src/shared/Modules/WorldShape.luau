-- WorldShape: the deterministic shape of the Valley of Ashfall.
-- Used by the ground builder (edit time), the biome tracker, dinos and the tablet map, so all of them
-- always agree. Pure math: no instances.
--
-- v121 BLOCKY VALLEY (see PrimalHour/RESTYLE_PLAN.md): the ground is a grid of 4x4-stud cells, each
-- with a whole-stud height. Every biome is MOSTLY FLAT at its own Level with small 1-stud steps and
-- low stepped mounds; height lives at the edges (stepped valley walls, cave spurs) and in a few
-- biome features (toy towers, lava channels, chocolate pits, frozen lakes). Biomes are separated by
-- WATER CHANNELS along their borders (bridges are built over them, see Build.Voxel.Bridges), with a
-- low ledge and 1-stud steps up out of the water so a swimmer can always climb out.
-- Water surfaces are all at SeaLevel; Terrain only holds invisible water (for swimming, fishing and
-- the airboat) and the cave mazes. Ground blocks live in workspace.Landscape.

local BiomesConfig = require(script.Parent.Parent.Config.Biomes)
local Biomes = BiomesConfig.List

local WorldShape = {}

local HALF = BiomesConfig.MapHalfSize
local SEED = 17.13
local CELL = 4
WorldShape.Half = HALF
WorldShape.Cell = CELL

local SEA = 18 -- every water surface (border channels, the river, ponds)
local BED = 13 -- channel / river bed
WorldShape.SeaLevel = SEA
WorldShape.BedLevel = BED
WorldShape.RiverWater = SEA -- (old names, kept for callers)
WorldShape.SwampWater = SEA
WorldShape.MagmaLevel = 24 -- top of the lava blocks in the Magma Fields

-- Flat ground height (top of the blocks) of every biome.
local LEVEL = {
	Outpost = 22,
	Fernwood = 22,
	Riverbend = 20,
	TarPits = 22, -- Candy
	Redstone = 22, -- Toy
	Mirelight = 21, -- Ice Age
	Cinder = 26,
	Fracture = 40,
}
WorldShape.Level = LEVEL

local WALL_TIER = 12 -- valley wall terraces
local TOY_TIER = 8 -- toy-block towers
WorldShape.WallTier = WALL_TIER
WorldShape.ToyTier = TOY_TIER

local LAND = { Fernwood = true, Riverbend = true, TarPits = true, Redstone = true, Mirelight = true, Cinder = true }

local function noise(x: number, z: number, scale: number, s: number): number
	return math.noise(x / scale, z / scale, SEED + s)
end

local function fbm(x: number, z: number, scale: number, s: number): number
	return noise(x, z, scale, s) + 0.5 * noise(x, z, scale / 2.1, s + 3) + 0.25 * noise(x, z, scale / 4.3, s + 7)
end

local function smoothstep(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end
WorldShape.Smoothstep = smoothstep

-- River ------------------------------------------------------------------------------------------------
-- Runs north-south down the west side of the valley (through Riverbend and the Toy canyons).
function WorldShape.RiverX(z: number): number
	return -650 + 140 * math.sin(z / 260)
end

local function riverHalfWidth(x: number, z: number): number
	return 13 + noise(x, z, 70, 42) * 3
end

-- Distance from (x, z) to the river's water edge (negative = in the water), or huge when far.
local function riverEdge(x: number, z: number): number
	if z < -1080 or z > 1080 then
		return math.huge
	end
	return math.abs(x - WorldShape.RiverX(z)) - riverHalfWidth(x, z)
end

-- 0..1, kept for old callers
function WorldShape.RiverCarve(x: number, z: number): number
	local e = riverEdge(x, z)
	return if e < 0 then 1 elseif e < 8 then 1 - e / 8 else 0
end

-- Secret pass from the Ice Age biome into the Fracture --------------------------------------------------
local PASS_A = Vector2.new(760, -640)
local PASS_B = Vector2.new(950, -950)
local function passInfo(x: number, z: number): (number, number)
	local p = Vector2.new(x, z)
	local ab = PASS_B - PASS_A
	local t = math.clamp((p - PASS_A):Dot(ab) / ab:Dot(ab), 0, 1)
	return (p - (PASS_A + ab * t)).Magnitude, t
end

-- Magma Fields lava (0..1): a lava lake in the middle (with a rock island), three lava rivers winding
-- out of it (with rock bridges where you can cross) and a few small lava pools.
local MAGMA_RIVERS = { 0.35, 2.5, 4.4 } -- directions out of the lake (radians)
-- v133 Magma restyle: three stepped volcanoes { centre, radius, summit height above the plain,
-- direction of the lava stream down their flank }. Each stream ends in a lava pool at the foot.
local VOLCANOES = {
	{ Vector2.new(-230, -925), 84, 54, 0.31 },
	{ Vector2.new(205, -985), 66, 42, 2.84 },
	{ Vector2.new(-95, -575), 52, 30, 0 },
}
local VOLCANO_STEP = 6
WorldShape.Volcanoes = VOLCANOES
WorldShape.VolcanoStep = VOLCANO_STEP
local MAGMA_POOLS = {
	{ Vector2.new(-120, -985), 15 },
	{ Vector2.new(140, -965), 13 }, -- (also the foot of the south-east volcano's stream)
	{ Vector2.new(105, -615), 12 },
	{ Vector2.new(-60, -1040), 10 },
	{ Vector2.new(-142, -897), 11 }, -- foot of the big volcano's stream
	{ Vector2.new(-35, -575), 10 }, -- foot of the north volcano's stream
}
function WorldShape.MagmaLava(x: number, z: number): number
	local c = Biomes.Cinder.Center
	local v = Vector2.new(x, z) - c
	local d = v.Magnitude
	if d > 340 then
		return 0
	end
	local lakeR = 46 + noise(x, z, 30, 13) * 8
	local lava = smoothstep(lakeR, lakeR - 6, d) * smoothstep(9, 13, d)
	if d > 36 and d < 275 then
		local angle = math.atan2(v.Y, v.X)
		local bridge = smoothstep(0.36, 0.28, noise(x, z, 34, 14)) -- rock crossings
		local taper = 1 - smoothstep(210, 275, d)
		for i, a in MAGMA_RIVERS do
			local arc = ((angle - a + math.pi) % (2 * math.pi) - math.pi) * d
			local meander = math.sin(d / 46 + i * 2.1) * 16 * smoothstep(40, 100, d)
			local off = math.abs(arc - meander)
			local half = 7 * taper -- (v133: wider rivers)
			if off < half + 3 then
				lava = math.max(lava, smoothstep(half + 1.5, half - 1.5, off) * bridge)
			end
		end
	end
	for _, pool in MAGMA_POOLS do
		local r = pool[2] + noise(x, z, 20, 16) * 3
		local pd = (Vector2.new(x, z) - pool[1]).Magnitude
		if pd < r + 4 then
			lava = math.max(lava, smoothstep(r, r - 4, pd))
		end
	end
	local camp = Biomes.Cinder.Camp
	if camp then
		lava *= smoothstep(52, 64, (Vector2.new(x, z) - camp).Magnitude)
	end
	return lava
end
WorldShape.MagmaRivers = MAGMA_RIVERS
WorldShape.MagmaPools = MAGMA_POOLS

-- v133: the volcano under (x, z): height above the plain and what the cell is ("rock", "stream" =
-- lava running down the flank, "crater" = the lava pool in the summit), or nil off every volcano.
-- Stepped cones (6-stud terraces) with wobbly edges, decided on the 4-stud cell grid.
local function volcanoAt(x: number, z: number): (number?, string?)
	for i, v in VOLCANOES do
		local c, R, top = v[1], v[2], v[3]
		local dx, dz = x - c.X, z - c.Y
		local d = math.sqrt(dx * dx + dz * dz)
		if d < R + 8 then
			local r = d + noise(x, z, 26, 90 + i) * 7
			if r < R then
				-- a flat rim round the crater (r < 0.28 R), then 6-stud terraces down to the plain
				local summit = math.floor(top / VOLCANO_STEP) * VOLCANO_STEP
				local k = math.min(1, (1 - r / R) / 0.72)
				local h = math.floor(top * k ^ 0.85 / VOLCANO_STEP) * VOLCANO_STEP
				if h >= VOLCANO_STEP then
					if d < R * 0.16 then
						return summit - 4, "crater"
					end
					local ang = math.atan2(dz, dx)
					local arc = math.abs(((ang - v[4] + math.pi) % (2 * math.pi)) - math.pi) * d
					if arc < 3 + d * 0.035 then
						return math.min(h, summit - 4), "stream" -- (a notch in the rim, then down the steps)
					end
					return h, "rock"
				end
			end
		end
	end
	return nil
end
WorldShape.VolcanoAt = volcanoAt

-- Biomes --------------------------------------------------------------------------------------------------

local function jitter(x: number, z: number): Vector2
	return Vector2.new(x, z) + Vector2.new(noise(x, z, 110, 30), noise(x, z, 110, 31)) * 70
end

-- v130: the outpost sits on a flat RECTANGULAR pad round its walls (walls -170..170 x 800..1060, see
-- Config.World.Outpost), 45 studs of meadow either side, 75 in front of the gate, 15 behind (the cliff).
-- (It covers the whole of the old round pad, so the road out of the gate is unchanged.)
-- The Outpost BIOME is only the walled yard (+6): the flat meadow round it stays Fernwood, so the
-- Fernwood roads can still start at the gate and skirt the walls.
local OUTPOST_PAD = { MinX = -215, MaxX = 215, MinZ = 725, MaxZ = 1075 }
local OUTPOST_YARD = { MinX = -176, MaxX = 176, MinZ = 794, MaxZ = 1066 }
WorldShape.OutpostPad = OUTPOST_PAD
local function inOutpostPad(x: number, z: number): boolean
	return x > OUTPOST_PAD.MinX and x < OUTPOST_PAD.MaxX and z > OUTPOST_PAD.MinZ and z < OUTPOST_PAD.MaxZ
end
local function inOutpostYard(x: number, z: number): boolean
	return x > OUTPOST_YARD.MinX and x < OUTPOST_YARD.MaxX and z > OUTPOST_YARD.MinZ and z < OUTPOST_YARD.MaxZ
end
WorldShape.InOutpostPad = inOutpostPad

-- Biome name at (x, z).
function WorldShape.BiomeAt(x: number, z: number): string
	local p = Vector2.new(x, z)
	if (p - Biomes.Fracture.Center).Magnitude < Biomes.Fracture.Radius then
		return "Fracture"
	end
	if inOutpostYard(x, z) then
		return "Outpost"
	end
	-- Jitter the lookup point so biome borders wander instead of being straight lines.
	p = jitter(x, z)
	local best, bestScore = BiomesConfig.DefaultBiome, math.huge
	for name, b in Biomes do
		if name ~= "Fracture" and name ~= "Outpost" then
			local score = (p - b.Center).Magnitude / b.Radius
			if score < bestScore then
				best, bestScore = name, score
			end
		end
	end
	return best
end

-- Distance (studs, real space) from (x, z) to the border between the two nearest land biomes,
-- plus their names (nearest first).
local function borderInfo(x: number, z: number): (number, string, string)
	local p = jitter(x, z)
	local a, sa, b, sb = "", math.huge, "", math.huge
	for name in LAND do
		local def = Biomes[name]
		local s = (p - def.Center).Magnitude / def.Radius
		if s < sa then
			b, sb = a, sa
			a, sa = name, s
		elseif s < sb then
			b, sb = name, s
		end
	end
	local ca, ra, cb, rb = Biomes[a].Center, Biomes[a].Radius, Biomes[b].Center, Biomes[b].Radius
	local function f(px: number, pz: number): number
		local q = jitter(px, pz)
		return (q - cb).Magnitude / rb - (q - ca).Magnitude / ra
	end
	local e = 3
	local gx = (f(x + e, z) - f(x - e, z)) / (2 * e)
	local gz = (f(x, z + e) - f(x, z - e)) / (2 * e)
	local g = math.max(math.sqrt(gx * gx + gz * gz), 1e-4)
	return (sb - sa) / g, a, b
end

local channelHalfWidth: (number, number) -> number -- (defined below CAVE_MOUTHS)

-- Build-time helper (bridges): distance to the nearest biome border and the two biomes it divides.
function WorldShape.BorderAt(x: number, z: number): (number, string, string)
	return borderInfo(x, z)
end

-- Valley walls -----------------------------------------------------------------------------------------

local caveFrames: { { Mouth: Vector2, In: Vector2, Right: Vector2 } }? = nil
local DIR2 = { N = Vector2.new(0, -1), S = Vector2.new(0, 1), E = Vector2.new(1, 0), W = Vector2.new(-1, 0) }
-- Mirrors Config.Mining.Caves (mouth + direction into the mountain). Config.Mining requires this
-- module at load, so it can't be required from here: keep the two lists in step.
local CAVE_MOUTHS = {
	{ Vector2.new(-260, 1000), "S" },
	{ Vector2.new(-1000, 120), "W" },
	{ Vector2.new(1000, 330), "E" },
	{ Vector2.new(-1000, -460), "W" },
	{ Vector2.new(1000, -330), "E" },
	{ Vector2.new(48, -1012), "N" },
}
local function getCaveFrames()
	if not caveFrames then
		local list = {}
		for _, c in CAVE_MOUTHS do
			local inDir = DIR2[c[2]]
			table.insert(list, { Mouth = c[1], In = inDir, Right = Vector2.new(-inDir.Y, inDir.X) })
		end
		caveFrames = list
	end
	return caveFrames :: any
end
WorldShape.CaveMouths = CAVE_MOUTHS

-- v123: the border channels are WIDE - every biome is an island, with 50-70 studs of open water
-- to the next one (the bridges over them are big set pieces). They only narrow right by a cave
-- mouth, so every mine entrance stays on dry land.
function channelHalfWidth(x: number, z: number): number
	local w = 30 + noise(x, z, 60, 40) * 6
	for _, c in CAVE_MOUTHS do
		local d = (Vector2.new(x, z) - c[1]).Magnitude
		if d < 170 then
			w = math.min(w, 10 + (w - 10) * smoothstep(70, 170, d))
		end
	end
	return w
end

-- How many wall terraces stand on this cell (0 = valley floor).
-- The terraces are decided on a 16-stud grid (big chunky blocks, far fewer parts); the secret pass,
-- the Fracture basin and the cave spurs keep the fine 4-stud grid so they line up exactly.
-- v133: past the rim the walls climb into a range of stepped peaks (the skyline), decided on a
-- 32-stud grid out there (chunkier, and far fewer blocks where nobody walks).
local WALL_MACRO = 16
local MAX_WALL_TIER = 26
WorldShape.MaxWallTier = MAX_WALL_TIER
-- 0..1 ridge lines: sharp crests where the noise crosses zero (mountain ridges and peaks)
local function ridged(x: number, z: number, scale: number, s: number): number
	local n = 1 - math.abs(noise(x, z, scale, s)) * 2.4
	return math.max(0, n) ^ 1.6
end
local function wallTier(x: number, z: number): number
	local fractureD = (Vector2.new(x, z) - Biomes.Fracture.Center).Magnitude
	local passD = passInfo(x, z)
	local secret = math.max(smoothstep(26, 10, passD), smoothstep(150, 100, fractureD))
	if secret >= 0.5 then
		return 0
	end
	local p = Vector2.new(x, z)
	local macro = if math.max(math.abs(x), math.abs(z)) > HALF + 16 then 32 else WALL_MACRO
	local mx, mz = (math.floor(x / macro) + 0.5) * macro, (math.floor(z / macro) + 0.5) * macro
	local edge = math.max(math.abs(mx), math.abs(mz)) / HALF
	local start = 0.835 + 0.018 * noise(mx, mz, 180, 43)
	-- the foot of the wall is pinned right behind every cave mouth
	local mp = Vector2.new(mx, mz)
	for _, c in getCaveFrames() do
		local d = (mp - c.Mouth).Magnitude
		if d < 160 then
			start += (0.835 - start) * smoothstep(160, 90, d)
		end
	end
	local wall = smoothstep(start, 1.0, edge) * (170 + fbm(mx, mz, 90, 12) * 40)
	-- v133: rock ridges and buttresses climb the upper wall, and past the rim stepped peaks make the
	-- skyline. Never at the foot (the first ~40 studs keep their old shape), so the valley floor, the
	-- roads and everything built along the walls stay exactly where they were.
	local inner = smoothstep(start + 0.035, start + 0.09, edge)
	if inner > 0 then
		wall += inner * ridged(mx, mz, 150, 61) * 46
		local rim = smoothstep(0.97, 1.12, edge)
		if rim > 0 then
			wall += rim * (24 + ridged(mx, mz, 240, 62) * 96 + ridged(mx, mz, 100, 63) * 44)
		end
	end
	wall *= 1 - secret
	local tier = math.min(MAX_WALL_TIER, math.floor((wall + 6) / WALL_TIER))
	-- cave spurs: a block of mountain right behind each mouth, so the ramp dives straight under a cliff
	for _, c in getCaveFrames() do
		local v = p - c.Mouth
		local along = v:Dot(c.In)
		if along >= 4 and along < 140 then -- (the mouth's own cell stays valley floor)
			local lateral = math.abs(v:Dot(c.Right))
			if lateral < 44 + along * 0.6 then
				tier = math.max(tier, 3 + math.floor(along / 24))
			end
		end
	end
	return tier
end

-- Pads: camps, the outpost and landmarks sit on perfectly flat ground ----------------------------------

local landmarkPads: { Vector2 }? = nil
local function getLandmarkPads(): { Vector2 }
	if not landmarkPads then
		local ok, list = pcall(function()
			return require(script.Parent.Parent.Config.Landmarks)
		end)
		local pads = {}
		if ok and type(list) == "table" then
			for _, l in list do
				if typeof(l) == "table" and typeof(l.Pos) == "Vector2" then
					table.insert(pads, l.Pos)
				end
			end
		end
		landmarkPads = pads
	end
	return landmarkPads :: any
end

local function onPad(p: Vector2): boolean
	if inOutpostPad(p.X, p.Y) then
		return true
	end
	local campR = (BiomesConfig.CampPadRadius or 44) + 6
	for _, b in Biomes do
		if b.Camp and (p - b.Camp).Magnitude < campR then
			return true
		end
	end
	for _, l in getLandmarkPads() do
		if (p - l).Magnitude < 30 then
			return true
		end
	end
	for _, c in CAVE_MOUTHS do
		if (p - c[1]).Magnitude < 30 then
			return true
		end
	end
	return false
end

-- Ground at the bank of a water edge: e = studs from the water edge (>= 0), L = biome level.
local function bankHeight(e: number, L: number, cliffy: boolean): number
	if e < 4 then
		return SEA + 1 -- low ledge you can climb onto from the water
	end
	if cliffy then
		return L
	end
	return math.min(L, SEA + 1 + math.floor((e - 4) / 4) + 1)
end

-- Biome features on open ground (only where nothing else claimed the cell) --------------------------

-- v162 bridge landings: where every bridge sets down (found once by Build.Voxel.Network.FindBridges and
-- pinned here, so Network builds its bridges from this list). Round each end:
--   * the APRON: solid flat ground at the biome's level, as wide as the gateway at the bridge and as wide
--     as the deck for 40 studs inland, so no bridge end or gate tower stands over water
--   * the QUIET zone round it: ponds, chocolate pits, frozen lakes, toy towers and mounds fade out, so a
--     bridge never leads you straight into a pool
-- { end A, end B, gateways? }
local BRIDGE_ENDS = {
	{ Vector2.new(-283.70, 388.94), Vector2.new(-368.71, 366.16), true },
	{ Vector2.new(-317.89, 818.00), Vector2.new(-381.98, 781.00), true },
	{ Vector2.new(295.09, 407.00), Vector2.new(364.37, 367.00), true },
	{ Vector2.new(367.23, 830.94), Vector2.new(436.04, 782.76), true },
	{ Vector2.new(-121.61, -124.57), Vector2.new(-159.92, -156.71), true },
	{ Vector2.new(252.15, -36.50), Vector2.new(301.30, -70.91), true },
	{ Vector2.new(-643.36, -115.36), Vector2.new(-572.64, -44.64), true },
	{ Vector2.new(726.87, -46.87), Vector2.new(675.96, 4.04), true },
	{ Vector2.new(-220.04, -674.00), Vector2.new(-304.91, -625.00), true },
	{ Vector2.new(260.30, -719.00), Vector2.new(348.77, -657.06), true },
	{ Vector2.new(-494.64, 328.00), Vector2.new(-536.64, 328.00), false },
	{ Vector2.new(-759.36, -498.18), Vector2.new(-800.72, -505.47), false },
}
local LANDINGS: { { P: Vector2, In: Vector2, Wide: number } } = {}
for _, b in BRIDGE_ENDS do
	local dir = (b[2] - b[1]).Unit
	table.insert(LANDINGS, { P = b[1], In = -dir, Wide = if b[3] then 31 else 15 })
	table.insert(LANDINGS, { P = b[2], In = dir, Wide = if b[3] then 31 else 15 })
end
WorldShape.BridgeEnds = BRIDGE_ENDS
WorldShape.Landings = LANDINGS

-- Is (x, z) on a landing's apron, and how quiet is the ground there (0 = as it was, 1 = flat)?
local landingsOff = false
local function landingAt(x: number, z: number): (boolean, number)
	if landingsOff then
		return false, 0
	end
	local quiet = 0
	for _, l in LANDINGS do
		local dx, dz = x - l.P.X, z - l.P.Y
		if dx * dx + dz * dz < 8100 then
			local t = dx * l.In.X + dz * l.In.Y
			local w = math.abs(dz * l.In.X - dx * l.In.Y)
			if t >= -3 and ((t < 12 and w < l.Wide) or (t < 40 and w < 15)) then
				return true, 1
			end
			local ot, ow = math.max(-12 - t, t - 60, 0), math.max(w - 24, 0)
			quiet = math.max(quiet, 1 - smoothstep(0, 16, math.sqrt(ot * ot + ow * ow)))
		end
	end
	return false, quiet
end
WorldShape.LandingAt = landingAt

-- Low stepped mounds: 0..3 extra studs, decided on an 8-stud grid so steps read as blocks.
local function mound(x: number, z: number, scale: number, seed: number, threshold: number, maxSteps: number): number
	local mx, mz = (math.floor(x / 8) + 0.5) * 8, (math.floor(z / 8) + 0.5) * 8
	local _, quiet = landingAt(mx, mz)
	local n = noise(mx, mz, scale, seed) + 0.35 * noise(mx, mz, scale * 0.4, seed + 5) - quiet * 2
	if n <= threshold then
		return 0
	end
	return math.min(maxSteps, 1 + math.floor((n - threshold) / 0.14))
end

export type Cell = {
	H: number, -- top of the ground block (studs)
	Kind: string, -- ground | bank | water | wall | lava | tar | ice | pad
	Biome: string,
	Water: number?, -- water surface (SeaLevel) for water cells
	Edge: number?, -- studs to the nearest water edge (banks)
	Tier: number?, -- wall terrace count / toy tower tiers
	Volcano: boolean?, -- v133: part of a Magma volcano (rock terraces, its lava stream and crater)
	Flow: boolean?, -- v133: lava running down a volcano (its cliff faces glow too)
	Crack: boolean?, -- v133: a glowing crack in the Magma ash plain (look only)
}

local function computeCell(x: number, z: number): Cell
	local biome = WorldShape.BiomeAt(x, z)
	local L = LEVEL[biome] or 22
	local p = Vector2.new(x, z)

	-- 1. valley walls (and cave spurs)
	local tier = wallTier(x, z)
	local padded = onPad(p)
	if tier > 0 and not padded then
		return { H = L + tier * WALL_TIER, Kind = "wall", Biome = biome, Tier = tier }
	end

	-- 2. the secret pass climbs in 1-stud steps from the Ice Age floor up to the Fracture basin
	local passD, passT = passInfo(x, z)
	if passD < 18 and biome ~= "Fracture" then
		return { H = math.floor(LEVEL.Mirelight + (LEVEL.Fracture - LEVEL.Mirelight) * passT + 0.5), Kind = "ground", Biome = biome }
	end
	if biome == "Fracture" or (p - Biomes.Fracture.Center).Magnitude < 125 then
		return { H = LEVEL.Fracture + mound(x, z, 40, 70, 0.25, 2), Kind = "ground", Biome = biome }
	end
	if padded then
		return { H = if biome == "Outpost" or inOutpostPad(x, z) then LEVEL.Outpost else L, Kind = "pad", Biome = biome }
	end

	-- v162: a bridge sets down here: solid flat ground
	local apron = landingAt(x, z)
	if apron then
		return { H = L, Kind = "ground", Biome = biome }
	end

	-- 3. water: border channels between biomes and the river
	local edge = math.huge
	if LAND[biome] then
		local d = borderInfo(x, z)
		edge = d - channelHalfWidth(x, z)
	end
	edge = math.min(edge, riverEdge(x, z))
	if edge < 0 then
		return { H = BED, Kind = "water", Biome = biome, Water = SEA, Edge = edge }
	end
	-- (wide enough for 1-stud steps all the way up to the biome level, plus a cell of margin)
	if edge < 8 + math.max(0, L - SEA - 1) * 4 then
		-- cliff banks only where the climb from the ledge is a jump (<= 4 studs), else 1-stud steps
		local cliffy = L - (SEA + 1) <= 4 and (biome == "Redstone" or noise(x, z, 90, 44) > 0.28)
		local h = bankHeight(edge, L, cliffy)
		return { H = h, Kind = if h < L then "bank" else "ground", Biome = biome, Edge = edge }
	end

	-- 4. biome features (decided on an 8-stud grid: chunky blocks, fewer parts)
	local mx, mz = (math.floor(x / 8) + 0.5) * 8, (math.floor(z / 8) + 0.5) * 8
	local _, quiet = landingAt(mx, mz)
	if biome == "Cinder" then
		-- v133: stepped volcanoes (rock terraces, a lava stream down one flank, a lava crater on top)
		local vh, vk = volcanoAt(x, z)
		if vh then
			if vk == "rock" then
				return { H = L + vh, Kind = "wall", Biome = biome, Tier = vh // VOLCANO_STEP, Volcano = true }
			end
			return { H = L + vh, Kind = "lava", Biome = biome, Volcano = true, Flow = true }
		end
		local lava = WorldShape.MagmaLava(x, z)
		if lava > 0.5 then
			return { H = WorldShape.MagmaLevel, Kind = "lava", Biome = biome }
		end
		local d = (p - Biomes.Cinder.Center).Magnitude
		if d < 12 then
			return { H = L + 2, Kind = "ground", Biome = biome } -- rock island in the lava lake
		end
		if lava > 0.05 then
			return { H = L, Kind = "ground", Biome = biome, Edge = 0 } -- scorched rim
		end
		-- v133: thin glowing cracks across the ash plain (look only: ground you can walk on)
		-- (a groove one stud deep, so the glow sits in the ground)
		local crack = math.abs(noise(x, z, 58, 81) + 0.28 * noise(x, z, 19, 82)) < 0.04 and noise(x, z, 170, 83) > 0.05
		local h = L + mound(x, z, 70, 71, 0.3, 3)
		if crack then
			return { H = h - 1, Kind = "ground", Biome = biome, Crack = true }
		end
		return { H = h, Kind = "ground", Biome = biome }
	elseif biome == "TarPits" then -- Candy: melted chocolate pits (slow you, like the old tar)
		if noise(mx, mz, 70, 4) - quiet * 2 > 0.36 then -- (v122: fewer, smaller pits: it is a meadow of frosting)
			return { H = L - 1, Kind = "tar", Biome = biome }
		end
		return { H = L + mound(x, z, 55, 72, 0.22, 3), Kind = "ground", Biome = biome }
	elseif biome == "Redstone" then -- Toy: towers of stacked toy blocks with slot canyons between
		if edge > 44 then -- (set back from the water, so bridge ends and banks stay open)
			-- big 16x16 toy blocks, stacked up to 4 high
			local bx, bz = (math.floor(x / 16) + 0.5) * 16, (math.floor(z / 16) + 0.5) * 16
			local n = fbm(bx, bz, 140, 5) - quiet * 3
			if n > 0.06 then
				local t = math.min(4, 1 + math.floor((n - 0.06) / 0.04))
				return { H = L + t * TOY_TIER, Kind = "ground", Biome = biome, Tier = t }
			end
		end
		return { H = L + mound(x, z, 45, 73, 0.3, 1), Kind = "ground", Biome = biome }
	elseif biome == "Mirelight" then -- Ice Age: frozen lakes (walkable ice) and snow drifts
		if fbm(mx, mz, 90, 8) + quiet * 3 < -0.12 then
			return { H = L - 1, Kind = "ice", Biome = biome }
		end
		return { H = L + mound(x, z, 50, 74, 0.2, 3), Kind = "ground", Biome = biome }
	elseif biome == "Riverbend" then -- reedy ponds in the delta
		local n = noise(mx, mz, 60, 45) - quiet * 2
		if n > 0.42 then
			return { H = BED + 2, Kind = "water", Biome = biome, Water = SEA, Edge = -1 }
		elseif n > 0.36 then
			return { H = SEA + 1, Kind = "bank", Biome = biome, Edge = 0 }
		end
		return { H = L + mound(x, z, 60, 75, 0.3, 2), Kind = "ground", Biome = biome }
	elseif biome == "Fernwood" then
		return { H = L + mound(x, z, 70, 76, 0.2, 3), Kind = "ground", Biome = biome }
	end
	return { H = L, Kind = "ground", Biome = biome }
end

-- Cell cache (Height is called a lot at runtime by the dinos) ----------------------------------------
local cache: { [number]: Cell } = {}
local cacheSize = 0
local OFFSET = 512 -- cell index offset (covers -2048..2048 studs)

local function cellIndex(x: number, z: number): (number, number)
	return math.floor(x / CELL), math.floor(z / CELL)
end

-- The cell containing (x, z). Cells are CELL x CELL squares aligned to multiples of CELL.
function WorldShape.CellAt(x: number, z: number): Cell
	local i, j = cellIndex(x, z)
	local key = (i + OFFSET) * 4096 + (j + OFFSET)
	local c = cache[key]
	if c then
		return c
	end
	c = computeCell((i + 0.5) * CELL, (j + 0.5) * CELL)
	if cacheSize > 250000 then
		cache = {}
		cacheSize = 0
	end
	cache[key] = c
	cacheSize += 1
	return c
end

-- Build-time helper (Network): run fn on the ground as it was before the landings were flattened, so the
-- roads and trails keep the routes everything else on the map was placed around.
function WorldShape.WithoutLandings(fn: () -> ())
	local keep, keepSize = cache, cacheSize
	cache, cacheSize, landingsOff = {}, 0, true
	local ok, err = pcall(fn)
	cache, cacheSize, landingsOff = keep, keepSize, false
	if not ok then
		error(err, 0)
	end
end

-- Ground height at (x, z) in studs (top of the ground block; the bed under water).
function WorldShape.Height(x: number, z: number): number
	return WorldShape.CellAt(x, z).H
end

-- Camp centre (X, Z) and floor height for a biome, or nil.
function WorldShape.CampFloor(biome: string): Vector3?
	local b = Biomes[biome]
	if not b or not b.Camp then
		return nil
	end
	return Vector3.new(b.Camp.X, LEVEL[biome] or 22, b.Camp.Y)
end

-- Water surface height at (x, z) or nil for dry land. (groundHeight is ignored: kept for old callers.)
function WorldShape.WaterLevel(x: number, z: number, _groundHeight: number?): number?
	return WorldShape.CellAt(x, z).Water
end

-- Lava in the Magma Fields (lake, rivers, pools).
function WorldShape.IsLava(x: number, z: number, _h: number?): boolean
	return WorldShape.CellAt(x, z).Kind == "lava"
end

-- Melted chocolate in the Candy biome (slows you down, like the old tar).
function WorldShape.IsTar(x: number, z: number): boolean
	return WorldShape.CellAt(x, z).Kind == "tar"
end

-- Old terrain material for a column (only used for map colours / old tools now).
function WorldShape.Material(x: number, z: number, _h: number?, _slope: number?): Enum.Material
	local c = WorldShape.CellAt(x, z)
	if c.Kind == "water" then
		return Enum.Material.Water
	elseif c.Kind == "lava" then
		return Enum.Material.CrackedLava
	elseif c.Kind == "tar" then
		return Enum.Material.Asphalt
	elseif c.Kind == "ice" then
		return Enum.Material.Ice
	elseif c.Kind == "wall" then
		return Enum.Material.Rock
	end
	return Enum.Material.Grass
end

-- Terrain material colors (MaterialSkins still tints these; terrain only holds water + caves now).
WorldShape.MaterialColors = {
	[Enum.Material.Grass] = Color3.fromRGB(98, 162, 62),
	[Enum.Material.LeafyGrass] = Color3.fromRGB(72, 140, 54),
	[Enum.Material.Ground] = Color3.fromRGB(140, 112, 78),
	[Enum.Material.Mud] = Color3.fromRGB(98, 78, 54),
	[Enum.Material.Sand] = Color3.fromRGB(228, 192, 126),
	[Enum.Material.Sandstone] = Color3.fromRGB(212, 106, 62),
	[Enum.Material.Asphalt] = Color3.fromRGB(26, 22, 26),
	[Enum.Material.Basalt] = Color3.fromRGB(84, 50, 50),
	[Enum.Material.Rock] = Color3.fromRGB(120, 112, 104),
	[Enum.Material.Slate] = Color3.fromRGB(96, 88, 92),
	[Enum.Material.CrackedLava] = Color3.fromRGB(255, 112, 30),
	[Enum.Material.Salt] = Color3.fromRGB(192, 150, 245),
	[Enum.Material.Pavement] = Color3.fromRGB(112, 84, 162),
	-- the caves (Build.CaveBuilder): walls, floors, crystal veins
	[Enum.Material.Limestone] = Color3.fromRGB(64, 58, 70),
	[Enum.Material.Cobblestone] = Color3.fromRGB(84, 76, 78),
	[Enum.Material.Glacier] = Color3.fromRGB(110, 70, 170),
}

-- v171: a survival run has its own random map (Modules/RunShape); everything above reads through CellAt
-- and BiomeAt, so the dinos, hazards and effects work on it unchanged.
if require(script.Parent.Place).IsSurvival then
	local RunShape = require(script.Parent.RunShape)
	WorldShape.CellAt = RunShape.CellAt
	WorldShape.BiomeAt = RunShape.BiomeAt
	function WorldShape.CampFloor(_biome: string): Vector3?
		return Vector3.new(0, RunShape.Level, 0)
	end
end

return WorldShape