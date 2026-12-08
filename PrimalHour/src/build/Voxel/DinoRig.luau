-- DinoRig (edit time): turns an uploaded Blender dino (one MeshPart per piece) into a rigged
-- template at ReplicatedStorage.DinoModels.<Species>, which DinoBuilder.Build clones.
--   require(game.ServerStorage.Build.Voxel.DinoRig).Rig("Parasaurolophus", importedModel)
-- Rig data (pivots, parents, zones, centres) lives in Voxel/Rigs/<Species>.luau.
-- The template matches what DinoBuilder used to build: invisible Root (PrimaryPart) + Pelvis
-- (Motor6D "Pelvis"), visual parts on Motor6Ds named Neck, Head, Jaw, Tail1..3, LegL/LegR,
-- ArmL/ArmR ..., parts carry Zone attributes, model carries Species/Size/Form/HipHeight.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DinoRig = {}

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

function DinoRig.Rig(species: string, imported: Instance): { [string]: any }
	local spec = require(script.Parent.Rigs:FindFirstChild(species))
	local folder = ReplicatedStorage:FindFirstChild("DinoModels") or Instance.new("Folder")
	folder.Name = "DinoModels"
	folder.Parent = ReplicatedStorage

	local model = Instance.new("Model")
	model.Name = species
	local s = spec.Size
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Transparency = 1
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.Size = Vector3.new(s * 0.5, s * 0.5, s)
	root.CFrame = CFrame.new()
	root.Parent = model
	model.PrimaryPart = root
	local pelvis = Instance.new("Part")
	pelvis.Name = "Pelvis"
	pelvis.Transparency = 1
	pelvis.Size = Vector3.one * 0.4
	pelvis.CanCollide = false
	pelvis.CanQuery = false
	pelvis.CanTouch = false
	pelvis.Massless = true
	pelvis.CFrame = CFrame.new()
	pelvis.Parent = model
	local pm = Instance.new("Motor6D")
	pm.Name = "Pelvis"
	pm.Part0 = root
	pm.Part1 = pelvis
	pm.Parent = root

	local report = { pieces = 0, missing = {}, sizeMismatch = {} }
	local parts: { [string]: BasePart } = { Pelvis = pelvis }
	local found = {}
	for _, d in imported:GetDescendants() do
		if d:IsA("MeshPart") then
			local key = string.match(d.Name, "^" .. species .. "_(.+)$")
			if key then
				found[key] = d
			end
		end
	end
	for key, info in spec.Pieces do
		local mp = found[key]
		if not mp then
			table.insert(report.missing, key)
			continue
		end
		if (mp.Size - info.Size).Magnitude > 0.05 then
			table.insert(report.sizeMismatch, `{key}: {mp.Size} vs {info.Size}`)
		end
		mp.Name = key
		mp.Anchored = false
		mp.CanCollide = false
		mp.CanTouch = false
		mp.CanQuery = true -- weapons raycast against the pieces (weak-point zones)
		mp.Massless = true
		mp.Color = Color3.new(1, 1, 1) -- vertex colours are multiplied by this
		mp.Material = Enum.Material.Plastic
		mp.CFrame = CFrame.new(info.Centre) -- authoring axes, root space
		mp:SetAttribute("Zone", info.Zone)
		pcall(function()
			mp.CollisionFidelity = Enum.CollisionFidelity.Box -- cheap, predictable hit boxes
		end)
		mp.Parent = model
		parts[key] = mp
		report.pieces += 1
	end
	-- joints after every part exists (parents may come later in the table)
	for key, info in spec.Pieces do
		local p1 = parts[key]
		local p0 = parts[info.Parent]
		if p1 and p0 then
			if info.Motor then
				motor(info.Motor, p0, p1, CFrame.new(info.Pivot))
			else
				weld(p0, p1)
			end
		end
	end
	model:SetAttribute("Species", species)
	model:SetAttribute("Size", spec.Size)
	model:SetAttribute("Form", spec.Form)
	model:SetAttribute("HipHeight", spec.HipHeight)
	model:SetAttribute("Blocky", true)
	local old = folder:FindFirstChild(species)
	if old then
		old:Destroy()
	end
	model.Parent = folder
	imported:Destroy()
	return report
end

return DinoRig
