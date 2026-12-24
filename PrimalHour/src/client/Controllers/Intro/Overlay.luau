-- Intro/Overlay (v144): the screen layer of the intro cutscene: cinema bars, black fader, white
-- flash, a dark "lights flicker" layer, typewriter location captions, the scientist name card,
-- HOLD TO SKIP, and a holder for the title card. Cheap UI: plain frames and labels only.

local ContextActionService = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Kit = require(script.Parent.Kit)

local Overlay = {}
Overlay.__index = Overlay

local Theme = require(game:GetService("ReplicatedStorage").Shared.Config.Game).Theme -- (v177: serious fonts in a survival run)
local SUB_FONT: Font = Theme.Body
local NAME_FONT: Font = Theme.Title
local ORANGE = Color3.fromRGB(255, 150, 60)
local HOLD_TIME = 1.2

export type Overlay = typeof(setmetatable({} :: { [string]: any }, Overlay))

local function frame(parent: Instance, props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	for k, v in props do
		(f :: any)[k] = v
	end
	f.Parent = parent
	return f
end

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.TextScaled = true
	l.FontFace = SUB_FONT
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextXAlignment = Enum.TextXAlignment.Left
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

local function tween(inst: Instance, time: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local tw = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

function Overlay.new(playerGui: PlayerGui): Overlay
	local self = setmetatable({}, Overlay) :: any
	local gui = Instance.new("ScreenGui")
	gui.Name = "PH_Intro"
	gui.DisplayOrder = 1100
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None -- (v159: the black bars reach the real screen edges on phones)
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	self.Gui = gui

	-- swallows clicks/taps so nothing behind the cutscene reacts
	local blocker = Instance.new("TextButton")
	blocker.Name = "Blocker"
	blocker.Text = ""
	blocker.AutoButtonColor = false
	blocker.BackgroundTransparency = 1
	blocker.Size = UDim2.fromScale(1, 1)
	blocker.ZIndex = 1
	blocker.Parent = gui

	self.Dark = frame(gui, { Name = "Flicker", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 4 })

	local cam = workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local phone = math.min(vp.X, vp.Y) < 500
	local bar = if phone then 0.08 else 0.1
	self.BarSize = bar
	-- v159: the bars run to the real screen edges (ScreenInsets None), so on phones the words keep clear
	-- of the notch / rounded corners
	local edge = if phone then 0.09 else 0.05
	self.Edge = edge
	self.Top = frame(gui, { Name = "BarTop", Size = UDim2.fromScale(1, bar), ZIndex = 10 })
	self.Bottom = frame(gui, { Name = "BarBottom", Size = UDim2.fromScale(1, bar), Position = UDim2.fromScale(0, 1 - bar), ZIndex = 10 })

	-- caption (bottom left, above the bar)
	local cap = frame(gui, {
		Name = "Caption",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(0.6, 0.1),
		Position = UDim2.new(edge, 0, 1 - bar - 0.13, 0),
		ZIndex = 12,
	})
	self.Line1 = label(cap, { Name = "Line1", Size = UDim2.fromScale(1, 0.5), ZIndex = 12, Text = "" })
	self.Line2 = label(cap, { Name = "Line2", Size = UDim2.fromScale(1, 0.36), Position = UDim2.fromScale(0, 0.6), ZIndex = 12, TextColor3 = ORANGE, Text = "" })
	for _, l in { self.Line1, self.Line2 } do
		local c = Instance.new("UITextSizeConstraint")
		c.MaxTextSize = if l == self.Line1 then 30 else 20
		c.Parent = l
		local s = Instance.new("UIStroke")
		s.Thickness = 1.5
		s.Color = Color3.new(0, 0, 0)
		s.Transparency = 0.4
		s.Parent = l
	end
	self.CaptionFrame = cap

	-- name card (slides in from the left)
	local card = frame(gui, {
		Name = "NameCard",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(0.42, 0.13),
		Position = UDim2.new(-0.5, 0, 1 - bar - 0.17, 0),
		ZIndex = 12,
	})
	frame(card, { Name = "Accent", BackgroundColor3 = ORANGE, Size = UDim2.new(0, 5, 0.9, 0), Position = UDim2.fromScale(0, 0.05), ZIndex = 12 })
	self.CardName = label(card, { Name = "Name", FontFace = NAME_FONT, Size = UDim2.new(1, -18, 0.6, 0), Position = UDim2.new(0, 18, 0, 0), ZIndex = 12 })
	self.CardSub = label(card, { Name = "Sub", Size = UDim2.new(1, -18, 0.26, 0), Position = UDim2.new(0, 18, 0.66, 0), ZIndex = 12, TextColor3 = Color3.fromRGB(200, 210, 222) })
	for _, l in { self.CardName, self.CardSub } do
		local c = Instance.new("UITextSizeConstraint")
		c.MaxTextSize = if l == self.CardName then 46 else 18
		c.Parent = l
		local s = Instance.new("UIStroke")
		s.Thickness = 2
		s.Color = Color3.new(0, 0, 0)
		s.Transparency = 0.3
		s.Parent = l
	end
	self.Card = card

	-- hold to skip (bottom right, inside the bar)
	local skip = Instance.new("TextButton")
	skip.Name = "Skip"
	skip.Text = ""
	skip.AutoButtonColor = false
	skip.BackgroundColor3 = Color3.fromRGB(66, 78, 204)
	skip.Size = UDim2.new(0, 210, 0.7, 0)
	skip.AnchorPoint = Vector2.new(1, 0.5)
	skip.Position = UDim2.new(1, if phone then -72 else -18, 0.5, 0)
	skip.ZIndex = 13
	skip.Parent = self.Bottom
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = skip
	local fill = frame(skip, { Name = "Fill", BackgroundColor3 = ORANGE, BackgroundTransparency = 0.15, Size = UDim2.fromScale(0, 1), ZIndex = 13 })
	local fc = Instance.new("UICorner")
	fc.CornerRadius = UDim.new(0, 14)
	fc.Parent = fill
	local hint = "HOLD SPACE TO SKIP"
	pcall(function()
		local pref = (UserInputService :: any).PreferredInput
		if pref == Enum.PreferredInput.Touch then
			hint = "HOLD TO SKIP"
		elseif pref == Enum.PreferredInput.Gamepad then
			hint = "HOLD B TO SKIP"
		end
	end)
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		hint = "HOLD TO SKIP"
	end
	self.SkipText = label(skip, {
		Name = "Hint",
		Text = hint,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, -20, 0.44, 0),
		Position = UDim2.new(0, 10, 0.28, 0),
		ZIndex = 14,

	})
	self.Skip = skip
	self.SkipFill = fill
	skip.Visible = false

	-- the title shows over the black fader (it plays after the fade to black)
	self.TitleHolder = frame(gui, { Name = "Title", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 45 })
	self.Fader = frame(gui, { Name = "Fader", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0, ZIndex = 40 })
	self.White = frame(gui, { Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, ZIndex = 41 })

	gui.Parent = playerGui
	return self
end

function Overlay.Fade(self: Overlay, alpha: number, time: number)
	if time <= 0 then
		self.Fader.BackgroundTransparency = 1 - alpha
	else
		tween(self.Fader, time, { BackgroundTransparency = 1 - alpha }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	end
end

function Overlay.Flash(self: Overlay, peak: number, time: number, color: Color3?)
	self.White.BackgroundColor3 = color or Color3.new(1, 1, 1)
	self.White.BackgroundTransparency = 1 - peak
	tween(self.White, time, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
end

-- white screen to `alpha` (1 = full white) over `time`
function Overlay.SetWhite(self: Overlay, alpha: number, time: number)
	self.White.BackgroundColor3 = Color3.new(1, 1, 1)
	if time <= 0 then
		self.White.BackgroundTransparency = 1 - alpha
	else
		tween(self.White, time, { BackgroundTransparency = 1 - alpha }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	end
end

-- 0 = clear, 1 = black: used for the lab lights flickering
function Overlay.SetDark(self: Overlay, amount: number)
	self.Dark.BackgroundTransparency = 1 - math.clamp(amount, 0, 1)
end

function Overlay.Bars(self: Overlay, on: boolean, time: number)
	local bar = self.BarSize
	tween(self.Top, time, { Position = UDim2.fromScale(0, if on then 0 else -bar) })
	tween(self.Bottom, time, { Position = UDim2.fromScale(0, if on then 1 - bar else 1) })
end

-- types two lines, holds, fades (does not yield)
function Overlay.Caption(self: Overlay, line1: string, line2: string, hold: number)
	self._captionId = (self._captionId or 0) + 1
	local id = self._captionId
	task.spawn(function()
		local l1, l2 = self.Line1, self.Line2
		l1.Text, l2.Text = "", ""
		l1.TextTransparency, l2.TextTransparency = 0, 0
		for _, l in { l1, l2 } do
			local s = l:FindFirstChildOfClass("UIStroke")
			if s then
				s.Transparency = 0.4
			end
		end
		for i = 1, #line1 do
			if self._captionId ~= id or not l1.Parent then
				return
			end
			l1.Text = string.sub(line1, 1, i) .. if i < #line1 then "_" else ""
			if i % 2 == 0 and string.sub(line1, i, i) ~= " " then
				Kit.Play("Type", { Vol = 0.5 })
			end
			task.wait(0.045)
		end
		task.wait(0.25)
		for i = 1, #line2 do
			if self._captionId ~= id or not l2.Parent then
				return
			end
			l2.Text = string.sub(line2, 1, i)
			task.wait(0.03)
		end
		task.wait(hold)
		if self._captionId ~= id or not l1.Parent then
			return
		end
		for _, l in { l1, l2 } do
			tween(l, 0.6, { TextTransparency = 1 })
			local s = l:FindFirstChildOfClass("UIStroke")
			if s then
				tween(s, 0.6, { Transparency = 1 }) -- the outline does not fade with the text
			end
		end
	end)
end

function Overlay.NameCard(self: Overlay, name: string, sub: string, hold: number)
	task.spawn(function()
		local bar = self.BarSize
		-- v167: the place caption sits in the same corner; on a slow device it could still be typing
		self._captionId = (self._captionId or 0) + 1
		self.Line1.Text, self.Line2.Text = "", ""
		self.CardName.Text = name
		self.CardSub.Text = sub
		self.Card.Position = UDim2.new(-0.5, 0, 1 - bar - 0.17, 0)
		tween(self.Card, 0.55, { Position = UDim2.new(self.Edge or 0.05, 0, 1 - bar - 0.17, 0) }, Enum.EasingStyle.Quart)
		Kit.Play("Whoosh", { Vol = 0.35, Pitch = 1.4 })
		task.wait(0.55 + hold)
		if self.Card.Parent then
			tween(self.Card, 0.45, { Position = UDim2.new(-0.5, 0, 1 - bar - 0.17, 0) }, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
		end
	end)
end

-- hold Space / B / the button for 1.2 s to skip; onSkip runs once
function Overlay.EnableSkip(self: Overlay, onSkip: () -> ())
	local holding, start, fired = false, 0, false
	local armed = false
	task.delay(0.6, function()
		armed = true
	end)
	local function press(down: boolean)
		if fired then
			return
		end
		if down and armed then
			holding = true
			start = os.clock()
		elseif not down then
			holding = false
		end
	end
	ContextActionService:BindActionAtPriority("PH_IntroSkip", function(_, state)
		if state == Enum.UserInputState.Begin then
			press(true)
		elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			press(false)
		end
		return Enum.ContextActionResult.Sink
	end, false, 3100, Enum.KeyCode.Space, Enum.KeyCode.ButtonB, Enum.KeyCode.Return)
	self.Skip.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			press(true)
		end
	end)
	self.Skip.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			press(false)
		end
	end)
	self.Skip.Visible = true
	self.SkipConn = RunService.RenderStepped:Connect(function()
		local k = if holding then math.clamp((os.clock() - start) / HOLD_TIME, 0, 1) else 0
		self.SkipFill.Size = UDim2.fromScale(k, 1)
		self.SkipText.TextTransparency = if holding then 0 else 0.35
		if k >= 1 and not fired then
			fired = true
			holding = false
			self.Skip.Visible = false
			task.spawn(onSkip)
		end
	end)
end

function Overlay.DisableSkip(self: Overlay)
	ContextActionService:UnbindAction("PH_IntroSkip")
	if self.SkipConn then
		self.SkipConn:Disconnect()
		self.SkipConn = nil
	end
	if self.Skip then
		self.Skip.Visible = false
	end
end

function Overlay.Destroy(self: Overlay)
	self:DisableSkip()
	self.Gui:Destroy()
end

return Overlay
