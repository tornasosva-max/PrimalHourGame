-- DinoHud (v168): the screen while you play as a dino. Pictures first, almost no words.
--   PC      one bar at the bottom: BITE + your 3 powers as big picture buttons with their keys, your health
--           over it, and three small buttons (SIDE, EVOLVE, HUMAN) beside it
--   phones  a small health card at the top left (the powers are round buttons in UI/MobileControls)
--   both    the clock of the free T-Rex turn, big words under the crosshair (Say), the YOU ARE A ...! moment
-- DinoModeController calls Update every frame.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Dinos = require(Shared.Config.Dinos).List
local DinoMode = require(Shared.Config.DinoMode)
local Icons = require(Shared.Config.Icons)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local Cartoon = require(UI.Cartoon)
local State = require(Controllers.State)
local Device = require(Controllers.Device)

local player = Players.LocalPlayer
local DinoHud = {}

local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local INK = rgb(18, 16, 43)
local CENTER = Enum.TextXAlignment.Center
local COLORS = { [0] = rgb(255, 74, 52), rgb(255, 160, 24), rgb(38, 134, 255), rgb(156, 84, 255) }
DinoHud.ICONS = {
	Bite = "AbBite", BiteShake = "AbShake", Roar = "AbRoar", TailSweep = "AbTail", Stomp = "AbStomp", Charge = "AbCharge", Pounce = "AbPounce",
	Spit = "AbSpit", Flight = "AbFly", DiveBomb = "AbDive", Snatch = "AbSnatch", PackCall = "AbPack", Sprint = "SprintSpeed",
	FireBreath = "Fire", Shell = "DamageReduction", Stealth = "Stealth", Hum = "ConsumableHeal", Lure = "ScanRadius",
}

local gui: ScreenGui? = nil
local h = {} :: any -- the parts
local used: { [number]: boolean } = {} -- which attacks you've tried (the glow shows you the next one)

local function tween(o: Instance, t: number, props: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end

local function controller()
	return require(Controllers.DinoModeController)
end

-- a little white key cap
local function keyCap(parent: Instance, text: string, size: number, pos: UDim2)
	local k = Instance.new("Frame")
	k.Name = "Key"
	k.BackgroundColor3 = WHITE
	k.AnchorPoint = Vector2.new(0.5, 0.5)
	k.Position = pos
	k.Size = UDim2.fromOffset(math.max(size, #text * size * 0.52 + 10), size)
	k.ZIndex = 12
	k.Parent = parent
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 8)
	c.Parent = k
	local s = Instance.new("UIStroke")
	s.Color = INK
	s.Thickness = 2.5
	s.Parent = k
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.FontFace = Cartoon.Title
	l.Text = text
	l.TextSize = math.floor(size * 0.66)
	l.TextColor3 = INK
	l.Size = UDim2.fromScale(1, 1)
	l.ZIndex = 13
	l.Parent = k
	return k
end

local function buildPc(root: Frame)
	local W = 640
	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.BackgroundTransparency = 1
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -10)
	bar.Size = UDim2.fromOffset(W, 178)
	bar.Parent = root
	local scale = Instance.new("UIScale")
	scale.Parent = bar
	h.pc, h.pcScale = bar, scale

	-- health: a heart, one fat bar, the name and level on it
	local _, setHp = Cartoon.Bar(bar, rgb(70, 222, 92), { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 4), Size = UDim2.fromOffset(400, 30), ZIndex = 3 })
	h.setHp = setHp
	Cartoon.Icon(bar, "Heart", 44, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, -200, 0, 19), ZIndex = 6 })
	h.name = Cartoon.TitleText(bar, "", 18, { TextXAlignment = CENTER, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 6, 0, 7), Size = UDim2.fromOffset(330, 22), ZIndex = 7 })
	-- stamina (blue) and XP (purple): two thin bars
	local _, setStam = Cartoon.Bar(bar, rgb(70, 190, 255), { Position = UDim2.new(0.5, -176, 0, 38), Size = UDim2.fromOffset(182, 11), ZIndex = 3 })
	h.stamBar, h.setStam = nil, setStam
	local xpBar, setXp = Cartoon.Bar(bar, rgb(200, 110, 255), { Position = UDim2.new(0.5, 14, 0, 38), Size = UDim2.fromOffset(182, 11), ZIndex = 3 })
	h.xpBar, h.setXp = xpBar, setXp

	-- BITE and the three powers
	h.slots = {}
	local x = W / 2 - 212
	for i = 0, 3 do
		local s = if i == 0 then 108 else 92
		local b = Cartoon.Card(bar, COLORS[i], { Name = "Slot" .. i, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0, x + s / 2, 1, -4), Size = UDim2.fromOffset(s, s), SliceScale = 0.36, ZIndex = 2 }, true) :: any
		x += s + 14
		Cartoon.Bouncy(b)
		b.Activated:Connect(function()
			controller().Use(i)
		end)
		local pop = Instance.new("UIScale")
		pop.Name = "Pop"
		local icon = Cartoon.Icon(b, "AbBite", s * 0.74, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.44), ZIndex = 4 })
		pop.Parent = icon
		local name = Cartoon.TitleText(b, "", 15, { TextXAlignment = CENTER, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -5), Size = UDim2.new(1, 2, 0, 18), ZIndex = 9 })
		-- recharging: a dark sheet that runs down, with the seconds
		local clip = Instance.new("Frame")
		clip.BackgroundTransparency = 1
		clip.ClipsDescendants = true
		clip.Size = UDim2.fromScale(1, 0)
		clip.ZIndex = 6
		clip.Parent = b
		local sheet = Cartoon.Card(clip, INK, { Name = "Sheet", Size = UDim2.fromOffset(s, s), SliceScale = 0.36, ImageTransparency = 0.32, ZIndex = 6 })
		sheet.Active = false
		local secs = Cartoon.TitleText(b, "", 40, { TextXAlignment = CENTER, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromScale(1, 0.5), ZIndex = 8 })
		keyCap(b, if i == 0 then "CLICK" else tostring(i), 28, UDim2.new(0, if i == 0 then 22 else 8, 0, 4))
		-- "try this one!"
		local glow = Cartoon.Burst(b, rgb(255, 236, 120), s * 1.9, { ImageTransparency = 0.1, ZIndex = 1, Visible = false })
		local try = Cartoon.Sticker(b, "TRY IT!", rgb(255, 58, 78), 66, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -8, 0, 2), Visible = false, ZIndex = 12 })
		h.slots[i] = { Try = try, Button = b, Icon = icon, Pop = pop, Name = name, Clip = clip, Secs = secs, Glow = glow, Ready = true }
	end

	-- the small ones
	h.small = {}
	for i, d in {
		{ "Side", "DamageReduction", "SIDE", "G", rgb(70, 170, 255), function() controller().ToggleSide() end },
		{ "Evolve", "Skills", "EVOLVE", "P", rgb(255, 180, 40), function() controller().ToggleEvolve() end },
		{ "Human", "Ranger", "HUMAN", "H", rgb(120, 200, 90), function() controller().TurnHuman() end },
	} do
		local b = Cartoon.Card(bar, d[5], { Name = d[1], AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, x + 4, 1, -4 - (3 - i) * 44), Size = UDim2.fromOffset(118, 40), SliceScale = 0.26, ZIndex = 2 }, true) :: any
		Cartoon.Bouncy(b)
		b.Activated:Connect(d[6])
		local icon = Cartoon.Icon(b, d[2], 28, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 22, 0.5, -1), ZIndex = 4 })
		local l = Cartoon.TitleText(b, d[3], 15, { Position = UDim2.new(0, 40, 0.5, -10), Size = UDim2.new(1, -46, 0, 18), ZIndex = 4 })
		keyCap(b, d[4], 22, UDim2.new(1, -4, 0, 4))
		h.small[d[1]] = { Button = b, Label = l, Icon = icon }
	end
end

local function buildPhone(root: Frame)
	local card = Instance.new("Frame")
	card.Name = "PhoneCard"
	card.BackgroundTransparency = 1
	card.Position = UDim2.fromOffset(8, 4)
	card.Size = UDim2.fromOffset(236, 92)
	card.Visible = false
	card.Parent = root
	local scale = Instance.new("UIScale")
	scale.Parent = card
	h.phone, h.phoneScale = card, scale
	Cartoon.Soft(card, rgb(32, 40, 118), { Size = UDim2.fromScale(1, 1), ZIndex = 1 })
	h.pName = Cartoon.TitleText(card, "", 17, { Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -24, 0, 20), ZIndex = 4 })
	local _, set = Cartoon.Bar(card, rgb(70, 222, 92), { Position = UDim2.fromOffset(30, 31), Size = UDim2.new(1, -42, 0, 18), ZIndex = 3 })
	h.setHpPhone = set
	Cartoon.Icon(card, "Heart", 30, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(24, 40), ZIndex = 6 })
	local b = Cartoon.GlossButton({ Parent = card, Name = "TurnHuman", Text = "TURN HUMAN", Icon = "Ranger", IconSize = 24, Color = rgb(120, 200, 90), Position = UDim2.fromOffset(10, 55), Size = UDim2.new(1, -20, 0, 31), TextSize = 15, ZIndex = 4 })
	b.Activated:Connect(function()
		controller().TurnHuman()
	end)
end

local function build()
	local g = Instance.new("ScreenGui")
	g.Name = "PH_DinoHUD"
	g.ResetOnSpawn = false
	g.DisplayOrder = 9
	g.Enabled = false
	local root = Instance.new("Frame")
	root.Name = "Root"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = g
	h.root = root
	buildPc(root)
	buildPhone(root)

	-- free turn: how long you're still a T-Rex
	local timer = Cartoon.Card(root, rgb(255, 122, 30), { Name = "FreeTimer", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 92), Size = UDim2.fromOffset(196, 48), SliceScale = 0.3, ZIndex = 3, Visible = false })
	local ts = Instance.new("UIScale")
	ts.Parent = timer
	Cartoon.Icon(timer, "DinoHead", 46, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 28, 0.5, -3), ZIndex = 5 })
	h.timer, h.timerScale = timer, ts
	h.timerText = Cartoon.TitleText(timer, "", 28, { TextXAlignment = CENTER, Position = UDim2.fromOffset(52, 7), Size = UDim2.new(1, -62, 0, 32), ZIndex = 5 })

	-- big words under the crosshair
	h.say = Cartoon.TitleText(root, "", 34, { TextXAlignment = CENTER, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.6), Size = UDim2.fromOffset(500, 42), TextTransparency = 1, ZIndex = 8 })
	h.sayStroke = h.say:FindFirstChildOfClass("UIStroke")
	h.hungry = Cartoon.Sticker(root, "HUNGRY! BITE!", rgb(255, 58, 78), 92, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, -300, 1, -110), Visible = false, ZIndex = 8 })

	g.Parent = player:WaitForChild("PlayerGui")
	gui = g
	local function fit()
		local vp = workspace.CurrentCamera.ViewportSize
		local phone = Device.IsMobile()
		h.isPhone = phone
		h.pc.Visible = not phone
		h.phone.Visible = phone
		h.pcScale.Scale = math.clamp(math.min(vp.X / 1366, vp.Y / 768), 0.6, 1.2)
		h.phoneScale.Scale = math.clamp(vp.Y / 430, 0.7, 1)
		h.timerScale.Scale = if phone then 0.72 else math.clamp(vp.Y / 768, 0.7, 1.15)
		h.timer.Position = UDim2.new(0.5, 0, 0, if phone then 6 else 14) -- (the clock and compass are away)
		h.hungry.Position = if phone then UDim2.fromOffset(300, 110) else UDim2.new(0.5, -300 * h.pcScale.Scale, 1, -60)
	end
	h.fit = fit
	fit()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
end

-- The first power you haven't tried yet (it glows), only while you're new to being a dino.
function DinoHud.Hint(): number?
	if not player:GetAttribute("DinoFree") then
		return nil
	end
	for i = 0, 3 do
		if not used[i] then
			return i
		end
	end
	return nil
end

function DinoHud.Used(slot: number)
	used[slot] = true
	local s = h.slots and h.slots[slot]
	if s then
		s.Pop.Scale = 1.45
		tween(s.Pop, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	end
end

-- pressed too early: the button shakes its head
function DinoHud.NotReady(slot: number)
	local s = h.slots and h.slots[slot]
	if s and not s.Shaking then
		s.Shaking = true
		task.spawn(function()
			for i = 1, 4 do
				s.Button.Rotation = if i % 2 == 0 then -6 else 6
				task.wait(0.045)
			end
			s.Button.Rotation = 0
			s.Shaking = false
		end)
	end
end

local sayId = 0
function DinoHud.Say(text: string, color: Color3)
	if not gui then
		return
	end
	sayId += 1
	local id = sayId
	local l = h.say :: TextLabel
	l.Text = text
	l.TextColor3 = color
	l.TextTransparency = 0
	l.TextStrokeTransparency = 0
	if h.sayStroke then
		h.sayStroke.Transparency = 0
	end
	l.TextSize = 46
	tween(l, 0.16, { TextSize = 34 })
	task.delay(0.8, function()
		if id == sayId then
			tween(l, 0.25, { TextTransparency = 1, TextStrokeTransparency = 1 })
			if h.sayStroke then
				tween(h.sayStroke, 0.25, { Transparency = 1 })
			end
		end
	end)
end

-- YOU ARE A T-REX! Huge letters over your new body for a moment; nothing to click away.
function DinoHud.Splash(title: string, sub: string?)
	if not gui then
		return
	end
	-- (v169: on its own layer, so it also shows over a camera shot, when the HUD is away)
	if not h.splash then
		local g = Instance.new("ScreenGui")
		g.Name = "PH_DinoSplash"
		g.ResetOnSpawn = false
		g.DisplayOrder = 10
		g.Parent = player:WaitForChild("PlayerGui")
		h.splash = g
	end
	local w = Instance.new("Frame")
	w.Name = "Splash"
	w.BackgroundTransparency = 1
	w.AnchorPoint = Vector2.new(0.5, 0.5)
	w.Position = UDim2.fromScale(0.5, 0.3)
	w.Size = UDim2.fromOffset(900, 150)
	w.Parent = h.splash
	local s = Instance.new("UIScale")
	s.Scale = 0
	s.Parent = w
	Cartoon.Burst(w, rgb(255, 214, 80), 620, { ImageTransparency = 0.35, ZIndex = 1 })
	local t = Cartoon.TitleText(w, title, 76, { TextXAlignment = CENTER, TextColor3 = rgb(255, 232, 90), Size = UDim2.new(1, 0, 0, 92), Rotation = -3, ZIndex = 9 })
	if #title > 18 then
		t.TextScaled = true
	end
	if sub then
		Cartoon.TitleText(w, sub, 36, { TextXAlignment = CENTER, Position = UDim2.fromOffset(0, 92), Size = UDim2.new(1, 0, 0, 44), Rotation = -3, ZIndex = 9 })
	end
	local vp = workspace.CurrentCamera.ViewportSize
	tween(s, 0.35, { Scale = math.clamp(math.min(vp.X / 1100, vp.Y / 640), 0.4, 1.1) }, Enum.EasingStyle.Back)
	task.delay(2.3, function()
		TweenService:Create(s, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 }):Play()
		task.wait(0.3)
		w:Destroy()
	end)
end

local last = nil :: string?
function DinoHud.Update(sp: string?)
	if not gui then
		if not sp then
			return
		end
		build()
	end
	local g = gui :: ScreenGui
	g.Enabled = sp ~= nil and not State.TabletOpen and not State.Cinematic
	if not sp then
		last = nil
		return
	end
	local c = player.Character
	if not c then
		return
	end
	if Device.IsMobile() ~= h.isPhone then
		h.fit()
	end
	local level = player:GetAttribute("DinoLevel") or 1
	local free = player:GetAttribute("DinoFree") == true
	local key = `{sp}{level}{free}{c:GetAttribute("DinoSide")}{player:GetAttribute("DinoPoints")}`
	local C = controller()
	if key ~= last then
		-- (only when something changed)
		last = key
		local name = string.upper(player:GetAttribute("DinoFormName") or Dinos[sp].DisplayName)
		local text = if free then (if sp == "TyrannusRex" then "T-REX" else name) else `{name}  LV {level}`
		h.name.Text, h.pName.Text = text, text
		for i = 0, 3 do
			local n, _, _, kind = C.AbilityInfo(i)
			local s = h.slots[i]
			s.Button.Visible = n ~= nil
			if n then
				s.Name.Text = n
				s.Name.TextSize = if #n > 11 then 11 elseif #n > 8 then 13 else 16
				Icons.UIImage(s.Icon, DinoHud.ICONS[kind or "Bite"] or "AbBite")
			end
		end
		local bad = c:GetAttribute("DinoSide") == "Bad"
		h.small.Side.Button.Visible = not free
		h.small.Side.Button.ImageColor3 = if bad then rgb(230, 50, 60) else rgb(70, 170, 255)
		h.small.Side.Label.Text = if bad then "BAD" else "GOOD"
		local pts = player:GetAttribute("DinoPoints") or 0
		h.small.Evolve.Button.Visible = not free
		h.small.Evolve.Label.Text = if pts > 0 then `+{pts}!` else "EVOLVE"
		h.xpBar.Visible = not free
		if free then
			table.clear(used)
		end
	end
	local hp = math.clamp((c:GetAttribute("Health") or 0) / math.max(1, c:GetAttribute("MaxHealth") or 1), 0, 1)
	if h.isPhone then
		h.setHpPhone(hp)
	else
		h.setHp(hp)
		h.setStam(State.Stamina or 1)
		local need = player:GetAttribute("DinoXPNeed") or 0
		h.setXp(if need > 0 then (player:GetAttribute("DinoXP") or 0) / need else 1)
		local hint = DinoHud.Hint()
		for i = 0, 3 do
			local s = h.slots[i]
			local _, left, total = C.AbilityInfo(i)
			local ready = left <= 0
			s.Clip.Size = UDim2.fromScale(1, math.clamp(left / total, 0, 1))
			local secs = if left > 0.9 then tostring(math.ceil(left)) else ""
			if s.Secs.Text ~= secs then
				s.Secs.Text = secs
			end
			if ready and not s.Ready and total > 1.5 then
				s.Pop.Scale = 1.35 -- ready again!
				tween(s.Pop, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
			end
			s.Ready = ready
			s.Glow.Visible = hint == i
			s.Try.Visible = hint == i and ready
			if hint == i then
				local beat = math.sin(os.clock() * 7)
				s.Try.Rotation = beat * 10
				if ready then
					s.Pop.Scale = 1.12 + beat * 0.12
				end
				s.Glow.Rotation = os.clock() * 50 % 360
			end
		end
	end
	h.hungry.Visible = (player:GetAttribute("Hunger") or 100) < 25 and not free
	local untilAt = player:GetAttribute("DinoFreeUntil")
	h.timer.Visible = untilAt ~= nil
	if untilAt then
		local s = math.max(0, math.ceil(untilAt - workspace:GetServerTimeNow()))
		local text = string.format("%d:%02d", s // 60, s % 60)
		if h.timerText.Text ~= text then
			h.timerText.Text = text
			h.timer.ImageColor3 = if s <= 15 then rgb(255, 58, 78) else rgb(255, 122, 30)
			if s <= 10 then
				h.timer.Rotation = if s % 2 == 0 then 4 else -4
			else
				h.timer.Rotation = 0
			end
		end
	end
end

return DinoHud
