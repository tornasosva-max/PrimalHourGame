-- OutpostDetail: set dressing for the main base so it looks lived-in. Called at the end of
-- OutpostBuilder.Build. Purely visual: nothing here has gameplay tags, and everything stays
-- out of the walkways (gate passage, road, stairs, doors, spawn pad, vehicle deploy point).
--
--  walls     outer buttresses + dark plinth, inner pipe runs with brackets, junction boxes,
--            grime streaks, warning signs, tower antennas + flags
--  yard      two-tone concrete slabs, road edge lines, parking bays, manholes, oil stains,
--            fuel depot, shipping containers, generator + cable runs, barrels, tire stacks,
--            sandbag nests by the gate, a parked jeep, cargo pallets with tarps
--  buildings roof AC units, satellite dish, door awnings, ladders, roll-up garage shutter

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldConfig = require(ReplicatedStorage.Shared.Config.World)
local Kit = require(script.Parent.Kit)
local Part = Kit.Part

local OutpostDetail = {}

local Base = WorldConfig.Base
local OUT = WorldConfig.Outpost
local Y = Base.FloorY
local TOP = Y + Base.WallHeight
local T = Base.WallThickness

local CONCRETE_A = Color3.fromRGB(112, 108, 100)
local CONCRETE_B = Color3.fromRGB(124, 120, 111)
local CONCRETE_C = Color3.fromRGB(101, 98, 92)
local DARK = Color3.fromRGB(58, 56, 52)
local GRIME = Color3.fromRGB(40, 38, 34)
local METAL = Color3.fromRGB(86, 90, 96)
local RUST = Color3.fromRGB(128, 74, 44)
local PIPE = Color3.fromRGB(70, 92, 84)
local YELLOW = Color3.fromRGB(236, 190, 50)
local ORANGE = Color3.fromRGB(255, 122, 26)
local OLIVE = Color3.fromRGB(78, 86, 62)
local OLIVE_DARK = Color3.fromRGB(46, 52, 40)
local WARM = Color3.fromRGB(255, 220, 170)

local rng = Random.new(1977)

local function block(parent: Instance, name: string, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material, extra: { [string]: any }?): BasePart
	local props = { Name = name, Size = size, CFrame = cf, Color = color, Material = material, Parent = parent, CastShadow = size.Magnitude > 3 }
	if extra then
		for k, v in extra do
			props[k] = v
		end
	end
	return Part(props)
end

local function deco(parent: Instance, name: string, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material, extra: { [string]: any }?): BasePart
	local e = extra or {}
	e.CanCollide = false
	e.CanQuery = false
	e.CanTouch = false
	return block(parent, name, cf, size, color, material, e)
end

local function cylinder(parent: Instance, name: string, a: Vector3, b: Vector3, d: number, color: Color3, material: Enum.Material, collide: boolean?)
	local p = Kit.Beam(a, b, d, { Name = name, Color = color, Material = material, Parent = parent })
	p.CanCollide = collide == true
	p.CastShadow = false
	return p
end

-- Keep-out boxes (x0, x1, z0, z1) for paths, doors and gameplay spots.
local KEEP_OUT = {
	{ -16, 16, 800, 945 }, -- gate passage + road to HQ
	{ -66, -24, 802, 814 }, { 24, 66, 802, 814 }, -- gate stairs
	{ -108, -97, 946, 992 }, -- back stairs
	{ -76, -46, 930, 942 }, -- HQ balcony stairs
	{ -62, -50, 835, 870 }, -- armory door
	{ 40, 58, 830, 862 }, -- garage door + exit
	{ -12, 12, 900, 924 }, -- spawn pad
	{ -20, 20, 835, 865 }, -- vehicle deploy point
}
local function clear(x: number, z: number, r: number?): boolean
	local rr = r or 0
	for _, b in KEEP_OUT do
		if x + rr > b[1] and x - rr < b[2] and z + rr > b[3] and z - rr < b[4] then
			return false
		end
	end
	return true
end

-- Walls ----------------------------------------------------------------------------------------------------

local function wallRuns(): { { A: Vector2, B: Vector2, Out: Vector3 } }
	local gapL, gapR = Base.Gate.X - Base.Gate.Width / 2 - 6, Base.Gate.X + Base.Gate.Width / 2 + 6
	return {
		{ A = Vector2.new(OUT.Min.X, OUT.Min.Y), B = Vector2.new(gapL, OUT.Min.Y), Out = Vector3.new(0, 0, -1) },
		{ A = Vector2.new(gapR, OUT.Min.Y), B = Vector2.new(OUT.Max.X, OUT.Min.Y), Out = Vector3.new(0, 0, -1) },
		{ A = Vector2.new(OUT.Min.X, OUT.Max.Y), B = Vector2.new(OUT.Max.X, OUT.Max.Y), Out = Vector3.new(0, 0, 1) },
		{ A = Vector2.new(OUT.Min.X, OUT.Min.Y), B = Vector2.new(OUT.Min.X, OUT.Max.Y), Out = Vector3.new(-1, 0, 0) },
		{ A = Vector2.new(OUT.Max.X, OUT.Min.Y), B = Vector2.new(OUT.Max.X, OUT.Max.Y), Out = Vector3.new(1, 0, 0) },
	}
end

local function sign(parent: Instance, cf: CFrame, w: number, h: number, text: string, color: Color3?, bg: Color3?)
	local s = deco(parent, "Sign", cf, Vector3.new(w, h, 0.15), DARK, Enum.Material.Metal)
	Kit.Sign(s, Enum.NormalId.Front, text, color or YELLOW, bg or Color3.fromRGB(30, 28, 24))
	return s
end

local function dressWalls(folder: Instance)
	local m = Kit.Model("WallDetail", folder)
	for _, run in wallRuns() do
		local len = (run.B - run.A).Magnitude
		local dir2 = (run.B - run.A).Unit
		local dir = Vector3.new(dir2.X, 0, dir2.Y)
		local out = run.Out
		local inward = -out
		local function at(t: number): Vector3
			local p = run.A:Lerp(run.B, t)
			return Vector3.new(p.X, 0, p.Y)
		end
		local faceOut = T / 2
		-- outer: dark plinth band + buttresses
		local mid = at(0.5)
		local alongX = math.abs(dir.X) > 0.5
		deco(m, "OuterPlinth", CFrame.new(mid + Vector3.new(0, Y + 2, 0) + out * (faceOut + 0.25)), if alongX then Vector3.new(len, 4, 0.5) else Vector3.new(0.5, 4, len), GRIME, Enum.Material.Concrete)
		local count = math.floor(len / 22)
		for i = 1, count do
			local p = at(i / (count + 1))
			local base = p + out * (faceOut + 1.5)
			local cf = CFrame.lookAt(base + Vector3.new(0, Y + Base.WallHeight / 2 - 3, 0), base + Vector3.new(0, Y + Base.WallHeight / 2 - 3, 0) + out)
			block(m, "Buttress", cf, Vector3.new(4, Base.WallHeight + 6, 3), CONCRETE_C, Enum.Material.Concrete)
			block(m, "ButtressCap", cf * CFrame.new(0, Base.WallHeight / 2 + 3.3, 0), Vector3.new(4.4, 0.6, 3.4), DARK, Enum.Material.Concrete)
		end
		-- grime streaks running down both faces
		for _ = 1, math.floor(len / 9) do
			local t = rng:NextNumber(0.03, 0.97)
			local p = at(t)
			local h = rng:NextNumber(5, 14)
			for _, side in { out, inward } do
				if rng:NextNumber() < 0.6 then
					local cf = CFrame.lookAt(p + side * (faceOut + 0.06) + Vector3.new(0, TOP - h / 2 - 0.5, 0), p + side * 10 + Vector3.new(0, TOP - h / 2 - 0.5, 0))
					deco(m, "Grime", cf, Vector3.new(rng:NextNumber(1, 3.5), h, 0.05), GRIME, Enum.Material.SmoothPlastic, { Transparency = rng:NextNumber(0.55, 0.8) })
				end
			end
		end
		-- inner: two pipe runs with brackets (skip near stairs and the gate)
		for _, py in { 7, 8.4 } do
			local segStart: number? = nil
			local steps = math.floor(len / 4)
			local function flush(i: number)
				if segStart and i - segStart >= 3 then
					local a = at(segStart / steps) + inward * (faceOut + 0.6) + Vector3.new(0, Y + py, 0)
					local b = at(i / steps) + inward * (faceOut + 0.6) + Vector3.new(0, Y + py, 0)
					cylinder(m, "Pipe", a, b, if py < 8 then 0.7 else 0.45, if py < 8 then PIPE else RUST, Enum.Material.Metal)
				end
				segStart = nil
			end
			for i = 0, steps do
				local p = at(i / steps) + inward * 3
				if clear(p.X, p.Z, 1) then
					segStart = segStart or i
				else
					flush(i)
				end
			end
			flush(steps)
		end
		for i = 1, math.floor(len / 12) do
			local p = at(i / (math.floor(len / 12) + 1)) + inward * (faceOut + 0.3)
			if clear(p.X, p.Z, 2) then
				deco(m, "PipeBracket", CFrame.lookAt(p + Vector3.new(0, Y + 7.7, 0), p + Vector3.new(0, Y + 7.7, 0) + inward), Vector3.new(0.3, 2.4, 0.8), METAL, Enum.Material.Metal)
			end
		end
		-- junction boxes + warning signs on the inner face
		for i = 1, math.floor(len / 40) do
			local p = at((i - 0.5) / math.floor(len / 40)) + inward * (faceOut + 0.5)
			if clear(p.X, p.Z, 3) then
				local cf = CFrame.lookAt(p + Vector3.new(0, Y + 4.5, 0), p + Vector3.new(0, Y + 4.5, 0) + inward)
				block(m, "JunctionBox", cf, Vector3.new(2.4, 3, 1), OLIVE_DARK, Enum.Material.Metal)
				deco(m, "BoxLight", cf * CFrame.new(0.7, 1.1, -0.52), Vector3.new(0.3, 0.3, 0.1), Color3.fromRGB(90, 255, 120), Enum.Material.Neon)
				local texts = { "HIGH VOLTAGE", "KEEP CLEAR", "TURRET FIELD OF FIRE", "NO DINOS PAST THIS POINT", "CHRONOS PROPERTY" }
				sign(m, cf * CFrame.new(0, 3.2, 0), 5, 1.4, texts[(i + math.floor(len)) % #texts + 1])
			end
		end
	end

	-- tower antennas + flags
	for _, c in { Vector2.new(OUT.Min.X, OUT.Min.Y), Vector2.new(OUT.Max.X, OUT.Min.Y), Vector2.new(OUT.Min.X, OUT.Max.Y), Vector2.new(OUT.Max.X, OUT.Max.Y) } do
		local topY = Y + Base.WallHeight + 10 + 1
		local base = Vector3.new(c.X + (if c.X < 0 then 4.5 else -4.5), topY, c.Y + (if c.Y < 900 then 4.5 else -4.5))
		cylinder(m, "FlagPole", base, base + Vector3.new(0, 14, 0), 0.35, METAL, Enum.Material.Metal)
		deco(m, "Flag", CFrame.new(base + Vector3.new(0, 12, 2.6)), Vector3.new(0.12, 3, 5), ORANGE, Enum.Material.Fabric)
		deco(m, "FlagStripe", CFrame.new(base + Vector3.new(0.02, 12, 2.6)), Vector3.new(0.14, 0.6, 5), OLIVE_DARK, Enum.Material.Fabric)
	end
end

-- Yard ------------------------------------------------------------------------------------------------------

local function dressYard(folder: Instance)
	local m = Kit.Model("YardDetail", folder)
	-- two-tone slabs (thin overlays on the yard so it reads as poured concrete panels)
	local slab = 24
	local x0, z0 = OUT.Min.X + T / 2, OUT.Min.Y + T / 2
	local nx = math.floor((OUT.Max.X - OUT.Min.X - T) / slab)
	local nz = math.floor((OUT.Max.Y - OUT.Min.Y - T) / slab)
	for i = 0, nx - 1 do
		for j = 0, nz - 1 do
			if (i + j) % 2 == 0 or rng:NextNumber() < 0.25 then
				local cx, cz = x0 + (i + 0.5) * slab, z0 + (j + 0.5) * slab
				deco(m, "Slab", CFrame.new(cx, Y + 0.02, cz), Vector3.new(slab - 0.4, 0.04, slab - 0.4), if rng:NextNumber() < 0.5 then CONCRETE_B else CONCRETE_C, Enum.Material.Concrete)
			end
		end
	end
	-- expansion joints
	for i = 0, nx do
		deco(m, "Joint", CFrame.new(x0 + i * slab, Y + 0.05, 900), Vector3.new(0.25, 0.03, OUT.Max.Y - OUT.Min.Y - T), DARK, Enum.Material.SmoothPlastic)
	end
	for j = 0, nz do
		deco(m, "Joint", CFrame.new(0, Y + 0.05, z0 + j * slab), Vector3.new(OUT.Max.X - OUT.Min.X - T, 0.03, 0.25), DARK, Enum.Material.SmoothPlastic)
	end
	-- road: solid edge lines
	for _, x in { -12.4, 12.4 } do
		deco(m, "RoadEdge", CFrame.new(x, Y + 0.13, 870), Vector3.new(0.5, 0.04, 140), Color3.fromRGB(230, 230, 220), Enum.Material.SmoothPlastic)
	end
	-- hazard stripes at the gate apron
	for i = -7, 7 do
		deco(m, "ApronStripe", CFrame.new(i * 2.4, Y + 0.13, 806) * CFrame.Angles(0, math.rad(45), 0), Vector3.new(1, 0.04, 3.2), if i % 2 == 0 then YELLOW else DARK, Enum.Material.SmoothPlastic)
	end
	-- parking bays east of the road
	for i = 0, 3 do
		local x = 22 + i * 7
		deco(m, "BayLine", CFrame.new(x, Y + 0.13, 893), Vector3.new(0.4, 0.04, 14), Color3.fromRGB(230, 230, 220), Enum.Material.SmoothPlastic)
	end
	deco(m, "BayBack", CFrame.new(32.5, Y + 0.13, 900), Vector3.new(21.4, 0.04, 0.4), Color3.fromRGB(230, 230, 220), Enum.Material.SmoothPlastic)
	-- manholes + drains
	for _, p in { Vector3.new(-30, 0, 880), Vector3.new(30, 0, 920), Vector3.new(-60, 0, 935), Vector3.new(62, 0, 960) } do
		deco(m, "Manhole", CFrame.new(p + Vector3.new(0, Y + 0.08, 0)) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(0.1, 3.2, 3.2), METAL, Enum.Material.DiamondPlate, { Shape = Enum.PartType.Cylinder })
	end
	-- oil stains
	for _ = 1, 22 do
		local x, z = rng:NextNumber(-100, 100), rng:NextNumber(810, 990)
		local s = rng:NextNumber(2, 6)
		deco(m, "Stain", CFrame.new(x, Y + 0.09, z) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(0.02, s, s * rng:NextNumber(0.6, 1)), GRIME, Enum.Material.SmoothPlastic, { Shape = Enum.PartType.Cylinder, Transparency = rng:NextNumber(0.55, 0.75) })
	end

	-- fuel depot (west, between the trader and the HQ stairs)
	local depot = Kit.Model("FuelDepot", m)
	for i, x in { -98, -86, -74 } do
		local c = Vector3.new(x, Y, 921)
		block(depot, "TankSaddle", CFrame.new(c + Vector3.new(0, 1, 0)), Vector3.new(4, 2, 7), METAL, Enum.Material.Metal)
		local tank = block(depot, "Tank", CFrame.new(c + Vector3.new(0, 4.2, 0)) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(10, 5.6, 5.6), if i == 2 then RUST else Color3.fromRGB(200, 196, 184), Enum.Material.Metal, { Shape = Enum.PartType.Cylinder })
		deco(depot, "TankBand", CFrame.new(c + Vector3.new(0, 4.2, 0)) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(1, 5.75, 5.75), ORANGE, Enum.Material.SmoothPlastic, { Shape = Enum.PartType.Cylinder })
		_ = tank
	end
	cylinder(depot, "FuelLine", Vector3.new(-100, Y + 1.5, 925.5), Vector3.new(-70, Y + 1.5, 925.5), 0.5, RUST, Enum.Material.Metal)
	sign(depot, CFrame.new(-86, Y + 8.6, 917.3), 8, 1.6, "FUEL - NO OPEN FLAME")

	-- shipping containers (east, behind the time gate)
	local containers = Kit.Model("Containers", m)
	local cColors = { Color3.fromRGB(150, 60, 40), Color3.fromRGB(60, 96, 120), OLIVE, Color3.fromRGB(170, 130, 50) }
	local spots = { { 72, 965, 0 }, { 72, 982, 0 }, { 94, 970, 90 }, { 72, 965, 0, true } }
	for i, s in spots do
		local yy = if s[4] then Y + 8.6 + 4.3 else Y + 4.3
		local cf = CFrame.new(s[1], yy, s[2]) * CFrame.Angles(0, math.rad(s[3] + rng:NextNumber(-3, 3)), 0)
		block(containers, "Container", cf, Vector3.new(20, 8.6, 8), cColors[(i - 1) % #cColors + 1], Enum.Material.CorrodedMetal)
		for r = -4, 4 do
			deco(containers, "Rib", cf * CFrame.new(r * 2.2, 0, -4.05), Vector3.new(0.4, 8.2, 0.12), DARK, Enum.Material.Metal, { Transparency = 0.5 })
		end
		deco(containers, "Door", cf * CFrame.new(10.05, 0, 0), Vector3.new(0.12, 8, 7.4), DARK, Enum.Material.Metal, { Transparency = 0.3 })
	end

	-- generator + cable runs (behind the HQ, west)
	local gen = Kit.Model("Generator", m)
	local gc = Vector3.new(-72, Y, 975)
	block(gen, "GenBase", CFrame.new(gc + Vector3.new(0, 0.5, 0)), Vector3.new(14, 1, 8), DARK, Enum.Material.Concrete)
	block(gen, "GenBody", CFrame.new(gc + Vector3.new(0, 3.5, 0)), Vector3.new(11, 5, 6), OLIVE, Enum.Material.Metal)
	deco(gen, "GenStripe", CFrame.new(gc + Vector3.new(0, 5.2, 0)), Vector3.new(11.1, 0.4, 6.1), ORANGE, Enum.Material.SmoothPlastic)
	cylinder(gen, "Exhaust", gc + Vector3.new(4, 6, 2), gc + Vector3.new(4, 11, 2), 0.8, GRIME, Enum.Material.Metal)
	local smokeAnchor = deco(gen, "SmokeAnchor", CFrame.new(gc + Vector3.new(4, 11.5, 2)), Vector3.new(0.5, 0.5, 0.5), GRIME, Enum.Material.SmoothPlastic, { Transparency = 1 })
	local smoke = Instance.new("Smoke")
	smoke.Color = Color3.fromRGB(90, 88, 84)
	smoke.Opacity = 0.08
	smoke.RiseVelocity = 3
	smoke.Size = 1.5
	smoke.Parent = smokeAnchor
	deco(gen, "GenLight", CFrame.new(gc + Vector3.new(-4.6, 4.5, -3.05)), Vector3.new(0.5, 0.5, 0.1), Color3.fromRGB(90, 255, 120), Enum.Material.Neon)
	cylinder(gen, "Cable", gc + Vector3.new(5.5, 0.25, 0), Vector3.new(-48.5, Y + 0.25, 975), 0.4, GRIME, Enum.Material.Rubber)

	-- barrels + tire stacks
	local function barrel(p: Vector3, color: Color3)
		block(m, "Barrel", CFrame.new(p + Vector3.new(0, Y + 1.6, 0)) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(3.2, 2.2, 2.2), color, Enum.Material.Metal, { Shape = Enum.PartType.Cylinder })
		deco(m, "BarrelRim", CFrame.new(p + Vector3.new(0, Y + 2.4, 0)) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(0.2, 2.3, 2.3), DARK, Enum.Material.Metal, { Shape = Enum.PartType.Cylinder })
	end
	for _ = 1, 26 do
		local cluster = Vector3.new(rng:NextNumber(-100, 100), 0, rng:NextNumber(812, 994))
		if clear(cluster.X, cluster.Z, 4) and math.abs(cluster.X) > 20 then
			for k = 1, rng:NextInteger(1, 3) do
				local p = cluster + Vector3.new(rng:NextNumber(-2.5, 2.5), 0, rng:NextNumber(-2.5, 2.5))
				-- skip spots inside buildings
				local inArmory = p.X > -101 and p.X < -61 and p.Z > 827 and p.Z < 877
				local inGarage = p.X > 57 and p.X < 105 and p.Z > 817 and p.Z < 875
				local inHQ = p.X > -49 and p.X < 49 and p.Z > 939 and p.Z < 991
				local inGate = (p - Vector3.new(78, 0, 930)).Magnitude < 20
				local inTrader = p.X > -92 and p.X < -64 and p.Z > 892 and p.Z < 912
				local inDepot = p.X > -102 and p.X < -68 and p.Z > 915 and p.Z < 928
				local inBox = p.X > 60 and p.Z > 955
				local inGen = (p - Vector3.new(-72, 0, 975)).Magnitude < 10
				if not (inArmory or inGarage or inHQ or inGate or inTrader or inDepot or inBox or inGen) then
					if k == 3 then
						for t = 0, 3 do
							block(m, "Tire", CFrame.new(p + Vector3.new(0, Y + 0.5 + t * 0.9, 0)) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(0.9, 3, 3), Color3.fromRGB(30, 30, 30), Enum.Material.Rubber, { Shape = Enum.PartType.Cylinder })
						end
					else
						barrel(p, if rng:NextNumber() < 0.5 then RUST else Color3.fromRGB(60, 90, 70))
					end
				end
			end
		end
	end

	-- sandbag machine-gun nests flanking the inside of the gate
	for _, side in { -1, 1 } do
		local c = Vector3.new(side * 22, Y, 826)
		for a = -2, 2 do
			local ang = math.rad(a * 30)
			local p = c + Vector3.new(math.sin(ang) * 4.5, 0, -math.cos(ang) * 4.5)
			for row = 0, 2 do
				block(m, "Sandbag", CFrame.lookAt(p + Vector3.new(0, 0.55 + row * 1.05, 0), c + Vector3.new(0, 0.55 + row * 1.05, 0)), Vector3.new(2.6, 1.1, 1.6), Color3.fromRGB(160, 146, 110), Enum.Material.Fabric)
			end
		end
	end

	-- cargo pallets with tarps near the armory
	for i, p in { Vector3.new(-48, 0, 884), Vector3.new(-40, 0, 886), Vector3.new(-48, 0, 892) } do
		block(m, "Pallet", CFrame.new(p + Vector3.new(0, Y + 0.3, 0)), Vector3.new(5, 0.6, 5), Color3.fromRGB(140, 110, 70), Enum.Material.WoodPlanks)
		block(m, "Load", CFrame.new(p + Vector3.new(0, Y + 2.1, 0)), Vector3.new(4.4, 3, 4.4), Color3.fromRGB(110, 96, 60), Enum.Material.WoodPlanks)
		deco(m, "Tarp", CFrame.new(p + Vector3.new(0, Y + 3.7, 0)) * CFrame.Angles(math.rad(rng:NextNumber(-6, 6)), 0, math.rad(rng:NextNumber(-6, 6))), Vector3.new(4.9, 0.25, 4.9), if i == 2 then Color3.fromRGB(60, 90, 140) else OLIVE, Enum.Material.Fabric)
	end

	-- a parked jeep in the bays (static display, no gameplay)
	local ok, VehicleBuilder = pcall(function()
		return require(ReplicatedStorage.Shared.Modules.VehicleBuilder)
	end)
	if ok then
		local built, jeep = pcall(VehicleBuilder.Build, "RangerJeep", "Olive", "Chronos")
		if built and jeep then
			jeep.Name = "ParkedJeep"
			local CollectionService = game:GetService("CollectionService")
			local all = jeep:GetDescendants()
			table.insert(all, jeep)
			for _, d in all do
				for _, tag in CollectionService:GetTags(d) do
					CollectionService:RemoveTag(d, tag)
				end
				for name in d:GetAttributes() do
					d:SetAttribute(name, nil)
				end
				if d:IsA("BasePart") then
					d.Anchored = true
				end
				if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Seat") or d:IsA("VehicleSeat") or d:IsA("ProximityPrompt") or d:IsA("Constraint") then
					d:Destroy()
				end
			end
			jeep:PivotTo(CFrame.new(28.5, Y + 3, 893) * CFrame.Angles(0, math.rad(180), 0))
			-- sit it on the ground
			local cf, size = jeep:GetBoundingBox()
			jeep:PivotTo(jeep:GetPivot() + Vector3.new(0, (Y + 0.1) - (cf.Position.Y - size.Y / 2), 0))
			jeep.Parent = m
		end
	end
end

-- Buildings ---------------------------------------------------------------------------------------------------

local function acUnit(parent: Instance, p: Vector3)
	block(parent, "ACUnit", CFrame.new(p + Vector3.new(0, 1.5, 0)), Vector3.new(5, 3, 4), Color3.fromRGB(170, 170, 165), Enum.Material.Metal)
	deco(parent, "ACFan", CFrame.new(p + Vector3.new(0, 3.05, 0)) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(0.1, 3, 3), DARK, Enum.Material.DiamondPlate, { Shape = Enum.PartType.Cylinder })
end

local function dressBuildings(folder: Instance)
	local m = Kit.Model("BuildingDetail", folder)
	-- HQ roof gear (roof top at about Y + 28.2)
	local roofY = Y + 14 + 1 + 12 + 1.2
	for _, p in { Vector3.new(-30, roofY, 950), Vector3.new(-20, roofY, 980), Vector3.new(10, roofY, 952) } do
		acUnit(m, p)
	end
	-- satellite dish
	local dishBase = Vector3.new(-36, roofY, 975)
	cylinder(m, "DishPost", dishBase, dishBase + Vector3.new(0, 5, 0), 0.8, METAL, Enum.Material.Metal)
	local dish = block(m, "Dish", CFrame.new(dishBase + Vector3.new(0, 6.5, 0)) * CFrame.Angles(0, math.rad(-40), math.rad(55)), Vector3.new(0.6, 8, 8), Color3.fromRGB(220, 220, 214), Enum.Material.SmoothPlastic, { Shape = Enum.PartType.Cylinder })
	_ = dish
	deco(m, "DishHorn", CFrame.new(dishBase + Vector3.new(1.6, 8.3, -1.4)), Vector3.new(0.4, 0.4, 0.4), DARK, Enum.Material.Metal)
	-- roof railing + vent pipes
	for _, p in { Vector3.new(20, roofY, 965), Vector3.new(-5, roofY, 984) } do
		cylinder(m, "Vent", p, p + Vector3.new(0, 3, 0), 1.2, METAL, Enum.Material.Metal)
	end
	-- HQ: door canopies on both floors, ladder on the east wall
	block(m, "Canopy1", CFrame.new(0, Y + 10.8, 936.5) * CFrame.Angles(math.rad(-10), 0, 0), Vector3.new(18, 0.4, 7), OLIVE_DARK, Enum.Material.Metal)
	deco(m, "CanopyTrim1", CFrame.new(0, Y + 10.3, 933.2), Vector3.new(18.2, 0.4, 0.3), ORANGE, Enum.Material.SmoothPlastic)
	local canopyLight = deco(m, "CanopyLight", CFrame.new(0, Y + 10.2, 937), Vector3.new(4, 0.2, 0.8), WARM, Enum.Material.Neon)
	local l = Instance.new("SpotLight")
	l.Face = Enum.NormalId.Bottom
	l.Range = 18
	l.Brightness = 1.6
	l.Angle = 100
	l.Color = WARM
	l.Parent = canopyLight
	for i = 0, 26 do
		deco(m, "LadderRung", CFrame.new(48.9, Y + 1 + i, 986), Vector3.new(0.3, 0.2, 2.4), METAL, Enum.Material.Metal)
	end
	for _, dz in { -1.2, 1.2 } do
		deco(m, "LadderRail", CFrame.new(48.9, Y + 14, 986 + dz), Vector3.new(0.3, 28, 0.25), METAL, Enum.Material.Metal)
	end
	-- pipes along the HQ west wall
	cylinder(m, "HQPipe", Vector3.new(-48.9, Y + 2, 946), Vector3.new(-48.9, Y + 26, 946), 0.6, PIPE, Enum.Material.Metal)
	cylinder(m, "HQPipe", Vector3.new(-48.9, Y + 26, 946), Vector3.new(-48.9, Y + 26, 985), 0.6, PIPE, Enum.Material.Metal)

	-- Armory: entrance sandbags + ammo crates, roof AC
	for _, dz in { -9, 9 } do
		for row = 0, 1 do
			block(m, "Sandbag", CFrame.new(-58, Y + 0.55 + row * 1.05, 852 + dz), Vector3.new(1.6, 1.1, 5), Color3.fromRGB(160, 146, 110), Enum.Material.Fabric)
		end
	end
	acUnit(m, Vector3.new(-81, Y + 16 + 1.2, 862))

	-- Garage: roll-up shutter half open over the door, oil drums, tool bench, work light
	-- rolled-up shutter: a drum over the door plus a short hanging lip (well above vehicle height)
	cylinder(m, "ShutterDrum", Vector3.new(56.8, Y + 11.8, 837), Vector3.new(56.8, Y + 11.8, 855), 1.6, Color3.fromRGB(120, 124, 128), Enum.Material.CorrodedMetal)
	deco(m, "ShutterLip", CFrame.new(57, Y + 10.6, 846), Vector3.new(0.3, 1.2, 18), Color3.fromRGB(120, 124, 128), Enum.Material.CorrodedMetal)
	deco(m, "ShutterRib", CFrame.new(56.8, Y + 10.2, 846), Vector3.new(0.12, 0.2, 18), DARK, Enum.Material.Metal)
	for i = 0, 5 do
		deco(m, "GarageHazard", CFrame.new(53, Y + 0.13, 838.5 + i * 3.2) * CFrame.Angles(0, math.rad(45), 0), Vector3.new(1, 0.04, 3.4), if i % 2 == 0 then YELLOW else DARK, Enum.Material.SmoothPlastic)
	end
	block(m, "Workbench", CFrame.new(100, Y + 1.8, 830), Vector3.new(3, 0.5, 9), Color3.fromRGB(110, 92, 64), Enum.Material.WoodPlanks)
	block(m, "BenchLegs", CFrame.new(100, Y + 0.8, 830), Vector3.new(2.6, 1.6, 8.6), METAL, Enum.Material.Metal)
	block(m, "Toolbox", CFrame.new(100, Y + 2.6, 827), Vector3.new(1.6, 1.2, 2.4), Color3.fromRGB(190, 40, 30), Enum.Material.Metal)
	acUnit(m, Vector3.new(90, Y + 20 + 1.2, 860))
end

function OutpostDetail.Build(folder: Instance)
	dressWalls(folder)
	task.wait()
	dressYard(folder)
	task.wait()
	dressBuildings(folder)
end

return OutpostDetail
