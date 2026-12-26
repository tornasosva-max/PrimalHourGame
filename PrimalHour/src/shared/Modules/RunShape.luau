-- RunShape (v171): the random map of a survival run. Everything comes out of ONE number, the run's seed
-- (ReplicatedStorage attribute "RunSeed"), so the server (which builds it), the dinos and every client always
-- agree without sending the map. Pure math, no instances. Same Cell shape as WorldShape, which hands its
-- CellAt / BiomeAt over to this module in the survival place.
--
-- The land is a round valley: the camp in the middle, two rivers (wade through them or use the bridges where a
-- trail meets them), low hills, ponds, places on winding trails and cliffs all round.
-- v177: almost three times the ground. Config.Survival.Places says what stands how far out (so what each fire
-- level opens); only three of the six raid buildings are on a map.
--!native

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
RunShape.Radius = 960 -- open ground out to here, then cliffs (v178: 760, v180: 960)
RunShape.Limit = 1024 -- the map is built out to here
RunShape.CampRadius = 42

-- Kind = what it is (Raid, Tower, Mine, Cage, Loot). Id = which model. Pad = radius of its flat ground
export type Place = { Id: string, Kind: string, Ring: number, Pos: Vector2, Yaw: number, Pad: number, Tier: number?, Index: number }
export type River = { Dir: Vector2, Side: Vector2, Off: number, Amp: number, Wave: number, Phase: number }
export type Layout = {
	Seed: number,
	Offset: number,
	Rivers: { River },
	Places: { Place },
	Landmarks: { Place }, -- only the raid buildings
	Trails: { { Vector2 } },
	Near: { [number]: { { number } } }, -- pieces of trail by 24-stud square (TrailDist)
}

local function shuffle(rng: Random, list: { any }): { any }
	local out = table.clone(list)
	for i = #out, 2, -1 do
		local j = rng:NextInteger(1, i)
		out[i], out[j] = out[j], out[i]
	end
	return out
end

local function fromRiver(r: River, x: number, z: number): number
	local along, side = x * r.Dir.X + z * r.Dir.Y, x * r.Side.X + z * r.Side.Y
	return math.abs(side - r.Off - math.sin(along / r.Wave + r.Phase) * r.Amp)
end

local function segment(px: number, pz: number, ax: number, az: number, bx: number, bz: number): number
	local dx, dz = bx - ax, bz - az
	local t = math.clamp(((px - ax) * dx + (pz - az) * dz) / math.max(dx * dx + dz * dz, 1e-6), 0, 1)
	local ex, ez = ax + dx * t - px, az + dz * t - pz
	return math.sqrt(ex * ex + ez * ez)
end

local SQUARE = 24
local FAR = 23 -- (further from a trail than this doesn't matter to anybody)
local function squareKey(i: number, j: number): number
	return (i + 512) * 2048 + (j + 512)
end

local function make(seed: number): Layout
	local rng = Random.new(seed)
	-- the rivers: wavy lines; the first one flows past the camp, the others far out
	local rivers: { River } = {}
	local a = rng:NextNumber(0, math.pi * 2)
	for i, off in { rng:NextNumber(92, 150), rng:NextNumber(270, 340), rng:NextNumber(630, 720) } do
		local dir = Vector2.new(math.cos(a), math.sin(a))
		table.insert(rivers, {
			Dir = dir, Side = Vector2.new(-dir.Y, dir.X), Off = off,
			Amp = rng:NextNumber(16, 30), Wave = rng:NextNumber(52, 80), Phase = rng:NextNumber(0, 6.28),
		})
		a += rng:NextNumber(1.9, 4.2)
	end

	-- the places: the big ones first, each in its own distance from the camp, never close to each other
	local ids = {}
	for id in Config.Raids do
		table.insert(ids, id)
	end
	table.sort(ids)
	ids = shuffle(rng, ids)
	local want = {}
	for i, at in Config.RaidRings do
		table.insert(want, { Id = ids[i], Kind = "Raid", At = at, Pad = 58, Ring = i })
	end
	-- v180: with some luck there are more of them: every ring may have a second one
	local more = {}
	for i, chance in Config.RaidLuck do
		local id = ids[#Config.RaidRings + i]
		if rng:NextNumber() < chance and id then
			table.insert(more, { Id = id, Kind = "Raid", At = Config.RaidRings[i], Pad = 58, Ring = i, Extra = true })
		end
	end
	for _, p in Config.Places do
		table.insert(want, p)
	end
	for _, w in more do -- (last: what everybody needs has its place first)
		table.insert(want, w)
	end
	local places: { Place } = {}
	for _, w in want do
		local p, found = Vector2.zero, false
		for try = 1, 600 do
			local ease = math.max(0, try - 250) -- (no room? look a little further out and in, and closer to others)
			local angle = rng:NextNumber(0, math.pi * 2)
			p = Vector2.new(math.cos(angle), math.sin(angle)) * rng:NextNumber(w.At[1] - ease * 0.03, w.At[2] + ease * 0.03)
			p = Vector2.new(math.round(p.X / CELL) * CELL, math.round(p.Y / CELL) * CELL)
			local good = true
			for _, r in rivers do
				good = good and fromRiver(r, p.X, p.Y) > w.Pad + 13
			end
			for _, o in places do
				good = good and (o.Pos - p).Magnitude > o.Pad + w.Pad + math.max(2, 16 - ease * 0.05)
			end
			if good then
				found = true
				break
			end
		end
		if w.Extra and not found then
			continue
		end
		-- the front looks at the camp, square to the grid
		local yaw = math.round(math.atan2(p.X, p.Y) / (math.pi / 2)) * (math.pi / 2)
		table.insert(places, { Id = w.Id, Kind = w.Kind, Ring = w.Ring or 1, Pos = p, Yaw = yaw, Pad = w.Pad, Tier = w.Tier, Index = #places + 1 })
	end

	-- trails: they branch like a tree. Every place joins the nearest trail there is already (the scientists don't
	-- have one: they are lost)
	local order = table.clone(places)
	table.sort(order, function(p, q)
		return p.Pos.Magnitude < q.Pos.Magnitude
	end)
	local trails = {}
	local nodes = { Vector2.zero }
	for _, l in order do
		if l.Kind == "Cage" then
			continue
		end
		local front = l.Pos + Vector2.new(-math.sin(l.Yaw), -math.cos(l.Yaw)) * (l.Pad - 4)
		local from, best = Vector2.zero, math.huge
		for _, q in nodes do
			local s = (q - front).Magnitude + q.Magnitude * 0.2
			for _, o in places do
				if segment(o.Pos.X, o.Pos.Y, q.X, q.Y, front.X, front.Y) < o.Pad - 6 then
					s += 300 -- (not through somebody else's house)
				end
			end
			if s < best then
				from, best = q, s
			end
		end
		local way = front - from
		local side = if way.Magnitude > 1 then Vector2.new(-way.Y, way.X).Unit else Vector2.xAxis
		local bend = math.clamp(way.Magnitude * 0.12, 3, 22) * (if rng:NextNumber() < 0.5 then -1 else 1)
		local pts = {}
		for k = 0, 8 do
			local t = k / 8
			local p = from + way * t + side * math.sin(t * math.pi) * bend * (0.7 + 0.5 * math.sin(t * 9))
			table.insert(pts, p)
			if k > 1 and k < 8 then
				table.insert(nodes, p)
			end
		end
		table.insert(trails, pts)
	end
	local near: { [number]: { { number } } } = {}
	for _, pts in trails do
		for k = 1, #pts - 1 do
			local p, q = pts[k], pts[k + 1]
			local reach = FAR + SQUARE * 0.75
			for i = math.floor((math.min(p.X, q.X) - reach) / SQUARE), math.floor((math.max(p.X, q.X) + reach) / SQUARE) do
				for j = math.floor((math.min(p.Y, q.Y) - reach) / SQUARE), math.floor((math.max(p.Y, q.Y) + reach) / SQUARE) do
					if segment((i + 0.5) * SQUARE, (j + 0.5) * SQUARE, p.X, p.Y, q.X, q.Y) < reach then
						local key = squareKey(i, j)
						local list = near[key] or {}
						near[key] = list
						table.insert(list, { p.X, p.Y, q.X, q.Y })
					end
				end
			end
		end
	end
	local raids = {}
	for _, l in places do
		if l.Kind == "Raid" then
			table.insert(raids, l)
		end
	end
	return { Seed = seed, Offset = rng:NextNumber(-900, 900), Rivers = rivers, Places = places, Landmarks = raids, Trails = trails, Near = near }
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

-- A seed whose places are all far from where they were on the last map (roll() gives random seeds). Without a last
-- map: just the first one. (Two runs in a row must never feel the same.)
function RunShape.NewSeed(last: { Place }?, roll: () -> number): number
	local pick = roll()
	if not last then
		return pick
	end
	local best, bestMoved = pick, -1
	for _ = 1, 16 do
		local moved = math.huge
		for i, p in make(pick).Places do
			if last[i] then
				moved = math.min(moved, (p.Pos - last[i].Pos).Magnitude)
			end
		end
		if moved > bestMoved then
			best, bestMoved = pick, moved
		end
		if bestMoved > 110 then
			break
		end
		pick = roll()
	end
	return best
end

local function noise(L: Layout, x: number, z: number, scale: number, s: number): number
	return math.noise(x / scale + L.Offset, z / scale - L.Offset, s + 0.37)
end

-- studs to the nearest trail (math.huge when it is further than about 23)
function RunShape.TrailDist(x: number, z: number): number
	local L = RunShape.Layout()
	local best = math.huge
	local list = L.Near[squareKey(math.floor(x / SQUARE), math.floor(z / SQUARE))]
	if list then
		for _, s in list do
			best = math.min(best, segment(x, z, s[1], s[2], s[3], s[4]))
		end
	end
	return if best < FAR then best else math.huge
end

-- studs to the nearest river's water edge (negative = in the water)
local function riverEdge(L: Layout, x: number, z: number): number
	local best = math.huge
	for _, r in L.Rivers do
		best = math.min(best, fromRiver(r, x, z))
	end
	return if best > 60 then best else best - (9 + noise(L, x, z, 60, 4) * 4)
end

local function compute(x: number, z: number)
	local L = RunShape.Layout()
	local d = math.sqrt(x * x + z * z)
	local calmPad = 1 -- (no hills right next to a place)
	for i, l in L.Places do
		local dx, dz = x - l.Pos.X, z - l.Pos.Y
		local dd = dx * dx + dz * dz
		if dd < l.Pad * l.Pad then
			return { H = LEVEL, Kind = "pad", Biome = Config.Land, Mark = i }
		elseif dd < (l.Pad + 22) * (l.Pad + 22) then
			calmPad = math.min(calmPad, math.clamp((math.sqrt(dd) - l.Pad - 5) / 14, 0, 1))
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
	local calm = math.clamp((trail - 8) / 14, 0, 1) * math.clamp((d - 56) / 20, 0, 1) * calmPad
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
