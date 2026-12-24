-- Default player profile. ProfileStore:Reconcile() fills any missing keys from
-- this table, so new fields can be added here at any time without migrations.
-- Rules: no Instances, no Vector3/Color3, no mixed array/dictionary tables.

return {
	Currencies = {
		Credits = 0,
		Amber = 0,
		FossilShards = 0,
	},

	-- Owned items. Key = config id.
	Weapons = {
		BambooPopper = { Tier = 1 }, -- v143 starter (Config.Weapons)
	},
	Gadgets = {}, -- [id] = true
	Consumables = {}, -- [id] = count
	Blueprints = {}, -- [weaponId] = true
	Hotbar = { "BambooPopper", "", "", "", "" }, -- item ids per quick-bar slot ("" = empty)
	UtilityBar = { "", "", "", "", "" }, -- v108 utility bar (heals, throwables, turrets, gadgets)
	Loadouts = {}, -- array of { Name, Slots = { id x5 } } (Extra Loadout Slots pass)

	Vehicles = {}, -- [id] = { Paint = "Olive", Decal = "" }

	-- Crafting (v92, Config.Loot): materials from kills / fossils / amber / bosses, and armour
	Materials = {}, -- [materialId] = count
	Armor = { Owned = {}, Equipped = "" }, -- Owned[armorId] = true

	-- Fishing (v107, Config.Fishing): rods you own, the rod you use, your fish bag, your fish log
	Fishing = {
		Rods = {}, -- [rodId] = true
		Rod = "", -- the rod you fish with
		Fish = {}, -- [fishId] = count waiting to be sold
		Caught = {}, -- [fishId] = total ever caught (fish log)
		Total = 0, -- total catches
	},

	-- Mining (v113, Config.Mining): pickaxes you own, the one you use, ore mined per type
	Mining = {
		Pickaxes = {}, -- [pickId] = true
		Pickaxe = "", -- the pick you mine with ("" = Stone Pick)
		Mined = {}, -- [oreId] = total ever mined
		Total = 0,
	},

	-- Backpacks (Config.Backpacks): owned packs and the one you wear
	Backpacks = { FieldSatchel = true },
	Backpack = "FieldSatchel",

	Classes = {
		Active = "Ranger",
		Owned = {
			Ranger = { Level = 1, XP = 0, Points = 0, Nodes = {} },
		},
	},

	-- Exploration / lore
	FieldLogs = {}, -- [logId] = os.time() found
	Landmarks = {}, -- [landmarkId] = os.time() found
	MapRevealed = "", -- fog of war: one "0"/"1" char per map cell (Config.World.Map.Grid^2)
	Journal = {}, -- [species] = { Scanned, Kills, Tranqs, Photos, Milestones = {} }

	-- Dino Mode
	DinoSpecies = {}, -- [species] = true
	DinoDNA = {}, -- [species] = DNA samples collected (kills 1, captures 3, apex/boss 3-5)
	DinoLevels = {}, -- [species] = { Level, XP, Points, Speed, Damage, Durability } (Dino Mode evolution)
	DinoFreeUsed = false, -- v168: had the free T-Rex turn
	DinoTried = false, -- v158: has played as a dino at least once (Journey "BECOME A DINO")

	Cosmetics = {
		Owned = {}, -- [cosmeticId] = true
		Equipped = {}, -- [slot] = cosmeticId
	},

	-- Retention
	RedeemedCodes = {}, -- [code] = os.time()
	DailyStreak = { Count = 0, LastClaimDay = 0 },
	Contracts = { Day = 0, List = {} }, -- List = { { Pool, Progress, Done, Claimed, Seen = {} } }
	Weekly = { Week = 0, Step = 1, Progress = 0, Claimed = false },
	GroupRewardClaimed = false,
	-- v99 retention
	FreeCrate = { NextAt = 0 }, -- os.time() the next free supply crate is ready
	PlayGifts = { Day = 0, Seconds = 0, Claimed = 0 }, -- v154 playtime gifts (UTC day, seconds played that day, gifts opened)
	BossBounty = { Day = 0 }, -- Calendar.Day() the featured-boss bounty was last paid
	WeeklyStats = { Week = 0, Kills = 0, BiggestKill = 0, BossDamage = 0, Rings = 0, RewardedWeek = 0 },

	-- v99 Dino Nursery (Config.Nursery)
	Nursery = {
		Nests = { {}, {} }, -- each { Species, HatchAt } or empty
		Pets = {}, -- [petId] = { Species, Level, XP, LastFed, Born }
		Out = {}, -- petIds following you
		NextId = 1,
	},

	Tutorial = 0, -- first-session guide step (0 = not started, 6 = done; TutorialService)
	IntroSeen = false, -- v144: watched (or skipped) the opening cutscene (IntroService)

	-- v138 Explorer Level (Config.Levels, LevelService): one level for the whole account
	Explorer = {
		Level = 1,
		XP = 0, -- towards the next level
		Total = 0, -- all Explorer XP earned on this run
		Unlocked = {}, -- [biome] = true: open whatever your level (visited before v138, The Fracture)
		Migrated = false, -- the one-time v138 catch-up for players who already played
	},
	-- v138 Journey (Config.Journey, JourneyService): what to do next, after the tutorial
	Journey = { Chapter = 1, Step = 1, Progress = 0 },
	-- v138 Rebirths (Config.Rebirth, RebirthService)
	Rebirth = {
		Count = 0,
		Tokens = 0,
		Items = {}, -- [rebirthItemId] = true
		Paid = { Credits = 0, Amber = 0, FossilShards = 0 }, -- bought with Robux and not spent yet (kept on rebirth)
	},

	-- v171 survival runs (SurvivalService)
	Survival = { BestNight = 0, Runs = 0, Wins = 0, Raids = 0 },

	-- Purchase ids already granted (idempotent ProcessReceipt, Phase 10). Capped list.
	GrantedReceipts = {},

	Stats = {
		CreditsEarned = 0,
		Kills = 0,
		Captures = 0,
		NightsSurvived = 0,
		BiggestKill = 0,
		PlayTime = 0,
		Rebirths = 0, -- v139: the MOST REBIRTHS board (a copy of Rebirth.Count)
	},

	Settings = {
		ShoulderRight = true,
		MusicVolume = 1,
	},
}
