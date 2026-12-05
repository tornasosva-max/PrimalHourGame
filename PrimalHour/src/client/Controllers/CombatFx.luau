-- CombatFx: purely visual combat effects drawn locally (tracers, muzzle flashes,
-- projectile visuals, scan pulses, slow bubbles, sonic cones, flashes).
-- Nothing here affects gameplay; the server decides hits.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Modules.Net)

local CombatFx = {}

local TRACER_COLORS = {
	FlareRevolver = Color3.fromRGB(255, 90, 50),
	TranqRifle = Color3.fromRGB(90, 200, 255),
	VolcanicRepeater = Color3.fromRGB(255, 130, 30),
	ChronoRifle = Color3.fromRGB(140, 210, 255),
	BigGameExpress = Color3.fromRGB(255, 240, 200),
	AutoTurret = Color3.fromRGB(255, 200, 80),
}

local folder: Folder

local function fxPart(props: { [string]: any }): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = folder
	return p
end

function CombatFx.Tracer(from: Vector3, to: Vector3, weaponId: string?)
	local length = (to - from).Magnitude
	if length < 0.5 then
		return
	end
	local color = TRACER_COLORS[weaponId or ""] or Color3.fromRGB(255, 230, 170)
	local width = if weaponId == "BigGameExpress" then 0.25 else 0.1
	local tracer = fxPart({
		Size = Vector3.new(width, width, length),
		CFrame = CFrame.lookAt((from + to) / 2, to),
		Color = color,
		Transparency = 0.2,
	})
	TweenService:Create(tracer, TweenInfo.new(0.12), { Transparency = 1, Size = Vector3.new(0.02, 0.02, length) }):Play()
	Debris:AddItem(tracer, 0.15)
	-- impact spark
	local spark = fxPart({ Shape = Enum.PartType.Ball, Size = Vector3.new(0.6, 0.6, 0.6), CFrame = CFrame.new(to), Color = color, Transparency = 0.1 })
	TweenService:Create(spark, TweenInfo.new(0.2), { Size = Vector3.new(1.6, 1.6, 1.6), Transparency = 1 }):Play()
	Debris:AddItem(spark, 0.22)
end

function CombatFx.MuzzleFlash(position: Vector3, color: Color3?)
	local flash = fxPart({ Shape = Enum.PartType.Ball, Size = Vector3.new(0.7, 0.7, 0.7), CFrame = CFrame.new(position), Color = color or Color3.fromRGB(255, 200, 120), Transparency = 0.1 })
	local light = Instance.new("PointLight")
	light.Color = color or Color3.fromRGB(255, 200, 120)
	light.Range = 14
	light.Brightness = 3
	light.Parent = flash
	Debris:AddItem(flash, 0.06)
end

local PROJECTILE_LOOKS = {
	ObsidianSpear = { Size = Vector3.new(0.3, 0.3, 6), Color = Color3.fromRGB(30, 24, 36) },
	HarpoonGun = { Size = Vector3.new(0.25, 0.25, 3), Color = Color3.fromRGB(150, 150, 155) },
	BolaLauncher = { Size = Vector3.new(1.6, 0.4, 0.4), Color = Color3.fromRGB(255, 122, 26) },
	AmberCannon = { Size = Vector3.new(1.6, 1.6, 1.6), Color = Color3.fromRGB(255, 150, 30), Ball = true },
}

function CombatFx.Projectile(weaponId: string, origin: Vector3, velocity: Vector3, gravity: number, lifetime: number)
	local look = PROJECTILE_LOOKS[weaponId] or { Size = Vector3.new(0.5, 0.5, 1), Color = Color3.new(1, 1, 1) }
	local p = fxPart({ Size = look.Size, Color = look.Color, Material = if look.Ball then Enum.Material.Glass else Enum.Material.Metal })
	if look.Ball then
		p.Shape = Enum.PartType.Ball
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder }
	local pos, vel, t = origin, velocity, 0
	local conn
	conn = RunService.RenderStepped:Connect(function(dt)
		t += dt
		local nextVel = vel - Vector3.new(0, gravity * dt, 0)
		local step = (vel + nextVel) * 0.5 * dt
		local hit = workspace:Raycast(pos, step, params)
		vel = nextVel
		if hit or t > lifetime then
			conn:Disconnect()
			if hit then
				p.CFrame = CFrame.lookAt(hit.Position, hit.Position + step)
			end
			Debris:AddItem(p, if weaponId == "ObsidianSpear" then 1.2 else 0.05)
			return
		end
		pos += step
		if step.Magnitude > 0.001 then
			p.CFrame = CFrame.lookAt(pos, pos + step)
		end
	end)
end

local function sphere(position: Vector3, radius: number, color: Color3, seconds: number, material: Enum.Material?)
	local s = fxPart({ Shape = Enum.PartType.Ball, Size = Vector3.one, CFrame = CFrame.new(position), Color = color, Transparency = 0.6, Material = material or Enum.Material.ForceField })
	TweenService:Create(s, TweenInfo.new(math.min(0.3, seconds)), { Size = Vector3.one * radius * 2 }):Play()
	task.delay(seconds, function()
		TweenService:Create(s, TweenInfo.new(0.3), { Transparency = 1 }):Play()
		Debris:AddItem(s, 0.35)
	end)
	return s
end

function CombatFx.Item(kind: string, position: Vector3, data)
	data = data or {}
	if kind == "ScanPulse" then
		local ring = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 2, 2), CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(60, 255, 140), Transparency = 0.4 })
		TweenService:Create(ring, TweenInfo.new(1.2, Enum.EasingStyle.Quad), { Size = Vector3.new(0.3, data.Radius * 2, data.Radius * 2), Transparency = 1 }):Play()
		Debris:AddItem(ring, 1.3)
	elseif kind == "SlowBubble" then
		sphere(position, data.Radius or 10, Color3.fromRGB(120, 200, 255), data.Time or 3)
	elseif kind == "Burst" then
		sphere(position, data.Radius or 6, Color3.fromRGB(255, 120, 30), 0.3, Enum.Material.Neon)
	elseif kind == "SonicCone" then
		local dir = data.Direction or Vector3.new(0, 0, -1)
		for i = 1, 4 do
			task.delay(i * 0.05, function()
				local d = data.Range * i / 4
				local r = math.tan(math.rad(data.Angle / 2)) * d
				local ring = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, r * 2, r * 2), CFrame = CFrame.lookAt(position + dir * d, position + dir * (d + 1)) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(80, 220, 255), Transparency = 0.5 })
				TweenService:Create(ring, TweenInfo.new(0.3), { Transparency = 1 }):Play()
				Debris:AddItem(ring, 0.35)
			end)
		end
	elseif kind == "Flash" then
		sphere(position, data.Radius or 20, Color3.new(1, 1, 1), 0.15, Enum.Material.Neon)
		local cam = workspace.CurrentCamera
		local dist = (cam.CFrame.Position - position).Magnitude
		if dist < (data.Radius or 20) * 1.5 then
			local gui = Players.LocalPlayer.PlayerGui:FindFirstChild("PH_Notify")
			if gui then
				local white = Instance.new("Frame")
				white.BackgroundColor3 = Color3.new(1, 1, 1)
				white.Size = UDim2.fromScale(1, 1)
				white.BackgroundTransparency = 0.1
				white.Parent = gui
				TweenService:Create(white, TweenInfo.new(1.2), { BackgroundTransparency = 1 }):Play()
				Debris:AddItem(white, 1.3)
			end
		end
	elseif kind == "Call" or kind == "SnareTrip" then
		sphere(position, 4, Color3.fromRGB(255, 200, 80), 0.4, Enum.Material.Neon)
	end
end

function CombatFx.Init()
	folder = Instance.new("Folder")
	folder.Name = "PH_CombatFx"
	folder.Parent = workspace.CurrentCamera

	Net.Get("ShotFx").OnClientEvent:Connect(function(shooter, weaponId, from, ends)
		if typeof(from) ~= "Vector3" or type(ends) ~= "table" then
			return
		end
		local muzzle = from
		local character = shooter and shooter.Character
		local held = character and character:FindFirstChild("HeldItem")
		local att = held and held.PrimaryPart and held.PrimaryPart:FindFirstChild("Muzzle")
		if att then
			muzzle = att.WorldPosition
		end
		for _, to in ends do
			CombatFx.Tracer(muzzle, to, weaponId)
		end
		require(script.Parent.SfxController).Gunshot(weaponId, muzzle, character)
	end)
	Net.Get("ProjectileFx").OnClientEvent:Connect(function(weaponId, origin, velocity, gravity, lifetime, shooter)
		CombatFx.Projectile(weaponId, origin, velocity, gravity, lifetime)
		-- the shooter already heard it locally
		if typeof(origin) == "Vector3" and shooter ~= game:GetService("Players").LocalPlayer then
			require(script.Parent.SfxController).Gunshot(weaponId, origin, shooter and shooter.Character)
		end
	end)
	Net.Get("ItemFx").OnClientEvent:Connect(function(kind, position, data)
		CombatFx.Item(kind, position, data)
	end)
end

return CombatFx
