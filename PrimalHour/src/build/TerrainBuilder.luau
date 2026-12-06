-- TerrainBuilder (edit-time tool, lives in ServerStorage.Build).
-- Generates the whole valley's terrain from Shared.Modules.WorldShape with WriteVoxels.
-- Usage from the command bar / MCP:
--   require(game.ServerStorage.Build.TerrainBuilder).BuildAsync()
-- Progress is reported in ServerStorage attribute "TerrainProgress" (0..1).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local WorldShape = require(ReplicatedStorage.Shared.Modules.WorldShape)

local TerrainBuilder = {}

local RES = 4
local CHUNK = 32 -- columns per chunk side (128 studs)
local HALF = WorldShape.Half + 64 -- a little past the walls

local Air = Enum.Material.Air
local Water = Enum.Material.Water

function TerrainBuilder.BuildChunk(x0: number, z0: number)
	local terrain = workspace.Terrain

	-- Heights with a 1-column border for slope.
	local heights = table.create(CHUNK + 2)
	local hmin, hmax = math.huge, -math.huge
	for i = 0, CHUNK + 1 do
		local row = table.create(CHUNK + 2)
		heights[i] = row
		for k = 0, CHUNK + 1 do
			local x = x0 + (i - 1) * RES + RES / 2
			local z = z0 + (k - 1) * RES + RES / 2
			local h = WorldShape.Height(x, z)
			row[k] = h
			if i >= 1 and i <= CHUNK and k >= 1 and k <= CHUNK then
				hmin = math.min(hmin, h)
				hmax = math.max(hmax, h)
			end
		end
	end

	local yMin = math.floor((math.min(hmin, WorldShape.RiverWater) - 12) / RES) * RES
	local yMax = math.ceil((math.max(hmax, WorldShape.SwampWater) + RES) / RES) * RES
	local sizeY = (yMax - yMin) / RES

	local materials = table.create(CHUNK)
	local occupancy = table.create(CHUNK)
	for i = 1, CHUNK do
		local mx, ox = table.create(sizeY), table.create(sizeY)
		for j = 1, sizeY do
			mx[j] = table.create(CHUNK, Air)
			ox[j] = table.create(CHUNK, 0)
		end
		materials[i], occupancy[i] = mx, ox

		for k = 1, CHUNK do
			local x = x0 + (i - 1) * RES + RES / 2
			local z = z0 + (k - 1) * RES + RES / 2
			local h = heights[i][k]
			local slope = math.max(
				math.abs(heights[i + 1][k] - heights[i - 1][k]),
				math.abs(heights[i][k + 1] - heights[i][k - 1])
			) / (2 * RES)
			local mat = WorldShape.Material(x, z, h, slope)
			local water = WorldShape.WaterLevel(x, z, h)
			for j = 1, sizeY do
				local bottom = yMin + (j - 1) * RES
				local top = bottom + RES
				if top <= h then
					mx[j][k] = mat
					ox[j][k] = 1
				elseif bottom < h then
					mx[j][k] = mat
					ox[j][k] = math.max((h - bottom) / RES, 0.05)
				elseif water and bottom < water then
					mx[j][k] = Water
					ox[j][k] = 1
				end
			end
		end
	end

	local region = Region3.new(Vector3.new(x0, yMin, z0), Vector3.new(x0 + CHUNK * RES, yMax, z0 + CHUNK * RES))
	terrain:WriteVoxels(region, RES, materials, occupancy)
end

function TerrainBuilder.ApplyColors()
	local terrain = workspace.Terrain
	for material, color in WorldShape.MaterialColors do
		terrain:SetMaterialColor(material, color)
	end
	terrain.WaterColor = Color3.fromRGB(40, 92, 88)
	terrain.WaterTransparency = 0.6
	terrain.WaterReflectance = 0.15
	terrain.WaterWaveSize = 0.12
	terrain.WaterWaveSpeed = 8
	terrain.Decoration = true -- animated grass
end

-- Builds everything, yielding between chunks. Returns when done.
function TerrainBuilder.BuildAsync()
	local terrain = workspace.Terrain
	terrain:Clear()
	TerrainBuilder.ApplyColors()
	local span = CHUNK * RES
	local start = -math.ceil(HALF / span) * span
	local count = math.ceil((2 * HALF) / span)
	local done, total = 0, count * count
	for a = 0, count - 1 do
		for b = 0, count - 1 do
			TerrainBuilder.BuildChunk(start + a * span, start + b * span)
			done += 1
			ServerStorage:SetAttribute("TerrainProgress", done / total)
			task.wait()
		end
	end
	-- v113: the Deep Mines are carved into the finished terrain
	require(script.Parent.CaveBuilder).Carve()
	ServerStorage:SetAttribute("TerrainProgress", 1)
end

return TerrainBuilder
