-- DinoModeController: the client side of playing as a dino.
--  LMB bite, 1/2/3 abilities (mobile buttons too), dino camera, leap/charge/dive/sprint/
--  flight movement, the hunger + ability HUD, and the victim side (knockback, stun).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local DinoMode = require(Shared.Config.DinoMode)
local Dinos = require(Shared.Config.Dinos).List
local Net = require(Shared.Modules.Net)

local Controllers = script.Parent
local State = require(Controllers.State)
local Actions = require(Controllers.Actions)
local CameraController = require(Controllers.CameraController)
local MovementController = require(Controllers.MovementController)


local player = Players.LocalPlayer

local DinoModeController = {}

local cooldowns: { [number]: number } = {}
local flying = false
local flyMover: LinearVelocity? = nil
local flyAlign: AlignOrientation? = nil
local flyVelocity = Vector3.zero -- eased, so flight feels like gliding instead of snapping


-- WASD / thumbstick as (x = right, z = back) relative to the camera. Read from the Humanoid's
-- MoveDirection (the movement scripts keep feeding it while we fly), so keyboard, gamepad and the
-- touch stick all work the same.
local function moveVector(): Vector3
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if not hum then
		return Vector3.zero
	end
	local md = hum.MoveDirection
	local cam = workspace.CurrentCamera.CFrame
	local flatLook = Vector3.new(cam.LookVector.X, 0, cam.LookVector.Z)
	local flatRight = Vector3.new(cam.RightVector.X, 0, cam.RightVector.Z)
	if flatLook.Magnitude < 0.01 or md.Magnitude < 0.05 then
		return Vector3.zero
	end
	return Vector3.new(md:Dot(flatRight.Unit), 0, -md:Dot(flatLook.Unit))
end

local function character()
	return player.Character
end

local function rootPart(): BasePart?
	local c = character()
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function species(): string?
	local c = character()
	return c and c:GetAttribute("IsDino") and c:GetAttribute("Species") or nil
end

local function aimPoint(): Vector3
	local cam = workspace.CurrentCamera
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character(), cam }
	local hit = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * 150, params)
	return if hit then hit.Position else cam.CFrame.Position + cam.CFrame.LookVector * 150
end


-- Movement abilities ----------------------------------------------------------------------------------------

local function impulse(velocity: Vector3)
	local r = rootPart()
	if r then
		r.AssemblyLinearVelocity = velocity
	end
end

-- v168: push the body level for a moment (gravity still works). Setting AssemblyLinearVelocity doesn't do it:
-- the Humanoid brakes it away on the very next physics step, so bites, charges and leaps hardly moved you.
local pushId = 0
local function push(way: Vector3 | () -> Vector3, speed: number, seconds: number)
	local r = rootPart()
	if not r then
		return
	end
	pushId += 1
	local id = pushId
	local old = r:FindFirstChild("PH_Push")
	if old then
		old:Destroy()
	end
	local att = Instance.new("Attachment")
	att.Name = "PH_Push"
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	lv.PrimaryTangentAxis = Vector3.xAxis
	lv.SecondaryTangentAxis = Vector3.zAxis
	lv.MaxForce = math.huge
	local function aimIt()
		local d = if type(way) == "function" then way() else way
		lv.PlaneVelocity = Vector2.new(d.X, d.Z) * speed
	end
	aimIt()
	lv.Parent = att
	att.Parent = r
	local endT = os.clock() + seconds
	local conn
	conn = RunService.Heartbeat:Connect(function()
		if os.clock() > endT or id ~= pushId or not att.Parent or flying then
			conn:Disconnect()
			att:Destroy()
			if id == pushId and r.Parent and not flying then
				r.AssemblyLinearVelocity *= Vector3.new(0.25, 1, 0.25)
			end
			return
		end
		aimIt()
	end)
end

local function stopFlight()
	flying = false
	if flyAlign then
		flyAlign:Destroy()
		flyAlign = nil
	end
	if flyMover then
		local a = flyMover.Attachment0
		flyMover:Destroy()
		if a then
			a:Destroy()
		end
		flyMover = nil
	end
	local c = character()
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.PlatformStand = false
		hum.AutoRotate = true
		hum:ChangeState(Enum.HumanoidStateType.Freefall)
	end
end

-- Flying: the Humanoid stops walking (PlatformStand) and we drive the body ourselves.
--   W/A/S/D (or the stick) fly level; look clearly up + W = climb, look down + W = dive
--   Space = straight up, Ctrl = straight down, Shift = fly faster. Let go = hover.
--   Flyers also take off by pressing Space again while in the air (double jump).
--   Hold Ctrl (DOWN) near the ground to land, or press the Flight ability again to drop.
local function startFlight()
	local r = rootPart()
	local c = character()
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if not r or not hum then
		return
	end
	stopFlight()
	flying = true
	hum.PlatformStand = true
	hum.AutoRotate = false
	local att = Instance.new("Attachment")
	att.Name = "PH_FlyAttachment"
	att.Parent = r
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.MaxForce = math.huge
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VectorVelocity = Vector3.new(0, 35, 0)
	lv.Parent = r
	flyMover = lv
	local align = Instance.new("AlignOrientation")
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = att
	align.MaxTorque = math.huge
	align.Responsiveness = 18
	align.CFrame = r.CFrame
	align.Parent = r
	flyAlign = align
	flyVelocity = Vector3.new(0, 35, 0) -- a hop into the air on take-off
end

local landParams = RaycastParams.new()
landParams.FilterType = Enum.RaycastFilterType.Exclude

local function stepFlight(dt: number)
	local r = rootPart()
	local c = character()
	if not r or not c or not flyMover then
		return
	end
	local cam = workspace.CurrentCamera.CFrame
	local mv = moveVector()
	-- level flight by default; you only climb / dive when you clearly look up or down
	local flatLook = Vector3.new(cam.LookVector.X, 0, cam.LookVector.Z).Unit
	local flatRight = Vector3.new(cam.RightVector.X, 0, cam.RightVector.Z).Unit
	local dir = flatRight * mv.X - flatLook * mv.Z
	if dir.Magnitude > 1 then
		dir = dir.Unit
	end
	local lookY = cam.LookVector.Y
	local pitchClimb = if math.abs(lookY) > 0.3 then (lookY - math.sign(lookY) * 0.3) / 0.7 else 0
	local fast = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or State.Sprinting
	local speed = math.clamp(((c:GetAttribute("DinoRun") or 40) * 1.25), 45, 90) * (if fast then 1.6 else 1)
	local vertical = 0
	local goingDown = false
	if UserInputService:IsKeyDown(Enum.KeyCode.Space) or UserInputService:IsKeyDown(Enum.KeyCode.ButtonA) or State.MobileUp then
		vertical = 30
	elseif UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.ButtonL1) or State.MobileDown then
		vertical = -34
		goingDown = true
	end
	-- moving forward while looking up / down climbs / dives
	local forward = -mv.Z
	vertical += forward * pitchClimb * speed * 0.8
	local want = dir * speed + Vector3.new(0, vertical, 0)
	-- a gentle bob while hovering so it looks alive
	if want.Magnitude < 1 then
		want = Vector3.new(0, math.sin(os.clock() * 2) * 1.5, 0)
	end
	flyVelocity = flyVelocity:Lerp(want, 1 - math.exp(-4 * dt))
	-- don't fly into the sky forever
	if r.Position.Y > 700 and flyVelocity.Y > 0 then
		flyVelocity = Vector3.new(flyVelocity.X, 0, flyVelocity.Z)
	end
	flyMover.VectorVelocity = flyVelocity
	-- face where you're flying (or where the camera looks when hovering), banking into turns
	local flat = Vector3.new(flyVelocity.X, 0, flyVelocity.Z)
	local face = if flat.Magnitude > 4 then flat.Unit else Vector3.new(cam.LookVector.X, 0, cam.LookVector.Z).Unit
	local pitchTilt = math.clamp(-flyVelocity.Y / 120, -0.35, 0.35)
	local bank = math.clamp(-mv.X * 0.35, -0.35, 0.35)
	if flyAlign then
		flyAlign.CFrame = CFrame.lookAt(Vector3.zero, face) * CFrame.Angles(pitchTilt, 0, bank)
	end
	-- near the ground: holding DOWN lands you; otherwise you skim over it instead of crashing
	if flyVelocity.Y < 0 then
		landParams.FilterDescendantsInstances = { c }
		local hum = c:FindFirstChildOfClass("Humanoid")
		local reach = (if hum then hum.HipHeight else 3) + r.Size.Y / 2 + 3
		if workspace:Raycast(r.Position, Vector3.new(0, -reach, 0), landParams) then
			if goingDown then
				stopFlight()
				return
			end
			flyVelocity = Vector3.new(flyVelocity.X, 0, flyVelocity.Z)
			flyMover.VectorVelocity = flyVelocity
		end
	end
end

local function onMove(data)
	local r = rootPart()
	if not r then
		return
	end
	if data.Kind == "Leap" and typeof(data.To) == "Vector3" then
		local to = (data.To - r.Position)
		local flat = Vector3.new(to.X, 0, to.Z)
		local dir = if flat.Magnitude > 0.1 then flat.Unit else r.CFrame.LookVector
		-- airborne first, or the Humanoid's ground friction eats the leap
		local hum = character() and (character() :: Model):FindFirstChildOfClass("Humanoid")
		if hum then
			hum:ChangeState(Enum.HumanoidStateType.Jumping)
		end
		impulse(dir * (data.Speed or 60) + Vector3.new(0, 38, 0))
		push(dir, data.Speed or 60, 0.45)
	elseif data.Kind == "Charge" then
		push(function()
			return (workspace.CurrentCamera.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
		end, data.Speed or 50, data.Duration or 1.5)
	elseif data.Kind == "Sprint" then
		MovementController.SpeedMultiplier = data.Multiplier or 1.5
		task.delay(data.Duration or 5, function()
			MovementController.SpeedMultiplier = 1
		end)
	elseif data.Kind == "ToggleFlight" then
		if flying then
			stopFlight()
		else
			startFlight()
		end
	elseif data.Kind == "Dive" and typeof(data.To) == "Vector3" then
		local was = flying
		stopFlight()
		local hum = character() and (character() :: Model):FindFirstChildOfClass("Humanoid")
		if hum then
			hum:ChangeState(Enum.HumanoidStateType.Freefall)
		end
		local way = (data.To - r.Position).Unit
		impulse(way * 120)
		push(way * Vector3.new(1, 0, 1), 120, 0.7)
		if was then
			task.delay(1.2, startFlight)
		end
	end
end

-- Attacks ------------------------------------------------------------------------------------------------------
-- v168 (owner: "you can't tell you did the attack at all"): everything you see and feel happens on the key
-- press: you turn to the target, the pose, the comic-book effects (DinoFx), sounds, camera and movement.
-- The server does the damage and answers with "DinoHit" for each thing you hit.

local FLAT = Vector3.new(1, 0, 1)
local bites = 0
local contactAt = 0
local POSE = { DiveBomb = "Dive", Snatch = "Dive", PackCall = "Roar" }
local POSE_TIME = { Pounce = 0.9, Roar = 1.6, PackCall = 1, TailSweep = 0.7, BiteShake = 1, Spit = 0.5, Stomp = 0.9, Hum = 1.2, Flight = 0.6, DiveBomb = 1.2 }
local MISS = { Bite = true, TailSweep = true, Stomp = true, BiteShake = true, Pounce = true, Charge = true, Spit = true, FireBreath = true, DiveBomb = true }

local function cooldownOf(sp: string, slot: number): number
	local free = if player:GetAttribute("DinoFree") then DinoMode.Free.CooldownMult else 1
	if slot == 0 then
		return math.max(0.7, Dinos[sp].AttackCooldown * 0.7 * (if free < 1 then 0.6 else 1))
	end
	local a = (DinoMode.Abilities[sp] or {})[slot]
	return if a then a.Cooldown * free else 1
end

-- The best thing to bite: close, and more or less where you look.
local function findTarget(range: number, cone: number): (Vector3?, Model?)
	local r, c = rootPart(), character()
	if not r or not c then
		return nil, nil
	end
	-- v169: thumbs are clumsy, so phones find something to bite further round you
	if require(Controllers.Device).IsMobile() then
		range *= 1.25
		cone = if cone > 0.5 then cone - 0.2 else cone - 0.45
	end
	local look = (workspace.CurrentCamera.CFrame.LookVector * FLAT).Unit
	local best, bestScore, who = nil, math.huge, nil
	local function try(pos: Vector3, size: number, m: Model)
		local to = (pos - r.Position) * FLAT
		local d = to.Magnitude - size * 0.5
		if d > range then
			return
		end
		local dot = if to.Magnitude > 0.5 then to.Unit:Dot(look) else 1
		if dot < cone then
			return
		end
		local score = d - dot * range * 0.8
		if score < bestScore then
			best, bestScore, who = pos, score, m
		end
	end
	for _, t in CollectionService:GetTagged("Damageable") do
		if t:IsA("Model") and t ~= c and (t:GetAttribute("Health") or 0) > 0 and not t:GetAttribute("Dead") and not t:GetAttribute("IsDino") and not t:GetAttribute("Ally") then
			try(t:GetPivot().Position, t:GetAttribute("Size") or 4, t)
		end
	end
	if c:GetAttribute("DinoSide") == "Bad" then
		for _, p in Players:GetPlayers() do
			local h = p ~= player and p.Character and not p.Character:GetAttribute("IsDino") and p.Character:FindFirstChild("HumanoidRootPart")
			if h then
				try(h.Position, 3, p.Character :: Model)
			end
		end
	end
	return best, who
end

-- v169: the one your next bite lands on glows red, right through your own body. (Owner: "if you're a big
-- dino it's really difficult to see the dinos under you".)
local mark: Highlight? = nil
local markAt = 0
local function updateMark(sp: string?)
	if sp and os.clock() < markAt then
		return
	end
	markAt = os.clock() + 0.12
	local who: Model? = nil
	if sp and not State.Cinematic and not State.TabletOpen and not flying then
		local _, m = findTarget(DinoMode.BiteReach(Dinos[sp]) * 1.5 + 4, 0.1)
		who = m
	end
	if who and not mark then
		local h = Instance.new("Highlight")
		h.Name = "PH_BiteMark"
		h.FillColor = Color3.fromRGB(255, 60, 40)
		h.FillTransparency = 0.72
		h.OutlineColor = Color3.fromRGB(255, 236, 90)
		h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		h.Parent = player:WaitForChild("PlayerGui")
		mark = h
	end
	if mark and mark.Adornee ~= who then
		mark.Adornee = who
		mark.Enabled = who ~= nil
	end
end

-- a short burst forward, so a bite carries you into the target
local function lunge(dir: Vector3, speed: number, seconds: number)
	local c = character()
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if flying or not hum or hum.FloorMaterial == Enum.Material.Air then
		return
	end
	push(dir, speed, seconds)
end

local function use(slot: number)
	local sp = species()
	local r = rootPart()
	if not sp or not r or State.TabletOpen then
		return
	end
	-- a click on a menu (evolve panel, Alt cursor) isn't a bite; ability keys always work
	if slot == 0 and State.IsMouseFree() then
		return
	end
	local a: any = if slot == 0 then { Type = "Bite" } else (DinoMode.Abilities[sp] or {})[slot]
	if not a then
		return
	end
	local DinoHud = require(Controllers.Parent.UI.DinoHud)
	if os.clock() < (cooldowns[slot] or 0) then
		DinoHud.NotReady(slot)
		return
	end
	cooldowns[slot] = os.clock() + cooldownOf(sp, slot)

	local kind: string = a.Type
	local c = character() :: Model
	local form = c:FindFirstChild("DinoForm") :: Model?
	local size = c:GetAttribute("Size") or 6
	local look3 = workspace.CurrentCamera.CFrame.LookVector
	local look = (look3 * FLAT).Unit

	-- Where to: what you look at, helped onto a dino close to it
	local aim = aimPoint()
	if (aim - r.Position):Dot(look) < 8 + size then
		aim = r.Position + look3 * 100 -- (the crosshair is on something beside or behind you)
	end
	local reach = DinoMode.BiteReach(Dinos[sp])
	local target: Vector3? = nil
	if kind == "Bite" or kind == "BiteShake" then
		target = findTarget(reach * 1.5 + 4, 0.2)
	elseif kind == "Pounce" or kind == "DiveBomb" then
		target = findTarget(60, 0.8)
	elseif kind == "Spit" then
		target = findTarget(a.Range, 0.85)
	elseif kind == "Snatch" then
		target = findTarget(16, -1)
	end
	if target then
		aim = target
	end
	local dir = (aim - r.Position) * FLAT
	dir = if dir.Magnitude > 0.5 then dir.Unit else look
	CameraController.FaceDir = if kind == "FireBreath" or kind == "Charge" then nil else dir
	CameraController.FaceUntil = os.clock() + (if kind == "FireBreath" or kind == "Charge" then a.Duration elseif kind == "BiteShake" then 0.8 else 0.38)

	-- The pose
	local own = require(Controllers.DinoClient).Own
	local t = workspace:GetServerTimeNow()
	local show = kind
	if slot == 0 then
		bites += 1
		show = DinoMode.BiteStyle(Dinos[sp], bites)
		own.AttackStyle, own.AttackAt = show, t
	else
		own.AbilityKind, own.AbilityAt, own.AbilityDuration = POSE[kind] or kind, t, POSE_TIME[kind] or a.Duration or 0.8
		if kind == "Roar" or kind == "PackCall" then
			own.RoarAt = t
		elseif kind == "BiteShake" then
			own.AttackStyle, own.AttackAt = "Bite", t
		end
	end
	contactAt = os.clock() + (if kind == "Bite" or kind == "BiteShake" or kind == "TailSweep" then 0.17 else 0)

	-- The show
	if form and not (kind == "Flight" and flying) then
		require(Controllers.DinoFx).Play(show, form, { Own = true, Radius = a.Radius, Duration = a.Duration, Range = a.Range, Aim = aim })
	end
	DinoHud.Used(slot)

	-- The movement
	if kind == "Bite" or kind == "BiteShake" then
		-- carries your mouth right onto the target (a small step when there's nothing there)
		local gap = if target then ((target - r.Position) * FLAT).Magnitude - size * 1.05 else size * 0.3 + 2
		if gap > 0 then
			lunge(dir, math.min(gap, size * 0.8 + 6) / 0.2, 0.2)
		end
	elseif kind == "Pounce" then
		onMove({ Kind = "Leap", To = aim, Speed = a.Speed })
	elseif kind == "Charge" then
		onMove({ Kind = "Charge", Duration = a.Duration, Speed = a.Speed })
	elseif kind == "Sprint" then
		onMove({ Kind = "Sprint", Duration = a.Duration, Multiplier = a.Multiplier })
	elseif kind == "Flight" then
		onMove({ Kind = "ToggleFlight" })
	elseif kind == "DiveBomb" then
		onMove({ Kind = "Dive", To = aim })
	end

	Net.Get("DinoAbility"):FireServer(slot, aim)
end

-- The server says what an attack did in total (each hit already burst on screen: "DinoHit").
local function onHits(data)
	if type(data) ~= "table" then
		return
	end
	local DinoHud = require(Controllers.Parent.UI.DinoHud)
	if (data.Healed or 0) > 0 then
		DinoHud.Say(`+{data.Healed} HEALED`, Color3.fromRGB(110, 230, 150))
		require(Controllers.SfxController).Fx("DinoHeal", nil, 0.5, 1.3)
	elseif (data.Hits or 0) == 0 and MISS[data.Type] then
		DinoHud.Say("MISS!", Color3.fromRGB(205, 214, 240))
	end
end

local function onHit(pos: any, data: any)
	local c = character()
	if typeof(pos) ~= "Vector3" or type(data) ~= "table" or not c then
		return
	end
	task.delay(math.max(0, contactAt - os.clock()), function()
		require(Controllers.DinoFx).Hit(pos, data, c:FindFirstChild("DinoForm") :: Model?)
	end)
end

-- Side / evolve ------------------------------------------------------------------------------------------------

local sideBusy = false
function DinoModeController.ToggleSide()
	local c = character()
	if not c or not c:GetAttribute("IsDino") or sideBusy then
		return
	end
	sideBusy = true
	local want = if c:GetAttribute("DinoSide") == "Bad" then "Good" else "Bad"
	local ShopKit = require(Controllers.Parent.UI.ShopKit)
	local res = ShopKit.Invoke("DinoMode", "SetSide", want)
	if type(res) == "table" and res.Ok then
		require(Controllers.SfxController).Fx("DinoBuff", nil, 0.9, if want == "Good" then 1.25 else 0.75)
	end
	sideBusy = false
end

-- Turn back into a Ranger (key H, or the TURN HUMAN button on the dino panel).
local reverting = false
function DinoModeController.TurnHuman()
	if reverting or not species() then
		return
	end
	reverting = true
	stopFlight()
	require(Controllers.Parent.UI.ShopKit).Invoke("DinoMode", "Revert")
	task.delay(1, function()
		reverting = false
	end)
end

local function toggleEvolve()
	local sp = species()
	if sp then
		require(Controllers.Parent.UI.DinoEvolveUI).Toggle(sp)
	end
end

-- Mobile button pad reads these ---------------------------------------------------------------------------------

-- (name, seconds left, full cooldown, ability type) for slot 0 = bite, 1..3 = abilities; nil if it's empty
function DinoModeController.AbilityInfo(slot: number): (string?, number, number, string?)
	local sp = species()
	if not sp then
		return nil, 0, 1, nil
	end
	local a = if slot == 0 then { Name = "BITE", Type = "Bite" } else (DinoMode.Abilities[sp] or {})[slot]
	if not a then
		return nil, 0, 1, nil
	end
	return string.upper(a.Name), math.max(0, (cooldowns[slot] or 0) - os.clock()), cooldownOf(sp, slot), a.Type
end

DinoModeController.Use = use
DinoModeController.ToggleEvolve = toggleEvolve

function DinoModeController.IsFlying(): boolean
	return flying
end

-- Init ---------------------------------------------------------------------------------------------------------

-- High-priority bindings: while you're a dino these win over the Ranger keys (G throw, P photo,
-- gamepad Y alt-fire...) so an ability press is never swallowed.
local PRIORITY = Enum.ContextActionPriority.High.Value + 100

local function bindDino(name: string, fn: () -> (), ...)
	Actions.BindAtPriority(name, function(_, state)
		if not State.DinoMode then
			return Enum.ContextActionResult.Pass
		end
		if state == Enum.UserInputState.Begin then
			fn()
		end
		return Enum.ContextActionResult.Sink
	end, false, PRIORITY, ...)
end

function DinoModeController.Init()
	local DinoHud = require(Controllers.Parent.UI.DinoHud)
	Actions.BindAtPriority("PH_DinoBite", function(_, state)
		if not State.DinoMode then
			return Enum.ContextActionResult.Pass
		end
		if state == Enum.UserInputState.Begin then
			use(0)
		end
		return Enum.ContextActionResult.Pass
	end, false, PRIORITY, Enum.UserInputType.MouseButton1, Enum.KeyCode.ButtonR2)
	bindDino("PH_DinoA1", function() use(1) end, Enum.KeyCode.One, Enum.KeyCode.KeypadOne, Enum.KeyCode.ButtonX)
	bindDino("PH_DinoA2", function() use(2) end, Enum.KeyCode.Two, Enum.KeyCode.KeypadTwo, Enum.KeyCode.ButtonY)
	bindDino("PH_DinoA3", function() use(3) end, Enum.KeyCode.Three, Enum.KeyCode.KeypadThree, Enum.KeyCode.ButtonB)
	bindDino("PH_DinoSide", DinoModeController.ToggleSide, Enum.KeyCode.G, Enum.KeyCode.DPadLeft)
	bindDino("PH_DinoEvolve", toggleEvolve, Enum.KeyCode.P, Enum.KeyCode.DPadDown)
	bindDino("PH_DinoHuman", DinoModeController.TurnHuman, Enum.KeyCode.H)
	-- v169 zoom: wheel (or two fingers on a laptop pad), Roblox's own I / O keys, right stick click; phones
	-- pinch (CameraController) or tap ZOOM (UI/MobileControls)
	bindDino("PH_DinoZoom", CameraController.NextZoom, Enum.KeyCode.ButtonR3)
	bindDino("PH_DinoZoomIn", function() CameraController.AddZoom(1 / 1.3) end, Enum.KeyCode.I)
	bindDino("PH_DinoZoomOut", function() CameraController.AddZoom(1.3) end, Enum.KeyCode.O)
	UserInputService.InputChanged:Connect(function(input, processed)
		if State.DinoMode and not processed and input.UserInputType == Enum.UserInputType.MouseWheel and not State.TabletOpen and not State.IsMouseFree() then
			local step = require(Shared.Config.Camera).Zoom.Step
			CameraController.AddZoom(step ^ -math.clamp(input.Position.Z, -3, 3))
		end
	end)

	-- flyers: Space while already in the air takes off (no need to find the Flight ability)
	UserInputService.JumpRequest:Connect(function()
		local sp = species()
		if not sp or flying or not (Dinos[sp] and Dinos[sp].Flyer) then
			return
		end
		local hum = character() and (character() :: Model):FindFirstChildOfClass("Humanoid")
		if hum and hum:GetState() == Enum.HumanoidStateType.Freefall then
			for slot, a in DinoMode.Abilities[sp] or {} do
				if a.Type == "Flight" then
					use(slot)
					break
				end
			end
		end
	end)

	Net.Get("ItemFx").OnClientEvent:Connect(function(kind, pos, data)
		if kind == "DinoHit" then
			onHit(pos, data)
		elseif kind == "DinoHits" then
			onHits(data)
		elseif kind == "Knock" and data and typeof(data.Velocity) == "Vector3" then
			require(script.Parent.Knock).Special(data.Velocity) -- (v166: capped, and never moves a car)
		elseif kind == "RevealRangers" then
			local made = {}
			for _, p in Players:GetPlayers() do
				if p ~= player and p.Character and not p.Character:GetAttribute("IsDino") then
					local h = Instance.new("Highlight")
					h.Adornee = p.Character
					h.FillColor = Color3.fromRGB(80, 255, 220)
					h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
					h.Parent = workspace.CurrentCamera
					table.insert(made, h)
				end
			end
			task.delay(data and data.Duration or 8, function()
				for _, h in made do
					h:Destroy()
				end
			end)
		end
	end)

	RunService.RenderStepped:Connect(function(dt)
		local sp = species()
		local isDino = sp ~= nil
		if isDino ~= State.DinoMode then
			State.Set("DinoMode", isDino)
			if isDino then
				require(Controllers.DinoFx).Preload()
			else
				stopFlight()
				CameraController.SetProfile("Ranger")
				require(Controllers.Parent.UI.DinoEvolveUI).Close()
			end
		end
		if isDino then
			local size = (character() :: Model):GetAttribute("Size") or 4
			local profile = if size >= 12 then "DinoLarge" else "DinoSmall"
			if State.CameraProfile ~= profile then
				CameraController.SetProfile(profile)
			end
			-- bigger dinos pull the camera further out (and further still while flying)
			CameraController.DinoScale = (if size >= 12 then math.clamp(0.55 + size / 22, 1, 2) else math.clamp(size / 4, 1, 1.5))
				* (if flying then 1.25 else 1)
			CameraController.LevelView = flying
		else
			CameraController.DinoScale = 1
			-- (phones/tablets: the labelled dino buttons live in UI/MobileControls)
		end
		if flying then
			if not isDino or not flyMover or not flyMover.Parent then
				stopFlight()
			else
				stepFlight(dt)
			end
		end
		DinoHud.Update(sp)
		if sp or mark then
			updateMark(sp)
		end
	end)
	player.CharacterAdded:Connect(function()
		stopFlight()
		table.clear(cooldowns)
	end)
end

return DinoModeController
