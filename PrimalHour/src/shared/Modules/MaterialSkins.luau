-- MaterialSkins: installs the custom textures from Config.Materials as MaterialVariants.
--  * Normal entries become the default look of their base material (parts AND terrain).
--  * Entries with Override = false (e.g. Road, Roof) are only put on parts whose Name is listed
--    in `Parts`, so the same base material elsewhere (tar-pit terrain, rusty barrels) is untouched.
-- Apply() is safe to call any number of times (edit-time build, server start, client start).
-- TintParts(root) assigns the part-specific variants and lightens part colors so the texture art
-- shows through; the original color is kept in a "BaseColor" attribute so re-running never compounds.

local MaterialService = game:GetService("MaterialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Materials = require(ReplicatedStorage.Shared.Config.Materials)
local WorldShape = require(ReplicatedStorage.Shared.Modules.WorldShape)

local MaterialSkins = {}

local WHITE = Color3.new(1, 1, 1)
local PREFIX = "PH_"

local function asset(id: string?): string
	return if id and id ~= "" then "rbxassetid://" .. id else ""
end

local function baseOf(key: string, def): Enum.Material?
	local ok, m = pcall(function()
		return (Enum.Material :: any)[def.Base or key]
	end)
	return if ok then m else nil
end

-- part name -> { key, def } for the part-specific variants
local byPartName: { [string]: { Key: string, Def: any, Base: Enum.Material } } = {}
for key, def in Materials do
	if def.Override == false and def.Parts then
		local base = baseOf(key, def)
		if base then
			for _, name in def.Parts do
				byPartName[name] = { Key = key, Def = def, Base = base }
			end
		end
	end
end

function MaterialSkins.Apply()
	for key, def in Materials do
		local base = baseOf(key, def)
		if not base then
			continue
		end
		local variantName = PREFIX .. key
		local v = MaterialService:FindFirstChild(variantName) :: MaterialVariant?
		if not v then
			local nv = Instance.new("MaterialVariant")
			nv.Name = variantName
			nv.BaseMaterial = base
			nv.Parent = MaterialService
			v = nv
		end
		assert(v)
		v.BaseMaterial = base
		v.ColorMap = asset(def.Color)
		v.NormalMap = asset(def.Normal)
		v.RoughnessMap = asset(def.RoughnessMap)
		v.MetalnessMap = asset(def.MetalnessMap)
		v.StudsPerTile = def.StudsPerTile or 10
		-- Organic breaks up visible tiling on big natural surfaces (terrain); Regular keeps
		-- man-made patterns (panels, bricks, planks) lined up.
		v.MaterialPattern = if def.Pattern == "Organic" then Enum.MaterialPattern.Organic else Enum.MaterialPattern.Regular
		if def.Override ~= false then
			MaterialService:SetBaseMaterialOverride(base, variantName)
		end
	end

	-- terrain: lighten the material tint the same way as parts
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if terrain then
		for key, def in Materials do
			local base = baseOf(key, def)
			local color = base and WorldShape.MaterialColors[base]
			if color and def.Override ~= false then
				pcall(function()
					terrain:SetMaterialColor(base, color:Lerp(WHITE, def.Tint or 0.5))
				end)
			end
		end
	end
end

-- Which config entry skins this part (part-specific variant first, then the material default).
local function defFor(part: BasePart)
	local special = byPartName[part.Name]
	if special and part.Material == special.Base then
		return special.Def, special.Key
	end
	local def = Materials[part.Material.Name]
	if def and def.Override ~= false and (def.Base == nil or def.Base == part.Material.Name) then
		return def, part.Material.Name
	end
	return nil, nil
end

function MaterialSkins.TintPart(part: BasePart)
	local def, key = defFor(part)
	if not def then
		return
	end
	if def.Override == false then
		part.MaterialVariant = PREFIX .. key
	end
	local baseColor = part:GetAttribute("BaseColor")
	if typeof(baseColor) ~= "Color3" then
		baseColor = part.Color
		part:SetAttribute("BaseColor", baseColor)
	end
	part.Color = (baseColor :: Color3):Lerp(WHITE, def.Tint or 0.5)
end

function MaterialSkins.TintParts(root: Instance)
	local n = 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and defFor(d) then
			MaterialSkins.TintPart(d)
			n += 1
		end
	end
	return n
end

return MaterialSkins
