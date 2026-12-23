-- VehicleDrive (v166): how a vehicle moves, one frame at a time (called by VehicleController on the
-- driver's own device, which owns the physics).
-- Why it replaced the old spring suspension: that one pushed the car with a force x frame time, with no
-- limit, off ANYTHING its rays touched (plants, props, hitboxes). A plant under a wheel or one slow frame on
-- a phone was enough to fling it. Here nothing can build up:
--  * the rays only see what the car really stands on (solid things in its collision group, and water)
--  * a steady lift holds the car's weight, and every frame the speed is EASED toward where it should be
--    (never past it, whatever the frame rate)
--  * the front looks ahead, so 1-stud ground steps are driven up before the body can hit them
--  * hard limits on speed up, sideways and spinning

local VehicleDrive = {}

local STEP_UP = 2.6 -- the tallest ledge the wheels climb; anything higher is a wall
local STEP_BANK = 4.2 -- ...and out of the water (river banks)
local wasWet: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local CONTACT = 0.8 -- a wheel this far off the ground still counts as touching it (hugs small dips)
local LIFT = "PH_Lift"

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = false
params.RespectCanCollide = true
params.CollisionGroup = "Vehicles"

local function flatUnit(v: Vector3): Vector3
	local f = v * Vector3.new(1, 0, 1)
	return if f.Magnitude > 0.05 then f.Unit else Vector3.new(0, 0, -1)
end

-- moves a toward b, the same amount per second at any frame rate
local function ease(a: number, b: number, rate: number, dt: number): number
	return a + (b - a) * (1 - math.exp(-rate * dt))
end

local function setLift(chassis: BasePart, amount: number)
	local lift = chassis:FindFirstChild(LIFT) :: VectorForce?
	if not lift then
		if amount == 0 then
			return
		end
		local att = Instance.new("Attachment")
		att.Name = "PH_LiftAt"
		att.Parent = chassis
		local f = Instance.new("VectorForce")
		f.Name = LIFT
		f.Attachment0 = att
		f.ApplyAtCenterOfMass = true
		f.RelativeTo = Enum.ActuatorRelativeTo.World
		f.Parent = chassis
		lift = f
	end
	(lift :: VectorForce).Force = Vector3.new(0, chassis.AssemblyMass * workspace.Gravity * amount, 0)
end

-- You got out: put the car's own weight back on.
function VehicleDrive.Release(model: Model)
	local chassis = model.PrimaryPart
	if chassis then
		for _, name in { LIFT, "PH_LiftAt" } do
			local x = chassis:FindFirstChild(name)
			if x then
				x:Destroy()
			end
		end
	end
	local skid = model:FindFirstChild("Skid") :: BasePart?
	if skid then
		skid.CanCollide = true
	end
	model:SetAttribute("SlickLocal", nil)
end

-- ignore = the car itself and every player's character
function VehicleDrive.Step(model: Model, def: any, throttle: number, steer: number, dt: number, ignore: { Instance })
	local chassis = model.PrimaryPart :: BasePart?
	if not chassis then
		return
	end
	if model:GetAttribute("Wrecked") then
		setLift(chassis, 0)
		return
	end
	dt = math.clamp(dt, 1 / 240, 1 / 10)
	params.FilterDescendantsInstances = ignore

	-- the skid plate only holds up a parked car, and the body must slide off things, never bounce or grab
	if not model:GetAttribute("SlickLocal") then
		model:SetAttribute("SlickLocal", true)
		local skid = model:FindFirstChild("Skid") :: BasePart?
		if skid then
			skid.CanCollide = false
		end
		local hull = model:FindFirstChild("Hull") :: BasePart?
		if hull then
			hull.CustomPhysicalProperties = PhysicalProperties.new(hull.CurrentPhysicalProperties.Density, 0, 0, 100, 100)
		end
	end

	local cf = chassis.CFrame
	local size = def.Size
	local rest = model:GetAttribute("GroundOffset") or (def.Ride + size.Y / 2)
	local fwd, right = flatUnit(cf.LookVector), flatUnit(cf.RightVector)
	local vel = chassis.AssemblyLinearVelocity
	local speed = vel:Dot(fwd)
	local side = vel:Dot(right)
	local speedAbs = math.abs(speed)

	-- the ground under each wheel (and a little ahead of the leading pair)
	local hx, hz = size.X / 2 - 0.5, size.Z / 2 - 1
	local stepUp = def.Climb or (if wasWet[model] then STEP_BANK else STEP_UP)
	-- which way we want to go. Standing still against a ledge with the pedal down counts too, or the car
	-- would never look up at the thing that stopped it
	local going = if speedAbs > 6 then math.sign(speed) elseif math.abs(throttle) > 0.05 then math.sign(throttle) else 0
	local ahead = fwd * going * math.clamp(speedAbs * 0.12, 2.5, 8)
	local grounded, wet = 0, 0
	local comp, lead = 0, 0
	local plants = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Vegetation")
	local heights: { number? } = { nil, nil, nil, nil } -- front right, front left, rear right, rear left
	local function groundAt(p: Vector3): (number?, boolean, Instance?)
		local over = math.max(1.5, stepUp - rest + 1)
		local hit = workspace:Raycast(p + Vector3.new(0, over, 0), Vector3.new(0, -(rest + over + 3.5), 0), params)
		if hit then
			return hit.Position.Y, hit.Material == Enum.Material.Water, hit.Instance
		end
		return nil, false, nil
	end
	for i = 1, 4 do
		local front = i <= 2
		local p = cf:PointToWorldSpace(Vector3.new(if i % 2 == 1 then hx else -hx, 0, if front then -hz else hz))
		local y, water = groundAt(p)
		if going ~= 0 and front == (going > 0) then
			local y2, _, what = groundAt(p + ahead)
			-- (crates, rocks and trees are things to steer round, not to climb)
			if y and y2 and y2 > y and y2 - y <= stepUp and not (plants and what and what:IsDescendantOf(plants)) then
				y = y2
				-- a ledge under just one front corner still has to be cleared by the whole body
				lead = math.max(lead, rest + y2 - p.Y - 0.4)
			end
		end
		if y then
			local gap = p.Y - rest - y
			heights[i] = y
			if gap < CONTACT then
				grounded += 1
				comp += math.clamp(-gap, -CONTACT, stepUp)
				if water then
					wet += 1
				end
			end
		end
	end
	local onWater = wet >= 2
	wasWet[model] = wet > 0 or nil

	-- which way up: level with the ground under the wheels
	local h1, h2, h3, h4 = heights[1], heights[2], heights[3], heights[4]
	local pitch, roll = 0, 0
	if grounded > 0 and h1 and h2 and h3 and h4 then
		pitch = math.clamp(math.atan2((h1 + h2 - h3 - h4) / 2, hz * 2), -0.6, 0.6)
		roll = math.clamp(math.atan2((h1 + h3 - h2 - h4) / 2, hx * 2), -0.45, 0.45)
	end
	local want = (Vector3.yAxis - fwd * math.tan(pitch) - right * math.tan(roll)).Unit
	local up = cf.UpVector
	local axis = up:Cross(want)
	local angle = math.atan2(axis.Magnitude, up:Dot(want))
	local tiltTo = Vector3.zero
	if axis.Magnitude > 1e-4 then
		tiltTo = axis.Unit * math.min(angle * (if grounded > 0 then 9 else 4), 3.5)
	elseif up:Dot(want) < 0 then
		tiltTo = cf.LookVector * 3 -- exactly upside down: roll over
	end
	local ang = chassis.AssemblyAngularVelocity
	local tilt = Vector3.new(ang.X, 0, ang.Z)
	tilt = tilt:Lerp(Vector3.new(tiltTo.X, 0, tiltTo.Z), 1 - math.exp(-10 * dt))

	if grounded == 0 then
		-- in the air: fall, stay upright, and never shoot up
		setLift(chassis, 0)
		chassis.AssemblyAngularVelocity = tilt + Vector3.new(0, ease(ang.Y, 0, 1.5, dt), 0)
		local top = def.MaxSpeed * 1.15
		local flat = Vector3.new(vel.X, 0, vel.Z)
		if vel.Y > 18 or flat.Magnitude > top then
			flat = if flat.Magnitude > top then flat.Unit * top else flat
			chassis.AssemblyLinearVelocity = Vector3.new(flat.X, math.min(vel.Y, 18), flat.Z)
		end
		return
	end
	setLift(chassis, 1)

	-- up and down: follow the slope and ease to ride height
	local grip = grounded / 4
	local climb = speed * math.tan(pitch)
	local riseTo = math.clamp(climb + math.max(comp / grounded, lead) * 10, -40, math.max(12, math.min(climb, 24) + 10))
	local vy = ease(math.clamp(vel.Y, -90, 26), riseTo, 16, dt)

	-- forward
	local maxSpeed = def.MaxSpeed
	if def.Terrain == "Water" and not onWater then
		maxSpeed *= def.LandSpeedMultiplier or 0.5
	elseif def.Terrain == "Land" and onWater then
		maxSpeed *= 0.35
	end
	local accel = def.Accel
	if math.abs(throttle) > 0.05 then
		if speed * throttle < -1 then
			-- the other way: brake hard first
			speed -= math.sign(speed) * math.min(speedAbs, accel * 2.4 * dt * grip)
		else
			local top = if throttle < 0 then maxSpeed * 0.4 else maxSpeed
			if speedAbs < top then
				local k = math.max(0.12, 1 - (speedAbs / top) ^ 2) * (if speedAbs < 8 then 1.7 else 1)
				speed += throttle * accel * k * dt * grip
			else
				speed = ease(speed, math.sign(speed) * top, 1.2, dt) -- (from water onto land: slow down gently)
			end
		end
	else
		speed -= math.sign(speed) * math.min(speedAbs, (5 + speedAbs * 0.35) * dt)
	end
	speed = math.clamp(speed, -def.MaxSpeed * 1.15, def.MaxSpeed * 1.15)
	-- tyres bite sideways, with a little slide at high speed (boats drift)
	local bite = if def.Terrain == "Water" then 5 elseif speedAbs > maxSpeed * 0.7 then 9 else 14
	side = ease(math.clamp(side, -40, 40), 0, bite * grip, dt)
	chassis.AssemblyLinearVelocity = fwd * speed + right * side + Vector3.new(0, vy, 0)

	-- steering (works better at speed, reverses when backing up)
	local turn = math.clamp(speedAbs / 12, 0, 1) * math.sign(speed + 0.01)
	local yaw = ease(math.clamp(ang.Y, -def.Turn * 1.5, def.Turn * 1.5), -steer * def.Turn * turn, 8, dt)
	chassis.AssemblyAngularVelocity = tilt + Vector3.new(0, yaw, 0)
end

return VehicleDrive
