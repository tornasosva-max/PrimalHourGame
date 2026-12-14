-- Intro/Lab (v144): the CHRONOS time lab set for the intro cutscene. Built on the client high
-- above the outpost (so the outpost stays streamed in), torn down when the cutscene no longer
-- needs it. Blocky stud style. No lights: every glow is a Neon part or a LightInfluence-0 gui,
-- and nothing casts shadows, so the sun still reaches inside the closed room.
-- Local space: floor at y 0, room x -36..36, z -34..34, door in the front wall (z -34) at x -18,
-- time machine ring centred at (0, 10.6, 18) facing -Z, lever at (7, 3, 3).

local Kit = require(script.Parent.Kit)

local Lab = {}
Lab.__index = Lab

Lab.ORIGIN = CFrame.new(0, 1400, 925)
Lab.RING = Vector3.new(0, 10.6, 18)
Lab.RING_RADIUS = 8.8
Lab.LEVER_PIVOT = Vector3.new(7, 2.2, 3.6)
Lab.LEVER_LENGTH = 2.3
Lab.LEVER_UP = math.rad(10)
Lab.LEVER_DOWN = math.rad(-45)

local C = Color3.fromRGB
local FLOOR_A, FLOOR_B = C(190, 198, 210), C(166, 175, 190)
local WALL, SEAM = C(224, 228, 235), C(78, 86, 100)
local BAND_LOW, BAND_HIGH = C(56, 62, 76), C(46, 52, 64)
local CYAN = C(90, 215, 255)
local LIGHT = C(225, 240, 255)
local ORANGE = C(236, 120, 40)
local HAZARD_Y, HAZARD_K = C(245, 196, 40), C(34, 34, 38)
local METAL, METAL_D, DARK = C(140, 148, 162), C(88, 96, 110), C(42, 46, 54)
local COIL_OFF, COIL_ON = C(58, 66, 80), C(120, 228, 255)
local RED = C(225, 45, 45)
local NEON = Enum.Material.Neon
local PLASTIC = Enum.Material.SmoothPlastic

local SUB_FONT = Font.new("rbxasset://fonts/families/Michroma.json")
local TITLE_FONT = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Heavy)

export type Lab = typeof(setmetatable({} :: { [string]: any }, Lab))

function Lab.new(parent: Instance): Lab
	local self = setmetatable({}, Lab) :: any
	local folder = Instance.new("Folder")
	folder.Name = "Lab"
	self.Folder = folder
	self.F = Lab.ORIGIN
	self.Door = 0
	self.Lever = Lab.LEVER_UP
	self.RingCoils = 0
	self.PylonBands = 0
	self.Power = 0
	self.LightFlicker = 0
	self.LightsDim = 0
	self.Arcs = 0
	self.Ceiling = {}
	self.Strips = {}
	self.DoorParts = {}
	self.RingCoilParts = {}
	self.BandParts = { {}, {} }
	self.ArcSegs = {}
	self.Screens = {}
	self._arcClock = 0

	local F = self.F
	local function B(a: Vector3, b: Vector3, props: { [string]: any }): Part
		props.Parent = props.Parent or folder
		return Kit.Box(F, a, b, props)
	end
	local V = Vector3.new

	-- Floor: 8-stud two-tone tiles with studs
	for ix = 0, 8 do
		for iz = 0, 8 do
			local x0, z0 = -36 + ix * 8, -34 + iz * 8
			local z1 = math.min(z0 + 8, 34)
			B(V(x0, -1, z0), V(x0 + 8, 0, z1), {
				Name = "Tile",
				Color = if (ix + iz) % 2 == 0 then FLOOR_A else FLOOR_B,
				Studs = true,
			})
		end
	end

	-- Walls: each built in its own frame (x along the wall, +z into the room, inner face at z 0)
	local function wall(W: CFrame, half: number, gap: { number }?)
		local function span(x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, props)
			local function emit(a: number, b: number, c: number, d: number)
				if b - a > 0.01 and d - c > 0.01 then
					local p = table.clone(props)
					p.Parent = folder
					local part = Kit.Box(W, V(a, c, z0), V(b, d, z1), p)
					if props.Material == NEON then
						table.insert(self.Strips, part)
					end
				end
			end
			if gap and y0 < gap[3] then
				-- the ends tuck 0.05 into the door posts and the piece over the door starts just inside
				-- the lintel, so no wall face lies exactly on a post or lintel face (no flicker)
				emit(x0, gap[1] - 0.05, y0, y1)
				emit(gap[2] + 0.05, x1, y0, y1)
				if y1 > gap[3] then
					emit(gap[1] - 0.05, gap[2] + 0.05, gap[3] + 0.05, y1)
				end
			else
				emit(x0, x1, y0, y1)
			end
		end
		span(-half, half, 0, 3, -1, 0.3, { Name = "BandLow", Color = BAND_LOW })
		span(-half, half, 3, 3.4, -1, 0.35, { Name = "Strip", Color = CYAN, Material = NEON })
		span(-half, half, 3.4, 22, -1, 0, { Name = "Panel", Color = WALL })
		span(-half, half, 21.7, 22.2, -1, 0.25, { Name = "Trim", Color = METAL })
		span(-half, half, 22.2, 30, -1, 0.2, { Name = "BandHigh", Color = BAND_HIGH })
		local x = -half + 8
		while x < half - 1 do
			local inGap = gap and x > gap[1] - 1 and x < gap[2] + 1
			if not inGap then
				Kit.Box(W, V(x - 0.25, 3.4, -1), V(x + 0.25, 21.7, 0.2), { Name = "Seam", Color = SEAM, Parent = folder })
			end
			x += 8
		end
	end
	wall(F * CFrame.new(0, 0, 34) * CFrame.Angles(0, math.pi, 0), 36)
	wall(F * CFrame.new(0, 0, -34), 36, { -22, -14, 10 })
	wall(F * CFrame.new(-36, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), 34)
	wall(F * CFrame.new(36, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0), 34)
	-- corner posts
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			B(V(sx * 36 - 1, 0, sz * 34 - 1), V(sx * 36 + 1, 30, sz * 34 + 1), { Name = "Corner", Color = BAND_HIGH })
		end
	end

	-- Ceiling with beams and six light panels (they flicker)
	B(V(-37, 30, -35), V(37, 31, 35), { Name = "Ceiling", Color = C(196, 202, 212) })
	for _, z in { -27, -9, 9, 27 } do
		B(V(-36, 28.6, z - 0.8), V(36, 30, z + 0.8), { Name = "Beam", Color = BAND_HIGH })
	end
	for _, x in { -18, 18 } do
		for _, z in { -18, 0, 18 } do
			B(V(x - 6.6, 29.3, z - 2.4), V(x + 6.6, 30, z + 2.4), { Name = "LightFrame", Color = DARK })
			local p = B(V(x - 6, 29.1, z - 1.8), V(x + 6, 29.6, z + 1.8), {
				Name = "Light",
				Color = LIGHT,
				Material = NEON,
			})
			table.insert(self.Ceiling, p)
		end
	end

	-- Door (sliding halves hidden inside the wall when open) and the corridor behind it
	B(V(-23.2, 0, -35.2), V(-22, 10, 0.6 - 34), { Name = "DoorPost", Color = DARK })
	B(V(-14, 0, -35.2), V(-12.8, 10, 0.6 - 34), { Name = "DoorPost", Color = DARK })
	B(V(-23.2, 10, -35.2), V(-12.8, 11.2, 0.6 - 34), { Name = "DoorLintel", Color = DARK })
	B(V(-22, 10.35, -33.45), V(-14, 10.85, -33.35), { Name = "DoorStripe", Color = ORANGE, Material = NEON })
	local sign = B(V(-21, 12, -33.9), V(-15, 14, -33.6), { Name = "DoorSign", Color = DARK })
	local sg = Kit.Screen(sign, Enum.NormalId.Back, 40)
	Kit.Text(sg, { Text = "TIME LAB 07", FontFace = SUB_FONT, TextColor3 = ORANGE, Size = UDim2.fromScale(0.9, 0.6), Position = UDim2.fromScale(0.05, 0.2) })
	for side = -1, 1, 2 do
		local x0 = if side < 0 then -22 else -18
		local main = B(V(x0, 0, -34.6), V(x0 + 4, 10, -34.1), { Name = "DoorHalf", Color = C(214, 218, 226) })
		-- (the stripe stops 0.03 short of the half's edges: flush end faces flickered on the sliding edge)
		local stripe = B(V(x0 + 0.03, 4.5, -34.65), V(x0 + 3.97, 5.3, -34.05), { Name = "DoorHalfStripe", Color = ORANGE })
		local window = B(V(x0 + 1, 6.4, -34.65), V(x0 + 3, 8.6, -34.05), { Name = "DoorWindow", Color = C(30, 40, 56) })
		for _, part in { main, stripe, window } do
			table.insert(self.DoorParts, { Part = part, Base = part.CFrame, Dir = side })
		end
	end
	-- corridor (dim, so the doorway reads as a way in)
	B(V(-25, -1, -48), V(-11, 0, -34), { Name = "CorridorFloor", Color = C(70, 76, 88), Studs = true })
	B(V(-25, 0, -48), V(-24, 12, -35), { Name = "CorridorWall", Color = C(84, 90, 104) })
	B(V(-12, 0, -48), V(-11, 12, -35), { Name = "CorridorWall", Color = C(84, 90, 104) })
	B(V(-25, 12, -48), V(-11, 13, -35), { Name = "CorridorCeiling", Color = C(60, 66, 78) })
	B(V(-25, 0, -49), V(-11, 13, -48), { Name = "CorridorEnd", Color = C(60, 66, 78) })
	B(V(-23.9, 0.6, -47.5), V(-23.7, 1, -35.5), { Name = "CorridorStrip", Color = CYAN, Material = NEON })
	B(V(-12.3, 0.6, -47.5), V(-12.1, 1, -35.5), { Name = "CorridorStrip", Color = CYAN, Material = NEON })
	B(V(-20, 11.6, -45), V(-16, 12, -38), { Name = "CorridorLight", Color = LIGHT, Material = NEON })

	-- Machine dais (two stepped octagon tiers) with hazard stripes along the front. Each tier is
	-- a cross of boxes that only touch (overlapping boxes would share a flickering top face).
	B(V(-13, 0, 9), V(13, 0.8, 27), { Name = "DaisLow", Color = METAL_D, Studs = true })
	B(V(-9, 0, 5), V(9, 0.8, 9), { Name = "DaisLow", Color = METAL_D, Studs = true })
	B(V(-9, 0, 27), V(9, 0.8, 31), { Name = "DaisLow", Color = METAL_D, Studs = true })
	B(V(-10, 0.8, 11), V(10, 1.6, 25), { Name = "DaisHigh", Color = METAL, Studs = true })
	B(V(-7, 0.8, 8), V(7, 1.6, 11), { Name = "DaisHigh", Color = METAL, Studs = true })
	B(V(-7, 0.8, 25), V(7, 1.6, 28), { Name = "DaisHigh", Color = METAL, Studs = true })
	for i = 0, 11 do
		local x0 = -9 + i * 1.5
		B(V(x0, 0.8, 5.3), V(x0 + 1.5, 0.86, 6.6), { Name = "Hazard", Color = if i % 2 == 0 then HAZARD_Y else HAZARD_K })
	end

	-- The ring: blocky cells (1.5 studs) between radius 9 and 11.5, open at the bottom
	local ring = Lab.RING
	for i = -8, 8 do
		for j = -8, 8 do
			local x, y = i * 1.5, ring.Y + j * 1.5
			local d = math.sqrt(x * x + (y - ring.Y) ^ 2)
			if d >= 8.9 and d <= 11.6 and y > 2.6 then
				local color = if d < 10.2 then METAL else METAL_D
				if y > ring.Y + 9.5 and math.abs(x) <= 1.6 then
					color = ORANGE
				end
				B(V(x - 0.75, y - 0.75, 16.5), V(x + 0.75, y + 0.75, 19.5), { Name = "RingCell", Color = color, Studs = true })
			end
		end
	end
	-- coils: eight blocks around the ring that light up one by one
	for k = 0, 7 do
		local a = math.rad(22.5 + k * 45)
		local cx, cy = math.cos(a) * 10.25, ring.Y + math.sin(a) * 10.25
		if cy > 3 then
			local p = B(V(cx - 1.1, cy - 1.1, 16.2), V(cx + 1.1, cy + 1.1, 19.8), { Name = "Coil", Color = COIL_OFF })
			table.insert(self.RingCoilParts, p)
		end
	end
	table.sort(self.RingCoilParts, function(a, b)
		return a.Position.Y < b.Position.Y
	end)
	-- feet holding the ring on the dais
	for _, s in { -1, 1 } do
		B(V(s * 8.6 - 1.6, 1.6, 15.6), V(s * 8.6 + 1.6, 4.4, 20.4), { Name = "RingFoot", Color = DARK })
		B(V(s * 8.6 - 1.7, 3.2, 15.5), V(s * 8.6 + 1.7, 3.6, 20.5), { Name = "RingFootStripe", Color = ORANGE })
	end

	-- Pylons with four coil bands each, caps and conduits into the ring
	for pi, s in { -1, 1 } do
		local x = s * 15
		B(V(x - 1.6, 0, 16.4), V(x + 1.6, 1.2, 19.6), { Name = "PylonBase", Color = DARK, Studs = true })
		B(V(x - 1, 1.2, 17), V(x + 1, 19, 19), { Name = "Pylon", Color = METAL_D })
		for b = 1, 4 do
			local y = 1.6 + b * 3.6
			local p = B(V(x - 1.6, y - 0.7, 16.4), V(x + 1.6, y + 0.7, 19.6), { Name = "PylonBand", Color = COIL_OFF })
			self.BandParts[pi][b] = p
		end
		B(V(x - 1.5, 19, 16.5), V(x + 1.5, 20.6, 19.5), { Name = "PylonCap", Color = DARK, Studs = true })
		B(V(x - 1.55, 19.6, 16.45), V(x + 1.55, 20, 19.55), { Name = "PylonCapStripe", Color = ORANGE })
		local a = F * V(x - s * 0.6, 19.6, 18)
		local b2 = F * V(s * 10.6, 16.6, 18)
		Kit.Beam(a, b2, 1, 1, { Name = "Conduit", Color = DARK, Parent = folder })
		Kit.Beam(a:Lerp(b2, 0.12), a:Lerp(b2, 0.2), 1.4, 1.4, { Name = "Coupler", Color = ORANGE, Parent = folder })
		Kit.Beam(a:Lerp(b2, 0.8), a:Lerp(b2, 0.88), 1.4, 1.4, { Name = "Coupler", Color = ORANGE, Parent = folder })
	end

	-- Power core (left) and floor cables
	B(V(-35, 0, 13), V(-25, 1.6, 23), { Name = "CoreBase", Color = DARK, Studs = true })
	B(V(-33.5, 1.6, 14.5), V(-26.5, 17, 21.5), { Name = "Core", Color = METAL })
	B(V(-26.6, 3, 16.6), V(-26.3, 15, 19.4), { Name = "CoreWindow", Color = CYAN, Material = NEON })
	for _, y in { 5, 10, 15 } do
		B(V(-34, y - 0.5, 14), V(-26, y + 0.5, 22), { Name = "CoreBand", Color = DARK })
	end
	B(V(-32.5, 17, 15.5), V(-27.5, 18.5, 20.5), { Name = "CoreCap", Color = DARK, Studs = true })
	local cables = 0
	local function cable(a: Vector3, b: Vector3)
		-- each cable sits a hair higher than the last, so joined or crossing cables never share a top face
		cables += 1
		local lift = V(0, cables * 0.012, 0)
		local pa, pb = F * (a + lift), F * (b + lift)
		Kit.Beam(pa, pb, 0.7, 0.6, { Name = "Cable", Color = C(30, 32, 38), Parent = folder })
		Kit.Beam(pa:Lerp(pb, 0.48), pa:Lerp(pb, 0.54), 1, 0.9, { Name = "Coupler", Color = ORANGE, Parent = folder })
	end
	cable(V(-25, 0.3, 18.5), V(-16.6, 0.3, 18.5))
	cable(V(-25, 0.3, 17), V(-12, 0.3, 14))
	cable(V(16.6, 0.3, 18.5), V(20, 0.3, 8))
	cable(V(20, 0.3, 8), V(18, 0.3, 4.5))
	cable(V(7, 0.3, 4.2), V(5, 0.3, 8.5))

	-- Console with three monitors (status text changes during the power-up)
	B(V(11, 0, 2), V(19, 2.8, 5), { Name = "Console", Color = DARK })
	B(V(10.8, 2.8, 1.6), V(19.2, 3.3, 5.2), { Name = "ConsoleTop", Color = METAL, Studs = true })
	for i = 0, 2 do
		local x0 = 11.2 + i * 2.6
		local scr = B(V(x0, 3.3, 3.6), V(x0 + 2.4, 5.8, 3.9), { Name = "Monitor", Color = C(18, 24, 34) })
		local g = Kit.Screen(scr, Enum.NormalId.Front, 60)
		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = C(8, 22, 34)
		bg.BorderSizePixel = 0
		bg.Parent = g
		local label = Kit.Text(bg, {
			Text = "OFFLINE",
			FontFace = SUB_FONT,
			TextColor3 = RED,
			Size = UDim2.fromScale(0.86, 0.36),
			Position = UDim2.fromScale(0.07, 0.48),
		})
		Kit.Text(bg, {
			Text = ({ "TEMPORAL FIELD", "CORE OUTPUT", "TARGET ERA" })[i + 1],
			FontFace = SUB_FONT,
			TextColor3 = C(150, 190, 210),
			Size = UDim2.fromScale(0.86, 0.22),
			Position = UDim2.fromScale(0.07, 0.16),
		})
		table.insert(self.Screens, label)
	end

	-- The lever on its pedestal (the arm turns about the pivot's X axis)
	B(V(5.6, 0, 2.6), V(8.4, 0.3, 5.0), { Name = "LeverPlate", Color = HAZARD_Y, Studs = true })
	B(V(6.4, 0.3, 3.0), V(7.6, 1.7, 4.2), { Name = "LeverPost", Color = DARK })
	B(V(6.2, 1.7, 2.9), V(7.8, 2.3, 4.3), { Name = "LeverHousing", Color = METAL })
	B(V(6.15, 1.9, 2.85), V(7.85, 2.1, 4.35), { Name = "LeverHousingStripe", Color = RED })
	self.LeverArm = Kit.Part({ Name = "LeverArm", Color = METAL_D, Size = V(0.32, Lab.LEVER_LENGTH, 0.32), Parent = folder })
	self.LeverKnob = Kit.Part({ Name = "LeverKnob", Shape = Enum.PartType.Ball, Color = RED, Size = V(0.8, 0.8, 0.8), Parent = folder })

	-- Props: workbench, crates, whiteboard, logo
	B(V(-35.8, 0, -22), V(-31, 3, -8), { Name = "Bench", Color = DARK })
	B(V(-35.6, 3, -22.3), V(-30.6, 3.4, -7.7), { Name = "BenchTop", Color = METAL, Studs = true })
	for i = 0, 2 do
		local z0 = -20 + i * 4
		B(V(-34.4, 3.4, z0), V(-33.2, 4.8, z0 + 0.9), { Name = "Beaker", Color = CYAN, Material = NEON, Transparency = 0.35 })
	end
	local benchScreen = B(V(-35.6, 3.4, -11.6), V(-35.2, 6, -8.4), { Name = "BenchScreen", Color = C(18, 24, 34) })
	local bsg = Kit.Screen(benchScreen, Enum.NormalId.Right, 50)
	Kit.Text(bsg, { Text = "SPECIMEN DATA\nERA: CRETACEOUS", FontFace = SUB_FONT, TextColor3 = CYAN, TextWrapped = true })
	for i, spec in { { -34, -32, 0 }, { -34, -27, 0 }, { -34, -29.5, 4 } } do
		local x, z, y = spec[1], spec[2], spec[3]
		B(V(x - 2, y, z - 2), V(x + 2, y + 4, z + 2), { Name = "Crate", Color = C(226, 228, 232), Studs = true })
		B(V(x - 2.05, y + 1.6, z - 2.05), V(x + 2.05, y + 2.4, z + 2.05), { Name = "CrateBand", Color = if i == 2 then HAZARD_Y else ORANGE })
	end
	local board = B(V(35.6, 7, -24), V(35.9, 15, -10), { Name = "Whiteboard", Color = C(245, 246, 248) })
	B(V(35.75, 6.6, -24.4), V(36, 15.4, -9.6), { Name = "WhiteboardFrame", Color = DARK })
	local wsg = Kit.Screen(board, Enum.NormalId.Left, 30)
	Kit.Text(wsg, {
		Text = "PROJECT PRIMAL HOUR\nT - 66,000,000 YRS\nDO NOT ENTER UNTIL STABLE!",
		FontFace = SUB_FONT,
		TextColor3 = C(40, 60, 120),
		TextWrapped = true,
		Size = UDim2.fromScale(0.9, 0.8),
		Position = UDim2.fromScale(0.05, 0.1),
	})
	local logo = B(V(-11, 23, 33.4), V(11, 28.6, 33.8), { Name = "Logo", Color = DARK })
	local lsg = Kit.Screen(logo, Enum.NormalId.Front, 30)
	Kit.Text(lsg, { Text = "CHRONOS", FontFace = TITLE_FONT, TextColor3 = ORANGE, Size = UDim2.fromScale(0.8, 0.62), Position = UDim2.fromScale(0.1, 0.08) })
	Kit.Text(lsg, { Text = "TEMPORAL RESEARCH DIVISION", FontFace = SUB_FONT, TextColor3 = C(220, 226, 236), Size = UDim2.fromScale(0.7, 0.18), Position = UDim2.fromScale(0.15, 0.72) })

	-- Electric arcs (zigzag Neon segments, re-drawn every few frames while active)
	self.ArcEnds = {
		{ F * V(-15, 20.8, 18), F * V(-6.5, 18.5, 18) },
		{ F * V(15, 20.8, 18), F * V(6.5, 18.5, 18) },
		{ F * V(-26.4, 12, 18), F * V(-11, 8, 18) },
		{ F * V(-8.7, 4.4, 18), F * V(-9.5, 0.9, 12) },
		{ F * V(8.7, 4.4, 18), F * V(10.5, 0.9, 13) },
	}
	for a = 1, #self.ArcEnds do
		self.ArcSegs[a] = {}
		for s = 1, 6 do
			self.ArcSegs[a][s] = Kit.Part({ Name = "Arc", Color = C(190, 240, 255), Material = NEON, Transparency = 1, Size = V(0.18, 0.18, 1), Parent = folder })
		end
	end

	folder.Parent = parent
	self:Step(0)
	return self
end

function Lab.At(self: Lab, x: number, y: number, z: number): Vector3
	return self.F * Vector3.new(x, y, z)
end

-- floor height (local y) under local (x, z): the stepped dais around the machine
function Lab.GroundY(_self: Lab, x: number, z: number): number
	local dx, dz = math.abs(x), math.abs(z - 18)
	if (dx <= 10 and dz <= 7) or (dx <= 7 and dz <= 10) then
		return 1.6
	elseif (dx <= 13 and dz <= 9) or (dx <= 9 and dz <= 13) then
		return 0.8
	end
	return 0
end

-- lever angle that puts the knob closest to a world point (the actor's hand)
function Lab.LeverAngleFor(self: Lab, worldPos: Vector3): number
	local rel = self.F:PointToObjectSpace(worldPos) - Lab.LEVER_PIVOT
	local a = math.atan2(rel.Z, math.max(rel.Y, 0.05))
	return math.clamp(a, Lab.LEVER_DOWN, Lab.LEVER_UP)
end

function Lab.KnobPosition(self: Lab, angle: number?): Vector3
	local a = angle or self.Lever
	return (self.F * CFrame.new(Lab.LEVER_PIVOT) * CFrame.Angles(a, 0, 0) * CFrame.new(0, Lab.LEVER_LENGTH + 0.1, 0)).Position
end

function Lab.SetScreens(self: Lab, texts: { string }, color: Color3)
	for i, label in self.Screens do
		if texts[i] then
			label.Text = texts[i]
		end
		label.TextColor3 = color
	end
end

local function setGlow(part: BasePart, on: boolean, onColor: Color3, offColor: Color3)
	local mat = if on then NEON else PLASTIC
	if part.Material ~= mat then
		part.Material = mat
		part.Color = if on then onColor else offColor
	end
end

function Lab.Step(self: Lab, dt: number)
	-- door halves slide sideways into the wall. 4.4, not 4: at 4 the open halves' end faces stopped
	-- exactly on the door posts' inner faces (same plane, same facing) and flickered; at 4.4 they
	-- tuck 0.4 inside the posts, out of sight from every angle
	for _, d in self.DoorParts do
		d.Part.CFrame = d.Base * CFrame.new(d.Dir * 4.4 * self.Door, 0, 0)
	end
	-- lever
	local pivot = self.F * CFrame.new(Lab.LEVER_PIVOT) * CFrame.Angles(self.Lever, 0, 0)
	self.LeverArm.CFrame = pivot * CFrame.new(0, Lab.LEVER_LENGTH / 2, 0)
	self.LeverKnob.CFrame = pivot * CFrame.new(0, Lab.LEVER_LENGTH + 0.1, 0)
	-- coils and pylon bands (they shimmer when the machine runs hot)
	local hot = self.Power > 0.5
	for i, p in self.RingCoilParts do
		local on = i <= self.RingCoils
		if on and hot and math.random() < 0.04 * self.Power then
			on = false
		end
		setGlow(p, on, COIL_ON, COIL_OFF)
	end
	for _, list in self.BandParts do
		for b, p in list do
			local on = b <= self.PylonBands
			if on and hot and math.random() < 0.03 * self.Power then
				on = false
			end
			setGlow(p, on, COIL_ON, COIL_OFF)
		end
	end
	-- ceiling lights: dim (machine drawing power) and flicker
	for _, p in self.Ceiling do
		local on = self.LightsDim < 0.5
		if self.LightFlicker > 0 and math.random() < self.LightFlicker * 0.35 then
			on = not on
		end
		setGlow(p, on, LIGHT, C(70, 76, 88))
	end
	for _, p in self.Strips do
		local on = self.LightsDim < 0.9
		if self.LightFlicker > 0 and math.random() < self.LightFlicker * 0.2 then
			on = not on
		end
		setGlow(p, on, CYAN, C(40, 70, 90))
	end
	-- arcs
	self._arcClock += dt
	if self._arcClock > 0.05 then
		self._arcClock = 0
		for a, ends in self.ArcEnds do
			local segs = self.ArcSegs[a]
			local show = self.Arcs > 0 and math.random() < self.Arcs
			if show then
				local p0, p1 = ends[1], ends[2]
				local prev = p0
				for s = 1, #segs do
					local k = s / #segs
					local nxt = if s == #segs
						then p1
						else p0:Lerp(p1, k) + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 1.8
					local seg = segs[s]
					local len = (nxt - prev).Magnitude
					seg.Size = Vector3.new(0.18, 0.18, len)
					seg.CFrame = CFrame.lookAt((prev + nxt) / 2, nxt)
					seg.Transparency = 0
					prev = nxt
				end
			else
				for _, seg in segs do
					seg.Transparency = 1
				end
			end
		end
	end
end

function Lab.Destroy(self: Lab)
	self.Folder:Destroy()
end

return Lab
