-- LobbyUI (v170, lobby place only): the team card while you stand on a play pad (big countdown, faces, one
-- big GO button), the class picker, the MOST NIGHTS board and the screen while you travel. Few words.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Audio = require(Shared.Config.Audio)
local Classes = require(Shared.Config.Classes)
local Icons = require(Shared.Config.Icons)
local Net = require(Shared.Modules.Net)
local Client = script.Parent.Parent
local AudioController = require(Client.Controllers.AudioController)
local ClientData = require(Client.Controllers.ClientData)
local TimeTunnel = require(Client.Controllers.TimeTunnel)
local Cartoon = require(script.Parent.Cartoon)
local NotifyUI = require(script.Parent.NotifyUI)

local LobbyUI = {}

local player = Players.LocalPlayer
local gui: ScreenGui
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

-- Class picker -------------------------------------------------------------------------------------------------

local picker: GuiObject? = nil
local function closePicker()
	if picker then
		picker:Destroy()
		picker = nil
	end
end

local function classCard(grid: Instance, i: number, c: any, active: boolean)
	local b = Cartoon.Card(grid, if active then Cartoon.GREEN elseif c.Own then Cartoon.PURPLE else Color3.fromRGB(70, 80, 130), { Name = c.Id, LayoutOrder = i, SliceScale = 0.3 }, true) :: any
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.AnchorPoint = Vector2.new(0.5, 0)
	img.Position = UDim2.new(0.5, 0, 0, 10)
	img.Size = UDim2.fromOffset(86, 86)
	img.ScaleType = Enum.ScaleType.Fit
	Icons.ClassImage(img, c.Id)
	img.ImageTransparency = if c.Own then 0 else 0.45
	img.Parent = b
	local name = Cartoon.TitleText(b, string.upper(c.Def.Name), 16, {
		TextXAlignment = CENTER,
		TextScaled = true,
		Position = UDim2.fromOffset(8, 100),
		Size = UDim2.new(1, -16, 0, 34),
	})
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 16
	cap.Parent = name
	if active then
		Cartoon.Icon(b, "Check", 34, { Position = UDim2.new(1, -36, 0, 4), ZIndex = 5 })
	elseif not c.Own then
		Cartoon.Icon(b, "Lock", 40, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 54), ZIndex = 5 })
	end
	Cartoon.Bouncy(b)
	b.Activated:Connect(function()
		if active then
			closePicker()
			return
		end
		if not c.Own then
			NotifyUI.Toast("Get it in the open world!", "Info")
			return
		end
		local ok, res = pcall(function()
			return Net.Get("ClassAction"):InvokeServer("SetActive", c.Id)
		end)
		if ok and res and res.Ok then
			sound("PowerUp", 0.7)
			closePicker()
		else
			NotifyUI.Toast(ok and res and res.Message or "Try again!", "Warning")
		end
	end)
end

local function openPicker()
	closePicker()
	local data = ClientData.Get("Classes")
	if not data then
		return
	end
	local p = Cartoon.Card(gui, Cartoon.BLUE, {
		Name = "ClassPicker",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromOffset(640, 400),
		SliceScale = 0.6,
	})
	picker = p
	Cartoon.FitToScreen(p, 640, 430, 24)
	Cartoon.TitleText(p, "PICK A CLASS", 38, { TextXAlignment = CENTER, Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 0, 44) })
	Cartoon.CloseButton(p, closePicker)
	local grid = Instance.new("Frame")
	grid.BackgroundTransparency = 1
	grid.Position = UDim2.fromOffset(20, 68)
	grid.Size = UDim2.new(1, -40, 1, -86)
	grid.Parent = p
	local g = Instance.new("UIGridLayout")
	g.CellSize = UDim2.fromOffset(110, 146)
	g.CellPadding = UDim2.fromOffset(10, 12)
	g.SortOrder = Enum.SortOrder.LayoutOrder
	g.HorizontalAlignment = Enum.HorizontalAlignment.Center
	g.Parent = grid
	local list = {}
	for id, def in Classes.List do
		table.insert(list, { Id = id, Def = def, Own = data.Owned[id] ~= nil })
	end
	table.sort(list, function(a, b)
		if a.Own ~= b.Own then
			return a.Own
		end
		return a.Def.Cost < b.Def.Cost
	end)
	for i, c in list do
		classCard(grid, i, c, data.Active == c.Id)
	end
	Cartoon.PopIn(p)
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
		new.Face = Enum.NormalId.Right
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

local trip: any = nil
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
	shownPad = nil
	closePicker()
	if info.Place == "World" then
		sound("WarpOut")
		teleportGui("OPEN WORLD")
		TweenService:Create(white, TweenInfo.new(0.9), { BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(190, 240, 255) }):Play()
		return
	end
	teleportGui("SURVIVE 30 NIGHTS")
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
		text.Text = "SURVIVE 30 NIGHTS"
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
	drawBoard({})

	Net.Get("Lobby").OnClientEvent:Connect(function(kind, data)
		if kind == "Launch" then
			launch(data)
		elseif kind == "Back" then
			stopTrip(data)
		elseif kind == "Bump" then
			sound("Click")
			NotifyUI.Toast(data, "Warning")
		elseif kind == "Board" and type(data) == "table" then
			drawBoard(data)
		end
	end)
	for _, stand in CollectionService:GetTagged("LobbyClass") do
		local prompt = stand:FindFirstChildWhichIsA("ProximityPrompt", true)
		if prompt then
			prompt.Triggered:Connect(openPicker)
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
