-- OutpostBuilder: Chronos Outpost 7, the main base. A walled two-story fortress:
--  * 24-stud concrete walls with a walkway on top, stairs up from the yard, corner towers
--  * a big sliding gate on the north wall (BaseService opens/closes it; panels inside,
--    outside and on the gatehouse)
--  * auto-turrets on the towers, the gate and the HQ roof (BaseService fires them; they only
--    shoot dinos that are INSIDE the walls)
--  * Command HQ (2 floors + balcony), Armory, Garage, Salvage Trader, the broken Time Gate
-- Every tablet app has a terminal here (tag "Terminal", attribute App). The trader is tagged
-- "Trader". Run through WorldBuilder.BuildAsync().

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldConfig = require(ReplicatedStorage.Shared.Config.World)
local Kit = require(script.Parent.Kit)
local VfxTextures = require(ReplicatedStorage.Shared.Config.VfxTextures)
local Part = Kit.Part

local OutpostBuilder = {}

local Base = WorldConfig.Base
local OUT = WorldConfig.Outpost
local Y = Base.FloorY
local WALL_H = Base.WallHeight
local WALL_T = Base.WallThickness
local TOP = Y + WALL_H -- walkway height
local BELOW = 18 -- walls continue this far underground (uneven terrain at the edges)

local OLIVE = Color3.fromRGB(78, 86, 62)
local OLIVE_DARK = Color3.fromRGB(46, 52, 40)
local CONCRETE = Color3.fromRGB(148, 144, 134)
local CONCRETE_DARK = Color3.fromRGB(98, 96, 90)
local ORANGE = Color3.fromRGB(255, 122, 26)
local METAL = Color3.fromRGB(86, 90, 96)
local STEEL = Color3.fromRGB(120, 126, 132)
local WARM = Color3.fromRGB(255, 220, 170)

-- Helpers ------------------------------------------------------------------------------------------------

local function block(parent: Instance, name: string, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material, extra: { [string]: any }?): BasePart
	local props = { Name = name, Size = size, CFrame = cf, Color = color, Material = material, Parent = parent }
	if extra then
		for k, v in extra do
			props[k] = v
		end
	end
	return Part(props)
end

-- Orange safety trim around a roof's edge (a border, so the painted roof sheets stay visible).
local function roofTrim(parent: Instance, c: Vector3, sx: number, sz: number)
	local b = 1.2
	block(parent, "RoofTrim", CFrame.new(c + Vector3.new(0, 0, -sz / 2 + b / 2)), Vector3.new(sx, 0.6, b), ORANGE, Enum.Material.SmoothPlastic)
	block(parent, "RoofTrim", CFrame.new(c + Vector3.new(0, 0, sz / 2 - b / 2)), Vector3.new(sx, 0.6, b), ORANGE, Enum.Material.SmoothPlastic)
	block(parent, "RoofTrim", CFrame.new(c + Vector3.new(-sx / 2 + b / 2, 0, 0)), Vector3.new(b, 0.6, sz - 2 * b), ORANGE, Enum.Material.SmoothPlastic)
	block(parent, "RoofTrim", CFrame.new(c + Vector3.new(sx / 2 - b / 2, 0, 0)), Vector3.new(b, 0.6, sz - 2 * b), ORANGE, Enum.Material.SmoothPlastic)
end
local function light(parent: BasePart, kind: string, range: number, brightness: number, color: Color3?, face: Enum.NormalId?)
	local l = Instance.new(kind) :: any
	l.Range = range
	l.Brightness = brightness
	l.Color = color or WARM
	if face then
		l.Face = face
		l.Angle = 110
	end
	l.Parent = parent
	return l
end

-- A straight staircase: `steps` steps rising `rise` each, going from `from` along `dir`.
local function stairs(parent: Instance, from: Vector3, dir: Vector3, width: number, steps: number, rise: number, run: number)
	local m = Kit.Model("Stairs", parent)
	local side = Vector3.new(-dir.Z, 0, dir.X)
	for i = 0, steps - 1 do
		local h = (i + 1) * rise
		local center = from + dir * (i * run + run / 2) + Vector3.new(0, h / 2, 0)
		local cf = CFrame.lookAt(center, center + dir)
		block(m, "Step", cf, Vector3.new(width, h, run), CONCRETE_DARK, Enum.Material.Concrete)
	end
	-- handrail on the open side
	local railFrom = from + side * (width / 2 - 0.2) + Vector3.new(0, rise + 3, 0)
	local railTo = from + side * (width / 2 - 0.2) + dir * (steps * run) + Vector3.new(0, steps * rise + 3, 0)
	Kit.Plank(railFrom, railTo, 0.35, 0.35, { Name = "Rail", Color = ORANGE, Material = Enum.Material.Metal, Parent = m })
	return m
end

-- A console that opens a tablet app (or the trader when app == "Trader").
local function terminal(parent: Instance, pos: Vector3, facing: Vector3, app: string, label: string)
	local m = Kit.Model(app .. "Terminal", parent)
	local cf = CFrame.lookAt(pos + Vector3.new(0, 2, 0), pos + Vector3.new(0, 2, 0) + facing)
	local body = block(m, "Body", cf, Vector3.new(4, 4, 1.6), OLIVE_DARK, Enum.Material.Metal)
	block(m, "Trim", cf * CFrame.new(0, -1.7, -0.82), Vector3.new(4.05, 0.3, 0.1), ORANGE, Enum.Material.Neon, { CanCollide = false })
	local screen = block(m, "Screen", cf * CFrame.new(0, 0.6, -0.85) * CFrame.Angles(math.rad(-12), 0, 0), Vector3.new(3.4, 2.2, 0.2), Color3.fromRGB(30, 50, 40), Enum.Material.Neon)
	Kit.Sign(screen, Enum.NormalId.Front, label, ORANGE, Color3.fromRGB(20, 28, 22))
	light(screen, "PointLight", 8, 0.8, Color3.fromRGB(255, 170, 90))
	m.PrimaryPart = body
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	if app == "Trader" then
		prompt.ActionText = "Sell Cargo"
		prompt.ObjectText = label
		CollectionService:AddTag(m, "Trader")
	else
		prompt.ActionText = "Open " .. label
		prompt.ObjectText = "Chronos Terminal"
		m:SetAttribute("App", app)
		CollectionService:AddTag(m, "Terminal")
	end
	prompt.Parent = body
	return m
end
OutpostBuilder.Terminal = terminal

local INTERIOR = Color3.fromRGB(118, 116, 106) -- interior wall panels
local INTERIOR_LOW = Color3.fromRGB(62, 66, 58) -- wainscot
local FRAME = Color3.fromRGB(34, 36, 32)

local function deco(parent: Instance, name: string, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material, extra: { [string]: any }?): BasePart
	local e = extra or {}
	e.CanCollide = false
	e.CanQuery = false
	e.CanTouch = false
	e.CastShadow = false
	return block(parent, name, cf, size, color, material, e)
end

-- Industrial pendant lamp hanging from a ceiling at `ceilingY`.
local function pendant(parent: Instance, x: number, z: number, ceilingY: number, drop: number, range: number, color: Color3?)
	local c = color or WARM
	deco(parent, "LampCable", CFrame.new(x, ceilingY - drop / 2, z), Vector3.new(0.12, drop, 0.12), FRAME, Enum.Material.Metal)
	local shade = deco(parent, "LampShade", CFrame.new(x, ceilingY - drop - 0.4, z), Vector3.new(0.8, 2.6, 2.6), Color3.fromRGB(60, 70, 58), Enum.Material.Metal, { Shape = Enum.PartType.Cylinder })
	shade.CFrame = CFrame.new(x, ceilingY - drop - 0.4, z) * CFrame.Angles(0, 0, math.rad(90))
	local bulb = deco(parent, "LampBulb", CFrame.new(x, ceilingY - drop - 0.9, z), Vector3.new(1, 1, 1), c, Enum.Material.Neon, { Shape = Enum.PartType.Ball })
	local l = Instance.new("SpotLight")
	l.Face = Enum.NormalId.Bottom
	l.Angle = 120
	l.Range = range
	l.Brightness = 1.6
	l.Color = c
	l.Shadows = true
	l.Parent = bulb
end

-- Interior dressing for a box room: panelled walls with a dark wainscot and an orange chair
-- rail, ceiling with steel I-beams, painted floor border. `door` = { Face, Width, Height }.
local function lineInterior(m: Instance, x0: number, x1: number, z0: number, z1: number, yBase: number, h: number, wall: number, door: { any }?)
	local inset = wall / 2 + 0.16
	local runs = {
		North = { Vector3.new(x0, 0, z0 + inset), Vector3.new(x1, 0, z0 + inset), true },
		South = { Vector3.new(x0, 0, z1 - inset), Vector3.new(x1, 0, z1 - inset), true },
		West = { Vector3.new(x0 + inset, 0, z0), Vector3.new(x0 + inset, 0, z1), false },
		East = { Vector3.new(x1 - inset, 0, z0), Vector3.new(x1 - inset, 0, z1), false },
	}
	for face, r in runs do
		local a, b, alongX = r[1], r[2], r[3]
		local len = (b - a).Magnitude - wall * 2
		local mid = (a + b) / 2
		local pieces = { { mid, len } }
		local isDoor = door and door[1] == face
		if isDoor then
			local dw = door[2]
			local segLen = (len - dw) / 2
			local dir = if alongX then Vector3.new(1, 0, 0) else Vector3.new(0, 0, 1)
			pieces = { { mid - dir * (dw / 2 + segLen / 2), segLen }, { mid + dir * (dw / 2 + segLen / 2), segLen } }
		end
		local function sz(l: number, hh: number, t: number): Vector3
			return if alongX then Vector3.new(l, hh, t) else Vector3.new(t, hh, l)
		end
		for _, p in pieces do
			local c, l = p[1], p[2]
			deco(m, "Liner", CFrame.new(c.X, yBase + h / 2, c.Z), sz(l, h - 0.2, 0.3), INTERIOR, Enum.Material.SmoothPlastic)
			deco(m, "Wainscot", CFrame.new(c.X, yBase + 2, c.Z), sz(l, 4, 0.36), INTERIOR_LOW, Enum.Material.Metal)
			deco(m, "ChairRail", CFrame.new(c.X, yBase + 4.1, c.Z), sz(l, 0.3, 0.42), ORANGE, Enum.Material.SmoothPlastic)
			-- vertical panel seams
			local n = math.floor(l / 6)
			for i = 1, n - 1 do
				local t = -l / 2 + i * l / n
				local off = if alongX then Vector3.new(t, 0, 0) else Vector3.new(0, 0, t)
				deco(m, "Seam", CFrame.new(c.X + off.X, yBase + h / 2 + 2, c.Z + off.Z), sz(0.15, h - 4.4, 0.4), INTERIOR_LOW, Enum.Material.Metal)
			end
		end
		if isDoor and door then
			-- liner over the doorway
			local lintelH = h - door[3]
			if lintelH > 0.3 then
				deco(m, "Liner", CFrame.new(mid.X, yBase + door[3] + lintelH / 2, mid.Z), sz(door[2], lintelH, 0.3), INTERIOR, Enum.Material.SmoothPlastic)
			end
		end
	end
	-- ceiling + I-beams
	local w, d = x1 - x0, z1 - z0
	local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	deco(m, "Ceiling", CFrame.new(cx, yBase + h - 0.1, cz), Vector3.new(w - wall, 0.2, d - wall), Color3.fromRGB(70, 72, 66), Enum.Material.Metal)
	local beamsAlongX = w <= d
	local span = if beamsAlongX then d else w
	local count = math.max(2, math.floor(span / 9))
	for i = 1, count do
		local t = -span / 2 + i * span / (count + 1)
		local pos = if beamsAlongX then Vector3.new(cx, yBase + h - 0.8, cz + t) else Vector3.new(cx + t, yBase + h - 0.8, cz)
		local len = (if beamsAlongX then w else d) - wall
		deco(m, "IBeamWeb", CFrame.new(pos), if beamsAlongX then Vector3.new(len, 1.2, 0.25) else Vector3.new(0.25, 1.2, len), Color3.fromRGB(90, 94, 98), Enum.Material.Metal)
		deco(m, "IBeamFlange", CFrame.new(pos - Vector3.new(0, 0.6, 0)), if beamsAlongX then Vector3.new(len, 0.2, 0.9) else Vector3.new(0.9, 0.2, len), Color3.fromRGB(90, 94, 98), Enum.Material.Metal)
	end
	-- painted floor border + darker centre
	deco(m, "FloorCenter", CFrame.new(cx, yBase + 0.03, cz), Vector3.new(w - wall - 6, 0.06, d - wall - 6), Color3.fromRGB(96, 96, 92), Enum.Material.Concrete)
	for _, s in { -1, 1 } do
		deco(m, "FloorLine", CFrame.new(cx, yBase + 0.05, cz + s * (d / 2 - wall - 2.8)), Vector3.new(w - wall - 5, 0.06, 0.35), Color3.fromRGB(236, 190, 50), Enum.Material.SmoothPlastic)
		deco(m, "FloorLine", CFrame.new(cx + s * (w / 2 - wall - 2.8), yBase + 0.05, cz), Vector3.new(0.35, 0.06, d - wall - 5), Color3.fromRGB(236, 190, 50), Enum.Material.SmoothPlastic)
	end
end

-- A framed exterior window (frame + dark glass + sill).
local function exteriorWindow(m: Instance, cf: CFrame, w: number, h: number)
	deco(m, "WindowFrame", cf, Vector3.new(w + 0.6, h + 0.6, 0.3), FRAME, Enum.Material.Metal)
	deco(m, "WindowGlass", cf * CFrame.new(0, 0, -0.12), Vector3.new(w, h, 0.1), Color3.fromRGB(70, 90, 96), Enum.Material.Glass, { Transparency = 0.15, Reflectance = 0.25 })
	deco(m, "WindowGlow", cf * CFrame.new(0, -h * 0.25, -0.06), Vector3.new(w - 0.2, h * 0.4, 0.05), Color3.fromRGB(255, 196, 120), Enum.Material.Neon, { Transparency = 0.6 })
	deco(m, "WindowBar", cf * CFrame.new(0, 0, -0.2), Vector3.new(0.2, h, 0.1), FRAME, Enum.Material.Metal)
	deco(m, "Sill", cf * CFrame.new(0, -h / 2 - 0.4, -0.3), Vector3.new(w + 1, 0.25, 0.7), CONCRETE_DARK, Enum.Material.Concrete)
end

-- Single-story prefab building with a door gap on one face: concrete footing, corrugated
-- walls between concrete pilasters, framed windows, a parapet roof, and a finished interior.
local function building(parent: Instance, name: string, center: Vector3, size: Vector3, doorFace: string, sign: string, doorWidth: number?): Model
	local m = Kit.Model(name, parent)
	local wall = 1.2
	local h = size.Y
	local base = center + Vector3.new(0, h / 2, 0)
	local hx, hz = size.X / 2, size.Z / 2
	local door = doorWidth or 12
	local doorH = 11
	local faces = {
		North = { CFrame.new(base + Vector3.new(0, 0, -hz)), size.X, true, Enum.NormalId.Front },
		South = { CFrame.new(base + Vector3.new(0, 0, hz)), size.X, true, Enum.NormalId.Back },
		West = { CFrame.new(base + Vector3.new(-hx, 0, 0)), size.Z, false, Enum.NormalId.Left },
		East = { CFrame.new(base + Vector3.new(hx, 0, 0)), size.Z, false, Enum.NormalId.Right },
	}
	for face, f in faces do
		local cf, len, alongX, normal = f[1], f[2], f[3], f[4]
		local outward = (cf.Position - base).Unit
		local dir = if alongX then Vector3.new(1, 0, 0) else Vector3.new(0, 0, 1)
		local function seg(segCf: CFrame, l: number, segH: number?)
			local hh = segH or h
			block(m, "Wall", segCf, if alongX then Vector3.new(l, hh, wall) else Vector3.new(wall, hh, l), OLIVE, Enum.Material.Metal)
		end
		-- the face looks outward: a CFrame on the wall plane facing out, for windows
		local faceCf = CFrame.lookAt(cf.Position + outward * (wall / 2 + 0.1), cf.Position + outward * 10)
		local function onFace(t: number, y: number): CFrame
			return faceCf * CFrame.new(0, 0, 0) + dir * t + Vector3.new(0, y, 0)
		end
		if face == doorFace then
			local segLen = (len - door) / 2
			for _, s in { -1, 1 } do
				seg(cf + dir * (door / 2 + segLen / 2) * s, segLen)
			end
			local lintelH = h - doorH
			seg(cf + Vector3.new(0, h / 2 - lintelH / 2, 0), door, lintelH)
			local signPart = block(m, "Sign", cf + Vector3.new(0, h / 2 - lintelH / 2, 0) + outward * 0.75, if alongX then Vector3.new(door + 4, math.min(3, lintelH - 0.4), 0.3) else Vector3.new(0.3, math.min(3, lintelH - 0.4), door + 4), OLIVE_DARK, Enum.Material.SmoothPlastic)
			Kit.Sign(signPart, normal, sign)
			-- heavy steel door frame with hazard posts
			for _, s in { -1, 1 } do
				block(m, "DoorFrame", cf + dir * (door / 2 + 0.4) * s + Vector3.new(0, -h / 2 + doorH / 2, 0) + outward * 0.3, if alongX then Vector3.new(0.8, doorH, wall + 0.6) else Vector3.new(wall + 0.6, doorH, 0.8), ORANGE, Enum.Material.SmoothPlastic)
				for k = 0, 4 do
					deco(m, "DoorHazard", cf + dir * (door / 2 + 0.4) * s + Vector3.new(0, -h / 2 + 1 + k * 2.2, 0) + outward * 0.62, if alongX then Vector3.new(0.85, 1, 0.1) else Vector3.new(0.1, 1, 0.85), Color3.fromRGB(30, 30, 30), Enum.Material.SmoothPlastic)
				end
			end
			deco(m, "DoorHeader", cf + Vector3.new(0, -h / 2 + doorH + 0.3, 0) + outward * 0.35, if alongX then Vector3.new(door + 1.6, 0.6, wall + 0.6) else Vector3.new(wall + 0.6, 0.6, door + 1.6), FRAME, Enum.Material.Metal)
			-- awning + lamp over the door
			local awningCf = CFrame.new(cf.Position + outward * 3 + Vector3.new(0, -h / 2 + doorH + 1.6, 0))
			block(m, "Awning", awningCf, if alongX then Vector3.new(door + 6, 0.4, 6) else Vector3.new(6, 0.4, door + 6), OLIVE_DARK, Enum.Material.CorrodedMetal)
			deco(m, "AwningTrim", awningCf + outward * 3, if alongX then Vector3.new(door + 6.1, 0.5, 0.2) else Vector3.new(0.2, 0.5, door + 6.1), ORANGE, Enum.Material.SmoothPlastic)
			for _, s in { -1, 1 } do
				Kit.Plank(cf.Position + outward * 0.6 + dir * s * (door / 2 + 2) + Vector3.new(0, -h / 2 + doorH + 4, 0), awningCf.Position + outward * 2.8 + dir * s * (door / 2 + 2), 0.25, 0.25, { Name = "AwningStay", Color = FRAME, Material = Enum.Material.Metal, CanCollide = false, Parent = m })
			end
			local doorLamp = deco(m, "DoorLamp", awningCf * CFrame.new(0, -0.35, 0), Vector3.new(2.4, 0.2, 0.8), WARM, Enum.Material.Neon)
			local dl = Instance.new("SpotLight")
			dl.Face = Enum.NormalId.Bottom
			dl.Angle = 110
			dl.Range = 20
			dl.Brightness = 1.8
			dl.Color = WARM
			dl.Parent = doorLamp
		else
			seg(cf, len)
			-- framed windows along the face
			local n = math.max(1, math.floor(len / 11))
			for i = 1, n do
				local t = -len / 2 + i * len / (n + 1)
				exteriorWindow(m, onFace(t, h * 0.08), 4.2, 3)
			end
		end
		-- concrete pilasters at the ends and every ~12 studs (skipping the doorway)
		local pn = math.max(2, math.floor(len / 12))
		for i = 0, pn do
			local t = -len / 2 + i * len / pn
			if not (face == doorFace and math.abs(t) < door / 2 + 2) then
				block(m, "Pilaster", CFrame.new(cf.Position + dir * t + outward * 0.5), if alongX then Vector3.new(1.6, h + 0.4, wall + 1) else Vector3.new(wall + 1, h + 0.4, 1.6), CONCRETE_DARK, Enum.Material.Concrete)
			end
		end
		-- dark girt band near the top + footing
		deco(m, "Girt", CFrame.new(cf.Position + outward * 0.75 + Vector3.new(0, h / 2 - 1.6, 0)), if alongX then Vector3.new(len, 0.8, 0.3) else Vector3.new(0.3, 0.8, len), OLIVE_DARK, Enum.Material.Metal)
		local footY = Vector3.new(0, -h / 2 + 0.6, 0)
		local function footing(t: number, l: number)
			block(m, "Footing", CFrame.new(cf.Position + outward * 0.6 + footY + dir * t), if alongX then Vector3.new(l, 1.2, wall + 1.4) else Vector3.new(wall + 1.4, 1.2, l), CONCRETE, Enum.Material.Concrete)
		end
		if face == doorFace then
			local l = (len + 2 - door) / 2
			footing(-(door / 2 + l / 2), l)
			footing(door / 2 + l / 2, l)
		else
			footing(0, len + 2)
		end
	end
	block(m, "Floor", CFrame.new(center + Vector3.new(0, 0.5, 0)), Vector3.new(size.X, 1, size.Z), CONCRETE, Enum.Material.Concrete)
	block(m, "Roof", CFrame.new(center + Vector3.new(0, h + 0.6, 0)), Vector3.new(size.X + 3, 1.2, size.Z + 3), OLIVE_DARK, Enum.Material.CorrodedMetal)
	roofTrim(m, Vector3.new(center.X, h + center.Y + 1.3, center.Z), size.X + 3.4, size.Z + 3.4)
	-- parapet posts + roof vents
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			block(m, "ParapetPost", CFrame.new(center + Vector3.new(sx * (hx + 1.2), h + 2, sz * (hz + 1.2))), Vector3.new(1.2, 2.4, 1.2), CONCRETE_DARK, Enum.Material.Concrete)
		end
	end
	for i = -1, 1, 2 do
		local v = center + Vector3.new(i * hx * 0.45, h + 1.2, hz * 0.3)
		block(m, "RoofVent", CFrame.new(v + Vector3.new(0, 1, 0)), Vector3.new(2.4, 2, 2.4), METAL, Enum.Material.Metal)
		deco(m, "VentCap", CFrame.new(v + Vector3.new(0, 2.3, 0)), Vector3.new(3.2, 0.4, 3.2), FRAME, Enum.Material.Metal)
	end
	-- interior
	local y0 = center.Y + 1
	lineInterior(m, center.X - hx, center.X + hx, center.Z - hz, center.Z + hz, y0, h - 1, wall, { doorFace, door, doorH - 1 })
	local lampsX = math.max(1, math.floor(size.X / 16))
	local lampsZ = math.max(1, math.floor(size.Z / 16))
	for i = 1, lampsX do
		for j = 1, lampsZ do
			local lx = center.X - hx + i * size.X / (lampsX + 1)
			local lz = center.Z - hz + j * size.Z / (lampsZ + 1)
			pendant(m, lx, lz, center.Y + h - 0.3, 3, math.max(size.X, size.Z) * 0.6)
		end
	end
	return m
end

-- Walls ----------------------------------------------------------------------------------------------------

local function wallSegment(parent: Instance, a: Vector2, b: Vector2, inwardSign: Vector2)
	local mid = (a + b) / 2
	local len = (b - a).Magnitude
	local alongX = math.abs(b.X - a.X) > math.abs(b.Y - a.Y)
	local total = WALL_H + BELOW
	local cy = Y - BELOW + total / 2
	local size = if alongX then Vector3.new(len, total, WALL_T) else Vector3.new(WALL_T, total, len)
	block(parent, "Wall", CFrame.new(mid.X, cy, mid.Y), size, CONCRETE, Enum.Material.Concrete)
	-- darker plinth + orange stripe on the inner face
	local inward = Vector3.new(inwardSign.X, 0, inwardSign.Y)
	local plinthSize = if alongX then Vector3.new(len, 3, 0.6) else Vector3.new(0.6, 3, len)
	block(parent, "Plinth", CFrame.new(mid.X, Y + 1.5, mid.Y) + inward * (WALL_T / 2 + 0.3), plinthSize, CONCRETE_DARK, Enum.Material.Concrete)
	local stripeSize = if alongX then Vector3.new(len, 0.6, 0.2) else Vector3.new(0.2, 0.6, len)
	block(parent, "Stripe", CFrame.new(mid.X, TOP - 2, mid.Y) + inward * (WALL_T / 2 + 0.1), stripeSize, ORANGE, Enum.Material.SmoothPlastic)
	-- merlons along the outer edge of the walkway
	local outward = -inward
	local count = math.floor(len / 8)
	for i = 0, count - 1 do
		local t = (i + 0.5) / count
		local p = a:Lerp(b, t)
		local mSize = if alongX then Vector3.new(4, 4, 1.6) else Vector3.new(1.6, 4, 4)
		block(parent, "Merlon", CFrame.new(p.X, TOP + 2, p.Y) + outward * (WALL_T / 2 - 0.8), mSize, CONCRETE, Enum.Material.Concrete)
	end
	-- walkway lights (no PointLights: neon only, cheap)
	for i = 1, math.floor(len / 30) do
		local p = a:Lerp(b, i / (math.floor(len / 30) + 1))
		block(parent, "WalkLight", CFrame.new(p.X, TOP + 0.15, p.Y) + inward * (WALL_T / 2 - 0.4), Vector3.new(1, 0.3, 1), WARM, Enum.Material.Neon, { CanCollide = false })
	end
end

local function tower(parent: Instance, x: number, z: number)
	local m = Kit.Model("Tower", parent)
	local h = WALL_H + 10
	local total = h + BELOW
	block(m, "Body", CFrame.new(x, Y - BELOW + total / 2, z), Vector3.new(14, total, 14), CONCRETE_DARK, Enum.Material.Concrete)
	block(m, "Cap", CFrame.new(x, Y + h + 0.5, z), Vector3.new(16, 1, 16), OLIVE_DARK, Enum.Material.DiamondPlate)
	block(m, "Band", CFrame.new(x, Y + h - 3, z), Vector3.new(14.3, 1, 14.3), ORANGE, Enum.Material.SmoothPlastic)
	for _, o in { Vector3.new(6.5, 0, 6.5), Vector3.new(-6.5, 0, 6.5), Vector3.new(6.5, 0, -6.5), Vector3.new(-6.5, 0, -6.5) } do
		block(m, "Merlon", CFrame.new(Vector3.new(x, Y + h + 2.5, z) + o), Vector3.new(3, 3, 3), CONCRETE, Enum.Material.Concrete)
	end
	-- floodlight pointing into the yard
	local head = block(m, "Flood", CFrame.lookAt(Vector3.new(x, Y + h - 1, z), Vector3.new(0, Y, 900)), Vector3.new(3, 2, 1), WARM, Enum.Material.Neon)
	local spot = light(head, "SpotLight", 90, 2.2, WARM, Enum.NormalId.Front)
	spot.Angle = 60
	return Vector3.new(x, Y + h + 1, z)
end

-- Turrets --------------------------------------------------------------------------------------------------

local function turret(parent: Instance, at: Vector3, name: string)
	local m = Kit.Model(name, parent)
	block(m, "Mount", CFrame.new(at + Vector3.new(0, 1, 0)), Vector3.new(4.4, 2, 4.4), METAL, Enum.Material.DiamondPlate)
	local headModel = Kit.Model("Head", m)
	local pivot = CFrame.new(at + Vector3.new(0, 3.4, 0))
	local housing = block(headModel, "Housing", pivot, Vector3.new(3.4, 2.4, 3.6), OLIVE_DARK, Enum.Material.Metal)
	block(headModel, "Stripe", pivot * CFrame.new(0, 1.25, 0), Vector3.new(3.5, 0.2, 3.7), ORANGE, Enum.Material.SmoothPlastic)
	for _, sx in { -0.7, 0.7 } do
		block(headModel, "Barrel", pivot * CFrame.new(sx, 0.2, -3.4), Vector3.new(0.45, 0.45, 3.6), STEEL, Enum.Material.Metal)
	end
	local eye = block(headModel, "Sensor", pivot * CFrame.new(0, 0.6, -1.85), Vector3.new(0.8, 0.4, 0.2), Color3.fromRGB(255, 60, 40), Enum.Material.Neon, { CanCollide = false })
	local muzzle = Instance.new("Attachment")
	muzzle.Name = "Muzzle"
	muzzle.Position = Vector3.new(0, 0.2, -5.3)
	muzzle.Parent = housing
	headModel.PrimaryPart = housing
	m.PrimaryPart = housing
	eye:SetAttribute("IsSensor", true)
	CollectionService:AddTag(m, "BaseTurret")
	return m
end

-- Gate ---------------------------------------------------------------------------------------------------

local function gate(parent: Instance)
	local g = Base.Gate
	local m = Kit.Model("MainGate", parent)
	local z = OUT.Min.Y
	local half = g.Width / 2
	-- the two leaves (BaseService slides them sideways into the wall)
	local leafW = half + 0.5
	for _, side in { -1, 1 } do
		local leaf = Kit.Model("Leaf", m)
		local closedX = g.X + side * (leafW / 2 - 0.25)
		local cf = CFrame.new(closedX, Y + g.Height / 2, z)
		local slab = block(leaf, "Slab", cf, Vector3.new(leafW, g.Height, 2.6), METAL, Enum.Material.DiamondPlate)
		for i = 1, 4 do
			block(leaf, "Rib", cf * CFrame.new(0, -g.Height / 2 + i * g.Height / 5, 0), Vector3.new(leafW, 0.8, 3.2), OLIVE_DARK, Enum.Material.Metal)
		end
		-- hazard chevrons on the meeting edge
		for i = 0, 6 do
			block(leaf, "Hazard", cf * CFrame.new(-side * (leafW / 2 - 0.7), -g.Height / 2 + 1.5 + i * 2.8, 0) * CFrame.Angles(0, 0, math.rad(35 * side)), Vector3.new(1.6, 1.2, 3.3), if i % 2 == 0 then ORANGE else Color3.fromRGB(30, 30, 30), Enum.Material.SmoothPlastic, { CanCollide = false })
		end
		leaf.PrimaryPart = slab
		leaf:SetAttribute("Side", side)
		leaf:SetAttribute("ClosedX", closedX)
		leaf:SetAttribute("Slide", leafW + 1)
		CollectionService:AddTag(leaf, "GateLeaf")
	end
	-- lintel over the opening (keeps the walkway continuous) + signs
	local lintelH = WALL_H - g.Height
	local lintel = block(m, "Lintel", CFrame.new(g.X, Y + g.Height + lintelH / 2, z), Vector3.new(g.Width + 0.2, lintelH, WALL_T), CONCRETE, Enum.Material.Concrete)
	local outSign = block(m, "SignOut", CFrame.new(g.X, Y + g.Height + lintelH / 2, z - WALL_T / 2 - 0.2), Vector3.new(g.Width - 2, lintelH - 0.8, 0.3), OLIVE_DARK, Enum.Material.SmoothPlastic)
	Kit.Sign(outSign, Enum.NormalId.Front, "CHRONOS OUTPOST 7")
	local inSign = block(m, "SignIn", CFrame.new(g.X, Y + g.Height + lintelH / 2, z + WALL_T / 2 + 0.2), Vector3.new(g.Width - 2, lintelH - 0.8, 0.3), OLIVE_DARK, Enum.Material.SmoothPlastic)
	Kit.Sign(inSign, Enum.NormalId.Back, "KEEP THE GATE SHUT")
	-- big pillars framing the gate, with warning beacons
	for _, side in { -1, 1 } do
		local x = g.X + side * (half + 3)
		block(m, "Pillar", CFrame.new(x, Y - BELOW / 2 + (WALL_H + 6) / 2, z), Vector3.new(6, WALL_H + 6 + BELOW, WALL_T + 4), CONCRETE_DARK, Enum.Material.Concrete)
		for i = 0, 5 do
			block(m, "PillarHazard", CFrame.new(x, Y + 2 + i * 3, z - WALL_T / 2 - 2.05), Vector3.new(6.05, 1.4, 0.2), if i % 2 == 0 then ORANGE else Color3.fromRGB(30, 30, 30), Enum.Material.SmoothPlastic)
		end
		local beacon = block(m, "Beacon", CFrame.new(x, Y + WALL_H + 6.8, z), Vector3.new(2.4, 1.6, 2.4), Color3.fromRGB(90, 20, 20), Enum.Material.SmoothPlastic, { Shape = Enum.PartType.Cylinder })
		beacon.CFrame = CFrame.new(x, Y + WALL_H + 6.8, z) * CFrame.Angles(0, 0, math.rad(90))
		local bl = light(beacon, "PointLight", 40, 0, Color3.fromRGB(255, 40, 30))
		bl.Name = "BeaconLight"
		CollectionService:AddTag(beacon, "GateBeacon")
	end
	-- control panels: inside, outside, on the gatehouse walkway
	local function panel(pos: Vector3, facing: Vector3, label: string)
		local pm = Kit.Model("GatePanel", m)
		local cf = CFrame.lookAt(pos + Vector3.new(0, 2.5, 0), pos + Vector3.new(0, 2.5, 0) + facing)
		local body = block(pm, "Body", cf, Vector3.new(3, 5, 1.2), OLIVE_DARK, Enum.Material.Metal)
		local screen = block(pm, "Screen", cf * CFrame.new(0, 1, -0.65), Vector3.new(2.4, 1.6, 0.1), Color3.fromRGB(40, 20, 15), Enum.Material.Neon)
		Kit.Sign(screen, Enum.NormalId.Front, label, ORANGE, Color3.fromRGB(30, 16, 12))
		block(pm, "Lever", cf * CFrame.new(0, -0.6, -0.9) * CFrame.Angles(math.rad(30), 0, 0), Vector3.new(0.4, 1.6, 0.4), Color3.fromRGB(200, 40, 30), Enum.Material.Neon)
		pm.PrimaryPart = body
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "GatePrompt"
		prompt.ActionText = "Open Gate"
		prompt.ObjectText = "Main Gate"
		prompt.HoldDuration = 0.6
		prompt.MaxActivationDistance = 11
		prompt.RequiresLineOfSight = false
		prompt.Parent = body
		CollectionService:AddTag(pm, "GateControl")
	end
	panel(Vector3.new(g.X + half + 7, Y, z + WALL_T / 2 + 13), Vector3.new(0, 0, 1), "GATE")
	panel(Vector3.new(g.X - half - 10, Y, z - WALL_T / 2 - 5), Vector3.new(0, 0, -1), "GATE")
	panel(Vector3.new(g.X, TOP, z + 1.5), Vector3.new(0, 0, 1), "GATE")
	-- where the gate is (for the dino AI and turrets)
	local marker = block(m, "GateMarker", CFrame.new(g.X, Y + 3, z), Vector3.new(g.Width, 6, 1), Color3.new(), Enum.Material.SmoothPlastic, { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	CollectionService:AddTag(marker, "GateMarker")
	return m
end

-- Command HQ (two floors + balcony) --------------------------------------------------------------------------

local function hq(parent: Instance, terminals: Instance)
	local m = Kit.Model("CommandHQ", parent)
	local x0, x1, z0, z1 = -48, 48, 940, 990
	local f1, f2 = 14, 12 -- floor heights
	local wall = 1.4
	local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	local w, d = x1 - x0, z1 - z0
	local function wallsFor(yBase: number, h: number, doorW: number, doorH: number, tag: string)
		-- north (door), south, west, east
		local seg = (w - doorW) / 2
		for _, s in { -1, 1 } do
			block(m, tag .. "WallN", CFrame.new(cx + s * (doorW / 2 + seg / 2), yBase + h / 2, z0), Vector3.new(seg, h, wall), OLIVE, Enum.Material.Metal)
		end
		block(m, tag .. "Lintel", CFrame.new(cx, yBase + doorH + (h - doorH) / 2, z0), Vector3.new(doorW, h - doorH, wall), OLIVE, Enum.Material.Metal)
		block(m, tag .. "WallS", CFrame.new(cx, yBase + h / 2, z1), Vector3.new(w, h, wall), OLIVE, Enum.Material.Metal)
		block(m, tag .. "WallW", CFrame.new(x0, yBase + h / 2, cz), Vector3.new(wall, h, d), OLIVE, Enum.Material.Metal)
		block(m, tag .. "WallE", CFrame.new(x1, yBase + h / 2, cz), Vector3.new(wall, h, d), OLIVE, Enum.Material.Metal)
		-- framed windows on every face (north skips the doorway)
		local wy = yBase + h * 0.55
		for i = 1, 8 do
			local x = x0 + i * w / 9
			if math.abs(x - cx) > doorW / 2 + 3 then
				exteriorWindow(m, CFrame.lookAt(Vector3.new(x, wy, z0 - wall / 2 - 0.1), Vector3.new(x, wy, z0 - 10)), 4.6, 3.2)
			end
			exteriorWindow(m, CFrame.lookAt(Vector3.new(x, wy, z1 + wall / 2 + 0.1), Vector3.new(x, wy, z1 + 10)), 4.6, 3.2)
		end
		for i = 1, 4 do
			local z = z0 + i * d / 5
			exteriorWindow(m, CFrame.lookAt(Vector3.new(x0 - wall / 2 - 0.1, wy, z), Vector3.new(x0 - 10, wy, z)), 4.6, 3.2)
			exteriorWindow(m, CFrame.lookAt(Vector3.new(x1 + wall / 2 + 0.1, wy, z), Vector3.new(x1 + 10, wy, z)), 4.6, 3.2)
		end
		-- concrete pilasters at the corners and between window bays
		for _, x in { x0, x0 + w / 3, x1 - w / 3, x1 } do
			block(m, tag .. "Pilaster", CFrame.new(x, yBase + h / 2, z0 - 0.5), Vector3.new(1.8, h, wall + 1), CONCRETE_DARK, Enum.Material.Concrete)
		end
		for _, z in { z0, z1 } do
			for _, x in { x0, x1 } do
				block(m, tag .. "Corner", CFrame.new(x, yBase + h / 2, z), Vector3.new(2.4, h, 2.4), CONCRETE_DARK, Enum.Material.Concrete)
			end
		end
	end
	-- ground floor
	block(m, "Floor1", CFrame.new(cx, Y + 0.5, cz), Vector3.new(w, 1, d), CONCRETE, Enum.Material.Concrete)
	wallsFor(Y, f1, 14, 10, "F1")
	-- slab between floors, extended north as the balcony
	local slabY = Y + f1 + 0.5
	block(m, "Slab", CFrame.new(cx, slabY, cz - 4), Vector3.new(w, 1, d + 8), CONCRETE_DARK, Enum.Material.Concrete)
	block(m, "SlabTrim", CFrame.new(cx, slabY, z0 - 8.1), Vector3.new(w, 1.1, 0.3), ORANGE, Enum.Material.SmoothPlastic)
	-- balcony railing
	block(m, "BalconyRail", CFrame.new(cx, slabY + 3.5, z0 - 7.8), Vector3.new(w, 0.4, 0.4), METAL, Enum.Material.Metal)
	for i = 0, 12 do
		block(m, "BalconyPost", CFrame.new(x0 + 6 + i * (w - 6) / 12, slabY + 2, z0 - 7.8), Vector3.new(0.4, 3, 0.4), METAL, Enum.Material.Metal)
	end
	block(m, "BalconyRailE", CFrame.new(x1 - 0.2, slabY + 3.5, z0 - 4), Vector3.new(0.4, 0.4, 8), METAL, Enum.Material.Metal)
	-- second floor
	local y2 = Y + f1 + 1
	wallsFor(y2, f2, 10, 9, "F2")
	block(m, "Roof", CFrame.new(cx, y2 + f2 + 0.6, cz), Vector3.new(w + 3, 1.2, d + 3), OLIVE_DARK, Enum.Material.CorrodedMetal)
	roofTrim(m, Vector3.new(cx, y2 + f2 + 1.3, cz), w + 3.4, d + 3.4)
	-- outside stairs up to the balcony (west end)
	stairs(m, Vector3.new(x0 - 26, Y, z0 - 4), Vector3.new(1, 0, 0), 7.5, 15, 1, 1.75)
	-- signs
	local sign1 = block(m, "Sign1", CFrame.new(cx, Y + 12.6, z0 - wall / 2 - 0.2), Vector3.new(20, 2.2, 0.3), OLIVE_DARK, Enum.Material.SmoothPlastic)
	Kit.Sign(sign1, Enum.NormalId.Front, "COMMAND HQ")
	local sign2 = block(m, "Sign2", CFrame.new(cx, y2 + 10.4, z0 - wall / 2 - 0.2), Vector3.new(22, 2.4, 0.3), OLIVE_DARK, Enum.Material.SmoothPlastic)
	Kit.Sign(sign2, Enum.NormalId.Front, "OPERATIONS & LABS")
	-- finished interiors + pendant lights on both floors
	lineInterior(m, x0, x1, z0, z1, Y + 1, f1 - 1, wall, { "North", 14, 9 })
	lineInterior(m, x0, x1, z0, z1, y2, f2, wall, { "North", 10, 8.5 })
	for _, lx in { -30, -10, 10, 30 } do
		for _, lz in { 952, 978 } do
			pendant(m, lx, lz, Y + f1 - 0.2, 2.2, 30)
			pendant(m, lx, lz, y2 + f2 - 0.2, 2, 28, Color3.fromRGB(205, 230, 255))
		end
	end
	-- ground floor: supply store (west wall), contracts (east wall), codes radio by the door
	local Stands = require(script.Parent.Stands)
	local o1, f1d = Stands.AgainstWall(Vector3.new(x0 + wall / 2, Y + 1, cz), Vector3.new(1, 0, 0))
	Stands.Build(terminals, "Store", o1, f1d, "SUPPLY STORE")
	local o2, f2d = Stands.AgainstWall(Vector3.new(x1 - wall / 2, Y + 1, cz), Vector3.new(-1, 0, 0))
	Stands.Build(terminals, "Quests", o2, f2d, "CONTRACTS")
	local o3, f3d = Stands.AgainstWall(Vector3.new(-26, Y + 1, z1 - wall / 2), Vector3.new(0, 0, -1))
	Stands.Build(terminals, "Codes", o3, f3d, "RADIO · CODES")
	local mess = Kit.Model("MessHall", m)
	local board = block(mess, "LeaderboardWall", CFrame.new(14, Y + 7, z1 - wall / 2 - 0.6), Vector3.new(38, 10, 0.6), OLIVE_DARK, Enum.Material.Metal)
	board:SetAttribute("Leaderboard", true)
	board:SetAttribute("BoardFace", "Front")
	-- mess tables with benches in the middle of the hall
	for _, tx in { -16, 16 } do
		for _, tz in { 958, 970 } do
			block(m, "Table", CFrame.new(tx, Y + 3.6, tz), Vector3.new(10, 0.4, 3.4), Color3.fromRGB(110, 96, 70), Enum.Material.WoodPlanks)
			for _, lx in { -4, 4 } do
				block(m, "TableLeg", CFrame.new(tx + lx, Y + 2.2, tz), Vector3.new(0.5, 2.6, 2.8), METAL, Enum.Material.Metal)
			end
			for _, s in { -1, 1 } do
				block(m, "Bench", CFrame.new(tx, Y + 2.2, tz + s * 2.6), Vector3.new(9, 0.35, 1.2), Color3.fromRGB(96, 82, 60), Enum.Material.WoodPlanks)
				block(m, "BenchLeg", CFrame.new(tx, Y + 1.6, tz + s * 2.6), Vector3.new(8, 1.2, 0.4), METAL, Enum.Material.Metal)
			end
			deco(m, "Tray", CFrame.new(tx - 2, Y + 3.85, tz), Vector3.new(1.6, 0.1, 1.1), STEEL, Enum.Material.Metal)
			deco(m, "Mug", CFrame.new(tx + 1.5, Y + 4.15, tz + 0.6), Vector3.new(0.5, 0.7, 0.5), Color3.fromRGB(200, 200, 190), Enum.Material.SmoothPlastic)
		end
	end
	-- vending machine + water cooler by the door
	local vend = block(m, "Vending", CFrame.new(-12, Y + 4.5, z0 + 3), Vector3.new(4, 7, 3), Color3.fromRGB(150, 40, 34), Enum.Material.Metal)
	local vendFace = deco(m, "VendFace", vend.CFrame * CFrame.new(-0.4, 0.6, 1.52), Vector3.new(2.6, 4.6, 0.05), Color3.fromRGB(255, 210, 150), Enum.Material.Neon, { Transparency = 0.2 })
	vendFace.CFrame = vend.CFrame * CFrame.new(-0.4, 0.6, 1.52)
	light(vendFace, "PointLight", 8, 0.7, Color3.fromRGB(255, 200, 150))
	block(m, "Cooler", CFrame.new(12, Y + 3, z0 + 3), Vector3.new(2, 4, 2), Color3.fromRGB(220, 220, 214), Enum.Material.SmoothPlastic)
	deco(m, "CoolerJug", CFrame.new(12, Y + 6, z0 + 3) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(2, 1.6, 1.6), Color3.fromRGB(120, 180, 230), Enum.Material.Glass, { Shape = Enum.PartType.Cylinder, Transparency = 0.3 })
	-- second floor: map (west), journal + skills (south wall), gene lab (east)
	local o4, f4d = Stands.AgainstWall(Vector3.new(x0 + wall / 2, y2, cz), Vector3.new(1, 0, 0))
	Stands.Build(terminals, "Map", o4, f4d, "EXPEDITION MAP")
	local o5, f5d = Stands.AgainstWall(Vector3.new(-14, y2, z1 - wall / 2), Vector3.new(0, 0, -1))
	Stands.Build(terminals, "Journal", o5, f5d, "DINO JOURNAL")
	local o6, f6d = Stands.AgainstWall(Vector3.new(14, y2, z1 - wall / 2), Vector3.new(0, 0, -1))
	Stands.Build(terminals, "Skills", o6, f6d, "TRAINING · SKILLS")
	local o7, f7d = Stands.AgainstWall(Vector3.new(x1 - wall / 2, y2, cz), Vector3.new(-1, 0, 0))
	Stands.Build(terminals, "GeneLab", o7, f7d, "GENE LAB")
	-- lab benches + monitors between the stands
	for _, bx in { -24, 24 } do
		block(m, "LabBench", CFrame.new(bx, y2 + 1.8, 952), Vector3.new(10, 0.4, 3), Color3.fromRGB(200, 200, 194), Enum.Material.SmoothPlastic)
		block(m, "LabBenchBase", CFrame.new(bx, y2 + 0.8, 952), Vector3.new(9.4, 1.6, 2.6), METAL, Enum.Material.Metal)
		for k = -1, 1 do
			local mon = deco(m, "Monitor", CFrame.new(bx + k * 3, y2 + 3, 952.6), Vector3.new(2.2, 1.4, 0.2), FRAME, Enum.Material.Metal)
			deco(m, "MonitorScreen", mon.CFrame * CFrame.new(0, 0, -0.11), Vector3.new(2, 1.2, 0.02), if k == 0 then Color3.fromRGB(90, 255, 160) else Color3.fromRGB(90, 200, 255), Enum.Material.Neon)
		end
	end
	-- flagpoles flanking the entrance
	for _, s in { -1, 1 } do
		local fx = s * 16
		block(m, "FlagBase", CFrame.new(fx, Y + 0.6, z0 - 14), Vector3.new(2.4, 1.2, 2.4), CONCRETE_DARK, Enum.Material.Concrete)
		Kit.Beam(Vector3.new(fx, Y + 1, z0 - 14), Vector3.new(fx, Y + 30, z0 - 14), 0.4, { Name = "FlagPole", Color = STEEL, Material = Enum.Material.Metal, Parent = m })
		local flag = deco(m, "Flag", CFrame.new(fx + s * 3.2, Y + 27, z0 - 14) * CFrame.Angles(0, 0, math.rad(-3 * s)), Vector3.new(6, 3.6, 0.1), if s < 0 then ORANGE else OLIVE_DARK, Enum.Material.Fabric)
		Kit.Sign(flag, Enum.NormalId.Front, if s < 0 then "CHRONOS" else "OUTPOST 7", if s < 0 then Color3.fromRGB(30, 30, 30) else ORANGE, if s < 0 then ORANGE else OLIVE_DARK)
		deco(m, "Finial", CFrame.new(fx, Y + 30.4, z0 - 14), Vector3.new(0.8, 0.8, 0.8), Color3.fromRGB(230, 180, 50), Enum.Material.Metal, { Shape = Enum.PartType.Ball })
	end
	-- roof: comms mast with beacon
	local roofY = y2 + f2 + 1.2
	for i = 0, 3 do
		local a = i * math.pi / 2 + math.pi / 4
		Kit.Beam(Vector3.new(30 + math.cos(a) * 4, roofY, 975 + math.sin(a) * 4), Vector3.new(30, roofY + 34, 975), 0.7, { Name = "Strut", Color = METAL, Material = Enum.Material.Metal, Parent = m })
	end
	local beacon = block(m, "MastBeacon", CFrame.new(30, roofY + 35, 975), Vector3.new(2, 2, 2), Color3.fromRGB(255, 40, 40), Enum.Material.Neon, { Shape = Enum.PartType.Ball })
	light(beacon, "PointLight", 20, 1, Color3.fromRGB(255, 40, 40))
	return Vector3.new(-10, roofY, 965)
end

-- Yard dressing --------------------------------------------------------------------------------------------

local function floodPole(parent: Instance, pos: Vector3, lookAt: Vector3)
	block(parent, "Pole", CFrame.new(pos + Vector3.new(0, 9, 0)), Vector3.new(0.9, 18, 0.9), METAL, Enum.Material.Metal)
	local head = block(parent, "FloodHead", CFrame.lookAt(pos + Vector3.new(0, 18, 0), lookAt), Vector3.new(3, 1.6, 1), WARM, Enum.Material.Neon)
	local spot = light(head, "SpotLight", 60, 2, WARM, Enum.NormalId.Front)
	spot.Angle = 80
end

local function barrier(parent: Instance, cf: CFrame)
	block(parent, "Barrier", cf * CFrame.new(0, 1.5, 0), Vector3.new(8, 3, 2), CONCRETE, Enum.Material.Concrete)
	block(parent, "BarrierStripe", cf * CFrame.new(0, 2.2, 0), Vector3.new(8.05, 0.6, 2.05), ORANGE, Enum.Material.SmoothPlastic)
end

local function sandbags(parent: Instance, cf: CFrame, length: number)
	for i = 0, length - 1 do
		for row = 0, 1 do
			block(parent, "Sandbag", cf * CFrame.new(-length * 1.3 + i * 2.6 + row * 1.3, 0.55 + row * 1.05, 0), Vector3.new(2.5, 1.1, 1.6), Color3.fromRGB(160, 146, 110), Enum.Material.Fabric)
		end
	end
end

local function timeGate(parent: Instance, center: Vector3)
	local m = Kit.Model("TimeGate", parent)
	block(m, "Platform", CFrame.new(center + Vector3.new(0, 1, 0)) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(2, 36, 36), CONCRETE, Enum.Material.DiamondPlate, { Shape = Enum.PartType.Cylinder })
	local ringCenter = center + Vector3.new(0, 16, 0)
	local radius, segments = 12.5, 26
	for i = 1, segments do
		local a = (i - 1) / segments * math.pi * 2
		local cf = CFrame.new(ringCenter) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(0, 0, a) * CFrame.new(0, radius, 0)
		local broken = (i == 6 or i == 7 or i == 19)
		block(m, "RingSegment", if broken then cf * CFrame.new(0, 1.2, 0) * CFrame.Angles(0.3, 0.2, 0.4) else cf, Vector3.new(3.2, 3, 4), if i % 4 == 0 then ORANGE else METAL, Enum.Material.Metal)
	end
	for _, side in { -1, 1 } do
		block(m, "Pylon", CFrame.new(ringCenter + Vector3.new(0, -2, side * 17)), Vector3.new(4, 28, 4), OLIVE_DARK, Enum.Material.Metal)
	end
	local core = block(m, "Core", CFrame.new(ringCenter), Vector3.new(0.4, 21, 21), Color3.fromRGB(120, 200, 255), Enum.Material.ForceField, { Shape = Enum.PartType.Cylinder, Transparency = 0.4, CanCollide = false })
	CollectionService:AddTag(core, "TimeGateCore")
	light(core, "PointLight", 36, 2, Color3.fromRGB(140, 200, 255))
	for _, side in { -1, 1 } do
		local att = Instance.new("Attachment")
		att.Position = Vector3.new(0, side * 9, 0)
		att.Parent = core
		local sparks = Instance.new("ParticleEmitter")
		sparks.Name = "Sparks"
		sparks.Texture = VfxTextures.Spark
		sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
		sparks.Color = ColorSequence.new(Color3.fromRGB(150, 220, 255), Color3.fromRGB(255, 160, 60))
		sparks.LightEmission = 1
		sparks.Brightness = 3
		sparks.LightInfluence = 0
		sparks.Size = NumberSequence.new(0.6, 0)
		sparks.Speed = NumberRange.new(10, 25)
		sparks.SpreadAngle = Vector2.new(80, 80)
		sparks.Lifetime = NumberRange.new(0.3, 0.7)
		sparks.Acceleration = Vector3.new(0, -40, 0)
		sparks.Rate = 25
		sparks.Parent = att
	end
	m.PrimaryPart = core
end

-- frame: where the stall sits and which way its open front faces (its local -Z). (v95: the stalls
-- face the runway so players coming off the spawn pad see them.)
local function traderStall(parent: Instance, terminals: Instance, frame: CFrame)
	for _, old in { parent:FindFirstChild("SalvageTrader"), terminals:FindFirstChild("TraderStand") } do
		if old then
			old:Destroy()
		end
	end
	local F = frame
	local function at(x: number, y: number, z: number): CFrame
		return F * CFrame.new(x, y, z)
	end
	local m = Kit.Model("SalvageTrader", parent)
	block(m, "Deck", at(0, 0.4, 0), Vector3.new(26, 0.8, 18), Color3.fromRGB(96, 78, 56), Enum.Material.WoodPlanks)
	for _, o in { Vector3.new(-12, 0, -8), Vector3.new(12, 0, -8), Vector3.new(-12, 0, 8), Vector3.new(12, 0, 8) } do
		block(m, "Post", at(o.X, 7.5, o.Z), Vector3.new(1, 15, 1), METAL, Enum.Material.Metal)
	end
	block(m, "Awning", at(0, 15.5, 0) * CFrame.Angles(math.rad(-8), 0, 0), Vector3.new(28, 0.4, 20), ORANGE, Enum.Material.Fabric)
	-- striped valance along the front edge
	for i = 0, 13 do
		deco(m, "Valance", at(-13 + i * 2, 14, -10.2), Vector3.new(2, 1.4, 0.15), if i % 2 == 0 then ORANGE else Color3.fromRGB(240, 230, 210), Enum.Material.Fabric)
	end
	local sign = block(m, "Sign", at(0, 16.8, -9.6), Vector3.new(16, 2.4, 0.3), OLIVE_DARK, Enum.Material.SmoothPlastic)
	Kit.Sign(sign, Enum.NormalId.Front, "SALVAGE TRADER")
	local Stands = require(script.Parent.Stands)
	local stand = Stands.Build(terminals, "Trader", F:PointToWorldSpace(Vector3.new(0, 0.8, 3.6)), F:VectorToWorldSpace(Vector3.new(0, 0, -1)), "SELL AMBER · FOSSILS")
	if stand then
		stand.Name = "TraderStand"
	end
	local rng = Random.new(5)
	for _ = 1, 5 do
		local s = rng:NextNumber(2.5, 4)
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		block(m, "Crate", at(side * rng:NextNumber(9.5, 11), 0.8 + s / 2, rng:NextNumber(0, 7)) * CFrame.Angles(0, rng:NextNumber(-0.3, 0.3), 0), Vector3.new(s, s, s), Color3.fromRGB(110, 96, 60), Enum.Material.WoodPlanks)
	end
end
OutpostBuilder.TraderStall = traderStall

-- Crafting station (v94): an open workshop across the runway from the Salvage Trader, under an indigo awning with
-- a striped valance, ferns and fossil bones around the deck. The stand inside is Stands "Crafting".
local function craftingStall(parent: Instance, terminals: Instance, frame: CFrame)
	-- built with its open front along local +X, then turned so that front faces frame's look direction
	local F = frame * CFrame.Angles(0, math.rad(90), 0)
	local function at(x: number, y: number, z: number): CFrame
		return F * CFrame.new(x, y, z)
	end
	local old = parent:FindFirstChild("CraftingStation")
	if old then
		old:Destroy()
	end
	local oldStand = terminals:FindFirstChild("CraftingStand")
	if oldStand then
		oldStand:Destroy()
	end
	local INDIGO = Color3.fromRGB(85, 90, 215)
	local CREAM = Color3.fromRGB(240, 230, 210)
	local m = Kit.Model("CraftingStation", parent)
	block(m, "Deck", at(0, 0.4, 0), Vector3.new(16, 0.8, 21), Color3.fromRGB(96, 78, 56), Enum.Material.WoodPlanks)
	for _, o in { Vector3.new(-7.4, 0, -10), Vector3.new(7.4, 0, -10), Vector3.new(-7.4, 0, 10), Vector3.new(7.4, 0, 10) } do
		block(m, "Post", at(o.X, 7.5, o.Z), Vector3.new(1, 15, 1), METAL, Enum.Material.Metal)
	end
	block(m, "Awning", at(0, 15.5, 0) * CFrame.Angles(0, 0, math.rad(8)), Vector3.new(18, 0.4, 23), INDIGO, Enum.Material.Fabric)
	-- striped valance along the open (east) side
	for i = 0, 10 do
		deco(m, "Valance", at(8.9, 14, -10.5 + i * 2.1), Vector3.new(0.15, 1.4, 2.1), if i % 2 == 0 then INDIGO else CREAM, Enum.Material.Fabric)
	end
	local lamp = deco(m, "AwningLamp", at(1, 14.6, 0), Vector3.new(1.4, 0.4, 1.4), Color3.fromRGB(255, 220, 170), Enum.Material.Neon)
	local glow = Instance.new("PointLight")
	glow.Range = 22
	glow.Brightness = 1.6
	glow.Color = Color3.fromRGB(255, 220, 180)
	glow.Parent = lamp
	local sign = block(m, "Sign", at(8.6, 18.1, 0) * CFrame.Angles(0, math.rad(-90), 0), Vector3.new(16, 2.4, 0.3), OLIVE_DARK, Enum.Material.SmoothPlastic)
	Kit.Sign(sign, Enum.NormalId.Front, "CRAFTING STATION")
	local Stands = require(script.Parent.Stands)
	local stand = Stands.Build(terminals, "Crafting", F:PointToWorldSpace(Vector3.new(-2.2, 0.8, 0)), F:VectorToWorldSpace(Vector3.new(1, 0, 0)), "CRAFTING · ARMOUR · KITS")
	stand.Name = "CraftingStand"
	-- jungle charm: ferns and fossil bones around the deck
	local rng = Random.new(19)
	local FERN = Color3.fromRGB(70, 150, 60)
	for _, p in { Vector3.new(-8.6, 0, -11), Vector3.new(-8.6, 0, 11), Vector3.new(8.6, 0, 11.2), Vector3.new(8.6, 0, -11.2) } do
		local base = at(p.X, 0.9, p.Z)
		deco(m, "Pot", base, Vector3.new(1.6, 1.4, 1.6), Color3.fromRGB(160, 90, 50), Enum.Material.Slate)
		for k = 0, 5 do
			local a = k / 6 * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
			deco(m, "Frond", base * CFrame.Angles(0, a, 0) * CFrame.new(0, 1.5, -0.8) * CFrame.Angles(math.rad(-40), 0, 0), Vector3.new(0.6, 0.12, 2.6), FERN:Lerp(Color3.fromRGB(120, 190, 80), rng:NextNumber()), Enum.Material.Grass)
		end
	end
	local BONE = Color3.fromRGB(232, 222, 196)
	for k = 0, 2 do
		local c = at(10.5, 0.4, -6 + k * 5.5) * CFrame.Angles(0, rng:NextNumber(0, 6), math.rad(90))
		deco(m, "Rib", c * CFrame.Angles(0.4, 0, 0), Vector3.new(0.4, 3.2, 0.4), BONE, Enum.Material.Limestone)
	end
end
OutpostBuilder.CraftingStall = craftingStall
-- where the two stalls stand (yard floor Y = 23), both facing the runway (+X)
OutpostBuilder.TRADER_SPOT = CFrame.lookAt(Vector3.new(-36, 23, 903), Vector3.new(0, 23, 903))
-- v95b: the Crafting Station stands across the runway from the trader (east side, where the
-- parking bays were), so nothing sits in front of the Armory or Garage doors.
OutpostBuilder.CRAFTING_SPOT = CFrame.lookAt(Vector3.new(32, 23, 895), Vector3.new(0, 23, 895))

-- Build ----------------------------------------------------------------------------------------------------

function OutpostBuilder.Build(world: Instance)
	local folder = Kit.Folder("Outpost", world)
	local terminals = Kit.Model("Terminals", folder)
	local turrets = Kit.Model("Turrets", folder)
	local minX, maxX, minZ, maxZ = OUT.Min.X, OUT.Max.X, OUT.Min.Y, OUT.Max.Y

	-- terrain voxels round the pad up to ~24, which buried the concrete yard: clear the
	-- terrain above the yard inside the walls so the concrete (and its markings) shows
	-- (starts 2 studs below the floor so the 4-stud voxel layer that straddles it is cleared)
	workspace.Terrain:FillBlock(CFrame.new((minX + maxX) / 2, Y + 4, (minZ + maxZ) / 2), Vector3.new(maxX - minX - 2, 12, maxZ - minZ - 2), Enum.Material.Air)

	-- yard + roads
	block(folder, "Yard", CFrame.new(0, Y - 1, 900), Vector3.new(maxX - minX, 2, maxZ - minZ), Color3.fromRGB(116, 112, 104), Enum.Material.Concrete)
	block(folder, "Road", CFrame.new(0, Y + 0.05, 870), Vector3.new(26, 0.1, 140), Color3.fromRGB(74, 72, 70), Enum.Material.Asphalt)
	for zz = 812, 930, 10 do
		block(folder, "RoadDash", CFrame.new(0, Y + 0.12, zz), Vector3.new(0.6, 0.05, 4), Color3.fromRGB(240, 200, 60), Enum.Material.SmoothPlastic)
	end
	block(folder, "Apron", CFrame.new(0, Y + 0.05, 818), Vector3.new(Base.Gate.Width + 10, 0.1, 22), Color3.fromRGB(90, 88, 82), Enum.Material.DiamondPlate)
	-- road continues outside the gate
	block(folder, "OuterRoad", CFrame.new(0, Y - 0.6, minZ - 24), Vector3.new(26, 1.2, 42), Color3.fromRGB(74, 72, 70), Enum.Material.Asphalt)

	-- walls (north wall has the gate gap)
	local walls = Kit.Model("Walls", folder)
	local g = Base.Gate
	local gapL, gapR = g.X - g.Width / 2 - 6, g.X + g.Width / 2 + 6 -- pillars fill the 6 studs either side
	wallSegment(walls, Vector2.new(minX, minZ), Vector2.new(gapL, minZ), Vector2.new(0, 1))
	wallSegment(walls, Vector2.new(gapR, minZ), Vector2.new(maxX, minZ), Vector2.new(0, 1))
	wallSegment(walls, Vector2.new(minX, maxZ), Vector2.new(maxX, maxZ), Vector2.new(0, -1))
	wallSegment(walls, Vector2.new(minX, minZ), Vector2.new(minX, maxZ), Vector2.new(1, 0))
	wallSegment(walls, Vector2.new(maxX, minZ), Vector2.new(maxX, maxZ), Vector2.new(-1, 0))
	-- solid wall pieces inside the pillars, where the open leaves slide to
	for _, s in { -1, 1 } do
		block(walls, "GatePocket", CFrame.new(g.X + s * (g.Width / 2 + 3), Y - BELOW / 2 + WALL_H / 2, minZ), Vector3.new(6, WALL_H + BELOW, WALL_T), CONCRETE, Enum.Material.Concrete)
	end
	gate(folder)

	-- stairs up to the walkway on both sides of the gate (inside)
	local rise, run, steps = 1, 1.6, WALL_H
	stairs(walls, Vector3.new(-26 - steps * run, Y, minZ + WALL_T / 2 + 4), Vector3.new(1, 0, 0), 8, steps, rise, run)
	stairs(walls, Vector3.new(26 + steps * run, Y, minZ + WALL_T / 2 + 4), Vector3.new(-1, 0, 0), 8, steps, rise, run)
	-- and one at the back
	stairs(walls, Vector3.new(minX + WALL_T / 2 + 4, Y, maxZ - 12 - steps * run), Vector3.new(0, 0, 1), 8, steps, rise, run)

	-- towers + turrets
	local turretSpots = {}
	for _, c in { Vector2.new(minX, minZ), Vector2.new(maxX, minZ), Vector2.new(minX, maxZ), Vector2.new(maxX, maxZ) } do
		table.insert(turretSpots, tower(walls, c.X, c.Y))
	end
	table.insert(turretSpots, Vector3.new(g.X - g.Width / 2 - 12, Y + WALL_H, minZ))
	table.insert(turretSpots, Vector3.new(g.X + g.Width / 2 + 12, Y + WALL_H, minZ))
	table.insert(turretSpots, Vector3.new(minX, Y + WALL_H, 900))
	table.insert(turretSpots, Vector3.new(maxX, Y + WALL_H, 900))

	-- buildings
	local hqRoof = hq(folder, terminals)
	table.insert(turretSpots, hqRoof)
	for i, spot in turretSpots do
		turret(turrets, spot, "Turret" .. i)
	end

	local Stands = require(script.Parent.Stands)
	local armory = building(folder, "Armory", Vector3.new(-81, Y, 852), Vector3.new(38, 16, 48), "East", "ARMORY")
	-- weapons + gear shopfronts against the back (west) wall, facing the door
	local ao, af = Stands.AgainstWall(Vector3.new(-100 + 0.6, Y + 1, 842), Vector3.new(1, 0, 0))
	Stands.Build(terminals, "Armory", ao, af, "ARMORY · WEAPONS")
	local go, gf = Stands.AgainstWall(Vector3.new(-100 + 0.6, Y + 1, 863), Vector3.new(1, 0, 0))
	Stands.Build(terminals, "Gear", go, gf, "GEAR · SUPPLIES")
	-- gun lockers along the north + south walls, a centre display of the Amber Cannon
	for _, side in { -1, 1 } do
		local wz = 852 + side * (24 - 0.6 - 1.2)
		for i = 0, 3 do
			local lx = -94 + i * 6.5
			local locker = block(armory, "GunLocker", CFrame.new(lx, Y + 4.5, wz), Vector3.new(5.6, 7, 2.2), Color3.fromRGB(64, 72, 56), Enum.Material.Metal)
			deco(armory, "LockerGrille", locker.CFrame * CFrame.new(0, 0.6, -side * 1.12), Vector3.new(4.6, 5, 0.06), Color3.fromRGB(30, 32, 28), Enum.Material.DiamondPlate)
			deco(armory, "LockerTag", locker.CFrame * CFrame.new(0, 3, -side * 1.13), Vector3.new(2.4, 0.5, 0.05), ORANGE, Enum.Material.SmoothPlastic)
		end
	end
	local plinth = block(armory, "DisplayPlinth", CFrame.new(-76, Y + 2.2, 852), Vector3.new(4, 2.4, 7), FRAME, Enum.Material.Metal)
	deco(armory, "DisplayGlass", plinth.CFrame * CFrame.new(0, 2.3, 0), Vector3.new(3.6, 2.2, 6.6), Color3.fromRGB(180, 210, 220), Enum.Material.Glass, { Transparency = 0.75 })
	block(armory, "DisplayTop", plinth.CFrame * CFrame.new(0, 1.22, 0), Vector3.new(3.7, 0.08, 6.7), Color3.fromRGB(50, 52, 48), Enum.Material.DiamondPlate, { CanCollide = false })
	for _, s in { -1, 1 } do
		deco(armory, "DisplayGlow", plinth.CFrame * CFrame.new(s * 2.02, 0.9, 0), Vector3.new(0.06, 0.15, 6.9), ORANGE, Enum.Material.Neon)
	end
	local ok, cannon = pcall(require(ReplicatedStorage.Shared.Modules.ItemModels).Build, "AmberCannon")
	if ok and cannon then
		pcall(function()
			cannon:ScaleTo(1.7)
		end)
		for _, d in cannon:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
			end
		end
		cannon:PivotTo(plinth.CFrame * CFrame.new(0, 2.2, 0))
		cannon.Parent = armory
	end

	local garage = building(folder, "Garage", Vector3.new(81, Y, 846), Vector3.new(46, 20, 56), "West", "GARAGE", 18)
	local gso, gsf = Stands.AgainstWall(Vector3.new(104 - 0.6, Y + 1, 846), Vector3.new(-1, 0, 0))
	Stands.Build(terminals, "Garage", gso, gsf, "MOTOR POOL")
	-- two service bays: lift posts + a bike on a turntable, tool chests, chain hoist
	local VehicleBuilder = require(ReplicatedStorage.Shared.Modules.VehicleBuilder)
	for i, bz in { 828, 864 } do
		for _, k in { -1, 1 } do
			block(garage, "LiftPost", CFrame.new(82 + k * 6, Y + 5, bz), Vector3.new(1.4, 9, 1.4), Color3.fromRGB(230, 180, 40), Enum.Material.Metal)
			deco(garage, "LiftArm", CFrame.new(82 + k * 4, Y + 2.2, bz), Vector3.new(4, 0.5, 0.8), FRAME, Enum.Material.Metal)
		end
		for _, s in { -1, 1 } do
			deco(garage, "BayLine", CFrame.new(82, Y + 1.06, bz + s * 7), Vector3.new(20, 0.04, 0.4), Color3.fromRGB(236, 190, 50), Enum.Material.SmoothPlastic)
		end
		local turntable = block(garage, "Turntable", CFrame.new(82, Y + 1.25, bz) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(0.5, 11, 11), Color3.fromRGB(70, 72, 74), Enum.Material.DiamondPlate, { Shape = Enum.PartType.Cylinder })
		_ = turntable
		local ok2, show = pcall(VehicleBuilder.Build, if i == 1 then "MudRunner" else "RangerJeep", if i == 1 then "Safety" else "Olive", "Chronos")
		if ok2 and show then
			for _, d in show:GetDescendants() do
				if d:IsA("VehicleSeat") or d:IsA("Seat") then
					d:Destroy() -- a display, not a ride
				elseif d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
					d.CanTouch = false
				end
			end
			local ground = show:GetAttribute("GroundOffset") or 2
			show:PivotTo(CFrame.new(82, Y + 1.5 + ground, bz) * CFrame.Angles(0, math.rad(if i == 1 then 120 else 70), 0))
			show.Name = "Display" .. show.Name
			show.Parent = garage
		end
		-- red tool chests
		local chest = block(garage, "ToolChest", CFrame.new(96, Y + 3, bz + (if i == 1 then -6 else 6)), Vector3.new(3, 4, 5), Color3.fromRGB(190, 40, 30), Enum.Material.Metal)
		for d = 0, 3 do
			deco(garage, "Drawer", chest.CFrame * CFrame.new(-1.52, -1.4 + d * 0.9, 0), Vector3.new(0.05, 0.1, 4.4), STEEL, Enum.Material.Metal)
		end
	end
	-- chain hoist over the jeep bay (kept high so it never blocks the view of the counter)
	block(garage, "HoistRail", CFrame.new(82, Y + 17.4, 864), Vector3.new(0.8, 0.8, 20), Color3.fromRGB(230, 180, 40), Enum.Material.Metal)
	deco(garage, "HoistChain", CFrame.new(82, Y + 15.6, 860), Vector3.new(0.3, 3, 0.3), STEEL, Enum.Material.Metal)
	deco(garage, "HoistHook", CFrame.new(82, Y + 13.8, 860), Vector3.new(0.8, 0.9, 0.3), FRAME, Enum.Material.Metal)
	-- tyre racks along the north wall
	for i = 0, 4 do
		local tyre = deco(garage, "RackTyre", CFrame.new(66 + i * 3.2, Y + 2.6, 820.2) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(1.1, 3.2, 3.2), Color3.fromRGB(28, 28, 30), Enum.Material.Rubber, { Shape = Enum.PartType.Cylinder })
		_ = tyre
	end
	block(garage, "TyreRack", CFrame.new(72.4, Y + 1, 820.4), Vector3.new(17, 0.4, 1.6), FRAME, Enum.Material.Metal)

	-- v95: both stalls stand along the west edge of the runway, open side facing it, right next to
	-- the spawn pad, so new players see where to sell and craft.
	traderStall(folder, terminals, OutpostBuilder.TRADER_SPOT)
	craftingStall(folder, terminals, OutpostBuilder.CRAFTING_SPOT)
	timeGate(folder, Vector3.new(78, Y, 930))

	-- yard dressing
	for _, p in { Vector3.new(-40, Y, 840), Vector3.new(40, Y, 840), Vector3.new(-52, Y, 919), Vector3.new(50, Y, 914) } do
		floodPole(folder, p, Vector3.new(p.X * 0.3, Y, p.Z + 10))
	end
	barrier(folder, CFrame.new(-40, Y, 822) * CFrame.Angles(0, math.rad(20), 0))
	barrier(folder, CFrame.new(40, Y, 822) * CFrame.Angles(0, math.rad(-20), 0))
	_ = sandbags
	-- (yard props live in OutpostDetail, placed clear of the walk lanes)
	-- banners on the inner walls
	for _, bx in { -70, -40, 40, 70 } do
		block(folder, "Banner", CFrame.new(bx, Y + 15, maxZ - WALL_T / 2 - 0.4), Vector3.new(6, 12, 0.2), ORANGE, Enum.Material.Fabric)
		block(folder, "BannerBar", CFrame.new(bx, Y + 21.2, maxZ - WALL_T / 2 - 0.5), Vector3.new(7, 0.4, 0.4), METAL, Enum.Material.Metal)
	end

	-- spawn pad (in front of HQ)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "OutpostSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(16, 1, 16)
	spawn.CFrame = CFrame.new(0, Y + 0.1, 912)
	spawn.Color = ORANGE
	spawn.Material = Enum.Material.DiamondPlate
	spawn.Duration = 3
	spawn.Neutral = true
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = folder

	-- set dressing (walls, yard, rooftops)
	require(script.Parent.OutpostDetail).Build(folder)
	return folder
end

return OutpostBuilder
