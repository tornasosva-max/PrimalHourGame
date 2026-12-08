-- ItemModels: part-built models for every weapon / gadget / consumable.
-- Convention: model forward is -Z, the "Handle" part sits at the pistol grip (origin),
-- a "Muzzle" attachment marks where shots/effects come from, and two-handed items have a
-- "Foregrip" attachment where the left hand goes (IK, see WeaponService).
-- Model attribute Hold = "Rifle" | "Pistol" | "Melee" | "Spear" | "Gadget" picks the arm pose.
-- Used for held items (server welds them to the hand) and tablet previews.

local ItemModels = {}

local OLIVE = Color3.fromRGB(70, 78, 56)
local DARK = Color3.fromRGB(34, 35, 34)
local GUNMETAL = Color3.fromRGB(58, 60, 64)
local STEEL = Color3.fromRGB(140, 144, 150)
local ORANGE = Color3.fromRGB(255, 122, 26)
local WOOD = Color3.fromRGB(110, 70, 40)
local WOOD_DARK = Color3.fromRGB(78, 50, 30)
local BONE = Color3.fromRGB(226, 216, 190)
local POLY = Color3.fromRGB(46, 48, 44) -- polymer furniture

-- Gun steel uses SmoothPlastic + a little reflectance so it doesn't pick up the painted
-- corrugated "Metal" wall texture.
local STEELMAT = Enum.Material.SmoothPlastic

type Builder = {
	Box: (Vector3, CFrame, Color3, Enum.Material?, number?) -> BasePart,
	Cyl: (number, number, CFrame, Color3, Enum.Material?, number?) -> BasePart, -- along Z
	Ball: (Vector3, CFrame, Color3, Enum.Material?, number?) -> BasePart,
	Wedge: (Vector3, CFrame, Color3, Enum.Material?) -> BasePart,
}

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

-- each entry: function(b) ... end, muzzle, foregrip (or nil), hold style
local DEFS: { [string]: { Build: (Builder) -> (), Muzzle: Vector3, Foregrip: Vector3?, Hold: string } } = {}

-- Rifle parts shared by several guns
local function stock(b: Builder, color: Color3, mat: Enum.Material?)
	b.Box(Vector3.new(0.32, 0.55, 1.0), at(0, 0.12, 0.75) * CFrame.Angles(math.rad(-6), 0, 0), color, mat)
	b.Box(Vector3.new(0.34, 0.72, 0.18), at(0, 0.06, 1.3), DARK) -- butt pad
end
local function pistolGrip(b: Builder, color: Color3?)
	b.Box(Vector3.new(0.28, 0.75, 0.38), at(0, -0.28, 0.08) * CFrame.Angles(math.rad(18), 0, 0), color or POLY)
	b.Box(Vector3.new(0.08, 0.3, 0.45), at(0, -0.02, -0.3), DARK) -- trigger guard
end

DEFS.SurveyPistol = {
	Hold = "Pistol",
	Muzzle = Vector3.new(0, 0.32, -1.15),
	Foregrip = Vector3.new(-0.18, -0.15, 0.05),
	Build = function(b)
		b.Box(Vector3.new(0.3, 0.7, 0.4), at(0, -0.2, 0.08) * CFrame.Angles(math.rad(14), 0, 0), POLY)
		b.Box(Vector3.new(0.3, 0.3, 1.25), at(0, 0.32, -0.45), OLIVE, STEELMAT, 0.05) -- slide
		b.Box(Vector3.new(0.31, 0.06, 0.6), at(0, 0.48, -0.15), ORANGE) -- slide stripe
		b.Box(Vector3.new(0.26, 0.18, 0.95), at(0, 0.1, -0.45), POLY) -- frame
		b.Box(Vector3.new(0.07, 0.22, 0.32), at(0, -0.05, -0.2), DARK) -- trigger guard
		b.Box(Vector3.new(0.1, 0.08, 0.08), at(0, 0.5, -1.0), DARK) -- front sight
		b.Box(Vector3.new(0.22, 0.08, 0.08), at(0, 0.5, 0.12), DARK) -- rear sight
		b.Cyl(0.08, 0.14, at(0, 0.32, -1.1), DARK)
		for i = 0, 4 do
			b.Box(Vector3.new(0.32, 0.22, 0.03), at(0, 0.33, 0.0 - i * 0.06), DARK) -- slide serrations
		end
		b.Box(Vector3.new(0.12, 0.16, 0.1), at(0, 0.46, 0.2) * CFrame.Angles(math.rad(-25), 0, 0), DARK) -- hammer
		b.Box(Vector3.new(0.32, 0.08, 0.42), at(0, -0.56, 0.17), DARK) -- magazine base plate
		b.Box(Vector3.new(0.18, 0.1, 0.12), at(0, 0.1, -0.85), ORANGE) -- light mount
		b.Cyl(0.04, 0.2, at(0.16, 0.32, -0.2) * CFrame.Angles(0, math.rad(90), 0), STEEL, STEELMAT, 0.3) -- slide stop
	end,
}

DEFS.FlareRevolver = {
	Hold = "Pistol",
	Muzzle = Vector3.new(0, 0.32, -1.55),
	Foregrip = Vector3.new(-0.18, -0.15, 0.05),
	Build = function(b)
		b.Box(Vector3.new(0.3, 0.72, 0.42), at(0, -0.22, 0.12) * CFrame.Angles(math.rad(18), 0, 0), WOOD, Enum.Material.Wood)
		b.Box(Vector3.new(0.3, 0.38, 0.7), at(0, 0.25, -0.15), GUNMETAL, STEELMAT, 0.08) -- frame
		b.Cyl(0.5, 0.52, at(0, 0.25, -0.35), STEEL, STEELMAT, 0.15) -- cylinder
		b.Cyl(1.0, 0.36, at(0, 0.32, -1.05), ORANGE, STEELMAT) -- wide flare barrel
		b.Cyl(0.12, 0.42, at(0, 0.32, -1.5), DARK)
		b.Box(Vector3.new(0.07, 0.22, 0.32), at(0, -0.02, -0.2), DARK)
		b.Box(Vector3.new(0.1, 0.18, 0.12), at(0, 0.48, 0.2) * CFrame.Angles(math.rad(-30), 0, 0), DARK) -- hammer
		for k = 0, 5 do
			b.Box(Vector3.new(0.05, 0.05, 0.53), at(0, 0.25, -0.35) * CFrame.Angles(0, 0, k * math.rad(60)) * CFrame.new(0, 0.26, 0), DARK) -- cylinder flutes
		end
		b.Cyl(0.06, 0.4, at(0, 0.25, -0.62), Color3.fromRGB(255, 90, 50), Enum.Material.Neon) -- flare rims glowing in the chambers
		b.Cyl(0.45, 0.07, at(0, 0.08, -0.85), STEEL, STEELMAT, 0.2) -- ejector rod
		b.Box(Vector3.new(0.05, 0.2, 0.3), at(0.16, -0.25, 0.12) * CFrame.Angles(math.rad(18), 0, 0), Color3.fromRGB(190, 150, 70), STEELMAT, 0.3) -- brass grip plate
	end,
}

DEFS.TranqRifle = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.3, -3.05),
	Foregrip = Vector3.new(0, 0.05, -0.9),
	Build = function(b)
		stock(b, WOOD, Enum.Material.Wood)
		pistolGrip(b, WOOD_DARK)
		b.Box(Vector3.new(0.32, 0.36, 1.4), at(0, 0.22, -0.35), OLIVE, STEELMAT, 0.05) -- receiver
		b.Box(Vector3.new(0.3, 0.3, 1.5), at(0, 0.1, -1.4), WOOD, Enum.Material.Wood) -- forend
		b.Cyl(1.9, 0.16, at(0, 0.3, -2.05), GUNMETAL, STEELMAT, 0.1) -- barrel
		b.Cyl(0.35, 0.22, at(0, 0.3, -2.95), Color3.fromRGB(90, 200, 255), Enum.Material.Neon) -- dart tip glow
		b.Cyl(1.1, 0.24, at(0, 0.62, -0.4), DARK, STEELMAT, 0.15) -- scope tube
		b.Cyl(0.12, 0.34, at(0, 0.62, -0.95), DARK)
		b.Cyl(0.12, 0.3, at(0, 0.62, 0.15), DARK)
		b.Box(Vector3.new(0.08, 0.18, 0.12), at(0, 0.48, -0.2), DARK)
		b.Box(Vector3.new(0.08, 0.18, 0.12), at(0, 0.48, -0.7), DARK)
		b.Cyl(0.5, 0.2, at(0.18, 0.2, -0.5), Color3.fromRGB(200, 200, 210), STEELMAT, 0.2) -- CO2 canister
		b.Cyl(0.3, 0.08, at(0.25, 0.3, 0.05) * CFrame.Angles(0, math.rad(90), 0), STEEL, STEELMAT, 0.3) -- bolt handle
		b.Ball(Vector3.new(0.14, 0.14, 0.14), at(0.4, 0.3, 0.05), DARK)
		-- dart magazine with darts visible
		b.Box(Vector3.new(0.26, 0.4, 0.5), at(0, -0.15, -0.6), DARK)
		for i = 0, 2 do
			b.Box(Vector3.new(0.06, 0.06, 0.4), at(-0.06 + i * 0.06, 0.08, -0.6), Color3.fromRGB(90, 200, 255), Enum.Material.Neon)
		end
		b.Box(Vector3.new(0.1, 0.1, 0.1), at(0, -0.12, -1.8), DARK) -- sling swivel
		b.Box(Vector3.new(0.1, 0.1, 0.1), at(0, -0.15, 1.1), DARK)
	end,
}

DEFS.HarpoonGun = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.32, -3.2),
	Foregrip = Vector3.new(0, -0.05, -0.9),
	Build = function(b)
		stock(b, POLY)
		pistolGrip(b)
		b.Cyl(2.2, 0.5, at(0, 0.3, -0.9), OLIVE, STEELMAT, 0.05) -- pressure tube
		b.Box(Vector3.new(0.22, 0.5, 0.5), at(0, -0.15, -1.0), POLY) -- foregrip
		b.Cyl(1.5, 0.12, at(0, 0.32, -2.6), STEEL, STEELMAT, 0.2) -- harpoon shaft
		b.Wedge(Vector3.new(0.1, 0.4, 0.4), at(0, 0.32, -3.35) * CFrame.Angles(math.rad(-90), 0, 0), STEEL)
		b.Box(Vector3.new(0.5, 0.08, 0.15), at(0, 0.32, -3.05), STEEL, STEELMAT) -- barbs
		b.Cyl(0.3, 0.6, at(0, 0.3, 0.25), DARK) -- reel
		b.Cyl(0.6, 0.28, at(0.32, 0.05, 0.25), ORANGE, STEELMAT)
		b.Box(Vector3.new(0.04, 0.04, 3.1), at(0.12, 0.36, -1.3), Color3.fromRGB(200, 190, 160), Enum.Material.Fabric) -- tether line to the reel
		b.Cyl(0.6, 0.18, at(0, 0.7, -0.6), DARK, STEELMAT, 0.15) -- short scope
		b.Box(Vector3.new(0.08, 0.2, 0.1), at(0, 0.56, -0.6), DARK)
		b.Cyl(0.1, 0.16, at(-0.26, 0.3, -0.4) * CFrame.Angles(0, math.rad(90), 0), STEEL, STEELMAT, 0.3) -- pressure gauge
		for i = 0, 2 do
			b.Cyl(0.05, 0.54, at(0, 0.3, -0.2 - i * 0.45), DARK) -- tube bands
		end
	end,
}

DEFS.ScatterBlaster = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.3, -2.75),
	Foregrip = Vector3.new(0, 0.05, -0.9),
	Build = function(b)
		stock(b, WOOD, Enum.Material.Wood)
		pistolGrip(b, WOOD_DARK)
		b.Box(Vector3.new(0.36, 0.4, 1.1), at(0, 0.2, -0.3), GUNMETAL, STEELMAT, 0.08) -- receiver
		b.Cyl(1.95, 0.24, at(0, 0.36, -1.75), GUNMETAL, STEELMAT, 0.1) -- barrel
		b.Cyl(1.6, 0.22, at(0, 0.1, -1.55), DARK, STEELMAT) -- magazine tube
		b.Box(Vector3.new(0.4, 0.3, 0.8), at(0, 0.08, -1.15), WOOD, Enum.Material.Wood) -- pump
		for i = 0, 3 do
			b.Box(Vector3.new(0.42, 0.04, 0.05), at(0, 0.08 + (i - 1.5) * 0.06, -1.5 - 0.3 + i * 0.2), WOOD_DARK)
		end
		b.Box(Vector3.new(0.38, 0.1, 0.35), at(0, 0.02, -0.5), ORANGE) -- shell carrier
		b.Box(Vector3.new(0.08, 0.1, 0.08), at(0, 0.52, -2.55), ORANGE) -- bead sight
		b.Box(Vector3.new(0.3, 0.1, 1.3), at(0, 0.52, -1.75), DARK, STEELMAT) -- heat shield
		for i = 0, 4 do
			b.Box(Vector3.new(0.31, 0.11, 0.08), at(0, 0.52, -1.25 - i * 0.24), Color3.fromRGB(20, 20, 20)) -- shield holes
		end
		for i = 0, 3 do
			b.Cyl(0.32, 0.12, at(0.22, 0.2, -0.05 - i * 0.12) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(200, 40, 40)) -- side saddle shells
		end
	end,
}

DEFS.BolaLauncher = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.38, -2.3),
	Foregrip = Vector3.new(0, -0.1, -0.9),
	Build = function(b)
		stock(b, POLY)
		pistolGrip(b)
		b.Cyl(2.1, 0.75, at(0, 0.38, -1.15), OLIVE, STEELMAT, 0.05) -- launch tube
		b.Cyl(0.2, 0.85, at(0, 0.38, -2.15), DARK)
		b.Cyl(0.2, 0.85, at(0, 0.38, -0.2), DARK)
		b.Box(Vector3.new(0.25, 0.5, 0.4), at(0, -0.1, -1.0), POLY) -- foregrip
		b.Ball(Vector3.new(0.45, 0.45, 0.45), at(0, 0.38, -2.25), ORANGE)
		b.Box(Vector3.new(0.4, 0.3, 0.5), at(0, 0.85, -0.6), DARK) -- sight box
		b.Box(Vector3.new(0.3, 0.15, 0.06), at(0, 0.85, -0.87), Color3.fromRGB(120, 220, 255), Enum.Material.Neon) -- sight lens
		-- the bola loaded in the mouth: two weights joined by cord
		b.Ball(Vector3.new(0.3, 0.3, 0.3), at(-0.18, 0.42, -2.3), BONE, Enum.Material.Limestone)
		b.Box(Vector3.new(0.36, 0.04, 0.04), at(0, 0.42, -2.3), Color3.fromRGB(200, 180, 140), Enum.Material.Fabric)
		for i = 0, 2 do
			b.Cyl(0.08, 0.8, at(0, 0.38, -0.6 - i * 0.5), ORANGE, STEELMAT) -- tube bands
		end
	end,
}

DEFS.VolcanicRepeater = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.32, -3.0),
	Foregrip = Vector3.new(0, -0.05, -0.9),
	Build = function(b)
		stock(b, POLY)
		pistolGrip(b)
		b.Box(Vector3.new(0.36, 0.44, 1.6), at(0, 0.24, -0.5), Color3.fromRGB(52, 40, 36), Enum.Material.Basalt) -- receiver
		b.Box(Vector3.new(0.32, 0.32, 1.1), at(0, 0.22, -1.7), Color3.fromRGB(44, 36, 32), Enum.Material.Basalt) -- handguard
		for i = 0, 3 do
			b.Box(Vector3.new(0.34, 0.06, 0.12), at(0, 0.42, -1.3 - i * 0.25), Color3.fromRGB(255, 110, 30), Enum.Material.Neon) -- vents
		end
		b.Cyl(0.9, 0.16, at(0, 0.3, -2.55), GUNMETAL, STEELMAT)
		b.Cyl(0.3, 0.26, at(0, 0.3, -2.9), DARK) -- muzzle brake
		b.Box(Vector3.new(0.26, 0.9, 0.45), at(0, -0.3, -0.75) * CFrame.Angles(math.rad(12), 0, 0), Color3.fromRGB(255, 100, 20), Enum.Material.Neon) -- magma magazine
		b.Box(Vector3.new(0.2, 0.25, 0.55), at(0, 0.55, -0.4), DARK) -- red dot
		b.Box(Vector3.new(0.18, 0.4, 0.3), at(0, -0.1, -1.1), POLY) -- vertical foregrip
		b.Box(Vector3.new(0.3, 0.08, 0.12), at(0.22, 0.3, 0.1), DARK) -- charging handle
		for k = 0, 3 do
			b.Box(Vector3.new(0.05, 0.05, 0.18), at(0, 0.3, -3.05) * CFrame.Angles(0, 0, k * math.rad(90)) * CFrame.new(0, 0.12, 0), DARK) -- flash hider prongs
		end
		b.Box(Vector3.new(0.1, 0.1, 0.06), at(0, 0.6, -0.65), Color3.fromRGB(255, 40, 30), Enum.Material.Neon) -- red dot
	end,
}

DEFS.SonicEmitter = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.32, -2.2),
	Foregrip = Vector3.new(0, -0.05, -0.9),
	Build = function(b)
		stock(b, Color3.fromRGB(200, 200, 205))
		pistolGrip(b)
		b.Box(Vector3.new(0.4, 0.45, 1.6), at(0, 0.25, -0.6), STEEL, STEELMAT, 0.1)
		for i = 0, 2 do
			b.Cyl(0.08, 0.6 + i * 0.25, at(0, 0.32, -1.55 - i * 0.22), Color3.fromRGB(80, 220, 255), Enum.Material.Neon, 0.2) -- emitter rings
		end
		b.Cyl(0.5, 0.3, at(0, 0.32, -1.6), DARK)
		b.Box(Vector3.new(0.22, 0.4, 0.3), at(0, -0.1, -1.05), POLY)
		b.Box(Vector3.new(0.3, 0.25, 0.9), at(0, 0.6, -0.5), Color3.fromRGB(80, 220, 255), Enum.Material.Neon, 0.4) -- power cell
		b.Cyl(0.15, 1.15, at(0, 0.32, -2.15), STEEL, STEELMAT, 0.25) -- emitter dish rim
		b.Cyl(0.05, 0.9, at(0, 0.32, -2.1), Color3.fromRGB(30, 34, 40)) -- dish face
		b.Box(Vector3.new(0.05, 0.05, 1.0), at(0.22, 0.45, -1.0), Color3.fromRGB(255, 122, 26), Enum.Material.Fabric) -- power cable
		b.Box(Vector3.new(0.05, 0.05, 1.0), at(-0.22, 0.45, -1.0), Color3.fromRGB(80, 220, 255), Enum.Material.Fabric)
	end,
}

DEFS.ChronoRifle = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.32, -3.2),
	Foregrip = Vector3.new(0, 0.05, -0.9),
	Build = function(b)
		stock(b, Color3.fromRGB(220, 222, 230), Enum.Material.SmoothPlastic)
		pistolGrip(b, Color3.fromRGB(40, 44, 60))
		b.Box(Vector3.new(0.36, 0.42, 1.5), at(0, 0.24, -0.45), Color3.fromRGB(60, 70, 110), STEELMAT, 0.15)
		b.Box(Vector3.new(0.3, 0.3, 1.2), at(0, 0.18, -1.6), Color3.fromRGB(220, 222, 230))
		b.Cyl(1.0, 0.18, at(0, 0.32, -2.65), Color3.fromRGB(60, 70, 110), STEELMAT, 0.2)
		for i = 0, 2 do
			b.Cyl(0.06, 0.44, at(0, 0.32, -0.6 - i * 0.55), Color3.fromRGB(120, 200, 255), Enum.Material.Neon)
		end
		b.Cyl(1.3, 0.24, at(0, 0.66, -0.5), DARK, STEELMAT, 0.15) -- long scope
		b.Cyl(0.12, 0.36, at(0, 0.66, -1.15), Color3.fromRGB(120, 200, 255), Enum.Material.Neon)
		b.Box(Vector3.new(0.08, 0.2, 0.12), at(0, 0.5, -0.1), DARK)
		b.Box(Vector3.new(0.08, 0.2, 0.12), at(0, 0.5, -0.9), DARK)
		b.Box(Vector3.new(0.24, 0.6, 0.4), at(0, -0.2, -0.75), DARK) -- magazine
		-- clock dial on the side of the receiver
		b.Cyl(0.06, 0.42, at(0.2, 0.24, -0.45) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(220, 222, 230), STEELMAT, 0.3)
		b.Cyl(0.07, 0.3, at(0.21, 0.24, -0.45) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(120, 200, 255), Enum.Material.Neon)
		b.Box(Vector3.new(0.02, 0.12, 0.03), at(0.25, 0.28, -0.45), DARK) -- clock hand
		b.Box(Vector3.new(0.02, 0.03, 0.1), at(0.25, 0.24, -0.48), DARK)
	end,
}

DEFS.BigGameExpress = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.34, -3.3),
	Foregrip = Vector3.new(0, 0.08, -0.9),
	Build = function(b)
		stock(b, WOOD, Enum.Material.Wood)
		pistolGrip(b, WOOD)
		b.Box(Vector3.new(0.42, 0.42, 0.9), at(0, 0.22, -0.2), STEEL, STEELMAT, 0.25) -- engraved action
		b.Box(Vector3.new(0.4, 0.28, 1.5), at(0, 0.1, -1.4), WOOD, Enum.Material.Wood) -- splinter forend
		for _, x in { -0.1, 0.1 } do
			b.Cyl(2.6, 0.18, at(x, 0.36, -1.95), GUNMETAL, STEELMAT, 0.15) -- side-by-side barrels
		end
		b.Box(Vector3.new(0.12, 0.06, 2.5), at(0, 0.46, -1.95), DARK) -- rib
		b.Box(Vector3.new(0.16, 0.12, 0.12), at(0, 0.52, -0.6), DARK) -- express sight
		b.Box(Vector3.new(0.06, 0.1, 0.06), at(0, 0.52, -3.15), BONE) -- ivory bead
		b.Box(Vector3.new(0.43, 0.2, 0.5), at(0, 0.22, -0.2), Color3.fromRGB(190, 150, 70), STEELMAT, 0.35).Size = Vector3.new(0.44, 0.16, 0.5) -- gold engraving panel
		b.Box(Vector3.new(0.07, 0.22, 0.4), at(0, -0.02, -0.25), Color3.fromRGB(190, 150, 70), STEELMAT, 0.3) -- trigger guard
		b.Box(Vector3.new(0.12, 0.1, 0.1), at(0, -0.12, -1.9), DARK) -- sling swivel
		for _, x in { -0.1, 0.1 } do
			b.Cyl(0.12, 0.2, at(x, 0.36, -3.25), DARK) -- muzzles
		end
	end,
}

DEFS.AmberCannon = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.42, -2.6),
	Foregrip = Vector3.new(0, -0.15, -0.9),
	Build = function(b)
		stock(b, POLY)
		pistolGrip(b)
		b.Cyl(2.4, 0.9, at(0, 0.42, -1.2), OLIVE, STEELMAT, 0.05) -- heavy barrel
		for i = 0, 3 do
			b.Cyl(0.12, 1.0, at(0, 0.42, -0.3 - i * 0.55), DARK) -- bands
		end
		b.Cyl(0.3, 1.05, at(0, 0.42, -2.45), DARK)
		b.Ball(Vector3.new(1.0, 1.0, 1.0), at(0, 1.1, -0.2), Color3.fromRGB(255, 150, 30), Enum.Material.Glass, 0.2) -- amber hopper
		b.Box(Vector3.new(0.25, 0.55, 0.4), at(0, -0.2, -1.0), POLY) -- foregrip
		b.Cyl(0.45, 0.2, at(0, 0.8, -0.2) * CFrame.Angles(math.rad(90), 0, 0), DARK, STEELMAT) -- hopper neck
		b.Cyl(1.6, 0.12, at(0.45, 0.42, -1.0), Color3.fromRGB(190, 150, 70), STEELMAT, 0.3) -- pressure pipe
		b.Cyl(0.1, 0.26, at(0.45, 0.6, -0.4) * CFrame.Angles(0, math.rad(90), 0), STEEL, STEELMAT, 0.3) -- gauge
		b.Ball(Vector3.new(0.35, 0.35, 0.35), at(0, 0.42, -2.62), Color3.fromRGB(255, 150, 30), Enum.Material.Neon) -- loaded amber glow
	end,
}

-- Melee ----------------------------------------------------------------------------------------------------
DEFS.Machete = {
	Hold = "Melee",
	Muzzle = Vector3.new(0, 0.1, -2.6),
	Build = function(b)
		b.Box(Vector3.new(0.26, 0.32, 0.95), at(0, 0, 0.1), DARK, Enum.Material.Fabric) -- wrapped handle
		b.Box(Vector3.new(0.3, 0.12, 0.12), at(0, 0, -0.42), STEEL, STEELMAT)
		b.Box(Vector3.new(0.06, 0.45, 2.2), at(0, 0.05, -1.55), STEEL, STEELMAT, 0.3) -- blade
		b.Wedge(Vector3.new(0.06, 0.45, 0.5), at(0, 0.05, -2.9) * CFrame.Angles(0, math.rad(180), 0), STEEL)
		b.Box(Vector3.new(0.065, 0.08, 2.4), at(0, 0.26, -1.6), Color3.fromRGB(200, 204, 210), STEELMAT, 0.4) -- edge
		for i = 0, 1 do
			b.Cyl(0.3, 0.07, at(0, 0, 0.3 - i * 0.35) * CFrame.Angles(0, math.rad(90), 0), STEEL, STEELMAT, 0.3) -- handle rivets
		end
		b.Box(Vector3.new(0.08, 0.06, 1.6), at(0, -0.08, -1.4), DARK) -- fuller groove
		b.Cyl(0.3, 0.06, at(0, -0.1, 0.65), Color3.fromRGB(255, 122, 26), Enum.Material.Fabric) -- lanyard loop
	end,
}

DEFS.BoneClub = {
	Hold = "Melee",
	Muzzle = Vector3.new(0, 0, -2.8),
	Build = function(b)
		b.Cyl(1.0, 0.32, at(0, 0, 0.1), DARK, Enum.Material.Fabric) -- leather grip
		b.Cyl(2.2, 0.38, at(0, 0, -1.4), BONE, Enum.Material.Limestone)
		b.Ball(Vector3.new(0.9, 0.8, 0.9), at(0, 0, -2.6), BONE, Enum.Material.Limestone)
		for i = 0, 2 do
			b.Wedge(Vector3.new(0.12, 0.35, 0.3), at(0, 0.4, -2.3 - i * 0.25), BONE, Enum.Material.Limestone) -- spikes
		end
		for i = 0, 2 do
			b.Cyl(0.08, 0.36, at(0, 0, -0.2 + i * 0.25), Color3.fromRGB(140, 110, 70), Enum.Material.Fabric) -- grip bindings
		end
		for k = 0, 2 do
			b.Wedge(Vector3.new(0.12, 0.3, 0.26), at(0, 0, -2.6) * CFrame.Angles(0, 0, math.rad(90 + k * 90)) * CFrame.new(0, 0.42, 0), BONE, Enum.Material.Limestone) -- more spikes
		end
		b.Cyl(0.1, 0.42, at(0, 0, -0.6), Color3.fromRGB(150, 30, 30), Enum.Material.Fabric) -- red wrap
	end,
}

DEFS.ObsidianSpear = {
	Hold = "Spear",
	Muzzle = Vector3.new(0, 0, -4.6),
	Foregrip = Vector3.new(0, 0, -1.3),
	Build = function(b)
		b.Cyl(5.6, 0.2, at(0, 0, -1.0), WOOD, Enum.Material.Wood)
		b.Cyl(0.5, 0.26, at(0, 0, -3.6), DARK, Enum.Material.Fabric) -- binding
		b.Wedge(Vector3.new(0.12, 0.45, 1.0), at(0, 0.11, -4.3) * CFrame.Angles(0, 0, 0), Color3.fromRGB(22, 18, 28), Enum.Material.Glass)
		b.Wedge(Vector3.new(0.12, 0.45, 1.0), at(0, -0.11, -4.3) * CFrame.Angles(0, 0, math.pi), Color3.fromRGB(22, 18, 28), Enum.Material.Glass)
		-- feathers + red tassel under the head
		for i, a in { -25, 25 } do
			b.Box(Vector3.new(0.04, 0.5, 0.18), at(0, -0.25, -3.5 - i * 0.05) * CFrame.Angles(0, 0, math.rad(a)), if i == 1 then Color3.fromRGB(220, 210, 190) else Color3.fromRGB(150, 40, 30), Enum.Material.Fabric)
		end
		b.Cyl(0.6, 0.24, at(0, 0, 0.5), DARK, Enum.Material.Fabric) -- grip wrap
		b.Cyl(0.15, 0.24, at(0, 0, 1.75), Color3.fromRGB(22, 18, 28), Enum.Material.Glass) -- obsidian butt cap
	end,
}

DEFS.RaptorClaws = {
	Hold = "Melee",
	Muzzle = Vector3.new(0, 0, -1.8),
	Build = function(b)
		b.Box(Vector3.new(0.6, 0.55, 0.8), at(0, 0, 0), DARK, Enum.Material.Fabric)
		for i, x in { -0.2, 0, 0.2 } do
			b.Wedge(Vector3.new(0.1, 0.3, 1.5 + (if i == 2 then 0.3 else 0)), at(x, 0.05, -0.95) * CFrame.Angles(0.25, 0, 0), BONE)
		end
		b.Box(Vector3.new(0.65, 0.12, 0.5), at(0, 0.3, -0.05), Color3.fromRGB(58, 60, 64), STEELMAT, 0.1) -- back plate
		for _, z in { 0.2, -0.25 } do
			b.Box(Vector3.new(0.66, 0.6, 0.08), at(0, 0, z), Color3.fromRGB(110, 75, 45), Enum.Material.Fabric) -- straps
		end
		for _, x in { -0.2, 0, 0.2 } do
			b.Ball(Vector3.new(0.14, 0.14, 0.14), at(x, 0.12, -0.4), STEEL, STEELMAT) -- knuckle studs
		end
	end,
}

-- Gadgets ----------------------------------------------------------------------------------------------------
DEFS.MotionScanner = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0.2, -1),
	Build = function(b)
		b.Box(Vector3.new(0.8, 0.28, 1.2), at(0, 0, -0.4), OLIVE)
		b.Box(Vector3.new(0.65, 0.05, 0.75), at(0, 0.16, -0.5), Color3.fromRGB(60, 255, 140), Enum.Material.Neon)
		b.Cyl(0.5, 0.08, at(0.3, 0.2, 0.2), DARK)
	end,
}
DEFS.DinoCall = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0, -1.6),
	Build = function(b)
		b.Cyl(1.3, 0.35, at(0, 0, -0.5), WOOD, Enum.Material.Wood)
		b.Ball(Vector3.new(0.55, 0.55, 0.55), at(0, 0, -1.25), BONE, Enum.Material.Limestone)
	end,
}
DEFS.GrappleHook = {
	Hold = "Pistol",
	Muzzle = Vector3.new(0, 0.3, -2.05),
	Foregrip = Vector3.new(-0.18, -0.15, 0.05),
	Build = function(b)
		-- grip with finger grooves + trigger
		b.Box(Vector3.new(0.3, 0.72, 0.4), at(0, -0.22, 0.12) * CFrame.Angles(math.rad(14), 0, 0), POLY)
		for i = 0, 2 do
			b.Box(Vector3.new(0.32, 0.05, 0.08), at(0, -0.05 - i * 0.18, -0.12 + i * 0.045), DARK)
		end
		b.Box(Vector3.new(0.07, 0.22, 0.34), at(0, 0.0, -0.22), DARK) -- trigger guard
		-- launcher body: olive frame, orange pressure barrel with ribs
		b.Box(Vector3.new(0.38, 0.34, 1.0), at(0, 0.22, -0.25), OLIVE, STEELMAT, 0.05)
		b.Cyl(1.15, 0.36, at(0, 0.3, -1.15), ORANGE, STEELMAT)
		for i = 0, 3 do
			b.Cyl(0.06, 0.42, at(0, 0.3, -0.7 - i * 0.26), DARK, STEELMAT)
		end
		-- cable winch drum on the side with coiled cable + crank
		b.Cyl(0.32, 0.62, at(0.24, 0.2, 0.1) * CFrame.Angles(0, math.rad(90), 0), GUNMETAL, STEELMAT, 0.1)
		b.Cyl(0.26, 0.5, at(0.3, 0.2, 0.1) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(70, 66, 58), Enum.Material.Fabric) -- cable coil
		b.Box(Vector3.new(0.06, 0.06, 0.32), at(0.46, 0.2, 0.22), STEEL, STEELMAT)
		b.Ball(Vector3.new(0.12, 0.12, 0.12), at(0.46, 0.2, 0.38), ORANGE)
		-- top sight rail + pressure gauge
		b.Box(Vector3.new(0.16, 0.08, 0.8), at(0, 0.43, -0.4), DARK)
		b.Cyl(0.08, 0.2, at(-0.24, 0.34, -0.15) * CFrame.Angles(0, math.rad(90), 0), STEEL, STEELMAT, 0.3)
		b.Cyl(0.02, 0.16, at(-0.29, 0.34, -0.15) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(240, 240, 220))
		-- the loaded claw at the muzzle
		b.Cyl(0.3, 0.26, at(0, 0.3, -1.78), GUNMETAL, STEELMAT, 0.1)
		for k = 0, 2 do
			local spin = at(0, 0.3, -1.85) * CFrame.Angles(0, 0, k * math.rad(120))
			b.Box(Vector3.new(0.07, 0.07, 0.38), spin * CFrame.new(0, 0.14, -0.12) * CFrame.Angles(math.rad(30), 0, 0), STEEL, STEELMAT, 0.2)
			b.Box(Vector3.new(0.07, 0.07, 0.18), spin * CFrame.new(0, 0.26, -0.3) * CFrame.Angles(math.rad(-45), 0, 0), Color3.fromRGB(200, 204, 210), STEELMAT, 0.3)
		end
	end,
}

-- Boss drops (v92) ----------------------------------------------------------------------------------------
local BLOOD = Color3.fromRGB(150, 25, 25)
local EMBER = Color3.fromRGB(255, 110, 30)
local SHADOW = Color3.fromRGB(150, 70, 230)
local TIDE = Color3.fromRGB(60, 230, 220)

DEFS.TyrantCleaver = {
	Hold = "Melee",
	Muzzle = Vector3.new(0, 0.2, -3.2),
	Build = function(b)
		b.Cyl(1.0, 0.3, at(0, 0, 0.15), BLOOD, Enum.Material.Fabric) -- leather grip
		for i = 0, 3 do
			b.Cyl(0.05, 0.33, at(0, 0, -0.2 + i * 0.22), DARK)
		end
		b.Ball(Vector3.new(0.4, 0.4, 0.4), at(0, 0, 0.7), BONE, Enum.Material.Limestone) -- pommel knuckle
		-- crossguard of teeth
		b.Box(Vector3.new(0.9, 0.2, 0.22), at(0, 0, -0.4), Color3.fromRGB(50, 30, 28), STEELMAT)
		for _, x in { -0.42, 0.42 } do
			b.Wedge(Vector3.new(0.12, 0.35, 0.22), at(x, 0.2, -0.4), BONE, Enum.Material.Marble)
		end
		-- wide jawbone blade
		b.Box(Vector3.new(0.12, 0.85, 2.4), at(0, 0.18, -1.7), Color3.fromRGB(60, 30, 28), Enum.Material.Basalt)
		b.Wedge(Vector3.new(0.12, 0.85, 0.7), at(0, 0.18, -3.25) * CFrame.Angles(0, math.rad(180), 0), Color3.fromRGB(60, 30, 28), Enum.Material.Basalt)
		b.Box(Vector3.new(0.13, 0.14, 2.6), at(0, -0.22, -1.8), Color3.fromRGB(210, 205, 200), STEELMAT, 0.3) -- cutting edge
		b.Box(Vector3.new(0.135, 0.05, 2.3), at(0, 0.2, -1.7), Color3.fromRGB(255, 50, 40), Enum.Material.Neon) -- blood vein
		-- the king's teeth along the spine
		for i = 0, 5 do
			b.Wedge(Vector3.new(0.1, 0.32, 0.24), at(0, 0.7, -0.75 - i * 0.42), BONE, Enum.Material.Marble)
		end
	end,
}

DEFS.QuakeMaul = {
	Hold = "Melee",
	Muzzle = Vector3.new(0, 0, -4.2),
	Build = function(b)
		b.Cyl(3.6, 0.26, at(0, 0, -1.4), GUNMETAL, STEELMAT, 0.1) -- haft
		b.Cyl(1.0, 0.32, at(0, 0, 0.1), DARK, Enum.Material.Fabric) -- grip wrap
		for i = 0, 2 do
			b.Cyl(0.1, 0.34, at(0, 0, -1.0 - i * 0.6), Color3.fromRGB(190, 150, 70), STEELMAT, 0.2) -- brass bands
		end
		-- huge stone-and-iron head
		b.Box(Vector3.new(1.7, 1.0, 1.0), at(0, 0, -3.6), Color3.fromRGB(110, 105, 120), Enum.Material.Slate)
		b.Box(Vector3.new(1.75, 0.18, 1.05), at(0, 0.35, -3.6), Color3.fromRGB(70, 72, 76), STEELMAT, 0.1)
		b.Box(Vector3.new(1.75, 0.18, 1.05), at(0, -0.35, -3.6), Color3.fromRGB(70, 72, 76), STEELMAT, 0.1)
		for _, x in { -0.9, 0.9 } do
			b.Box(Vector3.new(0.14, 0.8, 0.8), at(x, 0, -3.6), Color3.fromRGB(60, 62, 66), Enum.Material.DiamondPlate) -- striking faces
		end
		b.Box(Vector3.new(0.5, 0.5, 1.02), at(0, 0, -3.6), Color3.fromRGB(255, 120, 30), Enum.Material.Neon) -- glowing core seam
		for _, x in { -0.55, 0.55 } do
			for _, y in { -0.25, 0.25 } do
				b.Ball(Vector3.new(0.14, 0.14, 0.14), at(x, y, -3.08), STEEL, STEELMAT) -- rivets
			end
		end
	end,
}

DEFS.EmberLance = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.32, -3.7),
	Foregrip = Vector3.new(0, 0.02, -1.0),
	Build = function(b)
		stock(b, Color3.fromRGB(45, 32, 28), Enum.Material.Basalt)
		pistolGrip(b, Color3.fromRGB(40, 30, 26))
		b.Box(Vector3.new(0.38, 0.46, 1.7), at(0, 0.24, -0.45), Color3.fromRGB(55, 38, 32), Enum.Material.Basalt) -- receiver
		b.Box(Vector3.new(0.4, 0.08, 1.5), at(0, 0.49, -0.45), EMBER, Enum.Material.Neon, 0) -- top seam
		b.Box(Vector3.new(0.32, 0.3, 1.2), at(0, 0.16, -1.85), Color3.fromRGB(45, 32, 28), Enum.Material.Basalt) -- handguard
		b.Cyl(1.9, 0.18, at(0, 0.32, -2.6), GUNMETAL, STEELMAT, 0.1) -- long barrel
		for i = 0, 5 do
			b.Cyl(0.06, 0.34, at(0, 0.32, -1.85 - i * 0.22), Color3.fromRGB(80, 40, 30), STEELMAT) -- heat fins
		end
		b.Cyl(0.35, 0.3, at(0, 0.32, -3.5), DARK, STEELMAT) -- muzzle brake
		b.Box(Vector3.new(0.34, 0.1, 0.12), at(0, 0.32, -3.45), EMBER, Enum.Material.Neon)
		-- ember crystal magazine
		b.Box(Vector3.new(0.24, 0.7, 0.35), at(0, -0.25, -0.75) * CFrame.Angles(math.rad(10), 0, 0), EMBER, Enum.Material.Neon)
		b.Box(Vector3.new(0.28, 0.12, 0.4), at(0, -0.62, -0.82), DARK)
		-- long scope
		b.Cyl(1.3, 0.24, at(0, 0.7, -0.45), DARK, STEELMAT, 0.15)
		b.Cyl(0.12, 0.34, at(0, 0.7, -1.1), Color3.fromRGB(255, 160, 60), Enum.Material.Neon)
		b.Box(Vector3.new(0.08, 0.2, 0.12), at(0, 0.54, -0.1), DARK)
		b.Box(Vector3.new(0.08, 0.2, 0.12), at(0, 0.54, -0.8), DARK)
		-- bipod legs folded under the handguard
		for _, x in { -0.1, 0.1 } do
			b.Box(Vector3.new(0.05, 0.05, 0.8), at(x, -0.02, -2.25), DARK, STEELMAT)
		end
	end,
}

DEFS.ShadowfangSMG = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.28, -2.2),
	Foregrip = Vector3.new(0, -0.15, -0.95),
	Build = function(b)
		-- folding wire stock
		b.Box(Vector3.new(0.06, 0.06, 0.8), at(0.12, 0.25, 0.55), DARK, STEELMAT)
		b.Box(Vector3.new(0.06, 0.06, 0.8), at(-0.12, 0.25, 0.55), DARK, STEELMAT)
		b.Box(Vector3.new(0.3, 0.5, 0.1), at(0, 0.15, 0.95), DARK, STEELMAT)
		pistolGrip(b, Color3.fromRGB(30, 26, 38))
		b.Box(Vector3.new(0.34, 0.4, 1.3), at(0, 0.22, -0.4), Color3.fromRGB(35, 30, 45), STEELMAT, 0.08) -- receiver
		b.Box(Vector3.new(0.36, 0.05, 1.2), at(0, 0.32, -0.4), SHADOW, Enum.Material.Neon) -- glowing side lines
		b.Box(Vector3.new(0.2, 0.08, 0.9), at(0, 0.45, -0.4), DARK) -- rail
		b.Cyl(0.9, 0.3, at(0, 0.28, -1.5), Color3.fromRGB(30, 26, 38), STEELMAT, 0.05) -- suppressor
		for i = 0, 2 do
			b.Cyl(0.05, 0.32, at(0, 0.28, -1.2 - i * 0.28), SHADOW, Enum.Material.Neon)
		end
		-- curved fang magazine
		b.Wedge(Vector3.new(0.2, 0.9, 0.35), at(0, -0.4, -0.55) * CFrame.Angles(math.rad(165), 0, 0), BONE, Enum.Material.Marble)
		b.Box(Vector3.new(0.18, 0.35, 0.3), at(0, -0.15, -0.95), POLY) -- foregrip
		b.Box(Vector3.new(0.16, 0.16, 0.24), at(0, 0.55, -0.3), SHADOW, Enum.Material.Neon) -- holo sight
	end,
}

DEFS.Tidebreaker = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.34, -2.75),
	Foregrip = Vector3.new(0, 0.05, -0.95),
	Build = function(b)
		stock(b, Color3.fromRGB(30, 60, 70))
		pistolGrip(b, Color3.fromRGB(25, 50, 60))
		b.Box(Vector3.new(0.44, 0.46, 1.0), at(0, 0.22, -0.25), Color3.fromRGB(40, 80, 90), STEELMAT, 0.15) -- receiver
		for _, x in { -0.13, 0.13 } do
			b.Cyl(1.9, 0.26, at(x, 0.34, -1.7), Color3.fromRGB(70, 80, 86), STEELMAT, 0.15) -- double barrel
			b.Cyl(0.2, 0.32, at(x, 0.34, -2.6), DARK, STEELMAT)
		end
		b.Box(Vector3.new(0.5, 0.3, 0.9), at(0, 0.08, -1.2), Color3.fromRGB(30, 60, 70), Enum.Material.Slate) -- forend
		-- glowing lure crystals
		b.Box(Vector3.new(0.25, 0.25, 0.5), at(0, 0.62, -0.3) * CFrame.Angles(0, 0, math.rad(45)), TIDE, Enum.Material.Neon)
		b.Ball(Vector3.new(0.3, 0.3, 0.3), at(0.27, 0.2, -0.3), TIDE, Enum.Material.Neon)
		-- shell fins along the barrels
		for i = 0, 2 do
			b.Wedge(Vector3.new(0.08, 0.3, 0.35), at(0, 0.6, -1.0 - i * 0.45), Color3.fromRGB(230, 220, 200), Enum.Material.Marble)
		end
		b.Box(Vector3.new(0.42, 0.1, 0.4), at(0, 0.02, -0.55), TIDE, Enum.Material.Neon) -- shell carrier glow
	end,
}

-- Fishing drops (v107) ---------------------------------------------------------------------------------
local CORAL = Color3.fromRGB(255, 130, 110)
local SEA = Color3.fromRGB(40, 130, 150)

DEFS.ReefRepeater = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.3, -2.75),
	Foregrip = Vector3.new(0, -0.1, -1.05),
	Build = function(b)
		stock(b, Color3.fromRGB(35, 95, 110))
		pistolGrip(b, Color3.fromRGB(30, 80, 95))
		b.Box(Vector3.new(0.36, 0.42, 1.5), at(0, 0.22, -0.45), SEA, STEELMAT, 0.08) -- receiver
		b.Box(Vector3.new(0.38, 0.06, 1.3), at(0, 0.45, -0.45), Color3.fromRGB(120, 240, 255), Enum.Material.Neon) -- glow seam
		b.Box(Vector3.new(0.32, 0.3, 1.0), at(0, 0.14, -1.55), Color3.fromRGB(35, 95, 110), STEELMAT) -- handguard
		b.Cyl(1.0, 0.16, at(0, 0.3, -2.25), GUNMETAL, STEELMAT, 0.1) -- barrel
		-- coral magazine with little branches
		b.Box(Vector3.new(0.26, 0.75, 0.38), at(0, -0.3, -0.7) * CFrame.Angles(math.rad(8), 0, 0), CORAL, Enum.Material.Pebble)
		b.Ball(Vector3.new(0.2, 0.2, 0.2), at(0.14, -0.45, -0.6), Color3.fromRGB(255, 200, 190), Enum.Material.Pebble)
		b.Ball(Vector3.new(0.16, 0.16, 0.16), at(-0.14, -0.2, -0.82), Color3.fromRGB(255, 200, 190), Enum.Material.Pebble)
		-- barnacles + a shell on the side
		for i = 0, 3 do
			b.Ball(Vector3.new(0.14, 0.1, 0.14), at(0.19, 0.12 + (i % 2) * 0.12, -1.25 - i * 0.18), Color3.fromRGB(225, 220, 200), Enum.Material.Pebble)
		end
		b.Wedge(Vector3.new(0.08, 0.3, 0.4), at(-0.2, 0.25, -0.3), Color3.fromRGB(240, 210, 180), Enum.Material.Marble)
		b.Box(Vector3.new(0.14, 0.14, 0.3), at(0, 0.55, -0.35), Color3.fromRGB(120, 240, 255), Enum.Material.Neon) -- sight
	end,
}

DEFS.RiptideRifle = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.32, -3.4),
	Foregrip = Vector3.new(0, 0.02, -1.05),
	Build = function(b)
		stock(b, Color3.fromRGB(25, 60, 100))
		pistolGrip(b, Color3.fromRGB(25, 55, 90))
		b.Box(Vector3.new(0.38, 0.46, 1.6), at(0, 0.24, -0.45), Color3.fromRGB(25, 70, 120), STEELMAT, 0.12) -- receiver
		b.Box(Vector3.new(0.4, 0.08, 1.4), at(0, 0.49, -0.45), Color3.fromRGB(240, 220, 160), STEELMAT, 0.2) -- brass top
		b.Box(Vector3.new(0.34, 0.3, 1.2), at(0, 0.16, -1.8), Color3.fromRGB(25, 60, 100), STEELMAT) -- handguard
		b.Cyl(1.7, 0.2, at(0, 0.32, -2.45), GUNMETAL, STEELMAT, 0.1) -- barrel
		for i = 0, 2 do
			b.Cyl(0.08, 0.32, at(0, 0.32, -1.9 - i * 0.4), Color3.fromRGB(90, 220, 255), Enum.Material.Neon) -- wave rings
		end
		b.Cyl(0.35, 0.34, at(0, 0.32, -3.25), Color3.fromRGB(240, 220, 160), STEELMAT, 0.2) -- muzzle
		b.Wedge(Vector3.new(0.08, 0.4, 0.6), at(0, 0.72, -0.6), Color3.fromRGB(240, 220, 160), Enum.Material.Marble) -- fin sight
		b.Box(Vector3.new(0.24, 0.6, 0.35), at(0, -0.25, -0.75) * CFrame.Angles(math.rad(10), 0, 0), Color3.fromRGB(90, 220, 255), Enum.Material.Neon) -- water cell mag
		b.Box(Vector3.new(0.28, 0.1, 0.4), at(0, -0.55, -0.8), DARK)
	end,
}

DEFS.LeviathanRailgun = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.32, -3.6),
	Foregrip = Vector3.new(0, 0.02, -1.1),
	Build = function(b)
		stock(b, Color3.fromRGB(20, 40, 60))
		pistolGrip(b, Color3.fromRGB(18, 35, 52))
		b.Box(Vector3.new(0.44, 0.5, 1.7), at(0, 0.24, -0.45), Color3.fromRGB(20, 45, 65), STEELMAT, 0.15) -- receiver
		b.Box(Vector3.new(0.46, 0.06, 1.5), at(0, 0.24, -0.45), TIDE, Enum.Material.Neon) -- core line
		-- twin rails with glowing coils between them
		for _, x in { -0.14, 0.14 } do
			b.Box(Vector3.new(0.1, 0.16, 2.0), at(x, 0.32, -2.35), Color3.fromRGB(255, 210, 80), STEELMAT, 0.25)
		end
		for i = 0, 4 do
			b.Box(Vector3.new(0.3, 0.3, 0.1), at(0, 0.32, -1.55 - i * 0.4), TIDE, Enum.Material.Neon)
		end
		b.Box(Vector3.new(0.34, 0.3, 1.0), at(0, 0.05, -1.6), Color3.fromRGB(20, 40, 60), STEELMAT) -- underbody
		-- leviathan fang fins along the top
		for i = 0, 2 do
			b.Wedge(Vector3.new(0.08, 0.42, 0.42), at(0, 0.72, -0.2 - i * 0.45), BONE, Enum.Material.Marble)
		end
		b.Box(Vector3.new(0.28, 0.65, 0.38), at(0, -0.3, -0.75) * CFrame.Angles(math.rad(10), 0, 0), TIDE, Enum.Material.Neon) -- crystal cell
		b.Box(Vector3.new(0.3, 0.1, 0.42), at(0, -0.62, -0.82), DARK)
		b.Ball(Vector3.new(0.3, 0.3, 0.3), at(0, 0.32, -3.45), TIDE, Enum.Material.Neon) -- muzzle orb
	end,
}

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

-- Crystal weapons (v113, mining drops) ------------------------------------------------------------------
local function shard(b: Builder, cf: CFrame, w: number, h: number, color: Color3, mat: Enum.Material?)
	-- a small pointed crystal standing up along the local Y axis
	b.Box(Vector3.new(w, h * 0.7, w), cf * CFrame.new(0, h * 0.35, 0), color, mat or Enum.Material.Glass, 0.15)
	b.Wedge(Vector3.new(w, h * 0.3, w / 2), cf * CFrame.new(0, h * 0.85, -w / 4), color, mat or Enum.Material.Glass)
	b.Wedge(Vector3.new(w, h * 0.3, w / 2), cf * CFrame.new(0, h * 0.85, w / 4) * CFrame.Angles(0, math.pi, 0), color, mat or Enum.Material.Glass)
end

DEFS.GeodeCarbine = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.3, -2.9),
	Foregrip = Vector3.new(0, -0.05, -1.0),
	Build = function(b)
		local rock = Color3.fromRGB(80, 74, 80)
		local blue = Color3.fromRGB(80, 150, 255)
		stock(b, Color3.fromRGB(70, 58, 50), Enum.Material.Wood)
		pistolGrip(b, Color3.fromRGB(55, 45, 40))
		b.Box(Vector3.new(0.36, 0.42, 1.5), at(0, 0.22, -0.45), Color3.fromRGB(65, 68, 78), STEELMAT, 0.1) -- receiver
		b.Box(Vector3.new(0.32, 0.3, 1.1), at(0, 0.12, -1.55), rock, Enum.Material.Slate) -- stone handguard
		b.Cyl(1.2, 0.16, at(0, 0.3, -2.25), GUNMETAL, STEELMAT, 0.1) -- barrel
		b.Box(Vector3.new(0.16, 0.16, 0.5), at(0, 0.3, -2.75), blue, Enum.Material.Neon) -- crystal muzzle
		-- the geode magazine: a cracked-open rock with blue crystals inside
		b.Ball(Vector3.new(0.55, 0.75, 0.6), at(0, -0.32, -0.7), rock, Enum.Material.Slate)
		b.Ball(Vector3.new(0.4, 0.55, 0.45), at(0.1, -0.3, -0.7), blue, Enum.Material.Neon)
		for i = 0, 2 do
			shard(b, at(-0.05 + i * 0.06, 0.42, -0.2 - i * 0.3) * CFrame.Angles(0, 0, (i - 1) * 0.3), 0.12, 0.4, blue)
		end
		b.Box(Vector3.new(0.38, 0.05, 1.3), at(0, 0.44, -0.45), blue, Enum.Material.Neon) -- glow seam
	end,
}

DEFS.PrismScatter = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.3, -2.7),
	Foregrip = Vector3.new(0, 0.0, -1.0),
	Build = function(b)
		local purple = Color3.fromRGB(175, 90, 245)
		stock(b, Color3.fromRGB(50, 40, 60))
		pistolGrip(b, Color3.fromRGB(45, 35, 55))
		b.Box(Vector3.new(0.44, 0.48, 1.4), at(0, 0.22, -0.4), Color3.fromRGB(70, 60, 85), STEELMAT, 0.12) -- receiver
		-- wide prism barrel: a block of crystal with a rainbow core
		b.Box(Vector3.new(0.5, 0.5, 1.4), at(0, 0.28, -1.7), purple, Enum.Material.Glass, 0.25)
		local colors = { Color3.fromRGB(255, 90, 90), Color3.fromRGB(255, 200, 60), Color3.fromRGB(90, 255, 140), Color3.fromRGB(80, 170, 255) }
		for i, c in colors do
			b.Box(Vector3.new(0.08, 0.08, 1.3), at(-0.12 + (i - 1) * 0.08, 0.28, -1.7), c, Enum.Material.Neon)
		end
		b.Box(Vector3.new(0.62, 0.62, 0.2), at(0, 0.28, -2.45), Color3.fromRGB(70, 60, 85), STEELMAT, 0.12) -- muzzle frame
		b.Box(Vector3.new(0.34, 0.3, 0.8), at(0, -0.08, -1.3), Color3.fromRGB(45, 35, 55)) -- pump
		for i = 0, 3 do
			shard(b, at(0, 0.48, -1.2 - i * 0.28) * CFrame.Angles(0, 0, (i % 2 - 0.5) * 0.5), 0.1, 0.35 + i * 0.05, purple)
		end
	end,
}

DEFS.SunstoneSaber = {
	Hold = "Melee",
	Muzzle = Vector3.new(0, 0, -3.6),
	Build = function(b)
		local gold = Color3.fromRGB(255, 195, 50)
		local glow = Color3.fromRGB(255, 235, 140)
		b.Cyl(1.0, 0.28, at(0, 0, 0.15), Color3.fromRGB(110, 60, 30), Enum.Material.Leather) -- grip
		b.Ball(Vector3.new(0.42, 0.42, 0.42), at(0, 0, 0.72), gold, Enum.Material.Glass, 0.2) -- pommel gem
		b.Box(Vector3.new(1.1, 0.22, 0.26), at(0, 0, -0.42), Color3.fromRGB(200, 150, 60), STEELMAT, 0.3) -- crossguard
		for _, x in { -0.55, 0.55 } do
			shard(b, at(x, 0, -0.42) * CFrame.Angles(0, 0, if x < 0 then math.rad(90) else math.rad(-90)), 0.14, 0.45, gold)
		end
		-- the blade: one long crystal, glowing from inside
		b.Box(Vector3.new(0.12, 0.42, 2.7), at(0, 0, -1.95), gold, Enum.Material.Glass, 0.25)
		b.Box(Vector3.new(0.06, 0.16, 2.6), at(0, 0, -1.9), glow, Enum.Material.Neon)
		b.Wedge(Vector3.new(0.12, 0.42, 0.7), at(0, 0, -3.65) * CFrame.Angles(0, math.rad(180), 0), gold, Enum.Material.Glass)
		local core = b.Ball(Vector3.new(0.3, 0.3, 0.3), at(0, 0, -0.62), glow, Enum.Material.Neon)
		sparkleOn(core, glow, 5)
	end,
}

DEFS.VoidheartRailgun = {
	Hold = "Rifle",
	Muzzle = Vector3.new(0, 0.32, -3.7),
	Foregrip = Vector3.new(0, 0.02, -1.1),
	Build = function(b)
		local obsidian = Color3.fromRGB(28, 20, 36)
		local void = Color3.fromRGB(255, 70, 180)
		stock(b, obsidian, Enum.Material.Glass)
		pistolGrip(b, Color3.fromRGB(40, 25, 45))
		b.Box(Vector3.new(0.46, 0.52, 1.7), at(0, 0.24, -0.45), obsidian, Enum.Material.Glass, 0.2) -- receiver
		b.Box(Vector3.new(0.48, 0.06, 1.5), at(0, 0.24, -0.45), void, Enum.Material.Neon) -- core line
		-- twin obsidian rails with floating void rings between them
		for _, x in { -0.16, 0.16 } do
			b.Box(Vector3.new(0.1, 0.2, 2.2), at(x, 0.32, -2.45), obsidian, Enum.Material.Glass, 0.2)
		end
		for i = 0, 3 do
			b.Cyl(0.08, 0.34, at(0, 0.32, -1.6 - i * 0.5), void, Enum.Material.Neon)
		end
		-- the voidcrystal heart in a cage on top
		local heart = b.Ball(Vector3.new(0.42, 0.42, 0.42), at(0, 0.72, -0.5), void, Enum.Material.Neon)
		for i = 0, 3 do
			local a = i * math.pi / 2
			b.Box(Vector3.new(0.05, 0.5, 0.05), at(math.cos(a) * 0.24, 0.72, -0.5 + math.sin(a) * 0.24), Color3.fromRGB(70, 60, 80), STEELMAT, 0.2)
		end
		sparkleOn(heart, void, 6)
		for i = 0, 2 do
			shard(b, at(0, 0.5, -1.2 - i * 0.4) * CFrame.Angles(0, 0, (i - 1) * 0.35), 0.12, 0.45, obsidian)
		end
		b.Box(Vector3.new(0.28, 0.65, 0.38), at(0, -0.3, -0.75) * CFrame.Angles(math.rad(10), 0, 0), void, Enum.Material.Neon) -- crystal cell
		b.Ball(Vector3.new(0.3, 0.3, 0.3), at(0, 0.32, -3.55), void, Enum.Material.Neon) -- muzzle orb
	end,
}

-- Pickaxes (v113, Config.Mining): held in the right fist, the haft runs out along -Z and the head
-- crosses it at the far end (points up and down along Y, curving back toward the hands like a real
-- pick). Muzzle = the centre of the head (chips and sparks fly from there).
local function pickPoint(b: Builder, z: number, side: number, len: number, color: Color3, mat: Enum.Material, tip: Color3?, tipMat: Enum.Material?)
	-- three segments, each bent a little further back toward the grip, then a sharp tip
	local y, zz, ang = 0.3 * side, z, 0
	local thick = 0.36
	for k = 1, 3 do
		local seg = len / 3
		ang += math.rad(11) * k
		local cf = at(0, y + side * seg / 2 * math.cos(ang), zz + seg / 2 * math.sin(ang)) * CFrame.Angles(side * ang, 0, 0)
		b.Box(Vector3.new(thick * 0.9, seg + 0.04, thick), cf, color, mat, if mat == STEELMAT then 0.1 else 0)
		y += side * seg * math.cos(ang)
		zz += seg * math.sin(ang)
		thick *= 0.82
	end
	local tipCf = at(0, y + side * 0.22, zz + 0.05) * CFrame.Angles(side * (ang + math.rad(10)), 0, 0) * (if side > 0 then CFrame.identity else CFrame.Angles(math.pi, 0, 0))
	b.Wedge(Vector3.new(thick * 0.9, 0.46, thick), tipCf * CFrame.new(0, 0, -thick * 0.25) , tip or color, tipMat or mat)
	b.Wedge(Vector3.new(thick * 0.9, 0.46, thick), tipCf * CFrame.new(0, 0, thick * 0.25) * CFrame.Angles(0, math.pi, 0), tip or color, tipMat or mat)
end

local PICK_Z = -2.85
local function pickHaft(b: Builder, color: Color3, mat: Enum.Material, grip: Color3, gripMat: Enum.Material)
	b.Cyl(3.4, 0.26, at(0, 0, -1.25), color, mat) -- haft
	b.Cyl(1.1, 0.31, at(0, 0, 0.05), grip, gripMat) -- grip wrap
	b.Cyl(0.12, 0.34, at(0, 0, 0.62), Color3.fromRGB(40, 30, 24), Enum.Material.Wood) -- butt knob
	for i = 0, 3 do
		b.Cyl(0.04, 0.33, at(0, 0, -0.4 + i * 0.28), Color3.fromRGB(30, 24, 20), Enum.Material.Fabric) -- wrap ridges
	end
end

DEFS.StonePick = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, -1.5, PICK_Z + 0.35), -- the striking tip
	Build = function(b)
		local stick = Color3.fromRGB(120, 86, 52)
		b.Cyl(3.4, 0.28, at(0, 0, -1.25) * CFrame.Angles(0, math.rad(2), 0), stick, Enum.Material.Wood)
		b.Cyl(1.0, 0.32, at(0, 0, 0.05), Color3.fromRGB(150, 120, 80), Enum.Material.Fabric)
		b.Box(Vector3.new(0.12, 0.25, 0.12), at(0.12, 0.1, -1.6) * CFrame.Angles(0, 0, 0.5), stick, Enum.Material.Wood) -- twig stub
		-- a chipped flint head lashed on with rope
		local rock = Color3.fromRGB(118, 112, 108)
		b.Box(Vector3.new(0.5, 0.9, 0.62), at(0, 0, PICK_Z), rock, Enum.Material.Slate)
		b.Wedge(Vector3.new(0.44, 0.85, 0.5), at(0, 0.85, PICK_Z + 0.06), rock, Enum.Material.Slate)
		b.Wedge(Vector3.new(0.44, 0.7, 0.5), at(0, -0.78, PICK_Z + 0.06) * CFrame.Angles(math.pi, 0, 0), rock, Enum.Material.Slate)
		for i = -1, 1 do
			b.Box(Vector3.new(0.56, 0.09, 0.68), at(0, i * 0.22, PICK_Z) * CFrame.Angles(0, 0, i * 0.3), Color3.fromRGB(200, 175, 120), Enum.Material.Fabric) -- lashing
		end
	end,
}

DEFS.IronPick = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, -1.5, PICK_Z + 0.35), -- the striking tip
	Build = function(b)
		pickHaft(b, Color3.fromRGB(150, 105, 62), Enum.Material.Wood, Color3.fromRGB(90, 55, 35), Enum.Material.Leather)
		b.Box(Vector3.new(0.46, 0.7, 0.62), at(0, 0, PICK_Z), Color3.fromRGB(95, 98, 104), STEELMAT, 0.1) -- eye collar
		b.Cyl(0.16, 0.36, at(0, 0, PICK_Z + 0.42), Color3.fromRGB(95, 98, 104), STEELMAT, 0.1) -- wedge ring
		pickPoint(b, PICK_Z, 1, 1.2, Color3.fromRGB(175, 180, 188), STEELMAT)
		pickPoint(b, PICK_Z, -1, 1.5, Color3.fromRGB(175, 180, 188), STEELMAT)
		b.Box(Vector3.new(0.48, 0.12, 0.5), at(0, 0.3, PICK_Z), Color3.fromRGB(60, 62, 66), STEELMAT) -- rivet band
	end,
}

local function crystalPick(haft: Color3, haftMat: Enum.Material, grip: Color3, collar: Color3, metal: Color3, gem: Color3, glow: Color3, sparkle: number?)
	return {
		Hold = "Gadget",
		Muzzle = Vector3.new(0, -1.5, PICK_Z + 0.35), -- the striking tip
		Build = function(b)
			pickHaft(b, haft, haftMat, grip, Enum.Material.Leather)
			for i = 0, 2 do
				b.Cyl(0.06, 0.3, at(0, 0, -1.0 - i * 0.55), collar, STEELMAT, 0.2) -- bands up the haft
			end
			b.Box(Vector3.new(0.5, 0.78, 0.66), at(0, 0, PICK_Z), collar, STEELMAT, 0.15)
			pickPoint(b, PICK_Z, 1, 1.25, metal, STEELMAT, gem, Enum.Material.Glass)
			pickPoint(b, PICK_Z, -1, 1.55, metal, STEELMAT, gem, Enum.Material.Glass)
			-- crystal edge along the front of the head + a gem set in the collar
			b.Box(Vector3.new(0.14, 2.0, 0.14), at(0, 0.1, PICK_Z - 0.36), glow, Enum.Material.Neon)
			local core = b.Ball(Vector3.new(0.42, 0.42, 0.42), at(0.24, 0, PICK_Z), gem, Enum.Material.Glass, 0.2)
			b.Ball(Vector3.new(0.24, 0.24, 0.24), at(0.27, 0, PICK_Z), glow, Enum.Material.Neon)
			b.Ball(Vector3.new(0.42, 0.42, 0.42), at(-0.24, 0, PICK_Z), gem, Enum.Material.Glass, 0.2)
			if sparkle then
				sparkleOn(core, glow, sparkle)
			end
		end,
	}
end

DEFS.SapphirePick = crystalPick(Color3.fromRGB(60, 48, 40), Enum.Material.Wood, Color3.fromRGB(35, 45, 80), Color3.fromRGB(70, 80, 110), Color3.fromRGB(150, 165, 190), Color3.fromRGB(60, 120, 255), Color3.fromRGB(120, 180, 255))
DEFS.AmethystPick = crystalPick(Color3.fromRGB(45, 32, 55), Enum.Material.Wood, Color3.fromRGB(60, 30, 80), Color3.fromRGB(90, 70, 110), Color3.fromRGB(150, 120, 175), Color3.fromRGB(170, 80, 245), Color3.fromRGB(215, 145, 255), 3)
DEFS.SunstonePick = crystalPick(Color3.fromRGB(200, 150, 60), Enum.Material.Wood, Color3.fromRGB(110, 60, 30), Color3.fromRGB(210, 160, 60), Color3.fromRGB(240, 200, 100), Color3.fromRGB(255, 190, 40), Color3.fromRGB(255, 235, 140), 6)

DEFS.VoidPick = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, -1.5, PICK_Z + 0.35), -- the striking tip
	Build = function(b)
		local obsidian = Color3.fromRGB(28, 20, 36)
		local void = Color3.fromRGB(255, 70, 180)
		pickHaft(b, obsidian, Enum.Material.Glass, Color3.fromRGB(50, 20, 50), Enum.Material.Leather)
		b.Box(Vector3.new(0.06, 0.06, 2.4), at(0.13, 0, -1.6), void, Enum.Material.Neon) -- glowing veins
		b.Box(Vector3.new(0.06, 0.06, 2.4), at(-0.13, 0, -1.6), void, Enum.Material.Neon)
		b.Box(Vector3.new(0.55, 0.85, 0.7), at(0, 0, PICK_Z), obsidian, Enum.Material.Glass, 0.2)
		pickPoint(b, PICK_Z, 1, 1.4, obsidian, Enum.Material.Glass, void, Enum.Material.Neon)
		pickPoint(b, PICK_Z, -1, 1.75, obsidian, Enum.Material.Glass, void, Enum.Material.Neon)
		-- jagged void shards sticking out of the collar
		for i, a in { -0.6, 0.5, 2.6 } do
			b.Wedge(Vector3.new(0.12, 0.55, 0.3), at(0, math.sin(a) * 0.3, PICK_Z + math.cos(a) * 0.45) * CFrame.Angles(a, 0, 0), if i == 2 then void else obsidian, if i == 2 then Enum.Material.Neon else Enum.Material.Glass)
		end
		local core = b.Ball(Vector3.new(0.5, 0.5, 0.5), at(0, 0, PICK_Z - 0.38), void, Enum.Material.Neon)
		sparkleOn(core, void, 8)
		local l = Instance.new("PointLight")
		l.Color = void
		l.Range = 8
		l.Brightness = 1
		l.Parent = core
	end,
}

-- Fishing rods (v107): held in the right fist, pole runs out along -Z. Muzzle = the rod tip (the line
-- starts there).
local function fishingRod(pole: Color3, poleMat: Enum.Material, grip: Color3, reel: Color3, accent: Color3?, accentMat: Enum.Material?)
	return {
		Hold = "Gadget",
		Muzzle = Vector3.new(0, 0, -6.9),
		Build = function(b)
			b.Cyl(1.3, 0.24, at(0, 0, 0.15), grip, Enum.Material.Fabric) -- cork grip
			b.Cyl(0.12, 0.3, at(0, 0, -0.55), STEEL, STEELMAT, 0.2) -- ferrule
			b.Cyl(3.2, 0.16, at(0, 0, -2.2), pole, poleMat) -- butt section
			b.Cyl(3.0, 0.1, at(0, 0, -5.3), pole:Lerp(Color3.new(1, 1, 1), 0.08), poleMat) -- tip section
			-- reel under the grip
			b.Cyl(0.18, 0.55, at(0, -0.38, 0.05) * CFrame.Angles(0, math.rad(90), 0), reel, STEELMAT, 0.15)
			b.Box(Vector3.new(0.08, 0.3, 0.12), at(0, -0.18, 0.05), DARK)
			b.Box(Vector3.new(0.3, 0.06, 0.06), at(0.22, -0.38, 0.05), DARK) -- crank
			b.Ball(Vector3.new(0.12, 0.12, 0.12), at(0.36, -0.46, 0.05), accent or ORANGE, accentMat)
			-- line guides
			for i, z in { -1.6, -3.2, -4.6, -5.9 } do
				b.Cyl(0.05, 0.16 - i * 0.02, at(0, 0.1, z) * CFrame.Angles(math.rad(90), 0, 0), STEEL, STEELMAT)
			end
			if accent then
				b.Ball(Vector3.new(0.22, 0.22, 0.22), at(0, 0, -6.85), accent, accentMat or Enum.Material.Neon) -- glowing tip
				b.Cyl(0.15, 0.2, at(0, 0, -1.0), accent, accentMat or Enum.Material.Neon)
			end
		end,
	}
end
DEFS.ReedRod = fishingRod(Color3.fromRGB(170, 190, 90), Enum.Material.Wood, Color3.fromRGB(150, 110, 70), Color3.fromRGB(150, 150, 140))
DEFS.BoneRod = fishingRod(Color3.fromRGB(240, 232, 210), Enum.Material.Marble, Color3.fromRGB(120, 85, 55), Color3.fromRGB(200, 190, 170), Color3.fromRGB(240, 232, 210), Enum.Material.Marble)
DEFS.ObsidianRod = fishingRod(Color3.fromRGB(45, 40, 55), Enum.Material.Glass, Color3.fromRGB(90, 60, 45), Color3.fromRGB(110, 100, 130), EMBER)
DEFS.AmberRod = fishingRod(Color3.fromRGB(240, 150, 30), Enum.Material.Glass, Color3.fromRGB(110, 75, 45), Color3.fromRGB(255, 200, 70), Color3.fromRGB(255, 190, 60))
DEFS.LeviathanRod = fishingRod(Color3.fromRGB(40, 140, 170), Enum.Material.SmoothPlastic, Color3.fromRGB(35, 55, 75), Color3.fromRGB(255, 210, 80), TIDE)

-- Throwables / heals / placeables (v92): each has its own look ---------------------------------------
DEFS.Flashbang = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0, -0.6),
	Build = function(b)
		b.Cyl(0.85, 0.42, at(0, 0, -0.3) * CFrame.Angles(math.rad(90), 0, 0), Color3.fromRGB(225, 225, 220), STEELMAT, 0.1)
		for i = 0, 3 do
			b.Box(Vector3.new(0.44, 0.5, 0.06), at(0, 0.0, -0.3) * CFrame.Angles(0, i * math.rad(45), 0), DARK) -- vent slots
		end
		b.Cyl(0.1, 0.46, at(0, 0.35, -0.3) * CFrame.Angles(math.rad(90), 0, 0), Color3.fromRGB(255, 200, 40)) -- yellow band
		b.Cyl(0.18, 0.3, at(0, 0.5, -0.3) * CFrame.Angles(math.rad(90), 0, 0), STEEL, STEELMAT, 0.2) -- fuse
		b.Box(Vector3.new(0.08, 0.55, 0.1), at(0.2, 0.3, -0.3) * CFrame.Angles(0, 0, math.rad(-8)), STEEL, STEELMAT) -- spoon
		b.Cyl(0.03, 0.24, at(-0.2, 0.56, -0.3), STEEL, STEELMAT) -- pin ring
	end,
}
DEFS.SmokeBomb = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0, -0.6),
	Build = function(b)
		b.Cyl(0.95, 0.46, at(0, 0, -0.3) * CFrame.Angles(math.rad(90), 0, 0), Color3.fromRGB(90, 100, 80), STEELMAT, 0.05)
		b.Cyl(0.14, 0.48, at(0, 0.28, -0.3) * CFrame.Angles(math.rad(90), 0, 0), Color3.fromRGB(220, 220, 220)) -- white band
		b.Cyl(0.14, 0.48, at(0, -0.28, -0.3) * CFrame.Angles(math.rad(90), 0, 0), Color3.fromRGB(220, 220, 220))
		for i = 0, 3 do
			b.Cyl(0.06, 0.08, at(0, -0.49, -0.3) * CFrame.Angles(0, i * math.rad(90), 0) * CFrame.new(0.13, 0, 0) * CFrame.Angles(math.rad(90), 0, 0), DARK) -- bottom vent holes
		end
		b.Cyl(0.16, 0.3, at(0, 0.55, -0.3) * CFrame.Angles(math.rad(90), 0, 0), STEEL, STEELMAT, 0.2)
		b.Box(Vector3.new(0.08, 0.6, 0.1), at(0.22, 0.3, -0.3), STEEL, STEELMAT)
		b.Cyl(0.03, 0.24, at(-0.2, 0.6, -0.3), STEEL, STEELMAT)
	end,
}
DEFS.TarGrenade = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0, -0.6),
	Build = function(b)
		b.Ball(Vector3.new(0.6, 0.6, 0.6), at(0, 0, -0.3), Color3.fromRGB(20, 16, 16), Enum.Material.Glass, 0.15) -- glass bulb of tar
		b.Cyl(0.2, 0.34, at(0, 0.32, -0.3) * CFrame.Angles(math.rad(90), 0, 0), Color3.fromRGB(110, 80, 50), Enum.Material.Wood) -- cork neck
		b.Cyl(0.12, 0.62, at(0, 0, -0.3) * CFrame.Angles(math.rad(90), 0, 0), Color3.fromRGB(120, 100, 70), Enum.Material.Fabric) -- twine band
		b.Box(Vector3.new(0.05, 0.3, 0.05), at(0, 0.55, -0.3), Color3.fromRGB(200, 180, 140), Enum.Material.Fabric) -- wick
		b.Ball(Vector3.new(0.1, 0.1, 0.1), at(0, 0.72, -0.3), ORANGE, Enum.Material.Neon)
	end,
}
DEFS.Bandage = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0, -0.6),
	Build = function(b)
		b.Cyl(0.42, 0.55, at(0, 0, -0.3) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(240, 238, 228), Enum.Material.Fabric) -- roll
		b.Cyl(0.44, 0.18, at(0, 0, -0.3) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(200, 196, 186), Enum.Material.Fabric) -- core
		b.Box(Vector3.new(0.4, 0.03, 0.6), at(0, -0.26, -0.65), Color3.fromRGB(240, 238, 228), Enum.Material.Fabric) -- loose tail
		b.Box(Vector3.new(0.12, 0.04, 0.3), at(0, -0.27, -0.85), Color3.fromRGB(220, 50, 50)) -- red cross stripe
	end,
}
DEFS.MedSyringe = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0, -1.2),
	Build = function(b)
		b.Cyl(0.7, 0.2, at(0, 0, -0.45), Color3.fromRGB(230, 235, 240), Enum.Material.Glass, 0.1) -- barrel
		b.Cyl(0.55, 0.14, at(0, 0, -0.45), Color3.fromRGB(230, 50, 60), Enum.Material.Neon) -- red serum
		b.Cyl(0.06, 0.4, at(0, 0, -0.05), DARK) -- finger flange
		b.Cyl(0.35, 0.06, at(0, 0, 0.15), Color3.fromRGB(200, 200, 205), STEELMAT) -- plunger rod
		b.Cyl(0.05, 0.22, at(0, 0, 0.34), DARK) -- thumb pad
		b.Cyl(0.35, 0.03, at(0, 0, -0.98), Color3.fromRGB(220, 225, 230), STEELMAT, 0.4) -- needle
		b.Cyl(0.08, 0.1, at(0, 0, -0.82), ORANGE) -- hub
	end,
}
DEFS.Adrenaline = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0, -0.9),
	Build = function(b)
		b.Cyl(0.9, 0.28, at(0, 0, -0.35), Color3.fromRGB(255, 200, 40), STEELMAT) -- auto-injector pen
		b.Cyl(0.12, 0.3, at(0, 0, -0.85), ORANGE) -- tip cap
		b.Cyl(0.2, 0.3, at(0, 0, 0.15), Color3.fromRGB(40, 140, 255)) -- safety cap
		b.Box(Vector3.new(0.29, 0.06, 0.3), at(0, 0.1, -0.4), DARK) -- label
	end,
}
DEFS.MeatBait = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0, -0.7),
	Build = function(b)
		b.Ball(Vector3.new(0.75, 0.55, 0.9), at(0, 0, -0.35), Color3.fromRGB(170, 50, 50), Enum.Material.SmoothPlastic)
		b.Ball(Vector3.new(0.55, 0.35, 0.6), at(0.1, 0.18, -0.3), Color3.fromRGB(230, 200, 190), Enum.Material.SmoothPlastic) -- fat
		b.Cyl(0.8, 0.14, at(0, 0.05, -0.35), BONE, Enum.Material.Limestone) -- bone
		b.Ball(Vector3.new(0.2, 0.2, 0.2), at(0, 0.05, 0.05), BONE, Enum.Material.Limestone)
		b.Ball(Vector3.new(0.2, 0.2, 0.2), at(0, 0.05, -0.75), BONE, Enum.Material.Limestone)
	end,
}
DEFS.FernBundle = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0, -0.9),
	Build = function(b)
		for i = 0, 4 do
			b.Box(Vector3.new(0.3, 0.04, 1.1), at((i - 2) * 0.08, 0.05, -0.55) * CFrame.Angles(math.rad(-8), math.rad((i - 2) * 9), 0), Color3.fromRGB(70, 150, 60), Enum.Material.Grass)
		end
		b.Cyl(0.15, 0.3, at(0, 0, -0.05), Color3.fromRGB(140, 110, 70), Enum.Material.Fabric) -- twine
	end,
}
DEFS.TripwireSnare = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0, -0.7),
	Build = function(b)
		b.Cyl(0.18, 0.6, at(0, 0, -0.3) * CFrame.Angles(math.rad(90), 0, 0), Color3.fromRGB(140, 120, 90), Enum.Material.Fabric) -- coiled rope
		b.Cyl(0.18, 0.42, at(0, 0.12, -0.3) * CFrame.Angles(math.rad(90), 0, 0), Color3.fromRGB(120, 100, 75), Enum.Material.Fabric)
		b.Box(Vector3.new(0.08, 0.5, 0.08), at(0.32, 0.1, -0.3), WOOD, Enum.Material.Wood) -- stake
		b.Wedge(Vector3.new(0.08, 0.16, 0.08), at(0.32, -0.2, -0.3) * CFrame.Angles(math.rad(180), 0, 0), STEEL, STEELMAT)
	end,
}
DEFS.FencePost = {
	-- folded shock rod: pole, coil and the orb, carried like a baton
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0, -1.9),
	Build = function(b)
		b.Cyl(1.8, 0.2, at(0, 0, -0.7), Color3.fromRGB(70, 72, 76), STEELMAT)
		for i = 0, 2 do
			b.Cyl(0.08, 0.36, at(0, 0, -0.55 - i * 0.1), Color3.fromRGB(235, 228, 210)) -- insulators
		end
		for i = 0, 4 do
			b.Cyl(0.05, 0.3, at(0, 0, -1.25 - i * 0.07), Color3.fromRGB(190, 110, 60), Enum.Material.Metal) -- copper coil
		end
		b.Ball(Vector3.new(0.34, 0.34, 0.34), at(0, 0, -1.7), Color3.fromRGB(110, 220, 255), Enum.Material.Neon)
		b.Box(Vector3.new(0.4, 0.35, 0.4), at(0, 0, 0.25), OLIVE, Enum.Material.CorrodedMetal) -- capacitor
		b.Box(Vector3.new(0.42, 0.08, 0.42), at(0, 0.1, 0.25), Color3.fromRGB(240, 190, 40))
	end,
}
DEFS.AutoTurret = {
	-- folded turret in its carry case
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0.2, -1.0),
	Build = function(b)
		b.Box(Vector3.new(0.7, 0.55, 1.1), at(0, 0, -0.45), OLIVE, Enum.Material.CorrodedMetal) -- case
		b.Box(Vector3.new(0.72, 0.08, 1.12), at(0, 0.1, -0.45), Color3.fromRGB(240, 190, 40)) -- hazard band
		b.Box(Vector3.new(0.3, 0.1, 0.12), at(0, 0.34, -0.45), DARK) -- handle
		for _, x in { -0.1, 0.1 } do
			b.Cyl(0.6, 0.1, at(x, 0.12, -1.15), DARK, STEELMAT) -- barrel stubs poking out
		end
		b.Ball(Vector3.new(0.14, 0.14, 0.14), at(0.25, 0.2, -1.0), Color3.fromRGB(255, 50, 40), Enum.Material.Neon) -- sensor
		for _, x in { -0.28, 0.28 } do
			b.Box(Vector3.new(0.08, 0.5, 0.08), at(x, -0.15, 0.05) * CFrame.Angles(math.rad(25), 0, 0), DARK, STEELMAT) -- folded legs
		end
	end,
}
DEFS.NightVision = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0, -0.7),
	Build = function(b)
		b.Box(Vector3.new(0.9, 0.45, 0.45), at(0, 0, -0.3), DARK)
		b.Cyl(0.35, 0.28, at(-0.22, 0, -0.65), Color3.fromRGB(80, 255, 80), Enum.Material.Neon)
		b.Cyl(0.35, 0.28, at(0.22, 0, -0.65), Color3.fromRGB(80, 255, 80), Enum.Material.Neon)
	end,
}
DEFS.ScentMask = {
	Hold = "Gadget",
	Muzzle = Vector3.new(0, 0, -0.7),
	Build = function(b)
		b.Box(Vector3.new(0.8, 0.8, 0.4), at(0, 0, -0.3), OLIVE)
		b.Cyl(0.4, 0.4, at(0, -0.2, -0.6), STEEL, STEELMAT)
	end,
}

local CONSUMABLE_COLORS = {
	Bandage = Color3.fromRGB(240, 240, 230), MedSyringe = Color3.fromRGB(220, 60, 60), Adrenaline = Color3.fromRGB(255, 200, 40),
	MeatBait = Color3.fromRGB(170, 50, 50), FernBundle = Color3.fromRGB(70, 140, 60), SmokeBomb = Color3.fromRGB(150, 150, 150),
	Flashbang = Color3.fromRGB(230, 230, 230), TarGrenade = Color3.fromRGB(20, 18, 18), TripwireSnare = Color3.fromRGB(140, 120, 90),
	FencePost = Color3.fromRGB(110, 220, 255), AutoTurret = OLIVE, Pickaxe = STEEL, FossilBrush = WOOD,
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

local function builderFor(handle: BasePart, model: Model): Builder
	local function base(class: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, refl: number?)
		local p = Instance.new(class) :: BasePart
		p.Size = size
		p.CFrame = handle.CFrame * cf
		p.Color = color
		p.Material = mat or Enum.Material.SmoothPlastic
		p.Reflectance = refl or 0
		-- steel parts get the painted gunmetal texture (worn edges, brushed grain)
		if mat == STEELMAT then
			p.MaterialVariant = "PH_GunMetal"
		end
		return finishPart(p, handle, model)
	end
	return {
		Box = function(size, cf, color, mat, refl)
			return base("Part", size, cf, color, mat, refl)
		end,
		Cyl = function(length, diameter, cf, color, mat, refl)
			local p = base("Part", Vector3.new(length, diameter, diameter), cf * CFrame.Angles(0, math.rad(90), 0), color, mat, refl)
			p.Shape = Enum.PartType.Cylinder
			return p
		end,
		Ball = function(size, cf, color, mat, refl)
			local p = base("Part", size, cf, color, mat, refl)
			p.Shape = Enum.PartType.Ball
			return p
		end,
		Wedge = function(size, cf, color, mat)
			return base("WedgePart", size, cf, color, mat)
		end,
	}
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
		return FishModels.Build(id)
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

	local b = builderFor(handle, model)
	-- v114: the Pickaxe / Fishing Rod tools look like the iron pick / reed rod in menus (in your
	-- hands they show the one you picked: WeaponService.ToolModelId)
	local def = DEFS[id] or (if id == "Pickaxe" then DEFS.IronPick elseif id == "FishingRod" then DEFS.ReedRod else nil)
	if def then
		def.Build(b)
		model:SetAttribute("Hold", def.Hold)
	elseif GRENADES[id] then
		local color = CONSUMABLE_COLORS[id]
		b.Cyl(0.8, 0.5, at(0, 0, -0.3) * CFrame.Angles(math.rad(90), 0, 0), color, Enum.Material.SmoothPlastic)
		b.Cyl(0.15, 0.3, at(0, 0.45, -0.3) * CFrame.Angles(math.rad(90), 0, 0), STEEL, STEELMAT, 0.2) -- fuse
		b.Box(Vector3.new(0.1, 0.5, 0.12), at(0.18, 0.2, -0.3), STEEL, STEELMAT) -- spoon
		b.Cyl(0.04, 0.26, at(-0.2, 0.5, -0.3), STEEL, STEELMAT) -- pin ring
		b.Box(Vector3.new(0.52, 0.1, 0.52), at(0, 0.05, -0.3), ORANGE)
		model:SetAttribute("Hold", "Gadget")
	else
		-- generic consumable / pouch
		local color = CONSUMABLE_COLORS[id] or ORANGE
		b.Ball(Vector3.new(0.7, 0.7, 0.7), at(0, 0, -0.3), color, Enum.Material.SmoothPlastic)
		b.Box(Vector3.new(0.75, 0.15, 0.75), at(0, 0.2, -0.3), ORANGE)
		model:SetAttribute("Hold", "Gadget")
	end
	local muzzle = Instance.new("Attachment")
	muzzle.Name = "Muzzle"
	muzzle.Position = if def then def.Muzzle else Vector3.new(0, 0, -0.8)
	muzzle.Parent = handle
	if def and def.Foregrip then
		local fg = Instance.new("Attachment")
		fg.Name = "Foregrip"
		fg.Position = def.Foregrip
		fg.Parent = handle
	end
	return model
end

return ItemModels
