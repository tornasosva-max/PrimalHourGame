-- RunHalls (v180): five raid buildings that are nothing like each other (the sixth, the Lost Hotel, is in RunForts).
--   Plane     AIR HANGAR      one giant hall with a whole plane in it
--   Temple    OLD TEMPLE      open air: three big stone steps with fires on them and a shrine on top
--   Tower     RADIO STATION   a low bunker, and a roof deck with the mast that you reach by a ramp inside
--   Crystals  AMBER FACTORY   a deep hall and a raised half behind it, amber breaks through everywhere
--   Lab       DINO LAB        a lobby, a wing on each side and a big round core behind them
-- What you do in them is in Survival/RaidGoals. Here: the walls, and Spots = where the things for it stand.
-- PLANS says which rooms there are and how you get from one to the next (RunForts.Fort finds the way with it):
--   Rooms { x0, z0, x1, z1, floor, ceiling }   Links { A, B, P = point on A's side, Q = on B's side, Ramp? }
--   Ramp { x0, x1, z where it starts, z where it ends, height there, height there }
-- The front is -Z. Everything stays inside a circle of 58 studs (the flat ground under it, RunShape).

local Shared = game:GetService("ReplicatedStorage").Shared
local BlockKit = require(Shared.Modules.BlockKit)
local RunProps = require(script.Parent.RunProps)
local RunSkin = require(script.Parent.RunSkin)

local RunHalls = {}

local RGB = Color3.fromRGB
local C = RunProps.Colors
local pen = RunProps.Pen
local NEON, GLASS = Enum.Material.Neon, Enum.Material.Glass
local Shade = BlockKit.Shade
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local NOSTUD = { studs = false }
local DECO = { studs = false, deco = true }

RunHalls.Plans = {
	Plane = {
		Front = -38,
		Rooms = { { -34, -38, 34, 38, 0, 30 } },
		Links = {},
	},
	Temple = {
		Front = -40, Open = true,
		Rooms = { { -34, -40, 34, -10, 0, 30 }, { -30, -10, 30, 14, 7, 36 }, { -24, 14, 24, 38, 14, 44 } },
		Links = {
			{ A = 1, B = 2, P = V(0, 0, -28), Q = V(0, 7, -6.5), Ramp = { -7, 7, -24, -10, 0, 7 } },
			{ A = 2, B = 3, P = V(0, 7, -4), Q = V(0, 14, 17.5), Ramp = { -6, 6, 0, 14, 7, 14 } },
		},
	},
	Tower = {
		Front = -36,
		Rooms = { { -30, -36, 30, 14, 0, 11 }, { -30, -36, 30, 36, 12, 40 } },
		Links = { { A = 1, B = 2, P = V(25, 0, -24), Q = V(25, 12, 8.5), Ramp = { 20, 30, -20, 5, 0, 12 } } },
	},
	Crystals = {
		Front = -38,
		Rooms = { { -34, -38, 34, 6, 0, 28 }, { -34, 6, 34, 38, 8, 28 } },
		Links = {
			{ A = 1, B = 2, P = V(-25, 0, -14), Q = V(-25, 8, 9.5), Ramp = { -30, -20, -10, 6, 0, 8 } },
			{ A = 1, B = 2, P = V(25, 0, -14), Q = V(25, 8, 9.5), Ramp = { 20, 30, -10, 6, 0, 8 } },
		},
	},
	Lab = {
		Front = -38,
		Rooms = { { -13, -38, 13, -2, 0, 15 }, { -37, -38, -13, -2, 0, 15 }, { 13, -38, 37, -2, 0, 15 }, { -37, -2, 37, 38, 0, 26 } },
		Links = {
			{ A = 1, B = 2, P = V(-9.5, 0, -20), Q = V(-16.5, 0, -20) },
			{ A = 1, B = 3, P = V(9.5, 0, -20), Q = V(16.5, 0, -20) },
			{ A = 1, B = 4, P = V(0, 0, -5.5), Q = V(0, 0, 1.5) },
		},
	},
}

-- Building blocks -----------------------------------------------------------------------------------------------------

-- a wall along x (at z) or along z (at x), with holes { from, to, height }
local function wallX(p: any, z: number, x0: number, x1: number, y0: number, y1: number, col: Color3, o: any, holes: { { number } }?)
	local at = x0
	for _, h in holes or {} do
		if h[1] > at then
			p:Box(at, y0, z - 0.7, h[1], y1, z + 0.7, col, o)
		end
		if y0 + h[3] < y1 then
			p:Box(h[1], y0 + h[3], z - 0.7, h[2], y1, z + 0.7, col, o)
		end
		at = h[2]
	end
	if at < x1 then
		p:Box(at, y0, z - 0.7, x1, y1, z + 0.7, col, o)
	end
end
local function wallZ(p: any, x: number, z0: number, z1: number, y0: number, y1: number, col: Color3, o: any, holes: { { number } }?)
	local at = z0
	for _, h in holes or {} do
		if h[1] > at then
			p:Box(x - 0.7, y0, at, x + 0.7, y1, h[1], col, o)
		end
		if y0 + h[3] < y1 then
			p:Box(x - 0.7, y0 + h[3], h[1], x + 0.7, y1, h[2], col, o)
		end
		at = h[2]
	end
	if at < z1 then
		p:Box(x - 0.7, y0, at, x + 0.7, y1, z1, col, o)
	end
end

-- steps you see and a smooth ramp you walk on
local function ramp(p: any, cf: CFrame, floors: Instance, r: { number }, a: Color3, b: Color3)
	local x0, x1, za, zb, ya, yb = r[1], r[2], r[3], r[4], r[5], r[6]
	local n = math.floor((yb - ya) + 0.5)
	for k = 0, n - 1 do
		local z0 = za + (zb - za) * k / n
		p:Box(x0, ya + 0.1, z0, x1, ya + (yb - ya) * (k + 0.6) / n, zb, if k % 2 == 0 then a else b, DECO)
	end
	local w = Instance.new("WedgePart")
	w.Name = "Ramp"
	w.Anchored, w.Transparency, w.CastShadow, w.CanTouch = true, 1, false, false
	w.Size = V(x1 - x0, yb - ya, zb - za)
	w.CFrame = cf * CF((x0 + x1) / 2, (ya + yb) / 2, (za + zb) / 2)
	w.Parent = floors
end

-- bars that slide up (always across x)
local function gate(p: any, look: any, x0: number, x1: number, y: number, z: number, gold: boolean?): Model
	local m = Instance.new("Model")
	m.Name = "Gate"
	m.Parent = p.Model
	local col = if gold then C.GoldDark else look.Gate
	local mid, w = (x0 + x1) / 2, x1 - x0
	local main = p:Box(x0, y + 0.05, z - 0.3, x1, y + 8, z + 0.3, C.Ink, { studs = false, transp = 1, parent = m, name = "Solid" })
	main.CastShadow = false
	for k = 0, 5 do
		p:At(V(0.7, 7.9, 0.7), CF(x0 + 0.6 + k * (w - 1.2) / 5, y + 4, z), col, { studs = false, deco = true, parent = m })
	end
	for _, h in { 1.4, 4, 6.6 } do
		p:At(V(w, 0.6, 0.5), CF(mid, y + h, z), Shade(col, 0.75), { studs = false, deco = true, parent = m })
	end
	p:At(V(2, 2, 1.3), CF(mid, y + 4, z), if gold then C.Gold else RGB(158, 52, 44), { studs = false, deco = true, parent = m, name = "Lock" })
	m.PrimaryPart = main
	return m
end

-- a dark doorway they come out of. at: on the wall, looking into the room. back = how far behind it they wait
local function den(p: any, look: any, cf: CFrame, list: { any }, at: CFrame, h: number?, back: number?)
	local high = h or 9
	p:At(V(7.4, high, 0.6), at * CF(0, high / 2, 0.1), RGB(10, 9, 14), DECO)
	for _, q in { -4.1, 4.1 } do
		p:At(V(0.9, high + 0.6, 1), at * CF(q, high / 2 + 0.3, 0), look.Trim, DECO)
	end
	p:At(V(9.2, 1, 1.1), at * CF(0, high + 0.5, 0), look.Trim, DECO)
	for _, e in { -0.6, 0.6 } do
		p:Glow(V(0.5, 0.36, 0.12), at * CF(e, high * 0.5, -0.26), RGB(170, 40, 34))
	end
	table.insert(list, { From = cf * (at * V(0, 0.1, back or 3.8)), To = cf * (at * V(0, 0.1, -7)) })
end

-- a small strong room with the chest: open at the front (z0), the gate goes there
local function vault(p: any, look: any, x: number, z0: number, z1: number, y: number, h: number, o: any)
	for _, s in { -1, 1 } do
		p:Box(math.min(s * (x - 1), s * x), y, z0, math.max(s * (x - 1), s * x), y + h, z1, look.Wall2, o)
		p:Box(math.min(s * 4.5, s * x), y, z0, math.max(s * 4.5, s * x), y + h, z0 + 1, look.Wall2, o)
		p:Box(math.min(s * 4.3, s * 5.6), y, z0 - 0.4, math.max(s * 4.3, s * 5.6), y + 9, z0 + 1.4, C.GoldDark, NOSTUD)
	end
	p:Box(-4.5, y + 8, z0, 4.5, y + h, z0 + 1, look.Wall2, o)
	p:Box(-x, y + h, z0, x, y + h + 1, z1, look.Roof, o)
	p:Trim(V(x * 2 - 2, 0.1, z1 - z0 - 1), CF(0, y + 0.18, (z0 + z1) / 2 + 0.5), RGB(120, 92, 44))
	local shine = p:Glow(V(5, 0.4, 0.3), CF(0, y + h - 1.2, z1 - 0.4), C.GoldDark)
	p:Light(shine, C.Gold, 20, 1.2)
	return gate(p, look, -4.3, 4.3, y, z0 + 0.5, true)
end

-- the name over the door
local function sign(p: any, look: any, name: string, y: number, z: number)
	local board = p:Box(-9, y, z - 0.6, 9, y + 3.8, z, RGB(42, 44, 50), NOSTUD)
	p:Trim(V(18.6, 0.35, 0.8), CF(0, y + 3.9, z - 0.3), look.Trim)
	p:Trim(V(18.6, 0.35, 0.8), CF(0, y - 0.1, z - 0.3), look.Trim)
	p:Sign(board, Enum.NormalId.Front, name, RGB(222, 214, 196), 26)
end

local function lamp(p: any, look: any, x: number, y: number, z: number, range: number?)
	p:At(V(0.3, 1.6, 0.3), CF(x, y + 1, z), C.Ink, DECO)
	p:Light(p:Glow(V(3, 0.5, 3), CF(x, y, z), look.Lamp:Lerp(Color3.new(), 0.1)), look.Lamp, math.min(range or 46, 36), 0.42) -- (v181: not through the walls, and no white glare)
end

-- Things the goals use --------------------------------------------------------------------------------------------------

-- a big switch on a post: Lamp turns green, Lever goes down
function RunHalls.Switch(parent: Instance, cf: CFrame): Model
	local p = pen(parent, "Switch", cf)
	p:Box(-1.5, 0, -0.9, 1.5, 0.6, 0.9, C.SteelDark, NOSTUD)
	p:Box(-1.2, 0.6, -0.5, 1.2, 5.4, 0.7, RGB(206, 168, 60), NOSTUD)
	for k = 0, 2 do
		p:At(V(2.44, 0.45, 0.2), CF(0, 1.2 + k * 0.9, -0.45), C.Ink, DECO)
	end
	p:At(V(0.7, 2, 0.3), CF(0, 4.1, -0.55), C.Ink, DECO)
	local lever = p:At(V(0.45, 1.9, 0.45), CF(0, 4.8, -1.1) * ANG(0.5, 0, 0), RGB(200, 52, 44), { studs = false, deco = true, name = "Lever" })
	lever:SetAttribute("Up", CF(0, 4.8, -1.1) * ANG(0.5, 0, 0))
	lever:SetAttribute("Down", CF(0, 3.5, -1.1) * ANG(math.pi - 0.5, 0, 0))
	local light = p:Glow(V(1.3, 0.8, 0.9), CF(0, 5.9, 0), RGB(220, 50, 40))
	light.Name = "Lamp"
	p:Light(light, RGB(255, 80, 60), 12, 1)
	p.Model.PrimaryPart = light
	return p.Model
end

function RunHalls.SetSwitch(m: Model, on: boolean, cf: CFrame)
	local light, lever = m:FindFirstChild("Lamp") :: BasePart?, m:FindFirstChild("Lever") :: BasePart?
	local col = if on then RGB(70, 220, 90) else RGB(220, 50, 40)
	if light then
		light.Color = col
		local l = light:FindFirstChildWhichIsA("Light")
		if l then
			l.Color = col
		end
	end
	if lever then
		lever.CFrame = cf * lever:GetAttribute(if on then "Down" else "Up")
	end
end

-- a cluster of amber as big as a car: smash it
function RunHalls.Crystal(parent: Instance, cf: CFrame): Model
	local p = pen(parent, "BigAmber", cf)
	p:Box(-3, 0, -2.6, 3, 0.7, 2.6, C.StoneDark)
	for i, k in { { 0, 0, 2.8, 8, 0, 0 }, { 1.9, 0.4, 1.9, 5.4, 0.1, -0.4 }, { -1.8, 0.6, 1.8, 4.6, 0.12, 0.45 }, { 0.5, -1.7, 1.6, 4, -0.4, 0.1 }, { -0.6, 1.8, 1.5, 3.4, 0.45, 0 } } do
		local at = CF(k[1], 0.3, k[2]) * ANG(k[5], i * 0.7, k[6])
		p:At(V(k[3], k[4], k[3]), at * CF(0, k[4] / 2, 0), if i % 2 == 1 then RGB(206, 116, 26) else RGB(164, 80, 16), { studs = false, mat = NEON, name = "Crystal" })
		p:At(V(k[3] * 0.6, k[4] * 0.16, k[3] * 0.6), at * CF(0, k[4] * 1.08, 0), RGB(236, 168, 62), { studs = false, mat = NEON, deco = true })
	end
	local core = p:At(V(0.4, 0.4, 0.4), CF(0, 4, 0), C.Amber, { studs = false, deco = true, transp = 1, name = "Core" })
	p:Light(core, C.Amber, 24, 1.2)
	p.Model.PrimaryPart = core
	return p.Model
end

-- a cupboard with three drawers: search it (Drawer slides out when somebody did)
function RunHalls.Cupboard(parent: Instance, cf: CFrame): Model
	local p = pen(parent, "Cupboard", cf)
	local wood = RGB(112, 74, 48)
	p:Box(-2.4, 0, -0.6, 2.4, 4.6, 1.2, wood, NOSTUD)
	p:Box(-2.7, 4.6, -0.9, 2.7, 5, 1.3, Shade(wood, 0.75), NOSTUD)
	for k = 0, 2 do
		local d = p:At(V(4.2, 1.2, 0.4), CF(0, 0.9 + k * 1.4, -0.7), Shade(wood, 1.18), { studs = false, deco = true, name = "Drawer" })
		p:At(V(1, 0.25, 0.3), CF(0, 0.9 + k * 1.4, -1), C.GoldDark, DECO)
		d:SetAttribute("Row", k)
	end
	local core = p:At(V(0.4, 0.4, 0.4), CF(0, 3.4, -0.8), C.Ink, { studs = false, deco = true, transp = 1, name = "Core" })
	p.Model.PrimaryPart = core
	return p.Model
end

-- a red fuel drum
function RunHalls.Drum(parent: Instance, cf: CFrame): Model
	local p = pen(parent, "FuelDrum", cf)
	p:Drum(0, 0, 0, 2.6, 3.4, RGB(192, 52, 42))
	for _, y in { 0.2, 1.6, 3 } do
		p:Drum(0, y, 0, 2.8, 0.25, RGB(140, 36, 30), NOSTUD)
	end
	p:At(V(1.3, 1.3, 0.2), CF(0, 1.9, -1.3), RGB(240, 200, 70), DECO)
	local core = p:At(V(0.4, 0.4, 0.4), CF(0, 2, 0), C.Red, { studs = false, deco = true, transp = 1, name = "Core" })
	p.Model.PrimaryPart = core
	return p.Model
end

-- The five buildings ------------------------------------------------------------------------------------------------------

-- K: Look, Floors, Name, CFrame, Cover, Window(p, look, at, w, h, rng), Rng
local HALL: { [string]: (any, any) -> any } = {}

function HALL.Plane(p, K)
	local look, rng = K.Look, K.Rng
	local fl = { studs = false, parent = K.Floors }
	p:Box(-36, -0.6, -40, 36, 0.05, 40, look.Wall2)
	p:Box(-34, -0.9, -38, 34, 0.12, 38, look.Floor[1], fl)
	-- (a painted runway)
	for k = 0, 6 do
		p:Trim(V(1, 0.08, 5), CF(0, 0.17, -34 + k * 9), RGB(214, 196, 120))
	end
	for _, s in { -1, 1 } do
		p:Trim(V(0.7, 0.08, 64), CF(s * 16, 0.17, -5), RGB(196, 158, 62))
		wallZ(p, s * 34.7, -39.4, 39.4, 0, 22, look.Wall, NOSTUD)
		for z = -32, 32, 16 do
			p:Box(math.min(s * 33, s * 36.4), 0, z - 0.9, math.max(s * 33, s * 36.4), 22, z + 0.9, look.Wall2, NOSTUD)
		end
		for _, z in { -24, -8, 8, 24 } do
			K.Window(p, look, CF(s * 34.7, 13, z) * ANG(0, -s * math.pi / 2, 0), 9, 4, rng)
		end
		-- the giant doors stand half open
		p:Box(math.min(s * 11, s * 24), 0, -41.4, math.max(s * 11, s * 24), 16, -40, look.Trim, NOSTUD)
		for k = 0, 5 do
			p:At(V(1.2, 15.6, 0.3), CF(s * (12.4 + k * 2.1), 8, -41.5), if k % 2 == 0 then C.Ink else RGB(206, 168, 60), DECO)
		end
	end
	wallX(p, -38.7, -36, 36, 0, 22, look.Wall, NOSTUD, { { -13, 13, 16 } })
	wallX(p, 38.7, -36, 36, 0, 22, look.Wall, NOSTUD)
	p:Trim(V(60, 0.8, 1), CF(0, 16.8, -40.6), C.SteelDark)
	-- a round roof out of steps, open steel under it
	for k, w in { 36.6, 32, 26, 17 } do
		p:Box(-w, 19.4 + k * 2.6, -39.4, w, 22 + k * 2.6, 39.4, if k % 2 == 0 then RGB(104, 118, 130) else RGB(92, 106, 118), NOSTUD)
	end
	for _, z in { -24, 0, 24 } do
		p:Bar(V(-34, 17, z), V(-14, 21.4, z), 0.8, look.Trim, DECO)
		p:Bar(V(34, 17, z), V(14, 21.4, z), 0.8, look.Trim, DECO)
	end
	for _, q in { { -20, -20 }, { 20, -20 }, { -20, 14 }, { 20, 14 } } do
		lamp(p, look, q[1], 19, q[2], 44)
	end
	sign(p, look, K.Name, 17.6, -39.6)
	-- the plane: high on its wheels, you can walk and fight under it
	local white, stripe, glass = RGB(206, 210, 214), RGB(186, 92, 50), RGB(70, 100, 122)
	local r = CF(0, 11.5, -6)
	local paint = { studs = false, mat = Enum.Material.SmoothPlastic }
	p:At(V(8, 7, 26), r, white, paint)
	p:At(V(8.2, 1.2, 26.1), r * CF(0, -0.6, 0), stripe, paint)
	p:At(V(6.2, 5.2, 4), r * CF(0, -0.4, -15), white, paint)
	p:At(V(4.4, 3.6, 3), r * CF(0, -0.8, -18), stripe, paint)
	p:At(V(2.6, 2.2, 1.4), r * CF(0, -0.9, -20), Shade(stripe, 0.8), paint)
	p:At(V(6.4, 2.2, 1.6), r * CF(0, 2.2, -13.2), glass, { studs = false, mat = GLASS, transp = 0.2 })
	for k = -2, 2 do
		p:At(V(8.3, 1.4, 1.6), r * CF(0, 1.6, k * 4.4), glass, { studs = false, mat = GLASS, transp = 0.2 })
	end
	p:At(V(5.4, 5, 9), r * CF(0, 0.8, 17), Shade(white, 0.94), NOSTUD)
	p:At(V(0.9, 7, 5), r * CF(0, 5.6, 19) * ANG(-0.25, 0, 0), stripe, paint)
	p:At(V(15, 0.7, 4), r * CF(0, 2.6, 19.5), white, NOSTUD)
	local engines = {}
	for _, s in { -1, 1 } do
		p:At(V(21, 0.9, 7), r * CF(s * 14, -2.2, 0), Shade(white, 0.95), NOSTUD)
		p:At(V(3.4, 3.4, 7), r * CF(s * 12, -3, -1.5), stripe, paint)
		local hub = p:At(V(1.2, 1.2, 1.4), r * CF(s * 12, -3, -5.6), C.Ink, { studs = false, deco = true, name = "Engine" })
		for k = 0, 1 do
			p:At(V(0.7, 7.4, 0.25), r * CF(s * 12, -3, -5.9) * ANG(0, 0, k * math.pi / 2 + 0.4), RGB(60, 62, 70), DECO)
		end
		table.insert(engines, hub)
		p:Bar(V(s * 5, 8.6, -4), V(s * 6, 1, -4), 0.8, C.SteelDark, NOSTUD)
		p:At(V(1.1, 2.6, 2.6), CF(s * 6, 1.4, -4), C.Ink, NOSTUD)
	end
	p:Bar(V(0, 8, -20), V(0, 1, -20), 0.7, C.SteelDark, NOSTUD)
	p:At(V(0.9, 2, 2), CF(0, 1.1, -20), C.Ink, NOSTUD)
	-- the pump: the fuel goes in here
	p:Box(-13.6, 0.12, -1.4, -10.4, 5, 1.4, RGB(192, 52, 42), NOSTUD)
	p:Box(-13.9, 5, -1.7, -10.1, 5.6, 1.7, C.White, NOSTUD)
	local tank = p:Glow(V(2, 1.2, 0.2), CF(-12, 3.9, -1.5), RGB(255, 214, 90))
	p:Bar(V(-11, 5.4, 0), V(-9, 8.6, -4), 0.4, C.Ink, DECO)
	-- the control room is the vault
	local g = vault(p, look, 13, 27, 38, 0.12, 11, NOSTUD)
	for _, q in { { -24, -18 }, { 22, -26 }, { 26, 2 }, { -26, 8 }, { 20, 20 } } do
		K.Cover(p, q[1], q[2], rng)
	end
	local list = {}
	den(p, look, K.CFrame, list, CF(-24, 0, 38))
	den(p, look, K.CFrame, list, CF(24, 0, 38))
	den(p, look, K.CFrame, list, CF(-34, 0, 0) * ANG(0, -math.pi / 2, 0))
	den(p, look, K.CFrame, list, CF(34, 0, -12) * ANG(0, math.pi / 2, 0))
	return {
		Gates = { Vault = g }, Dens = { list }, Chest = CF(0, 0.12, 33.5), Small = CF(-29, 0.12, 33) * ANG(0, -math.pi / 2, 0),
		Rest = CF(6, 1.2, 22),
		Spots = { Fuel = { CF(-30, 0.12, -33), CF(30, 0.12, -33), CF(-30, 0.12, 25), CF(30, 0.12, 12) }, Tank = tank, Engines = engines },
	}
end

function HALL.Temple(p, K)
	local look, rng, cf = K.Look, K.Rng, K.CFrame
	local fl = { studs = true, parent = K.Floors }
	local moss = RGB(74, 104, 58)
	-- the court and two giant steps
	p:Box(-37, -0.6, -43, 37, 0.05, 41, look.Wall2)
	p:Box(-34, -0.9, -40, 34, 0.12, -10, look.Floor[1], fl)
	p:Box(-34, 0, -10, 34, 7, 38, look.Floor[2], fl)
	p:Box(-28, 7, 14, 28, 14, 38, look.Floor[1], fl)
	for _, e in { { 34.4, 6, -10.4, 7.2 }, { 28.4, 13, 13.6, 14.2 } } do
		p:Trim(V(e[1] * 2, 1.2, 0.8), CF(0, e[2], e[3]), look.Trim)
	end
	ramp(p, cf, K.Floors, { -7, 7, -24, -10, 0, 7 }, look.Floor[1], look.Floor[2])
	ramp(p, cf, K.Floors, { -6, 6, 0, 14, 7, 14 }, look.Floor[2], look.Floor[1])
	for _, s in { -1, 1 } do -- (stone beside the stairs, with a skull lamp at the foot)
		p:Box(math.min(s * 7, s * 8.6), 0, -24, math.max(s * 7, s * 8.6), 3.4, -10, C.StoneDark)
		p:Box(math.min(s * 6, s * 7.4), 7, 0, math.max(s * 6, s * 7.4), 10.4, 14, C.StoneDark)
		p:Torch(s * 7.8, -25.4, 5)
		-- the wall round the court, broken here and there
		wallZ(p, s * 34.7, -40, -10, 0, 9, look.Wall, nil)
		wallZ(p, s * 34.7, -10, 38, 0, 11, look.Wall2, nil)
		p:Box(math.min(s * 34, s * 35.4), 9, -36, math.max(s * 34, s * 35.4), 12, -26, look.Wall)
		wallX(p, -40.7, if s < 0 then -36 else 8, if s < 0 then -8 else 36, 0, 9, look.Wall, nil)
		-- the gate: two thick columns
		p:Box(s * 9.6 - 2.6, 0, -44, s * 9.6 + 2.6, 1.8, -38, C.StoneDark)
		p:Drum(s * 9.6, 1.8, -41, 4, 14, C.StoneLight)
		p:Box(s * 9.6 - 2.4, 15.8, -43.6, s * 9.6 + 2.4, 17.6, -38.4, C.StoneDark)
		-- loose columns on the steps
		p:Drum(s * 27, 7, 8, 3.4, if s < 0 then 13 else 7, C.StoneLight)
		p:Drum(s * 27, 0, -18, 3.4, if s < 0 then 6 else 12, C.StoneLight)
		p:Drum(s * 21.5, 14, 19, 3, 11, C.StoneLight)
		for _, q in { { -34, 9, 5 }, { -22, 9, 7 }, { 0, 11, 6 }, { 20, 11, 9 } } do
			p:Trim(V(0.5, q[3], 3.4), CF(s * 33.9, q[2] - q[3] / 2, q[1]), moss)
		end
	end
	p:Box(-12, 17.6, -43.8, 12, 20.6, -38.2, C.StoneLight)
	p:Box(-12.3, 18.5, -44.1, 12.3, 19.3, -37.9, look.Trim, NOSTUD)
	sign(p, look, K.Name, 20.8, -40.6)
	-- the back: a high carved wall
	wallX(p, 38.7, -36, 36, 0, 26, look.Wall, nil)
	for k = -2, 2 do
		p:Glow(V(0.6, 3.4, 0.2), CF(k * 11, 22, 37.9) * ANG(0, 0, (k % 2 - 0.5) * 0.3), RGB(64, 150, 144))
	end
	-- the shrine with the golden skull on its roof
	local g = vault(p, look, 9, 27, 38, 14, 10, nil)
	p:Box(-10.4, 25, 25.6, 10.4, 26.4, 38, C.StoneDark)
	local s = CF(0, 26.2, 31)
	local gold, dark = RGB(206, 164, 72), RGB(158, 118, 46)
	p:At(V(7, 5.4, 5.2), s * CF(0, 4.6, 2), gold)
	p:At(V(8.2, 1.4, 2.4), s * CF(0, 7, 2.2), dark)
	p:At(V(5.6, 3.5, 4), s * CF(0, 4.3, -2), gold)
	p:At(V(4.7, 2.7, 4.2), s * CF(0, 3.8, -5.8), gold)
	p:At(V(5.1, 1.2, 11), s * CF(0, 1.1, -2.3) * ANG(-0.13, 0, 0), dark)
	for _, x in { -1, 1 } do
		p:At(V(0.8, 2.3, 2.2), s * CF(x * 3.35, 5.3, 1.1), C.Ink, DECO)
		p:Glow(V(0.6, 0.8, 0.8), s * CF(x * 3.55, 5.2, 1), RGB(200, 70, 50))
		for k = 0, 4 do
			p:Trim(V(0.6, if k % 2 == 0 then 1.6 else 1, 0.6), s * CF(x * 2.05, 2.3, -7.4 + k * 1.5), C.Bone)
		end
	end
	for _, q in { { -14, -16, 0 }, { 15, -34, 0 }, { -13, -3, 7 }, { 14, 4, 7 } } do
		K.Cover(pen(p.Model, "Step", cf * CF(0, q[3], 0)), q[1], q[2], rng)
	end
	-- the six fire bowls
	local fires = {}
	for i, q in { { -24, -30, 0 }, { 24, -24, 0 }, { -21, -4, 7 }, { 21, 2, 7 }, { -16, 22, 14 }, { 16, 22, 14 } } do
		local b = pen(p.Model, "Bowl" .. i, cf * CF(q[1], q[3], q[2]))
		b:Box(-1.8, 0, -1.8, 1.8, 0.9, 1.8, C.StoneDark)
		b:Drum(0, 0.9, 0, 1.8, 2, C.StoneLight)
		b:Drum(0, 2.9, 0, 4.4, 1, C.GoldDark)
		b:Drum(0, 3.7, 0, 3.6, 0.4, C.Scorch, NOSTUD)
		fires[i] = { Core = b:Fire(0, 4, 0, 1.3), CFrame = cf * CF(q[1], q[3], q[2]) }
	end
	local d1, d2, d3 = {}, {}, {}
	for _, x in { -17, 17 } do -- (the doors in a step: they stand right behind the edge)
		den(p, look, cf, d1, CF(x, 0, -10.2), 6, -0.8)
		den(p, look, cf, d2, CF(x, 7, 13.8), 6, -0.8)
		den(p, look, cf, d3, CF(x, 14, 38), 9, -0.8)
	end
	return {
		Gates = { Vault = g }, Dens = { d1, d2, d3 }, Chest = CF(0, 14.12, 33.5), Small = CF(-28, 7.12, 30) * ANG(0, -math.pi / 2, 0),
		Rest = CF(5, 15, 21), Spots = { Fires = fires },
	}
end

function HALL.Tower(p, K)
	local look, rng, cf = K.Look, K.Rng, K.CFrame
	local wall = { studs = true }
	local fl = { studs = true, parent = K.Floors }
	p:Box(-33, -0.6, -39, 33, 0.05, 39, look.Wall2)
	p:Box(-30, -0.9, -36, 30, 0.12, 14, look.Floor[1], fl)
	-- the roof you stand on, with a hole over the ramp (x 20..30, z -20..5)
	p:Box(-31.4, 11, -37.4, 20, 12, 37.4, look.Floor[2], fl)
	p:Box(20, 11, -37.4, 31.4, 12, -20, look.Floor[2], fl)
	p:Box(20, 11, 5, 31.4, 12, 37.4, look.Floor[2], fl)
	-- thick walls that lean on earth and sandbags; the back half is solid
	for _, s in { -1, 1 } do
		wallZ(p, s * 30.7, -36, 36, 0, 11, look.Wall, wall)
		p:Box(math.min(s * 31.4, s * 34), 0, -30, math.max(s * 31.4, s * 34), 5, 30, RGB(92, 104, 66))
		p:Box(math.min(s * 31.4, s * 32.8), 5, -26, math.max(s * 31.4, s * 32.8), 8, 26, RGB(82, 94, 58))
		for _, z in { -28, -12, 4 } do -- (slits to look out of)
			p:At(V(1.8, 1.2, 6), CF(s * 30.7, 8.8, z), RGB(20, 20, 24), DECO)
		end
	end
	wallX(p, -36.7, -31.4, 31.4, 0, 11, look.Wall, wall, { { -6, 6, 9 } })
	wallX(p, 14.7, -30, 30, 0, 11, look.Wall2, wall)
	wallX(p, 36.7, -31.4, 31.4, 0, 11, look.Wall, wall)
	p:Trim(V(64, 1, 0.8), CF(0, 11.4, -37.8), look.Trim)
	for _, x in { -17, -23, 17, 23 } do
		p:At(V(4.4, 1.2, 1.8), CF(x, 7.4, -36.7), RGB(20, 20, 24), DECO)
	end
	sign(p, look, K.Name, 12.4, -37.6)
	-- the edge of the deck
	for _, s in { -1, 1 } do
		p:Box(math.min(s * 30.2, s * 31.4), 12, -37.4, math.max(s * 30.2, s * 31.4), 15, 37.4, look.Wall2, wall)
	end
	p:Box(-30.2, 12, -37.4, -10, 15, -36.2, look.Wall2, wall)
	p:Box(10, 12, -37.4, 30.2, 15, -36.2, look.Wall2, wall)
	p:Box(-30.2, 12, 36.2, 30.2, 15, 37.4, look.Wall2, wall)
	-- the ramp: a wall towards the hall, a gate at its foot, a railing on the deck
	ramp(p, cf, K.Floors, { 20, 30, -20, 5, 0, 12 }, look.Floor[1], look.Floor[2])
	p:Box(19, 0.1, -20, 20, 11, 5, look.Wall2, wall)
	p:Box(19, 12, -20, 20, 15, 5, look.Wall2, NOSTUD)
	p:Box(19, 12, -21, 30.2, 15, -20, look.Wall2, NOSTUD)
	p:Box(20, 8, -20.8, 30, 11, -20, look.Wall, wall)
	local up = gate(p, look, 20, 30, 0, -20.4)
	-- inside: pillars, lamps, radios
	for _, q in { { -14, -22 }, { -14, 0 }, { 6, -22 }, { 6, 0 } } do
		p:Box(q[1] - 1.2, 0.1, q[2] - 1.2, q[1] + 1.2, 11, q[2] + 1.2, look.Wall2, wall)
	end
	for _, q in { { -4, -26 }, { -20, -10 }, { 0, 4 } } do
		lamp(p, look, q[1], 9.4, q[2], 36)
	end
	for _, q in { { -22, -24 }, { 12, -12 }, { -4, -10 }, { -24, 4 } } do
		K.Cover(p, q[1], q[2], rng)
	end
	-- the mast on the roof: a lattice of steel with red lamps
	local red, white = RGB(178, 66, 50), RGB(214, 214, 206)
	local x0, z0, base = 0, -2, 12
	for k = 0, 4 do
		local w0, w1 = 4 - k * 0.7, 4 - (k + 1) * 0.7
		local y0, y1 = base + k * 9, base + (k + 1) * 9
		local col = if k % 2 == 0 then red else white
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				p:Bar(V(x0 + sx * w0, y0, z0 + sz * w0), V(x0 + sx * w1, y1, z0 + sz * w1), 0.7, col, NOSTUD)
			end
			p:Bar(V(x0 - w0, y0, z0 + sx * w0), V(x0 + w1, y1, z0 + sx * w1), 0.35, col, DECO)
			p:Bar(V(x0 + sx * w0, y0, z0 + w0), V(x0 + sx * w1, y1, z0 - w1), 0.35, col, DECO)
		end
		p:Box(x0 - w1 - 0.3, y1 - 0.3, z0 - w1 - 0.3, x0 + w1 + 0.3, y1 + 0.2, z0 + w1 + 0.3, C.SteelDark, DECO)
	end
	local top = p:Glow(V(1.6, 1.6, 1.6), CF(x0, base + 46, z0), RGB(255, 60, 44))
	p:Light(top, RGB(255, 70, 50), 30, 1.4)
	for _, q in { { 22, 20, -0.9, 8 }, { -21, -24, 0.5, 7 } } do -- two dishes
		p:Box(q[1] - 0.7, 12, q[2] - 0.7, q[1] + 0.7, 18, q[2] + 0.7, C.SteelDark, NOSTUD)
		local r, s = CF(q[1], 20, q[2]) * ANG(0, q[3], 0) * ANG(0.6, 0, 0), q[4]
		p:At(V(s, s, 0.9), r, white, NOSTUD)
		p:At(V(s * 0.66, s * 1.3, 0.8), r * CF(0, 0, -0.1), white, DECO)
		p:At(V(s * 1.3, s * 0.66, 0.7), r * CF(0, 0, -0.15), white, DECO)
		p:At(V(0.4, 0.4, 4), r * CF(0, 0, -2.4), C.SteelDark, DECO)
		p:At(V(1, 1, 1), r * CF(0, 0, -4.6), red, DECO)
	end
	-- the ring you have to hold: yellow marks on the deck
	local ring = {}
	for k = 0, 23 do
		local a = k / 24 * math.pi * 2
		local m = p:Glow(V(2.4, 0.16, 0.7), CF(x0 + math.sin(a) * 13, 12.1, z0 + math.cos(a) * 13) * ANG(0, a, 0), RGB(255, 206, 70))
		table.insert(ring, m)
	end
	local rover = pen(p.Model, "Deck", cf * CF(0, 12, 0))
	for _, q in { { -20, 8 }, { 12, 18 }, { -12, -28 }, { 6, -26 } } do
		K.Cover(rover, q[1], q[2], rng)
	end
	local g = vault(p, look, 9, 25, 36, 12, 10, wall)
	local d1, d2 = {}, {}
	den(p, look, cf, d1, CF(-20, 0, 14), 8)
	den(p, look, cf, d1, CF(2, 0, 14), 8)
	for _, s in { -1, 1 } do -- (two stair huts at the back of the deck)
		p:Box(s * 20 - 5, 12, 31, s * 20 + 5, 22, 36.2, look.Wall2, wall)
		p:Box(s * 20 - 5.6, 22, 30.4, s * 20 + 5.6, 23, 36.8, look.Roof, NOSTUD)
		den(p, look, cf, d2, CF(s * 20, 12, 31), 8, 2.6)
	end
	den(p, look, cf, d2, CF(-30.2, 12, -10) * ANG(0, -math.pi / 2, 0), 3, 1)
	return {
		Gates = { Vault = g, Up = up }, Dens = { d1, d2 }, Chest = CF(0, 12.12, 31.5), Small = CF(-27, 0.12, -32) * ANG(0, -math.pi / 2, 0),
		Rest = CF(14, 1.2, -26),
		Spots = { Switches = { CF(-27.5, 0.12, -14) * ANG(0, -math.pi / 2, 0), CF(10, 0.12, 12.4) }, Mast = CF(x0, 12, z0), Ring = ring, Top = top },
	}
end

function HALL.Crystals(p, K)
	local look, rng, cf = K.Look, K.Rng, K.CFrame
	local wall = { studs = true }
	local fl = { studs = true, parent = K.Floors }
	p:Box(-36, -0.6, -40, 36, 0.05, 40, look.Wall2)
	p:Box(-34, -0.9, -38, 34, 0.12, 6, look.Floor[1], fl)
	p:Box(-34, 0, 6, 34, 8, 38, look.Floor[2], fl)
	p:Trim(V(68, 1, 0.8), CF(0, 7.4, 5.7), look.Trim)
	ramp(p, cf, K.Floors, { -30, -20, -10, 6, 0, 8 }, look.Floor[1], look.Floor[2])
	ramp(p, cf, K.Floors, { 20, 30, -10, 6, 0, 8 }, look.Floor[1], look.Floor[2])
	-- a railing on the edge
	for k = -9, 9 do
		p:At(V(0.4, 3, 0.4), CF(k * 2, 9.5, 6.6), C.SteelDark, DECO)
	end
	p:Box(-19, 10.6, 6.3, 19, 11.1, 6.9, C.Rust, NOSTUD)
	for _, s in { -1, 1 } do
		wallZ(p, s * 34.7, -38, 38, 0, 24, look.Wall, wall)
		for _, z in { -30, -14, 2, 18, 32 } do
			K.Window(p, look, CF(s * 34.7, 15, z) * ANG(0, -s * math.pi / 2, 0), 5.6, 9, rng)
		end
		for _, x in { 12, 28 } do
			K.Window(p, look, CF(s * x, 15.5, -38.7), 6, 8, rng)
		end
	end
	wallX(p, -38.7, -35.4, 35.4, 0, 24, look.Wall, wall, { { -7, 7, 11 } })
	wallX(p, 38.7, -35.4, 35.4, 0, 24, look.Wall, wall)
	p:Trim(V(71, 1.1, 0.8), CF(0, 23.4, -39.6), look.Trim)
	sign(p, look, K.Name, 12, -39.6)
	-- the saw-tooth roof with dusty glass, two chimneys
	p:Box(-35.4, 24, -39.4, 35.4, 25, 39.4, look.Roof, NOSTUD)
	for k = 0, 4 do
		local z = -36 + k * 15
		p:Box(-34, 25, z + 8, 34, 32, z + 10, look.Wall, wall)
		p:At(V(68, 0.9, 13), CF(0, 28.4, z + 2) * ANG(-0.56, 0, 0), RGB(84, 78, 80), NOSTUD)
		p:At(V(64, 4.4, 0.3), CF(0, 28.6, z + 10.1), RGB(96, 104, 98), { studs = false, mat = GLASS, transp = 0.15 })
	end
	for i, x in { -26, 26 } do
		p:Drum(x, 25, 41.5, 6, 20 + i * 3, look.Wall, NOSTUD)
		p:Drum(x, 0, 41.5, 7.4, 25, look.Wall2)
		p:Drum(x, 43 + i * 3, 41.5, 7, 1.6, look.Wall2, NOSTUD)
	end
	p:Smoke(cf * CF(-26, 47, 41.5), 1.6)
	-- a belt with lumps of amber through the lower hall, fat pipes on the walls
	p:Box(-4, 0.12, -30, 4, 2.4, 0, C.SteelDark, NOSTUD)
	p:Box(-3.4, 2.4, -30, 3.4, 2.8, 0, C.Ink, NOSTUD)
	for k = 0, 4 do
		p:At(V(1.6, 1.5, 1.6), CF((k % 2) * 2 - 1, 3.5, -27 + k * 6) * ANG(0.3, k, 0.2), if k % 2 == 0 then C.Amber else C.AmberDark, { studs = false, mat = NEON, deco = true })
	end
	for i, y in { 20, 17.4 } do
		p:Box(-33.9, y, -36, -32.3, y + 1.6, 36, if i == 1 then C.Rust else RGB(112, 118, 124), NOSTUD)
		p:Box(32.3, y, -36, 33.9, y + 1.6, 36, if i == 1 then RGB(112, 118, 124) else C.Rust, NOSTUD)
	end
	-- two big boilers on the raised half
	for _, x in { -14, 14 } do
		p:Drum(x, 8, 20, 7, 9, C.Rust)
		p:Drum(x, 17, 20, 5, 1.4, C.SteelDark, NOSTUD)
		p:Box(x - 0.7, 18, 19.3, x + 0.7, 24, 20.7, C.SteelDark, NOSTUD)
		p:Glow(V(2.4, 1.6, 0.3), CF(x, 10.4, 16.4), RGB(230, 110, 30))
	end
	for _, q in { { -20, -26 }, { 20, -26 }, { 0, -8 }, { 0, 14 } } do
		lamp(p, look, q[1], 21.6, q[2], 48)
	end
	for _, q in { { -14, -20 }, { 14, -28 }, { 12, -8 } } do
		K.Cover(p, q[1], q[2], rng)
	end
	K.Cover(pen(p.Model, "Upper", cf * CF(0, 8, 0)), 0, 13, rng)
	local g = vault(p, look, 9, 28, 38, 8, 10, wall)
	local d1, d2 = {}, {}
	den(p, look, cf, d1, CF(-34, 0, -26) * ANG(0, -math.pi / 2, 0))
	den(p, look, cf, d1, CF(34, 0, -20) * ANG(0, math.pi / 2, 0))
	den(p, look, cf, d2, CF(-22, 8, 38))
	den(p, look, cf, d2, CF(22, 8, 38))
	return {
		Gates = { Vault = g }, Dens = { d1, d2 }, Chest = CF(0, 8.12, 33.5), Small = CF(30, 0.12, -34) * ANG(0, math.pi / 2, 0),
		Rest = CF(-8, 9, 24),
		Spots = { Crystals = { CF(-26, 0.12, -32), CF(24, 0.12, -32), CF(-13, 0.12, -4), CF(-27, 8, 26), CF(27, 8, 26), CF(13, 0.12, -17) } },
	}
end

function HALL.Lab(p, K)
	local look, rng, cf = K.Look, K.Rng, K.CFrame
	local fl = { studs = false, parent = K.Floors }
	local band = RGB(122, 86, 160)
	p:Box(-39, -0.6, -40, 39, 0.05, 40, look.Wall2)
	p:Box(-37, -0.9, -38, 37, 0.12, 38, look.Floor[1], fl)
	-- the lobby and the two wings
	wallX(p, -38.7, -38.4, 38.4, 0, 15, look.Wall, NOSTUD, { { -6, 6, 10 } })
	for _, s in { -1, 1 } do
		wallZ(p, s * 37.7, -38, 38, 0, 15, look.Wall, NOSTUD)
		wallZ(p, s * 13, -38, -2.7, 0, 14, look.Wall, NOSTUD, { { -24.5, -15.5, 9 } })
		for _, z in { -24.9, -15.1 } do
			p:Box(s * 13 - 1, 0.1, z - 0.4, s * 13 + 1, 9.6, z + 0.4, band, NOSTUD)
		end
		-- a glass pane from the lobby into the wing
		p:At(V(1.6, 5, 8), CF(s * 13, 6, -32), RGB(150, 190, 214), { studs = false, mat = GLASS, transp = 0.45, deco = true })
		for _, z in { -28, -12, 12, 28 } do
			K.Window(p, look, CF(s * 37.7, 8, z) * ANG(0, -s * math.pi / 2, 0), 7, 5, rng)
		end
		K.Window(p, look, CF(s * 25, 8, -38.7), 9, 5, rng)
		-- the gate house
		p:Box(s * 11 - 3, 0, -45, s * 11 + 3, 8, -39.4, RGB(150, 154, 166), NOSTUD)
		p:Box(s * 11 - 3.5, 8, -45.5, s * 11 + 3.5, 9, -39.4, RGB(104, 108, 124), NOSTUD)
		p:At(V(4, 2.6, 0.4), CF(s * 11, 5, -45.1), RGB(60, 70, 92), DECO)
	end
	wallX(p, -2, -37, 37, 0, 26, look.Wall, NOSTUD, { { -5, 5, 8 } })
	wallX(p, 38.7, -38.4, 38.4, 0, 26, look.Wall, NOSTUD)
	for _, s in { -1, 1 } do
		wallZ(p, s * 37.7, -2.7, 39.4, 15, 26, look.Wall, NOSTUD)
	end
	p:Box(-38.4, 14, -39.4, 38.4, 15, -2.7, look.Roof, NOSTUD)
	p:Trim(V(77, 1.6, 0.4), CF(0, 12.6, -39.6), band)
	sign(p, look, K.Name, 15.2, -39)
	for k = 0, 2 do -- claw marks
		p:Trim(V(0.6, 8, 0.3), CF(24 + k * 1.8, 8, -39.5) * ANG(0, 0, 0.45), C.Ink)
	end
	-- the core: a round glass dome over it, a ring of light on the floor
	p:Box(-38.4, 26, -2.7, 38.4, 27, 39.4, look.Roof, NOSTUD)
	p:Drum(0, 27, 16, 30, 2, RGB(104, 108, 124), NOSTUD)
	for k, d in { 27, 24, 18, 11 } do
		p:Drum(0, 29 + (k - 1) * 3.6, 16, d, 3.6, RGB(166, 190, 214), { studs = false, mat = GLASS, transp = 0.62 })
	end
	for k = 0, 9 do
		local a, y = k * 0.6, 29.6 + k * 1.2
		local x, z = math.cos(a) * 3, math.sin(a) * 3
		p:Glow(V(1.4, 1.4, 1.4), CF(x, y, 16 + z), RGB(170, 90, 210))
		p:Glow(V(1.4, 1.4, 1.4), CF(-x, y, 16 - z), RGB(50, 140, 136))
		p:Trim(V(5, 0.35, 0.35), CF(0, y, 16) * ANG(0, -a, 0), C.White)
	end
	for k = 0, 15 do
		local a = k / 16 * math.pi * 2
		p:Glow(V(3.4, 0.12, 0.6), CF(math.sin(a) * 10, 0.2, 14 + math.cos(a) * 10) * ANG(0, a, 0), band)
	end
	-- the big tank in the middle: what is in there comes out at the end
	p:Drum(0, 0.12, 14, 9, 1.4, C.SteelDark, NOSTUD)
	local tank = Instance.new("Model")
	tank.Name = "Tank"
	tank.Parent = p.Model
	p:Drum(0, 1.5, 14, 7.6, 10, RGB(140, 220, 160), { studs = false, mat = GLASS, transp = 0.4, parent = tank })
	p:At(V(3, 6.6, 3), CF(0, 5.4, 14), RGB(44, 58, 52), { studs = false, deco = true, parent = tank })
	for _, e in { -0.6, 0.6 } do
		p:At(V(0.5, 0.4, 0.2), CF(e, 7.4, 12.4), RGB(255, 60, 50), { studs = false, mat = NEON, deco = true, parent = tank })
	end
	local cap = p:Drum(0, 11.5, 14, 9, 1.4, C.SteelDark, { studs = false, parent = tank })
	for k = 0, 3 do
		local a = k * math.pi / 2 + math.pi / 4
		p:Bar(V(math.cos(a) * 3, 12.6, 14 + math.sin(a) * 3), V(math.cos(a) * 9, 26, 14 + math.sin(a) * 9), 0.7, C.Ink, { studs = false, deco = true, parent = tank })
	end
	tank.PrimaryPart = cap
	for _, q in { { 0, -30 }, { 0, -12 }, { -25, -28 }, { -25, -10 }, { 25, -28 }, { 25, -10 } } do
		lamp(p, look, q[1], 12.4, q[2], 34)
	end
	for _, q in { { -22, 8 }, { 22, 8 }, { -22, 28 }, { 22, 28 } } do
		lamp(p, look, q[1], 23.6, q[2], 48)
	end
	for _, q in { { -8, -30 }, { -30, -30 }, { -20, -9 }, { 30, -30 }, { 20, -9 }, { -26, 12 }, { 26, 14 }, { -14, 30 }, { 18, 30 } } do
		K.Cover(p, q[1], q[2], rng)
	end
	local core = gate(p, look, -5, 5, 0, -2)
	local g = vault(p, look, 9, 28, 38, 0.12, 11, NOSTUD)
	local d1, d2, d3, d4 = {}, {}, {}, {}
	den(p, look, cf, d1, CF(9, 0, -2.8), 9, 1)
	den(p, look, cf, d2, CF(-30, 0, -2.8), 9, 1)
	den(p, look, cf, d3, CF(30, 0, -2.8), 9, 1)
	den(p, look, cf, d4, CF(-37, 0, 20) * ANG(0, -math.pi / 2, 0))
	den(p, look, cf, d4, CF(37, 0, 22) * ANG(0, math.pi / 2, 0))
	return {
		Gates = { Vault = g, Core = core }, Dens = { d1, d2, d3, d4 }, Chest = CF(0, 0.12, 33.5), Small = CF(33, 0.12, 34) * ANG(0, math.pi / 2, 0),
		Rest = CF(-8, 1.2, -10),
		Spots = {
			Switches = {
				CF(-35, 0.12, -34) * ANG(0, -math.pi / 2, 0), CF(35, 0.12, -34) * ANG(0, math.pi / 2, 0),
				CF(-16, 0.12, -6) * ANG(0, math.pi / 2, 0), CF(16, 0.12, -6) * ANG(0, -math.pi / 2, 0),
			},
			Tank = tank, Beast = CF(0, 1.5, 11),
		},
	}
end

function RunHalls.Has(id: string): boolean
	return HALL[id] ~= nil
end

function RunHalls.Build(id: string, parent: Instance, cf: CFrame, rng: Random, look: any, name: string, window: any): { [string]: any }
	local p = pen(parent, "Landmark_" .. id, cf)
	local floors = Instance.new("Folder")
	floors.Name = "Floors"
	floors.Parent = p.Model
	local info = HALL[id](p, { Look = look, Floors = floors, Name = name, CFrame = cf, Cover = look.Cover, Window = window, Rng = rng })
	RunSkin.Dress(p.Model, "Hall" .. id, cf) -- (v181: the studded model from Blender goes over the plain blocks)
	info.Model, info.Floors = p.Model, floors
	info.Chest, info.Small, info.Rest = cf * info.Chest, cf * info.Small, { cf * info.Rest }
	for key, list in info.Spots do -- (the places are given in the building's own space)
		if typeof(list) == "CFrame" then
			info.Spots[key] = cf * list
		elseif type(list) == "table" and typeof(list[1]) == "CFrame" then
			for i, at in list do
				list[i] = cf * at
			end
		end
	end
	return info
end

return RunHalls
