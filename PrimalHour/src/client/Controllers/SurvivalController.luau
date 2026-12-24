-- SurvivalController (v171, survival place only): the world side of a run on your own screen.
--   * the wall of black fog: solid, and it moves back when the campfire goes up a level (Run_Open)
--   * the campfire's bar over the flames, and a little flame that shows the way home (v175)
--   * things on the ground hop out, spin and bob; chests swing open; signs over the camp and the landmarks
--   * the dark: the screen closes in and a heart beats while Run_Danger grows; the Stalker's sounds
-- All parts here are local, anchored and few: made for phones.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Audio = require(Shared.Config.Audio)
local Config = require(Shared.Config.Survival)
local Net = require(Shared.Modules.Net)
local RunShape = require(Shared.Modules.RunShape)

local Controllers = script.Parent
local AudioController = require(Controllers.AudioController)
local SfxController = require(Controllers.SfxController)
local State = require(Controllers.State)
local UI = Controllers.Parent.UI

local SurvivalController = {}

local player = Players.LocalPlayer
local RS = ReplicatedStorage
local folder: Folder
local signGui: ScreenGui

-- Fog wall ------------------------------------------------------------------------------------------------------

-- A bank of black blocky clouds, three rows, each higher than the one before. Right behind the first row stands
-- a wall you can't see and can't walk through (v175).
local N = 40
local C3 = Color3.fromRGB
local LAYERS = {
	{ Back = 1, Top = 56, Day = C3(30, 29, 42), Night = C3(14, 13, 24) },
	{ Back = 9, Top = 61, Day = C3(38, 37, 54), Night = C3(17, 16, 30) },
	{ Back = 18, Top = 67, Day = C3(48, 47, 68), Night = C3(21, 20, 38) },
}
local solid: { BasePart } = {}
local solidCfs: { CFrame } = {}
local BOTTOM = 8
local tops: { number } = {}
local walls: { BasePart } = {}
local cfs: { CFrame } = {}
local fogAt = 0

local function buildFog()
	for l, layer in LAYERS do
		for i = 1, N do
			local p = Instance.new("Part")
			p.Name = "Fog"
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			p.Material = Enum.Material.Neon -- (no light on it: sunlight turned the wall into separate slabs)
			p.Color = layer.Day

			-- (the top rolls softly up and down: a bank of fog, not a row of towers)
			table.insert(tops, layer.Top + math.floor(math.sin(i / N * math.pi * 10 + l * 2) * 1.5 + math.sin(i / N * math.pi * 4 + l) * 2 + 0.5))
			CollectionService:AddTag(p, "CameraIgnore")
			p.Parent = folder
			table.insert(walls, p)
			table.insert(cfs, CFrame.identity)
			p:SetAttribute("Layer", l)
		end
	end
	for i = 1, N do
		local p = Instance.new("Part")
		p.Name = "FogStop"
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, true, false, false, false
		p.Transparency = 1
		p.CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0)
		p.Parent = folder
		solid[i], solidCfs[i] = p, CFrame.identity
	end
end

local function placeFog(radius: number)
	fogAt = radius
	local n = 0
	local shown = radius < RunShape.Radius and player:GetAttribute("PH_IntroState") ~= "Playing" -- (not in the arrival)
	for l, layer in LAYERS do
		local r = radius + layer.Back
		local w = 2 * math.pi * r / N * 1.06
		for i = 1, N do
			n += 1
			local a = (i + l * 0.33) / N * math.pi * 2
			walls[n].Size = Vector3.new(w, tops[n] - BOTTOM, 6)
			cfs[n] = CFrame.new(math.cos(a) * r, if shown then (tops[n] + BOTTOM) / 2 else -400, math.sin(a) * r) * CFrame.Angles(0, -a + math.pi / 2, 0)
		end
	end
	workspace:BulkMoveTo(walls, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	local r = radius + 1.5
	for i, p in solid do
		local a = i / N * math.pi * 2
		p.Size = Vector3.new(2 * math.pi * r / N * 1.1, 200, 5)
		solidCfs[i] = CFrame.new(math.cos(a) * r, if radius < RunShape.Radius then 80 else -400, math.sin(a) * r) * CFrame.Angles(0, -a + math.pi / 2, 0)
	end
	workspace:BulkMoveTo(solid, solidCfs, Enum.BulkMoveMode.FireCFrameChanged)
end

-- where you stand close to it: smoke rolls out, and a sign tells how to get further
local breath: any = nil
local function stepBreath()
	local cam = workspace.CurrentCamera.CFrame.Position
	local flat = Vector3.new(cam.X, 0, cam.Z)
	local near = fogAt < RunShape.Radius and flat.Magnitude > fogAt - 42 and not State.Cinematic
	if not breath then
		if not near then
			return
		end
		local p = Instance.new("Part")
		p.Name = "Breath"
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Transparency = true, false, false, false, false, 1
		p.Size = Vector3.new(56, 22, 1)
		p.Parent = folder
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(C3(26, 24, 44))
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 7), NumberSequenceKeypoint.new(1, 13) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.35), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(2.5, 4)
		e.Rate = 16
		e.Speed = NumberRange.new(0.5, 2)
		e.EmissionDirection = Enum.NormalId.Front
		e.RotSpeed = NumberRange.new(-14, 14)
		e.LightInfluence = 0.3
		e.Parent = p
		local Plain = require(UI.Plain)
		local b = Instance.new("BillboardGui")
		b.Name = "PH_FogSign"
		b.ResetOnSpawn = false
		b.LightInfluence = 0
		b.AlwaysOnTop = true
		b.Size = UDim2.fromOffset(260, 46)
		b.Adornee = p
		b.Parent = signGui
		local text = Plain.Text(b, "", 19, { Size = UDim2.new(1, 0, 0, 24) })
		Plain.Text(b, "Feed the campfire!", 14, { Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 18), TextColor3 = Plain.GREY })
		breath = { Part = p, Smoke = e, Gui = b, Text = text }
	end
	breath.Smoke.Enabled = near
	breath.Gui.Enabled = near and flat.Magnitude > fogAt - 24
	if near and flat.Magnitude > 1 then
		local at = flat.Unit * (fogAt - 1.5)
		breath.Part.CFrame = CFrame.lookAt(Vector3.new(at.X, 31, at.Z), Vector3.new(0, 31, 0))
		breath.Text.Text = `🔥 LEVEL {(RS:GetAttribute("Run_Level") or 1) + 1} opens this`
	end
end

local function paintFog()
	local night = RS:GetAttribute("DN_Phase") == "Night"
	for _, p in walls do
		local layer = LAYERS[p:GetAttribute("Layer")]
		TweenService:Create(p, TweenInfo.new(6), { Color = if night then layer.Night else layer.Day }):Play()
	end
end

local fogTarget = 0
local function stepFog(dt: number)
	local want = RS:GetAttribute("Run_Open") or 92
	if want ~= fogTarget then
		if fogTarget == 0 or want < fogTarget then
			fogAt = want
			placeFog(want)
		end
		fogTarget = want
	end
	if fogAt < fogTarget then
		placeFog(math.min(fogTarget, fogAt + dt * 22)) -- it rolls back slowly, everybody can watch it
	end
end

-- The dark on your screen -------------------------------------------------------------------------------------------

local grade: ColorCorrectionEffect
local shown = 0
local lastBeat = 0

local function stepDark(dt: number)
	local danger = player:GetAttribute("Run_Danger") or 0
	if player:GetAttribute("Run_Dead") or State.Cinematic then
		danger = 0
	end
	shown += (danger * 0.6 - shown) * math.min(1, dt * 4)
	grade.Enabled = shown > 0.01
	grade.Brightness = -0.13 * shown
	grade.Contrast = 0.1 * shown
	grade.Saturation = -0.4 * shown
	grade.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(150, 150, 220), shown)
	if danger > 0.25 and os.clock() - lastBeat > 1.35 - danger * 0.8 then
		lastBeat = os.clock()
		local def = Audio.Intro.Heartbeat
		AudioController.PlayOneShot(def.Id, (def.Volume or 0.7) * (0.4 + danger * 0.8))
	end
end

-- At night you always see your own feet, never far: for more there is the flashlight (Controllers/RunHands)
local lamps: { [Player]: PointLight } = {}
local function stepLamps()
	local night = RS:GetAttribute("DN_Phase") == "Night"
	for _, p in Players:GetPlayers() do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		local lamp = lamps[p]
		if root and (not lamp or lamp.Parent ~= root) then
			if lamp then
				lamp:Destroy()
			end
			lamp = Instance.new("PointLight")
			lamp.Name = "RunLamp"
			lamp.Color = Color3.fromRGB(255, 208, 140)
			lamp.Range = 17
			lamp.Brightness = 0.9
			lamp.Shadows = false
			lamp.Parent = root
			lamps[p] = lamp
		end
		if lamp then
			lamp.Enabled = night and not State.Cinematic
		end
	end
	for p in lamps do
		if p.Parent ~= Players then
			lamps[p] = nil
		end
	end
end

-- The Stalker: a red glow and black smoke, so you can see it coming
local dressed: Model? = nil
local function stepStalker()
	if RS:GetAttribute("Run_Stalker") == nil then
		dressed = nil
		return
	end
	local dinos = workspace:FindFirstChild("Dinos")
	if dressed and dressed.Parent or not dinos then
		return
	end
	for _, m in dinos:GetChildren() do
		local root = m:GetAttribute("Species") == "Stalker" and m:IsA("Model") and (m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart"))
		if root then
			dressed = m
			local at = Instance.new("Attachment")
			at.Position = Vector3.new(0, 4, -3)
			at.Parent = root
			local l = Instance.new("PointLight")
			l.Color, l.Range, l.Brightness, l.Shadows = Color3.fromRGB(255, 60, 50), 16, 2, false
			l.Parent = at
			local e = Instance.new("ParticleEmitter")
			e.Texture = "rbxasset://textures/particles/smoke_main.dds"
			e.Color = ColorSequence.new(Color3.fromRGB(70, 20, 90), Color3.fromRGB(16, 8, 26))
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 3.6) })
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
			e.Lifetime = NumberRange.new(0.8, 1.5)
			e.Rate = 14
			e.Speed = NumberRange.new(1, 4)
			e.LightInfluence = 0
			e.Parent = root
			return
		end
	end
end

-- Drops, chests -------------------------------------------------------------------------------------------------------

local drops: { [Model]: any } = {}
local function addDrop(m: Instance)
	if not m:IsA("Model") or not m:IsDescendantOf(workspace) then
		return
	end
	task.defer(function()
		if not m.Parent then
			return
		end
		drops[m] = { At = os.clock(), To = m:GetPivot(), From = m:GetAttribute("From") or m:GetPivot().Position, Spin = math.random() * 6 }
	end)
end

local function stepDrops()
	local t = os.clock()
	local cam = workspace.CurrentCamera.CFrame.Position
	for m, d in drops do
		if not m.Parent then
			drops[m] = nil
		elseif (d.To.Position - cam).Magnitude < 130 then
			local k = math.min(1, (t - d.At) / 0.55)
			local pos = d.From:Lerp(d.To.Position, k) + Vector3.new(0, math.sin(k * math.pi) * 7 + (if k >= 1 then math.sin(t * 2.6 + d.Spin) * 0.35 else 0), 0)
			m:PivotTo(CFrame.new(pos) * CFrame.Angles(0, t * 2 + d.Spin, 0))
		end
	end
end

local function openChest(m: Model)
	local lid = m:FindFirstChild("Lid")
	if not lid or not lid:IsA("Model") or m:GetAttribute("Shown") then
		return
	end
	m:SetAttribute("Shown", true)
	local closed = lid:GetPivot()
	local v = Instance.new("NumberValue")
	v.Changed:Connect(function(x)
		lid:PivotTo(closed * CFrame.Angles(x, 0, 0))
	end)
	local tw = TweenService:Create(v, TweenInfo.new(0.7, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), { Value = 1.75 })
	tw:Play()
	tw.Completed:Once(function()
		v:Destroy()
	end)
	SfxController.Fx("AmberCrack", closed.Position, 0.9, 0.8)
	local treasure = m:FindFirstChild("Treasure") :: BasePart?
	if treasure then
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(Color3.fromRGB(255, 214, 80))
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
		e.Speed = NumberRange.new(10, 18)
		e.SpreadAngle = Vector2.new(40, 40)
		e.Acceleration = Vector3.new(0, -18, 0)
		e.Lifetime = NumberRange.new(0.7, 1.3)
		e.Rate = 0
		e.Parent = treasure
		e:Emit(40)
	end
end

local function addChest(m: Instance)
	if not m:IsA("Model") then
		return
	end
	if m:GetAttribute("Open") then
		openChest(m)
	end
	m:GetAttributeChangedSignal("Open"):Connect(function()
		if m:GetAttribute("Open") then
			openChest(m)
		end
	end)
end

-- Signs in the air: the way home, and the places worth going to ---------------------------------------------------------

local signs: { any } = {}
local function sign(pos: Vector3, icon: string, text: string, color: Color3, minDist: number, maxDist: number, show: () -> boolean)
	local Cartoon = require(UI.Cartoon)
	local p = Instance.new("Attachment")
	p.WorldPosition = pos
	p.Parent = workspace.Terrain
	local b = Instance.new("BillboardGui")
	b.Name = text
	b.Adornee = p
	b.AlwaysOnTop = true
	b.LightInfluence = 0
	b.Size = UDim2.fromOffset(130, 44)
	b.Enabled = false
	b.Parent = signGui
	local Plain = require(UI.Plain)
	if icon == "🔥" then
		Plain.Text(b, icon, 24, { Size = UDim2.new(1, 0, 0, 28) })
	else
		Cartoon.Icon(b, icon, 26, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0) })
	end
	Plain.Text(b, text, 12, { Position = UDim2.fromOffset(0, 27), Size = UDim2.new(1, 0, 0, 15), TextColor3 = color })
	table.insert(signs, { Gui = b, Pin = p, Pos = pos, Min = minDist, Max = maxDist, Show = show })
end

local signSeed: any = nil
local function buildSigns()
	for _, s in signs do
		s.Gui:Destroy()
		s.Pin:Destroy()
	end
	table.clear(signs)
	signSeed = RS:GetAttribute("RunSeed")
	sign(Vector3.new(0, 40, 0), "🔥", "", Color3.fromRGB(255, 220, 90), 70, 900, function()
		return true
	end)
	for _, l in RunShape.Layout().Places do -- (v177: the places you can loot; the scientists stay secret)
		for _, def in Config.Places do
			if def.Id == l.Id and def.Name then
				sign(Vector3.new(l.Pos.X, 50, l.Pos.Y), def.Icon, def.Name, def.Color, 40, if l.Kind == "Tower" then 320 else 190, function()
					return l.Pos.Magnitude < (RS:GetAttribute("Run_Open") or 100)
				end)
			end
		end
	end
	for i, l in RunShape.Layout().Landmarks do
		local def = Config.Raids[l.Id]
		local pos = Vector3.new(l.Pos.X, 84, l.Pos.Y)
		sign(pos, def.Icon, def.Name, def.Color, 64, 330, function()
			if l.Pos.Magnitude > (RS:GetAttribute("Run_Open") or 100) then
				return false
			end
			for _, m in CollectionService:GetTagged("RunLandmark") do
				if m:GetAttribute("Index") == i then
					return m:GetAttribute("RaidState") ~= "Done"
				end
			end
			return true
		end)
	end
end

-- v176 the radar: the closest chests nobody opened yet
local blips: { any } = {}
local function stepRadar(hide: boolean, at: Vector3)
	local list = {}
	if not hide and string.find(RS:GetAttribute("Run_Has") or "", "Radar") then
		local open = RS:GetAttribute("Run_Open") or 92
		for _, m in CollectionService:GetTagged("RunChest") do
			if m:IsA("Model") and not m:GetAttribute("Open") and not m:GetAttribute("Raid") and m:IsDescendantOf(workspace) then
				local pos = m:GetPivot().Position
				local d = (pos - at).Magnitude
				if (pos * Vector3.new(1, 0, 1)).Magnitude < open and d > 14 then
					table.insert(list, { Pos = pos, D = d })
				end
			end
		end
		table.sort(list, function(a, b)
			return a.D < b.D
		end)
	end
	for i = 1, 4 do
		local e = list[i]
		if e and not blips[i] then
			local p = Instance.new("Attachment")
			p.Parent = workspace.Terrain
			local b = Instance.new("BillboardGui")
			b.Name = "PH_Blip"
			b.AlwaysOnTop, b.LightInfluence = true, 0
			b.Size = UDim2.fromOffset(60, 40)
			b.Adornee = p
			b.Parent = signGui
			require(UI.Cartoon).Icon(b, "Chest", 24, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0) })
			blips[i] = { Pin = p, Gui = b, Text = require(UI.Plain).Text(b, "", 11, { Position = UDim2.fromOffset(0, 25), Size = UDim2.new(1, 0, 0, 13) }) }
		end
		if blips[i] then
			blips[i].Gui.Enabled = e ~= nil
			if e then
				blips[i].Pin.WorldPosition = e.Pos + Vector3.new(0, 5, 0)
				blips[i].Text.Text = tostring(math.floor(e.D / 5) * 5)
			end
		end
	end
end

-- v177 the lost scientist the board points at: a name and how far it is, seen through everything. When it is not in
-- front of you, it waits at the edge of the screen on the right side
-- The same mark shows the light tower, as long as you have no flashlight yet.
local lost: any = nil
local function lightTower(): Vector3?
	if (player:GetAttribute("Run_Light") or 0) > 0 then
		return nil
	end
	for _, l in RunShape.Layout().Places do
		if l.Kind == "Tower" then
			return if l.Pos.Magnitude < (RS:GetAttribute("Run_Open") or 100) then Vector3.new(l.Pos.X, 42, l.Pos.Y) else nil
		end
	end
	return nil
end
local function stepLost(hide: boolean)
	local who = RS:GetAttribute("Run_FindPos")
	local pos = if hide then nil else who or lightTower()
	if not pos then
		if lost then
			lost.Frame.Visible = false
		end
		return
	end
	if not lost then
		local Plain = require(UI.Plain)
		local f = Instance.new("Frame")
		f.Name = "LostMarker"
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Size = UDim2.fromOffset(130, 58)
		f.BackgroundTransparency = 1
		f.Parent = signGui
		local dot = Instance.new("Frame")
		dot.AnchorPoint = Vector2.new(0.5, 0)
		dot.Position = UDim2.fromScale(0.5, 0)
		dot.Size = UDim2.fromOffset(26, 26)
		dot.BackgroundColor3 = Color3.fromRGB(232, 222, 198)
		dot.Parent = f
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(1, 0)
		round.Parent = dot
		local line = Instance.new("UIStroke")
		line.Color, line.Thickness = Color3.fromRGB(142, 48, 42), 3
		line.Parent = dot
		local ask = Plain.Text(dot, "?", 18, { Size = UDim2.fromScale(1, 1), TextColor3 = Color3.fromRGB(142, 48, 42) })
		local lamp = Plain.Box(dot, { Size = UDim2.fromScale(1, 1) })
		local pic = require(UI.HUD).ItemPicture(lamp, Config.Lights[1].Id)
		if pic then
			pic.AnchorPoint, pic.Position, pic.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.9, 0.9)
		end
		local text = Plain.Text(f, "", 13, { Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 16) })
		lost = { Frame = f, Text = text, Ask = ask, Lamp = lamp }
	end
	local cam = workspace.CurrentCamera
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local size = cam.ViewportSize
	local v = cam:WorldToViewportPoint(pos + Vector3.new(0, 7, 0))
	local x, y = v.X, v.Y
	if v.Z < 0 then
		x, y = size.X - x, size.Y * 0.72 -- (behind you)
		x = if x < size.X / 2 then 0 else size.X
	end
	lost.Frame.Visible = true
	-- (on a phone it stays above the buttons and clear of the bars)
	local phone = require(Controllers.Device).IsMobile()
	local side = if phone then 170 else 80
	lost.Frame.Position = UDim2.fromOffset(math.clamp(x, side, size.X - side), math.clamp(y - 56, 105, size.Y * (if phone then 0.36 else 0.7)))
	local far = root and ((root.Position - pos) * Vector3.new(1, 0, 1)).Magnitude or 0
	lost.Ask.Visible, lost.Lamp.Visible = who ~= nil, who == nil
	lost.Text.Text = `{if who then RS:GetAttribute("Run_FindName") or "" else "Light Tower"}  {math.floor(far / 5) * 5}`
end

local function stepSigns()
	if signSeed ~= RS:GetAttribute("RunSeed") then
		buildSigns()
	end
	local at = workspace.CurrentCamera.CFrame.Position
	local hide = State.Cinematic or State.TabletOpen or State.HideUI or RS:GetAttribute("Run_State") ~= "Play"
	for _, s in signs do
		local d = ((s.Pos - at) * Vector3.new(1, 0, 1)).Magnitude
		s.Gui.Enabled = not hide and d > s.Min and d < s.Max and s.Show()
	end
	stepRadar(hide, at)
end

-- The campfire's bar: level, how full, and how many dinos are putting it out right now
local fire: any = nil
local function stepFire()
	local Plain = require(UI.Plain)
	if not fire then
		local at = Instance.new("Attachment")
		at.Parent = workspace.Terrain
		local b = Instance.new("BillboardGui")
		b.Name = "PH_Campfire"
		b.ResetOnSpawn = false
		b.AlwaysOnTop = true
		b.LightInfluence = 0
		b.Size = UDim2.fromOffset(200, 64)
		b.SizeOffset = Vector2.new(0, 0.5)
		b.Adornee = at
		b.Parent = signGui
		local dinos = Plain.Text(b, "", 19, { Size = UDim2.new(1, 0, 0, 24), TextColor3 = Plain.RED })
		local text = Plain.Text(b, "", 14, { Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 18) })
		local _, set = Plain.Bar(b, Plain.ORANGE, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 47), Size = UDim2.fromOffset(130, 9) })
		fire = { At = at, Gui = b, Dinos = dinos, Text = text, Set = set }
	end
	local cam = workspace.CurrentCamera.CFrame.Position
	local flat = Vector3.new(cam.X, 0, cam.Z).Magnitude
	fire.Gui.Enabled = not State.Cinematic and not State.TabletOpen and flat < 75 and RS:GetAttribute("Run_State") == "Play"
	if not fire.Gui.Enabled then
		return
	end
	local level = RS:GetAttribute("Run_Level") or 1
	local fuel, max = RS:GetAttribute("Run_Fuel") or 0, RS:GetAttribute("Run_FuelMax") or 48
	fire.At.WorldPosition = Vector3.new(0, 27.5 + level * 0.9, 0)
	local top = level >= #Config.Generator
	fire.Text.Text = if RS:GetAttribute("Run_Dark") then "THE FIRE IS OUT!" else `Fire level {level}{if top then " (max)" else ""}   {math.floor(fuel)}/{max}`
	fire.Text.TextColor3 = if fuel / max < 0.2 then Plain.RED else Plain.WHITE
	fire.Set(fuel / max, if fuel / max < 0.2 then Plain.RED else Plain.ORANGE)
	local n = RS:GetAttribute("Run_Chewers") or 0
	fire.Dinos.Visible = n > 0
	fire.Dinos.Text = `🦖 x{n} {if os.clock() % 1 < 0.5 then "⬇" else "  "}`
end

-- The trader's thought: how many claws
local traders: { [Instance]: BillboardGui } = {}
local function addTrader(m: Instance)
	local part = m:WaitForChild("Prompt", 5)
	if not part then
		return
	end
	local Plain = require(UI.Plain)
	local b = Instance.new("BillboardGui")
	b.Name = "PH_TraderThought"
	b.ResetOnSpawn = false
	b.LightInfluence = 0
	b.AlwaysOnTop = true
	b.MaxDistance = 110
	b.Size = UDim2.fromOffset(74, 34)
	b.StudsOffsetWorldSpace = Vector3.new(0, 6, 0)
	b.Adornee = part :: BasePart
	b.Parent = signGui
	local g = Plain.Glass(b, 14, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.05 })
	require(Shared.Modules.RunItems).Picture(g, "Claw", 32, { Position = UDim2.fromOffset(6, 1), ZIndex = 2 })
	Plain.Text(g, `x{m:GetAttribute("Price") or 1}`, 17, { Position = UDim2.fromOffset(38, 0), Size = UDim2.new(1, -40, 1, 0), ZIndex = 2 })
	traders[m] = b
end

-- Sounds from the server's messages ---------------------------------------------------------------------------------------

local function near(pos: Vector3): Vector3
	return pos + Vector3.new(0, 4, 0)
end

local function onRun(kind: string, d: any)
	if kind == "Stalked" then
		for _, n in { "SinisterMusic", "Presence" } do
			local def = Audio.Intro[n]
			if def then
				AudioController.PlayOneShot(def.Id, (def.Volume or 0.7) * (if n == "Presence" then 1 else 0.5))
			end
		end
		require(Controllers.CameraShake).AddTrauma(0.35)
	elseif kind == "Chew" then
		SfxController.Fx("MetalClang", near(d.Pos), 0.8, 0.8 + math.random() * 0.3)
		SfxController.Fx("DinoBite", near(d.Pos), 0.7)
	elseif kind == "Pack" then
		local pos = near(d.Pos)
		-- you hear where they come from
		local voice = Audio.Voices[Audio.VoiceOf[d.Species] or "Raptor"] or Audio.Voices.Raptor
		SfxController.PlayAt(voice.Ids[math.random(1, #voice.Ids)], pos, 1.3, voice.Pitch or 1, 280)
	end
end

function SurvivalController.Init()
	folder = Instance.new("Folder")
	folder.Name = "PH_RunFx"
	folder.Parent = workspace
	signGui = Instance.new("ScreenGui")
	signGui.Name = "PH_RunSigns"
	signGui.ResetOnSpawn = false
	signGui.DisplayOrder = 2
	signGui.Parent = player:WaitForChild("PlayerGui")
	grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "PH_RunDark"
	grade.Enabled = false
	grade.Parent = Lighting
	buildFog()
	paintFog()
	RS:GetAttributeChangedSignal("DN_Phase"):Connect(paintFog)
	player:GetAttributeChangedSignal("PH_IntroState"):Connect(function()
		placeFog(fogAt)
	end)

	for _, m in CollectionService:GetTagged("RunDrop") do
		addDrop(m)
	end
	CollectionService:GetInstanceAddedSignal("RunDrop"):Connect(addDrop)
	for _, m in CollectionService:GetTagged("RunChest") do
		addChest(m)
	end
	CollectionService:GetInstanceAddedSignal("RunChest"):Connect(addChest)
	Net.Get("Run").OnClientEvent:Connect(onRun)
	for _, m in CollectionService:GetTagged("RunTrader") do
		task.spawn(addTrader, m)
	end
	CollectionService:GetInstanceAddedSignal("RunTrader"):Connect(addTrader)
	CollectionService:GetInstanceRemovedSignal("RunTrader"):Connect(function(m)
		if traders[m] then
			traders[m]:Destroy()
			traders[m] = nil
		end
	end)

	local slow = 0
	RunService.RenderStepped:Connect(function(dt)
		stepFog(dt)
		stepDark(dt)
		stepDrops()
		stepLost(State.Cinematic or State.TabletOpen or RS:GetAttribute("Run_State") ~= "Play")
		slow += dt
		if slow > 0.25 then
			slow = 0
			stepSigns()
			stepFire()
			stepBreath()
			stepLamps()
			stepStalker()
		end
	end)
end

return SurvivalController
