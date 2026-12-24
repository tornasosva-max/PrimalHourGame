-- PRIMAL HOUR loading screen (ReplicatedFirst, runs before everything else).
-- v167: a painted cartoon world (sunset, volcano, jungle in three layers that drift apart) with a
-- T-Rex in a ranger hat, a Triceratops and a baby hatching, the big 3D logo on a turning sunburst, a
-- fat candy bar with a raptor running on top of it, one short tip, and a huge green PLAY button.
-- Everything in the middle sits on one design "stage" (1000 x 620) scaled to the screen, so phones get
-- the same layout, just smaller. The 3D world behind it isn't drawn at all (the camera looks at the
-- sky), so loading is lighter than the old camera flight over the valley.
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

-- art (tools/paint_backdrop.py, tools/blender/key_art.py; the kit pictures are copied from
-- Config.Icons: Shared isn't replicated yet when this runs)
local SKY = "rbxassetid://101745352056046"
local HILLS = "rbxassetid://74212652380825"
local JUNGLE = "rbxassetid://129095633223867"
local REX = "rbxassetid://135947723143834" -- 825 x 900
local TRIKE = "rbxassetid://81922415147393" -- 608 x 720
local BABY = "rbxassetid://103609127413427" -- 409 x 560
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
-- The painted world (full screen, behind the stage)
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
root.BackgroundColor3 = WHITE
root.BorderSizePixel = 0
root.Size = UDim2.fromScale(1, 1)
root.ClipsDescendants = true
root.Parent = gui
-- the sky's own colours, so the screen looks right even before the first picture is there
local skyGrad = Instance.new("UIGradient")
skyGrad.Rotation = 90
skyGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(42, 31, 158)),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(90, 47, 214)),
	ColorSequenceKeypoint.new(0.42, Color3.fromRGB(194, 63, 208)),
	ColorSequenceKeypoint.new(0.58, Color3.fromRGB(255, 95, 143)),
	ColorSequenceKeypoint.new(0.76, Color3.fromRGB(255, 190, 80)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 100, 90)),
})
skyGrad.Parent = root

-- one 16:9 picture frame that always covers the screen, standing on its bottom edge
local world = Instance.new("Frame")
world.Name = "World"
world.BackgroundTransparency = 1
world.AnchorPoint = Vector2.new(0.5, 1)
world.Position = UDim2.fromScale(0.5, 1)
world.ZIndex = 1
world.Parent = root
local full = { Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1) }
image(world, SKY, 1, full)
local rays = image(world, BURST, 2, { Position = UDim2.fromScale(0.5, 0.573), Size = UDim2.fromScale(1.3, 1.3), SizeConstraint = Enum.SizeConstraint.RelativeXX, ImageColor3 = Color3.fromRGB(255, 236, 170), ImageTransparency = 0.55 })
local hills = image(world, HILLS, 3, full)
local jungle = image(world, JUNGLE, 5, full)
jungle.Size = UDim2.fromScale(1.04, 1.04)

-- the stars of the show: { picture, width/height, x, bottom y, height (of the screen) }
local actors = {}
for i, a in { { REX, 825 / 900, 0.165, 0.985, 0.6 }, { TRIKE, 608 / 720, 0.86, 0.985, 0.5 } } do
	local img = image(root, a[1], 4, { Name = "Dino" .. i, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(a[3], a[4]) })
	table.insert(actors, { F = img, Aspect = a[2], X = a[3], Y = a[4], H = a[5], W = 0, Hh = 0, Phase = i * 1.7 })
end
-- (the world frame is 1, the dinos stand between its hills and its jungle)
jungle.Parent = root
jungle.ZIndex = 5
-- the baby peeks over the bushes, in front of everything
local baby = image(root, BABY, 6, { Name = "Baby", AnchorPoint = Vector2.new(0.5, 1) })
table.insert(actors, { F = baby, Aspect = 409 / 560, X = 0.965, Y = 1.0, H = 0.27, W = 0, Hh = 0, Phase = 5 })

-- fireflies drifting up
local embers = {}
for i = 1, 16 do
	local e = image(root, GLOW, 6, { ImageColor3 = if i % 3 == 0 then Color3.fromRGB(255, 170, 230) else Color3.fromRGB(255, 240, 150) })
	embers[i] = { F = e, X = math.random(), Y = math.random(), Speed = 0.02 + math.random() * 0.045, Size = 12 + math.random() * 16, Phase = math.random() * 6, Sway = 0.006 + math.random() * 0.012 }
end
-- a soft dark floor so the bar and the tip are easy to read
local floorShade = Instance.new("Frame")
floorShade.BackgroundColor3 = Color3.fromRGB(14, 12, 50)
floorShade.BorderSizePixel = 0
floorShade.AnchorPoint = Vector2.new(0, 1)
floorShade.Position = UDim2.fromScale(0, 1)
floorShade.Size = UDim2.fromScale(1, 0.42)
floorShade.ZIndex = 7
floorShade.Parent = root
local fs = Instance.new("UIGradient")
fs.Rotation = 90
fs.Transparency = NumberSequence.new(1, 0.45)
fs.Parent = floorShade

---------------------------------------------------------------------------------------------
-- The stage: the title, bar, tips and PLAY button, laid out at 1000 x 620 and scaled
---------------------------------------------------------------------------------------------
local stage = Instance.new("Frame")
stage.Name = "Stage"
stage.BackgroundTransparency = 1
stage.AnchorPoint = Vector2.new(0.5, 0.5)
stage.Position = UDim2.fromScale(0.5, 0.5)
stage.Size = UDim2.fromOffset(1000, 620)
stage.ZIndex = 8
stage.Parent = root
local stageScale = Instance.new("UIScale")
stageScale.Parent = stage

local titleHolder = Instance.new("Frame")
titleHolder.Name = "TitleHolder"
titleHolder.BackgroundTransparency = 1
titleHolder.AnchorPoint = Vector2.new(0.5, 0.5)
titleHolder.Position = UDim2.fromOffset(500, 174)
titleHolder.Size = UDim2.fromOffset(760, 330)
titleHolder.ZIndex = 6
titleHolder.Parent = stage
local title = TitleCard.new(titleHolder, { ZIndex = 6 })
title:SetScale(0.78)

-- the bar: a dark rounded track, a sunny fill with moving stripes, the raptor running along the top
local BAR_X, BAR_Y, BAR_W, BAR_H = 240, 456, 520, 42
local barSlab = Instance.new("Frame")
barSlab.Name = "Bar"
barSlab.BackgroundColor3 = Color3.fromRGB(38, 40, 130)
barSlab.BorderSizePixel = 0
barSlab.Position = UDim2.fromOffset(BAR_X, BAR_Y)
barSlab.Size = UDim2.fromOffset(BAR_W, BAR_H)
barSlab.ZIndex = 7
barSlab.Parent = stage
corner(barSlab, BAR_H / 2)
stroke(barSlab, 6)
local fill = Instance.new("Frame")
fill.BackgroundColor3 = WHITE
fill.BorderSizePixel = 0
fill.Position = UDim2.fromOffset(4, 4)
fill.Size = UDim2.new(0, BAR_H - 8, 1, -8)
fill.ZIndex = 8
fill.Parent = barSlab
corner(fill, (BAR_H - 8) / 2)
local fillGrad = Instance.new("UIGradient")
fillGrad.Rotation = 90
fillGrad.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 120)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 200, 40)), ColorSequenceKeypoint.new(0.51, Color3.fromRGB(255, 170, 20)), ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 130, 20)) })
fillGrad.Parent = fill
local stripeClip = Instance.new("Frame")
stripeClip.BackgroundTransparency = 1
stripeClip.ClipsDescendants = true
stripeClip.Position = UDim2.fromOffset(9, 0)
stripeClip.Size = UDim2.new(1, -18, 1, 0)
stripeClip.ZIndex = 9
stripeClip.Parent = fill
local stripes = image(stripeClip, STRIPES, 9, { AnchorPoint = Vector2.zero, ImageTransparency = 0.72, ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(44, 44), Size = UDim2.new(0, 700, 1, 0) })
local percent = text(barSlab, "0%", TITLE, 26, 11, { Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(0, 1) })
-- (the picture faces left: a negative rect flips it so it runs to the right)
local foot = image(stage, RAPTOR, 10, { Name = "Runner", AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(62, 103), ImageRectOffset = Vector2.new(385, 0), ImageRectSize = Vector2.new(-385, 640) })
local status = text(stage, "LOADING", BODY, 20, 7, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(500, 506), Size = UDim2.fromOffset(500, 24) })

-- one short tip
local tipCard = image(stage, SOFT, 7, { Name = "Tip", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(500, 546), Size = UDim2.fromOffset(560, 60), ImageColor3 = GLASS, ImageTransparency = 0.2, ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(50, 50, 206, 206), SliceScale = 0.55 })
local tipIcon = image(tipCard, ICONS, 8, { Position = UDim2.new(0, 30, 0.5, -3), Size = UDim2.fromOffset(88, 88) })
local tipText = text(tipCard, "", BODY, 25, 8, { Position = UDim2.fromOffset(78, 0), Size = UDim2.new(1, -92, 1, 0), TextScaled = true })
local tipCap = Instance.new("UITextSizeConstraint")
tipCap.MaxTextSize = 25
tipCap.Parent = tipText

-- PLAY (hidden until loaded)
local deployGlow = image(stage, GLOW, 7, { ImageColor3 = Color3.fromRGB(200, 255, 130), ImageTransparency = 0.2, Position = UDim2.fromOffset(500, 456), Size = UDim2.fromOffset(620, 280), Visible = false })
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
deploy.Position = UDim2.fromOffset(500, 456)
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
local hint = text(stage, "", BODY, 19, 9, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(500, 518), Size = UDim2.fromOffset(500, 22), Visible = false })

local function layout()
	-- (this gui reaches the real edges of a phone, the camera's ViewportSize stops at the notch)
	local vp = if gui.AbsoluteSize.X > 0 then gui.AbsoluteSize else Vector2.new(1280, 720)
	stageScale.Scale = math.clamp(math.min(vp.X / 1060, vp.Y / 660), 0.32, 1.6)
	local w = math.max(vp.X, vp.Y * 16 / 9)
	world.Size = UDim2.fromOffset(w, w * 9 / 16)
	jungle.AnchorPoint = Vector2.new(0.5, 1)
	jungle.Size = UDim2.fromOffset(w * 1.04, w * 1.04 * 9 / 16)
	local base = math.min(vp.Y, vp.X * 0.62)
	for _, a in actors do
		a.Hh = base * a.H
		a.W = a.Hh * a.Aspect
	end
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
-- The 3D world is hidden behind the painting: look straight up so the phone doesn't draw it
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
RunService:BindToRenderStep("PH_LoadingCamera", Enum.RenderPriority.Camera.Value + 5, function()
	if not flying then
		return
	end
	camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 400, 930), Vector3.new(0, 1000, 929))
end)

-- every frame: the layers drift, the dinos breathe and hop, the raptor runs, the button pulses
local progress, shown = 0, 0
local animConn = RunService.RenderStepped:Connect(function(dt)
	local c = os.clock()
	rays.Rotation = (c * 5) % 360
	hills.Position = UDim2.fromScale(0.5 + math.sin(c * 0.25) * 0.004, 0.5)
	jungle.Position = UDim2.fromScale(0.5 + math.sin(c * 0.25) * 0.014, 1.012)
	for _, a in actors do
		-- squash and stretch, with a hop now and then
		local s = math.sin(c * 2.6 + a.Phase) * 0.018
		local h = math.max(0, math.sin((c + a.Phase) * 1.1)) ^ 24
		a.F.Size = UDim2.fromOffset(a.W * (1 - s), a.Hh * (1 + s + h * 0.03))
		a.F.Position = UDim2.fromScale(a.X, a.Y - h * 0.035)
		a.F.Rotation = math.sin(c * 1.3 + a.Phase) * 1.2
	end
	for _, e in embers do
		e.Y -= e.Speed * dt
		if e.Y < -0.05 then
			e.Y = 1.05
			e.X = math.random()
		end
		e.F.Position = UDim2.fromScale(e.X + math.sin(c * 1.2 + e.Phase) * e.Sway, e.Y)
		e.F.Size = UDim2.fromOffset(e.Size, e.Size)
		e.F.ImageTransparency = 0.25 + 0.4 * (0.5 + 0.5 * math.sin(c * 4 + e.Phase * 3))
	end
	stripes.Position = UDim2.fromOffset(((c * 50) % 44) - 44, 0)
	-- the bar eases toward the real progress so it always moves smoothly
	shown += (progress - shown) * math.min(1, dt * 6)
	local min = BAR_H - 8
	local w = min + (BAR_W - 8 - min) * shown
	fill.Size = UDim2.new(0, w, 1, -8)
	foot.Position = UDim2.fromOffset(BAR_X + 4 + w - 14, BAR_Y + 2 - math.abs(math.sin(c * 9)) * 9)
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
	return playerGui:FindFirstChild("PH_HUD") ~= nil or os.clock() - preloadStart > 6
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
