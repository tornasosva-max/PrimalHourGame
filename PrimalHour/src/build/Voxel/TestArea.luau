-- TestArea: a 160x160-stud slice of the blocky Fernwood, built OUTSIDE the playable valley
-- (around x = -1900) so the owner can approve the look before the real biomes are rebuilt.
-- Ground/cliffs/water/path/bridge are Plastic blocks with studs; props come from a Blender kit
-- (ServerStorage.PropKits.Fernwood) and are scattered by PlaceProps.
--   require(game.ServerStorage.Build.Voxel.TestArea).Build()

local VoxelKit = require(script.Parent.VoxelKit)
local K = VoxelKit
local RGB = K.RGB

local TestArea = {}

local ORIGIN = Vector3.new(-1900, 40, 0) -- patch centre, ground top
local HALF = 80
local CELL = 4
local N = 40
local BASE = -4 -- bottom of the ground caps (relative to ground top)

local PAL = {
	Grass = { RGB(94, 156, 60), RGB(88, 148, 56), RGB(102, 164, 66), RGB(90, 142, 58) },
	Dirt = { RGB(136, 102, 68), RGB(126, 94, 62), RGB(146, 110, 74) },
	Bed = { RGB(128, 120, 98), RGB(110, 104, 88) },
	Rock = { RGB(124, 122, 116), RGB(110, 108, 104), RGB(134, 130, 122), RGB(122, 112, 98) },
	RockDark = RGB(90, 88, 86),
	CliffDirt = RGB(112, 84, 58),
	Moss = RGB(84, 132, 56),
	Vine = RGB(58, 110, 46),
	WaterDeep = RGB(50, 124, 182),
	WaterShallow = RGB(86, 164, 206),
	WaterFall = RGB(140, 200, 230),
	Foam = RGB(232, 244, 250),
	Wood = { RGB(150, 104, 62), RGB(138, 94, 56), RGB(158, 112, 68) },
	WoodDark = RGB(102, 70, 44),
	Stone = RGB(146, 142, 132),
}

local STREAM = { { -86, 26 }, { -50, 20 }, { -20, 8 }, { 6, -10 }, { 20, -30 }, { 24, -58 } }
local PATH = { { -6, 86 }, { -4, 50 }, { -8, 24 }, { -10, 0 }, { -6, -24 }, { 4, -44 }, { 8, -54 } }
local FALL_X = 24
local STAIR_X = 8

local function cc(i: number): number
	return -HALF + (i - 0.5) * CELL
end

local function cliffEdge(x: number): number
	return -56 + 5 * math.noise(x / 26, 3.1, 0.5)
end

-- Works out what every 4x4 cell is: kind, height (studs above ground) and colour.
local function computeCells()
	local cells = {}
	for j = 1, N do
		cells[j] = {}
		for i = 1, N do
			local x, z = cc(i), cc(j)
			local c: any = { kind = "grass", h = 0 }
			local edge = cliffEdge(x)
			local ds = K.DistToPolyline(x, z, STREAM)
			local dp = K.DistToPolyline(x, z, PATH)
			if z < edge then
				local tier = math.min(4, 1 + math.floor((edge - z) / 8))
				c.kind, c.h, c.tier = "cliff", tier * 6, tier
				if math.abs(x - FALL_X) < 4 then
					c.kind, c.h = "fall", tier * 6 - 2
				elseif math.abs(x - STAIR_X) < 4 and tier == 1 then
					c.kind, c.h = "stairs", 0
				end
			elseif ds < 5 then
				c.kind, c.h, c.deep = "water", -2, ds < 2.6
			elseif ds < 8 then
				c.kind = "shore"
			elseif dp < 3.5 then
				c.kind = "path"
			elseif dp < 6.5 then
				c.kind = if K.Hash(i, j, 3) < 0.45 then "path" else "grass" -- patchy blocky transition
			elseif math.noise(x / 22, z / 22, 7.7) > 0.3 then
				c.h = 1 -- low grassy step: the ground is mostly flat, but never one dead plane
			end
			-- colour
			local g = PAL.Grass[K.ClusterIndex(#PAL.Grass, x, z, 30, 11)]
			if c.kind == "grass" then
				c.col = g
			elseif c.kind == "path" or c.kind == "stairs" then
				c.col = PAL.Dirt[K.ClusterIndex(#PAL.Dirt, x, z, 14, 5)]
			elseif c.kind == "shore" then
				c.col = if K.Hash(i, j, 4) < 0.3 then K.Shade(PAL.Dirt[2], 0.85) else K.Shade(g, 0.86) -- wet, darker ground
			elseif c.kind == "water" then
				c.col = if c.deep then PAL.Bed[2] else PAL.Bed[1]
			elseif c.kind == "fall" then
				c.col = PAL.Bed[2]
			else -- cliff top
				c.col = g
			end
			cells[j][i] = c
		end
	end
	-- cliff tops a shade lighter where they drop off (outline effect)
	for j = 1, N do
		for i = 1, N do
			local c = cells[j][i]
			if c.kind == "cliff" then
				for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
					local nb = cells[j + d[2]] and cells[j + d[2]][i + d[1]]
					if nb and nb.h < c.h then
						c.col = K.Shade(c.col, 1.12)
						c.edge = true
						break
					end
				end
			end
		end
	end
	return cells
end

function TestArea.Build()
	local old = workspace:FindFirstChild("RestyleTest")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "RestyleTest"
	local ground = Instance.new("Folder")
	ground.Name = "Ground"
	ground.Parent = folder
	local detail = Instance.new("Folder")
	detail.Name = "Detail"
	detail.Parent = folder
	local kit = VoxelKit.new(ground, 7)
	local O = ORIGIN

	-- local-space box helper (x/z relative to patch centre, y relative to ground top)
	local function box(x0, y0, z0, x1, y1, z1, col, opts)
		return kit:Box(O.X + x0, O.Y + y0, O.Z + z0, O.X + x1, O.Y + y1, O.Z + z1, col, opts)
	end
	local function dbox(x0, y0, z0, x1, y1, z1, col, opts)
		opts = opts or {}
		opts.deco = if opts.deco == nil then true else opts.deco
		opts.parent = detail
		return box(x0, y0, z0, x1, y1, z1, col, opts)
	end

	local cells = computeCells()
	local function cell(i, j)
		return cells[j] and cells[j][i]
	end

	-- 1. Ground caps (top layer of every cell), greedy-merged
	local rects = K.Greedy(N, N, function(i, j)
		local c = cells[j][i]
		local bottom = if c.kind == "cliff" or c.kind == "fall" then c.h - 1 else BASE
		return `{c.h}|{bottom}|{c.col:ToHex()}`
	end)
	for _, r in rects do
		local c = cells[r[2]][r[1]]
		local bottom = if c.kind == "cliff" or c.kind == "fall" then c.h - 1 else BASE
		local x0, z0 = -HALF + (r[1] - 1) * CELL, -HALF + (r[2] - 1) * CELL
		box(x0, bottom, z0, x0 + r[3] * CELL, c.h, z0 + r[4] * CELL, c.col)
	end

	-- 2. Cliff bodies: a dirt band under the grass, then rock strata in 2-stud stripes
	local function isCliff(c)
		return c and (c.kind == "cliff" or c.kind == "fall")
	end
	local STRATA = { PAL.Rock[1], PAL.Rock[2], PAL.Rock[1], PAL.Rock[3], PAL.Rock[4], PAL.Rock[2] }
	for _, r in K.Greedy(N, N, function(i, j)
		return if isCliff(cells[j][i]) then 1 else nil
	end) do
		local x0, z0 = -HALF + (r[1] - 1) * CELL, -HALF + (r[2] - 1) * CELL
		box(x0, BASE, z0, x0 + r[3] * CELL, 0, z0 + r[4] * CELL, PAL.RockDark, { studs = false })
	end
	for _, r in K.Greedy(N, N, function(i, j)
		local c = cells[j][i]
		return if isCliff(c) and c.h > 2 then c.h else nil
	end) do
		local x0, z0 = -HALF + (r[1] - 1) * CELL, -HALF + (r[2] - 1) * CELL
		box(x0, r[5] - 2, z0, x0 + r[3] * CELL, r[5] - 1, z0 + r[4] * CELL, PAL.CliffDirt, { studs = false })
	end
	for b = 0, 12 do
		local y0, y1 = b * 2, b * 2 + 2
		local col = STRATA[b % #STRATA + 1]
		if b == 0 then
			col = K.Shade(col, 0.82) -- darker at the foot (crevice)
		end
		for _, r in K.Greedy(N, N, function(i, j)
			local c = cells[j][i]
			return if isCliff(c) and c.h - 2 >= y1 then 1 else nil
		end) do
			local x0, z0 = -HALF + (r[1] - 1) * CELL, -HALF + (r[2] - 1) * CELL
			box(x0, y0, z0, x0 + r[3] * CELL, y1, z0 + r[4] * CELL, col, { studs = false })
		end
	end

	-- 3. Base slab under the whole patch
	box(-HALF, BASE - 8, -HALF, HALF, BASE, HALF, K.Shade(PAL.CliffDirt, 0.8), { studs = false })

	-- 4. Water: stream (shallow edges lighter, deep middle darker), waterfall steps and sheets
	local WATER_TOP = -0.7
	for _, r in K.Greedy(N, N, function(i, j)
		local c = cells[j][i]
		return if c.kind == "water" then (if c.deep then "d" else "s") else nil
	end) do
		local x0, z0 = -HALF + (r[1] - 1) * CELL, -HALF + (r[2] - 1) * CELL
		dbox(x0, -2, z0, x0 + r[3] * CELL, WATER_TOP, z0 + r[4] * CELL, if r[5] == "d" then PAL.WaterDeep else PAL.WaterShallow, { studs = false, mat = Enum.Material.Glass, transp = 0.25 })
	end
	for j = 1, N do
		for i = 1, N do
			local c = cells[j][i]
			if c.kind == "fall" then
				local x0, z0 = cc(i) - 2, cc(j) - 2
				local top = c.h + 1.2
				dbox(x0, c.h, z0, x0 + 4, top, z0 + 4, PAL.WaterShallow, { studs = false, mat = Enum.Material.Glass, transp = 0.2 })
				local s = cell(i, j + 1)
				if s and s.h < c.h then
					local low = if s.kind == "fall" then s.h + 1.2 else WATER_TOP
					dbox(x0, low, z0 + 4, x0 + 4, top, z0 + 4.9, PAL.WaterFall, { studs = false, mat = Enum.Material.Glass, transp = 0.12 })
					-- foam where it lands
					for f = 0, 2 do
						local fx = x0 + 0.4 + f * 1.3 + kit.Rng:NextNumber(0, 0.3)
						dbox(fx, low - 0.2, z0 + 4.6, fx + 1.1, low + 0.5, z0 + 6.2, PAL.Foam, { studs = false })
					end
				end
			end
		end
	end

	-- 5. Stairs up the first cliff tier
	do
		local zs, zn = -math.huge, math.huge
		for j = 1, N do
			for i = 1, N do
				if cells[j][i].kind == "stairs" then
					zs = math.max(zs, cc(j) + 2)
					zn = math.min(zn, cc(j) - 2)
				end
			end
		end
		if zs > zn then
			local steps = 6
			local depth = (zs - zn) / steps
			for k = 1, steps do
				local z1 = zs - (k - 1) * depth
				local col = if k % 2 == 0 then PAL.Stone else K.Shade(PAL.Stone, 0.92)
				box(STAIR_X - 4, BASE, z1 - depth, STAIR_X + 4, k, z1, col)
				-- mossy step edges here and there
				if K.Hash(k, 1, 21) < 0.5 then
					dbox(STAIR_X - 4 + k % 3, k, z1 - 0.6, STAIR_X - 4 + k % 3 + 2, k + 0.3, z1, PAL.Moss, { studs = false })
				end
			end
		end
	end

	-- 6. Vines, moss and cracks on cliff faces that look south (toward the player)
	for j = 1, N do
		for i = 1, N do
			local c = cells[j][i]
			local s = cell(i, j + 1)
			if c.kind == "cliff" and s and s.h < c.h then
				local x0, zf = cc(i) - 2, cc(j) + 2
				local drop = c.h - math.max(s.h, 0)
				local hsh = K.Hash(i, j, 33)
				if hsh < 0.45 then
					-- hanging vines with leaf nubs
					for v = 1, 1 + math.floor(hsh * 4) do
						local vx = x0 + 0.5 + ((v * 1.37 + hsh * 3) % 3)
						local len = math.min(drop - 1, 3 + math.floor(K.Hash(i + v, j, 34) * 6))
						dbox(vx, c.h - len, zf, vx + 0.5, c.h, zf + 0.5, PAL.Vine, { studs = false })
						for n = 1, math.floor(len / 2) do
							dbox(vx - 0.25, c.h - n * 2, zf, vx + 0.75, c.h - n * 2 + 0.6, zf + 0.7, K.Shade(PAL.Vine, 1.15))
						end
					end
				elseif hsh < 0.7 then
					-- moss spilling over the edge
					dbox(x0 + 0.5, c.h - 1.6, zf, x0 + 3.5, c.h - 0.2, zf + 0.4, PAL.Moss, { studs = false })
					dbox(x0 + 1, c.h - 2.6, zf, x0 + 2.5, c.h - 1.6, zf + 0.4, K.Shade(PAL.Moss, 0.9), { studs = false })
				elseif hsh < 0.85 and drop >= 6 then
					-- a crack: darker zig-zag line in the rock
					local y = 1 + (hsh * 10) % math.max(drop - 4, 1)
					dbox(x0 + 0.8, y, zf, x0 + 1.2, y + 2, zf + 0.2, PAL.RockDark, { studs = false })
					dbox(x0 + 1.2, y + 1.6, zf, x0 + 2.6, y + 2, zf + 0.2, PAL.RockDark, { studs = false })
				end
			end
		end
	end

	-- 7. Bridge over the stream where the path crosses it
	do
		local bx, z0, z1 = -10, -10, 11
		local w = 3
		for z = z0, z1 - 1 do
			local zc = (z + 0.5 - (z0 + z1) / 2) / ((z1 - z0) / 2)
			local y = 0.4 + 1.2 * (1 - zc * zc)
			local col = PAL.Wood[(z % 3) + 1]
			box(bx - w, y - 0.5, z, bx + w, y, z + 0.95, col)
		end
		for _, side in { -1, 1 } do
			local px = bx + side * (w + 0.4)
			for _, pz in { z0, -3, 4, z1 - 1 } do
				local zc = (pz + 0.5 - (z0 + z1) / 2) / ((z1 - z0) / 2)
				local y = 0.4 + 1.2 * (1 - zc * zc)
				box(px - 0.4, -2, pz, px + 0.4, y + 2.6, pz + 0.8, PAL.WoodDark)
				dbox(px - 0.5, y + 2.6, pz - 0.1, px + 0.5, y + 3, pz + 0.9, PAL.Wood[3])
			end
			-- rail segments following the arch
			for z = z0, z1 - 2, 3 do
				local zc = (z + 1.5 - (z0 + z1) / 2) / ((z1 - z0) / 2)
				local y = 0.4 + 1.2 * (1 - zc * zc)
				box(px - 0.25, y + 1.9, z, px + 0.25, y + 2.3, z + 3, PAL.Wood[1])
			end
		end
		-- support beams under the deck
		for _, side in { -1, 1 } do
			box(bx + side * 2 - 0.4, -1.2, z0, bx + side * 2 + 0.4, 0.2, z1, PAL.WoodDark, { studs = false })
		end
	end

	-- 8. Rocks and foam in the stream
	for k, t in { { -40, 17, 2.2 }, { -2, -2, 1.6 }, { 14, -20, 2 }, { -64, 23, 1.4 } } do
		local x, z, s = t[1], t[2], t[3]
		local col = PAL.Rock[(k % 3) + 1]
		box(x - s, -2, z - s * 0.8, x + s, 0.2 + s * 0.3, z + s * 0.8, col)
		box(x - s * 0.5, 0.2 + s * 0.3, z - s * 0.5, x + s * 0.7, 0.9 + s * 0.4, z + s * 0.4, K.Shade(col, 1.08))
		dbox(x - s * 0.4, 0.9 + s * 0.4, z - s * 0.4, x + s * 0.4, 1.2 + s * 0.4, z + s * 0.2, PAL.Moss)
		dbox(x - s - 1.2, WATER_TOP - 0.1, z - 0.6, x - s, WATER_TOP + 0.15, z + 0.6, PAL.Foam, { studs = false })
		dbox(x + s, WATER_TOP - 0.1, z - 0.4, x + s + 0.8, WATER_TOP + 0.15, z + 0.4, PAL.Foam, { studs = false })
	end

	folder.Parent = workspace
	return { parts = kit.Count, cells = N * N }
end

-- Scatter the Blender Fernwood kit over the test patch (run after Build and PropKit.Install).
function TestArea.PlaceProps()
	local PropKit = require(script.Parent.PropKit)
	local folder = workspace:FindFirstChild("RestyleTest")
	assert(folder, "run TestArea.Build() first")
	local old = folder:FindFirstChild("Props")
	if old then
		old:Destroy()
	end
	local props = Instance.new("Folder")
	props.Name = "Props"
	local cells = computeCells()
	local rng = Random.new(42)
	local placed = {}
	local count = 0

	local function cellAt(x, z)
		local i = math.floor((x + HALF) / CELL) + 1
		local j = math.floor((z + HALF) / CELL) + 1
		return cells[j] and cells[j][i]
	end
	-- every cell under the footprint must be an allowed kind at one height
	local function footprintOk(x, z, r, kinds)
		local h
		for _, o in { { 0, 0 }, { r, 0 }, { -r, 0 }, { 0, r }, { 0, -r }, { r * 0.7, r * 0.7 }, { -r * 0.7, -r * 0.7 }, { r * 0.7, -r * 0.7 }, { -r * 0.7, r * 0.7 } } do
			local px, pz = x + o[1], z + o[2]
			if math.abs(px) > HALF - 1 or math.abs(pz) > HALF - 1 then
				return nil
			end
			local c = cellAt(px, pz)
			if not c or not kinds[c.kind] or c.edge then
				return nil
			end
			if h and c.h ~= h then
				return nil
			end
			h = c.h
		end
		return h
	end
	local function free(x, z, r, small)
		for _, p in placed do
			local rr = if small then p[3] * 0.45 + r * 0.5 else p[3] + r
			if (p[1] - x) ^ 2 + (p[2] - z) ^ 2 < rr * rr then
				return false
			end
		end
		return true
	end
	local function put(name, x, z, h, r, rotDeg)
		local cf = CFrame.new(ORIGIN + Vector3.new(x, h, z)) * CFrame.Angles(0, math.rad(rotDeg or 90 * rng:NextInteger(0, 3)), 0)
		if PropKit.Place("Fernwood", name, cf, props, 0.93 + rng:NextNumber() * 0.07) then
			count += 1
		end
		table.insert(placed, { x, z, r })
	end
	local GROUND = { grass = true }
	local OPEN = { grass = true, shore = true }
	local CLIFFTOP = { cliff = true }

	-- tries random spots until `n` are placed. test(x, z, ds, dp) adds placement rules.
	local function scatter(names, n, r, kinds, test, small)
		local made, tries = 0, 0
		while made < n and tries < n * 60 do
			tries += 1
			local x, z = rng:NextNumber(-HALF + 3, HALF - 3), rng:NextNumber(-HALF + 3, HALF - 3)
			local ds, dp = K.DistToPolyline(x, z, STREAM), K.DistToPolyline(x, z, PATH)
			if (not test or test(x, z, ds, dp)) and free(x, z, r, small) then
				local h = footprintOk(x, z, r * (if small then 0.5 else 0.8), kinds)
				if h then
					put(names[rng:NextInteger(1, #names)], x, z, h, r)
					made += 1
				end
			end
		end
		return made
	end

	-- hero landmark first
	put("FW_GiantTree_Trunk", -44, -24, 0, 11, 0)
	for _, piece in { "FW_GiantTree_Crown", "FW_GiantTree_Crown1", "FW_GiantTree_Crown2", "FW_GiantTree_Crown3", "FW_GiantTree_Crown4", "FW_GiantTree_Vines" } do
		PropKit.Place("Fernwood", piece, CFrame.new(ORIGIN + Vector3.new(-44, 0, -24)), props, 1)
		count += 1
	end
	put("FW_Nest", -31, -34, 0, 3, 0)
	put("FW_Bones", 34, 34, cellAt(34, 34).h, 5, 90)

	-- groves: trees prefer places where a low-frequency noise says "forest" (meadows stay open)
	local function grove(x, z)
		return math.noise(x / 45, z / 45, 3.3) > -0.05
	end
	scatter({ "FW_Tree_A", "FW_Tree_B", "FW_Tree_Tall" }, 12, 4.5, GROUND, function(x, z, ds, dp)
		return ds > 10 and dp > 8 and grove(x, z)
	end)
	scatter({ "FW_Tree_C" }, 6, 2.6, GROUND, function(x, z, ds, dp)
		return ds > 9 and dp > 6
	end)
	scatter({ "FW_Tree_A", "FW_Tree_C" }, 5, 4, CLIFFTOP)
	scatter({ "FW_TreeFern_A", "FW_TreeFern_B" }, 7, 2.2, OPEN, function(x, z, ds, dp)
		return ds > 8 and ds < 18 and dp > 5
	end)
	scatter({ "FW_Cycad" }, 6, 2, GROUND, function(x, z, ds, dp)
		return dp > 5
	end)
	scatter({ "FW_Log" }, 2, 5.5, GROUND, function(x, z, ds, dp)
		return ds > 9 and dp > 8
	end)
	scatter({ "FW_Stump" }, 3, 2.2, GROUND, function(x, z, ds, dp)
		return dp > 6
	end)
	-- boulders gather at the foot of the cliff and along the banks
	scatter({ "FW_Rock_A" }, 6, 3.5, OPEN, function(x, z, ds, dp)
		return dp > 6 and (z < cliffEdge(x) + 12 or ds < 12)
	end)
	scatter({ "FW_Rock_Flat" }, 2, 4.5, GROUND, function(x, z, ds, dp)
		return dp > 7
	end)
	scatter({ "FW_Rock_B" }, 12, 1.8, OPEN, function(x, z, ds, dp)
		return dp > 4
	end)
	scatter({ "FW_Bush_A", "FW_Bush_B" }, 16, 2.6, GROUND, function(x, z, ds, dp)
		return dp > 4.5 and (dp < 10 or grove(x, z))
	end)
	-- ground cover (small, may tuck in under canopies)
	scatter({ "FW_Fern_A", "FW_Fern_B" }, 70, 1.3, OPEN, function(x, z, ds, dp)
		return dp > 4 and ds > 6
	end, true)
	scatter({ "FW_Fern_A", "FW_Fern_B" }, 10, 1.3, CLIFFTOP, nil, true)
	scatter({ "FW_Grass" }, 45, 1.6, OPEN, function(x, z, ds, dp)
		return dp > 3.5
	end, true)
	scatter({ "FW_Flowers_A", "FW_Flowers_B" }, 22, 1.6, GROUND, function(x, z, ds, dp)
		return dp > 4 and math.noise(x / 18, z / 18, 9.1) > 0.1 -- flower meadows, not everywhere
	end, true)
	scatter({ "FW_Mushrooms" }, 8, 1.2, GROUND, function(x, z, ds, dp)
		return dp > 4 and grove(x, z)
	end, true)

	-- glowing mushrooms (night accents): plain Neon parts, a few clusters by the cliff foot
	local glow = VoxelKit.new(props, 5)
	local GLOW = RGB(120, 232, 214)
	local made = 0
	for _ = 1, 200 do
		if made >= 6 then
			break
		end
		local x = rng:NextNumber(-HALF + 5, HALF - 5)
		local z = cliffEdge(x) + rng:NextNumber(2.5, 6)
		local c = cellAt(x, z)
		if c and c.kind == "grass" and free(x, z, 1.5, true) and math.abs(x - STAIR_X) > 6 and math.abs(x - FALL_X) > 8 then
			for k = 1, 3 do
				local ox, oz = x + (k - 2) * 0.9, z + (k % 2) * 0.7
				local hgt = 0.6 + k * 0.25
				local y = ORIGIN.Y + c.h
				glow:Block(Vector3.new(0.4, hgt, 0.4), CFrame.new(ORIGIN.X + ox, y + hgt / 2, ORIGIN.Z + oz), RGB(220, 230, 222), { deco = true, studs = false })
				glow:Block(Vector3.new(1, 0.4, 1), CFrame.new(ORIGIN.X + ox, y + hgt + 0.2, ORIGIN.Z + oz), GLOW, { deco = true, studs = false, mat = Enum.Material.Neon })
			end
			table.insert(placed, { x, z, 1.5 })
			made += 1
		end
	end

	props.Parent = folder
	return { props = count, glowParts = glow.Count }
end

-- Exposed for PlaceProps (and later biome builders): what is at local (x, z)?
function TestArea.Layout()
	return { Origin = ORIGIN, Half = HALF, Cell = CELL, N = N, Cells = computeCells(), Stream = STREAM, Path = PATH }
end

return TestArea
