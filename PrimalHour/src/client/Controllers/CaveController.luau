-- CaveController (v113): miner's headlamps in the Deep Mines.
-- Every Ranger inside the cave (Config.Mining.InCave) gets a warm SpotLight on their head that
-- looks where they look, and a faint glow around them so the tunnel near you is never pitch black.
-- Client-side, so everyone sees everyone's lamps without any server work.

local CollectionService = game:GetService("CollectionService")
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
			-- v115: the lamp's level (upgraded at the Pickaxe Stand) sets how far and wide it shines
			local lvl = c:GetAttribute("Headlamp") or 1
			local lamp = Mining.Headlamps[lvl] or Mining.Headlamps[1]
			local key = if inside then lvl else 0
			if spot and glow and spot:GetAttribute("On") ~= key then
				spot:SetAttribute("On", key)
				local info = TweenInfo.new(0.6)
				spot.Angle = lamp.Angle
				TweenService:Create(spot, info, { Range = if inside then lamp.Range else 0, Brightness = if inside then lamp.Brightness else 0 }):Play()
				TweenService:Create(glow, info, { Range = if inside then lamp.Glow else 0, Brightness = if inside then 0.7 else 0 }):Play()
			end
		end
	end
end

-- v114: the floating hearts of Sunstone / Void Crystal nodes bob, spin and orbit (client-only,
-- only near the camera). Everything turns around the node's Heart.
type Float = { Part: BasePart, Center: Vector3, Offset: CFrame, Seed: number, Kind: string }
local floats: { [BasePart]: Float } = {}

local function addFloat(part: Instance)
	if not part:IsA("BasePart") or floats[part] then
		return
	end
	local model = part.Parent
	local heart = model and model:FindFirstChild("Heart") :: BasePart?
	local heartF = heart and floats[heart]
	local center = if heartF then heartF.Center elseif heart then heart.Position else part.Position
	floats[part] = {
		Part = part,
		Center = center,
		Offset = CFrame.new(center):ToObjectSpace(part.CFrame),
		Seed = (center.X * 0.37 + center.Z * 0.11) % 6.28,
		Kind = part.Name,
	}
end

local function animateFloats()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local camPos = cam.CFrame.Position
	local t = os.clock()
	local parts, cfs = {}, {}
	for part, f in floats do
		if not part.Parent then
			floats[part] = nil
		elseif (f.Center - camPos).Magnitude < 160 then
			local bob = math.sin(t * 1.6 + f.Seed) * 0.35
			local spin = t * (if f.Kind == "Shard" then 1.4 elseif f.Kind == "Halo" then -0.6 else 0.8) + f.Seed
			local cf = CFrame.new(f.Center + Vector3.new(0, bob, 0)) * CFrame.Angles(0, spin, 0)
			if f.Kind == "Halo" then
				cf *= CFrame.Angles(math.sin(t * 0.9 + f.Seed) * 0.35, 0, 0)
			end
			table.insert(parts, part)
			table.insert(cfs, cf * f.Offset)
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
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
	-- hearts first so the other parts can find their centre
	local tagged = CollectionService:GetTagged("OreFloat")
	table.sort(tagged, function(a, b)
		return (a.Name == "Heart") and b.Name ~= "Heart"
	end)
	for _, p in tagged do
		addFloat(p)
	end
	CollectionService:GetInstanceAddedSignal("OreFloat"):Connect(function(p)
		task.defer(addFloat, p)
	end)
	RunService.RenderStepped:Connect(animateFloats)
end

return CaveController
