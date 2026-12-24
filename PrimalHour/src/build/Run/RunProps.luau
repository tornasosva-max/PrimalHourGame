-- RunProps (v171): the hand-made models of a survival run, all our own studded blocks: the camp with its
-- amber generator, workbench, tents and the crashed helicopter; the six raid landmarks; amber, scrap, berry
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

-- the big red button that starts a raid (v174)
function RunProps.RaidButton(parent: Instance, cf: CFrame): Model
	local p = pen(parent, "RaidButton", cf)
	p:Drum(0, 0, 0, 4.4, 0.6, C.StoneDark)
	local base = p:Drum(0, 0.6, 0, 2.6, 2, C.SteelDark)
	for k = 0, 3 do -- yellow and black warning stripes
		p:Trim(V(2.12, 0.42, 2.12), CF(0, 0.95 + k * 0.42, 0), if k % 2 == 0 then C.Yellow else C.Ink)
	end
	p:Drum(0, 2.6, 0, 3.2, 0.5, C.Steel)
	local cap = p:At(V(2, 1, 2), CF(0, 3.5, 0), RGB(255, 50, 50), { studs = false, mat = NEON, deco = true, name = "Cap" })
	p:Light(cap, C.Red, 16, 1.6)
	p.Model.PrimaryPart = base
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
	BlockKit.Ink(p.Model)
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

-- Generator ------------------------------------------------------------------------------------------------

-- The heart of the camp. Built again for every level; the lamp on top gets bigger. Named parts:
--   Core (the glowing amber in the tank: SurvivalService sizes it to the fuel), Lamp, Prompt (invisible)
function RunProps.Generator(parent: Instance, cf: CFrame, level: number): Model
	local p = pen(parent, "Generator", cf)
	local trim = ({ C.Orange, C.Teal, C.Purple, C.Gold })[level] or C.Gold
	local base = p:Drum(0, 0, 0, 13, 1, C.StoneDark)
	p:Drum(0, 1, 0, 10.4, 0.8, C.SteelDark)
	-- the engine block
	p:Box(-3.4, 1.8, -2.4, 3.4, 5, 2.4, Shade(trim, 0.92))
	p:Box(-3.6, 2.2, -2.6, 3.6, 2.8, 2.6, C.SteelDark, { studs = false })
	for _, x in { -2.6, -1.3, 0, 1.3, 2.6 } do
		p:Trim(V(0.5, 1.3, 0.3), CF(x, 3.9, -2.45), C.Ink)
	end
	-- hopper on the left: this is where the amber goes in
	p:At(V(3, 2, 3), CF(-5, 3, 0), C.Steel)
	p:At(V(3.6, 0.7, 3.6), CF(-5, 4.35, 0), trim)
	p:Glow(V(2.6, 0.3, 2.6), CF(-5, 4.65, 0), C.AmberDark)
	p:Bar(V(-5, 2, 0), V(-3, 2, 0), 1.2, C.Steel, { studs = false })
	-- exhaust pipes on the right
	for i, z in { -1.2, 1.2 } do
		p:Box(3.4, 3, z - 0.5, 4.8, 4, z + 0.5, C.Steel, { studs = false })
		p:Box(4.3, 3.5, z - 0.5, 5.3, 6.6 + i * 0.6, z + 0.5, C.Steel, { studs = false })
		p:Box(4.1, 6.6 + i * 0.6, z - 0.7, 5.5, 7.1 + i * 0.6, z + 0.7, trim, { studs = false })
	end
	-- the tank of glowing amber
	p:Drum(0, 5, 0, 5.4, 0.6, C.SteelDark)
	local core = p:At(V(3.1, 4.6, 3.1), CF(0, 7.95, 0), C.Amber, { studs = false, mat = NEON, deco = true, name = "Core" })
	core:SetAttribute("Bottom", (cf * CF(0, 5.65, 0)).Y)
	p:At(V(4, 4.8, 4), CF(0, 8.05, 0), RGB(255, 226, 170), { studs = false, mat = GLASS, transp = 0.72, deco = true, name = "Tank" })
	for _, o in { { -2, -2 }, { 2, -2 }, { -2, 2 }, { 2, 2 } } do
		p:Box(o[1] - 0.35, 5.6, o[2] - 0.35, o[1] + 0.35, 10.4, o[2] + 0.35, C.Steel, { studs = false })
	end
	p:Drum(0, 10.4, 0, 5.6, 0.8, trim)
	-- the mast and the big lamp
	local mast = 15 + level * 2.5
	p:Box(-0.8, 11.2, -0.8, 0.8, mast, 0.8, C.SteelDark, { studs = false })
	for y = 12.4, mast - 1, 1.6 do
		p:Trim(V(2, 0.4, 2), CF(0, y, 0), trim)
	end
	local d = 3.4 + level * 0.7
	p:Drum(0, mast, 0, d + 1, 0.7, C.SteelDark)
	local lamp = p:At(V(d * 0.8, d * 0.8, d * 0.8), CF(0, mast + 0.7 + d * 0.4, 0), RGB(255, 232, 170), { studs = false, mat = NEON, deco = true, name = "Lamp" })
	p:At(V(d, d * 0.5, d * 0.5), CF(0, mast + 0.7 + d * 0.4, 0), RGB(255, 232, 170), { studs = false, mat = NEON, deco = true, name = "LampSide" })
	p:At(V(d * 0.5, d * 0.5, d), CF(0, mast + 0.7 + d * 0.4, 0), RGB(255, 232, 170), { studs = false, mat = NEON, deco = true, name = "LampSide" })
	p:Drum(0, mast + 0.7 + d * 0.8, 0, d + 0.6, 0.8, trim)
	p:Box(-0.3, mast + 1.5 + d * 0.8, -0.3, 0.3, mast + 3.4 + d * 0.8, 0.3, C.Steel, { studs = false, deco = true })
	p:Light(lamp, RGB(255, 214, 140), 60, 1.7)
	-- higher levels: coils round the engine
	for k = 2, level do
		for _, s in { -1, 1 } do
			local x, z = s * (1.4 + k * 0.9), 4.1
			p:Box(x - 0.6, 1.8, z - 0.6, x + 0.6, 4.4 + k * 0.7, z + 0.6, C.SteelDark, { studs = false })
			p:Glow(V(1.6, 0.4, 1.6), CF(x, 3, z), C.Amber)
			p:Glow(V(1.6, 0.4, 1.6), CF(x, 4.2, z), C.Amber)
			p:Drum(x, 4.4 + k * 0.7, z, 1.8, 0.6, trim)
		end
	end
	local prompt = p:At(V(1, 1, 1), CF(-5, 3.4, -2.6), C.Ink, { deco = true, transp = 1, name = "Prompt" })
	prompt.Transparency = 1
	p.Model.PrimaryPart = base
	BlockKit.Ink(p.Model)
	return p.Model
end

-- the lamp posts on the edge of the light: everybody can see where it is safe
function RunProps.LampRing(parent: Instance, center: CFrame, radius: number, ground: (number, number) -> number?): Model
	local p = pen(parent, "LampRing", center)
	local n = math.floor(radius / 5.2)
	for i = 0, n - 1 do
		local a = (i + 0.5) / n * math.pi * 2
		local x, z = math.cos(a) * radius, math.sin(a) * radius
		local w = center * V(x, 0, z)
		local h = ground(w.X, w.Z)
		if h then
			local y = h - center.Y
			p:Box(x - 0.8, y - 0.2, z - 0.8, x + 0.8, y + 0.5, z + 0.8, C.StoneDark)
			p:Box(x - 0.3, y + 0.5, z - 0.3, x + 0.3, y + 5, z + 0.3, C.WoodDark, { studs = false })
			local g = p:Glow(V(1.2, 1.4, 1.2), CF(x, y + 5.7, z), RGB(255, 206, 110))
			g.Name = "Bulb"
			p:Trim(V(1.7, 0.4, 1.7), CF(x, y + 6.5, z), C.SteelDark)
			p:Trim(V(1.5, 0.3, 1.5), CF(x, y + 5, z), C.SteelDark)
			if i % 2 == 0 then
				p:Light(g, RGB(255, 200, 120), 26, 1.1)
			end
		end
	end
	return p.Model
end

-- Camp -----------------------------------------------------------------------------------------------------

function RunProps.Workbench(parent: Instance, cf: CFrame): Model
	local p = pen(parent, "Workbench", cf)
	local top = p:Box(-4, 2.6, -1.6, 4, 3.3, 1.6, C.WoodLight)
	for _, x in { -3.4, 3.4 } do
		p:Box(x - 0.5, 0, -1.3, x + 0.5, 2.6, 1.3, C.WoodDark, { studs = false })
	end
	p:Box(-3, 0.6, -1, 3, 1.1, 1.2, C.Wood)
	-- tool wall and roof
	for _, x in { -3.7, 3.7 } do
		p:Box(x - 0.3, 3.3, 1.2, x + 0.3, 8, 1.8, C.WoodDark, { studs = false })
	end
	p:Box(-3.4, 3.8, 1.3, 3.4, 7, 1.7, C.Wood, { studs = false })
	p:At(V(9.4, 0.5, 5), CF(0, 8.2, 0) * ANG(0.14, 0, 0), C.Teal)
	p:At(V(9.5, 0.54, 1), CF(0, 8.2, 0) * ANG(0.14, 0, 0) * CF(0, 0, -1.2), C.White, { deco = true })
	-- tools: a saw, a hammer, a wrench on the wall; a vice, a gun and a toolbox on the table
	p:Trim(V(2, 0.7, 0.2), CF(-2, 6.1, 1.2) * ANG(0, 0, 0.3), C.Steel)
	p:Trim(V(0.8, 0.9, 0.3), CF(-3, 5.8, 1.15) * ANG(0, 0, 0.3), C.Red)
	p:Trim(V(0.3, 1.9, 0.2), CF(0.2, 5.4, 1.2), C.WoodDark)
	p:Trim(V(1.2, 0.6, 0.4), CF(0.2, 6.3, 1.15), C.SteelDark)
	p:Trim(V(0.4, 2, 0.2), CF(2.2, 5.5, 1.2) * ANG(0, 0, -0.3), C.Yellow)
	p:Box(-3.4, 3.3, -0.9, -1.6, 4.3, 0.5, C.Red)
	p:Trim(V(0.9, 0.3, 0.3), CF(-2.5, 4.5, -0.2), C.SteelDark)
	p:Box(1.8, 3.3, -1.2, 2.8, 4.2, 0, C.SteelDark, { studs = false })
	p:Trim(V(0.3, 0.3, 1.8), CF(2.3, 3.9, -1.2), C.Steel)
	local lamp = p:Glow(V(0.8, 0.5, 0.8), CF(0, 7.4, -0.6), C.Yellow)
	p:Light(lamp, RGB(255, 214, 140), 16, 1)
	local prompt = p:At(V(1, 1, 1), CF(0, 4, -1.2), C.Ink, { deco = true, transp = 1, name = "Prompt" })
	prompt.Transparency = 1
	p.Model.PrimaryPart = top
	BlockKit.Ink(p.Model)
	return p.Model
end

local function tent(p: any, x: number, z: number, yaw: number, col: Color3)
	local r = CF(x, 0, z) * ANG(0, yaw, 0)
	for k = 0, 3 do -- stepped cloth
		local w = 4.2 - k * 1.05
		for _, s in { -1, 1 } do
			p:At(V(1.1, 1.35, 8), r * CF(s * w, 0.65 + k * 1.3, 0), if k % 2 == 0 then col else Shade(col, 1.14))
		end
	end
	p:At(V(1.6, 0.9, 8.5), r * CF(0, 5.5, 0), Shade(col, 0.8))
	p:At(V(7, 4.6, 0.5), r * CF(0, 2.3, 3.6), Shade(col, 0.7), { studs = false })
	p:At(V(3, 0.7, 6), r * CF(0, 0.35, -0.2), C.White, { studs = false }) -- mattress
	p:At(V(3.1, 0.5, 3.6), r * CF(0, 0.75, -1.2), C.Red, { studs = false })
	p:At(V(2.2, 0.6, 1.2), r * CF(0, 0.95, 2), C.Cream or C.Bone, { studs = false })
end

function RunProps.Camp(parent: Instance, cf: CFrame): { [string]: any }
	local p = pen(parent, "Camp", cf)
	-- the helicopter that brought you here
	local wreckAt = cf * CF(24, 1.4, 15) * ANG(0.06, -2.2, 0.16)
	RunProps.Helicopter(p.Model, wreckAt, true)
	p:At(V(17, 0.24, 20), CF(24, 0.02, 15) * ANG(0, -2.2, 0), C.Scorch, { deco = true, name = "Scorch" })
	p:Fire(23, 6.4, 16, 1.5, true)
	p:Fire(29, 0.2, 21, 1.1)
	-- a trench it ploughed on landing
	for k = 1, 4 do
		p:At(V(5 - k * 0.4, 0.5, 3), CF(24 + k * 1.9, 0.05, 23 + k * 3.4) * ANG(0, -2.6, 0), C.Dirt, { deco = true })
	end
	for _, s in { { 14, 21, 2.2, 0.4 }, { 16.4, 23, 1.6, 1.1 }, { 31, 5, 2, 0.8 } } do
		p:Crate(s[1], 0, s[2], s[3], s[4])
	end
	-- tents
	tent(p, -24, 13, -1.05, C.Blue)
	tent(p, -15, 25, -0.5, C.Green)
	tent(p, -2, 29, 0, C.Red)
	-- campfire with log seats
	local fx, fz = -13, 9
	for k = 0, 7 do
		local a = k / 8 * math.pi * 2
		p:At(V(1.2, 0.9, 1.2), CF(fx + math.cos(a) * 2, 0.35, fz + math.sin(a) * 2) * ANG(0, -a, 0), C.Stone, { studs = false })
	end
	p:At(V(3, 0.6, 0.6), CF(fx, 0.4, fz) * ANG(0, 0.7, 0), C.WoodDark, { studs = false })
	p:At(V(3, 0.6, 0.6), CF(fx, 0.62, fz) * ANG(0, -0.7, 0), C.Wood, { studs = false })
	local f = p:Fire(fx, 0.8, fz, 1.3)
	p:Light(f, C.Orange, 26, 1.4)
	for _, a in { 0.4, 2.2, 3.9 } do
		p:At(V(5, 1.4, 1.6), CF(fx + math.cos(a) * 5.4, 0.7, fz + math.sin(a) * 5.4) * ANG(0, -a + math.pi / 2, 0), C.Wood)
	end
	-- low fence with wide gaps: it says "home", it doesn't stop anyone
	for i = 0, 27 do
		if i % 7 < 4 then
			local a = i / 28 * math.pi * 2
			local r = CF(math.cos(a) * 38, 0, math.sin(a) * 38) * ANG(0, -a + math.pi / 2, 0)
			for k = -1, 1 do
				p:At(V(1.2, 4.2 + (i + k) % 3 * 0.5, 1.2), r * CF(k * 2.6, 1.8, 0), if k == 0 then C.WoodLight else C.Wood)
			end
			p:At(V(8, 0.6, 0.5), r * CF(0, 2.4, -0.75), C.WoodDark, { studs = false })
		end
	end
	-- the night board
	for _, x in { -7, 7 } do
		p:Box(x - 0.5, 0, 15.1, x + 0.5, 10.6, 16.1, C.WoodDark, { studs = false })
	end
	local board = p:Box(-6.5, 4.6, 15.2, 6.5, 9.4, 16, C.Navy, { studs = false, name = "NightBoard" })
	p:Box(-7, 9.4, 15, 7, 10, 16.2, C.Orange)
	p:Box(-7, 4, 15, 7, 4.6, 16.2, C.Orange)
	local night = { p:Sign(board, Enum.NormalId.Front, "NIGHT 1", C.Yellow, 24), p:Sign(board, Enum.NormalId.Back, "NIGHT 1", C.Yellow, 24) }
	local bench = RunProps.Workbench(p.Model, cf * CF(16, 0, -10) * ANG(0, -0.95, 0))
	local gen = RunProps.Generator(p.Model, cf, 1)
	-- where the team wakes up
	local spawns = {}
	for k = 0, 4 do
		local a = 1.15 + k * 0.32
		table.insert(spawns, cf * CFrame.lookAt(V(math.cos(a) * 23, 3.2, math.sin(a) * -23), V(0, 3.2, 0)))
	end
	return { Model = p.Model, Generator = gen, Bench = bench, NightText = night, Spawns = spawns, Wreck = wreckAt, CFrame = cf }
end

-- Landmarks ------------------------------------------------------------------------------------------------
-- Each returns { Model, Chest = CFrame of the gold chest, Doors = { where the guards come from } }

local function namePost(p: any, id: string, x: number, z: number, yaw: number)
	local def = Config.Raids[id]
	local r = CF(x, 0, z) * ANG(0, yaw, 0)
	for _, s in { -3.4, 3.4 } do
		p:At(V(0.8, 7, 0.8), r * CF(s, 3.5, 0), C.WoodDark, { studs = false })
	end
	local b = p:At(V(9, 2.8, 0.7), r * CF(0, 5.6, -0.3), Shade(def.Color, 0.62), { studs = false })
	p:At(V(9.5, 0.5, 1), r * CF(0, 7.2, -0.3), C.WoodLight)
	p:At(V(9.5, 0.5, 1), r * CF(0, 4, -0.3), C.WoodLight)
	p:Sign(b, Enum.NormalId.Front, def.Name, C.White, 26)
end

local Build: { [string]: (any, Random) -> any } = {}

function Build.Nest(p: any, rng: Random)
	-- a horseshoe of rocks, open at the front
	for i = 0, 8 do
		local a = -0.35 + i / 8 * (math.pi + 0.7)
		local h = 6 + math.sin(i / 8 * math.pi) * 8
		p:Boulder(math.cos(a) * 19, math.sin(a) * 18, 8.5, h, rng:NextNumber(0, 1.5), if i % 2 == 0 then C.Stone else C.StoneDark)
	end
	-- the nest: rings of crossed logs
	for ring = 0, 2 do
		for i = 0, 11 do
			local a = (i + ring * 0.5) / 12 * math.pi * 2
			local rad = 9.4 + ring * 0.5
			p:At(V(6.6, 1.1, 1.1), CF(math.cos(a) * rad, 0.5 + ring * 0.95, 3 + math.sin(a) * rad) * ANG(0, -a + math.pi / 2 + 0.22, rng:NextNumber(-0.09, 0.09)), ({ C.Wood, C.WoodDark, C.WoodLight })[(i + ring) % 3 + 1])
		end
	end
	p:Drum(0, 0, 3, 18, 0.9, C.Dirt)
	-- giant eggs with coloured spots
	local spots = { RGB(255, 120, 70), RGB(70, 190, 255), RGB(140, 230, 80), RGB(230, 100, 230), C.Yellow }
	for i, e in { { -5, 2, 1 }, { 4.8, 1, 1.15 }, { -3.4, 7.4, 1.2 }, { 4.4, 7, 0.95 }, { 0.6, -2.4, 0.9 } } do
		local s, r = e[3], CF(e[1], 0.9, e[2]) * ANG(rng:NextNumber(-0.15, 0.15), rng:NextNumber(0, 3), rng:NextNumber(-0.15, 0.15))
		p:At(V(2.6, 2.6, 2.6) * s, r * CF(0, 1.3 * s, 0), C.Bone, { studs = false })
		p:At(V(2, 3.7, 2) * s, r * CF(0, 1.9 * s, 0), C.White, { studs = false })
		for k = 0, 3 do
			p:Trim(V(0.8, 0.8, 0.16) * s, r * ANG(0, k * math.pi / 2, 0) * CF((k % 2 - 0.5) * 0.8 * s, (1 + k * 0.3) * s, -1.32 * s), spots[i])
		end
	end
	-- a gate of giant ribs
	for _, z in { -15, -19 } do
		for _, s in { -1, 1 } do
			local pts = { V(s * 7.5, -0.5, z), V(s * 8.6, 6, z), V(s * 6, 11, z), V(s * 1.6, 13.4, z) }
			for k = 1, 3 do
				p:Bar(pts[k], pts[k + 1] + (pts[k + 1] - pts[k]).Unit * 0.5, 1.5 - k * 0.2, if k % 2 == 0 then C.BoneDark else C.Bone, { studs = false })
			end
		end
	end
	for _, s in { { -14, -10 }, { 13, -13 }, { 10, 15 } } do
		PropKit.Place("Fernwood", "FW_Bones", p.O * CF(s[1], 0, s[2]) * ANG(0, s[1], 0), p.Model)
	end
	p:Torch(-10.5, -14, 5.5)
	p:Torch(10.5, -14, 5.5)
	return { Chest = CF(0, 0.9, 4), Doors = { V(-16, 0, 6), V(16, 0, 6), V(0, 0, -22) } }
end

function Build.Plane(p: any, rng: Random)
	p:At(V(24, 0.24, 36), CF(0, 0.02, 0) * ANG(0, 0.2, 0), C.Scorch, { deco = true })
	-- front half: nose in the ground, open at the back; you walk in under the torn end
	local function hull(r: CFrame, len: number, col: Color3, open: boolean)
		p:At(V(9, 0.8, len), r * CF(0, 0, 0), Shade(C.Steel, 0.9)) -- floor
		for _, s in { -1, 1 } do
			p:At(V(0.8, 6, len), r * CF(s * 5.1, 3.2, 0), col, { studs = false })
			p:At(V(0.8, 2.2, len), r * CF(s * 4.5, 7, 0) * ANG(0, 0, s * 0.6), col, { studs = false })
			p:At(V(0.2, 1, len - 0.6), r * CF(s * 5.55, 2.6, 0), C.Orange, { studs = false, deco = true })
			for k = -len / 2 + 2.4, len / 2 - 2, 3.4 do
				p:At(V(0.3, 1.6, 1.6), r * CF(s * 5.5, 5, k), RGB(130, 210, 245), { studs = false, deco = true, mat = GLASS, transp = 0.2 })
			end
		end
		p:At(V(7.6, 0.8, len), r * CF(0, 8, 0), col)
		if not open then
			p:At(V(9.4, 7.6, 0.8), r * CF(0, 4, len / 2), col, { studs = false })
		end
	end
	local front = CF(2, 0.5, -3) * ANG(-0.05, 0.35, 0.05)
	hull(front, 17, C.White, true)
	-- cockpit
	p:At(V(9, 6.4, 3), front * CF(0, 3.2, -9.6), C.White)
	p:At(V(7, 4.6, 2.4), front * CF(0, 2.6, -12), C.Orange)
	p:At(V(7.6, 1.8, 1.4), front * CF(0, 5.6, -10.8), RGB(120, 205, 245), { studs = false, mat = GLASS, transp = 0.25 })
	-- tail half, turned away
	local back = CF(-8, 0.8, 15) * ANG(0.1, -0.5, -0.1)
	hull(back, 11, Shade(C.White, 0.94), true)
	p:At(V(1, 8, 5), back * CF(0, 11, 4) * ANG(-0.25, 0, 0), C.Orange)
	p:At(V(16, 0.8, 4), back * CF(0, 7.6, 4.4), C.White)
	-- wings: one still on, one stuck in the ground
	p:At(V(19, 0.9, 6), front * CF(-14, 6, 0) * ANG(0, 0, 0.22), C.White)
	p:At(V(3, 0.96, 6.1), front * CF(-21.6, 4.35, 0) * ANG(0, 0, 0.22), C.Orange)
	p:At(V(6, 17, 0.9), CF(18, 6.5, 9) * ANG(0.2, 0.5, 0.35), C.White)
	p:At(V(6.1, 3, 1), CF(18, 6.5, 9) * ANG(0.2, 0.5, 0.35) * CF(0, 7.1, 0), C.Orange)
	-- engine with a bent propeller
	local eng = front * CF(-13, 5.4, -3.4) * ANG(0, 0, 0.22)
	p:At(V(3, 3, 5), eng, C.SteelDark)
	p:At(V(0.7, 8, 0.4), eng * CF(0, 0, -2.9) * ANG(0, 0, 0.5), C.Yellow, { studs = false })
	p:At(V(0.7, 7, 0.38), eng * CF(0, 0, -2.88) * ANG(0, 0, 2), C.Yellow, { studs = false })
	p:Fire(-17, 5, -7, 1.3, true)
	-- cargo all over the place
	for _, s in { { 11, -12, 2.6, 0.3 }, { 13, -9, 2, 0.9 }, { 12, -11.4, 1.6, 0.2, 2.6 }, { -4, 6, 2.2, 0.6 }, { 6, 13, 2.6, 0.2 }, { 9, 16, 1.8, 0.8 }, { -17, 9, 2.4, 0.5 } } do
		p:Crate(s[1], s[5] or 0, s[2], s[3], s[4], if rng:NextNumber() < 0.4 then C.Blue else C.Wood)
	end
	local lamp = p:Glow(V(1, 0.4, 2), front * CF(0, 7.4, 2), C.Red)
	p:Light(lamp, C.Red, 18, 1.2)
	return { Chest = front * CF(0, 0.4, -5) * ANG(0, math.pi, 0), Doors = { V(-14, 0, 6), V(16, 0, 2), V(4, 0, 20) } }
end

function Build.Temple(p: any, _rng: Random)
	-- three steps up, with real stairs on the front
	for k = 0, 2 do
		local w = 17 - k * 3.6
		p:Box(-w, k * 3.4, -w + 3, w, k * 3.4 + 3.4, w + 3, ({ C.StoneDark, C.Stone, C.StoneLight })[k + 1])
		p:Box(-w - 0.3, k * 3.4 + 2.5, -w + 2.7, w + 0.3, k * 3.4 + 3.1, w + 3.3, Shade(C.Stone, 0.7), { studs = false })
		for _, s in { -1, 1 } do -- moss
			p:Box(s * w - 1.6, k * 3.4 + 3.4, w - 3 + k, s * w + 0.35, k * 3.4 + 3.75, w + 3.3, C.Moss)
		end
	end
	for k = 0, 10 do
		p:Box(-4, 0, -14.6 + k * 0.93 - 3.6, 4, (k + 1) * 0.93, -14.6 + (k + 1) * 0.93 - 3.6 + 0.02, if k % 2 == 0 then C.StoneLight else C.Stone)
	end
	p:Box(-4, 0, -8.1, 4, 10.2, -6, C.StoneLight)
	for _, s in { -1, 1 } do
		p:Box(s * 5 - 1, 0, -19, s * 5 + 1, 5.4, -6.4, C.StoneDark)
		-- a stone dino head on each side of the stairs
		local h = CF(s * 5, 5.4, -17)
		p:At(V(2.6, 2.4, 2.6), h * CF(0, 1.2, 0.6), C.StoneLight, { studs = false })
		p:At(V(2, 1.3, 2.2), h * CF(0, 1.1, -1.6), C.StoneLight)
		p:At(V(1.9, 0.5, 2), h * CF(0, 0.1, -1.4), C.Stone, { studs = false })
		p:Glow(V(0.4, 0.5, 0.5), h * CF(-1.2, 1.7, -0.3), C.Gold)
		p:Glow(V(0.4, 0.5, 0.5), h * CF(1.2, 1.7, -0.3), C.Gold)
	end
	-- pillars and a broken roof with a golden skull
	for _, o in { { -7, -3 }, { 7, -3 }, { -7, 9.6 }, { 7, 9.6 } } do
		p:Drum(o[1], 10.2, o[2], 2.6, 7.4, C.Stone)
		p:Box(o[1] - 1.7, 17.6, o[2] - 1.7, o[1] + 1.7, 18.4, o[2] + 1.7, C.Gold)
	end
	p:Box(-9.4, 18.4, -5.4, 9.4, 20.2, -0.6, C.StoneDark)
	p:Box(-9.4, 18.4, 7.4, 4, 20.2, 12, C.StoneDark)
	p:Box(-9.4, 18.4, -0.6, -5, 20.2, 7.4, C.Stone)
	p:Box(-9.7, 19, -5.7, 9.7, 19.6, -5.3, C.Gold, { studs = false })
	local s = CF(0, 20.2, -3.4)
	-- a T-Rex skull: tall back, long snout with a step, open jaw full of teeth, deep dark holes
	p:At(V(6, 4.6, 4.4), s * CF(0, 4, 2), C.Gold)
	p:At(V(7, 1.2, 2), s * CF(0, 6, 2.2), C.GoldDark)
	p:At(V(4.8, 3, 3.4), s * CF(0, 3.7, -1.7), C.Gold)
	p:At(V(4, 2.3, 3.6), s * CF(0, 3.3, -5), C.Gold)
	p:At(V(2.6, 0.7, 2.4), s * CF(0, 4.7, -4.6), C.GoldDark)
	p:At(V(4.4, 1, 9.4), s * CF(0, 0.9, -2) * ANG(-0.13, 0, 0), C.GoldDark)
	for _, x in { -1, 1 } do
		p:At(V(0.7, 2.2, 1.3), s * CF(x * 2.4, 2, 1.6), C.GoldDark, { studs = false })
		p:At(V(0.7, 2, 1.9), s * CF(x * 2.85, 4.5, 1.1), C.Ink, { studs = false, deco = true })
		p:Glow(V(0.6, 0.8, 0.8), s * CF(x * 3, 4.4, 1), C.Red)
		p:At(V(0.6, 1.3, 1.5), s * CF(x * 2.25, 4, -1.8), C.Ink, { studs = false, deco = true })
		p:At(V(0.5, 0.7, 0.8), s * CF(x * 1.95, 3.9, -6), C.Ink, { studs = false, deco = true })
		for k = 0, 4 do
			p:Trim(V(0.55, if k % 2 == 0 then 1.4 else 0.9, 0.55), s * CF(x * 1.75, 1.95, -6.3 + k * 1.3), C.White)
			if k < 4 then
				p:Trim(V(0.45, 0.8, 0.45), s * CF(x * 1.75, 1.55, -5.8 + k * 1.3), C.White)
			end
		end
	end
	for x = -1, 1 do
		p:Trim(V(0.55, 1.2, 0.5), s * CF(x * 1.1, 1.9, -6.6), C.White)
	end
	-- glowing footprints on the walls
	for _, q in { { -11, 1.6 }, { 11, 1.6 }, { -10, 5 }, { 10, 5 } } do
		local z = if q[2] < 3 then -14.1 else -10.5
		for k = -1, 1 do
			p:Glow(V(0.5, 1.1, 0.16), CF(q[1] + k * 0.75, q[2] + 0.3, z) * ANG(0, 0, -k * 0.35), C.Teal)
		end
		p:Glow(V(1.1, 0.8, 0.16), CF(q[1], q[2] - 0.6, z), C.Teal)
	end
	p:Torch(-13, -19, 5)
	p:Torch(13, -19, 5)
	return { Chest = CF(0, 10.2, 5), Doors = { V(-20, 0, 8), V(20, 0, 8), V(0, 0, -23) } }
end

function Build.Tower(p: any, _rng: Random)
	-- four legs with cross braces
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			p:Bar(V(x * 7, -0.5, 8 + z * 7), V(x * 5, 25, 8 + z * 5), 1.4, C.WoodDark, { studs = false })
		end
		for k = 0, 2 do
			local y = 1 + k * 8
			p:Bar(V(x * 6.9, y, 1.4), V(x * 5.8, y + 7.6, 14), 0.7, C.Wood, { studs = false })
			p:Bar(V(-6.6 * x, y, 8 + 6.8), V(5.8 * x, y + 7.6, 8 + 6), 0.7, C.Wood, { studs = false })
		end
	end
	-- lookout
	p:Box(-8, 25, 0, 8, 26, 5.2, C.WoodLight)
	p:Box(-8, 25, 5.2, 8, 25.98, 16, C.WoodLight)
	for _, w in { { -8, 0, 8, 0.7 }, { -8, 15.3, 8, 16 }, { -8, 0.7, -7.3, 15.3 }, { 7.3, 0.7, 8, 15.3 } } do
		if w[2] == 0 then -- gap for the ladder
			p:Box(-8, 26, 0, -2, 28.4, 0.7, C.Wood)
			p:Box(2, 26, 0, 8, 28.4, 0.7, C.Wood)
		else
			p:Box(w[1], 26, w[2], w[3], 28.4, w[4], C.Wood)
		end
	end
	for _, o in { { -7.4, 0.6 }, { 7.4, 0.6 }, { -7.4, 15.4 }, { 7.4, 15.4 } } do
		p:Box(o[1] - 0.4, 28.4, o[2] - 0.4, o[1] + 0.4, 33, o[2] + 0.4, C.WoodDark, { studs = false })
	end
	for k = 0, 3 do
		local w = 9.4 - k * 2.3
		p:Box(-w, 33 + k * 1.3, 8 - w, w, 34.3 + k * 1.3, 8 + w, if k % 2 == 0 then C.Green else Shade(C.Green, 1.12))
	end
	local truss = Instance.new("TrussPart")
	truss.Anchored = true
	truss.Size = V(2, 28, 2)
	truss.Color = C.WoodLight
	truss.CFrame = p.O * CF(0, 14, -1.2)
	truss.Name = "Ladder"
	truss.Parent = p.Model
	-- searchlight
	p:At(V(2.4, 2.4, 2.6), CF(5, 30, 1) * ANG(-0.4, 0.4, 0), C.SteelDark)
	local spot = p:Glow(V(1.9, 1.9, 0.3), CF(5, 30, 1) * ANG(-0.4, 0.4, 0) * CF(0, 0, -1.4), C.Yellow)
	local sl = Instance.new("SpotLight")
	sl.Range, sl.Angle, sl.Brightness, sl.Color, sl.Face = 60, 60, 2, C.Yellow, Enum.NormalId.Front
	sl.Parent = spot
	p:Box(-0.25, 38, 7.75, 0.25, 44, 8.25, C.Steel, { studs = false })
	p:Box(0.25, 41, 7.9, 4.6, 43.8, 8.1, C.Orange, { studs = false, deco = true })
	-- ranger hut under it
	p:Box(-14, 0, -2, -7.8, 6, 6, C.Wood)
	p:Box(-14.6, 6, -2.8, -7.2, 7, 6.8, C.Green)
	p:Box(-13.8, 7, -1.6, -8, 7.9, 5.6, Shade(C.Green, 1.12))
	p:Box(-12.4, 0, -2.3, -9.8, 4.6, -1.9, C.WoodDark, { studs = false })
	p:Glow(V(0.3, 1.8, 2), CF(-7.7, 3.6, 2), C.Yellow)
	-- sandbags in front
	for _, s in { { -9, -12, 0.4 }, { 9, -12, -0.4 }, { 0, -15, 0 } } do
		local r = CF(s[1], 0, s[2]) * ANG(0, s[3], 0)
		for row = 0, 2 do
			for k = -1, 1 do
				p:At(V(2.3, 1, 1.7), r * CF(k * 2.4 + row % 2 * 1.1, 0.5 + row * 0.95, 0), if (k + row) % 2 == 0 then C.BoneDark else Shade(C.BoneDark, 0.88), { studs = false })
			end
		end
	end
	p:Crate(12, 0, 6, 2.6, 0.2)
	p:Crate(12.4, 0, 9.4, 2, 0.7, C.Red)
	p:Crate(11.8, 2.6, 6, 1.7, 0.6)
	p:Torch(-5, -9, 5)
	p:Torch(5, -9, 5)
	return { Chest = CF(0, 0, 8), Small = CF(4, 26, 12) * ANG(0, 0.8, 0), Doors = { V(-19, 0, 10), V(19, 0, 4), V(0, 0, 22) } }
end

function Build.Crystals(p: any, rng: Random)
	-- a cave of dark rock with amber growing out of it
	for i = 0, 10 do
		local a = -0.5 + i / 10 * (math.pi + 1)
		local h = 9 + math.sin(i / 10 * math.pi) * 9
		p:Boulder(math.cos(a) * 18, 3 + math.sin(a) * 16, 9, h, rng:NextNumber(0, 1.5), if i % 2 == 0 then RGB(92, 80, 92) else RGB(76, 68, 82))
	end
	-- the roof
	p:Box(-14, 13, 4, 14, 16.4, 20, RGB(92, 80, 92))
	p:Box(-10, 16.4, 7, 11, 19, 19, RGB(76, 68, 82))
	p:Box(-6, 19, 9, 5, 20.6, 17, C.Moss)
	local function crystal(cf: CFrame, w: number, h: number, bright: boolean)
		p:At(V(w, h, w), cf * CF(0, h / 2, 0), if bright then C.Amber else C.AmberDark, { studs = false, mat = NEON, name = "Crystal" })
		p:At(V(w * 0.6, h * 0.16, w * 0.6), cf * CF(0, h * 1.08, 0), C.Yellow, { studs = false, mat = NEON, deco = true })
	end
	for i, k in { { -11, 8, 2.4, 9, 0.25 }, { -8.6, 11, 1.6, 6, 0.1 }, { 11, 9, 2.6, 10, -0.28 }, { 8.4, 12, 1.7, 6.6, -0.1 }, { -14, -3, 1.6, 5, 0.4 }, { 14, -4, 1.8, 5.6, -0.4 }, { -4, 15.6, 1.8, 7, 0.1 }, { 4.6, 15.8, 1.5, 5.4, -0.15 } } do
		crystal(CF(k[1], -0.6, k[2]) * ANG(0, i * 0.7, 0) * ANG(0, 0, k[5]), k[3], k[4], i % 2 == 1)
	end
	for _, k in { { -5, 12.8, 8 }, { 3, 12.8, 11 }, { 7, 12.8, 6.4 } } do -- hanging ones
		p:Glow(V(1.1, 3.4, 1.1), CF(k[1], k[2] - 1.4, k[3]) * ANG(0, k[1], 0.08), C.Amber)
	end
	-- the famous one: a block of amber with a mosquito in it
	p:Drum(0, 0, 11, 6.4, 1.4, C.StoneDark)
	p:At(V(4, 5, 4), CF(0, 4, 11) * ANG(0, 0.5, 0), C.Amber, { studs = false, mat = GLASS, transp = 0.35 })
	p:Trim(V(0.6, 0.6, 1.8), CF(0, 4.2, 11) * ANG(0.2, 0.9, 0), C.Ink)
	for _, s in { -1, 1 } do
		p:Trim(V(1.4, 0.1, 0.6), CF(s * 0.8, 4.6, 11.2) * ANG(0, 0.9, s * 0.4), C.White)
		p:Trim(V(0.1, 1.2, 0.1), CF(s * 0.5, 3.6, 11) * ANG(0, 0, s * 0.5), C.Ink)
	end
	local glow = p:Glow(V(0.4, 0.4, 0.4), CF(0, 8.4, 9), C.Amber)
	p:Light(glow, C.Amber, 34, 1.8)
	-- mine rails with a cart
	for _, x in { 4.6, 7 } do
		p:Box(x - 0.2, 0.3, -18, x + 0.2, 0.7, 8, C.Steel, { studs = false })
	end
	for z = -17.4, 7, 2.2 do
		p:Box(3.8, 0.02, z - 0.4, 7.8, 0.3, z + 0.4, C.WoodDark, { studs = false })
	end
	p:Box(3.9, 1.3, -10, 7.7, 1.8, -4.6, C.SteelDark)
	for _, w in { { 3.9, -10, 4.4, -4.6 }, { 7.2, -10, 7.7, -4.6 }, { 4.4, -10, 7.2, -9.5 }, { 4.4, -5.1, 7.2, -4.6 } } do
		p:Box(w[1], 1.8, w[2], w[3], 3.9, w[4], C.Rust, { studs = false })
	end
	p:Glow(V(2.6, 1.6, 4.2), CF(5.8, 2.9, -7.3), C.AmberDark)
	for _, w in { { 4.3, -9 }, { 7.3, -9 }, { 4.3, -5.6 }, { 7.3, -5.6 } } do
		p:Box(w[1] - 0.3, 0.7, w[2] - 0.7, w[1] + 0.3, 1.9, w[2] + 0.7, C.Ink, { studs = false })
	end
	p:Torch(-8, -12, 5)
	return { Chest = CF(-5, 0, 6) * ANG(0, -0.4, 0), Doors = { V(-9, 0, -20), V(12, 0, -18), V(0, 0, 2) } }
end

function Build.Lab(p: any, _rng: Random)
	-- floor and walls of white panels, open in front, half the roof gone
	p:Box(-15, 0, -8, 15, 0.8, 16, C.White)
	p:Box(-15.4, 0, -8.4, 15.4, 0.5, 16.4, C.Purple, { studs = false })
	for _, w in { { -15, 15, -11, 16, 9 }, { -11, 15, -4, 16, 9 }, { -4, 15, 4, 16, 9 }, { 4, 15, 11, 16, 7 }, { 11, 15, 15, 16, 5 }, { -15, 8, -14, 15, 9 }, { -15, -1, -14, 8, 7.5 }, { 14, 7, 15, 15, 5 }, { 14, -2, 15, 7, 3 } } do
		p:Box(w[1], 0.8, w[2], w[3], w[5], w[4], C.White, { studs = false })
		p:Box(w[1] - 0.06, 2.6, w[2] - 0.06, w[3] + 0.06, 3.4, w[4] + 0.06, C.Purple, { studs = false, deco = true })
	end
	p:Box(-15.4, 9, 6, 1, 10, 16.4, Shade(C.White, 0.92))
	p:At(V(8, 1, 9), CF(6, 6.6, 11) * ANG(0.1, 0, -0.55), Shade(C.White, 0.92))
	-- the DNA tank
	p:Drum(0, 0.8, 9, 7, 1.4, C.SteelDark)
	p:Drum(0, 11.4, 9, 7, 1.2, C.SteelDark)
	p:At(V(4.6, 9.2, 4.6), CF(0, 6.8, 9), RGB(214, 170, 255), { studs = false, mat = GLASS, transp = 0.7 })
	for k = 0, 9 do
		local a, y = k * 0.62, 2.8 + k * 0.86
		local x, z = math.cos(a) * 1.4, math.sin(a) * 1.4
		p:Glow(V(0.8, 0.8, 0.8), CF(x, y, 9 + z), C.DNA)
		p:Glow(V(0.8, 0.8, 0.8), CF(-x, y, 9 - z), C.Teal)
		p:Trim(V(2.4, 0.22, 0.22), CF(0, y, 9) * ANG(0, -a, 0), C.White)
	end
	local glow = p:Glow(V(1, 0.2, 1), CF(0, 11.3, 9), C.DNA)
	p:Light(glow, C.DNA, 32, 1.8)
	-- broken pods with green goo
	for _, x in { -10.5, 10 } do
		p:Drum(x, 0.8, 11, 4.4, 1, C.SteelDark)
		p:At(V(3, 4.6, 0.3), CF(x, 4, 12.4), RGB(180, 255, 200), { studs = false, mat = GLASS, transp = 0.5 })
		p:At(V(0.3, 3, 2.4), CF(x + 1.5, 3.2, 11.2), RGB(180, 255, 200), { studs = false, mat = GLASS, transp = 0.5 })
		p:Glow(V(3.4, 0.2, 3.2), CF(x, 1.86, 11), C.Goo)
		p:Glow(V(2.4, 0.12, 5), CF(x, 0.88, 6.6) * ANG(0, 0.2, 0), C.Goo)
		p:Glow(V(4, 0.1, 2.4), CF(x + 0.6, 0.87, 4), C.Goo)
	end
	-- desks with screens
	for i, d in { { -11, 1, 1.57 }, { 10.6, 1, -1.57 } } do
		local r = CF(d[1], 0.8, d[2]) * ANG(0, d[3], 0)
		p:At(V(6, 0.5, 2.4), r * CF(0, 2.6, 0), C.Navy)
		p:At(V(0.5, 2.4, 2), r * CF(-2.4, 1.2, 0), C.SteelDark, { studs = false })
		p:At(V(0.5, 2.4, 2), r * CF(2.4, 1.2, 0), C.SteelDark, { studs = false })
		for _, x in { -1.5, 1.5 } do
			p:At(V(2.4, 1.8, 0.4), r * CF(x, 4, 0.5) * ANG(0, 0, if i == 1 and x > 0 then 0.3 else 0), C.Ink, { studs = false })
			p:Glow(V(2, 1.4, 0.1), r * CF(x, 4, 0.26) * ANG(0, 0, if i == 1 and x > 0 then 0.3 else 0), if x > 0 then C.Red else C.Teal)
		end
	end
	-- claw marks on the back wall
	for k = 0, 2 do
		p:Trim(V(0.4, 4.4, 0.16), CF(-8 + k * 1.2, 5.6, 14.94) * ANG(0, 0, 0.4), C.Ink)
	end
	-- dish
	p:Box(-9, 10, 12, -8, 14, 13, C.Steel, { studs = false })
	p:At(V(6, 1, 6), CF(-8.5, 15, 12) * ANG(-0.7, 0, 0), C.White)
	p:At(V(4, 0.6, 4), CF(-8.5, 15.4, 11.6) * ANG(-0.7, 0, 0), C.Purple)
	p:Torch(-11, -14, 5)
	p:Torch(11, -14, 5)
	return { Chest = CF(0, 0.8, 1.5), Doors = { V(-20, 0, 4), V(20, 0, 2), V(0, 0, -22) } }
end

function RunProps.Landmark(id: string, parent: Instance, cf: CFrame, rng: Random): { [string]: any }
	local p = pen(parent, "Landmark_" .. id, cf)
	local info = Build[id](p, rng)
	namePost(p, id, -9.5, -23, 0.25)
	return { Model = p.Model, Chest = cf * info.Chest, Small = info.Small and cf * info.Small, Doors = (function()
		local out = {}
		for _, d in info.Doors do
			table.insert(out, cf * d)
		end
		return out
	end)() }
end

return RunProps
