-- Network (edit time): where the bridges go, the car roads and the dirt trails.
--   Network.Get()          -> { Bridges = { Bridge }, Roads = { { Vector2 } }, Paths = { { Vector2 } } }
--                             (cached, deterministic)
--   Network.RoadDist(x, z) -> studs to the nearest road centre line
--   Network.PathDist(x, z) -> studs to the nearest trail centre line (roads count as trails too)
--
-- Bridges: one or two per pair of neighbouring biomes (over the wide border channel), plus crossings
-- of the river inside Riverbend and the Toy canyons. Each is styled like the higher-tier biome.
-- Roads (v123): a wide car road in every biome from its camp to every bridge end (and the outpost
-- gate), found with a grid search that steers around water, walls, toy towers, lava and chocolate
-- and keeps away from them, then straightened and rounded. Through the bridges they join every
-- biome into one network you can drive end to end.
-- Trails: footpaths branching off the roads to the landmarks and cave mouths.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local WS = require(Shared.Modules.WorldShape)
local BiomesConfig = require(Shared.Config.Biomes)
local Biomes = BiomesConfig.List
local Landmarks = require(Shared.Config.Landmarks)
local Mining = require(Shared.Config.Mining)
local WorldConfig = require(Shared.Config.World)

local Network = {}

local TIER = { Outpost = 0, Fernwood = 1, Riverbend = 2, TarPits = 3, Redstone = 3, Mirelight = 4, Cinder = 5, Fracture = 6 }

-- neighbouring biomes that share a channel (border length measured in studs: F-R 1590, F-T 1620,
-- F-S 430, F-M 520, S-R 1400, M-T 1070, C-S 1470, C-M 1540). Long borders get two bridges.
local PAIRS = {
	{ "Fernwood", "Riverbend", 2 },
	{ "Fernwood", "TarPits", 2 },
	{ "Fernwood", "Redstone", 1 },
	{ "Fernwood", "Mirelight", 1 },
	{ "Redstone", "Riverbend", 2 },
	{ "Mirelight", "TarPits", 1 },
	{ "Cinder", "Redstone", 1 },
	{ "Cinder", "Mirelight", 1 },
}

export type End = { Pos: Vector3, Biome: string }
export type Bridge = { A: End, B: End, Style: string, Kind: string, Length: number }

local function mid(a: Vector2, b: Vector2): Vector2
	return (a + b) / 2
end

local function land(c): boolean
	return c.Kind == "ground" or c.Kind == "pad"
end

local function nearRiver(x: number, z: number, r: number): boolean
	return z > -1100 and z < 1100 and math.abs(x - WS.RiverX(z)) < r + 14
end

-- every cell within r of p belongs to a or b (no three-biome corners) and is no wall
local function cleanAround(p: Vector2, r: number, a: string, b: string): boolean
	for k = 0, 11 do
		local ang = k / 12 * math.pi * 2
		local q = p + Vector2.new(math.cos(ang), math.sin(ang)) * r
		local c = WS.CellAt(q.X, q.Y)
		if c.Kind == "wall" or (c.Biome ~= a and c.Biome ~= b) then
			return false
		end
	end
	return true
end

-- From p, the shortest straight crossing: walk both ways to the first flat land cell.
-- Returns the two ends (sideA must be biome a, sideB biome b) or nil.
local function orient(p: Vector2, a: string, b: string): (End?, End?, number)
	local bestA, bestB, bestLen = nil, nil, math.huge
	for k = 0, 35 do
		local ang = k / 36 * math.pi
		local dir = Vector2.new(math.cos(ang), math.sin(ang))
		local ends = {}
		for s, sign in { 1, -1 } do
			for d = 2, 130, 2 do
				local q = p + dir * (d * sign)
				local c = WS.CellAt(q.X, q.Y)
				if c.Kind == "wall" then
					break
				end
				if land(c) then
					-- one more cell in must be flat land too, so the deck rests on solid ground
					local q2 = q + dir * (4 * sign)
					local c2 = WS.CellAt(q2.X, q2.Y)
					if land(c2) and math.abs(c2.H - c.H) <= 1 then
						ends[s] = { Pos = Vector3.new(q2.X, c2.H, q2.Y), Biome = c2.Biome, D = d + 4 }
						break
					end
				end
			end
		end
		local e1, e2 = ends[1], ends[2]
		if e1 and e2 then
			local len = e1.D + e2.D
			local okAB = (e1.Biome == a and e2.Biome == b)
			local okBA = (e1.Biome == b and e2.Biome == a)
			if (okAB or okBA) and len < bestLen and math.abs(e1.Pos.Y - e2.Pos.Y) <= 8 then
				bestLen = len
				if okAB then
					bestA, bestB = e1, e2
				else
					bestA, bestB = e2, e1
				end
			end
		end
	end
	return bestA, bestB, bestLen
end

local function findBorderCrossing(a: string, b: string, target: Vector2, taken: { Vector2 }): Bridge?
	local cands = {}
	for x = -1040, 1040, 12 do
		for z = -1040, 1040, 12 do
			local c = WS.CellAt(x, z)
			if c.Kind == "water" and (c.Biome == a or c.Biome == b) then
				local d, ba, bb = WS.BorderAt(x, z)
				if d < 5 and ((ba == a and bb == b) or (ba == b and bb == a)) and not nearRiver(x, z, 70) then
					table.insert(cands, { P = Vector2.new(x, z), S = (Vector2.new(x, z) - target).Magnitude })
				end
			end
		end
	end
	table.sort(cands, function(u, v)
		return u.S < v.S
	end)
	-- first try spots well clear of any third biome; short borders fall back to a tighter check
	for _, ring in { 100, 60 } do
		for _, cand in cands do
			local far = true
			for _, t in taken do
				if (t - cand.P).Magnitude < 420 then
					far = false
					break
				end
			end
			if far and cleanAround(cand.P, 60, a, b) and cleanAround(cand.P, ring, a, b) then
				local ea, eb, len = orient(cand.P, a, b)
				if ea and eb and len < 170 then
					local style = if TIER[a] >= TIER[b] then a else b
					return { A = ea, B = eb, Style = style, Kind = "Border", Length = len, Center = cand.P } :: any
				end
			end
		end
	end
	return nil
end

local function findRiverCrossing(biome: string, target: Vector2): Bridge?
	local best, bestS = nil, math.huge
	for z = target.Y - 260, target.Y + 260, 6 do
		local x = WS.RiverX(z)
		local p = Vector2.new(x, z)
		local c = WS.CellAt(x, z)
		local s = (p - target).Magnitude
		if c.Kind == "water" and c.Biome == biome and s < bestS and cleanAround(p, 50, biome, biome) then
			local ea, eb, len = orient(p, biome, biome)
			if ea and eb and len < 80 then
				best, bestS = { A = ea, B = eb, Style = biome, Kind = "River", Length = len, Center = p }, s
			end
		end
	end
	return best :: any
end

-- Trails -------------------------------------------------------------------------------------------

local function segmentOk(p: Vector2, q: Vector2, biome: string): boolean
	local L = WS.Level[biome] or 22
	local n = math.max(2, math.ceil((q - p).Magnitude / 6))
	for k = 1, n - 1 do
		local s = p:Lerp(q, k / n)
		local c = WS.CellAt(s.X, s.Y)
		if c.Kind == "water" or c.Kind == "wall" or c.Kind == "lava" or c.H > L + 4 then
			return false
		end
	end
	return true
end

local function wobble(p: Vector2, q: Vector2, seed: number): { Vector2 }
	local len = (q - p).Magnitude
	local n = math.max(1, math.ceil(len / 28))
	local dir = (q - p).Unit
	local perp = Vector2.new(-dir.Y, dir.X)
	local pts = { p }
	for k = 1, n - 1 do
		local t = k / n
		local base = p:Lerp(q, t)
		local off = math.noise(base.X / 70, base.Y / 70, seed) * 14 * math.sin(t * math.pi)
		table.insert(pts, base + perp * off)
	end
	table.insert(pts, q)
	return pts
end

-- Roads --------------------------------------------------------------------------------------------

local ROAD_HALF = 7 -- a 14-stud road: two cars side by side
local RS = 8 -- road search grid (studs)
Network.RoadHalf = ROAD_HALF
Network.BridgeHalf = 11 -- (Bridges builds 22-stud decks)
local LAND_BIOMES = { "Fernwood", "Riverbend", "TarPits", "Redstone", "Mirelight", "Cinder" }
local CAMP_R = BiomesConfig.CampPadRadius or 44

-- the cells under a road's full width
local PROBE = { { 0, 0 }, { 6, 0 }, { -6, 0 }, { 0, 6 }, { 0, -6 }, { 4.5, 4.5 }, { -4.5, -4.5 }, { 4.5, -4.5 }, { -4.5, 4.5 } }

local UPDRAFTS = require(Shared.Config.Vehicles).SkyCourse.Updrafts

-- can a road run over (x, z)? Dry, low, open ground of this biome, clear of landmarks, camps and
-- the geyser pads
local function roadOk(x: number, z: number, biome: string, L: number): boolean
	local p = Vector2.new(x, z)
	for _, l in Landmarks do
		if (l.Pos - p).Magnitude < 36 then
			return false
		end
	end
	for _, u in UPDRAFTS do
		if (u.Pos - p).Magnitude < (u.Radius or 10) * 1.3 + 22 then
			return false
		end
	end
	for _, b in Biomes do
		if b.Camp and (b.Camp - p).Magnitude < CAMP_R - 4 then
			return false
		end
	end
	for _, o in PROBE do
		local c = WS.CellAt(x + o[1], z + o[2])
		local k = c.Kind
		if k == "water" or k == "wall" or k == "lava" or k == "tar" or c.Tier or c.H > L + 3 or c.Biome ~= biome then
			return false
		end
	end
	return true
end

local function gkey(i: number, j: number): number
	return (i + 1024) * 4096 + (j + 1024)
end

-- binary min-heap of grid keys
local function heapPush(h, key: number, pri: number)
	h.n += 1
	local i = h.n
	h.k[i], h.p[i] = key, pri
	while i > 1 do
		local par = i // 2
		if h.p[par] <= h.p[i] then
			break
		end
		h.k[par], h.k[i] = h.k[i], h.k[par]
		h.p[par], h.p[i] = h.p[i], h.p[par]
		i = par
	end
end
local function heapPop(h): (number?, number)
	if h.n == 0 then
		return nil, 0
	end
	local key, pri = h.k[1], h.p[1]
	h.k[1], h.p[1] = h.k[h.n], h.p[h.n]
	h.k[h.n], h.p[h.n] = nil, nil
	h.n -= 1
	local i = 1
	while true do
		local l, r, s = i * 2, i * 2 + 1, i
		if l <= h.n and h.p[l] < h.p[s] then
			s = l
		end
		if r <= h.n and h.p[r] < h.p[s] then
			s = r
		end
		if s == i then
			break
		end
		h.k[s], h.k[i] = h.k[i], h.k[s]
		h.p[s], h.p[i] = h.p[i], h.p[s]
		i = s
	end
	return key, pri
end

local function roadContext(biome: string)
	local L = WS.Level[biome] or 22
	local walk = {}
	local ctx = { Biome = biome, L = L }
	function ctx.Ok(i: number, j: number): boolean
		local key = gkey(i, j)
		local v = walk[key]
		if v == nil then
			v = roadOk(i * RS, j * RS, biome, L)
			walk[key] = v
		end
		return v
	end
	-- extra cost next to obstacles keeps the road out in the open, away from cliffs and water
	function ctx.Cost(i: number, j: number): number
		local c = 0
		if not ctx.Ok(i + 1, j) or not ctx.Ok(i - 1, j) or not ctx.Ok(i, j + 1) or not ctx.Ok(i, j - 1) then
			c += 2.5
		end
		if not ctx.Ok(i + 2, j) or not ctx.Ok(i - 2, j) or not ctx.Ok(i, j + 2) or not ctx.Ok(i, j - 2) then
			c += 1.4
		end
		return c
	end
	return ctx
end

local DIRS = { { 1, 0, 1 }, { -1, 0, 1 }, { 0, 1, 1 }, { 0, -1, 1 }, { 1, 1, 1.414 }, { 1, -1, 1.414 }, { -1, 1, 1.414 }, { -1, -1, 1.414 } }

-- cheapest grid route from `start` to any goal node (Dijkstra), as world points start -> goal
local function search(ctx, start: Vector2, goal: { [number]: boolean }, box: { number }): { Vector2 }?
	local si, sj = math.round(start.X / RS), math.round(start.Y / RS)
	if not ctx.Ok(si, sj) then
		local found = false
		for r = 1, 4 do
			for di = -r, r do
				for dj = -r, r do
					if not found and ctx.Ok(si + di, sj + dj) then
						si, sj, found = si + di, sj + dj, true
					end
				end
			end
			if found then
				break
			end
		end
		if not found then
			return nil
		end
	end
	local dist, from = {}, {}
	local h = { n = 0, k = {}, p = {} }
	local s = gkey(si, sj)
	dist[s] = 0
	heapPush(h, s, 0)
	local reached = nil
	local pops = 0
	while true do
		local k, d = heapPop(h)
		if not k then
			break
		end
		if d <= dist[k] then
			if goal[k] then
				reached = k
				break
			end
			local i, j = k // 4096 - 1024, k % 4096 - 1024
			for _, dd in DIRS do
				local ni, nj = i + dd[1], j + dd[2]
				if ni >= box[1] and ni <= box[2] and nj >= box[3] and nj <= box[4] and ctx.Ok(ni, nj) and (dd[3] == 1 or (ctx.Ok(i + dd[1], j) and ctx.Ok(i, j + dd[2]))) then
					local nk = gkey(ni, nj)
					local nd = d + dd[3] * (1 + ctx.Cost(ni, nj))
					if nd < (dist[nk] or math.huge) then
						dist[nk] = nd
						from[nk] = k
						heapPush(h, nk, nd)
					end
				end
			end
			pops += 1
			if pops % 2500 == 0 then
				task.wait()
			end
		end
	end
	if not reached then
		return nil
	end
	local pts = {}
	local k = reached
	while k do
		table.insert(pts, 1, Vector2.new((k // 4096 - 1024) * RS, (k % 4096 - 1024) * RS))
		k = from[k]
	end
	return pts
end

local function clearLine(ctx, p: Vector2, q: Vector2): boolean
	local n = math.max(1, math.ceil((q - p).Magnitude / 4))
	for k = 1, n - 1 do
		local s = p:Lerp(q, k / n)
		if not roadOk(s.X, s.Y, ctx.Biome, ctx.L) then
			return false
		end
	end
	return true
end

-- straighten the grid route: from each anchor, run straight as far as the ground allows (<= 96 studs,
-- so long roads still bend a little)
local function straighten(ctx, pts: { Vector2 }): { Vector2 }
	local out = { pts[1] }
	local i = 1
	while i < #pts do
		local j = i + 1
		while j < #pts and (pts[j + 1] - pts[i]).Magnitude <= 96 and clearLine(ctx, pts[i], pts[j + 1]) do
			j += 1
		end
		table.insert(out, pts[j])
		i = j
	end
	return out
end

-- round the corners (Chaikin), keeping both ends
local function round(pts: { Vector2 }, iters: number): { Vector2 }
	for _ = 1, iters do
		if #pts < 3 then
			return pts
		end
		local out = { pts[1] }
		for k = 1, #pts - 1 do
			local p, q = pts[k], pts[k + 1]
			if k > 1 then
				table.insert(out, p:Lerp(q, 0.25))
			end
			if k < #pts - 1 then
				table.insert(out, p:Lerp(q, 0.75))
			end
		end
		table.insert(out, pts[#pts])
		pts = out
	end
	return pts
end

local function buildRoads(bridges: { Bridge }, gate: Vector2, report: { [string]: any }): { [string]: { { Vector2 } } }
	local byBiome = {}
	for _, biome in LAND_BIOMES do
		local def = Biomes[biome]
		local ctx = roadContext(biome)
		local R = def.Radius * 1.7
		local box = { math.floor((def.Center.X - R) / RS), math.ceil((def.Center.X + R) / RS), math.floor((def.Center.Y - R) / RS), math.ceil((def.Center.Y + R) / RS) }
		local roads = {}
		local goal: { [number]: boolean } = {}
		local function mark(pts: { Vector2 })
			for k = 1, #pts - 1 do
				local p, q = pts[k], pts[k + 1]
				local n = math.max(1, math.ceil((q - p).Magnitude / RS))
				for t = 0, n do
					local s = p:Lerp(q, t / n)
					local i, j = math.round(s.X / RS), math.round(s.Y / RS)
					if ctx.Ok(i, j) then
						goal[gkey(i, j)] = true
					end
				end
			end
		end
		-- the camp: roads arrive anywhere on a ring round its pad
		local camp = def.Camp or def.Center
		for i = math.floor((camp.X - CAMP_R - 16) / RS), math.ceil((camp.X + CAMP_R + 16) / RS) do
			for j = math.floor((camp.Y - CAMP_R - 16) / RS), math.ceil((camp.Y + CAMP_R + 16) / RS) do
				local d = (Vector2.new(i * RS, j * RS) - camp).Magnitude
				if d > CAMP_R - 6 and d < CAMP_R + 14 and ctx.Ok(i, j) then
					goal[gkey(i, j)] = true
				end
			end
		end
		-- bridge ends (and the outpost gate) to connect
		local targets = {}
		for _, br in bridges do
			for s = 1, 2 do
				local e = if s == 1 then br.A else br.B
				local o = if s == 1 then br.B else br.A
				if e.Biome == biome then
					local p, q = Vector2.new(e.Pos.X, e.Pos.Z), Vector2.new(o.Pos.X, o.Pos.Z)
					table.insert(targets, { P = p, Dir = (p - q).Unit, Bridge = br })
				end
			end
		end
		if biome == "Fernwood" then
			table.insert(targets, { P = gate, Dir = Vector2.new(0, -1) })
		end
		local function approachOf(t): Vector2
			return t.P + t.Dir * 16
		end
		local done = {}
		local progress = true
		while progress do
			progress = false
			table.sort(targets, function(u, v)
				return (u.P - camp).Magnitude < (v.P - camp).Magnitude
			end)
			for _, t in targets do
				if not done[t] then
					local path = search(ctx, approachOf(t), goal, box)
					if path then
						local road = { t.P }
						for _, p in straighten(ctx, path) do
							table.insert(road, p)
						end
						-- (the first point after the bridge end is its straight approach)
						table.insert(road, 2, approachOf(t))
						road = round(road, 2)
						table.insert(roads, road)
						mark(road)
						done[t] = true
						progress = true
						-- a river bridge carries the network over to its other bank
						if t.Bridge and t.Bridge.Kind == "River" then
							for _, u in targets do
								if u ~= t and u.Bridge == t.Bridge and not done[u] then
									local stub = { u.P, approachOf(u) }
									table.insert(roads, stub)
									mark(stub)
									goal[gkey(math.round(approachOf(u).X / RS), math.round(approachOf(u).Y / RS))] = true
									done[u] = true
								end
							end
						end
					end
					task.wait()
				end
			end
		end
		local missing = 0
		for _, t in targets do
			if not done[t] then
				missing += 1
			end
		end
		report[biome] = `{#roads} roads, {missing} unreached`
		byBiome[biome] = roads
	end
	return byBiome
end

-- spatial hash of polyline segments (64-stud buckets)
local function hashLines(lines: { { Vector2 } }, pad: number)
	local grid = {}
	for _, pts in lines do
		for k = 1, #pts - 1 do
			local p, q = pts[k], pts[k + 1]
			for gx = math.floor((math.min(p.X, q.X) - pad) / 64), math.floor((math.max(p.X, q.X) + pad) / 64) do
				for gz = math.floor((math.min(p.Y, q.Y) - pad) / 64), math.floor((math.max(p.Y, q.Y) + pad) / 64) do
					local key = gx * 1000 + gz
					grid[key] = grid[key] or {}
					table.insert(grid[key], { p, q })
				end
			end
		end
	end
	return grid
end

local function nearest(grid, x: number, z: number): number
	local list = grid[math.floor(x / 64) * 1000 + math.floor(z / 64)]
	if not list then
		return math.huge
	end
	local best = math.huge
	for _, s in list do
		local a, b = s[1], s[2]
		local dx, dz = b.X - a.X, b.Y - a.Y
		local len2 = dx * dx + dz * dz
		local t = if len2 > 0 then math.clamp(((x - a.X) * dx + (z - a.Y) * dz) / len2, 0, 1) else 0
		local px, pz = a.X + dx * t - x, a.Y + dz * t - z
		best = math.min(best, px * px + pz * pz)
	end
	return math.sqrt(best)
end

local cached: any = nil

-- Searches the map for the best bridge spots. Only for when the map changes shape: the spots it found are
-- pinned in WorldShape.BridgeEnds (v162), which also flattens the ground where they set down.
function Network.FindBridges(): { Bridge }
	local bridges: { Bridge } = {}
	local taken: { Vector2 } = {}
	for _, pr in PAIRS do
		local a, b, count = pr[1], pr[2], pr[3]
		local ca, cb = Biomes[a].Camp or Biomes[a].Center, Biomes[b].Camp or Biomes[b].Center
		local target = mid(ca, cb)
		for _ = 1, count do
			local br = findBorderCrossing(a, b, target, taken)
			if br then
				table.insert(bridges, br)
				table.insert(taken, (br :: any).Center)
			end
			task.wait()
			-- the second bridge on a long border aims between the biome centres; the 420-stud
			-- spacing rule above keeps it away from the first one
			target = mid(Biomes[a].Center, Biomes[b].Center)
		end
	end
	-- river crossings: Riverbend (camp side <-> Fernwood side) and the Toy canyons (camp <-> cave)
	local rb = findRiverCrossing("Riverbend", Vector2.new(WS.RiverX(330), 330))
	if rb then
		table.insert(bridges, rb)
	end
	local rs = findRiverCrossing("Redstone", Vector2.new(WS.RiverX(-500), -500))
	if rs then
		table.insert(bridges, rs)
	end
	return bridges
end

-- The pinned bridges (v162: the bridges never move when the ground round them is tidied).
local function pinnedBridges(): { Bridge }
	local bridges: { Bridge } = {}
	local function endAt(p: Vector2): End
		local c = WS.CellAt(p.X, p.Y)
		return { Pos = Vector3.new(p.X, c.H, p.Y), Biome = c.Biome }
	end
	for _, e in WS.BridgeEnds do
		local a, b = endAt(e[1]), endAt(e[2])
		table.insert(bridges, {
			A = a,
			B = b,
			Style = if TIER[a.Biome] >= TIER[b.Biome] then a.Biome else b.Biome,
			Kind = if e[3] then "Border" else "River",
			Length = (e[2] - e[1]).Magnitude,
		})
	end
	return bridges
end

local function findRoutes(bridges: { Bridge })
	-- roads: camp -> every bridge end (Fernwood: and the outpost gate)
	local report = {}
	local gate = WorldConfig.Base.Gate
	local roadsBy = buildRoads(bridges, Vector2.new(gate.X, WorldConfig.Outpost.Min.Y - 30), report)
	local roads = {}
	for _, list in roadsBy do
		for _, r in list do
			table.insert(roads, r)
		end
	end

	-- footpaths: landmarks and cave mouths, each joined to the nearest point of its biome's roads
	-- (or of the footpaths already made), over walkable ground
	local nodes: { [string]: { Vector2 } } = {}
	local function add(biome: string, p: Vector2)
		nodes[biome] = nodes[biome] or {}
		table.insert(nodes[biome], p)
	end
	for _, l in Landmarks do
		if l.Biome ~= "Outpost" and l.Biome ~= "Fracture" then
			add(WS.BiomeAt(l.Pos.X, l.Pos.Y), l.Pos)
		end
	end
	for _, cave in Mining.Caves do
		add(cave.Biome, cave.Mouth - Vector2.new(cave.InDir.X, cave.InDir.Z) * 10)
	end
	local paths = {}
	local seed = 1
	for biome, list in nodes do
		local tree: { Vector2 } = {}
		local def = Biomes[biome]
		if def and def.Camp then
			table.insert(tree, def.Camp)
		end
		for _, rd in roadsBy[biome] or {} do
			for k = 1, #rd - 1 do
				local p, q = rd[k], rd[k + 1]
				local n = math.max(1, math.floor((q - p).Magnitude / 20))
				for t = 0, n - 1 do
					table.insert(tree, p:Lerp(q, t / n))
				end
			end
		end
		local joined = {}
		if #tree == 0 then
			tree = { list[1] }
			joined[1] = true
		end
		while true do
			local bestJ, bestT, bestD = nil, nil, math.huge
			for j, node in list do
				if not joined[j] then
					local cands = {}
					for _, t in tree do
						local d = (node - t).Magnitude
						if d < 700 and d < bestD then
							table.insert(cands, { t, d })
						end
					end
					table.sort(cands, function(u, v)
						return u[2] < v[2]
					end)
					for ci = 1, math.min(#cands, 24) do
						if segmentOk(cands[ci][1], node, biome) then
							if cands[ci][2] < bestD then
								bestJ, bestT, bestD = j, cands[ci][1], cands[ci][2]
							end
							break
						end
					end
				end
			end
			if not bestJ then
				break
			end
			joined[bestJ] = true
			seed += 1
			if bestD > 6 then
				table.insert(paths, wobble(bestT, list[bestJ], seed * 3.7))
			end
			table.insert(tree, list[bestJ])
		end
		task.wait()
	end

	cached = { Bridges = bridges, Paths = paths, Roads = roads, Grid = hashLines(paths, 12), RoadGrid = hashLines(roads, 40), Report = report }
end

function Network.Get()
	if not cached then
		local bridges = pinnedBridges()
		WS.WithoutLandings(function()
			findRoutes(bridges)
		end)
	end
	return cached
end

-- Studs to the nearest road centre line.
function Network.RoadDist(x: number, z: number): number
	return nearest(Network.Get().RoadGrid, x, z)
end

-- Studs to the nearest trail centre line. Roads count as (wider) trails, so everything that keeps
-- clear of the trails keeps clear of the roads' full width too.
function Network.PathDist(x: number, z: number): number
	local net = Network.Get()
	return math.min(nearest(net.Grid, x, z), nearest(net.RoadGrid, x, z) - (ROAD_HALF - 4))
end

-- Is (x, z) on (or right next to) a bridge deck?
function Network.OnBridge(x: number, z: number, margin: number?): boolean
	local m = margin or 0
	for _, br in Network.Get().Bridges do
		local a, b = Vector2.new(br.A.Pos.X, br.A.Pos.Z), Vector2.new(br.B.Pos.X, br.B.Pos.Z)
		local ab = b - a
		local t = math.clamp((Vector2.new(x, z) - a):Dot(ab) / ab:Dot(ab), 0, 1)
		if (Vector2.new(x, z) - (a + ab * t)).Magnitude < Network.BridgeHalf + 3 + m then
			return true
		end
	end
	return false
end

function Network.Reset()
	cached = nil
end

return Network
