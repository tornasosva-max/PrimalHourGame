-- PlayerPoseController: full-body procedural animations for Rangers, drawn on every client.
--   * Mining amber (character Action = "Mining"): two-handed overhead pickaxe swings, amber chips fly
--   * Digging fossils (Action = "Digging"): shovel plunge -> lever -> toss over the shoulder, dirt puffs
--   * Riding the Mud Runner (dirt bike): tucked racing crouch, leans into turns, idle hand on knee
--   * Driving other vehicles: hands on the wheel, steering with the turn
--   * Wingsuit gliding: arms and legs spread
-- Poses overwrite joint Transforms after the Animator runs (PreSimulation) and blend in/out.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local PlayerPoseController = {}

type Pose = { [string]: CFrame }
type Rig = {
	Joints: { [string]: any },
	Weight: number,
	Mode: string?,
	Clock: number,
	Tool: Model?,
	ToolKind: string?,
	LastBeat: number,
	Crawl: number?,
	ActionKey: string?,
	ActionT: number?,
}

local rigs: { [Model]: Rig } = {}

local JOINTS = {
	Root = { "LowerTorso", "Root" },
	Waist = { "UpperTorso", "Waist" },
	Neck = { "Head", "Neck" },
	RS = { "RightUpperArm", "RightShoulder" },
	LS = { "LeftUpperArm", "LeftShoulder" },
	RE = { "RightLowerArm", "RightElbow" },
	LE = { "LeftLowerArm", "LeftElbow" },
	RW = { "RightHand", "RightWrist" },
	LW = { "LeftHand", "LeftWrist" },
	RH = { "RightUpperLeg", "RightHip" },
	LH = { "LeftUpperLeg", "LeftHip" },
	RK = { "RightLowerLeg", "RightKnee" },
	LK = { "LeftLowerLeg", "LeftKnee" },
}

local function A(x: number?, y: number?, z: number?): CFrame
	return CFrame.Angles(x or 0, y or 0, z or 0)
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Blend between keyed poses: frames = { {time, pose}, ... } over a looping cycle.
local function sample(frames: { { any } }, t: number): Pose
	for i = 2, #frames do
		local t0, p0 = frames[i - 1][1], frames[i - 1][2]
		local t1, p1 = frames[i][1], frames[i][2]
		if t <= t1 then
			local k = smooth((t - t0) / (t1 - t0))
			local out = {}
			for name, cf in p0 do
				out[name] = cf:Lerp(p1[name] or CFrame.identity, k)
			end
			for name, cf in p1 do
				if not out[name] then
					out[name] = CFrame.identity:Lerp(cf, k)
				end
			end
			return out
		end
	end
	return frames[#frames][2]
end

-- Keyframes -----------------------------------------------------------------------------------------

local MINE_RAISED: Pose = {
	Root = CFrame.new(0, -0.1, 0),
	Waist = A(0.3, 0.15),
	Neck = A(-0.05),
	RS = A(2.85, 0, -0.12), LS = A(2.7, 0, 0.22),
	RE = A(0.35), LE = A(0.5),
	RH = A(0.15), LH = A(-0.1), RK = A(-0.2), LK = A(-0.15),
}
local MINE_STRIKE: Pose = {
	Root = CFrame.new(0, -0.45, 0),
	Waist = A(-0.55, 0.05),
	Neck = A(0.25),
	RS = A(0.85, 0, -0.15), LS = A(0.8, 0, 0.3),
	RE = A(0.25), LE = A(0.45),
	RH = A(0.55), LH = A(0.2), RK = A(-0.75), LK = A(-0.5),
}
local MINE_CYCLE = 0.95
local MINE_IMPACT = 0.58
local MINE_FRAMES = {
	{ 0, MINE_STRIKE },
	{ 0.42, MINE_RAISED }, -- slow wind-up
	{ 0.5, MINE_RAISED },
	{ MINE_IMPACT, MINE_STRIKE }, -- fast strike
	{ MINE_CYCLE, MINE_STRIKE },
}

local DIG_READY: Pose = {
	Root = CFrame.new(0, -0.15, 0),
	Waist = A(-0.2), Neck = A(0.1),
	RS = A(0.95, 0, -0.05), LS = A(0.6, 0, 0.3),
	RE = A(0.55), LE = A(0.35),
	RH = A(0.2), LH = A(-0.25), RK = A(-0.25), LK = A(-0.1),
}
local DIG_PLUNGE: Pose = {
	Root = CFrame.new(0, -0.55, 0),
	Waist = A(-0.6), Neck = A(0.35),
	RS = A(0.55, 0, -0.05), LS = A(0.35, 0, 0.3),
	RE = A(0.3), LE = A(0.2),
	RH = A(0.7), LH = A(0.15), RK = A(-0.95), LK = A(-0.45),
}
local DIG_LIFT: Pose = {
	Root = CFrame.new(0, -0.25, 0),
	Waist = A(-0.15, 0.1), Neck = A(0.05),
	RS = A(1.35, 0, -0.05), LS = A(1.05, 0, 0.3),
	RE = A(0.75), LE = A(0.4),
	RH = A(0.3), LH = A(-0.1), RK = A(-0.4), LK = A(-0.15),
}
local DIG_TOSS: Pose = {
	Root = CFrame.new(0, -0.1, 0) * A(0, 0.25, 0),
	Waist = A(0.05, 0.65, 0), Neck = A(0, -0.35, 0),
	RS = A(1.75, 0, 0.15), LS = A(1.3, 0, 0.35),
	RE = A(0.95), LE = A(0.6),
	RH = A(0.1), LH = A(-0.05), RK = A(-0.2), LK = A(-0.1),
}
local DIG_CYCLE = 1.35
local DIG_PLUNGE_T = 0.32
local DIG_TOSS_T = 0.98
local DIG_FRAMES = {
	{ 0, DIG_READY },
	{ DIG_PLUNGE_T, DIG_PLUNGE },
	{ 0.45, DIG_PLUNGE },
	{ 0.75, DIG_LIFT },
	{ DIG_TOSS_T, DIG_TOSS },
	{ DIG_CYCLE, DIG_READY },
}

-- Throw / heal / place (v92): timed, not looping. t = seconds since the server set ActionAt.
-- The server releases the grenade at THROW_RELEASE (ItemService), so keep them in step.
local THROW_RELEASE = 0.38
local THROW_FRAMES = {
	-- grenade at the chest in both hands
	{ 0, { Waist = A(0, -0.1), Neck = A(0.2), RS = A(0.75, 0, -0.15), RE = A(1.0), LS = A(0.8, 0, 0.35), LE = A(1.0) } },
	-- left hand yanks the pin out
	{ 0.13, { Waist = A(0, -0.15), Neck = A(0.15), RS = A(0.8, 0, -0.1), RE = A(1.0), LS = A(0.6, 0, 0.85), LE = A(0.25) } },
	-- wind-up: twist back, arm cocked behind the head, left arm points at the target
	{ 0.3, {
		Root = CFrame.new(0, -0.12, 0), Waist = A(0.2, -0.6), Neck = A(-0.1, 0.45),
		RS = A(2.75, 0, -0.5), RE = A(1.55), RW = A(-0.3), LS = A(1.5, 0, 0.3), LE = A(0.1),
		RH = A(-0.25), RK = A(-0.1), LH = A(0.4), LK = A(-0.35),
	} },
	-- release: whip through, arm extended forward and up
	{ THROW_RELEASE, {
		Root = CFrame.new(0, -0.2, 0), Waist = A(-0.25, 0.3), Neck = A(0.05, -0.2),
		RS = A(2.0, 0, -0.1), RE = A(0.15), RW = A(0.4), LS = A(0.6, 0, 0.45), LE = A(0.4),
		RH = A(-0.1), RK = A(-0.15), LH = A(0.5), LK = A(-0.45),
	} },
	-- follow-through
	{ 0.56, {
		Root = CFrame.new(0, -0.25, 0), Waist = A(-0.5, 0.5), Neck = A(0.2, -0.35),
		RS = A(0.6, 0, 0.4), RE = A(0.35), LS = A(0.3, 0, 0.3), LE = A(0.55),
		RH = A(0.15), RK = A(-0.35), LH = A(0.45), LK = A(-0.5),
	} },
	{ 0.85, {} },
}

local SYRINGE_FRAMES = {
	{ 0, { Neck = A(0.15), RS = A(1.55, 0, -0.25), RE = A(1.7), RW = A(0.3), LS = A(0.25, 0, 0.2) } },
	-- flick the needle
	{ 0.28, { Neck = A(0.2), RS = A(1.65, 0, -0.2), RE = A(1.85), RW = A(-0.3), LS = A(0.25, 0, 0.2) } },
	-- jab into the thigh
	{ 0.45, {
		Root = CFrame.new(0, -0.18, 0), Waist = A(-0.4, 0.25), Neck = A(0.5, 0.1),
		RS = A(0.35, 0, 0.3), RE = A(0.45), RW = A(0.2), LS = A(0.4, 0, 0.35), LE = A(0.6),
		RH = A(0.35), RK = A(-0.4), LH = A(-0.1),
	} },
	-- press the plunger
	{ 0.8, {
		Root = CFrame.new(0, -0.2, 0), Waist = A(-0.42, 0.25), Neck = A(0.5, 0.1),
		RS = A(0.38, 0, 0.32), RE = A(0.5), RW = A(0.5), LS = A(0.4, 0, 0.35), LE = A(0.6),
		RH = A(0.35), RK = A(-0.4), LH = A(-0.1),
	} },
	{ 1.05, {} },
}

local PLACE_CROUCH: Pose = {
	Root = CFrame.new(0, -0.95, 0), Waist = A(-0.6), Neck = A(0.35),
	RS = A(1.05, 0, -0.1), RE = A(0.55), LS = A(1.05, 0, 0.1), LE = A(0.55),
	RH = A(1.15), RK = A(-1.65), LH = A(0.35), LK = A(-0.95),
}
local PLACE_FRAMES = {
	{ 0, {} },
	{ 0.3, PLACE_CROUCH },
	{ 0.55, { Root = CFrame.new(0, -1, 0), Waist = A(-0.7), Neck = A(0.4), RS = A(0.75, 0, -0.1), RE = A(0.3), LS = A(0.75, 0, 0.1), LE = A(0.3), RH = A(1.2), RK = A(-1.7), LH = A(0.4), LK = A(-1.0) } },
	{ 0.85, {} },
}

-- Bandage: left forearm up across the chest, right hand winds the roll around it, then a tug.
local function bandagePose(t: number, total: number): Pose
	local c = t * 9
	local tug = smooth((t - (total - 0.35)) / 0.2)
	local wrap: Pose = {
		Root = CFrame.new(0, -0.1, 0), Waist = A(-0.15), Neck = A(0.45),
		LS = A(1.25, 0, 0.55), LE = A(1.35),
		RS = A(1.05 + math.sin(c) * 0.22, 0, -0.35 + math.cos(c) * 0.18), RE = A(1.2 + math.cos(c) * 0.2),
		RW = A(math.sin(c) * 0.3),
		RH = A(0.1), RK = A(-0.15), LH = A(0.1), LK = A(-0.15),
	}
	if tug > 0 then
		wrap.RS = wrap.RS:Lerp(A(0.8, 0, -0.75), tug)
		wrap.RE = wrap.RE:Lerp(A(0.55), tug)
	end
	return wrap
end

-- Props ---------------------------------------------------------------------------------------------

local WOOD = Color3.fromRGB(120, 84, 52)
local STEEL = Color3.fromRGB(150, 155, 160)

local function prop(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Parent = model
	return p
end

-- Tools are built along -Z (the direction a held tool points out of the fist).
local function buildTool(kind: string): Model
	if string.sub(kind, 1, 5) == "Item:" then
		-- the real item model (grenade, bandage roll, syringe, turret kit...)
		local ItemModels = require(game:GetService("ReplicatedStorage").Shared.Modules.ItemModels)
		local item = ItemModels.Build(string.sub(kind, 6))
		item.Name = "PH_PoseTool"
		return item
	end
	local m = Instance.new("Model")
	m.Name = "PH_PoseTool"
	local handle = prop(m, "Handle", Vector3.new(0.22, 0.22, 3.4), CFrame.new(0, 0, -1.2), WOOD, Enum.Material.Wood)
	m.PrimaryPart = handle
	if kind == "Mining" then
		prop(m, "Head", Vector3.new(0.3, 2.4, 0.35), CFrame.new(0, 0, -2.75), STEEL, Enum.Material.Metal)
		prop(m, "TipL", Vector3.new(0.2, 0.5, 0.25), CFrame.new(0.12, 1.3, -2.75) * A(0, 0, 0.5), STEEL, Enum.Material.Metal)
		prop(m, "TipR", Vector3.new(0.2, 0.5, 0.25), CFrame.new(0.12, -1.3, -2.75) * A(0, 0, -0.5), STEEL, Enum.Material.Metal)
	else
		prop(m, "Grip", Vector3.new(0.7, 0.18, 0.18), CFrame.new(0, 0, 0.5), WOOD, Enum.Material.Wood)
		prop(m, "Blade", Vector3.new(1.05, 0.1, 1.2), CFrame.new(0, 0, -3.35) * A(0.25, 0, 0), STEEL, Enum.Material.Metal)
	end
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p ~= handle then
			local w = Instance.new("WeldConstraint")
			w.Part0 = handle
			w.Part1 = p
			w.Parent = p
		end
	end
	return m
end

local function attachTool(character: Model, rig: Rig, kind: string?)
	if rig.ToolKind == kind then
		return
	end
	if rig.Tool then
		rig.Tool:Destroy()
		rig.Tool = nil
	end
	rig.ToolKind = kind
	if not kind then
		return
	end
	local hand = character:FindFirstChild("RightHand") :: BasePart?
	if not hand then
		return
	end
	local tool = buildTool(kind)
	-- tool -Z runs out of the fist along the arm (hand -Y), like the weapon grips
	local grip = CFrame.new(0, -0.25, 0) * CFrame.Angles(math.rad(-90), 0, 0)
	tool:PivotTo(hand.CFrame * grip)
	local weld = Instance.new("Weld")
	weld.Part0 = hand
	weld.Part1 = tool.PrimaryPart
	weld.C0 = grip
	weld.C1 = CFrame.identity
	weld.Parent = tool.PrimaryPart
	tool.Parent = workspace.CurrentCamera -- local visual only
	rig.Tool = tool
end

local function setHeldItemHidden(character: Model, hidden: boolean)
	for _, name in { "HeldItem", "HeldItemL" } do
		local held = character:FindFirstChild(name)
		if held then
			for _, p in held:GetDescendants() do
				if p:IsA("BasePart") then
					p.LocalTransparencyModifier = if hidden then 1 else 0
				end
			end
		end
	end
	-- the weapon's hand IK (WeaponService) would drag the hands back onto the hidden gun
	local hum = character:FindFirstChildOfClass("Humanoid")
	if hum then
		for _, ik in hum:GetChildren() do
			if ik:IsA("IKControl") and string.sub(ik.Name, 1, 3) == "PH_" then
				ik.Enabled = not hidden
			end
		end
	end
end

-- little bursts of debris
local function burst(position: Vector3, color: Color3, count: number, speed: number, material: Enum.Material)
	local cam = workspace.CurrentCamera
	if not cam or (cam.CFrame.Position - position).Magnitude > 150 then
		return
	end
	for _ = 1, count do
		local p = Instance.new("Part")
		p.Size = Vector3.one * (0.15 + math.random() * 0.25)
		p.Color = color
		p.Material = material
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CFrame = CFrame.new(position) * A(math.random() * 6, math.random() * 6, 0)
		p.AssemblyLinearVelocity = Vector3.new((math.random() - 0.5) * speed, speed * (0.6 + math.random() * 0.6), (math.random() - 0.5) * speed)
		p.Parent = cam
		Debris:AddItem(p, 0.8)
	end
end

-- Modes ---------------------------------------------------------------------------------------------

local function vehicleOf(hum: Humanoid): (Model?, BasePart?)
	local seat = hum.SeatPart
	local model = seat and seat.Parent
	if model and model:IsA("Model") and model:GetAttribute("VehicleId") then
		return model, seat
	end
	return nil, nil
end

local function ridePose(character: Model, vehicle: Model, seat: BasePart, clock: number): Pose
	local chassis = vehicle.PrimaryPart
	local speed, turn = 0, 0
	if chassis then
		local v = chassis.AssemblyLinearVelocity
		speed = Vector3.new(v.X, 0, v.Z).Magnitude
		turn = chassis.AssemblyAngularVelocity.Y
	end
	local id = vehicle:GetAttribute("VehicleId")
	local fast = math.clamp(speed / 70, 0, 1)
	local lean = math.clamp(turn * (0.2 + fast * 0.25), -0.55, 0.55)
	local bump = math.sin(clock * 22) * 0.02 * fast -- engine / terrain buzz

	if id == "MudRunner" then
		if speed < 3 then
			-- idling: sit up, left hand resting on the knee, glance around, right hand on the throttle
			local look = math.sin(clock * 0.5) * 0.5
			return {
				Root = CFrame.new(0, bump, 0),
				Waist = A(-0.15 + math.sin(clock * 1.3) * 0.02, 0.05),
				Neck = A(0.05, look),
				RS = A(1.2, 0, 0.25), RE = A(0.45), RW = A(0.2),
				LS = A(0.35, 0, -0.15), LE = A(0.75), LW = A(-0.2),
				RH = A(1.25, 0, -0.18), LH = A(1.25, 0, 0.18),
				RK = A(-1.45), LK = A(-1.45),
			}
		end
		-- riding: racing tuck that deepens with speed, lean into turns, look where you're going
		return {
			Root = CFrame.new(0, bump, 0) * A(0, 0, lean),
			Waist = A(-0.45 - fast * 0.35, -turn * 0.05, lean * 0.4),
			Neck = A(0.35 + fast * 0.3, turn * 0.12),
			RS = A(1.35 + fast * 0.15, 0, 0.3 - lean * 0.2), RE = A(0.55 - fast * 0.15), RW = A(-0.25),
			LS = A(1.35 + fast * 0.15, 0, -0.3 - lean * 0.2), LE = A(0.55 - fast * 0.15), LW = A(-0.25),
			RH = A(1.35, 0, -0.22 + math.max(0, -lean) * 0.4), LH = A(1.35, 0, 0.22 - math.max(0, lean) * 0.4),
			RK = A(-1.6), LK = A(-1.6),
		}
	end
	if seat.Name == "DriverSeat" then
		-- hands on the wheel, turning it with the vehicle
		local wheel = math.clamp(turn * 0.35, -0.5, 0.5)
		return {
			Root = CFrame.new(0, bump, 0),
			Waist = A(-0.1, 0, lean * 0.3),
			Neck = A(0.05, turn * 0.1),
			RS = A(1.15, 0, 0.2 + wheel * 0.4) * A(0, 0, 0), RE = A(0.55 - wheel * 0.3),
			LS = A(1.15, 0, -0.2 + wheel * 0.4), LE = A(0.55 + wheel * 0.3),
			RH = A(1.4), LH = A(1.4), RK = A(-1.4), LK = A(-1.4),
		}
	end
	return {} -- passengers: default sit
end

-- Downed: lying on your front. Crawling drags you forward arm over arm; still, you clutch your
-- side and keep your head up, breathing hard. (The root drops so the body lies on the ground.)
local function downedPose(character: Model, clock: number, rig: Rig, dt: number): Pose
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = character:FindFirstChildOfClass("Humanoid")
	local drop = -((hum and hum.HipHeight or 2) + 0.55)
	local v = if root then root.AssemblyLinearVelocity else Vector3.zero
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	local breathe = math.sin(clock * 3.2) * 0.04
	local lying = CFrame.new(0, drop + breathe, 0.6) * A(-1.45, 0, 0)
	if speed > 0.8 then
		rig.Crawl = (rig.Crawl or 0) + dt * (2 + speed * 0.9)
		local c = rig.Crawl
		local s = math.sin(c)
		local reachR = math.max(0, s)
		local reachL = math.max(0, -s)
		return {
			Root = lying * A(0, 0, s * 0.08),
			Waist = A(0.18, s * 0.12, 0),
			Neck = A(0.85, -s * 0.15, 0),
			-- arm over arm: reach far forward, then pull back under the chest
			RS = A(2.2 + reachR * 0.75, 0, -0.25), RE = A(0.25 + (1 - reachR) * 0.9),
			LS = A(2.2 + reachL * 0.75, 0, 0.25), LE = A(0.25 + (1 - reachL) * 0.9),
			-- legs push with the opposite arm
			RH = A(-0.1 + reachL * 0.55, 0, -0.12), RK = A(-0.3 - reachL * 0.9),
			LH = A(-0.1 + reachR * 0.55, 0, 0.12), LK = A(-0.3 - reachR * 0.9),
		}
	end
	-- still: hurt, one hand on the wound, the other bracing on the ground
	local twitch = math.max(0, math.sin(clock * 0.7) - 0.93) * 6
	return {
		Root = lying * A(0, 0, 0.18),
		Waist = A(0.25 + breathe * 2, 0, 0),
		Neck = A(0.9 + twitch * 0.15, math.sin(clock * 0.4) * 0.3, 0),
		RS = A(0.6, 0, 0.5), RE = A(1.8), RW = A(0.3),
		LS = A(2.4, 0, 0.35), LE = A(0.6),
		RH = A(0.15, 0, -0.1), RK = A(-0.5 - twitch * 0.3),
		LH = A(-0.05, 0, 0.15), LK = A(-0.2),
	}
end

-- Wingsuit flyer: body flat and face-down (VehicleController tilts the root), arms locked out
-- to the sides a little behind the shoulders, legs in a wide V, head up looking where you fly.
-- The arms ripple slightly as the wings catch the air.
local function glidePose(clock: number): Pose
	local flutter = math.sin(clock * 11) * 0.035 + math.sin(clock * 4.3) * 0.02
	return {
		Waist = A(0.12), Neck = A(0.95),
		RS = A(-0.12, 0, 1.5 + flutter), LS = A(-0.12, 0, -1.5 - flutter),
		RE = A(0.05), LE = A(0.05),
		RW = A(0, 0, 0.1), LW = A(0, 0, -0.1),
		RH = A(-0.05, 0, 0.38 + flutter * 0.5), LH = A(-0.05, 0, -0.38 - flutter * 0.5),
		RK = A(-0.08), LK = A(-0.08),
	}
end

-- Wingsuit landing: a quick forward tuck-and-roll (LandRollAt). The whole body turns over once
-- around the hips while dipping toward the ground, knees and arms tucked in.
local ROLL_TIME = 0.6
local function rollPose(t: number): Pose
	local k = math.clamp(t / ROLL_TIME, 0, 1)
	local spin = smooth(k) * math.pi * 2
	local dip = math.sin(k * math.pi)
	local tuck = math.sin(math.min(k * 1.15, 1) * math.pi)
	return {
		Root = CFrame.new(0, -1.7 * dip, -0.8 * dip) * A(-spin),
		Waist = A(0.7 * tuck), Neck = A(0.6 * tuck),
		RS = A(1.3 * tuck, 0, -0.2), LS = A(1.3 * tuck, 0, 0.2),
		RE = A(1.6 * tuck), LE = A(1.6 * tuck),
		RH = A(1.7 * tuck), LH = A(1.7 * tuck),
		RK = A(-2.1 * tuck), LK = A(-2.1 * tuck),
	}
end

-- Wingsuit fabric + air trails ------------------------------------------------------------------------
-- Built on each client for every gliding character (character attribute "Gliding"). The arm wings
-- are triangles from shoulder to hand to hip, welded to the UpperTorso (the glide pose holds the
-- arms still, so a rigid wing lines up); the leg wing fills the V between the legs.

local WING_COLOR = Color3.fromRGB(255, 140, 40)
local WING_EDGE = Color3.fromRGB(40, 45, 55)
local wings: { [Model]: Model } = {}

-- A right-triangle WedgePart: right angle at `corner` (in `base` space), one leg `a` long along
-- `dirA`, the other `b` long along `dirB` (both unit, perpendicular, in base space).
local function triangle(parent: Model, base: BasePart, corner: Vector3, dirA: Vector3, a: number, dirB: Vector3, b: number, color: Color3)
	local w = Instance.new("WedgePart")
	w.Name = "Wing"
	w.Size = Vector3.new(0.08, a, b)
	w.Color = color
	w.Material = Enum.Material.Fabric
	w.CanCollide = false
	w.CanQuery = false
	w.CanTouch = false
	w.Massless = true
	w.CastShadow = false
	-- WedgePart: right angle at local (-Y/2, +Z/2); +Y leads to one corner, -Z to the other
	local yAxis, zAxis = dirA, -dirB
	local xAxis = yAxis:Cross(zAxis)
	local center = corner + yAxis * (a / 2) - zAxis * (b / 2)
	w.CFrame = base.CFrame * CFrame.fromMatrix(center, xAxis, yAxis, zAxis)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = base
	weld.Part1 = w
	weld.Parent = w
	w.Parent = parent
	return w
end

local function trail(parent: Instance, part: BasePart, offset: Vector3, color: Color3, width: number, life: number)
	local a0 = Instance.new("Attachment")
	a0.Position = offset + Vector3.new(0, width / 2, 0)
	a0.Parent = part
	local a1 = Instance.new("Attachment")
	a1.Position = offset - Vector3.new(0, width / 2, 0)
	a1.Parent = part
	local t = Instance.new("Trail")
	t.Attachment0 = a0
	t.Attachment1 = a1
	t.Color = ColorSequence.new(color)
	t.LightEmission = 0.6
	t.FaceCamera = true
	t.Lifetime = life
	t.MinLength = 0.05
	t.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) })
	t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
	t.Parent = parent
	-- the attachments go with the trail
	t.Destroying:Connect(function()
		a0:Destroy()
		a1:Destroy()
	end)
	return t
end

local function buildWings(character: Model): Model?
	local upper = character:FindFirstChild("UpperTorso") :: BasePart?
	local lower = character:FindFirstChild("LowerTorso") :: BasePart?
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (upper and lower and root) then
		return nil
	end
	local m = Instance.new("Model")
	m.Name = "WingsuitFx"
	local sx = upper.Size.X / 2
	local down = Vector3.new(0, -1, 0)
	-- arm wings: shoulder -> hand (out to the side) -> hip (down the body)
	for _, side in { 1, -1 } do
		-- (the glide pose holds the hands ~2.4 studs out and level with the top of the shoulders)
		local corner = Vector3.new(sx * side, 0.8, 0)
		local reach = 2.6 - sx
		triangle(m, upper, corner, down, 2.7, Vector3.new(side, 0, 0), reach, WING_COLOR)
		-- dark leading edge along the arm
		local edge = Instance.new("Part")
		edge.Name = "Edge"
		edge.Size = Vector3.new(reach, 0.12, 0.12)
		edge.Color = WING_EDGE
		edge.Material = Enum.Material.SmoothPlastic
		edge.CanCollide, edge.CanQuery, edge.CanTouch, edge.Massless, edge.CastShadow = false, false, false, true, false
		edge.CFrame = upper.CFrame * CFrame.new(corner + Vector3.new(reach / 2 * side, 0, 0))
		local wc = Instance.new("WeldConstraint")
		wc.Part0, wc.Part1 = upper, edge
		wc.Parent = edge
		edge.Parent = m
	end
	-- leg wing: crotch -> down between the legs -> out to each ankle
	local top = -lower.Size.Y * 0.4
	local h = 2.5
	for _, side in { 1, -1 } do
		triangle(m, lower, Vector3.new(0, top - h, 0), Vector3.new(0, 1, 0), h, Vector3.new(side, 0, 0), 1.25, WING_COLOR:Lerp(WING_EDGE, 0.15))
	end
	-- air trails: white streaks off the wing tips + feet, a soft orange ribbon off the body
	for _, n in { "LeftHand", "RightHand", "LeftFoot", "RightFoot" } do
		local p = character:FindFirstChild(n) :: BasePart?
		if p then
			trail(m, p, Vector3.zero, Color3.fromRGB(235, 245, 255), 0.35, 0.55)
		end
	end
	trail(m, lower, Vector3.zero, Color3.fromRGB(255, 170, 80), 1.2, 0.35)
	-- wind streak particles rushing past the body
	local wind = Instance.new("ParticleEmitter")
	wind.Name = "Wind"
	wind.Texture = "rbxasset://textures/particles/smoke_main.dds"
	wind.Color = ColorSequence.new(Color3.fromRGB(230, 240, 255))
	wind.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.75), NumberSequenceKeypoint.new(1, 1) })
	wind.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 0.1) })
	wind.Lifetime = NumberRange.new(0.25, 0.4)
	wind.Rate = 30
	wind.Speed = NumberRange.new(0, 2)
	wind.SpreadAngle = Vector2.new(180, 180)
	wind.LockedToPart = false
	wind.Parent = root
	m.Destroying:Connect(function()
		wind:Destroy()
	end)
	m.Parent = character
	return m
end

local function syncWings(character: Model)
	local on = character:GetAttribute("Gliding") == true and not character:GetAttribute("IsDino")
	local have = wings[character]
	if on and not have then
		-- wait one frame of the glide pose so the arms are already out when the wings weld on
		local rig = rigs[character]
		if rig and rig.Mode == "Glide" and rig.Weight >= 0.95 then
			wings[character] = buildWings(character) :: Model
		end
	elseif not on and have then
		wings[character] = nil
		have:Destroy()
	end
end

-- Per character ------------------------------------------------------------------------------------

local function getRig(character: Model): Rig?
	local rig = rigs[character]
	if rig then
		return rig
	end
	local joints = {}
	for name, path in JOINTS do
		local part = character:FindFirstChild(path[1])
		local j = part and part:FindFirstChild(path[2])
		if j and (j:IsA("Motor6D") or j:IsA("AnimationConstraint")) then
			joints[name] = j
		end
	end
	if not joints.RS or not joints.Waist then
		return nil
	end
	rig = { Joints = joints, Weight = 0, Mode = nil, Clock = 0, Tool = nil, ToolKind = nil, LastBeat = 0 }
	rigs[character] = rig
	character.AncestryChanged:Connect(function(_, parent)
		if not parent then
			local r = rigs[character]
			if r and r.Tool then
				r.Tool:Destroy()
			end
			rigs[character] = nil
		end
	end)
	return rig
end

local function update(character: Model, dt: number)
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or character:GetAttribute("IsDino") then
		local rig = rigs[character]
		if rig then
			attachTool(character, rig, nil)
			rig.Weight = 0
		end
		return
	end
	local action = character:GetAttribute("Action")
	local vehicle, seat = vehicleOf(hum)
	local mode = if character:GetAttribute("Downed") then "Downed"
		elseif action == "Mining" or action == "Digging" then action
		elseif action == "Throwing" or action == "Healing" or action == "Placing" then action
		elseif vehicle and seat and seat:IsA("VehicleSeat") then "Ride" -- passengers keep their arms free to shoot
		elseif character:GetAttribute("Gliding") then "Glide"
		elseif workspace:GetServerTimeNow() - (character:GetAttribute("LandRollAt") or -10) < ROLL_TIME then "Roll"
		else nil
	local rig = getRig(character)
	if not rig then
		return
	end
	if mode ~= rig.Mode then
		if mode == "Mining" or mode == "Digging" then
			rig.Clock = if mode == "Mining" then 0.1 else 0 -- start mid wind-up / ready
		end
		rig.Mode = mode or rig.Mode -- keep the last pose while blending out
		if mode then
			rig.Mode = mode
		end
	end
	local active = mode ~= nil
	local timed = mode == "Throwing" or mode == "Healing" or mode == "Placing"
	rig.Weight = math.clamp(rig.Weight + (if active then dt * (if timed or mode == "Roll" then 14 else 6) else -dt * 5), 0, 1)
	local actionT = workspace:GetServerTimeNow() - (character:GetAttribute("ActionAt") or 0)
	local actionItem = character:GetAttribute("ActionItem")
	local toolKind = nil
	if active and (mode == "Mining" or mode == "Digging") then
		toolKind = mode
	elseif timed and type(actionItem) == "string" then
		-- the grenade leaves the hand at release; a placed item leaves it when it's set down
		local holding = (mode == "Healing") or (mode == "Throwing" and actionT < THROW_RELEASE) or (mode == "Placing" and actionT < 0.55)
		toolKind = if holding then "Item:" .. actionItem else nil
	end
	attachTool(character, rig, toolKind)
	setHeldItemHidden(character, active and (mode == "Mining" or mode == "Digging" or mode == "Glide" or timed))
	-- one-shot sounds for the timed actions
	if timed then
		local key = tostring(character:GetAttribute("ActionAt"))
		if rig.ActionKey ~= key then
			rig.ActionKey = key
			rig.ActionT = -1
		end
		local prevT = rig.ActionT or -1
		rig.ActionT = actionT
		local Sfx = require(script.Parent.SfxController)
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local function at(t: number): boolean
			return prevT < t and actionT >= t
		end
		if root then
			if mode == "Throwing" and at(0.1) then
				Sfx.Fx("PinPull", root, 1, 1, 60)
			elseif mode == "Healing" and actionItem == "Bandage" and at(0.05) then
				Sfx.Fx("BandageWrap", root, 1, 1, 50)
			elseif mode == "Healing" and actionItem == "Bandage" and at(1.0) then
				Sfx.Fx("BandageWrap", root, 0.8, 1.15, 50)
			elseif mode == "Healing" and actionItem ~= "Bandage" and at(0.45) then
				Sfx.Fx("SyringeInject", root, 1, 1, 50)
			elseif mode == "Placing" and at(0.45) then
				Sfx.Fx("PlaceDown", root, 1, 1, 60)
			end
		end
	end
	if rig.Weight <= 0 then
		rig.Mode = nil
		return
	end

	local clock = os.clock()
	local pose: Pose
	local m = rig.Mode
	if m == "Mining" then
		local prev = rig.Clock
		if character:GetAttribute("MineClick") then
			-- click minigame: hold the pick raised, and each click (MineSwingAt) is one fast swing
			local since = workspace:GetServerTimeNow() - (character:GetAttribute("MineSwingAt") or -10)
			if since < 0.1 then
				rig.Clock = 0.5 + since / 0.1 * 0.08
			elseif since < 0.35 then
				rig.Clock = 0.6
			elseif since < 0.75 then
				rig.Clock = (since - 0.35) / 0.4 * 0.42
				prev = rig.Clock -- (wrapping back to the wind-up isn't another impact)
			else
				rig.Clock = 0.45
				prev = rig.Clock
			end
		else
			rig.Clock = (rig.Clock + dt) % MINE_CYCLE
		end
		pose = sample(MINE_FRAMES, rig.Clock)
		-- the pick bites: amber chips and sparks
		if active and prev < MINE_IMPACT and rig.Clock >= MINE_IMPACT and rig.Tool then
			local head = rig.Tool:FindFirstChild("Head") :: BasePart?
			if head then
				require(script.Parent.SfxController).Fx("PickaxeHit", head.Position, 1, 0.92 + math.random() * 0.16, 90)
				burst(head.Position, Color3.fromRGB(255, 160, 40), 6, 18, Enum.Material.Neon)
				burst(head.Position, Color3.fromRGB(110, 90, 70), 4, 12, Enum.Material.Slate)
			end
		end
	elseif m == "Digging" then
		local prev = rig.Clock
		rig.Clock = (rig.Clock + dt) % DIG_CYCLE
		pose = sample(DIG_FRAMES, rig.Clock)
		local blade = rig.Tool and rig.Tool:FindFirstChild("Blade") :: BasePart?
		if active and blade then
			if prev < DIG_PLUNGE_T and rig.Clock >= DIG_PLUNGE_T then
				require(script.Parent.SfxController).Fx("ShovelDig", blade.Position, 1, 0.95 + math.random() * 0.1, 80)
				burst(blade.Position, Color3.fromRGB(120, 95, 65), 7, 10, Enum.Material.Ground)
			elseif prev < DIG_TOSS_T and rig.Clock >= DIG_TOSS_T then
				require(script.Parent.SfxController).Fx("ShovelToss", blade.Position, 1, 0.95 + math.random() * 0.1, 80)
				burst(blade.Position, Color3.fromRGB(135, 108, 75), 10, 14, Enum.Material.Ground)
			end
		end
	elseif m == "Ride" and vehicle and seat then
		pose = ridePose(character, vehicle, seat, clock)
	elseif m == "Downed" then
		pose = downedPose(character, clock, rig, dt)
	elseif m == "Glide" then
		pose = glidePose(clock)
	elseif m == "Roll" then
		pose = rollPose(workspace:GetServerTimeNow() - (character:GetAttribute("LandRollAt") or 0))
	elseif m == "Throwing" then
		pose = sample(THROW_FRAMES, math.clamp(actionT, 0, 0.85))
	elseif m == "Healing" then
		if actionItem == "Bandage" then
			local Consumables = require(game:GetService("ReplicatedStorage").Shared.Config.Consumables)
			local total = (Consumables.Bandage and Consumables.Bandage.UseTime) or 2
			pose = bandagePose(math.max(0, actionT), total)
		else
			pose = sample(SYRINGE_FRAMES, math.clamp(actionT, 0, 1.05))
		end
	elseif m == "Placing" then
		pose = sample(PLACE_FRAMES, math.clamp(actionT, 0, 0.85))
	else
		pose = {}
	end

	local w = smooth(rig.Weight)
	for name, j in rig.Joints do
		local target = pose[name]
		if target then
			j.Transform = if w >= 1 then target else j.Transform:Lerp(target, w)
		end
	end
end

function PlayerPoseController.Init()
	-- PreSimulation runs after the Animator has written this frame's joint transforms.
	RunService.PreSimulation:Connect(function(dt)
		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else Vector3.zero
		for _, p in Players:GetPlayers() do
			local c = p.Character
			local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
			if c and root and (root.Position - camPos).Magnitude < 300 then
				local ok, err = pcall(update, c, dt)
				if not ok then
					warn("[PlayerPose]", err)
				end
				local ok2, err2 = pcall(syncWings, c)
				if not ok2 then
					warn("[PlayerPose] wings", err2)
				end
			end
		end
		for c, m in wings do
			if not c.Parent then
				wings[c] = nil
				m:Destroy()
			end
		end
	end)
end

return PlayerPoseController
