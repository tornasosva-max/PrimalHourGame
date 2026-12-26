-- LobbyUI (v170, lobby place only): the team card while you stand on a play pad (big countdown, faces, one
-- big GO button), the CLASSES / SKILLS / SHOP buttons (v179: the open world's own screens, on UI/Tablet; the
-- three stands on the square open the same), the MOST NIGHTS board and the screen while you travel. Few words.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Audio = require(Shared.Config.Audio)
local Icons = require(Shared.Config.Icons)
local Net = require(Shared.Modules.Net)
local Client = script.Parent.Parent
local AudioController = require(Client.Controllers.AudioController)
local ClientData = require(Client.Controllers.ClientData)
local Device = require(Client.Controllers.Device)
local TimeTunnel = require(Client.Controllers.TimeTunnel)
local Cartoon = require(script.Parent.Cartoon)
local NotifyUI = require(script.Parent.NotifyUI)

local LobbyUI = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local trip: any = nil -- while you travel
local WHITE = Color3.new(1, 1, 1)
local CENTER = Enum.TextXAlignment.Center

local function sound(name: string, volume: number?)
	local def = Audio.Intro[name]
	if def then
		AudioController.PlayOneShot(def.Id, (def.Volume or 0.7) * (volume or 1))
	end
end

-- The team card ----------------------------------------------------------------------------------------------

local card: any = {}

local function buildCard()
	local c = Cartoon.Card(gui, Cartoon.BLUE, {
		Name = "TeamCard",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -18),
		Size = UDim2.fromOffset(470, 150),
		SliceScale = 0.45,
		Visible = false,
	})
	Cartoon.FitToScreen(c, 470, 150, 40)
	card.Root = c
	card.Time = Cartoon.TitleText(c, "15", 76, { TextXAlignment = CENTER, Position = UDim2.fromOffset(14, 22), Size = UDim2.fromOffset(120, 96) })
	card.Faces = Instance.new("Frame")
	card.Faces.BackgroundTransparency = 1
	card.Faces.Position = UDim2.fromOffset(142, 16)
	card.Faces.Size = UDim2.fromOffset(310, 50)
	card.Faces.Parent = c
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.Padding = UDim.new(0, 8)
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = card.Faces
	card.Slots = {}
	for i = 1, 5 do
		local s = Instance.new("ImageLabel")
		s.Name = "Slot" .. i
		s.LayoutOrder = i
		s.Size = UDim2.fromOffset(48, 48)
		s.BackgroundColor3 = Cartoon.WELL
		s.BackgroundTransparency = 0.35
		s.Parent = card.Faces
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 14)
		corner.Parent = s
		local st = Instance.new("UIStroke")
		st.Thickness = 3
		st.Color = Cartoon.WELL
		st.Parent = s
		card.Slots[i] = s
	end
	card.Go = Cartoon.GlossButton({ Parent = c, Name = "Go", Text = "GO!", Color = Cartoon.GREEN, Size = UDim2.fromOffset(150, 54), Position = UDim2.fromOffset(142, 78), TextSize = 30 })
	card.Friends, card.FriendsText = Cartoon.GlossButton({ Parent = c, Name = "Friends", Text = "ANYONE", Icon = "Heart", Color = Cartoon.PURPLE, Size = UDim2.fromOffset(152, 54), Position = UDim2.fromOffset(300, 78), TextSize = 20 })
	card.Wait = Cartoon.TitleText(c, "GET READY!", 30, { Position = UDim2.fromOffset(142, 84), Size = UDim2.fromOffset(300, 40), Visible = false })
	Cartoon.CloseButton(c, function()
		Net.Get("Lobby"):FireServer("Leave")
	end, nil, 44)
	card.Go.Activated:Connect(function()
		sound("Click")
		Net.Get("Lobby"):FireServer("Go")
	end)
	card.Friends.Activated:Connect(function()
		sound("Click")
		Net.Get("Lobby"):FireServer("Friends")
	end)
end

local shownPad: Model? = nil
local lastCount, lastTick = 0, -1

local function myPad(): Model?
	local me = tostring(player.UserId)
	for _, m in CollectionService:GetTagged("LobbyPad") do
		if not m:GetAttribute("Leaving") then
			for _, id in string.split(m:GetAttribute("Members") or "", ",") do
				if id == me then
					return m
				end
			end
		end
	end
	return nil
end

local function refreshCard()
	local m = myPad()
	if m ~= shownPad then
		shownPad = m
		card.Root.Visible = m ~= nil
		if m then
			require(script.Parent.Tablet).Close() -- (a menu left open would hide the countdown)
			card.Root.ImageColor3 = (m:FindFirstChild("Top") :: any).Color
			Cartoon.PopIn(card.Root)
			sound("PowerUp", 0.5)
			lastCount, lastTick = m:GetAttribute("Count") or 1, -1
		end
	end
	if not m then
		return
	end
	local ids = string.split(m:GetAttribute("Members") or "", ",")
	local slots = m:GetAttribute("Slots") or 1
	for i, s in card.Slots do
		s.Visible = i <= slots
		local id = tonumber(ids[i] or "")
		s.Image = if id then `rbxthumb://type=AvatarHeadShot&id={math.max(id, 1)}&w=100&h=100` else ""
	end
	if #ids > lastCount then
		sound("Click")
	end
	lastCount = #ids
	local leader = m:GetAttribute("Leader") == player.UserId
	card.Go.Visible = leader
	card.Friends.Visible = leader and slots > 1
	card.FriendsText.Text = if m:GetAttribute("Friends") then "FRIENDS" else "ANYONE"
	card.Friends.ImageColor3 = if m:GetAttribute("Friends") then Cartoon.PINK else Cartoon.PURPLE
	card.Wait.Visible = not leader
	local left = math.max(0, math.ceil((m:GetAttribute("GoAt") or 0) - workspace:GetServerTimeNow()))
	if left ~= lastTick then
		lastTick = left
		card.Time.Text = tostring(left)
		if left <= 5 then
			sound("Tick")
		end
	end
end

-- BACK TO YOUR RUN (v181) --------------------------------------------------------------------------------------------

local back: ImageLabel? = nil
local function showRejoin(run: any?)
	if back then
		back:Destroy()
		back = nil
	end
	if not run or trip then
		return
	end
	local c = Cartoon.Card(gui, Cartoon.GREEN, {
		Name = "Rejoin", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(430, 250), SliceScale = 0.5, ZIndex = 20,
	})
	Cartoon.FitToScreen(c, 430, 250, 40)
	back = c
	Cartoon.Icon(c, "Fire", 92, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), ZIndex = 22 })
	Cartoon.TitleText(c, "YOUR RUN IS STILL ON!", 32, { TextXAlignment = CENTER, Position = UDim2.fromOffset(0, 104), Size = UDim2.new(1, 0, 0, 38), ZIndex = 22 })
	local go = Cartoon.GlossButton({ Parent = c, Name = "Go", Text = `GO BACK: DAY {run.Night}`, Color = Cartoon.BLUE, Size = UDim2.fromOffset(330, 70), Position = UDim2.fromOffset(50, 156), TextSize = 32 })
	for _, d in c:GetDescendants() do
		if d:IsA("GuiObject") and d.ZIndex < 21 then
			d.ZIndex += 21
		end
	end
	go.Activated:Connect(function()
		sound("Click")
		showRejoin(nil)
		Net.Get("Lobby"):FireServer("Rejoin")
	end)
	Cartoon.CloseButton(c, function()
		sound("Click")
		showRejoin(nil)
	end, 24, 48)
	Cartoon.PopIn(c)
	sound("PowerUp", 0.5)
end

-- CLASSES / SKILLS / SHOP ----------------------------------------------------------------------------------------

local menu: Frame
local stars: { [string]: GuiObject } = {}
local emblem: ImageLabel

local function openScreen(what: string, from: Instance?)
	if trip then
		return
	end
	sound("Click")
	local Tablet = require(script.Parent.Tablet)
	if what == "Shop" then
		Tablet.Open("Store", from)
	else
		Tablet.Open("Skills", from)
		require(script.Parent.Apps.SkillsApp).SelectTab(if what == "Skills" then "SkillTree" else "ClassPick")
	end
end

local function refreshMenu()
	local data = ClientData.Get("Classes")
	if not data then
		return
	end
	Icons.ClassImage(emblem, data.Active)
	local entry = data.Owned[data.Active]
	stars.Skills.Visible = entry ~= nil and entry.Points > 0
end

-- three big pictures: on the left on a computer (the player list is on the right), on the right on a phone
-- (the left thumb walks there)
local function buildMenu()
	local touch = Device.IsMobile()
	menu = Instance.new("Frame")
	menu.Name = "Menu"
	menu.BackgroundTransparency = 1
	menu.AnchorPoint = if touch then Vector2.new(1, 0) else Vector2.new(0, 0.5)
	menu.Position = if touch then UDim2.new(1, -16, 0, 14) else UDim2.new(0, 18, 0.5, 0)
	menu.Size = UDim2.fromOffset(104, 330)
	menu.Parent = gui
	local fit = Instance.new("UIScale")
	fit.Parent = menu
	local function rescale()
		local vp = workspace.CurrentCamera.ViewportSize
		fit.Scale = if touch then math.clamp(vp.Y * 0.6 / 330, 0.5, 1.1) else math.clamp(vp.Y / 860, 0.7, 1.15)
	end
	rescale()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	for i, e in { { "Classes", "CLASSES", Cartoon.BLUE }, { "Skills", "SKILLS", Cartoon.PURPLE }, { "Shop", "SHOP", Color3.fromRGB(255, 150, 40) } } do
		local b = Cartoon.Card(menu, e[3], { Name = e[1], Position = UDim2.fromOffset(0, (i - 1) * 112), Size = UDim2.fromOffset(104, 104), SliceScale = 0.34 }, true) :: any
		local pic = Cartoon.Icon(b, if e[1] == "Shop" then "Store" else "Skills", 74, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 40), ZIndex = 3 })
		if e[1] == "Classes" then
			emblem = pic
		end
		Cartoon.TitleText(b, e[2], 20, { TextXAlignment = CENTER, Position = UDim2.fromOffset(0, 74), Size = UDim2.new(1, 0, 0, 22), ZIndex = 4 })
		local star = Cartoon.Icon(b, "Sparkle", 44, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -8, 0, 10), ZIndex = 5, Visible = false })
		stars[e[1]] = star
		Cartoon.Bouncy(b, 1.07, 0.94)
		b.Activated:Connect(function()
			openScreen(e[1])
		end)
	end
	refreshMenu()
	ClientData.Changed:Connect(function(key)
		if key == "Classes" then
			refreshMenu()
		end
	end)
end

-- The board on the wall --------------------------------------------------------------------------------------------

local MEDAL = { Color3.fromRGB(255, 206, 62), Color3.fromRGB(214, 226, 240), Color3.fromRGB(236, 150, 84) }
local function drawBoard(rows: { any })
	local wall = CollectionService:GetTagged("LobbyBoard")[1]
	if not wall then
		return
	end
	local sg = wall:FindFirstChild("Nights") :: SurfaceGui?
	if not sg then
		local new = Instance.new("SurfaceGui")
		new.Name = "Nights"
		new.Face = Enum.NormalId.Front
		new.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		new.PixelsPerStud = 40
		new.LightInfluence = 0
		new.Parent = wall
		sg = new
	end
	local s = sg :: SurfaceGui
	s:ClearAllChildren()
	Cartoon.TitleText(s, "MOST NIGHTS", 70, { TextXAlignment = CENTER, Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 80), TextColor3 = MEDAL[1] })
	if #rows == 0 then
		Cartoon.Icon(s, "Trophy", 170, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 112) })
		Cartoon.TitleText(s, "BE THE FIRST!", 54, { TextXAlignment = CENTER, Position = UDim2.fromOffset(0, 300), Size = UDim2.new(1, 0, 0, 60) })
	end
	for i, row in rows do
		if i > 6 then
			break
		end
		local y = 98 + (i - 1) * 58
		local col = MEDAL[i] or WHITE
		Cartoon.TitleText(s, `{i}. {row.Name}`, 42, { Position = UDim2.fromOffset(34, y), Size = UDim2.new(1, -230, 0, 50), TextColor3 = col, TextTruncate = Enum.TextTruncate.AtEnd })
		Cartoon.TitleText(s, tostring(row.Value), 46, { TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -80, 0, y), Size = UDim2.fromOffset(120, 50), TextColor3 = col })
		Cartoon.Icon(s, "Moon", 44, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -26, 0, y + 2) })
	end
end

-- Travelling ---------------------------------------------------------------------------------------------------------

local function screen(): (Frame, TextLabel)
	local f = Instance.new("Frame")
	f.Name = "White"
	f.BackgroundColor3 = WHITE
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	f.ZIndex = 40
	f.Parent = gui
	local l = Cartoon.TitleText(gui, "", 54, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.84), Size = UDim2.new(1, 0, 0, 70), TextXAlignment = CENTER, ZIndex = 41, Visible = false })
	return f, l
end

local function stopTrip(text: string?)
	local t = trip
	trip = nil
	if not t then
		return
	end
	t.White.BackgroundTransparency = 0
	GuiService.TouchControlsEnabled = true
	menu.Visible = true
	if t.Tunnel then
		t.Tunnel:Destroy()
	end
	t.Text:Destroy()
	require(Client.Controllers.LobbyController).ResetCamera()
	TweenService:Create(t.White, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
	game:GetService("Debris"):AddItem(t.White, 1)
	if text then
		NotifyUI.Toast(text, "Info")
	end
end

-- the screen Roblox keeps showing while the next place loads
local function teleportGui(title: string)
	local tg = Instance.new("ScreenGui")
	tg.Name = "PH_Travel"
	tg.IgnoreGuiInset = true
	tg.DisplayOrder = 2000
	local bg = Instance.new("Frame")
	bg.BackgroundColor3 = Color3.fromRGB(18, 20, 66)
	bg.BorderSizePixel = 0
	bg.Size = UDim2.fromScale(1, 1)
	bg.Parent = tg
	Cartoon.Burst(bg, Color3.fromRGB(60, 110, 255), 1400, { ImageTransparency = 0.6 })
	Cartoon.TitleText(bg, title, 64, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 0, 0, 80), TextXAlignment = CENTER })
	pcall(function()
		TeleportService:SetTeleportGui(tg)
	end)
end

local function launch(info: any)
	if trip then
		return
	end
	local white, text = screen()
	local t = { White = white, Text = text, Tunnel = nil :: any }
	trip = t
	GuiService.TouchControlsEnabled = false
	card.Root.Visible = false
	showRejoin(nil)
	shownPad = nil
	menu.Visible = false
	require(script.Parent.Tablet).Close()
	if info.Place == "World" then
		sound("WarpOut")
		teleportGui("OPEN WORLD")
		TweenService:Create(white, TweenInfo.new(0.9), { BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(190, 240, 255) }):Play()
		return
	end
	teleportGui(info.Title or "SURVIVE 30 NIGHTS")
	sound("Rumble", 0.7)
	sound("PowerUp")
	-- 1. the pad's light swallows you   2. the fall through time
	local cam = workspace.CurrentCamera
	TweenService:Create(cam, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { FieldOfView = 105 }):Play()
	TweenService:Create(white, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 0 }):Play()
	task.wait(0.95)
	if trip ~= t then
		return
	end
	sound("Warp")
	sound("Rush", 0.8)
	t.Tunnel = TimeTunnel.new(info.Ids)
	TweenService:Create(white, TweenInfo.new(0.7), { BackgroundTransparency = 1 }):Play()
	task.wait(1)
	if trip == t then
		text.Text = info.Title or "SURVIVE 30 NIGHTS"
		text.Visible = true
		Cartoon.PopIn(text, 0.3)
		sound("TrailerHit", 0.7)
	end
end

function LobbyUI.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_Lobby"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 20
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	buildCard()
	buildMenu()
	drawBoard({})

	Net.Get("Lobby").OnClientEvent:Connect(function(kind, data)
		if kind == "Launch" then
			launch(data)
		elseif kind == "Back" then
			stopTrip(data)
		elseif kind == "Bump" then
			sound("Click")
			NotifyUI.Toast(data, "Warning")
		elseif kind == "Rejoin" then
			showRejoin(data)
		elseif kind == "Board" and type(data) == "table" then
			drawBoard(data)
		end
	end)
	for _, stand in CollectionService:GetTagged("LobbyStand") do
		local prompt = stand:FindFirstChildWhichIsA("ProximityPrompt", true)
		if prompt then
			prompt.Triggered:Connect(function()
				openScreen(stand:GetAttribute("Opens") or "Classes", stand)
			end)
		end
	end
	local clock = 0
	RunService.Heartbeat:Connect(function(dt)
		clock += dt
		if clock > 0.12 then
			clock = 0
			if not trip then
				refreshCard()
			end
		end
	end)
end

return LobbyUI
