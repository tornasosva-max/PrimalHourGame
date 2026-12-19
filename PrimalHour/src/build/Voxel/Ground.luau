-- Ground (edit time): builds the blocky valley floor from Shared.Modules.WorldShape into
-- workspace.Landscape (Plastic blocks with classic studs on top; see PrimalHour/RESTYLE_PLAN.md).
--   require(game.ServerStorage.Build.Voxel.Ground).BuildAsync()
--
-- Per 64x64-cell chunk (256 studs):
--   caps    the top 2 studs of every cell, greedy-merged by height + colour
--   skirts  cliff faces: from the lowest neighbour up to under the cap (no hidden volume is built);
--           tall faces are split into bands (walls every 12 studs, toy towers every 8) so the walls
--           read as rock strata and the toy towers as stacked blocks
--   water   see-through slabs at SeaLevel (no collision / queries: the invisible Terrain water
--           underneath does swimming, fishing and the airboat), waterfalls where a channel meets a wall
-- Cave mazes stay Terrain for now (CaveBuilder.Carve); skirts never reach down into a cave
-- (CaveBuilder.CutAt), so every mine entrance stays open.
-- v133:
--   * the map reaches out to +-1520 (the mine mazes run that far under the mountains), and the
--     skyline peaks past the rim get their own tops (snow, frosting, toy colours...) and rock
--   * every mine entrance is a SLEEVE of ground blocks (CaveBuilder.SleeveAt): solid columns round a
--     tunnel that follows the ramp, so nothing under the map can be seen or reached from it
--   * cliff tops hang over their faces as a lip of the top colour (grass, snow, frosting drips)
--   * the Magma Fields: stepped volcanoes with lava streams running down their steps (glowing
--     faces), a lava crater on top, and thin glowing cracks across the ash

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WS = require(ReplicatedStorage.Shared.Modules.WorldShape)
local VoxelKit = require(script.Parent.VoxelKit)
local Palettes = require(script.Parent.Palettes)
local Network = require(script.Parent.Network)
local CaveBuilder = require(script.Parent.Parent.CaveBuilder)
local Mining = require(ReplicatedStorage.Shared.Config.Mining)
local WorldConfig = require(ReplicatedStorage.Shared.Config.World)

local K = VoxelKit
local Ground = {}

local CELL = WS.Cell
local CHUNK = 64
local LIMIT = 1520 -- v133: past the skyline peaks and every mine maze under them (was 1264)
local I0 = -LIMIT // CELL
local NCHUNK = math.ceil((2 * LIMIT / CELL) / CHUNK)
local SEA = WS.SeaLevel
local CAP = 2
Ground.Limit = LIMIT

-- v133: past the playable square the walls are skyline peaks seen from afar (on WorldShape's 32-stud
-- grid): their drips line up there, so they merge into far fewer blocks
local FAR = WS.Half + 16
local function farOut(x: number?, z: number?): boolean
	return x ~= nil and z ~= nil and math.max(math.abs(x), math.abs(z)) > FAR
end

local function bandSize(c): number
	if c.Volcano then
		return WS.VolcanoStep
	end
	if c.Biome == "Redstone" and c.Kind ~= "wall" then
		return WS.ToyTier
	end
	return WS.WallTier
end

-- v133 the colour band a height falls in: one terrace tall near the valley floor, two terraces tall high
-- up the valley walls (DOUBLE_FROM studs up) and all the way up the peaks past the playable square, so
-- the tall walls take half the blocks. Returns the band's first terrace, its floor and its height.
local DOUBLE_FROM = 48
local function bandOf(c, y: number, x: number, z: number): (number, number, number)
	local L = WS.Level[c.Biome] or 22
	local size = bandSize(c)
	if c.Kind == "wall" and not c.Volcano then
		local start = if farOut(x, z) then 0 else DOUBLE_FROM
		if y - L >= start then
			local k = math.floor((y - L - start) / (2 * size))
			return start // size + 2 * k, L + start + k * 2 * size, 2 * size
		end
	end
	local k = math.floor((y - L) / size)
	return k, L + k * size, size
end

-- a skyline peak (a wall terrace high above the valley walls)?
local function isPeak(c): boolean
	local pal = Palettes.Of(c.Biome)
	return c.Kind == "wall" and not c.Volcano and pal.PeakTier ~= nil and (c.Tier or 0) >= pal.PeakTier
end

-- cave prefilter: only columns near a cave ask CaveBuilder.CutAt (it is not cheap)
local caveZones = {}
for _, cave in Mining.Caves do
	table.insert(caveZones, { P = Vector2.new(cave.Mouth.X, cave.Mouth.Y), R = cave.Start + cave.Depth + cave.HalfW + 60 })
end
local function nearCave(x: number, z: number): boolean
	for _, zn in caveZones do
		if (Vector2.new(x, z) - zn.P).Magnitude < zn.R then
			return true
		end
	end
	return false
end

-- Top colour + surface style of a cell
-- colour patches are decided on coarse grids so the caps merge into big blocks (part count!)
local function macro(v: number, size: number): number
	return (math.floor(v / size) + 0.5) * size
end

-- Toy towers: one muted toy colour per tower (decided in big patches, so a tower is one colour),
-- its stacked blocks alternating two shades of it.
local function toyColour(x: number, z: number, block: number): Color3
	local rock = Palettes.Biomes.Redstone.Rock
	local base = rock[K.ClusterIndex(#rock, macro(x, 16), macro(z, 16), 80, 21)]
	return if block % 2 == 0 then base else K.Shade(base, 0.86)
end

-- v133 the toy skyline: towers of muted toy blocks (one colour per 32-stud tower, shades alternating)
local function toyPeak(x: number, z: number, block: number): Color3
	local pk = Palettes.Biomes.Redstone.Peak
	local base = pk[K.ClusterIndex(#pk, macro(x, 32), macro(z, 32), 90, 27)]
	return if block % 2 == 0 then base else K.Shade(base, 0.86)
end

local function capLook(c, x: number, z: number, _i: number, _j: number): (Color3, string)
	local pal = Palettes.Of(c.Biome)
	local kind = c.Kind
	local m16x, m16z = macro(x, 16), macro(z, 16)
	if kind == "water" then
		return pal.Bed[K.ClusterIndex(#pal.Bed, m16x, m16z, 40, 3)], "plastic"
	elseif kind == "lava" then
		local sp = pal.Special or Palettes.Biomes.Cinder.Special
		return sp[K.ClusterIndex(#sp, macro(x, 8), macro(z, 8), 24, 4)], "neon"
	elseif kind == "tar" or kind == "ice" then
		local sp = pal.Special or pal.Bed
		return sp[K.ClusterIndex(#sp, m16x, m16z, 48, 5)], "smooth"
	elseif kind == "wall" then
		if c.Volcano and pal.VolcanoTop then
			return pal.VolcanoTop[(c.Tier or 1) % #pal.VolcanoTop + 1], "plastic"
		end
		if isPeak(c) then
			if c.Biome == "Redstone" then
				return toyPeak(x, z, c.Tier or 0), "plastic"
			end
			return pal.Peak[(c.Tier or 1) % #pal.Peak + 1], "plastic"
		end
		return pal.WallTop[((c.Tier or 1) - 1) % #pal.WallTop + 1], "plastic" -- one shade per terrace
	elseif kind == "bank" then
		return pal.Bank[K.ClusterIndex(#pal.Bank, macro(x, 8), macro(z, 8), 40, 6)], "plastic"
	end
	-- ground / pad
	if c.Biome == "Redstone" and c.Tier then
		return toyColour(x, z, c.Tier - 1), "plastic" -- toy tower top: its top block's colour
	end
	if c.Biome == "Cinder" and c.Edge == 0 and pal.Rim then
		return pal.Rim, "plastic"
	end
	-- v130: inside the base walls the yard is paved by OutpostBuilder; the meadow round the walls
	-- (still Outpost pad) keeps the roads that skirt the base
	local om, oM = WorldConfig.Outpost.Min, WorldConfig.Outpost.Max
	if c.Biome ~= "Outpost" or x < om.X or x > oM.X or z < om.Y or z > oM.Y then
		-- v123: the car roads (a kerb band along both edges)
		local rd = Network.RoadDist(x, z)
		if rd < Network.RoadHalf and pal.Road then
			if rd >= Network.RoadHalf - 2 then
				return pal.Kerb, "plastic"
			end
			return pal.Road[K.ClusterIndex(#pal.Road, m16x, m16z, 40, 9)], "plastic"
		end
		if Network.PathDist(x, z) < 4 then
			return pal.Path[K.ClusterIndex(#pal.Path, m16x, m16z, 40, 5)], "plastic"
		end
	end
	-- v133 Magma: a glowing crack in the ash (a groove one stud deep)
	if c.Crack and pal.Crack then
		return pal.Crack, "crack"
	end
	-- Toy Box: a checkered play mat (big 32-stud tiles)
	if pal.Checker then
		return pal.Checker[(math.floor(x / 32) + math.floor(z / 32)) % 2 + 1], "plastic"
	end
	-- calm blotches on a 16-stud grid
	return pal.Top[K.ClusterIndex(#pal.Top, m16x, m16z, 70, 11)], "plastic"
end

local function rockColour(c, y: number, x: number, z: number): Color3
	local pal = Palettes.Of(c.Biome)
	local band, _, size = bandOf(c, y, x, z)
	local double = size > bandSize(c)
	if c.Volcano then
		local vr = pal.VolcanoRock or pal.Rock
		return vr[band % #vr + 1]
	end
	if c.Biome == "Redstone" then
		if c.Kind == "wall" then
			if pal.PeakTier and band >= pal.PeakTier then
				return toyPeak(x, z, band) -- (v133: toy blocks stacked on the wooden walls)
			end
			return pal.WallRock[band % #pal.WallRock + 1]
		elseif c.Tier then
			return toyColour(x, z, band)
		end
		return pal.Under
	end
	if c.Kind == "wall" then
		-- v133: every 4th terrace face is a contrasting band (every 3rd double band out on the peaks),
		-- and the skyline peaks have their own rock
		if pal.Accent and (if double then (band // 2) % 3 == 1 else band % 4 == 3) then
			return pal.Accent
		end
		if pal.PeakRock and band >= (pal.PeakTier or 99) - 2 then
			return pal.PeakRock[(band * 3) % #pal.PeakRock + 1]
		end
	end
	-- (x3: neighbouring strata never share a shade; double bands step 2 terraces, so count those)
	local idx = if double then band // 2 else band
	return pal.Rock[(idx * 3) % #pal.Rock + 1]
end

-- strata from y1 down to y0 (one colour band per terrace, two high up) appended to `list`
local function strata(list: { any }, c, y0: number, y1: number, x: number, z: number)
	local y = y1
	while y > y0 do
		local _, bandFloor = bandOf(c, y - 0.001, x, z)
		local yb = math.max(y0, bandFloor)
		table.insert(list, { yb, y, rockColour(c, yb + 0.01, x, z) })
		y = yb
	end
end

-- v133 the top of a wall's cliff face: the top colour hangs 1-3 studs down it (grass, snow, icing;
-- decided on a 16-stud grid so it reads as drips; an even 2 studs high up and out on the peaks, where it
-- is only seen from afar and whole terrace edges then merge into one block). Returns where rock starts.
local function lip(list: { any }, c, y0: number, y1: number, x: number, z: number): number
	local pal = Palettes.Of(c.Biome)
	local drip = if c.Volcano then nil elseif isPeak(c) then pal.PeakDrip else pal.Drip
	local y = y1
	if drip then
		local high = farOut(x, z) or y1 - (WS.Level[c.Biome] or 22) > DOUBLE_FROM
		local d = if high then 2 else 1 + math.floor(K.Hash(math.floor(x / 16), math.floor(z / 16), 7) * 3)
		local yb = math.max(y0, y - d)
		table.insert(list, { yb, y, drip })
		y = yb
	end
	return y
end

local ROOF = 4 -- thickness of a mine sleeve's roof (and how far its walls reach above it)

local function buildChunk(ci: number, cj: number, parent: Instance): number
	local kit = VoxelKit.new(parent, ci * 31 + cj)
	local i0, j0 = I0 + ci * CHUNK, I0 + cj * CHUNK
	-- cells with a 1-cell ring around the chunk
	local cells = table.create(CHUNK + 2)
	for b = 0, CHUNK + 1 do
		local row = table.create(CHUNK + 2)
		for a = 0, CHUNK + 1 do
			row[a] = WS.CellAt((i0 - 1 + a + 0.5) * CELL, (j0 - 1 + b + 0.5) * CELL)
		end
		cells[b] = row
	end
	local function at(a: number, b: number)
		return cells[b][a]
	end
	local x0, z0 = (i0) * CELL, (j0) * CELL
	local function wx(a: number): number
		return x0 + (a - 1) * CELL
	end
	local function wz(b: number): number
		return z0 + (b - 1) * CELL
	end

	-- v133 mine sleeves (CaveBuilder.SleeveAt), per cell including the ring
	local sleeveCache = {}
	local function sleeveOf(a: number, b: number)
		local k = b * (CHUNK + 2) + a
		local v = sleeveCache[k]
		if v == nil then
			v = false
			local x, z = wx(a) + CELL / 2, wz(b) + CELL / 2
			if nearCave(x, z) then
				local bottom, floor, top = CaveBuilder.SleeveAt(x, z)
				if bottom then
					v = { Bottom = bottom, Floor = floor, Top = top }
				end
			end
			sleeveCache[k] = v
		end
		return v
	end
	-- the top of a cell's top block: a tunnel cell with no room for a roof (in front of the cliff) is an
	-- open cutting, so its top block is the tunnel floor
	local function topOf(a: number, b: number): number
		local c = at(a, b)
		local s = sleeveOf(a, b)
		if s and s.Floor and s.Top > c.H - CAP and s.Floor < c.H - 1 then
			return s.Floor
		end
		return c.H
	end

	-- per-cell look, skirt range and cave cut
	local looks, styles, lows, tops = {}, {}, {}, {}
	for b = 1, CHUNK do
		looks[b], styles[b], lows[b], tops[b] = {}, {}, {}, {}
		for a = 1, CHUNK do
			local c = at(a, b)
			local x, z = wx(a) + CELL / 2, wz(b) + CELL / 2
			local top = topOf(a, b)
			tops[b][a] = top
			local col, style = capLook(c, x, z, i0 + a - 1, j0 + b - 1)
			local s = sleeveOf(a, b)
			if s and top ~= c.H then
				local path = Palettes.Of(c.Biome).Path
				col, style = path[K.ClusterIndex(#path, macro(x, 16), macro(z, 16), 40, 5)], "plastic"
			end
			looks[b][a], styles[b][a] = col, style
			local low = math.min(topOf(a + 1, b), topOf(a - 1, b), topOf(a, b + 1), topOf(a, b - 1))
			if low < top - CAP then
				local bottom = low - 1
				if not s and nearCave(x, z) then
					local cut = CaveBuilder.CutAt(x, z)
					if cut then
						bottom = math.max(bottom, cut)
					end
				end
				if bottom < top - CAP then
					lows[b][a] = bottom
				end
			end
		end
	end

	-- 1. caps
	for _, r in K.Greedy(CHUNK, CHUNK, function(a, b)
		return `{tops[b][a]}|{styles[b][a]}|{looks[b][a]:ToHex()}`
	end) do
		local a, b, w, d = r[1], r[2], r[3], r[4]
		local c = at(a, b)
		local top = tops[b][a]
		local style = styles[b][a]
		local opts: any = nil
		if style == "neon" then
			opts = { studs = false, mat = Enum.Material.Neon, name = "Lava" }
		elseif style == "crack" then
			opts = { studs = false, mat = Enum.Material.Neon, name = "Crack" }
		elseif style == "smooth" then
			opts = { studs = false, mat = Enum.Material.SmoothPlastic, name = if c.Kind == "tar" then "Chocolate" else "Ice", refl = if c.Kind == "tar" then 0.03 else 0.12 } -- (a sky reflection turns chocolate grey)
		else
			opts = { name = "Ground" }
		end
		local p = kit:Box(wx(a), top - CAP, wz(b), wx(a) + w * CELL, top, wz(b) + d * CELL, looks[b][a], opts)
		p.CanTouch = false
	end

	-- 2. skirts (cliff faces), split into colour bands; mine sleeves
	-- a piece is { y0, y1, colour, flag } (flag "neon" = glowing lava, "floor" = a studded walking top)
	local pieces = {}
	for b = 1, CHUNK do
		pieces[b] = {}
		for a = 1, CHUNK do
			local bottom = lows[b][a]
			local s = sleeveOf(a, b)
			local c = at(a, b)
			local x, z = wx(a) + CELL / 2, wz(b) + CELL / 2
			local top = tops[b][a] - CAP
			local pal = Palettes.Of(c.Biome)
			local list = {}
			if s then
				-- v133 the mine sleeve: solid block walls, floor and roof round the tunnel
				if s.Floor then
					if tops[b][a] == c.H then
						-- under the mountain: a studded floor, and a roof (right up to the cap where the
						-- cliff face over the entrance shows)
						local path = pal.Path
						table.insert(list, { s.Floor - CAP, s.Floor, path[K.ClusterIndex(#path, macro(x, 16), macro(z, 16), 40, 5)], "floor" })
						strata(list, c, s.Bottom, s.Floor - CAP, x, z)
						local roofTop = if bottom then top else math.min(top, s.Top + ROOF)
						if roofTop > s.Top then
							strata(list, c, s.Top, roofTop, x, z)
						end
					else
						strata(list, c, s.Bottom, top, x, z) -- (open cutting: the cap is the floor)
					end
				else
					local y0 = if bottom then math.min(s.Bottom, bottom) else s.Bottom
					local y1 = if bottom then top else math.min(top, s.Bottom + 10 + CaveBuilder.SleeveHeight + ROOF)
					if y1 > y0 then
						local y = if bottom and y1 == top and c.Kind == "wall" then lip(list, c, y0, y1, x, z) else y1
						strata(list, c, y0, y, x, z)
					end
				end
			elseif bottom then
				local lowCell = math.min(topOf(a + 1, b), topOf(a - 1, b), topOf(a, b + 1), topOf(a, b - 1))
				local waterBelow = lowCell <= WS.BedLevel + 0.5
				if c.Kind == "lava" and c.Volcano then
					-- lava pouring down the volcano's steps: the whole face glows
					table.insert(list, { bottom, top, pal.Special[1], "neon" })
				elseif waterBelow and c.Kind ~= "wall" then
					local col = K.Shade(pal.Bank[1], 0.82)
					table.insert(list, { bottom, top, col })
				elseif c.Kind == "wall" then
					-- v133: grass / snow / icing hanging over the edge, then strata
					strata(list, c, bottom, lip(list, c, bottom, top, x, z), x, z)
				elseif c.H - lowCell >= 5 then
					-- dirt / sponge / snow band right under the top, then strata
					local under = if c.Biome == "Redstone" then nil else pal.Under
					local y = top
					if under and top - 1 > bottom then
						table.insert(list, { top - 1, top, under })
						y = top - 1
					end
					strata(list, c, bottom, y, x, z)
				else
					table.insert(list, { bottom, top, pal.Under })
				end
			end
			if #list > 0 then
				pieces[b][a] = list
			end
		end
	end
	-- merge pieces with the same (y0, y1, colour, flag) into rectangles: bucket the cells per key in one
	-- pass, then greedy-merge each key inside its own bounding box
	local buckets = {}
	for b = 1, CHUNK do
		for a = 1, CHUNK do
			for _, pc in pieces[b][a] or {} do
				local key = `{pc[1]}|{pc[2]}|{pc[3]:ToHex()}|{pc[4] or ""}`
				local bk = buckets[key]
				if not bk then
					bk = { Piece = pc, Cells = {}, A0 = a, A1 = a, B0 = b, B1 = b }
					buckets[key] = bk
				end
				bk.Cells[(b - 1) * CHUNK + a] = true
				bk.A0, bk.A1 = math.min(bk.A0, a), math.max(bk.A1, a)
				bk.B0, bk.B1 = math.min(bk.B0, b), math.max(bk.B1, b)
			end
		end
	end
	for _, bk in buckets do
		local pc = bk.Piece
		local opts: any = if pc[4] == "neon" then { studs = false, mat = Enum.Material.Neon, name = "LavaFall" }
			elseif pc[4] == "floor" then { name = "Ground" }
			else { studs = false, name = "Cliff" }
		local wa, wb = bk.A1 - bk.A0 + 1, bk.B1 - bk.B0 + 1
		for _, r in K.Greedy(wa, wb, function(i, j)
			return if bk.Cells[(bk.B0 + j - 2) * CHUNK + bk.A0 + i - 1] then 1 else nil
		end) do
			local a, b, w, d = bk.A0 + r[1] - 1, bk.B0 + r[2] - 1, r[3], r[4]
			local p = kit:Box(wx(a), pc[1], wz(b), wx(a) + w * CELL, pc[2], wz(b) + d * CELL, pc[3], opts)
			p.CanTouch = false
		end
	end

	-- 3. water surfaces (deep in the middle, lighter at the edges)
	for _, r in K.Greedy(CHUNK, CHUNK, function(a, b)
		local c = at(a, b)
		if c.Kind ~= "water" then
			return nil
		end
		-- v124: a biome may tint its own water (Shipwreck Bay: turquoise); the key keeps them apart
		local tag = if Palettes.Of(c.Biome).Water then c.Biome else ""
		for _, o in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { -1, -1 }, { 1, -1 }, { -1, 1 } } do
			if at(a + o[1], b + o[2]).Kind ~= "water" then
				return "s" .. tag
			end
		end
		return "d" .. tag
	end) do
		local a, b, w, d = r[1], r[2], r[3], r[4]
		local key = r[5]
		local own = if #key > 1 then Palettes.Biomes[string.sub(key, 2)].Water else nil
		local water = own or Palettes.Water
		local col = if string.sub(key, 1, 1) == "d" then water.Deep else water.Shallow
		kit:Box(wx(a), SEA - 0.6, wz(b), wx(a) + w * CELL, SEA, wz(b) + d * CELL, col, {
			studs = false, deco = true, mat = Enum.Material.SmoothPlastic, transp = Palettes.Water.Transparency, name = "Water",
		})
	end

	-- 4. waterfalls: where a channel runs into a wall, water pours down the cliff face
	-- (v133: they start AT the water surface and the corner cells get one sheet + one foam, so no two
	-- see-through faces share a plane any more - that flickered)
	for b = 1, CHUNK do
		for a = 1, CHUNK do
			local c = at(a, b)
			if c.Kind == "water" then
				local foam = false
				for k, o in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
					local n = at(a + o[1], b + o[2])
					if n.Kind == "wall" then
						local top = math.min(n.H, SEA + 26)
						local fx = wx(a) + (if o[1] == 1 then CELL - 0.8 elseif o[1] == -1 then 0 else 0)
						local fz = wz(b) + (if o[2] == 1 then CELL - 0.8 elseif o[2] == -1 then 0 else 0)
						local sx = if o[1] ~= 0 then 0.8 else CELL
						local sz = if o[2] ~= 0 then 0.8 else CELL
						if k >= 3 then
							-- a z-facing sheet next to an x-facing one: stop short of the corner
							if at(a + 1, b).Kind == "wall" then
								sx -= 0.8
							end
							if at(a - 1, b).Kind == "wall" then
								fx += 0.8
								sx -= 0.8
							end
						end
						kit:Box(fx, SEA, fz, fx + sx, top, fz + sz, Color3.fromRGB(150, 206, 234), {
							studs = false, deco = true, mat = Enum.Material.SmoothPlastic, transp = 0.15, name = "Waterfall",
						})
						if not foam then
							foam = true
							-- foam where it lands
							kit:Box(wx(a) + 0.4, SEA - 0.3, wz(b) + 0.4, wx(a) + CELL - 0.4, SEA + 0.35, wz(b) + CELL - 0.4, Color3.fromRGB(232, 244, 250), {
								studs = false, deco = true, name = "Foam",
							})
						end
					end
				end
			end
		end
	end
	return kit.Count
end

-- Builds the whole valley floor. Yields between chunks. Returns the block count.
function Ground.BuildAsync(): number
	local old = workspace:FindFirstChild("Landscape")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Landscape"
	folder.Parent = workspace
	Network.Get()
	local total = 0
	for ci = 0, NCHUNK - 1 do
		for cj = 0, NCHUNK - 1 do
			local chunk = Instance.new("Folder")
			chunk.Name = `Chunk_{ci}_{cj}`
			total += buildChunk(ci, cj, chunk)
			chunk.Parent = folder
			game:GetService("ServerStorage"):SetAttribute("GroundProgress", (ci * NCHUNK + cj + 1) / (NCHUNK * NCHUNK))
			task.wait()
		end
	end
	folder:SetAttribute("Blocks", total)
	require(script.Parent.Parent.Polish).FinishWorld() -- (v145) no flicker / light stacks
	return total
end

-- Rebuild one chunk (handy while tuning): chunk containing world (x, z).
function Ground.RebuildAt(x: number, z: number): number
	local folder = workspace:FindFirstChild("Landscape")
	assert(folder, "build the ground first")
	local ci, cj = (x // CELL - I0) // CHUNK, (z // CELL - I0) // CHUNK
	local name = `Chunk_{ci}_{cj}`
	local old = folder:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local chunk = Instance.new("Folder")
	chunk.Name = name
	local n = buildChunk(ci, cj, chunk)
	chunk.Parent = folder
	require(script.Parent.Parent.Polish).FinishWorld() -- (v145) no flicker / light stacks
	return n
end

-- v162: rebuild the chunks with these names ({ "3_4", ... }) and nothing else. Yields. Run
-- Polish.FinishWorld() after the last change.
function Ground.RebuildChunksAsync(names: { string }): number
	local folder = workspace:FindFirstChild("Landscape")
	assert(folder, "build the ground first")
	Network.Get()
	local total = 0
	for _, name in names do
		local ci, cj = string.match(name, "^(%d+)_(%d+)$")
		local fresh = Instance.new("Folder")
		fresh.Name = `Chunk_{name}`
		total += buildChunk(tonumber(ci) :: number, tonumber(cj) :: number, fresh)
		local old = folder:FindFirstChild(fresh.Name)
		if old then
			old:Destroy()
		end
		fresh.Parent = folder
		task.wait()
	end
	return total
end

-- v130: rebuild only the chunks whose blocks would come out different (after a WorldShape / road
-- change): every chunk is built off-screen and compared with the one in the place. Yields.
-- `area` = optional {MinX, MaxX, MinZ, MaxZ} to only look at chunks touching it. Returns the names.
local function signature(root: Instance): { number }
	local s = { 0, 0, 0, 0 }
	for _, p in root:GetDescendants() do
		if p:IsA("BasePart") then
			local pos, size, c = p.Position, p.Size, p.Color
			s[1] += 1
			s[2] += math.round(pos.X * 10) + math.round(pos.Y * 10) * 3 + math.round(pos.Z * 10) * 7
			s[3] += math.round(size.X * 10) * 5 + math.round(size.Y * 10) * 11 + math.round(size.Z * 10) * 13
			s[4] += math.round(c.R * 255) + math.round(c.G * 255) * 17 + math.round(c.B * 255) * 29
		end
	end
	return s
end

function Ground.RebuildChangedAsync(area: { number }?, dryRun: boolean?): { string }
	local folder = workspace:FindFirstChild("Landscape")
	assert(folder, "build the ground first")
	Network.Get()
	local changed = {}
	for ci = 0, NCHUNK - 1 do
		for cj = 0, NCHUNK - 1 do
			if area then
				local x0, z0 = (ci * CHUNK + I0) * CELL, (cj * CHUNK + I0) * CELL
				local x1, z1 = x0 + CHUNK * CELL, z0 + CHUNK * CELL
				if x1 < area[1] or x0 > area[2] or z1 < area[3] or z0 > area[4] then
					continue
				end
			end
			local name = `Chunk_{ci}_{cj}`
			local fresh = Instance.new("Folder")
			fresh.Name = name
			buildChunk(ci, cj, fresh)
			local old = folder:FindFirstChild(name)
			local a, b = signature(fresh), if old then signature(old) else { -1 }
			if a[1] ~= b[1] or a[2] ~= b[2] or a[3] ~= b[3] or a[4] ~= b[4] then
				table.insert(changed, `{name} ({b[1]} -> {a[1]})`)
				if dryRun then
					fresh:Destroy()
					task.wait()
					continue
				end
				if old then
					old:Destroy()
				end
				fresh.Parent = folder
			else
				fresh:Destroy()
			end
			task.wait()
		end
	end
	if #changed > 0 and not dryRun then
		require(script.Parent.Parent.Polish).FinishWorld() -- (v145) no flicker / light stacks
	end
	return changed
end

return Ground
