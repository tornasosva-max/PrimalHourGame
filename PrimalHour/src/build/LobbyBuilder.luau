-- LobbyBuilder (edit time, v170): the lobby. The old CHRONOS time lab as one long hallway: glass walls
-- with jungle and dinosaurs outside, play pads on both sides, and the giant OPEN WORLD portal at the end.
--   require(game.ServerStorage.Build.PlaceSetup).RunAsync()   (calls BuildAsync here)
-- Everything is our own studded blocks; the only meshes are our Fernwood prop kit (trees, ferns).
-- The hall runs from z = +36 (spawn) to z = -330 (behind the portal), floor top at y = 0, x = -24..24.
--
-- Tags the server and clients look for:
--   LobbyPad      Model, attributes Slots (1/2/3/5), PadIndex; parts Zone (standing area), Ring1..n, Screen
--   LobbyPortal   Part, the plane of the open-world portal (LobbyController draws the swirl on it)
--   LobbyBoard    Part, front face = the MOST NIGHTS board
--   LobbySpin     Part / Model turned slowly by the client
--   DinoWalk      Part, start of a dino path outside: attributes Species, Size, Speed, Length (along -Z)

local CollectionService = game:GetService("CollectionService")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.Game)
local PropKit = require(script.Parent.Voxel.PropKit)
local VoxelKit = require(script.Parent.Voxel.VoxelKit)

local LobbyBuilder = {}

local RGB = Color3.fromRGB
local NEON, SMOOTH, GLASS = Enum.Material.Neon, Enum.Material.SmoothPlastic, Enum.Material.Glass

-- colours: a sunny jungle lab, not a grey one
local C = {
	FloorA = RGB(70, 158, 170), FloorB = RGB(92, 180, 188),
	Runner = RGB(255, 150, 62), RunnerEdge = RGB(255, 222, 110),
	Navy = RGB(34, 40, 92), NavyLight = RGB(52, 62, 134), Ink = RGB(20, 20, 46),
	Cream = RGB(240, 222, 178), CreamDark = RGB(214, 190, 142),
	Teal = RGB(30, 150, 150), Gold = RGB(250, 184, 48), Orange = RGB(240, 116, 36),
	Amber = RGB(255, 158, 40), Cyan = RGB(90, 226, 255),
	GlassTint = RGB(170, 232, 240), Bone = RGB(240, 230, 204), BoneDark = RGB(206, 190, 154),
	Grass = { RGB(92, 168, 62), RGB(104, 182, 70), RGB(80, 152, 56) },
	Rock = { RGB(124, 108, 98), RGB(140, 122, 108), RGB(108, 94, 88) },
	Path = RGB(196, 162, 108),
}
LobbyBuilder.PadColors = { [1] = RGB(46, 146, 255), [2] = RGB(66, 206, 92), [3] = RGB(166, 90, 255), [5] = RGB(255, 96, 60) }
LobbyBuilder.PadNames = { [1] = "SOLO", [2] = "DUO", [3] = "TRIO", [5] = "SQUAD" }

local HALF_W = 24
local BAY = 24
local Z0, Z1 = 36, -252 -- the hallway; the portal hall runs on to -330
local WALL_TOP = 22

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

-- big friendly sign text on one face
local function sign(part: BasePart, face: Enum.NormalId, text: string, col: Color3, pps: number?): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Sign"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pps or 30
	gui.LightInfluence = 0
	gui.Brightness = 1.1
	gui.Parent = part
	local l = Instance.new("TextLabel")
	l.Name = "Text"
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(0.94, 0.82)
	l.Position = UDim2.fromScale(0.03, 0.09)
	l.FontFace = GameConfig.Theme.Title
	l.TextScaled = true
	l.TextColor3 = col
	l.Text = text
	local s = Instance.new("UIStroke")
	s.Thickness = 5
	s.Color = C.Ink
	s.Parent = l
	l.Parent = gui
	return l
end

-- an upright pixel cylinder: three crossed boxes
local function drum(parent: Instance, x: number, y0: number, z: number, d: number, h: number, col: Color3, o: any?): BasePart
	local cf = CFrame.new(x, y0 + h / 2, z)
	local first = block(parent, Vector3.new(d * 0.76, h, d * 0.76), cf, col, table.clone(o or {}))
	block(parent, Vector3.new(d, h - 0.04, d * 0.46), cf * CFrame.new(0, -0.02, 0), col, table.clone(o or {}))
	block(parent, Vector3.new(d * 0.46, h - 0.08, d), cf * CFrame.new(0, -0.04, 0), col, table.clone(o or {}))
	return first
end

local function prop(parent: Instance, name: string, x: number, y: number, z: number, yaw: number, scale: number?, tint: any?)
	PropKit.Place("Fernwood", name, CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0), parent, tint, scale)
end

-- Hall ------------------------------------------------------------------------------------------------

local function buildFloor()
	local f = folder("Floor")
	-- 12-stud tiles in two teals, then a bright runner down the middle with arrows to the portal
	local row = 0
	for z = Z0, Z1 + 1, -12 do
		row += 1
		for i, x in { -24, -12, 0, 12 } do
			box(f, x, -2, z, x + 12, 0, z - 12, if (i + row) % 2 == 0 then C.FloorA else C.FloorB, { name = "Floor" })
		end
	end
	box(f, -5, 0, Z0 - 14, 5, 0.12, Z1, C.Runner, { name = "Runner", studs = false })
	for _, s in { -1, 1 } do
		box(f, 5 * s, 0, Z0 - 14, 5.8 * s, 0.16, Z1, C.RunnerEdge, { name = "RunnerEdge", studs = false })
	end
	for z = -4, Z1 + 8, -24 do
		for _, s in { -1, 1 } do
			block(f, Vector3.new(0.9, 0.1, 4.6), CFrame.new(1.45 * s, 0.2, z) * CFrame.Angles(0, math.rad(40) * s, 0), RGB(255, 236, 150), { deco = true, studs = false, mat = NEON, name = "Arrow" })
		end
	end
end

local function buildWalls()
	local f = folder("Walls")
	for z = Z0, Z1 + 1, -BAY do
		local zEnd = z - BAY
		for _, s in { -1, 1 } do
			local x = HALF_W * s
			local out = (HALF_W + 2) * s
			-- low wall: navy skirting, cream panel, teal line
			box(f, x, 0, z, out, 1, zEnd, C.Navy, { name = "Wall", studs = false })
			box(f, x + 0.3 * s, 1, z, out, 4, zEnd, C.Cream, { name = "Wall", studs = false })
			box(f, x, 4, z, out, 4.6, zEnd, C.Teal, { name = "Wall" })
			-- one big window per bay
			box(f, x + 0.7 * s, 4.6, z, x + 1.1 * s, 17, zEnd, C.GlassTint, { name = "Window", studs = false, mat = GLASS, transp = 0.94 }).CastShadow = false
			box(f, x, 17, z, out, 18.4, zEnd, C.Navy, { name = "Wall", studs = false })
			box(f, x + 0.3 * s, 18.4, z, out, WALL_TOP, zEnd, C.Cream, { name = "Wall", studs = false })
			glow(f, Vector3.new(0.24, 0.5, BAY - 5), CFrame.new(x - 0.1 * s, 17.7, z - BAY / 2), C.Amber)
		end
	end
	-- chunky ribs between the bays, arching over the hall, each with a gold heart
	for z = Z0, Z1, -BAY do
		for _, s in { -1, 1 } do
			local x = HALF_W * s
			box(f, x - 1.6 * s, 0, z + 1.6, x + 2.6 * s, WALL_TOP, z - 1.6, C.NavyLight, { name = "Rib", studs = false })
			box(f, x - 2.4 * s, 0, z + 2.2, x + 2.8 * s, 2, z - 2.2, C.Gold, { name = "RibFoot" })
			glow(f, Vector3.new(0.2, 9, 0.7), CFrame.new(x - 1.68 * s, 10.5, z), C.Cyan)
			-- the shoulder of the arch
			block(f, Vector3.new(11, 3.2, 3.2), CFrame.new((HALF_W - 3.4) * s, WALL_TOP + 1.2, z) * CFrame.Angles(0, 0, -math.rad(38) * s), C.NavyLight, { name = "Rib", studs = false })
			block(f, Vector3.new(3, 3, 3.7), CFrame.new((HALF_W - 7.4) * s, WALL_TOP + 4.2, z), C.Gold, { name = "RibJoint" })
		end
		box(f, -HALF_W + 7, WALL_TOP + 3, z + 1.6, HALF_W - 7, WALL_TOP + 6, z - 1.6, C.NavyLight, { name = "Rib", studs = false })
	end
	-- the roof: glass down the middle, cream slopes at the sides
	for z = Z0, Z1 + 1, -BAY do
		box(f, -13, WALL_TOP + 5, z - 1.6, 13, WALL_TOP + 5.4, z - BAY + 1.6, C.GlassTint, { name = "RoofGlass", studs = false, mat = GLASS, transp = 0.88 }).CastShadow = false
		for _, s in { -1, 1 } do
			block(f, Vector3.new(14.6, 0.8, BAY - 3.2), CFrame.new(18.6 * s, WALL_TOP + 2.4, z - BAY / 2) * CFrame.Angles(0, 0, -math.rad(28) * s), C.CreamDark, { name = "Roof", studs = false })
		end
	end
	-- the wall behind the spawn, with the logo sign
	box(f, -HALF_W - 2, 0, Z0 + 2, HALF_W + 2, WALL_TOP + 6, Z0, C.Navy, { name = "BackWall", studs = false })
	box(f, -20, 5, Z0, 20, 20, Z0 - 0.7, C.Ink, { name = "LogoBoard", studs = false })
	local board = box(f, -19.2, 5.8, Z0 - 0.7, 19.2, 19.2, Z0 - 1, C.NavyLight, { name = "Logo", studs = false })
	sign(board, Enum.NormalId.Front, "PRIMAL HOUR", RGB(255, 206, 62))
	for _, s in { -1, 1 } do
		glow(f, Vector3.new(0.5, 14, 0.4), CFrame.new(20.6 * s, 12.5, Z0 - 0.6), C.Amber)
	end
end

-- Play pads --------------------------------------------------------------------------------------------

-- little blocky people on the pad's sign: one per slot
local function person(parent: Instance, cf: CFrame, k: number, col: Color3)
	block(parent, Vector3.new(1.1, 1.1, 0.5) * k, cf * CFrame.new(0, 2.5 * k, 0), col, { deco = true, studs = false, mat = SMOOTH, name = "Icon" })
	block(parent, Vector3.new(1.9, 1.7, 0.5) * k, cf * CFrame.new(0, 0.95 * k, 0), col, { deco = true, studs = false, mat = SMOOTH, name = "Icon" })
end

local function buildPad(parent: Instance, index: number, slots: number, side: number, z: number)
	local col = LobbyBuilder.PadColors[slots]
	local m = Instance.new("Model")
	m.Name = `Pad_{index}`
	m:SetAttribute("Slots", slots)
	m:SetAttribute("PadIndex", index)
	m:SetAttribute("Count", 0)
	m.Parent = parent
	local x = 14.6 * side
	-- the platform: two drums and a glowing rim
	drum(m, x, 0, z, 15, 0.5, C.Ink, { name = "Base" })
	drum(m, x, 0.5, z, 13.6, 0.5, VoxelKit.Shade(col, 0.55), { name = "Top" })
	drum(m, x, 1, z, 9.2, 0.16, VoxelKit.Shade(col, 0.8), { name = "Top" })
	local n = 0
	for _, r in { { 6.95, 5.2, 0 }, { 0, 5.2, 6.95 } } do
		for _, s in { -1, 1 } do
			n += 1
			local p = glow(m, if r[1] > 0 then Vector3.new(0.5, 0.5, r[2] * 1.2) else Vector3.new(r[2] * 1.2, 0.5, 0.5), CFrame.new(x + r[1] * s, 0.86, z + r[3] * s), col)
			p.Name = "Ring" .. n
		end
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			n += 1
			local p = glow(m, Vector3.new(0.5, 0.5, 5.4), CFrame.new(x + 5.05 * sx, 0.86, z + 5.05 * sz) * CFrame.Angles(0, math.rad(45) * -sx * sz, 0), col)
			p.Name = "Ring" .. n
		end
	end
	-- the time capsule behind it: two pillars, a header with the slots, glowing tubes
	local bx = 21.6 * side
	local face = CFrame.lookAt(Vector3.new(bx, 0, z), Vector3.new(0, 0, z)) -- (-Z = toward the hall)
	for _, s in { -1, 1 } do
		block(m, Vector3.new(2, 12, 2.4), face * CFrame.new(6.2 * s, 6, 0.4), C.Navy, { name = "Pillar", studs = false })
		block(m, Vector3.new(2.6, 1.2, 3), face * CFrame.new(6.2 * s, 0.6, 0.4), C.Gold, { name = "PillarFoot" })
		glow(m, Vector3.new(0.7, 8, 0.2), face * CFrame.new(6.2 * s, 6.4, -0.86), col)
	end
	block(m, Vector3.new(15.4, 4.4, 2.8), face * CFrame.new(0, 14, 0.4), VoxelKit.Shade(col, 0.72), { name = "Header" })
	local screen = block(m, Vector3.new(13.8, 3.2, 0.3), face * CFrame.new(0, 13.9, -1.1), C.Ink, { name = "Screen", studs = false })
	sign(screen, Enum.NormalId.Front, LobbyBuilder.PadNames[slots], Color3.new(1, 1, 1), 34)
	for i = 1, slots do
		person(m, face * CFrame.new((i - (slots + 1) / 2) * 2.5, 16.4, 0.2), 0.95, col:Lerp(Color3.new(1, 1, 1), 0.35))
	end
	-- backlight between the pillars (never in the way of the window view)
	local lamp = glow(m, Vector3.new(9.4, 0.3, 0.3), face * CFrame.new(0, 11.7, -0.6), col)
	light(lamp, col, 16, 1.1)
	local zone = block(m, Vector3.new(12.5, 9, 12.5), CFrame.new(x, 5.4, z), col, { deco = true, studs = false, transp = 1, name = "Zone" })
	m.PrimaryPart = zone
	CollectionService:AddTag(m, "LobbyPad")
end

local function buildPads()
	local f = folder("Pads")
	local z = -48
	for i, pair in { { 1, 2 }, { 3, 5 }, { 2, 1 }, { 5, 3 } } do
		buildPad(f, i * 2 - 1, pair[1], -1, z)
		buildPad(f, i * 2, pair[2], 1, z)
		z -= 48
	end
end

-- Things to look at along the way ------------------------------------------------------------------------

-- a tube with a glowing egg / amber specimen
local function specimen(parent: Instance, x: number, z: number, col: Color3, egg: boolean)
	drum(parent, x, 0, z, 6, 1.4, C.Navy, { name = "TubeBase" })
	drum(parent, x, 1.4, z, 5, 0.4, C.Gold, { name = "TubeBase" })
	local g = block(parent, Vector3.new(4, 7, 4), CFrame.new(x, 5.3, z), col, { studs = false, mat = GLASS, transp = 0.72, name = "Tube" })
	g.CastShadow = false
	drum(parent, x, 8.8, z, 5, 0.9, C.Navy, { name = "TubeTop" })
	local inner = Instance.new("Model")
	inner.Name = "Specimen"
	if egg then
		local spots = { Vector3.new(0.7, 0.5, 1.12), Vector3.new(-0.8, -0.4, 1.12), Vector3.new(0.3, 1.1, -1.12) }
		block(inner, Vector3.new(2.2, 2.6, 2.2), CFrame.new(x, 4.9, z), C.Bone, { deco = true, studs = false, name = "Egg" })
		block(inner, Vector3.new(1.5, 3.4, 1.5), CFrame.new(x, 4.95, z), C.Bone, { deco = true, studs = false, name = "Egg" })
		for _, s in spots do
			block(inner, Vector3.new(0.7, 0.7, 0.1), CFrame.new(Vector3.new(x, 4.9, z) + s), col, { deco = true, studs = false, mat = NEON, name = "Spot" })
		end
	else
		for i = 1, 3 do
			block(inner, Vector3.new(1.3, 3.6 - i * 0.7, 1.3), CFrame.new(x, 4.6, z) * CFrame.Angles(0.35 * (i - 2), i * 2.1, 0.3) * CFrame.new(0, 0.4, 0), col, { deco = true, studs = false, mat = NEON, name = "Amber" })
		end
	end
	inner.Parent = parent
	CollectionService:AddTag(inner, "LobbySpin")
	light(g, col, 13, 1.2)
end

local function planter(parent: Instance, x: number, z: number, rng: Random)
	box(parent, x - 2.6, 0, z - 4, x + 2.6, 1.8, z + 4, C.Orange, { name = "Planter" })
	box(parent, x - 2.1, 1.8, z - 3.5, x + 2.1, 2, z + 3.5, RGB(92, 62, 44), { name = "Soil", deco = true })
	for i = -1, 1 do
		prop(parent, rng:NextNumber() < 0.5 and "FW_Fern_A" or "FW_Fern_B", x, 1.9, z + i * 2.2, rng:NextNumber(0, 6), 0.8)
	end
end

-- our own flying-dino skeleton hanging from the roof
local function skeleton(parent: Instance, at: CFrame)
	local m = Instance.new("Model")
	m.Name = "SkyBones"
	m.Parent = parent
	local function bone(size: Vector3, cf: CFrame, dark: boolean?)
		return block(m, size, at * cf, if dark then C.BoneDark else C.Bone, { name = "Bone", studs = false, noCollide = true })
	end
	for i = 0, 6 do -- spine and ribs
		bone(Vector3.new(1, 1, 1), CFrame.new(0, math.sin(i * 0.5) * 0.4, i * 1.3 - 4))
		if i > 0 and i < 6 then
			for _, s in { -1, 1 } do
				bone(Vector3.new(2, 0.4, 0.4), CFrame.new(1.3 * s, -0.6, i * 1.3 - 4) * CFrame.Angles(0, 0, -0.6 * s), true)
			end
		end
	end
	bone(Vector3.new(0.8, 0.8, 3), CFrame.new(0, 0.7, -6) * CFrame.Angles(0.35, 0, 0))
	bone(Vector3.new(2, 1.8, 2.6), CFrame.new(0, 1.7, -8.4)) -- skull
	bone(Vector3.new(0.9, 0.6, 5), CFrame.new(0, 1.7, -12), true) -- beak
	bone(Vector3.new(0.7, 0.4, 4.2), CFrame.new(0, 0.8, -11.4) * CFrame.Angles(0.16, 0, 0))
	bone(Vector3.new(0.6, 1.1, 4), CFrame.new(0, 3, -6.4) * CFrame.Angles(-0.4, 0, 0), true) -- crest
	for _, s in { -1, 1 } do
		glow(m, Vector3.new(0.2, 0.6, 0.6), at * CFrame.new(1.06 * s, 2, -8.8), C.Amber)
		bone(Vector3.new(7, 0.9, 0.9), CFrame.new(4 * s, 0.9, -2.4) * CFrame.Angles(0, 0.3 * s, 0.24 * s))
		bone(Vector3.new(8, 0.7, 0.7), CFrame.new(10.6 * s, 1.5, -2.2) * CFrame.Angles(0, -0.35 * s, -0.05 * s))
		for k = 1, 3 do -- long wing fingers
			bone(Vector3.new(0.45, 0.45, 5 + k * 1.4), CFrame.new((5 + k * 3.1) * s, 1.2, 0.8 + k * 0.4) * CFrame.Angles(0.05, -0.3 * s * k * 0.5, 0), true)
		end
		bone(Vector3.new(0.6, 0.6, 4), CFrame.new(1 * s, -0.4, 5.6) * CFrame.Angles(0.3, 0.2 * s, 0), true)
		block(m, Vector3.new(0.12, 7, 0.12), at * CFrame.new(3.4 * s, 4.4, -1), C.Ink, { deco = true, studs = false, name = "Wire" })
	end
end

local function buildDressing()
	local f = folder("Dressing")
	local rng = Random.new(5)
	-- between the pads: specimens and planters, taking turns
	local z = -72
	for i = 1, 3 do
		specimen(f, -19, z, if i % 2 == 0 then C.Cyan else C.Amber, i % 2 == 0)
		specimen(f, 19, z, if i % 2 == 0 then C.Amber else RGB(140, 255, 120), i % 2 == 1)
		z -= 48
	end
	for _, zz in { 24, -24, -216, -244 } do
		for _, s in { -1, 1 } do
			planter(f, 20 * s, zz, rng)
		end
	end
	skeleton(f, CFrame.new(0, 20.4, -96) * CFrame.Angles(0.06, 0, 0.05))
	-- the board with the best survivors (left) and the class corner (right), by the spawn
	local b = box(f, -23.6, 3, 14, -22.8, 16, -4, C.Gold, { name = "BoardFrame" })
	local face = box(f, -22.8, 3.8, 13.2, -22.5, 15.2, -3.2, C.Navy, { name = "Board", studs = false })
	CollectionService:AddTag(face, "LobbyBoard")
	_ = b
	local stand = Instance.new("Model")
	stand.Name = "ClassStand"
	stand.Parent = f
	drum(stand, 18, 0, 5, 9, 0.8, C.Navy, { name = "StandBase" })
	drum(stand, 18, 0.8, 5, 7.6, 0.4, C.Gold, { name = "StandTop" })
	box(stand, 21.4, 0, 11, 23.8, 13, -1, C.Orange, { name = "StandBack" })
	local cs = box(stand, 21, 9, 10.4, 21.4, 12.6, -0.4, C.Ink, { name = "StandSign", studs = false })
	sign(cs, Enum.NormalId.Left, "PICK A CLASS", RGB(255, 206, 62), 34)
	local spot = block(stand, Vector3.new(1, 1, 1), CFrame.new(18, 1.2, 5) * CFrame.Angles(0, math.rad(90), 0), C.Gold, { deco = true, transp = 1, studs = false, name = "ClassSpot" })
	stand.PrimaryPart = spot
	CollectionService:AddTag(stand, "LobbyClass")
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Change"
	prompt.ObjectText = "Class"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = spot
end

-- The portal hall --------------------------------------------------------------------------------------

local PORTAL = Vector3.new(0, 19, -300)
LobbyBuilder.Portal = PORTAL
LobbyBuilder.PortalRadius = 14.5

local function buildPortalHall()
	local f = folder("PortalHall")
	local zA, zB = Z1, -330
	-- round-ish floor, wider and with a raised dais
	local row = 0
	for z = zA, zB + 1, -13 do
		row += 1
		for i = 0, 5 do
			local x = -39 + i * 13
			box(f, x, -2, z, x + 13, 0, z - 13, if (i + row) % 2 == 0 then C.FloorA else C.FloorB, { name = "Floor" })
		end
	end
	box(f, -5, 0, zA, 5, 0.12, -276, C.Runner, { name = "Runner", studs = false })
	for i = 0, 2 do -- the steps up to the ring
		box(f, -19 + i * 1.6, i * 0.9, -276 - i * 3, 19 - i * 1.6, (i + 1) * 0.9, -312, if i % 2 == 0 then C.Gold else C.Orange, { name = "Step" })
	end
	-- walls: solid, dark and tall so the portal shines
	for _, s in { -1, 1 } do
		box(f, 39 * s, 0, zA, 42 * s, 42, zB, C.Navy, { name = "Wall", studs = false })
		box(f, (HALF_W + 2) * s, 0, zA + 0.5, 42 * s, 42, zA - 2, C.Navy, { name = "Wall", studs = false })
		for k = 0, 2 do
			local z = zA - 16 - k * 24
			box(f, 35.4 * s, 0, z + 2.4, 39 * s, 42, z - 2.4, C.NavyLight, { name = "Rib", studs = false })
			box(f, 34.4 * s, 0, z + 3, 39 * s, 2.4, z - 3, C.Gold, { name = "RibFoot" })
			glow(f, Vector3.new(0.3, 26, 0.9), CFrame.new(35.3 * s, 18, z), if k % 2 == 0 then C.Cyan else C.Amber)
		end
	end
	box(f, -42, 0, zB, 42, 42, zB - 3, C.Navy, { name = "Wall", studs = false })
	box(f, -42, 42, zA + 0.5, 42, 45, zB - 3, C.Ink, { name = "Roof", studs = false })
	box(f, -HALF_W - 2, WALL_TOP + 6, zA + 0.5, HALF_W + 2, 42, zA - 2, C.Navy, { name = "Wall", studs = false })
	-- the ring: two rows of big stone-and-metal blocks, every third one a glowing rune
	local ring = Instance.new("Model")
	ring.Name = "PortalRing"
	ring.Parent = f
	local N, R = 24, 17.6
	for i = 0, N - 1 do
		local a = i / N * math.pi * 2
		local cf = CFrame.new(PORTAL) * CFrame.Angles(0, 0, a) * CFrame.new(0, R, 0)
		local big = i % 3 == 0
		block(ring, Vector3.new(4.9, if big then 6 else 4.6, if big then 6.4 else 4.8), cf, if big then C.Gold elseif i % 2 == 0 then RGB(112, 100, 128) else RGB(134, 120, 150), { name = "RingStone" })
		if big then
			glow(ring, Vector3.new(2.4, 2.4, 0.3), cf * CFrame.new(0, 0, 3.3), C.Cyan)
			glow(ring, Vector3.new(0.8, 4.2, 0.36), cf * CFrame.new(0, 0, 3.3), C.Cyan)
		end
	end
	-- two dinosaur jaws of bone hold the ring
	for _, s in { -1, 1 } do
		for k = 0, 4 do
			local a = math.rad(196 + k * 15)
			local p = PORTAL + Vector3.new(math.cos(a) * 23.5 * -s, math.sin(a) * 21, 1.5)
			block(f, Vector3.new(4.4 - k * 0.3, 6, 4.4 - k * 0.3), CFrame.new(p) * CFrame.Angles(0, 0, (a + math.pi) * -s), if k % 2 == 0 then C.Bone else C.BoneDark, { name = "Bone" })
		end
		for k = 0, 2 do -- fangs pointing in
			block(f, Vector3.new(1.6, 4 - k * 0.6, 1.6), CFrame.new(PORTAL + Vector3.new((24 - k * 1.3) * s, -4 - k * 4.6, 3.6)) * CFrame.Angles(0, 0, math.rad(62) * s), C.Bone, { name = "Fang", studs = false })
		end
		-- fire bowls either side of the steps
		drum(f, 24 * s, 0, -282, 6, 4.4, C.NavyLight, { name = "Bowl" })
		drum(f, 24 * s, 4.4, -282, 7.4, 1.4, C.Gold, { name = "Bowl" })
		local coal = block(f, Vector3.new(4.4, 0.6, 4.4), CFrame.new(24 * s, 5.8, -282), C.Orange, { deco = true, studs = false, mat = NEON, name = "Coals" })
		light(coal, C.Amber, 26, 1.6)
		CollectionService:AddTag(coal, "LobbyFire")
	end
	local plane = block(f, Vector3.new(24, 24, 2), CFrame.new(PORTAL) * CFrame.Angles(0, math.pi, 0), C.Cyan, { deco = true, studs = false, transp = 1, name = "OpenWorldPortal" })
	CollectionService:AddTag(plane, "LobbyPortal")
	light(plane, C.Cyan, 46, 2.2)
	-- the sign hangs in the hallway, just before the hall opens up, so you read it all the way down
	block(f, Vector3.new(33, 6.4, 1.4), CFrame.new(0, 22.4, -231), C.Gold, { name = "SignFrame" })
	local s = block(f, Vector3.new(31.6, 5.2, 0.4), CFrame.new(0, 22.4, -230.2) * CFrame.Angles(0, math.pi, 0), C.Ink, { name = "Sign", studs = false })
	sign(s, Enum.NormalId.Front, "OPEN WORLD", RGB(130, 240, 255), 30)
	for _, sx in { -1, 1 } do
		block(f, Vector3.new(0.8, 3, 0.8), CFrame.new(12 * sx, 26.4, -231), C.Ink, { name = "Chain", studs = false })
		glow(f, Vector3.new(0.6, 5.2, 0.3), CFrame.new(15.3 * sx, 22.4, -230.05), C.Cyan)
	end
end

-- Outside: a strip of real jungle under the sun, closed off by stepped cliffs -----------------------------

local function buildOutside()
	local f = folder("Outside")
	local rng = Random.new(42)
	local FAR = 132
	for z = 72, -360, -36 do
		for _, s in { -1, 1 } do
			local col = C.Grass[rng:NextInteger(1, 3)]
			box(f, 26 * s, -4, z, 78 * s, -1, z - 36, col, { name = "Ground" })
			box(f, 78 * s, -4, z, FAR * s, rng:NextInteger(0, 1), z - 36, C.Grass[rng:NextInteger(1, 3)], { name = "Ground" })
			-- cliffs: three stepped rows
			for k = 0, 2 do
				local h = 16 + k * 20 + rng:NextInteger(0, 3) * 4
				box(f, (FAR + k * 14) * s, -4, z, (FAR + 14 + k * 14) * s, h, z - 36, C.Rock[(k + rng:NextInteger(0, 2)) % 3 + 1], { name = "Cliff", studs = false })
				box(f, (FAR + k * 14 - 0.6) * s, h, z, (FAR + 14 + k * 14) * s, h + 2, z - 36, C.Grass[rng:NextInteger(1, 3)], { name = "CliffTop" })
			end
		end
		task.wait()
	end
	-- the far ends
	for _, z in { { 72, 86 }, { -396, -410 } } do
		box(f, -170, -4, z[1], 170, 44, z[2], C.Rock[2], { name = "Cliff", studs = false })
	end
	-- a dirt trail the dinos walk along
	for _, s in { -1, 1 } do
		box(f, 40 * s, -1, 66, 60 * s, -0.8, -390, C.Path, { name = "Trail" })
	end
	-- trees behind the trail, bushes and ferns in front of it
	for _, s in { -1, 1 } do
		for z = 60, -380, -13 do
			local x = rng:NextNumber(74, 124) * s
			prop(f, ({ "FW_Tree_A", "FW_Tree_B", "FW_Tree_Tall", "FW_TreeFern_A", "FW_Tree_Tall" })[rng:NextInteger(1, 5)], x, if math.abs(x) > 78 then 0 else -1, z + rng:NextNumber(-4, 4), rng:NextNumber(0, 6), rng:NextNumber(1.2, 2), rng:NextNumber(0.86, 1))
			if rng:NextNumber() < 0.75 then
				prop(f, ({ "FW_Bush_A", "FW_Bush_B", "FW_Fern_A", "FW_Fern_B", "FW_Flowers_A", "FW_Flowers_B", "FW_Rock_A", "FW_Cycad" })[rng:NextInteger(1, 8)], rng:NextNumber(29, 37) * s, -1, z + rng:NextNumber(-5, 5), rng:NextNumber(0, 6), rng:NextNumber(0.6, 1))
			end
		end
		task.wait()
	end
	-- waterfalls down the cliffs
	for _, w in { { -1, -110 }, { 1, -190 }, { -1, -250 }, { 1, -20 } } do
		box(f, 131 * w[1], -1, w[2], 130.2 * w[1], 20, w[2] - 14, RGB(130, 214, 244), { deco = true, studs = false, transp = 0.12, name = "Waterfall" })
		box(f, 118 * w[1], -1, w[2] + 5, 131 * w[1], 1.3, w[2] - 19, RGB(70, 180, 226), { deco = true, studs = false, transp = 0.15, name = "Pool" })
	end
	-- who walks where (LobbyController makes them)
	local walks = {
		{ "Triceratops", 13, 6, -1, 46, 40 }, { "Parasaurolophus", 13, 8, 1, 47, 10 }, { "TyrannusRex", 17, 8, -1, 62, -170 },
		{ "BoingoBronto", 24, 6, 1, 66, -140 }, { "Gallimimus", 7, 18, 1, 42, -90 }, { "Ankylosaurus", 11, 5, -1, 45, -150 },
	}
	for _, w in walks do
		local p = block(f, Vector3.one, CFrame.new(w[5] * w[4], -0.8, w[6]), C.Path, { deco = true, transp = 1, studs = false, name = "DinoWalk" })
		p:SetAttribute("Species", w[1])
		p:SetAttribute("Size", w[2])
		p:SetAttribute("Speed", w[3])
		CollectionService:AddTag(p, "DinoWalk")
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
	buildFloor()
	buildWalls()
	buildPads()
	buildDressing()
	buildPortalHall()
	task.wait()
	buildOutside()
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Size = Vector3.new(20, 1, 12)
	spawn.CFrame = CFrame.new(0, 0.3, 20) -- (faces -Z: down the hallway, toward the portal)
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
