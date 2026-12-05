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

	-- Boss drops (v92): never sold. Low chance from night bosses (Config.Loot.BossWeapons). --------
	TyrantCleaver = {
		Name = "Tyrant Cleaver", Category = "Melee", Mode = "Melee", Rarity = "Mythic", Cost = 0, BossDrop = "The Red King", Short = "TYR",
		Role = "A blade carved from the Red King's jaw. Heavy swings that bleed and stagger.",
		Stats = { Damage = 48, SwingTime = 0.6, Range = 10, Stagger = 0.8, BleedDps = 10, BleedTime = 5 },
		Effects = { "Bleed", "Stagger" },
		TierV = "Regicide: hits on bosses bleed twice as hard.",
	},
	QuakeMaul = {
		Name = "Quake Maul", Category = "Melee", Mode = "Melee", Rarity = "Mythic", Cost = 0, BossDrop = "Hollow Colossus / Iron Matriarch", Short = "QKM",
		Role = "A slab of armour on a pole. Every swing knocks dinos back and staggers them.",
		Stats = { Damage = 70, SwingTime = 1.0, Range = 11, Stagger = 1.6, Knockback = 55 },
		Effects = { "Stagger", "Knockback" },
		TierV = "Aftershock: knocked-back dinos take +15% damage for 3 s.",
	},
	EmberLance = {
		Name = "Ember Lance", Category = "Ranged", Mode = "Hitscan", Rarity = "Mythic", Cost = 0, BossDrop = "Ash Tyrant / Ashborn Warlord", Short = "EMB",
		Role = "Marksman rifle firing molten rounds. Sets targets on fire and leaves burning patches.",
		Stats = { Damage = 75, FireRate = 1.4, Magazine = 6, Reload = 2.3, Range = 340, BurnDps = 10, BurnTime = 5, PatchDps = 10, PatchTime = 3, Spread = 0.08, Recoil = 4 },
		Effects = { "Burn", "Patch" },
		TierV = "Wildfire: burning targets spread fire to dinos near them.",
	},
	ShadowfangSMG = {
		Name = "Shadowfang SMG", Category = "Ranged", Mode = "Hitscan", Rarity = "Mythic", Cost = 0, BossDrop = "Shadowback Alpha / Wraith Queen", Short = "SHF", Automatic = true,
		Role = "Very fast automatic fire. Every hit makes the target bleed.",
		Stats = { Damage = 9, FireRate = 13, Magazine = 40, Reload = 1.7, Range = 180, BleedDps = 4, BleedTime = 3, Spread = 1.6, Recoil = 0.6 },
		Effects = { "Bleed" },
		TierV = "Night Stalker: +20% damage at night.",
	},
	Tidebreaker = {
		Name = "Tidebreaker", Category = "Ranged", Mode = "Hitscan", Rarity = "Mythic", Cost = 0, BossDrop = "Glowjaw Leviathan", Short = "TDB",
		Role = "Crystal-charged shotgun. Huge close-range burst that blasts dinos back.",
		Stats = { Damage = 14, Pellets = 10, Spread = 6, FireRate = 1.1, Magazine = 5, Reload = 2.6, Range = 55, Knockback = 70, Stagger = 0.8, Recoil = 7 },
		Effects = { "Knockback", "Stagger" },
		TierV = "Riptide: knockback pulls a second wave of pellets.",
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
