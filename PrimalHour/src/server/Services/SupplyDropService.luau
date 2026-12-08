-- SupplyDropService: Chronos drone crates parachute into random spots every few minutes.
-- Smoke plume + beacon light, a map/compass pin (public for a short ping, VIP after),
-- a server-wide toast, and a hold-to-open prompt. Dinos are drawn to the beacon (Phase 5
-- listens to DropLanded).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local WorldConfig = require(Shared.Config.World)
local Biomes = require(Shared.Config.Biomes).List
local WorldShape = require(Shared.Modules.WorldShape)
local Signal = require(Shared.Modules.Signal)
local VfxEmitters = require(Shared.Modules.VfxEmitters)

local Services = ServerScriptService.Server.Services
local RewardService = require(Services.RewardService)
local MapPinService = require(Services.MapPinService)

local SupplyDropService = {}
SupplyDropService.DropLanded = Signal.new() -- (position, crateModel)
SupplyDropService.DropOpened = Signal.new() -- (player, position, isNight)

local Cfg = WorldConfig.SupplyDrops
local active = 0

local GroundFilter = require(Shared.Modules.GroundFilter)
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.IgnoreWater = false

local DRY = { ground = true, pad = true, bank = true, ice = true }

local function pickSpot(): (Vector3?, string?)
	groundParams.FilterDescendantsInstances = GroundFilter.List()
	for _ = 1, 40 do
		local x = math.random(-950, 950)
		local z = math.random(-950, 800)
		local biome = WorldShape.BiomeAt(x, z)
		if biome ~= "Outpost" and biome ~= "Fracture" and DRY[WorldShape.CellAt(x, z).Kind] then
			local hit = workspace:Raycast(Vector3.new(x, 700, z), Vector3.new(0, -900, 0), groundParams)
			if hit and hit.Material ~= Enum.Material.Water and hit.Material ~= Enum.Material.CrackedLava then
				return hit.Position, biome
			end
		end
	end
	return nil, nil
end

-- A proper Chronos supply crate (v102): olive steel box with a dark frame, orange hazard band, a lid
-- with carry handles, side latches and a stencilled panel, a blinking beacon on a little antenna, and
-- a striped eight-panel parachute on cords. Built around the origin (y = 0 is the ground under it).
local OLIVE = Color3.fromRGB(78, 92, 62)
local FRAME = Color3.fromRGB(42, 46, 40)
local ORANGE = Color3.fromRGB(255, 122, 26)
local CLOTH = Color3.fromRGB(245, 240, 226)

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, solid: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = solid == true
	p.CanQuery = solid == true
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function cord(parent: Instance, a: Vector3, b: Vector3)
	local len = (b - a).Magnitude
	local c = part(parent, "Cord", Vector3.new(0.12, 0.12, len), CFrame.lookAt((a + b) / 2, b), Color3.fromRGB(60, 60, 60))
	c.CastShadow = false
end

local function buildCrate(): (Model, BasePart, Model)
	local m = Instance.new("Model")
	m.Name = "SupplyDrop"
	local W, H = 4.8, 3.6 -- footprint / height of the box

	local root = part(m, "Base", Vector3.new(1, 1, 1), CFrame.new(), OLIVE)
	root.Transparency = 1
	m.PrimaryPart = root

	local crate = part(m, "Crate", Vector3.new(W - 0.3, H - 0.3, W - 0.3), CFrame.new(0, H / 2, 0), OLIVE, Enum.Material.SmoothPlastic, true)
	-- dark steel frame: corner posts, top and bottom rims
	local e = 0.38
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part(m, "Post", Vector3.new(e, H, e), CFrame.new(sx * (W - e) / 2, H / 2, sz * (W - e) / 2), FRAME)
		end
	end
	for _, y in { e / 2, H - e / 2 } do
		for _, s in { -1, 1 } do
			part(m, "Rim", Vector3.new(W, e, e), CFrame.new(0, y, s * (W - e) / 2), FRAME)
			part(m, "Rim", Vector3.new(e, e, W), CFrame.new(s * (W - e) / 2, y, 0), FRAME)
		end
	end
	-- orange hazard band and lid
	part(m, "Stripe", Vector3.new(W - 0.2, 0.55, W - 0.2), CFrame.new(0, H * 0.62, 0), ORANGE)
	part(m, "Lid", Vector3.new(W + 0.15, 0.32, W + 0.15), CFrame.new(0, H + 0.12, 0), FRAME)
	part(m, "LidTop", Vector3.new(W - 0.8, 0.12, W - 0.8), CFrame.new(0, H + 0.33, 0), OLIVE)
	for _, s in { -1, 1 } do
		-- carry handles on the lid
		part(m, "Handle", Vector3.new(1.4, 0.14, 0.14), CFrame.new(0, H + 0.62, s * 1.3), Color3.fromRGB(150, 155, 160))
		part(m, "HandleFoot", Vector3.new(0.14, 0.32, 0.14), CFrame.new(-0.65, H + 0.48, s * 1.3), Color3.fromRGB(150, 155, 160))
		part(m, "HandleFoot", Vector3.new(0.14, 0.32, 0.14), CFrame.new(0.65, H + 0.48, s * 1.3), Color3.fromRGB(150, 155, 160))
		-- side latches and skids
		part(m, "Latch", Vector3.new(0.5, 0.7, 0.18), CFrame.new(s * 1.2, H - 0.45, -(W / 2 + 0.05)), Color3.fromRGB(150, 155, 160))
		part(m, "Skid", Vector3.new(W, 0.3, 0.6), CFrame.new(0, -0.05, s * 1.5), FRAME)
	end
	-- stencilled panels (front and back)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.CanvasSize = Vector2.new(240, 160)
		gui.LightInfluence = 1
		gui.Parent = crate
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 0.42)
		label.Position = UDim2.fromScale(0, 0.06)
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextColor3 = Color3.fromRGB(235, 228, 205)
		label.Text = "SUPPLY"
		label.Parent = gui
		local sub = label:Clone()
		sub.Size = UDim2.fromScale(1, 0.2)
		sub.Position = UDim2.fromScale(0, 0.72)
		sub.Font = Enum.Font.GothamBold
		sub.TextColor3 = ORANGE
		sub.Text = "CHRONOS FIELD DROP"
		sub.Parent = gui
	end
	-- beacon on an antenna
	part(m, "Antenna", Vector3.new(0.15, 2.2, 0.15), CFrame.new(W / 2 - 0.5, H + 1.3, W / 2 - 0.5), Color3.fromRGB(40, 40, 40))
	local beacon = part(m, "Beacon", Vector3.new(0.7, 0.7, 0.7), CFrame.new(W / 2 - 0.5, H + 2.5, W / 2 - 0.5), Color3.fromRGB(255, 60, 40), Enum.Material.Neon)
	beacon.Shape = Enum.PartType.Ball
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 80, 40)
	light.Range = 26
	light.Brightness = 3
	light.Parent = beacon

	-- parachute: eight striped panels round a cap, cords down to the lid corners
	local chute = Instance.new("Model")
	chute.Name = "Parachute"
	local top = H + 13
	local R = 8.5
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local mid = Vector3.new(0, top - 1.6, 0) + dir * (R * 0.55)
		local cf = CFrame.lookAt(mid, mid + dir) * CFrame.Angles(math.rad(-24), 0, 0)
		part(chute, "Panel", Vector3.new(2 * R * math.sin(math.pi / 8) + 0.6, 0.25, R * 1.05), cf, if i % 2 == 0 then ORANGE else CLOTH, Enum.Material.Fabric)
	end
	local cap = part(chute, "Cap", Vector3.new(0.6, 3.4, 3.4), CFrame.new(0, top - 0.15, 0) * CFrame.Angles(0, 0, math.rad(90)), CLOTH, Enum.Material.Fabric)
	cap.Shape = Enum.PartType.Cylinder
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local rim = Vector3.new(math.cos(a) * R * 0.98, top - 3.6, math.sin(a) * R * 0.98)
		local corner = Vector3.new(math.sign(math.cos(a) + 1e-3) * (W / 2 - 0.3), H + 0.3, math.sign(math.sin(a) + 1e-3) * (W / 2 - 0.3))
		cord(chute, rim, corner)
	end
	chute.Parent = m
	return m, crate, chute
end
SupplyDropService.BuildModel = buildCrate -- (admin / preview)

local function open(player: Player, model: Model, biome: string, pinId: string)
	if model:GetAttribute("Opened") then
		return
	end
	model:SetAttribute("Opened", true)
	local tier = math.max(1, (Biomes[biome] and Biomes[biome].Tier) or 1)
	local loot = Cfg.Loot
	local rewards = {
		Credits = math.random(loot.CreditsMin, loot.CreditsMax) * tier,
		Amber = math.random(loot.AmberMin, loot.AmberMax),
		FossilShards = if math.random() < loot.FossilChance then 1 else 0,
	}
	RewardService.Grant(player, rewards, "Supply Drop", { Text = "SUPPLY DROP" })
	SupplyDropService.DropOpened:Fire(player, model.PrimaryPart.Position, ReplicatedStorage:GetAttribute("DN_Phase") == "Night")
	MapPinService.Remove(pinId)
	active -= 1
	task.delay(4, function()
		model:Destroy()
	end)
end

function SupplyDropService.SpawnDrop(): boolean
	if active >= Cfg.MaxActive then
		return false
	end
	local landing, biome = pickSpot()
	if not landing or not biome then
		return false
	end
	active += 1
	local model, crate, chute = buildCrate()
	local y = landing.Y + Cfg.SpawnHeight
	local spin = math.random() * math.pi * 2
	local t0 = os.clock()
	local function place(height: number)
		-- a gentle sway and slow turn under the canopy on the way down
		local t = os.clock() - t0
		local sway = if height > landing.Y + 0.05 then CFrame.Angles(math.sin(t * 1.3) * 0.06, 0, math.cos(t * 1.1) * 0.06) else CFrame.identity
		model:PivotTo(CFrame.new(landing.X, height - 0.25, landing.Z) * CFrame.Angles(0, spin + t * 0.25, 0) * sway)
	end
	place(y)
	model.Parent = workspace
	local pinId = MapPinService.Add("SupplyDrop", landing, {
		Label = "Supply Drop",
		Ttl = Cfg.Lifetime + Cfg.SpawnHeight / Cfg.FallSpeed,
		PublicSeconds = Cfg.PingSeconds,
	})
	for _, player in Players:GetPlayers() do
		RewardService.Toast(player, `SUPPLY DROP INBOUND: {Biomes[biome].DisplayName}`, "Drop")
	end

	-- Descend
	local connection
	connection = RunService.Heartbeat:Connect(function(dt)
		y -= Cfg.FallSpeed * dt
		if y <= landing.Y then
			y = landing.Y
			connection:Disconnect()
			place(y)
			-- the canopy drifts down beside the crate and fades away
			chute.Parent = workspace
			local TweenService = game:GetService("TweenService")
			local drift = Vector3.new(math.random(-6, 6), 0, math.random(-6, 6))
			for _, p in chute:GetDescendants() do
				if p:IsA("BasePart") then
					TweenService:Create(p, TweenInfo.new(2.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
						CFrame = p.CFrame + drift - Vector3.new(0, math.max(0, p.Position.Y - landing.Y - 0.5) * 0.85, 0),
						Transparency = 1,
					}):Play()
				end
			end
			game:GetService("Debris"):AddItem(chute, 2.5)
			-- signal flare: a sputtering red-orange flame on the beacon and a tall coloured smoke
			-- column you can spot from across the map
			local signal = Color3.fromRGB(255, 110, 60)
			VfxEmitters.Fire(model.Beacon, 0.7, Color3.fromRGB(255, 80, 50), { Tint = true, NoSmoke = true })
			VfxEmitters.Sparks(model.Beacon, 0.5, signal, { Rate = 1.5 })
			VfxEmitters.Smoke(model.Beacon, 2.2, signal, 0.6, { Lift = 9, Rate = 2.2 })
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = "Open"
			prompt.ObjectText = "Supply Drop"
			prompt.HoldDuration = Cfg.OpenTime
			prompt.MaxActivationDistance = 10
			prompt.RequiresLineOfSight = false
			prompt.Parent = crate
			prompt.Triggered:Connect(function(player)
				open(player, model, biome, pinId)
			end)
			game:GetService("ReplicatedStorage").Remotes.ItemFx:FireAllClients("DropLanded", landing, {})
			SupplyDropService.DropLanded:Fire(landing, model)
			return
		end
		place(y)
	end)

	task.delay(Cfg.Lifetime + Cfg.SpawnHeight / Cfg.FallSpeed, function()
		if model.Parent and not model:GetAttribute("Opened") then
			active -= 1
			model:Destroy()
			MapPinService.Remove(pinId)
		end
	end)
	return true
end

function SupplyDropService.Init()
	task.spawn(function()
		task.wait(45)
		while true do
			if #Players:GetPlayers() > 0 then
				SupplyDropService.SpawnDrop()
			end
			task.wait(math.random(Cfg.IntervalMin, Cfg.IntervalMax))
		end
	end)
end

return SupplyDropService
