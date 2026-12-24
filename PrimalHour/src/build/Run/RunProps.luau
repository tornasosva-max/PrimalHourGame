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

function Pen:At(size: Vector3, cf: CFrame, col: Color3, o: any?): BasePart
	return self.Kit:Block(size, self.O * cf, col, table.clone(o or {}))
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

-- upright pixel cylinder
function Pen:Drum(x: number, y0: number, z: number, d: number, h: number, col: Color3, o: any?): BasePart
	local p = self:At(V(d * 0.76, h, d * 0.76), CF(x, y0 + h / 2, z), col, o)
	self:At(V(d, h - 0.06, d * 0.46), CF(x, y0 + h / 2 - 0.03, z), col, o)
	self:At(V(d * 0.46, h - 0.12, d), CF(x, y0 + h / 2 - 0.06, z), col, o)
	return p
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

-- blocky fire: two glowing blocks, a flicker of sparks, and smoke if asked
function Pen:Fire(x: number, y: number, z: number, s: number, smoke: boolean?): BasePart
	local core = self:Glow(V(1.1, 1.5, 1.1) * s, CF(x, y + 0.75 * s, z) * ANG(0, 0.6, 0), C.Orange)
	core.Name = "Fire"
	self:Glow(V(0.6, 1.3, 0.6) * s, CF(x, y + 1.35 * s, z) * ANG(0, 0.2, 0), C.Yellow)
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
	self:Box(x - 0.35, 0, z - 0.35, x + 0.35, h, z + 0.35, C.WoodDark, { studs = false })
	self:Box(x - 0.6, h - 0.7, z - 0.6, x + 0.6, h, z + 0.6, C.SteelDark, { studs = false, deco = true })
	local f = self:Fire(x, h, z, 0.7)
	self:Light(f, C.Orange, 20, 1.3)
end

-- a stack of boxes that reads as a boulder
function Pen:Boulder(x: number, z: number, w: number, h: number, yaw: number, col: Color3?)
	local base = col or C.Stone
	local r = CF(x, 0, z) * ANG(0, yaw, 0)
	self:At(V(w, h * 0.55, w * 0.9), r * CF(0, h * 0.275 - 0.4, 0), base)
	self:At(V(w * 0.74, h * 0.4, w * 0.7), r * CF(w * 0.06, h * 0.7 - 0.4, w * 0.04), Shade(base, 1.08))
	self:At(V(w * 0.44, h * 0.24, w * 0.42), r * CF(-w * 0.04, h * 0.98 - 0.4, 0), C.Moss)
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

-- kind "Raid" (the big prize of a landmark), or by how deep in the map it stands: "Wood", "Iron", "Gold".
-- The lid is its own model "Lid" that the client swings open.
local CHESTS = {
	Raid = { 1.45, C.Purple, C.Gold }, Wood = { 1, C.Wood, C.SteelDark },
	Iron = { 1.12, C.Blue, RGB(196, 206, 222) }, Gold = { 1.26, C.Red, C.Gold },
}
function RunProps.Chest(parent: Instance, cf: CFrame, kind: string): Model
	local look = CHESTS[kind]
	local gold = kind == "Raid" or kind == "Gold"
	local s = look[1]
	local p = pen(parent, kind .. "Chest", cf)
	local body, trim = look[2], look[3]
	local base = p:Box(-1.7 * s, 0, -1.1 * s, 1.7 * s, 1.5 * s, 1.1 * s, body, { studs = false })
	for _, x in { -1.45, 1.45 } do
		p:Trim(V(0.5 * s, 1.56 * s, 2.36 * s), CF(x * s, 0.78 * s, 0), trim)
	end
	p:Trim(V(3.5 * s, 0.3 * s, 2.3 * s), CF(0, 0.16 * s, 0), trim)
	local inside = p:Glow(V(2.9 * s, 0.12, 1.8 * s), CF(0, 1.5 * s, 0), C.Yellow)
	inside.Name = "Treasure"
	local lid = Instance.new("Model")
	lid.Name = "Lid"
	lid.Parent = p.Model
	local o = { studs = true, parent = lid }
	local first = p:Box(-1.75 * s, 1.56 * s, -1.15 * s, 1.75 * s, 2.3 * s, 1.15 * s, Shade(body, 1.12), o)
	p:Box(-1.5 * s, 2.3 * s, -0.8 * s, 1.5 * s, 2.7 * s, 0.8 * s, Shade(body, 1.12), o)
	for _, x in { -1.45, 1.45 } do
		p:At(V(0.5 * s, 1.24 * s, 2.44 * s), CF(x * s, 2.12 * s, 0), trim, { deco = true, studs = false, parent = lid })
	end
	p:At(V(0.8 * s, 1 * s, 0.3), CF(0, 1.55 * s, -1.24 * s), if gold then C.Yellow else C.Gold, { deco = true, studs = false, parent = lid, name = "Lock" })
	-- the hinge is at the back edge
	lid.PrimaryPart = first
	first.PivotOffset = first.CFrame:ToObjectSpace(cf * CF(0, 1.56 * s, 1.15 * s))
	p.Model.PrimaryPart = base
	if gold then
		p:Light(inside, C.Gold, 14, 1.2)
	end
	BlockKit.Ink(p.Model)
	return p.Model
end

-- the grinder (v174): wood and scrap go in at the top, gears come out at the front
function RunProps.Grinder(parent: Instance, cf: CFrame): Model
	local p = pen(parent, "Grinder", cf)
	local base = p:Box(-3.4, 0, -2.6, 3.4, 0.8, 2.6, C.StoneDark)
	p:Box(-2.8, 0.8, -2, 2.8, 4, 2, C.Blue)
	p:Box(-3, 1.2, -2.2, 3, 1.8, 2.2, C.SteelDark, { studs = false })
	for _, x in { -2.9, 2.9 } do
		p:Box(x - 0.4, 0.8, -2.3, x + 0.4, 5.2, 2.3, C.Yellow)
	end
	-- the funnel: four walls that lean out
	for _, k in { { 0, -2.5, 0.45, 0 }, { 0, 2.5, -0.45, 0 }, { -3.1, 0, 0, 0.45 }, { 3.1, 0, 0, -0.45 } } do
		local wide = k[1] == 0
		p:At(if wide then V(7.4, 2.4, 0.5) else V(0.5, 2.4, 5.6), CF(k[1], 5.9, k[2]) * ANG(-k[3], 0, k[4]), if wide then C.Orange else Shade(C.Orange, 0.88), { studs = false })
	end
	-- two toothed rollers down in the funnel (the client spins them)
	for i, z in { -0.9, 0.9 } do
		local roller = Instance.new("Model")
		roller.Name = "Roller"
		roller.Parent = p.Model
		local axle = p:At(V(5, 0.9, 0.9), CF(0, 5, z), C.Steel, { studs = false, deco = true, parent = roller, name = "Axle" })
		for k = 0, 4 do
			p:At(V(0.4, 1.7, 0.4), CF(-2 + k, 5, z) * ANG(k * 0.7 + i, 0, 0), C.SteelDark, { studs = false, deco = true, parent = roller })
			p:At(V(0.4, 0.4, 1.7), CF(-2 + k, 5, z) * ANG(k * 0.7 + i, 0, 0), C.SteelDark, { studs = false, deco = true, parent = roller })
		end
		roller.PrimaryPart = axle
	end
	-- the chute and a tray of gears
	p:At(V(2.6, 0.4, 2), CF(0, 2.3, -2.9) * ANG(-0.5, 0, 0), C.Steel, { studs = false })
	p:Box(-1.9, 0.8, -4.6, 1.9, 1.1, -2.6, C.WoodDark, { studs = false })
	for _, g in { { -0.8, 1.4, -3.7, 0.2 }, { 0.6, 1.4, -3.4, 0.9 }, { 0, 1.7, -4, 0.5 } } do
		local w = CF(g[1], g[2], g[3]) * ANG(0.2, g[4], 0)
		for k = 0, 2 do
			p:Trim(V(1.5, 0.34, 0.4 + k * 0.01), w * ANG(0, k * math.pi / 3, 0), C.Gold)
		end
		p:Trim(V(0.5, 0.5, 0.5), w, C.GoldDark)
	end
	-- the sign: what goes in
	for _, x in { -2.6, 2.6 } do
		p:Box(x - 0.25, 5.2, 2.3, x + 0.25, 10.2, 2.8, C.SteelDark, { studs = false })
	end
	local board = p:Box(-3.8, 8, 2.2, 3.8, 10.6, 2.9, C.Navy, { studs = false, name = "Board" })
	p:Sign(board, Enum.NormalId.Front, "GRINDER", C.Yellow, 26)
	p:Sign(board, Enum.NormalId.Back, "GRINDER", C.Yellow, 26)
	p.Model.PrimaryPart = base
	base.PivotOffset = base.CFrame:ToObjectSpace(cf)
	BlockKit.Ink(p.Model)
	p.Model:ScaleTo(0.66) -- (v175: it was as big as a house)
	return p.Model
end

-- Things to find -------------------------------------------------------------------------------------------

function RunProps.AmberNode(parent: Instance, pos: Vector3, rng: Random): Model
	local p = pen(parent, "AmberNode", CF(pos) * ANG(0, rng:NextNumber(0, 6.28), 0))
	local base = p:At(V(4.2, 1.6, 3.6), CF(0, 0.5, 0), C.StoneDark)
	p:At(V(2.8, 1.2, 2.6), CF(0.5, 1.2, 0.4), C.Stone)
	for i, k in { { -0.9, 1.6, -0.6, 1, 2.8, 0.3 }, { 0.6, 2, 0.1, 1.2, 3.6, -0.15 }, { 1.5, 1.3, -0.9, 0.8, 2.2, -0.45 }, { -0.4, 1.3, 1.2, 0.8, 2, 0.25 } } do
		local g = p:At(V(k[4], k[5], k[4]), CF(k[1], k[2] + 0.4, k[3]) * ANG(k[6] * 0.7, i, k[6]), if i % 2 == 0 then C.Amber else C.AmberDark, { studs = false, mat = NEON, deco = true, name = "Gem" })
		p:At(V(k[4] * 0.55, 0.5, k[4] * 0.55), g.CFrame:ToObjectSpace(g.CFrame) * p.O:ToObjectSpace(g.CFrame * CF(0, k[5] / 2 + 0.15, 0)), C.AmberTip, { studs = false, mat = NEON, deco = true, name = "Gem" })
	end
	p.Model.PrimaryPart = base
	return p.Model
end

function RunProps.ScrapPile(parent: Instance, pos: Vector3, rng: Random): Model
	local p = pen(parent, "ScrapPile", CF(pos) * ANG(0, rng:NextNumber(0, 6.28), 0))
	local base = p:At(V(3.6, 0.9, 3), CF(0, 0.35, 0), C.SteelDark)
	p:At(V(2.6, 0.5, 2.4), CF(0.4, 1, 0.1) * ANG(0.1, 0.5, 0.16), C.Rust, { name = "Gem", deco = true })
	p:At(V(0.5, 3.4, 0.5), CF(-0.9, 1.7, 0.3) * ANG(0.4, 0, 0.5), C.Steel, { studs = false, name = "Gem", deco = true })
	-- a cog wheel standing in the pile
	local w = CF(0.8, 2, -0.5) * ANG(0.25, 0.5, 0)
	for k = 0, 3 do
		p:At(V(2.5, 0.62, 0.5 + k * 0.01), w * ANG(0, 0, k * math.pi / 4), C.Steel, { studs = false, name = "Gem", deco = true })
	end
	p:At(V(0.8, 0.8, 0.7), w, C.Orange, { studs = false, name = "Gem", deco = true })
	p:At(V(1.3, 0.8, 1.1), CF(-1.2, 1.1, -0.9) * ANG(0, 0.8, 0.1), C.Blue, { name = "Gem", deco = true })
	p.Model.PrimaryPart = base
	return p.Model
end

function RunProps.BerryBush(parent: Instance, pos: Vector3, rng: Random): Model
	local p = pen(parent, "BerryBush", CF(pos) * ANG(0, rng:NextNumber(0, 6.28), 0))
	local base = p:At(V(3.6, 2, 3.2), CF(0, 0.9, 0), RGB(64, 136, 58))
	p:At(V(2.6, 1.2, 2.4), CF(0.2, 2.1, 0), RGB(86, 164, 66))
	p:At(V(1.8, 1.4, 1.8), CF(-1.5, 0.8, 0.9), RGB(76, 150, 62))
	local red = if rng:NextNumber() < 0.5 then RGB(255, 54, 92) else RGB(120, 92, 255)
	for _, k in { { -1.1, 1.9, -1.3 }, { 0.8, 1.4, -1.65 }, { 1.75, 1.6, 0.4 }, { 0.2, 2.75, -0.7 }, { -1, 2.1, 1.1 }, { 1, 2.6, 0.9 }, { -1.85, 1.2, 0 } } do
		p:At(V(0.62, 0.62, 0.62), CF(k[1], k[2], k[3]) * ANG(0, k[1], 0), red, { studs = false, deco = true, mat = SMOOTH, name = "Gem" })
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
		p:At(V(s, s * 0.8, s), CF(math.cos(a) * r, s * 0.3, math.sin(a) * r) * ANG(0, -a + k % 2 * 0.3, 0), if k % 2 == 0 then C.Stone else C.StoneDark, { studs = false })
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
		p:Bar(V(math.cos(a) * r * 0.78, 0.2, math.sin(a) * r * 0.78), V(-math.cos(a) * 0.35, top + k * 0.06, -math.sin(a) * 0.35), 0.8 + level * 0.05, if k % 2 == 0 then C.WoodDark else C.Wood, { studs = false })
	end
	-- the flames
	local k = 0.8 + level * 0.17
	local core: BasePart? = nil
	for i, f in { { 0, 0, 1.9, 2.6, C.Orange }, { 0.55, 0.35, 1.2, 3.4, C.Orange }, { -0.5, -0.4, 1.1, 3, RGB(255, 90, 40) }, { 0, 0, 1, 4.2, C.Yellow }, { -0.35, 0.5, 0.7, 2.4, C.Yellow } } do
		local size = V(f[3], f[4], f[3]) * k
		local flame = p:Glow(size, CF(f[1] * k, 0.5 + size.Y / 2, f[2] * k) * ANG(0, i * 0.7, 0), f[5])
		flame.Name = "Flame"
		flame:SetAttribute("Full", size)
		flame:SetAttribute("Foot", (cf * CF(0, 0.5, 0)).Y)
		core = core or flame
	end
	local at = core :: BasePart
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

-- a table with tools on the wall behind it, and a board that counts the scrap (front = -Z)
function RunProps.Workbench(parent: Instance, cf: CFrame): Model
	local p = pen(parent, "Workbench", cf)
	local top = p:Box(-3.2, 2.3, -1.4, 3.2, 2.9, 1.4, C.WoodLight)
	for _, x in { -2.7, 2.7 } do
		p:Box(x - 0.45, 0, -1.1, x + 0.45, 2.3, 1.1, C.WoodDark, { studs = false })
	end
	p:Box(-3.2, 2.9, 1, 3.2, 6.2, 1.4, C.Wood, { studs = false })
	p:Trim(V(6.7, 0.4, 0.7), CF(0, 6.3, 1.2), C.WoodDark)
	p:Trim(V(1.7, 0.6, 0.2), CF(-1.9, 5.3, 0.9) * ANG(0, 0, 0.3), C.Steel) -- a saw
	p:Trim(V(0.7, 0.8, 0.3), CF(-2.7, 5, 0.86) * ANG(0, 0, 0.3), C.Red)
	p:Trim(V(0.28, 1.6, 0.2), CF(0.2, 4.7, 0.9), C.WoodDark) -- a hammer
	p:Trim(V(1, 0.5, 0.36), CF(0.2, 5.5, 0.86), C.SteelDark)
	p:Trim(V(0.36, 1.8, 0.2), CF(2, 4.8, 0.9) * ANG(0, 0, -0.3), C.Yellow)
	p:Box(-2.8, 2.9, -0.7, -1.4, 3.7, 0.5, C.Red)
	p:Trim(V(0.7, 0.26, 0.26), CF(-2.1, 3.85, -0.1), C.SteelDark)
	local board = p:Box(-1.7, 0.9, -1.36, 1.7, 2.1, -1.1, C.Navy, { studs = false, name = "Board" })
	p:Sign(board, Enum.NormalId.Front, "🔩 0", C.White, 40).Name = "Counter"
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
function RunProps.Trader(parent: Instance, cf: CFrame): Model
	local p = pen(parent, "Trader", cf)
	local robe, dark = RGB(94, 62, 150), RGB(62, 40, 108)
	p:At(V(8, 0.2, 5), CF(0, 0.08, -2.6), C.Red, { studs = false, deco = true }) -- a rug
	p:At(V(7, 0.24, 4), CF(0, 0.08, -2.6), C.Gold, { studs = false, deco = true })
	p:At(V(6.6, 0.28, 3.6), CF(0, 0.08, -2.6), C.Red, { studs = false, deco = true })
	local body = p:Box(-1.3, 0, -0.9, 1.3, 2.6, 0.9, dark)
	p:Box(-1.1, 2.6, -0.75, 1.1, 4.2, 0.75, robe)
	for _, s in { -1, 1 } do
		p:At(V(0.7, 2, 0.8), CF(s * 1.45, 3.1, -0.35) * ANG(0.5, 0, s * 0.12), robe, { studs = false })
		p:Trim(V(0.6, 0.5, 0.6), CF(s * 1.5, 2.1, -0.9), C.WoodLight)
	end
	-- the skull it wears as a hood
	p:Box(-0.8, 4.2, -0.7, 0.8, 5.4, 0.7, C.Ink, { studs = false })
	p:Box(-1, 5, -0.9, 1, 6.1, 0.9, C.Bone, { studs = false })
	p:At(V(1.3, 0.8, 1.7), CF(0, 5.4, -1.6) * ANG(0.1, 0, 0), C.Bone, { studs = false })
	for _, s in { -1, 1 } do
		p:Trim(V(0.2, 0.5, 0.5), CF(s * 0.98, 5.6, -0.6), C.Ink)
		p:Glow(V(0.26, 0.26, 0.1), CF(s * 0.35, 4.75, -0.74), C.Yellow)
		for k = 0, 2 do
			p:Trim(V(0.18, 0.4, 0.2), CF(s * 0.55, 4.9, -1.2 - k * 0.45), C.White)
		end
		p:At(V(0.3, 1.2, 0.3), CF(s * 0.9, 6.4, 0.5) * ANG(-0.5, 0, -s * 0.4), C.BoneDark, { studs = false, deco = true })
	end
	-- the big pack
	p:Box(-1.6, 1.4, 0.9, 1.6, 5, 2.4, C.Wood)
	p:Trim(V(3.4, 0.4, 1.7), CF(0, 2.4, 1.65), C.WoodDark)
	p:Trim(V(3.4, 0.4, 1.7), CF(0, 4, 1.65), C.WoodDark)
	p:At(V(3.6, 0.9, 0.9), CF(0, 5.5, 1.6), C.Teal, { studs = false })
	p:Trim(V(0.3, 2.6, 0.3), CF(1.9, 5, 1.6) * ANG(0, 0, -0.2), C.WoodLight)
	p:Trim(V(1.1, 0.7, 0.24), CF(2.4, 6.1, 1.6) * ANG(0, 0, -0.2), C.Steel)
	local lamp = p:Glow(V(0.6, 0.8, 0.6), CF(-2.1, 3.2, 1.2), C.Yellow)
	p:Light(lamp, RGB(255, 214, 140), 18, 1.2)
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
		p:At(V(4.6, 1.3, 1.5), CF(math.cos(a) * 9, 0.6, math.sin(a) * 9) * ANG(0, -a + math.pi / 2, 0), C.Wood)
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