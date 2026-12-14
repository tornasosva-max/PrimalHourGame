-- LightingController: renders the day/night cycle locally from the server clock.
--  * Lighting.ClockTime every frame (smooth sun/moon movement)
--  * Atmosphere / ColorCorrection / Bloom / SunRays blended between phase presets
--  * Blood Moon override that fades in over the night
--  * per-biome weather overlay + camera-following particles (rain, ash, fireflies)

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local DayNight = require(Shared.Config.DayNight)
local Clock = require(Shared.Modules.DayNightClock)

local Controllers = script.Parent
local State = require(Controllers.State)
local AudioController = require(Controllers.AudioController)

local LightingController = {}

local Presets = DayNight.Presets
local WeatherTypes = DayNight.Weather.Types

local atmosphere: Atmosphere
local grade: ColorCorrectionEffect
local bloom: BloomEffect
local sunRays: SunRaysEffect

local bloodWeight = 0 -- 0..1, moves at a steady rate toward the Blood Moon flag (eased when used)
-- v145 Blood Moon: the moon itself turns deep red over ~45 s at nightfall and back over ~30 s after.
-- A copy of the sky's own moon texture, tinted red, is drawn exactly over the real moon (same
-- direction, same angular size) with a faint red halo. One BillboardGui, no lights.
local BLOOD_RISE = DayNight.BloodMoon.BlendSeconds or 45
local BLOOD_FALL = 30
local MOON_DIST = 1500
local moonFx: { Part: Part, Gui: BillboardGui, Moon: ImageLabel, Halo: ImageLabel }? = nil
local function smooth01(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
-- v113 Deep Mines: inside the cave the sky is gone. Dim ambient, short spooky fog and strong
-- bloom so the ore veins, crystals and lanterns glow.
local Mining = require(Shared.Config.Mining)
local caveWeight = 0
local caveTint = Color3.fromRGB(128, 116, 150)
-- v118: much darker - the headlamp is what you see by. Ambient is only a faint tint of the cave's
-- colour (enough to make out the walls nearby), the far end of a tunnel fades to black, and the
-- crystals, ore veins, mushrooms and camp lanterns are the bright spots.
local CAVE_DIM = 0.2 -- cave Ambient (Config.Mining) x this
local CAVE = {
	Ambient = Color3.fromRGB(26, 23, 30),
	OutdoorAmbient = Color3.fromRGB(14, 12, 18),
	Brightness = 0,
	ExposureCompensation = 0,
	EnvironmentDiffuseScale = 0.04,
	EnvironmentSpecularScale = 0.35,
	-- (the Atmosphere is lit by the sky, so underground it glowed sky-blue: it fades out on the way
	-- down and the cave uses plain black distance fog instead - see apply())
	Atmosphere = { Density = 0, Offset = 0, Color = Color3.fromRGB(10, 9, 14), Decay = Color3.fromRGB(4, 4, 6), Glare = 0, Haze = 0 },
	ColorCorrection = { Brightness = -0.02, Contrast = 0.2, Saturation = -0.05, TintColor = Color3.fromRGB(228, 222, 240) },
	-- v145: was 1.4 / 34 / 0.78 - every crystal, ore vein and lantern washed the tunnel white
	Bloom = { Intensity = 0.7, Size = 24, Threshold = 1.2 },
	SunRays = { Intensity = 0, Spread = 0.3 },
}
local weather = { Density = 0, Haze = 0, Saturation = 0 } -- smoothed overlay
local currentWeatherName = "Clear"

-- Per-biome look (Config.Biomes[*].Look), smoothed so crossing a border fades over ~3 s.
-- This runs on each player's own client, so everyone sees the biome THEY are in.
local Biomes = require(Shared.Config.Biomes).List
local LOOK_KEYS = { "Blend", "Density", "Haze", "Glare", "Saturation", "Contrast" }
local look = {
	Tint = Vector3.new(1, 1, 1),
	AtmosColor = Color3.fromRGB(200, 200, 200),
	Blend = 0, Density = 0, Haze = 0, Glare = 0, Saturation = 0, Contrast = 0,
}
local lookBiome = ""

local function luminance(c: Color3): number
	return c.R * 0.3 + c.G * 0.59 + c.B * 0.11
end

-- `target` recolored to the brightness of `like` (keeps night dark, day bright).
local function matchBrightness(target: Color3, like: Color3, gain: number?): Color3
	local lt, ll = luminance(target), luminance(like)
	if lt < 0.001 then
		return like
	end
	local k = ll / lt * (gain or 1)
	return Color3.new(math.clamp(target.R * k, 0, 1), math.clamp(target.G * k, 0, 1), math.clamp(target.B * k, 0, 1))
end

local function tintColor(c: Color3, t: Vector3): Color3
	return Color3.new(math.clamp(c.R * t.X, 0, 1), math.clamp(c.G * t.Y, 0, 1), math.clamp(c.B * t.Z, 0, 1))
end

local function stepLook(step: number)
	local def = Biomes[State.Biome or ""] or Biomes.Outpost
	local target = if caveWeight > 0.5 then {} else (def.Look or {}) -- no lava-red tint down in the mines
	local a = math.min(1, step / 1.2)
	look.Tint = look.Tint:Lerp(target.Tint or Vector3.new(1, 1, 1), a)
	look.AtmosColor = look.AtmosColor:Lerp(target.AtmosColor or Color3.fromRGB(200, 200, 200), a)
	for _, k in LOOK_KEYS do
		look[k] += ((target[k] or 0) - look[k]) * a
	end
end

local fx = {} :: {
	Anchor: Part,
	FireflyVolume: Part,
	Rain: ParticleEmitter,
	Ash: ParticleEmitter,
	Snow: ParticleEmitter,
	Fireflies: ParticleEmitter,
	BiomeFX: ParticleEmitter,
	GroundVol: Part,
	Fog: ParticleEmitter,
	Heat: ParticleEmitter,
	Party: Part,
	Confetti: { ParticleEmitter },
	Wind: Part,
	WindNear: Part,
	Streaks: ParticleEmitter,
	Gusts: ParticleEmitter,
	Flakes: ParticleEmitter,
	AshStreaks: ParticleEmitter,
	EmberStreaks: ParticleEmitter,
	AshGusts: ParticleEmitter,
	AshFlakes: ParticleEmitter,
	Sparks: ParticleEmitter,
}

-- v117 biome atmosphere: swamp fog (thicker air + ground fog), Magma heat (haze + shimmer);
-- fireflies swarm thicker in the green biomes at night. (v118: forest god rays removed)
local ATMOS = {
	-- v123: low mist rolling through the jungle and along the river
	Fernwood = { Fireflies = 2, Fog = 0.5 },
	Riverbend = { Fireflies = 0.8, Fog = 0.45 }, -- v124 Shipwreck Bay: a thin sea mist over the lagoons
	-- v122: Mirelight is the Ice Age now (no swamp fog); Candy and Toy get no fireflies
	Mirelight = { Fireflies = 0.6 },
	TarPits = { Fireflies = 0.5 },
	Redstone = { Fireflies = 0.3, Confetti = 1 }, -- v124: party confetti always drifting down
	Cinder = { Haze = 1, Heat = 1 },
}
local atmos = { Density = 0, Haze = 0, Fog = 0, Heat = 0, Confetti = 0 }
local WIND_BASE = math.rad(200) -- the blizzard blows mostly from the north-east (it swings and gusts)
local windOn = false
-- Blending helpers -------------------------------------------------------------------

local function lerp(a: any, b: any, t: number): any
	if typeof(a) == "number" then
		return a + (b - a) * t
	elseif typeof(a) == "Color3" then
		return a:Lerp(b, t)
	end
	return if t < 0.5 then a else b
end

-- Blend two preset tables (recursing into sub-tables like Atmosphere).
local function blend(a: { [string]: any }, b: { [string]: any }, t: number): { [string]: any }
	local out = {}
	for key, value in a do
		if type(value) == "table" then
			out[key] = blend(value, b[key], t)
		else
			out[key] = lerp(value, b[key], t)
		end
	end
	return out
end

local function findOrCreate(className: string, name: string): any
	local existing = Lighting:FindFirstChild(name) or Lighting:FindFirstChildOfClass(className)
	if existing then
		existing.Name = name
		return existing
	end
	local inst = Instance.new(className)
	inst.Name = name
	inst.Parent = Lighting
	return inst
end

-- Particles ----------------------------------------------------------------------------

-- v119: original sprites (Config.VfxTextures) instead of Roblox's stock particle textures
local T = require(Shared.Config.VfxTextures)
local GLOW = T.Glow
local SMOKE = T.Smoke -- Grid4x4 flipbook

local function smokeFlipbook(e: ParticleEmitter)
	e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
end

-- Ambient particle styles for Config.Biomes[*].Look.Particles
local BIOME_PARTICLES = {
	Dust = { Color = Color3.fromRGB(235, 190, 140), Size = 0.12, Speed = { 1, 3 }, Accel = Vector3.new(2.5, 0, 0.8), Glow = 0, Life = { 4, 7 }, Rate = 70 },
	Pollen = { Color = Color3.fromRGB(230, 240, 150), Size = 0.1, Speed = { 0.3, 1 }, Accel = Vector3.new(0.3, 0.15, 0), Glow = 0.4, Life = { 5, 8 }, Rate = 35 },
	Spores = { Color = Color3.fromRGB(150, 255, 190), Size = 0.14, Speed = { 0.2, 0.8 }, Accel = Vector3.new(0, 0.25, 0), Glow = 1, Life = { 5, 9 }, Rate = 45 },
	Embers = { Color = Color3.fromRGB(255, 120, 40), Size = 0.13, Speed = { 1, 3 }, Accel = Vector3.new(0.6, 2.2, 0), Glow = 1, Life = { 2, 4 }, Rate = 60 },
	Motes = { Color = Color3.fromRGB(210, 230, 255), Size = 0.09, Speed = { 0.2, 0.7 }, Accel = Vector3.new(0, 0.1, 0), Glow = 0.6, Life = { 5, 8 }, Rate = 25 },
	-- v122 fantasy biomes
	Sugar = { Color = Color3.fromRGB(255, 214, 232), Size = 0.1, Speed = { 0.2, 0.8 }, Accel = Vector3.new(0.2, 0.12, 0), Glow = 0.8, Life = { 5, 8 }, Rate = 30 },
	Confetti = { Color = Color3.fromRGB(255, 236, 190), Size = 0.08, Speed = { 0.2, 0.6 }, Accel = Vector3.new(0.1, 0.08, 0.1), Glow = 0.5, Life = { 5, 8 }, Rate = 18 },
	Snowflakes = { Color = Color3.fromRGB(246, 250, 255), Size = 0.13, Speed = { 0.3, 1 }, Accel = Vector3.new(0.4, -1.4, 0.2), Glow = 0.3, Life = { 5, 8 }, Rate = 45 },
}

local function buildParticles()
	local anchor = Instance.new("Part")
	anchor.Name = "PH_AmbientFX"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(90, 1, 90)
	anchor.Parent = workspace.CurrentCamera

	local rain = Instance.new("ParticleEmitter")
	rain.Name = "Rain"
	rain.Texture = T.Spark
	rain.Color = ColorSequence.new(Color3.fromRGB(190, 210, 230))
	rain.LightEmission = 0.2
	rain.LightInfluence = 0.7
	rain.Transparency = NumberSequence.new(0.5)
	rain.Size = NumberSequence.new(0.22)
	rain.Squash = NumberSequence.new(-1.5) -- stretch into streaks
	rain.Orientation = Enum.ParticleOrientation.VelocityParallel
	rain.EmissionDirection = Enum.NormalId.Bottom
	rain.Speed = NumberRange.new(90, 110)
	rain.Lifetime = NumberRange.new(0.6, 0.8)
	rain.Rate = 0
	rain.Parent = anchor

	local ash = Instance.new("ParticleEmitter")
	ash.Name = "Ash"
	ash.Texture = T.Debris
	ash.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2
	ash.FlipbookMode = Enum.ParticleFlipbookMode.Random
	ash.FlipbookFramerate = NumberRange.new(0.5, 1)
	ash.Color = ColorSequence.new(Color3.fromRGB(70, 66, 62))
	ash.LightInfluence = 1
	ash.Transparency = NumberSequence.new(0.3)
	ash.Size = NumberSequence.new(0.22)
	ash.EmissionDirection = Enum.NormalId.Bottom
	ash.Speed = NumberRange.new(6, 10)
	ash.SpreadAngle = Vector2.new(40, 40)
	ash.RotSpeed = NumberRange.new(-90, 90)
	ash.Lifetime = NumberRange.new(4, 6)
	ash.Rate = 0
	ash.Parent = anchor

	-- v122: Ice Age snowfall (weather "Snow")
	local snow = Instance.new("ParticleEmitter")
	snow.Name = "Snow"
	snow.Texture = GLOW
	snow.Color = ColorSequence.new(Color3.fromRGB(250, 252, 255))
	snow.LightEmission = 0.3
	snow.LightInfluence = 0.6
	snow.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.15), NumberSequenceKeypoint.new(0.85, 0.2), NumberSequenceKeypoint.new(1, 1) })
	snow.Size = NumberSequence.new(0.35)
	snow.EmissionDirection = Enum.NormalId.Bottom
	snow.Speed = NumberRange.new(5, 8)
	snow.SpreadAngle = Vector2.new(25, 25)
	snow.Acceleration = Vector3.new(1.2, 0, 0.6)
	snow.Lifetime = NumberRange.new(5, 7)
	snow.Rate = 0
	snow.Parent = anchor
	fx.Snow = snow

	-- v123: Ice Age blizzard. A wall of wind-driven snow upwind of the camera (streaks + big gusting
	-- clouds), and fast flakes right round the camera, all blowing along the wind (see update())
	local wind = Instance.new("Part")
	wind.Name = "PH_BlizzardVolume"
	wind.Anchored = true
	wind.CanCollide = false
	wind.CanQuery = false
	wind.CanTouch = false
	wind.Transparency = 1
	wind.Size = Vector3.new(110, 46, 8)
	wind.Parent = workspace.CurrentCamera
	local streaks = Instance.new("ParticleEmitter")
	streaks.Name = "BlizzardStreaks"
	streaks.Texture = GLOW
	streaks.Color = ColorSequence.new(Color3.fromRGB(248, 251, 255))
	streaks.LightEmission = 0.35
	streaks.LightInfluence = 0.5
	streaks.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0.15), NumberSequenceKeypoint.new(0.85, 0.3), NumberSequenceKeypoint.new(1, 1) })
	streaks.Size = NumberSequence.new(0.3)
	streaks.Squash = NumberSequence.new(-1.4) -- stretched into wind streaks
	streaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	streaks.EmissionDirection = Enum.NormalId.Front
	streaks.Speed = NumberRange.new(70, 105)
	streaks.SpreadAngle = Vector2.new(10, 16)
	streaks.Acceleration = Vector3.new(0, -8, 0)
	streaks.Lifetime = NumberRange.new(0.9, 1.4)
	streaks.Shape = Enum.ParticleEmitterShape.Box
	streaks.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	streaks.Rate = 0
	streaks.Parent = wind
	local gusts = Instance.new("ParticleEmitter")
	gusts.Name = "BlizzardGusts"
	gusts.Texture = SMOKE
	smokeFlipbook(gusts)
	gusts.Color = ColorSequence.new(Color3.fromRGB(236, 244, 252))
	gusts.LightInfluence = 0.9
	gusts.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.72), NumberSequenceKeypoint.new(0.7, 0.8), NumberSequenceKeypoint.new(1, 1) })
	gusts.Size = NumberSequence.new(14, 30)
	gusts.EmissionDirection = Enum.NormalId.Front
	gusts.Speed = NumberRange.new(38, 58)
	gusts.SpreadAngle = Vector2.new(8, 10)
	gusts.RotSpeed = NumberRange.new(-20, 20)
	gusts.Rotation = NumberRange.new(0, 360)
	gusts.Lifetime = NumberRange.new(2.2, 3.2)
	gusts.Shape = Enum.ParticleEmitterShape.Box
	gusts.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	gusts.Rate = 0
	gusts.Parent = wind
	local near = Instance.new("Part")
	near.Name = "PH_BlizzardNear"
	near.Anchored = true
	near.CanCollide = false
	near.CanQuery = false
	near.CanTouch = false
	near.Transparency = 1
	near.Size = Vector3.new(26, 14, 4)
	near.Parent = workspace.CurrentCamera
	local flakes = Instance.new("ParticleEmitter")
	flakes.Name = "BlizzardFlakes"
	flakes.Texture = GLOW
	flakes.Color = ColorSequence.new(Color3.fromRGB(252, 253, 255))
	flakes.LightEmission = 0.3
	flakes.LightInfluence = 0.5
	flakes.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.05), NumberSequenceKeypoint.new(1, 0.6) })
	flakes.Size = NumberSequence.new(0.5)
	flakes.EmissionDirection = Enum.NormalId.Front
	flakes.Speed = NumberRange.new(45, 65)
	flakes.SpreadAngle = Vector2.new(14, 20)
	flakes.RotSpeed = NumberRange.new(-180, 180)
	flakes.Lifetime = NumberRange.new(0.45, 0.7)
	flakes.Shape = Enum.ParticleEmitterShape.Box
	flakes.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	flakes.Rate = 0
	flakes.Parent = near
	fx.Wind, fx.WindNear, fx.Streaks, fx.Gusts, fx.Flakes = wind, near, streaks, gusts, flakes

	-- v133: Magma ash storm (weather "AshStorm"): the same wind volumes carry dark ash streaks, glowing
	-- ember streaks and rolling red-brown smoke, with ash flakes and sparks flying right past the camera
	local function variant(from: ParticleEmitter, name: string, parent: Instance, props: { [string]: any }): ParticleEmitter
		local e = from:Clone()
		e.Name = name
		for k, v in props do
			(e :: any)[k] = v
		end
		e.Rate = 0
		e.Parent = parent
		return e
	end
	fx.AshStreaks = variant(streaks, "AshStreaks", wind, {
		Color = ColorSequence.new(Color3.fromRGB(84, 74, 80)), LightEmission = 0, LightInfluence = 0.8,
		Size = NumberSequence.new(0.28), Speed = NumberRange.new(55, 85),
	})
	fx.EmberStreaks = variant(streaks, "EmberStreaks", wind, {
		Color = ColorSequence.new(Color3.fromRGB(255, 170, 70), Color3.fromRGB(255, 80, 30)), LightEmission = 1, LightInfluence = 0,
		Brightness = 2, Size = NumberSequence.new(0.2), Speed = NumberRange.new(45, 70),
	})
	fx.AshGusts = variant(gusts, "AshGusts", wind, {
		Color = ColorSequence.new(Color3.fromRGB(132, 80, 64), Color3.fromRGB(78, 62, 66)), LightInfluence = 0.8,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.68), NumberSequenceKeypoint.new(0.7, 0.78), NumberSequenceKeypoint.new(1, 1) }),
	})
	fx.AshFlakes = variant(flakes, "AshFlakes", near, {
		Color = ColorSequence.new(Color3.fromRGB(96, 86, 92)), LightEmission = 0, LightInfluence = 0.7, Size = NumberSequence.new(0.42),
	})
	fx.Sparks = variant(flakes, "EmberSparks", near, {
		Color = ColorSequence.new(Color3.fromRGB(255, 190, 90), Color3.fromRGB(255, 90, 30)), LightEmission = 1, LightInfluence = 0,
		Brightness = 2.5, Size = NumberSequence.new(0.26),
	})

	local fireflies = Instance.new("ParticleEmitter")
	fireflies.Name = "Fireflies"
	fireflies.Texture = GLOW
	fireflies.Color = ColorSequence.new(Color3.fromRGB(210, 255, 120))
	fireflies.LightEmission = 1
	fireflies.LightInfluence = 0
	fireflies.Brightness = 3
	fireflies.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.1),
		NumberSequenceKeypoint.new(0.7, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	fireflies.Size = NumberSequence.new(0.42)
	fireflies.EmissionDirection = Enum.NormalId.Top
	fireflies.Speed = NumberRange.new(0.5, 1.5)
	fireflies.SpreadAngle = Vector2.new(180, 180)
	fireflies.Acceleration = Vector3.new(0, 0.2, 0)
	fireflies.Lifetime = NumberRange.new(3, 5)
	fireflies.Rate = 0
	fireflies.Shape = Enum.ParticleEmitterShape.Box
	fireflies.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume

	-- Fireflies float around head height, so they get their own volume.
	local volume = Instance.new("Part")
	volume.Name = "PH_FireflyVolume"
	volume.Anchored = true
	volume.CanCollide = false
	volume.CanQuery = false
	volume.CanTouch = false
	volume.Transparency = 1
	volume.Size = Vector3.new(70, 10, 70)
	volume.Parent = workspace.CurrentCamera
	fireflies.Parent = volume
	fx.FireflyVolume = volume

	-- per-biome ambient particles, floating around the player (configured on biome change)
	local biomeFx = Instance.new("ParticleEmitter")
	biomeFx.Name = "BiomeFX"
	biomeFx.Texture = GLOW
	biomeFx.LightInfluence = 0.4
	biomeFx.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.35),
		NumberSequenceKeypoint.new(0.75, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	biomeFx.SpreadAngle = Vector2.new(180, 180)
	biomeFx.RotSpeed = NumberRange.new(-40, 40)
	biomeFx.Shape = Enum.ParticleEmitterShape.Box
	biomeFx.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	biomeFx.Rate = 0
	biomeFx.Parent = volume

	-- v117: low swamp fog rolling along the ground, and heat shimmer rising off hot ground
	local groundVol = Instance.new("Part")
	groundVol.Name = "PH_GroundFxVolume"
	groundVol.Anchored = true
	groundVol.CanCollide = false
	groundVol.CanQuery = false
	groundVol.CanTouch = false
	groundVol.Transparency = 1
	groundVol.Size = Vector3.new(110, 2, 110)
	groundVol.Parent = workspace.CurrentCamera
	local fog = Instance.new("ParticleEmitter")
	fog.Name = "SwampFog"
	fog.Texture = SMOKE
	smokeFlipbook(fog)
	fog.Color = ColorSequence.new(Color3.fromRGB(190, 205, 190))
	fog.LightInfluence = 0.8
	fog.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, 0.82), NumberSequenceKeypoint.new(0.7, 0.85), NumberSequenceKeypoint.new(1, 1) })
	fog.Size = NumberSequence.new(14, 22)
	fog.Speed = NumberRange.new(0.5, 1.5)
	fog.SpreadAngle = Vector2.new(180, 10)
	fog.RotSpeed = NumberRange.new(-6, 6)
	fog.Rotation = NumberRange.new(0, 360)
	fog.Lifetime = NumberRange.new(9, 14)
	fog.Shape = Enum.ParticleEmitterShape.Box
	fog.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	fog.Rate = 0
	fog.Parent = groundVol
	local heat = Instance.new("ParticleEmitter")
	heat.Name = "HeatHaze"
	heat.Texture = SMOKE
	smokeFlipbook(heat)
	heat.Color = ColorSequence.new(Color3.fromRGB(255, 200, 160))
	heat.LightEmission = 0.3
	heat.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.9), NumberSequenceKeypoint.new(1, 1) })
	heat.Size = NumberSequence.new(3, 7)
	heat.Speed = NumberRange.new(3, 6)
	heat.EmissionDirection = Enum.NormalId.Top
	heat.SpreadAngle = Vector2.new(8, 8)
	heat.Squash = NumberSequence.new(-1.5) -- tall wavering columns
	heat.Lifetime = NumberRange.new(1.5, 2.5)
	heat.Shape = Enum.ParticleEmitterShape.Box
	heat.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	heat.Rate = 0
	heat.Parent = groundVol
	fx.GroundVol, fx.Fog, fx.Heat = groundVol, fog, heat

	-- v124: Toy Box party confetti: bright paper bits fluttering down all round you (one emitter per
	-- colour, so every piece keeps its colour)
	local party = Instance.new("Part")
	party.Name = "PH_ConfettiVolume"
	party.Anchored = true
	party.CanCollide = false
	party.CanQuery = false
	party.CanTouch = false
	party.Transparency = 1
	party.Size = Vector3.new(120, 2, 120)
	party.Parent = workspace.CurrentCamera
	fx.Party = party
	fx.Confetti = {}
	for _, c in { Color3.fromRGB(255, 80, 90), Color3.fromRGB(255, 214, 60), Color3.fromRGB(70, 150, 255), Color3.fromRGB(90, 220, 120), Color3.fromRGB(240, 120, 255), Color3.fromRGB(255, 150, 60) } do
		local e = Instance.new("ParticleEmitter")
		e.Name = "Confetti"
		e.Texture = T.Shards
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2
		e.FlipbookMode = Enum.ParticleFlipbookMode.Random
		e.FlipbookFramerate = NumberRange.new(1, 2)
		e.Color = ColorSequence.new(c)
		e.LightEmission = 0.15
		e.LightInfluence = 0.6
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.08, 0), NumberSequenceKeypoint.new(0.85, 0), NumberSequenceKeypoint.new(1, 1) })
		e.Size = NumberSequence.new(0.55)
		e.Squash = NumberSequence.new(0.45) -- little paper strips
		e.EmissionDirection = Enum.NormalId.Bottom
		e.Speed = NumberRange.new(2, 5)
		e.SpreadAngle = Vector2.new(60, 60)
		e.Acceleration = Vector3.new(0.8, -3.5, 0.4)
		e.Drag = 0.6
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-260, 260) -- tumbling
		e.Lifetime = NumberRange.new(7, 10)
		e.Shape = Enum.ParticleEmitterShape.Box
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		e.Rate = 0
		e.Parent = party
		table.insert(fx.Confetti, e)
	end

	fx.Anchor = anchor
	fx.Rain = rain
	fx.Ash = ash
	fx.Fireflies = fireflies
	fx.BiomeFX = biomeFx
end

local function buildMoonTint()
	local sky = Lighting:FindFirstChildOfClass("Sky")
	local p = Instance.new("Part")
	p.Name = "PH_BloodMoon"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.one
	p.Parent = workspace.CurrentCamera
	local gui = Instance.new("BillboardGui")
	gui.Name = "MoonTint"
	gui.Adornee = p
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false -- hills and trees still hide it, like the real moon
	gui.Enabled = false
	gui.Parent = p
	local halo = Instance.new("ImageLabel")
	halo.Name = "Halo"
	halo.BackgroundTransparency = 1
	halo.Image = GLOW
	halo.ImageColor3 = Color3.fromRGB(200, 34, 26)
	halo.ImageTransparency = 1
	halo.AnchorPoint = Vector2.new(0.5, 0.5)
	halo.Position = UDim2.fromScale(0.5, 0.5)
	halo.Size = UDim2.fromScale(1, 1)
	halo.Parent = gui
	local moon = Instance.new("ImageLabel")
	moon.Name = "Moon"
	moon.BackgroundTransparency = 1
	moon.Image = if sky and sky.MoonTextureId ~= "" then sky.MoonTextureId else GLOW
	moon.ImageColor3 = Color3.fromRGB(196, 28, 22)
	moon.ImageTransparency = 1
	moon.AnchorPoint = Vector2.new(0.5, 0.5)
	moon.Position = UDim2.fromScale(0.5, 0.5)
	moon.Size = UDim2.fromScale(1 / 2.6, 1 / 2.6) -- the gui is 2.6x the moon (room for the halo)
	moon.ZIndex = 2
	moon.Parent = gui
	moonFx = { Part = p, Gui = gui, Moon = moon, Halo = halo }
end

-- every frame: keep the red moon on the real one; `w` 0..1 is how far the Blood Moon has come
local function updateMoonTint(camPos: Vector3, w: number)
	local fx = moonFx
	if not fx then
		return
	end
	local dir = Lighting:GetMoonDirection()
	local show = w > 0.002 and dir.Y > -0.05 and caveWeight < 0.5
	fx.Gui.Enabled = show
	if not show then
		return
	end
	local sky = Lighting:FindFirstChildOfClass("Sky")
	local angular = if sky then sky.MoonAngularSize else 11
	local diameter = 2 * MOON_DIST * math.tan(math.rad(angular) / 2)
	fx.Gui.Size = UDim2.fromScale(diameter * 2.6, diameter * 2.6)
	fx.Part.CFrame = CFrame.new(camPos + dir * MOON_DIST)
	fx.Moon.ImageTransparency = 1 - 0.88 * w -- the moon turns deep red
	fx.Halo.ImageTransparency = 1 - 0.32 * w -- a soft red glow around it, never blinding
end

-- Update -------------------------------------------------------------------------------

local function apply(preset: { [string]: any })
	Lighting.Ambient = tintColor(preset.Ambient, look.Tint)
	Lighting.OutdoorAmbient = tintColor(preset.OutdoorAmbient, look.Tint)
	Lighting.Brightness = preset.Brightness
	Lighting.ExposureCompensation = preset.ExposureCompensation + (if State.NightVision then 1.6 else 0)
	Lighting.EnvironmentDiffuseScale = preset.EnvironmentDiffuseScale
	Lighting.EnvironmentSpecularScale = preset.EnvironmentSpecularScale

	local a = preset.Atmosphere
	local blendAmt = math.clamp(look.Blend, 0, 1)
	-- v118 caves: no Atmosphere underground (it's lit by the sky -> blue glow); black fog instead,
	-- so tunnels fade into darkness a little past the headlamp
	local surface = 1 - caveWeight
	if caveWeight > 0.85 then
		atmosphere.Parent = nil
		Lighting.FogColor = Color3.new(0, 0, 0):Lerp(caveTint, 0.04)
		Lighting.FogStart = 20
		Lighting.FogEnd = 160
	else
		atmosphere.Parent = Lighting
		Lighting.FogEnd = 100000
	end
	atmosphere.Density = math.clamp(a.Density + (weather.Density + look.Density + atmos.Density) * surface, 0, 1)
	atmosphere.Offset = a.Offset
	atmosphere.Color = a.Color:Lerp(matchBrightness(look.AtmosColor, a.Color, 1.05), blendAmt)
	atmosphere.Decay = a.Decay:Lerp(matchBrightness(look.AtmosColor, a.Decay, 0.95), blendAmt * 0.8)
	atmosphere.Glare = math.clamp(a.Glare + look.Glare, 0, 10)
	atmosphere.Haze = math.clamp(a.Haze + (weather.Haze + look.Haze + atmos.Haze) * surface, 0, 10)

	local c = preset.ColorCorrection
	grade.Brightness = c.Brightness
	grade.Contrast = c.Contrast + look.Contrast
	grade.Saturation = c.Saturation + weather.Saturation + look.Saturation
	grade.TintColor = tintColor(c.TintColor, look.Tint)

	bloom.Intensity = preset.Bloom.Intensity
	bloom.Size = preset.Bloom.Size
	bloom.Threshold = preset.Bloom.Threshold

	sunRays.Intensity = preset.SunRays.Intensity
	sunRays.Spread = preset.SunRays.Spread
end

local function currentWeather(): string
	local name = ReplicatedStorage:GetAttribute(`WX_{State.Biome}`)
	if type(name) == "string" and WeatherTypes[name] then
		return name
	end
	return "Clear"
end

local accumulator = 0
local fireflyK = 0
local function update(dt: number)
	local cycleTime = Clock.GetCycleTime()
	Lighting.ClockTime = Clock.GetClockTime(cycleTime)

	-- Camera-following particles
	local cameraPos = workspace.CurrentCamera.CFrame.Position
	fx.Anchor.CFrame = CFrame.new(cameraPos + Vector3.new(0, 28, 0))
	fx.FireflyVolume.CFrame = CFrame.new(cameraPos + Vector3.new(0, -3, 0))
	local me = Players.LocalPlayer.Character
	local myRoot = me and me:FindFirstChild("HumanoidRootPart") :: BasePart?
	fx.GroundVol.CFrame = CFrame.new(if myRoot then myRoot.Position - Vector3.new(0, 2.5, 0) else cameraPos - Vector3.new(0, 8, 0))
	fx.Party.CFrame = CFrame.new(cameraPos + Vector3.new(0, 24, 0))
	updateMoonTint(cameraPos, LightingController.BloodMoonAmount or 0)
	-- v123 blizzard: the wind swings slowly round and gusts; the wall of snow sits upwind of the
	-- camera, so it blows past (and into) you
	do
		local t = os.clock()
		local ang = WIND_BASE + 0.35 * math.sin(t * 0.13) + 0.18 * math.sin(t * 0.41)
		local dir = Vector3.new(math.cos(ang), -0.1, math.sin(ang)).Unit
		local up = cameraPos + Vector3.new(0, 3, 0)
		local p = up - dir * 42
		fx.Wind.CFrame = CFrame.lookAt(p, p + dir)
		local q = up - dir * 13
		fx.WindNear.CFrame = CFrame.lookAt(q, q + dir)
	end

	accumulator += dt
	if accumulator < 0.1 then
		return -- presets change slowly; 10 Hz is plenty
	end
	local step = accumulator
	accumulator = 0

	local info = Clock.GetPhaseInfo(cycleTime)
	local fromName, toName, t = Clock.GetPresetBlend(cycleTime)
	local preset = blend(Presets[fromName], Presets[toName], t)

	-- Blood Moon replaces whatever part of the blend is "Night". v145: it comes in at a steady pace
	-- (eased at both ends) instead of an exponential jump in the first seconds, and leaves the same way.
	local nightness = (fromName == "Night" and 1 - t or 0) + (toName == "Night" and t or 0)
	local bloodTarget = if Clock.IsBloodMoon() then 1 else 0
	if bloodTarget > bloodWeight then
		bloodWeight = math.min(bloodTarget, bloodWeight + step / BLOOD_RISE)
	else
		bloodWeight = math.max(bloodTarget, bloodWeight - step / BLOOD_FALL)
	end
	local bloodAmount = smooth01(bloodWeight) * nightness
	LightingController.BloodMoonAmount = bloodAmount
	if bloodAmount > 0.001 then
		preset = blend(preset, Presets.BloodMoon, bloodAmount)
	end

	-- Weather overlay
	local weatherName = currentWeather()
	if weatherName ~= currentWeatherName then
		currentWeatherName = weatherName
		AudioController.SetRain(weatherName == "Rain")
	end
	local def = WeatherTypes[weatherName]
	local wa = math.min(1, step / DayNight.Weather.BlendSeconds * 3)
	weather.Density += ((def.AtmosphereDensityAdd or 0) - weather.Density) * wa
	weather.Haze += ((def.HazeAdd or 0) - weather.Haze) * wa
	weather.Saturation += ((def.SaturationAdd or 0) - weather.Saturation) * wa

	-- Deep Mines overlay (fades in over ~1.5 s as you walk down the ramp)
	local caveHere = Mining.CaveAt(cameraPos)
	local inCave = caveHere ~= nil
	caveWeight += ((if inCave then 1 else 0) - caveWeight) * math.min(1, step * 1.4)
	-- v114: every cave has its own light colour (mossy green, grotto blue, magma red...)
	if caveHere and caveHere.Ambient then
		caveTint = caveTint:Lerp(caveHere.Ambient, math.min(1, step * 1.5))
		local t = caveTint
		local black = Color3.new(0, 0, 0)
		CAVE.Ambient = black:Lerp(t, CAVE_DIM)
		CAVE.OutdoorAmbient = black:Lerp(t, CAVE_DIM * 0.55)
		CAVE.Atmosphere.Color = black:Lerp(t, 0.08)
		CAVE.Atmosphere.Decay = black:Lerp(t, 0.03)
		CAVE.ColorCorrection.TintColor = Color3.new(1, 1, 1):Lerp(t, 0.15)
	end
	if caveWeight > 0.001 then
		preset = blend(preset, CAVE, caveWeight)
	end
	LightingController.InCave = caveWeight > 0.5

	stepLook(step)
	-- v117 biome atmosphere (none of it down in the mines, except the Magma Depths' heat)
	do
		local want = if caveWeight > 0.5 then {} else (ATMOS[State.Biome or ""] or {})
		if caveHere and caveHere.Id == "MagmaDepths" then
			want = { Heat = 1 }
		end
		local k = math.min(1, step / 2.5)
		for key, v in atmos do
			local target = want[key] or 0
			atmos[key] = v + (target - v) * k
		end
	end
	apply(preset)

	-- Particles (no rain or ash falling through the cave roof)
	local open = caveWeight < 0.5
	fx.Rain.Rate = if open and def.Particles == "Rain" then 900 else 0
	local ashStorm = open and def.Particles == "AshStorm"
	fx.Ash.Rate = if ashStorm then 90 elseif open and def.Particles == "Ash" then 120 else 0
	local blizzard = open and def.Particles == "Blizzard"
	local gust = 0.7 + 0.3 * math.sin(os.clock() * 0.6) * math.sin(os.clock() * 0.23 + 1)
	fx.Snow.Rate = if open and (def.Particles == "Snow" or blizzard) then 260 else 0
	fx.Streaks.Rate = if blizzard then 850 * gust else 0
	fx.Gusts.Rate = if blizzard then 12 * gust else 0
	fx.Flakes.Rate = if blizzard then 160 * gust else 0
	-- v133 the Magma ash storm (fewer, darker streaks than the snow, with sparks in them)
	fx.AshStreaks.Rate = if ashStorm then 520 * gust else 0
	fx.EmberStreaks.Rate = if ashStorm then 45 * gust else 0
	fx.AshGusts.Rate = if ashStorm then 11 * gust else 0
	fx.AshFlakes.Rate = if ashStorm then 110 * gust else 0
	fx.Sparks.Rate = if ashStorm then 24 * gust else 0
	local windy = blizzard or ashStorm
	if windy ~= windOn then
		windOn = windy
		AudioController.SetWind(windy)
	end
	local fly = (ATMOS[State.Biome or ""] or {}).Fireflies or 1
	-- (v145: fades in and out over ~20 s instead of switching on at the phase change)
	local flyTarget = if open and DayNight.Fireflies.Phases[info.Name] then 1 else 0
	fireflyK += (flyTarget - fireflyK) * math.min(1, step / 7)
	fx.Fireflies.Rate = DayNight.Fireflies.Rate * fly * fireflyK
	fx.Fog.Rate = 3 * atmos.Fog
	fx.Heat.Rate = 22 * atmos.Heat
	local confettiRate = if open then 24 * atmos.Confetti else 0
	for _, e in fx.Confetti do
		e.Rate = confettiRate
	end

	-- biome ambient particles (dust, spores, embers...)
	if State.Biome ~= lookBiome then
		lookBiome = State.Biome or ""
		local biomeDef = Biomes[lookBiome]
		local kind = biomeDef and biomeDef.Look and biomeDef.Look.Particles
		local p = BIOME_PARTICLES[kind or ""]
		local e = fx.BiomeFX
		if p then
			e.Color = ColorSequence.new(p.Color)
			e.Size = NumberSequence.new(p.Size * 2.2) -- soft glow sprite: the bright core is ~half its size
			e.Speed = NumberRange.new(p.Speed[1], p.Speed[2])
			e.Acceleration = p.Accel
			e.LightEmission = p.Glow
			e.Brightness = 1 + p.Glow * 2
			e.Lifetime = NumberRange.new(p.Life[1], p.Life[2])
			e.Rate = p.Rate
		else
			e.Rate = 0
		end
	end
end

function LightingController.Init()
	atmosphere = findOrCreate("Atmosphere", "PH_Atmosphere")
	grade = findOrCreate("ColorCorrectionEffect", "PH_Grade")
	bloom = findOrCreate("BloomEffect", "PH_Bloom")
	sunRays = findOrCreate("SunRaysEffect", "PH_SunRays")
	grade.Enabled, bloom.Enabled, sunRays.Enabled = true, true, true

	buildParticles()
	buildMoonTint()
	RunService.RenderStepped:Connect(update)
end

return LightingController
