-- BossFx: client visuals + sounds for BossPowers (server). Telegraphs (red warnings on the
-- ground that fill up until the hit lands), blasts, burning / toxic pools, jumpable
-- shockwave rings, falling boulders, and the power-name banner.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Modules.Net)

local Controllers = script.Parent
local Vfx = require(Controllers.Vfx)
local T = require(ReplicatedStorage.Shared.Config.VfxTextures)
local UIKit = require(Controllers.Parent.UI.UIKit)
local Theme = UIKit.Theme

local player = Players.LocalPlayer

local BossFx = {}

local function camNear(pos: Vector3, range: number): boolean
	local cam = workspace.CurrentCamera
	return cam ~= nil and (cam.CFrame.Position - pos).Magnitude < range
end

local function sfx(name: string, at: Vector3?, vol: number?, pitch: number?)
	require(Controllers.SfxController).Fx(name, at, vol or 1, pitch or 1, 400)
end

local function fx(props): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = workspace.CurrentCamera
	return p
end

local function disc(pos: Vector3, radius: number, color: Color3, transparency: number, lift: number?): BasePart
	return fx({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, radius * 2, radius * 2), CFrame = CFrame.new(pos + Vector3.new(0, lift or 0.25, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = color, Transparency = transparency })
end

-- Telegraphs -------------------------------------------------------------------------------------------

local function circleTelegraph(pos: Vector3, radius: number, duration: number, color: Color3, light: boolean?)
	local outer = disc(pos, radius, color, 0.75, 0.2)
	-- a glowing rim (sprite ring lying on the ground) instead of a flat neon edge
	local gp, gn = Vfx.Ground(pos + Vector3.new(0, 3, 0), 8)
	Vfx.Decal(gp or pos, gn, { Texture = T.Ring, Size = radius * 2.25, Color = color, Glow = true, Brightness = 2.5, Life = duration + 0.05, FadeAt = 0.97 })
	-- warning motes rising off the danger zone (not for creature moves: there are many of those, keep phones fast)
	if radius <= 30 and not light then
		local a = Vfx.AttachAt(pos + Vector3.new(0, 0.4, 0))
		local motes = Vfx.Loop("RisingGlints", a, math.clamp(radius, 4, 18), { Color = color:Lerp(Color3.new(1, 1, 1), 0.3), Scale = 0.6, Spread = 80, Props = { Speed = NumberRange.new(radius * 0.5, radius * 1.1), Drag = 3 } })
		task.delay(duration, function()
			Vfx.StopLoop(motes)
			Vfx.Reap(a, 1.5)
		end)
	end
	local fill = disc(pos, 0.5, color, 0.45, 0.3)
	TweenService:Create(fill, TweenInfo.new(duration, Enum.EasingStyle.Linear), { Size = Vector3.new(0.2, radius * 2, radius * 2) }):Play()
	-- pulse faster as it's about to land
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < duration and outer.Parent do
			local k = (os.clock() - t0) / duration
			outer.Transparency = 0.75 - math.abs(math.sin(os.clock() * (6 + k * 18))) * 0.25
			task.wait()
		end
	end)
	Debris:AddItem(outer, duration + 0.05)
	Debris:AddItem(fill, duration + 0.05)
end

local function lineTelegraph(pos: Vector3, dir: Vector3, length: number, width: number, duration: number, color: Color3)
	local cf = CFrame.lookAt(pos, pos + dir) * CFrame.new(0, 0.25, -length / 2)
	local base = fx({ Size = Vector3.new(width, 0.2, length), CFrame = cf, Color = color, Transparency = 0.7 })
	local fill = fx({ Size = Vector3.new(width, 0.25, 0.5), CFrame = CFrame.lookAt(pos, pos + dir) * CFrame.new(0, 0.3, -0.25), Color = color, Transparency = 0.4 })
	TweenService:Create(fill, TweenInfo.new(duration, Enum.EasingStyle.Linear), { Size = Vector3.new(width, 0.25, length), CFrame = cf * CFrame.new(0, 0.05, 0) }):Play()
	Debris:AddItem(base, duration + 0.05)
	Debris:AddItem(fill, duration + 0.05)
end

-- v137 tracked warnings: they slide after a player (Follow = their character, capped at Speed studs/s)
-- until the server says they locked (BossTelegraphLock, with the exact spot), then stop, flash and ping:
-- that's the "get out NOW" moment.
local tracked: { [number]: (pos: Vector3, data: any) -> () } = {}

local function followGround(char: any, offset: Vector3): Vector3?
	local hrp = typeof(char) == "Instance" and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return nil
	end
	local p = hrp.Position + offset
	local gp = Vfx.Ground(p + Vector3.new(0, 2, 0), 16)
	return gp or (p - Vector3.new(0, 3, 0))
end

local function lockFlash(pos: Vector3, radius: number, color: Color3, left: number, quiet: boolean)
	local gp, gn = Vfx.Ground(pos + Vector3.new(0, 3, 0), 8)
	Vfx.Decal(gp or pos, gn, { Texture = T.Ring, Size = radius * 2.3, Color = color:Lerp(Color3.new(1, 1, 1), 0.35), Glow = true, Brightness = 3, Life = math.max(left, 0.1) + 0.05, FadeAt = 0.97 })
	if camNear(pos, if quiet then 200 else 400) then
		sfx("TrackLock", pos, if quiet then 0.55 else 0.8, 1)
	end
end

local function trackedCircle(pos: Vector3, radius: number, duration: number, color: Color3, data: any)
	local id = tonumber(data.Track) or 0
	local offset = if typeof(data.Offset) == "Vector3" then data.Offset else Vector3.zero
	local speed = tonumber(data.Speed) or 40
	local quiet = data.Quiet == true
	local outer = disc(pos, radius, color, 0.72, 0.2)
	local fill = disc(pos, 0.5, color, 0.45, 0.3)
	local cur = pos
	local locked = false
	local t0 = os.clock()
	local last = t0
	local rot = CFrame.Angles(0, 0, math.rad(90))
	local function place(p: Vector3)
		outer.CFrame = CFrame.new(p + Vector3.new(0, 0.2, 0)) * rot
		fill.CFrame = CFrame.new(p + Vector3.new(0, 0.3, 0)) * rot
	end
	tracked[id] = function(p: Vector3)
		if locked then
			return
		end
		locked = true
		cur = p
		place(p)
		outer.Transparency = 0.55
		lockFlash(p, radius, color, duration - (os.clock() - t0), quiet)
	end
	Vfx.Animate(duration, function(k)
		local t = os.clock()
		local dt = t - last
		last = t
		local w = math.max(radius * 2 * k, 0.5)
		fill.Size = Vector3.new(0.2, w, w)
		if not locked then
			-- (holds still once the lock time is up, until the server's exact spot arrives)
			if workspace:GetServerTimeNow() < (tonumber(data.LockAt) or 0) then
				local want = followGround(data.Follow, offset)
				if want then
					local v = want - cur
					local step = speed * dt
					cur = if v.Magnitude <= step then want else cur + v.Unit * step
				end
			end
			outer.Transparency = 0.72 - math.abs(math.sin(t * 7)) * 0.12
			place(cur)
		else
			outer.Transparency = 0.5 - math.abs(math.sin(t * (12 + k * 16))) * 0.2
		end
	end, function()
		tracked[id] = nil
		outer:Destroy()
		fill:Destroy()
	end)
end

local function trackedLine(pos: Vector3, data: any, duration: number, color: Color3)
	local id = tonumber(data.Track) or 0
	local width = tonumber(data.Width) or 10
	local speed = tonumber(data.Speed) or 40
	local over, minL, maxL = tonumber(data.Over) or 12, tonumber(data.MinLength) or 16, tonumber(data.MaxLength) or 80
	local dir = if typeof(data.Direction) == "Vector3" and data.Direction.Magnitude > 0.1 then data.Direction.Unit else Vector3.zAxis
	local len = tonumber(data.Length) or 40
	local aim = pos + dir * math.max(len - over, 1)
	local base = fx({ Size = Vector3.new(width, 0.2, len), Color = color, Transparency = 0.7 })
	local fill = fx({ Size = Vector3.new(width, 0.25, 0.5), Color = color, Transparency = 0.4 })
	local locked = false
	local t0 = os.clock()
	local last = t0
	tracked[id] = function(_p: Vector3, d: any)
		if locked then
			return
		end
		locked = true
		if typeof(d.Direction) == "Vector3" and d.Direction.Magnitude > 0.1 then
			dir = d.Direction.Unit
		end
		len = tonumber(d.Length) or len
		base.Transparency = 0.55
		if camNear(pos, if data.Quiet then 200 else 400) then
			sfx("TrackLock", pos, if data.Quiet then 0.55 else 0.8, 1)
		end
	end
	Vfx.Animate(duration, function(k)
		local t = os.clock()
		local dt = t - last
		last = t
		if not locked and workspace:GetServerTimeNow() < (tonumber(data.LockAt) or 0) then
			local want = followGround(data.Follow, Vector3.zero)
			if want then
				local v = Vector3.new(want.X - aim.X, 0, want.Z - aim.Z)
				local step = speed * dt
				aim = if v.Magnitude <= step then want else aim + v.Unit * step
				local f = Vector3.new(aim.X - pos.X, 0, aim.Z - pos.Z)
				if f.Magnitude > 0.5 then
					dir = f.Unit
				end
				len = math.clamp(f.Magnitude + over, minL, maxL)
			end
		end
		local cf = CFrame.lookAt(pos, pos + dir)
		base.Size = Vector3.new(width, 0.2, len)
		base.CFrame = cf * CFrame.new(0, 0.25, -len / 2)
		local fl = math.max(len * k, 0.5)
		fill.Size = Vector3.new(width, 0.25, fl)
		fill.CFrame = cf * CFrame.new(0, 0.3, -fl / 2)
		if locked then
			base.Transparency = 0.5 - math.abs(math.sin(t * 16)) * 0.2
		end
	end, function()
		tracked[id] = nil
		base:Destroy()
		fill:Destroy()
	end)
end

local function ringsTelegraph(pos: Vector3, radius: number, duration: number, color: Color3)
	for i = 1, 3 do
		local r = radius * i / 3
		local ring = disc(pos, r, color, 0.8, 0.15 + i * 0.02)
		Debris:AddItem(ring, duration)
	end
	circleTelegraph(pos, 12, duration, color)
end

-- Impacts ---------------------------------------------------------------------------------------------

local function blast(pos: Vector3, radius: number, color: Color3)
	if not camNear(pos, 500) then
		return
	end
	-- orange = a real fireball; red / toxic / shadow = a tinted magic blast of the same shape
	local fire = color.R > 0.9 and color.G > 0.35 and color.G < 0.6 and color.B < 0.2
	Vfx.Explosion(pos + Vector3.new(0, 1, 0), { Radius = radius, Color = if fire then nil else color, Shake = 0.35 })
	if not fire then
		Vfx.Emit("Wisps", pos + Vector3.new(0, 1, 0), 8, { Color = color, Scale = radius / 6, Spread = 180 })
	end
	sfx("Explosion", pos, 0.9, 0.8 + math.random() * 0.2)
end

local function pool(pos: Vector3, radius: number, duration: number, color: Color3)
	local fire = color.R > 0.9 and color.G > 0.35 and color.G < 0.6 and color.B < 0.2
	-- a faint disc keeps the danger area readable from any angle
	local d = disc(pos, radius, color, 0.82, 0.15)
	task.delay(duration, function()
		TweenService:Create(d, TweenInfo.new(0.6), { Transparency = 1 }):Play()
	end)
	Debris:AddItem(d, duration + 1)
	if fire then
		Vfx.FireArea(pos, radius, duration)
	else
		-- bubbling toxic / shadow goo: glowing puddle, popping bubbles and rising fumes
		local gp, gn = Vfx.Ground(pos + Vector3.new(0, 3, 0), 8)
		local at = gp or pos
		Vfx.Decal(at, gn, { Texture = T.Splash, Size = radius * 2.3, Color = color:Lerp(Color3.new(0, 0, 0), 0.35), Alpha = 0.1, Life = duration + 0.6, FadeAt = 0.85, Grow = 0.35 })
		Vfx.Decal(at, gn, { Texture = T.Glow, Size = radius * 2.5, Color = color, Glow = true, Brightness = 1.4, Alpha = 0.3, Life = duration + 0.6, FadeAt = 0.85 })
		local spots = math.clamp(math.floor(radius / 2.5), 2, 6)
		for i = 1, spots do
			local ang = i / spots * math.pi * 2 + math.random()
			local rr = if i == 1 then 0 else radius * (0.3 + math.random() * 0.45)
			local a = Vfx.AttachAt(at + Vector3.new(math.cos(ang) * rr, 0.25, math.sin(ang) * rr))
			local bubbles = Vfx.Loop("Bubbles", a, 5, { Color = color, Scale = 2.4, Spread = 60, Props = { Speed = NumberRange.new(0.5, 2), LightEmission = 0.6, Acceleration = Vector3.new(0, 1, 0) } })
			local fumes = Vfx.Loop("SmokeLoop", a, 1.5, { Color = color:Lerp(Color3.new(0.2, 0.2, 0.2), 0.4), Size = 1.1, Props = { LightInfluence = 0.4 } })
			task.delay(duration, function()
				Vfx.StopLoop(bubbles)
				Vfx.StopLoop(fumes)
				Vfx.Reap(a, 3)
			end)
		end
		Vfx.Light(at + Vector3.new(0, 2, 0), color, 1.5, math.min(radius * 2, 40), duration)
	end
	sfx("FireBreath", pos, 0.5, 0.7)
end

local function shockwave(pos: Vector3, radius: number, speed: number, color: Color3)
	if not camNear(pos, 600) then
		return
	end
	local n = 32
	local blocks = {}
	for i = 1, n do
		local a = i / n * math.pi * 2
		local b = fx({ Size = Vector3.new(4, 2.4, 1.2), CFrame = CFrame.new(pos + Vector3.new(math.cos(a) * 2, 1.2, math.sin(a) * 2)) * CFrame.Angles(0, -a, 0), Color = color, Transparency = 0.2 })
		table.insert(blocks, { Part = b, A = a })
	end
	local duration = radius / speed
	-- the slam itself: dust ring, cracked ground, flying rock
	Vfx.Stomp(pos, { Radius = 14, Shake = 0.45 })
	task.spawn(function()
		local t0 = os.clock()
		local lastDust = 0
		while os.clock() - t0 < duration do
			local r = (os.clock() - t0) * speed
			for _, e in blocks do
				e.Part.CFrame = CFrame.new(pos + Vector3.new(math.cos(e.A) * r, 1.2, math.sin(e.A) * r)) * CFrame.Angles(0, -e.A + math.pi / 2, 0)
				e.Part.Size = Vector3.new(math.max(2, r * 2 * math.pi / n), 2.4, 1.2)
				e.Part.Transparency = 0.2 + (r / radius) * 0.6
			end
			-- the wave tears up dust as it rolls outward
			if os.clock() - lastDust > 0.09 and r > 3 then
				lastDust = os.clock()
				for i = 1, 6 do
					local a = (i + math.random()) / 6 * math.pi * 2
					Vfx.Emit("Dust", pos + Vector3.new(math.cos(a) * r, 0.6, math.sin(a) * r), 1, { Color = Color3.fromRGB(170, 150, 125), Scale = 0.9, Spread = 40 })
				end
			end
			task.wait()
		end
		for _, e in blocks do
			e.Part:Destroy()
		end
	end)
	sfx("Stomp", pos, 1.2, 0.6)
end

local function boulder(pos: Vector3)
	local rock = fx({ Size = Vector3.new(6, 5, 6), CFrame = CFrame.new(pos + Vector3.new(0, 70, 0)) * CFrame.Angles(math.random(), math.random(), 0), Color = Color3.fromRGB(110, 96, 80), Material = Enum.Material.Slate })
	rock.CFrame = CFrame.new(pos + Vector3.new(0, 18, 0)) * CFrame.Angles(math.random(), math.random(), 0)
	TweenService:Create(rock, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(pos + Vector3.new(0, 2.5, 0)) * CFrame.Angles(math.random(), math.random(), 0) }):Play()
	TweenService:Create(rock, TweenInfo.new(1.5, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 1), { Transparency = 1 }):Play()
	Debris:AddItem(rock, 2.6)
	task.delay(0.15, function()
		Vfx.Stomp(pos, { Radius = 9, Shake = 0.3 })
		Vfx.Emit("Debris", pos + Vector3.new(0, 1, 0), 10, { Color = Color3.fromRGB(110, 96, 80), Scale = 1.3, Spread = 70 })
	end)
	sfx("Stomp", pos, 1, 0.9)
end

-- v131 night-boss powers ---------------------------------------------------------------------------------
-- Everything here is a few anchored parts moved by one loop each, and gone in a second or two (phones).

local C = Color3.fromRGB
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = false

local function groundAt(pos: Vector3): Vector3
	local ignore = { workspace.CurrentCamera }
	local dinoFolder = workspace:FindFirstChild("Dinos")
	if dinoFolder then
		table.insert(ignore, dinoFolder)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	rayParams.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(pos + Vector3.new(0, 30, 0), Vector3.new(0, -90, 0), rayParams)
	return if hit then hit.Position else pos
end

local function solid(props): BasePart
	props.Material = props.Material or Enum.Material.SmoothPlastic
	return fx(props)
end

local CANDY_COLORS = { C(255, 70, 80), C(90, 220, 90), C(255, 210, 50), C(170, 90, 240), C(255, 140, 40), C(70, 170, 255) }
local function candyColor(): Color3
	return CANDY_COLORS[math.random(1, #CANDY_COLORS)]
end

-- Lobbed things (cannonballs, gumdrops, toy rockets, icicles, meteors, anchors, thorns, sprinkles):
-- a few parts and an offset each; `Orient` = point along the flight, otherwise they tumble.
local function projectileParts(style: string, color: Color3): ({ { any } }, boolean, string?)
	if style == "Cannonball" then
		return { { solid({ Shape = Enum.PartType.Ball, Size = Vector3.one * 3.2, Color = C(40, 40, 46) }), CFrame.identity } }, false, "Smoke"
	elseif style == "Gumdrop" then
		local c = candyColor()
		return {
			{ solid({ Size = Vector3.new(3.4, 2.2, 3.4), Color = c }), CFrame.identity },
			{ solid({ Size = Vector3.new(2.2, 1.2, 2.2), Color = c:Lerp(Color3.new(1, 1, 1), 0.25) }), CFrame.new(0, 1.6, 0) },
		}, false, nil
	elseif style == "Rocket" then
		return {
			{ solid({ Size = Vector3.new(1.4, 1.4, 4.6), Color = C(240, 70, 50) }), CFrame.identity },
			{ solid({ Size = Vector3.new(1, 1, 1.2), Color = C(255, 255, 255) }), CFrame.new(0, 0, -2.8) },
			{ solid({ Size = Vector3.new(3, 0.3, 1.2), Color = C(255, 210, 50) }), CFrame.new(0, 0, 2) },
			{ solid({ Size = Vector3.new(0.3, 3, 1.2), Color = C(255, 210, 50) }), CFrame.new(0, 0, 2) },
		}, true, "Fire"
	elseif style == "Icicle" then
		return {
			{ solid({ Size = Vector3.new(1.3, 1.3, 4.6), Color = C(170, 225, 255), Material = Enum.Material.Glass, Transparency = 0.15 }), CFrame.identity },
			{ solid({ Size = Vector3.new(0.7, 0.7, 1.6), Color = C(240, 250, 255), Material = Enum.Material.Glass }), CFrame.new(0, 0, -3) },
		}, true, "Glints"
	elseif style == "Meteor" then
		return {
			{ solid({ Size = Vector3.new(4, 3.6, 4), Color = C(70, 50, 44), Material = Enum.Material.Slate }), CFrame.identity },
			{ fx({ Size = Vector3.new(2.2, 2.2, 2.2), Color = C(255, 130, 30) }), CFrame.new(0.9, 0.9, 0.9) },
		}, false, "Fire"
	elseif style == "Anchor" then
		local iron = C(70, 76, 88)
		return {
			{ solid({ Size = Vector3.new(0.9, 6, 0.9), Color = iron, Material = Enum.Material.Metal }), CFrame.identity },
			{ solid({ Size = Vector3.new(3.6, 0.7, 0.7), Color = iron, Material = Enum.Material.Metal }), CFrame.new(0, 2.3, 0) },
			{ solid({ Size = Vector3.new(5.2, 0.9, 0.9), Color = iron, Material = Enum.Material.Metal }), CFrame.new(0, -2.8, 0) },
			{ fx({ Size = Vector3.new(1.6, 1.6, 0.5), Color = color }), CFrame.new(0, 3.4, 0) },
		}, false, "Glow"
	elseif style == "Thorn" then
		return {
			{ solid({ Size = Vector3.new(1.1, 1.1, 3.4), Color = C(60, 140, 50) }), CFrame.identity },
			{ solid({ Size = Vector3.new(0.6, 0.6, 1.4), Color = C(230, 220, 160) }), CFrame.new(0, 0, -2.3) },
		}, true, nil
	elseif style == "Bone" then
		-- v180 (survival bosses): a big bone, a tombstone and a falling star
		local bone = C(236, 226, 202)
		return {
			{ solid({ Size = Vector3.new(0.9, 4, 0.9), Color = bone }), CFrame.identity },
			{ solid({ Size = Vector3.new(2, 0.9, 1.1), Color = bone }), CFrame.new(0, 2.2, 0) },
			{ solid({ Size = Vector3.new(2, 0.9, 1.1), Color = bone }), CFrame.new(0, -2.2, 0) },
		}, false, "Glow"
	elseif style == "Tomb" then
		local stone = C(96, 104, 122)
		return {
			{ solid({ Size = Vector3.new(3, 3.6, 1), Color = stone, Material = Enum.Material.Slate }), CFrame.identity },
			{ solid({ Size = Vector3.new(2, 0.8, 1), Color = stone, Material = Enum.Material.Slate }), CFrame.new(0, 2.2, 0) },
			{ fx({ Size = Vector3.new(0.4, 2.2, 1.1), Color = color }), CFrame.identity },
			{ fx({ Size = Vector3.new(1.4, 0.4, 1.1), Color = color }), CFrame.new(0, 0.5, 0) },
		}, false, "Glow"
	elseif style == "Star" then
		return {
			{ fx({ Size = Vector3.new(1.4, 1.4, 4), Color = color }), CFrame.identity },
			{ fx({ Size = Vector3.new(3.2, 0.8, 0.8), Color = color }), CFrame.new(0, 0, -0.6) },
			{ fx({ Size = Vector3.new(0.8, 3.2, 0.8), Color = color }), CFrame.new(0, 0, -0.6) },
		}, true, "Fire"
	elseif style == "Sprinkle" then
		return { { solid({ Size = Vector3.new(0.7, 0.7, 2.6), Color = candyColor() }), CFrame.identity } }, false, nil
	elseif style == "Snowball" then
		-- v135 the Yeti's snowballs: a chunky white ball with a lumpy cap
		return {
			{ solid({ Shape = Enum.PartType.Ball, Size = Vector3.one * 3, Color = C(240, 248, 255), Material = Enum.Material.Snow }), CFrame.identity },
			{ solid({ Size = Vector3.new(1.8, 1.2, 1.8), Color = C(225, 238, 250), Material = Enum.Material.Snow }), CFrame.new(0.5, 1.1, 0.3) },
		}, false, "Glints"
	elseif style == "Ember" then
		-- v137 the Ember Hog's sneeze: a small glowing coal with a fire trail
		return {
			{ fx({ Size = Vector3.one * 1.6, Color = C(255, 140, 40) }), CFrame.identity },
			{ solid({ Size = Vector3.one * 1.1, Color = C(60, 40, 36), Material = Enum.Material.Slate }), CFrame.new(0.5, 0.4, 0.3) },
		}, false, "Fire"
	end
	return { { fx({ Shape = Enum.PartType.Ball, Size = Vector3.one * 2.5, Color = color }), CFrame.identity } }, false, nil
end

local function volley(from: Vector3, spots: { any }, t: number, style: string, color: Color3)
	for _, to in spots do
		if typeof(to) == "Vector3" and camNear(to, 450) then
			local parts, orient, trail = projectileParts(style, color)
			local lead = parts[1][1] :: BasePart
			local att
			if trail then
				att = Instance.new("Attachment")
				att.Parent = lead
				if trail == "Fire" then
					Vfx.Loop("FlameLoop", att, 30, { Size = 1.2, Props = { LockedToPart = false, Speed = NumberRange.new(0.5, 1.5), Lifetime = NumberRange.new(0.25, 0.4) } })
				elseif trail == "Smoke" then
					Vfx.Loop("SmokeLoop", att, 14, { Size = 0.7, Props = { Lifetime = NumberRange.new(0.5, 0.9) } })
				elseif trail == "Glints" then
					Vfx.Loop("RisingGlints", att, 14, { Color = color, Scale = 0.5 })
				else
					Vfx.Loop("HeadGlow", att, 30, { Color = Vfx.Hot(color, 0.5), Size = 1.2 })
				end
			end
			local arc = math.clamp((to - from).Magnitude * 0.35, 8, 40)
			local spinAxis = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5).Unit
			local last = from
			Vfx.Animate(t, function(k)
				local pos = from:Lerp(to, k) + Vector3.new(0, arc * 4 * k * (1 - k), 0)
				local cf
				if orient and (pos - last).Magnitude > 0.01 then
					cf = CFrame.lookAt(pos, pos + (pos - last))
				else
					cf = CFrame.new(pos) * CFrame.fromAxisAngle(spinAxis, k * 9)
				end
				last = pos
				for _, e in parts do
					(e[1] :: BasePart).CFrame = cf * e[2]
				end
			end, function()
				for _, e in parts do
					(e[1] :: BasePart):Destroy()
				end
			end)
		end
	end
	sfx("Throw", from, 0.8, 0.7)
end

-- Rolling things (logs, snowballs, marbles, jawbreakers) and a tidal wave wall, along their lines.
local function rollers(from: Vector3, dirs: { any }, length: number, speed: number, width: number, style: string, color: Color3)
	if not camNear(from, 500) then
		return
	end
	local dur = length / speed
	for _, dir in dirs do
		if typeof(dir) == "Vector3" and dir.Magnitude > 0.1 then
			dir = Vector3.new(dir.X, 0, dir.Z).Unit
			local parts: { { any } } = {}
			local r -- rolling radius
			if style == "Log" then
				r = 2.2
				local len = math.max(6, width * 0.9)
				table.insert(parts, { solid({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(len, r * 2, r * 2), Color = C(120, 82, 50), Material = Enum.Material.Wood }), CFrame.identity })
				table.insert(parts, { solid({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, r * 1.7, r * 1.7), Color = C(220, 180, 120) }), CFrame.new(len / 2, 0, 0) })
				table.insert(parts, { solid({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, r * 1.7, r * 1.7), Color = C(220, 180, 120) }), CFrame.new(-len / 2, 0, 0) })
				table.insert(parts, { solid({ Size = Vector3.new(1.2, 2.4, 1.2), Color = C(80, 160, 60) }), CFrame.new(len * 0.2, r, 0) })
			elseif style == "Wave" then
				r = 0
				table.insert(parts, { solid({ Size = Vector3.new(width, 9, 4), Color = color, Material = Enum.Material.Glass, Transparency = 0.35 }), CFrame.new(0, 4.5, 0) })
				table.insert(parts, { solid({ Size = Vector3.new(width + 1, 1.6, 5), Color = C(240, 250, 255), Transparency = 0.2 }), CFrame.new(0, 9.4, -0.6) })
			elseif style == "Snowball" then
				r = 2.2
				table.insert(parts, { solid({ Shape = Enum.PartType.Ball, Size = Vector3.one * 4.4, Color = C(245, 250, 255) }), CFrame.identity })
			elseif style == "Jawbreaker" then
				r = width * 0.42
				local c = candyColor()
				table.insert(parts, { solid({ Shape = Enum.PartType.Ball, Size = Vector3.one * r * 2, Color = c }), CFrame.identity })
				table.insert(parts, { solid({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(r * 0.5, r * 2.06, r * 2.06), Color = Color3.new(1, 1, 1) }), CFrame.identity })
			elseif style == "Boulder" then
				-- v137 the Ankylosaurus bats a chunky blocky boulder
				r = width * 0.42
				local rock = C(120, 112, 104)
				table.insert(parts, { solid({ Size = Vector3.one * r * 1.8, Color = rock, Material = Enum.Material.Slate }), CFrame.identity })
				table.insert(parts, { solid({ Size = Vector3.one * r * 1.3, Color = rock:Lerp(Color3.new(1, 1, 1), 0.15), Material = Enum.Material.Slate }), CFrame.new(r * 0.45, r * 0.4, 0) * CFrame.Angles(0.4, 0.6, 0) })
				table.insert(parts, { solid({ Size = Vector3.one * r * 1.1, Color = rock:Lerp(Color3.new(0, 0, 0), 0.2), Material = Enum.Material.Slate }), CFrame.new(-r * 0.4, -r * 0.3, r * 0.3) * CFrame.Angles(0.7, 0.2, 0.5) })
			elseif style == "Keg" then
				-- v137 the Bone Buccaneer's rolling powder keg (blows up at the end: CreatureMoves)
				r = 1.9
				table.insert(parts, { solid({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(3.6, r * 2, r * 2), Color = C(140, 90, 50), Material = Enum.Material.Wood }), CFrame.identity })
				table.insert(parts, { solid({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, r * 2.1, r * 2.1), Color = C(70, 70, 76), Material = Enum.Material.Metal }), CFrame.new(1.2, 0, 0) })
				table.insert(parts, { solid({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, r * 2.1, r * 2.1), Color = C(70, 70, 76), Material = Enum.Material.Metal }), CFrame.new(-1.2, 0, 0) })
				table.insert(parts, { fx({ Size = Vector3.new(0.4, 0.4, 0.4), Color = C(255, 180, 60) }), CFrame.new(1.9, 0.3, 0) })
			else -- Marble
				r = width * 0.4
				local c = candyColor()
				table.insert(parts, { solid({ Shape = Enum.PartType.Ball, Size = Vector3.one * r * 2, Color = c, Material = Enum.Material.Glass, Transparency = 0.25 }), CFrame.identity })
				table.insert(parts, { fx({ Shape = Enum.PartType.Ball, Size = Vector3.one * r, Color = c:Lerp(Color3.new(1, 1, 1), 0.4) }), CFrame.identity })
			end
			local face = CFrame.lookAt(Vector3.zero, dir)
			local y = from.Y
			local frame = 0
			Vfx.Animate(dur, function(k)
				local d = length * k
				local p = from + dir * d
				frame += 1
				if frame % 2 == 1 then
					y = groundAt(p).Y
				end
				local cf
				if style == "Wave" then
					local rise = math.min(1, k * 6) * math.min(1, (1 - k) * 4)
					cf = CFrame.new(p.X, y - 9 * (1 - rise), p.Z) * face
				elseif style == "Snowball" then
					local grow = 1 + k * (width / 4.4 - 1)
					local rr = r * grow
					parts[1][1].Size = Vector3.one * rr * 2
					cf = CFrame.new(p.X, y + rr, p.Z) * face * CFrame.Angles(-d / rr, 0, 0)
				else
					cf = CFrame.new(p.X, y + r, p.Z) * face * CFrame.Angles(-d / math.max(r, 0.5), 0, 0)
				end
				for _, e in parts do
					(e[1] :: BasePart).CFrame = cf * e[2]
				end
			end, function()
				local endPos = from + dir * length
				if style == "Wave" then
					Vfx.Splash(endPos, 3, color)
				elseif style ~= "Log" then
					Vfx.Dust(endPos, nil, 2, 6)
				end
				for _, e in parts do
					(e[1] :: BasePart):Destroy()
				end
			end)
		end
	end
	sfx(if style == "Wave" then "Splash" else "Stomp", from, 0.9, 0.7)
end

-- Spikes erupting from the ground (ice, candy canes, obsidian, thorns): all driven by one loop.
type Spike = { Parts: { { any } }, Base: CFrame, Born: number, Height: number }
local spikes: { Spike } = {}
local spikeConn: RBXScriptConnection? = nil
local SPIKE_LIFE = 1.4

local function spikeLoop()
	if spikeConn then
		return
	end
	spikeConn = RunService.Heartbeat:Connect(function()
		local t = os.clock()
		for i = #spikes, 1, -1 do
			local s = spikes[i]
			local age = t - s.Born
			if age >= SPIKE_LIFE then
				for _, e in s.Parts do
					(e[1] :: BasePart):Destroy()
				end
				table.remove(spikes, i)
			else
				local k = if age < 0.12 then age / 0.12 elseif age > SPIKE_LIFE - 0.35 then (SPIKE_LIFE - age) / 0.35 else 1
				local cf = s.Base * CFrame.new(0, -s.Height * (1 - k), 0)
				for _, e in s.Parts do
					(e[1] :: BasePart).CFrame = cf * e[2]
				end
			end
		end
		if #spikes == 0 and spikeConn then
			spikeConn:Disconnect()
			spikeConn = nil
		end
	end)
end

local function spike(pos: Vector3, style: string, scale: number, tilt: CFrame?)
	local parts: { { any } } = {}
	local h
	if style == "Ice" then
		h = 8 * scale
		table.insert(parts, { solid({ Size = Vector3.new(2.8, 5.5, 2.8) * scale, Color = C(160, 220, 255), Material = Enum.Material.Glass, Transparency = 0.2 }), CFrame.new(0, 2.75 * scale, 0) })
		table.insert(parts, { solid({ Size = Vector3.new(1.5, 3, 1.5) * scale, Color = C(235, 248, 255), Material = Enum.Material.Glass, Transparency = 0.1 }), CFrame.new(0, 6.5 * scale, 0) })
	elseif style == "Candy" then
		h = 8 * scale
		table.insert(parts, { solid({ Size = Vector3.new(1.6, 3.6, 1.6) * scale, Color = C(255, 255, 255) }), CFrame.new(0, 1.8 * scale, 0) })
		table.insert(parts, { solid({ Size = Vector3.new(1.6, 3.4, 1.6) * scale, Color = C(255, 60, 80) }), CFrame.new(0, 5.3 * scale, 0) })
		table.insert(parts, { solid({ Size = Vector3.new(3.4, 1.4, 1.6) * scale, Color = C(255, 255, 255) }), CFrame.new(1 * scale, 7.6 * scale, 0) })
	elseif style == "Obsidian" then
		h = 7 * scale
		table.insert(parts, { solid({ Size = Vector3.new(2.6, 6.5, 2.6) * scale, Color = C(34, 28, 40), Material = Enum.Material.Glass }), CFrame.new(0, 3.25 * scale, 0) })
		table.insert(parts, { fx({ Size = Vector3.new(0.5, 4.5, 2.7) * scale, Color = C(255, 120, 30) }), CFrame.new(0, 2.6 * scale, 0) })
	elseif style == "Bone" then -- (v180) a rib out of the ground
		h = 8 * scale
		table.insert(parts, { solid({ Size = Vector3.new(1.8, 5, 1.8) * scale, Color = C(200, 184, 150) }), CFrame.new(0, 2.5 * scale, 0) })
		table.insert(parts, { solid({ Size = Vector3.new(1.1, 3.4, 1.1) * scale, Color = C(240, 230, 208) }), CFrame.new(0.5 * scale, 6 * scale, 0) * CFrame.Angles(0, 0, -0.3) })
	else -- Thorn
		h = 6.5 * scale
		table.insert(parts, { solid({ Size = Vector3.new(2.2, 4, 2.2) * scale, Color = C(90, 110, 50) }), CFrame.new(0, 2 * scale, 0) })
		table.insert(parts, { solid({ Size = Vector3.new(1.1, 3, 1.1) * scale, Color = C(70, 170, 60) }), CFrame.new(0, 5 * scale, 0) })
	end
	local base = CFrame.new(pos) * CFrame.Angles(0, math.random() * math.pi, 0) * (tilt or CFrame.Angles(math.rad(math.random(-12, 12)), 0, math.rad(math.random(-12, 12))))
	for _, e in parts do
		(e[1] :: BasePart).CFrame = base * CFrame.new(0, -h, 0) * e[2]
	end
	table.insert(spikes, { Parts = parts, Base = base, Born = os.clock(), Height = h })
	spikeLoop()
end

local function spikeLines(from: Vector3, dirs: { any }, length: number, step: number, interval: number, style: string)
	if not camNear(from, 500) then
		return
	end
	local n = math.floor(length / step)
	local stride = math.max(1, math.ceil(#dirs * n / 48)) -- at most ~48 spikes for the whole power
	task.spawn(function()
		for i = 2, n do
			if i % stride == 0 then
				for _, dir in dirs do
					if typeof(dir) == "Vector3" then
						spike(groundAt(from + dir * (i * step)), style, 0.9 + math.random() * 0.4)
					end
				end
				if i % (stride * 3) == 0 then
					sfx("Stomp", from + (dirs[1] :: Vector3) * (i * step), 0.5, 1.3)
				end
			end
			task.wait(interval)
		end
	end)
end

local function spikeBurst(pos: Vector3, radius: number, style: string)
	if not camNear(pos, 400) then
		return
	end
	spike(pos, style, 1.1)
	for i = 1, 6 do
		local a = i / 6 * math.pi * 2
		local at = groundAt(pos + Vector3.new(math.cos(a), 0, math.sin(a)) * radius * 0.65)
		spike(at, style, 0.8, CFrame.Angles(0, -a, 0) * CFrame.Angles(0, 0, math.rad(-25)))
	end
	Vfx.Dust(pos, nil, 1.5, 5)
end

local function vortex(pos: Vector3, radius: number, duration: number, color: Color3)
	if not camNear(pos, 450) then
		return
	end
	local gp, gn = Vfx.Ground(pos + Vector3.new(0, 3, 0), 8)
	local at = gp or pos
	local d1 = Vfx.Decal(at, gn, { Texture = T.Ring, Size = radius * 2, Color = color, Glow = true, Brightness = 1.6, Life = duration, FadeAt = 0.85 })
	local d2 = Vfx.Decal(at, gn, { Texture = T.Ring, Size = radius * 1.1, Color = color:Lerp(Color3.new(1, 1, 1), 0.3), Glow = true, Brightness = 2, Life = duration, FadeAt = 0.85 })
	local base = disc(at, radius, color, 0.7, 0.12)
	local r1 = if d1 then d1.CFrame.Rotation else CFrame.identity
	local r2 = if d2 then d2.CFrame.Rotation else CFrame.identity
	local p1 = if d1 then d1.Position else at
	local p2 = if d2 then d2.Position else at
	-- chunks of foam / debris spiralling in to the middle
	local bits = {}
	for i = 1, 8 do
		table.insert(bits, { Part = solid({ Size = Vector3.new(1.6, 0.6, 1.6), Color = color:Lerp(Color3.new(1, 1, 1), 0.6) }), A = i / 8 * math.pi * 2, R = radius * (0.4 + (i % 3) * 0.2) })
	end
	Vfx.Animate(duration, function(k)
		local t = k * duration
		if d1 and d1.Parent then
			d1.CFrame = CFrame.new(p1) * CFrame.Angles(0, t * 2.5, 0) * r1
		end
		if d2 and d2.Parent then
			d2.CFrame = CFrame.new(p2) * CFrame.Angles(0, -t * 4, 0) * r2
		end
		for _, b in bits do
			b.A += 0.12
			b.R -= radius * 0.006
			if b.R < 2 then
				b.R = radius * 0.95
			end
			b.Part.CFrame = CFrame.new(at + Vector3.new(math.cos(b.A) * b.R, 0.5, math.sin(b.A) * b.R)) * CFrame.Angles(0, -b.A, 0)
		end
	end, function()
		base:Destroy()
		for _, b in bits do
			b.Part:Destroy()
		end
	end)
	sfx("Splash", pos, 0.9, 0.6)
end

local function geyser(pos: Vector3, radius: number, style: string, color: Color3)
	if not camNear(pos, 450) then
		return
	end
	local lava = style == "Lava"
	if lava then
		Vfx.FireJet(pos, { Scale = 1.4, Duration = 0.8 })
	else
		Vfx.Splash(pos, 3, color)
	end
	local col = solid({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, radius * 1.3, radius * 1.3), Color = color, Material = if lava then Enum.Material.Neon else Enum.Material.Glass, Transparency = if lava then 0.1 else 0.3 })
	local cap = solid({ Shape = Enum.PartType.Ball, Size = Vector3.one * radius * 1.6, Color = if lava then C(255, 200, 80) else C(240, 250, 255), Material = Enum.Material.Neon, Transparency = 0.35 })
	Vfx.Animate(1.1, function(k)
		local h = 30 * math.sin(math.min(1, k * 1.4) * math.pi * 0.5) * (1 - math.max(0, k - 0.7) / 0.3)
		h = math.max(h, 0.5)
		col.Size = Vector3.new(h, radius * 1.3, radius * 1.3)
		col.CFrame = CFrame.new(pos + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
		cap.CFrame = CFrame.new(pos + Vector3.new(0, h, 0))
	end, function()
		col:Destroy()
		cap:Destroy()
	end)
	sfx(if lava then "GeyserErupt" else "GeyserSplash", pos, 1, 1)
end

local function jackInTheBox(pos: Vector3)
	if not camNear(pos, 400) then
		return
	end
	local box = solid({ Size = Vector3.new(5, 5, 5), Color = C(230, 60, 60) })
	local lid = solid({ Size = Vector3.new(5.4, 0.6, 5.4), Color = C(255, 210, 50) })
	local spring = solid({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 1.2, 1.2), Color = C(200, 200, 210), Material = Enum.Material.Metal })
	local head = solid({ Shape = Enum.PartType.Ball, Size = Vector3.one * 4, Color = C(255, 230, 190) })
	local hat = solid({ Size = Vector3.new(3, 2, 3), Color = C(70, 140, 255) })
	local yaw = CFrame.Angles(0, math.random() * math.pi * 2, 0)
	Vfx.Animate(1.6, function(k)
		local rise = math.min(1, k * 6) * (1 - math.max(0, k - 0.8) / 0.2)
		local base = CFrame.new(pos + Vector3.new(0, -5 + 5 * rise, 0)) * yaw
		box.CFrame = base * CFrame.new(0, 2.5, 0)
		local pop = if k < 0.12 then 0 else math.min(1, (k - 0.12) * 8)
		local bob = math.sin(k * 30) * 1.2 * (1 - k)
		local sh = 1 + 10 * pop + bob
		lid.CFrame = base * CFrame.new(-2.4 * pop, 5.3 + 1.8 * pop, 0) * CFrame.Angles(0, 0, math.rad(80 * pop))
		spring.Size = Vector3.new(sh, 1.2, 1.2)
		spring.CFrame = base * CFrame.new(0, 5 + sh / 2, 0) * CFrame.Angles(0, 0, math.rad(90))
		head.CFrame = base * CFrame.new(0, 5 + sh + 1.8, 0)
		hat.CFrame = base * CFrame.new(0, 5 + sh + 4.2, 0)
	end, function()
		for _, p in { box, lid, spring, head, hat } do
			p:Destroy()
		end
	end)
	task.delay(0.2, function()
		Vfx.Burst(pos + Vector3.new(0, 7, 0), { Color = C(255, 210, 50), Radius = 7 })
	end)
	sfx("GrenadeBounce", pos, 1, 0.8)
end

local function freezeChar(character: Model, duration: number)
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp or not camNear(hrp.Position, 400) then
		return
	end
	local block = solid({ Size = Vector3.new(5.5, 7.5, 5.5), Color = C(170, 225, 255), Material = Enum.Material.Glass, Transparency = 0.45 })
	local cap = solid({ Size = Vector3.new(4, 1, 4), Color = C(235, 248, 255), Material = Enum.Material.Glass, Transparency = 0.3 })
	Vfx.Animate(duration, function()
		if hrp.Parent then
			block.CFrame = CFrame.new(hrp.Position + Vector3.new(0, -0.3, 0))
			cap.CFrame = CFrame.new(hrp.Position + Vector3.new(0, 3.9, 0))
		end
	end, function()
		Vfx.Shatter(block.Position, { Color = C(170, 225, 255) })
		block:Destroy()
		cap:Destroy()
	end)
	sfx("AmberCrack", hrp.Position, 1, 1.2)
end

local slowToken = 0
local function slowMe(duration: number, mult: number, color: Color3)
	local MovementController = require(Controllers.MovementController)
	slowToken += 1
	local mine = slowToken
	if MovementController.SpeedMultiplier > mult or MovementController.SpeedMultiplier == 1 then
		MovementController.SpeedMultiplier = mult
	end
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if hrp and mine % 3 == 1 then
		Vfx.Emit("Glints", hrp.Position - Vector3.new(0, 2, 0), 4, { Color = color, Scale = 0.6 })
	end
	task.delay(duration, function()
		if slowToken == mine and MovementController.SpeedMultiplier == mult then
			MovementController.SpeedMultiplier = 1
		end
	end)
end

local function icePatch(pos: Vector3, radius: number, duration: number, color: Color3)
	local d = disc(pos, radius, color, 0.55, 0.15)
	d.Material = Enum.Material.Glass
	local gp, gn = Vfx.Ground(pos + Vector3.new(0, 3, 0), 8)
	Vfx.Decal(gp or pos, gn, { Texture = T.Glow, Size = radius * 2.4, Color = color, Glow = true, Brightness = 1.2, Alpha = 0.3, Life = duration + 0.5, FadeAt = 0.85 })
	task.delay(duration, function()
		TweenService:Create(d, TweenInfo.new(0.6), { Transparency = 1 }):Play()
	end)
	Debris:AddItem(d, duration + 1)
	Vfx.Sparkle(pos + Vector3.new(0, 1, 0), color, radius / 6, 8)
end

-- The Wind-Up Tyrant's key turns all the time (and spins like mad during WIND-UP RUSH).
local keyAngle: { [Model]: number } = {}
local keyMotor: { [Model]: Motor6D | false } = {}
local function spinKeys(dt: number)
	for _, m in CollectionService:GetTagged("NightBoss") do
		if m:IsA("Model") and m:GetAttribute("Boss") == "WindupTyrant" then
			local motor = keyMotor[m]
			if motor == nil then
				motor = false
				for _, j in m:GetDescendants() do -- (the key's part is also called WindKey: find the joint)
					if j:IsA("Motor6D") and j.Name == "WindKey" then
						motor = j
						break
					end
				end
				keyMotor[m] = motor
			end
			if motor then
				local fast = (workspace:GetServerTimeNow() - (m:GetAttribute("WindUpAt") or -100)) < 8
				local a = (keyAngle[m] or 0) + dt * (if fast then 16 else 2.2)
				keyAngle[m] = a
				motor.Transform = CFrame.Angles(0, a, 0)
			end
		end
	end
	for m in keyMotor do
		if not m.Parent then
			keyMotor[m] = nil
			keyAngle[m] = nil
		end
	end
end

-- Banner -------------------------------------------------------------------------------------------------

local banner: TextLabel? = nil
local function powerBanner(name: string, color: Color3)
	local gui = player.PlayerGui:FindFirstChild("PH_BossFx")
	if not gui then
		gui = Instance.new("ScreenGui")
		gui.Name = "PH_BossFx"
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 23
		gui.Parent = player.PlayerGui
	end
	if banner then
		banner:Destroy()
	end
	local l = UIKit.Label({ Text = name, FontFace = Theme.Display, TextSize = 34, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromOffset(600, 44), TextStrokeTransparency = 0.2, Parent = gui })
	banner = l
	l.TextSize = 48
	TweenService:Create(l, TweenInfo.new(0.2, Enum.EasingStyle.Back), { TextSize = 34 }):Play()
	task.delay(1.6, function()
		TweenService:Create(l, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
	Debris:AddItem(l, 2.1)
end

local function onItemFx(kind: string, pos: any, data: any)
	if typeof(pos) ~= "Vector3" then
		return
	end
	data = if type(data) == "table" then data else {}
	local color = if typeof(data.Color) == "Color3" then data.Color else Color3.fromRGB(255, 40, 30)
	if kind == "BossTelegraph" then
		if not camNear(pos, 500) then
			return
		end
		local duration = tonumber(data.Duration) or 1
		local quiet = data.Quiet == true -- v132: a regular creature's move (CreatureMoves)
		if data.Kind == "Circle" and tonumber(data.Track) then
			trackedCircle(pos, tonumber(data.Radius) or 8, duration, color, data) -- v137
		elseif data.Kind == "Line" and tonumber(data.Track) then
			trackedLine(pos, data, duration, color)
		elseif data.Kind == "Circle" then
			circleTelegraph(pos, tonumber(data.Radius) or 8, duration, color, quiet)
		elseif data.Kind == "Line" and typeof(data.Direction) == "Vector3" then
			lineTelegraph(pos, data.Direction, tonumber(data.Length) or 60, tonumber(data.Width) or 10, duration, color)
		elseif data.Kind == "Rings" then
			ringsTelegraph(pos, tonumber(data.Radius) or 60, duration, color)
		end
		if quiet then
			if camNear(pos, 220) then
				sfx("BossWarn", pos, 0.45, 1.35)
			end
		else
			sfx("BossWarn", pos, 0.8, 1)
		end
	elseif kind == "BossTelegraphLock" then
		local lock = tracked[tonumber(data.Track) or -1]
		if lock then
			lock(pos, data)
		end
	elseif kind == "BossBlast" then
		blast(pos, tonumber(data.Radius) or 10, color)
	elseif kind == "BossPatch" then
		if camNear(pos, 400) then
			if data.Style == "Ice" then
				icePatch(pos, tonumber(data.Radius) or 8, tonumber(data.Duration) or 5, color)
			else
				pool(pos, tonumber(data.Radius) or 8, tonumber(data.Duration) or 5, color)
			end
		end
	elseif kind == "BossShockwave" then
		shockwave(pos, tonumber(data.Radius) or 80, tonumber(data.Speed) or 45, color)
	elseif kind == "BossBoulder" then
		if camNear(pos, 400) then
			if data.Landed then
				Vfx.Stomp(pos, { Radius = 10, Shake = 0.35 })
				sfx("Stomp", pos, 1, 0.8)
			else
				boulder(pos)
			end
		end
	elseif kind == "BossVolley" then
		if type(data.Spots) == "table" then
			volley(pos, data.Spots, tonumber(data.Time) or 0.8, tostring(data.Style or ""), color)
		end
	elseif kind == "BossRoll" then
		if type(data.Dirs) == "table" then
			rollers(pos, data.Dirs, tonumber(data.Length) or 80, tonumber(data.Speed) or 40, tonumber(data.Size) or 8, tostring(data.Style or "Marble"), color)
		end
	elseif kind == "BossSpikes" then
		if type(data.Dirs) == "table" then
			spikeLines(pos, data.Dirs, tonumber(data.Length) or 60, tonumber(data.Step) or 6, tonumber(data.Interval) or 0.06, tostring(data.Style or "Ice"))
		end
	elseif kind == "BossSpikeBurst" then
		spikeBurst(pos, tonumber(data.Radius) or 8, tostring(data.Style or "Thorn"))
	elseif kind == "BossVortex" then
		vortex(pos, tonumber(data.Radius) or 30, tonumber(data.Duration) or 4, color)
	elseif kind == "BossGeyser" then
		geyser(pos, tonumber(data.Radius) or 8, tostring(data.Style or "Water"), color)
	elseif kind == "BossJack" then
		jackInTheBox(pos)
	elseif kind == "BossFreeze" then
		if typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
			freezeChar(data.Character, tonumber(data.Duration) or 2.5)
		end
	elseif kind == "BossSlow" then
		slowMe(tonumber(data.Duration) or 1, tonumber(data.Multiplier) or 0.5, color)
	elseif kind == "BossPower" then
		if camNear(pos, 300) and type(data.Name) == "string" then
			powerBanner(data.Name, color)
			sfx("BossPower", nil, 0.9, if data.Name == "ENRAGED" then 0.8 else 1)
		end
	end
end

function BossFx.Init()
	Net.Get("ItemFx").OnClientEvent:Connect(onItemFx)
	RunService.Heartbeat:Connect(spinKeys)
end

return BossFx
