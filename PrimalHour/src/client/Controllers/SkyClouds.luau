-- SkyClouds (v148): chunky 3D block clouds drifting over the valley, in the game's blocky style.
-- Client-only parts (no server cost, nothing replicated). Each cloud is a flat slab with a few boxy puffs
-- on top and a slightly shaded underside, floating between 430 and 580 studs up (the highest mountain
-- top is ~340), so they sail above everything and cover the sun / moon for real as they pass.
--   * They drift slowly with the wind and wrap round the map edge.
--   * Hidden until the loading screen's camera flyover and the intro cutscene are over (they would sit
--     in front of those cameras), then fade in.
--   * No shadows, no collisions, no queries (rays, the camera and clicks go straight through).
--   * Phones get fewer, and it all moves in one BulkMoveTo a few times a second.

local Players = game:GetService("Players")

local SkyClouds = {}

local player = Players.LocalPlayer

local AREA = 2600 -- clouds live in a square this far each way from the map centre, then wrap
local LOW, HIGH = 430, 580
local WIND = Vector3.new(1, 0, 0.35).Unit * 7 -- studs per second
local MOVE_EVERY = 1 / 20
local FADE_IN = 4

local WHITE = Color3.fromRGB(246, 249, 255)
local SHADE = Color3.fromRGB(214, 222, 238)

type Cloud = { Parts: { BasePart }, Offsets: { CFrame }, Pos: Vector3 }

local folder: Folder? = nil
local clouds: { Cloud } = {}
local shown = false
local fade = 0 -- 0 hidden .. 1 fully in
local moveAcc = 0
local partList: { BasePart } = {}
local cfList: { CFrame } = {}

local function block(size: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Color = color
	p.Size = size
	p.Transparency = 1
	return p
end

local function snap(x: number): number
	return math.floor(x / 4 + 0.5) * 4 -- 4-stud grid, so they look built from blocks
end

local function buildCloud(rng: Random, parent: Instance): Cloud
	local c: Cloud = { Parts = {}, Offsets = {}, Pos = Vector3.zero }
	local function add(size: Vector3, offset: Vector3, color: Color3)
		local p = block(Vector3.new(snap(size.X), snap(size.Y), snap(size.Z)), color)
		p.Parent = parent
		table.insert(c.Parts, p)
		table.insert(c.Offsets, CFrame.new(snap(offset.X), snap(offset.Y), snap(offset.Z)))
	end
	local scale = rng:NextNumber(0.7, 1.4)
	local w, d = rng:NextNumber(180, 320) * scale, rng:NextNumber(110, 190) * scale
	local h = rng:NextNumber(24, 36)
	-- shaded underside, the main slab, then 2-5 puffs stacked on top
	add(Vector3.new(w * 0.9, 8, d * 0.85), Vector3.new(0, -h / 2 - 3, 0), SHADE)
	add(Vector3.new(w, h, d), Vector3.zero, WHITE)
	for _ = 1, rng:NextInteger(2, 5) do
		local pw, pd = w * rng:NextNumber(0.3, 0.6), d * rng:NextNumber(0.35, 0.7)
		local ph = rng:NextNumber(20, 40) * math.min(scale, 1.2)
		local ox = rng:NextNumber(-(w - pw) / 2, (w - pw) / 2)
		local oz = rng:NextNumber(-(d - pd) / 2, (d - pd) / 2)
		add(Vector3.new(pw, ph, pd), Vector3.new(ox, h / 2 + ph / 2 - 2, oz), WHITE)
	end
	-- and sometimes a smaller side lump, so they aren't all one box
	if rng:NextNumber() < 0.6 then
		local sw, sd = w * rng:NextNumber(0.35, 0.55), d * rng:NextNumber(0.5, 0.8)
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		add(Vector3.new(sw, h * 0.75, sd), Vector3.new(side * (w / 2 + sw / 2 - 16), -h * 0.12, rng:NextNumber(-d * 0.2, d * 0.2)), WHITE)
	end
	c.Pos = Vector3.new(rng:NextNumber(-AREA, AREA), rng:NextNumber(LOW, HIGH), rng:NextNumber(-AREA, AREA))
	return c
end

local function wrap(x: number): number
	if x > AREA then
		return x - AREA * 2
	elseif x < -AREA then
		return x + AREA * 2
	end
	return x
end

local function place()
	local i = 0
	for _, c in clouds do
		local base = CFrame.new(c.Pos)
		for k, p in c.Parts do
			i += 1
			partList[i] = p
			cfList[i] = base * c.Offsets[k]
		end
	end
	workspace:BulkMoveTo(partList, cfList, Enum.BulkMoveMode.FireCFrameChanged)
end

local function setFade(a: number)
	local t = 1 - a
	for _, p in partList do
		p.Transparency = t
	end
end

-- The loading screen's flyover and the intro cutscene fly cameras where clouds would block the view.
local function cameraFree(): boolean
	if player:GetAttribute("PH_IntroState") == "Playing" then
		return false
	end
	-- (a loading screen that never reports back still lets them in after 2 minutes in game)
	return player:GetAttribute("PH_Loaded") == true or time() > 120
end

function SkyClouds.Init()
	local Device = require(script.Parent.Device)
	local count = if Device.IsMobile() then 22 else 34
	local f = Instance.new("Folder")
	f.Name = "PH_Clouds"
	folder = f
	local rng = Random.new(1487)
	for _ = 1, count do
		table.insert(clouds, buildCloud(rng, f))
	end
	place()
	setFade(0)
end

-- Every frame, from LightingController. `cave` 0..1 = how far underground.
function SkyClouds.Update(dt: number, cave: number)
	if not folder then
		return
	end
	local want = cameraFree() and cave < 0.7
	if want and not shown then
		shown = true
		folder.Parent = workspace
	end
	local target = if want then 1 else 0
	if fade ~= target then
		fade = math.clamp(fade + (if want then dt / FADE_IN else -dt / 0.6), 0, 1)
		setFade(fade * fade * (3 - 2 * fade))
		if fade == 0 and not want then
			shown = false
			folder.Parent = nil
		end
	end
	if not shown then
		return
	end
	moveAcc += dt
	if moveAcc >= MOVE_EVERY then
		local step = WIND * moveAcc
		moveAcc = 0
		for _, c in clouds do
			local p = c.Pos + step
			c.Pos = Vector3.new(wrap(p.X), p.Y, wrap(p.Z))
		end
		place()
	end
end

return SkyClouds
