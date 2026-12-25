-- RunProps (v171): the hand-made models of a survival run, all our own studded blocks: the camp with its
-- campfire, workbench and grinder; the six raid landmarks; amber, scrap, berry
-- bushes and chests. Everything is built from code, so a run can put it anywhere on its random map.
-- Front of every model = -Z (towards the camp for the landmarks). Origin = ground level in the middle.

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.Game)
local BlockKit = require(Shared.Modules.BlockKit)
local Config = require(Shared.Config.Survival)
local VoxelKit = require(script.Parent.Parent.Voxel.VoxelKit)
local PropKit = require(script.Parent.Parent.Voxel.PropKit)

local RunProps = {}

local RGB = Color3.fromRGB
local NEON, SMOOTH, GLASS = Enum.Material.Neon, Enum.Material.SmoothPlastic, Enum.Material.Glass
local Shade = BlockKit.Shade
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles

local C = {
	Ink = RGB(24, 22, 40), Steel = RGB(116, 124, 140), SteelDark = RGB(70, 76, 94), Rust = RGB(168, 92, 52),
	Wood = RGB(158, 106, 62), WoodDark = RGB(116, 74, 42), WoodLight = RGB(196, 146, 90),
	Amber = RGB(240, 128, 18), AmberDark = RGB(206, 92, 10), AmberTip = RGB(255, 172, 44), Gold = RGB(250, 184, 48), GoldDark = RGB(200, 130, 26),
	Bone = RGB(238, 226, 196), BoneDark = RGB(204, 188, 150),
	Stone = RGB(142, 132, 114), StoneDark = RGB(108, 100, 88), StoneLight = RGB(172, 160, 138), Moss = RGB(92, 142, 64),
	Dirt = RGB(120, 86, 58), Scorch = RGB(62, 52, 46), Red = RGB(222, 62, 52), Orange = RGB(244, 122, 38),
	White = RGB(236, 238, 242), Blue = RGB(52, 134, 226), Navy = RGB(38, 46, 100), Teal = RGB(40, 172, 166),
	Purple = RGB(146, 78, 226), Goo = RGB(120, 255, 90), DNA = RGB(214, 96, 255), Yellow = RGB(255, 210, 60), Green = RGB(76, 176, 70),
}
RunProps.Colors = C

-- A pen draws blocks in the model's own space --------------------------------------------------------------

local Pen = {}
Pen.__index = Pen

local function pen(parent: Instance?, name: string, origin: CFrame): any
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return setmetatable({ Model = m, O = origin, Kit = VoxelKit.new(m, 1) }, Pen)
end

-- v178: no toy blocks any more: every colour gets the material it stands for (planks, metal, rust, stone, brick ...)
local M = Enum.Material
local function matFor(col: Color3, size: Vector3): Enum.Material
	local h, s, v = col:ToHSV()
	local deg = h * 360
	local big = math.max(size.X, size.Y, size.Z)
	if v < 0.2 then
		return M.Metal
	elseif s < 0.22 then -- greys: warm = stone, cool = metal, very light = painted wall
		if v > 0.85 then
			return if big > 6 then M.Concrete else M.SmoothPlastic
		elseif deg > 20 and deg < 75 then
			return if big > 5 then M.Slate else M.Rock
		end
		return if big > 9 and math.min(size.X, size.Y, size.Z) > 0.9 then M.Concrete else M.DiamondPlate
	elseif deg < 24 and deg > 8 and s > 0.6 and v < 0.78 then
		return M.CorrodedMetal
	elseif deg >= 12 and deg < 44 and s < 0.72 and v < 0.86 then
		return if big > 5 and math.min(size.X, size.Y, size.Z) < 3 then M.WoodPlanks else M.Wood
	elseif deg >= 70 and deg < 150 and s > 0.3 then
		return M.LeafyGrass
	elseif (deg <= 8 or deg > 350) and s > 0.45 and v < 0.72 then
		return if big > 5 then M.Brick else M.Wood
	end
	return M.SmoothPlastic
end
RunProps.MatFor = matFor

function Pen:At(size: Vector3, cf: CFrame, col: Color3, o: any?): BasePart
	local q = table.clone(o or {})
	q.studs = false
	q.mat = q.mat or matFor(col, size)
	return self.Kit:Block(size, self.O * cf, col, q)
end

-- round things (v178): an egg of any shape, a pipe between two points, a pipe with round ends
function Pen:Ball(size: Vector3, cf: CFrame, col: Color3, o: any?): BasePart
	local q = table.clone(o or { deco = true })
	q.mat = q.mat or M.SmoothPlastic
	local p = self:At(size, cf, col, q)
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
	return p
end

function Pen:Pipe(a: Vector3, b: Vector3, d: number, col: Color3, o: any?): BasePart
	local q = table.clone(o or { deco = true })
	local up = if math.abs((b - a).Unit.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
	local p = self:At(V((b - a).Magnitude, d, d), CFrame.lookAt((a + b) / 2, b, up) * ANG(0, math.pi / 2, 0), col, q) :: Part
	p.Shape = Enum.PartType.Cylinder
	return p
end

function Pen:Limb(a: Vector3, b: Vector3, d: number, col: Color3, o: any?): BasePart
	self:Ball(V(d, d, d), CF(a), col, o)
	self:Ball(V(d, d, d), CF(b), col, o)
	return self:Pipe(a, b, d, col, o or { deco = true, mat = M.SmoothPlastic })
end

function Pen:Box(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number, col: Color3, o: any?): BasePart
	return self:At(V(x1 - x0, y1 - y0, z1 - z0), CF((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), col, o)
end

function Pen:Glow(size: Vector3, cf: CFrame, col: Color3): BasePart
	return self:At(size, cf, col, { deco = true, studs = false, mat = NEON, name = "Glow" })
end

-- small trim: no collision
function Pen:Trim(size: Vector3, cf: CFrame, col: Color3): BasePart
	return self:At(size, cf, col, { deco = true, studs = false, name = "Trim" })
end

-- an upright round barrel / tank / chimney
function Pen:Drum(x: number, y0: number, z: number, d: number, h: number, col: Color3, o: any?): BasePart
	local p = self:At(V(h, d, d), CF(x, y0 + h / 2, z) * ANG(0, 0, math.pi / 2), col, o) :: Part
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- a round log, bar or pole you can bump into
function Pen:Log(a: Vector3, b: Vector3, d: number, col: Color3, mat: Enum.Material?): BasePart
	return self:Pipe(a, b, d, col, { mat = mat or M.Wood })
end

-- a bar between two points
function Pen:Bar(a: Vector3, b: Vector3, w: number, col: Color3, o: any?): BasePart
	return self:At(V(w, w, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b, if math.abs((b - a).Unit.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis), col, o)
end

function Pen:Light(part: BasePart, col: Color3, range: number, brightness: number): PointLight
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = col, range, brightness, false
	l.Parent = part
	return l
end

function Pen:Sign(part: BasePart, face: Enum.NormalId, text: string, col: Color3, pps: number?): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Sign"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pps or 30
	gui.LightInfluence = 0.55
	gui.MaxDistance = 260
	gui.Parent = part
	local l = Instance.new("TextLabel")
	l.Name = "Text"
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(0.84, 0.62) -- (v177: painted letters on a plate: smaller, no fat outline)
	l.Position = UDim2.fromScale(0.08, 0.19)
	l.FontFace = GameConfig.Theme.Title
	l.TextScaled = true
	l.TextColor3 = col
	l.Text = text
	l.Parent = gui
	return l
end

local PUFF, GLOWTEX = "rbxassetid://107350729267778", "rbxassetid://112884307594948"
local function emitter(part: BasePart, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = part
	return e
end

-- tongues of fire: soft glowing eggs with licking flames round them
local function lick(core: BasePart, s: number)
	emitter(core, {
		Name = "Licks", Texture = GLOWTEX, LightEmission = 1, LightInfluence = 0, Rate = 26, Lifetime = NumberRange.new(0.35, 0.7),
		Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, RGB(255, 226, 130)), ColorSequenceKeypoint.new(0.4, RGB(255, 140, 40)), ColorSequenceKeypoint.new(1, RGB(170, 30, 10)) }),
		Speed = NumberRange.new(4 * s, 8 * s), SpreadAngle = Vector2.new(9, 9), EmissionDirection = Enum.NormalId.Top, Squash = NumberSequence.new(1.1, 2),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.7 * s), NumberSequenceKeypoint.new(1, 0.2 * s) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }),
	})
end
local function egg(p: BasePart): BasePart
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
	return p
end

function Pen:Fire(x: number, y: number, z: number, s: number, smoke: boolean?): BasePart
	local core = egg(self:Glow(V(0.8, 1.5, 0.8) * s, CF(x, y + 0.6 * s, z), C.Orange))
	core.Transparency = 0.55
	core.Name = "Fire"
	egg(self:Glow(V(0.4, 0.9, 0.4) * s, CF(x, y + 0.45 * s, z), C.Yellow)).Transparency = 0.35
	lick(core, s)
	emitter(core, {
		Name = "Sparks", Texture = GLOWTEX, Color = ColorSequence.new(C.Yellow, C.Red), LightEmission = 1, Rate = 9, Lifetime = NumberRange.new(0.5, 1),
		Speed = NumberRange.new(4 * s, 7 * s), SpreadAngle = Vector2.new(14, 14), Size = NumberSequence.new(1.1 * s, 0), EmissionDirection = Enum.NormalId.Top,
	})
	if smoke then
		emitter(core, {
			Name = "Smoke", Texture = PUFF, Color = ColorSequence.new(RGB(70, 66, 74), RGB(120, 118, 126)), Rate = 4, Lifetime = NumberRange.new(4, 6),
			Speed = NumberRange.new(7, 10), SpreadAngle = Vector2.new(9, 9), EmissionDirection = Enum.NormalId.Top, RotSpeed = NumberRange.new(-20, 20),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2 * s), NumberSequenceKeypoint.new(1, 8 * s) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }),
		})
	end
	return core
end

-- only smoke (chimneys)
function Pen:Smoke(cf: CFrame, s: number)
	local at = self:At(V(1, 1, 1), cf, C.Ink, { deco = true, studs = false, transp = 1, name = "SmokeAt" })
	at.Transparency = 1
	emitter(at, {
		Name = "Smoke", Texture = PUFF, Color = ColorSequence.new(RGB(70, 66, 74), RGB(120, 118, 126)), Rate = 3, Lifetime = NumberRange.new(4, 6),
		Speed = NumberRange.new(7, 10), SpreadAngle = Vector2.new(9, 9), EmissionDirection = Enum.NormalId.Top, RotSpeed = NumberRange.new(-20, 20),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2 * s), NumberSequenceKeypoint.new(1, 8 * s) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }),
	})
end

function Pen:Torch(x: number, z: number, h: number)
	self:Log(V(x, 0, z), V(x, h - 0.6, z), 0.6, C.WoodDark)
	self:Pipe(V(x, h - 1, z), V(x, h, z), 1.15, C.SteelDark, { deco = true, mat = M.Metal })
	self:Pipe(V(x, h - 0.2, z), V(x, h, z), 1.35, C.Ink, { deco = true, mat = M.Metal })
	local f = self:Fire(x, h, z, 0.7)
	self:Light(f, C.Orange, 17, 0.9)
end

-- a boulder: lumps of rock with moss on top
function Pen:Boulder(x: number, z: number, w: number, h: number, yaw: number, col: Color3?)
	local base = col or C.Stone
	local r = CF(x, 0, z) * ANG(0, yaw, 0)
	local rock = { mat = M.Slate }
	self:Ball(V(w * 1.1, h * 1.1, w), r * CF(0, h * 0.3, 0) * ANG(0.1, 0, 0.12), base, rock)
	self:Ball(V(w * 0.8, h * 0.8, w * 0.8), r * CF(w * 0.36, h * 0.2, w * 0.2) * ANG(0, 0.6, 0.2), Shade(base, 0.86), rock)
	self:Ball(V(w * 0.6, h * 0.5, w * 0.66), r * CF(-w * 0.42, h * 0.12, -w * 0.12) * ANG(0, 0.3, -0.2), Shade(base, 1.08), rock)
	self:Ball(V(w * 0.86, h * 0.66, w * 0.78), r * CF(-w * 0.04, h * 0.56, 0) * ANG(0.1, 0, 0.14), C.Moss, { deco = true, mat = M.Grass })
end

function Pen:Crate(x: number, y: number, z: number, s: number, yaw: number, col: Color3?)
	local r = CF(x, y + s / 2, z) * ANG(0, yaw, 0)
	local base = col or C.Wood
	self:At(V(s, s, s), r, base)
	for _, sx in { -1, 1 } do
		self:Trim(V(s * 0.16, s + 0.12, s + 0.12), r * CF(sx * s * 0.45, 0, 0), Shade(base, 0.72))
	end
	self:Trim(V(s + 0.06, s * 0.16, s + 0.18), r, Shade(base, 0.72))
end

RunProps.Pen = pen

-- Chests ---------------------------------------------------------------------------------------------------

-- kind "Raid" (the big prize of a landmark), or what it is made of: "Wood", "Iron", "Gold" (cursed, v178).
-- A real chest: planks, bands with nails, a round lid, handles, and a heap of treasure inside that you see when it opens.
-- The lid is its own model "Lid" that the client swings open; "Lock" falls off.
local CHESTS = {
	Raid = { 1.5, RGB(104, 58, 136), C.Gold, RGB(190, 110, 255) }, Wood = { 1, RGB(140, 92, 54), RGB(92, 96, 108), C.Yellow },
	Iron = { 1.14, RGB(84, 104, 128), RGB(176, 184, 198), RGB(120, 210, 255) }, Gold = { 1.3, RGB(120, 34, 42), C.Gold, RGB(255, 60, 70) },
}
function RunProps.Chest(parent: Instance, cf: CFrame, kind: string): Model
	local look = CHESTS[kind]
	local s = look[1]
	local p = pen(parent, kind .. "Chest", cf)
	local body, trim, shine = look[2], look[3], look[4]
	local wood = { studs = false, mat = if kind == "Iron" then M.DiamondPlate else M.WoodPlanks }
	local metal = { studs = false, deco = true, mat = if kind == "Gold" or kind == "Raid" then M.Foil else M.Metal }
	local dark = { studs = false, deco = true, mat = M.Wood }
	-- box: four walls and a floor, so it is really hollow
	local base = p:Box(-1.7 * s, 0.18 * s, -1.1 * s, 1.7 * s, 0.5 * s, 1.1 * s, body, wood)
	p:Box(-1.7 * s, 0.5 * s, -1.1 * s, 1.7 * s, 1.5 * s, -0.9 * s, body, wood)
	p:Box(-1.7 * s, 0.5 * s, 0.9 * s, 1.7 * s, 1.5 * s, 1.1 * s, body, wood)
	for _, q in { -1, 1 } do
		p:At(V(0.2 * s, s, 1.8 * s), CF(q * 1.6 * s, s, 0), body, wood)
		-- feet, bands with nails, a handle
		for _, z in { -0.85, 0.85 } do
			p:At(V(0.5 * s, 0.22 * s, 0.5 * s), CF(q * 1.45 * s, 0.11 * s, z * s), Shade(trim, 0.7), metal)
		end
		p:At(V(0.34 * s, 1.36 * s, 0.1), CF(q * 1.1 * s, 0.86 * s, -1.13 * s), trim, metal)
		p:At(V(0.34 * s, 1.36 * s, 0.1), CF(q * 1.1 * s, 0.86 * s, 1.13 * s), trim, metal)
		p:At(V(0.1, 1.36 * s, 0.34 * s), CF(q * 1.73 * s, 0.86 * s, -0.8 * s), trim, metal)
		p:At(V(0.1, 1.36 * s, 0.34 * s), CF(q * 1.73 * s, 0.86 * s, 0.8 * s), trim, metal)
		for _, y in { 0.4, 0.86, 1.32 } do
			p:Ball(V(0.14, 0.14, 0.1) * s, CF(q * 1.1 * s, y * s, -1.19 * s), Shade(trim, 1.2), metal)
		end
		p:Pipe(V(q * 1.88 * s, 0.9 * s, -0.36 * s), V(q * 1.88 * s, 0.9 * s, 0.36 * s), 0.14 * s, Shade(trim, 0.8), metal)
	end
	p:At(V(3.5 * s, 0.2 * s, 0.1), CF(0, 1.4 * s, -1.13 * s), trim, metal)
	p:At(V(3.5 * s, 0.2 * s, 0.1), CF(0, 0.3 * s, -1.13 * s), trim, metal)
	-- treasure
	local inside = p:At(V(3 * s, 0.4 * s, 1.7 * s), CF(0, 0.96 * s, 0), shine, { studs = false, deco = true, mat = NEON, name = "Treasure" })
	for k = 1, 7 do
		local a = k * 2.4
		p:Ball(V(0.6, 0.5, 0.6) * s, CF(math.cos(a) * 0.95 * s, 1.18 * s, math.sin(a) * 0.45 * s), if k % 3 == 0 then shine else C.Gold, { studs = false, deco = true, mat = M.Foil, name = "Coin" })
	end
	-- a round lid
	local lid = Instance.new("Model")
	lid.Name = "Lid"
	lid.Parent = p.Model
	local lo = { studs = false, parent = lid, mat = wood.mat }
	local lm = { studs = false, deco = true, parent = lid, mat = metal.mat }
	local first = p:Box(-1.72 * s, 1.52 * s, -1.12 * s, 1.72 * s, 1.72 * s, 1.12 * s, Shade(body, 0.86), lo)
	for k = 0, 6 do -- seven planks in an arch
		local a = math.pi * (k + 0.5) / 7
		p:At(V(3.4 * s, 0.18 * s, 0.54 * s), CF(0, 1.68 * s + math.sin(a) * 0.86 * s, -math.cos(a) * 1.04 * s) * ANG(a - math.pi / 2, 0, 0), if k % 2 == 0 then body else Shade(body, 0.9), lo)
	end
	for _, x in { -1.6, 1.6 } do
		p:At(V(0.16 * s, 0.62 * s, 1.9 * s), CF(x * s, 1.98 * s, 0), Shade(body, 0.8), lo)
		p:At(V(0.16 * s, 0.3 * s, 1.1 * s), CF(x * s, 2.36 * s, 0), Shade(body, 0.8), lo)
	end
	for _, x in { -1.1, 1.1 } do
		for k = 0, 6 do
			local a = math.pi * (k + 0.5) / 7
			p:At(V(0.36 * s, 0.1 * s, 0.56 * s), CF(x * s, 1.7 * s + math.sin(a) * 0.95 * s, -math.cos(a) * 1.13 * s) * ANG(a - math.pi / 2, 0, 0), trim, lm)
		end
	end
	p:At(V(3.52 * s, 0.18 * s, 0.1), CF(0, 1.62 * s, -1.16 * s), trim, lm)
	p:At(V(0.8 * s, 0.86 * s, 0.24), CF(0, 1.5 * s, -1.24 * s), Shade(trim, 0.86), { studs = false, deco = true, parent = lid, name = "Lock", mat = metal.mat })
	p:Ball(V(0.26, 0.26, 0.12) * s, CF(0, 1.56 * s, -1.38 * s), C.Ink, { studs = false, deco = true, parent = lid })
	p:At(V(0.12, 0.3, 0.1) * s, CF(0, 1.38 * s, -1.38 * s), C.Ink, { studs = false, deco = true, parent = lid })
	if kind == "Gold" or kind == "Raid" then -- a horned skull on the front; the cursed one has red eyes
		local bone = { studs = false, deco = true, parent = lid, mat = M.SmoothPlastic }
		p:Ball(V(0.9, 0.8, 0.5) * s, CF(0, 2.24 * s, -1.02 * s), C.Bone, bone)
		p:Ball(V(0.5, 0.44, 0.46) * s, CF(0, 1.96 * s, -1.2 * s), C.Bone, bone)
		for _, q in { -1, 1 } do
			p:Ball(V(0.24, 0.24, 0.14) * s, CF(q * 0.21 * s, 2.26 * s, -1.25 * s), shine, { studs = false, deco = true, parent = lid, mat = NEON })
			p:Limb(V(q * 0.36 * s, 2.5 * s, -0.96 * s), V(q * 0.74 * s, 2.84 * s, -0.92 * s), 0.17 * s, C.BoneDark, bone)
			p:Limb(V(q * 0.74 * s, 2.84 * s, -0.92 * s), V(q * 0.7 * s, 3.2 * s, -1 * s), 0.12 * s, C.BoneDark, bone)
		end
	end
	if kind == "Gold" then -- chains round it until the curse is broken
		local chain = Instance.new("Model")
		chain.Name = "Chains"
		chain.Parent = p.Model
		for _, x in { -0.62, 0.62 } do
			for k = 0, 9 do
				local a = math.pi * k / 9
				p:At(V(0.13, 0.13, 0.36) * s, CF(x * s, 1.4 * s + math.sin(a) * 1.42 * s, -math.cos(a) * 1.42 * s) * ANG(a - math.pi / 2, 0, if k % 2 == 0 then 0.8 else 0), RGB(56, 50, 62), { studs = false, deco = true, parent = chain, mat = M.Metal })
			end
		end
	end
	-- the hinge is at the back edge
	lid.PrimaryPart = first
	first.PivotOffset = first.CFrame:ToObjectSpace(cf * CF(0, 1.56 * s, 1.15 * s))
	p.Model.PrimaryPart = base
	if kind ~= "Wood" then
		p:Light(inside, shine, 12, 1)
	end
	BlockKit.Ink(p.Model)
	return p.Model
end

-- a dark totem (v178): a crooked stone with a skull, violet runes and horns. It eats the fire; smash it
function RunProps.Totem(parent: Instance, cf: CFrame): Model
	local p = pen(parent, "Totem", cf)
	local stone, dark, violet = RGB(74, 66, 96), RGB(48, 42, 66), RGB(154, 92, 255)
	local rock = { studs = false, mat = M.Slate }
	local deco = { studs = false, deco = true, mat = M.Slate }
	local glow = { studs = false, deco = true, mat = NEON, name = "Rune" }
	local bone = { studs = false, deco = true, mat = M.SmoothPlastic }
	for k = 0, 4 do -- broken ground round the foot
		local a = k * 1.26
		p:At(V(1.5, 0.7, 1.1), CF(math.cos(a) * 1.7, 0.16, math.sin(a) * 1.7) * ANG(0.3, a, 0.2), if k % 2 == 0 then stone else dark, deco)
	end
	local base = p:At(V(2.6, 1.4, 2.4), CF(0, 0.7, 0), dark, rock)
	base.Name = "Body"
	p:At(V(2, 2.4, 1.8), CF(0.06, 2.4, 0) * ANG(0, 0.1, 0.05), stone, rock)
	p:At(V(1.7, 2, 1.6), CF(-0.06, 4.4, 0) * ANG(0, -0.12, -0.05), stone, rock)
	p:At(V(2.1, 0.3, 1.9), CF(0, 3.5, 0) * ANG(0, 0.05, 0.03), dark, deco)
	for _, s in { -1, 1 } do
		p:At(V(0.14, 1.3, 0.12), CF(s * 0.5, 2.3, -0.96), violet, glow)
		p:At(V(0.5, 0.14, 0.12), CF(s * 0.28, 2.9, -0.96), violet, glow)
		p:At(V(0.4, 0.14, 0.12), CF(s * 0.32, 1.7, -0.96), violet, glow)
		p:At(V(0.12, 0.9, 0.14), CF(s * 1.06, 2.4, 0.2), violet, glow)
		-- horns with burning tips
		p:Limb(V(s * 0.6, 5.7, 0), V(s * 1.5, 6.5, 0.1), 0.34, RGB(106, 90, 128), bone)
		p:Limb(V(s * 1.5, 6.5, 0.1), V(s * 1.7, 7.5, -0.1), 0.24, RGB(106, 90, 128), bone)
		p:Limb(V(s * 1.1, 6.15, 0), V(s * 1.9, 6.3, -0.5), 0.2, RGB(106, 90, 128), bone)
		p:Ball(V(0.24, 0.5, 0.24), CF(s * 1.72, 7.75, -0.14), RGB(255, 51, 64), glow)
		p:Ball(V(0.46, 0.5, 0.2), CF(s * 0.36, 5.1, -0.92), C.Ink, bone)
		p:Ball(V(0.24, 0.26, 0.2), CF(s * 0.36, 5.1, -1.02), RGB(255, 43, 54), glow)
	end
	p:Ball(V(1.7, 1.6, 1.3), CF(0, 5.2, -0.36), C.Bone, bone) -- the skull
	p:Ball(V(0.9, 0.9, 1), CF(0, 4.6, -0.72), C.Bone, bone)
	p:At(V(0.9, 0.12, 0.1), CF(0, 4.4, -1.2), C.Ink, bone)
	p:At(V(0.34, 1.7, 0.1), CF(0.62, 3.1, -1) * ANG(0, 0, 0.1), RGB(184, 50, 63), { studs = false, deco = true, mat = M.Fabric })
	local core = p:At(V(1, 0.5, 1), CF(0, 6.1, 0), violet, glow)
	p:Light(core, violet, 12, 0.8)
	p.Model.PrimaryPart = base
	BlockKit.Ink(p.Model)
	return p.Model
end

-- the grinder (v178: a real old scrap machine): wood and scrap go in at the top, bolts come out at the front
function RunProps.Grinder(parent: Instance, cf: CFrame): Model
	local p = pen(parent, "Grinder", cf)
	local paint, dark, rust = RGB(74, 98, 78), RGB(52, 56, 62), RGB(142, 82, 50)
	local steel = { mat = M.Metal }
	local worn = { mat = M.CorrodedMetal }
	local deco = { deco = true, mat = M.Metal }
	local base = p:Box(-3.5, 0, -2.7, 3.5, 0.7, 2.7, RGB(120, 116, 108), { mat = M.Concrete })
	p:Box(-2.7, 0.7, -1.9, 2.7, 4.2, 1.9, paint, steel)
	for _, x in { -2.75, 2.75 } do -- a frame out of beams, with bolts
		for _, z in { -1.95, 1.95 } do
			p:Box(x - 0.28, 0.7, z - 0.28, x + 0.28, 5, z + 0.28, dark, steel)
			for _, y in { 1.2, 4 } do
				p:Ball(V(0.3, 0.3, 0.2), CF(x, y, z + (if z < 0 then -0.3 else 0.3)), C.Steel, deco)
			end
		end
	end
	p:Trim(V(5.9, 0.5, 4.3), CF(0, 4.3, 0), dark)
	p:At(V(3.6, 1.3, 0.12), CF(0, 3.35, -1.96), Shade(paint, 0.8), deco)
	for k = 0, 5 do -- warning stripes over the chute
		p:At(V(0.34, 0.6, 0.06), CF(-1.5 + k * 0.6, 4.35, -2.2) * ANG(0, 0, 0.5), if k % 2 == 0 then RGB(212, 170, 60) else C.Ink, { deco = true, mat = M.SmoothPlastic })
	end
	-- the funnel: four sheets that lean out, with a rim
	for _, k in { { 0, -2.5, 0.45, 0 }, { 0, 2.5, -0.45, 0 }, { -3.1, 0, 0, 0.45 }, { 3.1, 0, 0, -0.45 } } do
		local wide = k[1] == 0
		p:At(if wide then V(7.2, 2.4, 0.3) else V(0.3, 2.4, 5.4), CF(k[1], 5.9, k[2]) * ANG(-k[3], 0, k[4]), if wide then rust else Shade(rust, 0.86), worn)
	end
	for _, s in { -1, 1 } do
		p:Pipe(V(-3.7, 7, s * 3.05), V(3.7, 7, s * 3.05), 0.36, dark, deco)
		p:Pipe(V(s * 3.65, 7, -3.05), V(s * 3.65, 7, 3.05), 0.36, dark, deco)
	end
	-- two toothed rollers down in the funnel (the client spins them)
	for i, z in { -0.9, 0.9 } do
		local roller = Instance.new("Model")
		roller.Name = "Roller"
		roller.Parent = p.Model
		local axle = p:At(V(5, 1, 1), CF(0, 5, z), C.Steel, { deco = true, parent = roller, name = "Axle", mat = M.Metal }) :: Part
		axle.Shape = Enum.PartType.Cylinder
		for k = 0, 4 do
			p:At(V(0.3, 1.7, 0.4), CF(-2 + k, 5, z) * ANG(k * 0.7 + i, 0, 0), C.SteelDark, { deco = true, parent = roller, mat = M.Metal })
			p:At(V(0.3, 0.4, 1.7), CF(-2 + k, 5, z) * ANG(k * 0.7 + i, 0, 0), C.SteelDark, { deco = true, parent = roller, mat = M.Metal })
		end
		roller.PrimaryPart = axle
	end
	-- a big fly wheel with a belt on one side, a motor and an exhaust on the other
	p:Pipe(V(2.9, 2.6, 0.2), V(3.4, 2.6, 0.2), 3, dark, deco)
	p:Pipe(V(2.86, 2.6, 0.2), V(3.44, 2.6, 0.2), 2.4, Shade(paint, 0.7), deco)
	p:Pipe(V(2.8, 2.6, 0.2), V(3.6, 2.6, 0.2), 0.6, C.Steel, deco)
	for k = 0, 2 do
		p:At(V(0.7, 2.6, 0.3), CF(3.15, 2.6, 0.2) * ANG(k * math.pi / 3, 0, 0), C.Steel, deco)
	end
	p:Pipe(V(-3.1, 1.5, -1.2), V(-3.1, 1.5, 1.2), 1.6, Shade(paint, 0.75), deco)
	for k = -2, 2 do
		p:Pipe(V(-3.1, 1.5, k * 0.42 - 0.06), V(-3.1, 1.5, k * 0.42 + 0.06), 1.76, dark, deco)
	end
	p:Pipe(V(-3.3, 2, 1.5), V(-3.3, 7.6, 1.5), 0.46, rust, { deco = true, mat = M.CorrodedMetal })
	p:Pipe(V(-3.3, 7.6, 1.5), V(-3.8, 8.2, 1.5), 0.46, rust, { deco = true, mat = M.CorrodedMetal })
	-- the chute and a crate of bolts
	p:At(V(2.4, 0.2, 2), CF(0, 2.3, -2.9) * ANG(-0.5, 0, 0), C.Steel, steel)
	for _, x in { -1.2, 1.2 } do
		p:At(V(0.16, 0.6, 2), CF(x, 2.5, -2.9) * ANG(-0.5, 0, 0), C.SteelDark, deco)
	end
	p:Box(-1.9, 0.7, -4.6, 1.9, 0.9, -2.7, C.WoodDark)
	for _, z in { -4.6, -2.8 } do
		p:Box(-1.9, 0.7, z - 0.1, 1.9, 1.6, z + 0.1, C.Wood)
	end
	for _, x in { -1.9, 1.9 } do
		p:Box(x - 0.1, 0.7, -4.6, x + 0.1, 1.6, -2.7, C.Wood)
	end
	for _, g in { { -0.9, 1.2, -3.7, 0.2 }, { 0.7, 1.2, -3.4, 0.9 }, { 0, 1.5, -4, 0.5 }, { 1.1, 1.3, -4.1, 1.4 } } do -- cog wheels
		local w = CF(g[1], g[2], g[3]) * ANG(0.25, g[4], 0.1)
		local c = p:At(V(0.26, 0.95, 0.95), w * ANG(0, 0, math.pi / 2), RGB(176, 158, 120), deco) :: Part
		c.Shape = Enum.PartType.Cylinder
		for k = 0, 2 do
			p:At(V(1.25, 0.24, 0.26), w * ANG(0, k * math.pi / 3, 0), RGB(160, 142, 106), deco)
		end
	end
	-- the sign: what goes in
	for _, x in { -2.6, 2.6 } do
		p:Pipe(V(x, 4.6, 2.5), V(x, 10.4, 2.5), 0.4, C.SteelDark, deco)
	end
	local board = p:Box(-3.6, 8.2, 2.3, 3.6, 10.2, 2.7, RGB(58, 62, 58), { name = "Board", mat = M.Metal })
	p:Trim(V(7.6, 0.24, 0.6), CF(0, 10.2, 2.5), rust)
	p:Trim(V(7.6, 0.24, 0.6), CF(0, 8.2, 2.5), rust)
	p:Sign(board, Enum.NormalId.Front, "GRINDER", RGB(226, 214, 184), 26)
	p:Sign(board, Enum.NormalId.Back, "GRINDER", RGB(226, 214, 184), 26)
	p.Model.PrimaryPart = base
	base.PivotOffset = base.CFrame:ToObjectSpace(cf)
	BlockKit.Ink(p.Model)
	p.Model:ScaleTo(0.66) -- (v175: it was as big as a house)
	return p.Model
end

-- Things to find -------------------------------------------------------------------------------------------

function RunProps.AmberNode(parent: Instance, pos: Vector3, rng: Random): Model
	local p = pen(parent, "AmberNode", CF(pos) * ANG(0, rng:NextNumber(0, 6.28), 0))
	local base = p:Ball(V(4.8, 2.4, 4.2), CF(0, 0.4, 0), C.StoneDark, { mat = M.Slate })
	p:Ball(V(3, 2, 2.8), CF(0.6, 1, 0.4), C.Stone, { mat = M.Slate })
	p:Ball(V(2, 1.3, 1.8), CF(-1.7, 0.4, 1.2), C.Stone, { deco = true, mat = M.Slate })
	for i, k in { { -0.9, 1.6, -0.6, 1, 2.8, 0.3 }, { 0.6, 2, 0.1, 1.2, 3.6, -0.15 }, { 1.5, 1.3, -0.9, 0.8, 2.2, -0.45 }, { -0.4, 1.3, 1.2, 0.8, 2, 0.25 } } do
		local g = p:At(V(k[4], k[5], k[4]), CF(k[1], k[2] + 0.4, k[3]) * ANG(k[6] * 0.7, i, k[6]), if i % 2 == 0 then C.Amber else C.AmberDark, { studs = false, mat = NEON, deco = true, name = "Gem" })
		p:At(V(k[4] * 0.55, 0.5, k[4] * 0.55), g.CFrame:ToObjectSpace(g.CFrame) * p.O:ToObjectSpace(g.CFrame * CF(0, k[5] / 2 + 0.15, 0)), C.AmberTip, { studs = false, mat = NEON, deco = true, name = "Gem" })
	end
	p.Model.PrimaryPart = base
	return p.Model
end

function RunProps.ScrapPile(parent: Instance, pos: Vector3, rng: Random): Model
	local p = pen(parent, "ScrapPile", CF(pos) * ANG(0, rng:NextNumber(0, 6.28), 0))
	-- (v178: a real heap of old metal: sheets, a tyre, pipes, a cog wheel, a dented drum)
	local gem = { name = "Gem", deco = true, mat = M.Metal }
	local rusty = { name = "Gem", deco = true, mat = M.CorrodedMetal }
	local base = p:At(V(3.6, 0.7, 3), CF(0, 0.3, 0) * ANG(0.05, 0, 0.04), C.SteelDark, { mat = M.CorrodedMetal })
	p:At(V(2.8, 0.14, 2.6), CF(0.4, 0.86, 0.1) * ANG(0.12, 0.5, 0.2), C.Rust, rusty)
	p:At(V(2.2, 0.12, 1.8), CF(-0.7, 1.15, 0.5) * ANG(-0.5, 1.1, 0.1), C.Steel, { name = "Gem", deco = true, mat = M.DiamondPlate })
	p:Pipe(V(-1.9, 0.5, -0.4), V(0.4, 2.9, 1), 0.34, C.Steel, gem)
	p:Pipe(V(-0.6, 0.6, -1.5), V(1.9, 1.5, -1), 0.26, C.Rust, rusty)
	local w = CF(0.8, 1.7, -0.4) * ANG(0.25, 0.5, 0)
	local wheel = p:At(V(0.4, 1.9, 1.9), w * ANG(0, math.pi / 2, 0), RGB(150, 142, 126), gem) :: Part
	wheel.Shape = Enum.PartType.Cylinder
	for k = 0, 3 do
		p:At(V(2.4, 0.4, 0.36), w * ANG(0, 0, k * math.pi / 4), RGB(134, 126, 110), gem)
	end
	p:At(V(0.6, 0.6, 0.6), w * ANG(0, 0, math.pi / 4), C.SteelDark, gem)
	local tyre = p:At(V(0.7, 1.9, 1.9), CF(-1.2, 1, -0.9) * ANG(0, 0.8, 1.2), RGB(38, 38, 42), { name = "Gem", deco = true, mat = M.Rubber }) :: Part
	tyre.Shape = Enum.PartType.Cylinder
	local hub = p:At(V(0.74, 0.9, 0.9), CF(-1.2, 1, -0.9) * ANG(0, 0.8, 1.2), C.Steel, gem) :: Part
	hub.Shape = Enum.PartType.Cylinder
	p.Model.PrimaryPart = base
	return p.Model
end

function RunProps.BerryBush(parent: Instance, pos: Vector3, rng: Random): Model
	local p = pen(parent, "BerryBush", CF(pos) * ANG(0, rng:NextNumber(0, 6.28), 0))
	local leaf = { mat = M.LeafyGrass }
	local base = p:Ball(V(3.9, 2.7, 3.5), CF(0, 0.9, 0), RGB(66, 112, 52), leaf)
	p:Ball(V(2.8, 1.9, 2.6), CF(0.2, 1.9, 0), RGB(82, 132, 60), leaf)
	p:Ball(V(2.1, 1.7, 2.1), CF(-1.5, 0.8, 0.9), RGB(74, 122, 56), leaf)
	local red = if rng:NextNumber() < 0.5 then RGB(255, 54, 92) else RGB(120, 92, 255)
	for _, k in { { -1.1, 1.9, -1.3 }, { 0.8, 1.4, -1.65 }, { 1.75, 1.6, 0.4 }, { 0.2, 2.75, -0.7 }, { -1, 2.1, 1.1 }, { 1, 2.6, 0.9 }, { -1.85, 1.2, 0 } } do
		p:Ball(V(0.52, 0.52, 0.52), CF(k[1], k[2], k[3]), red, { studs = false, deco = true, mat = SMOOTH, name = "Gem" })
	end
	p.Model.PrimaryPart = base
	return p.Model
end

-- The helicopter (nose -Z): one piece for the cutscene, broken for the camp ---------------------------------

function RunProps.Helicopter(parent: Instance?, cf: CFrame, broken: boolean?): Model
	local p = pen(parent, if broken then "Wreck" else "Helicopter", cf)
	local body, stripe = C.Orange, C.White
	-- cabin (hollow: you see the team inside)
	local floor = p:Box(-3, 0, -6, 3, 0.7, 5, Shade(body, 0.8), { studs = false })
	p:Box(-3, 6, -4, 3, 6.8, 5, body)
	p:Box(-2.3, 6.8, -2.5, 2.3, 7.7, 4, C.SteelDark)
	p:Box(-3, 0.7, 4.3, 3, 6, 5, body, { studs = false })
	for _, x in { -3, 2.4 } do
		p:Box(x, 0.7, -1.7, x + 0.6, 6, -0.9, body, { studs = false })
		p:Box(x, 0.7, 2.6, x + 0.6, 6, 4.3, body, { studs = false })
		p:Box(x, 0.7, -5.4, x + 0.6, 2.6, -1.7, body, { studs = false })
		p:Box(x + 0.02, 2.6, -5, x + 0.58, 5.98, -1.72, RGB(150, 224, 255), { studs = false, mat = GLASS, transp = 0.55 })
	end
	-- nose
	p:Box(-2.6, 0.2, -8, 2.6, 2.6, -6, body)
	p:Box(-2, -0.1, -9, 2, 1.6, -8, Shade(body, 0.9))
	p:At(V(5.2, 4.2, 0.4), CF(0, 4.3, -5.6) * ANG(-0.42, 0, 0), RGB(150, 224, 255), { studs = false, mat = GLASS, transp = 0.45 })
	p:Glow(V(1, 0.8, 0.3), CF(-1.3, 0.8, -9.1), C.Yellow)
	p:Glow(V(1, 0.8, 0.3), CF(1.3, 0.8, -9.1), C.Yellow)
	for _, x in { -3.08, 3.08 } do
		p:Trim(V(0.14, 0.9, 8.4), CF(x, 1.7, -1.1), stripe)
	end
	-- tail
	local tail = if broken then CF(3, -0.6, 7) * ANG(0.12, -0.55, 0.2) else CF(0, 0, 5)
	p:At(V(2.6, 2.6, 5), tail * CF(0, 4.4, 2.5), body)
	p:At(V(1.7, 1.7, 6), tail * CF(0, 4.8, 8), Shade(body, 0.92))
	p:At(V(1.8, 0.6, 1.4), tail * CF(0, 4.8, 9), stripe, { studs = false, deco = true })
	p:At(V(0.7, 4.4, 2.2), tail * CF(0, 6.6, 11.2) * ANG(-0.25, 0, 0), body)
	p:At(V(5, 0.5, 1.5), tail * CF(0, 5, 10.4), stripe)
	local small = Instance.new("Model")
	small.Name = "TailRotor"
	small.Parent = p.Model
	local hub = p:At(V(0.7, 0.7, 0.7), tail * CF(0.75, 6.8, 11.4), C.SteelDark, { studs = false, deco = true, parent = small })
	small.PrimaryPart = hub
	p:At(V(0.2, 4.4, 0.5), tail * CF(1.1, 6.8, 11.4), C.Steel, { studs = false, deco = true, parent = small })
	p:At(V(0.18, 0.5, 4.4), tail * CF(1.1, 6.8, 11.4), C.Steel, { studs = false, deco = true, parent = small })
	-- skids
	for _, x in { -2.9, 2.9 } do
		p:Box(x - 0.3, -2, -5, x + 0.3, -1.5, 4.4, C.SteelDark, { studs = false })
		for _, z in { -3.4, 2.6 } do
			p:Box(x - 0.2, -1.5, z - 0.2, x + 0.2, 0, z + 0.2, C.Steel, { studs = false })
		end
	end
	-- the big rotor
	local rotor = Instance.new("Model")
	rotor.Name = "Rotor"
	rotor.Parent = p.Model
	local r = if broken then CF(-1, 8.6, 0) * ANG(0.2, 0.5, 0.16) else CF(0, 8.9, 0)
	p:At(V(0.8, 1.6, 0.8), if broken then CF(-0.3, 8.2, 0.4) else CF(0, 8.2, 0), C.Steel, { studs = false })
	rotor.PrimaryPart = p:At(V(1.7, 0.7, 1.7), r, C.SteelDark, { studs = false, deco = true, parent = rotor })
	for k = 0, 3 do
		if broken and k == 1 then
			p:At(V(1.3, 0.3, 9), CF(-7.5, 0.4, 2) * ANG(0.05, 1.2, 0.1), C.SteelDark, { studs = false })
		else
			local len = if broken and k == 2 then 5 else 11
			p:At(V(1.3, 0.3, len), r * ANG(0, k * math.pi / 2, 0) * CF(0, 0, -len / 2 - 0.6), C.SteelDark, { studs = false, deco = true, parent = rotor })
			p:At(V(1.34, 0.34, 1), r * ANG(0, k * math.pi / 2, 0) * CF(0, 0, -len), C.Yellow, { studs = false, deco = true, parent = rotor })
		end
	end
	if not broken then -- seats
		for _, s in { { -1.5, -3.2 }, { 1.5, -3.2 }, { -1.7, 1 }, { 0, 1.6 }, { 1.7, 1 } } do
			p:Box(s[1] - 0.8, 0.7, s[2] - 0.8, s[1] + 0.8, 1.7, s[2] + 0.8, C.SteelDark, { studs = false })
			p:Box(s[1] - 0.8, 1.7, s[2] + 0.5, s[1] + 0.8, 4, s[2] + 0.85, C.SteelDark, { studs = false })
		end
	end
	p.Model.PrimaryPart = floor
	floor.PivotOffset = floor.CFrame:ToObjectSpace(cf)
	return p.Model
end

-- Campfire ---------------------------------------------------------------------------------------------------

-- The heart of the camp (v175: a real campfire instead of a machine). Built again, bigger, for every level.
-- Named parts: Flame (SurvivalService sizes them to the fuel; attribute Full = size when full, Foot = height of the
-- bottom), Glow (embers and crystals), and one light.
function RunProps.Campfire(parent: Instance, cf: CFrame, level: number): Model
	local p = pen(parent, "Campfire", cf)
	local r = 2.7 + level * 0.4
	local base = p:Drum(0, -0.1, 0, r * 2.3, 0.35, C.Scorch)
	-- a ring of stones; from level 3 on amber crystals stand between them
	local n = 9 + level
	for k = 0, n - 1 do
		local a = k / n * math.pi * 2
		local s = 1.15 + (k * 7 % 3) * 0.16 + level * 0.06
		p:Ball(V(s * 1.3, s, s * 1.15), CF(math.cos(a) * r, s * 0.26, math.sin(a) * r) * ANG(0.1, -a + k % 2 * 0.5, 0.1), if k % 2 == 0 then C.Stone else C.StoneDark, { mat = M.Slate })
		if level >= 3 and k % 3 == 0 then
			local h = 1.2 + level * 0.3
			p:Glow(V(0.6, h, 0.6), CF(math.cos(a + 0.16) * (r + 0.75), h * 0.4, math.sin(a + 0.16) * (r + 0.75)) * ANG(math.sin(a) * 0.3, k, -math.cos(a) * 0.3), if k % 2 == 0 then C.Amber else C.AmberTip)
		end
	end
	p:Glow(V(r * 1.1, 0.24, r * 1.1), CF(0, 0.32, 0) * ANG(0, 0.5, 0), C.AmberDark)
	-- logs leaning against each other
	local top = 2.2 + level * 0.35
	for k = 0, 4 do
		local a = k / 5 * math.pi * 2 + 0.3
		local foot, tip = V(math.cos(a) * r * 0.78, 0.2, math.sin(a) * r * 0.78), V(-math.cos(a) * 0.35, top + k * 0.06, -math.sin(a) * 0.35)
		p:Pipe(foot, tip, 0.8 + level * 0.05, if k % 2 == 0 then RGB(84, 56, 38) else RGB(104, 70, 46), { mat = M.Wood })
		p:Pipe(foot, foot - (tip - foot).Unit * 0.06, 0.66 + level * 0.05, RGB(196, 152, 104), { deco = true, mat = M.Wood })
	end
	-- the flames
	local k = 0.8 + level * 0.17
	local core: BasePart? = nil
	for i, f in { { 0, 0, 1.9, 2.6, C.Orange }, { 0.55, 0.35, 1.2, 3.4, C.Orange }, { -0.5, -0.4, 1.1, 3, RGB(255, 90, 40) }, { 0, 0, 1, 4.2, C.Yellow }, { -0.35, 0.5, 0.7, 2.4, C.Yellow } } do
		local size = V(f[3], f[4], f[3]) * k
		local flame = egg(p:Glow(size, CF(f[1] * k, 0.5 + size.Y / 2, f[2] * k) * ANG(0, i * 0.7, 0), f[5]))
		flame.Transparency = 0.4 -- (the licking flames round it do the rest)
		flame.Name = "Flame"
		flame:SetAttribute("Full", size)
		flame:SetAttribute("Foot", (cf * CF(0, 0.5, 0)).Y)
		core = core or flame
	end
	local at = core :: BasePart
	lick(at, k * 1.35)
	emitter(at, {
		Name = "Sparks", Texture = GLOWTEX, Color = ColorSequence.new(C.Yellow, C.Red), LightEmission = 1, Rate = 12, Lifetime = NumberRange.new(0.7, 1.4),
		Speed = NumberRange.new(6 * k, 10 * k), SpreadAngle = Vector2.new(12, 12), Size = NumberSequence.new(1 * k, 0), EmissionDirection = Enum.NormalId.Top,
	})
	emitter(at, {
		Name = "Smoke", Texture = PUFF, Color = ColorSequence.new(RGB(96, 92, 100), RGB(150, 148, 156)), Rate = 2, Lifetime = NumberRange.new(4, 6),
		Speed = NumberRange.new(6, 9), SpreadAngle = Vector2.new(7, 7), EmissionDirection = Enum.NormalId.Top, RotSpeed = NumberRange.new(-20, 20),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4 * k), NumberSequenceKeypoint.new(1, 6 * k) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) }),
	})
	p:Light(at, RGB(255, 190, 110), 60, 1.9)
	p.Model.PrimaryPart = base
	BlockKit.Ink(p.Model)
	return p.Model
end

-- small glowing stones in the grass on the edge of the firelight: inside them it is safe at night
function RunProps.EdgeStones(parent: Instance, center: CFrame, radius: number, ground: (number, number) -> number?): Model
	local p = pen(parent, "EdgeStones", center)
	local n = math.floor(radius * 1.05)
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2
		local x, z = math.cos(a) * radius, math.sin(a) * radius
		local w = center * V(x, 0, z)
		local h = ground(w.X, w.Z)
		if h then
			local s = 0.8 + i % 3 * 0.18
			local g = p:Glow(V(s, 0.5, s), CF(x, h - center.Y + 0.1, z) * ANG(0, i, 0), RGB(255, 190, 90))
			g.Name = "Bulb"
		end
	end
	return p.Model
end

-- Camp -----------------------------------------------------------------------------------------------------

-- a carpenter's bench (v178): thick planks, a vise, tools on hooks, drawers, and a board that counts the bolts (front = -Z)
function RunProps.Workbench(parent: Instance, cf: CFrame): Model
	local p = pen(parent, "Workbench", cf)
	local metal = { deco = true, mat = M.Metal }
	local wood = { deco = true, mat = M.Wood }
	local top = p:Box(-3.3, 2.4, -1.4, 3.3, 2.86, 1.4, C.WoodLight, { mat = M.WoodPlanks })
	p:Trim(V(6.7, 0.36, 0.2), CF(0, 2.6, -1.44), C.WoodDark)
	for _, x in { -2.9, 2.9 } do
		for _, z in { -1.05, 1.05 } do
			p:Box(x - 0.26, 0, z - 0.26, x + 0.26, 2.4, z + 0.26, C.WoodDark)
		end
		p:At(V(0.2, 0.3, 2.2), CF(x, 0.7, 0), C.Wood, wood)
	end
	p:Box(-2.9, 0.6, -1, 2.9, 0.8, 1, C.Wood, { mat = M.WoodPlanks }) -- a shelf with boxes under it
	p:Box(-2.4, 0.8, 0, -1, 1.7, 0.9, RGB(112, 96, 70), { mat = M.WoodPlanks })
	p:Pipe(V(2, 0.8, 0.3), V(2, 1.8, 0.3), 1, RGB(96, 104, 96), { deco = true, mat = M.CorrodedMetal })
	-- the wall with the tools
	for k = 0, 4 do
		p:Box(-3.3, 2.86 + k * 0.7, 1.1, 3.3, 3.52 + k * 0.7, 1.34, if k % 2 == 0 then C.Wood else Shade(C.Wood, 0.88), { mat = M.WoodPlanks })
	end
	for _, x in { -3.2, 3.2 } do
		p:Box(x - 0.2, 2.86, 1, x + 0.2, 6.7, 1.44, C.WoodDark)
	end
	p:At(V(7.2, 0.24, 2), CF(0, 6.8, 0.8) * ANG(-0.22, 0, 0), RGB(96, 84, 74), { deco = true, mat = M.RoofShingles })
	p:At(V(1.7, 0.5, 0.06), CF(-1.8, 5.5, 1) * ANG(0, 0, 0.12), RGB(170, 174, 180), metal) -- a saw
	p:At(V(0.5, 0.66, 0.2), CF(-2.75, 5.38, 0.98) * ANG(0, 0, 0.12), RGB(150, 82, 46), wood)
	p:Pipe(V(-0.3, 4, 0.98), V(-0.3, 5.4, 0.98), 0.17, RGB(150, 104, 64), wood) -- a hammer
	p:Pipe(V(-0.72, 5.45, 0.94), V(0.1, 5.45, 0.94), 0.36, C.SteelDark, metal)
	for i, x in { 0.6, 1.05, 1.5 } do -- chisels
		p:Pipe(V(x, 4.7, 0.98), V(x, 5.4 - i * 0.08, 0.98), 0.12, C.Steel, metal)
		p:Pipe(V(x, 5.3 - i * 0.08, 0.98), V(x, 5.85 - i * 0.08, 0.98), 0.2, RGB(156, 70, 44), wood)
	end
	p:At(V(0.2, 1.5, 0.08), CF(2.3, 4.9, 1) * ANG(0, 0, -0.1), C.Steel, metal) -- a wrench
	p:At(V(0.5, 0.36, 0.1), CF(2.38, 5.7, 1) * ANG(0, 0, -0.1), C.Steel, metal)
	-- on the table: a red vise, a toolbox, nails, a half finished plank
	p:Box(-2.9, 2.86, -1.2, -2, 3.2, -0.3, RGB(122, 44, 38), { mat = M.Metal })
	p:Box(-2.95, 3.2, -1.3, -1.95, 3.6, -1, RGB(122, 44, 38), { mat = M.Metal })
	p:Box(-2.95, 3.2, -0.6, -1.95, 3.6, -0.3, RGB(122, 44, 38), { mat = M.Metal })
	p:Pipe(V(-2.45, 3.1, -1.7), V(-2.45, 3.1, -1.2), 0.18, C.Steel, metal)
	p:Pipe(V(-2.8, 3.1, -1.66), V(-2.1, 3.1, -1.66), 0.1, C.Steel, metal)
	p:Box(1.5, 2.86, -0.3, 2.9, 3.5, 0.6, RGB(58, 84, 108), { mat = M.Metal })
	p:Pipe(V(1.8, 3.72, 0.15), V(2.6, 3.72, 0.15), 0.14, C.SteelDark, metal)
	p:At(V(2, 0.16, 0.6), CF(-0.2, 2.95, -0.4) * ANG(0, 0.25, 0), RGB(214, 172, 116), { deco = true, mat = M.WoodPlanks })
	for k = 0, 4 do
		p:Pipe(V(0.9 + k * 0.1, 2.9, -0.9 + k % 2 * 0.2), V(1.2 + k * 0.1, 2.9, -0.8 + k % 3 * 0.1), 0.05, C.Steel, metal)
	end
	local board = p:Box(-1.5, 1, -1.3, 1.5, 2.2, -1.14, RGB(46, 50, 48), { name = "Board", mat = M.Slate })
	p:Trim(V(3.3, 0.16, 0.24), CF(0, 2.22, -1.22), C.WoodDark)
	p:Trim(V(3.3, 0.16, 0.24), CF(0, 0.98, -1.22), C.WoodDark)
	p:Sign(board, Enum.NormalId.Front, "\u{1F529} 0", C.White, 40).Name = "Counter"
	local prompt = p:At(V(1, 1, 1), CF(0, 3.6, -1), C.Ink, { deco = true, transp = 1, name = "Prompt" })
	prompt.Transparency = 1
	p.Model.PrimaryPart = top
	BlockKit.Ink(p.Model)
	return p.Model
end

local BLANKETS = { C.Red, C.Blue, C.Purple }
function RunProps.Bed(parent: Instance, cf: CFrame, index: number): Model
	local p = pen(parent, "Bed", cf)
	local base = p:Box(-1.9, 0.3, -3.4, 1.9, 1, 3.4, C.Wood)
	for _, z in { -3.3, 3.3 } do
		p:Box(-2.1, 0, z - 0.3, 2.1, if z > 0 then 2.8 else 1.8, z + 0.3, C.WoodDark, { studs = false })
	end
	p:Box(-1.7, 1, -3, 1.7, 1.6, 3, C.White, { studs = false })
	p:Box(-1.8, 1.05, -3.05, 1.8, 1.75, 1.2, BLANKETS[(index - 1) % #BLANKETS + 1])
	p:Box(-1.2, 1.6, 1.6, 1.2, 2.1, 2.9, C.Bone, { studs = false })
	p.Model.PrimaryPart = base
	BlockKit.Ink(p.Model)
	return p.Model
end

-- the bone trader: a small hooded wanderer under a raptor skull, with a pack full of tools (front = -Z)
-- (v178: round cloth, hands, a beard of braids, a pack with pots, pelts and a lamp on a hook)
function RunProps.Trader(parent: Instance, cf: CFrame): Model
	local p = pen(parent, "Trader", cf)
	local robe, dark, gold = RGB(104, 72, 150), RGB(70, 48, 108), RGB(226, 174, 60)
	local cloth = { studs = false, deco = true, mat = M.Fabric }
	local leather = { studs = false, deco = true, mat = M.Leather }
	local metal = { studs = false, deco = true, mat = M.Metal }
	local bone = { studs = false, deco = true, mat = M.SmoothPlastic }
	local wood = { studs = false, deco = true, mat = M.Wood }
	p:At(V(8, 0.1, 5), CF(0, 0.06, -2.8), RGB(150, 44, 48), cloth) -- a rug with a border, his goods on it
	p:At(V(7.2, 0.12, 4.2), CF(0, 0.06, -2.8), gold, cloth)
	p:At(V(6.8, 0.14, 3.8), CF(0, 0.06, -2.8), RGB(150, 44, 48), cloth)
	p:At(V(2.2, 0.16, 2.2), CF(0, 0.06, -2.8) * ANG(0, math.pi / 4, 0), gold, cloth)
	for k = -4, 4 do
		for _, x in { -4.1, 4.1 } do
			p:At(V(0.4, 0.06, 0.14), CF(x, 0.06, -2.8 + k * 0.55), gold, cloth)
		end
	end
	-- a wide robe in rings, a belt, a shawl
	local body = p:At(V(1.9, 2.6, 1.6), CF(0, 1.4, 0), dark, { studs = false, mat = M.Fabric })
	for k, r in { { 3.1, 0.2, 0.7 }, { 2.9, 0.7, 0.9 }, { 2.6, 1.3, 0.9 }, { 2.35, 1.9, 0.9 }, { 2.2, 2.5, 0.8 } } do
		p:Pipe(V(0, r[2] - 0.2, 0), V(0, r[2] + r[3] - 0.2, 0), r[1], if k % 2 == 0 then dark else robe, cloth)
	end
	p:Pipe(V(0, 2.1, 0), V(0, 2.4, 0), 2.44, RGB(98, 62, 38), leather)
	p:Ball(V(0.5, 0.5, 0.3), CF(0, 2.25, -1.2), gold, metal)
	p:Ball(V(2.5, 1.7, 2), CF(0, 3.5, 0), robe, cloth)
	p:Ball(V(2.8, 1, 2.3), CF(0, 3.9, 0.02), RGB(150, 44, 48), cloth)
	for _, s in { -1, 1 } do
		p:Limb(V(s * 1.1, 3.6, -0.1), V(s * 1.5, 2.6, -0.7), 0.8, robe, cloth)
		p:Limb(V(s * 1.5, 2.6, -0.7), V(s * 0.95, 2.5, -1.5), 0.66, robe, cloth)
		p:Pipe(V(s * 0.95, 2.5, -1.4), V(s * 0.86, 2.49, -1.62), 0.78, gold, cloth)
		p:Ball(V(0.46, 0.34, 0.56), CF(s * 0.74, 2.5, -1.88), RGB(196, 146, 104), bone)
		for k = -1, 1 do
			p:Ball(V(0.13, 0.14, 0.36), CF(s * 0.74 + k * 0.14, 2.46, -2.14) * ANG(0.3, 0, 0), RGB(196, 146, 104), bone)
		end
	end
	-- the dark face and glowing eyes under the skull hood
	p:Ball(V(1.7, 1.9, 1.7), CF(0, 4.7, 0.05), dark, cloth)
	p:Ball(V(1.2, 1.3, 1), CF(0, 4.6, -0.42), RGB(34, 28, 44), cloth)
	for _, s in { -1, 1 } do
		p:Ball(V(0.24, 0.17, 0.1), CF(s * 0.27, 4.72, -0.9), C.Yellow, { studs = false, deco = true, mat = NEON })
		for k = 0, 2 do -- braids with beads
			p:Ball(V(0.26, 0.34, 0.26), CF(s * 0.2, 4.1 - k * 0.27, -0.95 - k * 0.04), RGB(206, 204, 212), cloth)
		end
		p:Ball(V(0.2, 0.2, 0.2), CF(s * 0.2, 3.3, -1.06), gold, metal)
	end
	p:Ball(V(1.7, 1.2, 1.8), CF(0, 5.55, 0), C.Bone, bone)
	p:Ball(V(1.2, 0.8, 1.7), CF(0, 5.46, -1.05), C.Bone, bone)
	p:Ball(V(0.8, 0.56, 1), CF(0, 5.36, -1.75), C.Bone, bone)
	for _, s in { -1, 1 } do
		p:Ball(V(0.24, 0.5, 0.56), CF(s * 0.7, 5.62, -0.45), C.Ink, bone)
		p:Ball(V(0.12, 0.14, 0.2), CF(s * 0.2, 5.56, -2.14), C.Ink, bone)
		for k = 0, 3 do
			p:Ball(V(0.14, 0.42, 0.18), CF(s * (0.5 - k * 0.05), 5.04, -0.9 - k * 0.32), C.White, bone)
		end
		p:Limb(V(s * 0.6, 5.95, 0.3), V(s * 1.15, 6.5, 0.7), 0.22, C.BoneDark, bone)
		p:Limb(V(s * 1.15, 6.5, 0.7), V(s * 1.2, 7, 0.5), 0.15, C.BoneDark, bone)
		p:At(V(0.12, 0.6, 0.3), CF(s * 1.24, 6.1, 0.72) * ANG(0, 0, s * 0.2), if s > 0 then C.Teal else C.Red, cloth) -- feathers
	end
	-- the big pack: a wooden frame, bags, a rolled pelt, pots, a lamp on a hook
	for _, s in { -1, 1 } do
		p:Pipe(V(s * 1.3, 0.9, 1.3), V(s * 1.3, 6, 1.5), 0.26, C.WoodDark, wood)
	end
	for _, y in { 1.2, 3.4, 5.6 } do
		p:Pipe(V(-1.6, y, 1.4), V(1.6, y, 1.4), 0.22, C.WoodDark, wood)
	end
	p:Ball(V(2.7, 2.3, 1.7), CF(0, 2.4, 2.1), RGB(150, 110, 70), leather)
	p:Ball(V(2.4, 1.8, 1.5), CF(0, 4.3, 2.1), RGB(126, 88, 56), leather)
	p:At(V(0.3, 3.4, 0.14), CF(-0.6, 3.3, 2.94), RGB(80, 52, 34), leather)
	p:At(V(0.3, 3.4, 0.14), CF(0.6, 3.3, 2.94), RGB(80, 52, 34), leather)
	p:Pipe(V(-1.9, 5.6, 2), V(1.9, 5.6, 2), 1, RGB(142, 147, 156), cloth)
	p:Pipe(V(-1.94, 5.6, 2), V(1.94, 5.6, 2), 0.5, RGB(206, 190, 160), cloth)
	for _, x in { -0.9, 0.9 } do
		p:Pipe(V(x - 0.1, 5.6, 2), V(x + 0.1, 5.6, 2), 1.08, RGB(80, 52, 34), leather)
	end
	p:Pipe(V(1.75, 1.9, 1.9), V(1.75, 2.6, 1.9), 1, C.Steel, metal) -- a pot and a pan
	p:Pipe(V(1.75, 2.6, 1.9), V(1.75, 2.7, 1.9), 1.12, C.SteelDark, metal)
	p:Pipe(V(1.62, 4, 1.8), V(1.76, 4, 1.8), 1.1, C.SteelDark, metal)
	p:Pipe(V(-1.3, 6, 1.5), V(-1.3, 7.2, 1.5), 0.2, C.WoodDark, wood)
	p:Pipe(V(-1.3, 7.15, 1.5), V(-2.3, 7.15, 1), 0.16, C.WoodDark, wood)
	p:Pipe(V(-2.3, 6.9, 1), V(-2.3, 7, 1), 0.7, C.Ink, metal)
	p:Pipe(V(-2.3, 6.1, 1), V(-2.3, 6.2, 1), 0.7, C.Ink, metal)
	local lamp = p:Ball(V(0.46, 0.7, 0.46), CF(-2.3, 6.55, 1), C.Yellow, { studs = false, deco = true, mat = NEON })
	for k = 0, 3 do
		local a = k * math.pi / 2 + 0.4
		p:Pipe(V(-2.3 + math.cos(a) * 0.3, 6.15, 1 + math.sin(a) * 0.3), V(-2.3 + math.cos(a) * 0.3, 6.95, 1 + math.sin(a) * 0.3), 0.07, C.Ink, metal)
	end
	p:Light(lamp, RGB(255, 214, 140), 18, 1.2)
	-- goods on the rug
	p:Pipe(V(-2.4, 0.14, -3), V(-2.4, 0.9, -3), 0.7, RGB(80, 150, 120), { studs = false, deco = true, mat = GLASS, transp = 0.2 })
	p:Pipe(V(-2.4, 0.9, -3), V(-2.4, 1.1, -3), 0.3, C.Wood, wood)
	p:Ball(V(0.9, 0.7, 0.9), CF(2.4, 0.4, -3.2), C.Bone, bone)
	p:At(V(1.2, 0.3, 0.8), CF(1.9, 0.26, -1.9) * ANG(0, 0.5, 0), RGB(126, 88, 56), leather)
	local prompt = p:At(V(1, 1, 1), CF(0, 3, -1.6), C.Ink, { deco = true, transp = 1, name = "Prompt" })
	prompt.Transparency = 1
	p.Model.PrimaryPart = body
	BlockKit.Ink(p.Model)
	return p.Model
end

-- v175: only a campfire with three log seats and a workbench with the grinder next to it, on open grass
function RunProps.Camp(parent: Instance, cf: CFrame): { [string]: any }
	local p = pen(parent, "Camp", cf)
	for _, a in { 1.9, 3.14, 4.4 } do
		-- (v178) a fallen trunk to sit on: bark, light cut ends with rings, a stub of a branch
		local at = CF(math.cos(a) * 9, 0.7, math.sin(a) * 9) * ANG(0, -a + math.pi / 2, 0)
		local l, r = (at * CF(-2.4, 0, 0)).Position, (at * CF(2.4, 0, 0)).Position
		local side = (r - l).Unit
		p:Log(l, r, 1.6, RGB(102, 70, 46))
		p:Pipe(l - side * 0.05, r + side * 0.05, 1.34, RGB(200, 158, 108), { deco = true, mat = M.Wood })
		p:Pipe(l - side * 0.08, r + side * 0.08, 0.7, RGB(160, 116, 74), { deco = true, mat = M.Wood })
		p:Pipe((at * CF(1, 0.5, 0.2)).Position, (at * CF(1.5, 1.4, 0.5)).Position, 0.4, RGB(92, 62, 42), { deco = true, mat = M.Wood })
		p:Ball(V(1.6, 0.3, 1), at * CF(-0.8, 0.7, 0.1), C.Moss, { deco = true, mat = M.Grass })
	end
	local function facing(pos: Vector3): CFrame
		return cf * CFrame.lookAt(pos, Vector3.zero)
	end
	local bench = RunProps.Workbench(p.Model, facing(Config.BenchPos))
	RunProps.Grinder(p.Model, facing(Config.Grinder.Pos))
	local fire = RunProps.Campfire(p.Model, cf, 1)
	-- where the team wakes up: in a half circle, looking at the fire
	local spawns = {}
	for k = 0, 4 do
		local a = 1.05 + k * 0.26
		table.insert(spawns, cf * CFrame.lookAt(V(math.cos(a) * 15, 3.2, math.sin(a) * -15), V(0, 3.2, 0)))
	end
	return { Model = p.Model, Fire = fire, Bench = bench, Spawns = spawns, CFrame = cf }
end

-- (the raid buildings are in RunForts, the other places of the map in RunPlaces)
return RunProps