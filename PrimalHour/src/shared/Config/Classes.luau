-- Classes and branching skill trees.
-- Each class: 3 branches. Each branch: 3 perk nodes (ranks 1–3) + 1 Ultimate (rank 1).
-- Node 2 needs 3 points in the branch, node 3 needs 6, the Ultimate needs 9 — so an
-- Ultimate costs 10 points and players must specialise. One Ultimate is equipped (F).
--
-- Perk stats (summed across ranks, read by ClassService.GetStat):
--   WeaponDamage, RangedDamage, MeleeDamage, WeakPointDamage, ScopedDamage, FireDamage,
--   ApexDamage, UnawareDamage, PetDamage, SedationPower, KillCredits, CaptureCredits, XPGain,
--   AmberYield, MaxHealth, HealthRegen (hp/s), DamageReduction, SprintSpeed, MaxStamina,
--   StaminaRegen, ReviveSpeed, BleedOutTime (s), GadgetCooldown (reduction), ScanRadius,
--   Stealth (less detection), ConsumableHeal, TurretPower, UltCharge (faster charge)
-- Flags (any rank > 0): LavaImmune, Tame, HealOnKill

local function node(id, name, stat, perRank, desc, flag)
	return { Id = id, Name = name, Stat = stat, PerRank = perRank, MaxRank = 3, Description = desc, Flag = flag }
end

local function ult(id, name, effect, cooldown, desc, params)
	return { Id = id, Name = name, Effect = effect, Cooldown = cooldown, MaxRank = 1, Ultimate = true, Description = desc, Params = params or {} }
end

local Classes = {
	Ranger = {
		Name = "Ranger", Tier = "Starter", Cost = 0, Icon = "R",
		Description = "Balanced all-rounder.",
		Branches = {
			{ Name = "Marksman", Nodes = {
				node("SteadyBreath", "Steady Breath", "ScopedDamage", 0.05, "+5/10/15% damage with long-range weapons (Thorn Bow, Glacier Lance, Aurora Beam)."),
				node("Bullseye", "Bullseye", "WeakPointDamage", 0.06, "+6/12/18% weak-point damage."),
				node("BountyHunter", "Bounty Hunter", "KillCredits", 0.05, "+5/10/15% Credits from kills."),
				ult("EagleEye", "Eagle Eye", "WeakSight", 90, "Highlights weak points on every dino in view for 10 s; weak-point hits deal +30%.", { Duration = 10, Bonus = 0.3 }),
			} },
			{ Name = "Survivor", Nodes = {
				node("ThickSkin", "Thick Skin", "MaxHealth", 0.06, "+6/12/18% max health."),
				node("FieldDressing", "Field Dressing", "HealthRegen", 0.5, "Regenerate +0.5/1/1.5 HP per second."),
				node("Stubborn", "Stubborn", "BleedOutTime", 5, "+5/10/15 s before bleeding out while downed."),
				ult("SecondWind", "Second Wind", "SecondWind", 240, "For 60 s, getting downed instantly revives you at 50% health.", { Duration = 60 }),
			} },
			{ Name = "Pathfinder", Nodes = {
				node("LongStride", "Long Stride", "SprintSpeed", 0.04, "+4/8/12% sprint speed."),
				node("Lungs", "Iron Lungs", "MaxStamina", 0.1, "+10/20/30% stamina."),
				node("Cartographer", "Cartographer", "XPGain", 0.05, "+5/10/15% class XP."),
				ult("Trailblazer", "Trailblazer", "TeamHaste", 75, "You and squadmates within 60 studs sprint 35% faster with endless stamina for 12 s.", { Duration = 12, Radius = 60, Speed = 1.35 }),
			} },
		},
	},

	FieldMedic = {
		Name = "Field Medic", Tier = "Specialist", Cost = 2500, Icon = "M",
		Description = "Healing drone, fast revives, stim gun.",
		Branches = {
			{ Name = "Drone Ops", Nodes = {
				node("MedDrone", "Med Drone", "HealthRegen", 0.8, "A drone heals you +0.8/1.6/2.4 HP per second."),
				node("Triage", "Triage", "ConsumableHeal", 0.15, "Bandages and Med-Syringes heal +15/30/45%."),
				node("DroneUplink", "Drone Uplink", "UltCharge", 0.1, "Ultimate charges 10/20/30% faster."),
				ult("FieldHospital", "Field Hospital", "HealZone", 120, "Deploy a heal tent: 12 HP/s to everyone inside for 20 s.", { Duration = 20, Radius = 16, Heal = 12 }),
			} },
			{ Name = "Combat Medic", Nodes = {
				node("StimRounds", "Stim Rounds", "RangedDamage", 0.04, "+4/8/12% ranged damage."),
				node("Medkit", "Combat Medkit", "MaxHealth", 0.06, "+6/12/18% max health."),
				node("Adrenal", "Adrenal Gland", "StaminaRegen", 0.15, "+15/30/45% stamina regeneration."),
				ult("AdrenalSurge", "Adrenal Surge", "TeamHaste", 90, "Squad within 60 studs heals 40 HP and sprints 30% faster for 10 s.", { Duration = 10, Radius = 60, Speed = 1.3, Heal = 40 }),
			} },
			{ Name = "Trauma Care", Nodes = {
				node("QuickHands", "Quick Hands", "ReviveSpeed", 0.15, "Revive teammates 15/30/45% faster."),
				node("Clotting", "Clotting Agent", "BleedOutTime", 6, "+6/12/18 s bleed-out time."),
				node("Shielding", "Trauma Plates", "DamageReduction", 0.04, "Take 4/8/12% less damage."),
				ult("Lazarus", "Lazarus", "MassRevive", 180, "Instantly revives every downed Ranger within 45 studs at 60% health.", { Radius = 45 }),
			} },
		},
	},

	Wrangler = {
		Name = "Wrangler", Tier = "Specialist", Cost = 5000, Icon = "W",
		Description = "Sings dinos to sleep with the Lullaby Conch and captures them. Tames sleeping small dinos as temporary pets.",
		Branches = {
			{ Name = "Herd Master", Nodes = {
				node("CalmVoice", "Calm Voice", "Stealth", 0.08, "Herbivores and territorials notice you 8/16/24% later."),
				node("Rancher", "Rancher", "CaptureCredits", 0.08, "+8/16/24% Credits from captures."),
				node("HerdSense", "Herd Sense", "ScanRadius", 0.15, "+15/30/45% Motion Scanner radius."),
				ult("Stampede", "Stampede", "Stampede", 150, "Call a Parasaurolophus herd that tramples through dinos ahead of you.", { Count = 5, Damage = 150, Length = 120 }),
			} },
			{ Name = "Tranquilist", Nodes = {
				node("HeavyDose", "Heavy Dose", "SedationPower", 0.12, "+12/24/36% sleepiness from every Lullaby Conch song."),
				node("FastHands", "Fast Hands", "ScopedDamage", 0.05, "+5/10/15% damage with long-range weapons."),
				node("DeepSleep", "Dream Catcher", "CaptureCredits", 0.06, "+6/12/18% Credits from captures."),
				ult("SleepMist", "Sleep Mist", "SedationBurst", 120, "A sleepy cloud: dinos within 25 studs get +80 sleepiness (almost asleep!).", { Radius = 25, Amount = 80 }),
			} },
			{ Name = "Tamer", Nodes = {
				node("Tame", "Tame", "PetDamage", 0.1, "Capturing a small dino also tames it as a pet for 3 minutes. Pets +10/20/30% damage.", "Tame"),
				node("Bond", "Bond", "MaxHealth", 0.05, "+5/10/15% max health."),
				node("PackTactics", "Pack Tactics", "PetDamage", 0.15, "Pets deal +15/30/45% more damage."),
				ult("PackLeader", "Pack Leader", "SummonPack", 120, "Two Velociraptors fight at your side for 30 s. Using it again refreshes the pack (max 2).", { Species = "Velociraptor", Count = 2, Duration = 30 }),
			} },
		},
	},

	PaleoEngineer = {
		Name = "Paleo-Engineer", Tier = "Specialist", Cost = 8000, Icon = "E",
		Description = "Turrets, electric fences and gadgets.",
		Branches = {
			{ Name = "Fortify", Nodes = {
				node("HighVoltage", "High Voltage", "TurretPower", 0.15, "Turrets and fence posts deal +15/30/45% damage."),
				node("Insulated", "Insulated", "DamageReduction", 0.04, "Take 4/8/12% less damage."),
				node("Tinkerer", "Tinkerer", "GadgetCooldown", 0.08, "Gadget cooldowns 8/16/24% shorter."),
				ult("Lockdown", "Lockdown", "Lockdown", 120, "A ring of fence posts traps every dino inside for 8 s and shocks them.", { Radius = 12, Duration = 8, Damage = 60 }),
			} },
			{ Name = "Turreteer", Nodes = {
				node("Calibrated", "Calibrated Optics", "TurretPower", 0.1, "Turrets +10/20/30% damage."),
				node("Machinist", "Machinist", "RangedDamage", 0.04, "+4/8/12% ranged damage."),
				node("Salvage", "Salvage", "AmberYield", 0.1, "+10/20/30% Amber from deposits."),
				ult("TurretDrop", "Turret Drop", "TurretDrop", 120, "Air-drops two overclocked auto-turrets at your aim point for 45 s.", { Count = 2, Duration = 45 }),
			} },
			{ Name = "Power Grid", Nodes = {
				node("Overcharge", "Overcharge", "UltCharge", 0.1, "Ultimate charges 10/20/30% faster."),
				node("Capacitor", "Capacitor", "MaxStamina", 0.1, "+10/20/30% stamina."),
				node("Grounded", "Grounded", "MaxHealth", 0.05, "+5/10/15% max health."),
				ult("Barrier", "Arc Barrier", "Barrier", 100, "An arc wall in front of you that dinos can't cross for 15 s.", { Width = 40, Duration = 15 }),
			} },
		},
	},

	Tracker = {
		Name = "Tracker", Tier = "Specialist", Cost = 10000, Icon = "T",
		Description = "Stealth, scent and scanner perks; crits on unaware dinos.",
		Branches = {
			{ Name = "Shadow", Nodes = {
				node("LightStep", "Light Step", "Stealth", 0.1, "Dinos detect you 10/20/30% later."),
				node("Ambusher", "Ambusher", "UnawareDamage", 0.15, "+15/30/45% damage to dinos that haven't noticed you."),
				node("Scentless", "Scentless", "GadgetCooldown", 0.1, "Gadget cooldowns 10/20/30% shorter."),
				ult("PredatorsEye", "Predator's Eye", "Wallhack", 100, "See every dino within 300 studs through walls for 8 s.", { Radius = 300, Duration = 8 }),
			} },
			{ Name = "Stalker", Nodes = {
				node("Patience", "Patience", "WeakPointDamage", 0.06, "+6/12/18% weak-point damage."),
				node("Fieldcraft", "Fieldcraft", "ScanRadius", 0.2, "+20/40/60% Motion Scanner radius."),
				node("Hunter", "Trophy Tracker", "KillCredits", 0.05, "+5/10/15% Credits from kills."),
				ult("Vanish", "Vanish", "Vanish", 110, "Dinos lose you completely for 10 s; your first shot from hiding deals double damage.", { Duration = 10 }),
			} },
			{ Name = "Trapper", Nodes = {
				node("Snarecraft", "Snarecraft", "GadgetCooldown", 0.06, "Gadget cooldowns 6/12/18% shorter."),
				node("Pathless", "Pathless", "SprintSpeed", 0.04, "+4/8/12% sprint speed."),
				node("Bait", "Bait Master", "XPGain", 0.05, "+5/10/15% class XP."),
				ult("SnareField", "Snare Field", "SnareField", 100, "Lays 6 tripwire snares in a ring around your aim point.", { Count = 6, Radius = 10 }),
			} },
		},
	},

	PyroVulcanist = {
		Name = "Pyro-Vulcanist", Tier = "Specialist", Cost = 15000, Icon = "P",
		Description = "Fire and magma weapons; immune to lava burns.",
		Branches = {
			{ Name = "Magma", Nodes = {
				node("Heatproof", "Heatproof", "DamageReduction", 0.03, "Immune to lava. Take 3/6/9% less damage.", "LavaImmune"),
				node("Molten", "Molten Rounds", "FireDamage", 0.1, "Fire weapons (Flare, Repeater) +10/20/30% damage."),
				node("Forge", "Forgehand", "AmberYield", 0.1, "+10/20/30% Amber."),
				ult("Eruption", "Eruption", "Bombard", 120, "Calls 8 lava bombs down on your aim point.", { Count = 8, Radius = 9, Damage = 140 }),
			} },
			{ Name = "Flame", Nodes = {
				node("Kindling", "Kindling", "FireDamage", 0.08, "Fire weapons +8/16/24% damage."),
				node("Firewalker", "Firewalker", "SprintSpeed", 0.04, "+4/8/12% sprint speed."),
				node("Cauterize", "Cauterize", "HealthRegen", 0.5, "+0.5/1/1.5 HP per second."),
				ult("Inferno", "Inferno", "Inferno", 100, "A ring of fire around you burns every dino within 18 studs for 8 s.", { Radius = 18, Duration = 8, Dps = 40 }),
			} },
			{ Name = "Ash", Nodes = {
				node("Smokescreen", "Smokescreen", "Stealth", 0.08, "Dinos detect you 8/16/24% later."),
				node("Cinders", "Cinders", "RangedDamage", 0.04, "+4/8/12% ranged damage."),
				node("Ashborn", "Ashborn", "MaxHealth", 0.05, "+5/10/15% max health."),
				ult("AshCloud", "Ash Cloud", "AshCloud", 110, "A choking ash cloud: dinos inside burn and can't see you for 10 s.", { Radius = 20, Duration = 10, Dps = 20 }),
			} },
		},
	},

	ApexHunter = {
		Name = "Apex Hunter", Tier = "Elite", Cost = 40000, FossilCost = 60, Icon = "A",
		Description = "Big-game weapons and huge damage to Apex dinos.",
		Branches = {
			{ Name = "Trophy", Nodes = {
				node("BigGame", "Big Game", "ApexDamage", 0.1, "+10/20/30% damage to Apex dinos."),
				node("HeavyCaliber", "Heavy Caliber", "ScopedDamage", 0.08, "+8/16/24% damage with long-range weapons."),
				node("Taxidermist", "Taxidermist", "KillCredits", 0.08, "+8/16/24% Credits from kills."),
				ult("TrophyShot", "Trophy Shot", "TrophyShot", 120, "Your next shot within 15 s deals triple weak-point damage.", { Duration = 15, Multiplier = 3 }),
			} },
			{ Name = "Prey Mark", Nodes = {
				node("Anatomy", "Anatomy", "WeakPointDamage", 0.08, "+8/16/24% weak-point damage."),
				node("Persistence", "Persistence", "MaxStamina", 0.1, "+10/20/30% stamina."),
				node("Spoils", "Spoils", "AmberYield", 0.1, "+10/20/30% Amber."),
				ult("MarkPrey", "Mark the Beast", "MarkPrey", 100, "Marks the biggest dino in view: it takes +40% damage from everyone for 15 s.", { Duration = 15, Bonus = 0.4 }),
			} },
			{ Name = "Grit", Nodes = {
				node("Scarred", "Scarred", "MaxHealth", 0.08, "+8/16/24% max health."),
				node("Unshaken", "Unshaken", "DamageReduction", 0.05, "Take 5/10/15% less damage."),
				node("LastStand", "Last Stand", "BleedOutTime", 6, "+6/12/18 s bleed-out time."),
				ult("Fortitude", "Fortitude", "Fortitude", 90, "Take 60% less damage for 10 s.", { Duration = 10, Reduction = 0.6 }),
			} },
		},
	},

	Chronoshifter = {
		Name = "Chronoshifter", Tier = "Elite", Cost = 55000, FossilCost = 80, Icon = "C",
		Description = "Time powers: blink dash and slow fields.",
		Branches = {
			{ Name = "Rewind", Nodes = {
				node("Echo", "Echo", "HealthRegen", 0.8, "+0.8/1.6/2.4 HP per second."),
				node("Loop", "Loop", "UltCharge", 0.12, "Ultimate charges 12/24/36% faster."),
				node("Paradox", "Paradox", "DamageReduction", 0.04, "Take 4/8/12% less damage."),
				ult("Rewind", "Rewind", "Rewind", 180, "You and squadmates within 80 studs snap back 5 s in health and position.", { Radius = 80, Seconds = 5 }),
			} },
			{ Name = "Stasis", Nodes = {
				node("Dilation", "Dilation", "RangedDamage", 0.05, "+5/10/15% ranged damage."),
				node("Entropy", "Entropy", "WeakPointDamage", 0.06, "+6/12/18% weak-point damage."),
				node("Inertia", "Inertia", "SedationPower", 0.1, "+10/20/30% sedation."),
				ult("TimeStop", "Time Stop", "TimeStop", 120, "Every dino within 60 studs moves at 15% speed for 6 s.", { Radius = 60, Duration = 6, Factor = 0.15 }),
			} },
			{ Name = "Flux", Nodes = {
				node("Phase", "Phase Step", "SprintSpeed", 0.05, "+5/10/15% sprint speed."),
				node("Afterimage", "Afterimage", "Stealth", 0.08, "Dinos detect you 8/16/24% later."),
				node("Tempo", "Tempo", "XPGain", 0.06, "+6/12/18% class XP."),
				ult("TimeHaste", "Overclock", "TimeHaste", 100, "Move 40% faster and deal 30% more damage for 10 s.", { Duration = 10, Speed = 1.4, Damage = 0.3 }),
			} },
		},
	},

	Beastmaster = {
		Name = "Beastmaster", Tier = "Elite", Cost = 70000, FossilCost = 100, Icon = "B",
		Description = "A permanent dino companion that levels with you (raptor, then a Triceratops calf at level 20).",
		Pet = { Species = "Velociraptor", Size = 3.5, CalfAtLevel = 20, CalfSpecies = "Triceratops", CalfSize = 7, BaseDamage = 10, DamagePerLevel = 1.5 },
		Branches = {
			{ Name = "Alpha", Nodes = {
				node("Fangs", "Sharpened Fangs", "PetDamage", 0.12, "Your pet deals +12/24/36% damage."),
				node("Command", "Command", "UltCharge", 0.1, "Ultimate charges 10/20/30% faster."),
				node("Dominance", "Dominance", "KillCredits", 0.05, "+5/10/15% Credits from kills."),
				ult("AlphaRoar", "Alpha Roar", "AlphaRoar", 150, "Your pet grows huge and deals triple damage for 15 s.", { Duration = 15, Scale = 2.5, Damage = 3 }),
			} },
			{ Name = "Pack", Nodes = {
				node("PackHunter", "Pack Hunter", "PetDamage", 0.1, "Your pets deal +10/20/30% damage."),
				node("Kinship", "Kinship", "MaxHealth", 0.06, "+6/12/18% max health."),
				node("Herding", "Herding", "CaptureCredits", 0.08, "+8/16/24% Credits from captures."),
				ult("PackCall", "Pack Call", "SummonPack", 120, "Two more raptors join your pet for 25 s. Using it again refreshes the pack (max 2).", { Species = "Velociraptor", Count = 2, Duration = 25 }),
			} },
			{ Name = "Feral", Nodes = {
				node("Wildblood", "Wildblood", "MeleeDamage", 0.08, "+8/16/24% melee damage."),
				node("Instinct", "Instinct", "HealthRegen", 0.6, "+0.6/1.2/1.8 HP per second.", "HealOnKill"),
				node("Savage", "Savage", "WeaponDamage", 0.04, "+4/8/12% damage with all weapons."),
				ult("FeralLink", "Feral Link", "FeralLink", 100, "For 15 s you deal +50% damage and your pet's hits heal you.", { Duration = 15, Damage = 0.5 }),
			} },
		},
	},
}

local Progression = {
	MaxLevel = 40,
	SkillPointsPerLevel = 1,
	BranchGates = { 0, 3, 6, 9 }, -- points needed in the branch to unlock node 1..4
	RespecCost = 2500,
	-- The Ultimate meter fills mostly from fighting dinos: every point of damage you deal to a dino
	-- and every kill. A slow trickle keeps it moving between fights.
	UltChargeTime = 240, -- seconds to fill from 0 by the trickle alone
	UltChargePerKill = 0.1,
	-- Kill streaks (v97): kills less than StreakWindow seconds apart chain into DOUBLE / TRIPLE /
	-- MEGA ... KILL. Every step of the chain adds StreakUltBonus x (streak - 1) extra charge (capped).
	StreakWindow = 4.5,
	StreakUltBonus = 0.04,
	StreakUltBonusMax = 0.16,
	UltChargePerDamage = 0.0007, -- ~1400 damage fills it
	UltChargeMaxHit = 0.08, -- one hit adds at most this much
	XPForLevel = function(level: number): number
		return math.floor(250 * level ^ 1.35)
	end,
}

-- v142 class picker: a short tagline, the class colour (picker stand, cards) and three kid-simple perk
-- lines { icon stat, title, small line } that sum up what the class does. Gear is in Modules.ClassGear.
local Showcase = {
	Ranger = { Tagline = "READY FOR ANYTHING", Blurb = "A bit of everything. Great to start with.", Color = Color3.fromRGB(85, 175, 80), Perks = {
		{ "ScopedDamage", "SHARP SHOOTER", "long-range weapons hit harder" },
		{ "MaxHealth", "TOUGH", "more health, slow healing" },
		{ "SprintSpeed", "QUICK FEET", "sprint faster for longer" },
	} },
	FieldMedic = { Tagline = "KEEPS THE SQUAD ALIVE", Blurb = "Heals you and picks friends back up.", Color = Color3.fromRGB(230, 70, 75), Perks = {
		{ "HealthRegen", "HEALING DRONE", "heals you all the time" },
		{ "ReviveSpeed", "FAST REVIVES", "pick friends up quicker" },
		{ "ConsumableHeal", "BIG BANDAGES", "heal items heal more" },
	} },
	Wrangler = { Tagline = "TAMES THE WILD", Blurb = "Puts dinos to sleep and tames them.", Color = Color3.fromRGB(205, 140, 70), Perks = {
		{ "SedationPower", "SLEEPY SONGS", "dinos fall asleep faster" },
		{ "PetDamage", "TAME RAPTORS", "sleepy dinos become pets" },
		{ "CaptureCredits", "CAPTURE CASH", "more Credits for captures" },
	} },
	PaleoEngineer = { Tagline = "BUILDS AND BLASTS", Blurb = "Turrets, electric fences and gadgets.", Color = Color3.fromRGB(65, 140, 235), Perks = {
		{ "TurretPower", "TURRET POWER", "turrets hit harder" },
		{ "GadgetCooldown", "QUICK GADGETS", "gadgets recharge faster" },
		{ "AmberYield", "MORE AMBER", "more Amber from deposits" },
	} },
	Tracker = { Tagline = "STRIKES FROM THE SHADOWS", Blurb = "Sneaks up and hits dinos hard.", Color = Color3.fromRGB(35, 165, 150), Perks = {
		{ "Stealth", "SNEAKY", "dinos spot you later" },
		{ "UnawareDamage", "AMBUSH", "big hits on unseen dinos" },
		{ "ScanRadius", "SHARP SENSES", "bigger scanner range" },
	} },
	PyroVulcanist = { Tagline = "PLAYS WITH FIRE", Blurb = "Fire weapons, and lava can't hurt you.", Color = Color3.fromRGB(250, 115, 30), Perks = {
		{ "FireDamage", "HOTTER FIRE", "fire weapons hit harder" },
		{ "DamageReduction", "LAVA PROOF", "walk on lava, no burns" },
		{ "AmberYield", "MORE AMBER", "more Amber" },
	} },
	ApexHunter = { Tagline = "HUNTS THE BIGGEST", Blurb = "Huge damage to the biggest dinos.", Color = Color3.fromRGB(240, 185, 45), Perks = {
		{ "ApexDamage", "BIG DINO HUNTER", "huge damage to Apex dinos" },
		{ "WeakPointDamage", "WEAK SPOTS", "weak spots take more" },
		{ "DamageReduction", "TOUGH", "take less damage" },
	} },
	Chronoshifter = { Tagline = "BENDS TIME", Blurb = "Time powers: dash fast and slow time.", Color = Color3.fromRGB(150, 95, 235), Perks = {
		{ "HealthRegen", "FAST HEALING", "rewind your health" },
		{ "SprintSpeed", "TIME DASH", "move faster" },
		{ "UltCharge", "QUICK ULTIMATES", "ultimates charge faster" },
	} },
	Beastmaster = { Tagline = "NEVER HUNTS ALONE", Blurb = "A raptor buddy fights by your side.", Color = Color3.fromRGB(215, 80, 150), Perks = {
		{ "PetDamage", "RAPTOR BUDDY", "a pet raptor fights too" },
		{ "MaxHealth", "MORE HEALTH", "more health" },
		{ "MeleeDamage", "STRONG MELEE", "melee hits harder" },
	} },
}

-- v166 what kids read (SkillsApp): one short line per skill, made from what it raises. The long
-- Descriptions above are notes for us. Unit "s" = seconds, "HP" = health, everything else is a %.
local SAY = {
	WeaponDamage = "All weapons hit harder", RangedDamage = "Guns hit harder", MeleeDamage = "Melee hits harder",
	WeakPointDamage = "Weak spots hurt more", ScopedDamage = "Long shots hit harder", FireDamage = "Fire hits harder",
	ApexDamage = "Giant dinos take more damage", UnawareDamage = "Sneaky hits hurt more", PetDamage = "Pets hit harder",
	SedationPower = "Dinos fall asleep faster", KillCredits = "More coins from dinos", CaptureCredits = "More coins for catching",
	XPGain = "Your class ranks up faster", AmberYield = "More amber", MaxHealth = "More health", HealthRegen = "Heal by yourself",
	DamageReduction = "Dinos hurt you less", SprintSpeed = "Run faster", MaxStamina = "Run for longer", StaminaRegen = "Catch your breath faster",
	ReviveSpeed = "Pick friends up faster", BleedOutTime = "More time for friends to save you", GadgetCooldown = "Gadgets are ready sooner",
	ScanRadius = "Your scanner sees farther", Stealth = "Dinos notice you later", ConsumableHeal = "Bandages heal more",
	TurretPower = "Turrets hit harder", UltCharge = "Your Ultimate fills up faster",
}
local FLAG_SAY = { LavaImmune = "Lava can't burn you!", Tame = "Catch small dinos as pets!", HealOnKill = "Beating dinos heals you" }
local ULT_SAY = {
	EagleEye = "See every weak spot!", SecondWind = "Get back up by yourself!", Trailblazer = "Your team runs super fast!",
	FieldHospital = "Drop a healing tent!", AdrenalSurge = "Heal and speed up your team!", Lazarus = "Pick up all your friends at once!",
	Stampede = "A dino herd tramples everything!", SleepMist = "A sleepy cloud for dinos!", PackLeader = "2 raptors fight for you!",
	Lockdown = "Trap dinos in a shock ring!", TurretDrop = "2 turrets drop from the sky!", Barrier = "A wall dinos can't pass!",
	PredatorsEye = "See dinos through walls!", Vanish = "Dinos can't see you!", SnareField = "Drop 6 dino traps!",
	Eruption = "Rain down lava bombs!", Inferno = "A ring of fire around you!", AshCloud = "A burning cloud blinds dinos!",
	TrophyShot = "Your next shot is HUGE!", MarkPrey = "The biggest dino takes more damage!", Fortitude = "Almost nothing can hurt you!",
	Rewind = "Go back 5 seconds in time!", TimeStop = "All dinos go slow-motion!", TimeHaste = "Super fast and super strong!",
	AlphaRoar = "Your pet turns GIANT!", PackCall = "2 more raptors join you!", FeralLink = "Hit harder, and your pet heals you!",
}
-- "+10%", "+5 s", "+1.5 HP" for a skill at that rank
local function amount(nd: any, rank: number): string
	local v = nd.PerRank * rank
	if nd.Stat == "BleedOutTime" then
		return `+{v} s`
	elseif nd.Stat == "HealthRegen" then
		return `+{math.floor(v * 10 + 0.5) / 10} HP`
	end
	return `+{math.floor(v * 100 + 0.5)}%`
end

-- Lookup: node id -> { Class, BranchIndex, NodeIndex, Node }
local NodeIndex = {}
for classId, class in Classes do
	class.Id = classId
	local show = Showcase[classId] or {}
	class.Tagline = show.Tagline or string.upper(class.Description)
	class.Color = show.Color or Color3.fromRGB(230, 175, 30)
	class.Perks = show.Perks or {}
	class.Blurb = show.Blurb or class.Description
	for b, branch in class.Branches do
		for n, nd in branch.Nodes do
			nd.Say = if nd.Ultimate then ULT_SAY[nd.Id] or nd.Name else FLAG_SAY[nd.Flag or ""] or SAY[nd.Stat] or nd.Name
			NodeIndex[classId .. "." .. nd.Id] = { Class = classId, Branch = b, Index = n, Node = nd }
		end
	end
end

return {
	List = Classes,
	Progression = Progression,
	NodeIndex = NodeIndex,
	Amount = amount,
	Default = "Ranger",
	Order = { "Ranger", "FieldMedic", "Wrangler", "PaleoEngineer", "Tracker", "PyroVulcanist", "ApexHunter", "Chronoshifter", "Beastmaster" },
}
