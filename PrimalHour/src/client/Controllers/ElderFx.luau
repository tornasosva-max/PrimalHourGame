-- ElderFx (v117): what makes a cave Elder (Guardian) look and feel like a boss, all client-side.
--  * looks: a crown of glowing crystals on the skull, pale battle scars, glowing markings down the
--    back and a slow drifting aura of motes around it, all in the species' accent colour
--  * cave dino detail: glowing eyes cast real light, the lava cracks / crystals pulse slowly
--  * entrance: the first time you walk into an Elder's lair (per cave, per session) the camera cuts
--    to it, it rears up and roars, and its name slams onto the screen
-- Models come from DinoBuilder (Skull / Body / Eye / GlowCrack / Crystal parts).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Dinos = require(Shared.Config.Dinos)
local Mining = require(Shared.Config.Mining)

local Controllers = script.Parent
local Cartoon = require(Controllers.Parent.UI.Cartoon)

local player = Players.LocalPlayer

local ElderFx = {}

local decorated: { [Model]: boolean } = {}
local pulsers: { { Part: BasePart, Base: Color3, Phase: number, Root: BasePart } } = {}
local introSeen: { [string]: boolean } = {}
local introPlaying = false

local function accentOf(model: Model): Color3
	local def = Dinos.List[model:GetAttribute("Species") or ""]
	return if def and def.Look and def.Look.Accent then def.Look.Accent else Color3.fromRGB(255, 220, 120)
end

local function deco(parent: BasePart, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, transparency: number?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Transparency = transparency or 0
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	local w = Instance.new("WeldConstraint")
	w.Part0 = parent
	w.Part1 = p
	w.Parent = p
	p.Parent = parent
	return p
end

-- Elder looks ------------------------------------------------------------------------------------------

local function decorateElder(model: Model)
	if decorated[model] then
		return
	end
	local skull = model:FindFirstChild("Skull", true) :: BasePart?
	local body = model:FindFirstChild("Body", true) :: BasePart?
	if not skull or not body then
		return
	end
	decorated[model] = true
	local accent = accentOf(model)
	local bright = accent:Lerp(Color3.new(1, 1, 1), 0.35)
	local sw, sh, sl = skull.Size.X, skull.Size.Y, skull.Size.Z
	-- crown: five crystal spikes fanned across the back of the skull, the middle one tallest
	for i = -2, 2 do
		local tall = sh * (0.9 - math.abs(i) * 0.18)
		local thick = sw * 0.14
		local cf = skull.CFrame
			* CFrame.new(i * sw * 0.2, sh * 0.5 + tall * 0.35, sl * 0.22)
			* CFrame.Angles(math.rad(-18), 0, math.rad(-i * 14))
			* CFrame.Angles(0, math.rad(45), 0)
		local spike = deco(skull, "PH_ElderCrown", Vector3.new(thick, tall, thick), cf, if i == 0 then bright else accent, Enum.Material.Neon, 0.05)
		table.insert(pulsers, { Part = spike, Base = spike.Color, Phase = i * 0.7, Root = body })
	end
	-- scars: three pale claw marks over one eye and a notch on the snout
	for i = 0, 2 do
		deco(skull, "PH_ElderScar", Vector3.new(sw * 0.03, sh * 0.5, sl * 0.035),
			skull.CFrame * CFrame.new(sw * 0.51, sh * 0.05, -sl * 0.05 + i * sl * 0.09) * CFrame.Angles(math.rad(25), 0, 0),
			Color3.fromRGB(235, 215, 200), Enum.Material.SmoothPlastic)
	end
	-- glowing markings: chevrons down the back
	local bw, bh, bl = body.Size.X, body.Size.Y, body.Size.Z
	for i = -2, 2 do
		for _, side in { -1, 1 } do
			local mark = deco(body, "PH_ElderMark", Vector3.new(bw * 0.32, bh * 0.04, bl * 0.035),
				body.CFrame * CFrame.new(side * bw * 0.2, bh * 0.5, i * bl * 0.16) * CFrame.Angles(0, side * math.rad(35), 0),
				accent, Enum.Material.Neon, 0.1)
			table.insert(pulsers, { Part = mark, Base = accent, Phase = i * 0.5, Root = body })
		end
	end
	-- aura: soft motes drifting up, plus a glow light
	local att = Instance.new("Attachment")
	att.Name = "PH_ElderAura"
	att.Parent = body
	local motes = Instance.new("ParticleEmitter")
	motes.Texture = require(Shared.Config.VfxTextures).Glow
	motes.Color = ColorSequence.new(bright, accent)
	motes.LightEmission = 1
	motes.LightInfluence = 0
	motes.Brightness = 2.5
	motes.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.2), NumberSequenceKeypoint.new(1, 1) })
	motes.Size = NumberSequence.new(bw * 0.16, bw * 0.04)
	motes.Lifetime = NumberRange.new(1.8, 2.8)
	motes.Speed = NumberRange.new(bh * 0.2, bh * 0.45)
	motes.SpreadAngle = Vector2.new(60, 60)
	motes.Rate = 14
	motes.Shape = Enum.ParticleEmitterShape.Box
	motes.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	motes.EmissionDirection = Enum.NormalId.Top
	motes.Acceleration = Vector3.new(0, bh * 0.15, 0)
	motes.Parent = att
	local light = Instance.new("PointLight")
	light.Name = "PH_ElderGlow"
	light.Color = accent
	light.Range = math.clamp(bl * 2.2, 16, 50)
	light.Brightness = 1.4
	light.Shadows = false
	light.Parent = body
end

-- Cave dino detail ------------------------------------------------------------------------------------

local function decorateCave(model: Model)
	local def = Dinos.List[model:GetAttribute("Species") or ""]
	if not def or not def.Cave or model:GetAttribute("PH_CaveLook") then
		return
	end
	model:SetAttribute("PH_CaveLook", true) -- (local only)
	local accent = accentOf(model)
	local root = model:FindFirstChild("Root") :: BasePart?
	if not root then
		return
	end
	-- glowing eyes cast light (one light per head)
	if def.Look.GlowEyes then
		local eye = model:FindFirstChild("Eye", true) :: BasePart?
		if eye then
			local l = Instance.new("PointLight")
			l.Name = "PH_EyeGlow"
			l.Color = accent
			l.Range = math.clamp(eye.Size.X * 14, 6, 18)
			l.Brightness = 1.2
			l.Shadows = false
			l.Parent = eye
		end
	end
	-- lava cracks and back crystals breathe
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and (p.Name == "GlowCrack" or p.Name == "Crystal" or p.Name == "Lure") then
			table.insert(pulsers, { Part = p, Base = p.Color, Phase = math.random() * 6, Root = root })
		end
	end
end

local function consider(model: Instance)
	if not model:IsA("Model") then
		return
	end
	task.defer(function()
		if model.Parent then
			decorateCave(model)
			if model:GetAttribute("Guardian") then
				decorateElder(model)
			end
		end
	end)
	model:GetAttributeChangedSignal("Guardian"):Connect(function()
		if model:GetAttribute("Guardian") and model.Parent then
			decorateElder(model)
		end
	end)
end

-- Entrance ---------------------------------------------------------------------------------------------

local function nameCard(name: string, sub: string, color: Color3)
	local gui = Instance.new("ScreenGui")
	gui.Name = "PH_ElderIntro"
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None -- (v149: letterbox bars to the real screen edges)
	gui.ClipToDeviceSafeArea = false
	gui.DisplayOrder = 60
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")
	-- letterbox bars
	local bars = {}
	for _, top in { true, false } do
		local b = Instance.new("Frame")
		b.BackgroundColor3 = Color3.new(0, 0, 0)
		b.BorderSizePixel = 0
		b.AnchorPoint = Vector2.new(0, if top then 1 else 0)
		b.Position = UDim2.fromScale(0, if top then 0 else 1)
		b.Size = UDim2.fromScale(1, 0.12)
		b.Parent = gui
		TweenService:Create(b, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { AnchorPoint = Vector2.new(0, if top then 0 else 1) }):Play()
		table.insert(bars, b)
	end
	task.delay(1.0, function()
		if not gui.Parent then
			return
		end
		local title = Cartoon.Text(gui, string.upper(name), 46, {
			TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.7), Size = UDim2.new(1, 0, 0, 56),
		})
		local subtitle = Cartoon.Text(gui, sub, 20, {
			TextColor3 = Color3.fromRGB(235, 230, 220), TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.7), Size = UDim2.new(1, 0, 0, 26),
		})
		subtitle.Position = UDim2.new(0.5, 0, 0.7, 42)
		local scale = Instance.new("UIScale")
		scale.Scale = 2.2
		scale.Parent = title
		TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		subtitle.TextTransparency = 1
		TweenService:Create(subtitle, TweenInfo.new(0.4), { TextTransparency = 0 }):Play()
		task.delay(1.7, function()
			for _, l in { title, subtitle } do
				TweenService:Create(l, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			end
			for i, b in bars do
				TweenService:Create(b, TweenInfo.new(0.4, Enum.EasingStyle.Quad), { AnchorPoint = Vector2.new(0, if i == 1 then 1 else 0) }):Play()
			end
		end)
	end)
	task.delay(3.6, function()
		gui:Destroy()
	end)
end

local function playIntro(caveId: string, elder: Model)
	local root = elder:FindFirstChild("Root") :: BasePart?
	local skull = elder:FindFirstChild("Skull", true) :: BasePart?
	if not root or not skull then
		return
	end
	introPlaying = true
	local size = elder:GetAttribute("Size") or 10
	local cave = Mining.CaveById[caveId]
	local caveName = if cave and cave.Name then cave.Name else caveId
	local CameraController = require(Controllers.CameraController)
	-- the camera sits on the open side, between the Elder and you (that's the way you walked in, so
	-- there's no rock in the way), low and a little off to the side, slowly pushing in on the head;
	-- the dino rears up and roars at 0.3
	local me = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local toMe = if me then Vector3.new(me.Position.X - root.Position.X, 0, me.Position.Z - root.Position.Z) else root.CFrame.LookVector
	if toMe.Magnitude < 1 then
		toMe = root.CFrame.LookVector
	end
	toMe = toMe.Unit
	local castParams = RaycastParams.new()
	castParams.FilterType = Enum.RaycastFilterType.Exclude
	castParams.FilterDescendantsInstances = { elder, player.Character :: Instance, workspace.CurrentCamera }
	-- pick a viewing side: start from your side and swing round until the view is clear of the cave
	-- walls and of the giant crystal in the middle of the lair (that one can't be raycast)
	local folder = workspace.World.Mines:FindFirstChild(caveId)
	local lairC = folder and folder:GetAttribute("LairCenter")
	local head0 = skull.Position
	local reach = size * 2.2
	local function clearDir(dir: Vector3): boolean
		local want = head0 + dir * reach
		local hit = workspace:Raycast(head0, want - head0, castParams)
		if hit and hit.Distance < reach * 0.85 then
			return false
		end
		if typeof(lairC) == "Vector3" then
			-- closest point of the head→camera line to the crystal (flat)
			local a, b = Vector3.new(head0.X, 0, head0.Z), Vector3.new(want.X, 0, want.Z)
			local c = Vector3.new(lairC.X, 0, lairC.Z)
			local ab = b - a
			local k = math.clamp((c - a):Dot(ab) / math.max(ab:Dot(ab), 1e-3), 0, 1)
			if (a + ab * k - c).Magnitude < 9 then
				return false
			end
		end
		return true
	end
	for _, deg in { 0, 35, -35, 70, -70, 110, -110, 150, -150, 180 } do
		local dir = (CFrame.Angles(0, math.rad(deg), 0) * toMe)
		if clearDir(dir) then
			toMe = dir
			break
		end
	end
	local room = reach + 1
	local sideDir = Vector3.new(-toMe.Z, 0, toMe.X) * (if math.random() < 0.5 then -1 else 1)
	local roared = false
	CameraController.PlayShot(function(t: number)
		if not roared and t > 0.3 then
			roared = true
			elder:SetAttribute("RoarAt", workspace:GetServerTimeNow()) -- local only: the roar animation + sound
			require(Controllers.CameraShake).AddTrauma(0.45)
		end
		local head = skull.Position
		local dist = math.min(size * (2.2 - t * 0.6), room)
		local want = head + toMe * dist + sideDir * size * 0.5 - Vector3.new(0, size * 0.15, 0)
		-- pull in if anything solid sits between the head and the camera
		local hit = workspace:Raycast(head, want - head, castParams)
		local camPos = if hit then head + (want - head).Unit * math.max(2, hit.Distance - 1.5) else want
		return CFrame.lookAt(camPos, head + Vector3.new(0, size * 0.05, 0)), 50 - t * 8
	end, 3.4, function()
		introPlaying = false
		local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r and root.Parent then
			CameraController.LookToward(root.Position - r.Position, -5)
		end
	end)
	nameCard(elder:GetAttribute("DisplayName") or "Elder", `GUARDIAN OF {string.upper(caveName)}`, accentOf(elder):Lerp(Color3.new(1, 1, 1), 0.25))
end

local function checkLairs()
	if introPlaying then
		return
	end
	local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local mines = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Mines")
	if not r or not mines or (player.Character :: Model):GetAttribute("Downed") or (player.Character :: Model):GetAttribute("IsDino") then
		return
	end
	for _, folder in mines:GetChildren() do
		local center, radius = folder:GetAttribute("LairCenter"), folder:GetAttribute("LairRadius")
		if typeof(center) == "Vector3" and type(radius) == "number" and not introSeen[folder.Name] then
			local flat = Vector3.new(r.Position.X - center.X, 0, r.Position.Z - center.Z).Magnitude
			if flat < radius * 0.95 and math.abs(r.Position.Y - center.Y) < 30 then
				-- find its living Elder
				for _, m in CollectionService:GetTagged("Dino") do
					if m:IsA("Model") and m:GetAttribute("Guardian") == folder.Name and not m:GetAttribute("Dead") then
						introSeen[folder.Name] = true
						playIntro(folder.Name, m)
						return
					end
				end
			end
		end
	end
end

-- Init -------------------------------------------------------------------------------------------------

function ElderFx.Init()
	for _, m in CollectionService:GetTagged("Dino") do
		consider(m)
	end
	CollectionService:GetInstanceAddedSignal("Dino"):Connect(consider)
	CollectionService:GetInstanceRemovedSignal("Dino"):Connect(function(m)
		decorated[m :: Model] = nil
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		-- pulse the glowing bits near the camera
		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else Vector3.zero
		local clock = os.clock()
		for i = #pulsers, 1, -1 do
			local p = pulsers[i]
			if not p.Part.Parent then
				table.remove(pulsers, i)
			elseif (p.Root.Position - camPos).Magnitude < 160 then
				local k = 0.5 + 0.5 * math.sin(clock * 2.2 + p.Phase)
				p.Part.Color = p.Base:Lerp(Color3.new(0, 0, 0), 0.35 * (1 - k))
			end
		end
		acc += dt
		if acc >= 0.25 then
			acc = 0
			checkLairs()
		end
	end)
end

return ElderFx
