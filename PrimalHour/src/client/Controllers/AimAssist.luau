-- AimAssist (v147): a gentle helping hand for touch players, so younger kids can actually hit dinos.
--  * Bullet bend: a shot fired near a dino bends toward it. Inside SNAP degrees of the dino's body it
--    goes right in; out to CONE it bends part of the way, so a miss by a mile still misses.
--  * Glide: while FIRE is held the view drifts toward that dino at a capped speed, so the crosshair
--    settles on it but the player still has to point roughly the right way and can always turn off it.
-- Only dinos that can be hurt (no pets, no allies, no other players' Dino Mode) and that the camera can
-- actually see. Mobile only (Device.IsMobile); mouse and gamepad play is untouched.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Controllers = script.Parent
local Device = require(Controllers.Device)

local player = Players.LocalPlayer

local AimAssist = {}

local CONE = 8 -- degrees off the dino's body where help starts
local SNAP = 3 -- degrees: inside this the shot goes straight at the dino
local BEND = 0.6 -- how much of the way a shot bends between SNAP and CONE (at SNAP; fades to 0 at CONE)
local GLIDE = 2.2 -- view glide rate (1/s) toward the dino while firing
local GLIDE_MAX = 22 -- degrees per second, at most
local SHRINK = 0.7 -- aim at the inner 70% of the body box (not its very edge)

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true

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
		and (m:GetAttribute("Health") or 1) > 0
end

-- the point on the dino's (shrunk) body box nearest to the crosshair ray
local function nearestPoint(m: Model, origin: Vector3, look: Vector3): Vector3
	local cf, size = m:GetBoundingBox()
	local along = math.max(0, (cf.Position - origin):Dot(look))
	local onRay = origin + look * along
	local p = cf:PointToObjectSpace(onRay)
	local h = size * (SHRINK / 2)
	p = Vector3.new(math.clamp(p.X, -h.X, h.X), math.clamp(p.Y, -h.Y, h.Y), math.clamp(p.Z, -h.Z, h.Z))
	return cf:PointToWorldSpace(p)
end

local function visible(m: Model, origin: Vector3, point: Vector3): boolean
	local ignore = { workspace.CurrentCamera }
	if player.Character then
		table.insert(ignore, player.Character)
	end
	params.FilterDescendantsInstances = ignore
	local to = point - origin
	local hit = workspace:Raycast(origin, to, params)
	return hit == nil or hit.Instance:IsDescendantOf(m) or hit.Distance > to.Magnitude - 2
end

-- Best dino near the crosshair: returns (point to aim at, degrees off) or nil.
function AimAssist.Find(range: number): (Vector3?, number?)
	local cam = workspace.CurrentCamera
	local origin = cam.CFrame.Position
	local look = cam.CFrame.LookVector
	local bestPoint, bestAngle, bestScore = nil, nil, math.huge
	local cosCone = math.cos(math.rad(CONE + 12)) -- quick pre-check on the body's middle (big dinos are wide)
	for _, m in CollectionService:GetTagged("Dino") do
		if not hurtable(m) then
			continue
		end
		local to = m.PrimaryPart.Position - origin
		local dist = to.Magnitude
		if dist < 2 or dist > range + 10 or look:Dot(to / dist) < cosCone then
			continue
		end
		local point = nearestPoint(m, origin, look)
		local dir = point - origin
		local d = dir.Magnitude
		if d < 1 then
			continue
		end
		local angle = math.deg(math.acos(math.clamp(look:Dot(dir / d), -1, 1)))
		if angle > CONE then
			continue
		end
		local score = angle + d * 0.02 -- nearer dinos win a tie
		if score < bestScore and visible(m, origin, point) then
			bestPoint, bestAngle, bestScore = point, angle, score
		end
	end
	return bestPoint, bestAngle
end

-- Where a shot fired now should go, given where the reticle points (`target`).
function AimAssist.ShotTarget(target: Vector3, range: number): Vector3
	if not AimAssist.Enabled() then
		return target
	end
	local point, angle = AimAssist.Find(range)
	if not point or not angle then
		return target
	end
	if angle <= SNAP then
		return point
	end
	-- bend part of the way: from BEND at SNAP down to nothing at CONE
	local k = BEND * (1 - (angle - SNAP) / (CONE - SNAP))
	local origin = workspace.CurrentCamera.CFrame.Position
	local want = (point - origin).Unit
	local have = (target - origin).Unit
	local dir = have:Lerp(want, k).Unit
	return origin + dir * (point - origin).Magnitude
end

-- While firing: returns the (yaw, pitch) radians to turn the view this frame, or nil.
function AimAssist.Glide(dt: number, range: number): (number?, number?)
	if not AimAssist.Enabled() then
		return nil, nil
	end
	local point, angle = AimAssist.Find(range)
	if not point or not angle or angle < 0.4 then
		return nil, nil
	end
	local cam = workspace.CurrentCamera
	local have = cam.CFrame.LookVector
	local want = (point - cam.CFrame.Position).Unit
	local function yawOf(v: Vector3): number
		return math.atan2(-v.X, -v.Z)
	end
	local dYaw = (yawOf(want) - yawOf(have) + math.pi) % (math.pi * 2) - math.pi
	local dPitch = math.asin(math.clamp(want.Y, -1, 1)) - math.asin(math.clamp(have.Y, -1, 1))
	local k = 1 - math.exp(-GLIDE * dt)
	local cap = math.rad(GLIDE_MAX) * dt
	local len = math.sqrt(dYaw * dYaw + dPitch * dPitch)
	local step = math.min(len * k, cap)
	if len < 1e-4 then
		return nil, nil
	end
	return dYaw / len * step, dPitch / len * step
end

return AimAssist
