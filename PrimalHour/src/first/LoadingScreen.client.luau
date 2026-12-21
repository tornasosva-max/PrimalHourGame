-- PRIMAL HOUR loading screen (ReplicatedFirst, runs before everything else).
-- v113 redesign: a cinematic flyover of the valley (gentle handheld sway, warm colour grade,
-- vignette, embers drifting up) behind a painted logo that slams in over a slowly turning
-- sunburst. A stone + amber progress bar with scrolling stripes and a dino footprint at its tip,
-- sliding tip cards, and a big pulsing DEPLOY button. Everything sits on one design "stage"
-- (1000 x 620) scaled to the screen, so phones get the same layout, just smaller.
-- v141: the game's new cartoon kit: glossy clay cards for the bar and tips, Luckiest Guy titles,
-- a big glossy green DEPLOY on a soft glow, and one turning sunburst image (was 16 frames).
-- Loads: the place, the server, your save, your character, then preloads textures, icons and
-- sounds. When done you press DEPLOY (or it goes by itself) and PH_Loaded is set.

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

-- art (copied from Config.Icons: Shared isn't replicated yet when this runs)
local LOGO = "rbxassetid://98873566723897" -- tools/paint_logo.py
local STRIPES = "rbxassetid://134644436923585"
local MEDALLION = "rbxassetid://101748873017767"
local UISHEET = "rbxassetid://124717913769805"
local UI_ICONS = { Footprint = 23, Bone = 20, Fern = 24, Amber = 26, Ammonite = 22, Leaf = 21, Coin = 25, Egg = 30 }
-- v141 cartoon kit (tools/paint_ui_v141.py), the same art as the game's new windows and buttons
local CARD = "rbxassetid://85977653655454" -- glossy plastic card, 9-slice (48,48,208,208)
local BURST = "rbxassetid://103488649156290" -- sunburst rays, fading out
local GLOW = "rbxassetid://121879433493269" -- soft round glow

local ORANGE = Color3.fromRGB(255, 132, 30)
local AMBER = Color3.fromRGB(255, 196, 40)
local INK = Color3.fromRGB(34, 22, 16)
local CREAM = Color3.fromRGB(255, 240, 215)
local CLAY = Color3.fromRGB(86, 67, 57)
local GREEN = Color3.fromRGB(70, 200, 85)
-- v141 fonts (same as the game's theme): Luckiest Guy titles, Gotham Heavy labels, Fredoka body
local TITLE = Font.new("rbxasset://fonts/families/LuckiestGuy.json")
local DISPLAY = Font.new("rbxasset://fonts/families/FredokaOne.json") -- (v163: the game's font, was Gotham)
local BODY = Font.new("rbxasset://fonts/families/FredokaOne.json")

local TIPS = {
	{ "Amber", "Your backpack only holds so much Amber. When it's full, sell it at a trader." },
	{ "Egg", "Wear a dino down in a fight, then play the Lullaby Conch until it falls asleep and capture it for 1.5x the Credits of a kill." },
	{ "Bone", "Nights pay more, and the Blood Moon pays the most. Everything hunts you then!" },
	{ "Leaf", "Hit the glowing weak points for heavy bonus damage." },
	{ "Ammonite", "Each class has its own skill tree. Spend your points in the tablet." },
	{ "Coin", "Log in every day for a Daily Supply crate. Day 7 is the Chronos Cache!" },
	{ "Fern", "Grab a rod at a Fishing Hut. Rare catches can even be guns!" },
	{ "Footprint", "Every biome has a cave in its mountain. The Magma Depths hide the rarest ores... and the meanest dinos!" },
	{ "Bone", "Craft armour at the Crafting Station from dino loot, fish scales or cave ores." },
	{ "Egg", "Collect DNA and you can play as a dinosaur yourself in the Gene Lab." },
}

local function uiIcon(label: ImageLabel, name: string)
	local i = UI_ICONS[name] or 0
	label.Image = UISHEET
	label.ImageRectSize = Vector2.new(128, 128)
	label.ImageRectOffset = Vector2.new((i % 8) * 128, math.floor(i / 8) * 128)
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

---------------------------------------------------------------------------------------------
-- Screen effects (full screen, behind the stage)
---------------------------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "PH_Loading"
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.None -- (v159: bars + shading reach the real screen edges on phones; the content is centred)
gui.ResetOnSpawn = false
gui.DisplayOrder = 1000
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local root = Instance.new("Frame")
root.BackgroundTransparency = 1
root.Size = UDim2.fromScale(1, 1)
root.Parent = gui

local blackout = Instance.new("Frame")
blackout.BackgroundColor3 = Color3.fromRGB(14, 8, 6)
blackout.BorderSizePixel = 0
blackout.Size = UDim2.fromScale(1, 1)
blackout.ZIndex = 1
blackout.Parent = root

local function gradientFrame(color: Color3, rotation: number, keys: { { number } }, z: number)
	local f = Instance.new("Frame")
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	f.ZIndex = z
	f.Parent = root
	local g = Instance.new("UIGradient")
	g.Rotation = rotation
	local seq = {}
	for _, k in keys do
		table.insert(seq, NumberSequenceKeypoint.new(k[1], k[2]))
	end
	g.Transparency = NumberSequence.new(seq)
	g.Parent = f
	return f
end
-- warm sunset grade (top), dark floor (bottom), dark side edges = vignette
gradientFrame(Color3.fromRGB(255, 120, 40), 90, { { 0, 0.55 }, { 0.35, 0.92 }, { 1, 1 } }, 2)
gradientFrame(Color3.fromRGB(10, 4, 2), 90, { { 0, 1 }, { 0.45, 0.85 }, { 0.75, 0.45 }, { 1, 0.1 } }, 2)
gradientFrame(Color3.fromRGB(10, 4, 2), 0, { { 0, 0.25 }, { 0.22, 1 }, { 0.78, 1 }, { 1, 0.25 } }, 2)

-- thin letterbox bars with an ember-glow edge
local letterbox = {}
for _, anchorY in { 0, 1 } do
	local b = Instance.new("Frame")
	b.BackgroundColor3 = Color3.fromRGB(8, 4, 2)
	b.BorderSizePixel = 0
	b.AnchorPoint = Vector2.new(0, anchorY)
	b.Position = UDim2.fromScale(0, anchorY)
	b.Size = UDim2.new(1, 0, 0.06, 0)
	b.ZIndex = 3
	b.Parent = root
	local line = Instance.new("Frame")
	line.BackgroundColor3 = ORANGE
	line.BorderSizePixel = 0
	line.AnchorPoint = Vector2.new(0.5, if anchorY == 0 then 0 else 1)
	line.Position = UDim2.fromScale(0.5, if anchorY == 0 then 1 else 0)
	line.Size = UDim2.new(1, 0, 0, 2)
	line.ZIndex = 3
	line.Parent = b
	local lg = Instance.new("UIGradient")
	lg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.1), NumberSequenceKeypoint.new(1, 1) })
	lg.Parent = line
	table.insert(letterbox, b)
end

-- embers drifting up across the whole screen
local emberLayer = Instance.new("Frame")
emberLayer.BackgroundTransparency = 1
emberLayer.Size = UDim2.fromScale(1, 1)
emberLayer.ZIndex = 3
emberLayer.Parent = root
local embers = {}
for i = 1, 26 do
	local e = Instance.new("Frame")
	e.BorderSizePixel = 0
	e.AnchorPoint = Vector2.new(0.5, 0.5)
	e.BackgroundColor3 = if i % 3 == 0 then AMBER else ORANGE
	e.ZIndex = 3
	corner(e, 99)
	e.Parent = emberLayer
	local glow = stroke(e, 2, Color3.fromRGB(255, 90, 20), 0.5)
	embers[i] = { F = e, Glow = glow, X = math.random(), Y = math.random(), Speed = 0.03 + math.random() * 0.06, Size = 2 + math.random() * 4, Phase = math.random() * 6, Sway = 0.004 + math.random() * 0.01 }
end

---------------------------------------------------------------------------------------------
-- The stage: the title, bar, tips and deploy button, laid out at 1000 x 620 and scaled
---------------------------------------------------------------------------------------------
local stage = Instance.new("Frame")
stage.Name = "Stage"
stage.BackgroundTransparency = 1
stage.AnchorPoint = Vector2.new(0.5, 0.5)
stage.Position = UDim2.fromScale(0.5, 0.5)
stage.Size = UDim2.fromOffset(1000, 620)
stage.ZIndex = 5
stage.Parent = root
local stageScale = Instance.new("UIScale")
stageScale.Parent = stage

-- sunburst behind the logo (v141: one painted sunburst image that turns, was 16 frames)
local rays = Instance.new("ImageLabel")
rays.Name = "Rays"
rays.BackgroundTransparency = 1
rays.Image = BURST
rays.ImageColor3 = Color3.fromRGB(255, 205, 120)
rays.ImageTransparency = 0.4
rays.AnchorPoint = Vector2.new(0.5, 0.5)
rays.Position = UDim2.fromOffset(500, 175)
rays.Size = UDim2.fromOffset(1100, 1100)
rays.ZIndex = 4
rays.Parent = stage
local glowDisc = Instance.new("ImageLabel")
glowDisc.Name = "Glow"
glowDisc.BackgroundTransparency = 1
glowDisc.Image = GLOW
glowDisc.ImageColor3 = Color3.fromRGB(255, 185, 90)
glowDisc.AnchorPoint = Vector2.new(0.5, 0.5)
glowDisc.Position = UDim2.fromOffset(500, 175)
glowDisc.Size = UDim2.fromOffset(860, 480)
glowDisc.ZIndex = 4
glowDisc.Parent = stage

local logo = Instance.new("ImageLabel")
logo.Name = "Logo"
logo.BackgroundTransparency = 1
logo.Image = LOGO
logo.AnchorPoint = Vector2.new(0.5, 0.5)
logo.Position = UDim2.fromOffset(500, 175)
logo.Size = UDim2.fromOffset(760, 285)
logo.ZIndex = 6
logo.ImageTransparency = 1
logo.Parent = stage
local logoScale = Instance.new("UIScale")
logoScale.Scale = 2.2
logoScale.Parent = logo
-- v144: the new, more serious title (TitleCard, also the end of the opening cutscene) takes the
-- painted logo's place. The old logo stays hidden so nothing that animated it has to change.
logo.Visible = false
local TitleCard = require(script.Parent:WaitForChild("TitleCard"))
local titleHolder = Instance.new("Frame")
titleHolder.Name = "TitleHolder"
titleHolder.BackgroundTransparency = 1
titleHolder.AnchorPoint = Vector2.new(0.5, 0.5)
titleHolder.Position = UDim2.fromOffset(500, 196)
titleHolder.Size = UDim2.fromOffset(760, 330)
titleHolder.ZIndex = 6
titleHolder.Parent = stage
local title = TitleCard.new(titleHolder, { ZIndex = 6 })
title:SetScale(0.76)

local kicker = Instance.new("TextLabel")
kicker.BackgroundColor3 = Color3.fromRGB(30, 16, 10)
kicker.BackgroundTransparency = 0.25
kicker.Text = "CHRONOS EXPEDITION  ·  CRETACEOUS ZONE"
kicker.FontFace = DISPLAY
kicker.TextSize = 15
kicker.TextColor3 = AMBER
kicker.AnchorPoint = Vector2.new(0.5, 1)
kicker.Position = UDim2.fromOffset(500, 24)
kicker.Size = UDim2.fromOffset(400, 28)
kicker.ZIndex = 6
kicker.TextTransparency = 1
kicker.BackgroundTransparency = 1
corner(kicker, 14)
kicker.Parent = stage

local subtitle = Instance.new("TextLabel")
subtitle.BackgroundTransparency = 1
subtitle.Text = "HUNT  ·  CAPTURE  ·  SURVIVE THE NIGHT"
subtitle.FontFace = TITLE
subtitle.TextSize = 32
subtitle.TextColor3 = CREAM
subtitle.AnchorPoint = Vector2.new(0.5, 0)
subtitle.Position = UDim2.fromOffset(500, 316)
subtitle.Size = UDim2.fromOffset(760, 36)
subtitle.ZIndex = 6
subtitle.TextTransparency = 1
subtitle.Parent = stage
local subStroke = stroke(subtitle, 3.5, INK, 1)
subtitle.Visible = false -- v144: the title card carries its own line ("SURVIVE THE UNKNOWN")

-- progress: status line, stone slab with an amber bar, scrolling stripes, footprint at the tip
local status = Instance.new("TextLabel")
status.BackgroundTransparency = 1
status.Text = "CONNECTING"
status.FontFace = DISPLAY
status.TextSize = 20
status.TextColor3 = CREAM
status.TextXAlignment = Enum.TextXAlignment.Left
status.Position = UDim2.fromOffset(222, 384)
status.Size = UDim2.fromOffset(460, 24)
status.ZIndex = 6
status.TextTruncate = Enum.TextTruncate.AtEnd
status.Parent = stage
stroke(status, 2.5, INK, 0)
local percent = Instance.new("TextLabel")
percent.BackgroundTransparency = 1
percent.Text = "0%"
percent.FontFace = TITLE
percent.TextSize = 28
percent.TextColor3 = AMBER
percent.TextXAlignment = Enum.TextXAlignment.Right
percent.Position = UDim2.fromOffset(678, 382)
percent.Size = UDim2.fromOffset(100, 26)
percent.ZIndex = 6
percent.Parent = stage
stroke(percent, 2.5, INK, 0)

-- v141: a glossy clay card holding a dark rounded track
local barSlab = Instance.new("ImageLabel")
barSlab.BackgroundTransparency = 1
barSlab.Image = CARD
barSlab.ScaleType = Enum.ScaleType.Slice
barSlab.SliceCenter = Rect.new(48, 48, 208, 208)
barSlab.SliceScale = 0.26
barSlab.ImageColor3 = CLAY
barSlab.Position = UDim2.fromOffset(210, 412)
barSlab.Size = UDim2.fromOffset(580, 46)
barSlab.ZIndex = 6
barSlab.Parent = stage
local track = Instance.new("Frame")
track.BackgroundColor3 = Color3.fromRGB(40, 30, 27)
track.BorderSizePixel = 0
track.Position = UDim2.fromOffset(14, 12)
track.Size = UDim2.new(1, -28, 1, -24)
track.ZIndex = 7
track.ClipsDescendants = true
track.Parent = barSlab
corner(track, 10)
stroke(track, 2, INK, 0)
local fill = Instance.new("Frame")
fill.BackgroundColor3 = ORANGE
fill.BorderSizePixel = 0
fill.Size = UDim2.fromScale(0, 1)
fill.ZIndex = 8
fill.ClipsDescendants = true
fill.Parent = track
corner(fill, 10)
local fillGrad = Instance.new("UIGradient")
fillGrad.Rotation = 90
fillGrad.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 230, 120)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 150, 40)), ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 80, 20)) })
fillGrad.Parent = fill
local stripes = Instance.new("ImageLabel")
stripes.BackgroundTransparency = 1
stripes.Image = STRIPES
stripes.ImageTransparency = 0.8
stripes.ScaleType = Enum.ScaleType.Tile
stripes.TileSize = UDim2.fromOffset(28, 28)
stripes.Size = UDim2.new(0, 1200, 1, 0)
stripes.ZIndex = 9
stripes.Parent = fill
local foot = Instance.new("ImageLabel")
foot.BackgroundTransparency = 1
foot.AnchorPoint = Vector2.new(0.5, 0.5)
foot.Position = UDim2.new(0, 210 + 14, 0, 412 + 23)
foot.Size = UDim2.fromOffset(50, 50)
foot.ZIndex = 10
foot.Parent = stage
uiIcon(foot, "Footprint")

-- tip card
local tipCard = Instance.new("ImageLabel")
tipCard.BackgroundTransparency = 1
tipCard.Image = CARD
tipCard.ScaleType = Enum.ScaleType.Slice
tipCard.SliceCenter = Rect.new(48, 48, 208, 208)
tipCard.SliceScale = 0.32
tipCard.ImageColor3 = CLAY
tipCard.AnchorPoint = Vector2.new(0.5, 0)
tipCard.Position = UDim2.fromOffset(500, 528)
tipCard.Size = UDim2.fromOffset(700, 74)
tipCard.ZIndex = 6
tipCard.Parent = stage
local tipMedal = Instance.new("ImageLabel")
tipMedal.BackgroundTransparency = 1
tipMedal.Image = MEDALLION
tipMedal.ImageColor3 = Color3.fromRGB(255, 205, 110)
tipMedal.AnchorPoint = Vector2.new(0.5, 0.5)
tipMedal.Position = UDim2.new(0, 22, 0.5, 0)
tipMedal.Size = UDim2.fromOffset(84, 84)
tipMedal.ZIndex = 7
tipMedal.Parent = tipCard
local tipIcon = Instance.new("ImageLabel")
tipIcon.BackgroundTransparency = 1
tipIcon.AnchorPoint = Vector2.new(0.5, 0.5)
tipIcon.Position = UDim2.fromScale(0.5, 0.5)
tipIcon.Size = UDim2.fromScale(0.66, 0.66)
tipIcon.ZIndex = 8
tipIcon.Parent = tipMedal
local tipHead = Instance.new("TextLabel")
tipHead.BackgroundTransparency = 1
tipHead.Text = "RANGER TIP"
tipHead.FontFace = TITLE
tipHead.TextSize = 18
tipHead.TextColor3 = AMBER
tipHead.TextXAlignment = Enum.TextXAlignment.Left
tipHead.Position = UDim2.fromOffset(78, 8)
tipHead.Size = UDim2.new(1, -96, 0, 18)
tipHead.ZIndex = 7
tipHead.Parent = tipCard
stroke(tipHead, 2, INK, 0)
local tipText = Instance.new("TextLabel")
tipText.BackgroundTransparency = 1
tipText.Text = ""
tipText.FontFace = BODY
tipText.TextSize = 17
tipText.TextWrapped = true
tipText.TextColor3 = CREAM
tipText.TextXAlignment = Enum.TextXAlignment.Left
tipText.TextYAlignment = Enum.TextYAlignment.Top
tipText.Position = UDim2.fromOffset(78, 28)
tipText.Size = UDim2.new(1, -96, 0, 42)
tipText.ZIndex = 7
tipText.Parent = tipCard
stroke(tipText, 1.5, INK, 0.2)

-- DEPLOY (hidden until loaded): v141 a big glossy green button on a soft glow
local deployGlow = Instance.new("ImageLabel")
deployGlow.BackgroundTransparency = 1
deployGlow.Image = GLOW
deployGlow.ImageColor3 = Color3.fromRGB(190, 255, 120)
deployGlow.ImageTransparency = 0.35
deployGlow.AnchorPoint = Vector2.new(0.5, 0.5)
deployGlow.Position = UDim2.fromOffset(500, 440)
deployGlow.Size = UDim2.fromOffset(560, 230)
deployGlow.ZIndex = 7
deployGlow.Visible = false
deployGlow.Parent = stage
local deploy = Instance.new("ImageButton")
deploy.Name = "Deploy"
deploy.BackgroundTransparency = 1
deploy.AutoButtonColor = false
deploy.Image = CARD
deploy.ScaleType = Enum.ScaleType.Slice
deploy.SliceCenter = Rect.new(48, 48, 208, 208)
deploy.SliceScale = 0.6
deploy.ImageColor3 = GREEN
deploy.AnchorPoint = Vector2.new(0.5, 0.5)
deploy.Position = UDim2.fromOffset(500, 440)
deploy.Size = UDim2.fromOffset(380, 104)
deploy.ZIndex = 8
deploy.Visible = false
deploy.Parent = stage
local deployScale = Instance.new("UIScale")
deployScale.Parent = deploy
local deployText = Instance.new("TextLabel")
deployText.BackgroundTransparency = 1
deployText.Text = "DEPLOY!"
deployText.FontFace = TITLE
deployText.TextSize = 60
deployText.TextColor3 = Color3.new(1, 1, 1)
deployText.Size = UDim2.fromScale(1, 1)
deployText.Position = UDim2.fromOffset(0, 2)
deployText.ZIndex = 10
deployText.Parent = deploy
stroke(deployText, 5, INK, 0)
-- a white shine sweeping across (a gradient on a rounded frame, so it stays inside the button)
local shine = Instance.new("Frame")
shine.BorderSizePixel = 0
shine.BackgroundColor3 = Color3.new(1, 1, 1)
shine.Position = UDim2.fromOffset(6, 6)
shine.Size = UDim2.new(1, -12, 1, -14)
shine.ZIndex = 9
shine.Parent = deploy
corner(shine, 24)
local shineGrad = Instance.new("UIGradient")
shineGrad.Rotation = 18
shineGrad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.42, 1),
	NumberSequenceKeypoint.new(0.5, 0.5),
	NumberSequenceKeypoint.new(0.58, 1),
	NumberSequenceKeypoint.new(1, 1),
})
shineGrad.Offset = Vector2.new(-1, 0)
shineGrad.Parent = shine
local hint = Instance.new("TextLabel")
hint.BackgroundTransparency = 1
hint.Text = ""
hint.FontFace = BODY
hint.TextSize = 18
hint.TextColor3 = CREAM
hint.AnchorPoint = Vector2.new(0.5, 0)
hint.Position = UDim2.fromOffset(500, 500)
hint.Size = UDim2.fromOffset(500, 20)
hint.ZIndex = 8
hint.Visible = false
hint.Parent = stage
stroke(hint, 1.5, INK, 0.2)

local function layout()
	local vp = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or Vector2.new(1280, 720)
	stageScale.Scale = math.clamp(math.min(vp.X / 1060, vp.Y / 660), 0.32, 1.45)
	local short = vp.Y < 560
	for _, b in letterbox do
		b.Size = UDim2.new(1, 0, if short then 0.035 else 0.06, 0)
	end
end
layout()
local layoutConn = workspace.CurrentCamera and workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)

-- the title entrance: logo slams in, the rays and the glow bloom, the lines fade up
task.spawn(function()
	task.wait(0.4)
	task.delay(0.45, function()
		TweenService:Create(kicker, TweenInfo.new(0.5), { TextTransparency = 0, BackgroundTransparency = 0.3 }):Play()
	end)
	title:PlayIntro() -- the letters slam in, claw marks, then the subtitle (silent here)
end)

-- tips: slide out, swap, slide in
task.spawn(function()
	local i = math.random(1, #TIPS)
	while gui.Parent do
		local t = TIPS[i]
		uiIcon(tipIcon, t[1])
		tipText.Text = t[2]
		tipCard.Position = UDim2.fromOffset(500, 560)
		tipCard.ImageTransparency = 1
		TweenService:Create(tipCard, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(500, 528), ImageTransparency = 0 }):Play()
		i = i % #TIPS + 1
		task.wait(6.5)
		TweenService:Create(tipCard, TweenInfo.new(0.3), { Position = UDim2.fromOffset(500, 560), ImageTransparency = 1 }):Play()
		task.wait(0.3)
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
-- Camera flyover: slow drifting shots over the valley with a little handheld sway
---------------------------------------------------------------------------------------------
local SHOTS = {
	-- { from, to, look-at } (studs). Looks at the target while drifting from -> to.
	{ Vector3.new(260, 120, 700), Vector3.new(150, 105, 660), Vector3.new(0, 30, 930) }, -- the outpost (v130: from the front)
	{ Vector3.new(-430, 60, 420), Vector3.new(-520, 52, 330), Vector3.new(-610, 14, 340) }, -- down the river
	{ Vector3.new(950, 360, 300), Vector3.new(950, 340, -200), Vector3.new(0, 0, -100) }, -- wide over the valley
	{ Vector3.new(240, 95, -640), Vector3.new(120, 80, -720), Vector3.new(-40, 40, -1060) }, -- lava fields to the cave
	{ Vector3.new(500, 120, -300), Vector3.new(640, 100, -360), Vector3.new(600, 30, -450) }, -- the swamp
	{ Vector3.new(-380, 140, -200), Vector3.new(-520, 120, -330), Vector3.new(-650, 10, -450) }, -- tar pits
}
local SHOT_TIME = 8

-- StreamingEnabled: ask the server to stream in the areas the flyover looks at
task.spawn(function()
	for _, shot in SHOTS do
		pcall(function()
			player:RequestStreamAroundAsync(shot[3]:Lerp(shot[1], 0.4), 8)
		end)
	end
end)

local camera = workspace.CurrentCamera
local function aboveGround(p: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local hit = workspace:Raycast(Vector3.new(p.X, 1200, p.Z), Vector3.new(0, -1600, 0), params)
	if hit and hit.Position.Y + 30 > p.Y then
		return Vector3.new(p.X, hit.Position.Y + 30, p.Z)
	end
	return p
end

local shotIndex, shotStart = 1, os.clock()
local fixed: { Vector3 } = {}
local function shotCFrame(): CFrame
	local shot = SHOTS[shotIndex]
	local t = math.clamp((os.clock() - shotStart) / SHOT_TIME, 0, 1)
	local e = t * t * (3 - 2 * t)
	local pos = shot[1]:Lerp(shot[2], e)
	if not fixed[shotIndex] then
		fixed[shotIndex] = aboveGround(pos) - pos
	end
	pos += fixed[shotIndex]
	-- handheld sway + a slow roll
	local c = os.clock()
	local sway = Vector3.new(math.sin(c * 0.7) * 0.8, math.sin(c * 0.9 + 1) * 0.5, math.cos(c * 0.6) * 0.8)
	return CFrame.lookAt(pos + sway, shot[3]) * CFrame.Angles(0, 0, math.sin(c * 0.35) * 0.02)
end

local fader = Instance.new("Frame")
fader.BackgroundColor3 = Color3.fromRGB(8, 4, 2)
fader.BackgroundTransparency = 1
fader.BorderSizePixel = 0
fader.Size = UDim2.fromScale(1, 1)
fader.ZIndex = 4
fader.Parent = root

local flying = true
RunService:BindToRenderStep("PH_LoadingCamera", Enum.RenderPriority.Camera.Value + 5, function()
	if not flying then
		return
	end
	camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	local elapsed = os.clock() - shotStart
	camera.FieldOfView = 58 + math.clamp(elapsed / SHOT_TIME, 0, 1) * 6 -- slow push
	if elapsed > SHOT_TIME then
		shotIndex = shotIndex % #SHOTS + 1
		shotStart = os.clock()
		fader.BackgroundTransparency = 0
		TweenService:Create(fader, TweenInfo.new(0.9), { BackgroundTransparency = 1 }):Play()
	elseif elapsed > SHOT_TIME - 0.6 then
		fader.BackgroundTransparency = 1 - (elapsed - (SHOT_TIME - 0.6)) / 0.6
	end
	camera.CFrame = shotCFrame()
end)

-- every frame: rays turn, the logo breathes, embers rise, the stripes scroll, the button pulses
local progress, shown = 0, 0
local animConn = RunService.RenderStepped:Connect(function(dt)
	local c = os.clock()
	rays.Rotation = (c * 6) % 360
	logo.Rotation = math.sin(c * 0.8) * 0.8
	logo.Position = UDim2.fromOffset(500, 175 + math.sin(c * 1.3) * 4)
	glowDisc.ImageTransparency = 0.25 + math.sin(c * 1.7) * 0.08
	for _, e in embers do
		e.Y -= e.Speed * dt
		if e.Y < -0.05 then
			e.Y = 1.05
			e.X = math.random()
		end
		local x = e.X + math.sin(c * 1.4 + e.Phase) * e.Sway
		e.F.Position = UDim2.fromScale(x, e.Y)
		e.F.Size = UDim2.fromOffset(e.Size, e.Size)
		local flicker = 0.25 + 0.35 * (0.5 + 0.5 * math.sin(c * 6 + e.Phase * 3))
		e.F.BackgroundTransparency = flicker + (1 - math.clamp(e.Y * 1.4, 0, 1)) * 0.5
	end
	stripes.Position = UDim2.fromOffset(-((c * 40) % 28) - 28, 0)
	-- the bar eases toward the real progress so it always moves smoothly
	shown += (progress - shown) * math.min(1, dt * 6)
	fill.Size = UDim2.fromScale(shown, 1)
	local w = 580 - 28
	foot.Position = UDim2.fromOffset(210 + 14 + w * shown, 435 + math.abs(math.sin(c * 7)) * -6)
	foot.Rotation = 90 + math.sin(c * 7) * 12
	if deploy.Visible then
		deployScale.Scale = 1 + math.sin(c * 4) * 0.035
		shineGrad.Offset = Vector2.new(((c * 0.8) % 3) - 1, 0) -- sweeps across, then rests off the edge
	end
end)

---------------------------------------------------------------------------------------------
-- Loading steps
---------------------------------------------------------------------------------------------
local dots = 0
local baseText = "CONNECTING"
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

setProgress(0.03, "Connecting to the expedition")
if not game:IsLoaded() then
	game.Loaded:Wait()
end
setProgress(0.15, "Unrolling the map")
waitUntil(function()
	return workspace:FindFirstChildOfClass("Terrain") ~= nil and #workspace:GetChildren() > 3
end, 20)
-- reveal the world behind the title
TweenService:Create(blackout, TweenInfo.new(1.6), { BackgroundTransparency = 1 }):Play()

setProgress(0.25, "Waking up base camp")
waitUntil(function()
	return ReplicatedStorage:GetAttribute("ServerReady") == true
end, 30)
local shared = ReplicatedStorage:WaitForChild("Shared", 30)

setProgress(0.35, "Finding your ranger file")
waitUntil(function()
	return player:GetAttribute("DataLoaded") == true
end, 40)

setProgress(0.45, "Lacing up your boots")
waitUntil(function()
	local c = player.Character
	return c ~= nil and c:FindFirstChild("HumanoidRootPart") ~= nil
end, 30)

-- preload textures, icons and sounds in batches so the bar moves
setProgress(0.5, "Painting the jungle")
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

preload(assets, 0.5, 0.68, "Painting the jungle", false)
preload(images, 0.68, 0.76, "Sharpening the claws", false)
preload(sounds, 0.76, 0.94, "Tuning the roars", true)

setProgress(0.97, "Charging the wrist tablet")
waitUntil(function()
	return playerGui:FindFirstChild("PH_HUD") ~= nil or os.clock() - preloadStart > 6
end, 8)
setProgress(1, "Ready")
task.wait(0.35)

---------------------------------------------------------------------------------------------
-- DEPLOY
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
hint.Text = if UserInputService.TouchEnabled then "Tap to jump into the valley" else "Click DEPLOY or press SPACE"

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
done.Event:Wait()
keyConn:Disconnect()

-- squash the button, punch the logo, fade to black, hand the camera back, fade in on the player
deploy.Active = false
TweenService:Create(deployScale, TweenInfo.new(0.12), { Scale = 0.88 }):Play()
TweenService:Create(logoScale, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 1.5 }):Play()
TweenService:Create(logo, TweenInfo.new(0.5), { ImageTransparency = 1 }):Play()
title:FadeOut(0.45)
local black = TweenService:Create(fader, TweenInfo.new(0.5), { BackgroundTransparency = 0 })
fader.ZIndex = 50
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

for _, child in root:GetChildren() do
	if child ~= fader then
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
if waitAttr("IntroSeen", 4) == false then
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
