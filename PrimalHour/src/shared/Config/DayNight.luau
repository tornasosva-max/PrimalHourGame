-- Day/night cycle tuning. The server owns the clock; clients derive everything
-- from the same numbers via Shared.Modules.DayNightClock.

local DayNight = {
	-- Real minutes for one full day. Phase lengths below are scaled to fit this.
	DayLengthMinutes = 24,

	-- Phase that a fresh server starts in, and how far into it (0..1).
	StartPhase = "Day",
	StartProgress = 0.05,

	-- In order. Minutes are relative weights scaled to DayLengthMinutes.
	-- ClockStart/ClockEnd are Lighting.ClockTime hours (may pass 24, wraps).
	Phases = {
		{ Name = "Dawn", Minutes = 3, ClockStart = 5.0, ClockEnd = 7.0 },
		{ Name = "Day", Minutes = 10, ClockStart = 7.0, ClockEnd = 17.5 },
		{ Name = "Dusk", Minutes = 3, ClockStart = 17.5, ClockEnd = 19.5 },
		{ Name = "Night", Minutes = 8, ClockStart = 19.5, ClockEnd = 29.0 },
	},

	-- Gameplay modifiers per phase (read by the reward/spawn systems).
	RewardMultiplier = { Dawn = 1, Day = 1, Dusk = 1, Night = 1.75 },
	HearingMultiplier = { Dawn = 1, Day = 1, Dusk = 1.2, Night = 1.6 },

	BloodMoon = {
		Chance = 1 / 6, -- rolled at the start of each night
		RewardMultiplier = 2, -- replaces the normal night multiplier
		BlendSeconds = 20,
	},

	-- Banner shown when a phase begins.
	Banners = {
		Dawn = { Icon = "Sun", Title = "DAYBREAK", Subtitle = "Night hunters retreat to their dens. Safe window to loot." },
		Day = { Icon = "Sun", Title = "DAYLIGHT", Subtitle = "The valley wakes. Herds on the move." },
		Dusk = { Icon = "Dusk", Title = "DUSK", Subtitle = "Night is falling. Return or prepare." },
		Night = { Icon = "Moon", Title = "NIGHTFALL", Subtitle = "Apex predators are hunting. Rewards x1.75." },
		BloodMoon = { Icon = "BloodMoon", Title = "BLOOD MOON", Subtitle = "The valley runs red. Rewards x2. Apex predators guaranteed." },
	},

	-- Lighting presets. Every numeric/color field is blended between keyframes.
	Presets = {
		Night = {
			Ambient = Color3.fromRGB(58, 70, 108),
			OutdoorAmbient = Color3.fromRGB(78, 94, 140),
			Brightness = 2,
			ExposureCompensation = 0.4,
			EnvironmentDiffuseScale = 0.35,
			EnvironmentSpecularScale = 0.5,
			Atmosphere = { Density = 0.43, Offset = 0.08, Color = Color3.fromRGB(80, 100, 150), Decay = Color3.fromRGB(36, 46, 80), Glare = 0, Haze = 2.3 },
			ColorCorrection = { Brightness = 0.02, Contrast = 0.1, Saturation = -0.22, TintColor = Color3.fromRGB(185, 205, 255) },
			Bloom = { Intensity = 1.2, Size = 30, Threshold = 0.85 },
			SunRays = { Intensity = 0, Spread = 0.3 },
		},
		Dawn = {
			Ambient = Color3.fromRGB(110, 84, 92),
			OutdoorAmbient = Color3.fromRGB(175, 130, 125),
			Brightness = 2.1,
			ExposureCompensation = 0.1,
			EnvironmentDiffuseScale = 0.6,
			EnvironmentSpecularScale = 0.7,
			Atmosphere = { Density = 0.4, Offset = 0.18, Color = Color3.fromRGB(255, 182, 160), Decay = Color3.fromRGB(205, 110, 130), Glare = 0.45, Haze = 1.6 },
			ColorCorrection = { Brightness = 0.01, Contrast = 0.06, Saturation = 0.06, TintColor = Color3.fromRGB(255, 226, 214) },
			Bloom = { Intensity = 0.85, Size = 28, Threshold = 0.95 },
			SunRays = { Intensity = 0.13, Spread = 0.65 },
		},
		Day = {
			Ambient = Color3.fromRGB(118, 114, 100),
			OutdoorAmbient = Color3.fromRGB(150, 146, 126),
			Brightness = 3,
			ExposureCompensation = 0,
			EnvironmentDiffuseScale = 1,
			EnvironmentSpecularScale = 1,
			Atmosphere = { Density = 0.27, Offset = 0.2, Color = Color3.fromRGB(200, 216, 232), Decay = Color3.fromRGB(118, 140, 165), Glare = 0.25, Haze = 0.8 },
			ColorCorrection = { Brightness = 0.02, Contrast = 0.08, Saturation = 0.12, TintColor = Color3.fromRGB(255, 248, 232) },
			Bloom = { Intensity = 0.6, Size = 24, Threshold = 1.2 },
			SunRays = { Intensity = 0.08, Spread = 0.35 },
		},
		Dusk = {
			Ambient = Color3.fromRGB(105, 64, 92),
			OutdoorAmbient = Color3.fromRGB(150, 82, 112),
			Brightness = 1.8,
			ExposureCompensation = 0.1,
			EnvironmentDiffuseScale = 0.6,
			EnvironmentSpecularScale = 0.7,
			Atmosphere = { Density = 0.4, Offset = 0.14, Color = Color3.fromRGB(232, 118, 122), Decay = Color3.fromRGB(118, 46, 112), Glare = 0.6, Haze = 2.3 },
			ColorCorrection = { Brightness = -0.01, Contrast = 0.1, Saturation = 0.1, TintColor = Color3.fromRGB(255, 198, 206) },
			Bloom = { Intensity = 1, Size = 30, Threshold = 0.9 },
			SunRays = { Intensity = 0.18, Spread = 0.8 },
		},
		BloodMoon = {
			Ambient = Color3.fromRGB(115, 38, 40),
			OutdoorAmbient = Color3.fromRGB(155, 50, 52),
			Brightness = 2,
			ExposureCompensation = 0.4,
			EnvironmentDiffuseScale = 0.35,
			EnvironmentSpecularScale = 0.6,
			Atmosphere = { Density = 0.46, Offset = 0.1, Color = Color3.fromRGB(170, 40, 38), Decay = Color3.fromRGB(90, 8, 14), Glare = 0.3, Haze = 2.6 },
			ColorCorrection = { Brightness = 0.02, Contrast = 0.14, Saturation = -0.05, TintColor = Color3.fromRGB(255, 165, 160) },
			Bloom = { Intensity = 1.5, Size = 32, Threshold = 0.8 },
			SunRays = { Intensity = 0.05, Spread = 0.5 },
		},
	},

	-- Lighting keyframes along the cycle: { phase, progress inside phase (0..1), preset }.
	-- Lighting is blended between consecutive keyframes, so transitions are always smooth.
	Keyframes = {
		{ "Dawn", 0.0, "Night" },
		{ "Dawn", 0.55, "Dawn" },
		{ "Day", 0.12, "Day" },
		{ "Day", 0.9, "Day" },
		{ "Dusk", 0.45, "Dusk" },
		{ "Night", 0.12, "Night" },
		{ "Night", 1.0, "Night" },
	},

	-- Ambient particles that follow the camera (Phase 2 adds per-biome placement).
	Fireflies = { Phases = { Dusk = true, Night = true }, Rate = 6 },

	-- Weather is rolled per biome by the server.
	Weather = {
		RollIntervalMin = 240, -- seconds
		RollIntervalMax = 420,
		BlendSeconds = 12,
		Types = {
			Clear = {},
			Rain = {
				AtmosphereDensityAdd = 0.12,
				HazeAdd = 1.2,
				SaturationAdd = -0.1,
				Particles = "Rain",
				FootstepVolumeMultiplier = 1.6, -- dinos are louder in the rain (used by AI later)
				VisibilityMultiplier = 0.7,
			},
			AshFall = {
				AtmosphereDensityAdd = 0.15,
				HazeAdd = 1.5,
				SaturationAdd = -0.25,
				Particles = "Ash",
				VisibilityMultiplier = 0.6,
			},
			Snow = { -- v122: Ice Age snowfall
				AtmosphereDensityAdd = 0.08,
				HazeAdd = 0.8,
				SaturationAdd = -0.05,
				Particles = "Snow",
				VisibilityMultiplier = 0.75,
			},
			Blizzard = { -- v123: the Ice Age is always in one (wind-blown snow, short visibility)
				AtmosphereDensityAdd = 0.22,
				HazeAdd = 3,
				SaturationAdd = -0.08,
				Particles = "Blizzard",
				VisibilityMultiplier = 0.45,
			},
			AshStorm = { -- v133: the Magma Fields are always in one (wind-blown ash, embers and smoke)
				AtmosphereDensityAdd = 0.2,
				HazeAdd = 2.6,
				SaturationAdd = -0.06,
				Particles = "AshStorm",
				VisibilityMultiplier = 0.5,
			},
			Fog = {
				AtmosphereDensityAdd = 0.22,
				HazeAdd = 2,
				SaturationAdd = -0.08,
				VisibilityMultiplier = 0.5,
			},
		},
	},
}

return DayNight
