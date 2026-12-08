-- TerrainBuilder (edit-time tool, lives in ServerStorage.Build).
-- v121 blocky valley: the ground is made of blocks (Build.Voxel.Ground -> workspace.Landscape).
-- Terrain only keeps what blocks can't do:
--   * INVISIBLE water under every water cell (border channels, river, ponds), so swimming, fishing
--     and the airboat keep working; the visible water is the block slabs on top.
--   * the cave mazes (CaveBuilder.Carve), until the caves get their blocky pass.
-- Usage from the command bar / MCP:
--   require(game.ServerStorage.Build.TerrainBuilder).BuildAsync()
-- Progress is reported in ServerStorage attribute "TerrainProgress" (0..1).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local WorldShape = require(ReplicatedStorage.Shared.Modules.WorldShape)
local VoxelKit = require(script.Parent.Voxel.VoxelKit)

local TerrainBuilder = {}

local CELL = WorldShape.Cell
local CHUNK = 64
local LIMIT = 1264

function TerrainBuilder.ApplyColors()
	local terrain = workspace.Terrain
	for material, color in WorldShape.MaterialColors do
		terrain:SetMaterialColor(material, color)
	end
	terrain.WaterColor = Color3.fromRGB(52, 126, 184) -- tints the view when your head is under water
	terrain.WaterTransparency = 1 -- the block slabs are the visible water
	terrain.WaterReflectance = 0
	terrain.WaterWaveSize = 0
	terrain.WaterWaveSpeed = 0
	terrain.Decoration = false
end

-- Fills invisible water over the water cells of one chunk (greedy-merged by bed height).
function TerrainBuilder.WaterChunk(i0: number, j0: number): number
	local terrain = workspace.Terrain
	local SEA = WorldShape.SeaLevel
	local n = 0
	for _, r in VoxelKit.Greedy(CHUNK, CHUNK, function(a, b)
		local c = WorldShape.CellAt((i0 + a - 1 + 0.5) * CELL, (j0 + b - 1 + 0.5) * CELL)
		return if c.Kind == "water" then c.H else nil
	end) do
		local x0, z0 = (i0 + r[1] - 1) * CELL, (j0 + r[2] - 1) * CELL
		local w, d, bed = r[3] * CELL, r[4] * CELL, r[5]
		terrain:FillBlock(CFrame.new(x0 + w / 2, (bed + SEA) / 2, z0 + d / 2), Vector3.new(w, SEA - bed, d), Enum.Material.Water)
		n += 1
	end
	return n
end

-- Builds everything, yielding between chunks. Returns when done.
function TerrainBuilder.BuildAsync()
	local terrain = workspace.Terrain
	terrain:Clear()
	TerrainBuilder.ApplyColors()
	local I0 = -LIMIT // CELL
	local count = math.ceil((2 * LIMIT / CELL) / CHUNK)
	local done, total = 0, count * count
	for a = 0, count - 1 do
		for b = 0, count - 1 do
			TerrainBuilder.WaterChunk(I0 + a * CHUNK, I0 + b * CHUNK)
			done += 1
			ServerStorage:SetAttribute("TerrainProgress", done / total * 0.5)
			task.wait()
		end
	end
	-- the caves are carved into their own solid shells (see CaveBuilder.Carve)
	require(script.Parent.CaveBuilder).Carve()
	ServerStorage:SetAttribute("TerrainProgress", 1)
end

return TerrainBuilder
