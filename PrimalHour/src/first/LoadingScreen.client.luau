-- PRIMAL HOUR loading screen (ReplicatedFirst, runs before everything else).
-- v179: it shows off the lobby. First a picture of the island (tools/stitch_shot.py); in the lobby itself the
-- picture then comes alive: the camera starts on the very same spot and glides over the real island, down the
-- path and over the bridge, dinos and all. On the left the logo, one short tip and a huge green PLAY button;
-- along the bottom edge a bar with a raptor running on it. The left side sits on one design "stage"
-- (1000 x 620) scaled to the screen, so phones get the same layout, just smaller. In the other places the 3D
-- world isn't drawn while loading (the camera looks at the sky).
-- Loads: the place, the server, your save, your character, then preloads textures, icons and
-- sounds. When done you press PLAY (or it goes by itself) and PH_Loaded is set.

local ContentProvider = game:GetService("ContentProvider")
local ContextActionService = game:GetService("ContextActionService")
local MaterialService = game:GetService("MaterialService")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

pcall(function()
	ReplicatedFirst:RemoveDefaultLoadingScreen()
end)

local TitleCard = require(script.Parent:WaitForChild("TitleCard"))

-- art (the kit pictures are copied from Config.Icons: Shared isn't replicated yet when this runs)
local ISLAND_L = "rbxassetid://131566814122449" -- the lobby, left and right half, 910 x 1024 each
local ISLAND_R = "rbxassetid://84851188592461"
local RAPTOR = "rbxassetid://90590164704677" -- 385 x 640
local STRIPES = "rbxassetid://77527465808127"
local ICONS = "rbxassetid://124683101964420" -- Config.Icons sheet 1: 6 x 6 cells of 170 px
local ICON_AT = { Skills = 5, GeneLab = 6, Weapons = 11, Guns = 16, Boss = 17, Footprint = 22, Coin = 24, Amber = 25, Armor = 28, Egg = 29, Gem = 32, Gift = 33 }
local BTN = "rbxassetid://134882952207263" -- 9-slice (60,60,196,164)
local SOFT = "rbxassetid://73149382968100" -- 9-slice (50,50,206,206)
local BURST = "rbxassetid://83812457432140"
local GLOW = "rbxassetid://112884307594948"

local INK = Color3.fromRGB(18, 16, 43)
local GLASS = Color3.fromRGB(24, 24, 92)
local GOLD = Color3.fromRGB(255, 206, 50)
local GREEN = Color3.fromRGB(56, 214, 74)
local WHITE = Color3.new(1, 1, 1)
local RUN = game.PlaceId == 116862601856811 -- (v177: the survival place: serious fonts and its own tips)
local TITLE = if RUN then Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold) else Font.new("rbxasset://fonts/families/LuckiestGuy.json")
local BODY = if RUN then Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold) else Font.new("rbxasset://fonts/families/FredokaOne.json")

local TIPS = {
	{ "Amber", "Bag full? Go sell your Amber!" },
	{ "Egg", "Catch dinos to get more coins!" },
	{ "Boss", "Night is scary... but it pays more!" },
	{ "Weapons", "Shoot the glowing spots!" },
	{ "Skills", "Pick a class and get cool skills!" },
	{ "Gift", "Come back every day for free gifts!" },
	{ "Guns", "Go fishing! You can even catch a gun!" },
	{ "Gem", "Caves are full of shiny gems!" },
	{ "Armor", "Make armour out of dino stuff!" },
	{ "GeneLab", "Find DNA and turn INTO a dino!" },
}
if RUN then
	TIPS = {
		{ "Boss", "Something hunts you in the dark. It hates light!" },
		{ "Amber", "Amber and gas burn the longest!" },
		{ "Footprint", "Find a flashlight in the light tower!" },
		{ "Gift", "Better pickaxes wait at the old mines!" },
		{ "Skills", "Four scientists are lost. Bring them home!" },
		{ "Armor", "Raids are hard. Go with a good axe!" },
		{ "Weapons", "Stay near the fire at night!" },
	}
end

local function uiIcon(label: ImageLabel, name: string)
	local i = ICON_AT[name] or 22
	label.Image = ICONS
	label.ImageRectSize = Vector2.new(170, 170)
	label.ImageRectOffset = Vector2.new((i % 6) * 170, math.floor(i / 6) * 170)
end

local function stroke(parent: Instance, thick: number, col: Color3?, transp: number?)
	local s = Instance.new("UIStroke")
	s.Thickness = thick
	s.Color = col or INK
	s.Transparency = transp or 0
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Parent = parent
	return s
end

local function corner(parent: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = parent
end

local function image(parent: Instance, id: string, z: number, props: { [string]: any }?): ImageLabel
	local i = Instance.new("ImageLabel")
	i.BackgroundTransparency = 1
	i.Image = id
	i.AnchorPoint = Vector2.new(0.5, 0.5)
	i.ZIndex = z
	for k, v in props or {} do
		(i :: any)[k] = v
	end
	i.Parent = parent
	return i
end

local function text(parent: Instance, str: string, font: Font, size: number, z: number, props: { [string]: any }?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = str
	l.FontFace = font
	l.TextSize = size
	l.TextColor3 = WHITE
	l.ZIndex = z
	for k, v in props or {} do
		(l :: any)[k] = v
	end
	l.Parent = parent
	stroke(l, math.clamp(size * 0.1, 1.5, 6))
	return l
end

---------------------------------------------------------------------------------------------
-- The lobby, over the whole screen
---------------------------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "PH_Loading"
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.None -- (v159: reaches the real screen edges on phones; the content is centred)
gui.ResetOnSpawn = false
gui.DisplayOrder = 1000
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local root = Instance.new("Frame")
root.BackgroundColor3 = if RUN then Color3.fromRGB(96, 108, 160) else WHITE
root.BorderSizePixel = 0
root.Size = UDim2.fromScale(1, 1)
root.ClipsDescendants = true
root.Parent = gui
-- the sky's own colours, so the screen looks right even before the first picture is there
local skyGrad = Instance.new("UIGradient")
skyGrad.Rotation = 90
skyGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(94, 168, 216)),
	ColorSequenceKeypoint.new(0.3, Color3.fromRGB(110, 170, 206)),
	ColorSequenceKeypoint.new(0.36, Color3.fromRGB(30, 146, 218)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(26, 150, 220)),
})
skyGrad.Parent = root

-- one 16:9 picture frame that always covers the screen
local world = Instance.new("Frame")
world.Name = "World"
world.BackgroundTransparency = 1
world.AnchorPoint = Vector2.new(0.5, 0.5)
world.Position = UDim2.fromScale(0.5, 0.5)
world.ZIndex = 1
world.Parent = root
local TINT = if RUN then Color3.fromRGB(112, 122, 178) else WHITE -- (a run is on its way to a dark forest)
local halves = {
	image(world, ISLAND_L, 1, { AnchorPoint = Vector2.zero, Size = UDim2.new(0.5, 1, 1, 0), ImageColor3 = TINT, ImageTransparency = 1 }),
	image(world, ISLAND_R, 1, { AnchorPoint = Vector2.zero, Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(0.5, 1), ImageColor3 = TINT, ImageTransparency = 1 }),
}
local pictureIn: number? = nil -- when it came up
task.spawn(function()
	pcall(function()
		ContentProvider:PreloadAsync(halves)
	end)
	pictureIn = os.clock()
	for _, h in halves do
		TweenService:Create(h, TweenInfo.new(0.35), { ImageTransparency = 0 }):Play()
	end
end)

-- soft shade behind the words (left) and the bar (bottom)
local function shade(name: string, props: { [string]: any }, turn: number, from: number, to: number)
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = Color3.fromRGB(10, 14, 52)
	f.BorderSizePixel = 0
	f.ZIndex = 4
	for k, v in props do
		(f :: any)[k] = v
	end
	local g = Instance.new("UIGradient")
	g.Rotation = turn
	g.Transparency = NumberSequence.new(from, to)
	g.Parent = f
	f.Parent = root
end
shade("Side", { Size = UDim2.fromScale(0.56, 1) }, 0, 0.3, 1)
shade("Floor", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.2) }, 90, 1, 0.45)
-- (goes dark for a moment when the camera jumps to its next spot)
local dip = Instance.new("Frame")
dip.Name = "Dip"
dip.BackgroundColor3 = Color3.fromRGB(12, 10, 40)
dip.BackgroundTransparency = 1
dip.BorderSizePixel = 0
dip.Size = UDim2.fromScale(1, 1)
dip.ZIndex = 3
dip.Parent = root

---------------------------------------------------------------------------------------------
-- The stage: the title, bar, tips and PLAY button, laid out at 1000 x 620 and scaled
---------------------------------------------------------------------------------------------
local stage = Instance.new("Frame")
stage.Name = "Stage"
stage.BackgroundTransparency = 1
stage.AnchorPoint = Vector2.new(0, 0.5)
stage.Position = UDim2.fromScale(0, 0.5)
stage.Size = UDim2.fromOffset(1000, 620)
stage.ZIndex = 8
stage.Parent = root
local stageScale = Instance.new("UIScale")
stageScale.Parent = stage

local COL = 290 -- the middle of the column
local titleHolder = Instance.new("Frame")
titleHolder.Name = "TitleHolder"
titleHolder.BackgroundTransparency = 1
titleHolder.AnchorPoint = Vector2.new(0.5, 0.5)
titleHolder.Position = UDim2.fromOffset(COL, 158)
titleHolder.Size = UDim2.fromOffset(760, 330)
titleHolder.ZIndex = 6
titleHolder.Parent = stage
local title = TitleCard.new(titleHolder, { ZIndex = 6 })
title:SetScale(0.66)

-- the bar: along the bottom edge from side to side, a sunny fill with moving stripes, the raptor on top
local BAR_H = 20
local barSlab = Instance.new("Frame")
barSlab.Name = "Bar"
barSlab.BackgroundColor3 = Color3.fromRGB(24, 26, 88)
barSlab.BorderSizePixel = 0
barSlab.AnchorPoint = Vector2.new(0, 1)
barSlab.Position = UDim2.fromScale(0, 1)
barSlab.Size = UDim2.new(1, 0, 0, BAR_H)
barSlab.ZIndex = 9
barSlab.Parent = root
stroke(barSlab, 4)
local fill = Instance.new("Frame")
fill.BackgroundColor3 = WHITE
fill.BorderSizePixel = 0
fill.Size = UDim2.fromScale(0, 1)
fill.ZIndex = 8
fill.Parent = barSlab
local fillGrad = Instance.new("UIGradient")
fillGrad.Rotation = 90
fillGrad.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 120)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 200, 40)), ColorSequenceKeypoint.new(0.51, Color3.fromRGB(255, 170, 20)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 130, 20)) })
fillGrad.Parent = fill
local stripeClip = Instance.new("Frame")
stripeClip.BackgroundTransparency = 1
stripeClip.ClipsDescendants = true
stripeClip.Size = UDim2.fromScale(1, 1)
stripeClip.ZIndex = 9
stripeClip.Parent = fill
local stripes = image(stripeClip, STRIPES, 9, { AnchorPoint = Vector2.zero, ImageTransparency = 0.72, ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(44, 44), Size = UDim2.new(1, 88, 1, 0) })
-- (the picture faces left: a negative rect flips it so it runs to the right)
local foot = image(root, RAPTOR, 10, { Name = "Runner", AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(54, 90), ImageRectOffset = Vector2.new(385, 0), ImageRectSize = Vector2.new(-385, 640) })
local percent = text(stage, "0%", TITLE, 64, 7, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(COL, 404), Size = UDim2.fromOffset(400, 70) })
local status = text(stage, "LOADING", BODY, 22, 7, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(COL, 442), Size = UDim2.fromOffset(500, 28) })

-- one short tip
local tipCard = image(stage, SOFT, 7, { Name = "Tip", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(COL + 8, 506), Size = UDim2.fromOffset(500, 56), ImageColor3 = GLASS, ImageTransparency = 0.2, ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(50, 50, 206, 206), SliceScale = 0.55 })
local tipIcon = image(tipCard, ICONS, 8, { Position = UDim2.new(0, 30, 0.5, -3), Size = UDim2.fromOffset(80, 80) })
local tipText = text(tipCard, "", BODY, 25, 8, { Position = UDim2.fromOffset(78, 0), Size = UDim2.new(1, -92, 1, 0), TextScaled = true })
local tipCap = Instance.new("UITextSizeConstraint")
tipCap.MaxTextSize = 25
tipCap.Parent = tipText

-- PLAY (hidden until loaded)
local deployGlow = image(stage, GLOW, 7, { ImageColor3 = Color3.fromRGB(200, 255, 130), ImageTransparency = 0.2, Position = UDim2.fromOffset(COL, 404), Size = UDim2.fromOffset(620, 280), Visible = false })
local deploy = Instance.new("ImageButton")
deploy.Name = "Deploy"
deploy.BackgroundTransparency = 1
deploy.AutoButtonColor = false
deploy.Image = BTN
deploy.ScaleType = Enum.ScaleType.Slice
deploy.SliceCenter = Rect.new(60, 60, 196, 164)
deploy.SliceScale = 0.72
deploy.ImageColor3 = GREEN
deploy.AnchorPoint = Vector2.new(0.5, 0.5)
deploy.Position = UDim2.fromOffset(COL, 404)
deploy.Size = UDim2.fromOffset(360, 116)
deploy.ZIndex = 9
deploy.Visible = false
deploy.Parent = stage
local deployScale = Instance.new("UIScale")
deployScale.Parent = deploy
text(deploy, "PLAY!", TITLE, 72, 11, { Position = UDim2.fromOffset(0, 5), Size = UDim2.new(1, 0, 1, -14) })
-- a white shine sweeping across (a gradient on a rounded frame, so it stays inside the button)
local shine = Instance.new("Frame")
shine.BorderSizePixel = 0
shine.BackgroundColor3 = WHITE
shine.Position = UDim2.fromOffset(9, 9)
shine.Size = UDim2.new(1, -18, 1, -34)
shine.ZIndex = 10
shine.Parent = deploy
corner(shine, 30)
local shineGrad = Instance.new("UIGradient")
shineGrad.Rotation = 18
shineGrad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.42, 1),
	NumberSequenceKeypoint.new(0.5, 0.45),
	NumberSequenceKeypoint.new(0.58, 1),
	NumberSequenceKeypoint.new(1, 1),
})
shineGrad.Offset = Vector2.new(-1, 0)
shineGrad.Parent = shine
local hint = text(stage, "", BODY, 19, 9, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(COL, 468), Size = UDim2.fromOffset(500, 22), Visible = false })

local zoom = 1.1
local function layout()
	-- (this gui reaches the real edges of a phone, the camera's ViewportSize stops at the notch)
	local vp = if gui.AbsoluteSize.X > 0 then gui.AbsoluteSize else Vector2.new(1280, 720)
	stageScale.Scale = math.clamp(math.min(vp.X / 1060, vp.Y / 660), 0.32, 1.6)
	-- (phones: the round corner and the notch are on the left too)
	local notch = math.max(0, vp.X - workspace.CurrentCamera.ViewportSize.X) / 2
	stage.Position = UDim2.new(0, math.max(notch, (vp.X * 0.5 - 760 * stageScale.Scale) * 0.4), 0.5, -10 * stageScale.Scale)
	-- "zoom" starts a little close and eases out to the view the live camera begins with
	local w = math.max(vp.X, vp.Y * 16 / 9) * zoom
	world.Size = UDim2.fromOffset(w, w * 9 / 16)
	barSlab.Size = UDim2.new(1, 0, 0, BAR_H * stageScale.Scale)
	foot.Size = UDim2.fromOffset(54 * stageScale.Scale, 90 * stageScale.Scale)
end
layout()
local layoutConn = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)

-- the logo comes in as soon as its two pictures are there
task.spawn(function()
	pcall(function()
		local wait_ = {}
		for _, id in { TitleCard.Art.Primal, TitleCard.Art.Hour, TitleCard.Art.Clock } do
			local d = Instance.new("Decal")
			d.Texture = id
			table.insert(wait_, d)
		end
		local done = false
		task.spawn(function()
			ContentProvider:PreloadAsync(wait_)
			done = true
		end)
		local t0 = os.clock()
		while not done and os.clock() - t0 < 5 do
			task.wait(0.05)
		end
	end)
	title:PlayIntro()
end)

-- tips: pop out, swap, pop in
task.spawn(function()
	local i = math.random(1, #TIPS)
	local tipScale = Instance.new("UIScale")
	tipScale.Parent = tipCard
	while gui.Parent do
		local t = TIPS[i]
		uiIcon(tipIcon, t[1])
		tipText.Text = t[2]
		tipScale.Scale = 0.6
		tipIcon.Rotation = -30
		TweenService:Create(tipScale, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		TweenService:Create(tipIcon, TweenInfo.new(0.8, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Rotation = 0 }):Play()
		i = i % #TIPS + 1
		task.wait(5)
	end
end)

---------------------------------------------------------------------------------------------
-- Hide every other UI while loading (HUD, tablet...) and restore it after.
---------------------------------------------------------------------------------------------
-- wanted[g] = what the game's own scripts want Enabled to be; we force false until loaded.
local wanted: { [ScreenGui]: boolean } = {}
local loading = true
local forcing = false
local function hide(g: Instance)
	if not loading or not g:IsA("ScreenGui") or g == gui or g.Name == "PH_Intro" or wanted[g] ~= nil then
		return
	end
	wanted[g] = g.Enabled
	forcing = true
	g.Enabled = false
	forcing = false
	g:GetPropertyChangedSignal("Enabled"):Connect(function()
		if not loading or forcing then
			return
		end
		wanted[g] = g.Enabled
		if g.Enabled then
			forcing = true
			g.Enabled = false
			forcing = false
		end
	end)
end
for _, g in playerGui:GetChildren() do
	hide(g)
end
local guiConn = playerGui.ChildAdded:Connect(function(g)
	task.defer(hide, g)
end)
pcall(function()
	game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
end)

-- no walking around while the menu is up
local function sink()
	return Enum.ContextActionResult.Sink
end
ContextActionService:BindActionAtPriority("PH_LoadingSink", sink, false, 3000,
	Enum.PlayerActions.CharacterForward, Enum.PlayerActions.CharacterBackward,
	Enum.PlayerActions.CharacterLeft, Enum.PlayerActions.CharacterRight, Enum.PlayerActions.CharacterJump,
	Enum.UserInputType.MouseButton1, Enum.UserInputType.MouseButton2)

---------------------------------------------------------------------------------------------
-- The camera: over the lobby in the lobby; anywhere else straight up, so the phone doesn't draw the world
---------------------------------------------------------------------------------------------
local camera = workspace.CurrentCamera
local fader = Instance.new("Frame")
fader.BackgroundColor3 = Color3.fromRGB(12, 10, 40)
fader.BackgroundTransparency = 1
fader.BorderSizePixel = 0
fader.Size = UDim2.fromScale(1, 1)
fader.ZIndex = 4
fader.Visible = false
fader.Parent = root

local flying = true
-- from (spot, looking at), to (spot, looking at), seconds. Each looks past the left of what it shows: the words
-- are there. The first one starts exactly where the picture was taken.
local FOV = 53.5
local SHOTS = {
	{ Vector3.new(-104, 62, 40), Vector3.new(-62, 10, -170), Vector3.new(-66, 40, 4), Vector3.new(-48, 14, -180), 13 },
	{ Vector3.new(-3, 9, -22), Vector3.new(-34, 24, -160), Vector3.new(-9, 13, -78), Vector3.new(-42, 26, -210), 11 },
	{ Vector3.new(14, 34, -150), Vector3.new(-34, 30, -300), Vector3.new(8, 24, -200), Vector3.new(-32, 32, -300), 11 },
}
local live: number? = nil -- when the live view started
RunService:BindToRenderStep("PH_LoadingCamera", Enum.RenderPriority.Camera.Value + 5, function()
	if not flying then
		return
	end
	camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	if not live then
		camera.CFrame = CFrame.lookAt(Vector3.new(0, 400, 930), Vector3.new(0, 1000, 929))
		return
	end
	local at = os.clock() - (live :: number)
	local n = 1
	while at > SHOTS[n][5] do
		at -= SHOTS[n][5]
		n = n % #SHOTS + 1
	end
	local s = SHOTS[n]
	local k = at / s[5]
	k = k + (k * k * (3 - 2 * k) - k) * 0.6 -- (starts and stops softly)
	camera.CFrame = CFrame.lookAt((s[1] :: Vector3):Lerp(s[3], k), (s[2] :: Vector3):Lerp(s[4], k))
	-- as much of the island as the 16:9 picture shows, whatever the shape of the screen
	local vp = camera.ViewportSize
	camera.FieldOfView = math.deg(2 * math.atan(math.tan(math.rad(FOV / 2)) * math.min(1, (16 / 9) / (vp.X / vp.Y))))
	local first = os.clock() - (live :: number) < SHOTS[1][5] and n == 1
	dip.BackgroundTransparency = math.min(1, (s[5] - at) / 0.5, if first then 1 else at / 0.5)
end)

-- the picture comes alive (lobby place only)
task.spawn(function()
	local t0 = os.clock()
	while os.clock() - t0 < 40 and not (workspace:FindFirstChild("Lobby") and ReplicatedStorage:GetAttribute("ServerReady") == true and player.Character) do
		if ReplicatedStorage:GetAttribute("ServerReady") == true and not workspace:FindFirstChild("Lobby") then
			return
		end
		task.wait(0.2)
	end
	-- let the picture be seen, and let the dinos get up behind it
	while not pictureIn or os.clock() - pictureIn < 3 do
		task.wait(0.1)
	end
	if not flying or not workspace:FindFirstChild("Lobby") then
		return
	end
	live = os.clock()
	task.wait(0.3)
	for _, h in halves do
		TweenService:Create(h, TweenInfo.new(1), { ImageTransparency = 1 }):Play()
	end
	root.BackgroundTransparency = 1
end)

-- every frame: the picture eases out, the raptor runs, the button pulses
local progress, shown = 0, 0
local animConn = RunService.RenderStepped:Connect(function(dt)
	local c = os.clock()
	if zoom > 1 then
		zoom = 1 + 0.1 * (1 - math.clamp((c - (pictureIn or c)) / 3, 0, 1)) ^ 2
		layout()
	end
	stripes.Position = UDim2.fromOffset(((c * 50) % 44) - 44, 0)
	-- the bar eases toward the real progress so it always moves smoothly
	shown += (progress - shown) * math.min(1, dt * 6)
	fill.Size = UDim2.fromScale(shown, 1)
	local wide, sc = root.AbsoluteSize.X, stageScale.Scale
	foot.Position = UDim2.new(0, math.max(26 * sc, wide * shown - 16 * sc), 1, -(BAR_H - 3) * sc - math.abs(math.sin(c * 9)) * 9 * sc)
	foot.Rotation = 6 + math.sin(c * 18) * 5
	if deploy.Visible then
		deployScale.Scale = 1 + math.sin(c * 4) * 0.035
		shineGrad.Offset = Vector2.new(((c * 0.8) % 3) - 1, 0) -- sweeps across, then rests off the edge
	end
end)

---------------------------------------------------------------------------------------------
-- Loading steps
---------------------------------------------------------------------------------------------
local dots = 0
local baseText = "LOADING"
task.spawn(function()
	while gui.Parent and not deploy.Visible do
		dots = dots % 3 + 1
		status.Text = baseText .. string.rep(".", dots)
		task.wait(0.4)
	end
end)
local function setProgress(k: number, text: string)
	progress = math.max(progress, k)
	baseText = string.upper(text)
	status.Text = baseText .. string.rep(".", dots)
	percent.Text = `{math.floor(progress * 100)}%`
end

local function waitUntil(fn: () -> boolean, timeout: number)
	local t0 = os.clock()
	while not fn() and os.clock() - t0 < timeout do
		task.wait(0.1)
	end
end

setProgress(0.03, "Loading")
if not game:IsLoaded() then
	game.Loaded:Wait()
end
setProgress(0.15, "Drawing the map")
waitUntil(function()
	return workspace:FindFirstChildOfClass("Terrain") ~= nil and #workspace:GetChildren() > 3
end, 20)
setProgress(0.25, "Waking up the dinos")
waitUntil(function()
	return ReplicatedStorage:GetAttribute("ServerReady") == true
end, 30)
local shared = ReplicatedStorage:WaitForChild("Shared", 30)

setProgress(0.35, "Finding your stuff")
waitUntil(function()
	return player:GetAttribute("DataLoaded") == true
end, 40)

setProgress(0.45, "Putting on your boots")
waitUntil(function()
	local c = player.Character
	return c ~= nil and c:FindFirstChild("HumanoidRootPart") ~= nil
end, 30)

-- preload textures, icons and sounds in batches so the bar moves
setProgress(0.5, "Growing the jungle")
local assets: { any } = {}
for _, v in MaterialService:GetDescendants() do
	if v:IsA("MaterialVariant") then
		table.insert(assets, v)
	end
end
local function collectIds(t: any, out: { string }, seen: { [any]: boolean })
	if seen[t] then
		return
	end
	seen[t] = true
	for _, v in t do
		if type(v) == "table" then
			collectIds(v, out, seen)
		elseif type(v) == "string" and string.find(v, "^rbxassetid://") then
			table.insert(out, v)
		elseif type(v) == "number" and v > 1000000 then
			table.insert(out, "rbxassetid://" .. v)
		end
	end
end
local sounds, images = {}, {}
if shared then
	pcall(function()
		collectIds(require(shared.Config.Icons), images, {})
	end)
	pcall(function()
		collectIds(require(shared.Config.Audio), sounds, {})
	end)
end

local preloadStart = os.clock()
local function preload(list: { any }, from: number, to: number, text: string, isSound: boolean)
	local batch = 12
	local n = #list
	if n == 0 then
		setProgress(to, text)
		return
	end
	setProgress(from, text)
	for i = 1, n, batch do
		local chunk = {}
		for j = i, math.min(n, i + batch - 1) do
			local v = list[j]
			if type(v) == "string" then
				local s = Instance.new(if isSound then "Sound" else "Decal")
				if s:IsA("Sound") then
					s.SoundId = v
				else
					(s :: Decal).Texture = v
				end
				table.insert(chunk, s)
			else
				table.insert(chunk, v)
			end
		end
		-- never let one slow asset hold the menu: each batch gets 4 s, the whole preload 25 s
		local finished = false
		task.spawn(function()
			pcall(function()
				ContentProvider:PreloadAsync(chunk)
			end)
			finished = true
		end)
		local t0 = os.clock()
		while not finished and os.clock() - t0 < 4 and os.clock() - preloadStart < 25 do
			task.wait(0.1)
		end
		setProgress(from + (to - from) * math.min(1, (i + batch - 1) / n), text)
	end
end

preload(assets, 0.5, 0.68, "Growing the jungle", false)
preload(images, 0.68, 0.76, "Brushing dino teeth", false)
preload(sounds, 0.76, 0.94, "Practising roars", true)

setProgress(0.97, "Almost there")
waitUntil(function()
	return playerGui:FindFirstChild("PH_HUD") ~= nil or playerGui:FindFirstChild("PH_Lobby") ~= nil or os.clock() - preloadStart > 6
end, 8)
setProgress(1, "Ready")
task.wait(0.35)

---------------------------------------------------------------------------------------------
-- PLAY
---------------------------------------------------------------------------------------------
barSlab.Visible = false
foot.Visible = false
percent.Visible = false
status.Visible = false
deploy.Visible = true
deployGlow.Visible = true
deployScale.Scale = 0.2
TweenService:Create(deployScale, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
hint.Visible = true
hint.Text = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then "" else "or press SPACE"

local deployed = false
local done = Instance.new("BindableEvent")
local function go()
	if deployed then
		return
	end
	deployed = true
	done:Fire()
end
deploy.Activated:Connect(go)
local keyConn = UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.ButtonA then
		go()
	end
end)
task.delay(25, go) -- don't hold AFK players on the menu forever
-- v171: a survival run starts by itself (you pressed GO in the lobby), and it has its own arrival
local survival = (function()
	local shared = game:GetService("ReplicatedStorage"):FindFirstChild("Shared")
	local ok, place = pcall(function()
		return require((shared :: any).Modules.Place)
	end)
	return ok and place.IsSurvival
end)()
if survival then
	task.delay(0.1, go)
end
done.Event:Wait()
keyConn:Disconnect()

-- squash the button, punch the logo, fade to black, hand the camera back, fade in on the player
deploy.Active = false
TweenService:Create(deployScale, TweenInfo.new(0.12), { Scale = 0.88 }):Play()

title:FadeOut(0.45)
local black = TweenService:Create(fader, TweenInfo.new(0.5), { BackgroundTransparency = 0 })
fader.ZIndex = 50
fader.Visible = true
black:Play()
task.wait(0.55)
fader.BackgroundTransparency = 0
flying = false
RunService:UnbindFromRenderStep("PH_LoadingCamera")
player:SetAttribute("PH_Loaded", true) -- (v148: SkyClouds waits for this, the flyover is done)
ContextActionService:UnbindAction("PH_LoadingSink")
animConn:Disconnect()
camera.FieldOfView = 70
-- the game's own camera script runs after this; Custom is the fallback when it isn't there
if not player.PlayerScripts:FindFirstChild("Client") then
	camera.CameraType = Enum.CameraType.Custom
end

root.BackgroundTransparency = 1
for _, child in root:GetChildren() do
	if child ~= fader and child:IsA("GuiObject") then
		child.Visible = false
	end
end
title:Destroy()

-- v144: the opening cutscene plays now, once per player (Controllers/IntroCutscene). The screen
-- stays black and steps aside while it runs (the rest of the UI stays hidden), then finishes here.
local function waitAttr(name: string, timeout: number, want: any?): any
	local t0 = os.clock()
	while os.clock() - t0 < timeout do
		local v = player:GetAttribute(name)
		if (want == nil and v ~= nil) or (want ~= nil and v == want) then
			return v
		end
		task.wait(0.1)
	end
	return player:GetAttribute(name)
end
if survival or waitAttr("IntroSeen", 4) == false then
	player:SetAttribute("PH_IntroPlay", true)
	if waitAttr("PH_IntroState", 15, "Playing") == "Playing" then
		gui.Enabled = false
		local t0 = os.clock()
		while player:GetAttribute("PH_IntroState") == "Playing" and os.clock() - t0 < 900 do
			if player:GetAttribute("PH_IntroHold") ~= nil then
				t0 = os.clock() -- a Studio review pause holds the intro clock: the safety net waits too
			end
			task.wait(0.1)
		end
		fader.BackgroundTransparency = 0
		gui.Enabled = true
	end
	player:SetAttribute("PH_IntroPlay", nil)
end
loading = false
guiConn:Disconnect()
for g, want in wanted do
	if g.Parent and want then
		g.Enabled = true
	end
end
pcall(function()
	local StarterGui = game:GetService("StarterGui")
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, true)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, true)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.EmotesMenu, true)
end)
player:SetAttribute("PH_Loaded", true)
task.wait(0.15)
local fadeIn = TweenService:Create(fader, TweenInfo.new(0.8), { BackgroundTransparency = 1 })
fadeIn:Play()
task.wait(0.85)
if layoutConn then
	layoutConn:Disconnect()
end
gui:Destroy()
