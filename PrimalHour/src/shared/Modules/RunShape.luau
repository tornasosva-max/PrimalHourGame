-- RunShape (v171): the random map of a survival run. Everything comes out of ONE number, the run's seed
-- (ReplicatedStorage attribute "RunSeed"), so the server (which builds it), the dinos and every client always
-- agree without sending the map. Pure math, no instances. Same Cell shape as WorldShape, which hands its
-- CellAt / BiomeAt over to this module in the survival place.
--
-- The land is a round valley: the camp in the middle, a river that crosses it somewhere (wade through it or
-- use the bridges where a trail meets it), low hills, ponds, six raid landmarks on winding trails and cliffs
-- all round.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(script.Parent.Parent.Config.Survival)

local RunShape = {}

local CELL = 4
local LEVEL = 22 -- the ground
local SEA = 18 -- water surface
local BED = 16 -- (two studs deep: you wade, you never swim)
local WALL = 12 -- cliff steps
RunShape.Cell = CELL
RunShape.Level = LEVEL
RunShape.Sea = SEA
RunShape.Radius = 312 -- open ground out to here, then cliffs
RunShape.Limit = 372 -- the map is built out to here
RunShape.CampRadius = 42
RunShape.PadRadius = 36 -- (v176: the raid places are whole buildings now)

export type Landmark = { Id: string, Ring: number, Pos: Vector2, Yaw: number }
export type Layout = {
	Seed: number,
	Offset: number,
	River: { Dir: Vector2, Side: Vector2, Off: number, Amp: number, Wave: number, Phase: number },
	Landmarks: { Landmark },
	Trails: { { Vector2 } },
}

local function shuffle(rng: Random, list: { any }): { any }
	local out = table.clone(list)
	for i = #out, 2, -1 do
		local j = rng:NextInteger(1, i)
		out[i], out[j] = out[j], out[i]
	end
	return out
end

local function make(seed: number): Layout
	local rng = Random.new(seed)
	-- the river: a wavy line that stays off the camp
	local a = rng:NextNumber(0, math.pi * 2)
	local dir = Vector2.new(math.cos(a), math.sin(a))
	local river = {
		Dir = dir, Side = Vector2.new(-dir.Y, dir.X), Off = rng:NextNumber(92, 150),
		Amp = rng:NextNumber(16, 30), Wave = rng:NextNumber(52, 80), Phase = rng:NextNumber(0, 6.28),
	}
	-- landmarks: two in each ring, never close to each other
	local ids = {}
	for id in Config.Raids do
		table.insert(ids, id)
	end
	table.sort(ids)
	ids = shuffle(rng, ids)
	local landmarks: { Landmark } = {}
	local turn = rng:NextNumber(0, math.pi * 2)
	for i, id in ids do
		local ring = (i - 1) // 2 + 1
		local span = Config.RaidRings[ring] or Config.RaidRings[#Config.RaidRings]
		-- a dry place in its ring, not next to another one (looks further and further round the ring)
		local p = Vector2.zero
		for try = 0, 60 do
			local wide = 0.32 + try * 0.045
			local angle = turn + (i - 1) % 2 * math.pi + (ring - 1) * 1.05 + rng:NextNumber(-wide, wide)
			p = Vector2.new(math.cos(angle), math.sin(angle)) * rng:NextNumber(span[1], span[2])
			local mid = river.Off + math.sin(p:Dot(river.Dir) / river.Wave + river.Phase) * river.Amp
			local good = math.abs(p:Dot(river.Side) - mid) >= 52
			for _, other in landmarks do
				good = good and (other.Pos - p).Magnitude > 86
			end
			if good then
				break
			end
		end
		-- not in the river: slide away from it
		local side = p:Dot(river.Side)
		local along = p:Dot(river.Dir)
		local mid = river.Off + math.sin(along / river.Wave + river.Phase) * river.Amp
		local gap = side - mid
		if math.abs(gap) < 52 then
			p += river.Side * ((if gap >= 0 then 52 else -52) - gap)
		end
		if p.Magnitude > 270 then
			p = p.Unit * 270
		end
		p = Vector2.new(math.round(p.X / CELL) * CELL, math.round(p.Y / CELL) * CELL)
		-- the front looks at the camp, square to the grid
		local yaw = math.round(math.atan2(p.X, p.Y) / (math.pi / 2)) * (math.pi / 2)
		table.insert(landmarks, { Id = id, Ring = ring, Pos = p, Yaw = yaw })
	end
	-- a winding trail from the camp to each of them
	local trails = {}
	for _, l in landmarks do
		local side = Vector2.new(-l.Pos.Y, l.Pos.X).Unit
		local bend = rng:NextNumber(14, 34) * (if rng:NextNumber() < 0.5 then -1 else 1)
		local pts = {}
		for k = 0, 8 do
			local t = k / 8
			table.insert(pts, l.Pos * t + side * math.sin(t * math.pi) * bend * (0.7 + 0.5 * math.sin(t * 9)))
		end
		table.insert(trails, pts)
	end
	return { Seed = seed, Offset = rng:NextNumber(-900, 900), River = river, Landmarks = landmarks, Trails = trails }
end

local layout: Layout? = nil
local cache: { [number]: any } = {}

function RunShape.Layout(): Layout
	local seed = ReplicatedStorage:GetAttribute("RunSeed") or 1
	local l = layout
	if not l or l.Seed ~= seed then
		l = make(seed)
		layout = l
		cache = {}
	end
	return l :: Layout
end

local function noise(L: Layout, x: number, z: number, scale: number, s: number): number
	return math.noise(x / scale + L.Offset, z / scale - L.Offset, s + 0.37)
end

local function segment(px: number, pz: number, a: Vector2, b: Vector2): number
	local dx, dz = b.X - a.X, b.Y - a.Y
	local t = math.clamp(((px - a.X) * dx + (pz - a.Y) * dz) / math.max(dx * dx + dz * dz, 1e-6), 0, 1)
	local ex, ez = a.X + dx * t - px, a.Y + dz * t - pz
	return math.sqrt(ex * ex + ez * ez)
end

function RunShape.TrailDist(x: number, z: number): number
	local L = RunShape.Layout()
	local best = math.huge
	for _, pts in L.Trails do
		for k = 1, #pts - 1 do
			best = math.min(best, segment(x, z, pts[k], pts[k + 1]))
		end
	end
	return best
end

-- studs to the river's water edge (negative = in the water)
local function riverEdge(L: Layout, x: number, z: number): number
	local r = L.River
	local along, side = x * r.Dir.X + z * r.Dir.Y, x * r.Side.X + z * r.Side.Y
	local mid = r.Off + math.sin(along / r.Wave + r.Phase) * r.Amp
	return math.abs(side - mid) - (9 + noise(L, x, z, 60, 4) * 4)
end

local function compute(x: number, z: number)
	local L = RunShape.Layout()
	local d = math.sqrt(x * x + z * z)
	for i, l in L.Landmarks do
		if (Vector2.new(x, z) - l.Pos).Magnitude < RunShape.PadRadius then
			return { H = LEVEL, Kind = "pad", Biome = Config.Land, Mark = i }
		end
	end
	-- cliffs all round (decided on a coarse grid: big blocks, few parts)
	local mx, mz = (math.floor(x / 16) + 0.5) * 16, (math.floor(z / 16) + 0.5) * 16
	local md = math.sqrt(mx * mx + mz * mz) + noise(L, mx, mz, 70, 11) * 26
	if md > RunShape.Radius then
		local tier = math.min(7, 2 + math.floor((md - RunShape.Radius) / 13))
		return { H = LEVEL + tier * WALL, Kind = "wall", Biome = Config.Land, Tier = tier }
	end
	if d < RunShape.CampRadius then
		return { H = LEVEL, Kind = "pad", Biome = Config.Land, Camp = true }
	end
	local trail = RunShape.TrailDist(x, z)
	local edge = riverEdge(L, x, z)
	-- ponds
	local pond = noise(L, mx, mz, 58, 7)
	if d > 66 and trail > 14 and pond > 0.5 then
		edge = math.min(edge, -2)
	end
	if edge < 0 then
		if trail < 5 then
			return { H = LEVEL, Kind = "ground", Biome = Config.Land, Bridge = true, Trail = true } -- (a plank bridge)
		end
		return { H = BED, Kind = "water", Biome = Config.Land, Water = SEA, Edge = edge }
	end
	if trail < 5 then
		return { H = LEVEL, Kind = "ground", Biome = Config.Land, Trail = true }
	end
	if edge < 16 then -- 1-stud steps down to the water
		local h = math.min(LEVEL, SEA + math.floor(edge / 4))
		return { H = h, Kind = if h < LEVEL then "bank" else "ground", Biome = Config.Land, Edge = edge }
	end
	-- hills: 1-stud mounds, and a few flat-topped rocks you can climb (4-stud steps)
	local gx, gz = (math.floor(x / 8) + 0.5) * 8, (math.floor(z / 8) + 0.5) * 8
	local calm = math.clamp((trail - 8) / 14, 0, 1) * math.clamp((d - 56) / 20, 0, 1)
	for _, l in L.Landmarks do
		calm *= math.clamp(((Vector2.new(gx, gz) - l.Pos).Magnitude - 40) / 14, 0, 1)
	end
	local n = noise(L, gx, gz, 62, 21) + 0.3 * noise(L, gx, gz, 24, 22)
	if calm > 0.8 and n > 0.46 then
		return { H = LEVEL + (if n > 0.6 then 8 else 4), Kind = "ground", Biome = Config.Land, Rock = true }
	end
	local h = LEVEL
	if calm > 0.3 and n > 0.14 then
		h += math.min(3, 1 + math.floor((n - 0.14) / 0.1))
	end
	return { H = h, Kind = "ground", Biome = Config.Land }
end

function RunShape.CellAt(x: number, z: number)
	RunShape.Layout()
	local i, j = math.floor(x / CELL), math.floor(z / CELL)
	local key = (i + 512) * 4096 + (j + 512)
	local c = cache[key]
	if not c then
		c = compute((i + 0.5) * CELL, (j + 0.5) * CELL)
		cache[key] = c
	end
	return c
end

function RunShape.BiomeAt(_x: number, _z: number): string
	return Config.Land
end

-- Dry, open, roughly flat ground inside the valley?
function RunShape.Open(x: number, z: number): boolean
	local c = RunShape.CellAt(x, z)
	if c.Kind ~= "ground" or c.Bridge then
		return false
	end
	for _, o in { { 6, 0 }, { -6, 0 }, { 0, 6 }, { 0, -6 } } do
		if math.abs(RunShape.CellAt(x + o[1], z + o[2]).H - c.H) > 2 then
			return false
		end
	end
	return true
end

return RunShape
