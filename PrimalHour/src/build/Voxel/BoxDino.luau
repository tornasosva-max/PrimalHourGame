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

-- skill bone -> game piece (carrier part), motor name (nil = welded) and hit zone. The parent piece is the piece
-- of the bone's parent in the data (body / root -> Pelvis, like the procedural build), so a croc's head hangs
-- straight off the Pelvis on a "Head" motor and a dino with a neck gets Pelvis -> NeckPart -> Skull.
-- v126: quad legs (LegFL/FR/BL/BR) and flyer wings (WingL/WingR) for the whole roster (tools/creatures/roster).
local MAP = {
	body = { Piece = "Body", Zone = "Body" },
	neck = { Piece = "NeckPart", Motor = "Neck", Zone = "Body" },
	head = { Piece = "Skull", Motor = "Head", Zone = "Head" },
	jaw = { Piece = "Jaw", Motor = "Jaw", Zone = "Head" },
	tail1 = { Piece = "Tail1", Motor = "Tail1", Zone = "Tail" },
	tail2 = { Piece = "Tail2", Motor = "Tail2", Zone = "Tail" },
	tail3 = { Piece = "Tail3", Motor = "Tail3", Zone = "Tail" },
	["leg.L"] = { Piece = "LegL", Motor = "LegL", Zone = "Body" },
	["leg.R"] = { Piece = "LegR", Motor = "LegR", Zone = "Body" },
	["arm.L"] = { Piece = "ArmL", Motor = "ArmL", Zone = "Body" },
	["arm.R"] = { Piece = "ArmR", Motor = "ArmR", Zone = "Body" },
	["leg.FL"] = { Piece = "LegFL", Motor = "LegFL", Zone = "Body" },
	["leg.FR"] = { Piece = "LegFR", Motor = "LegFR", Zone = "Body" },
	["leg.BL"] = { Piece = "LegBL", Motor = "LegBL", Zone = "Body" },
	["leg.BR"] = { Piece = "LegBR", Motor = "LegBR", Zone = "Body" },
	["wing.L"] = { Piece = "WingLPart", Motor = "WingL", Zone = "Body" },
	["wing.R"] = { Piece = "WingRPart", Motor = "WingR", Zone = "Body" },
	key = { Piece = "WindKey", Motor = "WindKey", Zone = "Body" }, -- v131 Wind-Up Tyrant's key (BossFx spins it)
}
-- colour keys that change the zone: light belly = Belly weak point; horns, crests, frills, domes, sails = Crest
local KEY_ZONE = { BE = "Belly", BL = "Belly", HO = "Crest", HT = "Crest", CR = "Crest", CS = "Crest" }
local NO_STUD = { EY = true, IR = true, WH = true, SH = true, PU = true, TE = true, CL = true, MO = true }
-- part names other code looks for (ElderFx / cave eye glow find "Eye")
local KEY_NAME = { IR = "Eye", GE = "Eye" }
-- glow keys that also cast light, once per model: the lure (like the procedural GlowLure) and back crystals
-- (soft: a strong light tints every dino and the ground round it in daylight)
local KEY_LIGHT = { GU = { Range = 16, Brightness = 0.9 }, GC = { Range = 12, Brightness = 0.6 }, GX = { Range = 18, Brightness = 1.2 } }
local STUD_FACES = { "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface", "RightSurface" }
-- later boxes grow a hair (like the skill's Blender preview) so boxes that repaint a slice of an earlier one
-- (lava stripes, belly plates) win the shared faces instead of z-fighting. In metres (x the rig's Scale = studs
-- per metre), so a 1.5-stud-per-metre Compsognathus doesn't swell like a 60-stud-per-metre Hollow Titan.
local GROW0, GROW_STEP = 0.0003, 0.00008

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

-- person (v180) = its size: not a dino but somebody you talk to (scientists, trader). Goes to ReplicatedStorage.RunPeople,
-- stands on its pivot, smooth skin, nothing hits it
local SKIN = { BE = true, BL = true, BK = true }
function BoxDino.Rig(species: string, person: number?): { [string]: any }
	local data = require(script.Parent.BoxRigs:FindFirstChild(species))
	local def = if person then { Size = person, Form = "Person" } else Dinos.List[species]
	assert(def, "Unknown species " .. species)
	local place = if person then "RunPeople" else "DinoModels"
	local folder = ReplicatedStorage:FindFirstChild(place) or Instance.new("Folder")
	folder.Name = place
	folder.Parent = ReplicatedStorage

	local heads: { [string]: Vector3 } = {}
	local parentOf: { [string]: string? } = {}
	for _, b in data.Bones do
		heads[b[1]] = b[3]
		parentOf[b[1]] = b[2]
	end
	-- the piece a bone hangs from: its nearest mapped ancestor's piece; body (welded) and root count as the Pelvis
	local function parentPiece(bone: string): string
		local p = parentOf[bone]
		while p and not (MAP[p] and MAP[p].Motor) do
			if p == "body" or p == "root" then
				return "Pelvis"
			end
			p = parentOf[p]
		end
		return if p then MAP[p].Piece else "Pelvis"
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
		local p0 = pieces[if m.Motor then parentPiece(bone) else "Pelvis"]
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
	local grow = data.Scale or 15
	local lit: { [string]: boolean } = {}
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
		p.Name = KEY_NAME[k] or k
		local g = (GROW0 + GROW_STEP * i) * grow
		p.Size = size + Vector3.new(g, g, g)
		p.CFrame = CFrame.fromMatrix(pos - origin, xv, yv, zv)
		p.Color = Color3.fromHex(data.Colors[k])
		if glow[k] then
			p.Material = Enum.Material.Neon
		elseif NO_STUD[k] or person and SKIN[k] then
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
		p.CanQuery = not glow[k] and not person -- weapons raycast against the boxes (weak-point zones)
		p.Massless = true
		p.CastShadow = size.Magnitude > 1
		local zone = KEY_ZONE[k] or m.Zone
		p:SetAttribute("Zone", zone)
		p.Parent = skin(zone)
		weld(carrier, p)
		local li = KEY_LIGHT[k]
		if li and not lit[k] then
			lit[k] = true
			local l = Instance.new("PointLight")
			l.Color = p.Color
			-- v178: the Stalker's pack comes in groups: small eye lamps, or six of them paint the whole place red
			local pack = species:sub(1, 4) == "Husk" or person ~= nil
			l.Range = if pack then 7 else li.Range
			l.Brightness = if pack then 0.45 else li.Brightness
			l.Shadows = false
			l.Parent = p
		end
		report.boxes += 1
	end

	if person then
		root.PivotOffset = CFrame.new(0, -hip, 0)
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

-- every species with a box rig in BoxRigs (v126: the whole roster)
function BoxDino.RigAll(): { [string]: number }
	local out = {}
	for _, m in script.Parent.BoxRigs:GetChildren() do
		if m:IsA("ModuleScript") and Dinos.List[m.Name] then
			out[m.Name] = BoxDino.Rig(m.Name).boxes
		end
	end
	return out
end

return BoxDino
