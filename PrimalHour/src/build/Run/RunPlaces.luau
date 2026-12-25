-- RunPlaces (v177): everything on the map that is not the camp or a raid building: the light tower with a flashlight
-- for everybody, the two mines with a better pickaxe, the empty old places (gas station, barn, school bus, lost camp,
-- cabin), the cages of the lost scientists, and the board at the camp with their pictures.
-- Front of every model = -Z (towards the camp), origin = ground level in the middle.
--
-- RunPlaces.Build returns { Model, Chests = { CFrame }, Loose = { { Kind, Vector3 } }, Rocks = { Vector3 },
--   Shelf = { At: BasePart, Items: { Model } }?, Cage = { Door: Model, Seat: CFrame, Guards: { Vector3 }, At: BasePart }? }
-- (positions in the world). Survival/Gather, Survival/Loose and Survival/Lost fill them.

local Shared = game:GetService("ReplicatedStorage").Shared
local BlockKit = require(Shared.Modules.BlockKit)
local GameConfig = require(Shared.Config.Game)
local Config = require(Shared.Config.Survival)
local RunProps = require(script.Parent.RunProps)

local RunPlaces = {}

local RGB = Color3.fromRGB
local C = RunProps.Colors
local pen = RunProps.Pen
local NEON, GLASS = Enum.Material.Neon, Enum.Material.Glass
local Shade = BlockKit.Shade
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local FLAT_LOOK = { studs = false }
local SMALL = { studs = false, deco = true }

-- steps you see and a smooth ramp you walk on. foot = middle of the lowest edge, looking (-Z) the way it climbs
local function stairs(p: any, foot: CFrame, wide: number, rise: number, run: number, col: Color3)
	local n = math.ceil(rise)
	for k = 0, n - 1 do
		p:At(V(wide, 0.5, run / n + 0.1), foot * CF(0, (k + 1) * rise / n - 0.3, -(k + 0.5) * run / n), if k % 2 == 0 then col else Shade(col, 0.88), SMALL)
	end
	for _, s in { -1, 1 } do
		p:Bar((foot * CF(s * wide / 2, -0.3, 0)).Position, (foot * CF(s * wide / 2, rise - 0.3, -run)).Position, 0.6, Shade(col, 0.7), SMALL)
	end
	local ramp = Instance.new("WedgePart")
	ramp.Name = "Ramp"
	ramp.Anchored, ramp.Transparency, ramp.CastShadow, ramp.CanTouch = true, 1, false, false
	ramp.Size = V(wide, rise, run)
	ramp.CFrame = p.O * foot * CF(0, rise / 2, -run / 2) * ANG(0, math.pi, 0)
	ramp.Parent = p.Model
end

local function railing(p: any, a: Vector3, b: Vector3, col: Color3)
	local n = math.max(1, math.round((b - a).Magnitude / 4))
	for k = 0, n do
		local at = a:Lerp(b, k / n)
		p:Box(at.X - 0.25, at.Y, at.Z - 0.25, at.X + 0.25, at.Y + 3, at.Z + 0.25, Shade(col, 0.75), SMALL)
	end
	local wall = p:Bar(a + V(0, 1.6, 0), b + V(0, 1.6, 0), 0.4, col, FLAT_LOOK) -- (solid: nobody falls off)
	wall.Size = V(0.4, 0.5, wall.Size.Z)
	p:Bar(a + V(0, 3, 0), b + V(0, 3, 0), 0.5, col, FLAT_LOOK)
end

-- a gable roof, the ridge runs along z (v178: two sloping sides out of shingle rows, a ridge, closed ends)
local function gable(p: any, half: number, z0: number, z1: number, y: number, col: Color3, steps: number, up: number)
	local high = steps * up
	local long, tilt = math.sqrt(half * half + high * high) + 1, math.atan2(high, half)
	local rows = math.ceil(long / 2.2)
	for k = 0, steps - 1 do -- the ends (and what is under the roof)
		p:Box(-half * (1 - (k + 1) / steps), y + k * up, z0 + 0.7, half * (1 - (k + 1) / steps), y + (k + 1) * up, z1 - 0.7, Shade(col, 0.9), { mat = Enum.Material.WoodPlanks })
	end
	for _, s in { -1, 1 } do
		local slope = CF(0, y + high + 0.2, (z0 + z1) / 2) * ANG(0, 0, -s * tilt)
		for k = 0, rows - 1 do
			local w = long / rows
			p:At(V(w + 0.5, 0.36, z1 - z0), slope * CF(s * (k + 0.5) * w, 0, 0) * ANG(0, 0, s * 0.06), if k % 2 == 0 then col else Shade(col, 0.88), { mat = Enum.Material.RoofShingles })
		end
		for _, z in { z0, z1 } do -- a board along the edge
			p:At(V(long + 0.3, 0.7, 0.3), CF(0, y + high + 0.1, z) * ANG(0, 0, -s * tilt) * CF(s * long / 2, -0.1, 0), C.WoodDark, SMALL)
		end
	end
	p:Pipe(V(0, y + high + 0.25, z0 - 0.1), V(0, y + high + 0.25, z1 + 0.1), 0.8, Shade(col, 0.7), { deco = true, mat = Enum.Material.Wood })
end

local function lantern(p: any, cf: CFrame, bright: number?)
	local iron = { deco = true, mat = Enum.Material.Metal }
	p:At(V(0.8, 0.16, 0.8), cf * CF(0, 0.66, 0), C.Ink, iron)
	p:At(V(0.44, 0.24, 0.44), cf * CF(0, 0.84, 0), C.Ink, iron)
	p:At(V(0.8, 0.16, 0.8), cf * CF(0, -0.62, 0), C.Ink, iron)
	for k = 0, 3 do
		p:At(V(0.09, 1.2, 0.09), cf * CF(if k % 2 == 0 then 0.33 else -0.33, 0, if k < 2 then 0.33 else -0.33), C.Ink, iron)
	end
	local glow = p:Ball(V(0.42, 0.8, 0.42), cf * CF(0, -0.08, 0), RGB(255, 206, 120), { deco = true, mat = Enum.Material.Neon })
	p:Light(glow, RGB(255, 196, 116), 22, bright or 1)
end

-- a window: dark glass behind a frame with a cross and a sill (thick = how thick the wall is)
local function window(p: any, at: CFrame, w: number, h: number, frame: Color3, boarded: boolean?, thick: number?)
	local d = thick or 1
	p:At(V(w, h, d + 0.24), at, RGB(46, 60, 72), { deco = true, mat = Enum.Material.Glass })
	for _, s in { -1, 1 } do
		p:At(V(0.4, h + 0.8, d + 0.6), at * CF(s * (w / 2 + 0.2), 0, 0), frame, SMALL)
	end
	p:At(V(w + 0.8, 0.4, d + 0.6), at * CF(0, h / 2 + 0.2, 0), frame, SMALL)
	p:At(V(w + 1.3, 0.34, d + 1.1), at * CF(0, -h / 2 - 0.17, 0), frame, SMALL)
	p:At(V(0.2, h, d + 0.4), at, frame, SMALL)
	p:At(V(w, 0.2, d + 0.4), at * CF(0, h * 0.08, 0), frame, SMALL)
	if boarded then
		p:At(V(w + 1.8, 0.9, 0.24), at * CF(0, h * 0.18, -d / 2 - 0.5) * ANG(0, 0, 0.2), C.Wood, SMALL)
		p:At(V(w + 1.8, 0.9, 0.24), at * CF(0, -h * 0.2, -d / 2 - 0.5) * ANG(0, 0, -0.14), C.WoodDark, SMALL)
	end
end

local function plate(p: any, cf: CFrame, w: number, h: number, text: string, col: Color3?, ink: Color3?, both: boolean?)
	local c = col or RGB(42, 44, 50)
	local mat = RunProps.MatFor(c, V(w, h, 0.4))
	local board = p:At(V(w, h, 0.4), cf, c, { mat = if mat == Enum.Material.Brick then Enum.Material.Metal else mat })
	p:Sign(board, Enum.NormalId.Front, text, ink or RGB(222, 214, 196), 30)
	if both then
		p:Sign(board, Enum.NormalId.Back, text, ink or RGB(222, 214, 196), 30)
	end
end

local function tyre(p: any, cf: CFrame, d: number)
	for _, k in { { 0.9, 1, RGB(34, 34, 38), Enum.Material.Rubber }, { 0.96, 0.62, C.SteelDark, Enum.Material.Metal }, { 1.02, 0.42, C.Steel, Enum.Material.Metal }, { 1.1, 0.16, C.Ink, Enum.Material.Metal } } do
		local w = p:At(V(k[1], d * k[2], d * k[2]), cf, k[3], if k[2] == 1 then { mat = k[4] } else { deco = true, mat = k[4] }) :: Part
		w.Shape = Enum.PartType.Cylinder
	end
end

-- a rusty car (nose -Z). v178: a real old saloon: hood, sloping windows, door lines, lamps, bumpers
local function car(p: any, cf: CFrame, col: Color3)
	local paint = { mat = Enum.Material.CorrodedMetal }
	local metal = { deco = true, mat = Enum.Material.Metal }
	local glass = { deco = true, mat = Enum.Material.Glass, transp = 0.35 }
	p:At(V(5.6, 1.1, 12.6), cf * CF(0, 1.7, 0), col, paint)
	p:At(V(5.9, 0.7, 12.2), cf * CF(0, 2, 0), Shade(col, 0.94), paint)
	p:At(V(5.2, 0.5, 4), cf * CF(0, 2.55, -4) * ANG(-0.05, 0, 0), Shade(col, 1.06), paint) -- hood
	p:At(V(5.2, 0.5, 2.6), cf * CF(0, 2.55, 4.7) * ANG(0.05, 0, 0), Shade(col, 0.9), paint) -- trunk
	p:At(V(5.4, 0.8, 5.6), cf * CF(0, 2.6, 0.8), Shade(col, 0.95), paint)
	p:At(V(4.4, 0.3, 3.4), cf * CF(0, 4.6, 1), Shade(col, 0.9), paint) -- roof
	p:At(V(4.6, 2.05, 0.14), cf * CF(0, 3.75, -1.5) * ANG(0.62, 0, 0), RGB(86, 104, 112), glass)
	p:At(V(4.6, 1.9, 0.14), cf * CF(0, 3.75, 3.3) * ANG(-0.55, 0, 0), RGB(86, 104, 112), glass)
	for _, s in { -1, 1 } do
		p:At(V(0.12, 1.5, 3.8), cf * CF(s * 2.4, 3.8, 0.9) * ANG(0, 0, s * 0.16), RGB(70, 84, 92), glass)
		p:At(V(0.22, 1.7, 0.22), cf * CF(s * 2.42, 3.75, 0.9) * ANG(0, 0, s * 0.16), Shade(col, 0.8), metal)
		p:At(V(0.22, 2.1, 0.22), cf * CF(s * 2.36, 3.75, -1.5) * ANG(0.62, 0, s * 0.12), Shade(col, 0.8), metal)
		p:At(V(0.22, 1.95, 0.22), cf * CF(s * 2.36, 3.75, 3.3) * ANG(-0.55, 0, s * 0.12), Shade(col, 0.8), metal)
		for _, z in { -1.7, 0.9, 3.2 } do -- the lines of the doors
			p:At(V(0.06, 1.3, 0.08), cf * CF(s * 2.97, 2.1, z), Shade(col, 0.5), metal)
		end
		p:At(V(0.14, 0.14, 0.6), cf * CF(s * 3, 2.3, 0.3), C.Steel, metal)
		for _, z in { -4, 4 } do -- wheel arches
			local arch = p:At(V(6.06, 3.1, 3.1), cf * CF(0, 1.35, z), RGB(26, 26, 30), metal) :: Part
			arch.Shape = Enum.PartType.Cylinder
			arch.Size = V(if s == 1 then 5.98 else 5.96, 3, 3)
		end
		local lamp = p:At(V(0.3, 0.8, 0.8), cf * CF(s * 2.1, 2, -6.25) * ANG(0, math.pi / 2, 0), RGB(226, 220, 196), { deco = true, mat = Enum.Material.Glass }) :: Part
		lamp.Shape = Enum.PartType.Cylinder
		p:At(V(0.7, 0.4, 0.2), cf * CF(s * 2.2, 2.1, 6.25), RGB(150, 40, 36), { deco = true, mat = Enum.Material.Glass })
	end
	p:At(V(2.8, 0.7, 0.2), cf * CF(0, 1.9, -6.25), C.Ink, metal) -- grille
	for k = -1, 1 do
		p:At(V(2.8, 0.08, 0.26), cf * CF(0, 1.9 + k * 0.2, -6.25), C.Steel, metal)
	end
	p:At(V(6, 0.4, 0.4), cf * CF(0, 1.3, -6.5) * ANG(0, 0, 0.05), C.Steel, metal)
	p:At(V(6, 0.4, 0.4), cf * CF(0, 1.3, 6.5), C.Steel, metal)
	for i, w in { { -2.7, -4 }, { 2.7, -4 }, { -2.7, 4 } } do -- (one wheel is gone)
		tyre(p, cf * CF(w[1], 1.2, w[2]) * ANG(i * 0.4, 0, 0), 2.4)
	end
	p:At(V(2.6, 0.06, 1.8), cf * CF(0.8, 2.84, -4.2) * ANG(-0.05, 0.4, 0), C.Rust, { deco = true, mat = Enum.Material.CorrodedMetal })
end

local function hay(p: any, x: number, y: number, z: number, yaw: number)
	local r = CF(x, y + 1.4, z) * ANG(0, yaw, 0)
	p:At(V(5, 2.8, 3), r, RGB(188, 156, 84), { mat = Enum.Material.Grass })
	for _, k in { -1.4, 1.4 } do
		p:At(V(0.12, 2.9, 3.1), r * CF(k, 0, 0), RGB(120, 84, 50), SMALL)
	end
	for k = 1, 4 do -- loose straw
		p:At(V(1.3, 0.05, 0.1), r * CF(math.sin(k * 9) * 2.6, -1.36, math.cos(k * 7) * 2) * ANG(0, k * 1.3, 0), RGB(206, 176, 100), SMALL)
	end
end

type Out = { [string]: any }
local BUILD: { [string]: (any, Random, Out, any) -> () } = {}

-- The light tower ----------------------------------------------------------------------------------------------------

local function flashlight(p: any, cf: CFrame, tint: Color3): Model
	local m = Instance.new("Model")
	m.Name = "Item"
	m.Parent = p.Model
	local o = { studs = false, deco = true, parent = m }
	p:At(V(0.6, 0.6, 1.8), cf, tint, o)
	p:At(V(0.95, 0.95, 0.8), cf * CF(0, 0, -1.2), C.SteelDark, o)
	p:At(V(0.7, 0.7, 0.1), cf * CF(0, 0, -1.62), RGB(255, 236, 170), { studs = false, deco = true, parent = m, mat = NEON })
	return m
end

function BUILD.LightTower(p, _rng, out)
	local wood, dark = C.Wood, C.WoodDark
	local Y = 18
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			p:Box(sx * 7 - 0.8, 0, sz * 7 - 0.8, sx * 7 + 0.8, Y - 1, sz * 7 + 0.8, dark)
			p:Box(sx * 7 - 1.3, 0, sz * 7 - 1.3, sx * 7 + 1.3, 1, sz * 7 + 1.3, C.StoneDark)
			p:Box(sx * 7.4 - 0.4, Y, sz * 7.4 - 0.4, sx * 7.4 + 0.4, Y + 9, sz * 7.4 + 0.4, dark, FLAT_LOOK)
		end
	end
	for _, s in { -1, 1 } do -- crossed beams between the legs
		p:Bar(V(-7, 2, s * 7), V(7, 15, s * 7), 0.6, wood, SMALL)
		p:Bar(V(7, 2, s * 7), V(-7, 15, s * 7), 0.6, Shade(wood, 0.9), SMALL)
		p:Bar(V(s * 7, 2, -7), V(s * 7, 15, 7), 0.6, wood, SMALL)
		p:Bar(V(s * 7, 2, 7), V(s * 7, 15, -7), 0.6, Shade(wood, 0.9), SMALL)
	end
	-- two flights of stairs: up the right side, round the corner, along the back
	stairs(p, CF(10.6, 0, -10) * ANG(0, math.pi, 0), 4, 9, 18, wood)
	p:Box(8.4, 8, 8, 12.8, 9, 12.8, wood)
	p:Box(11.6, 0, 11.6, 12.6, 8, 12.6, dark, FLAT_LOOK)
	stairs(p, CF(8.4, 9, 10.6) * ANG(0, math.pi / 2, 0), 4, 9, 16.8, wood)
	p:Box(-12.8, Y - 1, 3.6, -8.4, Y, 12.8, wood)
	p:Box(-12.6, 0, 11.6, -11.6, Y - 1, 12.6, dark, FLAT_LOOK)
	railing(p, V(12.8, 9, 8), V(12.8, 9, 12.8), wood)
	railing(p, V(8.4, 9, 12.8), V(12.8, 9, 12.8), wood)
	railing(p, V(-12.8, Y, 3.6), V(-12.8, Y, 12.8), wood)
	railing(p, V(-12.8, Y, 12.8), V(-8.4, Y, 12.8), wood)
	railing(p, V(-12.8, Y, 3.6), V(-8.4, Y, 3.6), wood)
	-- the platform with its roof and the big lamp
	p:Box(-8.4, Y - 1, -8.4, 8.4, Y, 8.4, wood)
	railing(p, V(-8, Y, -8), V(8, Y, -8), wood)
	railing(p, V(8, Y, -8), V(8, Y, 8), wood)
	railing(p, V(-8, Y, 8), V(8, Y, 8), wood)
	railing(p, V(-8, Y, -8), V(-8, Y, 3.6), wood)
	local green = RGB(74, 96, 78)
	p:Box(-9.6, Y + 9, -9.6, 9.6, Y + 10, 9.6, green)
	p:Box(-7, Y + 10, -7, 7, Y + 11.2, 7, Shade(green, 0.9))
	p:Box(-4, Y + 11.2, -4, 4, Y + 12.4, 4, green)
	local lamp = p:Glow(V(3, 2.4, 3), CF(0, Y + 13.8, 0), RGB(255, 226, 150))
	p:Light(lamp, RGB(255, 226, 150), 60, 2.4)
	p:Box(-2.2, Y + 15, -2.2, 2.2, Y + 15.6, 2.2, C.SteelDark, FLAT_LOOK)
	lantern(p, CF(0, Y + 8, 0), 1.2)
	-- the table: five flashlights in a row
	local at = p:Box(-6, Y + 2.4, -6.4, 6, Y + 2.9, -3.6, Shade(wood, 1.1), FLAT_LOOK)
	for _, x in { -5.4, 5.4 } do
		p:Box(x - 0.4, Y, -6, x + 0.4, Y + 2.4, -4, dark, FLAT_LOOK)
	end
	out.Shelf = { At = at, Items = {} }
	for i = 1, 5 do
		table.insert(out.Shelf.Items, flashlight(p, CF(-7.2 + i * 2.4, Y + 3.25, -5), if i % 2 == 0 then RGB(196, 150, 54) else RGB(172, 66, 52)))
	end
	plate(p, CF(0, Y + 1.6, -8.7), 11, 2, "LIGHT TOWER")
	p:Crate(4.6, 0, 1, 2.6, 0.3)
	p:Crate(2, 0, 3.6, 2, 0.9, RGB(74, 96, 120))
	table.insert(out.Loose, { "Battery", V(5, Y + 1, 5) })
end

-- Mines -------------------------------------------------------------------------------------------------------------------

local function pickaxe(p: any, cf: CFrame, tier: number): Model
	local m = Instance.new("Model")
	m.Name = "Item"
	m.Parent = p.Model
	local o = { studs = false, deco = true, parent = m }
	local head = if tier >= 3 then C.Amber else C.Steel
	p:At(V(0.35, 4, 0.35), cf, C.WoodDark, o)
	p:At(V(1.6, 0.6, 0.6), cf * CF(0, 1.8, 0), head, o)
	for _, s in { -1, 1 } do
		p:At(V(1.2, 0.5, 0.5), cf * CF(s * 1.2, 1.6, 0) * ANG(0, 0, -s * 0.4), Shade(head, 0.86), o)
	end
	return m
end

local function mine(p: any, rng: Random, out: Out, place: any)
	local deep = place.Tier >= 3
	local rock = if deep then RGB(86, 82, 90) else RGB(122, 112, 98)
	local rock2 = Shade(rock, 0.86)
	-- the hill, with a tunnel through its middle
	for _, s in { -1, 1 } do
		p:Box(math.min(s * 5, s * 18), -0.5, -1, math.max(s * 5, s * 18), 12, 21, rock)
		p:Box(math.min(s * 7, s * 15.5), 12, 1, math.max(s * 7, s * 15.5), 17, 19, rock2)
		p:Boulder(s * 17, -4, 6, 6, s * 0.4, rock)
		p:Boulder(s * 20.5, 8, 7, 8, s, rock2)
	end
	p:Box(-7, 10, -0.5, 7, 16, 20.5, rock2)
	p:Box(-10, 16, 3, 10, 20, 17, rock)
	p:Box(-6, 20, 5, 5, 22, 14, C.Moss)
	p:Box(-18, -0.5, 21, 18, 11, 24, rock2)
	p:Box(-14, 12, -0.9, -8, 12.8, 3, C.Moss)
	-- the wooden frames that hold it up
	for k = 0, 3 do
		local z = -1.6 + k * 6
		for _, s in { -1, 1 } do
			p:Box(s * 4.6 - 0.6, 0, z - 0.6, s * 4.6 + 0.6, 9, z + 0.6, C.WoodDark, FLAT_LOOK)
		end
		p:Box(-5.6, 9, z - 0.7, 5.6, 10, z + 0.7, C.Wood, FLAT_LOOK)
		if k > 0 then
			lantern(p, CF(if k % 2 == 0 then 3.6 else -3.6, 7.6, z), 1)
		end
	end
	plate(p, CF(0, 11.6, -1.2), 11, 2.4, place.Name)
	-- the rails and a cart full of amber
	for k = 0, 11 do
		p:Box(-2.2, 0.05, -24 + k * 3.6, 2.2, 0.3, -23 + k * 3.6, C.WoodDark, SMALL)
	end
	for _, x in { -1.4, 1.4 } do
		p:Box(x - 0.2, 0.3, -24.5, x + 0.2, 0.6, 17, C.Steel, SMALL)
	end
	p:Box(-2.2, 1.6, -15, 2.2, 4.2, -9, if deep then RGB(70, 76, 94) else C.Rust)
	p:Box(-1.8, 4.2, -14.6, 1.8, 4.3, -9.4, C.Ink, SMALL)
	for i = 1, 5 do
		p:At(V(1.1, 1.1, 1.1), CF(rng:NextNumber(-1.1, 1.1), 4.5, -14.4 + i * 0.9) * ANG(i, i * 2, 0), if i % 2 == 0 then C.Amber else C.AmberDark, { studs = false, deco = true, mat = NEON })
	end
	for _, z in { -13.6, -10.4 } do
		for _, s in { -1, 1 } do
			tyre(p, CF(s * 1.7, 1.2, z), 1.5)
		end
	end
	-- the rack at the end of the tunnel
	local at = p:Box(-4, 1.4, 19.6, 4, 2.2, 20.6, C.Wood, FLAT_LOOK)
	p:Box(-4, 5, 20, 4, 5.8, 20.6, C.Wood, FLAT_LOOK)
	out.Shelf = { At = at, Items = {} }
	for i = 1, 5 do
		table.insert(out.Shelf.Items, pickaxe(p, CF(-4.2 + i * 1.4, 4.2, 19.3) * ANG(0, math.pi / 2, 0) * ANG(0, 0, 0.08), place.Tier))
	end
	-- amber all round the entrance and at the sides of the hill
	local L = Config.MineAmber
	for i = 1, L do
		local side = if i % 2 == 0 then 1 else -1
		local k = (i - 1) // 2
		table.insert(out.Rocks, V(side * (9 + k * 4.5) + rng:NextNumber(-1, 1), 0, -9 - k * 1.5 + rng:NextNumber(-2, 2)))
	end
	for _, x in { -10.5, 11 } do
		p:Torch(x, -2.4, 6)
	end
	p:Crate(8, 0, -3, 3, 0.2)
	table.insert(out.Chests, CF(-9, 0.05, -4.4))
end
BUILD.MineA = mine
BUILD.MineB = mine

-- Empty old places -----------------------------------------------------------------------------------------------------------

function BUILD.Gas(p, rng, out)
	local white, red = RGB(196, 192, 182), RGB(152, 62, 50)
	p:Box(-20, -0.5, -20, 20, 0.12, 20, RGB(96, 98, 102))
	-- the roof over the pumps
	for _, x in { -11, 11 } do
		p:Box(x - 0.8, 0.1, -9.8, x + 0.8, 12, -8.2, white, FLAT_LOOK)
	end
	p:Box(-15, 12, -17, 15, 14, -1, white)
	p:Box(-15.3, 12.5, -17.3, 15.3, 13.4, -0.7, red, FLAT_LOOK)
	plate(p, CF(0, 13, -17.6), 9, 1.8, "GAS", RGB(222, 214, 196), red)
	for i, x in { -4.5, 4.5 } do
		p:Box(x - 2.4, 0.1, -11, x + 2.4, 0.7, -7, RGB(150, 150, 148), FLAT_LOOK)
		local tilt = CF(x, 0.7, -9) * ANG(0, 0, if i == 2 then 0.12 else 0)
		p:At(V(2, 5, 1.6), tilt * CF(0, 2.5, 0), red)
		p:At(V(1.5, 1.1, 1.8), tilt * CF(0, 3.9, 0), RGB(210, 206, 190), SMALL)
		p:At(V(2.2, 0.6, 1.8), tilt * CF(0, 5.2, 0), white, SMALL)
		p:At(V(0.3, 2.6, 0.3), tilt * CF(1.3, 2.4, 0), C.Ink, SMALL)
	end
	-- the little shop: you can walk in
	p:Box(-14, 0.1, 18, 14, 10, 19, white)
	p:Box(-14, 0.1, 5, -13, 10, 18, white)
	p:Box(13, 0.1, 5, 14, 10, 18, white)
	p:Box(-14, 0.1, 4, -4, 3, 5, white)
	p:Box(-14, 7.6, 4, -4, 10, 5, white)
	p:At(V(9, 4.6, 0.3), CF(-9, 5.3, 4.5), RGB(120, 150, 160), { studs = false, mat = GLASS, transp = 0.5 })
	p:Box(4, 0.1, 4, 14, 10, 5, white)
	p:Box(-4, 8, 4, 4, 10, 5, white)
	p:Box(-14.8, 10, 3.2, 14.8, 11.2, 19.8, red)
	window(p, CF(9, 5.4, 4.5), 5, 4, C.SteelDark, true)
	for _, x in { -9, -3 } do -- two empty shelves
		p:Box(x - 1, 0.1, 8.4, x + 1, 5.6, 15, C.SteelDark, FLAT_LOOK)
		p:Box(x - 1.5, 2, 8.4, x + 1.5, 2.4, 15, C.Steel, SMALL)
		p:Box(x - 1.5, 4, 8.4, x + 1.5, 4.4, 15, C.Steel, SMALL)
	end
	p:Box(5, 0.1, 9, 7, 3.6, 16, RGB(120, 92, 66), FLAT_LOOK)
	lantern(p, CF(0, 8.8, 11), 0.9)
	-- the tall sign at the road, a car that never got its fuel
	p:Box(-17.6, 0, -18.6, -16.4, 17, -17.4, C.SteelDark, FLAT_LOOK)
	plate(p, CF(-17, 18.5, -18) * ANG(0, 0, 0.06), 7, 4, "FUEL", red, RGB(222, 214, 196), true)
	car(p, CF(12, 0.1, -20) * ANG(0, 0.5, 0), RGB(92, 116, 128))
	for i, q in { { 15.6, 2 }, { 16.8, 0.4 } } do
		p:Drum(q[1], 0.1, q[2], 2.4, 3.6, if i == 1 then C.Rust else RGB(64, 92, 112))
	end
	table.insert(out.Chests, CF(10, 0.15, 15.6))
	table.insert(out.Loose, { "FuelCan", if rng:NextNumber() < 0.5 then V(9.4, 1, 8) else V(-12, 1, 7) }) -- (v178: only one)
	table.insert(out.Loose, { "Junk", V(-6, 1, 11) })
	table.insert(out.Loose, { "Junk", V(1, 1, 15) })
end

function BUILD.Barn(p, _rng, out)
	local red, white = RGB(140, 58, 48), RGB(204, 196, 180)
	local BOARDS = { mat = Enum.Material.WoodPlanks }
	p:Box(-14, -0.5, -17, 14, 0.12, 17, RGB(126, 96, 66))
	for _, s in { -1, 1 } do
		p:Box(math.min(s * 14, s * 15), 0, -17, math.max(s * 14, s * 15), 13, 17, red, BOARDS)
		for _, z in { -17, 0, 17 } do
			p:Trim(V(1.4, 13, 1), CF(s * 14.6, 6.5, z * 0.97), white)
		end
		window(p, CF(s * 14.5, 7, -8) * ANG(0, math.pi / 2, 0), 4, 4, white, s == 1)
		window(p, CF(s * 14.5, 7, 8) * ANG(0, math.pi / 2, 0), 4, 4, white, s == -1)
		p:Box(math.min(s * 6, s * 15), 0, -18, math.max(s * 6, s * 15), 13, -17, red, BOARDS)
		-- the big doors: one open, one hangs crooked
		local door = if s == 1 then CF(7, 0, -18.4) * ANG(0, -1.9, 0) else CF(-6, 0, -18.6) * ANG(0, 0, 0.07)
		p:At(V(6, 10, 0.5), door * CF(if s == 1 then 3 else -3, 5, 0), Shade(red, 0.85), BOARDS)
		p:At(V(0.8, 11, 0.6), door * CF(if s == 1 then 3 else -3, 5, 0) * ANG(0, 0, 0.55), white, SMALL)
	end
	p:Box(-15, 0, 17, 15, 13, 18, red, BOARDS)
	p:Box(-6, 10.6, -18, 6, 13, -17, red, BOARDS)
	-- the roof, with a hole where the light falls in
	gable(p, 16.5, -19, -2, 13, RGB(82, 76, 76), 6, 1.9)
	gable(p, 16.5, 5, 19, 13, RGB(82, 76, 76), 6, 1.9)
	for _, s in { -1, 1 } do
		p:Bar(V(s * 15, 13.4, -2), V(s * 3, 22, 3), 0.8, C.WoodDark, SMALL)
		p:Bar(V(s * 15, 13.4, 5), V(s * 3, 22, 3), 0.8, C.Wood, SMALL)
	end
	plate(p, CF(0, 15.4, -19.3), 9, 2.2, "OLD BARN", red, white)
	-- the loft at the back with stairs, hay below
	p:Box(-14, 6.4, 7, 14, 7.2, 17, C.Wood)
	stairs(p, CF(-11, 0.1, -5) * ANG(0, math.pi, 0), 5, 7.1, 12, C.Wood)
	railing(p, V(-8, 7.2, 7), V(14, 7.2, 7), C.Wood)
	for _, x in { -5, 6 } do
		p:Box(x - 0.6, 0, 7, x + 0.6, 6.4, 8.2, C.WoodDark, FLAT_LOOK)
	end
	hay(p, 10, 0.1, -12, 0)
	hay(p, 10, 0.1, -8.6, 0.06)
	hay(p, 10.2, 2.9, -10.4, 1.57)
	hay(p, 9, 7.2, 14, 0.2)
	hay(p, -2, 0.1, 14, 0.1)
	-- a tractor without its engine
	local r = CF(3, 0.1, 1) * ANG(0, 0.35, 0)
	p:At(V(3, 2.4, 7), r * CF(0, 3, -1), RGB(70, 108, 66))
	p:At(V(4, 1, 3.4), r * CF(0, 3.4, 3), RGB(70, 108, 66), FLAT_LOOK)
	p:At(V(0.5, 3, 0.5), r * CF(0.8, 5.4, -3), C.Ink, SMALL)
	for _, s in { -1, 1 } do
		tyre(p, r * CF(s * 2.4, 2.2, 2.8), 4.4)
		tyre(p, r * CF(s * 2, 1.3, -3.4), 2.6)
	end
	lantern(p, CF(0, 11, 12), 0.9)
	table.insert(out.Chests, CF(3, 7.25, 14.4))
	table.insert(out.Loose, { "Junk", V(-4, 8.2, 11) })
	table.insert(out.Loose, { "Junk", V(10, 1, 2) })
	table.insert(out.Loose, { "Battery", V(12, 8.2, 10) })
end

function BUILD.Bus(p, _rng, out)
	local yellow, dark = RGB(206, 156, 48), RGB(52, 50, 54)
	-- it stands across the clearing; the back door is open, you can walk through it
	local r = ANG(0, 1.15, 0)
	local function box(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number, col: Color3, o: any?)
		p:At(V(x1 - x0, y1 - y0, z1 - z0), r * CF((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), col, o)
	end
	box(-5, 1, -15, 5, 2, 15, dark, FLAT_LOOK)
	for _, s in { -1, 1 } do
		box(math.min(s * 4.4, s * 5), 2, -15, math.max(s * 4.4, s * 5), 5, 15, yellow)
		box(math.min(s * 4.4, s * 5), 8.4, -15, math.max(s * 4.4, s * 5), 10.4, 15, yellow)
		box(math.min(s * 5, s * 5.2), 3.6, -15, math.max(s * 5, s * 5.2), 4, 15, dark, SMALL)
		for k = 0, 6 do
			local z = -15 + k * 4.84
			box(math.min(s * 4.4, s * 5), 5, z, math.max(s * 4.4, s * 5), 8.4, z + 0.8, yellow, FLAT_LOOK)
			if k < 6 and (k + (if s == 1 then 0 else 1)) % 3 ~= 0 then
				box(s * 4.7 - 0.1, 5, z + 0.8, s * 4.7 + 0.1, 8.4, z + 4.84, RGB(110, 136, 146), { studs = false, mat = GLASS, transp = 0.5 })
			end
		end
		for _, z in { -9.5, 9.5 } do
			tyre(p, r * CF(s * 4.7, 1.5, z), 3.2)
		end
		box(s * 3 - 1.3, 2, 13.9, s * 3 + 1.3, 10.4, 15, yellow, FLAT_LOOK)
		box(s * 3.2 - 0.6, 3, -20.4, s * 3.2 + 0.6, 4, -20, RGB(214, 208, 180), SMALL)
	end
	box(-5, 10.4, -15, 5, 11.2, 15, Shade(yellow, 0.92))
	box(-4.4, 2, -15, 4.4, 5.4, -14.4, yellow, FLAT_LOOK)
	box(-4.4, 5.4, -15, 4.4, 9, -14.7, RGB(110, 136, 146), { studs = false, mat = GLASS, transp = 0.5 })
	box(-4.4, 9, -15, 4.4, 10.4, -14.4, yellow, FLAT_LOOK)
	box(-4, 1, -20, 4, 5, -15, yellow)
	box(-3.4, 1.8, -20.3, 3.4, 3, -20, dark, SMALL)
	plate(p, r * CF(0, 9.7, -15.3), 7, 1, "SCHOOL BUS", dark, yellow)
	plate(p, r * CF(5.3, 9.5, 0) * ANG(0, -math.pi / 2, 0), 12, 1.2, "SCHOOL BUS", dark, yellow)
	for k = 0, 4 do -- the seats
		local z = -11 + k * 4.4
		for _, s in { -1, 1 } do
			if not (k == 2 and s == 1) then
				box(s * 2.9 - 1.3, 2, z, s * 2.9 + 1.3, 3.4, z + 2, RGB(86, 62, 52), FLAT_LOOK)
				box(s * 2.9 - 1.3, 3.4, z + 1.5, s * 2.9 + 1.3, 5.4, z + 2, RGB(76, 54, 46), FLAT_LOOK)
			end
		end
	end
	-- the way in: a crate and a ramp of planks at the back door
	local foot = r * CF(0, 0, 21)
	stairs(p, foot, 3.4, 2, 6, C.Wood)
	p:Light(p:Glow(V(1.4, 0.2, 0.6), r * CF(0, 10.2, 0), RGB(200, 170, 110)), RGB(255, 210, 140), 22, 0.9)
	for i, q in { { 13, -12, 2.6 }, { -13, 12, 2.2 }, { -11, -14, 2.4 } } do
		p:Crate(q[1], 0, q[2], q[3], i * 0.7, if i == 2 then RGB(74, 96, 120) else nil)
	end
	tyre(p, CF(15, 0.6, 3) * ANG(0, 0, math.pi / 2), 3.2)
	local chest = r * CF(0, 2.05, -12.6) * ANG(0, math.pi, 0)
	table.insert(out.Chests, chest)
	table.insert(out.Loose, { "Junk", (r * CF(2.9, 3, -1)).Position })
	table.insert(out.Loose, { "Junk", V(-12, 1, 8) })
end

function BUILD.Tents(p, _rng, out)
	for i, t in { { -11, 6, 0.6, RGB(96, 116, 74) }, { 3, 12, 0, RGB(162, 96, 52) }, { 13, 1, -0.8, RGB(70, 98, 118) } } do
		local r = CF(t[1], 0, t[2]) * ANG(0, t[3], 0)
		p:At(V(9, 0.3, 11), r * CF(0, 0.1, 0), Shade(t[4], 0.6), FLAT_LOOK)
		for _, s in { -1, 1 } do
			p:At(V(0.4, 8.6, 11), r * CF(s * 2.35, 3.4, 0) * ANG(0, 0, s * 0.62), if s == 1 then t[4] else Shade(t[4], 0.9), FLAT_LOOK)
		end
		p:At(V(0.5, 7.4, 0.5), r * CF(0, 3.6, 5.3), C.WoodDark, SMALL)
		p:At(V(0.5, 7.4, 0.5), r * CF(0, 3.6, -5.3), C.WoodDark, SMALL)
		if i == 1 then
			p:At(V(3, 0.7, 7), r * CF(0, 0.6, 0.6), RGB(150, 62, 52), FLAT_LOOK)
		end
	end
	-- a cold campfire with logs round it, bags, a cool box, something with claws was here
	for k = 0, 7 do
		local a = k / 8 * math.pi * 2
		p:At(V(1.5, 1, 1.2), CF(math.cos(a) * 3, 0.4, -5 + math.sin(a) * 3) * ANG(0, -a, 0), if k % 2 == 0 then C.Stone else C.StoneDark, FLAT_LOOK)
	end
	p:Trim(V(4.4, 0.16, 4.4), CF(0, 0.1, -5), C.Scorch)
	p:Bar(V(-1.6, 0.4, -6), V(1.6, 0.9, -4), 0.8, C.Ink, FLAT_LOOK)
	p:Bar(V(1.5, 0.4, -6.2), V(-1.4, 1, -4), 0.8, C.Scorch, FLAT_LOOK)
	for _, q in { { -7, -6, 1.4 }, { 6.5, -8, -1.2 } } do
		p:At(V(2, 1.8, 7), CF(q[1], 0.9, q[2]) * ANG(0, q[3] * 0.4, 0), C.WoodDark)
	end
	for i, q in { { -5, 2, RGB(140, 60, 50) }, { 7, 6, RGB(60, 92, 110) } } do
		local r = CF(q[1], 1.2, q[2]) * ANG(0.2, i, 0)
		p:At(V(2, 2.4, 1.2), r, q[3], FLAT_LOOK)
		p:At(V(1.5, 1.1, 0.6), r * CF(0, -0.4, -0.8), Shade(q[3], 0.8), SMALL)
	end
	p:Box(-14.5, 0, -8, -11.5, 2, -6, RGB(196, 200, 204), FLAT_LOOK)
	p:Box(-14.6, 2, -8.1, -11.4, 2.5, -5.9, RGB(150, 62, 52), FLAT_LOOK)
	for k = 0, 2 do
		p:Trim(V(0.5, 0.08, 6), CF(9 + k * 1.1, 0.1, -13) * ANG(0, 0.4, 0), C.Scorch)
	end
	for _, x in { -5, 5 } do
		p:Box(x - 0.3, 0, -18.3, x + 0.3, 5, -17.7, C.WoodDark, FLAT_LOOK)
	end
	plate(p, CF(0, 4.4, -18.2) * ANG(0, 0, -0.05), 11, 2, "LOST CAMP", C.WoodDark, RGB(222, 214, 196), true)
	table.insert(out.Chests, CF(3, 0.3, 13.4))
	table.insert(out.Loose, { "Junk", V(-10, 1.2, 5) })
	table.insert(out.Loose, { "Battery", V(12.4, 1.2, 1.6) })
	table.insert(out.Loose, { "CookedS", V(-13, 3.2, -7) })
end

function BUILD.Cabin(p, _rng, out)
	local log, log2 = RGB(118, 82, 54), RGB(100, 68, 46)
	p:Box(-11, -0.5, -9, 11, 0.6, 9, C.StoneDark)
	p:Box(-10, 0.6, -8, 10, 0.75, 8, RGB(140, 104, 72))
	-- walls out of logs
	for k = 0, 5 do
		local y, col = 0.6 + k * 1.6, if k % 2 == 0 then log else log2
		-- (v178: whole round trunks that stick out at the corners)
		local h = y + 0.8
		p:Log(V(-12.2, h, 8.6), V(12.2, h, 8.6), 1.78, col)
		p:Log(V(-10.6, h, -10), V(-10.6, h, 9.6), 1.74, Shade(col, 0.95))
		p:Log(V(10.6, h, -10), V(10.6, h, 9.6), 1.74, Shade(col, 0.95))
		if k < 5 then
			p:Log(V(-12.2, h, -8.6), V(-2.6, h, -8.6), 1.78, col)
			p:Log(V(2.6, h, -8.6), V(12.2, h, -8.6), 1.78, col)
		else
			p:Log(V(-12.2, h, -8.6), V(12.2, h, -8.6), 1.78, col)
		end
	end
	for _, x in { -2.6, 2.6 } do
		p:Box(x - 0.4, 0.6, -9.7, x + 0.4, 8.8, -7.5, C.WoodDark, FLAT_LOOK)
	end
	gable(p, 13, -13.5, 10.6, 10.2, RGB(86, 74, 62), 5, 1.3)
	p:Box(4.6, 10, 2, 8, 19, 5.4, C.Stone)
	p:Box(4.2, 19, 1.6, 8.4, 20, 5.8, C.StoneDark)
	window(p, CF(-6.2, 5.4, -8.6), 3.6, 3.4, C.WoodLight, true, 1.7)
	window(p, CF(6.2, 5.4, -8.6), 3.6, 3.4, C.WoodLight, false, 1.7)
	window(p, CF(10.6, 5.4, -2) * ANG(0, -math.pi / 2, 0), 3.6, 3.4, C.WoodLight, false, 1.7)
	-- the porch, the door hangs open
	p:Box(-11, -0.5, -13, 11, 0.5, -9, C.WoodDark)
	stairs(p, CF(0, 0, -14.6) * ANG(0, math.pi, 0), 5, 0.6, 1.8, C.Wood)
	for _, x in { -10, 10 } do
		p:Box(x - 0.5, 0.5, -12.8, x + 0.5, 10.2, -11.8, log2, FLAT_LOOK)
	end
	p:At(V(4.6, 7.8, 0.4), CF(-2.3, 4.5, -9.4) * ANG(0, 1.9, 0) * CF(2.3, 0, 0), C.Wood, { studs = false, deco = true })
	plate(p, CF(0, 9.4, -12.4), 8, 1.5, "OLD CABIN", C.WoodDark)
	-- inside: a bed, a table, a cold stove, a rug
	p:Box(-9.6, 0.7, 1, -5.4, 2.4, 7.6, C.WoodDark, FLAT_LOOK)
	p:Box(-9.4, 2.4, 1.2, -5.6, 3.1, 7.4, RGB(110, 60, 52), FLAT_LOOK)
	p:Box(-9.2, 3.1, 5.6, -5.8, 3.6, 7.2, RGB(206, 198, 180), SMALL)
	p:Box(5, 0.7, 2.4, 8, 5, 5, C.Ink, FLAT_LOOK)
	p:Box(3.4, 3, -5.6, 8.4, 3.5, -2.6, C.Wood, FLAT_LOOK)
	p:Box(5.4, 0.7, -4.6, 6.4, 3, -3.6, C.WoodDark, FLAT_LOOK)
	p:Trim(V(7, 0.06, 5), CF(-1, 0.8, -1), RGB(120, 58, 50))
	lantern(p, CF(0, 8.6, 0), 0.9)
	p:Boulder(-15.5, 4, 4, 3.6, 0.4)
	for k = 0, 4 do -- a stack of firewood
		p:Log(V(13, 0.55 + k // 3 * 0.95, -3.4 + k % 3 * 1.1 + k // 3 * 0.55), V(16.5, 0.55 + k // 3 * 0.95, -3.4 + k % 3 * 1.1 + k // 3 * 0.55), 1.08, if k % 2 == 0 then RGB(120, 84, 56) else RGB(98, 68, 46))
	end
	table.insert(out.Chests, CF(0, 0.8, 6.4))
	table.insert(out.Loose, { "Junk", V(6, 4.4, -4) })
	table.insert(out.Loose, { "Wood", V(13, 1, 2.4) })
	table.insert(out.Loose, { "Wood", V(14.6, 1, 3.6) })
	table.insert(out.Loose, { "Battery", V(-3, 1.6, 6) })
end

-- The lost scientists --------------------------------------------------------------------------------------------------------------

-- v178: a real little person in a lab coat, sitting on the ground: round head, hair, glasses, hands, folds in the coat.
-- Everybody has the thing they are good at with them (Config.Lost.Perk). Origin = where it sits. All parts are welded
-- to "Root", so it can be carried
function RunPlaces.Scientist(parent: Instance, cf: CFrame, i: number): Model
	local def = Config.Lost[i]
	local p = pen(parent, "Scientist" .. i, cf)
	local M = Enum.Material
	local coat = { deco = true, mat = M.SmoothPlastic } -- (clean: it has to read as a lab coat)
	local cloth = { deco = true, mat = M.Fabric }
	local skin = { deco = true, mat = M.SmoothPlastic }
	local hair = { deco = true, mat = M.Fabric }
	local leather = { deco = true, mat = M.Leather }
	local metal = { deco = true, mat = M.Metal }
	local pants = ({ RGB(70, 76, 98), RGB(86, 74, 58), RGB(58, 70, 66), RGB(78, 66, 72) })[i]
	local shirt = ({ RGB(96, 150, 170), RGB(190, 120, 70), RGB(120, 150, 90), RGB(150, 96, 110) })[i]
	local white, shade, skinDark = def.Coat, Shade(def.Coat, 0.88), Shade(def.Skin, 0.86)
	local root = p:At(V(1.25, 1.2, 0.7), CF(0, 1.35, 0.02), white, { deco = true, mat = M.SmoothPlastic, name = "Root" })
	-- body: hips, belly, chest and shoulders are round
	p:Ball(V(1.5, 1, 1.1), CF(0, 0.55, 0), pants, cloth)
	p:Ball(V(1.5, 1.5, 1.02), CF(0, 1.2, 0), white, coat)
	p:Ball(V(1.72, 1.35, 1.06), CF(0, 1.78, 0.02), white, coat)
	p:At(V(0.44, 1.15, 0.1), CF(0, 1.6, -0.5) * ANG(-0.06, 0, 0), shirt, cloth)
	p:At(V(0.17, 0.9, 0.08), CF(0, 1.62, -0.56) * ANG(-0.06, 0, 0), Shade(shirt, 0.55), cloth)
	p:Ball(V(0.24, 0.2, 0.16), CF(0, 2.12, -0.52), Shade(shirt, 0.5), cloth)
	for _, s in { -1, 1 } do
		p:At(V(0.3, 1.25, 0.1), CF(s * 0.36, 1.55, -0.5) * ANG(-0.06, 0, s * 0.12), white, coat) -- the open front of the coat
		p:At(V(0.26, 0.66, 0.1), CF(s * 0.32, 1.98, -0.53) * ANG(-0.06, 0, s * 0.42), shade, coat) -- collar
		p:At(V(0.46, 0.4, 0.06), CF(s * 0.5, 1.12, -0.48) * ANG(0, s * -0.2, 0), shade, coat) -- pocket
		for k = 0, 2 do
			p:Ball(V(0.09, 0.09, 0.06), CF(0.24, 1.78 - k * 0.36, -0.57), RGB(60, 60, 70), metal)
		end
		-- the coat falls over the hips
		p:Ball(V(0.62, 1.05, 1.15), CF(s * 0.58, 0.62, 0.02), shade, coat)
		-- legs: bent knees, socks and boots
		local hip, knee, foot = V(s * 0.38, 0.52, -0.2), V(s * 0.52, 1.02, -1.25), V(s * 0.5, 0.3, -1.95)
		p:Limb(hip, knee, 0.62, pants, cloth)
		p:Limb(knee, foot, 0.5, pants, cloth)
		p:Pipe(foot + V(0, 0.2, -0.06), foot + V(0, -0.02, 0), 0.54, Shade(def.Hair, 0.7), cloth)
		p:Ball(V(0.56, 0.5, 0.95), CF(foot + V(0, -0.06, -0.2)), RGB(66, 46, 36), leather)
		p:Ball(V(0.58, 0.2, 0.98), CF(foot + V(0, -0.21, -0.2)), RGB(34, 28, 28), leather)
		-- arms: hands rest on the knees
		local shoulder, elbow, hand = V(s * 0.82, 2.02, 0), V(s * 1.05, 1.32, -0.42), V(s * 0.62, 1.24, -1.12)
		p:Limb(shoulder, elbow, 0.52, white, coat)
		p:Limb(elbow, hand, 0.44, white, coat)
		p:Pipe(hand + V(0, 0, 0.12), hand + V(0, 0.01, -0.06), 0.5, shade, coat)
		p:Ball(V(0.36, 0.24, 0.42), CF(hand + V(0, 0.02, -0.24)), def.Skin, skin)
		for k = -1, 1 do
			p:Ball(V(0.1, 0.12, 0.3), CF(hand + V(k * 0.11, -0.03, -0.44)) * ANG(0.35, 0, 0), def.Skin, skin)
		end
		p:Ball(V(0.12, 0.14, 0.26), CF(hand + V(-s * 0.2, 0, -0.26)) * ANG(0, s * 0.6, 0), def.Skin, skin)
	end
	-- head: skull, jaw, nose, ears, eyes with lids, brows, round glasses
	p:Pipe(V(0, 2.2, 0.02), V(0, 2.62, 0), 0.46, skinDark, skin)
	local face = p:Ball(V(1.16, 1.3, 1.2), CF(0, 3.12, -0.02), def.Skin, { deco = true, mat = M.SmoothPlastic, name = "Face" })
	face.Name = "Face"
	p:Ball(V(0.86, 0.66, 0.9), CF(0, 2.78, -0.12), def.Skin, skin)
	p:Ball(V(0.2, 0.32, 0.26), CF(0, 3.04, -0.62), skinDark, skin)
	p:At(V(0.32, 0.05, 0.05), CF(0, 2.76, -0.56), RGB(150, 78, 74), skin)
	for _, s in { -1, 1 } do
		p:Ball(V(0.16, 0.34, 0.24), CF(s * 0.59, 3.08, 0.02), skinDark, skin)
		p:Ball(V(0.21, 0.13, 0.1), CF(s * 0.25, 3.19, -0.55), RGB(244, 242, 238), skin)
		p:Ball(V(0.1, 0.11, 0.07), CF(s * 0.24, 3.19, -0.585), ({ RGB(70, 120, 90), RGB(80, 54, 36), RGB(44, 34, 32), RGB(80, 120, 170) })[i], skin)
		p:Ball(V(0.05, 0.055, 0.04), CF(s * 0.24, 3.19, -0.615), RGB(20, 18, 24), skin)
		p:Ball(V(0.25, 0.09, 0.12), CF(s * 0.25, 3.27, -0.55), skinDark, skin)
		p:At(V(0.28, 0.07, 0.08), CF(s * 0.26, 3.4, -0.565) * ANG(0, 0, s * -0.12), Shade(def.Hair, 0.8), hair)
		-- glasses: a thin round frame with a lens
		local lens = CF(s * 0.25, 3.18, -0.665) * ANG(0, math.pi / 2, 0)
		local rim = p:At(V(0.04, 0.42, 0.42), lens, RGB(54, 48, 52), metal) :: Part
		rim.Shape = Enum.PartType.Cylinder
		rim.Transparency = 0.35
		local glass = p:At(V(0.05, 0.36, 0.36), lens, RGB(214, 236, 246), { deco = true, mat = GLASS, transp = 0.55 }) :: Part
		glass.Shape = Enum.PartType.Cylinder
		p:At(V(0.04, 0.05, 0.62), CF(s * 0.5, 3.22, -0.36) * ANG(0, s * 0.14, 0), RGB(54, 48, 52), metal)
	end
	p:At(V(0.14, 0.05, 0.05), CF(0, 3.2, -0.67), RGB(54, 48, 52), metal)
	if i == 1 then -- Rosa, the doctor: long red hair in a bun, a stethoscope and her bag
		p:Ball(V(1.3, 1, 1.3), CF(0, 3.5, 0.1), def.Hair, hair)
		p:Ball(V(1.24, 1.3, 0.8), CF(0, 3.2, 0.32), def.Hair, hair)
		p:Ball(V(0.66, 0.62, 0.6), CF(0, 3.98, 0.42), Shade(def.Hair, 0.9), hair)
		for _, s in { -1, 1 } do
			p:Ball(V(0.3, 0.95, 0.4), CF(s * 0.56, 3.12, -0.18) * ANG(0, 0, s * 0.12), def.Hair, hair)
			p:Pipe(V(s * 0.34, 2.36, -0.2), V(s * 0.2, 1.75, -0.62), 0.08, RGB(50, 54, 66), metal)
		end
		p:Ball(V(0.24, 0.24, 0.1), CF(0.2, 1.68, -0.64), C.Steel, metal)
		p:At(V(1.3, 0.8, 0.6), CF(1.75, 0.45, -0.5) * ANG(0, 0.3, 0), RGB(176, 48, 46), leather)
		p:At(V(0.46, 0.14, 0.64), CF(1.75, 0.5, -0.5) * ANG(0, 0.3, 0), C.White, cloth)
		p:At(V(0.14, 0.46, 0.64), CF(1.75, 0.5, -0.5) * ANG(0, 0.3, 0), C.White, cloth)
	elseif i == 2 then -- Finn, the fire man: short dark curls, a beard, a scarf, a match box
		for k = 0, 8 do
			local a = k / 9 * math.pi * 2
			p:Ball(V(0.52, 0.5, 0.52), CF(math.cos(a) * 0.42, 3.62, math.sin(a) * 0.4 + 0.08), Shade(def.Hair, 0.92 + (k % 3) * 0.12), hair)
		end
		p:Ball(V(0.94, 0.6, 0.9), CF(0, 3.72, 0.08), def.Hair, hair)
		p:Ball(V(1.16, 0.9, 0.7), CF(0, 3.2, 0.32), def.Hair, hair)
		p:Ball(V(0.82, 0.5, 0.6), CF(0, 2.6, -0.3), def.Hair, hair)
		p:Ball(V(0.46, 0.14, 0.14), CF(0, 2.86, -0.6), def.Hair, hair)
		p:Pipe(V(0, 2.2, 0), V(0, 2.44, 0), 0.86, RGB(214, 104, 40), cloth)
		p:At(V(0.3, 0.9, 0.14), CF(0.34, 1.95, -0.58) * ANG(-0.08, 0, 0.14), RGB(214, 104, 40), cloth)
	elseif i == 3 then -- Mei, the mechanic: a black bob with a fringe, tools on her belt, a big wrench
		p:Ball(V(1.32, 1.02, 1.32), CF(0, 3.48, 0.06), def.Hair, hair)
		p:Ball(V(1.34, 1.3, 0.86), CF(0, 3.08, 0.28), def.Hair, hair)
		p:Ball(V(1, 0.34, 0.3), CF(0, 3.54, -0.5), def.Hair, hair)
		for _, s in { -1, 1 } do
			p:Ball(V(0.3, 1.1, 0.62), CF(s * 0.58, 3.02, -0.06), def.Hair, hair)
		end
		p:Pipe(V(0, 0.78, 0), V(0, 0.92, 0), 1.56, RGB(98, 62, 38), leather)
		p:Pipe(V(1.6, 0.2, 0.2), V(1.7, 0.2, -1.4), 0.24, C.Steel, metal)
		p:At(V(0.62, 0.2, 0.5), CF(1.71, 0.2, -1.6), C.Steel, metal)
		p:At(V(0.24, 0.24, 0.34), CF(1.72, 0.2, -1.78), RGB(40, 42, 50), metal)
	else -- Otto, the light man: bald on top, white side hair and moustache, a miner's lamp
		for _, s in { -1, 1 } do
			p:Ball(V(0.42, 0.7, 0.8), CF(s * 0.52, 3.2, 0.2), def.Hair, hair)
			p:Ball(V(0.42, 0.18, 0.2), CF(s * 0.17, 2.86, -0.6) * ANG(0, 0, s * 0.25), def.Hair, hair)
		end
		p:Ball(V(1.06, 0.6, 0.6), CF(0, 3.06, 0.42), def.Hair, hair)
		p:Pipe(V(0, 3.46, -0.02), V(0, 3.58, 0.02), 1.22, RGB(74, 54, 40), leather)
		p:Ball(V(0.42, 0.42, 0.3), CF(0, 3.56, -0.58), C.Steel, metal)
		p:Ball(V(0.32, 0.32, 0.2), CF(0, 3.56, -0.68), RGB(255, 236, 170), { deco = true, mat = NEON })
	end
	for _, d in p.Model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Massless = true
			if d ~= root then
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1 = root, d
				w.Parent = d
			end
		end
	end
	root.PivotOffset = root.CFrame:ToObjectSpace(cf)
	p.Model.PrimaryPart = root
	return p.Model
end

local function cage(p: any, rng: Random, out: Out, place: any)
	-- (v178: round rusty bars, a roof that runs to a point with a skull and hanging chains)
	local iron, rusty = { mat = Enum.Material.Metal }, { deco = true, mat = Enum.Material.Metal }
	local BAR, DARK = RGB(104, 98, 98), RGB(58, 54, 58)
	p:Box(-4.6, -0.4, -4.6, 4.6, 0.3, 4.6, C.StoneDark, { mat = Enum.Material.Cobblestone })
	p:Box(-4.2, 0.3, -4.2, 4.2, 0.5, 4.2, C.WoodDark, { mat = Enum.Material.WoodPlanks })
	for k = 0, 3 do
		local w = 4.5 * (1 - k / 4) + 0.2
		p:At(V(w * 2, 0.5, w * 2), CF(0, 7.65 + k * 0.62, 0), if k % 2 == 0 then DARK else Shade(DARK, 1.2), iron)
		p:At(V(w * 1.9, 0.3, w * 1.9), CF(0, 7.98 + k * 0.62, 0), Shade(DARK, 0.8), iron)
	end
	p:Ball(V(1.1, 1, 1.1), CF(0, 10.5, 0), C.Bone, { deco = true })
	p:Ball(V(0.6, 0.5, 0.7), CF(0, 10.2, -0.42), C.Bone, { deco = true })
	for _, s in { -1, 1 } do
		p:Ball(V(0.28, 0.3, 0.2), CF(s * 0.24, 10.52, -0.48), RGB(255, 51, 64), { deco = true, mat = Enum.Material.Neon })
		p:Limb(V(s * 0.4, 10.8, 0), V(s * 1.1, 11.6, 0.1), 0.2, C.BoneDark)
		p:Limb(V(s * 1.1, 11.6, 0.1), V(s * 1, 12.3, -0.2), 0.14, C.BoneDark)
		for _, z in { -4.1, 4.1 } do -- corner posts, chains
			p:Pipe(V(s * 4.1, 0.3, z), V(s * 4.1, 7.6, z), 0.62, DARK, iron)
			for k = 0, 3 do
				p:At(V(0.16, 0.5, 0.3), CF(s * 4.6, 7 - k * 0.42, z * 1.1) * ANG(0, k * math.pi / 2, 0), DARK, rusty)
			end
		end
	end
	for k = 1, 5 do
		local q = -3.9 + k * 1.3
		p:Pipe(V(q, 0.5, 3.9), V(q, 7.4, 3.9), 0.36, BAR, iron)
		p:Pipe(V(-3.9, 0.5, q), V(-3.9, 7.4, q), 0.36, BAR, iron)
		p:Pipe(V(3.9, 0.5, q), V(3.9, 7.4, q), 0.36, BAR, iron)
	end
	for _, y in { 2.2, 5.6 } do
		p:Box(-4, y, 3.75, 4, y + 0.3, 4.05, DARK, iron)
		p:Box(-4.05, y, -4, -3.75, y + 0.3, 4, DARK, iron)
		p:Box(3.75, y, -4, 4.05, y + 0.3, 4, DARK, iron)
	end
	local door = Instance.new("Model")
	door.Name = "Door"
	door.Parent = p.Model
	local first: BasePart
	local gate = { parent = door, mat = Enum.Material.Metal }
	for k = 0, 6 do
		local q = -3.6 + k * 1.2
		local b = p:Box(q - 0.17, 0.6, -4.07, q + 0.17, 7.3, -3.73, BAR, gate)
		first = first or b
	end
	for _, y in { 0.6, 2.2, 5.6, 7 } do
		p:Box(-3.8, y, -4.15, 3.8, y + 0.32, -3.65, DARK, gate)
	end
	p:Box(-1.2, 3, -4.2, 1.2, 4.9, -3.6, DARK, gate)
	local lock = p:Box(-0.9, 3, -4.6, 0.9, 4.8, -4.1, RGB(158, 52, 44), { studs = false, parent = door, name = "Lock" })
	door.PrimaryPart = first
	first.PivotOffset = first.CFrame:ToObjectSpace(p.O * CF(-3.9, 0.5, -3.9)) -- (it swings open)
	p:Torch(-7.5, -6, 6)
	p:Torch(7.5, -6, 6)
	-- bones and broken boxes: something lives here
	for k = 1, 5 do
		local a = k * 1.26 + rng:NextNumber(-0.3, 0.3)
		local at = CF(math.cos(a) * 9, 0.24, math.sin(a) * 9) * ANG(0, a * 2, 0)
		p:Limb((at * CF(0, 0, -1.2)).Position, (at * CF(0, 0, 1.2)).Position, 0.34, if k % 2 == 0 then C.Bone else C.BoneDark)
		p:Ball(V(0.7, 0.5, 0.5), at * CF(0, 0, 1.35), C.Bone, { deco = true })
	end
	p:Boulder(-11, 7, 5, 5, 0.5)
	p:Boulder(10.5, 9, 6, 6.5, 1.1)
	p:Crate(9, 0, 3.4, 2.6, 0.4)
	p:Crate(-9.4, 0, 0, 2.2, 1)
	out.Cage = { Door = door, At = lock, Seat = p.O * CF(0, 0.5, 0.8), Index = place.Tier, Guards = {} }
	for k = 0, 3 do
		local a = -math.pi / 2 + (k - 1.5) * 0.85
		table.insert(out.Cage.Guards, p.O * V(math.cos(a) * 11, 0, math.sin(a) * 11))
	end
end
for i = 1, 4 do
	BUILD["Cage" .. i] = cage
end

-- the board at the camp: MISSING, four pictures. Click one (or use the prompt) and it shows you the way
function RunPlaces.Board(parent: Instance, cf: CFrame): { Model: Model, Plates: { BasePart }, At: BasePart }
	local p = pen(parent, "LostBoard", cf)
	for _, x in { -5, 5 } do
		p:Box(x - 0.4, 0, -0.4, x + 0.4, 8.4, 0.4, C.WoodDark, FLAT_LOOK)
	end
	local back = p:Box(-5.4, 2, -0.3, 5.4, 7.6, 0.3, RGB(150, 110, 72), FLAT_LOOK)
	p:Box(-6, 8.2, -1, 6, 8.8, 1, C.Wood, FLAT_LOOK)
	for _, y in { 2, 7.6 } do
		p:Trim(V(11.2, 0.4, 0.9), CF(0, y, 0), C.WoodDark)
	end
	local head = p:At(V(5, 0.9, 0.12), CF(0, 6.95, -0.38), RGB(142, 48, 42), SMALL)
	p:Sign(head, Enum.NormalId.Front, "MISSING", RGB(240, 232, 214), 60)
	local plates = {}
	for i, def in Config.Lost do
		local x = 6.5 - i * 2.6 -- (seen from the front, the first one is on the left)
		local paper = p:At(V(2.3, 3.5, 0.12), CF(x, 4.4, -0.38) * ANG(0, 0, (i % 2 - 0.5) * 0.07), RGB(232, 222, 198), { studs = false, name = "Picture" })
		paper.CanCollide = false
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Paper"
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 60
		gui.LightInfluence = 0.5
		gui.MaxDistance = 90
		gui.Parent = paper
		local function box(name: string, x0: number, y0: number, w: number, h: number, col: Color3, z: number): Frame
			local f = Instance.new("Frame")
			f.Name = name
			f.BorderSizePixel = 0
			f.BackgroundColor3 = col
			f.Position, f.Size = UDim2.fromScale(x0, y0), UDim2.fromScale(w, h)
			f.ZIndex = z
			f.Parent = gui
			return f
		end
		box("Sky", 0.08, 0.05, 0.84, 0.66, RGB(126, 146, 150), 1)
		box("Coat", 0.2, 0.5, 0.6, 0.21, def.Coat, 2)
		box("Hair", 0.27, 0.12, 0.46, 0.24, def.Hair, 2)
		box("Face", 0.31, 0.2, 0.38, 0.3, def.Skin, 3)
		for _, q in { 0.36, 0.53 } do
			box("Glass", q, 0.28, 0.12, 0.08, RGB(236, 242, 244), 4)
			box("Eye", q + 0.04, 0.3, 0.04, 0.045, C.Ink, 5)
		end
		box("Mouth", 0.43, 0.42, 0.14, 0.02, Shade(def.Skin, 0.55), 4)
		local name = Instance.new("TextLabel")
		name.Name = "Who"
		name.BackgroundTransparency = 1
		name.Position, name.Size = UDim2.fromScale(0.06, 0.76), UDim2.fromScale(0.88, 0.17)
		name.FontFace = GameConfig.Theme.Title
		name.TextScaled = true
		name.TextColor3 = RGB(60, 48, 40)
		name.Text = string.upper(def.Name)
		name.Parent = gui
		local stamp = Instance.new("TextLabel")
		stamp.Name = "Safe"
		stamp.Visible = false
		stamp.BackgroundColor3 = RGB(58, 122, 70)
		stamp.BorderSizePixel = 0
		stamp.Rotation = -12
		stamp.Position, stamp.Size = UDim2.fromScale(0.1, 0.32), UDim2.fromScale(0.8, 0.2)
		stamp.ZIndex = 8
		stamp.FontFace = GameConfig.Theme.Title
		stamp.TextScaled = true
		stamp.TextColor3 = RGB(240, 240, 230)
		stamp.Text = "SAFE"
		stamp.Parent = gui
		table.insert(plates, paper)
	end
	return { Model = p.Model, Plates = plates, At = back }
end

-------------------------------------------------------------------------------------------------------------------------------------

function RunPlaces.Build(place: any, parent: Instance, cf: CFrame, rng: Random): Out
	local def = nil
	for _, d in Config.Places do
		if d.Id == place.Id then
			def = d
		end
	end
	local p = pen(parent, "Place_" .. place.Id, cf)
	local out: Out = { Model = p.Model, Chests = {}, Loose = {}, Rocks = {} }
	BUILD[place.Id](p, rng, out, def)
	for i, c in out.Chests do
		out.Chests[i] = cf * c
	end
	for _, l in out.Loose do
		l[2] = cf * l[2]
	end
	for i, r in out.Rocks do
		out.Rocks[i] = cf * r
	end
	return out
end

return RunPlaces
