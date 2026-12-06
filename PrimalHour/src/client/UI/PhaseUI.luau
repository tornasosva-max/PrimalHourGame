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
local dial = {} :: any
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

-- v104: a painted stone slab that changes colour with the time of day, the phase picture (smiling
-- sun, sunset, moon, blood moon) on a medallion, chunky outlined text and a fat progress bar.
local Cartoon = require(script.Parent.Cartoon)
local Icons = require(Shared.Config.Icons)

local PHASE_LOOK = {
	Sun = { Slab = Color3.fromRGB(70, 150, 225), Bar = Color3.fromRGB(255, 210, 70), Item = "Sun" },
	Dawn = { Slab = Color3.fromRGB(110, 170, 120), Bar = Color3.fromRGB(255, 225, 110), Item = "Dawn" },
	Dusk = { Slab = Color3.fromRGB(210, 105, 80), Bar = Color3.fromRGB(255, 160, 90), Item = "Dusk" },
	Moon = { Slab = Color3.fromRGB(60, 70, 140), Bar = Color3.fromRGB(170, 190, 255), Item = "Moon" },
	BloodMoon = { Slab = Color3.fromRGB(150, 30, 40), Bar = Color3.fromRGB(255, 80, 80), Item = "BloodMoon" },
}

local function buildDial()
	local frame = Instance.new("Frame")
	frame.Name = "PhaseDial"
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, 0, 0, 4)
	frame.Size = UDim2.fromOffset(250, 54)
	frame.Parent = gui

	local slab = Cartoon.Slab(frame, PHASE_LOOK.Sun.Slab, 0.42)
	slab.AnchorPoint = Vector2.new(1, 0.5)
	slab.Position = UDim2.new(1, 0, 0.5, 0)
	slab.Size = UDim2.new(1, -18, 0, 48)

	local medal, icon = Cartoon.ItemMedal(frame, 56, PHASE_LOOK.Sun.Slab, "Sun")
	medal.AnchorPoint = Vector2.new(0, 0.5)
	medal.Position = UDim2.new(0, -4, 0.5, 0)

	local name = Cartoon.Text(frame, "DAY", 20, { Name = "Phase", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(58, 6), Size = UDim2.new(1, -68, 0, 22), ZIndex = 3 })
	local countdown = Cartoon.Text(frame, "", 13, { Name = "Countdown", TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(58, 27), Size = UDim2.new(1, -68, 0, 14), ZIndex = 3 })

	local track = Instance.new("Frame")
	track.BackgroundColor3 = Cartoon.INK
	track.BackgroundTransparency = 0.2
	track.BorderSizePixel = 0
	track.Position = UDim2.new(0, 58, 1, -11)
	track.Size = UDim2.new(1, -78, 0, 6)
	track.ZIndex = 3
	track.Parent = frame
	UIKit.Corner(track, 3)
	local bar = Instance.new("Frame")
	bar.BackgroundColor3 = PHASE_LOOK.Sun.Bar
	bar.BorderSizePixel = 0
	bar.Size = UDim2.fromScale(0, 1)
	bar.ZIndex = 4
	bar.Parent = track
	UIKit.Corner(bar, 3)

	dial.Frame = frame
	dial.Slab = slab
	dial.Medal = medal
	dial.Icon = icon
	dial.Name = name
	dial.Countdown = countdown
	dial.Bar = bar
end

local function updateDial()
	local info = Clock.GetPhaseInfo(Clock.GetCycleTime())
	local bloodMoon = Clock.IsBloodMoon() and info.Name == "Night"
	local kind = if info.Name == "Dawn" then "Dawn" else iconForPhase(info.Name, bloodMoon)
	if kind ~= dial.IconKind then
		local look = PHASE_LOOK[kind] or PHASE_LOOK.Sun
		local first = dial.IconKind == nil
		dial.IconKind = kind
		Icons.ItemImage(dial.Icon, look.Item)
		dial.Medal.ImageColor3 = Cartoon.Lighten(look.Slab, 0.45)
		dial.Bar.BackgroundColor3 = look.Bar
		if first then
			dial.Slab.ImageColor3 = look.Slab
		else
			TweenService:Create(dial.Slab, TweenInfo.new(1.2), { ImageColor3 = look.Slab }):Play()
			dial.Medal.Rotation = -40
			TweenService:Create(dial.Medal, TweenInfo.new(1, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Rotation = 0 }):Play()
		end
	end
	dial.Name.Text = if bloodMoon then "BLOOD MOON" else string.upper(info.Name)
	dial.Name.TextColor3 = if bloodMoon then Color3.fromRGB(255, 200, 200) else Color3.new(1, 1, 1)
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
	local icon
	if Icons.HasItem(data.Icon) then
		icon = Instance.new("ImageLabel")
		icon.BackgroundTransparency = 1
		icon.Size = UDim2.fromScale(1, 1)
		Icons.ItemImage(icon, data.Icon)
		icon.Parent = iconHolder
	else
		icon = UIKit.PhaseIcon(iconHolder, data.Icon, 76, Theme.Panel)
	end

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
		Icon = if phase == "Dawn" then "Dawn" else def.Icon,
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
		-- v112: smaller on phones (it was a third of the screen wide)
		local dial = gui:FindFirstChild("PhaseDial")
		if dial then
			local dialScale = Instance.new("UIScale")
			dialScale.Parent = dial
			local function fit()
				dialScale.Scale = 0.66 * math.clamp(workspace.CurrentCamera.ViewportSize.Y / 340, 1, 1.5)
			end
			fit()
			workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
		end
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
