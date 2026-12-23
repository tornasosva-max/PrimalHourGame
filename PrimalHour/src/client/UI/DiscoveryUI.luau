-- DiscoveryUI: landmark fly-by + stamped "LANDMARK LOGGED" card, the Field Log
-- reader, and the fossil brush minigame.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Modules.Net)
local Landmarks = require(Shared.Config.Landmarks)
local FieldLogs = require(Shared.Config.FieldLogs)
local Weapons = require(Shared.Config.Weapons)

local Controllers = script.Parent.Parent.Controllers
local State = require(Controllers.State)
local CameraController = require(Controllers.CameraController)
local UIKit = require(script.Parent.UIKit)
local NotifyUI = require(script.Parent.NotifyUI)
local Theme = UIKit.Theme

local DiscoveryUI = {}

local gui: ScreenGui

local landmarkById = {}
for _, l in Landmarks do
	landmarkById[l.Id] = l
end

-- Landmark card ---------------------------------------------------------------------------------

-- v141: a blue cartoon card under a gold "NEW PLACE FOUND!" ribbon, a map medallion, the place's name
-- in big letters, and a pink FOUND! sticker that slams on
local function showLandmarkCard(def, granted)
	local Cartoon = require(script.Parent.Cartoon)
	local Icons = require(Shared.Config.Icons)
	-- sits above the money row + item slots (bottom-anchored), shrunk on short screens
	local card = Cartoon.Card(gui, Color3.fromRGB(45, 125, 200), {
		Name = "LandmarkCard",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -230),
		Size = UDim2.fromOffset(480, 156),
		SliceScale = 0.42,
	})
	local fit = math.clamp(workspace.CurrentCamera.ViewportSize.Y / 800, 0.55, 1)
	if require(script.Parent.Parent.Controllers.Device).IsMobile() then
		-- v147 phones: smaller, low on the screen just above the quick bar (not over the view)
		fit = math.clamp(workspace.CurrentCamera.ViewportSize.Y / 900, 0.36, 0.55)
		card.Position = UDim2.new(0.5, 0, 1, -66)
	end
	Cartoon.Ribbon(card, "NEW PLACE FOUND!", Color3.fromRGB(245, 175, 35), {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 0),
		Size = UDim2.fromOffset(300, 46),
		ZIndex = 4,
	})
	local medal = Instance.new("ImageLabel")
	medal.BackgroundTransparency = 1
	medal.Image = Icons.Pre.Medallion
	medal.ImageColor3 = Color3.fromRGB(150, 205, 250)
	medal.Position = UDim2.fromOffset(14, 34)
	medal.Size = UDim2.fromOffset(84, 84)
	medal.ZIndex = 2
	medal.Parent = card
	Cartoon.Icon(medal, "Map", 60, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), ZIndex = 3 })
	Cartoon.BodyText(card, string.upper(def.Biome), 13, {
		TextColor3 = Color3.fromRGB(200, 230, 255),
		Position = UDim2.fromOffset(110, 30),
		Size = UDim2.new(1, -124, 0, 16),
		ZIndex = 2,
	})
	local name = Cartoon.TitleText(card, string.upper(def.Name), 28, {
		Position = UDim2.fromOffset(110, 44),
		Size = UDim2.new(1, -124, 0, 32),
		TextScaled = true,
		ZIndex = 2,
	})
	local ncap = Instance.new("UITextSizeConstraint")
	ncap.MaxTextSize = 28
	ncap.Parent = name
	Cartoon.BodyText(card, def.Flavor, 14, {
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(110, 78),
		Size = UDim2.new(1, -124, 0, 40),
		ZIndex = 2,
	})
	if granted and granted.Credits then
		local chip = Cartoon.Card(card, Color3.fromRGB(27, 34, 98), {
			Position = UDim2.fromOffset(110, 120),
			Size = UDim2.fromOffset(130, 28),
			SliceScale = 0.2,
			ZIndex = 2,
		})
		Cartoon.Icon(chip, "Coin", 24, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 4, 0.5, 0), ZIndex = 3 })
		Cartoon.Text(chip, `+{granted.Credits} Coins`, 15, {
			TextColor3 = Color3.fromRGB(255, 215, 80),
			Position = UDim2.fromOffset(32, 0),
			Size = UDim2.new(1, -36, 1, 0),
			ZIndex = 3,
		})
	end

	-- the FOUND! sticker slams on
	local stamp = Cartoon.Sticker(card, "FOUND!", Cartoon.PINK, 92, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -40, 1, -30),
		Rotation = -14,
		ZIndex = 6,
	})
	local stampScale = Instance.new("UIScale")
	stampScale.Scale = 3
	stampScale.Parent = stamp
	stamp.Visible = false

	local cardScale = Instance.new("UIScale")
	cardScale.Scale = 0.85 * fit
	cardScale.Parent = card
	TweenService:Create(cardScale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = fit }):Play()
	task.wait(0.5)
	stamp.Visible = true
	TweenService:Create(stampScale, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 1 }):Play()
	if granted and granted.Credits then
		NotifyUI.Chip("Credits", granted.Credits, 0.2)
	end
	task.wait(4)
	TweenService:Create(cardScale, TweenInfo.new(0.3), { Scale = 0 }):Play()
	task.wait(0.3)
	card:Destroy()
end

local landmarkQueue = {}
local landmarkBusy = false
local function playLandmark(id: string, granted)
	local def = landmarkById[id]
	if not def then
		return
	end
	if landmarkBusy then
		table.insert(landmarkQueue, { id, granted })
		return
	end
	landmarkBusy = true
	local anchor = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Landmarks") and workspace.World.Landmarks:FindFirstChild(id)
	local center = if anchor and anchor.PrimaryPart then anchor.PrimaryPart.Position else Vector3.new(def.Pos.X, 40, def.Pos.Y)
	local finished = false
	CameraController.PlayFlyby(center + Vector3.new(0, 10, 0), 70, 32, 4.5, function()
		finished = true
	end)
	while not finished do
		task.wait()
	end
	showLandmarkCard(def, granted)
	landmarkBusy = false
	local nextOne = table.remove(landmarkQueue, 1)
	if nextOne then
		playLandmark(nextOne[1], nextOne[2])
	end
end

-- Field Log reader --------------------------------------------------------------------------------

local reader: Frame?
local function closeReader()
	if reader then
		reader:Destroy()
		reader = nil
		State.SetMouseFree("FieldLog", false)
	end
end

-- v141: a parchment-coloured cartoon window (journal medallion, title, who wrote it), the note typed
-- out in friendly letters, a blue blueprint chip, and a big CLOSE button
local function openReader(id: string, isNew: boolean)
	local def = FieldLogs.ById[id]
	if not def then
		return
	end
	closeReader()
	State.SetMouseFree("FieldLog", true)
	local Cartoon = require(script.Parent.Cartoon)
	local win = Cartoon.Window({
		Parent = gui,
		Name = "FieldLog",
		Width = 600,
		Height = 340,
		Color = Color3.fromRGB(200, 150, 85),
		Title = def.Title,
		Subtitle = `FIELD LOG {def.Index}/{FieldLogs.Total}  ·  {string.upper(def.Biome)}  ·  by {def.Author}`,
		Icon = "Journal",
		OnClose = closeReader,
	})
	local panel = win.Frame
	panel.Active = true
	reader = panel
	Cartoon.PopIn(panel)
	local body = Cartoon.BodyText(win.Body, def.Text, 17, {
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(18, 14),
		Size = UDim2.new(1, -36, 1, -78),
		ZIndex = 3,
	})
	if def.Blueprint then
		local weapon = Weapons.List[def.Blueprint]
		local chip = Cartoon.Card(win.Body, Cartoon.BLUE, {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 14, 1, -12),
			Size = UDim2.fromOffset(330, 40),
			SliceScale = 0.26,
			ZIndex = 3,
		})
		Cartoon.Icon(chip, "Blueprint", 32, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0), ZIndex = 4 })
		local t = Cartoon.Text(chip, `BLUEPRINT: {weapon and string.upper(weapon.Name) or def.Blueprint}`, 15, {
			Position = UDim2.fromOffset(44, 0),
			Size = UDim2.new(1, -52, 1, 0),
			TextScaled = true,
			ZIndex = 4,
		})
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = 15
		cap.Parent = t
	end
	if isNew then
		Cartoon.Sticker(panel, "NEW!", Cartoon.PINK, 64, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -70, 0, 6),
			ZIndex = 9,
		})
	end
	local close = Cartoon.GlossButton({
		Parent = win.Body,
		Name = "CloseLog",
		Text = if UserInputService.KeyboardEnabled then "CLOSE [E]" else "CLOSE",
		Color = Color3.fromRGB(240, 140, 40),
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -14, 1, -10),
		Size = UDim2.fromOffset(150, 44),
		TextSize = 18,
		ZIndex = 4,
	})
	close.Activated:Connect(closeReader)
	-- Raw input (not ContextActionService): proximity prompts already own the E key.
	local opened = os.clock()
	local conn
	conn = UserInputService.InputBegan:Connect(function(input)
		if reader ~= panel then
			conn:Disconnect()
			return
		end
		if os.clock() - opened > 0.3 and (input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonB or input.KeyCode == Enum.KeyCode.Escape) then
			conn:Disconnect()
			closeReader()
		end
	end)

	-- typewriter (reveals the letters; the text itself is laid out once)
	local total = utf8.len(def.Text) or #def.Text
	body.MaxVisibleGraphemes = 0
	task.spawn(function()
		for i = 2, total + 1, 2 do
			if reader ~= panel then
				return
			end
			body.MaxVisibleGraphemes = i
			task.wait(0.012)
		end
		body.MaxVisibleGraphemes = -1
	end)
end

-- Fossil dig minigame: see DigUI.

function DiscoveryUI.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_Discovery"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 25
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	Net.Get("LandmarkDiscovered").OnClientEvent:Connect(function(id, granted)
		task.spawn(playLandmark, id, granted)
	end)
	Net.Get("FieldLogOpened").OnClientEvent:Connect(openReader)
	Net.Get("FossilDigStart").OnClientEvent:Connect(function(token, zoneSize, hits)
		task.spawn(require(script.Parent.DigUI).Run, gui, token, zoneSize, hits)
	end)
end

return DiscoveryUI
