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
		-- (v177: a much bigger map. What each circle opens: Places and RaidRings below)
		-- (v178: bigger again, 760 studs instead of 520 from the camp to the edge)
		{ Light = 42, Open = 124, Fuel = 45 },
		{ Light = 50, Open = 264, Fuel = 80 },
		{ Light = 60, Open = 452, Fuel = 120 },
		{ Light = 72, Open = 690, Fuel = 170 },
		{ Light = 86, Open = 1010, Fuel = 225 }, -- (everything)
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
		-- v178: every creature has its own thing. The trader wants a different one each time (Trader.Wants)
		TinyFrill = { Name = "Tiny Frill", Trade = true },
		SailFin = { Name = "Sail Fin", Trade = true },
		NoseHorn = { Name = "Nose Horn", Trade = true },
		RaptorFeather = { Name = "Raptor Feather", Trade = true },
		BackPlate = { Name = "Back Plate", Trade = true },
		MoonFeather = { Name = "Moon Feather", Trade = true },
		HuskTooth = { Name = "Husk Tooth", Trade = true },
		HuskMask = { Name = "Bone Mask", Trade = true },
		RedStone = { Name = "Fire Stone", Trade = true },
		Sickle = { Name = "Bone Sickle", Trade = true },
		VoidStone = { Name = "Purple Stone", Trade = true },
		BruteHorn = { Name = "Brute Horn", Trade = true },
		Seed = { Name = "Seed" }, -- drop it and it grows into a tree
		Battery = { Name = "Battery" }, -- goes straight into your flashlight
		Serum = { Name = "Dino Serum", Star = 5 }, -- v180: from the Dino Lab. You keep it and drink it when you want
	},
	CookStuds = 15, -- this close to the fire you can cook
	CookSeconds = 4,
	FoodUnit = 24,
	-- What a creature leaves behind (v178): Meat only from wild dinos, never from what attacks the camp. Chance = of its
	-- own thing (Raid: x RaidDrops), MeatChance = of its meat
	-- v180: much rarer (a whole night leaves two or three things, not a heap); nothing on the ground ever despawns
	Drops = {
		Microceratus = { Meat = "MeatS", MeatChance = 0.75, Id = "TinyFrill", Chance = 0.35 },
		Ouranosaurus = { Meat = "MeatM", MeatChance = 0.85, Id = "SailFin", Chance = 0.45 },
		Styracosaurus = { Meat = "MeatM", MeatChance = 0.85, Id = "NoseHorn", Chance = 0.5 },
		Deinonychus = { Meat = "MeatS", MeatChance = 0.7, Id = "RaptorFeather", Chance = 0.3 },
		Stegosaurus = { Meat = "MeatL", Id = "BackPlate", Chance = 0.6 },
		MoonRaptor = { Id = "MoonFeather", Chance = 0.8 },
		HuskPup = { Id = "HuskTooth", Chance = 0.05 },
		HuskRunner = { Id = "HuskMask", Chance = 0.08 },
		HuskThrower = { Id = "RedStone", Chance = 0.1 },
		HuskHunter = { Id = "Sickle", Chance = 0.15 },
		HuskWitch = { Id = "VoidStone", Chance = 0.2 },
		HuskBrute = { Id = "BruteHorn", Chance = 0.22 },
	},
	RaidDrops = 0.7,
	-- things from the lost houses, by ring (W = weight)
	Junk = {
		{ Pan = 24, Chair = 20, Radio = 16, Tire = 16, Sheet = 14, Fan = 10 },
		{ Radio = 12, Tire = 14, Sheet = 16, Fan = 14, Microwave = 20, TV = 16, FuelCan = 1.5 },
		{ Microwave = 16, TV = 16, Washer = 24, Engine = 20, FuelCan = 2.5 },
	},
	-- the two machines: how close a thing (or you with DROP) has to be
	Fire = { Zone = 5.2, Drop = 12 },
	Grinder = { Pos = Vector3.new(25, 0, 14), Zone = 4.6, Drop = 9 },
	BenchPos = Vector3.new(24, 0, -15), -- (v181: more room between the things of the camp)

	-- Your gear. Everybody starts with tier 1; a better one always replaces the old one.
	Tools = {
		Axe = { "RunAxe1", "RunAxe2", "RunAxe3" },
		Pick = { "RunPick1", "RunPick2", "RunPick3" },
	},
	ToolPower = { 1, 2.6, 6 }, -- damage to a tree / amber rock per swing (v178: the first ones are slow, a better one is a big step)
	ToolReach = 8.5,
	Sacks = { 5, 10, 15, 25 },
	SackPictures = { "FieldSatchel", "RangerPack", "ExpeditionPack", "HaulerFrame" },
	-- flashlights: seconds on one battery. v177: nobody starts with one. The first hangs in the light tower
	-- (weak: short and narrow), the better ones are in chests
	Lights = {
		{ Id = "RunLight1", Name = "Flashlight", Seconds = 110, Range = 26, Angle = 30, Bright = 4 },
		{ Id = "RunLight2", Name = "Strong Light", Seconds = 200, Range = 42, Angle = 42, Bright = 6 },
		{ Id = "RunLight3", Name = "Sun Light", Seconds = 330, Range = 58, Angle = 56, Bright = 9 },
	},
	Armor = { -- the plates of Config.Loot, with stronger numbers for a run
		{ Id = "HideVest", HP = 25, DR = 0.12 },
		{ Id = "ScaleMail", HP = 50, DR = 0.22 },
		{ Id = "KingsMantle", HP = 85, DR = 0.34 },
	},

	-- What breaks into pieces. Tool = what you need (nil = both tools work).
	Breaks = {
		Tree = { Tool = "Axe", Health = 11, Gives = "Wood", Seed = 0.3 }, -- (Health and wood grow with the size of the tree)
		Amber = { Tool = "Pick", Health = 15, Gives = "Amber", Count = 2 },
		Scrap = { Health = 7, Gives = "Scrap", Count = 3 },
	},
	GrowSeconds = 170, -- a planted seed is a full tree again

	-- Chests (v178, Survival/Chests): the further from the camp, the better. In every one is ONE main thing (W = weight),
	-- in the better ones also a small helper, plus Junk pieces for the grinder. Kinds of things:
	--   Item = heals and traps (one for everybody close by), Loose = things, What = gear (Tier; Step = one better than the
	--   team has, at most Tier), Gun = one of Guns[n]. v180: everything falls out as a real thing: equip it, store it, or
	--   drag it to a friend.
	-- Hold = seconds to open, Curse = beat one of these groups first. (Pickaxes are only in the mines.)
	ChestRings = { 256, 420 }, -- closer: Wood, then Iron, then Gold
	GoldChance = 0.55, -- in the outer ring: a cursed golden one, else iron
	ChestPity = 2, -- after this many better chests without gear the next one has some
	ChestShare = 45, -- studs
	ChestShake = 0.95, -- seconds from the click to the lid
	Chests = {
		Wood = {
			Name = "Chest", Hold = 0.6, Junk = 1, Ring = 1,
			Main = {
				{ W = 26, Item = "Bandage", N = 2 }, { W = 18, Loose = "Battery", N = 1 }, { W = 12, Loose = "Seed", N = 2 }, { W = 13, Loose = "CookedM", N = 1 },
				{ W = 13, Item = "TripwireSnare", N = 2 }, { W = 10, Item = "TarGrenade", N = 1 }, { W = 5, What = "Sack", Tier = 2 }, { W = 3, What = "Armor", Tier = 1 },
			},
		},
		Iron = {
			Name = "Iron Chest", Hold = 2.2, Junk = 1, Ring = 2,
			Main = {
				{ W = 14, Item = "MedSyringe", N = 1 }, { W = 9, Item = "FencePost", N = 1 }, { W = 9, Item = "Flashbang", N = 2 }, { W = 5, Loose = "Amber", N = 1 },
				{ W = 13, What = "Axe", Tier = 2 }, { W = 13, What = "Sack", Tier = 3, Step = true }, { W = 11, What = "Light", Tier = 2 },
				{ W = 11, What = "Armor", Tier = 2, Step = true }, { W = 6, Gun = 1 },
			},
			Help = { { W = 5, Item = "Bandage", N = 1 }, { W = 4, Loose = "Battery", N = 1 }, { W = 3, Loose = "Seed", N = 1 } },
		},
		Gold = {
			Name = "Cursed Chest", Hold = 0.8, Junk = 2, Ring = 3,
			Curse = { { HuskRunner = 2, HuskThrower = 1 }, { HuskPup = 4, HuskThrower = 1 }, { HuskHunter = 1, HuskPup = 2 }, { HuskBrute = 1 } },
			Main = {
				{ W = 16, What = "Axe", Tier = 3 }, { W = 13, What = "Light", Tier = 3 }, { W = 16, What = "Armor", Tier = 3 }, { W = 14, What = "Sack", Tier = 4 },
				{ W = 20, Gun = 2 }, { W = 8, Item = "AutoTurret", N = 1 },
			},
			Help = { { W = 5, Item = "MedSyringe", N = 2 }, { W = 4, Loose = "Battery", N = 2 }, { W = 3, Item = "Flashbang", N = 2 }, { W = 2, Loose = "Amber", N = 1 } },
		},
	},
	Hunger = { Max = 100, Seconds = 560, Starve = 2, Berry = 14, Low = 30 },

	-- Extra lives for a small team (a dead player normally comes back at sunrise)
	Lives = { 2, 1, 0, 0, 0 },
	RespawnSeconds = 5,

	-- Workbench (v176, like the one in 99 Nights: the bench itself has levels). Cost = scrap from the shared pile
	-- (Costs = one price per step). Bench = the level it needs. Build = you put it down yourself (Survival/Builds);
	-- AfterBoss (v181) = only when the first boss is beaten: time to get ready for it. Max = that many for the whole team. No axe or pickaxe here: better ones are only in chests.
	-- v180: everything costs about half of what it did, and there is a tab full of traps
	BenchLevels = { 7, 16, 30 }, -- to level 2, 3, 4
	BenchTabs = { { Id = "Camp", Name = "CAMP" }, { Id = "Base", Name = "BASE" }, { Id = "Trap", Name = "TRAPS" }, { Id = "You", Name = "YOU" } },
	Bench = {
		{ Id = "BedHay", Tab = "Camp", Name = "HAY BED", Build = true, Max = 1, Cost = 4, AfterBoss = true, Info = "Every night counts +1 day!" },
		{ Id = "Farm", Tab = "Camp", Name = "FARM", Build = true, Max = 3, Cost = 6, Bench = 2, Info = "Grows food every day." },
		{ Id = "Bed", Tab = "Camp", Name = "BED", Build = true, Max = 1, Cost = 10, AfterBoss = true, Bench = 2, Info = "Every night counts +1 day!" },
		{ Id = "Clock", Tab = "Camp", Name = "SUN CLOCK", Build = true, Max = 1, Cost = 3, Info = "Shows when night comes." },
		{ Id = "Pot", Tab = "Camp", Name = "COOK POT", Build = true, Max = 1, Cost = 8, Bench = 2, Info = "Cooked meat fills you more." },
		{ Id = "BedBig", Tab = "Camp", Name = "KING BED", Build = true, Max = 1, Cost = 18, AfterBoss = true, Bench = 3, Info = "Every night counts +1 day!" },
		{ Id = "Drill", Tab = "Camp", Name = "AMBER DRILL", Build = true, Max = 2, Cost = 22, Bench = 4, Info = "Feeds the fire by itself." },
		{ Id = "Time", Tab = "Camp", Name = "TIME GATE", Build = true, Max = 1, Cost = 25, Bench = 4, Info = "Skips a whole night!" },
		{ Id = "Wall", Tab = "Base", Name = "WOOD WALL", Build = true, Cost = 1, Info = "Keeps dinos out." },
		{ Id = "Gate", Tab = "Base", Name = "GATE", Build = true, Cost = 2, Info = "You can walk through, dinos can't." },
		{ Id = "Crate", Tab = "Base", Name = "CRATE", Build = true, Max = 6, Cost = 3, Info = "Keep your things in it." },
		{ Id = "Torch", Tab = "Base", Name = "TORCH", Build = true, Max = 10, Cost = 3, Info = "A small safe light." },
		{ Id = "Strong", Tab = "Base", Name = "IRON WALL", Build = true, Cost = 4, Bench = 2, Info = "Very strong! Put it on a wood wall." },
		{ Id = "Radar", Tab = "Base", Name = "RADAR", Build = true, Max = 1, Cost = 10, Bench = 3, Info = "Shows you the chests." },
		{ Id = "Hammer", Tab = "Base", Name = "HAMMER", Hammer = true, Cost = 0, Info = "Take things down. You get the scrap back!" },
		{ Id = "Spikes", Tab = "Trap", Name = "SPIKES", Build = true, Cost = 2, Info = "Shoot up under dinos!" },
		{ Id = "Boom", Tab = "Trap", Name = "BOOM BARREL", Build = true, Cost = 2, Info = "Blows up. BOOM!" },
		{ Id = "Tar", Tab = "Trap", Name = "TAR PIT", Build = true, Cost = 3, Info = "Dinos get stuck. Burns next to fire!" },
		{ Id = "Log", Tab = "Trap", Name = "SWING LOG", Build = true, Cost = 6, Bench = 2, Info = "Smashes dinos away!" },
		{ Id = "Saw", Tab = "Trap", Name = "SAW", Build = true, Cost = 7, Bench = 2, Info = "Cuts everything on the rail." },
		{ Id = "Darts", Tab = "Trap", Name = "DART FACE", Build = true, Max = 6, Cost = 9, Bench = 3, Info = "Shoots dinos in front of it." },
		{ Id = "Flame", Tab = "Trap", Name = "FIRE PIT", Build = true, Cost = 9, Bench = 3, Info = "Spits fire at dinos!" },
		{ Id = "Freezer", Tab = "Trap", Name = "ICE CLAW", Build = true, Max = 4, Cost = 12, Bench = 4, Info = "Freezes all dinos near it!" },
		{ Id = "Zapper", Tab = "Trap", Name = "ZAP TOWER", Build = true, Max = 4, Cost = 14, Bench = 4, Info = "Lightning jumps from dino to dino!" },
		{ Id = "Turret", Tab = "Trap", Name = "TURRET", Item = "AutoTurret", Cost = 14, Give = 1, Bench = 4, Info = "Shoots at dinos." },
		{ Id = "Bandage", Tab = "You", Name = "BANDAGE", Item = "Bandage", Cost = 2, Give = 2, Info = "Heals you." },
		{ Id = "Snare", Tab = "You", Name = "ROPE TRAP", Item = "TripwireSnare", Cost = 3, Give = 1, Info = "Stops a dino." },
		{ Id = "Sack", Tab = "You", Name = "BIGGER SACK", Icon = "Backpack", Costs = { 6, 14, 26 }, Info = "Carry more things." },
		{ Id = "Gun", Tab = "You", Name = "BETTER GUN", Icon = "WeaponDamage", Cost = 12, Bench = 3, Info = "Your gun hits harder." }, -- x the gun's level
	},
	-- Size = the ground it takes. Block = dinos can't walk through and break it. Snap = joins to the next one.
	Builds = {
		Wall = { Size = Vector3.new(8, 7, 1.4), Health = 260, Far = 22, Block = true, Snap = true },
		Gate = { Size = Vector3.new(8, 8, 1.4), Health = 260, Far = 22, Block = true, Snap = true },
		Strong = { Size = Vector3.new(8, 7, 1.4), Health = 800, Far = 22, Over = "Wall", Block = true, Snap = true },
		-- v180 the traps (Survival/Traps). Hurt = damage, Every = seconds between, Wear = what one use costs it,
		-- Far = how far outside the firelight you may put it
		Spikes = { Size = Vector3.new(6, 2, 6), Trap = "Spikes", Far = 26, Health = 120, Hurt = 26, Every = 0.9, Wear = 2.4 },
		Tar = { Size = Vector3.new(9.6, 1, 9.6), Trap = "Tar", Far = 26, Health = 150, Slow = 0.28, Every = 0.4, Wear = 0.3, Burn = 7 },
		Boom = { Size = Vector3.new(3, 4, 3), Trap = "Boom", Far = 26, Health = 40, Hurt = 130, Range = 4.5, Blast = 14 },
		Log = { Size = Vector3.new(10, 9, 5), Trap = "Log", Far = 26, Health = 160, Hurt = 55, Every = 3.2, Wear = 4 },
		Saw = { Size = Vector3.new(9.8, 3, 3), Trap = "Saw", Far = 26, Health = 150, Hurt = 13, Every = 0.3, Wear = 0.8 },
		Flame = { Size = Vector3.new(6.8, 2, 6.8), Trap = "Flame", Far = 26, Health = 150, Hurt = 10, Every = 0.35, Burst = 2.4, Rest = 4, Wear = 0.7 },
		Darts = { Size = Vector3.new(3.6, 7.4, 3.6), Trap = "Darts", Far = 22, Health = 150, Hurt = 13, Every = 0.9, Range = 30, Wear = 0.6 },
		Freezer = { Size = Vector3.new(4.4, 5, 4.4), Trap = "Freezer", Far = 22, Health = 150, Range = 11, Freeze = 2.6, Every = 9, Wear = 5 },
		Zapper = { Size = Vector3.new(3.6, 8, 3.6), Trap = "Zapper", Far = 22, Health = 150, Hurt = 20, Chain = 4, Range = 18, Every = 2.2, Wear = 1.6 },
		Crate = { Size = Vector3.new(4.2, 3, 3.4), Holds = 15 },
		Torch = { Size = Vector3.new(2, 7, 2), Light = 18, Far = 60 },
		BedHay = { Size = Vector3.new(3.8, 1, 6.6), Days = 1 },
		Bed = { Size = Vector3.new(4, 3, 7.2), Days = 1 },
		BedBig = { Size = Vector3.new(6.2, 6, 7.4), Days = 1 },
		Clock = { Size = Vector3.new(3.2, 4, 3.2) },
		Pot = { Size = Vector3.new(3.4, 4, 3.4), Food = 1.5 },
		Farm = { Size = Vector3.new(6, 2, 6), Food = 40 },
		Radar = { Size = Vector3.new(3.4, 6, 3.4) },
		Drill = { Size = Vector3.new(5.2, 8, 4), Fuel = 4, Every = 16 },
		Time = { Size = Vector3.new(4.8, 6, 4.8), Use = 30 },
	},
	BuildsMax = 130,

	-- The trader: comes on day First, then every Every days, stays until dark. v178: he has three wishes, one easy, one
	-- harder and one really hard, and they are other ones every time. The harder the wish, the better what he gives.
	-- Everybody can fill each wish once per visit. Level = fire level from which he may ask for it.
	--   Gives: { Item, N } a small helper, { Loose, N } a thing to carry, { Gear } one step better than yours, { Gun = pool }
	Trader = {
		First = 2, Every = 2, At = 34,
		Wants = {
			{ { Id = "TinyFrill", N = 1 }, { Id = "HuskTooth", N = 1 }, { Id = "SailFin", N = 1 }, { Id = "HuskMask", N = 1 } },
			{ { Id = "NoseHorn", N = 1 }, { Id = "RaptorFeather", N = 2 }, { Id = "RedStone", N = 1 }, { Id = "HuskMask", N = 2 }, { Id = "SailFin", N = 2 } },
			{ { Id = "BackPlate", N = 1, Level = 3 }, { Id = "BruteHorn", N = 1 }, { Id = "Sickle", N = 1, Level = 3 }, { Id = "MoonFeather", N = 1 }, { Id = "VoidStone", N = 1, Level = 4 } },
		},
		Gives = {
			{ { Item = "Bandage", N = 4 }, { Loose = "Battery", N = 2 }, { Item = "TripwireSnare", N = 3 }, { Item = "TarGrenade", N = 2 } },
			{ { Gear = "Sack" }, { Gear = "Light" }, { Item = "MedSyringe", N = 3 }, { Loose = "Amber", N = 2 } },
			{ { Gear = "Armor" }, { Gear = "Axe" }, { Gun = 1 }, { Gun = 2, Level = 4 } },
		},
	},
	DeployNights = 1.2, -- turrets and shock rods last this many days + nights

	-- What is lying around. Refill = part of the empty ones that grow back every sunrise.
	-- v177: amber (and the fuel cans) are rare, most amber is at the two mines; scrap piles are common
	-- v178: amber and fuel cans are something special now: a handful on the whole map, plus the mines
	Nodes = { Amber = 9, Scrap = 94, Berries = 56, Chests = 33, Battery = 27, Junk = 98, Fuel = 4, Refill = 0.55, RefillAmber = 0.12 },
	MineAmber = 4, -- rocks at every mine

	-- v177: the places of the map. At = studs from the camp, Pad = radius of its flat ground.
	--   Tower  the first flashlight, one for everybody      Mine  a better pickaxe (Tier), one for everybody, and amber
	--   Cage   a lost scientist and what guards them (Lost)  Loot  an empty old place with a chest and things to take
	-- (the numbers in At belong to the circles of Generator.Open)
	-- With RaidRings: fire level 2 opens the tower, the cabin and the first scientist; level 3 the first raid, a mine
	-- and the gas station; level 4 the second raid ...
	Places = {
		{ Id = "LightTower", Kind = "Tower", Name = "LIGHT TOWER", Icon = "Target", Color = C(255, 220, 120), At = { 172, 204 }, Pad = 20, Ring = 1 },
		{ Id = "MineA", Kind = "Mine", Name = "OLD MINE", Icon = "Amber", Color = C(255, 180, 70), At = { 310, 400 }, Pad = 30, Ring = 2, Tier = 2 },
		{ Id = "MineB", Kind = "Mine", Name = "DEEP MINE", Icon = "Amber", Color = C(255, 180, 70), At = { 730, 880 }, Pad = 30, Ring = 3, Tier = 3 },
		{ Id = "Gas", Kind = "Loot", Name = "GAS STATION", Icon = "Rocket", Color = C(230, 120, 90), At = { 300, 400 }, Pad = 30, Ring = 2 },
		{ Id = "Barn", Kind = "Loot", Name = "OLD BARN", Icon = "Nest", Color = C(214, 110, 90), At = { 500, 640 }, Pad = 30, Ring = 3 },
		{ Id = "Bus", Kind = "Loot", Name = "SCHOOL BUS", Icon = "Rocket", Color = C(240, 190, 80), At = { 500, 640 }, Pad = 26, Ring = 3 },
		{ Id = "Tents", Kind = "Loot", Name = "LOST CAMP", Icon = "Nest", Color = C(150, 200, 140), At = { 730, 890 }, Pad = 26, Ring = 3 },
		{ Id = "Cabin", Kind = "Loot", Name = "OLD CABIN", Icon = "Nest", Color = C(200, 170, 130), At = { 168, 216 }, Pad = 24, Ring = 1 },
		{ Id = "Cage1", Kind = "Cage", At = { 186, 226 }, Pad = 18, Ring = 1, Tier = 1 },
		{ Id = "Cage2", Kind = "Cage", At = { 310, 410 }, Pad = 18, Ring = 2, Tier = 2 },
		{ Id = "Cage3", Kind = "Cage", At = { 500, 640 }, Pad = 18, Ring = 3, Tier = 3 },
		{ Id = "Cage4", Kind = "Cage", At = { 730, 890 }, Pad = 18, Ring = 3, Tier = 4 },
	},

	-- v177: the four lost scientists (Survival/Lost). Each sits in a cage somewhere with guards around it. Do
	-- the job of the cage, open it, carry the scientist home to the campfire: from then on every night counts one day more.
	Lost = {
		{ Name = "Dr. Rosa", Rig = "DocRosa", Coat = C(232, 236, 242), Hair = C(196, 84, 44), Skin = C(240, 200, 164), Role = "Heal", Perk = "Heal", PerkText = "Throws heals at you!" },
		{ Name = "Dr. Finn", Rig = "DocFinn", Coat = C(176, 214, 238), Hair = C(58, 44, 40), Skin = C(150, 104, 74), Role = "Food", Perk = "Fire", PerkText = "Brings food to the fire!" },
		{ Name = "Dr. Mei", Rig = "DocMei", Coat = C(236, 214, 178), Hair = C(30, 28, 36), Skin = C(246, 214, 176), Role = "Gather", Perk = "Tools", PerkText = "Gets wood and bolts!" },
		{ Name = "Dr. Otto", Rig = "DocOtto", Coat = C(200, 226, 192), Hair = C(214, 214, 220), Skin = C(236, 188, 156), Role = "Fight", Perk = "Light", PerkText = "Fights the dinos with you!" },
	},
	-- v181: what they do at home (Survival/Helpers). Speeds in studs a second (you walk 17)
	Helpers = {
		Health = 130, Bandage = 65, -- (one bandage heals this much, or gets them up again)
		Walk = 6.5, Out = 11, Run = 14, Far = 250, -- (Far = studs from the camp they go for something)
		Notice = 13, Hunters = 2, -- a dino this close goes for them; never more than so many at once
		ThrowFar = 48, ThrowEvery = 4.5, ThrowHit = 5.5, ThrowHeal = 22,
		HuntSeconds = 6, WorkSeconds = 6, Carry = 2, Rest = { 14, 24 },
		Shoot = 38, ShootEvery = 1.3, Damage = 14, DamagePerNight = 1,
	},
	-- v180: how hard the next one is, by how many are home already. Guards = asleep round the cage, Wave = who comes
	-- while you do the job, Chase = who runs after you on the way home (every ChaseEvery seconds or a bit later)
	LostHard = {
		{ Guards = { HuskPup = 2, HuskRunner = 1 }, Wave = { "HuskPup", "HuskPup" }, Chase = { "HuskPup", "HuskPup" }, ChaseEvery = 16, Seals = 3, SealHealth = 45, Turns = 3, Hold = 16, Runes = 3, Thieves = 1, ThiefHealth = 2.5 },
		{ Guards = { HuskRunner = 2, HuskThrower = 1 }, Wave = { "HuskRunner", "HuskPup" }, Chase = { "HuskRunner", "HuskPup" }, ChaseEvery = 14, Seals = 4, SealHealth = 60, Turns = 4, Hold = 22, Runes = 4, Thieves = 2, ThiefHealth = 3.5 },
		{ Guards = { HuskHunter = 1, HuskThrower = 2 }, Wave = { "HuskRunner", "HuskThrower" }, Chase = { "HuskRunner", "HuskRunner", "HuskThrower" }, ChaseEvery = 12, Seals = 5, SealHealth = 75, Turns = 4, Hold = 28, Runes = 5, Thieves = 2, ThiefHealth = 5 },
		{ Guards = { HuskBrute = 1, HuskHunter = 1, HuskWitch = 1 }, Wave = { "HuskHunter", "HuskRunner" }, Chase = { "HuskHunter", "HuskRunner", "HuskWitch" }, ChaseEvery = 10, Seals = 6, SealHealth = 90, Turns = 5, Hold = 34, Runes = 6, Thieves = 3, ThiefHealth = 6 },
	},
	LostHome = 17, -- this close to the fire they are safe
	LostBoard = Vector3.new(-26, 0, -13), -- the board with their pictures

	-- Wild dinos by day: none at all until the light has been made bigger once, then only a few. They walk
	-- around and leave you alone until you come close.
	Wild = {
		-- v179: wild dinos. Microceratus and Ouranosaurus run away, Styracosaurus and Stegosaurus want to be left alone, Deinonychus hunt in packs.
		-- From = fire level. Food only comes from them (and from berries and the farm): go out and hunt.
		Count = { 2, 5, 6, 7, 8 }, PerPlayer = 0.7, -- by fire level
		Sight = 26,
		Table = {
			{ Id = "Microceratus", W = 30, Group = 2 }, { Id = "Ouranosaurus", W = 26, Group = 2, From = 2 }, { Id = "Styracosaurus", W = 20, From = 2 },
			{ Id = "Deinonychus", W = 16, Group = 3, From = 2 }, { Id = "Stegosaurus", W = 11, From = 3 }, { Id = "MoonRaptor", W = 3.5, From = 2 },
		},
		First = { "Microceratus" }, -- (all there is before the fire has grown once)
	},

	-- v176 How they fight (Survival/Fighters). You walk 17 and run 27 studs a second, so you can always get away.
	-- Health is made for the first axe (v177: 10 a hit, 15 on the head: a raptor takes about eight hits, with the
	-- second axe four). Bite = damage. Wind = seconds of warning. MaxSize: nothing in a run is a giant (v177).
	--   Chase: Reach, Every (seconds between bites)   Shoot: keeps Near..Far away, Shot = how fast the spit flies
	--   Ram: Dash = speed of the charge   Tank: Radius of the slam   no Role = a peaceful one that runs away
	Fight = {
		MaxSize = 7.5, BossSize = 9, BossHit = 0.85, -- (v178: was 13 = 48 studs long. BossHit = x its damage)
		Back = 45, -- damage of a stone that you hit back
		Turn = 0.45, -- seconds between two bites on one player, however many there are
		Smash = 1.8, -- x damage to walls
		Kinds = {
			-- the Husks, the Stalker's pack (v178), in three groups:
			--   1. they pick YOU: run at you, jump at you (Leap), step back after a bite (Hop)
			HuskPup = { Role = "Chase", Health = 42, Speed = 14.5, Reach = 4.5, Every = 1.6, Wind = 0.34, Bite = 4, Hop = 0.5 },
			HuskRunner = { Role = "Chase", Health = 110, Speed = 14.5, Reach = 6, Every = 1.7, Wind = 0.44, Bite = 8, Claws = true, Hop = 0.7, Leap = { Near = 9, Far = 20, Every = 6, Speed = 42, Wind = 0.55 } },
			HuskHunter = { Role = "Chase", Health = 210, Speed = 15.5, Reach = 8, Every = 1.7, Wind = 0.5, Bite = 14, Claws = true, Hop = 0.6, Leap = { Near = 10, Far = 24, Every = 4.5, Speed = 48, Wind = 0.5 } },
			--   2. they stay back and throw. Swing at the stone when it comes and it flies back! (Volley = stones per throw)
			HuskThrower = { Role = "Shoot", Health = 78, Speed = 12.5, Near = 17, Far = 38, Every = 3, Shot = 34, Bite = 9, Color = C(255, 70, 60) },
			HuskWitch = { Role = "Shoot", Health = 150, Speed = 12.5, Near = 18, Far = 42, Every = 3.8, Shot = 36, Bite = 9, Volley = 3, Color = C(170, 90, 255) },
			--   3. slow, very tough, hits the ground. After that it is out of breath (Tired): hit it now, that counts more
			HuskBrute = { Role = "Tank", Health = 330, Speed = 7.5, Reach = 9, Every = 3.6, Wind = 1.15, Bite = 24, Radius = 10.5, Tired = 1.7 },
			-- the wild dinos
			Microceratus = { Health = 14 }, Ouranosaurus = { Health = 55 }, MoonRaptor = { Health = 40 },
			Styracosaurus = { Role = "Ram", Health = 95, Speed = 11, Reach = 6, Every = 2, Wind = 0.75, Bite = 9, Dash = 34 },
			Deinonychus = { Role = "Chase", Health = 72, Speed = 15, Reach = 5.5, Every = 1.8, Wind = 0.4, Bite = 6, Hop = 0.8, Leap = { Near = 8, Far = 17, Every = 7, Speed = 40, Wind = 0.5 } },
			Stegosaurus = { Role = "Tank", Health = 290, Speed = 11.5, Reach = 8, Every = 2.8, Wind = 0.85, Bite = 18, Radius = 8.5, Tired = 1.1 },
		},
	},

	-- Night attacks: points to spend on dinos. Each kind joins from its day on.
	-- v175: a small one on the very first night, then a BIG one every third night (told the day before, with
	-- drums at sunset). The nights in between belong to the Stalker.
	Attack = {
		Every = 3, Big = 1.5,
		Points = 7, PerNight = 2.8, PerPlayer = 0.55, -- (+55 % for every extra player)
		AtFire = 0.72, -- this part goes for the machine, the rest for you
		Alive = 3, AlivePerNight = 1, AlivePerPlayer = 2, AliveTop = 9, AliveMax = 16, -- at the same time
		Health = 1, HealthPerNight = 0.045, -- x Fight.Kinds
		Bite = 0.9, BitePerNight = 0.03,
		-- squads: who comes together. From / To = days
		Squads = {
			{ Cost = 1.8, From = 1, To = 9, Group = { HuskPup = 3 } }, -- (the first night: only little ones, you have an axe)
			{ Cost = 2.8, From = 2, Group = { HuskRunner = 2 } },
			{ Cost = 3.2, From = 2, Group = { HuskThrower = 1, HuskRunner = 1 } },
			{ Cost = 3.6, From = 4, Group = { HuskThrower = 2 } },
			{ Cost = 5, From = 4, Group = { HuskBrute = 1, HuskPup = 2 } },
			{ Cost = 6.2, From = 6, Group = { HuskBrute = 1, HuskThrower = 1 } },
			{ Cost = 5.4, From = 7, Group = { HuskHunter = 2 } },
			{ Cost = 4.8, From = 8, Group = { HuskWitch = 1, HuskRunner = 1 } },
			{ Cost = 9.5, From = 11, Group = { HuskBrute = 1, HuskWitch = 1, HuskHunter = 1 } },
		},
	},
	-- v178: a night without a big attack always has something of its own (never the same twice in a row). Points = part of
	-- the normal attack that comes as well, Rest = x the seconds until the Stalker comes back
	Events = {
		Hunt = { Name = "THE HUNT", Text = "The Stalker wants you. Stay in the light!", Icon = "Danger", Color = C(255, 70, 80), From = 2, Points = 0.4, Rest = 0.45 },
		Thieves = { Name = "THIEVES", Text = "They steal your bolts. Catch them!", Icon = "Scrap", Color = C(255, 190, 70), From = 2, Points = 0.35, Count = 3, PerPlayer = 1, Steal = 3 },
		Stars = { Name = "FALLING STARS", Text = "Amber falls from the sky. Go and get it!", Icon = "Amber", Color = C(255, 170, 60), From = 2, Points = 0.35, Count = 3, Amber = 2 },
		Totems = { Name = "DARK TOTEMS", Text = "They eat your fire. Smash them!", Icon = "Target", Color = C(190, 110, 255), From = 3, Points = 0.4, Count = 3, Health = 90, Drain = 0.16 },
		Cold = { Name = "ICE NIGHT", Text = "The fire burns much faster!", Icon = "Fire", Color = C(130, 210, 255), From = 2, Points = 0.6, Burn = 1.9 },
		Pups = { Name = "LITTLE ONES", Text = "So many of them!", Icon = "Nest", Color = C(255, 120, 90), From = 3, Points = 1, Only = "HuskPup" },
	},
	BloodMoonEvery = 3, -- every third BIG attack is a blood moon (never with a boss)

	-- Bosses come with the first big attack from this day on (Health is for one player; PerHunter in Config.NightBosses adds more)
	Bosses = {
		-- (v176: beaten with an axe, about a minute of hitting; v177: the axes hit half as hard)
		-- (v178: about a fifth less)
		-- (v180: six different ones, all of the Stalker's cult)
		[5] = { Id = "HuskKing", Health = 720 },
		[10] = { Id = "HuskHorn", Health = 1360 },
		[15] = { Id = "HuskSail", Health = 2250 },
		[20] = { Id = "HuskTomb", Health = 3400 },
		[25] = { Id = "HuskBone", Health = 4800 },
		[30] = { Id = "HuskLord", Health = 6400 },
	},

	-- The Stalker: hunts anyone out in the dark
	-- (v177: it comes every night and much sooner. FirstNight / BigNight = x the seconds you have in the dark)
	Stalker = {
		-- (v178: more of it. Sooner again, it walks round the light when everybody stays in, comes INTO the light when the
		-- fire is low, and by day it sometimes stands between the trees far away and looks at you)
		DarkSeconds = 5, BlackoutSeconds = 3, FirstNight = 1.7, BigNight = 1.2,
		Away = 58, Watch = 1.8, Rest = 9,
		Prowl = 14, -- seconds between two visits at the edge of the light
		LowFire = 0.3, -- below this part of a full fire it dares to come in
		Glimpse = { 45, 95 }, GlimpseAway = { 62, 84 }, -- by day: seconds between, studs away
		Chase = 0.8, -- x its normal running speed (v176: faster than you walk, slower than you run)
		-- the flashlight in its face: Flash = seconds until it freezes, Scared = it stands there and shakes,
		-- Flee = then it turns round and runs, Cost = battery, RestScared = seconds until it dares to come back
		Flash = 0.35, Scared = 1.4, Flee = 4, Cost = 12, RestScared = 8,
	},

	-- Raid buildings (Survival/Raids, Build/Run/RunForts). v177: three big floors with stairs between them; walking
	-- onto a floor wakes it up. Rooms = per floor the groups that come out of its dark doorways, one after the other.
	-- On the last floor is the vault. Only three of these six stand on a map, one in each of the outer rings.
	-- Further out and every time it comes back they are tougher. The last ones are strong, never giant.
	RaidHealth = { 0.9, 1.25, 1.6 }, RaidBite = { 0.85, 1.1, 1.35 },
	-- v180: a beaten one sleeps this many real seconds (20 minutes), then it is full again, one level harder (at most 3)
	RaidCooldown = 1200, RaidMost = 12, -- (never more of the pack than this at once)
	-- what you do in them (Survival/RaidGoals). Engine / Signal = seconds to guard, FireTime = how long a bowl burns
	RaidGoals = { Drums = 3, Engine = 38, Fires = 4, FireTime = 75, Signal = 42, Crystals = 4, CrystalHealth = 170, BeastHealth = 3.2 },
	RaidScrap = { 3, 5, 8 }, RaidAmber = { 2, 3, 4 }, -- what lies around the open chest, by ring
	Raids = {
		Nest = {
			Name = "LOST HOTEL", Icon = "Nest", Color = C(214, 120, 84),
			Rooms = { { { HuskPup = 4 }, { HuskRunner = 2 } }, { { HuskRunner = 2, HuskPup = 2 }, { HuskThrower = 2, HuskRunner = 1 } }, { { HuskRunner = 2, HuskThrower = 2 }, { HuskHunter = 1, HuskPup = 3 }, { HuskBrute = 1, HuskRunner = 2 } } },
		},
		Plane = {
			Name = "AIR HANGAR", Icon = "Rocket", Color = C(112, 160, 190),
			Rooms = { { { HuskPup = 3, HuskThrower = 1 }, { HuskRunner = 2 } }, { { HuskThrower = 3 }, { HuskRunner = 2, HuskThrower = 1 } }, { { HuskHunter = 1, HuskThrower = 1 }, { HuskWitch = 1, HuskRunner = 1 }, { HuskBrute = 1, HuskThrower = 2 } } },
		},
		Temple = {
			Name = "OLD TEMPLE", Icon = "Boss", Color = C(214, 176, 84),
			Rooms = { { { HuskRunner = 1, HuskPup = 3 }, { HuskThrower = 2 } }, { { HuskBrute = 1, HuskPup = 1 }, { HuskWitch = 1, HuskRunner = 1 } }, { { HuskThrower = 2, HuskRunner = 2 }, { HuskWitch = 1, HuskHunter = 1 }, { HuskBrute = 2 } } },
		},
		Tower = {
			Name = "RADIO STATION", Icon = "Target", Color = C(126, 176, 112),
			Rooms = { { { HuskRunner = 2 }, { HuskThrower = 1, HuskPup = 3 } }, { { HuskThrower = 2, HuskRunner = 2 }, { HuskHunter = 2 } }, { { HuskHunter = 1, HuskThrower = 2 }, { HuskRunner = 3 }, { HuskBrute = 1, HuskHunter = 1 } } },
		},
		Crystals = {
			Name = "AMBER FACTORY", Icon = "Amber", Color = C(226, 150, 60),
			Rooms = { { { HuskPup = 5 }, { HuskBrute = 1 } }, { { HuskThrower = 2, HuskPup = 3 }, { HuskBrute = 1, HuskRunner = 1 } }, { { HuskBrute = 1, HuskThrower = 2 }, { HuskRunner = 3 }, { HuskBrute = 1, HuskWitch = 1 } } },
		},
		Lab = {
			Name = "DINO LAB", Icon = "DNA", Color = C(176, 130, 214),
			Rooms = { { { HuskRunner = 2, HuskPup = 2 }, { HuskThrower = 2 } }, { { HuskRunner = 2, HuskThrower = 1 }, { HuskHunter = 1, HuskWitch = 1 } }, { { HuskThrower = 2, HuskHunter = 1 }, { HuskWitch = 2 }, { HuskHunter = 1, HuskBrute = 1 } } },
		},
	},
	RaidRings = { { 322, 384 }, { 512, 616 }, { 750, 868 } }, -- studs from camp; one building in each ...
	RaidLuck = { 0.35, 0.5, 0.5 }, -- ... and with this much luck a second one (v180)
	RaidResetStuds = 70, -- everybody this far away = the floor they were on starts over

	-- v180: what a night boss leaves on the ground. Guns / Upgrades = pieces per player; an upgrade is one step better
	-- than what the team has
	BossLoot = { Guns = 1, Upgrades = 1, Scrap = 5, Amber = 3 },

	-- v180: the serum of the Dino Lab. Drink it whenever you want; which dino you become is pure luck (W = weight)
	Serum = {
		Seconds = { Bad = 25, Okay = 40, Good = 50, Amazing = 60 },
		Dinos = {
			{ Id = "Compsognathus", W = 18, Luck = "Bad" }, { Id = "Gallimimus", W = 18, Luck = "Bad" },
			{ Id = "Parasaurolophus", W = 14, Luck = "Okay" }, { Id = "Pachycephalosaurus", W = 13, Luck = "Okay" }, { Id = "Velociraptor", W = 14, Luck = "Okay" },
			{ Id = "Triceratops", W = 12, Luck = "Good" }, { Id = "Ankylosaurus", W = 11, Luck = "Good" }, { Id = "Therizinosaurus", W = 11, Luck = "Good" },
			{ Id = "TyrannusRex", W = 6, Luck = "Amazing" }, { Id = "AshbornCarnotaurus", W = 5, Luck = "Amazing" },
		},
	},

	-- v180: the more players, the harder. For every player after the first one: x this much more
	-- (how many come: Attack.PerPlayer, Wild.PerPlayer; the boss: PerBoss; the fire: Burn.PerPlayer)
	Team = { Health = 0.22, Bite = 0.08, PerBoss = 0.75, Raid = 0.3 },

	-- Prizes of the gold chests, one gun for every player there
	Guns = {
		{ "LeafbladeMachete", "ThornBow", "Blunderbuss", "BeehiveLauncher" },
		{ "AnchorSmasher", "SharkHarpoon", "GumballBouncer", "LollipopHammer", "SkippingCannon" },
		{ "JellyBeanBlaster", "CandyBomb", "SpringPunch", "DartStorm", "BottleRocket" },
	},
	BossGuns = { "GlacierLance", "BlizzardCannon", "FrostbiteGreatsword", "MoltenCoreRifle" },
	RaidGun = { 0.35, 0.75, 1 }, -- chance that a raid chest holds a gun, by ring (else a better tool or armour)


	-- What you keep (paid into the real save every sunrise)
	Pay = { Coins = 60, PerNight = 35, Raid = 120, Boss = 700, BossDNA = 3 },
}

-- v180: gear on the ground ("Axe:2", "Gun:ThornBow:1", "Kit:Bandage:2") answers here too
setmetatable(Survival.Items, {
	__index = function(_, kind)
		return require(script.Parent.Parent.Modules.RunGear).Def(kind)
	end,
})

return Survival
