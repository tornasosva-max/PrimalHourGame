-- NodeBuilder: the treasure you go looking for.
--  * Amber deposit: a rocky outcrop split open by glowing amber crystals, a big amber chunk with
--    an ancient mosquito trapped inside, loose nuggets, a warm glow and drifting golden sparkles
--    you can spot from a distance (brighter at night).
--  * Fossil dig site: a staked-out excavation pit with orange flagging tape, a half-buried dinosaur
--    skull, spine and ribcage, a shovel stuck in the spoil heap, a bucket, and a glint on the bones.
-- Parts tagged AmberCrystal / FossilBone disappear while the node is depleted (ResourceService).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldConfig = require(ReplicatedStorage.Shared.Config.World)
local WorldShape = require(ReplicatedStorage.Shared.Modules.WorldShape)
local GroundFilter = require(ReplicatedStorage.Shared.Modules.GroundFilter)
local VfxTextures = require(ReplicatedStorage.Shared.Config.VfxTextures)
local Kit = require(script.Parent.Kit)
local FantasyObjects = require(script.Parent.Voxel.FantasyObjects)
local Part = Kit.Part

local NodeBuilder = {}

local ORANGE = Color3.fromRGB(255, 122, 26)
local AMBER_DEEP = Color3.fromRGB(200, 90, 10)
local AMBER = Color3.fromRGB(255, 150, 30)
local AMBER_LIGHT = Color3.fromRGB(255, 196, 80)
local BONE = Color3.fromRGB(212, 198, 166)
local BONE_DARK = Color3.fromRGB(176, 160, 128)
local DIRT = Color3.fromRGB(116, 92, 66)
local DIRT_DARK = Color3.fromRGB(78, 60, 42)
local WOOD = Color3.fromRGB(120, 86, 54)

local function prompt(parent: Instance, action: string, object: string, hold: number, distance: number?)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold
	p.MaxActivationDistance = distance or 10
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

local function sparkles(parent: BasePart, color: Color3, rate: number, size: number, spread: number)
	local att = Instance.new("Attachment")
	att.Parent = parent
	local e = Instance.new("ParticleEmitter")
	e.Name = "Sparkle"
	e.Texture = VfxTextures.Star
	e.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.35), color)
	e.LightEmission = 0.75
	e.Brightness = 3
	e.LightInfluence = 0
	e.Rotation = NumberRange.new(-25, 25)
	e.RotSpeed = NumberRange.new(-50, 50)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, size), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new(0.1)
	e.Lifetime = NumberRange.new(1.6, 2.6)
	e.Speed = NumberRange.new(0.6, 1.6)
	e.SpreadAngle = Vector2.new(spread, spread)
	e.EmissionDirection = Enum.NormalId.Top
	e.Rate = rate
	e.Parent = att
	return e
end

-- Frame at `ground`, turned by `yaw`. v121: the world is flat stud blocks, so a site stands
-- upright on the block top under it (the highest of the few cells it covers).
local function groundFrame(ground: Vector3, yaw: number): CFrame
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = GroundFilter.List()
	local top = -math.huge
	for _, o in { Vector2.zero, Vector2.new(3, 0), Vector2.new(-3, 0), Vector2.new(0, 3), Vector2.new(0, -3) } do
		local hit = workspace:Raycast(Vector3.new(ground.X + o.X, ground.Y + 40, ground.Z + o.Y), Vector3.new(0, -90, 0), params)
		if hit and hit.Normal.Y > 0.7 then
			top = math.max(top, hit.Position.Y)
		end
	end
	local y = if top > -math.huge then top else ground.Y
	local pos = Vector3.new(ground.X, y, ground.Z)
	return CFrame.lookAt(pos, pos + Vector3.new(math.cos(yaw), 0, math.sin(yaw)))
end
local function tag(p: Instance, t: string)
	CollectionService:AddTag(p, t)
	return p
end

-- Amber ---------------------------------------------------------------------------------------------

-- One crystal: a hexagon-ish prism (two crossed blocks) with a pointed cap and a glowing core.
local function crystal(m: Model, base: CFrame, height: number, width: number, color: Color3)
	local body = CFrame.new(0, height / 2, 0)
	for k = 0, 1 do
		tag(Part({ Name = "AmberCrystal", Size = Vector3.new(width, height, width * 0.62), CFrame = base * body * CFrame.Angles(0, k * math.rad(60), 0), Color = color, Material = Enum.Material.Glass, Transparency = 0.22, Reflectance = 0.15, CanCollide = false, Parent = m }), "AmberCrystal")
	end
	-- pointed cap
	tag(Part({ Name = "AmberCap", Size = Vector3.new(width * 0.72, width * 0.72, width * 0.72), CFrame = base * CFrame.new(0, height, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45)), Color = color, Material = Enum.Material.Glass, Transparency = 0.22, Reflectance = 0.15, CanCollide = false, Parent = m }), "AmberCrystal")
	-- molten core
	tag(Part({ Name = "AmberCore", Size = Vector3.new(width * 0.35, height * 0.75, width * 0.35), CFrame = base * CFrame.new(0, height * 0.45, 0), Color = AMBER_LIGHT, Material = Enum.Material.Neon, Transparency = 0.45, CanCollide = false, CanQuery = false, Parent = m }), "AmberCrystal")
end

function NodeBuilder.Amber(parent: Instance, ground: Vector3, rng: Random, i: number)
	local m = Kit.Model("Amber_" .. i, parent)
	m:SetAttribute("Ground", ground)
	local yaw = rng:NextNumber(0, math.pi * 2)
	local origin = groundFrame(ground, yaw)
	local rock
	local theme = FantasyObjects.Theme(WorldShape.BiomeAt(ground.X, ground.Z))
	if theme then
		-- v122: the fantasy biomes get a block-built deposit (chocolate / toy blocks / snow)
		rock = FantasyObjects.Amber(m, origin, rng, theme)
	else
	-- rocky outcrop: a split boulder with two smaller stones
	rock = Part({ Name = "Outcrop", Shape = Enum.PartType.Ball, Size = Vector3.new(8, 4.6, 7), CFrame = origin * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, 0.12), Color = Color3.fromRGB(96, 90, 84), Material = Enum.Material.Granite, Parent = m })
	Part({ Name = "Stone", Shape = Enum.PartType.Ball, Size = Vector3.new(4.5, 3, 4), CFrame = origin * CFrame.new(3.6, 0.2, 2.2) * CFrame.Angles(0.3, 0.8, 0), Color = Color3.fromRGB(82, 78, 74), Material = Enum.Material.Granite, Parent = m })
	Part({ Name = "Stone", Shape = Enum.PartType.Ball, Size = Vector3.new(3.4, 2.4, 3.2), CFrame = origin * CFrame.new(-3.4, 0.1, -2.4) * CFrame.Angles(0.2, 1.7, 0.1), Color = Color3.fromRGB(104, 98, 90), Material = Enum.Material.Granite, Parent = m })
	-- dark cleft where the amber bursts out
	Part({ Name = "Cleft", Shape = Enum.PartType.Ball, Size = Vector3.new(4.4, 1.4, 2.8), CFrame = origin * CFrame.new(0, 2.55, 0) * CFrame.Angles(0, 0.2, 0), Color = Color3.fromRGB(40, 28, 20), Material = Enum.Material.Granite, Parent = m })

	-- crystal cluster bursting out of the cleft, fanned outward
	local count = rng:NextInteger(6, 8)
	for c = 1, count do
		local a = (c / count) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local r = rng:NextNumber(0.3, 1.6)
		local lean = rng:NextNumber(0.25, 0.6)
		local h = rng:NextNumber(2.2, 4.8) * (if c <= 2 then 1.25 else 1)
		local w = rng:NextNumber(0.7, 1.2)
		local base = origin * CFrame.new(math.cos(a) * r, 2.3, math.sin(a) * r) * CFrame.Angles(0, -a, 0) * CFrame.Angles(0, 0, -lean)
		local tone = if rng:NextNumber() < 0.5 then AMBER else AMBER_DEEP
		crystal(m, base, h, w, tone)
	end

	-- the prize: a big amber chunk with an ancient mosquito trapped inside
	local chunkCf = origin * CFrame.new(-1.6, 1.2, 3.2) * CFrame.Angles(0.2, 0.6, 0.1)
	tag(Part({ Name = "AmberChunk", Shape = Enum.PartType.Ball, Size = Vector3.new(2.6, 2.1, 2.3), CFrame = chunkCf, Color = AMBER, Material = Enum.Material.Glass, Transparency = 0.3, Reflectance = 0.2, CanCollide = false, Parent = m }), "AmberCrystal")
	local bug = CFrame.new(chunkCf.Position) * CFrame.Angles(0, 0.8, 0)
	tag(Part({ Name = "Mosquito", Size = Vector3.new(0.12, 0.12, 0.6), CFrame = bug, Color = Color3.fromRGB(30, 20, 14), Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false, Parent = m }), "AmberCrystal")
	for _, side in { -1, 1 } do
		tag(Part({ Name = "MosquitoWing", Size = Vector3.new(0.45, 0.03, 0.2), CFrame = bug * CFrame.new(side * 0.22, 0.05, -0.05) * CFrame.Angles(0, side * 0.5, 0), Color = Color3.fromRGB(70, 60, 50), Material = Enum.Material.SmoothPlastic, Transparency = 0.35, CanCollide = false, CanQuery = false, Parent = m }), "AmberCrystal")
		for l = -1, 1 do
			tag(Part({ Name = "MosquitoLeg", Size = Vector3.new(0.4, 0.03, 0.03), CFrame = bug * CFrame.new(side * 0.2, -0.06, l * 0.12) * CFrame.Angles(0, 0, side * -0.6), Color = Color3.fromRGB(30, 20, 14), Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false, Parent = m }), "AmberCrystal")
		end
	end
	-- loose nuggets around the base
	for _ = 1, rng:NextInteger(4, 6) do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(3.5, 5.5)
		local s = rng:NextNumber(0.4, 0.8)
		tag(Part({ Name = "AmberNugget", Shape = Enum.PartType.Ball, Size = Vector3.new(s, s * 0.8, s), CFrame = origin * CFrame.new(math.cos(a) * r, s * 0.3, math.sin(a) * r), Color = if rng:NextNumber() < 0.5 then AMBER else AMBER_DEEP, Material = Enum.Material.Glass, Transparency = 0.2, CanCollide = false, Parent = m }), "AmberCrystal")
	end
	end

	-- light + sparkles you can spot from far away
	local core = m:FindFirstChild("AmberCore") :: BasePart
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 150, 40)
	glow.Range = 18
	glow.Brightness = 2
	glow.Shadows = false
	glow.Parent = core
	sparkles(core, Color3.fromRGB(255, 196, 90), 4, 0.5, 40)

	m.PrimaryPart = rock
	m:SetAttribute("NodeType", "Amber")
	m:SetAttribute("Biome", WorldShape.BiomeAt(ground.X, ground.Z))
	CollectionService:AddTag(m, "ResourceNode")
	prompt(rock, "Mine", "Amber Deposit", WorldConfig.Amber.MineTime, 12)
	return m
end

-- Fossils ---------------------------------------------------------------------------------------------

function NodeBuilder.Fossil(parent: Instance, ground: Vector3, rng: Random, i: number)
	local m = Kit.Model("Fossil_" .. i, parent)
	m:SetAttribute("Ground", ground)
	local yaw = rng:NextNumber(0, math.pi * 2)
	local o = groundFrame(ground, yaw)
	local floor
	local theme = FantasyObjects.Theme(WorldShape.BiomeAt(ground.X, ground.Z))
	if theme then
		-- v122: the fantasy biomes get a block-built dig (biscuit pit / sandbox / snow pit)
		floor = FantasyObjects.Fossil(m, o, rng, theme)
	else
	-- the pit floor (primary part; stays when the fossil has been dug out)
	floor = Part({ Name = "PitFloor", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 11, 11), CFrame = o * CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = DIRT_DARK, Material = Enum.Material.Ground, Parent = m })
	-- spoil heaps around the rim
	for k = 1, 7 do
		local a = k / 7 * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local s = rng:NextNumber(2.2, 3.4)
		Part({ Name = "Spoil", Shape = Enum.PartType.Ball, Size = Vector3.new(s * 1.9, s * 0.45, s * 1.2), CFrame = o * CFrame.new(math.cos(a) * 6.2, 0.25, math.sin(a) * 6.2) * CFrame.Angles(0, -a + math.pi / 2, 0), Color = DIRT, Material = Enum.Material.Ground, Parent = m })
	end

	-- the fossil: skull, jaw, spine, ribs, a leg bone, half-buried in the pit floor
	local skullCf = o * CFrame.new(-3.2, 0.45, 0.4) * CFrame.Angles(0.15, 0.4, 0.2)
	tag(Part({ Name = "Skull", Size = Vector3.new(1.7, 1.2, 2.8), CFrame = skullCf, Color = BONE, Material = Enum.Material.Limestone, CanCollide = false, Parent = m }), "FossilBone")
	tag(Part({ Name = "Snout", Size = Vector3.new(1.1, 0.8, 1.6), CFrame = skullCf * CFrame.new(0, -0.1, -1.9), Color = BONE, Material = Enum.Material.Limestone, CanCollide = false, Parent = m }), "FossilBone")
	tag(Part({ Name = "Jaw", Size = Vector3.new(1.2, 0.35, 3.2), CFrame = skullCf * CFrame.new(0, -0.6, -0.9) * CFrame.Angles(-0.15, 0, 0), Color = BONE_DARK, Material = Enum.Material.Limestone, CanCollide = false, Parent = m }), "FossilBone")
	for _, side in { -1, 1 } do
		tag(Part({ Name = "EyeSocket", Shape = Enum.PartType.Ball, Size = Vector3.new(0.45, 0.45, 0.45), CFrame = skullCf * CFrame.new(side * 0.72, 0.2, -0.3), Color = Color3.fromRGB(40, 32, 24), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m }), "FossilBone")
		for t = 1, 4 do
			tag(Part({ Name = "Tooth", Size = Vector3.new(0.12, 0.35, 0.12), CFrame = skullCf * CFrame.new(side * 0.42, -0.6, -1.4 - t * 0.38), Color = Color3.fromRGB(240, 232, 210), Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false, Parent = m }), "FossilBone")
		end
	end
	-- spine: a curving line of vertebrae with spikes
	local prev = skullCf * CFrame.new(0, 0, 1.6)
	local bend = rng:NextNumber(-0.12, 0.12)
	for v = 1, 9 do
		local cf = prev * CFrame.Angles(0, bend, 0) * CFrame.new(0, -0.03, 0.75)
		local s = 0.75 - v * 0.03
		tag(Part({ Name = "Vertebra", Size = Vector3.new(s, s * 0.8, 0.55), CFrame = cf, Color = if v % 2 == 0 then BONE else BONE_DARK, Material = Enum.Material.Limestone, CanCollide = false, Parent = m }), "FossilBone")
		tag(Part({ Name = "Spike", Size = Vector3.new(0.12, 0.55, 0.22), CFrame = cf * CFrame.new(0, s * 0.55, 0) * CFrame.Angles(-0.3, 0, 0), Color = BONE, Material = Enum.Material.Limestone, CanCollide = false, CanQuery = false, Parent = m }), "FossilBone")
		-- ribs arch up and sink back into the dirt
		if v >= 2 and v <= 6 then
			for _, side in { -1, 1 } do
				local len = 2.2 - math.abs(v - 4) * 0.25
				local outCf = cf * CFrame.new(side * 0.4, 0.15, 0) * CFrame.Angles(0, 0, side * -1.0) -- tilt up and out
				local a1 = outCf * CFrame.new(0, len * 0.28, 0)
				tag(Part({ Name = "Rib", Size = Vector3.new(0.17, len * 0.56, 0.17), CFrame = a1, Color = BONE, Material = Enum.Material.Limestone, CanCollide = false, Parent = m }), "FossilBone")
				local tip = outCf * CFrame.new(0, len * 0.56, 0) * CFrame.Angles(0, 0, side * -1.1)
				tag(Part({ Name = "Rib", Size = Vector3.new(0.15, len * 0.5, 0.15), CFrame = tip * CFrame.new(0, len * 0.25, 0), Color = BONE, Material = Enum.Material.Limestone, CanCollide = false, Parent = m }), "FossilBone")
			end
		end
		prev = cf
	end
	-- a big leg bone off to the side
	tag(Part({ Name = "Femur", Size = Vector3.new(0.45, 0.45, 2.8), CFrame = o * CFrame.new(2.2, 0.3, -2.6) * CFrame.Angles(0, 1.1, 0.1), Color = BONE, Material = Enum.Material.Limestone, CanCollide = false, Parent = m }), "FossilBone")
	for _, z in { -1.5, 1.5 } do
		tag(Part({ Name = "Knuckle", Shape = Enum.PartType.Ball, Size = Vector3.new(0.75, 0.75, 0.75), CFrame = o * CFrame.new(2.2, 0.3, -2.6) * CFrame.Angles(0, 1.1, 0.1) * CFrame.new(0, 0, z), Color = BONE_DARK, Material = Enum.Material.Limestone, CanCollide = false, Parent = m }), "FossilBone")
	end

	-- survey stakes with orange flagging tape around the pit
	local corners = {}
	for k = 0, 3 do
		local a = k * math.pi / 2 + math.pi / 4
		local p = o * CFrame.new(math.cos(a) * 7.6, 0, math.sin(a) * 7.6)
		Part({ Name = "Stake", Size = Vector3.new(0.3, 3.2, 0.3), CFrame = p * CFrame.new(0, 1.3, 0), Color = WOOD, Material = Enum.Material.Wood, CanCollide = false, Parent = m })
		Part({ Name = "StakeFlag", Size = Vector3.new(0.05, 0.35, 0.6), CFrame = p * CFrame.new(0, 2.7, 0.3), Color = ORANGE, Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })
		table.insert(corners, (p * CFrame.new(0, 2.2, 0)).Position)
	end
	for k = 1, 4 do
		local a, b = corners[k], corners[k % 4 + 1]
		local mid = (a + b) / 2 - Vector3.new(0, 0.25, 0) -- a little sag
		Kit.Beam(a, mid, 0.08, { Name = "Tape", Color = ORANGE, Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false, Parent = m })
		Kit.Beam(mid, b, 0.08, { Name = "Tape", Color = ORANGE, Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false, Parent = m })
	end

	-- dig gear: shovel stuck in a spoil heap, a bucket and a brush
	local sh = o * CFrame.new(5.6, 2.3, 3.2) * CFrame.Angles(0.18, 0.4, -0.12) -- stuck upright in the spoil heap
	Part({ Name = "ShovelHandle", Size = Vector3.new(0.18, 3.4, 0.18), CFrame = sh, Color = WOOD, Material = Enum.Material.Wood, CanCollide = false, Parent = m })
	Part({ Name = "ShovelBlade", Size = Vector3.new(0.9, 1, 0.08), CFrame = sh * CFrame.new(0, -2.1, 0), Color = Color3.fromRGB(140, 144, 148), Material = Enum.Material.Metal, CanCollide = false, Parent = m })
	Part({ Name = "Bucket", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.2, 1.1, 1.1), CFrame = o * CFrame.new(-5.6, 0.55, -3) * CFrame.Angles(0, 0, math.rad(90)), Color = ORANGE, Material = Enum.Material.SmoothPlastic, Parent = m })
	Part({ Name = "Brush", Size = Vector3.new(0.25, 0.15, 1), CFrame = o * CFrame.new(-1, 0.25, -2.8) * CFrame.Angles(0, 0.7, 0), Color = WOOD, Material = Enum.Material.Wood, CanCollide = false, Parent = m })

	-- glint on the skull so you notice it from afar
	local skull = m:FindFirstChild("Skull") :: BasePart
	sparkles(skull, Color3.fromRGB(255, 248, 220), 2, 0.6, 30)
	local l = Instance.new("PointLight")
	l.Color = Color3.fromRGB(255, 240, 200)
	l.Range = 9
	l.Brightness = 0.4
	l.Shadows = false
	l.Parent = skull
	end

	m.PrimaryPart = floor
	m:SetAttribute("NodeType", "Fossil")
	m:SetAttribute("Biome", WorldShape.BiomeAt(ground.X, ground.Z))
	CollectionService:AddTag(m, "ResourceNode")
	prompt(floor, "Dig", "Fossil Site", 0, 11)
	return m
end

return NodeBuilder
