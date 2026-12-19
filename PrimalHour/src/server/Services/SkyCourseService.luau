-- SkyCourseService: builds the wingsuit sky course (Config.Vehicles.SkyCourse) into
-- workspace.SkyCourse (always streamed in) and pays for sky rings.
--   * Geysers (v98): rock rim, mineral crust, glowing pool, steam / water-jet particles and a "GEYSER"
--     sign, around an invisible marker (tag "Updraft", attributes Radius / Top / CycleOffset).
--     GeyserController (client) animates the charge-up and eruption; VehicleController launches
--     players standing in an erupting geyser and applies the steam lift to gliding wingsuits.
--   * Ring models (attribute RingId): a hoop of glowing segments. The client reports a fly-through;
--     the server checks you're gliding and actually near that ring, then pays RingReward once per
--     RingCooldown per ring.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Vehicles = require(Shared.Config.Vehicles)
local SkyCourse = require(Shared.Modules.SkyCourse)
local Net = require(Shared.Modules.Net)
local VfxTextures = require(Shared.Config.VfxTextures)
local WorldShape = require(Shared.Modules.WorldShape)

local Services = ServerScriptService.Server.Services
local RewardService = require(Services.RewardService)

local Course = Vehicles.SkyCourse

local SkyCourseService = {}

local ringById: { [string]: CFrame } = {}
local collected: { [Player]: { [string]: number } } = {}

local function plain(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
end

local function seq(points: { { number } }): NumberSequence
	local kps = {}
	for _, p in points do
		table.insert(kps, NumberSequenceKeypoint.new(p[1], p[2]))
	end
	return NumberSequence.new(kps)
end

-- Particles use the game's own sprites (VfxTextures): billowing smoke flipbook by default.
local function emitter(parent: Instance, name: string, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Texture = VfxTextures.Smoke
	e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	e.EmissionDirection = Enum.NormalId.Top
	e.Rate = 0
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

-- v123: every eruption is themed to the biome it stands in (the launch, lift and timing are the same
-- everywhere). The pool colours ride on the marker (attributes Deep / Hot / Peak) for GeyserController.
--   Fernwood   SPORE BLOOM    a ring of giant petals; a green spore burst and drifting leaves
--   Riverbend  BLOWHOLE       (v124 Shipwreck Bay) sandstone and coral; a turquoise sea-spray jet
--   Candy      SODA FOUNTAIN  pastel candy blocks; fizzy pink foam and bubbles
--   Toy        TOY LAUNCHER   stacked toy blocks round a spring pad; a confetti blast
--   Ice Age    FROST GEYSER   ice shards; a column of snow and glittering ice
--   Magma      LAVA VENT      basalt with glowing cracks; a fire fountain, embers and black smoke
local function RGB(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local THEMES = {
	Fernwood = {
		Title = "SPORE BLOOM", Sub = "Stand in it when it BURSTS to fly!", TitleColor = RGB(180, 255, 140),
		Pad = { RGB(98, 150, 64), RGB(88, 138, 58), RGB(112, 84, 58) },
		Rim = { RGB(236, 84, 76), RGB(248, 150, 60), RGB(240, 120, 150) }, RimH = { 5, 7.5 }, RimW = 0.5, Tilt = 0.5,
		Crust = RGB(112, 84, 58), Ring = RGB(150, 210, 90),
		Deep = RGB(60, 140, 60), Hot = RGB(190, 255, 120), Peak = RGB(250, 255, 210),
		Steam = RGB(210, 245, 190), Column = { RGB(230, 255, 170), RGB(140, 214, 100) }, ColumnTex = "Smoke",
		Spray = RGB(200, 240, 120), SprayTex = "Leaf", Bubbles = RGB(220, 255, 160),
		Jet = RGB(170, 236, 120), Crown = RGB(220, 255, 170), Light = RGB(180, 255, 130),
	},
	Riverbend = { -- v124 Shipwreck Bay: a sea blowhole in sandstone and coral, turquoise water
		Title = "BLOWHOLE", Sub = "Stand in it when it BLOWS to fly!", TitleColor = RGB(120, 235, 230), Wet = true,
		Pad = { RGB(214, 180, 128), RGB(204, 168, 116), RGB(190, 152, 104) },
		Rim = { RGB(204, 168, 116), RGB(190, 152, 104), RGB(244, 130, 120), RGB(250, 180, 120) }, RimH = { 2, 4 }, RimW = 0.5, Tilt = -0.15,
		Crust = RGB(234, 214, 162), Ring = RGB(70, 204, 204),
		Deep = RGB(20, 130, 160), Hot = RGB(90, 230, 220), Peak = RGB(235, 255, 252),
		Steam = RGB(245, 250, 255), Column = { RGB(255, 255, 255), RGB(190, 230, 255) }, ColumnTex = "Smoke",
		Spray = RGB(210, 240, 255), SprayTex = "Droplet", Bubbles = RGB(200, 245, 255),
		Jet = RGB(225, 245, 255), Crown = RGB(245, 252, 255), Light = RGB(140, 220, 255),
	},
	TarPits = {
		Title = "SODA FOUNTAIN", Sub = "Stand in it when it FIZZES to fly!", TitleColor = RGB(255, 150, 200), Wet = true,
		Pad = { RGB(250, 236, 226), RGB(246, 184, 208), RGB(212, 160, 104) },
		Rim = { RGB(246, 160, 196), RGB(176, 226, 206), RGB(250, 226, 150), RGB(200, 176, 236) }, RimH = { 2.5, 5 }, RimW = 0.45, Tilt = 0.1,
		Crust = RGB(212, 160, 104), Ring = RGB(255, 200, 220),
		Deep = RGB(196, 60, 116), Hot = RGB(255, 140, 190), Peak = RGB(255, 236, 246),
		Steam = RGB(255, 230, 240), Column = { RGB(255, 246, 250), RGB(255, 170, 210) }, ColumnTex = "Smoke",
		Spray = RGB(255, 200, 225), SprayTex = "Bubble", Bubbles = RGB(255, 220, 235),
		Jet = RGB(255, 200, 225), Crown = RGB(255, 240, 248), Light = RGB(255, 150, 200),
	},
	Redstone = {
		Title = "TOY LAUNCHER", Sub = "Stand on it when it POPS to fly!", TitleColor = RGB(255, 214, 80),
		Pad = { RGB(64, 120, 206), RGB(244, 196, 60), RGB(214, 70, 64) },
		Rim = { RGB(214, 70, 64), RGB(64, 120, 206), RGB(244, 196, 60), RGB(76, 168, 92) }, RimH = { 3, 5 }, RimW = 0.4, Tilt = 0,
		Crust = RGB(242, 238, 228), Ring = RGB(244, 196, 60),
		Deep = RGB(64, 120, 206), Hot = RGB(255, 214, 80), Peak = RGB(255, 255, 255),
		Steam = RGB(255, 250, 240), Column = { RGB(255, 90, 80), RGB(255, 214, 80), RGB(80, 150, 255), RGB(90, 210, 110) }, ColumnTex = "Debris",
		Spray = RGB(255, 230, 120), SprayTex = "Star", Bubbles = RGB(255, 236, 150),
		Jet = RGB(244, 196, 60), Crown = RGB(214, 70, 64), Light = RGB(255, 214, 120),
	},
	Mirelight = {
		Title = "FROST GEYSER", Sub = "Stand in it when it ERUPTS to fly!", TitleColor = RGB(190, 240, 255),
		Pad = { RGB(226, 236, 246), RGB(206, 222, 238), RGB(186, 206, 228) },
		Rim = { RGB(176, 214, 238), RGB(156, 202, 232), RGB(246, 250, 255) }, RimH = { 5, 9 }, RimW = 0.28, Tilt = 0.3, RimSmooth = true,
		Crust = RGB(246, 250, 255), Ring = RGB(150, 210, 240),
		Deep = RGB(50, 130, 200), Hot = RGB(160, 235, 255), Peak = RGB(250, 255, 255),
		Steam = RGB(240, 250, 255), Column = { RGB(255, 255, 255), RGB(200, 235, 255) }, ColumnTex = "Smoke",
		Spray = RGB(210, 240, 255), SprayTex = "Shards", Bubbles = RGB(220, 245, 255),
		Jet = RGB(220, 242, 255), Crown = RGB(250, 253, 255), Light = RGB(150, 220, 255),
	},
	Cinder = {
		Title = "LAVA VENT", Sub = "Stand in it when it BLOWS to fly!", TitleColor = RGB(255, 150, 70),
		Pad = { RGB(70, 62, 60), RGB(58, 52, 52), RGB(46, 42, 42) },
		Rim = { RGB(58, 54, 56), RGB(48, 45, 48), RGB(66, 61, 62) }, RimH = { 2, 4.5 }, RimW = 0.55, Tilt = -0.1, RimGlow = RGB(255, 112, 30),
		Crust = RGB(40, 36, 38), Ring = RGB(255, 112, 30), RingNeon = true,
		Deep = RGB(150, 36, 8), Hot = RGB(255, 120, 30), Peak = RGB(255, 226, 150),
		Steam = RGB(80, 72, 70), Column = { RGB(255, 200, 100), RGB(255, 90, 30), RGB(60, 52, 50) }, ColumnTex = "Flame", ColumnGlow = true,
		Spray = RGB(255, 150, 60), SprayTex = "Glow", Bubbles = RGB(255, 160, 60),
		Jet = RGB(255, 120, 30), JetNeon = true, Crown = RGB(70, 62, 60), Light = RGB(255, 140, 60),
	},
}
THEMES.Outpost = THEMES.Fernwood
THEMES.Fracture = THEMES.Mirelight

local FLIP = { Smoke = "4x4", Flame = "4x4", Debris = "2x2", Leaf = "2x2", Shards = "2x2" }

local function themeAt(base: Vector3)
	return THEMES[WorldShape.BiomeAt(base.X, base.Z)] or THEMES.Riverbend
end

local function colorSeq(list: { Color3 }): ColorSequence
	if #list == 1 then
		return ColorSequence.new(list[1])
	end
	local kps = {}
	for i, c in list do
		table.insert(kps, ColorSequenceKeypoint.new((i - 1) / (#list - 1), c))
	end
	return ColorSequence.new(kps)
end

local function texture(e: ParticleEmitter, name: string)
	e.Texture = VfxTextures[name] or VfxTextures.Smoke
	local flip = FLIP[name]
	if flip == "4x4" then
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	elseif flip == "2x2" then
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2
		e.FlipbookMode = Enum.ParticleFlipbookMode.Random
		e.FlipbookFramerate = NumberRange.new(1, 2)
	else
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.None
	end
end

-- A themed eruption: a ring of blocks round a studded pad and a glowing pool. The pool, light and
-- particles are animated by every client (GeyserController) from the shared cycle
-- (SkyCourse.GeyserPhase), so it looks the same for everyone without any network.
-- The invisible "Updraft_<id>" marker keeps the tag/attributes the wingsuit code reads.
local function buildGeyser(parent: Instance, u: SkyCourse.Updraft)
	local r = u.Radius
	local base = u.Base
	local rng = Random.new(#u.Id * 7919 + math.floor(base.X))
	local th = themeAt(base)

	local col = Instance.new("Part")
	col.Name = "Updraft_" .. u.Id
	col.Shape = Enum.PartType.Cylinder
	col.Size = Vector3.new(2, r * 2, r * 2)
	col.CFrame = CFrame.new(base + Vector3.new(0, 1, 0)) * CFrame.Angles(0, 0, math.rad(90))
	col.Transparency = 1
	plain(col)
	col:SetAttribute("Radius", r)
	col:SetAttribute("Top", u.Top)
	col:SetAttribute("CycleOffset", u.Offset)
	col:SetAttribute("Deep", th.Deep)
	col:SetAttribute("Hot", th.Hot)
	col:SetAttribute("Peak", th.Peak)
	col:SetAttribute("Wet", th.Wet == true)
	CollectionService:AddTag(col, "Updraft")

	local function slab(name: string, w: number, h: number, y: number, color: Color3, material: Enum.Material, yaw: number?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = Vector3.new(w, h, w)
		p.CFrame = CFrame.new(base + Vector3.new(0, y, 0)) * CFrame.Angles(0, yaw or 0, 0)
		p.Color = color
		p.Material = material
		p.TopSurface = if material == Enum.Material.Plastic then Enum.SurfaceType.Studs else Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		plain(p)
		p.Parent = col
		return p
	end
	-- crust + coloured ring round the pool, sitting ON the pad
	slab("Crust", r * 2.9, 1.2, -0.2, th.Crust, Enum.Material.Plastic, math.pi / 4)
	slab("Mat", r * 2.1, 1.2, -0.05, th.Ring, if th.RingNeon then Enum.Material.Neon else Enum.Material.Plastic)

	-- the rim: a ring of themed blocks (petals / stones / candy / toy blocks / ice shards / basalt),
	-- not solid, so nobody gets stuck on it
	for i = 1, 12 do
		local a = (i + rng:NextNumber(-0.2, 0.2)) / 12 * math.pi * 2
		local h = rng:NextNumber(th.RimH[1], th.RimH[2])
		local w = r * th.RimW * rng:NextNumber(0.85, 1.15)
		local at = base + Vector3.new(math.cos(a), 0, math.sin(a)) * r * rng:NextNumber(1.1, 1.3)
		local rock = Instance.new("Part")
		rock.Name = "Rock"
		rock.Size = Vector3.new(w, h, math.max(1.6, w * 0.8))
		rock.CFrame = CFrame.lookAt(at, Vector3.new(base.X, at.Y, base.Z)) * CFrame.Angles(-(th.Tilt + rng:NextNumber(-0.08, 0.08)), 0, rng:NextNumber(-0.08, 0.08)) + Vector3.new(0, h * 0.42, 0)
		rock.Color = th.Rim[(i - 1) % #th.Rim + 1]
		rock.Material = if th.RimSmooth then Enum.Material.SmoothPlastic else Enum.Material.Plastic
		rock.Reflectance = if th.RimSmooth then 0.1 else 0
		rock.TopSurface = if th.RimSmooth then Enum.SurfaceType.Smooth else Enum.SurfaceType.Studs
		plain(rock)
		rock.Parent = col
		if th.RimGlow and i % 3 == 0 then
			local crack = Instance.new("Part")
			crack.Name = "Crack"
			crack.Size = Vector3.new(0.5, h * 0.7, 0.3)
			crack.CFrame = rock.CFrame * CFrame.new(0, 0, -rock.Size.Z / 2 - 0.05)
			crack.Color = th.RimGlow
			crack.Material = Enum.Material.Neon
			plain(crack)
			crack.Parent = col
		end
	end

	-- the pool: glows brighter and brighter as the eruption builds (client-animated)
	local pool = slab("Pool", r * 1.6, 0.5, 0.65, th.Deep, Enum.Material.Neon)
	pool.Transparency = 0.4
	local light = Instance.new("PointLight")
	light.Name = "Glow"
	light.Color = th.Light
	light.Range = r * 2
	light.Brightness = 0
	light.Shadows = false
	light.Parent = pool

	local vent = Instance.new("Part")
	vent.Name = "Emitter"
	vent.Size = Vector3.new(r * 1.4, 0.5, r * 1.4)
	vent.CFrame = CFrame.new(base + Vector3.new(0, 0.8, 0))
	vent.Transparency = 1
	plain(vent)
	vent.Parent = col
	local core = Instance.new("Attachment") -- the jet itself leaves from a tight spot in the middle
	core.Name = "Core"
	core.Parent = vent

	emitter(vent, "Steam", {
		Color = ColorSequence.new(th.Steam),
		Size = seq({ { 0, r * 0.4 }, { 1, r * 1.2 } }),
		Transparency = seq({ { 0, 1 }, { 0.2, 0.65 }, { 1, 1 } }),
		Lifetime = NumberRange.new(3, 5),
		Speed = NumberRange.new(5, 12),
		SpreadAngle = Vector2.new(15, 15),
		RotSpeed = NumberRange.new(-30, 30),
		Rotation = NumberRange.new(0, 360),
		Rate = 3,
	})
	local bubbles = emitter(vent, "Bubbles", {
		Color = ColorSequence.new(th.Bubbles),
		LightEmission = 0.4,
		Size = seq({ { 0, 0.3 }, { 1, 0.9 } }),
		Transparency = seq({ { 0, 0.2 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.3, 0.7),
		Speed = NumberRange.new(2, 6),
		SpreadAngle = Vector2.new(30, 30),
	})
	texture(bubbles, if th.ColumnGlow then "Glow" else "Bubble")
	-- the column (lifetime/acceleration give ~150 studs)
	local column = emitter(core, "Column", {
		Color = colorSeq(th.Column),
		LightEmission = if th.ColumnGlow then 0.8 else 0.25,
		Size = seq({ { 0, r * 0.35 }, { 0.5, r * 0.8 }, { 1, r * 1.5 } }),
		Transparency = seq({ { 0, 0.05 }, { 0.6, 0.35 }, { 1, 1 } }),
		Lifetime = NumberRange.new(1.8, 2.4),
		Speed = NumberRange.new(120, 155),
		Acceleration = Vector3.new(0, -55, 0),
		SpreadAngle = Vector2.new(4, 4),
		RotSpeed = NumberRange.new(-60, 60),
		Rotation = NumberRange.new(0, 360),
	})
	texture(column, th.ColumnTex)
	if th.ColumnTex == "Debris" then -- confetti: small bits, not big puffs
		column.Size = seq({ { 0, 1.2 }, { 1, 1.6 } })
		column.SpreadAngle = Vector2.new(10, 10)
	end
	-- spray: bits thrown out that rain back down around the basin
	local spray = emitter(core, "Spray", {
		Color = ColorSequence.new(th.Spray),
		LightEmission = if th.ColumnGlow then 1 else 0.3,
		LightInfluence = if th.ColumnGlow then 0 else 0.6,
		Size = seq({ { 0, 0.8 }, { 1, 0.4 } }),
		Transparency = seq({ { 0, 0 }, { 1, 0.6 } }),
		Lifetime = NumberRange.new(1.5, 2.6),
		Speed = NumberRange.new(55, 95),
		Acceleration = Vector3.new(0, -110, 0),
		SpreadAngle = Vector2.new(22, 22),
		RotSpeed = NumberRange.new(-200, 200),
	})
	texture(spray, th.SprayTex)
	if th.SprayTex == "Droplet" then
		spray.Orientation = Enum.ParticleOrientation.VelocityParallel
	end

	-- the jet itself: a solid square column + crown block, hidden until the client shoots them up
	local jet = Instance.new("Part")
	jet.Name = "Jet"
	jet.Size = Vector3.new(1, r * 0.7, r * 0.7)
	jet.CFrame = CFrame.new(base) * CFrame.Angles(0, 0, math.rad(90))
	jet.Color = th.Jet
	jet.Material = if th.JetNeon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	jet.Transparency = 1
	plain(jet)
	jet.Parent = col
	local crown = Instance.new("Part")
	crown.Name = "Crown"
	crown.Size = Vector3.new(r * 1.4, r * 1.4, r * 1.4)
	crown.CFrame = CFrame.new(base)
	crown.Color = th.Crown
	crown.Material = Enum.Material.SmoothPlastic
	crown.Transparency = 1
	plain(crown)
	crown.Parent = col

	-- sign: kids need to know what it does
	local board = Instance.new("BillboardGui")
	board.Name = "Sign"
	board.Size = UDim2.fromOffset(240, 54)
	board.StudsOffsetWorldSpace = Vector3.new(0, 11, 0)
	board.MaxDistance = 120
	board.AlwaysOnTop = false
	board.Parent = vent
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0.6, 0)
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.TextColor3 = th.TitleColor
	title.TextStrokeTransparency = 0.2
	title.Text = th.Title
	title.Parent = board
	local sub = Instance.new("TextLabel")
	sub.BackgroundTransparency = 1
	sub.Position = UDim2.fromScale(0, 0.6)
	sub.Size = UDim2.new(1, 0, 0.4, 0)
	sub.Font = Enum.Font.GothamBold
	sub.TextScaled = true
	sub.TextColor3 = Color3.new(1, 1, 1)
	sub.TextStrokeTransparency = 0.3
	sub.Text = th.Sub
	sub.Parent = board

	col.Parent = parent
end

local SEGMENTS = 12
local function buildRing(parent: Instance, r: SkyCourse.Ring)
	local m = Instance.new("Model")
	m.Name = "Ring_" .. r.Id
	m:SetAttribute("RingId", r.Id)
	m:SetAttribute("Radius", r.Radius)
	local seg = 2 * math.pi * r.Radius / SEGMENTS + 0.4
	local center: BasePart? = nil
	for i = 1, SEGMENTS do
		local a = (i - 0.5) / SEGMENTS * math.pi * 2
		local p = Instance.new("Part")
		p.Name = "Seg"
		p.Size = Vector3.new(seg, 1.1, 1.1)
		p.Material = Enum.Material.Neon
		p.Color = if i % 2 == 0 then Color3.fromRGB(255, 200, 60) else Color3.fromRGB(255, 140, 40)
		p.CFrame = r.CFrame * CFrame.Angles(0, 0, a) * CFrame.new(0, r.Radius, 0)
		p.Transparency = 1 -- hidden: each client shows them only during its own geyser glide
		plain(p)
		p.Parent = m
	end
	local hub = Instance.new("Part")
	hub.Name = "Center"
	hub.Size = Vector3.new(1, 1, 1)
	hub.Transparency = 1
	hub.CFrame = r.CFrame
	plain(hub)
	hub.Parent = m
	center = hub
	m.PrimaryPart = center
	m.Parent = parent
end

-- Geysers used to be dropped onto whatever slope was there, so half of each one sank into the hillside.
-- Carve a level stone terrace for each: cut the hill away above the pool height (a cone that widens
-- upward, so the uphill side becomes a gentle bowl) and build a sloped mound below it (widening
-- downward), then top it with pale sinter rock. The pad's top is the geyser's base height, so the
-- shared SkyCourse.Updrafts() maths still agrees on every client.
-- v121 blocky valley: no terrain any more. The ground is level blocks, so each geyser just gets a
-- stepped pad of blocks (studs on top) that hides any 1-3 stud step it stands on.
-- v123: in its own biome's colours (moss, river pebbles, candy, toy blocks, snow, basalt)
local function flattenPad(u: SkyCourse.Updraft, parent: Instance)
	local base = u.Base
	local th = themeAt(base)
	local pad = math.ceil(u.Radius * 2.4 / 2) * 2
	for k = 0, 2 do
		local half = pad + k * 3
		local p = Instance.new("Part")
		p.Name = "GeyserPad"
		p.Anchored = true
		p.Material = Enum.Material.Plastic
		p.TopSurface = Enum.SurfaceType.Studs
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Color = th.Pad[k + 1]
		-- (v162: a hair proud of the ground blocks on every side, they flickered when level with them)
		p.Size = Vector3.new(half * 2 + 0.12, 2, half * 2 + 0.12)
		p.CFrame = CFrame.new(base.X, base.Y - 0.94 - k * 2, base.Z)
		p.CanTouch = false
		p.Parent = parent
	end
end

-- Clear a small glade of plants around each geyser so the eruption can be seen from a distance
-- (the Gate geyser stands in thick canopy forest). Only plant models: rocks and hazards stay.
local PLANTS = { CanopyTree = true, Cycad = true, Fern = true, TreeFern = true, Flowers = true, GrassTuft = true }
local function clearGlades(ups: { SkyCourse.Updraft })
	local world = workspace:FindFirstChild("World")
	if not world then
		return
	end
	local doomed = {}
	for _, d in world:GetDescendants() do
		-- (v123: and the block trees, whose crowns are wide, so they keep a bit further back)
		local block = d:IsA("Model") and string.sub(d.Name, 1, 10) == "BlockTree_"
		if d:IsA("Model") and (PLANTS[d.Name] or block) then
			local p = d:GetPivot().Position
			for _, u in ups do
				if Vector3.new(p.X - u.Base.X, 0, p.Z - u.Base.Z).Magnitude < u.Radius * 2.6 + (if block then 14 else 6) then
					table.insert(doomed, d)
					break
				end
			end
		end
	end
	for _, d in doomed do
		d:Destroy()
	end
end

local function build()
	local old = workspace:FindFirstChild("SkyCourse")
	if old then
		old:Destroy()
	end
	SkyCourse.Reset()
	local folder = Instance.new("Model")
	folder.Name = "SkyCourse"
	folder.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- every client always has it
	pcall(clearGlades, SkyCourse.Updrafts())
	for _, u in SkyCourse.Updrafts() do
		pcall(flattenPad, u, folder)
	end
	for _, u in SkyCourse.Updrafts() do
		buildGeyser(folder, u)
	end
	for _, r in SkyCourse.Rings() do
		ringById[r.Id] = r.CFrame
		buildRing(folder, r)
	end
	folder.Parent = workspace
end

local function onRing(player: Player, ringId: any)
	if type(ringId) ~= "string" then
		return
	end
	local cf = ringById[ringId]
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not cf or not root or not character:GetAttribute("Gliding") then
		return
	end
	if (root.Position - cf.Position).Magnitude > Course.RingRadius + 25 then
		return -- not actually there (lag allowance included)
	end
	local mine = collected[player] or {}
	collected[player] = mine
	local now = os.clock()
	if (mine[ringId] or 0) > now then
		return
	end
	mine[ringId] = now + Course.RingCooldown
	RewardService.Grant(player, { Credits = Course.RingReward }, "SkyRing", { Text = "SKY RING" })
	pcall(function()
		require(ServerScriptService.Server.Services.RetentionService).Record(player, "Rings", 1) -- weekly board
	end)
	Net.Get("SkyRing"):FireClient(player, ringId, Course.RingCooldown)
end

function SkyCourseService.Init()
	local ok, err = pcall(build)
	if not ok then
		warn("[SkyCourse]", err)
	end
	Net.OnServerEvent("SkyRing", 6, 2, onRing)
	Players.PlayerRemoving:Connect(function(p)
		collected[p] = nil
	end)
end

return SkyCourseService
