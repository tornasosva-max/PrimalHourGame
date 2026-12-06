-- SkyCourseService: builds the wingsuit sky course (Config.Vehicles.SkyCourse) into
-- workspace.SkyCourse (always streamed in) and pays for sky rings.
--   * Updraft parts (invisible, tag "Updraft", attributes Radius / Top) with rising wind particles
--     and an "UPDRAFT" sign. The lift itself is applied by the gliding player's client
--     (VehicleController), like the rest of the wingsuit flight.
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

local function buildUpdraft(parent: Instance, u: SkyCourse.Updraft)
	local col = Instance.new("Part")
	col.Name = "Updraft_" .. u.Id
	col.Shape = Enum.PartType.Cylinder
	col.Size = Vector3.new(2, u.Radius * 2, u.Radius * 2)
	col.CFrame = CFrame.new(u.Base + Vector3.new(0, 1, 0)) * CFrame.Angles(0, 0, math.rad(90))
	col.Transparency = 1
	plain(col)
	col:SetAttribute("Radius", u.Radius)
	col:SetAttribute("Top", u.Top)
	CollectionService:AddTag(col, "Updraft")

	-- glowing swirl on the ground
	local pad = Instance.new("Part")
	pad.Name = "Pad"
	pad.Shape = Enum.PartType.Cylinder
	pad.Size = Vector3.new(0.3, u.Radius * 2, u.Radius * 2)
	pad.CFrame = CFrame.new(u.Base + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	pad.Material = Enum.Material.Neon
	pad.Color = Color3.fromRGB(150, 230, 255)
	pad.Transparency = 0.55
	plain(pad)
	pad.Parent = col

	-- wind streaks rushing up the column
	local emitterPart = Instance.new("Part")
	emitterPart.Name = "Emitter"
	emitterPart.Size = Vector3.new(u.Radius * 1.6, 1, u.Radius * 1.6)
	emitterPart.CFrame = CFrame.new(u.Base + Vector3.new(0, 1, 0))
	emitterPart.Transparency = 1
	plain(emitterPart)
	emitterPart.Parent = col
	local streaks = Instance.new("ParticleEmitter")
	streaks.Name = "Streaks"
	streaks.Texture = "rbxasset://textures/particles/smoke_main.dds"
	streaks.Color = ColorSequence.new(Color3.fromRGB(220, 245, 255))
	streaks.LightEmission = 0.4
	streaks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.5), NumberSequenceKeypoint.new(1, 5) })
	streaks.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.6), NumberSequenceKeypoint.new(0.8, 0.75), NumberSequenceKeypoint.new(1, 1) })
	streaks.Lifetime = NumberRange.new(3.5, 4.5)
	streaks.Speed = NumberRange.new(55, 70)
	streaks.Rate = 18
	streaks.EmissionDirection = Enum.NormalId.Top
	streaks.SpreadAngle = Vector2.new(4, 4)
	streaks.RotSpeed = NumberRange.new(-90, 90)
	streaks.Parent = emitterPart
	local leaves = Instance.new("ParticleEmitter")
	leaves.Name = "Leaves"
	leaves.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	leaves.Color = ColorSequence.new(Color3.fromRGB(180, 255, 200))
	leaves.LightEmission = 0.6
	leaves.Size = NumberSequence.new(0.5)
	leaves.Lifetime = NumberRange.new(3, 4)
	leaves.Speed = NumberRange.new(45, 65)
	leaves.Rate = 10
	leaves.EmissionDirection = Enum.NormalId.Top
	leaves.SpreadAngle = Vector2.new(8, 8)
	leaves.Parent = emitterPart

	-- sign: kids need to know what the glowing circle is for
	local board = Instance.new("BillboardGui")
	board.Name = "Sign"
	board.Size = UDim2.fromOffset(200, 50)
	board.StudsOffsetWorldSpace = Vector3.new(0, 9, 0)
	board.MaxDistance = 140
	board.AlwaysOnTop = false
	board.Parent = emitterPart
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0.6, 0)
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(180, 240, 255)
	title.TextStrokeTransparency = 0.2
	title.Text = "UPDRAFT"
	title.Parent = board
	local sub = Instance.new("TextLabel")
	sub.BackgroundTransparency = 1
	sub.Position = UDim2.fromScale(0, 0.6)
	sub.Size = UDim2.new(1, 0, 0.4, 0)
	sub.Font = Enum.Font.GothamBold
	sub.TextScaled = true
	sub.TextColor3 = Color3.new(1, 1, 1)
	sub.TextStrokeTransparency = 0.3
	sub.Text = "Step in with a Wingsuit to fly!"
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

local function build()
	local old = workspace:FindFirstChild("SkyCourse")
	if old then
		old:Destroy()
	end
	SkyCourse.Reset()
	local folder = Instance.new("Model")
	folder.Name = "SkyCourse"
	folder.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- every client always has it
	for _, u in SkyCourse.Updrafts() do
		buildUpdraft(folder, u)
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
