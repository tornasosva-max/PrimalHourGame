-- BiomeLockController (v138): a glowing barrier in every gateway arch into a biome you haven't opened yet.
--
-- Every player has their own unlocks, so the barriers live on your screen only: ReplicatedStorage.GateSpots
-- (made by Build/Voxel/Bridges) marks each arch; the player attribute OpenBiomes (LevelService) says what
-- is open and PassBiomes (BiomeLockService) what a friend nearby opens for you right now. A barrier is one
-- ForceField wall (it really blocks you) with a sign "CANDY LAND · OPENS AT LEVEL 6". When the biome
-- opens, the barriers shatter. No lights, one part + one sign per arch (cheap on phones).
-- The server holds the real lock (BiomeLockService puts you back if you get round a barrier).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Levels = require(Shared.Config.Levels)
local Icons = require(Shared.Config.Icons)

local Controllers = script.Parent
local Sfx = require(Controllers.SfxController)
local Vfx = require(Controllers.Vfx)

local player = Players.LocalPlayer

local BiomeLockController = {}

local GOLD = Color3.fromRGB(255, 205, 70)
local INK = Color3.fromRGB(34, 22, 16)
local WALL_W, WALL_H = 26, 28 -- the arch opening (Gateways: pillars 17 out, 8 wide; lintel 28 up)

type Barrier = { Biome: string, Model: Model, Wall: BasePart, Tint: BasePart, Sign: BillboardGui, Open: boolean }
local TINT = 0.72
local barriers: { Barrier } = {}
local folder: Folder

local function set(attr: string): { [string]: boolean }
	local s = {}
	for b in string.gmatch(player:GetAttribute(attr) or "", "[^,]+") do
		s[b] = true
	end
	return s
end

-- Which biomes are open for me right now (nil until my data has loaded: show nothing until then).
local function openNow(): { [string]: boolean }?
	if player:GetAttribute("OpenBiomes") == nil then
		return nil
	end
	local s = set("OpenBiomes")
	s.Outpost = true
	s.Fernwood = true
	for b in set("PassBiomes") do
		s[b] = true
	end
	return s
end

local function lockLines(biome: string): (string, string)
	local name = string.upper(Levels.BiomeName(biome))
	if biome == "Fracture" then
		return name, "BEAT A MAGMA NIGHT BOSS TO OPEN"
	end
	return name, `OPENS AT LEVEL {Levels.Biomes[biome] or "?"}`
end

local function build(spot: BasePart): Barrier?
	local biome = spot:GetAttribute("Biome")
	if type(biome) ~= "string" or biome == "Outpost" or biome == "Fernwood" then
		return nil
	end
	local color = Levels.BiomeColors[biome] or GOLD
	local model = Instance.new("Model")
	model.Name = "Lock_" .. biome

	local wall = Instance.new("Part")
	wall.Name = "Wall"
	wall.Anchored = true
	wall.CanCollide = true
	wall.CanQuery = false
	wall.CanTouch = false
	wall.CastShadow = false
	wall.Material = Enum.Material.ForceField
	wall.Color = color
	wall.Size = Vector3.new(WALL_W, WALL_H, 1)
	wall.CFrame = spot.CFrame * CFrame.new(0, WALL_H / 2, 0)
	wall.Parent = model
	-- a tinted sheet behind the shimmer, so the wall reads in bright daylight too
	local tint = Instance.new("Part")
	tint.Name = "Tint"
	tint.Anchored = true
	tint.CanCollide = false
	tint.CanQuery = false
	tint.CanTouch = false
	tint.CastShadow = false
	tint.Material = Enum.Material.SmoothPlastic
	tint.Color = color
	tint.Transparency = TINT
	tint.Size = Vector3.new(WALL_W - 0.4, WALL_H - 0.4, 0.3)
	tint.CFrame = wall.CFrame * CFrame.new(0, 0, 0.6)
	tint.Parent = model

	local sign = Instance.new("BillboardGui")
	sign.Name = "Sign"
	sign.Adornee = wall
	sign.Size = UDim2.new(17, 0, 5, 0) -- studs: reads like a real sign, smaller with distance
	sign.StudsOffset = Vector3.new(0, 1, 0)
	sign.MaxDistance = 160
	sign.LightInfluence = 0
	sign.Parent = wall
	local panel = Instance.new("Frame")
	panel.BackgroundColor3 = Color3.fromRGB(28, 20, 14)
	panel.BackgroundTransparency = 0.12
	panel.Size = UDim2.fromScale(1, 1)
	panel.Parent = sign
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.18, 0)
	corner.Parent = panel
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 3
	stroke.Parent = panel
	local lock = Instance.new("ImageLabel")
	lock.BackgroundTransparency = 1
	lock.AnchorPoint = Vector2.new(0, 0.5)
	lock.Position = UDim2.fromScale(0.03, 0.5)
	lock.Size = UDim2.fromScale(0.24, 0.84)
	lock.ScaleType = Enum.ScaleType.Fit
	Icons.UIImage(lock, "Lock")
	lock.Parent = panel
	local line1, line2 = lockLines(biome)
	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Position = UDim2.fromScale(0.29, 0.1)
	name.Size = UDim2.fromScale(0.68, 0.46)
	name.Font = Enum.Font.FredokaOne
	name.TextScaled = true
	name.Text = line1
	name.TextColor3 = color
	name.TextStrokeColor3 = INK
	name.TextStrokeTransparency = 0
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.Parent = panel
	local need = Instance.new("TextLabel")
	need.BackgroundTransparency = 1
	need.Position = UDim2.fromScale(0.29, 0.56)
	need.Size = UDim2.fromScale(0.68, 0.32)
	need.Font = Enum.Font.FredokaOne
	need.TextScaled = true
	need.Text = line2
	need.TextColor3 = Color3.new(1, 1, 1)
	need.TextStrokeColor3 = INK
	need.TextStrokeTransparency = 0
	need.TextXAlignment = Enum.TextXAlignment.Left
	need.Parent = panel

	model.Parent = folder
	return { Biome = biome, Model = model, Wall = wall, Tint = tint, Sign = sign, Open = false }
end

-- The barrier breaks apart (the biome just opened while you watch).
local function shatter(b: Barrier, loud: boolean)
	b.Open = true
	local wall = b.Wall
	wall.CanCollide = false
	b.Sign.Enabled = false
	if loud then
		local cam = workspace.CurrentCamera
		local near = cam and (cam.CFrame.Position - wall.Position).Magnitude < 220
		if near then
			Sfx.Fx("Shatter", wall.Position, 1.2, 0.9)
			pcall(function()
				Vfx.Burst(wall.Position, { Color = wall.Color, Radius = 12, Ring = true })
			end)
		end
		TweenService:Create(wall, TweenInfo.new(0.6, Enum.EasingStyle.Quad), {
			Transparency = 1,
			Size = Vector3.new(WALL_W * 1.25, WALL_H * 1.15, 1),
		}):Play()
		TweenService:Create(b.Tint, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { Transparency = 1 }):Play()
		task.delay(0.65, function()
			if b.Open then
				wall.Transparency = 1
				b.Tint.Transparency = 1
			end
		end)
	else
		wall.Transparency = 1
		b.Tint.Transparency = 1
	end
end

local function close(b: Barrier)
	b.Open = false
	b.Wall.Transparency = 0
	b.Wall.Size = Vector3.new(WALL_W, WALL_H, 1)
	b.Wall.CanCollide = true
	b.Tint.Transparency = TINT
	b.Sign.Enabled = true
end

local first = true
local function refresh()
	local open = openNow()
	if not open then
		return
	end
	local ownOpen = set("OpenBiomes")
	for _, b in barriers do
		local isOpen = open[b.Biome] == true
		if isOpen and not b.Open then
			-- a real unlock shatters; a friend pass just lets you through quietly
			shatter(b, not first and ownOpen[b.Biome] == true)
		elseif not isOpen and b.Open then
			close(b)
		end
	end
	first = false
end

-- A friendly reminder when you walk up to a barrier (the wall itself just stops you).
local lastHint = 0
local function hint()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or os.clock() - lastHint < 6 then
		return
	end
	for _, b in barriers do
		if not b.Open then
			local d = root.Position - b.Wall.Position
			local cf = b.Wall.CFrame
			if math.abs(d:Dot(cf.LookVector)) < 7 and math.abs(d:Dot(cf.RightVector)) < WALL_W / 2 + 2 and math.abs(d.Y) < WALL_H then
				lastHint = os.clock()
				local text
				if b.Biome == "Fracture" then
					text = "THE FRACTURE is sealed. Help beat a Magma night boss to open it."
				else
					text = `{Levels.BiomeName(b.Biome)} opens at Explorer Level {Levels.Biomes[b.Biome]}. You're Level {player:GetAttribute("ExplorerLevel") or 1}. A friend who has it open can take you in!`
				end
				pcall(function()
					require(Controllers.Parent.UI.NotifyUI).Toast(text, "Warning")
				end)
				Sfx.Fx("Bonk", nil, 0.6)
				return
			end
		end
	end
end

function BiomeLockController.Init()
	local spots = ReplicatedStorage:WaitForChild("GateSpots", 30)
	if not spots then
		warn("[BiomeLockController] no GateSpots: gateway barriers are off")
		return
	end
	folder = Instance.new("Folder")
	folder.Name = "PH_BiomeLocks"
	folder.Parent = workspace -- (not the camera: barriers must collide)
	for _, spot in spots:GetChildren() do
		if spot:IsA("BasePart") then
			local b = build(spot)
			if b then
				b.Open = true -- hidden until the first refresh says otherwise
				b.Wall.Transparency = 1
				b.Wall.CanCollide = false
				b.Tint.Transparency = 1
				b.Sign.Enabled = false
				table.insert(barriers, b)
			end
		end
	end
	for _, attr in { "OpenBiomes", "PassBiomes" } do
		player:GetAttributeChangedSignal(attr):Connect(refresh)
	end
	refresh()
	task.spawn(function()
		while true do
			task.wait(0.4)
			hint()
		end
	end)
end

return BiomeLockController
