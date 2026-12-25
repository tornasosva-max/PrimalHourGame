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
	-- v178: what each creature drops, for the trader
	HareFoot = {
		Root = { Size = V(0.55, 0.55, 1.5), At = CF(), Color = C3(190, 152, 112), Material = Enum.Material.Fabric },
		Bits = {
			{ Size = V(0.62, 0.5, 0.7), At = CF(0, -0.02, -0.62), Color = C3(214, 182, 144), Material = Enum.Material.Fabric },
			{ Size = V(0.5, 0.3, 0.5), At = CF(0, -0.1, -1), Color = C3(242, 228, 204), Material = Enum.Material.Fabric },
			{ Size = V(0.66, 0.66, 0.24), At = CF(0, 0, 0.7), Color = C3(226, 174, 60), Material = METAL },
			{ Size = V(0.2, 0.5, 0.12), At = CF(0, 0.1, 0.98), Color = C3(226, 174, 60), Material = METAL },
		},
	},
	GoatHorn = {
		Root = { Size = V(0.7, 0.7, 0.9), At = CF(), Color = C3(138, 114, 88) },
		Bits = {
			{ Size = V(0.8, 0.8, 0.2), At = CF(0, 0, 0.42), Color = C3(92, 72, 54) },
			{ Size = V(0.58, 0.58, 0.8), At = CF(0, 0.22, -0.72) * ANG(0.5, 0, 0), Color = C3(152, 128, 100) },
			{ Size = V(0.66, 0.66, 0.16), At = CF(0, 0.12, -0.5) * ANG(0.3, 0, 0), Color = C3(92, 72, 54) },
			{ Size = V(0.44, 0.44, 0.8), At = CF(0, 0.78, -1.1) * ANG(1.15, 0, 0), Color = C3(168, 144, 114) },
			{ Size = V(0.28, 0.28, 0.6), At = CF(0, 1.3, -1.02) * ANG(1.8, 0, 0), Color = C3(222, 204, 170) },
		},
	},
	Tusk = {
		Root = { Size = V(0.5, 0.5, 0.9), At = CF(), Color = C3(244, 234, 210) },
		Bits = {
			{ Size = V(0.62, 0.62, 0.3), At = CF(0, 0, 0.5), Color = C3(176, 122, 108) },
			{ Size = V(0.42, 0.42, 0.8), At = CF(0, 0.2, -0.7) * ANG(0.5, 0, 0), Color = C3(250, 242, 222) },
			{ Size = V(0.26, 0.26, 0.6), At = CF(0, 0.62, -1.12) * ANG(1, 0, 0), Color = C3(255, 252, 240) },
		},
	},
	WolfPelt = {
		Root = { Size = V(2, 0.3, 2.4), At = CF(), Color = C3(142, 147, 156), Material = Enum.Material.Fabric },
		Bits = {
			{ Size = V(0.8, 0.36, 2.5), At = CF(0, 0.02, 0), Color = C3(86, 91, 102), Material = Enum.Material.Fabric },
			{ Size = V(0.6, 0.24, 0.9), At = CF(-1.1, 0, -0.95) * ANG(0, 0.5, 0), Color = C3(160, 165, 174), Material = Enum.Material.Fabric },
			{ Size = V(0.6, 0.24, 0.9), At = CF(1.1, 0, -0.95) * ANG(0, -0.5, 0), Color = C3(160, 165, 174), Material = Enum.Material.Fabric },
			{ Size = V(0.6, 0.24, 0.9), At = CF(-1.1, 0, 1) * ANG(0, -0.5, 0), Color = C3(160, 165, 174), Material = Enum.Material.Fabric },
			{ Size = V(0.6, 0.24, 0.9), At = CF(1.1, 0, 1) * ANG(0, 0.5, 0), Color = C3(160, 165, 174), Material = Enum.Material.Fabric },
			{ Size = V(0.4, 0.3, 1.1), At = CF(0, 0.02, 1.6), Color = C3(74, 78, 88), Material = Enum.Material.Fabric },
		},
	},
	BearClaw = {
		Root = { Size = V(1.2, 0.6, 1), At = CF(), Color = C3(104, 66, 42), Material = Enum.Material.Fabric },
		Bits = {
			{ Size = V(0.26, 0.26, 0.8), At = CF(-0.44, 0, -0.75) * ANG(0.2, 0, 0), Color = C3(236, 226, 200) },
			{ Size = V(0.26, 0.26, 0.8), At = CF(0, 0, -0.75) * ANG(0.2, 0, 0), Color = C3(236, 226, 200) },
			{ Size = V(0.26, 0.26, 0.8), At = CF(0.44, 0, -0.75) * ANG(0.2, 0, 0), Color = C3(236, 226, 200) },
			{ Size = V(0.16, 0.16, 0.5), At = CF(-0.44, -0.18, -1.2) * ANG(-0.4, 0, 0), Color = C3(250, 246, 232) },
			{ Size = V(0.16, 0.16, 0.5), At = CF(0, -0.18, -1.2) * ANG(-0.4, 0, 0), Color = C3(250, 246, 232) },
			{ Size = V(0.16, 0.16, 0.5), At = CF(0.44, -0.18, -1.2) * ANG(-0.4, 0, 0), Color = C3(250, 246, 232) },
		},
	},
	MoonTail = {
		Root = { Size = V(0.8, 0.8, 1), At = CF(), Color = C3(196, 210, 238), Material = Enum.Material.Fabric },
		Bits = {
			{ Size = V(0.5, 0.5, 0.6), At = CF(0, -0.05, 0.7), Color = C3(170, 186, 220), Material = Enum.Material.Fabric },
			{ Size = V(1, 1, 0.9), At = CF(0, 0.12, -0.7) * ANG(0.25, 0, 0), Color = C3(226, 236, 252), Material = Enum.Material.Fabric },
			{ Size = V(0.8, 0.8, 0.6), At = CF(0, 0.36, -1.3) * ANG(0.5, 0, 0), Color = C3(122, 232, 255), Material = NEON },
			{ Size = V(0.4, 0.4, 0.4), At = CF(0, 0.6, -1.64) * ANG(0.6, 0, 0), Color = C3(190, 246, 255), Material = NEON },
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

function RunItems.Build(kind: string): Model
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
