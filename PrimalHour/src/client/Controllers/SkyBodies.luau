-- SkyBodies: PRIMAL HOUR's own sun, moon and Blood Moon.
--
-- v148: the discs are drawn by the engine itself, in the Sky's sun and moon slots, with our own textures
-- (tools/sky_textures.py: a cartoon sun with chunky rays, a cratered moon, a red Blood Moon with a
-- corona). The engine draws the sky behind everything, so mountains, buildings, trees, clouds and
-- characters cover exactly the part of the disc that is behind them (half behind a roof = half shown),
-- and the fog never greys them. History: v146 used BillboardGuis 700 studs out (in front of the far
-- mountains, fogged at night); v147 a screen layer faded by rays (showed through the character and
-- faded the whole disc instead of cutting it off).
--   * SUN  - grows a little near the horizon. Sky textures are ADDED to the sky colour, so it is white-hot
--            at midday and golden at dawn / dusk.
--   * MOON - 11 deg wide (was 8.5), grows a little low in the sky.
--   * BLOOD MOON - when BloodMoonAmount passes half way the moon texture swaps to the red one and grows;
--            a soft red glow on the screen layer breathes around it.
--   * While the sky sweeps between phases (DayNightClock.GetSky) both bodies leave a short fading trail
--     of afterglows along their path (screen layer, each one hidden when something is in front of it).
-- Hidden underground (caves) and in very thick weather.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Clock = require(ReplicatedStorage.Shared.Modules.DayNightClock)
local T = require(ReplicatedStorage.Shared.Config.VfxTextures)

local SkyBodies = {}

local TEX_SUN = "rbxassetid://73130914012674"
local TEX_MOON = "rbxassetid://107949470517561"
local TEX_BLOOD = "rbxassetid://101842468828250"
local SUN_SHARE = 0.36 -- the disc's share of its texture's width (see sky_textures.py)
local MOON_SHARE = 0.62

local RAY_LEN = 6000 -- studs: past the farthest mountains
local OCCLUDE_EVERY = 0.08 -- seconds between occlusion checks
local SUN_DEG = 7.5 -- disc angular size
local MOON_DEG = 11
local TRAIL = 8 -- afterglows per body while the sky is moving
local TRAIL_STEP = 0.2 -- clock hours (3 deg of sky) between afterglows at full speed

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

local layerGui: ScreenGui

local function newGui(name: string, z: number): Frame
	local g = Instance.new("Frame")
	g.Name = name
	g.AnchorPoint = Vector2.new(0.5, 0.5)
	g.BackgroundTransparency = 1
	g.BorderSizePixel = 0
	g.Visible = false
	g.ZIndex = z
	g.Parent = layerGui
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

-- Is the straight line from the camera toward `dir` clear of the world (and the player's character)?
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true
local function clearRay(origin: Vector3, dir: Vector3): boolean
	rayParams.FilterDescendantsInstances = { workspace.CurrentCamera }
	local from = origin
	local left = RAY_LEN
	for _ = 1, 4 do
		local hit = workspace:Raycast(from, dir * left, rayParams)
		if not hit then
			return true
		end
		local inst = hit.Instance
		-- see-through things (glass, force fields, invisible walls) don't hide it
		if inst:IsA("BasePart") and not inst:IsA("Terrain") and inst.Transparency >= 0.6 then
			rayParams:AddToFilter(inst)
			left -= hit.Distance
			from = hit.Position
		else
			return false
		end
	end
	return true
end

-- Where a sky direction lands on screen, and how many pixels `deg` of sky is there (nil = behind you).
local function project(dir: Vector3, deg: number): (Vector2?, number)
	local cam = workspace.CurrentCamera
	if cam.CFrame.LookVector:Dot(dir) < -0.2 then
		return nil, 0
	end
	local p, inFront = cam:WorldToViewportPoint(cam.CFrame.Position + dir * 1000)
	if not inFront or p.Z <= 0 then
		return nil, 0
	end
	local px = cam.ViewportSize.Y * math.tan(math.rad(deg) / 2) / math.tan(math.rad(cam.FieldOfView) / 2)
	return Vector2.new(p.X, p.Y), px
end

-- Puts a frame on the sky layer. Returns false when it's off screen.
local function place(gui: Frame, dir: Vector3, deg: number, scale: number): boolean
	local at, px = project(dir, deg)
	if not at then
		return false
	end
	local size = math.max(2, px * scale)
	local vp = workspace.CurrentCamera.ViewportSize
	if at.X < -size or at.Y < -size or at.X > vp.X + size or at.Y > vp.Y + size then
		return false
	end
	gui.Position = UDim2.fromOffset(at.X, at.Y)
	gui.Size = UDim2.fromOffset(size, size)
	return true
end

-- TRAILS + BLOOD GLOW --------------------------------------------------------------------------------

type Ghost = { Gui: Frame, Glow: ImageLabel, Dot: Frame, Vis: number, CheckAt: number }

local function buildTrail(color: Color3, core: Color3): { Ghost }
	local list = {}
	for _ = 1, TRAIL do
		local gui = newGui("PH_SkyTrail", 1)
		local glow = image(gui, T.Glow, 1, color, 1)
		local dot = circle(gui, 0.55, core, 2) -- (gui = 1.7x the disc, so this ghost is ~the disc)
		table.insert(list, { Gui = gui, Glow = glow, Dot = dot, Vis = 1, CheckAt = 0 })
	end
	return list
end

local sunTrail: { Ghost }
local moonTrail: { Ghost }
local bloodGlow: Frame
local bloodGlowImg: ImageLabel
local bloodVis, bloodVisWant, bloodCheckAt = 1, 1, 0

-- afterglows strung out behind the body along its path (`back` = clock hours between them)
local function updateTrail(list: { Ghost }, camPos: Vector3, clockNow: number, back: number, isMoon: boolean, deg: number, strength: number, color: Color3?, core: Color3?)
	local now = os.clock()
	for k, g in list do
		if strength <= 0.01 then
			g.Gui.Visible = false
			continue
		end
		local clock = clockNow - k * back
		local dir = if isMoon then moonDirAt(clock) else sunDirAt(clock)
		local horizon = math.clamp((dir.Y + 0.06) / 0.1, 0, 1)
		local fade = 1 - (k - 1) / TRAIL
		if now >= g.CheckAt and horizon > 0 then
			g.CheckAt = now + OCCLUDE_EVERY * 2
			g.Vis = if clearRay(camPos, dir) then 1 else 0
		end
		local a = strength * fade * horizon * g.Vis
		local shown = a > 0.01 and place(g.Gui, dir, deg, (1 - k * 0.06) * 1.7)
		g.Gui.Visible = shown
		if shown then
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

-- SKY SLOTS ------------------------------------------------------------------------------------------

local applied: { [string]: any } = {}
local function setSky(sky: Sky, prop: string, value: any, tolerance: number?)
	local key = prop
	local old = applied[key]
	if old ~= nil and (if tolerance then math.abs(old - value) < tolerance else old == value) and (sky :: any)[prop] == old then
		return
	end
	applied[key] = value;
	(sky :: any)[prop] = value
end

local currentSky: Sky? = nil
local function getSky(): Sky?
	if currentSky and currentSky.Parent == Lighting then
		return currentSky
	end
	currentSky = Lighting:FindFirstChildOfClass("Sky")
	table.clear(applied)
	return currentSky
end

function SkyBodies.Init()
	pcall(fitBasis)
	layerGui = Instance.new("ScreenGui")
	layerGui.Name = "PH_Sky"
	layerGui.ResetOnSpawn = false
	layerGui.IgnoreGuiInset = true
	-- (DeviceSafeInsets + IgnoreGuiInset = the camera's viewport exactly, so WorldToViewportPoint lines up)
	layerGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	layerGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	layerGui.DisplayOrder = -50 -- under every HUD / menu
	layerGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	sunTrail = buildTrail(Color3.fromRGB(255, 190, 90), Color3.fromRGB(255, 236, 160))
	moonTrail = buildTrail(Color3.fromRGB(170, 196, 255), Color3.fromRGB(236, 242, 255))
	bloodGlow = newGui("PH_BloodGlow", 1)
	bloodGlowImg = image(bloodGlow, T.Glow, 1, Color3.fromRGB(230, 40, 28), 1)
	local sky = getSky()
	if sky then
		-- start loading the textures now (the Blood Moon one too, so the swap has no blank frame)
		game:GetService("ContentProvider"):PreloadAsync({ sky }, function() end)
		task.spawn(function()
			local probe = Instance.new("ImageLabel")
			probe.Image = TEX_BLOOD
			pcall(function()
				game:GetService("ContentProvider"):PreloadAsync({ probe })
			end)
			probe:Destroy()
		end)
	end
end

-- Every frame. `blood` 0..1 = how far the Blood Moon has come; `cave` 0..1 = how far underground.
function SkyBodies.Update(dt: number, camPos: Vector3, cycleTime: number, blood: number, cave: number)
	if not sunTrail then
		return
	end
	local now = os.clock()
	local skyState = Clock.GetSky(cycleTime)
	local speed = math.abs(skyState.Speed)
	local moving = if skyState.Moving then math.clamp(speed / 0.9, 0, 1) else 0
	local open = 1 - smooth01((cave - 0.3) / 0.4) -- gone underground
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local haze = if atmo then math.clamp((atmo.Density - 0.34) / 0.4, 0, 0.7) else 0
	local w = smooth01(blood)

	local sd = Lighting:GetSunDirection()
	local md = Lighting:GetMoonDirection()
	local low = 1 - smooth01((sd.Y - 0.02) / 0.32) -- 1 on the horizon, 0 when high
	local moonLow = 1 - smooth01((md.Y - 0.02) / 0.32)

	local sky = getSky()
	if sky then
		setSky(sky, "CelestialBodiesShown", open > 0.5 and haze < 0.6)
		setSky(sky, "SunTextureId", TEX_SUN)
		setSky(sky, "MoonTextureId", if w >= 0.5 then TEX_BLOOD else TEX_MOON)
		setSky(sky, "SunAngularSize", math.min(60, SUN_DEG * (1 + 0.22 * low) / SUN_SHARE), 0.05)
		setSky(sky, "MoonAngularSize", math.min(60, MOON_DEG * (1 + 0.15 * moonLow + 0.22 * w) / MOON_SHARE), 0.05)
	end

	-- Blood Moon: a soft red glow that breathes around the moon (gone when something is in front of it)
	local moonUp = math.clamp((md.Y + 0.06) / 0.1, 0, 1)
	local glowA = w * moonUp * open
	if glowA > 0.01 then
		if now >= bloodCheckAt then
			bloodCheckAt = now + OCCLUDE_EVERY
			bloodVisWant = if clearRay(camPos, md) then 1 else 0
		end
		bloodVis += (bloodVisWant - bloodVis) * math.min(1, dt * 8)
		glowA *= bloodVis
	end
	local shown = glowA > 0.01 and place(bloodGlow, md, MOON_DEG, 3.2 + 0.25 * math.sin(now * 1.6))
	bloodGlow.Visible = shown
	if shown then
		bloodGlowImg.ImageTransparency = 1 - glowA * (0.32 + 0.12 * math.sin(now * 1.6))
	end

	-- TRAILS while the sky sweeps (only while it is really going: not in the little settle at the end)
	local back = TRAIL_STEP * moving * (if skyState.Speed >= 0 then 1 else 0)
	local trailOn = if back > 0.01 then moving else 0
	updateTrail(sunTrail, camPos, skyState.Clock, back, false, SUN_DEG, trailOn * open * (1 - haze), nil)
	updateTrail(moonTrail, camPos, skyState.Clock, back, true, MOON_DEG, trailOn * open, Color3.fromRGB(170, 196, 255):Lerp(Color3.fromRGB(240, 60, 40), w), Color3.fromRGB(236, 242, 255):Lerp(Color3.fromRGB(220, 70, 52), w))
end

return SkyBodies
