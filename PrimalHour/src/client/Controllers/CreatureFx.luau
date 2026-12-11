-- CreatureFx (v132): what you SEE and HEAR when a wild creature uses one of its moves (server:
-- Services/CreatureMoves). The move's name pops up over the creature's head in its colour while it shouts
-- in its own voice; dizzy creatures get spinning stars; honks, sand kicks, wing gusts, pack howls and lure
-- flashes each have their own effect; and every hit shows how it landed (claw marks, a bonk with stars, a
-- tail whack, a chomp). The ground warnings themselves are BossFx telegraphs (Quiet ones).
-- Cheap on phones: everything is distance-gated, short-lived and uses the shared Vfx emitters.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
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

-- v137 move effects -------------------------------------------------------------------------------------------
-- Shots, beams, burrow trails, orbiting wisps and drifting clouds. Each one is a handful of anchored parts
-- under the camera driven by one Heartbeat connection, distance-gated and gone the moment the move ends.

local CANDY = {
	Color3.fromRGB(255, 90, 170), Color3.fromRGB(120, 220, 255), Color3.fromRGB(255, 220, 70),
	Color3.fromRGB(140, 240, 120), Color3.fromRGB(200, 120, 255),
}

-- (same maths as the server's CreatureMoves, so the beam you see is the beam that hits)
local function rotY(v: Vector3, deg: number): Vector3
	return CFrame.Angles(0, math.rad(deg), 0) * v
end

local function turnToward(cur: Vector3, want: Vector3, maxA: number): Vector3
	local a = math.atan2(cur.X, cur.Z)
	local b = math.atan2(want.X, want.Z)
	local diff = (b - a + math.pi) % (math.pi * 2) - math.pi
	local na = a + math.clamp(diff, -maxA, maxA)
	return Vector3.new(math.sin(na), 0, math.cos(na))
end

local function flatDir(v: Vector3): Vector3?
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.05 then f.Unit else nil
end

local function charRoot(char: any): BasePart?
	if typeof(char) == "Instance" and char:IsA("Model") then
		return char:FindFirstChild("HumanoidRootPart") :: BasePart?
	end
	return nil
end

local function modelOf(v: any): Model?
	return if typeof(v) == "Instance" and v:IsA("Model") and v.Parent then v else nil
end

local function mouthOf(model: Model, dir: Vector3): Vector3
	local head = headOf(model)
	if head then
		return head.Position + dir * (head.Size.Z * 0.5)
	end
	local root = model.PrimaryPart
	return if root then root.Position + Vector3.new(0, sizeOf(model) * 0.3, 0) else Vector3.zero
end

local function piece(size: Vector3, color: Color3, material: Enum.Material?, shape: Enum.PartType?, alpha: number?): BasePart
	local p = beamPart(color, material or Enum.Material.SmoothPlastic)
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.Transparency = alpha or 0
	return p
end

-- what a shot looks like (the first part leads; offsets are from the shot's centre, facing its flight)
local function shotParts(style: string, color: Color3, s: number): { { any } }
	if style == "Ice" then
		return {
			{ piece(Vector3.new(s * 0.6, s * 0.6, s * 2.2), Color3.fromRGB(170, 225, 255), Enum.Material.Glass, nil, 0.1), CFrame.identity },
			{ piece(Vector3.new(s * 0.35, s * 0.35, s * 0.9), Color3.fromRGB(240, 250, 255), Enum.Material.Neon), CFrame.new(0, 0, -s * 1.4) },
		}
	elseif style == "Dart" then
		return {
			{ piece(Vector3.new(s * 0.35, s * 0.35, s * 2.4), color), CFrame.identity },
			{ piece(Vector3.new(s * 0.9, s * 0.9, s * 0.3), Color3.fromRGB(255, 80, 60)), CFrame.new(0, 0, -s * 1.25) },
			{ piece(Vector3.new(s * 0.9, s * 0.08, s * 0.6), WHITE), CFrame.new(0, 0, s * 1.1) },
		}
	elseif style == "Blade" then
		local bone = Color3.fromRGB(235, 225, 200)
		return {
			{ piece(Vector3.new(s * 1.6, s * 0.3, s * 0.5), bone), CFrame.identity },
			{ piece(Vector3.new(s * 0.5, s * 0.3, s * 1.6), bone), CFrame.new(s * 0.55, 0, s * 0.55) },
			{ piece(Vector3.new(s * 0.45, s * 0.34, s * 0.45), color, Enum.Material.Neon), CFrame.new(-s * 0.8, 0, 0) },
		}
	elseif style == "Wisp" then
		return {
			{ piece(Vector3.one * s, color, Enum.Material.Neon, Enum.PartType.Ball), CFrame.identity },
			{ piece(Vector3.one * s * 1.8, color, Enum.Material.Neon, Enum.PartType.Ball, 0.75), CFrame.identity },
		}
	elseif style == "Candy" then
		return { { piece(Vector3.new(s * 0.8, s * 0.8, s * 1.3), CANDY[math.random(1, #CANDY)]), CFrame.identity } }
	elseif style == "Glob" then
		return {
			{ piece(Vector3.one * s, color, Enum.Material.Neon, Enum.PartType.Ball, 0.1), CFrame.identity },
			{ piece(Vector3.one * s * 0.6, color:Lerp(WHITE, 0.4), nil, Enum.PartType.Ball), CFrame.new(0, s * 0.3, s * 0.3) },
		}
	end
	return { { piece(Vector3.one * s, color, Enum.Material.Neon, Enum.PartType.Ball), CFrame.identity } }
end

-- someone standing where a shot is (it stops there: the server hits them at the same moment)
local function shotHits(at: Vector3, radius: number): boolean
	for _, p in Players:GetPlayers() do
		local r = charRoot(p.Character)
		if r and Vector3.new(r.Position.X - at.X, 0, r.Position.Z - at.Z).Magnitude < radius and math.abs(r.Position.Y - at.Y) < radius + 4 then
			return true
		end
	end
	return false
end

local function shot(pos: Vector3, data)
	if type(data.Dirs) ~= "table" or not camNear(pos, 320) then
		return
	end
	local color = if typeof(data.Color) == "Color3" then data.Color else WHITE
	local speed = math.max(tonumber(data.Speed) or 60, 1)
	local range = tonumber(data.Range) or 40
	local s = tonumber(data.Size) or 2
	local radius = tonumber(data.Radius) or 3
	local style = tostring(data.Style or "")
	local back = data.Return == true
	local stopOnHit = not back and data.Pierce ~= true
	local model = modelOf(data.Model)
	for _, dir in data.Dirs do
		if typeof(dir) ~= "Vector3" then
			continue
		end
		local parts = shotParts(style, color, s)
		local lead = parts[1][1] :: BasePart
		Vfx.Trail(lead, { Color = color, Width = math.max(s * 0.7, 0.6), Life = if style == "Wisp" then 0.35 else 0.18, Alpha = 0.25 })
		local out = range / speed
		local total = if back then out * 2.1 else out
		local far = pos + dir * range
		local start = os.clock()
		local conn: RBXScriptConnection
		local function finish(hitSomeone: boolean)
			conn:Disconnect()
			local last = lead.Position
			for _, e in parts do
				(e[1] :: BasePart):Destroy()
			end
			if not hitSomeone and not back then
				Vfx.Sparkle(last, color, 0.8, 4) -- fizzles out where it ends
			end
		end
		conn = RunService.Heartbeat:Connect(function()
			local t = os.clock() - start
			if t >= total then
				finish(false)
				return
			end
			local at
			if not back or t <= out then
				at = pos:Lerp(far, math.min(t / out, 1))
			else
				local home = if model and model.PrimaryPart then model.PrimaryPart.Position else pos
				at = far:Lerp(home, math.min((t - out) / (total - out), 1))
			end
			local cf
			if style == "Blade" then
				cf = CFrame.new(at) * CFrame.Angles(0, t * 18, 0)
			elseif style == "Wisp" or style == "Glob" then
				cf = CFrame.new(at + Vector3.new(0, math.sin(t * 14) * 0.3, 0))
			elseif style == "Candy" then
				cf = CFrame.new(at) * CFrame.Angles(t * 10, t * 7, 0)
			else
				cf = CFrame.lookAt(at, at + dir)
			end
			for _, e in parts do
				(e[1] :: BasePart).CFrame = cf * e[2]
			end
			if stopOnHit and t > 0.05 and shotHits(at, radius) then
				finish(true)
			end
		end)
	end
end

-- a beam out of a creature: sweeping (Sweep degrees over its Duration), turning after you (AimSpeed), a
-- whip, or a tether locked onto a player
local function creatureBeam(pos: Vector3, data)
	local model = modelOf(data.Model)
	if not model or not model.PrimaryPart or not camNear(pos, 320) then
		return
	end
	local color = if typeof(data.Color) == "Color3" then data.Color else WHITE
	local range = tonumber(data.Range) or 40
	local width = tonumber(data.Width) or 3
	local dur = tonumber(data.Duration) or 1
	local style = tostring(data.Style or "Glow")
	local start = os.clock()
	local conn: RBXScriptConnection
	if data.Tether or style == "Tether" then
		local target = charRoot(data.Follow)
		if not target then
			return
		end
		local core = beamPart(WHITE)
		local glow = beamPart(color)
		glow.Transparency = 0.55
		conn = RunService.Heartbeat:Connect(function()
			local t = os.clock() - start
			local head = headOf(model)
			local root = model.PrimaryPart
			local broke = root ~= nil and target.Parent ~= nil and (target.Position - root.Position).Magnitude > range
			if t > dur or broke or not model.Parent or not target.Parent or not head then
				conn:Disconnect()
				core:Destroy()
				glow:Destroy()
				if broke then
					Vfx.Sparkle(target.Position, color, 1.2, 8) -- snapped: you got away
				end
				return
			end
			-- it thickens and pulses faster as the freeze charges up
			local k = t / dur
			local w = width * (1 + 0.35 * math.sin(t * (12 + k * 20))) * (1 + k)
			between(core, head.Position, target.Position, w * 0.35)
			between(glow, head.Position, target.Position, w * 1.3)
		end)
		return
	end
	local dir = (if typeof(data.Direction) == "Vector3" then flatDir(data.Direction) else nil) or Vector3.zAxis
	local sweep = tonumber(data.Sweep)
	local aim = tonumber(data.AimSpeed)
	local follow = charRoot(data.Follow)
	local whip = style == "Whip"
	local core = beamPart(if whip then color else WHITE, if whip then Enum.Material.SmoothPlastic else Enum.Material.Neon)
	local glow = if whip then nil else beamPart(color)
	if glow then
		glow.Transparency = 0.4
	end
	local gp = Vfx.Ground(model.PrimaryPart.Position, 40)
	local baseY = if gp then gp.Y else model.PrimaryPart.Position.Y - 3
	local endY = baseY
	local cur = dir
	local last = start
	local lastFx = -1
	if not whip then
		Vfx.Light(mouthOf(model, dir), color, 1.5, 12, dur)
	end
	conn = RunService.Heartbeat:Connect(function()
		local t = os.clock() - start
		local dt = os.clock() - last
		last = os.clock()
		local root = model.PrimaryPart
		if t > dur or not model.Parent or not root then
			conn:Disconnect()
			core:Destroy()
			if glow then
				glow:Destroy()
			end
			return
		end
		if sweep then
			cur = rotY(dir, sweep * math.min(t / dur, 1))
		elseif aim and follow and follow.Parent then
			local want = flatDir(follow.Position - root.Position)
			if want then
				cur = turnToward(cur, want, math.rad(aim) * dt)
			end
		end
		local from = mouthOf(model, cur)
		local tip = Vector3.new(root.Position.X, 0, root.Position.Z) + cur * range
		if t - lastFx > 0.15 then
			lastFx = t
			local g = Vfx.Ground(Vector3.new(tip.X, baseY + 20, tip.Z), 60)
			endY = if g then g.Y else baseY
			if not whip then
				Vfx.Sparkle(Vector3.new(tip.X, endY + 1, tip.Z), color, 1, 4)
			end
		end
		local to = Vector3.new(tip.X, endY + (if whip then 2.5 else 0.6), tip.Z)
		-- grows in fast, thins out at the end
		local k = math.min(t / 0.12, 1) * (if t > dur - 0.15 then math.max((dur - t) / 0.15, 0) else 1)
		between(core, from, to, (if whip then width * 0.5 else width * 0.35) * k + 0.05)
		if glow then
			between(glow, from, to, width * k + 0.1)
		end
	end)
end

local DIG_COLOR = {
	Shadow = Color3.fromRGB(70, 30, 95), Ice = Color3.fromRGB(225, 240, 255),
	Water = Color3.fromRGB(90, 160, 210), Chocolate = Color3.fromRGB(110, 65, 40),
}

-- churned earth: a burrowing creature's trail (small) or where it dives in / bursts out (Big)
local function dig(pos: Vector3, data)
	if not camNear(pos, 260) then
		return
	end
	local style = tostring(data.Style or "")
	local big = data.Big == true
	local col = DIG_COLOR[style] or Color3.fromRGB(150, 120, 85)
	local g = Vfx.Ground(pos + Vector3.new(0, 4, 0), 12)
	local at = g or pos
	if style == "Water" then
		Vfx.Splash(at, if big then 2.2 else 0.9, if typeof(data.Color) == "Color3" then data.Color else nil)
		if big then
			Vfx.Emit("Ripple", at + Vector3.new(0, 0.3, 0), 2, { Scale = 2 })
		end
	elseif style == "Shadow" then
		Vfx.Emit("GroundSwirl", at + Vector3.new(0, 0.3, 0), 1, { Color = col, Scale = if big then 1.4 else 0.6 })
		Vfx.Dust(at + Vector3.new(0, 1, 0), col, if big then 1.6 else 0.7, if big then 8 else 3)
	else
		Vfx.Dust(at + Vector3.new(0, 1, 0), col, if big then 1.8 else 0.8, if big then 10 else 3)
		if style == "Ice" then
			Vfx.Emit("Shards", at + Vector3.new(0, 1, 0), if big then 10 else 3, { Color = col, Scale = if big then 1 else 0.6 })
		end
	end
	if big then
		Vfx.Emit("Debris", at + Vector3.new(0, 1, 0), 10, { Color = col, Scale = 1.2, Spread = 50 })
		groundRing(at, 7, col, 0.5)
	else
		Vfx.Emit("Debris", at + Vector3.new(0, 0.5, 0), 3, { Color = col, Scale = 0.7, Spread = 35 })
	end
end

-- glowing wisps circling a creature; one leaves every `Every` seconds after `Release` (as each one is fired)
local function orbit(pos: Vector3, data)
	local model = modelOf(data.Model)
	if not model or not camNear(pos, 250) then
		return
	end
	local color = if typeof(data.Color) == "Color3" then data.Color else WHITE
	local n = tonumber(data.Count) or 4
	local radius = tonumber(data.Radius) or 4
	local release = tonumber(data.Release) or 1
	local every = tonumber(data.Every) or 0.3
	local balls = {}
	for i = 1, n do
		local b = piece(Vector3.one * 1.4, color, Enum.Material.Neon, Enum.PartType.Ball)
		Vfx.Trail(b, { Color = color, Width = 1, Life = 0.3 })
		balls[i] = b
	end
	local start = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		local t = os.clock() - start
		local root = model.PrimaryPart
		local alive = 0
		for i, b in balls do
			if b.Parent then
				if not root or t > release + (i - 1) * every - 0.05 then
					b:Destroy()
				else
					alive += 1
					local a = t * 5 + i / n * math.pi * 2
					b.CFrame = CFrame.new(root.Position + Vector3.new(math.cos(a) * radius, sizeOf(model) * 0.3 + math.sin(t * 6 + i), math.sin(a) * radius))
				end
			end
		end
		if alive == 0 then
			conn:Disconnect()
		end
	end)
end

-- a hazard drifting after a player (a cotton-candy cloud, a whirlwind) - simulated the same way as the server
local function cloud(pos: Vector3, data)
	if not camNear(pos, 300) then
		return
	end
	local follow = charRoot(data.Follow)
	local color = if typeof(data.Color) == "Color3" then data.Color else WHITE
	local dur = tonumber(data.Duration) or 4
	local speed = tonumber(data.Speed) or 10
	local radius = tonumber(data.Radius) or 8
	local wind = data.Style == "Wind"
	local puffs = {}
	if wind then
		-- a funnel of see-through rings, wider towards the top
		for i = 1, 4 do
			local w = radius * (0.35 + i * 0.2) * 2
			table.insert(puffs, piece(Vector3.new(1.2, w, w), color, nil, Enum.PartType.Cylinder, 0.55))
		end
	else
		for i = 1, 6 do
			table.insert(puffs, piece(Vector3.one * radius * (0.7 + (i % 3) * 0.18), color:Lerp(WHITE, (i % 3) * 0.12), nil, Enum.PartType.Ball, 0.25))
		end
	end
	local at = pos
	local start = os.clock()
	local last = start
	local lastFx = -1
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		local t = os.clock() - start
		local dt = os.clock() - last
		last = os.clock()
		if t > dur then
			conn:Disconnect()
			for _, p in puffs do
				p:Destroy()
			end
			Vfx.Sparkle(at + Vector3.new(0, 3, 0), color, 1.4, 6)
			return
		end
		if follow and follow.Parent then
			local goal = follow.Position - Vector3.new(0, 3, 0)
			local v = Vector3.new(goal.X - at.X, 0, goal.Z - at.Z)
			local step = speed * dt
			local flatAt = if v.Magnitude <= step then Vector3.new(goal.X, 0, goal.Z) else Vector3.new(at.X, 0, at.Z) + v.Unit * step
			at = Vector3.new(flatAt.X, at.Y + (goal.Y - at.Y) * math.min(dt * 4, 1), flatAt.Z)
		end
		for i, p in puffs do
			if wind then
				p.CFrame = CFrame.new(at + Vector3.new(math.sin(t * 3 + i) * 0.9, i * 2.6, math.cos(t * 3 + i) * 0.9)) * CFrame.Angles(0, t * 9, math.rad(90))
			else
				local a = i / #puffs * math.pi * 2 + t * 0.8
				p.CFrame = CFrame.new(at + Vector3.new(math.cos(a) * radius * 0.45, 3 + (i % 2) * 2.2 + math.sin(t * 2 + i) * 0.5, math.sin(a) * radius * 0.45))
			end
		end
		if t - lastFx > 0.25 then
			lastFx = t
			if wind then
				Vfx.Dust(at + Vector3.new(0, 1, 0), nil, 1.2, 3)
				Vfx.Emit("GroundSwirl", at + Vector3.new(0, 0.3, 0), 1, { Color = color, Scale = radius / 6 })
			else
				Vfx.Sparkle(at + Vector3.new(0, 3, 0), CANDY[math.random(1, #CANDY)], 1, 3)
			end
		end
	end)
end

-- the extra look of a landing (CreatureImpact Style)
local function impactStyle(style: string, pos: Vector3, r: number, color: Color3)
	if style == "Sonic" then
		Vfx.Emit("AirRing", pos + Vector3.new(0, 2, 0), 2, { Color = color, Scale = r / 2.5 })
		Vfx.Emit("Shockwave", pos + Vector3.new(0, 0.3, 0), 1, { Color = color, Scale = r / 6 })
	elseif style == "Candy" then
		for _ = 1, 3 do
			Vfx.Sparkle(pos + Vector3.new(0, 1.5, 0), CANDY[math.random(1, #CANDY)], r / 4, 4)
		end
		Vfx.Emit("Bubbles", pos + Vector3.new(0, 1, 0), 6, { Color = color:Lerp(WHITE, 0.35), Scale = 1.2, Spread = 70 })
	elseif style == "Ice" then
		Vfx.Emit("Shards", pos + Vector3.new(0, 1.5, 0), 10, { Color = Color3.fromRGB(200, 235, 255), Scale = r / 6 })
		Vfx.Emit("Glints", pos + Vector3.new(0, 2, 0), 8, { Color = WHITE, Scale = r / 5 })
	elseif style == "Boom" then
		Vfx.Explosion(pos + Vector3.new(0, 1, 0), { Radius = r, Shake = 0 })
	elseif style == "Lava" then
		Vfx.Explosion(pos + Vector3.new(0, 1, 0), { Radius = r * 0.8, Color = color, Shake = 0, Smoke = false })
	elseif style == "Shadow" or style == "Chocolate" then
		Vfx.Emit("ImplodeRing", pos + Vector3.new(0, 2, 0), 1, { Color = color, Scale = r / 3 })
		Vfx.Emit("Smoke", pos + Vector3.new(0, 1, 0), 6, { Color = color:Lerp(Color3.new(0, 0, 0), 0.4), Scale = r / 5 })
	elseif style == "Water" then
		Vfx.Splash(pos, r / 3, color)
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
		if type(data.Style) == "string" then
			impactStyle(data.Style, pos, r, color) -- v137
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
	elseif kind == "CreatureShot" then
		shot(pos, data)
	elseif kind == "CreatureBeam" then
		creatureBeam(pos, data)
	elseif kind == "CreatureDig" then
		dig(pos, data)
	elseif kind == "CreatureOrbit" then
		orbit(pos, data)
	elseif kind == "CreatureCloud" then
		cloud(pos, data)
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
