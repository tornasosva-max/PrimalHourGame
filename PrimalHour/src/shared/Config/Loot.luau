-- Loot: crafting materials, where they drop, and the armour they craft (v92).
--
-- Materials live in the profile's Materials table ([id] = count) and show in the tablet's
-- INVENTORY app. They never take cargo space and are never sold: they are only for crafting.
--
--   Kills     every dino kill rolls its Danger tier's table below
--   Fossils   every fossil dug rolls Fossil
--   Amber     every deposit mined rolls Amber
--   Bosses    every hunter who damaged a night boss gets its signature material (guaranteed),
--             a chance at a second one, a small chance at a Primal Core and a LOW chance at
--             that boss's weapon (BossWeapons below). The chances show when you get close.
--
-- Armour adds max HP (and the boss sets a little damage reduction). It is welded on as a
-- chest plate. Only one piece is worn at a time.

local Loot = {}

-- Materials -----------------------------------------------------------------------------------------
-- Color tints the icon chip; Icon is drawn by the inventory as a small 3D model.
Loot.Materials = {
	Hide = { Name = "Raw Hide", Rarity = "Common", Color = Color3.fromRGB(150, 105, 70), Desc = "Tough skin from any dino kill." },
	Bone = { Name = "Old Bone", Rarity = "Common", Color = Color3.fromRGB(225, 215, 190), Desc = "From kills and fossil digs." },
	Scales = { Name = "Hard Scales", Rarity = "Uncommon", Color = Color3.fromRGB(90, 140, 100), Desc = "From big and dangerous dinos." },
	AncientResin = { Name = "Ancient Resin", Rarity = "Uncommon", Color = Color3.fromRGB(255, 170, 40), Desc = "Sticky amber resin. Mine amber or dig fossils." },
	ApexTooth = { Name = "Apex Tooth", Rarity = "Rare", Color = Color3.fromRGB(240, 235, 215), Desc = "Only Apex predators and mutants drop it." },
	Scrap = { Name = "Scrap Metal", Rarity = "Common", Color = Color3.fromRGB(150, 156, 166), Desc = "Bits of old gear. From dino kills, supply drops and digs." },

	-- boss materials (one per night boss). v131: new bosses; the old ids stay so saved inventories keep them.
	ShadowPelt = { Name = "Thorn Pelt", Rarity = "Epic", Boss = "ThornjawRex", Color = Color3.fromRGB(80, 170, 70), Desc = "A leafy pelt full of thorns. From Thornjaw Rex." },
	ColossusPlate = { Name = "Mossback Bark", Rarity = "Epic", Boss = "MossbackMatriarch", Color = Color3.fromRGB(130, 100, 65), Desc = "Bark off the tree on the Mossback Matriarch's back." },
	LureCrystal = { Name = "Captain's Doubloon", Rarity = "Epic", Boss = "CaptainSnapjaw", Color = Color3.fromRGB(255, 200, 60), Desc = "Captain Snapjaw's lucky gold coin." },
	WraithVeil = { Name = "Ghost Sailcloth", Rarity = "Epic", Boss = "GhostsailSpino", Color = Color3.fromRGB(150, 240, 200), Desc = "A glowing scrap of the Ghostsail's sail." },
	KingFang = { Name = "King's Fang", Rarity = "Epic", Boss = "GummyKing", Color = Color3.fromRGB(255, 90, 110), Desc = "A big gummy tooth from the Gummy King." },
	IronShell = { Name = "Jawbreaker Shell", Rarity = "Epic", Boss = "SirJawbreaker", Color = Color3.fromRGB(255, 150, 210), Desc = "A chip of Sir Jawbreaker's hard-candy armour." },
	WindupKey = { Name = "Wind-Up Key", Rarity = "Epic", Boss = "WindupTyrant", Color = Color3.fromRGB(240, 195, 50), Desc = "The key off the Wind-Up Tyrant's back. Still ticking." },
	SpringCoil = { Name = "Bouncy Spring", Rarity = "Epic", Boss = "BoingoBronto", Color = Color3.fromRGB(255, 150, 60), Desc = "Boingo's spring. It won't stop boinging." },
	MammothTusk = { Name = "Frost Tusk", Rarity = "Epic", Boss = "FrostbiteMammoth", Color = Color3.fromRGB(235, 225, 205), Desc = "A tusk from Big Frostbite. Cold to the touch." },
	FrostFeather = { Name = "Frost Feather", Rarity = "Epic", Boss = "Frostwing", Color = Color3.fromRGB(160, 225, 255), Desc = "An icy feather from Frostwing." },
	MagmaHorn = { Name = "Magma Horn", Rarity = "Epic", Boss = "VolcanoRex", Color = Color3.fromRGB(255, 90, 20), Desc = "A horn off Volcano Rex. Still glowing." },
	EmberScale = { Name = "Obsidian Scale", Rarity = "Epic", Boss = "ObsidianTrike", Color = Color3.fromRGB(70, 55, 80), Desc = "Black glass scale from the Obsidian Trike." },

	PrimalCore = { Name = "Primal Core", Rarity = "Legendary", Color = Color3.fromRGB(255, 220, 90), Desc = "The beating heart of a night boss. Very rare." },

	-- fishing materials (v107, Config.Fishing): craft fishing rods and fishing armour
	FishBone = { Name = "Fish Bones", Rarity = "Common", Fishing = true, Color = Color3.fromRGB(240, 232, 215), Desc = "Fished up from rivers and lava." },
	ShimmerScale = { Name = "Shimmer Scale", Rarity = "Uncommon", Fishing = true, Color = Color3.fromRGB(150, 215, 245), Desc = "Sparkly scales. Fish them up in rivers and the swamp." },
	RiverPearl = { Name = "River Pearl", Rarity = "Rare", Fishing = true, Color = Color3.fromRGB(235, 235, 250), Desc = "A rare pearl from river clams." },
	MoltenScale = { Name = "Molten Scale", Rarity = "Uncommon", Fishing = true, Color = Color3.fromRGB(255, 120, 40), Desc = "Still glowing. Fish it up from the lava." },
	MagmaPearl = { Name = "Magma Pearl", Rarity = "Epic", Fishing = true, Color = Color3.fromRGB(255, 90, 30), Desc = "A burning pearl from deep in the lava." },
	LeviathanScale = { Name = "Leviathan Scale", Rarity = "Legendary", Fishing = true, Color = Color3.fromRGB(60, 200, 220), Desc = "From something HUGE down there. Very rare." },

	-- mining materials (v113, Config.Mining): mined from ore veins in the Deep Mines. Craft pickaxes,
	-- crystal weapons, mining armour and kits at the Pickaxe Stand, or sell them there.
	IronOre = { Name = "Iron Ore", Rarity = "Common", Mining = true, Color = Color3.fromRGB(190, 130, 100), Desc = "Rusty chunks from Ironstone veins." },
	JadeShard = { Name = "Jade Shard", Rarity = "Uncommon", Mining = true, Color = Color3.fromRGB(70, 200, 120), Desc = "Green crystal from Jade veins." },
	Sapphire = { Name = "Sapphire", Rarity = "Rare", Mining = true, Color = Color3.fromRGB(60, 120, 255), Desc = "Deep blue gem. Needs an Iron Pickaxe or better." },
	Amethyst = { Name = "Amethyst", Rarity = "Epic", Mining = true, Color = Color3.fromRGB(170, 80, 245), Desc = "Purple geode crystal from deep in the mines." },
	Sunstone = { Name = "Sunstone", Rarity = "Legendary", Mining = true, Color = Color3.fromRGB(255, 190, 40), Desc = "Warm as the sun. Found near the bottom of the mines." },
	VoidCrystal = { Name = "Void Crystal", Rarity = "Mythic", Mining = true, Color = Color3.fromRGB(255, 70, 180), Desc = "The rarest thing in the valley. Only the deepest caves have it." },
}

-- Display order in the inventory
Loot.MaterialOrder = {
	"Scrap", "Hide", "Bone", "Scales", "AncientResin", "ApexTooth",
	"FishBone", "ShimmerScale", "RiverPearl", "MoltenScale", "MagmaPearl", "LeviathanScale",
	"IronOre", "JadeShard", "Sapphire", "Amethyst", "Sunstone", "VoidCrystal",
	"ShadowPelt", "ColossusPlate", "LureCrystal", "WraithVeil", "KingFang", "IronShell",
	"WindupKey", "SpringCoil", "MammothTusk", "FrostFeather", "MagmaHorn", "EmberScale",
	"PrimalCore",
}

-- Drop tables ---------------------------------------------------------------------------------------
-- { Id, Chance (0..1), Min, Max }

Loot.KillDrops = {
	Docile = { { "Hide", 0.45, 1, 2 }, { "Bone", 0.3, 1, 1 }, { "Scrap", 0.2, 1, 1 } },
	Territorial = { { "Hide", 0.6, 1, 2 }, { "Bone", 0.4, 1, 2 }, { "Scales", 0.12, 1, 1 }, { "Scrap", 0.3, 1, 2 } },
	Predator = { { "Hide", 0.7, 1, 2 }, { "Bone", 0.45, 1, 2 }, { "Scales", 0.22, 1, 1 }, { "Scrap", 0.35, 1, 2 } },
	Mutant = { { "Hide", 1, 2, 3 }, { "Scales", 0.6, 1, 2 }, { "ApexTooth", 0.08, 1, 1 }, { "Scrap", 0.6, 2, 3 } },
	Apex = { { "Hide", 1, 3, 4 }, { "Scales", 1, 2, 3 }, { "ApexTooth", 0.5, 1, 1 }, { "Scrap", 1, 3, 5 } },
}
Loot.DefaultKillDrops = Loot.KillDrops.Territorial
Loot.NightBonus = 1.25 -- drop chances x1.25 at night

Loot.Fossil = { { "Bone", 0.6, 1, 2 }, { "AncientResin", 0.2, 1, 1 }, { "Scrap", 0.25, 1, 2 } }
Loot.Amber = { { "AncientResin", 0.15, 1, 1 } }
Loot.SupplyDrop = { { "Scrap", 1, 4, 7 }, { "AncientResin", 0.5, 1, 2 }, { "Scales", 0.3, 1, 2 } } -- (v94) looting

-- Crafting station kits (v94): turn materials into consumables. Gives = how many you get (capped
-- at the item's MaxStack). Order = display order at the station.
Loot.Recipes = {
	Bandage = { Gives = 2, Cost = { Hide = 3 } },
	MeatBait = { Gives = 2, Cost = { Hide = 2, Bone = 1 } },
	MedSyringe = { Gives = 1, Cost = { Hide = 2, AncientResin = 1, Scrap = 1 } },
	Adrenaline = { Gives = 1, Cost = { AncientResin = 2, Scales = 1, Scrap = 1 } },
	SmokeBomb = { Gives = 1, Cost = { Scrap = 2, AncientResin = 1 } },
	Flashbang = { Gives = 1, Cost = { Scrap = 3, AncientResin = 1 } },
	TarGrenade = { Gives = 1, Cost = { AncientResin = 3, Scrap = 1 } },
	TripwireSnare = { Gives = 1, Cost = { Hide = 2, Scrap = 2 } },
	FencePost = { Gives = 1, Cost = { Scrap = 5, Scales = 1 } },
	AutoTurret = { Gives = 1, Cost = { Scrap = 8, Bone = 4, Scales = 2 } },
}
Loot.RecipeOrder = { "Bandage", "MeatBait", "MedSyringe", "Adrenaline", "SmokeBomb", "Flashbang", "TarGrenade", "TripwireSnare", "FencePost", "AutoTurret" }
Loot.StationRange = 22 -- you have to stand at the Crafting Station to craft

-- True when a position is close enough to a Crafting Station (the client uses it for the buttons;
-- the server checks again in LootService).
function Loot.NearStation(position: Vector3): boolean
	for _, m in game:GetService("CollectionService"):GetTagged("Terminal") do
		if m:GetAttribute("App") == "Crafting" and m:IsA("Model") and m.PrimaryPart then
			if (m.PrimaryPart.Position - position).Magnitude <= Loot.StationRange then
				return true
			end
		end
	end
	return false
end

-- Night bosses ---------------------------------------------------------------------------------------
Loot.Boss = {
	MaterialMin = 1,
	SecondChance = 0.35, -- chance of a second signature material
	CoreChance = 0.08, -- Primal Core
	WeaponChance = 0.04, -- each listed weapon (4%)
	BonusBasic = { { "Scales", 1, 2, 3 }, { "ApexTooth", 0.25, 1, 1 } },
	DuplicateShards = 25, -- a weapon you already own turns into Fossil Shards
}

Loot.BossMaterial = {
	ThornjawRex = "ShadowPelt",
	MossbackMatriarch = "ColossusPlate",
	CaptainSnapjaw = "LureCrystal",
	GhostsailSpino = "WraithVeil",
	GummyKing = "KingFang",
	SirJawbreaker = "IronShell",
	WindupTyrant = "WindupKey",
	BoingoBronto = "SpringCoil",
	FrostbiteMammoth = "MammothTusk",
	Frostwing = "FrostFeather",
	VolcanoRex = "MagmaHorn",
	ObsidianTrike = "EmberScale",
}

-- Boss-only weapons (Config.Weapons, BossDrop = true)
Loot.BossWeapons = {
	ThornjawRex = { "TyrantCleaver" },
	MossbackMatriarch = { "QuakeMaul" },
	CaptainSnapjaw = { "Tidebreaker" },
	GhostsailSpino = { "Tidebreaker" },
	GummyKing = { "ShadowfangSMG" },
	SirJawbreaker = { "QuakeMaul" },
	WindupTyrant = { "TyrantCleaver" },
	BoingoBronto = { "QuakeMaul" },
	FrostbiteMammoth = { "QuakeMaul" },
	Frostwing = { "ShadowfangSMG" },
	VolcanoRex = { "EmberLance" },
	ObsidianTrike = { "EmberLance" },
}

-- Armour -----------------------------------------------------------------------------------------
-- HP: extra max health. DR: damage reduction (added to class perks, total still capped at 60%).
-- Cost: materials + Credits. Look: chest plate colour / material for the welded model.
Loot.Armor = {
	HideVest = {
		Name = "Hide Vest", Tier = "Basic", Rarity = "Common", HP = 15, DR = 0,
		Cost = { Hide = 8, Bone = 4, Credits = 1500 },
		Desc = "Stitched hides. Every hunter's first armour.",
		Color = Color3.fromRGB(130, 90, 60), Trim = Color3.fromRGB(210, 195, 165), Material = Enum.Material.Leather,
	},
	BonePlate = {
		Name = "Bone Plate", Tier = "Basic", Rarity = "Uncommon", HP = 25, DR = 0,
		Cost = { Hide = 12, Bone = 14, Scales = 3, Credits = 5000 },
		Desc = "Hide vest reinforced with ribs and shoulder bones.",
		Color = Color3.fromRGB(220, 210, 180), Trim = Color3.fromRGB(120, 85, 55), Material = Enum.Material.Limestone,
	},
	ScaleMail = {
		Name = "Scale Mail", Tier = "Advanced", Rarity = "Rare", HP = 35, DR = 0.02,
		Cost = { Scales = 18, Hide = 15, AncientResin = 6, Credits = 15000 },
		Desc = "Overlapping scales set in resin. Grind the big dinos.",
		Color = Color3.fromRGB(70, 115, 85), Trim = Color3.fromRGB(255, 170, 40), Material = Enum.Material.Slate,
	},
	ApexHarness = {
		Name = "Apex Harness", Tier = "Advanced", Rarity = "Epic", HP = 45, DR = 0.03,
		Cost = { ApexTooth = 6, Scales = 25, AncientResin = 12, Credits = 30000 },
		Desc = "Studded with Apex teeth. A real trophy.",
		Color = Color3.fromRGB(85, 60, 45), Trim = Color3.fromRGB(245, 240, 220), Material = Enum.Material.Leather,
	},

	-- fishing armour (v107): made from fishing materials (Config.Fishing)
	TidescaleVest = {
		Name = "Tidescale Vest", Tier = "Fishing", Rarity = "Rare", HP = 35, DR = 0.02,
		Cost = { ShimmerScale = 14, FishBone = 12, RiverPearl = 2, Credits = 12000 },
		Desc = "Shimmering river scales stitched onto hide. Fish it up!",
		Color = Color3.fromRGB(70, 150, 190), Trim = Color3.fromRGB(235, 235, 250), Material = Enum.Material.Glass,
	},
	MagmafinPlate = {
		Name = "Magmafin Plate", Tier = "Fishing", Rarity = "Epic", HP = 48, DR = 0.035,
		Cost = { MoltenScale = 16, MagmaPearl = 2, Scales = 10, Credits = 28000 },
		Desc = "Plates of lava-fish scale that never stop glowing.",
		Color = Color3.fromRGB(60, 35, 30), Trim = Color3.fromRGB(255, 120, 40), Material = Enum.Material.Basalt,
	},
	LeviathanScalemail = {
		Name = "Leviathan Scalemail", Tier = "Fishing", Rarity = "Legendary", HP = 62, DR = 0.05,
		Cost = { LeviathanScale = 4, RiverPearl = 6, MagmaPearl = 2, Credits = 45000 },
		Desc = "Scales of the deep. The best armour you can fish for.",
		Color = Color3.fromRGB(25, 90, 110), Trim = Color3.fromRGB(60, 230, 220), Material = Enum.Material.Metal,
	},

	-- mining armour (v113): made from ore (Config.Mining). Mine instead of hunting!
	IroncladVest = {
		Name = "Ironclad Vest", Tier = "Mining", Rarity = "Uncommon", HP = 26, DR = 0.01,
		Cost = { IronOre = 22, Hide = 4, Credits = 6000 },
		Desc = "Iron plates riveted to a miner's vest.",
		Color = Color3.fromRGB(110, 100, 95), Trim = Color3.fromRGB(190, 130, 100), Material = Enum.Material.CorrodedMetal,
	},
	JadeguardPlate = {
		Name = "Jadeguard Plate", Tier = "Mining", Rarity = "Rare", HP = 38, DR = 0.02,
		Cost = { JadeShard = 20, IronOre = 16, Sapphire = 3, Credits = 14000 },
		Desc = "Polished jade over iron. Light and tough.",
		Color = Color3.fromRGB(50, 140, 90), Trim = Color3.fromRGB(200, 240, 210), Material = Enum.Material.Marble,
	},
	GeodeCuirass = {
		Name = "Geode Cuirass", Tier = "Mining", Rarity = "Epic", HP = 50, DR = 0.035,
		Cost = { Amethyst = 10, Sapphire = 10, IronOre = 24, Credits = 30000 },
		Desc = "Cracked-open geodes set in steel. It sparkles.",
		Color = Color3.fromRGB(70, 55, 95), Trim = Color3.fromRGB(205, 130, 255), Material = Enum.Material.Glass,
	},
	SunforgedMail = {
		Name = "Sunforged Mail", Tier = "Mining", Rarity = "Legendary", HP = 64, DR = 0.05,
		Cost = { Sunstone = 8, Amethyst = 10, JadeShard = 24, Credits = 48000 },
		Desc = "Glowing golden plates forged with Sunstone.",
		Color = Color3.fromRGB(150, 100, 40), Trim = Color3.fromRGB(255, 225, 120), Material = Enum.Material.Metal,
	},
	VoidcrystalAegis = {
		Name = "Voidcrystal Aegis", Tier = "Mining", Rarity = "Mythic", HP = 80, DR = 0.07,
		Cost = { VoidCrystal = 8, Sunstone = 10, Amethyst = 14, Credits = 95000 },
		Desc = "Black crystal that drinks the light. The best armour a miner can make.",
		Color = Color3.fromRGB(30, 20, 40), Trim = Color3.fromRGB(255, 70, 180), Material = Enum.Material.Glass,
	},

	-- boss armour: each needs its boss' material (v131: one per new night boss; old ids kept for saves)
	ShadowWeave = { Name = "Thornguard", Tier = "Boss", Boss = "ThornjawRex", Rarity = "Legendary", HP = 55, DR = 0.06,
		Cost = { ShadowPelt = 6, Hide = 30, ApexTooth = 3, Credits = 40000 }, Desc = "Leafy armour bristling with thorns.",
		Color = Color3.fromRGB(60, 120, 50), Trim = Color3.fromRGB(255, 120, 180), Material = Enum.Material.Fabric },
	ColossusBulwark = { Name = "Mossback Bulwark", Tier = "Boss", Boss = "MossbackMatriarch", Rarity = "Legendary", HP = 70, DR = 0.03,
		Cost = { ColossusPlate = 6, Bone = 25, Scales = 15, Credits = 40000 }, Desc = "Thick bark plates with moss growing on them. The most raw HP.",
		Color = Color3.fromRGB(120, 90, 60), Trim = Color3.fromRGB(110, 180, 70), Material = Enum.Material.Wood },
	AbyssCarapace = { Name = "Captain's Coat", Tier = "Boss", Boss = "CaptainSnapjaw", Rarity = "Legendary", HP = 60, DR = 0.05,
		Cost = { LureCrystal = 6, Scales = 25, AncientResin = 8, Credits = 40000 }, Desc = "A pirate captain's coat with gold buttons.",
		Color = Color3.fromRGB(40, 35, 60), Trim = Color3.fromRGB(255, 200, 60), Material = Enum.Material.Fabric },
	WraithShroud = { Name = "Ghostsail Shroud", Tier = "Boss", Boss = "GhostsailSpino", Rarity = "Legendary", HP = 55, DR = 0.06,
		Cost = { WraithVeil = 6, Hide = 30, AncientResin = 8, Credits = 40000 }, Desc = "Glowing sailcloth that flaps with no wind.",
		Color = Color3.fromRGB(70, 100, 95), Trim = Color3.fromRGB(150, 255, 210), Material = Enum.Material.Fabric },
	KingsMantle = { Name = "Gummy Mantle", Tier = "Boss", Boss = "GummyKing", Rarity = "Legendary", HP = 60, DR = 0.05,
		Cost = { KingFang = 6, Scales = 20, ApexTooth = 3, Credits = 40000 }, Desc = "A royal gummy cape. Slightly sticky.",
		Color = Color3.fromRGB(220, 60, 80), Trim = Color3.fromRGB(255, 210, 60), Material = Enum.Material.Glass },
	IronAegis = { Name = "Hard Candy Aegis", Tier = "Boss", Boss = "SirJawbreaker", Rarity = "Legendary", HP = 65, DR = 0.04,
		Cost = { IronShell = 6, Bone = 25, Scales = 15, Credits = 40000 }, Desc = "Plates of hard candy. Built like a bunker.",
		Color = Color3.fromRGB(255, 140, 200), Trim = Color3.fromRGB(255, 255, 255), Material = Enum.Material.SmoothPlastic },
	ClockworkPlate = { Name = "Clockwork Plate", Tier = "Boss", Boss = "WindupTyrant", Rarity = "Legendary", HP = 60, DR = 0.05,
		Cost = { WindupKey = 6, Scrap = 30, Scales = 10, Credits = 40000 }, Desc = "Tin-toy armour with a little key on the back.",
		Color = Color3.fromRGB(60, 120, 225), Trim = Color3.fromRGB(240, 195, 50), Material = Enum.Material.Metal },
	BouncePadding = { Name = "Bounce Padding", Tier = "Boss", Boss = "BoingoBronto", Rarity = "Legendary", HP = 68, DR = 0.035,
		Cost = { SpringCoil = 6, Hide = 25, Scales = 15, Credits = 40000 }, Desc = "Squishy toy padding. Bites just bounce off.",
		Color = Color3.fromRGB(255, 140, 60), Trim = Color3.fromRGB(70, 140, 255), Material = Enum.Material.SmoothPlastic },
	WoollyCoat = { Name = "Woolly Coat", Tier = "Boss", Boss = "FrostbiteMammoth", Rarity = "Legendary", HP = 70, DR = 0.03,
		Cost = { MammothTusk = 6, Hide = 30, Scales = 10, Credits = 40000 }, Desc = "Warm mammoth fur with tusk shoulder guards.",
		Color = Color3.fromRGB(130, 90, 60), Trim = Color3.fromRGB(235, 225, 205), Material = Enum.Material.Fabric },
	FrostfeatherMail = { Name = "Frostfeather Mail", Tier = "Boss", Boss = "Frostwing", Rarity = "Legendary", HP = 55, DR = 0.06,
		Cost = { FrostFeather = 6, Scales = 20, AncientResin = 8, Credits = 40000 }, Desc = "Icy feathers that never melt.",
		Color = Color3.fromRGB(150, 210, 245), Trim = Color3.fromRGB(240, 250, 255), Material = Enum.Material.Glass },
	WarlordPlate = { Name = "Volcano Plate", Tier = "Boss", Boss = "VolcanoRex", Rarity = "Legendary", HP = 60, DR = 0.05,
		Cost = { MagmaHorn = 6, Scales = 20, ApexTooth = 3, Credits = 40000 }, Desc = "Horned pauldrons with lava in the cracks.",
		Color = Color3.fromRGB(60, 45, 40), Trim = Color3.fromRGB(255, 90, 20), Material = Enum.Material.Basalt },
	CinderMail = { Name = "Obsidian Mail", Tier = "Boss", Boss = "ObsidianTrike", Rarity = "Legendary", HP = 60, DR = 0.05,
		Cost = { EmberScale = 6, Scales = 20, AncientResin = 8, Credits = 40000 }, Desc = "Black glass scales that glow when hit.",
		Color = Color3.fromRGB(35, 30, 45), Trim = Color3.fromRGB(255, 110, 30), Material = Enum.Material.Glass },

	PrimalWarplate = {
		Name = "Primal Warplate", Tier = "Mythic", Rarity = "Mythic", HP = 80, DR = 0.07,
		Cost = { PrimalCore = 2, KingFang = 3, EmberScale = 3, IronShell = 3, WraithVeil = 3, Credits = 90000 },
		Desc = "The best armour in the valley. Needs four different boss materials.",
		Color = Color3.fromRGB(40, 35, 30), Trim = Color3.fromRGB(255, 210, 80), Material = Enum.Material.Metal,
	},

	-- Rebirth armour (v139): only from the Rebirth shop (Config.Rebirth), never crafted. HP and DR grow with
	-- your Explorer Level (Rebirth.Armor: 25% at Level 1, full from Level 20); the numbers here are full power.
	ChronoVest = {
		Name = "Chrono Vest", Tier = "Rebirth", Rarity = "Rebirth", Rebirth = true, HP = 60, DR = 0.04,
		Desc = "A vest with a little clock on the chest. Grows with your level.",
		Color = Color3.fromRGB(40, 48, 96), Trim = Color3.fromRGB(70, 235, 255), Material = Enum.Material.SmoothPlastic,
	},
	ChronoPlate = {
		Name = "Chrono Plate", Tier = "Rebirth", Rarity = "Rebirth", Rebirth = true, HP = 85, DR = 0.07,
		Desc = "Silver time-plates with gold gears. Grows with your level.",
		Color = Color3.fromRGB(190, 205, 235), Trim = Color3.fromRGB(255, 205, 80), Material = Enum.Material.Metal,
	},
	InfinityArmour = {
		Name = "Infinity Armour", Tier = "Rebirth", Rarity = "Rebirth", Rebirth = true, HP = 100, DR = 0.09,
		Desc = "The best armour there is: a suit of frozen time. Grows with your level.",
		Color = Color3.fromRGB(28, 36, 70), Trim = Color3.fromRGB(70, 235, 255), Material = Enum.Material.Glass,
	},
}

-- the rebirth armour, for the Inventory list (only the ones you own show)
Loot.RebirthArmorOrder = { "ChronoVest", "ChronoPlate", "InfinityArmour" }

Loot.ArmorOrder = {
	"HideVest", "BonePlate", "ScaleMail", "ApexHarness",
	"TidescaleVest", "MagmafinPlate", "LeviathanScalemail",
	"IroncladVest", "JadeguardPlate", "GeodeCuirass", "SunforgedMail", "VoidcrystalAegis",
	"ShadowWeave", "ColossusBulwark", "AbyssCarapace", "WraithShroud", "KingsMantle", "IronAegis",
	"ClockworkPlate", "BouncePadding", "WoollyCoat", "FrostfeatherMail", "WarlordPlate", "CinderMail",
	"PrimalWarplate",
}

-- Boss loot as a list for the proximity panel: { { Name, Chance, Rarity, Kind } }
function Loot.BossTable(bossId: string): { any }
	local out = {}
	local matId = Loot.BossMaterial[bossId]
	local mat = matId and Loot.Materials[matId]
	if mat then
		table.insert(out, { Name = mat.Name, Chance = 1, Rarity = mat.Rarity, Kind = "Material", Note = `x{Loot.Boss.MaterialMin}` })
		table.insert(out, { Name = mat.Name .. " (2nd)", Chance = Loot.Boss.SecondChance, Rarity = mat.Rarity, Kind = "Material" })
	end
	for _, row in Loot.Boss.BonusBasic do
		local m = Loot.Materials[row[1]]
		table.insert(out, { Name = m.Name, Chance = row[2], Rarity = m.Rarity, Kind = "Material", Note = if row[3] ~= row[4] then `x{row[3]}-{row[4]}` else nil })
	end
	table.insert(out, { Name = Loot.Materials.PrimalCore.Name, Chance = Loot.Boss.CoreChance, Rarity = "Legendary", Kind = "Material" })
	local Weapons = require(script.Parent.Weapons)
	for _, wid in Loot.BossWeapons[bossId] or {} do
		local w = Weapons.List[wid]
		if w then
			table.insert(out, { Name = w.Name, Chance = Loot.Boss.WeaponChance, Rarity = "Mythic", Kind = "Weapon" })
		end
	end
	return out
end

return Loot
