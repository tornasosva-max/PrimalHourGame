-- Reticle: center dot with four ticks that tighten while aiming, plus hit markers
-- (white = hit, orange = weak point, red = kill) and floating damage numbers.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Controllers = script.Parent.Parent.Controllers
local State = require(Controllers.State)
local UIKit = require(script.Parent.UIKit)

local Reticle = {}

local gui: ScreenGui
local markerLines: { Frame } = {}
local markerScale: UIScale

function Reticle.Hit(weak: boolean, killed: boolean)
	local color = if killed then Color3.fromRGB(255, 60, 60) elseif weak then UIKit.Theme.Accent else Color3.new(1, 1, 1)
	for _, line in markerLines do
		line.BackgroundColor3 = color
		line.BackgroundTransparency = 0
		TweenService:Create(line, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
	end
	markerScale.Scale = if killed then 1.6 else 1.25
	TweenService:Create(markerScale, TweenInfo.new(0.2), { Scale = 1 }):Play()
end

-- Progress ring (v94) ----------------------------------------------------------------------------
-- A ring of dots around the crosshair that fills clockwise over `seconds` (reloads, the grapple
-- recharge), with a small word under it, then pops and fades. A newer ring replaces the old one;
-- Reticle.CancelProgress(kind) clears it early (weapon switched, reload interrupted).

local RING_DOTS = 36
local RING_RADIUS = 21
local ring: Frame
local ringDots: { Frame } = {}
local ringLabel: TextLabel
local ringScale: UIScale
local ringJob = { Kind = "", Start = 0, Duration = 0, Active = false, Color = Color3.new(1, 1, 1) }

function Reticle.Progress(kind: string, seconds: number, text: string?, color: Color3?)
	if not ring or type(seconds) ~= "number" or seconds <= 0 then
		return
	end
	ringJob.Kind, ringJob.Start, ringJob.Duration, ringJob.Active = kind, os.clock(), seconds, true
	ringJob.Color = color or Color3.new(1, 1, 1)
	ringLabel.Text = text or ""
	ringLabel.TextColor3 = ringJob.Color
	ring.GroupTransparency = 0
	ring.Visible = true
	ringScale.Scale = 0.6
	TweenService:Create(ringScale, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

function Reticle.CancelProgress(kind: string?)
	if ring and ringJob.Active and (kind == nil or kind == ringJob.Kind) then
		ringJob.Active = false
		TweenService:Create(ring, TweenInfo.new(0.15), { GroupTransparency = 1 }):Play()
	end
end

local function buildRing(parent: Instance)
	ring = Instance.new("CanvasGroup")
	ring.Name = "ProgressRing"
	ring.BackgroundTransparency = 1
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromOffset(RING_RADIUS * 2 + 16, RING_RADIUS * 2 + 34)
	ring.Visible = false
	ring.GroupTransparency = 1
	ring.Parent = parent
	ringScale = Instance.new("UIScale")
	ringScale.Parent = ring
	local cy = RING_RADIUS + 8
	for i = 1, RING_DOTS do
		local a = (i - 0.5) / RING_DOTS * math.pi * 2 -- starts at 12 o'clock, goes clockwise
		local dot = Instance.new("Frame")
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Position = UDim2.new(0.5, math.sin(a) * RING_RADIUS, 0, cy - math.cos(a) * RING_RADIUS)
		dot.Size = UDim2.fromOffset(3, 6)
		dot.Rotation = math.deg(a)
		dot.BorderSizePixel = 0
		dot.BackgroundColor3 = Color3.new(1, 1, 1)
		dot.BackgroundTransparency = 0.8
		dot.Parent = ring
		UIKit.Corner(dot, 2)
		UIKit.Stroke(dot, Color3.new(0, 0, 0), 1, 0.55)
		ringDots[i] = dot
	end
	ringLabel = UIKit.Label({
		Text = "",
		FontFace = UIKit.Theme.Display,
		TextSize = 11,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeTransparency = 0.35,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, 0),
		Size = UDim2.new(1, 40, 0, 14),
		Parent = ring,
	})
end

local function stepRing()
	if not ringJob.Active then
		return
	end
	local k = math.clamp((os.clock() - ringJob.Start) / ringJob.Duration, 0, 1)
	local lit = k * RING_DOTS
	for i, dot in ringDots do
		local f = math.clamp(lit - (i - 1), 0, 1) -- the leading dot fades in smoothly
		dot.BackgroundTransparency = 0.8 - 0.8 * f
		dot.BackgroundColor3 = ringJob.Color
	end
	if k >= 1 then
		-- done: a quick pop, then fade out
		ringJob.Active = false
		ringScale.Scale = 1
		TweenService:Create(ringScale, TweenInfo.new(0.25, Enum.EasingStyle.Quad), { Scale = 1.35 }):Play()
		TweenService:Create(ring, TweenInfo.new(0.25), { GroupTransparency = 1 }):Play()
	end
end

-- Floating damage numbers (v97) --------------------------------------------------------------------
-- A billboard pinned where the shot landed: it pops in big, drifts up and fades. Weak-point hits
-- are large and orange with a "CRITICAL!" tag (the sound is in SfxController). Hits that land
-- close together within a split second (shotgun pellets, fast SMGs) add up into one number.
local CRIT_COLOR = Color3.fromRGB(255, 150, 30)
local KILL_COLOR = Color3.fromRGB(255, 80, 70)
local MERGE_TIME, MERGE_DIST = 0.15, 5

type Pop = { Board: BillboardGui, Anchor: Attachment, Label: TextLabel, Scale: UIScale, Amount: number, Weak: boolean, Born: number, Last: number, Pos: Vector3, Drift: number }
local pops: { Pop } = {}

local function bump(p: Pop, killed: boolean)
	p.Label.Text = tostring(math.floor(p.Amount + 0.5))
	p.Label.TextColor3 = if killed then KILL_COLOR elseif p.Weak then CRIT_COLOR else Color3.new(1, 1, 1)
	p.Scale.Scale = if p.Weak then 1.9 else 1.5
	p.Last = os.clock()
end

function Reticle.DamageNumber(position: Vector3, amount: number, weak: boolean, killed: boolean?)
	local t = os.clock()
	for _, p in pops do
		if t - p.Last < MERGE_TIME and (p.Pos - position).Magnitude < MERGE_DIST and p.Weak == weak then
			p.Amount += amount
			bump(p, killed == true)
			return
		end
	end

	local anchor = Instance.new("Attachment")
	anchor.Name = "PH_DamageNumber"
	anchor.WorldPosition = position
	anchor.Parent = workspace.Terrain

	local board = Instance.new("BillboardGui")
	board.Adornee = anchor
	board.AlwaysOnTop = true
	board.LightInfluence = 0
	board.MaxDistance = 400
	board.Size = UDim2.fromOffset(160, 80)
	board.StudsOffsetWorldSpace = Vector3.new((math.random() - 0.5) * 2, 0.5, 0)
	board.ResetOnSpawn = false
	board.Parent = gui.Parent

	local scale = Instance.new("UIScale")
	scale.Parent = board

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.6)
	label.Size = UDim2.new(1, 0, 0, if weak then 40 else 28)
	label.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	label.TextSize = if weak then 40 else 26
	label.TextStrokeTransparency = 0
	label.TextStrokeColor3 = if weak then Color3.fromRGB(90, 30, 0) else Color3.new(0, 0, 0)
	label.Parent = board

	if weak then
		local tag = Instance.new("TextLabel")
		tag.Name = "Crit"
		tag.BackgroundTransparency = 1
		tag.AnchorPoint = Vector2.new(0.5, 1)
		tag.Position = UDim2.new(0.5, 0, 0.6, -18)
		tag.Size = UDim2.new(1, 0, 0, 20)
		tag.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
		tag.TextSize = 20
		tag.Text = "CRITICAL!"
		tag.TextColor3 = Color3.fromRGB(255, 235, 90)
		tag.TextStrokeTransparency = 0
		tag.TextStrokeColor3 = Color3.fromRGB(110, 40, 0)
		tag.Rotation = math.random(-8, 8)
		tag.Parent = board
	end

	local p: Pop = { Board = board, Anchor = anchor, Label = label, Scale = scale, Amount = amount, Weak = weak, Born = t, Last = t, Pos = position, Drift = 0 }
	bump(p, killed == true)
	table.insert(pops, p)
end

local function stepPops(dt: number)
	local t = os.clock()
	for i = #pops, 1, -1 do
		local p = pops[i]
		local age = t - p.Last
		local life = if p.Weak then 1.1 else 0.8
		if age > life then
			p.Board:Destroy()
			p.Anchor:Destroy()
			table.remove(pops, i)
			continue
		end
		-- spring the pop back to size, drift up, fade over the last 40%
		p.Scale.Scale += (1 - p.Scale.Scale) * math.min(dt * 14, 1)
		p.Drift += dt * (if p.Weak then 2.2 else 2.8)
		p.Board.StudsOffsetWorldSpace = Vector3.new(p.Board.StudsOffsetWorldSpace.X, 0.5 + p.Drift, 0)
		local fade = math.clamp((age - life * 0.6) / (life * 0.4), 0, 1)
		for _, c in p.Board:GetChildren() do
			if c:IsA("TextLabel") then
				c.TextTransparency = fade
				c.TextStrokeTransparency = fade
			end
		end
	end
end

function Reticle.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_Reticle"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local root = Instance.new("Frame")
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromOffset(40, 40)
	root.Parent = gui

	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromOffset(4, 4)
	dot.BackgroundColor3 = UIKit.Theme.Accent
	dot.BorderSizePixel = 0
	dot.Parent = root
	UIKit.Corner(dot, 2)
	UIKit.Stroke(dot, Color3.new(0, 0, 0), 1, 0.4)

	local ticks = {}
	for i, dir in { Vector2.new(0, -1), Vector2.new(0, 1), Vector2.new(-1, 0), Vector2.new(1, 0) } do
		local tick = Instance.new("Frame")
		tick.AnchorPoint = Vector2.new(0.5, 0.5)
		tick.Size = if dir.X == 0 then UDim2.fromOffset(2, 6) else UDim2.fromOffset(6, 2)
		tick.BackgroundColor3 = Color3.new(1, 1, 1)
		tick.BackgroundTransparency = 0.15
		tick.BorderSizePixel = 0
		tick.Parent = root
		UIKit.Stroke(tick, Color3.new(0, 0, 0), 1, 0.5)
		ticks[i] = { Frame = tick, Dir = dir }
	end

	-- Hit marker: four diagonal strokes
	local marker = Instance.new("Frame")
	marker.BackgroundTransparency = 1
	marker.AnchorPoint = Vector2.new(0.5, 0.5)
	marker.Position = UDim2.fromScale(0.5, 0.5)
	marker.Size = UDim2.fromOffset(30, 30)
	marker.Parent = gui
	markerScale = Instance.new("UIScale")
	markerScale.Parent = marker
	for _, d in { Vector2.new(-1, -1), Vector2.new(1, -1), Vector2.new(-1, 1), Vector2.new(1, 1) } do
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Position = UDim2.new(0.5, d.X * 9, 0.5, d.Y * 9)
		line.Size = UDim2.fromOffset(9, 2)
		line.Rotation = if d.X * d.Y > 0 then 45 else -45
		line.BorderSizePixel = 0
		line.BackgroundTransparency = 1
		line.Parent = marker
		table.insert(markerLines, line)
	end

	buildRing(gui)

	local spread = 10
	RunService.RenderStepped:Connect(function(dt)
		stepRing()
		stepPops(dt)
		ring.Visible = ring.GroupTransparency < 0.99 and not State.IsMouseFree() and not State.Cinematic
		local target = if State.Aiming then 5 elseif State.Sprinting then 14 else 9
		spread += (target - spread) * (1 - math.exp(-14 * dt))
		for _, t in ticks do
			t.Frame.Position = UDim2.new(0.5, t.Dir.X * spread, 0.5, t.Dir.Y * spread)
		end
		root.Visible = not State.IsMouseFree() and not State.Cinematic
	end)
end

return Reticle
