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
local Vfx = require(Controllers.Vfx)

local ImpactFx = {}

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
	local big = math.clamp(damage / 60, 0.6, 2.2) * (if weak then 1.3 else 1)
	local color = if killed then Color3.fromRGB(255, 90, 60) elseif weak then Color3.fromRGB(255, 220, 90) else Color3.fromRGB(255, 170, 70)
	-- impact star + sparks thrown back at the shooter; golden glints on a weak spot, a ring on a kill
	Vfx.Hit(pos, { Color = color, Scale = 0.75 + big * 0.35, Weak = weak, Kill = killed })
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
	-- a crown of spray, droplets and a ripple ring on the surface
	local k = math.min(s, 3)
	Vfx.Emit("SplashCrown", at + Vector3.new(0, 0.1, 0), 1, { Scale = 0.45 * k })
	Vfx.Emit("Droplets", at + Vector3.new(0, 0.1, 0), math.floor(3 + 2 * k), { Scale = 0.4 * k, Spread = 50 })
	Vfx.Emit("Ripple", Vfx.Axis(at + Vector3.new(0, 0.08, 0), Vector3.yAxis), 1, { Scale = 0.5 * k })
end

local lastDust: { [BasePart]: number } = {}
local function dust(at: Vector3, color: Color3, s: number)
	-- soft kicked-up dust that drifts and fades
	Vfx.Emit("Dust", at + Vector3.new(0, 0.3, 0), 2, { Color = color, Scale = 0.35 * s, Spread = 70, Props = { Speed = NumberRange.new(1, 3 * s) } })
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
