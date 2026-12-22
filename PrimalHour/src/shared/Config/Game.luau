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

	-- Shared UI palette. v141: the cartoon look everywhere: warm dark clay panels, a rounded friendly
	-- body font (Fredoka One) and a chunky title font (Luckiest Guy). The old names Mono and MonoRegular
	-- stay so every screen keeps working; they are no longer monospace.
	Theme = {
		Panel = Color3.fromRGB(72, 38, 28), -- warm red clay (v165: was a grey brown)
		PanelLight = Color3.fromRGB(122, 68, 40),
		Accent = Color3.fromRGB(255, 140, 30), -- bright orange
		Text = Color3.fromRGB(255, 248, 232),
		TextDim = Color3.fromRGB(255, 218, 160),
		Danger = Color3.fromRGB(235, 55, 60),
		Ink = Color3.fromRGB(34, 22, 16),
		Mono = Font.new("rbxasset://fonts/families/FredokaOne.json"),
		MonoRegular = Font.new("rbxasset://fonts/families/FredokaOne.json"),
		Body = Font.new("rbxasset://fonts/families/FredokaOne.json"),
		Display = Font.new("rbxasset://fonts/families/FredokaOne.json"), -- (v163: was Gotham Heavy, a square font that clashed with the round cartoon ones)
		Title = Font.new("rbxasset://fonts/families/LuckiestGuy.json"),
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
