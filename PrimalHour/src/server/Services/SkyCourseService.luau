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

-- A geyser: a ring of dark rocks on a pale mineral crust with an orange rim, and a glowing pool in
-- the middle. The pool, light and particles are animated by every client (GeyserController) from
-- the shared cycle (SkyCourse.GeyserPhase), so it looks the same for everyone without any network.
-- The invisible "Updraft_<id>" marker keeps the tag/attributes the wingsuit code reads.
local function buildGeyser(parent: Instance, u: SkyCourse.Updraft)
	local r = u.Radius
	local base = u.Base
	local rng = Random.new(#u.Id * 7919 + math.floor(base.X))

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
	CollectionService:AddTag(col, "Updraft")

	local function disc(name: string, radius: number, height: number, y: number, color: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(height, radius * 2, radius * 2)
		p.CFrame = CFrame.new(base + Vector3.new(0, y, 0)) * CFrame.Angles(0, 0, math.rad(90))
		p.Color = color
		p.Material = material
		plain(p)
		p.Parent = col
		return p
	end
	-- pale sinter crust and a rusty-orange ring of hot-spring "bacteria" around the pool, sitting ON the
	-- flattened terrace (flattenPad) instead of half sunk into it
	disc("Crust", r * 1.9, 1.2, -0.2, Color3.fromRGB(226, 214, 186), Enum.Material.Limestone)
	disc("Mat", r * 1.3, 1.2, -0.05, Color3.fromRGB(214, 120, 50), Enum.Material.Sand)

	-- rocky rim (kept clear of the middle so you can walk in)
	for i = 1, 12 do
		local a = (i + rng:NextNumber(-0.25, 0.25)) / 12 * math.pi * 2
		local rock = Instance.new("Part")
		rock.Name = "Rock"
		rock.Size = Vector3.new(rng:NextNumber(r * 0.35, r * 0.55), rng:NextNumber(1.5, 3.5), rng:NextNumber(2.2, 3.6))
		local at = base + Vector3.new(math.cos(a), 0, math.sin(a)) * r * rng:NextNumber(1.05, 1.25)
		rock.CFrame = CFrame.lookAt(at, Vector3.new(base.X, at.Y, base.Z))
			* CFrame.Angles(rng:NextNumber(-0.25, -0.05), rng:NextNumber(-0.3, 0.3), rng:NextNumber(-0.2, 0.2))
			+ Vector3.new(0, rock.Size.Y * 0.25, 0)
		rock.Material = Enum.Material.Basalt
		local shade = rng:NextInteger(60, 95)
		rock.Color = Color3.fromRGB(shade, shade - 6, shade - 12)
		plain(rock) -- not solid: nobody gets stuck on the rim
		rock.Parent = col
	end

	-- the pool: glows brighter and brighter as the eruption builds (client-animated)
	local pool = disc("Pool", r * 0.9, 0.5, 0.65, Color3.fromRGB(30, 110, 190), Enum.Material.Neon)
	pool.Transparency = 0.4
	local light = Instance.new("PointLight")
	light.Name = "Glow"
	light.Color = Color3.fromRGB(140, 220, 255)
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
		Color = ColorSequence.new(Color3.fromRGB(245, 250, 255)),
		Size = seq({ { 0, r * 0.4 }, { 1, r * 1.2 } }),
		Transparency = seq({ { 0, 1 }, { 0.2, 0.65 }, { 1, 1 } }),
		Lifetime = NumberRange.new(3, 5),
		Speed = NumberRange.new(5, 12),
		SpreadAngle = Vector2.new(15, 15),
		RotSpeed = NumberRange.new(-30, 30),
		Rotation = NumberRange.new(0, 360),
		Rate = 3,
	})
	emitter(vent, "Bubbles", {
		Texture = VfxTextures.Bubble,
		FlipbookLayout = Enum.ParticleFlipbookLayout.None,
		Color = ColorSequence.new(Color3.fromRGB(200, 245, 255)),
		LightEmission = 0.4,
		Size = seq({ { 0, 0.3 }, { 1, 0.9 } }),
		Transparency = seq({ { 0, 0.2 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.3, 0.7),
		Speed = NumberRange.new(2, 6),
		SpreadAngle = Vector2.new(30, 30),
	})
	-- the jet: a tall column of white water and steam (lifetime/acceleration give ~150 studs)
	emitter(core, "Column", {
		Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 230, 255)),
		LightEmission = 0.25,
		Size = seq({ { 0, r * 0.35 }, { 0.5, r * 0.8 }, { 1, r * 1.5 } }),
		Transparency = seq({ { 0, 0.05 }, { 0.6, 0.35 }, { 1, 1 } }),
		Lifetime = NumberRange.new(1.8, 2.4),
		Speed = NumberRange.new(120, 155),
		Acceleration = Vector3.new(0, -55, 0),
		SpreadAngle = Vector2.new(4, 4),
		RotSpeed = NumberRange.new(-60, 60),
		Rotation = NumberRange.new(0, 360),
	})
	-- spray: droplets thrown out that rain back down around the basin
	emitter(core, "Spray", {
		Texture = VfxTextures.Droplet,
		FlipbookLayout = Enum.ParticleFlipbookLayout.None,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Color = ColorSequence.new(Color3.fromRGB(210, 240, 255)),
		LightEmission = 0.3,
		LightInfluence = 0.6,
		Size = seq({ { 0, 0.8 }, { 1, 0.4 } }),
		Transparency = seq({ { 0, 0 }, { 1, 0.6 } }),
		Lifetime = NumberRange.new(1.5, 2.6),
		Speed = NumberRange.new(55, 95),
		Acceleration = Vector3.new(0, -110, 0),
		SpreadAngle = Vector2.new(22, 22),
	})

	-- the jet itself: a solid water column + foamy crown, hidden until the client shoots them up
	local jet = Instance.new("Part")
	jet.Name = "Jet"
	jet.Shape = Enum.PartType.Cylinder
	jet.Size = Vector3.new(1, r * 0.7, r * 0.7)
	jet.CFrame = CFrame.new(base) * CFrame.Angles(0, 0, math.rad(90))
	jet.Color = Color3.fromRGB(225, 245, 255)
	jet.Material = Enum.Material.SmoothPlastic
	jet.Transparency = 1
	plain(jet)
	jet.Parent = col
	local crown = Instance.new("Part")
	crown.Name = "Crown"
	crown.Shape = Enum.PartType.Ball
	crown.Size = Vector3.new(r * 1.4, r * 1.4, r * 1.4)
	crown.CFrame = CFrame.new(base)
	crown.Color = Color3.fromRGB(245, 252, 255)
	crown.Material = Enum.Material.SmoothPlastic
	crown.Transparency = 1
	plain(crown)
	crown.Parent = col

	-- sign: kids need to know what it does
	local board = Instance.new("BillboardGui")
	board.Name = "Sign"
	board.Size = UDim2.fromOffset(220, 54)
	board.StudsOffsetWorldSpace = Vector3.new(0, 10, 0)
	board.MaxDistance = 120
	board.AlwaysOnTop = false
	board.Parent = vent
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0.6, 0)
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(150, 225, 255)
	title.TextStrokeTransparency = 0.2
	title.Text = "GEYSER"
	title.Parent = board
	local sub = Instance.new("TextLabel")
	sub.BackgroundTransparency = 1
	sub.Position = UDim2.fromScale(0, 0.6)
	sub.Size = UDim2.new(1, 0, 0.4, 0)
	sub.Font = Enum.Font.GothamBold
	sub.TextScaled = true
	sub.TextColor3 = Color3.new(1, 1, 1)
	sub.TextStrokeTransparency = 0.3
	sub.Text = "Stand in it when it ERUPTS to fly!"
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
-- stepped pad of pale sinter blocks (studs on top) that hides any 1-3 stud step it stands on.
local SINTER = { Color3.fromRGB(226, 220, 204), Color3.fromRGB(210, 204, 188), Color3.fromRGB(194, 188, 172) }
local function flattenPad(u: SkyCourse.Updraft, parent: Instance)
	local base = u.Base
	local pad = math.ceil(u.Radius * 2.4 / 2) * 2
	for k = 0, 2 do
		local half = pad + k * 3
		local p = Instance.new("Part")
		p.Name = "GeyserPad"
		p.Anchored = true
		p.Material = Enum.Material.Plastic
		p.TopSurface = Enum.SurfaceType.Studs
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Color = SINTER[k + 1]
		p.Size = Vector3.new(half * 2, 2, half * 2)
		p.CFrame = CFrame.new(base.X, base.Y - 1 - k * 2, base.Z)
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
		if d:IsA("Model") and PLANTS[d.Name] then
			local p = d:GetPivot().Position
			for _, u in ups do
				if Vector3.new(p.X - u.Base.X, 0, p.Z - u.Base.Z).Magnitude < u.Radius * 2.6 + 6 then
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
