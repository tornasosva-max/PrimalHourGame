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
	gui.LightInfluence = 0
	gui.MaxDistance = 220
	gui.Parent = part
	local l = Instance.new("TextLabel")
	l.Name = "Text"
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(0.92, 0.8)
	l.Position = UDim2.fromScale(0.04, 0.1)
	l.FontFace = GameConfig.Theme.Title
	l.TextScaled = true
	l.TextColor3 = col
	l.Text = text
	local s = Instance.new("UIStroke")
	s.Thickness = 4
	s.Color = C.Ink
	s.Parent = l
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
-- Raid buildings (v176) --------------------------------------------------------------------------------------
-- One floor plan, six looks. Three rooms one behind the other, each with a den left and right (that is where
-- they come from) and a gate to the next room; behind the last one the vault with the chest.
--      z -25 entrance | room 1 | -8 gate | room 2 | 9 gate | room 3 | 26 gate | vault | 33        (x -17 .. 17)
-- Everything in the model "Roof" is hidden on your own screen while you are inside (SurvivalController).
-- Survival/Raids runs them with RunProps.Fort.

local HALF, HIGH, DOOR, DOORH = 17, 12, 4.5, 8.5
RunProps.Fort = { Walls = { -25, -8, 9, 26 }, Back = 33, Half = HALF, Vault = 6, Dens = { -16.5, 0.5, 17.5 } }
local ROCK, ROCKD = RGB(98, 86, 100), RGB(76, 68, 82)

type Look = {
	Wall: Color3, Wall2: Color3, Trim: Color3, Roof: Color3, Floor: { Color3 }, Gate: Color3, Lamp: Color3, LampGlow: Color3?,
	Smooth: boolean?, Cover: (any, number, number, Random) -> (), Dress: (any, Random) -> (), Top: (any, Random) -> (),
}

local function boxes(p: any, x: number, z: number, rng: Random)
	p:Crate(x, 0.15, z, 3.4, rng:NextNumber(-0.2, 0.2), if rng:NextNumber() < 0.4 then C.Blue else nil)
	p:Crate(x + 2.4, 0.15, z + 1.6, 2.2, rng:NextNumber(0, 1))
	if rng:NextNumber() < 0.6 then
		p:Crate(x + 0.1, 3.55, z, 2, rng:NextNumber(0, 1), C.Red)
	end
end

local function pillar(col: Color3, top: Color3): (any, number, number, Random) -> ()
	return function(p, x, z)
		p:Box(x - 2, 0.1, z - 2, x + 2, 1.1, z + 2, top)
		p:Drum(x, 1.1, z, 3, 8, col)
		p:Box(x - 1.9, 9.1, z - 1.9, x + 1.9, 10, z + 1.9, top)
	end
end

local function egg(p: any, x: number, z: number, s: number, spot: Color3, rng: Random)
	local r = CF(x, 0.5, z) * ANG(rng:NextNumber(-0.15, 0.15), rng:NextNumber(0, 3), rng:NextNumber(-0.15, 0.15))
	p:At(V(2.6, 2.6, 2.6) * s, r * CF(0, 1.3 * s, 0), C.Bone, { studs = false })
	p:At(V(2, 3.7, 2) * s, r * CF(0, 1.9 * s, 0), C.White, { studs = false })
	for k = 0, 3 do
		p:Trim(V(0.8, 0.8, 0.16) * s, r * ANG(0, k * math.pi / 2, 0) * CF((k % 2 - 0.5) * 0.8 * s, (1 + k * 0.3) * s, -1.32 * s), spot)
	end
end

local function crystal(p: any, cf: CFrame, w: number, h: number, bright: boolean)
	p:At(V(w, h, w), cf * CF(0, h / 2, 0), if bright then C.Amber else C.AmberDark, { studs = false, mat = NEON, name = "Crystal" })
	p:At(V(w * 0.6, h * 0.16, w * 0.6), cf * CF(0, h * 1.08, 0), C.Yellow, { studs = false, mat = NEON, deco = true })
end

local function sandbags(p: any, x: number, z: number, _rng: Random)
	for row = 0, 2 do
		for k = -1, 1 do
			p:At(V(2.3, 1, 1.7), CF(x + k * 2.2 + row % 2 * 0.9, 0.65 + row * 0.95, z), if (k + row) % 2 == 0 then C.BoneDark else Shade(C.BoneDark, 0.88), { studs = false })
		end
	end
end

local LOOKS: { [string]: Look } = {}

LOOKS.Nest = {
	Wall = RGB(122, 92, 68), Wall2 = RGB(88, 64, 48), Trim = RGB(204, 194, 168), Roof = RGB(168, 140, 92), Floor = { RGB(112, 88, 68), RGB(98, 76, 60) }, Gate = C.BoneDark, Lamp = C.Yellow,
	Cover = function(p, x, z, rng)
		egg(p, x, z, 1.35, C.Orange, rng)
		egg(p, x + 2.6, z + 1.4, 0.9, C.Teal, rng)
		for k = 0, 4 do
			local a = k / 5 * math.pi * 2
			p:At(V(4.4, 0.9, 0.9), CF(x + 1 + math.cos(a) * 3, 0.5, z + 0.5 + math.sin(a) * 2.8) * ANG(0, -a + math.pi / 2 + 0.2, 0), if k % 2 == 0 then C.WoodLight else C.WoodDark)
		end
	end,
	Dress = function(p, rng)
		for i, q in { { -14, -21 }, { 14, 5.5 }, { -14, 23 }, { 13.6, 23.4 } } do
			egg(p, q[1], q[2], 1, ({ RGB(255, 120, 70), RGB(70, 190, 255), RGB(140, 230, 80), RGB(230, 100, 230) })[i], rng)
		end
		-- giant ribs in front of the door
		for _, s in { -1, 1 } do
			local pts = { V(s * 8, -0.5, -29.5), V(s * 9, 6, -29.5), V(s * 6.4, 11, -29.5), V(s * 1.8, 13.6, -29.5) }
			for k = 1, 3 do
				p:Bar(pts[k], pts[k + 1] + (pts[k + 1] - pts[k]).Unit * 0.5, 1.5 - k * 0.2, if k % 2 == 0 then C.BoneDark else C.Bone, { studs = false })
			end
		end
	end,
	Top = function(p, rng)
		-- a giant nest on the roof
		for ring = 0, 2 do
			for i = 0, 11 do
				local a = (i + ring * 0.5) / 12 * math.pi * 2
				local rad = 11 + ring * 0.6
				p:At(V(7, 1.3, 1.3), CF(math.cos(a) * rad, 16.4 + ring * 1.1, math.sin(a) * rad) * ANG(0, -a + math.pi / 2 + 0.22, rng:NextNumber(-0.09, 0.09)), ({ C.Wood, C.WoodDark, C.WoodLight })[(i + ring) % 3 + 1])
			end
		end
		for i, q in { { -4, 1, 2 }, { 4, -1, 2.3 }, { 0, 5.5, 1.8 } } do
			local s = q[3]
			p:At(V(2.6, 2.6, 2.6) * s, CF(q[1], 16 + 1.3 * s, q[2]) * ANG(0, i, 0), C.Bone, { studs = false })
			p:At(V(2, 3.7, 2) * s, CF(q[1], 16 + 1.9 * s, q[2]) * ANG(0, i, 0), C.White, { studs = false })
		end
	end,
}

LOOKS.Plane = {
	Wall = RGB(108, 124, 146), Wall2 = RGB(62, 70, 90), Trim = RGB(214, 108, 34), Roof = RGB(70, 108, 146), Floor = { RGB(104, 108, 120), RGB(92, 96, 108) }, Gate = RGB(206, 158, 40), Lamp = C.White,
	Smooth = true, Cover = boxes,
	Dress = function(p, _rng)
		-- an engine and a wheel to hide behind, stripes on the floor
		p:At(V(3.4, 3.4, 6), CF(12, 2, 20) * ANG(0, 0.5, 0), C.SteelDark)
		p:At(V(0.7, 8, 0.4), CF(12, 2.6, 20) * ANG(0, 0.5, 0) * CF(0, 0, -3.4) * ANG(0, 0, 0.5), C.Yellow, { studs = false, deco = true })
		p:Drum(-12.4, 0.15, 21, 4.4, 1.6, C.Ink)
		p:Drum(-12.4, 1.75, 21, 2, 0.5, C.Steel)
		for _, z in { -21, -12.5, -4, 4.5, 13, 21.5 } do
			p:At(V(0.8, 0.05, 4), CF(0, 0.2, z), C.Yellow, { deco = true, studs = false })
		end
	end,
	Top = function(p, _rng)
		-- the plane came down on the roof: nose over the entrance, tail in the air
		local r = CF(0, 19.5, -4) * ANG(-0.14, 0.12, 0.08)
		p:At(V(9, 8, 26), r, C.White)
		p:At(V(9.2, 1.4, 26.1), r * CF(0, -0.6, 0), C.Orange, { studs = false })
		p:At(V(7, 6, 4), r * CF(0, -0.4, -15), C.White)
		p:At(V(5, 4, 3), r * CF(0, -0.8, -18), C.Orange)
		p:At(V(7.4, 2.4, 1.6), r * CF(0, 2.6, -13.2), RGB(120, 205, 245), { studs = false, mat = GLASS, transp = 0.2 })
		for k = -2, 2 do
			p:At(V(9.3, 1.6, 1.6), r * CF(0, 1.9, k * 4.4), RGB(130, 210, 245), { studs = false, mat = GLASS, transp = 0.2 })
		end
		p:At(V(44, 1, 7), r * CF(0, -2.4, 0), Shade(C.White, 0.95))
		p:At(V(6, 5.6, 9), r * CF(0, 0.8, 17), Shade(C.White, 0.94))
		p:At(V(1, 9, 5), r * CF(0, 7, 19) * ANG(-0.25, 0, 0), C.Orange)
		p:At(V(16, 0.8, 4), r * CF(0, 3, 19.5), C.White)
		p:Fire(-13, 15.2, 2, 1.4, true)
	end,
}

LOOKS.Temple = {
	Wall = RGB(128, 122, 108), Wall2 = RGB(94, 90, 82), Trim = RGB(204, 156, 44), Roof = RGB(146, 140, 124), Floor = { RGB(140, 134, 118), RGB(122, 116, 102) }, Gate = C.GoldDark, Lamp = C.Teal,
	Cover = pillar(C.StoneLight, C.GoldDark),
	Dress = function(p, _rng)
		for _, s in { -1, 1 } do
			-- a stone dino head on each side of the entrance
			p:Box(s * 8 - 1.6, 0, -30, s * 8 + 1.6, 4.4, -26.8, C.StoneDark)
			local h = CF(s * 8, 4.4, -28.4)
			p:At(V(2.6, 2.4, 2.6), h * CF(0, 1.2, 0.6), C.StoneLight, { studs = false })
			p:At(V(2, 1.3, 2.2), h * CF(0, 1.1, -1.6), C.StoneLight)
			p:At(V(1.9, 0.5, 2), h * CF(0, 0.1, -1.4), C.Stone, { studs = false })
			for _, e in { -1.2, 1.2 } do
				p:Glow(V(0.4, 0.5, 0.5), h * CF(e, 1.7, -0.3), C.Gold)
			end
			-- glowing footprints on the wall
			for k = -1, 1 do
				p:Glow(V(0.5, 1.1, 0.16), CF(s * 13 + k * 0.75, 6.3, -25.8) * ANG(0, 0, -k * 0.35), C.Teal)
			end
			p:Glow(V(1.1, 0.8, 0.16), CF(s * 13, 5.4, -25.8), C.Teal)
			p:Box(s * 15.4 - 1.2, 0.1, 22.6, s * 15.4 + 1.2, 5, 25, C.GoldDark)
		end
	end,
	Top = function(p, _rng)
		p:Box(-11, 16.4, -13, 11, 19, 13, C.Stone)
		p:Box(-11.3, 17.6, -13.3, 11.3, 18.2, 13.3, C.Gold, { studs = false })
		-- a T-Rex skull made of gold
		local s = CF(0, 19, -8)
		p:At(V(6, 4.6, 4.4), s * CF(0, 4, 2), C.Gold)
		p:At(V(7, 1.2, 2), s * CF(0, 6, 2.2), C.GoldDark)
		p:At(V(4.8, 3, 3.4), s * CF(0, 3.7, -1.7), C.Gold)
		p:At(V(4, 2.3, 3.6), s * CF(0, 3.3, -5), C.Gold)
		p:At(V(4.4, 1, 9.4), s * CF(0, 0.9, -2) * ANG(-0.13, 0, 0), C.GoldDark)
		for _, x in { -1, 1 } do
			p:At(V(0.7, 2.2, 1.3), s * CF(x * 2.4, 2, 1.6), C.GoldDark, { studs = false })
			p:At(V(0.7, 2, 1.9), s * CF(x * 2.85, 4.5, 1.1), C.Ink, { studs = false, deco = true })
			p:Glow(V(0.6, 0.8, 0.8), s * CF(x * 3, 4.4, 1), C.Red)
			p:At(V(0.6, 1.3, 1.5), s * CF(x * 2.25, 4, -1.8), C.Ink, { studs = false, deco = true })
			for k = 0, 4 do
				p:Trim(V(0.55, if k % 2 == 0 then 1.4 else 0.9, 0.55), s * CF(x * 1.75, 1.95, -6.3 + k * 1.3), C.White)
			end
		end
	end,
}

LOOKS.Tower = {
	Wall = C.WoodLight, Wall2 = C.Wood, Trim = C.Green, Roof = Shade(C.Green, 0.9), Floor = { C.Wood, Shade(C.Wood, 0.9) }, Gate = C.SteelDark, Lamp = C.Yellow,
	Cover = sandbags,
	Dress = function(p, rng)
		boxes(p, 12, -21.5, rng)
		boxes(p, -14, 22, rng)
		for _, s in { -1, 1 } do
			sandbags(p, s * 9, -30, rng)
		end
	end,
	Top = function(p, _rng)
		-- the lookout on four legs, with a light and a flag
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				p:Bar(V(x * 8, 15, z * 8), V(x * 6, 31, z * 6), 1.4, C.WoodDark, { studs = false })
			end
			p:Bar(V(-7.6, 17, x * 7.6), V(6.4, 29, x * 6.4), 0.7, C.Wood, { studs = false })
			p:Bar(V(x * 7.6, 17, 7.6), V(x * 6.4, 29, -6.4), 0.7, C.Wood, { studs = false })
		end
		p:Box(-8, 31, -8, 8, 32, 8, C.WoodLight)
		for _, w in { { -8, -8, 8, -7.3 }, { -8, 7.3, 8, 8 }, { -8, -7.3, -7.3, 7.3 }, { 7.3, -7.3, 8, 7.3 } } do
			p:Box(w[1], 32, w[2], w[3], 34.4, w[4], C.Wood)
		end
		for _, x in { -7.2, 7.2 } do
			for _, z in { -7.2, 7.2 } do
				p:Box(x - 0.4, 34.4, z - 0.4, x + 0.4, 39, z + 0.4, C.WoodDark, { studs = false })
			end
		end
		for k = 0, 3 do
			local w = 9.4 - k * 2.3
			p:Box(-w, 39 + k * 1.3, -w, w, 40.3 + k * 1.3, w, if k % 2 == 0 then C.Green else Shade(C.Green, 1.12))
		end
		p:Box(-0.25, 44, -0.25, 0.25, 50, 0.25, C.Steel, { studs = false })
		p:Box(0.25, 47, -0.1, 4.6, 49.8, 0.1, C.Orange, { studs = false, deco = true })
		local lamp = p:Glow(V(2, 2, 0.4), CF(4, 36, -8.2) * ANG(-0.4, 0, 0), C.Yellow)
		p:Light(lamp, C.Yellow, 40, 1.2)
	end,
}

LOOKS.Crystals = {
	Wall = ROCK, Wall2 = ROCKD, Trim = C.AmberDark, Roof = ROCKD, Floor = { RGB(112, 100, 108), RGB(100, 90, 98) }, Gate = C.Rust, Lamp = C.Amber,
	Cover = function(p, x, z, rng)
		p:Boulder(x, z, 4.6, 4.4, rng:NextNumber(0, 1.5), ROCK)
		crystal(p, CF(x + 2.6, 0, z + 1) * ANG(0, 0.6, -0.25), 1.2, 4, true)
	end,
	Dress = function(p, _rng)
		for i, k in { { -15, -22, 1.6, 6, -0.12 }, { 15, -11, 1.8, 7, 0.12 }, { -15, 6, 1.7, 6, -0.12 }, { 15, 12, 2, 8, 0.12 }, { -14.6, 23.5, 2.2, 8, -0.1 }, { 14.6, 23.6, 1.8, 6, 0.1 }, { -9, -28, 2, 7, 0.2 }, { 9.6, -28, 2.4, 9, -0.2 } } do
			crystal(p, CF(k[1], -0.4, k[2]) * ANG(0, i * 0.7, 0) * ANG(0, 0, k[5]), k[3], k[4], i % 2 == 1)
		end
		-- a block of amber with a mosquito in it
		p:Drum(-11, 0.1, 13.6, 4.8, 1.2, C.StoneDark)
		p:At(V(3.2, 4, 3.2), CF(-11, 3.3, 13.6) * ANG(0, 0.5, 0), C.Amber, { studs = false, mat = GLASS, transp = 0.35 })
		p:Trim(V(0.5, 0.5, 1.5), CF(-11, 3.4, 13.6) * ANG(0.2, 0.9, 0), C.Ink)
		for _, s in { -1, 1 } do
			p:Trim(V(1.2, 0.1, 0.5), CF(-11 + s * 0.7, 3.8, 13.8) * ANG(0, 0.9, s * 0.4), C.White)
		end
		-- mine rails through the middle
		for _, x in { -1.4, 1.4 } do
			p:At(V(0.3, 0.3, 50), CF(x, 0.3, 0.5), C.Steel, { studs = false, deco = true })
		end
		for z = -23, 24, 2.6 do
			p:At(V(4, 0.2, 0.8), CF(0, 0.2, z), C.WoodDark, { studs = false, deco = true })
		end
	end,
	Top = function(p, rng)
		for i = 0, 8 do
			local a = i / 9 * math.pi * 2
			local r = CF(math.cos(a) * 11, 13 + i % 3, math.sin(a) * 16) * ANG(0, rng:NextNumber(0, 1.5), 0)
			p:At(V(12, 7, 12), r, if i % 2 == 0 then ROCK else ROCKD)
			p:At(V(7, 3, 7), r * CF(0, 4.6, 0), if i % 3 == 0 then C.Moss else ROCK)
		end
		for i, k in { { -8, -10, 2.6, 12, 0.3 }, { 7, -14, 2, 9, -0.25 }, { 9, 8, 3, 14, -0.2 }, { -6, 12, 2.2, 10, 0.2 }, { 0, 0, 3.4, 16, 0 } } do
			crystal(p, CF(k[1], 15, k[2]) * ANG(0, i, 0) * ANG(0, 0, k[5]), k[3], k[4], i % 2 == 1)
		end
	end,
}

LOOKS.Lab = {
	Wall = RGB(170, 176, 194), Wall2 = RGB(116, 122, 146), Trim = C.Purple, Roof = RGB(184, 190, 206), Floor = { RGB(150, 154, 170), RGB(134, 138, 156) }, Gate = C.Purple, Lamp = C.DNA,
	Smooth = true,
	Cover = function(p, x, z, rng)
		if rng:NextNumber() < 0.5 then -- a broken pod with green goo
			p:Drum(x, 0.1, z, 4.4, 1, C.SteelDark)
			p:Drum(x, 5.2, z, 4.4, 1, C.SteelDark)
			p:At(V(3, 4.2, 3), CF(x, 3.1, z), RGB(150, 255, 170), { studs = false, mat = GLASS, transp = 0.35 })
			p:Glow(V(4, 0.1, 2.4), CF(x + 1.6, 0.24, z + 2), C.Goo)
		else -- a desk with screens
			p:At(V(6, 0.5, 2.4), CF(x, 2.9, z), C.Navy)
			for _, k in { -2.4, 2.4 } do
				p:At(V(0.5, 2.7, 2), CF(x + k, 1.4, z), C.SteelDark, { studs = false })
			end
			p:At(V(4.4, 2.4, 0.2), CF(x, 1.5, z + 0.8), C.SteelDark, { studs = false })
			for _, k in { -1.5, 1.5 } do
				p:At(V(2.4, 1.8, 0.4), CF(x + k, 4.2, z), C.Ink, { studs = false })
				p:Glow(V(2, 1.4, 0.1), CF(x + k, 4.2, z - 0.26), if k > 0 then C.Red else C.Teal)
			end
		end
	end,
	Dress = function(p, _rng)
		-- the DNA tank
		p:Drum(12, 0.1, 21.5, 5.4, 1.2, C.SteelDark)
		p:Drum(12, 9.6, 21.5, 5.4, 1, C.SteelDark)
		p:At(V(3.6, 8.4, 3.6), CF(12, 5.4, 21.5), RGB(214, 170, 255), { studs = false, mat = GLASS, transp = 0.6 })
		for k = 0, 8 do
			local a, y = k * 0.62, 1.9 + k * 0.84
			p:Glow(V(0.7, 0.7, 0.7), CF(12 + math.cos(a) * 1.1, y, 21.5 + math.sin(a) * 1.1), C.DNA)
			p:Glow(V(0.7, 0.7, 0.7), CF(12 - math.cos(a) * 1.1, y, 21.5 - math.sin(a) * 1.1), C.Teal)
		end
		for k = 0, 2 do -- claw marks
			p:Trim(V(0.4, 4.4, 0.16), CF(-11 + k * 1.2, 5.6, 25.2) * ANG(0, 0, 0.4), C.Ink)
		end
	end,
	Top = function(p, _rng)
		p:Box(-8, 16.4, 2, 8, 19, 14, C.Purple)
		p:Box(-9.4, 15, -10, -8.4, 20, -9, C.Steel, { studs = false })
		p:At(V(9, 1.2, 9), CF(-9, 21, -9.5) * ANG(-0.7, 0, 0), C.White)
		p:At(V(6, 0.8, 6), CF(-9, 21.6, -10) * ANG(-0.7, 0, 0), C.Purple)
		-- a giant DNA spiral
		for k = 0, 13 do
			local a, y = k * 0.5, 20 + k * 1.15
			local x, z = math.cos(a) * 3.2, math.sin(a) * 3.2
			p:Glow(V(1.6, 1.6, 1.6), CF(x, y, 8 + z), C.DNA)
			p:Glow(V(1.6, 1.6, 1.6), CF(-x, y, 8 - z), C.Teal)
			p:Trim(V(5.4, 0.4, 0.4), CF(0, y, 8) * ANG(0, -a, 0), C.White)
		end
	end,
}

local COVERS = { { { -9, -13 }, { 8, -19 } }, { { 9.6, 4 }, { -8.6, -3.4 } }, { { -7.6, 18.4 }, { 7.4, 14 } } }

function RunProps.Landmark(id: string, parent: Instance, cf: CFrame, rng: Random): { [string]: any }
	local p = pen(parent, "Landmark_" .. id, cf)
	local look = LOOKS[id]
	local F = RunProps.Fort
	local W = F.Walls
	local wall = { studs = not look.Smooth }
	-- floors
	for k = 1, 3 do
		p:Box(-HALF, -0.6, W[k], HALF, 0.12, W[k + 1], look.Floor[k % 2 + 1], { studs = not look.Smooth })
	end
	p:Box(-F.Vault, -0.6, W[4], F.Vault, 0.14, F.Back, look.Trim, { studs = false })
	p:Box(-6, -0.6, W[1] - 4.5, 6, 0.1, W[1], look.Floor[1])
	-- the side walls, in two colours, with thicker posts between the rooms
	for _, s in { -1, 1 } do
		p:Box(math.min(s * HALF, s * 18.4), 0, W[1] - 0.7, math.max(s * HALF, s * 18.4), HIGH, W[4] + 0.7, look.Wall, wall)
		p:Box(math.min(s * 16.8, s * 18.6), 0, W[1] - 0.9, math.max(s * 16.8, s * 18.6), 1.6, W[4] + 0.9, look.Wall2, { studs = false })
		for _, z in W do
			p:Box(math.min(s * 16.3, s * 19), 0, z - 1.4, math.max(s * 16.3, s * 19), HIGH + 0.9, z + 1.4, look.Wall2, wall)
		end
	end
	-- the walls across, each with a door
	for i, z in W do
		for _, s in { -1, 1 } do
			p:Box(math.min(s * DOOR, s * HALF), 0, z - 0.7, math.max(s * DOOR, s * HALF), HIGH, z + 0.7, look.Wall, wall)
			p:Box(math.min(s * DOOR, s * HALF), 0, z - 0.9, math.max(s * DOOR, s * HALF), 1.6, z + 0.9, look.Wall2, { studs = false })
			p:Box(math.min(s * DOOR, s * 5.6), 0, z - 1.1, math.max(s * DOOR, s * 5.6), DOORH + 1, z + 1.1, look.Trim, { studs = false })
		end
		p:Box(-DOOR, DOORH, z - 0.7, DOOR, HIGH, z + 0.7, look.Wall, wall)
		p:Box(-5.6, DOORH, z - 1.15, 5.6, DOORH + 1.05, z + 1.15, look.Trim, { studs = false })
		if i < 4 then -- one lamp for every room
			local x = if i % 2 == 0 then -11 else 11
			p:Box(x - 0.6, 7.4, z + 0.7, x + 0.6, 7.9, z + 2, C.SteelDark, { studs = false, deco = true })
			local lamp = p:Glow(V(1, 1.5, 1), CF(x, 8.7, z + 1.4), look.Lamp)
			p:Light(lamp, look.Lamp:Lerp(Color3.new(1, 1, 1), 0.6), 26, 0.55)
		end
	end
	-- the vault
	for _, s in { -1, 1 } do
		p:Box(math.min(s * F.Vault, s * 7.4), 0, W[4] + 0.7, math.max(s * F.Vault, s * 7.4), 9, F.Back + 1.4, look.Wall2, wall)
	end
	p:Box(-F.Vault, 0, F.Back, F.Vault, 9, F.Back + 1.4, look.Wall2, wall)
	local shine = p:Glow(V(5, 0.4, 0.3), CF(0, 7.6, F.Back - 0.2), C.Gold)
	p:Light(shine, C.Gold, 16, 1.4)
	-- the dens: dark holes in the side walls, and a shed behind each
	local dens = {}
	for k, z in F.Dens do
		dens[k] = {}
		for _, s in { -1, 1 } do
			p:Box(math.min(s * 18.4, s * 23.6), 0, z - 4, math.max(s * 18.4, s * 23.6), 8.4, z + 4, look.Wall2, wall)
			p:At(V(0.5, 7, 6.4), CF(s * 16.85, 3.5, z), RGB(12, 10, 18), { studs = false, deco = true })
			for _, q in { -3.6, 3.6 } do
				p:At(V(0.9, 7.6, 0.9), CF(s * 16.75, 3.8, z + q), look.Trim, { studs = false, deco = true })
			end
			p:At(V(1, 1, 8.1), CF(s * 16.7, 7.6, z), look.Trim, { studs = false, deco = true })
			for _, e in { -0.7, 0.7 } do -- something looks at you
				p:Glow(V(0.12, 0.45, 0.6), CF(s * 16.55, 4.3, z + e), C.Red)
			end
			table.insert(dens[k], { From = cf * V(s * 20, 0, z), To = cf * V(s * 11.5, 0, z) })
		end
	end
	-- things to hide behind
	for _, room in COVERS do
		for _, q in room do
			look.Cover(p, q[1], q[2], rng)
		end
	end
	look.Dress(p, rng)
	-- the name over the entrance
	local board = p:Box(-7.4, DOORH + 1.4, W[1] - 1.5, 7.4, HIGH + 1.4, W[1] - 0.8, Shade(Config.Raids[id].Color, 0.55), { studs = false })
	p:Sign(board, Enum.NormalId.Front, Config.Raids[id].Name, C.White, 26)
	p:Torch(-7.4, W[1] - 3.4, 6)
	p:Torch(7.4, W[1] - 3.4, 6)
	-- the gates: bars that sink into the ground
	local gates = {}
	for i = 2, 4 do
		local z = W[i]
		local g = Instance.new("Model")
		g.Name = "Gate"
		g.Parent = p.Model
		local col = if i == 4 then C.Gold else look.Gate
		local main = p:Box(-DOOR, 0.05, z - 0.3, DOOR, DOORH, z + 0.3, C.Ink, { studs = false, transp = 1, parent = g, name = "Solid" })
		main.CastShadow = false
		for k = -2, 2 do
			p:At(V(0.8, DOORH, 0.8), CF(k * 1.9, DOORH / 2, z), col, { studs = false, deco = true, parent = g })
		end
		for _, y in { 1.6, 4.4, 7.2 } do
			p:At(V(DOOR * 2, 0.6, 0.56), CF(0, y, z), Shade(col, 0.75), { studs = false, deco = true, parent = g })
		end
		p:At(V(2, 2, 1.3), CF(0, 4.4, z), if i == 4 then C.Yellow else C.Red, { studs = false, deco = true, parent = g, name = "Lock" })
		g.PrimaryPart = main
		gates[i] = g
	end
	-- the roof: hidden while you are inside
	local before = {}
	for _, d in p.Model:GetChildren() do
		before[d] = true
	end
	p:Box(-19.6, HIGH + 0.9, W[1] - 2, 19.6, HIGH + 2.4, W[4] + 2, look.Roof)
	p:Box(-14.6, HIGH + 2.4, W[1] + 3, 14.6, HIGH + 4.4, W[4] - 3, Shade(look.Roof, 1.1))
	p:Box(-20, HIGH + 1.2, W[1] - 2.4, 20, HIGH + 1.8, W[4] + 2.4, look.Trim, { studs = false })
	p:Box(-8, 9, W[4] + 2, 8, 10.2, F.Back + 2, look.Roof)
	look.Top(p, rng)
	local roof = Instance.new("Model")
	roof.Name = "Roof"
	for _, d in p.Model:GetChildren() do
		if not before[d] then
			d.Parent = roof
		end
	end
	for _, d in roof:GetDescendants() do
		if d:IsA("BasePart") then
			d:AddTag("CameraIgnore")
		end
	end
	roof.Parent = p.Model
	return { Model = p.Model, Chest = cf * CF(0, 0.14, 30.2), Small = cf * CF(-14.4, 0.12, 5.4) * ANG(0, -math.pi / 2, 0), Dens = dens, Gates = gates }
end

return RunProps