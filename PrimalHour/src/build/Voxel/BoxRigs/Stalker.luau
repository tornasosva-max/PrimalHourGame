-- Stalker box rig (v175): the thing in the dark of a survival run. Our own design: a thin shadow that walks
-- upright on dino legs, with long clawed arms, a bone-white skull for a face, burning eyes and a crown of
-- branching horns with glowing tips. About twice as tall as a player (v171 was a giant).
-- Written by hand; turned into ReplicatedStorage.DinoModels.Stalker by Voxel/BoxDino.
-- Ground at y = 0, front = -Z.

local rig = {
	Scale = 3,
	Colors = {
		A1 = "211d31", A2 = "2f2948", A3 = "171422", A4 = "0f0d18", BE = "e6dcc4", BL = "c4b797", CL = "d8d2ea", TE = "fff3dc",
		EY = "ff2b36", MO = "2a0610", ZH = "4a4058", ZG = "ff3340", ZP = "8a4cff",
	},
	Glow = { EY = true, ZG = true, ZP = true },
	Bones = {
		{ "root", nil, Vector3.new(0, 0, 0) },
		{ "body", "root", Vector3.new(0, 5.2, 0) },
		{ "neck", "body", Vector3.new(0, 8.9, -0.4) },
		{ "head", "neck", Vector3.new(0, 9.9, -0.9) },
		{ "jaw", "head", Vector3.new(0, 9.55, -1.1) },
		{ "tail1", "body", Vector3.new(0, 5.3, 0.7) },
		{ "tail2", "tail1", Vector3.new(0, 4.9, 2.5) },
		{ "tail3", "tail2", Vector3.new(0, 4.3, 4.1) },
		{ "arm.L", "body", Vector3.new(-1.6, 8.4, -0.1) },
		{ "arm.R", "body", Vector3.new(1.6, 8.4, -0.1) },
		{ "leg.L", "root", Vector3.new(-0.9, 5, 0.1) },
		{ "leg.R", "root", Vector3.new(0.9, 5, 0.1) },
	},
	Boxes = {},
}

local V = Vector3.new
local function add(bone: string, key: string, size: Vector3, pos: Vector3, rx: number?, ry: number?, rz: number?)
	local r = CFrame.Angles(rx or 0, ry or 0, rz or 0)
	table.insert(rig.Boxes, { bone, key, size, pos, r.XVector, r.YVector, r.ZVector })
end

-- body: narrow hips, a thin waist, a wide chest with glowing ribs
add("body", "A1", V(2.2, 1.3, 1.5), V(0, 5.4, 0.05))
add("body", "A3", V(1.4, 1.6, 1.1), V(0, 6.5, 0))
add("body", "A1", V(2.7, 2.1, 1.7), V(0, 7.7, -0.15), -0.12)
add("body", "A2", V(3.4, 0.8, 1.9), V(0, 8.55, -0.1), -0.12)
for k = 0, 2 do
	add("body", "ZP", V(1.9 - k * 0.3, 0.2, 0.12), V(0, 8 - k * 0.5, -1.05 + k * 0.05), -0.12)
end
for k = 0, 3 do -- crooked spikes down its back
	add("body", "ZH", V(0.35, 1.3 - k * 0.18, 0.4), V(if k % 2 == 0 then 0.18 else -0.18, 8.9 - k * 0.95, 1 - k * 0.06), 0.9, 0, if k % 2 == 0 then -0.15 else 0.15)
end

for _, s in { -1, 1 } do
	local arm, leg = if s < 0 then "arm.L" else "arm.R", if s < 0 then "leg.L" else "leg.R"
	-- arms that reach almost to its knees
	add(arm, "A1", V(0.75, 2.6, 0.75), V(s * 1.85, 7.3, -0.15), 0.1, 0, s * 0.1)
	add(arm, "A3", V(0.6, 2.6, 0.6), V(s * 2, 5.05, -0.65), 0.32)
	add(arm, "A2", V(0.75, 0.7, 0.75), V(s * 2, 3.7, -1.1), 0.32)
	for k = -1, 1 do
		add(arm, "CL", V(0.18, 1.15, 0.2), V(s * 2 + k * 0.26, 2.95, -1.35), 0.32, 0, k * 0.12)
	end
	-- legs like a raptor's
	add(leg, "A1", V(1, 2.5, 1.25), V(s * 0.9, 4.1, -0.15), 0.35)
	add(leg, "A3", V(0.65, 2.3, 0.7), V(s * 0.9, 2.45, 0.15), -0.55)
	add(leg, "A1", V(0.55, 1.7, 0.55), V(s * 0.9, 1, 0.45), 0.3)
	add(leg, "A2", V(1, 0.42, 1.7), V(s * 0.9, 0.21, -0.1))
	for k = -1, 1 do
		add(leg, "CL", V(0.2, 0.28, 0.7), V(s * 0.9 + k * 0.32, 0.16, -1.15))
	end
	-- the crown: a bent main branch and three points, the tips glow
	add("head", "ZH", V(0.34, 1.3, 0.34), V(s * 0.75, 11, -0.85), 0.15, 0, -s * 0.6)
	add("head", "ZH", V(0.3, 1.5, 0.3), V(s * 1.35, 12, -0.8), 0, 0, -s * 0.25)
	add("head", "ZH", V(0.24, 1, 0.24), V(s * 1.85, 11.75, -1.05), -0.35, 0, -s * 0.95)
	add("head", "ZH", V(0.24, 1, 0.24), V(s * 0.95, 11.85, -1.2), -0.75, 0, s * 0.15)
	add("head", "ZG", V(0.2, 0.5, 0.2), V(s * 1.55, 12.9, -0.8), 0, 0, -s * 0.25)
	add("head", "ZG", V(0.17, 0.4, 0.17), V(s * 2.3, 12.08, -1.22), -0.35, 0, -s * 0.95)
	add("head", "ZG", V(0.17, 0.4, 0.17), V(s * 0.88, 12.28, -1.62), -0.75, 0, s * 0.15)
	-- eyes in dark holes
	add("head", "A4", V(0.3, 0.55, 0.6), V(s * 0.7, 10.2, -1.6))
	add("head", "EY", V(0.32, 0.32, 0.36), V(s * 0.72, 10.2, -1.66))
end

-- neck and the bone face
add("neck", "A3", V(0.95, 1.7, 0.95), V(0, 9.35, -0.6), -0.45)
add("neck", "A2", V(1.5, 0.7, 1.2), V(0, 9, -0.35), -0.45)
add("head", "BE", V(1.45, 1.15, 1.5), V(0, 10.15, -1.2))
add("head", "BL", V(1.6, 0.3, 0.9), V(0, 10.65, -1.35), 0.12)
add("head", "BE", V(0.95, 0.75, 1.6), V(0, 9.95, -2.5), 0.08)
add("head", "A4", V(0.6, 0.22, 0.2), V(0, 10.12, -3.25))
add("head", "TE", V(0.85, 0.24, 1.3), V(0, 9.5, -2.55), 0.08)
add("jaw", "BL", V(0.8, 0.3, 2), V(0, 9.2, -2.15), -0.06)
add("jaw", "TE", V(0.7, 0.2, 1.2), V(0, 9.4, -2.45), -0.06)

-- a thin tail
add("tail1", "A1", V(0.7, 0.7, 2.1), V(0, 5.1, 1.6), 0.2)
add("tail2", "A3", V(0.5, 0.5, 1.9), V(0, 4.6, 3.3), 0.35)
add("tail3", "A3", V(0.32, 0.32, 1.7), V(0, 4, 4.8), 0.4)
add("tail3", "ZG", V(0.2, 0.2, 0.5), V(0, 3.6, 5.8), 0.4)

return rig