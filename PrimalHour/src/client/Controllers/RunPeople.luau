-- RunPeople (v180): the four scientists and the trader are alive. They are rigs like the dinosaurs (Voxel/BoxDino,
-- made in Blender), standing still on the server; this moves their joints on your own screen when you are near.
-- Attribute Pose:
--   Cage   shakes the bars, waves for help when somebody comes     Free   jumps and waves both arms
--   Carry  hangs over your shoulder, legs kicking                  Home   warms up at the fire, nods, waves now and then
--   Trade  breathes, looks at you, holds out a coin
--   Work   chops, digs, looks for food (v181)                     Down   lies there and waits for a bandage
-- v181: a scientist who is home has a Role and walks (Survival/Helpers). The server only says where (At, Yaw); the steps
-- between, the name, the health bar and what they carry are made here.
-- And the board at the camp gets a real picture of everybody who is missing.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RunPeople = {}

local Shared = ReplicatedStorage.Shared
local Controllers = script.Parent
local Plain = require(Controllers.Parent.UI.Plain)

local ANG, CF = CFrame.Angles, CFrame.new
local FAR = 130

type Person = { Model: Model, Root: BasePart, M: { [string]: Motor6D }, Seed: number, Look: number, Up: number, At: Vector3?, Yaw: number, Go: number, Step: number, Tag: any, Load: any, Tool: any }
local people: { [Instance]: Person } = {}

local function add(m: Instance)
	if people[m] or not m:IsA("Model") or not m:IsDescendantOf(workspace) then
		return
	end
	local root = m:FindFirstChild("Root") or m:WaitForChild("Root", 10)
	if not root or people[m] then
		return
	end
	local p: Person = { Model = m, Root = root :: BasePart, M = {}, Seed = math.random() * 10, Look = 0, Up = 0, At = nil, Yaw = 0, Go = 0, Step = 0, Tag = nil, Load = nil, Tool = nil }
	people[m] = p
end

-- (streaming brings and takes the pieces)
local function motors(p: Person)
	for _, d in p.Model:GetDescendants() do
		if d:IsA("Motor6D") then
			p.M[d.Name] = d
		end
	end
end

local function set(p: Person, name: string, cf: CFrame)
	local m = p.M[name]
	if m then
		m.Transform = cf
	end
end

local S = math.sin

-- v181 the ones who walk ---------------------------------------------------------------------------------------------------

local TOOLS = { Gather = "RunAxe2", Fight = "Blunderbuss" }
local RED, GREEN = Color3.fromRGB(255, 84, 74), Color3.fromRGB(110, 230, 120)

local function still(m: Model)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = true, false, false, false, false
		end
	end
end

-- the name and the health over the head
local function tag(p: Person)
	local b = Instance.new("BillboardGui")
	b.Name, b.Adornee = "HelperTag", p.Model:FindFirstChild("Skull") or p.Root
	b.Size, b.StudsOffsetWorldSpace = UDim2.fromOffset(150, 40), Vector3.new(0, 2.6, 0)
	b.LightInfluence, b.MaxDistance = 0, 60
	b.ResetOnSpawn = false
	local name = Plain.Text(b, p.Model:GetAttribute("Name") or "", 15, { Size = UDim2.new(1, 0, 0, 20) })
	local back = Instance.new("Frame")
	back.AnchorPoint, back.Position, back.Size = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 22), UDim2.fromOffset(84, 9)
	back.BackgroundColor3, back.BorderSizePixel = Color3.fromRGB(24, 24, 32), 0
	local bar = Instance.new("Frame")
	bar.BorderSizePixel, bar.Size, bar.BackgroundColor3 = 0, UDim2.fromScale(1, 1), GREEN
	for _, f in { back, bar } do
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = f
	end
	bar.Parent = back
	back.Parent = b
	b.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local function show()
		local m = p.Model
		local k = (m:GetAttribute("Health") or 1) / (m:GetAttribute("MaxHealth") or 1)
		local down = m:GetAttribute("Down")
		bar.Size = UDim2.fromScale(math.max(0.02, k), 1)
		bar.BackgroundColor3 = if k < 0.45 then RED else GREEN
		back.Visible = k < 1 and not down
		name.Text = if down then `\u{1FA79} {m:GetAttribute("Name")}` else m:GetAttribute("Name")
		name.TextColor3 = if down then RED else Color3.new(1, 1, 1)
		b.MaxDistance = if down then 320 else 60
		b.Adornee = if down then p.Root else p.Model:FindFirstChild("Skull") or p.Root
	end
	for _, a in { "Health", "Down" } do
		p.Model:GetAttributeChangedSignal(a):Connect(show)
	end
	show()
	p.Tag = b
end

local function drop(p: Person)
	for _, x in { p.Tag, p.Load and p.Load.Model, p.Tool } do
		if x then
			x:Destroy()
		end
	end
	p.Tag, p.Load, p.Tool = nil, nil, nil
end

-- every frame, right before it is drawn: glide to where the server says
local function glide(dt: number)
	for m, p in people do
		if not m.Parent then
			drop(p)
			continue
		end
		local at = m:GetAttribute("At")
		if not at then
			continue
		end
		if not p.Tag then
			tag(p)
		end
		local yaw = m:GetAttribute("Yaw") or 0
		local was = p.At or at
		if (at - was).Magnitude > 30 then
			was = at
		end
		local now = was:Lerp(at, 1 - math.exp(-dt * 7))
		p.At = now
		local turn = (yaw - p.Yaw + math.pi) % (math.pi * 2) - math.pi
		p.Yaw += turn * math.min(1, dt * 8)
		local speed = ((now - was) * Vector3.new(1, 0, 1)).Magnitude / math.max(dt, 1e-3)
		p.Go += (speed - p.Go) * math.min(1, dt * 9)
		p.Step += dt * (3.5 + p.Go * 0.75)
		if (now - workspace.CurrentCamera.CFrame.Position).Magnitude < FAR + 40 then
			p.Root.CFrame = CF(now) * ANG(0, p.Yaw, 0) * p.Root.PivotOffset:Inverse()
			local hand = p.M.ArmR and p.M.ArmR.Part1
			-- what they carry, in front of the chest
			local kind = m:GetAttribute("Load")
			if (p.Load and p.Load.Kind) ~= kind then
				if p.Load then
					p.Load.Model:Destroy()
				end
				p.Load = nil
				if kind then
					local x = require(Shared.Modules.RunItems).Build(kind)
					still(x)
					x.Parent = workspace.CurrentCamera
					p.Load = { Kind = kind, Model = x }
				end
			end
			if p.Load then
				p.Load.Model:PivotTo(CF(now) * ANG(0, p.Yaw, 0) * CF(0, 3.1 + math.abs(S(p.Step)) * 0.12, -1.9))
			end
			-- their tool, in the hand
			local id = TOOLS[m:GetAttribute("Role") or ""]
			if id and not p.Tool and hand then
				local ok, x = pcall(require(Shared.Modules.ItemModels).Build, id)
				if ok and x then
					still(x)
					x.Parent = workspace.CurrentCamera
					p.Tool = x
				else
					p.Tool = Instance.new("Model")
				end
			end
			if p.Tool and hand and p.Tool.PrimaryPart then
				local down = m:GetAttribute("Down")
				p.Tool:PivotTo(hand.CFrame * CF(0, -hand.Size.Y * 0.5, 0) * ANG(if m:GetAttribute("Role") == "Fight" then -math.pi / 2 else 0, 0, 0) * CF(0, if down then -2 else 0, 0))
			end
		end
	end
end

local function step(dt: number)
	local me = Players.LocalPlayer.Character
	local my = me and me.PrimaryPart
	local eye = workspace.CurrentCamera.CFrame.Position
	local now = os.clock()
	for m, p in people do
		if not m.Parent then
			drop(p)
			people[m] = nil
			continue
		end
		if (p.Root.Position - eye).Magnitude > FAR then
			continue
		end
		if not p.M.Head or not p.M.Head.Parent then
			motors(p)
			continue
		end
		local t = now + p.Seed
		local pose = m:GetAttribute("Pose")
		-- the head follows you
		local look, near = 0, false
		if my then
			local o = p.Root.CFrame:PointToObjectSpace(my.Position)
			near = o.Magnitude < 34
			if near and o.Z < 2 then
				look = math.clamp(math.atan2(-o.X, -o.Z), -1, 1)
			end
		end
		p.Look += (look - p.Look) * math.min(1, dt * 5)
		p.Up += ((if near then 1 else 0) - p.Up) * math.min(1, dt * 4)
		local breath = S(t * 1.8) * 0.02
		if pose == "Down" then -- flat on the back, breathing, one arm up when you come near
			set(p, "Pelvis", CF(0, -2.1, 0) * ANG(1.5, 0, 0))
			set(p, "Head", ANG(0.1 + breath * 3, S(t * 0.8) * 0.2, 0))
			set(p, "ArmL", ANG(0.2 + p.Up * (1.2 + S(t * 6) * 0.2), 0, -0.4))
			set(p, "ArmR", ANG(0.1, 0, 0.5))
			set(p, "LegL", ANG(0.05, 0, -0.12))
			set(p, "LegR", ANG(0.25, 0, 0.12))
		elseif m:GetAttribute("At") and (p.Go > 1.2 or pose == "Work" or workspace:GetServerTimeNow() - (m:GetAttribute("ActAt") or 0) < 0.6) then
			-- walking, working, throwing
			local w = math.clamp(p.Go / 9, 0, 1)
			local s = S(p.Step)
			local ago = workspace:GetServerTimeNow() - (m:GetAttribute("ActAt") or 0)
			set(p, "Pelvis", CF(0, math.abs(s) * 0.16 * w, 0) * ANG(-0.08 * w, s * 0.07 * w, 0))
			set(p, "Head", ANG(0.05, p.Look * 0.5, s * 0.03))
			set(p, "LegL", ANG(s * 0.75 * w, 0, 0))
			set(p, "LegR", ANG(-s * 0.75 * w, 0, 0))
			local left, right = -s * 0.6 * w, s * 0.6 * w
			if m:GetAttribute("Load") then
				left, right = 1.25, 1.25
			end
			if pose == "Work" then
				right = 1.4 + S(t * 9) * 0.95
				left = 0.7 + S(t * 9 - 0.4) * 0.4
			end
			if ago >= 0 and ago < 0.6 then
				right = if m:GetAttribute("Role") == "Fight" then 1.57 + 0.5 * math.max(0, 1 - ago * 6) else 2.9 - math.clamp((ago - 0.2) * 7, 0, 2.2)
			end
			set(p, "ArmL", ANG(left, 0, 0))
			set(p, "ArmR", ANG(right, 0, 0))
		elseif pose == "Carry" then
			set(p, "Pelvis", ANG(S(t * 9) * 0.04, 0, S(t * 4.5) * 0.05))
			set(p, "Head", ANG(0.45 + S(t * 3) * 0.12, p.Look * 0.3, 0))
			set(p, "ArmL", ANG(2.5 + S(t * 6) * 0.25, 0, 0.15))
			set(p, "ArmR", ANG(1.1 + S(t * 5) * 0.12, 0, -0.1))
			set(p, "LegL", ANG(S(t * 8) * 0.22, 0, 0))
			set(p, "LegR", ANG(-S(t * 8) * 0.22, 0, 0))
		elseif pose == "Free" then
			local hop = math.abs(S(t * 5))
			set(p, "Pelvis", CF(0, hop * 0.7, 0) * ANG(0, 0, S(t * 5) * 0.05))
			set(p, "Head", ANG(0.08, p.Look, 0))
			set(p, "ArmL", ANG(2.7, 0, -0.25 + S(t * 11) * 0.35))
			set(p, "ArmR", ANG(0.35 + hop * 0.5, 0, 0.1))
			set(p, "LegL", ANG(0.25 * hop, 0, 0))
			set(p, "LegR", ANG(-0.25 * hop, 0, 0))
		elseif pose == "Cage" then
			-- far away: hangs the head. Near: waves an arm for help
			local w = p.Up
			set(p, "Pelvis", ANG(S(t * 23) * 0.006, 0, S(t * 1.4) * 0.03))
			set(p, "Head", ANG(-0.4 * (1 - w) + 0.12 * w, p.Look, S(t * 0.8) * 0.06))
			set(p, "ArmL", ANG(0.4 * (1 - w) + 2.6 * w, 0, w * (-0.2 + S(t * 9) * 0.35)))
			set(p, "ArmR", ANG(0.3 + w * 0.5 + S(t * 2) * 0.05, 0, 0))
			set(p, "LegL", CFrame.identity)
			set(p, "LegR", CFrame.identity)
		elseif pose == "Trade" then
			set(p, "Pelvis", CF(0, S(t * 1.6) * 0.05, 0))
			set(p, "Neck", ANG(-0.1 + breath, p.Look * 0.4, 0))
			set(p, "Head", ANG(S(t * 0.9) * 0.06, p.Look * 0.6, S(t * 0.55) * 0.1))
			set(p, "Jaw", ANG(if near and S(t * 0.7) > 0.2 then -math.max(0, S(t * 13)) * 0.22 else 0, 0, 0))
			set(p, "ArmL", ANG(0.25 + p.Up * (0.75 + S(t * 2.4) * 0.12), 0, 0))
			set(p, "ArmR", ANG(S(t * 1.6) * 0.02, 0, 0))
			set(p, "Tail1", ANG(0, S(t * 1.3) * 0.2, 0))
			set(p, "Tail2", ANG(0, S(t * 1.3 - 0.7) * 0.25, 0))
			set(p, "Tail3", ANG(0, S(t * 1.3 - 1.4) * 0.3, 0))
		else -- Home: hands to the fire, a look round, sometimes a wave
			local wave = math.clamp((S(t * 0.37) - 0.8) * 8, 0, 1) * p.Up
			set(p, "Pelvis", ANG(0, S(t * 0.6) * 0.06, S(t * 0.9) * 0.015))
			set(p, "Head", ANG(breath * 2, p.Look * 0.8 + S(t * 0.5) * 0.12 * (1 - p.Up), 0))
			set(p, "ArmL", ANG(1.1 * (1 - wave) + 2.7 * wave + S(t * 3) * 0.05, 0, wave * (-0.2 + S(t * 9) * 0.35)))
			set(p, "ArmR", ANG(0.25 + breath * 3, 0, 0))
		end
	end
end

-- the picture on the board
local function plate(paper: Instance)
	local gui = paper:WaitForChild("Paper", 10)
	local folder = ReplicatedStorage:WaitForChild("RunPeople", 10)
	local rig = folder and folder:FindFirstChild(paper:GetAttribute("Who") or "")
	if not gui or not rig then
		return
	end
	-- (a 3D picture only draws in a gui of your own, not in one that stands in the world: so a copy of it, stuck on the board)
	local old = gui
	gui = old:Clone()
	gui.Name, gui.Adornee, gui.ResetOnSpawn = "LostPaper", paper, false
	old.Enabled = false
	local stamp, mine = old:FindFirstChild("Safe", true) :: any, gui:FindFirstChild("Safe", true) :: any
	if stamp and mine then
		stamp:GetPropertyChangedSignal("Visible"):Connect(function()
			mine.Visible = stamp.Visible
		end)
	end
	for _, n in { "Coat", "Hair", "Face", "Glass", "Eye", "Mouth" } do
		for _, f in gui:GetChildren() do
			if f.Name == n and f:IsA("GuiObject") then
				f.Visible = false
			end
		end
	end
	local vp = Instance.new("ViewportFrame")
	vp.Name = "Photo"
	vp.BackgroundTransparency = 1
	vp.Position, vp.Size, vp.ZIndex = UDim2.fromScale(0.08, 0.05), UDim2.fromScale(0.84, 0.66), 6
	vp.Ambient, vp.LightColor, vp.LightDirection = Color3.fromRGB(190, 186, 196), Color3.fromRGB(255, 246, 226), Vector3.new(-0.4, -0.8, 0.9)
	local m = rig:Clone()
	for _, d in m:GetDescendants() do
		if d:IsA("Light") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanTouch = true, false, false -- (the board stands in the world: they would fall out of the picture)
		end
	end
	m:PivotTo(CFrame.identity)
	m.Parent = vp
	local skull = m:FindFirstChild("Skull") :: BasePart
	local cam = Instance.new("Camera")
	cam.FieldOfView = 26
	local at = skull.Position - Vector3.new(0, 0.35, 0)
	cam.CFrame = CFrame.lookAt(at + Vector3.new(1.5, 0.4, -6.4), at)
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function RunPeople.Init()
	if not require(ReplicatedStorage.Shared.Modules.Place).IsSurvival then
		return
	end
	for _, m in CollectionService:GetTagged("RunPerson") do
		task.spawn(add, m)
	end
	CollectionService:GetInstanceAddedSignal("RunPerson"):Connect(add)
	for _, x in CollectionService:GetTagged("LostPlate") do
		task.spawn(plate, x)
	end
	CollectionService:GetInstanceAddedSignal("LostPlate"):Connect(plate)
	-- (one that was far away can come back without a signal: look for them now and then)
	task.spawn(function()
		while true do
			task.wait(1)
			for _, m in CollectionService:GetTagged("RunPerson") do
				if not people[m] and m:FindFirstChild("Root") then
					add(m)
				end
			end
		end
	end)
	RunService.PreSimulation:Connect(step)
	RunService.PreRender:Connect(glide)
end

return RunPeople
