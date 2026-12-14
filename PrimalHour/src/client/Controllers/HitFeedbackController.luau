-- HitFeedbackController: makes getting hit by a dino unmistakable.
--  * red flash: a vignette on all four edges, strongest on the side the hit came from
--  * screen shake scaled by damage and the attacker's size
--  * knockback away from the attacker (a short push on your own character)
--  * a low thud
-- Triggered by the server's PlayerHit event (DinoService / DinoModeService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Modules.Net)
local Audio = require(Shared.Config.Audio)

local Controllers = script.Parent
local CameraShake = require(Controllers.CameraShake)

local player = Players.LocalPlayer

local HitFeedbackController = {}

local gui: ScreenGui
local edges: { [string]: Frame } = {}
local tint: Frame

local RED = Color3.fromRGB(220, 20, 20)

local function edge(name: string, anchor: Vector2, pos: UDim2, size: UDim2, rotation: number)
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = RED
	f.BorderSizePixel = 0
	f.AnchorPoint = anchor
	f.Position = pos
	f.Size = size
	f.BackgroundTransparency = 1
	f.Parent = gui
	local g = Instance.new("UIGradient")
	-- opaque at the screen edge, fading toward the middle
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Rotation = rotation
	g.Parent = f
	edges[name] = f
end

local function flash(side: string?, strength: number)
	-- whole-screen tint pulse
	-- even a small bite should be obvious; big hits go almost fully red at the edge
	tint.BackgroundTransparency = math.clamp(0.82 - strength * 0.25, 0.55, 0.85)
	TweenService:Create(tint, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
	for name, f in edges do
		local s = if name == side then 0.5 + strength * 0.5 else 0.25 + strength * 0.3
		f.BackgroundTransparency = math.clamp(1 - s, 0, 1)
		TweenService:Create(f, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
	end
end

local function knockback(root: BasePart, from: Vector3, power: number)
	local away = Vector3.new(root.Position.X - from.X, 0, root.Position.Z - from.Z)
	if away.Magnitude < 0.1 then
		away = -root.CFrame.LookVector
	end
	local att = Instance.new("Attachment")
	att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.MaxForce = math.huge
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VectorVelocity = away.Unit * power + Vector3.new(0, math.clamp(power * 0.35, 8, 24), 0)
	lv.Parent = root
	task.delay(0.14, function()
		lv:Destroy()
		att:Destroy()
	end)
end

local function thud(root: BasePart, strength: number)
	local id = Audio.Sfx and Audio.Sfx.Footstep
	if not id or id == "" then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. id
	s.Volume = 0.6 + strength * 0.5
	s.PlaybackSpeed = 0.45
	s.SoundGroup = require(Controllers.AudioController).GetSfxGroup()
	s.Parent = root
	s:Play()
	game:GetService("Debris"):AddItem(s, 3)
end

local function onHit(from: any, damage: any, size: any)
	if typeof(from) ~= "Vector3" or type(damage) ~= "number" then
		return
	end
	size = if type(size) == "number" then size else 6
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not hum then
		return
	end
	local strength = math.clamp(damage / 30 + size / 40, 0.35, 1)

	-- which side of the screen the hit came from
	local cam = workspace.CurrentCamera
	local side = "Bottom"
	if cam then
		local rel = cam.CFrame:PointToObjectSpace(from)
		local flatRel = Vector2.new(rel.X, -rel.Z)
		if flatRel.Magnitude > 0.1 then
			local a = math.deg(math.atan2(flatRel.X, flatRel.Y)) -- 0 = ahead, 90 = right
			side = if math.abs(a) < 45 then "Top" elseif a >= 45 and a < 135 then "Right" elseif a <= -45 and a > -135 then "Left" else "Bottom"
		end
	end
	local Settings = require(Controllers.SettingsController)
	if Settings.Get("HitFlash") ~= false then
		flash(side, strength)
	end
	CameraShake.AddTrauma(math.clamp(0.22 + damage / 70 + size / 70, 0.25, 0.85))
	thud(root, strength)

	-- knockback (not while driving, downed or in Dino Mode)
	if Settings.Get("HitKnockback") ~= false and not hum.Sit and not character:GetAttribute("Downed") and not character:GetAttribute("IsDino") and hum.Health > 0 then
		knockback(root, from, math.clamp(22 + damage * 0.7 + size * 1.6, 24, 80))
	end
end

function HitFeedbackController.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_HitFX"
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None -- (v149: the red edges reach the real screen edges)
	gui.ClipToDeviceSafeArea = false
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 55
	gui.Parent = player:WaitForChild("PlayerGui")

	tint = Instance.new("Frame")
	tint.Name = "Tint"
	tint.BackgroundColor3 = RED
	tint.BackgroundTransparency = 1
	tint.BorderSizePixel = 0
	tint.Size = UDim2.fromScale(1, 1)
	tint.Parent = gui

	edge("Top", Vector2.new(0, 0), UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.35), 90)
	edge("Bottom", Vector2.new(0, 1), UDim2.fromScale(0, 1), UDim2.fromScale(1, 0.35), -90)
	edge("Left", Vector2.new(0, 0), UDim2.fromScale(0, 0), UDim2.fromScale(0.3, 1), 0)
	edge("Right", Vector2.new(1, 0), UDim2.fromScale(1, 0), UDim2.fromScale(0.3, 1), 180)

	Net.Get("PlayerHit").OnClientEvent:Connect(onHit)
end

return HitFeedbackController
