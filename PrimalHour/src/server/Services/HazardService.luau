-- HazardService: lava burns, methane vent eruptions, the outpost electric fence
-- (live at dusk/night) and the outpost safe-zone flag. Tar slow is client-side
-- (MovementController reads Humanoid.FloorMaterial).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local WorldConfig = require(Shared.Config.World)
local Net = require(Shared.Modules.Net)
local WorldShape = require(Shared.Modules.WorldShape)

local Services = ServerScriptService.Server.Services
local DayNightService = require(Services.DayNightService)
local EffectsService = require(Services.EffectsService)

local HazardService = {}

local Cfg = WorldConfig.Hazards
local overlapParams = OverlapParams.new()
overlapParams.FilterType = Enum.RaycastFilterType.Include

-- Inside the main base walls (dinos CAN get in here through an open gate).
function HazardService.InMainBase(position: Vector3): boolean
	local o = WorldConfig.Outpost
	return position.X > o.Min.X and position.X < o.Max.X and position.Z > o.Min.Y and position.Z < o.Max.Y and position.Y < 110
end

-- Biome camps: always safe, dinos never come in.
local camps: { { Center: Vector3, Radius: number, Biome: string } } = {}
local function addCamp(m: Instance)
	local center = m:GetAttribute("Center")
	if typeof(center) == "Vector3" then
		table.insert(camps, { Center = center, Radius = m:GetAttribute("Radius") or 30, Biome = m:GetAttribute("Biome") or "" })
	end
end
for _, m in CollectionService:GetTagged("Camp") do
	addCamp(m)
end
CollectionService:GetInstanceAddedSignal("Camp"):Connect(addCamp)

function HazardService.CampAt(position: Vector3, extra: number?): string?
	for _, c in camps do
		local d = Vector3.new(position.X - c.Center.X, 0, position.Z - c.Center.Z).Magnitude
		if d < c.Radius + (extra or 0) and math.abs(position.Y - c.Center.Y) < 60 then
			return c.Biome
		end
	end
	return nil
end

function HazardService.InCamp(position: Vector3, extra: number?): boolean
	return HazardService.CampAt(position, extra) ~= nil
end

function HazardService.Camps()
	return camps
end

-- Any safe place where you can shop / sell (main base or a camp).
function HazardService.IsInSafeZone(position: Vector3): boolean
	return HazardService.InMainBase(position) or HazardService.InCamp(position)
end

-- Lava -----------------------------------------------------------------------------------------

local function lavaTick(dt: number)
	overlapParams.FilterDescendantsInstances = CollectionService:GetTagged("Lava")
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if humanoid and root and humanoid.Health > 0 then
			local inBase = HazardService.InMainBase(root.Position)
			local camp = HazardService.CampAt(root.Position)
			-- v156: the moment you step out, start the gate grace (DinoService: a few seconds' head start)
			if player:GetAttribute("InMainBase") == true and not inBase then
				player:SetAttribute("LeftBaseAt", workspace:GetServerTimeNow())
			end
			player:SetAttribute("InMainBase", inBase)
			player:SetAttribute("InCamp", camp)
			player:SetAttribute("InSafeZone", inBase or camp ~= nil)
			if character:GetAttribute("LavaImmune") then
				continue
			end
			local onLava = humanoid.FloorMaterial == Enum.Material.CrackedLava
			if not onLava and humanoid.FloorMaterial == Enum.Material.Neon then
				-- v121 blocky lava: Neon blocks laid exactly on the lava cells
				local p = root.Position
				-- (v133: volcano streams and craters sit higher up, so test against the cell's own top)
				onLava = WorldShape.IsLava(p.X, p.Z) and p.Y < WorldShape.Height(p.X, p.Z) + 7
			end
			if not onLava and #overlapParams.FilterDescendantsInstances > 0 then
				onLava = #workspace:GetPartBoundsInRadius(root.Position, 3.5, overlapParams) > 0
			end
			if onLava then
				humanoid:TakeDamage(Cfg.LavaDps * dt)
			end
		end
	end
end

-- Methane vents ----------------------------------------------------------------------------------

local function anyPlayerNear(position: Vector3, radius: number): boolean
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - position).Magnitude < radius then
			return true
		end
	end
	return false
end

local function erupt(vent: BasePart)
	local pos = vent.Position
	-- The look (fire column, shockwave, smoke, light) is drawn by every client (CombatFx "Eruption").
	Net.Get("ItemFx"):FireAllClients("Eruption", pos, { Radius = Cfg.MethaneRadius, Soda = vent:GetAttribute("Soda") == true })
	EffectsService.ShakeAt(pos, 0.45, 70)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if humanoid and root and (root.Position - pos).Magnitude < Cfg.MethaneRadius then
			humanoid:TakeDamage(Cfg.MethaneDamage)
		end
	end
end

local function runVent(vent: BasePart)
	task.wait(math.random() * Cfg.MethaneInterval)
	while vent.Parent do
		task.wait(Cfg.MethaneInterval + math.random() * 4)
		if anyPlayerNear(vent.Position, 160) then
			-- warning hiss: a sickly green gas jet first, then the blast (drawn by CombatFx "VentHiss")
			Net.Get("ItemFx"):FireAllClients("VentHiss", vent.Position, { Duration = 1.2, Soda = vent:GetAttribute("Soda") == true })
			task.wait(1.2)
			erupt(vent)
		end
	end
end

-- Electric fence ----------------------------------------------------------------------------------

local fenceLive: boolean? = nil
local function setFence(live: boolean)
	if fenceLive == live then
		return
	end
	fenceLive = live
	for _, wire in CollectionService:GetTagged("ElectricFence") do
		if wire:IsA("BasePart") then
			wire.Material = if live then Enum.Material.Neon else Enum.Material.Metal
			wire.Color = if live then Color3.fromRGB(110, 220, 255) else Color3.fromRGB(80, 80, 80)
		end
	end
	ReplicatedStorage:SetAttribute("FenceLive", live)
end

function HazardService.IsFenceLive(): boolean
	return fenceLive == true
end

function HazardService.Init()
	local accumulator = 0
	game:GetService("RunService").Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator >= 0.25 then
			lavaTick(accumulator)
			accumulator = 0
		end
	end)

	for _, vent in CollectionService:GetTagged("MethaneVent") do
		if vent:IsA("BasePart") then
			task.spawn(runVent, vent)
		end
	end

	local function updateFence(phase)
		setFence(phase == "Dusk" or phase == "Night")
	end
	updateFence(DayNightService.GetPhase())
	DayNightService.PhaseChanged:Connect(updateFence)
end

return HazardService
