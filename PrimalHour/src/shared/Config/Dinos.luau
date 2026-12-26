-- Dino roster: stats, behaviour and look (built from parts by Shared.Modules.DinoBuilder).
-- Payout = Credits for a day kill (night x1.75, capture x1.5). Size ~ body length in studs / 2
-- and drives model scale, footstep camera shake and "small dino" rules (Size <= 6).
--
-- Form: Biped | Quad | Sauropod | Flyer | Croc
-- Behavior: Docile (flees) | Territorial (charges if close/hurt) | Predator (stalks, attacks)
--           | Mutant (predator, extra tricks) | Apex (boss)
-- Group: Solo | Herd | Pack | Flock | Swarm | Boss  (GroupSize = {min, max})

local DangerClasses = {
	Docile = { Color = Color3.fromRGB(40, 190, 180), Order = 1 },
	Territorial = { Color = Color3.fromRGB(240, 200, 40), Order = 2 },
	Predator = { Color = Color3.fromRGB(255, 130, 30), Order = 3 },
	Mutant = { Color = Color3.fromRGB(220, 50, 200), Order = 4 },
	Apex = { Color = Color3.fromRGB(200, 20, 40), Order = 5 },
}

local C = Color3.fromRGB

local Dinos = {
	-- Day roster ------------------------------------------------------------------------------------
	Parasaurolophus = {
		Danger = "Docile", Diet = "Herbivore", Health = 160, Payout = 12, Size = 9, Group = "Herd", GroupSize = { 3, 5 },
		Times = { "Dawn", "Day", "Dusk" }, Biomes = { "Fernwood", "Riverbend" },
		-- (v152: it fights back now, a slow crest headbutt, instead of only ever running)
		Speed = { Walk = 8, Run = 24 }, Damage = 8, AttackRange = 7, AttackCooldown = 2.2, Sight = 70,
		Form = "Biped", Look = { Primary = C(120, 140, 90), Secondary = C(210, 200, 160), Accent = C(200, 90, 50), Crest = "Tube", Neck = 0.9 },
		Description = "Herds that hum to each other through hollow crests.",
	},
	Gallimimus = {
		Danger = "Docile", Diet = "Omnivore", Health = 70, Payout = 9, Size = 5, Group = "Flock", GroupSize = { 4, 6 },
		Times = { "Dawn", "Day", "Dusk" }, Biomes = { "Fernwood" },
		Speed = { Walk = 10, Run = 34 }, Damage = 6, AttackRange = 5, AttackCooldown = 1.6, Sight = 80, -- kicks if you corner it
		Form = "Biped", Look = { Primary = C(170, 150, 110), Secondary = C(230, 220, 190), Accent = C(120, 90, 60), Neck = 1.4, Slim = true, Beak = true },
		Description = "Fast, skittish ostrich-dinos. Hard to catch, easy to spook.",
	},
	Pachycephalosaurus = {
		Danger = "Territorial", Diet = "Herbivore", Health = 140, Payout = 18, Size = 5, Group = "Solo", GroupSize = { 1, 2 },
		Times = { "Dawn", "Day", "Dusk" }, Biomes = { "Fernwood", "Redstone" },
		Speed = { Walk = 7, Run = 26 }, Damage = 12, PlayerBite = 22, AttackRange = 6, AttackCooldown = 2.2, Sight = 60, Territory = 40, -- (v102: wild ones really fight now; PlayerBite keeps Dino Mode's headbutt)
		Form = "Biped", Look = { Primary = C(150, 110, 80), Secondary = C(220, 190, 150), Accent = C(240, 230, 210), Dome = true },
		Description = "Charges with a bone-dome skull if you get too close.",
	},
	Triceratops = {
		Danger = "Territorial", Diet = "Herbivore", Health = 600, Payout = 45, Size = 12, Group = "Herd", GroupSize = { 2, 3 },
		Times = { "Dawn", "Day", "Dusk" }, Biomes = { "Riverbend", "TarPits" },
		Speed = { Walk = 6, Run = 20 }, Damage = 35, AttackRange = 10, AttackCooldown = 2.5, Sight = 60, Territory = 40,
		Form = "Quad", Look = { Primary = C(110, 100, 80), Secondary = C(170, 160, 130), Accent = C(170, 60, 40), Frill = true, Horns = 3 },
		Description = "Three horns, one temper. Will charge anything inside its personal space.",
	},
	Ankylosaurus = {
		Danger = "Territorial", Diet = "Herbivore", Health = 750, Payout = 45, Size = 12, Group = "Solo", GroupSize = { 1, 1 },
		Times = { "Dawn", "Day", "Dusk" }, Biomes = { "TarPits", "Mirelight", "Cinder" },
		Speed = { Walk = 5, Run = 14 }, Damage = 40, AttackRange = 12, AttackCooldown = 3, Sight = 40, Territory = 30, SedationResist = 2,
		Form = "Quad", Look = { Primary = C(100, 90, 70), Secondary = C(150, 140, 110), Accent = C(70, 60, 50), Plates = true, Club = true, LowBody = true },
		Description = "A walking tank. Belly shots only; the tail club breaks bones.",
	},
	Dilophosaurus = {
		Danger = "Predator", Diet = "Carnivore", Health = 180, Payout = 45, Size = 6, Group = "Solo", GroupSize = { 1, 2 },
		Times = { "Dawn", "Day", "Dusk" }, Biomes = { "TarPits", "Mirelight", "Cinder" },
		Speed = { Walk = 8, Run = 24 }, Damage = 16, AttackRange = 6, AttackCooldown = 1.6, Sight = 60,
		Spit = { Range = 30, Damage = 10, Blind = 3, Cooldown = 6 },
		Form = "Biped", Look = { Primary = C(110, 120, 70), Secondary = C(200, 190, 120), Accent = C(230, 70, 40), DoubleCrest = true },
		Description = "Spits blinding venom before it closes in.",
	},
	Compsognathus = {
		Danger = "Territorial", Diet = "Carnivore", Health = 15, Payout = 8, Size = 1.5, Group = "Swarm", GroupSize = { 5, 8 },
		Times = { "Dawn", "Day", "Dusk" }, Biomes = { "Fernwood", "Mirelight" },
		Speed = { Walk = 10, Run = 26 }, Damage = 3, AttackRange = 3, AttackCooldown = 1.1, Sight = 55, Territory = 35,
		Form = "Biped", Look = { Primary = C(100, 130, 70), Secondary = C(200, 200, 150), Accent = C(60, 80, 40), Slim = true },
		Description = "One is cute. Eight is a problem.",
	},
	Pteranodon = {
		Danger = "Predator", Diet = "Piscivore", Health = 120, Payout = 40, Size = 6, Group = "Flock", GroupSize = { 2, 4 },
		Times = { "Dawn", "Day", "Dusk" }, Biomes = { "Redstone", "Riverbend" }, Flyer = true,
		Speed = { Walk = 26, Run = 50 }, Damage = 14, AttackRange = 7, AttackCooldown = 3, Sight = 110,
		Form = "Flyer", Look = { Primary = C(150, 120, 100), Secondary = C(220, 200, 170), Accent = C(200, 80, 40), Crest = "Back" },
		Description = "Circles the canyons and dives on anything that looks like lunch.",
	},
	Velociraptor = {
		Danger = "Predator", Diet = "Carnivore", Health = 110, Payout = 55, Size = 3, Group = "Pack", GroupSize = { 3, 4 },
		Times = { "Dawn", "Day", "Dusk" }, Biomes = { "Fernwood", "Redstone", "Cinder" },
		Speed = { Walk = 10, Run = 28 }, Damage = 7, AttackRange = 5, AttackCooldown = 1.6, Sight = 90,
		Form = "Biped", Look = { Primary = C(130, 100, 70), Secondary = C(210, 190, 150), Accent = C(60, 40, 30), Stripes = true, Feathers = true, Claws = true },
		Description = "Coordinated pack hunters. If you see one, the other two see you.",
	},

	-- Night roster ------------------------------------------------------------------------------------
	Utahraptor = {
		Danger = "Predator", Diet = "Carnivore", Health = 260, Payout = 90, Size = 6, Group = "Pack", GroupSize = { 2, 3 },
		Times = { "Night" }, Biomes = { "Fernwood", "TarPits", "Redstone", "Riverbend", "Cinder" },
		Speed = { Walk = 10, Run = 28 }, Damage = 11, AttackRange = 6, AttackCooldown = 1.6, Sight = 100,
		Form = "Biped", Look = { Primary = C(70, 60, 60), Secondary = C(150, 130, 110), Accent = C(180, 40, 30), Stripes = true, Feathers = true, Claws = true },
		Description = "Night ambush packs. They wait in the ferns until you pass.",
	},
	ShadowbackAllosaurus = {
		DisplayName = "Shadowback Allosaurus", Danger = "Mutant", Diet = "Carnivore", Health = 1400, Payout = 220, Size = 14, Group = "Solo", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = { "Fernwood", "TarPits", "Redstone", "Cinder" }, NightStealth = true,
		Speed = { Walk = 8, Run = 24 }, Damage = 55, AttackRange = 12, AttackCooldown = 2, Sight = 120,
		Form = "Biped", Look = { Primary = C(28, 28, 36), Secondary = C(50, 50, 60), Accent = C(120, 255, 200), BrowRidges = true, GlowEyes = true },
		Description = "Mutated hide drinks the moonlight. Almost invisible until it's too late.",
	},
	GlowjawSpinosaurus = {
		DisplayName = "Glowjaw Spinosaurus", Danger = "Mutant", Diet = "Piscivore", Health = 1800, Payout = 280, Size = 16, Group = "Solo", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = { "Mirelight", "Riverbend" }, Lure = true,
		Speed = { Walk = 7, Run = 20 }, Damage = 60, AttackRange = 14, AttackCooldown = 2.4, Sight = 90,
		Form = "Biped", Look = { Primary = C(50, 80, 80), Secondary = C(120, 150, 140), Accent = C(80, 255, 220), Sail = true, LongSnout = true, GlowLure = true },
		Description = "A glowing lure under its jaw draws in the curious. Don't follow the light.",
	},
	Therizinosaurus = {
		Danger = "Predator", Diet = "Herbivore", Health = 900, Payout = 110, Size = 13, Group = "Solo", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = { "Fernwood", "Mirelight" },
		Speed = { Walk = 6, Run = 18 }, Damage = 45, AttackRange = 12, AttackCooldown = 2, Sight = 60, Territory = 45,
		Form = "Biped", Look = { Primary = C(120, 110, 90), Secondary = C(190, 180, 150), Accent = C(240, 230, 210), Feathers = true, BigClaws = true, Neck = 1.3, Beak = true },
		Description = "A herbivore with meter-long claws and no patience.",
	},
	AshbornCarnotaurus = {
		DisplayName = "Ashborn Carnotaurus", Danger = "Mutant", Diet = "Carnivore", Health = 1100, Payout = 200, Size = 12.5, Group = "Solo", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = { "Cinder" }, FireCharge = true, LavaImmune = true,
		Speed = { Walk = 9, Run = 30 }, Damage = 50, AttackRange = 11, AttackCooldown = 2, Sight = 110,
		Breath = { Range = 28, Angle = 40, Dps = 30, Duration = 1.6, Cooldown = 9 },
		Form = "Biped", Look = { Primary = C(60, 30, 26), Secondary = C(120, 60, 40), Accent = C(255, 110, 30), Horns = 2, GlowCracks = true },
		Description = "Volcanic mutant. Charges through fire it breathes itself.",
	},
	Deinosuchus = {
		Danger = "Predator", Diet = "Carnivore", Health = 800, Payout = 110, Size = 12, Group = "Solo", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = { "Riverbend", "Mirelight" }, Aquatic = true,
		Speed = { Walk = 5, Run = 22 }, Damage = 45, AttackRange = 9, AttackCooldown = 2.2, Sight = 50,
		Form = "Croc", Look = { Primary = C(60, 70, 50), Secondary = C(150, 150, 110), Accent = C(40, 45, 35) },
		Description = "A crocodile the size of a bus. Watch the riverbanks.",
	},
	MireWraith = {
		DisplayName = "Mire Wraith", Danger = "Mutant", Diet = "Carnivore", Health = 450, Payout = 160, Size = 5, Group = "Pack", GroupSize = { 2, 3 },
		Times = { "Night" }, Biomes = { "Mirelight" }, Mimic = true,
		Speed = { Walk = 11, Run = 32 }, Damage = 18, AttackRange = 6, AttackCooldown = 1.4, Sight = 90,
		Form = "Biped", Look = { Primary = C(40, 50, 45), Secondary = C(90, 110, 100), Accent = C(170, 255, 140), Feathers = true, Claws = true, GlowEyes = true, Slim = true },
		Description = "A mutant raptor that mimics Ranger voices. If someone calls for help in the swamp, it isn't someone.",
	},

	-- Biome creatures (v135): every biome has one creature of its own for the day and one for the night that
	-- isn't a dinosaur, with moves no dino has (CreatureMoves). Own box-rig models (tools/creatures/roster
	-- creature_kit.py). Creature = true: not a dinosaur (Journal / Dino Mode text). AnimStyle borrows a themed
	-- biome's walk (Candy hop, Toy tick, Ice plod + frosty breath) without the themed recolour.
	-- Fernwood Jungle
	Glyptodon = {
		Danger = "Territorial", Diet = "Herbivore", Health = 520, Payout = 38, Size = 10, Group = "Solo", GroupSize = { 1, 2 },
		Times = { "Dawn", "Day", "Dusk" }, Biomes = { "Fernwood" }, Creature = true,
		Speed = { Walk = 5, Run = 17 }, Damage = 26, AttackRange = 9, AttackCooldown = 2.4, Sight = 45, Territory = 30, SedationResist = 2,
		Form = "Quad", Look = { Primary = C(176, 138, 94), Secondary = C(230, 210, 168), Accent = C(230, 200, 144) },
		Description = "A giant armoured armadillo. It curls into a ball and bowls you over, then hides in its shell.",
	},
	Smilodon = {
		DisplayName = "Sabre-Tooth", Danger = "Predator", Diet = "Carnivore", Health = 380, Payout = 100, Size = 8, Group = "Solo", GroupSize = { 1, 2 },
		Times = { "Night" }, Biomes = { "Fernwood" }, Creature = true,
		Speed = { Walk = 9, Run = 32 }, Damage = 22, AttackRange = 7, AttackCooldown = 1.6, Sight = 100,
		Form = "Quad", Look = { Primary = C(227, 170, 92), Secondary = C(247, 232, 200), Accent = C(138, 84, 40) },
		Description = "A sabre-toothed cat. It slips into the ferns, prowls round behind you and pounces.",
	},
	-- Candy Land
	GummyBear = {
		DisplayName = "Gummy Bear", Danger = "Territorial", Diet = "Omnivore", Health = 650, Payout = 50, Size = 9, Group = "Solo", GroupSize = { 1, 1 },
		Times = { "Dawn", "Day", "Dusk" }, Biomes = { "TarPits" }, Creature = true, AnimStyle = "Candy",
		Speed = { Walk = 6, Run = 20 }, Damage = 28, AttackRange = 8, AttackCooldown = 2.2, Sight = 55, Territory = 35,
		Form = "Quad", Look = { Primary = C(255, 90, 106), Secondary = C(255, 184, 192), Accent = C(200, 48, 60) },
		Description = "A huge jelly bear. It belly-flops onto you, throws gumdrops, and hurt it enough and it splits into little bears.",
	},
	JellyBat = {
		DisplayName = "Jelly Bat", Danger = "Predator", Diet = "Carnivore", Health = 140, Payout = 60, Size = 6, Group = "Flock", GroupSize = { 2, 3 },
		Times = { "Night" }, Biomes = { "TarPits" }, Flyer = true, Creature = true, AnimStyle = "Candy",
		Speed = { Walk = 24, Run = 44 }, Damage = 10, AttackRange = 7, AttackCooldown = 2.6, Sight = 110,
		Form = "Flyer", Look = { Primary = C(168, 94, 226), Secondary = C(220, 182, 255), Accent = C(255, 138, 216) },
		Description = "Grape-gummy vampire bats. A screech that leaves you seeing stars, then a swoop that steals your health.",
	},
	-- Toy Box
	SqueakyToad = {
		DisplayName = "Squeaky Toad", Danger = "Territorial", Diet = "Carnivore", Health = 300, Payout = 40, Size = 7, Group = "Herd", GroupSize = { 2, 3 },
		Times = { "Dawn", "Day", "Dusk" }, Biomes = { "Redstone" }, Creature = true, AnimStyle = "Toy",
		Speed = { Walk = 7, Run = 22 }, Damage = 16, AttackRange = 7, AttackCooldown = 2, Sight = 60, Territory = 35,
		Form = "Quad", Look = { Primary = C(90, 208, 74), Secondary = C(255, 228, 90), Accent = C(255, 210, 58) },
		Description = "A rubber wind-up toad. BOING! It bounces in from far away and yanks you close with its tongue.",
	},
	TinRobot = {
		DisplayName = "Tin Robot", Danger = "Predator", Diet = "Carnivore", Health = 900, Payout = 120, Size = 10, Group = "Solo", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = { "Redstone" }, Creature = true, AnimStyle = "Toy",
		Speed = { Walk = 7, Run = 20 }, Damage = 30, AttackRange = 9, AttackCooldown = 2.2, Sight = 110, SedationResist = 3,
		Form = "Biped", Look = { Primary = C(184, 198, 212), Secondary = C(238, 242, 246), Accent = C(232, 64, 42) },
		Description = "A wind-up tin robot that comes alive at night. Toy rockets, laser eyes and a whirling spin.",
	},
	-- Ice Age
	WoollyRhino = {
		DisplayName = "Woolly Rhino", Danger = "Territorial", Diet = "Herbivore", Health = 800, Payout = 55, Size = 12, Group = "Solo", GroupSize = { 1, 2 },
		Times = { "Dawn", "Day", "Dusk" }, Biomes = { "Mirelight" }, Creature = true, AnimStyle = "Ice",
		Speed = { Walk = 5, Run = 22 }, Damage = 38, AttackRange = 10, AttackCooldown = 2.6, Sight = 50, Territory = 40, SedationResist = 2,
		Form = "Quad", Look = { Primary = C(184, 131, 90), Secondary = C(226, 196, 154), Accent = C(244, 236, 216) },
		Description = "A shaggy Ice Age rhino. It ploughs through the snow leaving icy ground behind and flings snowballs with its horn.",
	},
	Yeti = {
		Danger = "Mutant", Diet = "Omnivore", Health = 1300, Payout = 180, Size = 12, Group = "Solo", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = { "Mirelight" }, Creature = true, AnimStyle = "Ice",
		Speed = { Walk = 8, Run = 24 }, Damage = 42, AttackRange = 10, AttackCooldown = 2.2, Sight = 100, SedationResist = 4,
		Form = "Biped", Look = { Primary = C(242, 248, 255), Secondary = C(168, 220, 255), Accent = C(90, 208, 255) },
		Description = "The snow ape of the Ice Age. Snowball barrages, ice spikes and a roar that freezes you solid.",
	},
	-- Magma Fields
	EmberHog = {
		DisplayName = "Ember Hog", Danger = "Territorial", Diet = "Omnivore", Health = 450, Payout = 45, Size = 9, Group = "Solo", GroupSize = { 1, 2 },
		Times = { "Dawn", "Day", "Dusk" }, Biomes = { "Cinder" }, Creature = true, LavaImmune = true,
		Speed = { Walk = 7, Run = 26 }, Damage = 26, AttackRange = 8, AttackCooldown = 2, Sight = 60, Territory = 40,
		Form = "Quad", Look = { Primary = C(134, 104, 92), Secondary = C(224, 160, 112), Accent = C(255, 122, 30) },
		Description = "A volcano pig with a mane of hot bristles. Its tusk charge leaves fire behind, and it snorts blinding ash.",
	},
	MagmaGolem = {
		DisplayName = "Magma Golem", Danger = "Mutant", Diet = "Omnivore", Health = 1600, Payout = 230, Size = 11.5, Group = "Solo", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = { "Cinder" }, Creature = true, LavaImmune = true,
		Speed = { Walk = 6, Run = 17 }, Damage = 52, AttackRange = 11, AttackCooldown = 2.6, Sight = 90, SedationResist = 5,
		Form = "Biped", Look = { Primary = C(114, 102, 110), Secondary = C(168, 112, 76), Accent = C(255, 122, 30) },
		Description = "A walking heap of hot rock with a lava heart. Fist slams, magma bombs, and rock armour when it's hurt.",
	},

	-- Deep Mines (v113): only spawn inside the cave maze (DinoService spawnCaveNear), any time of day.
	Gloomstalker = {
		Danger = "Predator", Diet = "Carnivore", Health = 220, Payout = 70, Size = 4, Group = "Pack", GroupSize = { 2, 3 },
		Times = { "Dawn", "Day", "Dusk", "Night" }, Biomes = {}, Cave = true,
		Speed = { Walk = 9, Run = 27 }, Damage = 10, AttackRange = 5, AttackCooldown = 1.4, Sight = 70,
		Form = "Biped", Look = { Primary = C(200, 196, 190), Secondary = C(235, 230, 222), Accent = C(120, 200, 255), Slim = true, Claws = true, GlowEyes = true, BrowRidges = true, Shards = true },
		Description = "Pale, eyeless raptors that hunt the Deep Mines by sound. Their eyes glow in the dark... even though they can't see.",
	},
	CrystalbackGeodon = {
		DisplayName = "Crystalback Geodon", Danger = "Territorial", Diet = "Herbivore", Health = 1300, Payout = 160, Size = 11, Group = "Solo", GroupSize = { 1, 1 },
		Times = { "Dawn", "Day", "Dusk", "Night" }, Biomes = {}, Cave = true, OreDrop = true,
		Speed = { Walk = 5, Run = 17 }, Damage = 42, AttackRange = 10, AttackCooldown = 2.6, Sight = 45, Territory = 35, SedationResist = 3,
		Form = "Quad", Look = { Primary = C(70, 62, 78), Secondary = C(120, 110, 125), Accent = C(170, 110, 255), Crystals = true, LowBody = true, GlowCracks = true },
		Stomp = { Radius = 14, Damage = 24, Cooldown = 12 },
		Description = "An armoured cave grazer that eats rock. Gems grow on its back, and it drops ore when it falls.",
	},

	-- Biome caves (v114): every mountain biome has its own cave with its own residents.
	Grottosuchus = {
		Danger = "Predator", Diet = "Piscivore", Health = 620, Payout = 95, Size = 9, Group = "Solo", GroupSize = { 1, 1 },
		Times = { "Dawn", "Day", "Dusk", "Night" }, Biomes = {}, Cave = true,
		Speed = { Walk = 5, Run = 21 }, Damage = 32, AttackRange = 8, AttackCooldown = 2, Sight = 45,
		TailSweep = { Radius = 13, Damage = 20, Cooldown = 8 },
		Form = "Croc", Look = { Primary = C(150, 170, 180), Secondary = C(210, 225, 230), Accent = C(90, 220, 255), GlowEyes = true, Shards = true },
		Description = "A pale cave croc from the Drowned Grotto. It waits in the dark pools with only its glowing eyes showing.",
	},
	Tarclaw = {
		Danger = "Predator", Diet = "Carnivore", Health = 210, Payout = 65, Size = 4, Group = "Pack", GroupSize = { 2, 3 },
		Times = { "Dawn", "Day", "Dusk", "Night" }, Biomes = {}, Cave = true,
		Speed = { Walk = 9, Run = 26 }, Damage = 9, AttackRange = 5, AttackCooldown = 1.4, Sight = 70,
		Spit = { Range = 28, Damage = 8, Blind = 2.5, Cooldown = 7, Color = C(30, 26, 24) },
		Form = "Biped", Look = { Primary = C(42, 38, 36), Secondary = C(90, 80, 70), Accent = C(255, 170, 60), Claws = true, Feathers = true, GlowEyes = true },
		Description = "Sticky-feathered raptors from the Gumdrop Caverns. They flick blobs of tar to blind you, then rush in.",
	},
	Rubyhorn = {
		Danger = "Territorial", Diet = "Herbivore", Health = 950, Payout = 120, Size = 10, Group = "Solo", GroupSize = { 1, 2 },
		Times = { "Dawn", "Day", "Dusk", "Night" }, Biomes = {}, Cave = true, SedationResist = 2,
		Speed = { Walk = 5, Run = 20 }, Damage = 36, AttackRange = 9, AttackCooldown = 2.4, Sight = 50, Territory = 35,
		Roar = { Radius = 24, Stun = 1, Cooldown = 20 },
		Form = "Quad", Look = { Primary = C(110, 60, 50), Secondary = C(170, 120, 100), Accent = C(255, 40, 70), Frill = true, Horns = 3, Crystals = true },
		Description = "Its horns are pure ruby. Lives in the Toy Chest Vaults and charges anything that gets near its gems.",
	},
	Glowmaw = {
		Danger = "Predator", Diet = "Carnivore", Health = 420, Payout = 105, Size = 7, Group = "Solo", GroupSize = { 1, 1 },
		Times = { "Dawn", "Day", "Dusk", "Night" }, Biomes = {}, Cave = true,
		Speed = { Walk = 6, Run = 23 }, Damage = 24, AttackRange = 7, AttackCooldown = 1.8, Sight = 60,
		Roar = { Radius = 20, Stun = 1, Cooldown = 18 },
		Form = "Biped", Look = { Primary = C(30, 50, 60), Secondary = C(70, 110, 120), Accent = C(120, 255, 170), GlowLure = true, LongSnout = true, GlowEyes = true, Slim = true, Shards = true },
		Description = "A lantern-jawed hunter of the Frostbite Caverns. The friendly green light in the dark is its lure.",
	},
	Emberfang = {
		Danger = "Predator", Diet = "Carnivore", Health = 280, Payout = 95, Size = 4.5, Group = "Pack", GroupSize = { 2, 2 },
		Times = { "Dawn", "Day", "Dusk", "Night" }, Biomes = {}, Cave = true, LavaImmune = true,
		Speed = { Walk = 10, Run = 27 }, Damage = 9, AttackRange = 5, AttackCooldown = 1.6, Sight = 75,
		FireSpit = { Range = 34, Damage = 11, Burn = 3, Radius = 5, Cooldown = 8 },
		Pounce = { Range = 24, Damage = 14, Cooldown = 8 },
		Form = "Biped", Look = { Primary = C(60, 30, 24), Secondary = C(120, 60, 36), Accent = C(255, 120, 30), Feathers = true, Claws = true, GlowCracks = true, GlowEyes = true },
		Description = "Magma Depths raptors with lava under their scales. They lob fire, then pounce from the smoke.",
	},
	Magmajaw = {
		Danger = "Mutant", Diet = "Carnivore", Health = 2300, Payout = 320, Size = 13, Group = "Solo", GroupSize = { 1, 1 },
		Times = { "Dawn", "Day", "Dusk", "Night" }, Biomes = {}, Cave = true, LavaImmune = true, SedationResist = 4,
		Speed = { Walk = 7, Run = 22 }, Damage = 48, AttackRange = 11, AttackCooldown = 2.2, Sight = 90,
		Breath = { Range = 26, Angle = 40, Dps = 26, Duration = 1.6, Cooldown = 9 },
		Eruption = { Radius = 18, Damage = 30, Cooldown = 11 },
		Form = "Biped", Look = { Primary = C(40, 26, 24), Secondary = C(90, 46, 30), Accent = C(255, 100, 20), BigHead = true, BrowRidges = true, Horns = 2, GlowCracks = true, GlowEyes = true },
		Description = "The heart of the Magma Depths. It breathes fire and stomps the floor into lava. Bring your best gear.",
	},

	-- Apex bosses ---------------------------------------------------------------------------------------
	TyrannusRex = {
		DisplayName = "Tyrannus Rex", Danger = "Apex", Diet = "Carnivore", Health = 25000, Payout = 2500, Size = 26, Group = "Boss", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = { "Fernwood", "TarPits" },
		Speed = { Walk = 9, Run = 26 }, Damage = 70, AttackRange = 20, AttackCooldown = 2.4, Sight = 160, SedationResist = 8,
		Phases = { 0.66, 0.33 }, Roar = { Radius = 60, Stun = 1.5, Cooldown = 18 }, TailSweep = { Radius = 22, Damage = 40, Cooldown = 9 },
		Form = "Biped", Look = { Primary = C(90, 70, 55), Secondary = C(170, 150, 120), Accent = C(120, 40, 30), BrowRidges = true, BigHead = true },
		Description = "The king of the valley. Three phases, each angrier than the last.",
	},
	-- v171: only in survival runs (Services/Survival/Stalker drives it; it can't be killed, only scared by light)
	-- Survival runs only (v179): wild dinos by day, and the Husks, the Stalker's own pack (tools/creatures/roster/run_kit.py)
	Microceratus = {
		DisplayName = "Microceratus", Danger = "Docile", Diet = "Omnivore", Health = 20, Payout = 0, Size = 2.5, Group = "Solo", GroupSize = { 1, 1 },
		Times = { "Day" }, Biomes = {}, Creature = true,
		Speed = { Walk = 7, Run = 25 }, Damage = 1, AttackRange = 6, AttackCooldown = 1.8, Sight = 60,
		Form = "Quad", Look = { Primary = C(217, 162, 78), Secondary = C(251, 238, 203), Accent = C(240, 196, 104), Frill = true },
		Description = "Tiny, quick and shy.",
	},
	Ouranosaurus = {
		DisplayName = "Ouranosaurus", Danger = "Docile", Diet = "Omnivore", Health = 60, Payout = 0, Size = 3.7, Group = "Solo", GroupSize = { 1, 1 },
		Times = { "Day" }, Biomes = {}, Creature = true,
		Speed = { Walk = 6, Run = 21 }, Damage = 5, AttackRange = 6, AttackCooldown = 1.8, Sight = 60,
		Form = "Biped", Look = { Primary = C(95, 174, 134), Secondary = C(243, 236, 196), Accent = C(240, 135, 60) },
		Description = "Eats leaves. Runs away when you come close.",
	},
	Styracosaurus = {
		DisplayName = "Styracosaurus", Danger = "Territorial", Diet = "Omnivore", Health = 100, Payout = 0, Size = 4, Group = "Solo", GroupSize = { 1, 1 },
		Times = { "Day" }, Biomes = {}, Creature = true,
		Speed = { Walk = 6, Run = 22 }, Damage = 10, AttackRange = 6, AttackCooldown = 1.8, Sight = 60,
		Form = "Quad", Look = { Primary = C(201, 103, 74), Secondary = C(242, 217, 176), Accent = C(240, 182, 76), Frill = true, Horns = 3 },
		Description = "Lowers its big horn and charges.",
	},
	Deinonychus = {
		DisplayName = "Deinonychus", Danger = "Predator", Diet = "Omnivore", Health = 90, Payout = 0, Size = 3.5, Group = "Solo", GroupSize = { 1, 1 },
		Times = { "Day" }, Biomes = {}, Creature = true,
		Speed = { Walk = 8, Run = 24 }, Damage = 8, AttackRange = 6, AttackCooldown = 1.8, Sight = 60,
		Form = "Biped", Look = { Primary = C(63, 136, 160), Secondary = C(240, 232, 204), Accent = C(255, 138, 52) },
		Description = "Never hunts alone.",
	},
	Stegosaurus = {
		DisplayName = "Stegosaurus", Danger = "Territorial", Diet = "Omnivore", Health = 300, Payout = 0, Size = 5.6, Group = "Solo", GroupSize = { 1, 1 },
		Times = { "Day" }, Biomes = {}, Creature = true,
		Speed = { Walk = 5, Run = 18 }, Damage = 24, AttackRange = 6, AttackCooldown = 1.8, Sight = 60,
		Form = "Quad", Look = { Primary = C(127, 154, 76), Secondary = C(232, 226, 176), Accent = C(238, 122, 58) },
		Description = "Big, strong and very grumpy.",
	},
	MoonRaptor = {
		DisplayName = "Moon Raptor", Danger = "Docile", Diet = "Omnivore", Health = 45, Payout = 0, Size = 2.9, Group = "Solo", GroupSize = { 1, 1 },
		Times = { "Day" }, Biomes = {}, Creature = true,
		Speed = { Walk = 9, Run = 25.5 }, Damage = 1, AttackRange = 6, AttackCooldown = 1.8, Sight = 60,
		Form = "Biped", Look = { Primary = C(143, 178, 234), Secondary = C(255, 255, 255), Accent = C(95, 227, 255) },
		Description = "Very rare. Its feathers glow.",
	},
	HuskPup = {
		DisplayName = "Husk Pup", Danger = "Predator", Diet = "Omnivore", Health = 45, Payout = 0, Size = 2, Group = "Solo", GroupSize = { 1, 1 },
		Times = { "Dawn", "Day", "Dusk", "Night" }, Biomes = {}, Creature = true,
		Speed = { Walk = 9, Run = 22 }, Damage = 4, AttackRange = 6, AttackCooldown = 1.8, Sight = 60,
		Form = "Biped", Look = { Primary = C(35, 31, 49), Secondary = C(221, 210, 182), Accent = C(255, 43, 54) },
		Description = "Small, and there is always more than one.",
	},
	HuskRunner = {
		DisplayName = "Husk Runner", Danger = "Predator", Diet = "Omnivore", Health = 110, Payout = 0, Size = 3.9, Group = "Solo", GroupSize = { 1, 1 },
		Times = { "Dawn", "Day", "Dusk", "Night" }, Biomes = {}, Creature = true,
		Speed = { Walk = 9, Run = 24 }, Damage = 8, AttackRange = 6, AttackCooldown = 1.8, Sight = 60,
		Form = "Biped", Look = { Primary = C(35, 31, 49), Secondary = C(221, 210, 182), Accent = C(255, 43, 54) },
		Description = "It has picked you.",
	},
	HuskHunter = {
		DisplayName = "Husk Hunter", Danger = "Predator", Diet = "Omnivore", Health = 220, Payout = 0, Size = 5, Group = "Solo", GroupSize = { 1, 1 },
		Times = { "Dawn", "Day", "Dusk", "Night" }, Biomes = {}, Creature = true,
		Speed = { Walk = 9, Run = 25 }, Damage = 15, AttackRange = 6, AttackCooldown = 1.8, Sight = 60,
		Form = "Biped", Look = { Primary = C(35, 31, 49), Secondary = C(221, 210, 182), Accent = C(255, 43, 54) },
		Description = "Two long sickles and no fear.",
	},
	HuskThrower = {
		DisplayName = "Husk Thrower", Danger = "Predator", Diet = "Omnivore", Health = 80, Payout = 0, Size = 4.6, Group = "Solo", GroupSize = { 1, 1 },
		Times = { "Dawn", "Day", "Dusk", "Night" }, Biomes = {}, Creature = true,
		Speed = { Walk = 7, Run = 18 }, Damage = 9, AttackRange = 6, AttackCooldown = 1.8, Sight = 60,
		Form = "Biped", Look = { Primary = C(35, 31, 49), Secondary = C(221, 210, 182), Accent = C(255, 43, 54) },
		Description = "Stays far away and throws fire.",
	},
	HuskWitch = {
		DisplayName = "Husk Witch", Danger = "Predator", Diet = "Omnivore", Health = 150, Payout = 0, Size = 5.4, Group = "Solo", GroupSize = { 1, 1 },
		Times = { "Dawn", "Day", "Dusk", "Night" }, Biomes = {}, Creature = true,
		Speed = { Walk = 7, Run = 18 }, Damage = 11, AttackRange = 6, AttackCooldown = 1.8, Sight = 60,
		Form = "Biped", Look = { Primary = C(35, 31, 49), Secondary = C(221, 210, 182), Accent = C(255, 43, 54) },
		Description = "Throws three at once.",
	},
	HuskBrute = {
		DisplayName = "Husk Brute", Danger = "Territorial", Diet = "Omnivore", Health = 320, Payout = 0, Size = 7.4, Group = "Solo", GroupSize = { 1, 1 },
		Times = { "Dawn", "Day", "Dusk", "Night" }, Biomes = {}, Creature = true,
		Speed = { Walk = 5, Run = 14 }, Damage = 22, AttackRange = 6, AttackCooldown = 1.8, Sight = 60,
		Form = "Quad", Look = { Primary = C(35, 31, 49), Secondary = C(221, 210, 182), Accent = C(255, 43, 54) },
		Description = "Slow. Very, very strong.",
	},
	Stalker = {
		DisplayName = "The Stalker", Danger = "Apex", Diet = "Carnivore", Health = 1000000, Payout = 0, Size = 6, Group = "Boss", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = {},
		Speed = { Walk = 10, Run = 25 }, Damage = 45, AttackRange = 7.5, AttackCooldown = 2.2, Sight = 400, SedationResist = 1000,
		Form = "Biped", Look = { Primary = C(33, 29, 49), Secondary = C(68, 58, 102), Accent = C(255, 43, 54), BigHead = true },
		Description = "It waits where the light ends.",
	},
	HollowTitan = {
		DisplayName = "The Hollow Titan", Danger = "Apex", Diet = "Herbivore", Health = 80000, Payout = 5000, Size = 48, Group = "Boss", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = { "Riverbend", "Redstone" },
		Speed = { Walk = 5, Run = 9 }, Damage = 90, AttackRange = 30, AttackCooldown = 4, Sight = 200, SedationResist = 20,
		Stomp = { Radius = 45, Damage = 45, Cooldown = 10 },
		Form = "Sauropod", Look = { Primary = C(110, 105, 95), Secondary = C(170, 160, 140), Accent = C(120, 255, 220), GlowCracks = true },
		Description = "A mutated Argentinosaurus. Its footsteps are earthquakes. Raid boss.",
	},
	Cinderwing = {
		Danger = "Apex", Diet = "Carnivore", Health = 30000, Payout = 3000, Size = 30, Group = "Boss", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = { "Cinder" }, Flyer = true, LavaImmune = true,
		Speed = { Walk = 30, Run = 55 }, Damage = 60, AttackRange = 18, AttackCooldown = 3, Sight = 220, SedationResist = 10,
		Breath = { Range = 40, Angle = 30, Dps = 35, Duration = 2, Cooldown = 12 },
		Form = "Flyer", Look = { Primary = C(50, 30, 28), Secondary = C(110, 50, 30), Accent = C(255, 120, 30), Crest = "Back", GlowCracks = true },
		Description = "A volcanic Quetzalcoatlus with wings like embers. It hunts the amber you carry.",
	},

	-- Night bosses (v131) ---------------------------------------------------------------------------------
	-- Only ever spawned by DinoService.SpawnNightBoss (Config.NightBosses: biome, health, payout). Their own box-rig
	-- models (tools/creatures/roster species.py -> Voxel/BoxRigs). Base = the species their kills count for in the
	-- Journal / DNA. Health / Payout here are placeholders (the night boss config sets the real ones).
	ThornjawRex = {
		DisplayName = "Thornjaw Rex", Danger = "Apex", Diet = "Carnivore", Health = 7000, Payout = 2600, Size = 23, Group = "Boss", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = {}, NightBoss = true, Base = "TyrannusRex",
		Speed = { Walk = 9, Run = 22 }, Damage = 22, AttackRange = 9, AttackCooldown = 2.2, Sight = 170, SedationResist = 30,
		Form = "Biped", Look = { Primary = C(78, 138, 62), Secondary = C(223, 230, 168), Accent = C(224, 90, 58), BrowRidges = true, BigHead = true },
		Description = "Fernwood's king wears a crown of flowers and a mane of leaves. The thorns are real.",
	},
	MossbackMatriarch = {
		DisplayName = "Mossback Matriarch", Danger = "Apex", Diet = "Herbivore", Health = 7000, Payout = 2600, Size = 20, Group = "Boss", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = {}, NightBoss = true, Base = "Ankylosaurus",
		Speed = { Walk = 6, Run = 17 }, Damage = 22, AttackRange = 10, AttackCooldown = 2.6, Sight = 150, SedationResist = 30,
		Form = "Quad", Look = { Primary = C(125, 143, 88), Secondary = C(220, 211, 170), Accent = C(95, 122, 60), Plates = true, Club = true, LowBody = true },
		Description = "So old a whole tree grows on her back. Spores, falling logs and roots that shake the ground.",
	},
	CaptainSnapjaw = {
		DisplayName = "Captain Snapjaw", Danger = "Apex", Diet = "Carnivore", Health = 8500, Payout = 3000, Size = 18, Group = "Boss", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = {}, NightBoss = true, Base = "Deinosuchus",
		Speed = { Walk = 7, Run = 20 }, Damage = 24, AttackRange = 9, AttackCooldown = 2.2, Sight = 160, SedationResist = 30,
		Form = "Croc", Look = { Primary = C(79, 125, 74), Secondary = C(220, 212, 156), Accent = C(58, 78, 48) },
		Description = "A pirate croc with a hat, an eye patch and a crew. Fires cannons and calls up the tide.",
	},
	GhostsailSpino = {
		DisplayName = "The Ghostsail", Danger = "Apex", Diet = "Piscivore", Health = 8500, Payout = 3000, Size = 24, Group = "Boss", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = {}, NightBoss = true, Base = "GlowjawSpinosaurus",
		Speed = { Walk = 8, Run = 21 }, Damage = 24, AttackRange = 10, AttackCooldown = 2.4, Sight = 160, SedationResist = 30,
		Form = "Biped", Look = { Primary = C(74, 112, 114), Secondary = C(170, 202, 190), Accent = C(138, 255, 200), Sail = true, LongSnout = true, GlowEyes = true },
		Description = "A Spinosaurus wearing a shipwreck. Whirlpools, geysers and a ghostly step.",
	},
	GummyKing = {
		DisplayName = "The Gummy King", Danger = "Apex", Diet = "Carnivore", Health = 10000, Payout = 3500, Size = 24, Group = "Boss", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = {}, NightBoss = true, Base = "TyrannusRex",
		Speed = { Walk = 9, Run = 22 }, Damage = 26, AttackRange = 9, AttackCooldown = 2.2, Sight = 170, SedationResist = 30,
		Form = "Biped", Look = { Primary = C(232, 72, 78), Secondary = C(255, 196, 204), Accent = C(255, 210, 58), BigHead = true },
		Description = "Ruler of Candy Land. Gumdrop bombs, caramel floods and a sugar rush you can't outrun.",
	},
	SirJawbreaker = {
		DisplayName = "Sir Jawbreaker", Danger = "Apex", Diet = "Herbivore", Health = 10000, Payout = 3500, Size = 18, Group = "Boss", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = {}, NightBoss = true, Base = "Ankylosaurus",
		Speed = { Walk = 6, Run = 18 }, Damage = 26, AttackRange = 10, AttackCooldown = 2.6, Sight = 150, SedationResist = 30,
		Form = "Quad", Look = { Primary = C(255, 156, 200), Secondary = C(255, 240, 246), Accent = C(138, 224, 255), Plates = true, Club = true, LowBody = true },
		Description = "Armoured in hard candy, candy canes down its back and a jawbreaker for a tail.",
	},
	WindupTyrant = {
		DisplayName = "Wind-Up Tyrant", Danger = "Apex", Diet = "Carnivore", Health = 10000, Payout = 3500, Size = 24, Group = "Boss", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = {}, NightBoss = true, Base = "TyrannusRex",
		Speed = { Walk = 9, Run = 22 }, Damage = 26, AttackRange = 9, AttackCooldown = 2.2, Sight = 170, SedationResist = 30,
		Form = "Biped", Look = { Primary = C(58, 122, 224), Secondary = C(255, 216, 74), Accent = C(232, 64, 42), BigHead = true },
		Description = "Batteries not included. Toy rockets, falling building blocks and a wind-up rush.",
	},
	BoingoBronto = {
		DisplayName = "Boingo the Bouncy", Danger = "Apex", Diet = "Herbivore", Health = 10000, Payout = 3500, Size = 28, Group = "Boss", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = {}, NightBoss = true, Base = "HollowTitan",
		Speed = { Walk = 6, Run = 14 }, Damage = 26, AttackRange = 12, AttackCooldown = 3, Sight = 180, SedationResist = 30,
		Form = "Sauropod", Look = { Primary = C(255, 138, 58), Secondary = C(255, 240, 192), Accent = C(58, 122, 224) },
		Description = "A toy Brontosaurus in a propeller hat. It never stops bouncing, and it lands HARD.",
	},
	FrostbiteMammoth = {
		DisplayName = "Big Frostbite", Danger = "Apex", Diet = "Herbivore", Health = 12000, Payout = 4000, Size = 22, Group = "Boss", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = {}, NightBoss = true, Base = "Triceratops",
		Speed = { Walk = 6, Run = 18 }, Damage = 28, AttackRange = 10, AttackCooldown = 2.6, Sight = 160, SedationResist = 30,
		Form = "Quad", Look = { Primary = C(154, 106, 72), Secondary = C(200, 160, 122), Accent = C(122, 224, 255), GlowEyes = true },
		Description = "A woolly mammoth with a frozen heart. Avalanches, ice spikes and a breath that freezes you solid.",
	},
	Frostwing = {
		DisplayName = "Frostwing", Danger = "Apex", Diet = "Carnivore", Health = 12000, Payout = 4000, Size = 26, Group = "Boss", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = {}, NightBoss = true, Base = "Cinderwing", Flyer = true,
		Speed = { Walk = 26, Run = 46 }, Damage = 28, AttackRange = 14, AttackCooldown = 3, Sight = 200, SedationResist = 30,
		Form = "Flyer", Look = { Primary = C(184, 220, 242), Secondary = C(242, 251, 255), Accent = C(106, 224, 255), Crest = "Back" },
		Description = "Its wings shed icicles. When the snow turns white, it's already diving.",
	},
	VolcanoRex = {
		DisplayName = "Volcano Rex", Danger = "Apex", Diet = "Carnivore", Health = 14000, Payout = 4500, Size = 25, Group = "Boss", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = {}, NightBoss = true, Base = "AshbornCarnotaurus", LavaImmune = true,
		Speed = { Walk = 9, Run = 22 }, Damage = 30, AttackRange = 10, AttackCooldown = 2.2, Sight = 170, SedationResist = 30,
		Form = "Biped", Look = { Primary = C(74, 58, 54), Secondary = C(138, 90, 64), Accent = C(255, 122, 30), BigHead = true, Horns = 2, GlowCracks = true },
		Description = "It carries an erupting volcano on its back. Meteors, lava and fire rings.",
	},
	ObsidianTrike = {
		DisplayName = "Obsidian Trike", Danger = "Apex", Diet = "Herbivore", Health = 14000, Payout = 4500, Size = 20, Group = "Boss", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = {}, NightBoss = true, Base = "Triceratops", LavaImmune = true,
		Speed = { Walk = 7, Run = 21 }, Damage = 30, AttackRange = 10, AttackCooldown = 2.4, Sight = 160, SedationResist = 30,
		Form = "Quad", Look = { Primary = C(54, 48, 58), Secondary = C(94, 80, 88), Accent = C(255, 122, 30), Frill = true, Horns = 3, GlowCracks = true },
		Description = "Horns hot enough to melt rock. It splits the ground into rivers of lava.",
	},

	-- v180: the night bosses of a survival run (tools/creatures/roster species.py "boss" -> run_kit.py)
	HuskKing = {
		DisplayName = "The Bone King", Danger = "Apex", Diet = "Carnivore", Health = 7000, Payout = 2600, Size = 9, Group = "Boss", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = {}, NightBoss = true, Creature = true, Base = "TyrannusRex",
		Speed = { Walk = 9, Run = 21 }, Damage = 22, AttackRange = 9, AttackCooldown = 2.2, Sight = 170, SedationResist = 30,
		Form = "Biped", Look = { Primary = C(77, 63, 82), Secondary = C(236, 226, 202), Accent = C(255, 122, 42), BigHead = true },
		Description = "King of the pack. A crown, a cape and far too many teeth.",
	},
	HuskHorn = {
		DisplayName = "Gravehorn", Danger = "Apex", Diet = "Herbivore", Health = 7500, Payout = 2800, Size = 9, Group = "Boss", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = {}, NightBoss = true, Creature = true, Base = "Triceratops",
		Speed = { Walk = 7, Run = 20 }, Damage = 22, AttackRange = 10, AttackCooldown = 2.4, Sight = 160, SedationResist = 30,
		Form = "Quad", Look = { Primary = C(63, 74, 92), Secondary = C(236, 226, 202), Accent = C(74, 255, 176), Frill = true, Horns = 3 },
		Description = "It carries the flags of the cult into every fight.",
	},
	HuskSail = {
		DisplayName = "Blood Sail", Danger = "Apex", Diet = "Carnivore", Health = 8500, Payout = 3000, Size = 9, Group = "Boss", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = {}, NightBoss = true, Creature = true, Base = "GlowjawSpinosaurus",
		Speed = { Walk = 8, Run = 21 }, Damage = 24, AttackRange = 10, AttackCooldown = 2.3, Sight = 170, SedationResist = 30,
		Form = "Biped", Look = { Primary = C(74, 58, 72), Secondary = C(236, 226, 202), Accent = C(255, 58, 90), Sail = true, LongSnout = true, GlowEyes = true },
		Description = "First you see the red sail. Then you don't see it any more.",
	},
	HuskTomb = {
		DisplayName = "Tombback", Danger = "Apex", Diet = "Herbivore", Health = 10000, Payout = 3500, Size = 9, Group = "Boss", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = {}, NightBoss = true, Creature = true, Base = "Ankylosaurus",
		Speed = { Walk = 6, Run = 17 }, Damage = 26, AttackRange = 10, AttackCooldown = 2.6, Sight = 160, SedationResist = 30,
		Form = "Quad", Look = { Primary = C(69, 75, 90), Secondary = C(236, 226, 202), Accent = C(90, 180, 255), Club = true, LowBody = true },
		Description = "A graveyard that walks. The candles never go out.",
	},
	HuskBone = {
		DisplayName = "Old Bonecoat", Danger = "Apex", Diet = "Herbivore", Health = 12000, Payout = 4000, Size = 9, Group = "Boss", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = {}, NightBoss = true, Creature = true, Base = "Triceratops",
		Speed = { Walk = 6, Run = 18 }, Damage = 28, AttackRange = 10, AttackCooldown = 2.6, Sight = 160, SedationResist = 30,
		Form = "Quad", Look = { Primary = C(74, 68, 104), Secondary = C(236, 226, 202), Accent = C(176, 106, 255), GlowEyes = true },
		Description = "So old that its bones grew on the outside.",
	},
	HuskLord = {
		DisplayName = "The Hollow Lord", Danger = "Apex", Diet = "Carnivore", Health = 14000, Payout = 4500, Size = 9, Group = "Boss", GroupSize = { 1, 1 },
		Times = { "Night" }, Biomes = {}, NightBoss = true, Creature = true, Base = "TyrannusRex",
		Speed = { Walk = 8, Run = 20 }, Damage = 30, AttackRange = 10, AttackCooldown = 2.2, Sight = 200, SedationResist = 30,
		Form = "Biped", Look = { Primary = C(46, 40, 64), Secondary = C(236, 226, 202), Accent = C(255, 194, 58), GlowEyes = true },
		Description = "The first of them all. He only comes on the last night.",
	},
}

for id, def in Dinos do
	def.Id = id
	def.DisplayName = def.DisplayName or id
	def.AttackRange = def.AttackRange or 6
	def.AttackCooldown = def.AttackCooldown or 2
	def.SedationResist = def.SedationResist or math.max(1, def.Size / 8)
end

return {
	List = Dinos,
	DangerClasses = DangerClasses,
	CaptureMultiplier = 1.5,
	SmallSize = 6,
	-- XP per kill = Payout * this (captures x1.5)
	XPPerCredit = 2,
	-- Amber / Fossil drops on kill
	AmberDropChance = 0.35, AmberPerTier = 3,
	FossilChanceDay = 0.03, FossilChanceNight = 0.08,
	-- Journal research milestones -> Fossil Shard rewards
	Milestones = {
		{ Id = "Kill10", Stat = "Kills", Need = 10, Shards = 2 },
		{ Id = "Tranq5", Stat = "Tranqs", Need = 5, Shards = 3 },
		{ Id = "Photo1", Stat = "Photos", Need = 1, Shards = 1 },
	},
	-- Level shown on nametags = biome tier based
	LevelForTier = function(tier: number): number
		return 1 + tier * 5
	end,
}
