-- Ledges (edit time, v133): the valley walls were bare terraces. This dresses the terrace lips you see
-- from the valley with a light scatter of each biome's own block trees (and Magma's basalt), in clumps
-- with bare stretches between. Only the cheap styles (5-30 blocks each) and only up to the 13th
-- terrace: the skyline peaks above stay bare rock, so phones don't pay for what is only seen from afar.
--   Ledges.Build(parent) -> how many were placed   (run after the block forest; it reserves space)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WS = require(ReplicatedStorage.Shared.Modules.WorldShape)
local Mining = require(ReplicatedStorage.Shared.Config.Mining)
local Landmarks = require(ReplicatedStorage.Shared.Config.Landmarks)
local Kit = require(script.Parent.Parent.Kit)
local CaveBuilder = require(script.Parent.Parent.CaveBuilder)
local BlockTrees = require(script.Parent.BlockTrees)
local MagmaProps = require(script.Parent.MagmaProps)

local Ledges = {}

-- { style, weight } per biome; "*Basalt" is Magma's basalt cluster (Build.Voxel.MagmaProps)
local STYLES = {
	Fernwood = { { "Cypress", 4 }, { "Willow", 1 } },
	Outpost = { { "Cypress", 4 }, { "Willow", 1 } },
	Riverbend = { { "Cypress", 2 }, { "Palm", 2 } },
	TarPits = { { "Swirl", 3 }, { "Gumdrop", 1 } },
	Redstone = { { "BrickTree", 2 }, { "ToyBall", 2 } },
	Mirelight = { { "FrostPine", 4 }, { "CrystalTree", 1 } },
	Cinder = { { "Charred", 2 }, { "*Basalt", 2 } },
	Fracture = { { "CrystalTree", 3 }, { "Charred", 1 } },
}
local STEP = 18 -- one try per 18-stud tile
local MAX_TIER = 13 -- terraces up to 156 studs over the valley floor
local CHANCE = 0.55 -- inside a clump

local function pick(rng: Random, list: { any }): string
	local total = 0
	for _, s in list do
		total += s[2]
	end
	local roll = rng:NextNumber(0, total)
	for _, s in list do
		roll -= s[2]
		if roll <= 0 then
			return s[1]
		end
	end
	return list[1][1]
end

-- a flat terrace spot: the point and the 4 points `r` studs round it are the same low wall terrace
local function terrace(x: number, z: number, r: number): any
	local c = WS.CellAt(x, z)
	if c.Kind ~= "wall" or c.Volcano or not c.Tier or c.Tier < 1 or c.Tier > MAX_TIER then
		return nil
	end
	for _, o in { { r, 0 }, { -r, 0 }, { 0, r }, { 0, -r } } do
		local n = WS.CellAt(x + o[1], z + o[2])
		if n.Kind ~= "wall" or n.H ~= c.H then
			return nil
		end
	end
	return c
end

-- close to the terrace's lip (a lower cell within `d` studs), so it shows from below
local function nearLip(x: number, z: number, h: number, d: number): boolean
	for _, o in { { d, 0 }, { -d, 0 }, { 0, d }, { 0, -d } } do
		if WS.Height(x + o[1], z + o[2]) < h - 1 then
			return true
		end
	end
	return false
end

local function blocked(x: number, z: number): boolean
	for _, cave in Mining.Caves do
		if Vector2.new(x - cave.Entrance.X, z - cave.Entrance.Z).Magnitude < 80 then
			return true -- (keep the cliff over every mine mouth clear)
		end
	end
	for _, l in Landmarks do
		if (l.Pos - Vector2.new(x, z)).Magnitude < 40 then
			return true
		end
	end
	return CaveBuilder.SleeveAt(x, z) ~= nil
end

function Ledges.Build(parent: Instance): number
	local folder = Instance.new("Folder")
	folder.Name = "Ledges"
	local rng = Random.new(1330)
	local placed = 0
	local edge = WS.Half + 16
	local row = 0
	for gx = -edge, edge, STEP do
		row += 1
		for gz = -edge, edge, STEP do
			local x = gx + rng:NextNumber(-STEP * 0.35, STEP * 0.35)
			local z = gz + rng:NextNumber(-STEP * 0.35, STEP * 0.35)
			local roll, sizeRoll, seed = rng:NextNumber(), rng:NextNumber(), rng:NextInteger(1, 1000000)
			-- clumps with bare stretches between them
			local clump = math.noise(x / 110, z / 110, 13.3) + 0.35 * math.noise(x / 40, z / 40, 4.1)
			if roll < CHANCE and clump > -0.2 then
				local c = terrace(x, z, 5)
				local styles = c and STYLES[c.Biome]
				if styles and nearLip(x, z, c.H, 14) and not blocked(x, z) and Kit.IsFree(x, z, 6) then
					local srng = Random.new(seed)
					local style = pick(srng, styles)
					local base = Vector3.new(x, c.H, z)
					if style == "*Basalt" then
						MagmaProps.Basalt(folder, base, srng)
					else
						BlockTrees.Grow(folder, style, base, sizeRoll ^ 1.3 * 0.55, seed)
					end
					Kit.Reserve(x, z, 6)
					placed += 1
				end
			end
		end
		if row % 4 == 0 then
			task.wait()
		end
	end
	folder.Parent = parent
	return placed
end

return Ledges
