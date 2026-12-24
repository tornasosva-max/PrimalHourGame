-- AimAssist: a helping hand for touch players, so kids on phones can actually hit dinos.
-- v147 was gentle; v169 (owner: "make the aim assist for mobile better") is a proper one, in four parts:
--  * Lock: the dino you're on stays "yours" (LOCK extra degrees) instead of flickering to its neighbour.
--  * Magnet: while you hold FIRE or AIM the view swings onto it and follows it, also when it runs. While you
--    only walk or drag your thumb near one, the view drifts to it a little.
--  * Slow-down: with the crosshair on a dino your thumb turns the view slower, so you don't slide past it.
--  * Bullet bend: a shot near a dino goes into it: right in within SNAP degrees, part of the way out to CONE.
--    Slow shots (arrows, rockets, candy) are aimed ahead of a running dino and a bit up for their drop.
--  Dragging firmly AWAY from the dino always wins: the lock lets go for a moment.
-- Only dinos that can be hurt (no pets, no allies, no other players' Dino Mode) and that the camera can
-- actually see. Touch only (Device.IsMobile); mouse and gamepad play is untouched.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Controllers = script.Parent
local Device = require(Controllers.Device)
local State = require(Controllers.State)

local player = Players.LocalPlayer

local AimAssist = {}

local CONE = 15 -- degrees off the dino's body where help starts
local SNAP = 7 -- degrees: inside this the shot goes straight into the dino
local BEND = 0.9 -- how much of the way a shot bends between SNAP and CONE (at SNAP; fades to 0 at CONE)
local LOCK = 7 -- the locked dino counts as this many degrees closer, and keeps the lock this far past CONE
local FIRE_RATE, FIRE_MAX = 7, 95 -- magnet while firing / aiming: how fast (1/s) and at most degrees per second
local DRIFT_RATE, DRIFT_MAX, DRIFT_CONE = 1.8, 16, 8 -- the soft one while you walk or turn
local SLOW_CONE, SLOW = 4, 0.55 -- the slow-down
local LET_GO_SPEED, LET_GO_TIME = 55, 0.45 -- dragging away faster than this (degrees/s) lets go, for this long
local SHRINK = 0.55 -- aim at the inner part of the body box (its corners are air)

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true

local locked: Model? = nil
local lookedAt = -1 -- when we last searched
local letGoUntil = 0

function AimAssist.Enabled(): boolean
	return Device.IsMobile()
end

local function hurtable(m: Instance): boolean
	return m:IsA("Model")
		and m.Parent ~= nil
		and m.PrimaryPart ~= nil
		and not m:GetAttribute("PlayerDino")
		and not m:GetAttribute("Ally")
		and not m:GetAttribute("Pet")
		and not m:GetAttribute("Dead")
		and (m:GetAttribute("Health") or 1) > 0
end

-- the point on the dino's (shrunk) body box nearest to the crosshair ray. `core`: only the trunk, without the
-- long tail and neck (the magnet pulls the view there)
local function nearestPoint(m: Model, origin: Vector3, look: Vector3, core: boolean?): Vector3
	local cf, size
	if core then
		local root = m.PrimaryPart :: BasePart
		cf, size = root.CFrame, root.Size
	else
		cf, size = m:GetBoundingBox()
	end
	local along = math.max(0, (cf.Position - origin):Dot(look))
	local onRay = origin + look * along
	local p = cf:PointToObjectSpace(onRay)
	local h = size * (SHRINK / 2)
	p = Vector3.new(math.clamp(p.X, -h.X, h.X), math.clamp(p.Y, -h.Y, h.Y), math.clamp(p.Z, -h.Z, h.Z))
	return cf:PointToWorldSpace(p)
end

-- "hit" = the ray goes into the dino, "clear" = nothing in the way but it slips past the body, nil = blocked
local function sight(m: Model, origin: Vector3, point: Vector3): string?
	local to = point - origin
	local result = workspace:Raycast(origin, to * 1.15, params)
	if not result then
		return "clear"
	elseif result.Instance:IsDescendantOf(m) then
		return "hit"
	end
	return if result.Distance > to.Magnitude - 2 then "clear" else nil
end

-- where to aim on this dino so the shot really lands in it (nil: it's behind something)
local function aimAt(m: Model, origin: Vector3, look: Vector3): Vector3?
	local ignore = { workspace.CurrentCamera }
	if player.Character then
		table.insert(ignore, player.Character)
	end
	params.FilterDescendantsInstances = ignore
	local point = nearestPoint(m, origin, look)
	local seen = sight(m, origin, point)
	if seen == "hit" then
		return point
	end
	local mid = (m.PrimaryPart :: BasePart).Position
	if sight(m, origin, mid) then
		return mid -- (past its leg or under its belly: the middle of the body is a sure hit)
	end
	return if seen then point else nil
end

local function angleTo(origin: Vector3, look: Vector3, point: Vector3): number
	return math.deg(math.acos(math.clamp(look:Dot((point - origin).Unit), -1, 1)))
end

-- Best dino near the crosshair: (point to aim at, degrees off, the dino) or nil. `cone`: how wide to look.
function AimAssist.Find(range: number, cone: number?): (Vector3?, number?, Model?)
	local wide = cone or CONE
	local cam = workspace.CurrentCamera
	local origin = cam.CFrame.Position
	local look = cam.CFrame.LookVector
	local bestPoint, bestAngle, bestScore, best = nil, nil, math.huge, nil
	local cosCone = math.cos(math.rad(wide + LOCK + 14)) -- quick pre-check on the body's middle (big dinos are wide)
	for _, m in CollectionService:GetTagged("Dino") do
		if not hurtable(m) then
			continue
		end
		local to = m.PrimaryPart.Position - origin
		local dist = to.Magnitude
		-- (the camera hangs a few studs behind you, and a big dino's middle is deep inside it)
		if dist < 2 or dist > range + 14 + (m:GetAttribute("Size") or 4) * 0.4 or look:Dot(to / dist) < cosCone then
			continue
		end
		local mine = m == locked
		local rough = angleTo(origin, look, nearestPoint(m, origin, look))
		local score = rough + dist * 0.02 - (if mine then LOCK else 0) -- nearer dinos win a tie
		if rough > wide + (if mine then LOCK else 0) or score >= bestScore then
			continue
		end
		local point = aimAt(m, origin, look)
		if point then
			bestPoint, bestAngle, bestScore, best = point, rough, score, m
		end
	end
	return bestPoint, bestAngle, best
end

-- A slow shot: aim where the dino WILL be, and up for the drop.
local function lead(point: Vector3, m: Model, from: Vector3, speed: number?, gravity: number?): Vector3
	if not speed or speed <= 0 then
		return point
	end
	local root = m.PrimaryPart :: BasePart
	local v = root.AssemblyLinearVelocity
	local ahead = point
	for _ = 1, 2 do
		local t = math.min((ahead - from).Magnitude / speed, 1.6)
		ahead = point + Vector3.new(v.X, v.Y * 0.5, v.Z) * t + Vector3.new(0, 0.5 * (gravity or 0) * t * t, 0)
	end
	return ahead
end

-- Where a shot fired now should go, given where the reticle points (`target`). `from`, `speed` and `gravity`
-- only for shots that fly slowly.
function AimAssist.ShotTarget(target: Vector3, range: number, from: Vector3?, speed: number?, gravity: number?): Vector3
	if not AimAssist.Enabled() then
		return target
	end
	local point, angle, m = AimAssist.Find(range)
	if not point or not angle or not m then
		return target
	end
	if from then
		point = lead(point, m, from, speed, gravity)
	end
	if angle <= SNAP then
		return point
	end
	-- bend part of the way: from BEND at SNAP down to nothing at CONE
	local k = BEND * math.clamp(1 - (angle - SNAP) / (CONE - SNAP), 0, 1)
	local origin = workspace.CurrentCamera.CFrame.Position
	local want = (point - origin).Unit
	local have = (target - origin).Unit
	local dir = have:Lerp(want, k).Unit
	return origin + dir * (point - origin).Magnitude
end

-- A swing of a sword or hammer: the closest dino in front of you, even well beside the crosshair.
function AimAssist.SwingTarget(target: Vector3, from: Vector3, reach: number): Vector3
	if not AimAssist.Enabled() then
		return target
	end
	local look = workspace.CurrentCamera.CFrame.LookVector * Vector3.new(1, 0, 1)
	local best, bestScore = nil, math.huge
	for _, m in CollectionService:GetTagged("Dino") do
		if hurtable(m) then
			local at = (m.PrimaryPart :: BasePart).Position
			local to = (at - from) * Vector3.new(1, 0, 1)
			local gap = to.Magnitude - (m:GetAttribute("Size") or 4) * 0.5
			local dot = if to.Magnitude > 1 and look.Magnitude > 0.01 then to.Unit:Dot(look.Unit) else 1
			if gap < reach + 4 and dot > 0.35 and gap - dot * 6 < bestScore then
				best, bestScore = at, gap - dot * 6
				-- v176: looking at its head? Then the swing goes for the head
				local skull = m:FindFirstChild("Skull", true)
				if skull and skull:IsA("BasePart") then
					local cam = workspace.CurrentCamera.CFrame
					if (skull.Position - cam.Position).Unit:Dot(cam.LookVector) > (at - cam.Position).Unit:Dot(cam.LookVector) then
						best = skull.Position
					end
				end
			end
		end
	end
	return best or target
end

local function yawOf(v: Vector3): number
	return math.atan2(-v.X, -v.Z)
end

-- Every frame while you hold a gun: how far (yaw, pitch in radians) to turn the view, or nil, and how much
-- slower your own thumb turns it (1 = normal). `hold` = FIRE or AIM is down; inYaw / inPitch = what the
-- player turned by hand this frame.
function AimAssist.Step(dt: number, range: number, hold: boolean, inYaw: number, inPitch: number): (number?, number?, number)
	if not AimAssist.Enabled() then
		return nil, nil, 1
	end
	local now = os.clock()
	local cam = workspace.CurrentCamera
	local origin, have = cam.CFrame.Position, cam.CFrame.LookVector
	-- (search 12 times a second, follow the locked one every frame)
	if now - lookedAt > 0.08 or (locked and not hurtable(locked)) then
		lookedAt = now
		local _, _, m = AimAssist.Find(range)
		locked = m
	end
	local m = locked
	if not m or now < letGoUntil then
		return nil, nil, 1
	end
	local point = nearestPoint(m, origin, have, true)
	local angle = angleTo(origin, have, point)
	local slow = if angle < SLOW_CONE then SLOW else 1
	if angle < 0.35 then
		return nil, nil, slow
	end
	local want = (point - origin).Unit
	local dYaw = (yawOf(want) - yawOf(have) + math.pi) % (math.pi * 2) - math.pi
	local dPitch = math.asin(math.clamp(want.Y, -1, 1)) - math.asin(math.clamp(have.Y, -1, 1))
	local len = math.sqrt(dYaw * dYaw + dPitch * dPitch)
	if len < 1e-4 then
		return nil, nil, slow
	end
	-- your thumb: a firm drag away from the dino lets go of it
	local inLen = math.sqrt(inYaw * inYaw + inPitch * inPitch)
	local turning = inLen > 1e-5
	if turning and math.deg(inLen) / math.max(dt, 1e-3) > LET_GO_SPEED and (inYaw * dYaw + inPitch * dPitch) / (inLen * len) < -0.3 then
		letGoUntil = now + LET_GO_TIME
		locked = nil
		return nil, nil, 1
	end
	local rate, most = FIRE_RATE, FIRE_MAX
	if not hold then
		local c = player.Character
		local hum = c and c:FindFirstChildOfClass("Humanoid")
		local walking = hum ~= nil and hum.MoveDirection.Magnitude > 0.1
		if angle > DRIFT_CONE or not (turning or walking) then
			return nil, nil, slow -- (you stand still and don't touch anything: the view never moves by itself)
		end
		rate, most = DRIFT_RATE, DRIFT_MAX
	end
	local step = math.min(len * (1 - math.exp(-rate * dt)), math.rad(most) * dt)
	return dYaw / len * step, dPitch / len * step, slow
end

-- (the gun is away: forget the dino)
function AimAssist.Reset()
	locked = nil
end

-- The dino the assist holds on to right now (the gunner seat and the HUD may ask).
function AimAssist.Locked(): Model?
	return if AimAssist.Enabled() and os.clock() >= letGoUntil and not State.TabletOpen then locked else nil
end

return AimAssist
