-- LowHealthController: tunnel vision (dark + blurred edges), drained color,
-- muffled audio and a heartbeat that speeds up as health falls.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage.Shared
local CameraConfig = require(Shared.Config.Camera)
local Audio = require(Shared.Config.Audio)

local Controllers = script.Parent
local AudioController = require(Controllers.AudioController)

local player = Players.LocalPlayer

local LowHealthController = {}

local severity = 0 -- smoothed 0..1
local pulseTime = 0
local edges: { Frame } = {}
local blur: BlurEffect
local grade: ColorCorrectionEffect
local heartbeat: Sound? = nil

local function makeEdge(parent: Instance, name: string, size: UDim2, position: UDim2, rotation: number)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = Color3.new(0, 0, 0)
	frame.BorderSizePixel = 0
	frame.Size = size
	frame.Position = position
	frame.BackgroundTransparency = 1
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.55, 0.65),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = frame
	frame.Parent = parent
	table.insert(edges, frame)
end

local function buildGui()
	local gui = Instance.new("ScreenGui")
	gui.Name = "PH_LowHealth"
	gui.IgnoreGuiInset = true
	-- v149: right out to the real screen edges (it stopped at the phone's safe area, leaving a
	-- dark box with bright strips down the sides)
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ClipToDeviceSafeArea = false
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Gradient runs from opaque at the screen edge to clear toward the middle.
	makeEdge(gui, "Top", UDim2.fromScale(1, 0.4), UDim2.fromScale(0, 0), 90)
	makeEdge(gui, "Bottom", UDim2.fromScale(1, 0.4), UDim2.fromScale(0, 0.6), -90)
	makeEdge(gui, "Left", UDim2.fromScale(0.35, 1), UDim2.fromScale(0, 0), 0)
	makeEdge(gui, "Right", UDim2.fromScale(0.35, 1), UDim2.fromScale(0.65, 0), 180)
end

local function healthFraction(): number
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.MaxHealth <= 0 or humanoid.Health <= 0 then
		return 1
	end
	return humanoid.Health / humanoid.MaxHealth
end

local function update(dt: number)
	local threshold = CameraConfig.LowHealthThreshold
	local target = math.clamp((threshold - healthFraction()) / threshold, 0, 1)
	severity += (target - severity) * (1 - math.exp(-3 * dt))

	-- Heart rate: 70 bpm at the threshold up to 150 bpm near death.
	local bpm = 70 + 80 * severity
	pulseTime += dt * bpm / 60
	local beat = math.max(0, math.sin(pulseTime * math.pi * 2)) ^ 6 -- sharp thump
	local pulse = severity * (0.75 + 0.25 * beat)

	for _, edge in edges do
		edge.BackgroundTransparency = 1 - pulse * 0.95
	end
	blur.Size = 10 * severity
	blur.Enabled = severity > 0.01
	grade.Saturation = -0.85 * severity
	grade.Contrast = 0.1 * severity
	grade.Enabled = severity > 0.01

	AudioController.SetMuffle(severity)
	if heartbeat then
		heartbeat.Volume = 0.9 * severity
		heartbeat.PlaybackSpeed = 0.9 + 0.9 * severity
		if severity > 0.02 and not heartbeat.IsPlaying then
			heartbeat:Play()
		elseif severity <= 0.02 and heartbeat.IsPlaying then
			heartbeat:Stop()
		end
	end
end

function LowHealthController.Init()
	buildGui()

	local camera = workspace.CurrentCamera
	blur = Instance.new("BlurEffect")
	blur.Name = "PH_LowHealthBlur"
	blur.Size = 0
	blur.Enabled = false
	blur.Parent = camera

	grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "PH_LowHealthGrade"
	grade.Enabled = false
	grade.Parent = camera

	if Audio.Player.Heartbeat ~= "" then
		local sound = Instance.new("Sound")
		sound.Name = "PH_Heartbeat"
		sound.SoundId = "rbxassetid://" .. string.gsub(Audio.Player.Heartbeat, "rbxassetid://", "")
		sound.Looped = true
		sound.Volume = 0
		-- Not in the muffled group: the heartbeat should stay crisp.
		sound.Parent = SoundService
		heartbeat = sound
	end

	RunService.RenderStepped:Connect(update)
end

return LowHealthController
