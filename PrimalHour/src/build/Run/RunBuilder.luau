-- RunBuilder (v171): builds the random land of a survival run when its server starts.
--   require(ServerStorage.Build.Run.RunBuilder).BuildAsync(seed)
-- The shape comes from Shared.Modules.RunShape (pure math from the seed); this turns it into studded blocks
-- (workspace.Landscape), trees and plants (workspace.World) and puts the camp and the landmarks on it
-- (Run/RunProps). Returns where everything is, for SurvivalService.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RunShape = require(ReplicatedStorage.Shared.Modules.RunShape)
local Voxel = script.Parent.Parent.Voxel
local VoxelKit = require(Voxel.VoxelKit)
local Palettes = require(Voxel.Palettes)
local PropKit = require(Voxel.PropKit)
local RunForts = require(script.Parent.RunForts)
local RunPlaces = require(script.Parent.RunPlaces)
local RunProps = require(script.Parent.RunProps)
local Config = require(ReplicatedStorage.Shared.Config.Survival)

local K = VoxelKit
local RunBuilder = {}

local CELL = RunShape.Cell
local LEVEL = RunShape.Level
local SEA = RunShape.Sea
local CHUNK = 31
local CAP = 2
local HALF_CELLS = math.ceil(RunShape.Limit / CELL)
local PLANK = { Color3.fromRGB(176, 124, 74), Color3.fromRGB(160, 110, 64) }

-- v178: real ground instead of studs: grass where it is green, earth and sand where it isn't
local function GROUND(col: Color3): any
	local h, s = col:ToHSV()
	local green = h > 0.17 and h < 0.45 and s > 0.2
	return { studs = false, mat = if green then Enum.Material.Grass elseif s < 0.18 then Enum.Material.Rock else Enum.Material.Ground }
end

local function macro(v: number, size: number): number
	return (math.floor(v / size) + 0.5) * size
end

local function inside(x: number, z: number): boolean
	return x * x + z * z < RunShape.Limit * RunShape.Limit
end

local function capColour(c, x: number, z: number): Color3
	local pal = Palettes.Biomes.Fernwood
	local mx, mz = macro(x, 16), macro(z, 16)
	if c.Kind == "water" then
		return pal.Bed[K.ClusterIndex(#pal.Bed, mx, mz, 40, 3)]
	elseif c.Kind == "wall" then
		return pal.WallTop[(c.Tier - 1) % #pal.WallTop + 1]
	elseif c.Kind == "bank" then
		return pal.Bank[K.ClusterIndex(#pal.Bank, macro(x, 8), macro(z, 8), 40, 6)]
	elseif c.Camp then
		-- the camp: a round green meadow (v175)
		local r = x * x + z * z
		if r < 38 * 38 then
			return pal.Top[1]
		end
	elseif c.Mark then
		-- trodden earth round every place, with a ragged edge
		local l = RunShape.Layout().Places[c.Mark]
		local edge = math.noise(x / 17, z / 17, 7.7) * 7
		if (Vector2.new(x, z) - l.Pos).Magnitude + edge < l.Pad - (if l.Kind == "Raid" then 5 else 7) then
			return pal.Path[K.ClusterIndex(#pal.Path, mx, mz, 40, 5)]
		end
	elseif c.Trail then
		return pal.Path[K.ClusterIndex(#pal.Path, mx, mz, 40, 5)]
	end
	return pal.Top[K.ClusterIndex(#pal.Top, mx, mz, 70, 11)]
end

local function rockColour(c, y: number): Color3
	local pal = Palettes.Biomes.Fernwood
	local band = math.floor((y - LEVEL) / 12)
	if c.Kind == "wall" then
		if band % 4 == 3 then
			return pal.Accent
		end
		return pal.Rock[(band * 3) % #pal.Rock + 1]
	end
	return if c.Rock then pal.Rock[1] else pal.Under
end

local function buildChunk(ci: number, cj: number, parent: Instance): number
	local kit = VoxelKit.new(parent, ci * 31 + cj)
	local i0, j0 = -HALF_CELLS + ci * CHUNK, -HALF_CELLS + cj * CHUNK
	local cells = {}
	local any = false
	for b = 0, CHUNK + 1 do
		cells[b] = {}
		for a = 0, CHUNK + 1 do
			local x, z = (i0 - 1 + a + 0.5) * CELL, (j0 - 1 + b + 0.5) * CELL
			local c = RunShape.CellAt(x, z)
			cells[b][a] = c
			any = any or inside(x, z)
		end
	end
	if not any then
		return 0
	end
	local function wx(a: number): number
		return (i0 + a - 1) * CELL
	end
	local function wz(b: number): number
		return (j0 + b - 1) * CELL
	end
	local function here(a: number, b: number)
		if inside(wx(a) + 2, wz(b) + 2) then
			return cells[b][a]
		end
		return nil
	end
	local function low(c): number -- (a bridge has open water under it)
		return if c.Bridge then SEA - 2 else c.H
	end

	-- the top two studs of every cell
	for _, r in K.Greedy(CHUNK, CHUNK, function(a, b)
		local c = here(a, b)
		if not c then
			return nil
		end
		if c.Bridge then
			return `{low(c)}|{Palettes.Biomes.Fernwood.Bed[1]:ToHex()}`
		end
		return `{c.H}|{capColour(c, wx(a) + 2, wz(b) + 2):ToHex()}`
	end) do
		local h, hex = string.match(r[5], "^(.-)|(.+)$")
		local top = tonumber(h) :: number
		kit:Box(wx(r[1]), top - CAP, wz(r[2]), wx(r[1] + r[3]), top, wz(r[2] + r[4]), Color3.fromHex(hex), GROUND(Color3.fromHex(hex)))
	end

	-- cliff faces, from the lowest neighbour up to under the cap; walls split into 12-stud bands
	local function faces(band: number)
		return K.Greedy(CHUNK, CHUNK, function(a, b)
			local c = here(a, b)
			if not c or c.Bridge then
				return nil
			end
			local bottom = math.min(low(cells[b][a + 1]), low(cells[b][a - 1]), low(cells[b + 1][a]), low(cells[b - 1][a])) - 1
			local top = c.H - CAP
			local y0, y1 = LEVEL + band * 12, LEVEL + band * 12 + 12
			if band == 0 then
				y0 = 0
			end
			y0, y1 = math.max(y0, bottom), math.min(y1, top)
			if y1 - y0 < 0.1 then
				return nil
			end
			-- grass hangs over the edge of the cliffs
			return `{y0}|{y1}|{rockColour(c, math.max(y0, LEVEL) + 0.01):ToHex()}|{if c.Kind == "wall" and y1 == top then 1 else 0}`
		end)
	end
	for band = 0, 6 do
		for _, r in faces(band) do
			local y0, y1, hex, lip = string.match(r[5], "^(.-)|(.-)|(.-)|(.+)$")
			local a0, a1 = tonumber(y0) :: number, tonumber(y1) :: number
			if lip == "1" and a1 - a0 > 3 then
				kit:Box(wx(r[1]), a1 - 2, wz(r[2]), wx(r[1] + r[3]), a1, wz(r[2] + r[4]), Palettes.Biomes.Fernwood.Drip, { studs = false, mat = Enum.Material.Grass })
				a1 -= 2
			end
			kit:Box(wx(r[1]), a0, wz(r[2]), wx(r[1] + r[3]), a1, wz(r[2] + r[4]), Color3.fromHex(hex), { studs = false, mat = if a0 >= LEVEL - 3 then Enum.Material.Rock else Enum.Material.Ground })
		end
	end

	-- water
	for _, r in K.Greedy(CHUNK, CHUNK, function(a, b)
		local c = here(a, b)
		return if c and (c.Kind == "water" or c.Bridge) then 1 else nil
	end) do
		kit:Box(wx(r[1]), SEA - 0.8, wz(r[2]), wx(r[1] + r[3]), SEA - 0.15, wz(r[2] + r[4]), Palettes.Water.Shallow, {
			studs = false, deco = true, mat = Enum.Material.SmoothPlastic, transp = 0.35, name = "Water",
		})
	end

	-- plank bridges
	for b = 1, CHUNK do
		for a = 1, CHUNK do
			local c = here(a, b)
			if c and c.Bridge then
				local x, z = wx(a), wz(b)
				for s = 0, 1 do
					kit:Box(x, LEVEL - 0.9, z + s * 2 + 0.06, x + CELL, LEVEL - 0.02 * s, z + s * 2 + 1.94, PLANK[(a * 2 + b + s) % 2 + 1], { studs = false, mat = Enum.Material.WoodPlanks })
				end
				if (a + b) % 2 == 0 then
					kit:Box(x + 1.4, SEA - 2, z + 1.4, x + 2.6, LEVEL - 0.9, z + 2.6, K.Shade(PLANK[2], 0.75), { studs = false, mat = Enum.Material.Wood })
				end
			end
		end
	end
	return kit.Count
end

-- Plants ----------------------------------------------------------------------------------------------

local TINTS = { Color3.fromRGB(214, 214, 186), Color3.fromRGB(196, 212, 176), Color3.fromRGB(222, 206, 168), Color3.fromRGB(186, 206, 180) } -- (v178: natural, not neon)

local function plantsAsync(rng: Random, folder: Instance): number
	local L = RunShape.Layout()
	local n = 0
	local STEP = 16
	local reach = math.floor(RunShape.Limit / STEP)
	for gi = -reach, reach do
		for gj = -reach, reach do
			local x = (gi + rng:NextNumber(0.12, 0.88)) * STEP
			local z = (gj + rng:NextNumber(0.12, 0.88)) * STEP
			local d = math.sqrt(x * x + z * z)
			if d > RunShape.Limit - 8 or d < 47 then
				continue
			end
			local c = RunShape.CellAt(x, z)
			local yaw = rng:NextInteger(0, 3) * math.pi / 2
			local cf = CFrame.new(x, c.H, z) * CFrame.Angles(0, yaw, 0)
			local tint = TINTS[rng:NextInteger(1, #TINTS)]
			if c.Kind == "wall" then
				-- trees on top of the cliffs: a full green edge all round
				if rng:NextNumber() < 0.2 then
					local big = if rng:NextNumber() < 0.5 then "FW_Tree_A" else "FW_Tree_Tall"
					PropKit.Place("Fernwood", big, cf, folder, tint, rng:NextNumber(1, 1.5))
					n += 1
				end
				continue
			end
			if c.Kind ~= "ground" or c.Bridge or not RunShape.Open(x, z) or c.Rock then
				continue
			end
			local trail = RunShape.TrailDist(x, z)
			if trail < 9 then
				continue
			end
			local near = false
			for _, l in L.Places do
				near = near or (Vector2.new(x, z) - l.Pos).Magnitude < l.Pad + 5
			end
			if near then
				continue
			end
			-- woods and meadows
			local wood = math.noise(x / 70 + L.Offset, z / 70, 41.3) + 0.2
			local roll = rng:NextNumber()
			local name: string? = nil
			local scale = 1
			-- v178: far fewer trees: small woods with open meadows between them
			if roll < 0.06 + wood * 0.36 then
				local pick = rng:NextNumber()
				name = if pick < 0.26 then "FW_Tree_A" elseif pick < 0.46 then "FW_Tree_B" elseif pick < 0.6 then "FW_Tree_C" elseif pick < 0.74 then "FW_Tree_Tall" elseif pick < 0.88 then "FW_TreeFern_A" else "FW_TreeFern_B"
				scale = rng:NextNumber(0.95, 1.35)
			elseif roll < 0.2 + wood * 0.4 then
				local pick = rng:NextNumber()
				name = if pick < 0.3 then "FW_Bush_B" elseif pick < 0.45 then "FW_Cycad" elseif pick < 0.62 then "FW_Rock_A" elseif pick < 0.75 then "FW_Rock_B" elseif pick < 0.87 then "FW_Log" else "FW_Stump"
			elseif roll < 0.62 then
				local pick = rng:NextNumber()
				name = if pick < 0.3 then "FW_Fern_A" elseif pick < 0.5 then "FW_Fern_B" elseif pick < 0.68 then "FW_Flowers_A" elseif pick < 0.84 then "FW_Flowers_B" else "FW_Grass"
			end
			if name then
				PropKit.Place("Fernwood", name, cf, folder, tint, scale)
				n += 1
			end
		end
		if gi % 4 == 0 then
			task.wait()
		end
	end
	return n
end

-- Spots for amber, scrap, berries and chests: open ground, never on top of each other
local function spots(rng: Random, count: number, taken: { Vector2 }, gap: number, r0: number, r1: number): { Vector3 }
	local L = RunShape.Layout()
	local out = {}
	for _ = 1, count * 40 do
		if #out >= count then
			break
		end
		local a, r = rng:NextNumber(0, math.pi * 2), math.sqrt(rng:NextNumber(r0 * r0, r1 * r1))
		local x, z = math.cos(a) * r, math.sin(a) * r
		local p = Vector2.new(x, z)
		local ok = RunShape.Open(x, z) and RunShape.TrailDist(x, z) > 6
		for _, l in L.Places do
			ok = ok and (p - l.Pos).Magnitude > l.Pad + 4
		end
		for _, t in taken do
			ok = ok and (p - t).Magnitude > gap
		end
		if ok then
			table.insert(taken, p)
			table.insert(out, Vector3.new(x, RunShape.CellAt(x, z).H, z))
		end
	end
	return out
end

local function clearAround(folder: Instance, points: { Vector3 }, r: number)
	for _, p in folder:GetChildren() do
		if p:IsA("BasePart") then
			local at = p:GetPivot().Position
			for _, q in points do
				if (Vector2.new(at.X, at.Z) - Vector2.new(q.X, q.Z)).Magnitude < r then
					p:Destroy()
					break
				end
			end
		end
	end
end

local function fresh(parent: Instance, name: string): Folder
	local old = parent:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

export type Built = {
	Camp: { [string]: any },
	Landmarks: { any }, -- the raid buildings (RunForts)
	Places: { any }, -- everything else (RunPlaces)
	Board: any,
	Spots: { [string]: { Vector3 } },
	Report: { [string]: any },
}

function RunBuilder.BuildAsync(seed: number): Built
	local t0 = os.clock()
	ReplicatedStorage:SetAttribute("RunSeed", seed)
	local L = RunShape.Layout()
	local rng = Random.new(seed + 77)
	local land = fresh(workspace, "Landscape")
	local world = fresh(workspace, "World")
	fresh(workspace, "Map")

	local blocks = 0
	local nChunk = math.ceil(HALF_CELLS * 2 / CHUNK)
	for ci = 0, nChunk - 1 do
		for cj = 0, nChunk - 1 do
			local chunk = Instance.new("Folder")
			chunk.Name = `Chunk_{ci}_{cj}`
			blocks += buildChunk(ci, cj, chunk)
			chunk.Parent = land
			task.wait()
		end
	end

	local camp = RunProps.Camp(world, CFrame.new(0, LEVEL, 0))
	task.wait()
	local board = RunPlaces.Board(world, CFrame.lookAt(Vector3.new(0, LEVEL, 0) + Config.LostBoard, Vector3.new(0, LEVEL, 0)))
	local landmarks, places = {}, {}
	for _, l in L.Places do
		local cf = CFrame.new(l.Pos.X, LEVEL, l.Pos.Y) * CFrame.Angles(0, l.Yaw, 0)
		local info: any
		if l.Kind == "Raid" then
			info = RunForts.Build(l.Id, world, cf, rng)
			table.insert(landmarks, info)
			info.Index = #landmarks
		else
			info = RunPlaces.Build(l, world, cf, rng)
			table.insert(places, info)
		end
		info.Id, info.Ring, info.CFrame = l.Id, l.Ring, cf
		task.wait()
	end

	local nature = Instance.new("Folder")
	nature.Name = "Nature"
	nature.Parent = world
	local plants = plantsAsync(rng, nature)

	local Nodes = Config.Nodes
	local taken: { Vector2 } = {}
	local R = RunShape.Radius - 22
	local found = {
		-- (v175: the first wall stands at 100 studs, so what you need for the first level up lies inside it: trees.
		-- v178: one amber rock and no fuel can in there, they are worth a lot)
		Chests = spots(rng, 3, taken, 18, 56, 114),
		Amber = spots(rng, 1, taken, 13, 76, 114),
		Scrap = spots(rng, 8, taken, 13, 50, 116),
		Berries = spots(rng, 4, taken, 13, 50, 116),
		Junk = spots(rng, 8, taken, 11, 48, 116),
		Battery = spots(rng, 1, taken, 11, 60, 116),
		Fuel = {},
	}
	local SECOND = { Chests = 4, Amber = 1, Scrap = 11, Berries = 8, Junk = 14, Battery = 4, Fuel = 0 }
	for kind, n in SECOND do
		for _, p in spots(rng, n, taken, 13, 130, 246) do
			table.insert(found[kind], p)
		end
	end
	for kind, list in found do
		for _, p in spots(rng, Nodes[kind] - #list, taken, 14, 266, R) do
			table.insert(list, p)
		end
	end
	local all = {}
	for _, list in found do
		for _, p in list do
			table.insert(all, p)
		end
	end
	clearAround(nature, all, 7)

	return {
		Camp = camp, Landmarks = landmarks, Places = places, Board = board, Spots = found,
		Report = { Seed = seed, Blocks = blocks, Plants = plants, Nodes = #all, Seconds = math.round((os.clock() - t0) * 10) / 10 },
	}
end

return RunBuilder
