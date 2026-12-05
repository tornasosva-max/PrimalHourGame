-- Backpacks: how much loot you can carry before you have to head back and sell.
--   Amber    max raw Amber in the bag
--   Fossils  max excavated fossils in the bag
-- Better packs cost more but let you stay out longer and earn more per trip.
-- Look: Body / Accent colors and the size of the pack worn on your back.

return {
	Order = { "FieldSatchel", "RangerPack", "ExpeditionPack", "HaulerFrame", "ChronosVault" },
	List = {
		FieldSatchel = {
			Name = "Field Satchel", Rarity = "Common", Cost = 0, Starter = true,
			Amber = 40, Fossils = 2,
			Description = "A canvas shoulder bag. Enough for a short trip.",
			Body = Color3.fromRGB(120, 100, 70), Accent = Color3.fromRGB(70, 56, 40), Scale = 0.8,
		},
		RangerPack = {
			Name = "Ranger Pack", Rarity = "Uncommon", Cost = 4500,
			Amber = 90, Fossils = 3,
			Description = "Standard-issue rucksack with a padded frame.",
			Body = Color3.fromRGB(78, 88, 60), Accent = Color3.fromRGB(255, 122, 26), Scale = 0.95,
		},
		ExpeditionPack = {
			Name = "Expedition Pack", Rarity = "Rare", Cost = 14000,
			Amber = 170, Fossils = 5,
			Description = "Big-trip pack with side pouches and a sample cooler.",
			Body = Color3.fromRGB(70, 82, 96), Accent = Color3.fromRGB(240, 200, 60), Scale = 1.1,
		},
		HaulerFrame = {
			Name = "Hauler Frame", Rarity = "Epic", Cost = 38000,
			Amber = 280, Fossils = 7,
			Description = "Steel carry frame with strapped crates. Built for long hauls.",
			Body = Color3.fromRGB(64, 62, 58), Accent = Color3.fromRGB(255, 150, 30), Scale = 1.2,
		},
		ChronosVault = {
			Name = "Chronos Vault Pack", Rarity = "Legendary", Cost = 95000,
			Amber = 450, Fossils = 10,
			Description = "Sealed Chronos tech pack with a stasis core. Carries a fortune.",
			Body = Color3.fromRGB(40, 44, 58), Accent = Color3.fromRGB(120, 200, 255), Scale = 1.25,
		},
	},
}
