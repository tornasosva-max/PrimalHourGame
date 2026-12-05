-- DownedUI: the downed overlay (bleed-out timer, give-up) and the "SIGNAL LOST"
-- glitch death screen with the killer's Journal sketch and a respawn countdown.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Modules.Net)
local GameConfig = require(Shared.Config.Game)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local State = require(Controllers.State)
local UIKit = require(UI.UIKit)
local Theme = UIKit.Theme

local player = Players.LocalPlayer

local DownedUI = {}

local gui: ScreenGui
local downedFrame: Frame
local downedTimer: TextLabel
local downedBar: Frame

-- Optional: Phase 5 provides a sketch builder for the Dino Journal.
local function sketchFor(species: string?, parent: Instance)
	local ok, DinoSketch = pcall(function()
		return require(UI:FindFirstChild("DinoSketch"))
	end)
	if ok and DinoSketch and species then
		-- the server sends the display name; find the species id
		local id = species
		for key, def in require(Shared.Config.Dinos).List do
			if def.DisplayName == species then
				id = key
			end
		end
		DinoSketch.Draw(parent, id)
	end
end

local function buildDowned()
	downedFrame = Instance.new("Frame")
	downedFrame.Name = "Downed"
	downedFrame.BackgroundColor3 = Color3.fromRGB(80, 0, 0)
	downedFrame.BackgroundTransparency = 0.75
	downedFrame.Size = UDim2.fromScale(1, 1)
	downedFrame.Visible = false
	downedFrame.Parent = gui

	local panel = UIKit.Panel({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.62, 0), Size = UDim2.fromOffset(420, 110), Parent = downedFrame })
	UIKit.Stroke(panel, Theme.Danger, 2, 0.1)
	UIKit.Label({ Text = "DOWNED", FontFace = Theme.Display, TextSize = 34, TextColor3 = Theme.Danger, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 36), Parent = panel })
	downedTimer = UIKit.Label({ Text = "BLEEDING OUT 0:30", TextXAlignment = Enum.TextXAlignment.Center, TextSize = 15, Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 0, 18), Parent = panel })
	local track = Instance.new("Frame")
	track.BackgroundColor3 = Theme.PanelLight
	track.BorderSizePixel = 0
	track.Position = UDim2.fromOffset(20, 68)
	track.Size = UDim2.new(1, -40, 0, 6)
	track.Parent = panel
	downedBar = Instance.new("Frame")
	downedBar.BackgroundColor3 = Theme.Danger
	downedBar.BorderSizePixel = 0
	downedBar.Size = UDim2.fromScale(1, 1)
	downedBar.Parent = track
	local mobile = require(Controllers.Device).IsMobile()
	UIKit.Label({ Text = if mobile then "Crawl to a teammate. Hold GIVE UP to respawn." else "Crawl to a teammate. Hold [X] to give up.", TextColor3 = Theme.TextDim, TextSize = 12, FontFace = Theme.MonoRegular, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 82), Size = UDim2.new(1, 0, 0, 16), Parent = panel })
	if mobile then
		-- phones: higher up and smaller so it never sits under the thumb buttons
		panel.Position = UDim2.new(0.5, 0, 0.18, 0)
		local s = Instance.new("UIScale")
		s.Scale = math.clamp(workspace.CurrentCamera.ViewportSize.Y / 560, 0.62, 1)
		s.Parent = panel
	end

	-- Revive Here (dev product): a medevac drone picks you up on the spot
	local revive = Instance.new("TextButton")
	revive.Name = "ReviveHere"
	revive.AnchorPoint = Vector2.new(0.5, 0)
	revive.Position = UDim2.new(0.5, 0, 1, 10)
	revive.Size = UDim2.fromOffset(240, 34)
	revive.BackgroundColor3 = Theme.Accent
	revive.TextColor3 = Theme.Panel
	revive.FontFace = Theme.Mono
	revive.TextSize = 14
	revive.Text = `REVIVE HERE  R$ {require(Shared.Config.Products).DevProducts.ReviveHere.Robux}`
	revive.Parent = panel
	UIKit.Corner(revive, 6)
	revive.Activated:Connect(function()
		require(UI.ShopKit).Invoke("Store", "Prompt", "Product", "ReviveHere")
	end)
end

local function showDeath(species: string?, respawnSeconds: number)
	local screen = Instance.new("Frame")
	screen.Name = "SignalLost"
	screen.BackgroundColor3 = Color3.fromRGB(6, 8, 6)
	screen.BackgroundTransparency = 1
	screen.Size = UDim2.fromScale(1, 1)
	screen.ZIndex = 50
	screen.Parent = gui
	TweenService:Create(screen, TweenInfo.new(0.6), { BackgroundTransparency = 0.05 }):Play()

	-- RGB-split glitch title
	local titles = {}
	for i, color in { Color3.fromRGB(255, 40, 60), Color3.fromRGB(40, 220, 255), Theme.Text } do
		local t = UIKit.Label({ Text = "SIGNAL LOST", FontFace = Theme.Display, TextSize = 64, TextColor3 = color, TextTransparency = if i < 3 then 0.35 else 0, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.fromOffset(700, 80), ZIndex = 52 + i, Parent = screen })
		titles[i] = t
	end
	UIKit.Label({ Text = if species then `KILLED BY: {string.upper(species)}` else "VITALS FLATLINED", TextColor3 = Theme.Danger, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.38), Size = UDim2.fromOffset(600, 24), ZIndex = 55, Parent = screen })
	local sketch = Instance.new("Frame")
	sketch.BackgroundTransparency = 1
	sketch.AnchorPoint = Vector2.new(0.5, 0.5)
	sketch.Position = UDim2.fromScale(0.5, 0.56)
	sketch.Size = UDim2.fromOffset(320, 180)
	sketch.ZIndex = 55
	sketch.Parent = screen
	sketchFor(species, sketch)
	local countdown = UIKit.Label({ Text = "", TextSize = 16, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.76), Size = UDim2.fromOffset(600, 24), ZIndex = 55, Parent = screen })

	-- noise bars
	local bars = {}
	for i = 1, 10 do
		local b = Instance.new("Frame")
		b.BorderSizePixel = 0
		b.BackgroundColor3 = Color3.fromRGB(200, 210, 190)
		b.BackgroundTransparency = 0.85
		b.ZIndex = 51
		b.Parent = screen
		bars[i] = b
	end

	local started = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - started
		for i, title in titles do
			if i < 3 then
				local jitter = (math.random() < 0.2) and math.random(-14, 14) or math.random(-3, 3)
				title.Position = UDim2.new(0.5, jitter * (i == 1 and 1 or -1), 0.3, math.random(-2, 2))
			end
		end
		for _, b in bars do
			if math.random() < 0.3 then
				b.Position = UDim2.new(0, 0, math.random(), 0)
				b.Size = UDim2.new(1, 0, 0, math.random(1, 6))
			end
		end
		local left = math.max(0, math.ceil(respawnSeconds - t))
		countdown.Text = `RE-ESTABLISHING LINK AT OUTPOST IN {left}`
	end)
	player.CharacterAdded:Once(function()
		conn:Disconnect()
		TweenService:Create(screen, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
		for _, c in screen:GetDescendants() do
			if c:IsA("TextLabel") then
				TweenService:Create(c, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
			end
		end
		task.wait(0.6)
		screen:Destroy()
	end)
end

function DownedUI.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_Downed"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 60
	gui.Parent = player:WaitForChild("PlayerGui")
	buildDowned()

	local giveUpHeld = 0
	RunService.RenderStepped:Connect(function(dt)
		local character = player.Character
		local downed = State.Downed and character ~= nil
		if downedFrame.Visible ~= downed then
			State.SetMouseFree("Downed", downed) -- so the Revive Here button can be clicked
		end
		downedFrame.Visible = downed
		if downed then
			local untilTime = character:GetAttribute("DownedUntil") or 0
			local left = math.max(0, untilTime - workspace:GetServerTimeNow())
			downedTimer.Text = string.format("BLEEDING OUT 0:%02d", math.ceil(left))
			downedBar.Size = UDim2.fromScale(left / GameConfig.Downed.BleedOutSeconds, 1)
			if UserInputService:IsKeyDown(Enum.KeyCode.X) or State.MobileGiveUp then
				giveUpHeld += dt
				if giveUpHeld > 1.5 then
					giveUpHeld = -10
					Net.Get("GiveUp"):FireServer()
				end
			else
				giveUpHeld = 0
			end
		end
	end)

	Net.Get("PlayerDied").OnClientEvent:Connect(function(species, respawnSeconds)
		showDeath(species, respawnSeconds or GameConfig.Downed.RespawnSeconds)
	end)
end

return DownedUI
