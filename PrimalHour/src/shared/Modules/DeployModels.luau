-- DeployModels (v92): the deployed Auto-Turret and Shock Rod (FencePost) as real models, using
-- the map's own textures (DiamondPlate, CorrodedMetal, the painted Metal panels, PH_GunMetal).
--
-- Every model has an anchored "Root" part at ground level; all other parts are welded to it, so
-- moving Root moves the whole model (used for the rise-out-of-the-ground deploy).
-- The turret's head is a second anchored assembly ("HeadRoot") that the server turns to aim;
-- it carries Muzzle attachments "MuzzleL" / "MuzzleR".
-- The shock rod has an "Orb" part (top) with an "ArcTop" attachment where zaps start.

local DeployModels = {}

local OLIVE = Color3.fromRGB(78, 86, 60)
local DARK = Color3.fromRGB(38, 40, 40)
local STEEL = Color3.fromRGB(150, 154, 160)
local ORANGE = Color3.fromRGB(255, 122, 26)
local YELLOW = Color3.fromRGB(240, 190, 40)
local COPPER = Color3.fromRGB(190, 110, 60)
local CERAMIC = Color3.fromRGB(235, 228, 210)

-- material keys: "Gun" -> SmoothPlastic + PH_GunMetal, others are Enum.Material names
local function makePart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: string?, shape: Enum.PartType?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	if mat == "Gun" or mat == nil then
		p.Material = Enum.Material.SmoothPlastic
		p.MaterialVariant = "PH_GunMetal"
	else
		p.Material = (Enum.Material :: any)[mat]
	end
	if shape then
		p.Shape = shape
	end
	p.Anchored = false
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- cylinder along an axis from a to b
local function rod(parent: Instance, name: string, a: Vector3, b: Vector3, diameter: number, color: Color3, mat: string?): BasePart
	local len = (b - a).Magnitude
	local p = makePart(parent, name, Vector3.new(len, diameter, diameter), CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0), color, mat, Enum.PartType.Cylinder)
	return p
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
	local root = makePart(model, "Root", Vector3.new(3.2, 0.25, 3.2), at * CFrame.new(0, 0.125, 0), Color3.fromRGB(120, 124, 120), "DiamondPlate")
	root.Anchored = true
	root.CanCollide = true
	model.PrimaryPart = root
	local o = at
	-- feet pads + tripod legs
	for k = 0, 2 do
		local a = k * math.rad(120)
		local foot = (o * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.2, -1.9)).Position
		makePart(model, "Foot", Vector3.new(0.7, 0.18, 0.7), CFrame.new(foot) * CFrame.Angles(0, a, 0), DARK, "Gun")
		rod(model, "Leg", foot + Vector3.new(0, 0.1, 0), (o * CFrame.new(0, 2.1, 0)).Position, 0.24, OLIVE, "Gun")
		-- knee brace
		local mid = foot:Lerp((o * CFrame.new(0, 2.1, 0)).Position, 0.45)
		rod(model, "Brace", mid, (o * CFrame.new(0, 0.9, 0)).Position, 0.12, DARK, "Gun")
	end
	-- centre column + hub
	makePart(model, "Column", Vector3.new(2.3, 0.5, 0.5), o * CFrame.new(0, 1.3, 0) * CFrame.Angles(0, 0, math.rad(90)), DARK, "Gun", Enum.PartType.Cylinder)
	makePart(model, "Hub", Vector3.new(0.5, 1.2, 1.2), o * CFrame.new(0, 2.25, 0) * CFrame.Angles(0, 0, math.rad(90)), OLIVE, "Metal", Enum.PartType.Cylinder)
	makePart(model, "HubRing", Vector3.new(0.12, 1.3, 1.3), o * CFrame.new(0, 2.52, 0) * CFrame.Angles(0, 0, math.rad(90)), ORANGE, "SmoothPlastic", Enum.PartType.Cylinder)
	-- ammo can on the side with a belt feeding up
	local can = makePart(model, "AmmoCan", Vector3.new(0.8, 0.75, 1.2), o * CFrame.new(1.05, 0.75, 0.35), OLIVE, "CorrodedMetal")
	makePart(model, "AmmoLid", Vector3.new(0.84, 0.1, 1.24), can.CFrame * CFrame.new(0, 0.42, 0), DARK, "Gun")
	makePart(model, "AmmoStripe", Vector3.new(0.82, 0.14, 0.2), can.CFrame * CFrame.new(0, 0.12, -0.55), YELLOW, "SmoothPlastic")
	for i = 0, 4 do
		makePart(model, "Round", Vector3.new(0.12, 0.34, 0.12), o * CFrame.new(0.75 - i * 0.12, 1.35 + i * 0.16, 0.35) * CFrame.Angles(0, 0, math.rad(40)), Color3.fromRGB(200, 160, 60), "SmoothPlastic")
	end
	-- battery pack with a status light
	makePart(model, "Battery", Vector3.new(0.9, 0.6, 0.7), o * CFrame.new(-1.0, 0.55, 0.5), DARK, "Gun")
	local status = makePart(model, "Status", Vector3.new(0.16, 0.16, 0.05), o * CFrame.new(-1.0, 0.65, 0.14), Color3.fromRGB(80, 255, 120), "Neon")
	status.CastShadow = false
	weldAll(model, root)

	-- head (separate anchored assembly that turns)
	local head = Instance.new("Model")
	head.Name = "Head"
	head.Parent = model
	local hroot = makePart(head, "HeadRoot", Vector3.new(0.9, 0.3, 0.9), o * CFrame.new(0, 2.75, 0), DARK, "Gun")
	hroot.Anchored = true
	head.PrimaryPart = hroot
	local h = hroot.CFrame
	makePart(head, "Housing", Vector3.new(1.4, 0.95, 1.7), h * CFrame.new(0, 0.55, 0.1), OLIVE, "Metal")
	makePart(head, "HousingTop", Vector3.new(1.2, 0.18, 1.4), h * CFrame.new(0, 1.1, 0.15), DARK, "Gun")
	-- armour shield with a slit
	makePart(head, "ShieldL", Vector3.new(0.75, 1.3, 0.12), h * CFrame.new(-0.55, 0.6, -0.85) * CFrame.Angles(0, math.rad(-12), 0), OLIVE, "DiamondPlate")
	makePart(head, "ShieldR", Vector3.new(0.75, 1.3, 0.12), h * CFrame.new(0.55, 0.6, -0.85) * CFrame.Angles(0, math.rad(12), 0), OLIVE, "DiamondPlate")
	makePart(head, "WarnL", Vector3.new(0.7, 0.12, 0.13), h * CFrame.new(-0.55, 1.15, -0.86) * CFrame.Angles(0, math.rad(-12), 0), ORANGE, "SmoothPlastic")
	makePart(head, "WarnR", Vector3.new(0.7, 0.12, 0.13), h * CFrame.new(0.55, 1.15, -0.86) * CFrame.Angles(0, math.rad(12), 0), ORANGE, "SmoothPlastic")
	-- twin barrels with cooling jackets
	for _, x in { -0.22, 0.22 } do
		makePart(head, "Barrel", Vector3.new(2.2, 0.16, 0.16), h * CFrame.new(x, 0.55, -1.7) * CFrame.Angles(0, math.rad(90), 0), DARK, "Gun", Enum.PartType.Cylinder)
		makePart(head, "Jacket", Vector3.new(1.1, 0.3, 0.3), h * CFrame.new(x, 0.55, -1.25) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(70, 72, 74), "Gun", Enum.PartType.Cylinder)
		for i = 0, 3 do
			makePart(head, "Vent", Vector3.new(0.06, 0.34, 0.34), h * CFrame.new(x, 0.55, -0.85 - i * 0.25) * CFrame.Angles(0, math.rad(90), 0), DARK, "Gun", Enum.PartType.Cylinder)
		end
		makePart(head, "Brake", Vector3.new(0.25, 0.24, 0.24), h * CFrame.new(x, 0.55, -2.75) * CFrame.Angles(0, math.rad(90), 0), STEEL, "Gun", Enum.PartType.Cylinder)
	end
	-- sensor eye + antenna
	local eye = makePart(head, "Eye", Vector3.new(0.34, 0.34, 0.34), h * CFrame.new(0, 1.05, -0.7), Color3.fromRGB(255, 50, 40), "Neon", Enum.PartType.Ball)
	eye.CastShadow = false
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 60, 40)
	light.Range = 8
	light.Brightness = 1.2
	light.Parent = eye
	makePart(head, "EyeHood", Vector3.new(0.5, 0.12, 0.45), h * CFrame.new(0, 1.24, -0.68), DARK, "Gun")
	rod(head, "Antenna", (h * CFrame.new(0.5, 1.15, 0.6)).Position, (h * CFrame.new(0.55, 2.2, 0.7)).Position, 0.05, DARK, "Gun")
	local tip = makePart(head, "AntennaTip", Vector3.new(0.14, 0.14, 0.14), h * CFrame.new(0.55, 2.22, 0.7), ORANGE, "Neon", Enum.PartType.Ball)
	tip.CastShadow = false
	for _, x in { -0.22, 0.22 } do
		local m = Instance.new("Attachment")
		m.Name = if x < 0 then "MuzzleL" else "MuzzleR"
		m.Position = Vector3.new(x, 0.55, -2.9)
		m.Parent = hroot
	end
	weldAll(head, hroot)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanQuery = false
		end
	end
	root.CanQuery = true -- so it blocks walking / can be seen by raycasts at its base only
	return model
end

-- Shock Rod (FencePost) ------------------------------------------------------------------------------

function DeployModels.ShockRod(at: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "ShockRod"
	local root = makePart(model, "Root", Vector3.new(2.2, 0.25, 2.2), at * CFrame.new(0, 0.125, 0), Color3.fromRGB(120, 124, 120), "DiamondPlate")
	root.Anchored = true
	root.CanCollide = true
	model.PrimaryPart = root
	local o = at
	-- bolts in the corners
	for _, x in { -0.85, 0.85 } do
		for _, z in { -0.85, 0.85 } do
			makePart(model, "Bolt", Vector3.new(0.16, 0.2, 0.16), o * CFrame.new(x, 0.3, z), STEEL, "Gun", Enum.PartType.Cylinder).CFrame = o * CFrame.new(x, 0.3, z) * CFrame.Angles(0, 0, math.rad(90))
		end
	end
	-- capacitor box with a hazard stripe and a status light
	local box = makePart(model, "Capacitor", Vector3.new(1.3, 0.9, 1.0), o * CFrame.new(0, 0.7, 0.2), OLIVE, "CorrodedMetal")
	makePart(model, "Hazard", Vector3.new(1.32, 0.2, 1.02), box.CFrame * CFrame.new(0, 0.2, 0), YELLOW, "SmoothPlastic")
	for i = 0, 2 do
		makePart(model, "HazardBar", Vector3.new(0.12, 0.21, 1.03), box.CFrame * CFrame.new(-0.4 + i * 0.4, 0.2, 0) * CFrame.Angles(0, 0, math.rad(35)), DARK, "SmoothPlastic")
	end
	local led = makePart(model, "Status", Vector3.new(0.14, 0.14, 0.05), box.CFrame * CFrame.new(0.45, -0.2, -0.52), Color3.fromRGB(80, 220, 255), "Neon")
	led.CastShadow = false
	-- cables from the box up the pole
	rod(model, "Cable", (box.CFrame * CFrame.new(-0.4, 0.45, -0.3)).Position, (o * CFrame.new(-0.18, 2.4, 0)).Position, 0.08, DARK, "Rubber")
	-- the pole
	rod(model, "Pole", (o * CFrame.new(0, 0.25, 0)).Position, (o * CFrame.new(0, 6.0, 0)).Position, 0.3, Color3.fromRGB(70, 72, 76), "Gun")
	-- ceramic insulator stacks
	for _, y in { 2.4, 3.6, 4.8 } do
		for i = 0, 2 do
			makePart(model, "Insulator", Vector3.new(0.12, 0.75 - i * 0.12, 0.75 - i * 0.12), o * CFrame.new(0, y + i * 0.16, 0) * CFrame.Angles(0, 0, math.rad(90)), CERAMIC, "SmoothPlastic", Enum.PartType.Cylinder)
		end
	end
	-- copper coil near the top
	for i = 0, 6 do
		makePart(model, "Coil", Vector3.new(0.1, 0.62, 0.62), o * CFrame.new(0, 5.4 + i * 0.12, 0) * CFrame.Angles(0, 0, math.rad(90)), COPPER, "Metal", Enum.PartType.Cylinder)
	end
	-- prongs + the glowing orb
	for k = 0, 3 do
		local a = k * math.rad(90)
		rod(model, "Prong", (o * CFrame.new(0, 6.1, 0)).Position, (o * CFrame.Angles(0, a, 0) * CFrame.new(0, 6.6, -0.55)).Position, 0.08, STEEL, "Gun")
	end
	local orb = makePart(model, "Orb", Vector3.new(0.75, 0.75, 0.75), o * CFrame.new(0, 6.45, 0), Color3.fromRGB(110, 220, 255), "Neon", Enum.PartType.Ball)
	orb.CastShadow = false
	local glass = makePart(model, "OrbGlass", Vector3.new(1.05, 1.05, 1.05), orb.CFrame, Color3.fromRGB(180, 240, 255), "Glass", Enum.PartType.Ball)
	glass.Transparency = 0.6
	glass.CastShadow = false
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
	return model
end

return DeployModels
