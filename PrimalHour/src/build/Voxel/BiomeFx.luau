-- BiomeFx (edit time, v123): every biome has its own "living" effect spots, like the geysers but
-- smaller and more of them. Each one is a little blocky feature with an invisible "Fx" anchor part
-- (tag "BiomeFx", attributes Kind / Period / Offset / Sound) holding ParticleEmitters that sit at
-- Rate 0 (or a low idle rate); each emitter's "Burst" attribute says how many to fire.
-- BiomeFxController (client) fires them on the shared server clock, so every player sees the same
-- bursts, and only near the camera.
--   Fernwood   SporePod    glowing spores puff out of a giant jungle pod
--   Riverbend  FishLeap    (v124 Shipwreck Bay) a tropical fish leaps out of the lagoon by floating wreckage
--   Candy      Cupcake     a giant cupcake blasts sprinkles and fizz out of its top
--   Toy        Cannon      a toy cannon fires confetti and stars
--   Ice Age    FrostVent   a crack in the ice blasts a column of snow and glitter
--   Magma      LavaSpout   a little basalt cone spits lava blobs, fire and black smoke
--   BiomeFx.Build(parent) -> "Fernwood=9 ..." (run after the block trees: it uses the free space)

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WS = require(ReplicatedStorage.Shared.Modules.WorldShape)
local BiomesConfig = require(ReplicatedStorage.Shared.Config.Biomes)
local Biomes = BiomesConfig.List
local Landmarks = require(ReplicatedStorage.Shared.Config.Landmarks)
local VfxTextures = require(ReplicatedStorage.Shared.Config.VfxTextures)
local VoxelKit = require(script.Parent.VoxelKit)
local Network = require(script.Parent.Network)
local Kit = require(script.Parent.Parent.Kit)

local RGB = VoxelKit.RGB
local Shade = VoxelKit.Shade

local BiomeFx = {}

local FLIP = { Smoke = "4x4", Flame = "4x4", Debris = "2x2", Shards = "2x2", Splash = "2x2", Leaf = "2x2" }

local function seq(points: { { number } }): NumberSequence
	local kps = {}
	for _, p in points do
		table.insert(kps, NumberSequenceKeypoint.new(p[1], p[2]))
	end
	return NumberSequence.new(kps)
end

-- a particle emitter that fires `burst` particles per eruption (Rate = idle rate, usually 0)
local function em(parent: Instance, name: string, tex: string, burst: number, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Texture = VfxTextures[tex] or VfxTextures.Glow
	local flip = FLIP[tex]
	if flip == "4x4" then
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	elseif flip == "2x2" then
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2
		e.FlipbookMode = Enum.ParticleFlipbookMode.Random
		e.FlipbookFramerate = NumberRange.new(1, 2)
	end
	e.EmissionDirection = Enum.NormalId.Top
	e.Rate = 0
	for k, v in props do
		(e :: any)[k] = v
	end
	e:SetAttribute("Burst", burst)
	e.Parent = parent
	return e
end

local function anchor(model: Model, cf: CFrame, kind: string, period: number, rng: Random, flash: Color3, sound: { any }): Part
	local a = Instance.new("Part")
	a.Name = "Fx"
	a.Size = Vector3.new(1, 1, 1)
	a.CFrame = cf
	a.Transparency = 1
	a.Anchored = true
	a.CanCollide = false
	a.CanQuery = false
	a.CanTouch = false
	a.CastShadow = false
	a:SetAttribute("Kind", kind)
	a:SetAttribute("Period", period)
	a:SetAttribute("Offset", rng:NextNumber(0, period))
	a:SetAttribute("Sound", sound[1])
	a:SetAttribute("Pitch", sound[2])
	a:SetAttribute("Volume", sound[3])
	local light = Instance.new("PointLight")
	light.Name = "Flash"
	light.Color = flash
	light.Brightness = 0
	light.Range = 20
	light.Shadows = false
	light.Parent = a
	CollectionService:AddTag(a, "BiomeFx")
	a.Parent = model
	return a
end

-- Features ------------------------------------------------------------------------------------------------
-- Each builder gets (kit, model, base ground point, yaw CFrame, rng) and returns nothing.

local BUILD = {}

-- Fernwood: a giant jungle spore pod on a pale stalk, with glowing spots and a few little pods round it
function BUILD.SporePod(kit, model, b: Vector3, yaw: CFrame, rng: Random)
	local o = { parent = model }
	local deco = { parent = model, deco = true, studs = false, mat = Enum.Material.Neon }
	local stalk = RGB(232, 222, 186)
	local pod = if rng:NextNumber() < 0.5 then RGB(122, 168, 72) else RGB(150, 110, 170)
	local glow = if pod.G > pod.B then RGB(214, 255, 120) else RGB(236, 170, 255)
	local at = CFrame.new(b) * yaw
	kit:Block(Vector3.new(2.6, 4.5, 2.6), at * CFrame.new(0, 2.25, 0), stalk, o)
	kit:Block(Vector3.new(6, 2, 6), at * CFrame.new(0, 5.5, 0), Shade(pod, 0.9), o)
	kit:Block(Vector3.new(7.4, 3.2, 7.4), at * CFrame.new(0, 8, 0), pod, o)
	kit:Block(Vector3.new(5.6, 2, 5.6), at * CFrame.new(0, 10.6, 0), Shade(pod, 1.08), o)
	kit:Block(Vector3.new(3.4, 1.2, 3.4), at * CFrame.new(0, 12.2, 0), Shade(pod, 1.15), o)
	kit:Block(Vector3.new(2, 0.3, 2), at * CFrame.new(0, 12.95, 0), glow, deco)
	-- glowing spots on the sides
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local sp = at * CFrame.Angles(0, a, 0) * CFrame.new(0, 7.2 + (i % 3) * 1.1, -3.75)
		kit:Block(Vector3.new(1, 1, 0.2), sp, glow, deco)
	end
	-- little pods round it
	for i = 1, rng:NextInteger(2, 4) do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(5.5, 8)
		local s = rng:NextNumber(0.7, 1.1)
		local p = at * CFrame.new(math.cos(a) * r, 0, math.sin(a) * r)
		kit:Block(Vector3.new(1, 2 * s, 1), p * CFrame.new(0, s, 0), stalk, { parent = model, noCollide = true })
		kit:Block(Vector3.new(2.6, 2, 2.6) * s, p * CFrame.new(0, 2 * s + s, 0), pod, { parent = model, noCollide = true })
		kit:Block(Vector3.new(0.9, 0.2, 0.9), p * CFrame.new(0, 3 * s + s + 0.1, 0), glow, deco)
	end
	local a = anchor(model, CFrame.new(b + Vector3.new(0, 13.2, 0)), "SporePod", 8, rng, glow, { "GeyserHiss", 1.8, 0.35 })
	em(a, "Spores", "Glow", 90, {
		Color = ColorSequence.new(glow, Shade(glow, 0.8)),
		LightEmission = 1,
		LightInfluence = 0,
		Size = seq({ { 0, 1 }, { 1, 0 } }),
		Lifetime = NumberRange.new(3, 5),
		Speed = NumberRange.new(14, 26),
		SpreadAngle = Vector2.new(38, 38),
		Acceleration = Vector3.new(0, -1.5, 0),
		Drag = 1.6,
		Rate = 2,
	})
	em(a, "Puff", "Smoke", 10, {
		Color = ColorSequence.new(Shade(glow, 0.9)),
		LightInfluence = 0.8,
		Size = seq({ { 0, 3 }, { 1, 9 } }),
		Transparency = seq({ { 0, 0.45 }, { 1, 1 } }),
		Lifetime = NumberRange.new(1.6, 2.2),
		Speed = NumberRange.new(8, 14),
		SpreadAngle = Vector2.new(25, 25),
		Rotation = NumberRange.new(0, 360),
	})
end

-- Riverbend (v124 Shipwreck Bay): no building, just floating wreckage (planks, a barrel) round the
-- spot; the client makes a tropical fish leap out of the water
function BUILD.FishLeap(kit, model, b: Vector3, yaw: CFrame, rng: Random)
	local planks = { RGB(150, 104, 66), RGB(132, 92, 58), RGB(168, 120, 78) }
	for i = 1, rng:NextInteger(2, 3) do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(5, 9)
		local at = b + Vector3.new(math.cos(a) * r, 0.15, math.sin(a) * r)
		local rot = CFrame.Angles(0, rng:NextNumber(0, 3), 0)
		if i == 1 and rng:NextNumber() < 0.5 then
			-- a barrel bobbing on its side
			kit:Block(Vector3.new(2.2, 2, 2.8), CFrame.new(at + Vector3.new(0, 0.3, 0)) * rot, planks[1], { parent = model, deco = true })
			kit:Block(Vector3.new(2.3, 2.1, 0.4), CFrame.new(at + Vector3.new(0, 0.3, 0)) * rot * CFrame.new(0, 0, 0.8), RGB(66, 68, 74), { parent = model, deco = true, studs = false })
		else
			kit:Block(Vector3.new(1.4, 0.4, rng:NextNumber(4, 6)), CFrame.new(at) * rot, planks[i % #planks + 1], { parent = model, deco = true })
		end
	end
	local a = anchor(model, CFrame.new(b) * yaw, "FishLeap", rng:NextNumber(6, 9), rng, RGB(150, 220, 255), { "Splash", 1.5, 0.3 })
	em(a, "Splash", "Splash", 16, {
		Color = ColorSequence.new(RGB(235, 248, 255)),
		LightInfluence = 0.7,
		Size = seq({ { 0, 1.4 }, { 1, 3 } }),
		Transparency = seq({ { 0, 0.1 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.5, 0.8),
		Speed = NumberRange.new(9, 16),
		SpreadAngle = Vector2.new(35, 35),
		Acceleration = Vector3.new(0, -40, 0),
	})
	em(a, "Drops", "Droplet", 22, {
		Color = ColorSequence.new(RGB(210, 240, 255)),
		LightEmission = 0.3,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Size = seq({ { 0, 0.5 }, { 1, 0.3 } }),
		Lifetime = NumberRange.new(0.6, 1),
		Speed = NumberRange.new(12, 22),
		SpreadAngle = Vector2.new(40, 40),
		Acceleration = Vector3.new(0, -60, 0),
	})
end

-- Candy Land: a giant cupcake, striped wrapper, stacked frosting, sprinkles and a cherry
local SPRINKLES = { RGB(255, 120, 170), RGB(255, 226, 90), RGB(110, 190, 255), RGB(120, 220, 140) }
function BUILD.Cupcake(kit, model, b: Vector3, yaw: CFrame, rng: Random)
	local o = { parent = model }
	local deco = { parent = model, deco = true, studs = false }
	local wrap = if rng:NextNumber() < 0.5 then RGB(246, 160, 196) else RGB(170, 214, 246)
	local icing = { RGB(252, 246, 242), RGB(255, 190, 215), RGB(252, 246, 242), RGB(255, 190, 215) }
	if rng:NextNumber() < 0.4 then
		icing = { RGB(120, 76, 52), RGB(150, 96, 64), RGB(252, 246, 242), RGB(120, 76, 52) } -- chocolate
	end
	local at = CFrame.new(b) * yaw
	kit:Block(Vector3.new(7, 3.6, 7), at * CFrame.new(0, 1.8, 0), wrap, o)
	for i = 0, 3 do -- white stripes on the wrapper
		local face = at * CFrame.Angles(0, i * math.pi / 2, 0)
		for k = -1, 1 do
			kit:Block(Vector3.new(0.9, 3.5, 0.2), face * CFrame.new(k * 2.2, 1.8, -3.55), RGB(255, 250, 250), deco)
		end
	end
	local sizes = { 8.2, 6.6, 4.8, 3 }
	local y = 3.6
	for i, w in sizes do
		local h = if i == 4 then 1.2 else 1.6
		kit:Block(Vector3.new(w, h, w), at * CFrame.Angles(0, (i % 2) * 0.25, 0) * CFrame.new(0, y + h / 2, 0), icing[i], o)
		y += h
	end
	-- drips over the wrapper edge
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		kit:Block(Vector3.new(0.9, rng:NextNumber(0.8, 1.8), 0.3), at * CFrame.Angles(0, a, 0) * CFrame.new(0, 3.6, -4.05), icing[1], deco)
	end
	-- sprinkles on the frosting
	for _ = 1, 22 do
		local a = rng:NextNumber(0, math.pi * 2)
		local layer = rng:NextInteger(1, 3)
		local r = sizes[layer] / 2 - 0.4
		local ly = 3.6 + layer * 1.6 + 0.12
		kit:Block(Vector3.new(0.8, 0.25, 0.25), at * CFrame.new(math.cos(a) * rng:NextNumber(r - 1.2, r), ly, math.sin(a) * rng:NextNumber(r - 1.2, r)) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), SPRINKLES[rng:NextInteger(1, 4)], deco)
	end
	kit:Block(Vector3.new(1.8, 1.8, 1.8), at * CFrame.new(0, y + 0.9, 0), RGB(224, 40, 60), { parent = model, studs = false, mat = Enum.Material.SmoothPlastic, refl = 0.15 })
	kit:Block(Vector3.new(0.3, 1.4, 0.3), at * CFrame.new(0.3, y + 2.4, 0) * CFrame.Angles(0, 0, -0.4), RGB(90, 150, 60), deco)
	local a = anchor(model, CFrame.new(b + Vector3.new(0, y + 2, 0)), "Cupcake", 7, rng, RGB(255, 170, 210), { "GeyserHiss", 1.4, 0.4 })
	for i, c in SPRINKLES do
		em(a, "Sprinkles" .. i, "Shards", 24, {
			Color = ColorSequence.new(c),
			LightEmission = 0.2,
			Size = NumberSequence.new(0.9),
			Lifetime = NumberRange.new(2, 3),
			Speed = NumberRange.new(24, 40),
			SpreadAngle = Vector2.new(30, 30),
			Acceleration = Vector3.new(0, -40, 0),
			Drag = 0.5,
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-300, 300),
		})
	end
	em(a, "Fizz", "Bubble", 24, {
		Color = ColorSequence.new(RGB(255, 214, 232)),
		LightEmission = 0.3,
		Size = seq({ { 0, 0.4 }, { 1, 1.1 } }),
		Transparency = seq({ { 0, 0.1 }, { 1, 1 } }),
		Lifetime = NumberRange.new(1.2, 2),
		Speed = NumberRange.new(6, 14),
		SpreadAngle = Vector2.new(25, 25),
		Rate = 2,
	})
end

-- Toy Box: a toy cannon (red base, yellow wheels, blue barrel aimed up) that fires confetti
local CONFETTI = { RGB(214, 70, 64), RGB(244, 196, 60), RGB(64, 120, 206), RGB(76, 168, 92) }
function BUILD.Cannon(kit, model, b: Vector3, yaw: CFrame, rng: Random)
	local o = { parent = model }
	local deco = { parent = model, deco = true, studs = false }
	local at = CFrame.new(b) * yaw
	kit:Block(Vector3.new(5, 1.6, 4.4), at * CFrame.new(0, 0.8, 0), CONFETTI[1], o)
	for s = -1, 1, 2 do
		kit:Block(Vector3.new(0.9, 3.6, 3.6), at * CFrame.new(s * 2.95, 1.8, 0.2), CONFETTI[2], o)
		kit:Block(Vector3.new(1, 1.3, 1.3), at * CFrame.new(s * 3.1, 1.8, 0.2), CONFETTI[3], deco)
	end
	local tilt = math.rad(rng:NextNumber(48, 62))
	local pivot = at * CFrame.new(0, 2.9, 0.6) * CFrame.Angles(tilt, 0, 0)
	kit:Block(Vector3.new(2.6, 2.6, 7), pivot * CFrame.new(0, 0, -2), CONFETTI[3], o)
	kit:Block(Vector3.new(3.1, 3.1, 0.9), pivot * CFrame.new(0, 0, -4.9), CONFETTI[2], deco)
	kit:Block(Vector3.new(3.1, 3.1, 0.9), pivot * CFrame.new(0, 0, 1.2), CONFETTI[2], deco)
	kit:Block(Vector3.new(1.8, 1.8, 0.2), pivot * CFrame.new(0, 0, -5.45), RGB(40, 40, 52), deco)
	-- a little stack of spare "cannonballs" (toy balls)
	for i = 1, 3 do
		local p = at * CFrame.new(3.6 + (i - 1) * 1.6 - 1.6 * (if i == 3 then 1.5 else 0), if i == 3 then 2.3 else 0.75, 3.2)
		kit:Block(Vector3.new(1.5, 1.5, 1.5), p, CONFETTI[rng:NextInteger(1, 4)], { parent = model, noCollide = true })
	end
	local a = anchor(model, pivot * CFrame.new(0, 0, -5.8), "Cannon", 9, rng, RGB(255, 220, 120), { "GeyserErupt", 2.1, 0.35 })
	for i, c in CONFETTI do
		em(a, "Confetti" .. i, "Shards", 40, {
			EmissionDirection = Enum.NormalId.Front,
			Color = ColorSequence.new(c),
			LightEmission = 0.15,
			Size = NumberSequence.new(1.1),
			Lifetime = NumberRange.new(3, 4.2),
			Speed = NumberRange.new(42, 62),
			SpreadAngle = Vector2.new(18, 18),
			Acceleration = Vector3.new(0, -26, 0),
			Drag = 1.1,
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-400, 400),
		})
	end
	em(a, "Stars", "Star", 12, {
		EmissionDirection = Enum.NormalId.Front,
		Color = ColorSequence.new(RGB(255, 236, 140)),
		LightEmission = 1,
		LightInfluence = 0,
		Size = seq({ { 0, 2 }, { 1, 0 } }),
		Lifetime = NumberRange.new(1.2, 1.8),
		Speed = NumberRange.new(20, 36),
		SpreadAngle = Vector2.new(25, 25),
		Drag = 1.5,
		RotSpeed = NumberRange.new(-180, 180),
	})
	em(a, "Smoke", "Smoke", 6, {
		EmissionDirection = Enum.NormalId.Front,
		Color = ColorSequence.new(RGB(250, 250, 250)),
		Size = seq({ { 0, 2 }, { 1, 6 } }),
		Transparency = seq({ { 0, 0.3 }, { 1, 1 } }),
		Lifetime = NumberRange.new(1, 1.5),
		Speed = NumberRange.new(6, 12),
		SpreadAngle = Vector2.new(20, 20),
		Rotation = NumberRange.new(0, 360),
	})
end

-- Ice Age: a glowing crack in a snow mound, ringed by leaning ice shards; it blasts snow and glitter
function BUILD.FrostVent(kit, model, b: Vector3, yaw: CFrame, rng: Random)
	local at = CFrame.new(b) * yaw
	kit:Block(Vector3.new(9, 1, 9), at * CFrame.new(0, 0.5, 0), RGB(246, 250, 255), { parent = model })
	kit:Block(Vector3.new(1, 0.3, 7), at * CFrame.new(0, 1.12, 0), RGB(120, 220, 255), { parent = model, deco = true, studs = false, mat = Enum.Material.Neon })
	kit:Block(Vector3.new(0.8, 0.3, 4), at * CFrame.Angles(0, 1.1, 0) * CFrame.new(0, 1.12, 0.8), RGB(120, 220, 255), { parent = model, deco = true, studs = false, mat = Enum.Material.Neon })
	local ice = { RGB(176, 214, 238), RGB(156, 202, 232), RGB(206, 232, 248) }
	for i = 1, rng:NextInteger(5, 7) do
		local a = i / 7 * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local h = rng:NextNumber(3.5, 8)
		local w = rng:NextNumber(1.2, 2.4)
		local p = at * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.8, -rng:NextNumber(3.6, 4.6)) * CFrame.Angles(-rng:NextNumber(0.2, 0.45), 0, rng:NextNumber(-0.15, 0.15))
		kit:Block(Vector3.new(w, h, w * 0.8), p * CFrame.new(0, h / 2, 0), ice[rng:NextInteger(1, 3)], { parent = model, studs = false, mat = Enum.Material.SmoothPlastic, refl = 0.1, transp = 0.1 })
	end
	local a = anchor(model, CFrame.new(b + Vector3.new(0, 1.4, 0)), "FrostVent", 7, rng, RGB(150, 225, 255), { "GeyserHiss", 1, 0.5 })
	em(a, "Blast", "Smoke", 22, {
		Color = ColorSequence.new(RGB(255, 255, 255), RGB(210, 236, 255)),
		LightInfluence = 0.8,
		Size = seq({ { 0, 3 }, { 1, 10 } }),
		Transparency = seq({ { 0, 0.1 }, { 0.6, 0.4 }, { 1, 1 } }),
		Lifetime = NumberRange.new(1.6, 2.2),
		Speed = NumberRange.new(34, 50),
		SpreadAngle = Vector2.new(8, 8),
		Acceleration = Vector3.new(0, -12, 0),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-40, 40),
	})
	em(a, "Glitter", "Spark", 50, {
		Color = ColorSequence.new(RGB(230, 250, 255), RGB(140, 220, 255)),
		LightEmission = 1,
		LightInfluence = 0,
		Size = seq({ { 0, 0.8 }, { 1, 0 } }),
		Lifetime = NumberRange.new(2, 3),
		Speed = NumberRange.new(20, 40),
		SpreadAngle = Vector2.new(25, 25),
		Acceleration = Vector3.new(0, -10, 0),
		Drag = 0.6,
	})
	em(a, "Ice", "Shards", 14, {
		Color = ColorSequence.new(RGB(190, 230, 250)),
		LightEmission = 0.2,
		Size = NumberSequence.new(1.2),
		Lifetime = NumberRange.new(1.2, 1.8),
		Speed = NumberRange.new(25, 40),
		SpreadAngle = Vector2.new(20, 20),
		Acceleration = Vector3.new(0, -60, 0),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-300, 300),
	})
	em(a, "Mist", "Smoke", 0, {
		Color = ColorSequence.new(RGB(250, 252, 255)),
		Size = seq({ { 0, 2 }, { 1, 5 } }),
		Transparency = seq({ { 0, 0.6 }, { 1, 1 } }),
		Lifetime = NumberRange.new(2, 3),
		Speed = NumberRange.new(2, 4),
		Rotation = NumberRange.new(0, 360),
		Rate = 1.5,
	})
end

-- Magma Fields: a stepped basalt cone with a glowing lava pool, spitting lava, fire and black smoke
function BUILD.LavaSpout(kit, model, b: Vector3, yaw: CFrame, rng: Random)
	local o = { parent = model }
	local at = CFrame.new(b) * yaw
	local lava = RGB(255, 112, 30)
	kit:Block(Vector3.new(8, 2, 8), at * CFrame.new(0, 1, 0), RGB(58, 52, 52), o)
	kit:Block(Vector3.new(6, 2, 6), at * CFrame.Angles(0, 0.3, 0) * CFrame.new(0, 3, 0), RGB(48, 45, 48), o)
	kit:Block(Vector3.new(4, 1.6, 4), at * CFrame.new(0, 4.8, 0), RGB(40, 37, 40), o)
	kit:Block(Vector3.new(2.6, 0.3, 2.6), at * CFrame.new(0, 5.65, 0), lava, { parent = model, deco = true, studs = false, mat = Enum.Material.Neon })
	for i = 0, 5 do -- glowing cracks down the sides
		local a = i / 6 * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local r = if i % 2 == 0 then 4.02 else 3.02
		local y = if i % 2 == 0 then 1 else 3
		kit:Block(Vector3.new(0.45, 1.8, 0.2), at * CFrame.Angles(0, a, 0) * CFrame.new(rng:NextNumber(-1, 1), y, -r), lava, { parent = model, deco = true, studs = false, mat = Enum.Material.Neon })
	end
	for _ = 1, rng:NextInteger(3, 5) do -- scattered basalt chunks
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(5.5, 8)
		local s = rng:NextNumber(1, 2)
		kit:Block(Vector3.new(s, s, s), at * CFrame.new(math.cos(a) * r, s / 2, math.sin(a) * r) * CFrame.Angles(0, rng:NextNumber(0, 1.5), 0), RGB(46, 42, 42), { parent = model, deco = true })
	end
	local a = anchor(model, CFrame.new(b + Vector3.new(0, 5.9, 0)), "LavaSpout", 6, rng, RGB(255, 140, 60), { "GeyserErupt", 0.9, 0.45 })
	a:SetAttribute("FlashPower", 5)
	em(a, "Blobs", "Glow", 40, {
		Color = ColorSequence.new(RGB(255, 226, 150), RGB(255, 80, 20)),
		LightEmission = 1,
		LightInfluence = 0,
		Size = seq({ { 0, 2.2 }, { 1, 0.9 } }),
		Lifetime = NumberRange.new(1.6, 2.4),
		Speed = NumberRange.new(30, 48),
		SpreadAngle = Vector2.new(20, 20),
		Acceleration = Vector3.new(0, -70, 0),
	})
	em(a, "Fire", "Flame", 18, {
		Color = ColorSequence.new(RGB(255, 200, 100), RGB(255, 90, 30)),
		LightEmission = 1,
		LightInfluence = 0,
		Size = seq({ { 0, 3 }, { 1, 7 } }),
		Transparency = seq({ { 0, 0.1 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.9, 1.3),
		Speed = NumberRange.new(12, 20),
		SpreadAngle = Vector2.new(15, 15),
		Rotation = NumberRange.new(0, 360),
	})
	em(a, "Smoke", "Smoke", 12, {
		Color = ColorSequence.new(RGB(52, 46, 44)),
		LightInfluence = 0.6,
		Size = seq({ { 0, 3 }, { 1, 12 } }),
		Transparency = seq({ { 0, 0.3 }, { 1, 1 } }),
		Lifetime = NumberRange.new(3, 4),
		Speed = NumberRange.new(10, 18),
		SpreadAngle = Vector2.new(12, 12),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-30, 30),
		Rate = 1.2,
	})
	em(a, "Embers", "Glow", 0, {
		Color = ColorSequence.new(RGB(255, 200, 100), RGB(255, 80, 20)),
		LightEmission = 1,
		LightInfluence = 0,
		Size = seq({ { 0, 0.3 }, { 1, 0 } }),
		Lifetime = NumberRange.new(1.5, 2.5),
		Speed = NumberRange.new(3, 7),
		SpreadAngle = Vector2.new(30, 30),
		Rate = 4,
	})
end

-- Placement -----------------------------------------------------------------------------------------------

-- Scale = the whole feature (blocks, particles and all) is scaled up from its ground point, so it
-- holds its own next to the giant candy and toys
local PLAN = {
	Fernwood = { Kind = "SporePod", Count = 10, Gap = 110, Seed = 21, Scale = 1.35 },
	Riverbend = { Kind = "FishLeap", Count = 12, Gap = 70, Seed = 22, Water = true, Scale = 1 },
	TarPits = { Kind = "Cupcake", Count = 9, Gap = 110, Seed = 23, Scale = 1.6 },
	Redstone = { Kind = "Cannon", Count = 9, Gap = 110, Seed = 24, Scale = 1.8, Aim = true },
	Mirelight = { Kind = "FrostVent", Count = 10, Gap = 105, Seed = 25, Scale = 1.3 },
	Cinder = { Kind = "LavaSpout", Count = 10, Gap = 100, Seed = 26, Scale = 1.4 },
}

local function nearLandmark(x: number, z: number, r: number): boolean
	for _, l in Landmarks do
		if (l.Pos - Vector2.new(x, z)).Magnitude < r then
			return true
		end
	end
	return false
end

local function nearCamp(x: number, z: number, r: number): boolean
	for _, b in Biomes do
		if b.Camp and (b.Camp - Vector2.new(x, z)).Magnitude < (BiomesConfig.CampPadRadius or 44) + r then
			return true
		end
	end
	return false
end

local function landSpot(x: number, z: number, biome: string): number?
	local h
	for _, o in { { 0, 0 }, { 5, 0 }, { -5, 0 }, { 0, 5 }, { 0, -5 }, { 4, 4 }, { -4, -4 } } do
		local c = WS.CellAt(x + o[1], z + o[2])
		if c.Biome ~= biome or c.Kind ~= "ground" or c.Tier or (h and c.H ~= h) then
			return nil
		end
		h = c.H
	end
	if Network.RoadDist(x, z) < Network.RoadHalf + 9 or Network.PathDist(x, z) < 9 or Network.OnBridge(x, z, 12) then
		return nil
	end
	if nearLandmark(x, z, 40) or nearCamp(x, z, 12) or not Kit.IsFree(x, z, 11) then
		return nil
	end
	return h
end

local function waterSpot(x: number, z: number, biome: string): number?
	if WS.BiomeAt(x, z) ~= biome then
		return nil
	end
	for _, o in { { 0, 0 }, { 11, 0 }, { -11, 0 }, { 0, 11 }, { 0, -11 }, { 8, 8 }, { -8, -8 }, { 8, -8 }, { -8, 8 } } do
		if WS.CellAt(x + o[1], z + o[2]).Kind ~= "water" then
			return nil
		end
	end
	if Network.OnBridge(x, z, 30) then
		return nil
	end
	return WS.SeaLevel
end

-- v124: the cannons fire their confetti into the open. Score each of 16 directions by how far the
-- way is clear (no toy towers / walls / high ground / trees or props), pick the best; nil = no
-- direction is clear for at least 30 studs (the spot is skipped). The barrel points along -Z of
-- CFrame.Angles(0, yaw, 0), so direction = (-sin yaw, 0, -cos yaw).
local function aimYaw(x: number, z: number, h: number, rng: Random): number?
	local best, bestScore = nil, 0
	for i = 0, 15 do
		local yaw = i / 16 * math.pi * 2
		local dx, dz = -math.sin(yaw), -math.cos(yaw)
		local score = 66
		for d = 8, 66, 3 do
			local px, pz = x + dx * d, z + dz * d
			local c = WS.CellAt(px, pz)
			if c.Kind == "wall" or c.Tier or c.H > h + 3 or not Kit.IsFree(px, pz, 2) then
				score = d
				break
			end
		end
		score += rng:NextNumber(0, 2)
		if score > bestScore then
			best, bestScore = yaw, score
		end
	end
	return if bestScore >= 30 then best else nil
end

function BiomeFx.Build(parent: Instance): string
	local root = Instance.new("Folder")
	root.Name = "BiomeFx"
	local report = {}
	for biome, plan in PLAN do
		local def = Biomes[biome]
		local rng = Random.new(plan.Seed * 977)
		local R = def.Radius * 1.5
		local cands = {}
		for gx = def.Center.X - R, def.Center.X + R, 24 do
			for gz = def.Center.Y - R, def.Center.Y + R, 24 do
				local x = gx + rng:NextNumber(-10, 10)
				local z = gz + rng:NextNumber(-10, 10)
				local h = if plan.Water then waterSpot(x, z, biome) else landSpot(x, z, biome)
				if h then
					table.insert(cands, { x, h, z, rng:NextNumber() })
				end
			end
			task.wait()
		end
		table.sort(cands, function(a, b)
			return a[4] < b[4]
		end)
		local picked = {}
		for _, c in cands do
			if #picked >= plan.Count then
				break
			end
			local ok = true
			for _, p in picked do
				if Vector2.new(c[1] - p[1], c[3] - p[3]).Magnitude < plan.Gap then
					ok = false
					break
				end
			end
			if ok and (plan.Water or Kit.IsFree(c[1], c[3], 11)) then
				if plan.Aim then
					c[5] = aimYaw(c[1], c[3], c[2], rng)
					ok = c[5] ~= nil
				end
				if ok then
					table.insert(picked, c)
				end
			end
		end
		for i, c in picked do
			local model = Instance.new("Model")
			model.Name = "BiomeFx_" .. plan.Kind
			local seed = plan.Seed * 1000 + i
			local kit = VoxelKit.new(model, seed)
			local frng = Random.new(seed)
			local base = Vector3.new(c[1], c[2], c[3])
			local yaw = c[5] or frng:NextNumber(0, math.pi * 2)
			BUILD[plan.Kind](kit, model, base, CFrame.Angles(0, yaw, 0), frng)
			if c[5] then -- keep the firing lane clear of the props placed after us
				for d = 12, 44, 8 do
					Kit.Reserve(c[1] - math.sin(yaw) * d, c[3] - math.cos(yaw) * d, 5)
				end
			end
			if plan.Scale ~= 1 then
				model.WorldPivot = CFrame.new(base)
				model:ScaleTo(plan.Scale)
			end
			if not plan.Water then
				Kit.Reserve(c[1], c[3], 7 * plan.Scale)
			end
			model.Parent = root
		end
		table.insert(report, `{biome}={#picked}`)
	end
	root.Parent = parent
	table.sort(report)
	return table.concat(report, " ")
end

return BiomeFx
