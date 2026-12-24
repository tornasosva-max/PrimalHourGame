-- RunBuilds (v176): what you can build with the workbench and put down in your camp, as models made of blocks.
-- The server builds the real ones, the client uses the same ones as see-through preview and as pictures, and both
-- ask RunBuilds.Check whether a place is free. Prices: Config.Survival.Bench, numbers: Config.Survival.Builds.
-- Origin = the ground in the middle, front = -Z.

local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config.Survival)
local WorldShape = require(Shared.Modules.WorldShape)

local RunBuilds = {}

local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local C3 = Color3.fromRGB
local NEON, SMOOTH, GLASS = Enum.Material.Neon, Enum.Material.SmoothPlastic, Enum.Material.Glass
local WOOD, DARK, LIGHT = C3(130, 94, 64), C3(92, 64, 44), C3(160, 126, 90)
local STEEL, STEELD, INK = C3(122, 132, 150), C3(70, 76, 94), C3(28, 26, 44)
local RED, BLUE, GOLD, WHITE = C3(222, 62, 52), C3(52, 134, 226), C3(250, 184, 48), C3(240, 240, 246)
local HAY, GREEN, STONE, AMBER = C3(232, 196, 96), C3(84, 168, 70), C3(142, 132, 114), C3(255, 160, 40)

type Bit = { S: Vector3, At: CFrame, C: Color3, M: Enum.Material?, Deco: boolean?, Name: string?, T: number? }

local function pen(): any
	local bits: { Bit } = {}
	local p = { Bits = bits }
	-- a block from corner to corner
	function p.Box(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number, c: Color3, o: any?)
		local b = o and table.clone(o) or {}
		b.S, b.At, b.C = V(x1 - x0, y1 - y0, z1 - z0), CF((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), c
		table.insert(bits, b)
	end
	-- a block with a turn; no collision
	function p.At(s: Vector3, at: CFrame, c: Color3, o: any?)
		local b = o and table.clone(o) or {}
		b.S, b.At, b.C, b.Deco = s, at, c, true
		table.insert(bits, b)
	end
	return p
end

local MAKE: { [string]: (any) -> () } = {}

function MAKE.Wall(p)
	for i = 0, 7 do -- logs with cut tops
		local x, h = -3.5 + i, 6.2 + (i % 2) * 0.55
		p.Box(x - 0.5, 0, -0.5 - (i % 2) * 0.08, x + 0.5, h, 0.5 + (i % 2) * 0.08, if i % 2 == 0 then WOOD else LIGHT)
		p.At(V(0.6, 0.5, 0.6), CF(x, h + 0.2, 0), LIGHT)
	end
	for _, y in { 1.6, 4.6 } do
		p.At(V(8.05, 0.6, 1.5), CF(0, y, 0), DARK)
	end
end

function MAKE.Gate(p)
	for _, x in { -3.5, 3.5 } do
		p.Box(x - 0.5, 0, -0.7, x + 0.5, 8, 0.7, DARK)
		p.At(V(1.3, 0.5, 1.7), CF(x, 8.2, 0), LIGHT)
	end
	p.Box(-4, 7, -0.55, 4, 7.9, 0.55, WOOD)
	for i = 0, 5 do
		p.At(V(0.96, 6.6, 0.4), CF(-2.5 + i, 3.4, 0), if i % 2 == 0 then LIGHT else WOOD, { Name = "Door" })
	end
	for _, y in { 1.4, 5.4 } do
		p.At(V(5.9, 0.5, 0.6), CF(0, y, 0), DARK, { Name = "Door" })
	end
	p.At(V(0.5, 0.5, 0.9), CF(2, 3.4, 0), GOLD, { Name = "Door", M = SMOOTH })
end

function MAKE.Strong(p)
	p.Box(-4, 0, -0.55, 4, 7, 0.55, STEEL)
	for _, x in { -4, -1.35, 1.35, 4 } do
		p.At(V(0.6, 7.3, 1.5), CF(math.clamp(x, -3.7, 3.7), 3.6, 0), STEELD)
	end
	for _, y in { 0.7, 6.5 } do
		p.At(V(8.04, 0.7, 1.4), CF(0, y, 0), GOLD)
	end
	for i = 0, 5 do
		for _, z in { -0.6, 0.6 } do
			p.At(V(0.4, 0.4, 0.2), CF(-2.5 + (i % 3) * 2.5, 2.2 + (i // 3) * 2.6, z), WHITE, { M = SMOOTH })
		end
	end
end

function MAKE.Spikes(p)
	p.Box(-3, 0, -3, 3, 0.35, 3, DARK, { Deco = true })
	for i = 0, 3 do
		for j = 0, 3 do
			local x, z = -2.25 + i * 1.5, -2.25 + j * 1.5
			local lean = ANG((j - 1.5) * 0.12, 0, -(i - 1.5) * 0.12)
			p.At(V(0.62, 1.5, 0.62), CF(x, 0.95, z) * lean, WOOD)
			p.At(V(0.34, 0.9, 0.34), CF(x, 0.95, z) * lean * CF(0, 1.1, 0), LIGHT)
		end
	end
end

function MAKE.Crate(p)
	p.Box(-2, 0, -1.6, 2, 3, 1.6, WOOD)
	for _, x in { -1.8, 1.8 } do
		p.At(V(0.6, 3.1, 3.34), CF(x, 1.52, 0), DARK)
	end
	p.At(V(4.2, 0.5, 3.4), CF(0, 0.3, 0), DARK)
	p.At(V(4.3, 0.5, 3.5), CF(0, 3.1, 0), LIGHT)
	p.At(V(0.8, 1, 0.3), CF(0, 2.6, -1.8), GOLD, { M = SMOOTH })
end

function MAKE.BedHay(p)
	p.Box(-1.9, 0, -3.3, 1.9, 0.9, 3.3, HAY)
	for i = 0, 6 do
		p.At(V(1.6, 0.3, 0.3), CF(-1.4 + (i % 3) * 1.4, 0.92, -2.6 + i * 0.8) * ANG(0, i * 1.3, 0), C3(250, 220, 130))
	end
	p.At(V(3, 0.5, 2.8), CF(0, 1, -1.4) * ANG(0, 0.06, 0), C3(150, 112, 74))
	p.At(V(2.2, 0.6, 1.1), CF(0, 1.15, 2.3), C3(214, 200, 170))
end

local function bed(p, frame: Color3, blanket: Color3, w: number, tall: number)
	p.Box(-w, 0.3, -3.4, w, 1, 3.4, frame)
	p.Box(-w - 0.2, 0, -3.6, w + 0.2, 1.7, -3, Color3.new(frame.R * 0.75, frame.G * 0.75, frame.B * 0.75))
	p.Box(-w - 0.2, 0, 3, w + 0.2, tall, 3.6, Color3.new(frame.R * 0.75, frame.G * 0.75, frame.B * 0.75))
	p.Box(-w + 0.2, 1, -3, w - 0.2, 1.6, 3, WHITE)
	p.At(V(w * 2 - 0.2, 0.75, 4.3), CF(0, 1.45, -0.95), blanket)
	p.At(V(w * 2 - 0.1, 0.5, 0.7), CF(0, 1.62, 1.2), WHITE)
	for _, x in if w > 2.2 then { -1.3, 1.3 } else { 0 } do
		p.At(V(2.1, 0.55, 1.2), CF(x, 1.85, 2.3), WHITE)
	end
end
function MAKE.Bed(p)
	bed(p, WOOD, RED, 1.8, 2.8)
end
function MAKE.BedBig(p)
	bed(p, C3(120, 70, 160), BLUE, 2.8, 4.2)
	for _, x in { -2.9, 2.9 } do
		for _, z in { -3.3, 3.3 } do
			p.Box(x - 0.25, 0, z - 0.25, x + 0.25, 6.4, z + 0.25, GOLD, { M = SMOOTH })
		end
	end
	p.At(V(6.6, 0.4, 7.4), CF(0, 6.5, 0), BLUE)
	p.At(V(6.7, 0.8, 0.3), CF(0, 6, -3.6), C3(250, 214, 90))
end

function MAKE.Clock(p) -- a sundial
	p.Box(-1.6, 0, -1.6, 1.6, 0.6, 1.6, STONE)
	p.Box(-0.7, 0.6, -0.7, 0.7, 2.8, 0.7, C3(172, 160, 138))
	p.Box(-1.5, 2.8, -1.5, 1.5, 3.2, 1.5, STONE)
	p.At(V(2.6, 0.1, 2.6), CF(0, 3.24, 0), GOLD, { M = SMOOTH })
	p.At(V(0.2, 1.5, 1.7), CF(0, 3.8, 0) * ANG(0.6, 0, 0), INK)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		p.At(V(0.26, 0.12, 0.26), CF(math.cos(a) * 1.05, 3.3, math.sin(a) * 1.05), RED)
	end
end

function MAKE.Pot(p) -- a cook pot on three legs
	for i = 0, 2 do
		local a = i / 3 * math.pi * 2
		p.At(V(0.3, 4.6, 0.3), CF(math.cos(a) * 1.1, 2.2, math.sin(a) * 1.1) * ANG(math.sin(a) * -0.28, 0, math.cos(a) * 0.28), DARK)
	end
	p.Box(-1.2, 0.9, -0.9, 1.2, 2.5, 0.9, INK)
	p.Box(-0.9, 0.9, -1.2, 0.9, 2.5, 1.2, INK)
	p.At(V(2.7, 0.3, 2), CF(0, 2.5, 0), STEELD)
	p.At(V(2, 0.3, 2.7), CF(0, 2.5, 0), STEELD)
	p.At(V(1.9, 0.2, 1.9), CF(0, 2.62, 0), C3(236, 120, 50))
	p.At(V(0.5, 0.4, 0.5), CF(0.4, 2.8, 0.2), GREEN)
	p.At(V(0.6, 0.4, 0.5), CF(-0.4, 2.8, -0.3), C3(150, 82, 40))
	p.At(V(1.4, 0.7, 1.4), CF(0, 0.4, 0) * ANG(0, 0.6, 0), AMBER, { M = NEON })
end

function MAKE.Farm(p)
	p.Box(-3, 0, -3, 3, 0.7, 3, DARK)
	p.At(V(5.2, 0.3, 5.2), CF(0, 0.68, 0), C3(96, 64, 42))
	for i = 0, 2 do
		for j = 0, 1 do
			local x, z = -1.7 + i * 1.7, -1.2 + j * 2.4
			p.At(V(1.3, 1.5, 1.3), CF(x, 1.4, z) * ANG(0, i, 0), GREEN)
			for k = 0, 2 do
				p.At(V(0.5, 0.5, 0.5), CF(x + math.cos(k * 2.1) * 0.62, 1.5 + k * 0.25, z + math.sin(k * 2.1) * 0.62), C3(255, 60, 90), { Name = "Gem", M = SMOOTH })
			end
		end
	end
end

function MAKE.Torch(p)
	p.Box(-0.4, 0, -0.4, 0.4, 5.4, 0.4, DARK)
	p.Box(-1, 0, -1, 1, 0.6, 1, STONE)
	p.At(V(1.4, 0.8, 1.4), CF(0, 5.6, 0), STEELD)
	p.At(V(1, 1.4, 1), CF(0, 6.6, 0) * ANG(0, 0.5, 0), AMBER, { M = NEON, Name = "Lamp" })
	p.At(V(0.6, 1.3, 0.6), CF(0, 7.2, 0) * ANG(0, 0.2, 0), C3(255, 220, 90), { M = NEON })
end

function MAKE.Radar(p)
	p.Box(-1.5, 0, -1.5, 1.5, 0.8, 1.5, STEELD)
	p.Box(-0.4, 0.8, -0.4, 0.4, 4.6, 0.4, STEEL)
	p.At(V(3.8, 0.5, 2.6), CF(0, 5, 0) * ANG(-0.7, 0, 0), WHITE)
	p.At(V(2.6, 0.5, 3.8), CF(0, 5, 0) * ANG(-0.7, 0, 0), WHITE)
	p.At(V(0.3, 1.6, 0.3), CF(0, 5.5, -0.6) * ANG(-0.7, 0, 0), RED)
	p.At(V(1.6, 1.2, 0.3), CF(0, 1.6, -1), INK)
	p.At(V(1.3, 0.9, 0.1), CF(0, 1.6, -1.18), C3(90, 255, 130), { M = NEON })
end

function MAKE.Drill(p) -- digs up amber for the fire
	for _, x in { -1.9, 1.9 } do
		p.At(V(0.6, 8, 0.6), CF(x * 0.72, 3.8, 0) * ANG(0, 0, x * 0.12), GOLD)
	end
	p.Box(-2.6, 0, -2, 2.6, 0.7, 2, STEELD)
	p.At(V(2.4, 0.7, 1.4), CF(0, 7.4, 0), GOLD)
	p.Box(-0.9, 3.6, -0.9, 0.9, 5.4, 0.9, RED)
	for i = 0, 3 do
		p.At(V(1.2 - i * 0.22, 0.5, 1.2 - i * 0.22), CF(0, 3 - i * 0.6, 0) * ANG(0, i * 0.7, 0), STEEL, { Name = "Bit" })
	end
	p.At(V(1.4, 1, 1.2), CF(-1.6, 1.1, -1.2) * ANG(0, 0.4, 0.2), AMBER, { M = NEON })
	p.At(V(0.9, 0.8, 0.9), CF(1.5, 1, 1.2) * ANG(0.2, 0.9, 0), AMBER, { M = NEON })
end

function MAKE.Time(p) -- jumps over a night
	p.Box(-2.4, 0, -2.4, 2.4, 0.7, 2.4, C3(60, 48, 120))
	for _, x in { -1.9, 1.9 } do
		p.Box(x - 0.35, 0.7, -0.35, x + 0.35, 6, 0.35, STEELD)
		p.At(V(0.9, 0.5, 0.9), CF(x, 6.2, 0), GOLD)
	end
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		p.At(V(1.35, 0.5, 0.5), CF(math.cos(a) * 1.6, 3.5 + math.sin(a) * 1.6, 0) * ANG(0, 0, a + math.pi / 2), C3(180, 110, 255), { M = NEON })
	end
	p.At(V(0.24, 1.2, 0.2), CF(0, 4, -0.1), WHITE, { M = NEON })
	p.At(V(0.9, 0.24, 0.2), CF(0.4, 3.5, -0.1), WHITE, { M = NEON })
end

local cache: { [string]: { Bit } } = {}
local function bitsOf(id: string): { Bit }
	if not cache[id] then
		local p = pen()
		MAKE[id](p)
		cache[id] = p.Bits
	end
	return cache[id]
end

function RunBuilds.Has(id: string): boolean
	return MAKE[id] ~= nil
end

function RunBuilds.Build(id: string): Model
	local m = Instance.new("Model")
	m.Name = id
	local root = Instance.new("Part") -- (the pivot: on the ground, never seen)
	root.Name, root.Size, root.Transparency = "Root", V(1, 0.2, 1), 1
	root.Anchored, root.CanCollide, root.CanQuery, root.CanTouch, root.CastShadow = true, false, false, false, false
	root.Parent = m
	m.PrimaryPart = root
	for _, b in bitsOf(id) do
		local part = Instance.new("Part")
		part.Anchored, part.CanTouch = true, false
		part.Size, part.CFrame, part.Color = b.S, b.At, b.C
		part.Material = b.M or Enum.Material.Plastic
		part.TopSurface = if b.M then Enum.SurfaceType.Smooth else Enum.SurfaceType.Studs
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.CanCollide, part.CanQuery, part.CastShadow = not b.Deco, not b.Deco, not b.Deco
		part.Transparency = b.T or 0
		part.Name = b.Name or "Block"
		part.Parent = m
	end
	m:SetAttribute("Id", id)
	return m
end

function RunBuilds.Picture(parent: Instance, id: string, size: number, props: { [string]: any }?): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.Name = "Picture"
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromOffset(size, size)
	vp.Ambient, vp.LightColor, vp.LightDirection = C3(205, 200, 210), C3(255, 250, 235), V(-0.5, -1, 0.7)
	for k, v in props or {} do
		(vp :: any)[k] = v
	end
	local m = RunBuilds.Build(id)
	m.Parent = vp
	local at, box = m:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.CFrame = CFrame.lookAt(at.Position + V(0.8, 0.62, -1).Unit * (box.Magnitude * 1.95), at.Position)
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Parent = parent
	return vp
end

-- Where it can stand -------------------------------------------------------------------------------------------------

local FLAT = V(1, 0, 1)

-- do two flat boxes touch? (h = half sizes)
local function touch(a: CFrame, ah: Vector3, b: CFrame, bh: Vector3): boolean
	local to = (b.Position - a.Position) * FLAT
	for _, axis in { a.RightVector, a.LookVector, b.RightVector, b.LookVector } do
		local ra = math.abs(a.RightVector:Dot(axis)) * ah.X + math.abs(a.LookVector:Dot(axis)) * ah.Z
		local rb = math.abs(b.RightVector:Dot(axis)) * bh.X + math.abs(b.LookVector:Dot(axis)) * bh.Z
		if math.abs(to:Dot(axis)) >= ra + rb then
			return false
		end
	end
	return true
end

-- others = { { Id, CFrame } }, light = the safe circle. Returns fine?, and a short reason when not
function RunBuilds.Check(id: string, cf: CFrame, light: number, others: { any }): (boolean, string?)
	local def = Config.Builds[id]
	local pos = cf.Position * FLAT
	if pos.Magnitude > light + (def.Far or 8) then
		return false, "Too far from the fire!"
	end
	local half = def.Size / 2
	if pos.Magnitude < 6.5 + math.min(half.X, half.Z) then
		return false, "Too close to the fire!"
	end
	for _, spot in { Config.BenchPos, Config.Grinder.Pos } do
		if touch(cf, half, CFrame.lookAt(spot, Vector3.zero), V(4.4, 0, 4)) then
			return false, "Not here!"
		end
	end
	local cell = WorldShape.CellAt(pos.X, pos.Z)
	if cell.Kind == "water" or cell.Kind == "wall" or cell.Kind == "bank" or cell.Bridge then
		return false, "Not here!"
	end
	for _, o in others do
		local od = Config.Builds[o.Id]
		local oh = od.Size / 2
		local a, b = half, oh
		if def.Snap and od.Snap then -- (walls may meet at a corner)
			a, b = half - V(0.9, 0, 0.3), oh - V(0.9, 0, 0.3)
		else
			a, b = half - V(0.1, 0, 0.1), oh - V(0.1, 0, 0.1)
		end
		if ((o.CFrame.Position - pos) * FLAT).Magnitude < 14 and touch(cf, a, o.CFrame, b) then
			return false, "Something is in the way!"
		end
	end
	-- trees, rocks, houses (a bit over the ground, so the ground itself doesn't count)
	local world = workspace:FindFirstChild("World")
	if world then
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { world }
		params.RespectCanCollide = true
		for _, part in workspace:GetPartBoundsInBox(cf * CFrame.new(0, 3.2, 0), V(def.Size.X - 0.4, 3, math.max(1, def.Size.Z - 0.4)), params) do
			local m = part.Parent
			if not (m and (m:HasTag("RunBuild") or m:HasTag("RunItem"))) then
				return false, "Something is in the way!"
			end
		end
	end
	return true, nil
end

-- walls jump to the end of the wall next to them
function RunBuilds.Snap(id: string, cf: CFrame, others: { any }): CFrame
	local def = Config.Builds[id]
	if not def.Snap then
		return cf
	end
	local best, gap = cf, 3.6
	local w = def.Size.X / 2
	for _, o in others do
		local od = Config.Builds[o.Id]
		if od.Snap then
			for _, s in { -1, 1 } do
				local tip = o.CFrame.Position + o.CFrame.RightVector * s * od.Size.X / 2
				for _, k in { -1, 1 } do
					local at = tip + cf.RightVector * k * w
					local g = ((at - cf.Position) * FLAT).Magnitude
					if g < gap then
						best, gap = CFrame.new(at.X, cf.Y, at.Z) * cf.Rotation, g
					end
				end
			end
		end
	end
	return best
end

return RunBuilds