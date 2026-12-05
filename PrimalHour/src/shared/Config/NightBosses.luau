-- Night bosses: every nightfall exactly ONE boss spawns somewhere random in the valley (any
-- biome, away from the outpost and camps). It glows red for a while so everyone can find
-- it, shows on the map, has a health bar, and is far too strong to solo.
--
-- Species       which dino model / moveset it uses
-- Scale         body size multiplier (bigger model, bigger reach)
-- Health        base HP + HealthPerPlayer for every player in the server
-- Damage        bite damage multiplier
-- Speed         movement speed multiplier
-- Weight        how likely it is to be picked (it won't repeat the previous night's boss)
-- Payout        Credits split between everyone who damaged it (by damage share, min 10%)
-- Shards        Fossil Shards for every player who helped
-- Color         tint for the highlight + map pin

return {
	List = {
		RedKing = {
			DisplayName = "The Red King", Title = "A Tyrannus Rex older than the valley",
			Species = "TyrannusRex", Scale = 1.25, Health = 9000, HealthPerPlayer = 4500,
			Damage = 1.4, Speed = 1.05, Weight = 14, Payout = 4000, Shards = 12,
			Color = Color3.fromRGB(255, 30, 30),
		},
		HollowColossus = {
			DisplayName = "Hollow Colossus", Title = "Its footsteps split the ground",
			Species = "HollowTitan", Scale = 1.2, Health = 14000, HealthPerPlayer = 6000,
			Damage = 1.3, Speed = 0.9, Weight = 10, Payout = 4500, Shards = 14,
			Color = Color3.fromRGB(255, 60, 40),
		},
		AshTyrant = {
			DisplayName = "Cinderwing, Ash Tyrant", Title = "Fire from the night sky",
			Species = "Cinderwing", Scale = 1.4, Health = 7000, HealthPerPlayer = 3500,
			Damage = 1.5, Speed = 1.1, Weight = 10, Payout = 4000, Shards = 12,
			Color = Color3.fromRGB(255, 90, 20),
		},
		ShadowAlpha = {
			DisplayName = "Shadowback Alpha", Title = "You won't see it until it's too late",
			Species = "ShadowbackAllosaurus", Scale = 1.7, Health = 8000, HealthPerPlayer = 3800,
			Damage = 1.6, Speed = 1.15, Weight = 12, Payout = 3600, Shards = 10,
			Color = Color3.fromRGB(220, 20, 60),
		},
		AbyssJaw = {
			DisplayName = "Glowjaw Leviathan", Title = "Its lure has drowned whole expeditions",
			Species = "GlowjawSpinosaurus", Scale = 1.6, Health = 9500, HealthPerPlayer = 4200,
			Damage = 1.45, Speed = 1.05, Weight = 10, Payout = 3800, Shards = 11,
			Color = Color3.fromRGB(255, 40, 90),
		},
		IronMatriarch = {
			DisplayName = "The Iron Matriarch", Title = "An Ankylosaurus the size of a bunker",
			Species = "Ankylosaurus", Scale = 3.2, Health = 12000, HealthPerPlayer = 5500,
			Damage = 3.2, Speed = 1.2, Weight = 9, Payout = 3600, Shards = 10,
			Color = Color3.fromRGB(255, 70, 50),
		},
		Warlord = {
			DisplayName = "Ashborn Warlord", Title = "A burning Carnotaurus that never stops charging",
			Species = "AshbornCarnotaurus", Scale = 2.2, Health = 8500, HealthPerPlayer = 4000,
			Damage = 1.8, Speed = 1.15, Weight = 12, Payout = 3600, Shards = 10,
			Color = Color3.fromRGB(255, 50, 10),
		},
		WraithQueen = {
			DisplayName = "Mire Wraith Queen", Title = "She speaks with your friends' voices",
			Species = "MireWraith", Scale = 3, Health = 7500, HealthPerPlayer = 3600,
			Damage = 2.2, Speed = 1.2, Weight = 9, Payout = 3600, Shards = 10,
			Color = Color3.fromRGB(200, 30, 120),
		},
	},
	HighlightSeconds = 30, -- red glow (visible through walls) right after it spawns
	BloodMoonHealth = 1.5, -- on a Blood Moon the boss is tougher
	BloodMoonPayout = 1.5,
	MinDistanceFromOutpost = 320,
	MinDistanceFromCamps = 140,
}
