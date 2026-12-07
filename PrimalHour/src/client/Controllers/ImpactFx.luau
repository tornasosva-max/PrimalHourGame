-- ImpactFx (v117): small things that make the world react, all client-side and cheap.
--  * hit sparks where your shots land (bigger and golden on a weak spot, a red burst on a kill), with
--    a camera nudge that grows with the damage
--  * on every footstep (SfxController.OnStep, players and dinos):
--      footprints pressed into mud, sand and snow that fade away
--      water splashes when wading
--      kicked-up dust when running on dry ground (players and smaller dinos; big dinos have their own)

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Modules.Net)
local WorldShape = require(Shared.Modules.WorldShape)

local Controllers = script.Parent
local SfxController = require(Controllers.SfxController)
local CameraShake = require(Controllers.CameraShake)

local ImpactFx = {}

local rng = Random.new()
local MAX_PRINTS = 90
local prints: { BasePart } = {}
local stepSide: { [BasePart]: number } = {}

local PRINT_MATS = {
	[Enum.Material.Mud] = Color3.fromRGB(60, 45, 32),
	[Enum.Material.Sand] = Color3.fromRGB(170, 150, 110),
	[Enum.Material.Snow] = Color3.fromRGB(190, 200, 215),
}
local DUSTY = {
	[Enum.Material.Ground] = Color3.fromRGB(150, 130, 105), [Enum.Material.Sand] = Color3.fromRGB(215, 195, 150),
	[Enum.Material.Sandstone] = Color3.fromRGB(200, 160, 120), [Enum.Material.Rock] = Color3.fromRGB(150, 145, 140),
	[Enum.Material.Salt] = Color3.fromRGB(230, 225, 220), [Enum.Material.Basalt] = Color3.fromRGB(90, 85, 85),
	[Enum.Material.CrackedLava] = Color3.fromRGB(100, 80, 75), [Enum.Material.Cobblestone] = Color3.fromRGB(140, 135, 130),
}

local castParams = RaycastParams.new()
castParams.FilterType = Enum.RaycastFilterType.Exclude
castParams.IgnoreWater = false

local function fx(props: { [string]: any }): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = workspace.CurrentCamera
	return p
end

-- Hit sparks --------------------------------------------------------------------------------------------

local lastSpark = 0
local function hitSparks(pos: Vector3, damage: number, weak: boolean, killed: boolean)
	local cam = workspace.CurrentCamera
	if not cam or (cam.CFrame.Position - pos).Magnitude > 400 then
		return
	end
	local clock = os.clock()
	if clock - lastSpark < 0.04 and not killed then
		return -- shotgun pellets: one burst is plenty
	end
	lastSpark = clock
	local big = math.clamp(damage / 60, 0.6, 2.2) * (if weak then 1.4 else 1)
	local color = if killed then Color3.fromRGB(255, 90, 60) elseif weak then Color3.fromRGB(255, 220, 90) else Color3.fromRGB(255, 170, 70)
	local flash = fx({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = color, Size = Vector3.one * 0.5 * big, CFrame = CFrame.new(pos), Transparency = 0.1 })
	TweenService:Create(flash, TweenInfo.new(0.16), { Size = Vector3.one * 2.2 * big, Transparency = 1 }):Play()
	Debris:AddItem(flash, 0.18)
	local toCam = (cam.CFrame.Position - pos).Unit
	for _ = 1, math.floor(5 + big * 3) do
		local dir = (toCam + Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.4, 1), rng:NextNumber(-1, 1))).Unit
		local len = rng:NextNumber(0.4, 0.9) * big
		local s = fx({ Material = Enum.Material.Neon, Color = color:Lerp(Color3.new(1, 1, 1), rng:NextNumber(0, 0.5)), Size = Vector3.new(0.08, 0.08, len), CFrame = CFrame.lookAt(pos, pos + dir) })
		local to = pos + dir * rng:NextNumber(1.5, 3.5) * big
		TweenService:Create(s, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.lookAt(to, to + dir), Size = Vector3.new(0.04, 0.04, len * 0.3), Transparency = 1 }):Play()
		Debris:AddItem(s, 0.25)
	end
	-- the camera feels the hit: a whisper for a pistol, a thump for a big rifle, more on a kill
	CameraShake.AddTrauma(math.clamp(damage / 500, 0.02, 0.12) + (if killed then 0.08 else 0))
end

-- Ground ------------------------------------------------------------------------------------------------

local function footprint(at: Vector3, normal: Vector3, forward: Vector3, color: Color3, s: number, side: number)
	local flat = Vector3.new(forward.X, 0, forward.Z)
	if flat.Magnitude < 0.01 then
		return
	end
	local right = flat.Unit:Cross(normal).Unit
	local pos = at + right * side * 0.35 * s + normal * 0.03
	local p = fx({ Color = color, Material = Enum.Material.SmoothPlastic, Transparency = 0.35, Size = Vector3.new(0.55 * s, 0.05, 0.95 * s), CFrame = CFrame.lookAt(pos, pos + flat) })
	-- a three-toed dino print for the bigger feet
	if s > 1.4 then
		p.Size = Vector3.new(0.5 * s, 0.05, 0.6 * s)
		for k = -1, 1 do
			local toe = fx({ Color = color, Material = Enum.Material.SmoothPlastic, Transparency = 0.35, Size = Vector3.new(0.16 * s, 0.05, 0.55 * s), CFrame = p.CFrame * CFrame.new(k * 0.2 * s, 0, -0.45 * s) * CFrame.Angles(0, -k * 0.45, 0) })
			toe.Parent = p
			TweenService:Create(toe, TweenInfo.new(4, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 6), { Transparency = 1 }):Play()
		end
	end
	TweenService:Create(p, TweenInfo.new(4, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 6), { Transparency = 1 }):Play()
	Debris:AddItem(p, 10.5)
	table.insert(prints, p)
	if #prints > MAX_PRINTS then
		local old = table.remove(prints, 1)
		if old and old.Parent then
			old:Destroy()
		end
	end
end

local function splash(at: Vector3, s: number)
	local ring = fx({ Shape = Enum.PartType.Cylinder, Color = Color3.fromRGB(220, 240, 255), Material = Enum.Material.Glass, Transparency = 0.35, Size = Vector3.new(0.08, s * 0.8, s * 0.8), CFrame = CFrame.new(at + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.rad(90)) })
	TweenService:Create(ring, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.05, s * 3, s * 3), Transparency = 1 }):Play()
	Debris:AddItem(ring, 0.55)
	for _ = 1, math.floor(4 + s * 2) do
		local d = fx({ Shape = Enum.PartType.Ball, Color = Color3.fromRGB(200, 230, 255), Material = Enum.Material.Glass, Transparency = 0.25, Size = Vector3.one * rng:NextNumber(0.15, 0.3) * math.min(s, 3), CFrame = CFrame.new(at) })
		local out = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * s * 0.9
		local up = rng:NextNumber(0.8, 1.6) * math.min(s, 3)
		TweenService:Create(d, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(at + out * 0.5 + Vector3.new(0, up, 0)) }):Play()
		task.delay(0.2, function()
			TweenService:Create(d, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(at + out), Transparency = 1 }):Play()
		end)
		Debris:AddItem(d, 0.5)
	end
end

local lastDust: { [BasePart]: number } = {}
local function dust(at: Vector3, color: Color3, s: number)
	for _ = 1, 2 do
		local p = fx({ Shape = Enum.PartType.Ball, Color = color, Transparency = 0.55, Size = Vector3.one * 0.6 * s, CFrame = CFrame.new(at + Vector3.new(rng:NextNumber(-0.4, 0.4), 0.3, rng:NextNumber(-0.4, 0.4)) * s) })
		TweenService:Create(p, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * 2.2 * s, Transparency = 1, CFrame = p.CFrame + Vector3.new(0, 0.8 * s, 0) }):Play()
		Debris:AddItem(p, 0.75)
	end
end

local function onStep(root: BasePart, _mat: Enum.Material, wet: boolean, size: number, speed: number)
	local model = root.Parent
	if not model then
		return
	end
	local s = math.clamp(size / 4, 0.8, 6) -- footprint / effect scale
	castParams.FilterDescendantsInstances = { model, workspace.CurrentCamera }
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -(size * 1.6 + 8), 0), castParams)
	if not hit then
		return
	end
	local side = (stepSide[root] or 1) * -1
	stepSide[root] = side
	-- wading: terrain water under us, or below the river / lake line
	local ground = hit.Position
	local waterY = nil
	if hit.Material == Enum.Material.Water then
		waterY = ground.Y
	else
		local ok, h = pcall(WorldShape.Height, ground.X, ground.Z)
		if ok then
			local ok2, w = pcall(WorldShape.WaterLevel, ground.X, ground.Z, h)
			-- (only out on the surface: deep in a cave, the river above doesn't count)
			if ok2 and w and ground.Y < w + 0.2 and ground.Y > h - 6 then
				waterY = w
			end
		end
	end
	if waterY then
		local at = Vector3.new(ground.X, waterY, ground.Z)
		splash(at, s)
		if size >= 4 or model == (Players.LocalPlayer.Character :: Instance?) then
			SfxController.Fx("Splash", at, math.clamp(0.12 + size * 0.03, 0.12, 0.6), 1.4 - math.min(size, 20) * 0.03, 70)
		end
		return
	end
	local color = PRINT_MATS[hit.Material]
	if color then
		local fwd = root.AssemblyLinearVelocity
		if Vector3.new(fwd.X, 0, fwd.Z).Magnitude < 1 then
			fwd = root.CFrame.LookVector
		end
		footprint(ground, hit.Normal, fwd, color, s, side)
	end
	local dustColor = DUSTY[hit.Material]
	if dustColor and speed > 14 and size < 10 then
		local clock = os.clock()
		if clock - (lastDust[root] or 0) > 0.25 then
			lastDust[root] = clock
			dust(ground, dustColor, s)
		end
	end
end

function ImpactFx.Init()
	SfxController.OnStep = function(root, mat, wet, size, speed)
		local cam = workspace.CurrentCamera
		if cam and (cam.CFrame.Position - root.Position).Magnitude < 120 then
			local ok, err = pcall(onStep, root, mat, wet, size, speed)
			if not ok then
				warn("[ImpactFx]", err)
			end
		end
	end
	Net.Get("HitConfirm").OnClientEvent:Connect(function(position, damage, weak, killed)
		if typeof(position) == "Vector3" and type(damage) == "number" and damage > 0 then
			hitSparks(position, damage, weak == true, killed == true)
		end
	end)
	-- forget roots that are gone
	task.spawn(function()
		while true do
			task.wait(20)
			for r in stepSide do
				if not r.Parent then
					stepSide[r] = nil
					lastDust[r] = nil
				end
			end
		end
	end)
end

return ImpactFx
