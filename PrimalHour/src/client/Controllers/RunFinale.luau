-- RunFinale (v180): what you see when you have survived all 30 nights, before the end card. On your own screen only.
--   1 the last hour of the night: everybody stands round the fire. Then the fire goes OUT
--   2 two red eyes in the dark. The Stalker walks into the camp, it isn't afraid any more
--   3 it bends down, face to face with you...
--   4 ...and the sun comes up. The fire bursts into a pillar of light
--   5 the light tears the dark off it, piece by piece. Under it is a dinosaur: it was cursed the whole time
--   6 it bows its head, you put your hand on it, and it walks away into the sunrise
--   7 far away, in the dark that is left: more red eyes open
-- Hold to skip. Everything here is a copy: the real players and the real camp are not touched.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")

local Shared = ReplicatedStorage.Shared
local Audio = require(Shared.Config.Audio)
local Clock = require(Shared.Modules.DayNightClock)
local Controllers = script.Parent
local State = require(Controllers.State)
local LightingController = require(Controllers.LightingController)
local Actor = require(Controllers.Intro.Actor)
local Overlay = require(Controllers.Intro.Overlay)
local Puppet = require(Controllers.Intro.Puppet)

local RunFinale = {}

local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local FIRE = V(0, 22, 0)
local SKIP = "PH_FINALE_SKIP"
local GOLD, RED, DARK = Color3.fromRGB(255, 206, 90), Color3.fromRGB(255, 43, 54), Color3.fromRGB(38, 26, 58)
local FREED = "Parasaurolophus"

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- (sounds only this scene needs: the Stalker's scream)
local OWN: { [string]: any } = { Scream = { Id = "9125478014", Volume = 1.1, Pitch = 0.62 } }
local playing: { Sound } = {}
local function sound(name: string, volume: number?, pitch: number?, loop: boolean?): Sound?
	local def = OWN[name] or Audio.Intro[name] or Audio.Fx[name]
	if not def then
		return nil
	end
	local id = tostring(def.Id)
	local s = Instance.new("Sound")
	s.SoundId = if string.find(id, "^rbxasset") then id else "rbxassetid://" .. id
	s.Volume = (def.Volume or 0.7) * (volume or 1)
	s.PlaybackSpeed = (def.Pitch or 1) * (pitch or 1)
	s.Looped = loop == true
	s.Parent = game:GetService("SoundService")
	s:Play()
	table.insert(playing, s)
	return s
end
local function hush(s: Sound?, seconds: number)
	if s and s.Parent then
		TweenService:Create(s, TweenInfo.new(seconds), { Volume = 0 }):Play()
		Debris:AddItem(s, seconds + 0.1)
	end
end

local function cycle(phase: string, k: number): number
	local now = Clock.Now()
	return Clock.GetCycleTime(Clock.EpochFor(phase, k, now), now)
end

local function block(folder: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, material
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = folder
	return p
end

-- where things stand round the fire (workbench, grinder, board, what the players built)
local function things(): { Vector3 }
	local list = {}
	local function add(x: Instance)
		if x:IsA("PVInstance") then
			local v = (x:GetPivot().Position - FIRE) * V(1, 0, 1)
			if v.Magnitude > 4 and v.Magnitude < 55 then
				table.insert(list, v)
			end
		end
	end
	local world = workspace:FindFirstChild("World")
	local camp = world and world:FindFirstChild("Camp")
	for _, x in if camp then camp:GetChildren() else {} do
		add(x)
	end
	for _, tag in { "RunBuild", "LostPlate" } do
		for _, x in CollectionService:GetTagged(tag) do
			add(x)
		end
	end
	return list
end

-- of these directions the one with the most room on both sides of the line (up to `far` studs out)
local function open(list: { Vector3 }, angles: { number }, far: number): number
	local best, most = angles[1], -1
	for _, a in angles do
		local d = V(math.sin(a), 0, math.cos(a))
		local room = 14
		for _, v in list do
			local out = v:Dot(d)
			if out > 0 and out < far then
				room = math.min(room, (v - d * out).Magnitude)
			end
		end
		if room > most then
			best, most = a, room
		end
	end
	return best
end

function RunFinale.Play()
	local player = Players.LocalPlayer
	State.Set("Cinematic", true)
	GuiService.TouchControlsEnabled = false
	local overlay = Overlay.new(player:WaitForChild("PlayerGui"))
	overlay.Gui.Parent = player.PlayerGui
	overlay:Fade(1, 0)
	overlay:Bars(true, 0)
	local folder = Instance.new("Folder")
	folder.Name = "PH_Finale"
	folder.Parent = workspace

	local skipped = false
	overlay:EnableSkip(function()
		skipped = true
	end)
	local function wait(seconds: number)
		local t0 = os.clock()
		while os.clock() - t0 < seconds do
			if skipped then
				error(SKIP, 0)
			end
			task.wait()
		end
	end

	local stand = things()
	local round = {}
	for i = 0, 23 do
		round[i + 1] = i / 24 * math.pi * 2
	end
	local theta = open(stand, round, 50)
	local side = V(math.sin(theta), 0, math.cos(theta))
	local right = V(0, 1, 0):Cross(side)
	local yawOut = math.atan2(-side.X, -side.Z) -- looking where it comes from
	local function at(out: number, across: number, up: number?): Vector3
		return FIRE + side * out + right * across + V(0, up or 0, 0)
	end

	-- what stands here for real is not in the picture: the players, and what was built where it walks
	local hidden: { BasePart } = {}
	local function hide(x: Instance)
		for _, d in x:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(hidden, d)
			end
		end
	end
	for _, b in CollectionService:GetTagged("RunBuild") do
		local pos = b:GetPivot().Position - FIRE
		local out = pos:Dot(side)
		if out > 3 and out < 52 and math.abs(pos:Dot(right)) < 11 then
			hide(b)
		end
	end

	-- the campfire: out in the dark, on again in the light
	local fires: { [Instance]: boolean } = {}
	local flames: { [BasePart]: number } = {}
	local world = workspace:FindFirstChild("World")
	local pit = world and world:FindFirstChild("Campfire", true)
	for _, x in if pit then pit:GetDescendants() else {} do
		if x:IsA("BasePart") and x.Material == Enum.Material.Neon then
			flames[x] = 0
		elseif (x:IsA("ParticleEmitter") or x:IsA("Light")) and (x :: any).Enabled then
			fires[x] = true
		end
	end
	local function burn(on: boolean)
		for x in fires do
			(x :: any).Enabled = on
		end
		for p in flames do
			p.LocalTransparencyModifier = if on then 0 else 1
		end
	end

	local actors: { any } = {}
	local inks: { Highlight } = {}
	local held: { [BasePart]: number } = {}
	local stalker: any, freed: any = nil, nil
	local arms, tilt, tremble = 0, 0, 0
	local shake = 0
	local camera: (number) -> (CFrame, number) = function()
		return CFrame.lookAt(at(-15, 13, 9), FIRE + V(0, 3, 0)), 60
	end
	local shotAt = os.clock()
	local function shot(f: (number) -> (CFrame, number))
		camera, shotAt = f, os.clock()
		folder:SetAttribute("Shot", (folder:GetAttribute("Shot") or 0) + 1) -- (tests)
	end
	local tasks: { (number) -> () } = {}
	local eyesGui: ScreenGui? = nil

	local step = RunService.PreSimulation:Connect(function(dt)
		for _, a in actors do
			pcall(function()
				a:Step(dt)
				a:ApplyPoses()
			end)
		end
		for _, f in table.clone(tasks) do
			f(dt)
		end
		local t = os.clock()
		if stalker then
			stalker:Step(dt)
			local M = stalker.Motors
			local j = V(math.sin(t * 61), math.sin(t * 53 + 1), math.sin(t * 47 + 2)) * tremble
			local swing = math.sin(stalker.Phase) * 0.3 * stalker.Gait
			if M.ArmL and M.ArmR then
				M.ArmL.Transform = ANG(arms - swing + j.X, 0, -0.16 + j.Z)
				M.ArmR.Transform = ANG(arms + swing + j.Y, 0, 0.16 - j.Z)
			end
			if M.Head then
				M.Head.Transform *= ANG(j.X, 0, tilt + j.Y)
			end
		end
		if freed then
			freed:Step(dt)
		end
		shake = math.max(0, shake - dt * 1.3)
	end)
	RunService:BindToRenderStep("PH_FinaleHide", Enum.RenderPriority.Last.Value + 50, function()
		for _, p in hidden do
			p.LocalTransparencyModifier = 1
		end
		for _, p in Players:GetPlayers() do -- (every frame: what you hold is made new now and then)
			for _, d in if p.Character then p.Character:GetDescendants() else {} do
				if d:IsA("BasePart") then
					d.LocalTransparencyModifier = 1
					if d.Transparency < 1 and d:FindFirstAncestor("HeldItem") then -- (its own script shows it again every frame)
						held[d] = d.Transparency
						d.Transparency = 1
					end
				elseif d:IsA("Highlight") and d.Enabled then
					d.Enabled = false
					table.insert(inks, d)
				end
			end
		end
	end)
	RunService:BindToRenderStep("PH_Finale", Enum.RenderPriority.Camera.Value + 30, function()
		local t = os.clock() - shotAt
		local cf, fov = camera(t)
		local cam = workspace.CurrentCamera
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = cf * ANG(math.noise(t * 0.6, 1) * 0.012 + math.noise(t * 14, 5) * shake * 0.09, math.noise(t * 0.6, 7) * 0.012 + math.noise(t * 14, 9) * shake * 0.09, 0)
		cam.FieldOfView = fov
		cam.Focus = CF(FIRE)
	end)

	local ok, err = pcall(function()
		LightingController.Cycle = cycle("Night", 0.6)
		-- everybody who is here, in a row between the fire and the dark. You are in the middle
		local list = { player }
		for _, p in Players:GetPlayers() do
			if p ~= player and #list < 5 then
				table.insert(list, p)
			end
		end
		local spots = { { 9, 0 }, { 7.5, -4 }, { 7.5, 4 }, { 5.5, -7.5 }, { 5.5, 7.5 } }
		for i, p in list do
			local got, a = pcall(Actor.new, p, folder)
			if got and a then
				a.CF = a:Stand(at(spots[i][1], spots[i][2]), yawOut + math.pi)
				table.insert(actors, a)
			end
		end
		local me = actors[1]
		stalker = Puppet.new("Stalker", 6.4, folder)
		freed = Puppet.new(FREED, 5.6, folder)
		assert(stalker and freed, "models missing")

		-- 1. the last hour ------------------------------------------------------------------------------------
		local music = sound("SinisterMusic", 0.9, nil, true)
		local crackle = sound("Fire", 0.6, nil, true)
		local from1 = open(stand, round, 26)
		if math.cos(from1 - theta) > 0.92 then -- (not straight from where it comes: that is the next picture)
			from1 = theta + 0.6
		end
		shot(function(t)
			local a = from1 + (t - 3) * 0.05
			return CFrame.lookAt(FIRE + V(math.sin(a) * 16, 6.6 - t * 0.3, math.cos(a) * 16), FIRE + V(0, 3, 0)), 64
		end)
		overlay:Fade(0, 1.2)
		overlay:Caption(`Night {require(Shared.Config.Survival).Nights}`, "It is almost morning...", 3)
		wait(4.6)
		hush(crackle, 0.2)
		sound("Sizzle", 1.2)
		burn(false)
		local puff = block(folder, V(1, 1, 1), CF(FIRE + V(0, 2, 0)), DARK, Enum.Material.SmoothPlastic)
		puff.Transparency = 1
		local smoke = Instance.new("Smoke")
		smoke.Color, smoke.Opacity, smoke.RiseVelocity, smoke.Size = Color3.fromRGB(120, 116, 130), 0.35, 5, 1
		smoke.Parent = puff
		wait(1.5)

		-- 2. two red eyes ---------------------------------------------------------------------------------------
		sound("Gasp", 0.8)
		for i, a in actors do
			a.CF = a:Stand(at(spots[i][1], spots[i][2]), yawOut)
			a:Pose("Fright", 1, 5)
		end
		hush(music, 0.6)
		local pulse = sound("Heartbeat", 1, nil, true)
		local from, to = 48, 15.5
		local walk = 5.2
		stalker.CF = stalker:Stand(at(from, 0), yawOut + math.pi)
		stalker.Visible = true
		local began = os.clock()
		local stepped = 1
		table.insert(tasks, function()
			local k = (os.clock() - began - 1.2) / walk
			local out = from + (to - from) * math.clamp(k, 0, 1)
			stalker.CF = stalker:Stand(at(out, 0), yawOut + math.pi)
			stalker.Gait = if k > 0 and k < 1 then 0.8 else 0
			stalker.Lean = 0.12
			arms, tilt = 0.2, 0.3
			local s = if math.sin(stalker.Phase) > 0 then 1 else -1
			if s ~= stepped and k > 0 and k < 1 then
				stepped = s
				sound("BigStep", 0.35 + 0.5 * k, 1.2)
				shake = math.max(shake, 0.15 + 0.2 * k)
			end
		end)
		-- (a light of its own, or nobody sees more than the eyes)
		local glow = Instance.new("PointLight")
		glow.Color, glow.Range, glow.Brightness, glow.Shadows = RED, 14, 1.4, false
		glow.Parent = stalker.Root
		shot(function(t)
			return CFrame.lookAt(at(3 - t * 0.15, 3.2, 4.4), at(26, 0, 5.4)), 56 - t * 2.2
		end)
		sound("Presence", 1)
		wait(3.4)
		shot(function(t) -- from the side: how big it is
			return CFrame.lookAt(at(17, 17 - t * 0.6, 2.2), at(17, 0, 5)), 58
		end)
		wait(3.4)
		table.clear(tasks)
		stalker.Gait = 0

		-- 3. face to face -----------------------------------------------------------------------------------------
		began = os.clock()
		sound("Presence", 1, 0.8)
		table.insert(tasks, function()
			local k = smooth((os.clock() - began) / 1.7)
			stalker.CF = stalker:Stand(at(to - 1.2 * k, 0), yawOut + math.pi)
			stalker.Lean = 0.12 + 0.62 * k
			stalker.HeadPitch = 0.42 * k
			stalker.Jaw = 0.15 + 0.75 * smooth((os.clock() - began - 1.5) / 0.8)
			arms, tilt = 0.2 + 0.9 * k, 0.3 + 0.2 * k
		end)
		if me then
			me:Pose("Fright", 0, 4)
			me:Pose("Shield", 1, 4)
		end
		shot(function(t)
			return CFrame.lookAt(at(9.4, 17.5 - t * 0.9, 4), at(11.8, 0, 5.4)), 56 - t * 1.5
		end)
		overlay:Caption("It is not afraid of your fire any more.", "", 2)
		wait(2.1)
		sound("Scream", 1)
		sound("Roar", 0.7, 1.35)
		shake = 0.8
		wait(1)

		-- 4. sunrise ----------------------------------------------------------------------------------------------
		hush(pulse, 0.3)
		overlay:SetWhite(1, 0.12)
		sound("MayhemHit", 1)
		sound("Boom", 1)
		wait(0.22)
		if me then
			me:ClearPoses(4)
			me:Pose("Reach", 1, 5)
		end
		for i, a in actors do
			if i > 1 then
				a:ClearPoses(4)
			end
		end
		glow:Destroy()
		puff:Destroy()
		burn(true)
		local dawn = os.clock()
		table.clear(tasks)
		table.insert(tasks, function()
			LightingController.Cycle = cycle("Dawn", 0.55 * smooth((os.clock() - dawn) / 5))
		end)
		local beams = {}
		for i, b in { { 5.5, GOLD, 0.35 }, { 3, Color3.fromRGB(255, 244, 210), 0.1 }, { 9, Color3.fromRGB(255, 150, 60), 0.75 } } do
			local p = block(folder, V(1, 1, 1), CF(FIRE), b[2] :: Color3, Enum.Material.Neon)
			p.Shape = Enum.PartType.Cylinder
			p.Transparency = b[3] :: number
			beams[i] = { p, b[1] }
		end
		local flare = Instance.new("PointLight")
		flare.Color, flare.Range, flare.Brightness = GOLD, 60, 4
		flare.Parent = beams[1][1]
		local ring = block(folder, V(1, 1, 1), CF(FIRE), GOLD, Enum.Material.Neon)
		ring.Shape = Enum.PartType.Cylinder
		table.insert(tasks, function()
			local t = os.clock() - dawn
			local tall = 240 * smooth(t / 0.5)
			local thin = 1 - smooth((t - 3.2) / 1.4)
			for i, b in beams do
				local w = b[2] * (0.9 + math.sin(t * 17 + i * 2) * 0.08) * thin
				b[1].Size = V(math.max(tall, 0.1), math.max(w, 0.05), math.max(w, 0.05))
				b[1].CFrame = CF(FIRE + V(0, tall / 2, 0)) * ANG(0, 0, math.pi / 2)
				if thin < 0.02 then
					b[1].Transparency = 1
				end
			end
			flare.Brightness = 4 * thin
			local r = 90 * math.clamp(t / 1.3, 0, 1)
			ring.Size = V(0.4, r * 2 + 0.1, r * 2 + 0.1)
			ring.CFrame = CF(FIRE + V(0, 0.5, 0)) * ANG(0, 0, math.pi / 2)
			ring.Transparency = 0.45 + 0.55 * math.clamp(t / 1.3, 0, 1)
			tremble = 0.06
			stalker.CF = stalker:Stand(at(14.3 + 5 * smooth(t / 0.8), 0), yawOut + math.pi)
			stalker.Lean = 0.74 - 1.05 * smooth(t / 0.5)
			stalker.HeadPitch = 0.42 - 0.5 * smooth(t / 0.5)
			stalker.Jaw = 0.9
			arms, tilt = 2.35, 0.5
		end)
		shake = 1
		shot(function(t)
			return CFrame.lookAt(at(33 + t, 21, 8), at(8, 0, 9)), 66
		end)
		overlay:SetWhite(0, 0.9)
		sound("Scream", 1.2, 1.7)
		wait(2.2)

		-- 5. the dark comes off ---------------------------------------------------------------------------------------
		shot(function(t)
			return CFrame.lookAt(at(12.5, 13.5, 4 + t * 0.3), at(18, 0, 5)), 56 - t * 1.5
		end)
		local shell = table.clone(stalker.Parts)
		Random.new():Shuffle(shell)
		table.sort(shell, function(a, b)
			return a.Position.Y > b.Position.Y -- (from the head down)
		end)
		freed.CF = freed:Stand(at(19.6, 0), yawOut + math.pi)
		freed.Visible = true
		local skin: { [BasePart]: Color3 } = {}
		for _, p in freed.Parts do
			-- white and gold: it is not like the others
			local h, s, v = p.Color:ToHSV()
			skin[p] = if v < 0.2 then p.Color elseif h < 0.09 or h > 0.93 then GOLD else Color3.fromHSV(0.13, math.clamp(s * 0.22, 0.02, 0.16), math.clamp(v * 0.35 + 0.7, 0, 1))
			p.Color = Color3.new(1, 1, 1)
			p.Material = Enum.Material.Neon
		end
		local seconds = 2.6
		began = os.clock()
		local gone = 0
		sound("CoilZap", 0.8)
		table.insert(tasks, function()
			local k = math.clamp((os.clock() - began) / seconds, 0, 1)
			while gone < math.floor(#shell * k) do
				gone += 1
				local p = shell[gone]
				local c = block(folder, p.Size, p.CFrame, p.Color, Enum.Material.SmoothPlastic)
				c.Anchored = false
				c.AssemblyLinearVelocity = (side * 16 + V(0, 20, 0)) + V(math.random(-16, 16), math.random(-4, 16), math.random(-16, 16))
				c.AssemblyAngularVelocity = V(math.random(-9, 9), math.random(-9, 9), math.random(-9, 9))
				TweenService:Create(c, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1, Size = p.Size * 0.3 }):Play()
				Debris:AddItem(c, 1.2)
				table.remove(stalker.Parts, table.find(stalker.Parts, p) or 0)
				p.LocalTransparencyModifier = 1
				if gone % 14 == 0 then
					sound("Tick", 0.7, 0.7 + k * 0.6)
				end
			end
		end)
		-- (it waits inside, as light, until most of the shell is gone)
		freed.Visible = false
		wait(seconds * 0.55)
		freed.Visible = true
		freed.NeckPitch, freed.HeadPitch = -0.35, -0.3
		sound("PowerUp", 0.9)
		wait(seconds * 0.45 + 0.15)
		stalker.Visible = false
		stalker.Outline.Enabled = false
		hush(sound("Whoosh", 0.8), 1.5)
		for p, c in skin do
			TweenService:Create(p, TweenInfo.new(0.9), { Color = c }):Play()
		end
		wait(0.9)
		for p in skin do
			p.Material = Enum.Material.SmoothPlastic
		end

		-- 6. free ------------------------------------------------------------------------------------------------------
		local song = sound("LabMusic", 1, 1.12)
		began = os.clock()
		table.insert(tasks, function()
			local t = os.clock() - began
			local k = smooth((t - 1.4) / 1.8)
			freed.CF = freed:Stand(at(19.6 - 4.2 * k, 0), yawOut + math.pi)
			freed.Gait = if k > 0.02 and k < 0.98 then 0.6 else 0
			-- shakes its head, then looks at you and bows
			local wag = if t < 1.2 then math.sin(t * 16) * 0.3 * (1 - t / 1.2) else 0
			local bow = smooth((t - 3) / 1.2)
			freed.HeadYaw = wag
			freed.NeckPitch = -0.35 * (1 - smooth(t / 1.2)) - 0.55 * bow
			freed.HeadPitch = -0.3 * (1 - smooth(t / 1.2)) - 0.1 * bow
			freed.Lean = 0.16 * bow
		end)
		shot(function(t)
			return CFrame.lookAt(at(9 + t * 0.25, 10.5, 4.6), at(13, 0, 4.4)), 54 - t * 1.6
		end)
		overlay:Caption("It was cursed the whole time.", "You set it free!", 3.4)
		wait(3.2)
		sound("DinoCall", 0.45, 1.5)
		wait(2.2)
		-- 6b. it goes home, into the sun
		table.remove(tasks)
		began = os.clock()
		table.insert(tasks, function()
			local t = os.clock() - began
			local turn = smooth(t / 1.1) * math.pi
			local out = 15.4 + math.max(0, t - 0.9) * 7.5
			freed.CF = freed:Stand(at(out, 0), yawOut + math.pi + turn)
			freed.Gait = 0.9
			freed.Lean, freed.NeckPitch, freed.HeadPitch, freed.HeadYaw = 0, 0.12, 0, 0
		end)
		if me then
			me:ClearPoses(3)
		end
		shot(function(t)
			return CFrame.lookAt(at(4.4 - t * 0.12, 3.4, 4.6 + t * 0.35), at(26, 0, 5.4)), 56
		end)
		wait(3.6)
		sound("DinoCall", 0.6, 1.3)
		wait(1.4)

		-- 7. but -----------------------------------------------------------------------------------------------------------
		overlay:Fade(1, 0.5)
		hush(song, 0.7)
		wait(0.7)
		table.clear(tasks)
		freed.Visible = false
		-- (nothing but black, and eyes)
		local gui = Instance.new("ScreenGui")
		gui.Name, gui.IgnoreGuiInset, gui.ResetOnSpawn = "PH_FinaleEyes", true, false
		gui.DisplayOrder = overlay.Gui.DisplayOrder - 1
		local night = Instance.new("Frame")
		night.Size, night.BackgroundColor3, night.BorderSizePixel = UDim2.fromScale(1, 1), Color3.new(0, 0, 0), 0
		night.Parent = gui
		eyesGui = gui
		local function lid(x: number, y: number, w: number, tiltBy: number, glass: number): Frame
			local e = Instance.new("Frame")
			e.AnchorPoint, e.Position = Vector2.new(0.5, 0.5), UDim2.new(0.5, 0, 0.5, 0) + UDim2.fromScale(x, y)
			e.Size, e.SizeConstraint = UDim2.fromScale(w, 0), Enum.SizeConstraint.RelativeYY
			e.BackgroundColor3, e.BackgroundTransparency, e.BorderSizePixel, e.Rotation = RED, glass, 0, tiltBy
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(if glass > 0 then 0.5 else 0.2, 0)
			c.Parent = e
			e.Parent = night
			return e
		end
		local eyes = {}
		for i, e in { { 0, 0, 1 }, { -0.2, 0.05, 0.75 }, { 0.19, -0.03, 0.6 }, { -0.36, -0.1, 0.55 }, { 0.35, 0.11, 0.8 }, { 0.09, 0.2, 0.5 }, { -0.1, -0.2, 0.45 }, { 0.43, -0.17, 0.4 }, { -0.44, 0.19, 0.6 }, { 0.24, 0.27, 0.35 }, { -0.27, 0.26, 0.4 } } do
			for _, s in { -1, 1 } do
				local x = e[1] + s * 0.028 * e[3]
				local late = if i == 1 then 0.5 else 1.65 + i * 0.1
				table.insert(eyes, { lid(x, e[2], 0.12 * e[3], -s * 14, 0.82), late, 0.085 * e[3] })
				table.insert(eyes, { lid(x, e[2], 0.06 * e[3], -s * 14, 0), late, 0.026 * e[3] })
			end
		end
		began = os.clock()
		table.insert(tasks, function()
			local t = os.clock() - began
			night.Size = UDim2.fromScale(1 + t * 0.05, 1 + t * 0.05)
			night.Position = UDim2.fromScale(-t * 0.025, -t * 0.025)
			for _, e in eyes do
				e[1].Size = UDim2.fromScale(e[1].Size.X.Scale, e[3] * smooth((t - e[2]) / 0.2))
				e[1].Visible = t > e[2]
			end
		end)
		gui.Parent = player.PlayerGui
		overlay:Fade(0, 0.2)
		sound("Presence", 1, 0.7)
		wait(1.7)
		sound("TrailerHit", 0.9)
		overlay:Caption("But there are more of them...", "", 1.6)
		wait(2.6)
	end)
	if not ok and err ~= SKIP then
		warn("[PRIMAL HOUR] finale failed:", err)
	end

	overlay:Fade(1, 0.3)
	task.wait(0.34)
	overlay:Caption("", "", 0)
	step:Disconnect()
	RunService:UnbindFromRenderStep("PH_Finale")
	RunService:UnbindFromRenderStep("PH_FinaleHide")
	LightingController.Cycle = nil
	burn(true)
	for _, p in hidden do
		if p.Parent then
			p.LocalTransparencyModifier = 0
		end
	end
	for _, p in Players:GetPlayers() do
		for _, d in if p.Character then p.Character:GetDescendants() else {} do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = 0
			end
		end
	end
	for d, was in held do
		d.Transparency = was
	end
	for _, h in inks do
		h.Enabled = true
	end
	for _, a in actors do
		pcall(function()
			a:Destroy()
		end)
	end
	folder:Destroy()
	if eyesGui then
		eyesGui:Destroy()
	end
	for _, s in playing do
		hush(s, 0.6)
	end
	table.clear(playing)
	GuiService.TouchControlsEnabled = true
	overlay:SetWhite(0, 0)
	State.Set("Cinematic", false)
	workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	overlay:Bars(false, 0.3)
	overlay:Fade(0, 0.5)
	task.delay(0.6, function()
		overlay:Destroy()
	end)
end

return RunFinale
