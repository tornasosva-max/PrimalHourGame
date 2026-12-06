-- FishModels (v108): a 3D model for every fish in Config.Fishing, so you can hold one up to show
-- it off (BackpackUI "SHOW OFF" -> character attribute FlexFish -> PlayerPoseController).
-- Same contract as ItemModels.Build: a Model with an invisible PrimaryPart "Handle" at the origin,
-- unanchored, everything welded to it. The fish hangs from the hand by its tail and points along
-- -Z (out of the fist), so a raised arm holds it up head-first. Bigger rarity = bigger fish.

local Fishing = require(script.Parent.Parent.Config.Fishing)

local FishModels = {}

-- body, fin, material (Neon = glows), optional stripe colour
local LOOK: { [string]: { any } } = {
	PebbleMinnow = { Color3.fromRGB(190, 200, 210), Color3.fromRGB(140, 150, 165) },
	MudSkipper = { Color3.fromRGB(140, 115, 80), Color3.fromRGB(110, 90, 60) },
	SpottedGar = { Color3.fromRGB(120, 150, 90), Color3.fromRGB(80, 105, 60), nil, Color3.fromRGB(60, 70, 45) },
	Armorfish = { Color3.fromRGB(150, 150, 140), Color3.fromRGB(100, 100, 95), nil, Color3.fromRGB(215, 210, 190) },
	Coelacanth = { Color3.fromRGB(60, 90, 150), Color3.fromRGB(40, 60, 110), nil, Color3.fromRGB(235, 235, 245) },
	GlowgillEel = { Color3.fromRGB(40, 70, 90), Color3.fromRGB(80, 240, 220), nil, Color3.fromRGB(80, 240, 220) },
	Dunkleosteus = { Color3.fromRGB(95, 85, 110), Color3.fromRGB(60, 55, 70), nil, Color3.fromRGB(200, 195, 180) },
	TitanSturgeon = { Color3.fromRGB(240, 185, 50), Color3.fromRGB(200, 130, 30), nil, Color3.fromRGB(255, 235, 150) },
	EmberMinnow = { Color3.fromRGB(255, 120, 40), Color3.fromRGB(255, 200, 60), Enum.Material.Neon },
	CinderEel = { Color3.fromRGB(70, 45, 40), Color3.fromRGB(255, 110, 30), nil, Color3.fromRGB(255, 110, 30) },
	MagmaPuffer = { Color3.fromRGB(230, 70, 40), Color3.fromRGB(255, 180, 50), Enum.Material.Neon },
	ObsidianPike = { Color3.fromRGB(35, 30, 45), Color3.fromRGB(255, 90, 40), nil, Color3.fromRGB(255, 90, 40) },
	PhoenixKoi = { Color3.fromRGB(255, 90, 50), Color3.fromRGB(255, 215, 70), Enum.Material.Neon, Color3.fromRGB(255, 240, 180) },
}

local SIZE = { Junk = 1.4, Common = 1.6, Uncommon = 2.1, Rare = 2.7, Epic = 3.4, Legendary = 4.4 }

function FishModels.Has(id: string?): boolean
	return type(id) == "string" and Fishing.Fish[id] ~= nil
end

function FishModels.Build(id: string): Model
	local def = Fishing.Fish[id]
	local model = Instance.new("Model")
	model.Name = id
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.2, 0.2, 0.2)
	handle.Transparency = 1
	handle.CanCollide = false
	handle.CanQuery = false
	handle.CanTouch = false
	handle.Massless = true
	handle.CFrame = CFrame.new()
	handle.Parent = model
	model.PrimaryPart = handle
	model:SetAttribute("Hold", "Gadget")

	local function part(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, sphere: boolean?): BasePart
		local p = Instance.new("Part")
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		if sphere then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = p
		end
		p.Parent = model
		local w = Instance.new("WeldConstraint")
		w.Part0 = handle
		w.Part1 = p
		w.Parent = p
		return p
	end

	if not def then
		return model
	end

	if id == "SoggyBoot" or id == "MeltedHelmet" then
		if id == "SoggyBoot" then
			local brown = Color3.fromRGB(95, 65, 40)
			part(Vector3.new(0.7, 0.7, 1.4), CFrame.new(0, 0, -0.9), brown, Enum.Material.Fabric)
			part(Vector3.new(0.7, 0.35, 0.9), CFrame.new(0, -0.5, -1.45) * CFrame.Angles(math.rad(90), 0, 0), brown, Enum.Material.Fabric)
			part(Vector3.new(0.72, 0.12, 0.92), CFrame.new(0, -0.62, -1.9) * CFrame.Angles(math.rad(90), 0, 0), Color3.fromRGB(40, 30, 25))
			-- a drip of water
			part(Vector3.new(0.15, 0.25, 0.15), CFrame.new(0, -0.55, -2.45), Color3.fromRGB(120, 190, 240), Enum.Material.Glass, true)
		else
			part(Vector3.new(1.4, 1.0, 1.4), CFrame.new(0, 0, -1.1), Color3.fromRGB(120, 110, 70), Enum.Material.Metal, true)
			part(Vector3.new(1.5, 0.12, 1.5), CFrame.new(0, -0.35, -1.1), Color3.fromRGB(90, 80, 50), Enum.Material.Metal)
			part(Vector3.new(0.5, 0.3, 0.5), CFrame.new(0.3, 0.3, -1.4), Color3.fromRGB(255, 120, 40), Enum.Material.Neon, true)
		end
		return model
	end

	local look = LOOK[id] or { Color3.fromRGB(180, 190, 200), Color3.fromRGB(130, 140, 150) }
	local body, fin, mat, stripe = look[1], look[2], look[3], look[4]
	local L = SIZE[def.Rarity] or 1.8
	local eel = id == "GlowgillEel" or id == "CinderEel"
	local puffer = id == "MagmaPuffer"
	-- the body: long axis along Z, the tail at the hand, the head out at -Z
	local cz = -L * 0.62
	local bodySize = if eel then Vector3.new(L * 0.16, L * 0.2, L * 1.25)
		elseif puffer then Vector3.new(L * 0.55, L * 0.55, L * 0.62)
		else Vector3.new(L * 0.22, L * 0.42, L)
	local bodyPart = part(bodySize, CFrame.new(0, 0, cz), body, mat, true)
	if mat == Enum.Material.Neon then
		local glow = Instance.new("PointLight")
		glow.Color = body
		glow.Range = 8
		glow.Brightness = 1.2
		glow.Parent = bodyPart
	end
	-- belly
	if not eel then
		part(Vector3.new(bodySize.X * 1.02, bodySize.Y * 0.55, bodySize.Z * 0.78), CFrame.new(0, -bodySize.Y * 0.18, cz - L * 0.03), body:Lerp(Color3.new(1, 1, 1), 0.45), mat, true)
	end
	if stripe then
		part(Vector3.new(bodySize.X * 1.04, bodySize.Y * 0.14, bodySize.Z * 0.85), CFrame.new(0, bodySize.Y * 0.05, cz), stripe, if stripe == fin and id ~= "Coelacanth" then Enum.Material.Neon else mat, true)
	end
	if puffer then
		-- spikes all over
		for i = 0, 9 do
			local a = i / 10 * math.pi * 2
			local spike = CFrame.new(0, 0, cz) * CFrame.Angles(a, 0, 0) * CFrame.new(0, bodySize.Y * 0.5, 0)
			part(Vector3.new(0.08, L * 0.18, 0.08), spike, fin, Enum.Material.Neon)
			local side = CFrame.new(0, 0, cz) * CFrame.Angles(0, 0, a) * CFrame.new(0, bodySize.X * 0.5, 0)
			part(Vector3.new(0.08, L * 0.16, 0.08), side, fin, Enum.Material.Neon)
		end
	end
	-- tail: a V of two fins right at the hand
	local tailZ = cz + bodySize.Z * 0.5
	for _, s in { -1, 1 } do
		part(Vector3.new(L * 0.04, L * 0.32, L * 0.12), CFrame.new(0, s * L * 0.11, tailZ + L * 0.04) * CFrame.Angles(math.rad(s * 35), 0, 0), fin, mat)
	end
	-- dorsal fin and side fins
	part(Vector3.new(L * 0.04, L * 0.14, bodySize.Z * 0.42), CFrame.new(0, bodySize.Y * 0.5, cz + L * 0.05) * CFrame.Angles(math.rad(-12), 0, 0), fin, mat)
	for _, s in { -1, 1 } do
		part(Vector3.new(L * 0.12, L * 0.04, L * 0.16), CFrame.new(s * bodySize.X * 0.55, -bodySize.Y * 0.15, cz - L * 0.12) * CFrame.Angles(0, math.rad(s * 30), math.rad(s * 25)), fin, mat)
	end
	-- eyes near the head end
	local headZ = cz - bodySize.Z * 0.36
	for _, s in { -1, 1 } do
		part(Vector3.new(L * 0.05, L * 0.12, L * 0.12), CFrame.new(s * bodySize.X * 0.42, bodySize.Y * 0.12, headZ), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, true)
		part(Vector3.new(L * 0.03, L * 0.06, L * 0.06), CFrame.new(s * bodySize.X * 0.48, bodySize.Y * 0.12, headZ - L * 0.01), Color3.fromRGB(20, 20, 25), Enum.Material.SmoothPlastic, true)
	end
	-- Dunkleosteus' armoured jaw plate, the sturgeon's whiskers
	if id == "Dunkleosteus" then
		part(Vector3.new(bodySize.X * 1.15, bodySize.Y * 0.7, L * 0.3), CFrame.new(0, 0, headZ - L * 0.05), Color3.fromRGB(200, 195, 180), Enum.Material.Slate)
	elseif id == "TitanSturgeon" then
		for _, s in { -1, 1 } do
			part(Vector3.new(0.05, 0.05, L * 0.18), CFrame.new(s * 0.1, -bodySize.Y * 0.3, headZ - L * 0.2), fin)
		end
	end
	return model
end

return FishModels
