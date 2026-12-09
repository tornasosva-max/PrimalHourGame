-- BlockTrees (edit time, v123): procedural trees built from studded blocks. Every tree is grown on
-- its own (height, lean, branch count and angles, canopy blobs, colours), so no two are alike. They
-- are the big trees of every biome: tall enough that you can't see over a grove, but spread out in
-- groves with open meadows and clear road corridors between them, so you can drive.
--   BlockTrees.Forest(parent) -> { [biome] = count }   (run before the kit scatter: it reserves space)
--
-- Styles per biome:
--   Fernwood   Jungle (buttress roots, branching arms, leafy canopy blobs, vines, sometimes blossom),
--              Palm (curved banded trunk, drooping fronds, coconuts)
--   Riverbend  (v124 Shipwreck Bay) TropicPalm (curved trunk, big drooping fronds, coconuts, twins),
--              Mangrove (stilt roots, flat dark canopy, aerial roots); Willow / Cypress kept, unused
--   Candy      Tiered gumdrop trees, cotton-candy cloud trees, giant swirl lollipops
--   Toy        Brick trees (stacked plates like a construction-set tree), toy-ball trees
--   Ice Age    Frost pines (tiers with snow caps and icicles), crystal trees (glowing shards)
--   Magma      Charred trees (twisted black trunks, glowing cracks, some with ember blossoms)
-- Trunks collide (you crash into them); leaves don't (walk under them), but they still cast shadows.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WS = require(ReplicatedStorage.Shared.Modules.WorldShape)
local BiomesConfig = require(ReplicatedStorage.Shared.Config.Biomes)
local Biomes = BiomesConfig.List
local Landmarks = require(ReplicatedStorage.Shared.Config.Landmarks)
local VfxTextures = require(ReplicatedStorage.Shared.Config.VfxTextures)
local VoxelKit = require(script.Parent.VoxelKit)
local Network = require(script.Parent.Network)
local Kit = require(script.Parent.Parent.Kit)

local RGB = VoxelKit.RGB
local Shade = VoxelKit.Shade

local BlockTrees = {}

type T = { kit: any, parent: Instance, rng: Random }

-- kind: "wood" (solid), "leaf" (walk-through, casts shadow), "deco" (tiny: nothing)
local function blk(t: T, size: Vector3, cf: CFrame, col: Color3, kind: string, mat: Enum.Material?): BasePart
	local o: any = { parent = t.parent, mat = mat }
	if kind == "wood" then
		o.name = "Trunk"
	elseif kind == "leaf" then
		o.name = "Leaves"
		o.noCollide = true
	else
		o.name = "Deco"
		o.deco = true
		o.studs = false
	end
	if mat == Enum.Material.Neon or mat == Enum.Material.SmoothPlastic then
		o.studs = false
	end
	local p = t.kit:Block(size, cf, col, o)
	p.CanTouch = false
	if kind == "leaf" then
		p.CanQuery = false
	end
	return p
end

local function pick(rng: Random, list: { any }): any
	return list[rng:NextInteger(1, #list)]
end

-- a stack of blocks from `base`, leaning (quadratically) toward `lean`; returns the top centre
local function column(t: T, base: Vector3, height: number, w0: number, w1: number, lean: Vector3, cols: { Color3 }, segH: number, twist: number?): Vector3
	local y, k = 0, 0
	while y < height - 0.01 do
		local h = math.min(segH, height - y)
		local f = (y + h / 2) / height
		local w = w0 + (w1 - w0) * f
		local off = lean * (f * f) * height
		local cf = CFrame.new(base + off + Vector3.new(0, y + h / 2, 0))
		if twist then
			cf *= CFrame.Angles(0, twist * k, 0)
		end
		blk(t, Vector3.new(w, h, w), cf, cols[k % #cols + 1], "wood")
		y += h
		k += 1
	end
	return base + lean * height + Vector3.new(0, height, 0)
end

-- a beam from p to q (a branch)
local function beam(t: T, p: Vector3, q: Vector3, w: number, col: Color3, kind: string?, mat: Enum.Material?): BasePart
	local mid = (p + q) / 2
	return blk(t, Vector3.new(w, w, (q - p).Magnitude + w * 0.5), CFrame.lookAt(mid, q), col, kind or "wood", mat)
end

-- a canopy blob: one big cube with satellites round it
local function blob(t: T, c: Vector3, r: number, n: number, cols: { Color3 }, flat: number): { Vector3 }
	local tips = {}
	local s = r * 1.15
	blk(t, Vector3.new(s, s * flat, s), CFrame.new(c) * CFrame.Angles(0, t.rng:NextNumber(0, math.pi / 2), 0), cols[1], "leaf")
	for i = 1, n do
		local a = t.rng:NextNumber(0, math.pi * 2)
		local d = r * t.rng:NextNumber(0.5, 0.85)
		local sz = r * t.rng:NextNumber(0.55, 0.85)
		local pos = c + Vector3.new(math.cos(a) * d, t.rng:NextNumber(-0.35, 0.4) * r * flat, math.sin(a) * d)
		blk(t, Vector3.new(sz, sz * flat, sz), CFrame.new(pos) * CFrame.Angles(0, t.rng:NextNumber(0, math.pi / 2), 0), cols[(i % #cols) + 1], "leaf")
		table.insert(tips, pos + Vector3.new(0, -sz * flat / 2, 0))
	end
	return tips
end

local function leanVec(rng: Random, amount: number): Vector3
	local a = rng:NextNumber(0, math.pi * 2)
	return Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(0, amount)
end

-- Palettes -------------------------------------------------------------------------------------------

local JUNGLE_LEAVES = {
	{ RGB(64, 136, 50), RGB(76, 150, 58), RGB(54, 120, 44) }, -- lush
	{ RGB(104, 164, 52), RGB(118, 176, 60), RGB(92, 150, 46) }, -- lime
	{ RGB(46, 120, 86), RGB(56, 134, 96), RGB(40, 106, 76) }, -- teal
	{ RGB(110, 140, 56), RGB(124, 150, 62), RGB(98, 128, 50) }, -- olive
	{ RGB(150, 166, 58), RGB(176, 172, 64), RGB(132, 152, 52) }, -- sun-yellowed
}
local BARK = { { RGB(112, 80, 54), RGB(100, 72, 50) }, { RGB(120, 104, 86), RGB(106, 92, 76) }, { RGB(128, 78, 56), RGB(112, 68, 50) } }
local BLOSSOM = { RGB(240, 120, 150), RGB(250, 160, 70), RGB(236, 90, 80), RGB(250, 220, 90) }
local PASTEL = { RGB(246, 160, 196), RGB(176, 226, 206), RGB(250, 226, 150), RGB(200, 176, 236), RGB(160, 206, 246), RGB(255, 190, 160) }
local TOY = { RGB(214, 70, 64), RGB(64, 120, 206), RGB(244, 196, 60), RGB(76, 168, 92), RGB(236, 126, 48), RGB(150, 96, 196) }

-- Styles -----------------------------------------------------------------------------------------------
-- H = height range, Crown = canopy radius as a fraction of H, Trunk = trunk footprint radius

local STYLE: { [string]: any } = {}

STYLE.Jungle = {
	H = { 26, 62 },
	Crown = 0.3,
	Trunk = 4,
	Build = function(t: T, base: Vector3, H: number)
		local rng = t.rng
		local leaves = pick(rng, JUNGLE_LEAVES)
		local bark = pick(rng, BARK)
		local w = 2.6 + H * 0.05
		local top = column(t, base, H * 0.78, w, w * 0.62, leanVec(rng, 0.12), bark, 4)
		-- buttress roots
		for k = 0, 3 do
			local a = k / 4 * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			local h = 2 + H * 0.06
			blk(t, Vector3.new(w * 0.45, h, w * 1.2), CFrame.lookAt(base + dir * (w * 0.75) + Vector3.new(0, h / 2, 0), base + dir * 10 + Vector3.new(0, h / 2, 0)), bark[2], "wood")
		end
		-- branching arms, each ending in a canopy blob
		local tips = {}
		local n = rng:NextInteger(2, 4)
		local a0 = rng:NextNumber(0, math.pi * 2)
		for k = 1, n do
			local a = a0 + k / n * math.pi * 2 + rng:NextNumber(-0.4, 0.4)
			local f = rng:NextNumber(0.5, 0.8)
			local from = base:Lerp(top, f)
			local len = H * rng:NextNumber(0.18, 0.28)
			local to = from + Vector3.new(math.cos(a) * len, len * rng:NextNumber(0.3, 0.6), math.sin(a) * len)
			beam(t, from, to, w * 0.4, bark[1])
			for _, tip in blob(t, to + Vector3.new(0, H * 0.04, 0), H * rng:NextNumber(0.11, 0.15), rng:NextInteger(3, 5), leaves, 0.55) do
				table.insert(tips, tip)
			end
		end
		for _, tip in blob(t, top + Vector3.new(0, H * 0.06, 0), H * 0.17, rng:NextInteger(5, 7), leaves, 0.6) do
			table.insert(tips, tip)
		end
		-- vines
		for _ = 1, rng:NextInteger(3, 7) do
			local tip = pick(rng, tips)
			local len = rng:NextNumber(3, H * 0.25)
			blk(t, Vector3.new(0.6, len, 0.6), CFrame.new(tip - Vector3.new(0, len / 2, 0)), Shade(leaves[1], 0.85), "deco")
		end
		-- now and then a tree in blossom
		if rng:NextNumber() < 0.2 then
			local col = pick(rng, BLOSSOM)
			for _ = 1, rng:NextInteger(5, 9) do
				local tip = pick(rng, tips)
				blk(t, Vector3.new(1.6, 1.6, 1.6), CFrame.new(tip + Vector3.new(rng:NextNumber(-2, 2), rng:NextNumber(0, 3), rng:NextNumber(-2, 2))), col, "deco")
			end
		end
	end,
}

STYLE.Palm = {
	H = { 22, 42 },
	Crown = 0.32,
	Trunk = 2.5,
	Build = function(t: T, base: Vector3, H: number)
		local rng = t.rng
		local bark = { RGB(176, 146, 100), RGB(150, 120, 82) }
		local leaves = pick(rng, { JUNGLE_LEAVES[1], JUNGLE_LEAVES[2], JUNGLE_LEAVES[4] })
		local la = rng:NextNumber(0, math.pi * 2)
		local lean = Vector3.new(math.cos(la), 0, math.sin(la)) * rng:NextNumber(0.15, 0.32) -- palms always bend
		local top = column(t, base, H, 2.4, 1.8, lean, bark, 2.2)
		local n = rng:NextInteger(6, 8)
		local a0 = rng:NextNumber(0, math.pi * 2)
		local L = H * rng:NextNumber(0.24, 0.32)
		for k = 1, n do
			local a = a0 + k / n * math.pi * 2
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			local mid = top + dir * (L * 0.5) + Vector3.new(0, L * 0.12, 0)
			local tip = top + dir * L + Vector3.new(0, -L * 0.35, 0)
			beam(t, top, mid, 1.1, leaves[1], "leaf")
			beam(t, mid, tip, 0.9, leaves[2], "leaf")
		end
		for k = 1, 3 do
			local a = a0 + k * 2.1
			blk(t, Vector3.new(1.3, 1.3, 1.3), CFrame.new(top + Vector3.new(math.cos(a) * 1.4, -1.2, math.sin(a) * 1.4)), RGB(110, 76, 46), "deco")
		end
	end,
}

-- v124 Shipwreck Bay: a tall beach palm. The trunk curves (each banded segment leans a little more),
-- big fronds of three drooping blades with side leaflets, a bunch of coconuts; sometimes a twin trunk.
local PALM_LEAVES = {
	{ RGB(74, 164, 66), RGB(92, 180, 76), RGB(60, 146, 56) },
	{ RGB(100, 178, 64), RGB(118, 192, 76), RGB(86, 162, 58) },
	{ RGB(54, 150, 92), RGB(66, 164, 102), RGB(46, 134, 82) },
}
local function frondBlade(t: T, p: Vector3, q: Vector3, w: number, col: Color3)
	local mid = (p + q) / 2
	local d = q - p
	-- flat blade: wide across, thin up-down, long along p->q
	local side = Vector3.new(-d.Z, 0, d.X)
	if side.Magnitude < 1e-3 then
		side = Vector3.xAxis
	end
	local cf = CFrame.lookAt(mid, q, d:Cross(side).Unit)
	blk(t, Vector3.new(w, 0.5, d.Magnitude + 0.4), cf, col, "leaf")
end
local function tropicPalm(t: T, base: Vector3, H: number, la: number)
	local rng = t.rng
	local bark = { RGB(190, 156, 106), RGB(162, 130, 88) }
	local leaves = pick(rng, PALM_LEAVES)
	local dir = Vector3.new(math.cos(la), 0, math.sin(la))
	local bend = rng:NextNumber(0.35, 0.75)
	local seg = 2.4
	local n = math.max(4, math.floor(H / seg))
	local p = base
	for k = 0, n - 1 do
		local f = k / n
		local up = (Vector3.yAxis + dir * bend * f * f * 1.8).Unit
		local q = p + up * seg
		local w = 2.6 - 0.9 * f
		beam(t, p, q, w, bark[k % 2 + 1])
		p = q
	end
	local top = p
	blk(t, Vector3.new(2.4, 2, 2.4), CFrame.new(top), leaves[3], "leaf")
	local nf = rng:NextInteger(7, 9)
	local a0 = rng:NextNumber(0, math.pi * 2)
	local L = H * rng:NextNumber(0.3, 0.38)
	for k = 1, nf do
		local a = a0 + k / nf * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
		local d = Vector3.new(math.cos(a), 0, math.sin(a))
		local droop = rng:NextNumber(0.35, 0.55)
		local p1 = top + d * (L * 0.38) + Vector3.new(0, L * 0.14, 0)
		local p2 = top + d * (L * 0.72) + Vector3.new(0, L * 0.02, 0)
		local p3 = top + d * L + Vector3.new(0, -L * droop, 0)
		frondBlade(t, top, p1, 2.6, leaves[1])
		frondBlade(t, p1, p2, 2.2, leaves[2])
		frondBlade(t, p2, p3, 1.6, leaves[k % 3 + 1])
		-- leaflets off the middle blade
		local side = Vector3.new(-d.Z, 0, d.X)
		for _, sgn in { -1, 1 } do
			frondBlade(t, p1, p1 + side * sgn * 2.4 + d * 1.6 - Vector3.new(0, 1.2, 0), 1, leaves[3])
		end
	end
	for k = 1, rng:NextInteger(3, 5) do
		local a = a0 + k * 1.9
		blk(t, Vector3.new(1.4, 1.4, 1.4), CFrame.new(top + Vector3.new(math.cos(a) * 1.4, -1.6, math.sin(a) * 1.4)), RGB(112, 78, 46), "deco")
	end
end

STYLE.TropicPalm = {
	H = { 26, 50 },
	Crown = 0.36,
	Trunk = 2.6,
	Build = function(t: T, base: Vector3, H: number)
		local rng = t.rng
		local la = rng:NextNumber(0, math.pi * 2)
		tropicPalm(t, base, H, la)
		if rng:NextNumber() < 0.25 then
			-- a twin trunk from the same foot, leaning the other way
			tropicPalm(t, base + Vector3.new(math.cos(la + math.pi) * 1.2, 0, math.sin(la + math.pi) * 1.2), H * rng:NextNumber(0.7, 0.85), la + math.pi + rng:NextNumber(-0.6, 0.6))
		end
	end,
}

-- v124 Shipwreck Bay: a mangrove: the trunk stands on arching stilt roots, a wide flat dark canopy
STYLE.Mangrove = {
	H = { 18, 32 },
	Crown = 0.44,
	Trunk = 4.5,
	Build = function(t: T, base: Vector3, H: number)
		local rng = t.rng
		local bark = { RGB(122, 98, 72), RGB(104, 84, 62) }
		local leaves = pick(rng, { { RGB(52, 116, 64), RGB(62, 130, 72), RGB(44, 102, 56) }, { RGB(76, 138, 66), RGB(88, 152, 74), RGB(66, 124, 58) } })
		local knee = base + Vector3.new(0, H * 0.22, 0)
		local n = rng:NextInteger(5, 7)
		for k = 1, n do
			local a = k / n * math.pi * 2 + rng:NextNumber(-0.25, 0.25)
			local d = Vector3.new(math.cos(a), 0, math.sin(a))
			local mid = base + d * 2.6 + Vector3.new(0, H * 0.26, 0)
			local foot = base + d * rng:NextNumber(4.5, 6.5)
			beam(t, knee, mid, 1, bark[2])
			beam(t, mid, foot, 1, bark[2])
		end
		local top = column(t, knee, H * 0.45, 2.2, 1.8, leanVec(rng, 0.06), bark, 3)
		local tips = {}
		for k = 1, rng:NextInteger(3, 4) do
			local a = rng:NextNumber(0, math.pi * 2)
			local from = knee:Lerp(top, rng:NextNumber(0.6, 1))
			local len = H * rng:NextNumber(0.2, 0.3)
			local to = from + Vector3.new(math.cos(a) * len, len * 0.35, math.sin(a) * len)
			beam(t, from, to, 1, bark[1])
			for _, tip in blob(t, to + Vector3.new(0, 1.5, 0), H * 0.16, 4, leaves, 0.45) do
				table.insert(tips, tip)
			end
		end
		blob(t, top + Vector3.new(0, H * 0.05, 0), H * 0.24, rng:NextInteger(5, 7), leaves, 0.45)
		-- hanging aerial roots
		for _ = 1, rng:NextInteger(3, 6) do
			local tip = pick(rng, tips)
			local len = rng:NextNumber(2.5, H * 0.3)
			blk(t, Vector3.new(0.4, len, 0.4), CFrame.new(tip - Vector3.new(0, len / 2, 0)), bark[1], "deco")
		end
	end,
}

STYLE.Willow = {
	H = { 22, 36 },
	Crown = 0.36,
	Trunk = 3,
	Build = function(t: T, base: Vector3, H: number)
		local rng = t.rng
		local leaves = pick(rng, { { RGB(120, 170, 80), RGB(134, 182, 90), RGB(108, 156, 72) }, { RGB(96, 156, 96), RGB(110, 170, 104), RGB(86, 142, 86) } })
		local top = column(t, base, H * 0.55, 4, 3, leanVec(rng, 0.08), BARK[2], 3.5)
		local r = H * 0.3
		blob(t, top + Vector3.new(0, H * 0.08, 0), r, rng:NextInteger(6, 9), leaves, 0.5)
		local n = rng:NextInteger(14, 20)
		for k = 1, n do
			local a = k / n * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
			local rr = r * rng:NextNumber(0.75, 1.05)
			local len = H * rng:NextNumber(0.3, 0.5)
			local p = top + Vector3.new(math.cos(a) * rr, H * 0.02 - len / 2, math.sin(a) * rr)
			blk(t, Vector3.new(0.8, len, 0.8), CFrame.new(p), leaves[k % 3 + 1], "deco")
		end
	end,
}

STYLE.Cypress = {
	H = { 26, 50 },
	Crown = 0.14,
	Trunk = 2.4,
	Build = function(t: T, base: Vector3, H: number)
		local rng = t.rng
		local leaves = { RGB(52, 104, 58), RGB(62, 116, 64) }
		column(t, base, H * 0.15, 2.4, 2.2, Vector3.zero, BARK[1], 3)
		local y = H * 0.12
		local k = 0
		while y < H do
			k += 1
			local f = y / H
			local w = H * (0.16 - 0.11 * f) + 1.5
			local h = math.min(4.5, H - y)
			blk(t, Vector3.new(w, h, w), CFrame.new(base + Vector3.new(rng:NextNumber(-0.4, 0.4), y + h / 2, rng:NextNumber(-0.4, 0.4))) * CFrame.Angles(0, rng:NextNumber(0, 1.5), 0), leaves[k % 2 + 1], "leaf")
			y += h
		end
	end,
}

STYLE.Gumdrop = {
	H = { 22, 42 },
	Crown = 0.24,
	Trunk = 2.2,
	Build = function(t: T, base: Vector3, H: number)
		local rng = t.rng
		local stripe = pick(rng, PASTEL)
		local top = column(t, base, H * 0.42, 2.4, 2.2, leanVec(rng, 0.04), { RGB(252, 246, 240), stripe }, 2)
		local tiers = rng:NextInteger(4, 6)
		local y = top.Y - base.Y
		local cols = { pick(rng, PASTEL), pick(rng, PASTEL), pick(rng, PASTEL) }
		for k = 1, tiers do
			local f = (k - 1) / tiers
			local w = H * (0.48 - 0.34 * f)
			local h = 2.6 + H * 0.03
			local cf = CFrame.new(base.X + (top.X - base.X), base.Y + y + h / 2, base.Z + (top.Z - base.Z)) * CFrame.Angles(0, (k % 2) * math.pi / 4, 0)
			blk(t, Vector3.new(w, h, w), cf, cols[k % #cols + 1], "leaf")
			-- icing drips on the corners
			for c = 0, 3 do
				local a = c * math.pi / 2 + (k % 2) * math.pi / 4 + math.pi / 4
				local p = cf.Position + Vector3.new(math.cos(a) * w * 0.62, -h / 2 - 0.4, math.sin(a) * w * 0.62)
				blk(t, Vector3.new(1, 1.2, 1), CFrame.new(p), RGB(255, 250, 246), "deco")
			end
			y += h * 0.8
		end
		blk(t, Vector3.new(2.6, 2.6, 2.6), CFrame.new(top + Vector3.new(0, y - (top.Y - base.Y) + 1.2, 0)), RGB(220, 40, 60), "leaf")
	end,
}

STYLE.CottonCloud = {
	H = { 24, 46 },
	Crown = 0.3,
	Trunk = 2,
	Build = function(t: T, base: Vector3, H: number)
		local rng = t.rng
		local fluff = { pick(rng, PASTEL), pick(rng, PASTEL), RGB(255, 236, 246) }
		local top = column(t, base, H * 0.6, 2, 1.6, leanVec(rng, 0.1), { RGB(240, 70, 80), RGB(252, 246, 240) }, 2)
		for _ = 1, rng:NextInteger(2, 3) do
			local a = rng:NextNumber(0, math.pi * 2)
			local from = base:Lerp(top, rng:NextNumber(0.55, 0.85))
			local len = H * rng:NextNumber(0.15, 0.22)
			local to = from + Vector3.new(math.cos(a) * len, len * 0.6, math.sin(a) * len)
			beam(t, from, to, 1.2, RGB(252, 246, 240))
			blob(t, to, H * rng:NextNumber(0.1, 0.14), 3, fluff, 0.85)
		end
		blob(t, top + Vector3.new(0, H * 0.08, 0), H * 0.2, rng:NextInteger(4, 6), fluff, 0.85)
	end,
}

STYLE.Swirl = {
	H = { 20, 38 },
	Crown = 0.22,
	Trunk = 1.5,
	Build = function(t: T, base: Vector3, H: number)
		local rng = t.rng
		local stickH = H * 0.66
		blk(t, Vector3.new(1.4, stickH, 1.4), CFrame.new(base + Vector3.new(0, stickH / 2, 0)), RGB(252, 248, 244), "wood")
		local d = H * 0.42
		local cf = CFrame.new(base + Vector3.new(0, stickH + d * 0.42, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
		local cols = { pick(rng, PASTEL), RGB(255, 252, 248), pick(rng, PASTEL) }
		for k = 0, 3 do
			local s = d * (1 - k * 0.22)
			blk(t, Vector3.new(s, s, 1.4 + k * 0.25), cf * CFrame.Angles(0, 0, k * math.pi / 8), cols[k % 3 + 1], "leaf", Enum.Material.SmoothPlastic)
		end
	end,
}

STYLE.BrickTree = {
	H = { 20, 38 },
	Crown = 0.26,
	Trunk = 2.2,
	Build = function(t: T, base: Vector3, H: number)
		local rng = t.rng
		local greens = pick(rng, {
			{ RGB(76, 168, 92), RGB(64, 150, 80) },
			{ RGB(120, 190, 80), RGB(104, 172, 70) },
			{ RGB(236, 126, 48), RGB(244, 196, 60) }, -- autumn
			{ RGB(240, 150, 190), RGB(250, 200, 220) }, -- blossom
		})
		local top = column(t, base, H * 0.4, 2.4, 2.4, Vector3.zero, { RGB(140, 96, 60), RGB(124, 84, 52) }, 2.4)
		local plates = rng:NextInteger(3, 4)
		local y = top.Y - base.Y - 1
		for k = 1, plates do
			local w = H * (0.52 - 0.12 * (k - 1))
			local h = 3.2
			blk(t, Vector3.new(w, h, w), CFrame.new(base + Vector3.new(0, y + h / 2, 0)), greens[k % 2 + 1], "leaf")
			y += h
		end
		blk(t, Vector3.new(H * 0.12, 2.4, H * 0.12), CFrame.new(base + Vector3.new(0, y + 1.2, 0)), greens[1], "leaf")
	end,
}

STYLE.ToyBall = {
	H = { 18, 32 },
	Crown = 0.28,
	Trunk = 2,
	Build = function(t: T, base: Vector3, H: number)
		local rng = t.rng
		local top = column(t, base, H * 0.55, 2, 2, leanVec(rng, 0.05), { RGB(140, 96, 60) }, H)
		local cols = { pick(rng, TOY), pick(rng, TOY), pick(rng, TOY) }
		blob(t, top + Vector3.new(0, H * 0.12, 0), H * 0.2, rng:NextInteger(5, 7), cols, 1)
	end,
}

STYLE.FrostPine = {
	H = { 26, 58 },
	Crown = 0.22,
	Trunk = 2.6,
	Build = function(t: T, base: Vector3, H: number)
		local rng = t.rng
		local needles = pick(rng, { { RGB(44, 96, 84), RGB(52, 108, 92) }, { RGB(56, 100, 70), RGB(64, 112, 78) }, { RGB(70, 110, 112), RGB(80, 122, 124) } })
		local snow = RGB(246, 250, 255)
		column(t, base, H * 0.2, 2.6, 2.4, Vector3.zero, { RGB(96, 82, 72) }, H)
		local tiers = rng:NextInteger(5, 8)
		local y = H * 0.14
		local step = (H * 0.86) / tiers
		for k = 1, tiers do
			local f = (k - 1) / tiers
			local w = H * (0.44 - 0.36 * f) + 1
			local h = step * 1.05
			local cf = CFrame.new(base + Vector3.new(0, y + h / 2, 0)) * CFrame.Angles(0, (k % 2) * math.pi / 4 + rng:NextNumber(-0.1, 0.1), 0)
			blk(t, Vector3.new(w, h * 0.7, w), cf, needles[k % 2 + 1], "leaf")
			blk(t, Vector3.new(w * 0.86, 0.9, w * 0.86), cf * CFrame.new(0, h * 0.35 + 0.45, 0), snow, "leaf")
			if rng:NextNumber() < 0.4 then
				local a = rng:NextNumber(0, math.pi * 2)
				local p = cf.Position + Vector3.new(math.cos(a) * w * 0.45, -h * 0.35 - 0.8, math.sin(a) * w * 0.45)
				blk(t, Vector3.new(0.5, 1.6, 0.5), CFrame.new(p), RGB(214, 238, 250), "deco")
			end
			y += step
		end
		if rng:NextNumber() < 0.25 then
			local star = blk(t, Vector3.new(2, 2, 2), CFrame.new(base + Vector3.new(0, H + 1.5, 0)) * CFrame.Angles(0, math.pi / 4, math.pi / 4), RGB(170, 232, 255), "deco", Enum.Material.Neon)
			star.Name = "IceStar"
		end
	end,
}

STYLE.CrystalTree = {
	H = { 18, 34 },
	Crown = 0.24,
	Trunk = 2.4,
	Build = function(t: T, base: Vector3, H: number)
		local rng = t.rng
		local ice = { RGB(176, 214, 238), RGB(156, 202, 232) }
		local top = column(t, base, H * 0.6, 2.4, 1.6, leanVec(rng, 0.08), ice, 3)
		local glow = pick(rng, { RGB(150, 228, 255), RGB(180, 200, 255), RGB(160, 255, 230) })
		local n = rng:NextInteger(5, 8)
		for k = 1, n do
			local from = base:Lerp(top, rng:NextNumber(0.6, 1))
			local a = k / n * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
			local len = H * rng:NextNumber(0.18, 0.32)
			local to = from + Vector3.new(math.cos(a) * len * 0.6, len, math.sin(a) * len * 0.6)
			beam(t, from, to, rng:NextNumber(1, 1.8), glow, "leaf", Enum.Material.Neon)
		end
		if rng:NextNumber() < 0.35 then
			local l = Instance.new("PointLight")
			l.Color = glow
			l.Range = 24
			l.Brightness = 1.2
			l.Shadows = false
			l.Parent = blk(t, Vector3.new(1.4, 1.4, 1.4), CFrame.new(top), glow, "deco", Enum.Material.Neon)
		end
	end,
}

STYLE.Charred = {
	H = { 18, 40 },
	Crown = 0.24,
	Trunk = 2.6,
	Build = function(t: T, base: Vector3, H: number)
		local rng = t.rng
		local char = { RGB(40, 36, 38), RGB(52, 46, 46) }
		local ember = RGB(255, 112, 30)
		local top = column(t, base, H * 0.7, 3, 1.8, leanVec(rng, 0.14), char, 3, rng:NextNumber(0.08, 0.2))
		local tips = { top }
		for _ = 1, rng:NextInteger(3, 5) do
			local from = base:Lerp(top, rng:NextNumber(0.45, 0.95))
			local a = rng:NextNumber(0, math.pi * 2)
			local len = H * rng:NextNumber(0.15, 0.3)
			local to = from + Vector3.new(math.cos(a) * len, len * rng:NextNumber(0.4, 0.9), math.sin(a) * len)
			beam(t, from, to, 1.2, char[1])
			-- a twig off the branch
			local a2 = a + rng:NextNumber(-1, 1)
			local tw = to + Vector3.new(math.cos(a2) * len * 0.4, len * 0.4, math.sin(a2) * len * 0.4)
			beam(t, to, tw, 0.7, char[2], "deco")
			table.insert(tips, tw)
		end
		-- glowing cracks up the trunk
		for _ = 1, rng:NextInteger(2, 3) do
			local f = rng:NextNumber(0.1, 0.6)
			local p = base:Lerp(top, f)
			local a = rng:NextNumber(0, math.pi * 2)
			blk(t, Vector3.new(0.4, rng:NextNumber(2, 4), 0.4), CFrame.new(p + Vector3.new(math.cos(a) * 1.4, 0, math.sin(a) * 1.4)), ember, "deco", Enum.Material.Neon)
		end
		-- ember blossoms on some
		if rng:NextNumber() < 0.35 then
			for _, tip in tips do
				blk(t, Vector3.new(1.6, 1.6, 1.6), CFrame.new(tip) * CFrame.Angles(0, rng:NextNumber(0, 1.5), 0), ember, "deco", Enum.Material.Neon)
			end
			local e = Instance.new("ParticleEmitter")
			e.Texture = VfxTextures.Glow
			e.Color = ColorSequence.new(RGB(255, 210, 120), RGB(255, 80, 20))
			e.LightEmission = 1
			e.Size = NumberSequence.new(0.35, 0)
			e.Lifetime = NumberRange.new(2, 3.5)
			e.Rate = 3
			e.Speed = NumberRange.new(1, 3)
			e.Acceleration = Vector3.new(0, 1.5, 0)
			e.SpreadAngle = Vector2.new(60, 60)
			e.Parent = blk(t, Vector3.new(1, 1, 1), CFrame.new(top), ember, "deco", Enum.Material.Neon)
		end
	end,
}

-- Forests per biome ----------------------------------------------------------------------------------------
-- Styles = { {style, weight, nearWater?} }, Step = grid spacing, Grove/Open = chance inside / outside
-- the groves (noise patches), Cut = grove threshold (higher = fewer, smaller groves)

local FOREST = {
	Fernwood = { Styles = { { "Jungle", 4 }, { "Palm", 2, true } }, Step = 30, Grove = 0.62, Open = 0.04, Cut = -0.05, Seed = 11 },
	-- v124 Shipwreck Bay: tall curved beach palms everywhere, mangroves near the water
	Riverbend = { Styles = { { "TropicPalm", 5 }, { "Mangrove", 3, true } }, Step = 32, Grove = 0.5, Open = 0.07, Cut = 0.0, Seed = 12 },
	TarPits = { Styles = { { "Gumdrop", 3 }, { "CottonCloud", 3 }, { "Swirl", 2 } }, Step = 36, Grove = 0.5, Open = 0.05, Cut = 0.0, Seed = 13 },
	Redstone = { Styles = { { "BrickTree", 3 }, { "ToyBall", 2 } }, Step = 36, Grove = 0.45, Open = 0.05, Cut = 0.05, Seed = 14 },
	Mirelight = { Styles = { { "FrostPine", 5 }, { "CrystalTree", 1 } }, Step = 30, Grove = 0.6, Open = 0.05, Cut = -0.05, Seed = 15 },
	Cinder = { Styles = { { "Charred", 1 } }, Step = 42, Grove = 0.38, Open = 0.06, Cut = 0.05, Seed = 16 },
}
BlockTrees.Styles = STYLE

local function nearLandmark(x: number, z: number, r: number): boolean
	for _, l in Landmarks do
		if (l.Pos - Vector2.new(x, z)).Magnitude < r then
			return true
		end
	end
	return false
end

local function nearCamp(x: number, z: number, r: number): boolean
	for _, b in Biomes do
		if b.Camp and (b.Camp - Vector2.new(x, z)).Magnitude < (BiomesConfig.CampPadRadius or 44) + r then
			return true
		end
	end
	return false
end

-- one flat block height of plain ground under the trunk, or nil
local function flatUnder(x: number, z: number, r: number, biome: string): number?
	local h
	for _, o in { { 0, 0 }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		local c = WS.CellAt(x + o[1] * r, z + o[2] * r)
		if c.Biome ~= biome or c.Kind ~= "ground" or c.Tier or (h and c.H ~= h) then
			return nil
		end
		h = c.H
	end
	return h
end

local function choose(rng: Random, styles, nearWater: boolean): string
	local total = 0
	for _, s in styles do
		if not s[3] or nearWater then
			total += s[2]
		end
	end
	local roll = rng:NextNumber(0, total)
	for _, s in styles do
		if not s[3] or nearWater then
			roll -= s[2]
			if roll <= 0 then
				return s[1]
			end
		end
	end
	return styles[1][1]
end

-- Build one tree of `style` at ground point `base`, `size` 0..1 picks its height. Returns the model.
function BlockTrees.Grow(parent: Instance, style: string, base: Vector3, size: number, seed: number): Model
	local s = STYLE[style]
	local model = Instance.new("Model")
	model.Name = "BlockTree_" .. style
	local kit = VoxelKit.new(model, seed)
	local t: T = { kit = kit, parent = model, rng = Random.new(seed) }
	s.Build(t, base, s.H[1] + (s.H[2] - s.H[1]) * size)
	model.Parent = parent
	return model
end

function BlockTrees.Forest(parent: Instance): { [string]: number }
	local root = Instance.new("Folder")
	root.Name = "BlockTrees"
	local report = {}
	for biome, spec in FOREST do
		local def = Biomes[biome]
		local folder = Instance.new("Folder")
		folder.Name = biome
		folder.Parent = root
		local rng = Random.new(spec.Seed * 101)
		local placed = 0
		local R = def.Radius * 1.6
		local step = spec.Step
		local row = 0
		for gx = def.Center.X - R, def.Center.X + R, step do
			row += 1
			for gz = def.Center.Y - R, def.Center.Y + R, step do
				local x = gx + rng:NextNumber(-step * 0.45, step * 0.45)
				local z = gz + rng:NextNumber(-step * 0.45, step * 0.45)
				local roll = rng:NextNumber()
				local sizeRoll = rng:NextNumber() ^ 1.5 -- most trees mid-sized, a few giants
				local styleRoll = rng:NextInteger(1, 1000000)
				local c = WS.CellAt(x, z)
				if c.Biome == biome and c.Kind == "ground" and not c.Tier then
					local grove = math.noise(x / 120, z / 120, spec.Seed + 0.37) + 0.4 * math.noise(x / 45, z / 45, spec.Seed + 5.1) > spec.Cut
					if roll < (if grove then spec.Grove else spec.Open) then
						local srng = Random.new(styleRoll)
						local nearWater = false
						for _, o in { { 40, 0 }, { -40, 0 }, { 0, 40 }, { 0, -40 } } do
							if WS.CellAt(x + o[1], z + o[2]).Kind == "water" then
								nearWater = true
							end
						end
						local style = choose(srng, spec.Styles, nearWater)
						local st = STYLE[style]
						local H = st.H[1] + (st.H[2] - st.H[1]) * sizeRoll
						local crown = H * st.Crown
						if Network.RoadDist(x, z) > Network.RoadHalf + 3 + math.max(st.Trunk + 2, crown * 0.55)
							and Network.PathDist(x, z) > st.Trunk + 4
							and not Network.OnBridge(x, z, crown)
							and not nearLandmark(x, z, 34 + crown)
							and not nearCamp(x, z, crown + 4)
							and Kit.IsFree(x, z, math.max(st.Trunk + 2, crown * 0.75))
						then
							local h = flatUnder(x, z, st.Trunk + 1, biome)
							if h then
								BlockTrees.Grow(folder, style, Vector3.new(x, h, z), sizeRoll, styleRoll)
								Kit.Reserve(x, z, math.max(st.Trunk + 2, crown * 0.75))
								placed += 1
							end
						end
					end
				end
			end
			if row % 2 == 0 then
				task.wait()
			end
		end
		report[biome] = placed
	end
	root.Parent = parent
	return report
end

return BlockTrees
