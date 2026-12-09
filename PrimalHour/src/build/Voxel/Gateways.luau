-- Gateways (edit time, v123): a giant themed archway over the road at each end of every border
-- bridge, built like the biome on that side, so from across the water you can SEE where the bridge
-- goes. The board under the arch faces the bridge with the biome's name; its back (seen on the way
-- out) says where the bridge leads.
--   Fernwood   tree-trunk pillars, a log lintel, a jungle canopy with vines and giant flowers
--   Riverbend  stacked river-stone pillars with moss, blue banners and a giant leaping fish
--   Candy      candy-cane pillars, an iced wafer lintel with sprinkles, giant lollipops either side
--   Toy        stacked toy-block pillars, a yellow brick, alphabet blocks and two toy rockets
--   Ice        packed-ice pillars with snow caps, icicles, a giant glowing snowflake, ice crystals
--   Magma      basalt columns with lava cracks, an obsidian lintel, fire braziers and a smoking volcano
-- Called by Build.Voxel.Bridges (parts go into the bridge model, so ground raycasts stand on them).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WS = require(ReplicatedStorage.Shared.Modules.WorldShape)
local Biomes = require(ReplicatedStorage.Shared.Config.Biomes).List
local VfxTextures = require(ReplicatedStorage.Shared.Config.VfxTextures)
local VoxelKit = require(script.Parent.VoxelKit)
local PropKit = require(script.Parent.PropKit)

local RGB = VoxelKit.RGB
local Shade = VoxelKit.Shade

local Gateways = {}

local SPAN = 17 -- pillar centres sit this far either side of the road centre
local PW = 8 -- pillar width
local PH = 28 -- lintel underside above the road

type Ctx = {
	kit: any,
	model: Instance,
	frame: CFrame, -- origin on the road at ground level; LookVector points inland (away from the bridge)
	ground: number,
	rng: Random,
	biome: string,
	other: string,
}

-- a block in the gateway's own frame: x = right, y = up, z = toward the bridge (+) / inland (-)
local function box(g: Ctx, x: number, y: number, z: number, sx: number, sy: number, sz: number, col: Color3, opts: any?): BasePart
	local o = opts or {}
	o.parent = g.model
	return g.kit:Block(Vector3.new(sx, sy, sz), g.frame * CFrame.new(x, y, z), col, o)
end

local function boxCF(g: Ctx, cf: CFrame, size: Vector3, col: Color3, opts: any?): BasePart
	local o = opts or {}
	o.parent = g.model
	return g.kit:Block(size, g.frame * cf, col, o)
end

-- the ground (or the channel bed) under a pillar, in frame height
local function footY(g: Ctx, x: number): number
	local p = (g.frame * CFrame.new(x, 0, 0)).Position
	local c = WS.CellAt(p.X, p.Z)
	return math.min(c.H, g.ground) - g.ground
end

local function light(part: BasePart, col: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = col
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = part
end

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = VfxTextures.Glow
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

-- the name board under the lintel: biome name toward the bridge, "TO <other>" inland
local function signBoard(g: Ctx, y: number, w: number, board: Color3, text: Color3, stroke: Color3)
	local p = box(g, 0, y - 0.5, 0, w + 4, 6.5, 1.2, board, { name = "Sign", studs = false })
	local function face(normal: Enum.NormalId, str: string, size: number)
		local sg = Instance.new("SurfaceGui")
		sg.Face = normal
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 24
		sg.LightInfluence = 0.2
		sg.MaxDistance = 600
		sg.Parent = p
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(0.94, size)
		t.Position = UDim2.fromScale(0.03, (1 - size) / 2)
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.Text = str
		t.TextColor3 = text
		t.TextStrokeColor3 = stroke
		t.TextStrokeTransparency = 0
		t.Parent = sg
	end
	local def, other = Biomes[g.biome], Biomes[g.other]
	face(Enum.NormalId.Back, string.upper(def and def.DisplayName or g.biome), 0.82)
	face(Enum.NormalId.Front, "TO " .. string.upper(other and other.DisplayName or g.other), 0.6)
	return p
end

-- Themes ------------------------------------------------------------------------------------------

local THEMES = {}

THEMES.Fernwood = function(g: Ctx)
	local bark = { RGB(112, 80, 54), RGB(98, 70, 48) }
	local leaf = { RGB(70, 140, 52), RGB(58, 124, 46), RGB(86, 156, 62), RGB(52, 112, 60) }
	for _, s in { -1, 1 } do
		local x = s * SPAN
		local y0 = footY(g, x) - 1
		local y = y0
		local band = 0
		while y < PH + 2 do
			band += 1
			local w = PW - math.floor((y - y0) / 10)
			box(g, x, y + 2, 0, w, 4, w, bark[band % 2 + 1], { name = "Trunk" })
			y += 4
		end
		-- buttress roots
		for k = 0, 3 do
			local a = k / 4 * math.pi * 2 + math.pi / 4
			boxCF(g, CFrame.new(x + math.cos(a) * 4.6, 1.2, math.sin(a) * 4.6) * CFrame.Angles(0, -a, 0), Vector3.new(4, 2.4, 2.2), bark[2], { name = "Root" })
		end
	end
	-- log lintel + a thinner one on top
	box(g, 0, PH + 2.5, 0, SPAN * 2 + PW + 4, 5, 5, bark[1], { name = "Lintel" })
	box(g, 0, PH + 6, 0, SPAN * 2 + 2, 2, 3, bark[2], { name = "Lintel" })
	-- jungle canopy: big leaf cubes over each pillar and along the lintel
	for k = 1, 16 do
		local x = g.rng:NextNumber(-SPAN - 8, SPAN + 8)
		local sz = g.rng:NextNumber(6, 11)
		local y = PH + 6 + g.rng:NextNumber(0, 7) + (if math.abs(x) > SPAN - 4 then 3 else 0)
		box(g, x, y, g.rng:NextNumber(-3, 3), sz, sz * 0.8, sz, leaf[k % #leaf + 1], { name = "Leaves" })
	end
	-- giant jungle flowers in the canopy
	for k = 1, 3 do
		local x = (k - 2) * 13 + g.rng:NextNumber(-2, 2)
		local y = PH + 16 + g.rng:NextNumber(0, 3)
		local petal = if k == 2 then RGB(236, 84, 76) else RGB(248, 150, 60)
		for a = 0, 3 do
			boxCF(g, CFrame.new(x, y, 4) * CFrame.Angles(0, 0, a * math.pi / 2) * CFrame.new(0, 2.2, 0), Vector3.new(2.4, 3.6, 1), petal, { name = "Petal", deco = true })
		end
		box(g, x, y, 4.4, 2, 2, 1.2, RGB(255, 214, 80), { name = "FlowerHeart", deco = true, studs = false })
	end
	-- hanging vines
	for k = 1, 12 do
		local x = g.rng:NextNumber(-SPAN + 4, SPAN - 4)
		local h = g.rng:NextNumber(4, 11)
		box(g, x, PH - h / 2 + 0.5, (if k % 2 == 0 then 2.6 else -2.6), 0.6, h, 0.6, leaf[(k % 3) + 1], { name = "Vine", deco = true, studs = false })
	end
	signBoard(g, PH - 3.5, 22, RGB(150, 112, 74), RGB(255, 246, 214), RGB(70, 46, 30))
end

-- v124 Shipwreck Bay: two ship's masts with iron bands and crow's nests, a yard with a furled sail for
-- the lintel, a giant skull and crossbones on top, skull flags, barrels, cannons and lanterns
THEMES.Riverbend = function(g: Ctx)
	local wood = { RGB(150, 104, 66), RGB(132, 92, 58) }
	local iron = RGB(66, 68, 74)
	local bone, boneD, hole = RGB(244, 238, 220), RGB(216, 206, 182), RGB(34, 30, 32)
	local top = PH + 10
	for _, s in { -1, 1 } do
		local x = s * SPAN
		local y0 = footY(g, x) - 1
		local h = top - y0
		-- an octagonal mast (two crossed slabs) with iron bands
		box(g, x, y0 + h / 2, 0, PW, h, PW - 3, wood[1], { name = "Mast" })
		box(g, x, y0 + h / 2, 0, PW - 3, h, PW, wood[1], { name = "Mast" })
		local y = y0 + 4
		while y < top - 2 do
			box(g, x, y, 0, PW + 0.6, 1.2, PW - 2.4, iron, { name = "Band" })
			box(g, x, y, 0, PW - 2.4, 1.2, PW + 0.6, iron, { name = "Band" })
			y += 7
		end
		-- crow's nest: a basket with a rim, a pole and a skull flag
		box(g, x, top + 1.5, 0, PW + 4, 3, PW + 4, wood[2], { name = "CrowsNest" })
		box(g, x, top + 3.2, 0, PW + 4.6, 0.6, PW + 4.6, RGB(182, 134, 88), { name = "Rim" })
		box(g, x, top + 7.5, 0, 0.8, 9, 0.8, wood[2], { name = "FlagPole" })
		box(g, x + s * 3, top + 10, 0, 5, 3.6, 0.4, RGB(40, 38, 44), { name = "Flag", studs = false })
		box(g, x + s * 3, top + 10.2, 0, 1.6, 1.4, 0.5, bone, { name = "FlagSkull", deco = true, studs = false })
		-- barrels at the foot (outer side) and a cannon pointing over the water
		local fy = footY(g, x + s * 8)
		for k, o in { { 8, 3 }, { 10.6, 3.4 }, { 9.2, 5.6 } } do
			local bx = x + s * o[1]
			local by = fy + (if k == 3 then 4 else 0)
			box(g, bx, by + 2, o[2], 2.8, 4, 2.2, wood[k % 2 + 1], { name = "Barrel" })
			box(g, bx, by + 2, o[2], 2.2, 4, 2.8, wood[k % 2 + 1], { name = "Barrel" })
			for _, hy in { 0.8, 3.2 } do
				box(g, bx, by + hy, o[2], 3, 0.4, 2.4, iron, { name = "Hoop", deco = true, studs = false })
			end
		end
		box(g, x + s * 8.5, fy + 1, -3, 3, 2, 3.6, wood[2], { name = "Carriage" })
		box(g, x + s * 8.5, fy + 2.6, -1.0, 1.8, 1.8, 7, iron, { name = "Cannon", studs = false })
		box(g, x + s * 8.5, fy + 2.6, 2.6, 2.2, 2.2, 0.6, RGB(96, 98, 106), { name = "Muzzle", studs = false })
		-- a lantern hanging from the yard
		local lamp = box(g, x - s * 6, PH - 2.5, 0, 1.6, 2, 1.6, RGB(255, 210, 120), { name = "Lantern", deco = true, studs = false, mat = Enum.Material.Neon })
		light(lamp, RGB(255, 190, 110), 22, 1.4)
		box(g, x - s * 6, PH - 1.1, 0, 0.3, 1, 0.3, iron, { name = "LanternHook", deco = true, studs = false })
	end
	-- the yard (lintel) and the furled sail on it, tied with rope
	box(g, 0, PH + 1.5, 0, SPAN * 2 + PW + 10, 3, 3, wood[1], { name = "Lintel" })
	box(g, 0, PH + 4.2, 0.4, SPAN * 2 + 2, 2.6, 3.6, RGB(242, 234, 212), { name = "Sail" })
	for k = -3, 3 do
		box(g, k * 5, PH + 4.2, 0.4, 0.6, 2.8, 3.8, RGB(210, 182, 124), { name = "Tie", deco = true, studs = false })
	end
	-- the giant skull and crossbones over the middle (faces both ways)
	local cy = PH + 13
	for _, a in { 0.65, -0.65 } do
		boxCF(g, CFrame.new(0, cy - 1, 0) * CFrame.Angles(0, 0, a), Vector3.new(24, 2.6, 2.6), bone, { name = "Bone" })
		for _, e in { -12, 12 } do
			boxCF(g, CFrame.new(0, cy - 1, 0) * CFrame.Angles(0, 0, a) * CFrame.new(e, 0, 0), Vector3.new(3, 4, 3.4), boneD, { name = "BoneKnob" })
		end
	end
	box(g, 0, cy + 1, 0, 11, 9, 6, bone, { name = "Skull" })
	box(g, 0, cy + 6, 0, 9, 1.4, 5, bone, { name = "Skull" })
	box(g, 0, cy - 4.2, -0.2, 7, 2, 4.4, boneD, { name = "Jaw" })
	for _, fz in { 3.05, -3.05 } do
		for _, ex in { -2.6, 2.6 } do
			box(g, ex, cy + 1.6, fz, 3, 3, 0.2, hole, { name = "EyeHole", deco = true, studs = false })
		end
		box(g, 0, cy - 1.0, fz, 1.4, 1.8, 0.2, hole, { name = "NoseHole", deco = true, studs = false })
		for k = -2, 2 do
			box(g, k * 1.3, cy - 3.0, fz * 0.75, 0.9, 1.2, 0.2 + math.abs(fz) * 0.5, RGB(255, 252, 244), { name = "Tooth", deco = true, studs = false })
		end
	end
	signBoard(g, PH - 3.5, 20, RGB(120, 84, 54), RGB(255, 236, 170), RGB(60, 34, 20))
end

THEMES.TarPits = function(g: Ctx)
	local red, white = RGB(214, 64, 70), RGB(250, 244, 240)
	local pinks = { RGB(246, 160, 196), RGB(255, 196, 220), RGB(196, 236, 214), RGB(250, 232, 160) }
	-- candy-cane pillars, hooked outward at the top
	for _, s in { -1, 1 } do
		local x = s * SPAN
		local y = footY(g, x) - 1
		local k = 0
		while y < PH + 6 do
			k += 1
			box(g, x, y + 1.5, 0, 6, 3, 6, if k % 2 == 0 then red else white, { name = "Cane" })
			y += 3
		end
		-- the hook
		for h = 1, 3 do
			box(g, x + s * h * 4, PH + 6 + 1.5 + (if h == 3 then -3 else 0), 0, 4, 3, 6, if h % 2 == 0 then red else white, { name = "Cane" })
		end
		box(g, x + s * 12, PH + 6 - 3 - 3, 0, 4, 3, 6, red, { name = "Cane" })
		-- giant lollipops either side
		local p = (g.frame * CFrame.new(x + s * 11, 0, 2)).Position
		PropKit.Place("Candy", "CD_Lollipop_A", CFrame.new(p.X, g.ground + math.min(0, footY(g, x + s * 11)), p.Z) * (g.frame - g.frame.Position) * CFrame.Angles(0, if s > 0 then math.pi else 0, 0), g.model, nil, 2.4)
	end
	-- iced wafer lintel with pink icing drips and sprinkles
	box(g, 0, PH + 2.5, 0, SPAN * 2 + 8, 5, 6, RGB(226, 186, 128), { name = "Wafer" })
	box(g, 0, PH + 5.4, 0, SPAN * 2 + 8, 0.8, 6.4, pinks[1], { name = "Icing" })
	for k = 1, 14 do
		local h = g.rng:NextNumber(1, 2.6)
		box(g, -SPAN - 2 + k * 2.6, PH + 5 - h / 2, (if k % 2 == 0 then 3.2 else -3.2), 1.6, h, 0.6, pinks[1], { name = "Drip", deco = true, studs = false })
	end
	for _ = 1, 18 do
		box(g, g.rng:NextNumber(-SPAN - 2, SPAN + 2), PH + 6, g.rng:NextNumber(-2.6, 2.6), 0.4, 0.4, 1.2, pinks[g.rng:NextInteger(2, 4)], { name = "Sprinkle", deco = true, studs = false })
	end
	-- a big swirl lollipop on top
	PropKit.Place("Candy", "CD_Lollipop_A", g.frame * CFrame.new(0, PH + 5.8, 0), g.model, nil, 1.3)
	signBoard(g, PH - 3, 22, RGB(250, 236, 226), RGB(236, 84, 130), RGB(255, 255, 255))
end

THEMES.Redstone = function(g: Ctx)
	local toy = { RGB(214, 70, 64), RGB(64, 120, 206), RGB(244, 196, 60), RGB(76, 168, 92) }
	for _, s in { -1, 1 } do
		local x = s * SPAN
		local y = footY(g, x) - 1
		local k = s > 0 and 2 or 0
		while y < PH do
			k += 1
			local h = math.min(6, PH - y)
			boxCF(g, CFrame.new(x, y + h / 2, 0) * CFrame.Angles(0, math.rad(g.rng:NextNumber(-7, 7)), 0), Vector3.new(PW, h, PW), toy[k % 4 + 1], { name = "ToyBlock" })
			y += h
		end
		-- a toy rocket either side
		local p = (g.frame * CFrame.new(x + s * 12, 0, 3)).Position
		PropKit.Place("Toy", "TY_Rocket", CFrame.new(p.X, g.ground + math.min(0, footY(g, x + s * 12)), p.Z) * (g.frame - g.frame.Position), g.model, nil, 1.1)
	end
	-- a long yellow brick
	box(g, 0, PH + 2, 0, SPAN * 2 + PW + 2, 4, 7, toy[3], { name = "Brick" })
	-- alphabet blocks spelling the biome
	local word = "TOYBOX"
	for k = 1, #word do
		local x = (k - (#word + 1) / 2) * 5.6
		local cube = boxCF(g, CFrame.new(x, PH + 6.6, 0) * CFrame.Angles(0, math.rad(g.rng:NextNumber(-8, 8)), 0), Vector3.new(5, 5, 5), toy[k % 4 + 1], { name = "LetterBlock" })
		for _, face in { Enum.NormalId.Back, Enum.NormalId.Front } do
			local sg = Instance.new("SurfaceGui")
			sg.Face = face
			sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			sg.PixelsPerStud = 24
			sg.LightInfluence = 0.2
			sg.Parent = cube
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.Size = UDim2.fromScale(0.86, 0.86)
			t.Position = UDim2.fromScale(0.07, 0.07)
			t.Font = Enum.Font.FredokaOne
			t.TextScaled = true
			t.Text = string.sub(word, k, k)
			t.TextColor3 = Color3.new(1, 1, 1)
			t.TextStrokeTransparency = 0.2
			t.Parent = sg
		end
	end
	signBoard(g, PH - 3, 22, RGB(250, 246, 236), RGB(64, 120, 206), RGB(255, 255, 255))
end

THEMES.Mirelight = function(g: Ctx)
	local ice = { RGB(170, 214, 238), RGB(150, 200, 232) }
	local snow = RGB(246, 250, 255)
	for _, s in { -1, 1 } do
		local x = s * SPAN
		local y = footY(g, x) - 1
		local k = 0
		while y < PH do
			k += 1
			local h = math.min(5, PH - y)
			box(g, x, y + h / 2, 0, PW - (k % 2) * 0.6, h, PW - (k % 2) * 0.6, ice[k % 2 + 1], { name = "Ice", mat = Enum.Material.SmoothPlastic, refl = 0.12, studs = false })
			y += h
		end
		box(g, x, PH + 0.6, 0, PW + 1, 1.2, PW + 1, snow, { name = "SnowCap" })
		-- ice crystals at the foot
		local p = (g.frame * CFrame.new(x + s * 10, 0, 2)).Position
		PropKit.Place("Ice", "IC_Crystal_Big", CFrame.new(p.X, g.ground + math.min(0, footY(g, x + s * 10)), p.Z) * (g.frame - g.frame.Position) * CFrame.Angles(0, s * 0.5, 0), g.model, nil, 1.1)
	end
	box(g, 0, PH + 2, 0, SPAN * 2 + PW + 2, 4, 6, ice[2], { name = "Lintel", mat = Enum.Material.SmoothPlastic, refl = 0.12, studs = false })
	box(g, 0, PH + 4.6, 0, SPAN * 2 + PW + 3, 1.4, 6.6, snow, { name = "Snow" })
	for k = 1, 16 do
		local h = g.rng:NextNumber(1.5, 4.5)
		box(g, -SPAN - 2 + k * 2.2, PH - h / 2, (if k % 2 == 0 then 2.6 else -2.6), 0.7, h, 0.7, RGB(214, 238, 250), { name = "Icicle", deco = true, studs = false })
	end
	-- a giant glowing snowflake
	local cy = PH + 15
	local core = box(g, 0, cy, 0, 3, 3, 1.4, RGB(170, 232, 255), { name = "Snowflake", mat = Enum.Material.Neon, studs = false })
	light(core, RGB(160, 220, 255), 40, 2)
	for a = 0, 5 do
		local rot = CFrame.new(0, cy, 0) * CFrame.Angles(0, 0, a * math.pi / 3)
		boxCF(g, rot * CFrame.new(0, 5, 0), Vector3.new(1.4, 8, 1), RGB(236, 248, 255), { name = "Snowflake", studs = false })
		for _, side in { -1, 1 } do
			boxCF(g, rot * CFrame.new(side * 1.3, 6.4, 0) * CFrame.Angles(0, 0, side * math.rad(-45)), Vector3.new(0.9, 3.2, 0.9), RGB(200, 236, 255), { name = "Snowflake", deco = true, studs = false })
		end
	end
	signBoard(g, PH - 3, 20, RGB(236, 244, 250), RGB(60, 120, 180), RGB(255, 255, 255))
end

THEMES.Cinder = function(g: Ctx)
	local basalt = { RGB(58, 54, 56), RGB(48, 45, 48), RGB(66, 61, 62) }
	local lava = RGB(255, 112, 30)
	for _, s in { -1, 1 } do
		local x = s * SPAN
		local base = footY(g, x) - 1
		-- a cluster of basalt columns of different heights
		box(g, x, (base + PH) / 2, 0, PW, PH - base, PW, basalt[1], { name = "Basalt" })
		for k, o in { { 3.4, 2.6, 0.8 }, { -3.2, -2.8, 0.6 }, { 2.4, -3.4, 0.45 }, { -3, 3, 0.7 } } do
			local h = (PH - base) * o[3]
			box(g, x + o[1], base + h / 2, o[2], 3, h, 3, basalt[k % 3 + 1], { name = "Basalt" })
		end
		-- glowing cracks
		for k = 1, 3 do
			local h = g.rng:NextNumber(5, 10)
			box(g, x + g.rng:NextNumber(-2.5, 2.5), g.rng:NextNumber(base + h / 2 + 1, PH - h / 2), PW / 2 + 0.05, 0.5, h, 0.3, lava, { name = "Crack", deco = true, studs = false, mat = Enum.Material.Neon })
			box(g, x + g.rng:NextNumber(-2.5, 2.5), g.rng:NextNumber(base + h / 2 + 1, PH - h / 2), -PW / 2 - 0.05, 0.5, h, 0.3, lava, { name = "Crack", deco = true, studs = false, mat = Enum.Material.Neon })
		end
		-- fire brazier on top
		box(g, x, PH + 6.5, 0, 6, 1, 6, basalt[2], { name = "Brazier" })
		local fire = box(g, x, PH + 7.6, 0, 4, 1.2, 4, lava, { name = "Coals", mat = Enum.Material.Neon, studs = false })
		light(fire, RGB(255, 140, 60), 36, 2.5)
		emitter(fire, {
			Texture = VfxTextures.Glow,
			Color = ColorSequence.new(RGB(255, 220, 120), RGB(255, 70, 20)),
			LightEmission = 1,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 0.5) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(0.6, 1.1),
			Speed = NumberRange.new(5, 9),
			SpreadAngle = Vector2.new(12, 12),
			Rate = 26,
		})
	end
	-- obsidian lintel with lava dripping off it
	box(g, 0, PH + 2.5, 0, SPAN * 2 + PW + 2, 5, 6, RGB(30, 26, 34), { name = "Obsidian", refl = 0.1 })
	for k = 1, 8 do
		local h = g.rng:NextNumber(1, 3)
		box(g, g.rng:NextNumber(-SPAN, SPAN), PH - h / 2, (if k % 2 == 0 then 2.8 else -2.8), 0.8, h, 0.8, lava, { name = "Drip", deco = true, studs = false, mat = Enum.Material.Neon })
	end
	-- a little stepped volcano on top, smoking
	for k = 0, 3 do
		local w = 12 - k * 3
		box(g, 0, PH + 5.5 + k * 2.2, 0, w, 2.2, w * 0.6, basalt[k % 3 + 1], { name = "Volcano" })
	end
	local crater = box(g, 0, PH + 14.5, 0, 2.6, 0.6, 1.6, lava, { name = "Crater", mat = Enum.Material.Neon, studs = false })
	emitter(crater, {
		Texture = VfxTextures.Smoke,
		FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
		FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
		Color = ColorSequence.new(RGB(70, 62, 60), RGB(40, 36, 36)),
		LightInfluence = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 9) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(4, 6),
		Speed = NumberRange.new(4, 7),
		SpreadAngle = Vector2.new(10, 10),
		Rate = 4,
	})
	signBoard(g, PH - 3, 22, RGB(40, 36, 40), RGB(255, 150, 70), RGB(60, 20, 10))
end

-- One gateway: `pos` is the land end of the bridge (road level), `inward` points away from the bridge.
function Gateways.Build(kit, model: Instance, pos: Vector3, inward: Vector2, biome: string, other: string, seed: number): number
	local theme = THEMES[biome]
	if not theme then
		return 0
	end
	local before = kit.Count
	local o = Vector3.new(pos.X, pos.Y, pos.Z) + Vector3.new(inward.X, 0, inward.Y) * 6
	local frame = CFrame.lookAt(o, o + Vector3.new(inward.X, 0, inward.Y))
	local g: Ctx = { kit = kit, model = model, frame = frame, ground = pos.Y, rng = Random.new(seed), biome = biome, other = other }
	theme(g)
	return kit.Count - before
end

return Gateways
