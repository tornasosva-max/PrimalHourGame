-- UltimateController: [F] / gamepad R3 fires the equipped Ultimate at the reticle,
-- keeps the HUD charge ring in sync, and draws the client-side parts of Ultimates
-- (weak-point highlights, see-through-walls, haste, heal zone, sleep mist, inferno, vanish).

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Weapons = require(Shared.Config.Weapons)
local Net = require(Shared.Modules.Net)

local Controllers = script.Parent
local State = require(Controllers.State)
local Actions = require(Controllers.Actions)
local MovementController = require(Controllers.MovementController)

local player = Players.LocalPlayer

local UltimateController = {}

local function aimPoint(): Vector3
	local cam = workspace.CurrentCamera
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character, cam }
	local hit = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * 150, params)
	return if hit then hit.Position else cam.CFrame.Position + cam.CFrame.LookVector * 150
end

local function highlightDinos(duration: number, radius: number, weakOnly: boolean)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local made = {}
	for _, dino in CollectionService:GetTagged("Damageable") do
		if dino:IsA("Model") and dino.PrimaryPart and (dino.PrimaryPart.Position - root.Position).Magnitude < radius then
			if weakOnly then
				for _, p in dino:GetDescendants() do
					if p:IsA("BasePart") and (Weapons.WeakPoints[p:GetAttribute("Zone") or "Body"] or 1) > 1 then
						local h = Instance.new("Highlight")
						h.Adornee = p
						h.FillColor = Color3.fromRGB(255, 140, 30)
						h.OutlineColor = Color3.fromRGB(255, 220, 120)
						h.FillTransparency = 0.3
						h.DepthMode = Enum.HighlightDepthMode.Occluded
						h.Parent = workspace.CurrentCamera
						table.insert(made, h)
					end
				end
			else
				local h = Instance.new("Highlight")
				h.Adornee = dino
				h.FillColor = Color3.fromRGB(255, 60, 60)
				h.FillTransparency = 0.6
				h.OutlineColor = Color3.fromRGB(255, 120, 120)
				h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				h.Parent = workspace.CurrentCamera
				table.insert(made, h)
			end
		end
	end
	task.delay(duration, function()
		for _, h in made do
			h:Destroy()
		end
	end)
end

local function sphere(position: Vector3, radius: number, color: Color3, duration: number, material: Enum.Material?)
	local s = Instance.new("Part")
	s.Anchored = true
	s.CanCollide = false
	s.CanQuery = false
	s.Shape = Enum.PartType.Ball
	s.Size = Vector3.one * radius * 2
	s.Position = position
	s.Color = color
	s.Material = material or Enum.Material.ForceField
	s.Transparency = 0.5
	s.Parent = workspace.CurrentCamera
	task.delay(duration, function()
		TweenService:Create(s, TweenInfo.new(0.4), { Transparency = 1 }):Play()
		Debris:AddItem(s, 0.45)
	end)
end

local function onFx(kind: string, position: Vector3, data)
	data = data or {}
	if kind == "WeakSight" then
		highlightDinos(data.Duration or 10, 220, true)
	elseif kind == "Wallhack" then
		highlightDinos(data.Duration or 8, data.Radius or 300, false)
	elseif kind == "Haste" then
		MovementController.SpeedMultiplier = data.Speed or 1.3
		MovementController.InfiniteStamina = true
		task.delay(data.Duration or 10, function()
			MovementController.SpeedMultiplier = 1
			MovementController.InfiniteStamina = false
		end)
	elseif kind == "HealZone" then
		sphere(position, data.Radius or 16, Color3.fromRGB(90, 230, 140), data.Duration or 2)
	elseif kind == "SleepMist" then
		sphere(position, data.Radius or 25, Color3.fromRGB(140, 200, 255), 2)
	elseif kind == "Inferno" then
		sphere(position, data.Radius or 18, Color3.fromRGB(255, 110, 30), data.Duration or 8, Enum.Material.Neon)
	elseif kind == "Rewind" then
		sphere(position, 4, Color3.fromRGB(170, 120, 255), 0.6, Enum.Material.Neon)
	elseif kind == "Vanish" then
		local character = player.Character
		if character then
			for _, p in character:GetDescendants() do
				if p:IsA("BasePart") then
					p.LocalTransparencyModifier = 0.6
				end
			end
			task.delay(data.Duration or 10, function()
				for _, p in character:GetDescendants() do
					if p:IsA("BasePart") then
						p.LocalTransparencyModifier = 0
					end
				end
			end)
		end
	end
end

function UltimateController.Init()
	local function sync()
		State.Set("UltCharge", player:GetAttribute("UltCharge") or 0)
	end
	player:GetAttributeChangedSignal("UltCharge"):Connect(sync)
	sync()

	Actions.Bind("PH_Ultimate", function(_, inputState)
		if inputState ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		if State.Vehicle then
			return Enum.ContextActionResult.Pass -- F flips vehicles while driving
		end
		if not player:GetAttribute("UltId") then
			require(Controllers.Parent.UI.NotifyUI).Toast("No Ultimate equipped. Unlock one in the Skills app.", "Info")
			return Enum.ContextActionResult.Sink
		end
		if (player:GetAttribute("UltCharge") or 0) < 1 then
			return Enum.ContextActionResult.Sink
		end
		Net.Get("UseUltimate"):FireServer(aimPoint())
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.F, Enum.KeyCode.ButtonR3)
	ContextActionService:SetTitle("PH_Ultimate", "ULT")
	ContextActionService:SetPosition("PH_Ultimate", UDim2.new(1, -170, 1, -310))

	Net.Get("ItemFx").OnClientEvent:Connect(onFx)
end

return UltimateController
