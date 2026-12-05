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

-- Floating number at a world position.
function Reticle.DamageNumber(position: Vector3, amount: number, weak: boolean)
	local camera = workspace.CurrentCamera
	local screen, visible = camera:WorldToViewportPoint(position)
	if not visible then
		return
	end
	local label = UIKit.Label({
		Text = tostring(amount),
		FontFace = UIKit.Theme.Mono,
		TextSize = if weak then 24 else 18,
		TextColor3 = if weak then UIKit.Theme.Accent else Color3.new(1, 1, 1),
		TextStrokeTransparency = 0.3,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(screen.X + math.random(-12, 12), screen.Y),
		Size = UDim2.fromOffset(80, 24),
		Parent = gui,
	})
	TweenService:Create(label, TweenInfo.new(0.8, Enum.EasingStyle.Quad), { Position = label.Position - UDim2.fromOffset(0, 40), TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(0.85, function()
		label:Destroy()
	end)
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

	local spread = 10
	RunService.RenderStepped:Connect(function(dt)
		local target = if State.Aiming then 5 elseif State.Sprinting then 14 else 9
		spread += (target - spread) * (1 - math.exp(-14 * dt))
		for _, t in ticks do
			t.Frame.Position = UDim2.new(0.5, t.Dir.X * spread, 0.5, t.Dir.Y * spread)
		end
		root.Visible = not State.IsMouseFree() and not State.Cinematic
	end)
end

return Reticle
