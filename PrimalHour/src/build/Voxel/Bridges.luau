-- Bridges (edit time): builds every bridge Network.Get() found, over the water between biomes and
-- across the river. Each one is styled like the biome you walk INTO (the higher-tier side):
--   Riverbend / Fernwood: wooden planks, log posts, stone piers
--   TarPits (Candy):      wafer deck, candy-cane posts, chocolate piers
--   Redstone (Toy):       stacked toy bricks
--   Mirelight (Ice Age):  packed ice blocks, snow posts, icicles
--   Cinder (Magma):       basalt slabs with little lava lanterns
-- Parts go in workspace.Landscape.Bridges so ground raycasts (dinos, props, items) stand on them.
--   require(game.ServerStorage.Build.Voxel.Bridges).Build()

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WS = require(ReplicatedStorage.Shared.Modules.WorldShape)
local VoxelKit = require(script.Parent.VoxelKit)
local Network = require(script.Parent.Network)
local Gateways = require(script.Parent.Gateways)

local RGB = VoxelKit.RGB
local Shade = VoxelKit.Shade

local Bridges = {}

local WIDTH = Network.BridgeHalf * 2 -- v123: 22-stud decks (two cars side by side, with room to spare)
local PLANK = 2 -- deck plank length along the bridge
local BAY = 6 -- planks between posts
local LAMP = RGB(255, 206, 120) -- warm lamp glow (styles may have their own)

type Style = {
	Deck: { Color3 },
	Beam: Color3,
	Post: { Color3 }, -- stacked bands bottom -> top (repeats)
	Cap: Color3,
	Rail: Color3,
	Pier: { Color3 },
	MidRail: boolean,
	Lantern: Color3?,
	Icicles: Color3?,
	PierW: number,
}

local STYLES: { [string]: Style } = {
	Wood = {
		Deck = { RGB(150, 108, 70), RGB(138, 98, 63), RGB(158, 116, 76) },
		Beam = RGB(104, 74, 50),
		Post = { RGB(112, 80, 54) },
		Cap = RGB(96, 68, 46),
		Rail = RGB(128, 92, 60),
		Pier = { RGB(128, 124, 116), RGB(116, 112, 104) },
		MidRail = true,
		PierW = 4,
	},
	Candy = {
		Deck = { RGB(226, 186, 128), RGB(212, 170, 112) }, -- wafer
		Beam = RGB(120, 76, 52),
		Post = { RGB(240, 236, 228), RGB(196, 78, 76) }, -- candy cane
		Cap = RGB(196, 78, 76),
		Rail = RGB(226, 150, 164),
		Pier = { RGB(106, 66, 46), RGB(92, 56, 40) }, -- chocolate
		MidRail = false,
		Lantern = RGB(255, 150, 200),
		PierW = 4,
	},
	Toy = {
		Deck = { RGB(74, 122, 186), RGB(84, 132, 194) },
		Beam = RGB(60, 100, 160),
		Post = { RGB(228, 184, 72) },
		Cap = RGB(198, 82, 70),
		Rail = RGB(198, 82, 70),
		Pier = { RGB(228, 184, 72), RGB(94, 158, 100) }, -- stacked bricks
		MidRail = false,
		Lantern = RGB(255, 214, 90),
		PierW = 4,
	},
	Ice = {
		Deck = { RGB(196, 222, 236), RGB(182, 212, 230) },
		Beam = RGB(150, 190, 214),
		Post = { RGB(236, 242, 246) },
		Cap = RGB(168, 206, 228),
		Rail = RGB(170, 206, 226),
		Pier = { RGB(150, 194, 220), RGB(136, 182, 210) },
		MidRail = true,
		Icicles = RGB(214, 236, 246),
		Lantern = RGB(150, 225, 255),
		PierW = 4,
	},
	Basalt = {
		Deck = { RGB(72, 68, 70), RGB(62, 59, 62), RGB(80, 74, 74) },
		Beam = RGB(48, 46, 50),
		Post = { RGB(54, 51, 55) },
		Cap = RGB(44, 42, 46),
		Rail = RGB(58, 55, 58),
		Pier = { RGB(50, 48, 52), RGB(42, 40, 44) },
		MidRail = false,
		Lantern = RGB(255, 140, 60),
		PierW = 4,
	},
}

local BY_BIOME = {
	Fernwood = "Wood",
	Riverbend = "Wood",
	TarPits = "Candy",
	Redstone = "Toy",
	Mirelight = "Ice",
	Cinder = "Basalt",
}

-- v138: an invisible marker at every gateway arch (ReplicatedStorage.GateSpots). Each player's client puts
-- a glowing barrier on the arches into biomes they haven't opened yet (BiomeLockController).
-- CFrame: road level under the arch, LookVector = into the biome. Attributes Biome (this side), Other.
local spotFolder: Folder? = nil
local function addSpot(pos: Vector3, inward: Vector2, biome: string, other: string)
	if not spotFolder then
		return
	end
	local o = pos + Vector3.new(inward.X, 0, inward.Y) * 6
	local p = Instance.new("Part")
	p.Name = "GateSpot"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(WIDTH + 10, 1, 1)
	p.CFrame = CFrame.lookAt(o, o + Vector3.new(inward.X, 0, inward.Y))
	p:SetAttribute("Biome", biome)
	p:SetAttribute("Other", other)
	p.Parent = spotFolder
end
Bridges.AddSpot = addSpot

local function buildOne(kit, br, index: number): number
	local style = STYLES[BY_BIOME[br.Style] or "Wood"]
	local model = Instance.new("Model")
	model.Name = `Bridge_{br.Style}_{index}`
	model:SetAttribute("Style", br.Style)
	model:SetAttribute("Kind", br.Kind)
	model.Parent = kit.Parent
	local before = kit.Count

	local a, b = br.A.Pos, br.B.Pos
	local a2, b2 = Vector2.new(a.X, a.Z), Vector2.new(b.X, b.Z)
	local dir = (b2 - a2).Unit
	-- reach 2 studs further onto land at both ends
	a2 -= dir * 2
	b2 += dir * 2
	local len = (b2 - a2).Magnitude
	local right = Vector2.new(-dir.Y, dir.X)
	local arch = math.clamp(len * 0.07, 2, 8)
	local function deckY(t: number): number
		return a.Y + (b.Y - a.Y) * t + 0.4 + arch * math.sin(math.pi * t)
	end
	local function at(t: number, side: number, up: number): Vector3
		local p = a2:Lerp(b2, t) + right * side
		return Vector3.new(p.X, deckY(t) + up, p.Y)
	end
	-- frame at t looking along the (sloped) deck
	local function frame(t0: number, t1: number, side: number, up: number): (CFrame, number)
		local p0, p1 = at(t0, side, up), at(t1, side, up)
		local mid = (p0 + p1) / 2
		return CFrame.lookAt(mid, p1), (p1 - p0).Magnitude
	end
	local function put(size: Vector3, cf: CFrame, color: Color3, opts: any?)
		local o = opts or {}
		o.parent = model
		return kit:Block(size, cf, color, o)
	end

	local n = math.max(4, math.floor(len / PLANK + 0.5))
	-- deck planks (tops follow the arch; the edge band is a shade darker)
	for k = 1, n do
		local t0, t1 = (k - 1) / n, k / n
		local cf, l = frame(t0, t1, 0, -0.4)
		local col = style.Deck[(k - 1) % #style.Deck + 1]
		put(Vector3.new(WIDTH, 1, l - 0.15), cf, col, { name = "Deck" })
		-- kerbs along both edges
		for _, s in { -1, 1 } do
			local kcf = frame(t0, t1, s * (WIDTH / 2 - 0.6), 0.4)
			put(Vector3.new(1.2, 0.8, l + 0.02), kcf, Shade(col, 0.82), { name = "Kerb" })
		end
	end
	-- stringers under the deck
	local bays = math.max(1, math.floor(n / BAY + 0.5))
	for k = 1, bays do
		local t0, t1 = (k - 1) / bays, k / bays
		for _, s in { -1, 1 } do
			local cf, l = frame(t0, t1, s * (WIDTH / 2 - 1.6), -1.8)
			put(Vector3.new(2, 1.8, l + 0.4), cf, style.Beam, { name = "Stringer" })
			local mcf, ml = frame(t0, t1, s * 4, -1.8)
			put(Vector3.new(2, 1.8, ml + 0.4), mcf, style.Beam, { name = "Stringer" })
		end
	end
	-- posts + rails, piers where there is water under the post
	local postT = {}
	for k = 0, bays do
		table.insert(postT, k / bays)
	end
	local postH = 4.6
	for idx, t in postT do
		for _, s in { -1, 1 } do
			local base = at(t, s * (WIDTH / 2 - 0.9), 0)
			-- post as stacked bands (candy cane stripes / bricks / plain)
			local bands = #style.Post
			local bandH = if bands > 1 then 1.15 else postH
			local y = base.Y
			local band = 0
			while y < base.Y + postH - 0.01 do
				local h = math.min(bandH, base.Y + postH - y)
				band += 1
				put(Vector3.new(1.8, h, 1.8), CFrame.new(base.X, y + h / 2, base.Z), style.Post[(band - 1) % bands + 1], { name = "Post" })
				y += h
			end
			put(Vector3.new(2.3, 0.6, 2.3), CFrame.new(base.X, base.Y + postH + 0.3, base.Z), style.Cap, { name = "PostCap" })
			-- a lamp on every other post (a real light on every fourth: they light the deck at night)
			if idx % 2 == 1 then
				local lamp = put(Vector3.new(1.2, 1.2, 1.2), CFrame.new(base.X, base.Y + postH + 1.2, base.Z), style.Lantern or LAMP, { name = "Lantern", deco = true, studs = false, mat = Enum.Material.Neon })
				if idx % 4 == 1 then
					local light = Instance.new("PointLight")
					light.Color = style.Lantern or LAMP
					light.Range = 22
					light.Brightness = 1.4
					light.Shadows = false
					light.Parent = lamp
				end
			end
			-- pier down to the bed where the post stands over water (keeps the middle of the span free
			-- for boats)
			local c = WS.CellAt(base.X, base.Z)
			local fromMid = math.abs(t - 0.5) * len
			if c.Kind == "water" and fromMid > 12 then
				local top = base.Y - 2
				local bottom = WS.BedLevel - 1
				local pw = style.PierW
				local seg = if #style.Pier > 1 then 2 else top - bottom
				local yy, pb = bottom, 0
				while yy < top - 0.01 do
					local h = math.min(seg, top - yy)
					pb += 1
					put(Vector3.new(pw, h, pw), CFrame.new(base.X, yy + h / 2, base.Z), style.Pier[(pb - 1) % #style.Pier + 1], { name = "Pier" })
					yy += h
				end
			end
		end
	end
	-- rails between post tops (and a middle rail for the wooden/ice ones)
	for k = 1, #postT - 1 do
		for _, s in { -1, 1 } do
			local cf, l = frame(postT[k], postT[k + 1], s * (WIDTH / 2 - 0.9), postH - 0.4)
			put(Vector3.new(0.9, 0.9, l), cf, style.Rail, { name = "Rail" })
			if style.MidRail then
				local mcf, ml = frame(postT[k], postT[k + 1], s * (WIDTH / 2 - 0.9), 2)
				put(Vector3.new(0.6, 0.6, ml), mcf, Shade(style.Rail, 0.9), { name = "Rail", deco = true })
			end
		end
	end
	-- icicles hanging off the ice deck edges
	if style.Icicles then
		local rng = Random.new(index * 17)
		for k = 1, n do
			if rng:NextNumber() < 0.6 then
				local t = (k - 0.5) / n
				local s = if rng:NextNumber() < 0.5 then -1 else 1
				local p = at(t, s * (WIDTH / 2 - 0.3), -0.8)
				local h = rng:NextNumber(0.8, 2.2)
				put(Vector3.new(0.4, h, 0.4), CFrame.new(p.X, p.Y - h / 2, p.Z), style.Icicles, { name = "Icicle", deco = true, studs = false })
			end
		end
	end
	-- v123: a giant gateway over the road at both ends of a border bridge, themed like that side
	if br.Kind == "Border" then
		Gateways.Build(kit, model, a, -dir, br.A.Biome, br.B.Biome, index * 7 + 1)
		Gateways.Build(kit, model, b, dir, br.B.Biome, br.A.Biome, index * 7 + 2)
		addSpot(a, -dir, br.A.Biome, br.B.Biome)
		addSpot(b, dir, br.B.Biome, br.A.Biome)
	end
	return kit.Count - before
end

function Bridges.Build(): { [string]: any }
	local land = workspace:FindFirstChild("Landscape") or Instance.new("Folder")
	land.Name = "Landscape"
	land.Parent = workspace
	local old = land:FindFirstChild("Bridges")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Bridges"
	local oldSpots = ReplicatedStorage:FindFirstChild("GateSpots")
	if oldSpots then
		oldSpots:Destroy()
	end
	spotFolder = Instance.new("Folder")
	spotFolder.Name = "GateSpots"
	spotFolder.Parent = ReplicatedStorage
	local kit = VoxelKit.new(folder, 7)
	local net = Network.Get()
	local report = { bridges = 0, parts = 0 }
	for i, br in net.Bridges do
		report.parts += buildOne(kit, br, i)
		report.bridges += 1
	end
	folder.Parent = land
	report.zfixes = require(script.Parent.Parent.Polish).FinishWorld() -- (v145) no flicker / light stacks
	return report
end

-- v138: (re)make only ReplicatedStorage.GateSpots, without rebuilding the bridges.
--   require(game.ServerStorage.Build.Voxel.Bridges).BuildSpots()
function Bridges.BuildSpots(): number
	local oldSpots = ReplicatedStorage:FindFirstChild("GateSpots")
	if oldSpots then
		oldSpots:Destroy()
	end
	spotFolder = Instance.new("Folder")
	spotFolder.Name = "GateSpots"
	spotFolder.Parent = ReplicatedStorage
	local n = 0
	for _, br in Network.Get().Bridges do
		if br.Kind == "Border" then
			local a, b = br.A.Pos, br.B.Pos
			local dir = (Vector2.new(b.X, b.Z) - Vector2.new(a.X, a.Z)).Unit
			addSpot(a, -dir, br.A.Biome, br.B.Biome)
			addSpot(b, dir, br.B.Biome, br.A.Biome)
			n += 2
		end
	end
	return n
end

return Bridges
