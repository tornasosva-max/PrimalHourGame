-- CampBuilder: one small safe trading camp per biome (Config.Biomes[*].Camp).
-- v157: built like a little piece of the main base (the base's voxel pieces, OutpostBuilder.Pieces):
-- a round studded floor, a low block fence in the biome's colours with two block gates and cartoon
-- sign boards, a TRADING POST stall (striped stepped awning) with the Trader + Armory stands, a GEAR
-- stall, a block campfire with benches, street lamps and a tall block beacon you can spot from afar.
-- Dinos never enter or attack inside a camp (BaseService/DinoService use the "Camp" tag).
--   CampBuilder.Build(world)    builds world.Camps
--   CampBuilder.Rebuild()       the same, in place (Edit mode)

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local BiomesConfig = require(Shared.Config.Biomes)
local WorldShape = require(Shared.Modules.WorldShape)
local VfxEmitters = require(Shared.Modules.VfxEmitters)
local Kit = require(script.Parent.Kit)
local OutpostBuilder = require(script.Parent.OutpostBuilder)
local Stands = require(script.Parent.Stands)

local P = OutpostBuilder.Pieces
local C = P.Palette

local CampBuilder = {}

local function RGB(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local FIRE = RGB(255, 150, 74)

-- Each biome's camp colours. Posts: the palisade blocks (banded), Tips: a cap block on each post,
-- Ground / Ground2: the floor rings, Path: the plank road through both gates, Canvas: awning stripes,
-- Crates (+ Ribbon: gift-box ribbons).
local THEMES = {
	Fernwood = { -- jungle trading post: two-tone log posts, packed-earth floor, green-and-cream awnings
		Posts = { RGB(132, 90, 56), RGB(118, 80, 50), RGB(150, 104, 64) }, Tips = RGB(176, 128, 80),
		Ground = RGB(176, 146, 104), Ground2 = RGB(164, 134, 94), Path = RGB(150, 104, 64),
		Canvas = { RGB(94, 156, 60), RGB(242, 232, 210) }, Crates = { RGB(150, 104, 64), RGB(132, 90, 56) },
	},
	TarPits = { -- Candy Land: candy-cane palisade, biscuit floor, striped awning, gift boxes
		Posts = { RGB(226, 74, 88), RGB(250, 246, 240) }, Tips = RGB(250, 246, 240),
		Ground = RGB(232, 190, 134), Ground2 = RGB(222, 178, 122), Path = RGB(244, 220, 190),
		Canvas = { RGB(240, 150, 184), RGB(250, 240, 244) },
		Crates = { RGB(240, 170, 196), RGB(176, 226, 204), RGB(250, 222, 130) }, Ribbon = RGB(250, 246, 240),
	},
	Redstone = { -- Toy Box: a wall of stacked toy bricks, play-mat floor, ABC crates
		Posts = { RGB(204, 88, 82), RGB(86, 130, 188), RGB(234, 198, 88), RGB(102, 166, 110) },
		Ground = RGB(238, 230, 210), Ground2 = RGB(226, 216, 194), Path = RGB(224, 192, 142),
		Canvas = { RGB(204, 88, 82), RGB(234, 198, 88) },
		Crates = { RGB(204, 88, 82), RGB(86, 130, 188), RGB(234, 198, 88), RGB(102, 166, 110) }, Ribbon = RGB(250, 246, 240),
	},
	Mirelight = { -- Ice Age: ice-block palisade with snow caps, packed-snow floor
		Posts = { RGB(166, 210, 236), RGB(204, 232, 247) }, Tips = RGB(244, 247, 251),
		Ground = RGB(232, 240, 248), Ground2 = RGB(220, 230, 242), Path = RGB(202, 214, 228),
		Canvas = { RGB(120, 180, 220), RGB(244, 247, 251) }, Crates = { RGB(158, 118, 84), RGB(126, 92, 64) },
		Ribbon = RGB(244, 247, 251),
	},
	Riverbend = { -- Shipwreck Bay: driftwood stockade, sand floor, red-and-white sailcloth
		Posts = { RGB(150, 104, 66), RGB(132, 92, 58), RGB(168, 120, 78) }, Tips = RGB(214, 186, 126),
		Ground = RGB(234, 214, 162), Ground2 = RGB(224, 202, 150), Path = RGB(176, 132, 88),
		Canvas = { RGB(198, 62, 56), RGB(244, 236, 214) },
		Crates = { RGB(176, 128, 82), RGB(150, 106, 66), RGB(196, 150, 96) }, Ribbon = RGB(70, 70, 76),
	},
	Cinder = { -- Magma Fields: basalt and red-rock blocks with obsidian caps, ash floor, flame-orange sailcloth
		Posts = { RGB(58, 50, 62), RGB(104, 48, 44), RGB(70, 60, 74) }, Tips = RGB(40, 32, 46),
		Ground = RGB(108, 96, 104), Ground2 = RGB(98, 88, 96), Path = RGB(128, 116, 122),
		Canvas = { RGB(250, 150, 60), RGB(70, 60, 74) },
		Crates = { RGB(116, 84, 62), RGB(90, 66, 50), RGB(104, 48, 44) }, Ribbon = RGB(255, 170, 60),
	},
}

-- A blocky campfire: a ring of stone blocks, a square of crossed logs on glowing coals (the flames
-- are particles: VfxEmitters.Fire). Returns the flame part.
function CampBuilder.Campfire(parent: Instance, at: Vector3): BasePart
	local m = Kit.Model("CampfireLogs", parent)
	local F = CFrame.new(at)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local p = Vector3.new(math.cos(a) * 3, 0, math.sin(a) * 3)
		P.blk(m, Vector3.new(1.6, 1, 1.6), F * CFrame.new(p.X, 0.5, p.Z), if i % 2 == 0 then C.STONE[2] else C.STONE[3], { name = "RingStone" })
	end
	P.blk(m, Vector3.new(3.4, 0.3, 3.4), F * CFrame.new(0, 0.15, 0), RGB(255, 96, 24), P.deco({ name = "Coals", mat = Enum.Material.Neon, studs = false }))
	for layer = 0, 1 do
		for _, s in { -1, 1 } do
			local size = if layer == 0 then Vector3.new(3, 0.6, 0.6) else Vector3.new(0.6, 0.6, 3)
			local off = if layer == 0 then Vector3.new(0, 0.6, s * 0.9) else Vector3.new(s * 0.9, 1.2, 0)
			P.blk(m, size, F * CFrame.new(off), if s < 0 then RGB(96, 66, 42) else RGB(80, 56, 36), P.deco({ name = "Log" }))
		end
	end
	local flame = P.blk(m, Vector3.new(2, 0.4, 2), F * CFrame.new(0, 1.6, 0), RGB(255, 140, 40), P.deco({ name = "Flame", studs = false }))
	flame.Transparency = 1
	VfxEmitters.Fire(flame, 1.6, nil, { Volume = true })
	P.pointLight(flame, FIRE, 20, 1.15)
	return flame
end

-- the fence: a low ring of square posts (colours taking turns) with a rail between each pair, so the
-- stalls inside show from outside; gaps for the gates on the east and west
local function palisade(m: Instance, c: Vector3, wallR: number, theme)
	local logs = Kit.Model("Palisade", m)
	local count = math.floor(2 * math.pi * wallR / 3.4)
	local step = math.pi * 2 / count
	local function gap(a: number): boolean
		return math.abs(math.cos(a)) > 0.975
	end
	for i = 0, count - 1 do
		local a = i * step
		if gap(a) then
			continue -- the gates
		end
		local h = 6 + (i % 2) * 0.6
		local cf = CFrame.new(c + Vector3.new(math.cos(a) * wallR, h / 2 - 1.5, math.sin(a) * wallR)) * CFrame.Angles(0, -a, 0)
		P.blk(logs, Vector3.new(1.8, h, 1.8), cf, theme.Posts[i % #theme.Posts + 1], { name = "Post" })
		if theme.Tips then
			P.blk(logs, Vector3.new(2.1, 0.6, 2.1), cf * CFrame.new(0, h / 2 + 0.3, 0), theme.Tips, P.deco({ name = "Tip" }))
		end
		-- the rail to the next post
		local b = a + step / 2
		if not gap(a + step) then
			local rail = CFrame.new(c + Vector3.new(math.cos(b) * wallR, 2.2, math.sin(b) * wallR)) * CFrame.Angles(0, -b, 0)
			P.blk(logs, Vector3.new(0.9, 1, 3.6), rail, theme.Posts[(i + 1) % #theme.Posts + 1], { name = "Rail" })
		end
	end
	return logs
end

-- one gate: two square posts with block torches, a beam, the camp's name on a board outside and inside
local function gate(m: Instance, c: Vector3, side: number, wallR: number, name: string, theme)
	local at = c + Vector3.new(side * wallR, 0, 0)
	local F = CFrame.lookAt(at, at + Vector3.new(side, 0, 0)) -- -z = outward
	for _, s in { -1, 1 } do
		P.fbox(m, F, s * 5.2 - 1.3, -1.5, -1.3, s * 5.2 + 1.3, 10, 1.3, theme.Posts[1], { name = "GatePost" })
		P.fbox(m, F, s * 5.2 - 1.5, 10, -1.5, s * 5.2 + 1.5, 10.8, 1.5, theme.Tips or theme.Posts[2], { name = "GateCap" })
		local torch = P.blk(m, Vector3.new(0.9, 0.9, 0.9), F * CFrame.new(s * 5.2, 11.4, 0), RGB(255, 140, 40), P.deco({ name = "Torch", mat = Enum.Material.Neon, studs = false }))
		VfxEmitters.Fire(torch, 1, nil, { NoSmoke = true, Rate = 0.8 })
	end
	P.fbox(m, F, -6.6, 8.2, -1, 6.6, 9.6, 1, theme.Posts[2] or theme.Posts[1], { name = "GateBeam" })
	local label = string.upper(name) .. " CAMP"
	P.board(m, F, 0, 6.6, -1.4, 10, 2.4, label, C.WOOD[3], C.WOOD[2])
	P.board(m, F * CFrame.Angles(0, math.pi, 0), 0, 6.6, -1.4, 10, 2.4, label, C.WOOD[3], C.WOOD[2])
end

local function buildCamp(parent: Instance, biome: string, def)
	local floor = WorldShape.CampFloor(biome)
	if not floor then
		return
	end
	local theme = THEMES[biome] or THEMES.Fernwood
	local m = Kit.Model(biome .. "Camp", parent)
	-- real ground surface (the voxel ground rounds the pad up a little); sample a few spots
	local top = -math.huge
	for _, o in { Vector2.zero, Vector2.new(8, 0), Vector2.new(-8, 0), Vector2.new(0, 8), Vector2.new(0, -8) } do
		top = math.max(top, Kit.GroundY(floor.X + o.X, floor.Z + o.Y))
	end
	local c = Vector3.new(floor.X, top + 0.3, floor.Z)
	local radius = BiomesConfig.CampRadius
	local wallR = radius - 3

	-- floor: a round studded floor of 4-stud strips in two shades, a plank road through both gates
	local R = wallR + 1
	local disc: BasePart? = nil
	local strip = 0
	for z = -R, R - 4, 4 do
		local zm = z + 2
		local half = math.floor(math.sqrt(math.max(0, R * R - zm * zm)) / 2 + 0.5) * 2
		if half >= 2 then
			local p = P.blk(m, Vector3.new(half * 2, 1, 4), CFrame.new(c + Vector3.new(0, -0.35, zm)), if strip % 2 == 0 then theme.Ground else theme.Ground2, { name = "Ground" })
			if not disc and zm >= 0 then
				disc = p
			end
			strip += 1
		end
	end
	P.blk(m, Vector3.new(wallR * 2 + 10, 0.4, 6), CFrame.new(c + Vector3.new(0, 0.25, 0)), theme.Path, { name = "Path" })
	assert(disc, "camp floor")
	disc:SetAttribute("CampFloor", true)

	palisade(m, c, wallR, theme)
	for _, side in { -1, 1 } do
		gate(m, c, side, wallR, def.DisplayName, theme)
	end

	-- TRADING POST (north): a striped stall with the Trader and Armory stands, facing the middle
	local north = c + Vector3.new(0, 0, -11)
	local NF = CFrame.lookAt(north, north + Vector3.new(0, 0, 1))
	local trade = Kit.Model("TradingPost", m)
	P.stall(trade, NF, 36, 14, theme.Canvas, "TRADING POST", C.WOOD[3])
	local light = { NoLight = true, Light = true }
	Stands.Build(m, "Trader", NF:PointToWorldSpace(Vector3.new(-7.6, 0.8, 1.8)), NF.LookVector, "SELL AMBER · FOSSILS", light)
	Stands.Build(m, "Armory", NF:PointToWorldSpace(Vector3.new(7.6, 0.8, 1.8)), NF.LookVector, "ARMORY", light)

	-- GEAR stall (south), facing the middle
	local south = c + Vector3.new(0, 0, 15)
	local SF = CFrame.lookAt(south, south + Vector3.new(0, 0, -1))
	local gear = Kit.Model("GearStall", m)
	P.stall(gear, SF, 20, 12, { theme.Canvas[2], theme.Canvas[1] }, "GEAR", C.WOOD[3])
	Stands.Build(m, "Gear", SF:PointToWorldSpace(Vector3.new(0, 0.8, 0.9)), SF.LookVector, "GEAR · SUPPLIES", light)

	-- campfire with three benches facing it (south-west)
	local fire = c + Vector3.new(-16, 0.15, 9)
	CampBuilder.Campfire(m, fire)
	for i = 0, 2 do
		local a = math.rad(60 + i * 60)
		local at = fire + Vector3.new(math.cos(a) * 5.2, -0.15, math.sin(a) * 5.2)
		P.bench(m, CFrame.lookAt(at, Vector3.new(fire.X, at.Y, fire.Z)))
	end

	-- street lamps by the road (two lit), crates + a barrel
	for i, x in { -8, 8 } do
		P.lampAt(m, c + Vector3.new(x, 0.15, 5), 8, if i == 1 then 22 else nil)
	end
	local rng = Random.new(#biome * 31)
	local crates = { Vector3.new(-21.5, 0, -4.5), Vector3.new(-20.6, 0, -7.4), Vector3.new(21, 0, 5.5), Vector3.new(19, 0, 7.6) }
	for i, p in crates do
		local s = rng:NextNumber(2.2, 3)
		local cf = CFrame.new(c + p + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, rng:NextNumber(-0.3, 0.3), 0)
		local col = theme.Crates[i % #theme.Crates + 1]
		P.crate(m, cf, s, col)
		if theme.Ribbon then
			P.blk(m, Vector3.new(s + 0.1, s + 0.1, s * 0.18), cf * CFrame.new(0, s / 2, 0), theme.Ribbon, P.deco({ name = "Ribbon", studs = false }))
			P.blk(m, Vector3.new(s * 0.18, s + 0.12, s + 0.1), cf * CFrame.new(0, s / 2, 0), theme.Ribbon, P.deco({ name = "Ribbon" }))
		end
	end
	P.barrel(m, CFrame.new(c + Vector3.new(-22, 0.15, 4.4)), theme.Canvas[1])

	-- the beacon tower (south-east): a stacked post, a stepped flag, a glowing lamp on top
	local bt = c + Vector3.new(17, 0.15, 11)
	P.blk(m, Vector3.new(3, 1.2, 3), CFrame.new(bt + Vector3.new(0, 0.6, 0)), C.STONE_DARK[1], { name = "BeaconFoot" })
	for k = 0, 5 do
		P.blk(m, Vector3.new(1.4, 5, 1.4), CFrame.new(bt + Vector3.new(0, 1.2 + k * 5 + 2.5, 0)), if k % 2 == 0 then theme.Posts[1] else theme.Posts[2] or theme.Posts[1], { name = "BeaconPost" })
	end
	for i = 0, 3 do
		local len = 6 - i * 1.4
		local y = 29 - i * 1.1
		P.blk(m, Vector3.new(0.3, 1.1, len), CFrame.new(bt + Vector3.new(0, y, 0.7 + len / 2)), def.MapColor or theme.Canvas[1], P.deco({ name = "Flag", studs = false }))
	end
	P.blk(m, Vector3.new(2.6, 0.5, 2.6), CFrame.new(bt + Vector3.new(0, 31.45, 0)), C.IRON, P.deco({ name = "BeaconCage" }))
	local beacon = P.blk(m, Vector3.new(1.8, 1.8, 1.8), CFrame.new(bt + Vector3.new(0, 32.6, 0)), C.ORANGE[1], P.deco({ name = "Beacon", mat = Enum.Material.Neon, studs = false }))
	P.blk(m, Vector3.new(2.6, 0.5, 2.6), CFrame.new(bt + Vector3.new(0, 33.75, 0)), C.IRON, P.deco({ name = "BeaconCage" }))
	P.pointLight(beacon, C.ORANGE[1], 30, 1.5)
	VfxEmitters.Glow(beacon, 4, C.ORANGE[1], { Rate = 0.6 })

	m.PrimaryPart = disc
	m:SetAttribute("Biome", biome)
	m:SetAttribute("Radius", radius)
	m:SetAttribute("Center", c)
	CollectionService:AddTag(m, "Camp")
	return m
end

function CampBuilder.Build(world: Instance)
	local folder = Kit.Folder("Camps", world)
	for biome, def in BiomesConfig.List do
		if def.Camp then
			buildCamp(folder, biome, def)
			task.wait()
		end
	end
	return folder
end

-- v157: rebuild every camp in place (Edit mode), then the usual z-fighting pass over them
function CampBuilder.Rebuild(): number
	local world = workspace:FindFirstChild("World")
	assert(world, "no workspace.World")
	local folder = CampBuilder.Build(world)
	local Polish = require(script.Parent.Polish)
	Polish.RegisterGroups()
	Polish.FixZFighting(folder)
	Polish.TagProps(folder)
	return #folder:GetChildren()
end

-- Is (x, z) inside or right next to a camp (used to keep props out)?
function CampBuilder.Near(x: number, z: number, extra: number?): boolean
	for _, def in BiomesConfig.List do
		if def.Camp and (def.Camp - Vector2.new(x, z)).Magnitude < BiomesConfig.CampPadRadius + (extra or 0) then
			return true
		end
	end
	return false
end

return CampBuilder
