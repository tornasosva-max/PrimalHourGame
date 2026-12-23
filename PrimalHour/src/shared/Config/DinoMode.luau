-- Dino Mode (Gene Lab): play as a researched species and hunt Rangers.
-- Unlock: the species must be researched in the Journal (Apex: all research milestones),
-- then pay Fossil Shards once. Each species has a bite (LMB) and 3 abilities (keys 1/2/3).
--
-- Ability types (DinoModeService / DinoModeController):
--   Pounce   leap at the aim point, damage on landing          {Damage, Speed}
--   Charge   run forward, ram and knock back Rangers in the way {Damage, Duration, Speed}
--   Sprint   move faster                                        {Duration, Multiplier}
--   Roar     stun Rangers nearby                                {Radius, Stun}
--   TailSweep damage everything around you                     {Radius, Damage}
--   BiteShake heavy bite that pins the victim                  {Damage, Pin}
--   Spit     blinding venom at range                            {Range, Damage, Blind}
--   FireBreath cone of fire                                     {Range, Angle, Dps, Duration}
--   Stomp    quake that damages + knocks down                   {Radius, Damage}
--   Shell    take much less damage                              {Duration, Reduction}
--   Stealth  nearly invisible                                   {Duration}
--   Hum      heal yourself and nearby dino players              {Radius, Heal}
--   PackCall two AI raptors hunt with you                       {Count, Duration}
--   Lure     reveals Rangers nearby to you (through walls)      {Radius, Duration}
--   Flight   toggle flying                                       {}
--   DiveBomb fast dive at the aim point, damage on impact       {Damage}
--   Snatch   grab a Ranger and carry them                       {Duration, Damage}

local A = function(type, name, cooldown, params)
	params = params or {}
	params.Type = type
	params.Name = name
	params.Cooldown = cooldown
	return params
end

local abilities = {
	Velociraptor = { A("Pounce", "Pounce", 6, { Damage = 25, Speed = 70 }), A("PackCall", "Pack Call", 45, { Count = 2, Duration = 20 }), A("Sprint", "Dash", 12, { Duration = 5, Multiplier = 1.6 }) },
	Utahraptor = { A("Pounce", "Pounce", 6, { Damage = 35, Speed = 70 }), A("PackCall", "Pack Call", 45, { Count = 2, Duration = 20 }), A("Sprint", "Dash", 12, { Duration = 5, Multiplier = 1.5 }) },
	MireWraith = { A("Pounce", "Pounce", 6, { Damage = 30, Speed = 75 }), A("Stealth", "Fade", 25, { Duration = 8 }), A("Sprint", "Dash", 12, { Duration = 5, Multiplier = 1.6 }) },
	Compsognathus = { A("Pounce", "Nip", 3, { Damage = 6, Speed = 55 }), A("PackCall", "Swarm", 30, { Count = 4, Duration = 15 }), A("Sprint", "Scurry", 8, { Duration = 4, Multiplier = 1.7 }) },
	Gallimimus = { A("Sprint", "Dash", 8, { Duration = 6, Multiplier = 1.8 }), A("Pounce", "Kick", 5, { Damage = 12, Speed = 60 }), A("Stealth", "Hide", 25, { Duration = 6 }) },
	Parasaurolophus = { A("Hum", "Herd Hum", 20, { Radius = 30, Heal = 60 }), A("Sprint", "Stampede", 14, { Duration = 5, Multiplier = 1.5 }), A("TailSweep", "Tail Swipe", 8, { Radius = 9, Damage = 20 }) },
	Pachycephalosaurus = { A("Charge", "Headbutt Charge", 8, { Damage = 30, Duration = 1.4, Speed = 55 }), A("BiteShake", "Skull Slam", 10, { Damage = 25, Pin = 1.5 }), A("Sprint", "Dash", 12, { Duration = 5, Multiplier = 1.4 }) },
	Triceratops = { A("Charge", "Horn Charge", 9, { Damage = 45, Duration = 1.8, Speed = 50 }), A("Stomp", "Stomp", 14, { Radius = 14, Damage = 25 }), A("Shell", "Frill Guard", 20, { Duration = 6, Reduction = 0.5 }) },
	Ankylosaurus = { A("Shell", "Armor Up", 18, { Duration = 6, Reduction = 0.7 }), A("TailSweep", "Club Swing", 7, { Radius = 13, Damage = 45 }), A("Charge", "Bulldoze", 10, { Damage = 30, Duration = 1.5, Speed = 35 }) },
	Dilophosaurus = { A("Spit", "Venom Spit", 7, { Range = 35, Damage = 12, Blind = 3 }), A("Pounce", "Pounce", 7, { Damage = 22, Speed = 60 }), A("Sprint", "Dash", 12, { Duration = 5, Multiplier = 1.4 }) },
	Pteranodon = { A("Flight", "Flight", 2), A("DiveBomb", "Dive Bomb", 6, { Damage = 25 }), A("Snatch", "Snatch", 25, { Duration = 3, Damage = 15 }) },
	Therizinosaurus = { A("TailSweep", "Claw Sweep", 8, { Radius = 14, Damage = 40 }), A("Roar", "Roar", 20, { Radius = 30, Stun = 1.2 }), A("Charge", "Charge", 10, { Damage = 35, Duration = 1.5, Speed = 40 }) },
	Deinosuchus = { A("Stealth", "Submerge", 20, { Duration = 8 }), A("BiteShake", "Death Roll", 9, { Damage = 50, Pin = 2 }), A("Sprint", "Lunge", 10, { Duration = 2, Multiplier = 2 }) },
	ShadowbackAllosaurus = { A("Stealth", "Shadow Hide", 22, { Duration = 10 }), A("Pounce", "Ambush Leap", 8, { Damage = 60, Speed = 65 }), A("BiteShake", "Rending Bite", 9, { Damage = 55, Pin = 1.5 }) },
	GlowjawSpinosaurus = { A("Lure", "Glow Lure", 20, { Radius = 120, Duration = 8 }), A("BiteShake", "Jaw Clamp", 9, { Damage = 60, Pin = 2 }), A("TailSweep", "Sail Sweep", 9, { Radius = 16, Damage = 40 }) },
	AshbornCarnotaurus = { A("FireBreath", "Fire Breath", 12, { Range = 28, Angle = 40, Dps = 30, Duration = 1.6 }), A("Charge", "Burning Charge", 9, { Damage = 50, Duration = 1.6, Speed = 55 }), A("Roar", "Roar", 20, { Radius = 30, Stun = 1.2 }) },
	-- cave dinos (v113 / v114)
	Gloomstalker = { A("Pounce", "Echo Pounce", 6, { Damage = 26, Speed = 70 }), A("Lure", "Echolocate", 20, { Radius = 90, Duration = 8 }), A("Sprint", "Dash", 12, { Duration = 5, Multiplier = 1.5 }) },
	CrystalbackGeodon = { A("Shell", "Crystal Shell", 18, { Duration = 6, Reduction = 0.65 }), A("Stomp", "Geode Quake", 12, { Radius = 16, Damage = 35 }), A("Charge", "Boulder Roll", 10, { Damage = 40, Duration = 1.5, Speed = 40 }) },
	Grottosuchus = { A("Stealth", "Dark Pool", 20, { Duration = 8 }), A("BiteShake", "Grotto Roll", 9, { Damage = 45, Pin = 2 }), A("TailSweep", "Tail Slap", 8, { Radius = 13, Damage = 25 }) },
	Tarclaw = { A("Spit", "Tar Flick", 7, { Range = 30, Damage = 10, Blind = 2.5 }), A("Pounce", "Pounce", 6, { Damage = 24, Speed = 68 }), A("PackCall", "Tar Pack", 45, { Count = 2, Duration = 20 }) },
	Rubyhorn = { A("Charge", "Ruby Charge", 9, { Damage = 42, Duration = 1.7, Speed = 50 }), A("Roar", "Gem Bellow", 18, { Radius = 26, Stun = 1.1 }), A("Shell", "Ruby Guard", 20, { Duration = 6, Reduction = 0.5 }) },
	Glowmaw = { A("Lure", "Glow Lure", 20, { Radius = 100, Duration = 8 }), A("BiteShake", "Lantern Bite", 9, { Damage = 40, Pin = 1.6 }), A("Stealth", "Lights Out", 22, { Duration = 8 }) },
	Emberfang = { A("FireBreath", "Ember Spit", 8, { Range = 22, Angle = 30, Dps = 24, Duration = 1 }), A("Pounce", "Fire Pounce", 6, { Damage = 30, Speed = 72 }), A("Sprint", "Dash", 12, { Duration = 5, Multiplier = 1.55 }) },
	Magmajaw = { A("FireBreath", "Magma Breath", 11, { Range = 28, Angle = 40, Dps = 30, Duration = 1.6 }), A("Stomp", "Eruption", 12, { Radius = 18, Damage = 40 }), A("Roar", "Volcano Roar", 20, { Radius = 32, Stun = 1.3 }) },
	-- v135 biome creatures
	Glyptodon = { A("Charge", "Roll Out", 9, { Damage = 34, Duration = 1.5, Speed = 48 }), A("Shell", "Shell Hide", 18, { Duration = 6, Reduction = 0.7 }), A("TailSweep", "Club Thump", 8, { Radius = 12, Damage = 30 }) },
	Smilodon = { A("Pounce", "Sabre Pounce", 6, { Damage = 34, Speed = 75 }), A("Stealth", "Prowl", 22, { Duration = 8 }), A("BiteShake", "Sabre Bite", 9, { Damage = 40, Pin = 1.5 }) },
	GummyBear = { A("Stomp", "Belly Flop", 10, { Radius = 13, Damage = 28 }), A("Charge", "Gummy Rush", 9, { Damage = 30, Duration = 1.4, Speed = 45 }), A("Hum", "Sugar Snack", 22, { Radius = 25, Heal = 60 }) },
	JellyBat = { A("Flight", "Flight", 2), A("DiveBomb", "Sugar Swoop", 6, { Damage = 22 }), A("Roar", "Sonic Screech", 18, { Radius = 24, Stun = 1.1 }) },
	SqueakyToad = { A("Pounce", "Boing!", 5, { Damage = 20, Speed = 80 }), A("BiteShake", "Tongue Grab", 9, { Damage = 22, Pin = 1.4 }), A("Sprint", "Wind Up", 12, { Duration = 5, Multiplier = 1.5 }) },
	TinRobot = { A("Spit", "Laser Eyes", 6, { Range = 40, Damage = 18, Blind = 1.5 }), A("TailSweep", "Wind-Up Whirl", 8, { Radius = 13, Damage = 32 }), A("Shell", "Tin Plating", 20, { Duration = 6, Reduction = 0.55 }) },
	WoollyRhino = { A("Charge", "Snow Plow", 9, { Damage = 42, Duration = 1.7, Speed = 50 }), A("Stomp", "Snow Stomp", 13, { Radius = 14, Damage = 26 }), A("Shell", "Thick Wool", 20, { Duration = 6, Reduction = 0.5 }) },
	Yeti = { A("Roar", "Frost Roar", 18, { Radius = 30, Stun = 1.4 }), A("Stomp", "Ice Slam", 11, { Radius = 16, Damage = 38 }), A("Pounce", "Yeti Leap", 7, { Damage = 40, Speed = 65 }) },
	EmberHog = { A("Charge", "Tusk Charge", 8, { Damage = 34, Duration = 1.5, Speed = 55 }), A("FireBreath", "Ash Snort", 10, { Range = 18, Angle = 35, Dps = 20, Duration = 1 }), A("Sprint", "Hot Trot", 12, { Duration = 5, Multiplier = 1.5 }) },
	MagmaGolem = { A("Stomp", "Lava Fist", 11, { Radius = 18, Damage = 42 }), A("Shell", "Rock Armor", 18, { Duration = 6, Reduction = 0.7 }), A("FireBreath", "Magma Spew", 12, { Range = 26, Angle = 35, Dps = 28, Duration = 1.4 }) },
	TyrannusRex = { A("Roar", "Roar", 18, { Radius = 45, Stun = 1.6 }), A("TailSweep", "Tail Sweep", 10, { Radius = 22, Damage = 45 }), A("BiteShake", "Mega Bite", 10, { Damage = 90, Pin = 2 }) },
	HollowTitan = { A("Stomp", "Earthquake", 12, { Radius = 40, Damage = 50 }), A("TailSweep", "Tail Whip", 10, { Radius = 30, Damage = 50 }), A("Roar", "Bellow", 20, { Radius = 60, Stun = 1.5 }) },
	Cinderwing = { A("Flight", "Flight", 2), A("DiveBomb", "Meteor Dive", 8, { Damage = 50 }), A("FireBreath", "Ember Breath", 12, { Range = 35, Angle = 30, Dps = 35, Duration = 2 }) },
}

local Levels = {
	Max = 30,
	PointsPerLevel = 2,
	StatMax = 20, -- points per stat
	XPBase = 120, -- XP to go from level L to L+1 = XPBase * L ^ XPExp
	XPExp = 1.45,
	XPPerDamage = 0.6, -- per point of damage dealt (Rangers or wild dinos)
	XPPerHeal = 1.0, -- Guardians: per point of health restored to Rangers
	XPDown = 150, -- Rogues: downing a Ranger
}

-- The bite combo (v168: worked out on both sides, so your own attack shows the moment you press)
local function biteStyle(def, count: number): string
	local look = def.Look or {}
	local second = count % 2 == 0
	if look.Club and second then
		return "TailWhip"
	elseif look.Horns or look.Dome then
		return if second then "Headbutt" else "Bite"
	elseif def.Form == "Biped" and not look.BigHead and second then
		return "Swipe"
	end
	return "Bite"
end

-- How far in front of the hip a player dino's bite reaches (v168: at least to its own drawn mouth)
local function biteReach(def): number
	local size = math.min(def.Size, 30)
	return math.max(def.AttackRange + size * 0.4, size * 1.6)
end

return {
	Abilities = abilities,
	BiteStyle = biteStyle,
	BiteReach = biteReach,
	-- v168: everyone gets ONE free turn as a T-Rex, right at the start (no unlock, no base, no cooldown)
	-- v169 (owner: "very anticlimactic"): the turn builds up to a fight with a huge rival
	Free = {
		Species = "TyrannusRex", Seconds = 150, CooldownMult = 0.5, Level = 10, Durability = 10, Speed = 4,
		Rival = { At = 90, Species = "GlowjawSpinosaurus", Size = 23, Name = "RIVAL SPINO", Bites = 14 }, -- (Bites: how many of yours it takes)
	},
	-- Genome sequencing (one-time unlock). The strong species are a real grind: they cost far more
	-- Fossil Shards AND Credits, and Mutants / Apex need every research milestone in the Journal.
	ShardCost = { Docile = 6, Territorial = 15, Predator = 30, Mutant = 75, Apex = 160 },
	CreditCost = { Docile = 1500, Territorial = 4000, Predator = 12000, Mutant = 40000, Apex = 120000 },
	FullResearch = { Mutant = true, Apex = true }, -- (legacy; DNA replaced research as the gate)

	-- Rarity: rarer, deadlier species are far stronger to play as (health + damage multiplier)
	-- and need much more DNA. DNA comes from hunting that species: kill = 1, capture = 3,
	-- Apex kill = 3, night boss kill = 5 (for the boss's species).
	Rarity = {
		Docile = { Name = "COMMON", Color = Color3.fromRGB(170, 180, 170), Power = 1.0 },
		Territorial = { Name = "UNCOMMON", Color = Color3.fromRGB(110, 220, 110), Power = 1.2 },
		Predator = { Name = "RARE", Color = Color3.fromRGB(80, 160, 255), Power = 1.45 },
		Mutant = { Name = "EPIC", Color = Color3.fromRGB(190, 90, 255), Power = 1.8 },
		Apex = { Name = "LEGENDARY", Color = Color3.fromRGB(255, 180, 40), Power = 2.3 },
	},
	DNARequired = { Docile = 6, Territorial = 15, Predator = 30, Mutant = 45, Apex = 60 },

	-- Movement: dinos are built to cross the map. Their own (bigger, slower-draining) stamina.
	Movement = {
		WalkMult = 1.7, MinWalk = 18, MaxWalk = 26,
		RunMult = 1.25, MinRun = 30, MaxRun = 50,
		MaxStamina = 160, SprintDrain = 8, Regen = 26, RegenDelay = 0.6, MinToSprint = 20,
	},

	-- Evolution: every species levels up on its own. Each level = stat points to spend.
	Levels = Levels,
	XPForLevel = function(level: number): number
		return math.floor(Levels.XPBase * level ^ Levels.XPExp)
	end,
	Stats = {
		{ Id = "Speed", Name = "Speed", PerPoint = 0.025, Color = Color3.fromRGB(90, 200, 255), Desc = "+2.5% move speed and -2% stamina drain per point" },
		{ Id = "Damage", Name = "Damage", PerPoint = 0.05, Color = Color3.fromRGB(255, 110, 70), Desc = "+5% bite and ability damage per point" },
		{ Id = "Durability", Name = "Durability", PerPoint = 0.05, Color = Color3.fromRGB(120, 230, 140), Desc = "+5% health and +1.5% damage resistance per point" },
	},

	-- Sides: Guardians (Good, blue eyes) protect Rangers; Rogues (Bad, red eyes) hunt them.
	Sides = {
		Good = { Name = "Guardian", Eye = Color3.fromRGB(70, 170, 255), Color = Color3.fromRGB(70, 170, 255) },
		Bad = { Name = "Rogue", Eye = Color3.fromRGB(255, 45, 45), Color = Color3.fromRGB(230, 50, 60) },
	},
	DefaultSide = "Good",
	SideSwitchCooldown = 20,
	GuardianAura = { Radius = 24, HealPerSecond = 3 }, -- Rangers near a Guardian slowly heal
	GuardianCreditsPerDamage = 0.4, -- Guardians earn Credits fighting wild dinos
	-- Player-dino health = species health x this, clamped
	HealthScale = 0.6, MinHealth = 150, MaxHealth = 4000,
	HungerDrain = 100 / 300, -- per second (full -> empty in 5 min)
	HungerPerDamage = 0.4, -- hunger restored per point of damage dealt to Rangers / prey
	StarvingDps = 4,
	FedDamageBonus = 0.2, -- above 70% hunger
	CreditsPerDamage = 0.5,
	DownBonus = 60, -- Credits per Ranger downed (x danger order)
	KillReward = 2, -- Rangers earn species payout x this for killing a dino player
	Cooldown = 180, -- seconds after dying (or resetting) before you can inject again
	RevertCooldown = 20, -- seconds after turning back into a Ranger on purpose (TURN HUMAN / H)
	Cap = { Base = 1, PerPlayers = 4, NightBonus = 1 }, -- max dino players = Base + floor(players / PerPlayers) (+1 at night)
}
