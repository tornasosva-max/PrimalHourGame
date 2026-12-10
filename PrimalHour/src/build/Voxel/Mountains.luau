-- Mountains (edit time, v134): dresses the valley walls in each biome's own things, so the borders are
-- not bare terraces of rock. The wall shapes stay exactly as Ground builds them.
--   * terrace tops: the biome's Blender kit props (one MeshPart each: jungle trees, palms and pirate
--     flags, lollipops and candy canes, giant toy blocks and crayons, snowy pines and ice spikes) or, in
--     Magma, block basalt, obsidian, magma rocks and charred trees. In clumps, mostly on the lower
--     terraces you see from the valley, with bare stretches between.
--   * the cliff lips, in long curtains: leafy vines with flowers (jungle, Shipwreck Bay), snow and
--     icicles (Ice Age), chocolate / strawberry / mint icing with sprinkles (Candy Land), party bunting
--     and big studded toy bricks stuck in the rock (Toy Box); lava falls with smoke (Magma)
--   * waterfalls (chocolate ones in Candy Land) down a few cliffs, smoke over Magma's high terraces
-- Hanging pieces are deco blocks (no collision, query or shadow) standing proud of the rock, so no face
-- lies on a cliff face. One pass over the wall ring's 4-stud cells (cached); every count is capped so
-- phones stay smooth.
--   Mountains.Build(parent) -> report   (run after the block forest and the ledge trees)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WS = require(ReplicatedStorage.Shared.Modules.WorldShape)
local Mining = require(ReplicatedStorage.Shared.Config.Mining)
local Landmarks = require(ReplicatedStorage.Shared.Config.Landmarks)
local VfxTextures = require(ReplicatedStorage.Shared.Config.VfxTextures)
local VfxEmitters = require(ReplicatedStorage.Shared.Modules.VfxEmitters)
local Kit = require(script.Parent.Parent.Kit)
local CaveBuilder = require(script.Parent.Parent.CaveBuilder)
local VoxelKit = require(script.Parent.VoxelKit)
local PropKit = require(script.Parent.PropKit)
local BlockTrees = require(script.Parent.BlockTrees)
local MagmaProps = require(script.Parent.MagmaProps)

local RGB = Color3.fromRGB
local Mountains = {}

local CELL = WS.Cell
local FAR = WS.Half + 16 -- (the scan stops here: the skyline past it is only seen from afar)
local INNER = 990 -- the walls start about here

-- Magma / Fracture have no Blender kit: block builders (parent, ground, rng) -> Model
local BLOCK = {
	Basalt = MagmaProps.Basalt,
	Obsidian = MagmaProps.Obsidian,
	MagmaRock = MagmaProps.MagmaRock,
	Skull = MagmaProps.Skull,
	Charred = function(parent: Instance, g: Vector3, rng: Random)
		return BlockTrees.Grow(parent, "Charred", g, rng:NextNumber() * 0.6, rng:NextInteger(1, 1000000))
	end,
	CrystalTree = function(parent: Instance, g: Vector3, rng: Random)
		return BlockTrees.Grow(parent, "CrystalTree", g, rng:NextNumber() * 0.6, rng:NextInteger(1, 1000000))
	end,
}

-- per biome: Kit (Blender kit) and Props { name, weight, scale range? } for the terrace tops (a "*"
-- name is a BLOCK builder; small props are scaled up, they are seen from the valley floor), Ledges
-- (how many), Hang (what hangs off the lips) and Hangs (how many lip cells), Falls (waterfalls)
local SPEC = {
	Fernwood = {
		Kit = "Fernwood",
		Props = {
			{ "FW_Tree_A", 3, { 1, 1.5 } }, { "FW_Tree_B", 3, { 1, 1.5 } }, { "FW_Tree_Tall", 2, { 0.9, 1.3 } },
			{ "FW_Tree_C", 2, { 1, 1.5 } }, { "FW_TreeFern_A", 1 }, { "FW_Bush_A", 3, { 1.2, 1.6 } },
			{ "FW_Bush_B", 2, { 1.2, 1.6 } }, { "FW_Rock_A", 2, { 1.2, 1.7 } }, { "FW_Cycad", 1, { 1.2, 1.5 } },
		},
		Ledges = 240, Hang = "Vines", Hangs = 230, Falls = 7,
		Water = RGB(150, 206, 234), Foam = RGB(232, 244, 250),
	},
	Riverbend = {
		Kit = "Pirate",
		Props = {
			{ "PK_Palm_A", 3, { 1, 1.4 } }, { "PK_Palm_B", 3, { 1, 1.3 } }, { "PK_Palm_S", 2, { 1.1, 1.5 } },
			{ "PK_Bush_A", 2, { 1.2, 1.6 } }, { "PK_Bush_B", 2, { 1.2, 1.6 } }, { "PK_Agave", 1, { 1.3, 1.8 } },
			{ "PK_Rock_B", 1, { 1.2, 1.6 } }, { "PK_Flag", 1, { 1, 1.3 } }, { "PK_Cannon", 0.6, { 1.2, 1.5 } },
			{ "PK_Barrels", 0.5, { 1, 1.4 } }, { "PK_Chest_A", 0.3, { 1.3, 1.6 } },
		},
		Ledges = 240, Hang = "Vines", Hangs = 210, Falls = 9,
		Water = RGB(120, 214, 220), Foam = RGB(232, 248, 248),
	},
	TarPits = {
		Kit = "Candy",
		Props = {
			{ "CD_Lollipop_A", 2, { 1, 1.4 } }, { "CD_Lollipop_B", 2, { 1, 1.4 } }, { "CD_Lollipop_C", 2, { 1.1, 1.5 } },
			{ "CD_Cotton_A", 2, { 1, 1.3 } }, { "CD_Cotton_C", 2, { 1, 1.4 } }, { "CD_Cane_A", 2, { 1, 1.4 } },
			{ "CD_Cane_B", 1, { 1.2, 1.6 } }, { "CD_Gumdrop_A", 1, { 1.3, 2 } }, { "CD_Gumdrop_B", 1, { 1.3, 2 } },
			{ "CD_Gumdrop_C", 1, { 1.3, 2 } }, { "CD_Cupcake_A", 1, { 1.2, 1.6 } }, { "CD_IceCream_A", 1 },
			{ "CD_IceCream_B", 0.6 }, { "CD_Donut_A", 0.6, { 1.3, 1.7 } },
		},
		Ledges = 240, Hang = "Drips", Hangs = 230, Falls = 6,
		Water = RGB(122, 70, 44), Foam = RGB(186, 130, 96), -- (chocolate falls, frothy)
	},
	Redstone = {
		Kit = "Toy",
		Props = {
			{ "TY_Tree_Ball", 2, { 1.2, 1.8 } }, { "TY_Tree_Cone", 2, { 1.2, 1.8 } }, { "TY_Tree_Topiary", 1, { 1.2, 1.6 } },
			{ "TY_Blocks_A", 2, { 1.4, 2.2 } }, { "TY_Blocks_B", 2, { 1.4, 2.2 } }, { "TY_Crayon_A", 2, { 1.3, 2 } },
			{ "TY_Crayon_B", 1, { 1.3, 2 } }, { "TY_Soldier_A", 1, { 1.3, 1.8 } }, { "TY_Soldier_B", 1, { 1.3, 1.8 } },
			{ "TY_Ball", 1, { 1.4, 2 } }, { "TY_Dice", 1, { 1.5, 2.2 } }, { "TY_Duck", 0.5, { 1.4, 2 } },
			{ "TY_Rings", 0.6, { 1.3, 1.8 } },
		},
		Ledges = 240, Hang = "Toys", Hangs = 220, Falls = 0,
	},
	Mirelight = {
		Kit = "Ice",
		Props = {
			{ "IC_Pine_A", 3, { 1, 1.4 } }, { "IC_Pine_B", 3, { 0.9, 1.3 } }, { "IC_Pine_C", 3, { 1, 1.5 } },
			{ "IC_Spikes_A", 2, { 1.2, 1.8 } }, { "IC_Spikes_B", 2, { 1.2, 1.8 } }, { "IC_IceRock", 1, { 1.3, 1.8 } },
			{ "IC_Rock_B", 1 }, { "IC_DeadTree", 1 }, { "IC_Drift_A", 1, { 1, 1.4 } }, { "IC_Snowman", 0.3 },
		},
		Ledges = 240, Hang = "Icicles", Hangs = 240, Falls = 0,
	},
	Cinder = {
		Props = { { "*Basalt", 3 }, { "*Obsidian", 3 }, { "*MagmaRock", 2 }, { "*Charred", 2 }, { "*Skull", 0.4 } },
		Ledges = 130, Hang = "Lava", Hangs = 45, Falls = 0, Smoke = 7,
	},
	Fracture = {
		Props = { { "*CrystalTree", 3 }, { "*Obsidian", 1 } },
		Ledges = 40, Falls = 0,
	},
}
SPEC.Outpost = SPEC.Fernwood

-- the kits' footprints (from their manifests)
local manifests = {}
local function sizeOf(kitName: string, name: string): Vector3
	local m = manifests[kitName]
	if not m then
		m = require(script.Parent.Kits:FindFirstChild(kitName))
		manifests[kitName] = m
	end
	local info = m.Props[name]
	return if info then info.Size else Vector3.new(6, 6, 6)
end

local function pick(rng: Random, list: { any }): any
	local total = 0
	for _, s in list do
		total += s[2]
	end
	local roll = rng:NextNumber(0, total)
	for _, s in list do
		roll -= s[2]
		if roll <= 0 then
			return s
		end
	end
	return list[1]
end

-- spacing grid
local function newSpacing()
	local grid = {}
	local S = 16
	local self = {}
	function self.Free(x: number, z: number, r: number): boolean
		for gx = math.floor((x - r - 16) / S), math.floor((x + r + 16) / S) do
			for gz = math.floor((z - r - 16) / S), math.floor((z + r + 16) / S) do
				for _, p in grid[gx * 4096 + gz] or {} do
					local dx, dz, rr = p[1] - x, p[2] - z, p[3] + r
					if dx * dx + dz * dz < rr * rr then
						return false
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

local function clump(x: number, z: number, seed: number): number
	return math.noise(x / 120, z / 120, seed + 0.31) + 0.35 * math.noise(x / 40, z / 40, seed + 4.1)
end

local function shuffle(list: { any }, rng: Random)
	for i = #list, 2, -1 do
		local j = rng:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
end

-- Hanging pieces ----------------------------------------------------------------------------------
-- Each gets the lip's top centre `P` (on the cliff face, at the top of the rock), the outward normal
-- `n`, the frame `F` (x along the lip, y up, z along +-n), the drop below the lip, an rng and `look`
-- (0..1, the same along one curtain: picks the curtain's colour).

local function at(F: CFrame, P: Vector3, n: Vector3, along: number, down: number, out: number): CFrame
	return CFrame.new(P + F.RightVector * along + n * out - Vector3.new(0, down, 0)) * F.Rotation
end

-- (pieces along a lip are exactly one cell wide, so the next cell's piece butts up to it and no two
-- faces share a plane)
local function deco(name: string, mat: Enum.Material?, refl: number?)
	return { deco = true, studs = false, name = name, mat = mat, refl = refl }
end

local HANG = {}

function HANG.Vines(k, P: Vector3, n: Vector3, F: CFrame, drop: number, rng: Random, look: number)
	local stem = RGB(58, 118, 50)
	local leaf = if look < 0.5 then { RGB(92, 168, 70), RGB(118, 188, 78) } else { RGB(78, 156, 84), RGB(104, 178, 96) }
	local flowers = { RGB(255, 120, 170), RGB(255, 214, 80), RGB(250, 250, 255), RGB(190, 130, 255) }
	-- leaves spilling over the lip
	k:Block(Vector3.new(4, 1.3, 1.1), at(F, P, n, 0, 0.35, 0.5), leaf[1], deco("VineMat"))
	for s = 1, 2 do
		local along = (s - 1.5) * 2 + rng:NextNumber(-0.4, 0.4)
		local L = math.min(drop - 1.5, rng:NextNumber(3, 11))
		if L >= 2 then
			k:Block(Vector3.new(0.7, L, 0.6), at(F, P, n, along, 0.9 + L / 2, 0.4), stem, deco("Vine"))
			for q = 1, if L > 6 then 2 else 1 do
				local d = 0.9 + L * q / 2.6
				k:Block(Vector3.new(1.9, 1.3, 0.7), at(F, P, n, along + rng:NextNumber(-0.3, 0.3), d, 0.55), leaf[rng:NextInteger(1, 2)], deco("VineLeaf"))
			end
			if rng:NextNumber() < 0.35 then
				k:Block(Vector3.new(0.9, 0.9, 0.5), at(F, P, n, along + 0.6, 0.9 + L * 0.55, 0.85), flowers[rng:NextInteger(1, #flowers)], deco("VineFlower"))
			end
		end
	end
end

function HANG.Icicles(k, P: Vector3, n: Vector3, F: CFrame, drop: number, rng: Random, _look: number)
	local ice = { RGB(166, 218, 250), RGB(132, 198, 244) }
	-- a cornice of snow along the lip, then the icicles under it (two steps: thick, then the tip)
	k:Block(Vector3.new(4, 1, 1.1), at(F, P, n, 0, 0.2, 0.5), RGB(246, 250, 255), deco("SnowLip"))
	for s = 1, rng:NextInteger(3, 4) do
		local along = -1.5 + (s - 1) * 1 + rng:NextNumber(-0.2, 0.2)
		local L = math.min(drop - 1.5, rng:NextNumber(2.5, 7))
		if L >= 1.5 then
			local col = ice[s % 2 + 1]
			k:Block(Vector3.new(1.1, L * 0.6, 0.9), at(F, P, n, along, 0.7 + L * 0.3, 0.55), col, deco("Icicle", Enum.Material.SmoothPlastic, 0.12))
			k:Block(Vector3.new(0.55, L * 0.4, 0.5), at(F, P, n, along, 0.7 + L * 0.8, 0.55), col, deco("Icicle", Enum.Material.SmoothPlastic, 0.12))
		end
	end
end

local ICING = { RGB(112, 62, 40), RGB(255, 128, 180), RGB(132, 228, 196) } -- chocolate, strawberry, mint
local SPRINKLES = { RGB(255, 80, 90), RGB(255, 214, 60), RGB(70, 150, 255), RGB(90, 220, 120), RGB(250, 250, 255) }
function HANG.Drips(k, P: Vector3, n: Vector3, F: CFrame, drop: number, rng: Random, look: number)
	local col = ICING[math.clamp(math.floor(look * 3) + 1, 1, 3)]
	local o = deco("Icing", Enum.Material.SmoothPlastic, if col == ICING[1] then 0.06 else 0)
	-- the icing along the lip, then 2-3 drips of it running down the cliff, each with a round-ish end
	k:Block(Vector3.new(4, 1.1, 1), at(F, P, n, 0, 0.25, 0.45), col, o)
	for s = 1, rng:NextInteger(2, 3) do
		local along = -1.3 + (s - 1) * 1.3 + rng:NextNumber(-0.25, 0.25)
		local w = rng:NextNumber(1, 1.5)
		local L = math.min(drop - 2, rng:NextNumber(1.5, 6))
		if L >= 1 then
			k:Block(Vector3.new(w, L, 0.7), at(F, P, n, along, 0.6 + L / 2, 0.4), col, o)
			k:Block(Vector3.new(w + 0.5, 1, 0.8), at(F, P, n, along, 0.6 + L, 0.45), col, o)
		end
	end
	if rng:NextNumber() < 0.6 then
		for _ = 1, 2 do
			local cf = at(F, P, n, rng:NextNumber(-1.6, 1.6), rng:NextNumber(0, 0.5), 0.98) * CFrame.Angles(0, 0, rng:NextNumber(0, 3))
			k:Block(Vector3.new(0.6, 0.25, 0.2), cf, SPRINKLES[rng:NextInteger(1, #SPRINKLES)], deco("Sprinkle"))
		end
	end
end

local TOY = { RGB(255, 80, 90), RGB(255, 214, 60), RGB(70, 150, 255), RGB(90, 220, 120), RGB(240, 120, 255), RGB(255, 150, 60) }
function HANG.Toys(k, P: Vector3, n: Vector3, F: CFrame, drop: number, rng: Random, look: number)
	-- party bunting along the lip (the strings join up along a curtain)
	k:Block(Vector3.new(4, 0.22, 0.22), at(F, P, n, 0, 1, 0.45), RGB(250, 246, 236), deco("String"))
	local first = math.floor(look * 60)
	for s = 0, 1 do
		local cf = at(F, P, n, -1 + s * 2, 1.85, 0.5) * CFrame.Angles(0, 0, math.rad(45)) -- (a diamond)
		k:Block(Vector3.new(1.35, 1.35, 0.18), cf, TOY[(first + s + math.floor(P.X + P.Z)) % #TOY + 1], deco("Flag"))
	end
	-- now and then a big studded toy brick stuck in the rock (sometimes two, stacked)
	if drop >= 7 and rng:NextNumber() < 0.4 then
		local y = rng:NextNumber(3.5, drop - 2)
		local col = TOY[rng:NextInteger(1, #TOY)]
		local w = if rng:NextNumber() < 0.5 then 2.6 else 3.4
		k:Block(Vector3.new(w, 1.3, 2.2), at(F, P, n, rng:NextNumber(-0.6, 0.6), y, 0.5), col, { name = "ToyBrick", deco = true })
		if rng:NextNumber() < 0.4 then
			k:Block(Vector3.new(1.8, 1.3, 1.6), at(F, P, n, rng:NextNumber(-0.5, 0.5), y - 1.3, 0.6), TOY[rng:NextInteger(1, #TOY)], { name = "ToyBrick", deco = true })
		end
	end
end

local function smokeOn(part: BasePart, size0: number, size1: number, life: number, rate: number, speed: number)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Texture = VfxTextures.Smoke
	smoke.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	smoke.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	smoke.Color = ColorSequence.new(RGB(104, 92, 98), RGB(54, 48, 56))
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.7, 0.78), NumberSequenceKeypoint.new(1, 1) })
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size0), NumberSequenceKeypoint.new(1, size1) })
	smoke.Lifetime = NumberRange.new(life * 0.75, life)
	smoke.Rate = rate
	smoke.Speed = NumberRange.new(speed * 0.6, speed)
	smoke.SpreadAngle = Vector2.new(12, 12)
	smoke.Acceleration = Vector3.new(1.5, 0.4, 0)
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-10, 10)
	smoke.LightInfluence = 0.5
	smoke.Parent = part
	return smoke
end

function HANG.Lava(k, P: Vector3, n: Vector3, F: CFrame, drop: number, _rng: Random, _look: number)
	local L = drop - 0.4
	local neon = Enum.Material.Neon
	-- it wells up on the terrace above, pours over the lip and spreads into a pool below
	k:Block(Vector3.new(2.6, 0.3, 2.4), at(F, P, n, 0, -0.1, -1.1), RGB(255, 130, 40), deco("LavaSpill", neon))
	k:Block(Vector3.new(3.4, L, 0.7), at(F, P, n, 0, 0.2 + L / 2, 0.45), RGB(255, 104, 28), deco("LavaFall", neon))
	k:Block(Vector3.new(1.4, L, 0.3), at(F, P, n, 0, 0.2 + L / 2, 0.95), RGB(255, 196, 80), deco("LavaFall", neon))
	local pool = k:Block(Vector3.new(5, 0.35, 3.4), at(F, P, n, 0, drop - 0.12, 1.9), RGB(255, 140, 40), deco("LavaPool", neon))
	smokeOn(pool, 2, 7, 4, 1.4, 5)
	VfxEmitters.Embers(pool, 1, RGB(255, 120, 40), { Rate = 0.4 })
end

-- a waterfall over a lip: a strip of water on the terrace above, the falling sheet, foam where it lands
local function waterfall(k, P: Vector3, n: Vector3, F: CFrame, drop: number, col: Color3, foam: Color3)
	local water = { deco = true, studs = false, mat = Enum.Material.SmoothPlastic, transp = 0.15, name = "Waterfall" }
	k:Block(Vector3.new(3.4, 0.3, 3), at(F, P, n, 0, -0.1, -1.4), col, water)
	k:Block(Vector3.new(3.4, drop + 0.2, 0.7), at(F, P, n, 0, drop / 2 - 0.1, 0.4), col, water)
	k:Block(Vector3.new(4.6, 0.7, 2.6), at(F, P, n, 0, drop - 0.25, 1.4), foam, deco("Foam"))
end

-- Build ---------------------------------------------------------------------------------------------

function Mountains.Build(parent: Instance): { [string]: any }
	local folder = Instance.new("Folder")
	folder.Name = "Mountains"
	local report = { props = 0, hangs = 0, falls = 0, smoke = 0 }
	local rng = Random.new(1340)

	-- the wall ring's cells, cached
	local cache = {}
	local function cell(i: number, j: number)
		local key = (i + 2048) * 4096 + (j + 2048)
		local c = cache[key]
		if not c then
			c = WS.CellAt((i + 0.5) * CELL, (j + 0.5) * CELL)
			cache[key] = c
		end
		return c
	end

	-- 1. candidates: flat terrace spots and cliff lips, per biome (and Magma's high terraces for smoke)
	local ledges, lips, peaks = {}, {}, {}
	local imax = math.floor(FAR / CELL)
	local DIRS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
	for i = -imax, imax do
		local x = (i + 0.5) * CELL
		local ranges = if math.abs(x) >= INNER then { { -imax, imax } } else { { -imax, math.floor(-INNER / CELL) }, { math.ceil(INNER / CELL), imax } }
		for _, rg in ranges do
			for j = rg[1], rg[2] do
				local z = (j + 0.5) * CELL
				local c = cell(i, j)
				if c.Kind == "wall" and not c.Volcano and c.Tier and c.Tier >= 1 and SPEC[c.Biome] then
					-- cliff lips (faces that look into the valley, at least 5 studs tall)
					for _, d in DIRS do
						local nb = cell(i + d[1], j + d[2])
						local drop = c.H - nb.H
						if drop >= 5 and (d[1] * -x + d[2] * -z) / math.max(1, math.sqrt(x * x + z * z)) > -0.3 then
							local list = lips[c.Biome] or {}
							lips[c.Biome] = list
							table.insert(list, { i, j, d, drop, c, nb })
						end
					end
					-- a flat terrace spot: the 3x3 cells round it are the same height
					local flat = true
					for di = -1, 1 do
						for dj = -1, 1 do
							local o = cell(i + di, j + dj)
							if o.H ~= c.H or o.Kind ~= "wall" then
								flat = false
							end
						end
					end
					if flat then
						local list = ledges[c.Biome] or {}
						ledges[c.Biome] = list
						table.insert(list, { i, j, c, rng:NextNumber() - 0.025 * c.Tier })
						if c.Biome == "Cinder" and c.Tier >= 12 then
							table.insert(peaks, { x, z, c.H })
						end
					end
				end
			end
		end
		if i % 8 == 0 then
			task.wait()
		end
	end

	-- 2. terrace-top props (lower terraces first, mostly: those are the ones seen up close)
	local spacing = newSpacing()
	for biome, list in ledges do
		local spec = SPEC[biome]
		table.sort(list, function(a, b)
			return a[4] > b[4]
		end)
		local placed = 0
		for _, e in list do
			if placed >= spec.Ledges then
				break
			end
			local c = e[3]
			local x = (e[1] + 0.5) * CELL + rng:NextNumber(-1.5, 1.5)
			local z = (e[2] + 0.5) * CELL + rng:NextNumber(-1.5, 1.5)
			if clump(x, z, 21) < -0.15 then
				continue
			end
			local s = pick(rng, spec.Props)
			local name = s[1]
			local scale = if s[3] then s[3][1] + (s[3][2] - s[3][1]) * rng:NextNumber() ^ 1.3 else 1
			local size = if string.sub(name, 1, 1) == "*" then Vector3.new(7, 8, 7) else sizeOf(spec.Kit, name) * scale
			local r = math.clamp(math.max(size.X, size.Z) * 0.4, 2.5, 7)
			-- the whole footprint on this terrace, near enough to its lip to be seen from below
			local ok = spacing.Free(x, z, r) and Kit.IsFree(x, z, r * 0.6) and not blocked(x, z)
			if ok then
				for _, o in { { r, 0 }, { -r, 0 }, { 0, r }, { 0, -r } } do
					if WS.Height(x + o[1], z + o[2]) ~= c.H then
						ok = false
					end
				end
			end
			if ok then
				local near = false
				for _, o in { { 14, 0 }, { -14, 0 }, { 0, 14 }, { 0, -14 } } do
					if WS.Height(x + o[1], z + o[2]) < c.H - 1 then
						near = true
					end
				end
				ok = near
			end
			if ok then
				local g = Vector3.new(x, c.H, z)
				local prng = Random.new(rng:NextInteger(1, 1000000))
				if string.sub(name, 1, 1) == "*" then
					BLOCK[string.sub(name, 2)](folder, g, prng)
				else
					local cf = CFrame.new(g) * CFrame.Angles(0, prng:NextNumber(0, math.pi * 2), 0)
					local p = PropKit.Place(spec.Kit, name, cf, folder, 0.9 + prng:NextNumber() * 0.1, scale)
					if p then
						local trunk = p:FindFirstChild("TrunkCollider")
						if trunk then
							trunk:Destroy() -- (nobody walks up here)
						end
					end
				end
				spacing.Add(x, z, r)
				Kit.Reserve(x, z, r * 0.6)
				placed += 1
			end
		end
		report.props += placed
		report["props_" .. biome] = placed
		task.wait()
	end

	-- 3. cliff lips: waterfalls, then the hanging pieces in curtains
	local k = VoxelKit.new(folder, 134)
	local hangSpacing = newSpacing()
	for biome, list in lips do
		local spec = SPEC[biome]
		local function frame(e)
			local i, j, d, c = e[1], e[2], e[3], e[5]
			local n = Vector3.new(d[1], 0, d[2])
			local P = Vector3.new((i + 0.5 + d[1] * 0.5) * CELL, c.H, (j + 0.5 + d[2] * 0.5) * CELL)
			return P, n, CFrame.fromMatrix(Vector3.zero, Vector3.new(-d[2], 0, d[1]), Vector3.yAxis)
		end

		-- waterfalls: tall faces over a lower terrace (never onto the valley floor's paths), spread out
		shuffle(list, rng)
		local falls = 0
		for _, e in list do
			if falls >= (spec.Falls or 0) then
				break
			end
			local drop, nb = e[4], e[6]
			local P, n, F = frame(e)
			if drop >= 12 and nb.Kind == "wall" and hangSpacing.Free(P.X, P.Z, 40) and not blocked(P.X, P.Z) then
				waterfall(k, P, n, F, drop, spec.Water, spec.Foam)
				hangSpacing.Add(P.X, P.Z, 8)
				falls += 1
			end
		end

		-- hanging pieces: the lips with the highest curtain score (noise along the walls, lower terraces
		-- favoured), so they come in long runs along the cliffs rather than one here and one there
		local hung = 0
		if spec.Hang == "Lava" then
			-- lava stays rare: one fall at a time, only onto a terrace nobody walks on
			for _, e in list do
				if hung >= spec.Hangs then
					break
				end
				local drop, nb = e[4], e[6]
				local P, n, F = frame(e)
				if nb.Kind == "wall" and drop >= 8 and hangSpacing.Free(P.X, P.Z, 24) and not blocked(P.X, P.Z) then
					HANG.Lava(k, P, n, F, drop, rng, 0)
					hangSpacing.Add(P.X, P.Z, 12)
					hung += 1
				end
			end
		elseif spec.Hang then
			for _, e in list do
				local P = frame(e)
				e.score = math.noise(P.X / 70, P.Z / 70, 5.5) + 0.3 * math.noise(P.X / 23, P.Z / 23, 2.2) - 0.035 * e[5].Tier
			end
			table.sort(list, function(a, b)
				return a.score > b.score
			end)
			for _, e in list do
				if hung >= spec.Hangs then
					break
				end
				local P, n, F = frame(e)
				if hangSpacing.Free(P.X, P.Z, 1.9) and not blocked(P.X, P.Z) then
					local look = math.clamp(math.noise(P.X / 90, P.Z / 90, 8.8) * 0.9 + 0.5, 0, 0.999)
					HANG[spec.Hang](k, P, n, F, e[4], rng, look)
					hangSpacing.Add(P.X, P.Z, 1.9)
					hung += 1
				end
			end
		end
		report.hangs += hung
		report.falls += falls
		report["hangs_" .. biome] = hung
		task.wait()
	end

	-- 4. smoke drifting off Magma's high terraces, seen from all over the biome
	local smokeSpots = 0
	local smokeSpacing = newSpacing()
	shuffle(peaks, rng)
	for _, pk in peaks do
		if smokeSpots >= (SPEC.Cinder.Smoke or 0) then
			break
		end
		local x, z, h = pk[1], pk[2], pk[3]
		if smokeSpacing.Free(x, z, 60) and Kit.IsFree(x, z, 4) and not blocked(x, z) then
			-- a glowing crack in the rock (a dark ring round a hot core) with smoke rising off it
			k:Block(Vector3.new(5, 0.5, 5), CFrame.new(x, h + 0.2, z), RGB(58, 48, 52), { deco = true, name = "PeakVentRim" })
			local vent = k:Block(Vector3.new(3, 0.4, 3), CFrame.new(x, h + 0.35, z), RGB(255, 120, 40), deco("PeakVent", Enum.Material.Neon))
			smokeOn(vent, 8, 26, 10, 2, 9)
			smokeSpacing.Add(x, z, 60)
			Kit.Reserve(x, z, 4)
			smokeSpots += 1
		end
	end
	report.smoke = smokeSpots
	report.blocks = k.Count

	folder.Parent = parent
	return report
end

return Mountains
