-- FishingBuilder (v107): the two Fishing Huts (Config.Fishing.Spots).
--   River  a big blue bait shop on stilts on the Riverbend bank, red-and-white striped roof, a
--          giant jumping fish on the sign, rods on the wall, and a long dock out over the river.
--   Lava   the same shop in basalt and obsidian on the Magma Fields lava lake, glowing trim, and a
--          stone jetty out over the lava (fishing there needs a HEATPROOF rod).
-- Gameplay contract: the counter part has tag "FishingHut" and a ProximityPrompt named
-- "FishingShop" (FishingShopUI opens on it; FishingService checks the tag for Buy / Sell / Craft).
--
--   FishingBuilder.Build(world)   builds world.Fishing (and clears plants out of the way)
--   FishingBuilder.Reserve()      reserves the footprints so no props grow there

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)
local Fishing = require(ReplicatedStorage.Shared.Config.Fishing)
local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local ItemModels = require(ReplicatedStorage.Shared.Modules.ItemModels)

local FishingBuilder = {}

local FONT = Font.fromEnum(Enum.Font.FredokaOne)
local WARM = Color3.fromRGB(255, 214, 150)
local SHOP_SCALE = 1.3

local THEMES = {
	River = {
		Wall = Color3.fromRGB(60, 140, 190),
		Trim = Color3.fromRGB(245, 240, 225),
		Floor = Color3.fromRGB(150, 110, 70),
		Post = Color3.fromRGB(105, 75, 48),
		RoofA = Color3.fromRGB(215, 55, 50),
		RoofB = Color3.fromRGB(245, 240, 230),
		RoofMat = Enum.Material.SmoothPlastic,
		WallMat = Enum.Material.SmoothPlastic,
		FloorMat = Enum.Material.WoodPlanks,
		SignBg = Color3.fromRGB(30, 95, 150),
		SignText = Color3.fromRGB(255, 255, 255),
		SignStroke = Color3.fromRGB(20, 40, 70),
		Fish = Color3.fromRGB(250, 170, 40),
		FishFin = Color3.fromRGB(240, 110, 40),
		FishMat = Enum.Material.SmoothPlastic,
		Light = WARM,
		Title = "FISHING HUT",
		DockSign = "FISHING SPOT\nface the water, press B",
	},
	Lava = {
		Wall = Color3.fromRGB(58, 52, 56),
		Trim = Color3.fromRGB(255, 120, 30),
		Floor = Color3.fromRGB(70, 62, 60),
		Post = Color3.fromRGB(35, 30, 34),
		RoofA = Color3.fromRGB(40, 36, 42),
		RoofB = Color3.fromRGB(255, 110, 25),
		RoofMat = Enum.Material.Slate,
		WallMat = Enum.Material.Basalt,
		FloorMat = Enum.Material.Basalt,
		SignBg = Color3.fromRGB(45, 20, 15),
		SignText = Color3.fromRGB(255, 190, 60),
		SignStroke = Color3.fromRGB(120, 30, 10),
		Fish = Color3.fromRGB(255, 90, 30),
		FishFin = Color3.fromRGB(255, 200, 60),
		FishMat = Enum.Material.Neon,
		Light = Color3.fromRGB(255, 150, 70),
		Title = "LAVA FISHING",
		DockSign = "LAVA FISHING\nHEATPROOF rod needed",
	},
}

local function part(parent: Instance, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material, extra: { [string]: any }?): BasePart
	local props: { [string]: any } = { Name = "Part", CFrame = cf, Size = size, Color = color, Material = material, Parent = parent, CastShadow = size.Magnitude > 3 }
	for k, v in extra or {} do
		props[k] = v
	end
	return Kit.Part(props)
end

local function deco(parent: Instance, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material, extra: { [string]: any }?): BasePart
	local e = extra or {}
	e.CanCollide = false
	e.CanQuery = false
	e.CanTouch = false
	return part(parent, cf, size, color, material, e)
end

-- v157 voxel look: what used to be balls and cylinders are blocks now
local function ball(parent: Instance, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material): BasePart
	return deco(parent, cf, size, color, material)
end

local function cyl(parent: Instance, cf: CFrame, length: number, diameter: number, color: Color3, material: Enum.Material, solid: boolean?): BasePart
	local f = if solid then part else deco
	return f(parent, cf, Vector3.new(length, diameter, diameter), color, material)
end

local function light(p: BasePart, range: number, brightness: number, color: Color3)
	local l = Instance.new("PointLight")
	l.Range = range
	l.Brightness = brightness
	l.Color = color
	l.Shadows = false
	l.Parent = p
end

-- A big chunky sign: one SurfaceGui per face, round cartoon font with a dark outline.
local function bigSign(p: BasePart, faces: { Enum.NormalId }, text: string, fg: Color3, bg: Color3, stroke: Color3)
	for _, face in faces do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0.15
		gui.Parent = p
		local frame = Instance.new("Frame")
		frame.Size = UDim2.fromScale(1, 1)
		frame.BackgroundColor3 = bg
		frame.Parent = gui
		local s = Instance.new("UIStroke")
		s.Thickness = 10
		s.Color = stroke
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Parent = frame
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromScale(0.04, 0.08)
		label.Size = UDim2.fromScale(0.92, 0.84)
		label.FontFace = FONT
		label.Text = text
		label.TextColor3 = fg
		label.TextScaled = true
		label.TextWrapped = true
		label.Parent = frame
		local ts = Instance.new("UIStroke")
		ts.Thickness = 5
		ts.Color = stroke
		ts.Parent = label
	end
end

-- v157: a blocky fish (stepped body, belly, fan tail, stepped fin, square eyes). cf: centre, the fish
-- looks along +X.
local function fish(parent: Instance, cf: CFrame, length: number, body: Color3, fin: Color3, material: Enum.Material)
	local m = Kit.Model("Fish", parent)
	local L = length
	local belly = body:Lerp(Color3.new(1, 1, 1), 0.45)
	deco(m, cf, Vector3.new(L * 0.5, L * 0.42, L * 0.24), body, material)
	deco(m, cf * CFrame.new(L * 0.31, -L * 0.02, 0), Vector3.new(L * 0.14, L * 0.3, L * 0.2), body, material) -- head
	deco(m, cf * CFrame.new(-L * 0.31, 0.01 * L, 0), Vector3.new(L * 0.14, L * 0.26, L * 0.18), body, material) -- tail stock
	deco(m, cf * CFrame.new(L * 0.02, -L * 0.15, 0), Vector3.new(L * 0.46, L * 0.13, L * 0.25), belly, material)
	-- fan tail: two stepped blocks
	deco(m, cf * CFrame.new(-L * 0.42, 0, 0), Vector3.new(L * 0.08, L * 0.22, L * 0.06), fin, material)
	deco(m, cf * CFrame.new(-L * 0.5, 0, 0), Vector3.new(L * 0.1, L * 0.46, L * 0.06), fin, material)
	-- stepped dorsal fin + side fins
	deco(m, cf * CFrame.new(-L * 0.02, L * 0.25, 0), Vector3.new(L * 0.28, L * 0.08, L * 0.05), fin, material)
	deco(m, cf * CFrame.new(-L * 0.07, L * 0.32, 0), Vector3.new(L * 0.14, L * 0.07, L * 0.05), fin, material)
	for _, s in { -1, 1 } do
		deco(m, cf * CFrame.new(L * 0.08, -L * 0.08, s * L * 0.14), Vector3.new(L * 0.14, L * 0.05, L * 0.04), fin, material)
		-- eyes: a white square with a dark pupil
		deco(m, cf * CFrame.new(L * 0.31, L * 0.05, s * L * 0.105), Vector3.new(L * 0.09, L * 0.09, L * 0.02), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
		deco(m, cf * CFrame.new(L * 0.325, L * 0.05, s * L * 0.118), Vector3.new(L * 0.045, L * 0.055, L * 0.02), Color3.fromRGB(20, 20, 25), Enum.Material.SmoothPlastic)
	end
	-- mouth
	deco(m, cf * CFrame.new(L * 0.385, -L * 0.05, 0), Vector3.new(L * 0.02, L * 0.05, L * 0.1), Color3.fromRGB(120, 40, 30), Enum.Material.SmoothPlastic)
	return m
end

-- v157: the base's block lantern on a square post
local function lantern(parent: Instance, base: CFrame, height: number, t)
	part(parent, base * CFrame.new(0, 0.5, 0), Vector3.new(1.4, 1, 1.4), t.Post, Enum.Material.SmoothPlastic)
	part(parent, base * CFrame.new(0, height / 2, 0), Vector3.new(0.7, height, 0.7), t.Post, Enum.Material.SmoothPlastic)
	local Stands = require(script.Parent.Stands)
	local before = {}
	for _, c in parent:GetChildren() do
		before[c] = true
	end
	Stands.Lantern(parent, base * CFrame.new(0, height, 0), 0.9, t.Light)
	for _, c in parent:GetChildren() do
		if not before[c] and c.Name == "LanternGlow" and c:IsA("BasePart") then
			light(c, 18, 1.4, t.Light)
		end
	end
end

local function item(parent: Instance, id: string, cf: CFrame, scale: number?)
	local ok, model = pcall(ItemModels.Build, id)
	if not ok or not model then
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
		end
	end
	model:PivotTo(cf)
	model:SetAttribute("Showcase", true) -- (keeps its own look in the blocky pass)
	model.Parent = parent
end

-- Removes plants (and only plants) that would poke through the hut or the dock.
local function clearPlants(F: CFrame, halfX: number, minZ: number, maxZ: number)
	local veg = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Vegetation")
	if not veg then
		return 0
	end
	local n = 0
	local function check(inst: Instance)
		local pos = if inst:IsA("Model") then inst:GetPivot().Position elseif inst:IsA("BasePart") then inst.Position else nil
		if not pos then
			return false
		end
		local l = F:PointToObjectSpace(pos)
		if math.abs(l.X) < halfX and l.Z > minZ and l.Z < maxZ then
			inst:Destroy()
			n += 1
			return true
		end
		return false
	end
	local function walk(folder: Instance)
		for _, c in folder:GetChildren() do
			if c:IsA("Folder") then
				walk(c)
			else
				check(c)
			end
		end
	end
	walk(veg)
	return n
end

local function buildHut(parent: Instance, spot)
	local t = THEMES[spot.Id]
	local gx, gz = spot.Pos.X, spot.Pos.Y
	local dir = Vector3.new(spot.Facing.X, 0, spot.Facing.Y).Unit
	-- v110: the floor sits just above the HIGHEST ground under the whole deck + shop (scaled) and the
	-- dock, so no hill pokes through the planks; the stilts and posts reach down to the ground.
	local flat = CFrame.lookAt(Vector3.new(gx, 0, gz), Vector3.new(gx, 0, gz) + dir)
	local top = -math.huge
	for x = -13 * SHOP_SCALE, 13 * SHOP_SCALE, 3 do
		for z = -11 * SHOP_SCALE, 12 * SHOP_SCALE, 3 do
			local p = flat * CFrame.new(x, 0, z)
			top = math.max(top, Kit.GroundY(p.X, p.Z))
		end
	end
	for z = -11, -spot.Dock, -3 do
		for _, x in { -8, 0, 8 } do
			local p = flat * CFrame.new(x, 0, z)
			top = math.max(top, Kit.GroundY(p.X, p.Z))
		end
	end
	local floorY = top + 0.9
	-- local frame: -Z toward the water, +Z back toward land, +X to the right
	local F = CFrame.lookAt(Vector3.new(gx, floorY, gz), Vector3.new(gx, floorY, gz) + dir)
	local root = Kit.Model(spot.Id .. "FishingHut", parent)
	local lava = spot.Id == "Lava"
	-- the shop is built at normal size, then scaled up (SHOP_SCALE) around the floor point;
	-- the dock is built straight into the root model at normal size
	local m: Instance = Kit.Model("Shop", root)

	-- deck on stilts ---------------------------------------------------------------------------
	for i = 0, 4 do -- (v157: plank rows in two shades)
		part(m, F * CFrame.new(0, -0.3, -11 + (i + 0.5) * 4), Vector3.new(26, 0.6, 4), if i % 2 == 0 then t.Floor else t.Floor:Lerp(Color3.new(0, 0, 0), 0.1), t.FloorMat, { Name = "Deck" })
	end
	deco(m, F * CFrame.new(0, -0.32, -11.05), Vector3.new(26.1, 0.65, 0.3), t.Trim, Enum.Material.SmoothPlastic)
	for _, x in { -12.5, 0, 12.5 } do
		for _, z in { -10.5, -1, 8.5 } do
			local p = F * CFrame.new(x, 0, z)
			local g = Kit.GroundY(p.X, p.Z)
			local h = math.max(1, floorY - g + 2)
			part(m, CFrame.new(p.X, floorY - 0.6 - h / 2, p.Z), Vector3.new(1.1, h, 1.1), t.Post, Enum.Material.Wood)
		end
	end
	-- railing on both sides
	for _, s in { -1, 1 } do
		for z = -10, 8, 4.5 do
			part(m, F * CFrame.new(s * 12.7, 1.6, z), Vector3.new(0.4, 3.2, 0.4), t.Post, Enum.Material.Wood)
		end
		part(m, F * CFrame.new(s * 12.7, 3.1, -1), Vector3.new(0.35, 0.35, 18.5), t.Trim, Enum.Material.Wood)
		deco(m, F * CFrame.new(s * 12.7, 1.8, -1), Vector3.new(0.2, 0.2, 18.5), t.Trim, Enum.Material.Wood)
	end

	-- the shop: walls z 1..9, open front, counter --------------------------------------------
	part(m, F * CFrame.new(0, 5, 8.6), Vector3.new(20, 10, 0.8), t.Wall, t.WallMat)
	for _, s in { -1, 1 } do
		part(m, F * CFrame.new(s * 9.6, 5, 4.8), Vector3.new(0.8, 10, 8.4), t.Wall, t.WallMat)
		-- corner trims
		deco(m, F * CFrame.new(s * 9.9, 5, 1), Vector3.new(0.6, 10, 0.6), t.Trim, Enum.Material.SmoothPlastic)
		deco(m, F * CFrame.new(s * 9.9, 5, 8.9), Vector3.new(0.6, 10, 0.6), t.Trim, Enum.Material.SmoothPlastic)
		-- side windows (round porthole look)
		deco(m, F * CFrame.new(s * 10.02, 5.6, 4.8) * CFrame.Angles(0, 0, 0), Vector3.new(0.1, 2.6, 2.6), Color3.fromRGB(150, 210, 240), Enum.Material.Glass, { Transparency = 0.3, Shape = Enum.PartType.Block })
	end
	-- front fascia above the opening
	part(m, F * CFrame.new(0, 10.9, 1), Vector3.new(20, 1.8, 0.6), t.Trim, Enum.Material.WoodPlanks)
	part(m, F * CFrame.new(0, 9.6, 1), Vector3.new(20, 0.8, 0.6), t.Wall, t.WallMat)
	-- inside wall colour strip + floor mat
	deco(m, F * CFrame.new(0, 1.2, 8.15), Vector3.new(18.4, 2.4, 0.1), t.Trim, Enum.Material.SmoothPlastic)

	-- roof (v157): a stepped gable of striped blocks, ridge along X at z=5, the front eave over the counter
	for layer = 0, 4 do
		local depth = 16.8 - layer * 3.6
		local y = 10 + layer * 0.9
		for i = 0, 5 do
			local x = -12.7 + (i + 0.5) * (25.4 / 6)
			local color = if i % 2 == 0 then t.RoofA else t.RoofB
			local mat = if lava and i % 2 == 1 then Enum.Material.Neon else t.RoofMat
			part(m, F * CFrame.new(x, y + 0.45, 5), Vector3.new(25.4 / 6, 0.9, depth), color, mat, { Name = "Roof" })
		end
	end
	part(m, F * CFrame.new(0, 14.95, 5), Vector3.new(26, 0.5, 1.4), t.Post, Enum.Material.SmoothPlastic, { Name = "RidgeCap" })

	-- counter with the prompt ----------------------------------------------------------------
	local counter = part(m, F * CFrame.new(0, 1.8, 1.9), Vector3.new(13, 3.6, 1.8), t.Post, Enum.Material.WoodPlanks)
	counter.Name = "Counter"
	part(m, F * CFrame.new(0, 3.75, 1.8), Vector3.new(13.6, 0.3, 2.4), t.Trim, Enum.Material.Wood)
	deco(m, F * CFrame.new(0, 1.8, 0.98), Vector3.new(12, 0.6, 0.06), t.Trim, if lava then Enum.Material.Neon else Enum.Material.SmoothPlastic)
	-- price board on the counter front
	local board = deco(m, F * CFrame.new(-3.6, 2.4, 0.95), Vector3.new(4.4, 1.6, 0.1), t.SignBg, Enum.Material.SmoothPlastic)
	bigSign(board, { Enum.NormalId.Front }, "SELL FISH\nBUY RODS", t.SignText, t.SignBg, t.SignStroke)
	local press = deco(m, F * CFrame.new(3.6, 2.4, 0.95), Vector3.new(3.4, 1.6, 0.1), t.SignBg, Enum.Material.SmoothPlastic)
	bigSign(press, { Enum.NormalId.Front }, "PRESS E", Color3.fromRGB(255, 220, 80), t.SignBg, t.SignStroke)
	-- on the counter: a fish on a scale, a bait bucket
	deco(m, F * CFrame.new(4.2, 4.0, 2), Vector3.new(1.8, 0.2, 1.4), Color3.fromRGB(180, 185, 190), Enum.Material.Metal)
	deco(m, F * CFrame.new(4.2, 4.45, 2.6), Vector3.new(0.3, 0.9, 0.3), Color3.fromRGB(150, 150, 155), Enum.Material.Metal)
	fish(m, F * CFrame.new(4.2, 4.4, 2) * CFrame.Angles(0, math.rad(90), 0), 1.6, Color3.fromRGB(110, 170, 200), Color3.fromRGB(80, 120, 160), Enum.Material.SmoothPlastic)
	cyl(m, F * CFrame.new(-4.6, 4.45, 2.1) * CFrame.Angles(0, 0, math.rad(90)), 1.1, 1.1, Color3.fromRGB(90, 120, 150), Enum.Material.Metal)

	m.PrimaryPart = counter
	CollectionService:AddTag(counter, "FishingHut")
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "FishingShop"
	prompt.ActionText = "Open Shop"
	prompt.ObjectText = t.Title
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.UIOffset = Vector2.new(0, 40)
	prompt.Parent = counter

	-- rods on the back wall (every rod you can get), with little name plates
	for i, id in Fishing.RodOrder do
		local x = -7.2 + (i - 1) * 3.6
		item(m, id, F * CFrame.new(x, 5.3, 7.7) * CFrame.Angles(math.rad(90), 0, 0), 0.85)
		deco(m, F * CFrame.new(x, 1.3, 8.1), Vector3.new(2.6, 0.5, 0.1), Fishing.Rods[id].Color, Enum.Material.SmoothPlastic)
		deco(m, F * CFrame.new(x, 8.6, 8.05), Vector3.new(1.2, 0.25, 0.3), t.Post, Enum.Material.Wood)
	end

	-- hanging fish under the front eave
	deco(m, F * CFrame.new(0, 9.0, -1.6), Vector3.new(19, 0.12, 0.12), Color3.fromRGB(200, 190, 160), Enum.Material.Fabric)
	local hang = { Color3.fromRGB(190, 200, 210), Color3.fromRGB(90, 190, 90), Color3.fromRGB(60, 140, 240), Color3.fromRGB(170, 90, 240), Color3.fromRGB(245, 180, 30) }
	if lava then
		hang = { Color3.fromRGB(255, 120, 40), Color3.fromRGB(230, 70, 40), Color3.fromRGB(255, 180, 50), Color3.fromRGB(60, 50, 75), Color3.fromRGB(255, 90, 60) }
	end
	for i, c in hang do
		local x = -8 + (i - 1) * 4
		deco(m, F * CFrame.new(x, 8.4, -1.6), Vector3.new(0.08, 1.2, 0.08), Color3.fromRGB(200, 190, 160), Enum.Material.Fabric)
		fish(m, F * CFrame.new(x, 7.0, -1.6) * CFrame.Angles(0, 0, math.rad(-90)), 2.2, c, c:Lerp(Color3.new(0, 0, 0), 0.25), if lava then Enum.Material.Neon else Enum.Material.SmoothPlastic)
	end
	-- front posts holding the eave
	for _, s in { -1, 1 } do
		part(m, F * CFrame.new(s * 12, 5, -2.6), Vector3.new(0.8, 10, 0.8), t.Post, Enum.Material.Wood)
	end

	-- big sign on the roof with a giant jumping fish ------------------------------------------
	local signCf = F * CFrame.new(0, 17.4, 4.6)
	for _, s in { -1, 1 } do
		part(m, F * CFrame.new(s * 6, 15.2, 4.6), Vector3.new(0.6, 3, 0.6), t.Post, Enum.Material.Wood)
	end
	local sign = part(m, signCf, Vector3.new(18, 4, 0.7), t.SignBg, Enum.Material.SmoothPlastic)
	sign.Name = "BigSign"
	bigSign(sign, { Enum.NormalId.Front, Enum.NormalId.Back }, t.Title, t.SignText, t.SignBg, t.SignStroke)
	local rim = deco(m, signCf * CFrame.new(0, -2.2, 0), Vector3.new(18.6, 0.4, 0.9), t.Trim, if lava then Enum.Material.Neon else Enum.Material.SmoothPlastic)
	if lava then
		light(rim, 24, 1.5, t.Light)
	end
	fish(m, F * CFrame.new(1, 22.6, 4.6), 11, t.Fish, t.FishFin, t.FishMat)
	-- splash drops under the fish
	for i = 1, 5 do
		ball(m, F * CFrame.new(-5 + i * 1.6, 19.9 + (i % 2) * 0.7, 4.6), Vector3.new(0.7, 0.9, 0.7), if lava then Color3.fromRGB(255, 150, 40) else Color3.fromRGB(120, 200, 245), if lava then Enum.Material.Neon else Enum.Material.Glass)
	end
	-- a floating picture you can see from far away
	local bb = Instance.new("BillboardGui")
	bb.Name = "FishingMarker"
	bb.Size = UDim2.fromScale(7, 7)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 13, 0)
	bb.MaxDistance = 650
	bb.LightInfluence = 0
	bb.Parent = sign
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromScale(1, 1)
	Icons.ItemImage(img, if lava then "LavaFishing" else "Fishing")
	img.Parent = bb

	-- lanterns + crates + barrels --------------------------------------------------------------
	for _, x in { -12, 12 } do
		lantern(m, F * CFrame.new(x, 0, -10.2), 4.2, t)
	end
	for i, c in { { -11, 6.5 }, { 11, 6 }, { 11, 3.5 } } do
		local cf = F * CFrame.new(c[1], 0.9, c[2]) * CFrame.Angles(0, math.rad(i * 17), 0)
		part(m, cf, Vector3.new(2, 1.8, 2), if lava then Color3.fromRGB(80, 70, 66) else Color3.fromRGB(150, 115, 70), Enum.Material.WoodPlanks)
	end
	cyl(m, F * CFrame.new(-11, 1.1, 2.8) * CFrame.Angles(0, 0, math.rad(90)), 2.2, 1.8, t.Post, Enum.Material.Wood, true)
	-- crate of fish
	part(m, F * CFrame.new(-10.6, 0.6, -6), Vector3.new(2.6, 1.2, 1.8), Color3.fromRGB(150, 115, 70), Enum.Material.WoodPlanks)
	for k = 0, 2 do
		fish(m, F * CFrame.new(-11.3 + k * 0.7, 1.35, -6) * CFrame.Angles(0, math.rad(90 + k * 20), math.rad(10)), 1.4, hang[k + 1], hang[k + 1], Enum.Material.SmoothPlastic)
	end

	local shop = m :: Model
	shop.WorldPivot = F
	shop:ScaleTo(SHOP_SCALE)
	m = root

	-- the dock -------------------------------------------------------------------------------
	local dockEnd = -spot.Dock
	local width = if lava then 6.5 else 7
	local z = -11
	local idx = 0
	while z > dockEnd + 6 do
		local seg = math.min(2, z - (dockEnd + 6))
		local cz = z - seg / 2
		local shade = if idx % 2 == 0 then t.Floor else t.Floor:Lerp(Color3.new(0, 0, 0), 0.12)
		part(m, F * CFrame.new(0, -0.3, cz), Vector3.new(width, 0.6, seg - 0.1), shade, t.FloorMat)
		z -= seg
		idx += 1
	end
	-- dock posts (down into the water / lava)
	for zz = -14, dockEnd + 2, -6 do
		for _, s in { -1, 1 } do
			local p = F * CFrame.new(s * (width / 2 + 0.2), 0, zz)
			local bottom = math.min(Kit.GroundY(p.X, p.Z), floorY - 6) - 2
			local h = floorY - bottom + 1
			part(m, CFrame.new(p.X, floorY + 1 - h / 2, p.Z), Vector3.new(0.9, h, 0.9), t.Post, Enum.Material.Wood)
		end
	end
	-- rope rails
	for _, s in { -1, 1 } do
		local a = F * CFrame.new(s * (width / 2 + 0.2), 1.4, -12)
		local b = F * CFrame.new(s * (width / 2 + 0.2), 1.4, dockEnd + 6)
		Kit.Plank(a.Position, b.Position, 0.18, 0.18, { Color = Color3.fromRGB(200, 185, 150), Material = Enum.Material.Fabric, CanCollide = false, CanQuery = false, Parent = m, Name = "Rope" })
	end
	-- the platform at the end
	part(m, F * CFrame.new(0, -0.3, dockEnd + 3), Vector3.new(16, 0.6, 7), t.Floor, t.FloorMat)
	deco(m, F * CFrame.new(0, -0.32, dockEnd - 0.5), Vector3.new(16.1, 0.65, 0.3), t.Trim, if lava then Enum.Material.Neon else Enum.Material.SmoothPlastic)
	for _, s in { -1, 1 } do
		lantern(m, F * CFrame.new(s * 7.4, 0, dockEnd + 0.6), 3.6, t)
	end
	-- a bench and a bucket at the end
	part(m, F * CFrame.new(-4, 1.1, dockEnd + 5.4), Vector3.new(5, 0.4, 1.4), t.Post, Enum.Material.WoodPlanks)
	for _, dx in { -2, 2 } do
		part(m, F * CFrame.new(-4 + dx, 0.45, dockEnd + 5.4), Vector3.new(0.4, 0.9, 1.2), t.Post, Enum.Material.Wood)
	end
	cyl(m, F * CFrame.new(4.5, 0.6, dockEnd + 5) * CFrame.Angles(0, 0, math.rad(90)), 1.2, 1.2, Color3.fromRGB(90, 120, 150), Enum.Material.Metal)
	-- the "fish here" sign, facing back toward land
	part(m, F * CFrame.new(0, 2.2, dockEnd + 6.2), Vector3.new(0.5, 4.4, 0.5), t.Post, Enum.Material.Wood)
	local dsign = part(m, F * CFrame.new(0, 4.6, dockEnd + 6.2), Vector3.new(7, 2.4, 0.4), t.SignBg, Enum.Material.SmoothPlastic)
	bigSign(dsign, { Enum.NormalId.Back, Enum.NormalId.Front }, t.DockSign, t.SignText, t.SignBg, t.SignStroke)

	if not lava then
		-- red / white buoys bobbing around the dock end
		local endP = F * CFrame.new(0, 0, dockEnd - 6)
		local _, waterY = Fishing.ZoneAt(endP.X, endP.Z)
		local surfaceY = waterY or (floorY - 4)
		for i, o in { { -9, -4 }, { 9, -5 }, { -14, 4 }, { 14, 2 }, { 0, -12 } } do
			local p = F * CFrame.new(o[1], 0, dockEnd + o[2])
			local base = CFrame.new(p.X, surfaceY + 0.4, p.Z)
			ball(m, base, Vector3.new(1.6, 1.6, 1.6), if i % 2 == 0 then Color3.fromRGB(230, 60, 50) else Color3.fromRGB(245, 245, 240), Enum.Material.SmoothPlastic)
			ball(m, base * CFrame.new(0, 0.3, 0), Vector3.new(1.65, 0.5, 1.65), if i % 2 == 0 then Color3.fromRGB(245, 245, 240) else Color3.fromRGB(230, 60, 50), Enum.Material.SmoothPlastic)
		end
		-- a little rowing boat tied to the dock
		local bcf = F * CFrame.new(width / 2 + 3, 0, -26)
		local boat = CFrame.new(bcf.X, surfaceY + 0.3, bcf.Z) * (F - F.Position)
		part(m, boat, Vector3.new(3.4, 0.4, 8), Color3.fromRGB(130, 90, 55), Enum.Material.WoodPlanks, { CanCollide = false })
		for _, s in { -1, 1 } do
			deco(m, boat * CFrame.new(s * 1.6, 0.6, 0), Vector3.new(0.3, 1, 8), Color3.fromRGB(215, 70, 55), Enum.Material.WoodPlanks)
		end
		deco(m, boat * CFrame.new(0, 0.6, -3.9), Vector3.new(3.4, 1, 0.3), Color3.fromRGB(215, 70, 55), Enum.Material.WoodPlanks)
		deco(m, boat * CFrame.new(0, 0.5, 0), Vector3.new(3, 0.25, 1), Color3.fromRGB(150, 110, 70), Enum.Material.WoodPlanks)
	else
		-- glowing heat cracks along the jetty edges
		for _, s in { -1, 1 } do
			local a = F * CFrame.new(s * (width / 2 - 0.15), 0.02, -12)
			local b = F * CFrame.new(s * (width / 2 - 0.15), 0.02, dockEnd + 6)
			Kit.Plank(a.Position, b.Position, 0.25, 0.05, { Color = Color3.fromRGB(255, 120, 30), Material = Enum.Material.Neon, CanCollide = false, CanQuery = false, Parent = m, Name = "Crack" })
		end
	end

	-- a signpost on the land side pointing the way
	local post = F * CFrame.new(-6, 0, 22)
	local pg = Kit.GroundY(post.X, post.Z)
	local pcf = CFrame.new(post.X, pg, post.Z) * (F - F.Position)
	part(m, pcf * CFrame.new(0, 3, 0), Vector3.new(0.6, 6, 0.6), t.Post, Enum.Material.Wood)
	local arrow = part(m, pcf * CFrame.new(0, 5, -0.5) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(6, 1.4, 0.3), t.SignBg, Enum.Material.SmoothPlastic)
	bigSign(arrow, { Enum.NormalId.Front, Enum.NormalId.Back }, if lava then "LAVA FISHING" else "FISHING", t.SignText, t.SignBg, t.SignStroke)

	root.PrimaryPart = counter
	-- v157: the base's blocky pass (Plastic with studs on big level tops, no wood / metal / basalt
	-- textures; Neon and the rods on show keep their look)
	require(script.Parent.Stands).Blockify(root)
	local cleared = clearPlants(F, 27, dockEnd - 4, 26)
	root:SetAttribute("PlantsCleared", cleared)
	root:SetAttribute("FishingSpot", spot.Id)
	return root
end

function FishingBuilder.Reserve()
	for _, spot in Fishing.Spots do
		local dir = Vector2.new(spot.Facing.X, spot.Facing.Y).Unit
		for d = -12, spot.Dock, 10 do
			local p = spot.Pos + dir * d
			Kit.Reserve(p.X, p.Y, if d < 14 then 18 else 10)
		end
	end
end

-- v157: rebuild just the two huts in place (Edit mode)
function FishingBuilder.Rebuild(): { string }
	local world = workspace:FindFirstChild("World")
	assert(world, "no workspace.World")
	local folder = world:FindFirstChild("Fishing")
	if folder then
		for _, spot in Fishing.Spots do
			local old = folder:FindFirstChild(spot.Id .. "FishingHut")
			if old then
				old:Destroy()
			end
		end
	end
	return FishingBuilder.Build(world)
end

function FishingBuilder.Build(world: Instance)
	local folder = Kit.Folder("Fishing", world)
	local made = {}
	for _, spot in Fishing.Spots do
		local ok, err = pcall(buildHut, folder, spot)
		if not ok then
			warn("[FishingBuilder] " .. spot.Id .. ": " .. tostring(err))
		else
			table.insert(made, spot.Id)
		end
	end
	require(script.Parent.Polish).FixZFighting(folder) -- (v162)
	return made
end

return FishingBuilder
