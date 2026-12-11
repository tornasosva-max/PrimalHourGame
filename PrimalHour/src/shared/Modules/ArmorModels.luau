-- ArmorModels (v92): builds the chest-plate model for a Config.Loot.Armor entry.
-- Used by LootService (welded to the character) and the Inventory app (3D previews).
-- The model's PrimaryPart "Chest" is centred on the torso.
-- v128 blocky cartoon restyle: flat bright colours (crystal armour stays glass), square rivets, teeth and
-- horns built from wedges, and the model is tagged for the black cartoon outline (BlockKit.Ink).

local Loot = require(script.Parent.Parent.Config.Loot)
local BlockKit = require(script.Parent.BlockKit)

local ArmorModels = {}

local INK = Color3.fromRGB(28, 28, 36)
local BONE = Color3.fromRGB(242, 234, 210)
local LEATHER = Color3.fromRGB(110, 72, 46)

local function pop(c: Color3): Color3
	local h, s, v = c:ToHSV()
	return Color3.fromHSV(h, math.min(1, s * 1.1), math.min(1, v * 1.18 + 0.04))
end

function ArmorModels.Build(id: string): Model?
	local def = Loot.Armor[id]
	if not def then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "ArmorPlate"
	local crystal = def.Material == Enum.Material.Glass
	local function part(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, class: string?): BasePart
		local p = Instance.new(class or "Part") :: BasePart
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = if mat == Enum.Material.Neon or mat == Enum.Material.Glass then mat else Enum.Material.SmoothPlastic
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
	-- a tooth / horn: two wedges back to back, pointing +Y of cf
	local function spike(name: string, cf: CFrame, t: number, w: number, h: number, color: Color3, mat: Enum.Material?)
		part(name, Vector3.new(t, h, w / 2), cf * CFrame.new(0, h / 2, -w / 4), color, mat, "WedgePart")
		part(name, Vector3.new(t, h, w / 2), cf * CFrame.new(0, h / 2, w / 4) * CFrame.Angles(0, math.pi, 0), color, mat, "WedgePart")
	end
	local main, trim = pop(def.Color), pop(def.Trim)
	local mat = if crystal then Enum.Material.Glass else nil
	local dark = BlockKit.Shade(main, 0.72)
	local boss = def.Tier == "Boss" or def.Tier == "Mythic"

	local root = part("Chest", Vector3.new(2.15, 1.5, 1.18), CFrame.new(0, 0.12, 0), main, mat)
	model.PrimaryPart = root
	-- chest front + back plate
	part("Front", Vector3.new(1.85, 1.3, 0.14), CFrame.new(0, 0.2, -0.62), BlockKit.Shade(main, 1.12), mat)
	part("Back", Vector3.new(2.0, 1.3, 0.12), CFrame.new(0, 0.2, 0.62), dark, mat)
	-- belt + buckle + pouches
	part("Belt", Vector3.new(2.22, 0.32, 1.26), CFrame.new(0, -0.66, 0), LEATHER)
	part("Buckle", Vector3.new(0.4, 0.32, 0.1), CFrame.new(0, -0.66, -0.67), trim)
	part("BuckleHole", Vector3.new(0.2, 0.14, 0.04), CFrame.new(0, -0.66, -0.73), INK)
	for _, x in { -0.7, 0.7 } do
		part("Pouch", Vector3.new(0.42, 0.36, 0.22), CFrame.new(x, -0.64, -0.7), Color3.fromRGB(150, 108, 66))
		part("PouchFlap", Vector3.new(0.44, 0.1, 0.24), CFrame.new(x, -0.5, -0.71), BlockKit.Shade(Color3.fromRGB(150, 108, 66), 0.75))
	end
	-- centre ridge
	part("Ridge", Vector3.new(0.22, 1.25, 0.1), CFrame.new(0, 0.2, -0.72), trim, mat)
	-- shoulder pads + straps
	for _, side in { -1, 1 } do
		local pad = part("Pauldron", Vector3.new(0.95, 0.38, 1.3), CFrame.new(side * 1.17, 0.86, 0) * CFrame.Angles(0, 0, math.rad(-18 * side)), main, mat)
		pad.TopSurface = Enum.SurfaceType.Studs
		part("PauldronTrim", Vector3.new(0.97, 0.1, 1.33), pad.CFrame * CFrame.new(0, -0.18, 0), trim)
		if def.Tier ~= "Basic" then
			part("PauldronLayer", Vector3.new(0.8, 0.28, 1.15), pad.CFrame * CFrame.new(side * 0.12, -0.28, 0) * CFrame.Angles(0, 0, math.rad(-10 * side)), dark, mat)
		end
		part("Strap", Vector3.new(0.22, 1.52, 1.25), CFrame.new(side * 0.62, 0.14, 0), LEATHER)
		for i = 0, 2 do
			part("Rivet", Vector3.new(0.12, 0.12, 0.08), CFrame.new(side * 0.62, 0.65 - i * 0.45, -0.66), BlockKit.Shade(trim, 1.2))
		end
	end
	if id == "HideVest" or id == "BonePlate" then
		-- stitched seams / rib bones
		for i = 0, 3 do
			local y = 0.6 - i * 0.28
			if id == "BonePlate" then
				part("Rib", Vector3.new(1.0, 0.12, 0.12), CFrame.new(0, y, -0.74) * CFrame.Angles(0, 0, math.rad(if i % 2 == 0 then 4 else -4)), BONE)
				for _, x in { -0.52, 0.52 } do
					part("RibKnob", Vector3.new(0.16, 0.16, 0.14), CFrame.new(x, y, -0.74), BONE)
				end
			else
				for k = 0, 3 do
					part("Stitch", Vector3.new(0.12, 0.05, 0.05), CFrame.new(-0.55 + k * 0.18, y, -0.71), trim)
				end
			end
		end
	end
	if def.Tier ~= "Basic" then
		-- overlapping scale rows
		for row = 0, 2 do
			for col = -2, 2 do
				part("Scale", Vector3.new(0.34, 0.27, 0.08), CFrame.new(col * 0.36 + (row % 2) * 0.18 - 0.09, 0.55 - row * 0.3, -0.75) * CFrame.Angles(math.rad(-14), 0, 0), main:Lerp(trim, 0.25 + (row % 2) * 0.1), mat)
			end
		end
	end
	if id == "ApexHarness" or id == "KingsMantle" then
		-- a row of teeth across the chest, pointing down
		for i = -3, 3 do
			spike("Tooth", CFrame.new(i * 0.22, 1.08, -0.72) * CFrame.Angles(0, 0, math.pi), 0.1, 0.16, 0.34, BONE)
		end
	end
	if boss then
		-- horns on the pauldrons and a glowing core gem
		for _, side in { -1, 1 } do
			for i = 0, (if id == "PrimalWarplate" then 2 else 1) do
				spike("Spike", CFrame.new(side * (1.08 + i * 0.22), 1.0, -0.3 + i * 0.35) * CFrame.Angles(0, 0, math.rad(-28 * side)), 0.18, 0.3, 0.62, BONE)
			end
		end
		local gem = part("Gem", Vector3.new(0.36, 0.36, 0.4), CFrame.new(0, 0.38, -0.82) * CFrame.Angles(0, 0, math.rad(45)), trim, Enum.Material.Neon)
		part("GemRim", Vector3.new(0.56, 0.56, 0.08), CFrame.new(0, 0.38, -0.78) * CFrame.Angles(0, 0, math.rad(45)), INK)
		local light = Instance.new("PointLight")
		light.Color = trim
		light.Range = 7
		light.Brightness = 0.9
		light.Parent = gem
		-- glowing trim lines down the sides
		for _, side in { -1, 1 } do
			part("Glow", Vector3.new(0.08, 1.1, 0.08), CFrame.new(side * 0.95, 0.15, -0.6), trim, Enum.Material.Neon)
		end
	end
	if id == "PrimalWarplate" then
		-- golden collar
		local collar = part("Collar", Vector3.new(1.6, 0.3, 1.3), CFrame.new(0, 0.98, 0), Color3.fromRGB(250, 198, 70))
		collar.TopSurface = Enum.SurfaceType.Studs
	end
	if def.Tier == "Rebirth" then
		-- v139 rebirth armour: a clock on the chest, gold gears on the shoulders and glowing time trim.
		-- No lights (phones): the glow is Neon parts only.
		local gold = Color3.fromRGB(255, 205, 80)
		local y = 0.3
		part("ClockRim", Vector3.new(0.9, 0.9, 0.06), CFrame.new(0, y, -0.8), gold)
		part("ClockFace", Vector3.new(0.72, 0.72, 0.06), CFrame.new(0, y, -0.84), Color3.fromRGB(236, 242, 255))
		for i = 0, 3 do
			local a = i * math.pi / 2 -- 12, 3, 6 and 9 o'clock
			part("Tick", Vector3.new(0.08, 0.14, 0.04), CFrame.new(math.sin(a) * 0.27, y + math.cos(a) * 0.27, -0.88) * CFrame.Angles(0, 0, -a), INK)
		end
		part("HourHand", Vector3.new(0.07, 0.2, 0.03), CFrame.new(0.07, y + 0.04, -0.89) * CFrame.Angles(0, 0, math.rad(-60)), INK)
		part("MinuteHand", Vector3.new(0.05, 0.28, 0.03), CFrame.new(0, y + 0.13, -0.9), trim, Enum.Material.Neon)
		part("ClockPin", Vector3.new(0.09, 0.09, 0.04), CFrame.new(0, y, -0.91), gold)
		for _, side in { -1, 1 } do
			-- a flat gear on each pauldron (two squares at 45 degrees = an 8-tooth gear)
			local pad = CFrame.new(side * 1.17, 0.86, 0) * CFrame.Angles(0, 0, math.rad(-18 * side)) * CFrame.new(0, 0.22, 0)
			part("Gear", Vector3.new(0.5, 0.1, 0.5), pad, gold)
			part("Gear", Vector3.new(0.5, 0.1, 0.5), pad * CFrame.Angles(0, math.rad(45), 0), gold)
			part("GearHub", Vector3.new(0.18, 0.12, 0.18), pad * CFrame.new(0, 0.02, 0), INK)
			part("Glow", Vector3.new(0.08, 1.1, 0.08), CFrame.new(side * 0.95, 0.15, -0.6), trim, Enum.Material.Neon)
		end
		if id ~= "ChronoVest" then
			local collar = part("Collar", Vector3.new(1.6, 0.3, 1.3), CFrame.new(0, 0.98, 0), if id == "InfinityArmour" then Color3.fromRGB(60, 72, 140) else gold)
			collar.TopSurface = Enum.SurfaceType.Studs
		end
		if id == "InfinityArmour" then
			-- glowing time-crystal shards on the shoulders
			for _, side in { -1, 1 } do
				for i = 0, 1 do
					spike("Shard", CFrame.new(side * (1.05 + i * 0.25), 1.0, -0.25 + i * 0.4) * CFrame.Angles(0, 0, math.rad(-24 * side)), 0.14, 0.26, 0.56, trim, Enum.Material.Neon)
				end
			end
		end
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
	BlockKit.Ink(model)
	return model
end

return ArmorModels
