-- CreatureFx (v132): what you SEE and HEAR when a wild creature uses one of its moves (server:
-- Services/CreatureMoves). The move's name pops up over the creature's head in its colour while it shouts
-- in its own voice; dizzy creatures get spinning stars; honks, sand kicks, wing gusts, pack howls and lure
-- flashes each have their own effect; and every hit shows how it landed (claw marks, a bonk with stars, a
-- tail whack, a chomp). The ground warnings themselves are BossFx telegraphs (Quiet ones).
-- Cheap on phones: everything is distance-gated, short-lived and uses the shared Vfx emitters.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")

local Net = require(ReplicatedStorage.Shared.Modules.Net)

local Controllers = script.Parent
local Vfx = require(Controllers.Vfx)
local UIKit = require(Controllers.Parent.UI.UIKit)
local Theme = UIKit.Theme

local player = Players.LocalPlayer

local CreatureFx = {}

local YELLOW = Color3.fromRGB(255, 220, 70)
local WHITE = Color3.new(1, 1, 1)

local function Sfx()
	return require(Controllers.SfxController)
end

local function camNear(pos: Vector3, range: number): boolean
	local cam = workspace.CurrentCamera
	return cam ~= nil and (cam.CFrame.Position - pos).Magnitude < range
end

local function headOf(model: Model): BasePart?
	return (model:FindFirstChild("Skull", true) or model.PrimaryPart) :: BasePart?
end

local function sizeOf(model: Model): number
	return model:GetAttribute("Size") or 6
end

-- Move name over the creature ---------------------------------------------------------------------------

local function nameTag(model: Model, text: string, color: Color3)
	local root = model.PrimaryPart
	if not root then
		return
	end
	local old = model:FindFirstChild("PH_MoveTag")
	if old then
		old:Destroy()
	end
	local size = sizeOf(model)
	local gui = Instance.new("BillboardGui")
	gui.Name = "PH_MoveTag"
	gui.Adornee = root
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 170
	gui.Size = UDim2.fromOffset(320, 44)
	gui.StudsOffsetWorldSpace = Vector3.new(0, size * 0.75 + 3, 0)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.FontFace = Theme.Display
	l.Text = text
	l.TextScaled = true
	l.TextColor3 = color
	l.TextStrokeColor3 = Color3.new(0, 0, 0)
	l.TextStrokeTransparency = 0.1
	l.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Scale = 1.6
	scale.Parent = l
	gui.Parent = model
	TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(1.3, function()
		if gui.Parent then
			TweenService:Create(gui, TweenInfo.new(0.5), { StudsOffsetWorldSpace = gui.StudsOffsetWorldSpace + Vector3.new(0, 3, 0) }):Play()
			TweenService:Create(l, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
	Debris:AddItem(gui, 1.9)
end

-- a prompt on your own screen ("JUMP TO SHAKE IT OFF!")
local prompt: TextLabel? = nil
local function screenPrompt(text: string, color: Color3, seconds: number)
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then
		return
	end
	local gui = pg:FindFirstChild("PH_CreatureFx")
	if not gui then
		gui = Instance.new("ScreenGui")
		gui.Name = "PH_CreatureFx"
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 22
		gui.Parent = pg
	end
	if prompt then
		prompt:Destroy()
	end
	local l = UIKit.Label({ Text = text, FontFace = Theme.Display, TextSize = 30, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.66), Size = UDim2.fromOffset(560, 40), TextStrokeTransparency = 0.15, Parent = gui })
	prompt = l
	task.spawn(function()
		local t0 = os.clock()
		while l.Parent and os.clock() - t0 < seconds do
			l.TextSize = 30 + math.abs(math.sin((os.clock() - t0) * 9)) * 6
			task.wait()
		end
		if l.Parent then
			l:Destroy()
		end
	end)
end

-- Dizzy stars ---------------------------------------------------------------------------------------------

local function dizzyStars(model: Model, seconds: number)
	local head = headOf(model)
	if not head then
		return
	end
	local old = model:FindFirstChild("PH_Dizzy")
	if old then
		old:Destroy()
	end
	local size = sizeOf(model)
	local gui = Instance.new("BillboardGui")
	gui.Name = "PH_Dizzy"
	gui.Adornee = head
	gui.LightInfluence = 0
	gui.MaxDistance = 200
	-- big, chunky stars: they have to read from across a fight (v132 playtest: the first size was too small)
	local w = math.clamp(size * 1.3, 7, 18)
	gui.Size = UDim2.fromScale(w, w * 0.5)
	gui.StudsOffsetWorldSpace = Vector3.new(0, math.max(head.Size.Y, 1) * 0.5 + 1.8, 0)
	local stars = {}
	for i = 1, 4 do
		local s = Instance.new("TextLabel")
		s.BackgroundTransparency = 1
		s.AnchorPoint = Vector2.new(0.5, 0.5)
		s.Size = UDim2.fromScale(0.27, 0.62)
		s.FontFace = Theme.Display
		s.Text = "★"
		s.TextScaled = true
		s.TextColor3 = if i % 2 == 0 then YELLOW else WHITE
		s.TextStrokeTransparency = 0.3
		s.Parent = gui
		stars[i] = s
	end
	gui.Parent = model
	task.spawn(function()
		local t0 = os.clock()
		while gui.Parent and os.clock() - t0 < seconds do
			local t = os.clock() - t0
			for i, s in stars do
				local a = t * 5 + i * math.pi / 2
				s.Position = UDim2.fromScale(0.5 + math.cos(a) * 0.4, 0.5 + math.sin(a) * 0.28)
				s.Rotation = t * 200
				s.ZIndex = if math.sin(a) > 0 then 2 else 1
			end
			task.wait()
		end
		if gui.Parent then
			gui:Destroy()
		end
	end)
end

-- Effects ---------------------------------------------------------------------------------------------------

-- a plain glowing part for beams and tongues (camera-parented, like BossFx)
local function beamPart(color: Color3, material: Enum.Material?): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = material or Enum.Material.Neon
	p.Color = color
	p.Size = Vector3.one * 0.2
	p.Parent = workspace.CurrentCamera
	return p
end

-- stretch a part between two points (its long side along Z)
local function between(p: BasePart, a: Vector3, b: Vector3, thick: number)
	local len = math.max((b - a).Magnitude, 0.05)
	p.Size = Vector3.new(thick, thick, len)
	p.CFrame = CFrame.lookAt((a + b) / 2, b)
end

local function groundRing(pos: Vector3, radius: number, color: Color3, life: number?)
	local gp, gn = Vfx.Ground(pos + Vector3.new(0, 3, 0), 10)
	Vfx.Shockwave((gp or pos) + Vector3.new(0, 0.3, 0), gn, radius, color, life or 0.45)
end

local function blast(kind: string, pos: Vector3, data)
	local color = if typeof(data.Color) == "Color3" then data.Color else WHITE
	local dir = if typeof(data.Direction) == "Vector3" and data.Direction.Magnitude > 0.1 then data.Direction.Unit else Vector3.zAxis
	local range = tonumber(data.Range) or 20
	local model = typeof(data.Model) == "Instance" and data.Model:IsA("Model") and data.Model or nil
	local head = model and headOf(model)
	if kind == "Honk" then
		-- sound rings rolling out of the crest along the cone
		local from = if head then head.Position else pos
		for i = 1, 4 do
			task.delay(i * 0.07, function()
				Vfx.Emit("AirRing", from + dir * (i * range / 5), 1, { Color = color, Scale = 1 + i * 0.6 })
			end)
		end
		groundRing(pos, range * 0.7, color, 0.5)
		if model then
			local id, pitch = Sfx().RoarFor(sizeOf(model), model)
			Sfx().PlayAt(id, head or pos, 1.2, pitch * 0.9, 260, 1.8)
		end
		Sfx().Fx("UltRush", pos, 0.6, 0.7, 200)
	elseif kind == "Sand" then
		for i = 1, 3 do
			Vfx.Dust(pos + dir * (i * range / 4), color, 1.3, 6)
		end
		Sfx().Fx("UltRush", pos, 0.35, 1.3, 120)
	elseif kind == "Gust" then
		-- wind streaks blowing down the lane
		for i = 1, 5 do
			task.delay(i * 0.05, function()
				local at = pos + dir * (i * range / 6) + Vector3.new(0, 2.5, 0)
				Vfx.Emit("AirRing", at, 1, { Color = color, Scale = 2.2 })
				Vfx.Dust(at - Vector3.new(0, 2, 0), nil, 1, 3)
			end)
		end
		Sfx().Fx("UltRush", pos, 0.9, 1, 220)
		Sfx().Fx("WingFlap", head or pos, 1, 0.7, 160)
	elseif kind == "Howl" then
		groundRing(pos, 30, color, 0.6)
		if head then
			Vfx.Emit("AirRing", head.Position, 2, { Color = color, Scale = 2 })
		end
		local howl = require(ReplicatedStorage.Shared.Config.Audio).Voices.Howl
		if howl then
			Sfx().PlayAt(howl.Ids[1], head or pos, 0.9, howl.Pitch, 300, 2.2)
		end
	elseif kind == "Lure" then
		if head then
			Vfx.Light(head.Position, color, 6, 40, 1.4)
			Vfx.Sparkle(head.Position, color, 2.2, 14)
			Vfx.Emit("ImplodeRing", head.Position, 2, { Color = color, Scale = 3 })
		end
		Sfx().Fx("Crit", head or pos, 0.8, 0.6, 200)
	elseif kind == "Screech" then
		-- v135 Jelly Bat: squeaky sound rings pulsing out of its mouth down the lane
		local from = if head then head.Position else pos
		for i = 1, 5 do
			task.delay(i * 0.06, function()
				Vfx.Emit("AirRing", from + dir * (i * range / 6) - Vector3.new(0, i * 1.2, 0), 1, { Color = color, Scale = 0.8 + i * 0.5 })
			end)
		end
		Vfx.Sparkle(from, color, 1.2, 8)
		if model then
			local id, pitch = Sfx().RoarFor(sizeOf(model), model)
			Sfx().PlayAt(id, head or pos, 1, pitch * 1.7, 220, 1.4)
		end
		Sfx().Fx("UltRush", pos, 0.5, 1.6, 160)
	elseif kind == "Tongue" then
		-- v135 Squeaky Toad: a sticky pink tongue shoots out along the lane and snaps back
		if not head then
			return
		end
		local mouth = head.Position + dir * (head.Size.Z * 0.5) - Vector3.new(0, head.Size.Y * 0.2, 0)
		local tip = Vector3.new(pos.X, mouth.Y, pos.Z) + dir * range
		local gp = Vfx.Ground(tip + Vector3.new(0, 6, 0), 14)
		if gp then
			tip = Vector3.new(tip.X, math.max(gp.Y + 2, mouth.Y - 6), tip.Z)
		end
		local thick = math.clamp(sizeOf(model :: Model) * 0.12, 0.6, 1.4)
		local t = beamPart(color, Enum.Material.SmoothPlastic)
		local blob = beamPart(color:Lerp(Color3.new(1, 1, 1), 0.15), Enum.Material.SmoothPlastic)
		blob.Shape = Enum.PartType.Ball
		Vfx.Animate(0.5, function(k)
			local out = if k < 0.3 then k / 0.3 else 1 - (k - 0.3) / 0.7
			local at = mouth:Lerp(tip, math.clamp(out, 0, 1))
			between(t, mouth, at, thick)
			blob.Size = Vector3.one * thick * 1.9
			blob.CFrame = CFrame.new(at)
		end, function()
			t:Destroy()
			blob:Destroy()
		end)
		Sfx().Fx("Spit", head, 0.8, 1.5, 140)
	elseif kind == "Laser" then
		-- v135 Tin Robot: a laser beam from its eyes down the lane, with a scorch flash where it ends
		local from = if head then head.Position + dir * (head.Size.Z * 0.5) else pos + Vector3.new(0, 6, 0)
		local to = pos + dir * range
		local gp = Vfx.Ground(to + Vector3.new(0, 10, 0), 30)
		to = if gp then gp + Vector3.new(0, 1, 0) else Vector3.new(to.X, pos.Y - 3, to.Z)
		local core = beamPart(Color3.new(1, 1, 1))
		local glow = beamPart(color)
		glow.Transparency = 0.35
		Vfx.Animate(0.55, function(k)
			local w = (1 - k) ^ 0.5
			between(core, from, to, 0.35 * w + 0.05)
			between(glow, from, to, 1.2 * w + 0.1)
		end, function()
			core:Destroy()
			glow:Destroy()
		end)
		Vfx.Light(from, color, 1.2, 10, 0.35) -- (soft: a bright light turned the pale tin robot white)
		Vfx.Sparkle(to, color, 1.5, 10)
		groundRing(to, 5, color, 0.4)
		Sfx().Fx("ElectricZap", from, 1, 0.8, 200)
	end
end

local function slash(pos: Vector3, data)
	local color = if typeof(data.Color) == "Color3" then data.Color else Color3.fromRGB(255, 80, 60)
	local dir = if typeof(data.Direction) == "Vector3" and data.Direction.Magnitude > 0.1 then data.Direction.Unit else Vector3.zAxis
	local r = tonumber(data.Radius) or 6
	Vfx.Slash(CFrame.lookAt(pos, pos + dir), r, color, data.Flip == true)
	Sfx().Fx("ClawSlash", pos, 0.8, 0.85 + math.random() * 0.3, 140)
end

local function splat(pos: Vector3, data)
	local color = if typeof(data.Color) == "Color3" then data.Color else Color3.fromRGB(150, 230, 60)
	local r = tonumber(data.Radius) or 4
	if data.Style == "Wisp" then
		Vfx.Emit("Wisps", pos + Vector3.new(0, 1.5, 0), 10, { Color = color, Scale = r / 4, Spread = 180 })
		Vfx.Light(pos + Vector3.new(0, 2, 0), color, 4, r * 3, 0.5)
		groundRing(pos, r * 1.3, color)
		Sfx().Fx("ElectricZap", pos, 0.5, 1.6, 140)
	elseif data.Water then
		Vfx.Splash(pos, 1.6, color)
		Sfx().Fx("Splash", pos, 0.7, 1.1, 140)
	else
		Vfx.Splash(pos, r / 3, color)
		Vfx.Emit("Bubbles", pos + Vector3.new(0, 1, 0), 8, { Color = color:Lerp(WHITE, 0.35), Scale = 1.1, Spread = 70 })
		groundRing(pos, r * 1.2, color)
		Sfx().Fx("Spit", pos, 0.7, 0.8, 140)
	end
end

-- how a normal attack landed on someone
local function creatureHit(pos: Vector3, data)
	local style = data.Style
	local size = tonumber(data.Size) or 6
	local scale = math.clamp(size / 8, 0.7, 2.2)
	local from = if typeof(data.From) == "Vector3" then data.From else pos
	local dir = Vector3.new(pos.X - from.X, 0, pos.Z - from.Z)
	dir = if dir.Magnitude > 0.1 then dir.Unit else Vector3.zAxis
	if style == "Swipe" then
		Vfx.ClawSwipe(pos, Color3.fromRGB(255, 90, 70), scale)
	elseif style == "Headbutt" then
		Vfx.Hit(pos, { Color = YELLOW, Scale = scale * 1.3, Normal = -dir })
		Vfx.Sparkle(pos + Vector3.new(0, 2, 0), YELLOW, scale, 6)
	elseif style == "TailWhip" then
		Vfx.Hit(pos, { Color = Color3.fromRGB(255, 200, 150), Scale = scale * 1.4, Normal = -dir })
		Vfx.Emit("AirRing", pos, 1, { Color = WHITE, Scale = scale * 1.5 })
	else
		Vfx.Hit(pos, { Color = Color3.fromRGB(255, 70, 60), Scale = scale, Normal = -dir })
	end
end

local function onItemFx(kind: string, pos: any, data: any)
	if typeof(pos) ~= "Vector3" then
		return
	end
	data = if type(data) == "table" then data else {}
	if kind == "CreatureMove" then
		local model = data.Model
		if typeof(model) ~= "Instance" or not model:IsA("Model") or not model.Parent then
			return
		end
		local color = if typeof(data.Color) == "Color3" then data.Color else Color3.fromRGB(255, 60, 40)
		local text = tostring(data.Name or "")
		if data.To == player then
			screenPrompt(text, color, 2.4)
			return
		end
		if not camNear(pos, 200) then
			return
		end
		nameTag(model, text, color)
		local head = headOf(model)
		if tonumber(data.Dizzy) then
			dizzyStars(model, tonumber(data.Dizzy) :: number)
			Sfx().Fx("Bonk", head or pos, 1, 0.75, 150)
			if head then
				Vfx.Sparkle(head.Position, YELLOW, 1.4, 10)
			end
		elseif not data.NoVoice and head then
			local id, pitch = Sfx().RoarFor(sizeOf(model), model)
			Sfx().PlayAt(id, head, 0.95, pitch, 150 + sizeOf(model) * 12, 1.6)
		end
		-- v136: the move's own sound effect on top of the voice
		if type(data.Sound) == "string" then
			Sfx().Fx(data.Sound, head or pos, 1, 0.95 + math.random() * 0.1, 180)
		end
	elseif kind == "CreatureSound" then
		-- v136: a creature move's sound at a set moment (a roll setting off, a freeze landing, a gummy popping off)
		if type(data.Sound) == "string" and camNear(pos, 220) then
			local model = data.Model
			local at = if typeof(model) == "Instance" and model:IsA("Model") and model.Parent then headOf(model) or pos else pos
			Sfx().Fx(data.Sound, at, 1, 0.95 + math.random() * 0.1, 180)
		end
	elseif kind == "CreatureImpact" then
		if not camNear(pos, 300) then
			return
		end
		local color = if typeof(data.Color) == "Color3" then data.Color else WHITE
		local r = tonumber(data.Radius) or 6
		groundRing(pos, r * 1.3, color)
		Vfx.Dust(pos + Vector3.new(0, 1, 0), nil, math.clamp(r / 4, 0.8, 2.5), 8)
		if data.Leaves then
			Vfx.Emit("Leaves", pos + Vector3.new(0, 2, 0), 10, { Scale = 1.2, Spread = 80 })
		end
		Sfx().Fx("Stomp", pos, math.clamp(r / 8, 0.4, 1), math.clamp(1.6 - r * 0.06, 0.8, 1.5), 160)
		if type(data.Sound) == "string" then
			Sfx().Fx(data.Sound, pos, 1, 0.95 + math.random() * 0.1, 180) -- v136: e.g. the Gummy Bear's squishy landing
		end
	elseif kind == "CreatureBlast" then
		if camNear(pos, 300) then
			blast(tostring(data.Kind), pos, data)
		end
	elseif kind == "CreatureSlash" then
		if camNear(pos, 220) then
			slash(pos, data)
		end
	elseif kind == "CreatureSplat" then
		if camNear(pos, 250) then
			splat(pos, data)
		end
	elseif kind == "CreatureHit" then
		if camNear(pos, 160) then
			creatureHit(pos, data)
		end
	end
end

-- Pack frenzy: red embers off a raptor for as long as the howl lasts
local function watchFrenzy(model: Instance)
	if not model:IsA("Model") then
		return
	end
	model:GetAttributeChangedSignal("FrenzyUntil"):Connect(function()
		local untilT = model:GetAttribute("FrenzyUntil") or 0
		local seconds = untilT - workspace:GetServerTimeNow()
		local head = headOf(model :: Model)
		if seconds <= 0 or not head or not camNear(head.Position, 250) then
			return
		end
		local old = head:FindFirstChild("PH_Frenzy")
		if old then
			old:Destroy()
		end
		local a = Instance.new("Attachment")
		a.Name = "PH_Frenzy"
		a.Parent = head
		local e = Vfx.Loop("RisingGlints", a, 8, { Color = Color3.fromRGB(255, 60, 40), Scale = 0.8, Spread = 60 })
		task.delay(seconds, function()
			Vfx.StopLoop(e)
			Debris:AddItem(a, 1.5)
		end)
	end)
end

function CreatureFx.Init()
	Net.Get("ItemFx").OnClientEvent:Connect(onItemFx)
	for _, m in CollectionService:GetTagged("Dino") do
		watchFrenzy(m)
	end
	CollectionService:GetInstanceAddedSignal("Dino"):Connect(watchFrenzy)
end

return CreatureFx
