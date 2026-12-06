-- VehicleController: driving runs on the driver's client (the server hands it network
-- ownership). Arcade raycast suspension: four springs keep the chassis floating at
-- ride height, throttle pushes along the ground, steering yaws, side-slip is damped.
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

local player = Players.LocalPlayer

local VehicleController = {}

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = false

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

local function drive(model: Model, seat: VehicleSeat, dt: number)
	local chassis = model.PrimaryPart :: BasePart
	local def = Vehicles.List[model:GetAttribute("VehicleId")]
	if not def or not chassis then
		return
	end
	local wrecked = model:GetAttribute("Wrecked")
	params.FilterDescendantsInstances = { model, player.Character }
	local cf = chassis.CFrame
	local size = def.Size
	local mass = chassis.AssemblyMass
	local gravity = workspace.Gravity
	-- hold the chassis center exactly where the tires touch the ground (no floating)
	local rest = model:GetAttribute("GroundOffset") or (def.Ride + size.Y / 2)
	local grounded = 0
	local onWater = false
	local normalSum = Vector3.zero
	local corners = {
		Vector3.new(size.X / 2 - 0.5, 0, -size.Z / 2 + 1),
		Vector3.new(-size.X / 2 + 0.5, 0, -size.Z / 2 + 1),
		Vector3.new(size.X / 2 - 0.5, 0, size.Z / 2 - 1),
		Vector3.new(-size.X / 2 + 0.5, 0, size.Z / 2 - 1),
	}
	-- springs sized for the whole assembly (riders included), so a full jeep sits at the same
	-- height as an empty one
	local stiffness = mass * gravity / 4 * 6
	local damping = mass / 4 * 12
	for _, offset in corners do
		local origin = cf:PointToWorldSpace(offset)
		local down = -cf.UpVector * (rest + 2)
		local hit = workspace:Raycast(origin, down, params)
		if hit then
			grounded += 1
			normalSum += hit.Normal
			if hit.Material == Enum.Material.Water then
				onWater = true
			end
			local compression = rest - hit.Distance
			if compression > -0.4 then
				local pointVel = chassis:GetVelocityAtPosition(origin)
				local upVel = pointVel:Dot(cf.UpVector)
				-- each wheel carries a quarter of the weight up front, so the ride height doesn't sag
				-- under riders (a sagging car drops onto its skid plate and can't move)
				local force = mass * gravity / 4 + compression * stiffness - upVel * damping
				chassis:ApplyImpulseAtPosition(cf.UpVector * math.max(0, force) * dt, origin)
			end
		end
	end
	-- the skid plate and hull are only for resting when parked: while driving they must never
	-- brake the vehicle if they scrape a bump (local change; the driver's client runs the physics)
	if not model:GetAttribute("SlickLocal") then
		model:SetAttribute("SlickLocal", true)
		-- the skid plate only exists so a parked vehicle rests at ride height; while driving the
		-- springs hold it up, so it must not snag on bumps (local change: we own the physics)
		local skid = model:FindFirstChild("Skid") :: BasePart?
		if skid then
			skid.CanCollide = false
		end
		local hull = model:FindFirstChild("Hull") :: BasePart?
		if hull then
			hull.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0.1, 100, 1)
		end
	end
	-- Stability: a spring keeps the body level with the ground under it (or upright in the air),
	-- so bumps, rocks and dino hits rock the vehicle instead of rolling it over.
	if not wrecked then
		local want = if grounded > 0 then normalSum.Unit else Vector3.yAxis
		if want.Y < 0.5 then
			want = Vector3.yAxis
		end
		local up = cf.UpVector
		local axis = up:Cross(want)
		local s = axis.Magnitude
		if s > 1e-4 then
			local angle = math.asin(math.clamp(s, 0, 1))
			if up:Dot(want) < 0 then
				angle = math.pi - angle
			end
			local ang = chassis.AssemblyAngularVelocity
			local yawPart = Vector3.yAxis * ang.Y
			local tilt = ang - yawPart
			local strength = if grounded > 0 then 10 else 4
			local target = axis.Unit * angle * strength
			tilt += (target - tilt) * math.min(1, dt * 6)
			chassis.AssemblyAngularVelocity = yawPart + tilt
		end
		-- no launches: hitting a rock or bump at speed can't fling the vehicle into the air
		local v = chassis.AssemblyLinearVelocity
		if grounded >= 2 and v.Y > 10 then
			chassis.AssemblyLinearVelocity = Vector3.new(v.X, 10, v.Z)
		end
	end
	if grounded == 0 or wrecked then
		return
	end
	local throttle = seat.ThrottleFloat
	local steer = seat.SteerFloat
	local forward = cf.LookVector
	local right = cf.RightVector
	local vel = chassis.AssemblyLinearVelocity
	local forwardSpeed = vel:Dot(forward)
	local speedAbs = math.abs(forwardSpeed)
	local grip = grounded / 4
	local maxSpeed = def.MaxSpeed
	if def.Terrain == "Water" and not onWater then
		maxSpeed *= def.LandSpeedMultiplier or 0.2
	elseif def.Terrain == "Land" and onWater then
		maxSpeed *= 0.35
	end
	local accel = def.Accel
	local braking = math.abs(throttle) > 0.05 and forwardSpeed * throttle < -1
	if braking then
		-- pressing against your direction of travel brakes hard before it reverses
		local dv = math.min(speedAbs, accel * 2.4 * dt)
		chassis:ApplyImpulse(-forward * math.sign(forwardSpeed) * dv * mass * grip)
	elseif math.abs(throttle) > 0.05 then
		local top = if throttle < 0 then maxSpeed * 0.4 else maxSpeed
		if speedAbs < top then
			-- engine power tapers off toward top speed (no instant launch), with extra low-end
			-- torque so you can crawl out of ditches and up banks
			local k = math.max(0.12, 1 - (speedAbs / top) ^ 2)
			local lowEnd = if speedAbs < 8 then 1.7 else 1
			chassis:ApplyImpulse(forward * throttle * accel * k * lowEnd * mass * dt * grip)
		end
	else
		-- engine braking + rolling resistance when you let off the throttle
		local dv = math.min(speedAbs, (5 + speedAbs * 0.35) * dt)
		chassis:ApplyImpulse(-forward * math.sign(forwardSpeed) * dv * mass * grip)
	end
	-- tyre grip on slopes: cancel most of gravity's pull along and across the vehicle, so it
	-- doesn't slide sideways off banks or roll back down a ditch you're climbing out of
	local g = Vector3.new(0, -gravity, 0)
	local hold = if math.abs(throttle) < 0.05 then 0.95 else 0.88
	chassis:ApplyImpulse(-(forward * g:Dot(forward) * hold + right * g:Dot(right) * 0.9) * mass * dt * grip)
	-- side-slip friction: tyres bite, a little slide only at high speed
	local side = vel:Dot(right)
	local bite = if speedAbs > maxSpeed * 0.7 then 9 else 14
	chassis:ApplyImpulse(-right * side * mass * math.min(1, dt * bite) * grip)
	-- steering (works better at speed, reverses when backing up)
	local turnFactor = math.clamp(math.abs(forwardSpeed) / 12, 0, 1) * math.sign(forwardSpeed + 0.01)
	local targetYaw = -steer * def.Turn * turnFactor
	local ang = chassis.AssemblyAngularVelocity
	chassis.AssemblyAngularVelocity = Vector3.new(ang.X * 0.9, ang.Y + (targetYaw - ang.Y) * math.min(1, dt * 8), ang.Z * 0.9)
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
			-- dust puff
			local puff = Instance.new("Part")
			puff.Anchored, puff.CanCollide, puff.CanQuery, puff.Transparency = true, false, false, 1
			puff.Size = Vector3.new(4, 0.5, 4)
			puff.CFrame = CFrame.new(root.Position - Vector3.new(0, 2.8, 0))
			puff.Parent = workspace.CurrentCamera
			local pe = Instance.new("ParticleEmitter")
			pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
			pe.Color = ColorSequence.new(Color3.fromRGB(170, 150, 120))
			pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 4) })
			pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) })
			pe.Lifetime = NumberRange.new(0.6, 1)
			pe.Speed = NumberRange.new(6, 12)
			pe.SpreadAngle = Vector2.new(80, 10)
			pe.Rate = 0
			pe.Parent = puff
			pe:Emit(18)
			game:GetService("Debris"):AddItem(puff, 1.5)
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
			require(Controllers.Parent.UI.NotifyUI).Toast("Look DOWN to dive faster, look UP to climb. Glide off a geyser and fly through the glowing rings for Credits!", "Info")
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
				local origin = (gun:FindFirstChild("Muzzle") :: Attachment).WorldPosition
				local aimHit = workspace:Raycast(cam.Position, cam.LookVector * def.Gun.Range, params)
				local aim = if aimHit then aimHit.Position else cam.Position + cam.LookVector * def.Gun.Range
				local dir = (aim - origin).Unit
				Net.Get("VehicleFire"):FireServer(origin, dir)
				CombatFx.MuzzleFlash(origin)
				CombatFx.Tracer(origin, aim, "VolcanicRepeater")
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
		local mass = chassis.AssemblyMass
		chassis:ApplyImpulse((dir.Unit * force * 0.8 + Vector3.new(0, force * 0.35, 0)) * mass)
		local roll = chassis.CFrame.RightVector:Dot(dir.Unit)
		chassis.AssemblyAngularVelocity += chassis.CFrame.LookVector * (if roll >= 0 then 1 else -1) * force * 0.04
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
