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

	local function put(name: string, x: number, z: number, h: number, r: number, reserve: boolean?)
		local cf = CFrame.new(x, h, z) * CFrame.Angles(0, math.rad(90 * rng:NextInteger(0, 3)), 0)
		if PropKit.Place("Fernwood", name, cf, folder, 0.93 + rng:NextNumber() * 0.07) then
			report.props += 1
		end
		spacing.Add(x, z, r)
		if reserve then
			Kit.Reserve(x, z, r)
		end
	end

	-- one pass over a jittered grid: `step` spacing, `chance(x, z, pd)` 0..1, `r` footprint
	local function pass(names: { string }, step: number, r: number, kinds, chance: (number, number, number) -> number, small: boolean?, reserve: boolean?)
		local row = 0
		for gx = minX, maxX, step do
			row += 1
			for gz = minZ, maxZ, step do
				local x = gx + rng:NextNumber(-step * 0.45, step * 0.45)
				local z = gz + rng:NextNumber(-step * 0.45, step * 0.45)
				report.tries += 1
				local c = WS.CellAt(x, z)
				if c.Biome == biome and kinds[c.Kind] then
					local pd = Network.PathDist(x, z)
					local clearance = if small then r * 0.5 + 3.4 else r + 4.5
					if pd > clearance and rng:NextNumber() < chance(x, z, pd) and not Network.OnBridge(x, z, r + 3) and not nearLandmark(x, z, 32 + r) and spacing.Free(x, z, r, small) and Kit.IsFree(x, z, if small then r * 0.5 else r) then
						local h = footprint(x, z, r * (if small then 0.5 else 0.8), biome, kinds)
						if h then
							put(names[rng:NextInteger(1, #names)], x, z, h, r, reserve)
						end
					end
				end
			end
			if row % 3 == 0 then
				task.wait()
			end
		end
	end

	-- hero: two giant trees in big flat clearings away from trails and landmarks
	local giants = 0
	for _ = 1, 4000 do
		if giants >= 2 then
			break
		end
		local a = rng:NextNumber(0, math.pi * 2)
		local rr = def.Radius * 0.9 * math.sqrt(rng:NextNumber())
		local x, z = def.Center.X + math.cos(a) * rr, def.Center.Y + math.sin(a) * rr
		if Network.PathDist(x, z) > 20 and not nearLandmark(x, z, 70) and spacing.Free(x, z, 60) and Kit.IsFree(x, z, 16) then
			local h = footprint(x, z, 14, biome, GROUND)
			if h then
				put("FW_GiantTree_Trunk", x, z, h, 13, true)
				for _, piece in { "FW_GiantTree_Crown", "FW_GiantTree_Crown1", "FW_GiantTree_Crown2", "FW_GiantTree_Crown3", "FW_GiantTree_Crown4", "FW_GiantTree_Vines" } do
					PropKit.Place("Fernwood", piece, CFrame.new(x, h, z), folder, 1)
					report.props += 1
				end
				giants += 1
			end
		end
	end
	report.giants = giants

	-- trees: groves (dense) and a few lone trees in the meadows
	pass({ "FW_Tree_A", "FW_Tree_B", "FW_Tree_Tall" }, 20, 4.8, GROUND, function(x, z)
		return if grove(x, z) then 0.7 else 0.05
	end, false, true)
	pass({ "FW_Tree_C" }, 34, 2.8, GROUND, function(x, z)
		return if grove(x, z) then 0.35 else 0.1
	end, false, true)
	pass({ "FW_TreeFern_A", "FW_TreeFern_B" }, 30, 2.4, OPEN, function(x, z)
		local c = WS.CellAt(x, z)
		return if c.Edge and c.Edge < 40 then 0.55 else 0.15 -- tree ferns like the water's edge
	end, false, true)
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

return Scatter
