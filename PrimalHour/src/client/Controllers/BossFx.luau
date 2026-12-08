-- BossFx: client visuals + sounds for BossPowers (server). Telegraphs (red warnings on the
-- ground that fill up until the hit lands), blasts, burning / toxic pools, jumpable
-- shockwave rings, falling boulders, and the power-name banner.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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

local function circleTelegraph(pos: Vector3, radius: number, duration: number, color: Color3)
	local outer = disc(pos, radius, color, 0.75, 0.2)
	-- a glowing rim (sprite ring lying on the ground) instead of a flat neon edge
	local gp, gn = Vfx.Ground(pos + Vector3.new(0, 3, 0), 8)
	Vfx.Decal(gp or pos, gn, { Texture = T.Ring, Size = radius * 2.25, Color = color, Glow = true, Brightness = 2.5, Life = duration + 0.05, FadeAt = 0.97 })
	-- warning motes rising off the danger zone
	if radius <= 30 then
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
		if data.Kind == "Circle" then
			circleTelegraph(pos, tonumber(data.Radius) or 8, duration, color)
		elseif data.Kind == "Line" and typeof(data.Direction) == "Vector3" then
			lineTelegraph(pos, data.Direction, tonumber(data.Length) or 60, tonumber(data.Width) or 10, duration, color)
		elseif data.Kind == "Rings" then
			ringsTelegraph(pos, tonumber(data.Radius) or 60, duration, color)
		end
		sfx("BossWarn", pos, 0.8, 1)
	elseif kind == "BossBlast" then
		blast(pos, tonumber(data.Radius) or 10, color)
	elseif kind == "BossPatch" then
		if camNear(pos, 400) then
			pool(pos, tonumber(data.Radius) or 8, tonumber(data.Duration) or 5, color)
		end
	elseif kind == "BossShockwave" then
		shockwave(pos, tonumber(data.Radius) or 80, tonumber(data.Speed) or 45, color)
	elseif kind == "BossBoulder" then
		if camNear(pos, 400) then
			boulder(pos)
		end
	elseif kind == "BossPower" then
		if camNear(pos, 300) and type(data.Name) == "string" then
			powerBanner(data.Name, color)
			sfx("BossPower", nil, 0.9, if data.Name == "ENRAGED" then 0.8 else 1)
		end
	end
end

function BossFx.Init()
	Net.Get("ItemFx").OnClientEvent:Connect(onItemFx)
end

return BossFx
