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

local Services = ServerScriptService.Server.Services
local RewardService = require(Services.RewardService)
local MapPinService = require(Services.MapPinService)

local SupplyDropService = {}
SupplyDropService.DropLanded = Signal.new() -- (position, crateModel)
SupplyDropService.DropOpened = Signal.new() -- (player, position, isNight)

local Cfg = WorldConfig.SupplyDrops
local active = 0

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { workspace.Terrain }
groundParams.IgnoreWater = false

local function pickSpot(): (Vector3?, string?)
	for _ = 1, 40 do
		local x = math.random(-950, 950)
		local z = math.random(-950, 800)
		local biome = WorldShape.BiomeAt(x, z)
		if biome ~= "Outpost" and biome ~= "Fracture" then
			local hit = workspace:Raycast(Vector3.new(x, 700, z), Vector3.new(0, -900, 0), groundParams)
			if hit and hit.Material ~= Enum.Material.Water and hit.Material ~= Enum.Material.CrackedLava then
				return hit.Position, biome
			end
		end
	end
	return nil, nil
end

local function buildCrate(): (Model, BasePart, BasePart)
	local m = Instance.new("Model")
	m.Name = "SupplyDrop"
	local crate = Instance.new("Part")
	crate.Name = "Crate"
	crate.Size = Vector3.new(5, 4, 5)
	crate.Color = Color3.fromRGB(70, 80, 60)
	crate.Material = Enum.Material.Metal
	crate.Anchored = true
	crate.Parent = m
	local stripe = Instance.new("Part")
	stripe.Name = "Stripe"
	stripe.Size = Vector3.new(5.1, 1, 5.1)
	stripe.Color = Color3.fromRGB(255, 122, 26)
	stripe.Material = Enum.Material.SmoothPlastic
	stripe.Anchored = true
	stripe.CanCollide = false
	stripe.Parent = m
	local chute = Instance.new("Part")
	chute.Name = "Parachute"
	chute.Shape = Enum.PartType.Ball
	chute.Size = Vector3.new(16, 6, 16)
	chute.Color = Color3.fromRGB(255, 122, 26)
	chute.Material = Enum.Material.Fabric
	chute.Anchored = true
	chute.CanCollide = false
	chute.Parent = m
	local beacon = Instance.new("Part")
	beacon.Name = "Beacon"
	beacon.Shape = Enum.PartType.Ball
	beacon.Size = Vector3.new(1, 1, 1)
	beacon.Color = Color3.fromRGB(255, 60, 40)
	beacon.Material = Enum.Material.Neon
	beacon.Anchored = true
	beacon.CanCollide = false
	beacon.Parent = m
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 80, 40)
	light.Range = 26
	light.Brightness = 3
	light.Parent = beacon
	m.PrimaryPart = crate
	return m, crate, chute
end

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
	local function place(height: number)
		local cf = CFrame.new(landing.X, height, landing.Z)
		crate.CFrame = cf * CFrame.new(0, 2, 0)
		model.Stripe.CFrame = cf * CFrame.new(0, 2, 0)
		model.Beacon.CFrame = cf * CFrame.new(0, 4.6, 0)
		chute.CFrame = cf * CFrame.new(0, 14, 0)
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
			chute:Destroy()
			-- smoke plume
			local smoke = Instance.new("Smoke")
			smoke.Color = Color3.fromRGB(255, 120, 60)
			smoke.Opacity = 0.35
			smoke.RiseVelocity = 14
			smoke.Size = 6
			smoke.Parent = model.Beacon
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
