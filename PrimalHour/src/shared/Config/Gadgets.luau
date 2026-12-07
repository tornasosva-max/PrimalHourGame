-- Permanent gadgets (take a hotbar slot). Prices are first-pass and meant to be tuned.
-- Passive gadgets (Fossil Brush) work just by being owned.
-- Tools (v114: Pickaxe, Fishing Rod) sit on the utility bar and must be HELD to mine / fish. Everyone
-- has the Pickaxe (it shows the pick you picked at the Pickaxe Stand); the Fishing Rod shows the rod you
-- picked at the Fishing Hut (you need to own one).

return {
	MotionScanner = { Name = "Motion Scanner", Short = "SCN", Cost = 1500, Rarity = "Uncommon", Cooldown = 12, Radius = 140, PingTime = 8, Description = "Pulses and reveals nearby dinos on your compass. Scanning fills Journal entries." },
	DinoCall = { Name = "Dino Call", Short = "CALL", Cost = 2500, Rarity = "Uncommon", Cooldown = 45, Radius = 220, Duration = 25, Description = "Lures nearby dinos to where you aim." },
	GrappleHook = { Name = "Grapple Hook", Short = "GRP", Cost = 4000, Rarity = "Rare", Cooldown = 6, Range = 80, PullSpeed = 90, Description = "Pull yourself to ledges and branches." },
	NightVision = { Name = "Night-Vision Goggles", Short = "NVG", Cost = 3000, Rarity = "Rare", Battery = 90, Recharge = 3, Description = "See clearly at night. Toggle on and off; the battery recharges while off." },
	ScentMask = { Name = "Scent Mask", Short = "MASK", Cost = 2000, Rarity = "Uncommon", Cooldown = 90, Duration = 20, Description = "Dinos lose your trail for 20 s." },
	Pickaxe = { Name = "Pickaxe", Short = "PICK", Cost = 0, Rarity = "Common", Tool = true, Description = "Hold it to mine ore veins and Amber. Better picks at the Pickaxe Stand." },
	FishingRod = { Name = "Fishing Rod", Short = "ROD", Cost = 0, Rarity = "Common", Tool = true, Description = "Hold it near water (or lava) to fish. Better rods at the Fishing Hut." },
	FossilBrush = { Name = "Fossil Brush", Short = "BRSH", Cost = 1200, Rarity = "Common", Passive = true, DigSpeedMultiplier = 1.5, Description = "Wider sweet spot on fossil digs, chance of a second shard." },
}
