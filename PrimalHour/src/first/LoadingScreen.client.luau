-- PRIMAL HOUR loading screen (ReplicatedFirst, runs before everything else).
-- Cinematic camera flyover of the map behind the title while the game loads: the place,
-- the server, your save, your character, then a preload of textures, icons and sounds.
-- When it's done you press DEPLOY (or it continues by itself) and the player attribute
-- PH_Loaded is set so the rest of the UI (daily supply, controls card) knows to show.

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

local ORANGE = Color3.fromRGB(255, 122, 26)
local TEXT = Color3.fromRGB(232, 234, 220)
local DIM = Color3.fromRGB(150, 156, 138)
local DISPLAY = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy)
local MONO = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)

local TIPS = {
	"Your backpack only holds so much Amber. When it's full, sell at a trader or the outpost.",
	"Tranquilize a dino and capture it alive for a bigger payout than a kill.",
	"Nights pay more, and the Blood Moon pays the most. Everything hunts you then.",
	"Throwables go on G, med items on H. Buy them at the Gear terminal.",
	"Passengers can shoot from vehicles. Bring a friend with a rifle.",
	"Running out of stamina just drops you to walking speed. Let it refill.",
	"Hit weak points (the glowing spots) for heavy bonus damage.",
	"Each class has its own skill tree. Spend skill points in the tablet (T).",
	"Log in every day for a Daily Supply crate. Day 7 is the Chronos Cache.",
	"Vehicles can be wrecked. Watch the HP bar and repair them when you get out.",
}

---------------------------------------------------------------------------------------------
-- UI
---------------------------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "PH_Loading"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 1000
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local root = Instance.new("Frame")
root.BackgroundTransparency = 1
root.Size = UDim2.fromScale(1, 1)
root.Parent = gui

-- solid black until the world is visible behind us
local blackout = Instance.new("Frame")
blackout.BackgroundColor3 = Color3.new(0, 0, 0)
blackout.BorderSizePixel = 0
blackout.Size = UDim2.fromScale(1, 1)
blackout.ZIndex = 1
blackout.Parent = root

-- vignette: a dark band through the middle behind the centered title, darker edges
local function gradientFrame(rotation: number, keys: { { number } }, z: number)
	local f = Instance.new("Frame")
	f.BackgroundColor3 = Color3.new(0, 0, 0)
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
gradientFrame(90, { { 0, 1 }, { 0.3, 0.75 }, { 0.5, 0.45 }, { 0.7, 0.6 }, { 1, 0.15 } }, 2)
gradientFrame(0, { { 0, 0.35 }, { 0.25, 1 }, { 0.75, 1 }, { 1, 0.35 } }, 2)

-- letterbox bars
local function bar(anchorY: number)
	local b = Instance.new("Frame")
	b.BackgroundColor3 = Color3.new(0, 0, 0)
	b.BorderSizePixel = 0
	b.AnchorPoint = Vector2.new(0, anchorY)
	b.Position = UDim2.fromScale(0, anchorY)
	b.Size = UDim2.new(1, 0, 0.08, 0)
	b.ZIndex = 3
	b.Parent = root
	return b
end
bar(0)
bar(1)

local function label(props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.TextColor3 = TEXT
	l.FontFace = MONO
	l.TextXAlignment = Enum.TextXAlignment.Center
	l.ZIndex = 5
	for k, v in props do
		(l :: any)[k] = v
	end
	-- the title texts live inside titleBlock; only default to root when no parent was given
	if props.Parent == nil then
		l.Parent = root
	end
	return l
end

local titleBlock = Instance.new("Frame")
titleBlock.BackgroundTransparency = 1
titleBlock.AnchorPoint = Vector2.new(0.5, 0.5)
titleBlock.Position = UDim2.fromScale(0.5, 0.4)
titleBlock.Size = UDim2.fromScale(0.86, 0.36)
titleBlock.ZIndex = 5
titleBlock.Parent = root

local kicker = label({ Text = "CHRONOS EXPEDITION · CRETACEOUS ZONE", TextColor3 = ORANGE, TextScaled = true, Size = UDim2.new(1, 0, 0.09, 0), Parent = titleBlock })
local kc = Instance.new("UITextSizeConstraint")
kc.MaxTextSize = 20
kc.Parent = kicker

local title = label({ Text = "PRIMAL HOUR", FontFace = DISPLAY, TextScaled = true, Position = UDim2.fromScale(0, 0.1), Size = UDim2.new(1, 0, 0.58, 0), Parent = titleBlock })
local tc = Instance.new("UITextSizeConstraint")
tc.MaxTextSize = 160
tc.Parent = title
local titleStroke = Instance.new("UIStroke")
titleStroke.Thickness = 4
titleStroke.Color = Color3.new(0, 0, 0)
titleStroke.Transparency = 0.25
titleStroke.Parent = title

local rule = Instance.new("Frame")
rule.BackgroundColor3 = ORANGE
rule.BorderSizePixel = 0
rule.AnchorPoint = Vector2.new(0.5, 0)
rule.Position = UDim2.fromScale(0.5, 0.72)
rule.Size = UDim2.new(0, 0, 0, 3)
rule.ZIndex = 5
rule.Parent = titleBlock

local subtitle = label({ Text = "Hunt. Capture. Survive the night.", FontFace = DISPLAY, TextColor3 = DIM, TextScaled = true, Position = UDim2.fromScale(0, 0.79), Size = UDim2.new(1, 0, 0.13, 0), Parent = titleBlock })
local sc = Instance.new("UITextSizeConstraint")
sc.MaxTextSize = 26
sc.Parent = subtitle

-- progress area (centered under the title)
local progressBack = Instance.new("Frame")
progressBack.BackgroundColor3 = Color3.fromRGB(40, 42, 38)
progressBack.BackgroundTransparency = 0.2
progressBack.BorderSizePixel = 0
progressBack.AnchorPoint = Vector2.new(0.5, 0)
progressBack.Position = UDim2.fromScale(0.5, 0.68)
progressBack.Size = UDim2.new(0.4, 0, 0, 5)
progressBack.ZIndex = 5
progressBack.Parent = root
local progressFill = Instance.new("Frame")
progressFill.BackgroundColor3 = ORANGE
progressFill.BorderSizePixel = 0
progressFill.Size = UDim2.fromScale(0, 1)
progressFill.ZIndex = 6
progressFill.Parent = progressBack

local status = label({ Text = "CONNECTING", TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.3, 0, 0.68, -6), Size = UDim2.new(0.4, -60, 0, 16) })
status.TextTruncate = Enum.TextTruncate.AtEnd
local percent = label({ Text = "0%", TextSize = 14, TextColor3 = ORANGE, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.7, -60, 0.68, -6), Size = UDim2.new(0, 60, 0, 16) })

local tip = label({ Text = "", TextSize = 14, TextColor3 = DIM, TextWrapped = true, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.92, -14), Size = UDim2.new(0.6, 0, 0, 36) })
tip.TextYAlignment = Enum.TextYAlignment.Bottom

local deploy = Instance.new("TextButton")
deploy.Name = "Deploy"
deploy.Text = "DEPLOY"
deploy.FontFace = DISPLAY
deploy.TextSize = 34
deploy.TextColor3 = Color3.fromRGB(34, 38, 30)
deploy.BackgroundColor3 = ORANGE
deploy.AutoButtonColor = true
deploy.AnchorPoint = Vector2.new(0.5, 0)
deploy.Position = UDim2.fromScale(0.5, 0.64)
deploy.Size = UDim2.fromOffset(320, 72)
deploy.Visible = false
deploy.ZIndex = 6
deploy.Parent = root
local dc = Instance.new("UICorner")
dc.CornerRadius = UDim.new(0, 8)
dc.Parent = deploy
local ds = Instance.new("UIStroke")
ds.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
ds.Color = Color3.fromRGB(255, 190, 120)
ds.Thickness = 2
ds.Transparency = 0.3
ds.Parent = deploy
local hint = label({ Text = "", TextSize = 14, TextColor3 = DIM, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.64, 82), Size = UDim2.new(0.5, 0, 0, 18) })

-- Short screens (phones in landscape): a tighter, evenly spaced column so nothing overlaps.
-- Pixel budget at 390 px tall: title 39-195, status/bar 241-257 (deploy 234-286), tip 334-362.
local letterbox = {}
for _, b in root:GetChildren() do
	if b:IsA("Frame") and b.ZIndex == 3 then
		table.insert(letterbox, b)
	end
end
local function layout()
	local vp = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or Vector2.new(1280, 720)
	local short = vp.Y < 560
	for _, b in letterbox do
		b.Size = UDim2.new(1, 0, if short then 0.05 else 0.08, 0)
	end
	titleBlock.Position = UDim2.fromScale(0.5, if short then 0.3 else 0.4)
	titleBlock.Size = UDim2.fromScale(if short then 0.8 else 0.86, if short then 0.4 else 0.36)
	kc.MaxTextSize = if short then 13 else 20
	sc.MaxTextSize = if short then 16 else 26
	local barY = if short then 0.66 else 0.68
	local barW = if short then 0.5 else 0.4
	progressBack.Position = UDim2.fromScale(0.5, barY)
	progressBack.Size = UDim2.new(barW, 0, 0, if short then 4 else 5)
	local textSize = if short then 12 else 14
	status.TextSize = textSize
	percent.TextSize = textSize
	status.Position = UDim2.new(0.5 - barW / 2, 0, barY, -5)
	status.Size = UDim2.new(barW, -50, 0, textSize + 2)
	percent.Position = UDim2.new(0.5 + barW / 2, -50, barY, -5)
	percent.Size = UDim2.new(0, 50, 0, textSize + 2)
	tip.TextSize = textSize
	tip.Position = UDim2.new(0.5, 0, if short then 0.95 else 0.92, if short then -8 else -14)
	tip.Size = UDim2.new(if short then 0.8 else 0.6, 0, 0, if short then 30 else 36)
	local deployY = if short then 0.6 else 0.64
	deploy.Position = UDim2.fromScale(0.5, deployY)
	deploy.Size = if short then UDim2.fromOffset(220, 52) else UDim2.fromOffset(320, 72)
	deploy.TextSize = if short then 26 else 34
	hint.TextSize = textSize
	hint.Position = UDim2.new(0.5, 0, deployY, if short then 58 else 82)
end
layout()
local layoutConn = workspace.CurrentCamera and workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)

TweenService:Create(rule, TweenInfo.new(1.6, Enum.EasingStyle.Quart), { Size = UDim2.new(0.42, 0, 0, 3) }):Play()

task.spawn(function()
	local i = math.random(1, #TIPS)
	while gui.Parent do
		tip.Text = "TIP  ·  " .. TIPS[i]
		i = i % #TIPS + 1
		task.wait(6)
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
	if not loading or not g:IsA("ScreenGui") or g == gui or wanted[g] ~= nil then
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
-- Camera flyover: slow drifting shots over the outpost and the biomes.
---------------------------------------------------------------------------------------------
local SHOTS = {
	-- { from, to, look-at } (studs). Looks at the target while drifting from -> to.
	{ Vector3.new(230, 110, 1180), Vector3.new(120, 95, 1140), Vector3.new(0, 30, 900) }, -- the outpost
	{ Vector3.new(-120, 70, 640), Vector3.new(-320, 80, 520), Vector3.new(-650, 20, 300) }, -- toward the west biome
	{ Vector3.new(950, 360, 300), Vector3.new(950, 340, -200), Vector3.new(0, 0, -100) }, -- wide over the map
	{ Vector3.new(380, 120, -520), Vector3.new(220, 110, -600), Vector3.new(0, 40, -850) }, -- the far south
	{ Vector3.new(-380, 140, -200), Vector3.new(-520, 120, -330), Vector3.new(-650, 10, -450) },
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
	return CFrame.lookAt(pos, shot[3])
end

local fader = Instance.new("Frame")
fader.BackgroundColor3 = Color3.new(0, 0, 0)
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
	camera.FieldOfView = 60
	local elapsed = os.clock() - shotStart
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

---------------------------------------------------------------------------------------------
-- Loading steps
---------------------------------------------------------------------------------------------
local progress = 0
local function setProgress(k: number, text: string)
	progress = math.max(progress, k)
	status.Text = string.upper(text)
	percent.Text = `{math.floor(progress * 100)}%`
	TweenService:Create(progressFill, TweenInfo.new(0.35), { Size = UDim2.fromScale(progress, 1) }):Play()
end

local function waitUntil(fn: () -> boolean, timeout: number)
	local t0 = os.clock()
	while not fn() and os.clock() - t0 < timeout do
		task.wait(0.1)
	end
end

setProgress(0.03, "Connecting to the expedition server")
if not game:IsLoaded() then
	game.Loaded:Wait()
end
setProgress(0.15, "Loading the map")
waitUntil(function()
	return workspace:FindFirstChildOfClass("Terrain") ~= nil and #workspace:GetChildren() > 3
end, 20)
-- reveal the world behind the title
TweenService:Create(blackout, TweenInfo.new(1.4), { BackgroundTransparency = 1 }):Play()

setProgress(0.25, "Waiting for base camp")
waitUntil(function()
	return ReplicatedStorage:GetAttribute("ServerReady") == true
end, 30)
local shared = ReplicatedStorage:WaitForChild("Shared", 30)

setProgress(0.35, "Loading your hunter file")
waitUntil(function()
	return player:GetAttribute("DataLoaded") == true
end, 40)

setProgress(0.45, "Preparing your character")
waitUntil(function()
	local c = player.Character
	return c ~= nil and c:FindFirstChild("HumanoidRootPart") ~= nil
end, 30)

-- preload textures, icons and sounds in batches so the bar moves
setProgress(0.5, "Loading textures")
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
local function preload(list: { any }, from: number, to: number, text: string)
	local batch = 12
	local n = #list
	if n == 0 then
		setProgress(to, text)
		return
	end
	for i = 1, n, batch do
		local chunk = {}
		for j = i, math.min(n, i + batch - 1) do
			local v = list[j]
			if type(v) == "string" then
				local s = Instance.new(if text == "Loading sounds" then "Sound" else "Decal")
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

preload(assets, 0.5, 0.68, "Loading textures")
preload(images, 0.68, 0.76, "Loading icons")
preload(sounds, 0.76, 0.94, "Loading sounds")

setProgress(0.97, "Calibrating the wrist tablet")
waitUntil(function()
	return playerGui:FindFirstChild("PH_HUD") ~= nil or os.clock() - preloadStart > 6
end, 8)
setProgress(1, "Ready")

---------------------------------------------------------------------------------------------
-- DEPLOY
---------------------------------------------------------------------------------------------
status.Text = "READY TO DEPLOY"
progressBack.Visible = false
percent.Visible = false
status.Visible = false
deploy.Visible = true
hint.Text = if UserInputService.TouchEnabled then "Tap to deploy" else "Click DEPLOY or press SPACE"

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

-- fade out to black, hand the camera back, fade in on the player
deploy.Active = false
local black = TweenService:Create(fader, TweenInfo.new(0.5), { BackgroundTransparency = 0 })
fader.ZIndex = 50
black:Play()
task.wait(0.55)
fader.BackgroundTransparency = 0
flying = false
RunService:UnbindFromRenderStep("PH_LoadingCamera")
ContextActionService:UnbindAction("PH_LoadingSink")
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
