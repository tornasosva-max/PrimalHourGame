-- Palettes: the colours of the blocky ground, per biome. The owner wants CALM, tight palettes
-- (a few close shades per surface, no rainbow noise), so every list holds 2-4 neighbours.
--   Top     flat ground (picked in clustered patches)
--   Path    trails between camps, landmarks, bridges and caves
--   Road    the wide car roads (v123); Kerb = their edge band
--   Bank    the low ledge + steps at the water's edge
--   Under   the thin band right under a cliff top (dirt / sponge / snow)
--   Rock    cliff and wall faces (one shade per terrace, so tiers read as strata)
--   WallTop the top of wall terraces
--   Bed     channel / river / pond floor
--   Special the biome's own surface (chocolate, lava, ice) or rim colour

local function RGB(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local Palettes = {}

Palettes.Water = {
	Deep = RGB(52, 126, 184),
	Shallow = RGB(88, 164, 206),
	Transparency = 0.3,
}

Palettes.Biomes = {
	Fernwood = {
		Top = { RGB(94, 156, 60), RGB(88, 148, 56), RGB(102, 164, 66), RGB(90, 142, 58) },
		Path = { RGB(136, 102, 68), RGB(126, 94, 62), RGB(146, 110, 74) },
		Road = { RGB(122, 92, 64), RGB(114, 86, 60) }, Kerb = RGB(152, 144, 124),
		Bank = { RGB(150, 128, 90), RGB(140, 120, 84) },
		Under = RGB(112, 84, 58),
		Rock = { RGB(124, 122, 116), RGB(110, 108, 104), RGB(134, 130, 122), RGB(122, 112, 98) },
		WallTop = { RGB(84, 140, 56), RGB(78, 132, 52) },
		Bed = { RGB(128, 120, 98), RGB(110, 104, 88) },
	},
	Riverbend = { -- v124 Shipwreck Bay: warm beach sand, plank-brown trails, sandstone cliffs, jungle tops
		Top = { RGB(234, 214, 162), RGB(228, 206, 152), RGB(240, 222, 172) },
		Path = { RGB(176, 132, 88), RGB(164, 122, 80) }, -- old deck planks
		Road = { RGB(208, 182, 132), RGB(200, 174, 124) }, Kerb = RGB(150, 112, 76),
		Bank = { RGB(214, 190, 136), RGB(206, 182, 128) }, -- wet sand at the water
		Under = RGB(204, 168, 116),
		Rock = { RGB(204, 168, 116), RGB(190, 152, 104), RGB(214, 180, 128) },
		WallTop = { RGB(98, 168, 82), RGB(90, 158, 76) }, -- palm jungle on the cliff tops
		Bed = { RGB(120, 206, 196), RGB(104, 194, 188) }, -- turquoise shallows
		Water = { Deep = RGB(30, 150, 172), Shallow = RGB(70, 204, 204) },
	},
	TarPits = { -- Candy: strawberry frosting, biscuit trails, biscuit banks, layer-cake cliffs
		Top = { RGB(240, 172, 198), RGB(234, 162, 190), RGB(246, 184, 208) },
		Path = { RGB(230, 186, 128), RGB(222, 176, 120) },
		Road = { RGB(212, 160, 104), RGB(204, 152, 98) }, Kerb = RGB(252, 244, 236), -- biscuit road, icing kerbs
		Bank = { RGB(216, 172, 122), RGB(206, 162, 114) },
		Under = RGB(250, 240, 228),
		Rock = { RGB(204, 152, 102), RGB(244, 222, 186), RGB(190, 138, 92), RGB(236, 206, 166) },
		WallTop = { RGB(250, 236, 226), RGB(244, 226, 216) },
		Bed = { RGB(206, 162, 114), RGB(190, 146, 100) },
		Special = { RGB(176, 104, 56), RGB(164, 96, 52) }, -- melted milk chocolate (warm, so it never reads as tar)
	},
	Redstone = { -- Toy: a checkered play-mat floor, towers of stacked toy blocks in muted toy colours
		Top = { RGB(226, 206, 160), RGB(218, 198, 152), RGB(232, 212, 168) },
		Checker = { RGB(186, 208, 230), RGB(238, 230, 210) }, -- 32-stud play-mat tiles (soft blue / cream)
		Path = { RGB(196, 176, 140), RGB(188, 168, 132) },
		Road = { RGB(98, 102, 114), RGB(92, 96, 108) }, Kerb = RGB(242, 238, 228), -- a toy road mat
		Bank = { RGB(214, 194, 150), RGB(206, 186, 142) },
		Under = RGB(226, 206, 160),
		-- each tower is ONE muted toy colour (its stacked blocks alternate two shades of it)
		Rock = { RGB(186, 92, 82), RGB(86, 124, 176), RGB(214, 180, 92), RGB(104, 150, 106) },
		-- the valley walls are giant wooden building blocks (two calm beech shades)
		WallRock = { RGB(212, 184, 138), RGB(194, 164, 118) },
		WallTop = { RGB(222, 196, 152), RGB(214, 188, 144) },
		Bed = { RGB(196, 180, 140), RGB(180, 166, 128) },
	},
	Mirelight = { -- Ice Age: soft snow, packed-snow trails, frozen lakes, blue-grey ice cliffs
		Top = { RGB(236, 242, 248), RGB(226, 234, 244), RGB(244, 248, 252) },
		Path = { RGB(202, 214, 228), RGB(192, 206, 222) },
		Road = { RGB(168, 186, 206), RGB(160, 178, 200) }, Kerb = RGB(128, 150, 174), -- packed-snow tracks
		Bank = { RGB(214, 226, 238), RGB(206, 220, 234) },
		Under = RGB(246, 250, 252),
		Rock = { RGB(150, 172, 194), RGB(136, 158, 182), RGB(170, 192, 210) },
		WallTop = { RGB(240, 246, 250), RGB(232, 240, 248) },
		Bed = { RGB(150, 172, 190), RGB(136, 158, 178) },
		Special = { RGB(164, 210, 236), RGB(154, 202, 232) }, -- ice
	},
	Cinder = {
		Top = { RGB(80, 60, 56), RGB(74, 56, 52), RGB(86, 64, 59) },
		Path = { RGB(120, 100, 90), RGB(112, 94, 84) },
		Road = { RGB(134, 114, 102), RGB(126, 108, 96) }, Kerb = RGB(44, 38, 38),
		Bank = { RGB(92, 72, 64), RGB(86, 66, 60) },
		Under = RGB(60, 44, 42),
		Rock = { RGB(68, 52, 50), RGB(58, 44, 42), RGB(78, 60, 56) },
		WallTop = { RGB(86, 64, 58), RGB(78, 58, 52) },
		Bed = { RGB(64, 50, 48), RGB(56, 44, 42) },
		Special = { RGB(255, 112, 30), RGB(255, 132, 40) }, -- lava (Neon)
		Rim = RGB(50, 36, 34),
	},
	Fracture = {
		Top = { RGB(150, 116, 200), RGB(138, 104, 188), RGB(162, 128, 212) },
		Path = { RGB(196, 168, 238), RGB(186, 158, 230) },
		Bank = { RGB(140, 110, 186), RGB(132, 102, 178) },
		Under = RGB(98, 74, 144),
		Rock = { RGB(104, 80, 150), RGB(92, 70, 136), RGB(116, 90, 164) },
		WallTop = { RGB(122, 96, 172), RGB(114, 88, 164) },
		Bed = { RGB(96, 74, 140), RGB(86, 66, 128) },
	},
	Outpost = { -- v130: the meadow round the walls (the yard itself is paved by OutpostBuilder)
		Top = { RGB(94, 156, 60), RGB(88, 148, 56), RGB(102, 164, 66), RGB(90, 142, 58) },
		Path = { RGB(126, 112, 96), RGB(118, 104, 90) },
		Bank = { RGB(150, 128, 90), RGB(140, 120, 84) },
		Under = RGB(112, 84, 58),
		Rock = { RGB(124, 122, 116), RGB(110, 108, 104), RGB(134, 130, 122) },
		WallTop = { RGB(84, 140, 56), RGB(78, 132, 52) },
		Bed = { RGB(128, 120, 98), RGB(110, 104, 88) },
	},
}

function Palettes.Of(biome: string)
	return Palettes.Biomes[biome] or Palettes.Biomes.Fernwood
end

return Palettes
