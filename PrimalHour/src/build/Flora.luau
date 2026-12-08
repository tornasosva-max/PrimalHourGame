-- Flora: stylized prehistoric plants and rocks built from parts.
-- Every builder takes (parent, groundPosition, rng) and returns the model.

local CollectionService = game:GetService("CollectionService")

local Kit = require(script.Parent.Kit)
local VfxEmitters = require(game:GetService("ReplicatedStorage").Shared.Modules.VfxEmitters)
local VfxTextures = require(game:GetService("ReplicatedStorage").Shared.Config.VfxTextures)
local Part, Beam = Kit.Part, Kit.Beam

local Flora = {}

local BARK = Color3.fromRGB(92, 66, 44)
local BARK_DARK = Color3.fromRGB(64, 48, 34)

local function shade(base: Color3, rng: Random, amount: number): Color3
	local f = 1 + rng:NextNumber(-amount, amount)
	return Color3.new(math.clamp(base.R * f, 0, 1), math.clamp(base.G * f, 0, 1), math.clamp(base.B * f, 0, 1))
end

local function frond(parent: Instance, base: Vector3, yaw: number, tilt: number, length: number, width: number, color: Color3)
	-- A flat wedge-like leaf leaning outward from base.
	local cf = CFrame.new(base) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(-tilt, 0, 0)
	Part({
		Name = "Frond",
		Size = Vector3.new(width, 0.25, length),
		CFrame = cf * CFrame.new(0, 0, -length / 2),
		Color = color,
		Material = Enum.Material.Grass,
		CanCollide = false,
		CastShadow = true,
		Parent = parent,
	})
end

-- Foliage palettes: several greens per tree so a canopy reads as many leaf masses, not one blob.
local CANOPY_GREENS = { Color3.fromRGB(46, 92, 38), Color3.fromRGB(58, 108, 44), Color3.fromRGB(72, 122, 50), Color3.fromRGB(88, 136, 58) }
local CONIFER_GREENS = { Color3.fromRGB(34, 74, 44), Color3.fromRGB(44, 86, 50), Color3.fromRGB(56, 98, 56) }

-- An irregular low-poly clump of leaves: overlapping tilted blocks, darker at the bottom and
-- lighter on top (fakes sunlight), with a couple of drooping leaf tips at the edge.
local function leafClump(parent: Instance, center: Vector3, radius: number, rng: Random, palette: { Color3 }, flat: number?)
	local f = flat or 0.55
	local n = rng:NextInteger(5, 7)
	for i = 1, n do
		local a = (i / n) * math.pi * 2 + rng:NextNumber(-0.4, 0.4)
		local r = if i == 1 then 0 else radius * rng:NextNumber(0.35, 0.7)
		local dy = rng:NextNumber(-0.35, 0.45) * radius * f
		local s = radius * rng:NextNumber(0.75, 1.1) * (if i == 1 then 1.25 else 1)
		local light = math.clamp((dy / (radius * f) + 0.35) / 0.8, 0, 1) -- 0 bottom .. 1 top
		local base = palette[math.clamp(1 + math.floor(light * #palette + rng:NextNumber(-0.6, 0.6)), 1, #palette)]
		Part({
			Name = "Leaves",
			Size = Vector3.new(s, s * f, s * rng:NextNumber(0.8, 1.1)),
			CFrame = CFrame.new(center + Vector3.new(math.cos(a) * r, dy, math.sin(a) * r)) * CFrame.Angles(rng:NextNumber(-0.35, 0.35), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-0.35, 0.35)),
			Color = shade(base, rng, 0.06),
			Material = Enum.Material.LeafyGrass,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
	end
	-- drooping tips
	for _ = 1, 2 do
		local a = rng:NextNumber(0, math.pi * 2)
		local p = center + Vector3.new(math.cos(a) * radius * 0.95, -radius * f * 0.35, math.sin(a) * radius * 0.95)
		Part({
			ClassName = "WedgePart",
			Name = "LeafTip",
			Size = Vector3.new(radius * 0.7, radius * 0.5, radius * 0.6),
			CFrame = CFrame.lookAt(p, p + Vector3.new(math.cos(a), 0, math.sin(a))) * CFrame.Angles(0, math.pi, 0),
			Color = shade(palette[1], rng, 0.08),
			Material = Enum.Material.LeafyGrass,
			CanCollide = false,
			CanQuery = false,
			Parent = parent,
		})
	end
end

-- Broadleaf jungle tree: tapered, slightly leaning trunk on buttress roots, forked branches
-- each ending in a leaf clump, a crown clump on top and hanging vines.
function Flora.CanopyTree(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("CanopyTree", parent)
	local height = rng:NextNumber(36, 62)
	local width = rng:NextNumber(3.2, 5.2)
	local bark = shade(BARK, rng, 0.12)
	local lean = Vector3.new(rng:NextNumber(-4, 4), 0, rng:NextNumber(-4, 4))
	local mid = ground + Vector3.new(0, height * 0.5, 0) + lean * 0.4
	local top = ground + Vector3.new(0, height, 0) + lean
	Beam(ground - Vector3.new(0, 3, 0), mid, width, { Name = "Trunk", Color = bark, Material = Enum.Material.Wood, Parent = m })
	Beam(mid - Vector3.new(0, 0.5, 0), top, width * 0.72, { Name = "Trunk", Color = bark, Material = Enum.Material.Wood, Parent = m })
	-- buttress roots: flattened fins that flare into the ground
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local foot = ground + dir * width * 1.8 - Vector3.new(0, 0.6, 0)
		Kit.Plank(foot, ground + dir * width * 0.3 + Vector3.new(0, height * 0.1, 0), width * 0.35, width * 0.7, { Name = "Root", Color = BARK_DARK, Material = Enum.Material.Wood, Parent = m })
	end
	-- branches with leaf clumps
	local branches = rng:NextInteger(3, 5)
	for i = 1, branches do
		local a = i / branches * math.pi * 2 + rng:NextNumber(-0.4, 0.4)
		local from = ground:Lerp(top, rng:NextNumber(0.62, 0.85))
		local reach = rng:NextNumber(9, 15)
		local tip = from + Vector3.new(math.cos(a) * reach, rng:NextNumber(5, 10), math.sin(a) * reach)
		Beam(from, tip, width * 0.32, { Name = "Branch", Color = bark, Material = Enum.Material.Wood, CanCollide = false, Parent = m })
		leafClump(m, tip + Vector3.new(0, 1.5, 0), rng:NextNumber(7, 10), rng, CANOPY_GREENS)
		-- a vine hanging from the branch
		if rng:NextNumber() < 0.6 then
			local vineTop = from:Lerp(tip, rng:NextNumber(0.4, 0.8))
			local len = rng:NextNumber(8, 16)
			Part({ Name = "Vine", Size = Vector3.new(0.25, len, 0.25), CFrame = CFrame.new(vineTop - Vector3.new(0, len / 2, 0)), Color = Color3.fromRGB(64, 96, 44), Material = Enum.Material.LeafyGrass, CanCollide = false, CanQuery = false, CastShadow = false, Parent = m })
		end
	end
	leafClump(m, top + Vector3.new(0, 3, 0), rng:NextNumber(9, 12), rng, CANOPY_GREENS)
	return m
end

-- Monkey-puzzle conifer: tall straight trunk with whorls of up-curving branches tipped with
-- needle brushes, forming a flat umbrella crown. Very "prehistoric".
function Flora.Araucaria(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("Araucaria", parent)
	local height = rng:NextNumber(48, 78)
	local width = rng:NextNumber(2.4, 3.6)
	local top = ground + Vector3.new(0, height, 0)
	local bark = shade(Color3.fromRGB(104, 84, 68), rng, 0.1)
	Beam(ground - Vector3.new(0, 2, 0), top, width, { Name = "Trunk", Color = bark, Material = Enum.Material.Wood, Parent = m })
	-- bark rings
	for k = 1, 3 do
		Beam(ground + Vector3.new(0, k * height * 0.18, 0), ground + Vector3.new(0, k * height * 0.18 + 0.6, 0), width + 0.3, { Name = "BarkRing", Color = shade(bark, rng, 0.15), Material = Enum.Material.Wood, CanCollide = false, Parent = m })
	end
	for tier = 0, 1 do
		local y = height * (0.78 + tier * 0.12)
		local n = 5
		local reach = (if tier == 0 then 13 else 9) * rng:NextNumber(0.85, 1.15)
		for i = 1, n do
			local a = i / n * math.pi * 2 + tier * 0.6 + rng:NextNumber(-0.2, 0.2)
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			local from = ground + Vector3.new(0, y, 0)
			local elbow = from + dir * reach * 0.7 - Vector3.new(0, 1.5, 0)
			local tip = from + dir * reach + Vector3.new(0, 2.5, 0)
			Beam(from, elbow, 0.9, { Name = "Branch", Color = bark, Material = Enum.Material.Wood, CanCollide = false, Parent = m })
			Beam(elbow, tip, 0.7, { Name = "Branch", Color = bark, Material = Enum.Material.Wood, CanCollide = false, Parent = m })
			-- needle brush along the outer half of the branch
			local brushMid = elbow:Lerp(tip, 0.5) + Vector3.new(0, 0.6, 0)
			Part({
				Name = "Needles",
				Size = Vector3.new(3.2, 2.2, reach * 0.65),
				CFrame = CFrame.lookAt(brushMid, brushMid + (tip - elbow)),
				Color = shade(CONIFER_GREENS[rng:NextInteger(1, #CONIFER_GREENS)], rng, 0.08),
				Material = Enum.Material.LeafyGrass,
				CanCollide = false,
				CanQuery = false,
				Parent = m,
			})
			Part({
				ClassName = "WedgePart",
				Name = "NeedleTip",
				Size = Vector3.new(3, 2.6, 2.6),
				CFrame = CFrame.lookAt(tip + Vector3.new(0, 1.2, 0), tip + Vector3.new(0, 1.2, 0) - dir),
				Color = shade(CONIFER_GREENS[#CONIFER_GREENS], rng, 0.08),
				Material = Enum.Material.LeafyGrass,
				CanCollide = false,
				CanQuery = false,
				Parent = m,
			})
		end
	end
	leafClump(m, top + Vector3.new(0, 1.5, 0), rng:NextNumber(7, 9), rng, CONIFER_GREENS, 0.45)
	return m
end

-- Tree fern: thin shaggy trunk with a crown of long arching fronds.
function Flora.TreeFern(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("TreeFern", parent)
	local h = rng:NextNumber(8, 15)
	local top = ground + Vector3.new(rng:NextNumber(-1.5, 1.5), h, rng:NextNumber(-1.5, 1.5))
	Beam(ground - Vector3.new(0, 1, 0), top, rng:NextNumber(1.2, 1.8), { Name = "Trunk", Color = Color3.fromRGB(76, 58, 42), Material = Enum.Material.Fabric, Parent = m })
	local count = rng:NextInteger(9, 12)
	for i = 1, count do
		local a = i / count * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
		local color = shade(Color3.fromRGB(70, 128, 52), rng, 0.15)
		local len = rng:NextNumber(5, 7)
		-- inner half rises, outer half droops
		-- (frond tilt: negative = rises, positive = droops)
		local rise = math.rad(rng:NextNumber(18, 32))
		frond(m, top, a, -rise, len, 1.8, color)
		local dir = Vector3.new(-math.sin(a), 0, -math.cos(a))
		local elbow = top + dir * len * math.cos(rise) + Vector3.new(0, len * math.sin(rise), 0)
		frond(m, elbow, a, math.rad(rng:NextNumber(30, 50)), len * 0.9, 1.5, shade(color, rng, 0.1))
	end
	return m
end

function Flora.Cycad(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("Cycad", parent)
	local h = rng:NextNumber(4, 10)
	local top = ground + Vector3.new(0, h, 0)
	Beam(ground - Vector3.new(0, 1, 0), top, rng:NextNumber(2, 3), { Name = "Trunk", Color = Color3.fromRGB(110, 86, 52), Material = Enum.Material.Slate, Parent = m })
	local color = Color3.fromRGB(78, 128, 50)
	local count = rng:NextInteger(9, 13)
	for i = 1, count do
		frond(m, top, i / count * math.pi * 2, math.rad(rng:NextNumber(-30, 10)), rng:NextNumber(6, 10), 1.2, shade(color, rng, 0.15))
	end
	return m
end

function Flora.Fern(parent: Instance, ground: Vector3, rng: Random, scale: number?): Model
	local m = Kit.Model("Fern", parent)
	local s = scale or rng:NextNumber(0.8, 1.6)
	local color = Color3.fromRGB(70, 138, 58)
	local count = rng:NextInteger(7, 10)
	for i = 1, count do
		frond(m, ground + Vector3.new(0, 0.3, 0), i / count * math.pi * 2 + rng:NextNumber(-0.2, 0.2), math.rad(rng:NextNumber(35, 60)), 7 * s, 1.6 * s, shade(color, rng, 0.2))
	end
	return m
end

-- Tall grass tuft: a few thin blades leaning out from one spot.
function Flora.GrassTuft(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("GrassTuft", parent)
	local base = Color3.fromRGB(96, 142, 58)
	for i = 1, rng:NextInteger(5, 8) do
		local a = rng:NextNumber(0, math.pi * 2)
		local h = rng:NextNumber(1.6, 3.4)
		local lean = rng:NextNumber(0.15, 0.5)
		Part({
			ClassName = "WedgePart",
			Name = "Blade",
			Size = Vector3.new(0.12, h, rng:NextNumber(0.35, 0.6)),
			CFrame = CFrame.new(ground + Vector3.new(math.cos(a) * 0.4, h / 2 - 0.2, math.sin(a) * 0.4)) * CFrame.Angles(0, a + i, 0) * CFrame.Angles(lean, 0, 0),
			Color = shade(base, rng, 0.2),
			Material = Enum.Material.LeafyGrass,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = m,
		})
	end
	return m
end

-- A patch of small flowers (early angiosperms: magnolia-like whites, pinks, yellows).
function Flora.Flowers(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("Flowers", parent)
	-- (no white: white flower heads read as eggs next to nests)
	local colors = { Color3.fromRGB(235, 95, 70), Color3.fromRGB(236, 150, 180), Color3.fromRGB(245, 205, 70), Color3.fromRGB(200, 120, 220) }
	local c = colors[rng:NextInteger(1, #colors)]
	for _ = 1, rng:NextInteger(4, 8) do
		local p = ground + Vector3.new(rng:NextNumber(-2.5, 2.5), 0, rng:NextNumber(-2.5, 2.5))
		local h = rng:NextNumber(0.8, 1.8)
		Part({ Name = "Stem", Size = Vector3.new(0.12, h, 0.12), CFrame = CFrame.new(p + Vector3.new(0, h / 2, 0)), Color = Color3.fromRGB(70, 120, 50), Material = Enum.Material.Grass, CanCollide = false, CanQuery = false, CastShadow = false, Parent = m })
		Part({ Name = "Bloom", Shape = Enum.PartType.Ball, Size = Vector3.new(0.7, 0.45, 0.7), CFrame = CFrame.new(p + Vector3.new(0, h, 0)), Color = shade(c, rng, 0.08), Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false, CastShadow = false, Parent = m })
	end
	return m
end

function Flora.Reeds(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("Reeds", parent)
	for _ = 1, rng:NextInteger(6, 10) do
		local base = ground + Vector3.new(rng:NextNumber(-2, 2), -0.5, rng:NextNumber(-2, 2))
		local tip = base + Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(5, 9), rng:NextNumber(-1, 1))
		Beam(base, tip, 0.25, { Name = "Reed", Color = Color3.fromRGB(128, 140, 70), Material = Enum.Material.Grass, CanCollide = false, Parent = m })
		Part({ Name = "Head", Size = Vector3.new(0.5, 1.4, 0.5), CFrame = CFrame.new(tip), Color = Color3.fromRGB(98, 70, 44), CanCollide = false, Parent = m })
	end
	return m
end

function Flora.DeadTree(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("DeadTree", parent)
	local h = rng:NextNumber(12, 24)
	local top = ground + Vector3.new(rng:NextNumber(-2, 2), h, rng:NextNumber(-2, 2))
	local color = Color3.fromRGB(70, 64, 60)
	Beam(ground - Vector3.new(0, 1, 0), top, rng:NextNumber(1.2, 2.2), { Name = "Trunk", Color = color, Material = Enum.Material.Wood, Parent = m })
	for _ = 1, rng:NextInteger(2, 4) do
		local from = ground:Lerp(top, rng:NextNumber(0.4, 0.9))
		local a = rng:NextNumber(0, math.pi * 2)
		local to = from + Vector3.new(math.cos(a) * rng:NextNumber(3, 7), rng:NextNumber(2, 5), math.sin(a) * rng:NextNumber(3, 7))
		Beam(from, to, 0.6, { Name = "Branch", Color = color, Material = Enum.Material.Wood, CanCollide = false, Parent = m })
	end
	return m
end

function Flora.Cypress(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("Cypress", parent)
	local h = rng:NextNumber(26, 44)
	-- Flared base: stacked cylinders shrinking upward
	for i = 0, 3 do
		local w = 7 - i * 1.4
		Beam(ground + Vector3.new(0, i * 2 - 1.5, 0), ground + Vector3.new(0, i * 2 + 0.6, 0), w, { Name = "Flare", Color = Color3.fromRGB(80, 70, 58), Material = Enum.Material.Wood, Parent = m })
	end
	local top = ground + Vector3.new(0, h, 0)
	Beam(ground, top, 2.4, { Name = "Trunk", Color = Color3.fromRGB(84, 72, 60), Material = Enum.Material.Wood, Parent = m })
	local swamp = { Color3.fromRGB(46, 70, 50), Color3.fromRGB(58, 84, 58), Color3.fromRGB(72, 96, 64) }
	for k = 1, 3 do
		local pos = top + Vector3.new(rng:NextNumber(-6, 6), rng:NextNumber(-4, 2) - (k - 1) * 3, rng:NextNumber(-6, 6))
		Beam(top - Vector3.new(0, 4 + k * 3, 0), pos, 0.9, { Name = "Branch", Color = Color3.fromRGB(84, 72, 60), Material = Enum.Material.Wood, CanCollide = false, Parent = m })
		leafClump(m, pos, rng:NextNumber(7, 9), rng, swamp, 0.4)
		-- hanging moss
		for _ = 1, 3 do
			local mp = pos + Vector3.new(rng:NextNumber(-6, 6), -5, rng:NextNumber(-6, 6))
			Part({ Name = "Moss", Size = Vector3.new(0.4, rng:NextNumber(4, 9), 0.4), CFrame = CFrame.new(mp), Color = Color3.fromRGB(110, 124, 84), Material = Enum.Material.Fabric, CanCollide = false, CastShadow = false, Parent = m })
		end
	end
	return m
end

-- Bioluminescent fungus: tagged so the client turns the glow on at dusk/night.
function Flora.GlowFungus(parent: Instance, ground: Vector3, rng: Random, scale: number?): Model
	local m = Kit.Model("GlowFungus", parent)
	local s = scale or rng:NextNumber(0.8, 2)
	local glow = if rng:NextNumber() > 0.5 then Color3.fromRGB(80, 255, 220) else Color3.fromRGB(150, 120, 255)
	for _ = 1, rng:NextInteger(2, 4) do
		local base = ground + Vector3.new(rng:NextNumber(-2, 2) * s, 0, rng:NextNumber(-2, 2) * s)
		local h = rng:NextNumber(1.5, 4) * s
		Beam(base - Vector3.new(0, 0.5, 0), base + Vector3.new(0, h, 0), 0.5 * s, { Name = "Stalk", Color = Color3.fromRGB(200, 200, 180), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })
		local cap = Part({
			Name = "Cap",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(2.6, 1, 2.6) * s,
			CFrame = CFrame.new(base + Vector3.new(0, h, 0)),
			Color = glow,
			Material = Enum.Material.Neon,
			Transparency = 0.6, -- the client lowers this at night
			CanCollide = false,
			CastShadow = false,
			Parent = m,
		})
		CollectionService:AddTag(cap, "Bioluminescent")
	end
	local light = Instance.new("PointLight")
	light.Color = glow
	light.Range = 14 * s
	light.Brightness = 0 -- the client raises this at night
	light.Shadows = false
	light.Parent = m:FindFirstChild("Cap")
	return m
end

-- Low-poly rock: a tilted, half-buried main block with a couple of smaller chunks leaning on it
-- and a moss cap on green biomes. Returns the main block.
function Flora.Boulder(parent: Instance, ground: Vector3, rng: Random, color: Color3?, material: Enum.Material?): BasePart
	local s = rng:NextNumber(4, 11)
	local c = color or Color3.fromRGB(112, 106, 98)
	local mat = material or Enum.Material.Rock
	local main = Part({
		Name = "Boulder",
		Size = Vector3.new(s * rng:NextNumber(0.9, 1.3), s * rng:NextNumber(0.55, 0.85), s),
		CFrame = CFrame.new(ground + Vector3.new(0, s * 0.15, 0)) * CFrame.Angles(rng:NextNumber(-0.35, 0.35), rng:NextNumber(0, 6.28), rng:NextNumber(-0.35, 0.35)),
		Color = shade(c, rng, 0.06),
		Material = mat,
		Parent = parent,
	})
	for _ = 1, rng:NextInteger(1, 3) do
		local k = rng:NextNumber(0.35, 0.6)
		local a = rng:NextNumber(0, 6.28)
		Part({
			ClassName = if rng:NextNumber() < 0.5 then "WedgePart" else "Part",
			Name = "RockChunk",
			Size = Vector3.new(s * k, s * k * 0.8, s * k * rng:NextNumber(0.8, 1.2)),
			CFrame = CFrame.new(ground + Vector3.new(math.cos(a) * s * 0.55, s * k * 0.2, math.sin(a) * s * 0.55)) * CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 6.28), rng:NextNumber(-0.5, 0.5)),
			Color = shade(c, rng, 0.1),
			Material = mat,
			Parent = parent,
		})
	end
	if not color and rng:NextNumber() < 0.55 then
		Part({
			Name = "Moss",
			Size = Vector3.new(main.Size.X * 0.8, 0.5, main.Size.Z * 0.7),
			CFrame = main.CFrame * CFrame.new(0, main.Size.Y / 2, 0),
			Color = Color3.fromRGB(78, 112, 52),
			Material = Enum.Material.LeafyGrass,
			CanCollide = false,
			Parent = parent,
		})
	end
	return main
end

function Flora.Obsidian(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("Obsidian", parent)
	for _ = 1, rng:NextInteger(3, 6) do
		local h = rng:NextNumber(3, 11)
		Part({
			ClassName = "WedgePart",
			Name = "Shard",
			Size = Vector3.new(rng:NextNumber(1, 2.5), h, rng:NextNumber(1.5, 3)),
			CFrame = CFrame.new(ground + Vector3.new(rng:NextNumber(-3, 3), h / 2 - 0.5, rng:NextNumber(-3, 3)))
				* CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6.28), rng:NextNumber(-0.3, 0.3)),
			Color = Color3.fromRGB(22, 18, 28),
			Material = Enum.Material.Glass,
			Reflectance = 0.15,
			Parent = m,
		})
	end
	return m
end

function Flora.Crystal(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("Crystal", parent)
	for _ = 1, rng:NextInteger(3, 5) do
		local h = rng:NextNumber(4, 14)
		Part({
			Name = "Crystal",
			Size = Vector3.new(rng:NextNumber(1, 2.5), h, rng:NextNumber(1, 2.5)),
			CFrame = CFrame.new(ground + Vector3.new(rng:NextNumber(-3, 3), h / 2 - 1, rng:NextNumber(-3, 3)))
				* CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 6.28), rng:NextNumber(-0.5, 0.5)),
			Color = Color3.fromRGB(180, 90, 255),
			Material = Enum.Material.Neon,
			Transparency = 0.25,
			CanCollide = false,
			Parent = m,
		})
	end
	return m
end

-- Ribcage / bones scatter.
function Flora.Bones(parent: Instance, ground: Vector3, rng: Random, scale: number?): Model
	local m = Kit.Model("Bones", parent)
	local s = scale or rng:NextNumber(0.7, 1.4)
	local bone = Color3.fromRGB(226, 216, 190)
	local yaw = rng:NextNumber(0, math.pi * 2)
	local forward = Vector3.new(math.cos(yaw), 0, math.sin(yaw))
	local right = Vector3.new(-forward.Z, 0, forward.X)
	-- spine
	Beam(ground - forward * 8 * s + Vector3.new(0, 1, 0), ground + forward * 8 * s + Vector3.new(0, 2, 0), 0.9 * s, { Name = "Spine", Color = bone, Material = Enum.Material.Limestone, Parent = m })
	for i = -3, 3 do
		local c = ground + forward * i * 2.2 * s + Vector3.new(0, 1.5, 0)
		for _, side in { -1, 1 } do
			local mid = c + right * side * 3 * s + Vector3.new(0, 2.5 * s, 0)
			local tip = c + right * side * 4 * s - Vector3.new(0, 1.2, 0)
			Beam(c, mid, 0.45 * s, { Name = "Rib", Color = bone, Material = Enum.Material.Limestone, CanCollide = false, Parent = m })
			Beam(mid, tip, 0.4 * s, { Name = "Rib", Color = bone, Material = Enum.Material.Limestone, CanCollide = false, Parent = m })
		end
	end
	-- skull
	Part({ Name = "Skull", Size = Vector3.new(2.6, 2.2, 4) * s, CFrame = CFrame.lookAt(ground + forward * 10 * s + Vector3.new(0, 1.5, 0), ground + forward * 20 * s), Color = bone, Material = Enum.Material.Limestone, Parent = m })
	return m
end

-- v103 cartoony biome details ------------------------------------------------------------------
-- Chunky, rounded, bright shapes (SmoothPlastic) so every biome has its own look.

local UP = CFrame.Angles(0, 0, math.rad(90)) -- turns a cylinder (axis X) upright

-- Ball parts are always perfect spheres; a sphere mesh stretches to the part's size, so squashed
-- caps, petals and pebbles keep their shape.
local function blob(props: { [string]: any }): BasePart
	props.Shape = nil
	local p = Part(props)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

local function deco(props: { [string]: any }): BasePart
	props.CanCollide = if props.CanCollide == nil then false else props.CanCollide
	props.CanQuery = if props.CanQuery == nil then false else props.CanQuery
	props.Material = props.Material or Enum.Material.SmoothPlastic
	if props.Shape == Enum.PartType.Ball then
		return blob(props)
	end
	return Part(props)
end

-- Fernwood: a giant toadstool, red (or orange / purple) cap with fat white spots.
function Flora.GiantMushroom(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("GiantMushroom", parent)
	local s = rng:NextNumber(1, 1.9)
	local h = 6 * s
	local lean = CFrame.Angles(rng:NextNumber(-0.12, 0.12), rng:NextNumber(0, 6.28), rng:NextNumber(-0.12, 0.12))
	local base = CFrame.new(ground) * lean
	Part({ Name = "Stalk", Shape = Enum.PartType.Cylinder, Size = Vector3.new(h + 1, 1.8 * s, 1.8 * s), CFrame = base * CFrame.new(0, h / 2 - 0.5, 0) * UP, Color = Color3.fromRGB(245, 236, 214), Material = Enum.Material.SmoothPlastic, Parent = m })
	deco({ Name = "Skirt", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 2.8 * s, 2.8 * s), CFrame = base * CFrame.new(0, h * 0.7, 0) * UP, Color = Color3.fromRGB(235, 222, 196), Parent = m })
	local caps = { Color3.fromRGB(232, 58, 52), Color3.fromRGB(245, 130, 40), Color3.fromRGB(170, 90, 220) }
	local capColor = caps[rng:NextInteger(1, #caps)]
	local capCf = base * CFrame.new(0, h + 0.6 * s, 0)
	blob({ Name = "Cap", Shape = Enum.PartType.Ball, Size = Vector3.new(7, 4, 7) * s, CFrame = capCf, Color = capColor, Material = Enum.Material.SmoothPlastic, Parent = m })
	deco({ Name = "CapUnder", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 6.4 * s, 6.4 * s), CFrame = capCf * CFrame.new(0, -0.4 * s, 0) * UP, Color = Color3.fromRGB(240, 220, 190), Parent = m })
	for i = 1, 7 do
		local a = i / 7 * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local up = rng:NextNumber(0.35, 0.95)
		local dir = Vector3.new(math.cos(a) * math.sqrt(1 - up * up), up, math.sin(a) * math.sqrt(1 - up * up))
		local p = Vector3.new(dir.X * 3.4, dir.Y * 1.95, dir.Z * 3.4) * s
		deco({ Name = "Spot", Shape = Enum.PartType.Ball, Size = Vector3.new(1.7, 0.7, 1.7) * s, CFrame = CFrame.lookAt((capCf * CFrame.new(p)).Position, (capCf * CFrame.new(p * 2)).Position) * CFrame.Angles(math.rad(90), 0, 0), Color = Color3.new(1, 1, 1), Parent = m })
	end
	return m
end

-- A huge cartoon flower: bendy stem, two leaves, five round petals around a yellow middle.
function Flora.BigFlower(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("BigFlower", parent)
	local h = rng:NextNumber(4.5, 8)
	local petals = { Color3.fromRGB(255, 90, 140), Color3.fromRGB(255, 160, 50), Color3.fromRGB(150, 110, 255), Color3.fromRGB(80, 170, 255), Color3.fromRGB(255, 225, 70) }
	local c = petals[rng:NextInteger(1, #petals)]
	local top = ground + Vector3.new(rng:NextNumber(-0.8, 0.8), h, rng:NextNumber(-0.8, 0.8))
	Beam(ground - Vector3.new(0, 0.5, 0), top, 0.45, { Name = "Stem", Color = Color3.fromRGB(70, 160, 60), Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false, Parent = m })
	for k, y in { 0.3, 0.5 } do
		local a = rng:NextNumber(0, 6.28) + k * math.pi
		local p = ground:Lerp(top, y) + Vector3.new(math.cos(a) * 1, 0, math.sin(a) * 1)
		deco({ Name = "Leaf", Shape = Enum.PartType.Ball, Size = Vector3.new(2.4, 0.35, 1.1), CFrame = CFrame.new(p) * CFrame.Angles(0, -a, math.rad(20)), Color = Color3.fromRGB(80, 180, 66), Parent = m })
	end
	local face = CFrame.lookAt(top, top + Vector3.new(rng:NextNumber(-1, 1), 1.6, rng:NextNumber(-1, 1)))
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2
		deco({ Name = "Petal", Shape = Enum.PartType.Ball, Size = Vector3.new(1.9, 1.9, 0.45), CFrame = face * CFrame.new(math.cos(a) * 1.3, math.sin(a) * 1.3, 0), Color = shade(c, rng, 0.05), Parent = m })
	end
	deco({ Name = "Middle", Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.4, 0.8), CFrame = face * CFrame.new(0, 0, -0.2), Color = Color3.fromRGB(255, 214, 60), Parent = m })
	return m
end

-- Riverbend / Mirelight: lily pads floating on the water (ground = water surface point).
function Flora.LilyPads(parent: Instance, surface: Vector3, rng: Random): Model
	local m = Kit.Model("LilyPads", parent)
	for i = 1, rng:NextInteger(3, 5) do
		local r = rng:NextNumber(1.6, 3)
		local p = surface + Vector3.new(rng:NextNumber(-4, 4), 0.08, rng:NextNumber(-4, 4))
		deco({ Name = "Pad", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, r * 2, r * 2), CFrame = CFrame.new(p) * UP, Color = shade(Color3.fromRGB(70, 170, 70), rng, 0.12), CastShadow = false, Parent = m })
		if i == 1 and rng:NextNumber() < 0.6 then
			for k = 1, 5 do
				local a = k / 5 * math.pi * 2
				deco({ Name = "Bloom", Shape = Enum.PartType.Ball, Size = Vector3.new(0.9, 0.7, 0.5), CFrame = CFrame.new(p + Vector3.new(math.cos(a) * 0.45, 0.4, math.sin(a) * 0.45)) * CFrame.Angles(0, -a, math.rad(30)), Color = Color3.fromRGB(255, 150, 200), Parent = m })
			end
			deco({ Name = "Heart", Shape = Enum.PartType.Ball, Size = Vector3.new(0.5, 0.5, 0.5), CFrame = CFrame.new(p + Vector3.new(0, 0.55, 0)), Color = Color3.fromRGB(255, 220, 80), Parent = m })
		end
	end
	return m
end

-- Riverbend: a fallen log with branch stubs and a few little mushrooms on it.
function Flora.Driftwood(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("Driftwood", parent)
	local len = rng:NextNumber(9, 15)
	local r = rng:NextNumber(1.2, 1.8)
	local yaw = rng:NextNumber(0, 6.28)
	local cf = CFrame.new(ground + Vector3.new(0, r * 0.6, 0)) * CFrame.Angles(0, yaw, rng:NextNumber(-0.06, 0.06))
	Part({ Name = "Log", Shape = Enum.PartType.Cylinder, Size = Vector3.new(len, r * 2, r * 2), CFrame = cf, Color = Color3.fromRGB(150, 118, 84), Material = Enum.Material.Wood, Parent = m })
	for _, side in { -1, 1 } do
		deco({ Name = "Ring", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, r * 1.7, r * 1.7), CFrame = cf * CFrame.new(side * len / 2, 0, 0), Color = Color3.fromRGB(210, 176, 126), Parent = m })
	end
	for _ = 1, 2 do
		local x = rng:NextNumber(-len * 0.35, len * 0.35)
		Beam((cf * CFrame.new(x, r * 0.6, 0)).Position, (cf * CFrame.new(x + 1, r + 2, rng:NextNumber(-1.5, 1.5))).Position, 0.5, { Name = "Stub", Color = Color3.fromRGB(140, 108, 76), Material = Enum.Material.Wood, CanCollide = false, CanQuery = false, Parent = m })
	end
	for _ = 1, 3 do
		local p = (cf * CFrame.new(rng:NextNumber(-len * 0.4, len * 0.4), r * 0.95, rng:NextNumber(-0.4, 0.4))).Position
		deco({ Name = "Shroom", Shape = Enum.PartType.Ball, Size = Vector3.new(0.9, 0.5, 0.9), CFrame = CFrame.new(p + Vector3.new(0, 0.3, 0)), Color = Color3.fromRGB(255, 160, 60), Parent = m })
	end
	return m
end

-- Riverbend: a little stack of smooth round river stones.
function Flora.RiverStones(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("RiverStones", parent)
	local y = 0
	local colors = { Color3.fromRGB(170, 176, 180), Color3.fromRGB(140, 150, 160), Color3.fromRGB(196, 190, 176) }
	local w = rng:NextNumber(2.6, 3.6)
	for i = 1, rng:NextInteger(3, 5) do
		local h = w * 0.45
		blob({ Name = "Stone", Shape = Enum.PartType.Ball, Size = Vector3.new(w, h, w * 0.9), CFrame = CFrame.new(ground + Vector3.new(rng:NextNumber(-0.2, 0.2), y + h / 2 - (if i == 1 then 0.4 else 0), rng:NextNumber(-0.2, 0.2))) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), Color = colors[rng:NextInteger(1, #colors)], Material = Enum.Material.SmoothPlastic, Parent = m })
		y += h * 0.8
		w *= 0.74
	end
	return m
end

-- Tar Pits: shiny black tar bubbles bulging out of the ground.
function Flora.TarBubble(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("TarBubble", parent)
	deco({ Name = "Puddle", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 7, 7) * Vector3.new(1, rng:NextNumber(0.8, 1.2), rng:NextNumber(0.8, 1.2)), CFrame = CFrame.new(ground + Vector3.new(0, 0.05, 0)) * UP, Color = Color3.fromRGB(20, 16, 20), Reflectance = 0.2, CastShadow = false, Parent = m })
	for _ = 1, rng:NextInteger(2, 4) do
		local d = rng:NextNumber(0.8, 2.4)
		deco({ Name = "Bubble", Shape = Enum.PartType.Ball, Size = Vector3.new(d, d, d), CFrame = CFrame.new(ground + Vector3.new(rng:NextNumber(-2.2, 2.2), d * 0.2, rng:NextNumber(-2.2, 2.2))), Color = Color3.fromRGB(28, 24, 30), Reflectance = 0.35, Parent = m })
	end
	return m
end

-- Tar Pits: a pair of giant curved tusks / ribs making an arch you can walk under.
function Flora.BoneArch(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("BoneArch", parent)
	local yaw = rng:NextNumber(0, 6.28)
	local s = rng:NextNumber(0.9, 1.3)
	local bone = Color3.fromRGB(240, 230, 204)
	local base = CFrame.new(ground) * CFrame.Angles(0, yaw, 0)
	for _, side in { -1, 1 } do
		local prev = (base * CFrame.new(side * 9 * s, -1, 0)).Position
		for k = 1, 6 do
			local t = k / 6
			local p = (base * CFrame.new(side * 9 * s * (1 - t * 0.85), math.sin(t * math.pi * 0.55) * 18 * s, 0)).Position
			Beam(prev, p, (2.8 - t * 1.4) * s, { Name = "Tusk", Color = bone, Material = Enum.Material.SmoothPlastic, Parent = m })
			prev = p
		end
	end
	return m
end

-- Redstone: a hoodoo, a stack of banded red rock with a wide cap stone balanced on top.
function Flora.Hoodoo(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("Hoodoo", parent)
	local bands = { Color3.fromRGB(214, 110, 64), Color3.fromRGB(236, 150, 90), Color3.fromRGB(190, 86, 54), Color3.fromRGB(244, 186, 120) }
	local y = -1
	local w = rng:NextNumber(7, 10)
	local pieces = rng:NextInteger(3, 5)
	for i = 1, pieces do
		local h = rng:NextNumber(4, 7)
		Part({ Name = "Band", Size = Vector3.new(w, h, w * rng:NextNumber(0.85, 1)), CFrame = CFrame.new(ground + Vector3.new(rng:NextNumber(-0.3, 0.3), y + h / 2, rng:NextNumber(-0.3, 0.3))) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), Color = bands[(i - 1) % #bands + 1], Material = Enum.Material.Sandstone, Parent = m })
		y += h
		w *= rng:NextNumber(0.78, 0.92)
	end
	Part({ Name = "CapRock", Size = Vector3.new(w * 2.2, 2.2, w * 2) , CFrame = CFrame.new(ground + Vector3.new(0, y + 1, 0)) * CFrame.Angles(rng:NextNumber(-0.08, 0.08), rng:NextNumber(0, 6.28), rng:NextNumber(-0.08, 0.08)), Color = Color3.fromRGB(150, 84, 60), Material = Enum.Material.Sandstone, Parent = m })
	return m
end

-- Redstone: a small natural stone arch.
function Flora.MiniArch(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("MiniArch", parent)
	local yaw = rng:NextNumber(0, 6.28)
	local span = rng:NextNumber(9, 13)
	local base = CFrame.new(ground) * CFrame.Angles(0, yaw, 0)
	for i = 0, 8 do
		local a = i / 8 * math.pi
		local p = base * CFrame.new(math.cos(a) * span, math.sin(a) * span * 1.1 - 1, 0)
		Part({ Name = "ArchStone", Size = Vector3.new(4.5, 4.5, 5), CFrame = p * CFrame.Angles(0, 0, a), Color = if i % 2 == 0 then Color3.fromRGB(214, 110, 64) else Color3.fromRGB(232, 140, 84), Material = Enum.Material.Sandstone, Parent = m })
	end
	return m
end

-- Mirelight: a giant glowing mushroom (glows brighter at night, like the small glow fungi).
function Flora.GlowShroom(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("GlowShroom", parent)
	local s = rng:NextNumber(1, 1.8)
	local h = 7 * s
	local glow = if rng:NextNumber() > 0.5 then Color3.fromRGB(90, 255, 220) else Color3.fromRGB(170, 120, 255)
	local top = ground + Vector3.new(rng:NextNumber(-1, 1), h, rng:NextNumber(-1, 1))
	Beam(ground - Vector3.new(0, 1, 0), top, 1.4 * s, { Name = "Stalk", Color = Color3.fromRGB(222, 220, 236), Material = Enum.Material.SmoothPlastic, Parent = m })
	local cap = blob({ Name = "Cap", Shape = Enum.PartType.Ball, Size = Vector3.new(6.5, 3, 6.5) * s, CFrame = CFrame.new(top), Color = glow, Material = Enum.Material.Neon, Transparency = 0.6, CanCollide = false, CastShadow = false, Parent = m })
	CollectionService:AddTag(cap, "Bioluminescent")
	deco({ Name = "CapTop", Shape = Enum.PartType.Ball, Size = Vector3.new(6.8, 2.6, 6.8) * s, CFrame = CFrame.new(top + Vector3.new(0, 0.45 * s, 0)), Color = shade(glow, rng, 0.05):Lerp(Color3.fromRGB(40, 50, 70), 0.55), Parent = m })
	local light = Instance.new("PointLight")
	light.Color = glow
	light.Range = 22
	light.Brightness = 0 -- the client raises this at night
	light.Shadows = false
	light.Parent = cap
	return m
end

-- Magma Fields: a cluster of hexagonal basalt columns with flat tops (great cover in a fight).
function Flora.BasaltColumns(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("BasaltColumns", parent)
	local n = rng:NextInteger(4, 7)
	for i = 1, n do
		local a = i / n * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local r = if i == 1 then 0 else rng:NextNumber(2.2, 3.6)
		local h = if i == 1 then rng:NextNumber(10, 16) else rng:NextNumber(3, 11)
		local w = rng:NextNumber(2.4, 3.2)
		local p = ground + Vector3.new(math.cos(a) * r, h / 2 - 1, math.sin(a) * r)
		-- two crossed blocks + a cylinder read as a chunky hexagon
		local yaw = CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
		Part({ Name = "Column", Size = Vector3.new(w, h, w * 0.58), CFrame = CFrame.new(p) * yaw, Color = Color3.fromRGB(72, 56, 66), Material = Enum.Material.Basalt, Parent = m })
		Part({ Name = "Column", Size = Vector3.new(w, h, w * 0.58), CFrame = CFrame.new(p) * yaw * CFrame.Angles(0, math.rad(60), 0), Color = Color3.fromRGB(72, 56, 66), Material = Enum.Material.Basalt, Parent = m })
		Part({ Name = "Column", Size = Vector3.new(w, h, w * 0.58), CFrame = CFrame.new(p) * yaw * CFrame.Angles(0, math.rad(120), 0), Color = Color3.fromRGB(64, 50, 60), Material = Enum.Material.Basalt, Parent = m })
		deco({ Name = "Top", Size = Vector3.new(w * 0.9, 0.2, w * 0.5), CFrame = CFrame.new(p + Vector3.new(0, h / 2 + 0.05, 0)) * yaw, Color = Color3.fromRGB(110, 86, 96), Material = Enum.Material.Basalt, Parent = m })
	end
	return m
end

-- Magma Fields: a smoking vent, a ring of dark rocks around a glowing hole (just decoration).
function Flora.LavaVent(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("LavaVent", parent)
	for i = 1, 7 do
		local a = i / 7 * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local s = rng:NextNumber(1.8, 2.8)
		Part({ Name = "Rim", Size = Vector3.new(s, s * 0.9, s), CFrame = CFrame.new(ground + Vector3.new(math.cos(a) * 2.6, s * 0.25, math.sin(a) * 2.6)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), a, rng:NextNumber(-0.3, 0.3)), Color = Color3.fromRGB(58, 44, 52), Material = Enum.Material.Basalt, Parent = m })
	end
	local core = deco({ Name = "Core", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 3.8, 3.8), CFrame = CFrame.new(ground + Vector3.new(0, 0.3, 0)) * UP, Color = Color3.fromRGB(255, 130, 30), Material = Enum.Material.Neon, CastShadow = false, Parent = m })
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 120, 40)
	light.Range = 16
	light.Brightness = 1.6
	light.Shadows = false
	light.Parent = core
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Texture = VfxTextures.Smoke
	smoke.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	smoke.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	smoke.Color = ColorSequence.new(Color3.fromRGB(120, 110, 115), Color3.fromRGB(70, 66, 70))
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 7) })
	smoke.Lifetime = NumberRange.new(3, 5)
	smoke.Rate = 3
	smoke.Speed = NumberRange.new(4, 7)
	smoke.SpreadAngle = Vector2.new(12, 12)
	smoke.EmissionDirection = Enum.NormalId.Right -- the cylinder's axis points up
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-20, 20)
	smoke.LightInfluence = 0.6
	smoke.Parent = core
	VfxEmitters.Embers(core, 1, Color3.fromRGB(255, 130, 40), { Rate = 0.5 }) -- sparks spat out of the hole
	return m
end

-- Magma Fields: a dark boulder split by glowing orange cracks.
function Flora.MagmaRock(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("MagmaRock", parent)
	local s = rng:NextNumber(4, 8)
	local cf = CFrame.new(ground + Vector3.new(0, s * 0.2, 0)) * CFrame.Angles(rng:NextNumber(-0.25, 0.25), rng:NextNumber(0, 6.28), rng:NextNumber(-0.25, 0.25))
	local size = Vector3.new(s * 1.2, s * 0.75, s)
	Part({ Name = "Rock", Size = size, CFrame = cf, Color = Color3.fromRGB(62, 48, 56), Material = Enum.Material.Basalt, Parent = m })
	for k = 1, 3 do
		local x = rng:NextNumber(-0.35, 0.35) * size.X
		deco({ Name = "Crack", Size = Vector3.new(0.35, size.Y * 0.8, size.Z + 0.12), CFrame = cf * CFrame.new(x, 0.05, 0) * CFrame.Angles(0, rng:NextNumber(-0.4, 0.4), rng:NextNumber(-0.3, 0.3)), Color = Color3.fromRGB(255, 120, 30), Material = Enum.Material.Neon, CastShadow = false, Parent = m })
		if k == 1 then
			deco({ Name = "TopCrack", Size = Vector3.new(size.X * 0.7, 0.2, 0.35), CFrame = cf * CFrame.new(0, size.Y / 2 + 0.02, rng:NextNumber(-0.2, 0.2) * size.Z), Color = Color3.fromRGB(255, 150, 40), Material = Enum.Material.Neon, CastShadow = false, Parent = m })
		end
	end
	return m
end

-- The Fracture: a chunk of purple rock floating in the air, crystals growing out of it.
function Flora.FloatingRock(parent: Instance, ground: Vector3, rng: Random): Model
	local m = Kit.Model("FloatingRock", parent)
	local s = rng:NextNumber(3, 6)
	local p = ground + Vector3.new(0, rng:NextNumber(10, 22), 0)
	blob({ Name = "Rock", Shape = Enum.PartType.Ball, Size = Vector3.new(s * 1.4, s, s * 1.2), CFrame = CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), Color = Color3.fromRGB(96, 70, 140), Material = Enum.Material.Slate, Parent = m })
	Part({ ClassName = "WedgePart", Name = "Under", Size = Vector3.new(s * 1.1, s * 0.9, s), CFrame = CFrame.new(p - Vector3.new(0, s * 0.55, 0)) * CFrame.Angles(math.pi, rng:NextNumber(0, 6.28), 0), Color = Color3.fromRGB(80, 58, 120), Material = Enum.Material.Slate, Parent = m })
	for _ = 1, rng:NextInteger(2, 4) do
		local h = rng:NextNumber(2, 5)
		deco({ Name = "Crystal", Size = Vector3.new(0.9, h, 0.9), CFrame = CFrame.new(p + Vector3.new(rng:NextNumber(-s, s) * 0.35, s * 0.35 + h / 2, rng:NextNumber(-s, s) * 0.35)) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6.28), rng:NextNumber(-0.4, 0.4)), Color = Color3.fromRGB(200, 120, 255), Material = Enum.Material.Neon, Transparency = 0.2, Parent = m })
	end
	return m
end

return Flora
