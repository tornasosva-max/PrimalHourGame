-- WeaponFx (v143 Biome Arsenal): how every biome weapon LOOKS when it fires - tracers, muzzles,
-- flying projectiles and all its special effects (bees, fireworks, wind-up robots, meteors ...).
-- CombatFx asks in here first (Has / Tracer / Muzzle / Projectile / Item) and falls back to its
-- own looks for the older weapons. Purely visual; the server decides every hit.
-- Mobile: no lights at all (NoLight / Light = false everywhere), parts are few and short-lived, and
-- everything far away is skipped by Vfx's own level-of-detail.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Vfx = require(script.Parent.Vfx)

local T = Vfx.Tex
local WHITE = Color3.new(1, 1, 1)
local RGB = Color3.fromRGB
local player = Players.LocalPlayer

local WeaponFx = {}

-- biome palettes
local JUNGLE = RGB(120, 220, 80)
local LEAF = RGB(80, 170, 60)
local HONEY = RGB(255, 190, 40)
local SEA = RGB(90, 200, 235)
local BRASS = RGB(230, 180, 80)
local POWDER = RGB(120, 115, 110)
local PINK = RGB(255, 120, 200)
local CANDY = { RGB(255, 80, 110), RGB(255, 170, 60), RGB(255, 235, 90), RGB(110, 230, 120), RGB(90, 170, 255), RGB(190, 120, 255), RGB(255, 140, 210) }
local TOY_RED = RGB(235, 60, 60)
local TOY_BLUE = RGB(60, 130, 255)
local TOY_YELLOW = RGB(255, 210, 50)
local FOAM = RGB(255, 140, 40)
local ICE = RGB(150, 230, 255)
local FROST = RGB(215, 245, 255)
local AURORA = { RGB(80, 255, 170), RGB(90, 220, 255), RGB(200, 120, 255) }
local LAVA = RGB(255, 120, 30)
local MAGMA_DARK = RGB(60, 30, 25)
-- jelly bean flavours (same order as the server's WeaponPowers.Flavor)
local FLAVORS = { RGB(255, 70, 70), RGB(110, 230, 90), RGB(80, 160, 255), RGB(255, 225, 60), RGB(185, 90, 255) }

local function seq(list: { Color3 }): ColorSequence
	local keys = {}
	for i, c in list do
		table.insert(keys, ColorSequenceKeypoint.new((i - 1) / math.max(#list - 1, 1), c))
	end
	return ColorSequence.new(keys)
end
local AURORA_SEQ = seq(AURORA)
local RAINBOW_SEQ = seq(FLAVORS)

local folder: Folder? = nil
local function root(): Folder
	if not folder or not folder.Parent then
		local f = Instance.new("Folder")
		f.Name = "PH_WeaponFx"
		f.Parent = workspace.CurrentCamera
		folder = f
	end
	return folder :: Folder
end

local function part(size: Vector3, color: Color3, material: Enum.Material?, shape: Enum.PartType?): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Parent = root()
	return p
end

local function sfx(name: string, at: Vector3, vol: number?, pitch: number?)
	local ok, Sfx = pcall(require, script.Parent.SfxController)
	if ok then
		Sfx.Fx(name, at, vol, pitch)
	end
end

local function near(pos: Vector3, dist: number): boolean
	local cam = workspace.CurrentCamera
	return cam ~= nil and (cam.CFrame.Position - pos).Magnitude < dist
end

-- a small block model moving along a straight line (bullets you can see: gumballs, beans, darts)
local function fly(p: BasePart, from: Vector3, to: Vector3, speed: number, spin: boolean?, done: (() -> ())?)
	local dist = (to - from).Magnitude
	local dir = if dist > 0.01 then (to - from) / dist else Vector3.zAxis
	local time = math.clamp(dist / speed, 0.03, 0.6)
	local look = CFrame.lookAt(from, from + dir)
	p.CFrame = look
	Vfx.Animate(time, function(k)
		local pos = from:Lerp(to, k)
		p.CFrame = if spin then CFrame.new(pos) * CFrame.Angles(k * 20, k * 14, 0) else CFrame.lookAt(pos, pos + dir)
	end, function()
		p:Destroy()
		if done then
			done()
		end
	end)
end

-- a floating text sprite (music notes, stars, BONK!)
local function sprite(pos: Vector3, text: string, color: Color3, size: number, life: number, rise: Vector3?)
	local p = part(Vector3.one * 0.1, WHITE)
	p.Transparency = 1
	p.CFrame = CFrame.new(pos)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(size, size)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.Parent = p
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = text
	label.TextScaled = true
	label.FontFace = require(game:GetService("ReplicatedStorage").Shared.Config.Game).Theme.Body
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.TextStrokeColor3 = RGB(30, 25, 40)
	label.Parent = gui
	local r = rise or Vector3.new(0, 3, 0)
	Vfx.Animate(life, function(k)
		p.CFrame = CFrame.new(pos + r * k + Vector3.new(math.sin(k * 9) * 0.4, 0, 0))
		label.TextTransparency = math.max(0, (k - 0.6) / 0.4)
		label.TextStrokeTransparency = label.TextTransparency
		label.Rotation = math.sin(k * 7) * 15
	end, function()
		p:Destroy()
	end)
	return p, label
end

-- ground under a point, or the point itself
local function ground(pos: Vector3, depth: number?): (Vector3, Vector3)
	local gp, gn = Vfx.Ground(pos + Vector3.new(0, 2, 0), depth or 10)
	return gp or pos, gn or Vector3.yAxis
end

-- LOOKS ---------------------------------------------------------------------------------------------------------
-- Tracer: hitscan lines; Muzzle: what comes out of the barrel; Projectile: what flies.
local LOOKS: { [string]: any } = {}

-- JUNGLE -------------------------------------------------------------------------------------------------------
LOOKS.BambooPopper = {
	Tracer = function(from, to)
		Vfx.Tracer(from, to, { Color = JUNGLE, Width = 0.09 })
		Vfx.Emit("Leaves", to, 2, { Color = LEAF, Scale = 0.5, Spread = 70 })
		Vfx.Hit(to, { Color = JUNGLE, Scale = 0.55, Kind = "Rock", Surface = RGB(120, 90, 50), Light = false })
	end,
	Muzzle = function(pos, dir)
		Vfx.Muzzle(CFrame.lookAt(pos, pos + dir), { Color = JUNGLE, Scale = 0.65, NoSmoke = true, NoLight = true })
		Vfx.Emit("Leaves", Vfx.Axis(pos, dir), 1, { Color = LEAF, Scale = 0.45, Spread = 25 })
	end,
}
LOOKS.ThornBow = {
	Muzzle = function(pos, dir, charge)
		Vfx.Emit("Leaves", Vfx.Axis(pos, dir), if (charge or 0) >= 0.95 then 4 else 1, { Color = LEAF, Scale = 0.5, Spread = 30 })
		if (charge or 0) >= 0.95 then
			Vfx.Emit("Glints", pos, 3, { Color = JUNGLE:Lerp(WHITE, 0.3), Scale = 0.6 })
		end
	end,
	Projectile = function(opts)
		local full = (opts.Charge or 0) >= 0.95
		local p = part(Vector3.new(0.16, 0.16, 3.2), RGB(120, 80, 45), Enum.Material.Wood)
		local head = part(Vector3.new(0.34, 0.34, 0.5), RGB(70, 140, 50))
		local fl = part(Vector3.new(0.6, 0.06, 0.6), JUNGLE)
		Vfx.Trail(p, { Color = if full then Vfx.Hot(JUNGLE, 0.4) else JUNGLE, Width = if full then 0.6 else 0.25, Life = if full then 0.3 else 0.15, Alpha = if full then 0.1 else 0.5 })
		return p, { head = { head, CFrame.new(0, 0, -1.7) }, fl = { fl, CFrame.new(0, 0, 1.4) } }, { Stick = 2.5, HitSound = "ArrowHit" }
	end,
}
LOOKS.BeehiveLauncher = {
	Muzzle = function(pos, dir)
		Vfx.Emit("Smoke", Vfx.Axis(pos, dir), 2, { Color = RGB(240, 220, 160), Scale = 0.6, Spread = 25 })
		Vfx.Emit("Embers", Vfx.Axis(pos, dir), 3, { Color = HONEY, Scale = 0.6, Spread = 40 })
	end,
	Projectile = function()
		local p = part(Vector3.new(1.3, 1.6, 1.3), RGB(225, 165, 55), Enum.Material.SmoothPlastic)
		local band = part(Vector3.new(1.45, 0.3, 1.45), RGB(150, 95, 35))
		local band2 = part(Vector3.new(1.4, 0.3, 1.4), RGB(150, 95, 35))
		local a = Instance.new("Attachment")
		a.Parent = p
		Vfx.Loop("Embers", a, 10, { Color = HONEY, Size = 0.5, Props = { LockedToPart = false } })
		return p, { b1 = { band, CFrame.new(0, 0.35, 0) }, b2 = { band2, CFrame.new(0, -0.35, 0) } }, { Spin = true }
	end,
}

-- SHIPWRECK ----------------------------------------------------------------------------------------------------
LOOKS.Blunderbuss = {
	Tracer = function(from, to)
		Vfx.Tracer(from, to, { Color = RGB(255, 190, 110), Width = 0.07, Life = 0.07, Bullet = false })
		if math.random() < 0.4 then
			Vfx.Hit(to, { Color = RGB(255, 170, 90), Scale = 0.4, Kind = "Rock", Light = false })
		end
	end,
	Muzzle = function(pos, dir)
		local a = Vfx.Axis(pos, dir)
		Vfx.Muzzle(CFrame.lookAt(pos, pos + dir), { Color = RGB(255, 170, 70), Scale = 2, NoLight = true })
		Vfx.Emit("Smoke", a, 7, { Color = POWDER, Scale = 1.5, Spread = 22 })
		Vfx.Emit("Sparks", a, 10, { Color = Vfx.Hot(RGB(255, 170, 60)), Scale = 1, Spread = 25 })
	end,
}
LOOKS.LullabyConch = {
	Muzzle = function(pos, dir)
		Vfx.Emit("Bubbles", Vfx.Axis(pos, dir), 4, { Color = SEA:Lerp(WHITE, 0.4), Scale = 0.8, Spread = 30 })
	end,
}
LOOKS.SkippingCannon = {
	Muzzle = function(pos, dir)
		local a = Vfx.Axis(pos, dir)
		Vfx.Muzzle(CFrame.lookAt(pos, pos + dir), { Color = RGB(255, 160, 60), Scale = 1.8, NoLight = true })
		Vfx.Emit("Smoke", a, 8, { Color = POWDER, Scale = 1.6, Spread = 18 })
		Vfx.Emit("AirRing", a, 1, { Color = WHITE, Scale = 1.2 })
	end,
	Projectile = function()
		local p = part(Vector3.one * 1.3, RGB(35, 35, 40), Enum.Material.Metal, Enum.PartType.Ball)
		local a = Instance.new("Attachment")
		a.Parent = p
		Vfx.Loop("SmokeLoop", a, 14, { Color = POWDER, Size = 0.6, Props = { LockedToPart = false } })
		return p, {}, { Spin = true, BounceFx = function(at)
			Vfx.Splash(at, 0.6)
			Vfx.Dust(at, RGB(200, 180, 140), 1, 4)
		end }
	end,
}
LOOKS.SharkHarpoon = {
	Muzzle = function(pos, dir)
		Vfx.Emit("Smoke", Vfx.Axis(pos, dir), 2, { Color = WHITE, Scale = 0.6, Spread = 20 })
		Vfx.Emit("Droplets", Vfx.Axis(pos, dir), 5, { Color = SEA, Scale = 0.6, Spread = 30 })
	end,
	Projectile = function()
		local p = part(Vector3.new(0.22, 0.22, 3.4), RGB(150, 155, 160), Enum.Material.Metal)
		local head = part(Vector3.new(0.7, 0.2, 0.8), RGB(200, 205, 210), Enum.Material.Metal)
		local fin = part(Vector3.new(0.1, 0.6, 0.5), RGB(90, 110, 130))
		Vfx.Trail(p, { Color = SEA:Lerp(WHITE, 0.5), Width = 0.3, Life = 0.2, Alpha = 0.4 })
		return p, { head = { head, CFrame.new(0, 0, -1.8) }, fin = { fin, CFrame.new(0, 0.3, 1.3) } }, {}
	end,
}

-- CANDY ----------------------------------------------------------------------------------------------------------
LOOKS.GumballBouncer = {
	Tracer = function(from, to)
		local c = CANDY[math.random(1, #CANDY)]
		local b = part(Vector3.one * 0.8, c, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		b.Reflectance = 0.15
		Vfx.Trail(b, { Color = c:Lerp(WHITE, 0.4), Width = 0.5, Life = 0.12, Alpha = 0.3 })
		fly(b, from, to, 320, true, function()
			Vfx.Emit("Glints", to, 3, { Color = c:Lerp(WHITE, 0.3), Scale = 0.7 })
			Vfx.Hit(to, { Color = c, Scale = 0.6, Light = false })
		end)
	end,
	Muzzle = function(pos, dir)
		Vfx.Muzzle(CFrame.lookAt(pos, pos + dir), { Color = PINK, Scale = 0.7, NoSmoke = true, NoLight = true })
		Vfx.Emit("Glints", pos, 2, { Color = PINK:Lerp(WHITE, 0.4), Scale = 0.5 })
	end,
}
LOOKS.JellyBeanBlaster = {
	Tracer = function(from, to, _, seed)
		local c
		if seed then
			local s = math.floor(math.abs(seed))
			c = FLAVORS[s % 5 + 1]
		else
			c = FLAVORS[math.random(1, 5)]
		end
		local b = part(Vector3.new(0.38, 0.38, 0.6), c, Enum.Material.SmoothPlastic)
		b.Reflectance = 0.2
		fly(b, from, to, 420, false, function()
			Vfx.Emit("Droplets", to, 4, { Color = c, Scale = 0.5, Spread = 70 })
			Vfx.Emit("Glow", to, 1, { Color = c, Scale = 0.35 })
		end)
	end,
	Muzzle = function(pos, dir)
		Vfx.Emit("Glints", Vfx.Axis(pos, dir), 1, { Color = CANDY[math.random(1, #CANDY)], Scale = 0.45 })
	end,
}
LOOKS.CandyBomb = {
	Muzzle = function(pos, dir)
		Vfx.Emit("Smoke", Vfx.Axis(pos, dir), 3, { Color = RGB(255, 200, 230), Scale = 0.8, Spread = 25 })
		Vfx.Emit("Glints", pos, 3, { Color = PINK, Scale = 0.6 })
	end,
	Projectile = function()
		local p = part(Vector3.one * 1.3, RGB(255, 90, 170), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		p.Reflectance = 0.1
		local w1 = part(Vector3.new(0.5, 0.9, 0.9), RGB(255, 240, 250))
		local w2 = part(Vector3.new(0.5, 0.9, 0.9), RGB(255, 240, 250))
		local a = Instance.new("Attachment")
		a.Parent = p
		Vfx.Loop("Sparks", a, 12, { Color = Vfx.Hot(TOY_YELLOW), Size = 0.4, Props = { LockedToPart = false } })
		return p, { w1 = { w1, CFrame.new(0.85, 0, 0) }, w2 = { w2, CFrame.new(-0.85, 0, 0) } }, { Spin = true }
	end,
}

-- TOY BOX --------------------------------------------------------------------------------------------------------
LOOKS.DartStorm = {
	Tracer = function(from, to)
		local d = part(Vector3.new(0.22, 0.22, 0.9), FOAM, Enum.Material.SmoothPlastic)
		fly(d, from, to, 330, false, function()
			if math.random() < 0.35 then
				Vfx.Emit("Glints", to, 1, { Color = TOY_BLUE, Scale = 0.4 })
			end
		end)
	end,
	Muzzle = function(pos, dir)
		if math.random() < 0.35 then
			Vfx.Emit("Smoke", Vfx.Axis(pos, dir), 1, { Color = WHITE, Scale = 0.35, Spread = 15 })
		end
	end,
}
LOOKS.BottleRocket = {
	Muzzle = function(pos, dir)
		local a = Vfx.Axis(pos, dir)
		Vfx.Emit("Sparks", a, 10, { Color = Vfx.Hot(TOY_YELLOW), Scale = 0.9, Spread = 30 })
		Vfx.Emit("Smoke", a, 3, { Color = RGB(230, 230, 230), Scale = 0.8, Spread = 20 })
	end,
	Projectile = function()
		local p = part(Vector3.new(0.5, 0.5, 1.7), TOY_RED, Enum.Material.SmoothPlastic)
		local cone = part(Vector3.new(0.35, 0.35, 0.5), TOY_YELLOW)
		local stick = part(Vector3.new(0.1, 0.1, 2.2), RGB(170, 130, 80), Enum.Material.Wood)
		local a = Instance.new("Attachment")
		a.Position = Vector3.new(0, 0, 0.9)
		a.Parent = p
		Vfx.Loop("Sparks", a, 30, { Color = Vfx.Hot(TOY_YELLOW), Size = 0.5, Props = { LockedToPart = false } })
		Vfx.Loop("SmokeLoop", a, 10, { Color = RGB(235, 235, 235), Size = 0.5, Props = { LockedToPart = false } })
		return p, { cone = { cone, CFrame.new(0, 0, -1.05) }, stick = { stick, CFrame.new(0.3, 0, 1.2) } }, {}
	end,
}
LOOKS.WindUpWalker = {
	Muzzle = function(pos, dir)
		Vfx.Emit("Smoke", Vfx.Axis(pos, dir), 2, { Color = WHITE, Scale = 0.6, Spread = 20 })
	end,
	Projectile = function()
		local p = part(Vector3.new(1.2, 1.4, 1), RGB(120, 140, 170), Enum.Material.Metal)
		local key = part(Vector3.new(0.15, 0.8, 0.5), TOY_YELLOW, Enum.Material.Metal)
		return p, { key = { key, CFrame.new(0, 0.2, 0.7) } }, { Spin = true }
	end,
}

-- ICE AGE --------------------------------------------------------------------------------------------------------
LOOKS.GlacierLance = {
	Tracer = function(from, to)
		Vfx.Beam(from, to, { Texture = T.Tracer, Color = FROST, Width = 0.35, Brightness = 3, Life = 0.35, Shrink = 0.8 })
		Vfx.Beam(from, to, { Texture = T.Trail, Color = ICE, Width = 1.8, Alpha = 0.5, Brightness = 1.4, Life = 0.45, Shrink = 0.4, TextureSpeed = 3 })
		local dist = (to - from).Magnitude
		for i = 1, math.clamp(math.floor(dist / 25), 1, 5) do
			Vfx.Emit("Shards", from:Lerp(to, i / 6), 2, { Color = ICE, Scale = 0.5 })
		end
		Vfx.Hit(to, { Kind = "Crystal", Color = ICE, Scale = 1, Light = false })
	end,
	Muzzle = function(pos, dir)
		local a = Vfx.Axis(pos, dir)
		Vfx.Emit("Shards", a, 4, { Color = ICE, Scale = 0.6, Spread = 30 })
		Vfx.Emit("AirRing", a, 1, { Color = FROST, Scale = 0.8 })
		Vfx.Emit("Glow", pos, 1, { Color = ICE, Scale = 0.5 })
	end,
}
LOOKS.BlizzardCannon = {
	Muzzle = function(pos, dir)
		local a = Vfx.Axis(pos, dir)
		Vfx.Emit("Smoke", a, 6, { Color = FROST, Scale = 1.1, Spread = 25 })
		Vfx.Emit("Shards", a, 4, { Color = WHITE, Scale = 0.5, Spread = 30 })
	end,
	Projectile = function()
		local p = part(Vector3.one * 1.9, RGB(240, 248, 255), Enum.Material.Snow, Enum.PartType.Ball)
		local a = Instance.new("Attachment")
		a.Parent = p
		Vfx.Loop("SmokeLoop", a, 16, { Color = FROST, Size = 0.7, Props = { LockedToPart = false } })
		return p, {}, { Spin = true }
	end,
}
LOOKS.AuroraBeam = {
	Tracer = function(from, to)
		Vfx.Beam(from, to, { Texture = T.Trail, Color = AURORA_SEQ, Width = 0.8, Alpha = 0.2, Brightness = 2.2, Life = 0.12, Shrink = 0.2, TextureSpeed = 4, Segments = 6, Curve0 = math.random(-2, 2), Curve1 = math.random(-2, 2) })
		Vfx.Beam(from, to, { Texture = T.Tracer, Color = RGB(210, 255, 235), Width = 0.14, Brightness = 3, Life = 0.1 })
		if math.random() < 0.5 then
			Vfx.Emit("Glints", to, 1, { Color = AURORA[math.random(1, 3)], Scale = 0.6 })
		end
	end,
	Muzzle = function(pos)
		if math.random() < 0.4 then
			Vfx.Emit("Glow", pos, 1, { Color = AURORA[1], Scale = 0.3 })
		end
	end,
}

-- MAGMA ------------------------------------------------------------------------------------------------------------
LOOKS.MoltenCoreRifle = {
	Tracer = function(from, to)
		Vfx.Tracer(from, to, { Color = LAVA, Width = 0.16 })
		if math.random() < 0.5 then
			Vfx.Emit("Embers", from:Lerp(to, math.random()), 2, { Color = Vfx.Hot(LAVA), Scale = 0.6 })
		end
		Vfx.Hit(to, { Kind = "Fire", Color = LAVA, Scale = 0.6, Light = false })
	end,
	Muzzle = function(pos, dir)
		Vfx.Muzzle(CFrame.lookAt(pos, pos + dir), { Color = LAVA, Scale = 1.1, NoLight = true, NoSmoke = math.random() < 0.6 })
		Vfx.Emit("Embers", Vfx.Axis(pos, dir), 2, { Color = Vfx.Hot(LAVA), Scale = 0.6, Spread = 25 })
	end,
}
LOOKS.DragonsBreath = {
	Muzzle = function(pos, dir)
		local a = Vfx.Axis(pos, dir)
		Vfx.Emit("Flame", a, 4, { Color = Vfx.Hot(RGB(255, 110, 30), 0.5), Scale = 1.1, Spread = 12, Props = { Speed = NumberRange.new(28, 42), Drag = 1.5, Lifetime = NumberRange.new(0.45, 0.65), Acceleration = Vector3.new(0, 6, 0) } })
		Vfx.Emit("Embers", a, 2, { Color = Vfx.Hot(LAVA), Scale = 1, Spread = 20 })
		if math.random() < 0.25 then
			Vfx.Emit("Smoke", a, 1, { Color = RGB(70, 60, 55), Scale = 1.2, Spread = 15 })
		end
	end,
}
LOOKS.MeteorMortar = {
	Muzzle = function(pos, dir)
		local a = Vfx.Axis(pos, dir)
		Vfx.Muzzle(CFrame.lookAt(pos, pos + dir), { Color = LAVA, Scale = 1.6, NoLight = true })
		Vfx.Emit("Embers", a, 6, { Color = Vfx.Hot(LAVA), Scale = 1, Spread = 35 })
		Vfx.Emit("Smoke", a, 4, { Color = RGB(60, 50, 45), Scale = 1.3, Spread = 25 })
	end,
	Projectile = function()
		local p = part(Vector3.one * 1.5, MAGMA_DARK, Enum.Material.CrackedLava, Enum.PartType.Ball)
		local a = Instance.new("Attachment")
		a.Parent = p
		Vfx.Loop("FlameLoop", a, 22, { Size = 0.8, Props = { LockedToPart = false } })
		Vfx.Loop("Embers", a, 10, { Color = Vfx.Hot(LAVA), Size = 0.6, Props = { LockedToPart = false } })
		return p, {}, { Spin = true }
	end,
}

-- the Ranger Jeep's mounted gun (was the old Volcanic Repeater look)
LOOKS.JeepGun = {
	Tracer = function(from, to, hit)
		Vfx.Tracer(from, to, { Color = RGB(255, 130, 30), Width = 0.14 })
		local _ = hit
	end,
	Muzzle = function(pos, dir)
		Vfx.Muzzle(CFrame.lookAt(pos, pos + dir), { Color = RGB(255, 130, 30), Scale = 1.15 })
	end,
}

-- Public: the shot looks -----------------------------------------------------------------------------------
function WeaponFx.Has(weaponId: string?): boolean
	return weaponId ~= nil and LOOKS[weaponId] ~= nil
end

function WeaponFx.Tracer(from: Vector3, to: Vector3, weaponId: string?, hit: RaycastResult?, seed: number?): boolean
	local look = weaponId and LOOKS[weaponId]
	if not look then
		return false
	end
	if look.Tracer and (to - from).Magnitude > 0.5 then
		look.Tracer(from, to, hit, seed)
	end
	return true
end

function WeaponFx.Muzzle(position: Vector3, direction: Vector3, weaponId: string?, charge: number?): boolean
	local look = weaponId and LOOKS[weaponId]
	if not look then
		return false
	end
	if look.Muzzle then
		look.Muzzle(position, direction.Unit, charge)
	end
	return true
end

-- Projectiles: the same flight rules as the server (WeaponPowers.Launch): gravity, homing toward a
-- target, skipping off the ground, flying through dinos.
local function isCreature(inst: Instance?): (boolean, Instance?)
	local node = inst
	while node and node ~= workspace do
		if node:IsA("Model") and (node:FindFirstChildOfClass("Humanoid") or node:GetAttribute("Species") ~= nil or node:HasTag("Dino") or node:HasTag("Damageable")) then
			return true, node
		end
		node = node.Parent
	end
	return false
end

function WeaponFx.Projectile(weaponId: string, origin: Vector3, velocity: Vector3, gravity: number, lifetime: number, opts: any): boolean
	local look = LOOKS[weaponId]
	if not look or not look.Projectile then
		return false
	end
	opts = if type(opts) == "table" then opts else {}
	local cam = workspace.CurrentCamera
	if cam and (cam.CFrame.Position - origin).Magnitude > 600 then
		return true
	end
	local main, extras, style = look.Projectile(opts)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { root(), Vfx.Folder() }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	local pos, vel, t = origin, velocity, 0
	local speed = velocity.Magnitude
	local bounces = opts.Bounces or 0
	local pierce = opts.Pierce or 0
	local target = opts.Target
	local turn = opts.Turn
	local spinAngle = 0
	local function place(cf: CFrame)
		main.CFrame = cf
		for _, e in extras do
			e[1].CFrame = cf * e[2]
		end
	end
	local function finish(stickAt: CFrame?)
		if stickAt and style.Stick then
			place(stickAt)
			for _, e in main:GetChildren() do
				if e:IsA("ParticleEmitter") then
					Vfx.StopLoop(e)
				end
			end
			task.delay(style.Stick, function()
				main:Destroy()
				for _, e in extras do
					e[1]:Destroy()
				end
			end)
			return
		end
		for _, d in main:GetDescendants() do
			if d:IsA("ParticleEmitter") then
				Vfx.StopLoop(d)
			end
		end
		main.Transparency = 1
		for _, e in extras do
			e[1]:Destroy()
		end
		Vfx.Reap(main, 1.2)
	end
	place(CFrame.lookAt(origin, origin + velocity))
	local conn
	conn = RunService.RenderStepped:Connect(function(dt)
		t += dt
		if target and turn and typeof(target) == "Instance" and target.Parent then
			local want = target:GetPivot().Position - pos
			if want.Magnitude > 0.5 then
				local cur, goal = vel.Unit, want.Unit
				local angle = math.acos(math.clamp(cur:Dot(goal), -1, 1))
				local maxTurn = turn * dt
				local d = if angle <= maxTurn or angle < 1e-3 then goal else cur:Lerp(goal, maxTurn / angle).Unit
				vel = d * speed
			end
		end
		local nextVel = vel - Vector3.new(0, gravity * dt, 0)
		local step = (vel + nextVel) * 0.5 * dt
		local hit = workspace:Raycast(pos, step, params)
		vel = nextVel
		if hit then
			local creature, model = isCreature(hit.Instance)
			if creature and pierce > 0 then
				pierce -= 1
				table.insert(ignore, model)
				params.FilterDescendantsInstances = ignore
				pos = hit.Position
				return
			end
			if not creature and bounces > 0 then
				bounces -= 1
				local n = hit.Normal
				local v = vel - 2 * vel:Dot(n) * n
				vel = Vector3.new(v.X * 0.8, math.max(math.abs(v.Y) * 0.6, 22), v.Z * 0.8)
				speed = vel.Magnitude
				pos = hit.Position + n * 0.6
				if style.BounceFx then
					style.BounceFx(hit.Position)
				end
				return
			end
			conn:Disconnect()
			if style.HitSound and near(hit.Position, 120) then
				sfx(style.HitSound, hit.Position, 0.8)
			end
			if creature then
				finish(nil)
			else
				finish(CFrame.lookAt(hit.Position - step.Unit * 1.2, hit.Position + step))
			end
			return
		end
		if t > lifetime then
			conn:Disconnect()
			finish(nil)
			return
		end
		pos += step
		if style.Spin then
			spinAngle += dt * 12
			place(CFrame.new(pos) * CFrame.Angles(spinAngle, spinAngle * 0.6, 0))
		elseif step.Magnitude > 0.001 then
			place(CFrame.lookAt(pos, pos + step))
		end
	end)
	return true
end

-- Special effects (ItemFx from the server) ----------------------------------------------------------------------
local ITEM: { [string]: (Vector3, any) -> () } = {}

-- Bamboo Popper: every 5th shot is a giant seed that bursts
ITEM.SeedPop = function(pos, data)
	local r = data.Radius or 7
	local a = Vfx.AttachAt(pos)
	Vfx.Emit("Leaves", a, 14, { Color = LEAF, Scale = 1.2, Spread = 180 })
	Vfx.Emit("Debris", a, 6, { Color = RGB(130, 95, 50), Scale = 0.8, Spread = 180 })
	Vfx.Emit("Flash", a, 1, { Color = JUNGLE:Lerp(WHITE, 0.5), Scale = r / 4 })
	Vfx.Emit("AirRing", a, 1, { Color = JUNGLE, Scale = r / 5 })
	Vfx.Reap(a, 2)
	local gp, gn = ground(pos)
	Vfx.Shockwave(gp + gn * 0.2, gn, r, JUNGLE, 0.4)
	if data.Thorns then
		Vfx.Decal(gp, gn, { Texture = T.Crack, Size = 12, Color = RGB(70, 140, 40), Life = 4, FadeAt = 0.7, Grow = 0.2 })
		Vfx.Emit("Leaves", gp, 6, { Color = RGB(60, 110, 40), Scale = 0.8, Spread = 60 })
	end
	sfx("SeedPop", pos, 1, 0.9)
end

-- Beehive: the hive splits and bees zip to their dinos
ITEM.Bees = function(pos, data)
	Vfx.Emit("Droplets", pos, 8, { Color = HONEY, Scale = 0.9, Spread = 80 })
	Vfx.Emit("Smoke", pos, 3, { Color = RGB(240, 220, 160), Scale = 0.9, Spread = 60 })
	sfx("Splat", pos, 0.8, 0.9)
	sfx("BeeBuzz", pos, 1)
	if not near(pos, 350) then
		return
	end
	local targets = type(data.Targets) == "table" and data.Targets or {}
	local delays = type(data.Delays) == "table" and data.Delays or {}
	local count = math.min(data.Count or 5, 10)
	for i = 1, count do
		local target = targets[i]
		local bee = part(Vector3.new(0.35, 0.3, 0.45), HONEY)
		local stripe = part(Vector3.new(0.38, 0.32, 0.12), RGB(30, 25, 20))
		local wobble = Vector3.new(math.random() - 0.5, math.random() * 0.6, math.random() - 0.5) * 6
		local time = if target then delays[i] or 0.8 else 1.4
		local function at(k)
			local goal: Vector3
			if typeof(target) == "Instance" and target.Parent then
				goal = target:GetPivot().Position + Vector3.new(0, 1, 0)
			else
				goal = pos + Vector3.new(math.cos(i * 1.3) * 6, 3, math.sin(i * 1.3) * 6)
			end
			local mid = pos:Lerp(goal, k) + wobble * math.sin(k * math.pi) + Vector3.new(math.sin(k * 30 + i) * 0.5, math.cos(k * 25 + i) * 0.4, 0)
			return mid, goal
		end
		Vfx.Animate(time, function(k)
			local p, goal = at(k)
			local cf = CFrame.lookAt(p, goal)
			bee.CFrame = cf
			stripe.CFrame = cf
		end, function()
			local p = at(1)
			bee:Destroy()
			stripe:Destroy()
			if target then
				Vfx.Emit("Glints", p, 2, { Color = HONEY, Scale = 0.5 })
				Vfx.Emit("Plus", p, 1, { Color = RGB(150, 220, 60), Scale = 0.5 })
			end
		end)
	end
end

-- Lullaby Conch: a wave of sleepy music notes
local NOTES = { "♪", "♫", "♪", "z" }
local NOTE_COLORS = { RGB(140, 220, 255), RGB(255, 170, 230), RGB(200, 180, 255), RGB(150, 255, 210) }
ITEM.Lullaby = function(pos, data)
	local dir = typeof(data.Direction) == "Vector3" and data.Direction.Unit or Vector3.new(0, 0, -1)
	local range = data.Range or 40
	local spread = math.rad((data.Angle or 34) / 2)
	local side = dir:Cross(Vector3.yAxis)
	side = if side.Magnitude > 0.01 then side.Unit else Vector3.xAxis
	for i = 1, 6 do
		local ang = (math.random() * 2 - 1) * spread
		local d = (dir * math.cos(ang) + side * math.sin(ang)).Unit
		local far = range * (0.45 + math.random() * 0.5)
		task.delay(i * 0.05, function()
			sprite(pos + d * 2, NOTES[math.random(1, #NOTES)], NOTE_COLORS[math.random(1, #NOTE_COLORS)], 1.4, 1.1, d * far * 0.6 + Vector3.new(0, 2, 0))
		end)
	end
	local cone = math.tan(spread) * range
	for i = 0, 2 do
		task.delay(i * 0.09, function()
			Vfx.Emit("Shockwave", Vfx.Axis(pos + dir * 1.5, dir), 1, {
				Color = NOTE_COLORS[i + 1],
				Lifetime = NumberRange.new(0.6),
				Props = { Speed = NumberRange.new(range / 0.6), Size = Vfx.NS(0, 1, 1, cone * 2), Transparency = Vfx.NS(0, 0.4, 0.7, 0.7, 1, 1) },
			})
		end)
	end
	Vfx.Emit("Bubbles", Vfx.Axis(pos + dir * 2, dir), 6, { Color = SEA:Lerp(WHITE, 0.5), Scale = 1, Spread = data.Angle or 34, Speed = range / 6 })
end

-- Skipping Cannon: a boom every time the ball lands
ITEM.SkipBoom = function(pos, data)
	local r = (data.Radius or 8) * (if data.Big then 1.15 else 0.85)
	local _, _, mat = Vfx.Ground(pos + Vector3.new(0, 2, 0), 6)
	if mat == Enum.Material.Water then
		Vfx.Splash(pos, r / 4)
	end
	Vfx.Explosion(pos, { Radius = r, Light = false, Scorch = data.Big == true, Smoke = true, Debris = true, Shake = if data.Big then nil else 0.12 })
	sfx("CannonBoom", pos, if data.Big then 1.1 else 0.8, if data.Big then 0.8 else 1.15)
end

-- Candy Bomb: sticks to the dino, ticks, then pops into jelly bombs
ITEM.CandyStick = function(pos, data)
	local fuse = data.Fuse or 1.2
	local model = data.Model
	local offset = data.Offset
	local b = part(Vector3.one * 1.3, RGB(255, 90, 170), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	local light = part(Vector3.one * 0.45, WHITE, Enum.Material.Neon)
	sfx("Splat", pos, 0.7, 1.4)
	local start = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local k = os.clock() - start
		if k > fuse or not b.Parent then
			conn:Disconnect()
			b:Destroy()
			light:Destroy()
			return
		end
		local p = pos
		if typeof(model) == "Instance" and model.Parent and typeof(offset) == "Vector3" then
			p = model:GetPivot():PointToWorldSpace(offset)
		end
		b.CFrame = CFrame.new(p)
		light.CFrame = CFrame.new(p + Vector3.new(0, 0.75, 0))
		-- blinks faster and faster
		local rate = 3 + k / fuse * 14
		light.Transparency = if math.sin(k * rate * math.pi * 2) > 0 then 0 else 0.8
		b.Size = Vector3.one * (1.3 + math.max(0, k - fuse + 0.3) * 1.2)
	end)
	for i = 0, 2 do
		task.delay(fuse * (i / 3), function()
			sfx("RobotBeep", pos, 0.5, 2 + i * 0.3)
		end)
	end
end

ITEM.CandyBoom = function(pos, data)
	local r = data.Radius or 10
	Vfx.Explosion(pos, { Radius = r, Color = PINK, Light = false, Scorch = false, Smoke = false })
	local a = Vfx.AttachAt(pos)
	for i = 1, 4 do
		Vfx.Emit("Glints", a, 5, { Color = CANDY[i], Scale = 1.2, Spread = 180 })
	end
	Vfx.Emit("Smoke", a, 5, { Color = RGB(255, 225, 240), Scale = 1.6, Spread = 70 })
	Vfx.Reap(a, 3)
	sfx("GummyPop", pos, 1.2, 0.8)
	sfx("Firebomb", pos, 0.6, 1.3)
	for i, spot in (type(data.Spots) == "table" and data.Spots or {}) do
		if typeof(spot) == "Vector3" then
			local c = CANDY[(i - 1) % #CANDY + 1]
			Vfx.Projectile(pos + Vector3.new(0, 1, 0), spot, { Color = c, Size = 0.9, Time = 0.55, Arc = 6, Trail = true, OnArrive = function(at)
				Vfx.Emit("Droplets", at, 8, { Color = c, Scale = 1, Spread = 80 })
				Vfx.Emit("Flash", at, 1, { Color = c:Lerp(WHITE, 0.4), Scale = 1.2 })
				Vfx.Shockwave(at + Vector3.new(0, 0.3, 0), Vector3.yAxis, 5, c, 0.3)
				sfx("GummyPop", at, 0.7, 1.4)
			end })
		end
	end
end

-- Gumball ricochet: the ball bounces from dino to dino
ITEM.Gumball = function(pos, data)
	local points = type(data.Points) == "table" and data.Points or {}
	if #points < 2 then
		return
	end
	local c = CANDY[((data.Seed or 1) % #CANDY) + 1]
	local b = part(Vector3.one * 0.9, c, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	b.Reflectance = 0.15
	Vfx.Trail(b, { Color = c:Lerp(WHITE, 0.4), Width = 0.55, Life = 0.2, Alpha = 0.3 })
	local i = 1
	local function hop()
		local from, to = points[i], points[i + 1]
		if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" then
			b:Destroy()
			return
		end
		local time = 0.09
		Vfx.Animate(time, function(k)
			b.CFrame = CFrame.new(from:Lerp(to, k) + Vector3.new(0, math.sin(k * math.pi) * 1.5, 0))
		end, function()
			Vfx.Emit("Glints", to, 3, { Color = c:Lerp(WHITE, 0.3), Scale = 0.7 })
			sfx("Boing", to, 0.5, 1.6 + i * 0.12)
			i += 1
			if i < #points then
				hop()
			else
				Vfx.Reap(b, 0.05)
			end
		end)
	end
	hop()
end

-- Jelly bean yellow flavour (and any candy zap): a sugary spark
ITEM.Zap = function(pos, data)
	if not data.Candy then
		return
	end
	for _, to in (type(data.To) == "table" and data.To or {}) do
		if typeof(to) == "Vector3" then
			Vfx.Lightning(pos, to, TOY_YELLOW, 0.6, 0.22)
		end
	end
end

-- Bottle Rocket: a firework show
local function firework(pos: Vector3, scale: number)
	local a = Vfx.AttachAt(pos)
	local c1, c2 = CANDY[math.random(1, #CANDY)], CANDY[math.random(1, #CANDY)]
	Vfx.Emit("Flash", a, 1, { Color = c1:Lerp(WHITE, 0.5), Scale = 2 * scale })
	Vfx.Emit("Sparks", a, 22, { Color = Vfx.Hot(c1), Scale = 1.6 * scale, Spread = 180, Props = { Lifetime = NumberRange.new(0.5, 1), Drag = 2 } })
	Vfx.Emit("Sparks", a, 16, { Color = Vfx.Hot(c2), Scale = 1.1 * scale, Spread = 180, Props = { Lifetime = NumberRange.new(0.6, 1.1), Drag = 2 } })
	Vfx.Emit("Glints", a, 8, { Color = c2:Lerp(WHITE, 0.3), Scale = 1.2 * scale, Spread = 180 })
	Vfx.Emit("AirRing", a, 1, { Color = c1, Scale = 1.4 * scale })
	Vfx.Reap(a, 2)
end
ITEM.Confetti = function(pos, data)
	local r = data.Radius or 9
	Vfx.Explosion(pos, { Radius = r * 0.7, Light = false, Scorch = true, Smoke = false })
	firework(pos + Vector3.new(0, 1.5, 0), r / 8)
	sfx("Firework", pos, 1)
	sfx("Confetti", pos, 0.7)
	for i, p in (type(data.Minis) == "table" and data.Minis or {}) do
		if typeof(p) == "Vector3" then
			task.delay(0.35 + i * 0.08, function()
				firework(p, 0.6)
				sfx("Firework", p, 0.6, 1.4)
			end)
		end
	end
end

-- Wind-Up Walker: a little tin robot that marches to a dino
local walkers: { [number]: any } = {}
local function buildWalker(): (Model, { [string]: BasePart })
	local m = Instance.new("Model")
	m.Name = "WindUpWalker"
	local function piece(name, size, color, mat)
		local p = part(size, color, mat or Enum.Material.Metal)
		p.Name = name
		p.Parent = m
		return p
	end
	local parts = {
		Body = piece("Body", Vector3.new(1.6, 1.6, 1.2), RGB(120, 140, 170)),
		Head = piece("Head", Vector3.new(1.1, 0.9, 1), RGB(150, 170, 200)),
		Eye1 = piece("Eye1", Vector3.new(0.22, 0.22, 0.1), TOY_RED, Enum.Material.Neon),
		Eye2 = piece("Eye2", Vector3.new(0.22, 0.22, 0.1), TOY_RED, Enum.Material.Neon),
		LegL = piece("LegL", Vector3.new(0.45, 0.9, 0.5), RGB(80, 90, 110)),
		LegR = piece("LegR", Vector3.new(0.45, 0.9, 0.5), RGB(80, 90, 110)),
		Key = piece("Key", Vector3.new(0.15, 1, 0.7), TOY_YELLOW),
		Rocket = piece("Rocket", Vector3.new(0.6, 0.8, 0.6), TOY_RED, Enum.Material.SmoothPlastic),
	}
	m.Parent = root()
	return m, parts
end
local function poseWalker(w, cf: CFrame, t: number)
	local p = w.Parts
	local step = math.sin(t * 14)
	p.Body.CFrame = cf * CFrame.new(0, 1.7 + math.abs(step) * 0.15, 0) * CFrame.Angles(0, 0, step * 0.08)
	p.Head.CFrame = p.Body.CFrame * CFrame.new(0, 1.25, 0)
	p.Eye1.CFrame = p.Head.CFrame * CFrame.new(-0.25, 0.05, -0.52)
	p.Eye2.CFrame = p.Head.CFrame * CFrame.new(0.25, 0.05, -0.52)
	p.LegL.CFrame = cf * CFrame.new(-0.4, 0.45, step * 0.35)
	p.LegR.CFrame = cf * CFrame.new(0.4, 0.45, -step * 0.35)
	p.Key.CFrame = p.Body.CFrame * CFrame.new(0, 0, 0.95) * CFrame.Angles(0, 0, t * 9)
	p.Rocket.CFrame = p.Body.CFrame * CFrame.new(0, 0, -0.3) * CFrame.new(0, 1.9, 0.2)
end
ITEM.Walker = function(pos, data)
	local id = data.Id
	if type(id) ~= "number" then
		return
	end
	local model, parts = buildWalker()
	local w = { Model = model, Parts = parts, Pos = pos, Target = data.Target, Speed = data.Speed or 16, Start = os.clock() }
	walkers[id] = w
	sfx("WindUpKey", pos, 0.9)
	local facing = Vector3.new(0, 0, -1)
	w.Conn = RunService.RenderStepped:Connect(function(dt)
		local t = os.clock() - w.Start
		if t > (data.Time or 7) + 1.5 or not model.Parent then
			w.Conn:Disconnect()
			model:Destroy()
			walkers[id] = nil
			return
		end
		if t > 0.5 then
			local target = w.Target
			if typeof(target) == "Instance" and target.Parent then
				local to = target:GetPivot().Position - w.Pos
				local flat = Vector3.new(to.X, 0, to.Z)
				if flat.Magnitude > 2 then
					facing = flat.Unit
					w.Pos += facing * math.min(w.Speed * dt, flat.Magnitude)
					local g = Vfx.Ground(w.Pos + Vector3.new(0, 3, 0), 8)
					if g then
						w.Pos = g
					end
				end
			end
		end
		poseWalker(w, CFrame.lookAt(w.Pos, w.Pos + facing), if t > 0.5 then t else 0)
	end)
end
ITEM.WalkerTarget = function(_, data)
	local w = walkers[data.Id or -1]
	if w then
		w.Target = data.Target
		sfx("RobotBeep", w.Pos, 0.4, 1.6)
	end
end
ITEM.WalkerBoom = function(pos, data)
	local w = walkers[data.Id or -1]
	if w then
		w.Conn:Disconnect()
		w.Model:Destroy()
		walkers[data.Id] = nil
	end
	local r = data.Radius or 11
	Vfx.Explosion(pos + Vector3.new(0, 1, 0), { Radius = r, Light = false })
	firework(pos + Vector3.new(0, 3, 0), 1.2)
	local a = Vfx.AttachAt(pos + Vector3.new(0, 1, 0))
	Vfx.Emit("Debris", a, 8, { Color = RGB(130, 145, 170), Scale = 1, Spread = 120 })
	Vfx.Reap(a, 2)
	sfx("Explosion", pos, 1)
	sfx("ToyClack", pos, 1, 0.8)
end

-- Ice Age: a dino frozen in a block of ice
ITEM.Frozen = function(pos, data)
	local model = data.Model
	local time = data.Time or 2
	sfx("Freeze", pos, 1)
	if typeof(model) ~= "Instance" or not model.Parent or not near(pos, 400) then
		return
	end
	local cf, size = model:GetBoundingBox()
	local block = part(size * 1.1 + Vector3.new(0.6, 0.6, 0.6), RGB(170, 225, 255), Enum.Material.Ice)
	block.Transparency = 0.35
	block.CFrame = cf
	Vfx.Emit("Shards", pos, 10, { Color = ICE, Scale = 1, Spread = 180 })
	Vfx.Emit("Smoke", pos, 4, { Color = FROST, Scale = 1.4, Spread = 90 })
	local grow = 0.15
	Vfx.Animate(grow, function(k)
		block.Size = (size * 1.1 + Vector3.new(0.6, 0.6, 0.6)) * (0.6 + 0.4 * k)
		block.CFrame = cf
	end)
	task.delay(time, function()
		if block.Parent then
			local p = block.Position
			block:Destroy()
			Vfx.Emit("Shards", p, 14, { Color = ICE, Scale = 1.2, Spread = 180 })
			sfx("IceCrack", p, 0.9, 1.2)
		end
	end)
end
ITEM.Shatter = function(pos, data)
	local r = data.Radius or 9
	local a = Vfx.AttachAt(pos)
	Vfx.Emit("Shards", a, 22, { Color = ICE, Scale = 1.6, Spread = 180 })
	Vfx.Emit("Flash", a, 1, { Color = FROST, Scale = r / 3 })
	Vfx.Emit("AirRing", a, 1, { Color = ICE, Scale = r / 4 })
	Vfx.Reap(a, 2)
	Vfx.Shockwave(pos, Vector3.yAxis, r, ICE, 0.4)
	sfx("Shatter", pos, 1.2, 0.8)
end
ITEM.Blizzard = function(pos, data)
	local r = data.Radius or 11
	local time = data.Time or 6
	sfx("SnowThump", pos, 1)
	sfx("Avalanche", pos, 0.8)
	Vfx.Explosion(pos, { Radius = 8, Color = FROST, Light = false, Scorch = false, Smoke = false })
	if not near(pos, 400) then
		return
	end
	local a = Vfx.AttachAt(pos + Vector3.new(0, 4, 0))
	local snow = Vfx.Loop("Glints", a, 30, { Color = WHITE, Scale = 1, Spread = 180, Props = { Speed = NumberRange.new(r * 0.6, r * 1.1), Lifetime = NumberRange.new(0.8, 1.4) } })
	local fog = Vfx.Loop("SmokeLoop", a, 6, { Color = FROST, Size = r / 4, Props = { Speed = NumberRange.new(r * 0.2, r * 0.4) } })
	local gp, gn = ground(pos)
	Vfx.Decal(gp, gn, { Texture = T.Ring, Size = r * 2, Color = ICE, Life = time, FadeAt = 0.85, Glow = true, Brightness = 1, Spin = 40 })
	Vfx.Decal(gp, gn, { Texture = T.Crack, Size = r * 1.6, Color = FROST, Life = time, FadeAt = 0.85, Grow = 0.4 })
	task.delay(time, function()
		Vfx.StopLoop(snow)
		Vfx.StopLoop(fog)
		Vfx.Reap(a, 2)
	end)
end
ITEM.IceSpikes = function(pos, data)
	local r = data.Radius or 11
	sfx("IceCrack", pos, 1.1, 0.9)
	sfx("Freeze", pos, 0.8, 0.8)
	Vfx.Shockwave(pos, Vector3.yAxis, r, ICE, 0.35)
	if not near(pos, 300) then
		return
	end
	local spikes = {}
	for i = 1, 12 do
		local ang = i / 12 * math.pi * 2
		local d = r * (0.45 + (i % 2) * 0.35)
		local gp = ground(pos + Vector3.new(math.cos(ang) * d, 0, math.sin(ang) * d))
		local h = 3 + math.random() * 3
		local s = part(Vector3.new(1.1, h, 1.1), if i % 2 == 0 then ICE else FROST, Enum.Material.Ice)
		s.Transparency = 0.15
		local tilt = CFrame.Angles(math.rad(math.random(-18, 18)), ang, math.rad(math.random(-18, 18)))
		table.insert(spikes, { s, gp, tilt, h })
	end
	Vfx.Animate(0.15, function(k)
		for _, sp in spikes do
			sp[1].CFrame = CFrame.new(sp[2]) * sp[3] * CFrame.new(0, sp[4] * (k - 0.5), 0)
		end
	end)
	task.delay(1.2, function()
		Vfx.Animate(0.3, function(k)
			for _, sp in spikes do
				sp[1].CFrame = CFrame.new(sp[2]) * sp[3] * CFrame.new(0, sp[4] * (0.5 - k), 0)
			end
		end, function()
			for _, sp in spikes do
				Vfx.Emit("Shards", sp[2], 2, { Color = ICE, Scale = 0.6 })
				sp[1]:Destroy()
			end
		end)
	end)
end
-- the jumps of the aurora between dinos (the shooter already drew the first beam)
ITEM.Aurora = function(pos, data)
	local points = type(data.Points) == "table" and data.Points or {}
	local mine = data.Player == player
	local ramp = math.clamp(data.Ramp or 0, 0, 1)
	local color = AURORA[1]:Lerp(AURORA[3], ramp)
	if not mine and typeof(points[1]) == "Vector3" then
		local from = pos
		local who = data.Player
		local held = typeof(who) == "Instance" and who.Character and who.Character:FindFirstChild("HeldItem")
		local att = held and held.PrimaryPart and held.PrimaryPart:FindFirstChild("Muzzle")
		if att then
			from = att.WorldPosition
		end
		LOOKS.AuroraBeam.Tracer(from, points[1])
		local ok, Sfx = pcall(require, script.Parent.SfxController)
		if ok then
			Sfx.Gunshot("AuroraBeam", from, typeof(who) == "Instance" and who.Character or nil)
		end
	end
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		if typeof(a) == "Vector3" and typeof(b) == "Vector3" then
			Vfx.Beam(a, b, { Texture = T.Lightning1, Color = color, Width = 0.7, Brightness = 2.5, Life = 0.14, TextureSpeed = 5 })
			Vfx.Emit("Glints", b, 1, { Color = color, Scale = 0.6 })
		end
	end
	if ramp > 0.95 and typeof(points[1]) == "Vector3" and math.random() < 0.3 then
		Vfx.Emit("Glints", points[1], 3, { Color = AURORA[3], Scale = 1 })
	end
end

-- Magma: meteors, eruptions and fissures
ITEM.MeteorCall = function(pos, data)
	local r = data.Radius or 12
	local time = data.Time or 2.2
	local gp, gn = ground(pos)
	Vfx.Decal(gp, gn, { Texture = T.Ring, Size = r * 2.2, Color = LAVA, Life = time, FadeAt = 0.8, Glow = true, Brightness = 2, Spin = 90, Grow = 0.3 })
	Vfx.Decal(gp, gn, { Texture = T.Crack, Size = r * 1.6, Color = RGB(255, 90, 30), Life = time + 2, FadeAt = 0.7, Glow = true, Brightness = 1.5 })
	local sky = Vfx.AttachAt(pos + Vector3.new(0, 45, 0))
	Vfx.Emit("Smoke", sky, 8, { Color = RGB(60, 40, 40), Scale = 3, Spread = 180 })
	Vfx.Emit("Glow", sky, 1, { Color = RGB(255, 80, 30), Scale = r / 2, Lifetime = NumberRange.new(time) })
	Vfx.Reap(sky, time + 2)
	sfx("BigThud", pos, 0.8, 0.6)
end
ITEM.Meteor = function(pos, data)
	local fall = data.Fall or 0.55
	local big = data.Big == true
	local r = data.Radius or 7
	local from = pos + Vector3.new(math.random(-18, 18), 70, math.random(-18, 18))
	if near(pos, 500) then
		Vfx.Projectile(from, pos, { Color = LAVA, Size = if big then 4 else 2, Time = fall, Fire = true, Smoke = true, Trail = true })
	end
	sfx("MeteorFall", pos, if big then 1.2 else 0.7, if big then 0.7 else 1)
	task.delay(fall, function()
		Vfx.Explosion(pos, { Radius = r, Light = false, Shake = if big then 0.5 else 0.2 })
		Vfx.Emit("Debris", pos, if big then 16 else 8, { Color = MAGMA_DARK, Scale = if big then 1.6 else 1, Spread = 70 })
		sfx(if big then "Boom" else "Explosion", pos, if big then 1.2 else 0.8)
	end)
end
ITEM.Erupt = function(pos, data)
	local r = data.Radius or 11
	local gp = ground(pos)
	Vfx.FireJet(gp, { Scale = 0.9, Duration = 0.5 })
	Vfx.Explosion(pos, { Radius = r * 0.8, Light = false })
	sfx("LavaBloop", pos, 1)
	sfx("Boom", pos, 0.7, 1.2)
end
ITEM.Fissure = function(pos, data)
	local spots = type(data.Spots) == "table" and data.Spots or {}
	local big = data.Big == true
	sfx("Stomp", pos, 1, 0.8)
	sfx("Sizzle", pos, 0.8)
	for i, spot in spots do
		if typeof(spot) == "Vector3" then
			task.delay(i * 0.06, function()
				local _, gn = Vfx.Ground(spot + Vector3.new(0, 2, 0), 6)
				Vfx.Decal(spot, gn or Vector3.yAxis, { Texture = T.Crack, Size = if big then 7 else 5, Color = LAVA, Life = 2.5, FadeAt = 0.5, Glow = true, Brightness = 2 })
				if i % 2 == 1 or big then
					Vfx.FireJet(spot, { Scale = if big then 0.7 else 0.5, Duration = 0.35 })
				end
				Vfx.Emit("Debris", spot, 3, { Color = MAGMA_DARK, Scale = 0.8, Spread = 40 })
				Vfx.Emit("Embers", spot, 4, { Color = Vfx.Hot(LAVA), Scale = 0.9, Spread = 30 })
			end)
		end
	end
end

-- Melee extras
ITEM.LeafWave = function(pos, data)
	local dir = typeof(data.Direction) == "Vector3" and data.Direction.Unit or Vector3.new(0, 0, -1)
	local range = data.Range or 34
	local side = dir:Cross(Vector3.yAxis).Unit
	local base = pos + Vector3.new(0, 0.6, 0)
	local b, a0, a1 = Vfx.Beam(base - side * 3.5, base + side * 3.5, { Texture = T.Slash, Color = Vfx.Hot(JUNGLE, 0.35), Width = 2.4, Brightness = 2.5, Life = 0, Segments = 12 })
	b.CurveSize0 = 2.5
	b.CurveSize1 = -2.5
	local trail = Vfx.Loop("Leaves", a0, 25, { Color = LEAF, Size = 0.9, Props = { LockedToPart = false } })
	local time = range / 70
	sfx("Whirr", pos, 0.8, 1.3)
	Vfx.Animate(time, function(k)
		local c = base + dir * range * k
		a0.WorldCFrame = CFrame.fromMatrix(c - side * 3.5, dir, Vector3.yAxis)
		a1.WorldCFrame = CFrame.fromMatrix(c + side * 3.5, dir, Vector3.yAxis)
		b.Transparency = NumberSequence.new(math.max(0, (k - 0.7) / 0.3))
	end, function()
		Vfx.StopLoop(trail)
		Vfx.Emit("Leaves", a0.WorldPosition, 10, { Color = LEAF, Scale = 1, Spread = 180 })
		Vfx.Reap(a0, 1.5)
		Vfx.Reap(a1, 0.05)
	end)
end
ITEM.AnchorSpin = function(pos, data)
	local r = data.Radius or 12
	local cf = CFrame.new(pos)
	Vfx.Slash(cf, r * 0.8, SEA, false)
	Vfx.Slash(cf * CFrame.Angles(0, math.pi, 0), r * 0.8, SEA, true)
	local gp, gn = ground(pos)
	Vfx.Shockwave(gp + gn * 0.2, gn, r, SEA:Lerp(WHITE, 0.4), 0.4)
	Vfx.Emit("Droplets", gp + Vector3.new(0, 1, 0), 18, { Color = SEA, Scale = 1.3, Spread = 80 })
	Vfx.Emit("SplashCrown", gp, 1, { Color = SEA:Lerp(WHITE, 0.5), Scale = r / 5 })
	sfx("Splash", pos, 0.9)
	sfx("MetalClang", pos, 0.8, 0.7)
end
ITEM.SpringGlove = function(pos, data)
	local dir = typeof(data.Direction) == "Vector3" and data.Direction.Unit or Vector3.new(0, 0, -1)
	local range = math.max(6, (data.Range or 17) - 2)
	if not near(pos, 300) then
		return
	end
	local who = data.Player
	local start = pos + dir * 1.5
	if typeof(who) == "Instance" and who.Character then
		local held = who.Character:FindFirstChild("HeldItem")
		local att = held and held.PrimaryPart and held.PrimaryPart:FindFirstChild("Muzzle")
		if att then
			start = att.WorldPosition
		end
	end
	local glove = part(Vector3.new(1.6, 1.5, 1.6), TOY_RED, Enum.Material.SmoothPlastic)
	local cuff = part(Vector3.new(1.4, 1.3, 0.5), WHITE)
	local coil, a0, a1 = Vfx.Beam(start, start, { Texture = T.RingThin, Color = RGB(200, 200, 210), Width = 0.8, Brightness = 1.2, Life = 0, Segments = 1, TextureMode = Enum.TextureMode.Static, TextureLength = 0.6, LightEmission = 0.2 })
	local _ = coil
	Vfx.Animate(0.32, function(k)
		local out = if k < 0.45 then k / 0.45 else 1 - (k - 0.45) / 0.55
		local tip = start + dir * range * (1 - (1 - out) ^ 2)
		local cf = CFrame.lookAt(tip, tip + dir)
		glove.CFrame = cf
		cuff.CFrame = cf * CFrame.new(0, 0, 1)
		a0.WorldPosition = start
		a1.WorldPosition = tip
	end, function()
		glove:Destroy()
		cuff:Destroy()
		a0:Destroy()
		a1:Destroy()
	end)
	task.delay(0.14, function()
		local tip = start + dir * range
		Vfx.Emit("AirRing", Vfx.Axis(tip, dir), 1, { Color = WHITE, Scale = 1 })
		Vfx.Emit("Glints", tip, 3, { Color = TOY_YELLOW, Scale = 0.8 })
	end)
end
ITEM.Bonk = function(pos, data)
	local s = math.clamp((data.Size or 5) / 5, 0.8, 3)
	sprite(pos + Vector3.new(0, 1, 0), "BONK!", RGB(255, 90, 200), 3.2 * s, 0.9, Vector3.new(0, 2.5, 0))
	sfx("Bonk", pos, 1.2)
	-- stars spinning round its head
	local stars = {}
	for i = 1, 3 do
		local p, label = sprite(pos, "★", TOY_YELLOW, 1.1 * s, 1.6, Vector3.zero)
		stars[i] = { p, label }
	end
	Vfx.Animate(1.6, function(k)
		for i, st in stars do
			local a = k * math.pi * 6 + i * (math.pi * 2 / 3)
			if st[1].Parent then
				st[1].CFrame = CFrame.new(pos + Vector3.new(math.cos(a) * 1.6 * s, 0.4, math.sin(a) * 1.6 * s))
			end
		end
	end)
	Vfx.Emit("Glints", pos, 6, { Color = PINK, Scale = 1 })
end

function WeaponFx.Item(kind: string, position: Vector3, data: any): boolean
	local fn = ITEM[kind]
	if not fn then
		return false
	end
	if kind == "Zap" and not (type(data) == "table" and data.Candy) then
		return false
	end
	fn(position, if type(data) == "table" then data else {})
	return true
end

-- the lollipop sugar rush glow on the local player is drawn by CombatController (speed); nothing here
local _ = TweenService
local _2 = RAINBOW_SEQ

return WeaponFx
