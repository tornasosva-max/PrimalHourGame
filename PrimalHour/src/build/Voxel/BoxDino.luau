-- BoxDino (edit time, v125): turns a box-rig creature made with the LihFolk stud-voxel skill into a
-- rigged template at ReplicatedStorage.DinoModels.<Species>, which DinoBuilder.Build clones.
--   require(game.ServerStorage.Build.Voxel.BoxDino).Rig("AshbornCarnotaurus")
-- Source: tools/creatures/<name>/<name>_box.py -> run.ps1 -> out/<Name>/<Name>Data.luau, copied to
-- Voxel/BoxRigs/<Species>.luau (positions in studs, ground at y = 0, front = -Z, left = -X).
-- Same contract as DinoRig: invisible Root (PrimaryPart) + Pelvis (Motor6D "Pelvis"); an invisible carrier
-- part per skill bone (Body, NeckPart, Skull, Jaw, Tail1..3, LegL/LegR, ArmL/ArmR) on Motor6Ds named for
-- the procedural animator; one studded Part per box welded to its carrier, with a Zone for weak points,
-- grouped in one sub-Model per zone (Skin_<Zone>); model attributes Species / Size / Form / HipHeight /
-- Blocky / BoxRig / Outline (DinoClient draws the black cartoon outline).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Dinos = require(ReplicatedStorage.Shared.Config.Dinos)

local BoxDino = {}

-- skill bone -> game piece (carrier part), its parent piece, motor name (nil = welded) and hit zone
local MAP = {
	body = { Piece = "Body", Parent = "Pelvis", Zone = "Body" },
	neck = { Piece = "NeckPart", Parent = "Pelvis", Motor = "Neck", Zone = "Body" },
	head = { Piece = "Skull", Parent = "NeckPart", Motor = "Head", Zone = "Head" },
	jaw = { Piece = "Jaw", Parent = "Skull", Motor = "Jaw", Zone = "Head" },
	tail1 = { Piece = "Tail1", Parent = "Pelvis", Motor = "Tail1", Zone = "Tail" },
	tail2 = { Piece = "Tail2", Parent = "Tail1", Motor = "Tail2", Zone = "Tail" },
	tail3 = { Piece = "Tail3", Parent = "Tail2", Motor = "Tail3", Zone = "Tail" },
	["leg.L"] = { Piece = "LegL", Parent = "Pelvis", Motor = "LegL", Zone = "Body" },
	["leg.R"] = { Piece = "LegR", Parent = "Pelvis", Motor = "LegR", Zone = "Body" },
	["arm.L"] = { Piece = "ArmL", Parent = "Pelvis", Motor = "ArmL", Zone = "Body" },
	["arm.R"] = { Piece = "ArmR", Parent = "Pelvis", Motor = "ArmR", Zone = "Body" },
}
-- colour keys that change the zone: lava belly = Belly weak point, horns = Crest
local KEY_ZONE = { BE = "Belly", BL = "Belly", HO = "Crest", HT = "Crest" }
local NO_STUD = { EY = true, IR = true, WH = true, SH = true, PU = true, TE = true, CL = true, MO = true }
local STUD_FACES = { "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface", "RightSurface" }
-- later boxes grow a hair (like the skill's Blender preview) so boxes that repaint a slice of an earlier one
-- (lava stripes, belly plates) win the shared faces instead of z-fighting
local GROW0, GROW_STEP = 0.004, 0.0016

local function invisible(name: string, cf: CFrame, size: Vector3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Transparency = 1
	p.Size = size
	p.CFrame = cf
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Parent = parent
	return p
end

local function motor(name: string, p0: BasePart, p1: BasePart, at: CFrame): Motor6D
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = p0
	m.Part1 = p1
	m.C0 = p0.CFrame:Inverse() * at
	m.C1 = p1.CFrame:Inverse() * at
	m.Parent = p0
	return m
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
end

function BoxDino.Rig(species: string): { [string]: any }
	local data = require(script.Parent.BoxRigs:FindFirstChild(species))
	local def = Dinos.List[species]
	assert(def, "Unknown species " .. species)
	local folder = ReplicatedStorage:FindFirstChild("DinoModels") or Instance.new("Folder")
	folder.Name = "DinoModels"
	folder.Parent = ReplicatedStorage

	local heads: { [string]: Vector3 } = {}
	for _, b in data.Bones do
		heads[b[1]] = b[3]
	end
	-- root space: origin at the body bone (body centre), ground at y = -HipHeight
	local origin = heads.body or Vector3.zero
	local hip = origin.Y

	local s = def.Size
	local model = Instance.new("Model")
	model.Name = species
	local root = invisible("Root", CFrame.new(), Vector3.new(s * 0.5, s * 0.5, s), model)
	model.PrimaryPart = root
	local pelvis = invisible("Pelvis", CFrame.new(), Vector3.one * 0.4, model)
	local pm = Instance.new("Motor6D")
	pm.Name = "Pelvis"
	pm.Part0 = root
	pm.Part1 = pelvis
	pm.Parent = root

	-- carriers first, then joints. v126: each carrier is the (world-aligned) bounding box of its bone's boxes,
	-- like the old one-part pieces, so code that uses a piece's size works: fire breath starts at the front
	-- face of "Skull" (the snout), not at the neck pivot
	local lo: { [string]: Vector3 } = {}
	local hi: { [string]: Vector3 } = {}
	for _, bx in data.Boxes do
		local bone = if MAP[bx[1]] then bx[1] else "body"
		local cf = CFrame.fromMatrix(bx[4] - origin, bx[5], bx[6], bx[7])
		local half = bx[3] / 2
		for _, c in { Vector3.new(1, 1, 1), Vector3.new(1, 1, -1), Vector3.new(1, -1, 1), Vector3.new(1, -1, -1),
			Vector3.new(-1, 1, 1), Vector3.new(-1, 1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, -1, -1) } do
			local w = cf * (half * c)
			lo[bone] = if lo[bone] then lo[bone]:Min(w) else w
			hi[bone] = if hi[bone] then hi[bone]:Max(w) else w
		end
	end
	local pieces: { [string]: BasePart } = { Pelvis = pelvis }
	local pivots: { [string]: Vector3 } = {}
	for bone, m in MAP do
		local h = heads[bone]
		if h then
			pivots[m.Piece] = h - origin
			local a, b = lo[bone], hi[bone]
			if a and b then
				pieces[m.Piece] = invisible(m.Piece, CFrame.new((a + b) / 2), (b - a):Max(Vector3.one * 0.4), model)
			else
				pieces[m.Piece] = invisible(m.Piece, CFrame.new(h - origin), Vector3.one * 0.4, model)
			end
		end
	end
	for bone, m in MAP do
		local p1 = pieces[m.Piece]
		local p0 = pieces[m.Parent]
		if p1 and p0 and heads[bone] then
			if m.Motor then
				motor(m.Motor, p0, p1, CFrame.new(pivots[m.Piece]))
			else
				weld(p0, p1)
			end
		end
	end

	-- v126: boxes sit in one sub-Model per hit zone ("Skin_Head", "Skin_Belly"...), so one Highlight can mark a
	-- whole weak point (Eagle Eye) instead of one per box (Roblox draws at most 31 Highlights at once).
	-- DamageService walks up to the Damageable model, so hits are unaffected.
	local skins: { [string]: Model } = {}
	local function skin(zone: string): Model
		local g = skins[zone]
		if not g then
			g = Instance.new("Model")
			g.Name = "Skin_" .. zone
			g:SetAttribute("Zone", zone)
			g.Parent = model
			skins[zone] = g
		end
		return g
	end

	local report = { boxes = 0, unmapped = {} }
	local glow = data.Glow or {}
	for i, bx in data.Boxes do
		local bone, k, size, pos, xv, yv, zv = bx[1], bx[2], bx[3], bx[4], bx[5], bx[6], bx[7]
		local m = MAP[bone] or MAP.body
		if not MAP[bone] then
			report.unmapped[bone] = true
		end
		local carrier = pieces[m.Piece] or pieces.Body
		local shape = bx[8]
		local p = Instance.new(if shape == "Wedge" then "WedgePart" else "Part") :: BasePart
		if shape == "Cyl" then
			(p :: Part).Shape = Enum.PartType.Cylinder
		end
		p.Name = k
		local g = GROW0 + GROW_STEP * i
		p.Size = size + Vector3.new(g, g, g)
		p.CFrame = CFrame.fromMatrix(pos - origin, xv, yv, zv)
		p.Color = Color3.fromHex(data.Colors[k])
		if glow[k] then
			p.Material = Enum.Material.Neon
		elseif NO_STUD[k] then
			p.Material = Enum.Material.SmoothPlastic
		else
			p.Material = Enum.Material.Plastic
			for _, f in STUD_FACES do
				(p :: any)[f] = Enum.SurfaceType.Studs
			end
		end
		p.Anchored = false
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = not glow[k] -- weapons raycast against the boxes (weak-point zones)
		p.Massless = true
		p.CastShadow = size.Magnitude > 1
		local zone = KEY_ZONE[k] or m.Zone
		p:SetAttribute("Zone", zone)
		p.Parent = skin(zone)
		weld(carrier, p)
		report.boxes += 1
	end

	model:SetAttribute("Species", species)
	model:SetAttribute("Size", s)
	model:SetAttribute("Form", def.Form)
	model:SetAttribute("HipHeight", hip)
	model:SetAttribute("Blocky", true)
	model:SetAttribute("BoxRig", true)
	model:SetAttribute("Outline", true) -- v126: DinoClient draws a black cartoon outline round it
	local old = folder:FindFirstChild(species)
	if old then
		old:Destroy()
	end
	model.Parent = folder
	report.hip = hip
	return report
end

return BoxDino
