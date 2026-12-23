-- TitleCard (v144, new art v167): the PRIMAL HOUR logo.
-- Chunky 3D toy letters (tools/blender/key_art.py): PRIMAL in gold over HOUR in hot orange-pink, the O
-- of HOUR is a clock whose hands really turn, and a purple ribbon with the line underneath.
-- Lives in ReplicatedFirst (next to the loading screen) so the loading screen can show it before
-- anything else has replicated; the intro cutscene uses it too (IntroCutscene).
--
-- local card = TitleCard.new(parentGuiObject, { Subtitle = "SURVIVE THE NIGHT!", ZIndex = 10 })
-- card.Root is a CanvasGroup on a 1000 x 440 design canvas: size it with card:SetScale(s).
-- card:PlayIntro({ ClockFirst = true, Cue = function(name) end }) yields ~3.8 s and calls Cue with
-- "Clock" / "Boom" / "Slash" / "Sub" so the caller can play sounds in sync.
-- card:ShowStatic() shows it at once (no cues). card:FadeOut(t) / card:Destroy().

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local TitleCard = {}
TitleCard.__index = TitleCard

TitleCard.Art = {
	Primal = "rbxassetid://84716430243285", -- 1024 x 294
	Hour = "rbxassetid://79245367584351", -- 1024 x 404
	Clock = "rbxassetid://93386585605245", -- 406 x 420, a clock without hands
	Ribbon = "rbxassetid://97509078448154", -- 512 x 128, 9-slice (120,20,392,108)
	Burst = "rbxassetid://83812457432140",
	Glow = "rbxassetid://112884307594948",
}
local Art = TitleCard.Art

local W, H = 1000, 440
local INK = Color3.fromRGB(18, 16, 43)
local FONT = Font.new("rbxasset://fonts/families/LuckiestGuy.json")

local PRIMAL_W, HOUR_W = 830, 620
local PRIMAL_AT = Vector2.new(500, 112)
local HOUR_AT = Vector2.new(500, 292)
local K = HOUR_W / 1024
-- the middle of the clock on the HOUR picture is at (409, 196) of its 1024 x 404 px
local CLOCK_AT = Vector2.new(HOUR_AT.X - HOUR_W / 2 + 409 * K, HOUR_AT.Y - 202 * K + 196 * K)
local FACE = 241 * K -- the white part

local function image(parent: Instance, id: string, at: Vector2, size: Vector2, z: number): (ImageLabel, UIScale)
	local i = Instance.new("ImageLabel")
	i.BackgroundTransparency = 1
	i.Image = id
	i.AnchorPoint = Vector2.new(0.5, 0.5)
	i.Position = UDim2.fromOffset(at.X, at.Y)
	i.Size = UDim2.fromOffset(size.X, size.Y)
	i.ZIndex = z
	i.Parent = parent
	local s = Instance.new("UIScale")
	s.Parent = i
	return i, s
end

function TitleCard.new(parent: Instance, opts: { Subtitle: string?, ZIndex: number? }?)
	local o = opts or {}
	local self = setmetatable({}, TitleCard)
	self.Z = o.ZIndex or 10
	self.Alive = true
	self.Spin = 0 -- extra hand spin (the entrance races the hands backwards)
	self.HandAngle = 0

	local root = Instance.new("CanvasGroup")
	root.Name = "PH_TitleCard"
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromOffset(W * 1.24, H * 1.24) -- room for the bounce and the shake
	root.ZIndex = self.Z
	root.GroupTransparency = 1
	root.Parent = parent
	self.Root = root
	local rootScale = Instance.new("UIScale")
	rootScale.Parent = root
	self.RootScale = rootScale

	local canvas = Instance.new("Frame")
	canvas.Name = "Canvas"
	canvas.BackgroundTransparency = 1
	canvas.AnchorPoint = Vector2.new(0.5, 0.5)
	canvas.Position = UDim2.fromScale(0.5, 0.5)
	canvas.Size = UDim2.fromOffset(W, H)
	canvas.ZIndex = self.Z
	canvas.Parent = root
	self.Canvas = canvas

	self.Glow = image(canvas, Art.Glow, Vector2.new(W / 2, 210), Vector2.new(W * 1.15, H * 1.2), self.Z + 1)
	self.Glow.ImageColor3 = Color3.fromRGB(255, 220, 120)
	self.Glow.ImageTransparency = 1

	-- HOUR sits a little behind PRIMAL
	self.Hour, self.HourScale = image(canvas, Art.Hour, HOUR_AT, Vector2.new(HOUR_W, 404 * K), self.Z + 3)
	self.Primal, self.PrimalScale = image(canvas, Art.Primal, PRIMAL_AT, Vector2.new(PRIMAL_W, PRIMAL_W * 294 / 1024), self.Z + 5)

	-- the clock over the O, with live hands
	local clock, clockScale = image(canvas, Art.Clock, CLOCK_AT, Vector2.new(373 * K, 386 * K), self.Z + 4)
	clock.AnchorPoint = Vector2.new(0.5, 0.483)
	self.Clock, self.ClockScale = clock, clockScale
	local function hand(len: number, thick: number, color: Color3, z: number): Frame
		local arm = Instance.new("Frame")
		arm.BackgroundTransparency = 1
		arm.AnchorPoint = Vector2.new(0.5, 0.5)
		arm.Position = UDim2.fromScale(0.5, 0.483)
		arm.Size = UDim2.fromOffset(FACE, FACE)
		arm.ZIndex = z
		arm.Parent = clock
		local bar = Instance.new("Frame")
		bar.BorderSizePixel = 0
		bar.BackgroundColor3 = color
		bar.AnchorPoint = Vector2.new(0.5, 1)
		bar.Position = UDim2.new(0.5, 0, 0.5, thick * 0.5)
		bar.Size = UDim2.fromOffset(thick, len + thick * 0.5)
		bar.ZIndex = z
		bar.Parent = arm
		local bc = Instance.new("UICorner")
		bc.CornerRadius = UDim.new(0.5, 0)
		bc.Parent = bar
		return arm
	end
	local dark = Color3.fromRGB(44, 42, 82)
	self.HourHand = hand(FACE * 0.24, 13, dark, self.Z + 5)
	self.MinuteHand = hand(FACE * 0.34, 11, dark, self.Z + 5)
	local cap = Instance.new("Frame")
	cap.BorderSizePixel = 0
	cap.BackgroundColor3 = Color3.fromRGB(240, 50, 60)
	cap.AnchorPoint = Vector2.new(0.5, 0.5)
	cap.Position = UDim2.fromScale(0.5, 0.483)
	cap.Size = UDim2.fromOffset(20, 20)
	cap.ZIndex = self.Z + 6
	cap.Parent = clock
	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(0.5, 0)
	cc.Parent = cap

	-- a white light that sweeps over the letters (made from the letters themselves, so it never leaves them)
	self.Shines = {}
	for _, spec in { { self.Primal, Art.Primal }, { self.Hour, Art.Hour } } do
		local s = Instance.new("ImageLabel")
		s.Name = "Shine"
		s.BackgroundTransparency = 1
		s.Image = spec[2]
		s.ImageColor3 = Color3.new(1, 1, 1)
		s.ImageTransparency = 0.15
		s.Size = UDim2.fromScale(1, 1)
		s.ZIndex = spec[1].ZIndex
		s.Parent = spec[1]
		local g = Instance.new("UIGradient")
		g.Rotation = 20
		g.Color = ColorSequence.new(Color3.new(1, 1, 1))
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.42, 1),
			NumberSequenceKeypoint.new(0.5, 0.1),
			NumberSequenceKeypoint.new(0.58, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		g.Offset = Vector2.new(-1, 0)
		g.Parent = s
		table.insert(self.Shines, g)
	end

	-- the ribbon
	local ribbon, ribbonScale = image(canvas, Art.Ribbon, Vector2.new(520, 436), Vector2.new(470, 66), self.Z + 7)
	ribbon.ImageColor3 = Color3.fromRGB(140, 70, 255)
	ribbon.ScaleType = Enum.ScaleType.Slice
	ribbon.SliceCenter = Rect.new(120, 20, 392, 108)
	ribbon.SliceScale = 0.5
	self.Ribbon, self.RibbonScale = ribbon, ribbonScale
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Text = o.Subtitle or "SURVIVE THE NIGHT!"
	text.FontFace = FONT
	text.TextSize = 34
	text.TextColor3 = Color3.new(1, 1, 1)
	text.Size = UDim2.new(1, 0, 1, -4)
	text.ZIndex = self.Z + 8
	text.Parent = ribbon
	local ts = Instance.new("UIStroke")
	ts.Thickness = 3.5
	ts.Color = INK
	ts.LineJoinMode = Enum.LineJoinMode.Round
	ts.Parent = text

	self.Conn = RunService.RenderStepped:Connect(function(dt)
		self:_step(dt)
	end)
	return self
end

function TitleCard:_step(dt: number)
	local c = os.clock()
	self.HandAngle += (if self.Spin ~= 0 then self.Spin else 40) * dt
	self.MinuteHand.Rotation = self.HandAngle % 360
	self.HourHand.Rotation = (60 + self.HandAngle / 12) % 360
	-- the light: across in about a second, then a rest
	local k = (c % 4.5) / 1.1
	for i, g in self.Shines do
		g.Offset = Vector2.new(-1 + math.min(2, k * 2 - (i - 1) * 0.15), 0)
	end
	if self.Living then
		-- the two words breathe, slightly out of step
		self.Primal.Rotation = math.sin(c * 1.5) * 0.9
		self.PrimalScale.Scale = 1 + math.sin(c * 2.1) * 0.012
		self.Hour.Rotation = math.sin(c * 1.5 + 1.3) * -0.7
		self.Clock.Rotation = self.Hour.Rotation
		self.Ribbon.Rotation = -2 + math.sin(c * 1.9) * 0.8
		self.Glow.ImageTransparency = 0.45 + math.sin(c * 1.6) * 0.08
	end
	if self.ShakeUntil and c < self.ShakeUntil then
		local a = (self.ShakeUntil - c) / 0.45 * 10
		self.Canvas.Position = UDim2.new(0.5, math.random(-100, 100) / 100 * a, 0.5, math.random(-100, 100) / 100 * a)
	elseif self.ShakeUntil then
		self.ShakeUntil = nil
		self.Canvas.Position = UDim2.fromScale(0.5, 0.5)
	end
end

function TitleCard:SetScale(s: number)
	self.RootScale.Scale = s
end

function TitleCard:ShowStatic()
	self.Root.GroupTransparency = 0
	self.Spin = 0
	self.Living = true
	self.Clock.Visible, self.Primal.Visible, self.Hour.Visible, self.Ribbon.Visible = true, true, true, true
end

-- the full entrance. Cue(name) fires at "Clock", "Boom", "Slash", "Sub".
function TitleCard:PlayIntro(opts: { ClockFirst: boolean?, Cue: ((string) -> ())? }?)
	local o = opts or {}
	local cue = o.Cue or function() end
	self.Primal.Visible, self.Hour.Visible, self.Ribbon.Visible = false, false, false
	self.Clock.Visible = false
	self.Root.GroupTransparency = 0
	if o.ClockFirst then
		-- the clock alone, its hands racing backwards faster and faster
		self.Clock.Visible = true
		self.Clock.Position = UDim2.fromOffset(W / 2, H / 2 - 10)
		cue("Clock")
		local t0 = os.clock()
		while os.clock() - t0 < 1.9 and self.Alive do
			local t = (os.clock() - t0) / 1.9
			self.Spin = -(120 + t * t * 2600)
			self.ClockScale.Scale = 1.7 - t * 0.35
			self.Clock.Rotation = math.sin(t * t * 60) * 5 * t
			task.wait()
		end
		self.Spin = 0
		self.HandAngle = 0
	end
	if not self.Alive then
		return
	end
	-- PRIMAL slams down, HOUR right after it
	cue("Boom")
	self.Clock.Position = UDim2.fromOffset(CLOCK_AT.X, CLOCK_AT.Y)
	self.Clock.Visible, self.Hour.Visible, self.Primal.Visible = true, true, true
	self.ClockScale.Scale, self.HourScale.Scale, self.PrimalScale.Scale = 1.6, 0.4, 2
	self.Primal.Rotation = -8
	local slam = TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	TweenService:Create(self.PrimalScale, slam, { Scale = 1 }):Play()
	TweenService:Create(self.Primal, slam, { Rotation = 0 }):Play()
	TweenService:Create(self.HourScale, slam, { Scale = 1 }):Play()
	TweenService:Create(self.ClockScale, slam, { Scale = 1 }):Play()
	self.Glow.ImageTransparency = 0
	TweenService:Create(self.Glow, TweenInfo.new(1), { ImageTransparency = 0.45 }):Play()
	self.ShakeUntil = os.clock() + 0.45
	task.wait(0.75)
	if not self.Alive then
		return
	end
	-- the letters hop one after the other
	cue("Slash")
	local hop = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true)
	TweenService:Create(self.PrimalScale, hop, { Scale = 1.08 }):Play()
	task.wait(0.14)
	TweenService:Create(self.HourScale, hop, { Scale = 1.08 }):Play()
	TweenService:Create(self.ClockScale, hop, { Scale = 1.08 }):Play()
	task.wait(0.45)
	if not self.Alive then
		return
	end
	-- the ribbon unrolls
	cue("Sub")
	self.Ribbon.Visible = true
	self.RibbonScale.Scale = 0.2
	TweenService:Create(self.RibbonScale, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.wait(0.55)
	self.Living = true
	task.wait(0.4)
end

function TitleCard:FadeOut(t: number)
	TweenService:Create(self.Root, TweenInfo.new(t), { GroupTransparency = 1 }):Play()
end

function TitleCard:Destroy()
	self.Alive = false
	if self.Conn then
		self.Conn:Disconnect()
	end
	self.Root:Destroy()
end

return TitleCard
