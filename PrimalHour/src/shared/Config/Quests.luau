-- Retention: daily contracts, weekly expedition, login streak, squad bonus, leaderboards.
--
-- Contract types (tracked by QuestService):
--   Kill {Species?, Night?}     Capture {Species?}        Photo {Species?}
--   SupplyDrop {Night?}         Landmark                  FieldLog
--   Amber                       Fossil                    EarnCredits
--   ApexDamage                  SurviveNight
--   Mine {Ore?}  Perfect  Guardian  Cave   (v116 caves)

local DailyPool = {
	{ Type = "Capture", Species = "Triceratops", Need = 2, Text = "Sing 2 Triceratops to sleep and capture them", Reward = { Credits = 900, Amber = 20 } },
	{ Type = "Capture", Need = 3, Text = "Capture any 3 dinos", Reward = { Credits = 700, Amber = 15 } },
	{ Type = "Kill", Species = "Velociraptor", Need = 6, Text = "Hunt 6 Velociraptors", Reward = { Credits = 800, Amber = 15 } },
	{ Type = "Kill", Night = true, Need = 5, Text = "Kill 5 dinos at night", Reward = { Credits = 1100, Amber = 25 } },
	{ Type = "Kill", Need = 12, Text = "Kill 12 dinos", Reward = { Credits = 700, Amber = 15 } },
	{ Type = "SupplyDrop", Night = true, Need = 1, Text = "Open a supply drop at night", Reward = { Credits = 900, Amber = 20 } },
	{ Type = "SupplyDrop", Need = 2, Text = "Open 2 supply drops", Reward = { Credits = 600, Amber = 15 } },
	{ Type = "Photo", Species = "Pteranodon", Need = 1, Text = "Photograph a Pteranodon [P]", Reward = { Credits = 500, Amber = 10 } },
	{ Type = "Photo", Need = 3, Text = "Photograph 3 different dinos", Reward = { Credits = 500, Amber = 10 } },
	{ Type = "Amber", Need = 3, Text = "Mine 3 Amber deposits", Reward = { Credits = 500, Amber = 30 } },
	{ Type = "Fossil", Need = 2, Text = "Excavate 2 fossils", Reward = { Credits = 600, Amber = 15 } },
	{ Type = "Landmark", Need = 2, Text = "Log 2 new landmarks", Reward = { Credits = 600, Amber = 15 } },
	{ Type = "EarnCredits", Need = 3000, Text = "Earn 3,000 Credits", Reward = { Credits = 500, Amber = 20 } },
	{ Type = "SurviveNight", Need = 1, Text = "Survive a night in the valley", Reward = { Credits = 1000, Amber = 25 } },
	-- v116 caves
	{ Type = "Mine", Need = 8, Text = "Mine 8 ore veins in any cave", Reward = { Credits = 700, Amber = 15 } },
	{ Type = "Mine", Ore = "Sapphire", Need = 3, Text = "Mine 3 Sapphire Clusters", Reward = { Credits = 900, Amber = 20 } },
	{ Type = "Mine", Ore = "Amethyst", Need = 2, Text = "Mine 2 Amethyst Geodes", Reward = { Credits = 1100, Amber = 25 } },
	{ Type = "Perfect", Need = 25, Text = "Land 25 PERFECT pickaxe strikes", Reward = { Credits = 800, Amber = 20 } },
	{ Type = "Guardian", Need = 1, Text = "Beat a cave Elder (★ on the cave map)", Reward = { Credits = 1500, Amber = 30 } },
	{ Type = "Cave", Need = 1, Text = "Discover a new cave", Reward = { Credits = 600, Amber = 15 } },
}

-- Weekly expedition: one chain of steps, done in order.
local Weekly = {
	Name = "Expedition: Into the Ashfall",
	Steps = {
		{ Type = "Landmark", Need = 3, Text = "Log 3 landmarks" },
		{ Type = "Capture", Need = 5, Text = "Capture 5 dinos" },
		{ Type = "Kill", Danger = "Mutant", Need = 2, Text = "Kill 2 Mutant dinos" },
		{ Type = "SurviveNight", Need = 2, Text = "Survive 2 nights" },
		{ Type = "ApexDamage", Need = 2000, Text = "Deal 2,000 damage to Apex predators" },
	},
	Reward = { FossilShards = 25, Credits = 5000 },
}

-- Login streak: day N reward (cycles after 7). Day 7 also grants a cosmetic.
-- Daily supply streak (claimed from the Daily Supply window). Miss a day and it restarts at
-- day 1. Icon = a skill-sheet icon id (Config.Icons) for the card.
local Streak = {
	{ Title = "Field Pay", Text = "250 Credits", Credits = 250, Icon = "KillCredits" },
	{ Title = "Med Kit", Text = "2 Med-Syringes", Items = { MedSyringe = 2 }, Credits = 100, Icon = "ConsumableHeal" },
	{ Title = "Amber Haul", Text = "30 Amber", Amber = 30, Icon = "AmberYield" },
	{ Title = "Ordnance", Text = "2 Flashbangs + 1 Tar Grenade", Items = { Flashbang = 2, TarGrenade = 1 }, Credits = 150, Icon = "Ultimate" },
	{ Title = "Hazard Pay", Text = "1,000 Credits", Credits = 1000, Icon = "KillCredits" },
	{ Title = "Fossil Shards", Text = "5 Fossil Shards", FossilShards = 5, Icon = "XPGain" },
	{ Title = "Chronos Cache", Text = "2,500 CR + 10 Shards + 50 Amber", Credits = 2500, FossilShards = 10, Amber = 50, Cosmetic = "Outfit_AmberStalker", Icon = "Ultimate", Big = true },
}
return {
	DailyPool = DailyPool,
	DailyCount = 3,
	Weekly = Weekly,
	Streak = Streak,
	-- v99 Friends bonus: every friend in your server = +25% Credits (up to +50%)
	SquadBonusPerFriend = 0.25,
	SquadBonusCap = 0.50,
	RescueReward = 100, -- Credits for reviving someone (x2.5 if they're your friend)
	RescueFriendMult = 2.5,

	Leaderboards = {
		{ Id = "BiggestKill", Title = "BIGGEST KILL", Stat = "BiggestKill", Suffix = " size" },
		{ Id = "Captures", Title = "MOST CAPTURES", Stat = "Captures", Suffix = "" },
		{ Id = "NightsSurvived", Title = "NIGHTS SURVIVED", Stat = "NightsSurvived", Suffix = "" },
		{ Id = "CreditsEarned", Title = "CREDITS EARNED", Stat = "CreditsEarned", Suffix = " CR" },
		{ Id = "Rebirths", Title = "MOST REBIRTHS", Stat = "Rebirths", Suffix = "", Positive = true }, -- v139 (only players who rebirthed)
	},
	-- v99 Weekly boards: reset every Monday 00:00 UTC (Modules/Calendar). Stats live in
	-- data.WeeklyStats; the top 10 of each board get a prize the next time they join.
	WeeklyBoards = {
		{ Id = "WKills", Title = "MOST KILLS", Stat = "Kills", Suffix = "" },
		{ Id = "WBiggest", Title = "BIGGEST KILL", Stat = "BiggestKill", Suffix = " size" },
		{ Id = "WBoss", Title = "BOSS DAMAGE", Stat = "BossDamage", Suffix = "" },
		{ Id = "WRings", Title = "SKY RINGS", Stat = "Rings", Suffix = "" },
	},
	WeeklyPrizes = {
		{ Rank = 1, Reward = { Credits = 5000, FossilShards = 25 }, Text = "1st" },
		{ Rank = 3, Reward = { Credits = 2500, FossilShards = 12 }, Text = "2nd-3rd" },
		{ Rank = 10, Reward = { Credits = 1000, FossilShards = 5 }, Text = "4th-10th" },
	},
	LeaderboardRefresh = 120,

	-- v99 Boss Calendar: one featured night boss per real day. The first time you help kill
	-- TODAY's featured boss you also get its Bounty and its boss material is doubled.
	BossBounty = { Credits = 1500, FossilShards = 10 },

	-- v99 Free supply crate every 4 hours (real time, also counts while you're offline)
	FreeCrate = {
		Hours = 4,
		Credits = { 400, 900 },
		Amber = { 0.6, 5, 15 }, -- chance, min, max
		FossilShards = { 0.35, 2, 5 },
		EggChance = 0.12, -- a free egg straight into an empty nest (Credits if your nests are full)
		Eggs = { { "Compsognathus", 60 }, { "Gallimimus", 30 }, { "Velociraptor", 10 } },
		EggFallbackCredits = 1500,
	},
	-- v154 playtime gifts: play today and gifts unlock at these minutes (counted across sessions,
	-- reset each UTC day). Kept small on purpose: ~1,200 Credits a day in all.
	PlayGifts = {
		{ Minutes = 5, Credits = 100 },
		{ Minutes = 10, Amber = 8 },
		{ Minutes = 15, Credits = 150 },
		{ Minutes = 25, FossilShards = 2 },
		{ Minutes = 35, Credits = 250 },
		{ Minutes = 50, Amber = 15 },
		{ Minutes = 60, Credits = 300, FossilShards = 3 },
		{ Minutes = 90, Credits = 400, FossilShards = 5 },
	},
}
