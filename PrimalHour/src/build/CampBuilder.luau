-- CampBuilder: one small safe trading camp per biome (Config.Biomes[*].Camp).
-- A log palisade with two entrances, a trader hut (sell cargo), an armory crate (buy
-- weapons), gear locker, campfire, lanterns and a tall beacon you can spot from afar.
-- Dinos never enter or attack inside a camp (BaseService/DinoService use the "Camp" tag).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local BiomesConfig = require(Shared.Config.Biomes)
local WorldShape = require(Shared.Modules.WorldShape)
local VfxEmitters = require(Shared.Modules.VfxEmitters)
local Kit = require(script.Parent.Kit)
local OutpostBuilder = require(script.Parent.OutpostBuilder)
local Part = Kit.Part

local CampBuilder = {}

local WOOD = Color3.fromRGB(104, 78, 52)
local WOOD_DARK = Color3.fromRGB(72, 54, 36)
local CANVAS = Color3.fromRGB(196, 178, 140)
local ORANGE = Color3.fromRGB(255, 122, 26)
local WARM = Color3.fromRGB(255, 196, 120)

local function light(parent: BasePart, range: number, brightness: number, color: Color3?)
	local l = Instance.new("PointLight")
	l.Range = range
	l.Brightness = brightness
	l.Color = color or WARM
	l.Parent = parent
	return l
end

local function lantern(parent: Instance, pos: Vector3)
	Part({ Name = "LanternPole", Size = Vector3.new(0.6, 9, 0.6), CFrame = CFrame.new(pos + Vector3.new(0, 4.5, 0)), Color = WOOD_DARK, Material = Enum.Material.Wood, Parent = parent })
	local glass = Part({ Name = "Lantern", Size = Vector3.new(1.2, 1.6, 1.2), CFrame = CFrame.new(pos + Vector3.new(0, 9.4, 0)), Color = WARM, Material = Enum.Material.Neon, CanCollide = false, Parent = parent })
	light(glass, 20, 1.1)
	VfxEmitters.Glow(glass, 3.2, WARM, { Rate = 0.6 }) -- soft halo around the lamp
end

-- A teepee of logs on a bed of glowing coals (the flames themselves are particles: VfxEmitters.Fire).
function CampBuilder.Campfire(parent: Instance, at: Vector3): Model
	local m = Kit.Model("CampfireLogs", parent)
	Part({ Name = "Coals", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.25, 2.6, 2.6), CFrame = CFrame.new(at + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(255, 96, 24), Material = Enum.Material.Neon, CanCollide = false, CastShadow = false, Parent = m })
	for i = 0, 4 do
		local a = i / 5 * math.pi * 2 + 0.3
		local cf = CFrame.new(at) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.75, 0.75) * CFrame.Angles(math.rad(-50), 0, 0)
		Part({ Name = "Log", Size = Vector3.new(0.45, 2.2, 0.45), CFrame = cf, Color = if i % 2 == 0 then Color3.fromRGB(70, 48, 32) else Color3.fromRGB(52, 38, 28), Material = Enum.Material.Wood, CanCollide = false, Parent = m })
		-- the charred, glowing tip where the logs meet
		Part({ Name = "LogTip", Size = Vector3.new(0.47, 0.35, 0.47), CFrame = cf * CFrame.new(0, 0.95, 0), Color = Color3.fromRGB(255, 110, 30), Material = Enum.Material.Neon, CanCollide = false, CastShadow = false, Parent = m })
	end
	return m
end

-- v122: the fantasy biomes get themed camps (blocky, Plastic with studs) instead of the log palisade
-- (v133: the Magma Fields too)
local function RGB(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local THEMES = {
	TarPits = { -- Candy Land: candy-cane palisade, biscuit floor, gingerbread hut, striped awning, gift boxes
		Posts = { RGB(226, 74, 88), RGB(250, 246, 240) }, Tips = RGB(250, 246, 240), PostMat = Enum.Material.Plastic,
		Ground = RGB(232, 190, 134), GroundMat = Enum.Material.Plastic, Path = RGB(244, 220, 190),
		Wood = RGB(178, 112, 66), WoodDark = RGB(150, 92, 54), Canvas = { RGB(250, 240, 244), RGB(240, 150, 184) },
		Crates = { RGB(240, 170, 196), RGB(176, 226, 204), RGB(250, 222, 130) }, Ribbon = RGB(250, 246, 240),
	},
	Redstone = { -- Toy Box: a wall of stacked toy bricks, play-mat floor, painted wooden hut, ABC crates
		Posts = { RGB(204, 88, 82), RGB(86, 130, 188), RGB(234, 198, 88), RGB(102, 166, 110) }, Tips = nil, PostMat = Enum.Material.Plastic,
		Ground = RGB(238, 230, 210), GroundMat = Enum.Material.Plastic, Path = RGB(224, 192, 142),
		Wood = RGB(224, 192, 142), WoodDark = RGB(196, 160, 112), Canvas = { RGB(204, 88, 82), RGB(234, 198, 88) },
		Crates = { RGB(204, 88, 82), RGB(86, 130, 188), RGB(234, 198, 88), RGB(102, 166, 110) }, Ribbon = RGB(250, 246, 240),
	},
	Mirelight = { -- Ice Age: ice-block palisade with snow caps, packed-snow floor, log hut with a snowy roof
		Posts = { RGB(166, 210, 236), RGB(204, 232, 247) }, Tips = RGB(244, 247, 251), PostMat = Enum.Material.SmoothPlastic,
		Ground = RGB(232, 240, 248), GroundMat = Enum.Material.Plastic, Path = RGB(202, 214, 228),
		Wood = RGB(158, 118, 84), WoodDark = RGB(126, 92, 64), Canvas = { RGB(244, 247, 251), RGB(224, 233, 243) },
		Crates = { RGB(158, 118, 84), RGB(126, 92, 64) }, Ribbon = RGB(244, 247, 251),
	},
	Riverbend = { -- v124 Shipwreck Bay: driftwood-plank stockade lashed with rope, sand floor, red-and-white sailcloth
		Posts = { RGB(150, 104, 66), RGB(132, 92, 58), RGB(168, 120, 78) }, Tips = RGB(214, 186, 126), PostMat = Enum.Material.Plastic,
		Ground = RGB(234, 214, 162), GroundMat = Enum.Material.Plastic, Path = RGB(176, 132, 88),
		Wood = RGB(168, 120, 78), WoodDark = RGB(120, 84, 54), Canvas = { RGB(244, 236, 214), RGB(198, 62, 56) },
		Crates = { RGB(176, 128, 82), RGB(150, 106, 66), RGB(196, 150, 96) }, Ribbon = RGB(70, 70, 76),
	},
	Cinder = { -- v133 Magma Fields: a wall of basalt and red-rock blocks with obsidian caps, ash floor, charred-wood hut, flame-orange sailcloth
		Posts = { RGB(58, 50, 62), RGB(104, 48, 44), RGB(70, 60, 74) }, Tips = RGB(40, 32, 46), PostMat = Enum.Material.Plastic,
		Ground = RGB(108, 96, 104), GroundMat = Enum.Material.Plastic, Path = RGB(128, 116, 122),
		Wood = RGB(116, 84, 62), WoodDark = RGB(80, 58, 46), Canvas = { RGB(250, 150, 60), RGB(70, 60, 74) },
		Crates = { RGB(116, 84, 62), RGB(90, 66, 50), RGB(104, 48, 44) }, Ribbon = RGB(255, 170, 60),
	},
}

local function buildCamp(parent: Instance, biome: string, def)
	local floor = WorldShape.CampFloor(biome)
	if not floor then
		return
	end
	local theme = THEMES[biome]
	local WOOD = if theme then theme.Wood else WOOD
	local WOOD_DARK = if theme then theme.WoodDark else WOOD_DARK
	local CANVAS = if theme then theme.Canvas[1] else CANVAS
	local m = Kit.Model(biome .. "Camp", parent)
	-- real terrain surface (voxels round the pad height up a little); sample a few spots
	local top = -math.huge
	for _, o in { Vector2.zero, Vector2.new(8, 0), Vector2.new(-8, 0), Vector2.new(0, 8), Vector2.new(0, -8) } do
		top = math.max(top, Kit.GroundY(floor.X + o.X, floor.Z + o.Y))
	end
	local c = Vector3.new(floor.X, top + 0.3, floor.Z)
	local radius = BiomesConfig.CampRadius
	local wallR = radius - 3
	local accent = def.MapColor

	-- ground: packed dirt disc + plank paths (themed camps: a studded block floor + a block path)
	local disc
	if theme then
		disc = Part({ Name = "Ground", Size = Vector3.new(wallR * 2 + 2, 1, wallR * 2 + 2), CFrame = CFrame.new(c + Vector3.new(0, -0.35, 0)), Color = theme.Ground, Material = theme.GroundMat, TopSurface = Enum.SurfaceType.Studs, Parent = m })
		Part({ Name = "Path", Size = Vector3.new(wallR * 2 + 10, 0.4, 6), CFrame = CFrame.new(c + Vector3.new(0, 0.25, 0)), Color = theme.Path, Material = Enum.Material.Plastic, TopSurface = Enum.SurfaceType.Studs, Parent = m })
	else
		disc = Part({ Name = "Ground", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, wallR * 2 + 2, wallR * 2 + 2), CFrame = CFrame.new(c + Vector3.new(0, -0.35, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(110, 92, 70), Material = Enum.Material.Ground, Parent = m })
		Part({ Name = "Path", Size = Vector3.new(wallR * 2 + 10, 0.3, 6), CFrame = CFrame.new(c + Vector3.new(0, 0.2, 0)), Color = WOOD, Material = Enum.Material.WoodPlanks, Parent = m })
	end
	disc:SetAttribute("CampFloor", true)

	-- palisade with east + west entrances
	local logs = Kit.Model("Palisade", m)
	local count = math.floor(2 * math.pi * wallR / 2.1)
	for i = 0, count - 1 do
		local a = i / count * math.pi * 2
		local nearEntrance = math.abs(math.cos(a)) > 0.975
		if not nearEntrance then
			local h = 10 + (i % 3) * 0.8
			local p = c + Vector3.new(math.cos(a) * wallR, h / 2 - 1.5, math.sin(a) * wallR)
			if theme then
				-- square blocky posts: candy canes (banded), toy bricks (stacked) or ice blocks
				local cf = CFrame.new(p) * CFrame.Angles(0, -a, 0)
				local bands = if biome == "TarPits" then 6 elseif biome == "Redstone" then 4 else 2
				local bh = h / bands
				for k = 0, bands - 1 do
					local col = theme.Posts[(i + k) % #theme.Posts + 1]
					local b = Part({ Name = "Post", Size = Vector3.new(2.1, bh, 2.1), CFrame = cf * CFrame.new(0, -h / 2 + bh * (k + 0.5), 0), Color = col, Material = theme.PostMat, Parent = logs })
					b.TopSurface = if theme.PostMat == Enum.Material.Plastic then Enum.SurfaceType.Studs else Enum.SurfaceType.Smooth
					if biome == "Mirelight" then
						b.Reflectance = 0.08
					end
				end
				if theme.Tips then
					local tip = Part({ Name = "Tip", Size = Vector3.new(2.3, 0.8, 2.3), CFrame = cf * CFrame.new(0, h / 2 + 0.4, 0), Color = theme.Tips, Material = Enum.Material.Plastic, CanCollide = false, Parent = logs })
					tip.TopSurface = Enum.SurfaceType.Studs
				end
			else
				Part({ Name = "Log", Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, 1.9, 1.9), CFrame = CFrame.new(p) * CFrame.Angles(0, 0, math.rad(90)), Color = if i % 2 == 0 then WOOD else WOOD_DARK, Material = Enum.Material.Wood, Parent = logs })
				-- sharpened tip
				Part({ Name = "Tip", ClassName = "WedgePart", Size = Vector3.new(1.7, 1.4, 1.7), CFrame = CFrame.new(p + Vector3.new(0, h / 2 + 0.7, 0)) * CFrame.Angles(0, -a, 0), Color = WOOD_DARK, Material = Enum.Material.Wood, CanCollide = false, Parent = logs })
			end
		end
	end
	-- entrance gateposts with torches
	for _, side in { -1, 1 } do
		for _, s2 in { -1, 1 } do
			local p = c + Vector3.new(side * wallR, 6, s2 * 5.2)
			Part({ Name = "GatePost", Size = Vector3.new(2.2, 14, 2.2), CFrame = CFrame.new(p), Color = WOOD_DARK, Material = Enum.Material.Wood, Parent = m })
			local torch = Part({ Name = "Torch", Shape = Enum.PartType.Ball, Size = Vector3.new(0.7, 0.7, 0.7), CFrame = CFrame.new(p + Vector3.new(0, 7.5, 0)), Color = Color3.fromRGB(255, 140, 40), Material = Enum.Material.Neon, CanCollide = false, Parent = m })
			VfxEmitters.Fire(torch, 1, nil, { NoSmoke = true, Rate = 0.8 })
		end
		Part({ Name = "GateBeam", Size = Vector3.new(2, 1.6, 12.6), CFrame = CFrame.new(c + Vector3.new(side * wallR, 12.6, 0)), Color = WOOD, Material = Enum.Material.Wood, Parent = m })
	end
	local sign = Part({ Name = "Sign", Size = Vector3.new(0.4, 2.4, 11), CFrame = CFrame.new(c + Vector3.new(wallR + 1.3, 10.4, 0)), Color = WOOD_DARK, Material = Enum.Material.Wood, Parent = m })
	Kit.Sign(sign, Enum.NormalId.Right, string.upper(def.DisplayName) .. " CAMP", ORANGE, Color3.fromRGB(40, 30, 20))
	local sign2 = Part({ Name = "Sign", Size = Vector3.new(0.4, 2.4, 11), CFrame = CFrame.new(c + Vector3.new(-wallR - 1.3, 10.4, 0)), Color = WOOD_DARK, Material = Enum.Material.Wood, Parent = m })
	Kit.Sign(sign2, Enum.NormalId.Left, string.upper(def.DisplayName) .. " CAMP", ORANGE, Color3.fromRGB(40, 30, 20))

	-- trader hut (north side) with a canvas roof
	local hut = c + Vector3.new(0, 0, -11)
	Part({ Name = "HutDeck", Size = Vector3.new(18, 0.8, 10), CFrame = CFrame.new(hut + Vector3.new(0, 0.4, 0)), Color = WOOD, Material = Enum.Material.WoodPlanks, Parent = m })
	for _, o in { Vector3.new(-8.5, 0, -4.5), Vector3.new(8.5, 0, -4.5), Vector3.new(-8.5, 0, 4.5), Vector3.new(8.5, 0, 4.5) } do
		Part({ Name = "HutPost", Size = Vector3.new(0.9, 10, 0.9), CFrame = CFrame.new(hut + o + Vector3.new(0, 5, 0)), Color = WOOD_DARK, Material = Enum.Material.Wood, Parent = m })
	end
	Part({ Name = "HutBack", Size = Vector3.new(18, 9, 0.6), CFrame = CFrame.new(hut + Vector3.new(0, 4.5, -4.6)), Color = WOOD, Material = Enum.Material.WoodPlanks, Parent = m })
	for _, side in { -1, 1 } do
		Part({ Name = "Canvas", Size = Vector3.new(20, 0.3, 6.4), CFrame = CFrame.new(hut + Vector3.new(0, 11, side * 2.6)) * CFrame.Angles(math.rad(side * 22), 0, 0), Color = if side < 0 then CANVAS else accent, Material = Enum.Material.Fabric, Parent = m })
	end
	local hutLamp = Part({ Name = "HutLamp", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(hut + Vector3.new(0, 9, 0)), Color = WARM, Material = Enum.Material.Neon, CanCollide = false, Parent = m })
	light(hutLamp, 20, 1.4)
	OutpostBuilder.Terminal(m, hut + Vector3.new(-4, 0.8, -2.5), Vector3.new(0, 0, 1), "Trader", "TRADER")
	OutpostBuilder.Terminal(m, hut + Vector3.new(4, 0.8, -2.5), Vector3.new(0, 0, 1), "Armory", "ARMORY")

	-- gear locker (south side)
	OutpostBuilder.Terminal(m, c + Vector3.new(0, 0, 13), Vector3.new(0, 0, -1), "Gear", "GEAR")
	Part({ Name = "Locker", Size = Vector3.new(8, 7, 2), CFrame = CFrame.new(c + Vector3.new(0, 3.5, 15.2)), Color = Color3.fromRGB(70, 78, 60), Material = Enum.Material.Metal, Parent = m })

	-- campfire
	local fireBase = Part({ Name = "FirePit", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.8, 5, 5), CFrame = CFrame.new(c + Vector3.new(-9, 0.4, 5)) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(60, 58, 56), Material = Enum.Material.Slate, Parent = m })
	local flame = Part({ Name = "Flame", Size = Vector3.new(2, 0.4, 2), CFrame = CFrame.new(c + Vector3.new(-9, 1.2, 5)), Transparency = 1, CanCollide = false, Parent = m })
	CampBuilder.Campfire(m, c + Vector3.new(-9, 0.8, 5))
	VfxEmitters.Fire(flame, 1.6, nil, { Volume = true }) -- the campfire: flames, embers and a thin smoke trail
	light(flame, 20, 1.15, Color3.fromRGB(255, 150, 74)) -- v145: warm, not a floodlight (was 24 / 2)
	for i = 1, 3 do
		local a = i / 3 * math.pi * 2
		Part({ Name = "Bench", Size = Vector3.new(5, 1, 1.4), CFrame = CFrame.new(c + Vector3.new(-9 + math.cos(a) * 5, 0.9, 5 + math.sin(a) * 5)) * CFrame.Angles(0, -a + math.pi / 2, 0), Color = WOOD, Material = Enum.Material.Wood, Parent = m })
	end
	_ = fireBase

	-- crates, lanterns, flag + far-visible beacon
	local rng = Random.new(#biome * 31)
	for _ = 1, 5 do
		local s = rng:NextNumber(2.4, 3.6)
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(12, wallR - 4)
		local p = c + Vector3.new(math.cos(a) * r, s / 2, math.sin(a) * r)
		if math.abs(p.Z - c.Z) > 7 then
			Part({ Name = "Crate", Size = Vector3.new(s, s, s), CFrame = CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, 1.5), 0), Color = Color3.fromRGB(110, 96, 60), Material = Enum.Material.WoodPlanks, Parent = m })
		end
	end
	for _, o in { Vector3.new(12, 0, 12), Vector3.new(-12, 0, -12), Vector3.new(12, 0, -12), Vector3.new(-14, 0, 12) } do
		lantern(m, c + o)
	end
	Part({ Name = "FlagPole", Size = Vector3.new(0.6, 36, 0.6), CFrame = CFrame.new(c + Vector3.new(10, 18, 7)), Color = Color3.fromRGB(150, 150, 150), Material = Enum.Material.Metal, Parent = m })
	Part({ Name = "Flag", Size = Vector3.new(0.2, 4, 7), CFrame = CFrame.new(c + Vector3.new(10, 33.5, 10.5)), Color = accent, Material = Enum.Material.Fabric, Parent = m })
	local beacon = Part({ Name = "Beacon", Shape = Enum.PartType.Ball, Size = Vector3.new(2.2, 2.2, 2.2), CFrame = CFrame.new(c + Vector3.new(10, 37, 7)), Color = ORANGE, Material = Enum.Material.Neon, Parent = m })
	light(beacon, 30, 1.5, ORANGE)

	if theme then
		-- blocky pass: wood / planks / fabric / slate become studded Plastic in the theme's colours,
		-- crates become gift boxes (Candy), ABC blocks (Toy) or snow-capped boxes (Ice)
		local k = 0
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				local mat = p.Material
				if mat == Enum.Material.Wood or mat == Enum.Material.WoodPlanks or mat == Enum.Material.Fabric or mat == Enum.Material.Slate then
					p.Material = Enum.Material.Plastic
					p.TopSurface = Enum.SurfaceType.Studs
				end
				-- blocks only: round logs, the fire pit and the beacon become blocks
				if p:IsA("Part") and p.Shape ~= Enum.PartType.Block then
					p.Shape = Enum.PartType.Block
				end
				-- the metal locker and trader terminal become painted blocks; dark bits take the theme's wood
				if p.Name == "Locker" or (p.Name == "Body" and p.Parent and p.Parent.Name == "TraderTerminal") then
					p.Material = Enum.Material.Plastic
					p.TopSurface = Enum.SurfaceType.Studs
					p.Color = if p.Name == "Locker" then theme.Crates[1] else theme.WoodDark
				elseif mat == Enum.Material.Metal or mat == Enum.Material.DiamondPlate or mat == Enum.Material.CorrodedMetal then
					-- no old grey metal in the fantasy camps (flag pole, armory terminal...)
					p.Material = Enum.Material.Plastic
					p.TopSurface = Enum.SurfaceType.Studs
					p.Color = theme.WoodDark
				elseif p.Name == "FirePit" then
					p.Color = theme.Path
				elseif p.Name == "Log" or p.Name == "LanternPole" then
					p.Color = theme.WoodDark
				end
				if p.Name == "Canvas" then
					k += 1
					p.Color = theme.Canvas[k % 2 + 1]
				elseif p.Name == "Crate" then
					k += 1
					p.Color = theme.Crates[k % #theme.Crates + 1]
					p.Material = Enum.Material.Plastic
					p.TopSurface = Enum.SurfaceType.Studs
					local s = p.Size
					Part({ Name = "Ribbon", Size = Vector3.new(s.X + 0.1, s.Y + 0.1, s.Z * 0.18), CFrame = p.CFrame, Color = theme.Ribbon, Material = Enum.Material.Plastic, CanCollide = false, Parent = m })
					if biome ~= "Redstone" then
						Part({ Name = "Ribbon", Size = Vector3.new(s.X * 0.18, s.Y + 0.1, s.Z + 0.1), CFrame = p.CFrame, Color = theme.Ribbon, Material = Enum.Material.Plastic, CanCollide = false, Parent = m })
					end
				elseif p.Name == "Flag" then
					p.Color = theme.Canvas[2]
				end
			end
		end
	end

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
