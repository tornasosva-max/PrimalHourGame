-- MagmaProps (v133): the Magma Fields' props as studded blocks, in the restyled Magma palette
-- (charcoal-purple basalt, black obsidian, dark-red rock, glowing lava). They replace the old smooth
-- Flora ones (basalt prisms, glass shards, round vents). Every prop is a Model of a handful of blocks,
-- so the biome stays light on phones: no PointLights, the glow is Neon.
--   Basalt       a cluster of square basalt columns with worn caps
--   MagmaRock    a stepped boulder split by a glowing lava seam
--   Obsidian     a clump of stepped black spikes
--   Vent         a stepped smoking vent with a glowing mouth (smoke + sparks)
--   FireFlowers  little flowers with flame-orange petals and a glowing heart
--   Skull        an old dino skull of blocks, half sunk in the ash
-- Every builder is (parent, ground, rng) like the Flora ones, ground = the top of the ground blocks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VfxTextures = require(ReplicatedStorage.Shared.Config.VfxTextures)
local VfxEmitters = require(ReplicatedStorage.Shared.Modules.VfxEmitters)
local Kit = require(script.Parent.Parent.Kit)
local VoxelKit = require(script.Parent.VoxelKit)

local RGB = Color3.fromRGB
local NEON = Enum.Material.Neon

local MagmaProps = {}

local BASALT = { RGB(58, 50, 62), RGB(66, 57, 70), RGB(50, 43, 55) }
local BASALT_TOP = RGB(94, 84, 98)
local OBSIDIAN = { RGB(40, 32, 48), RGB(54, 42, 68) }
local RED = { RGB(104, 46, 42), RGB(124, 58, 46) }
local LAVA = RGB(255, 122, 30)
local LAVA_HOT = RGB(255, 196, 80)
local BONE = { RGB(236, 226, 208), RGB(214, 202, 182) }

local function yawed(ground: Vector3, rng: Random): CFrame
	return CFrame.new(ground) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
end

function MagmaProps.Basalt(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("BasaltColumns", parent)
	local k = VoxelKit.new(m)
	local base = yawed(ground, rng)
	local W = 2.5
	local used = {}
	for i = 1, rng:NextInteger(4, 7) do
		local gx, gz = 0, 0
		if i > 1 then
			for _ = 1, 10 do
				gx, gz = rng:NextInteger(-2, 2), rng:NextInteger(-1, 1)
				if not used[gx * 10 + gz] then
					break
				end
			end
		end
		if not used[gx * 10 + gz] then
			used[gx * 10 + gz] = true
			local h = if i == 1 then rng:NextInteger(10, 14) else rng:NextInteger(3, 10)
			k:Block(Vector3.new(W, h - 1, W), base * CFrame.new(gx * W, (h - 1) / 2 - 0.5, gz * W), BASALT[i % #BASALT + 1], { name = "Column" })
			k:Block(Vector3.new(W, 1, W), base * CFrame.new(gx * W, h - 1, gz * W), BASALT_TOP, { name = "Cap" })
		end
	end
	return m
end

function MagmaProps.MagmaRock(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("MagmaRock", parent)
	local k = VoxelKit.new(m)
	local base = yawed(ground, rng)
	local s = rng:NextNumber(3.5, 6)
	local w, d, h = math.round(s * 1.3), math.round(s), math.round(s * 0.6) + 1
	local rock = if rng:NextNumber() < 0.5 then RED else BASALT
	k:Block(Vector3.new(w, h, d), base * CFrame.new(0, h / 2 - 0.5, 0), rock[1], { name = "Rock" })
	local w2, d2, h2 = math.max(2, w - 2), math.max(2, d - 1), math.max(1, math.round(h * 0.6))
	k:Block(Vector3.new(w2, h2, d2), base * CFrame.new(rng:NextNumber(-0.6, 0.6), h - 0.5 + h2 / 2, rng:NextNumber(-0.4, 0.4)), rock[2], { name = "Rock" })
	-- the glowing seam: a band of lava right across the rock, a hair proud of its faces
	local sx = rng:NextNumber(-w * 0.22, w * 0.22)
	k:Block(Vector3.new(0.7, h + 0.1, d + 0.2), base * CFrame.new(sx, h / 2 - 0.45, 0), LAVA, { studs = false, mat = NEON, deco = true, name = "Seam" })
	k:Block(Vector3.new(w * 0.4, 0.3, 0.6), base * CFrame.new(sx + w * 0.2, h - 0.38, d * 0.15), LAVA_HOT, { studs = false, mat = NEON, deco = true, name = "Seam" })
	return m
end

function MagmaProps.Obsidian(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("ObsidianSpikes", parent)
	local k = VoxelKit.new(m)
	local STEPS = { { 1, 0.5 }, { 0.66, 0.32 }, { 0.36, 0.18 } } -- width, share of the height
	for i = 1, rng:NextInteger(3, 5) do
		local h = rng:NextNumber(4, 10)
		local w = rng:NextNumber(1.4, 2.3)
		local cf = CFrame.new(ground + Vector3.new(rng:NextNumber(-3, 3), -0.6, rng:NextNumber(-3, 3)))
			* CFrame.Angles(rng:NextNumber(-0.2, 0.2), rng:NextNumber(0, 6.28), rng:NextNumber(-0.2, 0.2))
		local y = 0
		for sIdx, st in STEPS do
			local sh, sw = h * st[2], w * st[1]
			k:Block(Vector3.new(sw, sh, sw), cf * CFrame.new(0, y + sh / 2, 0), OBSIDIAN[(i + sIdx) % 2 + 1], { refl = 0.12, name = "Shard" })
			y += sh
		end
	end
	return m
end

function MagmaProps.Vent(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("LavaVent", parent)
	local k = VoxelKit.new(m)
	local base = yawed(ground, rng)
	k:Block(Vector3.new(7, 1.5, 7), base * CFrame.new(0, 0.25, 0), BASALT[1], { name = "Rim" })
	k:Block(Vector3.new(5, 1.5, 5), base * CFrame.new(0, 1.75, 0), BASALT[3], { name = "Rim" })
	-- the mouth: a ring of four blocks round a glowing hole
	local top = 2.5
	for _, s in { -1, 1 } do
		k:Block(Vector3.new(3.6, 1.2, 1), base * CFrame.new(0, top + 0.6, s * 1.3), RED[1], { name = "Rim" })
		k:Block(Vector3.new(1, 1.2, 1.6), base * CFrame.new(s * 1.3, top + 0.6, 0), RED[2], { name = "Rim" })
	end
	local core = k:Block(Vector3.new(1.6, 0.4, 1.6), base * CFrame.new(0, top + 0.6, 0), LAVA_HOT, { studs = false, mat = NEON, deco = true, name = "Core" })
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Texture = VfxTextures.Smoke
	smoke.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	smoke.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	smoke.Color = ColorSequence.new(Color3.fromRGB(120, 108, 116), Color3.fromRGB(66, 60, 68))
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 7) })
	smoke.Lifetime = NumberRange.new(3, 5)
	smoke.Rate = 2.5
	smoke.Speed = NumberRange.new(4, 7)
	smoke.SpreadAngle = Vector2.new(12, 12)
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-20, 20)
	smoke.LightInfluence = 0.6
	smoke.Parent = core
	VfxEmitters.Embers(core, 1, LAVA, { Rate = 0.5 }) -- sparks spat out of the hole
	return m
end

function MagmaProps.FireFlowers(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("FireFlowers", parent)
	local k = VoxelKit.new(m)
	local petals = { RGB(255, 112, 40), RGB(255, 74, 64), RGB(255, 150, 40) }
	for i = 1, rng:NextInteger(3, 6) do
		local h = rng:NextNumber(1.2, 2.6)
		local cf = CFrame.new(ground + Vector3.new(rng:NextNumber(-2.2, 2.2), 0, rng:NextNumber(-2.2, 2.2))) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
		k:Block(Vector3.new(0.3, h, 0.3), cf * CFrame.new(0, h / 2 - 0.2, 0), RGB(84, 70, 60), { deco = true, studs = false, name = "Stem" })
		k:Block(Vector3.new(0.8, 0.25, 0.2), cf * CFrame.new(0.55, h * 0.4, 0), RGB(96, 120, 64), { deco = true, studs = false, name = "Leaf" })
		k:Block(Vector3.new(1.3, 0.4, 1.3), cf * CFrame.new(0, h, 0), petals[i % #petals + 1], { deco = true, name = "Petals" })
		k:Block(Vector3.new(0.6, 0.3, 0.6), cf * CFrame.new(0, h + 0.3, 0), LAVA_HOT, { deco = true, studs = false, mat = NEON, name = "Heart" })
	end
	return m
end

function MagmaProps.Skull(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("DinoSkull", parent)
	local k = VoxelKit.new(m)
	local s = rng:NextNumber(0.9, 1.4)
	local base = yawed(ground, rng) * CFrame.Angles(0, 0, rng:NextNumber(-0.12, 0.12)) * CFrame.new(0, 0.4, 0)
	local function b(size: Vector3, at: Vector3, col: Color3, opts: any?)
		return k:Block(size * s, base * CFrame.new(at * s), col, opts)
	end
	b(Vector3.new(3.2, 2.2, 2.8), Vector3.new(0, 0.7, 0), BONE[1], { name = "Skull" }) -- the cranium
	b(Vector3.new(2.6, 1.4, 2.2), Vector3.new(0, 0.3, -2.4), BONE[2], { name = "Snout" })
	b(Vector3.new(2.2, 0.5, 1.6), Vector3.new(0, -0.35, -2.9), BONE[1], { name = "Jaw" })
	-- dark eye holes, a little proud of the face
	for _, x in { -0.9, 0.9 } do
		b(Vector3.new(0.7, 0.7, 0.2), Vector3.new(x, 1.0, -1.45), RGB(40, 32, 44), { studs = false, name = "Eye" })
		b(Vector3.new(0.4, 1.4, 0.4), Vector3.new(x * 1.2, 2.2, 0.4), BONE[2], { name = "Horn" })
		b(Vector3.new(0.3, 0.6, 0.3), Vector3.new(x * 1.25, 3.1, 0.4), BONE[1], { name = "Horn" })
	end
	-- two fangs at the front of the snout
	for _, x in { -0.8, 0.8 } do
		b(Vector3.new(0.35, 0.6, 0.35), Vector3.new(x, 0.2, -3.6), RGB(250, 246, 236), { deco = true, studs = false, name = "Tooth" })
	end
	return m
end

return MagmaProps
