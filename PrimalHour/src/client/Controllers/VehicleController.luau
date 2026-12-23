-- VehicleController: driving runs on the driver's client (the server hands it network
-- ownership). How it moves is in VehicleDrive (v166: no more flinging).
-- Also: jeep gunner seat firing, flip (F) / horn (H), vehicle camera, wingsuit gliding.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Vehicles = require(Shared.Config.Vehicles)
local Net = require(Shared.Modules.Net)

local Controllers = script.Parent
local State = require(Controllers.State)
local ClientData = require(Controllers.ClientData)
local CombatFx = require(Controllers.CombatFx)
local CameraController = require(Controllers.CameraController)
local VehicleDrive = require(Controllers.VehicleDrive)

local player = Players.LocalPlayer

local VehicleController = {}

local params = RaycastParams.new() -- (the jeep gun's aim)
params.FilterType = Enum.RaycastFilterType.Exclude

local function seatInfo(): (Seat?, Model?)
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local model = seat and seat.Parent
	if model and model:IsA("Model") and model:GetAttribute("VehicleId") then
		return seat :: any, model
	end
	return nil, nil
end

-- the car you're driving, so it can get its own weight back when you step out
local driven: Model? = nil
local function stopDriving()
	if driven then
		VehicleDrive.Release(driven)
		driven = nil
	end
end

local function drive(model: Model, seat: VehicleSeat, dt: number)
	local def = Vehicles.List[model:GetAttribute("VehicleId")]
	if not def or not model.PrimaryPart then
		return
	end
	if driven ~= model then
		stopDriving()
		driven = model
	end
	local ignore: { Instance } = { model }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	VehicleDrive.Step(model, def, seat.ThrottleFloat, seat.SteerFloat, dt, ignore)
end

-- Wingsuit -------------------------------------------------------------------------------------------------

local gliding = false
local glideMover: LinearVelocity? = nil
local glideBank = 0
local glideLook: Vector3? = nil

local function ownsWingsuit(): boolean
	local v = ClientData.Get("Vehicles") or {}
	return v.Wingsuit ~= nil
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true

-- Real distance to whatever is under the character (doesn't trust Humanoid.FloorMaterial,
-- which stops updating while the body is tilted into the glide pose or tumbling after a fling).
local function groundGap(root: BasePart): number
	groundParams.FilterDescendantsInstances = { player.Character :: Instance }
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -60, 0), groundParams)
	return if hit then root.Position.Y - hit.Position.Y else math.huge
end

local BAD_STATES = {
	[Enum.HumanoidStateType.FallingDown] = true,
	[Enum.HumanoidStateType.Ragdoll] = true,
	[Enum.HumanoidStateType.Physics] = true,
	[Enum.HumanoidStateType.GettingUp] = true,
	[Enum.HumanoidStateType.Seated] = true,
	[Enum.HumanoidStateType.Swimming] = true,
	[Enum.HumanoidStateType.Dead] = true,
	[Enum.HumanoidStateType.Landed] = true,
	[Enum.HumanoidStateType.Running] = true,
	[Enum.HumanoidStateType.Climbing] = true,
}

-- The glide flag drives the pose, wings and trails (PlayerPoseController), the wind sound
-- (GameSfxController) and the anti-cheat excuse; the server sets it for everyone else to see.
local GLIDE_FOV = 16
local glideSpeed = 55
local shownFlyTip = false
local function setGlideFlag(on: boolean, landed: boolean?)
	local character = player.Character
	if character then
		character:SetAttribute("Gliding", if on then true else nil)
		if landed then
			character:SetAttribute("LandRollAt", workspace:GetServerTimeNow()) -- (server sets it for everyone)
		end
	end
	CameraController.ExtraFov = if on then GLIDE_FOV else 0
	Net.Get("VehicleInput"):FireServer(if on then "GlideOn" elseif landed then "GlideLand" else "GlideOff")
end

-- Sky rings only exist for you while you glide after a geyser launch (v102); landing ends the run.
local geyserFlight = false

-- landed = touched the ground (forward roll + dust), otherwise the suit was closed in the air
local function stopGlide(landed: boolean?)
	local wasGliding = gliding
	gliding = false
	geyserFlight = false
	glideBank, glideLook = 0, nil
	if wasGliding then
		setGlideFlag(false, landed)
	end
	if glideMover then
		local att = glideMover.Attachment0
		glideMover:Destroy()
		if att then
			att:Destroy()
		end
		glideMover = nil
	end
	-- stand the body back up out of the glide pose and drop the glide speed
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if wasGliding and root then
		local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		if look.Magnitude < 0.1 then
			look = Vector3.new(0, 0, -1)
		end
		root.CFrame = CFrame.lookAt(root.Position, root.Position + look.Unit)
		local v = root.AssemblyLinearVelocity
		if landed then
			-- tuck and roll: keep some of the speed going forward (PlayerPoseController plays the roll)
			local flat = Vector3.new(v.X, 0, v.Z)
			local carry = if flat.Magnitude > 0.1 then flat.Unit * math.min(flat.Magnitude * 0.45, 34) else Vector3.zero
			root.AssemblyLinearVelocity = Vector3.new(carry.X, math.min(v.Y, 0) * 0.2, carry.Z)
			local Sfx = require(Controllers.SfxController)
			Sfx.Fx("DinoBodyFall", root.Position, 0.35, 1.8, 80)
			Sfx.Fx("ShovelDig", root.Position, 0.8, 0.8, 60)
			CameraController.FovPunch(-6)
			pcall(function()
				require(Controllers.CameraShake).AddTrauma(0.25)
			end)
			-- dust puff + a ring of dust rolling out (v119: Vfx library), or a splash on water
			local Vfx = require(Controllers.Vfx)
			local g, _, gmat = Vfx.Ground(root.Position, 8)
			local at = g or (root.Position - Vector3.new(0, 2.8, 0))
			if gmat == Enum.Material.Water then
				Vfx.Splash(at, 1.6)
			else
				local dust = Color3.fromRGB(178, 158, 126)
				Vfx.Dust(at, dust, 0.8, 9)
				local a = Vfx.AttachAt(Vfx.Axis(at + Vector3.new(0, 0.2, 0), Vector3.yAxis))
				Vfx.Emit("DustRing", a, 1, { Scale = 0.5, Color = dust })
				Vfx.Reap(a, 1.5)
			end
		else
			root.AssemblyLinearVelocity = Vector3.new(v.X * 0.3, math.min(v.Y, 0), v.Z * 0.3)
		end
		root.AssemblyAngularVelocity = Vector3.zero
	end
end

local function startGlide()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	gliding = true
	setGlideFlag(true)
	-- start at glide speed, or faster if you were already moving fast (a launch / a dive)
	local v = root.AssemblyLinearVelocity
	glideSpeed = math.clamp(math.max(Vehicles.List.Wingsuit.GlideSpeed, Vector3.new(v.X, 0, v.Z).Magnitude), 40, 80)
	if not shownFlyTip then
		shownFlyTip = true
		pcall(function()
			require(Controllers.Parent.UI.NotifyUI).Toast("Look DOWN to dive faster, look UP to climb. Glide off a geyser and fly through the glowing rings for Coins!", "Info")
		end)
	end
	require(Controllers.SfxController).Fx("UltRush", root, 0.8, 0.8, 80) -- the suit snaps open
	local att = Instance.new("Attachment")
	att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.MaxForce = 1e5
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.Parent = root
	glideMover = lv
end

-- Sky course (built by the server into workspace.SkyCourse) -----------------------------------------------

local Course = Vehicles.SkyCourse
local ringReadyAt: { [string]: number } = {}
local lastLaunch = 0
local autoOpenPending = false -- an updraft launch opens the wingsuit by itself near the top

-- Inside an updraft column? Returns its part.
local function updraftAt(pos: Vector3): BasePart?
	for _, u in game:GetService("CollectionService"):GetTagged("Updraft") do
		if u:IsA("BasePart") then
			local r = u:GetAttribute("Radius") or 12
			local top = u:GetAttribute("Top") or (u.Position.Y + 250)
			local flat = Vector3.new(pos.X - u.Position.X, 0, pos.Z - u.Position.Z).Magnitude
			-- the rising air spreads out as it climbs: easy to stay in once you're up high
			local reach = r + math.max(0, pos.Y - u.Position.Y) * 0.3
			if flat < reach and pos.Y > u.Position.Y - 4 and pos.Y < top then
				return u
			end
		end
	end
	return nil
end

-- Rings are built invisible by the server; this client fades them in only during a geyser glide.
-- A ring you already collected (still on cooldown) shows faint.
local ringAlpha = 0 -- 0 = hidden, 1 = fully shown
local ringDirty = true
local function applyRings()
	local folder = workspace:FindFirstChild("SkyCourse")
	if not folder then
		return
	end
	local clock = os.clock()
	for _, m in folder:GetChildren() do
		local id = m:GetAttribute("RingId")
		if id and m:IsA("Model") then
			local cooling = clock < (ringReadyAt[id] or 0)
			local t = 1 - ringAlpha * (if cooling then 0.25 else 1)
			for _, p in m:GetChildren() do
				if p:IsA("BasePart") and p.Name == "Seg" then
					p.Transparency = t
				end
			end
		end
	end
end
local function updateRings(dt: number)
	local want = if gliding and geyserFlight then 1 else 0
	local before = ringAlpha
	ringAlpha = if want > ringAlpha then math.min(1, ringAlpha + dt * 2.5) else math.max(0, ringAlpha - dt * 3)
	if ringAlpha ~= before or ringDirty then
		ringDirty = false
		applyRings()
	end
end
local function ringFlash(_model: Model, _ok: boolean)
	ringDirty = true
end

-- Did the root cross a ring's plane inside the hoop between last frame and now?
local lastRingPos: Vector3? = nil
local function checkRings(root: BasePart)
	local folder = workspace:FindFirstChild("SkyCourse")
	local pos = root.Position
	local prev = lastRingPos or pos
	lastRingPos = pos
	if not folder or not geyserFlight then
		return
	end
	for _, m in folder:GetChildren() do
		local id = m:GetAttribute("RingId")
		if id and m:IsA("Model") and m.PrimaryPart then
			local cf = m.PrimaryPart.CFrame
			if (cf.Position - pos).Magnitude < 60 then
				local a = cf:PointToObjectSpace(prev)
				local b = cf:PointToObjectSpace(pos)
				if (a.Z > 0) ~= (b.Z > 0) or math.abs(b.Z) < 1.5 then
					local t = if a.Z ~= b.Z then a.Z / (a.Z - b.Z) else 0
					local hitPt = a:Lerp(b, math.clamp(t, 0, 1))
					local radius = m:GetAttribute("Radius") or Course.RingRadius
					if Vector2.new(hitPt.X, hitPt.Y).Magnitude < radius + 1 and os.clock() > (ringReadyAt[id] or 0) then
						ringReadyAt[id] = os.clock() + 3 -- (server answer sets the real cooldown)
						Net.Get("SkyRing"):FireServer(id)
						local Sfx = require(Controllers.SfxController)
						Sfx.Fx("Reward", nil, 1.2, 1.25)
						Sfx.Fx("UltRush", nil, 0.6, 1.4)
						CameraController.FovPunch(10)
						glideSpeed = math.min(glideSpeed + 12, Vehicles.List.Wingsuit.MaxSpeed) -- rings give a boost
					end
				end
			end
		end
	end
end

-- Standing in a geyser when it ERUPTS blasts you into the sky (anyone; there's no fall damage).
-- With a wingsuit it then opens by itself near the top of the climb.
local SkyCourseModule = require(ReplicatedStorage.Shared.Modules.SkyCourse)
local geyserTips: { [string]: boolean } = {}
local function checkLaunch(root: BasePart, hum: Humanoid)
	if gliding or hum.SeatPart or os.clock() - lastLaunch < 2 then
		return
	end
	local u = updraftAt(root.Position)
	if not u or root.Position.Y > u.Position.Y + 12 then
		return
	end
	local phase = SkyCourseModule.GeyserPhase(u:GetAttribute("CycleOffset") or 0, workspace:GetServerTimeNow())
	if phase ~= "Erupt" then
		return
	end
	lastLaunch = os.clock()
	local suit = ownsWingsuit()
	autoOpenPending = suit
	geyserFlight = suit -- the rings appear once the suit opens
	local v = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(v.X * 0.3, Course.LaunchSpeed, v.Z * 0.3)
	hum:ChangeState(Enum.HumanoidStateType.Freefall)
	local Sfx = require(Controllers.SfxController)
	Sfx.Fx("UltRush", root, 1, 0.7, 80)
	Sfx.Fx("Splash", root, 0.8, 0.7, 80)
	CameraController.FovPunch(14)
	local tip = if suit
		then "WHOOSH! Your wingsuit opens at the top. Fly through the glowing rings!"
		else "WHOOSH! Get a Wingsuit at the Garage to glide from up here!"
	if not geyserTips[tip] then
		geyserTips[tip] = true
		pcall(function()
			require(Controllers.Parent.UI.NotifyUI).Toast(tip, "Info")
		end)
	end
end

-- After an updraft launch the wingsuit opens by itself near the top of the climb (no timing needed).
local function checkAutoOpen(root: BasePart, hum: Humanoid)
	if not autoOpenPending or os.clock() - lastLaunch < 0.3 then
		return
	end
	if os.clock() - lastLaunch > 3 then
		autoOpenPending = false
		if not gliding then
			geyserFlight = false -- never opened the suit: no ring run
		end
		return
	end
	if root.AssemblyLinearVelocity.Y < 25 and hum.FloorMaterial == Enum.Material.Air and groundGap(root) > 12 then
		autoOpenPending = false
		startGlide()
		glideSpeed = Vehicles.List.Wingsuit.MinSpeed -- start slow so the updraft can carry you up
	end
end

-- Flight model: the camera's pitch trades height for speed. Diving builds speed (and sinks fast),
-- pulling up spends speed to climb; drag eases the speed back toward the cruise speed.
local function updateGlide(dt: number)
	updateRings(dt)
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hum and root and not gliding and hum.Health > 0 then
		checkLaunch(root, hum)
		if not gliding then
			checkAutoOpen(root, hum)
		end
	end
	if not gliding or not hum or not root or not glideMover then
		lastRingPos = nil
		return
	end
	local state = hum:GetState()
	local onGroundState = state == Enum.HumanoidStateType.Landed or state == Enum.HumanoidStateType.Running or state == Enum.HumanoidStateType.Seated
		or state == Enum.HumanoidStateType.Swimming or state == Enum.HumanoidStateType.Climbing or state == Enum.HumanoidStateType.Dead
	if onGroundState or hum.Health <= 0 or hum.SeatPart or groundGap(root) < 4.5 then
		stopGlide(hum.Health > 0 and not hum.SeatPart and state ~= Enum.HumanoidStateType.Swimming)
		return
	end
	local def = Vehicles.List.Wingsuit
	local camLook = workspace.CurrentCamera.CFrame.LookVector
	local look = camLook * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.1 then
		look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	end
	-- - = looking down. The camera normally rests a little below the horizon: that's level flight.
	local pitch = math.clamp(camLook.Y + 0.15, -0.85, 0.6)
	glideSpeed += (-pitch * def.DiveAccel - (glideSpeed - def.GlideSpeed) * def.Drag) * dt
	glideSpeed = math.clamp(glideSpeed, def.MinSpeed, def.MaxSpeed)
	-- path angle follows the look; climbing only works while there's speed to spend
	local climbing = pitch > 0
	local angle = math.asin(pitch) * (if climbing then math.clamp((glideSpeed - def.MinSpeed) / 30, 0, 1) * 0.7 else 0.9)
	local sink = def.GlideSpeed / def.GlideRatio * (if climbing then 0.6 else 1)
	local vy = glideSpeed * math.sin(angle) - sink
	-- updrafts lift you
	-- updrafts lift you like a thermal: you drift slowly forward while the wind carries you up
	local u = updraftAt(root.Position)
	local forward = glideSpeed * math.cos(angle)
	if u then
		vy = math.max(vy, 0) + Course.LiftSpeed
		glideSpeed += (def.MinSpeed - glideSpeed) * math.min(dt * 2, 1)
		forward *= 0.55
	end
	glideMover.VectorVelocity = look.Unit * forward + Vector3.new(0, vy, 0)
	-- faster = wider view (the wind sound already follows the speed)
	CameraController.ExtraFov = GLIDE_FOV - 6 + math.clamp((glideSpeed - def.MinSpeed) / (def.MaxSpeed - def.MinSpeed), 0, 1) * 18
	checkRings(root)
	-- body nearly flat, face down, like a real wingsuit flyer; banks into turns
	local turn = (glideLook or look.Unit):Cross(look.Unit).Y -- + = turning left this frame
	glideLook = look.Unit
	glideBank += (math.clamp(turn * 25, -0.6, 0.6) - glideBank) * 0.1
	root.CFrame = CFrame.lookAt(root.Position, root.Position + look.Unit) * CFrame.Angles(0, 0, glideBank) * CFrame.Angles(math.rad(-78), 0, 0)
end

-- Wheels / propeller (visual, every nearby vehicle) -------------------------------------------------------------

local spin: { [Motor6D]: number } = {}
local function animateVehicles(dt: number)
	local folder = workspace:FindFirstChild("Vehicles")
	if not folder then
		return
	end
	local camPos = workspace.CurrentCamera.CFrame.Position
	for _, model in folder:GetChildren() do
		local chassis = model:IsA("Model") and model.PrimaryPart
		if not chassis or (chassis.Position - camPos).Magnitude > 250 then
			continue
		end
		local cf = chassis.CFrame
		local v = chassis.AssemblyLinearVelocity
		local forward = v:Dot(cf.LookVector)
		local seat = model:FindFirstChild("DriverSeat") :: VehicleSeat?
		local steer = if seat then seat.SteerFloat else 0
		for _, m in chassis:GetChildren() do
			if m:IsA("Motor6D") then
				if string.sub(m.Name, 1, 5) == "Wheel" then
					local radius = m:GetAttribute("Radius") or 1.4
					local a = ((spin[m] or 0) - forward / radius * dt) % (math.pi * 2)
					spin[m] = a
					local isFront = string.sub(m.Name, 6, 6) == "F"
					local yaw = if isFront then -steer * 0.45 else 0
					m.Transform = CFrame.Angles(0, yaw, 0) * CFrame.Angles(a, 0, 0)
				elseif m.Name == "Propeller" then
					local driven = seat and seat.Occupant ~= nil
					local rate = if driven then 18 + math.abs(forward) * 0.4 else 0
					local a = ((spin[m] or 0) + rate * dt) % (math.pi * 2)
					spin[m] = a
					m.Transform = CFrame.Angles(0, 0, a)
				end
			end
		end
	end
end

-- Vehicle HUD: name, health bar, speed (while you're in one) ---------------------------------------------------

local hud = { Gui = nil :: ScreenGui?, Bar = nil :: Frame?, Name = nil :: TextLabel?, Hp = nil :: TextLabel?, Speed = nil :: TextLabel? }
local function buildHud()
	local UIKit = require(Controllers.Parent.UI.UIKit)
	local Theme = UIKit.Theme
	local gui = Instance.new("ScreenGui")
	gui.Name = "PH_VehicleHUD"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 9
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	local panel = UIKit.Panel({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.fromOffset(300, 58), Parent = gui })
	hud.Panel = panel
	UIKit.Stroke(panel, Theme.Accent, 1.5, 0.3)
	hud.Name = UIKit.Label({ Text = "", TextSize = 14, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -110, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd, Parent = panel })
	hud.Speed = UIKit.Label({ Text = "", TextSize = 14, TextColor3 = Theme.Accent, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 6), Size = UDim2.fromOffset(96, 18), Parent = panel })
	local track = Instance.new("Frame")
	track.BackgroundColor3 = Color3.fromRGB(20, 22, 18)
	track.BorderSizePixel = 0
	track.Position = UDim2.fromOffset(12, 30)
	track.Size = UDim2.new(1, -24, 0, 12)
	track.Parent = panel
	UIKit.Corner(track, 4)
	local bar = Instance.new("Frame")
	bar.BorderSizePixel = 0
	bar.Size = UDim2.fromScale(1, 1)
	bar.Parent = track
	UIKit.Corner(bar, 4)
	hud.Hp = UIKit.Label({ Text = "", TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 3, TextStrokeTransparency = 0.5, Parent = track })
	hud.Gui, hud.Bar = gui, bar
	-- v112 phones: smaller (it was almost half the screen wide)
	if require(Controllers.Device).IsMobile() then
		local s = Instance.new("UIScale")
		s.Scale = math.clamp(workspace.CurrentCamera.ViewportSize.Y / 520, 0.62, 1)
		s.Parent = panel
	end
end

local function updateHud(model: Model?)
	if not hud.Gui then
		return
	end
	hud.Gui.Enabled = model ~= nil
	if not model then
		return
	end
	local def = Vehicles.List[model:GetAttribute("VehicleId") or ""]
	-- drivers: bottom of the screen (the loadout bar hides); passengers keep their loadout bar
	-- and money strip, so the panel sits above them
	local seat = seatInfo()
	local passengerY = if require(Controllers.Device).IsMobile() then -70 else -184 -- phones: just above the loadout bar
	hud.Panel.Position = if seat and seat:IsA("VehicleSeat") then UDim2.new(0.5, 0, 1, -18) else UDim2.new(0.5, 0, 1, passengerY)
	local hp = model:GetAttribute("Health") or 0
	local max = math.max(1, model:GetAttribute("MaxHealth") or 1)
	local k = math.clamp(hp / max, 0, 1)
	hud.Name.Text = string.upper(def and def.Name or "Vehicle") .. (if model:GetAttribute("Wrecked") then "  WRECKED" else "")
	hud.Bar.Size = UDim2.fromScale(k, 1)
	hud.Bar.BackgroundColor3 = if k > 0.5 then Color3.fromRGB(110, 210, 120) elseif k > 0.25 then Color3.fromRGB(240, 190, 60) else Color3.fromRGB(230, 70, 60)
	hud.Hp.Text = `{math.ceil(hp)} / {max} HP`
	local chassis = model.PrimaryPart
	local speed = if chassis then chassis.AssemblyLinearVelocity.Magnitude else 0
	hud.Speed.Text = `{math.floor(speed * 0.8)} KM/H`
end

-- Init --------------------------------------------------------------------------------------------------------

function VehicleController.Init()
	local lastGun = 0
	local lastShove = 0
	task.spawn(buildHud)
	RunService.RenderStepped:Connect(function(dt)
		animateVehicles(dt)
	end)
	RunService.Heartbeat:Connect(function(dt)
		local seat, model = seatInfo()
		State.Vehicle = model
		updateHud(model)
		if model and seat and seat:IsA("VehicleSeat") then
			drive(model, seat, dt)
		else
			stopDriving()
		end
		-- vehicle camera profile
		local want = if model then "Vehicle" else "Ranger"
		if State.CameraProfile ~= want and (State.CameraProfile == "Ranger" or State.CameraProfile == "Vehicle") then
			CameraController.SetProfile(want)
		end
		-- gunner fires the mounted gun while LMB is held
		if seat and seat.Name == "GunnerSeat" and model and (UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) or State.MobileFire) and not State.IsMouseFree() then
			local def = Vehicles.List[model:GetAttribute("VehicleId")]
			local gun = model:FindFirstChild("Gun") :: BasePart?
			if def and def.Gun and gun and os.clock() - lastGun > 1 / def.Gun.FireRate then
				lastGun = os.clock()
				local cam = workspace.CurrentCamera.CFrame
				params.FilterDescendantsInstances = { model, player.Character }
				local origin = (gun:FindFirstChild("Muzzle") :: Attachment).WorldPosition
				local aimHit = workspace:Raycast(cam.Position, cam.LookVector * def.Gun.Range, params)
				local aim = if aimHit then aimHit.Position else cam.Position + cam.LookVector * def.Gun.Range
				-- v169 (phones): the big gun gets the aim assist too
				local AimAssist = require(script.Parent.AimAssist)
				local helped = AimAssist.ShotTarget(aim, def.Gun.Range)
				if helped ~= aim then
					aim = helped
					aimHit = workspace:Raycast(cam.Position, (aim - cam.Position) * 1.05, params)
				end
				local dYaw, dPitch = AimAssist.Step(1 / def.Gun.FireRate, def.Gun.Range, true, 0, 0)
				if dYaw then
					CameraController.Nudge(dYaw, dPitch)
				end
				local dir = (aim - origin).Unit
				Net.Get("VehicleFire"):FireServer(origin, dir)
				CombatFx.MuzzleFlash(origin, nil, dir, "JeepGun")
				CombatFx.Tracer(origin, aim, "JeepGun", aimHit)
				CameraController.AddRecoil(0.6)
			end
		end
		updateGlide(dt)
	end)

	-- the server confirmed a sky ring: dim it until it pays again
	Net.Get("SkyRing").OnClientEvent:Connect(function(id, readyIn)
		if type(id) ~= "string" or type(readyIn) ~= "number" then
			return
		end
		ringReadyAt[id] = os.clock() + readyIn
		local folder = workspace:FindFirstChild("SkyCourse")
		local m = folder and folder:FindFirstChild("Ring_" .. id)
		if m then
			ringFlash(m, false)
			task.delay(readyIn, function()
				if m.Parent then
					ringFlash(m, true)
				end
			end)
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		local _, model = seatInfo()
		if model then
			if input.KeyCode == Enum.KeyCode.F then
				Net.Get("VehicleInput"):FireServer("Flip")
			elseif input.KeyCode == Enum.KeyCode.H then
				Net.Get("VehicleInput"):FireServer("Horn")
			end
		elseif input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
			VehicleController.JumpPressed()
		end
	end)
	player.CharacterAdded:Connect(stopGlide)

	-- a big dino slammed the vehicle we're driving: a shove and a wobble, not a launch
	Net.Get("VehicleShove").OnClientEvent:Connect(function(from: Vector3, force: number)
		local _, model = seatInfo()
		local chassis = model and model.PrimaryPart
		if not chassis or typeof(from) ~= "Vector3" or type(force) ~= "number" then
			return
		end
		local dir = (chassis.Position - from) * Vector3.new(1, 0, 1)
		if dir.Magnitude < 0.1 then
			return
		end
		force = math.clamp(force, 0, 30)
		require(Controllers.SfxController).Fx("VehicleCrash", chassis, 0.9, 0.85, 150)
		-- v166: a bump along the ground, never up and never adding to the speed you're being pushed at
		if os.clock() - lastShove < 1 then
			return
		end
		lastShove = os.clock()
		chassis.AssemblyLinearVelocity += dir.Unit * math.min(force * 0.5, 14)
		pcall(function()
			require(Controllers.CameraShake).AddTrauma(0.3)
		end)
	end)

	-- (phones/tablets: HORN / FLIP / EXIT buttons live in UI/MobileControls)
end

-- Jump while falling = open the wingsuit; jump while gliding = close it. Shared by Space and
-- the mobile JUMP button.
function VehicleController.JumpPressed()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if gliding then
		stopGlide()
	elseif root and hum and ownsWingsuit() and hum.FloorMaterial == Enum.Material.Air and root.AssemblyLinearVelocity.Y < -15
		and not BAD_STATES[hum:GetState()] and groundGap(root) > 12 then
		startGlide()
	end
end

-- What the jump button would do right now: "Drop" (gliding), "Glide" (falling with a wingsuit) or nil
function VehicleController.GlideHint(): string?
	if gliding then
		return "Drop"
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if root and hum and hum.FloorMaterial == Enum.Material.Air and root.AssemblyLinearVelocity.Y < -15 and ownsWingsuit() then
		return "Glide"
	end
	return nil
end

function VehicleController.Horn()
	Net.Get("VehicleInput"):FireServer("Horn")
end

function VehicleController.Flip()
	Net.Get("VehicleInput"):FireServer("Flip")
end

-- "Driver", "Gunner", "Passenger" or nil
function VehicleController.SeatRole(): string?
	local seat, model = seatInfo()
	if not seat or not model then
		return nil
	end
	if seat:IsA("VehicleSeat") then
		return "Driver"
	end
	return if seat.Name == "GunnerSeat" then "Gunner" else "Passenger"
end

return VehicleController
