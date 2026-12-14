-- Vfx (v119): PRIMAL HOUR's shared visual-effects library.
-- Textured particles, beams, trails, flashes of light and ground decals, all built from the game's
-- own sprite sheets (shared/Config/VfxTextures, drawn by tools/vfx_textures.py). Purely local and
-- cosmetic: nothing here touches gameplay.
--
-- Low level:   Vfx.Emit(preset, where, count, opts)   Vfx.Beam(from, to, opts)   Vfx.Light(...)
--              Vfx.Decal(pos, normal, opts)   Vfx.Trail(part, opts)   Vfx.Animate(seconds, fn, done)
-- Ready-made:  Hit, Muzzle, Tracer, Explosion, Smoke, FireArea, Heal, LevelUp, Capture, Shatter, Chip,
--              Splash, Dust, Stomp, Burst, Shockwave, Lightning, Projectile, Sparkle, ClawSwipe
-- Effects scale down with distance and on phones / low graphics settings.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local T = require(ReplicatedStorage.Shared.Config.VfxTextures)

local Vfx = {}
Vfx.Tex = T

local rng = Random.new()
local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.new(0, 1, 0)
local TAU = math.pi * 2

-- helpers --------------------------------------------------------------------------------------------

local function NR(a: number, b: number?): NumberRange
	return NumberRange.new(a, b or a)
end

local function NS(...: number): NumberSequence
	local args = { ... }
	local kps = {}
	for i = 1, #args, 2 do
		table.insert(kps, NumberSequenceKeypoint.new(args[i], args[i + 1]))
	end
	return NumberSequence.new(kps)
end
Vfx.NS = NS

-- Flame tongues for burning ground: every particle gets its own height and width (keypoint
-- envelopes), so a row of flames looks like fire instead of identical spikes.
local NSK = NumberSequenceKeypoint.new
function Vfx.FlameSize(s: number): NumberSequence
	return NumberSequence.new({ NSK(0, 1.3 * s, 0.35 * s), NSK(0.5, 2 * s, 0.6 * s), NSK(1, 0.6 * s, 0.25 * s) })
end
Vfx.FlameSquash = NumberSequence.new({ NSK(0, 0.2, 0.3), NSK(1, 0.2, 0.3) })

local function CS(c: any): ColorSequence
	if typeof(c) == "ColorSequence" then
		return c
	end
	return ColorSequence.new(c)
end
Vfx.CS = CS

-- a colour that fades from a hot white-ish core to the tint
function Vfx.Hot(color: Color3, whiteness: number?): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, color:Lerp(WHITE, whiteness or 0.6)),
		ColorSequenceKeypoint.new(0.35, color),
		ColorSequenceKeypoint.new(1, color),
	})
end

local function scaleNS(seq: NumberSequence, k: number): NumberSequence
	local kps = {}
	for _, kp in seq.Keypoints do
		table.insert(kps, NumberSequenceKeypoint.new(kp.Time, kp.Value * k, kp.Envelope * k))
	end
	return NumberSequence.new(kps)
end

local function V2(a: number, b: number?): Vector2
	return Vector2.new(a, b or a)
end

-- CFrame at pos whose UpVector (= particle emission direction "Top") points along dir.
-- (Emitting from an attachment's Front axis breaks VelocityPerpendicular particles when it points
-- straight up, so every preset emits from Top.)
local function axis(pos: Vector3, dir: Vector3?): CFrame
	local d = dir
	if not d or d.Magnitude < 1e-3 then
		d = UP
	end
	d = (d :: Vector3).Unit
	local ref = if math.abs(d.Y) > 0.95 then Vector3.new(1, 0, 0) else UP
	local right = ref:Cross(d).Unit
	return CFrame.fromMatrix(pos, right, d)
end
Vfx.Axis = axis

-- containers -----------------------------------------------------------------------------------------

local folder: Folder? = nil
local host: BasePart? = nil

local function root(): (Folder, BasePart)
	if folder and folder.Parent and host and host.Parent then
		return folder :: Folder, host :: BasePart
	end
	local f = Instance.new("Folder")
	f.Name = "PH_Vfx"
	local h = Instance.new("Part")
	h.Name = "Host"
	h.Anchored = true
	h.CanCollide = false
	h.CanQuery = false
	h.CanTouch = false
	h.CastShadow = false
	h.Transparency = 1
	h.Size = Vector3.one
	h.CFrame = CFrame.new()
	h.Parent = f
	f.Parent = workspace.CurrentCamera
	folder, host = f, h
	return f, h
end

function Vfx.Folder(): Folder
	return (root())
end

-- cleanup: instance -> destroy time
local reapAt: { [Instance]: number } = {}
local function reap(inst: Instance, seconds: number)
	local t = os.clock() + seconds
	if (reapAt[inst] or 0) < t then
		reapAt[inst] = t
	end
end
Vfx.Reap = reap

local function attachAt(where: any): Attachment
	local _, h = root()
	local a = Instance.new("Attachment")
	a.Parent = h -- parent first: WorldCFrame set before parenting is read as a local offset
	if typeof(where) == "CFrame" then
		a.WorldCFrame = where
	else
		a.WorldCFrame = axis(where, UP)
	end
	return a
end
Vfx.AttachAt = attachAt

-- quality / level of detail --------------------------------------------------------------------------

local quality = 1
local function refreshQuality()
	local ok, level = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	-- Roblox already thins particles out on low graphics settings, so only trim gently here (a
	-- second big cut made fires and hits look broken on low-end machines).
	local mobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	if mobile then
		quality = 0.8
	elseif ok and level > 0 and level <= 3 then
		quality = 0.85
	else
		quality = 1
	end
end
refreshQuality()

function Vfx.Quality(): number
	return quality
end

local function camPos(): Vector3?
	local cam = workspace.CurrentCamera
	return cam and cam.CFrame.Position
end

-- 0 = too far to bother, 1 = full detail
local function lod(pos: Vector3): number
	local c = camPos()
	if not c then
		return 1
	end
	local d = (c - pos).Magnitude
	if d > 520 then
		return 0
	elseif d > 280 then
		return 0.35
	elseif d > 140 then
		return 0.65
	end
	return 1
end
Vfx.Lod = lod

local function count(n: number, k: number): number
	return math.max(1, math.floor(n * quality * k + 0.5))
end

-- animation loop -------------------------------------------------------------------------------------

type Anim = { t0: number, d: number, fn: (number) -> (), done: (() -> ())? }
local anims: { Anim } = {}

function Vfx.Animate(seconds: number, fn: (number) -> (), done: (() -> ())?)
	table.insert(anims, { t0 = os.clock(), d = math.max(seconds, 1e-3), fn = fn, done = done })
end

Vfx.Paused = false -- debug: freezes the effects (with ParticleEmitter.TimeScale = 0) for screenshots
local lastFrame = os.clock()
RunService.RenderStepped:Connect(function()
	local now = os.clock()
	local dt = now - lastFrame
	lastFrame = now
	if Vfx.Paused then
		for _, a in anims do
			a.t0 += dt
		end
		return
	end
	local i = 1
	while i <= #anims do
		local a = anims[i]
		local k = (now - a.t0) / a.d
		local finished = k >= 1
		local ok = pcall(a.fn, if finished then 1 else k)
		if finished or not ok then
			if a.done then
				pcall(a.done)
			end
			anims[i] = anims[#anims]
			anims[#anims] = nil
		else
			i += 1
		end
	end
end)

task.spawn(function()
	local tick = 0
	while true do
		task.wait(0.25)
		local now = os.clock()
		if Vfx.Paused then
			for inst, t in reapAt do
				reapAt[inst] = t + 0.25
			end
			continue
		end
		for inst, t in reapAt do
			if now >= t then
				reapAt[inst] = nil
				inst:Destroy()
			end
		end
		tick += 1
		if tick % 40 == 0 then
			refreshQuality()
		end
	end
end)

-- particle presets -----------------------------------------------------------------------------------
-- Sizes are in studs at Scale 1. Every preset emits along the attachment's Top (its UpVector).

local VP = Enum.ParticleOrientation.VelocityParallel
local VPerp = Enum.ParticleOrientation.VelocityPerpendicular
local WorldUp = Enum.ParticleOrientation.FacingCameraWorldUp

local PRESETS: { [string]: { [string]: any } } = {
	Glow = { Texture = T.Glow, Lifetime = NR(0.16, 0.22), Size = NS(0, 2, 1, 4.5), Transparency = NS(0, 0.15, 1, 1), LightEmission = 1, Brightness = 2, ZOffset = 0.5 },
	SoftGlow = { Texture = T.Glow, Lifetime = NR(0.5, 0.6), Size = NS(0, 3, 1, 7), Transparency = NS(0, 0.35, 1, 1), LightEmission = 1, Brightness = 1.5, ZOffset = -0.5 },
	Flash = { Texture = T.Flare, Lifetime = NR(0.08, 0.12), Size = NS(0, 3, 1, 4.5), Transparency = NS(0, 0, 1, 1), LightEmission = 1, Brightness = 4, ZOffset = 1 },
	Impact = { Texture = T.Impact, Lifetime = NR(0.09, 0.13), Size = NS(0, 1.1, 0.4, 2.6, 1, 3), Transparency = NS(0, 0, 0.6, 0.2, 1, 1), Rotation = NR(0, 360), LightEmission = 1, Brightness = 4, ZOffset = 1.2 },
	Sparks = { Texture = T.Spark, Orientation = VP, Lifetime = NR(0.18, 0.4), Speed = NR(22, 48), SpreadAngle = V2(70), Drag = 5, Acceleration = Vector3.new(0, -35, 0), Size = NS(0, 0.5, 1, 0), Transparency = NS(0, 0, 0.7, 0, 1, 1), LightEmission = 1, Brightness = 3, ZOffset = 0.8 },
	Embers = { Texture = T.Glow, Lifetime = NR(0.8, 1.6), Speed = NR(3, 9), SpreadAngle = V2(60), Drag = 1.5, Acceleration = Vector3.new(0, 5, 0), Size = NS(0, 0.4, 1, 0), Transparency = NS(0, 0, 0.5, 0.2, 1, 1), LightEmission = 1, Brightness = 3 },
	Glints = { Texture = T.Star, Lifetime = NR(0.35, 0.7), Speed = NR(4, 10), SpreadAngle = V2(180), Drag = 3, Size = NS(0, 0, 0.25, 1.3, 1, 0), Rotation = NR(-20, 20), LightEmission = 0.7, Brightness = 4, ZOffset = 1 },
	RisingGlints = { Texture = T.Star, Lifetime = NR(0.8, 1.3), Speed = NR(7, 14), SpreadAngle = V2(22), Drag = 0.6, Size = NS(0, 0, 0.2, 1.1, 1, 0), Rotation = NR(-20, 20), RotSpeed = NR(-90, 90), LightEmission = 0.7, Brightness = 4, ZOffset = 1 },
	AirRing = { Texture = T.RingThin, Lifetime = NR(0.25, 0.3), Size = NS(0, 0.5, 1, 6), Transparency = NS(0, 0.05, 1, 1), LightEmission = 0.55, Brightness = 3 },
	Shockwave = { Texture = T.Ring, Orientation = VPerp, Speed = NR(0.01), Lifetime = NR(0.4, 0.45), Size = NS(0, 0.5, 0.25, 6, 1, 10), Transparency = NS(0, 0, 0.5, 0.3, 1, 1), LightEmission = 0.55, Brightness = 3 },
	DustRing = { Texture = T.DustRing, Orientation = VPerp, Speed = NR(0.01), Lifetime = NR(0.8, 1.0), Size = NS(0, 1, 0.3, 9, 1, 13), Transparency = NS(0, 0.15, 0.5, 0.45, 1, 1), Rotation = NR(0, 360), RotSpeed = NR(-15, 15), LightInfluence = 1, Color = ColorSequence.new(Color3.fromRGB(190, 170, 140)) },
	Dust = { Texture = T.Dust, Lifetime = NR(0.7, 1.3), Speed = NR(4, 10), SpreadAngle = V2(80), Drag = 3, Acceleration = Vector3.new(0, 1.2, 0), Size = NS(0, 1.2, 1, 4.5), Transparency = NS(0, 0.35, 1, 1), Rotation = NR(0, 360), RotSpeed = NR(-40, 40), LightInfluence = 1, Color = ColorSequence.new(Color3.fromRGB(190, 170, 140)) },
	Smoke = { Texture = T.Smoke, Flip = 4, Lifetime = NR(1.4, 2.4), Speed = NR(2, 5), SpreadAngle = V2(50), Drag = 1.2, Acceleration = Vector3.new(0, 2.5, 0), Size = NS(0, 1.5, 1, 6), Transparency = NS(0, 1, 0.08, 0.25, 1, 1), Rotation = NR(0, 360), RotSpeed = NR(-25, 25), LightInfluence = 1, Color = ColorSequence.new(Color3.fromRGB(120, 118, 115)) },
	SmokeCloud = { Texture = T.Smoke, Flip = 4, Lifetime = NR(3.5, 5), Speed = NR(2, 6), SpreadAngle = V2(180), Drag = 1.4, Acceleration = Vector3.new(0, 0.7, 0), Size = NS(0, 4, 0.35, 8, 1, 11), Transparency = NS(0, 1, 0.1, 0.12, 0.75, 0.3, 1, 1), Rotation = NR(0, 360), RotSpeed = NR(-18, 18), LightInfluence = 1, Color = ColorSequence.new(Color3.fromRGB(205, 205, 200)) },
	Fireball = { Texture = T.Explosion, Flip = 4, Lifetime = NR(0.6, 0.9), Speed = NR(2, 7), SpreadAngle = V2(180), Drag = 3, Acceleration = Vector3.new(0, 4, 0), Size = NS(0, 2.5, 1, 6), Transparency = NS(0, 0, 0.8, 0.1, 1, 1), Rotation = NR(0, 360), RotSpeed = NR(-40, 40), LightEmission = 0.25, Brightness = 1.6, ZOffset = 0.3 },
	Fire = { Texture = T.Fire, Flip = 4, Lifetime = NR(0.45, 0.8), Speed = NR(2, 5), SpreadAngle = V2(15), Acceleration = Vector3.new(0, 7, 0), Size = NS(0, 1.6, 0.6, 2.2, 1, 1.2), Transparency = NS(0, 0.1, 0.8, 0.2, 1, 1), Rotation = NR(-12, 12), LightEmission = 0.7, Brightness = 1.6 },
	Flame = { Texture = T.Flame, Flip = 4, Lifetime = NR(0.45, 0.8), Speed = NR(2, 5), SpreadAngle = V2(15), Acceleration = Vector3.new(0, 7, 0), Size = NS(0, 1.6, 0.6, 2.2, 1, 1.2), Transparency = NS(0, 0.1, 0.8, 0.2, 1, 1), Rotation = NR(-12, 12), LightEmission = 1, Brightness = 1.8 },
	MuzzleStar = { Texture = T.Muzzle, Flip = 2, RandomFrame = true, Lifetime = NR(0.05, 0.07), Size = NS(0, 1.4, 1, 1.9), Transparency = NS(0, 0, 1, 0.6), Rotation = NR(0, 360), LightEmission = 1, Brightness = 4, ZOffset = 1.2 },
	MuzzleJet = { Texture = T.Spark, Orientation = VP, Lifetime = NR(0.04, 0.06), Speed = NR(25, 40), SpreadAngle = V2(4), Size = NS(0, 1.7, 1, 1.2), Transparency = NS(0, 0, 1, 0.7), LightEmission = 1, Brightness = 4 },
	MuzzleSmoke = { Texture = T.Smoke, Flip = 4, Lifetime = NR(0.6, 0.9), Speed = NR(2, 4), SpreadAngle = V2(15), Drag = 3, Acceleration = Vector3.new(0, 2, 0), Size = NS(0, 0.4, 1, 1.8), Transparency = NS(0, 0.6, 1, 1), Rotation = NR(0, 360), LightInfluence = 1, Color = ColorSequence.new(Color3.fromRGB(200, 200, 200)) },
	Debris = { Texture = T.Debris, Flip = 2, RandomFrame = true, Lifetime = NR(0.6, 1.1), Speed = NR(14, 30), SpreadAngle = V2(55), Drag = 0.6, Acceleration = Vector3.new(0, -70, 0), Size = NS(0, 0.55, 0.85, 0.5, 1, 0), Rotation = NR(0, 360), RotSpeed = NR(-400, 400), LightInfluence = 1, Color = ColorSequence.new(Color3.fromRGB(150, 140, 130)) },
	Shards = { Texture = T.Shards, Flip = 2, RandomFrame = true, Lifetime = NR(0.6, 1.0), Speed = NR(16, 34), SpreadAngle = V2(70), Drag = 0.8, Acceleration = Vector3.new(0, -55, 0), Size = NS(0, 0.8, 0.85, 0.7, 1, 0), Rotation = NR(0, 360), RotSpeed = NR(-500, 500), LightInfluence = 0.4, LightEmission = 0.35, Brightness = 1.8 },
	SplashCrown = { Texture = T.Splash, Flip = 2, RandomFrame = true, Orientation = WorldUp, Lifetime = NR(0.32, 0.42), Size = NS(0, 0.6, 0.4, 2.4, 1, 3), Transparency = NS(0, 0.05, 0.6, 0.25, 1, 1), LightInfluence = 0.7, Color = ColorSequence.new(Color3.fromRGB(200, 230, 255)) },
	Droplets = { Texture = T.Droplet, Orientation = VP, Lifetime = NR(0.45, 0.7), Speed = NR(10, 20), SpreadAngle = V2(35), Acceleration = Vector3.new(0, -60, 0), Size = NS(0, 0.35, 1, 0.2), Transparency = NS(0, 0.1, 1, 0.6), LightInfluence = 0.6, Color = ColorSequence.new(Color3.fromRGB(190, 225, 255)) },
	Ripple = { Texture = T.RingThin, Orientation = VPerp, Speed = NR(0.01), Lifetime = NR(0.6, 0.8), Size = NS(0, 0.5, 1, 5), Transparency = NS(0, 0.2, 1, 1), LightInfluence = 0.6, Color = ColorSequence.new(Color3.fromRGB(220, 240, 255)) },
	Bubbles = { Texture = T.Bubble, Lifetime = NR(0.8, 1.4), Speed = NR(2, 5), SpreadAngle = V2(60), Drag = 1.5, Acceleration = Vector3.new(0, 4, 0), Size = NS(0, 0.3, 1, 0.5), Transparency = NS(0, 0.1, 0.8, 0.3, 1, 1), LightInfluence = 0.5, LightEmission = 0.3 },
	Plus = { Texture = T.Plus, Lifetime = NR(0.9, 1.3), Speed = NR(3, 6), SpreadAngle = V2(35), Drag = 1.2, Size = NS(0, 0, 0.2, 1.2, 0.7, 1, 1, 0), Transparency = NS(0, 0, 0.7, 0.1, 1, 1), LightEmission = 0.5, Brightness = 2.5, ZOffset = 1 },
	Leaves = { Texture = T.Leaf, Flip = 2, RandomFrame = true, Lifetime = NR(1.2, 2.2), Speed = NR(4, 9), SpreadAngle = V2(70), Drag = 1.8, Acceleration = Vector3.new(0, -4, 0), Size = NS(0, 0.5, 1, 0.4), Transparency = NS(0, 0, 0.8, 0, 1, 1), Rotation = NR(0, 360), RotSpeed = NR(-220, 220), LightInfluence = 1 },
	Swirl = { Texture = T.Swirl, Lifetime = NR(0.55, 0.65), Size = NS(0, 5, 1, 0.3), Transparency = NS(0, 1, 0.2, 0.1, 1, 0.6), Rotation = NR(0, 360), RotSpeed = NR(500, 600), LightEmission = 1, Brightness = 2.5 },
	GroundSwirl = { Texture = T.Swirl, Orientation = VPerp, Speed = NR(0.01), Lifetime = NR(0.9, 1.0), Size = NS(0, 1, 0.4, 6, 1, 7), Transparency = NS(0, 0.1, 0.6, 0.35, 1, 1), Rotation = NR(0, 360), RotSpeed = NR(220, 260), LightEmission = 0.6, Brightness = 3 },
	Orb = { Texture = T.Orb, Lifetime = NR(0.25, 0.3), Size = NS(0, 1, 1, 3), Transparency = NS(0, 0, 1, 1), Rotation = NR(0, 360), RotSpeed = NR(-200, 200), LightEmission = 1, Brightness = 2.5 },
	Claw = { Texture = T.Claw, Lifetime = NR(0.22, 0.28), Size = NS(0, 1.8, 0.3, 2.6, 1, 2.8), Transparency = NS(0, 0, 0.6, 0.1, 1, 1), Rotation = NR(-25, 25), LightEmission = 1, Brightness = 2.5, ZOffset = 2 },
	Wisps = { Texture = T.Wisp, Lifetime = NR(0.7, 1.1), Speed = NR(2, 5), SpreadAngle = V2(180), Drag = 1, Size = NS(0, 1, 1, 3), Transparency = NS(0, 0.3, 1, 1), Rotation = NR(0, 360), RotSpeed = NR(-180, 180), LightEmission = 1, Brightness = 1.5 },
	ImplodeRing = { Texture = T.RingThin, Lifetime = NR(0.45, 0.5), Size = NS(0, 8, 1, 0.5), Transparency = NS(0, 1, 0.3, 0.1, 1, 0.4), LightEmission = 1, Brightness = 2.5 },
	-- continuous ones (used with Vfx.Loop)
	HeadGlow = { Texture = T.Glow, LockedToPart = true, Lifetime = NR(0.08, 0.12), Size = NS(0, 1.6, 1, 1.2), Transparency = NS(0, 0.1, 1, 0.8), LightEmission = 1, Brightness = 2.5, ZOffset = 0.5 },
	FlameLoop = { Texture = T.Fire, Flip = 4, Lifetime = NR(0.5, 0.9), Speed = NR(1, 3), SpreadAngle = V2(10), Acceleration = Vector3.new(0, 6, 0), Size = NS(0, 1.4, 0.5, 2, 1, 0.6), Transparency = NS(0, 0.15, 0.8, 0.3, 1, 1), Rotation = NR(-10, 10), LightEmission = 0.7, Brightness = 1.6 },
	TintFlameLoop = { Texture = T.Flame, Flip = 4, Lifetime = NR(0.5, 0.9), Speed = NR(1, 3), SpreadAngle = V2(10), Acceleration = Vector3.new(0, 6, 0), Size = NS(0, 1.4, 0.5, 2, 1, 0.6), Transparency = NS(0, 0.15, 0.8, 0.3, 1, 1), Rotation = NR(-10, 10), LightEmission = 1, Brightness = 1.8 },
	SmokeLoop = { Texture = T.Smoke, Flip = 4, Lifetime = NR(1.5, 2.5), Speed = NR(1.5, 3.5), SpreadAngle = V2(20), Drag = 0.8, Acceleration = Vector3.new(0, 2, 0), Size = NS(0, 1.2, 1, 5), Transparency = NS(0, 1, 0.1, 0.5, 1, 1), Rotation = NR(0, 360), RotSpeed = NR(-20, 20), LightInfluence = 1, Color = ColorSequence.new(Color3.fromRGB(70, 66, 64)) },
	SparkleLoop = { Texture = T.Star, Lifetime = NR(0.5, 0.9), Speed = NR(0.5, 2), SpreadAngle = V2(180), Size = NS(0, 0, 0.3, 0.6, 1, 0), Rotation = NR(-20, 20), LightEmission = 1, Brightness = 2.5 },
}
Vfx.Presets = PRESETS

local templates: { [string]: ParticleEmitter } = {}
local function template(name: string): ParticleEmitter
	local t = templates[name]
	if t then
		return t
	end
	local p = PRESETS[name]
	assert(p, "Vfx: no preset " .. tostring(name))
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Rate = 0
	e.Speed = NR(0)
	e.Lifetime = NR(1)
	e.LightInfluence = 0
	e.EmissionDirection = Enum.NormalId.Top
	for k, v in p do
		if k ~= "Flip" and k ~= "RandomFrame" then
			(e :: any)[k] = v
		end
	end
	if p.Flip == 4 then
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	elseif p.Flip == 2 then
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	end
	if p.RandomFrame then
		e.FlipbookMode = Enum.ParticleFlipbookMode.Loop
		e.FlipbookFramerate = NR(0)
		e.FlipbookStartRandom = true
	end
	templates[name] = e
	return e
end

export type EmitOpts = {
	Color: any?,
	Scale: number?, -- size and speed together
	Size: number?, -- size only
	Speed: number?, -- speed only
	Spread: any?,
	Lifetime: NumberRange?,
	Transparency: NumberSequence?,
	Props: { [string]: any }?,
}

local function configure(e: ParticleEmitter, o: EmitOpts?)
	if not o then
		return
	end
	if o.Color then
		e.Color = CS(o.Color)
	end
	local s = o.Scale
	if s and s ~= 1 then
		e.Size = scaleNS(e.Size, s)
		e.Speed = NR(e.Speed.Min * s, e.Speed.Max * s)
		e.Acceleration *= s
	end
	if o.Size and o.Size ~= 1 then
		e.Size = scaleNS(e.Size, o.Size)
	end
	if o.Speed and o.Speed ~= 1 then
		e.Speed = NR(e.Speed.Min * o.Speed, e.Speed.Max * o.Speed)
	end
	if o.Spread then
		e.SpreadAngle = if typeof(o.Spread) == "number" then V2(o.Spread) else o.Spread
	end
	if o.Lifetime then
		e.Lifetime = o.Lifetime
	end
	if o.Transparency then
		e.Transparency = o.Transparency
	end
	if o.Props then
		for k, v in o.Props do
			(e :: any)[k] = v
		end
	end
end

-- Emit `n` particles of a preset. `where` is a Vector3 (emits up), a CFrame (emits along its
-- UpVector, see Vfx.Axis) or an Attachment you already own. Returns the attachment.
function Vfx.Emit(name: string, where: any, n: number, o: EmitOpts?): Attachment?
	local pos = if typeof(where) == "Vector3" then where elseif typeof(where) == "CFrame" then where.Position else (where :: Attachment).WorldPosition
	local k = lod(pos)
	if k <= 0 then
		return nil
	end
	local owned = typeof(where) ~= "Instance"
	local a = if owned then attachAt(where) else where :: Attachment
	local e = template(name):Clone()
	configure(e, o)
	e.Parent = a
	e:Emit(count(n, k))
	-- our own attachment goes away with its particles; on a caller's attachment only the emitter does
	reap(if owned then a else e, e.Lifetime.Max + 0.3)
	return a
end

-- A continuous emitter (Enabled) on a part / attachment the caller owns. Returns the emitter;
-- disable or destroy it when done.
function Vfx.Loop(name: string, parent: Instance, rate: number, o: EmitOpts?): ParticleEmitter
	local e = template(name):Clone()
	configure(e, o)
	e.Rate = rate * quality
	e.Enabled = true
	e.Parent = parent
	return e
end

-- Stop a continuous emitter and remove it once its last particles are gone.
function Vfx.StopLoop(e: Instance?)
	if e and e:IsA("ParticleEmitter") and e.Parent then
		e.Enabled = false
		reap(e, e.Lifetime.Max + 0.2)
	end
end

-- lights ---------------------------------------------------------------------------------------------

-- v145 light budget: effect flashes used to stack (14 lights at up to Brightness 12 / Range 60 in a
-- fight = a white-out). Now a flash near a live one re-uses it (re-lit, never brighter than the cap),
-- at most MAX_LIGHTS live at once, and no single flash goes over MAX_BRIGHT / MAX_RANGE.
local MAX_LIGHTS = 8
local MAX_BRIGHT = 2.4
local MAX_RANGE = 40
local MERGE = 12 -- studs: flashes closer than this share one light
type FxLight = { Pos: Vector3, Light: PointLight, Att: Attachment, Peak: number, T0: number, D: number }
local liveLights: { FxLight } = {}
local lightLoop: RBXScriptConnection? = nil

local function stepLights()
	local now = os.clock()
	for i = #liveLights, 1, -1 do
		local L = liveLights[i]
		local k = (now - L.T0) / L.D
		if k >= 1 or not L.Att.Parent then
			L.Att:Destroy()
			table.remove(liveLights, i)
		else
			L.Light.Brightness = L.Peak * (1 - k) * (1 - k)
		end
	end
	if #liveLights == 0 and lightLoop then
		lightLoop:Disconnect()
		lightLoop = nil
	end
end

function Vfx.Light(pos: Vector3, color: Color3, brightness: number, range: number, seconds: number)
	if lod(pos) < 0.6 then
		return
	end
	brightness = math.min(brightness, MAX_BRIGHT)
	range = math.min(range, MAX_RANGE)
	seconds = math.max(seconds, 0.05)
	local now = os.clock()
	for _, L in liveLights do
		if (L.Pos - pos).Magnitude < MERGE then
			-- re-light the one already there instead of adding a second light on the same spot
			local k = math.clamp((now - L.T0) / L.D, 0, 1)
			local current = L.Peak * (1 - k) * (1 - k)
			L.Peak = math.min(MAX_BRIGHT, math.max(current, brightness))
			L.T0, L.D = now, math.max(seconds, L.D * (1 - k))
			L.Light.Range = math.max(L.Light.Range, range)
			L.Light.Color = L.Light.Color:Lerp(color, 0.5)
			L.Light.Brightness = L.Peak
			return
		end
	end
	if #liveLights >= MAX_LIGHTS then
		return
	end
	local a = attachAt(pos)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Brightness = brightness
	l.Range = range
	l.Shadows = false
	l.Parent = a
	table.insert(liveLights, { Pos = pos, Light = l, Att = a, Peak = brightness, T0 = now, D = seconds })
	if not lightLoop then
		lightLoop = RunService.Heartbeat:Connect(stepLights)
	end
end

-- beams ----------------------------------------------------------------------------------------------

export type BeamOpts = {
	Texture: string?,
	Color: any?,
	Width: number?,
	Width1: number?,
	Alpha: number?,
	Brightness: number?,
	LightEmission: number?,
	Life: number?, -- seconds to fade out (0 = keep)
	Shrink: number?, -- 0..1 how much it thins while fading
	Segments: number?,
	Curve0: number?,
	Curve1: number?,
	TextureSpeed: number?,
	TextureLength: number?,
	TextureMode: Enum.TextureMode?,
	FaceCamera: boolean?,
	ZOffset: number?,
}

function Vfx.Beam(from: any, to: any, o: BeamOpts?): (Beam, Attachment, Attachment)
	local opts: BeamOpts = o or {}
	local a0 = attachAt(from)
	local a1 = attachAt(to)
	local b = Instance.new("Beam")
	b.Texture = opts.Texture or T.Tracer
	b.TextureMode = opts.TextureMode or Enum.TextureMode.Stretch
	b.TextureLength = opts.TextureLength or 1
	b.TextureSpeed = opts.TextureSpeed or 0
	b.Color = CS(opts.Color or WHITE)
	b.LightEmission = opts.LightEmission or 1
	b.LightInfluence = 0
	b.Brightness = opts.Brightness or 2
	b.Width0 = opts.Width or 0.3
	b.Width1 = opts.Width1 or b.Width0
	b.FaceCamera = opts.FaceCamera ~= false
	b.Segments = opts.Segments or 1
	b.CurveSize0 = opts.Curve0 or 0
	b.CurveSize1 = opts.Curve1 or 0
	b.ZOffset = opts.ZOffset or 0
	local alpha = opts.Alpha or 0
	b.Transparency = NumberSequence.new(alpha)
	b.Attachment0 = a0
	b.Attachment1 = a1
	b.Parent = a0
	local life = opts.Life or 0.15
	if life > 0 then
		local w0, w1 = b.Width0, b.Width1
		local shrink = opts.Shrink or 0.6
		Vfx.Animate(life, function(k)
			b.Transparency = NumberSequence.new(alpha + (1 - alpha) * k * k)
			b.Width0 = w0 * (1 - shrink * k)
			b.Width1 = w1 * (1 - shrink * k)
		end, function()
			a0:Destroy()
			a1:Destroy()
		end)
	end
	return b, a0, a1
end

-- trails ---------------------------------------------------------------------------------------------

export type TrailOpts = { Color: any?, Width: number?, Life: number?, Alpha: number?, Brightness: number?, LightEmission: number?, Texture: string? }

function Vfx.Trail(part: BasePart, o: TrailOpts?): Trail
	local opts: TrailOpts = o or {}
	local w = opts.Width or 0.6
	local a0 = Instance.new("Attachment")
	a0.Name = "VfxTrail0"
	a0.Position = Vector3.new(0, w / 2, 0)
	a0.Parent = part
	local a1 = Instance.new("Attachment")
	a1.Name = "VfxTrail1"
	a1.Position = Vector3.new(0, -w / 2, 0)
	a1.Parent = part
	local t = Instance.new("Trail")
	t.Attachment0 = a0
	t.Attachment1 = a1
	t.Texture = opts.Texture or T.Trail
	t.TextureMode = Enum.TextureMode.Stretch
	t.LightEmission = opts.LightEmission or 1
	t.LightInfluence = 0
	t.Brightness = opts.Brightness or 1.6
	t.FaceCamera = true
	t.Lifetime = opts.Life or 0.25
	t.MinLength = 0.05
	t.Color = CS(opts.Color or WHITE)
	t.Transparency = NS(0, opts.Alpha or 0.1, 1, 1)
	t.WidthScale = NS(0, 1, 1, 0.15)
	t.Parent = part
	return t
end

-- ground ---------------------------------------------------------------------------------------------

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.IgnoreWater = false

-- The terrain / world surface under pos: (position, normal, material) or nil.
function Vfx.Ground(pos: Vector3, depth: number?): (Vector3?, Vector3?, Enum.Material?)
	local list: { Instance } = { workspace.Terrain }
	for _, name in { "World", "Landscape" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	groundParams.FilterDescendantsInstances = list
	local r = workspace:Raycast(pos + Vector3.new(0, 3, 0), Vector3.new(0, -((depth or 12) + 3), 0), groundParams)
	if r then
		return r.Position, r.Normal, r.Material
	end
	return nil, nil, nil
end

export type DecalOpts = {
	Texture: string,
	Size: number,
	Color: Color3?,
	Alpha: number?,
	Life: number?, -- total seconds
	FadeAt: number?, -- 0..1 of life when fading starts
	Glow: boolean?, -- ignores lighting (glowing cracks / magic circles)
	Brightness: number?,
	Grow: number?, -- seconds to grow from 40% to full size
	Spin: number?, -- degrees per second
}

-- A flat sprite lying on a surface (scorch marks, cracks, magic circles). Fades out by itself.
function Vfx.Decal(pos: Vector3, normal: Vector3?, o: DecalOpts): BasePart?
	if lod(pos) < 0.6 then
		return nil
	end
	local f = root()
	local n = normal or UP
	local base = CFrame.lookAt(pos + n * 0.06, pos + n * 0.06 + n, if math.abs(n.Y) > 0.98 then Vector3.new(1, 0, 0) else UP) * CFrame.Angles(-math.pi / 2, 0, 0)
	base *= CFrame.Angles(0, rng:NextNumber(0, TAU), 0)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.new(o.Size, 0.05, o.Size)
	p.CFrame = base
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Top
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = math.clamp(math.floor(256 / o.Size), 4, 50)
	sg.LightInfluence = if o.Glow then 0 else 1
	sg.Brightness = o.Brightness or 1
	sg.ClipsDescendants = true
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromScale(1, 1)
	img.Image = o.Texture
	img.ImageColor3 = o.Color or WHITE
	local alpha = o.Alpha or 0
	img.ImageTransparency = alpha
	img.Parent = sg
	sg.Parent = p
	p.Parent = f
	local life = o.Life or 6
	local fadeAt = o.FadeAt or 0.6
	local grow = o.Grow
	local spin = o.Spin
	local full = o.Size
	Vfx.Animate(life, function(k)
		local t = k * life
		if grow and t < grow then
			local g = 1 - (1 - t / grow) ^ 3
			local s = full * (0.4 + 0.6 * g)
			p.Size = Vector3.new(s, 0.05, s)
		elseif grow then
			p.Size = Vector3.new(full, 0.05, full)
		end
		if spin then
			p.CFrame = base * CFrame.Angles(0, math.rad(spin * t), 0)
		end
		if k > fadeAt then
			img.ImageTransparency = alpha + (1 - alpha) * ((k - fadeAt) / (1 - fadeAt))
		end
	end, function()
		p:Destroy()
	end)
	return p
end

-- ready-made effects ---------------------------------------------------------------------------------

local function near(pos: Vector3, dist: number): boolean
	local c = camPos()
	return c == nil or (c - pos).Magnitude <= dist
end
Vfx.Near = near

local function shake(pos: Vector3, amount: number, radius: number)
	local c = camPos()
	if not c then
		return
	end
	local d = (c - pos).Magnitude
	if d > radius then
		return
	end
	local ok, CameraShake = pcall(require, script.Parent.CameraShake)
	if ok and CameraShake and CameraShake.AddTrauma then
		CameraShake.AddTrauma(amount * (1 - d / radius))
	end
end
Vfx.Shake = shake

export type HitOpts = {
	Normal: Vector3?,
	Color: Color3?,
	Scale: number?,
	Kind: string?, -- "Rock" | "Water" | "Crystal" | "Fire" | "Energy"
	Surface: Color3?, -- debris colour for Rock
	Weak: boolean?,
	Kill: boolean?,
	Light: boolean?,
}

-- A shot landing. Sparks fly back toward the shooter (or along Normal).
function Vfx.Hit(pos: Vector3, o: HitOpts?)
	local opts: HitOpts = o or {}
	local k = lod(pos)
	if k <= 0 then
		return
	end
	local color = opts.Color or Color3.fromRGB(255, 170, 70)
	local s = opts.Scale or 1
	local c = camPos()
	-- far away hits grow a little so they still read on screen
	local dist = if c then (c - pos).Magnitude else 20
	local seen = math.clamp(dist / 22, 1, 2.6)
	local normal = opts.Normal
	if not normal then
		normal = if c then (c - pos).Unit else UP
	end
	local a = attachAt(axis(pos, normal))
	Vfx.Emit("Flash", a, 1, { Color = color:Lerp(WHITE, 0.5), Scale = 0.35 * s * seen, Lifetime = NR(0.05, 0.07) })
	s *= math.sqrt(seen)
	if opts.Kind == "Water" then
		Vfx.Emit("SplashCrown", a, 1, { Scale = 0.6 * s })
		Vfx.Emit("Droplets", a, 6 + 4 * s, { Scale = 0.6 * s, Spread = 60 })
		Vfx.Emit("Glow", a, 1, { Color = color, Scale = 0.5 * s })
		reap(a, 1)
		return
	end
	Vfx.Emit("Impact", a, 1, { Color = color:Lerp(WHITE, 0.45), Scale = s })
	Vfx.Emit("Glow", a, 1, { Color = color, Scale = s })
	Vfx.Emit("Sparks", a, 6 + 5 * s, { Color = Vfx.Hot(color), Scale = 0.55 + 0.45 * s, Spread = 65 })
	if opts.Kind == "Rock" then
		Vfx.Emit("Debris", a, 3 + 2 * s, { Color = opts.Surface or Color3.fromRGB(140, 130, 120), Scale = 0.45 * s, Spread = 50 })
		Vfx.Emit("Dust", a, 2, { Color = (opts.Surface or Color3.fromRGB(170, 155, 135)):Lerp(WHITE, 0.2), Scale = 0.45 * s, Spread = 40 })
	elseif opts.Kind == "Crystal" then
		Vfx.Emit("Shards", a, 4 + 2 * s, { Color = color, Scale = 0.5 * s })
		Vfx.Emit("Glints", a, 3, { Color = color:Lerp(WHITE, 0.4), Scale = 0.7 * s })
	elseif opts.Kind == "Fire" then
		Vfx.Emit("Embers", a, 5, { Scale = 0.6 * s, Color = Vfx.Hot(Color3.fromRGB(255, 140, 40)) })
	end
	if opts.Weak then
		Vfx.Emit("Glints", a, 4, { Color = Color3.fromRGB(255, 225, 110), Scale = 0.9 * s })
	end
	if opts.Kill then
		Vfx.Emit("AirRing", a, 1, { Color = color, Scale = 0.9 * s })
		Vfx.Emit("Glints", a, 5, { Color = color:Lerp(WHITE, 0.3), Scale = s })
	end
	reap(a, 1.3)
	if opts.Light ~= false then
		Vfx.Light(pos, color, 1.6 * s, 7 * s, 0.12)
	end
end

export type MuzzleOpts = { Color: Color3?, Scale: number?, NoSmoke: boolean?, NoLight: boolean? }

-- A muzzle flash at a barrel CFrame (LookVector = shot direction).
function Vfx.Muzzle(cf: CFrame, o: MuzzleOpts?)
	local opts: MuzzleOpts = o or {}
	local pos = cf.Position
	local k = lod(pos)
	if k <= 0 then
		return
	end
	local color = opts.Color or Color3.fromRGB(255, 190, 90)
	local s = opts.Scale or 1
	local a = attachAt(axis(pos, cf.LookVector))
	Vfx.Emit("MuzzleStar", a, 1, { Color = Vfx.Hot(color, 0.7), Scale = s })
	Vfx.Emit("MuzzleJet", a, 2, { Color = Vfx.Hot(color, 0.5), Scale = s })
	Vfx.Emit("Glow", a, 1, { Color = color, Scale = 0.45 * s, Lifetime = NR(0.07, 0.09) })
	if not opts.NoSmoke then
		Vfx.Emit("MuzzleSmoke", a, 1, { Scale = s })
	end
	reap(a, 1.2)
	if not opts.NoLight then
		Vfx.Light(pos, color, 3, 10 * s, 0.07)
	end
end

export type TracerOpts = { Color: Color3?, Width: number?, Life: number?, Bullet: boolean? }

-- A hitscan shot: a hot core line, a soft glow around it and a bright bullet streak racing along.
function Vfx.Tracer(from: Vector3, to: Vector3, o: TracerOpts?)
	local opts: TracerOpts = o or {}
	local mid = (from + to) / 2
	if lod(mid) <= 0 and lod(from) <= 0 then
		return
	end
	local color = opts.Color or Color3.fromRGB(255, 200, 120)
	local w = opts.Width or 0.12
	local life = opts.Life or 0.1
	Vfx.Beam(from, to, { Texture = T.Tracer, Color = color:Lerp(WHITE, 0.55), Width = w, Brightness = 3, Life = life, Shrink = 0.7 })
	Vfx.Beam(from, to, { Texture = T.Tracer, Color = color, Width = w * 5, Alpha = 0.55, Brightness = 1.5, Life = life * 1.5, Shrink = 0.3 })
	local dist = (to - from).Magnitude
	if opts.Bullet ~= false and dist > 14 then
		local dir = (to - from) / dist
		local streak = math.min(9, dist * 0.35)
		local b, a0, a1 = Vfx.Beam(from, from + dir * streak, { Texture = T.Tracer, Color = color:Lerp(WHITE, 0.35), Width = w * 2.2, Brightness = 4, Life = 0 })
		local travel = math.clamp(dist / 1100, 0.04, 0.16)
		Vfx.Animate(travel, function(k)
			local head = from + dir * (streak + (dist - streak) * k)
			a1.WorldPosition = head
			a0.WorldPosition = head - dir * streak
		end, function()
			a0:Destroy()
			a1:Destroy()
		end)
		local _ = b
	end
end

export type ExplosionOpts = {
	Radius: number?,
	Color: Color3?, -- nil = real fire; otherwise a tinted magic / toxic / shadow blast
	Smoke: boolean?,
	Scorch: boolean?,
	Debris: boolean?,
	Shake: number?,
	Light: boolean?,
}

function Vfx.Explosion(pos: Vector3, o: ExplosionOpts?)
	local opts: ExplosionOpts = o or {}
	local k = lod(pos)
	if k <= 0 then
		return
	end
	local r = opts.Radius or 10
	local s = r / 10
	local tint = opts.Color
	local hot = tint or Color3.fromRGB(255, 150, 50)
	local a = attachAt(axis(pos, UP))
	Vfx.Emit("Flash", a, 1, { Color = hot:Lerp(WHITE, 0.5), Scale = 2.2 * s })
	Vfx.Emit("Glow", a, 1, { Color = hot, Scale = 2.4 * s, Lifetime = NR(0.3, 0.35) })
	Vfx.Emit("Impact", a, 1, { Color = hot:Lerp(WHITE, 0.4), Scale = 2 * s })
	if tint then
		Vfx.Emit("Flame", a, 8, { Color = Vfx.Hot(tint, 0.5), Scale = 2 * s, Speed = 3, Spread = 180, Props = { Acceleration = Vector3.new(0, 6 * s, 0) } })
		Vfx.Emit("Orb", a, 2, { Color = tint, Scale = 2.6 * s })
	else
		Vfx.Emit("Fireball", a, 4, { Scale = 2.3 * s, Speed = 0.3 })
		Vfx.Emit("Fireball", a, 10, { Scale = 1.9 * s, Speed = 1.6 })
	end
	Vfx.Emit("Sparks", a, 26, { Color = Vfx.Hot(hot), Scale = 1.3 * s, Spread = 180, Props = { Lifetime = NR(0.3, 0.75) } })
	Vfx.Emit("Embers", a, 10, { Color = Vfx.Hot(hot), Scale = 1.2 * s, Spread = 90 })
	Vfx.Emit("AirRing", a, 1, { Color = hot:Lerp(WHITE, 0.3), Scale = 2.2 * s })
	local gpos, gnormal, gmat = Vfx.Ground(pos, r * 0.8)
	if gpos then
		local ga = attachAt(axis(gpos + (gnormal :: Vector3) * 0.2, gnormal))
		Vfx.Emit("Shockwave", ga, 1, { Color = hot:Lerp(WHITE, 0.25), Scale = 1.6 * s })
		Vfx.Emit("DustRing", ga, 1, { Scale = 1.1 * s })
		if opts.Debris ~= false then
			Vfx.Emit("Debris", ga, 10, { Scale = 1.1 * s, Spread = 60 })
		end
		reap(ga, 1.5)
		if opts.Scorch ~= false and gmat ~= Enum.Material.Water then
			Vfx.Decal(gpos, gnormal, { Texture = T.Scorch, Size = r * 1.5, Life = 9, FadeAt = 0.55 })
			if not tint then
				Vfx.Decal(gpos, gnormal, { Texture = T.Crack, Size = r * 1.1, Color = Color3.fromRGB(255, 130, 40), Glow = true, Brightness = 2.5, Life = 2.2, FadeAt = 0.2 })
			end
		end
	end
	if opts.Smoke ~= false then
		task.delay(0.15, function()
			Vfx.Emit("Smoke", a, 11, {
				Scale = 1.9 * s,
				Spread = 75,
				Color = if tint then tint:Lerp(Color3.new(0.2, 0.2, 0.2), 0.7) else Color3.fromRGB(92, 86, 80),
				Lifetime = NR(1.8, 3),
			})
		end)
	end
	reap(a, 3)
	if opts.Light ~= false then
		Vfx.Light(pos, hot, 6, r * 3, 0.45)
	end
	if opts.Shake ~= 0 then
		shake(pos, opts.Shake or (0.25 * math.clamp(s, 0.5, 2)), r * 8)
	end
end

-- Smoke grenade style cloud that lingers for `duration` seconds.
-- The cloud is several billowing puffs spread over the whole radius (one point source just made a
-- ball), each rolling and slowly rising.
function Vfx.Smoke(pos: Vector3, radius: number?, duration: number?, color: Color3?)
	local r = radius or 10
	local d = duration or 8
	local k = lod(pos)
	local a = attachAt(axis(pos, UP))
	if k <= 0 then
		reap(a, d)
		return a
	end
	local each = r / 10
	local center = Vfx.Loop("SmokeCloud", a, 3.5, { Scale = each * 1.1, Color = color })
	center:Emit(count(5, k))
	local loops = { center }
	local puffs = math.clamp(math.floor(r / 3), 2, 7)
	for i = 1, puffs do
		local ang = i / puffs * TAU + rng:NextNumber(-0.4, 0.4)
		local rr = r * rng:NextNumber(0.4, 0.75)
		local gp = Vfx.Ground(pos + Vector3.new(math.cos(ang) * rr, 2, math.sin(ang) * rr), 8)
		local pa = attachAt(axis((gp or pos + Vector3.new(math.cos(ang) * rr, 0, math.sin(ang) * rr)) + Vector3.new(0, 1.2, 0), UP))
		local e = Vfx.Loop("SmokeCloud", pa, 12 / puffs, { Scale = each * 0.9, Color = color })
		e:Emit(count(3, k))
		table.insert(loops, e)
		reap(pa, d + 5.5)
	end
	task.delay(d, function()
		for _, e in loops do
			Vfx.StopLoop(e)
		end
	end)
	reap(a, d + 5.5)
	return a
end

-- Burning ground patch (lava spit, fire bomb, boss patches) for `duration` seconds.
function Vfx.FireArea(pos: Vector3, radius: number, duration: number, color: Color3?)
	if lod(pos) <= 0 then
		return
	end
	local tinted = color ~= nil and (color.R < 0.8 or color.G > 0.6)
	local spots = math.clamp(math.floor(radius * radius / 3.2), 4, 14)
	local attachments = {}
	for i = 1, spots do
		local ang = i / spots * TAU * 2.4 + rng:NextNumber(-0.3, 0.3)
		local rr = if i == 1 then 0 else radius * math.sqrt(rng:NextNumber(0.05, 0.75))
		local p = pos + Vector3.new(math.cos(ang) * rr, 0, math.sin(ang) * rr)
		local gp = Vfx.Ground(p + Vector3.new(0, 2, 0), 8)
		local a = attachAt(axis((gp or p) + Vector3.new(0, 0.2, 0), UP))
		-- taller in the middle, lower licking flames toward the edge
		local size = math.clamp(radius / 2.6, 1, 2.6) * (1.15 - 0.5 * rr / radius)
		local flameName = if tinted then "TintFlameLoop" else "FlameLoop"
		local flameColor = if tinted then Vfx.Hot(color :: Color3, 0.5) else nil
		Vfx.Loop(flameName, a, 9, { Color = flameColor, Spread = 16, Props = { Size = Vfx.FlameSize(size), Squash = Vfx.FlameSquash } })
		-- wide, low licks rolling over the ground under the tall tongues, so the patch reads as one
		-- burning area instead of separate candle flames
		Vfx.Loop(flameName, a, 7, {
			Color = flameColor,
			Spread = 65,
			Props = { Lifetime = NR(0.35, 0.6), Speed = NR(0.5, 1.6), Acceleration = Vector3.new(0, 2.5, 0), Size = NS(0, size * 1.6, 1, size * 0.5) },
		})
		if i % 2 == 1 then
			Vfx.Loop("Embers", a, 3, { Color = Vfx.Hot(color or Color3.fromRGB(255, 140, 40)), Size = 0.8 })
		end
		if i % 3 == 0 then
			Vfx.Loop("SmokeLoop", a, 1.5, { Size = 0.8 })
		end
		table.insert(attachments, a)
	end
	local gpos, gnormal = Vfx.Ground(pos, 6)
	if gpos then
		Vfx.Decal(gpos, gnormal, { Texture = T.Scorch, Size = radius * 2.1, Life = duration + 3, FadeAt = 0.75 })
		Vfx.Decal(gpos, gnormal, { Texture = T.Glow, Size = radius * 2.4, Color = color or Color3.fromRGB(255, 110, 30), Glow = true, Brightness = 1.6, Alpha = 0.25, Life = duration, FadeAt = 0.8 })
		Vfx.Decal(gpos, gnormal, { Texture = T.Crack, Size = radius * 1.8, Color = color or Color3.fromRGB(255, 140, 40), Glow = true, Brightness = 2, Alpha = 0.15, Life = duration, FadeAt = 0.8 })
	end
	local la = attachAt(pos + Vector3.new(0, 2, 0))
	local light = Instance.new("PointLight")
	light.Color = color or Color3.fromRGB(255, 130, 40)
	light.Range = math.min(radius * 2.5, 32)
	light.Brightness = 1.3 -- v145 light budget (was 2)
	light.Shadows = false
	light.Parent = la
	Vfx.Animate(duration, function(k)
		light.Brightness = (1.1 + math.noise(k * duration * 6, 0.5) * 0.4) * (1 - math.max(0, k - 0.85) / 0.15)
	end)
	task.delay(duration, function()
		for _, a in attachments do
			for _, e in a:GetChildren() do
				Vfx.StopLoop(e)
			end
			reap(a, 1.2)
		end
		la:Destroy()
	end)
end

export type HealOpts = { Color: Color3?, Scale: number? }

-- Healing: green plus signs float up, sparkles and a ring at the feet.
function Vfx.Heal(pos: Vector3, o: HealOpts?)
	local opts: HealOpts = o or {}
	if lod(pos) <= 0 then
		return
	end
	local color = opts.Color or Color3.fromRGB(90, 255, 140)
	local s = opts.Scale or 1
	local a = attachAt(axis(pos, UP))
	Vfx.Emit("Plus", a, 7, { Color = Vfx.Hot(color, 0.35), Scale = s })
	Vfx.Emit("RisingGlints", a, 8, { Color = color:Lerp(WHITE, 0.4), Scale = 0.8 * s, Spread = 60 })
	Vfx.Emit("SoftGlow", a, 1, { Color = color, Scale = 0.9 * s })
	local feet = pos - Vector3.new(0, 2.6 * s, 0)
	local fa = attachAt(axis(feet, UP))
	Vfx.Emit("Shockwave", fa, 1, { Color = color, Scale = 0.65 * s })
	Vfx.Emit("GroundSwirl", fa, 1, { Color = color, Scale = 0.6 * s })
	reap(a, 1.6)
	reap(fa, 1.2)
	Vfx.Light(pos, color, 2, 12, 0.6)
end

export type LevelOpts = { Color: Color3?, Height: number?, Scale: number?, Shake: number? }

-- Level up / trophy / big reward: a column of light, rings, rising sparkles.
function Vfx.LevelUp(feet: Vector3, o: LevelOpts?)
	local opts: LevelOpts = o or {}
	if lod(feet) <= 0 then
		return
	end
	local color = opts.Color or Color3.fromRGB(255, 205, 70)
	local s = opts.Scale or 1
	local h = opts.Height or 16 * s
	local b, a0, a1 = Vfx.Beam(feet, feet + Vector3.new(0, h, 0), { Texture = T.Pillar, Color = color:Lerp(WHITE, 0.15), Width = 0.1, Brightness = 5, LightEmission = 0.75, Life = 0, Segments = 1 })
	local w = 7 * s
	Vfx.Animate(1.3, function(k)
		local grow = math.min(1, k / 0.12)
		local fade = if k > 0.35 then (k - 0.35) / 0.65 else 0
		b.Width0 = w * grow * (1 - 0.5 * fade)
		b.Width1 = w * 0.6 * grow * (1 - 0.5 * fade)
		b.Transparency = NumberSequence.new(fade * fade)
	end, function()
		a0:Destroy()
		a1:Destroy()
	end)
	local fa = attachAt(axis(feet + Vector3.new(0, 0.3, 0), UP))
	Vfx.Emit("Shockwave", fa, 1, { Color = color, Scale = 1.1 * s })
	Vfx.Emit("GroundSwirl", fa, 1, { Color = color, Scale = 1 * s })
	Vfx.Emit("RisingGlints", fa, 18, { Color = color:Lerp(WHITE, 0.4), Scale = 1.1 * s, Spread = 30 })
	Vfx.Emit("Flash", fa, 1, { Color = color:Lerp(WHITE, 0.5), Scale = 1.4 * s })
	task.delay(0.18, function()
		Vfx.Emit("Shockwave", fa, 1, { Color = color:Lerp(WHITE, 0.4), Scale = 0.7 * s })
		local ca = attachAt(axis(feet + Vector3.new(0, 3 * s, 0), UP))
		Vfx.Emit("Glints", ca, 10, { Color = color:Lerp(WHITE, 0.5), Scale = 1.2 * s })
		reap(ca, 1)
	end)
	reap(fa, 2)
	Vfx.Light(feet + Vector3.new(0, 3, 0), color, 4, 22, 1.1)
	if opts.Shake then
		shake(feet, opts.Shake, 60)
	end
end

export type CaptureOpts = { Size: number?, Color: Color3? }

-- A dino caught: a swirl pulls in, then a pop of stars.
function Vfx.Capture(pos: Vector3, o: CaptureOpts?)
	local opts: CaptureOpts = o or {}
	if lod(pos) <= 0 then
		return
	end
	local color = opts.Color or Color3.fromRGB(90, 230, 255)
	local s = math.clamp((opts.Size or 6) / 6, 0.6, 3)
	local a = attachAt(axis(pos, UP))
	Vfx.Emit("Swirl", a, 1, { Color = color, Scale = 1.3 * s })
	Vfx.Emit("ImplodeRing", a, 1, { Color = color:Lerp(WHITE, 0.3), Scale = 1.2 * s })
	Vfx.Emit("SoftGlow", a, 1, { Color = color, Scale = 1.3 * s })
	task.delay(0.48, function()
		Vfx.Emit("Flash", a, 1, { Color = color:Lerp(WHITE, 0.6), Scale = 1.1 * s })
		Vfx.Emit("Glints", a, 14, { Color = color:Lerp(WHITE, 0.4), Scale = 1.2 * s })
		Vfx.Emit("AirRing", a, 1, { Color = color, Scale = 1.4 * s })
		Vfx.Emit("Sparks", a, 12, { Color = Vfx.Hot(color), Scale = 0.8 * s, Spread = 180 })
		Vfx.Light(pos, color, 4, 16 * s, 0.4)
	end)
	reap(a, 2)
end

export type ShatterOpts = { Color: Color3?, Scale: number?, Rock: Color3?, Crystal: boolean? }

-- Ore vein / amber / crystal bursting apart.
function Vfx.Shatter(pos: Vector3, o: ShatterOpts?)
	local opts: ShatterOpts = o or {}
	if lod(pos) <= 0 then
		return
	end
	local color = opts.Color or Color3.fromRGB(255, 180, 60)
	local s = opts.Scale or 1
	local a = attachAt(axis(pos, UP))
	Vfx.Emit("Flash", a, 1, { Color = color:Lerp(WHITE, 0.5), Scale = 1.2 * s })
	Vfx.Emit("Impact", a, 1, { Color = color:Lerp(WHITE, 0.3), Scale = 1.6 * s })
	Vfx.Emit("Shards", a, 16, { Color = color, Scale = s, Spread = 80 })
	if opts.Rock then
		Vfx.Emit("Debris", a, 8, { Color = opts.Rock, Scale = 0.9 * s, Spread = 70 })
	end
	Vfx.Emit("Glints", a, 10, { Color = color:Lerp(WHITE, 0.45), Scale = 1.1 * s })
	Vfx.Emit("Dust", a, 4, { Color = (opts.Rock or color):Lerp(WHITE, 0.3), Scale = 0.8 * s, Spread = 70 })
	Vfx.Emit("AirRing", a, 1, { Color = color, Scale = 1.2 * s })
	reap(a, 1.6)
	Vfx.Light(pos, color, 4, 16 * s, 0.35)
end

-- A pick / hammer strike chipping rock or amber.
function Vfx.Chip(pos: Vector3, normal: Vector3?, color: Color3?, rock: Color3?, scale: number?)
	if lod(pos) <= 0 then
		return
	end
	local s = scale or 1
	local c = color or Color3.fromRGB(255, 200, 120)
	local n = normal
	if not n then
		local cp = camPos()
		n = if cp then (cp - pos).Unit else UP
	end
	local a = attachAt(axis(pos, n))
	Vfx.Emit("Impact", a, 1, { Color = c:Lerp(WHITE, 0.5), Scale = 0.6 * s })
	Vfx.Emit("Sparks", a, 6, { Color = Vfx.Hot(c), Scale = 0.6 * s, Spread = 60 })
	Vfx.Emit("Debris", a, 4, { Color = rock or Color3.fromRGB(130, 120, 110), Scale = 0.5 * s, Spread = 55 })
	Vfx.Emit("Dust", a, 2, { Color = (rock or Color3.fromRGB(150, 140, 130)):Lerp(WHITE, 0.3), Scale = 0.45 * s, Spread = 45 })
	Vfx.Emit("Glints", a, 2, { Color = c:Lerp(WHITE, 0.5), Scale = 0.6 * s })
	reap(a, 1.3)
end

-- Water splash (feet, shots, things landing in water).
function Vfx.Splash(pos: Vector3, scale: number?, color: Color3?)
	if lod(pos) <= 0 then
		return
	end
	local s = scale or 1
	local a = attachAt(axis(pos, UP))
	local c = color or Color3.fromRGB(200, 230, 255)
	Vfx.Emit("SplashCrown", a, 1, { Scale = s, Color = c })
	Vfx.Emit("Droplets", a, 6 + 3 * s, { Scale = math.min(s, 2.5), Color = c })
	Vfx.Emit("Ripple", a, 1, { Scale = s, Color = c:Lerp(WHITE, 0.3) })
	reap(a, 1.2)
end

-- Kicked-up dust (feet, landings, things dragged).
function Vfx.Dust(pos: Vector3, color: Color3?, scale: number?, n: number?)
	if lod(pos) <= 0 then
		return
	end
	local a = attachAt(axis(pos, UP))
	Vfx.Emit("Dust", a, n or 2, { Color = color, Scale = scale or 1 })
	reap(a, 1.5)
end

export type StompOpts = { Radius: number?, Fire: boolean?, Color: Color3?, Shake: number? }

-- A heavy landing / stomp / ground slam.
function Vfx.Stomp(pos: Vector3, o: StompOpts?)
	local opts: StompOpts = o or {}
	if lod(pos) <= 0 then
		return
	end
	local r = opts.Radius or 12
	local s = r / 12
	local gpos, gnormal, gmat = Vfx.Ground(pos, 8)
	local at = gpos or pos
	local n = gnormal or UP
	local a = attachAt(axis(at + n * 0.25, n))
	local dustColor = opts.Color or Color3.fromRGB(185, 165, 135)
	Vfx.Emit("DustRing", a, 1, { Scale = 1.15 * s, Color = dustColor })
	Vfx.Emit("Shockwave", a, 1, { Color = if opts.Fire then Color3.fromRGB(255, 140, 50) else Color3.fromRGB(255, 240, 220), Scale = 1.2 * s, Props = { Transparency = NS(0, 0.4, 0.5, 0.6, 1, 1) } })
	Vfx.Emit("Debris", a, 12, { Scale = 0.9 * s, Spread = 55 })
	Vfx.Emit("Dust", a, 8, { Color = dustColor, Scale = 1.3 * s, Spread = 85 })
	if gpos and gmat ~= Enum.Material.Water then
		Vfx.Decal(gpos, gnormal, { Texture = T.Crack, Size = r * 1.3, Color = Color3.fromRGB(40, 32, 26), Alpha = 0.15, Life = 5, FadeAt = 0.5, Grow = 0.12 })
		if opts.Fire then
			Vfx.Decal(gpos, gnormal, { Texture = T.Crack, Size = r * 1.3, Color = Color3.fromRGB(255, 120, 30), Glow = true, Brightness = 3, Life = 2.5, FadeAt = 0.3, Grow = 0.12 })
		end
	elseif gmat == Enum.Material.Water then
		Vfx.Splash(at, 2.5 * s)
	end
	if opts.Fire then
		Vfx.Emit("Fire", a, 10, { Scale = 1.4 * s, Spread = 70, Speed = 3 })
		Vfx.Emit("Embers", a, 14, { Scale = 1.2 * s, Spread = 80, Color = Vfx.Hot(Color3.fromRGB(255, 140, 40)) })
		Vfx.Light(at + Vector3.new(0, 3, 0), Color3.fromRGB(255, 130, 40), 5, r * 2.5, 0.6)
	end
	reap(a, 2)
	shake(at, opts.Shake or 0.3 * math.clamp(s, 0.5, 1.6), r * 6)
end

export type JetOpts = { Scale: number?, Duration: number?, Color: Color3?, Direction: Vector3? }

-- A roaring column of fire (vent eruptions, fire geysers, magma bursts): rolling fireballs shot up
-- in waves that taper off, with licking flames at the base. `Color` tints it (green gas, blue fire).
function Vfx.FireJet(pos: Vector3, o: JetOpts?): Attachment?
	local opts: JetOpts = o or {}
	if lod(pos) <= 0 then
		return nil
	end
	local s = opts.Scale or 1
	local dur = opts.Duration or 0.75
	local tint = opts.Color
	local a = attachAt(axis(pos, opts.Direction or UP))
	Vfx.Emit("Flash", a, 1, { Color = (tint or Color3.fromRGB(255, 200, 120)):Lerp(WHITE, 0.3), Scale = 2.2 * s })
	local waves = math.max(3, math.floor(dur / 0.07))
	for i = 0, waves do
		task.delay(i * 0.07, function()
			if not a.Parent then
				return
			end
			local k = 1 - i / (waves * 1.3)
			if tint then
				Vfx.Emit("Flame", a, 3, { Color = Vfx.Hot(tint, 0.5), Scale = (1.3 * k + 0.4) * s, Spread = 7, Props = { Speed = NR((26 * k + 8) * s, (40 * k + 10) * s), Drag = 2.2, Acceleration = Vector3.new(0, 6 * s, 0), Lifetime = NR(0.6, 0.85), Size = NS(0, 2.5, 1, 5) } })
			else
				Vfx.Emit("Fireball", a, 3, { Scale = (1.15 * k + 0.35) * s, Spread = 7, Props = { Speed = NR((26 * k + 8) * s, (40 * k + 10) * s), Drag = 2.2, Acceleration = Vector3.new(0, 6 * s, 0), Lifetime = NR(0.6, 0.85) } })
				Vfx.Emit("Fire", a, 2, { Scale = 1.6 * s, Spread = 12, Props = { Speed = NR(10 * s, 22 * s) } })
			end
		end)
	end
	reap(a, dur + 2)
	return a
end

export type BurstOpts = { Color: Color3?, Radius: number?, Glints: boolean?, Ring: boolean?, Ground: boolean? }

-- Generic magic / energy burst.
function Vfx.Burst(pos: Vector3, o: BurstOpts?)
	local opts: BurstOpts = o or {}
	if lod(pos) <= 0 then
		return
	end
	local color = opts.Color or Color3.fromRGB(140, 220, 255)
	local s = (opts.Radius or 8) / 8
	local a = attachAt(axis(pos, UP))
	Vfx.Emit("Flash", a, 1, { Color = color:Lerp(WHITE, 0.5), Scale = 1.3 * s })
	Vfx.Emit("Orb", a, 1, { Color = color, Scale = 1.8 * s })
	Vfx.Emit("Sparks", a, 16, { Color = Vfx.Hot(color), Scale = 0.9 * s, Spread = 180 })
	if opts.Ring ~= false then
		Vfx.Emit("AirRing", a, 1, { Color = color, Scale = 1.6 * s })
	end
	if opts.Glints ~= false then
		Vfx.Emit("Glints", a, 8, { Color = color:Lerp(WHITE, 0.4), Scale = 1.1 * s })
	end
	if opts.Ground then
		local gp, gn = Vfx.Ground(pos, 10)
		if gp then
			local ga = attachAt(axis(gp + (gn :: Vector3) * 0.2, gn))
			Vfx.Emit("Shockwave", ga, 1, { Color = color, Scale = 1.4 * s })
			reap(ga, 1)
		end
	end
	reap(a, 1.2)
	Vfx.Light(pos, color, 3.5, 14 * s, 0.3)
end

-- A flat ring of light expanding over the ground / along a normal.
function Vfx.Shockwave(pos: Vector3, normal: Vector3?, radius: number, color: Color3?, life: number?)
	if lod(pos) <= 0 then
		return
	end
	local a = attachAt(axis(pos, normal or UP))
	Vfx.Emit("Shockwave", a, 1, { Color = color or WHITE, Scale = radius / 10, Lifetime = if life then NR(life) else nil })
	reap(a, (life or 0.5) + 0.3)
end

-- Electric arc from -> to: crackling textured beams that flicker and fade.
function Vfx.Lightning(from: Vector3, to: Vector3, color: Color3?, width: number?, life: number?)
	if lod(from) <= 0 and lod(to) <= 0 then
		return
	end
	local c = color or Color3.fromRGB(150, 210, 255)
	local w = width or 0.9
	local dur = life or 0.28
	local dist = (to - from).Magnitude
	local segs = math.clamp(math.floor(dist / 10), 1, 6)
	local dir = (to - from).Unit
	local side = dir:Cross(if math.abs(dir.Y) > 0.9 then Vector3.new(1, 0, 0) else UP).Unit
	local up2 = side:Cross(dir).Unit
	local pts = { from }
	for i = 1, segs - 1 do
		local p = from + (to - from) * (i / segs)
		local jitter = dist / segs * 0.25
		table.insert(pts, p + side * rng:NextNumber(-jitter, jitter) + up2 * rng:NextNumber(-jitter, jitter))
	end
	table.insert(pts, to)
	local beams = {}
	for i = 1, #pts - 1 do
		local tex = if rng:NextNumber() < 0.5 then T.Lightning1 else T.Lightning2
		local core = Vfx.Beam(pts[i], pts[i + 1], { Texture = tex, Color = c:Lerp(WHITE, 0.5), Width = w, Brightness = 4, Life = dur, Shrink = 0.2 })
		local glow = Vfx.Beam(pts[i], pts[i + 1], { Texture = T.Tracer, Color = c, Width = w * 3, Alpha = 0.6, Brightness = 1.5, Life = dur * 1.2, Shrink = 0.4 })
		table.insert(beams, core)
		local _ = glow
	end
	-- flicker: swap the bolt shape a few times while it fades
	local flips = 0
	Vfx.Animate(dur, function(k)
		local want = math.floor(k * 5)
		if want > flips then
			flips = want
			for _, b in beams do
				if b.Parent then
					b.Texture = if b.Texture == T.Lightning1 then T.Lightning2 else T.Lightning1
					b.TextureLength = 1
				end
			end
		end
	end)
	local ea = attachAt(axis(to, (from - to)))
	Vfx.Emit("Sparks", ea, 6, { Color = Vfx.Hot(c), Scale = 0.6, Spread = 80 })
	Vfx.Emit("Glow", ea, 1, { Color = c, Scale = 0.6 })
	reap(ea, 1)
end

export type ProjectileOpts = {
	Color: Color3?,
	Size: number?,
	Time: number?,
	Arc: number?, -- studs of lift at the middle of the flight
	Trail: boolean?,
	Fire: boolean?,
	Smoke: boolean?,
	OnArrive: ((Vector3) -> ())?,
}

-- A glowing ball flying from -> to (spit, fire spit, energy orbs).
function Vfx.Projectile(from: Vector3, to: Vector3, o: ProjectileOpts?)
	local opts: ProjectileOpts = o or {}
	local color = opts.Color or Color3.fromRGB(160, 255, 120)
	local size = opts.Size or 1
	local dist = (to - from).Magnitude
	local t = opts.Time or math.clamp(dist / 90, 0.15, 1.2)
	local arc = opts.Arc or 0
	local f = root()
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.one * 0.2
	p.CFrame = CFrame.new(from)
	p.Parent = f
	local a = Instance.new("Attachment")
	a.Parent = p
	Vfx.Loop("HeadGlow", a, 50, { Color = Vfx.Hot(color, 0.5), Size = size })
	if opts.Fire then
		Vfx.Loop("FlameLoop", a, 30, { Size = size * 0.8, Props = { LockedToPart = false, Speed = NR(0.5, 1.5), Lifetime = NR(0.25, 0.4) } })
	end
	if opts.Smoke then
		Vfx.Loop("SmokeLoop", a, 12, { Size = size * 0.5, Props = { Lifetime = NR(0.6, 1) } })
	end
	if opts.Trail ~= false then
		Vfx.Trail(p, { Color = Vfx.Hot(color, 0.4), Width = size * 0.9, Life = 0.22 })
	end
	Vfx.Animate(t, function(k)
		local pos = from:Lerp(to, k) + Vector3.new(0, arc * 4 * k * (1 - k), 0)
		p.CFrame = CFrame.new(pos)
	end, function()
		for _, e in a:GetChildren() do
			Vfx.StopLoop(e)
		end
		reap(p, 1)
		if opts.OnArrive then
			task.spawn(opts.OnArrive, to)
		end
	end)
	return p
end

-- A few twinkles (rewards, pickups, discovered things).
function Vfx.Sparkle(pos: Vector3, color: Color3?, scale: number?, n: number?)
	if lod(pos) <= 0 then
		return
	end
	local a = attachAt(axis(pos, UP))
	Vfx.Emit("Glints", a, n or 6, { Color = (color or Color3.fromRGB(255, 230, 140)):Lerp(WHITE, 0.3), Scale = scale or 1 })
	reap(a, 1)
end

-- Claw marks flashing over a target that got slashed / bitten.
function Vfx.ClawSwipe(pos: Vector3, color: Color3?, scale: number?)
	if lod(pos) <= 0 then
		return
	end
	local a = attachAt(axis(pos, UP))
	local c = color or Color3.fromRGB(255, 90, 70)
	Vfx.Emit("Claw", a, 1, { Color = Vfx.Hot(c, 0.5), Scale = scale or 1 })
	Vfx.Emit("Sparks", a, 5, { Color = Vfx.Hot(c), Scale = 0.6 * (scale or 1), Spread = 120 })
	reap(a, 0.8)
end

-- A melee swing arc: a curved slash ribbon from `cf` (LookVector = swing forward) of `radius`.
function Vfx.Slash(cf: CFrame, radius: number?, color: Color3?, flip: boolean?)
	local pos = cf.Position
	if lod(pos) <= 0 then
		return
	end
	local r = radius or 5
	local c = color or Color3.fromRGB(230, 240, 255)
	local sideSign = if flip then -1 else 1
	local start = (cf * CFrame.new(-r * 0.95 * sideSign, r * 0.35, -r * 0.2)).Position
	local finish = (cf * CFrame.new(r * 0.95 * sideSign, -r * 0.25, -r * 0.2)).Position
	local b, a0, a1 = Vfx.Beam(start, finish, { Texture = T.Slash, Color = Vfx.Hot(c, 0.4), Width = r * 0.5, Width1 = r * 0.22, Brightness = 2.5, Life = 0, Segments = 18 })
	-- the Bezier handles run along each attachment's X axis: point both forward so the ribbon bows
	-- out in front of the swing
	a0.WorldCFrame = CFrame.fromMatrix(start, cf.LookVector, cf.UpVector)
	a1.WorldCFrame = CFrame.fromMatrix(finish, cf.LookVector, cf.UpVector)
	b.CurveSize0 = r * 1.25
	b.CurveSize1 = -r * 1.25
	b.Transparency = NumberSequence.new(1)
	local w0 = r * 0.5
	Vfx.Animate(0.26, function(k)
		-- sweep in over the first 40%, then fade and thin out
		local front = math.clamp(k / 0.4, 0.02, 1)
		local fade = if k > 0.4 then (k - 0.4) / 0.6 else 0
		local base = fade * fade
		if front < 0.97 then
			b.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, base),
				NumberSequenceKeypoint.new(front, base),
				NumberSequenceKeypoint.new(math.min(front + 0.03, 0.999), 1),
				NumberSequenceKeypoint.new(1, 1),
			})
		else
			b.Transparency = NumberSequence.new(base)
		end
		b.Width0 = w0 * (1 - 0.4 * fade)
	end, function()
		a0:Destroy()
		a1:Destroy()
	end)
end

return Vfx
