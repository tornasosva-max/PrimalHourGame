-- BossFx: client visuals + sounds for BossPowers (server). Telegraphs (red warnings on the
-- ground that fill up until the hit lands), blasts, burning / toxic pools, jumpable
-- shockwave rings, falling boulders, and the power-name banner.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Modules.Net)

local Controllers = script.Parent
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
	local edge = disc(pos, radius, color, 0.35, 0.18)
	edge.Size = Vector3.new(0.15, radius * 2 + 0.8, radius * 2 + 0.8)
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
	Debris:AddItem(edge, duration + 0.05)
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
	local ball = fx({ Shape = Enum.PartType.Ball, Size = Vector3.one * 2, CFrame = CFrame.new(pos + Vector3.new(0, 1, 0)), Color = color, Transparency = 0.15 })
	TweenService:Create(ball, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * radius * 1.6, Transparency = 1 }):Play()
	Debris:AddItem(ball, 0.4)
	local ring = disc(pos, 1, color, 0.3, 0.3)
	TweenService:Create(ring, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.2, radius * 2.4, radius * 2.4), Transparency = 1 }):Play()
	Debris:AddItem(ring, 0.55)
	for _ = 1, 10 do
		local chunk = Instance.new("Part")
		chunk.Size = Vector3.one * (0.5 + math.random() * 0.9)
		chunk.Color = Color3.fromRGB(90, 76, 60)
		chunk.Material = Enum.Material.Slate
		chunk.CanCollide = false
		chunk.CanQuery = false
		chunk.CFrame = CFrame.new(pos + Vector3.new(0, 1, 0))
		chunk.AssemblyLinearVelocity = Vector3.new((math.random() - 0.5) * 40, 25 + math.random() * 30, (math.random() - 0.5) * 40)
		chunk.Parent = workspace.CurrentCamera
		Debris:AddItem(chunk, 1.4)
	end
	sfx("Explosion", pos, 0.9, 0.8 + math.random() * 0.2)
end

local function pool(pos: Vector3, radius: number, duration: number, color: Color3)
	local d = disc(pos, radius, color, 0.35, 0.2)
	d.Material = Enum.Material.Neon
	local att = Instance.new("Attachment")
	att.Parent = d
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/fire_main.dds"
	pe.Color = ColorSequence.new(color)
	pe.LightEmission = 1
	pe.Size = NumberSequence.new(2.5, 0)
	pe.Lifetime = NumberRange.new(0.6, 1.1)
	pe.Rate = radius * 6
	pe.Speed = NumberRange.new(4, 9)
	pe.SpreadAngle = Vector2.new(15, 15)
	pe.EmissionDirection = Enum.NormalId.Right
	pe.Shape = Enum.ParticleEmitterShape.Cylinder
	pe.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	pe.Parent = d
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = radius * 2
	light.Brightness = 2
	light.Parent = d
	task.delay(duration, function()
		pe.Enabled = false
		TweenService:Create(d, TweenInfo.new(0.6), { Transparency = 1 }):Play()
	end)
	Debris:AddItem(d, duration + 1)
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
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < duration do
			local r = (os.clock() - t0) * speed
			for _, e in blocks do
				e.Part.CFrame = CFrame.new(pos + Vector3.new(math.cos(e.A) * r, 1.2, math.sin(e.A) * r)) * CFrame.Angles(0, -e.A + math.pi / 2, 0)
				e.Part.Size = Vector3.new(math.max(2, r * 2 * math.pi / n), 2.4, 1.2)
				e.Part.Transparency = 0.2 + (r / radius) * 0.6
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
