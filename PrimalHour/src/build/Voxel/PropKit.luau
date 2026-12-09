-- PropKit: Blender prop kits (one MeshPart per prop, vertex-coloured, with real studs).
-- Pipeline: tools/blender/*_kit.py -> exports/<kit>.glb -> Open Cloud upload -> insert ->
-- PropKit.Install(kitName, importedModel) moves the MeshParts to ServerStorage.PropKits.<kitName>.
-- Manifests (bounding-box centres) live in Voxel/Kits/<KitName>.luau.

local ServerStorage = game:GetService("ServerStorage")

local PropKit = {}

-- v124: the half turn that puts an imported Blender mesh's front back at -Z (see Place; DinoRig too)
PropKit.MeshTurn = CFrame.Angles(0, math.pi, 0)

-- tiny decorations: no collision/touch/query/shadow (cheap on phones)
local DECO = {
	Flowers = true, Grass = true, Fern = true, Mushrooms = true, Vines = true,
	-- Candy / Toy / Ice ground cover
	Sprinkles = true, Wrapped = true, Peppermints = true, Marshmallows = true,
	Bits = true, Puzzle = true, Track = true, Lumps = true, Drift = true,
	-- Shipwreck Bay
	Shells = true, Bottle = true, Agave = true,
}
-- props you can bump into get a simple box collision
local SOLID = {
	Rock = true, Log = true, Stump = true, Bones = true, Nest = true,
	-- Candy
	ChocoBar = true, ChocoRock = true, Cookie = true, CookieStand = true, Gumdrop = true, Cupcake = true,
	Donut = true, IceCream = true, Fence = true,
	-- Toy
	Blocks = true, Bricks = true, Top = true, Soldier = true, Car = true, Duck = true, Rings = true,
	Crayon = true, Dice = true, Domino = true, Robot = true, Teddy = true, Ball = true, Horse = true,
	-- Ice
	IceRock = true, Snowman = true, Sled = true, Spikes = true,
	-- Shipwreck Bay
	Barrels = true, Crates = true, Chest = true, Gold = true, Cannon = true, Balls = true, Anchor = true,
	Rowboat = true, Mast = true, Skull = true, Torch = true,
}
-- big landmark / hero pieces: real (convex-decomposed) collision, so you can walk through an arch,
-- under ribs and into the gingerbread house's doorway
local HERO = {
	GingerHouse = true, Cake = true, Titan = true, Geyser = true, CookieDig = true,
	Castle = true, Train = true, DominoArch = true, Rocket = true, JackBox = true, GiantBlocks = true,
	Crystal = true, Outpost = true, Mammoth = true, Tusks = true, Igloo = true,
	Hut = true, Sloop = true, Galleon = true, SkullRock = true, Lighthouse = true, Wreck = true,
}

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
			elseif HERO[cat] then
				d.CanCollide = true
				d.CanTouch = false
				pcall(function()
					d.CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition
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
	-- Candy Land
	CD_Lollipop_A = { 1.2, 10 },
	CD_Lollipop_B = { 1.2, 8 },
	CD_Lollipop_C = { 1, 6 },
	CD_Cotton_A = { 2, 9 },
	CD_Cotton_B = { 2, 11 },
	CD_Cotton_C = { 1.6, 6 },
	CD_Cane_A = { 1.6, 12 },
	CD_Cane_B = { 1.2, 7 },
	-- Toy Box
	TY_Tree_Ball = { 1.4, 6 },
	TY_Tree_BallS = { 1.4, 4 },
	TY_Tree_Cone = { 1.6, 5 },
	TY_Tree_ConeS = { 1.6, 4 },
	TY_Tree_Topiary = { 1.4, 11 },
	-- Ice Age (pines are dense to the ground: a fatter column)
	IC_Pine_A = { 3, 14 },
	IC_Pine_B = { 4, 18 },
	IC_Pine_C = { 2.4, 9 },
	IC_GiantPine = { 8, 34 },
	IC_DeadTree = { 1.8, 11 },
	IC_Birch_A = { 1.6, 12 },
	IC_Birch_B = { 1.6, 9 },
	-- Shipwreck Bay (palm trunks lean: a slim column at the base is enough to bump into)
	PK_Palm_A = { 1.4, 6 },
	PK_Palm_B = { 1.4, 7 },
	PK_Palm_S = { 1.2, 4 },
	PK_Flag = { 0.8, 12 },
}

-- Clone a prop with its base origin at `cf`. tint: a number (0..1, darkens evenly) or a Color3 (the
-- vertex colours are multiplied by it: shifts a tree's greens warmer / cooler). scale: a number or a
-- Vector3 (v123: big trees and the giant bridge gateways; the mesh scales about its base origin).
function PropKit.Place(kitName: string, propName: string, cf: CFrame, parent: Instance, tint: any?, scale: any?): MeshPart?
	local folder = PropKit.Folder(kitName)
	local src = folder:FindFirstChild(propName) :: MeshPart?
	if not src then
		warn(`PropKit: no {propName} in {kitName}`)
		return nil
	end
	local p = src:Clone()
	local sv = Vector3.one
	if typeof(scale) == "Vector3" then
		sv = scale
	elseif type(scale) == "number" and scale ~= 1 then
		sv = Vector3.one * scale
	end
	if sv ~= Vector3.one then
		p.Size = src.Size * sv
		p.PivotOffset = CFrame.new(src.PivotOffset.Position * sv)
	end
	p:PivotTo(cf)
	-- v124: every Blender mesh comes out of the importer turned half round about its own centre (its
	-- authored -Z front faces +Z), so turn it back in place; the pivot stays where it was
	p.CFrame = p.CFrame * PropKit.MeshTurn
	p.PivotOffset = PropKit.MeshTurn:Inverse() * p.PivotOffset
	if typeof(tint) == "Color3" then
		p.Color = tint
	elseif type(tint) == "number" then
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
		c.Size = Vector3.new(trunk[1] * sv.X, trunk[2] * sv.Y, trunk[1] * sv.Z)
		c.CFrame = cf * CFrame.new(0, c.Size.Y / 2, 0)
		c.Parent = p
	end
	return p
end

return PropKit
