-- ClassGear (v142): the hat, face piece, armband and hip item each class wears.
-- Shared: ClassService welds it onto your real character when your class changes, and the class
-- picker (UI.ClassPicker) puts it on the copy of you standing on the stand. Plain blocky parts: no
-- lights, no scripts, massless, not collidable and not hittable (tag ShotIgnore). The back (backpack)
-- and chest (armour) stay free. The Ranger, the starter class, keeps the classic look.
-- While a class hat is on, your avatar's own hats are hidden (hair stays); they come back with a
-- class that has no hat.
-- v151: every set redrawn bigger and chunkier (stacked blocks, light tops, dark trims, pixel-round
-- parts) and outlined in black like the rest of the gear (tag Ink).

local CollectionService = game:GetService("CollectionService")

local ClassGear = {}

type Piece = { At: string, Size: Vector3, CF: CFrame, Color: Color3, Kind: string?, Mat: Enum.Material?, Wrap: boolean? }

local INK = Color3.fromRGB(34, 26, 24)
local BONE = Color3.fromRGB(240, 230, 204)
local LEATHER = Color3.fromRGB(105, 66, 40)
local GOLD = Color3.fromRGB(235, 185, 60)
local STEEL = Color3.fromRGB(165, 170, 180)
local NEON = Enum.Material.Neon

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local FACING = A(0, math.pi / 2, 0) -- a cylinder lying along Z: a disc facing forward
local UPRIGHT = A(0, 0, math.pi / 2) -- a cylinder standing up
local rad = math.rad

-- Anchors (piece.At):
--   Head   the top centre of the head (front = -Z)
--   Arm    the middle of the left upper arm; Wrap pieces add their X/Z to the arm's own size
--   ArmOut the outside face of the left upper arm
--   Hip    the right side of the lower torso
local function p(at: string, size: Vector3, cf: CFrame, color: Color3, kind: string?, mat: Enum.Material?): Piece
	return { At = at, Size = size, CF = cf, Color = color, Kind = kind, Mat = mat }
end

-- a horn / tooth / flame: two wedges back to back, pointing +Y of cf
local function spike(list: { Piece }, at: string, cf: CFrame, t: number, w: number, h: number, color: Color3, mat: Enum.Material?)
	table.insert(list, p(at, V(t, h, w / 2), cf * C(0, h / 2, -w / 4), color, "Wedge", mat))
	table.insert(list, p(at, V(t, h, w / 2), cf * C(0, h / 2, w / 4) * A(0, math.pi, 0), color, "Wedge", mat))
end

local GEAR: { [string]: { Piece } } = {}
GEAR.Ranger = {}

-- v151 builders: the gear is chunkier now and made of stacked blocks with a light top and a dark
-- trim (cartoon shading), "pixel round" crossed boxes instead of cylinders, and a black ink outline
-- (the model is tagged Ink).
local function box(L: { Piece }, at: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?)
	table.insert(L, p(at, size, cf, color, nil, mat))
end
-- round bar along cf's Z (two crossed boxes)
local function round(L: { Piece }, at: string, len: number, d: number, cf: CFrame, color: Color3, mat: Enum.Material?)
	box(L, at, V(d, d * 0.62, len), cf, color, mat)
	box(L, at, V(d * 0.62, d, len), cf, color, mat)
end
-- big round thing along cf's Z (three crossed boxes)
local function drum(L: { Piece }, at: string, len: number, d: number, cf: CFrame, color: Color3, mat: Enum.Material?)
	box(L, at, V(d * 0.84, d * 0.84, len), cf, color, mat)
	box(L, at, V(d, d * 0.54, len), cf, color, mat)
	box(L, at, V(d * 0.54, d, len), cf, color, mat)
end
-- a flat ring of n blocks round cf's Y axis
local function ring(L: { Piece }, at: string, cf: CFrame, r: number, n: number, t: number, h: number, color: Color3, mat: Enum.Material?)
	local seg = 2 * r * math.tan(math.pi / n) + t * 0.35
	for i = 0, n - 1 do
		box(L, at, V(seg, h, t), cf * A(0, i * 2 * math.pi / n, 0) * C(0, 0, -r), color, mat)
	end
end
-- a rounded crown: three stacked blocks, the top one lighter
local function dome(L: { Piece }, w: number, d: number, y: number, h: number, color: Color3, top: Color3)
	box(L, "Head", V(w, h * 0.56, d), C(0, y + h * 0.28, 0), color)
	box(L, "Head", V(w * 0.84, h * 0.28, d * 0.85), C(0, y + h * 0.7, 0), color)
	box(L, "Head", V(w * 0.6, h * 0.18, d * 0.62), C(0, y + h * 0.93, 0), top)
end

do -- Field Medic: white cap with a big red cross, red-cross armband, first-aid kit on the hip
	local L: { Piece } = {}
	local WHITE = Color3.fromRGB(250, 250, 247)
	local SHADE = Color3.fromRGB(214, 222, 232)
	local RED = Color3.fromRGB(228, 46, 52)
	dome(L, 1.36, 1.36, -0.26, 0.66, WHITE, WHITE)
	box(L, "Head", V(1.4, 0.18, 1.4), C(0, -0.2, 0), RED)
	box(L, "Head", V(1.46, 0.1, 0.5), C(0, -0.26, -0.82), SHADE) -- little peak
	box(L, "Head", V(0.46, 0.15, 0.08), C(0, 0.08, -0.7), RED)
	box(L, "Head", V(0.15, 0.46, 0.08), C(0, 0.08, -0.7), RED)
	-- head mirror on the left of the band
	drum(L, "Head", 0.08, 0.4, C(-0.5, -0.2, -0.74), Color3.fromRGB(150, 156, 168))
	drum(L, "Head", 0.05, 0.28, C(-0.5, -0.2, -0.79), Color3.fromRGB(215, 236, 250))
	table.insert(L, { At = "Arm", Wrap = true, Size = V(0.12, 0.42, 0.12), CF = C(0, 0.1, 0), Color = WHITE })
	box(L, "ArmOut", V(0.06, 0.3, 0.1), C(0.02, 0.1, 0), RED)
	box(L, "ArmOut", V(0.06, 0.1, 0.3), C(0.02, 0.1, 0), RED)
	box(L, "Hip", V(0.44, 0.64, 0.86), C(0.22, -0.4, 0), WHITE)
	box(L, "Hip", V(0.46, 0.16, 0.88), C(0.22, -0.12, 0), RED)
	box(L, "Hip", V(0.46, 0.08, 0.88), C(0.22, -0.7, 0), SHADE)
	box(L, "Hip", V(0.06, 0.32, 0.11), C(0.46, -0.44, 0), RED)
	box(L, "Hip", V(0.06, 0.11, 0.32), C(0.46, -0.44, 0), RED)
	box(L, "Hip", V(0.14, 0.1, 0.4), C(0.22, 0.0, 0), Color3.fromRGB(70, 70, 78))
	GEAR.FieldMedic = L
end

do -- Wrangler: tall cowboy hat with curled brim and a gold buckle, red neck bandana, lasso
	local L: { Piece } = {}
	local HAT = Color3.fromRGB(190, 120, 62)
	local HAT_D = Color3.fromRGB(142, 86, 42)
	local HAT_L = Color3.fromRGB(214, 150, 88)
	local BAND = Color3.fromRGB(58, 34, 22)
	local ROPE = Color3.fromRGB(226, 190, 126)
	local ROPE_D = Color3.fromRGB(176, 136, 80)
	local SCARF = Color3.fromRGB(214, 52, 46)
	box(L, "Head", V(2.0, 0.13, 2.1), C(0, -0.16, 0), HAT_D)
	for _, s in { -1, 1 } do
		box(L, "Head", V(0.42, 0.13, 2.04), C(s * 1.15, -0.03, 0), HAT_D)
		box(L, "Head", V(0.3, 0.13, 1.9), C(s * 1.36, 0.11, 0) * A(0, 0, rad(30 * s)), HAT_D)
	end
	box(L, "Head", V(1.26, 0.72, 1.26), C(0, 0.24, 0), HAT)
	for _, s in { -1, 1 } do
		box(L, "Head", V(0.48, 0.16, 1.12), C(s * 0.31, 0.66, 0), HAT_L)
	end
	box(L, "Head", V(1.3, 0.2, 1.3), C(0, -0.02, 0), BAND)
	box(L, "Head", V(0.3, 0.22, 0.08), C(0, -0.02, -0.67), GOLD)
	box(L, "Head", V(0.14, 0.1, 0.09), C(0, -0.02, -0.68), BAND)
	-- neck bandana
	box(L, "Head", V(1.0, 0.18, 0.96), C(0, -1.18, 0), SCARF)
	box(L, "Head", V(0.66, 0.18, 0.12), C(0, -1.3, -0.48), SCARF)
	box(L, "Head", V(0.32, 0.16, 0.12), C(0, -1.44, -0.5), SCARF)
	-- lasso: two rope rings on the hip
	local lasso = C(0.14, -0.46, 0) * A(0, 0, -math.pi / 2)
	ring(L, "Hip", lasso, 0.42, 10, 0.15, 0.16, ROPE)
	ring(L, "Hip", lasso * C(0, 0.06, 0), 0.28, 8, 0.12, 0.14, ROPE_D)
	box(L, "Hip", V(0.24, 0.24, 0.24), C(0.16, -0.02, 0), ROPE)
	GEAR.Wrangler = L
end

do -- Paleo-Engineer: round yellow hard hat with a headlamp, goggles on the brow, big wrench
	local L: { Piece } = {}
	local YEL = Color3.fromRGB(252, 204, 40)
	local YEL_L = Color3.fromRGB(255, 228, 110)
	local YEL_D = Color3.fromRGB(226, 166, 20)
	local DARK = Color3.fromRGB(50, 50, 58)
	dome(L, 1.42, 1.46, -0.22, 0.8, YEL, YEL_L)
	box(L, "Head", V(0.28, 0.18, 1.5), C(0, 0.46, 0), YEL_D)
	box(L, "Head", V(1.56, 0.11, 1.78), C(0, -0.2, -0.1), YEL_D)
	box(L, "Head", V(0.48, 0.36, 0.18), C(0, 0.12, -0.78), DARK)
	box(L, "Head", V(0.34, 0.24, 0.05), C(0, 0.12, -0.88), Color3.fromRGB(255, 248, 210), NEON)
	box(L, "Head", V(1.3, 0.14, 1.3), C(0, -0.38, 0), Color3.fromRGB(42, 38, 38))
	for _, s in { -1, 1 } do
		box(L, "Head", V(0.42, 0.32, 0.14), C(s * 0.27, -0.4, -0.68), Color3.fromRGB(214, 120, 40))
		box(L, "Head", V(0.28, 0.2, 0.05), C(s * 0.27, -0.4, -0.76), Color3.fromRGB(120, 215, 240))
	end
	-- wrench
	box(L, "Hip", V(0.11, 0.92, 0.2), C(0.08, -0.52, -0.14), STEEL)
	box(L, "Hip", V(0.11, 0.3, 0.5), C(0.08, 0.04, -0.14), STEEL)
	for _, z in { -0.32, 0.04 } do
		box(L, "Hip", V(0.11, 0.24, 0.14), C(0.08, 0.28, z), STEEL)
	end
	box(L, "Hip", V(0.13, 0.36, 0.24), C(0.08, -0.82, -0.14), Color3.fromRGB(210, 60, 50))
	-- tool pouch
	box(L, "Hip", V(0.34, 0.42, 0.46), C(0.17, -0.32, 0.26), LEATHER)
	box(L, "Hip", V(0.36, 0.14, 0.48), C(0.17, -0.14, 0.26), Color3.fromRGB(80, 50, 30))
	GEAR.PaleoEngineer = L
end

do -- Tracker: floppy bucket hat with a feather, face bandana, binoculars
	local L: { Piece } = {}
	local OLIVE = Color3.fromRGB(106, 136, 66)
	local OLIVE_D = Color3.fromRGB(80, 106, 48)
	local OLIVE_L = Color3.fromRGB(134, 164, 88)
	local TEAL = Color3.fromRGB(44, 104, 84)
	local TEAL_D = Color3.fromRGB(32, 78, 62)
	dome(L, 1.36, 1.36, -0.22, 0.66, OLIVE, OLIVE_L)
	box(L, "Head", V(1.86, 0.1, 1.86), C(0, -0.18, 0), OLIVE_D)
	box(L, "Head", V(1.86, 0.1, 0.32), C(0, -0.22, -1.04) * A(rad(-14), 0, 0), OLIVE_D)
	box(L, "Head", V(1.86, 0.1, 0.32), C(0, -0.24, 1.04) * A(rad(22), 0, 0), OLIVE_D)
	box(L, "Head", V(0.32, 0.1, 1.86), C(1.04, -0.25, 0) * A(0, 0, rad(-24)), OLIVE_D)
	box(L, "Head", V(0.32, 0.1, 1.86), C(-1.04, -0.25, 0) * A(0, 0, rad(24)), OLIVE_D)
	box(L, "Head", V(1.4, 0.14, 1.4), C(0, -0.1, 0), Color3.fromRGB(74, 52, 32))
	local feather = C(0.72, -0.06, 0.22) * A(rad(-20), 0, rad(-16))
	spike(L, "Head", feather, 0.08, 0.32, 1.0, Color3.fromRGB(240, 100, 48))
	spike(L, "Head", feather * C(0, 0.72, 0), 0.09, 0.22, 0.36, Color3.fromRGB(255, 214, 70))
	box(L, "Head", V(1.28, 0.34, 1.28), C(0, -0.98, 0), TEAL)
	box(L, "Head", V(0.3, 0.28, 0.16), C(0, -0.86, 0.7), TEAL_D)
	for _, s in { -1, 1 } do
		box(L, "Head", V(0.13, 0.4, 0.07), C(s * 0.11, -1.1, 0.76) * A(0, 0, rad(14 * s)), TEAL_D)
	end
	-- binoculars
	local GUN = Color3.fromRGB(52, 56, 64)
	for _, z in { -0.18, 0.18 } do
		round(L, "Hip", 0.58, 0.3, C(0.17, -0.44, z) * A(rad(90), 0, 0), GUN)
		box(L, "Hip", V(0.22, 0.05, 0.2), C(0.17, -0.74, z), Color3.fromRGB(120, 210, 240))
		box(L, "Hip", V(0.34, 0.12, 0.3), C(0.17, -0.18, z), Color3.fromRGB(36, 38, 44))
	end
	box(L, "Hip", V(0.2, 0.16, 0.4), C(0.17, -0.36, 0), Color3.fromRGB(36, 38, 44))
	box(L, "Hip", V(0.07, 0.36, 0.07), C(0.1, -0.02, 0), LEATHER)
	GEAR.Tracker = L
end

do -- Pyro-Vulcanist: welding helmet with a glowing visor slit and a big flame crest, fuel tank
	local L: { Piece } = {}
	local RED = Color3.fromRGB(196, 62, 36)
	local RED_D = Color3.fromRGB(148, 42, 24)
	local RED_L = Color3.fromRGB(226, 96, 58)
	local DARK = Color3.fromRGB(54, 46, 46)
	local FIRE = Color3.fromRGB(255, 120, 30)
	local FIRE_Y = Color3.fromRGB(255, 212, 60)
	dome(L, 1.38, 1.4, -0.22, 0.72, RED, RED_L)
	box(L, "Head", V(1.42, 0.14, 1.44), C(0, -0.2, 0), RED_D)
	box(L, "Head", V(1.2, 0.7, 0.16), C(0, -0.6, -0.7), DARK)
	box(L, "Head", V(0.9, 0.16, 0.06), C(0, -0.54, -0.79), FIRE, NEON)
	for _, s in { -1, 1 } do
		box(L, "Head", V(0.14, 0.28, 0.28), C(s * 0.69, -0.3, -0.46), DARK)
	end
	local crest = C(0, 0.4, 0.1) * A(rad(-12), 0, 0)
	spike(L, "Head", crest, 0.16, 0.72, 0.78, FIRE, NEON)
	spike(L, "Head", crest * C(0, 0, 0.02), 0.2, 0.4, 0.48, FIRE_Y, NEON)
	spike(L, "Head", C(0, 0.38, -0.36) * A(rad(-20), 0, 0), 0.14, 0.42, 0.46, FIRE, NEON)
	spike(L, "Head", C(0, 0.36, 0.52) * A(rad(10), 0, 0), 0.14, 0.38, 0.4, FIRE, NEON)
	-- fuel tank
	local tank = C(0.27, -0.46, 0) * A(rad(90), 0, 0)
	drum(L, "Hip", 0.82, 0.56, tank, Color3.fromRGB(214, 46, 36))
	drum(L, "Hip", 0.14, 0.6, tank * C(0, 0, -0.16), FIRE_Y)
	round(L, "Hip", 0.16, 0.26, C(0.27, -0.0, 0) * A(rad(90), 0, 0), DARK)
	box(L, "Hip", V(0.08, 0.08, 0.32), C(0.27, 0.06, -0.14), DARK)
	GEAR.PyroVulcanist = L
end

do -- Apex Hunter: pith helmet with trophy teeth on the band, big hunting knife
	local L: { Piece } = {}
	local KHAKI = Color3.fromRGB(216, 196, 146)
	local KHAKI_L = Color3.fromRGB(234, 218, 172)
	local KHAKI_D = Color3.fromRGB(186, 164, 114)
	local BAND = Color3.fromRGB(110, 68, 38)
	dome(L, 1.36, 1.42, -0.2, 0.86, KHAKI, KHAKI_L)
	box(L, "Head", V(0.22, 0.14, 0.22), C(0, 0.7, 0), KHAKI_D)
	box(L, "Head", V(1.84, 0.11, 2.0), C(0, -0.18, 0), KHAKI_D)
	box(L, "Head", V(1.34, 0.11, 0.42), C(0, -0.22, -1.1) * A(rad(-14), 0, 0), KHAKI_D)
	box(L, "Head", V(1.4, 0.18, 1.46), C(0, -0.08, 0), BAND)
	spike(L, "Head", C(0.74, -0.1, 0.12) * A(0, 0, math.pi), 0.1, 0.24, 0.44, BONE)
	spike(L, "Head", C(0.74, -0.1, -0.18) * A(0, 0, math.pi), 0.1, 0.18, 0.3, BONE)
	-- hunting knife
	box(L, "Hip", V(0.15, 0.84, 0.3), C(0.1, -0.58, 0), LEATHER)
	box(L, "Hip", V(0.16, 0.12, 0.2), C(0.1, -1.04, 0), Color3.fromRGB(70, 44, 28))
	box(L, "Hip", V(0.16, 0.06, 0.32), C(0.1, -0.4, 0), GOLD)
	box(L, "Hip", V(0.2, 0.09, 0.5), C(0.1, -0.12, 0), GOLD)
	box(L, "Hip", V(0.17, 0.4, 0.2), C(0.1, 0.12, 0), BONE)
	box(L, "Hip", V(0.21, 0.11, 0.24), C(0.1, 0.36, 0), GOLD)
	GEAR.ApexHunter = L
end

do -- Chronoshifter: brass goggles with glowing lenses, a floating clock halo with an hourglass,
	-- pocket watch on a chain
	local L: { Piece } = {}
	local BRASS = Color3.fromRGB(218, 168, 70)
	local BRASS_D = Color3.fromRGB(168, 118, 48)
	local CYAN = Color3.fromRGB(70, 232, 255)
	box(L, "Head", V(1.3, 0.18, 1.3), C(0, -0.36, 0), Color3.fromRGB(74, 50, 38))
	for _, s in { -1, 1 } do
		drum(L, "Head", 0.18, 0.44, C(s * 0.26, -0.4, -0.7), BRASS)
		drum(L, "Head", 0.06, 0.3, C(s * 0.26, -0.4, -0.8), CYAN, NEON)
	end
	box(L, "Head", V(0.14, 0.1, 0.1), C(0, -0.4, -0.7), BRASS_D)
	ring(L, "Head", C(0, 0.34, 0), 0.84, 12, 0.13, 0.11, GOLD)
	for i = 0, 3 do
		local a = i * math.pi / 2
		box(L, "Head", V(0.17, 0.17, 0.17), C(math.sin(a) * 0.84, 0.44, math.cos(a) * 0.84) * A(0, a, 0), CYAN, NEON)
	end
	-- hourglass floating above
	box(L, "Head", V(0.38, 0.07, 0.38), C(0, 0.58, 0), BRASS_D)
	box(L, "Head", V(0.38, 0.07, 0.38), C(0, 1.0, 0), BRASS_D)
	box(L, "Head", V(0.22, 0.14, 0.22), C(0, 0.68, 0), CYAN, NEON)
	box(L, "Head", V(0.1, 0.12, 0.1), C(0, 0.79, 0), CYAN, NEON)
	box(L, "Head", V(0.22, 0.14, 0.22), C(0, 0.9, 0), Color3.fromRGB(180, 245, 255))
	for _, s in { -1, 1 } do
		box(L, "Head", V(0.05, 0.4, 0.05), C(s * 0.16, 0.79, 0), BRASS_D)
	end
	-- pocket watch
	local watch = C(0.1, -0.4, 0) * A(0, math.pi / 2, 0)
	drum(L, "Hip", 0.14, 0.66, watch, GOLD)
	drum(L, "Hip", 0.05, 0.5, watch * C(0, 0, -0.08), Color3.fromRGB(248, 242, 226))
	box(L, "Hip", V(0.04, 0.2, 0.04), C(0.21, -0.33, 0), INK)
	box(L, "Hip", V(0.04, 0.04, 0.14), C(0.21, -0.4, 0.06), INK)
	box(L, "Hip", V(0.12, 0.1, 0.12), C(0.1, -0.03, 0), GOLD)
	box(L, "Hip", V(0.05, 0.3, 0.05), C(0.06, 0.14, 0), GOLD)
	GEAR.Chronoshifter = L
end

do -- Beastmaster: a dino skull helmet (snout, eye holes, teeth, curved horns), claw charm + fur pouch
	local L: { Piece } = {}
	local SKULL = Color3.fromRGB(242, 232, 206)
	local SKULL_L = Color3.fromRGB(252, 246, 228)
	local SKULL_D = Color3.fromRGB(200, 182, 144)
	dome(L, 1.42, 1.46, -0.24, 0.74, SKULL, SKULL_L)
	box(L, "Head", V(1.46, 0.18, 0.22), C(0, -0.16, -0.68), SKULL_D)
	box(L, "Head", V(0.96, 0.38, 0.78), C(0, -0.02, -1.0), SKULL_L)
	box(L, "Head", V(0.64, 0.16, 0.56), C(0, 0.22, -1.0), SKULL_D)
	for _, s in { -1, 1 } do
		box(L, "Head", V(0.13, 0.11, 0.04), C(s * 0.2, 0.04, -1.4), INK)
		box(L, "Head", V(0.26, 0.16, 0.05), C(s * 0.33, 0.3, -0.73), INK)
		local horn = C(s * 0.52, 0.3, 0.26) * A(rad(-32), 0, rad(-28 * s))
		spike(L, "Head", horn, 0.22, 0.38, 0.62, SKULL_D)
		spike(L, "Head", horn * C(0, 0.5, 0.06) * A(rad(-25), 0, 0), 0.16, 0.24, 0.36, SKULL)
	end
	for _, x in { -0.33, -0.11, 0.11, 0.33 } do
		spike(L, "Head", C(x, -0.2, -1.28) * A(0, 0, math.pi), 0.08, 0.14, 0.24, Color3.fromRGB(255, 253, 244))
	end
	for i, z in { 0.3, 0.52 } do
		spike(L, "Head", C(0, 0.36 - i * 0.12, z) * A(rad(30), 0, 0), 0.14, 0.3, 0.36, SKULL_D)
	end
	-- claw charm + fur pouch
	box(L, "Hip", V(0.07, 0.42, 0.07), C(0.08, -0.22, -0.26), LEATHER)
	for _, z in { -0.42, -0.26, -0.1 } do
		spike(L, "Hip", C(0.1, -0.42, z) * A(0, 0, math.pi), 0.09, 0.15, 0.34, BONE)
	end
	box(L, "Hip", V(0.34, 0.38, 0.46), C(0.17, -0.36, 0.22), Color3.fromRGB(120, 82, 52))
	box(L, "Hip", V(0.38, 0.14, 0.5), C(0.17, -0.14, 0.22), Color3.fromRGB(176, 136, 96))
	GEAR.Beastmaster = L
end


ClassGear.List = GEAR

local function anchorOf(character: Model, at: string): (BasePart?, CFrame)
	if at == "Head" then
		local head = character:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			return head, C(0, head.Size.Y / 2, 0)
		end
	elseif at == "Arm" or at == "ArmOut" then
		local arm = character:FindFirstChild("LeftUpperArm") or character:FindFirstChild("Left Arm")
		if arm and arm:IsA("BasePart") then
			local y = if arm.Name == "Left Arm" then arm.Size.Y / 2 - 0.45 else 0
			if at == "ArmOut" then
				return arm, C(-(arm.Size.X / 2 + 0.06), y, 0)
			end
			return arm, C(0, y, 0)
		end
	elseif at == "Hip" then
		-- v153: back-right of the hips, turned toward the back (it sat right under the arm and was hidden)
		local turn = CFrame.Angles(0, math.rad(-42), 0)
		local lower = character:FindFirstChild("LowerTorso")
		if lower and lower:IsA("BasePart") then
			return lower, C(lower.Size.X / 2 - 0.12, 0, lower.Size.Z / 2 - 0.05) * turn
		end
		local torso = character:FindFirstChild("Torso")
		if torso and torso:IsA("BasePart") then
			return torso, C(torso.Size.X / 2 - 0.12, -torso.Size.Y / 2 + 0.2, torso.Size.Z / 2 - 0.05) * turn
		end
	end
	return nil, CFrame.identity
end

local function make(kind: string?): BasePart
	local part: BasePart
	if kind == "Wedge" then
		part = Instance.new("WedgePart")
	else
		local pt = Instance.new("Part")
		if kind == "Cyl" then
			pt.Shape = Enum.PartType.Cylinder
		end
		part = pt
	end
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

local function isHat(acc: Accessory, handle: BasePart): boolean
	return acc.AccessoryType == Enum.AccessoryType.Hat or handle:FindFirstChild("HatAttachment") ~= nil
end

local function setHats(character: Model, hide: boolean)
	character:SetAttribute("PH_HideHats", hide or nil)
	for _, acc in character:GetChildren() do
		if acc:IsA("Accessory") then
			local handle = acc:FindFirstChild("Handle")
			if handle and handle:IsA("BasePart") and isHat(acc, handle) then
				local saved = handle:GetAttribute("PH_Hat")
				if hide then
					if saved == nil then
						handle:SetAttribute("PH_Hat", handle.Transparency)
					end
					handle.Transparency = 1
				elseif saved ~= nil then
					handle.Transparency = saved
					handle:SetAttribute("PH_Hat", nil)
				end
			end
		end
	end
end

-- Puts classId's gear on a character (replacing any other class's gear). Safe to call again: the same
-- class is left alone. Returns the gear model (nil for a class with no gear).
function ClassGear.Apply(character: Model, classId: string?): Model?
	local old = character:FindFirstChild("PH_ClassGear")
	if old then
		if old:GetAttribute("ClassId") == classId then
			return old :: Model
		end
		old:Destroy()
	end
	local list = GEAR[classId or ""]
	local hasHat = false
	local model: Model? = nil
	if list and #list > 0 then
		local head = character:FindFirstChild("Head")
		local k = if head and head:IsA("BasePart") then math.clamp(head.Size.Y / 1.2, 0.6, 2) else 1
		local m = Instance.new("Model")
		m.Name = "PH_ClassGear"
		m:SetAttribute("ClassId", classId)
		for _, piece in list do
			local anchor, base = anchorOf(character, piece.At)
			if anchor then
				local part = make(piece.Kind)
				part.Name = piece.At .. "Gear"
				part.Size = if piece.Wrap
					then V(anchor.Size.X + piece.Size.X, piece.Size.Y * k, anchor.Size.Z + piece.Size.Z)
					else piece.Size * k
				part.Color = piece.Color
				if piece.Mat then
					part.Material = piece.Mat
				end
				local off = base * (C(piece.CF.Position * k) * piece.CF.Rotation)
				part.CFrame = anchor.CFrame * off
				local weld = Instance.new("Weld")
				weld.Part0 = anchor
				weld.Part1 = part
				weld.C0 = off
				weld.Parent = part
				part.Parent = m
				if piece.At == "Head" then
					hasHat = true
				end
			end
		end
		CollectionService:AddTag(m, "ShotIgnore")
		-- v151: the black cartoon outline (Client InkOutlines; your own gear always gets one)
		CollectionService:AddTag(m, "Ink")
		-- (the pivot follows the gear, so the class picker's outline copy can turn with it)
		m.PrimaryPart = m:FindFirstChildWhichIsA("BasePart")
		m.Parent = character
		model = m
	end
	setHats(character, hasHat)
	-- hats that load in later (avatar appearance) are hidden too while a class hat is on
	if not character:GetAttribute("PH_HatWatch") then
		character:SetAttribute("PH_HatWatch", true)
		character.ChildAdded:Connect(function(child)
			if child:IsA("Accessory") and character:GetAttribute("PH_HideHats") then
				task.defer(setHats, character, true)
			end
		end)
	end
	return model
end

return ClassGear
