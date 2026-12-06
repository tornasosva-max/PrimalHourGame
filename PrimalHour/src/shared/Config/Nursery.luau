-- Dino Nursery (v99): grow your own dino that fights beside you.
--   1. GET AN EGG   buy one in the Nursery app (or find one in a free supply crate)
--   2. HATCH IT     put it in a nest; it hatches after HatchMinutes of real time (even offline)
--   3. HUNT TOGETHER bring it along: it follows you and bites whatever is hunting you
--   4. FEED IT      once a day for a big XP boost
--   5. RAISE AN ALPHA it levels up from fighting, feeding and time spent out with you, and grows
--                   bigger and stronger at every stage: Hatchling -> Juvenile -> Adult -> Alpha.
-- Pets can't be hurt. One pet follows you; two with the Pet Companion Plus game pass.

return {
	Nests = 2, -- eggs incubating at the same time
	PetSlots = 1, -- pets following you at once
	PetSlotsWithPass = 2, -- with the Pet Companion Plus game pass (ExtraPetSlot)

	-- Species you can raise. Size = adult body size; Bite = adult damage per bite.
	Eggs = {
		{ Species = "Compsognathus", Name = "Compy", Rarity = "Common", Color = Color3.fromRGB(150, 200, 110), Credits = 1500, Shards = 0, HatchMinutes = 15, Size = 1.8, Bite = 7 },
		{ Species = "Gallimimus", Name = "Gallimimus", Rarity = "Common", Color = Color3.fromRGB(220, 190, 120), Credits = 4000, Shards = 0, HatchMinutes = 60, Size = 4, Bite = 10 },
		{ Species = "Velociraptor", Name = "Raptor", Rarity = "Rare", Color = Color3.fromRGB(90, 160, 255), Credits = 8000, Shards = 5, HatchMinutes = 180, Size = 3.5, Bite = 15 },
		{ Species = "Pachycephalosaurus", Name = "Pachy", Rarity = "Rare", Color = Color3.fromRGB(90, 160, 255), Credits = 12000, Shards = 8, HatchMinutes = 300, Size = 4.5, Bite = 19 },
		{ Species = "Triceratops", Name = "Trike", Rarity = "Epic", Color = Color3.fromRGB(190, 110, 255), Credits = 20000, Shards = 15, HatchMinutes = 480, Size = 6.5, Bite = 25 },
		{ Species = "Utahraptor", Name = "Utahraptor", Rarity = "Epic", Color = Color3.fromRGB(190, 110, 255), Credits = 32000, Shards = 25, HatchMinutes = 720, Size = 5.5, Bite = 31 },
		{ Species = "TyrannusRex", Name = "Rex", Rarity = "Legendary", Color = Color3.fromRGB(255, 190, 50), Credits = 80000, Shards = 60, HatchMinutes = 1200, Size = 8, Bite = 45 },
	},

	MaxLevel = 20,
	-- XP to go from level L to L+1
	XPForLevel = function(level: number): number
		return 25 + 10 * level
	end,
	-- Growth stages (by level). Size = x adult size; the bite grows smoothly with every level.
	Stages = {
		{ Name = "Hatchling", Level = 1, Size = 0.45 },
		{ Name = "Juvenile", Level = 5, Size = 0.7 },
		{ Name = "Adult", Level = 10, Size = 1 },
		{ Name = "Alpha", Level = 15, Size = 1.3 },
	},
	BiteAtLevel = function(adultBite: number, level: number): number
		return adultBite * (0.35 + 0.065 * (level - 1)) -- Lv1 35%, Lv10 ~94%, Lv20 ~160%
	end,

	XP = {
		PerDamage = 0.12, -- per point of damage your pet deals
		PerKill = 8, -- every dino YOU kill while it's out with you
		PerHalfMinute = 1, -- just being out with you
		Feed = 80, -- feeding (+5 per level)
		FeedPerLevel = 5,
		FeedHours = 20, -- how often you can feed it
	},
}
