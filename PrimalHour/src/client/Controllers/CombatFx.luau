-- CombatFx: purely visual combat effects drawn locally (tracers, muzzle flashes, impacts,
-- projectile visuals, gadgets and grenades). Nothing here affects gameplay; the server decides hits.
-- v119: everything is drawn with the Vfx library (textured particles / beams / decals) instead of
-- glowing Neon blocks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Modules.Net)
local Vfx = require(script.Parent.Vfx)
local WeaponFx = require(script.Parent.WeaponFx) -- v143 biome weapon looks

local T = Vfx.Tex
local WHITE = Color3.new(1, 1, 1)
local CombatFx = {}

local TRACER_COLORS = {
	FlareRevolver = Color3.fromRGB(255, 90, 50),
	TranqRifle = Color3.fromRGB(90, 200, 255),
	VolcanicRepeater = Color3.fromRGB(255, 130, 30),
	ChronoRifle = Color3.fromRGB(140, 210, 255),
	BigGameExpress = Color3.fromRGB(255, 240, 200),
	AutoTurret = Color3.fromRGB(255, 200, 80),
}
local TRACER_WIDTH = { BigGameExpress = 0.24, VolcanicRepeater = 0.14, FlareRevolver = 0.14 }
local MUZZLE_SCALE = { BigGameExpress = 1.6, FlareRevolver = 1.1, VolcanicRepeater = 1.15, TranqRifle = 0.9 }

-- what flies up when a shot hits the ground / a wall
local SURFACE: { [Enum.Material]: Color3 } = {
	[Enum.Material.Grass] = Color3.fromRGB(105, 125, 70),
	[Enum.Material.LeafyGrass] = Color3.fromRGB(95, 120, 60),
	[Enum.Material.Ground] = Color3.fromRGB(135, 112, 86),
	[Enum.Material.Mud] = Color3.fromRGB(88, 68, 50),
	[Enum.Material.Sand] = Color3.fromRGB(215, 195, 145),
	[Enum.Material.Sandstone] = Color3.fromRGB(200, 160, 120),
	[Enum.Material.Rock] = Color3.fromRGB(140, 135, 130),
	[Enum.Material.Slate] = Color3.fromRGB(110, 110, 115),
	[Enum.Material.Basalt] = Color3.fromRGB(80, 78, 78),
	[Enum.Material.Limestone] = Color3.fromRGB(200, 195, 175),
	[Enum.Material.Snow] = Color3.fromRGB(232, 238, 245),
	[Enum.Material.Ice] = Color3.fromRGB(190, 225, 245),
	[Enum.Material.Glacier] = Color3.fromRGB(190, 225, 245),
	[Enum.Material.Salt] = Color3.fromRGB(230, 225, 220),
	[Enum.Material.CrackedLava] = Color3.fromRGB(95, 62, 50),
	[Enum.Material.Asphalt] = Color3.fromRGB(90, 90, 95),
	[Enum.Material.Concrete] = Color3.fromRGB(150, 150, 150),
	[Enum.Material.Cobblestone] = Color3.fromRGB(140, 135, 130),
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

local function isCreature(inst: Instance?): boolean
	local node = inst
	while node and node ~= workspace do
		if node:IsA("Model") and (node:FindFirstChildOfClass("Humanoid") or node:GetAttribute("Species") ~= nil or node:HasTag("Dino")) then
			return true
		end
		node = node.Parent
	end
	return false
end

-- A shot landing on the world: dust and chips of whatever it hit (creatures get ImpactFx sparks).
local surfaceParams = RaycastParams.new()
surfaceParams.FilterType = Enum.RaycastFilterType.Exclude
surfaceParams.IgnoreWater = false
local lastSurface = 0

local function surfaceImpact(pos: Vector3, normal: Vector3, material: Enum.Material?, inst: Instance?, color: Color3, scale: number)
	local clock = os.clock()
	if clock - lastSurface < 0.03 then
		return -- shotgun pellets: a few is plenty
	end
	lastSurface = clock
	if material == Enum.Material.Water then
		Vfx.Splash(pos, 0.5 * scale)
		return
	end
	local surf = (material and SURFACE[material]) or (inst and inst:IsA("BasePart") and (inst :: BasePart).Color) or Color3.fromRGB(140, 130, 120)
	local metal = material == Enum.Material.Metal or material == Enum.Material.DiamondPlate or material == Enum.Material.CorrodedMetal
	Vfx.Hit(pos, { Normal = normal, Color = color, Scale = 0.55 * scale, Kind = if metal then nil else "Rock", Surface = surf, Light = false })
end

-- find what an end point (from another player's shot) is resting on
local function probeSurface(from: Vector3, to: Vector3): RaycastResult?
	local dir = to - from
	if dir.Magnitude < 0.5 then
		return nil
	end
	local u = dir.Unit
	surfaceParams.FilterDescendantsInstances = { folder, Vfx.Folder() }
	return workspace:Raycast(to - u * 0.6, u * 1.6, surfaceParams)
end

-- Water guns (v110, the fishing guns): a see-through jet of water, droplets flying along it and a
-- splash where it lands, instead of a bullet line. Width / colour per gun.
local WATER_GUNS = {
	ReefRepeater = { Width = 0.32, Color = Color3.fromRGB(110, 200, 255), Drops = 2, Splash = 0.6 },
	RiptideRifle = { Width = 0.6, Color = Color3.fromRGB(70, 170, 255), Drops = 3, Splash = 1 },
	LeviathanRailgun = { Width = 1.1, Color = Color3.fromRGB(60, 230, 230), Drops = 5, Splash = 1.8, Ring = true },
}

function CombatFx.IsWater(weaponId: string?): boolean
	return WATER_GUNS[weaponId or ""] ~= nil
end

local function waterShot(from: Vector3, to: Vector3, look)
	local w = look.Width
	local dir = (to - from).Unit
	-- a glassy outer stream that swells as it fades, and a bright core
	Vfx.Beam(from, to, { Texture = T.Trail, Color = look.Color, Width = w * 2.2, Alpha = 0.25, LightEmission = 0.35, Brightness = 1.6, Life = 0.22, Shrink = -0.5, TextureSpeed = 4 })
	Vfx.Beam(from, to, { Texture = T.Tracer, Color = look.Color:Lerp(WHITE, 0.65), Width = w * 0.75, Brightness = 2.5, Life = 0.12 })
	-- droplets spraying off the stream
	for i = 1, look.Drops do
		local p = from:Lerp(to, i / (look.Drops + 1))
		Vfx.Emit("Droplets", Vfx.Axis(p, dir), 2, { Scale = 0.45 + w * 0.3, Spread = 30, Color = look.Color:Lerp(WHITE, 0.4) })
	end
	-- the splash where it lands
	Vfx.Splash(to, look.Splash, look.Color:Lerp(WHITE, 0.45))
	Vfx.Emit("Glow", to, 1, { Color = look.Color, Scale = 0.4 + w * 0.5 })
	if look.Ring then
		Vfx.Emit("AirRing", Vfx.Axis(to, -dir), 1, { Color = look.Color:Lerp(WHITE, 0.3), Scale = 1.1 })
		Vfx.Emit("Bubbles", to, 6, { Color = look.Color:Lerp(WHITE, 0.5), Scale = 1.4 })
	end
end

-- Crystal guns (v113, the mining drops): a glowing beam with glittering shards and a crystal burst
-- where it hits. Prism = a rainbow beam; Void = a black core.
local CRYSTAL_GUNS = {
	GeodeCarbine = { Width = 0.22, Color = Color3.fromRGB(120, 180, 255), Shards = 2, Burst = 0.7 },
	PrismScatter = { Width = 0.18, Color = Color3.fromRGB(205, 130, 255), Shards = 1, Burst = 0.55, Prism = true },
	VoidheartRailgun = { Width = 0.9, Color = Color3.fromRGB(255, 70, 180), Shards = 5, Burst = 1.6, Void = true },
	-- v139 rebirth guns: cyan "time" beams with glittering shards (same cheap crystal look)
	ParadoxPistol = { Width = 0.2, Color = Color3.fromRGB(70, 235, 255), Shards = 1, Burst = 0.6 },
	TimewarpScatter = { Width = 0.16, Color = Color3.fromRGB(110, 240, 255), Shards = 1, Burst = 0.5 },
	EpochRifle = { Width = 0.2, Color = Color3.fromRGB(70, 235, 255), Shards = 1, Burst = 0.6 },
}
local PRISM = { Color3.fromRGB(255, 90, 90), Color3.fromRGB(255, 200, 60), Color3.fromRGB(90, 255, 140), Color3.fromRGB(80, 170, 255), Color3.fromRGB(200, 110, 255) }
local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, PRISM[1]),
	ColorSequenceKeypoint.new(0.25, PRISM[2]),
	ColorSequenceKeypoint.new(0.5, PRISM[3]),
	ColorSequenceKeypoint.new(0.75, PRISM[4]),
	ColorSequenceKeypoint.new(1, PRISM[5]),
})

local function crystalShot(from: Vector3, to: Vector3, look)
	local w = look.Width
	local color = if look.Prism then PRISM[math.random(1, #PRISM)] else look.Color
	if look.Prism then
		Vfx.Beam(from, to, { Texture = T.Tracer, Color = RAINBOW, Width = w * 1.2, Brightness = 3, Life = 0.16 })
		Vfx.Beam(from, to, { Texture = T.Tracer, Color = RAINBOW, Width = w * 5, Alpha = 0.55, Brightness = 1.5, Life = 0.22, Shrink = 0.3 })
	else
		Vfx.Tracer(from, to, { Color = color, Width = w, Life = 0.16 })
	end
	if look.Void then
		Vfx.Beam(from, to, { Texture = T.Tracer, Color = Color3.fromRGB(25, 4, 35), Width = w * 0.9, LightEmission = 0, Brightness = 1, Life = 0.28, Shrink = 0.2 })
		Vfx.Beam(from, to, { Texture = T.Lightning1, Color = color, Width = w * 2.2, Brightness = 3, Life = 0.2, TextureSpeed = 6 })
	end
	-- glittering shards hanging along the beam
	for _ = 1, look.Shards do
		local p = from:Lerp(to, math.random())
		Vfx.Emit("Glints", p, 1, { Color = color:Lerp(WHITE, 0.3), Scale = 0.5 + w })
	end
	Vfx.Hit(to, { Kind = "Crystal", Color = color, Scale = look.Burst, Light = look.Void == true })
	if look.Void then
		Vfx.Burst(to, { Color = color, Radius = 7, Glints = false })
	end
end

function CombatFx.IsCrystal(weaponId: string?): boolean
	return CRYSTAL_GUNS[weaponId or ""] ~= nil
end

-- hit: the local raycast result when we have it (own shots); otherwise the end point is probed
function CombatFx.Tracer(from: Vector3, to: Vector3, weaponId: string?, hit: RaycastResult?, seed: number?)
	local length = (to - from).Magnitude
	if length < 0.5 then
		return
	end
	if WeaponFx.Tracer(from, to, weaponId, hit, seed) then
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
	local color = TRACER_COLORS[weaponId or ""] or Color3.fromRGB(255, 220, 160)
	Vfx.Tracer(from, to, { Color = color, Width = TRACER_WIDTH[weaponId or ""] or 0.1 })
	local surface = hit or probeSurface(from, to)
	if surface and not isCreature(surface.Instance) then
		surfaceImpact(surface.Position, surface.Normal, surface.Material, surface.Instance, color, if weaponId == "BigGameExpress" then 1.6 else 1)
	end
end

-- direction: where the shot goes (defaults to the camera's look)
function CombatFx.MuzzleFlash(position: Vector3, color: Color3?, direction: Vector3?, weaponId: string?, charge: number?)
	local dir = direction
	if not dir or dir.Magnitude < 1e-3 then
		local cam = workspace.CurrentCamera
		dir = if cam then cam.CFrame.LookVector else Vector3.new(0, 0, -1)
	end
	local d = (dir :: Vector3).Unit
	if WeaponFx.Muzzle(position, d, weaponId, charge) then
		return
	end
	local water = WATER_GUNS[weaponId or ""]
	if water then
		Vfx.Emit("Droplets", Vfx.Axis(position, d), 4, { Scale = 0.5 + water.Width * 0.4, Spread = 18, Color = water.Color:Lerp(WHITE, 0.4) })
		Vfx.Emit("Glow", position, 1, { Color = water.Color, Scale = 0.35 })
		return
	end
	local crystal = CRYSTAL_GUNS[weaponId or ""]
	if crystal then
		Vfx.Muzzle(CFrame.lookAt(position, position + d), { Color = crystal.Color, Scale = 0.8 + crystal.Width * 0.5, NoSmoke = true })
		Vfx.Emit("Glints", position, 2, { Color = crystal.Color:Lerp(WHITE, 0.4), Scale = 0.5 })
		return
	end
	Vfx.Muzzle(CFrame.lookAt(position, position + d), { Color = color or TRACER_COLORS[weaponId or ""] or Color3.fromRGB(255, 190, 90), Scale = MUZZLE_SCALE[weaponId or ""] or 1 })
end

local PROJECTILE_LOOKS = {
	ObsidianSpear = { Size = Vector3.new(0.3, 0.3, 6), Color = Color3.fromRGB(30, 24, 36), Trail = Color3.fromRGB(190, 120, 255) },
	HarpoonGun = { Size = Vector3.new(0.25, 0.25, 3), Color = Color3.fromRGB(150, 150, 155), Trail = Color3.fromRGB(230, 235, 240) },
	BolaLauncher = { Size = Vector3.new(1.6, 0.4, 0.4), Color = Color3.fromRGB(255, 122, 26), Trail = Color3.fromRGB(255, 170, 80) },
	AmberCannon = { Size = Vector3.new(1.6, 1.6, 1.6), Color = Color3.fromRGB(255, 150, 30), Ball = true, Trail = Color3.fromRGB(255, 170, 50), Glow = true },
	FractureCannon = { Size = Vector3.new(1.4, 1.4, 1.4), Color = Color3.fromRGB(70, 235, 255), Ball = true, Trail = Color3.fromRGB(150, 245, 255), Glow = true }, -- v139
}

function CombatFx.Projectile(weaponId: string, origin: Vector3, velocity: Vector3, gravity: number, lifetime: number, opts: any?)
	if WeaponFx.Projectile(weaponId, origin, velocity, gravity, lifetime, opts) then
		return
	end
	local look = PROJECTILE_LOOKS[weaponId] or { Size = Vector3.new(0.5, 0.5, 1), Color = Color3.new(1, 1, 1), Trail = Color3.new(1, 1, 1) }
	local p = fxPart({ Size = look.Size, Color = look.Color, Material = if look.Ball then Enum.Material.Glass else Enum.Material.Metal })
	if look.Ball then
		p.Shape = Enum.PartType.Ball
	end
	Vfx.Trail(p, { Color = Vfx.Hot(look.Trail, 0.4), Width = math.min(look.Size.X, look.Size.Y) * 1.6 + 0.2, Life = 0.25, Alpha = 0.2 })
	if look.Glow then
		local a = Instance.new("Attachment")
		a.Parent = p
		Vfx.Loop("HeadGlow", a, 40, { Color = look.Trail, Size = 2.2 })
		Vfx.Loop("Embers", a, 12, { Color = Vfx.Hot(look.Trail), Size = 0.6, Props = { LockedToPart = false, Speed = NumberRange.new(0.5, 2) } })
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder, Vfx.Folder() }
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
				if look.Ball then
					Vfx.Shatter(hit.Position, { Color = look.Color, Scale = 0.9 })
				elseif not isCreature(hit.Instance) then
					surfaceImpact(hit.Position, hit.Normal, hit.Material, hit.Instance, look.Trail, if weaponId == "ObsidianSpear" then 1.3 else 0.9)
				end
			end
			Vfx.Reap(p, if weaponId == "ObsidianSpear" then 1.2 else 0.05)
			return
		end
		pos += step
		if step.Magnitude > 0.001 then
			p.CFrame = CFrame.lookAt(pos, pos + step)
		end
	end)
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
	local handle = model.PrimaryPart :: BasePart
	Vfx.Trail(handle, { Color = Color3.fromRGB(255, 240, 210), Width = 0.35, Life = 0.2, Alpha = 0.45, LightEmission = 0.4 })
	local fuseAtt = Instance.new("Attachment")
	fuseAtt.Position = Vector3.new(0, 0.3, 0)
	fuseAtt.Parent = handle
	local sputter: ParticleEmitter? = nil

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
				Vfx.Dust(to, Color3.fromRGB(170, 155, 130), 0.5, 3)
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
					if item == "SmokeBomb" then
						sputter = Vfx.Loop("SmokeLoop", fuseAtt, 14, { Color = Color3.fromRGB(215, 215, 210), Size = 0.6 })
					end
				end
				-- settle on its side
				pos = rest + Vector3.new(0, 0.25, 0)
				rot = CFrame.Angles(0, math.atan2(-dir.X, -dir.Z), 0) * CFrame.Angles(0, 0, math.rad(90))
				if item == "Flashbang" and os.clock() >= nextBlink then
					nextBlink = os.clock() + 0.15
					Vfx.Emit("Flash", fuseAtt, 1, { Color = Color3.fromRGB(255, 60, 40), Scale = 0.25 })
					Vfx.Emit("Sparks", fuseAtt, 2, { Color = Vfx.Hot(Color3.fromRGB(255, 150, 60)), Scale = 0.25, Spread = 40 })
				end
			end
		end
		model:PivotTo(CFrame.new(pos) * rot)
		if t >= flight + math.max(fuse, 0.05) then
			conn:Disconnect()
			Vfx.StopLoop(sputter)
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

-- Heal landed: plus signs rise around the character and a "+70 HP" number pops.
local function healed(position: Vector3, data)
	local character = data.Character
	local root = typeof(character) == "Instance" and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local base = if root then root.Position else position
	Vfx.Heal(base, {})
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
		label.FontFace = require(game:GetService("ReplicatedStorage").Shared.Config.Game).Theme.Body
		label.Parent = bb
		TweenService:Create(bb, TweenInfo.new(1.1), { StudsOffset = Vector3.new(0, 5, 0) }):Play()
		TweenService:Create(label, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		Vfx.Reap(bb, 1.15)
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
		p.Material = Enum.Material.SmoothPlastic -- v128: flat cartoon colour (no gun-metal texture)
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
	Vfx.Trail(claw.PrimaryPart :: BasePart, { Color = Color3.fromRGB(255, 200, 120), Width = 0.3, Life = 0.12, Alpha = 0.4, LightEmission = 0.6 })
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
	if muzzleAtt then
		Vfx.Emit("Sparks", Vfx.Axis(from, target - from), 5, { Color = Vfx.Hot(Color3.fromRGB(255, 190, 90)), Scale = 0.4, Spread = 20 })
	end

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
				Vfx.Chip(target, (fromNow - target).Unit, Color3.fromRGB(255, 200, 90), nil, 1)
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

-- the slow field: a wobbly water bubble that hangs for `seconds`
local function slowBubble(position: Vector3, radius: number, seconds: number)
	local color = Color3.fromRGB(120, 200, 255)
	local s = fxPart({ Shape = Enum.PartType.Ball, Size = Vector3.one, CFrame = CFrame.new(position), Color = color, Transparency = 0.65, Material = Enum.Material.ForceField })
	TweenService:Create(s, TweenInfo.new(math.min(0.3, seconds), Enum.EasingStyle.Back), { Size = Vector3.one * radius * 2 }):Play()
	Vfx.Shockwave(position, Vector3.yAxis, radius * 1.1, color, 0.5)
	local a = Vfx.AttachAt(position)
	Vfx.Loop("Bubbles", a, 10, { Color = color:Lerp(WHITE, 0.4), Size = 1.4, Speed = 1.5, Props = { SpreadAngle = Vector2.new(180, 180) } })
	Vfx.Emit("Bubbles", a, 14, { Color = color:Lerp(WHITE, 0.4), Scale = 1.6, Spread = 180 })
	task.delay(seconds, function()
		TweenService:Create(s, TweenInfo.new(0.3), { Transparency = 1, Size = Vector3.one * radius * 2.2 }):Play()
		Vfx.Reap(s, 0.35)
		for _, e in a:GetChildren() do
			Vfx.StopLoop(e)
		end
		Vfx.Reap(a, 1.6)
		Vfx.Splash(position, 1.2, color)
	end)
end

function CombatFx.Item(kind: string, position: Vector3, data)
	data = data or {}
	if WeaponFx.Item(kind, position, data) then
		return
	end
	if kind == "Grapple" then
		local who = data.Player
		if typeof(who) == "Instance" and who ~= Players.LocalPlayer and who:IsA("Player") and who.Character and typeof(data.To) == "Vector3" then
			CombatFx.Grapple(who.Character, data.To, data.Pull or 1)
		end
	elseif kind == "Zap" and type(data.To) == "table" then
		-- crackling lightning from the shock rod's orb to everything it hits
		Vfx.Emit("Orb", position, 2, { Color = Color3.fromRGB(150, 225, 255), Scale = 1.3 })
		for _, to in data.To do
			if typeof(to) == "Vector3" then
				Vfx.Lightning(position, to, Color3.fromRGB(150, 225, 255), 1, 0.3)
				Vfx.Hit(to, { Kind = "Energy", Color = Color3.fromRGB(150, 225, 255), Scale = 1.1 })
			end
		end
		Vfx.Light(position, Color3.fromRGB(150, 220, 255), 5, 24, 0.3)
	elseif kind == "Thrown" then
		thrown(position, data)
	elseif kind == "Healed" then
		healed(position, data)
	elseif kind == "ScanPulse" then
		local r = data.Radius or 40
		local green = Color3.fromRGB(60, 255, 140)
		local a = Vfx.AttachAt(Vfx.Axis(position - Vector3.new(0, 2.5, 0), Vector3.yAxis))
		Vfx.Emit("Shockwave", a, 1, { Color = green, Scale = r / 10, Lifetime = NumberRange.new(1.2), Props = { Texture = T.RingThin } })
		Vfx.Emit("Shockwave", a, 1, { Color = green:Lerp(WHITE, 0.3), Scale = r / 14, Lifetime = NumberRange.new(0.9), Props = { Texture = T.RingThin } })
		Vfx.Emit("Glow", position, 1, { Color = green, Scale = 1.2 })
		Vfx.Reap(a, 1.6)
	elseif kind == "SlowBubble" then
		slowBubble(position, data.Radius or 10, data.Time or 3)
	elseif kind == "Burst" then
		Vfx.Explosion(position, { Radius = (data.Radius or 6) * 1.2 })
	elseif kind == "TimeBlast" then
		-- v139 Fracture Cannon: a burst of broken time (cyan, no fire)
		Vfx.Burst(position, { Color = Color3.fromRGB(70, 235, 255), Radius = data.Radius or 10, Ring = true })
	elseif kind == "Echo" then
		-- v139 Echo Blade: the echo of a slash hits again
		Vfx.Burst(position, { Color = Color3.fromRGB(120, 240, 255), Radius = 3, Glints = false, Ring = false })
	elseif kind == "SonicCone" then
		local dir = (data.Direction or Vector3.new(0, 0, -1)).Unit
		local range = data.Range or 30
		local cone = math.tan(math.rad((data.Angle or 40) / 2)) * range
		local color = Color3.fromRGB(80, 220, 255)
		for i = 0, 3 do
			task.delay(i * 0.05, function()
				Vfx.Emit("Shockwave", Vfx.Axis(position + dir * 1.5, dir), 1, {
					Color = color,
					Lifetime = NumberRange.new(0.35),
					Props = { Speed = NumberRange.new(range / 0.35), Size = Vfx.NS(0, 1, 1, cone * 2), Transparency = Vfx.NS(0, 0.1, 0.7, 0.4, 1, 1) },
				})
			end)
		end
		Vfx.Emit("Wisps", Vfx.Axis(position + dir * 2, dir), 6, { Color = color:Lerp(WHITE, 0.4), Scale = 1.2, Spread = data.Angle or 40, Speed = range / 4 })
	elseif kind == "Flash" then
		local r = data.Radius or 20
		local a = Vfx.AttachAt(position + Vector3.new(0, 0.8, 0))
		Vfx.Emit("Flash", a, 1, { Color = WHITE, Scale = r / 4, Lifetime = NumberRange.new(0.3) })
		Vfx.Emit("Impact", a, 1, { Color = Color3.fromRGB(255, 250, 230), Scale = r / 6 })
		Vfx.Emit("Glow", a, 1, { Color = Color3.fromRGB(255, 250, 220), Scale = r / 3, Lifetime = NumberRange.new(0.6) })
		Vfx.Emit("AirRing", a, 1, { Color = WHITE, Scale = r / 4 })
		Vfx.Emit("Sparks", a, 16, { Color = Vfx.Hot(Color3.fromRGB(255, 240, 200)), Scale = 1.2, Spread = 180 })
		Vfx.Emit("Smoke", a, 4, { Color = Color3.fromRGB(220, 220, 215), Scale = 1.2, Spread = 70 })
		Vfx.Reap(a, 3)
		Vfx.Light(position, Color3.new(1, 1, 1), 12, 60, 0.6)
		local cam = workspace.CurrentCamera
		local dist = (cam.CFrame.Position - position).Magnitude
		if dist < r * 1.5 then
			local gui = Players.LocalPlayer.PlayerGui:FindFirstChild("PH_Notify")
			if gui then
				local white = Instance.new("Frame")
				white.BackgroundColor3 = Color3.new(1, 1, 1)
				white.Size = UDim2.fromScale(1, 1)
				white.BackgroundTransparency = 0.1
				white.Parent = gui
				TweenService:Create(white, TweenInfo.new(1.2), { BackgroundTransparency = 1 }):Play()
				Vfx.Reap(white, 1.3)
			end
		end
	elseif kind == "Smoke" then
		Vfx.Smoke(position + Vector3.new(0, 1, 0), data.Radius or 10, data.Duration or 8)
	elseif kind == "TarSplat" then
		-- a glossy black splash + flying blobs + a sticky puddle
		local tar = Color3.fromRGB(22, 18, 18)
		local a = Vfx.AttachAt(position + Vector3.new(0, 0.3, 0))
		Vfx.Emit("SplashCrown", a, 2, { Color = tar, Scale = 2, Props = { LightInfluence = 1 } })
		Vfx.Emit("Droplets", a, 14, { Color = tar, Scale = 1.6, Spread = 60, Props = { LightInfluence = 1 } })
		Vfx.Emit("Smoke", a, 3, { Color = Color3.fromRGB(60, 55, 50), Scale = 0.9, Spread = 60 })
		Vfx.Reap(a, 3)
		local gp, gn = Vfx.Ground(position, 6)
		if gp then
			local r = data.Radius or 5
			Vfx.Decal(gp, gn, { Texture = T.Scorch, Size = r * 2.2, Color = Color3.fromRGB(10, 8, 8), Life = data.Duration or 8, FadeAt = 0.8, Grow = 0.25 })
			Vfx.Decal(gp, gn, { Texture = T.Splash, Size = r * 1.5, Color = Color3.fromRGB(70, 60, 60), Alpha = 0.6, Life = data.Duration or 8, FadeAt = 0.8, Grow = 0.25 })
		end
	elseif kind == "Call" then
		-- the dino lure: a warm pulse that dinos can "smell"
		local gold = Color3.fromRGB(255, 200, 80)
		Vfx.Burst(position, { Color = gold, Radius = 5, Ground = true })
		Vfx.Emit("Wisps", position, 6, { Color = gold, Scale = 1.2 })
	elseif kind == "SnareTrip" then
		Vfx.Burst(position, { Color = Color3.fromRGB(255, 200, 80), Radius = 4, Glints = false })
		Vfx.Dust(position, Color3.fromRGB(170, 150, 120), 1, 5)
		Vfx.Emit("Leaves", position, 6, { Color = Color3.fromRGB(110, 150, 70), Scale = 0.9 })
	elseif kind == "Patch" then
		-- ground patches (magma shots, tar): data.Tar / Radius / Duration / Color
		local r = data.Radius or 4
		local dur = data.Duration or 4
		if data.Tar then
			-- the puddle decal comes with "TarSplat"; here the tar just keeps bubbling
			if Vfx.Lod(position) > 0 then
				for i = 1, 3 do
					local ang = i / 3 * math.pi * 2 + math.random()
					local p = position + Vector3.new(math.cos(ang), 0, math.sin(ang)) * r * (if i == 1 then 0 else 0.5)
					local gp = Vfx.Ground(p + Vector3.new(0, 2, 0), 6) or p
					local a = Vfx.AttachAt(gp + Vector3.new(0, 0.2, 0))
					local bubbles = Vfx.Loop("Bubbles", a, 1.5, { Color = Color3.fromRGB(40, 34, 32), Scale = 0.8, Spread = 70, Props = { LightInfluence = 1, Speed = NumberRange.new(0.4, 1.2), Acceleration = Vector3.zero, Lifetime = NumberRange.new(0.5, 0.9) } })
					task.delay(dur, function()
						Vfx.StopLoop(bubbles)
						Vfx.Reap(a, 2.5)
					end)
				end
			end
		else
			Vfx.FireArea(position, r, dur, data.Color)
		end
	elseif kind == "Encased" then
		Vfx.Shatter(position, { Color = Color3.fromRGB(255, 160, 40), Scale = math.clamp((data.Size or 6) / 6, 0.8, 3) })
	elseif kind == "AshCloud" then
		-- smouldering ash: thick grey-brown smoke with embers drifting through it and a warm glow
		local r = data.Radius or 14
		local d = data.Duration or 8
		local a = Vfx.Smoke(position + Vector3.new(0, 2, 0), r, d, Color3.fromRGB(86, 83, 82))
		if a then
			local ember = Color3.fromRGB(255, 120, 40)
			local em = Vfx.Loop("Embers", a, 12, { Color = Vfx.Hot(ember), Scale = math.clamp(r / 8, 1, 3), Spread = 180 })
			local light = Instance.new("PointLight")
			light.Color = ember
			light.Range = math.min(r * 1.6, 40)
			light.Brightness = 1.2
			light.Shadows = false
			light.Parent = a
			Vfx.Animate(d, function(k)
				light.Brightness = (1 + math.noise(k * d * 3, 0.3) * 0.8) * (1 - math.max(0, k - 0.85) / 0.15)
			end)
			task.delay(d, function()
				Vfx.StopLoop(em)
				light:Destroy()
			end)
		end
		local gp, gn = Vfx.Ground(position + Vector3.new(0, 2, 0), 6)
		if gp then
			Vfx.Decal(gp, gn, { Texture = T.Scorch, Size = r * 1.6, Color = Color3.fromRGB(30, 26, 24), Life = d + 2, FadeAt = 0.8, Grow = 0.3 })
		end
	elseif kind == "DropLanded" then
		-- supply crate slamming down: dust ring, debris, a ground crack and a little shake
		local dust = Color3.fromRGB(190, 170, 140)
		Vfx.Stomp(position + Vector3.new(0, 1, 0), { Radius = 20, Shake = 0.3 })
		Vfx.Dust(position + Vector3.new(0, 1, 0), dust, 2, 8)
		for i = 1, 6 do
			local a = i / 6 * math.pi * 2
			Vfx.Dust(position + Vector3.new(math.cos(a) * 5, 1, math.sin(a) * 5), dust, 1.4, 2)
		end
	elseif kind == "VentHiss" and data.Soda then
		-- Candy Land soda vent warning: fizzing pink bubbles sputter out of the hole
		if Vfx.Lod(position) <= 0 then
			return
		end
		local fizz = Color3.fromRGB(255, 214, 228)
		local a = Vfx.AttachAt(position)
		local jet = Vfx.Loop("Wisps", a, 22, { Color = fizz, Scale = 0.7, Speed = 2.4, Spread = 14, Props = { LightEmission = 0.4, LightInfluence = 0.4 } })
		task.delay(data.Duration or 1.2, function()
			Vfx.StopLoop(jet)
			Vfx.Reap(a, 3)
		end)
	elseif kind == "Eruption" and data.Soda then
		-- Candy Land soda geyser burst: a tall pink-and-white foam spray and a sugary splash ring
		local r = data.Radius or 14
		local pink = Color3.fromRGB(255, 160, 196)
		local a = Vfx.AttachAt(position)
		Vfx.Emit("Smoke", a, 16, { Color = Color3.fromRGB(255, 240, 246), Scale = 1.6, Speed = 4.2, Spread = 10 })
		Vfx.Emit("Wisps", a, 26, { Color = pink, Scale = 1.2, Speed = 3.6, Spread = 22, Props = { LightEmission = 0.3 } })
		Vfx.Emit("Sparks", a, 18, { Color = Color3.fromRGB(255, 250, 252), Scale = 1.0, Spread = 30 })
		Vfx.Emit("DustRing", Vfx.Axis(position, Vector3.yAxis), 1, { Color = pink, Scale = r / 8 })
		Vfx.Shockwave(position + Vector3.new(0, 0.4, 0), Vector3.yAxis, r, pink, 0.45)
		Vfx.Light(position + Vector3.new(0, 6, 0), pink, 4, 36, 1.2)
		Vfx.Reap(a, 6)
	elseif kind == "VentHiss" then
		-- methane warning: a sickly green gas jet sputtering out of the vent
		if Vfx.Lod(position) <= 0 then
			return
		end
		local gas = Color3.fromRGB(150, 175, 110)
		local a = Vfx.AttachAt(position)
		local dur = data.Duration or 1.2
		local jet = Vfx.Loop("SmokeLoop", a, 18, { Color = gas, Scale = 0.9, Speed = 2.2, Spread = 12, Props = { LightInfluence = 0.6 } })
		local sputter = Vfx.Loop("Wisps", a, 8, { Color = gas:Lerp(WHITE, 0.3), Scale = 0.8, Speed = 1.6, Spread = 25, Props = { LightEmission = 0.3, LightInfluence = 0.5 } })
		Vfx.Emit("DustRing", Vfx.Axis(position, Vector3.yAxis), 1, { Color = Color3.fromRGB(120, 110, 95), Scale = 0.6 })
		task.delay(dur, function()
			Vfx.StopLoop(jet)
			Vfx.StopLoop(sputter)
			Vfx.Reap(a, 3)
		end)
	elseif kind == "Eruption" then
		-- methane vent blast: a roaring flame jet, a ground shockwave, embers and a black smoke column
		local r = data.Radius or 14
		local orange = Color3.fromRGB(255, 140, 40)
		Vfx.FireJet(position, { Scale = 1.2, Duration = 0.8 })
		local a = Vfx.AttachAt(position)
		Vfx.Emit("Embers", a, 34, { Scale = 1.5, Speed = 2.6, Spread = 28 })
		Vfx.Emit("Sparks", a, 20, { Color = Vfx.Hot(orange), Scale = 1.4, Spread = 32 })
		task.delay(0.15, function()
			Vfx.Emit("Smoke", a, 12, { Color = Color3.fromRGB(46, 42, 40), Scale = 2.2, Speed = 2.6, Spread = 18 })
		end)
		Vfx.Emit("DustRing", Vfx.Axis(position, Vector3.yAxis), 1, { Color = Color3.fromRGB(110, 95, 80), Scale = r / 8 })
		Vfx.Shockwave(position + Vector3.new(0, 0.4, 0), Vector3.yAxis, r, orange, 0.45)
		Vfx.Light(position + Vector3.new(0, 6, 0), orange, 7, 44, 1.6)
		Vfx.Reap(a, 6)
		local gp, gn = Vfx.Ground(position + Vector3.new(0, 2, 0), 6)
		if gp then
			Vfx.Decal(gp, gn, { Texture = T.Scorch, Size = r * 0.9, Color = Color3.fromRGB(22, 14, 10), Life = 6, FadeAt = 0.6, Grow = 0.2 })
			Vfx.Decal(gp, gn, { Texture = T.Crack, Size = r * 0.6, Color = orange, Glow = true, Brightness = 2, Life = 2.2, FadeAt = 0.3 })
		end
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
		local first = ends[1]
		if typeof(first) == "Vector3" then
			CombatFx.MuzzleFlash(muzzle, nil, first - muzzle, weaponId)
		elseif WeaponFx.Has(weaponId) and character then
			-- v143 cone weapons (flamethrower, conch): no end points, blow it the way they face
			local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp then
				CombatFx.MuzzleFlash(muzzle, nil, hrp.CFrame.LookVector, weaponId)
			end
		end
		for _, to in ends do
			CombatFx.Tracer(muzzle, to, weaponId)
		end
		require(script.Parent.SfxController).Gunshot(weaponId, muzzle, character)
	end)
	Net.Get("ProjectileFx").OnClientEvent:Connect(function(weaponId, origin, velocity, gravity, lifetime, shooter, opts)
		CombatFx.Projectile(weaponId, origin, velocity, gravity, lifetime, opts)
		if typeof(origin) == "Vector3" and typeof(velocity) == "Vector3" and shooter ~= Players.LocalPlayer then
			CombatFx.MuzzleFlash(origin, PROJECTILE_LOOKS[weaponId] and PROJECTILE_LOOKS[weaponId].Trail, velocity, weaponId)
		end
		-- the shooter already heard it locally
		if typeof(origin) == "Vector3" and shooter ~= game:GetService("Players").LocalPlayer then
			require(script.Parent.SfxController).Gunshot(weaponId, origin, shooter and shooter.Character)
		end
	end)
	Net.Get("ItemFx").OnClientEvent:Connect(function(kind, position, data)
		if typeof(position) ~= "Vector3" then
			return
		end
		local ok, err = pcall(CombatFx.Item, kind, position, data)
		if not ok then
			warn("[CombatFx]", kind, err)
		end
	end)
end

return CombatFx
