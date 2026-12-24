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
		Credits = { Short = "coins", Color = Color3.fromRGB(255, 196, 70) },
		Amber = { Short = "AMB", Color = Color3.fromRGB(255, 140, 30) },
		FossilShards = { Short = "FS", Color = Color3.fromRGB(190, 205, 220) },
	},

	-- Shared UI palette. v141: the cartoon look everywhere: warm dark clay panels, a rounded friendly
	-- body font (Fredoka One) and a chunky title font (Luckiest Guy). The old names Mono and MonoRegular
	-- stay so every screen keeps working; they are no longer monospace.
	Theme = {
		-- v167 comic-arcade look: royal navy, sunny yellow, candy colours
		Panel = Color3.fromRGB(33, 42, 122),
		PanelLight = Color3.fromRGB(56, 72, 184),
		Accent = Color3.fromRGB(255, 200, 40),
		Text = Color3.fromRGB(255, 255, 255),
		TextDim = Color3.fromRGB(176, 196, 255),
		Danger = Color3.fromRGB(255, 62, 82),
		Ink = Color3.fromRGB(18, 16, 43),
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

-- v177: a survival run is not a cartoon: a plain, serious font, and a narrow one for titles and signs
if require(script.Parent.Parent.Modules.Place).IsSurvival then
	local plain = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
	Game.Theme.Mono, Game.Theme.MonoRegular, Game.Theme.Body, Game.Theme.Display = plain, plain, plain, plain
	Game.Theme.Title = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
end

return Game
