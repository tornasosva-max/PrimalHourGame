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

local function showLandmarkCard(def, granted)
	-- sits above the money row + item slots (bottom-anchored), shrunk on short screens
	local card = UIKit.Panel({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -230),
		Size = UDim2.fromOffset(460, 150),
		Parent = gui,
	})
	local fit = math.clamp(workspace.CurrentCamera.ViewportSize.Y / 800, 0.55, 1)
	UIKit.Stroke(card, Theme.Accent, 2, 0.1)
	UIKit.Scanlines(card, 3)
	UIKit.Label({ Text = "FIELD SURVEY // " .. string.upper(def.Biome), TextColor3 = Theme.TextDim, TextSize = 12, FontFace = Theme.MonoRegular, Position = UDim2.fromOffset(18, 12), Size = UDim2.new(1, -36, 0, 14), Parent = card })
	UIKit.Label({ Text = string.upper(def.Name), FontFace = Theme.Display, TextSize = 30, Position = UDim2.fromOffset(18, 30), Size = UDim2.new(1, -36, 0, 36), Parent = card })
	UIKit.Label({ Text = def.Flavor, FontFace = Theme.MonoRegular, TextSize = 14, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(18, 72), Size = UDim2.new(1, -36, 0, 40), Parent = card })
	if granted and granted.Credits then
		UIKit.Label({ Text = `+{granted.Credits} CR`, TextColor3 = Theme.Accent, TextSize = 16, Position = UDim2.fromOffset(18, 118), Size = UDim2.new(1, -36, 0, 20), Parent = card })
	end

	-- Rubber stamp slams in
	local stamp = UIKit.Label({
		Text = "LANDMARK LOGGED",
		FontFace = Theme.Display,
		TextSize = 24,
		TextColor3 = Theme.Danger,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -110, 1, -34),
		Size = UDim2.fromOffset(220, 40),
		Rotation = -12,
		Parent = card,
	})
	local stroke = UIKit.Stroke(stamp, Theme.Danger, 3, 0)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local stampScale = Instance.new("UIScale")
	stampScale.Scale = 3
	stampScale.Parent = stamp
	stamp.TextTransparency = 1

	local cardScale = Instance.new("UIScale")
	cardScale.Scale = 0.85 * fit
	cardScale.Parent = card
	TweenService:Create(cardScale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = fit }):Play()
	task.wait(0.5)
	TweenService:Create(stampScale, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 1 }):Play()
	TweenService:Create(stamp, TweenInfo.new(0.18), { TextTransparency = 0 }):Play()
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

local function openReader(id: string, isNew: boolean)
	local def = FieldLogs.ById[id]
	if not def then
		return
	end
	closeReader()
	State.SetMouseFree("FieldLog", true)
	local panel = UIKit.Panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(560, 300),
		Parent = gui,
	})
	reader = panel
	UIKit.Stroke(panel, Theme.Accent, 2, 0.1)
	UIKit.Scanlines(panel, 3)
	UIKit.Label({ Text = `FIELD LOG {def.Index}/{FieldLogs.Total}  //  {string.upper(def.Biome)}`, TextColor3 = Theme.TextDim, TextSize = 12, FontFace = Theme.MonoRegular, Position = UDim2.fromOffset(20, 14), Size = UDim2.new(1, -40, 0, 14), Parent = panel })
	UIKit.Label({ Text = def.Title, FontFace = Theme.Display, TextSize = 26, Position = UDim2.fromOffset(20, 32), Size = UDim2.new(1, -40, 0, 30), Parent = panel })
	UIKit.Label({ Text = "REC: " .. def.Author, TextColor3 = Theme.Accent, TextSize = 14, Position = UDim2.fromOffset(20, 64), Size = UDim2.new(1, -40, 0, 16), Parent = panel })
	local body = UIKit.Label({ Text = "", FontFace = Theme.MonoRegular, TextSize = 16, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(20, 92), Size = UDim2.new(1, -40, 0, 140), Parent = panel })
	if def.Blueprint then
		local weapon = Weapons.List[def.Blueprint]
		UIKit.Label({ Text = `BLUEPRINT UNLOCKED: {weapon and string.upper(weapon.Name) or def.Blueprint}`, TextColor3 = Color3.fromRGB(120, 220, 255), TextSize = 15, Position = UDim2.fromOffset(20, 236), Size = UDim2.new(1, -40, 0, 18), Parent = panel })
	end
	if isNew then
		UIKit.Label({ Text = "NEW", TextColor3 = Theme.Accent, FontFace = Theme.Display, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromOffset(20, 14), Size = UDim2.new(1, -40, 0, 18), Parent = panel })
	end
	local close = Instance.new("TextButton")
	close.Text = "CLOSE [E]"
	close.FontFace = Theme.Mono
	close.TextSize = 14
	close.TextColor3 = Theme.Panel
	close.BackgroundColor3 = Theme.Accent
	close.AnchorPoint = Vector2.new(1, 1)
	close.Position = UDim2.new(1, -16, 1, -14)
	close.Size = UDim2.fromOffset(120, 30)
	close.Parent = panel
	UIKit.Corner(close, 6)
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

	-- typewriter
	task.spawn(function()
		local text = def.Text
		for i = 1, #text, 2 do
			if reader ~= panel then
				return
			end
			body.Text = string.sub(text, 1, i + 1)
			task.wait(0.012)
		end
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
