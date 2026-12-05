--!strict
-- Global game settings for PRIMAL HOUR.
-- DEBUG tools only ever run inside Roblox Studio, even when DEBUG is true.

local Game = {
	Version = "0.1.0-phase1",

	-- Studio-only debug panel (F2) + server debug commands.
	DEBUG = true,

	-- Profile DataStore name. Bump the suffix to wipe test data.
	DataStoreName = "PrimalHour_Players_v1",

	-- Currencies that exist in the game. Keys must match the data template.
	Currencies = {
		Credits = { Short = "CR", Color = Color3.fromRGB(255, 196, 70) },
		Amber = { Short = "AMB", Color = Color3.fromRGB(255, 140, 30) },
		FossilShards = { Short = "FS", Color = Color3.fromRGB(190, 205, 220) },
	},

	-- Shared UI palette for the "Chronos wrist-tablet" look.
	Theme = {
		Panel = Color3.fromRGB(34, 38, 30), -- dark olive / charcoal
		PanelLight = Color3.fromRGB(52, 58, 45),
		Accent = Color3.fromRGB(255, 122, 26), -- safety orange
		Text = Color3.fromRGB(232, 234, 220),
		TextDim = Color3.fromRGB(150, 156, 138),
		Danger = Color3.fromRGB(220, 40, 50),
		Mono = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold),
		MonoRegular = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Regular),
		Display = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy),
	},

	Movement = {
		WalkSpeed = 17,
		SprintSpeed = 27,
		AimWalkSpeed = 10,
		CrawlSpeed = 4, -- while downed
		MaxStamina = 100,
		SprintDrain = 18, -- per second
		StaminaRegen = 22, -- per second, after RegenDelay
		RegenDelay = 0.8,
		MinStaminaToSprint = 15,
	},

	-- Downed / revive / death
	Downed = {
		BleedOutSeconds = 30,
		ReviveHoldSeconds = 4,
		ReviveHealthFraction = 0.35,
		RespawnSeconds = 8,
	},
}

return Game
