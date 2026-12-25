-- StalkerAnims (v177): how the thing in the dark moves and sounds. DinoClient calls Layer after its own pose, so
-- these joints win. What it is doing comes from the server (attribute Stalk, Survival/Stalker):
--   Watch   stands still between the trees, head tilted, breathing
--   Chase   runs bent forward with its long arms reaching for you, jaw open
--   Back    walks backwards for a moment after a bite
--   Edge    stands at the edge of the light and sways, angry
--   Scared  your flashlight hit it: arms over its eyes, shaking
--   Gone    turns round and runs, arms swinging
-- Sounds: hollow breathing the whole time, claws in the leaves with every step, a screech when it starts running
-- and a high scream when the light hits it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Audio = require(ReplicatedStorage.Shared.Config.Audio)
local Controllers = script.Parent
local AudioController = require(Controllers.AudioController)
local SfxController = require(Controllers.SfxController)

local StalkerAnims = {}

local ANG = CFrame.Angles
local STEP = "74732964293646" -- (the soft footstep the players have too)

-- one pose: lean (body), neck, tilt (head to the side), jaw, arm (forward), out (arms to the side), swing (arms),
-- stride (legs), shake
type Pose = { Lean: number, Neck: number, Tilt: number, Jaw: number, Arm: number, Out: number, Swing: number, Stride: number, Shake: number }
local POSES: { [string]: Pose } = {
	Watch = { Lean = -0.06, Neck = 0.05, Tilt = 0.42, Jaw = 0.05, Arm = 0.05, Out = 0.06, Swing = 0.1, Stride = 0.7, Shake = 0 },
	Prowl = { Lean = -0.4, Neck = 0.3, Tilt = 0.3, Jaw = 0.25, Arm = 0.5, Out = 0.2, Swing = 0.35, Stride = 0.75, Shake = 0 },
	Dare = { Lean = -0.5, Neck = 0.4, Tilt = -0.15, Jaw = 0.85, Arm = 1.25, Out = 0.25, Swing = 0.35, Stride = 1, Shake = 0.01 },
	Chase = { Lean = -0.55, Neck = 0.42, Tilt = 0, Jaw = 0.7, Arm = 1.15, Out = 0.16, Swing = 0.4, Stride = 1.05, Shake = 0 },
	Back = { Lean = -0.2, Neck = 0.12, Tilt = -0.2, Jaw = 0.35, Arm = 0.45, Out = 0.3, Swing = 0.15, Stride = 0.6, Shake = 0 },
	Edge = { Lean = -0.3, Neck = 0.2, Tilt = 0.15, Jaw = 0.5, Arm = 0.35, Out = 0.5, Swing = 0.1, Stride = 0.6, Shake = 0.012 },
	Scared = { Lean = 0.24, Neck = -0.3, Tilt = 0.5, Jaw = 0.85, Arm = 2.35, Out = -0.3, Swing = 0, Stride = 0.2, Shake = 0.06 },
	Gone = { Lean = -0.62, Neck = 0.3, Tilt = 0, Jaw = 0.25, Arm = 0.2, Out = 0.2, Swing = 1.05, Stride = 1.2, Shake = 0 },
}

local function setT(a: any, name: string, cf: CFrame)
	local m = a.Motors[name]
	if m then
		m.Transform = cf
	end
end

local function voice(pos: Vector3, volume: number, pitch: number)
	local v = Audio.Voices.Night
	SfxController.PlayAt(v.Ids[math.random(1, #v.Ids)], pos, volume, v.Pitch * pitch, 220, 3)
end

local function start(a: any): any
	local s = { Pose = table.clone(POSES.Watch), Phase = 0, Side = 1, Was = "", NextGrowl = os.clock() + 2 }
	local breath = Instance.new("Sound")
	breath.Name = "Breath"
	breath.SoundId = "rbxassetid://" .. Audio.Intro.Presence.Id
	breath.Looped = true
	breath.PlaybackSpeed = 1.35
	breath.Volume = 1.1
	breath.RollOffMode = Enum.RollOffMode.InverseTapered
	breath.RollOffMinDistance, breath.RollOffMaxDistance = 10, 95
	breath.SoundGroup = AudioController.GetSfxGroup()
	breath.Parent = a.Root
	breath:Play()
	s.Breath = breath
	return s
end

function StalkerAnims.Layer(a: any, dt: number)
	local s = a.Stalk or start(a)
	a.Stalk = s
	local clock = os.clock()
	local what = a.Model:GetAttribute("Stalk") or "Watch"
	local goal = POSES[what] or POSES.Watch
	local pos = a.Root.Position

	if what ~= s.Was then
		if what == "Chase" and s.Was ~= "Back" then
			voice(pos, 1.5, 1)
		elseif what == "Scared" then
			voice(pos, 1.8, 2.1) -- (a high scream)
			voice(pos, 1.1, 1.5)
		elseif what == "Edge" then
			voice(pos, 1.1, 0.8)
		end
		s.Was, s.At = what, clock
	end
	if clock > s.NextGrowl then
		s.NextGrowl = clock + (if what == "Chase" then 1.8 else 3.5) + math.random() * 2
		if what ~= "Scared" then
			voice(pos, if what == "Chase" then 0.8 else 0.45, if what == "Gone" then 1.6 else 0.72)
		end
	end

	-- the pose flows into the next one; the fright comes at once
	local k = math.min(1, dt * (if what == "Scared" then 16 else 7))
	local p = s.Pose
	for key, v in goal :: any do
		p[key] += (v - p[key]) * k
	end

	-- legs: long steps, faster the faster it goes
	local go = math.clamp(a.Speed / 9, 0, 1)
	s.Phase += dt * (2 + a.Speed * 0.42) * go
	local wave = math.sin(s.Phase)
	local side = if wave >= 0 then 1 else -1
	if side ~= s.Side then
		s.Side = side
		if go > 0.25 then
			SfxController.PlayAt(STEP, pos - Vector3.new(0, 3, 0), 1.1, 0.62, 110, 0.5)
		end
	end
	local breathe = math.sin(clock * 2.1)
	local shake = Vector3.new(math.sin(clock * 61), math.sin(clock * 53 + 1), math.sin(clock * 47 + 2)) * p.Shake
	local stride = wave * p.Stride * go
	local bob = math.abs(math.cos(s.Phase)) * 0.35 * go

	setT(a, "Pelvis", CFrame.new(shake.X * 3, bob - (if what == "Scared" then 0.5 else 0), shake.Z * 3) * ANG(p.Lean + breathe * 0.02, wave * 0.1 * go, shake.Z))
	setT(a, "Neck", ANG(p.Neck + breathe * 0.03, 0, 0))
	setT(a, "Head", ANG(shake.X * 2, math.sin(clock * 0.7) * 0.12, p.Tilt + shake.Y))
	setT(a, "Jaw", ANG(p.Jaw, 0, 0))
	setT(a, "LegL", ANG(stride, 0, 0))
	setT(a, "LegR", ANG(-stride, 0, 0))
	-- (both arms reach, one a little further with every step)
	setT(a, "ArmL", ANG(p.Arm - wave * p.Swing * go + breathe * 0.04, 0, -p.Out + shake.X))
	setT(a, "ArmR", ANG(p.Arm + wave * p.Swing * go - breathe * 0.04, 0, p.Out + shake.Y))
	setT(a, "Tail1", ANG(0.1, math.sin(clock * 1.7) * 0.25, 0))
	setT(a, "Tail2", ANG(0.05, math.sin(clock * 1.7 - 0.7) * 0.3, 0))
	setT(a, "Tail3", ANG(0, math.sin(clock * 1.7 - 1.4) * 0.35, 0))
end

return StalkerAnims
