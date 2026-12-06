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

-- Water guns (v110, the fishing guns): a see-through jet of water, droplets flying along it and a
-- splash where it lands, instead of a bullet line. Width / colour per gun.
local WATER_GUNS = {
	ReefRepeater = { Width = 0.32, Color = Color3.fromRGB(110, 200, 255), Drops = 2, Splash = 3 },
	RiptideRifle = { Width = 0.6, Color = Color3.fromRGB(70, 170, 255), Drops = 3, Splash = 5 },
	LeviathanRailgun = { Width = 1.1, Color = Color3.fromRGB(60, 230, 230), Drops = 4, Splash = 8, Ring = true },
}

function CombatFx.IsWater(weaponId: string?): boolean
	return WATER_GUNS[weaponId or ""] ~= nil
end

local function waterShot(from: Vector3, to: Vector3, look)
	local length = (to - from).Magnitude
	local w = look.Width
	local cf = CFrame.lookAt((from + to) / 2, to)
	-- the jet: a glassy outer stream and a bright core
	local jet = fxPart({ Size = Vector3.new(w, w, length), CFrame = cf, Color = look.Color, Material = Enum.Material.Glass, Transparency = 0.35 })
	local core = fxPart({ Size = Vector3.new(w * 0.35, w * 0.35, length), CFrame = cf, Color = Color3.fromRGB(225, 250, 255), Transparency = 0.25 })
	TweenService:Create(jet, TweenInfo.new(0.18), { Transparency = 1, Size = Vector3.new(w * 1.6, w * 1.6, length) }):Play()
	TweenService:Create(core, TweenInfo.new(0.12), { Transparency = 1 }):Play()
	Debris:AddItem(jet, 0.2)
	Debris:AddItem(core, 0.14)
	-- droplets racing down the stream
	local dir = (to - from).Unit
	for i = 1, look.Drops do
		local s = w * (0.6 + math.random() * 0.5)
		local start = from + dir * (length * (i - 1) / (look.Drops * 2))
		local drop = fxPart({ Shape = Enum.PartType.Ball, Size = Vector3.new(s, s, s), CFrame = CFrame.new(start), Color = look.Color, Material = Enum.Material.Glass, Transparency = 0.2 })
		TweenService:Create(drop, TweenInfo.new(math.min(0.25, length / 300), Enum.EasingStyle.Linear), { CFrame = CFrame.new(to), Transparency = 0.6 }):Play()
		Debris:AddItem(drop, math.min(0.25, length / 300) + 0.02)
	end
	-- the splash: drops thrown up and out, and (big guns) a ring of water
	for _ = 1, look.Splash do
		local s = 0.25 + math.random() * w * 0.5
		local p = fxPart({ Shape = Enum.PartType.Ball, Size = Vector3.new(s, s, s), CFrame = CFrame.new(to), Color = look.Color:Lerp(Color3.new(1, 1, 1), math.random() * 0.5), Material = Enum.Material.Glass, Transparency = 0.15 })
		local out = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5).Unit * (1 + math.random() * 2.5 * w + 1)
		local up = 1 + math.random() * 2.5
		TweenService:Create(p, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(to + out * 0.6 + Vector3.new(0, up, 0)) }):Play()
		task.delay(0.16, function()
			if p.Parent then
				TweenService:Create(p, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(to + out + Vector3.new(0, -0.5, 0)), Transparency = 1 }):Play()
			end
		end)
		Debris:AddItem(p, 0.4)
	end
	if look.Ring then
		local ring = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 1, 1), CFrame = CFrame.new(to) * CFrame.Angles(0, 0, math.rad(90)), Color = look.Color, Material = Enum.Material.Glass, Transparency = 0.3 })
		TweenService:Create(ring, TweenInfo.new(0.3), { Size = Vector3.new(0.2, 7, 7), Transparency = 1 }):Play()
		Debris:AddItem(ring, 0.32)
	end
end

-- Crystal guns (v113, the mining drops): a glowing beam with crystal shards spinning along it and
-- a burst of glittering shards where it hits. Prism = rainbow colours; Void = a black core.
local CRYSTAL_GUNS = {
	GeodeCarbine = { Width = 0.22, Color = Color3.fromRGB(120, 180, 255), Shards = 1, Burst = 3 },
	PrismScatter = { Width = 0.18, Color = Color3.fromRGB(205, 130, 255), Shards = 1, Burst = 2, Prism = true },
	VoidheartRailgun = { Width = 0.9, Color = Color3.fromRGB(255, 70, 180), Shards = 4, Burst = 9, Void = true },
}
local PRISM = { Color3.fromRGB(255, 90, 90), Color3.fromRGB(255, 200, 60), Color3.fromRGB(90, 255, 140), Color3.fromRGB(80, 170, 255), Color3.fromRGB(200, 110, 255) }

local function crystalShot(from: Vector3, to: Vector3, look)
	local length = (to - from).Magnitude
	local w = look.Width
	local color = if look.Prism then PRISM[math.random(1, #PRISM)] else look.Color
	local cf = CFrame.lookAt((from + to) / 2, to)
	local beam = fxPart({ Size = Vector3.new(w, w, length), CFrame = cf, Color = color, Transparency = 0.15 })
	TweenService:Create(beam, TweenInfo.new(0.16), { Transparency = 1, Size = Vector3.new(w * 0.2, w * 0.2, length) }):Play()
	Debris:AddItem(beam, 0.18)
	if look.Void then
		local core = fxPart({ Size = Vector3.new(w * 0.45, w * 0.45, length), CFrame = cf, Color = Color3.fromRGB(20, 5, 30), Material = Enum.Material.SmoothPlastic, Transparency = 0 })
		TweenService:Create(core, TweenInfo.new(0.22), { Transparency = 1 }):Play()
		Debris:AddItem(core, 0.24)
	end
	-- spinning shards racing down the beam
	local dir = (to - from).Unit
	for i = 1, look.Shards do
		local s = w * 0.9 + 0.25
		local start = from + dir * (length * (i - 1) / (look.Shards * 2))
		local shard = fxPart({ Size = Vector3.new(s * 0.5, s * 0.5, s * 1.6), CFrame = CFrame.lookAt(start, to), Color = color, Material = Enum.Material.Glass, Transparency = 0.1 })
		local t = math.min(0.2, length / 350)
		TweenService:Create(shard, TweenInfo.new(t, Enum.EasingStyle.Linear), { CFrame = CFrame.lookAt(to, to + dir) * CFrame.Angles(0, 0, math.pi * 3) }):Play()
		Debris:AddItem(shard, t + 0.02)
	end
	-- glittering shards burst out where it hits
	for _ = 1, look.Burst do
		local s = 0.2 + math.random() * (0.25 + w * 0.3)
		local c = if look.Prism then PRISM[math.random(1, #PRISM)] else color
		local p = fxPart({ Size = Vector3.new(s, s * 2, s), CFrame = CFrame.new(to) * CFrame.Angles(math.random() * 6, math.random() * 6, 0), Color = c, Material = Enum.Material.Glass, Transparency = 0.1 })
		local out = (Vector3.new(math.random() - 0.5, math.random() * 0.8, math.random() - 0.5)).Unit * (1.5 + math.random() * 2.5 + w * 3)
		TweenService:Create(p, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(to + out) * CFrame.Angles(math.random() * 6, math.random() * 6, 0), Transparency = 1 }):Play()
		Debris:AddItem(p, 0.32)
	end
	local flash = fxPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * (0.8 + w), CFrame = CFrame.new(to), Color = color, Transparency = 0.2 })
	TweenService:Create(flash, TweenInfo.new(0.18), { Size = Vector3.one * (2 + w * 4), Transparency = 1 }):Play()
	Debris:AddItem(flash, 0.2)
	if look.Void then
		local ring = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 1, 1), CFrame = CFrame.new(to) * CFrame.Angles(0, 0, math.rad(90)), Color = color, Transparency = 0.2 })
		TweenService:Create(ring, TweenInfo.new(0.32), { Size = Vector3.new(0.2, 9, 9), Transparency = 1 }):Play()
		Debris:AddItem(ring, 0.34)
	end
end

function CombatFx.IsCrystal(weaponId: string?): boolean
	return CRYSTAL_GUNS[weaponId or ""] ~= nil
end

function CombatFx.Tracer(from: Vector3, to: Vector3, weaponId: string?)
	local length = (to - from).Magnitude
	if length < 0.5 then
		return
	end
	local water = WATER_GUNS[weaponId or ""]
	if water then
		waterShot(from, to, water)
		return
	end
	local crystalLook = CRYSTAL_GUNS[weaponId or ""]
	if crystalLook then
		crystalShot(from, to, crystalLook)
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

-- Thrown grenades (v92): the real item model arcs from the hand, spins, lands, bounces once,
-- rolls to a stop and sits there (blinking / sputtering) until its fuse runs out.
local function thrown(from: Vector3, data)
	local to = data.To
	local item = data.Item
	if typeof(to) ~= "Vector3" or type(item) ~= "string" then
		return
	end
	local cam = workspace.CurrentCamera
	if cam and (cam.CFrame.Position - from).Magnitude > 400 then
		return
	end
	local ItemModels = require(ReplicatedStorage.Shared.Modules.ItemModels)
	local ok, model = pcall(ItemModels.Build, item)
	if not ok or not model then
		return
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
		end
	end
	model.Parent = folder
	-- a faint trail behind it
	local handle = model.PrimaryPart :: BasePart
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.12, -0.3)
	a0.Parent = handle
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.12, -0.3)
	a1.Parent = handle
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.18
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 240, 210))
	trail.Transparency = NumberSequence.new(0.5, 1)
	trail.FaceCamera = true
	trail.Parent = handle

	local Sfx = require(script.Parent.SfxController)
	local flight = math.max(0.2, data.Time or 0.6)
	local fuse = data.Fuse or 0.3
	local dist = (to - from).Magnitude
	local arc = math.clamp(dist * 0.28, 2.5, 14)
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local dir = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
	local rest = to + dir * math.clamp(dist * 0.08, 0.6, 3) -- where it ends up after the bounce
	local spinAxis = dir:Cross(Vector3.yAxis)
	local start = os.clock()
	local landed, bounced = false, false
	local conn
	local nextBlink = 0
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - start
		local pos, rot
		if t < flight then
			local k = t / flight
			pos = from:Lerp(to + Vector3.new(0, 0.25, 0), k) + Vector3.new(0, arc * 4 * k * (1 - k), 0)
			rot = CFrame.fromAxisAngle(spinAxis, -t * 14)
		else
			if not landed then
				landed = true
				Sfx.Fx("GrenadeBounce", to, 1, 0.95 + math.random() * 0.1, 70)
				-- dust puff where it hits
				local puff = fxPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.6, CFrame = CFrame.new(to), Color = Color3.fromRGB(150, 135, 110), Material = Enum.Material.SmoothPlastic, Transparency = 0.4 })
				TweenService:Create(puff, TweenInfo.new(0.35), { Size = Vector3.one * 2.4, Transparency = 1 }):Play()
				Debris:AddItem(puff, 0.4)
			end
			local bt = t - flight
			local bounceTime = 0.28
			if bt < bounceTime then
				local k = bt / bounceTime
				pos = to:Lerp(rest, k) + Vector3.new(0, 0.25 + 1.1 * 4 * k * (1 - k), 0)
				rot = CFrame.fromAxisAngle(spinAxis, -(flight + bt) * 10)
			else
				if not bounced then
					bounced = true
					Sfx.Fx("GrenadeBounce", rest, 0.55, 1.15, 50)
				end
				-- settle on its side and keep rolling a tiny bit
				pos = rest + Vector3.new(0, 0.25, 0)
				rot = CFrame.Angles(0, math.atan2(-dir.X, -dir.Z), 0) * CFrame.Angles(0, 0, math.rad(90))
				-- fuse effects
				if item == "Flashbang" and os.clock() >= nextBlink then
					nextBlink = os.clock() + 0.15
					local blink = fxPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.5, CFrame = CFrame.new(pos + Vector3.new(0, 0.35, 0)), Color = Color3.fromRGB(255, 60, 40), Transparency = 0.1 })
					Debris:AddItem(blink, 0.06)
				elseif item == "SmokeBomb" and os.clock() >= nextBlink then
					nextBlink = os.clock() + 0.08
					local puff = fxPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.5, CFrame = CFrame.new(pos + Vector3.new(0, 0.3, 0)), Color = Color3.fromRGB(200, 200, 200), Material = Enum.Material.SmoothPlastic, Transparency = 0.3 })
					TweenService:Create(puff, TweenInfo.new(0.6), { Size = Vector3.one * 2.5, Transparency = 1, CFrame = puff.CFrame + Vector3.new(math.random() - 0.5, 1.5, math.random() - 0.5) }):Play()
					Debris:AddItem(puff, 0.65)
				end
			end
		end
		model:PivotTo(CFrame.new(pos) * rot)
		if t >= flight + math.max(fuse, 0.05) then
			conn:Disconnect()
			if item == "SmokeBomb" then
				-- the canister stays a moment in the smoke
				task.delay(4, function()
					model:Destroy()
				end)
			else
				model:Destroy()
			end
		end
	end)
end

-- Heal landed: green crosses rise around the character and a "+70 HP" number pops.
local function healed(position: Vector3, data)
	local character = data.Character
	local root = typeof(character) == "Instance" and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local base = if root then root.Position else position
	local ring = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 2, 2), CFrame = CFrame.new(base - Vector3.new(0, 2.6, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(90, 255, 140), Transparency = 0.35 })
	TweenService:Create(ring, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { Size = Vector3.new(0.2, 9, 9), Transparency = 1 }):Play()
	Debris:AddItem(ring, 0.65)
	for i = 1, 10 do
		local a = i / 10 * math.pi * 2
		local p0 = base + Vector3.new(math.cos(a) * 1.6, -1.5 + math.random() * 1.5, math.sin(a) * 1.6)
		local cross = fxPart({ Size = Vector3.new(0.35, 0.12, 0.12), CFrame = CFrame.new(p0), Color = Color3.fromRGB(110, 255, 150), Transparency = 0.1 })
		local bar = fxPart({ Size = Vector3.new(0.12, 0.35, 0.12), CFrame = CFrame.new(p0), Color = Color3.fromRGB(110, 255, 150), Transparency = 0.1 })
		local rise = Vector3.new(0, 2.5 + math.random() * 1.5, 0)
		TweenService:Create(cross, TweenInfo.new(0.9), { CFrame = cross.CFrame + rise, Transparency = 1 }):Play()
		TweenService:Create(bar, TweenInfo.new(0.9), { CFrame = bar.CFrame + rise, Transparency = 1 }):Play()
		Debris:AddItem(cross, 0.95)
		Debris:AddItem(bar, 0.95)
	end
	if root and type(data.Amount) == "number" and data.Amount > 0 then
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(120, 40)
		bb.StudsOffset = Vector3.new(0, 3.2, 0)
		bb.AlwaysOnTop = true
		bb.Adornee = root
		bb.Parent = folder
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Text = `+{data.Amount} HP`
		label.TextColor3 = Color3.fromRGB(120, 255, 150)
		label.TextStrokeTransparency = 0.3
		label.TextScaled = true
		label.Font = Enum.Font.GothamBlack
		label.Parent = bb
		TweenService:Create(bb, TweenInfo.new(1.1), { StudsOffset = Vector3.new(0, 5, 0) }):Play()
		TweenService:Create(label, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		Debris:AddItem(bb, 1.15)
	end
end

-- Grapple hook (v92): a three-pronged claw flies out on a braided cable, bites into the surface
-- with sparks, the winch reels you in, then the claw snaps back. Drawn on every client (the
-- firing player draws it locally, others get it relayed through the server).
-- Returns the time until the claw latches (the pull starts then).
local function buildClaw(): Model
	local m = Instance.new("Model")
	m.Name = "GrappleClaw"
	local function part(size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?): BasePart
		local p = Instance.new("Part")
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.MaterialVariant = "PH_GunMetal"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		if shape then
			p.Shape = shape
		end
		p.Parent = m
		return p
	end
	-- built pointing along -Z
	local hub = part(Vector3.new(0.5, 0.32, 0.32), CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(60, 62, 66), Enum.PartType.Cylinder)
	m.PrimaryPart = hub
	part(Vector3.new(0.18, 0.18, 0.7), CFrame.new(0, 0, -0.45), Color3.fromRGB(140, 144, 150))
	part(Vector3.new(0.22, 0.22, 0.22), CFrame.new(0, 0, 0.3), Color3.fromRGB(255, 122, 26), Enum.PartType.Ball) -- cable eye
	for k = 0, 2 do
		local spin = CFrame.Angles(0, 0, k * math.rad(120))
		part(Vector3.new(0.1, 0.1, 0.55), spin * CFrame.new(0, 0.22, -0.35) * CFrame.Angles(math.rad(35), 0, 0), Color3.fromRGB(150, 155, 160))
		part(Vector3.new(0.1, 0.1, 0.3), spin * CFrame.new(0, 0.42, -0.6) * CFrame.Angles(math.rad(-40), 0, 0), Color3.fromRGB(190, 195, 200))
	end
	return m
end

function CombatFx.Grapple(character: Model, target: Vector3, pullTime: number): number
	local Sfx = require(script.Parent.SfxController)
	local held = character:FindFirstChild("HeldItem")
	local muzzleAtt = held and held.PrimaryPart and held.PrimaryPart:FindFirstChild("Muzzle") :: Attachment?
	local hand = character:FindFirstChild("RightHand") :: BasePart?
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local from = if muzzleAtt then muzzleAtt.WorldPosition elseif hand then hand.Position else target
	local dist = (target - from).Magnitude
	local travel = math.clamp(dist / 240, 0.06, 0.4)

	local claw = buildClaw()
	claw:PivotTo(CFrame.lookAt(from, target))
	claw.Parent = folder
	local clawAtt = Instance.new("Attachment")
	clawAtt.Position = Vector3.new(0, 0, 0.3)
	clawAtt.Parent = claw.PrimaryPart
	-- the rope starts at the gun's muzzle (or the hand)
	local startAtt = muzzleAtt
	local tempAtt: Attachment? = nil
	if not startAtt and hand then
		tempAtt = Instance.new("Attachment")
		tempAtt.Parent = hand
		startAtt = tempAtt
	end
	local rope = Instance.new("Beam")
	rope.Attachment0 = startAtt
	rope.Attachment1 = clawAtt
	rope.Width0 = 0.12
	rope.Width1 = 0.12
	rope.Segments = 24
	rope.FaceCamera = true
	rope.LightInfluence = 1
	rope.Color = ColorSequence.new(Color3.fromRGB(70, 66, 58))
	rope.Transparency = NumberSequence.new(0)
	rope.Parent = claw.PrimaryPart
	Sfx.Fx("GrappleFire", from, 1, 1, 120)

	local start = os.clock()
	local latched = false
	local reel: Sound? = nil
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - start
		local fromNow = if startAtt and startAtt.Parent then startAtt.WorldPosition else from
		if t < travel then
			local k = t / travel
			local p = fromNow:Lerp(target, k)
			claw:PivotTo(CFrame.lookAt(p, p + (target - fromNow)) * CFrame.Angles(0, 0, t * 25))
			-- the cable whips out with a little sag
			rope.CurveSize0 = -2 * (1 - k)
			rope.CurveSize1 = 2 * (1 - k)
		elseif t < travel + pullTime then
			if not latched then
				latched = true
				claw:PivotTo(CFrame.lookAt(target - (target - fromNow).Unit * 0.3, target + (target - fromNow).Unit))
				rope.CurveSize0, rope.CurveSize1 = 0, 0
				Sfx.Fx("GrappleLatch", target, 1, 1, 140)
				for _ = 1, 10 do
					local s = fxPart({ Size = Vector3.new(0.08, 0.08, 0.5), CFrame = CFrame.lookAt(target, target + Vector3.new(math.random() - 0.5, math.random(), math.random() - 0.5)), Color = Color3.fromRGB(255, 200, 90) })
					TweenService:Create(s, TweenInfo.new(0.25), { CFrame = s.CFrame * CFrame.new(0, 0, -2.5), Transparency = 1 }):Play()
					Debris:AddItem(s, 0.3)
				end
				local dust = fxPart({ Shape = Enum.PartType.Ball, Size = Vector3.one, CFrame = CFrame.new(target), Color = Color3.fromRGB(150, 140, 120), Material = Enum.Material.SmoothPlastic, Transparency = 0.4 })
				TweenService:Create(dust, TweenInfo.new(0.4), { Size = Vector3.one * 3, Transparency = 1 }):Play()
				Debris:AddItem(dust, 0.45)
				-- winch whirr while reeling in
				local def = require(ReplicatedStorage.Shared.Config.Audio).Fx.GrappleReel
				if root and def and def.Id ~= "" then
					local s = Instance.new("Sound")
					s.SoundId = "rbxassetid://" .. def.Id
					s.Volume = def.Volume or 0.5
					s.PlaybackSpeed = def.Pitch or 1
					s.Looped = true
					s.RollOffMaxDistance = 90
					s.Parent = root
					s:Play()
					reel = s
				end
			end
			-- taut cable vibrates a touch
			local wob = math.sin(t * 60) * 0.15
			rope.CurveSize0, rope.CurveSize1 = wob, -wob
		else
			-- release: the claw snaps back to the gun
			local back = (t - travel - pullTime) / 0.15
			if reel then
				reel:Destroy()
				reel = nil
			end
			if back >= 1 then
				conn:Disconnect()
				claw:Destroy()
				if tempAtt then
					tempAtt:Destroy()
				end
				return
			end
			local p = target:Lerp(fromNow, back)
			claw:PivotTo(CFrame.lookAt(p, p + (target - fromNow)))
		end
	end)
	return travel
end

function CombatFx.Item(kind: string, position: Vector3, data)
	data = data or {}
	if kind == "Grapple" then
		local who = data.Player
		if typeof(who) == "Instance" and who ~= Players.LocalPlayer and who:IsA("Player") and who.Character and typeof(data.To) == "Vector3" then
			CombatFx.Grapple(who.Character, data.To, data.Pull or 1)
		end
	elseif kind == "Zap" and type(data.To) == "table" then
		-- jagged lightning from the shock rod's orb to everything it hits
		for _, to in data.To do
			if typeof(to) == "Vector3" then
				local points = { position }
				local n = 6
				for i = 1, n - 1 do
					local p = position:Lerp(to, i / n)
					table.insert(points, p + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 1.6)
				end
				table.insert(points, to)
				for i = 1, #points - 1 do
					local a, b = points[i], points[i + 1]
					local seg = fxPart({ Size = Vector3.new(0.14, 0.14, (b - a).Magnitude), CFrame = CFrame.lookAt((a + b) / 2, b), Color = Color3.fromRGB(170, 235, 255), Transparency = 0 })
					TweenService:Create(seg, TweenInfo.new(0.15), { Transparency = 1 }):Play()
					Debris:AddItem(seg, 0.16)
				end
				local flash = fxPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 1.2, CFrame = CFrame.new(to), Color = Color3.fromRGB(150, 230, 255), Transparency = 0.3 })
				TweenService:Create(flash, TweenInfo.new(0.2), { Size = Vector3.one * 3, Transparency = 1 }):Play()
				Debris:AddItem(flash, 0.22)
			end
		end
	elseif kind == "Thrown" then
		thrown(position, data)
	elseif kind == "Healed" then
		healed(position, data)
	elseif kind == "ScanPulse" then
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
		local core = fxPart({ Shape = Enum.PartType.Ball, Size = Vector3.one * 2, CFrame = CFrame.new(position + Vector3.new(0, 0.5, 0)), Color = Color3.new(1, 1, 1), Transparency = 0 })
		local light = Instance.new("PointLight")
		light.Range = 60
		light.Brightness = 12
		light.Parent = core
		TweenService:Create(light, TweenInfo.new(0.5), { Brightness = 0 }):Play()
		TweenService:Create(core, TweenInfo.new(0.5), { Transparency = 1, Size = Vector3.one * 6 }):Play()
		Debris:AddItem(core, 0.55)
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
	elseif kind == "TarSplat" then
		-- glossy black splash + flying droplets
		local disc = fxPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, 1, 1), CFrame = CFrame.new(position + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(18, 14, 14), Material = Enum.Material.Glass, Transparency = 0 })
		TweenService:Create(disc, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = Vector3.new(0.15, 9, 9) }):Play()
		task.delay(2.5, function()
			TweenService:Create(disc, TweenInfo.new(1), { Transparency = 1 }):Play()
			Debris:AddItem(disc, 1.05)
		end)
		for _ = 1, 10 do
			local drop = Instance.new("Part")
			drop.Shape = Enum.PartType.Ball
			drop.Size = Vector3.one * (0.25 + math.random() * 0.3)
			drop.Color = Color3.fromRGB(20, 16, 16)
			drop.Material = Enum.Material.Glass
			drop.CanCollide = false
			drop.CanQuery = false
			drop.CanTouch = false
			drop.CFrame = CFrame.new(position + Vector3.new(0, 0.5, 0))
			drop.AssemblyLinearVelocity = Vector3.new((math.random() - 0.5) * 30, 12 + math.random() * 10, (math.random() - 0.5) * 30)
			drop.Parent = folder
			Debris:AddItem(drop, 0.9)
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
