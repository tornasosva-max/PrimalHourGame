-- Robux products. Id = 0 until created on the Creator Dashboard (or via Open Cloud) in Phase 10.
-- Prices here are display/reference values; Roblox charges what the dashboard says.

return {
	GamePasses = {
		ChronosVIP = { Id = 0, Robux = 199, Name = "Chronos VIP", CreditMultiplier = 0.25, Perks = { "SupplyDropsOnMap", "VipTag", "VipLounge" } },
		DoubleHunt = { Id = 0, Robux = 499, Name = "Double Hunt Rewards", KillCreditMultiplier = 2 },
		BlueprintArchive = { Id = 0, Robux = 149, Name = "Blueprint Archive", SkipBlueprints = true },
		AmberMagnet = { Id = 0, Robux = 249, Name = "Amber Magnet", AmberMultiplier = 0.5 },
		ExtraLoadouts = { Id = 0, Robux = 99, Name = "Extra Loadout Slots", LoadoutSlots = 3 },
		PetCompanionPlus = { Id = 0, Robux = 299, Name = "Pet Companion Plus", ExtraPetSlot = true },
	},
	DevProducts = {
		Credits1 = { Id = 0, Robux = 49, Grant = { Credits = 1000 } },
		Credits2 = { Id = 0, Robux = 129, Grant = { Credits = 3000 }, Badge = "+15%" },
		Credits3 = { Id = 0, Robux = 299, Grant = { Credits = 8000 }, Badge = "+35%" },
		Credits4 = { Id = 0, Robux = 799, Grant = { Credits = 25000 }, Badge = "+60%" },
		Credits5 = { Id = 0, Robux = 1999, Grant = { Credits = 75000 }, Badge = "+100%", BestValue = true },
		Amber1 = { Id = 0, Robux = 79, Grant = { Amber = 100 } },
		Amber2 = { Id = 0, Robux = 249, Grant = { Amber = 400 } },
		Fossil1 = { Id = 0, Robux = 199, Grant = { FossilShards = 10 } },
		Fossil2 = { Id = 0, Robux = 699, Grant = { FossilShards = 40 } },
		ReviveHere = { Id = 0, Robux = 25, Action = "Revive", OncePerLife = true },
		ServerBoost = { Id = 0, Robux = 99, Action = "ServerBoost", Multiplier = 1.5, Duration = 1800 },
		SummonBloodMoon = { Id = 0, Robux = 499, Action = "BloodMoon", ServerCooldown = 3600 },
	},
	-- Free rewards
	GroupId = 0, -- set to your group id for the Like + Join reward
	GroupReward = { Credits = 1250 },
	SquadBonusPerFriend = 0.10,
	SquadBonusCap = 0.30,
	-- Redeem codes (case-insensitive). Expires = os.time() after which the code stops working (optional).
	Codes = {
		PRIMALHOUR = { Reward = { Credits = 750 } },
		FIRSTNIGHT = { Reward = { Credits = 500, Amber = 15 } },
		AMBERRUSH = { Reward = { Amber = 40 } },
		FOSSILFIND = { Reward = { FossilShards = 3 } },
	},
	-- If a "Revive Here" receipt arrives after the player already got up, they get this instead
	ReviveFallback = { Credits = 600 },
	ReceiptHistory = 100, -- how many purchase ids to keep for idempotency
}
