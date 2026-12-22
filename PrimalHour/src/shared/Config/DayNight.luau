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
		BlendSeconds = 45, -- (v145: LightingController eases the red in over 45 s and out over 30 s)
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
	-- v145: Bloom thresholds raised well above 1 (at 0.8-0.95 every lit surface near a lamp bloomed,
	-- and with Neon + glow particles + lights stacked, camps and caves flashed white). Exposure at night
	-- is lower; the ambient light carries night visibility instead (so lamps don't blow out).
	Presets = {
		Night = {
			Ambient = Color3.fromRGB(74, 86, 128),
			OutdoorAmbient = Color3.fromRGB(100, 116, 166),
			Brightness = 2,
			ExposureCompensation = 0.4,
			EnvironmentDiffuseScale = 0.35,
			EnvironmentSpecularScale = 0.4,
			Atmosphere = { Density = 0.32, Offset = 0.08, Color = Color3.fromRGB(80, 100, 150), Decay = Color3.fromRGB(36, 46, 80), Glare = 0, Haze = 1.2 },
			ColorCorrection = { Brightness = 0.02, Contrast = 0.1, Saturation = 0.04, TintColor = Color3.fromRGB(204, 216, 255) },
			Bloom = { Intensity = 0.55, Size = 22, Threshold = 1.5 },
			SunRays = { Intensity = 0, Spread = 0.3 },
		},
		Dawn = {
			Ambient = Color3.fromRGB(110, 84, 92),
			OutdoorAmbient = Color3.fromRGB(175, 130, 125),
			Brightness = 2.1,
			ExposureCompensation = 0.05,
			EnvironmentDiffuseScale = 0.6,
			EnvironmentSpecularScale = 0.6,
			Atmosphere = { Density = 0.28, Offset = 0.18, Color = Color3.fromRGB(255, 182, 160), Decay = Color3.fromRGB(205, 110, 130), Glare = 0.4, Haze = 0.8 },
			ColorCorrection = { Brightness = 0.01, Contrast = 0.1, Saturation = 0.2, TintColor = Color3.fromRGB(255, 228, 212) },
			Bloom = { Intensity = 0.45, Size = 22, Threshold = 1.7 },
			SunRays = { Intensity = 0.1, Spread = 0.55 },
		},
		Day = {
			-- v165: was a bright grey-beige ambient at full sky light, so shadows were nearly as light as
			-- the sunny side and everything looked washed out. Now cool, deeper shadows and a warm sun.
			Ambient = Color3.fromRGB(84, 86, 116),
			OutdoorAmbient = Color3.fromRGB(108, 116, 156),
			Brightness = 2, -- (was 3: pale walls and sand burned out to white)
			ExposureCompensation = -0.12,
			EnvironmentDiffuseScale = 0.5,
			EnvironmentSpecularScale = 0.8,
			Atmosphere = { Density = 0.24, Offset = 0.15, Color = Color3.fromRGB(164, 206, 250), Decay = Color3.fromRGB(96, 142, 205), Glare = 0, Haze = 0.5 },
			ColorCorrection = { Brightness = 0, Contrast = 0.08, Saturation = 0.3, TintColor = Color3.fromRGB(255, 250, 238) },
			Bloom = { Intensity = 0.35, Size = 20, Threshold = 2 },
			SunRays = { Intensity = 0.07, Spread = 0.3 },
		},
		Dusk = {
			Ambient = Color3.fromRGB(105, 64, 92),
			OutdoorAmbient = Color3.fromRGB(150, 82, 112),
			Brightness = 1.8,
			ExposureCompensation = 0.05,
			EnvironmentDiffuseScale = 0.6,
			EnvironmentSpecularScale = 0.6,
			Atmosphere = { Density = 0.26, Offset = 0.14, Color = Color3.fromRGB(232, 118, 122), Decay = Color3.fromRGB(118, 46, 112), Glare = 0.5, Haze = 0.7 },
			ColorCorrection = { Brightness = -0.01, Contrast = 0.1, Saturation = 0.14, TintColor = Color3.fromRGB(255, 206, 204) },
			Bloom = { Intensity = 0.5, Size = 22, Threshold = 1.6 },
			SunRays = { Intensity = 0.12, Spread = 0.6 },
		},
		-- v145: a deep red night that stays easy on the eyes (no extra exposure, softer bloom)
		BloodMoon = {
			Ambient = Color3.fromRGB(104, 40, 44),
			OutdoorAmbient = Color3.fromRGB(140, 52, 56),
			Brightness = 1.8,
			ExposureCompensation = 0.1,
			EnvironmentDiffuseScale = 0.35,
			EnvironmentSpecularScale = 0.45,
			Atmosphere = { Density = 0.36, Offset = 0.1, Color = Color3.fromRGB(150, 42, 40), Decay = Color3.fromRGB(80, 10, 16), Glare = 0.2, Haze = 1.5 },
			ColorCorrection = { Brightness = 0, Contrast = 0.1, Saturation = -0.08, TintColor = Color3.fromRGB(255, 178, 172) },
			Bloom = { Intensity = 0.6, Size = 24, Threshold = 1.45 },
			SunRays = { Intensity = 0, Spread = 0.4 },
		},
	},

	-- v146 sky: the sun and moon HOLD one spot for a whole phase and, when the next phase begins, sweep
	-- across the sky to its spot in one clear, eased glide (with a little settle at the end). The
	-- lighting preset (sky colour, fog, ambient, grading) blends over the same moment, so the whole
	-- scene changes together. ClockTime hours (sun: 6 = east horizon, 12 = high, 18 = west horizon;
	-- the moon is always opposite the sun, so at 21 it hangs 40 deg up in the east).
	SkyHold = {
		Dawn = 6.5, -- sun just over the eastern hills (~7 deg)
		Day = 14.8, -- sun high in the west-south sky (~42 deg), nice long-ish shadows
		Dusk = 17.5, -- sun sinking on the western horizon (~7 deg)
		Night = 19.8, -- sun gone, the moon up in the east (~24 deg). v147: was 21.0 (~40 deg), above the
		-- top of the screen for a normal camera, so nobody ever saw the moon
	},
	SkyMove = {
		Base = 3, -- seconds for the move: Base + PerHour x hours travelled, clamped to Min..Max
		PerHour = 0.7,
		Min = 5,
		Max = 10,
		LightStretch = 1.6, -- the lighting blend lasts this x the move (it starts with the move)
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
