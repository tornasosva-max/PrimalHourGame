-- VehicleBuilder: detailed part-built vehicles. Model forward is -Z, chassis center at the origin.
--  * "Chassis" (PrimaryPart) is the invisible physics body. Its bottom sits above the ground; the
--    client's raycast suspension holds the chassis center at attribute GroundOffset above the
--    ground, which is exactly where the tires touch (no floating).
--  * Wheels hang on Motor6Ds named "WheelFL/FR/RL/RR/..." so the client can spin them and steer
--    the front pair. Wheel parts are named "Tire".
--  * Seats: VehicleSeat "DriverSeat", Seats "Passenger1.." / "GunnerSeat".
--  * Parts with attribute Paint = true take the paint colour; "Stripe" parts take the stripe style.

local Vehicles = require(script.Parent.Parent.Config.Vehicles)

local VehicleBuilder = {}

local DARK = Color3.fromRGB(32, 32, 34)
local TIRE = Color3.fromRGB(26, 26, 28)
local METAL = Color3.fromRGB(120, 122, 126)
local CHROME = Color3.fromRGB(190, 192, 196)
local GLASS = Color3.fromRGB(120, 150, 165)
local SEAT = Color3.fromRGB(46, 40, 36)
local HEAD = Color3.fromRGB(255, 244, 214)
local TAIL = Color3.fromRGB(220, 30, 30)
local AMBERL = Color3.fromRGB(255, 150, 30)

type Ctx = { Model: Model, Chassis: BasePart }

local function make(ctx: Ctx, class: string, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, extra: { [string]: any }?): BasePart
	local p = Instance.new(class) :: BasePart
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = false
	p.CanCollide = false
	p.CanTouch = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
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

-- Cylinder whose axis runs along the given local axis ("X", "Y" or "Z").
local function cylinder(ctx: Ctx, name: string, length: number, diameter: number, cf: CFrame, axis: string, color: Color3, material: Enum.Material?, extra: { [string]: any }?): BasePart
	local rot = if axis == "Y" then CFrame.Angles(0, 0, math.rad(90)) elseif axis == "Z" then CFrame.Angles(0, math.rad(90), 0) else CFrame.identity
	local e = { Shape = Enum.PartType.Cylinder }
	if extra then
		for k, v in extra do
			e[k] = v
		end
	end
	return make(ctx, "Part", name, Vector3.new(length, diameter, diameter), cf * rot, color, material, e)
end

local function paint(p: BasePart): BasePart
	p:SetAttribute("Paint", true)
	p.Material = Enum.Material.SmoothPlastic -- clean painted body panels (not the corrugated wall metal)
	p.Reflectance = 0.06
	p.MaterialVariant = "PH_CarPaint" -- worn paint: chips, scratches, mud flecks
	return p
end

local function lamp(ctx: Ctx, name: string, cf: CFrame, diameter: number, color: Color3, spot: boolean?)
	local l = cylinder(ctx, name, 0.2, diameter, cf, "Z", color, Enum.Material.Neon)
	if spot then
		local s = Instance.new("SpotLight")
		s.Face = Enum.NormalId.Right -- the cylinder's +X axis is rotated to point forward (-Z)
		s.Range = 45
		s.Angle = 55
		s.Brightness = 2
		s.Color = color
		s.Shadows = false
		s.Parent = l
	end
	return l
end

-- A wheel: tire + rim + hub + lug ring, all welded to a Hub part that hangs on a Motor6D.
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
	local function att(p: BasePart)
		p.Massless = true
		p.CanCollide = false
		p.CanTouch = false
		p.Parent = ctx.Model
		local w = Instance.new("WeldConstraint")
		w.Part0 = hub
		w.Part1 = p
		w.Parent = p
		return p
	end
	local axisCf = CFrame.new(pos) -- cylinder default axis is X = the axle
	local function c(nm, len, dia, offsetX, color, mat)
		local p = Instance.new("Part")
		p.Name = nm
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(len, dia, dia)
		p.CFrame = axisCf * CFrame.new(offsetX, 0, 0)
		p.Color = color
		p.Material = mat
		return att(p)
	end
	c("Tire", width, radius * 2, 0, TIRE, Enum.Material.Rubber)
	c("Sidewall", width + 0.04, radius * 1.55, 0, Color3.fromRGB(40, 40, 42), Enum.Material.Rubber)
	c("Rim", width + 0.08, radius * 1.18, 0, METAL, Enum.Material.Metal)
	c("HubCap", width + 0.14, radius * 0.45, 0, CHROME, Enum.Material.Metal)
	-- lugs / spokes so you can see it turn
	for i = 0, 4 do
		local a = i / 5 * math.pi * 2
		local s = Instance.new("Part")
		s.Name = "Spoke"
		s.Size = Vector3.new(width + 0.1, radius * 0.7, radius * 0.14)
		s.CFrame = axisCf * CFrame.Angles(a, 0, 0) * CFrame.new(0, radius * 0.32, 0)
		s.Color = CHROME
		s.Material = Enum.Material.Metal
		att(s)
	end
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
		box(ctx, "SeatBase", cushion, cf * CFrame.new(0, -0.35, 0), SEAT, Enum.Material.Fabric)
		box(ctx, "SeatBack", Vector3.new(cushion.X, cushion.Z * 0.9, 0.35), cf * CFrame.new(0, cushion.Z * 0.35, cushion.Z * 0.5) * CFrame.Angles(math.rad(-10), 0, 0), SEAT, Enum.Material.Fabric)
	end
	return s
end

local builders = {}

-- Dirt bike -----------------------------------------------------------------------------------------
builders.MudRunner = function(ctx: Ctx)
	local R = 1.3
	local wy = -1.0
	-- frame spine + downtube
	box(ctx, "Frame", Vector3.new(0.3, 0.3, 3.2), CFrame.new(0, 1.0, -0.4) * CFrame.Angles(math.rad(-8), 0, 0), DARK, Enum.Material.Metal)
	box(ctx, "Downtube", Vector3.new(0.3, 2.2, 0.3), CFrame.new(0, 0.3, -1.6) * CFrame.Angles(math.rad(-30), 0, 0), DARK, Enum.Material.Metal)
	-- fuel tank (sculpted: box + rounded top) and shrouds
	paint(box(ctx, "Tank", Vector3.new(1.3, 0.8, 1.7), CFrame.new(0, 1.35, -0.7), Color3.new(), Enum.Material.Metal))
	paint(cylinder(ctx, "TankTop", 1.7, 1.25, CFrame.new(0, 1.6, -0.7), "Z", Color3.new(), Enum.Material.Metal))
	for _, x in { -0.7, 0.7 } do
		paint(wedge(ctx, "Shroud", Vector3.new(0.15, 1.0, 1.3), CFrame.new(x, 1.05, -1.3), Color3.new(), Enum.Material.SmoothPlastic))
		box(ctx, "Stripe", Vector3.new(0.17, 0.25, 1.2), CFrame.new(x, 1.0, -1.2), Color3.new(1, 1, 1))
	end
	-- seat and side panels
	box(ctx, "SeatPad", Vector3.new(1.0, 0.35, 2.6), CFrame.new(0, 1.45, 0.9) * CFrame.Angles(math.rad(4), 0, 0), SEAT, Enum.Material.Fabric)
	for _, x in { -0.55, 0.55 } do
		paint(box(ctx, "SidePanel", Vector3.new(0.12, 0.8, 1.6), CFrame.new(x, 0.95, 1.1), Color3.new(), Enum.Material.SmoothPlastic))
	end
	-- rear fender sweeping up, front fender over the tire
	paint(wedge(ctx, "RearFender", Vector3.new(0.9, 0.5, 2.0), CFrame.new(0, 1.35, 2.9), Color3.new(), Enum.Material.SmoothPlastic))
	paint(box(ctx, "FrontFender", Vector3.new(0.8, 0.12, 1.6), CFrame.new(0, 0.65, -3.0) * CFrame.Angles(math.rad(8), 0, 0), Color3.new(), Enum.Material.SmoothPlastic))
	-- engine with cylinder fins
	box(ctx, "Engine", Vector3.new(1.0, 1.0, 1.3), CFrame.new(0, 0.05, -0.2), Color3.fromRGB(70, 70, 74), Enum.Material.Metal)
	for i = 0, 3 do
		box(ctx, "Fin", Vector3.new(1.15, 0.08, 0.9), CFrame.new(0, 0.7 + i * 0.16, -0.5) * CFrame.Angles(math.rad(-20), 0, 0), METAL, Enum.Material.Metal)
	end
	-- exhaust pipe running back along the right side
	cylinder(ctx, "Exhaust", 1.4, 0.32, CFrame.new(0.55, 0.1, 0.3) * CFrame.Angles(math.rad(-25), 0, 0), "Z", CHROME, Enum.Material.Metal)
	cylinder(ctx, "Muffler", 1.6, 0.5, CFrame.new(0.6, 0.85, 1.7) * CFrame.Angles(math.rad(-12), 0, 0), "Z", DARK, Enum.Material.Metal)
	-- swingarm
	for _, x in { -0.35, 0.35 } do
		box(ctx, "Swingarm", Vector3.new(0.18, 0.25, 2.6), CFrame.new(x, -0.45, 1.4) * CFrame.Angles(math.rad(12), 0, 0), METAL, Enum.Material.Metal)
	end
	-- front forks, triple clamp, bars, number plate + headlight
	for _, x in { -0.35, 0.35 } do
		cylinder(ctx, "Fork", 2.9, 0.22, CFrame.new(x, 0.3, -2.45) * CFrame.Angles(math.rad(-22), 0, 0), "Y", CHROME, Enum.Material.Metal)
		cylinder(ctx, "ForkBoot", 1.0, 0.32, CFrame.new(x, -0.35, -2.75) * CFrame.Angles(math.rad(-22), 0, 0), "Y", DARK, Enum.Material.Rubber)
	end
	box(ctx, "Clamp", Vector3.new(1.0, 0.25, 0.4), CFrame.new(0, 1.7, -2.0), METAL, Enum.Material.Metal)
	cylinder(ctx, "Bars", 2.4, 0.16, CFrame.new(0, 2.1, -1.9), "X", DARK, Enum.Material.Metal)
	for _, x in { -1.05, 1.05 } do
		cylinder(ctx, "Grip", 0.5, 0.24, CFrame.new(x, 2.1, -1.9), "X", SEAT, Enum.Material.Rubber)
	end
	paint(box(ctx, "NumberPlate", Vector3.new(1.0, 1.0, 0.12), CFrame.new(0, 1.5, -2.35) * CFrame.Angles(math.rad(-18), 0, 0), Color3.new(), Enum.Material.SmoothPlastic))
	lamp(ctx, "Headlight", CFrame.new(0, 1.45, -2.48) * CFrame.Angles(math.rad(-18), 0, 0), 0.5, HEAD, true)
	lamp(ctx, "Taillight", CFrame.new(0, 1.55, 3.85), 0.3, TAIL)
	for _, x in { -0.6, 0.6 } do
		box(ctx, "Footpeg", Vector3.new(0.5, 0.1, 0.18), CFrame.new(x, -0.2, 0.2), METAL, Enum.Material.Metal)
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
	paint(box(ctx, "Body", Vector3.new(6.2, 2.0, 11.4), CFrame.new(0, -0.1, 0), Color3.new(), Enum.Material.Metal))
	box(ctx, "Stripe", Vector3.new(6.24, 0.35, 11.44), CFrame.new(0, 0.55, 0), Color3.new(1, 1, 1))
	box(ctx, "Floor", Vector3.new(5.8, 0.2, 10.8), CFrame.new(0, -0.6, 0), Color3.fromRGB(40, 40, 42), Enum.Material.DiamondPlate)
	box(ctx, "Underbody", Vector3.new(5.4, 0.6, 11), CFrame.new(0, -1.35, 0), DARK, Enum.Material.Metal)
	-- hood (sloped front) and cowl
	paint(box(ctx, "Hood", Vector3.new(5.9, 0.7, 3.4), CFrame.new(0, 1.25, -3.9), Color3.new(), Enum.Material.Metal))
	paint(wedge(ctx, "HoodNose", Vector3.new(5.9, 0.7, 0.8), CFrame.new(0, 1.25, -6.0), Color3.new(), Enum.Material.Metal))
	box(ctx, "HoodVent", Vector3.new(2.4, 0.08, 1.4), CFrame.new(0, 1.62, -4.0), DARK, Enum.Material.Metal)
	-- grille with slots, headlights, bumper, winch
	box(ctx, "Grille", Vector3.new(5.0, 1.6, 0.25), CFrame.new(0, 0.3, -5.9), DARK, Enum.Material.Metal)
	for i = -3, 3 do
		box(ctx, "GrilleSlot", Vector3.new(0.18, 1.3, 0.1), CFrame.new(i * 0.55, 0.3, -6.04), Color3.fromRGB(70, 72, 76), Enum.Material.Metal)
	end
	for _, x in { -2.15, 2.15 } do
		cylinder(ctx, "HeadlightRing", 0.3, 1.25, CFrame.new(x, 0.55, -5.95), "Z", CHROME, Enum.Material.Metal)
		lamp(ctx, "Headlight", CFrame.new(x, 0.55, -6.1), 1.0, HEAD, true)
		lamp(ctx, "Indicator", CFrame.new(x, -0.2, -6.05), 0.35, AMBERL)
	end
	box(ctx, "Bumper", Vector3.new(7.0, 0.6, 0.7), CFrame.new(0, -0.85, -6.25), DARK, Enum.Material.Metal)
	cylinder(ctx, "Winch", 1.6, 0.6, CFrame.new(0, -0.45, -6.3), "X", DARK, Enum.Material.Metal)
	box(ctx, "RearBumper", Vector3.new(6.8, 0.6, 0.6), CFrame.new(0, -0.85, 6.0), DARK, Enum.Material.Metal)
	for _, x in { -2.8, 2.8 } do
		box(ctx, "Taillight", Vector3.new(0.6, 0.8, 0.15), CFrame.new(x, 0.2, 5.75), TAIL, Enum.Material.Neon)
	end
	-- fenders flaring out over each wheel, side steps
	for _, x in { -1, 1 } do
		for _, z in { -3.9, 3.9 } do
			paint(box(ctx, "Fender", Vector3.new(1.0, 0.25, 3.9), CFrame.new(x * 3.45, 0.55, z), Color3.new(), Enum.Material.Metal))
			paint(wedge(ctx, "FenderEnd", Vector3.new(1.0, 0.9, 0.6), CFrame.new(x * 3.45, 0.2, z - 2.2), Color3.new(), Enum.Material.Metal))
			paint(wedge(ctx, "FenderEnd", Vector3.new(1.0, 0.9, 0.6), CFrame.new(x * 3.45, 0.2, z + 2.2) * CFrame.Angles(0, math.rad(180), 0), Color3.new(), Enum.Material.Metal))
		end
		box(ctx, "Step", Vector3.new(0.7, 0.2, 3.4), CFrame.new(x * 3.4, -0.9, 0), DARK, Enum.Material.DiamondPlate)
		box(ctx, "Mirror", Vector3.new(0.15, 0.6, 0.8), CFrame.new(x * 3.55, 2.0, -2.1), DARK, Enum.Material.Metal)
	end
	-- windshield frame + glass, tilted back
	local ws = CFrame.new(0, 2.45, -2.25) * CFrame.Angles(math.rad(-12), 0, 0)
	box(ctx, "Windshield", Vector3.new(5.4, 1.8, 0.1), ws, GLASS, Enum.Material.Glass, { Transparency = 0.55 })
	box(ctx, "WindshieldFrame", Vector3.new(5.9, 0.25, 0.25), ws * CFrame.new(0, 1.0, 0), DARK, Enum.Material.Metal)
	for _, x in { -2.85, 2.85 } do
		box(ctx, "WindshieldPost", Vector3.new(0.25, 2.1, 0.25), ws * CFrame.new(x, 0, 0), DARK, Enum.Material.Metal)
	end
	-- dashboard + steering wheel
	box(ctx, "Dash", Vector3.new(5.6, 0.7, 0.8), CFrame.new(0, 1.0, -1.85), DARK, Enum.Material.SmoothPlastic)
	cylinder(ctx, "SteeringWheel", 0.12, 1.2, CFrame.new(-1.5, 1.55, -1.35) * CFrame.Angles(math.rad(-55), 0, 0), "Z", SEAT, Enum.Material.Rubber)
	-- roll cage
	for _, x in { -2.9, 2.9 } do
		for _, z in { 0.6, 4.6 } do
			cylinder(ctx, "RollPost", 3.4, 0.3, CFrame.new(x, 2.4, z), "Y", DARK, Enum.Material.Metal)
		end
		cylinder(ctx, "RollRail", 4.3, 0.3, CFrame.new(x, 4.1, 2.6), "Z", DARK, Enum.Material.Metal)
	end
	cylinder(ctx, "RollBar", 6.1, 0.3, CFrame.new(0, 4.1, 0.6), "X", DARK, Enum.Material.Metal)
	cylinder(ctx, "RollBar", 6.1, 0.3, CFrame.new(0, 4.1, 4.6), "X", DARK, Enum.Material.Metal)
	box(ctx, "LightBar", Vector3.new(3.0, 0.35, 0.4), CFrame.new(0, 4.45, 0.6), DARK, Enum.Material.Metal)
	for i = -1, 1 do
		lamp(ctx, "RoofLight", CFrame.new(i * 0.9, 4.45, 0.38), 0.32, HEAD)
	end
	-- spare tire on the tailgate, jerry cans
	cylinder(ctx, "SpareTire", 0.9, 2.6, CFrame.new(0, 0.7, 6.2), "Z", TIRE, Enum.Material.Rubber)
	cylinder(ctx, "SpareRim", 0.95, 1.4, CFrame.new(0, 0.7, 6.2), "Z", METAL, Enum.Material.Metal)
	for _, x in { -2.3, 2.3 } do
		box(ctx, "JerryCan", Vector3.new(0.5, 1.1, 0.9), CFrame.new(x, 1.3, 5.3), Color3.fromRGB(70, 90, 50), Enum.Material.Metal)
	end
	-- mounted gun on a pintle behind the cab
	cylinder(ctx, "GunPost", 2.0, 0.45, CFrame.new(0, 1.6, 4.0), "Y", DARK, Enum.Material.Metal)
	box(ctx, "GunShield", Vector3.new(2.4, 1.2, 0.15), CFrame.new(0, 3.0, 3.1), Color3.fromRGB(60, 62, 58), Enum.Material.DiamondPlate)
	local gun = box(ctx, "Gun", Vector3.new(0.6, 0.6, 2.0), CFrame.new(0, 3.0, 3.6), DARK, Enum.Material.Metal)
	cylinder(ctx, "GunBarrel", 2.0, 0.22, CFrame.new(0, 3.05, 2.0), "Z", DARK, Enum.Material.Metal)
	box(ctx, "AmmoBox", Vector3.new(0.5, 0.5, 0.6), CFrame.new(0.55, 2.8, 3.8), Color3.fromRGB(70, 90, 50), Enum.Material.Metal)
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
	-- flat-bottom aluminium hull
	paint(box(ctx, "Hull", Vector3.new(6.2, 0.5, 11), CFrame.new(0, -1.25, 0.5), Color3.new(), Enum.Material.Metal))
	for _, x in { -1, 1 } do
		paint(box(ctx, "HullSide", Vector3.new(0.35, 1.5, 11), CFrame.new(x * 3.05, -0.55, 0.5), Color3.new(), Enum.Material.Metal))
		box(ctx, "Stripe", Vector3.new(0.38, 0.3, 11), CFrame.new(x * 3.06, -0.1, 0.5), Color3.new(1, 1, 1))
		box(ctx, "Gunwale", Vector3.new(0.5, 0.15, 11), CFrame.new(x * 3.05, 0.25, 0.5), METAL, Enum.Material.Metal)
	end
	-- raked bow
	paint(wedge(ctx, "Bow", Vector3.new(6.2, 1.5, 2.6), CFrame.new(0, -0.55, -6.3) * CFrame.Angles(0, 0, math.pi), Color3.new(), Enum.Material.Metal))
	box(ctx, "Deck", Vector3.new(5.7, 0.15, 10.5), CFrame.new(0, -0.95, 0.5), Color3.fromRGB(70, 60, 50), Enum.Material.WoodPlanks)
	box(ctx, "BowDeck", Vector3.new(5.9, 0.12, 2.0), CFrame.new(0, 0.1, -5.0), Color3.fromRGB(70, 60, 50), Enum.Material.WoodPlanks)
	lamp(ctx, "Headlight", CFrame.new(0, 0.5, -6.2), 0.7, HEAD, true)
	-- raised driver chair on a stand
	box(ctx, "ChairStand", Vector3.new(1.4, 2.2, 1.4), CFrame.new(0, 0.2, 2.2), METAL, Enum.Material.Metal)
	box(ctx, "Stick", Vector3.new(0.15, 1.4, 0.15), CFrame.new(-0.9, 1.6, 1.5) * CFrame.Angles(math.rad(-15), 0, 0), DARK, Enum.Material.Metal)
	-- engine, fan cage, propeller, rudders
	box(ctx, "Engine", Vector3.new(2.0, 1.8, 2.2), CFrame.new(0, 0.2, 4.6), Color3.fromRGB(60, 60, 64), Enum.Material.Metal)
	cylinder(ctx, "Exhaust", 1.2, 0.3, CFrame.new(1.0, 1.2, 4.6), "Y", CHROME, Enum.Material.Metal)
	local cageCf = CFrame.new(0, 3.2, 5.9)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		box(ctx, "Cage", Vector3.new(1.65, 0.16, 0.16), cageCf * CFrame.Angles(0, 0, a) * CFrame.new(0, 3.05, 0), METAL, Enum.Material.Metal)
	end
	box(ctx, "CageBar", Vector3.new(6.2, 0.14, 0.14), cageCf * CFrame.new(0, 0, 0.35), METAL, Enum.Material.Metal)
	box(ctx, "CageBar", Vector3.new(0.14, 6.2, 0.14), cageCf * CFrame.new(0, 0, 0.35), METAL, Enum.Material.Metal)
	-- propeller on its own motor so the client can spin it
	local prop = Instance.new("Part")
	prop.Name = "PropHub"
	prop.Size = Vector3.new(0.5, 0.5, 0.5)
	prop.CFrame = cageCf
	prop.Color = DARK
	prop.Material = Enum.Material.Metal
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
		local blade = Instance.new("Part")
		blade.Name = "Blade"
		blade.Size = Vector3.new(5.2, 0.5, 0.12)
		blade.CFrame = cageCf * CFrame.Angles(0, 0, k * math.pi / 2) * CFrame.Angles(0.25, 0, 0)
		blade.Color = Color3.fromRGB(150, 110, 70)
		blade.Material = Enum.Material.Wood
		blade.CanCollide = false
		blade.Massless = true
		blade.Parent = ctx.Model
		local w = Instance.new("WeldConstraint")
		w.Part0 = prop
		w.Part1 = blade
		w.Parent = blade
	end
	for _, x in { -0.9, 0.9 } do
		box(ctx, "Rudder", Vector3.new(0.15, 3.2, 1.4), CFrame.new(x, 3.0, 7.0), DARK, Enum.Material.Metal)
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
	box(ctx, "FrameRail", Vector3.new(7.0, 1.0, 19.5), CFrame.new(0, -2.0, 0), DARK, Enum.Material.Metal)
	-- hood with grille, bull bar / ram
	paint(box(ctx, "Hood", Vector3.new(7.6, 2.6, 3.8), CFrame.new(0, -0.1, -8.2), Color3.new(), Enum.Material.Metal))
	paint(wedge(ctx, "HoodSlope", Vector3.new(7.6, 0.7, 3.8), CFrame.new(0, 1.55, -8.2), Color3.new(), Enum.Material.Metal))
	box(ctx, "Grille", Vector3.new(5.6, 2.0, 0.25), CFrame.new(0, -0.1, -10.15), DARK, Enum.Material.Metal)
	for i = -4, 4 do
		box(ctx, "GrilleBar", Vector3.new(5.6, 0.12, 0.1), CFrame.new(0, -0.1 + i * 0.22, -10.3), METAL, Enum.Material.Metal)
	end
	for _, x in { -3.2, 3.2 } do
		lamp(ctx, "Headlight", CFrame.new(x, 0.3, -10.15), 1.0, HEAD, true)
		lamp(ctx, "Indicator", CFrame.new(x, -0.6, -10.15), 0.4, AMBERL)
	end
	box(ctx, "Ram", Vector3.new(9.4, 0.5, 0.6), CFrame.new(0, -1.2, -10.8), METAL, Enum.Material.DiamondPlate)
	box(ctx, "Ram", Vector3.new(9.4, 0.5, 0.6), CFrame.new(0, 0.4, -10.8), METAL, Enum.Material.DiamondPlate)
	for _, x in { -4.4, -1.5, 1.5, 4.4 } do
		box(ctx, "RamPost", Vector3.new(0.5, 2.4, 0.5), CFrame.new(x, -0.4, -10.8), METAL, Enum.Material.Metal)
	end
	-- cab
	-- hollow cab: tall enough that seated riders sit fully inside under the roof
	local CAB_Z, CAB_L = -4.0, 4.8
	paint(box(ctx, "CabFloor", Vector3.new(8.4, 0.4, CAB_L), CFrame.new(0, -0.2, CAB_Z), Color3.new(), Enum.Material.Metal))
	paint(box(ctx, "CabRoof", Vector3.new(8.7, 0.4, CAB_L + 0.3), CFrame.new(0, 6.0, CAB_Z), Color3.new(), Enum.Material.Metal))
	paint(box(ctx, "CabBack", Vector3.new(8.4, 6.2, 0.3), CFrame.new(0, 2.9, CAB_Z + CAB_L / 2 - 0.15), Color3.new(), Enum.Material.Metal))
	box(ctx, "RearWindow", Vector3.new(4.0, 1.6, 0.08), CFrame.new(0, 4.1, CAB_Z + CAB_L / 2 + 0.03), GLASS, Enum.Material.Glass, { Transparency = 0.4 })
	paint(box(ctx, "Firewall", Vector3.new(8.4, 2.4, 0.3), CFrame.new(0, 1.0, CAB_Z - CAB_L / 2 + 0.15), Color3.new(), Enum.Material.Metal))
	box(ctx, "Windshield", Vector3.new(7.8, 3.6, 0.12), CFrame.new(0, 4.0, CAB_Z - CAB_L / 2 + 0.2) * CFrame.Angles(math.rad(-6), 0, 0), GLASS, Enum.Material.Glass, { Transparency = 0.55 })
	box(ctx, "Dash", Vector3.new(7.8, 0.7, 1.0), CFrame.new(0, 1.9, CAB_Z - CAB_L / 2 + 0.8), DARK, Enum.Material.SmoothPlastic)
	cylinder(ctx, "SteeringColumn", 1.0, 0.22, CFrame.new(-1.9, 2.0, CAB_Z - CAB_L / 2 + 1.5) * CFrame.Angles(math.rad(-50), 0, 0), "Y", DARK, Enum.Material.Metal)
	cylinder(ctx, "SteeringWheel", 0.15, 1.5, CFrame.new(-1.9, 2.35, CAB_Z - CAB_L / 2 + 1.75) * CFrame.Angles(math.rad(-40), 0, 0), "Z", DARK, Enum.Material.SmoothPlastic)
	for _, x in { -1, 1 } do
		paint(box(ctx, "Door", Vector3.new(0.3, 2.6, CAB_L), CFrame.new(x * 4.2, 0.9, CAB_Z), Color3.new(), Enum.Material.Metal))
		box(ctx, "Stripe", Vector3.new(0.36, 0.5, CAB_L - 0.4), CFrame.new(x * 4.2, 0.4, CAB_Z), Color3.new(1, 1, 1))
		box(ctx, "DoorHandle", Vector3.new(0.12, 0.2, 0.7), CFrame.new(x * 4.4, 1.7, CAB_Z + 0.9), CHROME, Enum.Material.Metal)
		for _, z in { CAB_Z - CAB_L / 2 + 0.2, CAB_Z + CAB_L / 2 - 0.2 } do
			paint(box(ctx, "Pillar", Vector3.new(0.35, 3.8, 0.4), CFrame.new(x * 4.2, 4.1, z), Color3.new(), Enum.Material.Metal))
		end
		box(ctx, "SideWindow", Vector3.new(0.1, 3.6, CAB_L - 0.8), CFrame.new(x * 4.2, 4.0, CAB_Z), GLASS, Enum.Material.Glass, { Transparency = 0.55 })
		box(ctx, "MirrorArm", Vector3.new(1.0, 0.15, 0.15), CFrame.new(x * 4.8, 2.9, CAB_Z - CAB_L / 2 + 0.4), DARK, Enum.Material.Metal)
		box(ctx, "Mirror", Vector3.new(0.2, 1.1, 0.6), CFrame.new(x * 5.3, 2.9, CAB_Z - CAB_L / 2 + 0.4), DARK, Enum.Material.Metal)
		cylinder(ctx, "Stack", 5.2, 0.5, CFrame.new(x * 3.9, 5.4, -1.2), "Y", CHROME, Enum.Material.Metal)
		box(ctx, "Step", Vector3.new(0.9, 0.25, 2.0), CFrame.new(x * 4.55, -1.6, CAB_Z), DARK, Enum.Material.DiamondPlate)
		box(ctx, "ArmorPlate", Vector3.new(0.3, 1.8, 10.5), CFrame.new(x * 4.35, -0.6, 4.2), Color3.fromRGB(70, 72, 70), Enum.Material.DiamondPlate)
	end
	box(ctx, "RoofLightBar", Vector3.new(5.0, 0.4, 0.6), CFrame.new(0, 6.4, CAB_Z - CAB_L / 2 + 0.5), DARK, Enum.Material.Metal)
	for i = -2, 2 do
		lamp(ctx, "RoofLight", CFrame.new(i * 0.9, 6.4, CAB_Z - CAB_L / 2 + 0.15), 0.35, AMBERL)
	end
	-- armored cargo bed with cage
	box(ctx, "BedFloor", Vector3.new(8.4, 0.6, 11.4), CFrame.new(0, -1.1, 4.2), Color3.fromRGB(70, 72, 70), Enum.Material.DiamondPlate)
	for _, x in { -1, 1 } do
		paint(box(ctx, "BedWall", Vector3.new(0.4, 2.2, 11.4), CFrame.new(x * 4.0, 0.3, 4.2), Color3.new(), Enum.Material.Metal))
	end
	paint(box(ctx, "Tailgate", Vector3.new(8.4, 2.2, 0.4), CFrame.new(0, 0.3, 9.7), Color3.new(), Enum.Material.Metal))
	for _, z in { -1.2, 1.8, 4.8, 7.8 } do
		for _, x in { -3.9, 3.9 } do
			cylinder(ctx, "CageBar", 3.6, 0.22, CFrame.new(x, 3.2, 4.2 + z - 1.5), "Y", METAL, Enum.Material.Metal)
		end
		cylinder(ctx, "CageBar", 7.8, 0.22, CFrame.new(0, 5.0, 4.2 + z - 1.5), "X", METAL, Enum.Material.Metal)
	end
	for _, x in { -2.5, 2.5 } do
		box(ctx, "Taillight", Vector3.new(1.0, 0.6, 0.15), CFrame.new(x, -0.4, 9.95), TAIL, Enum.Material.Neon)
	end
	for _, x in { -1, 1 } do
		for i, z in { -7.4, 2.6, 6.8 } do
			local name = "Wheel" .. (if i == 1 then "F" elseif i == 2 then "M" else "R") .. (if x < 0 then "L" else "R")
			wheel(ctx, name, Vector3.new(x * 4.3, wy, z), R, 1.5, x)
		end
		paint(box(ctx, "Fender", Vector3.new(1.4, 0.3, 4.8), CFrame.new(x * 4.4, 0.0, -7.4), Color3.new(), Enum.Material.Metal))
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
				p.Color = if stripe == "Hazard" then Color3.fromRGB(255, 200, 0) elseif stripe == "Chronos" then Color3.fromRGB(255, 122, 26) else Color3.new(1, 1, 1)
			end
		end
	end
end

return VehicleBuilder
