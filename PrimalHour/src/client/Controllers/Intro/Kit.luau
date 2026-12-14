-- Intro/Kit (v144): helpers shared by the intro cutscene (IntroCutscene and the Intro/* modules).
-- * the scene clock: Kit.T = seconds since the cutscene began (runs slower in slow motion) and a
--   tiny scheduler: Kit.At(t, fn) runs fn when the clock reaches t (the director lists its beats)
-- * easing / keyframes, quick anchored set pieces. No lights anywhere: glow comes from Neon parts
--   and LightInfluence-0 guis / particles only (mobile rule).
-- * sounds on the cutscene's own SoundGroups, camera shake, ground rays, pooled particle bursts.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local VfxTextures = require(ReplicatedStorage.Shared.Config.VfxTextures)

local Kit = {}

Kit.T = 0
Kit.Speed = 1
Kit.Skipped = false
Kit.SKIP = "PH_INTRO_SKIP"
Kit.Folder = nil :: Instance?
Kit.MusicGroup = nil :: SoundGroup?
Kit.SfxGroup = nil :: SoundGroup?
Kit.ShakeAmp = 0
Kit.Rumble = 0
Kit.Handheld = 0.18 -- degrees of gentle camera sway on every shot
Kit.Sounds = {} :: { [string]: Sound }
Kit.Playing = {} :: { Sound }
Kit.Attachments = {} :: { Attachment }

-- Scheduler -------------------------------------------------------------------------------------------

local events: { { T: number, Fn: () -> (), Done: boolean? } } = {}

function Kit.ResetClock()
	Kit.T = 0
	Kit.Speed = 1
	Kit.Skipped = false
	Kit.ShakeAmp = 0
	Kit.Rumble = 0
	table.clear(events)
end

-- run fn when the scene clock reaches t (fn must not yield: spawn a thread if it needs to wait)
function Kit.At(t: number, fn: () -> ())
	table.insert(events, { T = t, Fn = fn })
end

function Kit.RunDue()
	for _, e in events do
		if not e.Done and Kit.T >= e.T then
			e.Done = true
			local ok, err = pcall(e.Fn)
			if not ok then
				warn("[PRIMAL HOUR] intro beat at", e.T, "failed:", err)
			end
		end
	end
end

function Kit.WaitUntil(t: number)
	while true do
		if Kit.Skipped then
			error(Kit.SKIP, 0)
		end
		if Kit.T >= t then
			return
		end
		task.wait()
	end
end

-- Easing ----------------------------------------------------------------------------------------------

function Kit.Range(t: number, t0: number, t1: number): number
	if t1 <= t0 then
		return if t >= t1 then 1 else 0
	end
	return math.clamp((t - t0) / (t1 - t0), 0, 1)
end

function Kit.Smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

function Kit.Out(x: number): number
	x = math.clamp(x, 0, 1)
	return 1 - (1 - x) * (1 - x) * (1 - x)
end

function Kit.In(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * x
end

function Kit.Lerp(a: number, b: number, k: number): number
	return a + (b - a) * k
end

-- piecewise keyframes, smoothed between keys: Kit.Keys(t, { t0, t1, ... }, { v0, v1, ... })
function Kit.Keys(t: number, times: { number }, values: { any }): any
	if t <= times[1] then
		return values[1]
	end
	for i = 2, #times do
		if t <= times[i] then
			local k = Kit.Smooth((t - times[i - 1]) / (times[i] - times[i - 1]))
			local a, b = values[i - 1], values[i]
			if type(a) == "number" then
				return a + (b - a) * k
			end
			return a:Lerp(b, k)
		end
	end
	return values[#values]
end

function Kit.LerpAngle(a: number, b: number, k: number): number
	local d = (b - a + math.pi) % (math.pi * 2) - math.pi
	return a + d * k
end

function Kit.YawToward(from: Vector3, to: Vector3): number
	local d = to - from
	return math.atan2(-d.X, -d.Z)
end

-- Paths: follow a polyline at a steady speed, starting at scene time t0
export type Path = { Points: { Vector3 }, Cum: { number }, Length: number, Speed: number, T0: number }

function Kit.Path(points: { Vector3 }, speed: number, t0: number): Path
	local cum = { 0 }
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		cum[i] = cum[i - 1] + Vector3.new(b.X - a.X, 0, b.Z - a.Z).Magnitude
	end
	return { Points = points, Cum = cum, Length = cum[#cum], Speed = speed, T0 = t0 }
end

-- position, flat direction of travel, finished?
function Kit.PathAt(path: Path, t: number): (Vector3, Vector3, boolean)
	local pts = path.Points
	if #pts == 1 or path.Length <= 0 then
		return pts[#pts], Vector3.new(0, 0, -1), true
	end
	local d = math.clamp((t - path.T0) * path.Speed, 0, path.Length)
	for i = 2, #pts do
		if d <= path.Cum[i] or i == #pts then
			local seg = path.Cum[i] - path.Cum[i - 1]
			local k = if seg > 0 then (d - path.Cum[i - 1]) / seg else 1
			local a, b = pts[i - 1], pts[i]
			local dir = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
			dir = if dir.Magnitude > 1e-3 then dir.Unit else Vector3.new(0, 0, -1)
			return a:Lerp(b, k), dir, d >= path.Length
		end
	end
	return pts[#pts], Vector3.new(0, 0, -1), true
end

-- Set pieces -----------------------------------------------------------------------------------------

function Kit.Part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props.Shape then
		p.Shape = props.Shape
	end
	for k, v in props do
		if k ~= "Parent" and k ~= "Studs" and k ~= "Shape" then
			(p :: any)[k] = v
		end
	end
	if props.Studs then
		p.TopSurface = Enum.SurfaceType.Studs
		if props.Material == nil then
			p.Material = Enum.Material.Plastic
		end
	end
	p.Parent = props.Parent or Kit.Folder
	return p
end

-- an axis-aligned box between two corners given in the space of frame F
function Kit.Box(F: CFrame, a: Vector3, b: Vector3, props: { [string]: any }): Part
	local lo, hi = a:Min(b), a:Max(b)
	props.Size = hi - lo
	props.CFrame = F * CFrame.new((lo + hi) / 2)
	return Kit.Part(props)
end

-- a box from one point to another (cables, struts): thickness w x h
function Kit.Beam(a: Vector3, b: Vector3, w: number, h: number, props: { [string]: any }): Part
	local len = (b - a).Magnitude
	props.Size = Vector3.new(w, h, math.max(len, 0.05))
	props.CFrame = CFrame.lookAt((a + b) / 2, b)
	return Kit.Part(props)
end

function Kit.Weld(part0: BasePart, part1: BasePart): Weld
	local w = Instance.new("Weld")
	w.Part0 = part0
	w.Part1 = part1
	w.C0 = part0.CFrame:ToObjectSpace(part1.CFrame)
	w.Parent = part1
	return w
end

function Kit.Text(parent: Instance, props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.TextScaled = true
	l.Font = Enum.Font.GothamBold
	l.TextColor3 = Color3.new(1, 1, 1)
	l.Size = UDim2.fromScale(1, 1)
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

-- a SurfaceGui on one face of a part (no lighting: screens and signs glow on their own)
function Kit.Screen(part: BasePart, face: Enum.NormalId, pps: number?): SurfaceGui
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.LightInfluence = 0
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = pps or 30
	sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	sg.Parent = part
	return sg
end

-- Sounds -----------------------------------------------------------------------------------------------

local function soundId(id: any): string
	local s = tostring(id)
	return if string.find(s, "^rbxasset") then s else "rbxassetid://" .. s
end

-- registers the cutscene's sounds up front so they can load during the opening black screen
function Kit.LoadSounds(list: { [string]: any })
	for name, def in list do
		if type(def) == "table" and def.Id then
			local s = Instance.new("Sound")
			s.Name = "PH_Intro_" .. name
			s.SoundId = soundId(def.Id)
			s.Volume = def.Volume or 0.8
			s.PlaybackSpeed = def.Pitch or 1
			local group = if def.Music then Kit.MusicGroup else Kit.SfxGroup
			s.SoundGroup = group
			s.Parent = group
			Kit.Sounds[name] = s
		end
	end
end

function Kit.Preload(timeout: number)
	local list = {}
	for _, s in Kit.Sounds do
		table.insert(list, s)
	end
	local done = false
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(list)
		end)
		done = true
	end)
	local t0 = os.clock()
	while not done and os.clock() - t0 < timeout do
		task.wait(0.1)
	end
end

-- plays a registered sound (a fresh copy, so a cue can overlap itself). Vol / Pitch multiply the
-- configured values; MaxSeconds cuts it short with a quick fade.
function Kit.Play(name: string, opts: { [string]: any }?): Sound?
	local base = Kit.Sounds[name]
	if not base or Kit.Skipped then
		return nil
	end
	local o = opts or {}
	local s = base:Clone()
	s.Volume = base.Volume * (o.Vol or 1)
	s.PlaybackSpeed = base.PlaybackSpeed * (o.Pitch or 1)
	s.Looped = o.Loop == true
	s.TimePosition = o.Start or 0
	s.Parent = base.Parent
	local target = s.Volume
	if o.FadeIn then
		s.Volume = 0
		TweenService:Create(s, TweenInfo.new(o.FadeIn), { Volume = target }):Play()
	end
	s:Play()
	table.insert(Kit.Playing, s)
	if not s.Looped then
		if o.MaxSeconds then
			task.delay(o.MaxSeconds, function()
				Kit.Stop(s, 0.2)
			end)
		end
		s.Ended:Once(function()
			if s.Parent then
				s:Destroy()
			end
		end)
	end
	return s
end

function Kit.Stop(s: Sound?, fade: number?)
	if not s or not s.Parent then
		return
	end
	if fade and fade > 0 then
		local tw = TweenService:Create(s, TweenInfo.new(fade), { Volume = 0 })
		tw:Play()
		tw.Completed:Once(function()
			if s.Parent then
				s:Destroy()
			end
		end)
	else
		s:Destroy()
	end
end

function Kit.StopAll(fade: number?)
	for _, s in Kit.Playing do
		Kit.Stop(s, fade)
	end
	table.clear(Kit.Playing)
end

-- Camera shake ---------------------------------------------------------------------------------------

function Kit.Shake(amount: number)
	Kit.ShakeAmp = math.max(Kit.ShakeAmp, amount)
end

function Kit.ShakeCF(dt: number): CFrame
	Kit.ShakeAmp *= math.exp(-dt * 3.2)
	local a = Kit.ShakeAmp + Kit.Rumble
	local c = os.clock()
	local hand = Kit.Handheld
	local rx = math.noise(c * 0.6, 1.7) * 2 * hand + math.noise(c * 17, 0.3) * 2 * a
	local ry = math.noise(c * 0.5, 4.2) * 2 * hand + math.noise(c * 17, 5.7) * 2 * a
	local rz = math.noise(c * 0.4, 8.8) * 1.2 * hand + math.noise(c * 13, 9.1) * 1.3 * a
	return CFrame.Angles(math.rad(rx), math.rad(ry), math.rad(rz))
end

-- Ground ------------------------------------------------------------------------------------------------

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local groundCache: { [string]: number } = {}

-- world height of the walkable ground under (x, z), cast down from `from` (skips see-through parts)
function Kit.GroundAt(x: number, z: number, fallback: number, from: number?): number
	local key = string.format("%d,%d,%d", math.floor(x * 2), math.floor(z * 2), math.floor(from or 0))
	local cached = groundCache[key]
	if cached then
		return cached
	end
	local ignore: { Instance } = {}
	if Kit.Folder then
		table.insert(ignore, Kit.Folder)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	local top = from or 60
	local y = fallback
	for _ = 1, 5 do
		rayParams.FilterDescendantsInstances = ignore
		local hit = workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -(top - fallback) - 30, 0), rayParams)
		if not hit then
			break
		end
		local part = hit.Instance
		if part:IsA("BasePart") and (part.Transparency > 0.9 or not part.CanCollide) and part ~= workspace.Terrain then
			table.insert(ignore, part)
		else
			y = hit.Position.Y
			break
		end
	end
	groundCache[key] = y
	return y
end

function Kit.ClearGround()
	table.clear(groundCache)
end

-- Particle bursts (one pooled emitter per kind, moved to where it's needed) -------------------------

local bursts: { [string]: { Att: Attachment, E: ParticleEmitter } } = {}

local function seq(a: number, b: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) })
end

local BURSTS: { [string]: (ParticleEmitter) -> () } = {
	Sparks = function(e)
		e.Texture = VfxTextures.Spark
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Color = ColorSequence.new(Color3.fromRGB(255, 240, 190), Color3.fromRGB(255, 140, 40))
		e.LightEmission = 1
		e.Brightness = 2
		e.Size = seq(0.32, 0)
		e.Speed = NumberRange.new(10, 26)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Lifetime = NumberRange.new(0.25, 0.6)
		e.Acceleration = Vector3.new(0, -55, 0)
		e.Drag = 1.5
	end,
	BlueSparks = function(e)
		e.Texture = VfxTextures.Spark
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Color = ColorSequence.new(Color3.fromRGB(230, 250, 255), Color3.fromRGB(90, 200, 255))
		e.LightEmission = 1
		e.Brightness = 2.5
		e.Size = seq(0.3, 0)
		e.Speed = NumberRange.new(8, 24)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Lifetime = NumberRange.new(0.2, 0.55)
		e.Acceleration = Vector3.new(0, -45, 0)
		e.Drag = 1.5
	end,
	Dust = function(e)
		e.Texture = VfxTextures.Smoke
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		e.Color = ColorSequence.new(Color3.fromRGB(196, 178, 150))
		e.LightEmission = 0
		e.LightInfluence = 1
		e.Size = seq(2, 7)
		e.Transparency = seq(0.35, 1)
		e.Speed = NumberRange.new(4, 11)
		e.SpreadAngle = Vector2.new(180, 30)
		e.EmissionDirection = Enum.NormalId.Top
		e.Lifetime = NumberRange.new(1.1, 2)
		e.Drag = 2.5
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-40, 40)
		e.Acceleration = Vector3.new(0, 1.5, 0)
	end,
	Puff = function(e)
		e.Texture = VfxTextures.Smoke
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		e.Color = ColorSequence.new(Color3.fromRGB(235, 235, 230))
		e.LightEmission = 0
		e.LightInfluence = 1
		e.Size = seq(0.6, 2.4)
		e.Transparency = seq(0.3, 1)
		e.Speed = NumberRange.new(1, 3)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Lifetime = NumberRange.new(0.6, 1)
		e.Drag = 3
		e.Rotation = NumberRange.new(0, 360)
	end,
	Flash = function(e)
		e.Texture = VfxTextures.Glow
		e.Color = ColorSequence.new(Color3.fromRGB(220, 245, 255))
		e.LightEmission = 1
		e.Brightness = 3
		e.Size = seq(3, 10)
		e.Transparency = seq(0, 1)
		e.Speed = NumberRange.new(0, 0)
		e.Lifetime = NumberRange.new(0.22, 0.22)
	end,
	Muzzle = function(e)
		e.Texture = VfxTextures.Glow
		e.Color = ColorSequence.new(Color3.fromRGB(255, 226, 150))
		e.LightEmission = 1
		e.Brightness = 4
		e.Size = seq(2.4, 0.4)
		e.Transparency = seq(0, 1)
		e.Speed = NumberRange.new(0, 0)
		e.Lifetime = NumberRange.new(0.11, 0.11)
	end,
	-- where the shot lands: a hot white-gold pop
	Hit = function(e)
		e.Texture = VfxTextures.Glow
		e.Color = ColorSequence.new(Color3.fromRGB(255, 252, 230), Color3.fromRGB(255, 196, 110))
		e.LightEmission = 1
		e.Brightness = 3.5
		e.Size = seq(2.6, 0.5)
		e.Transparency = seq(0, 1)
		e.Speed = NumberRange.new(0, 0)
		e.Lifetime = NumberRange.new(0.14, 0.14)
	end,
	Debris = function(e)
		e.Texture = VfxTextures.Debris
		e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2
		e.FlipbookMode = Enum.ParticleFlipbookMode.Random
		e.Color = ColorSequence.new(Color3.fromRGB(170, 160, 140))
		e.LightEmission = 0
		e.LightInfluence = 1
		e.Size = NumberSequence.new(0.6)
		e.Speed = NumberRange.new(8, 18)
		e.SpreadAngle = Vector2.new(70, 70)
		e.EmissionDirection = Enum.NormalId.Top
		e.Lifetime = NumberRange.new(0.6, 1.1)
		e.Acceleration = Vector3.new(0, -70, 0)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-200, 200)
	end,
}

function Kit.Burst(kind: string, pos: Vector3, count: number)
	if Kit.Skipped then
		return
	end
	local b = bursts[kind]
	if not b or not b.Att.Parent then
		local att = Instance.new("Attachment")
		att.Name = "PH_IntroFx_" .. kind
		att.Parent = workspace.Terrain
		table.insert(Kit.Attachments, att)
		local e = Instance.new("ParticleEmitter")
		e.Rate = 0
		e.LightInfluence = 0
		e.Parent = att
		BURSTS[kind](e)
		b = { Att = att, E = e }
		bursts[kind] = b
	end
	b.Att.WorldPosition = pos
	b.E:Emit(count)
end

-- a bullet streak from a to b that fades in a blink (one Neon part for a fifth of a second, no light)
function Kit.Tracer(a: Vector3, b: Vector3)
	if Kit.Skipped or (b - a).Magnitude < 0.2 then
		return
	end
	local p = Kit.Beam(a, b, 0.16, 0.16, { Color = Color3.fromRGB(255, 240, 200), Material = Enum.Material.Neon })
	local fade = TweenService:Create(p, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Transparency = 1,
		Size = Vector3.new(0.05, 0.05, p.Size.Z),
	})
	fade:Play()
	task.delay(0.25, function()
		p:Destroy()
	end)
end

-- Cleanup --------------------------------------------------------------------------------------------

function Kit.Cleanup()
	Kit.StopAll(0)
	for _, a in Kit.Attachments do
		a:Destroy()
	end
	table.clear(Kit.Attachments)
	table.clear(bursts)
	for _, s in Kit.Sounds do
		s:Destroy()
	end
	table.clear(Kit.Sounds)
	table.clear(events)
	Kit.ClearGround()
end

return Kit
