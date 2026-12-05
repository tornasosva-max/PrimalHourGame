-- WorldShape: the deterministic shape of the Valley of Ashfall.
-- Used by the terrain builder (edit time), the biome tracker and the tablet map,
-- so all three always agree. Pure math: no instances.

local BiomesConfig = require(script.Parent.Parent.Config.Biomes)
local Biomes = BiomesConfig.List

local WorldShape = {}

local HALF = BiomesConfig.MapHalfSize
local SEED = 17.13
WorldShape.Half = HALF
WorldShape.RiverWater = 9
WorldShape.SwampWater = 11

local function noise(x: number, z: number, scale: number, s: number): number
	return math.noise(x / scale, z / scale, SEED + s)
end

local function fbm(x: number, z: number, scale: number, s: number): number
	return noise(x, z, scale, s) + 0.5 * noise(x, z, scale / 2.1, s + 3) + 0.25 * noise(x, z, scale / 4.3, s + 7)
end

local function smoothstep(e0: number, e1: number, x: number): number
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end
WorldShape.Smoothstep = smoothstep

-- River center line (runs north-south down the west side of the valley).
function WorldShape.RiverX(z: number): number
	return -650 + 140 * math.sin(z / 260)
end

-- 0..1: how much the river carves this spot.
function WorldShape.RiverCarve(x: number, z: number): number
	if z < -1080 or z > 1080 then
		return 0
	end
	local dx = math.abs(x - WorldShape.RiverX(z))
	return smoothstep(48, 16, dx)
end

-- Secret pass from Mirelight into the Fracture.
local PASS_A = Vector2.new(760, -640)
local PASS_B = Vector2.new(950, -950)
local function passCarve(x: number, z: number): number
	local p = Vector2.new(x, z)
	local ab = PASS_B - PASS_A
	local t = math.clamp((p - PASS_A):Dot(ab) / ab:Dot(ab), 0, 1)
	local d = (p - (PASS_A + ab * t)).Magnitude
	return smoothstep(26, 10, d)
end

-- Height contribution of each biome --------------------------------------------------

local heightFns: { [string]: (number, number) -> number } = {
	Outpost = function()
		return 22
	end,
	Fernwood = function(x, z)
		return 26 + fbm(x, z, 160, 1) * 14
	end,
	Riverbend = function(x, z)
		return 13 + fbm(x, z, 200, 2) * 4
	end,
	TarPits = function(x, z)
		local pit = smoothstep(0.25, 0.45, noise(x, z, 70, 4))
		return 18 + fbm(x, z, 150, 3) * 5 - pit * 4
	end,
	Redstone = function(x, z)
		local n = fbm(x, z, 140, 5)
		local mesa = smoothstep(0.02, 0.12, n) -- sharp mesa walls, narrow slots between
		return 24 + mesa * 52 + noise(x, z, 40, 6) * 2
	end,
	Mirelight = function(x, z)
		return 10.5 + fbm(x, z, 90, 8) * 3.5
	end,
	Cinder = function(x, z)
		local d = (Vector2.new(x, z) - Biomes.Cinder.Center).Magnitude
		local cone = math.max(0, 1 - d / 330) ^ 1.5
		local h = 30 + 250 * cone + fbm(x, z, 80, 9) * 6
		local crater = smoothstep(75, 40, d)
		return h - crater * 95
	end,
	Fracture = function(x, z)
		return 42 + fbm(x, z, 50, 10) * 4
	end,
}

local function weightFor(name: string, x: number, z: number): number
	local b = Biomes[name]
	local d = (Vector2.new(x, z) - b.Center).Magnitude / b.Radius
	return math.exp(-2.2 * d * d)
end

-- Terrain height before building pads.
local function rawHeight(x: number, z: number): number
	local total, weighted = 0.02, 0.02 * (24 + fbm(x, z, 220, 11) * 10) -- wild fallback
	for name, fn in heightFns do
		local w = weightFor(name, x, z)
		if w > 0.001 then
			total += w
			weighted += w * fn(x, z)
		end
	end
	local h = weighted / total

	-- River channel
	local carve = WorldShape.RiverCarve(x, z)
	if carve > 0 then
		h = h + (3 - h) * carve
	end

	-- Valley walls (except where the Fracture basin and its pass cut through)
	local edge = math.max(math.abs(x), math.abs(z)) / HALF
	local wall = smoothstep(0.84, 1.0, edge)
	local fractureD = (Vector2.new(x, z) - Biomes.Fracture.Center).Magnitude
	local secret = math.max(passCarve(x, z), smoothstep(150, 100, fractureD))
	h += wall * (170 + fbm(x, z, 90, 12) * 40) * (1 - secret)
	if secret > 0 then
		h = h + (40 - h) * secret -- flatten the pass/basin floor
	end

	return h
end

-- Camp pads: flattened to the terrain height at each camp's centre (cached).
local campPads: { { Pos: Vector2, Height: number } }? = nil
local function getCampPads()
	if not campPads then
		local pads = {}
		for _, b in Biomes do
			if b.Camp then
				table.insert(pads, { Pos = b.Camp, Height = rawHeight(b.Camp.X, b.Camp.Y) + 0.5 })
			end
		end
		campPads = pads
	end
	return campPads :: any
end

-- Terrain height at (x, z) in studs.
function WorldShape.Height(x: number, z: number): number
	local h = rawHeight(x, z)
	local p = Vector2.new(x, z)

	local inner = BiomesConfig.CampRadius or 30
	local outer = BiomesConfig.CampPadRadius or 44
	for _, pad in getCampPads() do
		local d = (p - pad.Pos).Magnitude
		if d < outer then
			h = h + (pad.Height - h) * smoothstep(outer, inner + 4, d)
		end
	end

	-- Outpost pad is perfectly flat for building (covers the whole walled rectangle)
	local outpostD = (p - Biomes.Outpost.Center).Magnitude
	local pad = smoothstep(185, 152, outpostD)
	h = h + (22 - h) * pad

	return h
end

-- Camp centre (X, Z) and floor height for a biome, or nil.
function WorldShape.CampFloor(biome: string): Vector3?
	local b = Biomes[biome]
	if not b or not b.Camp then
		return nil
	end
	for _, pad in getCampPads() do
		if pad.Pos == b.Camp then
			return Vector3.new(pad.Pos.X, pad.Height, pad.Pos.Y)
		end
	end
	return nil
end

-- Biome name at (x, z).
function WorldShape.BiomeAt(x: number, z: number): string
	local p = Vector2.new(x, z)
	if (p - Biomes.Fracture.Center).Magnitude < Biomes.Fracture.Radius then
		return "Fracture"
	end
	if (p - Biomes.Outpost.Center).Magnitude < Biomes.Outpost.Radius then
		return "Outpost"
	end
	-- Jitter the lookup point so biome borders wander instead of being straight lines.
	p += Vector2.new(noise(x, z, 110, 30), noise(x, z, 110, 31)) * 70
	local best, bestScore = BiomesConfig.DefaultBiome, math.huge
	for name, b in Biomes do
		if name ~= "Fracture" and name ~= "Outpost" then
			local score = (p - b.Center).Magnitude / b.Radius
			if score < bestScore then
				best, bestScore = name, score
			end
		end
	end
	return best
end

-- Water surface height at (x, z) or nil for dry land.
function WorldShape.WaterLevel(x: number, z: number, groundHeight: number): number?
	if WorldShape.RiverCarve(x, z) > 0.02 and groundHeight < WorldShape.RiverWater then
		return WorldShape.RiverWater
	end
	local biome = WorldShape.BiomeAt(x, z)
	if biome == "Mirelight" and groundHeight < WorldShape.SwampWater then
		return WorldShape.SwampWater
	end
	if biome == "Riverbend" and groundHeight < WorldShape.RiverWater then
		return WorldShape.RiverWater
	end
	return nil
end

-- Lava rivers on Mount Cinder: 3 channels running down from the crater.
function WorldShape.IsLava(x: number, z: number, h: number): boolean
	local c = Biomes.Cinder.Center
	local v = Vector2.new(x, z) - c
	local d = v.Magnitude
	if d < 42 then
		return true -- caldera floor
	end
	if d > 300 or d < 60 then
		return false
	end
	local angle = math.atan2(v.Y, v.X)
	for _, a in { 0.6, 2.4, 4.3 } do
		local diff = math.abs((angle - a + math.pi) % (2 * math.pi) - math.pi)
		local wobble = noise(x, z, 60, 13) * 0.08
		if diff + wobble < 9 / d then
			return true
		end
	end
	return false
end

-- Terrain material for a column. `slope` = max height difference to neighbours per stud.
function WorldShape.Material(x: number, z: number, h: number, slope: number): Enum.Material
	local biome = WorldShape.BiomeAt(x, z)
	local edge = math.max(math.abs(x), math.abs(z)) / HALF
	if edge > 0.9 and h > 60 and biome ~= "Fracture" then
		return if slope > 0.9 then Enum.Material.Slate else Enum.Material.Rock
	end
	if biome == "Cinder" then
		if WorldShape.IsLava(x, z, h) then
			return Enum.Material.CrackedLava
		end
		return if slope > 0.8 or h > 160 then Enum.Material.Basalt else Enum.Material.Rock
	end
	if biome == "Redstone" then
		return if slope > 0.7 then Enum.Material.Sandstone else Enum.Material.Sand
	end
	if slope > 1.1 then
		return Enum.Material.Rock
	end
	if WorldShape.RiverCarve(x, z) > 0.1 then
		return if h < 7 then Enum.Material.Mud else Enum.Material.Sand
	end
	if biome == "Outpost" then
		return Enum.Material.Ground
	elseif biome == "Fernwood" then
		return if noise(x, z, 45, 20) > 0.15 then Enum.Material.Grass else Enum.Material.LeafyGrass
	elseif biome == "Riverbend" then
		return if h < 11 then Enum.Material.Sand elseif noise(x, z, 60, 21) > 0.2 then Enum.Material.Mud else Enum.Material.Grass
	elseif biome == "TarPits" then
		if noise(x, z, 70, 4) > 0.3 then
			return Enum.Material.Asphalt -- tar
		end
		return if noise(x, z, 50, 22) > 0 then Enum.Material.Ground else Enum.Material.Mud
	elseif biome == "Mirelight" then
		return if noise(x, z, 40, 23) > 0.1 then Enum.Material.Mud else Enum.Material.LeafyGrass
	elseif biome == "Fracture" then
		return if noise(x, z, 30, 24) > 0 then Enum.Material.Salt else Enum.Material.Pavement
	end
	return Enum.Material.Grass
end

-- Terrain material colors (set once by the builder).
WorldShape.MaterialColors = {
	[Enum.Material.Grass] = Color3.fromRGB(88, 128, 58),
	[Enum.Material.LeafyGrass] = Color3.fromRGB(62, 112, 48),
	[Enum.Material.Ground] = Color3.fromRGB(112, 96, 72),
	[Enum.Material.Mud] = Color3.fromRGB(72, 60, 44),
	[Enum.Material.Sand] = Color3.fromRGB(196, 160, 110),
	[Enum.Material.Sandstone] = Color3.fromRGB(176, 88, 56),
	[Enum.Material.Asphalt] = Color3.fromRGB(16, 14, 14),
	[Enum.Material.Basalt] = Color3.fromRGB(42, 38, 40),
	[Enum.Material.Rock] = Color3.fromRGB(104, 100, 94),
	[Enum.Material.Slate] = Color3.fromRGB(80, 78, 76),
	[Enum.Material.CrackedLava] = Color3.fromRGB(255, 96, 24),
	[Enum.Material.Salt] = Color3.fromRGB(170, 130, 225),
	[Enum.Material.Pavement] = Color3.fromRGB(90, 70, 130),
}

return WorldShape
