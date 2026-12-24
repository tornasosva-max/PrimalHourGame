-- Survival mode (v171): every number of a run in one place. Rules live in Services/SurvivalService and
-- Services/Survival/*, the random map in Modules/RunShape, the models in Build/Run.

local C = Color3.fromRGB

local Survival = {
	Nights = 30,
	TeamMax = 5,
	Land = "Fernwood", -- (the first land; the others come later)

	-- One day in seconds (Config.DayNight builds its clock from these in the survival place)
	Clock = { Dawn = 12, Day = 130, Dusk = 22, Night = 100 },

	-- The generator in the middle of the camp. One entry per level; Cost = scrap for the NEXT level.
	--   Light = safe circle (studs)   Open = how far the dark fog stands back   Fuel = how much it holds
	Generator = {
		{ Light = 50, Open = 155, Fuel = 100, Cost = 14 },
		{ Light = 60, Open = 225, Fuel = 130, Cost = 28 },
		{ Light = 72, Open = 330, Fuel = 170, Cost = 45 },
		{ Light = 86, Open = 330, Fuel = 220 },
	},
	StartFuel = 60,
	Burn = { Day = 0.16, Night = 0.42, PerPlayer = 0.18, PerNight = 0.012 }, -- fuel a second; +18 % per extra player
	AmberFuel = 9, -- one lump of amber
	DinoDrain = 0.45, -- fuel a second lost for every dino chewing on the generator

	Bag = { Size = 10, Step = 5, Max = 25 },
	Hunger = { Max = 100, Seconds = 420, Starve = 2, Berry = 22, Meat = 38, Low = 30 },

	-- Extra lives for a small team (a dead player normally comes back at sunrise)
	Lives = { 2, 1, 0, 0, 0 },
	RespawnSeconds = 5,

	-- Workbench. Cost = scrap from the shared pile.
	Bench = {
		{ Id = "Light", Name = "MORE LIGHT", Icon = "Sun" }, -- cost from Generator
		{ Id = "Bandage", Name = "BANDAGE", Item = "Bandage", Cost = 2, Give = 2 },
		{ Id = "Snare", Name = "TRAP", Item = "TripwireSnare", Cost = 3, Give = 1 },
		{ Id = "Shock", Name = "SHOCK ROD", Item = "FencePost", Cost = 6, Give = 1 },
		{ Id = "Turret", Name = "TURRET", Item = "AutoTurret", Cost = 12, Give = 1 },
		{ Id = "Bag", Name = "BIGGER BAG", Icon = "Backpack", Cost = 8 },
		{ Id = "Gun", Name = "BETTER GUN", Icon = "WeaponDamage", Cost = 10 }, -- x the gun's level
	},
	DeployNights = 1.2, -- turrets and shock rods last this many days + nights

	-- What is lying around. Refill = part of the empty ones that grow back every sunrise.
	Nodes = { Amber = 34, Scrap = 30, Berries = 22, Chests = 12, Refill = 0.55, AmberEach = 3, ScrapEach = 3 },

	-- Wild dinos by day
	Wild = {
		Base = 7, PerPlayer = 2,
		Table = { Gallimimus = 24, Parasaurolophus = 18, Compsognathus = 16, Pachycephalosaurus = 10, Velociraptor = 12, Glyptodon = 10 },
		MeatChance = 0.75,
	},

	-- Night attacks: points to spend on dinos. Each kind joins from its night on.
	Attack = {
		Points = 9, PerNight = 3, PerPlayer = 0.55, -- (+55 % for every extra player)
		Alive = 3, AlivePerNight = 1, AlivePerPlayer = 2, AliveTop = 9, AliveMax = 16, -- at the same time
		Health = 0.7, HealthPerNight = 0.055, -- x the dino's normal health
		Bite = 0.5, BitePerNight = 0.025,
		Kinds = {
			{ Id = "Compsognathus", Cost = 0.6, From = 1, To = 6, Pack = 4 },
			{ Id = "Velociraptor", Cost = 1.4, From = 1, Pack = 3 },
			{ Id = "Pachycephalosaurus", Cost = 1.8, From = 2, Pack = 2 },
			{ Id = "Dilophosaurus", Cost = 2, From = 3, Pack = 2 },
			{ Id = "Utahraptor", Cost = 2.6, From = 4, Pack = 2 },
			{ Id = "Smilodon", Cost = 3, From = 6, Pack = 2 },
			{ Id = "Therizinosaurus", Cost = 5, From = 8, Pack = 1 },
			{ Id = "ShadowbackAllosaurus", Cost = 9, From = 11, Pack = 1 },
		},
	},
	BloodMoonEvery = 7, -- (never on a boss night)

	-- The boss of each block of five nights (Health is for one player; PerHunter in Config.NightBosses adds more)
	Bosses = {
		[5] = { Id = "ThornjawRex", Health = 3200 },
		[10] = { Id = "MossbackMatriarch", Health = 5200 },
		[15] = { Id = "ThornjawRex", Health = 7600 },
		[20] = { Id = "MossbackMatriarch", Health = 10500 },
		[25] = { Id = "ThornjawRex", Health = 14000 },
		[30] = { Id = "MossbackMatriarch", Health = 18000 },
	},

	-- The Stalker: hunts anyone out in the dark
	Stalker = {
		FromNight = 2, -- (night 1 only when the lights go out)
		DarkSeconds = 13, BlackoutSeconds = 5,
		Away = 78, Watch = 3.2, Rest = 26,
		Chase = 0.96, -- x its normal running speed
	},

	-- Raid landmarks. Waves = who comes; ring 2 and 3 landmarks (further out) get stronger ones and better loot.
	RaidHealth = { 0.8, 1.15, 1.6 },
	Raids = {
		Nest = {
			Name = "RAPTOR NEST", Icon = "Nest", Color = C(255, 150, 60),
			Waves = { { Velociraptor = 3 }, { Velociraptor = 3, Compsognathus = 3 }, { Utahraptor = 2, Velociraptor = 2 } },
		},
		Plane = {
			Name = "LOST PLANE", Icon = "Gear", Color = C(90, 200, 255),
			Waves = { { Dilophosaurus = 2 }, { Compsognathus = 5 }, { Dilophosaurus = 3, Velociraptor = 2 } },
		},
		Temple = {
			Name = "OLD TEMPLE", Icon = "Boss", Color = C(255, 214, 60),
			Waves = { { Pachycephalosaurus = 3 }, { Pachycephalosaurus = 2, Dilophosaurus = 2 }, { Therizinosaurus = 1, Pachycephalosaurus = 2 } },
		},
		Tower = {
			Name = "WATCH TOWER", Icon = "Target", Color = C(120, 230, 90),
			Waves = { { Velociraptor = 2, Compsognathus = 2 }, { Smilodon = 1, Velociraptor = 2 }, { Smilodon = 2 } },
		},
		Crystals = {
			Name = "AMBER CAVE", Icon = "Amber", Color = C(255, 170, 40),
			Waves = { { Compsognathus = 6 }, { Ankylosaurus = 1 }, { Ankylosaurus = 1, Dilophosaurus = 2 } },
		},
		Lab = {
			Name = "DINO LAB", Icon = "DNA", Color = C(200, 110, 255),
			Waves = { { Velociraptor = 3 }, { Dilophosaurus = 2, Velociraptor = 2 }, { ShadowbackAllosaurus = 1 } },
		},
	},
	RaidRings = { { 92, 128 }, { 168, 205 }, { 238, 282 } }, -- studs from camp; two landmarks in each
	RaidResetStuds = 130, -- everybody this far away = the raid starts over

	-- Prizes of the gold chests, one gun for every player there
	Guns = {
		{ "LeafbladeMachete", "ThornBow", "Blunderbuss", "BeehiveLauncher" },
		{ "AnchorSmasher", "SharkHarpoon", "GumballBouncer", "LollipopHammer", "SkippingCannon" },
		{ "JellyBeanBlaster", "CandyBomb", "SpringPunch", "DartStorm", "BottleRocket" },
	},
	BossGuns = { "GlacierLance", "BlizzardCannon", "FrostbiteGreatsword", "MoltenCoreRifle" },
	SmallLoot = { "Bandage", "Bandage", "TripwireSnare", "TarGrenade", "Flashbang", "MedSyringe" },
	DinoTurn = 45, -- seconds as a dino from the DNA in the Dino Lab
	DinoTurns = { "Velociraptor", "Triceratops", "TyrannusRex" }, -- by ring

	-- What you keep (paid into the real save every sunrise)
	Pay = { Coins = 60, PerNight = 35, Raid = 120, Boss = 700, BossDNA = 3 },
}

return Survival
