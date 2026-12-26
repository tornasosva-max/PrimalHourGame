-- RunTraps (v180): the moving things of the camp on your own screen: traps that snap, swing, saw, burn and zap
-- (server: Survival/Traps, event "Trap"), the dish of the radar, the drill, the ring of the time gate, and what the
-- workbench gets with every level. Only what is near you moves.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Modules.Net)
local Controllers = script.Parent
local CameraShake = require(Controllers.CameraShake)
local SfxController = require(Controllers.SfxController)

local RunTraps = {}

local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local C3 = Color3.fromRGB
local NEON = Enum.Material.Neon
local FAR = 110
local GLOWTEX = "rbxassetid://112884307594948"
local MOVES = { "Pop", "Swing", "Blade", "Bubble", "Dish", "Bit", "Ring" }

type Thing = { Model: Model, Id: string, Parts: { [string]: Model }, Home: { [string]: CFrame }, At: { [string]: number }, Dir: number, Phase: number }
local things: { [Instance]: Thing } = {}
local fx: Folder

local function near(pos: Vector3, studs: number): boolean
	return (pos - workspace.CurrentCamera.CFrame.Position).Magnitude < studs
end

local function part(size: Vector3, cf: CFrame, col: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material, p.Color, p.Size, p.CFrame = NEON, col, size, cf
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = fx
	return p
end

local function fade(p: Part, seconds: number, goal: { [string]: any })
	goal.Transparency = goal.Transparency or 1
	TweenService:Create(p, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
	Debris:AddItem(p, seconds + 0.05)
end

local function bits(pos: Vector3, col: Color3, n: number, power: number?)
	for _ = 1, n do
		local p = part(Vector3.one * (0.25 + math.random() * 0.45), CF(pos) * ANG(math.random() * 6, math.random() * 6, 0), col)
		p.Material, p.Anchored = Enum.Material.SmoothPlastic, false
		p.AssemblyLinearVelocity = V(math.random(-12, 12), math.random(8, 22), math.random(-12, 12)) * (power or 1)
		TweenService:Create(p, TweenInfo.new(0.6), { Size = Vector3.one * 0.05 }):Play()
		Debris:AddItem(p, 0.65)
	end
end

-- a fire that burns for a while on a flat square
local function fire(cf: CFrame, size: Vector3, seconds: number, rate: number)
	local p = part(size, cf, C3(255, 140, 40))
	p.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.LightEmission, e.LightInfluence = GLOWTEX, 1, 0
	e.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, C3(255, 236, 150)), ColorSequenceKeypoint.new(0.35, C3(255, 140, 40)), ColorSequenceKeypoint.new(1, C3(150, 26, 10)) })
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.4), NumberSequenceKeypoint.new(1, 0.4) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime, e.Speed, e.SpreadAngle, e.Rate = NumberRange.new(0.35, 0.75), NumberRange.new(9, 17), Vector2.new(9, 9), rate
	e.EmissionDirection = Enum.NormalId.Top
	e.Parent = p
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness = C3(255, 150, 60), 20, 2
	l.Parent = p
	task.delay(seconds, function()
		e.Enabled, l.Enabled = false, false
		Debris:AddItem(p, 1)
	end)
end

local function bolt(a: Vector3, b: Vector3)
	local last = a
	local n = math.max(3, math.floor((b - a).Magnitude / 3))
	for i = 1, n do
		local p = a:Lerp(b, i / n)
		if i < n then
			p += V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2.4
		end
		local len = (p - last).Magnitude
		fade(part(V(0.24, 0.24, len), CFrame.lookAt((last + p) / 2, p), C3(150, 226, 255)), 0.28, { Size = V(0.02, 0.02, len) })
		last = p
	end
end

local HIT: { [string]: (any, Thing?) -> () } = {}

function HIT.Spikes(d, t)
	if t then
		t.At.Pop = os.clock()
	end
	SfxController.Fx("MeleeWhoosh", d.At, 0.7, 1.5)
	SfxController.Fx("MetalClang", d.At, 0.5, 1.3)
	bits(d.At + V(0, 1.5, 0), C3(255, 90, 70), 5, 0.8)
end

function HIT.Tar(d)
	fire(CF(d.At + V(0, 0.5, 0)), V(8, 0.4, 8), d.Time, 60)
	SfxController.Fx("FireBreath", d.At, 0.7, 0.9)
end

function HIT.Boom(d, t)
	if t then
		t.At.Fuse = os.clock()
	end
	SfxController.Fx("Sizzle", d.At, 1, 1.2)
	task.delay(d.Fuse, function()
		local pos = d.At + V(0, 2, 0)
		SfxController.Fx("Boom", pos, 1, 1, 300)
		SfxController.Fx("Explosion", pos, 0.9)
		fade(part(Vector3.one * 4, CF(pos), C3(255, 236, 170), Enum.PartType.Ball), 0.3, { Size = Vector3.one * 22 })
		fade(part(V(0.6, 6, 6), CF(d.At + V(0, 0.6, 0)) * ANG(0, 0, math.pi / 2), C3(255, 150, 50), Enum.PartType.Cylinder), 0.45, { Size = V(0.3, 30, 30) })
		bits(pos, C3(255, 150, 50), 16, 1.5)
		bits(pos, C3(70, 66, 72), 10, 1.3)
		if near(pos, 60) then
			CameraShake.AddTrauma(0.5)
		end
	end)
end

function HIT.Log(d, t)
	if t then
		t.At.Swing, t.Dir = os.clock(), d.Dir
	end
	SfxController.Fx("Creak", d.At, 0.8, 1.2)
	task.delay(0.2, function()
		SfxController.Fx("LeapWhoosh", d.At, 1, 0.7)
		SfxController.Fx("BigThud", d.At, 1, 0.9)
		bits(d.At + V(0, 2.5, 0), C3(196, 146, 90), 8)
		if near(d.At, 40) then
			CameraShake.AddTrauma(0.2)
		end
	end)
end

function HIT.Saw(d)
	bits(d.Hit, C3(255, 220, 120), 3, 0.9)
	if math.random() < 0.5 then
		SfxController.Fx("MetalClang", d.At, 0.35, 1.7 + math.random() * 0.3)
	end
end

function HIT.Flame(d)
	fire(CF(d.At + V(0, 0.7, 0)), V(4.6, 0.3, 4.6), d.Time, 90)
	SfxController.Fx("FireBreath", d.At, 1, 1)
end

function HIT.Darts(d, t)
	local from = t and (t.Model:GetPivot() * CF(0, 4, -2.3)).Position or d.At + V(0, 4, 0)
	local way = d.To - from
	local dart = part(V(0.22, 0.22, 2), CFrame.lookAt(from, d.To), C3(120, 240, 200))
	local time = math.min(0.4, way.Magnitude / 90)
	TweenService:Create(dart, TweenInfo.new(time, Enum.EasingStyle.Linear), { CFrame = CFrame.lookAt(d.To, d.To + way) }):Play()
	Debris:AddItem(dart, time)
	SfxController.Fx("Spit", from, 0.7, 1.6)
	task.delay(time, bits, d.To, C3(120, 240, 200), 3, 0.7)
end

function HIT.Zapper(d)
	local last = d.At + V(0, 6.8, 0)
	fade(part(Vector3.one * 2.4, CF(last), C3(210, 246, 255), Enum.PartType.Ball), 0.3, { Size = Vector3.one * 4.4 })
	for _, p in d.Path do
		bolt(last, p)
		bits(p, C3(150, 226, 255), 3, 0.8)
		last = p
	end
	SfxController.Fx("ElectricZap", d.At, 0.9)
end

function HIT.Freezer(d)
	local pos = d.At + V(0, 1, 0)
	fade(part(V(0.4, 4, 4), CF(pos) * ANG(0, 0, math.pi / 2), C3(190, 240, 255), Enum.PartType.Cylinder), 0.6, { Size = V(0.2, d.Range * 2, d.Range * 2) })
	for k = 0, 9 do
		local a = k / 10 * math.pi * 2
		local out = pos + V(math.cos(a), 0, math.sin(a)) * d.Range * (0.55 + math.random() * 0.4)
		local p = part(V(0.7, 0.3, 0.7), CF(out) * ANG(math.random() - 0.5, a, math.random() - 0.5), C3(170, 226, 250))
		p.Material = Enum.Material.Ice
		TweenService:Create(p, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Size = V(0.8, 2.6, 0.8) }):Play()
		task.delay(1.6, fade, p, 0.4, { Size = V(0.2, 0.2, 0.2) })
	end
	SfxController.Fx("Shatter", pos, 0.9, 1.2)
end

local function add(m: Instance)
	if not m:IsA("Model") or not m:IsDescendantOf(workspace) then
		return
	end
	local t: Thing = { Model = m, Id = m:GetAttribute("Id") or m.Name, Parts = {}, Home = {}, At = {}, Dir = 1, Phase = math.random() * 6 }
	local any = false
	for _, name in MOVES do
		local g = m:FindFirstChild(name)
		if g and g:IsA("Model") then
			t.Parts[name] = g
			t.Home[name] = m:GetPivot():ToObjectSpace(g:GetPivot())
			any = true
		end
	end
	if any or t.Id == "Boom" then
		things[m] = t
	end
end

local function step()
	local now = os.clock()
	for m, t in things do
		if not m.Parent then
			things[m] = nil
			continue
		end
		local base = t.Model:GetPivot()
		if not near(base.Position, FAR) then
			continue
		end
		for name, g in t.Parts do
			local home = base * t.Home[name]
			local age = now - (t.At[name] or -99)
			if name == "Pop" then -- down in the ground, up in a flash, slowly back
				local up = if age < 0.07 then age / 0.07 elseif age < 0.45 then 1 else math.max(0, 1 - (age - 0.45) / 0.4)
				g:PivotTo(home * CF(0, -1.7 * (1 - up), 0))
			elseif name == "Swing" then
				local a = if age < 3 then math.sin(math.min(age * 7, 22)) * 1.15 * math.exp(-age * 1.1) * t.Dir else math.sin(now * 1.2 + t.Phase) * 0.05
				g:PivotTo(home * ANG(a, 0, 0))
			elseif name == "Blade" then
				g:PivotTo(home * CF(math.sin(now * 2.6 + t.Phase) * 3, 0, 0) * ANG(0, 0, -now * 14))
			elseif name == "Bubble" then
				g:PivotTo(home * CF(0, math.sin(now * 2 + t.Phase) * 0.22 - 0.1, 0))
			elseif name == "Dish" or name == "Bit" then
				g:PivotTo(home * ANG(0, now * (if name == "Bit" then 7 else 0.9), 0))
			elseif name == "Ring" then
				g:PivotTo(home * ANG(0, 0, now * 0.5))
			end
		end
		if t.At.Fuse then
			local lamp = t.Model:FindFirstChild("Lamp") :: BasePart?
			if lamp then
				lamp.Size = Vector3.one * (0.5 + math.abs(math.sin(now * 40)) * 0.8)
			end
		end
	end
end

-- the workbench shows its level: a grindstone, gears and a lamp, an amber engine
local function benchLook()
	local world = workspace:FindFirstChild("World")
	local bench = world and world:FindFirstChild("Workbench", true)
	if bench then
		local level = ReplicatedStorage:GetAttribute("Run_Bench") or 1
		for n = 2, 4 do
			local g = bench:FindFirstChild("L" .. n)
			for _, p in g and g:GetDescendants() or {} do
				if p:IsA("BasePart") then
					p.LocalTransparencyModifier = if level >= n then 0 else 1
				end
			end
		end
	end
end

function RunTraps.Init()
	if not require(ReplicatedStorage.Shared.Modules.Place).IsSurvival then
		return
	end
	fx = Instance.new("Folder")
	fx.Name = "PH_RunTraps"
	fx.Parent = workspace
	Net.Get("Run").OnClientEvent:Connect(function(kind, d)
		if kind == "Trap" and HIT[d.K] and near(d.At, 180) then
			HIT[d.K](d, d.Model and things[d.Model])
		end
	end)
	for _, m in CollectionService:GetTagged("RunBuild") do
		add(m)
	end
	CollectionService:GetInstanceAddedSignal("RunBuild"):Connect(function(m)
		task.delay(0.25, add, m) -- (it drops in first, RunFx.BuiltUp; streaming brings the pieces)
	end)
	RunService.RenderStepped:Connect(step)
	ReplicatedStorage:GetAttributeChangedSignal("Run_Bench"):Connect(benchLook)
	task.spawn(function()
		while true do -- (streamed in again? a new run?)
			benchLook()
			task.wait(2)
		end
	end)
end

return RunTraps
