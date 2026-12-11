-- Weapon catalogue. Costs are in Credits; Blueprint = Field Log id required.
-- Mode decides how WeaponService fires it:
--   Melee      overlap box in front of the player
--   Hitscan    instant ray (Pellets > 1 = shotgun spread)
--   Projectile simulated shot (Speed studs/s, Gravity studs/s^2)
--   Cone       area cone in front (Sonic Emitter)
-- Effects (handled by DamageService/WeaponService): Burn, Bleed, Sedate, Stagger, Pin,
-- Knockback, Tether, Root, SlowField, Encase, Stun, Light, Patch, CutVines, Lunge, Recall.

local Weapons = {
	-- Melee ---------------------------------------------------------------------------------
	Machete = {
		Name = "Machete", Category = "Melee", Mode = "Melee", Rarity = "Common", Cost = 100, Short = "MCH",
		Role = "Fast swings. Cuts through vines to open shortcuts.",
		Stats = { Damage = 14, SwingTime = 0.35, Range = 7 },
		Effects = { "CutVines" },
		TierV = "Vinecutter: swings also stun Compsognathus.",
	},
	BoneClub = {
		Name = "Bone Club", Category = "Melee", Mode = "Melee", Rarity = "Uncommon", Cost = 1800, Short = "CLB",
		Role = "Heavy swing that staggers small dinos.",
		Stats = { Damage = 38, SwingTime = 0.85, Range = 8, Stagger = 1.2 },
		Effects = { "Stagger" },
		TierV = "Bonebreaker: knocks small dinos down for 2 s.",
	},
	ObsidianSpear = {
		Name = "Obsidian Spear", Category = "Melee", Mode = "Melee", Rarity = "Rare", Cost = 6500, Short = "SPR",
		Role = "Melee jabs. Hold [G] to throw, [G] again to recall. A charged throw pins small dinos.",
		Stats = { Damage = 30, ThrowDamage = 55, SwingTime = 0.6, Range = 10, ThrowSpeed = 160, PinTime = 3 },
		Effects = { "Throw", "Pin", "Recall" },
		TierV = "Shatterpoint: the recalled spear hits everything on its way back.",
	},
	RaptorClaws = {
		Name = "Raptor Claw Gauntlets", Category = "Melee", Mode = "Melee", Rarity = "Epic", Cost = 30000, Blueprint = "RaptorClaws", Short = "CLW",
		Role = "Press [G] to lunge-dash. Every hit bleeds.",
		Stats = { Damage = 22, SwingTime = 0.3, Range = 7, LungeDistance = 22, BleedDps = 6, BleedTime = 4 },
		Effects = { "Bleed", "Lunge" },
		TierV = "Pack Instinct: +8% damage per bleeding dino nearby.",
	},

	-- Ranged --------------------------------------------------------------------------------
	SurveyPistol = {
		Name = "Survey Pistol", Category = "Ranged", Mode = "Hitscan", Rarity = "Common", Cost = 0, Starter = true, Short = "PST",
		Role = "Basic sidearm.",
		Stats = { Damage = 12, FireRate = 4, Magazine = 12, Reload = 1.4, Range = 250, Spread = 0.6, Recoil = 1.2 },
		TierV = "Field Calibrated: weak-point hits refund 1 round.",
	},
	FlareRevolver = {
		Name = "Flare Revolver", Category = "Ranged", Mode = "Hitscan", Rarity = "Common", Cost = 900, Short = "FLR",
		Role = "Flares light the night, set targets on fire and mark them for teammates.",
		Stats = { Damage = 18, FireRate = 1.5, Magazine = 6, Reload = 2.2, Range = 220, BurnDps = 5, BurnTime = 4, LightTime = 12, Spread = 0.5, Recoil = 3 },
		Effects = { "Burn", "Light" },
		TierV = "Signal Fire: hit dinos show on teammates' compass for 20 s.",
	},
	TranqRifle = {
		Name = "Tranq Rifle", Category = "Ranged", Mode = "Hitscan", Rarity = "Uncommon", Cost = 3500, Short = "TRQ",
		Role = "Builds sedation. A sleeping dino can be captured for 1.5x the kill payout.",
		Stats = { Damage = 4, Sedation = 22, FireRate = 1, Magazine = 5, Reload = 2.6, Range = 300, Spread = 0.1, Recoil = 2 },
		Effects = { "Sedate" },
		TierV = "Deep Sleep: sedated dinos stay asleep 50% longer.",
	},
	HarpoonGun = {
		Name = "Harpoon Gun", Category = "Ranged", Mode = "Projectile", Rarity = "Rare", Cost = 7500, Short = "HRP",
		Role = "Tethers to what it hits. Hold [G] to reel small dinos in, or pull yourself to walls and cliffs.",
		Stats = { Damage = 35, FireRate = 0.7, Magazine = 1, Reload = 1.8, Range = 90, Speed = 220, Gravity = 20, ReelSpeed = 45, Recoil = 4 },
		Effects = { "Tether" },
		TierV = "Anchor Line: tethered dinos are pinned for 4 s.",
	},
	ScatterBlaster = {
		Name = "Scatter Blaster", Category = "Ranged", Mode = "Hitscan", Rarity = "Rare", Cost = 9000, Short = "SCT",
		Role = "Close-range spread with knockback.",
		Stats = { Damage = 9, Pellets = 8, Spread = 7, FireRate = 1.2, Magazine = 6, Reload = 2.8, Range = 45, Knockback = 40, Recoil = 6 },
		Effects = { "Knockback" },
		TierV = "Bull Charge: knockback staggers Territorial dinos.",
	},
	BolaLauncher = {
		Name = "Bola Launcher", Category = "Ranged", Mode = "Projectile", Rarity = "Rare", Cost = 11000, Blueprint = "BolaLauncher", Short = "BOL",
		Role = "Tangles legs: a long root on raptors, a slow on big dinos.",
		Stats = { Damage = 6, FireRate = 0.8, Magazine = 3, Reload = 2.5, Range = 80, Speed = 120, Gravity = 60, RootTime = 4, BigSlow = 0.45, Recoil = 2 },
		Effects = { "Root" },
		TierV = "Double Bola: each shot fires two linked bolas.",
	},
	VolcanicRepeater = {
		Name = "Volcanic Repeater", Category = "Ranged", Mode = "Hitscan", Rarity = "Epic", Cost = 18000, Short = "VLC", Automatic = true,
		Role = "Automatic rifle. Magma rounds leave burning patches.",
		Stats = { Damage = 11, FireRate = 9, Magazine = 30, Reload = 2.1, Range = 260, PatchDps = 8, PatchTime = 3, Spread = 1.2, Recoil = 0.9 },
		Effects = { "Patch" },
		TierV = "Magma Core: every 10th round erupts in a 6-stud burst.",
	},
	SonicEmitter = {
		Name = "Sonic Emitter", Category = "Ranged", Mode = "Cone", Rarity = "Epic", Cost = 22000, Blueprint = "SonicEmitter", Short = "SNC",
		Role = "Cone of sound that stuns and scares dinos. Strong against pterosaurs.",
		Stats = { Damage = 15, ConeAngle = 40, FireRate = 0.6, Magazine = 4, Reload = 3, Range = 40, StunTime = 1.5, FlyerMultiplier = 2.5, Recoil = 2 },
		Effects = { "Stun", "Scare" },
		TierV = "Resonance: stunned dinos take +20% damage from all sources.",
	},
	ChronoRifle = {
		Name = "Chrono Rifle", Category = "Ranged", Mode = "Hitscan", Rarity = "Legendary", Cost = 45000, Blueprint = "ChronoRifle", Short = "CHR",
		Role = "Shots slow time in a small bubble around the target.",
		Stats = { Damage = 40, FireRate = 1.2, Magazine = 8, Reload = 2.4, Range = 320, BubbleRadius = 10, SlowFactor = 0.4, BubbleTime = 3, Spread = 0.1, Recoil = 3 },
		Effects = { "SlowField" },
		TierV = "Paradox: bubbles also slow dino projectiles and spit.",
	},
	BigGameExpress = {
		Name = "Big Game Express", Category = "Ranged", Mode = "Hitscan", Rarity = "Legendary", Cost = 60000, Short = "EXP",
		Role = "Huge single shots with a big weak-point multiplier, built for Apex dinos.",
		Stats = { Damage = 260, FireRate = 0.5, Magazine = 2, Reload = 3.5, Range = 400, WeakPointMultiplier = 3, Spread = 0.05, Recoil = 10 },
		TierV = "Trophy Load: Apex weak-point hits stagger the boss.",
	},
	AmberCannon = {
		Name = "Amber Cannon", Category = "Ranged", Mode = "Projectile", Rarity = "Legendary", Cost = 120000, AmberCost = 400, Blueprint = "AmberCannon", Short = "AMB",
		Role = "Encases a dino in amber, then shatters for burst damage.",
		Stats = { Damage = 120, ShatterDamage = 400, FireRate = 0.25, Magazine = 1, Reload = 4, Range = 150, Speed = 90, Gravity = 40, EncaseTime = 3, Recoil = 8 },
		Effects = { "Encase" },
		TierV = "Fossilize: shattering a kill drops +1 Fossil Shard.",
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
local WeakPoints = { Head = 2, Belly = 1.5, Crest = 1.75, Tail = 0.8, Body = 1 }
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
		out.Damage = out.Damage * (1 + bonus.Damage)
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

return {
	List = Weapons,
	Upgrades = Upgrades,
	WeakPoints = WeakPoints,
	WeakPointCreditBonus = WeakPointCreditBonus,
	StatsFor = StatsFor,
}
