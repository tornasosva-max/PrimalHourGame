-- PhaseUI: the sun/moon dial with countdown (top center) and the big phase banner
-- that slides in from the top when the time of day changes. Also shows server
-- announcements sent through the Announce remote.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local DayNight = require(Shared.Config.DayNight)
local Clock = require(Shared.Modules.DayNightClock)
local Net = require(Shared.Modules.Net)

local UIKit = require(script.Parent.UIKit)
local Theme = UIKit.Theme

local player = Players.LocalPlayer

local PhaseUI = {}

local gui: ScreenGui
local dial = {} :: { Frame: Frame, IconHolder: Frame, Name: TextLabel, Countdown: TextLabel, Bar: Frame, IconKind: string? }
local bannerQueue: { { Icon: string, Title: string, Subtitle: string, Color: Color3? } } = {}
local bannerBusy = false

local function iconForPhase(phase: string, bloodMoon: boolean): string
	if phase == "Night" then
		return bloodMoon and "BloodMoon" or "Moon"
	elseif phase == "Dusk" then
		return "Dusk"
	end
	return "Sun"
end

-- Dial ------------------------------------------------------------------------------

local function buildDial()
	local frame = UIKit.Panel({
		Name = "PhaseDial",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 6),
		Size = UDim2.fromOffset(230, 46),
		Parent = gui,
	})
	UIKit.Stroke(frame, Theme.Accent, 1, 0.55)

	local iconHolder = Instance.new("Frame")
	iconHolder.BackgroundTransparency = 1
	iconHolder.Position = UDim2.fromOffset(8, 7)
	iconHolder.Size = UDim2.fromOffset(32, 32)
	iconHolder.Parent = frame

	local name = UIKit.Label({
		Name = "Phase",
		Position = UDim2.fromOffset(48, 5),
		Size = UDim2.new(1, -56, 0, 18),
		FontFace = Theme.Mono,
		TextSize = 15,
		TextColor3 = Theme.Text,
		Parent = frame,
	})
	local countdown = UIKit.Label({
		Name = "Countdown",
		Position = UDim2.fromOffset(48, 22),
		Size = UDim2.new(1, -56, 0, 16),
		FontFace = Theme.MonoRegular,
		TextSize = 13,
		TextColor3 = Theme.TextDim,
		Parent = frame,
	})

	local track = Instance.new("Frame")
	track.BackgroundColor3 = Theme.PanelLight
	track.BorderSizePixel = 0
	track.AnchorPoint = Vector2.new(0, 1)
	track.Position = UDim2.new(0, 10, 1, -4)
	track.Size = UDim2.new(1, -20, 0, 2)
	track.Parent = frame
	local bar = Instance.new("Frame")
	bar.BackgroundColor3 = Theme.Accent
	bar.BorderSizePixel = 0
	bar.Size = UDim2.fromScale(0, 1)
	bar.Parent = track

	dial.Frame = frame
	dial.IconHolder = iconHolder
	dial.Name = name
	dial.Countdown = countdown
	dial.Bar = bar
end

local function updateDial()
	local info = Clock.GetPhaseInfo(Clock.GetCycleTime())
	local bloodMoon = Clock.IsBloodMoon() and info.Name == "Night"
	local kind = iconForPhase(info.Name, bloodMoon)
	if kind ~= dial.IconKind then
		dial.IconKind = kind
		dial.IconHolder:ClearAllChildren()
		UIKit.PhaseIcon(dial.IconHolder, kind, 32, Theme.Panel)
	end
	dial.Name.Text = if bloodMoon then "BLOOD MOON" else string.upper(info.Name)
	dial.Name.TextColor3 = if bloodMoon then Theme.Danger else Theme.Text
	dial.Countdown.Text = `{string.upper(info.NextName)} IN {Clock.FormatTime(info.Remaining)}`
	dial.Bar.Size = UDim2.fromScale(info.Progress, 1)
end

-- Banner ----------------------------------------------------------------------------

local function playBanner(data)
	bannerBusy = true

	local banner = UIKit.Panel({
		Name = "PhaseBanner",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -160),
		Size = UDim2.fromOffset(540, 112),
		Parent = gui,
	})
	local accentColor = data.Color or Theme.Accent
	UIKit.Stroke(banner, accentColor, 2, 0.1)
	UIKit.Scanlines(banner, 3)

	local stripe = Instance.new("Frame")
	stripe.BackgroundColor3 = accentColor
	stripe.BorderSizePixel = 0
	stripe.Size = UDim2.new(0, 6, 1, -20)
	stripe.Position = UDim2.fromOffset(10, 10)
	stripe.Parent = banner
	UIKit.Corner(stripe, 3)

	local iconHolder = Instance.new("Frame")
	iconHolder.BackgroundTransparency = 1
	iconHolder.Position = UDim2.fromOffset(28, 18)
	iconHolder.Size = UDim2.fromOffset(76, 76)
	iconHolder.Parent = banner
	local icon = UIKit.PhaseIcon(iconHolder, data.Icon, 76, Theme.Panel)

	UIKit.Label({
		Text = data.Title,
		FontFace = Theme.Display,
		TextSize = 40,
		TextColor3 = accentColor,
		Position = UDim2.fromOffset(120, 16),
		Size = UDim2.new(1, -136, 0, 44),
		Parent = banner,
	})
	UIKit.Label({
		Text = data.Subtitle,
		FontFace = Theme.MonoRegular,
		TextSize = 16,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = Theme.Text,
		Position = UDim2.fromOffset(120, 62),
		Size = UDim2.new(1, -136, 0, 40),
		Parent = banner,
	})

	-- Slow spin on the icon while the banner is visible.
	local spin = TweenService:Create(icon, TweenInfo.new(6, Enum.EasingStyle.Linear), { Rotation = 25 })
	spin:Play()

	local slideIn = TweenService:Create(banner, TweenInfo.new(0.65, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0, 96), -- below the dial + compass
	})
	slideIn:Play()
	slideIn.Completed:Wait()
	task.wait(4.5)
	local slideOut = TweenService:Create(banner, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Position = UDim2.new(0.5, 0, 0, -160),
	})
	slideOut:Play()
	slideOut.Completed:Wait()
	banner:Destroy()

	bannerBusy = false
	local nextData = table.remove(bannerQueue, 1)
	if nextData then
		task.spawn(playBanner, nextData)
	end
end

function PhaseUI.ShowBanner(data: { Icon: string, Title: string, Subtitle: string, Color: Color3? })
	if bannerBusy then
		table.insert(bannerQueue, data)
	else
		task.spawn(playBanner, data)
	end
end

local function onPhaseChanged()
	local phase = ReplicatedStorage:GetAttribute(Clock.Attr.Phase)
	if type(phase) ~= "string" then
		return
	end
	local bloodMoon = phase == "Night" and Clock.IsBloodMoon()
	local def = DayNight.Banners[bloodMoon and "BloodMoon" or phase]
	if not def then
		return
	end
	PhaseUI.ShowBanner({
		Icon = def.Icon,
		Title = def.Title,
		Subtitle = def.Subtitle,
		Color = if bloodMoon then Theme.Danger else nil,
	})
end

function PhaseUI.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_Phase"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	gui.Parent = player:WaitForChild("PlayerGui")

	buildDial()
	-- phones: the dial sits up in the top bar strip (between the Roblox buttons and MENU/MAP)
	if require(script.Parent.Parent.Controllers.Device).IsMobile() then
		gui.IgnoreGuiInset = true
		gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	end
	local accumulator = 1
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator >= 0.2 then
			accumulator = 0
			updateDial()
		end
	end)

	ReplicatedStorage:GetAttributeChangedSignal(Clock.Attr.Serial):Connect(onPhaseChanged)

	Net.Get("Announce").OnClientEvent:Connect(function(data)
		if type(data) ~= "table" then
			return
		end
		PhaseUI.ShowBanner({
			Icon = type(data.Icon) == "string" and data.Icon or "Sun",
			Title = tostring(data.Text or ""),
			Subtitle = tostring(data.Subtext or ""),
			Color = typeof(data.Color) == "Color3" and data.Color or nil,
		})
	end)
end

return PhaseUI
