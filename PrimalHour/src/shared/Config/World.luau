-- Exploration systems: supply drops, resource nodes, nests, map fog, hazards.

return {
	SupplyDrops = {
		IntervalMin = 180, -- seconds between drops
		IntervalMax = 300,
		MaxActive = 2,
		FallSpeed = 22,
		SpawnHeight = 260,
		Lifetime = 240, -- unopened crate despawns after this
		OpenTime = 2.5, -- hold to open
		PingSeconds = 25, -- non-VIP players see the drop on compass/map this long
		Loot = {
			CreditsMin = 150, CreditsMax = 400, -- x biome tier (min 1), x day/night multiplier
			AmberMin = 4, AmberMax = 12,
			FossilChance = 0.15,
		},
	},

	Amber = {
		Count = 75, -- split between biomes by their Richness
		Respawn = 180,
		MineTime = 0.3, -- short press, then the click minigame
		HitsMin = 4, HitsMax = 7, -- pickaxe swings until the deposit shatters
		YieldMin = 3, YieldMax = 8, -- x (1 + tier * 0.5)
		RequiresGadget = "Pickaxe",
	},

	Fossil = {
		Count = 55, -- split between biomes by their Richness
		Respawn = 240,
		Hits = 4, -- successful brush strokes needed
		MinDuration = 3, -- anti-cheat: the minigame can't finish faster than this
		ShardChance = 0.6, -- chance for a Fossil Shard (2 with Fossil Brush on a perfect dig)
		Credits = 90, -- sale value per fossil x biome tier (paid when you sell it at a base)
		ZoneSize = 0.18, -- sweet-spot width (0..1), Fossil Brush makes it wider
		BrushZoneBonus = 0.1,
	},

	Nests = {
		Count = 12,
		EggsPerNest = 3,
		EggRespawn = 600,
		PayoutPerTier = 220,
		-- Which species guards a nest, by biome.
		Species = {
			Fernwood = "Gallimimus",
			Riverbend = "Parasaurolophus",
			TarPits = "Dilophosaurus",
			Redstone = "Pteranodon",
			Mirelight = "Velociraptor",
			Cinder = "Ankylosaurus",
		},
	},

	Map = {
		Grid = 32, -- fog-of-war cells per side
		RevealRadius = 2, -- cells around the player revealed each tick
		TerrainResolution = 64, -- map pixels per side
	},

	Hazards = {
		TarSlow = 0.45, -- walk speed multiplier on tar (terrain Asphalt)
		LavaDps = 25,
		MethaneInterval = 9,
		MethaneDamage = 30,
		MethaneRadius = 14,
	},

	-- Outpost layout reference: the fortress walls run along this rectangle (X, Z).
	-- v130: twice as big (was -110..110 x 800..1000); the gate wall (Min.Y) stayed put, so the roads,
	-- the dino gate routing and the tutorial targets outside the gate are unchanged.
	Outpost = {
		Min = Vector2.new(-170, 800),
		Max = Vector2.new(170, 1060),
	},

	-- Main base (two-story fortress) ---------------------------------------------------------
	Base = {
		FloorY = 23,
		WallHeight = 24,
		WallThickness = 6,
		-- Inside the walls; dinos in here are "inside the base".
		Inner = { Min = Vector2.new(-164, 806), Max = Vector2.new(164, 1054) },
		Gate = {
			X = 0, -- gate centre on the north wall (z = Outpost.Min.Y)
			Width = 30,
			Height = 20,
			MoveTime = 3.5, -- seconds to slide open / shut
			Cooldown = 1.5,
			AutoCloseSeconds = 120, -- shuts itself if left open with nobody near it (0 = never)
		},
		Turrets = {
			Range = 170,
			FireInterval = 0.25, -- seconds between shots per turret
			Damage = 16, -- per shot against a size-3 dino (raptor)
			-- Damage falls off with body size: (ReferenceSize / size) ^ Falloff, never below MinScale.
			-- Compies/raptors melt; Utahraptors take a while; a T-rex barely notices.
			ReferenceSize = 3,
			-- v156: was Falloff 2 / MinScale 0.008, so a Utahraptor took ~2 a shot ("the turrets tickle").
			-- Still not a kill machine: big ones take far less, and players finish the job.
			Falloff = 1.5,
			MinScale = 0.03,
			-- v156: every hit staggers the dino (slower for a moment) so you can fight back
			SlowFactor = 0.6,
			SlowTime = 0.7,
			-- v156: while the gate is open the turrets also cover the ground just outside it, so stepping
			-- out at night isn't instant death
			GateCover = 55,
		},
	},

	-- Cargo: Amber + fossils you dig up are carried until you sell them at a base ---------------
	Cargo = {
		AmberSellPrice = 22, -- Credits per Amber when you choose "sell everything for Credits"
		LoseOnDeath = true,
		SatchelSeconds = 240, -- your dropped cargo satchel stays this long where you died (v154: 150 -> 240, you can get it back)
		SellBonusAtCamp = 0, -- extra % at biome camps (0 = same price everywhere)
	},
}
