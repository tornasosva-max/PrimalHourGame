-- ItemModels: part-built models for every weapon / gadget / consumable.
-- Convention: model forward is -Z, the "Handle" part sits at the pistol grip (origin),
-- a "Muzzle" attachment marks where shots/effects come from, and two-handed items have a
-- "Foregrip" attachment where the left hand goes (IK, see WeaponService).
-- Model attribute Hold = "Rifle" | "Pistol" | "Melee" | "Spear" | "Gadget" picks the arm pose.
-- Used for held items (server welds them to the hand) and tablet previews.
--
-- v128 blocky cartoon restyle: chunky toy-like shapes made only of boxes and wedges (round things are
-- "pixel round", Shared.Modules.BlockKit), flat bright colours, glowing parts in Neon, a small glowing
-- rarity gem on both sides of every weapon, and the model is tagged so the client draws a black
-- cartoon outline round it (InkOutlines).

local BlockKit = require(script.Parent.BlockKit)
local Weapons = require(script.Parent.Parent.Config.Weapons)

local ItemModels = {}

-- Palette (flat cartoon colours) ----------------------------------------------------------------------
local INK = Color3.fromRGB(46, 48, 62) -- bores, slots, small dark details (v129: a touch lighter than the black outline)
local DARKG = Color3.fromRGB(80, 88, 110) -- grips, frames
local MIDG = Color3.fromRGB(106, 112, 128) -- receivers
local LIGHTG = Color3.fromRGB(178, 186, 200) -- steel
local WHITE = Color3.fromRGB(238, 240, 246)
local WOOD = Color3.fromRGB(196, 124, 66)
local WOODD = Color3.fromRGB(136, 80, 44)
local WOODL = Color3.fromRGB(226, 162, 98)
local OLIVE = Color3.fromRGB(108, 138, 84)
local ORANGE = Color3.fromRGB(255, 138, 36)
local YELLOW = Color3.fromRGB(255, 204, 54)
local RED = Color3.fromRGB(222, 64, 52)
local GOLD = Color3.fromRGB(246, 192, 64)
local BONE = Color3.fromRGB(240, 230, 204)
local BONED = Color3.fromRGB(200, 184, 150)
local BRASS = Color3.fromRGB(226, 188, 104)
local LEATHER = Color3.fromRGB(122, 78, 48)

local SMOOTH = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon
local GLASS = Enum.Material.Glass

type Builder = {
	Box: (Vector3, CFrame, Color3, Enum.Material?, number?) -> BasePart,
	Cyl: (number, number, CFrame, Color3, Enum.Material?, number?) -> BasePart, -- along Z (pixel round)
	Ball: (Vector3, CFrame, Color3, Enum.Material?, number?) -> BasePart, -- blocky ball
	Wedge: (Vector3, CFrame, Color3, Enum.Material?) -> BasePart,
}

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end
local function rx(d: number): CFrame
	return CFrame.Angles(math.rad(d), 0, 0)
end
local function ry(d: number): CFrame
	return CFrame.Angles(0, math.rad(d), 0)
end
local function rz(d: number): CFrame
	return CFrame.Angles(0, 0, math.rad(d))
end

-- the builder of the model being built (Build runs one model at a time, start to finish)
local cur: Builder = nil :: any

local function box(sx: number, sy: number, sz: number, cf: CFrame, c: Color3, mat: Enum.Material?): BasePart
	return cur.Box(Vector3.new(sx, sy, sz), cf, c, mat)
end
local function wdg(sx: number, sy: number, sz: number, cf: CFrame, c: Color3, mat: Enum.Material?): BasePart
	return cur.Wedge(Vector3.new(sx, sy, sz), cf, c, mat)
end
local function glow(sx: number, sy: number, sz: number, cf: CFrame, c: Color3): BasePart
	local p = box(sx, sy, sz, cf, c, NEON)
	return p
end
local function boxFn(size: Vector3, cf: CFrame, c: Color3, mat: Enum.Material?): BasePart
	return cur.Box(size, cf, c, mat)
end
-- round bar along Z (2-step pixel circle)
local function rod(len: number, d: number, cf: CFrame, c: Color3, mat: Enum.Material?): BasePart
	return BlockKit.Round(boxFn, len, d, cf, c, mat)
end
-- big round thing along Z (3-step pixel circle)
local function drum(len: number, d: number, cf: CFrame, c: Color3, mat: Enum.Material?): BasePart
	return BlockKit.Drum(boxFn, len, d, cf, c, mat)
end
-- blocky ball
local function knob(d: number, cf: CFrame, c: Color3, mat: Enum.Material?): BasePart
	return BlockKit.Knob(boxFn, d, cf, c, mat)
end
-- a triangular fin / tooth standing on cf, pointing +Y: thickness t (X), base length w (Z), height h
local function spike(cf: CFrame, t: number, w: number, h: number, c: Color3, mat: Enum.Material?)
	wdg(t, h, w / 2, cf * CFrame.new(0, h / 2, -w / 4), c, mat)
	wdg(t, h, w / 2, cf * CFrame.new(0, h / 2, w / 4) * CFrame.Angles(0, math.pi, 0), c, mat)
end
-- a flat point aiming -Z from cf (the middle of its back edge): thickness t, half-height h, length len
local function point(cf: CFrame, t: number, h: number, len: number, c: Color3, mat: Enum.Material?)
	wdg(t, h, len, cf * CFrame.new(0, h / 2, -len / 2), c, mat)
	wdg(t, h, len, cf * CFrame.new(0, -h / 2, -len / 2) * CFrame.Angles(0, 0, math.pi), c, mat)
end
-- a crystal standing up along local Y (square column + chisel tip)
local function shard(cf: CFrame, w: number, h: number, c: Color3, mat: Enum.Material?)
	box(w, h * 0.7, w, cf * CFrame.new(0, h * 0.35, 0), c, mat or GLASS)
	spike(cf * CFrame.new(0, h * 0.7, 0), w, w, h * 0.3, c, mat or GLASS)
end
-- a dark square "hole" on a front face at z (the bore of a barrel)
local function bore(s: number, y: number, z: number, c: Color3?)
	return box(s, s, 0.04, at(0, y, z), c or INK, if c then NEON else SMOOTH)
end

local function sparkleOn(p: BasePart, color: Color3, rate: number)
	local e = Instance.new("ParticleEmitter")
	e.Texture = require(script.Parent.Parent.Config.VfxTextures).Star
	e.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.35), color)
	e.LightEmission = 0.75
	e.Brightness = 3
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.5, 1)
	e.Rate = rate
	e.Speed = NumberRange.new(0.5, 1.5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rotation = NumberRange.new(-25, 25)
	e.RotSpeed = NumberRange.new(-60, 60)
	e.Parent = p
end

-- Shared gun parts ------------------------------------------------------------------------------------
-- chunky butt stock: tilted block, lighter cheek rest on top, dark pad at the end
local function stock(main: Color3, pad: Color3?, cheek: Color3?)
	local cf = at(0, 0.14, 0.78) * rx(-6)
	box(0.36, 0.58, 1.0, cf, main)
	box(0.38, 0.1, 0.82, cf * CFrame.new(0, 0.29, -0.04), cheek or BlockKit.Shade(main, 1.25))
	box(0.42, 0.76, 0.16, at(0, 0.09, 1.32) * rx(-6), pad or INK)
end
-- rifle pistol grip with a base cap, blocky trigger guard and an orange trigger
local function grip(c: Color3, cap: Color3?)
	local cf = at(0, -0.3, 0.1) * rx(16)
	box(0.32, 0.8, 0.42, cf, c)
	box(0.36, 0.12, 0.46, cf * CFrame.new(0, -0.42, 0), cap or INK)
	box(0.1, 0.06, 0.5, at(0, -0.2, -0.32), INK) -- guard bottom
	box(0.1, 0.22, 0.06, at(0, -0.1, -0.56), INK) -- guard front
	box(0.06, 0.16, 0.06, at(0, -0.08, -0.3), ORANGE) -- trigger
end
-- pistol grip (shorter, more upright)
local function pgrip(c: Color3, panel: Color3?, cap: Color3?)
	local cf = at(0, -0.22, 0.1) * rx(14)
	box(0.32, 0.74, 0.42, cf, c)
	box(0.36, 0.12, 0.46, cf * CFrame.new(0, -0.4, 0), cap or INK)
	if panel then
		box(0.34, 0.38, 0.24, cf * CFrame.new(0, -0.04, 0.02), panel)
	end
	box(0.1, 0.06, 0.44, at(0, -0.08, -0.28), INK)
	box(0.1, 0.2, 0.06, at(0, 0.0, -0.48), INK)
	box(0.06, 0.14, 0.06, at(0, 0.0, -0.26), ORANGE)
end
-- magazine hanging under the receiver, tilted forward
local function mag(c: Color3, z: number?, h: number?, mat: Enum.Material?)
	local zz, hh = z or -0.75, h or 0.7
	box(0.28, hh, 0.42, at(0, -0.3, zz) * rx(10), c, mat)
	box(0.32, 0.1, 0.46, at(0, -0.3 - hh / 2 + 0.02, zz - hh * 0.09) * rx(10), INK)
end
-- telescopic sight along Z: tube, bells, glowing lens at the front, two mounts
local function scope(y: number, z: number, len: number, body: Color3, lens: Color3, ring: Color3?)
	rod(len, 0.26, at(0, y, z), body)
	box(0.36, 0.36, 0.16, at(0, y, z - len / 2 - 0.04), body)
	box(0.32, 0.32, 0.12, at(0, y, z + len / 2 + 0.04), body)
	glow(0.24, 0.24, 0.04, at(0, y, z - len / 2 - 0.13), lens)
	if ring then
		box(0.3, 0.3, 0.08, at(0, y, z - len * 0.15), ring)
	end
	box(0.1, 0.18, 0.12, at(0, y - 0.18, z - len * 0.3), INK)
	box(0.1, 0.18, 0.12, at(0, y - 0.18, z + len * 0.3), INK)
end
-- short top rail with notches
local function rail(y: number, z: number, len: number)
	box(0.18, 0.06, len, at(0, y, z), INK)
	for i = 0, math.floor(len / 0.18) - 1 do
		box(0.2, 0.05, 0.06, at(0, y + 0.04, z - len / 2 + 0.09 + i * 0.18), DARKG)
	end
end
-- chunky muzzle block with a bore (glowing if boreGlow)
local function muzzle(y: number, z: number, s: number, c: Color3, boreGlow: Color3?)
	box(s, s, 0.26, at(0, y, z + 0.13), c)
	bore(s * 0.46, y, z - 0.01, boreGlow)
end

-- each entry: Build(b), Muzzle, Foregrip (or nil), Hold, Gem (rarity gem centre on the +X side; mirrored to -X)
local DEFS: { [string]: { Build: (Builder) -> (), Muzzle: Vector3, Foregrip: Vector3?, Hold: string, Gem: Vector3? } } = {}

-- Pistols ---------------------------------------------------------------------------------------------------
DEFS.SurveyPistol = {
	Hold = "Pistol",
	Muzzle = Vector3.new(0, 0.32, -1.15),
	Foregrip = Vector3.new(-0.18, -0.15, 0.05),
	Gem = Vector3.new(0.18, 0.34, -0.78),
	Build = function()
		pgrip(DARKG, ORANGE)
		box(0.3, 0.22, 0.95, at(0, 0.1, -0.45), DARKG) -- frame
		box(0.36, 0.34, 1.3, at(0, 0.34, -0.45), OLIVE) -- slide
		box(0.3, 0.04, 1.2, at(0, 0.52, -0.45), BlockKit.Shade(OLIVE, 1.3)) -- light top
		box(0.38, 0.08, 0.62, at(0, 0.36, -0.28), ORANGE) -- side stripe
		for i = 0, 2 do
			box(0.38, 0.22, 0.04, at(0, 0.34, 0.08 - i * 0.08), INK) -- serrations
		end
		bore(0.14, 0.34, -1.11)
		box(0.08, 0.1, 0.1, at(0, 0.56, -1.0), INK) -- front sight
		glow(0.06, 0.06, 0.06, at(0, 0.62, -1.0), Color3.fromRGB(120, 255, 120))
		box(0.26, 0.1, 0.1, at(0, 0.56, 0.12), INK) -- rear sight
		box(0.14, 0.16, 0.12, at(0, 0.5, 0.24) * rx(-25), INK) -- hammer
		box(0.22, 0.14, 0.22, at(0, -0.04, -0.86), INK) -- light mount
		glow(0.16, 0.08, 0.04, at(0, -0.04, -0.98), Color3.fromRGB(255, 244, 200))
	end,
}

DEFS.FlareRevolver = {
	Hold = "Pistol",
	Muzzle = Vector3.new(0, 0.32, -1.55),
	Foregrip = Vector3.new(-0.18, -0.15, 0.05),
	Gem = Vector3.new(0.18, 0.3, 0.06),
	Build = function()
		local cf = at(0, -0.24, 0.14) * rx(18)
		box(0.32, 0.76, 0.44, cf, WOOD) -- wooden grip
		box(0.34, 0.06, 0.46, cf * CFrame.new(0, 0.12, 0), WOODD)
		box(0.34, 0.06, 0.46, cf * CFrame.new(0, -0.12, 0), WOODD)
		box(0.36, 0.12, 0.48, cf * CFrame.new(0, -0.42, 0), INK)
		box(0.34, 0.42, 0.72, at(0, 0.24, -0.12), RED) -- frame
		drum(0.56, 0.62, at(0, 0.26, -0.36), LIGHTG) -- cylinder
		box(0.64, 0.05, 0.5, at(0, 0.26, -0.36), MIDG) -- flutes
		box(0.05, 0.64, 0.5, at(0, 0.26, -0.36), MIDG)
		for _, p in { Vector2.new(-0.14, 0.14), Vector2.new(0.14, 0.14), Vector2.new(-0.14, -0.14), Vector2.new(0.14, -0.14) } do
			glow(0.1, 0.1, 0.04, at(p.X, 0.26 + p.Y, -0.65), Color3.fromRGB(255, 100, 50)) -- flares waiting in the chambers
		end
		drum(0.95, 0.44, at(0, 0.32, -1.08), ORANGE) -- fat flare barrel
		box(0.48, 0.48, 0.12, at(0, 0.32, -0.84), YELLOW) -- band
		box(0.52, 0.52, 0.14, at(0, 0.32, -1.5), INK) -- muzzle ring
		bore(0.26, 0.32, -1.58, Color3.fromRGB(255, 96, 50)) -- the flare glowing inside
		box(0.12, 0.2, 0.14, at(0, 0.5, 0.22) * rx(-30), INK) -- hammer
		box(0.08, 0.1, 0.1, at(0, 0.6, -1.36), INK) -- sight
		box(0.06, 0.06, 0.45, at(0, 0.08, -0.85), LIGHTG) -- ejector rod
		box(0.1, 0.06, 0.44, at(0, -0.08, -0.28), INK) -- guard
		box(0.1, 0.2, 0.06, at(0, 0.0, -0.48), INK)
		box(0.06, 0.14, 0.06, at(0, 0.0, -0.26), YELLOW)
	end,
}

-- Rifles ----------------------------------------------------------------------------------------------------
DEFS.TranqRifle = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.3, -3.05),
	Foregrip = Vector3.new(0, 0.05, -0.9),
	Gem = Vector3.new(0.21, 0.22, 0.06),
	Build = function()
		local steel = Color3.fromRGB(92, 118, 146)
		local tranq = Color3.fromRGB(90, 206, 255)
		stock(WOOD, INK, WOODL)
		grip(WOODD)
		box(0.42, 0.42, 1.4, at(0, 0.22, -0.35), steel) -- receiver
		box(0.44, 0.06, 1.2, at(0, 0.44, -0.35), BlockKit.Shade(steel, 1.35))
		box(0.38, 0.34, 1.5, at(0, 0.1, -1.4), WOOD) -- forend
		box(0.4, 0.06, 1.3, at(0, 0.04, -1.4), WOODD)
		rod(1.9, 0.2, at(0, 0.3, -2.05), DARKG) -- barrel
		box(0.3, 0.3, 0.22, at(0, 0.3, -2.84), DARKG)
		glow(0.14, 0.14, 0.26, at(0, 0.3, -3.0), tranq) -- dart tip ready in the muzzle
		scope(0.68, -0.4, 1.1, DARKG, tranq)
		box(0.3, 0.42, 0.5, at(0, -0.12, -0.62), DARKG) -- dart magazine
		glow(0.32, 0.12, 0.36, at(0, -0.1, -0.62), tranq) -- window with the darts
		rod(0.5, 0.2, at(0.27, 0.2, -0.55), LIGHTG) -- CO2 canister
		box(0.22, 0.22, 0.06, at(0.27, 0.2, -0.82), INK)
		box(0.3, 0.07, 0.07, at(0.3, 0.3, 0.05), LIGHTG) -- bolt handle
		box(0.14, 0.14, 0.14, at(0.47, 0.3, 0.05), INK)
	end,
}

DEFS.HarpoonGun = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.32, -3.2),
	Foregrip = Vector3.new(0, -0.05, -0.9),
	Gem = Vector3.new(0.27, 0.3, -0.42),
	Build = function()
		stock(DARKG)
		grip(DARKG)
		drum(2.2, 0.52, at(0, 0.3, -0.9), YELLOW) -- pressure tube
		for _, z in { -0.15, -0.7, -1.25, -1.8 } do
			box(0.56, 0.56, 0.08, at(0, 0.3, z), INK) -- bands
		end
		box(0.6, 0.6, 0.16, at(0, 0.3, -2.02), DARKG) -- front cap
		rod(1.4, 0.12, at(0, 0.32, -2.7), LIGHTG) -- harpoon shaft
		box(0.18, 0.18, 0.12, at(0, 0.32, -3.06), RED) -- collar
		point(at(0, 0.32, -3.1), 0.1, 0.24, 0.5, LIGHTG) -- harpoon head
		point(at(0, 0.32, -2.84) * ry(180), 0.08, 0.16, 0.24, LIGHTG) -- barbs
		drum(0.24, 0.52, at(0.36, 0.1, -0.25) * ry(90), DARKG) -- reel on the side
		drum(0.28, 0.4, at(0.36, 0.1, -0.25) * ry(90), ORANGE) -- rope on the reel
		box(0.06, 0.3, 0.06, at(0.52, 0.0, -0.25), LIGHTG) -- crank
		box(0.12, 0.12, 0.12, at(0.52, -0.16, -0.25), RED)
		box(0.05, 0.05, 2.8, at(0.14, 0.58, -1.6), ORANGE) -- tether line to the harpoon
		box(0.26, 0.22, 0.5, at(0, 0.7, -0.5), DARKG) -- sight
		glow(0.18, 0.12, 0.04, at(0, 0.72, -0.76), Color3.fromRGB(120, 220, 255))
		box(0.06, 0.24, 0.24, at(-0.28, 0.3, -0.45), LIGHTG) -- pressure gauge
		box(0.07, 0.16, 0.16, at(-0.29, 0.3, -0.45), WHITE)
		box(0.08, 0.1, 0.03, at(-0.31, 0.33, -0.45), RED)
		box(0.26, 0.5, 0.42, at(0, -0.15, -1.0), DARKG) -- foregrip
	end,
}

DEFS.ScatterBlaster = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.3, -2.75),
	Foregrip = Vector3.new(0, 0.05, -0.9),
	Gem = Vector3.new(0.23, 0.26, 0.08),
	Build = function()
		stock(WOOD, INK, WOODL)
		grip(WOODD)
		box(0.44, 0.46, 1.1, at(0, 0.2, -0.3), MIDG) -- receiver
		box(0.46, 0.12, 0.38, at(0, 0.0, -0.5), ORANGE) -- shell carrier
		rod(1.95, 0.28, at(0, 0.38, -1.75), DARKG) -- barrel
		rod(1.6, 0.24, at(0, 0.1, -1.55), DARKG) -- magazine tube
		box(0.36, 0.1, 1.3, at(0, 0.56, -1.75), MIDG) -- heat shield
		for i = 0, 4 do
			box(0.38, 0.11, 0.08, at(0, 0.56, -1.25 - i * 0.24), INK)
		end
		box(0.46, 0.34, 0.8, at(0, 0.08, -1.15), WOOD) -- pump
		for _, z in { -0.85, -1.15, -1.45 } do
			box(0.48, 0.36, 0.06, at(0, 0.08, z), WOODD)
		end
		box(0.44, 0.66, 0.24, at(0, 0.25, -2.63), MIDG) -- chunky muzzle block over both tubes
		bore(0.18, 0.38, -2.76)
		box(0.14, 0.14, 0.04, at(0, 0.1, -2.76), DARKG)
		glow(0.1, 0.1, 0.1, at(0, 0.66, -2.5), ORANGE) -- bead sight
		for i = 0, 3 do
			box(0.3, 0.13, 0.13, at(0.2, 0.24, -0.06 - i * 0.16), RED) -- side-saddle shells
			box(0.06, 0.14, 0.14, at(0.37, 0.24, -0.06 - i * 0.16), BRASS)
		end
	end,
}

DEFS.BolaLauncher = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.38, -2.3),
	Foregrip = Vector3.new(0, -0.1, -0.9),
	Gem = Vector3.new(0.4, 0.38, -0.4),
	Build = function()
		stock(DARKG)
		grip(DARKG)
		drum(2.1, 0.78, at(0, 0.38, -1.15), OLIVE) -- launch tube
		drum(0.2, 0.88, at(0, 0.38, -2.15), DARKG) -- end rings
		drum(0.2, 0.88, at(0, 0.38, -0.2), DARKG)
		for _, z in { -0.62, -1.15, -1.68 } do
			drum(0.08, 0.82, at(0, 0.38, z), ORANGE) -- bands
		end
		box(0.6, 0.6, 0.04, at(0, 0.38, -2.26), INK) -- dark mouth
		knob(0.3, at(-0.18, 0.42, -2.3), BONE) -- the loaded bola: two weights + cord
		knob(0.3, at(0.18, 0.34, -2.3), BONE)
		box(0.36, 0.05, 0.05, at(0, 0.38, -2.3) * rz(-14), Color3.fromRGB(196, 150, 96))
		box(0.42, 0.32, 0.5, at(0, 0.92, -0.6), DARKG) -- sight box
		glow(0.3, 0.16, 0.04, at(0, 0.92, -0.87), Color3.fromRGB(120, 220, 255))
		box(0.26, 0.52, 0.4, at(0, -0.15, -1.0), DARKG) -- foregrip
	end,
}

DEFS.VolcanicRepeater = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.32, -3.0),
	Foregrip = Vector3.new(0, -0.05, -0.9),
	Gem = Vector3.new(0.24, 0.12, 0.12),
	Build = function()
		local basalt = Color3.fromRGB(166, 120, 98)
		local basaltD = Color3.fromRGB(120, 90, 78)
		local lava = Color3.fromRGB(255, 116, 30)
		stock(basalt, INK, BlockKit.Shade(basalt, 1.3))
		grip(basaltD)
		box(0.46, 0.5, 1.6, at(0, 0.24, -0.5), basalt) -- receiver
		glow(0.48, 0.05, 0.32, at(0, 0.3, -0.12) * rx(28), lava) -- lava crack zig-zag
		glow(0.48, 0.05, 0.34, at(0, 0.3, -0.4) * rx(-28), lava)
		glow(0.48, 0.05, 0.32, at(0, 0.28, -0.68) * rx(30), lava)
		box(0.4, 0.36, 1.1, at(0, 0.22, -1.7), basaltD) -- handguard
		for i = 0, 3 do
			glow(0.3, 0.04, 0.12, at(0, 0.41, -1.32 - i * 0.25), lava) -- vents
		end
		box(0.22, 0.18, 0.26, at(0.12, 0.54, -0.95) * ry(20) * rz(12), basalt) -- rocky chunks
		box(0.18, 0.16, 0.22, at(-0.1, 0.52, -1.18) * ry(-15) * rz(-10), basaltD)
		rod(0.9, 0.2, at(0, 0.3, -2.55), DARKG) -- barrel
		box(0.36, 0.36, 0.32, at(0, 0.3, -2.9), INK) -- muzzle brake
		glow(0.38, 0.08, 0.08, at(0, 0.3, -2.85), lava)
		bore(0.16, 0.3, -3.07, lava)
		box(0.3, 0.9, 0.46, at(0, -0.3, -0.75) * rx(12), lava, NEON) -- magma magazine
		box(0.34, 0.1, 0.5, at(0, -0.74, -0.85) * rx(12), INK)
		box(0.22, 0.26, 0.5, at(0, 0.62, -0.4), INK) -- red dot
		glow(0.1, 0.1, 0.04, at(0, 0.66, -0.66), Color3.fromRGB(255, 50, 40))
		box(0.2, 0.44, 0.3, at(0, -0.12, -1.1), basaltD) -- vertical foregrip
		box(0.3, 0.08, 0.12, at(0.24, 0.32, 0.1), lava, NEON) -- charging handle
	end,
}

DEFS.SonicEmitter = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.32, -2.2),
	Foregrip = Vector3.new(0, -0.05, -0.9),
	Gem = Vector3.new(0.24, 0.16, -0.2),
	Build = function()
		local cyan = Color3.fromRGB(80, 224, 255)
		local face = Color3.fromRGB(58, 68, 90)
		stock(WHITE, DARKG, Color3.fromRGB(200, 206, 220))
		grip(DARKG)
		box(0.46, 0.5, 1.6, at(0, 0.25, -0.6), WHITE) -- body
		box(0.48, 0.1, 1.4, at(0, 0.1, -0.6), LIGHTG) -- side panel line
		glow(0.32, 0.26, 0.9, at(0, 0.62, -0.5), cyan) -- power cell
		box(0.36, 0.3, 0.08, at(0, 0.62, -0.05), DARKG)
		box(0.36, 0.3, 0.08, at(0, 0.62, -0.95), DARKG)
		box(0.4, 0.4, 0.4, at(0, 0.32, -1.55), LIGHTG) -- neck
		glow(0.44, 0.44, 0.05, at(0, 0.32, -1.62), cyan)
		box(0.7, 0.7, 0.2, at(0, 0.32, -1.85), WHITE)
		box(1.1, 1.1, 0.12, at(0, 0.32, -2.04), WHITE) -- dish back plate
		box(0.9, 0.9, 0.04, at(0, 0.32, -2.12), face) -- dish: concentric squares
		glow(0.66, 0.66, 0.04, at(0, 0.32, -2.13), cyan)
		box(0.46, 0.46, 0.04, at(0, 0.32, -2.14), face)
		glow(0.18, 0.18, 0.04, at(0, 0.32, -2.15), cyan)
		box(0.05, 0.05, 1.0, at(0.25, 0.48, -1.0), ORANGE) -- power cables
		box(0.05, 0.05, 1.0, at(-0.25, 0.48, -1.0), cyan, NEON)
		box(0.24, 0.42, 0.32, at(0, -0.12, -1.05), DARKG) -- foregrip
	end,
}

DEFS.ChronoRifle = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.32, -3.2),
	Foregrip = Vector3.new(0, 0.05, -0.9),
	Gem = Vector3.new(0.23, 0.24, 0.1),
	Build = function()
		local navy = Color3.fromRGB(76, 94, 168)
		local time = Color3.fromRGB(120, 204, 255)
		stock(WHITE, navy, Color3.fromRGB(206, 212, 228))
		grip(navy)
		box(0.44, 0.48, 1.5, at(0, 0.24, -0.45), navy) -- receiver
		box(0.46, 0.06, 1.3, at(0, 0.45, -0.45), GOLD)
		box(0.38, 0.36, 1.2, at(0, 0.18, -1.6), WHITE) -- handguard
		for _, z in { -1.25, -1.6, -1.95 } do
			glow(0.42, 0.4, 0.07, at(0, 0.18, z), time) -- glowing time rings
		end
		rod(1.0, 0.22, at(0, 0.32, -2.65), navy) -- barrel
		for _, z in { -2.4, -2.7 } do
			glow(0.3, 0.3, 0.06, at(0, 0.32, z), time)
		end
		muzzle(0.32, -3.2, 0.34, GOLD, time)
		scope(0.74, -0.5, 1.3, navy, time, GOLD)
		mag(navy, -0.75, 0.62)
		glow(0.3, 0.14, 0.3, at(0, -0.24, -0.72) * rx(10), time)
		drum(0.06, 0.5, at(0.24, 0.24, -0.45) * ry(90), GOLD) -- clock dial on the side
		drum(0.07, 0.38, at(0.245, 0.24, -0.45) * ry(90), WHITE)
		box(0.03, 0.14, 0.04, at(0.285, 0.29, -0.45), INK) -- hands
		box(0.03, 0.04, 0.12, at(0.285, 0.24, -0.5), INK)
		glow(0.03, 0.05, 0.05, at(0.29, 0.24, -0.45), time)
	end,
}

DEFS.BigGameExpress = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.34, -3.3),
	Foregrip = Vector3.new(0, 0.08, -0.9),
	Gem = Vector3.new(0.24, 0.32, -0.45),
	Build = function()
		stock(WOOD, INK, WOODL)
		grip(WOOD)
		box(0.46, 0.46, 0.9, at(0, 0.22, -0.2), LIGHTG) -- silver action
		box(0.48, 0.2, 0.6, at(0, 0.18, -0.15), GOLD) -- gold engraving panel
		box(0.5, 0.06, 0.4, at(0, 0.18, -0.15), BlockKit.Shade(GOLD, 0.75))
		box(0.42, 0.3, 1.5, at(0, 0.12, -1.4), WOOD) -- splinter forend
		box(0.44, 0.06, 1.3, at(0, 0.06, -1.4), WOODD)
		for _, x in { -0.11, 0.11 } do
			rod(2.6, 0.2, at(x, 0.38, -1.95), DARKG) -- side-by-side barrels
			box(0.1, 0.1, 0.04, at(x, 0.38, -3.27), INK) -- bores
		end
		box(0.14, 0.06, 2.5, at(0, 0.5, -1.95), INK) -- rib
		box(0.46, 0.26, 0.14, at(0, 0.38, -3.18), DARKG) -- muzzle band
		box(0.18, 0.12, 0.12, at(0, 0.56, -0.6), INK) -- express sight
		box(0.08, 0.1, 0.08, at(0, 0.56, -3.12), BONE) -- ivory bead
		box(0.1, 0.1, 0.12, at(0, -0.04, -1.9), INK) -- sling swivel
	end,
}

DEFS.AmberCannon = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.42, -2.6),
	Foregrip = Vector3.new(0, -0.15, -0.9),
	Gem = Vector3.new(0.47, 0.42, -0.58),
	Build = function()
		local bronze = Color3.fromRGB(184, 124, 62)
		local amber = Color3.fromRGB(255, 166, 40)
		stock(DARKG)
		grip(DARKG)
		drum(2.4, 0.92, at(0, 0.42, -1.2), OLIVE) -- heavy barrel
		for _, z in { -0.3, -0.85, -1.4, -1.95 } do
			drum(0.12, 1.0, at(0, 0.42, z), bronze) -- bands
		end
		drum(0.3, 1.08, at(0, 0.42, -2.45), bronze) -- muzzle
		box(0.62, 0.62, 0.04, at(0, 0.42, -2.61), INK)
		knob(0.42, at(0, 0.42, -2.62), amber, NEON) -- the amber shot, loaded
		box(0.28, 0.36, 0.28, at(0, 0.84, -0.2), DARKG) -- hopper neck
		-- amber hopper: a bronze cage full of glowing amber
		knob(0.66, at(0, 1.2, -0.2), amber, NEON)
		box(0.86, 0.12, 0.86, at(0, 0.92, -0.2), bronze)
		box(0.86, 0.12, 0.86, at(0, 1.5, -0.2), bronze)
		for _, x in { -0.37, 0.37 } do
			for _, z in { -0.37, 0.37 } do
				box(0.12, 0.6, 0.12, at(x, 1.21, -0.2 + z), bronze)
			end
		end
		box(0.4, 0.14, 0.4, at(0, 1.62, -0.2), DARKG) -- hopper cap
		box(0.12, 0.12, 1.6, at(0.5, 0.42, -1.0), bronze) -- pressure pipe
		box(0.06, 0.26, 0.26, at(0.52, 0.66, -0.4), LIGHTG) -- gauge
		box(0.07, 0.18, 0.18, at(0.53, 0.66, -0.4), WHITE)
		box(0.28, 0.56, 0.42, at(0, -0.2, -1.0), DARKG) -- foregrip
	end,
}

-- Melee -------------------------------------------------------------------------------------------------------
DEFS.Machete = {
	Hold = "Melee",
	Muzzle = Vector3.new(0, 0.1, -2.6),
	Gem = Vector3.new(0.17, 0.04, -0.42),
	Build = function()
		box(0.3, 0.36, 0.95, at(0, 0, 0.1), INK) -- handle
		for _, z in { -0.2, 0.08, 0.36 } do
			box(0.32, 0.38, 0.08, at(0, 0, z), ORANGE) -- wrap bands
		end
		box(0.34, 0.42, 0.16, at(0, 0, 0.62), DARKG) -- pommel
		box(0.34, 0.52, 0.14, at(0, 0.04, -0.42), DARKG) -- guard
		box(0.08, 0.5, 2.0, at(0, 0.08, -1.48), LIGHTG) -- blade
		wdg(0.08, 0.5, 0.56, at(0, 0.08, -2.76), LIGHTG) -- tip
		box(0.09, 0.12, 2.0, at(0, -0.12, -1.48), WHITE) -- bright edge
		box(0.09, 0.06, 1.5, at(0, 0.2, -1.4), MIDG) -- fuller groove
	end,
}

DEFS.BoneClub = {
	Hold = "Melee",
	Muzzle = Vector3.new(0, 0, -2.8),
	Gem = Vector3.new(0.2, 0, 0.68),
	Build = function()
		rod(1.0, 0.34, at(0, 0, 0.1), LEATHER) -- grip
		for _, z in { -0.2, 0.1, 0.4 } do
			rod(0.08, 0.38, at(0, 0, z), BONED)
		end
		knob(0.4, at(0, 0, 0.68), BONED) -- pommel
		rod(2.2, 0.42, at(0, 0, -1.4), BONE) -- shaft
		rod(0.12, 0.46, at(0, 0, -0.6), RED) -- red wrap
		knob(1.0, at(0, 0, -2.6), BONE) -- big knobby head
		knob(0.62, at(0.12, 0.22, -2.3), BONED)
		for i = 0, 2 do
			spike(at(0, 0.44, -2.3 - i * 0.26), 0.14, 0.3, 0.36, BONE) -- spikes
		end
		spike(at(0.44, 0, -2.6) * rz(-90), 0.14, 0.3, 0.32, BONE)
		spike(at(-0.44, 0, -2.6) * rz(90), 0.14, 0.3, 0.32, BONE)
		spike(at(0, -0.44, -2.6) * rz(180), 0.14, 0.3, 0.32, BONE)
	end,
}

DEFS.ObsidianSpear = {
	Hold = "Spear",
	Muzzle = Vector3.new(0, 0, -4.6),
	Foregrip = Vector3.new(0, 0, -1.3),
	Gem = Vector3.new(0.14, 0, -3.6),
	Build = function()
		local obs = Color3.fromRGB(86, 64, 124)
		rod(5.6, 0.2, at(0, 0, -1.0), WOOD) -- shaft
		rod(0.6, 0.25, at(0, 0, 0.5), INK) -- grip wrap
		rod(0.5, 0.26, at(0, 0, -3.6), INK) -- binding
		point(at(0, 0, -3.85), 0.12, 0.32, 0.9, obs) -- obsidian blade
		point(at(0, 0, -3.85) * ry(180), 0.12, 0.32, 0.3, obs)
		glow(0.13, 0.04, 0.8, at(0, 0, -4.2), Color3.fromRGB(170, 100, 255)) -- glint
		box(0.04, 0.5, 0.18, at(0, -0.28, -3.45) * rz(-25), RED, SMOOTH) -- feathers
		box(0.04, 0.5, 0.18, at(0, -0.28, -3.55) * rz(25), BONE, SMOOTH)
		knob(0.3, at(0, 0, 1.75), obs) -- butt cap
	end,
}

DEFS.RaptorClaws = {
	Hold = "Melee",
	Muzzle = Vector3.new(0, 0, -1.8),
	Gem = Vector3.new(0.35, 0.33, -0.05),
	Build = function()
		box(0.66, 0.6, 0.85, at(0, 0, 0), LEATHER) -- glove
		box(0.7, 0.14, 0.55, at(0, 0.33, -0.05), MIDG) -- back plate
		for _, z in { 0.06, -0.16 } do
			spike(at(0, 0.4, z), 0.1, 0.18, 0.16, LIGHTG)
		end
		for _, z in { 0.22, -0.26 } do
			box(0.7, 0.64, 0.1, at(0, 0, z), INK) -- straps
		end
		for i, x in { -0.2, 0, 0.2 } do
			local len = if i == 2 then 1.6 else 1.3
			box(0.14, 0.14, 0.14, at(x, 0.14, -0.44), LIGHTG) -- knuckle studs
			point(at(x, 0.02, -0.42) * rx(-10), 0.1, 0.16, len, BONE) -- big claws, curving down
			box(0.11, 0.2, 0.12, at(x, 0.02, -0.46), BONED)
		end
	end,
}

-- Gadgets -----------------------------------------------------------------------------------------------------
DEFS.MotionScanner = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0.2, -1),
	Build = function()
		box(0.8, 0.3, 1.2, at(0, 0, -0.4), OLIVE)
		box(0.7, 0.06, 0.84, at(0, 0.16, -0.5), INK) -- bezel
		glow(0.6, 0.06, 0.7, at(0, 0.18, -0.5), Color3.fromRGB(80, 255, 150)) -- screen
		box(0.04, 0.07, 0.3, at(0, 0.2, -0.6) * ry(35), INK) -- sweep line
		glow(0.08, 0.08, 0.08, at(0.18, 0.2, -0.7), WHITE) -- blip
		box(0.3, 0.4, 0.4, at(0, -0.3, 0.0), DARKG) -- handle
		box(0.08, 0.5, 0.08, at(0.3, 0.38, 0.1), INK) -- antenna
		glow(0.12, 0.12, 0.12, at(0.3, 0.66, 0.1), RED)
		box(0.82, 0.1, 0.2, at(0, -0.06, 0.1), ORANGE)
	end,
}
DEFS.DinoCall = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0, -1.6),
	Build = function()
		box(0.2, 0.2, 0.2, at(0, 0, 0.38), BONE) -- mouthpiece
		box(0.3, 0.3, 0.5, at(0, 0, 0.05), WOOD)
		box(0.4, 0.4, 0.4, at(0, 0, -0.4), WOOD)
		box(0.52, 0.52, 0.3, at(0, 0, -0.75), WOODD)
		box(0.66, 0.66, 0.3, at(0, 0, -1.05), WOOD)
		box(0.8, 0.8, 0.12, at(0, 0, -1.25), BONE) -- bell
		box(0.5, 0.5, 0.04, at(0, 0, -1.32), INK)
		box(0.04, 0.4, 0.14, at(0.22, -0.3, -0.4) * rz(20), RED) -- tassel
	end,
}
DEFS.GrappleHook = {
	Hold = "Pistol",
	Muzzle = Vector3.new(0, 0.3, -2.05),
	Foregrip = Vector3.new(-0.18, -0.15, 0.05),
	Build = function()
		pgrip(DARKG, ORANGE)
		box(0.42, 0.4, 1.0, at(0, 0.22, -0.25), OLIVE) -- body
		drum(1.15, 0.42, at(0, 0.3, -1.15), ORANGE) -- pressure barrel
		for i = 0, 3 do
			box(0.46, 0.46, 0.06, at(0, 0.3, -0.7 - i * 0.26), INK)
		end
		drum(0.3, 0.62, at(0.32, 0.2, 0.1) * ry(90), DARKG) -- winch drum
		drum(0.32, 0.46, at(0.32, 0.2, 0.1) * ry(90), Color3.fromRGB(150, 140, 120)) -- cable coil
		box(0.06, 0.06, 0.32, at(0.5, 0.2, 0.22), LIGHTG) -- crank
		box(0.12, 0.12, 0.12, at(0.5, 0.2, 0.38), ORANGE)
		rail(0.46, -0.4, 0.8)
		box(0.06, 0.2, 0.2, at(-0.24, 0.34, -0.15), LIGHTG) -- gauge
		box(0.07, 0.13, 0.13, at(-0.25, 0.34, -0.15), WHITE)
		box(0.3, 0.3, 0.3, at(0, 0.3, -1.8), LIGHTG) -- the loaded claw
		for k = 0, 2 do
			local spin = at(0, 0.3, -1.9) * CFrame.Angles(0, 0, k * math.rad(120))
			box(0.08, 0.08, 0.4, spin * CFrame.new(0, 0.15, -0.12) * rx(30), LIGHTG)
			box(0.08, 0.08, 0.2, spin * CFrame.new(0, 0.27, -0.3) * rx(-45), WHITE)
		end
	end,
}

-- Boss drops (v92) ----------------------------------------------------------------------------------------
local BLOOD = Color3.fromRGB(184, 44, 44)
local EMBER = Color3.fromRGB(255, 112, 30)
local SHADOW = Color3.fromRGB(164, 82, 244)
local TIDE = Color3.fromRGB(60, 232, 222)

DEFS.TyrantCleaver = {
	Hold = "Melee",
	Muzzle = Vector3.new(0, 0.2, -3.2),
	Gem = Vector3.new(0.15, 0, -0.42),
	Build = function()
		local blade = Color3.fromRGB(190, 64, 56)
		rod(1.0, 0.32, at(0, 0, 0.15), BLOOD) -- grip
		for i = 0, 3 do
			rod(0.05, 0.35, at(0, 0, -0.2 + i * 0.22), INK)
		end
		knob(0.42, at(0, 0, 0.72), BONE) -- knuckle pommel
		box(0.26, 1.3, 0.26, at(0, 0.1, -0.42), Color3.fromRGB(132, 58, 50)) -- crossguard
		spike(at(0, 0.75, -0.42), 0.16, 0.26, 0.36, BONE)
		spike(at(0, -0.55, -0.42) * rz(180), 0.16, 0.26, 0.36, BONE)
		box(0.14, 0.9, 2.4, at(0, 0.2, -1.7), blade) -- wide jawbone blade
		wdg(0.14, 0.9, 0.7, at(0, 0.2, -3.25), blade)
		box(0.15, 0.16, 2.6, at(0, -0.2, -1.8), Color3.fromRGB(232, 226, 220)) -- cutting edge
		glow(0.155, 0.06, 2.2, at(0, 0.24, -1.7), Color3.fromRGB(255, 52, 40)) -- blood vein
		for i = 0, 5 do
			spike(at(0, 0.64, -0.75 - i * 0.42), 0.1, 0.26, 0.3, BONE) -- the king's teeth
		end
	end,
}

DEFS.QuakeMaul = {
	Hold = "Melee",
	Muzzle = Vector3.new(0, 0, -4.2),
	Gem = Vector3.new(0.16, 0, -2.75),
	Build = function()
		local stone = Color3.fromRGB(132, 128, 146)
		local iron = Color3.fromRGB(104, 108, 126)
		rod(3.6, 0.28, at(0, 0, -1.4), WOOD) -- haft
		rod(1.0, 0.34, at(0, 0, 0.1), LEATHER) -- grip wrap
		for _, z in { -1.0, -1.6, -2.2 } do
			rod(0.1, 0.36, at(0, 0, z), GOLD)
		end
		box(1.7, 1.0, 1.0, at(0, 0, -3.6), stone) -- huge stone head
		box(1.76, 0.18, 1.06, at(0, 0.35, -3.6), iron)
		box(1.76, 0.18, 1.06, at(0, -0.35, -3.6), iron)
		box(0.16, 0.82, 0.82, at(-0.9, 0, -3.6), iron) -- striking faces
		box(0.16, 0.82, 0.82, at(0.9, 0, -3.6), iron)
		glow(0.5, 0.5, 1.04, at(0, 0, -3.6), Color3.fromRGB(255, 122, 30)) -- glowing core
		glow(1.72, 0.06, 0.2, at(0, 0.12, -3.1), Color3.fromRGB(255, 122, 30)) -- cracks
		for _, x in { -0.55, 0.55 } do
			for _, y in { -0.25, 0.25 } do
				box(0.14, 0.14, 0.06, at(x, y, -4.11), LIGHTG) -- rivets
			end
		end
	end,
}

DEFS.EmberLance = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.32, -3.7),
	Foregrip = Vector3.new(0, 0.02, -1.0),
	Gem = Vector3.new(0.23, 0.36, 0.05),
	Build = function()
		local basalt = Color3.fromRGB(166, 114, 88)
		local basaltD = Color3.fromRGB(120, 86, 70)
		stock(basaltD, INK, basalt)
		grip(basaltD)
		box(0.44, 0.5, 1.7, at(0, 0.24, -0.45), basalt) -- receiver
		glow(0.46, 0.08, 1.5, at(0, 0.5, -0.45), EMBER) -- top seam
		glow(0.46, 0.05, 1.3, at(0, 0.16, -0.5), EMBER) -- side seam
		box(0.38, 0.34, 1.2, at(0, 0.16, -1.85), basalt) -- handguard
		rod(1.9, 0.2, at(0, 0.32, -2.6), DARKG) -- long barrel
		for i, z in { -2.6, -2.8, -3.0, -3.2 } do
			box(0.32, 0.32, 0.06, at(0, 0.32, z), if i % 2 == 0 then EMBER else Color3.fromRGB(160, 74, 50), if i % 2 == 0 then NEON else SMOOTH) -- heat fins
		end
		box(0.34, 0.34, 0.36, at(0, 0.32, -3.5), basaltD) -- muzzle brake
		glow(0.36, 0.1, 0.12, at(0, 0.32, -3.45), EMBER)
		bore(0.14, 0.32, -3.69, EMBER)
		box(0.28, 0.74, 0.4, at(0, -0.25, -0.75) * rx(10), EMBER, NEON) -- ember crystal magazine
		box(0.32, 0.12, 0.44, at(0, -0.64, -0.82) * rx(10), INK)
		scope(0.74, -0.45, 1.3, basaltD, Color3.fromRGB(255, 164, 60), EMBER)
		for _, x in { -0.1, 0.1 } do
			box(0.06, 0.06, 0.8, at(x, -0.04, -2.25), DARKG) -- folded bipod
		end
	end,
}

DEFS.ShadowfangSMG = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.28, -2.2),
	Foregrip = Vector3.new(0, -0.15, -0.95),
	Gem = Vector3.new(0.21, 0.14, 0.05),
	Build = function()
		local void = Color3.fromRGB(110, 86, 170)
		local voidD = Color3.fromRGB(82, 64, 124)
		box(0.07, 0.07, 0.8, at(0.12, 0.25, 0.55), INK) -- folding wire stock
		box(0.07, 0.07, 0.8, at(-0.12, 0.25, 0.55), INK)
		box(0.32, 0.52, 0.12, at(0, 0.15, 0.95), INK)
		grip(voidD)
		box(0.4, 0.44, 1.3, at(0, 0.22, -0.4), void) -- receiver
		glow(0.42, 0.05, 1.2, at(0, 0.32, -0.4), SHADOW) -- glowing side line
		rail(0.48, -0.4, 0.9)
		drum(0.9, 0.34, at(0, 0.28, -1.5), void) -- suppressor
		for _, z in { -1.2, -1.48, -1.76 } do
			drum(0.05, 0.38, at(0, 0.28, z), SHADOW, NEON)
		end
		bore(0.14, 0.28, -1.96)
		box(0.22, 0.5, 0.36, at(0, -0.2, -0.6) * rx(12), BONE) -- curved fang magazine
		spike(at(0, -0.44, -0.66) * rx(12) * rz(180), 0.22, 0.36, 0.42, BONE)
		box(0.2, 0.38, 0.3, at(0, -0.15, -0.95), voidD) -- foregrip
		box(0.06, 0.26, 0.06, at(0.1, 0.58, -0.3), INK) -- holo sight
		box(0.06, 0.26, 0.06, at(-0.1, 0.58, -0.3), INK)
		glow(0.16, 0.16, 0.04, at(0, 0.62, -0.3), SHADOW)
	end,
}

DEFS.Tidebreaker = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.34, -2.75),
	Foregrip = Vector3.new(0, 0.05, -0.95),
	Gem = Vector3.new(0.26, 0.2, 0.08),
	Build = function()
		local deep = Color3.fromRGB(46, 140, 166)
		local deepD = Color3.fromRGB(38, 108, 130)
		stock(deep, INK, BlockKit.Shade(deep, 1.35))
		grip(deepD)
		box(0.5, 0.5, 1.0, at(0, 0.22, -0.25), Color3.fromRGB(56, 130, 150)) -- receiver
		for _, x in { -0.14, 0.14 } do
			rod(1.9, 0.26, at(x, 0.36, -1.7), Color3.fromRGB(92, 106, 116)) -- double barrel
		end
		box(0.62, 0.34, 0.2, at(0, 0.36, -2.62), deep) -- muzzle block
		for _, x in { -0.14, 0.14 } do
			glow(0.12, 0.12, 0.04, at(x, 0.36, -2.73), TIDE)
		end
		box(0.54, 0.32, 0.9, at(0, 0.08, -1.2), deep) -- forend
		glow(0.26, 0.26, 0.5, at(0, 0.66, -0.3) * rz(45), TIDE) -- lure crystal
		knob(0.3, at(0.28, 0.2, -0.35), TIDE, NEON)
		for i = 0, 2 do
			spike(at(0, 0.48, -1.0 - i * 0.45), 0.08, 0.36, 0.3, BONE) -- shell fins
		end
		glow(0.52, 0.1, 0.4, at(0, 0.0, -0.55), TIDE) -- shell carrier glow
	end,
}

-- Fishing drops (v107) ---------------------------------------------------------------------------------
local CORAL = Color3.fromRGB(255, 132, 112)
local SEA = Color3.fromRGB(52, 160, 186)
local AQUA = Color3.fromRGB(120, 242, 255)

DEFS.ReefRepeater = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.3, -2.75),
	Foregrip = Vector3.new(0, -0.1, -1.05),
	Gem = Vector3.new(0.21, 0.2, 0.06),
	Build = function()
		local seaD = Color3.fromRGB(44, 126, 148)
		stock(seaD, INK, SEA)
		grip(Color3.fromRGB(40, 108, 128))
		box(0.42, 0.46, 1.5, at(0, 0.22, -0.45), SEA) -- receiver
		glow(0.44, 0.06, 1.3, at(0, 0.45, -0.45), AQUA)
		box(0.36, 0.32, 1.0, at(0, 0.14, -1.55), seaD) -- handguard
		rod(1.0, 0.18, at(0, 0.3, -2.25), DARKG) -- barrel
		muzzle(0.3, -2.75, 0.3, seaD)
		box(0.3, 0.75, 0.42, at(0, -0.3, -0.7) * rx(8), CORAL) -- coral magazine
		box(0.14, 0.24, 0.14, at(0.2, -0.46, -0.6) * rz(-30), Color3.fromRGB(255, 196, 186))
		box(0.12, 0.2, 0.12, at(-0.19, -0.24, -0.82) * rz(30), Color3.fromRGB(255, 196, 186))
		for i = 0, 3 do
			box(0.12, 0.1, 0.12, at(0.2, 0.08 + (i % 2) * 0.12, -1.25 - i * 0.18), BONE) -- barnacles
		end
		spike(at(-0.2, 0.2, -0.3) * rz(90), 0.08, 0.4, 0.26, Color3.fromRGB(244, 214, 184)) -- shell
		glow(0.14, 0.14, 0.3, at(0, 0.56, -0.35), AQUA) -- sight
	end,
}

DEFS.RiptideRifle = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.32, -3.4),
	Foregrip = Vector3.new(0, 0.02, -1.05),
	Gem = Vector3.new(0.22, 0.2, 0.06),
	Build = function()
		local navy = Color3.fromRGB(56, 120, 200)
		local wave = Color3.fromRGB(90, 222, 255)
		stock(navy, INK, BlockKit.Shade(navy, 1.4))
		grip(Color3.fromRGB(36, 80, 132))
		box(0.42, 0.5, 1.6, at(0, 0.24, -0.45), Color3.fromRGB(44, 104, 170)) -- receiver
		box(0.44, 0.08, 1.4, at(0, 0.5, -0.45), BRASS) -- brass top
		box(0.38, 0.34, 1.2, at(0, 0.16, -1.8), navy) -- handguard
		rod(1.7, 0.22, at(0, 0.32, -2.45), DARKG) -- barrel
		for _, z in { -2.55, -2.8, -3.05 } do
			glow(0.32, 0.32, 0.08, at(0, 0.32, z), wave) -- wave rings
		end
		muzzle(0.32, -3.4, 0.36, BRASS)
		spike(at(0, 0.54, -0.6), 0.08, 0.6, 0.4, BRASS) -- fin sight
		mag(wave, -0.75, 0.62, NEON) -- water cell
	end,
}

DEFS.LeviathanRailgun = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.32, -3.6),
	Foregrip = Vector3.new(0, 0.02, -1.1),
	Gem = Vector3.new(0.25, 0.36, 0.08),
	Build = function()
		local abyss = Color3.fromRGB(46, 98, 150)
		stock(abyss, INK, Color3.fromRGB(52, 100, 144))
		grip(Color3.fromRGB(30, 60, 92))
		box(0.48, 0.54, 1.7, at(0, 0.24, -0.45), Color3.fromRGB(38, 80, 122)) -- receiver
		glow(0.5, 0.06, 1.5, at(0, 0.24, -0.45), TIDE) -- core line
		for _, x in { -0.15, 0.15 } do
			box(0.12, 0.18, 2.0, at(x, 0.32, -2.35), GOLD) -- twin rails
		end
		for i = 0, 4 do
			glow(0.3, 0.3, 0.1, at(0, 0.32, -1.55 - i * 0.4), TIDE) -- coils
		end
		box(0.36, 0.3, 1.0, at(0, 0.05, -1.6), abyss) -- underbody
		for i = 0, 2 do
			spike(at(0, 0.51, -0.2 - i * 0.45), 0.08, 0.42, 0.42, BONE) -- fang fins
		end
		mag(TIDE, -0.75, 0.65, NEON) -- crystal cell
		knob(0.32, at(0, 0.32, -3.45), TIDE, NEON) -- muzzle orb
	end,
}

-- Crystal weapons (v113, mining drops) ------------------------------------------------------------------
DEFS.GeodeCarbine = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.3, -2.9),
	Foregrip = Vector3.new(0, -0.05, -1.0),
	Gem = Vector3.new(0.21, 0.22, 0.06),
	Build = function()
		local rock = Color3.fromRGB(132, 124, 138)
		local blue = Color3.fromRGB(80, 152, 255)
		stock(Color3.fromRGB(130, 104, 86), INK, Color3.fromRGB(160, 130, 108))
		grip(WOODD)
		box(0.42, 0.46, 1.5, at(0, 0.22, -0.45), Color3.fromRGB(96, 102, 120)) -- receiver
		glow(0.44, 0.05, 1.3, at(0, 0.44, -0.45), blue)
		box(0.38, 0.34, 1.1, at(0, 0.12, -1.55), rock) -- stone handguard
		box(0.2, 0.14, 0.3, at(0.14, 0.32, -1.3) * ry(25) * rz(15), rock) -- rocky bumps
		box(0.18, 0.12, 0.26, at(-0.13, 0.3, -1.75) * ry(-20) * rz(-15), BlockKit.Shade(rock, 0.8))
		rod(1.2, 0.18, at(0, 0.3, -2.25), DARKG) -- barrel
		glow(0.18, 0.18, 0.5, at(0, 0.3, -2.75), blue) -- crystal muzzle
		knob(0.72, at(0, -0.34, -0.7), rock) -- the geode magazine
		glow(0.5, 0.46, 0.46, at(0.14, -0.34, -0.7), blue) -- cracked open: crystals inside
		for i = 0, 2 do
			shard(at(-0.05 + i * 0.06, 0.44, -0.2 - i * 0.3) * rz((i - 1) * 17), 0.12, 0.4, blue)
		end
	end,
}

DEFS.PrismScatter = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.3, -2.7),
	Foregrip = Vector3.new(0, 0.0, -1.0),
	Gem = Vector3.new(0.25, 0.2, 0.1),
	Build = function()
		local purple = Color3.fromRGB(176, 92, 246)
		local frame = Color3.fromRGB(112, 92, 146)
		stock(Color3.fromRGB(86, 68, 110), INK, frame)
		grip(Color3.fromRGB(72, 56, 96))
		box(0.48, 0.5, 1.4, at(0, 0.22, -0.4), frame) -- receiver
		local prism = box(0.52, 0.52, 1.4, at(0, 0.28, -1.7), purple, GLASS) -- crystal prism barrel
		prism.Transparency = 0.25
		for i, c in { Color3.fromRGB(255, 90, 90), Color3.fromRGB(255, 200, 60), Color3.fromRGB(90, 255, 140), Color3.fromRGB(80, 170, 255) } do
			glow(0.08, 0.08, 1.3, at(-0.12 + (i - 1) * 0.08, 0.28, -1.7), c) -- rainbow core
		end
		box(0.64, 0.64, 0.2, at(0, 0.28, -2.45), frame) -- muzzle frame
		bore(0.3, 0.28, -2.56)
		box(0.38, 0.32, 0.8, at(0, -0.08, -1.3), Color3.fromRGB(72, 56, 96)) -- pump
		for i = 0, 3 do
			shard(at(0, 0.54, -1.2 - i * 0.28) * rz((i % 2 - 0.5) * 28), 0.1, 0.35 + i * 0.05, purple)
		end
	end,
}

DEFS.SunstoneSaber = {
	Hold = "Melee",
	Muzzle = Vector3.new(0, 0, -3.6),
	Gem = Vector3.new(0.11, -0.2, -0.9),
	Build = function()
		local gold = Color3.fromRGB(255, 196, 52)
		local shine = Color3.fromRGB(255, 236, 142)
		local amberD = Color3.fromRGB(214, 140, 30)
		rod(1.0, 0.3, at(0, 0, 0.15), LEATHER) -- grip
		for _, z in { -0.2, 0.5 } do
			rod(0.08, 0.34, at(0, 0, z), GOLD)
		end
		knob(0.42, at(0, 0, 0.72), gold, NEON) -- pommel gem
		-- crossguard across the blade's edges, sunstone shards sticking out up and down
		box(0.3, 1.0, 0.3, at(0, 0, -0.42), Color3.fromRGB(206, 154, 62))
		box(0.32, 0.3, 0.32, at(0, 0, -0.42), INK)
		glow(0.34, 0.16, 0.16, at(0, 0, -0.42), shine)
		shard(at(0, 0.5, -0.42), 0.18, 0.5, gold)
		shard(at(0, -0.5, -0.42) * rz(180), 0.18, 0.5, gold)
		-- the crystal blade: wide, faceted (light top half, darker bottom half), glowing heart
		box(0.18, 0.36, 2.4, at(0, 0.18, -1.8), gold)
		box(0.18, 0.36, 2.4, at(0, -0.18, -1.8), amberD)
		glow(0.2, 0.12, 2.2, at(0, 0, -1.75), shine) -- glowing heart of the blade
		box(0.2, 0.08, 2.4, at(0, 0.34, -1.8), Color3.fromRGB(255, 246, 200)) -- bright top edge
		point(at(0, 0, -3.0), 0.18, 0.36, 0.8, gold) -- sharp tip
		local core = knob(0.3, at(0, 0, -0.62), shine, NEON)
		sparkleOn(core, shine, 5)
	end,
}

DEFS.VoidheartRailgun = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.32, -3.7),
	Foregrip = Vector3.new(0, 0.02, -1.1),
	Gem = Vector3.new(0.25, 0.42, 0.08),
	Build = function()
		local obsidian = Color3.fromRGB(98, 68, 132)
		local void = Color3.fromRGB(255, 72, 184)
		stock(obsidian, INK, Color3.fromRGB(90, 64, 118))
		grip(Color3.fromRGB(70, 44, 90))
		box(0.48, 0.54, 1.7, at(0, 0.24, -0.45), obsidian) -- receiver
		glow(0.5, 0.06, 1.5, at(0, 0.24, -0.45), void) -- core line
		for _, x in { -0.17, 0.17 } do
			box(0.12, 0.22, 2.2, at(x, 0.32, -2.45), obsidian) -- obsidian rails
		end
		for i = 0, 3 do
			glow(0.36, 0.36, 0.08, at(0, 0.32, -1.6 - i * 0.5), void) -- void rings
		end
		local heart = knob(0.44, at(0, 0.76, -0.5), void, NEON) -- the voidcrystal heart in a cage
		for i = 0, 3 do
			local a = i * math.pi / 2 + math.pi / 4
			box(0.06, 0.52, 0.06, at(math.cos(a) * 0.26, 0.76, -0.5 + math.sin(a) * 0.26), LIGHTG)
		end
		box(0.6, 0.08, 0.6, at(0, 1.04, -0.5), obsidian)
		sparkleOn(heart, void, 6)
		for i = 0, 2 do
			shard(at(0, 0.5, -1.2 - i * 0.4) * rz((i - 1) * 20), 0.12, 0.45, Color3.fromRGB(110, 80, 140))
		end
		mag(void, -0.75, 0.65, NEON) -- crystal cell
		knob(0.32, at(0, 0.32, -3.55), void, NEON) -- muzzle orb
	end,
}

-- Pickaxes (v113, Config.Mining): held in the right fist, the haft runs out along -Z and the head
-- crosses it at the far end (points up and down along Y, curving back toward the hands like a real
-- pick). Muzzle = the centre of the head (chips and sparks fly from there).
local function pickPoint(z: number, side: number, len: number, color: Color3, mat: Enum.Material?, tip: Color3?, tipMat: Enum.Material?)
	-- three blocky segments, each bent a little further back toward the grip, then a sharp tip
	local y, zz, ang = 0.3 * side, z, 0
	local thick = 0.38
	for k = 1, 3 do
		local seg = len / 3
		ang += math.rad(11) * k
		local cf = at(0, y + side * seg / 2 * math.cos(ang), zz + seg / 2 * math.sin(ang)) * CFrame.Angles(side * ang, 0, 0)
		box(thick * 0.9, seg + 0.04, thick, cf, color, mat)
		y += side * seg * math.cos(ang)
		zz += seg * math.sin(ang)
		thick *= 0.82
	end
	local tipCf = at(0, y, zz) * CFrame.Angles(side * (ang + math.rad(10)), 0, 0) * (if side > 0 then CFrame.identity else CFrame.Angles(math.pi, 0, 0))
	spike(tipCf, thick * 0.9, thick, 0.46, tip or color, tipMat or mat)
end

local PICK_Z = -2.85
local function pickHaft(color: Color3, grip: Color3)
	rod(3.4, 0.28, at(0, 0, -1.25), color) -- haft
	rod(1.1, 0.34, at(0, 0, 0.05), grip) -- grip wrap
	box(0.38, 0.38, 0.14, at(0, 0, 0.62), INK) -- butt knob
	for i = 0, 2 do
		rod(0.05, 0.37, at(0, 0, -0.3 + i * 0.28), INK) -- wrap ridges
	end
end

DEFS.StonePick = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, -1.5, PICK_Z + 0.35), -- the striking tip
	Build = function()
		local stick = Color3.fromRGB(150, 104, 62)
		rod(3.4, 0.28, at(0, 0, -1.25), stick)
		rod(1.0, 0.34, at(0, 0, 0.05), Color3.fromRGB(176, 140, 92))
		box(0.12, 0.25, 0.12, at(0.12, 0.1, -1.6) * rz(-28), stick) -- twig stub
		local rock = Color3.fromRGB(140, 134, 128)
		box(0.5, 0.9, 0.62, at(0, 0, PICK_Z), rock) -- chipped flint head
		spike(at(0, 0.45, PICK_Z + 0.06), 0.44, 0.5, 0.8, rock)
		spike(at(0, -0.45, PICK_Z + 0.06) * rz(180), 0.44, 0.5, 0.7, BlockKit.Shade(rock, 0.85))
		for i = -1, 1 do
			box(0.56, 0.09, 0.68, at(0, i * 0.22, PICK_Z) * rz(i * 17), Color3.fromRGB(214, 186, 128)) -- lashing
		end
	end,
}

DEFS.IronPick = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, -1.5, PICK_Z + 0.35), -- the striking tip
	Build = function()
		pickHaft(Color3.fromRGB(176, 120, 70), LEATHER)
		box(0.46, 0.7, 0.62, at(0, 0, PICK_Z), MIDG) -- eye collar
		box(0.38, 0.38, 0.16, at(0, 0, PICK_Z + 0.42), MIDG) -- wedge ring
		pickPoint(PICK_Z, 1, 1.2, LIGHTG)
		pickPoint(PICK_Z, -1, 1.5, LIGHTG)
		box(0.48, 0.12, 0.64, at(0, 0.3, PICK_Z), DARKG) -- rivet band
	end,
}

local function crystalPick(haft: Color3, grip: Color3, collar: Color3, metal: Color3, gem: Color3, glowC: Color3, sparkle: number?)
	return {
		Hold = "Gadget",
		Muzzle = Vector3.new(0, -1.5, PICK_Z + 0.35), -- the striking tip
		Build = function()
			pickHaft(haft, grip)
			for i = 0, 2 do
				rod(0.06, 0.32, at(0, 0, -1.0 - i * 0.55), collar) -- bands up the haft
			end
			box(0.5, 0.78, 0.66, at(0, 0, PICK_Z), collar)
			pickPoint(PICK_Z, 1, 1.25, metal, SMOOTH, gem, GLASS)
			pickPoint(PICK_Z, -1, 1.55, metal, SMOOTH, gem, GLASS)
			glow(0.14, 2.0, 0.14, at(0, 0.1, PICK_Z - 0.36), glowC) -- crystal edge along the front of the head
			local core = knob(0.42, at(0.26, 0, PICK_Z), gem, GLASS)
			knob(0.24, at(0.3, 0, PICK_Z), glowC, NEON)
			knob(0.42, at(-0.26, 0, PICK_Z), gem, GLASS)
			if sparkle then
				sparkleOn(core, glowC, sparkle)
			end
		end,
	}
end

DEFS.SapphirePick = crystalPick(Color3.fromRGB(104, 82, 64), Color3.fromRGB(58, 78, 136), Color3.fromRGB(98, 112, 154), Color3.fromRGB(162, 176, 202), Color3.fromRGB(64, 126, 255), Color3.fromRGB(124, 184, 255))
DEFS.AmethystPick = crystalPick(Color3.fromRGB(92, 66, 110), Color3.fromRGB(104, 58, 138), Color3.fromRGB(126, 100, 156), Color3.fromRGB(162, 132, 188), Color3.fromRGB(174, 84, 248), Color3.fromRGB(216, 148, 255), 3)
DEFS.SunstonePick = crystalPick(Color3.fromRGB(206, 154, 66), Color3.fromRGB(120, 66, 34), Color3.fromRGB(216, 166, 66), Color3.fromRGB(244, 206, 110), Color3.fromRGB(255, 192, 44), Color3.fromRGB(255, 236, 142), 6)

-- v174 survival: the axes. The head sits at the far end of the haft, its edge pointing down (-Y) like the pick's
-- striking tip, so the same swing works for both.
local function axeOf(haft: Color3, grip: Color3, head: Color3, edge: Color3, size: number, extra: ((Color3) -> ())?)
	return {
		Hold = "Melee",
		Muzzle = Vector3.new(0, -1.1, PICK_Z),
		Build = function()
			pickHaft(haft, grip)
			box(0.44, 0.56, 0.66 * size, at(0, 0.05, PICK_Z), head) -- the eye on the haft
			box(0.4, 0.42, 0.4, at(0, 0.5, PICK_Z), BlockKit.Shade(head, 0.82)) -- the back of the head
			for k = 0, 2 do -- the blade: wider with every step
				box(0.34 - k * 0.07, 0.3 * size, (0.72 + k * 0.34) * size, at(0, -0.34 - k * 0.27 * size, PICK_Z), head)
			end
			box(0.09, 0.2 * size, 1.62 * size, at(0, -0.52 - 0.72 * size, PICK_Z), edge) -- bright edge
			if extra then
				extra(edge)
			end
		end,
	}
end
DEFS.RunAxe1 = axeOf(Color3.fromRGB(150, 104, 62), Color3.fromRGB(176, 140, 92), Color3.fromRGB(134, 128, 124), Color3.fromRGB(196, 192, 186), 0.92, function()
	for i = -1, 1 do
		box(0.5, 0.12, 0.74, at(0, 0.06 + i * 0.2, PICK_Z) * rz(i * 14), Color3.fromRGB(214, 186, 128)) -- rope round the stone
	end
end)
DEFS.RunAxe2 = axeOf(RED, INK, Color3.fromRGB(96, 116, 146), WHITE, 1.1, function()
	box(0.3, 0.3, 0.14, at(0, 0.5, PICK_Z - 0.24), YELLOW)
	rod(0.24, 0.36, at(0, 0, -2.0), YELLOW)
end)
DEFS.RunAxe3 = axeOf(Color3.fromRGB(92, 60, 44), Color3.fromRGB(120, 40, 40), BONE, Color3.fromRGB(255, 150, 40), 1.3, function(edge)
	-- a dino jaw: teeth along the back and a glowing amber edge
	for i = -1, 1 do
		spike(at(0, 0.68, PICK_Z + i * 0.3), 0.24, 0.26, 0.42, WHITE)
	end
	glow(0.36, 0.26, 0.26, at(0, -0.2, PICK_Z), edge)
	glow(0.11, 0.14, 1.9, at(0, -0.52 - 0.86 * 1.3, PICK_Z), edge)
	rod(0.24, 0.38, at(0, 0, -2.0), GOLD)
end)

DEFS.VoidPick = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, -1.5, PICK_Z + 0.35), -- the striking tip
	Build = function()
		local obsidian = Color3.fromRGB(76, 52, 104)
		local void = Color3.fromRGB(255, 72, 184)
		pickHaft(obsidian, Color3.fromRGB(56, 22, 56))
		glow(0.06, 0.06, 2.4, at(0.14, 0, -1.6), void) -- glowing veins
		glow(0.06, 0.06, 2.4, at(-0.14, 0, -1.6), void)
		box(0.55, 0.85, 0.7, at(0, 0, PICK_Z), obsidian)
		pickPoint(PICK_Z, 1, 1.4, obsidian, SMOOTH, void, NEON)
		pickPoint(PICK_Z, -1, 1.75, obsidian, SMOOTH, void, NEON)
		for i, a in { -35, 30, 150 } do
			spike(at(0, math.sin(math.rad(a)) * 0.3, PICK_Z + math.cos(math.rad(a)) * 0.45) * rx(a), 0.12, 0.3, 0.5, if i == 2 then void else obsidian, if i == 2 then NEON else SMOOTH) -- jagged shards
		end
		local core = knob(0.5, at(0, 0, PICK_Z - 0.38), void, NEON)
		sparkleOn(core, void, 8)
		require(script.Parent.ItemGlow).Light(core, void, "Gear") -- (v145 shared item glow)
	end,
}

-- Fishing rods (v107): held in the right fist, pole runs out along -Z. Muzzle = the rod tip (the line
-- starts there).
local function fishingRod(pole: Color3, grip: Color3, reel: Color3, accent: Color3?, accentMat: Enum.Material?)
	return {
		Hold = "Gadget",
		Muzzle = Vector3.new(0, 0, -6.9),
		Build = function()
			rod(1.3, 0.26, at(0, 0, 0.15), grip) -- cork grip
			box(0.3, 0.3, 0.12, at(0, 0, -0.55), LIGHTG) -- ferrule
			box(0.16, 0.16, 3.2, at(0, 0, -2.2), pole) -- butt section
			box(0.1, 0.1, 3.0, at(0, 0, -5.3), BlockKit.Shade(pole, 1.15)) -- tip section
			drum(0.2, 0.56, at(0, -0.38, 0.05) * ry(90), reel) -- reel under the grip
			box(0.08, 0.3, 0.12, at(0, -0.18, 0.05), INK)
			box(0.3, 0.06, 0.06, at(0.22, -0.38, 0.05), INK) -- crank
			box(0.12, 0.12, 0.12, at(0.36, -0.46, 0.05), accent or ORANGE, accentMat)
			for i, z in { -1.6, -3.2, -4.6, -5.9 } do
				box(0.05, 0.16 - i * 0.02, 0.05, at(0, 0.12 - i * 0.01, z), LIGHTG) -- line guides
			end
			if accent then
				knob(0.22, at(0, 0, -6.85), accent, accentMat or NEON) -- glowing tip
				box(0.22, 0.22, 0.15, at(0, 0, -1.0), accent, accentMat or NEON)
			end
		end,
	}
end
DEFS.ReedRod = fishingRod(Color3.fromRGB(176, 196, 96), Color3.fromRGB(170, 124, 78), Color3.fromRGB(160, 160, 150))
DEFS.BoneRod = fishingRod(Color3.fromRGB(240, 232, 210), Color3.fromRGB(132, 92, 58), Color3.fromRGB(206, 196, 176), BONE, SMOOTH)
DEFS.ObsidianRod = fishingRod(Color3.fromRGB(86, 72, 108), Color3.fromRGB(100, 66, 48), Color3.fromRGB(118, 108, 138), EMBER)
DEFS.AmberRod = fishingRod(Color3.fromRGB(244, 156, 36), Color3.fromRGB(122, 82, 48), Color3.fromRGB(255, 206, 76), Color3.fromRGB(255, 192, 64))
DEFS.LeviathanRod = fishingRod(Color3.fromRGB(44, 146, 176), Color3.fromRGB(52, 84, 118), Color3.fromRGB(255, 212, 86), TIDE)

-- Rebirth gear (v139) ----------------------------------------------------------------------------------------
-- The rebirth weapons take a base weapon's shape and repaint it in the time palette (navy, chrono blue,
-- silver, gold, cyan glow); their rarity gem is a gold gear (addGem). The picks and rods are built new.
local TIME = {
	Dark = Color3.fromRGB(34, 38, 78),
	Mid = Color3.fromRGB(66, 88, 170),
	Light = Color3.fromRGB(196, 210, 238),
	Warm = Color3.fromRGB(255, 205, 80),
	Glass = Color3.fromRGB(120, 225, 255),
	Glow = Color3.fromRGB(70, 235, 255),
}
local function timeColor(c: Color3, mat: Enum.Material, pal: any): Color3
	if mat == NEON then
		return pal.Glow or TIME.Glow
	elseif mat == GLASS then
		return pal.Glass or TIME.Glass
	end
	local h, s, v = c:ToHSV()
	if s > 0.45 and v > 0.6 and (h < 0.18 or h > 0.93) then
		return pal.Warm or TIME.Warm -- wood, brass, orange, red and gold accents
	end
	local lum = 0.299 * c.R + 0.587 * c.G + 0.114 * c.B
	if lum < 0.3 then
		return pal.Dark or TIME.Dark
	elseif lum < 0.58 then
		return pal.Mid or TIME.Mid
	end
	return pal.Light or TIME.Light
end
local function rebirthOf(baseId: string, pal: any?)
	local base = DEFS[baseId]
	return {
		Hold = base.Hold,
		Muzzle = base.Muzzle,
		Foregrip = base.Foregrip,
		Gem = base.Gem,
		Build = base.Build,
		Recolor = function(model: Model)
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") and d.Name ~= "Handle" then
					d.Color = timeColor(d.Color, d.Material, pal or {})
				elseif d:IsA("ParticleEmitter") then
					d.Color = ColorSequence.new(TIME.Glow:Lerp(Color3.new(1, 1, 1), 0.35), TIME.Glow)
				end
			end
		end,
	}
end
DEFS.ParadoxPistol = rebirthOf("FlareRevolver", { Warm = Color3.fromRGB(90, 215, 250) }) -- a time-cyan revolver (gold only on the gem)
DEFS.EchoBlade = rebirthOf("SunstoneSaber", { Warm = Color3.fromRGB(150, 230, 255) }) -- an icy cyan blade
DEFS.TimewarpScatter = rebirthOf("PrismScatter")
DEFS.EpochRifle = rebirthOf("RiptideRifle")
DEFS.DawnbreakerHammer = rebirthOf("QuakeMaul", { Mid = Color3.fromRGB(255, 196, 70), Light = Color3.fromRGB(255, 236, 170) }) -- a golden hammer
DEFS.FractureCannon = rebirthOf("AmberCannon")

DEFS.RiftPick = crystalPick(Color3.fromRGB(40, 48, 100), Color3.fromRGB(66, 88, 170), Color3.fromRGB(190, 205, 235), Color3.fromRGB(150, 172, 214), TIME.Glow, Color3.fromRGB(170, 245, 255), 3)
DEFS.EternityPick = crystalPick(Color3.fromRGB(230, 180, 70), Color3.fromRGB(34, 38, 78), Color3.fromRGB(255, 205, 80), Color3.fromRGB(255, 240, 190), TIME.Glow, Color3.fromRGB(170, 245, 255), 5)
-- v174 survival pickaxes: the mine's picks, swung like a weapon; and the flashlights
for id, from in { RunPick1 = "StonePick", RunPick2 = "IronPick", RunPick3 = "SunstonePick" } do
	local def = table.clone(DEFS[from])
	def.Hold = "Melee"
	DEFS[id] = def
end
for i, look in { { Color3.fromRGB(250, 178, 40), 0.9 }, { Color3.fromRGB(60, 150, 240), 1.1 }, { Color3.fromRGB(240, 80, 200), 1.3 } } do
	DEFS["RunLight" .. i] = {
		Hold = "Gadget",
		Muzzle = Vector3.new(0, 0, -1),
		Build = function()
			local s = look[2]
			drum(1.2 * s, 0.4 * s, at(0, 0, 0.1), INK)
			box(0.46 * s, 0.12 * s, 0.5 * s, at(0, 0.16 * s, 0.1), look[1])
			drum(0.5 * s, 0.66 * s, at(0, 0, -0.7 * s), look[1])
			drum(0.16 * s, 0.76 * s, at(0, 0, -0.96 * s), DARKG)
			glow(0.44 * s, 0.44 * s, 0.08, at(0, 0, -1.06 * s), Color3.fromRGB(255, 246, 200))
			for k = 2, i do
				box(0.5 * s, 0.5 * s, 0.1, at(0, 0, 0.1 + k * 0.22), look[1])
			end
		end,
	}
end
DEFS.RiftRod = fishingRod(Color3.fromRGB(66, 88, 170), Color3.fromRGB(34, 38, 78), Color3.fromRGB(196, 210, 238), TIME.Glow, NEON)
DEFS.EternityRod = fishingRod(Color3.fromRGB(240, 190, 70), Color3.fromRGB(34, 38, 78), Color3.fromRGB(255, 236, 170), TIME.Glow, NEON)

-- Throwables / heals / placeables (v92): each has its own look ---------------------------------------
local UP = rx(90) -- turns a Z-axis rod/drum upright
DEFS.Flashbang = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0, -0.6),
	Build = function()
		drum(0.85, 0.44, at(0, 0, -0.3) * UP, WHITE) -- canister
		for _, y in { -0.18, 0.12 } do
			box(0.48, 0.06, 0.48, at(0, y, -0.3), INK) -- vent slots
		end
		box(0.48, 0.1, 0.48, at(0, 0.33, -0.3), YELLOW) -- yellow band
		box(0.26, 0.2, 0.26, at(0, 0.52, -0.3), LIGHTG) -- fuse
		box(0.08, 0.55, 0.12, at(0.24, 0.3, -0.3) * rz(-8), LIGHTG) -- spoon
		box(0.16, 0.16, 0.04, at(-0.2, 0.58, -0.3), LIGHTG) -- pin ring
		box(0.08, 0.08, 0.05, at(-0.2, 0.58, -0.3), INK)
	end,
}
DEFS.SmokeBomb = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0, -0.6),
	Build = function()
		drum(0.95, 0.48, at(0, 0, -0.3) * UP, Color3.fromRGB(104, 118, 94)) -- canister
		for _, y in { -0.28, 0.28 } do
			box(0.52, 0.12, 0.52, at(0, y, -0.3), WHITE) -- bands
		end
		for i = 0, 3 do
			box(0.08, 0.06, 0.08, at(0, -0.5, -0.3) * ry(i * 90) * CFrame.new(0.14, 0, 0), INK) -- vent holes
		end
		box(0.26, 0.2, 0.26, at(0, 0.56, -0.3), LIGHTG)
		box(0.08, 0.6, 0.12, at(0.26, 0.3, -0.3), LIGHTG)
		box(0.16, 0.16, 0.04, at(-0.2, 0.62, -0.3), LIGHTG)
	end,
}
DEFS.TarGrenade = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0, -0.6),
	Build = function()
		local bulb = knob(0.62, at(0, 0, -0.3), Color3.fromRGB(26, 20, 20), GLASS) -- glass bulb of tar
		bulb.Transparency = 0.1
		box(0.34, 0.2, 0.34, at(0, 0.36, -0.3), Color3.fromRGB(150, 108, 66)) -- cork neck
		box(0.66, 0.12, 0.66, at(0, 0, -0.3), Color3.fromRGB(178, 150, 104)) -- twine band
		box(0.05, 0.3, 0.05, at(0, 0.58, -0.3), Color3.fromRGB(214, 194, 150)) -- wick
		glow(0.12, 0.12, 0.12, at(0, 0.76, -0.3), ORANGE)
	end,
}
DEFS.Bandage = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0, -0.6),
	Build = function()
		drum(0.42, 0.58, at(0, 0, -0.3) * ry(90), WHITE) -- roll
		drum(0.44, 0.22, at(0, 0, -0.3) * ry(90), Color3.fromRGB(206, 202, 192)) -- core
		box(0.4, 0.04, 0.6, at(0, -0.27, -0.65), WHITE) -- loose tail
		box(0.45, 0.34, 0.1, at(0, 0, -0.3), RED) -- red cross on both round faces of the roll
		box(0.45, 0.1, 0.34, at(0, 0, -0.3), RED)
	end,
}
DEFS.MedSyringe = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0, -1.2),
	Build = function()
		local barrel = box(0.22, 0.22, 0.7, at(0, 0, -0.45), Color3.fromRGB(230, 240, 248), GLASS) -- barrel
		barrel.Transparency = 0.3
		glow(0.15, 0.15, 0.55, at(0, 0, -0.45), Color3.fromRGB(240, 56, 66)) -- red serum
		box(0.42, 0.42, 0.06, at(0, 0, -0.06), DARKG) -- finger flange
		box(0.07, 0.07, 0.35, at(0, 0, 0.15), LIGHTG) -- plunger rod
		box(0.24, 0.24, 0.06, at(0, 0, 0.34), DARKG) -- thumb pad
		box(0.03, 0.03, 0.35, at(0, 0, -0.98), WHITE) -- needle
		box(0.1, 0.1, 0.08, at(0, 0, -0.82), ORANGE) -- hub
	end,
}
DEFS.Adrenaline = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0, -0.9),
	Build = function()
		box(0.3, 0.3, 0.9, at(0, 0, -0.35), YELLOW) -- auto-injector pen
		box(0.32, 0.06, 0.32, at(0, 0, -0.35) * rx(90), INK) -- label band
		box(0.26, 0.26, 0.12, at(0, 0, -0.86), ORANGE) -- tip cap
		box(0.3, 0.3, 0.2, at(0, 0, 0.18), Color3.fromRGB(44, 144, 255)) -- safety cap
		glow(0.08, 0.2, 0.06, at(0.16, 0.0, -0.4) * rz(20), Color3.fromRGB(255, 255, 255)) -- lightning mark
	end,
}
DEFS.MeatBait = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0, -0.7),
	Build = function()
		knob(0.78, at(0, 0, -0.45), Color3.fromRGB(184, 64, 54)) -- cartoon drumstick
		knob(0.5, at(0.12, 0.18, -0.4), Color3.fromRGB(236, 196, 186)) -- fat
		box(0.14, 0.14, 0.8, at(0, 0.0, -0.0), BONE) -- bone
		box(0.24, 0.12, 0.12, at(0, 0.07, 0.42), BONE) -- bone knobs
		box(0.24, 0.12, 0.12, at(0, -0.07, 0.42), BONE)
	end,
}
DEFS.FernBundle = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0, -0.9),
	Build = function()
		-- five big fern fronds fanning out from the tied stems
		for i = 0, 4 do
			local fan = at(0, 0, -0.1) * rx((i - 2) * 18) * ry((i % 2 - 0.5) * 16)
			box(0.08, 0.34, 1.2, fan * CFrame.new(0, 0, -0.65), Color3.fromRGB(80, 168, 64))
			box(0.09, 0.08, 1.2, fan * CFrame.new(0, 0, -0.65), Color3.fromRGB(132, 214, 96)) -- leaf vein
			point(fan * CFrame.new(0, 0, -1.25), 0.08, 0.17, 0.3, Color3.fromRGB(80, 168, 64))
		end
		box(0.3, 0.3, 0.5, at(0, 0, 0.2), Color3.fromRGB(120, 92, 56)) -- stems
		box(0.34, 0.34, 0.14, at(0, 0, 0.1), Color3.fromRGB(214, 176, 112)) -- twine
	end,
}
DEFS.TripwireSnare = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0, -0.7),
	Build = function()
		drum(0.18, 0.62, at(0, 0, -0.3) * UP, Color3.fromRGB(168, 142, 104)) -- coiled rope
		drum(0.18, 0.44, at(0, 0.12, -0.3) * UP, Color3.fromRGB(140, 116, 84))
		box(0.08, 0.5, 0.08, at(0.34, 0.1, -0.3), WOOD) -- stake
		spike(at(0.34, -0.15, -0.3) * rz(180), 0.08, 0.08, 0.16, LIGHTG)
	end,
}
DEFS.FencePost = {
	-- folded shock rod: pole, coil and the orb, carried like a baton
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0, -1.9),
	Build = function()
		box(0.2, 0.2, 1.8, at(0, 0, -0.7), MIDG)
		for i = 0, 2 do
			box(0.36, 0.36, 0.08, at(0, 0, -0.55 - i * 0.12), WHITE) -- insulators
		end
		for i = 0, 4 do
			box(0.3, 0.3, 0.05, at(0, 0, -1.25 - i * 0.07), Color3.fromRGB(208, 120, 64)) -- copper coil
		end
		knob(0.36, at(0, 0, -1.7), Color3.fromRGB(110, 224, 255), NEON)
		box(0.4, 0.35, 0.4, at(0, 0, 0.25), OLIVE) -- capacitor
		box(0.42, 0.08, 0.42, at(0, 0.1, 0.25), YELLOW)
	end,
}
DEFS.AutoTurret = {
	-- folded turret in its carry case
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0.2, -1.0),
	Build = function()
		box(0.7, 0.55, 1.1, at(0, 0, -0.45), OLIVE) -- case
		box(0.72, 0.08, 1.12, at(0, 0.1, -0.45), YELLOW) -- hazard band
		box(0.3, 0.1, 0.12, at(0, 0.34, -0.45), INK) -- handle
		for _, x in { -0.1, 0.1 } do
			box(0.1, 0.1, 0.6, at(x, 0.12, -1.15), INK) -- barrel stubs poking out
		end
		glow(0.14, 0.14, 0.14, at(0.25, 0.2, -1.0), Color3.fromRGB(255, 50, 40)) -- sensor
		for _, x in { -0.28, 0.28 } do
			box(0.08, 0.5, 0.08, at(x, -0.15, 0.05) * rx(25), DARKG) -- folded legs
		end
	end,
}
DEFS.NightVision = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0, -0.7),
	Build = function()
		box(0.9, 0.45, 0.45, at(0, 0, -0.3), DARKG)
		box(0.94, 0.12, 0.3, at(0, 0.22, -0.2), OLIVE) -- strap mount
		for _, x in { -0.22, 0.22 } do
			drum(0.3, 0.32, at(x, 0, -0.62), INK) -- lens tubes
			glow(0.22, 0.22, 0.04, at(x, 0, -0.78), Color3.fromRGB(80, 255, 80))
		end
	end,
}
DEFS.ScentMask = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0, -0.7),
	Build = function()
		box(0.8, 0.8, 0.4, at(0, 0, -0.3), OLIVE) -- gas mask
		box(0.82, 0.12, 0.42, at(0, 0.36, -0.3), DARKG) -- strap band
		for _, x in { -0.2, 0.2 } do
			box(0.28, 0.24, 0.08, at(x, 0.16, -0.53), INK) -- goggles
			glow(0.2, 0.16, 0.04, at(x, 0.16, -0.58), Color3.fromRGB(150, 230, 255))
		end
		drum(0.3, 0.38, at(0, -0.2, -0.62), LIGHTG) -- filter snout
		box(0.3, 0.3, 0.04, at(0, -0.2, -0.79), INK)
		for _, x in { -0.42, 0.42 } do
			drum(0.24, 0.3, at(x, -0.2, -0.3) * ry(90), YELLOW) -- side filters
		end
	end,
}

-- Glider Wingsuit (garage preview, v128): the suit spread out flat like a delta wing, seen from above.
-- tri: right-angle triangle with the right angle at `corner`, legs a along dirA and b along dirB.
local function tri(corner: Vector3, dirA: Vector3, a: number, dirB: Vector3, b: number, t: number, c: Color3, mat: Enum.Material?)
	local yAxis, zAxis = dirA, -dirB
	local xAxis = yAxis:Cross(zAxis)
	local center = corner + dirA * (a / 2) + dirB * (b / 2)
	return wdg(t, a, b, CFrame.fromMatrix(center, xAxis, yAxis, zAxis), c, mat)
end
DEFS.Wingsuit = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0, -1),
	Build = function()
		local wing = Color3.fromRGB(255, 140, 40)
		local Z = Vector3.new(0, 0, 1)
		for _, side in { -1, 1 } do
			local X = Vector3.new(side, 0, 0)
			tri(Vector3.new(0.5 * side, 0, -0.4), X, 3.3, Z, 2.5, 0.1, wing) -- arm wing
			box(3.3, 0.16, 0.16, at(side * 2.15, 0.02, -0.4), INK) -- leading edge
			box(2.2, 0.12, 0.24, at(side * 1.75, 0.02, 0.25), YELLOW) -- stripe
			tri(Vector3.new(0, 0, 2.1), X, 0.9, Z, 1.5, 0.1, BlockKit.Shade(wing, 0.82)) -- leg wing
			glow(0.22, 0.2, 0.22, at(side * 3.75, 0.04, -0.4), if side < 0 then RED else Color3.fromRGB(80, 255, 120)) -- tip lights
		end
		box(1.0, 0.36, 2.6, at(0, 0.12, 0.8), DARKG) -- harness
		box(0.9, 0.5, 1.2, at(0, 0.4, 0.5), OLIVE) -- glider pack
		box(0.92, 0.1, 1.22, at(0, 0.66, 0.5), ORANGE)
		for _, x in { -0.3, 0.3 } do
			box(0.12, 0.38, 2.62, at(x, 0.12, 0.8), INK) -- straps
		end
	end,
}

local CONSUMABLE_COLORS = {
	Bandage = Color3.fromRGB(240, 240, 230), MedSyringe = Color3.fromRGB(220, 60, 60), Adrenaline = Color3.fromRGB(255, 200, 40),
	MeatBait = Color3.fromRGB(170, 50, 50), FernBundle = Color3.fromRGB(70, 140, 60), SmokeBomb = Color3.fromRGB(150, 150, 150),
	Flashbang = Color3.fromRGB(230, 230, 230), TarGrenade = Color3.fromRGB(20, 18, 18), TripwireSnare = Color3.fromRGB(140, 120, 90),
	FencePost = Color3.fromRGB(110, 220, 255), AutoTurret = OLIVE, Pickaxe = LIGHTG, FossilBrush = WOOD,
}

-- Grenade-style throwables get a proper canister look
local GRENADES = { SmokeBomb = true, Flashbang = true, TarGrenade = true }

local function finishPart(p: BasePart, handle: BasePart, model: Model)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Anchored = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = p
	weld.Parent = p
	return p
end

-- v128: every part is flat cartoon colour (SmoothPlastic), glowing parts are Neon, crystals Glass. Later
-- parts grow a hair so details laid on a face win it instead of flickering.
local function builderFor(handle: BasePart, model: Model): Builder
	local n = 0
	local function base(class: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, refl: number?)
		local p = Instance.new(class) :: BasePart
		n += 1
		p.Size = size + Vector3.one * (0.001 + n * 0.00015)
		p.CFrame = handle.CFrame * cf
		p.Color = color
		p.Material = if mat == NEON or mat == GLASS then mat else SMOOTH
		p.Reflectance = if mat == GLASS then 0.15 else 0
		return finishPart(p, handle, model)
	end
	return {
		Box = function(size, cf, color, mat, refl)
			return base("Part", size, cf, color, mat, refl)
		end,
		Cyl = function(length, diameter, cf, color, mat, refl)
			return BlockKit.Round(function(s, c2, col, m)
				return base("Part", s, c2, col, m)
			end, length, diameter, cf, color, mat)
		end,
		Ball = function(size, cf, color, mat, refl)
			return BlockKit.Knob(function(s, c2, col, m)
				return base("Part", s, c2, col, m)
			end, size.X, cf, color, mat)
		end,
		Wedge = function(size, cf, color, mat)
			return base("WedgePart", size, cf, color, mat)
		end,
	}
end

-- v143 Biome Arsenal: the 25 biome weapons live in their own file (the old DEFS above stay for props,
-- rebirth looks and the world)
require(script.Parent.WeaponModels)({
	DEFS = DEFS,
	box = box, wdg = wdg, glow = glow, rod = rod, drum = drum, knob = knob,
	spike = spike, point = point, shard = shard, bore = bore,
	stock = stock, grip = grip, pgrip = pgrip, mag = mag, scope = scope, rail = rail, muzzle = muzzle,
	at = at, rx = rx, ry = ry, rz = rz,
	GLASS = GLASS, NEON = NEON, SMOOTH = SMOOTH,
	INK = INK, DARKG = DARKG, MIDG = MIDG, LIGHTG = LIGHTG, WHITE = WHITE,
	WOOD = WOOD, WOODD = WOODD, WOODL = WOODL, GOLD = GOLD, BONE = BONE, LEATHER = LEATHER,
	ORANGE = ORANGE, YELLOW = YELLOW, RED = RED, BRASS = BRASS,
})

-- the glowing rarity gem: a little diamond on both sides of a weapon
local function addGem(id: string, pos: Vector3)
	local w = (Weapons :: any).List[id]
	local color = w and BlockKit.Rarity[w.Rarity]
	if not color then
		return
	end
	if w.Rarity == "Rebirth" then
		-- v139: rebirth weapons wear a gold gear with a cyan heart
		for _, s in { -1, 1 } do
			local cf = at(pos.X * s, pos.Y, pos.Z)
			box(0.04, 0.28, 0.28, cf, Color3.fromRGB(255, 205, 80))
			box(0.04, 0.28, 0.28, cf * rx(45), Color3.fromRGB(255, 205, 80))
			glow(0.06, 0.13, 0.13, cf * CFrame.new(0.01 * s, 0, 0) * rx(45), color)
		end
		return
	end
	for _, s in { -1, 1 } do
		local cf = at(pos.X * s, pos.Y, pos.Z) * rx(45)
		box(0.04, 0.2, 0.2, cf, INK)
		glow(0.06, 0.13, 0.13, cf * CFrame.new(0.01 * s, 0, 0), color)
	end
end

-- Two-handed weapons are anchored to the UpperTorso (not the hand) and both hands reach for
-- the grips with IK. Offsets are in UpperTorso space; Ready = low ready, Aim = shouldered.
-- Pivot = the point the gun swings around for aim pitch (the right shoulder).
ItemModels.HoldOffsets = {
	Rifle = {
		Ready = CFrame.new(0.3, -0.5, -0.85) * CFrame.Angles(math.rad(-8), 0, 0),
		Aim = CFrame.new(0.3, 0.18, -1.05),
		Pivot = Vector3.new(0.5, 0.35, 0),
		Blade = -32,
	},
	Pistol = {
		Ready = CFrame.new(0.15, -0.25, -1.3) * CFrame.Angles(math.rad(-18), 0, 0),
		Aim = CFrame.new(0.08, 0.3, -1.8),
		Pivot = Vector3.new(0.2, 0.35, 0),
		Blade = -12,
	},
	Spear = {
		Ready = CFrame.new(0.45, -0.45, -0.55) * CFrame.Angles(math.rad(12), 0, 0),
		Aim = CFrame.new(0.4, -0.15, -0.9) * CFrame.Angles(math.rad(4), 0, 0),
		Pivot = Vector3.new(0.5, 0.35, 0),
		Blade = -25,
	},
}

-- Builds the model for an item id. Returns Model with PrimaryPart "Handle" (unanchored).
function ItemModels.Build(id: string): Model
	-- v108: fish (Config.Fishing) are held up to show them off
	local FishModels = require(script.Parent.FishModels)
	if FishModels.Has(id) then
		local fish = FishModels.Build(id)
		BlockKit.Ink(fish)
		return fish
	end
	local model = Instance.new("Model")
	model.Name = id
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.2, 0.2, 0.2)
	handle.Transparency = 1
	handle.CanCollide = false
	handle.CanQuery = false
	handle.CanTouch = false
	handle.Massless = true
	handle.CFrame = CFrame.new()
	handle.Parent = model
	model.PrimaryPart = handle

	cur = builderFor(handle, model)
	-- v114: the Pickaxe / Fishing Rod tools look like the iron pick / reed rod in menus (in your
	-- hands they show the one you picked: WeaponService.ToolModelId)
	local def = DEFS[id] or (if id == "Pickaxe" then DEFS.IronPick elseif id == "FishingRod" then DEFS.ReedRod else nil)
	if def then
		def.Build(cur)
		if def.Recolor then
			def.Recolor(model) -- v139 rebirth weapons: repaint before the gem goes on
		end
		if def.Gem then
			addGem(id, def.Gem)
		end
		model:SetAttribute("Hold", def.Hold)
	elseif GRENADES[id] then
		local color = CONSUMABLE_COLORS[id]
		drum(0.8, 0.5, at(0, 0, -0.3) * UP, color)
		box(0.28, 0.16, 0.28, at(0, 0.46, -0.3), LIGHTG) -- fuse
		box(0.1, 0.5, 0.12, at(0.2, 0.2, -0.3), LIGHTG) -- spoon
		box(0.54, 0.1, 0.54, at(0, 0.05, -0.3), ORANGE)
		model:SetAttribute("Hold", "Gadget")
	else
		-- generic consumable / pouch
		local color = CONSUMABLE_COLORS[id] or ORANGE
		knob(0.7, at(0, 0, -0.3), color)
		box(0.75, 0.15, 0.75, at(0, 0.2, -0.3), ORANGE)
		model:SetAttribute("Hold", "Gadget")
	end
	cur = nil :: any
	local muzzleAtt = Instance.new("Attachment")
	muzzleAtt.Name = "Muzzle"
	muzzleAtt.Position = if def then def.Muzzle else Vector3.new(0, 0, -0.8)
	muzzleAtt.Parent = handle
	if def and def.Foregrip then
		local fg = Instance.new("Attachment")
		fg.Name = "Foregrip"
		fg.Position = def.Foregrip
		fg.Parent = handle
	end
	BlockKit.Ink(model)
	return model
end

return ItemModels
