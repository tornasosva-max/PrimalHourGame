-- RunItems (v174): the things you carry in a survival run, as small models: logs, amber chunks, scrap, seeds,
-- batteries and (v175) junk from lost houses, meat and the things creatures drop. The server drops them in the world, the client uses
-- the same models as pictures in the sack. Names and numbers: Config.Survival.Items.
-- Every model is one solid "Root" part with a few light bits welded on.

local RunItems = {}

local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local C3 = Color3.fromRGB
local SMOOTH, NEON, METAL = Enum.Material.SmoothPlastic, Enum.Material.Neon, Enum.Material.Metal

type Bit = { Size: Vector3, At: CFrame, Color: Color3, Material: Enum.Material? }

local BLACK, DARK, STEEL, SILVER, CREAM = C3(34, 36, 48), C3(62, 68, 84), C3(122, 132, 150), C3(196, 204, 218), C3(240, 234, 220)

-- a piece of meat: s = how big, raw or cooked
local function meat(s: number, cooked: boolean): any
	local flesh = if cooked then C3(150, 82, 40) else C3(214, 62, 62)
	local edge = if cooked then C3(98, 50, 26) else C3(255, 170, 160)
	local bits = {
		{ Size = V(1.5, 0.5, 1.9) * s, At = CF(0, 0.05 * s, 0), Color = edge },
		{ Size = V(1.2, 0.74, 1.1) * s, At = CF(0.1 * s, 0, 0.1 * s) * ANG(0, 0.4, 0), Color = flesh },
		{ Size = V(0.42, 0.42, 1.5) * s, At = CF(0, 0, 1.4 * s), Color = CREAM }, -- the bone
		{ Size = V(0.8, 0.44, 0.4) * s, At = CF(0, 0, 2.15 * s), Color = CREAM },
	}
	if cooked then
		for k = -1, 1 do -- grill stripes
			table.insert(bits, { Size = V(1.34, 0.1, 0.18) * s, At = CF(0, 0.36 * s, k * 0.5 * s) * ANG(0, 0.5, 0), Color = C3(58, 30, 18) })
		end
	end
	return { Root = { Size = V(1.7, 0.66, 1.7) * s, At = CF(), Color = flesh }, Bits = bits }
end

local DEFS: { [string]: { Root: Bit, Bits: { Bit } } } = {
	MeatS = meat(0.62, false), MeatM = meat(1, false), MeatL = meat(1.65, false),
	CookedS = meat(0.62, true), CookedM = meat(1, true), CookedL = meat(1.65, true),
	BigWood = {
		Root = { Size = V(1.9, 1.9, 5), At = CF(), Color = C3(136, 86, 48) },
		Bits = {
			{ Size = V(2.4, 1.2, 4.6), At = CF(), Color = C3(116, 72, 40) },
			{ Size = V(1.2, 2.4, 4.6), At = CF(), Color = C3(116, 72, 40) },
			{ Size = V(1.5, 1.5, 5.14), At = CF(), Color = C3(232, 188, 124) },
			{ Size = V(0.8, 0.8, 5.2), At = CF(), Color = C3(190, 140, 84) },
			{ Size = V(0.5, 1, 0.5), At = CF(0.7, 1.4, -1) * ANG(0, 0, -0.5), Color = C3(96, 62, 36) },
			{ Size = V(0.9, 0.4, 1), At = CF(1.1, 1.9, -1) * ANG(0, 0, -0.5), Color = C3(96, 180, 70) },
		},
	},
	FuelCan = {
		Root = { Size = V(1.7, 2.1, 0.9), At = CF(), Color = C3(222, 52, 44) },
		Bits = {
			{ Size = V(1.3, 0.24, 0.96), At = CF(0, 0.2, 0) * ANG(0, 0, 0.7), Color = C3(255, 200, 40) },
			{ Size = V(1.3, 0.24, 0.98), At = CF(0, 0.2, 0) * ANG(0, 0, -0.7), Color = C3(255, 200, 40) },
			{ Size = V(1.1, 0.3, 0.4), At = CF(-0.2, 1.45, 0), Color = BLACK },
			{ Size = V(0.4, 0.8, 0.4), At = CF(0.8, 1.25, 0) * ANG(0, 0, -0.6), Color = BLACK },
		},
	},
	Pan = {
		Root = { Size = V(1.9, 0.36, 1.9), At = CF(), Color = DARK, Material = METAL },
		Bits = {
			{ Size = V(1.5, 0.3, 2.2), At = CF(0, 0.08, 0), Color = DARK }, { Size = V(2.2, 0.3, 1.5), At = CF(0, 0.08, 0), Color = DARK },
			{ Size = V(1.6, 0.1, 1.6), At = CF(0, 0.22, 0), Color = BLACK },
			{ Size = V(0.4, 0.3, 1.9), At = CF(0, 0.12, 1.8), Color = C3(196, 78, 50) },
		},
	},
	Chair = {
		Root = { Size = V(1.8, 0.3, 1.8), At = CF(), Color = C3(196, 146, 90) },
		Bits = {
			{ Size = V(1.8, 0.7, 0.24), At = CF(0, 1.7, 0.78), Color = C3(196, 146, 90) }, { Size = V(1.8, 0.4, 0.22), At = CF(0, 0.9, 0.78), Color = C3(176, 124, 74) },
			{ Size = V(0.28, 3.2, 0.28), At = CF(-0.76, 0.5, 0.78), Color = C3(150, 98, 56) }, { Size = V(0.28, 3.2, 0.28), At = CF(0.76, 0.5, 0.78), Color = C3(150, 98, 56) },
			{ Size = V(0.28, 1.1, 0.28), At = CF(-0.76, -0.6, -0.76), Color = C3(150, 98, 56) }, { Size = V(0.28, 1.1, 0.28), At = CF(0.76, -0.6, -0.76), Color = C3(150, 98, 56) },
		},
	},
	Tire = {
		Root = { Size = V(2.2, 0.9, 1.3), At = CF(), Color = BLACK },
		Bits = {
			{ Size = V(1.3, 0.9, 2.2), At = CF(), Color = BLACK }, { Size = V(1.84, 0.88, 1.84), At = CF(), Color = C3(44, 46, 58) },
			{ Size = V(1.1, 0.94, 1.1), At = CF(), Color = SILVER, Material = METAL }, { Size = V(0.5, 1, 0.5), At = CF(), Color = DARK },
		},
	},
	Radio = {
		Root = { Size = V(2.2, 1.3, 0.8), At = CF(), Color = C3(226, 74, 60) },
		Bits = {
			{ Size = V(0.8, 0.8, 0.1), At = CF(-0.55, -0.1, -0.42), Color = BLACK }, { Size = V(0.8, 0.4, 0.1), At = CF(0.55, 0.15, -0.42), Color = C3(255, 224, 130), Material = NEON },
			{ Size = V(0.24, 0.24, 0.14), At = CF(0.35, -0.35, -0.42), Color = CREAM }, { Size = V(0.24, 0.24, 0.14), At = CF(0.75, -0.35, -0.42), Color = CREAM },
			{ Size = V(0.1, 1.5, 0.1), At = CF(0.85, 1.2, 0.2) * ANG(0, 0, -0.35), Color = SILVER }, { Size = V(1.4, 0.18, 0.3), At = CF(-0.2, 0.95, 0), Color = BLACK },
		},
	},
	Fan = {
		Root = { Size = V(1.4, 0.4, 1.4), At = CF(0, 0, 0), Color = C3(70, 190, 180) },
		Bits = {
			{ Size = V(0.3, 1.2, 0.3), At = CF(0, 0.7, 0), Color = CREAM }, { Size = V(0.6, 0.6, 0.7), At = CF(0, 1.7, 0.1), Color = C3(70, 190, 180) },
			{ Size = V(2, 0.5, 0.12), At = CF(0, 1.7, -0.35), Color = SILVER }, { Size = V(0.5, 2, 0.12), At = CF(0, 1.7, -0.36), Color = SILVER },
			{ Size = V(1.6, 1.6, 0.06), At = CF(0, 1.7, -0.3) * ANG(0, 0, 0.78), Color = CREAM },
		},
	},
	Sheet = {
		Root = { Size = V(2.8, 0.24, 2), At = CF(), Color = STEEL, Material = METAL },
		Bits = {
			{ Size = V(0.3, 0.34, 2), At = CF(-0.9, 0.05, 0), Color = SILVER, Material = METAL }, { Size = V(0.3, 0.34, 2), At = CF(0, 0.05, 0), Color = SILVER, Material = METAL },
			{ Size = V(0.3, 0.34, 2), At = CF(0.9, 0.05, 0), Color = SILVER, Material = METAL }, { Size = V(0.8, 0.28, 0.7), At = CF(1.05, 0.02, 0.7), Color = C3(176, 98, 54) },
		},
	},
	Microwave = {
		Root = { Size = V(2.6, 1.6, 1.7), At = CF(), Color = CREAM },
		Bits = {
			{ Size = V(1.7, 1.2, 0.1), At = CF(-0.35, 0, -0.86), Color = BLACK }, { Size = V(1.3, 0.8, 0.1), At = CF(-0.35, 0, -0.9), Color = C3(90, 150, 170) },
			{ Size = V(0.5, 0.3, 0.1), At = CF(0.88, 0.45, -0.87), Color = C3(110, 255, 140), Material = NEON },
			{ Size = V(0.4, 0.4, 0.14), At = CF(0.88, -0.2, -0.87), Color = DARK }, { Size = V(0.12, 1, 0.16), At = CF(0.46, 0, -0.93), Color = SILVER },
		},
	},
	TV = {
		Root = { Size = V(2.6, 2, 1.5), At = CF(), Color = C3(150, 98, 56) },
		Bits = {
			{ Size = V(1.8, 1.5, 0.1), At = CF(-0.25, 0.02, -0.76), Color = BLACK }, { Size = V(1.5, 1.2, 0.1), At = CF(-0.25, 0.02, -0.8), Color = C3(120, 200, 235) },
			{ Size = V(0.3, 0.3, 0.16), At = CF(0.98, 0.45, -0.78), Color = CREAM }, { Size = V(0.3, 0.3, 0.16), At = CF(0.98, 0, -0.78), Color = CREAM },
			{ Size = V(0.1, 1.5, 0.1), At = CF(-0.35, 1.6, 0) * ANG(0, 0, 0.5), Color = SILVER }, { Size = V(0.1, 1.5, 0.1), At = CF(0.35, 1.6, 0) * ANG(0, 0, -0.5), Color = SILVER },
		},
	},
	Washer = {
		Root = { Size = V(2.6, 3, 2.4), At = CF(), Color = CREAM },
		Bits = {
			{ Size = V(1.8, 1.2, 0.14), At = CF(0, -0.3, -1.22), Color = STEEL }, { Size = V(1.2, 1.8, 0.14), At = CF(0, -0.3, -1.22), Color = STEEL },
			{ Size = V(1.2, 1.2, 0.16), At = CF(0, -0.3, -1.25), Color = C3(90, 160, 220) },
			{ Size = V(2.6, 0.5, 0.1), At = CF(0, 1.2, -1.22), Color = SILVER }, { Size = V(0.34, 0.34, 0.2), At = CF(0.9, 1.2, -1.26), Color = BLACK },
		},
	},
	Engine = {
		Root = { Size = V(2.6, 1.5, 1.8), At = CF(), Color = DARK, Material = METAL },
		Bits = {
			{ Size = V(2.2, 0.7, 0.7), At = CF(0, 1, -0.5) * ANG(0.4, 0, 0), Color = C3(222, 62, 52) }, { Size = V(2.2, 0.7, 0.7), At = CF(0, 1, 0.5) * ANG(-0.4, 0, 0), Color = C3(222, 62, 52) },
			{ Size = V(0.3, 1.3, 1.3), At = CF(-1.45, 0, 0), Color = SILVER, Material = METAL }, { Size = V(0.8, 0.5, 0.8), At = CF(0.2, 1.5, 0), Color = SILVER, Material = METAL },
			{ Size = V(2, 0.36, 0.36), At = CF(0.1, -0.2, -1), Color = C3(176, 98, 54) },
		},
	},
	-- v179: what each wild dino drops, for the trader
	TinyFrill = { -- a little shield with two spots
		Root = { Size = V(1.5, 1, 0.3), At = CF(), Color = C3(240, 196, 104) },
		Bits = {
			{ Size = V(1.1, 0.5, 0.3), At = CF(0, 0.7, 0.05), Color = C3(240, 196, 104) }, { Size = V(1.9, 0.6, 0.26), At = CF(0, 0, 0.02), Color = C3(214, 160, 74) },
			{ Size = V(0.4, 0.44, 0.1), At = CF(-0.4, 0.1, -0.18), Color = C3(138, 90, 44) }, { Size = V(0.4, 0.44, 0.1), At = CF(0.4, 0.1, -0.18), Color = C3(138, 90, 44) },
			{ Size = V(0.9, 0.4, 0.4), At = CF(0, -0.6, 0), Color = C3(255, 242, 214) },
		},
	},
	SailFin = { -- a piece of the sail: three steps
		Root = { Size = V(0.3, 1.1, 2.2), At = CF(), Color = C3(240, 135, 60) },
		Bits = {
			{ Size = V(0.3, 0.7, 1.5), At = CF(0, 0.9, 0.05), Color = C3(240, 135, 60) }, { Size = V(0.3, 0.5, 0.7), At = CF(0, 1.4, 0.1), Color = C3(200, 98, 38) },
			{ Size = V(0.36, 0.24, 2), At = CF(0, 0.1, 0), Color = C3(255, 206, 140) }, { Size = V(0.44, 0.4, 2.4), At = CF(0, -0.65, 0), Color = C3(95, 174, 134) },
		},
	},
	NoseHorn = {
		Root = { Size = V(0.95, 0.95, 0.7), At = CF(), Color = C3(255, 244, 220) },
		Bits = {
			{ Size = V(1.15, 1.15, 0.34), At = CF(0, 0, 0.45), Color = C3(201, 103, 74) },
			{ Size = V(0.72, 0.72, 0.7), At = CF(0, 0.12, -0.62) * ANG(0.2, 0, 0), Color = C3(255, 244, 220) },
			{ Size = V(0.5, 0.5, 0.7), At = CF(0, 0.32, -1.18) * ANG(0.35, 0, 0), Color = C3(255, 250, 236) },
			{ Size = V(0.28, 0.28, 0.5), At = CF(0, 0.56, -1.64) * ANG(0.5, 0, 0), Color = C3(255, 255, 255) },
		},
	},
	RaptorFeather = {
		Root = { Size = V(0.7, 0.14, 1.7), At = CF(), Color = C3(63, 136, 160) },
		Bits = {
			{ Size = V(1, 0.12, 1), At = CF(0, 0, -0.1), Color = C3(63, 136, 160) }, { Size = V(0.7, 0.16, 0.6), At = CF(0, 0, -1), Color = C3(255, 138, 52) },
			{ Size = V(0.36, 0.14, 0.4), At = CF(0, 0, -1.4), Color = C3(255, 138, 52) }, { Size = V(0.14, 0.24, 3), At = CF(0, 0, 0.25), Color = C3(245, 236, 210) },
			{ Size = V(0.4, 0.13, 0.3), At = CF(0.3, 0, 0.7), Color = C3(36, 90, 110) },
		},
	},
	BackPlate = { -- a kite plate of a Stegosaurus
		Root = { Size = V(1.7, 1, 0.34), At = CF(), Color = C3(238, 122, 58) },
		Bits = {
			{ Size = V(1.1, 0.6, 0.34), At = CF(0, 0.8, 0), Color = C3(238, 122, 58) }, { Size = V(0.5, 0.5, 0.34), At = CF(0, 1.3, 0), Color = C3(255, 217, 160) },
			{ Size = V(0.9, 0.6, 0.34), At = CF(0, -0.75, 0), Color = C3(186, 88, 40) }, { Size = V(0.7, 1, 0.44), At = CF(0, 0.1, 0), Color = C3(255, 178, 104) },
		},
	},
	MoonFeather = {
		Root = { Size = V(0.7, 0.14, 1.7), At = CF(), Color = C3(143, 178, 234) },
		Bits = {
			{ Size = V(1.05, 0.12, 1), At = CF(0, 0, -0.1), Color = C3(196, 216, 250) }, { Size = V(0.75, 0.18, 0.6), At = CF(0, 0, -1), Color = C3(122, 232, 255), Material = NEON },
			{ Size = V(0.4, 0.16, 0.5), At = CF(0, 0, -1.45), Color = C3(190, 246, 255), Material = NEON }, { Size = V(0.14, 0.24, 3), At = CF(0, 0, 0.25), Color = C3(255, 255, 255) },
		},
	},
	HuskTooth = {
		Root = { Size = V(0.6, 0.5, 0.7), At = CF(), Color = C3(236, 226, 202) },
		Bits = {
			{ Size = V(0.7, 0.6, 0.3), At = CF(0, 0, 0.36), Color = C3(74, 64, 112) },
			{ Size = V(0.4, 0.36, 0.6), At = CF(0, -0.05, -0.5) * ANG(-0.2, 0, 0), Color = C3(246, 238, 218) },
			{ Size = V(0.22, 0.2, 0.44), At = CF(0, -0.18, -0.9) * ANG(-0.4, 0, 0), Color = C3(255, 60, 72), Material = NEON },
		},
	},
	HuskMask = {
		Root = { Size = V(1.2, 1.2, 0.5), At = CF(), Color = C3(236, 226, 202) },
		Bits = {
			{ Size = V(0.7, 0.7, 0.6), At = CF(0, -0.5, -0.2), Color = C3(246, 238, 218) },
			{ Size = V(0.34, 0.34, 0.1), At = CF(-0.32, 0.12, -0.28), Color = C3(255, 43, 54), Material = NEON },
			{ Size = V(0.34, 0.34, 0.1), At = CF(0.32, 0.12, -0.28), Color = C3(255, 43, 54), Material = NEON },
			{ Size = V(1.3, 0.2, 0.5), At = CF(0, 0.42, -0.1), Color = C3(198, 184, 150) },
			{ Size = V(0.2, 0.9, 0.2), At = CF(-0.5, 0.95, 0) * ANG(0, 0, 0.4), Color = C3(74, 64, 112) },
			{ Size = V(0.2, 0.9, 0.2), At = CF(0.5, 0.95, 0) * ANG(0, 0, -0.4), Color = C3(74, 64, 112) },
			{ Size = V(0.16, 0.2, 0.1), At = CF(-0.14, -0.6, -0.52), Color = C3(40, 34, 50) },
			{ Size = V(0.16, 0.2, 0.1), At = CF(0.14, -0.6, -0.52), Color = C3(40, 34, 50) },
		},
	},
	RedStone = {
		Root = { Size = V(1, 0.9, 1), At = CF(), Color = C3(46, 38, 56), Material = Enum.Material.Slate },
		Bits = {
			{ Size = V(0.8, 1.1, 0.8), At = CF() * ANG(0, 0.6, 0), Color = C3(36, 30, 46), Material = Enum.Material.Slate },
			{ Size = V(1.06, 0.2, 1.06), At = CF(0, 0.1, 0) * ANG(0.3, 0, 0.2), Color = C3(255, 70, 60), Material = NEON },
			{ Size = V(0.2, 1.12, 0.82), At = CF(0.1, 0, 0) * ANG(0, 0.6, 0.3), Color = C3(255, 110, 60), Material = NEON },
		},
	},
	Sickle = {
		Root = { Size = V(0.32, 0.32, 1.7), At = CF(), Color = C3(150, 112, 72), Material = Enum.Material.Wood },
		Bits = {
			{ Size = V(0.42, 0.42, 0.5), At = CF(0, 0, 0.3), Color = C3(184, 50, 63), Material = Enum.Material.Fabric },
			{ Size = V(0.2, 0.7, 0.8), At = CF(0, 0.3, -1), Color = C3(236, 226, 202) },
			{ Size = V(0.16, 0.5, 1), At = CF(0, 0.85, -0.85) * ANG(-0.6, 0, 0), Color = C3(246, 238, 218) },
			{ Size = V(0.12, 0.34, 0.8), At = CF(0, 1.2, -0.2) * ANG(-0.1, 0, 0), Color = C3(255, 250, 236) },
		},
	},
	VoidStone = {
		Root = { Size = V(0.8, 1.5, 0.8), At = CF(), Color = C3(138, 76, 255), Material = NEON },
		Bits = {
			{ Size = V(0.5, 2, 0.5), At = CF() * ANG(0, 0.7, 0), Color = C3(186, 130, 255), Material = NEON },
			{ Size = V(0.5, 1, 0.5), At = CF(0.5, -0.3, 0.1) * ANG(0, 0, -0.5), Color = C3(120, 60, 230), Material = NEON },
			{ Size = V(1.4, 0.4, 1.2), At = CF(0, -0.8, 0), Color = C3(46, 38, 56), Material = Enum.Material.Slate },
		},
	},
	BruteHorn = {
		Root = { Size = V(0.9, 0.9, 1.1), At = CF(), Color = C3(106, 90, 128) },
		Bits = {
			{ Size = V(1.1, 1.1, 0.36), At = CF(0, 0, 0.6), Color = C3(184, 50, 63), Material = Enum.Material.Fabric },
			{ Size = V(0.7, 0.7, 1), At = CF(0, 0.26, -0.9) * ANG(0.4, 0, 0), Color = C3(122, 106, 144) },
			{ Size = V(0.46, 0.46, 0.9), At = CF(0, 0.8, -1.55) * ANG(0.85, 0, 0), Color = C3(136, 120, 158) },
			{ Size = V(0.28, 0.28, 0.6), At = CF(0, 1.36, -1.9) * ANG(1.2, 0, 0), Color = C3(255, 51, 64), Material = NEON },
		},
	},
	Wood = {
		Root = { Size = V(1.3, 1.3, 3.8), At = CF(), Color = C3(150, 98, 56) },
		Bits = {
			{ Size = V(1.66, 0.8, 3.5), At = CF(), Color = C3(132, 84, 48) },
			{ Size = V(0.8, 1.66, 3.5), At = CF(), Color = C3(132, 84, 48) },
			{ Size = V(1, 1, 3.94), At = CF(), Color = C3(232, 188, 124) }, -- the light rings at both ends
			{ Size = V(0.5, 0.5, 4), At = CF(), Color = C3(190, 140, 84) },
			{ Size = V(0.4, 0.8, 0.4), At = CF(0.5, 0.95, -0.7) * ANG(0, 0, -0.5), Color = C3(116, 74, 42) }, -- a twig
			{ Size = V(0.6, 0.3, 0.7), At = CF(0.86, 1.4, -0.7) * ANG(0, 0, -0.5), Color = C3(96, 180, 70) },
		},
	},
	Amber = {
		Root = { Size = V(1.5, 1.7, 1.4), At = CF(), Color = C3(240, 128, 18), Material = NEON },
		Bits = {
			{ Size = V(1, 1.1, 1), At = CF(0.1, 1.1, 0) * ANG(0, 0.5, 0.1), Color = C3(255, 172, 44), Material = NEON },
			{ Size = V(0.9, 1, 0.9), At = CF(0.8, -0.25, 0.3) * ANG(0.2, 0.7, -0.4), Color = C3(206, 92, 10), Material = NEON },
			{ Size = V(0.7, 0.9, 0.7), At = CF(-0.75, -0.2, -0.3) * ANG(0, 0.3, 0.45), Color = C3(255, 150, 30), Material = NEON },
		},
	},
	Scrap = {
		Root = { Size = V(2.1, 0.7, 1.7), At = CF(), Color = C3(122, 132, 150), Material = METAL },
		Bits = {
			{ Size = V(1.2, 0.5, 1.9), At = CF(-0.5, 0.35, 0) * ANG(0, 0.3, 0.12), Color = C3(176, 98, 54) },
			{ Size = V(1.7, 0.4, 0.44), At = CF(0.4, 0.85, 0) * ANG(0.5, 0, 0), Color = C3(196, 204, 218) }, -- a cog
			{ Size = V(1.7, 0.4, 0.44), At = CF(0.4, 0.85, 0) * ANG(0.5, 1.05, 0), Color = C3(196, 204, 218) },
			{ Size = V(1.7, 0.4, 0.44), At = CF(0.4, 0.85, 0) * ANG(0.5, 2.1, 0), Color = C3(196, 204, 218) },
			{ Size = V(0.6, 0.56, 0.6), At = CF(0.4, 0.85, 0) * ANG(0.5, 0.4, 0), Color = C3(255, 138, 36) },
		},
	},
	Seed = {
		Root = { Size = V(1, 1.1, 1), At = CF(), Color = C3(176, 112, 56) },
		Bits = {
			{ Size = V(1.24, 0.5, 1.24), At = CF(0, 0.5, 0), Color = C3(108, 70, 40) }, -- the acorn's cap
			{ Size = V(0.24, 0.6, 0.24), At = CF(0, 1, 0), Color = C3(120, 200, 70) },
			{ Size = V(0.9, 0.2, 0.5), At = CF(0.45, 1.3, 0) * ANG(0, 0, 0.4), Color = C3(120, 220, 80) },
			{ Size = V(0.9, 0.2, 0.5), At = CF(-0.45, 1.3, 0) * ANG(0, 0, -0.4), Color = C3(150, 240, 100) },
		},
	},
	Serum = { -- a glowing bottle with a cork and a dino tooth on its string (v180)
		Root = { Size = V(1.3, 1.5, 1.3), At = CF(), Color = C3(206, 90, 255), Material = NEON },
		Bits = {
			{ Size = V(1.5, 0.3, 1.5), At = CF(0, -0.8, 0), Color = C3(74, 58, 96) },
			{ Size = V(1.5, 0.24, 1.5), At = CF(0, 0.72, 0), Color = C3(232, 226, 246) },
			{ Size = V(0.6, 0.7, 0.6), At = CF(0, 1.1, 0), Color = C3(232, 226, 246) },
			{ Size = V(0.74, 0.44, 0.74), At = CF(0, 1.6, 0), Color = C3(156, 104, 62) },
			{ Size = V(0.5, 0.24, 1.4), At = CF(0.02, 0.28, 0), Color = C3(255, 200, 255), Material = NEON },
			{ Size = V(0.3, 0.56, 0.24), At = CF(0.1, 0.5, -0.76) * ANG(0, 0, 0.2), Color = C3(250, 240, 214) },
		},
	},
	Battery = {
		Root = { Size = V(1.1, 1.9, 1.1), At = CF(), Color = C3(40, 44, 60) },
		Bits = {
			{ Size = V(1.2, 0.8, 1.2), At = CF(0, 0.4, 0), Color = C3(255, 190, 40) },
			{ Size = V(0.5, 0.4, 0.5), At = CF(0, 1.1, 0), Color = C3(220, 226, 236), Material = METAL },
			{ Size = V(1.24, 0.22, 1.24), At = CF(0, -0.35, 0), Color = C3(90, 255, 120), Material = NEON },
			{ Size = V(1.24, 0.22, 1.24), At = CF(0, -0.7, 0), Color = C3(90, 255, 120), Material = NEON },
		},
	},
}

local function put(b: Bit, root: BasePart?): BasePart
	local p = Instance.new("Part")
	p.Size, p.Color, p.Material = b.Size, b.Color, b.Material or SMOOTH
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.CanTouch, p.CanQuery = false, false
	if root then
		p.Name = "Bit"
		p.CanCollide, p.CastShadow, p.Massless = false, false, true
		p.CFrame = root.CFrame * b.At
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = root, p
		w.Parent = p
	end
	return p
end

-- v180: gear lying around (Modules/RunGear): the real model of the axe, gun, sack ..., in an invisible box that falls
-- and can be dragged like every other thing
local function buildGear(kind: string, def: any): Model
	local src: Model? = nil
	if def.Gear == "Sack" then
		src = require(script.Parent.BackpackBuilder).Build(def.Picture)
	elseif def.Gear == "Armor" then
		src = require(script.Parent.ArmorModels).Build(def.Picture)
	end
	local model = src or require(script.Parent.ItemModels).Build(def.Picture)
	local _, box = model:GetBoundingBox()
	local long = math.max(box.X, box.Y, box.Z, 0.1)
	model:ScaleTo(model:GetScale() * (if def.Gear == "Gun" then 3.6 elseif def.Gear == "Kit" then 1.7 else 3) / long)
	local at, size = model:GetBoundingBox()
	local m = Instance.new("Model")
	m.Name = kind
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = V(math.max(size.X, 0.7), math.max(size.Y, 0.7), math.max(size.Z, 0.7))
	root.CFrame, root.Transparency = at, 1
	root.CanTouch, root.CanQuery, root.CastShadow = false, false, false
	root.CustomPhysicalProperties = PhysicalProperties.new(0.4, 0.9, 0.1)
	for _, d in model:GetDescendants() do
		if d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Highlight") then
			d:Destroy()
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Transparency >= 1 then
				d:Destroy()
				continue
			end
			d.Name = "Bit"
			d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.CastShadow, d.Massless = false, false, false, false, false, true
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = root, d
			w.Parent = d
			d.Parent = m
		end
	end
	model:Destroy()
	root.Parent = m
	m.PrimaryPart = root
	m:SetAttribute("Item", kind)
	return m
end

function RunItems.Build(kind: string): Model
	local gear = require(script.Parent.RunGear).Def(kind)
	if gear then
		return buildGear(kind, gear)
	end
	local def = DEFS[kind] or DEFS.Scrap
	local m = Instance.new("Model")
	m.Name = kind
	local root = put(def.Root, nil)
	root.Name = "Root"
	root.CustomPhysicalProperties = PhysicalProperties.new(0.4, 0.9, 0.1)
	for _, b in def.Bits do
		put(b, root).Parent = m
	end
	root.Parent = m
	m.PrimaryPart = root
	m:SetAttribute("Item", kind)
	return m
end

-- a picture of the thing for a screen
function RunItems.Picture(parent: Instance, kind: string, size: number, props: { [string]: any }?): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.Name = "Picture"
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromOffset(size, size)
	vp.Ambient = C3(205, 200, 210)
	vp.LightColor = C3(255, 250, 235)
	vp.LightDirection = V(-0.5, -1, -0.7)
	for k, v in props or {} do
		(vp :: any)[k] = v
	end
	local m = RunItems.Build(kind)
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	m.Parent = vp
	local at, box = m:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.CFrame = CFrame.lookAt(at.Position + V(1, 0.75, -0.8).Unit * (box.Magnitude * 1.95), at.Position)
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Parent = parent
	return vp
end

return RunItems
