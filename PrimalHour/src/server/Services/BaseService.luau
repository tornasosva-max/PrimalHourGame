-- BaseService: the main base's big gate and its auto-turrets, plus map pins for the camps.
--
-- Gate: any player can open/close it from the panels (inside, outside, gatehouse). While it
-- is open, dinos outside can see players in the base and walk in through the opening
-- (DinoService asks BaseService.CanCross). It shuts itself after a while if nobody is near.
--
-- Turrets only shoot dinos (and Dino Mode players) that are INSIDE the walls. Damage falls
-- off steeply with body size: compies and raptors get shredded, a T-rex barely notices, so
-- big intruders have to be killed by players.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local WorldConfig = require(Shared.Config.World)
local DinosConfig = require(Shared.Config.Dinos)
local BiomesConfig = require(Shared.Config.Biomes)
local Net = require(Shared.Modules.Net)
local Signal = require(Shared.Modules.Signal)

local Services = ServerScriptService.Server.Services
local HazardService = require(Services.HazardService)
local DamageService = require(Services.DamageService)
local MapPinService = require(Services.MapPinService)
local RewardService = require(Services.RewardService)

local BaseService = {}
BaseService.GateChanged = Signal.new() -- (open)

local Cfg = WorldConfig.Base
local GateCfg = Cfg.Gate
local TurretCfg = Cfg.Turrets
local GATE_Z = WorldConfig.Outpost.Min.Y

local gateOpen = false
local gateBusy = false
local lastToggle = 0
local openSince = 0

-- Gate geometry --------------------------------------------------------------------------------------

function BaseService.IsGateOpen(): boolean
	return gateOpen
end

-- Points just outside / inside the gate opening, for dino routing.
function BaseService.GateOutside(): Vector3
	return Vector3.new(GateCfg.X, Cfg.FloorY, GATE_Z - 14)
end
function BaseService.GateInside(): Vector3
	return Vector3.new(GateCfg.X, Cfg.FloorY, GATE_Z + 16)
end

-- Is this position in the gate passage (the opening plus a little in front/behind)?
function BaseService.InGatePassage(pos: Vector3): boolean
	return math.abs(pos.X - GateCfg.X) < GateCfg.Width / 2 - 2 and math.abs(pos.Z - GATE_Z) < 10
end

-- Can a ground dino step from `from` to `to`? Crossing the base wall is only allowed through
-- the open gate; camps can never be entered.
function BaseService.CanCross(from: Vector3, to: Vector3): boolean
	if HazardService.InCamp(to, 2) then
		return false
	end
	local a, b = HazardService.InMainBase(from), HazardService.InMainBase(to)
	if a == b then
		return true
	end
	return gateOpen and (BaseService.InGatePassage(to) or BaseService.InGatePassage(from))
end

-- Gate open / close -------------------------------------------------------------------------------------

local function setPrompts()
	for _, panel in CollectionService:GetTagged("GateControl") do
		local prompt = panel:FindFirstChild("GatePrompt", true)
		if prompt then
			prompt.ActionText = if gateOpen then "Close Gate" else "Open Gate"
		end
	end
end

local function setBeacons(on: boolean)
	for _, beacon in CollectionService:GetTagged("GateBeacon") do
		if beacon:IsA("BasePart") then
			beacon.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
			beacon.Color = if on then Color3.fromRGB(255, 40, 30) else Color3.fromRGB(90, 20, 20)
			local l = beacon:FindFirstChild("BeaconLight")
			if l then
				(l :: PointLight).Brightness = if on then 3 else 0
			end
		end
	end
end

function BaseService.SetGate(open: boolean, by: Player?)
	if open == gateOpen or gateBusy then
		return false
	end
	gateBusy = true
	gateOpen = open
	openSince = os.clock()
	ReplicatedStorage:SetAttribute("MainGateOpen", open)
	setPrompts()
	setBeacons(true)
	local info = TweenInfo.new(GateCfg.MoveTime, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
	for _, leaf in CollectionService:GetTagged("GateLeaf") do
		if leaf:IsA("Model") and leaf.PrimaryPart then
			local side = leaf:GetAttribute("Side") or 1
			local closedX = leaf:GetAttribute("ClosedX") or 0
			local slide = leaf:GetAttribute("Slide") or 16
			local targetX = if open then closedX + side * slide else closedX
			-- tween a CFrameValue and pivot the whole leaf model with it
			local current = leaf:GetPivot()
			local value = Instance.new("CFrameValue")
			value.Value = current
			value.Changed:Connect(function(cf)
				leaf:PivotTo(cf)
			end)
			local goal = current + Vector3.new(targetX - current.Position.X, 0, 0)
			local tween = TweenService:Create(value, info, { Value = goal })
			tween.Completed:Once(function()
				value:Destroy()
			end)
			tween:Play()
		end
	end
	local who = if by then by.DisplayName else "Outpost AI"
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("InMainBase") or (by and p == by) then
			RewardService.Toast(p, if open then `{who} opened the main gate. Watch the yard.` else `Main gate closing.`, if open then "Danger" else "Info")
		end
	end
	task.delay(GateCfg.MoveTime, function()
		gateBusy = false
		if not gateOpen then
			setBeacons(false)
		end
	end)
	BaseService.GateChanged:Fire(open)
	return true
end

local function onPanel(player: Player, panel: Instance)
	local now = os.clock()
	if now - lastToggle < GateCfg.Cooldown or gateBusy then
		return
	end
	local body = panel:IsA("Model") and panel.PrimaryPart
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not body or not root or (root.Position - body.Position).Magnitude > 16 then
		return
	end
	lastToggle = now
	BaseService.SetGate(not gateOpen, player)
end

local function autoClose()
	if not gateOpen or gateBusy or GateCfg.AutoCloseSeconds <= 0 then
		return
	end
	if os.clock() - openSince < GateCfg.AutoCloseSeconds then
		return
	end
	-- only if nobody is standing near the gate (players driving out keep it open)
	local gatePos = Vector3.new(GateCfg.X, Cfg.FloorY, GATE_Z)
	for _, p in Players:GetPlayers() do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - gatePos).Magnitude < 60 then
			openSince = os.clock() - GateCfg.AutoCloseSeconds + 15
			return
		end
	end
	BaseService.SetGate(false, nil)
end

-- Turrets -------------------------------------------------------------------------------------------------

type Turret = { Model: Model, Head: Model, Muzzle: Attachment, Next: number, Target: Model?, Platform: Instance? }
local turrets: { Turret } = {}

local function sizeOf(target: Model): number
	local owner = Players:GetPlayerFromCharacter(target)
	local species = target:GetAttribute("Species") or (owner and owner:GetAttribute("DinoSpecies"))
	local def = species and DinosConfig.List[species]
	return (def and def.Size) or target:GetAttribute("Size") or 6
end

-- Dinos (not pets) and Dino Mode players inside the walls.
local function intruders(): { Model }
	local list = {}
	for _, m in CollectionService:GetTagged("Dino") do
		if m:IsA("Model") and not m:GetAttribute("Ally") and not m:GetAttribute("Dead") and (m:GetAttribute("Health") or 0) > 0 then
			local root = m.PrimaryPart
			-- (v156: wild ones right outside the open gate count too, so the doorway is covered)
			local atGate = root ~= nil and gateOpen and not m:GetAttribute("PlayerDino") and TurretCfg.GateCover ~= nil
				and (root.Position - BaseService.GateOutside()).Magnitude < TurretCfg.GateCover
			if root and (atGate or HazardService.InMainBase(root.Position)) then
				table.insert(list, m)
			end
		end
	end
	for _, p in Players:GetPlayers() do
		local c = p.Character
		if c and c:GetAttribute("IsDino") then
			local root = c:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = c:FindFirstChildOfClass("Humanoid")
			if root and hum and hum.Health > 0 and HazardService.InMainBase(root.Position) then
				table.insert(list, c)
			end
		end
	end
	return list
end

local losParams = RaycastParams.new()
losParams.FilterType = Enum.RaycastFilterType.Exclude

local function targetPoint(m: Model): Vector3?
	local root = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root and root.Position
end

local function canSee(t: Turret, m: Model, at: Vector3): boolean
	-- v130: the turret's own platform (the walls + towers it stands on, or the HQ) never blocks its aim:
	-- its battlements would otherwise hide every target close to the walls
	losParams.FilterDescendantsInstances = { t.Model, m, workspace:FindFirstChild("Dinos") or m, t.Platform or m }
	local from = t.Muzzle.WorldPosition
	local hit = workspace:Raycast(from, at - from, losParams)
	return hit == nil
end

local function aim(t: Turret, at: Vector3)
	local pivot = t.Head:GetPivot()
	local look = at - pivot.Position
	if look.Magnitude < 0.1 then
		return
	end
	t.Head:PivotTo(CFrame.lookAt(pivot.Position, pivot.Position + look))
end

local function fire(t: Turret, m: Model, at: Vector3)
	aim(t, at)
	local size = sizeOf(m)
	local scale = math.clamp((TurretCfg.ReferenceSize / math.max(size, 0.5)) ^ TurretCfg.Falloff, TurretCfg.MinScale, 1)
	local damage = TurretCfg.Damage * scale
	if m:GetAttribute("IsDino") then
		-- Dino Mode players: the Humanoid is the health pool
		local hum = m:FindFirstChildOfClass("Humanoid")
		if hum then
			hum:TakeDamage(damage)
		end
	else
		DamageService.Apply(m, damage, { Kind = "Turret", Zone = "Body" })
		-- v156 stagger: a turret hit slows the dino for a moment (DinoService speedFactor reads these)
		if TurretCfg.SlowTime then
			DamageService.Slow(m, TurretCfg.SlowFactor or 0.6, TurretCfg.SlowTime)
		end
	end
	Net.Get("ShotFx"):FireAllClients(nil, "BaseTurret", t.Muzzle.WorldPosition, { at })
end

local function turretTick()
	local list = intruders()
	if #list == 0 then
		return
	end
	local now = os.clock()
	for _, t in turrets do
		if now < t.Next or not t.Model.Parent then
			continue
		end
		local from = t.Muzzle.WorldPosition
		local best, bestScore, bestAt = nil, math.huge, nil
		-- prefer the small, fast ones first: they're the ones turrets can actually kill
		for _, m in list do
			local at = targetPoint(m)
			if at then
				local dist = (at - from).Magnitude
				local score = dist + sizeOf(m) * 6
				if dist < TurretCfg.Range and score < bestScore and canSee(t, m, at) then
					best, bestScore, bestAt = m, score, at
				end
			end
		end
		if best and bestAt then
			t.Next = now + TurretCfg.FireInterval
			fire(t, best, bestAt)
		end
	end
end

local function registerTurret(m: Instance)
	if not m:IsA("Model") then
		return
	end
	local head = m:FindFirstChild("Head") :: Model?
	local housing = head and head.PrimaryPart
	local muzzle = housing and housing:FindFirstChild("Muzzle") :: Attachment?
	if head and muzzle then
		local platform = m:FindFirstChild("Platform") :: ObjectValue? -- set by OutpostBuilder (v130)
		table.insert(turrets, { Model = m, Head = head, Muzzle = muzzle, Next = 0, Platform = platform and platform.Value })
	end
end

-- Init ------------------------------------------------------------------------------------------------------

function BaseService.Init()
	ReplicatedStorage:SetAttribute("MainGateOpen", false)
	for _, m in CollectionService:GetTagged("BaseTurret") do
		registerTurret(m)
	end
	CollectionService:GetInstanceAddedSignal("BaseTurret"):Connect(registerTurret)

	local function hookPanel(panel: Instance)
		local prompt = panel:FindFirstChild("GatePrompt", true) :: ProximityPrompt?
		if prompt then
			prompt.Triggered:Connect(function(player)
				onPanel(player, panel)
			end)
		end
	end
	for _, panel in CollectionService:GetTagged("GateControl") do
		hookPanel(panel)
	end
	CollectionService:GetInstanceAddedSignal("GateControl"):Connect(hookPanel)
	setPrompts()
	setBeacons(false)
	-- make sure the leaves start closed
	for _, leaf in CollectionService:GetTagged("GateLeaf") do
		if leaf:IsA("Model") then
			local pivot = leaf:GetPivot()
			leaf:PivotTo(pivot + Vector3.new((leaf:GetAttribute("ClosedX") or pivot.Position.X) - pivot.Position.X, 0, 0))
		end
	end

	-- camps on the map
	for _, c in HazardService.Camps() do
		local def = BiomesConfig.List[c.Biome]
		MapPinService.Add("Camp", c.Center, { Label = (def and def.DisplayName or c.Biome) .. " Camp", Color = Color3.fromRGB(255, 170, 60) })
	end

	task.spawn(function()
		local beaconBlink = false
		while true do
			task.wait(0.1)
			local ok, err = pcall(turretTick)
			if not ok then
				warn("[BaseService] turret:", err)
			end
			if gateOpen then
				beaconBlink = not beaconBlink
				for _, beacon in CollectionService:GetTagged("GateBeacon") do
					local l = beacon:FindFirstChild("BeaconLight")
					if l then
						(l :: PointLight).Brightness = if beaconBlink then 4 else 0.5
					end
				end
			end
			autoClose()
		end
	end)
end

return BaseService
