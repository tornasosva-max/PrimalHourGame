-- RunClasses (v179): what your class does in a survival run. Everybody starts a run with the same old axe and
-- pickaxe; the class adds a small start kit, one thing you are good at, and a power (C) that works from the first
-- night. The skills you unlocked count as well (Services/ClassService adds both together).
--   Kit    = things you start with (Consumables; Gears = bolts for the whole team)
--   Stats  = perk stats, like the skills of the class (Config.Classes)
--   Tools  = x speed of chopping and mining     Fuel  = x what your wood and amber give the fire
--   Bolts  = x what your scrap gives            Meat  = extra meat when you beat a wild dino
--   Light  = x how fast your flashlight runs out
--   Power  = the power you have when you haven't unlocked and equipped one of your own
--   Lines  = what players read: { picture (skill icon), two or three words }

local RunClasses = {}

RunClasses.List = {
	Ranger = {
		Kit = { Bandage = 1 }, Tools = 1.35, Stats = { SprintSpeed = 0.06 }, Power = "Trailblazer",
		Lines = { { "MeleeDamage", "CHOPS FASTER" }, { "SprintSpeed", "RUNS FASTER" }, { "UltCharge", "POWER: SPEED BOOST" } },
	},
	FieldMedic = {
		Kit = { Bandage = 3 }, Stats = { HealthRegen = 1, ReviveSpeed = 0.5 }, Power = "FieldHospital",
		Lines = { { "ConsumableHeal", "3 BANDAGES" }, { "HealthRegen", "ALWAYS HEALING" }, { "UltCharge", "POWER: HEALING TENT" } },
	},
	Wrangler = {
		Kit = { TripwireSnare = 1 }, Meat = 1, Stats = { Stealth = 0.25 }, Power = "SleepMist",
		Lines = { { "CaptureCredits", "MORE MEAT" }, { "Stealth", "SNEAKY" }, { "UltCharge", "POWER: SLEEPY CLOUD" } },
	},
	PaleoEngineer = {
		Kit = { Gears = 6 }, Bolts = 1.5, Stats = { TurretPower = 0.2 }, Power = "TurretDrop",
		Lines = { { "GadgetCooldown", "6 BOLTS TO START" }, { "AmberYield", "MORE BOLTS" }, { "UltCharge", "POWER: TURRET" } },
	},
	Tracker = {
		Kit = { TripwireSnare = 2 }, Light = 0.6, Stats = { SprintSpeed = 0.08, UnawareDamage = 0.5 }, Power = "Vanish",
		Lines = { { "UnawareDamage", "SNEAK ATTACKS" }, { "ScanRadius", "LIGHT LASTS LONGER" }, { "UltCharge", "POWER: INVISIBLE" } },
	},
	PyroVulcanist = {
		Kit = { Bandage = 1 }, Fuel = 1.5, Stats = { FireDamage = 0.2 }, Power = "Inferno",
		Lines = { { "FireDamage", "FEEDS THE FIRE" }, { "AmberYield", "WOOD GIVES MORE" }, { "UltCharge", "POWER: RING OF FIRE" } },
	},
	ApexHunter = {
		Kit = { Bandage = 1 }, Stats = { MeleeDamage = 0.25, MaxHealth = 0.15 }, Power = "Fortitude",
		Lines = { { "MeleeDamage", "HITS HARDER" }, { "MaxHealth", "MORE HEALTH" }, { "UltCharge", "POWER: IRON SKIN" } },
	},
	Chronoshifter = {
		Kit = { MedSyringe = 1 }, Stats = { SprintSpeed = 0.08, StaminaRegen = 0.4, UltCharge = 0.4 }, Power = "TimeStop",
		Lines = { { "SprintSpeed", "RUNS FASTER" }, { "StaminaRegen", "NEVER TIRED" }, { "UltCharge", "POWER: SLOW TIME" } },
	},
	Beastmaster = {
		Kit = { Bandage = 1 }, Stats = { PetDamage = 0.2 }, Power = "AlphaRoar",
		Lines = { { "PetDamage", "RAPTOR BUDDY" }, { "MaxHealth", "NEVER ALONE" }, { "UltCharge", "POWER: GIANT BUDDY" } },
	},
}

-- The companion of a Beastmaster in a run
RunClasses.Pet = { Species = "Deinonychus", Size = 2.9, CalfAtLevel = 20, CalfSpecies = "Styracosaurus", CalfSize = 3.2, BaseDamage = 4, DamagePerLevel = 0.2 }

-- The powers with numbers that are fair against run enemies (they have about 40 to 330 health)
RunClasses.Params = {
	Trailblazer = { Duration = 12, Radius = 60, Speed = 1.3 },
	SecondWind = { Duration = 45 },
	FieldHospital = { Duration = 15, Radius = 14, Heal = 6 },
	AdrenalSurge = { Duration = 10, Radius = 60, Speed = 1.25, Heal = 30 },
	Stampede = { Count = 4, Damage = 45, Length = 120, Species = "Ouranosaurus" },
	SleepMist = { Radius = 22, Amount = 80, Sleep = 9 },
	PackLeader = { Species = "Deinonychus", Count = 2, Duration = 25, Damage = 6 },
	PackCall = { Species = "Deinonychus", Count = 2, Duration = 22, Damage = 6 },
	Lockdown = { Radius = 12, Duration = 7, Damage = 20 },
	TurretDrop = { Count = 1, Duration = 28, FireRate = 3, Overclock = 0.6 },
	Barrier = { Width = 34, Duration = 12 },
	PredatorsEye = { Radius = 200, Duration = 10 },
	SnareField = { Count = 4, Radius = 8 },
	Eruption = { Count = 6, Radius = 8, Damage = 32 },
	Inferno = { Radius = 15, Duration = 8, Dps = 16 },
	AshCloud = { Radius = 18, Duration = 10, Dps = 10 },
	TimeStop = { Radius = 45, Duration = 7, Factor = 0.2 },
	AlphaRoar = { Duration = 15, Scale = 1.4, Damage = 2.5 },
}
RunClasses.Reach = 14 -- how far in front of you a power lands (studs)

RunClasses.Charge = {
	Start = 0.5, -- how full the power is when a run starts
	Seconds = 150, -- full by itself after this long
	PerDamage = 0.0022, MaxHit = 0.06, PerKill = 0.07,
}

-- class experience for the real save, every sunrise (your class ranks up from runs too)
RunClasses.XP = { Dawn = 90, PerNight = 22, Kill = 6, KillMax = 40 }

-- the power this player has in a run: their own, or the one of the class
function RunClasses.PowerOf(classId: string, own: string?): string?
	local def = RunClasses.List[classId]
	return own or (def and def.Power)
end

return RunClasses
