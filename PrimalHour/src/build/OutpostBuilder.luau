-- OutpostBuilder (v130): CHRONOS OUTPOST 7, the main base, rebuilt in the blocky voxel style
-- (studded Plastic blocks, calm stone / wood / orange palette; see PrimalHour/RESTYLE_PLAN.md) and
-- twice as big as before: walls -170..170 x 800..1060 (Config.World.Outpost).
--
--   North wall   the gatehouse: two towers, a wooden gate (two sliding leaves), the big sign
--   Avenue       gate -> the round plaza (spawn pad + the broken Time Gate)
--   West front   ARMORY (Armory + Gear stands, the Amber Cannon on show)
--   East front   GARAGE (Garage stand, two vehicles on turntables)
--   West street  the market: Salvage Trader + Crafting Station, then free stall plots
--   East street  the Hall of Elders (built at runtime by MiningService at Mining.Hall.Center)
--   South        COMMAND HQ: 2 floors, balcony with stairs at both ends, clock tower
--   The rest     lawns and gardens kept free for future stands: see OutpostBuilder.PLOTS
--
-- Gameplay contracts kept from the old base (BaseService, LeaderboardService, WorldFX, Tutorial):
--   GateLeaf models (Side, ClosedX, Slide; PrimaryPart = slab), GateControl panels (Body + "GatePrompt"),
--   GateBeacon parts ("BeaconLight"), GateMarker, BaseTurret models (Head / Housing / Muzzle, IsSensor
--   eye), TimeGateCore parts, the Leaderboard wall (attributes Leaderboard + BoardFace), "Terminal" /
--   "Trader" stands, SpawnLocation "OutpostSpawn".
-- Run through WorldBuilder.BuildAsync(), or OutpostBuilder.Rebuild() to redo just the base.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldConfig = require(ReplicatedStorage.Shared.Config.World)
local VfxTextures = require(ReplicatedStorage.Shared.Config.VfxTextures)
local Kit = require(script.Parent.Kit)
local VoxelKit = require(script.Parent.Voxel.VoxelKit)

local RGB = VoxelKit.RGB

local OutpostBuilder = {}

local Base = WorldConfig.Base
local OUT = WorldConfig.Outpost
local Y = Base.FloorY
local WALL_H = Base.WallHeight
local WALL_T = Base.WallThickness
local TOP = Y + WALL_H -- wall walk height
local BELOW = 18 -- the walls reach this far down (out of sight under the meadow)

-- Palette ---------------------------------------------------------------------------------------------
local STONE = { RGB(176, 168, 150), RGB(162, 154, 138), RGB(148, 141, 128), RGB(188, 180, 162) }
local STONE_LIGHT = RGB(206, 198, 180)
local STONE_DARK = { RGB(112, 106, 98), RGB(98, 93, 86) }
local WOOD = { RGB(150, 104, 64), RGB(132, 90, 56), RGB(118, 80, 50) }
local WOOD_LIGHT = RGB(176, 128, 80)
local ORANGE = { RGB(236, 120, 40), RGB(214, 104, 34), RGB(246, 142, 58) }
local RED_ROOF = { RGB(206, 72, 56), RGB(186, 60, 46) }
local TEAL_ROOF = { RGB(54, 166, 176), RGB(44, 146, 156) }
local TEAL = RGB(64, 190, 200)
local GLOW = RGB(110, 230, 255)
local WARM = RGB(255, 214, 140)
local IRON = RGB(70, 76, 88)
local IRON_LIGHT = RGB(112, 118, 130)
local PAVE = { RGB(170, 163, 150), RGB(158, 151, 139), RGB(148, 142, 131) } -- the yard (darker: the sun washes pale stone out)
local ROAD = { RGB(152, 130, 106), RGB(140, 120, 98) }
local KERB = RGB(120, 112, 100)
local GRASS = { RGB(94, 156, 60), RGB(88, 148, 56), RGB(102, 164, 66) }
local GLASS = RGB(72, 108, 146)
local GLASS_SHINE = RGB(170, 210, 236)
local DARK = RGB(40, 40, 46)
local CREAM = RGB(242, 232, 210)
local GOLD = RGB(240, 190, 60)
local INDIGO = { RGB(92, 98, 214), RGB(80, 86, 196) }
local FLOWERS = { RGB(236, 96, 140), RGB(250, 210, 70), RGB(246, 246, 240), RGB(220, 60, 60), RGB(160, 100, 220) }

-- Layout ----------------------------------------------------------------------------------------------
local PLAZA = Vector2.new(0, 925)
local PLAZA_R = 40
local TIME_GATE = Vector3.new(0, Y, 942)
local SPAWN = Vector3.new(0, Y, 900)

-- open spots kept for future stands / buildings (x0, z0) .. (x1, z1). Lawns or paving, light dressing only
-- round their edges. Also left as invisible markers in Outpost.Plots.
OutpostBuilder.PLOTS = {
	{ Name = "NorthWest", Min = Vector2.new(-160, 816), Max = Vector2.new(-96, 878), Lawn = true },
	{ Name = "NorthEast", Min = Vector2.new(100, 816), Max = Vector2.new(160, 878), Lawn = true },
	{ Name = "MarketNorth", Min = Vector2.new(-150, 890), Max = Vector2.new(-80, 914) },
	{ Name = "MarketSouth", Min = Vector2.new(-150, 936), Max = Vector2.new(-80, 960) },
	{ Name = "East", Min = Vector2.new(110, 892), Max = Vector2.new(160, 958), Lawn = true },
	{ Name = "SouthWest", Min = Vector2.new(-152, 972), Max = Vector2.new(-92, 1046), Lawn = true },
	{ Name = "SouthEast", Min = Vector2.new(92, 972), Max = Vector2.new(152, 1046), Lawn = true },
}
-- extra lawn strips (x0, x1, z0, z1)
local LAWNS = {
	{ -36, -18, 830, 880 }, { 18, 36, 830, 880 }, -- flanking the avenue
	{ -56, -14, 966, 980 }, { 14, 56, 966, 980 }, -- in front of the HQ
}

-- Part helpers ----------------------------------------------------------------------------------------

local K = VoxelKit.new(workspace, 130)

type Opts = { [string]: any }

local function opt(parent: Instance, o: Opts?): Opts
	local t: Opts = {}
	if o then
		for k, v in o do
			t[k] = v
		end
	end
	t.parent = parent
	return t
end

local function deco(o: Opts?): Opts
	local t: Opts = { deco = true }
	if o then
		for k, v in o do
			t[k] = v
		end
	end
	return t
end

-- world-axis box between two corners
local function box(parent: Instance, x0: number, y0: number, z0: number, x1: number, y1: number, z1: number, col: Color3, o: Opts?): BasePart
	return K:Box(math.min(x0, x1), math.min(y0, y1), math.min(z0, z1), math.max(x0, x1), math.max(y0, y1), math.max(z0, z1), col, opt(parent, o))
end

-- box in the local frame F (x right, y up, -z = front)
local function fbox(parent: Instance, F: CFrame, x0: number, y0: number, z0: number, x1: number, y1: number, z1: number, col: Color3, o: Opts?): BasePart
	local size = Vector3.new(math.abs(x1 - x0), math.abs(y1 - y0), math.abs(z1 - z0))
	return K:Block(size, F * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), col, opt(parent, o))
end

local function blk(parent: Instance, size: Vector3, cf: CFrame, col: Color3, o: Opts?): BasePart
	return K:Block(size, cf, col, opt(parent, o))
end

local function pointLight(p: BasePart, col: Color3, range: number, brightness: number): PointLight
	local l = Instance.new("PointLight")
	l.Color = col
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = p
	return l
end

-- round cartoon lettering (the same look as the bridge gateways)
local function signText(p: BasePart, face: Enum.NormalId, text: string, textCol: Color3?, scale: number?): SurfaceGui
	local s = scale or 0.78
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 24
	sg.LightInfluence = 0.2
	sg.MaxDistance = 450
	sg.Parent = p
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(0.94, s)
	t.Position = UDim2.fromScale(0.03, (1 - s) / 2)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = textCol or CREAM
	t.TextStrokeColor3 = DARK
	t.TextStrokeTransparency = 0
	t.Parent = sg
	return sg
end

-- a framed sign board on the front (-z) of frame F; (x, y) its centre, z its front plane
local function board(parent: Instance, F: CFrame, x: number, y: number, z: number, w: number, h: number, text: string, boardCol: Color3, trim: Color3, textCol: Color3?): BasePart
	fbox(parent, F, x - w / 2 - 0.6, y - h / 2 - 0.6, z + 0.2, x + w / 2 + 0.6, y + h / 2 + 0.6, z + 1, trim, deco({ name = "SignFrame" }))
	local b = fbox(parent, F, x - w / 2, y - h / 2, z, x + w / 2, y + h / 2, z + 0.6, boardCol, deco({ name = "Sign", studs = false }))
	signText(b, Enum.NormalId.Front, text, textCol)
	return b
end

-- a lantern: a glowing core inside a cage of bars under a cap (cf = the bottom centre)
local function lantern(parent: Instance, cf: CFrame, s: number, glow: Color3, range: number?, brightness: number?): BasePart
	local o = deco({ studs = false, name = "Lantern" })
	blk(parent, Vector3.new(1.5, 0.4, 1.5) * s, cf * CFrame.new(0, 0.2 * s, 0), IRON, o)
	for _, q in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		blk(parent, Vector3.new(0.26, 1.5, 0.26) * s, cf * CFrame.new(q[1] * 0.6 * s, 1.15 * s, q[2] * 0.6 * s), IRON, o)
	end
	local core = blk(parent, Vector3.new(0.95, 1.3, 0.95) * s, cf * CFrame.new(0, 1.1 * s, 0), glow, deco({ studs = false, mat = Enum.Material.Neon, name = "LanternGlow" }))
	blk(parent, Vector3.new(1.75, 0.4, 1.75) * s, cf * CFrame.new(0, 2.1 * s, 0), IRON, deco({ name = "Lantern" }))
	blk(parent, Vector3.new(0.7, 0.4, 0.7) * s, cf * CFrame.new(0, 2.5 * s, 0), IRON_LIGHT, deco({ name = "Lantern" }))
	if range then
		pointLight(core, glow, range, brightness or 1.1)
	end
	return core
end

-- a lantern hanging on a chain from a ceiling point
local function hangLantern(parent: Instance, top: Vector3, drop: number, s: number, glow: Color3, range: number?, brightness: number?)
	blk(parent, Vector3.new(0.25, drop, 0.25), CFrame.new(top - Vector3.new(0, drop / 2, 0)), IRON, deco({ studs = false, name = "Chain" }))
	return lantern(parent, CFrame.new(top - Vector3.new(0, drop + 2.7 * s, 0)), s, glow, range, brightness)
end

-- street lamp: stone foot, iron post, lantern on top
local function lampPost(parent: Instance, x: number, z: number, h: number, range: number?)
	box(parent, x - 1.2, Y, z - 1.2, x + 1.2, Y + 1.2, z + 1.2, STONE_DARK[1], { name = "LampFoot" })
	box(parent, x - 0.4, Y + 1.2, z - 0.4, x + 0.4, Y + h, z + 0.4, IRON, { name = "LampPost", studs = false })
	lantern(parent, CFrame.new(x, Y + h, z), 1.3, WARM, range)
end

-- a window on a wall: cf = centre of the window on the wall's outer face, its -Z pointing outward
local function window(parent: Instance, cf: CFrame, w: number, h: number, trim: Color3)
	local o = deco({ studs = false, name = "Window" })
	blk(parent, Vector3.new(w, h, 0.4), cf * CFrame.new(0, 0, -0.1), GLASS, deco({ studs = false, name = "WindowPane", mat = Enum.Material.SmoothPlastic }))
	blk(parent, Vector3.new(w * 0.24, h * 0.24, 0.5), cf * CFrame.new(-w * 0.24, h * 0.24, -0.15), GLASS_SHINE, o)
	for _, s in { -1, 1 } do
		blk(parent, Vector3.new(w + 1.4, 0.7, 0.8), cf * CFrame.new(0, s * (h / 2 + 0.35), -0.3), trim, o)
		blk(parent, Vector3.new(0.7, h, 0.8), cf * CFrame.new(s * (w / 2 + 0.35), 0, -0.3), trim, o)
	end
	blk(parent, Vector3.new(0.35, h, 0.6), cf * CFrame.new(0, 0, -0.25), trim, o)
	blk(parent, Vector3.new(w, 0.35, 0.6), cf * CFrame.new(0, 0, -0.25), trim, o)
	blk(parent, Vector3.new(w + 2.2, 0.6, 1.4), cf * CFrame.new(0, -h / 2 - 0.9, -0.6), STONE_LIGHT, deco({ name = "Sill" }))
end

-- a slit window (towers): dark slot under a light lintel
local function slit(parent: Instance, cf: CFrame, h: number)
	blk(parent, Vector3.new(1, h, 0.4), cf * CFrame.new(0, 0, -0.1), DARK, deco({ studs = false, name = "Slit" }))
	blk(parent, Vector3.new(2.6, 0.8, 0.8), cf * CFrame.new(0, h / 2 + 0.4, -0.3), STONE_LIGHT, deco({ name = "SlitLintel" }))
	blk(parent, Vector3.new(2.2, 0.6, 0.8), cf * CFrame.new(0, -h / 2 - 0.3, -0.3), STONE_LIGHT, deco({ name = "SlitSill" }))
end

-- a solid block in frame F cut into horizontal courses (course k = y in [k*ch, (k+1)*ch)), tones by k
local function courses(parent: Instance, F: CFrame, x0: number, x1: number, z0: number, z1: number, y0: number, y1: number, cols: { Color3 }, ch: number, name: string?)
	local k = math.floor(y0 / ch + 1e-6)
	local y = y0
	while y < y1 - 1e-3 do
		local yt = math.min(y1, (k + 1) * ch)
		if yt - y > 1e-3 then
			fbox(parent, F, x0, y, z0, x1, yt, z1, cols[k % #cols + 1], { name = name or "Wall" })
		end
		y = yt
		k += 1
	end
end

-- a stepped (hipped) roof: layers shrinking `step` per side, `lh` tall, until a side gets below minD
local function steppedRoof(parent: Instance, F: CFrame, w: number, d: number, y0: number, step: number, lh: number, cols: { Color3 }, minD: number): number
	local i = 0
	while true do
		local wi, di = w - 2 * step * i, d - 2 * step * i
		if wi < minD or di < minD then
			break
		end
		fbox(parent, F, -wi / 2, y0 + i * lh, -di / 2, wi / 2, y0 + (i + 1) * lh, di / 2, cols[i % #cols + 1], { name = "Roof" })
		i += 1
	end
	return y0 + i * lh
end

-- a stone body with a dark plinth course and light corner quoins (towers, the clock tower)
local function keep(parent: Instance, F: CFrame, hx: number, hz: number, y0: number, y1: number, plinth: boolean)
	local k = math.floor(y0 / 4 + 1e-6)
	local y = y0
	while y < y1 - 1e-3 do
		local yt = math.min(y1, (k + 1) * 4)
		local low = plinth and y < 4
		local inset = if low then 0.6 else 0
		fbox(parent, F, -hx - inset, y, -hz - inset, hx + inset, yt, hz + inset, if low then STONE_DARK[1] else STONE[(k % 2) * 2 + 1], { name = "Stone" })
		if not low and yt - y > 1.5 and k % 2 == 0 then -- light corner stones on every other course
			local a, b = if k % 4 == 0 then 4 else 2.4, if k % 4 == 0 then 2.4 else 4
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					fbox(parent, F, sx * (hx + 0.4), y, sz * (hz + 0.4), sx * (hx - a), yt, sz * (hz - b), STONE_LIGHT, { name = "Quoin" })
				end
			end
		end
		y = yt
		k += 1
	end
end

-- crenellated deck on top of a keep at height y (overhanging corbel band + deck + merlons)
local function battlements(parent: Instance, F: CFrame, hx: number, hz: number, y: number)
	fbox(parent, F, -hx - 1.2, y, -hz - 1.2, hx + 1.2, y + 2, hz + 1.2, STONE_DARK[1], { name = "Corbel" })
	fbox(parent, F, -hx - 1.6, y + 2, -hz - 1.6, hx + 1.6, y + 3, hz + 1.6, STONE_LIGHT, { name = "Deck" })
	local ex, ez = hx + 1.6, hz + 1.6
	for _, side in { -1, 1 } do
		for i = 0, 3 do
			local t = -ex + 1.5 + i * (2 * ex - 3) / 3
			fbox(parent, F, t - 1.5, y + 3, side * ez, t + 1.5, y + 6, side * (ez - 1.6), STONE[1 + i % 2 * 3], { name = "Merlon" })
			local u = -ez + 1.5 + i * (2 * ez - 3) / 3
			fbox(parent, F, side * ex, y + 3, u - 1.5, side * (ex - 1.6), y + 6, u + 1.5, STONE[1 + i % 2 * 3], { name = "Merlon" })
		end
	end
	return y + 3
end

-- a stepped pennant on a pole (blocks getting shorter toward the tip)
local function pennant(parent: Instance, base: Vector3, h: number, col: Color3, dirX: number)
	box(parent, base.X - 0.35, base.Y, base.Z - 0.35, base.X + 0.35, base.Y + h, base.Z + 0.35, IRON, deco({ name = "FlagPole", studs = false }))
	box(parent, base.X - 0.6, base.Y + h, base.Z - 0.6, base.X + 0.6, base.Y + h + 0.8, base.Z + 0.6, GOLD, deco({ name = "Finial" }))
	for i = 0, 3 do
		local len = 5 - i * 1.2
		local y = base.Y + h - 1 - i * 0.9
		box(parent, base.X + dirX * 0.35, y - 0.9, base.Z - 0.15, base.X + dirX * (0.35 + len), y, base.Z + 0.15, col, deco({ name = "Pennant", studs = false }))
	end
end

-- a wall banner hanging on a face (cf = top centre on the face, -Z outward): cloth, swallowtail, clock emblem
local function banner(parent: Instance, cf: CFrame, w: number, h: number, col: Color3)
	local o = deco({ studs = false, name = "Banner" })
	blk(parent, Vector3.new(w + 1.6, 0.6, 0.6), cf * CFrame.new(0, 0.3, -0.5), IRON, deco({ name = "BannerRod" }))
	blk(parent, Vector3.new(w, h, 0.3), cf * CFrame.new(0, -h / 2, -0.25), col, o)
	for _, s in { -1, 1 } do
		blk(parent, Vector3.new(w / 2 - 0.6, 1.6, 0.3), cf * CFrame.new(s * (w / 4 + 0.3), -h - 0.8, -0.25), col, o)
	end
	blk(parent, Vector3.new(w, 0.5, 0.34), cf * CFrame.new(0, -h + 0.6, -0.26), GOLD, o)
	-- clock emblem
	blk(parent, Vector3.new(w * 0.56, w * 0.56, 0.34), cf * CFrame.new(0, -h * 0.4, -0.27), CREAM, o)
	blk(parent, Vector3.new(0.35, w * 0.22, 0.38), cf * CFrame.new(0, -h * 0.4 + w * 0.1, -0.28), DARK, o)
	blk(parent, Vector3.new(w * 0.18, 0.35, 0.38), cf * CFrame.new(w * 0.08, -h * 0.4, -0.28), DARK, o)
end

-- planter with blocky flowers
local function planter(parent: Instance, x: number, z: number, w: number, d: number, rng: Random)
	box(parent, x - w / 2, Y, z - d / 2, x + w / 2, Y + 1.6, z + d / 2, STONE_DARK[1], { name = "Planter" })
	box(parent, x - w / 2 + 0.6, Y + 1.6, z - d / 2 + 0.6, x + w / 2 - 0.6, Y + 1.9, z + d / 2 - 0.6, GRASS[1], deco({ name = "PlanterSoil" }))
	local n = math.max(2, math.floor(w * d / 7))
	for _ = 1, n do
		local fx = x + rng:NextNumber(-w / 2 + 1.2, w / 2 - 1.2)
		local fz = z + rng:NextNumber(-d / 2 + 1.2, d / 2 - 1.2)
		local hgt = rng:NextNumber(1, 2.2)
		box(parent, fx - 0.2, Y + 1.9, fz - 0.2, fx + 0.2, Y + 1.9 + hgt, fz + 0.2, GRASS[2], deco({ name = "Stem", studs = false }))
		box(parent, fx - 0.6, Y + 1.9 + hgt, fz - 0.6, fx + 0.6, Y + 3.1 + hgt, fz + 0.6, FLOWERS[rng:NextInteger(1, #FLOWERS)], deco({ name = "Bloom" }))
	end
end

-- blocky flowers straight on a lawn
local function flowerPatch(parent: Instance, x: number, z: number, r: number, n: number, rng: Random)
	for _ = 1, n do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(0, r)
		local fx, fz = x + math.cos(a) * d, z + math.sin(a) * d
		local hgt = rng:NextNumber(0.8, 1.8)
		box(parent, fx - 0.2, Y, fz - 0.2, fx + 0.2, Y + hgt, fz + 0.2, GRASS[2], deco({ name = "Stem", studs = false }))
		box(parent, fx - 0.6, Y + hgt, fz - 0.6, fx + 0.6, Y + hgt + 1.2, fz + 0.6, FLOWERS[rng:NextInteger(1, #FLOWERS)], deco({ name = "Bloom" }))
	end
end

local function bench(parent: Instance, cf: CFrame)
	blk(parent, Vector3.new(6, 0.6, 2), cf * CFrame.new(0, 1.8, 0), WOOD[1], { name = "Bench" })
	blk(parent, Vector3.new(6, 1.8, 0.5), cf * CFrame.new(0, 2.9, 0.9), WOOD[2], { name = "BenchBack" })
	for _, s in { -1, 1 } do
		blk(parent, Vector3.new(0.8, 1.5, 1.8), cf * CFrame.new(s * 2.4, 0.75, 0), STONE_DARK[1], { name = "BenchLeg" })
	end
end

local function crate(parent: Instance, cf: CFrame, s: number, col: Color3?)
	blk(parent, Vector3.new(s, s, s), cf * CFrame.new(0, s / 2, 0), col or WOOD[1], { name = "Crate" })
	blk(parent, Vector3.new(s + 0.2, s * 0.18, s + 0.2), cf * CFrame.new(0, s * 0.5, 0), WOOD[3], deco({ name = "CrateBand" }))
end

local function barrel(parent: Instance, cf: CFrame, col: Color3)
	blk(parent, Vector3.new(2.4, 3.4, 2.4), cf * CFrame.new(0, 1.7, 0), col, { name = "Barrel" })
	for _, y in { 0.7, 2.7 } do
		blk(parent, Vector3.new(2.6, 0.4, 2.6), cf * CFrame.new(0, y, 0), IRON, deco({ name = "BarrelBand" }))
	end
end

-- A straight flight of block steps going from `from` (floor point at the foot, middle of the flight) along dir.
local function stairs(parent: Instance, from: Vector3, dir: Vector3, width: number, steps: number, rise: number, run: number, cols: { Color3 })
	local m = Kit.Model("Stairs", parent)
	local F = CFrame.lookAt(from, from + dir) -- -z = up the stairs
	for i = 1, steps do
		fbox(m, F, -width / 2, 0, -(i - 1) * run, width / 2, i * rise, -i * run, cols[i % #cols + 1], { name = "Step" })
	end
	return m
end

-- A console that opens a tablet app (or the trader when app == "Trader"). Also used by the camps.
local function terminal(parent: Instance, pos: Vector3, facing: Vector3, app: string, label: string)
	local m = Kit.Model(app .. "Terminal", parent)
	local cf = CFrame.lookAt(pos + Vector3.new(0, 2, 0), pos + Vector3.new(0, 2, 0) + facing)
	local body = blk(m, Vector3.new(4, 4, 1.6), cf, IRON, { name = "Body" })
	blk(m, Vector3.new(4.4, 0.5, 2), cf * CFrame.new(0, 2.25, 0), ORANGE[1], { name = "Cap" })
	local screen = blk(m, Vector3.new(3.2, 2, 0.2), cf * CFrame.new(0, 0.5, -0.85), RGB(30, 50, 40), deco({ name = "Screen", mat = Enum.Material.Neon, studs = false }))
	signText(screen, Enum.NormalId.Front, label, ORANGE[3])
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

-- a stand against a wall of frame F: (x, y, z) a point on the wall's inner face, inward = local direction
local function standAt(terminals: Instance, F: CFrame, app: string, label: string, x: number, y: number, z: number, inward: Vector3): Model
	local Stands = require(script.Parent.Stands)
	local o, f = Stands.AgainstWall(F:PointToWorldSpace(Vector3.new(x, y, z)), F:VectorToWorldSpace(inward))
	return Stands.Build(terminals, app, o, f, label)
end

-- Buildings -------------------------------------------------------------------------------------------

type HouseSpec = {
	W: number, D: number, H: number, -- outside size and wall height
	Wall: { Color3 }, Trim: Color3, Roof: { Color3 },
	DoorW: number, DoorH: number, Sign: string, SignBoard: Color3?,
	Lights: { Vector2 }?, -- hanging lanterns (local x, z)
	FrontWindows: boolean?,
}

-- One-storey building in frame F (origin = middle of the floor at yard level, -z = the front with the door):
-- plank floor, dark plinth, 2-tone coursed walls, corner pillars, an eave band, a stepped roof, framed windows,
-- a door frame with a sign board and two lanterns. Returns the model and the floor height (local y).
local function house(parent: Instance, name: string, F: CFrame, s: HouseSpec): (Model, number)
	local m = Kit.Model(name, parent)
	local W, D, H, T = s.W, s.D, s.H, 1.6
	local hw, hd = W / 2, D / 2
	local dw, dh = s.DoorW, s.DoorH
	-- plank floor
	local n = math.max(1, math.floor(D / 4))
	for i = 0, n - 1 do
		fbox(m, F, -hw, -1.4, -hd + i * D / n, hw, 0.6, -hd + (i + 1) * D / n, WOOD[i % 2 + 1], { name = "Floor" })
	end
	-- plinth
	local P = 0.6
	fbox(m, F, -hw - P, 0, hd - T + 0.4, hw + P, 1.8, hd + P, STONE_DARK[1], { name = "Plinth" })
	fbox(m, F, -hw - P, 0, -hd - P, -hw + T - 0.4, 1.8, hd + P, STONE_DARK[1], { name = "Plinth" })
	fbox(m, F, hw - T + 0.4, 0, -hd - P, hw + P, 1.8, hd + P, STONE_DARK[1], { name = "Plinth" })
	fbox(m, F, -hw - P, 0, -hd - P, -dw / 2, 1.8, -hd + T - 0.4, STONE_DARK[1], { name = "Plinth" })
	fbox(m, F, dw / 2, 0, -hd - P, hw + P, 1.8, -hd + T - 0.4, STONE_DARK[1], { name = "Plinth" })
	-- coursed walls
	local CH = 3.2
	courses(m, F, -hw, hw, hd - T, hd, 0, H, s.Wall, CH)
	courses(m, F, -hw, -hw + T, -hd + T, hd - T, 0, H, s.Wall, CH)
	courses(m, F, hw - T, hw, -hd + T, hd - T, 0, H, s.Wall, CH)
	courses(m, F, -hw, -dw / 2, -hd, -hd + T, 0, H, s.Wall, CH)
	courses(m, F, dw / 2, hw, -hd, -hd + T, 0, H, s.Wall, CH)
	courses(m, F, -dw / 2, dw / 2, -hd, -hd + T, dh, H, s.Wall, CH)
	-- corner pillars + eave band
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			fbox(m, F, sx * hw - 1.4, 0, sz * hd - 1.4, sx * hw + 1.4, H + 0.6, sz * hd + 1.4, s.Trim, { name = "Corner" })
		end
	end
	local E = 0.5
	fbox(m, F, -hw - E, H, -hd - E, hw + E, H + 1.2, -hd + T, s.Trim, { name = "Eave" })
	fbox(m, F, -hw - E, H, hd - T, hw + E, H + 1.2, hd + E, s.Trim, { name = "Eave" })
	fbox(m, F, -hw - E, H, -hd + T, -hw + T, H + 1.2, hd - T, s.Trim, { name = "Eave" })
	fbox(m, F, hw - T, H, -hd + T, hw + E, H + 1.2, hd - T, s.Trim, { name = "Eave" })
	steppedRoof(m, F, W + 4, D + 4, H + 1.2, 2, 1.4, s.Roof, 6)
	-- windows
	local wy = H * 0.52
	local function along(len: number, place: (number) -> ())
		local k = math.max(1, math.floor(len / 12))
		for i = 1, k do
			place(-len / 2 + i * len / (k + 1))
		end
	end
	along(W - 8, function(t)
		window(m, F * CFrame.new(t, wy, hd) * CFrame.Angles(0, math.pi, 0), 4, 4, s.Trim)
	end)
	along(D - 8, function(t)
		window(m, F * CFrame.new(-hw, wy, t) * CFrame.Angles(0, math.pi / 2, 0), 4, 4, s.Trim)
		window(m, F * CFrame.new(hw, wy, t) * CFrame.Angles(0, -math.pi / 2, 0), 4, 4, s.Trim)
	end)
	if s.FrontWindows then
		for _, sx in { -1, 1 } do
			window(m, F * CFrame.new(sx * (dw / 2 + (hw - dw / 2) / 2), wy, -hd), 4, 4, s.Trim)
		end
	end
	-- door frame, step, sign, lanterns
	for _, sx in { -1, 1 } do
		fbox(m, F, sx * dw / 2 - 0.8, 0, -hd - 0.7, sx * dw / 2 + 0.8, dh + 0.8, -hd + T + 0.3, s.Trim, { name = "DoorJamb" })
	end
	fbox(m, F, -dw / 2 - 0.8, dh, -hd - 0.7, dw / 2 + 0.8, dh + 1.6, -hd + T + 0.3, s.Trim, { name = "DoorLintel" })
	fbox(m, F, -dw / 2 - 1, 0, -hd - 2.4, dw / 2 + 1, 0.6, -hd, STONE_LIGHT, { name = "DoorStep" })
	board(m, F, 0, dh + 1.6 + 2.3, -hd - 1, math.min(dw + 8, W - 10), 3.4, s.Sign, s.SignBoard or WOOD[3], s.Trim)
	for _, sx in { -1, 1 } do
		local x = sx * (dw / 2 + 2.8)
		fbox(m, F, x - 0.5, dh - 3.2, -hd - 1.9, x + 0.5, dh - 2.6, -hd, IRON, deco({ name = "LampBracket", studs = false }))
		lantern(m, F * CFrame.new(x, dh - 2.6, -hd - 1.4), 0.9, WARM)
	end
	for _, l in s.Lights or {} do
		local top = F:PointToWorldSpace(Vector3.new(l.X, H + 1.2, l.Y))
		hangLantern(m, top, 1.6, 1.1, WARM, 36, 1.8) -- indoors: brighter
	end
	return m, 0.6
end

-- Walls -----------------------------------------------------------------------------------------------

-- one straight wall run from a to b; outward = the side facing the meadow
-- wall lanterns skip the stairs and the side towers
local function nearStairs(p: Vector3): boolean
	local ghx = Base.Gate.Width / 2 + 18
	return (math.abs(p.Z - OUT.Min.Y) < 12 and math.abs(p.X) > ghx and math.abs(p.X) < ghx + 46)
		or (math.abs(math.abs(p.X) - OUT.Max.X) < 12 and p.Z > OUT.Max.Y - 60)
		or (math.abs(math.abs(p.X) - OUT.Max.X) < 12 and math.abs(p.Z - (OUT.Min.Y + OUT.Max.Y) / 2) < 12)
end

local function wallRun(parent: Instance, a: Vector2, b: Vector2, outward: Vector2, rng: Random)
	local mid = (a + b) / 2
	local L = (b - a).Magnitude
	local out3 = Vector3.new(outward.X, 0, outward.Y)
	local F = CFrame.lookAt(Vector3.new(mid.X, Y, mid.Y), Vector3.new(mid.X, Y, mid.Y) + out3) -- x along, -z out
	local hl, ht = L / 2, WALL_T / 2
	fbox(parent, F, -hl, -BELOW, -ht, hl, 0, ht, STONE_DARK[2], { name = "Footing", studs = false })
	local function run(y0: number, y1: number, inset: number, cols: { Color3 }, minL: number, maxL: number, name: string)
		local x = -hl
		local first = true
		local last = nil
		while x < hl - 0.01 do
			local l = rng:NextNumber(minL, maxL)
			if first then
				l *= rng:NextNumber(0.3, 1)
				first = false
			end
			local x1 = math.min(hl, x + l)
			if hl - x1 < minL * 0.5 then
				x1 = hl
			end
			local c = cols[rng:NextInteger(1, #cols)]
			if c == last then
				c = cols[(table.find(cols, c) :: number) % #cols + 1]
			end
			last = c
			fbox(parent, F, x, y0, -ht - inset, x1, y1, ht + inset, c, { name = name })
			x = x1
		end
	end
	run(0, 4, 0.6, STONE_DARK, 14, 24, "Plinth")
	for c = 0, 3 do
		run(4 + c * 4, 8 + c * 4, 0, STONE, 11, 22, "Stone")
	end
	run(20, WALL_H, 0.5, { STONE_LIGHT, STONE[4] }, 14, 24, "Cornice")
	-- merlons along the outer edge of the walk
	local n = math.floor(L / 8)
	local start = -hl + (L - n * 8) / 2
	for k = 0, n - 1 do
		local x = start + k * 8 + 4
		fbox(parent, F, x - 2, WALL_H, -ht - 0.5, x + 2, WALL_H + 4, -ht + 1.3, if k % 2 == 0 then STONE[1] else STONE[4], { name = "Merlon" })
	end
	-- stepped buttresses on the outside, lanterns under the walk on the inside
	local nb = math.max(1, math.floor(L / 40))
	for k = 1, nb do
		local x = -hl + k * L / (nb + 1)
		fbox(parent, F, x - 2.5, -2, -ht - 3, x + 2.5, 14, -ht, STONE[2], { name = "Buttress" })
		fbox(parent, F, x - 3, -2, -ht - 5, x + 3, 6, -ht - 3, STONE[3], { name = "Buttress" })
	end
	local nl = math.max(1, math.floor(L / 56))
	for k = 0, nl - 1 do
		local x = -hl + (k + 0.5) * L / nl
		if not nearStairs(F:PointToWorldSpace(Vector3.new(x, 0, ht))) then
			fbox(parent, F, x - 0.5, 13.4, ht, x + 0.5, 14, ht + 1.9, IRON, deco({ name = "LampBracket", studs = false }))
			lantern(parent, F * CFrame.new(x, 14, ht + 1.4), 1.1, WARM)
		end
	end
	return F
end

-- a corner / side tower; returns the turret spot on its deck
local function tower(parent: Instance, cx: number, cz: number, size: number, height: number, flagDir: number): Vector3
	local m = Kit.Model("Tower", parent)
	local h = size / 2
	local F = CFrame.new(cx, Y, cz)
	fbox(m, F, -h, -BELOW, -h, h, 0, h, STONE_DARK[2], { name = "Footing", studs = false })
	keep(m, F, h, h, 0, height, true)
	local deckY = battlements(m, F, h, h, height)
	-- slits on all four faces
	for i = 0, 3 do
		local face = F * CFrame.Angles(0, i * math.pi / 2, 0)
		for _, y in { height * 0.45, height * 0.72 } do
			slit(m, face * CFrame.new(0, y, -h), 3)
		end
	end
	pennant(m, F:PointToWorldSpace(Vector3.new(-h + 0.4, deckY, -h + 0.4)), 10, ORANGE[1], flagDir)
	return F:PointToWorldSpace(Vector3.new(0, deckY, 0))
end

-- Turrets ---------------------------------------------------------------------------------------------

local function turret(parent: Instance, at: Vector3, name: string, platform: Instance)
	local m = Kit.Model(name, parent)
	local pv = Instance.new("ObjectValue") -- BaseService ignores this model in the turret's line of sight
	pv.Name = "Platform"
	pv.Value = platform
	pv.Parent = m
	blk(m, Vector3.new(5, 1.2, 5), CFrame.new(at + Vector3.new(0, 0.6, 0)), STONE_DARK[1], { name = "Mount" })
	blk(m, Vector3.new(3.4, 1.2, 3.4), CFrame.new(at + Vector3.new(0, 1.8, 0)), IRON, { name = "Mount" })
	local head = Kit.Model("Head", m)
	local pivot = CFrame.new(at + Vector3.new(0, 3.6, 0))
	local housing = blk(head, Vector3.new(3.6, 2.4, 3.8), pivot, IRON_LIGHT, { name = "Housing" })
	blk(head, Vector3.new(3.8, 0.5, 4), pivot * CFrame.new(0, 1.2, 0), ORANGE[1], { name = "Stripe", noCollide = true })
	for _, sx in { -0.75, 0.75 } do
		blk(head, Vector3.new(0.6, 0.6, 3.6), pivot * CFrame.new(sx, 0.2, -3.5), IRON, { name = "Barrel", noCollide = true, studs = false })
		blk(head, Vector3.new(0.9, 0.9, 0.6), pivot * CFrame.new(sx, 0.2, -5), DARK, { name = "MuzzleTip", noCollide = true, studs = false })
	end
	local eye = blk(head, Vector3.new(1, 0.5, 0.2), pivot * CFrame.new(0, 0.6, -1.95), RGB(255, 60, 40), deco({ name = "Sensor", mat = Enum.Material.Neon, studs = false }))
	eye:SetAttribute("IsSensor", true)
	local muzzle = Instance.new("Attachment")
	muzzle.Name = "Muzzle"
	muzzle.Position = Vector3.new(0, 0.2, -5.3)
	muzzle.Parent = housing
	head.PrimaryPart = housing
	m.PrimaryPart = housing
	CollectionService:AddTag(m, "BaseTurret")
	return m
end

-- Gatehouse + gate ------------------------------------------------------------------------------------

local function gatehouse(parent: Instance, walls: Instance): { Vector3 }
	local g = Base.Gate
	local z = OUT.Min.Y
	local half = g.Width / 2
	local F = CFrame.new(g.X, Y, z) -- -z = outward (north)
	local gh = Kit.Model("Gatehouse", walls)
	local spots = {}
	local TW = 18 -- tower width (from the opening's edge outward)
	local front = -8
	for _, sx in { -1, 1 } do
		local cx = sx * (half + TW / 2)
		local T = F * CFrame.new(cx, 0, 0)
		local hx, hz = TW / 2, 8
		fbox(gh, T, -hx, -BELOW, -hz, hx, 0, hz, STONE_DARK[2], { name = "Footing", studs = false })
		keep(gh, T, hx, hz, 0, WALL_H, true)
		-- the wall walk runs through the tower (a 6-tall tunnel between two side walls)
		fbox(gh, T, -hx, WALL_H, -hz, hx, WALL_H + 6, -WALL_T / 2 - 2, STONE[2], { name = "Stone" })
		fbox(gh, T, -hx, WALL_H, WALL_T / 2 + 2, hx, WALL_H + 6, hz, STONE[2], { name = "Stone" })
		keep(gh, T, hx, hz, WALL_H + 6, WALL_H + 16, false)
		local deckY = battlements(gh, T, hx, hz, WALL_H + 16)
		table.insert(spots, T:PointToWorldSpace(Vector3.new(0, deckY, 0)))
		-- big banner on the outer face, slits
		banner(gh, T * CFrame.new(0, 19, front), 6, 12, ORANGE[1])
		for _, y in { 30, 36 } do
			slit(gh, T * CFrame.new(0, y, front), 3)
		end
		slit(gh, T * CFrame.Angles(0, sx * -math.pi / 2, 0) * CFrame.new(0, WALL_H + 11, -hx), 3)
		pennant(gh, T:PointToWorldSpace(Vector3.new(sx * (hx - 0.4), deckY, front + 0.4)), 12, ORANGE[1], sx)
	end
	-- over the gate: the lintel (wall walk on top) and a tall arch beam in front carrying the big sign
	local gm = Kit.Model("MainGate", parent)
	fbox(gm, F, -half - 0.2, g.Height, -WALL_T / 2, half + 0.2, WALL_H, WALL_T / 2, STONE[1], { name = "Lintel" })
	fbox(gh, F, -half, g.Height, front, half, WALL_H + 8, -WALL_T / 2, STONE[3], { name = "Arch" })
	fbox(gh, F, -half, g.Height, front - 0.8, half, g.Height + 1.2, front, STONE_DARK[1], { name = "ArchTrim" })
	for i = 0, 4 do
		local x = -half + 1.5 + i * (g.Width - 3) / 4
		fbox(gh, F, x - 1.5, WALL_H + 8, front, x + 1.5, WALL_H + 11, front + 1.8, STONE[1 + i % 2 * 3], { name = "Merlon" })
	end
	board(gh, F, 0, WALL_H + 3, front - 0.8, g.Width - 2, 7, "CHRONOS OUTPOST 7", WOOD[3], ORANGE[1], CREAM)
	board(gh, F * CFrame.Angles(0, math.pi, 0), 0, g.Height + 2, -WALL_T / 2 - 0.8, g.Width - 4, 3, "KEEP THE GATE SHUT!", WOOD[3], ORANGE[1], CREAM)
	-- the leaves (BaseService slides them sideways into the towers)
	local leafW = half + 0.5
	for _, side in { -1, 1 } do
		local leaf = Kit.Model("Leaf", gm)
		local closedX = g.X + side * (leafW / 2 - 0.25)
		local cf = CFrame.new(closedX, Y + g.Height / 2, z)
		local slab = blk(leaf, Vector3.new(leafW, g.Height, 2.6), cf, WOOD[2], { name = "Slab" })
		local n = 6
		for i = 0, n - 1 do
			local px = -leafW / 2 + (i + 0.5) * leafW / n
			blk(leaf, Vector3.new(leafW / n - 0.4, g.Height - 0.6, 2.9), cf * CFrame.new(px, 0, 0), if i % 2 == 0 then WOOD[1] else WOOD_LIGHT, deco({ name = "Plank" }))
		end
		for _, by in { -g.Height / 2 + 3, 0, g.Height / 2 - 3 } do
			blk(leaf, Vector3.new(leafW, 1.4, 3.2), cf * CFrame.new(0, by, 0), IRON, deco({ name = "Band" }))
			for k = 0, 2 do
				blk(leaf, Vector3.new(0.7, 0.7, 3.5), cf * CFrame.new(-leafW / 2 + 2.5 + k * (leafW - 5) / 2, by, 0), IRON_LIGHT, deco({ name = "Rivet" }))
			end
		end
		blk(leaf, Vector3.new(1.2, g.Height, 3.3), cf * CFrame.new(-side * (leafW / 2 - 0.6), 0, 0), ORANGE[1], deco({ name = "Edge" }))
		leaf.PrimaryPart = slab
		leaf:SetAttribute("Side", side)
		leaf:SetAttribute("ClosedX", closedX)
		leaf:SetAttribute("Slide", leafW + 1)
		CollectionService:AddTag(leaf, "GateLeaf")
	end
	-- warning beacons: lantern cages hanging on the towers either side of the opening
	for _, side in { -1, 1 } do
		local x = g.X + side * (half + 2.4)
		box(gm, x - 0.5, Y + g.Height + 1.9, z + front - 2.4, x + 0.5, Y + g.Height + 2.5, z + front, IRON, deco({ name = "BeaconBracket", studs = false }))
		local cf = CFrame.new(x, Y + g.Height - 1.4, z + front - 1.6)
		local o = deco({ studs = false, name = "BeaconCage" })
		blk(gm, Vector3.new(2.6, 0.5, 2.6), cf, IRON, o)
		for _, q in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
			blk(gm, Vector3.new(0.4, 2.6, 0.4), cf * CFrame.new(q[1] * 1.05, 1.5, q[2] * 1.05), IRON, o)
		end
		blk(gm, Vector3.new(3, 0.6, 3), cf * CFrame.new(0, 3, 0), IRON, o)
		local beacon = blk(gm, Vector3.new(1.7, 2.2, 1.7), cf * CFrame.new(0, 1.45, 0), RGB(90, 20, 20), { name = "Beacon", mat = Enum.Material.SmoothPlastic, studs = false, noCollide = true })
		local bl = pointLight(beacon, RGB(255, 40, 30), 24, 0) -- short reach: a blinking warning, not a red wash
		bl.Name = "BeaconLight"
		CollectionService:AddTag(beacon, "GateBeacon")
	end
	-- control panels: inside, outside, on the walk over the gate
	local function panel(pos: Vector3, facing: Vector3, label: string)
		local pm = Kit.Model("GatePanel", gm)
		local cf = CFrame.lookAt(pos, pos + facing)
		blk(pm, Vector3.new(3.8, 1, 2.6), cf * CFrame.new(0, 0.5, 0), STONE_DARK[1], { name = "Foot" })
		local body = blk(pm, Vector3.new(3, 4.4, 1.6), cf * CFrame.new(0, 3.2, 0), WOOD[3], { name = "Body" })
		blk(pm, Vector3.new(3.6, 0.6, 2.2), cf * CFrame.new(0, 5.7, 0), ORANGE[1], { name = "Cap" })
		local screen = blk(pm, Vector3.new(2.4, 1.4, 0.2), cf * CFrame.new(0, 4.3, -0.85), RGB(40, 20, 15), deco({ name = "Screen", mat = Enum.Material.Neon, studs = false }))
		signText(screen, Enum.NormalId.Front, label, ORANGE[3])
		blk(pm, Vector3.new(0.5, 1.8, 0.5), cf * CFrame.new(0, 2.7, -1.1) * CFrame.Angles(math.rad(30), 0, 0), RGB(120, 120, 128), deco({ name = "Lever", studs = false }))
		blk(pm, Vector3.new(1, 1, 1), cf * CFrame.new(0, 3.5, -1.55), RGB(220, 50, 40), deco({ name = "LeverKnob" }))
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
	panel(Vector3.new(g.X + half + 7, Y, z + WALL_T / 2 + 16), Vector3.new(0, 0, 1), "GATE")
	panel(Vector3.new(g.X - half - TW - 5, Y - 1, z - WALL_T / 2 - 4), Vector3.new(0, 0, -1), "GATE")
	panel(Vector3.new(g.X, TOP, z + 1.5), Vector3.new(0, 0, 1), "GATE")
	-- where the gate is (for the dino AI and turrets)
	local marker = blk(gm, Vector3.new(g.Width, 6, 1), CFrame.new(g.X, Y + 3, z), Color3.new(), { name = "GateMarker", transp = 1, noCollide = true, studs = false })
	marker.CanQuery = false
	marker.CanTouch = false
	CollectionService:AddTag(marker, "GateMarker")
	return spots
end

-- The yard floor ---------------------------------------------------------------------------------------

local FLOOR_COL = {
	K = KERB, P1 = RGB(204, 180, 136), P2 = RGB(184, 160, 120), P3 = RGB(222, 198, 150), -- warm sandstone plaza rings
	R1 = ROAD[1], R2 = ROAD[2], G1 = GRASS[1], G2 = GRASS[2], G3 = GRASS[3], Y1 = PAVE[1], Y2 = PAVE[2], Y3 = PAVE[3],
}

local function inRect(x: number, z: number, x0: number, x1: number, z0: number, z1: number): boolean
	return x > x0 and x < x1 and z > z0 and z < z1
end

local function floorKey(x: number, z: number): string
	local d = (Vector2.new(x, z) - PLAZA).Magnitude
	if d <= PLAZA_R then
		if d > PLAZA_R - 3 then
			return "K"
		end
		if d < 6 then
			return "P3"
		end
		return if math.floor(d / 6) % 2 == 0 then "P1" else "P2"
	end
	if math.abs(x) <= 14 and z < PLAZA.Y then -- the avenue
		if math.abs(x) > 11 then
			return "K"
		end
		return if math.floor(z / 8) % 2 == 0 then "R1" else "R2"
	end
	if math.abs(z - PLAZA.Y) <= 9 and x >= OUT.Min.X + 4 and x <= 84 then -- the market street / Hall street
		if math.abs(z - PLAZA.Y) > 6 then
			return "K"
		end
		return if math.floor(x / 8) % 2 == 0 then "R1" else "R2"
	end
	if math.abs(x) <= 10 and z > PLAZA.Y and z < 992 then -- up to the HQ
		if math.abs(x) > 7 then
			return "K"
		end
		return if math.floor(z / 8) % 2 == 0 then "R1" else "R2"
	end
	for _, p in OutpostBuilder.PLOTS do
		if p.Lawn and inRect(x, z, p.Min.X, p.Max.X, p.Min.Y, p.Max.Y) then
			return "G" .. VoxelKit.ClusterIndex(3, x, z, 40, 5)
		end
	end
	for _, l in LAWNS do
		if inRect(x, z, l[1], l[2], l[3], l[4]) then
			return "G" .. VoxelKit.ClusterIndex(3, x, z, 40, 5)
		end
	end
	return "Y" .. VoxelKit.ClusterIndex(3, x, z, 56, 9)
end

local function paveYard(folder: Instance)
	local m = Kit.Model("Yard", folder)
	local CELL = 4
	local x0, z0 = OUT.Min.X + 2, OUT.Min.Y + 2
	local ni, nj = math.floor((OUT.Max.X - OUT.Min.X - 4) / CELL), math.floor((OUT.Max.Y - OUT.Min.Y - 4) / CELL)
	local memo = {}
	for _, r in VoxelKit.Greedy(ni, nj, function(i, j)
		local idx = (j - 1) * ni + i
		local k = memo[idx]
		if not k then
			k = floorKey(x0 + (i - 0.5) * CELL, z0 + (j - 0.5) * CELL)
			memo[idx] = k
		end
		return k
	end) do
		local i, j, w, d = r[1], r[2], r[3], r[4]
		box(m, x0 + (i - 1) * CELL, Y - 2, z0 + (j - 1) * CELL, x0 + (i - 1 + w) * CELL, Y, z0 + (j - 1 + d) * CELL, FLOOR_COL[r[5]], { name = "Paving" })
	end
	-- under the gate and the apron outside it (down to the road)
	local g = Base.Gate
	box(m, g.X - g.Width / 2 - 1, Y - 2, OUT.Min.Y - WALL_T / 2 - 1, g.X + g.Width / 2 + 1, Y, OUT.Min.Y + 2, ROAD[2], { name = "Paving" })
	box(m, g.X - 16, Y - 2, OUT.Min.Y - 30, g.X + 16, Y - 0.4, OUT.Min.Y - WALL_T / 2 - 1, ROAD[1], { name = "Apron" })
	for _, s in { -1, 1 } do
		box(m, g.X + s * 16, Y - 2, OUT.Min.Y - 30, g.X + s * 13, Y - 0.2, OUT.Min.Y - WALL_T / 2 - 1, KERB, { name = "Kerb" })
	end
end

-- Time Gate (the plaza's centrepiece) ------------------------------------------------------------------

-- pixel disc on the ground (rows of 2-stud strips), radius r, between y0 and y1
local function disc(parent: Instance, c: Vector3, r: number, y0: number, y1: number, cols: { Color3 }, name: string)
	local step = 2
	local z = -r
	local k = 0
	while z < r - 0.01 do
		local zc = z + step / 2
		local half = math.floor(math.sqrt(math.max(0, r * r - zc * zc)) / 2 + 0.5) * 2
		if half > 0 then
			box(parent, c.X - half, y0, c.Z + z, c.X + half, y1, c.Z + z + step, cols[k % #cols + 1], { name = name })
		end
		z += step
		k += 1
	end
end

local function timeGate(parent: Instance, c: Vector3)
	local m = Kit.Model("TimeGate", parent)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- v144: the opening cutscene copies it on the client
	disc(m, c, 22, Y, Y + 1.2, { STONE_DARK[1] }, "Dais")
	disc(m, c, 15, Y + 1.2, Y + 2.4, { STONE[1], STONE[4] }, "Dais")
	local top = Y + 2.4
	local rc = Vector3.new(c.X, top + 14, c.Z) -- ring centre; the ring stands across the plaza (faces north/south)
	local R, CELL = 12.5, 2
	-- the ring: 2-stud pixels in the x/y plane between R-2 and R+1.6, merged per row
	for row = -8, 7 do
		local yc = (row + 0.5) * CELL
		local runs, start = {}, nil
		for col = -8, 8 do
			local xc = (col + 0.5) * CELL
			local d = math.sqrt(xc * xc + yc * yc)
			local on = d >= R - 2 and d <= R + 1.6
			-- broken: a chunk missing at the upper right
			if xc > 4 and xc < 9 and yc > 6 and yc < 11 then
				on = false
			end
			if on and not start then
				start = col
			elseif not on and start then
				table.insert(runs, { start, col - 1 })
				start = nil
			end
		end
		if start then
			table.insert(runs, { start, 8 })
		end
		for _, rn in runs do
			local x0, x1 = rn[1] * CELL, (rn[2] + 1) * CELL
			local col = if row % 4 == 0 then ORANGE[1] elseif row % 2 == 0 then STONE[4] else STONE[2]
			box(m, rc.X + x0, rc.Y + row * CELL, rc.Z - 2, rc.X + x1, rc.Y + (row + 1) * CELL, rc.Z + 2, col, { name = "RingSegment" })
		end
	end
	-- the missing chunk lies broken on the dais
	blk(m, Vector3.new(4, 2, 4), CFrame.new(c.X + 9, top + 1, c.Z + 5) * CFrame.Angles(0, 0.5, 0.3), STONE[2], { name = "RingSegment" })
	blk(m, Vector3.new(2, 2, 3), CFrame.new(c.X + 12, top + 1, c.Z - 3) * CFrame.Angles(0.2, 1.1, 0), ORANGE[1], { name = "RingSegment" })
	-- the core: a flickering pixel disc (every strip flickers on its own: WorldFXController)
	local coreParts = {}
	for row = -5, 4 do
		local yc = (row + 0.5) * CELL
		local half = math.floor(math.sqrt(math.max(0, (R - 2) ^ 2 - yc * yc)) / 2 + 0.5) * 2
		if half > 0 then
			local p = box(m, rc.X - half, rc.Y + row * CELL, rc.Z - 0.2, rc.X + half, rc.Y + (row + 1) * CELL, rc.Z + 0.2, RGB(120, 200, 255), { name = "Core", mat = Enum.Material.Neon, transp = 0.4, noCollide = true, studs = false })
			p.CanQuery = false
			p.CastShadow = false
			CollectionService:AddTag(p, "TimeGateCore")
			table.insert(coreParts, p)
		end
	end
	local mid = coreParts[math.ceil(#coreParts / 2)]
	if mid then
		pointLight(mid, RGB(140, 200, 255), 36, 2)
		for _, side in { -1, 1 } do
			local att = Instance.new("Attachment")
			att.Position = Vector3.new(side * 6, 0, 0)
			att.Parent = mid
			local sparks = Instance.new("ParticleEmitter")
			sparks.Name = "Sparks"
			sparks.Texture = VfxTextures.Spark
			sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
			sparks.Color = ColorSequence.new(RGB(150, 220, 255), RGB(255, 160, 60))
			sparks.LightEmission = 1
			sparks.Brightness = 3
			sparks.LightInfluence = 0
			sparks.Size = NumberSequence.new(0.6, 0)
			sparks.Speed = NumberRange.new(10, 25)
			sparks.SpreadAngle = Vector2.new(80, 80)
			sparks.Lifetime = NumberRange.new(0.3, 0.7)
			sparks.Acceleration = Vector3.new(0, -40, 0)
			sparks.Rate = 20
			sparks.Parent = att
		end
		m.PrimaryPart = mid
	end
	-- two pylons with glowing conduits and lantern tops
	for _, side in { -1, 1 } do
		local x = c.X + side * 17.5
		local F = CFrame.new(x, Y + 1.2, c.Z) -- on the lower dais ring
		keep(m, F, 2.4, 2.4, 0, 25, false)
		fbox(m, F, -3, 25, -3, 3, 26.4, 3, ORANGE[1], { name = "PylonCap" })
		fbox(m, F, -side * 2.4 - side * 0.3, 4, -0.6, -side * 2.4, 23, 0.6, GLOW, deco({ name = "Conduit", mat = Enum.Material.Neon, studs = false }))
		for _, fz in { -1, 1 } do -- conduits down the north and south faces too, and an orange band
			fbox(m, F, -0.5, 4, fz * 2.4, 0.5, 23, fz * 2.7, GLOW, deco({ name = "Conduit", mat = Enum.Material.Neon, studs = false }))
		end
		fbox(m, F, -2.9, 11, -2.9, 2.9, 12.6, 2.9, ORANGE[1], { name = "PylonBand" })
		lantern(m, F * CFrame.new(0, 26.4, 0), 1.4, GLOW)
		-- cable to the ring
		blk(m, Vector3.new(0.5, 0.5, 4), CFrame.lookAt(Vector3.new(x - side * 2.6, top + 18, c.Z), Vector3.new(c.X + side * (R + 1.6), rc.Y + 2, c.Z)) * CFrame.new(0, 0, -2), IRON, deco({ name = "Cable", studs = false }))
	end
end

-- Command HQ ------------------------------------------------------------------------------------------

local function commandHQ(parent: Instance, terminals: Instance): Vector3
	local m = Kit.Model("CommandHQ", parent)
	local F = CFrame.new(0, Y, 1018) -- -z = north, toward the plaza
	local W, D, T = 120, 56, 1.6
	local hw, hd = W / 2, D / 2
	local H1, SLAB, H2 = 15, 1.2, 13 -- ground storey, slab, upper storey
	local y2 = H1 + SLAB -- upper floor level
	local yTop = y2 + H2
	local wallCols = { STONE[1], STONE[3] }
	local trim = WOOD[3]
	-- floors
	for i = 0, 13 do
		fbox(m, F, -hw, -1.4, -hd + i * 4, hw, 0.6, -hd + (i + 1) * 4, WOOD[i % 2 + 1], { name = "Floor" })
	end
	fbox(m, F, -hw, H1, -hd - 8, hw, y2, hd, STONE_LIGHT, { name = "Slab" })
	for i = 0, 12 do
		fbox(m, F, -hw + T, y2, -hd + T + i * (D - 2 * T) / 13, hw - T, y2 + 0.4, -hd + T + (i + 1) * (D - 2 * T) / 13, WOOD[i % 2 + 1], { name = "Floor" })
	end
	local y2f = y2 + 0.4
	-- plinth
	local P = 0.6
	fbox(m, F, -hw - P, 0, hd - T + 0.4, hw + P, 1.8, hd + P, STONE_DARK[1], { name = "Plinth" })
	fbox(m, F, -hw - P, 0, -hd - P, -hw + T - 0.4, 1.8, hd + P, STONE_DARK[1], { name = "Plinth" })
	fbox(m, F, hw - T + 0.4, 0, -hd - P, hw + P, 1.8, hd + P, STONE_DARK[1], { name = "Plinth" })
	fbox(m, F, -hw - P, 0, -hd - P, -8, 1.8, -hd + T - 0.4, STONE_DARK[1], { name = "Plinth" })
	fbox(m, F, 8, 0, -hd - P, hw + P, 1.8, -hd + T - 0.4, STONE_DARK[1], { name = "Plinth" })
	-- walls of both storeys (door 16 x 11 below, 10 x 9 above)
	local function storey(y0: number, y1: number, dw: number, dh: number)
		courses(m, F, -hw, hw, hd - T, hd, y0, y1, wallCols, 3.2)
		courses(m, F, -hw, -hw + T, -hd + T, hd - T, y0, y1, wallCols, 3.2)
		courses(m, F, hw - T, hw, -hd + T, hd - T, y0, y1, wallCols, 3.2)
		courses(m, F, -hw, -dw / 2, -hd, -hd + T, y0, y1, wallCols, 3.2)
		courses(m, F, dw / 2, hw, -hd, -hd + T, y0, y1, wallCols, 3.2)
		courses(m, F, -dw / 2, dw / 2, -hd, -hd + T, y0 + dh, y1, wallCols, 3.2)
		for _, sx in { -1, 1 } do
			fbox(m, F, sx * dw / 2 - 0.8, y0, -hd - 0.7, sx * dw / 2 + 0.8, y0 + dh + 0.8, -hd + T + 0.3, trim, { name = "DoorJamb" })
		end
		fbox(m, F, -dw / 2 - 0.8, y0 + dh, -hd - 0.7, dw / 2 + 0.8, y0 + dh + 1.6, -hd + T + 0.3, trim, { name = "DoorLintel" })
	end
	storey(0, H1, 16, 10)
	storey(y2, yTop, 10, 9)
	-- porch posts under the balcony
	for _, x in { -58, -44, -30, -16, 16, 30, 44, 58 } do
		fbox(m, F, x - 0.9, 0, -hd - 7.9, x + 0.9, H1, -hd - 6.1, WOOD[3], { name = "PorchPost" })
		fbox(m, F, x - 1.3, 0, -hd - 8.3, x + 1.3, 1, -hd - 5.7, STONE_DARK[1], { name = "PostFoot" })
	end
	-- timber band between the storeys + eave band
	local E = 0.5
	fbox(m, F, -hw - E, H1 - 0.6, hd - T, hw + E, H1 + 0.6, hd + E, trim, { name = "Band" })
	fbox(m, F, -hw - E, H1 - 0.6, -hd + T, -hw + T, H1 + 0.6, hd - T, trim, { name = "Band" })
	fbox(m, F, hw - T, H1 - 0.6, -hd + T, hw + E, H1 + 0.6, hd - T, trim, { name = "Band" })
	fbox(m, F, -hw - E, yTop, -hd - E, hw + E, yTop + 1.2, -hd + T, ORANGE[2], { name = "Eave" })
	fbox(m, F, -hw - E, yTop, hd - T, hw + E, yTop + 1.2, hd + E, ORANGE[2], { name = "Eave" })
	fbox(m, F, -hw - E, yTop, -hd + T, -hw + T, yTop + 1.2, hd - T, ORANGE[2], { name = "Eave" })
	fbox(m, F, hw - T, yTop, -hd + T, hw + E, yTop + 1.2, hd - T, ORANGE[2], { name = "Eave" })
	-- corner pillars and two pilasters on the front
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			fbox(m, F, sx * hw - 1.6, 0, sz * hd - 1.6, sx * hw + 1.6, yTop + 0.6, sz * hd + 1.6, STONE_DARK[1], { name = "Corner" })
		end
		fbox(m, F, sx * 30 - 1.2, 0, -hd - 1, sx * 30 + 1.2, yTop, -hd + 0.4, STONE_DARK[1], { name = "Pilaster" })
	end
	steppedRoof(m, F, W + 4, D + 4, yTop + 1.2, 3, 1.6, ORANGE, 20)
	-- windows (front on both storeys, sides, upper back)
	for _, x in { -48, -40, -20, 20, 40, 48 } do
		if math.abs(math.abs(x) - 30) > 3 then
			window(m, F * CFrame.new(x, 7.6, -hd), 4.4, 4.6, trim)
			window(m, F * CFrame.new(x, y2 + 6.6, -hd), 4.4, 4.6, trim)
		end
	end
	for _, z in { -12, 12 } do
		for _, y in { 7.6, y2 + 6.6 } do
			window(m, F * CFrame.new(-hw, y, z) * CFrame.Angles(0, math.pi / 2, 0), 4.4, 4.6, trim)
			window(m, F * CFrame.new(hw, y, z) * CFrame.Angles(0, -math.pi / 2, 0), 4.4, 4.6, trim)
		end
	end
	for x = -48, 48, 16 do
		window(m, F * CFrame.new(x, y2 + 6.6, hd) * CFrame.Angles(0, math.pi, 0), 4.4, 4.6, trim)
	end
	-- balcony: rail posts + top rail, the upper sign on its front
	for i = 0, 20 do
		local x = -hw + 1 + i * (W - 2) / 20
		fbox(m, F, x - 0.4, y2, -hd - 8, x + 0.4, y2 + 3.4, -hd - 7.2, WOOD[2], { name = "RailPost" })
	end
	fbox(m, F, -hw, y2 + 3.4, -hd - 8.2, hw, y2 + 4.2, -hd - 7, WOOD[1], { name = "Rail" })
	fbox(m, F, -hw, H1 - 0.2, -hd - 8.3, hw, y2, -hd - 7.6, ORANGE[1], { name = "SlabTrim" })
	board(m, F, 0, y2 + 2.1, -hd - 9, 46, 3, "MAP · JOURNAL · CLASSES · GENE LAB", WOOD[3], ORANGE[1])
	board(m, F, 0, 13.3, -hd - 1, 30, 2, "STORE · CONTRACTS · CODES", WOOD[3], ORANGE[1])
	-- the big roof sign
	for _, sx in { -1, 1 } do
		fbox(m, F, sx * 17 - 0.6, yTop + 1.2, -hd - 1.4, sx * 17 + 0.6, yTop + 9, -hd - 0.2, IRON, { name = "SignPost", studs = false })
	end
	board(m, F, 0, yTop + 6.4, -hd - 2.2, 36, 6, "COMMAND HQ", ORANGE[1], WOOD[3], CREAM)
	-- stairs up to both ends of the balcony
	for _, sx in { -1, 1 } do
		local foot = F:PointToWorldSpace(Vector3.new(sx * (hw + 16 * 1.6), 0, -hd - 4))
		stairs(m, foot, F:VectorToWorldSpace(Vector3.new(-sx, 0, 0)), 8, 16, 1, 1.6, { STONE[1], STONE[3] })
		fbox(m, F, sx * (hw + 16 * 1.6) - 0.5, 0, -hd - 8.6, sx * hw, 1, -hd - 8, STONE_DARK[1], { name = "StairKerb" })
	end
	-- clock tower on the roof (the HQ turret stands on its deck)
	local TF = F * CFrame.new(0, yTop + 2, 0) -- clear of the roof's underside (no shared faces)
	keep(m, TF, 9, 9, 0, 28, false)
	local deckY = battlements(m, TF, 9, 9, 28)
	for i = 1, 3 do
		slit(m, TF * CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(0, 19, -9), 3)
	end
	-- the clock face (north)
	local C = TF * CFrame.new(0, 19, -9)
	local o = deco({ name = "Clock", studs = false })
	for row = -6, 5 do
		local yc = (row + 0.5) * 1.2
		local runs, start = {}, nil
		for col = -6, 5 do
			local xc = (col + 0.5) * 1.2
			local d = math.sqrt(xc * xc + yc * yc)
			local on = d >= 4.6 and d <= 6.2
			if on and not start then
				start = col
			elseif not on and start then
				table.insert(runs, { start, col - 1 })
				start = nil
			end
		end
		if start then
			table.insert(runs, { start, 5 })
		end
		for _, rn in runs do
			fbox(m, C, rn[1] * 1.2, row * 1.2, -0.6, (rn[2] + 1) * 1.2, (row + 1) * 1.2, 0.2, GOLD, o)
		end
		local half = math.floor(math.sqrt(math.max(0, 4.6 ^ 2 - yc * yc)) / 1.2) * 1.2
		if half > 0 then
			fbox(m, C, -half, row * 1.2, -0.4, half, (row + 1) * 1.2, 0.2, CREAM, o)
		end
	end
	blk(m, Vector3.new(0.6, 3.8, 0.3), C * CFrame.new(0, 1.7, -0.6), DARK, o)
	blk(m, Vector3.new(0.7, 2.8, 0.3), C * CFrame.Angles(0, 0, math.rad(-60)) * CFrame.new(0, 1.2, -0.65), DARK, o)
	blk(m, Vector3.new(1, 1, 0.4), C * CFrame.new(0, 0, -0.75), GOLD, o)
	for i = 0, 3 do
		blk(m, Vector3.new(0.7, 0.7, 0.3), C * CFrame.Angles(0, 0, i * math.pi / 2) * CFrame.new(0, 3.7, -0.55), DARK, o)
	end
	pennant(m, TF:PointToWorldSpace(Vector3.new(-9.6, deckY, -9.6)), 12, ORANGE[1], -1)
	-- flagpoles at the path
	for _, sx in { -1, 1 } do
		local base = F:PointToWorldSpace(Vector3.new(sx * 14, 0, -hd - 16))
		box(m, base.X - 1.4, Y, base.Z - 1.4, base.X + 1.4, Y + 1.4, base.Z + 1.4, STONE_DARK[1], { name = "FlagBase" })
		box(m, base.X - 0.45, Y + 1.4, base.Z - 0.45, base.X + 0.45, Y + 30, base.Z + 0.45, IRON, { name = "FlagPole", studs = false })
		box(m, base.X - 0.7, Y + 30, base.Z - 0.7, base.X + 0.7, Y + 31.2, base.Z + 0.7, GOLD, deco({ name = "Finial" }))
		for k = 0, 2 do
			local x0 = base.X + sx * (0.45 + k * 2.2)
			local wave = if k % 2 == 0 then 0 else 0.35
			box(m, x0, Y + 24, base.Z - 0.15 + wave, x0 + sx * 2.2, Y + 28.6, base.Z + 0.15 + wave, if sx < 0 then ORANGE[1] else TEAL, deco({ name = "Flag", studs = false }))
		end
		box(m, base.X + sx * 2.6, Y + 25.4, base.Z - 0.3, base.X + sx * 4.6, Y + 27.4, base.Z + 0.3, CREAM, deco({ name = "FlagEmblem", studs = false }))
	end
	-- ground floor: store (west wall), contracts (east wall), codes radio (back wall), the leaderboard wall
	standAt(terminals, F, "Store", "SUPPLY STORE", -hw + T, 0.6, 0, Vector3.new(1, 0, 0))
	standAt(terminals, F, "Quests", "CONTRACTS", hw - T, 0.6, 0, Vector3.new(-1, 0, 0))
	standAt(terminals, F, "Codes", "RADIO · CODES", -34, 0.6, hd - T, Vector3.new(0, 0, -1))
	local mess = Kit.Model("MessHall", m)
	local boardCf = F * CFrame.new(18, 8.4, hd - T - 0.3)
	local lb = blk(mess, Vector3.new(40, 10, 0.6), boardCf, DARK, { name = "LeaderboardWall", studs = false, mat = Enum.Material.SmoothPlastic })
	lb:SetAttribute("Leaderboard", true)
	lb:SetAttribute("BoardFace", "Front")
	for _, s in { -1, 1 } do
		blk(mess, Vector3.new(42.4, 1.2, 1), boardCf * CFrame.new(0, s * 5.6, 0), WOOD[2], deco({ name = "BoardFrame" }))
		blk(mess, Vector3.new(1.2, 10, 1), boardCf * CFrame.new(s * 20.6, 0, 0), WOOD[2], deco({ name = "BoardFrame" }))
	end
	-- mess tables + benches
	for _, tx in { -28, -14, 16, 30 } do
		for _, tz in { -14, 4 } do
			local c = F * CFrame.new(tx, 0.6, tz)
			blk(m, Vector3.new(9, 0.6, 3.4), c * CFrame.new(0, 3, 0), WOOD_LIGHT, { name = "Table" })
			for _, lx in { -3.5, 3.5 } do
				blk(m, Vector3.new(0.8, 2.7, 2.6), c * CFrame.new(lx, 1.35, 0), WOOD[3], { name = "TableLeg" })
			end
			for _, sz in { -1, 1 } do
				blk(m, Vector3.new(8, 0.5, 1.3), c * CFrame.new(0, 1.8, sz * 2.7), WOOD[1], { name = "Bench" })
				blk(m, Vector3.new(7, 1.55, 0.6), c * CFrame.new(0, 0.78, sz * 2.7), WOOD[3], deco({ name = "BenchLeg" }))
			end
		end
	end
	-- a teal runner from the door, crates by the walls
	fbox(m, F, -4, 0.6, -hd + T, 4, 0.7, -2, TEAL, deco({ name = "Runner", studs = false }))
	local rng = Random.new(130)
	for _, p in { Vector3.new(-50, 0, -20), Vector3.new(-46, 0, -21), Vector3.new(50, 0, 20), Vector3.new(-50, 0, 21) } do
		crate(m, F * CFrame.new(p.X, 0.6, p.Z) * CFrame.Angles(0, rng:NextNumber(-0.3, 0.3), 0), rng:NextNumber(2.6, 3.4))
	end
	-- upper floor: map (west), journal + skills (back wall), gene lab (east)
	standAt(terminals, F, "Map", "EXPEDITION MAP", -hw + T, y2f, 0, Vector3.new(1, 0, 0))
	standAt(terminals, F, "Journal", "DINO JOURNAL", -18, y2f, hd - T, Vector3.new(0, 0, -1))
	standAt(terminals, F, "Skills", "CLASSES · SKILL TREE", 18, y2f, hd - T, Vector3.new(0, 0, -1))
	standAt(terminals, F, "GeneLab", "GENE LAB", hw - T, y2f, 0, Vector3.new(-1, 0, 0))
	standAt(terminals, F, "Rebirth", "TIME MACHINE", 40, y2f, hd - T, Vector3.new(0, 0, -1)) -- v140: rebirths
	for _, bx in { -30, 30 } do
		local c = F * CFrame.new(bx, y2f, -12)
		blk(m, Vector3.new(10, 0.5, 3), c * CFrame.new(0, 2.2, 0), CREAM, { name = "LabBench" })
		blk(m, Vector3.new(9.4, 1.95, 2.6), c * CFrame.new(0, 0.98, 0), IRON, { name = "LabBenchBase" })
		for k = -1, 1 do
			blk(m, Vector3.new(2.2, 1.4, 0.3), c * CFrame.new(k * 3, 3.2, 0.6), DARK, deco({ name = "Monitor", studs = false }))
			blk(m, Vector3.new(1.9, 1.1, 0.1), c * CFrame.new(k * 3, 3.2, 0.42), if k == 0 then RGB(90, 255, 160) else RGB(90, 200, 255), deco({ name = "MonitorScreen", mat = Enum.Material.Neon, studs = false }))
		end
	end
	fbox(m, F, -4, y2f, -hd + T, 4, y2f + 0.1, -10, TEAL, deco({ name = "Runner", studs = false }))
	-- hanging lanterns on both floors
	for _, x in { -36, 0, 36 } do
		hangLantern(m, F:PointToWorldSpace(Vector3.new(x, H1, 2)), 1.2, 1.1, WARM, 36, 1.8)
		hangLantern(m, F:PointToWorldSpace(Vector3.new(x, yTop + 1.2, 2)), 1.2, 1.1, WARM, 36, 1.8)
	end
	return TF:PointToWorldSpace(Vector3.new(0, deckY, 0))
end

-- Armory + Garage -------------------------------------------------------------------------------------

local function armory(parent: Instance, terminals: Instance)
	local F = CFrame.lookAt(Vector3.new(-70, Y, 846), Vector3.new(0, Y, 846)) -- door faces the avenue (+X)
	local m, fy = house(parent, "Armory", F, {
		W = 48, D = 40, H = 16, Wall = { STONE[4], STONE[2] }, Trim = WOOD[3], Roof = RED_ROOF,
		DoorW = 12, DoorH = 10, Sign = "ARMORY", SignBoard = RED_ROOF[2], FrontWindows = true,
		Lights = { Vector2.new(-12, 2), Vector2.new(12, 2) },
	})
	local hd = 20
	-- (v157 RebuildArmory: stands that are already there keep their place and their baked items)
	if not terminals:FindFirstChild("ArmoryStand") then
		standAt(terminals, F, "Armory", "ARMORY · WEAPONS", -11, fy, hd - 1.6, Vector3.new(0, 0, -1))
	end
	if not terminals:FindFirstChild("GearStand") then
		standAt(terminals, F, "Gear", "GEAR · SUPPLIES", 11, fy, hd - 1.6, Vector3.new(0, 0, -1))
	end
	-- gun lockers along both side walls
	for _, sx in { -1, 1 } do
		for i = 0, 2 do
			local c = F * CFrame.new(sx * (24 - 1.6 - 1.2), fy, -10 + i * 7) * CFrame.Angles(0, sx * math.pi / 2, 0)
			blk(m, Vector3.new(5.6, 7, 2.2), c * CFrame.new(0, 3.5, 0), IRON, { name = "GunLocker" })
			blk(m, Vector3.new(4.6, 5, 0.2), c * CFrame.new(0, 3.8, -1.12), DARK, deco({ name = "LockerGrille", studs = false }))
			blk(m, Vector3.new(2.4, 0.6, 0.2), c * CFrame.new(0, 6.4, -1.14), ORANGE[1], deco({ name = "LockerTag", studs = false }))
		end
	end
	-- the Amber Cannon on a plinth under glass
	local plinth = blk(m, Vector3.new(7, 2.4, 4), F * CFrame.new(0, fy + 1.2, 2), STONE_DARK[1], { name = "DisplayPlinth" })
	blk(m, Vector3.new(7.4, 0.4, 4.4), plinth.CFrame * CFrame.new(0, 1.3, 0), GOLD, deco({ name = "DisplayTrim" }))
	blk(m, Vector3.new(6.6, 2.4, 3.6), plinth.CFrame * CFrame.new(0, 2.7, 0), RGB(190, 220, 236), deco({ name = "DisplayGlass", mat = Enum.Material.Glass, transp = 0.75, studs = false }))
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
		cannon:PivotTo(plinth.CFrame * CFrame.new(0, 2.6, 0) * CFrame.Angles(0, math.pi / 2, 0))
		cannon.Parent = m
	end
	-- ammo crates + barrels outside by the door
	local yard = Kit.Model("ArmoryYard", parent)
	local rng = Random.new(31)
	for _, p in { Vector3.new(-12, 0, -23), Vector3.new(-15, 0, -23.5), Vector3.new(14, 0, -23) } do
		crate(yard, F * CFrame.new(p.X, 0, p.Z) * CFrame.Angles(0, rng:NextNumber(-0.4, 0.4), 0), rng:NextNumber(2.4, 3.2), RGB(96, 110, 70))
	end
	barrel(yard, F * CFrame.new(17, 0, -23), RED_ROOF[1])
end

local function garage(parent: Instance, terminals: Instance)
	local F = CFrame.lookAt(Vector3.new(72, Y, 846), Vector3.new(0, Y, 846)) -- door faces the avenue (-X)
	local m, fy = house(parent, "Garage", F, {
		W = 56, D = 44, H = 20, Wall = { RGB(214, 196, 156), RGB(198, 180, 142) }, Trim = WOOD[3], Roof = TEAL_ROOF,
		DoorW = 20, DoorH = 13, Sign = "GARAGE", SignBoard = TEAL_ROOF[2],
		Lights = { Vector2.new(-14, 0), Vector2.new(14, 0) },
	})
	local hd = 22
	standAt(terminals, F, "Garage", "MOTOR POOL", 0, fy, hd - 1.6, Vector3.new(0, 0, -1))
	local VehicleBuilder = require(ReplicatedStorage.Shared.Modules.VehicleBuilder)
	for i, bx in { -16, 16 } do
		local c = F * CFrame.new(bx, fy, -2)
		blk(m, Vector3.new(12, 0.5, 12), c * CFrame.new(0, 0.25, 0), IRON, { name = "Turntable" })
		blk(m, Vector3.new(10, 0.3, 10), c * CFrame.new(0, 0.65, 0), IRON_LIGHT, { name = "Turntable" })
		for _, s in { -1, 1 } do
			blk(m, Vector3.new(1.4, 9, 1.4), c * CFrame.new(s * 7.5, 4.5, 6), RGB(240, 190, 50), { name = "LiftPost" })
		end
		blk(m, Vector3.new(16.4, 1, 1.4), c * CFrame.new(0, 9.5, 6), RGB(240, 190, 50), { name = "LiftBeam" })
		local ok, show = pcall(VehicleBuilder.Build, if i == 1 then "MudRunner" else "RangerJeep", if i == 1 then "Safety" else "Olive", "Chronos")
		if ok and show then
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
			show:PivotTo(c * CFrame.new(0, 0.8 + ground, 0) * CFrame.Angles(0, math.rad(if i == 1 then 30 else -30), 0))
			show.Name = "Display" .. show.Name
			show.Parent = m
		end
	end
	-- tool chests and a tyre stack
	for _, sx in { -1, 1 } do
		local c = F * CFrame.new(sx * (28 - 1.6 - 2), fy, 8) * CFrame.Angles(0, sx * math.pi / 2, 0)
		blk(m, Vector3.new(5, 4, 3), c * CFrame.new(0, 2, 0), RGB(200, 50, 40), { name = "ToolChest" })
		for d = 0, 2 do
			blk(m, Vector3.new(4.4, 0.25, 0.2), c * CFrame.new(0, 1 + d * 1.1, -1.55), IRON_LIGHT, deco({ name = "Drawer", studs = false }))
		end
	end
	for k = 0, 3 do
		local c = F * CFrame.new(-22, fy + k * 1.1, -16) * CFrame.Angles(0, k * 0.3, 0)
		blk(m, Vector3.new(3.4, 1.1, 3.4), c * CFrame.new(0, 0.55, 0), DARK, { name = "Tyre" })
		blk(m, Vector3.new(1.6, 1.15, 1.6), c * CFrame.new(0, 0.55, 0), IRON_LIGHT, deco({ name = "Hub" }))
	end
	-- oil barrels outside
	local yard = Kit.Model("GarageYard", parent)
	for k, p in { Vector3.new(-14, 0, -25), Vector3.new(-17, 0, -25), Vector3.new(15, 0, -25) } do
		barrel(yard, F * CFrame.new(p.X, 0, p.Z), if k == 2 then TEAL_ROOF[1] else RGB(200, 70, 50))
	end
end

-- Market stalls ---------------------------------------------------------------------------------------

-- the shared stall: plank deck, four posts, a striped stepped awning with a zigzag valance, a sign
local function stall(m: Instance, F: CFrame, w: number, d: number, stripes: { Color3 }, sign: string, signBoard: Color3)
	local hw, hd = w / 2, d / 2
	for i = 0, 4 do
		fbox(m, F, -hw, 0, -hd + i * d / 5, hw, 0.8, -hd + (i + 1) * d / 5, WOOD[i % 2 + 1], { name = "Deck" })
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			fbox(m, F, sx * (hw - 1) - 0.6, 0.8, sz * (hd - 1) - 0.6, sx * (hw - 1) + 0.6, 14, sz * (hd - 1) + 0.6, WOOD[3], { name = "Post" })
		end
	end
	local function layer(y: number, ww: number, dd: number)
		local n = math.floor(ww / 2.8)
		for i = 0, n - 1 do
			local x0 = -ww / 2 + i * ww / n
			fbox(m, F, x0, y, -dd / 2, x0 + ww / n, y + 0.8, dd / 2, stripes[i % #stripes + 1], { name = "Awning" })
		end
	end
	layer(14, w + 2, d + 2)
	layer(14.8, w - 4, d - 4)
	fbox(m, F, -(w - 10) / 2, 15.6, -(d - 10) / 2, (w - 10) / 2, 16.4, (d - 10) / 2, stripes[1], { name = "Awning" })
	-- zigzag valance on the front edge
	local n = math.floor((w + 2) / 2.8)
	for i = 0, n - 1 do
		local x0 = -(w + 2) / 2 + i * (w + 2) / n
		local drop = if i % 2 == 0 then 1.6 else 1
		fbox(m, F, x0, 14 - drop, -hd - 1, x0 + (w + 2) / n, 14, -hd - 0.7, stripes[i % #stripes + 1], deco({ name = "Valance", studs = false }))
	end
	board(m, F, 0, 17.4, -hd - 2.2, math.min(16, w - 6), 2.6, sign, signBoard, WOOD[3])
	for _, sx in { -1, 1 } do
		hangLantern(m, F:PointToWorldSpace(Vector3.new(sx * (hw - 4), 14, -hd + 2)), 0.6, 0.8, WARM, if sx < 0 then 22 else nil)
	end
end

-- frame: where the stall sits and which way its open front faces (its local -Z)
local function traderStall(parent: Instance, terminals: Instance, frame: CFrame)
	for _, old in { parent:FindFirstChild("SalvageTrader"), terminals:FindFirstChild("TraderStand") } do
		if old then
			old:Destroy()
		end
	end
	local m = Kit.Model("SalvageTrader", parent)
	stall(m, frame, 26, 18, { ORANGE[1], CREAM }, "SALVAGE TRADER", ORANGE[2])
	local Stands = require(script.Parent.Stands)
	local stand = Stands.Build(terminals, "Trader", frame:PointToWorldSpace(Vector3.new(0, 0.8, 3.6)), frame:VectorToWorldSpace(Vector3.new(0, 0, -1)), "SELL AMBER · FOSSILS")
	if stand then
		stand.Name = "TraderStand"
	end
	local rng = Random.new(5)
	for k = 1, 5 do
		local side = if k % 2 == 0 then -1 else 1
		crate(m, frame * CFrame.new(side * rng:NextNumber(9.6, 11), 0.8, rng:NextNumber(-1, 7)) * CFrame.Angles(0, rng:NextNumber(-0.3, 0.3), 0), rng:NextNumber(2.4, 3.4))
	end
end
OutpostBuilder.TraderStall = traderStall

local function craftingStall(parent: Instance, terminals: Instance, frame: CFrame)
	for _, old in { parent:FindFirstChild("CraftingStation"), terminals:FindFirstChild("CraftingStand") } do
		if old then
			old:Destroy()
		end
	end
	local m = Kit.Model("CraftingStation", parent)
	stall(m, frame, 24, 18, { INDIGO[1], CREAM }, "CRAFTING STATION", INDIGO[2])
	local Stands = require(script.Parent.Stands)
	local stand = Stands.Build(terminals, "Crafting", frame:PointToWorldSpace(Vector3.new(0, 0.8, 3.6)), frame:VectorToWorldSpace(Vector3.new(0, 0, -1)), "CRAFTING · ARMOUR · KITS")
	stand.Name = "CraftingStand"
	-- fern pots at the corners and fossil bones leaning on the deck
	local rng = Random.new(19)
	for _, p in { Vector2.new(-9.6, -6), Vector2.new(9.6, -6) } do
		local c = frame * CFrame.new(p.X, 0.8, p.Y)
		blk(m, Vector3.new(2, 1.6, 2), c * CFrame.new(0, 0.8, 0), RGB(176, 96, 56), { name = "Pot" })
		for k = 0, 4 do
			local a = k / 5 * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
			blk(m, Vector3.new(0.6, 0.4, 2.4), c * CFrame.Angles(0, a, 0) * CFrame.new(0, 2, -1) * CFrame.Angles(math.rad(-30), 0, 0), GRASS[rng:NextInteger(1, 3)], deco({ name = "Frond", studs = false }))
		end
	end
	for k = 0, 2 do
		blk(m, Vector3.new(0.6, 3.6, 0.6), frame * CFrame.new(12.6, 2, -4 + k * 4) * CFrame.Angles(0, 0, 0.35), RGB(232, 222, 196), deco({ name = "FossilBone" }))
	end
end
OutpostBuilder.CraftingStall = craftingStall

-- where the two stalls stand, on either side of the market street, both facing the plaza (+X)
OutpostBuilder.TRADER_SPOT = CFrame.lookAt(Vector3.new(-62, Y, 903), Vector3.new(0, Y, 903))
OutpostBuilder.CRAFTING_SPOT = CFrame.lookAt(Vector3.new(-62, Y, 947), Vector3.new(0, Y, 947))

-- Dressing --------------------------------------------------------------------------------------------

local function dressing(folder: Instance, walls: Instance, rng: Random)
	local d = Kit.Model("Dressing", folder)
	-- avenue lamps (two lit), planters on the lawns
	for _, z in { 834, 856, 878 } do
		for _, sx in { -1, 1 } do
			lampPost(d, sx * 19, z, 9, if z == 856 then 34 else nil)
		end
	end
	for _, z in { 845, 867 } do
		for _, sx in { -1, 1 } do
			planter(d, sx * 27, z, 8, 5, rng)
		end
	end
	-- plaza: lamps on the diagonals, benches facing the Time Gate, planters by the spawn pad
	for i = 0, 3 do
		local a = math.rad(45 + i * 90)
		lampPost(d, PLAZA.X + math.cos(a) * 36, PLAZA.Y + math.sin(a) * 36, 10, if i % 2 == 0 then 36 else nil)
	end
	for _, p in { Vector2.new(-26, 942), Vector2.new(26, 942), Vector2.new(-18.4, 960.4), Vector2.new(18.4, 960.4) } do
		local at = Vector3.new(p.X, Y, p.Y)
		bench(d, CFrame.lookAt(at, Vector3.new(TIME_GATE.X, Y, TIME_GATE.Z)))
	end
	for _, sx in { -1, 1 } do
		planter(d, sx * 14, 893, 5, 5, rng)
	end
	-- market street: lamps + barrels, a gateway sign over its plaza end
	for _, x in { -84, -116, -148 } do
		for _, sz in { -1, 1 } do
			lampPost(d, x, PLAZA.Y + sz * 11, 9, if x == -116 and sz < 0 then 30 else nil)
		end
	end
	local MF = CFrame.lookAt(Vector3.new(-46, Y, PLAZA.Y), Vector3.new(0, Y, PLAZA.Y))
	for _, s in { -1, 1 } do
		fbox(d, MF, s * 11 - 1.2, 0, -1.2, s * 11 + 1.2, 16, 1.2, WOOD[3], { name = "ArchPost" })
		lantern(d, MF * CFrame.new(s * 11, 16, 0), 1.2, WARM)
	end
	fbox(d, MF, -12.4, 12.4, -0.8, 12.4, 13.6, 0.8, WOOD[2], { name = "ArchBeam" })
	board(d, MF, 0, 10.4, -1, 14, 3, "MARKET", ORANGE[1], WOOD[3])
	board(d, MF * CFrame.Angles(0, math.pi, 0), 0, 10.4, -1, 14, 3, "TO THE PLAZA", ORANGE[1], WOOD[3])
	-- Hall of Elders street lamps
	for _, sz in { -1, 1 } do
		lampPost(d, 60, PLAZA.Y + sz * 11, 9)
	end
	-- trees + flowers in the gardens and lawns (kept to the plot edges)
	local BlockTrees = require(script.Parent.Voxel.BlockTrees)
	local trees = {
		Vector2.new(-138, 1040), Vector2.new(-104, 1040), Vector2.new(-146, 985), Vector2.new(138, 1040),
		Vector2.new(104, 1040), Vector2.new(146, 985), Vector2.new(-150, 824), Vector2.new(150, 824),
		Vector2.new(152, 900), Vector2.new(152, 950),
	}
	for i, t in trees do
		pcall(BlockTrees.Grow, d, "Jungle", Vector3.new(t.X, Y, t.Y), 0.15 + (i % 3) * 0.12, 900 + i)
	end
	for _, p in { Vector2.new(-120, 1010), Vector2.new(120, 1010), Vector2.new(-128, 846), Vector2.new(130, 846), Vector2.new(-42, 973), Vector2.new(42, 973), Vector2.new(-27, 856), Vector2.new(27, 856), Vector2.new(135, 925) } do
		flowerPatch(d, p.X, p.Y, 5, 7, rng)
	end
	-- benches in the south gardens
	for _, sx in { -1, 1 } do
		bench(d, CFrame.lookAt(Vector3.new(sx * 122, Y, 1030), Vector3.new(sx * 122, Y, 1000)))
	end
	-- banners on the inner face of the north and south walls, and round the outside of the gatehouse wall
	for _, x in { -100, -152, 100, 152 } do
		banner(walls, CFrame.lookAt(Vector3.new(x, Y + 19, OUT.Min.Y + WALL_T / 2), Vector3.new(x, Y + 19, OUT.Min.Y + 10)), 5, 10, ORANGE[1])
	end
	for _, x in { -95, -132, 95, 132 } do
		banner(walls, CFrame.lookAt(Vector3.new(x, Y + 19, OUT.Max.Y - WALL_T / 2), Vector3.new(x, Y + 19, OUT.Max.Y - 10)), 5, 10, TEAL)
	end
	for _, x in { -60, 60 } do
		banner(walls, CFrame.lookAt(Vector3.new(x, Y + 19, OUT.Min.Y - WALL_T / 2), Vector3.new(x, Y + 19, OUT.Min.Y - 10)), 5, 10, ORANGE[1])
	end
	-- crates by the inner gate panel
	crate(d, CFrame.new(30, Y, 818) * CFrame.Angles(0, 0.3, 0), 3)
	crate(d, CFrame.new(33, Y, 816) * CFrame.Angles(0, -0.2, 0), 2.6)
end

-- free plot markers (invisible; for whoever builds the next stand)
local function plotMarkers(folder: Instance)
	local f = Instance.new("Folder")
	f.Name = "Plots"
	f.Parent = folder
	for _, p in OutpostBuilder.PLOTS do
		local c = (p.Min + p.Max) / 2
		local s = p.Max - p.Min
		local part = blk(f, Vector3.new(s.X, 1, s.Y), CFrame.new(c.X, Y + 0.5, c.Y), Color3.new(), { name = "Plot_" .. p.Name, transp = 1, noCollide = true, studs = false })
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
	end
end

-- Build -----------------------------------------------------------------------------------------------

function OutpostBuilder.Build(world: Instance)
	local folder = Kit.Folder("Outpost", world)
	local terminals = Kit.Model("Terminals", folder)
	local turrets = Kit.Model("Turrets", folder)
	local rng = Random.new(130)
	local minX, maxX, minZ, maxZ = OUT.Min.X, OUT.Max.X, OUT.Min.Y, OUT.Max.Y

	paveYard(folder)
	task.wait()

	-- walls (the north wall stops at the gatehouse towers)
	local walls = Kit.Model("Walls", folder)
	local g = Base.Gate
	local ghx = g.Width / 2 + 18
	wallRun(walls, Vector2.new(minX, minZ), Vector2.new(g.X - ghx, minZ), Vector2.new(0, -1), rng)
	wallRun(walls, Vector2.new(g.X + ghx, minZ), Vector2.new(maxX, minZ), Vector2.new(0, -1), rng)
	wallRun(walls, Vector2.new(minX, maxZ), Vector2.new(maxX, maxZ), Vector2.new(0, 1), rng)
	wallRun(walls, Vector2.new(minX, minZ), Vector2.new(minX, maxZ), Vector2.new(-1, 0), rng)
	wallRun(walls, Vector2.new(maxX, minZ), Vector2.new(maxX, maxZ), Vector2.new(1, 0), rng)
	task.wait()
	local turretSpots = gatehouse(folder, walls)

	-- stairs up to the walk: both sides of the gatehouse, and in both back corners
	local steps, run = WALL_H, 1.6
	for _, sx in { -1, 1 } do
		stairs(walls, Vector3.new(sx * (ghx + 4 + steps * run), Y, minZ + WALL_T / 2 + 4), Vector3.new(-sx, 0, 0), 8, steps, 1, run, { STONE[1], STONE[3] })
		stairs(walls, Vector3.new(sx * (maxX - WALL_T / 2 - 4), Y, maxZ - WALL_T / 2 - 12 - steps * run), Vector3.new(0, 0, 1), 8, steps, 1, run, { STONE[1], STONE[3] })
	end

	-- towers: four corners and the middle of both sides
	for _, c in { Vector2.new(minX, minZ), Vector2.new(maxX, minZ), Vector2.new(minX, maxZ), Vector2.new(maxX, maxZ) } do
		table.insert(turretSpots, tower(walls, c.X, c.Y, 22, 34, if c.X < 0 then 1 else -1))
	end
	local midZ = (minZ + maxZ) / 2
	for _, x in { minX, maxX } do
		table.insert(turretSpots, tower(walls, x, midZ, 16, 30, if x < 0 then 1 else -1))
	end
	task.wait()

	-- buildings
	local hqSpot = commandHQ(folder, terminals)
	for i, spot in turretSpots do
		turret(turrets, spot, "Turret" .. i, walls)
	end
	turret(turrets, hqSpot, "Turret" .. (#turretSpots + 1), folder:FindFirstChild("CommandHQ") :: Instance)
	task.wait()
	armory(folder, terminals)
	garage(folder, terminals)
	traderStall(folder, terminals, OutpostBuilder.TRADER_SPOT)
	craftingStall(folder, terminals, OutpostBuilder.CRAFTING_SPOT)
	timeGate(folder, TIME_GATE)
	task.wait()
	dressing(folder, walls, rng)
	plotMarkers(folder)
	OutpostBuilder.CozyCampfire(folder)

	-- spawn pad on the plaza, facing the Time Gate (a teal rim round it)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "OutpostSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(16, 1, 16)
	spawn.CFrame = CFrame.lookAt(Vector3.new(SPAWN.X, Y + 0.1, SPAWN.Z), Vector3.new(TIME_GATE.X, Y + 0.1, TIME_GATE.Z))
	spawn.Color = ORANGE[1]
	spawn.Material = Enum.Material.Plastic
	spawn.TopSurface = Enum.SurfaceType.Studs
	spawn.BottomSurface = Enum.SurfaceType.Smooth
	spawn.Duration = 3
	spawn.Neutral = true
	spawn.Parent = folder
	local rim = Kit.Model("SpawnRim", folder)
	for _, s in { -1, 1 } do
		box(rim, SPAWN.X - 9.5, Y, SPAWN.Z + s * 8, SPAWN.X + 9.5, Y + 0.4, SPAWN.Z + s * 9.5, TEAL, { name = "SpawnRim" })
		box(rim, SPAWN.X + s * 8, Y, SPAWN.Z - 8, SPAWN.X + s * 9.5, Y + 0.4, SPAWN.Z + 8, TEAL, { name = "SpawnRim" })
	end
	return folder
end

-- v154 the Cozy Campfire on the plaza (east of the spawn): log benches round a crackling fire.
-- At night scared Rangers can sit here and roast marshmallows (CozyService adds the prompt).
OutpostBuilder.COZY_SPOT = Vector3.new(46, 0, 924)
function OutpostBuilder.CozyCampfire(folder: Instance): Model
	local old = folder:FindFirstChild("CozyCampfire")
	if old then
		old:Destroy()
	end
	local VfxEmitters = require(ReplicatedStorage.Shared.Modules.VfxEmitters)
	local m = Kit.Model("CozyCampfire", folder)
	local c = Vector3.new(OutpostBuilder.COZY_SPOT.X, Y, OutpostBuilder.COZY_SPOT.Z)
	local STONE_C = { Color3.fromRGB(120, 116, 110), Color3.fromRGB(96, 92, 88) }
	-- a ring of chunky stones
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2
		Kit.Part({ Name = "RingStone", Size = Vector3.new(1.6, 1, 1.2), CFrame = CFrame.new(c + Vector3.new(math.cos(a) * 3.2, 0.5, math.sin(a) * 3.2)) * CFrame.Angles(0, -a, 0), Color = STONE_C[i % 2 + 1], Material = Enum.Material.Plastic, Parent = m })
	end
	Kit.Part({ Name = "Coals", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 3.6, 3.6), CFrame = CFrame.new(c + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(255, 96, 24), Material = Enum.Material.Neon, CanCollide = false, CastShadow = false, Parent = m })
	for i = 0, 4 do
		local a = i / 5 * math.pi * 2 + 0.3
		local cf = CFrame.new(c) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.9, 0.9) * CFrame.Angles(math.rad(-50), 0, 0)
		Kit.Part({ Name = "Log", Size = Vector3.new(0.6, 2.8, 0.6), CFrame = cf, Color = if i % 2 == 0 then Color3.fromRGB(70, 48, 32) else Color3.fromRGB(52, 38, 28), Material = Enum.Material.Wood, CanCollide = false, Parent = m })
		Kit.Part({ Name = "LogTip", Size = Vector3.new(0.62, 0.4, 0.62), CFrame = cf * CFrame.new(0, 1.2, 0), Color = Color3.fromRGB(255, 110, 30), Material = Enum.Material.Neon, CanCollide = false, CastShadow = false, Parent = m })
	end
	local flame = Kit.Part({ Name = "Flame", Size = Vector3.new(2.4, 0.4, 2.4), CFrame = CFrame.new(c + Vector3.new(0, 1.4, 0)), Transparency = 1, CanCollide = false, CastShadow = false, Parent = m })
	VfxEmitters.Fire(flame, 1.9, nil, { Volume = true })
	local light = Instance.new("PointLight")
	light.Range = 22
	light.Brightness = 1.2
	light.Color = Color3.fromRGB(255, 160, 80)
	light.Parent = flame
	-- four log benches facing the fire
	for i = 0, 3 do
		local a = i / 4 * math.pi * 2 + math.pi / 4
		local at = c + Vector3.new(math.cos(a) * 7, 0, math.sin(a) * 7)
		local face = CFrame.lookAt(at, Vector3.new(c.X, at.Y, c.Z))
		-- (a cylinder lies along its X axis: the bench runs sideways, round the fire)
		Kit.Part({ Name = "Bench", Shape = Enum.PartType.Cylinder, Size = Vector3.new(5.5, 1.5, 1.5), CFrame = face * CFrame.new(0, 0.75, 0), Color = Color3.fromRGB(150, 108, 66), Material = Enum.Material.Wood, Parent = m })
	end
	-- (the prompt lives on this invisible part; CozyService finds it)
	local spot = Kit.Part({ Name = "RoastSpot", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(c + Vector3.new(0, 2, 0)), Transparency = 1, CanCollide = false, CanQuery = false, Parent = m })
	_ = spot
	return m
end

-- Rebuild just the base in place (Studio command bar / MCP, Edit mode): the old Outpost folder is
-- replaced, then the usual polish runs over the new one.
function OutpostBuilder.Rebuild(): number
	local world = workspace:FindFirstChild("World")
	assert(world, "no workspace.World")
	local folder = OutpostBuilder.Build(world)
	local Polish = require(script.Parent.Polish)
	Polish.RegisterGroups()
	Polish.FixZFighting(folder)
	Polish.TagProps(folder)
	local n = 0
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	folder:SetAttribute("Parts", n)
	return n
end

-- v157: put the Armory building back (Edit mode) without touching the rest of the base. The Armory and
-- Gear stands inside stay as they are when they are still there.
function OutpostBuilder.RebuildArmory(): Model
	local folder = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Outpost")
	assert(folder, "no workspace.World.Outpost")
	for _, name in { "Armory", "ArmoryYard" } do
		local old = folder:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local terminals = folder:FindFirstChild("Terminals") or Kit.Model("Terminals", folder)
	armory(folder, terminals)
	local m = folder:FindFirstChild("Armory") :: Model
	local Polish = require(script.Parent.Polish)
	Polish.RegisterGroups()
	Polish.FixZFighting(m)
	Polish.TagProps(m)
	return m
end

-- v157: the base's own voxel pieces, so the stands and camps out in the valley look like the base.
-- Frame F: x right, y up, -z = the front (toward the customer).
local function lampAt(parent: Instance, base: Vector3, h: number, range: number?)
	box(parent, base.X - 1.2, base.Y, base.Z - 1.2, base.X + 1.2, base.Y + 1.2, base.Z + 1.2, STONE_DARK[1], { name = "LampFoot" })
	box(parent, base.X - 0.4, base.Y + 1.2, base.Z - 0.4, base.X + 0.4, base.Y + h, base.Z + 0.4, IRON, { name = "LampPost", studs = false })
	return lantern(parent, CFrame.new(base.X, base.Y + h, base.Z), 1.3, WARM, range)
end
OutpostBuilder.Pieces = {
	box = box, fbox = fbox, blk = blk, deco = deco, board = board, signText = signText,
	lantern = lantern, hangLantern = hangLantern, lampAt = lampAt, pointLight = pointLight,
	crate = crate, barrel = barrel, bench = bench, stall = stall, steppedRoof = steppedRoof,
	courses = courses, banner = banner, window = window,
	Palette = {
		STONE = STONE, STONE_LIGHT = STONE_LIGHT, STONE_DARK = STONE_DARK, WOOD = WOOD, WOOD_LIGHT = WOOD_LIGHT,
		ORANGE = ORANGE, RED_ROOF = RED_ROOF, TEAL_ROOF = TEAL_ROOF, TEAL = TEAL, WARM = WARM, IRON = IRON,
		IRON_LIGHT = IRON_LIGHT, GRASS = GRASS, DARK = DARK, CREAM = CREAM, GOLD = GOLD, INDIGO = INDIGO,
		FLOWERS = FLOWERS,
	},
}

return OutpostBuilder
