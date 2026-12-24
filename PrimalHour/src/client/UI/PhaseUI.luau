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
-- v141: the slab is a glossy cartoon card, the phase name is in the big title font and the bar is a
-- chunky ink-outlined pill with a shiny fill.
local Cartoon = require(script.Parent.Cartoon)
local Icons = require(Shared.Config.Icons)

local PHASE_LOOK = {
	Sun = { Slab = Color3.fromRGB(55, 150, 235), Bar = Color3.fromRGB(255, 210, 70), Item = "Sun" },
	Dawn = { Slab = Color3.fromRGB(230, 120, 150), Bar = Color3.fromRGB(255, 225, 110), Item = "Dawn" },
	Dusk = { Slab = Color3.fromRGB(220, 105, 55), Bar = Color3.fromRGB(255, 170, 80), Item = "Dusk" },
	Moon = { Slab = Color3.fromRGB(70, 80, 170), Bar = Color3.fromRGB(170, 190, 255), Item = "Moon" },
	BloodMoon = { Slab = Color3.fromRGB(170, 30, 45), Bar = Color3.fromRGB(255, 90, 90), Item = "BloodMoon" },
}

local function buildDial()
	local frame = Instance.new("Frame")
	frame.Name = "PhaseDial"
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, 0, 0, 4)
	frame.Size = UDim2.fromOffset(250, 56)
	frame.Parent = gui

	-- v167: just the sun (or moon), the word, the time left and a bar
	local slab = Cartoon.Card(frame, PHASE_LOOK.Sun.Slab, {
		Name = "Slab",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.new(1, -24, 0, 52),
		SliceScale = 0.38,
		ZIndex = 1,
	})

	local medal, icon = Cartoon.ItemMedal(frame, 74, PHASE_LOOK.Sun.Slab, "Sun")
	medal.AnchorPoint = Vector2.new(0, 0.5)
	medal.Position = UDim2.new(0, -8, 0.5, 0)

	local name = Cartoon.TitleText(frame, "DAY", 21, { Name = "Phase", Position = UDim2.fromOffset(68, 8), Size = UDim2.new(1, -140, 0, 22), TextScaled = true, ZIndex = 3 })
	local ncap = Instance.new("UITextSizeConstraint")
	ncap.MaxTextSize = 21
	ncap.Parent = name
	local countdown = Cartoon.Text(frame, "", 19, { Name = "Countdown", FontFace = UIKit.Theme.Title, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 8), Size = UDim2.fromOffset(62, 22), ZIndex = 3 })

	local track, setBar = Cartoon.Bar(frame, PHASE_LOOK.Sun.Bar, {
		Position = UDim2.new(0, 66, 0, 33),
		Size = UDim2.new(1, -78, 0, 13),
		ZIndex = 3,
	})
	local clip = track:FindFirstChild("Clip")
	local fill = clip and clip:FindFirstChild("Fill")

	dial.Frame = frame
	dial.Slab = slab
	dial.Medal = medal
	dial.Icon = icon
	dial.Name = name
	dial.Countdown = countdown
	dial.Fill = fill
	dial.SetBar = setBar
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
		if dial.Fill then
			dial.Fill.ImageColor3 = look.Bar
		end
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
	dial.Countdown.Text = Clock.FormatTime(info.Remaining)
	dial.SetBar(info.Progress)
end

-- Banner ----------------------------------------------------------------------------

-- v141: a big glossy card in the phase colour (or the announcement's own colour): the picture on a
-- medallion over sun rays, the title in the big cartoon font, the line under it in friendly letters,
-- and a shine sweeping across while it's up.
local BANNER_ICON = { Star = "Trophy" } -- announcement icons that borrow another picture

-- v167: a banner never lands on something else. It waits while a menu / level-up card is open, sits just
-- under whatever is at the top of the screen (dial, compass, boss bar, goal strip) and leaves early if a
-- menu opens.
local Lanes = require(script.Parent.Lanes)

local function blocked(): boolean
	return Lanes.Blocked("PhaseBanner")
end

local function lane(halfWidth: number): number
	return Lanes.Top(gui, halfWidth) + 10
end

local playBanner
local function nextBanner()
	bannerBusy = false
	local nextData = table.remove(bannerQueue, 1)
	if nextData then
		task.spawn(playBanner, nextData)
	end
end

-- v175 survival: only words, no card. A short title, a line under it, gone after three seconds
local SURVIVAL = require(Shared.Modules.Place).IsSurvival
local function playPlain(data)
	bannerBusy = true
	local since = os.clock()
	while blocked() and os.clock() - since < 12 do
		task.wait(0.25)
	end
	local Plain = require(script.Parent.Plain)
	local f = Plain.Box(gui, { Name = "PhaseBanner", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, lane(200) + 14), Size = UDim2.fromOffset(480, 60) })
	Plain.Fit(f)
	local h, s = (data.Color or Color3.new(1, 1, 1)):ToHSV()
	Plain.Text(f, data.Title, 27, { Size = UDim2.new(1, 0, 0, 32), TextColor3 = Color3.fromHSV(h, math.min(s, 0.72), 1) })
	Plain.Text(f, data.Subtitle, 16, { Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, 0, 0, 20) })
	local function fade(from: number, to: number, seconds: number)
		for _, d in f:GetDescendants() do
			if d:IsA("TextLabel") then
				d.TextTransparency = from
				TweenService:Create(d, TweenInfo.new(seconds), { TextTransparency = to }):Play()
			elseif d:IsA("UIStroke") then
				d.Transparency = from
				TweenService:Create(d, TweenInfo.new(seconds), { Transparency = math.max(to, 0.15) }):Play()
			end
		end
	end
	fade(1, 0, 0.35)
	local t0 = os.clock()
	while os.clock() - t0 < (if #bannerQueue > 0 then 2.4 else 3.6) and not blocked() do
		task.wait(0.1)
	end
	fade(0, 1, 0.4)
	task.wait(0.45)
	f:Destroy()
	nextBanner()
end

playBanner = function(data)
	if SURVIVAL then
		playPlain(data)
		return
	end
	bannerBusy = true
	local since = os.clock()
	while blocked() do
		if os.clock() - since > 30 then
			nextBanner() -- (old news by now)
			return
		end
		task.wait(0.25)
	end

	local color = data.Color or Color3.fromRGB(235, 140, 40)
	-- very bright colours get a little darker so the white letters stay easy to read
	local h, s, v = color:ToHSV()
	local base = Color3.fromHSV(h, s, math.min(v, if s < 0.3 then 0.55 else 0.86))

	local banner = Cartoon.Card(gui, base, {
		Name = "PhaseBanner",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -170),
		Size = UDim2.fromOffset(540, 116),
		SliceScale = 0.5,
		ZIndex = 1,
	})
	local fit = Instance.new("UIScale")
	local Device = require(script.Parent.Parent.Controllers.Device)
	fit.Scale = if Device.IsMobile() then math.clamp(workspace.CurrentCamera.ViewportSize.X / 1350, 0.5, 0.8) else math.max(Device.HudScale(), 0.8)
	fit.Parent = banner

	Cartoon.Burst(banner, Cartoon.Lighten(base, 0.55), 176, { Position = UDim2.fromOffset(64, 58), ImageTransparency = 0.45, ZIndex = 2 })
	local picture = if Icons.HasItem(data.Icon) then data.Icon else (BANNER_ICON[data.Icon] or "Trophy")
	local medal, medalIcon = Cartoon.ItemMedal(banner, 96, base, picture)
	medal.AnchorPoint = Vector2.new(0.5, 0.5)
	medal.Position = UDim2.fromOffset(64, 58)
	medal.ZIndex = 3
	medalIcon.ZIndex = 4

	local title = Cartoon.TitleText(banner, data.Title, 38, {
		Position = UDim2.fromOffset(122, 12),
		Size = UDim2.new(1, -138, 0, 44),
		TextScaled = true,
		ZIndex = 4,
	})
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 38
	cap.MinTextSize = 14
	cap.Parent = title
	Cartoon.BodyText(banner, data.Subtitle, 20, {
		Position = UDim2.fromOffset(122, 58),
		Size = UDim2.new(1, -138, 0, 46),
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeColor3 = Cartoon.INK,
		TextStrokeTransparency = 0.35,
		ZIndex = 4,
	})
	Cartoon.Shine(banner, 2.4, 26)

	-- the medallion swings in with a wobble (one short tween, nothing endless)
	medal.Rotation = -30
	TweenService:Create(medal, TweenInfo.new(1, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Rotation = 0 }):Play()

	local half = 270 * fit.Scale
	local y = lane(half)
	local slideIn = TweenService:Create(banner, TweenInfo.new(0.65, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0, y),
	})
	slideIn:Play()
	slideIn.Completed:Wait()
	local shownAt = os.clock()
	while os.clock() - shownAt < 4 and not blocked() do
		task.wait(0.15)
		local now = lane(half) -- (the boss bar may turn up a moment later)
		if math.abs(now - y) > 2 then
			y = now
			TweenService:Create(banner, TweenInfo.new(0.25), { Position = UDim2.new(0.5, 0, 0, y) }):Play()
		end
	end
	local slideOut = TweenService:Create(banner, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Position = UDim2.new(0.5, 0, 0, -190),
	})
	slideOut:Play()
	slideOut.Completed:Wait()
	banner:Destroy()
	nextBanner()
end

function PhaseUI.ShowBanner(data: { Icon: string, Title: string, Subtitle: string, Color: Color3? })
	if bannerBusy then
		table.insert(bannerQueue, data)
	else
		task.spawn(playBanner, data)
	end
end

local function onPhaseChanged()
	if SURVIVAL then
		return -- (RunUI says what the night brings)
	end
	local phase = ReplicatedStorage:GetAttribute(Clock.Attr.Phase)
	if type(phase) ~= "string" then
		return
	end
	local bloodMoon = phase == "Night" and Clock.IsBloodMoon()
	local def = DayNight.Banners[bloodMoon and "BloodMoon" or phase]
	if not def then
		return
	end
	-- v141: the banner wears the same colour as the dial for that time of day
	local kind = if bloodMoon then "BloodMoon" elseif phase == "Dawn" then "Dawn" elseif phase == "Dusk" then "Dusk" elseif phase == "Night" then "Moon" else "Sun"
	PhaseUI.ShowBanner({
		Icon = if phase == "Dawn" then "Dawn" else def.Icon,
		Title = def.Title,
		Subtitle = def.Subtitle,
		Color = (PHASE_LOOK[kind] or PHASE_LOOK.Sun).Slab,
	})
end

function PhaseUI.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_Phase"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	gui.Parent = player:WaitForChild("PlayerGui")

	buildDial()
	dial.Frame.Visible = not SURVIVAL -- (v175: there it only says "Day 3", UI/RunHud)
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
	else
		-- v163 PC: the same size as the rest of the HUD
		local dial = gui:FindFirstChild("PhaseDial")
		if dial then
			local Device = require(script.Parent.Parent.Controllers.Device)
			local dialScale = Instance.new("UIScale")
			dialScale.Parent = dial
			local function fit()
				dialScale.Scale = Device.HudScale()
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
