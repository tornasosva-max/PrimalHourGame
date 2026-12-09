-- VehicleBuilder: part-built vehicles. Model forward is -Z, chassis center at the origin.
--  * "Chassis" (PrimaryPart) is the invisible physics body. Its bottom sits above the ground; the
--    client's raycast suspension holds the chassis center at attribute GroundOffset above the
--    ground, which is exactly where the tires touch (no floating).
--  * Wheels hang on Motor6Ds named "WheelFL/FR/RL/RR/..." so the client can spin them and steer
--    the front pair. Wheel parts are named "Tire".
--  * Seats: VehicleSeat "DriverSeat", Seats "Passenger1.." / "GunnerSeat".
--  * Parts with attribute Paint = true take the paint colour; "Stripe" parts take the stripe style.
-- v128 blocky cartoon restyle: flat colours (no metal/rubber textures), studs on painted tops and
-- floors, every round part is "pixel round" (BlockKit), square lamps, chunky blocky wheels that
-- still spin, and the model is tagged for the black cartoon outline (BlockKit.Ink).

local Vehicles = require(script.Parent.Parent.Config.Vehicles)
local BlockKit = require(script.Parent.BlockKit)

local VehicleBuilder = {}

local DARK = Color3.fromRGB(58, 62, 76)
local INK = Color3.fromRGB(28, 28, 36)
local TIRE = Color3.fromRGB(40, 40, 50)
local METAL = Color3.fromRGB(150, 156, 170)
local CHROME = Color3.fromRGB(206, 212, 222)
local GLASS = Color3.fromRGB(170, 222, 255)
local SEAT = Color3.fromRGB(126, 78, 50)
local HEAD = Color3.fromRGB(255, 246, 210)
local TAIL = Color3.fromRGB(255, 64, 54)
local AMBERL = Color3.fromRGB(255, 172, 40)
local WOODC = Color3.fromRGB(176, 120, 72)
local OLIVEC = Color3.fromRGB(96, 124, 74)

local SMOOTH = Enum.Material.SmoothPlastic

type Ctx = { Model: Model, Chassis: BasePart }

local function make(ctx: Ctx, class: string, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, extra: { [string]: any }?): BasePart
	local p = Instance.new(class) :: BasePart
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = if material == Enum.Material.Neon or material == Enum.Material.Glass then material else SMOOTH
	p.Anchored = false
	p.CanCollide = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = size.Magnitude > 2.5 -- v129: small details cast no shadow (cheaper on phones)
	p.TopSurface = if material == Enum.Material.DiamondPlate or material == Enum.Material.WoodPlanks then Enum.SurfaceType.Studs else Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if extra then
		for k, v in extra do
			(p :: any)[k] = v
		end
	end
	p.Parent = ctx.Model
	local w = Instance.new("WeldConstraint")
	w.Part0 = ctx.Chassis
	w.Part1 = p
	w.Parent = p
	return p
end

local function box(ctx, name, size, cf, color, material, extra)
	return make(ctx, "Part", name, size, cf, color, material, extra)
end

local function wedge(ctx, name, size, cf, color, material, extra)
	return make(ctx, "WedgePart", name, size, cf, color, material, extra)
end

-- "Pixel round" bar whose axis runs along the given local axis ("X", "Y" or "Z").
local function cylinder(ctx: Ctx, name: string, length: number, diameter: number, cf: CFrame, axis: string, color: Color3, material: Enum.Material?, extra: { [string]: any }?): BasePart
	local rot = if axis == "Y" then CFrame.Angles(math.rad(90), 0, 0) elseif axis == "X" then CFrame.Angles(0, math.rad(90), 0) else CFrame.identity
	return BlockKit.Drum(function(size, c2, col, mat)
		return make(ctx, "Part", name, size, c2, col, mat, extra)
	end, length, diameter, cf * rot, color, material)
end

-- square bar along an axis (roll cages, rails)
local function beam(ctx: Ctx, name: string, length: number, w: number, cf: CFrame, axis: string, color: Color3): BasePart
	local size = if axis == "X" then Vector3.new(length, w, w) elseif axis == "Y" then Vector3.new(w, length, w) else Vector3.new(w, w, length)
	return box(ctx, name, size, cf, color)
end

local function paint(p: BasePart): BasePart
	p:SetAttribute("Paint", true)
	p.Material = SMOOTH
	p.Reflectance = 0
	p.TopSurface = Enum.SurfaceType.Studs -- LEGO-style studs on painted tops
	return p
end

-- square lamp facing forward (-Z of the cf); spot = adds a SpotLight
local function lamp(ctx: Ctx, name: string, cf: CFrame, size: number, color: Color3, spot: boolean?)
	box(ctx, name .. "Rim", Vector3.new(size + 0.2, size + 0.2, 0.2), cf * CFrame.new(0, 0, 0.06), INK)
	local l = box(ctx, name, Vector3.new(size, size, 0.22), cf, color, Enum.Material.Neon)
	if spot then
		local s = Instance.new("SpotLight")
		s.Face = Enum.NormalId.Front
		s.Range = 45
		s.Angle = 55
		s.Brightness = 2
		s.Color = color
		s.Shadows = false
		s.Parent = l
	end
	return l
end

-- A chunky blocky wheel: stepped tire + square rim + hub cap + spokes, all welded to a Hub part that
-- hangs on a Motor6D. The tire's flats sit at 0.95 R and its corners at R (they roll round).
local function wheel(ctx: Ctx, name: string, pos: Vector3, radius: number, width: number, side: number)
	local hub = Instance.new("Part")
	hub.Name = name .. "Hub"
	hub.Size = Vector3.new(0.2, 0.2, 0.2)
	hub.Transparency = 1
	hub.CanCollide = false
	hub.CanQuery = false
	hub.CanTouch = false
	hub.Massless = true
	hub.CFrame = CFrame.new(pos)
	hub.Parent = ctx.Model
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = ctx.Chassis
	m.Part1 = hub
	m.C0 = CFrame.new(pos)
	m:SetAttribute("Radius", radius)
	m.Parent = ctx.Chassis
	local function att(nm: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?)
		local p = Instance.new("Part")
		p.Name = nm
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = mat or SMOOTH
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Massless = true
		p.CanCollide = false
		p.CanTouch = false
		p.CastShadow = nm == "Tire" -- the tire's shadow covers the rim's
		p.Parent = ctx.Model
		local w = Instance.new("WeldConstraint")
		w.Part0 = hub
		w.Part1 = p
		w.Parent = p
		return p
	end
	local c = CFrame.new(pos) -- the axle is X
	local R = radius
	att("Tire", Vector3.new(width, R * 1.9, R * 0.62), c, TIRE)
	att("Tire", Vector3.new(width, R * 0.62, R * 1.9), c, TIRE)
	att("Tire", Vector3.new(width, R * 1.38, R * 1.38), c, TIRE)
	-- pixel-round rim (2 crossed boxes), a hub cap and two spokes so you can see it turn
	att("Rim", Vector3.new(width + 0.06, R * 1.04, R * 0.66), c, METAL)
	att("Rim", Vector3.new(width + 0.06, R * 0.66, R * 1.04), c, METAL)
	att("RimRing", Vector3.new(width + 0.08, R * 0.74, R * 0.74), c, Color3.fromRGB(96, 102, 118))
	for k = 0, 1 do
		att("Spoke", Vector3.new(width + 0.1, R * 0.7, R * 0.16), c * CFrame.Angles(k * math.pi / 2, 0, 0), CHROME)
	end
	att("HubCap", Vector3.new(width + 0.14, R * 0.34, R * 0.34), c, Color3.fromRGB(255, 196, 60))
	return m
end

local function seat(ctx: Ctx, name: string, cf: CFrame, isDriver: boolean, cushion: Vector3?)
	local s = Instance.new(if isDriver then "VehicleSeat" else "Seat") :: any
	s.Name = name
	s.Size = Vector3.new(1.8, 0.4, 1.8)
	s.CFrame = cf
	s.Transparency = 1
	s.Anchored = false
	s.CanCollide = false
	s.Massless = true
	if isDriver then
		s.HeadsUpDisplay = false
		s.MaxSpeed = 0 -- we drive it ourselves (VehicleController)
	end
	s.Parent = ctx.Model
	local w = Instance.new("WeldConstraint")
	w.Part0 = ctx.Chassis
	w.Part1 = s
	w.Parent = s
	-- visible seat
	if cushion then
		box(ctx, "SeatBase", cushion, cf * CFrame.new(0, -0.35, 0), SEAT)
		box(ctx, "SeatBack", Vector3.new(cushion.X, cushion.Z * 0.9, 0.35), cf * CFrame.new(0, cushion.Z * 0.35, cushion.Z * 0.5) * CFrame.Angles(math.rad(-10), 0, 0), SEAT)
		box(ctx, "SeatStripe", Vector3.new(cushion.X * 0.4, cushion.Z * 0.92, 0.37), cf * CFrame.new(0, cushion.Z * 0.35, cushion.Z * 0.5) * CFrame.Angles(math.rad(-10), 0, 0), BlockKit.Shade(SEAT, 1.35))
	end
	return s
end

local builders = {}

-- Dirt bike -----------------------------------------------------------------------------------------
builders.MudRunner = function(ctx: Ctx)
	local R = 1.3
	local wy = -1.0
	-- frame spine + downtube
	box(ctx, "Frame", Vector3.new(0.3, 0.3, 3.2), CFrame.new(0, 1.0, -0.4) * CFrame.Angles(math.rad(-8), 0, 0), DARK)
	box(ctx, "Downtube", Vector3.new(0.3, 2.2, 0.3), CFrame.new(0, 0.3, -1.6) * CFrame.Angles(math.rad(-30), 0, 0), DARK)
	-- chunky stepped fuel tank and shrouds
	paint(box(ctx, "Tank", Vector3.new(1.3, 0.8, 1.7), CFrame.new(0, 1.35, -0.7), Color3.new()))
	paint(box(ctx, "TankTop", Vector3.new(1.0, 0.4, 1.4), CFrame.new(0, 1.9, -0.7), Color3.new()))
	box(ctx, "TankCap", Vector3.new(0.3, 0.14, 0.3), CFrame.new(0, 2.15, -0.5), CHROME)
	for _, x in { -0.7, 0.7 } do
		paint(wedge(ctx, "Shroud", Vector3.new(0.18, 1.0, 1.3), CFrame.new(x, 1.05, -1.3), Color3.new()))
		box(ctx, "Stripe", Vector3.new(0.2, 0.25, 1.2), CFrame.new(x, 1.0, -1.2), Color3.new(1, 1, 1))
	end
	-- seat and side panels
	box(ctx, "SeatPad", Vector3.new(1.0, 0.35, 2.6), CFrame.new(0, 1.45, 0.9) * CFrame.Angles(math.rad(4), 0, 0), SEAT)
	box(ctx, "SeatTrim", Vector3.new(1.04, 0.1, 2.62), CFrame.new(0, 1.3, 0.9) * CFrame.Angles(math.rad(4), 0, 0), INK)
	for _, x in { -0.55, 0.55 } do
		paint(box(ctx, "SidePanel", Vector3.new(0.14, 0.8, 1.6), CFrame.new(x, 0.95, 1.1), Color3.new()))
	end
	-- rear fender sweeping up, front fender over the tire
	paint(wedge(ctx, "RearFender", Vector3.new(0.9, 0.5, 2.0), CFrame.new(0, 1.35, 2.9), Color3.new()))
	paint(box(ctx, "FrontFender", Vector3.new(0.8, 0.14, 1.6), CFrame.new(0, 0.65, -3.0) * CFrame.Angles(math.rad(8), 0, 0), Color3.new()))
	-- engine block with fins
	box(ctx, "Engine", Vector3.new(1.0, 1.0, 1.3), CFrame.new(0, 0.05, -0.2), Color3.fromRGB(84, 88, 102))
	for i = 0, 3 do
		box(ctx, "Fin", Vector3.new(1.15, 0.1, 0.9), CFrame.new(0, 0.7 + i * 0.16, -0.5) * CFrame.Angles(math.rad(-20), 0, 0), METAL)
	end
	-- exhaust pipe running back along the right side
	cylinder(ctx, "Exhaust", 1.4, 0.32, CFrame.new(0.55, 0.1, 0.3) * CFrame.Angles(math.rad(-25), 0, 0), "Z", CHROME)
	cylinder(ctx, "Muffler", 1.6, 0.5, CFrame.new(0.6, 0.85, 1.7) * CFrame.Angles(math.rad(-12), 0, 0), "Z", DARK)
	box(ctx, "MufflerTip", Vector3.new(0.3, 0.3, 0.1), CFrame.new(0.6, 1.0, 2.52) * CFrame.Angles(math.rad(-12), 0, 0), INK)
	-- swingarm
	for _, x in { -0.35, 0.35 } do
		box(ctx, "Swingarm", Vector3.new(0.2, 0.26, 2.6), CFrame.new(x, -0.45, 1.4) * CFrame.Angles(math.rad(12), 0, 0), METAL)
	end
	-- front forks, triple clamp, bars, number plate + headlight
	for _, x in { -0.35, 0.35 } do
		box(ctx, "Fork", Vector3.new(0.22, 2.9, 0.22), CFrame.new(x, 0.3, -2.45) * CFrame.Angles(math.rad(-22), 0, 0), CHROME)
		box(ctx, "ForkBoot", Vector3.new(0.34, 1.0, 0.34), CFrame.new(x, -0.35, -2.75) * CFrame.Angles(math.rad(-22), 0, 0), INK)
	end
	box(ctx, "Clamp", Vector3.new(1.0, 0.25, 0.4), CFrame.new(0, 1.7, -2.0), METAL)
	box(ctx, "Bars", Vector3.new(2.4, 0.16, 0.16), CFrame.new(0, 2.1, -1.9), DARK)
	for _, x in { -1.05, 1.05 } do
		box(ctx, "Grip", Vector3.new(0.5, 0.26, 0.26), CFrame.new(x, 2.1, -1.9), INK)
	end
	paint(box(ctx, "NumberPlate", Vector3.new(1.0, 1.0, 0.14), CFrame.new(0, 1.5, -2.35) * CFrame.Angles(math.rad(-18), 0, 0), Color3.new()))
	box(ctx, "Number", Vector3.new(0.5, 0.5, 0.06), CFrame.new(0, 1.62, -2.45) * CFrame.Angles(math.rad(-18), 0, 0), Color3.new(1, 1, 1))
	lamp(ctx, "Headlight", CFrame.new(0, 1.32, -2.5) * CFrame.Angles(math.rad(-18), 0, 0), 0.42, HEAD, true)
	lamp(ctx, "Taillight", CFrame.new(0, 1.55, 3.85) * CFrame.Angles(0, math.pi, 0), 0.3, TAIL)
	for _, x in { -0.6, 0.6 } do
		box(ctx, "Footpeg", Vector3.new(0.5, 0.12, 0.2), CFrame.new(x, -0.2, 0.2), METAL)
	end
	wheel(ctx, "WheelF", Vector3.new(0, wy, -3.0), R, 0.5, 1)
	wheel(ctx, "WheelR", Vector3.new(0, wy, 2.7), R, 0.62, 1)
	seat(ctx, "DriverSeat", CFrame.new(0, 1.55, 0.55), true)
	return -wy + R
end

-- Ranger jeep ---------------------------------------------------------------------------------------
builders.RangerJeep = function(ctx: Ctx)
	local R = 1.6
	local wy = -1.5
	-- body tub
	paint(box(ctx, "Body", Vector3.new(6.2, 2.0, 11.4), CFrame.new(0, -0.1, 0), Color3.new()))
	box(ctx, "Stripe", Vector3.new(6.26, 0.35, 11.46), CFrame.new(0, 0.55, 0), Color3.new(1, 1, 1))
	box(ctx, "Floor", Vector3.new(5.8, 0.2, 10.8), CFrame.new(0, -0.6, 0), Color3.fromRGB(70, 74, 88), Enum.Material.DiamondPlate)
	box(ctx, "Underbody", Vector3.new(5.4, 0.6, 11), CFrame.new(0, -1.35, 0), INK)
	-- hood (sloped front) and cowl
	paint(box(ctx, "Hood", Vector3.new(5.9, 0.7, 3.4), CFrame.new(0, 1.25, -3.9), Color3.new()))
	paint(wedge(ctx, "HoodNose", Vector3.new(5.9, 0.7, 0.8), CFrame.new(0, 1.25, -6.0), Color3.new()))
	box(ctx, "HoodVent", Vector3.new(2.4, 0.1, 1.4), CFrame.new(0, 1.62, -4.0), INK)
	for i = -1, 1 do
		box(ctx, "HoodVentSlat", Vector3.new(2.2, 0.12, 0.14), CFrame.new(0, 1.63, -4.0 + i * 0.4), DARK)
	end
	-- grille with slots, headlights, bumper, winch
	box(ctx, "Grille", Vector3.new(5.0, 1.6, 0.25), CFrame.new(0, 0.3, -5.9), INK)
	for i = -3, 3 do
		box(ctx, "GrilleSlot", Vector3.new(0.22, 1.3, 0.12), CFrame.new(i * 0.55, 0.3, -6.04), METAL)
	end
	for _, x in { -2.15, 2.15 } do
		lamp(ctx, "Headlight", CFrame.new(x, 0.55, -6.1), 0.9, HEAD, true)
		lamp(ctx, "Indicator", CFrame.new(x, -0.25, -6.06), 0.36, AMBERL)
	end
	box(ctx, "Bumper", Vector3.new(7.0, 0.6, 0.7), CFrame.new(0, -0.85, -6.25), DARK)
	cylinder(ctx, "Winch", 1.6, 0.6, CFrame.new(0, -0.45, -6.3), "X", INK)
	box(ctx, "RearBumper", Vector3.new(6.8, 0.6, 0.6), CFrame.new(0, -0.85, 6.0), DARK)
	for _, x in { -2.8, 2.8 } do
		box(ctx, "Taillight", Vector3.new(0.6, 0.8, 0.15), CFrame.new(x, 0.2, 5.76), TAIL, Enum.Material.Neon)
	end
	-- fenders flaring out over each wheel, side steps
	for _, x in { -1, 1 } do
		for _, z in { -3.9, 3.9 } do
			paint(box(ctx, "Fender", Vector3.new(1.0, 0.25, 3.9), CFrame.new(x * 3.45, 0.55, z), Color3.new()))
			paint(wedge(ctx, "FenderEnd", Vector3.new(1.0, 0.9, 0.6), CFrame.new(x * 3.45, 0.2, z - 2.2), Color3.new()))
			paint(wedge(ctx, "FenderEnd", Vector3.new(1.0, 0.9, 0.6), CFrame.new(x * 3.45, 0.2, z + 2.2) * CFrame.Angles(0, math.rad(180), 0), Color3.new()))
		end
		box(ctx, "Step", Vector3.new(0.7, 0.2, 3.4), CFrame.new(x * 3.4, -0.9, 0), DARK, Enum.Material.DiamondPlate)
		box(ctx, "Mirror", Vector3.new(0.18, 0.6, 0.8), CFrame.new(x * 3.55, 2.0, -2.1), INK)
	end
	-- windshield frame + glass, tilted back
	local ws = CFrame.new(0, 2.45, -2.25) * CFrame.Angles(math.rad(-12), 0, 0)
	box(ctx, "Windshield", Vector3.new(5.4, 1.8, 0.1), ws, GLASS, Enum.Material.Glass, { Transparency = 0.5 })
	box(ctx, "WindshieldFrame", Vector3.new(5.9, 0.28, 0.28), ws * CFrame.new(0, 1.0, 0), INK)
	for _, x in { -2.85, 2.85 } do
		box(ctx, "WindshieldPost", Vector3.new(0.28, 2.1, 0.28), ws * CFrame.new(x, 0, 0), INK)
	end
	-- dashboard + steering wheel
	box(ctx, "Dash", Vector3.new(5.6, 0.7, 0.8), CFrame.new(0, 1.0, -1.85), DARK)
	cylinder(ctx, "SteeringWheel", 0.14, 1.2, CFrame.new(-1.5, 1.55, -1.35) * CFrame.Angles(math.rad(-55), 0, 0), "Z", INK)
	-- roll cage (square bars)
	for _, x in { -2.9, 2.9 } do
		for _, z in { 0.6, 4.6 } do
			beam(ctx, "RollPost", 3.4, 0.32, CFrame.new(x, 2.4, z), "Y", INK)
		end
		beam(ctx, "RollRail", 4.3, 0.32, CFrame.new(x, 4.1, 2.6), "Z", INK)
	end
	beam(ctx, "RollBar", 6.1, 0.32, CFrame.new(0, 4.1, 0.6), "X", INK)
	beam(ctx, "RollBar", 6.1, 0.32, CFrame.new(0, 4.1, 4.6), "X", INK)
	box(ctx, "LightBar", Vector3.new(3.0, 0.4, 0.4), CFrame.new(0, 4.48, 0.6), DARK)
	for i = -1, 1 do
		lamp(ctx, "RoofLight", CFrame.new(i * 0.9, 4.48, 0.36), 0.3, HEAD)
	end
	-- spare tire on the tailgate, jerry cans
	cylinder(ctx, "SpareTire", 0.9, 2.6, CFrame.new(0, 0.7, 6.2), "Z", TIRE)
	box(ctx, "SpareRim", Vector3.new(1.3, 1.3, 0.95), CFrame.new(0, 0.7, 6.2), METAL)
	for _, x in { -2.3, 2.3 } do
		box(ctx, "JerryCan", Vector3.new(0.5, 1.1, 0.9), CFrame.new(x, 1.3, 5.3), OLIVEC)
		box(ctx, "JerryCap", Vector3.new(0.2, 0.2, 0.2), CFrame.new(x, 1.95, 5.05), AMBERL)
	end
	-- mounted gun on a pintle behind the cab
	box(ctx, "GunPost", Vector3.new(0.45, 2.0, 0.45), CFrame.new(0, 1.6, 4.0), INK)
	box(ctx, "GunShield", Vector3.new(2.4, 1.2, 0.18), CFrame.new(0, 3.0, 3.1), OLIVEC)
	box(ctx, "GunShieldStripe", Vector3.new(2.44, 0.2, 0.2), CFrame.new(0, 3.45, 3.1), AMBERL)
	local gun = box(ctx, "Gun", Vector3.new(0.6, 0.6, 2.0), CFrame.new(0, 3.0, 3.6), INK)
	box(ctx, "GunBarrel", Vector3.new(0.24, 0.24, 2.0), CFrame.new(0, 3.05, 2.0), INK)
	box(ctx, "GunMuzzle", Vector3.new(0.4, 0.4, 0.3), CFrame.new(0, 3.05, 1.05), DARK)
	box(ctx, "AmmoBox", Vector3.new(0.5, 0.5, 0.6), CFrame.new(0.55, 2.8, 3.8), OLIVEC)
	local muzzle = Instance.new("Attachment")
	muzzle.Name = "Muzzle"
	muzzle.Position = Vector3.new(0, 0, -2.6)
	muzzle.Parent = gun
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			local name = (if z < 0 then "WheelF" else "WheelR") .. (if x < 0 then "L" else "R")
			wheel(ctx, name, Vector3.new(x * 3.25, wy, z * 3.9), R, 1.25, x)
		end
	end
	seat(ctx, "DriverSeat", CFrame.new(-1.5, 0.0, -0.4), true, Vector3.new(1.9, 0.45, 1.8))
	seat(ctx, "Passenger1", CFrame.new(1.5, 0.0, -0.4), false, Vector3.new(1.9, 0.45, 1.8))
	seat(ctx, "Passenger2", CFrame.new(-1.5, 0.0, 2.2), false, Vector3.new(1.9, 0.45, 1.8))
	seat(ctx, "Passenger3", CFrame.new(1.5, 0.0, 2.2), false, Vector3.new(1.9, 0.45, 1.8))
	seat(ctx, "GunnerSeat", CFrame.new(0, 0.6, 4.9), false)
	return -wy + R
end

-- Swamp airboat -------------------------------------------------------------------------------------
builders.SwampAirboat = function(ctx: Ctx)
	-- flat-bottom hull
	paint(box(ctx, "Hull", Vector3.new(6.2, 0.5, 11), CFrame.new(0, -1.25, 0.5), Color3.new()))
	for _, x in { -1, 1 } do
		paint(box(ctx, "HullSide", Vector3.new(0.35, 1.5, 11), CFrame.new(x * 3.05, -0.55, 0.5), Color3.new()))
		box(ctx, "Stripe", Vector3.new(0.4, 0.3, 11), CFrame.new(x * 3.06, -0.1, 0.5), Color3.new(1, 1, 1))
		box(ctx, "Gunwale", Vector3.new(0.5, 0.18, 11), CFrame.new(x * 3.05, 0.25, 0.5), METAL)
	end
	-- raked bow
	paint(wedge(ctx, "Bow", Vector3.new(6.2, 1.5, 2.6), CFrame.new(0, -0.55, -6.3) * CFrame.Angles(0, 0, math.pi), Color3.new()))
	box(ctx, "Deck", Vector3.new(5.7, 0.15, 10.5), CFrame.new(0, -0.95, 0.5), WOODC, Enum.Material.WoodPlanks)
	box(ctx, "BowDeck", Vector3.new(5.9, 0.12, 2.0), CFrame.new(0, 0.1, -5.0), WOODC, Enum.Material.WoodPlanks)
	lamp(ctx, "Headlight", CFrame.new(0, 0.5, -6.2), 0.6, HEAD, true)
	-- raised driver chair on a stand
	box(ctx, "ChairStand", Vector3.new(1.4, 2.2, 1.4), CFrame.new(0, 0.2, 2.2), METAL)
	box(ctx, "Stick", Vector3.new(0.16, 1.4, 0.16), CFrame.new(-0.9, 1.6, 1.5) * CFrame.Angles(math.rad(-15), 0, 0), INK)
	box(ctx, "StickKnob", Vector3.new(0.3, 0.3, 0.3), CFrame.new(-0.9, 2.3, 1.32), AMBERL)
	-- engine, fan cage, propeller, rudders
	box(ctx, "Engine", Vector3.new(2.0, 1.8, 2.2), CFrame.new(0, 0.2, 4.6), Color3.fromRGB(84, 88, 102))
	box(ctx, "EngineStripe", Vector3.new(2.04, 0.3, 2.24), CFrame.new(0, 0.7, 4.6), AMBERL)
	cylinder(ctx, "Exhaust", 1.2, 0.3, CFrame.new(1.0, 1.2, 4.6), "Y", CHROME)
	local cageCf = CFrame.new(0, 3.2, 5.9)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		box(ctx, "Cage", Vector3.new(1.65, 0.2, 0.2), cageCf * CFrame.Angles(0, 0, a) * CFrame.new(0, 3.05, 0), METAL)
	end
	box(ctx, "CageBar", Vector3.new(6.2, 0.18, 0.18), cageCf * CFrame.new(0, 0, 0.35), METAL)
	box(ctx, "CageBar", Vector3.new(0.18, 6.2, 0.18), cageCf * CFrame.new(0, 0, 0.35), METAL)
	-- propeller on its own motor so the client can spin it
	local prop = Instance.new("Part")
	prop.Name = "PropHub"
	prop.Size = Vector3.new(0.6, 0.6, 0.6)
	prop.CFrame = cageCf
	prop.Color = INK
	prop.Material = SMOOTH
	prop.CanCollide = false
	prop.Massless = true
	prop.Parent = ctx.Model
	local pm = Instance.new("Motor6D")
	pm.Name = "Propeller"
	pm.Part0 = ctx.Chassis
	pm.Part1 = prop
	pm.C0 = cageCf
	pm.Parent = ctx.Chassis
	for k = 0, 1 do
		for _, tip in { false, true } do
			local blade = Instance.new("Part")
			blade.Name = "Blade"
			blade.Size = if tip then Vector3.new(0.7, 0.54, 0.14) else Vector3.new(5.2, 0.5, 0.12)
			blade.CFrame = cageCf * CFrame.Angles(0, 0, k * math.pi / 2) * CFrame.Angles(0.25, 0, 0) * (if tip then CFrame.new(2.3, 0, 0) else CFrame.identity)
			blade.Color = if tip then AMBERL else WOODC
			blade.Material = SMOOTH
			blade.CanCollide = false
			blade.Massless = true
			blade.Parent = ctx.Model
			local w = Instance.new("WeldConstraint")
			w.Part0 = prop
			w.Part1 = blade
			w.Parent = blade
			if tip then
				local blade2 = blade:Clone()
				blade2.CFrame = cageCf * CFrame.Angles(0, 0, k * math.pi / 2) * CFrame.Angles(0.25, 0, 0) * CFrame.new(-2.3, 0, 0)
				blade2.Parent = ctx.Model
				blade2:FindFirstChildOfClass("WeldConstraint").Part1 = blade2
			end
		end
	end
	for _, x in { -0.9, 0.9 } do
		box(ctx, "Rudder", Vector3.new(0.16, 3.2, 1.4), CFrame.new(x, 3.0, 7.0), INK)
	end
	seat(ctx, "DriverSeat", CFrame.new(0, 1.55, 2.2), true, Vector3.new(1.6, 0.4, 1.5))
	seat(ctx, "Passenger1", CFrame.new(-1.4, -0.6, -1.6), false, Vector3.new(1.8, 0.4, 1.6))
	seat(ctx, "Passenger2", CFrame.new(1.4, -0.6, -1.6), false, Vector3.new(1.8, 0.4, 1.6))
	return 1.55
end

-- Armored hauler truck ------------------------------------------------------------------------------
builders.HaulerTruck = function(ctx: Ctx)
	local R = 2.1
	local wy = -2.4
	box(ctx, "FrameRail", Vector3.new(7.0, 1.0, 19.5), CFrame.new(0, -2.0, 0), INK)
	-- hood with grille, bull bar / ram
	paint(box(ctx, "Hood", Vector3.new(7.6, 2.6, 3.8), CFrame.new(0, -0.1, -8.2), Color3.new()))
	paint(wedge(ctx, "HoodSlope", Vector3.new(7.6, 0.7, 3.8), CFrame.new(0, 1.55, -8.2), Color3.new()))
	box(ctx, "Grille", Vector3.new(5.6, 2.0, 0.25), CFrame.new(0, -0.1, -10.15), INK)
	for i = -4, 4 do
		box(ctx, "GrilleBar", Vector3.new(5.6, 0.14, 0.12), CFrame.new(0, -0.1 + i * 0.22, -10.3), METAL)
	end
	for _, x in { -3.2, 3.2 } do
		lamp(ctx, "Headlight", CFrame.new(x, 0.3, -10.2), 0.9, HEAD, true)
		lamp(ctx, "Indicator", CFrame.new(x, -0.62, -10.18), 0.4, AMBERL)
	end
	box(ctx, "Ram", Vector3.new(9.4, 0.5, 0.6), CFrame.new(0, -1.2, -10.8), METAL, Enum.Material.DiamondPlate)
	box(ctx, "Ram", Vector3.new(9.4, 0.5, 0.6), CFrame.new(0, 0.4, -10.8), METAL, Enum.Material.DiamondPlate)
	for _, x in { -4.4, -1.5, 1.5, 4.4 } do
		box(ctx, "RamPost", Vector3.new(0.5, 2.4, 0.5), CFrame.new(x, -0.4, -10.8), METAL)
	end
	for _, x in { -3.8, 3.8 } do
		box(ctx, "RamHazard", Vector3.new(1.2, 0.52, 0.62), CFrame.new(x, 0.4, -10.8), AMBERL)
	end
	-- hollow cab: tall enough that seated riders sit fully inside under the roof
	local CAB_Z, CAB_L = -4.0, 4.8
	paint(box(ctx, "CabFloor", Vector3.new(8.4, 0.4, CAB_L), CFrame.new(0, -0.2, CAB_Z), Color3.new()))
	paint(box(ctx, "CabRoof", Vector3.new(8.7, 0.4, CAB_L + 0.3), CFrame.new(0, 6.0, CAB_Z), Color3.new()))
	paint(box(ctx, "CabBack", Vector3.new(8.4, 6.2, 0.3), CFrame.new(0, 2.9, CAB_Z + CAB_L / 2 - 0.15), Color3.new()))
	box(ctx, "RearWindow", Vector3.new(4.0, 1.6, 0.08), CFrame.new(0, 4.1, CAB_Z + CAB_L / 2 + 0.03), GLASS, Enum.Material.Glass, { Transparency = 0.4 })
	paint(box(ctx, "Firewall", Vector3.new(8.4, 2.4, 0.3), CFrame.new(0, 1.0, CAB_Z - CAB_L / 2 + 0.15), Color3.new()))
	box(ctx, "Windshield", Vector3.new(7.8, 3.6, 0.12), CFrame.new(0, 4.0, CAB_Z - CAB_L / 2 + 0.2) * CFrame.Angles(math.rad(-6), 0, 0), GLASS, Enum.Material.Glass, { Transparency = 0.5 })
	box(ctx, "Dash", Vector3.new(7.8, 0.7, 1.0), CFrame.new(0, 1.9, CAB_Z - CAB_L / 2 + 0.8), DARK)
	box(ctx, "SteeringColumn", Vector3.new(0.22, 1.0, 0.22), CFrame.new(-1.9, 2.0, CAB_Z - CAB_L / 2 + 1.5) * CFrame.Angles(math.rad(-50), 0, 0), INK)
	cylinder(ctx, "SteeringWheel", 0.15, 1.5, CFrame.new(-1.9, 2.35, CAB_Z - CAB_L / 2 + 1.75) * CFrame.Angles(math.rad(-40), 0, 0), "Z", INK)
	for _, x in { -1, 1 } do
		paint(box(ctx, "Door", Vector3.new(0.3, 2.6, CAB_L), CFrame.new(x * 4.2, 0.9, CAB_Z), Color3.new()))
		box(ctx, "Stripe", Vector3.new(0.36, 0.5, CAB_L - 0.4), CFrame.new(x * 4.2, 0.4, CAB_Z), Color3.new(1, 1, 1))
		box(ctx, "DoorHandle", Vector3.new(0.14, 0.22, 0.7), CFrame.new(x * 4.4, 1.7, CAB_Z + 0.9), CHROME)
		for _, z in { CAB_Z - CAB_L / 2 + 0.2, CAB_Z + CAB_L / 2 - 0.2 } do
			paint(box(ctx, "Pillar", Vector3.new(0.35, 3.8, 0.4), CFrame.new(x * 4.2, 4.1, z), Color3.new()))
		end
		box(ctx, "SideWindow", Vector3.new(0.1, 3.6, CAB_L - 0.8), CFrame.new(x * 4.2, 4.0, CAB_Z), GLASS, Enum.Material.Glass, { Transparency = 0.5 })
		box(ctx, "MirrorArm", Vector3.new(1.0, 0.18, 0.18), CFrame.new(x * 4.8, 2.9, CAB_Z - CAB_L / 2 + 0.4), INK)
		box(ctx, "Mirror", Vector3.new(0.22, 1.1, 0.6), CFrame.new(x * 5.3, 2.9, CAB_Z - CAB_L / 2 + 0.4), INK)
		cylinder(ctx, "Stack", 5.2, 0.5, CFrame.new(x * 3.9, 5.4, -1.2), "Y", CHROME)
		box(ctx, "StackCap", Vector3.new(0.6, 0.2, 0.6), CFrame.new(x * 3.9, 8.05, -1.2), INK)
		box(ctx, "Step", Vector3.new(0.9, 0.25, 2.0), CFrame.new(x * 4.55, -1.6, CAB_Z), DARK, Enum.Material.DiamondPlate)
		box(ctx, "ArmorPlate", Vector3.new(0.3, 1.8, 10.5), CFrame.new(x * 4.35, -0.6, 4.2), Color3.fromRGB(92, 98, 108), Enum.Material.DiamondPlate)
		for i = 0, 4 do
			box(ctx, "Rivet", Vector3.new(0.12, 0.22, 0.22), CFrame.new(x * 4.52, -0.1, 0.0 + i * 2.1), CHROME)
		end
	end
	box(ctx, "RoofLightBar", Vector3.new(5.0, 0.4, 0.6), CFrame.new(0, 6.4, CAB_Z - CAB_L / 2 + 0.5), INK)
	for i = -2, 2 do
		lamp(ctx, "RoofLight", CFrame.new(i * 0.9, 6.4, CAB_Z - CAB_L / 2 + 0.12), 0.32, AMBERL)
	end
	-- armored cargo bed with cage
	box(ctx, "BedFloor", Vector3.new(8.4, 0.6, 11.4), CFrame.new(0, -1.1, 4.2), Color3.fromRGB(92, 98, 108), Enum.Material.DiamondPlate)
	for _, x in { -1, 1 } do
		paint(box(ctx, "BedWall", Vector3.new(0.4, 2.2, 11.4), CFrame.new(x * 4.0, 0.3, 4.2), Color3.new()))
	end
	paint(box(ctx, "Tailgate", Vector3.new(8.4, 2.2, 0.4), CFrame.new(0, 0.3, 9.7), Color3.new()))
	for _, z in { -1.2, 1.8, 4.8, 7.8 } do
		for _, x in { -3.9, 3.9 } do
			beam(ctx, "CageBar", 3.6, 0.26, CFrame.new(x, 3.2, 4.2 + z - 1.5), "Y", METAL)
		end
		beam(ctx, "CageBar", 7.8, 0.26, CFrame.new(0, 5.0, 4.2 + z - 1.5), "X", METAL)
	end
	for _, x in { -2.5, 2.5 } do
		box(ctx, "Taillight", Vector3.new(1.0, 0.6, 0.15), CFrame.new(x, -0.4, 9.96), TAIL, Enum.Material.Neon)
	end
	for _, x in { -1, 1 } do
		for i, z in { -7.4, 2.6, 6.8 } do
			local name = "Wheel" .. (if i == 1 then "F" elseif i == 2 then "M" else "R") .. (if x < 0 then "L" else "R")
			wheel(ctx, name, Vector3.new(x * 4.3, wy, z), R, 1.5, x)
		end
		paint(box(ctx, "Fender", Vector3.new(1.4, 0.3, 4.8), CFrame.new(x * 4.4, 0.0, -7.4), Color3.new()))
	end
	seat(ctx, "DriverSeat", CFrame.new(-1.9, 0.6, -3.6), true, Vector3.new(2.0, 0.5, 2.0))
	seat(ctx, "Passenger1", CFrame.new(1.9, 0.6, -3.6), false, Vector3.new(2.0, 0.5, 2.0))
	seat(ctx, "Passenger2", CFrame.new(-2.2, -0.3, 3.0), false, Vector3.new(1.9, 0.45, 1.8))
	seat(ctx, "Passenger3", CFrame.new(2.2, -0.3, 3.0), false, Vector3.new(1.9, 0.45, 1.8))
	seat(ctx, "Passenger4", CFrame.new(0, -0.3, 6.8), false, Vector3.new(1.9, 0.45, 1.8))
	return -wy + R
end

-- Public ----------------------------------------------------------------------------------------------

function VehicleBuilder.Build(id: string, paintName: string?, stripe: string?): Model?
	local def = Vehicles.List[id]
	local build = builders[id]
	if not def or not build then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = id
	local chassis = Instance.new("Part")
	chassis.Name = "Chassis"
	chassis.Size = def.Size
	chassis.Transparency = 1
	-- The chassis box is only the physics body (mass, raycast origin). It must NOT collide: it
	-- surrounds the seats, so a solid one is an invisible wall that keeps players from getting in.
	-- Collision comes from the Skid plate and a low Hull below the seats (added after the build).
	chassis.CanCollide = false
	chassis.Anchored = false
	chassis.CFrame = CFrame.new()
	chassis.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.3, 0.1, 1, 1)
	chassis.Parent = model
	model.PrimaryPart = chassis
	local ground = build({ Model = model, Chassis = chassis }, Color3.new())
	model:SetAttribute("GroundOffset", ground)
	-- Skid: a thin collision plate just above where the tires touch, so a parked vehicle rests at
	-- the same height it drives at (instead of sinking onto the chassis box).
	local skid = Instance.new("Part")
	skid.Name = "Skid"
	skid.Size = Vector3.new(def.Size.X * 0.8, 0.4, def.Size.Z * 0.8)
	skid.CFrame = CFrame.new(0, -ground + 0.45, 0)
	skid.Transparency = 1
	skid.CanCollide = true
	skid.CanQuery = false
	skid.Massless = true
	skid.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.6, 0.1, 1, 1)
	skid.Parent = model
	local sw = Instance.new("WeldConstraint")
	sw.Part0 = chassis
	sw.Part1 = skid
	sw.Parent = skid
	-- Hull: solid block from the skid up to just under the lowest seat, so the vehicle still
	-- bumps into walls, rocks and dinos but nothing blocks the way to a seat.
	local lowestSeat = math.huge
	for _, s in model:GetChildren() do
		if s:IsA("Seat") or s:IsA("VehicleSeat") then
			lowestSeat = math.min(lowestSeat, s.Position.Y - s.Size.Y / 2)
		end
	end
	-- ground clearance: half the ride height, so dips and ridges pass under the body instead of
	-- catching on it (the suspension keeps it up while driving)
	local hullBottom = -ground + math.max(0.65, ground * 0.5)
	local hullTop = math.max(hullBottom + 0.4, math.min(lowestSeat - 0.6, def.Size.Y / 2))
	local hull = Instance.new("Part")
	hull.Name = "Hull"
	hull.Size = Vector3.new(def.Size.X * 0.85, hullTop - hullBottom, def.Size.Z * 0.8)
	hull.CFrame = CFrame.new(0, (hullTop + hullBottom) / 2, 0)
	hull.Transparency = 1
	hull.CanCollide = true
	hull.CanQuery = false
	hull.CanTouch = false
	hull.Massless = true
	hull.Parent = model
	pcall(function()
		skid.CollisionGroup = "Vehicles"
		hull.CollisionGroup = "Vehicles"
	end)
	local hw = Instance.new("WeldConstraint")
	hw.Part0 = chassis
	hw.Part1 = hull
	hw.Parent = hull
	VehicleBuilder.ApplyStyle(model, paintName, stripe)
	model:SetAttribute("VehicleId", id)
	model:SetAttribute("Health", def.Health)
	model:SetAttribute("MaxHealth", def.Health)
	BlockKit.Ink(model)
	return model
end

function VehicleBuilder.ApplyStyle(model: Model, paintName: string?, stripe: string?)
	local paintColor = Vehicles.Paints[paintName or "Olive"] or Vehicles.Paints.Olive
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			if p:GetAttribute("Paint") then
				p.Color = paintColor
			elseif p.Name == "Stripe" then
				p.Transparency = if stripe == nil or stripe == "None" then 1 else 0
				p.Color = if stripe == "Hazard" then Color3.fromRGB(255, 204, 0) elseif stripe == "Chronos" then Color3.fromRGB(255, 138, 36) else Color3.new(1, 1, 1)
			end
		end
	end
end

return VehicleBuilder
