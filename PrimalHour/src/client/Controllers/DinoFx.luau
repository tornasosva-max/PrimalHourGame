-- DinoFx (v168): what a PLAYER dino's attacks look like. Owner: "you can't see the attack and it's not
-- cool, there's no vfx, you just can't tell you did the attack at all". The old effects were small glows at
-- the mouth, hidden behind your own huge body. These are big comic-book sprites (Config.Icons.DinoFx) drawn
-- on top of everything and sized to the dino, with a word (CHOMP!), a camera punch and a shake:
--   Play(kind, model, { Own, Radius, Duration, Aim })   kind = attack style or ability type
--   Hit(position, { Damage, Killed }, model)            something you hit: a burst and a number
--   Lines(seconds, color, strength)                     speed lines round your screen
-- Your own attacks play the moment you press the key (DinoModeController); other players' dinos play from
-- the server's attributes / ItemFx (DinoClient). Every sprite is one tweened image, so phones are fine.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local Controllers = script.Parent
local Vfx = require(Controllers.Vfx)
local CameraShake = require(Controllers.CameraShake)
local Art = Icons.DinoFx

local player = Players.LocalPlayer
local DinoFx = {}

local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromRGB(18, 16, 43)
local rgb = Color3.fromRGB
local NS = Vfx.NS

-- each family of dinos hits in its own colours: { Main, Hot (the bright heart), Jaw (tint of the teeth) }
local LOOKS = {
	Base = { rgb(255, 88, 28), rgb(255, 232, 90), WHITE },
	Fire = { rgb(255, 70, 16), rgb(255, 208, 60), rgb(255, 232, 190) },
	Ice = { rgb(60, 180, 255), rgb(226, 250, 255), rgb(205, 240, 255) },
	Venom = { rgb(84, 205, 36), rgb(228, 255, 110), rgb(224, 255, 190) },
	Shadow = { rgb(126, 56, 240), rgb(228, 172, 255), rgb(228, 210, 255) },
	Crystal = { rgb(232, 44, 150), rgb(255, 196, 238), rgb(255, 222, 242) },
	Glow = { rgb(0, 196, 190), rgb(196, 255, 240), rgb(208, 255, 246) },
	Candy = { rgb(255, 78, 170), rgb(255, 228, 120), rgb(255, 220, 238) },
	Toy = { rgb(38, 116, 255), rgb(255, 222, 60), WHITE },
	Sky = { rgb(48, 156, 255), rgb(255, 255, 255), WHITE },
}
local FAMILY = {
	AshbornCarnotaurus = "Fire", Emberfang = "Fire", Magmajaw = "Fire", EmberHog = "Fire", MagmaGolem = "Fire", Cinderwing = "Fire",
	Dilophosaurus = "Venom", Tarclaw = "Venom", MireWraith = "Shadow", ShadowbackAllosaurus = "Shadow", Gloomstalker = "Shadow",
	CrystalbackGeodon = "Crystal", Rubyhorn = "Crystal", GlowjawSpinosaurus = "Glow", Glowmaw = "Glow",
	Yeti = "Ice", WoollyRhino = "Ice", GummyBear = "Candy", JellyBat = "Candy", TinRobot = "Toy", SqueakyToad = "Toy", Pteranodon = "Sky",
}
local THEMES = { Candy = "Candy", Toy = "Toy", Ice = "Ice", Magma = "Fire" }

local function look(model: Model)
	return LOOKS[THEMES[model:GetAttribute("Theme") or ""] or FAMILY[model:GetAttribute("Species") or ""] or "Base"]
end

-- Sprites --------------------------------------------------------------------------------------------------

local function tween(o: Instance, t: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?, delay: number?)
	TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out, 0, false, delay or 0), props):Play()
end

-- Our own layer on the screen, under the HUD. (AlwaysOnTop boards in the world sometimes don't draw at all,
-- and a body can hide any other board, so the sprites are drawn on the screen and pinned to a spot in the world.)
local layer: ScreenGui? = nil
local function screenGui(): ScreenGui
	if not layer then
		local g = Instance.new("ScreenGui")
		g.Name = "PH_DinoFx"
		g.IgnoreGuiInset = true
		g.ScreenInsets = Enum.ScreenInsets.None
		g.ResetOnSpawn = false
		g.DisplayOrder = 2
		g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		g.Parent = player:WaitForChild("PlayerGui")
		layer = g
	end
	return layer :: ScreenGui
end

-- a square board `studs` wide pinned to a spot. Your own never get smaller than a quarter of the screen's
-- height and never slide off the screen: you always see what you did.
local mine = false -- (Play sets it: these boards are your own attack's)
local boards = 0
local function board(at: Attachment, studs: number, life: number): Frame
	local own = mine
	local f = Instance.new("Frame")
	f.Name = "Board"
	f.BackgroundTransparency = 1
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Visible = false
	Vfx.Reap(at, life)
	if boards >= 16 and not own then
		f:Destroy()
		return f
	end
	boards += 1
	f.Parent = screenGui()
	Vfx.Animate(life, function()
		local cam = workspace.CurrentCamera
		if not cam or not at.Parent then
			f.Visible = false
			return
		end
		local vp = cam.ViewportSize
		local pos = cam:WorldToViewportPoint(at.WorldPosition)
		if pos.Z < 1 or (not own and pos.Z > 260) then
			f.Visible = false
			return
		end
		local size = studs * vp.Y / (2 * math.tan(math.rad(cam.FieldOfView) / 2) * pos.Z)
		local x, y = pos.X, pos.Y
		if own then
			size = math.clamp(size, vp.Y * 0.26, vp.Y * 1.6)
			x, y = math.clamp(x, vp.X * 0.16, vp.X * 0.84), math.clamp(y, vp.Y * 0.2, vp.Y * 0.68)
		end
		f.Position = UDim2.fromOffset(x, y)
		f.Size = UDim2.fromOffset(size, size)
		f.Visible = true
	end, function()
		boards -= 1
		f:Destroy()
	end)
	return f
end

local function pic(parent: Instance, image: string, color: Color3, z: number): ImageLabel
	local i = Instance.new("ImageLabel")
	i.BackgroundTransparency = 1
	i.Image = image
	i.ImageColor3 = color
	i.AnchorPoint = Vector2.new(0.5, 0.5)
	i.Position = UDim2.fromScale(0.5, 0.5)
	i.Size = UDim2.fromScale(1, 1)
	i.ZIndex = z
	i.Parent = parent
	return i
end

type PopOpts = { Size: number?, Delay: number?, Hold: number?, Z: number?, Rotation: number?, At: UDim2?, Flip: boolean? }
-- slams in big, holds, then swells and fades: the "POW" of a comic page
local function pop(parent: Instance, image: string, inner: string?, main: Color3, hot: Color3, o: PopOpts)
	local size, wait = o.Size or 1, o.Delay or 0
	local h = Instance.new("Frame")
	h.BackgroundTransparency = 1
	h.AnchorPoint = Vector2.new(0.5, 0.5)
	h.Position = o.At or UDim2.fromScale(0.5, 0.5)
	h.Rotation = o.Rotation or math.random(-18, 18)
	h.Size = UDim2.fromScale(size * 0.3, size * 0.3)
	h.Visible = wait <= 0
	h.ZIndex = o.Z or 2
	h.Parent = parent
	local pics = { pic(h, image, main, o.Z or 2) }
	if inner then
		table.insert(pics, pic(h, inner, hot, (o.Z or 2) + 1))
	end
	if o.Flip then
		for _, p in pics do
			p.ImageRectOffset = Vector2.new(512, 0)
			p.ImageRectSize = Vector2.new(-512, 512)
		end
	end
	task.delay(wait, function()
		h.Visible = true
		tween(h, 0.1, { Size = UDim2.fromScale(size, size) }, Enum.EasingStyle.Back)
	end)
	task.delay(wait + 0.1 + (o.Hold or 0.12), function()
		tween(h, 0.2, { Size = UDim2.fromScale(size * 1.22, size * 1.22) })
		for _, p in pics do
			tween(p, 0.2, { ImageTransparency = 1 })
		end
	end)
	return h
end

-- the comic word (CHOMP!), on the same board
local function word(parent: Instance, text: string, color: Color3, o: { Y: number?, Delay: number?, Hold: number?, Width: number?, Height: number? }?)
	local opts = o or {}
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.FontFace = require(Controllers.Parent.UI.Cartoon).Title
	l.Text = text
	l.TextScaled = true
	l.TextColor3 = color
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.fromScale(0.5, opts.Y or 0.02)
	l.Size = UDim2.fromScale(opts.Width or 1.3, opts.Height or 0.3)
	l.Rotation = math.random(-9, 9)
	l.ZIndex = 9
	local s = Instance.new("UIStroke")
	s.Color = INK
	s.Thickness = if Vfx.Quality() < 1 then 3.5 else 5
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Parent = l
	local k = Instance.new("UIScale")
	k.Scale = 0
	k.Parent = l
	l.Parent = parent
	local d = opts.Delay or 0
	tween(k, 0.16, { Scale = 1 }, Enum.EasingStyle.Back, nil, d)
	local out = d + 0.16 + (opts.Hold or 0.35)
	tween(l, 0.22, { TextTransparency = 1, Position = UDim2.fromScale(0.5, (opts.Y or 0.02) - 0.16) }, nil, Enum.EasingDirection.In, out)
	tween(s, 0.22, { Transparency = 1 }, nil, Enum.EasingDirection.In, out)
end

-- jagged rings bursting out of a mouth / a body (a roar, a call, a landing)
local function shouts(at: Attachment, from: number, to: number, colors: { Color3 }, gap: number, life: number)
	local was = mine
	mine = false -- (rings keep their true size)
	local b = board(at, to, #colors * gap + life + 0.1)
	mine = was
	for i, c in colors do
		local p = pic(b, Art.Shout, c, i)
		p.Size = UDim2.fromScale(from / to, from / to)
		p.ImageTransparency = 1
		p.Rotation = math.random(0, 360)
		task.delay((i - 1) * gap, function()
			p.ImageTransparency = 0
			tween(p, life, { Size = UDim2.fromScale(1, 1), Rotation = p.Rotation + 25 }, Enum.EasingStyle.Quart)
			tween(p, life * 0.55, { ImageTransparency = 1 }, nil, Enum.EasingDirection.In, life * 0.45)
		end)
	end
	return b
end

-- a picture lying flat in the air, drawn over everything. step(k, part, images) moves it
local function flat(cf: CFrame, size: number, images: { { any } }, life: number, step: (number, BasePart, { ImageLabel }) -> ())
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(size, 0.05, size)
	p.CFrame = cf
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Top
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = math.clamp(math.floor(420 / size), 4, 50)
	sg.LightInfluence = 0

	sg.Parent = p
	local pics = {}
	for i, im in images do
		local q = pic(sg, im[1], im[2], i)
		if im[3] then
			q.ImageRectOffset, q.ImageRectSize = Vector2.new(1024, 0), Vector2.new(-1024, 1024)
		end
		pics[i] = q
	end
	p.Parent = Vfx.Folder()
	Vfx.Animate(life, function(k)
		step(k, p, pics)
	end, function()
		p:Destroy()
	end)
end

local function groundRing(pos: Vector3, radius: number, color: Color3, life: number)
	flat(CFrame.new(pos + Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, math.random() * 6, 0), 1, { { Art.Shout, color } }, life, function(k, p, pics)
		local d = radius * 2 * (0.15 + 0.85 * (1 - (1 - k) ^ 3))
		p.Size = Vector3.new(d, 0.05, d)
		pics[1].ImageTransparency = math.clamp((k - 0.45) / 0.55, 0, 1)
	end)
end

-- the tail: a fat crescent that spins with the body
local function swoosh(root: BasePart, y: number, radius: number, c, life: number, turns: number)
	flat(root.CFrame, radius * 2, { { Art.Swoosh, c[1], true }, { Art.SwooshIn, c[2], true } }, life, function(k, p, pics)
		if not root.Parent then
			return
		end
		local yaw = select(2, root.CFrame:ToOrientation())
		local spin = 1 - (1 - math.min(k / 0.75, 1)) ^ 2
		p.CFrame = CFrame.new(root.Position + Vector3.new(0, y, 0)) * CFrame.Angles(0, yaw + math.pi * 0.5 + spin * math.pi * 2 * turns, 0)
		local fade = math.clamp((k - 0.62) / 0.38, 0, 1)
		pics[1].ImageTransparency, pics[2].ImageTransparency = fade, fade
	end)
end

-- fat cartoon puffs of dust
local function puffs(pos: Vector3, n: number, size: number, speed: number, color: Color3?, spread: number?)
	Vfx.Emit("Dust", pos, n, {
		Color = color or rgb(250, 234, 204),
		Spread = spread or 85,
		Props = {
			Texture = Art.Puff, LightInfluence = 0.35, Drag = 3.5, Speed = NumberRange.new(speed * 0.5, speed), Lifetime = NumberRange.new(0.45, 0.8),
			Size = NS(0, size * 0.4, 0.25, size, 1, 0), Transparency = NS(0, 0, 0.8, 0, 1, 0.6), Acceleration = Vector3.new(0, 5, 0),
		},
	})
end

-- blocks of ground jump up in rings (a stomp)
local function rocks(pos: Vector3, radius: number, size: number, color: Color3)
	local phone = Vfx.Quality() < 1
	for ring = 1, 2 do
		local n = if phone then 6 else 9
		for i = 1, n do
			local a = (i + ring * 0.5) / n * math.pi * 2
			local r = radius * (0.32 + 0.3 * ring)
			local h = size * (0.34 + math.random() * 0.28) * (1.25 - ring * 0.2)
			local at = pos + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			local g = Vfx.Ground(at + Vector3.new(0, 4, 0), 14)
			local base = CFrame.new(g or at) * CFrame.Angles(0, -a, 0.35 * (if ring == 1 then 0.6 else 1))
			local p = Instance.new("Part")
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			p.Material = Enum.Material.Plastic
			p.TopSurface = Enum.SurfaceType.Studs
			p.Color = color:Lerp(Color3.new(0, 0, 0), math.random() * 0.25)
			p.Size = Vector3.new(h * 0.55, h, h * 0.55)
			p.CFrame = base * CFrame.new(0, -h, 0)
			p.Parent = Vfx.Folder()
			tween(p, 0.12, { CFrame = base * CFrame.new(0, h * 0.35, 0) }, Enum.EasingStyle.Back, nil, (ring - 1) * 0.09)
			tween(p, 0.35, { CFrame = base * CFrame.new(0, -h, 0) }, nil, Enum.EasingDirection.In, 0.65 + ring * 0.08)
			Vfx.Reap(p, 1.3)
		end
	end
end

-- Your screen ----------------------------------------------------------------------------------------------

local screen: ImageLabel? = nil
local linesId = 0
function DinoFx.Lines(seconds: number, color: Color3?, strength: number?)
	if not screen then
		local g = screenGui()
		screen = pic(g, Art.SpeedLines, WHITE, 1)
	end
	local s = screen :: ImageLabel
	linesId += 1
	local id = linesId
	local clear = 1 - (strength or 0.8)
	s.ImageColor3 = color or WHITE
	Vfx.Animate(seconds, function(k)
		if id ~= linesId then
			return
		end
		-- (the lines jump about like a hand-drawn cartoon)
		local f = math.floor(os.clock() * 16)
		s.Rotation = if f % 2 == 0 then 0 else 180
		local grow = 1.04 + (f % 3) * 0.07
		s.Size = UDim2.fromScale(grow, grow)
		s.ImageTransparency = clear + (1 - clear) * math.clamp((k - 0.6) / 0.4, 0, 1)
	end, function()
		if id == linesId then
			s.ImageTransparency = 1
		end
	end)
end

-- a kick for the camera: shake (0..1) and a jump of the view (+ = out, - = in)
local function punch(c, shake: number, fov: number?)
	if c.Own then
		CameraShake.AddTrauma(shake)
		if fov then
			require(Controllers.CameraController).FovPunch(fov)
		end
	else
		Vfx.Shake(c.Root.Position, shake * 0.6, 40 + c.Size * 5)
	end
end

local function sound(c, name: string, volume: number, pitch: number)
	if c.Own then -- (other dinos get their sounds from GameSfxController)
		require(Controllers.SfxController).Fx(name, c.Root, volume, pitch, 120 + c.Size * 5)
	end
end

-- Places on the body -----------------------------------------------------------------------------------------

local function follow(root: BasePart, offset: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Position = offset
	a.Parent = root
	return a
end

-- just in front of the mouth, in the body's own space (so it travels with the lunge)
local function mouth(c, reach: number?): Vector3
	local skull = c.Model:FindFirstChild("Skull", true)
	local at = if skull and skull:IsA("BasePart") then c.Root.CFrame:PointToObjectSpace(skull.Position) else Vector3.new(0, c.Size * 0.4, -c.Size * 0.6)
	return Vector3.new(0, at.Y - c.Size * 0.06, at.Z - c.Size * (reach or 0.42))
end

local function feet(c): Vector3
	local hip = c.Model:GetAttribute("HipHeight") or c.Size * 0.6
	local at = c.Root.Position - Vector3.new(0, hip, 0)
	return Vfx.Ground(at + Vector3.new(0, 3, 0), 12) or at
end

-- One recipe per attack ----------------------------------------------------------------------------------------

local FX: { [string]: (any) -> () } = {}

-- a pair of giant jaws snaps shut on the spot (at: 0..1 across the board)
local function chomp(b: Frame, c, contact: number, size: number, dx: number, dy: number)
	local up = pic(b, Art.Jaw, c.Look[3], 5)
	local low = pic(b, Art.Jaw, c.Look[3], 4)
	low.Rotation = 180
	local x = 0.5 + dx
	for i, j in { up, low } do
		local s = if i == 1 then -1 else 1
		j.Size = UDim2.fromScale(size * 0.7, size * 0.35)
		j.Position = UDim2.fromScale(x, 0.5 + dy + s * 0.2 * size)
		tween(j, contact * 0.62, { Size = UDim2.fromScale(size, size * 0.5), Position = UDim2.fromScale(x, 0.5 + dy + s * 0.44 * size) }, Enum.EasingStyle.Back)
		tween(j, contact * 0.38, { Position = UDim2.fromScale(x + s * 0.02, 0.5 + dy + s * 0.15 * size) }, Enum.EasingStyle.Quart, Enum.EasingDirection.In, contact * 0.62)
		tween(j, 0.16, { ImageTransparency = 1, Size = UDim2.fromScale(size * 1.15, size * 0.57) }, nil, Enum.EasingDirection.In, contact + 0.26)
	end
end

FX.Bite = function(c)
	local b = board(follow(c.Root, mouth(c)), c.S, 1.2)
	chomp(b, c, c.Contact, 1, 0, 0)
	pop(b, Art.Pow, Art.PowIn, c.Look[1], c.Look[2], { Size = 1.3, Delay = c.Contact, Hold = 0.2, Z = 1 })
	word(b, "CHOMP!", c.Look[2], { Delay = c.Contact, Y = -0.1 })
	sound(c, "MeleeWhoosh", 0.8, 0.7)
	task.delay(c.Contact, function()
		punch(c, 0.42, -5)
		sound(c, "DinoBite", 1.5, c.Pitch)
		sound(c, "Bonk", 0.5, c.Pitch * 0.7)
	end)
end

FX.Swipe = function(c)
	c.Flip = math.random() < 0.5
	local b = board(follow(c.Root, mouth(c)), c.S * 1.15, 1.2)
	pop(b, Art.Claws, Art.ClawsIn, c.Look[1], c.Look[2], { Size = 1.15, Delay = c.Contact * 0.75, Hold = 0.18, Z = 3, Rotation = math.random(-12, 12), Flip = c.Flip })
	word(b, "SLASH!", c.Look[2], { Delay = c.Contact, Y = 0 })
	sound(c, "MeleeWhoosh", 0.9, 0.85)
	task.delay(c.Contact, function()
		punch(c, 0.4, -5)
		sound(c, "ClawSlash", 1.4, c.Pitch)
	end)
end

FX.Headbutt = function(c)
	local b = board(follow(c.Root, mouth(c, 0.3)), c.S * 1.1, 1.2)
	pop(b, Art.Pow, Art.PowIn, c.Look[1], c.Look[2], { Size = 1.35, Delay = c.Contact, Hold = 0.2 })
	pop(b, Art.Shout, nil, WHITE, WHITE, { Size = 1.7, Delay = c.Contact + 0.03, Hold = 0.02, Z = 1 })
	word(b, "BONK!", WHITE, { Delay = c.Contact, Y = 0 })
	sound(c, "MeleeWhoosh", 0.8, 0.6)
	task.delay(c.Contact, function()
		punch(c, 0.55, -6)
		sound(c, "Bonk", 1.5, c.Pitch * 0.9)
	end)
end

FX.TailWhip = function(c)
	swoosh(c.Root, -c.Size * 0.1, math.max(c.Size * 1.5, 6), c.Look, 0.5, 0.7)
	local b = board(follow(c.Root, mouth(c, 0.2)), c.S, 1.2)
	pop(b, Art.Pow, Art.PowIn, c.Look[1], c.Look[2], { Delay = c.Contact, Z = 2 })
	word(b, "WHACK!", c.Look[2], { Delay = c.Contact })
	sound(c, "MeleeWhoosh", 1, 0.6)
	task.delay(c.Contact, function()
		punch(c, 0.5, -5)
		sound(c, "TailWhack", 1.4, c.Pitch)
	end)
end

FX.TailSweep = function(c)
	local r = math.max(c.Radius or c.Size, c.Size * 1.35)
	swoosh(c.Root, -c.Size * 0.12, r * 1.15, c.Look, 0.72, 1)
	task.delay(0.09, swoosh, c.Root, -c.Size * 0.3, r * 0.85, { c.Look[2], WHITE }, 0.62, 1)
	local b = board(follow(c.Root, Vector3.new(0, c.Size * 0.95, 0)), c.S, 1.4)
	word(b, "WHOOSH!", c.Look[2], { Delay = 0.12, Y = 0.5, Hold = 0.4 })
	sound(c, "TailWhack", 1.2, c.Pitch * 0.8)
	sound(c, "LeapWhoosh", 1.2, 0.8)
	punch(c, 0.45, 8)
	local at = feet(c)
	for i = 0, 5 do
		-- dust thrown up behind the tail as it comes round
		task.delay(i * 0.08, function()
			local a = i / 6 * math.pi * 2
			puffs(at + Vector3.new(math.cos(a) * r * 0.8, 0.5, math.sin(a) * r * 0.8), 2, c.Size * 0.28, c.Size)
		end)
	end
	task.delay(0.35, function()
		punch(c, 0.4)
		groundRing(at, r * 1.2, WHITE, 0.45)
	end)
end

FX.Roar = function(c)
	local far = math.clamp((c.Radius or 30) * 1.7, c.S * 2, 90)
	task.delay(0.12, function()
		if not c.Root.Parent then
			return
		end
		mine = c.Own
		local at = follow(c.Root, mouth(c, 0.25))
		shouts(at, c.S * 0.4, far, { c.Look[1], c.Look[2], WHITE, c.Look[1], c.Look[2] }, 0.17, 0.62)
		local b = board(follow(c.Root, mouth(c, 0.2) + Vector3.new(0, c.Size * 0.5, 0)), c.S * 1.2, 1.8)
		word(b, c.Word or "ROOOAR!", c.Look[2], { Y = 0.8, Hold = 0.85, Width = 1.7, Height = 0.4 })
		local g = feet(c)
		for i = 0, 2 do
			task.delay(i * 0.2, groundRing, g, c.Radius or 30, if i == 1 then c.Look[2] else WHITE, 0.6)
		end
		puffs(g + Vector3.new(0, 1, 0), 10, c.Size * 0.3, c.Size * 2.2)
		if c.Own then
			DinoFx.Lines(1.2, WHITE, 0.9)
		end
		sound(c, "Stomp", 0.7, 0.6)
		punch(c, 0.85, 12)
		mine = false
		for i = 1, 5 do
			task.delay(i * 0.18, punch, c, 0.32)
		end
	end)
end

FX.PackCall = function(c)
	c.Word = "AWOOO!"
	c.Radius = math.max(20, c.Size * 3)
	FX.Roar(c)
end

FX.Stomp = function(c)
	local land = 0.42
	sound(c, "LeapWhoosh", 1, 0.7)
	task.delay(land, function()
		if not c.Root.Parent then
			return
		end
		local r = c.Radius or c.Size
		local at = feet(c)
		Vfx.Stomp(at + Vector3.new(0, 1, 0), { Radius = r, Fire = c.Look == LOOKS.Fire, Shake = 0 })
		rocks(at, r, c.Size, if c.Look == LOOKS.Base then rgb(150, 112, 74) else c.Look[1])
		groundRing(at, r * 1.15, c.Look[2], 0.5)
		task.delay(0.12, groundRing, at, r * 1.35, WHITE, 0.5)
		puffs(at + Vector3.new(0, 1, 0), 14, c.Size * 0.42, r * 2.2)
		mine = c.Own
		local b = board(follow(c.Root, mouth(c, 0.1) - Vector3.new(0, c.Size * 0.35, 0)), c.S * 1.2, 1.5)
		mine = false
		pop(b, Art.Pow, Art.PowIn, c.Look[1], c.Look[2], { Size = 1.15, Hold = 0.16 })
		word(b, "BOOM!", WHITE, { Y = 0.02, Hold = 0.45, Height = 0.38 })
		if c.Own then
			DinoFx.Lines(0.45, WHITE, 0.9)
		end
		sound(c, "Stomp", 1.4, 0.75)
		sound(c, "DinoBodyFall", 1.2, 0.8)
		punch(c, 1, 10)
		task.delay(0.18, punch, c, 0.4)
	end)
end

FX.BiteShake = function(c)
	local b = board(follow(c.Root, mouth(c)), c.S * 1.15, 1.8)
	sound(c, "MeleeWhoosh", 0.9, 0.6)
	for i = 0, 3 do
		local t = c.Contact * 0.8 + i * 0.19
		local dx, dy = (if i % 2 == 0 then -1 else 1) * 0.09, (i % 3 - 1) * 0.06
		task.delay(t - 0.12, function()
			if b.Parent then
				chomp(b, c, 0.12, 0.95 + i * 0.07, dx, dy)
			end
		end)
		pop(b, Art.Pow, Art.PowIn, c.Look[1], c.Look[2], { Size = 1 + i * 0.13, Delay = t, Hold = 0.05, Z = 1, At = UDim2.fromScale(0.5 + dx, 0.5 + dy) })
		task.delay(t, function()
			punch(c, 0.38 + i * 0.05, if i == 3 then -10 else -3)
			sound(c, "DinoBite", 1.3, c.Pitch * (0.9 + i * 0.07))
		end)
	end
	word(b, "CRUNCH!", c.Look[2], { Delay = c.Contact, Hold = 0.7, Y = -0.12, Height = 0.34 })
	if c.Own then
		DinoFx.Lines(0.8, c.Look[2], 0.75)
	end
end

-- running moves: rings of air pushed ahead, dust behind, speed lines on your screen
local function rush(c, seconds: number, rings: boolean)
	if c.Own then
		DinoFx.Lines(seconds, WHITE, if rings then 0.95 else 0.7)
	end
	local tail = follow(c.Root, Vector3.new(0, -c.Size * 0.1, c.Size * 0.3))
	Vfx.Reap(tail, seconds + 0.5)
	local endAt = os.clock() + seconds
	task.spawn(function()
		local i = 0
		while os.clock() < endAt and c.Root.Parent do
			i += 1
			puffs(feet(c) + Vector3.new(0, 0.6, 0), 2, c.Size * 0.3, c.Size * 0.8)
			if rings then
				shouts(follow(c.Root, mouth(c, 0.2) - Vector3.new(0, c.Size * 0.15, 0)), c.S * 0.45, c.S * 1.35, { if i % 2 == 0 then c.Look[1] else c.Look[2] }, 0, 0.3)
			end
			task.wait(if rings then 0.16 else 0.22)
		end
	end)
end

FX.Charge = function(c)
	rush(c, c.Duration or 1.4, true)
	local b = board(follow(c.Root, mouth(c) + Vector3.new(0, c.Size * 0.4, 0)), c.S, 1.4)
	word(b, "CHARGE!", c.Look[2], { Y = 0.2, Hold = 0.5, Width = 1.6 })
	sound(c, "DashWhoosh", 1.4, 0.7)
	sound(c, "DinoAbility", 1.2, c.Pitch)
	punch(c, 0.5, 14)
	task.delay(0.35, punch, c, 0.3, 5)
	task.delay(0.8, punch, c, 0.3, 5)
end

FX.Sprint = function(c)
	rush(c, math.min(c.Duration or 3, 6), false)
	local b = board(follow(c.Root, Vector3.new(0, c.Size * 0.9, 0)), c.S, 1.3)
	word(b, "ZOOM!", c.Look[2], { Y = 0.4 })
	shouts(follow(c.Root, Vector3.zero), c.S * 0.5, c.S * 2, { c.Look[2], WHITE }, 0.08, 0.35)
	sound(c, "DashWhoosh", 1.4, 1)
	punch(c, 0.3, 14)
end

local function landed(c): boolean
	local hum = c.Root.Parent and c.Root.Parent:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.FloorMaterial ~= Enum.Material.Air
end

local function leap(c, start: string, finish: string)
	puffs(feet(c) + Vector3.new(0, 0.6, 0), 8, c.Size * 0.4, c.Size * 2)
	local b = board(follow(c.Root, Vector3.new(0, c.Size * 0.9, 0)), c.S, 1.2)
	word(b, start, c.Look[2], { Y = 0.4 })
	if c.Own then
		DinoFx.Lines(0.7, WHITE, 0.95)
	end
	sound(c, "LeapWhoosh", 1.3, 1)
	sound(c, "DinoAbility", 1.1, c.Pitch)
	punch(c, 0.25, 14)
	task.spawn(function()
		-- the slam, when it really lands
		task.wait(0.3)
		local t = 0.3
		while t < 1.3 and c.Root.Parent and not landed(c) do
			t += task.wait()
		end
		if not c.Root.Parent then
			return
		end
		local at = feet(c)
		local r = math.max(c.Size * 1.5, 8)
		Vfx.Stomp(at + Vector3.new(0, 1, 0), { Radius = r, Shake = 0 })
		groundRing(at, r * 1.2, c.Look[2], 0.45)
		puffs(at + Vector3.new(0, 0.8, 0), 10, c.Size * 0.42, r * 2)
		mine = c.Own
		local hit = board(follow(c.Root, mouth(c, 0.3)), c.S * 1.35, 1.4)
		mine = false
		pop(hit, Art.Pow, Art.PowIn, c.Look[2], WHITE, { Size = 1.15, Z = 1 })
		pop(hit, Art.Claws, Art.ClawsIn, c.Look[1], c.Look[2], { Size = 1.05, Hold = 0.2, Z = 3, Rotation = 0 })
		word(hit, finish, WHITE, { Y = -0.02, Hold = 0.4 })
		sound(c, "ClawSlash", 1.5, c.Pitch)
		sound(c, "DinoBodyFall", 1, 1.1)
		punch(c, 0.7, -8)
	end)
end

FX.Pounce = function(c)
	leap(c, "JUMP!", "SLASH!")
end
FX.DiveBomb = function(c)
	leap(c, "DIVE!", "KABOOM!")
end

FX.Snatch = function(c)
	local b = board(follow(c.Root, mouth(c, 0.1) - Vector3.new(0, c.Size * 0.4, 0)), c.S * 1.3, 1.3)
	pop(b, Art.Claws, Art.ClawsIn, c.Look[1], c.Look[2], { Size = 1.1, Delay = 0.08, Hold = 0.2, Z = 3 })
	pop(b, Art.Claws, Art.ClawsIn, c.Look[1], c.Look[2], { Size = 1.1, Delay = 0.16, Hold = 0.2, Z = 5, Flip = true })
	word(b, "GOTCHA!", c.Look[2], { Delay = 0.15, Width = 1.5 })
	sound(c, "ClawSlash", 1.3, c.Pitch)
	punch(c, 0.5, -6)
end

FX.Spit = function(c)
	local from = (c.Root.CFrame * CFrame.new(mouth(c, 0.1))).Position
	local to = c.Aim or from + c.Root.CFrame.LookVector * 30
	local b = board(follow(c.Root, mouth(c, 0.15)), c.S * 0.9, 1)
	pop(b, Art.Pow, Art.PowIn, c.Look[1], c.Look[2], { Size = 0.9, Hold = 0.06 })
	word(b, if c.Laser then "ZAP!" else "PTOOEY!", c.Look[2], { Y = -0.1 })
	punch(c, 0.3, 6)
	sound(c, "Spit", 1.2, 0.9)
	Vfx.Projectile(from, to, {
		Color = c.Look[1], Size = math.clamp(c.Size * 0.32, 1.8, 4), Time = 0.36, Arc = math.min(6, (to - from).Magnitude * 0.12), Fire = false,
		OnArrive = function(at)
			Vfx.Splash(at, 3, c.Look[1])
			Vfx.Emit("Bubbles", at, 10, { Color = c.Look[2], Scale = 2, Spread = 70 })
			local g, n = Vfx.Ground(at + Vector3.new(0, 2, 0), 8)
			if g then
				Vfx.Decal(g, n, { Texture = Vfx.Tex.Splash, Size = 16, Color = c.Look[1], Glow = true, Alpha = 0.05, Life = 3, FadeAt = 0.5, Grow = 0.15 })
			end
			local hit = board(Vfx.AttachAt(at + Vector3.new(0, 2, 0)), 14, 1.2)
			pop(hit, Art.Pow, Art.PowIn, c.Look[1], c.Look[2], { Size = 1.1, Hold = 0.15 })
			word(hit, "SPLAT!", c.Look[2], { Y = 0 })
			punch(c, 0.35)
		end,
	})
end

-- fat cartoon flames roll out of the mouth and swell until they hit the ground
local function flames(c, seconds: number, range: number)
	local gap = if Vfx.Quality() < 1 then 0.12 else 0.07
	local fire = LOOKS.Fire
	for i = 0, math.floor(seconds / gap) do
		task.delay(0.05 + i * gap, function()
			if not c.Root.Parent then
				return
			end
			local from = (c.Root.CFrame * CFrame.new(mouth(c, 0.1))).Position
			local look = c.Root.CFrame.LookVector
			local to = from + look * range * 1.5 + Vector3.new(0, (math.random() - 0.35) * range * 0.25, 0) + c.Root.CFrame.RightVector * (math.random() - 0.5) * range * 0.7
			local at = Vfx.AttachAt(from)
			local life = 0.55
			local big = math.max(c.S * 1.2, range * 0.95)
			local b = board(at, big, life)
			local out = pic(b, Art.Puff, if i % 2 == 0 then rgb(255, 70, 20) else rgb(255, 122, 20), 1)
			local inner = pic(b, Art.Puff, if i % 3 == 0 then WHITE else fire[2], 2)
			out.Rotation, inner.Rotation = math.random(0, 359), math.random(0, 359)
			Vfx.Animate(life, function(k)
				at.WorldPosition = from:Lerp(to, 1 - (1 - k) ^ 1.5)
				local s = 0.36 + 0.64 * math.min(k * 1.5, 1)
				local fade = math.clamp((k - 0.65) / 0.35, 0, 1)
				out.Size, inner.Size = UDim2.fromScale(s, s), UDim2.fromScale(s * 0.62, s * 0.62)
				out.Rotation += 4
				out.ImageTransparency, inner.ImageTransparency = fade, math.clamp((k - 0.45) / 0.35, 0, 1)
			end)
		end)
	end
end

FX.FireBreath = function(c)
	local seconds = c.Duration or 1.5
	flames(c, seconds, c.Range or 28)
	sound(c, "Roar", 0.7, 1.3)
	local b = board(follow(c.Root, mouth(c, 0.1) + Vector3.new(0, c.Size * 0.4, 0)), c.S * 1.1, seconds + 0.6)
	word(b, "FWOOOSH!", LOOKS.Fire[2], { Y = 0.2, Hold = seconds * 0.6, Width = 1.7 })
	if c.Own then
		DinoFx.Lines(seconds, rgb(255, 190, 90), 0.8)
	end
	punch(c, 0.5, 9)
	for i = 1, math.floor(seconds / 0.2) do
		task.delay(i * 0.2, punch, c, 0.24)
	end
end

local function bubble(c, seconds: number, color: Color3)
	-- blocky shield plates circle the body, with a clear bubble inside
	local n = if Vfx.Quality() < 1 then 6 else 8
	local plates = {}
	local w = c.Size * 0.42
	for i = 1, n do
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material = Enum.Material.Neon
		p.Color = if i % 2 == 0 then color else color:Lerp(WHITE, 0.5)
		p.Transparency = 0.15
		p.Size = Vector3.new(w, w * 1.5, w * 0.16)
		p.CFrame = c.Root.CFrame
		p.Parent = Vfx.Folder()
		plates[i] = p
	end
	Vfx.Animate(seconds, function(k)
		if not c.Root.Parent then
			return
		end
		local t = os.clock() * 2.4
		local open = math.min(k * seconds / 0.25, 1, (1 - k) * seconds / 0.25)
		for i, p in plates do
			local a = i / n * math.pi * 2 + t
			p.CFrame = CFrame.new(c.Root.Position) * CFrame.Angles(0, a, 0) * CFrame.new(0, math.sin(t * 1.3 + i) * c.Size * 0.06, -c.Size * 1.15 * open)
		end
	end, function()
		for _, p in plates do
			p:Destroy()
		end
	end)
end

FX.Shell = function(c)
	local blue = if c.Look == LOOKS.Base then rgb(70, 160, 255) else c.Look[1]
	bubble(c, math.min(c.Duration or 5, 12), blue)
	shouts(follow(c.Root, Vector3.zero), c.S * 0.6, c.S * 2.2, { blue, WHITE }, 0.1, 0.4)
	local b = board(follow(c.Root, Vector3.new(0, c.Size * 0.9, 0)), c.S, 1.4)
	word(b, "SHIELD!", rgb(190, 228, 255), { Y = 0.4, Hold = 0.5, Width = 1.6 })
	sound(c, "DinoBuff", 1.3, 1)
	sound(c, "Bonk", 0.8, 0.7)
	punch(c, 0.35, 5)
end

FX.Stealth = function(c)
	for i = 0, 2 do
		task.delay(i * 0.08, puffs, c.Root.Position + Vector3.new(0, (i - 1) * c.Size * 0.3, 0), 9, c.Size * 0.7, c.Size * 1.6, if i == 1 then rgb(190, 150, 255) else rgb(112, 78, 190), 180)
	end
	local b = board(follow(c.Root, Vector3.new(0, c.Size * 0.7, 0)), c.S, 1.3)
	word(b, "POOF!", rgb(226, 190, 255), { Y = 0.4 })
	sound(c, "DinoBuff", 1.2, 0.7)
	punch(c, 0.25, 6)
end

FX.Hum = function(c)
	local green, pale = rgb(70, 220, 100), rgb(214, 255, 200)
	local r = c.Radius or 25
	shouts(follow(c.Root, Vector3.new(0, c.Size * 0.3, 0)), c.S * 0.5, r * 1.5, { green, pale, green }, 0.2, 0.7)
	local at = feet(c)
	task.delay(0.1, groundRing, at, r, pale, 0.8)
	Vfx.Heal(at + Vector3.new(0, 1, 0), { Color = green, Scale = math.clamp(c.Size / 4, 1.5, 4) })
	Vfx.Emit("Plus", c.Root.Position, 14, { Color = pale, Scale = math.clamp(c.Size / 4, 1.5, 4), Spread = 180, Speed = 2 })
	local b = board(follow(c.Root, Vector3.new(0, c.Size * 0.9, 0)), c.S, 1.6)
	word(b, "HEAL!", pale, { Y = 0.4, Hold = 0.6 })
	sound(c, "DinoHeal", 1.3, 1)
	punch(c, 0.2, 5)
end

FX.Lure = function(c)
	local at = feet(c)
	for i = 0, 2 do
		task.delay(i * 0.3, groundRing, at, math.min(c.Radius or 60, 90), if i % 2 == 0 then LOOKS.Glow[1] else LOOKS.Glow[2], 0.9)
	end
	shouts(follow(c.Root, mouth(c, 0)), c.S * 0.4, c.S * 2.6, { LOOKS.Glow[1], LOOKS.Glow[2] }, 0.2, 0.6)
	local b = board(follow(c.Root, Vector3.new(0, c.Size * 0.9, 0)), c.S, 1.6)
	word(b, "PIIING!", LOOKS.Glow[2], { Y = 0.4, Hold = 0.6 })
	sound(c, "ScanPulse", 1.2, 1)
	punch(c, 0.2, 6)
end

FX.Flight = function(c)
	local at = feet(c)
	puffs(at + Vector3.new(0, 0.8, 0), 12, c.Size * 0.5, c.Size * 3)
	groundRing(at, c.Size * 2.4, WHITE, 0.5)
	local b = board(follow(c.Root, Vector3.new(0, c.Size * 0.7, 0)), c.S, 1.2)
	word(b, "FLAP!", c.Look[2], { Y = 0.4 })
	sound(c, "LeapWhoosh", 1.4, 0.9)
	punch(c, 0.25, 9)
end

-- `kind`: an attack style (Bite, Swipe, Headbutt, TailWhip) or an ability type (Config.DinoMode)
function DinoFx.Play(kind: string, model: Model, o: { Own: boolean?, Radius: number?, Duration: number?, Range: number?, Aim: Vector3?, Word: string? }?)
	local root = model.PrimaryPart
	local fx = FX[kind]
	if not root or not fx or Vfx.Lod(root.Position) <= 0 then
		return
	end
	local opts = o or {}
	local size = model:GetAttribute("Size") or 6
	local c = {
		Model = model, Root = root, Size = size, Look = look(model), Own = opts.Own == true, Radius = opts.Radius, Duration = opts.Duration, Range = opts.Range, Aim = opts.Aim, Word = opts.Word,
		S = math.clamp(size * 1.3, 5.5, 44), -- how wide the big sprites are
		Contact = 0.2, -- when the teeth meet (matches the pose in DinoClient)
		Pitch = math.clamp(1.3 - size * 0.022, 0.6, 1.25),
		Laser = model:GetAttribute("Species") == "TinRobot",
	}
	mine = c.Own
	local ok, err = pcall(fx, c)
	mine = false
	if not ok then
		warn("[DinoFx]", kind, err)
	end
end

-- Something you hit: a burst right on it, the damage in big numbers, and a jolt.
local recent, recentAt = 0, 0
function DinoFx.Hit(pos: Vector3, d: { Damage: number?, Killed: boolean? }, model: Model?)
	local now = os.clock()
	if now - recentAt > 0.12 then
		recent, recentAt = 0, now
	end
	recent += 1
	if recent > 6 then
		return
	end
	local size = if model then (model:GetAttribute("Size") or 6) else 6
	local l = if model then look(model) else LOOKS.Base
	local dmg = math.floor(d.Damage or 0)
	local big = d.Killed or dmg >= 20
	local s = math.clamp(size * (if big then 0.75 else 0.45), 4, 24)
	local b = board(Vfx.AttachAt(pos), s, 1.2)
	pop(b, Art.Pow, Art.PowIn, if d.Killed then rgb(255, 60, 80) else l[1], l[2], { Size = 1.2, Hold = if d.Killed then 0.22 else 0.1 })
	word(b, if d.Killed then "KO!" else tostring(math.max(1, dmg)), if d.Killed then rgb(255, 236, 90) else WHITE, { Y = 0.3, Hold = 0.4, Height = 0.55 })
	Vfx.Emit("Debris", pos, if big then 8 else 3, { Color = l[2], Scale = size / 9, Spread = 100 })
	CameraShake.AddTrauma(if d.Killed then 0.5 elseif big then 0.3 else 0.12)
	local Sfx = require(Controllers.SfxController)
	Sfx.Fx("Bonk", nil, if big then 0.7 else 0.35, 0.8 + math.random() * 0.25)
	if d.Killed then
		require(Controllers.CameraController).FovPunch(-6)
		Sfx.Fx("Sparkle", nil, 0.6, 1.1)
	end
end

-- Loads the pictures before the first bite (called when you're about to be a dino).
local loaded = false
function DinoFx.Preload()
	if loaded then
		return
	end
	loaded = true
	task.spawn(function()
		local list = {}
		for _, id in Art do
			local i = Instance.new("ImageLabel")
			i.Image = id
			table.insert(list, i)
		end
		local sheet = Instance.new("ImageLabel")
		sheet.Image = Icons.Sheets[7]
		table.insert(list, sheet)
		game:GetService("ContentProvider"):PreloadAsync(list)
	end)
end

return DinoFx
