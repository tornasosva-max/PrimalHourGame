-- Retention: daily contracts, weekly expedition, login streak, squad bonus, leaderboards.
--
-- Contract types (tracked by QuestService):
--   Kill {Species?, Night?}     Capture {Species?}        Photo {Species?}
--   SupplyDrop {Night?}         Landmark                  FieldLog
--   Amber                       Fossil                    EarnCredits
--   ApexDamage                  SurviveNight

local DailyPool = {
	{ Type = "Capture", Species = "Triceratops", Need = 2, Text = "Tranq and capture 2 Triceratops", Reward = { Credits = 900, Amber = 20 } },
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
	SquadBonusPerFriend = 0.10,
	SquadBonusCap = 0.30,
	Leaderboards = {
		{ Id = "BiggestKill", Title = "BIGGEST KILL", Stat = "BiggestKill", Suffix = " size" },
		{ Id = "Captures", Title = "MOST CAPTURES", Stat = "Captures", Suffix = "" },
		{ Id = "NightsSurvived", Title = "NIGHTS SURVIVED", Stat = "NightsSurvived", Suffix = "" },
		{ Id = "CreditsEarned", Title = "CREDITS EARNED", Stat = "CreditsEarned", Suffix = " CR" },
	},
	LeaderboardRefresh = 120,
}
