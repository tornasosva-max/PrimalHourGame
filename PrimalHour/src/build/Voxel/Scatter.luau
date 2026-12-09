-- Scatter (edit time): dresses a biome of the blocky valley with its Blender prop kit.
--   Scatter.Fernwood(parent) -> report
-- Rules: a prop's whole footprint stands on one flat block height of plain ground; never on trails,
-- bridges, water, walls or pads; spaced from every other prop (small ground cover may tuck in under
-- a canopy) and from anything reserved earlier through Kit (collectibles, fishing spots, caves...).
-- Detail is densest along the trails and in the groves; meadows stay open.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WS = require(ReplicatedStorage.Shared.Modules.WorldShape)
local Biomes = require(ReplicatedStorage.Shared.Config.Biomes).List
local Landmarks = require(ReplicatedStorage.Shared.Config.Landmarks)
local VoxelKit = require(script.Parent.VoxelKit)
local PropKit = require(script.Parent.PropKit)
local Network = require(script.Parent.Network)
local Kit = require(script.Parent.Parent.Kit)

local RGB = VoxelKit.RGB

local Scatter = {}

-- local spacing grid for this scatter (16-stud buckets)
local function newSpacing()
	local grid = {}
	local S = 16
	local self = {}
	function self.Free(x: number, z: number, r: number, small: boolean?): boolean
		for gx = math.floor((x - r - 14) / S), math.floor((x + r + 14) / S) do
			for gz = math.floor((z - r - 14) / S), math.floor((z + r + 14) / S) do
				local list = grid[gx * 4096 + gz]
				if list then
					for _, p in list do
						local rr = if small then p[3] * 0.45 + r * 0.5 else p[3] + r
						local dx, dz = p[1] - x, p[2] - z
						if dx * dx + dz * dz < rr * rr then
							return false
						end
					end
				end
			end
		end
		return true
	end
	function self.Add(x: number, z: number, r: number)
		local k = math.floor(x / S) * 4096 + math.floor(z / S)
		grid[k] = grid[k] or {}
		table.insert(grid[k], { x, z, r })
	end
	return self
end

local RING = { { 0, 0 }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 0.7, 0.7 }, { -0.7, -0.7 }, { 0.7, -0.7 }, { -0.7, 0.7 } }

-- the block height under the whole footprint, or nil if it is not one flat patch of allowed ground
local function footprint(x: number, z: number, r: number, biome: string, kinds: { [string]: boolean }): number?
	local h
	for _, o in RING do
		local c = WS.CellAt(x + o[1] * r, z + o[2] * r)
		if c.Biome ~= biome or not kinds[c.Kind] or (h and c.H ~= h) then
			return nil
		end
		h = c.H
	end
	return h
end

local function nearLandmark(x: number, z: number, r: number): boolean
	for _, l in Landmarks do
		if (l.Pos - Vector2.new(x, z)).Magnitude < r then
			return true
		end
	end
	return false
end

-- is there a wall cell right next to (x, z)? (glow mushrooms gather at the foot of the cliffs)
local function wallFoot(x: number, z: number): boolean
	for _, o in { { 6, 0 }, { -6, 0 }, { 0, 6 }, { 0, -6 } } do
		if WS.CellAt(x + o[1], z + o[2]).Kind == "wall" then
			return true
		end
	end
	return false
end

-- v123: tree colour shifts, decided in big patches so a grove shares a hue and the next grove differs
-- (the vertex colours are multiplied by these)
local TINTS = {
	Color3.new(1, 1, 1),
	Color3.new(0.88, 1, 0.84), -- cooler, lusher
	Color3.new(1, 0.95, 0.76), -- sun-warmed
	Color3.new(0.84, 0.95, 1), -- blue-green
	Color3.new(1, 0.9, 0.86), -- a touch of autumn
}
local function groveTint(x: number, z: number, rng: Random): Color3
	local n = math.noise(x / 160, z / 160, 4.4) + 1
	local c = TINTS[math.floor(n * 2.5) % #TINTS + 1]
	local v = 0.92 + rng:NextNumber() * 0.08
	return Color3.new(c.R * v, c.G * v, c.B * v)
end

-- size roll: mostly a bit above the low end, now and then a big one
local function sizeIn(range: { number }?, rng: Random): number
	if not range then
		return 1
	end
	return range[1] + (range[2] - range[1]) * rng:NextNumber() ^ 1.4
end

function Scatter.Fernwood(parent: Instance): { [string]: any }
	local biome = "Fernwood"
	local def = Biomes[biome]
	local folder = Instance.new("Folder")
	folder.Name = "FernwoodProps"
	local rng = Random.new(4040)
	local spacing = newSpacing()
	local report = { props = 0, tries = 0, glowParts = 0 }
	local GROUND = { ground = true }
	local OPEN = { ground = true, bank = true }

	local minX, maxX = def.Center.X - def.Radius * 1.6, def.Center.X + def.Radius * 1.6
	local minZ, maxZ = def.Center.Y - def.Radius * 1.6, def.Center.Y + def.Radius * 1.6

	local function grove(x: number, z: number): boolean
		return math.noise(x / 110, z / 110, 3.3) + 0.4 * math.noise(x / 40, z / 40, 7.7) > -0.02
	end
	local function meadowFlowers(x: number, z: number): boolean
		return math.noise(x / 36, z / 36, 9.1) > 0.12
	end

	local function put(name: string, x: number, z: number, h: number, r: number, reserve: boolean?, scale: number?)
		local s = scale or 1
		local cf = CFrame.new(x, h, z) * CFrame.Angles(0, if s > 1 then rng:NextNumber(0, math.pi * 2) else math.rad(90 * rng:NextInteger(0, 3)), 0)
		local tint = if s > 1 then groveTint(x, z, rng) else 0.93 + rng:NextNumber() * 0.07
		if PropKit.Place("Fernwood", name, cf, folder, tint, s) then
			report.props += 1
		end
		spacing.Add(x, z, r)
		if reserve then
			Kit.Reserve(x, z, r)
		end
	end

	-- one pass over a jittered grid: `step` spacing, `chance(x, z, pd)` 0..1, `r` footprint
	local function pass(names: { string }, step: number, r0: number, kinds, chance: (number, number, number) -> number, small: boolean?, reserve: boolean?, scaleRange: { number }?)
		local row = 0
		for gx = minX, maxX, step do
			row += 1
			for gz = minZ, maxZ, step do
				local x = gx + rng:NextNumber(-step * 0.45, step * 0.45)
				local z = gz + rng:NextNumber(-step * 0.45, step * 0.45)
				report.tries += 1
				local s = sizeIn(scaleRange, rng)
				local r = r0 * s
				local c = WS.CellAt(x, z)
				if c.Biome == biome and kinds[c.Kind] then
					local pd = Network.PathDist(x, z)
					local clearance = if small then r * 0.5 + 3.4 else r + 4.5
					local roadGap = if small then Network.RoadHalf + 1 else Network.RoadHalf + 3 + r
					if pd > clearance and Network.RoadDist(x, z) > roadGap and rng:NextNumber() < chance(x, z, pd) and not Network.OnBridge(x, z, r + 3) and not nearLandmark(x, z, 32 + r) and spacing.Free(x, z, r, small) and Kit.IsFree(x, z, if small then r * 0.5 else r) then
						local h = footprint(x, z, r0 * (if small then 0.5 else 0.8), biome, kinds)
						if h then
							put(names[rng:NextInteger(1, #names)], x, z, h, r, reserve, s)
						end
					end
				end
			end
			if row % 3 == 0 then
				task.wait()
			end
		end
	end

	-- hero: four giant trees (in varied sizes) in big flat clearings away from roads, trails and landmarks
	local giants = 0
	for _ = 1, 4000 do
		if giants >= 4 then
			break
		end
		local a = rng:NextNumber(0, math.pi * 2)
		local rr = def.Radius * 0.9 * math.sqrt(rng:NextNumber())
		local x, z = def.Center.X + math.cos(a) * rr, def.Center.Y + math.sin(a) * rr
		local gs = 0.95 + rng:NextNumber() * 0.4
		if Network.PathDist(x, z) > 20 and Network.RoadDist(x, z) > 30 * gs and not nearLandmark(x, z, 70) and spacing.Free(x, z, 60) and Kit.IsFree(x, z, 16 * gs) then
			local h = footprint(x, z, 14, biome, GROUND)
			if h then
				local yaw = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
				PropKit.Place("Fernwood", "FW_GiantTree_Trunk", CFrame.new(x, h, z) * yaw, folder, 1, gs)
				spacing.Add(x, z, 13 * gs)
				Kit.Reserve(x, z, 13 * gs)
				report.props += 1
				local tint = groveTint(x, z, rng)
				for _, piece in { "FW_GiantTree_Crown", "FW_GiantTree_Crown1", "FW_GiantTree_Crown2", "FW_GiantTree_Crown3", "FW_GiantTree_Crown4", "FW_GiantTree_Vines" } do
					PropKit.Place("Fernwood", piece, CFrame.new(x, h, z) * yaw, folder, tint, gs)
					report.props += 1
				end
				giants += 1
			end
		end
	end
	report.giants = giants

	-- trees: groves (dense) and a few lone trees in the meadows
	-- (v123: fewer, bigger, in varied sizes - the block trees from Build.Voxel.BlockTrees stand among them)
	pass({ "FW_Tree_A", "FW_Tree_B", "FW_Tree_Tall" }, 30, 4.8, GROUND, function(x, z)
		return if grove(x, z) then 0.32 else 0.02
	end, false, true, { 1.3, 2.4 })
	pass({ "FW_Tree_C" }, 36, 2.8, GROUND, function(x, z)
		return if grove(x, z) then 0.22 else 0.06
	end, false, true, { 1.1, 1.7 })
	pass({ "FW_TreeFern_A", "FW_TreeFern_B" }, 30, 2.4, OPEN, function(x, z)
		local c = WS.CellAt(x, z)
		return if c.Edge and c.Edge < 40 then 0.4 else 0.08 -- tree ferns like the water's edge
	end, false, true, { 1.1, 1.7 })
	pass({ "FW_Cycad" }, 30, 2.2, GROUND, function(_, _, pd)
		return if pd < 14 then 0.45 else 0.2
	end, false, true)
	pass({ "FW_Log" }, 64, 5.6, GROUND, function(x, z)
		return if grove(x, z) then 0.35 else 0.1
	end, false, true)
	pass({ "FW_Stump" }, 50, 2.4, GROUND, function(_, _, pd)
		return if pd < 16 then 0.45 else 0.15
	end, false, true)
	-- rocks: boulders by the cliffs and banks, pebbles everywhere
	pass({ "FW_Rock_A" }, 40, 3.6, OPEN, function(x, z)
		local c = WS.CellAt(x, z)
		return if wallFoot(x, z) or (c.Edge and c.Edge < 30) then 0.55 else 0.12
	end, false, true)
	pass({ "FW_Rock_Flat" }, 80, 4.6, GROUND, function()
		return 0.25
	end, false, true)
	pass({ "FW_Rock_B" }, 24, 1.8, OPEN, function(_, _, pd)
		return if pd < 12 then 0.4 else 0.18
	end, false, false)
	pass({ "FW_Bush_A", "FW_Bush_B" }, 16, 2.7, GROUND, function(x, z, pd)
		if pd < 11 then
			return 0.5
		end
		return if grove(x, z) then 0.35 else 0.06
	end, false, false)
	-- ground cover (may tuck in under canopies)
	pass({ "FW_Fern_A", "FW_Fern_B" }, 10, 1.4, OPEN, function(x, z, pd)
		if pd < 10 then
			return 0.55
		end
		return if grove(x, z) then 0.4 else 0.12
	end, true)
	pass({ "FW_Grass" }, 11, 1.7, OPEN, function(_, _, pd)
		return if pd < 10 then 0.45 else 0.2
	end, true)
	pass({ "FW_Flowers_A", "FW_Flowers_B" }, 13, 1.7, GROUND, function(x, z, pd)
		if not meadowFlowers(x, z) then
			return if pd < 8 then 0.15 else 0
		end
		return 0.6
	end, true)
	pass({ "FW_Mushrooms" }, 22, 1.3, GROUND, function(x, z)
		return if grove(x, z) then 0.3 else 0.03
	end, true)

	-- glowing mushroom clusters at the foot of the valley walls (night accents)
	local glow = VoxelKit.new(folder, 5)
	local GLOW = RGB(120, 232, 214)
	local STEM = RGB(220, 230, 222)
	for gx = minX, maxX, 18 do
		for gz = minZ, maxZ, 18 do
			local x, z = gx + rng:NextNumber(-6, 6), gz + rng:NextNumber(-6, 6)
			local c = WS.CellAt(x, z)
			if c.Biome == biome and c.Kind == "ground" and wallFoot(x, z) and rng:NextNumber() < 0.35 and spacing.Free(x, z, 1.5, true) and Network.PathDist(x, z) > 4 then
				for k = 1, 3 do
					local ox, oz = x + (k - 2) * 0.9, z + (k % 2) * 0.7
					local hgt = 0.6 + k * 0.25
					glow:Block(Vector3.new(0.4, hgt, 0.4), CFrame.new(ox, c.H + hgt / 2, oz), STEM, { deco = true, studs = false })
					glow:Block(Vector3.new(1, 0.4, 1), CFrame.new(ox, c.H + hgt + 0.2, oz), GLOW, { deco = true, studs = false, mat = Enum.Material.Neon })
				end
				spacing.Add(x, z, 1.5)
			end
		end
		task.wait()
	end
	report.glowParts = glow.Count

	folder.Parent = parent
	return report
end

-- ------------------------------------------------------------------------------------------------
-- v122: the fantasy biomes (Candy Land = TarPits, Toy Box = Redstone, Ice Age = Mirelight) share one
-- data-driven scatter. A spec lists heroes (big set pieces, placed first in large clearings) and
-- passes (like Scatter.Fernwood's). Footprints come from the kit manifest when a pass gives none.

local function nearKind(x: number, z: number, kind: string, d: number): boolean
	for _, o in { { d, 0 }, { -d, 0 }, { 0, d }, { 0, -d }, { d * 0.7, d * 0.7 }, { -d * 0.7, -d * 0.7 }, { d * 0.7, -d * 0.7 }, { -d * 0.7, d * 0.7 } } do
		if WS.CellAt(x + o[1], z + o[2]).Kind == kind then
			return true
		end
	end
	return false
end

local function runSpec(parent: Instance, biome: string, kitName: string, spec): { [string]: any }
	local def = Biomes[biome]
	local manifest = require(script.Parent.Kits:FindFirstChild(kitName))
	local folder = Instance.new("Folder")
	folder.Name = kitName .. "Props"
	local rng = Random.new(spec.Seed)
	local spacing = newSpacing()
	local report = { props = 0, tries = 0, heroes = 0 }
	local R = def.Radius * 1.6
	local minX, maxX = def.Center.X - R, def.Center.X + R
	local minZ, maxZ = def.Center.Y - R, def.Center.Y + R

	local function radiusOf(names: { string }): number
		local r = 1
		for _, n in names do
			local info = manifest.Props[n]
			if info then
				r = math.max(r, math.max(info.Size.X, info.Size.Z) * 0.5)
			end
		end
		return r
	end

	local function put(name: string, x: number, z: number, h: number, r: number, reserve: boolean?, cf: CFrame?, scale: number?)
		local s = scale or 1
		cf = cf or CFrame.new(x, h, z) * CFrame.Angles(0, if s > 1 then rng:NextNumber(0, math.pi * 2) else math.rad(90 * rng:NextInteger(0, 3)), 0)
		local tint = if s > 1 then groveTint(x, z, rng) else 0.94 + rng:NextNumber() * 0.06
		if PropKit.Place(kitName, name, cf :: CFrame, folder, tint, s) then
			report.props += 1
		end
		spacing.Add(x, z, r)
		if reserve then
			Kit.Reserve(x, z, r)
		end
	end

	local ctx = {
		Biome = biome,
		Grove = function(x: number, z: number): boolean
			return math.noise(x / 110, z / 110, spec.Seed % 97 + 0.3) + 0.4 * math.noise(x / 40, z / 40, 7.7) > (spec.GroveCut or -0.02)
		end,
		Meadow = function(x: number, z: number): boolean
			return math.noise(x / 36, z / 36, 9.1) > 0.12
		end,
		WallFoot = wallFoot,
		Near = nearKind,
		Cell = WS.CellAt,
	}

	-- heroes: big clearings away from the trails and landmarks
	for _, hero in spec.Heroes or {} do
		local placed = 0
		local r0 = hero.R or radiusOf(hero.Pieces)
		for _ = 1, 3000 do
			if placed >= hero.Count then
				break
			end
			local hs = sizeIn(hero.Scale, rng)
			local r = r0 * hs
			local a = rng:NextNumber(0, math.pi * 2)
			local rr = def.Radius * 0.95 * math.sqrt(rng:NextNumber())
			local x, z = def.Center.X + math.cos(a) * rr, def.Center.Y + math.sin(a) * rr
			local pd = Network.PathDist(x, z)
			if pd > r + (hero.PathGap or 8) and pd < r + (hero.PathMax or 999) and not Network.OnBridge(x, z, r + 6) and not nearLandmark(x, z, 60 + r) and spacing.Free(x, z, r + (hero.Gap or 20)) and Kit.IsFree(x, z, r) then
				local h = footprint(x, z, r * 0.85, biome, { ground = true })
				local c = WS.CellAt(x, z)
				if h and not c.Tier then
					-- face the nearest trail (so doors / faces look at the path)
					local gx = Network.PathDist(x + 3, z) - Network.PathDist(x - 3, z)
					local gz = Network.PathDist(x, z + 3) - Network.PathDist(x, z - 3)
					local yaw = math.atan2(gx, gz) -- the -Z face points down the gradient, toward the trail
					local cf = CFrame.new(x, h, z) * CFrame.Angles(0, math.round(yaw / (math.pi / 2)) * math.pi / 2, 0)
					if hero.Scale then
						cf *= CFrame.Angles(0, rng:NextNumber(-0.4, 0.4), 0)
					end
					local tint = if hero.Scale then groveTint(x, z, rng) else 1
					for _, piece in hero.Pieces do
						if PropKit.Place(kitName, piece, cf, folder, tint, hs) then
							report.props += 1
						end
					end
					spacing.Add(x, z, r)
					Kit.Reserve(x, z, r)
					placed += 1
					report.heroes += 1
					if hero.After then
						hero.After(folder, cf, rng)
					end
				end
			end
		end
	end

	-- passes
	for pi, p in spec.Passes do
		local names, step = p[1], p[2]
		local r0 = p.R or radiusOf(names)
		local kinds = p.Kinds or { ground = true }
		local small = p.Small
		local row = 0
		for gx = minX, maxX, step do
			row += 1
			for gz = minZ, maxZ, step do
				local x = gx + rng:NextNumber(-step * 0.45, step * 0.45)
				local z = gz + rng:NextNumber(-step * 0.45, step * 0.45)
				report.tries += 1
				local s = sizeIn(p.Scale, rng)
				local r = r0 * s
				local c = WS.CellAt(x, z)
				if c.Biome == biome and kinds[c.Kind] and (small or p.OnTowers or not c.Tier) then
					local pd = Network.PathDist(x, z)
					local clearance = if small then r * 0.5 + 3.4 else r + 4.5
					local roadGap = if small then Network.RoadHalf + 1 else Network.RoadHalf + 3 + r
					if pd > clearance and Network.RoadDist(x, z) > roadGap and rng:NextNumber() < p.Chance(ctx, x, z, pd) and not Network.OnBridge(x, z, r + 3) and not nearLandmark(x, z, 32 + r) and spacing.Free(x, z, r, small) and Kit.IsFree(x, z, if small then r * 0.5 else r) then
						local h = footprint(x, z, r0 * (if small then 0.5 else 0.8), biome, kinds)
						if h then
							put(names[rng:NextInteger(1, #names)], x, z, h, r, not small, nil, s)
						end
					end
				end
			end
			if row % 3 == 0 then
				task.wait()
			end
		end
		report[`pass{pi}`] = report.props
	end

	if spec.Extra then
		spec.Extra(folder, rng, ctx, spacing, report, { MinX = minX, MaxX = maxX, MinZ = minZ, MaxZ = maxZ })
	end
	folder.Parent = parent
	return report
end

local function grovePick(inGrove: number, outside: number)
	return function(ctx, x, z)
		return if ctx.Grove(x, z) then inGrove else outside
	end
end
local function nearPath(near: number, far: number, d: number?)
	return function(_, _, _, pd)
		return if pd < (d or 14) then near else far
	end
end
local function flat(v: number)
	return function()
		return v
	end
end

-- glowing crystal / candy accents built from plain blocks (Neon tops) for the night
local function glowAccents(folder: Instance, rng: Random, ctx, spacing, report, box, col: Color3, stem: Color3, every: number, chance: number, wallOnly: boolean)
	local glow = VoxelKit.new(folder, 7)
	for gx = box.MinX, box.MaxX, every do
		for gz = box.MinZ, box.MaxZ, every do
			local x, z = gx + rng:NextNumber(-6, 6), gz + rng:NextNumber(-6, 6)
			local c = WS.CellAt(x, z)
			if c.Biome == ctx.Biome and c.Kind == "ground" and not c.Tier and (not wallOnly or wallFoot(x, z)) and rng:NextNumber() < chance and spacing.Free(x, z, 1.5, true) and Network.PathDist(x, z) > 4 and Kit.IsFree(x, z, 1) then
				for k = 1, 3 do
					local ox, oz = x + (k - 2) * 0.9, z + (k % 2) * 0.7
					local hgt = 0.8 + k * 0.5
					glow:Block(Vector3.new(0.5, hgt, 0.5), CFrame.new(ox, c.H + hgt / 2, oz), stem, { deco = true, studs = false })
					glow:Block(Vector3.new(0.6, 0.6, 0.6), CFrame.new(ox, c.H + hgt + 0.3, oz), col, { deco = true, studs = false, mat = Enum.Material.Neon })
				end
				spacing.Add(x, z, 1.5)
			end
		end
		task.wait()
	end
	report.glowParts = glow.Count
end

local GROUND = { ground = true }

function Scatter.Candy(parent: Instance)
	return runSpec(parent, "TarPits", "Candy", {
		Seed = 5151,
		Heroes = {
			{ Pieces = { "CD_GingerHouse" }, Count = 3, PathGap = 6, PathMax = 40 },
			{ Pieces = { "CD_Cake_Base", "CD_Cake_Top" }, Count = 1, PathGap = 10 },
		},
		Passes = {
			-- (v123: fewer, bigger, varied sizes; the block trees stand among them)
			{ { "CD_Cotton_A", "CD_Cotton_B", "CD_Lollipop_A" }, 28, Chance = grovePick(0.32, 0.03), Scale = { 1.3, 2.3 } },
			{ { "CD_Cotton_C", "CD_Lollipop_B", "CD_Lollipop_C" }, 32, Chance = grovePick(0.24, 0.06), Scale = { 1.2, 1.8 } },
			{ { "CD_Cane_A", "CD_Cane_B" }, 34, Chance = nearPath(0.35, 0.08), Scale = { 1.2, 1.9 } },
			{ { "CD_IceCream_A", "CD_IceCream_B" }, 46, Chance = flat(0.25) },
			{ { "CD_Cupcake_A", "CD_Cupcake_B" }, 44, Chance = flat(0.25) },
			{ { "CD_Donut_A", "CD_Donut_B" }, 54, Chance = flat(0.22) },
			{ { "CD_ChocoBar", "CD_ChocoRock" }, 30, Chance = function(ctx, x, z)
				return if ctx.Near(x, z, "tar", 10) then 0.5 elseif ctx.WallFoot(x, z) then 0.35 else 0.05
			end },
			{ { "CD_Cookie_A", "CD_Cookie_B" }, 36, Chance = flat(0.22) },
			{ { "CD_CookieStand" }, 80, Chance = flat(0.2) },
			{ { "CD_Gumdrop_A", "CD_Gumdrop_B", "CD_Gumdrop_C" }, 22, Chance = nearPath(0.4, 0.14) },
			{ { "CD_Fence" }, 44, Chance = nearPath(0.3, 0, 10) },
			{ { "CD_Marshmallows", "CD_Peppermints", "CD_Wrapped" }, 13, Small = true, Chance = nearPath(0.45, 0.16, 10) },
			{ { "CD_Sprinkles" }, 12, Small = true, Chance = flat(0.2) },
			{ { "CD_Flowers_A", "CD_Flowers_B" }, 13, Small = true, Chance = function(ctx, x, z, pd)
				if not ctx.Meadow(x, z) then
					return if pd < 8 then 0.15 else 0
				end
				return 0.6
			end },
		},
		Extra = function(folder, rng, ctx, spacing, report, box)
			-- little glowing rock-candy crystals (pink / mint) by the cliffs for the night
			glowAccents(folder, rng, ctx, spacing, report, box, Color3.fromRGB(255, 170, 210), Color3.fromRGB(250, 236, 242), 20, 0.3, true)
		end,
	})
end

function Scatter.Toy(parent: Instance)
	return runSpec(parent, "Redstone", "Toy", {
		Seed = 6262,
		GroveCut = 0.05,
		Heroes = {
			{ Pieces = { "TY_GiantBlocks" }, Count = 3, PathGap = 6 },
			{ Pieces = { "TY_JackBox" }, Count = 2, PathGap = 6, PathMax = 40 },
		},
		Passes = {
			{ { "TY_Tree_Ball", "TY_Tree_Cone", "TY_Tree_Topiary" }, 26, Chance = grovePick(0.32, 0.03), Scale = { 1.5, 2.6 } },
			{ { "TY_Tree_BallS", "TY_Tree_ConeS" }, 30, Chance = grovePick(0.24, 0.06), Scale = { 1.4, 2 } },
			{ { "TY_Blocks_A", "TY_Blocks_B", "TY_Blocks_C" }, 30, Chance = flat(0.3) },
			{ { "TY_Bricks_A", "TY_Bricks_B" }, 28, Chance = flat(0.25) },
			{ { "TY_Car_A", "TY_Car_B", "TY_Horse", "TY_Teddy", "TY_Robot" }, 30, Chance = nearPath(0.4, 0.12) },
			{ { "TY_Top", "TY_Duck", "TY_Rings", "TY_Ball", "TY_Dice" }, 24, Chance = nearPath(0.35, 0.14) },
			{ { "TY_Soldier_A", "TY_Soldier_B" }, 34, Chance = nearPath(0.4, 0.06, 10) },
			{ { "TY_Crayon_A", "TY_Crayon_B", "TY_Crayon_C" }, 36, Chance = flat(0.22) },
			{ { "TY_Fence" }, 44, Chance = nearPath(0.3, 0, 10) },
			{ { "TY_Puzzle_A", "TY_Puzzle_B" }, 30, Small = true, Chance = flat(0.22) },
			{ { "TY_Bits" }, 12, Small = true, Chance = nearPath(0.4, 0.15, 10), OnTowers = true },
			{ { "TY_Flowers_A", "TY_Flowers_B" }, 13, Small = true, Chance = function(ctx, x, z, pd)
				if not ctx.Meadow(x, z) then
					return if pd < 8 then 0.15 else 0
				end
				return 0.55
			end },
		},
		Extra = function(folder, rng, ctx, spacing, report)
			-- domino runs beside the trails: 7-10 dominoes standing in a line along the path
			local lines = 0
			local def = Biomes.Redstone
			for _ = 1, 1200 do
				if lines >= 16 then
					break
				end
				local a = rng:NextNumber(0, math.pi * 2)
				local rr = def.Radius * 1.2 * math.sqrt(rng:NextNumber())
				local x, z = def.Center.X + math.cos(a) * rr, def.Center.Y + math.sin(a) * rr
				local pd = Network.PathDist(x, z)
				if pd > 6 and pd < 11 then
					local gx = Network.PathDist(x + 2, z) - Network.PathDist(x - 2, z)
					local gz = Network.PathDist(x, z + 2) - Network.PathDist(x, z - 2)
					local t = Vector3.new(-gz, 0, gx)
					if t.Magnitude > 0.01 then
						t = t.Unit
						local n = rng:NextInteger(7, 10)
						local ok = true
						local pts = {}
						for k = 0, n - 1 do
							local p = Vector3.new(x, 0, z) + t * (k * 3.2)
							local c = WS.CellAt(p.X, p.Z)
							local h = footprint(p.X, p.Z, 1.4, "Redstone", GROUND)
							if not h or c.Tier or Network.PathDist(p.X, p.Z) < 4.5 or not spacing.Free(p.X, p.Z, 1.4) or not Kit.IsFree(p.X, p.Z, 1.4) or nearLandmark(p.X, p.Z, 34) then
								ok = false
								break
							end
							table.insert(pts, Vector3.new(p.X, h, p.Z))
						end
						if ok then
							for k, p in pts do
								-- the last few have already started to topple
								local tip = if k > #pts - 2 then math.rad(-22 * (k - (#pts - 2))) else 0
								local cf = CFrame.lookAt(p, p + t) * CFrame.Angles(tip, 0, 0)
								if PropKit.Place("Toy", "TY_Domino", cf, folder, 1) then
									report.props += 1
								end
								spacing.Add(p.X, p.Z, 1.4)
								Kit.Reserve(p.X, p.Z, 1.4)
							end
							lines += 1
						end
					end
				end
			end
			report.dominoLines = lines
		end,
	})
end

function Scatter.Ice(parent: Instance)
	local OPEN_ICE = { ground = true, ice = true }
	return runSpec(parent, "Mirelight", "Ice", {
		Seed = 7373,
		Heroes = {
			{ Pieces = { "IC_GiantPine" }, Count = 5, PathGap = 10, Scale = { 0.95, 1.35 } },
			{ Pieces = { "IC_Igloo" }, Count = 4, PathGap = 6, PathMax = 30, Gap = 30 },
			{ Pieces = { "IC_Tusks" }, Count = 2, PathGap = 4, PathMax = 24 },
		},
		Passes = {
			{ { "IC_Pine_A", "IC_Pine_B" }, 26, Chance = grovePick(0.34, 0.03), Scale = { 1.3, 2.3 } },
			{ { "IC_Pine_C" }, 30, Chance = grovePick(0.26, 0.08), Scale = { 1.2, 1.8 } },
			{ { "IC_Birch_A", "IC_Birch_B" }, 44, Chance = function(ctx, x, z)
				return if ctx.Grove(x, z) then 0.06 else 0.16
			end, Scale = { 1.3, 2 } },
			{ { "IC_DeadTree" }, 54, Chance = flat(0.18), Scale = { 1.2, 1.7 } },
			{ { "IC_Rock_A", "IC_Rock_B" }, 38, Chance = function(ctx, x, z)
				return if ctx.WallFoot(x, z) then 0.55 else 0.12
			end },
			{ { "IC_IceRock" }, 30, Kinds = OPEN_ICE, Chance = function(ctx, x, z)
				return if ctx.Near(x, z, "ice", 8) then 0.45 else 0.04
			end },
			{ { "IC_Spikes_A", "IC_Spikes_B" }, 32, Chance = function(ctx, x, z)
				return if ctx.Near(x, z, "ice", 10) or ctx.WallFoot(x, z) then 0.45 else 0.12
			end },
			{ { "IC_Drift_A", "IC_Drift_B" }, 36, Chance = flat(0.3) },
			{ { "IC_Log" }, 60, Chance = grovePick(0.35, 0.12) },
			{ { "IC_Snowman" }, 110, Chance = nearPath(0.55, 0.05) },
			{ { "IC_Sled" }, 120, Chance = nearPath(0.4, 0) },
			{ { "IC_Fence" }, 46, Chance = nearPath(0.3, 0, 10) },
			{ { "IC_Bones" }, 70, Chance = flat(0.22) },
			{ { "IC_Bush_A", "IC_Bush_B" }, 16, Chance = function(ctx, x, z, pd)
				if pd < 11 then
					return 0.45
				end
				return if ctx.Grove(x, z) then 0.3 else 0.06
			end },
			{ { "IC_Rock_C" }, 24, Chance = nearPath(0.35, 0.15, 12) },
			{ { "IC_Grass" }, 12, Small = true, Chance = nearPath(0.4, 0.18, 10) },
			{ { "IC_Lumps" }, 15, Small = true, Chance = flat(0.25) },
			{ { "IC_Flowers_A", "IC_Flowers_B" }, 14, Small = true, Chance = function(ctx, x, z, pd)
				if not ctx.Meadow(x, z) then
					return if pd < 8 then 0.12 else 0
				end
				return 0.45
			end },
		},
		Extra = function(folder, rng, ctx, spacing, report, box)
			-- glowing ice crystals: by the cliffs and out on the snowfields
			glowAccents(folder, rng, ctx, spacing, report, box, Color3.fromRGB(150, 228, 255), Color3.fromRGB(196, 226, 244), 18, 0.32, true)
			glowAccents(folder, rng, ctx, spacing, report, box, Color3.fromRGB(150, 228, 255), Color3.fromRGB(196, 226, 244), 60, 0.3, false)
		end,
	})
end

-- v124: Shipwreck Bay (key Riverbend): palm beaches, pirate cargo, treasure, wrecks and beach shacks
function Scatter.Pirate(parent: Instance)
	local BEACH = { ground = true, bank = true }
	local FLAME = Color3.fromRGB(255, 150, 50)
	return runSpec(parent, "Riverbend", "Pirate", {
		Seed = 8484,
		Heroes = {
			{ Pieces = { "PK_Hut" }, Count = 3, PathGap = 8, PathMax = 36, Gap = 34 },
			{ Pieces = { "PK_Sloop" }, Count = 2, PathGap = 10, Gap = 40 },
			{ Pieces = { "PK_Wreck" }, Count = 3, PathGap = 8, Gap = 24 },
		},
		Passes = {
			{ { "PK_Palm_A", "PK_Palm_B" }, 24, Chance = grovePick(0.34, 0.07), Scale = { 1.1, 1.8 } },
			{ { "PK_Palm_S" }, 22, Chance = grovePick(0.26, 0.08), Scale = { 1, 1.5 } },
			{ { "PK_Bush_A", "PK_Bush_B" }, 20, Chance = grovePick(0.3, 0.1), Scale = { 1, 1.4 } },
			{ { "PK_Agave" }, 26, Chance = flat(0.18) },
			{ { "PK_Rock_A", "PK_Rock_B" }, 34, Kinds = BEACH, Chance = function(ctx, x, z)
				return if ctx.WallFoot(x, z) then 0.5 elseif ctx.Near(x, z, "water", 10) then 0.3 else 0.06
			end },
			{ { "PK_Barrels", "PK_Crates" }, 30, Chance = nearPath(0.35, 0.06) },
			{ { "PK_Cannon", "PK_Balls" }, 46, Chance = nearPath(0.3, 0.05) },
			{ { "PK_Chest_A", "PK_Chest_B", "PK_Gold" }, 56, Chance = flat(0.16) },
			{ { "PK_Anchor" }, 70, Chance = flat(0.22) },
			{ { "PK_Rowboat" }, 30, Kinds = BEACH, Chance = function(ctx, x, z)
				return if ctx.Near(x, z, "water", 8) then 0.4 else 0
			end },
			{ { "PK_Mast", "PK_Log" }, 44, Chance = flat(0.2) },
			{ { "PK_Flag" }, 70, Chance = nearPath(0.35, 0.03) },
			{ { "PK_Fence" }, 44, Chance = nearPath(0.3, 0, 10) },
			{ { "PK_Skull", "PK_Bottle" }, 26, Small = true, Chance = flat(0.12) },
			{ { "PK_Shells" }, 12, Small = true, Kinds = BEACH, Chance = function(ctx, x, z)
				return if ctx.Near(x, z, "water", 10) then 0.45 else 0.08
			end },
		},
		Extra = function(folder, rng, ctx, spacing, report)
			-- tiki torches along the trails: a Neon flame and a small warm light for the night
			local def = Biomes.Riverbend
			local torches = 0
			for _ = 1, 1500 do
				if torches >= 26 then
					break
				end
				local a = rng:NextNumber(0, math.pi * 2)
				local rr = def.Radius * 1.2 * math.sqrt(rng:NextNumber())
				local x, z = def.Center.X + math.cos(a) * rr, def.Center.Y + math.sin(a) * rr
				local pd = Network.PathDist(x, z)
				if pd > 5 and pd < 8 and spacing.Free(x, z, 9) and Kit.IsFree(x, z, 1.5) and not nearLandmark(x, z, 34) then
					local h = footprint(x, z, 1, "Riverbend", GROUND)
					if h then
						local p = PropKit.Place("Pirate", "PK_Torch", CFrame.new(x, h, z), folder, 1)
						if p then
							local fl = Instance.new("Part")
							fl.Name = "TorchFlame"
							fl.Anchored = true
							fl.CanCollide = false
							fl.CanQuery = false
							fl.CanTouch = false
							fl.CastShadow = false
							fl.Material = Enum.Material.Neon
							fl.Color = FLAME
							fl.Size = Vector3.new(0.7, 1, 0.7)
							fl.CFrame = CFrame.new(x, h + 6.6, z) * CFrame.Angles(0, math.rad(45), 0)
							fl.Parent = p
							local l = Instance.new("PointLight")
							l.Color = FLAME
							l.Range = 16
							l.Brightness = 1.1
							l.Shadows = false
							l.Parent = fl
							spacing.Add(x, z, 2)
							Kit.Reserve(x, z, 1.5)
							torches += 1
							report.props += 1
						end
					end
				end
			end
			report.torches = torches
		end,
	})
end

return Scatter
