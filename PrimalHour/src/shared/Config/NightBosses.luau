-- Night bosses (v131): every nightfall ONE boss rises, always in its own biome. Each biome has two, built
-- from their own goofy models (Config.Dinos: ThornjawRex ...) with powers that fit the place
-- (Server/Services/BossPowers). It glows for a while so everyone can find it, shows on the map and has
-- a health bar. Which biome: today's Calendar boss if it didn't come last night, otherwise a biome where
-- players are (busier biomes more likely), then whichever of that biome's two didn't come last time.
--
-- Species       the Config.Dinos entry (model + moveset); same as the id
-- Biome         where it spawns
-- Health        HP against ONE hunter. Every extra player who hits it adds PerHunter x that much more
--               (the bar grows as people join the fight), so solo is doable and a squad still has a fight
-- Damage        bite multiplier
-- PowerDamage   multiplier on its special powers (deeper biomes hit harder)
-- Speed         movement speed multiplier
-- Payout        Credits split between everyone who damaged it (by damage share, min 10%)
-- Shards        Fossil Shards for every player who helped
-- Color         highlight, map pin, banners

local C = Color3.fromRGB

return {
	List = {
		-- Fernwood Jungle
		ThornjawRex = {
			DisplayName = "Thornjaw Rex", Title = "The jungle king, crowned in flowers", Biome = "Fernwood",
			Species = "ThornjawRex", Health = 7000, PerHunter = 0.8, Damage = 1.0, PowerDamage = 1.0, Speed = 1.05,
			Payout = 2600, Shards = 8, Color = C(90, 220, 80),
		},
		MossbackMatriarch = {
			DisplayName = "Mossback Matriarch", Title = "So old a tree grows on her back", Biome = "Fernwood",
			Species = "MossbackMatriarch", Health = 7500, PerHunter = 0.8, Damage = 1.0, PowerDamage = 1.0, Speed = 1.0,
			Payout = 2600, Shards = 8, Color = C(150, 200, 70),
		},
		-- Shipwreck Bay
		CaptainSnapjaw = {
			DisplayName = "Captain Snapjaw", Title = "Pirate croc of Shipwreck Bay", Biome = "Riverbend",
			Species = "CaptainSnapjaw", Health = 8500, PerHunter = 0.8, Damage = 1.0, PowerDamage = 1.1, Speed = 1.05,
			Payout = 3000, Shards = 9, Color = C(255, 200, 60),
		},
		GhostsailSpino = {
			DisplayName = "The Ghostsail", Title = "A Spinosaurus wearing a shipwreck", Biome = "Riverbend",
			Species = "GhostsailSpino", Health = 8500, PerHunter = 0.8, Damage = 1.0, PowerDamage = 1.1, Speed = 1.05,
			Payout = 3000, Shards = 9, Color = C(120, 255, 200),
		},
		-- Candy Land
		GummyKing = {
			DisplayName = "The Gummy King", Title = "Ruler of Candy Land", Biome = "TarPits",
			Species = "GummyKing", Health = 10000, PerHunter = 0.8, Damage = 1.05, PowerDamage = 1.2, Speed = 1.05,
			Payout = 3500, Shards = 10, Color = C(255, 80, 120),
		},
		SirJawbreaker = {
			DisplayName = "Sir Jawbreaker", Title = "Armoured in hard candy", Biome = "TarPits",
			Species = "SirJawbreaker", Health = 10500, PerHunter = 0.8, Damage = 1.05, PowerDamage = 1.2, Speed = 1.05,
			Payout = 3500, Shards = 10, Color = C(255, 140, 210),
		},
		-- Toy Box
		WindupTyrant = {
			DisplayName = "Wind-Up Tyrant", Title = "Batteries not included", Biome = "Redstone",
			Species = "WindupTyrant", Health = 10000, PerHunter = 0.8, Damage = 1.05, PowerDamage = 1.2, Speed = 1.05,
			Payout = 3500, Shards = 10, Color = C(80, 150, 255),
		},
		BoingoBronto = {
			DisplayName = "Boingo the Bouncy", Title = "It never stops bouncing", Biome = "Redstone",
			Species = "BoingoBronto", Health = 10500, PerHunter = 0.8, Damage = 1.05, PowerDamage = 1.2, Speed = 1.0,
			Payout = 3500, Shards = 10, Color = C(255, 150, 60),
		},
		-- Ice Age
		FrostbiteMammoth = {
			DisplayName = "Big Frostbite", Title = "A mammoth with a frozen heart", Biome = "Mirelight",
			Species = "FrostbiteMammoth", Health = 12000, PerHunter = 0.8, Damage = 1.05, PowerDamage = 1.3, Speed = 1.0,
			Payout = 4000, Shards = 11, Color = C(130, 220, 255),
		},
		Frostwing = {
			DisplayName = "Frostwing", Title = "Icicles fall where it flies", Biome = "Mirelight",
			Species = "Frostwing", Health = 11000, PerHunter = 0.8, Damage = 1.05, PowerDamage = 1.3, Speed = 1.0,
			Payout = 4000, Shards = 11, Color = C(170, 240, 255),
		},
		-- Magma Fields
		VolcanoRex = {
			DisplayName = "Volcano Rex", Title = "It carries an eruption on its back", Biome = "Cinder",
			Species = "VolcanoRex", Health = 14000, PerHunter = 0.8, Damage = 1.1, PowerDamage = 1.4, Speed = 1.05,
			Payout = 4500, Shards = 12, Color = C(255, 110, 30),
		},
		ObsidianTrike = {
			DisplayName = "Obsidian Trike", Title = "Horns hot enough to melt rock", Biome = "Cinder",
			Species = "ObsidianTrike", Health = 14500, PerHunter = 0.8, Damage = 1.1, PowerDamage = 1.4, Speed = 1.05,
			Payout = 4500, Shards = 12, Color = C(255, 70, 40),
		},
		-- v180: the bosses of a survival run (Run = true: never picked in the open world). One for each boss night
		-- (Config.Survival.Bosses), all of the Stalker's cult, each with its own body, light and powers
		HuskKing = {
			DisplayName = "The Bone King", Title = "He rules the pack", Biome = "Fernwood", Run = true,
			Species = "HuskKing", Health = 7000, PerHunter = 0.8, Damage = 1.0, PowerDamage = 1.0, Speed = 1.05,
			Payout = 2600, Shards = 8, Color = C(255, 122, 42),
		},
		HuskHorn = {
			DisplayName = "Gravehorn", Title = "It carries the flags of the cult", Biome = "Fernwood", Run = true,
			Species = "HuskHorn", Health = 7500, PerHunter = 0.8, Damage = 1.0, PowerDamage = 1.0, Speed = 1.05,
			Payout = 2800, Shards = 8, Color = C(74, 255, 176),
		},
		HuskSail = {
			DisplayName = "Blood Sail", Title = "The night turns red", Biome = "Fernwood", Run = true,
			Species = "HuskSail", Health = 8500, PerHunter = 0.8, Damage = 1.05, PowerDamage = 1.1, Speed = 1.05,
			Payout = 3000, Shards = 9, Color = C(255, 58, 90),
		},
		HuskTomb = {
			DisplayName = "Tombback", Title = "A graveyard that walks", Biome = "Fernwood", Run = true,
			Species = "HuskTomb", Health = 10000, PerHunter = 0.8, Damage = 1.05, PowerDamage = 1.15, Speed = 1.0,
			Payout = 3500, Shards = 10, Color = C(90, 180, 255),
		},
		HuskBone = {
			DisplayName = "Old Bonecoat", Title = "Its bones are on the outside", Biome = "Fernwood", Run = true,
			Species = "HuskBone", Health = 12000, PerHunter = 0.8, Damage = 1.05, PowerDamage = 1.2, Speed = 1.0,
			Payout = 4000, Shards = 11, Color = C(176, 106, 255),
		},
		HuskLord = {
			DisplayName = "The Hollow Lord", Title = "The first of them all", Biome = "Fernwood", Run = true,
			Species = "HuskLord", Health = 14000, PerHunter = 0.8, Damage = 1.1, PowerDamage = 1.25, Speed = 1.05,
			Payout = 4500, Shards = 12, Color = C(255, 194, 58),
		},
	},
	-- biomes in the order the boss bar / admin tools list them (The Fracture has no creatures, so no bosses)
	BiomeOrder = { "Fernwood", "Riverbend", "TarPits", "Redstone", "Mirelight", "Cinder" },
	HunterWindow = 40, -- a player counts as a hunter while they've hit the boss in the last 40 s
	HighlightSeconds = 30, -- glow (visible through walls) right after it spawns
	BloodMoonHealth = 1.5, -- on a Blood Moon the boss is tougher
	BloodMoonPayout = 1.5,
	MinDistanceFromOutpost = 320,
	MinDistanceFromCamps = 140,
}
