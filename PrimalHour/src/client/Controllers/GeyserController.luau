-- GeyserController: animates every geyser (built by SkyCourseService) from the shared cycle in
-- SkyCourse.GeyserPhase, so all players see the same thing at the same time with no network traffic.
--   Charge: the pool glows brighter and brighter and pulses faster, bubbles and steam build up,
--           a deep rumble starts, and near the end it sputters little spurts.
--   Erupt:  a huge white column of water and steam, spray raining down, a roar + splash, camera shake
--           if you're close. (VehicleController launches anyone standing in it.)
--   Rest:   everything calms back down.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local SkyCourse = require(Shared.Modules.SkyCourse)

local Controllers = script.Parent
local Sfx = require(Controllers.SfxController)
local CameraShake = require(Controllers.CameraShake)

local GeyserController = {}

local DEEP = Color3.fromRGB(30, 110, 190)
local HOT = Color3.fromRGB(120, 230, 255)
local WHITE = Color3.fromRGB(235, 250, 255)
local ANIMATE_RANGE = 650
local SOUND_RANGE = 260

type Geyser = {
	Marker: BasePart,
	Pool: BasePart?,
	Glow: PointLight?,
	Steam: ParticleEmitter?,
	Bubbles: ParticleEmitter?,
	Column: ParticleEmitter?,
	Spray: ParticleEmitter?,
	Jet: BasePart?,
	Crown: BasePart?,
	SpurtUntil: number,
	SpurtHeight: number,
	Phase: string?,
	Sputter: number,
	Asleep: boolean,
	-- v123: each biome's eruption has its own pool colours (set on the marker by SkyCourseService)
	Deep: Color3,
	Hot: Color3,
	Peak: Color3,
}

local geysers: { [BasePart]: Geyser } = {}

local function bind(marker: Instance)
	if not marker:IsA("BasePart") or geysers[marker] then
		return
	end
	local vent = marker:WaitForChild("Emitter", 10)
	local pool = marker:WaitForChild("Pool", 10)
	if not vent or not pool then
		return
	end
	local core = vent:WaitForChild("Core", 5)
	geysers[marker] = {
		Marker = marker,
		Pool = pool :: BasePart,
		Glow = pool:FindFirstChild("Glow") :: PointLight?,
		Steam = vent:FindFirstChild("Steam") :: ParticleEmitter?,
		Bubbles = vent:FindFirstChild("Bubbles") :: ParticleEmitter?,
		Column = core and core:FindFirstChild("Column") :: ParticleEmitter?,
		Spray = core and core:FindFirstChild("Spray") :: ParticleEmitter?,
		Jet = marker:FindFirstChild("Jet") :: BasePart?,
		Crown = marker:FindFirstChild("Crown") :: BasePart?,
		SpurtUntil = 0,
		SpurtHeight = 0,
		Phase = nil,
		Sputter = 0,
		Asleep = false,
		Deep = marker:GetAttribute("Deep") or DEEP,
		Hot = marker:GetAttribute("Hot") or HOT,
		Peak = marker:GetAttribute("Peak") or WHITE,
	}
end

local function set(e: ParticleEmitter?, rate: number)
	if e and e.Rate ~= rate then
		e.Rate = rate
	end
end

local JET_HEIGHT = 120

-- Shape the solid water jet: `height` studs tall (0 = hidden), wobbling, crowned with foam.
local function setJet(g: Geyser, height: number, clock: number)
	local jet, crown = g.Jet, g.Crown
	if not jet or not crown then
		return
	end
	if height < 1 then
		if jet.Transparency < 1 then
			jet.Transparency = 1
			crown.Transparency = 1
		end
		return
	end
	local base = g.Marker.Position - Vector3.new(0, 1, 0)
	local r = g.Marker:GetAttribute("Radius") or 10
	local width = r * (0.55 + 0.08 * math.sin(clock * 23)) * math.clamp(height / 20, 0.5, 1)
	local sway = Vector3.new(math.sin(clock * 3.1), 0, math.cos(clock * 2.7)) * math.min(height, 60) * 0.02
	jet.Size = Vector3.new(height, width, width)
	jet.CFrame = CFrame.new(base + sway * 0.5 + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, clock * 2, math.rad(90))
	jet.Transparency = 0.15
	local c = r * (1.1 + 0.25 * math.sin(clock * 17)) * math.clamp(height / 40, 0.4, 1)
	crown.Size = Vector3.new(c, c * 0.8, c)
	crown.CFrame = CFrame.new(base + sway + Vector3.new(0, height, 0))
	crown.Transparency = 0.2
end

local function sleep(g: Geyser)
	if g.Asleep then
		return
	end
	g.Asleep = true
	setJet(g, 0, 0)
	set(g.Steam, 0)
	set(g.Bubbles, 0)
	set(g.Column, 0)
	set(g.Spray, 0)
	if g.Glow then
		g.Glow.Brightness = 0
	end
end

local function onPhase(g: Geyser, phase: string, dist: number)
	if dist > SOUND_RANGE then
		return
	end
	local pool = g.Pool :: BasePart
	if phase == "Charge" then
		Sfx.Fx("GeyserRumble", pool, 1, 1, SOUND_RANGE)
	elseif phase == "Erupt" then
		Sfx.Fx("GeyserErupt", pool, 1, 1, SOUND_RANGE)
		Sfx.Fx("GeyserHiss", pool, 1, 1, SOUND_RANGE)
		task.delay(0.9, function()
			Sfx.Fx("GeyserSplash", pool, 1, 1, SOUND_RANGE)
		end)
		if dist < 80 then
			CameraShake.AddTrauma(0.45 * (1 - dist / 80))
		end
	end
end

local function step()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local listener = if root then root.Position else camera.CFrame.Position
	local now = workspace:GetServerTimeNow()
	local clock = os.clock()

	for marker, g in geysers do
		if not marker.Parent then
			geysers[marker] = nil
			continue
		end
		local dist = (marker.Position - listener).Magnitude
		if dist > ANIMATE_RANGE then
			sleep(g)
			g.Phase = nil
			continue
		end
		g.Asleep = false
		local r = marker:GetAttribute("Radius") or 10
		local phase, k = SkyCourse.GeyserPhase(marker:GetAttribute("CycleOffset") or 0, now)
		if phase ~= g.Phase then
			if g.Phase ~= nil then -- not on the first frame we see it
				onPhase(g, phase, dist)
			end
			g.Phase = phase
		end

		-- glow 0..1 and how bright the pool / light is this frame
		local DEEP_, HOT_, PEAK_ = g.Deep, g.Hot, g.Peak
		local glow, color, steam, bubbles, column, spray = 0, DEEP_, 3, 0, 0, 0
		local jetHeight = 0
		if phase == "Charge" then
			glow = k ^ 1.6
			-- pulses faster and harder as it gets ready to blow
			local pulse = (math.sin(clock * (3 + k * 16)) + 1) / 2
			glow = math.clamp(glow * (0.75 + 0.25 * pulse), 0, 1)
			color = if k < 0.7 then DEEP_:Lerp(HOT_, glow) else HOT_:Lerp(PEAK_, (k - 0.7) / 0.3 * pulse)
			steam = 3 + k * 28
			bubbles = k * 90
			-- little spurts right before the big one
			if k > 0.8 and clock > g.Sputter then
				g.Sputter = clock + 0.35 + math.random() * 0.3
				g.SpurtUntil = clock + 0.22
				g.SpurtHeight = 5 + k * 12 + math.random() * 5
				if g.Column then
					g.Column.Speed = NumberRange.new(25, 45)
					g.Column:Emit(4)
				end
			end
			if clock < g.SpurtUntil then
				jetHeight = g.SpurtHeight * math.sin((g.SpurtUntil - clock) / 0.22 * math.pi)
			end
		elseif phase == "Erupt" then
			glow = 1
			color = PEAK_
			steam = 40
			bubbles = 60
			-- full blast for most of it, tapering off at the end
			local power = if k < 0.75 then 1 else 1 - (k - 0.75) / 0.25
			column = 150 * power
			spray = 90 * power
			-- shoots up in a blink, holds (bouncing a little), then the top falls back down
			local rise = 1 - (1 - math.min(k / 0.08, 1)) ^ 3
			jetHeight = JET_HEIGHT * rise * (if k < 0.75 then 1 else power ^ 0.6) * (0.94 + 0.06 * math.sin(clock * 9))
			if g.Column then
				g.Column.Speed = NumberRange.new(120 * (0.6 + 0.4 * power), 155 * (0.6 + 0.4 * power))
			end
		else -- Rest
			glow = 0.5 * (1 - k)
			color = DEEP_:Lerp(HOT_, glow)
			steam = 3 + 30 * (1 - k)
			bubbles = 20 * (1 - k)
		end

		local pool = g.Pool :: BasePart
		-- (v166: the pool glows, so a pale colour drew as a white-out; keep it a rich colour)
		local light = color.R * 0.3 + color.G * 0.59 + color.B * 0.11
		local dim = math.min(1, 0.6 / math.max(light, 0.01))
		pool.Color = Color3.new(color.R * dim, color.G * dim, color.B * dim)
		pool.Transparency = 0.45 - 0.3 * glow
		if g.Glow then
			g.Glow.Brightness = glow * 1.5
			g.Glow.Range = r * (2 + glow * 1.4)
		end
		set(g.Steam, steam)
		set(g.Bubbles, bubbles)
		set(g.Column, column)
		set(g.Spray, spray)
		setJet(g, jetHeight, clock)
	end
end

function GeyserController.Init()
	for _, m in CollectionService:GetTagged("Updraft") do
		task.spawn(bind, m)
	end
	CollectionService:GetInstanceAddedSignal("Updraft"):Connect(function(m)
		task.spawn(bind, m)
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 1 / 30 then
			acc = 0
			step()
		end
	end)
end

return GeyserController
