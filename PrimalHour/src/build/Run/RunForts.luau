-- RunForts (v177): the raid buildings. v180: every raid has its own building now. The Lost Hotel is built here; the other
-- five are in RunHalls. Every building is a few rooms with links between them (PLANS below, RunHalls.Plans), and
-- RunForts.Fort finds the way through any of them.
-- The Lost Hotel: three big halls on top of each other (64 x 76 studs, 16 high) with wide stairs between them:
--   floor 1   the entrance is in the middle of the front (-Z). Stairs up on the right (x 22..32, z 0 -> 26), behind a gate
--   floor 2   stairs up on the left (x -32..-22, z 0 -> -26), behind a gate
--   floor 3   the vault with the big chest at the back (x -14..14, z 24..38), behind a golden gate
-- They come out of dark doorways ("dens"): two at the back of floors 1 and 2, two on the right of floor 3.
-- Everything you can stand on is in the folder "Floors" (the dinos feel for it, DinoService.hoverY).
-- Survival/Raids runs the raid, Survival/RaidGoals what you have to do, Survival/Fighters finds the way with Fort.Way.

local Shared = game:GetService("ReplicatedStorage").Shared
local BlockKit = require(Shared.Modules.BlockKit)
local Config = require(Shared.Config.Survival)
local RunProps = require(script.Parent.RunProps)
local RunHalls = require(script.Parent.RunHalls)
local RunSkin = require(script.Parent.RunSkin)

local RunForts = {}

local RGB = Color3.fromRGB
local C = RunProps.Colors
local pen = RunProps.Pen
local NEON, GLASS = Enum.Material.Neon, Enum.Material.Glass
local Shade = BlockKit.Shade
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles

local HX, HZ, H = 32, 38, 16 -- half width, half depth, height of a floor
local STAIR = 22 -- the stairs lie between here and the outer wall
local RUN = 26 -- how long they are
RunForts.Floor = H

-- Finding the way ------------------------------------------------------------------------------------------------

local FLAT = V(1, 0, 1)
local PLANS: { [string]: any } = table.clone(RunHalls.Plans)
PLANS.Nest = {
	Front = -HZ,
	Rooms = { { -HX, -HZ, HX, HZ, 0, H }, { -HX, -HZ, HX, HZ, H, H * 2 }, { -HX, -HZ, HX, HZ, H * 2, H * 3 } },
	Links = {
		{ A = 1, B = 2, P = V(27, 0, -4), Q = V(27, H, RUN + 3.5), Ramp = { STAIR, HX, 0, RUN, 0, H } },
		{ A = 2, B = 3, P = V(-27, H, 4), Q = V(-27, H * 2, -RUN - 3.5), Ramp = { -HX, -STAIR, 0, -RUN, H, H * 2 } },
	},
}

-- which room (0 = outside), and which ramp if you are on one
local function zone(plan: any, o: Vector3): (number, any?)
	for _, l in plan.Links do
		local r = l.Ramp
		if r and o.X > r[1] and o.X < r[2] then
			local k = (o.Z - r[3]) / (r[4] - r[3])
			local h = r[5] + (r[6] - r[5]) * k
			if k >= 0 and k <= 1 and o.Y > h - 3 and o.Y < h + 9 then
				return l.A, l
			end
		end
	end
	for i = #plan.Rooms, 1, -1 do
		local r = plan.Rooms[i]
		if o.X > r[1] - 0.7 and o.X < r[3] + 0.7 and o.Z > r[2] - 0.7 and o.Z < r[4] + 0.7 and o.Y > r[5] - (if i == 1 then 6 else 1.5) and o.Y < r[6] then
			return i, nil
		end
	end
	return 0, nil
end

-- does the straight line from a to b cross this ramp (or the hole over it)?
local function crosses(a: Vector3, b: Vector3, r: { number }): boolean
	local t0, t1 = 0, 1
	for _, q in { { a.X, b.X, r[1] - 0.3, r[2] + 0.3 }, { a.Z, b.Z, math.min(r[3], r[4]) - 0.3, math.max(r[3], r[4]) + 0.3 } } do
		local d = q[2] - q[1]
		if math.abs(d) < 0.001 then
			if q[1] < q[3] or q[1] > q[4] then
				return false
			end
		else
			local k0, k1 = (q[3] - q[1]) / d, (q[4] - q[1]) / d
			t0, t1 = math.max(t0, math.min(k0, k1)), math.min(t1, math.max(k0, k1))
		end
	end
	return t0 < t1
end

-- in one room from a to b: round the corner of a ramp that is in the way (nil = nothing is)
local function round(plan: any, room: number, a: Vector3, b: Vector3): Vector3?
	local R = plan.Rooms[room]
	if not R then
		return nil
	end
	for _, l in plan.Links do
		local r = l.Ramp
		if r and (l.A == room or l.B == room) and crosses(a, b, r) then
			local best, bd = nil, math.huge
			for _, x in { r[1] - 2.6, r[2] + 2.6 } do
				for _, z in { math.min(r[3], r[4]) - 2.6, math.max(r[3], r[4]) + 2.6 } do
					local c = V(x, a.Y, z)
					if x > R[1] + 1 and x < R[3] - 1 and z > R[2] + 1 and z < R[4] - 1 and not crosses(a, c, r) then
						local far = ((c - a) * FLAT).Magnitude
						local d = far + ((b - c) * FLAT).Magnitude + (if crosses(c, b, r) then 20 else 0)
						if far > 0.8 and d < bd then
							best, bd = c, d
						end
					end
				end
			end
			return best
		end
	end
	return nil
end

-- the building as Raids and the dinos see it
function RunForts.Fort(id: string, cf: CFrame, floors: Instance): any
	local plan = PLANS[id]
	local fort = { Floors = floors, CFrame = cf, Rooms = #plan.Rooms }

	-- all ways out of a room (0 = outside, through the front door), and the first step from everywhere to everywhere
	local links = table.clone(plan.Links)
	table.insert(links, { A = 0, B = 1, P = V(0, 0, plan.Front - 5), Q = V(0, 0, plan.Front + 5) })
	local step: { [number]: { [number]: any } } = {}
	for goal = 0, #plan.Rooms do
		local seen, queue = { [goal] = true }, { goal }
		while queue[1] do
			local at = table.remove(queue, 1) :: number
			for _, l in links do
				local other = if l.A == at then l.B elseif l.B == at then l.A else nil
				if other and not seen[other] then
					seen[other] = true
					step[other] = step[other] or {}
					step[other][goal] = l
					table.insert(queue, other)
				end
			end
		end
	end

	-- the room (+ 0.5 on the ramp above it)
	function fort.Zone(pos: Vector3): number
		local room, on = zone(plan, cf:PointToObjectSpace(pos))
		return if on then room + 0.5 else room
	end
	-- the room (somebody on a ramp counts for the room below)
	function fort.RoomAt(pos: Vector3): number
		return (zone(plan, cf:PointToObjectSpace(pos)))
	end
	-- a wall between these two?
	function fort.Apart(a: Vector3, b: Vector3): boolean
		return not plan.Open and fort.RoomAt(a) ~= fort.RoomAt(b)
	end

	-- the next point on the way from one room to another (nil = same room, go straight). The second answer: true
	-- while it is on a ramp or in a door (don't steer round anything there)
	function fort.Way(from: Vector3, to: Vector3): (Vector3?, boolean)
		local a, b = cf:PointToObjectSpace(from), cf:PointToObjectSpace(to)
		local ra, la = zone(plan, a)
		local rb, lb = zone(plan, b)
		if la then -- on a ramp: to the end of it that is on the way
			if la == lb then
				return nil, true
			end
			local next = rb ~= la.A and step[la.A][rb]
			return cf * (if next == la then la.Q else la.P), true
		end
		local link: any
		if lb then -- (they are on a ramp: go to the end we are at)
			link = if ra == lb.A or ra == lb.B then lb elseif ra ~= rb then step[ra][rb] else nil
		elseif ra ~= rb then
			link = step[ra][rb]
		end
		if not link then
			local c = ra > 0 and ra == rb and round(plan, ra, a, b)
			return if c then cf * c else nil, false
		end
		local near, far = link.P, link.Q
		if link.B == ra then
			near, far = far, near
		end
		local along = ((far - near) * FLAT).Unit
		local off = (a - near) * FLAT
		if (off - along * off:Dot(along)).Magnitude > 2.4 and off.Magnitude > 2.4 then
			return cf * (round(plan, ra, a, near) or near), false
		end
		return if link == lb then to else cf * (far + along * 2), true
	end

	-- stay in your room
	function fort.Keep(from: Vector3, goal: Vector3): Vector3
		local room, on = zone(plan, cf:PointToObjectSpace(from))
		if room == 0 or on then
			return goal
		end
		local r, o = plan.Rooms[room], cf:PointToObjectSpace(goal)
		return cf * V(math.clamp(o.X, r[1] + 3, r[3] - 3), o.Y, math.clamp(o.Z, r[2] + 3, r[4] - 3))
	end
	return fort
end

-- Things to hide behind (drawn with a pen that stands on that floor) ------------------------------------------------

local function boxes(p: any, x: number, z: number, rng: Random)
	p:Crate(x, 0.12, z, 3.6, rng:NextNumber(-0.2, 0.2), if rng:NextNumber() < 0.3 then RGB(74, 96, 120) else nil)
	p:Crate(x + 3, 0.12, z + 1.4, 2.4, rng:NextNumber(0, 1))
	if rng:NextNumber() < 0.6 then
		p:Crate(x + 0.1, 3.72, z, 2.1, rng:NextNumber(0, 1), RGB(150, 74, 58))
	end
end

local function sandbags(p: any, x: number, z: number, _rng: Random)
	local wall = p:Box(x - 3.3, 0.12, z - 0.7, x + 3.8, 2.8, z + 0.7, C.BoneDark, { name = "Cover" })
	wall.Transparency, wall.CastShadow = 1, false
	for row = 0, 2 do
		for k = -1, 1 do
			-- (v178: fat sacks that sag on each other; one hidden box to stand on and hide behind)
			local col = if (k + row) % 2 == 0 then RGB(158, 140, 104) else RGB(140, 124, 92)
			local at = CF(x + k * 2.2 + row % 2 * 0.9, 0.6 + row * 0.84, z) * ANG(0, (k + row) * 0.12, 0)
			p:Ball(V(2.7, 1.2, 1.9), at, col, { deco = true, mat = Enum.Material.Fabric })
			p:Ball(V(0.5, 0.5, 0.7), at * CF(1.3, 0.05, 0), Shade(col, 0.8), { deco = true, mat = Enum.Material.Fabric })
		end
	end
end


local function crystal(p: any, cf: CFrame, w: number, h: number, bright: boolean)
	p:At(V(w, h, w), cf * CF(0, h / 2, 0), if bright then C.Amber else C.AmberDark, { studs = false, mat = NEON, name = "Crystal" })
	p:At(V(w * 0.6, h * 0.16, w * 0.6), cf * CF(0, h * 1.08, 0), C.AmberTip, { studs = false, mat = NEON, deco = true })
end

local function sofa(p: any, x: number, z: number, rng: Random)
	local r = CF(x, 0.12, z) * ANG(0, rng:NextInteger(0, 3) * math.pi / 2 + rng:NextNumber(-0.15, 0.15), 0)
	local red = RGB(132, 52, 50)
	p:At(V(7, 1.5, 3), r * CF(0, 0.75, 0), red)
	p:At(V(7, 2.4, 0.9), r * CF(0, 2.3, 1.2), Shade(red, 0.85))
	for _, s in { -1, 1 } do
		p:At(V(0.9, 2.2, 3), r * CF(s * 3.6, 1.1, 0), Shade(red, 0.75), { studs = false })
	end
	p:At(V(4, 0.4, 2.2), r * CF(0, 1.7, -4), C.WoodDark, { studs = false })
	p:At(V(0.5, 1.6, 0.5), r * CF(0, 0.8, -4), C.WoodDark, { studs = false })
end

local function desk(p: any, x: number, z: number, _rng: Random)
	p:At(V(7, 0.5, 2.8), CF(x, 3, z), RGB(92, 98, 116))
	for _, k in { -3, 3 } do
		p:At(V(0.7, 2.7, 2.4), CF(x + k, 1.45, z), C.SteelDark, { studs = false })
	end
	p:At(V(5.4, 2.4, 0.2), CF(x, 1.6, z + 0.9), C.SteelDark, { studs = false })
	for _, k in { -1.6, 1.6 } do
		p:At(V(2.5, 1.8, 0.4), CF(x + k, 4.3, z), C.Ink, { studs = false })
		p:Glow(V(2.1, 1.4, 0.1), CF(x + k, 4.3, z - 0.26), if k > 0 then RGB(150, 60, 50) else RGB(50, 130, 120))
	end
end

local function machine(p: any, x: number, z: number, rng: Random)
	p:Box(x - 2.6, 0.12, z - 1.8, x + 2.6, 4.2, z + 1.8, RGB(96, 104, 112))
	p:Box(x - 2.8, 0.12, z - 2, x + 2.8, 1, z + 2, C.SteelDark, { studs = false })
	p:Drum(x + 1, 4.2, z, 1.8, 2, C.Rust)
	p:Trim(V(1.6, 1.2, 0.2), CF(x - 1.2, 2.9, z - 1.9), C.Ink)
	p:Glow(V(0.4, 0.4, 0.1), CF(x + 1.4, 3.2, z - 1.86), if rng:NextNumber() < 0.5 then RGB(200, 60, 50) else RGB(90, 170, 90))
end

local function altar(p: any, x: number, z: number, _rng: Random)
	p:Box(x - 2.6, 0.12, z - 2.2, x + 2.6, 1, z + 2.2, C.StoneDark)
	p:Box(x - 1.9, 1, z - 1.5, x + 1.9, 4, z + 1.5, C.StoneLight)
	p:Box(x - 2.3, 4, z - 1.9, x + 2.3, 4.7, z + 1.9, C.GoldDark, { studs = false })
end

-- v181: every cover is a model of its own with its own skin
RunForts.Covers = {
	Boxes = boxes, Sandbags = sandbags, Sofa = sofa, Desk = desk, Machine = machine, Altar = altar,
	Pod = function(p: any, x: number, z: number, _rng: Random)
		p:Drum(x, 0.12, z, 4.6, 1, C.SteelDark)
		p:Drum(x, 6, z, 4.6, 1, C.SteelDark)
		p:At(V(3.1, 5, 3.1), CF(x, 3.5, z), RGB(140, 220, 160), { studs = false, mat = GLASS, transp = 0.35 })
		p:Trim(V(4.2, 0.08, 2.6), CF(x + 1.6, 0.2, z + 2.2), RGB(96, 170, 84))
	end,
} :: { [string]: any }
function RunForts.Cover(kind: string, parent: Instance, cf: CFrame)
	local p = pen(parent, "Cover_" .. kind, cf)
	RunForts.Covers[kind](p, 0, 0, Random.new(5))
	RunSkin.Dress(p.Model, "Cover" .. kind, cf)
end
local function cover(...: string): (any, number, number, Random) -> ()
	local kinds = { ... }
	return function(p, x, z, rng)
		local kind = kinds[rng:NextInteger(1, #kinds)]
		local yaw = if kind == "Sofa" then rng:NextInteger(0, 3) * math.pi / 2 else rng:NextInteger(0, 1) * math.pi
		RunForts.Cover(kind, p.Model, p.O * CF(x, 0, z) * ANG(0, yaw + rng:NextNumber(-0.12, 0.12), 0))
	end
end

-- The six looks ---------------------------------------------------------------------------------------------------

type Look = {
	Wall: Color3, Wall2: Color3, Trim: Color3, Roof: Color3, Floor: { Color3 }, Rug: Color3, Gate: Color3, Lamp: Color3, Glass: Color3,
	Smooth: boolean?, Slits: boolean?, Cover: (any, number, number, Random) -> (), Front: ((any, Random) -> ())?, Top: ((any, Random) -> ())?,
}
local LOOKS: { [string]: Look } = {}

LOOKS.Nest = { -- the lost hotel
	Wall = RGB(176, 142, 112), Wall2 = RGB(104, 74, 62), Trim = RGB(214, 202, 176), Roof = RGB(92, 66, 58), Floor = { RGB(126, 92, 66), RGB(118, 86, 62) },
	Rug = RGB(122, 44, 46), Gate = RGB(96, 88, 84), Lamp = RGB(255, 206, 130), Glass = RGB(82, 100, 112), Cover = cover("Sofa"),
	Front = function(p, _rng)
		-- striped awnings and little balconies
		for _, x in { -24, 24 } do
			for k = 0, 4 do
				p:At(V(1.6, 0.3, 3.4), CF(x - 3.2 + k * 1.6, 12.6, -40.3) * ANG(-0.45, 0, 0), if k % 2 == 0 then RGB(150, 52, 48) else C.Bone, { studs = false, deco = true })
			end
		end
		for _, y in { H, H * 2 } do
			for _, x in { -24, -8, 8, 24 } do
				p:Box(x - 4.4, y + 0.6, -42, x + 4.4, y + 1.2, -38.7, RGB(204, 190, 160), { studs = false })
				p:At(V(8.8, 0.35, 0.35), CF(x, y + 3.6, -41.8), C.Ink, { studs = false, deco = true })
				for k = -3, 3 do
					p:At(V(0.25, 2.4, 0.25), CF(x + k * 1.35, y + 2.4, -41.8), C.Ink, { studs = false, deco = true })
				end
			end
		end
	end,
	Top = function(p, _rng)
		-- the old neon sign standing on the corner, half of its letters dark
		p:Box(-31, 3, -37, -29.6, 26, -35.6, C.SteelDark, { studs = false })
		for i, letter in { "H", "O", "T", "E", "L" } do
			local plate = p:Box(-29.6, 25.4 - i * 4.4, -37.6, -25.4, 29.4 - i * 4.4, -36.6, RGB(70, 40, 40), { studs = false })
			p:Sign(plate, Enum.NormalId.Front, letter, if i == 2 or i == 5 then RGB(110, 84, 78) else RGB(255, 150, 110), 24)
			p:Sign(plate, Enum.NormalId.Back, letter, if i == 2 or i == 5 then RGB(110, 84, 78) else RGB(255, 150, 110), 24)
		end
		-- the water tank
		for _, x in { 12, 22 } do
			for _, z in { 8, 18 } do
				p:Box(x - 0.6, 0, z - 0.6, x + 0.6, 8, z + 0.6, C.WoodDark, { studs = false })
			end
		end
		p:Drum(17, 8, 13, 14, 10, C.Wood)
		p:Drum(17, 10, 13, 14.5, 0.7, C.SteelDark, { studs = false })
		p:Drum(17, 15.4, 13, 14.5, 0.7, C.SteelDark, { studs = false })
		p:Drum(17, 18, 13, 11, 1.6, RGB(92, 66, 58))
		p:Drum(17, 19.6, 13, 6, 1.4, RGB(92, 66, 58))
		-- the stair house and an old nest of branches
		p:Box(-20, 0, 6, -8, 8, 18, RGB(160, 128, 102))
		p:Box(-20.8, 8, 5.2, -7.2, 9, 18.8, RGB(92, 66, 58))
		for i = 0, 11 do
			local a = i / 12 * math.pi * 2
			p:At(V(5.6, 1.1, 1.1), CF(2 + math.cos(a) * 7.5, 0.7 + i % 3 * 0.8, -14 + math.sin(a) * 7.5) * ANG(0, -a + math.pi / 2 + 0.2, 0), if i % 2 == 0 then C.Wood else C.WoodDark, { studs = false })
		end
	end,
}

LOOKS.Plane = { -- the air hangar
	Wall = RGB(120, 132, 142), Wall2 = RGB(66, 76, 88), Trim = RGB(196, 158, 62), Roof = RGB(98, 112, 124), Floor = { RGB(108, 112, 120), RGB(98, 102, 110) },
	Rug = RGB(88, 92, 100), Gate = RGB(196, 158, 62), Lamp = RGB(226, 236, 255), Glass = RGB(74, 104, 126), Smooth = true, Cover = cover("Boxes"),
}

LOOKS.Temple = { -- the old temple
	Wall = RGB(142, 134, 116), Wall2 = RGB(96, 90, 80), Trim = RGB(176, 142, 66), Roof = RGB(126, 120, 104), Floor = { RGB(136, 128, 112), RGB(126, 118, 104) },
	Rug = RGB(108, 100, 86), Gate = C.GoldDark, Lamp = RGB(255, 196, 110), Glass = RGB(46, 50, 58), Slits = true, Cover = cover("Altar"),
}

LOOKS.Tower = { -- the radio station
	Wall = RGB(110, 124, 100), Wall2 = RGB(70, 80, 66), Trim = RGB(172, 176, 160), Roof = RGB(82, 92, 78), Floor = { RGB(104, 96, 82), RGB(96, 88, 76) },
	Rug = RGB(74, 84, 70), Gate = RGB(90, 96, 88), Lamp = RGB(255, 226, 160), Glass = RGB(72, 92, 96), Cover = cover("Sandbags", "Desk"),
}

LOOKS.Crystals = { -- the amber factory
	Wall = RGB(142, 86, 66), Wall2 = RGB(84, 58, 52), Trim = RGB(176, 164, 144), Roof = RGB(76, 70, 72), Floor = { RGB(112, 104, 98), RGB(102, 94, 90) },
	Rug = RGB(92, 84, 80), Gate = C.Rust, Lamp = RGB(255, 190, 100), Glass = RGB(86, 92, 88), Cover = cover("Machine", "Machine", "Boxes"),
}

LOOKS.Lab = { -- the dino lab
	Wall = RGB(134, 138, 148), Wall2 = RGB(78, 82, 98), Trim = RGB(104, 78, 134), Roof = RGB(112, 116, 128), Floor = { RGB(104, 106, 116), RGB(96, 98, 108) },
	Rug = RGB(82, 84, 98), Gate = RGB(104, 78, 134), Lamp = RGB(206, 196, 240), Glass = RGB(78, 92, 118), Smooth = true, Cover = cover("Pod", "Desk"),
}

-- Windows ----------------------------------------------------------------------------------------------------------

-- at: the middle of the window on the wall, looking outwards (-Z). Seen from both sides
local function window(p: any, look: Look, at: CFrame, w: number, h: number, rng: Random)
	if look.Slits then -- old stone has no glass: two narrow slits under a heavy stone
		for _, x in { -1.5, 1.5 } do
			p:At(V(1.3, h, 2.1), at * CF(x, 0, 0), if rng:NextNumber() < 0.25 then RGB(120, 78, 30) else RGB(20, 18, 20), { studs = false, deco = true, name = "WindowTrim" })
		end
		p:At(V(w + 0.8, 1.2, 2.7), at * CF(0, h / 2 + 0.6, 0), look.Wall2, { studs = false, deco = true, name = "WindowTrim" })
		p:At(V(w + 0.8, 0.8, 2.9), at * CF(0, -h / 2 - 0.4, 0), look.Wall2, { studs = false, deco = true, name = "WindowTrim" })
		return
	end
	p:At(V(w + 1.2, h + 1.2, 1.9), at, look.Trim, { studs = false, deco = true, name = "WindowTrim" })
	local roll = rng:NextNumber()
	if roll < 0.22 then -- somebody left the light on
		p:At(V(w, h, 2.1), at, look.Lamp:Lerp(Color3.new(), 0.42), { studs = false, deco = true, mat = NEON, name = "Window" })
	else
		p:At(V(w, h, 2.1), at, if roll < 0.5 then RGB(22, 24, 32) else look.Glass, { studs = false, deco = true, name = "Window" })
	end
	p:At(V(0.35, h, 2.3), at, look.Trim, { studs = false, deco = true, name = "WindowTrim" })
	p:At(V(w, 0.35, 2.3), at, look.Trim, { studs = false, deco = true, name = "WindowTrim" })
	p:At(V(w + 2, 0.6, 2.9), at * CF(0, -h / 2 - 0.7, 0), look.Wall2, { studs = false, deco = true, name = "WindowTrim" })
	if roll > 0.78 then -- boarded up
		for k, tilt in { 0.18, -0.12 } do
			p:At(V(w + 2, 1, 0.3), at * CF(0, h * (0.2 - (k - 1) * 0.42), -1.3) * ANG(0, 0, tilt), if k == 1 then C.Wood else C.WoodDark, { studs = false, deco = true })
		end
	end
end

-- The building --------------------------------------------------------------------------------------------------------

local COVERS = { -- per floor, clear of the stairs, the pillars and the dens
	{ { -13, -24 }, { 11, -22 }, { -22, -2 }, { 4, 2 }, { 13, 24 } },
	{ { -4, -26 }, { 20, -20 }, { 4, -4 }, { -20, 20 }, { 12, 24 } },
	{ { -4, -27 }, { 18, -26 }, { 3, -5 }, { -20, 10 }, { 20, 2 } },
}

function RunForts.Build(id: string, parent: Instance, cf: CFrame, rng: Random): { [string]: any }
	local look = LOOKS[id]
	local def = Config.Raids[id]
	if RunHalls.Has(id) then
		return RunHalls.Build(id, parent, cf, rng, look, def.Name, window)
	end
	local p = pen(parent, "Landmark_" .. id, cf)
	local wall = { studs = not look.Smooth }
	local floors = Instance.new("Folder")
	floors.Name = "Floors"
	floors.Parent = p.Model
	local function slab(x0: number, z0: number, x1: number, z1: number, top: number, col: Color3)
		p:Box(x0, top - 1, z0, x1, top, z1, col, { studs = not look.Smooth, parent = floors })
	end

	-- a plinth all round, then the floors with a hole over each stair, then the roof
	p:Box(-HX - 1.6, -0.6, -HZ - 1.6, HX + 1.6, 0.05, HZ + 1.6, look.Wall2)
	slab(-HX, -HZ, HX, HZ, 0.12, look.Floor[1])
	slab(-HX, -HZ, STAIR, HZ, H, look.Floor[2])
	slab(STAIR, -HZ, HX, 0, H, look.Floor[2])
	slab(STAIR, RUN, HX, HZ, H, look.Floor[2])
	slab(-STAIR, -HZ, HX, HZ, H * 2, look.Floor[1])
	slab(-HX, -HZ, -STAIR, -RUN, H * 2, look.Floor[1])
	slab(-HX, 0, -STAIR, HZ, H * 2, look.Floor[1])
	p:Box(-HX, H * 3 - 1, -HZ, HX, H * 3, HZ, look.Roof)
	for f = 0, 2 do -- a worn rug in the middle
		p:Trim(V(16, 0.08, 34), CF(0, f * H + (if f == 0 then 0.17 else 0.05), -6), look.Rug)
	end

	-- the outer walls, corner posts, a belt at every floor and the edge of the roof
	local top = H * 3
	for _, s in { -1, 1 } do
		p:Box(math.min(s * HX, s * 33.4), 0, -HZ, math.max(s * HX, s * 33.4), top, HZ, look.Wall, wall)
		p:Box(math.min(s * 6, s * 33.4), 0, -HZ - 1.4, math.max(s * 6, s * 33.4), top, -HZ, look.Wall, wall)
		for _, z in { -HZ - 0.8, HZ + 0.8 } do
			p:Box(s * 32.8 - 1.8, 0, z - 1.6, s * 32.8 + 1.8, top + 3.6, z + 1.6, look.Wall2, wall)
			p:Box(s * 32.8 - 2.2, top + 3.6, z - 2, s * 32.8 + 2.2, top + 4.4, z + 2, look.Trim, { studs = false })
		end
		p:Box(math.min(s * 32, s * 33.6), top, -HZ, math.max(s * 32, s * 33.6), top + 2.4, HZ, look.Wall2, wall)
		for _, y in { H, H * 2, top } do
			p:Trim(V(0.8, 1.1, HZ * 2), CF(s * 33.7, y - 0.5, 0), look.Trim)
		end
		p:Box(math.min(s * 33.4, s * 34), 0, -HZ, math.max(s * 33.4, s * 34), 2.2, HZ, look.Wall2, { studs = false })
	end
	p:Box(-33.4, 0, HZ, 33.4, top, HZ + 1.4, look.Wall, wall)
	p:Box(-6, 10, -HZ - 1.4, 6, top, -HZ, look.Wall, wall)
	for _, z in { -HZ - 0.8, HZ + 0.8 } do
		p:Box(-31, top, z - 0.8, 31, top + 2.4, z + 0.8, look.Wall2, wall)
	end
	for _, y in { H, H * 2, top } do
		p:Trim(V(62, 1.1, 0.8), CF(0, y - 0.5, -HZ - 1.7), look.Trim)
		p:Trim(V(62, 1.1, 0.8), CF(0, y - 0.5, HZ + 1.7), look.Trim)
	end

	-- windows
	for f = 0, 2 do
		local y = f * H + 8.4
		for _, x in if f == 0 then { -24, 24 } else { -24, -8, 8, 24 } do
			window(p, look, CF(x, y, -HZ - 0.7), 5.6, 6.6, rng)
		end
		if f < 2 then
			window(p, look, CF(20, y, HZ + 0.7) * ANG(0, math.pi, 0), 5.6, 6.6, rng)
			window(p, look, CF(-6, y, HZ + 0.7) * ANG(0, math.pi, 0), 5.6, 6.6, rng)
		end
		for _, z in { -28, -10, 10, 28 } do
			window(p, look, CF(-32.7, y, z) * ANG(0, math.pi / 2, 0), 5.6, 6.6, rng)
			if f < 2 or math.abs(z) > 20 then
				window(p, look, CF(32.7, y, z) * ANG(0, -math.pi / 2, 0), 5.6, 6.6, rng)
			end
		end
	end

	-- the entrance: steps, two posts, a small roof and the name on a metal plate
	p:Box(-9, -0.6, -47, 9, 0.1, -HZ - 1.4, look.Floor[1])
	for _, s in { -1, 1 } do
		p:Box(s * 7.6 - 0.8, 0.1, -46.4, s * 7.6 + 0.8, 11, -44.8, look.Wall2, { studs = false })
		p:Box(math.min(s * 5.8, s * 7.2), 0.1, -HZ - 1.9, math.max(s * 5.8, s * 7.2), 11.2, -HZ + 0.3, look.Trim, { studs = false })
		local lamp = p:Glow(V(0.8, 1.2, 0.8), CF(s * 7.6, 9.6, -47), look.Lamp:Lerp(Color3.new(), 0.15))
		p:Light(lamp, look.Lamp, 16, 0.8)
	end
	p:Box(-5.8, 9.8, -HZ - 1.85, 5.8, 11.1, -HZ + 0.25, look.Trim, { studs = false })
	p:Box(-9.4, 11, -47.4, 9.4, 12, -HZ - 1.4, look.Roof)
	local board = p:Box(-9, 12.6, -45.6, 9, 16.4, -45, RGB(42, 44, 50), { studs = false })
	p:Trim(V(18.6, 0.35, 0.8), CF(0, 16.5, -45.3), look.Trim)
	p:Trim(V(18.6, 0.35, 0.8), CF(0, 12.5, -45.3), look.Trim)
	for _, x in { -7, 7 } do
		p:Trim(V(0.6, 1.2, 0.6), CF(x, 12.2, -44.6), C.SteelDark)
	end
	p:Sign(board, Enum.NormalId.Front, def.Name, RGB(222, 214, 196), 26)
	if look.Front then
		look.Front(p, rng)
	end

	-- every floor: four pillars, lamps under the ceiling, cover to hide behind
	for f = 0, 2 do
		local up = pen(p.Model, "Floor" .. f + 1, cf * CF(0, f * H, 0))
		for _, x in { -12, 12 } do
			for _, z in { -14, 14 } do
				up:Box(x - 1.3, 0.05, z - 1.3, x + 1.3, H - 1, z + 1.3, look.Wall2, wall)
				up:Box(x - 1.8, 0.05, z - 1.8, x + 1.8, 1.4, z + 1.8, look.Trim, { studs = false })
				up:Box(x - 1.8, H - 2.4, z - 1.8, x + 1.8, H - 1, z + 1.8, look.Trim, { studs = false })
			end
		end
		for _, z in { -22, 8 } do
			up:At(V(0.3, 1.6, 0.3), CF(0, H - 1.8, z), C.Ink, { studs = false, deco = true })
			local lamp = up:Glow(V(3, 0.5, 3), CF(0, H - 2.8, z), look.Lamp:Lerp(Color3.new(), 0.1))
			up:Light(lamp, look.Lamp, 36, 0.75)
		end
		for _, q in COVERS[f + 1] do
			look.Cover(up, q[1], q[2], rng)
		end
	end

	-- the stairs: steps you see, a smooth ramp you walk on, a wall towards the hall and a railing upstairs
	local gates = {}
	local function stairs(side: number, y: number, dir: number, gate: number)
		-- side 1 = right, -1 = left; dir = which way they climb along z
		local inner, outer = side * STAIR, side * HX
		local x0, x1 = math.min(inner, outer), math.max(inner, outer)
		for k = 0, 15 do
			local z0, z1 = dir * k * RUN / 16, dir * (k + 1) * RUN / 16
			p:Box(x0, y + 0.1, math.min(z0, z1), x1, y + k + 0.55, math.max(z0, z1), if k % 2 == 0 then look.Floor[1] else look.Floor[2], { studs = false, deco = true })
		end
		local ramp = Instance.new("WedgePart")
		ramp.Name = "Ramp"
		ramp.Anchored, ramp.Transparency, ramp.CastShadow, ramp.CanTouch = true, 1, false, false
		ramp.Size = V(x1 - x0, H, RUN)
		ramp.CFrame = cf * CF((x0 + x1) / 2, y + H / 2, dir * RUN / 2) * ANG(0, if dir > 0 then 0 else math.pi, 0)
		ramp.Parent = floors
		local z0, z1 = math.min(0, dir * RUN), math.max(0, dir * RUN)
		local w0, w1 = math.min(inner, inner - side * 0.9), math.max(inner, inner - side * 0.9)
		p:Box(w0, y, z0, w1, y + H - 1, z1, look.Wall, wall)
		p:Box(w0, y + H, z0, w1, y + H + 3, z1, look.Wall2, { studs = false })
		p:Trim(V(1.3, 0.4, RUN + 0.6), CF((w0 + w1) / 2, y + H + 3.1, (z0 + z1) / 2), look.Trim)
		-- the end of the hole over the foot
		p:Box(x0, y + H, if dir > 0 then -0.9 else 0, x1, y + H + 3, if dir > 0 then 0 else 0.9, look.Wall2, { studs = false })
		-- the gate at the foot
		p:Box(x0, y + 8, if dir > 0 then 0 else -0.8, x1, y + H - 1, if dir > 0 then 0.8 else 0, look.Wall, wall)
		p:Trim(V(x1 - x0, 1, 1.3), CF((x0 + x1) / 2, y + 8.2, 0), look.Trim)
		gates[gate] = { X0 = x0, X1 = x1, Y = y, Z = -dir * 0.5 }
	end
	stairs(1, 0, 1, 2)
	stairs(-1, H, -1, 3)

	-- the vault
	local v0 = H * 2
	for _, s in { -1, 1 } do
		p:Box(math.min(s * 14, s * 15), v0, 24, math.max(s * 14, s * 15), top - 1, HZ, look.Wall2, wall)
		p:Box(math.min(s * 4.5, s * 14), v0, 24, math.max(s * 4.5, s * 14), top - 1, 25, look.Wall2, wall)
		p:Box(math.min(s * 4.3, s * 5.6), v0, 23.6, math.max(s * 4.3, s * 5.6), v0 + 9, 25.4, C.GoldDark, { studs = false })
	end
	p:Box(-4.5, v0 + 8, 24, 4.5, top - 1, 25, look.Wall2, wall)
	p:Trim(V(28, 0.1, 12.6), CF(0, v0 + 0.06, 31.5), RGB(120, 92, 44))
	local shine = p:Glow(V(6, 0.4, 0.3), CF(0, v0 + 10, HZ - 0.3), C.GoldDark)
	p:Light(shine, C.Gold, 20, 1.2)
	gates[4] = { X0 = -4.3, X1 = 4.3, Y = v0, Z = 24.5 }

	-- the gates: bars that slide up into the wall
	for i, g in gates do
		local m = Instance.new("Model")
		m.Name = "Gate"
		m.Parent = p.Model
		local col = if i == 4 then C.GoldDark else look.Gate
		local mid, w = (g.X0 + g.X1) / 2, g.X1 - g.X0
		local main = p:Box(g.X0, g.Y + 0.05, g.Z - 0.3, g.X1, g.Y + 8, g.Z + 0.3, C.Ink, { studs = false, transp = 1, parent = m, name = "Solid" })
		main.CastShadow = false
		for k = 0, 5 do
			p:At(V(0.7, 7.9, 0.7), CF(g.X0 + 0.6 + k * (w - 1.2) / 5, g.Y + 4, g.Z), col, { studs = false, deco = true, parent = m })
		end
		for _, y in { 1.4, 4, 6.6 } do
			p:At(V(w, 0.6, 0.5), CF(mid, g.Y + y, g.Z), Shade(col, 0.75), { studs = false, deco = true, parent = m })
		end
		p:At(V(2, 2, 1.3), CF(mid, g.Y + 4, g.Z), if i == 4 then C.Gold else RGB(158, 52, 44), { studs = false, deco = true, parent = m, name = "Lock" })
		m.PrimaryPart = main
		gates[i] = m
	end

	-- the dens: dark doorways, and outside a bay on the wall where they wait
	local dens: { any } = { {}, {}, {} }
	local function den(f: number, at: CFrame) -- at: on the wall, looking into the hall
		local y = (f - 1) * H
		local w = CF(0, y, 0) * at
		p:At(V(7.4, 9, 0.6), w * CF(0, 4.5, 0.1), RGB(10, 9, 14), { studs = false, deco = true })
		for _, q in { -4.1, 4.1 } do
			p:At(V(0.9, 9.6, 1), w * CF(q, 4.8, 0), look.Trim, { studs = false, deco = true })
		end
		p:At(V(9.2, 1, 1.1), w * CF(0, 9.6, 0), look.Trim, { studs = false, deco = true })
		for _, e in { -0.6, 0.6 } do -- something looks at you
			p:Glow(V(0.5, 0.36, 0.12), w * CF(e, 4.4, -0.26), RGB(170, 40, 34))
		end
		table.insert(dens[f], { From = cf * (w * V(0, 0.1, 3.8)), To = cf * (w * V(0, 0.1, -7)) })
	end
	for _, x in { -18, 6 } do
		p:Box(x - 5, 0, HZ + 1.4, x + 5, H + 11.5, HZ + 8, look.Wall2, wall)
		p:Box(x - 5.6, H + 11.5, HZ + 1.4, x + 5.6, H + 12.6, HZ + 8.6, look.Roof, { studs = false })
		for f = 1, 2 do
			den(f, CF(x, 0, HZ) * ANG(0, 0, 0))
		end
	end
	for _, z in { -10, 12 } do
		p:Box(33.4, H * 2 - 1.5, z - 5, 40, H * 2 + 11, z + 5, look.Wall2, wall)
		p:Box(33.4, H * 2 + 11, z - 5.6, 40.6, H * 2 + 12, z + 5.6, look.Roof, { studs = false })
		for _, q in { -3.5, 3.5 } do
			p:Bar(V(33.4, H * 2 - 7, z + q), V(39, H * 2 - 1.5, z + q), 0.9, look.Trim, { studs = false })
		end
		den(3, CF(HX, 0, z) * ANG(0, math.pi / 2, 0))
	end

	if look.Top then
		look.Top(pen(p.Model, "Top", cf * CF(0, top, 0)), rng)
	end

	-- (v180) cupboards to look for the key in, five on every floor, against the walls
	local search: { { CFrame } } = {}
	for f, list in {
		{ { -30.4, -20, -1 }, { -30.4, 3, -1 }, { -30.4, 20, -1 }, { 30.4, -20, 1 }, { 30.4, -6, 1 } },
		{ { -30.4, 9, -1 }, { -30.4, 28, -1 }, { 30.4, -28, 1 }, { 30.4, -12, 1 }, { 30.4, 33, 1 } },
		{ { -30.4, 6, -1 }, { -30.4, 20, -1 }, { -30.4, 33, -1 }, { 30.4, -28, 1 }, { 30.4, 1, 1 } },
	} do
		search[f] = {}
		for k, q in list do
			search[f][k] = cf * CF(q[1], (f - 1) * H + 0.12, q[2]) * ANG(0, q[3] * math.pi / 2, 0)
		end
	end
	RunSkin.Dress(p.Model, "Hall" .. id, cf)
	return {
		Model = p.Model, Floors = floors, Dens = dens, Spots = { Search = search },
		Gates = { [2] = gates[2], [3] = gates[3], Vault = gates[4] },
		Chest = cf * CF(0, v0 + 0.12, 32), Small = cf * CF(26, H + 0.05, -31) * ANG(0, math.pi / 2, 0),
		-- something to eat after the first and the second floor, next to the stairs
		Rest = { cf * CF(16, 1, -5), cf * CF(-16, H + 1, 5) },
	}
end

return RunForts
