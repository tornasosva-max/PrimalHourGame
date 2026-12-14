-- VfxEmitters: persistent, Rate-driven particle emitters built on PRIMAL HOUR's own VFX sprites
-- (shared/Config/VfxTextures). Server-safe: nothing here calls :Emit(), everything is property
-- driven (Enabled + Rate), so it replicates. Replaces Roblox's stock Fire / Smoke / Sparkles
-- objects and the default "sparkles_main" / "smoke_main" textures with the game's own look.
--
--   local list = VfxEmitters.Fire(part, 2)            -- flame + glow + embers (+ smoke)
--   VfxEmitters.Smoke(part, 3, Color3.new(...), 0.4)  -- a plume
--   VfxEmitters.Fade(list, 1.5)                        -- stop emitting, destroy when particles die
--
-- `parent` may be a BasePart or an Attachment. With a BasePart, the emitters sit on a world-up
-- attachment at `opts.Offset` (local), unless `opts.Volume` is set: then they emit from the whole
-- part (good for wide areas like vents, wrecks and fire patches).

local T = require(script.Parent.Parent.Config.VfxTextures)

local VfxEmitters = {}

local function NR(a: number, b: number?): NumberRange
	return NumberRange.new(a, b or a)
end

local function NS(...: number): NumberSequence
	local args = { ... }
	if #args == 1 then
		return NumberSequence.new(args[1])
	end
	local kps = {}
	for i = 1, #args, 2 do
		table.insert(kps, NumberSequenceKeypoint.new(args[i], args[i + 1]))
	end
	return NumberSequence.new(kps)
end

local function CS(c: any): ColorSequence
	if typeof(c) == "ColorSequence" then
		return c
	end
	return ColorSequence.new(c)
end

-- White-hot core fading into `c`.
local function hot(c: Color3, w: number?): ColorSequence
	local white = c:Lerp(Color3.new(1, 1, 1), w or 0.6)
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, white),
		ColorSequenceKeypoint.new(0.35, c),
		ColorSequenceKeypoint.new(1, c:Lerp(Color3.new(0, 0, 0), 0.35)),
	})
end
VfxEmitters.Hot = hot

local function scaleNS(ns: NumberSequence, k: number): NumberSequence
	local kps = {}
	for _, kp in ns.Keypoints do
		table.insert(kps, NumberSequenceKeypoint.new(kp.Time, kp.Value * k, kp.Envelope * k))
	end
	return NumberSequence.new(kps)
end

export type Opts = {
	Offset: Vector3?, -- local offset of the emitter attachment on a BasePart
	Volume: boolean?, -- emit from the whole part instead of a point
	Rate: number?, -- multiplier on the default rate
	Name: string?,
}

local function host(parent: Instance, opts: Opts?): Instance
	if parent:IsA("Attachment") then
		return parent
	end
	if opts and opts.Volume then
		return parent
	end
	local name = (opts and opts.Name) or "VfxHost"
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("Attachment") then
		return existing
	end
	local a = Instance.new("Attachment")
	a.Name = name
	a.Position = (opts and opts.Offset) or Vector3.zero
	a.Parent = parent
	-- Emit straight up in the world even if the part is tilted (parent first: WorldCFrame is
	-- read as a local offset otherwise).
	if parent:IsA("BasePart") then
		a.WorldCFrame = CFrame.new(a.WorldPosition)
	end
	return a
end

local function emitter(props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.LightInfluence = 0
	e.EmissionDirection = Enum.NormalId.Top
	for k, v in props do
		if k ~= "Flip" and k ~= "RandomFrame" then
			(e :: any)[k] = v
		end
	end
	if props.Flip == 4 then
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	elseif props.Flip == 2 then
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	end
	if props.RandomFrame then
		e.FlipbookMode = Enum.ParticleFlipbookMode.Loop
		e.FlipbookFramerate = NR(0)
		e.FlipbookStartRandom = true
	end
	return e
end

local function rate(base: number, opts: Opts?): number
	return base * ((opts and opts.Rate) or 1)
end

-- Fire: animated flame sprites, a hot glow at the base, rising embers and (optionally) smoke.
-- `size` ~ flame height in studs / 2. Returns the list of emitters.
function VfxEmitters.Fire(parent: Instance, size: number, color: Color3?, opts: (Opts & { NoSmoke: boolean?, NoEmbers: boolean?, Tint: boolean? })?): { ParticleEmitter }
	local s = size
	local c = color or Color3.fromRGB(255, 130, 40)
	local h = host(parent, opts)
	local list = {}
	local volume = opts and opts.Volume
	local tint = opts and opts.Tint -- coloured (non-orange) fire uses the greyscale flame sheet
	local flame = emitter({
		Name = "VfxFlame",
		Texture = if tint then T.Flame else T.Fire,
		Flip = 4,
		Color = if tint then hot(c, 0.45) else ColorSequence.new(Color3.new(1, 1, 1)),
		Rate = rate(if volume then 28 else 18, opts),
		Lifetime = NR(0.55, 1),
		Speed = NR(0.9 * s, 2.2 * s),
		SpreadAngle = Vector2.new(12, 12),
		Acceleration = Vector3.new(0, 3.4 * s, 0),
		Size = NS(0, 1.05 * s, 0.4, 1.45 * s, 1, 0.45 * s),
		Transparency = NS(0, 0.3, 0.12, 0.05, 0.75, 0.25, 1, 1),
		Rotation = NR(-15, 15),
		RotSpeed = NR(-20, 20),
		LightEmission = if tint then 1 else 0.75,
		Brightness = if tint then 1.3 else 1.2, -- v145 (was 2 / 1.7: fires read as white blobs at night)
		ZOffset = 0.2,
	})
	flame.Parent = h
	table.insert(list, flame)
	-- a low, wide flickering base so it reads as a bed of flames, not one candle tongue
	local base = emitter({
		Name = "VfxFlameBase",
		Texture = if tint then T.Flame else T.Fire,
		Flip = 4,
		Color = if tint then hot(c, 0.3) else ColorSequence.new(Color3.new(1, 0.92, 0.85)),
		Rate = rate(if volume then 16 else 10, opts),
		Lifetime = NR(0.35, 0.55),
		Speed = NR(0.3 * s, 0.9 * s),
		SpreadAngle = Vector2.new(55, 55),
		Acceleration = Vector3.new(0, 2 * s, 0),
		Size = NS(0, 1.2 * s, 1, 0.5 * s),
		Transparency = NS(0, 0.2, 0.7, 0.35, 1, 1),
		Rotation = NR(-30, 30),
		LightEmission = if tint then 1 else 0.75,
		Brightness = if tint then 1.2 else 1.1,
		ZOffset = 0.1,
	})
	base.Parent = h
	table.insert(list, base)
	local glow = emitter({
		Name = "VfxFireGlow",
		Texture = T.Glow,
		Color = ColorSequence.new(c),
		Rate = rate(6, opts),
		Lifetime = NR(0.35, 0.5),
		Speed = NR(0),
		LockedToPart = true,
		Size = NS(0, 1.3 * s, 1, 1.6 * s),
		Transparency = NS(0, 0.75, 0.5, 0.6, 1, 1),
		LightEmission = 1,
		Brightness = 1,
		ZOffset = -0.3,
	})
	glow.Parent = h
	table.insert(list, glow)
	if not (opts and opts.NoEmbers) then
		local embers = emitter({
			Name = "VfxEmbers",
			Texture = T.Glow,
			Color = hot(c, 0.5),
			Rate = rate(5 + 3 * s, opts),
			Lifetime = NR(1, 2),
			Speed = NR(1.5 * s, 3.5 * s),
			SpreadAngle = Vector2.new(35, 35),
			Acceleration = Vector3.new(0, 1.5 * s, 0),
			Drag = 0.6,
			Size = NS(0, math.clamp(0.12 * s, 0.1, 0.4), 0.7, math.clamp(0.1 * s, 0.08, 0.35), 1, 0),
			Transparency = NS(0, 0, 0.7, 0.2, 1, 1),
			LightEmission = 1,
			Brightness = 2,
			ZOffset = 0.5,
		})
		embers.Parent = h
		table.insert(list, embers)
	end
	if not (opts and opts.NoSmoke) then
		table.insert(list, VfxEmitters.Smoke(h, 0.8 * s, Color3.fromRGB(58, 54, 52), 0.55, { Rate = 0.6 * ((opts and opts.Rate) or 1), Lift = 1.6 * s }))
	end
	return list
end

-- Smoke plume. `size` ~ puff size in studs at birth; `opacity` 0..1 (default 0.5).
function VfxEmitters.Smoke(parent: Instance, size: number, color: Color3?, opacity: number?, opts: (Opts & { Lift: number?, Wide: boolean? })?): ParticleEmitter
	local s = size
	local a = 1 - math.clamp(opacity or 0.5, 0.05, 1)
	local h = host(parent, opts)
	local wide = opts and opts.Wide
	local e = emitter({
		Name = "VfxSmoke",
		Texture = T.Smoke,
		Flip = 4,
		Color = ColorSequence.new(color or Color3.fromRGB(110, 106, 102)),
		Rate = rate(if wide then 7 else 4, opts),
		Lifetime = NR(2.6, 4.2),
		Speed = NR(0.6 * s, 1.6 * s),
		SpreadAngle = if wide then Vector2.new(70, 70) else Vector2.new(14, 14),
		Acceleration = Vector3.new(0.4, (opts and opts.Lift) or 1.2 * s, 0),
		Drag = 0.5,
		Size = NS(0, 1 * s, 0.4, 2.4 * s, 1, 4 * s),
		Transparency = NS(0, 1, 0.12, a, 0.7, a + (1 - a) * 0.45, 1, 1),
		Rotation = NR(0, 360),
		RotSpeed = NR(-18, 18),
		LightInfluence = 0.85,
		ZOffset = -0.5,
	})
	e.Parent = h
	return e
end

-- Rising glowing embers / motes.
function VfxEmitters.Embers(parent: Instance, size: number, color: Color3?, opts: Opts?): ParticleEmitter
	local s = size
	local h = host(parent, opts)
	local e = emitter({
		Name = "VfxEmbers",
		Texture = T.Glow,
		Color = hot(color or Color3.fromRGB(255, 140, 50), 0.5),
		Rate = rate(6, opts),
		Lifetime = NR(1.2, 2.4),
		Speed = NR(1 * s, 2.5 * s),
		SpreadAngle = Vector2.new(40, 40),
		Acceleration = Vector3.new(0, 0.8 * s, 0),
		Drag = 0.5,
		Size = NS(0, 0.18 * s, 0.7, 0.14 * s, 1, 0),
		Transparency = NS(0, 0, 0.7, 0.25, 1, 1),
		LightEmission = 1,
		Brightness = 2,
	})
	e.Parent = h
	return e
end

-- Twinkling four-point stars (crystals, loot, cargo, rewards).
function VfxEmitters.Sparkle(parent: Instance, size: number, color: Color3?, opts: Opts?): ParticleEmitter
	local s = size
	local h = host(parent, opts)
	local e = emitter({
		Name = "VfxSparkle",
		Texture = T.Star,
		Color = hot(color or Color3.fromRGB(255, 230, 150), 0.5),
		Rate = rate(3, opts),
		Lifetime = NR(0.6, 1.1),
		Speed = NR(0.2 * s, 0.8 * s),
		SpreadAngle = Vector2.new(180, 180),
		Size = NS(0, 0, 0.35, 0.7 * s, 1, 0),
		Rotation = NR(-25, 25),
		RotSpeed = NR(-60, 60),
		LightEmission = 0.75,
		Brightness = 2.2,
		ZOffset = 0.5,
	})
	e.Parent = h
	return e
end

-- Electric / grinding spark spits (sparse, fast, gravity).
function VfxEmitters.Sparks(parent: Instance, size: number, color: Color3?, opts: Opts?): ParticleEmitter
	local s = size
	local h = host(parent, opts)
	local e = emitter({
		Name = "VfxSparks",
		Texture = T.Spark,
		Color = hot(color or Color3.fromRGB(255, 190, 90), 0.6),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Rate = rate(4, opts),
		Lifetime = NR(0.25, 0.55),
		Speed = NR(6 * s, 14 * s),
		SpreadAngle = Vector2.new(70, 70),
		Acceleration = Vector3.new(0, -30 * s, 0),
		Drag = 1,
		Size = NS(0, 0.22 * s, 1, 0),
		Squash = NS(0, 2.2, 1, 1.2),
		LightEmission = 1,
		Brightness = 2.2,
	})
	e.Parent = h
	return e
end

-- Slow drifting dust / pollen / spores motes (soft glow, lit by the scene).
function VfxEmitters.Motes(parent: Instance, size: number, color: Color3?, opts: (Opts & { Glow: boolean? })?): ParticleEmitter
	local s = size
	local glow = opts and opts.Glow
	local e = emitter({
		Name = "VfxMotes",
		Texture = T.Glow,
		Color = ColorSequence.new(color or Color3.fromRGB(230, 220, 190)),
		Rate = rate(4, opts),
		Lifetime = NR(4, 7),
		Speed = NR(0.2, 0.8),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, 0.15, 0),
		Size = NS(0, 0, 0.2, 0.25 * s, 0.8, 0.2 * s, 1, 0),
		Transparency = NS(0, 1, 0.2, if glow then 0.15 else 0.4, 0.8, if glow then 0.3 else 0.55, 1, 1),
		LightEmission = if glow then 1 else 0.3,
		Brightness = if glow then 1.8 else 1,
		LightInfluence = if glow then 0 else 0.6,
		RotSpeed = NR(-30, 30),
	})
	e.Parent = parent -- motes fill the whole part (or sit on the given attachment)
	return e
end

-- A steady soft glow locked to its parent (lamps, beacons, cores).
function VfxEmitters.Glow(parent: Instance, size: number, color: Color3?, opts: Opts?): ParticleEmitter
	local s = size
	local h = host(parent, opts)
	local e = emitter({
		Name = "VfxGlow",
		Texture = T.Glow,
		Color = ColorSequence.new(color or Color3.fromRGB(255, 200, 120)),
		Rate = rate(8, opts),
		Lifetime = NR(0.3, 0.45),
		Speed = NR(0),
		LockedToPart = true,
		Size = NS(0, s, 1, s * 1.15),
		Transparency = NS(0, 0.6, 0.5, 0.5, 1, 1),
		LightEmission = 1,
		Brightness = 1.2, -- v145 (was 2: lamp halos on top of a Neon lamp and its light)
		ZOffset = 0.3,
	})
	e.Parent = h
	return e
end

-- Turn a whole list on or off.
function VfxEmitters.SetEnabled(list: { ParticleEmitter } | ParticleEmitter, on: boolean)
	if typeof(list) == "Instance" then
		list.Enabled = on
		return
	end
	for _, e in list :: { ParticleEmitter } do
		if e.Parent then
			e.Enabled = on
		end
	end
end

-- Stop emitting now, destroy once the last particles have faded (default: their max lifetime).
function VfxEmitters.Fade(list: { ParticleEmitter } | ParticleEmitter, seconds: number?)
	local items: { ParticleEmitter } = if typeof(list) == "Instance" then { list :: ParticleEmitter } else list :: any
	local longest = 0
	for _, e in items do
		if e.Parent then
			e.Enabled = false
			longest = math.max(longest, e.Lifetime.Max)
		end
	end
	task.delay(seconds or longest, function()
		for _, e in items do
			local p = e.Parent
			e:Destroy()
			if p and p:IsA("Attachment") and p.Name == "VfxHost" and #p:GetChildren() == 0 then
				p:Destroy()
			end
		end
	end)
end

-- Rescale every size keypoint of a list (e.g. a fire that grows).
function VfxEmitters.Scale(list: { ParticleEmitter }, k: number)
	for _, e in list do
		e.Size = scaleNS(e.Size, k)
	end
end

VfxEmitters.NR = NR
VfxEmitters.NS = NS
VfxEmitters.CS = CS

return VfxEmitters
