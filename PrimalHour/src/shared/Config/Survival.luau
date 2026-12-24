-- Survival mode (v171): every number of a run in one place. Rules live in Services/SurvivalService and
-- Services/Survival/*, the random map in Modules/RunShape, the models in Build/Run.

local C = Color3.fromRGB

local Survival = {
	Nights = 30,
	TeamMax = 5,
	Land = "Fernwood", -- (the first land; the others come later)

	-- One day in seconds (Config.DayNight builds its clock from these in the survival place)
	Clock = { Dawn = 12, Day = 170, Dusk = 22, Night = 100 },

	-- The campfire in the middle of the camp (v175). Feed it until it is FULL and it goes up a level by itself.
	--   Light = safe circle (studs)   Open = how far the wall of dark fog stands back   Fuel = full
	Generator = {
		{ Light = 42, Open = 92, Fuel = 48 },
		{ Light = 50, Open = 155, Fuel = 90 },
		{ Light = 60, Open = 230, Fuel = 140 },
		{ Light = 72, Open = 330, Fuel = 200 },
		{ Light = 86, Open = 330, Fuel = 260 },
	},
	StartFuel = 28,
	AfterLevel = 0.35, -- a new level starts this full (plus what was left over)
	Heat = 6, -- fuel for one little flame in the item labels
	Burn = { Day = 0.13, Night = 0.28, PerPlayer = 0.2, PerLevel = 0.15, PerNight = 0.01 }, -- fuel a second; +20 % per extra player
	DinoDrain = 0.26, -- fuel a second lost for every dino at the fire (the tiny ones: half)

	-- Real things you carry. The label over a thing shows it with little pictures:
	--   Fire = flames (x Heat fuel in the campfire)   Scrap = bolts (scrap from the grinder)   Food = forks (x FoodUnit)
	--   Cook = what it turns into at the fire
	Items = {
		Wood = { Name = "Log", Fire = 1, Scrap = 1 },
		BigWood = { Name = "Big Log", Fire = 2, Scrap = 2 },
		Amber = { Name = "Amber", Fire = 3 },
		FuelCan = { Name = "Fuel Can", Fire = 5 },
		Scrap = { Name = "Bolts", Scrap = 1 },
		Pan = { Name = "Pan", Scrap = 1 },
		Chair = { Name = "Chair", Fire = 1, Scrap = 1 },
		Tire = { Name = "Tire", Scrap = 2 },
		Radio = { Name = "Radio", Scrap = 2 },
		Fan = { Name = "Fan", Scrap = 2 },
		Sheet = { Name = "Metal Sheet", Scrap = 2 },
		Microwave = { Name = "Microwave", Scrap = 3 },
		TV = { Name = "TV", Scrap = 3 },
		Washer = { Name = "Washing Machine", Scrap = 4 },
		Engine = { Name = "Car Engine", Scrap = 5 },
		MeatS = { Name = "Small Meat", Cook = "CookedS" },
		MeatM = { Name = "Meat", Cook = "CookedM" },
		MeatL = { Name = "Giant Meat", Cook = "CookedL" },
		CookedS = { Name = "Cooked Bite", Food = 1 },
		CookedM = { Name = "Steak", Food = 2 },
		CookedL = { Name = "Giant Steak", Food = 4 },
		Claw = { Name = "Dino Claw" }, -- the trader wants them
		Seed = { Name = "Seed" }, -- drop it and it grows into a tree
		Battery = { Name = "Battery" }, -- goes straight into your flashlight
	},
	CookSeconds = 4,
	FoodUnit = 24,
	MeatSizes = { 4, 9 }, -- dinos smaller than this drop small meat, then normal, then giant
	ItemsMax = 230, -- lying around at the same time
	-- things from the lost houses, by ring (W = weight)
	Junk = {
		{ Pan = 24, Chair = 20, Radio = 16, Tire = 16, Sheet = 14, Fan = 10 },
		{ Radio = 12, Tire = 14, Sheet = 16, Fan = 14, Microwave = 20, TV = 16, FuelCan = 8 },
		{ Microwave = 16, TV = 16, Washer = 24, Engine = 20, FuelCan = 14 },
	},
	-- the two machines: how close a thing (or you with DROP) has to be
	Fire = { Zone = 5.2, Drop = 12 },
	Grinder = { Pos = Vector3.new(15.5, 0, 6), Zone = 4.6, Drop = 9 },
	BenchPos = Vector3.new(16, 0, -5),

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
	--   Junk = things from Config.Junk hop out, Loose = this thing hops out, Item = heals and traps, Tool / Armor / Gun = gear
	-- (v175: the wooden ones near the camp never hold better gear, only things for the grinder and small helpers)
	ChestRings = { 150, 262 }, -- closer: Wood, then Iron, then Gold
	Chests = {
		Wood = {
			Name = "Chest", Rolls = 3,
			Table = {
				{ W = 60, Kind = "Junk", Ring = 1, N = 1 }, { W = 12, Kind = "Loose", Id = "Scrap", N = 2 }, { W = 10, Kind = "Loose", Id = "Battery", N = 1 },
				{ W = 7, Kind = "Loose", Id = "Seed", N = 2 }, { W = 11, Kind = "Item", Id = "Bandage", N = 1 },
			},
		},
		Iron = {
			Name = "Iron Chest", Rolls = 3,
			Table = {
				{ W = 60, Kind = "Junk", Ring = 2, N = 1 }, { W = 14, Kind = "Loose", Id = "Battery", N = 1 }, { W = 14, Kind = "Loose", Id = "Amber", N = 2 },
				{ W = 12, Kind = "Item", Id = "MedSyringe", N = 1 }, { W = 8, Kind = "Item", Id = "TarGrenade", N = 1 }, { W = 8, Kind = "Item", Id = "FencePost", N = 1 },
				{ W = 5, Kind = "Tool", Id = "Axe", Tier = 2 }, { W = 5, Kind = "Tool", Id = "Pick", Tier = 2 }, { W = 5, Kind = "Tool", Id = "Sack", Tier = 2 },
				{ W = 5, Kind = "Tool", Id = "Light", Tier = 2 }, { W = 4, Kind = "Armor", Tier = 2 }, { W = 3, Kind = "Gun", Ring = 1 },
			},
		},
		Gold = {
			Name = "Golden Chest", Rolls = 3,
			Table = {
				{ W = 22, Kind = "Junk", Ring = 3, N = 2 }, { W = 12, Kind = "Loose", Id = "Amber", N = 4 }, { W = 10, Kind = "Loose", Id = "Battery", N = 2 },
				{ W = 10, Kind = "Item", Id = "MedSyringe", N = 2 }, { W = 9, Kind = "Item", Id = "AutoTurret", N = 1 }, { W = 7, Kind = "Item", Id = "Flashbang", N = 2 },
				{ W = 13, Kind = "Tool", Id = "Axe", Tier = 3 }, { W = 13, Kind = "Tool", Id = "Pick", Tier = 3 }, { W = 11, Kind = "Tool", Id = "Sack", Tier = 4 },
				{ W = 9, Kind = "Tool", Id = "Light", Tier = 3 }, { W = 11, Kind = "Armor", Tier = 3 }, { W = 14, Kind = "Gun", Ring = 2 },
			},
		},
	},
	Hunger = { Max = 100, Seconds = 560, Starve = 2, Berry = 14, Low = 30 },

	-- Extra lives for a small team (a dead player normally comes back at sunrise)
	Lives = { 2, 1, 0, 0, 0 },
	RespawnSeconds = 5,

	-- Workbench. Cost = scrap from the shared pile (Costs = one price per step; Team = the whole team has it).
	-- Fire = the campfire has to be this big first.
	Bench = {
		{ Id = "Bed", Name = "BED", Team = true, Costs = { 8, 18, 30 }, Info = "Sleep more! Every night counts +1 day." },
		{ Id = "Sack", Name = "BIGGER SACK", Icon = "Backpack", Costs = { 10, 24, 45 }, Info = "Carry more things." },
		{ Id = "Bandage", Name = "BANDAGE", Item = "Bandage", Cost = 3, Give = 2, Info = "Heals you." },
		{ Id = "Snare", Name = "TRAP", Item = "TripwireSnare", Cost = 5, Give = 1, Info = "Stops a dino." },
		{ Id = "Axe", Name = "BETTER AXE", Costs = { 16, 40 }, Fire = 2, Info = "Chop and hit harder." },
		{ Id = "Pick", Name = "BETTER PICK", Costs = { 14, 36 }, Fire = 2, Info = "Break amber faster." },
		{ Id = "Turret", Name = "TURRET", Item = "AutoTurret", Cost = 22, Give = 1, Fire = 3, Info = "Shoots at dinos." },
		{ Id = "Gun", Name = "BETTER GUN", Icon = "WeaponDamage", Cost = 18, Fire = 3, Info = "Your gun hits harder." }, -- x the gun's level
	},
	Beds = { Vector3.new(-13, 0, -9), Vector3.new(-16, 0, 0), Vector3.new(-13, 0, 9) },

	-- The trader: comes on day First, then every Every days, stays until dark. One swap for each player:
	-- pick 1 of 3 for dino claws (Price = by visit, the last one stays).
	Trader = { First = 2, Every = 3, Price = { 1, 2, 3, 4, 5 }, Offers = { "Axe", "Sack", "Light" }, At = 34 },
	DeployNights = 1.2, -- turrets and shock rods last this many days + nights

	-- What is lying around. Refill = part of the empty ones that grow back every sunrise.
	Nodes = { Amber = 34, Scrap = 24, Berries = 16, Chests = 24, Battery = 14, Junk = 46, Refill = 0.55 },

	-- Wild dinos by day: none at all until the light has been made bigger once, then only a few. They walk
	-- around and leave you alone until you come close.
	Wild = {
		Count = { 0, 3, 4, 5, 6 }, PerPlayer = 0.5, -- by fire level
		Sight = 26,
		Table = { Gallimimus = 26, Parasaurolophus = 20, Pachycephalosaurus = 14, Velociraptor = 10, Glyptodon = 12, Compsognathus = 8 },
		ClawChance = 0.6,
	},

	-- Night attacks: points to spend on dinos. Each kind joins from its day on.
	-- v175: a small one on the very first night, then a BIG one every third night (told the day before, with
	-- drums at sunset). The nights in between belong to the Stalker.
	Attack = {
		Every = 3, Big = 1.5,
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
	BloodMoonEvery = 3, -- every third BIG attack is a blood moon (never with a boss)

	-- Bosses come with the first big attack from this day on (Health is for one player; PerHunter in Config.NightBosses adds more)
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
		FromNight = 2, -- (night 1 and big attacks: only when the fire goes out)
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
	RaidRings = { { 112, 128 }, { 178, 205 }, { 250, 282 } }, -- studs from camp; two landmarks in each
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
