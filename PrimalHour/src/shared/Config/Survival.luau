-- Survival mode (v171): every number of a run in one place. Rules live in Services/SurvivalService and
-- Services/Survival/*, the random map in Modules/RunShape, the models in Build/Run.

local C = Color3.fromRGB

local Survival = {
	Nights = 30,
	TeamMax = 5,
	Land = "Fernwood", -- (the first land; the others come later)

	-- One day in seconds (Config.DayNight builds its clock from these in the survival place)
	Clock = { Dawn = 12, Day = 170, Dusk = 22, Night = 100 },

	-- The generator in the middle of the camp. One entry per level; Cost = gears for the NEXT level.
	--   Light = safe circle (studs)   Open = how far the dark fog stands back   Fuel = how much it holds
	Generator = {
		{ Light = 50, Open = 155, Fuel = 100, Cost = 12 },
		{ Light = 60, Open = 225, Fuel = 130, Cost = 35 },
		{ Light = 72, Open = 330, Fuel = 170, Cost = 70 },
		{ Light = 86, Open = 330, Fuel = 220 },
	},
	StartFuel = 60,
	Burn = { Day = 0.16, Night = 0.42, PerPlayer = 0.18, PerNight = 0.012 }, -- fuel a second; +18 % per extra player
	DinoDrain = 0.26, -- fuel a second lost for every dino chewing on the generator (the tiny ones: half)

	-- v174: real things you carry. Burn = fuel in the machine, Grind = gears from the grinder.
	Items = {
		Wood = { Name = "Wood", Burn = 6, Grind = 1 },
		Amber = { Name = "Amber", Burn = 13 },
		Scrap = { Name = "Scrap", Grind = 3 },
		Seed = { Name = "Seed" }, -- drop it and it grows into a tree
		Battery = { Name = "Battery" }, -- goes straight into your flashlight
	},
	ItemsMax = 150, -- lying around at the same time
	-- the two machines: how close a thing (or you with DROP) has to be
	Fire = { Zone = 8.8, Drop = 19 },
	Grinder = { Pos = Vector3.new(-20, 0, -4), Zone = 5.5, Drop = 14 },

	-- Your gear. Everybody starts with tier 1; a better one always replaces the old one.
	Tools = {
		Axe = { "RunAxe1", "RunAxe2", "RunAxe3" },
		Pick = { "RunPick1", "RunPick2", "RunPick3" },
	},
	ToolPower = { 1, 2, 4 }, -- damage to a tree / amber rock per swing
	ToolReach = 8.5,
	Sacks = { 5, 10, 15, 25 },
	SackPictures = { "FieldSatchel", "RangerPack", "ExpeditionPack", "HaulerFrame" },
	Lights = { -- flashlights: seconds on one battery
		{ Id = "RunLight1", Name = "Flashlight", Seconds = 140, Range = 52, Angle = 58, Bright = 6 },
		{ Id = "RunLight2", Name = "Strong Light", Seconds = 230, Range = 58, Angle = 68, Bright = 8 },
		{ Id = "RunLight3", Name = "Sun Light", Seconds = 360, Range = 60, Angle = 82, Bright = 10 },
	},
	Armor = { -- the plates of Config.Loot, with stronger numbers for a run
		{ Id = "HideVest", HP = 25, DR = 0.12 },
		{ Id = "ScaleMail", HP = 50, DR = 0.22 },
		{ Id = "KingsMantle", HP = 85, DR = 0.34 },
	},

	-- What breaks into pieces. Tool = what you need (nil = both tools work).
	Breaks = {
		Tree = { Tool = "Axe", Health = 5, Gives = "Wood", Seed = 0.5 }, -- (Health and wood grow with the size of the tree)
		Amber = { Tool = "Pick", Health = 4, Gives = "Amber", Count = 3 },
		Scrap = { Health = 3, Gives = "Scrap", Count = 3 },
	},
	GrowSeconds = 170, -- a planted seed is a full tree again

	-- Chests: the further from the camp, the better. Two or three rolls each (W = weight). Kinds:
	--   Loose = things that hop out, Item = heals and traps, Tool / Armor / Gun = gear
	ChestRings = { 140, 262 }, -- closer: Wood, then Iron, then Gold
	Chests = {
		Wood = {
			Name = "Chest", Rolls = 2,
			Table = {
				{ W = 20, Kind = "Loose", Id = "Scrap", N = 2 }, { W = 16, Kind = "Loose", Id = "Battery", N = 1 }, { W = 9, Kind = "Loose", Id = "Seed", N = 2 },
				{ W = 18, Kind = "Item", Id = "Bandage", N = 2 }, { W = 8, Kind = "Item", Id = "TripwireSnare", N = 1 },
				{ W = 9, Kind = "Tool", Id = "Axe", Tier = 2 }, { W = 9, Kind = "Tool", Id = "Pick", Tier = 2 }, { W = 10, Kind = "Tool", Id = "Sack", Tier = 2 },
				{ W = 5, Kind = "Tool", Id = "Light", Tier = 2 }, { W = 5, Kind = "Armor", Tier = 1 }, { W = 2, Kind = "Gun", Ring = 1 },
			},
		},
		Iron = {
			Name = "Iron Chest", Rolls = 3,
			Table = {
				{ W = 16, Kind = "Loose", Id = "Scrap", N = 3 }, { W = 14, Kind = "Loose", Id = "Battery", N = 1 }, { W = 10, Kind = "Loose", Id = "Amber", N = 2 },
				{ W = 12, Kind = "Item", Id = "MedSyringe", N = 1 }, { W = 8, Kind = "Item", Id = "TarGrenade", N = 1 }, { W = 8, Kind = "Item", Id = "FencePost", N = 1 },
				{ W = 11, Kind = "Tool", Id = "Axe", Tier = 2 }, { W = 11, Kind = "Tool", Id = "Pick", Tier = 2 }, { W = 11, Kind = "Tool", Id = "Sack", Tier = 3 },
				{ W = 9, Kind = "Tool", Id = "Light", Tier = 2 }, { W = 9, Kind = "Armor", Tier = 2 }, { W = 7, Kind = "Gun", Ring = 1 },
			},
		},
		Gold = {
			Name = "Golden Chest", Rolls = 3,
			Table = {
				{ W = 12, Kind = "Loose", Id = "Amber", N = 4 }, { W = 10, Kind = "Loose", Id = "Battery", N = 2 },
				{ W = 10, Kind = "Item", Id = "MedSyringe", N = 2 }, { W = 9, Kind = "Item", Id = "AutoTurret", N = 1 }, { W = 7, Kind = "Item", Id = "Flashbang", N = 2 },
				{ W = 13, Kind = "Tool", Id = "Axe", Tier = 3 }, { W = 13, Kind = "Tool", Id = "Pick", Tier = 3 }, { W = 11, Kind = "Tool", Id = "Sack", Tier = 4 },
				{ W = 9, Kind = "Tool", Id = "Light", Tier = 3 }, { W = 11, Kind = "Armor", Tier = 3 }, { W = 14, Kind = "Gun", Ring = 2 },
			},
		},
	},
	Hunger = { Max = 100, Seconds = 420, Starve = 2, Berry = 22, Meat = 38, Low = 30 },

	-- Extra lives for a small team (a dead player normally comes back at sunrise)
	Lives = { 2, 1, 0, 0, 0 },
	RespawnSeconds = 5,

	-- Workbench. Cost = gears from the shared pile (Costs = one price per step).
	Bench = {
		{ Id = "Light", Name = "MORE LIGHT", Icon = "Sun" }, -- cost from Generator
		{ Id = "Axe", Name = "BETTER AXE", Costs = { 18, 45 } },
		{ Id = "Pick", Name = "BETTER PICK", Costs = { 18, 45 } },
		{ Id = "Sack", Name = "BIGGER SACK", Icon = "Backpack", Costs = { 10, 24, 50 } },
		{ Id = "Bandage", Name = "BANDAGE", Item = "Bandage", Cost = 4, Give = 2 },
		{ Id = "Snare", Name = "TRAP", Item = "TripwireSnare", Cost = 6, Give = 1 },
		{ Id = "Turret", Name = "TURRET", Item = "AutoTurret", Cost = 25, Give = 1 },
		{ Id = "Gun", Name = "BETTER GUN", Icon = "WeaponDamage", Cost = 20 }, -- x the gun's level
	},
	DeployNights = 1.2, -- turrets and shock rods last this many days + nights

	-- What is lying around. Refill = part of the empty ones that grow back every sunrise.
	Nodes = { Amber = 34, Scrap = 30, Berries = 22, Chests = 20, Battery = 14, Refill = 0.55 },

	-- Wild dinos by day: none at all until the light has been made bigger once, then only a few. They walk
	-- around and leave you alone until you come close.
	Wild = {
		Count = { 0, 3, 4, 5 }, PerPlayer = 0.5, -- by generator level
		Sight = 26,
		Table = { Gallimimus = 26, Parasaurolophus = 20, Pachycephalosaurus = 14, Velociraptor = 10, Glyptodon = 12, Compsognathus = 8 },
		MeatChance = 0.9,
	},

	-- Night attacks: points to spend on dinos. Each kind joins from its night on.
	Attack = {
		Points = 6, PerNight = 2.6, PerPlayer = 0.55, -- (+55 % for every extra player)
		AtFire = 0.72, -- this part goes for the machine, the rest for you
		Alive = 3, AlivePerNight = 1, AlivePerPlayer = 2, AliveTop = 9, AliveMax = 16, -- at the same time
		Health = 0.5, HealthPerNight = 0.055, -- x the dino's normal health
		Bite = 0.45, BitePerNight = 0.025,
		Kinds = {
			{ Id = "Compsognathus", Cost = 0.6, From = 1, To = 6, Pack = 3 },
			{ Id = "Velociraptor", Cost = 1.4, From = 2, Pack = 2 }, -- (the first night: only little ones, you have an axe)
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
	RaidHealth = { 0.55, 1, 1.5 },
	Raids = {
		Nest = {
			Name = "RAPTOR NEST", Icon = "Nest", Color = C(255, 150, 60),
			Waves = { { Velociraptor = 3 }, { Velociraptor = 3, Compsognathus = 3 }, { Utahraptor = 2, Velociraptor = 2 } },
		},
		Plane = {
			Name = "LOST PLANE", Icon = "Rocket", Color = C(90, 200, 255),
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
	RaidGun = { 0.35, 0.75, 1 }, -- chance that a raid chest holds a gun, by ring (else a better tool or armour)
	DinoTurn = 45, -- seconds as a dino from the DNA in the Dino Lab
	DinoTurns = { "Velociraptor", "Triceratops", "TyrannusRex" }, -- by ring

	-- What you keep (paid into the real save every sunrise)
	Pay = { Coins = 60, PerNight = 35, Raid = 120, Boss = 700, BossDNA = 3 },
}

return Survival
