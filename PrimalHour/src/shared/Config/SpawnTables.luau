-- Spawn tables per biome and time-of-day bucket. Weights are relative.
-- "DayTable" is used for Dawn/Day/Dusk, "NightTable" for Night only (v131: day creatures and night creatures;
-- day ones head home when night falls and night ones at dawn, DinoService).
-- Used by the spawner in Phase 5.

return {
	MaxDinosPerPlayer = 6,
	MaxDinosServer = 60,
	Biomes = {
		Fernwood = {
			DayTable = { Gallimimus = 30, Parasaurolophus = 25, Compsognathus = 20, Pachycephalosaurus = 15, Velociraptor = 10 },
			NightTable = { Utahraptor = 40, Therizinosaurus = 30, ShadowbackAllosaurus = 30 },
		},
		Riverbend = {
			DayTable = { Parasaurolophus = 35, Triceratops = 25, Gallimimus = 20, Pteranodon = 20 },
			NightTable = { Deinosuchus = 45, Utahraptor = 30, Therizinosaurus = 25 },
		},
		TarPits = {
			DayTable = { Ankylosaurus = 35, Triceratops = 30, Dilophosaurus = 35 },
			NightTable = { ShadowbackAllosaurus = 40, Utahraptor = 40, MireWraith = 20 },
		},
		Redstone = {
			DayTable = { Pteranodon = 45, Pachycephalosaurus = 30, Velociraptor = 25 },
			NightTable = { Utahraptor = 50, ShadowbackAllosaurus = 30, Therizinosaurus = 20 },
		},
		Mirelight = {
			DayTable = { Dilophosaurus = 40, Compsognathus = 30, Ankylosaurus = 30 },
			NightTable = { GlowjawSpinosaurus = 30, MireWraith = 40, Deinosuchus = 30 },
		},
		Cinder = {
			DayTable = { Ankylosaurus = 40, Dilophosaurus = 30, Velociraptor = 30 },
			NightTable = { AshbornCarnotaurus = 50, ShadowbackAllosaurus = 30, Utahraptor = 20 },
		},
	},
	Apex = {
		TyrannusRex = { Biomes = { "Fernwood", "TarPits" }, NightChance = 0.25 },
		HollowTitan = { Biomes = { "Riverbend", "Redstone" }, NightChance = 0.15 },
		Cinderwing = { Biomes = { "Cinder" }, NightChance = 0.2 },
	},
}
