-- CaveController (v113): miner's headlamps in the Deep Mines.
-- Every Ranger inside the cave (Config.Mining.InCave) gets a warm SpotLight on their head that
-- looks where they look, and a faint glow around them so the tunnel near you is never pitch black.
-- Client-side, so everyone sees everyone's lamps without any server work.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Mining = require(ReplicatedStorage.Shared.Config.Mining)

local CaveController = {}

local LAMP = Color3.fromRGB(255, 226, 170)

local function lampsFor(character: Model): (SpotLight?, PointLight?)
	local head = character:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return nil, nil
	end
	local spot = head:FindFirstChild("PH_Headlamp") :: SpotLight?
	if not spot then
		spot = Instance.new("SpotLight")
		spot.Name = "PH_Headlamp"
		spot.Face = Enum.NormalId.Front
		spot.Angle = 70
		spot.Range = 0
		spot.Brightness = 0
		spot.Color = LAMP
		spot.Shadows = true
		spot.Parent = head
	end
	local glow = head:FindFirstChild("PH_LampGlow") :: PointLight?
	if not glow then
		glow = Instance.new("PointLight")
		glow.Name = "PH_LampGlow"
		glow.Range = 0
		glow.Brightness = 0
		glow.Color = LAMP
		glow.Shadows = false
		glow.Parent = head
	end
	return spot, glow
end

local function update()
	for _, player in Players:GetPlayers() do
		local c = player.Character
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if c and root then
			local inside = Mining.InCave(root.Position) and not c:GetAttribute("IsDino")
			local spot, glow = lampsFor(c)
			if spot and glow and spot:GetAttribute("On") ~= inside then
				spot:SetAttribute("On", inside)
				local info = TweenInfo.new(0.6)
				TweenService:Create(spot, info, { Range = if inside then 46 else 0, Brightness = if inside then 2.6 else 0 }):Play()
				TweenService:Create(glow, info, { Range = if inside then 16 else 0, Brightness = if inside then 0.7 else 0 }):Play()
			end
		end
	end
end

function CaveController.Init()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.25 then
			acc = 0
			update()
		end
	end)
end

return CaveController
