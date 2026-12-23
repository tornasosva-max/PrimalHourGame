-- WorldFXController: client-only ambience on world objects.
--  * bioluminescent fungi glow at dusk/night
--  * backward-running clocktower hands, blinking beacons
--  * time-gate core flicker
--  * electric fence crackle when live
--  * biome tracking -> State.Biome (drives weather)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Clock = require(Shared.Modules.DayNightClock)
local WorldShape = require(Shared.Modules.WorldShape)

local State = require(script.Parent.State)

local WorldFXController = {}

local glow = 0 -- 0..1 smoothed bioluminescence

local function updateBiome()
	local root = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		State.Set("Biome", WorldShape.BiomeAt(root.Position.X, root.Position.Z))
	end
end

function WorldFXController.Init()
	local t = 0
	local slow = 0
	RunService.Heartbeat:Connect(function(dt)
		t += dt
		slow += dt
		-- v124 Shipwreck Bay: the lighthouse beam sweeps round (smoothly, every frame); it only shows
		-- from dusk to dawn
		for _, beam in CollectionService:GetTagged("LighthouseBeam") do
			if beam:IsA("BasePart") then
				local base = beam:GetAttribute("BaseCFrame")
				if not base then
					beam:SetAttribute("BaseCFrame", beam.CFrame)
					base = beam.CFrame
				end
				beam.CFrame = (base :: CFrame) * CFrame.Angles(0, t * 0.7, 0)
				beam.Transparency = 1 - 0.32 * glow
			end
		end
		if slow < 0.1 then
			return
		end
		local step = slow
		slow = 0

		-- Bioluminescence
		local phase = Clock.GetPhaseInfo(Clock.GetCycleTime()).Name
		local target = if phase == "Night" then 1 elseif phase == "Dusk" then 0.6 else 0
		glow += (target - glow) * math.min(1, step * 0.5)
		for _, cap in CollectionService:GetTagged("Bioluminescent") do
			if cap:IsA("BasePart") then
				local pulse = 0.08 * math.sin(t * 1.5 + cap.Position.X * 0.1)
				cap.Transparency = 0.75 - 0.55 * glow + pulse * glow
				local light = cap:FindFirstChildOfClass("PointLight")
				if light then
					light.Brightness = 0.9 * glow -- v145 light budget (was 1.6: whole fungus groves flared)
				end
			end
		end

		-- Clock hands spin backward
		for _, hand in CollectionService:GetTagged("BackwardClockHand") do
			if hand:IsA("BasePart") then
				local base = hand:GetAttribute("BaseCFrame")
				if not base then
					hand:SetAttribute("BaseCFrame", hand.CFrame)
					base = hand.CFrame
				end
				local pivot = (base :: CFrame) * CFrame.new(0, -1.6, 0)
				hand.CFrame = pivot * CFrame.Angles(0, 0, t * 0.8) * CFrame.new(0, 1.6, 0)
			end
		end

		-- Blinking beacons
		local on = (t % 1.6) < 0.8
		for _, b in CollectionService:GetTagged("BlinkingBeacon") do
			if b:IsA("BasePart") then
				b.Transparency = if on then 0 else 0.7
				local light = b:FindFirstChildOfClass("PointLight")
				if light then
					light.Enabled = on
				end
			end
		end

		-- Time gate flicker (v145: 0.9..1.5 instead of 1..4, which strobed the whole yard)
		for _, core in CollectionService:GetTagged("TimeGateCore") do
			if core:IsA("BasePart") then
				core.Transparency = 0.62 + math.random() * 0.25 -- (v166: was 0.3-0.8, a white-hot wall)
				local light = core:FindFirstChildOfClass("PointLight")
				if light then
					light.Brightness = 0.45 + math.random() * 0.25
				end
			end
		end

		-- v145 campfires and torches: a soft living flicker around their own brightness (set by
		-- Build.LightBudget, attribute BaseBrightness); only the ones near the camera are touched
		local cam = workspace.CurrentCamera
		local camPos = cam and cam.CFrame.Position
		if camPos then
			for _, light in CollectionService:GetTagged("FlickerLight") do
				local part = light.Parent
				if light:IsA("Light") and part and part:IsA("BasePart") and (part.Position - camPos).Magnitude < 160 then
					local base = light:GetAttribute("BaseBrightness") or light.Brightness
					if not light:GetAttribute("BaseBrightness") then
						light:SetAttribute("BaseBrightness", base)
					end
					local n = math.noise(t * 2.3, part.Position.X * 0.05, part.Position.Z * 0.05)
					light.Brightness = base * (0.9 + 0.12 * n)
				end
			end
		end

		updateBiome()
	end)
end

return WorldFXController
