-- Network (edit time): where the bridges go and the dirt trails between everything worth walking to.
--   Network.Get()          -> { Bridges = { Bridge }, Paths = { { Vector2 } } }  (cached, deterministic)
--   Network.PathDist(x, z) -> studs to the nearest trail centre line
--
-- Bridges: one or two per pair of neighbouring biomes (over the border channel), plus crossings of
-- the river inside Riverbend and the Toy canyons. Each is styled like the higher-tier biome (the one
-- you are heading INTO when you walk away from the outpost).
-- Trails: inside each biome, a minimum spanning tree over its camp, landmarks, cave mouth and bridge
-- ends (Fernwood also gets the outpost gate), avoiding water, walls and tall blocks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local WS = require(Shared.Modules.WorldShape)
local Biomes = require(Shared.Config.Biomes).List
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
			for d = 2, 90, 2 do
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
	for _, cand in cands do
		local far = true
		for _, t in taken do
			if (t - cand.P).Magnitude < 420 then
				far = false
				break
			end
		end
		if far and cleanAround(cand.P, 60, a, b) then
			local ea, eb, len = orient(cand.P, a, b)
			if ea and eb and len < 90 then
				local style = if TIER[a] >= TIER[b] then a else b
				return { A = ea, B = eb, Style = style, Kind = "Border", Length = len, Center = cand.P } :: any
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

local cached: any = nil

function Network.Get()
	if cached then
		return cached
	end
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

	-- trail nodes per biome
	local nodes: { [string]: { Vector2 } } = {}
	local function add(biome: string, p: Vector2)
		nodes[biome] = nodes[biome] or {}
		table.insert(nodes[biome], p)
	end
	for name, b in Biomes do
		if b.Camp then
			add(name, b.Camp)
		end
	end
	for _, l in Landmarks do
		if l.Biome ~= "Outpost" and l.Biome ~= "Fracture" then
			add(WS.BiomeAt(l.Pos.X, l.Pos.Y), l.Pos)
		end
	end
	for _, cave in Mining.Caves do
		add(cave.Biome, cave.Mouth - Vector2.new(cave.InDir.X, cave.InDir.Z) * 10)
	end
	for _, br in bridges do
		add(br.A.Biome, Vector2.new(br.A.Pos.X, br.A.Pos.Z))
		add(br.B.Biome, Vector2.new(br.B.Pos.X, br.B.Pos.Z))
	end
	local gate = WorldConfig.Base.Gate
	add("Fernwood", Vector2.new(gate.X, WorldConfig.Outpost.Min.Y - 30))

	local paths = {}
	local seed = 1
	for biome, list in nodes do
		-- Prim's MST from the first node (the camp), over segments that stay walkable
		local inTree = { [1] = true }
		local count = 1
		while count < #list do
			local bi, bj, bd = nil, nil, math.huge
			for i in inTree do
				for j = 1, #list do
					if not inTree[j] then
						local d = (list[i] - list[j]).Magnitude
						if d < bd and d < 700 and segmentOk(list[i], list[j], biome) then
							bi, bj, bd = i, j, d
						end
					end
				end
			end
			if not bi then
				break
			end
			inTree[bj] = true
			count += 1
			seed += 1
			table.insert(paths, wobble(list[bi], list[bj], seed * 3.7))
		end
		task.wait()
	end

	-- spatial hash of trail segments (64-stud buckets) for PathDist
	local grid = {}
	for _, pts in paths do
		for k = 1, #pts - 1 do
			local p, q = pts[k], pts[k + 1]
			for gx = math.floor((math.min(p.X, q.X) - 12) / 64), math.floor((math.max(p.X, q.X) + 12) / 64) do
				for gz = math.floor((math.min(p.Y, q.Y) - 12) / 64), math.floor((math.max(p.Y, q.Y) + 12) / 64) do
					local key = gx * 1000 + gz
					grid[key] = grid[key] or {}
					table.insert(grid[key], { p, q })
				end
			end
		end
	end
	cached = { Bridges = bridges, Paths = paths, Grid = grid }
	return cached
end

function Network.PathDist(x: number, z: number): number
	local net = Network.Get()
	local list = net.Grid[math.floor(x / 64) * 1000 + math.floor(z / 64)]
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
		best = math.min(best, math.sqrt(px * px + pz * pz))
	end
	return best
end

-- Is (x, z) on (or right next to) a bridge deck?
function Network.OnBridge(x: number, z: number, margin: number?): boolean
	local m = margin or 0
	for _, br in Network.Get().Bridges do
		local a, b = Vector2.new(br.A.Pos.X, br.A.Pos.Z), Vector2.new(br.B.Pos.X, br.B.Pos.Z)
		local ab = b - a
		local t = math.clamp((Vector2.new(x, z) - a):Dot(ab) / ab:Dot(ab), 0, 1)
		if (Vector2.new(x, z) - (a + ab * t)).Magnitude < 9 + m then
			return true
		end
	end
	return false
end

function Network.Reset()
	cached = nil
end

return Network
