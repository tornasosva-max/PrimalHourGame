-- RunPeople (v180): the four scientists and the trader are alive. They are rigs like the dinosaurs (Voxel/BoxDino,
-- made in Blender), standing still on the server; this moves their joints on your own screen when you are near.
-- Attribute Pose:
--   Cage   shakes the bars, waves for help when somebody comes     Free   jumps and waves both arms
--   Carry  hangs over your shoulder, legs kicking                  Home   warms up at the fire, nods, waves now and then
--   Trade  breathes, looks at you, holds out a coin
-- And the board at the camp gets a real picture of everybody who is missing.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RunPeople = {}

local ANG, CF = CFrame.Angles, CFrame.new
local FAR = 130

type Person = { Model: Model, Root: BasePart, M: { [string]: Motor6D }, Seed: number, Look: number, Up: number }
local people: { [Instance]: Person } = {}

local function add(m: Instance)
	if not m:IsA("Model") or not m:IsDescendantOf(workspace) then
		return
	end
	local root = m:FindFirstChild("Root") or m:WaitForChild("Root", 10)
	if not root then
		return
	end
	local p: Person = { Model = m, Root = root :: BasePart, M = {}, Seed = math.random() * 10, Look = 0, Up = 0 }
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
local function step(dt: number)
	local me = Players.LocalPlayer.Character
	local my = me and me.PrimaryPart
	local eye = workspace.CurrentCamera.CFrame.Position
	local now = os.clock()
	for m, p in people do
		if not m.Parent then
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
		if pose == "Carry" then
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
	RunService.PreSimulation:Connect(step)
end

return RunPeople
