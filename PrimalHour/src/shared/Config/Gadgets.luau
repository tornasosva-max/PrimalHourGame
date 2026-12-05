-- Permanent gadgets (take a hotbar slot). Prices are first-pass and meant to be tuned.
-- Passive gadgets (Pickaxe, Fossil Brush) work just by being owned.

return {
	MotionScanner = { Name = "Motion Scanner", Short = "SCN", Cost = 1500, Rarity = "Uncommon", Cooldown = 12, Radius = 140, PingTime = 8, Description = "Pulses and reveals nearby dinos on your compass. Scanning fills Journal entries." },
	DinoCall = { Name = "Dino Call", Short = "CALL", Cost = 2500, Rarity = "Uncommon", Cooldown = 45, Radius = 220, Duration = 25, Description = "Lures nearby dinos to where you aim." },
	GrappleHook = { Name = "Grapple Hook", Short = "GRP", Cost = 4000, Rarity = "Rare", Cooldown = 6, Range = 80, PullSpeed = 90, Description = "Pull yourself to ledges and branches." },
	NightVision = { Name = "Night-Vision Goggles", Short = "NVG", Cost = 3000, Rarity = "Rare", Battery = 90, Recharge = 3, Description = "See clearly at night. Toggle on and off; the battery recharges while off." },
	ScentMask = { Name = "Scent Mask", Short = "MASK", Cost = 2000, Rarity = "Uncommon", Cooldown = 90, Duration = 20, Description = "Dinos lose your trail for 20 s." },
	Pickaxe = { Name = "Pickaxe", Short = "PICK", Cost = 600, Rarity = "Common", Passive = true, Description = "Lets you mine Amber deposits." },
	FossilBrush = { Name = "Fossil Brush", Short = "BRSH", Cost = 1200, Rarity = "Common", Passive = true, DigSpeedMultiplier = 1.5, Description = "Wider sweet spot on fossil digs, chance of a second shard." },
}
