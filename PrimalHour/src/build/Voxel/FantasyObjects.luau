-- FantasyObjects (v122): block-built, themed versions of the gameplay objects that stand in the
-- three fantasy biomes (Candy Land = TarPits, Toy Box = Redstone, Ice Age = Mirelight):
--   * amber deposit   - a studded block pile (chocolate / toy blocks / snow and ice) with stepped
--                       glass amber crystals (caramel in Candy Land), a mosquito chunk and nuggets
--   * fossil dig      - a square pit (biscuit / sandbox / packed snow) with a framed rim, blocky
--                       bones, themed stakes (candy canes / crayons / posts) and tape
--   * field log       - the recorder as a block toy in the biome's colours
--   * nest            - a square nest (cookie / toy blocks / snow) with block eggs
-- Same names, tags, attributes and prompts as the originals (NodeBuilder / WorldBuilder), so
-- ResourceService, ExplorationService and the clients treat them exactly the same.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local VfxTextures = require(ReplicatedStorage.Shared.Config.VfxTextures)
local Kit = require(script.Parent.Parent.Kit)
local Part = Kit.Part

local RGB = Color3.fromRGB

local FantasyObjects = {}

local THEMES = {
	TarPits = {
		Name = "Candy",
		Pile = { RGB(140, 88, 58), RGB(118, 74, 50), RGB(156, 100, 66) }, -- chocolate chunks
		Top = RGB(250, 246, 240), -- icing on the pile
		Amber = RGB(236, 146, 40), AmberDeep = RGB(206, 110, 30), -- caramel
		Dirt = RGB(226, 186, 128), Dirt2 = RGB(208, 166, 110), -- biscuit
		Rim = { RGB(240, 150, 184), RGB(250, 246, 240) },
		Stake = { RGB(222, 58, 78), RGB(250, 246, 240) }, -- candy canes
		Tape = RGB(240, 116, 160),
		Bone = RGB(250, 244, 232), Bone2 = RGB(236, 226, 206),
		Bucket = RGB(240, 116, 160),
		Nest = { RGB(214, 168, 108), RGB(190, 140, 86) }, -- a cookie nest
		NestRim = { RGB(240, 116, 160), RGB(140, 218, 186), RGB(250, 204, 76), RGB(160, 120, 210) }, -- gumdrops
		Eggs = { RGB(250, 236, 244), RGB(236, 250, 244), RGB(252, 246, 226) },
		Recorder = { RGB(240, 150, 184), RGB(250, 246, 240) },
	},
	Redstone = {
		Name = "Toy",
		Pile = { RGB(86, 130, 188), RGB(204, 88, 82), RGB(234, 198, 88), RGB(102, 166, 110) }, -- toy blocks
		Top = nil,
		Amber = RGB(255, 150, 30), AmberDeep = RGB(220, 100, 16),
		Dirt = RGB(238, 218, 166), Dirt2 = RGB(222, 200, 146), -- sandbox sand
		Rim = { RGB(204, 88, 82), RGB(86, 130, 188), RGB(234, 198, 88), RGB(102, 166, 110) },
		Stake = { RGB(86, 130, 188), RGB(234, 198, 88) }, -- crayons
		Tape = RGB(234, 198, 88),
		Bone = RGB(246, 242, 232), Bone2 = RGB(226, 220, 206),
		Bucket = RGB(204, 88, 82),
		Nest = { RGB(234, 198, 88), RGB(214, 178, 72) },
		NestRim = { RGB(204, 88, 82), RGB(86, 130, 188), RGB(102, 166, 110), RGB(234, 198, 88) },
		Eggs = { RGB(238, 230, 210), RGB(246, 214, 214), RGB(214, 228, 246) },
		Recorder = { RGB(204, 88, 82), RGB(234, 198, 88) },
	},
	Mirelight = {
		Name = "Ice",
		Pile = { RGB(206, 220, 232), RGB(176, 196, 214), RGB(150, 172, 194) }, -- frosted stone
		Top = RGB(246, 249, 252), -- snow cap
		Amber = RGB(255, 150, 30), AmberDeep = RGB(214, 104, 20),
		Dirt = RGB(228, 236, 244), Dirt2 = RGB(206, 220, 234), -- packed snow
		Rim = { RGB(176, 220, 242), RGB(246, 249, 252) },
		Stake = { RGB(122, 88, 58), RGB(122, 88, 58) }, -- wooden posts
		Tape = RGB(255, 122, 26),
		Bone = RGB(226, 214, 186), Bone2 = RGB(204, 190, 160),
		Bucket = RGB(255, 122, 26),
		Nest = { RGB(236, 242, 248), RGB(214, 226, 238) },
		NestRim = { RGB(176, 220, 242), RGB(150, 200, 232), RGB(222, 240, 250) },
		Eggs = { RGB(222, 236, 248), RGB(240, 244, 248), RGB(206, 226, 240) },
		Recorder = { RGB(255, 122, 26), RGB(240, 244, 248) },
	},
	Riverbend = { -- v124 Shipwreck Bay: sandstone piles, a sand pit framed with ship planks, rope tape
		Name = "Pirate",
		Pile = { RGB(204, 168, 116), RGB(190, 152, 104), RGB(214, 180, 128) },
		Top = nil,
		Amber = RGB(255, 168, 40), AmberDeep = RGB(226, 120, 24),
		Dirt = RGB(234, 214, 162), Dirt2 = RGB(220, 198, 146), -- beach sand
		Rim = { RGB(150, 104, 66), RGB(132, 92, 58) }, -- ship planks
		Stake = { RGB(132, 92, 58), RGB(132, 92, 58) }, -- wooden posts
		Tape = RGB(214, 186, 126), -- rope
		Bone = RGB(244, 238, 220), Bone2 = RGB(226, 216, 192),
		Bucket = RGB(198, 62, 56),
		Nest = { RGB(204, 176, 116), RGB(180, 150, 96) }, -- straw
		NestRim = { RGB(98, 168, 82), RGB(84, 150, 70), RGB(204, 176, 116) }, -- palm leaves
		Eggs = { RGB(244, 238, 220), RGB(232, 224, 196), RGB(214, 236, 232) },
		Recorder = { RGB(198, 62, 56), RGB(244, 236, 214) },
	},
	Cinder = { -- v133 Magma Fields: basalt and obsidian piles, an ash pit framed with obsidian, glowing tape
		Name = "Magma",
		Pile = { RGB(58, 50, 62), RGB(44, 38, 48), RGB(104, 48, 44) }, -- basalt, obsidian, red rock
		Top = nil,
		Amber = RGB(255, 150, 30), AmberDeep = RGB(220, 96, 20),
		Dirt = RGB(116, 104, 112), Dirt2 = RGB(100, 90, 98), -- ash
		Rim = { RGB(40, 32, 46), RGB(104, 48, 44) },
		Stake = { RGB(52, 44, 56), RGB(52, 44, 56) }, -- obsidian posts
		Tape = RGB(255, 140, 40),
		Bone = RGB(236, 228, 214), Bone2 = RGB(214, 204, 188),
		Bucket = RGB(255, 140, 40),
		Nest = { RGB(70, 60, 72), RGB(58, 50, 62) }, -- a basalt nest
		NestRim = { RGB(255, 122, 38), RGB(104, 48, 44), RGB(44, 38, 48) },
		Eggs = { RGB(255, 196, 120), RGB(236, 120, 70), RGB(250, 226, 190) }, -- warm fire eggs
		Recorder = { RGB(255, 140, 40), RGB(60, 52, 64) },
	},
}

-- the colours old wood / stone / cloth turn into when a model is restyled (cave mouths, stands)
THEMES.TarPits.Wood = { RGB(214, 168, 108), RGB(194, 146, 90) } -- biscuit
THEMES.TarPits.Stone = { RGB(150, 94, 60), RGB(240, 172, 198) } -- chocolate, frosting
THEMES.Redstone.Wood = { RGB(222, 196, 152), RGB(204, 176, 130) } -- beech toy wood
THEMES.Redstone.Stone = { RGB(86, 130, 188), RGB(204, 88, 82), RGB(234, 198, 88) }
THEMES.Mirelight.Wood = { RGB(150, 112, 78), RGB(128, 94, 64) }
THEMES.Mirelight.Stone = { RGB(206, 220, 232), RGB(176, 196, 214) }
THEMES.Riverbend.Wood = { RGB(168, 120, 78), RGB(132, 92, 58) }
THEMES.Riverbend.Stone = { RGB(204, 168, 116), RGB(190, 152, 104) }
THEMES.Cinder.Wood = { RGB(116, 84, 62), RGB(80, 58, 46) } -- charred wood
THEMES.Cinder.Stone = { RGB(58, 50, 62), RGB(104, 48, 44) } -- basalt, red rock
-- v133: the plain wood / stone the pickaxe stands and mine mouths of the other biomes are rebuilt in
FantasyObjects.Plain = {
	Name = "Plain",
	Pile = { RGB(124, 122, 116), RGB(110, 108, 104), RGB(134, 130, 122) },
	Wood = { RGB(150, 108, 70), RGB(110, 78, 52) },
	Stone = { RGB(124, 122, 116), RGB(104, 102, 98) },
	Rim = { RGB(204, 72, 60), RGB(244, 236, 214) }, -- a red and cream shop awning
	Dirt = RGB(136, 102, 68), Dirt2 = RGB(126, 94, 62),
}

function FantasyObjects.Theme(biome: string)
	return THEMES[biome]
end

local WOODY = { [Enum.Material.Wood] = "Wood", [Enum.Material.WoodPlanks] = "Wood" }
local STONY = {
	[Enum.Material.Slate] = "Stone", [Enum.Material.Cobblestone] = "Stone", [Enum.Material.Granite] = "Stone",
	[Enum.Material.Rock] = "Stone", [Enum.Material.Basalt] = "Stone", [Enum.Material.Concrete] = "Stone",
	[Enum.Material.Brick] = "Stone", [Enum.Material.Limestone] = "Stone", [Enum.Material.Sandstone] = "Stone",
}
local CLOTHY = { [Enum.Material.Fabric] = "Rim" }
-- old grey metal (rails, cart bodies, bands) becomes the theme's stone blocks too
local METALLY = { [Enum.Material.Metal] = "Stone", [Enum.Material.CorrodedMetal] = "Stone", [Enum.Material.DiamondPlate] = "Stone" }

-- Turns an old-style model (wood, stone, metal, cloth, round parts) into studded theme blocks in place.
-- Neon, glass and signs are left alone. Returns how many parts changed.
function FantasyObjects.Restyle(root: Instance, th): number
	local n = 0
	local list = root:GetDescendants()
	if root:IsA("BasePart") then
		table.insert(list, root)
	end
	for i, p in list do
		if not p:IsA("BasePart") or p:IsA("MeshPart") or p:IsA("UnionOperation") or p.Transparency >= 1 then
			continue
		end
		local key = WOODY[p.Material] or STONY[p.Material] or CLOTHY[p.Material] or METALLY[p.Material]
		if not key then
			continue
		end
		local cols = th[key]
		local col = cols[(i % #cols) + 1]
		if key == "Wood" then
			-- keep the old light / dark wood contrast
			local _, _, v = p.Color:ToHSV()
			col = if v < 0.4 then cols[2] else cols[1]
		end
		p.Material = if key == "Rim" then Enum.Material.SmoothPlastic else Enum.Material.Plastic
		p.Color = col
		if p:IsA("Part") and p.Shape ~= Enum.PartType.Block then
			p.Shape = Enum.PartType.Block
		end
		if p.Material == Enum.Material.Plastic then
			p.TopSurface = Enum.SurfaceType.Studs
		end
		n += 1
	end
	return n
end

local function block(m: Instance, name: string, cf: CFrame, size: Vector3, color: Color3, extra: { [string]: any }?): BasePart
	local props = { Name = name, CFrame = cf, Size = size, Color = color, Material = Enum.Material.Plastic, Parent = m }
	for k, v in extra or {} do
		props[k] = v
	end
	local p = Part(props)
	if props.Material == Enum.Material.Plastic then
		p.TopSurface = Enum.SurfaceType.Studs
	end
	return p
end

local function tag(p: Instance, t: string)
	CollectionService:AddTag(p, t)
	return p
end

local function pick(list: { Color3 }, i: number): Color3
	return list[(i - 1) % #list + 1]
end

-- Amber -------------------------------------------------------------------------------------------

-- one stepped glass crystal: a tall block, a narrower step, a small cap and a neon core
local function crystal(m: Model, base: CFrame, h: number, w: number, color: Color3)
	local glass = { Material = Enum.Material.Glass, Transparency = 0.18, Reflectance = 0.15, CanCollide = false }
	tag(block(m, "AmberCrystal", base * CFrame.new(0, h * 0.34, 0), Vector3.new(w, h * 0.68, w), color, glass), "AmberCrystal")
	tag(block(m, "AmberCrystal", base * CFrame.new(0, h * 0.79, 0), Vector3.new(w * 0.66, h * 0.22, w * 0.66), color, glass), "AmberCrystal")
	tag(block(m, "AmberCap", base * CFrame.new(0, h * 0.96, 0), Vector3.new(w * 0.34, h * 0.12, w * 0.34), color, glass), "AmberCrystal")
	tag(block(m, "AmberCore", base * CFrame.new(0, h * 0.36, 0), Vector3.new(w * 0.4, h * 0.58, w * 0.4), RGB(255, 200, 90), { Material = Enum.Material.Neon, Transparency = 0.45, CanCollide = false, CanQuery = false }), "AmberCrystal")
end

-- Builds the geometry of a themed amber deposit at `origin`; returns the primary part (the pile).
function FantasyObjects.Amber(m: Model, origin: CFrame, rng: Random, th): BasePart
	-- the pile: a big block, a second layer and loose blocks round it
	local rock = block(m, "Outcrop", origin * CFrame.new(0, 1, 0), Vector3.new(7, 2, 6), th.Pile[1])
	block(m, "Stone", origin * CFrame.new(0.4, 2.5, -0.3) * CFrame.Angles(0, 0.15, 0), Vector3.new(4.4, 1, 3.6), pick(th.Pile, 2))
	block(m, "Stone", origin * CFrame.new(3.7, 0.7, 2.3) * CFrame.Angles(0, 0.35, 0), Vector3.new(2.8, 1.4, 2.6), pick(th.Pile, 3))
	block(m, "Stone", origin * CFrame.new(-3.6, 0.55, -2.3) * CFrame.Angles(0, -0.25, 0), Vector3.new(2.4, 1.1, 2.2), pick(th.Pile, 4))
	block(m, "Stone", origin * CFrame.new(-3.2, 0.5, 2.6) * CFrame.Angles(0, 0.6, 0), Vector3.new(1.6, 1, 1.6), pick(th.Pile, 2))
	if th.Top then
		-- icing (Candy) or a snow cap (Ice) poured over the top, dripping down the sides
		block(m, "Topping", origin * CFrame.new(0, 2.1, 0), Vector3.new(6.2, 0.25, 5.2), th.Top)
		for k = 1, 5 do
			local x = -2.6 + (k - 1) * 1.3
			block(m, "Drip", origin * CFrame.new(x, 1.7 - (k % 2) * 0.25, -2.65), Vector3.new(0.7, 0.6 + (k % 2) * 0.5, 0.25), th.Top)
		end
	end
	-- crystals burst out of the top layer
	local count = rng:NextInteger(5, 7)
	for c = 1, count do
		local a = (c / count) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local r = if c <= 2 then rng:NextNumber(0, 0.6) else rng:NextNumber(0.9, 1.8)
		local h = rng:NextNumber(2.4, 4.6) * (if c <= 2 then 1.35 else 1)
		local w = rng:NextNumber(0.8, 1.3) * (if c <= 2 then 1.2 else 1)
		local base = origin * CFrame.new(math.cos(a) * r, 3, math.sin(a) * r) * CFrame.Angles(0, rng:NextNumber(0, math.pi / 2), 0)
		crystal(m, base, h, w, if rng:NextNumber() < 0.5 then th.Amber else th.AmberDeep)
	end
	-- the prize: an amber block with an ancient mosquito inside
	local chunkCf = origin * CFrame.new(-1.8, 1.1, 3.4) * CFrame.Angles(0, 0.6, 0)
	tag(block(m, "AmberChunk", chunkCf, Vector3.new(2.2, 2, 2.2), th.Amber, { Material = Enum.Material.Glass, Transparency = 0.3, Reflectance = 0.2, CanCollide = false }), "AmberCrystal")
	tag(Part({ Name = "Mosquito", Size = Vector3.new(0.14, 0.14, 0.6), CFrame = chunkCf, Color = RGB(30, 20, 14), Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false, Parent = m }), "AmberCrystal")
	for _, side in { -1, 1 } do
		tag(Part({ Name = "MosquitoWing", Size = Vector3.new(0.45, 0.04, 0.2), CFrame = chunkCf * CFrame.new(side * 0.24, 0.06, -0.05), Color = RGB(70, 60, 50), Material = Enum.Material.SmoothPlastic, Transparency = 0.35, CanCollide = false, CanQuery = false, Parent = m }), "AmberCrystal")
	end
	-- loose nuggets: little glass cubes
	for _ = 1, rng:NextInteger(4, 6) do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(4.2, 5.8)
		local s = rng:NextNumber(0.5, 0.9)
		tag(block(m, "AmberNugget", origin * CFrame.new(math.cos(a) * r, s / 2, math.sin(a) * r) * CFrame.Angles(0, rng:NextNumber(0, 1.5), 0), Vector3.one * s, if rng:NextNumber() < 0.5 then th.Amber else th.AmberDeep, { Material = Enum.Material.Glass, Transparency = 0.2, CanCollide = false }), "AmberCrystal")
	end
	return rock
end

-- Fossils -----------------------------------------------------------------------------------------

-- Builds a themed fossil dig at `o`; returns the primary part (the pit floor). Makes a "Skull" part.
function FantasyObjects.Fossil(m: Model, o: CFrame, rng: Random, th): BasePart
	local floor = block(m, "PitFloor", o * CFrame.new(0, 0.3, 0), Vector3.new(11, 0.6, 11), th.Dirt)
	-- a framed rim (wafer / sandbox / snow blocks) and spoil heaps outside it
	for k = 0, 3 do
		local side = o * CFrame.Angles(0, k * math.pi / 2, 0)
		block(m, "Rim", side * CFrame.new(0, 0.6, 6), Vector3.new(13, 1.2, 1), pick(th.Rim, k + 1))
	end
	for k = 1, 5 do
		local a = k / 5 * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local p = o * CFrame.new(math.cos(a) * 8.8, 0, math.sin(a) * 8.8) * CFrame.Angles(0, -a, 0)
		local s = rng:NextNumber(2, 3)
		block(m, "Spoil", p * CFrame.new(0, s * 0.25, 0), Vector3.new(s * 1.4, s * 0.5, s), th.Dirt2)
		block(m, "Spoil", p * CFrame.new(0, s * 0.5 + s * 0.18, 0), Vector3.new(s * 0.8, s * 0.36, s * 0.6), th.Dirt)
	end
	-- the fossil, built from blocks and half sunk into the pit floor
	local function bone(name: string, cf: CFrame, size: Vector3, col: Color3?, query: boolean?)
		return tag(block(m, name, cf, size, col or th.Bone, { CanCollide = false, CanQuery = query ~= false }), "FossilBone")
	end
	local skullCf = o * CFrame.new(-3.2, 1.05, 0.4) * CFrame.Angles(0, 0.4, 0)
	bone("Skull", skullCf, Vector3.new(1.8, 1.3, 2.8))
	bone("Snout", skullCf * CFrame.new(0, -0.15, -2), Vector3.new(1.2, 0.9, 1.4))
	bone("Jaw", skullCf * CFrame.new(0, -0.8, -0.9), Vector3.new(1.3, 0.35, 3.2), th.Bone2)
	for _, side in { -1, 1 } do
		bone("EyeSocket", skullCf * CFrame.new(side * 0.86, 0.2, -0.3), Vector3.new(0.12, 0.5, 0.5), RGB(46, 38, 30))
		for t = 1, 3 do
			bone("Tooth", skullCf * CFrame.new(side * 0.45, -0.6, -1.5 - t * 0.45), Vector3.new(0.18, 0.35, 0.18), RGB(252, 250, 244), false)
		end
	end
	-- spine with rib arches over it
	local prev = skullCf * CFrame.new(0, -0.3, 1.6)
	local bend = rng:NextNumber(-0.1, 0.1)
	for v = 1, 8 do
		local cf = prev * CFrame.Angles(0, bend, 0) * CFrame.new(0, 0, 0.8)
		local s = 0.8 - v * 0.035
		bone("Vertebra", cf, Vector3.new(s, s * 0.8, 0.6), if v % 2 == 0 then th.Bone else th.Bone2)
		if v >= 2 and v <= 6 then
			local w = 2.2 - math.abs(v - 4) * 0.25
			local hgt = 1.6 - math.abs(v - 4) * 0.2
			for _, side in { -1, 1 } do
				bone("Rib", cf * CFrame.new(side * w / 2, hgt / 2, 0), Vector3.new(0.3, hgt, 0.3))
			end
			bone("Rib", cf * CFrame.new(0, hgt, 0), Vector3.new(w + 0.3, 0.3, 0.3))
		end
		prev = cf
	end
	-- a big leg bone off to the side
	local femur = o * CFrame.new(2.4, 0.85, -2.6) * CFrame.Angles(0, 1.1, 0)
	bone("Femur", femur, Vector3.new(0.5, 0.5, 2.8))
	for _, z in { -1.5, 1.5 } do
		bone("Knuckle", femur * CFrame.new(0, 0, z), Vector3.new(0.85, 0.85, 0.85), th.Bone2)
	end
	-- stakes on the corners (candy canes / crayons / posts) with tape between them
	local corners = {}
	for k = 0, 3 do
		local a = k * math.pi / 2 + math.pi / 4
		local p = o * CFrame.new(math.cos(a) * 8, 0, math.sin(a) * 8)
		for b = 0, 3 do
			block(m, "Stake", p * CFrame.new(0, 0.4 + b * 0.8, 0), Vector3.new(0.5, 0.8, 0.5), pick(th.Stake, b + 1), { CanCollide = false })
		end
		if th.Name == "Candy" then
			-- the candy-cane hook
			block(m, "Stake", p * CFrame.new(0.35, 3.4, 0), Vector3.new(1.2, 0.45, 0.45), th.Stake[1], { CanCollide = false })
			block(m, "Stake", p * CFrame.new(0.75, 3.05, 0), Vector3.new(0.45, 0.6, 0.45), th.Stake[2], { CanCollide = false })
		elseif th.Name == "Toy" then
			-- the crayon tip
			block(m, "Stake", p * CFrame.new(0, 3.35, 0), Vector3.new(0.3, 0.5, 0.3), th.Stake[1], { CanCollide = false })
		else
			block(m, "StakeFlag", p * CFrame.new(0, 2.9, 0.35), Vector3.new(0.08, 0.5, 0.7), th.Tape, { Material = Enum.Material.SmoothPlastic, CanCollide = false })
		end
		table.insert(corners, (p * CFrame.new(0, 2.4, 0)).Position)
	end
	for k = 1, 4 do
		local a, b = corners[k], corners[k % 4 + 1]
		local mid = (a + b) / 2
		local look = CFrame.lookAt(mid, b)
		block(m, "Tape", look, Vector3.new(0.12, 0.3, (b - a).Magnitude), th.Tape, { Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false })
	end
	-- a bucket and a spade by the pit
	local bk = o * CFrame.new(-6, 0.6, -3.6) * CFrame.Angles(0, 0.4, 0)
	block(m, "Bucket", bk, Vector3.new(1.3, 1.2, 1.3), th.Bucket)
	block(m, "Bucket", bk * CFrame.new(0, 0.62, 0), Vector3.new(1.45, 0.12, 1.45), th.Bucket:Lerp(Color3.new(1, 1, 1), 0.3), { CanCollide = false })
	local sh = o * CFrame.new(6.2, 1.6, 3.6) * CFrame.Angles(0, 0.4, 0.12)
	block(m, "ShovelHandle", sh, Vector3.new(0.25, 3, 0.25), pick(th.Stake, 2), { CanCollide = false })
	block(m, "ShovelBlade", sh * CFrame.new(0, -1.9, 0), Vector3.new(0.9, 1, 0.15), pick(th.Rim, 1), { CanCollide = false })
	-- glint on the skull so you notice it from afar
	local skull = m:FindFirstChild("Skull") :: BasePart
	local att = Instance.new("Attachment")
	att.Parent = skull
	local e = Instance.new("ParticleEmitter")
	e.Name = "Sparkle"
	e.Texture = VfxTextures.Star
	e.Color = ColorSequence.new(RGB(255, 248, 220))
	e.LightEmission = 0.75
	e.Brightness = 3
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.6), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(1.6, 2.6)
	e.Speed = NumberRange.new(0.6, 1.6)
	e.SpreadAngle = Vector2.new(30, 30)
	e.EmissionDirection = Enum.NormalId.Top
	e.Rate = 2
	e.Parent = att
	return floor
end

-- Field logs --------------------------------------------------------------------------------------

-- A block recorder in the biome's colours; returns the body (primary part).
function FantasyObjects.Recorder(m: Model, cf: CFrame, th): BasePart
	local body = block(m, "Recorder", cf, Vector3.new(2.2, 1.2, 1.4), th.Recorder[1])
	block(m, "Stripe", cf * CFrame.new(0, 0.2, 0), Vector3.new(2.3, 0.3, 1.5), th.Recorder[2], { Material = Enum.Material.SmoothPlastic })
	block(m, "Antenna", cf * CFrame.new(0.8, 1.6, 0), Vector3.new(0.2, 2.2, 0.2), RGB(170, 174, 180), { Material = Enum.Material.SmoothPlastic })
	block(m, "AntennaTip", cf * CFrame.new(0.8, 2.75, 0), Vector3.new(0.4, 0.4, 0.4), th.Recorder[2])
	local led = block(m, "LED", cf * CFrame.new(-0.7, 0.75, 0), Vector3.new(0.4, 0.3, 0.4), RGB(255, 122, 26), { Material = Enum.Material.Neon, CanCollide = false })
	local l = Instance.new("PointLight")
	l.Color = RGB(255, 122, 26)
	l.Range = 8
	l.Brightness = 1.5
	l.Parent = led
	return body
end

-- Nests -------------------------------------------------------------------------------------------

-- A square nest (cookie / toy blocks / snow) with block eggs; returns the base (primary part).
-- Eggs are direct children tagged NestEgg, as ResourceService expects.
function FantasyObjects.Nest(m: Model, ground: Vector3, rng: Random, th, eggs: number): BasePart
	local base = block(m, "Base", CFrame.new(ground + Vector3.new(0, 0.3, 0)), Vector3.new(7, 0.6, 7), th.Nest[1])
	block(m, "Bed", CFrame.new(ground + Vector3.new(0, 0.7, 0)), Vector3.new(4.6, 0.2, 4.6), th.Nest[2], { CanCollide = false })
	-- a ring of blocks round the rim (gumdrops / toy blocks / ice)
	local i = 0
	for x = -3, 3, 1.5 do
		for _, z in { -3, 3 } do
			for _, swap in { false, true } do
				i += 1
				local px, pz = if swap then z else x, if swap then x else z
				local h = 0.9 + rng:NextNumber(0, 0.5)
				block(m, "Rim", CFrame.new(ground + Vector3.new(px, 0.6 + h / 2, pz)) * CFrame.Angles(0, rng:NextNumber(-0.2, 0.2), 0), Vector3.new(1.3, h, 1.3), pick(th.NestRim, i))
			end
		end
	end
	for e = 1, eggs do
		local a = e / eggs * math.pi * 2
		local egg = block(m, "Egg" .. e, CFrame.new(ground + Vector3.new(math.cos(a) * 1.3, 1.6, math.sin(a) * 1.3)) * CFrame.Angles(0, a, 0), Vector3.new(1.3, 1.7, 1.3), pick(th.Eggs, e), { Material = Enum.Material.SmoothPlastic })
		CollectionService:AddTag(egg, "NestEgg")
	end
	return base
end

return FantasyObjects
