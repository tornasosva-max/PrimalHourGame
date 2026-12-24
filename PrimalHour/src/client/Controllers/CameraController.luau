-- CameraController: cinematic over-the-shoulder third-person camera.
--  * spring-damped follow (alpha = 1 - exp(-k*dt)) so it trails and never snaps
--  * smoothed look with pitch clamp, mouse / gamepad / touch
--  * shoulder swap (Q / D-pad right), aim zoom (RMB / L2), sprint FOV + bob, turn/strafe roll
--  * spherecast wall collision: pulls in instantly, eases back out (no clipping, no jitter)
--  * character faces the aim direction while aiming or holding a tool
--  * camera profiles for Dino Mode (DinoLarge / DinoSmall)

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage.Shared
local Cfg = require(Shared.Config.Camera)

local Controllers = script.Parent
local State = require(Controllers.State)
local CameraShake = require(Controllers.CameraShake)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local CameraController = {}
CameraController.ExtraFov = 0 -- added to the profile FOV (eased); the wingsuit sets this while gliding
CameraController.DinoScale = 1 -- Dino Mode: bigger dinos push the camera further out (DinoModeController)
CameraController.Zoom = 1 -- v169: how far out you zoomed as a dino (kept for the whole visit)
CameraController.LevelView = false -- (a flying dino looks straight ahead: no PitchBias)
CameraController.LookScale = 1 -- aim assist (phones): the view turns slower while the crosshair is on a dino
CameraController.FaceDir = nil :: Vector3? -- (that turn aims here instead of straight ahead: the dino you're biting)
CameraController.FaceUntil = 0 -- (os.clock) v168: until then the body turns to where you look (a dino's attack)
CameraController.ShiftLock = false -- v177 (survival): your body always looks where the camera looks

local fovPunch = 0
-- A quick FOV kick that springs back (Ultimates, level up).
function CameraController.FovPunch(amount: number)
	fovPunch += amount
end

-- Look state (radians). target* follow input directly; current values are smoothed.
local targetYaw, targetPitch = 0, math.rad(-10)
local yaw, pitch = targetYaw, targetPitch
local lastYaw = yaw

local pivot: Vector3? = nil
local offset = Cfg.Profiles.Ranger.Offset
local SURVIVAL = require(game:GetService("ReplicatedStorage").Shared.Modules.Place).IsSurvival
if SURVIVAL then
	CameraController.Zoom = 1.2 -- (v176: a run starts a little further back, and everybody can zoom)
end
local zoom = CameraController.Zoom
local pitchBias = 0
local inputYaw, inputPitch = 0, 0 -- how far the player turned the view by hand since AimAssist last asked
local distance = offset.Magnitude
local fov = Cfg.Profiles.Ranger.FOV
local roll = 0
local bobTime, bobWeight = 0, 0
local facingYaw: number? = nil

local flyby: {
	Center: Vector3,
	Radius: number,
	Height: number,
	Duration: number,
	Started: number,
	Angle: number,
	Done: (() -> ())?,
}? = nil
local shot: { Get: (number) -> (CFrame, number?), Duration: number, Started: number, Done: (() -> ())? }? = nil

local gamepadLook = Vector2.zero
local activeTouches: { [InputObject]: boolean } = {}
local pinch: number? = nil -- how far apart two fingers were a moment ago

-- Turn the view by hand (radians): the one place every kind of look input ends up.
local function look(dYaw: number, dPitch: number)
	local k = CameraController.LookScale
	targetYaw += dYaw * k
	targetPitch += dPitch * k
	inputYaw += dYaw
	inputPitch += dPitch
end

local castParams = RaycastParams.new()
castParams.FilterType = Enum.RaycastFilterType.Exclude
castParams.RespectCanCollide = true -- see-through decorations (CanCollide off) don't block

local function alpha(k: number, dt: number): number
	return 1 - math.exp(-k * dt)
end

local function lerpAngle(a: number, b: number, t: number): number
	local diff = (b - a + math.pi) % (2 * math.pi) - math.pi
	return a + diff * t
end

local function getRoot(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function getHumanoid(): Humanoid?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function holdingTool(): boolean
	local character = player.Character
	return character ~= nil and character:FindFirstChildOfClass("Tool") ~= nil
end

-- Input --------------------------------------------------------------------------

local function onShoulderSwap(_, inputState)
	if inputState == Enum.UserInputState.Begin then
		State.Set("ShoulderRight", not State.ShoulderRight)
	end
	return Enum.ContextActionResult.Sink
end

local function readLookInput(dt: number)
	local aimMul = State.Aiming and Cfg.AimSensitivityMultiplier or 1

	if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
		local delta = UserInputService:GetMouseDelta()
		local gameSens = UserInputService.MouseDeltaSensitivity
		look(-delta.X * Cfg.MouseSensitivity * aimMul * gameSens, -delta.Y * Cfg.MouseSensitivity * aimMul * gameSens)
	end

	if gamepadLook.Magnitude > 0.15 then
		look(-gamepadLook.X * Cfg.GamepadSpeed * aimMul * dt, gamepadLook.Y * Cfg.GamepadSpeed * 0.7 * aimMul * dt)
	end

	targetPitch = math.clamp(targetPitch, math.rad(Cfg.PitchMin), math.rad(Cfg.PitchMax))
end

function CameraController.ToggleLock()
	if SURVIVAL then
		CameraController.ShiftLock = not CameraController.ShiftLock
		require(script.Parent.SfxController).Fx("Click", nil, 0.7, if CameraController.ShiftLock then 1.4 else 1)
	end
end

local function bindInput()
	if SURVIVAL then
		ContextActionService:BindAction("PH_ShiftLock", function(_, state)
			if state == Enum.UserInputState.Begin and not State.DinoMode then
				CameraController.ToggleLock()
			end
			return Enum.ContextActionResult.Pass
		end, false, Enum.KeyCode.LeftControl)
	end
	ContextActionService:BindAction("PH_ShoulderSwap", onShoulderSwap, false, Enum.KeyCode.V, Enum.KeyCode.DPadRight)
	ContextActionService:SetTitle("PH_ShoulderSwap", "Swap")
	ContextActionService:SetPosition("PH_ShoulderSwap", UDim2.new(1, -170, 1, -150))

	UserInputService.InputChanged:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Thumbstick2 then
			gamepadLook = Vector2.new(input.Position.X, input.Position.Y)
		elseif input.UserInputType == Enum.UserInputType.Touch and activeTouches[input] then
			-- v169: two fingers = pinch to zoom (dinos, and v176 everybody in a run), and then neither of them turns the view
			if State.DinoMode or SURVIVAL then
				local other = nil
				for t in activeTouches do
					if t ~= input then
						other = t
						break
					end
				end
				if other then
					local apart = math.max(20, (Vector2.new(input.Position.X, input.Position.Y) - Vector2.new(other.Position.X, other.Position.Y)).Magnitude)
					if pinch then
						CameraController.AddZoom(pinch / apart)
					end
					pinch = apart
					return
				end
			end
			local aimMul = State.Aiming and Cfg.AimSensitivityMultiplier or 1
			look(-input.Delta.X * Cfg.TouchSensitivity * aimMul, -input.Delta.Y * Cfg.TouchSensitivity * aimMul)
		end
	end)

	-- Touch look: any drag that starts on the right ~60% of the screen and not on a button.
	UserInputService.InputBegan:Connect(function(input, processed)
		if input.UserInputType == Enum.UserInputType.Touch and not processed then
			if input.Position.X > camera.ViewportSize.X * 0.4 then
				activeTouches[input] = true
				pinch = nil
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		activeTouches[input] = nil
		pinch = nil
	end)
end

-- Per-frame update ------------------------------------------------------------------

local function updateMouse()
	if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
		return
	end
	if State.IsMouseFree() then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
	else
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
	end
end

local function update(dt: number)
	dt = math.min(dt, 1 / 15) -- avoid huge jumps after a hitch
	camera.CameraType = Enum.CameraType.Scriptable
	updateMouse()

	local root = getRoot()
	local humanoid = getHumanoid()
	local profile = Cfg.Profiles[State.CameraProfile] or Cfg.Profiles.Ranger

	-- Look smoothing
	readLookInput(dt)
	local lookAlpha = alpha(Cfg.LookSmoothK, dt)
	yaw = lerpAngle(yaw, targetYaw, lookAlpha)
	pitch += (targetPitch - pitch) * lookAlpha

	-- Follow pivot (spring-damped; snaps on respawn/teleport)
	if root then
		local big = if State.DinoMode then CameraController.DinoScale else 1
		local targetPivot = root.Position + Vector3.new(0, profile.PivotHeight * big, 0)
		if profile.PivotForward then
			-- v168 dinos: look at the head and what's in front of it, not at the tail
			local ahead = CFrame.Angles(0, yaw, 0).LookVector * profile.PivotForward * big
			castParams.FilterDescendantsInstances = { player.Character, camera }
			local wall = workspace:Raycast(targetPivot, ahead, castParams)
			targetPivot += if wall then ahead.Unit * math.max(0, wall.Distance - 1.5) else ahead
		end
		if not pivot or (pivot - targetPivot).Magnitude > 40 then
			pivot = targetPivot
		else
			pivot = pivot:Lerp(targetPivot, alpha(Cfg.FollowK, dt))
		end
	end
	if not pivot then
		return
	end

	-- Shoulder / aim offset blend
	local side = State.ShoulderRight and 1 or -1
	local baseOffset = State.Aiming and profile.AimOffset or profile.Offset
	zoom += (CameraController.Zoom - zoom) * alpha(Cfg.Zoom.K, dt)
	local bias = 0
	if State.DinoMode then
		-- (zoomed in: less to the side, so the head never fills the screen)
		baseOffset *= CameraController.DinoScale * Vector3.new(math.min(zoom, 1), zoom, zoom)
		bias = if CameraController.LevelView then 0 else math.rad(profile.PitchBias or 0)
	elseif SURVIVAL and not State.Aiming and State.CameraProfile == "Ranger" then
		baseOffset *= Vector3.new(math.min(zoom, 1), 0.6 + 0.4 * zoom, zoom)
	end
	pitchBias += (bias - pitchBias) * alpha(4, dt)
	local targetOffset = Vector3.new(baseOffset.X * side, baseOffset.Y, baseOffset.Z)
	offset = offset:Lerp(targetOffset, alpha(Cfg.OffsetK, dt))

	local rotation = CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.max(pitch + pitchBias, math.rad(-82)), 0, 0)

	-- Collision: spherecast from the pivot to where the camera wants to be.
	local desired = pivot + rotation:VectorToWorldSpace(offset)
	local toDesired = desired - pivot
	local wanted = toDesired.Magnitude
	local allowed = wanted
	local ignore = { player.Character, camera }
	for _, inst in CollectionService:GetTagged("CameraIgnore") do
		table.insert(ignore, inst)
	end
	castParams.FilterDescendantsInstances = ignore
	if wanted > 0.01 then
		local hit = workspace:Spherecast(pivot, Cfg.CollisionRadius, toDesired, castParams)
		-- v169: a tree trunk or a fence post doesn't pull a big dino's camera in (that threw the view into your
		-- own back every few steps); walls, cliffs and the ground still do
		if State.CameraProfile == "DinoLarge" then
			for _ = 1, 6 do
				local p = hit and hit.Instance
				if not p or not p:IsA("BasePart") or p:IsA("Terrain") then
					break
				end
				local s = p.Size
				local middle = s.X + s.Y + s.Z - math.max(s.X, s.Y, s.Z) - math.min(s.X, s.Y, s.Z)
				if middle > 7 then
					break
				end
				table.insert(ignore, p)
				castParams.FilterDescendantsInstances = ignore
				hit = workspace:Spherecast(pivot, Cfg.CollisionRadius, toDesired, castParams)
			end
		end
		if hit then
			allowed = math.max(hit.Distance - 0.1, Cfg.MinDistance)
		end
	end
	if allowed < distance then
		distance = allowed -- pull in immediately so we never clip into the wall
	else
		distance += (allowed - distance) * alpha(Cfg.CollisionOutK, dt)
	end
	distance = math.min(distance, wanted)
	local cameraPos = if wanted > 0.01 then pivot + toDesired.Unit * distance else pivot

	-- Movement-driven feel: sprint bob, FOV, roll
	local moving = humanoid and humanoid.MoveDirection.Magnitude > 0.1 or false
	local sprinting = State.Sprinting and moving
	bobWeight += ((sprinting and 1 or 0) - bobWeight) * alpha(6, dt)
	if bobWeight > 0.01 then
		bobTime += dt * Cfg.SprintBobFrequency
	end
	local bob = Vector3.new(
		math.cos(bobTime * 0.5) * Cfg.SprintBobAmplitude * 0.6,
		math.abs(math.sin(bobTime)) * Cfg.SprintBobAmplitude,
		0
	) * bobWeight

	local targetFov = if State.Aiming then profile.AimFOV elseif sprinting then profile.SprintFOV else profile.FOV
	targetFov += CameraController.ExtraFov -- wingsuit glide etc.
	fov += (targetFov - fov) * alpha(Cfg.FOVK, dt)
	fovPunch *= math.exp(-dt * 3.5)
	camera.FieldOfView = math.clamp(fov + fovPunch, 20, 110)

	local yawSpeed = math.deg(yaw - lastYaw) / math.max(dt, 1e-3)
	lastYaw = yaw
	local strafe = 0
	if humanoid and moving then
		strafe = rotation.RightVector:Dot(humanoid.MoveDirection)
	end
	local targetRoll = math.clamp(-yawSpeed * Cfg.RollFromTurn - strafe * Cfg.RollFromStrafe, -Cfg.RollMaxDegrees, Cfg.RollMaxDegrees)
	roll += (targetRoll - roll) * alpha(Cfg.RollK, dt)

	-- Shake
	local shakeOffset, shakeRotation = CameraShake.Step(dt, cameraPos)

	local finalCFrame = CFrame.new(cameraPos)
		* rotation
		* CFrame.new(bob + shakeOffset)
		* CFrame.Angles(0, 0, math.rad(roll))
		* shakeRotation

	-- Cinematic fly-by blends over the gameplay camera.
	if flyby then
		local t = (os.clock() - flyby.Started) / flyby.Duration
		if t >= 1 then
			local done = flyby.Done
			flyby = nil
			State.Set("Cinematic", false)
			if done then
				task.spawn(done)
			end
		else
			local angle = flyby.Angle + t * 1.7
			local orbitPos = flyby.Center + Vector3.new(math.cos(angle) * flyby.Radius, flyby.Height, math.sin(angle) * flyby.Radius)
			local orbit = CFrame.lookAt(orbitPos, flyby.Center)
			local w = math.min(1, t / 0.15, (1 - t) / 0.15)
			w = w * w * (3 - 2 * w)
			finalCFrame = finalCFrame:Lerp(orbit, w)
			camera.FieldOfView = fov + (60 - fov) * w
		end
	end

	-- v117: a scripted shot (Elder entrance) blends in, holds, then blends back to the gameplay camera
	if shot then
		local t = (os.clock() - shot.Started) / shot.Duration
		if t >= 1 then
			local done = shot.Done
			shot = nil
			State.Set("Cinematic", false)
			if done then
				task.spawn(done)
			end
		else
			local ok, cf, shotFov = pcall(shot.Get, t)
			if ok and typeof(cf) == "CFrame" then
				local w = math.min(1, t / 0.12, (1 - t) / 0.14)
				w = w * w * (3 - 2 * w)
				finalCFrame = finalCFrame:Lerp(cf * shakeRotation, w)
				camera.FieldOfView = fov + ((shotFov or 55) - fov) * w
			end
		end
	end

	camera.CFrame = finalCFrame
	camera.Focus = CFrame.new(if flyby then flyby.Center else pivot)

	-- Face the aim direction while aiming or holding a tool.
	if root and humanoid and humanoid.Health > 0 then
		local faceAim = State.Aiming or holdingTool() or (os.clock() < CameraController.FaceUntil and not humanoid.PlatformStand)
			or (CameraController.ShiftLock and not State.DinoMode and not State.Downed and not humanoid.PlatformStand)
		humanoid.AutoRotate = not faceAim
		if faceAim and not humanoid.Sit then
			local _, currentYaw, _ = root.CFrame:ToOrientation()
			local dir = CameraController.FaceDir
			local to = if dir and State.DinoMode then math.atan2(-dir.X, -dir.Z) else yaw
			facingYaw = lerpAngle(facingYaw or currentYaw, to, alpha(Cfg.FaceAimK, dt))
			root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, facingYaw :: number, 0)
		else
			facingYaw = nil
		end
	end
end

-- Public API --------------------------------------------------------------------------

function CameraController.SetProfile(name: string)
	if Cfg.Profiles[name] then
		State.Set("CameraProfile", name)
	end
end

-- Orbit a point of interest (landmark discovery), then blend back. onDone runs after.
function CameraController.PlayFlyby(center: Vector3, radius: number, height: number, duration: number, onDone: (() -> ())?)
	local camPos = camera.CFrame.Position
	flyby = {
		Center = center,
		Radius = radius,
		Height = height,
		Duration = duration,
		Started = os.clock(),
		Angle = math.atan2(camPos.Z - center.Z, camPos.X - center.X),
		Done = onDone,
	}
	State.Set("Cinematic", true)
end

-- v117: a scripted camera shot. get(t) returns the camera CFrame (and an optional FOV) for t = 0..1.
function CameraController.PlayShot(get: (number) -> (CFrame, number?), duration: number, onDone: (() -> ())?)
	local this = { Get = get, Duration = duration, Started = os.clock(), Done = onDone }
	shot = this
	State.Set("Cinematic", true)
	-- watchdog: the camera loop pauses while you have no character (dead / respawning), so make
	-- sure the shot always ends and hands the camera back
	task.delay(duration + 0.5, function()
		if shot == this then
			shot = nil
			State.Set("Cinematic", false)
			if onDone then
				task.spawn(onDone)
			end
		end
	end)
end

function CameraController.IsCinematic(): boolean
	return flyby ~= nil or shot ~= nil
end

-- Weapon recoil: kicks the view up (degrees) with a little random yaw.
function CameraController.AddRecoil(degrees: number)
	targetPitch = math.clamp(targetPitch + math.rad(degrees), math.rad(Cfg.PitchMin), math.rad(Cfg.PitchMax))
	targetYaw += math.rad(degrees) * (math.random() - 0.5) * 0.6
end

-- Mobile: dragging a held button (FIRE) also turns the camera, like a look-pad.
function CameraController.AddLook(delta: Vector2)
	local aimMul = State.Aiming and Cfg.AimSensitivityMultiplier or 1
	look(-delta.X * Cfg.TouchSensitivity * aimMul, -delta.Y * Cfg.TouchSensitivity * aimMul)
	targetPitch = math.clamp(targetPitch, math.rad(Cfg.PitchMin), math.rad(Cfg.PitchMax))
end

-- v169: zoom in (< 1) or out (> 1) by a factor, while you're a dino.
function CameraController.AddZoom(factor: number)
	CameraController.Zoom = math.clamp(CameraController.Zoom * factor, Cfg.Zoom.Min, Cfg.Zoom.Max)
end

-- The ZOOM button / a click of the stick: normal -> far -> close -> normal.
function CameraController.NextZoom()
	local taps = Cfg.Zoom.Taps
	local best = 1
	for i, z in taps do
		if math.abs(z - CameraController.Zoom) < math.abs(taps[best] - CameraController.Zoom) then
			best = i
		end
	end
	CameraController.Zoom = taps[best % #taps + 1]
end

-- How far the player turned the view by hand since the last call (radians), for AimAssist.
function CameraController.TakeInput(): (number, number)
	local y, p = inputYaw, inputPitch
	inputYaw, inputPitch = 0, 0
	return y, p
end

-- v147 aim assist: turn the view by a small amount (radians), on top of the player's own input.
function CameraController.Nudge(dYaw: number, dPitch: number)
	targetYaw += dYaw
	targetPitch = math.clamp(targetPitch + dPitch, math.rad(Cfg.PitchMin), math.rad(Cfg.PitchMax))
end

-- v113: swing the view round to look along `dir` (flat), e.g. at an ore vein you start mining.
-- Takes the short way round; the normal smoothing makes it a glide, not a snap.
function CameraController.LookToward(dir: Vector3, pitchDegrees: number?)
	if dir.Magnitude < 0.01 then
		return
	end
	local want = math.atan2(-dir.X, -dir.Z)
	local delta = (want - targetYaw + math.pi) % (math.pi * 2) - math.pi
	targetYaw += delta
	if pitchDegrees then
		targetPitch = math.clamp(math.rad(pitchDegrees), math.rad(Cfg.PitchMin), math.rad(Cfg.PitchMax))
	end
end

-- Current look direction (used by weapons in Phase 4).
function CameraController.GetAimRay(maxDistance: number): (Vector3, Vector3)
	local cf = camera.CFrame
	return cf.Position, cf.LookVector * maxDistance
end

function CameraController.Init()
	bindInput()

	-- Start looking where the character faces after each spawn.
	player.CharacterAdded:Connect(function(character)
		local root = character:WaitForChild("HumanoidRootPart") :: BasePart
		local _, y, _ = root.CFrame:ToOrientation()
		targetYaw, yaw, lastYaw = y, y, y
		pivot = nil
	end)

	RunService:BindToRenderStep("PH_Camera", Enum.RenderPriority.Camera.Value + 1, update)
end

return CameraController
