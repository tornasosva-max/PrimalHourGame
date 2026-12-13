-- TitleCard (v144): the PRIMAL HOUR title. Replaces the old painted logo.
-- A heavy, metal-cast title: "PRIMAL" over "HOUR", every letter a gold-to-bronze casting with a
-- dark extruded edge, the O of HOUR is a clock face (its hands race backwards, then lock at
-- twelve), three ember claw marks rake across, and the subtitle spells itself out underneath.
-- Lives in ReplicatedFirst (next to the loading screen) so the loading screen can show it before
-- anything else has replicated; the intro cutscene uses it too (IntroCutscene).
--
-- local card = TitleCard.new(parentGuiObject, { Subtitle = "SURVIVE THE UNKNOWN", ZIndex = 10 })
-- card.Root is a CanvasGroup on a 1000 x 440 design canvas: size it with card:SetScale(s).
-- card:PlayIntro({ ClockFirst = true, Cue = function(name) end }) yields ~3.8 s and calls Cue with
-- "Clock" / "Boom" / "Slash" / "Sub" so the caller can play sounds in sync.
-- card:ShowStatic() shows it at once (no cues). card:FadeOut(t) / card:Destroy().

local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local TitleCard = {}
TitleCard.__index = TitleCard

local W, H = 1000, 440
local FONT = Font.new("rbxasset://fonts/families/Sarpanch.json", Enum.FontWeight.Heavy)
local SUB_FONT = Font.new("rbxasset://fonts/families/Michroma.json")
local SIZE = 152 -- letter size (both lines)
local BASE = 100 -- TextSize tops out at 100: letters render at 100 and a UIScale takes them to SIZE
local UP = SIZE / BASE
local LINE1_Y, LINE2_Y, SUB_Y = 118, 262, 386
local DEPTH = 6 -- extruded layers under each letter

local INK = Color3.fromRGB(18, 9, 4)
local EMBER = Color3.fromRGB(255, 122, 34)

local METAL = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 249, 228)),
	ColorSequenceKeypoint.new(0.36, Color3.fromRGB(255, 214, 128)),
	ColorSequenceKeypoint.new(0.495, Color3.fromRGB(246, 178, 72)),
	ColorSequenceKeypoint.new(0.505, Color3.fromRGB(176, 92, 30)),
	ColorSequenceKeypoint.new(0.75, Color3.fromRGB(132, 58, 18)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(196, 104, 40)),
})

local function stroke(parent: Instance, thick: number, color: Color3, transp: number?, round: boolean?): UIStroke
	local s = Instance.new("UIStroke")
	s.Thickness = thick
	s.Color = color
	s.Transparency = transp or 0
	-- sharp corners suit the letters; anything with a UICorner needs Round (Miter fills the corners in)
	s.LineJoinMode = if round then Enum.LineJoinMode.Round else Enum.LineJoinMode.Miter
	s.Parent = parent
	return s
end

local function measure(text: string, font: Font, size: number): number
	local ok, v = pcall(function()
		local p = Instance.new("GetTextBoundsParams")
		p.Text = text
		p.Font = font
		p.Size = size
		p.Width = 100000
		return TextService:GetTextBoundsAsync(p)
	end)
	if ok and typeof(v) == "Vector2" and v.X > 0 then
		return v.X
	end
	return size * 0.68 * #text
end

local function label(parent: Instance, text: string, font: Font, size: number, color: Color3, z: number): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.FontFace = font
	l.TextSize = size
	l.TextColor3 = color
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Size = UDim2.fromScale(1, 1)
	l.Position = UDim2.fromScale(0.5, 0.5)
	l.ZIndex = z
	l.Parent = parent
	return l
end

-- one cast letter: extruded dark layers, the metal face with a dark rim, a sheen band on top
local function castLetter(self, ch: string, cx: number, cy: number, w: number)
	-- built at TextSize 100 (w is the width at SIZE) and scaled up by UP
	local holder = Instance.new("Frame")
	holder.Name = "L_" .. ch
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromOffset(cx, cy)
	holder.Size = UDim2.fromOffset(w / UP + 16, BASE * 1.15)
	holder.ZIndex = self.Z + 2
	holder.Parent = self.Canvas
	local scale = Instance.new("UIScale")
	scale.Scale = UP
	scale.Parent = holder
	for i = DEPTH, 1, -1 do
		local k = i / DEPTH
		local layer = label(holder, ch, FONT, BASE, Color3.fromRGB(110, 50, 18):Lerp(Color3.fromRGB(40, 16, 6), k), self.Z + 2)
		layer.Position = UDim2.new(0.5, math.floor(i * 0.45 + 0.5), 0.5, math.floor(i * 1.15 + 0.5))
		if i == DEPTH then
			stroke(layer, 3.5, INK)
		end
	end
	local face = label(holder, ch, FONT, BASE, Color3.new(1, 1, 1), self.Z + 3)
	face.Name = "Face"
	local g = Instance.new("UIGradient")
	g.Color = METAL
	g.Rotation = 90
	g.Parent = face
	stroke(face, 3, INK)
	local sheen = label(holder, ch, FONT, BASE, Color3.new(1, 1, 1), self.Z + 4)
	sheen.Name = "Sheen"
	local sg = Instance.new("UIGradient")
	sg.Rotation = 20
	sg.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.44, 1),
		NumberSequenceKeypoint.new(0.5, 0.15),
		NumberSequenceKeypoint.new(0.56, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	sg.Offset = Vector2.new(-1.2, 0)
	sg.Parent = sheen
	table.insert(self.Letters, { Holder = holder, Scale = scale, Sheen = sg, X = cx, Y = cy })
	return holder
end

-- the clock that stands in for the O of HOUR
local function buildClock(self, cx: number, cy: number, d: number)
	local holder = Instance.new("Frame")
	holder.Name = "Clock"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromOffset(cx, cy)
	holder.Size = UDim2.fromOffset(d, d)
	holder.ZIndex = self.Z + 2
	holder.Parent = self.Canvas
	self.ClockHome = holder.Position
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	local function disc(size: number, color: Color3, z: number, offset: Vector2?): Frame
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = color
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.new(0.5, offset and offset.X or 0, 0.5, offset and offset.Y or 0)
		f.Size = UDim2.fromOffset(size, size)
		f.ZIndex = z
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = f
		f.Parent = holder
		return f
	end
	local rim = math.floor(d * 0.17)
	-- extruded back + dark outline
	disc(d + 10, INK, self.Z + 2, Vector2.new(math.floor(DEPTH * 0.6), math.floor(DEPTH * 1.7)))
	disc(d + 10, INK, self.Z + 2)
	-- the metal rim (a gradient-filled disc) and the dark face inside it
	local ring = disc(d, Color3.new(1, 1, 1), self.Z + 3)
	local rg = Instance.new("UIGradient")
	rg.Color = METAL
	rg.Rotation = 90
	rg.Parent = ring
	local face = disc(d - rim * 2, Color3.fromRGB(26, 14, 8), self.Z + 4)
	stroke(face, 3, INK, 0, true)
	local fg = Instance.new("UIGradient")
	fg.Color = ColorSequence.new(Color3.fromRGB(70, 36, 16), Color3.fromRGB(16, 8, 4))
	fg.Rotation = 90
	fg.Parent = face
	-- 12 ticks (the four quarters longer, amber)
	local inner = d - rim * 2
	for i = 0, 11 do
		local arm = Instance.new("Frame")
		arm.BackgroundTransparency = 1
		arm.AnchorPoint = Vector2.new(0.5, 0.5)
		arm.Position = UDim2.fromScale(0.5, 0.5)
		arm.Size = UDim2.fromOffset(inner, inner)
		arm.Rotation = i * 30
		arm.ZIndex = self.Z + 5
		arm.Parent = holder
		local quarter = i % 3 == 0
		local tick = Instance.new("Frame")
		tick.BorderSizePixel = 0
		tick.BackgroundColor3 = if quarter then Color3.fromRGB(255, 190, 80) else Color3.fromRGB(190, 120, 60)
		tick.AnchorPoint = Vector2.new(0.5, 0)
		tick.Position = UDim2.fromOffset(inner / 2, 5)
		tick.Size = UDim2.fromOffset(if quarter then 6 else 3, if quarter then inner * 0.14 else inner * 0.08)
		tick.ZIndex = self.Z + 5
		tick.Parent = arm
	end
	local function hand(len: number, thick: number, color: Color3, z: number): Frame
		local arm = Instance.new("Frame")
		arm.BackgroundTransparency = 1
		arm.AnchorPoint = Vector2.new(0.5, 0.5)
		arm.Position = UDim2.fromScale(0.5, 0.5)
		arm.Size = UDim2.fromOffset(inner, inner)
		arm.ZIndex = z
		arm.Parent = holder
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
		stroke(bar, 1.5, INK, 0, true)
		return arm
	end
	self.HourHand = hand(inner * 0.24, 7, Color3.fromRGB(255, 226, 160), self.Z + 6)
	self.MinuteHand = hand(inner * 0.36, 5, Color3.fromRGB(255, 240, 200), self.Z + 6)
	self.SecondHand = hand(inner * 0.4, 2, EMBER, self.Z + 7)
	local cap = disc(12, Color3.fromRGB(255, 200, 90), self.Z + 8)
	stroke(cap, 2, INK, 0, true)
	self.Clock = { Holder = holder, Scale = scale }
end

-- three claw marks gouged through PRIMAL: they rip in glowing like hot metal, then cool to dark cuts
local function buildSlashes(self)
	self.Slashes = {}
	local cx = self.SlashX or W / 2
	for i, spec in { { cx + 4, LINE1_Y - 30, 300 }, { cx - 14, LINE1_Y + 2, 360 }, { cx - 32, LINE1_Y + 34, 290 } } do
		local container = Instance.new("Frame")
		container.Name = "Slash" .. i
		container.BackgroundTransparency = 1
		container.AnchorPoint = Vector2.new(0.5, 0.5)
		container.Position = UDim2.fromOffset(spec[1], spec[2])
		container.Size = UDim2.fromOffset(spec[3], 30)
		container.Rotation = -24
		container.ZIndex = self.Z + 9
		container.Parent = self.Canvas
		local grow = Instance.new("Frame") -- grows from the right end (the claws come down from upper right)
		grow.BackgroundTransparency = 1
		grow.AnchorPoint = Vector2.new(1, 0.5)
		grow.Position = UDim2.fromScale(1, 0.5)
		grow.Size = UDim2.fromScale(0, 1)
		grow.ClipsDescendants = true
		grow.ZIndex = self.Z + 9
		grow.Parent = container
		local inner = Instance.new("Frame")
		inner.BackgroundTransparency = 1
		inner.AnchorPoint = Vector2.new(1, 0.5)
		inner.Position = UDim2.fromScale(1, 0.5)
		inner.Size = UDim2.fromOffset(spec[3], 30)
		inner.ZIndex = self.Z + 9
		inner.Parent = grow
		local taper = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.12, 0),
			NumberSequenceKeypoint.new(0.8, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		local glow = Instance.new("Frame")
		glow.BorderSizePixel = 0
		glow.BackgroundColor3 = EMBER
		glow.BackgroundTransparency = 0.1
		glow.AnchorPoint = Vector2.new(0.5, 0.5)
		glow.Position = UDim2.fromScale(0.5, 0.5)
		glow.Size = UDim2.new(1, 0, 0, 12)
		glow.ZIndex = self.Z + 9
		glow.Parent = inner
		local gg = Instance.new("UIGradient")
		gg.Transparency = taper
		gg.Parent = glow
		-- the cut itself: a dark gouge with a thin lit lower lip
		local lip = Instance.new("Frame")
		lip.BorderSizePixel = 0
		lip.BackgroundColor3 = Color3.fromRGB(255, 226, 170)
		lip.AnchorPoint = Vector2.new(0.5, 0)
		lip.Position = UDim2.new(0.5, 0, 0.5, 2)
		lip.Size = UDim2.new(0.94, 0, 0, 2)
		lip.ZIndex = self.Z + 10
		lip.Parent = inner
		local lg = Instance.new("UIGradient")
		lg.Transparency = taper
		lg.Parent = lip
		local cut = Instance.new("Frame")
		cut.BorderSizePixel = 0
		cut.BackgroundColor3 = Color3.fromRGB(14, 5, 2)
		cut.AnchorPoint = Vector2.new(0.5, 0.5)
		cut.Position = UDim2.fromScale(0.5, 0.5)
		cut.Size = UDim2.new(0.96, 0, 0, 6)
		cut.ZIndex = self.Z + 10
		cut.Parent = inner
		local cg = Instance.new("UIGradient")
		cg.Transparency = taper
		cg.Parent = cut
		table.insert(self.Slashes, { Grow = grow, Glow = glow })
	end
end

local function buildSubtitle(self, text: string)
	self.SubLetters = {}
	local size = 25
	local track = 9
	local widths, total = {}, 0
	for i = 1, #text do
		local ch = string.sub(text, i, i)
		local w = if ch == " " then size * 0.55 else measure(ch, SUB_FONT, size)
		widths[i] = w
		total += w + (if i < #text then track else 0)
	end
	local x = W / 2 - total / 2
	for i = 1, #text do
		local ch = string.sub(text, i, i)
		local w = widths[i]
		if ch ~= " " then
			local l = Instance.new("TextLabel")
			l.BackgroundTransparency = 1
			l.Text = ch
			l.FontFace = SUB_FONT
			l.TextSize = size
			l.TextColor3 = Color3.fromRGB(236, 226, 206)
			l.AnchorPoint = Vector2.new(0.5, 0.5)
			l.Position = UDim2.fromOffset(x + w / 2, SUB_Y)
			l.Size = UDim2.fromOffset(w + 8, size + 8)
			l.ZIndex = self.Z + 3
			l.Parent = self.Canvas
			stroke(l, 2, INK, 0.2)
			table.insert(self.SubLetters, l)
		end
		x += w + track
	end
	-- thin rules either side, ending in small diamonds
	self.Rules = {}
	for _, side in { -1, 1 } do
		local rule = Instance.new("Frame")
		rule.BorderSizePixel = 0
		rule.BackgroundColor3 = Color3.fromRGB(230, 160, 70)
		rule.AnchorPoint = Vector2.new(if side < 0 then 1 else 0, 0.5)
		rule.Position = UDim2.fromOffset(W / 2 + side * (total / 2 + 22), SUB_Y)
		rule.Size = UDim2.fromOffset(150, 2)
		rule.ZIndex = self.Z + 3
		rule.Parent = self.Canvas
		local rg = Instance.new("UIGradient")
		rg.Transparency = NumberSequence.new(if side < 0 then 1 else 0, if side < 0 then 0 else 1)
		rg.Parent = rule
		local dia = Instance.new("Frame")
		dia.BorderSizePixel = 0
		dia.BackgroundColor3 = Color3.fromRGB(255, 190, 80)
		dia.AnchorPoint = Vector2.new(0.5, 0.5)
		dia.Position = UDim2.new(if side < 0 then 1 else 0, side * -2, 0.5, 0)
		dia.Size = UDim2.fromOffset(8, 8)
		dia.Rotation = 45
		dia.ZIndex = self.Z + 3
		dia.Parent = rule
		table.insert(self.Rules, rule)
	end
end

function TitleCard.new(parent: Instance, opts: { Subtitle: string?, ZIndex: number? }?)
	local o = opts or {}
	local self = setmetatable({}, TitleCard)
	self.Z = o.ZIndex or 10
	self.Letters = {}
	self.Alive = true
	self.Spin = 0 -- clock: extra hand spin speed (the entrance races the hands backwards)
	self.HandAngle = 0
	self.LastSecond = -1

	local root = Instance.new("CanvasGroup")
	root.Name = "PH_TitleCard"
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromOffset(W * 1.24, H * 1.24) -- room for the glow and the shake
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

	-- warm glow behind, and the thin "time rift" streak of light through the middle
	local glow = Instance.new("ImageLabel")
	glow.BackgroundTransparency = 1
	glow.Image = "rbxassetid://121879433493269"
	glow.ImageColor3 = Color3.fromRGB(255, 120, 36)
	glow.ImageTransparency = 1
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromOffset(W / 2, 196)
	glow.Size = UDim2.fromOffset(W * 1.05, H * 0.95)
	glow.ZIndex = self.Z + 1
	glow.Parent = canvas
	self.Glow = glow
	local streak = Instance.new("Frame")
	streak.BorderSizePixel = 0
	streak.BackgroundColor3 = Color3.fromRGB(255, 220, 160)
	streak.AnchorPoint = Vector2.new(0.5, 0.5)
	streak.Position = UDim2.fromOffset(W / 2, 192)
	streak.Size = UDim2.fromOffset(W * 1.15, 3)
	streak.BackgroundTransparency = 1
	streak.ZIndex = self.Z + 1
	streak.Parent = canvas
	local sgr = Instance.new("UIGradient")
	sgr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) })
	sgr.Parent = streak
	self.Streak = streak

	-- PRIMAL
	local line1 = "PRIMAL"
	local track1 = 10
	local w1, sum1 = {}, 0
	for i = 1, #line1 do
		w1[i] = measure(string.sub(line1, i, i), FONT, BASE) * UP
		sum1 += w1[i]
	end
	local total1 = sum1 + track1 * (#line1 - 1)
	local x = W / 2 - total1 / 2
	local centers = {}
	for i = 1, #line1 do
		centers[i] = x + w1[i] / 2
		castLetter(self, string.sub(line1, i, i), centers[i], LINE1_Y, w1[i])
		x += w1[i] + track1
	end
	self.SlashX = (centers[4] + centers[5]) / 2 -- the claws rake through "IMAL"
	-- HOUR, spread to the same width as PRIMAL; the O is the clock
	local clockD = math.floor(SIZE * 0.74)
	local glyphs = { "H", "O", "U", "R" }
	local w2, sum2 = {}, 0
	for i, ch in glyphs do
		w2[i] = if ch == "O" then clockD else measure(ch, FONT, BASE) * UP
		sum2 += w2[i]
	end
	local track2 = math.clamp((total1 - sum2) / (#glyphs - 1), 12, 30)
	local total2 = sum2 + track2 * (#glyphs - 1)
	x = W / 2 - total2 / 2
	for i, ch in glyphs do
		if ch == "O" then
			buildClock(self, x + w2[i] / 2, LINE2_Y + 2, clockD)
		else
			castLetter(self, ch, x + w2[i] / 2, LINE2_Y, w2[i])
		end
		x += w2[i] + track2
	end

	buildSlashes(self)
	buildSubtitle(self, o.Subtitle or "SURVIVE THE UNKNOWN")

	-- per frame: the clock runs, a sheen sweeps the letters now and then, the glow breathes
	self.Conn = RunService.RenderStepped:Connect(function(dt)
		self:_step(dt)
	end)
	return self
end

function TitleCard:_step(dt: number)
	local c = os.clock()
	if self.Spin ~= 0 then
		self.HandAngle += self.Spin * dt
	else
		-- real time once the entrance is over: the second hand ticks
		local sec = math.floor(c)
		if sec ~= self.LastSecond then
			self.LastSecond = sec
			self.HandAngle += 6
		end
	end
	if self.SecondHand then
		self.SecondHand.Rotation = self.HandAngle
		self.MinuteHand.Rotation = self.HandAngle / 12 + (self.MinuteBase or 0)
		self.HourHand.Rotation = self.HandAngle / 144 + (self.HourBase or 0)
	end
	-- a light sweeps across the cast letters every few seconds, left to right
	local sweep = (c % 5.5) / 1.4 -- 0..1 during the sweep, then rests off the edge
	for _, l in self.Letters do
		local k = sweep * 1.4 - (l.X / W) * 0.4
		l.Sheen.Offset = Vector2.new(-1.2 + k * 2.4, 0)
	end
	if self.GlowOn then
		self.Glow.ImageTransparency = 0.5 + math.sin(c * 1.6) * 0.07
	end
	-- shake (entrance impact)
	if self.ShakeUntil and c < self.ShakeUntil then
		local a = (self.ShakeUntil - c) / 0.45 * 9
		self.Canvas.Position = UDim2.new(0.5, math.random(-100, 100) / 100 * a, 0.5, math.random(-100, 100) / 100 * a)
	elseif self.ShakeUntil then
		self.ShakeUntil = nil
		self.Canvas.Position = UDim2.fromScale(0.5, 0.5)
	end
end

function TitleCard:SetScale(s: number)
	self.RootScale.Scale = s
end

local function setVisible(list: { any }, on: boolean)
	for _, l in list do
		local g = if typeof(l) == "table" then l.Holder else l
		g.Visible = on
	end
end

-- everything in place at once (no sounds)
function TitleCard:ShowStatic()
	self.Root.GroupTransparency = 0
	self.GlowOn = true
	self.Spin = 0
	self.MinuteBase, self.HourBase = 0, 0
	for _, s in self.Slashes do
		s.Grow.Size = UDim2.fromScale(1, 1)
		s.Glow.BackgroundTransparency = 0.82
	end
end

-- the full entrance. Cue(name) fires at "Clock", "Boom", "Slash", "Sub".
function TitleCard:PlayIntro(opts: { ClockFirst: boolean?, Cue: ((string) -> ())? }?)
	local o = opts or {}
	local cue = o.Cue or function() end
	setVisible(self.Letters, false)
	setVisible(self.SubLetters, false)
	setVisible(self.Rules, false)
	for _, s in self.Slashes do
		s.Grow.Size = UDim2.fromScale(0, 1)
	end
	self.Root.GroupTransparency = 0
	self.MinuteBase, self.HourBase = 0, 0
	if o.ClockFirst then
		-- the clock alone in the dark, its hands racing backwards faster and faster
		self.Clock.Holder.Visible = true
		self.Clock.Scale.Scale = 1.5
		self.Clock.Holder.Position = UDim2.fromOffset(W / 2, H / 2 - 10)
		local home = self.ClockHome
		cue("Clock")
		local t0 = os.clock()
		while os.clock() - t0 < 1.9 and self.Alive do
			local t = (os.clock() - t0) / 1.9
			self.Spin = -(120 + t * t * 2600)
			self.Clock.Scale.Scale = 1.5 - t * 0.25
			task.wait()
		end
		-- snap home into the O of HOUR
		self.Spin = 0
		self.HandAngle = 0
		self.Clock.Holder.Position = home
	else
		self.Spin = 0
	end
	if not self.Alive then
		return
	end
	-- BOOM: every letter slams in, the glow and the light streak flare, the title shakes
	cue("Boom")
	self.Clock.Holder.Visible = true
	self.Clock.Scale.Scale = 1.3
	TweenService:Create(self.Clock.Scale, TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	for i, l in self.Letters do
		l.Holder.Visible = true
		l.Scale.Scale = UP * (1.45 + (i % 2) * 0.1)
		TweenService:Create(l.Scale, TweenInfo.new(0.38 + i * 0.012, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = UP }):Play()
	end
	self.Glow.ImageTransparency = 0.05
	TweenService:Create(self.Glow, TweenInfo.new(1.2), { ImageTransparency = 0.5 }):Play()
	self.Streak.BackgroundTransparency = 0
	self.Streak.Size = UDim2.fromOffset(W * 0.2, 5)
	TweenService:Create(self.Streak, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(W * 1.15, 2) }):Play()
	TweenService:Create(self.Streak, TweenInfo.new(1.4), { BackgroundTransparency = 0.75 }):Play()
	self.ShakeUntil = os.clock() + 0.45
	task.delay(1.2, function()
		self.GlowOn = true
	end)
	task.wait(0.75)
	if not self.Alive then
		return
	end
	-- claw marks rip across, upper right to lower left
	cue("Slash")
	for i, s in self.Slashes do
		task.delay((i - 1) * 0.07, function()
			if not self.Alive then
				return
			end
			s.Glow.BackgroundTransparency = 0
			TweenService:Create(s.Grow, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = UDim2.fromScale(1, 1) }):Play()
			TweenService:Create(s.Glow, TweenInfo.new(1.8), { BackgroundTransparency = 0.82 }):Play()
		end)
	end
	task.wait(0.6)
	if not self.Alive then
		return
	end
	-- the subtitle spells itself out
	cue("Sub")
	for _, r in self.Rules do
		r.Visible = true
	end
	for _, l in self.SubLetters do
		l.Visible = true
		l.TextTransparency = 1
		local p = l.Position
		l.Position = p + UDim2.fromOffset(0, 8)
		TweenService:Create(l, TweenInfo.new(0.25), { TextTransparency = 0, Position = p }):Play()
		task.wait(0.035)
	end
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
