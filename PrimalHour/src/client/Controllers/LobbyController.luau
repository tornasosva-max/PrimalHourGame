-- LobbyController (v170, lobby place only): everything that moves in the lobby, drawn on this computer only:
-- the dinos on the meadows and in the sky, the open-world portal, the pads' glow, the giant amber, fire,
-- the smoking volcano and the clouds (v179: the lobby is an island under the open sky).
-- Things far from the camera update less often, so phones only pay for what they can see.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local VfxTextures = require(ReplicatedStorage.Shared.Config.VfxTextures)
local Controllers = script.Parent
local Portal = require(Controllers.Intro.Portal)
local Puppet = require(Controllers.Intro.Puppet)
local MovementController = require(Controllers.MovementController)

local LobbyController = {}

local walkers: { any } = {}
local flyers: { any } = {}
local clouds: { { Model: Model, CF: CFrame, Speed: number, X: number } } = {}
local pads: { any } = {}
local spinners: { { Model: Model, CF: CFrame } } = {}
local folder: Folder

local function buildWalkers()
	for _, p in CollectionService:GetTagged("DinoWalk") do
		if not p:IsA("BasePart") then
			continue
		end
		local puppet = Puppet.new(p:GetAttribute("Species"), p:GetAttribute("Size") or 12, folder)
		if puppet then
			puppet.Visible = true
			table.insert(walkers, {
				P = puppet,
				X = p.Position.X,
				Y = p.Position.Y,
				Z = p.Position.Z,
				ZA = p:GetAttribute("ZA") or p.Position.Z,
				ZB = p:GetAttribute("ZB") or p.Position.Z,
				Still = p:GetAttribute("Speed") == 0,
				Yaw = p:GetAttribute("Yaw"),
				Look = p:GetAttribute("Yaw"),
				Speed = p:GetAttribute("Speed") or 6,
				Dir = if p.Position.X < 0 then -1 else 1,
				Wait = 0,
				Next = math.random(6, 14),
				Move = 1,
				Acc = 0,
			})
		end
		task.wait()
	end
	for i, p in CollectionService:GetTagged("DinoFly") do
		local puppet = p:IsA("BasePart") and Puppet.new(p:GetAttribute("Species"), p:GetAttribute("Size") or 12, folder)
		if puppet then
			puppet.Visible = true
			table.insert(flyers, { P = puppet, Mid = p.Position, R = p:GetAttribute("Radius") or 60, Speed = p:GetAttribute("Speed") or 20, A = i * 2.3, Flap = i * 1.7, Side = if i % 2 == 0 then 1 else -1 })
		end
		task.wait()
	end
end

-- circles in the air: a few flaps, then a glide
local function stepFlyer(w: any, dt: number)
	local p = w.P
	w.A += w.Speed / w.R * dt * w.Side
	local t = os.clock()
	local up = math.sin(t * 0.35 + w.R) * 6
	local at = w.Mid + Vector3.new(math.cos(w.A) * w.R, up, math.sin(w.A) * w.R)
	local ahead = Vector3.new(-math.sin(w.A), math.cos(t * 0.35 + w.R) * 0.12 * w.Side, math.cos(w.A)) * w.Side
	p.CF = CFrame.lookAt(at, at + ahead) * CFrame.Angles(0, 0, -0.32 * w.Side)
	local glide = math.sin(t * 0.5 + w.R) > 0.35
	w.Flap += dt * (if glide then 0 else 6)
	p.ArmReach = if glide then p.ArmReach + (0.1 - p.ArmReach) * math.min(1, dt * 4) else math.sin(w.Flap)
	p.HeadPitch = -0.1
	p:Step(dt)
end

-- walks down the meadow, stops now and then to look at you, turns round at the ends
local function stepWalker(w: any, dt: number, camPos: Vector3)
	local p = w.P
	local want = w.Look or (if w.Dir < 0 then 0 else math.pi) -- (yaw 0 looks along -Z)
	w.Yaw = w.Yaw or want
	local diff = (want - w.Yaw + math.pi) % (math.pi * 2) - math.pi
	w.Yaw += math.clamp(diff, -dt * 0.9, dt * 0.9)
	w.Next -= dt
	if w.Next <= 0 then
		w.Wait = math.random(25, 50) / 10
		w.Next = math.random(12, 26)
		w.Roar = math.random() < 0.5
	end
	w.Wait = math.max(0, w.Wait - dt)
	local go = if w.Wait > 0 or math.abs(diff) > 0.4 then 0 else 1
	w.Move += (go - w.Move) * math.min(1, dt * 3)
	if not w.Still then
		w.Z += w.Dir * w.Speed * w.Move * dt
		if w.Z < math.min(w.ZA, w.ZB) then
			w.Dir = 1
		elseif w.Z > math.max(w.ZA, w.ZB) then
			w.Dir = -1
		end
	end
	p.CF = p:Stand(Vector3.new(w.X, w.Y, w.Z), w.Yaw)
	p.Gait = if w.Still then 0 else w.Move
	if w.Wait > 0 then
		p:LookAt(camPos, math.min(1, w.Wait))
		p.Jaw = if w.Roar and w.Wait > 1 and w.Wait < 2.6 then 0.5 else math.max(0, p.Jaw - dt * 2)
	else
		p.HeadPitch, p.HeadYaw, p.NeckPitch, p.NeckYaw, p.Jaw = 0, 0, math.sin(os.clock() * 0.7 + w.X) * 0.06, 0, 0
	end
	p:Step(dt)
end

local function buildPads()
	for _, m in CollectionService:GetTagged("LobbyPad") do
		local rings = {}
		for _, d in m:GetChildren() do
			if d:IsA("BasePart") and string.find(d.Name, "^Ring") then
				table.insert(rings, { Part = d, CF = d.CFrame, Color = d.Color })
			end
		end
		local gui = m:FindFirstChild("Screen") and m.Screen:FindFirstChildOfClass("SurfaceGui")
		table.insert(pads, { Model = m, Rings = rings, Pos = m:GetPivot().Position, Label = gui and gui:FindFirstChild("Text"), K = 0 })
	end
end

local function stepPad(pad: any, dt: number)
	local m = pad.Model
	local count = m:GetAttribute("Count") or 0
	local goAt = m:GetAttribute("GoAt") or 0
	local leaving = m:GetAttribute("Leaving") == true
	local want = if leaving then 2 elseif count > 0 then 1 else 0
	pad.K += (want - pad.K) * math.min(1, dt * 5)
	local t = os.clock()
	for i, r in pad.Rings do
		-- the glowing rim floats up and hums when somebody is on it
		r.Part.CFrame = r.CF + Vector3.new(0, pad.K * (1.1 + math.sin(t * 3 + i * 0.8) * 0.35), 0)
		r.Part.Color = r.Color:Lerp(Color3.new(1, 1, 1), math.clamp(pad.K * 0.25 + math.sin(t * 2.2 + i) * 0.08, 0, 0.7))
	end
	local label = pad.Label :: TextLabel?
	if label then
		pad.Name = pad.Name or label.Text
		local text = pad.Name
		if leaving then
			text = "GO!"
		elseif count > 0 then
			local left = math.max(0, math.ceil(goAt - workspace:GetServerTimeNow()))
			local slots = m:GetAttribute("Slots") or 1
			text = if slots > 1 then `{count}/{slots}   {left}` else tostring(left)
		end
		if label.Text ~= text then
			label.Text = text
		end
	end
end

local function fire(coal: Instance)
	local size = coal:GetAttribute("Size") or 3.4
	local e = Instance.new("ParticleEmitter")
	e.Texture = VfxTextures.Glow
	e.Color = ColorSequence.new(Color3.fromRGB(255, 220, 120), Color3.fromRGB(255, 90, 30))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0.3) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	e.Speed = NumberRange.new(1.6 * size, 2.6 * size)
	e.SpreadAngle = Vector2.new(12, 12)
	e.Lifetime = NumberRange.new(0.5, 1)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Rate = coal:GetAttribute("Rate") or 16
	e.Parent = coal
end

-- the volcano: slow, fat clouds of smoke
local function smoke(crater: Instance)
	local e = Instance.new("ParticleEmitter")
	e.Texture = VfxTextures.Smoke or VfxTextures.Glow
	e.Color = ColorSequence.new(Color3.fromRGB(150, 104, 96), Color3.fromRGB(96, 92, 110))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 26), NumberSequenceKeypoint.new(1, 80) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0.25), NumberSequenceKeypoint.new(0.7, 0.55), NumberSequenceKeypoint.new(1, 1) })
	e.Speed = NumberRange.new(14, 20)
	e.Acceleration = Vector3.new(2.5, 0, 0)
	e.RotSpeed = NumberRange.new(-10, 10)
	e.Rotation = NumberRange.new(0, 360)
	e.SpreadAngle = Vector2.new(10, 10)
	e.Lifetime = NumberRange.new(9, 12)
	e.LightInfluence = 0.6
	e.Rate = 2.4
	e.Parent = crater
end

-- behind your character, looking down the hallway
function LobbyController.ResetCamera()
	local player = game:GetService("Players").LocalPlayer
	local cam = workspace.CurrentCamera
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		local at = root.Position + Vector3.new(0, 2, 0)
		cam.CFrame = CFrame.lookAt(at + Vector3.new(0, 4, 13), at)
	end
	cam.FieldOfView = 70
	cam.CameraType = Enum.CameraType.Custom
end

function LobbyController.Init()
	folder = Instance.new("Folder")
	folder.Name = "PH_LobbyLocal"
	folder.Parent = workspace
	MovementController.SpeedMultiplier = 1.45 -- it's a long road

	local plane = CollectionService:GetTagged("LobbyPortal")[1] :: BasePart?
	local portal: any = nil
	if plane then
		portal = Portal.new(plane.CFrame, 14.4, folder)
		portal:SetColor(Color3.fromRGB(60, 190, 255))
		portal:SetOpen(1)
		portal.Spin = 0.5
	end
	for _, m in CollectionService:GetTagged("LobbySpin") do
		if m:IsA("Model") then
			table.insert(spinners, { Model = m, CF = m:GetPivot() })
		end
	end
	for _, coal in CollectionService:GetTagged("LobbyFire") do
		fire(coal)
	end
	for _, crater in CollectionService:GetTagged("LobbySmoke") do
		smoke(crater)
	end
	for i, m in CollectionService:GetTagged("LobbyCloud") do
		if m:IsA("Model") then
			table.insert(clouds, { Model = m, CF = m:GetPivot(), Speed = 1.6 + i % 4 * 0.5, X = 0 })
		end
	end
	buildPads()
	task.spawn(buildWalkers)
	-- the loading screen leaves the camera where it was: hand it to Roblox's own follow camera
	task.spawn(function()
		local player = game:GetService("Players").LocalPlayer
		while not player:GetAttribute("PH_Loaded") do
			task.wait(0.1)
		end
		LobbyController.ResetCamera()
	end)

	local frame = 0
	RunService.PreSimulation:Connect(function(dt)
		dt = math.min(dt, 0.1)
		frame += 1
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local pos = cam.CFrame.Position
		if pos.Y > 1000 then
			return -- (falling through the time tunnel)
		end
		for i, w in walkers do
			w.Acc += dt
			local far = math.abs(w.Z - pos.Z) > 130
			if not far or (frame + i) % 6 == 0 then
				local ok, err = pcall(stepWalker, w, math.min(w.Acc, 0.2), pos)
				if not ok and not w.Bad then
					w.Bad = true
					warn("[LobbyController]", err)
				end
				w.Acc = 0
			end
		end
		for i, pad in pads do
			if math.abs(pad.Pos.Z - pos.Z) < 110 or (frame + i) % 8 == 0 then
				stepPad(pad, dt)
			end
		end
		for i, w in flyers do
			local ok, err = pcall(stepFlyer, w, dt)
			if not ok and not w.Bad then
				w.Bad = true
				warn("[LobbyController]", err)
			end
		end
		-- (one cloud a frame: they are slow)
		local c = clouds[frame % math.max(#clouds, 1) + 1]
		if c then
			local x = (c.CF.X + os.clock() * c.Speed + 520) % 1040 - 520
			c.Model:PivotTo(c.CF + Vector3.new(x - c.CF.X, 0, 0))
		end
		if portal and pos.Z < -120 then
			portal:Step(dt)
		elseif portal and frame % 3 == 0 then
			portal:Step(dt * 3)
		end
		if frame % 2 == 0 then
			for _, s in spinners do
				if math.abs(s.CF.Position.Z - pos.Z) < 170 then
					s.Model:PivotTo(s.CF * CFrame.new(0, math.sin(os.clock() * 1.4) * 0.25, 0) * CFrame.Angles(0, os.clock() * 0.7, 0))
				end
			end
		end
	end)
end

return LobbyController
