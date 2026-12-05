-- ArmorModels (v92): builds the chest-plate model for a Config.Loot.Armor entry.
-- Used by LootService (welded to the character) and the Inventory app (3D previews).
-- The model's PrimaryPart "Chest" is centred on the torso.

local Loot = require(script.Parent.Parent.Config.Loot)

local ArmorModels = {}

-- Materials swapped for the game's own painted textures (Config.Materials):
-- metal -> gun-metal, leather -> dino hide, slate -> dino scales (all near-white art, tinted by colour)
local VARIANT = {
	[Enum.Material.Metal] = "PH_GunMetal",
	[Enum.Material.Leather] = "PH_DinoHide",
	[Enum.Material.Slate] = "PH_DinoScales",
}

function ArmorModels.Build(id: string): Model?
	local def = Loot.Armor[id]
	if not def then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "ArmorPlate"
	local function part(name, size, cf, color, material, shape)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material
		if shape then
			p.Shape = shape
		end
		if VARIANT[material] then
			p.Material = Enum.Material.SmoothPlastic
			p.MaterialVariant = VARIANT[material]
		end
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end
	local main, trim, mat = def.Color, def.Trim, def.Material
	local dark = main:Lerp(Color3.new(0, 0, 0), 0.35)
	local boss = def.Tier == "Boss" or def.Tier == "Mythic"

	local root = part("Chest", Vector3.new(2.15, 1.5, 1.18), CFrame.new(0, 0.12, 0), main, mat)
	model.PrimaryPart = root
	-- chest rounded front + back plate
	part("Front", Vector3.new(1.85, 1.3, 0.14), CFrame.new(0, 0.2, -0.62), main:Lerp(Color3.new(1, 1, 1), 0.06), mat)
	part("Back", Vector3.new(2.0, 1.3, 0.12), CFrame.new(0, 0.2, 0.62), dark, mat)
	-- belt + buckle + pouches
	part("Belt", Vector3.new(2.22, 0.32, 1.26), CFrame.new(0, -0.66, 0), trim:Lerp(Color3.fromRGB(60, 40, 25), 0.55), Enum.Material.Leather)
	part("Buckle", Vector3.new(0.38, 0.3, 0.1), CFrame.new(0, -0.66, -0.67), trim, Enum.Material.Metal)
	for _, x in { -0.7, 0.7 } do
		part("Pouch", Vector3.new(0.42, 0.36, 0.22), CFrame.new(x, -0.64, -0.7), Color3.fromRGB(80, 62, 42), Enum.Material.Fabric)
	end
	-- centre ridge
	part("Ridge", Vector3.new(0.22, 1.25, 0.1), CFrame.new(0, 0.2, -0.72), trim, if boss then Enum.Material.Metal else mat)
	-- shoulder pads + straps
	for _, side in { -1, 1 } do
		local pad = part("Pauldron", Vector3.new(0.95, 0.38, 1.3), CFrame.new(side * 1.17, 0.86, 0) * CFrame.Angles(0, 0, math.rad(-18 * side)), main, mat)
		part("PauldronTrim", Vector3.new(0.97, 0.1, 1.33), pad.CFrame * CFrame.new(0, -0.18, 0), trim, Enum.Material.Metal)
		if def.Tier ~= "Basic" then
			part("PauldronLayer", Vector3.new(0.8, 0.28, 1.15), pad.CFrame * CFrame.new(side * 0.12, -0.28, 0) * CFrame.Angles(0, 0, math.rad(-10 * side)), dark, mat)
		end
		part("Strap", Vector3.new(0.22, 1.52, 1.25), CFrame.new(side * 0.62, 0.14, 0), Color3.fromRGB(70, 50, 34), Enum.Material.Leather)
		-- rivets
		for i = 0, 2 do
			part("Rivet", Vector3.new(0.1, 0.1, 0.1), CFrame.new(side * 0.62, 0.65 - i * 0.45, -0.66), trim:Lerp(Color3.new(1, 1, 1), 0.2), Enum.Material.Metal, Enum.PartType.Ball)
		end
	end
	if id == "HideVest" or id == "BonePlate" then
		-- stitched seams / rib bones
		for i = 0, 3 do
			local y = 0.6 - i * 0.28
			if id == "BonePlate" then
				part("Rib", Vector3.new(1.0, 0.11, 0.11), CFrame.new(0, y, -0.74) * CFrame.Angles(0, 0, math.rad(if i % 2 == 0 then 4 else -4)), Color3.fromRGB(235, 228, 205), Enum.Material.Limestone)
			else
				part("Stitch", Vector3.new(0.7, 0.05, 0.05), CFrame.new(-0.3, y, -0.71), trim, Enum.Material.Fabric)
			end
		end
	end
	if def.Tier ~= "Basic" then
		-- overlapping scale rows
		for row = 0, 2 do
			for col = -2, 2 do
				part("Scale", Vector3.new(0.34, 0.27, 0.08), CFrame.new(col * 0.36 + (row % 2) * 0.18 - 0.09, 0.55 - row * 0.3, -0.75) * CFrame.Angles(math.rad(-14), 0, 0), main:Lerp(trim, 0.22), mat)
			end
		end
	end
	if id == "ApexHarness" or id == "KingsMantle" then
		-- a row of teeth across the chest
		for i = -3, 3 do
			local t = part("Tooth", Vector3.new(0.12, 0.34, 0.12), CFrame.new(i * 0.22, 0.95, -0.7) * CFrame.Angles(math.rad(180), 0, 0), Color3.fromRGB(240, 235, 215), Enum.Material.Marble)
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.FileMesh
			mesh.MeshId = "rbxassetid://1033714"
			mesh.Scale = Vector3.new(0.12, 0.5, 0.12)
			mesh.Parent = t
		end
	end
	if boss then
		-- horns / spikes on the pauldrons and a glowing core gem
		for _, side in { -1, 1 } do
			for i = 0, (if id == "PrimalWarplate" then 2 else 1) do
				local spike = part("Spike", Vector3.new(0.2, 0.6, 0.2), CFrame.new(side * (1.08 + i * 0.22), 1.18, -0.3 + i * 0.35) * CFrame.Angles(0, 0, math.rad(-28 * side)), trim, Enum.Material.Marble)
				local mesh = Instance.new("SpecialMesh")
				mesh.MeshType = Enum.MeshType.FileMesh
				mesh.MeshId = "rbxassetid://1033714" -- cone
				mesh.Scale = Vector3.new(0.2, 0.75, 0.2)
				mesh.Parent = spike
			end
		end
		local gem = part("Gem", Vector3.new(0.4, 0.4, 0.4), CFrame.new(0, 0.38, -0.82) * CFrame.Angles(0, 0, math.rad(45)), trim, Enum.Material.Neon)
		part("GemRim", Vector3.new(0.56, 0.56, 0.08), CFrame.new(0, 0.38, -0.78) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(40, 36, 32), Enum.Material.Metal)
		local light = Instance.new("PointLight")
		light.Color = trim
		light.Range = 7
		light.Brightness = 0.9
		light.Parent = gem
		-- glowing trim lines down the sides
		for _, side in { -1, 1 } do
			part("Glow", Vector3.new(0.06, 1.1, 0.06), CFrame.new(side * 0.95, 0.15, -0.6), trim, Enum.Material.Neon)
		end
	end
	if id == "PrimalWarplate" then
		-- golden collar
		part("Collar", Vector3.new(1.6, 0.3, 1.3), CFrame.new(0, 0.98, 0), Color3.fromRGB(220, 170, 60), Enum.Material.Metal)
	end
	-- weld everything to the chest
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p ~= root then
			local w = Instance.new("WeldConstraint")
			w.Part0 = root
			w.Part1 = p
			w.Parent = p
		end
	end
	return model
end

return ArmorModels
