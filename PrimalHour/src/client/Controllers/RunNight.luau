-- RunNight (v178, survival place only): what makes chests and nights exciting to look at.
--   * chests: they shake while you work on the lock, burst open with light, the prize floats in a beam over them;
--     cursed ones: a violet circle, Husks that dig themselves out of the ground, chains that break
--   * the nights (Services/Survival/Events): thieves with a sack, falling stars, dark totems that suck at the fire
--   * the Stalker's little visits, the leap of a hunter, the key keeper and what the lost scientists say
-- Few parts, all local, nothing far away: made for phones.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Survival)
local Net = require(Shared.Modules.Net)
local RunItems = require(Shared.Modules.RunItems)

local Controllers = script.Parent
local UI = Controllers.Parent.UI
local CameraShake = require(Controllers.CameraShake)
local SfxController = require(Controllers.SfxController)
local State = require(Controllers.State)
local Plain = require(UI.Plain)

local RunNight = {}

local player = Players.LocalPlayer
local C3 = Color3.fromRGB
local V, CF = Vector3.new, CFrame.new
local VIOLET, RED, GOLD = C3(168, 96, 255), C3(255, 56, 64), C3(255, 206, 84)
local RARE = { Good = C3(255, 214, 100), Rare = C3(90, 190, 255), Epic = C3(200, 110, 255) }
local fx: Folder
local gui: ScreenGui

local function part(size: Vector3, cf: CFrame, color: Color3, transparency: number, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.Neon
	p.Shape = shape or Enum.PartType.Block
	p.Size, p.CFrame, p.Color, p.Transparency = size, cf, color, transparency
	p.Parent = fx
	return p
end

local function near(pos: Vector3, studs: number): boolean
	return (pos - workspace.CurrentCamera.CFrame.Position).Magnitude < studs
end

local function tween(o: Instance, t: number, goal: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), goal):Play()
end

local function bits(pos: Vector3, color: Color3, n: number, power: number, mat: Enum.Material?)
	for _ = 1, n do
		local p = part(Vector3.one * (0.3 + math.random() * 0.6), CF(pos) * CFrame.Angles(math.random() * 6, math.random() * 6, 0), color, 0)
		p.Material = mat or Enum.Material.Neon
		p.Anchored = false
		p.AssemblyLinearVelocity = V(math.random(-13, 13), math.random(10, 26), math.random(-13, 13)) * power
		tween(p, 0.8, { Size = Vector3.one * 0.05 }, nil, Enum.EasingDirection.In)
		Debris:AddItem(p, 0.85)
	end
end

local LAY = CFrame.Angles(0, 0, math.pi / 2)
-- a flat ring of light that grows and is gone
local function ring(pos: Vector3, r0: number, r1: number, t: number, color: Color3)
	local p = part(V(0.14, r0 * 2, r0 * 2), CF(pos + V(0, 0.25, 0)) * LAY, color, 0.35, Enum.PartType.Cylinder)
	tween(p, t, { Size = V(0.14, r1 * 2, r1 * 2), Transparency = 1 })
	Debris:AddItem(p, t + 0.05)
end

local function board(on: Instance, w: number, h: number, up: number, far: number): BillboardGui
	local b = Instance.new("BillboardGui")
	b.ResetOnSpawn = false
	b.LightInfluence = 0
	b.AlwaysOnTop = true
	b.MaxDistance = far
	b.Size = UDim2.fromOffset(w, h)
	b.StudsOffsetWorldSpace = V(0, up, 0)
	b.Adornee = on :: any
	b.Parent = gui
	return b
end

-- runs add for every model with this tag, now and later; what add returns is called when the model goes
local function follow(tag: string, add: (Model) -> (() -> ())?)
	local ends: { [Instance]: () -> () } = {}
	local function came(m: Instance)
		if m:IsA("Model") and not ends[m] and m:IsDescendantOf(workspace) then
			ends[m] = function() end
			task.spawn(function()
				local bye = add(m)
				if not bye then
					return
				elseif m.Parent then
					ends[m] = bye
				else
					bye()
				end
			end)
		end
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(came)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(m)
		if ends[m] then
			ends[m]()
			ends[m] = nil
		end
	end)
	for _, m in CollectionService:GetTagged(tag) do
		came(m)
	end
end

local function rootOf(m: Model): BasePart?
	for _ = 1, 30 do
		local r = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
		if r or not m.Parent then
			return r
		end
		task.wait(0.1)
	end
	return nil
end

-- Chests ----------------------------------------------------------------------------------------------------------------

local shaking: { [Model]: { Base: CFrame, Power: number, Until: number? } } = {}

local function shake(m: Model, power: number, seconds: number?)
	local s = shaking[m]
	if s then
		s.Power, s.Until = power, seconds and os.clock() + seconds
	else
		shaking[m] = { Base = m:GetPivot(), Power = power, Until = seconds and os.clock() + seconds }
	end
end

local function still(m: Model)
	local s = shaking[m]
	if s then
		shaking[m] = nil
		if m.Parent then
			m:PivotTo(s.Base)
		end
	end
end

local function openChest(m: Model, quick: boolean)
	local lid = m:FindFirstChild("Lid")
	if not lid or not lid:IsA("Model") or m:GetAttribute("Shown") then
		return
	end
	m:SetAttribute("Shown", true)
	local color = RARE[m:GetAttribute("Rarity") or "Good"] or GOLD
	local at = m:GetPivot().Position
	local wait = if quick then 0 else Config.ChestShake
	if not quick and near(at, 160) then
		-- it jumps harder and harder, light comes out of the gap ...
		shake(m, 0.05, wait)
		SfxController.Fx("WindUp", at, 0.6, 1.2)
		task.delay(wait * 0.5, function()
			if shaking[m] then
				shaking[m].Power = 0.13
			end
		end)
		local crack = part(V(3.2, 0.12, 2.2), m:GetPivot() * CF(0, 1.4, 0), color, 0.1)
		tween(crack, wait, { Size = V(4.4, 0.3, 3.4) })
		Debris:AddItem(crack, wait)
	end
	task.delay(wait, function()
		still(m)
		if not m.Parent then
			return
		end
		local lock = lid:FindFirstChild("Lock") :: BasePart?
		if lock and not quick then
			lock.Transparency = 1
			bits(lock.Position, lock.Color, 3, 0.8, Enum.Material.Metal)
		end
		local chains = m:FindFirstChild("Chains")
		if chains then
			chains:Destroy()
		end
		-- ... and bursts open
		local closed = lid:GetPivot()
		local v = Instance.new("NumberValue")
		v.Changed:Connect(function(x)
			lid:PivotTo(closed * CFrame.Angles(x, 0, 0))
		end)
		if quick then
			lid:PivotTo(closed * CFrame.Angles(1.85, 0, 0))
			return
		end
		tween(v, 0.55, { Value = 1.85 }, Enum.EasingStyle.Back)
		Debris:AddItem(v, 0.7)
		if not near(at, 160) then
			return
		end
		SfxController.Fx("AmberCrack", at, 0.9, 0.8)
		SfxController.Fx(if m:GetAttribute("Rarity") == "Good" then "Sparkle" else "LevelUpFanfare", at, 0.6, 1.1)
		bits(at + V(0, 2.4, 0), color, 12, 1)
		bits(at + V(0, 2.4, 0), GOLD, 8, 0.8)
		ring(at, 1, 9, 0.6, color)
		local beam = part(V(16, 2.4, 2.4), CF(at + V(0, 9, 0)) * LAY, color, 0.35, Enum.PartType.Cylinder)
		tween(beam, 1.1, { Size = V(22, 0.2, 0.2), Transparency = 1 })
		Debris:AddItem(beam, 1.15)
		if near(at, 50) then
			CameraShake.AddTrauma(0.18)
		end
	end)
end

local function chest(m: Model): (() -> ())?
	if not m:FindFirstChild("Lid") then
		m:WaitForChild("Lid", 8)
	end
	local circle: Part? = nil
	local label: BillboardGui? = nil
	local function calm()
		if circle then
			circle:Destroy()
			circle = nil
		end
		if label then
			label:Destroy()
			label = nil
		end
	end
	local function state()
		local s = m:GetAttribute("State")
		if s == "Fight" then
			if not circle then
				local at = m:GetPivot().Position
				local c = part(V(0.12, 2, 2), CF(at + V(0, 0.2, 0)) * LAY, VIOLET, 0.88, Enum.PartType.Cylinder)
				tween(c, 0.7, { Size = V(0.12, 34, 34) })
				circle = c
				local b = board(m.PrimaryPart or c, 150, 26, 6, 130)
				local text = Plain.Text(b, "BEAT THEM ALL!", 16, { Size = UDim2.fromScale(1, 1), TextColor3 = C3(214, 170, 255) })
				text.Name = "Left"
				label = b
			end
		else
			calm()
		end
		if m:GetAttribute("Open") then
			openChest(m, false)
		end
	end
	local signals = {
		m:GetAttributeChangedSignal("State"):Connect(state),
		m:GetAttributeChangedSignal("Open"):Connect(state),
		m:GetAttributeChangedSignal("Working"):Connect(function()
			if m:GetAttribute("Working") then
				shake(m, 0.025)
				SfxController.Fx("Creak", m:GetPivot().Position, 0.5, 1.3)
			elseif not m:GetAttribute("Open") then
				still(m)
			end
		end),
		m:GetAttributeChangedSignal("Left"):Connect(function()
			local text = label and label:FindFirstChild("Left", true) :: TextLabel?
			if text then
				text.Text = `{m:GetAttribute("Left") or 0} LEFT`
			end
		end),
	}
	if m:GetAttribute("Open") then
		openChest(m, true)
	else
		state()
	end
	return function()
		for _, c in signals do
			c:Disconnect()
		end
		shaking[m] = nil
		calm()
	end
end

-- the prize that floats over a chest: its picture on a card, in a pillar of light
local spinning: { [Model]: { Gui: BillboardGui, At: number } } = {}
local function gift(m: Model): (() -> ())?
	local at = rootOf(m)
	if not at then
		return nil
	end
	local color = RARE[m:GetAttribute("Rarity") or "Rare"] or GOLD
	local pillar = part(V(30, 0.8, 0.8), CF(at.Position + V(0, 17.5, 0)) * LAY, color, 0.68, Enum.PartType.Cylinder)
	local core = part(V(30, 0.26, 0.26), CF(at.Position + V(0, 17.5, 0)) * LAY, Color3.new(1, 1, 1), 0.5, Enum.PartType.Cylinder)
	local b = board(at, 124, 118, 1.6, 90)
	local pic = Plain.Glass(b, 16, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(86, 86), BackgroundTransparency = 0.15 })
	Plain.Line(pic, color, 3)
	local art = require(UI.HUD).ItemPicture(pic, m:GetAttribute("Item"))
	if art then
		art.AnchorPoint, art.Position, art.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.9, 0.9)
	end
	Plain.Text(b, m:GetAttribute("Name") or "", 16, { Position = UDim2.fromOffset(-30, 92), Size = UDim2.new(1, 60, 0, 22), TextColor3 = color })
	Plain.Pop(pic, 0.3)
	spinning[m] = { Gui = b, At = os.clock() }
	SfxController.Fx("RareDrop", at.Position, 0.8)
	return function()
		spinning[m] = nil
		pillar:Destroy()
		core:Destroy()
		b:Destroy()
	end
end

-- The nights ------------------------------------------------------------------------------------------------------------

local function sackOn(m: Model): (() -> ())?
	local root = rootOf(m)
	if not root then
		return nil
	end
	local b = board(root, 96, 40, 3.4, 260)
	local card = Plain.Glass(b, 12, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C3(60, 40, 20), BackgroundTransparency = 0.2 })
	RunItems.Picture(card, "Scrap", 32, { Position = UDim2.fromOffset(6, 4), ZIndex = 2 })
	local text = Plain.Text(card, "THIEF", 15, { Position = UDim2.fromOffset(40, 0), Size = UDim2.new(1, -44, 1, 0), ZIndex = 2, TextColor3 = GOLD })
	local signal = m:GetAttributeChangedSignal("Bag"):Connect(function()
		text.Text = `x{m:GetAttribute("Bag") or 0}`
		card.BackgroundColor3 = C3(150, 34, 34)
		Plain.Pop(card, 1.4)
	end)
	return function()
		signal:Disconnect()
		b:Destroy()
	end
end

local function beacon(m: Model): (() -> ())?
	local at = rootOf(m)
	if not at then
		return nil
	end
	local pos = at.Position
	local list = {
		part(V(150, 2.6, 2.6), CF(pos + V(0, 75, 0)) * LAY, C3(255, 160, 60), 0.62, Enum.PartType.Cylinder),
		part(V(150, 0.9, 0.9), CF(pos + V(0, 75, 0)) * LAY, C3(255, 232, 170), 0.35, Enum.PartType.Cylinder),
		part(V(0.2, 9, 9), CF(pos + V(0, 0.08, 0)) * LAY, C3(52, 38, 32), 0, Enum.PartType.Cylinder),
	}
	list[3].Material = Enum.Material.Slate
	for k = 0, 7 do -- a crater
		local a = k / 8 * math.pi * 2
		local r = part(V(2.2, 1, 1.4), CF(pos + V(math.cos(a) * 4.6, 0.2, math.sin(a) * 4.6)) * CFrame.Angles(0, -a + math.pi / 2, 0) * CFrame.Angles(0.5, 0, 0), C3(84, 62, 50), 0)
		r.Material = Enum.Material.Slate
		table.insert(list, r)
	end
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = C3(255, 160, 60), 26, 2, false
	light.Parent = list[3]
	return function()
		for _, p in list do
			p:Destroy()
		end
	end
end

local FIRE = V(0, 25, 0)
local totems: { [Model]: { Part }? } = {}
local function totem(m: Model): (() -> ())?
	local root = rootOf(m)
	if not root then
		return nil
	end
	-- comes out of the ground
	local home = m:GetPivot()
	local t0 = os.clock()
	local c
	c = RunService.RenderStepped:Connect(function()
		local k = math.min(1, (os.clock() - t0) / 0.9)
		if m.Parent then
			m:PivotTo(home - V(0, 8 * (1 - k) ^ 2, 0))
		end
		if k >= 1 or not m.Parent then
			c:Disconnect()
		end
	end)
	local list = {}
	if not m:GetAttribute("Seal") then -- a stream of fire flies from the camp to it
		for i = 1, 6 do
			table.insert(list, part(Vector3.one * (1.2 - i * 0.1), CF(FIRE), if i % 2 == 0 then VIOLET else C3(255, 150, 60), 0.15, Enum.PartType.Ball))
		end
	end
	totems[m] = list
	local b = board(root, 90, 9, 9.4, 120)
	local _, set = Plain.Bar(b, VIOLET, { Size = UDim2.fromScale(1, 1) })
	set(1)
	local signal = m:GetAttributeChangedSignal("Health"):Connect(function()
		set(math.max(0, (m:GetAttribute("Health") or 0) / (m:GetAttribute("MaxHealth") or 1)))
		bits(home.Position + V(0, 3, 0), C3(74, 66, 96), 4, 0.7, Enum.Material.Slate)
		SfxController.Fx("PickaxeHit", home.Position, 0.7, 0.8)
	end)
	return function()
		totems[m] = nil
		signal:Disconnect()
		c:Disconnect()
		b:Destroy()
		for _, p in list do
			p:Destroy()
		end
	end
end

local function keeper(m: Model): (() -> ())?
	local root = rootOf(m)
	if not root then
		return nil
	end
	local b = board(root, 56, 50, 5, 140)
	local card = Plain.Glass(b, 14, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C3(120, 84, 20), BackgroundTransparency = 0.1 })
	Plain.Line(card, GOLD, 2)
	Plain.Text(card, "\u{1F511}", 28, { Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	return function()
		b:Destroy()
	end
end

-- Messages --------------------------------------------------------------------------------------------------------------

local on: { [string]: (any) -> () } = {}

function on.Curse(d)
	SfxController.Fx("BossRisen", d.Pos, 0.8, 1.2)
	SfxController.Fx("Rumble", d.Pos, 0.8)
	ring(d.Pos, 2, 22, 0.9, VIOLET)
	if near(d.Pos, 90) then
		CameraShake.AddTrauma(0.4)
	end
end

function on.CurseBroken(d)
	SfxController.Fx("Shatter", d.Pos, 0.9)
	ring(d.Pos, 17, 2, 0.5, GOLD)
	bits(d.Pos + V(0, 2.5, 0), C3(70, 60, 80), 12, 0.9, Enum.Material.Metal)
end

-- something digs itself out
function on.Rise(d)
	if not near(d.Pos, 170) then
		return
	end
	local hole = part(V(0.16, 1, 1), CF(d.Pos + V(0, 0.16, 0)) * LAY, C3(38, 26, 56), 0, Enum.PartType.Cylinder)
	hole.Material = Enum.Material.Ground
	tween(hole, 0.6, { Size = V(0.16, 6, 6) })
	SfxController.Fx("DirtBurst", d.Pos, 0.7, 0.8)
	for i = 1, 4 do
		task.delay(i * 0.2, bits, d.Pos + V(0, 0.4, 0), C3(94, 70, 52), 4, 0.6, Enum.Material.Ground)
	end
	task.delay(2, tween, hole, 0.5, { Transparency = 1 })
	Debris:AddItem(hole, 2.6)
end

function on.Stolen(d)
	SfxController.Fx("MetalClang", d.Pos, 1, 1.3)
	bits(d.Pos + V(0, 1.5, 0), C3(190, 196, 210), 7, 0.8, Enum.Material.Metal)
end

function on.GotBack(d)
	SfxController.Fx("Purchase", d.Pos, 0.9)
	bits(d.Pos + V(0, 1.5, 0), GOLD, 9, 0.9)
end

function on.Star(d)
	local from = d.Pos + V(math.random(-90, 90), 210, math.random(-90, 90))
	local ball = part(Vector3.one * 4.4, CF(from), C3(255, 190, 90), 0, Enum.PartType.Ball)
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = V(0, 2, 0), V(0, -2, 0)
	a0.Parent, a1.Parent = ball, ball
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Color = ColorSequence.new(C3(255, 220, 140), C3(255, 90, 40))
	trail.Transparency, trail.WidthScale = NumberSequence.new(0.1, 1), NumberSequence.new(1, 0.1)
	trail.Lifetime, trail.LightEmission, trail.FaceCamera = 0.8, 1, true
	trail.Parent = ball
	SfxController.Fx("MeteorFall", d.Pos, 1, 1, 400)
	tween(ball, d.Time, { CFrame = CF(d.Pos) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(d.Time, function()
		ball.Transparency = 1
		Debris:AddItem(ball, 1)
		SfxController.Fx("Boom", d.Pos, 1, 1, 400)
		ring(d.Pos, 2, 26, 0.7, C3(255, 170, 80))
		if near(d.Pos, 220) then
			bits(d.Pos + V(0, 1, 0), C3(255, 150, 60), 12, 1.4)
			CameraShake.AddTrauma(if near(d.Pos, 80) then 0.5 else 0.2)
		end
	end)
end

function on.TotemDown(d)
	SfxController.Fx("Shatter", d.Pos, 1, 0.8, 260)
	SfxController.Fx("Boom", d.Pos, 0.6, 1.3)
	bits(d.Pos + V(0, 3, 0), C3(74, 66, 96), 12, 1.1, Enum.Material.Slate)
	ring(d.Pos, 2, 14, 0.6, VIOLET)
end
on.LostSeal = on.TotemDown

-- a hunter jumps: a red ring shows where it lands, it closes until it is there
function on.Leap(d)
	if not near(d.To, 170) then
		return
	end
	local all = d.Time + d.Fly
	local lay = CF(d.To + V(0, 0.24, 0)) * LAY
	local spot = part(V(0.12, 8, 8), lay, RED, 0.72, Enum.PartType.Cylinder)
	local fill = part(V(0.2, 0.6, 0.6), lay * CF(0.08, 0, 0), RED, 0.45, Enum.PartType.Cylinder)
	tween(fill, all, { Size = V(0.2, 8, 8) }, Enum.EasingStyle.Linear)
	SfxController.Fx("Hiss", d.From, 0.7, 0.9)
	task.delay(d.Time, function()
		SfxController.Fx("LeapWhoosh", d.From, 0.9)
	end)
	task.delay(all, function()
		SfxController.Fx("BigThud", d.To, 0.7, 1.3)
		spot:Destroy()
		fill:Destroy()
	end)
end

function on.HitBack()
	SfxController.Fx("CritPunch", nil, 0.8, 1.2)
	CameraShake.AddTrauma(0.15)
end

-- The Stalker shows itself
local function whisper(volume: number)
	SfxController.Fx("Heartbeat", nil, volume)
end
function on.Prowl(d)
	SfxController.Fx("BigStep", d.Pos, 0.9, 0.8, 200)
	task.delay(1.2, SfxController.Fx, "BigStep", d.Pos, 0.9, 0.75, 200)
	whisper(0.6)
end
function on.Dare(d)
	SfxController.Fx("Roar", d.Pos, 0.8, 1.15, 260)
	whisper(0.9)
	CameraShake.AddTrauma(0.35)
end
function on.Glimpse(d)
	SfxController.Fx("Presence", nil, 0.5)
	SfxController.Fx("Creak", d.Pos, 0.8, 0.6, 220)
end

-- a scientist says something
local saying: { [Instance]: BillboardGui } = {}
function on.LostSay(d)
	local m = d.Model
	local head = m and m.Parent and (m:FindFirstChild("Face", true) or m.PrimaryPart)
	if not head then
		return
	end
	if saying[m] then
		saying[m]:Destroy()
	end
	local b = board(head, 190, 34, 2.4, 70)
	saying[m] = b
	local card = Plain.Glass(b, 14, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.05 })
	local text = Plain.Text(card, d.Text, 14, { Size = UDim2.new(1, -12, 1, 0), Position = UDim2.fromOffset(6, 0), TextColor3 = C3(36, 34, 44), ZIndex = 2 })
	local line = text:FindFirstChildOfClass("UIStroke")
	if line then
		line:Destroy()
	end
	Plain.Pop(card, 0.4)
	SfxController.Fx("Boing", head, 0.25, 1.6)
	task.delay(3.2, function()
		if saying[m] == b then
			saying[m] = nil
		end
		b:Destroy()
	end)
end

function on.LostTurn(d)
	SfxController.Fx("GateMove", d.Pos, 0.7, 1.4)
	SfxController.Fx("Creak", d.Pos, 0.8)
end

function on.LostKey(d)
	SfxController.Fx("RareDrop", d.Pos, 0.9)
end

function on.LostHome(d)
	if d.Pos then
		for i = 0, 3 do
			task.delay(i * 0.25, function()
				SfxController.Fx("Firework", d.Pos, 0.6, 0.9 + i * 0.1)
				local at = d.Pos + V(math.random(-9, 9), 14 + math.random(0, 5), math.random(-9, 9))
				bits(at, ({ GOLD, C3(110, 220, 255), C3(255, 120, 170), C3(130, 255, 150) })[i + 1], 12, 0.9)
			end)
		end
	end
end

-- Every frame -----------------------------------------------------------------------------------------------------------

local function step()
	local t = os.clock()
	for m, s in shaking do
		if not m.Parent then
			shaking[m] = nil
		elseif s.Until and t > s.Until then
			still(m)
		else
			m:PivotTo(s.Base * CF(0, math.abs(math.sin(t * 34)) * s.Power * 2, 0) * CFrame.Angles(math.sin(t * 47) * s.Power, 0, math.sin(t * 39) * s.Power))
		end
	end
	for _, s in spinning do
		s.Gui.StudsOffsetWorldSpace = V(0, 1.6 + math.sin((t - s.At) * 2.4) * 0.3, 0)
	end
	for m, list in totems do
		if m.Parent and #(list :: { Part }) > 0 then
			local to = m:GetPivot().Position + V(0, 5.6, 0)
			for i, p in list :: { Part } do
				local k = (t * 0.35 + i / 6) % 1
				p.Position = FIRE:Lerp(to, k) + V(0, math.sin(k * math.pi) * 9, 0)
			end
		end
	end
end

function RunNight.Init()
	fx = Instance.new("Folder")
	fx.Name = "PH_RunNight"
	fx.Parent = workspace
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_RunNightSigns"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 3
	gui.Parent = player:WaitForChild("PlayerGui")
	follow("RunChest", chest)
	follow("RunGift", gift)
	follow("RunThief", sackOn)
	follow("RunBeacon", beacon)
	follow("RunTotem", totem)
	follow("RunKeeper", keeper)
	Net.Get("Run").OnClientEvent:Connect(function(kind, data)
		local fn = on[kind]
		if fn then
			fn(data or {})
		end
	end)
	RunService.RenderStepped:Connect(function()
		gui.Enabled = not State.Cinematic
		step()
	end)
end

return RunNight