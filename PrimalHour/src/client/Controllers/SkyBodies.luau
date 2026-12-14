-- SkyBodies (v146): PRIMAL HOUR's own sun, moon and Blood Moon, replacing Roblox's small stock ones.
-- Each is one BillboardGui far out along Lighting:GetSunDirection() / GetMoonDirection(), so it sits
-- exactly where the real sun lights the world from (shadows line up) and moves with the sky:
--   * SUN  - layered warm glow, a ring of chunky cartoon rays that slowly turns (and spins up while the
--            sun sweeps to a new spot), an ink-outlined disc with a gradient and a shine. Near the
--            horizon (dawn / dusk) it grows, deepens to orange-red and its glow spreads.
--   * MOON - cool glow, a pale disc with craters and soft shading, ink outline.
--   * BLOOD MOON - the same moon turning deep red with BloodMoonAmount: darker craters, a red glow that
--            slowly breathes, a thin red corona ring, and it grows a little.
--   * While the sky sweeps between phases (DayNightClock.GetSky) both bodies leave a short fading
--     trail of afterglows along their path, so the move reads clearly.
-- No lights, no particles; ~30 GUI objects. Hidden underground (caves) and below the horizon.
-- Roblox's own sun and moon discs are switched off on this client (Sky angular size 0; stars stay).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Clock = require(ReplicatedStorage.Shared.Modules.DayNightClock)
local T = require(ReplicatedStorage.Shared.Config.VfxTextures)

local SkyBodies = {}

-- studs out along the sky direction. Not too far: the Atmosphere fogs anything far out grey, and at
-- ~700 studs the bodies stay crisp while hills, trees and buildings nearby still hide them.
local DIST = 700
local SUN_BRIGHT = 2.2 -- BillboardGui.Brightness (>1 so the bloom gives them a real glow)
local MOON_BRIGHT = 7 -- (night exposure is very low, so the moon needs a lot more to glow)
local BLOOD_BRIGHT = 9
local SUN_DEG = 7.5 -- disc angular size (Roblox's stock sun disc looks ~2 deg)
local MOON_DEG = 8.5
local GUI_RATIO = 4.4 -- each gui is this x its disc (room for glow and rays)
local DISC = 1 / GUI_RATIO
local TRAIL = 8 -- afterglows per body while the sky is moving
local TRAIL_STEP = 0.2 -- clock hours (3 deg of sky) between afterglows at full speed

local INK_SUN = Color3.fromRGB(150, 70, 12)
local INK_MOON = Color3.fromRGB(64, 74, 116)

-- Sky direction for any ClockTime, fitted to the engine at Init (matches GetSunDirection exactly).
local basisC, basisU, basisV = Vector3.new(0, 0, -0.399), Vector3.new(0.917, 0, 0), Vector3.new(0, 0.917, 0)
local function sunDirAt(clock: number): Vector3
	local th = (clock - 6) / 12 * math.pi
	return (basisC + basisU * math.cos(th) + basisV * math.sin(th)).Unit
end
local function moonDirAt(clock: number): Vector3
	local s = sunDirAt(clock)
	return Vector3.new(-s.X, -s.Y, s.Z)
end

local function fitBasis()
	local old = Lighting.ClockTime
	Lighting.ClockTime = 6
	local d6 = Lighting:GetSunDirection()
	Lighting.ClockTime = 12
	local d12 = Lighting:GetSunDirection()
	Lighting.ClockTime = 18
	local d18 = Lighting:GetSunDirection()
	Lighting.ClockTime = old
	basisC = (d6 + d18) / 2
	basisU = (d6 - d18) / 2
	basisV = d12 - basisC
end

local function smooth01(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- A layer whose transparency is (1 - (1 - base) x body alpha); `base` is changed by the update.
type Layer = { Inst: GuiObject | UIStroke, Prop: string, Base: number }

type Body = {
	Part: Part,
	Gui: BillboardGui,
	Layers: { [string]: Layer },
	Parts: { [string]: any },
	Alpha: number,
}

local function newPart(name: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.one
	p.Parent = workspace.CurrentCamera
	return p
end

local function newGui(part: Part): BillboardGui
	local g = Instance.new("BillboardGui")
	g.Name = "Sky"
	g.Adornee = part
	g.LightInfluence = 0
	g.AlwaysOnTop = false -- hills, trees and buildings still hide it
	g.ResetOnSpawn = false
	g.MaxDistance = math.huge
	g.Enabled = false
	g.Parent = part
	return g
end

local function centered(inst: GuiObject, size: number, z: number)
	inst.AnchorPoint = Vector2.new(0.5, 0.5)
	inst.Position = UDim2.fromScale(0.5, 0.5)
	inst.Size = UDim2.fromScale(size, size)
	inst.BackgroundTransparency = 1
	inst.BorderSizePixel = 0
	inst.ZIndex = z
end

local function image(parent: Instance, tex: string, size: number, color: Color3, z: number): ImageLabel
	local i = Instance.new("ImageLabel")
	centered(i, size, z)
	i.Image = tex
	i.ImageColor3 = color
	i.Parent = parent
	return i
end

local function circle(parent: Instance, size: number, color: Color3, z: number): Frame
	local f = Instance.new("Frame")
	centered(f, size, z)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = 0
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = f
	f.Parent = parent
	return f
end

local function gradient(parent: Instance, top: Color3, bottom: Color3, rotation: number): UIGradient
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(top, bottom)
	g.Rotation = rotation
	g.Parent = parent
	return g
end

local function stroke(parent: Instance, color: Color3, thickness: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function layer(body: Body, key: string, inst: any, prop: string, base: number)
	body.Layers[key] = { Inst = inst, Prop = prop, Base = base }
end

-- SUN ------------------------------------------------------------------------------------------------

local function buildSun(): Body
	local part = newPart("PH_Sun")
	local gui = newGui(part)
	local body: Body = { Part = part, Gui = gui, Layers = {}, Parts = {}, Alpha = 1 }
	local P = body.Parts

	P.HaloOuter = image(gui, T.Glow, 1, Color3.fromRGB(255, 196, 110), 1)
	layer(body, "HaloOuter", P.HaloOuter, "ImageTransparency", 0.35)
	P.HaloInner = image(gui, T.Glow, 0.62, Color3.fromRGB(255, 236, 170), 2)
	layer(body, "HaloInner", P.HaloInner, "ImageTransparency", 0)

	-- the ray ring: 12 chunky rounded rays, long and short in turn, each with an ink edge
	local rays = Instance.new("Frame")
	centered(rays, DISC * 2.9, 3)
	rays.Parent = gui
	P.Rays = rays
	local raysScale = Instance.new("UIScale")
	raysScale.Parent = rays
	P.RaysScale = raysScale
	P.RayFrames = {}
	for k = 0, 11 do
		local holder = Instance.new("Frame")
		centered(holder, 1, 3)
		holder.Rotation = k * 30
		holder.Parent = rays
		local long = k % 2 == 0
		local ray = Instance.new("Frame")
		ray.AnchorPoint = Vector2.new(0.5, 1)
		ray.Position = UDim2.fromScale(0.5, 0.5)
		ray.Size = UDim2.fromScale(if long then 0.085 else 0.065, if long then 0.5 else 0.4)
		ray.BackgroundColor3 = Color3.fromRGB(255, 212, 84)
		ray.BorderSizePixel = 0
		ray.ZIndex = 3
		local rc = Instance.new("UICorner")
		rc.CornerRadius = UDim.new(0.5, 0)
		rc.Parent = ray
		local rg = gradient(ray, Color3.fromRGB(255, 240, 150), Color3.fromRGB(255, 170, 50), 90)
		local rs = stroke(ray, INK_SUN, 2)
		ray.Parent = holder
		table.insert(P.RayFrames, { Ray = ray, Grad = rg, Stroke = rs })
		layer(body, "Ray" .. k, ray, "BackgroundTransparency", 0)
		layer(body, "RayInk" .. k, rs, "Transparency", 0.25)
	end

	P.Disc = circle(gui, DISC, Color3.new(1, 1, 1), 5)
	P.DiscGrad = gradient(P.Disc, Color3.fromRGB(255, 250, 190), Color3.fromRGB(255, 196, 70), 90)
	P.DiscInk = stroke(P.Disc, INK_SUN, 3)
	layer(body, "Disc", P.Disc, "BackgroundTransparency", 0)
	layer(body, "DiscInk", P.DiscInk, "Transparency", 0.1)
	-- a warm inner rim and a shine, for a rounded, glossy look
	P.Rim = circle(P.Disc, 0.78, Color3.fromRGB(255, 255, 230), 6)
	P.RimGrad = gradient(P.Rim, Color3.fromRGB(255, 255, 236), Color3.fromRGB(255, 226, 120), 90)
	layer(body, "Rim", P.Rim, "BackgroundTransparency", 0.35)
	P.Shine = circle(P.Disc, 0.26, Color3.new(1, 1, 1), 7)
	P.Shine.Position = UDim2.fromScale(0.33, 0.3)
	layer(body, "Shine", P.Shine, "BackgroundTransparency", 0.25)
	P.Shine2 = circle(P.Disc, 0.1, Color3.new(1, 1, 1), 7)
	P.Shine2.Position = UDim2.fromScale(0.52, 0.2)
	layer(body, "Shine2", P.Shine2, "BackgroundTransparency", 0.3)
	return body
end

-- MOON -----------------------------------------------------------------------------------------------

local CRATERS = { { 0.33, 0.36, 0.24 }, { 0.64, 0.28, 0.15 }, { 0.58, 0.64, 0.27 }, { 0.27, 0.7, 0.13 }, { 0.76, 0.5, 0.1 }, { 0.45, 0.16, 0.08 } }

local function buildMoon(): Body
	local part = newPart("PH_Moon")
	local gui = newGui(part)
	local body: Body = { Part = part, Gui = gui, Layers = {}, Parts = {}, Alpha = 1 }
	local P = body.Parts

	P.Haze = image(gui, T.Glow, 1, Color3.fromRGB(120, 150, 230), 1) -- wide soft glow (red on a Blood Moon)
	layer(body, "Haze", P.Haze, "ImageTransparency", 0.8)
	P.Halo = image(gui, T.Glow, 0.6, Color3.fromRGB(180, 205, 255), 2)
	layer(body, "Halo", P.Halo, "ImageTransparency", 0.22)
	P.Corona = image(gui, T.RingThin, DISC * 1.75, Color3.fromRGB(255, 90, 66), 3)
	layer(body, "Corona", P.Corona, "ImageTransparency", 1)

	P.Disc = circle(gui, DISC, Color3.new(1, 1, 1), 5)
	P.DiscGrad = gradient(P.Disc, Color3.fromRGB(246, 248, 255), Color3.fromRGB(176, 188, 224), 120)
	P.DiscInk = stroke(P.Disc, INK_MOON, 3)
	layer(body, "Disc", P.Disc, "BackgroundTransparency", 0)
	layer(body, "DiscInk", P.DiscInk, "Transparency", 0.1)
	P.Craters = {}
	for i, c in CRATERS do
		local cr = circle(P.Disc, c[3], Color3.fromRGB(196, 204, 232), 6)
		cr.Position = UDim2.fromScale(c[1], c[2])
		local cs = stroke(cr, Color3.fromRGB(150, 160, 200), 1.5)
		-- a lit lower-right lip on each crater
		local lip = circle(cr, 0.7, Color3.fromRGB(232, 238, 255), 7)
		lip.Position = UDim2.fromScale(0.6, 0.62)
		table.insert(P.Craters, { Crater = cr, Stroke = cs, Lip = lip })
		layer(body, "Crater" .. i, cr, "BackgroundTransparency", 0)
		layer(body, "CraterInk" .. i, cs, "Transparency", 0.2)
		layer(body, "Lip" .. i, lip, "BackgroundTransparency", 0.55)
	end
	-- soft shading across the disc (lit from the upper left)
	P.Shade = circle(P.Disc, 1, Color3.fromRGB(40, 50, 100), 8)
	local sg = Instance.new("UIGradient")
	sg.Rotation = 35
	sg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.55, 0.9), NumberSequenceKeypoint.new(1, 0.45) })
	sg.Parent = P.Shade
	layer(body, "Shade", P.Shade, "BackgroundTransparency", 0)
	P.Shine = circle(P.Disc, 0.16, Color3.new(1, 1, 1), 9)
	P.Shine.Position = UDim2.fromScale(0.28, 0.24)
	layer(body, "Shine", P.Shine, "BackgroundTransparency", 0.45)
	return body
end

-- TRAILS ---------------------------------------------------------------------------------------------

type Ghost = { Part: Part, Gui: BillboardGui, Glow: ImageLabel, Dot: Frame }

local function buildTrail(color: Color3, core: Color3, bright: number): { Ghost }
	local list = {}
	for k = 1, TRAIL do
		local part = newPart("PH_SkyTrail")
		local gui = newGui(part)
		gui.Brightness = bright
		local glow = image(gui, T.Glow, 1, color, 1)
		local dot = circle(gui, 0.55, core, 2) -- (gui = 1.7x the disc, so this ghost is ~the disc)
		table.insert(list, { Part = part, Gui = gui, Glow = glow, Dot = dot })
	end
	return list
end

-- STATE ----------------------------------------------------------------------------------------------

local sun: Body
local moon: Body
local sunTrail: { Ghost }
local moonTrail: { Ghost }
local rayAngle = 0
local lastSkyCheck = -10
local sunColorKey = -1
local moonColorKey = -1

local function applyLayers(body: Body, alpha: number)
	for _, l in body.Layers do
		(l.Inst :: any)[l.Prop] = 1 - (1 - l.Base) * alpha
	end
end

-- (low in the sky the haze is thickest, so a low body is drawn nearer - same size on screen)
local function place(body: Body, camPos: Vector3, dir: Vector3, deg: number, scale: number, low: number)
	local dist = DIST - 380 * low
	local disc = 2 * dist * math.tan(math.rad(deg) / 2) * scale
	local size = disc * GUI_RATIO
	body.Gui.Size = UDim2.fromScale(size, size)
	body.Part.CFrame = CFrame.new(camPos + dir * dist)
end

local function hideStock()
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky then
		sky.SunAngularSize = 0
		sky.MoonAngularSize = 0
	end
end

function SkyBodies.Init()
	pcall(fitBasis)
	hideStock()
	sun = buildSun()
	moon = buildMoon()
	sunTrail = buildTrail(Color3.fromRGB(255, 190, 90), Color3.fromRGB(255, 236, 160), SUN_BRIGHT)
	moonTrail = buildTrail(Color3.fromRGB(170, 196, 255), Color3.fromRGB(236, 242, 255), MOON_BRIGHT)
end

-- afterglows strung out behind the body along its path (`back` = clock hours between them)
local function updateTrail(list: { Ghost }, camPos: Vector3, clockNow: number, back: number, isMoon: boolean, deg: number, strength: number, color: Color3?, core: Color3?)
	for k, g in list do
		if strength <= 0.01 then
			g.Gui.Enabled = false
			continue
		end
		local clock = clockNow - k * back
		local dir = if isMoon then moonDirAt(clock) else sunDirAt(clock)
		local horizon = math.clamp((dir.Y + 0.06) / 0.1, 0, 1)
		local fade = 1 - (k - 1) / TRAIL
		local a = strength * fade * horizon
		g.Gui.Enabled = a > 0.01
		if a > 0.01 then
			-- (a little farther out than the body, so the body always draws on top of its trail)
			local dist = DIST - 380 * (1 - smooth01((dir.Y - 0.02) / 0.32)) + 8 * k
			local disc = 2 * dist * math.tan(math.rad(deg) / 2) * (1 - k * 0.06)
			local size = disc * 1.7
			g.Gui.Size = UDim2.fromScale(size, size)
			g.Part.CFrame = CFrame.new(camPos + dir * dist)
			g.Glow.ImageTransparency = 1 - 0.75 * a
			g.Dot.BackgroundTransparency = 1 - 0.55 * a * fade
			if color then
				g.Glow.ImageColor3 = color
			end
			if core then
				g.Dot.BackgroundColor3 = core
			end
		end
	end
end

-- Every frame. `blood` 0..1 = how far the Blood Moon has come; `cave` 0..1 = how far underground.
function SkyBodies.Update(dt: number, camPos: Vector3, cycleTime: number, blood: number, cave: number)
	if not sun then
		return
	end
	local now = os.clock()
	if now - lastSkyCheck > 2 then
		lastSkyCheck = now
		hideStock() -- (in case the Sky object was replaced)
	end
	local sky = Clock.GetSky(cycleTime)
	local speed = math.abs(sky.Speed)
	local moving = if sky.Moving then math.clamp(speed / 0.9, 0, 1) else 0
	local open = 1 - smooth01((cave - 0.3) / 0.4) -- gone underground
	-- thick haze / blizzards / ash storms dim them
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local haze = if atmo then math.clamp((atmo.Density - 0.34) / 0.4, 0, 0.7) else 0
	local t = now

	-- SUN
	local sd = Lighting:GetSunDirection()
	local sunUp = math.clamp((sd.Y + 0.06) / 0.1, 0, 1)
	local sunAlpha = sunUp * open * (1 - haze)
	sun.Gui.Enabled = sunAlpha > 0.01
	if sun.Gui.Enabled then
		local low = 1 - smooth01((sd.Y - 0.02) / 0.32) -- 1 on the horizon, 0 when high
		place(sun, camPos, sd, SUN_DEG, 1 + 0.22 * low, low)
		sun.Gui.Brightness = SUN_BRIGHT + 1.3 * low
		local P = sun.Parts
		if math.abs(low - sunColorKey) > 0.004 then -- (colours only change with the sun's height)
			sunColorKey = low
			P.DiscGrad.Color = ColorSequence.new(
				Color3.fromRGB(255, 250, 190):Lerp(Color3.fromRGB(255, 180, 92), low),
				Color3.fromRGB(255, 196, 70):Lerp(Color3.fromRGB(255, 80, 34), low)
			)
			P.HaloOuter.ImageColor3 = Color3.fromRGB(255, 200, 120):Lerp(Color3.fromRGB(255, 112, 64), low)
			P.HaloInner.ImageColor3 = Color3.fromRGB(255, 238, 176):Lerp(Color3.fromRGB(255, 170, 96), low)
			sun.Layers.HaloOuter.Base = 0.35 - 0.2 * low
			local rayColA = Color3.fromRGB(255, 240, 150):Lerp(Color3.fromRGB(255, 176, 84), low)
			local rayColB = Color3.fromRGB(255, 170, 50):Lerp(Color3.fromRGB(255, 70, 30), low)
			local rays = ColorSequence.new(rayColA, rayColB)
			for _, r in P.RayFrames do
				r.Grad.Color = rays
			end
		end
		-- the rays turn slowly, spin up while the sun sweeps, and breathe a little
		rayAngle = (rayAngle + dt * (5 + 140 * moving)) % 360
		P.Rays.Rotation = rayAngle
		P.RaysScale.Scale = 1 + 0.045 * math.sin(t * 1.4) + 0.12 * moving
		applyLayers(sun, sunAlpha)
	end

	-- MOON (and Blood Moon)
	local md = Lighting:GetMoonDirection()
	local moonUp = math.clamp((md.Y + 0.06) / 0.1, 0, 1)
	local moonAlpha = moonUp * open * (1 - haze * 0.8)
	moon.Gui.Enabled = moonAlpha > 0.01
	local w = smooth01(blood)
	if moon.Gui.Enabled then
		local low = 1 - smooth01((md.Y - 0.02) / 0.32)
		place(moon, camPos, md, MOON_DEG, 1 + 0.15 * low + 0.25 * w, low)
		moon.Gui.Brightness = MOON_BRIGHT + (BLOOD_BRIGHT - MOON_BRIGHT) * w
		local P = moon.Parts
		local pulse = 0.5 + 0.5 * math.sin(t * 1.6)
		if math.abs(w - moonColorKey) > 0.004 then -- (colours only change with the Blood Moon)
			moonColorKey = w
			P.DiscGrad.Color = ColorSequence.new(
				Color3.fromRGB(246, 248, 255):Lerp(Color3.fromRGB(236, 84, 62), w),
				Color3.fromRGB(176, 188, 224):Lerp(Color3.fromRGB(122, 18, 16), w)
			)
			P.DiscInk.Color = INK_MOON:Lerp(Color3.fromRGB(64, 6, 6), w)
			for _, c in P.Craters do
				c.Crater.BackgroundColor3 = Color3.fromRGB(196, 204, 232):Lerp(Color3.fromRGB(150, 30, 24), w)
				c.Stroke.Color = Color3.fromRGB(150, 160, 200):Lerp(Color3.fromRGB(96, 12, 10), w)
				c.Lip.BackgroundColor3 = Color3.fromRGB(232, 238, 255):Lerp(Color3.fromRGB(240, 110, 84), w)
			end
			P.Shade.BackgroundColor3 = Color3.fromRGB(40, 50, 100):Lerp(Color3.fromRGB(50, 0, 6), w)
			P.Halo.ImageColor3 = Color3.fromRGB(180, 205, 255):Lerp(Color3.fromRGB(240, 52, 36), w)
			P.Haze.ImageColor3 = Color3.fromRGB(120, 150, 230):Lerp(Color3.fromRGB(210, 36, 26), w)
		end
		local L = moon.Layers
		L.Halo.Base = 0.22 - (0.1 + 0.08 * pulse) * w
		L.Haze.Base = 0.8 - (0.38 + 0.14 * pulse) * w
		L.Corona.Base = 1 - 0.5 * w
		P.Corona.Rotation = (t * 6) % 360
		P.Corona.Size = UDim2.fromScale(DISC * (1.7 + 0.08 * pulse), DISC * (1.7 + 0.08 * pulse))
		applyLayers(moon, moonAlpha)
	end

	-- TRAILS while the sky sweeps
	-- (only while it is really going: not in the little settle at the end)
	local back = TRAIL_STEP * moving * (if sky.Speed >= 0 then 1 else 0)
	local trailOn = if back > 0.01 then moving else 0
	updateTrail(sunTrail, camPos, sky.Clock, back, false, SUN_DEG, trailOn * open * (1 - haze), nil)
	updateTrail(moonTrail, camPos, sky.Clock, back, true, MOON_DEG, trailOn * open, Color3.fromRGB(170, 196, 255):Lerp(Color3.fromRGB(240, 60, 40), w), Color3.fromRGB(236, 242, 255):Lerp(Color3.fromRGB(220, 70, 52), w))
end

return SkyBodies
