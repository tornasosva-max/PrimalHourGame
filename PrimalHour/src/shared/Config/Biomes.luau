-- Biomes of the Valley of Ashfall. Tier rises with distance from the outpost.
-- Center/Radius (studs, X/Z) drive terrain generation, biome lookup and the map.
-- The valley spans -1200..1200 on X and Z; the outpost sits at the south cliff.
--
-- Camp       small safe trading camp (sell cargo, buy weapons). Terrain is flattened there.
-- Richness   how many Amber / Fossil nodes the biome gets (relative weight).
-- DinoPower  health + damage multiplier for dinos spawned here. Richer = deadlier.
-- Look       per-biome lighting, applied on each player's own client while they're in it:
--   Tint        color multiplier for ambient light + color grade (1,1,1 = unchanged)
--   AtmosColor  atmosphere color the sky/fog leans toward (Blend = how much, 0..1)
--   Density / Haze / Glare   added to the time-of-day atmosphere
--   Saturation / Contrast    added to the color grade
-- Emoji / Description   shown on the banner when you walk into the biome
--   Particles   ambient particles while you're here (Dust, Spores, Embers, Pollen, Motes)

local Biomes = {
	Outpost = {
		DisplayName = "Chronos Outpost",
		Emoji = "🛡️",
		Description = "Home base. No dinos allowed: build, trade and rest up.",
		Tier = 0,
		SafeZone = true,
		Center = Vector2.new(0, 930), -- v130: the bigger base (walls -170..170 x 800..1060)
		Radius = 205,
		MapColor = Color3.fromRGB(255, 122, 26),
		Weather = { Clear = 100 },
		DinoPower = 1,
		Look = { Tint = Vector3.new(1.03, 1, 0.96), AtmosColor = Color3.fromRGB(210, 200, 185), Blend = 0.15, Density = 0, Haze = 0, Glare = 0, Saturation = 0.02, Contrast = 0.04 },
	},
	Fernwood = {
		DisplayName = "Fernwood Jungle",
		Emoji = "🌴",
		Description = "Giant ferns, huge mushrooms and towering trees. Raptors love to hide in here!",
		Tier = 1,
		Center = Vector2.new(0, 420),
		Radius = 340,
		MapColor = Color3.fromRGB(70, 130, 60),
		Weather = { Clear = 60, Rain = 40 },
		Camp = Vector2.new(-60, 420),
		Richness = 1,
		DinoPower = 1,
		-- v123: every biome has its own thick, coloured air (like the Magma Fields), so the next biome
		-- fades out across the water instead of showing in full
		Look = { Tint = Vector3.new(0.94, 1.02, 0.92), AtmosColor = Color3.fromRGB(146, 182, 134), Blend = 0.72, Density = 0.2, Haze = 1.8, Glare = 0, Saturation = 0.14, Contrast = 0.08, Particles = "Pollen" },
	},
	Riverbend = {
		-- v124: the old Riverbend Delta became a pirate cove (the key stays "Riverbend" for saves)
		DisplayName = "Shipwreck Bay",
		Emoji = "⚓",
		Description = "Palm beaches, sunken pirate ships and buried treasure. Watch out for the land sharks!",
		Tier = 2,
		Center = Vector2.new(-650, 300),
		Radius = 380,
		MapColor = Color3.fromRGB(70, 190, 190),
		Weather = { Clear = 65, Rain = 20, Fog = 15 },
		Camp = Vector2.new(-650, 300),
		Richness = 1.2,
		DinoPower = 1.15,
		Look = { Tint = Vector3.new(1.02, 1.01, 0.97), AtmosColor = Color3.fromRGB(150, 214, 214), Blend = 0.74, Density = 0.16, Haze = 1.7, Glare = 0.3, Saturation = 0.14, Contrast = 0.06, Particles = "Motes" },
	},
	-- v122: the three fantasy biomes (their keys stay TarPits / Redstone / Mirelight so saves,
	-- quests and spawn tables keep working; only names, looks and lighting changed)
	TarPits = {
		DisplayName = "Candy Land",
		Emoji = "🍭",
		Description = "Frosting fields, lollipop trees and rivers of melted chocolate. The chocolate is sticky!",
		Tier = 3,
		Center = Vector2.new(650, 350),
		Radius = 320,
		MapColor = Color3.fromRGB(236, 150, 186),
		Weather = { Clear = 100 },
		Camp = Vector2.new(598, 411),
		Richness = 2.2, -- the fossil capital of the valley
		DinoPower = 1.4,
		-- warm, sugary, bright: a pink sky glow and a little extra colour
		-- (v123: and a thick pink candy-floss haze)
		Look = { Tint = Vector3.new(1.06, 0.97, 1.03), AtmosColor = Color3.fromRGB(255, 176, 214), Blend = 0.82, Density = 0.2, Haze = 1.8, Glare = 0.35, Saturation = 0.16, Contrast = 0.05, Particles = "Sugar" },
	},
	Redstone = {
		DisplayName = "Toy Box",
		Emoji = "🧸",
		Description = "Towers of building blocks, toy trains and wind-up dinos. Everything here clicks!",
		Tier = 3,
		Center = Vector2.new(-650, -450),
		Radius = 380,
		MapColor = Color3.fromRGB(110, 150, 200),
		Weather = { Clear = 100 },
		Camp = Vector2.new(-632, -548),
		Richness = 1.8,
		DinoPower = 1.3,
		-- a bright, clean playroom: neutral light, crisp contrast, no haze
		-- (v123: under a soft lavender-blue haze)
		Look = { Tint = Vector3.new(1.03, 1.01, 1), AtmosColor = Color3.fromRGB(186, 196, 255), Blend = 0.78, Density = 0.18, Haze = 1.5, Glare = 0.15, Saturation = 0.1, Contrast = 0.08, Particles = "Confetti" },
	},
	Mirelight = {
		DisplayName = "Ice Age",
		Emoji = "❄️",
		Description = "Frozen lakes, snowy pines and glowing ice crystals. Woolly dinos roam the snow.",
		Tier = 4,
		Center = Vector2.new(600, -450),
		Radius = 360,
		MapColor = Color3.fromRGB(170, 210, 236),
		Weather = { Blizzard = 100 }, -- v123: always a blizzard (wind-blown snow, low visibility)
		Camp = Vector2.new(676, -385),
		Richness = 1.9,
		DinoPower = 1.5,
		-- cold and clear: blue light, a pale icy sky, light haze
		-- (v123: a white-out sky; the blizzard adds its own density on top)
		Look = { Tint = Vector3.new(0.9, 0.97, 1.12), AtmosColor = Color3.fromRGB(222, 236, 250), Blend = 0.88, Density = 0.22, Haze = 2.4, Glare = 0.3, Saturation = -0.06, Contrast = 0.04, Particles = "Snowflakes" },
	},
	Cinder = {
		DisplayName = "Magma Fields",
		Emoji = "🌋",
		Description = "Rivers of lava and smoking vents. Don't step in the orange stuff!",
		Tier = 5,
		Center = Vector2.new(0, -850),
		Radius = 340,
		MapColor = Color3.fromRGB(150, 45, 30),
		Weather = { AshStorm = 100 }, -- v133: always an ash storm (wind-blown ash, embers and red smoke)
		Camp = Vector2.new(240, -850),
		Richness = 2.4, -- most Amber, deadliest dinos
		DinoPower = 1.75,
		-- (v133: a thicker, redder sky that closes in round you, like the Ice Age's blizzard)
		Look = { Tint = Vector3.new(1.14, 0.88, 0.8), AtmosColor = Color3.fromRGB(206, 96, 58), Blend = 0.82, Density = 0.18, Haze = 1.9, Glare = 0.25, Saturation = -0.02, Contrast = 0.14, Particles = "Embers" },
	},
	Fracture = {
		DisplayName = "The Fracture",
		Emoji = "🔮",
		Description = "A crack in time itself. The crystals hum... something is watching.",
		Tier = 6,
		Secret = true,
		Center = Vector2.new(1010, -1010),
		Radius = 120,
		MapColor = Color3.fromRGB(170, 70, 220),
		Weather = { Clear = 100 },
		DinoPower = 2,
		Look = { Tint = Vector3.new(0.98, 0.88, 1.12), AtmosColor = Color3.fromRGB(175, 120, 235), Blend = 0.75, Density = 0.1, Haze = 1.2, Glare = 0.3, Saturation = 0.22, Contrast = 0.1, Particles = "Motes" },
	},
}

return {
	List = Biomes,
	-- Fallback when a position is outside every biome.
	DefaultBiome = "Fernwood",
	MapHalfSize = 1200,
	CampRadius = 30, -- safe radius around each camp center
	CampPadRadius = 44, -- terrain flattened out to here
}
