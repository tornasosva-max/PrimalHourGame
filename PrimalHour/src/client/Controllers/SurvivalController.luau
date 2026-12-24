-- SurvivalController (v171, survival place only): the world side of a run on your own screen.
--   * the wall of dark fog that stands back as the generator grows (Run_Open)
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

-- Fog wall ------------------------------------------------------------------------------------------------------

-- A bank of dark blocky clouds, three rows, each higher than the one before.
local N = 40
local C3 = Color3.fromRGB
local LAYERS = {
	{ Back = 0, See = 0.34, Low = 30, High = 40, Day = C3(92, 78, 168), Night = C3(24, 22, 56) },
	{ Back = 13, See = 0.16, Low = 42, High = 54, Day = C3(66, 56, 136), Night = C3(15, 14, 42) },
	{ Back = 28, See = 0, Low = 56, High = 74, Day = C3(44, 38, 102), Night = C3(9, 9, 28) },
}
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
			p.Material = Enum.Material.SmoothPlastic
			p.Color = layer.Day
			p.Transparency = layer.See
			table.insert(tops, math.floor((layer.Low + (i * 7 % 3) / 2 * (layer.High - layer.Low) + math.noise(i * 0.37, l * 7.1) * 6) / 3) * 3)
			CollectionService:AddTag(p, "CameraIgnore")
			p.Parent = folder
			table.insert(walls, p)
			table.insert(cfs, CFrame.identity)
			p:SetAttribute("Layer", l)
		end
	end
end

local function placeFog(radius: number)
	fogAt = radius
	local n = 0
	local shown = radius < RunShape.Radius and player:GetAttribute("PH_IntroState") ~= "Playing" -- (not in the arrival)
	for l, layer in LAYERS do
		local r = radius + layer.Back
		local w = 2 * math.pi * r / N * 1.03
		for i = 1, N do
			n += 1
			local a = (i + l * 0.33) / N * math.pi * 2
			walls[n].Size = Vector3.new(w, tops[n] - BOTTOM, 6)
			cfs[n] = CFrame.new(math.cos(a) * r, if shown then (tops[n] + BOTTOM) / 2 else -400, math.sin(a) * r) * CFrame.Angles(0, -a + math.pi / 2, 0)
		end
	end
	workspace:BulkMoveTo(walls, cfs, Enum.BulkMoveMode.FireCFrameChanged)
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
	local want = RS:GetAttribute("Run_Open") or 155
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
	local cam = workspace.CurrentCamera
	local flat = Vector2.new(cam.CFrame.X, cam.CFrame.Z).Magnitude
	local deep = if fogTarget < RunShape.Radius and not State.Cinematic then math.clamp((flat - fogTarget + 4) / 30, 0, 1) else 0
	local danger = player:GetAttribute("Run_Danger") or 0
	if player:GetAttribute("Run_Dead") or State.Cinematic then
		danger = 0
	end
	shown += (math.max(danger * 0.6, deep) - shown) * math.min(1, dt * 4)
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
			at.Position = Vector3.new(0, 7, -9)
			at.Parent = root
			local l = Instance.new("PointLight")
			l.Color, l.Range, l.Brightness, l.Shadows = Color3.fromRGB(255, 40, 40), 34, 3.4, false
			l.Parent = at
			local e = Instance.new("ParticleEmitter")
			e.Texture = "rbxasset://textures/particles/smoke_main.dds"
			e.Color = ColorSequence.new(Color3.fromRGB(70, 20, 90), Color3.fromRGB(16, 8, 26))
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 9) })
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
local signGui: ScreenGui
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
	b.Size = UDim2.fromOffset(150, 74)
	b.Enabled = false
	b.Parent = signGui
	Cartoon.Icon(b, icon, 44, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0) })
	Cartoon.TitleText(b, text, 17, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 0, 22), TextColor3 = color })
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
	sign(Vector3.new(0, 52, 0), "Sun", "HOME", Color3.fromRGB(255, 220, 90), 75, 900, function()
		return (RS:GetAttribute("Run_Chewers") or 0) == 0 -- (else the dino alarm hangs there: RunHands)
	end)
	for i, l in RunShape.Layout().Landmarks do
		local def = Config.Raids[l.Id]
		local pos = Vector3.new(l.Pos.X, 60, l.Pos.Y)
		sign(pos, def.Icon, def.Name, def.Color, 45, 260, function()
			if l.Pos.Magnitude > (RS:GetAttribute("Run_Open") or 155) then
				return false
			end
			for _, m in CollectionService:GetTagged("RunLandmark") do
				if m:GetAttribute("Index") == i then
					return m:GetAttribute("RaidState") == "Ready"
				end
			end
			return true
		end)
	end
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

	local slow = 0
	RunService.RenderStepped:Connect(function(dt)
		stepFog(dt)
		stepDark(dt)
		stepDrops()
		slow += dt
		if slow > 0.25 then
			slow = 0
			stepSigns()
			stepLamps()
			stepStalker()
		end
	end)
end

return SurvivalController
