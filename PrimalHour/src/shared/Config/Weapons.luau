-- Weapon catalogue. Costs are in Credits; Blueprint = the weapon id a Field Log unlocks.
-- Mode decides how WeaponService fires it:
--   Melee      overlap box in front of the player
--   Hitscan    instant ray (Pellets > 1 = shotgun spread)
--   Projectile simulated shot (Speed studs/s, Gravity studs/s^2)
--   Cone       area cone in front
-- Effects (handled by DamageService/WeaponService): Burn, Bleed, Poison, Sedate, Stagger, Knockback,
-- Tether, Root, Slow, Chill, SlowField, Encase, Stun, Light, Patch, CutVines, Blast, Echo.
--
-- v143 BIOME ARSENAL: the shop weapons are sorted by biome. Every biome you open (Levels.Biomes) sells
-- its own themed weapons, each with its own trick (Trick = the special mechanic WeaponPowers runs on the
-- server and WeaponFx draws on the client), its own look, shot effect and sound. Later biomes = stronger.
--   Biome      the biome it belongs to (Levels.BiomeOrder); the shop sorts and colours by it
--   Trick      WeaponPowers mechanic id (Pop, LeafWave, Bow, Hive, Blunder, Lullaby, Skipper, Anchor,
--              Ricochet, Flavors, Sticky, Lolly, SpinUp, Homing, Walker, Spring, Pierce, Blizzard, Beam,
--              Frost, Molten, Flame, Fissure, Meteor)
--   Anim       melee combo set (MeleeAnim): Blade (3 hits), Heavy (2 hits, two hands), Punch (3 hits)
--   Trail      colour of melee swing trails / projectile trails
-- Old shop weapons (v1-v142) were replaced; Renamed maps them to the new ones (DataService migrates saves).

local Weapons = {
	-- JUNGLE (Fernwood, Level 1+): wood, leaves and bugs -------------------------------------------------
	BambooPopper = {
		Name = "Bamboo Popper", Category = "Ranged", Mode = "Hitscan", Rarity = "Common", Cost = 0, Starter = true, Short = "BMB",
		Biome = "Fernwood", Trick = "Pop", Hold = "Pistol",
		Role = "Spits hard jungle seeds. Every 5th shot is a GIANT seed that pops and hits every dino around it.",
		Stats = { Damage = 13, FireRate = 3.6, Magazine = 15, Reload = 1.3, Range = 240, Spread = 0.6, Recoil = 1.1, PopEvery = 5, PopDamage = 28, PopRadius = 7 },
		TierV = "Overgrowth: the giant seed sprouts a thorn patch that slows dinos.",
	},
	LeafbladeMachete = {
		Name = "Leafblade Machete", Category = "Melee", Mode = "Melee", Rarity = "Common", Cost = 150, Short = "LFB",
		Biome = "Fernwood", Trick = "LeafWave", Anim = "Blade", Trail = Color3.fromRGB(120, 230, 90),
		Role = "Fast slashes that cut vines. Every 3rd slash throws a spinning LEAF WAVE that cuts through every dino in a line.",
		Stats = { Damage = 16, SwingTime = 0.35, Range = 7, WaveDamage = 22, WaveRange = 34, WaveWidth = 7 },
		Effects = { "CutVines" },
		TierV = "Razor Leaves: leaf waves make dinos bleed.",
	},
	ThornBow = {
		Name = "Thorn Bow", Category = "Ranged", Mode = "Projectile", Rarity = "Common", Cost = 900, Short = "BOW",
		Biome = "Fernwood", Trick = "Bow", Hold = "Rifle",
		Role = "HOLD to pull the string, LET GO to shoot. A full pull hits 3x harder and the arrow flies through up to 3 dinos.",
		Stats = { Damage = 24, FullDamage = 75, ChargeTime = 0.9, FireRate = 1.6, Magazine = 12, Reload = 1.6, Range = 260, Speed = 280, Gravity = 22, Pierce = 3, Recoil = 2, WeakPointMultiplier = 2.25 },
		TierV = "Thorn Volley: full-pull shots fire 3 arrows at once.",
	},
	BeehiveLauncher = {
		Name = "Beehive Launcher", Category = "Ranged", Mode = "Projectile", Rarity = "Common", Cost = 1800, Blueprint = "BeehiveLauncher", Short = "HIV",
		Biome = "Fernwood", Trick = "Hive", Hold = "Rifle",
		Role = "Lobs a beehive. It bursts into ANGRY BEES that chase the nearest dinos, sting them and poison them.",
		Stats = { Damage = 20, FireRate = 0.9, Magazine = 3, Reload = 2.2, Range = 130, Speed = 105, Gravity = 70, Bees = 5, BeeDamage = 10, BeeRange = 28, PoisonDps = 5, PoisonTime = 4, Recoil = 3 },
		TierV = "Queen Bee: every hive lets out 3 extra bees.",
	},

	-- SHIPWRECK BAY (Riverbend, Level 3+): pirate wood, brass and sea -----------------------------------
	Blunderbuss = {
		Name = "Pirate Blunderbuss", Category = "Ranged", Mode = "Hitscan", Rarity = "Uncommon", Cost = 2500, Short = "BLN",
		Biome = "Riverbend", Trick = "Blunder", Hold = "Rifle",
		Role = "A huge BOOM of scrap that knocks dinos flying. The kick throws YOU back too: shoot the ground to rocket-jump!",
		Stats = { Damage = 8, Pellets = 10, Spread = 7.5, FireRate = 1.1, Magazine = 4, Reload = 2.4, Range = 46, Knockback = 45, SelfKnockback = 62, Recoil = 7 },
		Effects = { "Knockback" },
		TierV = "Powder Keg: point-blank blasts set dinos on fire.",
	},
	LullabyConch = {
		Name = "Lullaby Conch", Category = "Ranged", Mode = "Cone", Rarity = "Uncommon", Cost = 3500, Short = "CNC",
		Biome = "Riverbend", Trick = "Lullaby", Hold = "Pistol",
		Role = "Blows a sleepy sea song at the dino you aim at. Hurt it first: worn-out dinos fall asleep much faster. A dino that falls ASLEEP can be captured for 1.5x pay!",
		Stats = { Damage = 6, Sedation = 17, ConeAngle = 34, FireRate = 1.4, Magazine = 6, Reload = 2.4, Range = 46, Slow = 0.7, Recoil = 1 },
		Effects = { "Sedate" },
		TierV = "Deep Sleep: sleeping dinos stay asleep 50% longer.",
	},
	AnchorSmasher = {
		Name = "Anchor Smasher", Category = "Melee", Mode = "Melee", Rarity = "Uncommon", Cost = 4500, Short = "ANC",
		Biome = "Riverbend", Trick = "Anchor", Anim = "Heavy", Trail = Color3.fromRGB(120, 210, 230), MeleeWidth = 12,
		Role = "A ship's anchor on a chain. Big smashes knock dinos back, and the 2nd hit SPINS all the way round, hitting everything near you.",
		Stats = { Damage = 36, SwingTime = 0.8, Range = 9, Knockback = 45, Stagger = 1, SpinRadius = 12 },
		Effects = { "Knockback", "Stagger" },
		TierV = "Undertow: the spin pulls dinos in before smashing them away.",
	},
	SkippingCannon = {
		Name = "Skipping Cannon", Category = "Ranged", Mode = "Projectile", Rarity = "Uncommon", Cost = 5500, Blueprint = "SkippingCannon", Short = "SKP",
		Biome = "Riverbend", Trick = "Skipper", Hold = "Rifle",
		Role = "A hand cannon. The cannonball SKIPS along the ground like a stone on water and blows up on every bounce.",
		Stats = { Damage = 45, BlastDamage = 32, BlastRadius = 8, Bounces = 3, FireRate = 0.7, Magazine = 3, Reload = 2.6, Range = 170, Speed = 120, Gravity = 60, Recoil = 6 },
		TierV = "Broadside: one more bounce, and every boom is bigger.",
	},
	SharkHarpoon = {
		Name = "Shark Harpoon", Category = "Ranged", Mode = "Projectile", Rarity = "Uncommon", Cost = 6500, Short = "SHK",
		Biome = "Riverbend", Trick = "Tether", Hold = "Rifle", Alt = "REEL",
		Role = "Fires a toothy harpoon on a rope. Hold [Q] to REEL small dinos in, or zip yourself to walls and cliffs.",
		Stats = { Damage = 42, FireRate = 0.8, Magazine = 1, Reload = 1.5, Range = 100, Speed = 240, Gravity = 18, ReelSpeed = 48, BleedDps = 6, BleedTime = 3, Recoil = 4 },
		Effects = { "Tether", "Bleed" },
		TierV = "Anchor Line: hooked dinos can't move for 4 s.",
	},

	-- CANDY LAND (TarPits, Level 6+): sugar, jelly and gumballs ------------------------------------------
	GumballBouncer = {
		Name = "Gumball Bouncer", Category = "Ranged", Mode = "Hitscan", Rarity = "Rare", Cost = 8000, Short = "GUM",
		Biome = "TarPits", Trick = "Ricochet", Hold = "Pistol",
		Role = "Shoots super-bouncy gumballs. Each one BOUNCES off the dino it hits into up to 3 more dinos.",
		Stats = { Damage = 30, FireRate = 2.4, Magazine = 12, Reload = 1.9, Range = 220, Spread = 0.5, Recoil = 2, Ricochet = 3, RicochetRange = 24, Falloff = 0.8 },
		TierV = "Jawbreaker: bounces don't get weaker.",
	},
	LollipopHammer = {
		Name = "Lollipop Hammer", Category = "Melee", Mode = "Melee", Rarity = "Rare", Cost = 9500, Short = "LOL",
		Biome = "TarPits", Trick = "Lolly", Anim = "Blade", Trail = Color3.fromRGB(255, 120, 200), MeleeWidth = 11,
		Role = "Every hit gives you a SUGAR RUSH (run faster). The 3rd hit is a giant BONK that knocks dinos dizzy.",
		Stats = { Damage = 42, SwingTime = 0.6, Range = 9, StunTime = 1.6, RushSpeed = 1.3, RushTime = 2.5 },
		TierV = "Sweet Tooth: every BONK heals you 15 HP.",
	},
	JellyBeanBlaster = {
		Name = "Jelly Bean Blaster", Category = "Ranged", Mode = "Hitscan", Rarity = "Rare", Cost = 11000, Short = "JLY", Automatic = true,
		Biome = "TarPits", Trick = "Flavors", Hold = "Rifle",
		Role = "Sprays jelly beans. Every flavour does something: RED burns, GREEN poisons, BLUE slows, YELLOW zaps a 2nd dino, PURPLE hits extra hard.",
		Stats = { Damage = 9, FireRate = 8.5, Magazine = 40, Reload = 2, Range = 200, Spread = 1.4, Recoil = 0.6 },
		TierV = "Sugar High: every 15th bean is a RAINBOW bean that does all five.",
	},
	CandyBomb = {
		Name = "Candy Bomb Launcher", Category = "Ranged", Mode = "Projectile", Rarity = "Rare", Cost = 13000, Short = "BOM",
		Biome = "TarPits", Trick = "Sticky", Hold = "Rifle",
		Role = "Fires a sticky candy bomb. It STICKS to what it hits, then explodes and throws out 4 little jelly bombs.",
		Stats = { Damage = 10, BlastDamage = 95, BlastRadius = 10, Bomblets = 4, BombletDamage = 28, FuseTime = 1.2, FireRate = 0.8, Magazine = 2, Reload = 2.4, Range = 150, Speed = 130, Gravity = 45, Recoil = 5 },
		TierV = "Party Pack: 3 more jelly bombs.",
	},

	-- TOY BOX (Redstone, Level 10+): plastic, foam darts and wind-up toys --------------------------------
	DartStorm = {
		Name = "Dart Storm", Category = "Ranged", Mode = "Hitscan", Rarity = "Epic", Cost = 16000, Short = "DRT", Automatic = true,
		Biome = "Redstone", Trick = "SpinUp", Hold = "Rifle",
		Role = "A toy minigun full of foam darts. Hold fire: the barrels SPIN UP and it shoots faster and faster.",
		Stats = { Damage = 9, FireRate = 16, StartRate = 4, SpinTime = 1.3, Magazine = 90, Reload = 2.8, Range = 200, Spread = 1.7, Recoil = 0.35 },
		TierV = "Overdrive: spins up twice as fast.",
	},
	SpringPunch = {
		Name = "Spring Punch", Category = "Melee", Mode = "Melee", Rarity = "Epic", Cost = 15000, Short = "PCH",
		Biome = "Redstone", Trick = "Spring", Anim = "Punch", Trail = Color3.fromRGB(255, 70, 70), MeleeWidth = 5,
		Role = "A boxing glove on a giant spring. Punches reach really far and send dinos FLYING.",
		Stats = { Damage = 60, SwingTime = 0.7, Range = 17, Knockback = 85, Stagger = 1 },
		Effects = { "Knockback", "Stagger" },
		TierV = "Haymaker: every 3rd punch stuns the dino for 1 s.",
	},
	BottleRocket = {
		Name = "Bottle Rocket Launcher", Category = "Ranged", Mode = "Projectile", Rarity = "Epic", Cost = 20000, Short = "RKT",
		Biome = "Redstone", Trick = "Homing", Hold = "Rifle",
		Role = "Fires fizzing toy rockets that FOLLOW the dino you aim at and burst into confetti fireworks.",
		Stats = { Damage = 70, BlastDamage = 50, BlastRadius = 9, Turn = 3, FireRate = 0.9, Magazine = 4, Reload = 2.6, Range = 230, Speed = 95, Gravity = 0, Recoil = 4 },
		TierV = "Grand Finale: every blast throws out 3 mini fireworks.",
	},
	WindUpWalker = {
		Name = "Wind-Up Walker", Category = "Ranged", Mode = "Projectile", Rarity = "Epic", Cost = 24000, Blueprint = "WindUpWalker", Short = "WND",
		Biome = "Redstone", Trick = "Walker", Hold = "Rifle",
		Role = "Launches a wind-up toy robot. It marches to the nearest dino, hugs it and goes KABOOM.",
		Stats = { Damage = 0, BlastDamage = 170, BlastRadius = 11, StunTime = 1, WalkSpeed = 16, WalkTime = 7, FireRate = 0.5, Magazine = 2, Reload = 3, Range = 70, Speed = 70, Gravity = 60, Recoil = 3 },
		TierV = "Twin Pack: each shot sends out 2 walkers.",
	},

	-- ICE AGE (Mirelight, Level 15+): ice, snow and the northern lights ----------------------------------
	-- Chill: hits build up frost on a dino (DamageService.Chill). At 100 it FREEZES solid for 2 s and
	-- frozen dinos take +30% damage.
	GlacierLance = {
		Name = "Glacier Lance", Category = "Ranged", Mode = "Hitscan", Rarity = "Legendary", Cost = 28000, Short = "GLC",
		Biome = "Mirelight", Trick = "Pierce", Hold = "Rifle",
		Role = "An ice sniper. Each shot is a frozen rail that goes THROUGH up to 5 dinos in a line and chills them.",
		Stats = { Damage = 88, FireRate = 1.4, Magazine = 6, Reload = 2.2, Range = 360, Pierce = 5, Chill = 30, Spread = 0.05, Recoil = 5, WeakPointMultiplier = 2.5 },
		TierV = "Permafrost: shots chill twice as much.",
	},
	BlizzardCannon = {
		Name = "Blizzard Cannon", Category = "Ranged", Mode = "Projectile", Rarity = "Legendary", Cost = 34000, Short = "BLZ",
		Biome = "Mirelight", Trick = "Blizzard", Hold = "Rifle",
		Role = "Fires a giant snowball that bursts into a BLIZZARD. Dinos inside are slowed, chilled and frozen.",
		Stats = { Damage = 70, BlastDamage = 45, BlastRadius = 9, StormRadius = 11, StormTime = 6, StormDps = 18, StormChill = 16, FireRate = 0.7, Magazine = 3, Reload = 2.6, Range = 180, Speed = 110, Gravity = 50, Recoil = 6 },
		TierV = "Whiteout: the blizzard lasts twice as long.",
	},
	FrostbiteGreatsword = {
		Name = "Frostbite Greatsword", Category = "Melee", Mode = "Melee", Rarity = "Legendary", Cost = 30000, Short = "FRS",
		Biome = "Mirelight", Trick = "Frost", Anim = "Blade", Trail = Color3.fromRGB(150, 230, 255), MeleeWidth = 12,
		Role = "Every slash chills. The 3rd slash slams down a ring of ICE SPIKES that freezes dinos solid.",
		Stats = { Damage = 72, SwingTime = 0.55, Range = 11, Chill = 34, SpikeRadius = 11 },
		TierV = "Shatter: hitting a frozen dino shatters the ice for big damage around it.",
	},
	AuroraBeam = {
		Name = "Aurora Beam", Category = "Ranged", Mode = "Hitscan", Rarity = "Legendary", Cost = 42000, Blueprint = "AuroraBeam", Short = "AUR", Automatic = true,
		Biome = "Mirelight", Trick = "Beam", Hold = "Rifle",
		Role = "Hold fire for a beam of northern lights. It JUMPS to 2 more dinos, and gets stronger the longer it stays on one.",
		Stats = { Damage = 12, FireRate = 10, Magazine = 60, Reload = 2.4, Range = 95, Chain = 2, ChainRange = 16, ChainDamage = 0.5, RampMax = 1.7, RampTime = 2, Chill = 3, Spread = 0, Recoil = 0.1 },
		TierV = "Solar Wind: the beam jumps to 2 more dinos.",
	},

	-- MAGMA FIELDS (Cinder, Level 20+): lava, obsidian and fire -------------------------------------------
	MoltenCoreRifle = {
		Name = "Molten Core Rifle", Category = "Ranged", Mode = "Hitscan", Rarity = "Mythic", Cost = 50000, Short = "MLT", Automatic = true,
		Biome = "Cinder", Trick = "Molten", Hold = "Rifle",
		Role = "Automatic lava rounds that burn. Any dino it finishes off ERUPTS and blasts the dinos next to it.",
		Stats = { Damage = 17, FireRate = 9, Magazine = 36, Reload = 2, Range = 280, Spread = 0.9, Recoil = 0.7, BurnDps = 6, BurnTime = 2, EruptDamage = 85, EruptRadius = 11 },
		Effects = { "Burn" },
		TierV = "Chain Reaction: eruptions leave lava on the ground.",
	},
	VolcanoGreataxe = {
		Name = "Volcano Greataxe", Category = "Melee", Mode = "Melee", Rarity = "Mythic", Cost = 55000, Short = "VAX",
		Biome = "Cinder", Trick = "Fissure", Anim = "Heavy", Trail = Color3.fromRGB(255, 120, 40), MeleeWidth = 12,
		Role = "Every chop SPLITS THE GROUND: a line of lava eruptions races forward. The 2nd chop sends a giant one.",
		Stats = { Damage = 95, SwingTime = 0.75, Range = 11, BurnDps = 12, BurnTime = 3, FissureDamage = 38, FissureLength = 26, FissureRadius = 5 },
		Effects = { "Burn" },
		TierV = "Rift: the eruptions leave burning ground.",
	},
	DragonsBreath = {
		Name = "Dragon's Breath", Category = "Ranged", Mode = "Cone", Rarity = "Mythic", Cost = 60000, Short = "DRG", Automatic = true,
		Biome = "Cinder", Trick = "Flame", Hold = "Rifle",
		Role = "Hold fire to breathe a river of DRAGON FIRE. Burns every dino in front and sets the ground on fire.",
		Stats = { Damage = 15, ConeAngle = 34, FireRate = 10, Magazine = 50, Reload = 2.6, Range = 28, BurnDps = 10, BurnTime = 3, PatchDps = 16, PatchTime = 3, Recoil = 0.15 },
		Effects = { "Burn" },
		TierV = "Inferno: the fire on the ground spreads twice as wide.",
	},
	MeteorMortar = {
		Name = "Meteor Mortar", Category = "Ranged", Mode = "Projectile", Rarity = "Mythic", Cost = 95000, AmberCost = 300, Blueprint = "MeteorMortar", Short = "MTR",
		Biome = "Cinder", Trick = "Meteor", Hold = "Rifle",
		Role = "Lobs a burning rock that calls down a METEOR SHOWER on that spot.",
		Stats = { Damage = 60, Meteors = 6, MeteorDamage = 78, MeteorRadius = 7, ShowerRadius = 12, ShowerTime = 1.6, BurnDps = 10, BurnTime = 3, FireRate = 0.35, Magazine = 2, Reload = 3.2, Range = 200, Speed = 100, Gravity = 55, Recoil = 8 },
		TierV = "Extinction Event: 4 more meteors and a giant one at the end.",
	},

	-- Boss drops (v92, rebalanced v93): never sold. Low chance from night bosses
	-- (Config.Loot.BossWeapons). Built to be the strongest guns in the game: roughly 2x the DPS of
	-- the best Legendary, plus BossBonus (extra damage vs bosses) and LifeSteal (heal % of damage
	-- dealt). Tier V raises BossBonus by another +25% (WeaponService.damageMult).
	TyrantCleaver = {
		Name = "Tyrant Cleaver", Category = "Melee", Mode = "Melee", Rarity = "Mythic", Cost = 0, BossDrop = "Thornjaw Rex / Wind-Up Tyrant", Short = "TYR",
		Role = "A blade carved from the Red King's jaw. Fast, brutal swings that bleed hard and heal you 10% of the damage dealt. +35% damage to bosses.",
		Stats = { Damage = 105, SwingTime = 0.5, Range = 12, Stagger = 1.4, BleedDps = 30, BleedTime = 6, LifeSteal = 0.10 },
		Effects = { "Bleed", "Stagger" },
		BossBonus = 0.35, MeleeWidth = 12,
		TierV = "Regicide: boss bonus rises to +60%.",
	},
	QuakeMaul = {
		Name = "Quake Maul", Category = "Melee", Mode = "Melee", Rarity = "Mythic", Cost = 0, BossDrop = "Mossback Matriarch / Sir Jawbreaker / Boingo / Big Frostbite", Short = "QKM",
		Role = "A slab of armour on a pole. Huge, wide smashes that knock dinos back, stun them and heal you 8% of the damage dealt. +35% damage to bosses.",
		Stats = { Damage = 175, SwingTime = 0.8, Range = 13, Stagger = 2, Knockback = 75, StunTime = 0.8, LifeSteal = 0.08 },
		Effects = { "Stagger", "Knockback", "Stun" },
		BossBonus = 0.35, MeleeWidth = 16,
		TierV = "Aftershock: boss bonus rises to +60%.",
	},
	EmberLance = {
		Name = "Ember Lance", Category = "Ranged", Mode = "Hitscan", Rarity = "Mythic", Cost = 0, BossDrop = "Volcano Rex / Obsidian Trike", Short = "EMB",
		Role = "Marksman rifle firing molten rounds. Heavy hits that burn hard and leave fire on the ground. +35% damage to bosses.",
		Stats = { Damage = 135, FireRate = 1.8, Magazine = 8, Reload = 1.8, Range = 380, BurnDps = 25, BurnTime = 6, PatchDps = 20, PatchTime = 4, Spread = 0.05, Recoil = 3, WeakPointMultiplier = 2.5, LifeSteal = 0.04 },
		Effects = { "Burn", "Patch" },
		BossBonus = 0.35,
		TierV = "Wildfire: boss bonus rises to +60%.",
	},
	ShadowfangSMG = {
		Name = "Shadowfang SMG", Category = "Ranged", Mode = "Hitscan", Rarity = "Mythic", Cost = 0, BossDrop = "The Gummy King / Frostwing", Short = "SHF", Automatic = true,
		Role = "Very fast, very accurate automatic fire. Every hit bleeds and heals you a little. +35% damage to bosses.",
		Stats = { Damage = 19, FireRate = 14, Magazine = 55, Reload = 1.4, Range = 220, BleedDps = 8, BleedTime = 4, Spread = 0.9, Recoil = 0.4, LifeSteal = 0.04 },
		Effects = { "Bleed" },
		BossBonus = 0.35,
		TierV = "Night Stalker: boss bonus rises to +60%.",
	},
	Tidebreaker = {
		Name = "Tidebreaker", Category = "Ranged", Mode = "Hitscan", Rarity = "Mythic", Cost = 0, BossDrop = "Captain Snapjaw / The Ghostsail", Short = "TDB",
		Role = "Crystal-charged shotgun. A devastating close-range blast that knocks dinos back and heals you. +35% damage to bosses.",
		Stats = { Damage = 28, Pellets = 12, Spread = 5, FireRate = 1.4, Magazine = 8, Reload = 2.0, Range = 70, Knockback = 75, Stagger = 1.2, Recoil = 6, LifeSteal = 0.04 },
		Effects = { "Knockback", "Stagger" },
		BossBonus = 0.35,
		TierV = "Riptide: boss bonus rises to +60%.",
	},

	-- Fishing drops (v107): never sold. Only ever fished up (Config.Fishing.Catch); the better the
	-- gun, the rarer it is. FishDrop = the chance text shown in the Armory.
	-- v110: all three shoot WATER (CombatFx water jets + splashes) and are all automatic (hold to fire).
	-- Balanced so rarer = clearly stronger: ~70 -> ~160 -> ~310 damage per second.
	ReefRepeater = {
		Name = "Reef Repeater", Category = "Ranged", Mode = "Hitscan", Rarity = "Rare", Cost = 0, FishDrop = "Rare catch (about 1 in 170 casts)", Short = "REF", Automatic = true,
		Role = "A coral-crusted water blaster fished up from the river. Sprays fast little jets of water.",
		Stats = { Damage = 10, FireRate = 7, Magazine = 30, Reload = 2.0, Range = 200, Spread = 1.3, Recoil = 0.7 },
		TierV = "Tidal Pressure: maxed out, every jet hits 40% harder.",
	},
	RiptideRifle = {
		Name = "Riptide Rifle", Category = "Ranged", Mode = "Hitscan", Rarity = "Legendary", Cost = 0, FishDrop = "Legendary catch (about 1 in 700 casts)", Short = "RPT", Automatic = true,
		Role = "Fires heavy blasts of water like a crashing wave. Pushes dinos back and staggers them.",
		Stats = { Damage = 32, FireRate = 5, Magazine = 30, Reload = 2.0, Range = 280, Knockback = 14, Stagger = 0.4, Spread = 0.6, Recoil = 1.4, WeakPointMultiplier = 2 },
		Effects = { "Knockback", "Stagger" },
		TierV = "Undertow: knockback +50%.",
	},
	LeviathanRailgun = {
		Name = "Leviathan Railgun", Category = "Ranged", Mode = "Hitscan", Rarity = "Mythic", Cost = 0, FishDrop = "Mythic catch (about 1 in 3,300 casts)", Short = "LVR", Automatic = true,
		Role = "Pulled from the deepest water. Fires giant tidal beams that stun, stagger and heal you. +35% damage to bosses.",
		Stats = { Damage = 175, FireRate = 1.8, Magazine = 14, Reload = 1.7, Range = 420, StunTime = 0.6, Stagger = 1.2, WeakPointMultiplier = 2.5, Spread = 0.04, Recoil = 2.5, LifeSteal = 0.06 },
		Effects = { "Stun", "Stagger" },
		BossBonus = 0.35,
		TierV = "Abyssal Charge: boss bonus rises to +60%.",
	},

	-- Crystal weapons (v113): never sold. A lucky find when you mine ore in the Deep Mines (rarer ore =
	-- better odds, better pickaxe = more luck), or forged at the Pickaxe Stand from a LOT of ore.
	-- They shoot / slash with crystal (CombatFx CRYSTAL_GUNS).
	GeodeCarbine = {
		Name = "Geode Carbine", Category = "Ranged", Mode = "Hitscan", Rarity = "Rare", Cost = 0, MineDrop = "Rare find from Sapphire and Amethyst veins (about 1 in 110-220)", Short = "GEO", Automatic = true,
		Role = "A carbine with a cracked geode for a magazine. Sprays sharp crystal shards that make dinos bleed.",
		Stats = { Damage = 14, FireRate = 8, Magazine = 32, Reload = 1.9, Range = 230, Spread = 1.0, Recoil = 0.6, BleedDps = 4, BleedTime = 3 },
		Effects = { "Bleed" },
		TierV = "Shatterburst: maxed out, every shard hits 40% harder.",
	},
	PrismScatter = {
		Name = "Prism Scatter", Category = "Ranged", Mode = "Hitscan", Rarity = "Epic", Cost = 0, MineDrop = "Epic find from Amethyst and Sunstone veins (about 1 in 180-450)", Short = "PRS",
		Role = "A crystal shotgun. Every blast splits into a fan of rainbow shards that stagger dinos up close.",
		Stats = { Damage = 20, Pellets = 9, Spread = 4.5, FireRate = 1.6, Magazine = 8, Reload = 2.1, Range = 80, Stagger = 0.8, Recoil = 5 },
		Effects = { "Stagger" },
		TierV = "Refraction: maxed out, every pellet hits 40% harder.",
	},
	SunstoneSaber = {
		Name = "Sunstone Saber", Category = "Melee", Mode = "Melee", Rarity = "Legendary", Cost = 0, MineDrop = "Legendary find from Sunstone and Voidcrystal (about 1 in 300-900)", Short = "SUN",
		Role = "A blade of solid Sunstone. Fast, glowing slashes that set dinos on fire and heal you 5% of the damage.",
		Stats = { Damage = 95, SwingTime = 0.5, Range = 11, Stagger = 1, BurnDps = 20, BurnTime = 4, LifeSteal = 0.05 },
		Effects = { "Burn", "Stagger" },
		MeleeWidth = 11,
		TierV = "Solar Flare: maxed out, every slash hits 40% harder.",
	},
	VoidheartRailgun = {
		Name = "Voidheart Railgun", Category = "Ranged", Mode = "Hitscan", Rarity = "Mythic", Cost = 0, MineDrop = "Mythic find, mostly from Voidcrystal (about 1 in 1,500 with a good pick)", Short = "VDH",
		Role = "Built around a Voidcrystal heart. Fires a beam of black light that stuns, staggers and heals you. +35% damage to bosses.",
		Stats = { Damage = 190, FireRate = 1.6, Magazine = 10, Reload = 1.8, Range = 450, StunTime = 0.7, Stagger = 1.3, WeakPointMultiplier = 2.5, Spread = 0.03, Recoil = 2.5, LifeSteal = 0.06 },
		Effects = { "Stun", "Stagger" },
		BossBonus = 0.35,
		TierV = "Event Horizon: boss bonus rises to +60%.",
	},

	-- Rebirth weapons (v139): only from the Rebirth shop (Config.Rebirth), for Rebirth Tokens. Never sold
	-- or dropped, kept through every rebirth (with their upgrade tier). Their damage grows with your
	-- Explorer Level (Rebirth.PowerAt: 25% at Level 1, full power from Level 20, applied in
	-- WeaponService.damageMult), so they are always a bit stronger than the best normal gun of your level
	-- without one-shotting the jungle. All of them heal you a little and hit bosses +25% (+50% at Tier V).
	ParadoxPistol = {
		Name = "Paradox Pistol", Category = "Ranged", Mode = "Hitscan", Rarity = "Rebirth", Cost = 0, Rebirth = true, Short = "PDX",
		Role = "A sidearm that fires bolts of frozen time. Quick, accurate and hits weak points hard.",
		Stats = { Damage = 60, FireRate = 3.8, Magazine = 12, Reload = 1.2, Range = 280, Spread = 0.4, Recoil = 1.2, WeakPointMultiplier = 2.5, LifeSteal = 0.03 },
		BossBonus = 0.25,
		TierV = "Time Loop: weak-point hits refund 1 round, and the boss bonus rises to +50%.",
	},
	EchoBlade = {
		Name = "Echo Blade", Category = "Melee", Mode = "Melee", Rarity = "Rebirth", Cost = 0, Rebirth = true, Short = "ECH",
		Role = "Every slash echoes: a moment later it hits again for 40% of the damage. Heals you 6% of the damage dealt.",
		Stats = { Damage = 80, SwingTime = 0.45, Range = 11, Stagger = 1, Echo = 0.4, LifeSteal = 0.06 },
		Effects = { "Echo", "Stagger" },
		BossBonus = 0.25, MeleeWidth = 11,
		TierV = "Resonance: boss bonus rises to +50%.",
	},
	TimewarpScatter = {
		Name = "Timewarp Scatter", Category = "Ranged", Mode = "Hitscan", Rarity = "Rebirth", Cost = 0, Rebirth = true, Short = "TWS",
		Role = "A shotgun that fires a fan of time shards. Knocks dinos back and staggers them up close.",
		Stats = { Damage = 16, Pellets = 10, Spread = 5, FireRate = 1.5, Magazine = 8, Reload = 2.0, Range = 85, Knockback = 45, Stagger = 0.8, Recoil = 5, LifeSteal = 0.03 },
		Effects = { "Knockback", "Stagger" },
		BossBonus = 0.25,
		TierV = "Rewind: boss bonus rises to +50%.",
	},
	EpochRifle = {
		Name = "Epoch Rifle", Category = "Ranged", Mode = "Hitscan", Rarity = "Rebirth", Cost = 0, Rebirth = true, Short = "EPC", Automatic = true,
		Role = "An automatic rifle with a ticking clock core. Fast, steady fire that hits weak points for double.",
		Stats = { Damage = 28, FireRate = 9.5, Magazine = 40, Reload = 1.9, Range = 340, Spread = 0.6, Recoil = 0.6, WeakPointMultiplier = 2, LifeSteal = 0.03 },
		BossBonus = 0.25,
		TierV = "End of an Era: boss bonus rises to +50%.",
	},
	DawnbreakerHammer = {
		Name = "Dawnbreaker Hammer", Category = "Melee", Mode = "Melee", Rarity = "Rebirth", Cost = 0, Rebirth = true, Short = "DWN",
		Role = "A golden hammer from the first sunrise. Huge, wide smashes that knock dinos back, stun them and heal you 8%.",
		Stats = { Damage = 230, SwingTime = 0.85, Range = 13, Stagger = 2, Knockback = 70, StunTime = 0.8, LifeSteal = 0.08 },
		Effects = { "Stagger", "Knockback", "Stun" },
		BossBonus = 0.25, MeleeWidth = 16,
		TierV = "First Light: boss bonus rises to +50%.",
	},
	FractureCannon = {
		Name = "Fracture Cannon", Category = "Ranged", Mode = "Projectile", Rarity = "Rebirth", Cost = 0, Rebirth = true, Short = "FRC",
		Role = "Fires a ball of broken time that bursts where it lands, hitting every dino nearby and stunning what it hits.",
		Stats = { Damage = 240, BlastDamage = 150, BlastRadius = 10, FireRate = 0.8, Magazine = 4, Reload = 2.4, Range = 260, Speed = 170, Gravity = 12, StunTime = 0.6, Recoil = 7, LifeSteal = 0.04 },
		Effects = { "Blast", "Stun" },
		BossBonus = 0.25,
		TierV = "Shattered Hour: boss bonus rises to +50%.",
	},
}

-- Amber upgrade costs and per-tier bonuses (applied on top of base Stats).
local Upgrades = {
	Tiers = { "I", "II", "III", "IV", "V" },
	AmberCost = { [2] = 40, [3] = 120, [4] = 300, [5] = 750 }, -- cost to reach that tier
	CreditCost = { [2] = 1000, [3] = 4000, [4] = 12000, [5] = 30000 },
	Bonus = {
		[1] = {},
		[2] = { Damage = 0.10 },
		[3] = { Damage = 0.20, Magazine = 0.25 },
		[4] = { Damage = 0.30, Magazine = 0.25, Reload = -0.20 },
		[5] = { Damage = 0.40, Magazine = 0.50, Reload = -0.25, UnlockTierV = true },
	},
}

-- Weak-point damage multipliers by hit zone. Dino parts carry attribute Zone.
local WeakPoints = if require(script.Parent.Parent.Modules.Place).IsSurvival then { Head = 1.5, Belly = 1, Crest = 1.5, Tail = 1, Body = 1 } else { Head = 2, Belly = 1.5, Crest = 1.75, Tail = 0.8, Body = 1 }
local WeakPointCreditBonus = 0.25 -- +25% payout when the killing blow is a weak-point hit

-- Returns stats with the tier bonus applied.
local function StatsFor(id: string, tier: number?)
	local def = Weapons[id]
	if not def then
		return nil
	end
	local bonus = Upgrades.Bonus[math.clamp(tier or 1, 1, 5)]
	local out = table.clone(def.Stats)
	if bonus.Damage then
		-- every damage number grows with the tier (Damage, BlastDamage, BeeDamage, MeteorDamage, ...)
		for k, v in out do
			if type(v) == "number" and string.sub(k, -6) == "Damage" and k ~= "ChainDamage" then
				out[k] = v * (1 + bonus.Damage)
			end
		end
	end
	if bonus.Magazine and out.Magazine then
		out.Magazine = math.max(out.Magazine, math.floor(out.Magazine * (1 + bonus.Magazine) + 0.5))
	end
	if bonus.Reload and out.Reload then
		out.Reload = out.Reload * (1 + bonus.Reload)
	end
	out.TierV = bonus.UnlockTierV == true
	return out
end

-- v143: the old shop weapons and what a save that had them gets instead (DataService migrates the
-- Weapons table, both quick bars, loadouts and blueprints once; the upgrade tier is kept).
local Renamed = {
	SurveyPistol = "BambooPopper",
	Machete = "LeafbladeMachete",
	FlareRevolver = "ThornBow",
	BoneClub = "AnchorSmasher",
	TranqRifle = "LullabyConch",
	HarpoonGun = "SharkHarpoon",
	ObsidianSpear = "LollipopHammer",
	ScatterBlaster = "Blunderbuss",
	BolaLauncher = "CandyBomb",
	VolcanicRepeater = "MoltenCoreRifle",
	SonicEmitter = "BottleRocket",
	RaptorClaws = "FrostbiteGreatsword",
	ChronoRifle = "AuroraBeam",
	BigGameExpress = "DragonsBreath",
	AmberCannon = "MeteorMortar",
}
-- old blueprint (keyed by the old weapon) -> the weapon that Field Log unlocks now
local RenamedBlueprints = {
	RaptorClaws = "BeehiveLauncher",
	BolaLauncher = "SkippingCannon",
	SonicEmitter = "WindUpWalker",
	ChronoRifle = "AuroraBeam",
	AmberCannon = "MeteorMortar",
}

-- v174: the axes and pickaxes of a survival run. They only exist in that place, so the open world's shops and
-- lists never see them. Tool / ToolTier: what they break (Services/Survival/Gather).
if require(script.Parent.Parent.Modules.Place).IsSurvival then
	local function tool(kind: string, tier: number, name: string, rarity: string, damage: number, time: number, trail: Color3, width: number)
		return {
			Name = name, Category = "Melee", Mode = "Melee", Rarity = rarity, Cost = 0, Short = string.upper(string.sub(kind, 1, 3)),
			Tool = kind, ToolTier = tier, Anim = "Heavy", Trail = trail, MeleeWidth = width,
			Role = if kind == "Axe" then "Chops trees and dinos." else "Breaks amber.",
			Stats = { Damage = damage, SwingTime = time, Range = 8 },
		}
	end
	local C = Color3.fromRGB
	Weapons.RunAxe1 = tool("Axe", 1, "Old Axe", "Common", 12, 0.56, C(226, 214, 190), 8)
	Weapons.RunAxe2 = tool("Axe", 2, "Strong Axe", "Rare", 22, 0.5, C(120, 200, 255), 9)
	Weapons.RunAxe3 = tool("Axe", 3, "Dino Axe", "Epic", 40, 0.45, C(255, 150, 50), 10)
	Weapons.RunPick1 = tool("Pick", 1, "Old Pickaxe", "Common", 7, 0.56, C(226, 214, 190), 7)
	Weapons.RunPick2 = tool("Pick", 2, "Iron Pickaxe", "Rare", 13, 0.5, C(170, 200, 230), 8)
	Weapons.RunPick3 = tool("Pick", 3, "Sun Pickaxe", "Epic", 24, 0.45, C(255, 200, 60), 9)

	-- v178 fair guns: in the open world they are made for dinos with thousands of health, here things have 40 to 600.
	-- Damage a second on one target, magazine and reload counted in: axes 21 / 44 / 89, guns of the first pool about
	-- 30-45, of the second 35-50, of the third 40-60 (or less, but on a whole group), the boss guns 60-85.
	local FAIR = {
		LeafbladeMachete = { Damage = 12, WaveDamage = 8 },
		ThornBow = { Damage = 10, FullDamage = 38, Pierce = 2, WeakPointMultiplier = 1.75 },
		BeehiveLauncher = { Damage = 10, BeeDamage = 4, PoisonDps = 2 },
		Blunderbuss = { Damage = 5, Knockback = 14, SelfKnockback = 18 },
		AnchorSmasher = { Damage = 32, Knockback = 14 },
		SharkHarpoon = { Damage = 58, BleedDps = 4 },
		GumballBouncer = { Damage = 17, Ricochet = 2 },
		LollipopHammer = { Damage = 29, StunTime = 0.9 },
		SkippingCannon = { Damage = 24, BlastDamage = 14, Bounces = 2 },
		JellyBeanBlaster = { Damage = 6.5 },
		CandyBomb = { Damage = 6, BlastDamage = 44, BombletDamage = 10 },
		SpringPunch = { Damage = 36, Range = 12, Knockback = 30 },
		DartStorm = { Damage = 4.2 },
		BottleRocket = { Damage = 36, BlastDamage = 24 },
		GlacierLance = { Damage = 52, Pierce = 3, WeakPointMultiplier = 1.75 },
		BlizzardCannon = { Damage = 30, BlastDamage = 26, StormDps = 7 },
		FrostbiteGreatsword = { Damage = 44 },
		MoltenCoreRifle = { Damage = 9.5, BurnDps = 4, EruptDamage = 40 },
	}
	for id, better in FAIR do
		for k, v in better do
			Weapons[id].Stats[k] = v
		end
	end
end

-- The shop order: biome by biome, cheapest first (ArmoryApp, Stands).
local BiomeOrder = { "Fernwood", "Riverbend", "TarPits", "Redstone", "Mirelight", "Cinder" }
local ShopOrder = {}
do
	local list = {}
	for id, def in Weapons do
		if def.Biome then
			table.insert(list, id)
		end
	end
	table.sort(list, function(a, b)
		local da, db = Weapons[a], Weapons[b]
		local ba, bb = table.find(BiomeOrder, da.Biome) or 9, table.find(BiomeOrder, db.Biome) or 9
		if ba ~= bb then
			return ba < bb
		end
		return (da.Cost or 0) < (db.Cost or 0)
	end)
	ShopOrder = list
end

-- What the shop calls each biome's weapons
local BiomeLabels = {
	Fernwood = "JUNGLE",
	Riverbend = "SHIPWRECK",
	TarPits = "CANDY",
	Redstone = "TOY BOX",
	Mirelight = "ICE AGE",
	Cinder = "MAGMA",
}

return {
	List = Weapons,
	Renamed = Renamed,
	RenamedBlueprints = RenamedBlueprints,
	ShopOrder = ShopOrder,
	BiomeOrder = BiomeOrder,
	BiomeLabels = BiomeLabels,
	Upgrades = Upgrades,
	WeakPoints = WeakPoints,
	WeakPointCreditBonus = WeakPointCreditBonus,
	StatsFor = StatsFor,
}
