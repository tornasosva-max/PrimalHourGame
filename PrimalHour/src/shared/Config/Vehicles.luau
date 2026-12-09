-- Garage vehicles. Driving is arcade raycast suspension run on the driver's client
-- (VehicleController); the server owns spawning, health, paint, rams and the jeep gun.

return {
	List = {
		MudRunner = {
			Name = "Mud Runner", Cost = 6000, Seats = 1, Rarity = "Uncommon",
			MaxSpeed = 95, Accel = 52, Turn = 2.6, Health = 180, Terrain = "Land",
			Size = Vector3.new(3, 2.5, 8), Ride = 2.4,
			Description = "Fast, nimble dirt bike. One rider.",
		},
		RangerJeep = {
			Name = "Ranger Jeep", Cost = 20000, Seats = 4, Rarity = "Rare",
			MaxSpeed = 75, Accel = 32, Turn = 1.8, Health = 520, Terrain = "Land", MountedGun = true,
			Size = Vector3.new(8, 4, 14), Ride = 3,
			Gun = { Damage = 14, FireRate = 6, Range = 260 },
			Description = "4 seats and a mounted gun on the back.",
		},
		SwampAirboat = {
			Name = "Swamp Airboat", Cost = 15000, Seats = 2, Rarity = "Rare",
			MaxSpeed = 85, Accel = 38, Turn = 2, Health = 300, Terrain = "Water",
			Size = Vector3.new(7, 3, 13), Ride = 1.6, LandSpeedMultiplier = 0.15,
			Description = "Fast on rivers and swamp. Crawls on dry land.",
		},
		HaulerTruck = {
			Name = "Hauler Truck", Cost = 50000, Seats = 3, Rarity = "Epic",
			MaxSpeed = 50, Accel = 15, Turn = 1.3, Health = 1400, Terrain = "Land", Armored = true,
			Size = Vector3.new(10, 6, 20), Ride = 3.5,
			RamDamage = 120, CaptureBonus = 0.25, CaptureBonusRadius = 80,
			Description = "Armored. Rams dinos. Captures made near it pay +25%.",
		},
		Wingsuit = {
			Name = "Glider Wingsuit", Cost = 9000, Seats = 0, Rarity = "Rare", Terrain = "Air",
			GlideSpeed = 55, GlideRatio = 3.5,
			-- flight (v97): look down to dive (gain speed), look up to climb (spend speed)
			MinSpeed = 32, MaxSpeed = 115,
			DiveAccel = 70, -- speed gained per second while looking straight down
			Drag = 0.35, -- pulls the speed back toward GlideSpeed
			Description = "Jump off a cliff (or ride an erupting geyser), then press Space mid-air to glide. Look down to dive, up to climb.",
		},
	},
	-- Wingsuit sky course (v97). Updrafts: swirling wind columns (X/Z; the ground height is found by
	-- raycast). Walk into one with a wingsuit and it throws you up high; glide through one and it lifts
	-- you. Each updraft has a chain of sky rings flying off in Dir (degrees, 0 = -Z / north);
	-- every ring pays RingReward once per RingCooldown seconds.
	-- v98: the launch points are GEYSERS. Each one charges up (pool glows brighter and brighter,
	-- bubbles, rumbling), then ERUPTS (anyone standing on it is blasted into the sky), then rests.
	-- The hot steam above a geyser still lifts a gliding wingsuit. Every geyser runs the same cycle,
	-- shifted by GeyserStagger seconds per geyser so they don't all go off together.
	SkyCourse = {
		Geyser = { Charge = 7, Erupt = 3.5, Rest = 4.5 }, -- seconds (one full cycle = 15 s)
		GeyserStagger = 3.7,
		LaunchSpeed = 200, -- upward speed when a geyser erupts under you
		LiftSpeed = 34, -- upward push while gliding inside one
		Height = 260, -- how tall the column is
		RingRadius = 11,
		RingReward = 20,
		RingCooldown = 300,
		RingsPerChain = 4,
		RingSpacing = 70,
		Updrafts = {
			{ Id = "Gate", Pos = Vector2.new(-60, 700), Radius = 9, Dir = 0 }, -- just outside the outpost gate
			{ Id = "Canopy", Pos = Vector2.new(-60, 300), Radius = 9, Dir = 90 }, -- east (the Gate chain already runs down this line)
			{ Id = "Caldera", Pos = Vector2.new(40, -720), Radius = 12, Dir = 160 }, -- volcanic heat
			{ Id = "EmberFalls", Pos = Vector2.new(-190, -700), Radius = 10, Dir = 120 },
			{ Id = "NestingCliffs", Pos = Vector2.new(-760, -520), Radius = 10, Dir = 60 },
			{ Id = "RedMesa", Pos = Vector2.new(-450, -560), Radius = 10, Dir = 20 },
			{ Id = "Chimney", Pos = Vector2.new(760, 430), Radius = 10, Dir = 250 }, -- methane chimney
			-- v123: moved off the river-bridge landing, into the open delta west of the river
			{ Id = "Riverbend", Pos = Vector2.new(-772, 370), Radius = 9, Dir = 90 },
			-- v123: every biome has its own eruptions (each one themed to its biome)
			{ Id = "Glacier", Pos = Vector2.new(790, -340), Radius = 10, Dir = 200 }, -- Ice Age frost geyser
			{ Id = "SodaSprings", Pos = Vector2.new(424, 219), Radius = 10, Dir = 300 }, -- Candy Land soda fountain
		},
	},
	-- v128: brighter cartoon tones for the blocky restyle (same names, so saved paints still work)
	Paints = {
		Olive = Color3.fromRGB(96, 122, 70),
		Sand = Color3.fromRGB(228, 196, 132),
		Rust = Color3.fromRGB(206, 98, 54),
		Arctic = Color3.fromRGB(236, 240, 246),
		Midnight = Color3.fromRGB(48, 56, 82),
		Safety = Color3.fromRGB(255, 140, 36),
		Jungle = Color3.fromRGB(72, 152, 76),
		Crimson = Color3.fromRGB(212, 50, 62),
	},
	Stripes = { "None", "Racing", "Hazard", "Chronos" },
	FlipDamageThreshold = 12, -- dinos this size or bigger can flip vehicles
	RepairPerSecond = 80,
	PaintCost = 250,
	DeployCooldown = 10,
}
