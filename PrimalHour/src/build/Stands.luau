-- Stands: themed shop stands for the outpost terminals. Each stand is a little shopfront:
-- a deck, a counter you walk up to (E opens the app), a lit header sign and a back wall that
-- shows what it sells (real item models from ItemModels / BackpackBuilder on racks and shelves).
-- v130: blocky voxel look (plank deck, wooden sign board, lanterns, studded counter; blockify()).
--
--   Stands.Build(parent, app, origin, facing, label) -> Model
--     origin  floor point at the middle of the stand
--     facing  direction the customer stands in (the counter faces this way)
--   Footprint: 15 wide, from 4.5 in front of origin to 5.1 behind it (back wall).
--
-- Gameplay contract (same as the old consoles): the Model has attribute App and tag
-- "Terminal" (or tag "Trader" for the salvage trader) and its PrimaryPart holds the prompt.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)
local ItemModels = require(ReplicatedStorage.Shared.Modules.ItemModels)
local VfxEmitters = require(ReplicatedStorage.Shared.Modules.VfxEmitters)
local BackpackBuilder = require(ReplicatedStorage.Shared.Modules.BackpackBuilder)

local Stands = {}
Stands.Depth = 5.1 -- origin to the back of the stand

local ORANGE = Color3.fromRGB(255, 122, 26)
local OLIVE = Color3.fromRGB(78, 86, 62)
local OLIVE_DARK = Color3.fromRGB(46, 52, 40)
local DARK = Color3.fromRGB(26, 28, 25)
local STEEL = Color3.fromRGB(130, 134, 138)
local WOOD = Color3.fromRGB(112, 88, 60)
local WARM = Color3.fromRGB(255, 214, 160)
local PAPER = Color3.fromRGB(226, 218, 196)
-- v130 voxel shell (the base palette)
local PLASTIC = Enum.Material.Plastic
local PLANK = Color3.fromRGB(150, 104, 64)
local PLANK_DARK = Color3.fromRGB(132, 90, 56)
local PLANK_LIGHT = Color3.fromRGB(176, 128, 80)
local BEAM = Color3.fromRGB(118, 80, 50)
local SIGN_WOOD = Color3.fromRGB(96, 64, 40)
local STONE_DARK = Color3.fromRGB(112, 106, 98)
local IRON = Color3.fromRGB(70, 76, 88)
local IRON_LIGHT = Color3.fromRGB(112, 118, 130)
local CREAM = Color3.fromRGB(242, 232, 210)

local function part(parent: Instance, name: string, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material, extra: { [string]: any }?): BasePart
	local props = { Name = name, CFrame = cf, Size = size, Color = color, Material = material, Parent = parent, CastShadow = size.Magnitude > 2.5 }
	if extra then
		for k, v in extra do
			props[k] = v
		end
	end
	return Kit.Part(props)
end

-- non-colliding decoration
local function deco(parent: Instance, name: string, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material, extra: { [string]: any }?): BasePart
	local e = extra or {}
	e.CanCollide = false
	e.CanQuery = false
	e.CanTouch = false
	return part(parent, name, cf, size, color, material, e)
end

local function cyl(parent: Instance, name: string, cf: CFrame, length: number, diameter: number, color: Color3, material: Enum.Material, extra: { [string]: any }?): BasePart
	local e = extra or {}
	e.Shape = Enum.PartType.Cylinder
	return deco(parent, name, cf, Vector3.new(length, diameter, diameter), color, material, e)
end

local function spot(parent: BasePart, face: Enum.NormalId, range: number, brightness: number, color: Color3?, angle: number?)
	local l = Instance.new("SpotLight")
	l.Face = face
	l.Range = range
	l.Brightness = brightness
	l.Angle = angle or 70
	l.Color = color or WARM
	l.Shadows = false
	l.Parent = parent
	return l
end

local function point(parent: BasePart, range: number, brightness: number, color: Color3?)
	local l = Instance.new("PointLight")
	l.Range = range
	l.Brightness = brightness
	l.Color = color or WARM
	l.Shadows = false
	l.Parent = parent
	return l
end

-- Put a built model (item, backpack...) on display: anchored, no collisions.
local function showcase(parent: Instance, model: Model?, cf: CFrame, scale: number?)
	if not model then
		return
	end
	if scale and scale ~= 1 then
		pcall(function()
			model:ScaleTo(scale)
		end)
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
		end
	end
	model:PivotTo(cf)
	model:SetAttribute("Showcase", true) -- real item models keep their own look (see blockify)
	model.Parent = parent
	return model
end

local function item(parent: Instance, id: string, cf: CFrame, scale: number?)
	local ok, model = pcall(ItemModels.Build, id)
	if ok and model then
		showcase(parent, model, cf, scale)
	end
end

local function textPanel(parent: Instance, cf: CFrame, size: Vector3, text: string, fg: Color3?, bg: Color3?)
	local p = deco(parent, "Label", cf, size, bg or DARK, Enum.Material.SmoothPlastic)
	Kit.Sign(p, Enum.NormalId.Front, text, fg or ORANGE, bg or DARK)
	return p
end

-- round cartoon lettering on a board face (the base's sign style)
local function cartoonText(p: BasePart, text: string, color: Color3, scale: number?)
	local s = scale or 0.8
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 30
	sg.LightInfluence = 0.2
	sg.MaxDistance = 200
	sg.Parent = p
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(0.94, s)
	t.Position = UDim2.fromScale(0.03, (1 - s) / 2)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color
	t.TextStrokeColor3 = Color3.fromRGB(30, 24, 20)
	t.TextStrokeTransparency = 0
	t.Parent = sg
	return sg
end

-- a little lantern (bars round a glowing core, iron cap): cf = its bottom centre
local function lantern(parent: Instance, cf: CFrame, s: number, glow: Color3)
	deco(parent, "Lantern", cf * CFrame.new(0, 0.2 * s, 0), Vector3.new(1.5, 0.4, 1.5) * s, IRON, PLASTIC)
	for _, q in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		deco(parent, "Lantern", cf * CFrame.new(q[1] * 0.6 * s, 1.15 * s, q[2] * 0.6 * s), Vector3.new(0.26, 1.5, 0.26) * s, IRON, PLASTIC)
	end
	deco(parent, "LanternGlow", cf * CFrame.new(0, 1.1 * s, 0), Vector3.new(0.95, 1.3, 0.95) * s, glow, Enum.Material.Neon)
	deco(parent, "Lantern", cf * CFrame.new(0, 2.1 * s, 0), Vector3.new(1.75, 0.4, 1.75) * s, IRON, PLASTIC)
	deco(parent, "Lantern", cf * CFrame.new(0, 2.5 * s, 0), Vector3.new(0.7, 0.4, 0.7) * s, IRON_LIGHT, PLASTIC)
end

-- Common shell (v130 voxel look): plank deck, stone plinth + plank back wall, square posts, a wooden
-- header with the stand's sign, two hanging lanterns, a studded wooden counter with the prompt.
local function shell(parent: Instance, app: string, F: CFrame, label: string, opts: { [string]: any }?)
	local o = opts or {}
	local m = Kit.Model(app .. "Stand", parent)
	local accent = o.Accent or ORANGE
	for i = 0, 4 do
		part(m, "Deck", F * CFrame.new(0, 0.15, -4.3 + (i + 0.5) * 1.88), Vector3.new(15, 0.3, 1.88), if i % 2 == 0 then PLANK else PLANK_DARK, PLASTIC)
	end
	deco(m, "DeckEdge", F * CFrame.new(0, 0.2, -4.35), Vector3.new(15.2, 0.4, 0.3), accent, PLASTIC)
	-- back wall: dark stone plinth, then wide plank boards
	part(m, "BackWall", F * CFrame.new(0, 1.3, 4.7), Vector3.new(15, 2, 0.9), STONE_DARK, PLASTIC)
	for k = 0, 3 do
		part(m, "BackWall", F * CFrame.new(0, 2.3 + (k + 0.5) * 2.1, 4.7), Vector3.new(15, 2.1, 0.8), if k % 2 == 0 then o.Wall or PLANK else o.Wall2 or PLANK_DARK, PLASTIC)
	end
	for _, s in { -1, 1 } do
		part(m, "Post", F * CFrame.new(s * 7.4, 5.7, 4.4), Vector3.new(1.4, 11.4, 1.4), BEAM, PLASTIC)
		part(m, "PostFoot", F * CFrame.new(s * 7.4, 0.8, 4.4), Vector3.new(1.9, 1, 1.9), STONE_DARK, PLASTIC)
	end
	-- header: a timber beam carrying the sign board (accent frame, cartoon lettering)
	local header = part(m, "Header", F * CFrame.new(0, 11.6, 4.0), Vector3.new(16.4, 2.2, 2.2), BEAM, PLASTIC)
	deco(m, "SignFrame", F * CFrame.new(0, 11.6, 2.85), Vector3.new(14.4, 2.4, 0.3), accent, PLASTIC)
	local board = deco(m, "Label", F * CFrame.new(0, 11.6, 2.62), Vector3.new(13.6, 1.8, 0.2), SIGN_WOOD, Enum.Material.SmoothPlastic)
	cartoonText(board, label, CREAM)
	if not o.NoLight then
		spot(header, Enum.NormalId.Bottom, 14, 1.3, WARM, 100) -- hidden in the beam: lights the counter
	end
	-- two lanterns hanging under the header (the Time Machine's coils take their place)
	if not o.NoLanterns then
		for _, s in { -1, 1 } do
			deco(m, "Chain", F * CFrame.new(s * 5.6, 10.2, 3.4), Vector3.new(0.2, 0.8, 0.2), IRON, PLASTIC)
			lantern(m, F * CFrame.new(s * 5.6, 8.2, 3.4), 0.65, WARM)
		end
	end
	-- counter: plank front with two dark panels and an accent kick strip, studded top
	local counter = part(m, "Counter", F * CFrame.new(0, 1.8, -2.9), Vector3.new(10, 3.6, 2.2), o.Counter or PLANK_DARK, PLASTIC)
	part(m, "CounterTop", F * CFrame.new(0, 3.75, -2.9), Vector3.new(10.6, 0.3, 2.8), o.Top or PLANK_LIGHT, PLASTIC)
	deco(m, "CounterKick", F * CFrame.new(0, 0.55, -4.05), Vector3.new(10.2, 0.5, 0.2), accent, PLASTIC)
	for _, s in { -1, 1 } do
		deco(m, "CounterPanel", F * CFrame.new(s * 2.5, 2.1, -4.05), Vector3.new(4.2, 2, 0.12), PLANK, PLASTIC)
	end
	-- a little "OPEN" chalkboard on the counter
	local chalk = deco(m, "OpenBoard", F * CFrame.new(-3.4, 4.75, -2.7) * CFrame.Angles(math.rad(14), 0, 0), Vector3.new(2.6, 1.6, 0.2), Color3.fromRGB(44, 66, 52), Enum.Material.SmoothPlastic)
	cartoonText(chalk, "OPEN!", Color3.fromRGB(240, 236, 220), 0.7)
	deco(m, "OpenBoardFrame", chalk.CFrame * CFrame.new(0, 0, 0.12), Vector3.new(2.9, 1.9, 0.12), BEAM, PLASTIC)

	m.PrimaryPart = counter
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.UIOffset = Vector2.new(0, 30)
	if app == "Trader" then
		prompt.ActionText = "Sell Cargo"
		prompt.ObjectText = label
		CollectionService:AddTag(m, "Trader")
	else
		prompt.ActionText = if app == "Crafting" then "Craft" elseif app == "Rebirth" then "Open" else "Browse"
		prompt.ObjectText = label
		m:SetAttribute("App", app)
		CollectionService:AddTag(m, "Terminal")
	end
	prompt.Parent = counter
	return m
end

-- Themes ------------------------------------------------------------------------------------------
-- local frame F: -Z = toward the customer, +Z = back wall, +X along the wall.

local themes = {}

-- Weapons on a pegboard, pistols under glass on the counter, ammo crates at the sides.
themes.Armory = function(m: Model, F: CFrame)
	deco(m, "Pegboard", F * CFrame.new(0, 6.2, 4.2), Vector3.new(13.4, 8, 0.2), Color3.fromRGB(52, 56, 50), Enum.Material.DiamondPlate)
	local guns = { "ThornBow", "Blunderbuss", "JellyBeanBlaster", "DartStorm", "GlacierLance", "MoltenCoreRifle" }
	-- two columns x three rows, each gun on its own pair of hooks with a price tag
	for i, id in guns do
		local col = (i - 1) % 2
		local row = math.floor((i - 1) / 2)
		local x, y = if col == 0 then -3.4 else 3.4, 9.2 - row * 2.3
		item(m, id, F * CFrame.new(x, y, 3.75) * CFrame.Angles(0, math.rad(90), 0), 1.15)
		for _, dx in { -1, 1 } do
			deco(m, "Hook", F * CFrame.new(x + dx, y - 0.5, 3.85), Vector3.new(0.15, 0.15, 0.6), STEEL, Enum.Material.Metal)
		end
		local tag = deco(m, "PriceTag", F * CFrame.new(x + 2.6, y - 0.6, 4.05), Vector3.new(0.9, 0.4, 0.05), Color3.fromRGB(30, 32, 28), Enum.Material.SmoothPlastic)
		deco(m, "TagStripe", tag.CFrame * CFrame.new(-0.35, 0, -0.03), Vector3.new(0.12, 0.4, 0.02), ORANGE, Enum.Material.Neon)
	end
	deco(m, "Divider", F * CFrame.new(0, 6.9, 4.0), Vector3.new(0.2, 7, 0.1), ORANGE, Enum.Material.SmoothPlastic)
	-- glass case on the counter with two sidearms
	deco(m, "CaseGlass", F * CFrame.new(2.2, 4.35, -2.9), Vector3.new(4.6, 0.9, 2.2), Color3.fromRGB(170, 200, 210), Enum.Material.Glass, { Transparency = 0.7 })
	deco(m, "CaseFrame", F * CFrame.new(2.2, 4.83, -2.9), Vector3.new(4.7, 0.08, 2.3), STEEL, Enum.Material.Metal)
	item(m, "BambooPopper", F * CFrame.new(1.2, 4.05, -2.9) * CFrame.Angles(0, math.rad(90), math.rad(90)), 1.3)
	item(m, "GumballBouncer", F * CFrame.new(3.2, 4.05, -2.9) * CFrame.Angles(0, math.rad(90), math.rad(90)), 1.3)
	-- ammo crates stacked beside the stand
	for _, s in { -1, 1 } do
		for k = 0, 2 do
			local c = part(m, "AmmoCrate", F * CFrame.new(s * 6, 0.9 + k * 1.25, 1.2 + (k % 2) * 0.3), Vector3.new(2.6, 1.2, 1.7), OLIVE, Enum.Material.Metal)
			deco(m, "Stencil", c.CFrame * CFrame.new(0, 0, -0.86), Vector3.new(1.6, 0.45, 0.04), Color3.fromRGB(230, 190, 60), Enum.Material.SmoothPlastic)
		end
	end
end

-- Shelves of throwables / meds / tools, backpacks on stands, a med cabinet.
themes.Gear = function(m: Model, F: CFrame)
	local rows = {
		{ "Flashbang", "SmokeBomb", "TarGrenade", "Flashbang", "SmokeBomb" },
		{ "MedSyringe", "Bandage", "Adrenaline", "MedSyringe", "Bandage" },
		{ "MotionScanner", "DinoCall", "GrappleHook", "NightVision", "ScentMask" },
	}
	for r, row in rows do
		local y = 1.9 + r * 2.3
		part(m, "Shelf", F * CFrame.new(0, y, 3.6), Vector3.new(13.4, 0.25, 1.6), STEEL, Enum.Material.Metal)
		deco(m, "ShelfLip", F * CFrame.new(0, y + 0.2, 2.82), Vector3.new(13.4, 0.3, 0.08), if r == 2 then Color3.fromRGB(220, 60, 60) else ORANGE, Enum.Material.SmoothPlastic)
		for i, id in row do
			local x = (i - 3) * 2.55
			item(m, id, F * CFrame.new(x, y + 0.75, 3.6) * CFrame.Angles(0, math.rad(90), 0), 1.9)
		end
	end
	for _, s in { -1, 1 } do
		deco(m, "ShelfUpright", F * CFrame.new(s * 6.8, 5.8, 3.6), Vector3.new(0.25, 8.4, 1.6), STEEL, Enum.Material.Metal)
	end
	-- red-cross med kit on the wall
	local kit = deco(m, "MedKit", F * CFrame.new(0, 10.2, 4.1), Vector3.new(1.6, 1.1, 0.4), Color3.fromRGB(235, 235, 228), Enum.Material.SmoothPlastic)
	deco(m, "Cross", kit.CFrame * CFrame.new(0, 0, -0.21), Vector3.new(0.9, 0.25, 0.02), Color3.fromRGB(210, 40, 40), Enum.Material.SmoothPlastic)
	deco(m, "Cross", kit.CFrame * CFrame.new(0, 0, -0.21), Vector3.new(0.25, 0.9, 0.02), Color3.fromRGB(210, 40, 40), Enum.Material.SmoothPlastic)
	-- backpacks on pedestals at the front corners
	for i, id in { "RangerPack", "ExpeditionPack" } do
		local s = if i == 1 then -1 else 1
		part(m, "Pedestal", F * CFrame.new(s * 6.3, 1.4, -2.6), Vector3.new(1.8, 2.8, 1.8), OLIVE_DARK, Enum.Material.Metal)
		deco(m, "PedestalGlow", F * CFrame.new(s * 6.3, 2.85, -2.6), Vector3.new(1.85, 0.1, 1.85), ORANGE, Enum.Material.Neon)
		local ok, pack = pcall(BackpackBuilder.Build, id)
		if ok and pack then
			showcase(m, pack, F * CFrame.new(s * 6.3, 4.2, -2.6) * CFrame.Angles(0, math.pi, 0))
		end
	end
end

-- Tool wall, tyre stack, oil drums.
themes.Garage = function(m: Model, F: CFrame)
	deco(m, "ToolBoard", F * CFrame.new(0, 6.4, 4.2), Vector3.new(13.4, 7.4, 0.2), Color3.fromRGB(60, 66, 56), Enum.Material.DiamondPlate)
	local rng = Random.new(41)
	for i = 0, 9 do
		local x = -5.8 + i * 1.3
		local len = rng:NextNumber(1.6, 2.6)
		deco(m, "Wrench", F * CFrame.new(x, 7.6, 4.0) * CFrame.Angles(0, 0, rng:NextNumber(-0.1, 0.1)), Vector3.new(0.22, len, 0.1), STEEL, Enum.Material.Metal)
		deco(m, "WrenchHead", F * CFrame.new(x, 7.6 + len / 2, 4.0), Vector3.new(0.5, 0.35, 0.12), STEEL, Enum.Material.Metal)
	end
	for i = 0, 3 do
		deco(m, "Screwdriver", F * CFrame.new(-5 + i * 0.9, 4.6, 4.0), Vector3.new(0.12, 1.4, 0.1), STEEL, Enum.Material.Metal)
		deco(m, "Grip", F * CFrame.new(-5 + i * 0.9, 5.4, 4.0), Vector3.new(0.3, 0.7, 0.2), if i % 2 == 0 then Color3.fromRGB(200, 50, 40) else Color3.fromRGB(240, 190, 40), Enum.Material.SmoothPlastic)
	end
	-- hanging tyre
	cyl(m, "WallTyre", F * CFrame.new(3.6, 5.2, 3.6) * CFrame.Angles(0, math.rad(90), 0), 1, 3.2, Color3.fromRGB(28, 28, 30), Enum.Material.Rubber)
	cyl(m, "WallRim", F * CFrame.new(3.6, 5.2, 3.5) * CFrame.Angles(0, math.rad(90), 0), 1.05, 1.8, STEEL, Enum.Material.Metal)
	textPanel(m, F * CFrame.new(0, 9.4, 4.05), Vector3.new(8, 0.9, 0.05), "CHRONOS MOTOR POOL", Color3.fromRGB(240, 190, 40), DARK)
	-- tyre stack + drums
	for k = 0, 3 do
		cyl(m, "Tyre", F * CFrame.new(-6.2, 0.55 + k * 1.05, 1.3) * CFrame.Angles(0, 0, math.rad(90)), 1, 3, Color3.fromRGB(28, 28, 30), Enum.Material.Rubber, { CanCollide = true })
	end
	for k, c in { Color3.fromRGB(190, 60, 40), Color3.fromRGB(50, 90, 140) } do
		local d = cyl(m, "Drum", F * CFrame.new(6.0, 1.6, 0.3 + (k - 1) * 2.2) * CFrame.Angles(0, 0, math.rad(90)), 3.2, 2, c, Enum.Material.Metal, { CanCollide = true })
		deco(m, "DrumBand", d.CFrame, Vector3.new(0.2, 2.05, 2.05), DARK, Enum.Material.Metal, { Shape = Enum.PartType.Cylinder })
	end
	-- jerry can and a socket set on the counter
	deco(m, "SocketCase", F * CFrame.new(2.6, 4.1, -2.9), Vector3.new(2.4, 0.5, 1.3), Color3.fromRGB(190, 40, 30), Enum.Material.Metal)
end

-- Supply crates behind the counter, a glowing ad screen, a register.
themes.Store = function(m: Model, F: CFrame)
	local ad = deco(m, "AdScreen", F * CFrame.new(0, 7.6, 4.2), Vector3.new(9, 4.2, 0.2), Color3.fromRGB(30, 80, 120), Enum.Material.Neon)
	Kit.Sign(ad, Enum.NormalId.Front, "NEW STOCK\nCHRONOS SUPPLY", Color3.fromRGB(150, 220, 255), Color3.fromRGB(14, 34, 52))
	point(ad, 10, 0.8, Color3.fromRGB(120, 200, 255))
	local crate = Color3.fromRGB(120, 98, 62)
	for _, s in { -1, 1 } do
		for k = 0, 2 do
			local size = 2.6 - k * 0.3
			local c = part(m, "Crate", F * CFrame.new(s * 5.6, 0.3 + size / 2 + k * 2.5 - k * 0.15, 3.2), Vector3.new(size, size, size), crate, Enum.Material.WoodPlanks)
			deco(m, "CrateBand", c.CFrame * CFrame.new(0, 0, -size / 2 - 0.02), Vector3.new(size, 0.35, 0.04), ORANGE, Enum.Material.SmoothPlastic)
		end
	end
	-- the register
	part(m, "Register", F * CFrame.new(2.8, 4.25, -2.9), Vector3.new(1.8, 0.7, 1.4), DARK, Enum.Material.Metal)
	deco(m, "RegisterScreen", F * CFrame.new(2.8, 4.9, -2.6) * CFrame.Angles(math.rad(20), 0, 0), Vector3.new(1.4, 0.7, 0.08), Color3.fromRGB(120, 255, 170), Enum.Material.Neon)
	-- credit chips
	for i = 0, 4 do
		cyl(m, "Chip", F * CFrame.new(0.6, 3.95 + i * 0.12, -3.1) * CFrame.Angles(0, 0, math.rad(90)), 0.1, 0.8, Color3.fromRGB(240, 190, 50), Enum.Material.Metal)
	end
end

-- Cork board of contracts with pins and red string.
themes.Quests = function(m: Model, F: CFrame)
	local board = deco(m, "CorkBoard", F * CFrame.new(0, 6.4, 4.2), Vector3.new(12.4, 7, 0.25), Color3.fromRGB(150, 112, 72), Enum.Material.Fabric)
	deco(m, "BoardFrame", board.CFrame * CFrame.new(0, 0, 0.05), Vector3.new(13, 7.6, 0.2), WOOD, Enum.Material.Wood)
	local notes = {
		{ -4.4, 8.4, "BOUNTY\nRAPTOR PACK" }, { -1.4, 8.6, "CAPTURE\nALIVE" }, { 1.8, 8.3, "SURVEY\nCANDY LAND" },
		{ 4.6, 8.5, "WANTED\nALPHA REX" }, { -3.2, 5.1, "ESCORT\nSUPPLY RUN" }, { 0.4, 4.9, "SALVAGE\nOLD MAST" }, { 3.8, 5.2, "NIGHT\nPATROL" },
	}
	local rng = Random.new(7)
	local pins = {}
	for _, n in notes do
		local cf = F * CFrame.new(n[1], n[2], 4.0) * CFrame.Angles(0, 0, rng:NextNumber(-0.12, 0.12))
		local paper = deco(m, "Notice", cf, Vector3.new(2.4, 2.6, 0.05), PAPER, Enum.Material.SmoothPlastic)
		Kit.Sign(paper, Enum.NormalId.Front, n[3], Color3.fromRGB(40, 36, 30), PAPER)
		local pin = deco(m, "Pin", cf * CFrame.new(0, 1.1, -0.1), Vector3.new(0.3, 0.3, 0.3), Color3.fromRGB(220, 40, 40), Enum.Material.Neon, { Shape = Enum.PartType.Ball })
		table.insert(pins, pin.Position)
	end
	for i = 1, #pins - 1, 2 do
		local a, b = pins[i], pins[i + 1]
		Kit.Plank(a, b, 0.06, 0.06, { Name = "String", Color = Color3.fromRGB(200, 30, 30), Material = Enum.Material.Neon, CanCollide = false, CanQuery = false, CanTouch = false, Parent = m })
	end
	-- clipboard + radio on the counter
	deco(m, "Clipboard", F * CFrame.new(2.6, 3.95, -2.9) * CFrame.Angles(math.rad(-90), 0, math.rad(12)), Vector3.new(1.4, 1.9, 0.08), WOOD, Enum.Material.Wood)
	deco(m, "ClipSheet", F * CFrame.new(2.6, 4.0, -2.9) * CFrame.Angles(math.rad(-90), 0, math.rad(12)), Vector3.new(1.2, 1.5, 0.02), PAPER, Enum.Material.SmoothPlastic)
end

-- Radio console with antennas.
themes.Codes = function(m: Model, F: CFrame)
	local set = part(m, "RadioSet", F * CFrame.new(0, 6, 3.6), Vector3.new(8, 4, 1.6), Color3.fromRGB(64, 70, 58), Enum.Material.Metal)
	for i = 0, 5 do
		deco(m, "Dial", set.CFrame * CFrame.new(-3 + i * 1.2, -0.8, -0.85) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(0.2, 0.6, 0.6), DARK, Enum.Material.Metal, { Shape = Enum.PartType.Cylinder })
	end
	local wave = deco(m, "Scope", set.CFrame * CFrame.new(0, 0.7, -0.82), Vector3.new(5, 1.6, 0.05), Color3.fromRGB(60, 255, 140), Enum.Material.Neon)
	Kit.Sign(wave, Enum.NormalId.Front, "~ RECEIVING CODES ~", Color3.fromRGB(80, 255, 150), Color3.fromRGB(10, 30, 18))
	for _, x in { -5.5, 5.5 } do
		Kit.Beam(F * Vector3.new(x, 1, 4), F * Vector3.new(x * 1.1, 10.5, 4), 0.2, { Name = "Antenna", Color = STEEL, Material = Enum.Material.Metal, CanCollide = false, Parent = m })
		local tip = deco(m, "AntennaTip", F * CFrame.new(x * 1.1, 10.6, 4), Vector3.new(0.4, 0.4, 0.4), Color3.fromRGB(255, 60, 40), Enum.Material.Neon, { Shape = Enum.PartType.Ball })
		CollectionService:AddTag(tip, "BlinkingBeacon")
	end
	deco(m, "MorseKey", F * CFrame.new(2.8, 4.0, -2.9), Vector3.new(1.2, 0.3, 0.8), DARK, Enum.Material.Metal)
	deco(m, "Headset", F * CFrame.new(-1.0, 4.05, -2.8), Vector3.new(1.3, 0.4, 0.6), Color3.fromRGB(40, 40, 40), Enum.Material.Rubber)
end

-- World map print on the wall + a glowing terrain table.
themes.Map = function(m: Model, F: CFrame)
	local map = deco(m, "WallMap", F * CFrame.new(0, 6.6, 4.2), Vector3.new(12.4, 7.4, 0.15), Color3.fromRGB(196, 182, 140), Enum.Material.Fabric)
	local zones = {
		{ -3.8, 2, 3.4, 2.4, Color3.fromRGB(70, 130, 60) }, { 0, 2.2, 3.2, 2.2, Color3.fromRGB(150, 90, 60) }, { 3.8, 1.9, 3.4, 2.6, Color3.fromRGB(60, 80, 70) },
		{ -3.6, -1.4, 3.6, 2.6, Color3.fromRGB(110, 100, 70) }, { 0.2, -1.6, 3, 2.4, Color3.fromRGB(90, 140, 90) }, { 3.9, -1.6, 3.2, 2.4, Color3.fromRGB(60, 40, 40) },
	}
	for _, z in zones do
		deco(m, "Zone", map.CFrame * CFrame.new(z[1], z[2], -0.09), Vector3.new(z[3], z[4], 0.02), z[5], Enum.Material.SmoothPlastic)
	end
	Kit.Plank(map.CFrame * Vector3.new(-6, 3.4, -0.12), map.CFrame * Vector3.new(6, -3.4, -0.12), 0.35, 0.03, { Name = "River", Color = Color3.fromRGB(70, 130, 200), Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false, Parent = m })
	for i, p in { Vector2.new(-3, 1.5), Vector2.new(2, -1), Vector2.new(4.5, 2.4), Vector2.new(-4.5, -2) } do
		deco(m, "MapPin", map.CFrame * CFrame.new(p.X, p.Y, -0.25), Vector3.new(0.35, 0.35, 0.35), if i == 1 then ORANGE else Color3.fromRGB(220, 40, 40), Enum.Material.Neon, { Shape = Enum.PartType.Ball })
	end
	-- holo table on the counter
	local holo = deco(m, "Hologram", F * CFrame.new(1.8, 5.2, -2.9) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(2.4, 3, 3), Color3.fromRGB(90, 200, 255), Enum.Material.ForceField, { Shape = Enum.PartType.Cylinder, Transparency = 0.3 })
	point(holo, 10, 1, Color3.fromRGB(90, 200, 255))
	local rng = Random.new(3)
	for _ = 1, 7 do
		local h = rng:NextNumber(0.2, 1.1)
		deco(m, "MiniHill", F * CFrame.new(1.8 + rng:NextNumber(-1.1, 1.1), 3.9 + h / 2, -2.9 + rng:NextNumber(-0.9, 0.9)), Vector3.new(0.7, h, 0.7), Color3.fromRGB(90, 200, 160), Enum.Material.Neon, { Transparency = 0.4 })
	end
end

-- Bookshelves, specimen jars and a skull on a plinth.
themes.Journal = function(m: Model, F: CFrame)
	local rng = Random.new(12)
	local bookColors = { Color3.fromRGB(120, 40, 34), Color3.fromRGB(40, 70, 50), Color3.fromRGB(150, 120, 70), Color3.fromRGB(50, 50, 80), Color3.fromRGB(100, 70, 40) }
	for r = 0, 2 do
		local y = 3 + r * 2.6
		part(m, "BookShelf", F * CFrame.new(0, y, 3.8), Vector3.new(13.4, 0.25, 1.3), WOOD, Enum.Material.Wood)
		local x = -6.3
		while x < 6.2 do
			local w = rng:NextNumber(0.25, 0.5)
			local h = rng:NextNumber(1.3, 2.1)
			deco(m, "Book", F * CFrame.new(x + w / 2, y + 0.12 + h / 2, 3.8) * CFrame.Angles(0, 0, if rng:NextNumber() < 0.08 then 0.3 else 0), Vector3.new(w, h, 1), bookColors[rng:NextInteger(1, #bookColors)], Enum.Material.SmoothPlastic)
			x += w + 0.05
			if rng:NextNumber() < 0.08 then
				x += 1.2
			end
		end
	end
	-- skull on a plinth (right) + amber specimen jars on the counter
	part(m, "Plinth", F * CFrame.new(6.2, 1.5, -2.4), Vector3.new(2, 3, 2), Color3.fromRGB(70, 66, 58), Enum.Material.Marble)
	local bone = Color3.fromRGB(226, 214, 186)
	deco(m, "Skull", F * CFrame.new(6.2, 3.8, -2.4) * CFrame.Angles(0, math.rad(-30), 0), Vector3.new(1.4, 1.3, 2.4), bone, Enum.Material.Limestone)
	deco(m, "Jaw", F * CFrame.new(6.2, 3.25, -2.6) * CFrame.Angles(0, math.rad(-30), 0), Vector3.new(1.2, 0.35, 2.1), bone, Enum.Material.Limestone)
	for i = 0, 2 do
		local jar = cyl(m, "Jar", F * CFrame.new(1.6 + i * 1.3, 4.45, -2.9) * CFrame.Angles(0, 0, math.rad(90)), 1.1, 0.9, Color3.fromRGB(255, 160, 50), Enum.Material.Glass, { Transparency = 0.25 })
		if i == 1 then
			point(jar, 8, 1, Color3.fromRGB(255, 160, 50))
		end
	end
	deco(m, "OpenBook", F * CFrame.new(-0.6, 3.95, -2.9) * CFrame.Angles(0, math.rad(8), 0), Vector3.new(2, 0.12, 1.4), PAPER, Enum.Material.SmoothPlastic)
end

-- Class banners and melee weapons crossed on the wall, a training dummy.
themes.Skills = function(m: Model, F: CFrame)
	local classes = { { "RANGER", Color3.fromRGB(80, 140, 70) }, { "TRAPPER", Color3.fromRGB(190, 120, 50) }, { "MEDIC", Color3.fromRGB(200, 60, 60) }, { "ENGINEER", Color3.fromRGB(70, 120, 190) } }
	for i, c in classes do
		local x = -5.4 + (i - 1) * 3.6
		local banner = deco(m, "Banner", F * CFrame.new(x, 6.4, 4.15), Vector3.new(2.6, 6.4, 0.1), c[2], Enum.Material.Fabric)
		Kit.Sign(banner, Enum.NormalId.Front, c[1], Color3.fromRGB(240, 236, 220), c[2])
		deco(m, "BannerRod", F * CFrame.new(x, 9.75, 4.1), Vector3.new(3, 0.2, 0.2), STEEL, Enum.Material.Metal)
	end
	item(m, "LeafbladeMachete", F * CFrame.new(-1.8, 2.6, 3.9) * CFrame.Angles(0, math.rad(90), math.rad(40)), 1.6)
	item(m, "FrostbiteGreatsword", F * CFrame.new(1.8, 2.6, 3.9) * CFrame.Angles(0, math.rad(90), math.rad(-40)), 1.4)
	-- training dummy at the side
	local d = F * CFrame.new(6.4, 0, -2.2)
	part(m, "DummyPost", d * CFrame.new(0, 2.6, 0), Vector3.new(0.4, 5.2, 0.4), WOOD, Enum.Material.Wood)
	part(m, "DummyBody", d * CFrame.new(0, 3.8, 0), Vector3.new(1.8, 2.6, 1.1), Color3.fromRGB(176, 150, 106), Enum.Material.Fabric)
	deco(m, "DummyHead", d * CFrame.new(0, 5.6, 0), Vector3.new(1.2, 1.2, 1.2), Color3.fromRGB(176, 150, 106), Enum.Material.Fabric, { Shape = Enum.PartType.Ball })
	deco(m, "Target", d * CFrame.new(0, 3.9, -0.56), Vector3.new(1, 1, 0.04), Color3.fromRGB(220, 40, 40), Enum.Material.SmoothPlastic)
	deco(m, "Trophy", F * CFrame.new(2.6, 4.4, -2.9), Vector3.new(0.6, 1, 0.6), Color3.fromRGB(230, 180, 50), Enum.Material.Metal)
end

-- Two embryo tanks and a DNA helix.
themes.GeneLab = function(m: Model, F: CFrame)
	local GREEN = Color3.fromRGB(90, 255, 160)
	for _, s in { -1, 1 } do
		local base = F * CFrame.new(s * 4.6, 0, 3.0)
		part(m, "TankBase", base * CFrame.new(0, 0.8, 0), Vector3.new(3.4, 1.6, 3.4), DARK, Enum.Material.Metal)
		cyl(m, "TankGlass", base * CFrame.new(0, 5, 0) * CFrame.Angles(0, 0, math.rad(90)), 7, 3, Color3.fromRGB(170, 230, 210), Enum.Material.Glass, { Transparency = 0.6 })
		local fluid = cyl(m, "TankFluid", base * CFrame.new(0, 4.6, 0) * CFrame.Angles(0, 0, math.rad(90)), 6, 2.7, GREEN, Enum.Material.Neon, { Transparency = 0.55 })
		point(fluid, 12, 1.2, GREEN)
		part(m, "TankCap", base * CFrame.new(0, 8.8, 0), Vector3.new(3.4, 0.8, 3.4), DARK, Enum.Material.Metal)
		deco(m, "Embryo", base * CFrame.new(0, 4.8, 0), Vector3.new(1.2, 1.4, 0.9), Color3.fromRGB(150, 110, 80), Enum.Material.SmoothPlastic, { Shape = Enum.PartType.Ball })
		deco(m, "Tail", base * CFrame.new(0.4, 4.2, 0) * CFrame.Angles(0, 0, 0.8), Vector3.new(0.3, 1, 0.3), Color3.fromRGB(150, 110, 80), Enum.Material.SmoothPlastic)
	end
	-- DNA helix in the middle
	for i = 0, 15 do
		local a = i * 0.55
		local y = 2.2 + i * 0.48
		for _, ph in { 0, math.pi } do
			deco(m, "Helix", F * CFrame.new(math.cos(a + ph) * 0.9, y, 3.4 + math.sin(a + ph) * 0.5), Vector3.new(0.35, 0.35, 0.35), if ph == 0 then GREEN else Color3.fromRGB(150, 120, 255), Enum.Material.Neon, { Shape = Enum.PartType.Ball })
		end
		if i % 2 == 0 then
			deco(m, "Rung", F * CFrame.new(0, y, 3.4) * CFrame.Angles(0, -a, 0), Vector3.new(1.8, 0.08, 0.08), Color3.fromRGB(200, 220, 210), Enum.Material.Neon)
		end
	end
	-- microscope on the counter
	deco(m, "ScopeBase", F * CFrame.new(2.6, 3.98, -2.9), Vector3.new(1, 0.25, 1.2), DARK, Enum.Material.Metal)
	deco(m, "ScopeArm", F * CFrame.new(2.6, 4.6, -2.6) * CFrame.Angles(math.rad(20), 0, 0), Vector3.new(0.3, 1.3, 0.3), STEEL, Enum.Material.Metal)
	deco(m, "ScopeTube", F * CFrame.new(2.6, 5.2, -2.9) * CFrame.Angles(math.rad(-25), 0, 0), Vector3.new(0.35, 1, 0.35), DARK, Enum.Material.Metal)
end

-- Amber jars on shelves, fossil skulls, a hanging scale.
themes.Trader = function(m: Model, F: CFrame)
	local AMBER = Color3.fromRGB(255, 150, 40)
	for r = 0, 1 do
		local y = 4.6 + r * 2.8
		part(m, "Shelf", F * CFrame.new(0, y, 3.8), Vector3.new(13.4, 0.25, 1.3), WOOD, Enum.Material.Wood)
		for i = 0, 6 do
			local h = 0.9 + (i % 3) * 0.3
			local jar = cyl(m, "AmberJar", F * CFrame.new(-5.4 + i * 1.8, y + 0.12 + h / 2, 3.8) * CFrame.Angles(0, 0, math.rad(90)), h, 0.9, AMBER, Enum.Material.Glass, { Transparency = 0.15 })
			if i == 3 then
				point(jar, 10, 1.1, AMBER)
			end
		end
	end
	local bone = Color3.fromRGB(226, 214, 186)
	deco(m, "FossilSkull", F * CFrame.new(-4.2, 9.6, 3.9) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(1.6, 1.4, 3), bone, Enum.Material.Limestone)
	deco(m, "FossilClaw", F * CFrame.new(4.2, 9.6, 3.9) * CFrame.Angles(0, 0, 0.6), Vector3.new(0.5, 2.2, 0.5), bone, Enum.Material.Limestone)
	-- scale on the counter
	deco(m, "ScalePost", F * CFrame.new(2.6, 4.6, -2.9), Vector3.new(0.2, 1.6, 0.2), Color3.fromRGB(190, 160, 80), Enum.Material.Metal)
	deco(m, "ScaleBeam", F * CFrame.new(2.6, 5.4, -2.9), Vector3.new(2.2, 0.12, 0.12), Color3.fromRGB(190, 160, 80), Enum.Material.Metal)
	for _, s in { -1, 1 } do
		cyl(m, "ScalePan", F * CFrame.new(2.6 + s * 1, 4.6, -2.9) * CFrame.Angles(0, 0, math.rad(90)), 0.08, 0.9, Color3.fromRGB(190, 160, 80), Enum.Material.Metal)
	end
	deco(m, "AmberChunk", F * CFrame.new(1.6, 4.75, -2.9) * CFrame.Angles(0.4, 0.3, 0.2), Vector3.new(0.5, 0.4, 0.4), AMBER, Enum.Material.Glass, { Transparency = 0.1 })
end

-- Crafting station (v94): a tool pegboard, a glowing forge, an anvil on the counter, bins of
-- scrap / bones / hides, and an armour dummy wearing a crafted chest plate.
themes.Crafting = function(m: Model, F: CFrame)
	local INDIGO = Color3.fromRGB(130, 140, 255)
	local BONE = Color3.fromRGB(232, 222, 196)
	-- pegboard with hammers, saws and tongs
	deco(m, "ToolBoard", F * CFrame.new(-1.5, 6.6, 4.2), Vector3.new(10, 6.4, 0.2), Color3.fromRGB(150, 110, 70), Enum.Material.WoodPlanks)
	local rng = Random.new(77)
	for i = 0, 6 do
		local x = -5.6 + i * 1.35
		local len = rng:NextNumber(1.4, 2.3)
		deco(m, "Handle", F * CFrame.new(x, 7.2, 4.0) * CFrame.Angles(0, 0, rng:NextNumber(-0.12, 0.12)), Vector3.new(0.22, len, 0.14), WOOD, Enum.Material.Wood)
		deco(m, "Head", F * CFrame.new(x, 7.2 + len / 2, 4.0), Vector3.new(if i % 2 == 0 then 0.9 else 0.5, 0.4, 0.2), STEEL, Enum.Material.Metal)
	end
	for i = 0, 2 do
		local saw = deco(m, "Saw", F * CFrame.new(-4.6 + i * 3, 4.6, 4.05), Vector3.new(2.2, 0.7, 0.06), Color3.fromRGB(190, 196, 204), Enum.Material.Metal)
		deco(m, "SawGrip", saw.CFrame * CFrame.new(1.25, 0, 0), Vector3.new(0.4, 0.7, 0.16), Color3.fromRGB(200, 60, 40), Enum.Material.SmoothPlastic)
	end
	-- forge in the right back corner: stone box, glowing coals, chimney
	local forge = part(m, "Forge", F * CFrame.new(5.2, 1.8, 3.2), Vector3.new(3.6, 3.6, 2.6), Color3.fromRGB(90, 84, 80), Enum.Material.Cobblestone)
	local coals = deco(m, "Coals", forge.CFrame * CFrame.new(0, 1.0, -1.32), Vector3.new(2.4, 1.2, 0.1), Color3.fromRGB(255, 110, 30), Enum.Material.Neon)
	point(coals, 14, 2, Color3.fromRGB(255, 140, 60))
	deco(m, "Chimney", F * CFrame.new(5.2, 6.6, 3.8), Vector3.new(1.6, 6, 1.4), Color3.fromRGB(70, 66, 64), Enum.Material.Cobblestone)
	-- forge flames licking out of the coal mouth, and smoke from the chimney
	VfxEmitters.Fire(coals, 0.8, nil, { NoSmoke = true, Offset = Vector3.new(0, -0.3, -0.2) })
	local chimneyTop = deco(m, "ChimneyTop", F * CFrame.new(5.2, 9.7, 3.8), Vector3.new(1.2, 0.2, 1.0), DARK, Enum.Material.Metal)
	VfxEmitters.Smoke(chimneyTop, 0.8, Color3.fromRGB(95, 92, 90), 0.25, { Rate = 0.8 })
	-- anvil + hammer on the counter
	local anvil = deco(m, "Anvil", F * CFrame.new(2.4, 4.35, -2.9), Vector3.new(1.8, 0.7, 0.9), Color3.fromRGB(70, 74, 82), Enum.Material.Metal)
	deco(m, "AnvilHorn", anvil.CFrame * CFrame.new(-1.15, 0.15, 0), Vector3.new(0.7, 0.35, 0.5), Color3.fromRGB(70, 74, 82), Enum.Material.Metal)
	deco(m, "AnvilFoot", anvil.CFrame * CFrame.new(0, -0.45, 0), Vector3.new(1.0, 0.3, 0.8), Color3.fromRGB(56, 58, 64), Enum.Material.Metal)
	deco(m, "Hammer", F * CFrame.new(2.6, 4.85, -2.6) * CFrame.Angles(0, 0.5, math.rad(90)), Vector3.new(0.2, 1.4, 0.2), WOOD, Enum.Material.Wood)
	deco(m, "HammerHead", F * CFrame.new(3.3, 4.85, -2.25) * CFrame.Angles(0, 0.5, 0), Vector3.new(0.45, 0.4, 0.8), STEEL, Enum.Material.Metal)
	-- material bins at the front corners: scrap, bones, hides (what you bring here)
	local bins = {
		{ "SCRAP", Color3.fromRGB(150, 156, 166), Enum.Material.CorrodedMetal },
		{ "BONES", BONE, Enum.Material.Limestone },
	}
	for i, b in bins do
		local s = if i == 1 then -1 else 1
		local c = F * CFrame.new(s * 6.3, 0, -2.6)
		part(m, "Bin", c * CFrame.new(0, 1.2, 0), Vector3.new(2.2, 2.4, 2.2), Color3.fromRGB(110, 80, 50), Enum.Material.WoodPlanks)
		for k = 0, 4 do
			deco(m, "BinPile", c * CFrame.new(rng:NextNumber(-0.6, 0.6), 2.5 + k * 0.08, rng:NextNumber(-0.6, 0.6)) * CFrame.Angles(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)), Vector3.new(0.9, 0.35, 0.45), b[2], b[3])
		end
		local tag = deco(m, "BinTag", c * CFrame.new(0, 1.5, -1.12), Vector3.new(1.8, 0.6, 0.05), DARK, Enum.Material.SmoothPlastic)
		Kit.Sign(tag, Enum.NormalId.Front, b[1], INDIGO, DARK)
	end
	-- armour dummy wearing a crafted Bone Plate, on the left of the back wall
	local d = F * CFrame.new(-5.6, 0, 2.6)
	part(m, "DummyStand", d * CFrame.new(0, 0.3, 0), Vector3.new(1.6, 0.6, 1.6), DARK, Enum.Material.Metal)
	deco(m, "DummyPole", d * CFrame.new(0, 2.2, 0), Vector3.new(0.3, 3.4, 0.3), STEEL, Enum.Material.Metal)
	local torso = deco(m, "DummyTorso", d * CFrame.new(0, 4.6, 0) * CFrame.Angles(0, math.pi, 0), Vector3.new(2, 2, 1), Color3.fromRGB(176, 150, 106), Enum.Material.Fabric)
	deco(m, "DummyHead", d * CFrame.new(0, 6.1, 0), Vector3.new(1.1, 1.1, 1.1), Color3.fromRGB(176, 150, 106), Enum.Material.Fabric, { Shape = Enum.PartType.Ball })
	local okArmor, plate = pcall(function()
		return require(ReplicatedStorage.Shared.Modules.ArmorModels).Build("BonePlate")
	end)
	if okArmor and plate then
		showcase(m, plate, torso.CFrame)
	end
	-- fossil bones leaning on the counter + a fern pot, for a bit of jungle charm
	deco(m, "FossilBone", F * CFrame.new(-6.9, 2.2, -4.4) * CFrame.Angles(0.25, 0, 0.3), Vector3.new(0.5, 3.4, 0.5), BONE, Enum.Material.Limestone)
	deco(m, "FossilKnob", F * CFrame.new(-6.4, 3.8, -4.0), Vector3.new(0.9, 0.7, 0.7), BONE, Enum.Material.Limestone, { Shape = Enum.PartType.Ball })
end

-- v140 Time Machine (the Rebirth app): a big blocky clock on a chrono-blue wall between two glowing
-- time coils, an hourglass on the counter. Neon only, no lights (the stand skips its spot light too).
themes.Rebirth = function(m: Model, F: CFrame)
	local CYAN = Color3.fromRGB(70, 235, 255)
	local GOLD = Color3.fromRGB(255, 205, 80)
	local NAVY = Color3.fromRGB(28, 36, 70)
	local FACE = Color3.fromRGB(242, 236, 220)
	-- the clock: rows of blocks make a round gold rim and a cream face
	local C = F * CFrame.new(0, 6.5, 4.15)
	local R, r, cell = 3.3, 2.75, 0.55
	local rows = math.floor(R / cell)
	for i = -rows, rows do
		local y = i * cell
		local outer = math.sqrt(math.max(R * R - y * y, 0))
		local inner = math.sqrt(math.max(r * r - y * y, 0))
		outer = math.floor(outer / cell + 0.5) * cell
		inner = math.floor(inner / cell + 0.5) * cell
		if outer > 0 then
			if inner > 0 then
				deco(m, "ClockFace", C * CFrame.new(0, y, -0.05), Vector3.new(inner * 2, cell, 0.3), FACE, PLASTIC)
				for _, s in { -1, 1 } do
					deco(m, "ClockRim", C * CFrame.new(s * (inner + outer) / 2, y, -0.1), Vector3.new(outer - inner, cell, 0.5), GOLD, PLASTIC)
				end
			else
				deco(m, "ClockRim", C * CFrame.new(0, y, -0.1), Vector3.new(outer * 2, cell, 0.5), GOLD, PLASTIC)
			end
		end
	end
	-- hour marks, hands (the minute hand glows) and the pin
	for k = 0, 11 do
		local big = k % 3 == 0
		deco(m, "ClockTick", C * CFrame.Angles(0, 0, -k * math.pi / 6) * CFrame.new(0, 2.25, -0.25), Vector3.new(if big then 0.4 else 0.25, if big then 0.7 else 0.4, 0.1), if big then NAVY else Color3.fromRGB(120, 120, 140), Enum.Material.SmoothPlastic)
	end
	deco(m, "HourHand", C * CFrame.Angles(0, 0, math.rad(60)) * CFrame.new(0, 0.75, -0.32), Vector3.new(0.4, 1.5, 0.1), NAVY, Enum.Material.SmoothPlastic)
	deco(m, "MinuteHand", C * CFrame.Angles(0, 0, math.rad(-10)) * CFrame.new(0, 1.05, -0.36), Vector3.new(0.3, 2.1, 0.1), CYAN, Enum.Material.Neon)
	deco(m, "ClockPin", C * CFrame.new(0, 0, -0.4), Vector3.new(0.55, 0.55, 0.15), GOLD, Enum.Material.SmoothPlastic)
	-- two time coils: dark base, see-through tube with a glowing core, gold bands, cap
	for _, s in { -1, 1 } do
		local B = F * CFrame.new(s * 5.4, 0, 2.9)
		part(m, "CoilBase", B * CFrame.new(0, 0.8, 0), Vector3.new(2.6, 1.6, 2.6), NAVY, PLASTIC)
		deco(m, "CoilGlass", B * CFrame.new(0, 4.6, 0), Vector3.new(2, 6, 2), Color3.fromRGB(170, 225, 240), Enum.Material.Glass, { Transparency = 0.8 })
		deco(m, "CoilCore", B * CFrame.new(0, 4.6, 0), Vector3.new(0.9, 5.8, 0.9), CYAN, Enum.Material.Neon)
		for _, y in { 2.4, 4.6, 6.8 } do
			deco(m, "CoilBand", B * CFrame.new(0, y, 0), Vector3.new(2.3, 0.35, 2.3), GOLD, PLASTIC)
		end
		part(m, "CoilCap", B * CFrame.new(0, 7.9, 0), Vector3.new(2.6, 0.8, 2.6), NAVY, PLASTIC)
		deco(m, "CoilTip", B * CFrame.new(0, 8.6, 0), Vector3.new(0.8, 0.6, 0.8), CYAN, Enum.Material.Neon)
	end
	-- an hourglass on the counter
	local H = F * CFrame.new(2.8, 3.9, -2.9)
	for _, y in { 0.1, 1.9 } do
		deco(m, "HourglassPlate", H * CFrame.new(0, y, 0), Vector3.new(1.3, 0.2, 1.3), GOLD, Enum.Material.SmoothPlastic)
	end
	for _, q in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		deco(m, "HourglassPost", H * CFrame.new(q[1] * 0.5, 1, q[2] * 0.5), Vector3.new(0.14, 1.7, 0.14), GOLD, Enum.Material.SmoothPlastic)
	end
	deco(m, "HourglassGlass", H * CFrame.new(0, 0.6, 0), Vector3.new(0.8, 0.8, 0.8), Color3.fromRGB(200, 235, 245), Enum.Material.Glass, { Transparency = 0.5 })
	deco(m, "HourglassGlass", H * CFrame.new(0, 1.4, 0), Vector3.new(0.8, 0.8, 0.8), Color3.fromRGB(200, 235, 245), Enum.Material.Glass, { Transparency = 0.5 })
	deco(m, "HourglassSand", H * CFrame.new(0, 0.45, 0), Vector3.new(0.6, 0.4, 0.6), Color3.fromRGB(240, 200, 110), Enum.Material.SmoothPlastic)
	deco(m, "HourglassSand", H * CFrame.new(0, 1.25, 0), Vector3.new(0.4, 0.25, 0.4), Color3.fromRGB(240, 200, 110), Enum.Material.SmoothPlastic)
end

local ACCENTS = {
	Rebirth = Color3.fromRGB(70, 235, 255),
	Crafting = Color3.fromRGB(130, 140, 255),
	GeneLab = Color3.fromRGB(90, 255, 160),
	Map = Color3.fromRGB(90, 200, 255),
	Codes = Color3.fromRGB(80, 255, 150),
	Trader = Color3.fromRGB(255, 160, 50),
}

-- v157: lighter dressing for the biome camps (a camp has three stands; phones): two guns, one shelf of
-- gear and a backpack instead of the base's full walls of items. Opts.Light picks these.
local lightThemes = {}
lightThemes.Armory = function(m: Model, F: CFrame)
	deco(m, "Pegboard", F * CFrame.new(0, 6.8, 4.2), Vector3.new(10.6, 6, 0.2), Color3.fromRGB(70, 76, 64), PLASTIC)
	for i, id in { "ThornBow", "Blunderbuss" } do
		item(m, id, F * CFrame.new(0, 8.4 - (i - 1) * 2.8, 3.75) * CFrame.Angles(0, math.rad(90), 0), 1.3)
	end
	for _, s in { -1, 1 } do
		local c = part(m, "AmmoCrate", F * CFrame.new(s * 6, 0.9, 1.2), Vector3.new(2.6, 1.2, 1.7), OLIVE, PLASTIC)
		deco(m, "Stencil", c.CFrame * CFrame.new(0, 0, -0.86), Vector3.new(1.6, 0.45, 0.04), Color3.fromRGB(230, 190, 60), Enum.Material.SmoothPlastic)
	end
end
lightThemes.Gear = function(m: Model, F: CFrame)
	part(m, "Shelf", F * CFrame.new(0, 6.4, 3.6), Vector3.new(11, 0.3, 1.6), PLANK_DARK, PLASTIC)
	for i, id in { "Bandage", "MedSyringe", "Flashbang", "SmokeBomb" } do
		item(m, id, F * CFrame.new((i - 2.5) * 2.6, 7.15, 3.6) * CFrame.Angles(0, math.rad(90), 0), 1.9)
	end
	local kit = deco(m, "MedKit", F * CFrame.new(0, 9.6, 4.1), Vector3.new(1.6, 1.1, 0.4), Color3.fromRGB(235, 235, 228), Enum.Material.SmoothPlastic)
	deco(m, "Cross", kit.CFrame * CFrame.new(0, 0, -0.21), Vector3.new(0.9, 0.25, 0.02), Color3.fromRGB(210, 40, 40), Enum.Material.SmoothPlastic)
	deco(m, "Cross", kit.CFrame * CFrame.new(0, 0, -0.21), Vector3.new(0.25, 0.9, 0.02), Color3.fromRGB(210, 40, 40), Enum.Material.SmoothPlastic)
	part(m, "Pedestal", F * CFrame.new(6.3, 1.4, -2.6), Vector3.new(1.8, 2.8, 1.8), OLIVE_DARK, PLASTIC)
	local ok, pack = pcall(BackpackBuilder.Build, "RangerPack")
	if ok and pack then
		showcase(m, pack, F * CFrame.new(6.3, 4.2, -2.6) * CFrame.Angles(0, math.pi, 0))
	end
end

-- v130: turn a finished stand into the blocky voxel look. Round parts become blocks, metal / wood /
-- fabric / marble become Plastic (studs on top of big level parts), hologram force fields become
-- see-through Neon, and every label uses the round cartoon font. Showcased item models and the
-- blinking antenna tips keep their look.
local function blockify(m: Model)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local a, skip = d.Parent, CollectionService:HasTag(d, "BlinkingBeacon")
			while a and a ~= m and not skip do
				skip = a:GetAttribute("Showcase") == true
				a = a.Parent
			end
			if not skip then
				if d:IsA("Part") and d.Shape ~= Enum.PartType.Block then
					d.Shape = Enum.PartType.Block
				end
				local mat = d.Material
				if mat == Enum.Material.ForceField then
					d.Material = Enum.Material.Neon
					d.Transparency = math.max(d.Transparency, 0.55)
				elseif mat ~= Enum.Material.Neon and mat ~= Enum.Material.Glass then
					local s = d.Size
					local big = math.min(s.X, s.Z) >= 0.9 and s.X * s.Z >= 2 and d.CFrame.UpVector.Y > 0.95
					d.Material = if big then PLASTIC else Enum.Material.SmoothPlastic
					d.TopSurface = if big then Enum.SurfaceType.Studs else Enum.SurfaceType.Smooth
				end
			end
		elseif d:IsA("TextLabel") then
			local a, skip = d.Parent, false
			while a and a ~= m and not skip do
				skip = a:GetAttribute("Showcase") == true
				a = a.Parent
			end
			if not skip then
				d.Font = Enum.Font.FredokaOne
			end
		end
	end
end

function Stands.Build(parent: Instance, app: string, origin: Vector3, facing: Vector3, label: string, extra: { [string]: any }?): Model
	local f = Vector3.new(facing.X, 0, facing.Z).Unit
	local F = CFrame.lookAt(origin, origin + f)
	local opts: { [string]: any } = { Accent = ACCENTS[app] }
	if app == "Trader" or app == "Journal" or app == "Crafting" then
		opts.Top = WOOD
		opts.Counter = Color3.fromRGB(86, 66, 46)
	elseif app == "Rebirth" then
		-- chrono-blue boards and counter, no spot light, no lanterns (mobile: no new lights)
		opts.Wall = Color3.fromRGB(58, 76, 150)
		opts.Wall2 = Color3.fromRGB(44, 56, 112)
		opts.Counter = Color3.fromRGB(40, 50, 96)
		opts.Top = Color3.fromRGB(255, 205, 80)
		opts.NoLight = true
		opts.NoLanterns = true
	end
	for k, v in extra or {} do -- (v157: e.g. the camps turn the spot light off; their stall lantern lights it)
		opts[k] = v
	end
	local m = shell(parent, app, F, label, opts)
	local theme = if opts.Light and lightThemes[app] then lightThemes[app] else themes[app]
	if theme then
		theme(m, F)
	end
	blockify(m)
	return m
end

-- v157: the same voxel shell for a counter that is not a tablet app (the cave Pickaxe Stands, the
-- Fishing Huts). No Terminal tag / App attribute: the caller names, words and tags the prompt.
-- F: frame at the deck (-z = toward the customer). decorate(m, F) dresses the back wall.
-- Returns the stand model (PrimaryPart = the counter) and its prompt.
function Stands.Custom(parent: Instance, name: string, F: CFrame, label: string, opts: { [string]: any }?, decorate: ((Model, CFrame) -> ())?): (Model, ProximityPrompt)
	local m = shell(parent, "Custom", F, label, opts)
	m.Name = name
	m:SetAttribute("App", nil)
	CollectionService:RemoveTag(m, "Terminal")
	if decorate then
		decorate(m, F)
	end
	blockify(m)
	local prompt = (m.PrimaryPart :: BasePart):FindFirstChildOfClass("ProximityPrompt") :: ProximityPrompt
	return m, prompt
end
Stands.Lantern = lantern
Stands.CartoonText = cartoonText
Stands.Blockify = blockify

-- Origin for a stand whose back sits against a wall: wallInner is a point on the wall's inner
-- face, inward points into the room.
function Stands.AgainstWall(wallInner: Vector3, inward: Vector3): (Vector3, Vector3)
	local f = Vector3.new(inward.X, 0, inward.Z).Unit
	return wallInner + f * (Stands.Depth + 0.1), f
end

return Stands
