-- DeployModels (v92, blocky cartoon restyle v128): the deployed Auto-Turret and Shock Rod (FencePost).
--
-- Every model has an anchored "Root" part at ground level; all other parts are welded to it, so
-- moving Root moves the whole model (used for the rise-out-of-the-ground deploy).
-- The turret's head is a second anchored assembly ("HeadRoot") that the server turns to aim;
-- it carries Muzzle attachments "MuzzleL" / "MuzzleR".
-- The shock rod has an "Orb" part (top) with an "ArcTop" attachment where zaps start.
-- Look: chunky boxes in flat cartoon colours, studs on the base plates, glowing bits in Neon, and the
-- model is tagged for the black cartoon outline (BlockKit.Ink).

local BlockKit = require(script.Parent.BlockKit)

local DeployModels = {}

local OLIVE = Color3.fromRGB(108, 138, 84)
local OLIVED = Color3.fromRGB(78, 100, 62)
local INK = Color3.fromRGB(28, 28, 36)
local DARK = Color3.fromRGB(58, 62, 76)
local STEEL = Color3.fromRGB(178, 186, 200)
local ORANGE = Color3.fromRGB(255, 138, 36)
local YELLOW = Color3.fromRGB(255, 204, 54)
local COPPER = Color3.fromRGB(214, 124, 66)
local CERAMIC = Color3.fromRGB(240, 234, 218)
local PLATE = Color3.fromRGB(150, 156, 166)

local function makePart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Anchored = false
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = size.Magnitude > 1.6 -- v129: small details cast no shadow (cheaper on phones)
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- a square bar from a to b
local function bar(parent: Instance, name: string, a: Vector3, b: Vector3, w: number, color: Color3, mat: Enum.Material?): BasePart
	return makePart(parent, name, Vector3.new(w, w, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, mat)
end

-- pixel-round bar along the cf's Z axis
local function round(parent: Instance, name: string, len: number, d: number, cf: CFrame, color: Color3, mat: Enum.Material?): BasePart
	return BlockKit.Drum(function(size, c2, col, m)
		return makePart(parent, name, size, c2, col, m)
	end, len, d, cf, color, mat)
end

local function studTop(p: BasePart)
	p.TopSurface = Enum.SurfaceType.Studs
end

local function weldAll(model: Instance, root: BasePart, except: { [BasePart]: boolean }?)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p ~= root and not (except and except[p]) and not p:FindFirstChild("RootWeld") then
			local w = Instance.new("WeldConstraint")
			w.Name = "RootWeld"
			w.Part0 = root
			w.Part1 = p
			w.Parent = p
		end
	end
end

-- Auto-Turret --------------------------------------------------------------------------------------

function DeployModels.Turret(at: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "AutoTurret"
	local root = makePart(model, "Root", Vector3.new(3.2, 0.3, 3.2), at * CFrame.new(0, 0.15, 0), PLATE)
	studTop(root)
	root.Anchored = true
	root.CanCollide = true
	model.PrimaryPart = root
	local o = at
	-- hazard corners on the plate
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			makePart(model, "Hazard", Vector3.new(0.6, 0.32, 0.6), o * CFrame.new(x * 1.3, 0.16, z * 1.3), YELLOW)
			makePart(model, "HazardBar", Vector3.new(0.84, 0.33, 0.14), o * CFrame.new(x * 1.3, 0.16, z * 1.3) * CFrame.Angles(0, math.rad(45 * x * z), 0), INK)
		end
	end
	-- three chunky legs + feet
	for k = 0, 2 do
		local a = k * math.rad(120)
		local foot = (o * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.42, -1.25)).Position
		makePart(model, "Foot", Vector3.new(0.6, 0.24, 0.6), CFrame.new(foot) * CFrame.Angles(0, a, 0), DARK)
		bar(model, "Leg", foot + Vector3.new(0, 0.1, 0), (o * CFrame.new(0, 1.9, 0)).Position, 0.28, OLIVE)
	end
	-- centre column, hub with an orange ring
	makePart(model, "Column", Vector3.new(0.56, 2.2, 0.56), o * CFrame.new(0, 1.4, 0), DARK)
	round(model, "Hub", 0.5, 1.2, o * CFrame.new(0, 2.3, 0) * CFrame.Angles(math.rad(90), 0, 0), OLIVE)
	round(model, "HubRing", 0.14, 1.3, o * CFrame.new(0, 2.56, 0) * CFrame.Angles(math.rad(90), 0, 0), ORANGE)
	-- ammo crate with a belt feeding up
	local can = makePart(model, "AmmoCan", Vector3.new(0.8, 0.75, 1.1), o * CFrame.new(1.0, 0.68, 0.45), OLIVED)
	makePart(model, "AmmoLid", Vector3.new(0.84, 0.12, 1.14), can.CFrame * CFrame.new(0, 0.42, 0), DARK)
	makePart(model, "AmmoStripe", Vector3.new(0.82, 0.16, 0.2), can.CFrame * CFrame.new(0, 0.1, -0.5), YELLOW)
	for i = 0, 4 do
		makePart(model, "Round", Vector3.new(0.13, 0.32, 0.13), o * CFrame.new(0.74 - i * 0.12, 1.3 + i * 0.16, 0.45) * CFrame.Angles(0, 0, math.rad(40)), Color3.fromRGB(232, 186, 80))
	end
	-- battery with a status light
	makePart(model, "Battery", Vector3.new(0.9, 0.6, 0.7), o * CFrame.new(-1.0, 0.6, 0.5), DARK)
	local status = makePart(model, "Status", Vector3.new(0.2, 0.2, 0.06), o * CFrame.new(-1.0, 0.68, 0.13), Color3.fromRGB(80, 255, 120), Enum.Material.Neon)
	status.CastShadow = false
	weldAll(model, root)

	-- head (separate anchored assembly that turns)
	local head = Instance.new("Model")
	head.Name = "Head"
	head.Parent = model
	local hroot = makePart(head, "HeadRoot", Vector3.new(0.9, 0.3, 0.9), o * CFrame.new(0, 2.78, 0), DARK)
	hroot.Anchored = true
	head.PrimaryPart = hroot
	local h = hroot.CFrame
	local housing = makePart(head, "Housing", Vector3.new(1.5, 1.0, 1.7), h * CFrame.new(0, 0.6, 0.1), OLIVE)
	studTop(housing)
	makePart(head, "HousingStripe", Vector3.new(1.54, 0.2, 1.74), h * CFrame.new(0, 0.34, 0.1), ORANGE)
	makePart(head, "BackPack", Vector3.new(1.1, 0.7, 0.4), h * CFrame.new(0, 0.6, 1.1), OLIVED)
	-- armour shield with a visor slot holding the big sensor eye
	makePart(head, "Shield", Vector3.new(1.7, 1.2, 0.2), h * CFrame.new(0, 0.62, -0.84), OLIVED)
	makePart(head, "Visor", Vector3.new(1.0, 0.34, 0.08), h * CFrame.new(0, 0.86, -0.96), INK)
	local eye = makePart(head, "Eye", Vector3.new(0.42, 0.24, 0.1), h * CFrame.new(0, 0.86, -0.99), Color3.fromRGB(255, 50, 40), Enum.Material.Neon)
	eye.CastShadow = false
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 60, 40)
	light.Range = 8
	light.Brightness = 1.2
	light.Parent = eye
	for _, x in { -0.7, 0.7 } do
		makePart(head, "Warn", Vector3.new(0.24, 0.3, 0.22), h * CFrame.new(x, 1.16, -0.84), YELLOW)
	end
	-- twin square barrels with cooling fins and chunky muzzles
	for _, x in { -0.3, 0.3 } do
		makePart(head, "Barrel", Vector3.new(0.2, 0.2, 2.0), h * CFrame.new(x, 0.42, -1.8), INK)
		for i = 0, 2 do
			makePart(head, "Fin", Vector3.new(0.36, 0.36, 0.08), h * CFrame.new(x, 0.42, -1.2 - i * 0.24), DARK)
		end
		makePart(head, "Brake", Vector3.new(0.34, 0.34, 0.3), h * CFrame.new(x, 0.42, -2.75), STEEL)
		makePart(head, "Bore", Vector3.new(0.14, 0.14, 0.04), h * CFrame.new(x, 0.42, -2.91), INK)
	end
	-- antenna with a glowing tip
	makePart(head, "Antenna", Vector3.new(0.07, 1.0, 0.07), h * CFrame.new(0.55, 1.6, 0.7), INK)
	local tip = makePart(head, "AntennaTip", Vector3.new(0.18, 0.18, 0.18), h * CFrame.new(0.55, 2.12, 0.7), ORANGE, Enum.Material.Neon)
	tip.CastShadow = false
	for _, x in { -0.3, 0.3 } do
		local m = Instance.new("Attachment")
		m.Name = if x < 0 then "MuzzleL" else "MuzzleR"
		m.Position = Vector3.new(x, 0.42, -2.95)
		m.Parent = hroot
	end
	weldAll(head, hroot)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanQuery = false
		end
	end
	root.CanQuery = true -- so it blocks walking / can be seen by raycasts at its base only
	BlockKit.Ink(model)
	return model
end

-- Shock Rod (FencePost) ------------------------------------------------------------------------------

function DeployModels.ShockRod(at: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "ShockRod"
	local root = makePart(model, "Root", Vector3.new(2.2, 0.3, 2.2), at * CFrame.new(0, 0.15, 0), PLATE)
	studTop(root)
	root.Anchored = true
	root.CanCollide = true
	model.PrimaryPart = root
	local o = at
	-- bolts in the corners
	for _, x in { -0.85, 0.85 } do
		for _, z in { -0.85, 0.85 } do
			makePart(model, "Bolt", Vector3.new(0.22, 0.2, 0.22), o * CFrame.new(x, 0.38, z), STEEL)
		end
	end
	-- capacitor box with a hazard stripe and a status light
	local box = makePart(model, "Capacitor", Vector3.new(1.3, 0.9, 1.0), o * CFrame.new(0, 0.75, 0.2), OLIVE)
	studTop(box)
	makePart(model, "Hazard", Vector3.new(1.34, 0.22, 1.04), box.CFrame * CFrame.new(0, 0.2, 0), YELLOW)
	for i = 0, 2 do
		makePart(model, "HazardBar", Vector3.new(0.12, 0.23, 1.05), box.CFrame * CFrame.new(-0.4 + i * 0.4, 0.2, 0) * CFrame.Angles(0, 0, math.rad(35)), INK)
	end
	local led = makePart(model, "Status", Vector3.new(0.18, 0.18, 0.06), box.CFrame * CFrame.new(0.45, -0.2, -0.52), Color3.fromRGB(80, 224, 255), Enum.Material.Neon)
	led.CastShadow = false
	-- cable from the box up the pole
	bar(model, "Cable", (box.CFrame * CFrame.new(-0.4, 0.45, -0.3)).Position, (o * CFrame.new(-0.2, 2.4, 0)).Position, 0.1, INK)
	-- the pole
	makePart(model, "Pole", Vector3.new(0.32, 5.8, 0.32), o * CFrame.new(0, 3.15, 0), DARK)
	-- ceramic insulator stacks (stepped)
	for _, y in { 2.4, 3.6, 4.8 } do
		for i = 0, 2 do
			makePart(model, "Insulator", Vector3.new(0.78 - i * 0.14, 0.14, 0.78 - i * 0.14), o * CFrame.new(0, y + i * 0.16, 0), CERAMIC)
		end
	end
	-- copper coil near the top
	for i = 0, 6 do
		makePart(model, "Coil", Vector3.new(0.62, 0.08, 0.62), o * CFrame.new(0, 5.4 + i * 0.12, 0) * CFrame.Angles(0, math.rad(i * 12), 0), COPPER)
	end
	-- prongs + the glowing orb
	for k = 0, 3 do
		local a = k * math.rad(90)
		bar(model, "Prong", (o * CFrame.new(0, 6.1, 0)).Position, (o * CFrame.Angles(0, a, 0) * CFrame.new(0, 6.6, -0.55)).Position, 0.1, STEEL)
	end
	local orb = makePart(model, "Orb", Vector3.new(0.72, 0.72, 0.72), o * CFrame.new(0, 6.45, 0), Color3.fromRGB(110, 224, 255), Enum.Material.Neon)
	orb.CastShadow = false
	-- blocky glass cage round the orb (pixel ball)
	BlockKit.Knob(function(size, c2, col, m)
		local g = makePart(model, "OrbGlass", size, c2, col, m)
		g.Transparency = 0.65
		g.CastShadow = false
		return g
	end, 1.05, orb.CFrame, Color3.fromRGB(180, 240, 255), Enum.Material.Glass)
	local light = Instance.new("PointLight")
	light.Name = "Glow"
	light.Color = Color3.fromRGB(110, 220, 255)
	light.Range = 14
	light.Brightness = 1.5
	light.Parent = orb
	local arc = Instance.new("Attachment")
	arc.Name = "ArcTop"
	arc.Parent = orb
	-- crackling sparks around the orb
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "Sparks"
	sparks.Color = ColorSequence.new(Color3.fromRGB(235, 250, 255), Color3.fromRGB(150, 225, 255))
	sparks.LightEmission = 1
	sparks.Brightness = 3
	sparks.LightInfluence = 0
	sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	sparks.Texture = require(script.Parent.Parent.Config.VfxTextures).Spark
	sparks.Lifetime = NumberRange.new(0.12, 0.25)
	sparks.Rate = 14
	sparks.Speed = NumberRange.new(4, 8)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Parent = orb
	weldAll(model, root)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p ~= root then
			p.CanQuery = false
		end
	end
	BlockKit.Ink(model)
	return model
end

return DeployModels
