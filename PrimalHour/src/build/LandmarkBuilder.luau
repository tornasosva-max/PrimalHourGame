-- LandmarkBuilder: one archetype per landmark Kind (see Config.Landmarks).
-- Each landmark is a Model named by Id with attribute LandmarkId and an
-- invisible "Anchor" part at its center (used by discovery + fly-bys).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Landmarks = require(ReplicatedStorage.Shared.Config.Landmarks)
local Kit = require(script.Parent.Kit)
local Flora = require(script.Parent.Flora)
local Part, Beam = Kit.Part, Kit.Beam

local LandmarkBuilder = {}

local ORANGE = Color3.fromRGB(255, 122, 26)
local METAL = Color3.fromRGB(96, 100, 104)
local RUST = Color3.fromRGB(120, 70, 40)
local STONE = Color3.fromRGB(130, 124, 112)

local function light(parent: Instance, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Parent = parent
	return l
end

local kinds: { [string]: (Model, Vector3, Random) -> () } = {}

-- A Victorian clock tower that came through a time rift and landed crooked in the jungle:
-- stone plinth, brick shaft with stone quoins and cornices, arched windows, four clock faces
-- (hands run backwards), an open belfry with a bronze bell, a copper roof, spire and vane.
kinds.Clocktower = function(m, g, rng)
	local tilt = CFrame.Angles(math.rad(6), 0, math.rad(4))
	local base = CFrame.new(g) * tilt
	local BRICK = Color3.fromRGB(128, 84, 66)
	local BRICK_DARK = Color3.fromRGB(104, 68, 54)
	local STONEL = Color3.fromRGB(176, 168, 150)
	local COPPER = Color3.fromRGB(78, 132, 112)
	local BRONZE = Color3.fromRGB(150, 112, 56)
	local CREAM = Color3.fromRGB(236, 226, 196)
	local IVY = Color3.fromRGB(58, 98, 42)
	local function p(name, cf, size, color, mat, extra)
		local props = { Name = name, CFrame = base * cf, Size = size, Color = color, Material = mat, Parent = m }
		if extra then
			for k, v in extra do
				props[k] = v
			end
		end
		return Part(props)
	end
	local function d(name, cf, size, color, mat, extra)
		local e = extra or {}
		e.CanCollide = false
		e.CanQuery = false
		return p(name, cf, size, color, mat, e)
	end
	-- the four faces of a square body: yaw for each side
	local SIDES = { 0, math.pi / 2, math.pi, -math.pi / 2 }

	-- plinth (sunk into the ground) + steps
	p("Plinth", CFrame.new(0, 0.5, 0), Vector3.new(17, 7, 17), STONEL, Enum.Material.Slate)
	p("PlinthCap", CFrame.new(0, 4.2, 0), Vector3.new(17.6, 0.8, 17.6), STONEL, Enum.Material.Slate)
	p("Step", CFrame.new(0, 1.5, -10), Vector3.new(7, 1, 3), STONEL, Enum.Material.Slate)
	p("Door", CFrame.new(0, 8, -5.62), Vector3.new(3.6, 6.4, 0.3), Color3.fromRGB(70, 46, 32), Enum.Material.WoodPlanks)
	d("DoorArch", CFrame.new(0, 11.5, -5.7), Vector3.new(4.4, 0.8, 0.4), STONEL, Enum.Material.Slate)
	-- shaft
	p("Shaft", CFrame.new(0, 21.5, 0), Vector3.new(11, 34, 11), BRICK, Enum.Material.Brick)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			p("Quoin", CFrame.new(sx * 5.3, 21.5, sz * 5.3), Vector3.new(1.6, 34.2, 1.6), STONEL, Enum.Material.Slate)
		end
	end
	for _, y in { 14, 27 } do
		p("Cornice", CFrame.new(0, y, 0), Vector3.new(12.2, 0.8, 12.2), STONEL, Enum.Material.Slate)
	end
	-- arched windows on every side, two levels
	for _, yaw in SIDES do
		local face = CFrame.Angles(0, yaw, 0) * CFrame.new(0, 0, -5.55)
		for _, y in { 10, 21 } do
			d("Window", face * CFrame.new(0, y, 0), Vector3.new(1.8, 4.2, 0.2), Color3.fromRGB(24, 22, 26), Enum.Material.Glass, { Reflectance = 0.2 })
			d("WindowArch", face * CFrame.new(0, y + 2.4, -0.05), Vector3.new(2.6, 0.7, 0.3), STONEL, Enum.Material.Slate)
			d("WindowSill", face * CFrame.new(0, y - 2.3, -0.2), Vector3.new(2.8, 0.35, 0.6), STONEL, Enum.Material.Slate)
		end
	end
	-- clock stage
	p("ClockStage", CFrame.new(0, 45, 0), Vector3.new(13, 13, 13), BRICK_DARK, Enum.Material.Brick)
	p("StageBase", CFrame.new(0, 38.6, 0), Vector3.new(14.2, 1, 14.2), STONEL, Enum.Material.Slate)
	p("StageTop", CFrame.new(0, 51.9, 0), Vector3.new(15, 1.2, 15), STONEL, Enum.Material.Slate)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			p("StageQuoin", CFrame.new(sx * 6.3, 45, sz * 6.3), Vector3.new(1.4, 13, 1.4), STONEL, Enum.Material.Slate)
		end
	end
	for _, yaw in SIDES do
		local face = CFrame.Angles(0, yaw, 0) * CFrame.new(0, 45, -6.55)
		local disc = face * CFrame.Angles(0, math.rad(90), 0) -- cylinder axis (X) points out of the face
		d("DialRing", disc, Vector3.new(0.5, 10.6, 10.6), BRONZE, Enum.Material.Metal, { Shape = Enum.PartType.Cylinder })
		d("Dial", face * CFrame.new(0, 0, -0.2) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(0.3, 9.4, 9.4), CREAM, Enum.Material.SmoothPlastic, { Shape = Enum.PartType.Cylinder })
		for h = 0, 11 do
			local a = h / 12 * math.pi * 2
			local big = h % 3 == 0
			d("HourMark", face * CFrame.new(math.sin(a) * 3.9, math.cos(a) * 3.9, -0.4) * CFrame.Angles(0, 0, -a), Vector3.new(if big then 0.45 else 0.25, if big then 1.1 else 0.7, 0.1), Color3.fromRGB(30, 26, 22), Enum.Material.SmoothPlastic)
		end
		d("HourHand", face * CFrame.new(0, 1.0, -0.5) * CFrame.Angles(0, 0, math.rad(-60)) * CFrame.new(0, 0.3, 0), Vector3.new(0.5, 2.6, 0.12), Color3.fromRGB(20, 18, 16), Enum.Material.Metal)
		-- minute hand: the client spins it backwards around a point 1.6 below its centre
		local hand = d("ClockHand", face * CFrame.new(0, 1.6, -0.6), Vector3.new(0.35, 3.8, 0.12), Color3.fromRGB(20, 18, 16), Enum.Material.Metal)
		CollectionService:AddTag(hand, "BackwardClockHand")
		d("HandCap", face * CFrame.new(0, 0, -0.7) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(0.2, 0.8, 0.8), BRONZE, Enum.Material.Metal, { Shape = Enum.PartType.Cylinder })
	end
	-- open belfry: corner pillars, arches, a bell
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			p("BelfryPillar", CFrame.new(sx * 5.8, 57, sz * 5.8), Vector3.new(2, 9, 2), STONEL, Enum.Material.Slate)
		end
	end
	for _, yaw in SIDES do
		p("BelfryArch", CFrame.Angles(0, yaw, 0) * CFrame.new(0, 61, -5.8), Vector3.new(13.6, 1.4, 1.6), STONEL, Enum.Material.Slate)
		d("BelfryRail", CFrame.Angles(0, yaw, 0) * CFrame.new(0, 54, -5.8), Vector3.new(9.6, 0.4, 0.4), Color3.fromRGB(40, 36, 32), Enum.Material.Metal)
	end
	p("BelfryFloor", CFrame.new(0, 52.6, 0), Vector3.new(13, 0.4, 13), Color3.fromRGB(90, 70, 52), Enum.Material.WoodPlanks)
	d("BellBeam", CFrame.new(0, 60, 0), Vector3.new(11, 0.8, 0.8), Color3.fromRGB(80, 60, 40), Enum.Material.Wood)
	d("Bell", CFrame.new(0, 57.6, 0), Vector3.new(4, 4, 4), BRONZE, Enum.Material.Metal, { Shape = Enum.PartType.Ball })
	d("BellLip", CFrame.new(0, 55.9, 0) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(0.6, 4.6, 4.6), BRONZE, Enum.Material.Metal, { Shape = Enum.PartType.Cylinder })
	local lantern = d("Lantern", CFrame.new(0, 54.2, 0), Vector3.new(0.6, 0.6, 0.6), Color3.fromRGB(255, 180, 90), Enum.Material.Neon, { Shape = Enum.PartType.Ball })
	light(lantern, Color3.fromRGB(255, 170, 80), 26, 1.4)
	-- copper roof in three tiers + spire, finial and a weathervane
	p("RoofEave", CFrame.new(0, 62.2, 0), Vector3.new(15.4, 1, 15.4), COPPER, Enum.Material.CorrodedMetal)
	for i, s in { 12.5, 9, 5.5 } do
		p("RoofTier", CFrame.new(0, 62.2 + i * 2.6, 0) * CFrame.Angles(0, math.rad(i * 4), 0), Vector3.new(s, 2.6, s), COPPER, Enum.Material.CorrodedMetal)
	end
	Beam(base * Vector3.new(0, 70, 0), base * Vector3.new(0, 80, 0), 0.7, { Name = "Spire", Color = Color3.fromRGB(40, 40, 38), Material = Enum.Material.Metal, CanCollide = false, Parent = m })
	d("Finial", CFrame.new(0, 80.4, 0), Vector3.new(1.4, 1.4, 1.4), BRONZE, Enum.Material.Metal, { Shape = Enum.PartType.Ball })
	d("VaneArrow", CFrame.new(0, 78, 0) * CFrame.Angles(0, math.rad(35), 0), Vector3.new(0.2, 0.3, 5), Color3.fromRGB(40, 40, 38), Enum.Material.Metal)
	d("VaneTail", CFrame.new(0, 78, 0) * CFrame.Angles(0, math.rad(35), 0) * CFrame.new(0, 0.5, 2.2), Vector3.new(0.1, 1.4, 1.4), Color3.fromRGB(40, 40, 38), Enum.Material.Metal)
	-- ivy climbing two faces
	for _, yaw in { 0, math.pi / 2 } do
		local face = CFrame.Angles(0, yaw, 0) * CFrame.new(0, 0, -5.62)
		for k = 1, 6 do
			local x = rng:NextNumber(-4.5, 4.5)
			local len = rng:NextNumber(8, 22)
			d("Ivy", face * CFrame.new(x, 4 + len / 2, 0), Vector3.new(rng:NextNumber(0.8, 1.8), len, 0.3), IVY, Enum.Material.LeafyGrass)
			if k % 2 == 0 then
				d("IvyLeaves", face * CFrame.new(x, 4 + len, -0.1), Vector3.new(2.6, 1.8, 0.5), IVY, Enum.Material.LeafyGrass)
			end
		end
	end
	-- a chunk knocked out of one corner + rubble round the base
	d("Gash", CFrame.new(5.2, 32, -5.2) * CFrame.Angles(0, math.rad(45), 0), Vector3.new(2.6, 4, 2.6), Color3.fromRGB(40, 28, 24), Enum.Material.Brick)
	for _ = 1, 10 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(10, 18)
		local s = rng:NextNumber(0.8, 2)
		Part({ Name = "FallenBrick", Size = Vector3.new(s * 1.8, s * 0.8, s), CFrame = CFrame.new(g + Vector3.new(math.cos(a) * r, s * 0.3, math.sin(a) * r)) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6.28), rng:NextNumber(-0.4, 0.4)), Color = if rng:NextNumber() < 0.6 then BRICK else STONEL, Material = Enum.Material.Brick, Parent = m })
	end
	for _ = 1, 4 do
		Flora.Fern(m, g + Vector3.new(rng:NextNumber(-12, 12), 0, rng:NextNumber(-12, 12)), rng)
	end
end

kinds.Bonefield = function(m, g, rng)
	for _ = 1, 6 do
		local p = g + Vector3.new(rng:NextNumber(-30, 30), 0, rng:NextNumber(-30, 30))
		Flora.Bones(m, Kit.Ground(p.X, p.Z), rng, rng:NextNumber(0.8, 1.6))
	end
end

kinds.Mast = function(m, g)
	for i = 0, 2 do
		local a = i * math.pi * 2 / 3
		Beam(g + Vector3.new(math.cos(a) * 6, -1, math.sin(a) * 6), g + Vector3.new(0, 80, 0), 1, { Name = "Strut", Color = METAL, Material = Enum.Material.Metal, Parent = m })
	end
	for _, h in { 30, 55 } do
		Part({ Name = "Dish", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 8, 8), CFrame = CFrame.new(g + Vector3.new(3, h, 0)) * CFrame.Angles(0, 0.6, 0.3), Color = Color3.fromRGB(200, 200, 196), Material = Enum.Material.Metal, Parent = m })
	end
	-- nest of sticks at the top
	for i = 1, 10 do
		local a = i / 10 * math.pi * 2
		Beam(g + Vector3.new(math.cos(a) * 4, 79, math.sin(a) * 4), g + Vector3.new(math.cos(a + 1) * 4, 80, math.sin(a + 1) * 4), 0.6, { Name = "Stick", Color = Color3.fromRGB(100, 76, 50), Material = Enum.Material.Wood, Parent = m })
	end
	local b = Part({ Name = "Beacon", Shape = Enum.PartType.Ball, Size = Vector3.new(2, 2, 2), CFrame = CFrame.new(g + Vector3.new(0, 82, 0)), Color = ORANGE, Material = Enum.Material.Neon, Parent = m })
	light(b, ORANGE, 24, 2)
end

kinds.FernCathedral = function(m, g, rng)
	for i = 1, 9 do
		local a = i / 9 * math.pi * 2
		local p = g + Vector3.new(math.cos(a) * 22, 0, math.sin(a) * 22)
		Flora.Fern(m, Kit.Ground(p.X, p.Z), rng, rng:NextNumber(3.5, 5))
	end
	Flora.Fern(m, g, rng, 6)
end

kinds.Rover = function(m, g)
	local cf = CFrame.new(g + Vector3.new(0, 2, 0)) * CFrame.Angles(math.rad(12), math.rad(30), math.rad(-18))
	Part({ Name = "Hull", Size = Vector3.new(10, 5, 18), CFrame = cf, Color = Color3.fromRGB(200, 200, 190), Material = Enum.Material.Metal, Parent = m })
	Part({ Name = "Stripe", Size = Vector3.new(10.2, 1.2, 18.2), CFrame = cf * CFrame.new(0, 0.5, 0), Color = ORANGE, Material = Enum.Material.SmoothPlastic, Parent = m })
	Part({ Name = "Cab", Size = Vector3.new(8, 4, 6), CFrame = cf * CFrame.new(0, 4.5, -5), Color = Color3.fromRGB(60, 80, 90), Material = Enum.Material.Glass, Transparency = 0.3, Parent = m })
	for _, x in { -5.5, 5.5 } do
		for _, z in { -6, 0, 6 } do
			Part({ Name = "Wheel", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2, 4.5, 4.5), CFrame = cf * CFrame.new(x, -2.2, z), Color = Color3.fromRGB(30, 30, 30), Material = Enum.Material.Rubber, Parent = m })
		end
	end
	local sign = Part({ Name = "Logo", Size = Vector3.new(0.3, 3, 8), CFrame = cf * CFrame.new(5.2, 0, 2), Color = Color3.fromRGB(200, 200, 190), Parent = m })
	Kit.Sign(sign, Enum.NormalId.Right, "CHRONOS ROVER 2")
end

kinds.Weir = function(m, g, rng)
	for i = -6, 6 do
		local p = g + Vector3.new(i * 7, 0, 0)
		local y = Kit.GroundY(p.X, p.Z)
		Part({ Name = "Block", Size = Vector3.new(6.6, 8, 6.6), CFrame = CFrame.new(p.X, y + 2, p.Z) * CFrame.Angles(0, 0, rng:NextNumber(-0.05, 0.05)), Color = Color3.fromRGB(150, 160, 150), Material = Enum.Material.Granite, Parent = m })
	end
end

kinds.TitanSkeleton = function(m, g, rng)
	Flora.Bones(m, g, rng, 4.2)
end

kinds.Chimney = function(m, g)
	for i = 0, 6 do
		local r = 9 - i
		Part({ Name = "Chimney", Shape = Enum.PartType.Cylinder, Size = Vector3.new(5, r * 2, r * 2), CFrame = CFrame.new(g + Vector3.new(0, i * 5, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(50, 44, 40), Material = Enum.Material.Basalt, Parent = m })
	end
	local vent = Part({ Name = "Vent", Size = Vector3.new(3, 1, 3), CFrame = CFrame.new(g + Vector3.new(0, 34, 0)), Transparency = 1, CanCollide = false, Parent = m })
	CollectionService:AddTag(vent, "MethaneVent")
end

kinds.DigSite = function(m, g, rng)
	for i = 1, 4 do
		local a = i * math.pi / 2
		Beam(g + Vector3.new(math.cos(a) * 12, 0, math.sin(a) * 12), g + Vector3.new(math.cos(a) * 12, 6, math.sin(a) * 12), 0.5, { Name = "Stake", Color = Color3.fromRGB(110, 90, 60), Material = Enum.Material.Wood, Parent = m })
	end
	for i = 1, 4 do
		local a = i * math.pi / 2
		Kit.Plank(g + Vector3.new(math.cos(a) * 12, 5, math.sin(a) * 12), g + Vector3.new(math.cos(a + math.pi / 2) * 12, 5, math.sin(a + math.pi / 2) * 12), 0.2, 0.4, { Name = "Tape", Color = Color3.fromRGB(255, 200, 0), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })
	end
	Part({ Name = "Crate", Size = Vector3.new(4, 3, 6), CFrame = CFrame.new(g + Vector3.new(6, 0.5, 4)) * CFrame.Angles(0.3, 0.5, 0.2), Color = Color3.fromRGB(110, 96, 60), Material = Enum.Material.WoodPlanks, Parent = m })
	Part({ Name = "Shovel", Size = Vector3.new(0.4, 6, 0.4), CFrame = CFrame.new(g + Vector3.new(-3, 1, -2)) * CFrame.Angles(0.6, 0, 0.3), Color = METAL, Material = Enum.Material.Metal, Parent = m })
	Flora.Bones(m, g + Vector3.new(0, -1.5, 0), rng, 0.9)
end

kinds.NestCliff = function(m, g, rng)
	for _ = 1, 5 do
		local p = g + Vector3.new(rng:NextNumber(-25, 25), 0, rng:NextNumber(-25, 25))
		local pg = Kit.Ground(p.X, p.Z)
		for i = 1, 8 do
			local a = i / 8 * math.pi * 2
			Beam(pg + Vector3.new(math.cos(a) * 3, 0.5, math.sin(a) * 3), pg + Vector3.new(math.cos(a + 0.9) * 3, 0.8, math.sin(a + 0.9) * 3), 0.5, { Name = "Stick", Color = Color3.fromRGB(110, 84, 56), Material = Enum.Material.Wood, Parent = m })
		end
	end
	Part({ Name = "Spire", Size = Vector3.new(12, 50, 12), CFrame = CFrame.new(g + Vector3.new(0, 20, 0)) * CFrame.Angles(0, 0.4, 0.05), Color = Color3.fromRGB(176, 88, 56), Material = Enum.Material.Sandstone, Parent = m })
end

kinds.Bridges = function(m, g, rng)
	for b = 1, 3 do
		local a = rng:NextNumber(0, math.pi)
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local center = g + Vector3.new((b - 2) * 22, 0, rng:NextNumber(-10, 10))
		local p0 = center - dir * 22
		local p1 = center + dir * 22
		local y = math.max(Kit.GroundY(p0.X, p0.Z), Kit.GroundY(p1.X, p1.Z), Kit.GroundY(center.X, center.Z)) + 4
		local a0, a1 = Vector3.new(p0.X, y, p0.Z), Vector3.new(p1.X, y, p1.Z)
		for _, end_ in { a0, a1 } do
			for _, side in { -1, 1 } do
				local off = Vector3.new(-dir.Z, 0, dir.X) * side * 2.2
				Beam(end_ + off - Vector3.new(0, 12, 0), end_ + off + Vector3.new(0, 4, 0), 0.6, { Name = "Pole", Color = Color3.fromRGB(110, 84, 56), Material = Enum.Material.Wood, Parent = m })
			end
		end
		local broken = b == 2
		local planks = 14
		for i = 0, planks - 1 do
			if broken and i >= 6 and i <= 8 then
				continue
			end
			local t = (i + 0.5) / planks
			local sag = math.sin(t * math.pi) * 3
			local p = a0:Lerp(a1, t) - Vector3.new(0, sag, 0)
			Part({ Name = "Plank", Size = Vector3.new(4.2, 0.4, 2.6), CFrame = CFrame.lookAt(p, p + dir) * CFrame.Angles(0, 0, 0), Color = Color3.fromRGB(130, 100, 66), Material = Enum.Material.WoodPlanks, Parent = m })
		end
		for _, side in { -1, 1 } do
			local off = Vector3.new(-dir.Z, 0, dir.X) * side * 2.2 + Vector3.new(0, 2.5, 0)
			Kit.Plank(a0 + off, a1 + off - Vector3.new(0, 2, 0), 0.25, 0.25, { Name = "Rope", Color = Color3.fromRGB(170, 150, 110), Material = Enum.Material.Fabric, CanCollide = false, Parent = m })
		end
	end
end

kinds.Arch = function(m, g)
	for i = 0, 10 do
		local a = i / 10 * math.pi
		local p = g + Vector3.new(math.cos(a) * 28, math.sin(a) * 30, 0)
		Part({ Name = "ArchStone", Size = Vector3.new(10, 9, 12), CFrame = CFrame.new(p) * CFrame.Angles(0, 0, a), Color = Color3.fromRGB(176, 88, 56), Material = Enum.Material.Sandstone, Parent = m })
	end
end

kinds.Beacon = function(m, g)
	Part({ Name = "Base", Size = Vector3.new(6, 2, 6), CFrame = CFrame.new(g + Vector3.new(0, 1, 0)), Color = METAL, Material = Enum.Material.DiamondPlate, Parent = m })
	Part({ Name = "Pole", Size = Vector3.new(1, 18, 1), CFrame = CFrame.new(g + Vector3.new(0, 11, 0)), Color = METAL, Material = Enum.Material.Metal, Parent = m })
	local b = Part({ Name = "Light", Shape = Enum.PartType.Ball, Size = Vector3.new(2.4, 2.4, 2.4), CFrame = CFrame.new(g + Vector3.new(0, 21, 0)), Color = ORANGE, Material = Enum.Material.Neon, Parent = m })
	light(b, ORANGE, 40, 3)
	CollectionService:AddTag(b, "BlinkingBeacon")
	Part({ Name = "Crate", Size = Vector3.new(3, 3, 5), CFrame = CFrame.new(g + Vector3.new(5, 1.5, 3)), Color = Color3.fromRGB(70, 80, 60), Material = Enum.Material.Metal, Parent = m })
end

kinds.Grove = function(m, g, rng)
	for _ = 1, 16 do
		local p = g + Vector3.new(rng:NextNumber(-26, 26), 0, rng:NextNumber(-26, 26))
		Flora.GlowFungus(m, Kit.Ground(p.X, p.Z), rng, rng:NextNumber(1.5, 3.5))
	end
end

kinds.Ruin = function(m, g, rng)
	local tilt = CFrame.Angles(math.rad(-5), 0.3, math.rad(7))
	local base = CFrame.new(g + Vector3.new(0, -3, 0)) * tilt
	for _, w in { { 0, -12, 30, 1 }, { -15, 0, 1, 24 }, { 15, 0, 1, 24 } } do
		Part({ Name = "Wall", Size = Vector3.new(w[3], 12, w[4]), CFrame = base * CFrame.new(w[1], 6, w[2]), Color = Color3.fromRGB(70, 80, 60), Material = Enum.Material.CorrodedMetal, Parent = m })
	end
	local sign = Part({ Name = "Sign", Size = Vector3.new(16, 3, 0.4), CFrame = base * CFrame.new(0, 13, -12.5), Color = RUST, Material = Enum.Material.CorrodedMetal, Parent = m })
	Kit.Sign(sign, Enum.NormalId.Front, "CHRONOS OUTPOST 7", ORANGE, Color3.fromRGB(60, 40, 30))
	for _ = 1, 4 do
		Flora.GlowFungus(m, g + Vector3.new(rng:NextNumber(-12, 12), 0, rng:NextNumber(-12, 12)), rng, 1.5)
	end
end

kinds.Hollow = function(m, g, rng)
	for i = 1, 10 do
		local a = i / 10 * math.pi * 2
		local p = g + Vector3.new(math.cos(a) * 20, 0, math.sin(a) * 20)
		Flora.DeadTree(m, Kit.Ground(p.X, p.Z), rng)
	end
	Part({ Name = "Totem", Size = Vector3.new(3, 9, 3), CFrame = CFrame.new(g + Vector3.new(0, 4, 0)), Color = Color3.fromRGB(60, 56, 50), Material = Enum.Material.Slate, Parent = m })
	local eye = Part({ Name = "Eye", Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.4, 1.4), CFrame = CFrame.new(g + Vector3.new(0, 8, -1.6)), Color = Color3.fromRGB(180, 255, 140), Material = Enum.Material.Neon, Parent = m })
	light(eye, Color3.fromRGB(180, 255, 140), 18, 1.5)
end

kinds.LavaFall = function(m, g, rng)
	-- a chunky stacked-rock cliff (v103: was one flat block)
	local ROCK = { Color3.fromRGB(84, 50, 50), Color3.fromRGB(70, 44, 48), Color3.fromRGB(98, 60, 56) }
	for _, b in {
		{ -9, 8, 14, 16, 18, 14 }, { 9, 8, 14, 16, 18, 14 }, { -7, 22, 15, 13, 14, 12 }, { 7, 22, 15, 13, 14, 12 },
		{ 0, 33, 16, 16, 10, 12 }, { -11, 2, 8, 10, 8, 10 }, { 12, 2, 8, 10, 8, 10 },
	} do
		Part({ Name = "Cliff", Size = Vector3.new(b[4], b[5], b[6]), CFrame = CFrame.new(g + Vector3.new(b[1], b[2], b[3])) * CFrame.Angles(rng:NextNumber(-0.12, 0.12), rng:NextNumber(-0.3, 0.3), rng:NextNumber(-0.12, 0.12)), Color = ROCK[rng:NextInteger(1, #ROCK)], Material = Enum.Material.Basalt, Parent = m })
	end
	Part({ Name = "Lip", Size = Vector3.new(10, 1.5, 6), CFrame = CFrame.new(g + Vector3.new(0, 38.5, 8)), Color = Color3.fromRGB(255, 92, 18), Material = Enum.Material.Neon, CanCollide = false, Parent = m })
	local fall = Part({ Name = "LavaFall", Size = Vector3.new(8, 38, 1), CFrame = CFrame.new(g + Vector3.new(0, 19, 5.4)), Color = Color3.fromRGB(255, 110, 20), Material = Enum.Material.Neon, CanCollide = false, Parent = m })
	CollectionService:AddTag(fall, "Lava")
	local pool = Part({ Name = "LavaPool", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 18, 18), CFrame = CFrame.new(g + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(255, 90, 20), Material = Enum.Material.Neon, CanCollide = false, Parent = m })
	CollectionService:AddTag(pool, "Lava")
	light(fall, Color3.fromRGB(255, 120, 40), 60, 4)
end

kinds.Obsidian = function(m, g, rng)
	for _ = 1, 14 do
		local p = g + Vector3.new(rng:NextNumber(-24, 24), 0, rng:NextNumber(-24, 24))
		Flora.Obsidian(m, Kit.Ground(p.X, p.Z), rng)
	end
end

kinds.Shelter = function(m, g)
	Part({ Name = "Dome", Shape = Enum.PartType.Ball, Size = Vector3.new(20, 14, 20), CFrame = CFrame.new(g), Color = Color3.fromRGB(150, 146, 136), Material = Enum.Material.Concrete, Parent = m })
	local door = Part({ Name = "Door", Size = Vector3.new(5, 7, 1), CFrame = CFrame.new(g + Vector3.new(0, 3, -9.6)), Color = ORANGE, Material = Enum.Material.Metal, Parent = m })
	Kit.Sign(door, Enum.NormalId.Front, "SHELTER 7", Color3.new(0, 0, 0), ORANGE)
	for i = 1, 4 do
		-- giant footprints in the ash
		Part({ Name = "Footprint", Size = Vector3.new(6, 0.3, 9), CFrame = CFrame.new(g + Vector3.new(14 + i * 3, -0.6, -16 + i * 9)) * CFrame.Angles(0, 0.3, 0), Color = Color3.fromRGB(30, 28, 28), Material = Enum.Material.Slate, CanCollide = false, Parent = m })
	end
end

kinds.WrongStar = function(m, g)
	local core = Part({ Name = "Star", Shape = Enum.PartType.Ball, Size = Vector3.new(10, 10, 10), CFrame = CFrame.new(g + Vector3.new(0, 3, 0)), Color = Color3.fromRGB(220, 200, 255), Material = Enum.Material.Neon, Parent = m })
	light(core, Color3.fromRGB(200, 160, 255), 60, 5)
	for i = 1, 6 do
		local a = i / 6 * math.pi * 2
		Part({ Name = "Panel", Size = Vector3.new(12, 0.4, 4), CFrame = CFrame.new(g + Vector3.new(math.cos(a) * 12, 1, math.sin(a) * 12)) * CFrame.Angles(0.3, a, 0.2), Color = Color3.fromRGB(40, 60, 120), Material = Enum.Material.Glass, Parent = m })
	end
end

kinds.None = function() end

function LandmarkBuilder.Build(world: Instance)
	local folder = Kit.Folder("Landmarks", world)
	local rng = Random.new(2024)
	for _, def in Landmarks do
		local x, z = def.Pos.X, def.Pos.Y
		local ground = Kit.Ground(x, z)
		local m = Kit.Model(def.Id, folder)
		m:SetAttribute("LandmarkId", def.Id)
		local anchor = Part({ Name = "Anchor", Size = Vector3.new(2, 2, 2), CFrame = CFrame.new(ground + Vector3.new(0, 4, 0)), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Parent = m })
		m.PrimaryPart = anchor
		local builder = kinds[def.Kind] or kinds.None
		builder(m, ground, rng)
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		task.wait()
	end
	return folder
end

return LandmarkBuilder
