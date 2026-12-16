-- Spawn tables per biome and time-of-day bucket. Weights are relative.
-- "DayTable" is used for Dawn/Day/Dusk, "NightTable" for Night only (v131: day creatures and night creatures;
-- day ones head home when night falls and night ones at dawn, DinoService).
-- v135: each biome also has its own non-dino creature for the day and one for the night (about a quarter of
-- the spawns, so dinosaurs stay the majority). Shipwreck Bay already has its pirate creatures (v124).
-- Used by the spawner in Phase 5.

return {
	MaxDinosPerPlayer = 8, -- (v153: was 6, and one Compy flock filled it: the valley felt empty)
	MaxDinosServer = 60,
	Biomes = {
		Fernwood = {
			DayTable = { Gallimimus = 25, Parasaurolophus = 20, Compsognathus = 16, Pachycephalosaurus = 12, Velociraptor = 9, Glyptodon = 18 },
			NightTable = { Utahraptor = 30, Therizinosaurus = 24, ShadowbackAllosaurus = 22, Smilodon = 24 },
		},
		Riverbend = {
			DayTable = { Parasaurolophus = 35, Triceratops = 25, Gallimimus = 20, Pteranodon = 20 },
			NightTable = { Deinosuchus = 45, Utahraptor = 30, Therizinosaurus = 25 },
		},
		TarPits = {
			DayTable = { Ankylosaurus = 26, Triceratops = 23, Dilophosaurus = 26, GummyBear = 25 },
			NightTable = { ShadowbackAllosaurus = 30, Utahraptor = 30, MireWraith = 15, JellyBat = 25 },
		},
		Redstone = {
			DayTable = { Pteranodon = 34, Pachycephalosaurus = 22, Velociraptor = 19, SqueakyToad = 25 },
			NightTable = { Utahraptor = 38, ShadowbackAllosaurus = 22, Therizinosaurus = 15, TinRobot = 25 },
		},
		Mirelight = {
			DayTable = { Dilophosaurus = 30, Compsognathus = 22, Ankylosaurus = 23, WoollyRhino = 25 },
			NightTable = { GlowjawSpinosaurus = 23, MireWraith = 30, Deinosuchus = 22, Yeti = 25 },
		},
		Cinder = {
			DayTable = { Ankylosaurus = 30, Dilophosaurus = 22, Velociraptor = 23, EmberHog = 25 },
			NightTable = { AshbornCarnotaurus = 38, ShadowbackAllosaurus = 22, Utahraptor = 15, MagmaGolem = 25 },
		},
	},
	Apex = {
		TyrannusRex = { Biomes = { "Fernwood", "TarPits" }, NightChance = 0.25 },
		HollowTitan = { Biomes = { "Riverbend", "Redstone" }, NightChance = 0.15 },
		Cinderwing = { Biomes = { "Cinder" }, NightChance = 0.2 },
	},
}
