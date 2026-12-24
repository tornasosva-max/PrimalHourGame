-- Stalker box rig (v171): the thing in the dark of a survival run. The skeleton and body blocks of our own
-- TyrannusRex rig in shadow colours, with burning eyes, glowing teeth, a crown of crooked horns, a row of
-- jagged spikes from its neck to its tail and glowing scars. Written by hand on top of the generated rig.

local base = require(script.Parent.TyrannusRex)

local rig = {
	Scale = base.Scale,
	Bones = base.Bones,
	Boxes = table.clone(base.Boxes),
	Colors = table.clone(base.Colors),
	Glow = table.clone(base.Glow),
}

-- everything black-violet...
for key in rig.Colors do
	rig.Colors[key] = "1d1a2b"
end
for key, hex in { A1 = "211d31", A2 = "2d2744", A3 = "191626", A4 = "110f1b", BE = "3a3158", BL = "443a66", LV = "4a1f5c", LY = "2a1c3c", MO = "2a0610", CL = "d8d2ea", CR = "4a1f5c", CS = "331440" } do
	rig.Colors[key] = hex
end
-- ...but what looks at you glows
for key, hex in { EY = "ff2b36", IR = "ffd23c", WH = "ffffff", TE = "ffb3a0", ZG = "ff3340", ZH = "35304f", ZP = "7a4cff" } do
	rig.Colors[key] = hex
	if key ~= "ZH" then
		rig.Glow[key] = true
	end
end

local X, Y, Z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
local function add(bone: string, key: string, size: Vector3, pos: Vector3, turn: CFrame?)
	local r = turn or CFrame.identity
	table.insert(rig.Boxes, { bone, key, size, pos, r * X, r * Y, r * Z })
end

-- the highest block of a bone near `z`
local function topAt(bone: string, z: number): number?
	local best: number? = nil
	for _, b in base.Boxes do
		if b[1] == bone then
			local cf = CFrame.fromMatrix(b[4], b[5], b[6], b[7])
			local h = b[3] / 2
			local ez = math.abs(cf.XVector.Z) * h.X + math.abs(cf.YVector.Z) * h.Y + math.abs(cf.ZVector.Z) * h.Z
			local ey = math.abs(cf.XVector.Y) * h.X + math.abs(cf.YVector.Y) * h.Y + math.abs(cf.ZVector.Y) * h.Z
			if math.abs(z - b[4].Z) < ez then
				best = math.max(best or -math.huge, b[4].Y + ey)
			end
		end
	end
	return best
end

-- the spikes along its back: crooked, tall over the shoulders, small on the tail
for i, s in { { "neck", -20, 6 }, { "body", -11, 9.5 }, { "body", -4, 12 }, { "body", 3, 11 }, { "body", 10, 8.5 }, { "tail1", 19, 7 }, { "tail2", 30, 5.5 }, { "tail3", 42, 4 } } do
	local top = topAt(s[1], s[2])
	if top then
		local lean = CFrame.Angles(0.42, 0, if i % 2 == 0 then 0.16 else -0.16)
		local at = Vector3.new(0, top - 1, s[2])
		add(s[1], "ZH", Vector3.new(2.6, s[3], 3.4), at + lean * Vector3.new(0, s[3] / 2, 0), lean)
		add(s[1], "ZG", Vector3.new(1.6, s[3] * 0.35, 2.2), at + lean * Vector3.new(0, s[3] * 1.12, 0), lean)
	end
end

-- a crown of crooked horns
for _, s in { -1, 1 } do
	local a = CFrame.Angles(0.5, 0, -s * 0.75)
	add("head", "ZH", Vector3.new(2.6, 11, 2.6), Vector3.new(s * 8.6, 52, -26), a)
	local b = CFrame.Angles(0.1, 0, -s * 0.1)
	add("head", "ZH", Vector3.new(2, 9, 2), Vector3.new(s * 12.6, 59.5, -22.8), b)
	add("head", "ZG", Vector3.new(1.3, 3.4, 1.3), Vector3.new(s * 13, 65.4, -22.2), b)
	add("head", "ZH", Vector3.new(1.8, 7, 1.8), Vector3.new(s * 4.4, 52, -34), CFrame.Angles(-0.35, 0, -s * 0.3))
	-- angry brows over the eyes
	add("head", "A4", Vector3.new(2.2, 2.4, 9), Vector3.new(s * 6.9, 47.6, -33.2), CFrame.Angles(-0.32, 0, 0))
end
-- glowing scars on its sides
local wide = 0
for _, b in base.Boxes do
	if b[1] == "body" and math.abs(b[4].Z) < 8 then
		wide = math.max(wide, math.abs(b[4].X) + math.max(math.abs(b[5].X) * b[3].X, math.abs(b[6].X) * b[3].Y, math.abs(b[7].X) * b[3].Z) / 2)
	end
end
for _, s in { -1, 1 } do
	for k = 0, 2 do
		add("body", "ZP", Vector3.new(0.7, 8 - k, 1.3), Vector3.new(s * (wide + 0.05), 29.5, -5 + k * 4.2), CFrame.Angles(0.5, 0, 0))
	end
end

return rig
