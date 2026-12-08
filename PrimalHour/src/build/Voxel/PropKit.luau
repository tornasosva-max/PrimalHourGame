-- PropKit: Blender prop kits (one MeshPart per prop, vertex-coloured, with real studs).
-- Pipeline: tools/blender/*_kit.py -> exports/<kit>.glb -> Open Cloud upload -> insert ->
-- PropKit.Install(kitName, importedModel) moves the MeshParts to ServerStorage.PropKits.<kitName>.
-- Manifests (bounding-box centres) live in Voxel/Kits/<KitName>.luau.

local ServerStorage = game:GetService("ServerStorage")

local PropKit = {}

-- tiny decorations: no collision/touch/query/shadow (cheap on phones)
local DECO = { Flowers = true, Grass = true, Fern = true, Mushrooms = true, Vines = true }
-- props you can bump into get a simple box collision
local SOLID = { Rock = true, Log = true, Stump = true, Bones = true, Nest = true }

local function category(name: string): string
	-- "FW_Tree_A" -> "Tree", "FW_GiantTree_Crown2" -> "GiantTree"
	local parts = string.split(name, "_")
	return parts[2] or name
end

function PropKit.Folder(kitName: string): Folder
	local root = ServerStorage:FindFirstChild("PropKits") or Instance.new("Folder")
	root.Name = "PropKits"
	root.Parent = ServerStorage
	local f = root:FindFirstChild(kitName) or Instance.new("Folder")
	f.Name = kitName
	f.Parent = root
	return f :: Folder
end

function PropKit.Install(kitName: string, imported: Instance): { [string]: any }
	local manifest = require(script.Parent.Kits:FindFirstChild(kitName))
	local folder = PropKit.Folder(kitName)
	local report = { installed = 0, missing = {}, sizeMismatch = {} }
	for _, d in imported:GetDescendants() do
		if d:IsA("MeshPart") then
			local info = manifest.Props[d.Name]
			if not info then
				table.insert(report.missing, d.Name)
				continue
			end
			if (d.Size - info.Size).Magnitude > 0.05 then
				table.insert(report.sizeMismatch, `{d.Name}: {d.Size} vs {info.Size}`)
			end
			local old = folder:FindFirstChild(d.Name)
			if old then
				old:Destroy()
			end
			d.Anchored = true
			d.Color = Color3.new(1, 1, 1) -- vertex colours are multiplied by this
			d.Material = Enum.Material.Plastic
			d.CFrame = CFrame.new(0, 0, 0) + info.Centre -- authoring axes, base origin at (0,0,0)
			d.PivotOffset = CFrame.new(-info.Centre)
			local cat = category(d.Name)
			if DECO[cat] or string.find(d.Name, "Vines") then
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = false
				d.CastShadow = false
			elseif SOLID[cat] then
				d.CanCollide = true
				d.CanTouch = false
				pcall(function()
					d.CollisionFidelity = Enum.CollisionFidelity.Box
				end)
			else
				-- trees, bushes, giant tree: visual only; trunks get invisible colliders when placed
				d.CanCollide = false
				d.CanTouch = false
			end
			d.Parent = folder
			report.installed += 1
		end
	end
	imported:Destroy()
	return report
end

-- Trunk colliders (width, height) for props that should block the player only at the trunk.
PropKit.Trunks = {
	FW_Tree_A = { 3, 10 },
	FW_Tree_B = { 3, 12 },
	FW_Tree_C = { 2, 6 },
	FW_Tree_Tall = { 3, 21 },
	FW_TreeFern_A = { 2, 11 },
	FW_TreeFern_B = { 2, 8 },
	FW_Cycad = { 3, 3 },
	FW_GiantTree_Trunk = { 9, 34 },
}

-- Clone a prop with its base origin at `cf`. tint (0..1) darkens slightly for variety.
function PropKit.Place(kitName: string, propName: string, cf: CFrame, parent: Instance, tint: number?): MeshPart?
	local folder = PropKit.Folder(kitName)
	local src = folder:FindFirstChild(propName) :: MeshPart?
	if not src then
		warn(`PropKit: no {propName} in {kitName}`)
		return nil
	end
	local p = src:Clone()
	p:PivotTo(cf)
	if tint then
		p.Color = Color3.new(tint, tint, tint)
	end
	p.Parent = parent
	local trunk = PropKit.Trunks[propName]
	if trunk then
		local c = Instance.new("Part")
		c.Name = "TrunkCollider"
		c.Anchored = true
		c.Transparency = 1
		c.CanTouch = false
		c.CanQuery = false
		c.CastShadow = false
		c.Size = Vector3.new(trunk[1], trunk[2], trunk[1])
		c.CFrame = cf * CFrame.new(0, trunk[2] / 2, 0)
		c.Parent = p
	end
	return p
end

return PropKit
