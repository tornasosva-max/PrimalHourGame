-- LobbyBuilder (edit time; v179, was an indoor hallway): the lobby, an island under the open sky.
-- You start on a stone square, a road runs past the play pads (giant rib cages) and an amber fountain, over
-- a bridge between waterfalls and into the mouth of a giant T. rex skull: the OPEN WORLD portal. A volcano
-- smokes behind it, dinosaurs walk on the meadows both sides and fly over you.
--   require(game.ServerStorage.Build.PlaceSetup).RunAsync()   (calls BuildAsync here)
-- Everything is our own studded blocks; the only meshes are our Fernwood prop kit (trees, ferns).
-- The road runs from z = +44 to z = -300 (the portal), floor at y = 0; the island is about 200 wide.
--
-- Tags the server and clients look for:
--   LobbyPad      Model, attributes Slots (1/2/3/5), PadIndex; parts Zone (standing area), Ring1..n, Screen
--   LobbyPortal   Part, the plane of the open-world portal (LobbyController draws the swirl on it)
--   LobbyBoard    Part, front face (-Z) = the MOST NIGHTS board
--   LobbySpin     Model turned slowly by the client
--   LobbyStand    Model with a prompt, attribute Opens = "Classes" | "Shop" | "Skills" (UI/LobbyUI)
--   LobbyFire     Part, burns (attribute Rate); LobbyCloud Model, drifts; LobbySmoke Part, smokes
--   DinoWalk      Part, start of a dino path: attributes Species, Size, Speed, ZA, ZB (walks along Z);
--                 Speed 0 = stands there and roars (attribute Yaw)
--   DinoFly       Part, middle of a circle in the air: attributes Species, Size, Speed, Radius

local CollectionService = game:GetService("CollectionService")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.Game)
local PropKit = require(script.Parent.Voxel.PropKit)
local VoxelKit = require(script.Parent.Voxel.VoxelKit)

local LobbyBuilder = {}

local RGB = Color3.fromRGB
local NEON = Enum.Material.Neon
local V3 = Vector3.new

local C = {
	Navy = RGB(34, 40, 92), Ink = RGB(20, 20, 46),
	Gold = RGB(250, 184, 48), Orange = RGB(240, 116, 36), Amber = RGB(255, 158, 40), Cyan = RGB(90, 226, 255),
	Bone = RGB(232, 216, 178), BoneMid = RGB(212, 192, 150), BoneDark = RGB(180, 156, 114), BoneShade = RGB(132, 108, 78),
	Wood = RGB(150, 96, 54), WoodDark = RGB(108, 68, 42), WoodLight = RGB(190, 130, 74),
	Grass = { RGB(98, 186, 62), RGB(112, 200, 70), RGB(86, 170, 56) },
	Dirt = RGB(142, 98, 62), Sand = RGB(250, 224, 156), SandWet = RGB(228, 194, 126),
	Rock = { RGB(150, 126, 112), RGB(168, 142, 124), RGB(132, 112, 104) },
	Tile = { RGB(204, 172, 122), RGB(190, 156, 108), RGB(214, 184, 134) }, TileEdge = RGB(150, 114, 78),
	Shallow = RGB(104, 218, 226), Water = RGB(52, 186, 222), WaterDeep = RGB(30, 140, 206), Foam = RGB(226, 250, 255), Fall = RGB(140, 224, 250),
	Lava = RGB(255, 112, 30), LavaHot = RGB(255, 196, 70),
	Volcano = { RGB(116, 78, 76), RGB(98, 66, 70), RGB(134, 90, 82) },
}
LobbyBuilder.PadColors = { [1] = RGB(46, 146, 255), [2] = RGB(66, 206, 92), [3] = RGB(166, 90, 255), [5] = RGB(255, 96, 60) }
LobbyBuilder.PadNames = { [1] = "SOLO", [2] = "DUO", [3] = "TRIO", [5] = "SQUAD" }

local PORTAL = V3(0, 19, -300)
LobbyBuilder.Portal = PORTAL
LobbyBuilder.PortalRadius = 14.4

local SQUARE = V3(0, 0, 10) -- the stone square you start on
local FOUNTAIN = V3(0, 0, -112)
local PAD_Z = { -44, -80, -146, -182 }
local PAD_X = 25
local RIVER_A, RIVER_B = -210, -250 -- the water between the island and the skull
local WATER_Y = -4.6

local kit: any
local root: Folder

local function folder(name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = root
	return f
end

local function box(parent: Instance, x0: number, y0: number, z0: number, x1: number, y1: number, z1: number, col: Color3, o: any?): BasePart
	local opts = o or {}
	opts.parent = parent
	return kit:Box(math.min(x0, x1), math.min(y0, y1), math.min(z0, z1), math.max(x0, x1), math.max(y0, y1), math.max(z0, z1), col, opts)
end

local function block(parent: Instance, size: Vector3, cf: CFrame, col: Color3, o: any?): BasePart
	local opts = o or {}
	opts.parent = parent
	return kit:Block(size, cf, col, opts)
end

local function glow(parent: Instance, size: Vector3, cf: CFrame, col: Color3): BasePart
	return block(parent, size, cf, col, { deco = true, studs = false, mat = NEON, name = "Glow" })
end

local function light(part: BasePart, col: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = col
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = part
end

local function surface(part: BasePart, face: Enum.NormalId, pps: number): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Sign"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pps
	gui.LightInfluence = 0
	gui.Brightness = 1.1
	gui.Parent = part
	return gui
end

-- big friendly sign text on one face
local function sign(part: BasePart, face: Enum.NormalId, text: string, col: Color3, pps: number?, stroke: number?): TextLabel
	local gui = surface(part, face, pps or 30)
	local l = Instance.new("TextLabel")
	l.Name = "Text"
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(0.94, 0.86)
	l.Position = UDim2.fromScale(0.03, 0.07)
	l.FontFace = GameConfig.Theme.Title
	l.TextScaled = true
	l.TextColor3 = col
	l.Text = text
	local s = Instance.new("UIStroke")
	s.Thickness = stroke or 5
	s.Color = C.Ink
	s.Parent = l
	l.Parent = gui
	return l
end

-- an upright pixel cylinder: three crossed boxes
local function drum(parent: Instance, x: number, y0: number, z: number, d: number, h: number, col: Color3, o: any?): BasePart
	local cf = CFrame.new(x, y0 + h / 2, z)
	local first = block(parent, V3(d * 0.76, h, d * 0.76), cf, col, table.clone(o or {}))
	block(parent, V3(d, h - 0.04, d * 0.46), cf * CFrame.new(0, -0.02, 0), col, table.clone(o or {}))
	block(parent, V3(d * 0.46, h - 0.08, d), cf * CFrame.new(0, -0.04, 0), col, table.clone(o or {}))
	return first
end

-- a straight piece between two points (bones, tusks, ropes)
local function bar(parent: Instance, a: Vector3, b: Vector3, thick: number, deep: number, col: Color3, o: any?): BasePart
	local up = if math.abs((b - a).Unit.Y) > 0.96 then Vector3.zAxis else Vector3.yAxis
	local cf = CFrame.lookAt((a + b) / 2, b, up)
	return block(parent, V3(thick, deep, (b - a).Magnitude + thick * 0.35), cf, col, o)
end

local function prop(parent: Instance, name: string, x: number, y: number, z: number, yaw: number, scale: number?, tint: any?)
	PropKit.Place("Fernwood", name, CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0), parent, tint, scale)
end

local function wall(x0: number, z0: number, x1: number, z1: number)
	-- (unseen: nobody falls in the water or walks into the dinosaurs)
	local p = box(root, x0, 0, z0, x1, 60, z1, C.Ink, { studs = false, transp = 1, name = "Edge" })
	p.CanQuery = false
	p.CastShadow = false
end

-- The ground -------------------------------------------------------------------------------------------

local CELL = 4
local GX0, GZ0, GNX, GNZ = -168, -392, 84, 124 -- cells from (GX0, GZ0) on

-- how far inside the shore a point of the island is (negative = water)
local function shore(x: number, z: number): number
	local ax = math.abs(x)
	if z > (RIVER_A + RIVER_B) / 2 then
		local half = 106 + math.noise(z / 34, x > 0 and 3.7 or 9.1, 1) * 22
		local d = half - ax
		if z > 26 then -- the round end behind the square
			d = math.min(d, 74 - (z - 26) - ax * 0.32 + math.noise(x / 20, 5.5, 2) * 10)
		end
		local bank = z - RIVER_A + (if ax < 16 then 0 else math.noise(x / 15, 2.2, 7) * 9 - math.min(ax * 0.05, 6))
		return math.min(d, bank)
	end
	local half = 40 + math.noise(z / 14, x > 0 and 1.3 or 6.4, 4) * 12
	return math.min(half - ax, RIVER_B - z + (if ax < 16 then 0 else math.noise(x / 9, 8.8, 7) * 8 - 3))
end

-- top of the ground: height, what it is
local function ground(x: number, z: number): (number?, string?)
	-- the cliffs at the back, two or three steps high, lower to the sides
	local ax = math.abs(x)
	local line = -326 + math.noise(x / 22, 4.1, 3) * 10 - (if ax > 90 then (ax - 90) * 0.35 else 0)
	if z < line and ax < 160 then
		local up = math.floor((line - z) / 16)
		local h = 30 + up * 12 + math.noise(x / 26, z / 26, 11) * 16 - math.max(0, ax - 70) * 0.34
		return math.max(4, math.floor(h / 4 + 0.5) * 4), "Cliff"
	end
	local d = shore(x, z)
	if d <= 0 then
		return nil, nil
	elseif d < 5 then
		return -4, "Wet"
	elseif d < 11 then
		return -2, "Sand"
	end
	return 0, "Grass"
end

local function buildGround()
	local f = folder("Ground")
	local H, K = {}, {}
	for j = 1, GNZ do
		for i = 1, GNX do
			local x, z = GX0 + (i - 0.5) * CELL, GZ0 + (j - 0.5) * CELL
			local n = (j - 1) * GNX + i
			H[n], K[n] = ground(x, z)
		end
	end
	local function at(i: number, j: number): number
		return (j - 1) * GNX + i
	end
	local function place(list: { { any } }, make: (number, number, number, number, any) -> ())
		for _, r in list do
			local x0, z0 = GX0 + (r[1] - 1) * CELL, GZ0 + (r[2] - 1) * CELL
			make(x0, z0, x0 + r[3] * CELL, z0 + r[4] * CELL, r[5])
		end
	end
	-- 1. what is underneath: dirt under the grass, rock in the cliffs
	place(VoxelKit.Greedy(GNX, GNZ, function(i, j)
		local h, k = H[at(i, j)], K[at(i, j)]
		return if h and (k == "Grass" or k == "Cliff") then k .. h else nil
	end), function(x0, z0, x1, z1, key)
		local h = tonumber(string.match(key, "%-?%d+$")) :: number
		local rock = string.sub(key, 1, 5) == "Cliff"
		local col = if rock then C.Rock[VoxelKit.ClusterIndex(3, x0, z0, 30, 5)] else C.Dirt
		box(f, x0, -12, z0, x1, h - 2, z1, col, { name = "Under", studs = false })
	end)
	task.wait()
	-- 2. the top, in patches of colour
	place(VoxelKit.Greedy(GNX, GNZ, function(i, j)
		local n = at(i, j)
		local h, k = H[n], K[n]
		if not h then
			return nil
		end
		local tone = if k == "Grass" or k == "Cliff" then VoxelKit.ClusterIndex(3, i * CELL, j * CELL, 44, 9) else 0
		return `{k},{h},{tone}`
	end), function(x0, z0, x1, z1, key)
		local parts = string.split(key, ",")
		local h = tonumber(parts[2]) :: number
		if parts[1] == "Wet" or parts[1] == "Sand" then
			box(f, x0, -12, z0, x1, h, z1, if parts[1] == "Wet" then C.SandWet else C.Sand, { name = "Sand" })
		else
			box(f, x0, h - 2, z0, x1, h, z1, C.Grass[tonumber(parts[3]) :: number], { name = "Grass" })
		end
	end)
	task.wait()
	-- 3. the paving: square, road, ring round the fountain, a step to every pad
	local function paved(x: number, z: number): boolean
		if z > RIVER_A - 2 and z < 14 and math.abs(x) < 10 then
			return true
		end
		if z < RIVER_B + 2 and z > -290 and math.abs(x) < 14 then
			return true
		end
		if (V3(x, 0, z) - SQUARE).Magnitude < 35 or (V3(x, 0, z) - FOUNTAIN).Magnitude < 29 then
			return true
		end
		for _, pz in PAD_Z do
			if math.abs(z - pz) < 5 and math.abs(x) < 18 then
				return true
			end
		end
		return false
	end
	place(VoxelKit.Greedy(GNX, GNZ, function(i, j)
		local x, z = GX0 + (i - 0.5) * CELL, GZ0 + (j - 0.5) * CELL
		if not paved(x, z) then
			return nil
		end
		for _, s in { { CELL, 0 }, { -CELL, 0 }, { 0, CELL }, { 0, -CELL } } do
			local ex, ez = x + s[1], z + s[2]
			if not paved(ex, ez) and not (math.abs(ex) < 14 and ez < RIVER_A + 6 and ez > RIVER_B - 6) then
				return "E"
			end
		end
		return "T" .. math.floor(VoxelKit.Hash(math.floor(i / 2), math.floor(j / 2), 3) * 3) + 1
	end), function(x0, z0, x1, z1, key)
		if key == "E" then
			box(f, x0, 0, z0, x1, 0.5, z1, C.TileEdge, { name = "Kerb" })
		else
			box(f, x0, 0, z0, x1, 0.4, z1, C.Tile[tonumber(string.sub(key, 2)) :: number], { name = "Paving" })
		end
	end)
	-- glowing arrows to the portal
	for _, z in { -30, -62, -164, -200, -258 } do
		for _, s in { -1, 1 } do
			block(f, V3(1, 0.1, 5), CFrame.new(1.6 * s, 0.46, z) * CFrame.Angles(0, math.rad(40) * s, 0), RGB(255, 214, 90), { deco = true, studs = false, mat = NEON, name = "Arrow" })
		end
	end
	-- the sea: light near the land (two shades, following the shore), deep further out
	local S = 8
	local function sea(i: number, j: number, out: number): boolean
		local x, z = -216 + (i - 0.5) * S, -416 + (j - 0.5) * S
		local wave = math.noise(x / 30, z / 30, 21) * 14
		if z < -300 then
			return math.abs(x) < 158 + out + wave
		end
		return shore(x, z) > -out + wave or (V3(x, 0, z) - V3(-74, 0, -240)).Magnitude < 18 + out + wave
	end
	for k, w in { { 14, C.Shallow }, { 36, C.Water } } do
		for _, r in VoxelKit.Greedy(54, 72, function(i, j)
			return if sea(i, j, w[1] :: number) then 1 else nil
		end) do
			local x0, z0 = -216 + (r[1] - 1) * S, -416 + (r[2] - 1) * S
			local top = WATER_Y - (k - 1) * 0.3
			local p = box(f, x0, top - 0.8, z0, x0 + r[3] * S, top, z0 + r[4] * S, w[2] :: Color3, { name = "Water", studs = false })
			p.CastShadow = false
		end
	end
	local deep = box(f, -1000, WATER_Y - 2, -1000, 1000, WATER_Y - 0.6, 1000, C.WaterDeep, { name = "Water", studs = false })
	deep.CastShadow = false
end

-- The volcano, and islands far away ------------------------------------------------------------------------

local function buildFar()
	local f = folder("Far")
	local rng = Random.new(8)
	-- the volcano: rings of rock, each a little smaller, with lava running down the front
	local vz, y, d = -520, -8, 330
	local step = 0
	while d > 74 do
		step += 1
		local h = 13 + step * 1.1
		drum(f, 0, y, vz, d, h, C.Volcano[step % 3 + 1], { name = "Volcano", studs = false })
		if step <= 3 then -- green feet
			drum(f, 0, y + h, vz, d - 4, 1.4, C.Grass[step], { name = "Volcano" })
		end
		-- lava: a lip on the step and a fall down its front
		for _, l in { { 0, 15, 4 }, { -0.3, 7, 6 }, { 0.34, 8, 5 } } do
			if step >= l[3] then
				local x = l[1] * d * 0.62 + math.sin(step * 1.7) * 5
				local wide = l[2] * (0.75 + math.sin(step * 2.3 + l[2]) * 0.25)
				local front = vz + (if math.abs(x) < d * 0.23 then d / 2 else d * 0.38)
				glow(f, V3(wide, h + 0.6, 0.8), CFrame.new(x, y + h / 2, front + 0.3), C.Lava)
				glow(f, V3(wide * 0.36, h * 0.8, 0.9), CFrame.new(x + wide * 0.12, y + h * 0.56, front + 0.45), C.LavaHot)
				glow(f, V3(wide + 3, 0.8, 11), CFrame.new(x, y + h + 0.1, front - 5.2), C.Lava)
				glow(f, V3(wide * 1.6, 1.4, 2.4), CFrame.new(x, y + 0.5, front + 1), C.Lava) -- (a puddle where it lands)
			end
		end
		y += h
		d -= 30 - step * 0.9
	end
	drum(f, 0, y, vz, d, 5, C.Volcano[2], { name = "Volcano", studs = false })
	drum(f, 0, y + 1, vz, d * 0.72, 5, C.Lava, { deco = true, studs = false, mat = NEON, name = "Crater" })
	local smoke = block(f, V3(d * 0.5, 1, d * 0.5), CFrame.new(0, y + 7, vz), C.Lava, { deco = true, studs = false, transp = 1, name = "Smoke" })
	CollectionService:AddTag(smoke, "LobbySmoke")
	-- islands on the horizon
	for _, s in {
		{ -330, 40, 150, 4 }, { -400, -170, 220, 6 }, { -300, -360, 150, 5 }, { 340, 70, 170, 5 }, { 410, -130, 230, 6 }, { 310, -340, 160, 5 },
		{ -180, 330, 170, 4 }, { 150, 360, 200, 5 }, { -30, 420, 130, 3 },
	} do
		local yy, dd = -7, s[3]
		drum(f, s[1], yy, s[2], dd + 16, 4, C.Sand, { name = "Isle", studs = false })
		for k = 1, s[4] do
			local h = rng:NextNumber(10, 20)
			drum(f, s[1] + rng:NextNumber(-6, 6), yy, s[2] + rng:NextNumber(-6, 6), dd, h, C.Rock[k % 3 + 1], { name = "Isle", studs = false })
			drum(f, s[1], yy + h, s[2], dd + 2, 2, C.Grass[k % 3 + 1], { name = "Isle", studs = false })
			yy += h
			dd *= rng:NextNumber(0.62, 0.8)
		end
	end
	-- blocky clouds that drift
	for i = 1, 16 do
		local m = Instance.new("Model")
		m.Name = "Cloud"
		m.Parent = f
		local a = i / 16 * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
		local r = rng:NextNumber(250, 480)
		local at = V3(math.cos(a) * r, rng:NextNumber(120, 210), -140 + math.sin(a) * r)
		local k = rng:NextNumber(0.8, 1.5)
		for _, b in { { 0, 0, 0, 60, 13, 34 }, { 22, -3, 6, 44, 10, 26 }, { -24, -2, -5, 40, 11, 28 }, { 4, 8, 0, 34, 11, 22 } } do
			local p = block(m, V3(b[4], b[5], b[6]) * k, CFrame.new(at + V3(b[1], b[2], b[3]) * k), Color3.new(1, 1, 1), { deco = true, studs = false, mat = Enum.Material.SmoothPlastic, transp = 0.12, name = "Puff" })
			p.CastShadow = false
		end
		CollectionService:AddTag(m, "LobbyCloud")
	end
end

-- Play pads: a round platform inside a giant rib cage --------------------------------------------------------

local function person(parent: Instance, cf: CFrame, k: number, col: Color3)
	block(parent, V3(1.1, 1.1, 0.5) * k, cf * CFrame.new(0, 2.5 * k, 0), col, { deco = true, studs = false, mat = Enum.Material.SmoothPlastic, name = "Icon" })
	block(parent, V3(1.9, 1.7, 0.5) * k, cf * CFrame.new(0, 0.95 * k, 0), col, { deco = true, studs = false, mat = Enum.Material.SmoothPlastic, name = "Icon" })
end

local function buildPad(parent: Instance, index: number, slots: number, side: number, z: number)
	local col = LobbyBuilder.PadColors[slots]
	local m = Instance.new("Model")
	m.Name = `Pad_{index}`
	m:SetAttribute("Slots", slots)
	m:SetAttribute("PadIndex", index)
	m:SetAttribute("Count", 0)
	m.Parent = parent
	local x = PAD_X * side
	drum(m, x, 0, z, 19, 0.6, C.TileEdge, { name = "Base" })
	drum(m, x, 0.6, z, 15, 0.5, C.Ink, { name = "Base", studs = false })
	drum(m, x, 1.1, z, 13.6, 0.4, VoxelKit.Shade(col, 0.7), { name = "Top" })
	drum(m, x, 1.5, z, 8.6, 0.16, col, { name = "Top" })
	local n = 0
	for _, r in { { 6.95, 5.2, 0 }, { 0, 5.2, 6.95 } } do
		for _, s in { -1, 1 } do
			n += 1
			local p = glow(m, if r[1] > 0 then V3(0.5, 0.5, r[2] * 1.2) else V3(r[2] * 1.2, 0.5, 0.5), CFrame.new(x + r[1] * s, 1.4, z + r[3] * s), col)
			p.Name = "Ring" .. n
		end
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			n += 1
			local p = glow(m, V3(0.5, 0.5, 5.4), CFrame.new(x + 5.05 * sx, 1.4, z + 5.05 * sz) * CFrame.Angles(0, math.rad(45) * -sx * sz, 0), col)
			p.Name = "Ring" .. n
		end
	end
	-- the rib cage: -Z of this frame looks at the road
	local face = CFrame.lookAt(V3(x, 0, z), V3(0, 0, z))
	local function P(px: number, py: number, pz: number): Vector3
		return (face * CFrame.new(px, py, pz)).Position
	end
	local tone = { C.Bone, C.BoneMid, C.Bone, C.BoneDark }
	for i, dz in { -6.4, 0.6, 7.4 } do
		local w, h = 9.6 - (i - 1) * 0.5, 14.2 - (i - 1) * 1
		for _, s in { -1, 1 } do
			local last = P(w * 0.92 * s, -0.5, dz)
			for k = 1, 5 do
				local a = math.rad(k * 17.4)
				local nxt = P(math.cos(a) * w * s * (if k < 3 then 1.06 else 1), math.sin(a) * h, dz + math.sin(a) * 0.8)
				local t = 2 - k * 0.12
				bar(m, last, nxt, t, t, tone[(k + i) % 4 + 1], { name = "Rib", studs = false, noCollide = k > 2 })
				last = nxt
			end
		end
		-- the backbone, with a spike on every joint
		block(m, V3(3, 2.6, 5.4), face * CFrame.new(0, h + 0.3, dz + 1.2), C.BoneMid, { name = "Spine", studs = false, noCollide = true })
		block(m, V3(1.4, 2.4, 2.4), face * CFrame.new(0, h + 2.4, dz + 2.2) * CFrame.Angles(math.rad(24), 0, 0), C.BoneDark, { name = "Spine", studs = false, noCollide = true })
	end
	-- the sign on the front rib: the name, and a little person for every place in the team
	block(m, V3(14.6, 4.6, 1.2), face * CFrame.new(0, 13.4, -8.2), C.WoodDark, { name = "SignFrame", noCollide = true })
	local screen = block(m, V3(13.4, 3.6, 0.4), face * CFrame.new(0, 13.4, -8.9), VoxelKit.Shade(col, 0.6), { name = "Screen", studs = false, noCollide = true })
	sign(screen, Enum.NormalId.Front, LobbyBuilder.PadNames[slots], Color3.new(1, 1, 1), 34)
	for i = 1, slots do
		person(m, face * CFrame.new((i - (slots + 1) / 2) * 2.6, 15.7, -8.2), 1, col:Lerp(Color3.new(1, 1, 1), 0.25))
	end
	for _, s in { -1, 1 } do
		glow(m, V3(0.5, 3.6, 0.3), face * CFrame.new(7 * s, 13.4, -8.95), col)
	end
	local lamp = glow(m, V3(2, 0.4, 2), face * CFrame.new(0, 12, 1), col)
	light(lamp, col, 20, 1.4)
	local zone = block(m, V3(12.5, 9, 12.5), CFrame.new(x, 5.8, z), col, { deco = true, studs = false, transp = 1, name = "Zone" })
	m.PrimaryPart = zone
	CollectionService:AddTag(m, "LobbyPad")
end

local function buildPads()
	local f = folder("Pads")
	for i, pair in { { 1, 2 }, { 3, 5 }, { 2, 1 }, { 5, 3 } } do
		buildPad(f, i * 2 - 1, pair[1], -1, PAD_Z[i])
		buildPad(f, i * 2, pair[2], 1, PAD_Z[i])
	end
end

-- The amber fountain --------------------------------------------------------------------------------------

local function buildFountain()
	local f = folder("Fountain")
	local x, z = FOUNTAIN.X, FOUNTAIN.Z
	drum(f, x, 0, z, 27, 1.8, C.TileEdge, { name = "Basin" })
	drum(f, x, 1.8, z, 27.6, 0.7, C.Tile[3], { name = "Basin" })
	drum(f, x, 0.6, z, 24, 1.96, C.Water, { name = "Pool", studs = false, deco = true })
	drum(f, x, 1, z, 11, 4.4, C.Rock[2], { name = "Basin", studs = false })
	drum(f, x, 5.4, z, 13.4, 0.9, C.Tile[1], { name = "Basin" })
	drum(f, x, 5.6, z, 11.4, 0.86, C.Water, { name = "Pool", studs = false, deco = true })
	drum(f, x, 6, z, 5.4, 2.6, C.Rock[3], { name = "Basin", studs = false })
	-- water runs over the edge on eight sides
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		block(f, V3(2.6, 4.4, 0.4), CFrame.new(x, 4.1, z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, if i % 2 == 0 then 6.9 else 6.1), C.Fall, { deco = true, studs = false, transp = 0.2, name = "Fall" })
		block(f, V3(3.4, 0.3, 1.6), CFrame.new(x, 2.66, z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, if i % 2 == 0 then 7.6 else 6.8), C.Foam, { deco = true, studs = false, name = "Foam" })
	end
	-- the amber: a pile of glowing crystals with a dino egg inside, turning
	local m = Instance.new("Model")
	m.Name = "GiantAmber"
	for _, c in {
		{ 0, 15.4, 0, 5.4, 13, 5.4, 0, 0 }, { 0, 15.4, 0, 6.6, 8.6, 4, 0, 0 }, { 0, 15.4, 0, 4, 8.6, 6.6, 0, 0 },
		{ 2.8, 11.6, 1, 2.6, 7, 2.6, 0.2, -0.42 }, { -2.9, 11.4, -0.6, 2.6, 6.4, 2.6, -0.1, 0.46 }, { 0.6, 11.2, -3, 2.4, 6, 2.4, -0.46, 0.05 }, { -0.8, 11, 3, 2.3, 5.4, 2.3, 0.5, 0 },
	} do
		local p = block(m, V3(c[4], c[5], c[6]), CFrame.new(x + c[1], c[2], z + c[3]) * CFrame.Angles(c[7], 0, c[8]), C.Amber, { deco = true, studs = false, mat = Enum.Material.Glass, transp = 0.36, name = "Amber" })
		p.Reflectance = 0.05
	end
	block(m, V3(3, 4, 3), CFrame.new(x, 14.6, z), C.Bone, { deco = true, studs = false, name = "Egg" })
	block(m, V3(2.2, 5.2, 2.2), CFrame.new(x, 14.7, z), C.Bone, { deco = true, studs = false, name = "Egg" })
	for _, s in { V3(1, 0.7, 1.5), V3(-0.8, -0.8, 1.5), V3(0.3, 1.2, -1.5), V3(1.5, -0.6, -0.4), V3(-1.5, 0.6, 0.3) } do
		block(m, V3(0.9, 0.9, 0.9) - V3(math.abs(s.X) > 1.4 and 0.7 or 0, 0, math.abs(s.Z) > 1.4 and 0.7 or 0), CFrame.new(V3(x, 14.6, z) + s), C.Orange, { deco = true, studs = false, name = "Spot" })
	end
	m.PrimaryPart = m:FindFirstChild("Egg") :: BasePart
	m.Parent = f
	CollectionService:AddTag(m, "LobbySpin")
	light(m.PrimaryPart :: BasePart, C.Amber, 34, 2)
	-- four little raptors of stone guard it
	for i = 0, 3 do
		local cf = CFrame.new(x, 2.5, z) * CFrame.Angles(0, i / 4 * math.pi * 2 + math.pi / 4, 0) * CFrame.new(0, 0, 12.4)
		for _, b in { { 0, 0.5, 0, 2.6, 1, 2.6, 2 }, { 0, 2.2, 0.2, 1.4, 1.8, 2.4, 1 }, { 0, 3.8, 1.1, 1, 2, 1, 1 }, { 0, 5, 1.8, 1.3, 1.2, 2.4, 3 }, { 0, 2.6, -1.9, 0.8, 0.8, 2, 3 } } do
			block(f, V3(b[4], b[5], b[6]), cf * CFrame.new(b[1], b[2], b[3]), C.Rock[b[7]], { name = "Statue", studs = false })
		end
		for _, s in { -1, 1 } do
			glow(f, V3(0.1, 0.4, 0.4), cf * CFrame.new(0.68 * s, 5.2, 2), C.Amber)
		end
	end
end

-- The square: the logo gate behind you, three stands, the board ----------------------------------------------

-- a torch: a bone post with a bowl of fire
local function torch(parent: Instance, x: number, z: number, lit: boolean, y: number?)
	local b = y or 0
	block(parent, V3(1.6, 1, 1.6), CFrame.new(x, b + 0.5, z), C.Rock[3], { name = "TorchFoot" })
	block(parent, V3(0.8, 6.4, 0.8), CFrame.new(x, b + 4, z), C.WoodDark, { name = "TorchPost", studs = false })
	block(parent, V3(2, 0.9, 2), CFrame.new(x, b + 7.4, z), C.Bone, { name = "TorchBowl", studs = false })
	local coal = block(parent, V3(1.3, 0.5, 1.3), CFrame.new(x, b + 8, z), C.Orange, { deco = true, studs = false, mat = NEON, name = "Coals" })
	coal:SetAttribute("Rate", 6)
	coal:SetAttribute("Size", 1.7)
	if lit then
		light(coal, C.Amber, 18, 1.1)
	end
	CollectionService:AddTag(coal, "LobbyFire")
end

-- a market stand looking at the square: posts, a striped roof, a counter and a big sign
local function stand(parent: Instance, opens: string, title: string, at: Vector3, look: Vector3, col: Color3): (Model, CFrame)
	local m = Instance.new("Model")
	m.Name = opens .. "Stand"
	m:SetAttribute("Opens", opens)
	m.Parent = parent
	local cf = CFrame.lookAt(at, V3(look.X, at.Y, look.Z)) -- (-Z = toward the square)
	block(m, V3(15, 0.8, 10), cf * CFrame.new(0, 0.4, 0), C.WoodDark, { name = "Floor" })
	for _, s in { -1, 1 } do
		block(m, V3(1.2, 11, 1.2), cf * CFrame.new(6.6 * s, 5.9, -4), C.Wood, { name = "Post", studs = false })
		block(m, V3(1.2, 12.4, 1.2), cf * CFrame.new(6.6 * s, 6.6, 4), C.Wood, { name = "Post", studs = false })
		block(m, V3(1.8, 1.2, 1.8), cf * CFrame.new(6.6 * s, 1.3, -4), C.Bone, { name = "PostFoot", studs = false })
	end
	block(m, V3(13, 9.4, 0.8), cf * CFrame.new(0, 5.4, 4.2), VoxelKit.Shade(col, 0.62), { name = "Back", studs = false })
	-- the roof, in stripes, with a fringe
	for i = 0, 7 do
		local c = if i % 2 == 0 then col else RGB(255, 246, 226)
		block(m, V3(2.05, 0.7, 11.6), cf * CFrame.new(-7.18 + i * 2.05, 12, -0.4) * CFrame.Angles(math.rad(-9), 0, 0), c, { name = "Roof", noCollide = true })
		block(m, V3(2.05, 1.6, 0.4), cf * CFrame.new(-7.18 + i * 2.05, 10.3 - (i % 2) * 0.3, -6.1), c, { name = "Fringe", studs = false, noCollide = true })
	end
	block(m, V3(11.6, 2.6, 2.4), cf * CFrame.new(0, 2.1, -1.8), C.Wood, { name = "Counter", studs = false })
	block(m, V3(12.4, 0.5, 3.2), cf * CFrame.new(0, 3.6, -1.8), C.WoodLight, { name = "Counter" })
	block(m, V3(14.4, 4.4, 1), cf * CFrame.new(0, 15.6, -4.6), C.WoodDark, { name = "SignFrame", noCollide = true })
	local s = block(m, V3(13.4, 3.5, 0.4), cf * CFrame.new(0, 15.6, -5.2), C.Navy, { name = "SignFace", studs = false, noCollide = true })
	sign(s, Enum.NormalId.Front, title, RGB(255, 214, 76), 34)
	for _, k in { -1, 1 } do
		block(m, V3(0.7, 2.6, 0.7), cf * CFrame.new(5.6 * k, 12.6, -4.4), C.WoodDark, { name = "Post", studs = false, noCollide = true })
	end
	local spot = block(m, V3(1, 1, 1), cf * CFrame.new(0, 4.4, -3.8), col, { deco = true, transp = 1, studs = false, name = "Spot" })
	light(spot, RGB(255, 226, 170), 14, 0.8)
	m.PrimaryPart = spot
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open"
	prompt.ObjectText = title
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 13
	prompt.RequiresLineOfSight = false
	prompt.Parent = spot
	CollectionService:AddTag(m, "LobbyStand")
	return m, cf
end

local function buildSquare()
	local f = folder("Square")
	-- the gate behind you: two giant tusks and the name of the game
	for _, s in { -1, 1 } do
		local last = V3(25 * s, -1, 44)
		for k = 1, 7 do
			local a = math.rad(k * 13.4)
			local nxt = V3((25 + math.sin(a * 1.6) * 4 - k * k * 0.32) * s, k * 5.2, 44 - math.sin(a) * 3)
			bar(f, last, nxt, 4.4 - k * 0.42, 4.4 - k * 0.42, if k % 2 == 0 then C.Bone else C.BoneMid, { name = "Tusk", studs = false })
			last = nxt
		end
		drum(f, 25 * s, 0, 44, 8.4, 2.6, C.Rock[2], { name = "TuskFoot" })
		drum(f, 25 * s, 2.6, 44, 6.6, 1.2, C.Rock[1], { name = "TuskFoot" })
	end
	block(f, V3(42, 12, 1.6), CFrame.new(0, 19, 44), C.WoodDark, { name = "LogoFrame" })
	local board = block(f, V3(40, 10.4, 0.5), CFrame.new(0, 19, 43), C.Navy, { name = "Logo", studs = false })
	sign(board, Enum.NormalId.Front, "PRIMAL HOUR", RGB(255, 206, 62), 24, 8)
	for _, s in { -1, 1 } do
		glow(f, V3(0.7, 10.4, 0.3), CFrame.new(20.5 * s, 19, 42.9), C.Amber)
		for k = 0, 1 do -- ropes hold it
			bar(f, V3((9 + k * 9) * s, 25, 44), V3((20 - k * 1) * s, 33, 42.4), 0.4, 0.4, C.WoodLight, { deco = true, studs = false, name = "Rope" })
		end
	end
	-- CLASSES: every class' hat on the counter
	local mid = V3(0, 0, -4)
	local _, cf = stand(f, "Classes", "CLASSES", V3(-31, 0.4, 0), mid, RGB(70, 150, 255))
	for i, h in { { RGB(226, 74, 56), RGB(150, 40, 34) }, { RGB(250, 250, 250), RGB(232, 70, 70) }, { RGB(206, 150, 84), RGB(120, 74, 44) }, { RGB(255, 200, 40), RGB(214, 150, 20) }, { RGB(92, 160, 84), RGB(60, 110, 58) } } do
		local at = cf * CFrame.new(-4.6 + (i - 1) * 2.3, 3.85, -1.8) * CFrame.Angles(0, i * 0.4, 0)
		block(f, V3(2, 0.25, 2), at * CFrame.new(0, 0.12, 0), h[2], { deco = true, studs = false, name = "Hat" })
		block(f, V3(1.2, 0.9, 1.2), at * CFrame.new(0, 0.7, 0), h[1], { deco = true, studs = false, name = "Hat" })
		block(f, V3(1.26, 0.22, 1.26), at * CFrame.new(0, 0.4, 0), h[2], { deco = true, studs = false, name = "Hat" })
	end
	-- SHOP: coins, crystals and a chest
	_, cf = stand(f, "Shop", "SHOP", V3(31, 0.4, 0), mid, RGB(255, 96, 70))
	for i = 0, 4 do
		for k = 0, 4 - math.abs(i - 2) do
			drum(f, (cf * CFrame.new(-4.4 + i * 1.3, 0, -1.8)).X, 3.85 + k * 0.32, (cf * CFrame.new(-4.4 + i * 1.3, 0, -1.8)).Z, 1.2, 0.3, if k % 2 == 0 then C.Gold else RGB(255, 214, 92), { deco = true, studs = false, name = "Coin" })
		end
	end
	for i, a in { { 2.6, 0.2, 2.2 }, { 3.8, -0.25, 3 }, { 4.8, 0.3, 1.8 } } do
		block(f, V3(0.9, a[3], 0.9), cf * CFrame.new(a[1], 3.8 + a[3] / 2, -1.8) * CFrame.Angles(0, i, a[2]), if i == 2 then RGB(196, 110, 255) else C.Cyan, { deco = true, studs = false, mat = NEON, name = "Gem" })
	end
	-- SKILLS: a glowing stone with a lightning bolt
	local m
	m, cf = stand(f, "Skills", "SKILLS", V3(-32, 0.4, 25), V3(0, 0, 12), RGB(176, 96, 255))
	for i, b in { { 0.7, 2, 0.35 }, { 0, 0.4, -0.5 }, { -0.7, -1.4, 0.35 } } do
		glow(m, V3(if i == 2 then 2.6 else 1.1, if i == 2 then 0.9 else 2.6, 0.5), cf * CFrame.new(b[1], 7.2 + b[2], 3.5) * CFrame.Angles(0, 0, b[3]), RGB(255, 226, 70))
	end
	for i = -1, 1 do
		block(m, V3(1.7, 1.7, 1.7), cf * CFrame.new(i * 3.4, 4.8, -1.8) * CFrame.Angles(0, i + 0.4, 0), ({ RGB(255, 150, 40), RGB(70, 165, 255), RGB(235, 80, 100) })[i + 2], { deco = true, studs = false, mat = NEON, name = "Orb" })
	end
	-- MOST NIGHTS
	local b = CFrame.lookAt(V3(32, 0.4, 25), V3(0, 0.4, 12))
	for _, s in { -1, 1 } do
		block(f, V3(1.6, 17, 1.6), b * CFrame.new(9 * s, 8.5, 0.6), C.Wood, { name = "Post", studs = false })
		block(f, V3(2.4, 1.6, 2.4), b * CFrame.new(9 * s, 0.8, 0.6), C.Bone, { name = "PostFoot", studs = false })
		block(f, V3(2.6, 1.8, 2.6), b * CFrame.new(9 * s, 17.6, 0.6), C.Bone, { name = "PostTop", studs = false })
	end
	block(f, V3(18.4, 13, 1), b * CFrame.new(0, 9.6, 0.4), C.WoodDark, { name = "BoardFrame" })
	local face = block(f, V3(17, 11.4, 0.4), b * CFrame.new(0, 9.6, -0.3), C.Navy, { name = "Board", studs = false })
	CollectionService:AddTag(face, "LobbyBoard")
	-- torches along the road
	for i, z in { -22, -62, -98 + 4, -130 - 0, -164, -202 } do
		for _, s in { -1, 1 } do
			local x = if i == 3 or i == 4 then 31 else 12.4
			torch(f, x * s, z, i % 2 == 1)
		end
	end
end

-- The bridge ---------------------------------------------------------------------------------------------

local function buildBridge()
	local f = folder("Bridge")
	local z = RIVER_A + 4
	local i = 0
	while z > RIVER_B - 4 do
		i += 1
		block(f, V3(19, 0.9, 3.9), CFrame.new(0, 0.1 + (i % 2) * 0.04, z - 2), if i % 3 == 0 then C.WoodLight elseif i % 3 == 1 then C.Wood else RGB(166, 108, 60), { name = "Plank" })
		z -= 4
	end
	for _, s in { -1, 1 } do
		box(f, 8.4 * s, -2, RIVER_A + 6, 9.8 * s, 0.2, RIVER_B - 6, C.WoodDark, { name = "Beam", studs = false })
		for k = 0, 3 do -- stone feet in the water, a tusk over every one
			local pz = RIVER_A - 2 - k * 12
			box(f, 7 * s, -12, pz + 2, 11 * s, -1.6, pz - 2, C.Rock[k % 3 + 1], { name = "Pier", studs = false })
			local last = V3(10.4 * s, -1, pz)
			for q = 1, 4 do
				local nxt = V3((10.4 + ({ 1.6, 2, 1, -1.4 })[q]) * s, q * 3.7, pz)
				bar(f, last, nxt, 2 - q * 0.3, 2 - q * 0.3, if q % 2 == 0 then C.Bone else C.BoneMid, { name = "Tusk", studs = false })
				last = nxt
			end
			if k < 3 then -- ropes from tusk to tusk
				for _, y in { 2.4, 4.6 } do
					local a, b2 = V3(11.4 * s, y + 0.5, pz), V3(11.4 * s, y + 0.5, pz - 12)
					local low = (a + b2) / 2 - V3(0, 0.8, 0)
					bar(f, a, low, 0.35, 0.35, C.WoodLight, { deco = true, studs = false, name = "Rope" })
					bar(f, low, b2, 0.35, 0.35, C.WoodLight, { deco = true, studs = false, name = "Rope" })
				end
			end
		end
	end
	torch(f, 13, RIVER_A + 9, true)
	torch(f, -13, RIVER_A + 9, true)
	torch(f, 17, RIVER_B - 9, false)
	torch(f, -17, RIVER_B - 9, false)
end

-- The skull: its open mouth is the way into the open world ------------------------------------------------------

local function buildSkull()
	local f = folder("Skull")
	local function b(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number, col: Color3, o: any?)
		return box(f, x0, y0, z0, x1, y1, z1, col, o or { name = "Skull", studs = false })
	end
	local function both(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number, col: Color3, o: any?)
		for _, s in { -1, 1 } do
			b(x0 * s, y0, z0, x1 * s, y1, z1, col, o and table.clone(o) or nil)
		end
	end
	-- the dark throat behind the portal
	b(-24, 0, -312, 24, 42, -330, RGB(44, 30, 52))
	both(18, 0, -298, 25, 40, -314, RGB(66, 46, 66))
	-- the top jaw: stepped, narrower to the front, the nose on top
	b(-25, 36, -330, 25, 50, -296, C.BoneMid)
	b(-23, 37, -298, 23, 52, -286, C.Bone)
	b(-20, 38, -288, 20, 51, -276, C.Bone)
	b(-16.5, 39, -278, 16.5, 49, -268, C.BoneMid)
	b(-8, 49, -280, 8, 52.6, -270, C.Bone)
	b(-10, 51, -296, 10, 55, -280, C.Bone)
	both(3, 45.4, -267.4, 7.4, 49.8, -270, RGB(58, 40, 44)) -- nostrils
	both(16, 44, -285, 20.6, 47, -277, C.BoneDark)
	both(20, 45, -297, 23.7, 48, -287, C.BoneDark)
	-- the back of the head, with the eyes under heavy brows
	b(-30, 34, -346, 30, 66, -318, C.BoneMid)
	b(-26, 66, -344, 26, 72, -322, C.Bone)
	b(-17, 72, -342, 17, 75, -326, C.BoneMid)
	b(-12, 55, -318, 12, 68, -296, C.Bone)
	both(12, 50, -319, 29, 53.6, -302, C.BoneMid) -- cheek bone
	both(12, 52.6, -317.8, 28, 64, -314, RGB(40, 24, 40)) -- eye holes
	both(11.6, 63.4, -320, 31, 67.4, -304, C.Bone) -- brows
	for _, s in { -1, 1 } do
		block(f, V3(21, 3.6, 9), CFrame.new(21 * s, 65.6, -305) * CFrame.Angles(0, 0, math.rad(15) * s), C.BoneDark, { name = "Skull", studs = false })
		local eye = glow(f, V3(9, 7.4, 1), CFrame.new(20.4 * s, 57.4, -313.6), C.Amber)
		light(eye, C.Amber, 20, 1)
		block(f, V3(2.4, 7.8, 1.3), CFrame.new(19.4 * s, 57.4, -313.4), C.Ink, { deco = true, studs = false, name = "Pupil" })
		-- two horns, just because it is OUR skull
		local last = V3(24 * s, 68, -330)
		for k = 1, 5 do
			local nxt = last + V3((4.4 - k * 0.9) * s, 2.4 + k * 1.3, 1.6)
			bar(f, last, nxt, 6.4 - k, 6.4 - k, if k > 3 then C.BoneShade else C.BoneDark, { name = "Horn", studs = false })
			last = nxt
		end
	end
	-- the hinge and the bottom jaw
	both(23, 0, -330, 31, 38, -310, C.BoneMid)
	both(24, 4, -311, 29, 32, -304, C.BoneDark)
	both(19, 0, -312, 27, 7, -288, C.BoneMid)
	both(17, 0, -290, 24.6, 6, -272, C.Bone)
	both(12, 0, -274, 21, 5, -262, C.BoneMid)
	-- teeth, long and short, all round
	local function tooth(x: number, y: number, z: number, len: number, w: number, down: number)
		block(f, V3(w, len * 0.5, w), CFrame.new(x, y + len * 0.25 * down, z), C.Bone, { name = "Tooth", studs = false, noCollide = true })
		block(f, V3(w * 0.72, len * 0.34, w * 0.72), CFrame.new(x, y + len * 0.62 * down, z), RGB(255, 250, 236), { name = "Tooth", studs = false, noCollide = true })
		block(f, V3(w * 0.4, len * 0.26, w * 0.4), CFrame.new(x, y + len * 0.88 * down, z), RGB(255, 250, 236), { name = "Tooth", studs = false, noCollide = true })
	end
	for i, t in { { -13.6, 9 }, { -8.4, 6 }, { -3, 7.4 }, { 3, 7.4 }, { 8.4, 6 }, { 13.6, 9 } } do
		tooth(t[1], 39.2, -270.4, t[2], 3.6 - (i % 2) * 0.3, -1)
	end
	for _, s in { -1, 1 } do
		for k, len in { 7, 10, 6.4, 8 } do
			tooth((17.4 + k * 1.1) * s, 38, -276 - (k - 1) * 6, len, 3.4, -1)
		end
		for k, len in { 6, 7.6, 5, 6.4, 4.6 } do
			tooth((15 + math.min(k, 3) * 1.7) * s, if k == 1 then 5 else 6, -264 - (k - 1) * 6, len, 3, 1)
		end
	end
	-- cracks and moss, so it looks old
	for _, c in { { -9, 71, -321.6, 0.9, 6, 0.5 }, { -7.6, 66, -295.7, 0.8, 5, -0.4 }, { 14, 44, -267.7, 0.8, 5, 0.5 } } do
		block(f, V3(c[4], c[5], 0.6), CFrame.new(c[1], c[2], c[3]) * CFrame.Angles(0, 0, c[6]), C.BoneShade, { deco = true, studs = false, name = "Crack" })
	end
	for _, g in { { -26, 72, -342, 12, 9 }, { 10, 75, -340, 14, 9 }, { -9, 55, -295, 8, 7 }, { 16, 51, -287, 7, 7 }, { -30.4, 66, -330, 5, 9 }, { 22, 50, -329, 8, 8 } } do
		box(f, g[1], g[2], g[3], g[1] + g[4], g[2] + 0.9, g[3] + g[5], C.Grass[2], { name = "Moss" })
	end
	-- the way in: a tongue of steps
	b(-12.4, 0, -274, 12.4, 1, -312, RGB(214, 92, 96), { name = "Step" })
	b(-11, 1, -280, 11, 2, -312, RGB(232, 110, 112), { name = "Step" })
	b(-9.6, 2, -286, 9.6, 3, -312, RGB(214, 92, 96), { name = "Step" })
	-- the ring round the portal: old stones with glowing marks
	local N, R = 20, 15.9
	for i = 0, N - 1 do
		local cf = CFrame.new(PORTAL + V3(0, 0, 0.5)) * CFrame.Angles(0, 0, i / N * math.pi * 2) * CFrame.new(0, R, 0)
		local big = i % 4 == 0
		block(f, V3(4.9, if big then 4.4 else 3.4, if big then 4.6 else 3.6), cf, if big then C.Gold elseif i % 2 == 0 then RGB(112, 100, 128) else RGB(134, 120, 150), { name = "RingStone", studs = false, noCollide = true })
		if big then
			glow(f, V3(1.6, 1.6, 0.3), cf * CFrame.new(0, 0, 2.4), C.Cyan)
		end
	end
	local plane = block(f, V3(24, 24, 2), CFrame.new(PORTAL) * CFrame.Angles(0, math.pi, 0), C.Cyan, { deco = true, studs = false, transp = 1, name = "OpenWorldPortal" })
	CollectionService:AddTag(plane, "LobbyPortal")
	light(plane, C.Cyan, 40, 1)
	-- OPEN WORLD stands on top of the head, big enough to read from the start
	block(f, V3(57, 13.4, 1.6), CFrame.new(0, 87, -322), C.WoodDark, { name = "SignFrame" })
	local s = block(f, V3(54.6, 11.2, 0.5), CFrame.new(0, 87, -321), C.Navy, { name = "Sign", studs = false })
	sign(s, Enum.NormalId.Back, "OPEN WORLD", RGB(130, 240, 255), 18, 7)
	for _, k in { -1, 1 } do
		glow(f, V3(1, 11.2, 0.4), CFrame.new(28 * k, 87, -320.9), C.Cyan)
		block(f, V3(2.4, 12, 2.4), CFrame.new(17 * k, 76, -323.4), C.WoodDark, { name = "Post", studs = false })
	end
	-- fire bowls at the start of the mouth
	for _, k in { -1, 1 } do
		drum(f, 29 * k, 0, -270, 6, 4, C.Rock[3], { name = "Bowl" })
		drum(f, 29 * k, 4, -270, 7.4, 1.4, C.Bone, { name = "Bowl" })
		local coal = block(f, V3(4.4, 0.6, 4.4), CFrame.new(29 * k, 5.4, -270), C.Orange, { deco = true, studs = false, mat = NEON, name = "Coals" })
		coal:SetAttribute("Rate", 16)
		coal:SetAttribute("Size", 4)
		light(coal, C.Amber, 26, 1.6)
		CollectionService:AddTag(coal, "LobbyFire")
	end
end

-- Water falling from the cliffs, plants, dinosaurs -------------------------------------------------------------

local function buildNature()
	local f = folder("Nature")
	local rng = Random.new(42)
	-- waterfalls both sides of the skull
	for _, w in { { -62, 18 }, { 60, 22 }, { -104, 12 }, { 106, 14 } } do
		local x, wide = w[1], w[2]
		local front, top = nil, 0
		for z = -300, -372, -4 do -- find the face of the cliff here
			local h, k = ground(x, z)
			if k == "Cliff" and h then
				front, top = z + 2, h
				break
			end
		end
		if front then
			box(f, x - wide / 2, WATER_Y - 1, front + 5.4, x + wide / 2, top + 0.5, front - 1, C.Fall, { name = "Waterfall", studs = false })
			for k = 0, math.floor(wide / 5) do
				box(f, x - wide / 2 + 0.8 + k * 5, WATER_Y, front + 5.8, x - wide / 2 + 2.6 + k * 5, top - (k % 3) * 5, front + 5.3, C.Foam, { deco = true, studs = false, name = "Waterfall" })
			end
			box(f, x - wide / 2 - 1.4, WATER_Y - 1, front + 11, x + wide / 2 + 1.4, WATER_Y + 1.2, front + 3, C.Foam, { deco = true, studs = false, name = "Foam" })
			box(f, x - wide / 2, top - 1.5, front - 1, x + wide / 2, top + 0.45, front - 22, C.Water, { deco = true, studs = false, name = "Stream" })
			for _, s in { -1, 1 } do
				box(f, x + (wide / 2) * s, WATER_Y - 4, front + 7, x + (wide / 2 + 4) * s, top - rng:NextInteger(6, 18), front - 2, C.Rock[rng:NextInteger(1, 3)], { name = "Cliff", studs = false })
			end
		end
	end
	-- plants. Nothing on the road, the pads or in the way of a dinosaur
	local function free(x: number, z: number): boolean
		local ax = math.abs(x)
		if ax < 41 or (ax > 52 and ax < 72) then
			return false
		end
		local h, k = ground(x, z)
		return k == "Grass" and h == 0 and shore(x, z) > 14
	end
	local TREES = { "FW_Tree_A", "FW_Tree_B", "FW_Tree_C", "FW_TreeFern_A", "FW_TreeFern_B", "FW_Tree_A" }
	local n = 0
	for _ = 1, 700 do
		if n >= 58 then
			break
		end
		local x, z = rng:NextNumber(-104, 104), rng:NextNumber(-204, 84)
		if free(x, z) and math.abs(x) > 72 then
			n += 1
			prop(f, TREES[rng:NextInteger(1, #TREES)], x, 0, z, rng:NextNumber(0, 6), rng:NextNumber(1, 1.7))
		end
	end
	task.wait()
	-- behind the square
	for _ = 1, 60 do
		local x, z = rng:NextNumber(-60, 60), rng:NextNumber(56, 84)
		if shore(x, z) > 16 and rng:NextNumber() < 0.5 then
			prop(f, TREES[rng:NextInteger(1, #TREES)], x, 0, z, rng:NextNumber(0, 6), rng:NextNumber(1, 1.5))
		end
	end
	-- small ones by the fence and all over the meadow
	local SMALL = { "FW_Bush_A", "FW_Bush_B", "FW_Fern_A", "FW_Fern_B", "FW_Flowers_A", "FW_Flowers_B", "FW_Flowers_A", "FW_Flowers_B", "FW_Rock_A", "FW_Cycad", "FW_Grass", "FW_Grass" }
	n = 0
	for _ = 1, 900 do
		if n >= 120 then
			break
		end
		local x, z = rng:NextNumber(-100, 100), rng:NextNumber(-204, 70)
		if free(x, z) then
			n += 1
			prop(f, SMALL[rng:NextInteger(1, #SMALL)], x, 0, z, rng:NextNumber(0, 6), rng:NextNumber(0.7, 1.2))
		end
	end
	-- flower beds between the pads and round the fountain
	for _, z in { -26, -62, -96, -128, -164, -200 } do
		for _, s in { -1, 1 } do
			local x = if z == -96 or z == -128 then 36 else 24
			prop(f, "FW_Bush_" .. (if rng:NextNumber() < 0.5 then "A" else "B"), x * s, 0, z, rng:NextNumber(0, 6), 0.9)
			prop(f, "FW_Flowers_A", (x - 5) * s, 0, z + 2, rng:NextNumber(0, 6), 1)
			prop(f, "FW_Flowers_B", (x + 5) * s, 0, z - 2, rng:NextNumber(0, 6), 1)
			prop(f, "FW_Fern_A", (x + 9) * s, 0, z + 1, rng:NextNumber(0, 6), 0.9)
		end
	end
	-- trees on top of the cliffs
	for x = -140, 140, 15 do
		local z = -356 + rng:NextNumber(-10, 6)
		local h, k = ground(x, z)
		if k == "Cliff" and h and math.abs(x) > 40 then
			prop(f, TREES[rng:NextInteger(1, #TREES)], x, h, z, rng:NextNumber(0, 6), rng:NextNumber(1.1, 1.7))
		end
	end
	-- the fence of the dinosaur meadows
	for _, s in { -1, 1 } do
		for z = 32, -200, -8 do
			block(f, V3(1, 4.4, 1), CFrame.new(42 * s, 2.1, z), if z % 16 == 0 then C.WoodDark else C.Wood, { name = "FencePost", studs = false })
		end
		for _, y in { 1.8, 3.4 } do
			box(f, 41.7 * s, y, 32, 42.3 * s, y + 0.6, -200, C.WoodLight, { name = "Fence", studs = false })
		end
		wall(42 * s, 60, 44 * s, RIVER_A + 2)
		wall(11.5 * s, RIVER_A + 4, 13.5 * s, RIVER_B - 4)
		wall(13.5 * s, RIVER_A + 3, 44 * s, RIVER_A + 5)
		wall(13.5 * s, RIVER_B - 3, 40 * s, RIVER_B - 5)
		wall(33 * s, RIVER_B - 4, 35 * s, -320)
	end
	wall(-44, 50, 44, 52)
	-- who walks where (LobbyController makes them)
	for _, w in {
		-- species, size, speed, x, z, from, to
		-- (two on each side, each on its own stretch, so they never walk through each other)
		{ "Triceratops", 14, 5, -62, 0, 34, -62 }, { "Parasaurolophus", 14, 7, 62, -120, -92, -190 },
		{ "Gallimimus", 8, 15, 56, -20, 34, -52 }, { "Ankylosaurus", 12, 4, -57, -130, -106, -186 },
		{ "BoingoBronto", 40, 5, 142, -120, 60, -250 },
	} do
		local deep = w[4] > 110
		local p = block(f, Vector3.one, CFrame.new(w[4], if deep then WATER_Y - 4 else 0, w[5]), C.Dirt, { deco = true, transp = 1, studs = false, name = "DinoWalk" })
		p:SetAttribute("Species", w[1])
		p:SetAttribute("Size", w[2])
		p:SetAttribute("Speed", w[3])
		p:SetAttribute("ZA", w[6])
		p:SetAttribute("ZB", w[7])
		CollectionService:AddTag(p, "DinoWalk")
	end
	-- the king on his rock, roaring at whoever crosses the bridge
	local rx, rz = -74, -240 -- (left enough that he never stands in front of the portal)
	drum(f, rx, -12, rz, 32, 9, C.Rock[3], { name = "KingRock", studs = false })
	drum(f, rx, -3, rz, 27, 5, C.Rock[1], { name = "KingRock", studs = false })
	drum(f, rx, 2, rz, 28, 1.4, C.Grass[2], { name = "KingRock" })
	drum(f, rx - 1, 3.4, rz, 21, 4, C.Rock[2], { name = "KingRock", studs = false })
	drum(f, rx - 1, 7.4, rz, 22, 1.2, C.Grass[1], { name = "KingRock" })
	local king = block(f, Vector3.one, CFrame.new(rx - 1, 8.6, rz), C.Dirt, { deco = true, transp = 1, studs = false, name = "DinoWalk" })
	king:SetAttribute("Species", "TyrannusRex")
	king:SetAttribute("Size", 24)
	king:SetAttribute("Speed", 0)
	king:SetAttribute("Yaw", math.rad(-128))
	CollectionService:AddTag(king, "DinoWalk")
	for _, w in { { "Pteranodon", 15, 20, 0, 62, -100, 84 }, { "Pteranodon", 11, 24, 20, 48, -40, 60 }, { "Pteranodon", 22, 22, 0, 96, -300, 96 } } do
		local p = block(f, Vector3.one, CFrame.new(w[4], w[5], w[6]), C.Dirt, { deco = true, transp = 1, studs = false, name = "DinoFly" })
		p:SetAttribute("Species", w[1])
		p:SetAttribute("Size", w[2])
		p:SetAttribute("Speed", w[3])
		p:SetAttribute("Radius", w[7])
		CollectionService:AddTag(p, "DinoFly")
	end
end

function LobbyBuilder.BuildAsync(): number
	local old = workspace:FindFirstChild("Lobby")
	if old then
		old:Destroy()
	end
	root = Instance.new("Folder")
	root.Name = "Lobby"
	kit = VoxelKit.new(root, 1)
	for _, step in { buildGround, buildFar, buildPads, buildFountain, buildSquare, buildBridge, buildSkull, buildNature } do
		step()
		task.wait()
	end
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Size = V3(20, 1, 12)
	spawn.CFrame = CFrame.new(0, 0.6, 20) -- (faces -Z: down the road, toward the skull)
	spawn.Anchored = true
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.CanQuery = false
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = root
	root.Parent = workspace
	return kit.Count
end

return LobbyBuilder
