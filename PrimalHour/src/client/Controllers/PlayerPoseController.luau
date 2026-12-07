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

-- Mining (v113): a real miner's swing. Feet planted wide with the left foot forward; the pick is
-- cocked high over the right shoulder with the body twisted back, eyes on the vein. Every strike
-- (MineSwingAt) whips it down: hips drop, knees bend, the back rounds and the twist unwinds into the
-- blow; the pick bites, shudders, bounces up a little, then the miner heaves it back over the
-- shoulder for the next one. A missed strike glances off to the side.
local MINE_READY: Pose = {
	Root = CFrame.new(0, -0.22, 0) * A(0, 0.22, 0),
	Waist = A(0.32, -0.42, -0.06),
	Neck = A(0.05, 0.38),
	RS = A(2.95, 0, -0.42), RE = A(0.75), RW = A(-0.35),
	LS = A(2.55, 0, 0.62), LE = A(1.05), LW = A(-0.2),
	RH = A(-0.2, 0, 0.1), RK = A(-0.3),
	LH = A(0.5, 0, -0.1), LK = A(-0.55),
}
local MINE_HIT: Pose = {
	Root = CFrame.new(0, -0.72, 0) * A(0, -0.12, 0),
	Waist = A(-0.72, 0.22, 0.04),
	Neck = A(0.42, -0.12),
	RS = A(0.62, 0, -0.12), RE = A(0.12), RW = A(0.42),
	LS = A(0.72, 0, 0.42), LE = A(0.3), LW = A(0.2),
	RH = A(0.55, 0, 0.12), RK = A(-1.0),
	LH = A(0.95, 0, -0.12), LK = A(-1.15),
}
local MINE_GLANCE: Pose = { -- a missed strike skids off to the left
	Root = CFrame.new(0, -0.55, 0) * A(0, -0.35, 0),
	Waist = A(-0.5, 0.45, 0.15),
	Neck = A(0.3, -0.3),
	RS = A(0.9, 0, 0.25), RE = A(0.2), RW = A(0.2),
	LS = A(0.85, 0, 0.75), LE = A(0.35), LW = A(0.1),
	RH = A(0.45, 0, 0.12), RK = A(-0.85),
	LH = A(0.8, 0, -0.12), LK = A(-1.0),
}
local MINE_RECOIL: Pose = {
	Root = CFrame.new(0, -0.6, 0) * A(0, -0.05, 0),
	Waist = A(-0.45, 0.1),
	Neck = A(0.3, -0.05),
	RS = A(1.25, 0, -0.18), RE = A(0.35), RW = A(0.2),
	LS = A(1.2, 0, 0.45), LE = A(0.55), LW = A(0.1),
	RH = A(0.45, 0, 0.12), RK = A(-0.85),
	LH = A(0.85, 0, -0.12), LK = A(-1.0),
}
-- v117 follow-through: the body keeps driving into the blow a beat after the pick bites
local MINE_FOLLOW: Pose = {
	Root = CFrame.new(0, -0.8, 0) * A(0, -0.16, 0),
	Waist = A(-0.82, 0.3, 0.05),
	Neck = A(0.48, -0.16),
	RS = A(0.5, 0, -0.1), RE = A(0.08), RW = A(0.5),
	LS = A(0.62, 0, 0.4), LE = A(0.26), LW = A(0.25),
	RH = A(0.6, 0, 0.12), RK = A(-1.05),
	LH = A(1.0, 0, -0.12), LK = A(-1.2),
}
local MINE_IMPACT = 0.1 -- seconds from the click to the pick biting the rock
local MINE_RECOVER = 0.85 -- back at the ready
local function mineFrames(glance: boolean)
	local hit = if glance then MINE_GLANCE else MINE_HIT
	return {
		{ 0, MINE_READY },
		{ MINE_IMPACT, hit }, -- the downswing
		{ 0.18, if glance then hit else MINE_FOLLOW }, -- the bite, driving on through
		{ 0.34, MINE_RECOIL }, -- bounce
		{ 0.5, MINE_RECOIL },
		{ MINE_RECOVER, MINE_READY }, -- heave it back over the shoulder
	}
end
local MINE_FRAMES = mineFrames(false)
local MINE_FRAMES_GLANCE = mineFrames(true)
local MINE_CYCLE = 1.05 -- (hold-to-mine loop, no minigame)

local MINE_ORE_COLORS = {
	Ironstone = Color3.fromRGB(190, 130, 100), Jade = Color3.fromRGB(80, 220, 140), Sapphire = Color3.fromRGB(70, 130, 255),
	Amethyst = Color3.fromRGB(180, 90, 250), Sunstone = Color3.fromRGB(255, 200, 60), Voidcrystal = Color3.fromRGB(255, 80, 190),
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

-- Fishing (v107): cast (wind back, whip forward), hold, bite twitch, reel (lean back + crank), catch.
local FISH_HOLD: Pose = {
	Root = CFrame.new(0, -0.08, 0), Waist = A(-0.05, 0.1), Neck = A(0.12),
	RS = A(1.45, 0, -0.15), RE = A(0.55), RW = A(0.35),
	LS = A(1.0, 0, 0.55), LE = A(1.1),
	RH = A(0.12), LH = A(-0.18), RK = A(-0.15), LK = A(-0.1),
}
local FISH_CAST_FRAMES = {
	{ 0, FISH_HOLD },
	-- wind back: rod up over the shoulder
	{ 0.32, {
		Root = CFrame.new(0, -0.05, 0), Waist = A(0.18, -0.35), Neck = A(-0.05, 0.25),
		RS = A(2.95, 0, -0.25), RE = A(0.75), RW = A(-0.2), LS = A(1.25, 0, 0.45), LE = A(0.9),
		RH = A(-0.15), RK = A(-0.1), LH = A(0.3), LK = A(-0.3),
	} },
	-- whip forward
	{ 0.5, {
		Root = CFrame.new(0, -0.22, 0), Waist = A(-0.3, 0.25), Neck = A(0.2, -0.1),
		RS = A(1.35, 0, -0.05), RE = A(0.1), RW = A(0.5), LS = A(0.9, 0, 0.5), LE = A(0.8),
		RH = A(0.25), RK = A(-0.35), LH = A(-0.1), LK = A(-0.15),
	} },
	{ 0.9, FISH_HOLD },
}
local FISH_CAST_RELEASE = 0.45 -- the bobber leaves the tip

-- v114: carrying a tool (held from the utility bar). Arms only: the legs keep walking.
local CARRY_PICK: Pose = {
	Waist = A(0.04, 0.1), Neck = A(0, -0.05),
	RS = A(0.62, 0, -0.12), RE = A(1.05), RW = A(0.15),
	LS = A(0.85, 0, 0.35), LE = A(0.9),
}
local CARRY_ROD: Pose = {
	Waist = A(0.02, 0.06),
	RS = A(0.78, 0, -0.1), RE = A(0.75), RW = A(0.25),
	LS = A(0.6, 0, 0.3), LE = A(0.9),
}
local FISH_CAST_LAND = 0.95

local function fishPose(phase: string, t: number, clock: number): Pose
	if phase == "Cast" then
		return sample(FISH_CAST_FRAMES, math.clamp(t, 0, 0.9))
	elseif phase == "Bite" then
		local p = table.clone(FISH_HOLD)
		local j = math.sin(clock * 38) * 0.08
		p.RS = A(1.5 + j, 0, -0.15)
		p.RW = A(0.35 - j * 2)
		p.Neck = A(0.28)
		return p
	elseif phase == "Reel" then
		local c = clock * 11
		return {
			Root = CFrame.new(0, -0.2, 0), Waist = A(0.28, 0.12 + math.sin(clock * 3) * 0.06), Neck = A(0.05),
			RS = A(2.05 + math.sin(clock * 17) * 0.08, 0, -0.12 + math.sin(clock * 5) * 0.08), RE = A(0.35), RW = A(0.15),
			LS = A(1.25 + math.sin(c) * 0.25, 0, 0.5 + math.cos(c) * 0.18), LE = A(1.15 + math.cos(c) * 0.3),
			RH = A(-0.25), RK = A(-0.1), LH = A(0.45), LK = A(-0.45),
		}
	elseif phase == "Catch" then
		local k = smooth(t / 0.35)
		return {
			Root = CFrame.new(0, -0.05 * k, 0), Waist = A(0.32 * k), Neck = A(-0.2 * k),
			RS = A(1.45 + 1.4 * k, 0, -0.2), RE = A(0.3), RW = A(0.2),
			LS = A(1.0 + 1.6 * k, 0, 0.6 * k + 0.2), LE = A(0.4),
			RH = A(0.05), LH = A(-0.05),
		}
	elseif phase == "Lost" then
		local k = smooth(t / 0.5)
		local p = table.clone(FISH_HOLD)
		p.RS = A(1.45 - 0.6 * k, 0, -0.15)
		p.Neck = A(0.12 + 0.35 * k)
		p.Waist = A(-0.05 - 0.15 * k)
		return p
	end
	-- waiting: a gentle sway
	local p = table.clone(FISH_HOLD)
	p.RS = A(1.45 + math.sin(clock * 1.3) * 0.04, 0, -0.15)
	p.Waist = A(-0.05, 0.1 + math.sin(clock * 0.7) * 0.04)
	return p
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

-- v114: two-handed tools. The pick / rod goes through the right fist (tilted along the forearm a
-- little, like a real grip) and the left hand holds the haft too (IK to the "PHP_LeftGrip" point).
-- Grip = tool CFrame in RightHand space. Left = the left hand's spot on the tool (tool space).
-- Live tuning: set a CFrame attribute "TuneGrip<Type>" / Vector3 "TuneLeft<Type>" on your character.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MiningCfg = require(ReplicatedStorage.Shared.Config.Mining)
local FishingCfg = require(ReplicatedStorage.Shared.Config.Fishing)
local TOOL_GRIPS = {
	Pick = { Grip = CFrame.new(0, -0.3, -0.02) * CFrame.Angles(math.rad(-58), 0, 0), Left = Vector3.new(0, 0, -0.95) },
	Rod = { Grip = CFrame.new(0, -0.3, -0.02) * CFrame.Angles(math.rad(-62), 0, 0), Left = Vector3.new(0, -0.05, 0.62) },
}
local function toolType(id: string?): string?
	if not id then
		return nil
	end
	if MiningCfg.Pickaxes[id] then
		return "Pick"
	elseif FishingCfg.Rods[id] then
		return "Rod"
	end
	return nil
end

-- Tools are built along -Z (the direction a held tool points out of the fist).
local function buildTool(kind: string): Model
	if string.sub(kind, 1, 5) == "Item:" then
		-- the real item model (grenade, bandage roll, syringe, turret kit...)
		local ItemModels = require(ReplicatedStorage.Shared.Modules.ItemModels)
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
	local tt = toolType(string.sub(kind, 6))
	if tt then
		local g = TOOL_GRIPS[tt]
		local tune = character:GetAttribute("TuneGrip" .. tt)
		grip = if typeof(tune) == "CFrame" then tune else g.Grip
		local left = character:GetAttribute("TuneLeft" .. tt)
		local att = Instance.new("Attachment")
		att.Name = "PHP_LeftGrip"
		att.Position = if typeof(left) == "Vector3" then left else g.Left
		att.Parent = tool.PrimaryPart
	end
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

-- v114: the left hand on the haft (local IKControl, solved after our pose)
local function leftGrip(character: Model, rig: any, weight: number)
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	local target = rig.Tool and rig.Tool.PrimaryPart and rig.Tool.PrimaryPart:FindFirstChild("PHP_LeftGrip") :: Attachment?
	local ik = rig.LeftIK :: IKControl?
	if not target or weight <= 0.01 then
		if ik then
			ik.Enabled = false
		end
		return
	end
	if not ik or not ik.Parent then
		local c = Instance.new("IKControl")
		c.Name = "PHP_LeftGrip"
		c.Type = Enum.IKControlType.Position
		c.ChainRoot = character:FindFirstChild("LeftUpperArm")
		c.EndEffector = character:FindFirstChild("LeftHand")
		c.Priority = 2
		c.SmoothTime = 0
		c.Parent = hum
		rig.LeftIK = c
		ik = c
	end
	local k = ik :: IKControl
	k.Target = target
	k.Weight = weight
	k.Enabled = true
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

-- Celebrations (v117): the server sets CheerAt + CheerKind on the character.
--   Break  - "dig out": the vein shatters and the miner hoists the pick high, other fist on the hip
--   Trophy - an Elder beaten: a little jump with both arms thrown up in a V, then pumping
--   Level  - a level-up: a right fist pump or two
local CHEER_TIME = 1.5
local function cheerPose(kind: string, t: number): Pose
	local pump = math.abs(math.sin(t * 7.5))
	if kind == "Trophy" then
		local hop = math.max(0, math.sin(math.clamp(t / 0.5, 0, 1) * math.pi))
		return {
			Root = CFrame.new(0, hop * 0.9 - 0.1, 0),
			Waist = A(0.18 + pump * 0.06), Neck = A(-0.35),
			RS = A(2.7 + pump * 0.15, 0, -0.5), RE = A(0.15), RW = A(0.2),
			LS = A(2.7 + pump * 0.15, 0, 0.5), LE = A(0.15), LW = A(0.2),
			RH = A(0.25 * hop), RK = A(-0.5 * hop),
			LH = A(0.25 * hop), LK = A(-0.5 * hop),
		}
	elseif kind == "Level" then
		return {
			Root = CFrame.new(0, -0.08 - pump * 0.06, 0),
			Waist = A(0.12, -0.15), Neck = A(-0.25, 0.1),
			RS = A(2.55 + pump * 0.4, 0, -0.2), RE = A(0.7 - pump * 0.4),
			LS = A(0.5, 0, 0.55), LE = A(1.25),
			RK = A(-0.15 - pump * 0.1), LK = A(-0.15 - pump * 0.1),
		}
	end
	-- Break
	local lift = math.clamp(t / 0.35, 0, 1)
	return {
		Root = CFrame.new(0, -0.15 + lift * 0.1, 0),
		Waist = A(0.22 * lift, -0.2), Neck = A(-0.3 * lift, 0.1),
		RS = A(1.2 + 1.8 * lift + pump * 0.08 * lift, 0, -0.25), RE = A(0.3), RW = A(-0.3),
		LS = A(0.35, 0, 0.6), LE = A(1.3), LW = A(0.3),
		RH = A(-0.1), RK = A(-0.2), LH = A(0.3), LK = A(-0.35),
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

-- Fishing line + bobber (v107) -----------------------------------------------------------------------
-- Every client draws them for every fishing character: the bobber flies out on the cast, bobs on the
-- surface, dips on a bite, zig-zags while you reel, and flies back on a catch.

local TweenService = game:GetService("TweenService")

local function ripple(pos: Vector3, color: Color3, size: number?)
	local cam = workspace.CurrentCamera
	if (cam.CFrame.Position - pos).Magnitude > 220 then
		return
	end
	local r = Instance.new("Part")
	r.Shape = Enum.PartType.Cylinder
	r.Size = Vector3.new(0.08, 1, 1)
	r.CFrame = CFrame.new(pos + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.rad(90))
	r.Color = color
	r.Material = Enum.Material.Neon
	r.Transparency = 0.35
	r.Anchored = true
	r.CanCollide = false
	r.CanQuery = false
	r.CanTouch = false
	r.CastShadow = false
	r.Parent = cam
	local s = size or 6
	TweenService:Create(r, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.08, s, s), Transparency = 1 }):Play()
	Debris:AddItem(r, 1)
end

type FishFx = { Bobber: BasePart, A1: Attachment, Line: Beam, Phase: string?, LastSplash: number, LastReel: number, Landed: boolean }

local function fishColors(zone: string?): (Color3, Enum.Material, Color3)
	if zone == "Lava" then
		return Color3.fromRGB(255, 140, 40), Enum.Material.Neon, Color3.fromRGB(255, 200, 90)
	end
	return Color3.fromRGB(210, 235, 255), Enum.Material.Glass, Color3.fromRGB(180, 225, 255)
end

local function clearFish(rig: any)
	local f = rig.Fish
	if f then
		f.Bobber:Destroy()
		rig.Fish = nil
	end
end

local function updateFishFx(character: Model, rig: any, phase: string, t: number, clock: number)
	local target = character:GetAttribute("FishTarget")
	local tool = rig.Tool
	local tip = tool and tool.PrimaryPart and tool.PrimaryPart:FindFirstChild("Muzzle") :: Attachment?
	if typeof(target) ~= "Vector3" or not tip then
		clearFish(rig)
		return
	end
	local zone = character:GetAttribute("FishZone")
	local f: FishFx? = rig.Fish
	if not f then
		local b = Instance.new("Part")
		b.Name = "PH_Bobber"
		b.Shape = Enum.PartType.Ball
		b.Size = Vector3.new(0.6, 0.6, 0.6)
		b.Color = Color3.fromRGB(230, 50, 50)
		b.Material = Enum.Material.SmoothPlastic
		b.Anchored = true
		b.CanCollide = false
		b.CanQuery = false
		b.CanTouch = false
		b.CastShadow = false
		local band = Instance.new("Part")
		band.Shape = Enum.PartType.Cylinder
		band.Size = Vector3.new(0.14, 0.64, 0.64)
		band.Color = Color3.new(1, 1, 1)
		band.Material = Enum.Material.SmoothPlastic
		band.Anchored = true
		band.CanCollide = false
		band.CanQuery = false
		band.CanTouch = false
		band.Name = "Band"
		band.Parent = b
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, 0.3, 0)
		a1.Parent = b
		local line = Instance.new("Beam")
		line.Color = ColorSequence.new(Color3.fromRGB(240, 240, 240))
		line.Width0 = 0.05
		line.Width1 = 0.05
		line.Segments = 12
		line.FaceCamera = true
		line.LightInfluence = 0.5
		line.Transparency = NumberSequence.new(0.15)
		line.Attachment1 = a1
		line.Parent = b
		b.Parent = workspace.CurrentCamera
		f = { Bobber = b, A1 = a1, Line = line, Phase = nil, LastSplash = 0, LastReel = 0, Landed = false }
		rig.Fish = f
	end
	local fx = f :: FishFx
	fx.Line.Attachment0 = tip
	if zone == "Lava" then
		fx.Line.Color = ColorSequence.new(Color3.fromRGB(255, 220, 160))
	end
	local splashCol, splashMat, rippleCol = fishColors(zone)
	local Sfx = require(script.Parent.SfxController)
	local tipPos = tip.WorldPosition
	local pos: Vector3
	local slack = 0
	if phase ~= fx.Phase then
		fx.Phase = phase
		if phase == "Bite" then
			Sfx.Fx("Splash", target, 0.8, 1.5, 90)
		elseif phase == "Catch" then
			Sfx.Fx("Splash", target, 1, 0.9, 120)
			burst(target, splashCol, 14, 22, splashMat)
			ripple(target, rippleCol, 10)
		end
	end
	if phase == "Cast" then
		if t < FISH_CAST_RELEASE then
			pos = tipPos
			fx.Landed = false
		elseif t < FISH_CAST_LAND then
			local k = (t - FISH_CAST_RELEASE) / (FISH_CAST_LAND - FISH_CAST_RELEASE)
			local mid = (tipPos + target) / 2 + Vector3.new(0, 6, 0)
			pos = tipPos:Lerp(mid, k):Lerp(mid:Lerp(target, k), k) -- quadratic arc
			slack = 2
		else
			pos = target
		end
		if not fx.Landed and t >= FISH_CAST_LAND then
			fx.Landed = true
			Sfx.Fx("Splash", target, 0.7, 1.25, 90)
			burst(target, splashCol, 8, 12, splashMat)
			ripple(target, rippleCol, 6)
		end
		if t >= 0.3 and t < 0.38 and not fx.Landed and (clock - fx.LastReel) > 0.6 then
			fx.LastReel = clock
			Sfx.Fx("MeleeWhoosh", tipPos, 0.6, 1.3, 60)
		end
	elseif phase == "Bite" then
		local dip = math.abs(math.sin(clock * 12)) * 0.7
		pos = target - Vector3.new(0, dip, 0)
		if clock - fx.LastSplash > 0.35 then
			fx.LastSplash = clock
			burst(target, splashCol, 4, 9, splashMat)
			ripple(target, rippleCol, 4)
		end
	elseif phase == "Reel" then
		-- the fish fights: zig-zag around the spot and slowly comes closer
		local pull = math.clamp(t / 12, 0, 0.45)
		local base = target:Lerp(Vector3.new(tipPos.X, target.Y, tipPos.Z), pull)
		pos = base + Vector3.new(math.sin(clock * 3.1) * 2.2, -0.25 + math.sin(clock * 9) * 0.15, math.cos(clock * 2.3) * 1.6)
		if clock - fx.LastSplash > 0.5 then
			fx.LastSplash = clock
			burst(pos, splashCol, 5, 10, splashMat)
			ripple(pos, rippleCol, 5)
		end
		if clock - fx.LastReel > 0.9 then
			fx.LastReel = clock
			Sfx.Fx("GrappleReel", tipPos, 0.35, 1.4, 50)
		end
	elseif phase == "Catch" then
		-- whatever it is flies out of the water toward you
		local k = math.clamp(t / 0.7, 0, 1)
		local head = (character:FindFirstChild("Head") :: BasePart?)
		local dest = if head then head.Position + Vector3.new(0, 2.5, 0) else tipPos
		local mid = (target + dest) / 2 + Vector3.new(0, 7, 0)
		pos = target:Lerp(mid, k):Lerp(mid:Lerp(dest, k), k)
	else
		pos = target + Vector3.new(0, math.sin(clock * 2.2) * 0.12, 0) -- waiting / lost: bob
		if clock - fx.LastSplash > 2.2 then
			fx.LastSplash = clock
			ripple(target, rippleCol, 3)
		end
		slack = 1.2
	end
	fx.Bobber.CFrame = CFrame.new(pos)
	local band = fx.Bobber:FindFirstChild("Band") :: BasePart?
	if band then
		band.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
	end
	-- a little sag in the line (taut while reeling)
	fx.Line.CurveSize0 = -slack
	fx.Line.CurveSize1 = slack * 0.5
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
			if r then
				clearFish(r)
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
			leftGrip(character, rig, 0)
			clearFish(rig)
			rig.Weight = 0
		end
		return
	end
	local action = character:GetAttribute("Action")
	local vehicle, seat = vehicleOf(hum)
	local cheerT = workspace:GetServerTimeNow() - (character:GetAttribute("CheerAt") or -10)
	local mode = if character:GetAttribute("Downed") then "Downed"
		elseif cheerT >= 0 and cheerT < CHEER_TIME and not vehicle and (action == nil or action == "Mining") then "Cheer"
		elseif action == "Mining" or action == "Digging" or action == "Fishing" then action
		elseif action == "Throwing" or action == "Healing" or action == "Placing" then action
		elseif vehicle and seat and seat:IsA("VehicleSeat") then "Ride" -- passengers keep their arms free to shoot
		elseif character:GetAttribute("Gliding") then "Glide"
		elseif workspace:GetServerTimeNow() - (character:GetAttribute("LandRollAt") or -10) < ROLL_TIME then "Roll"
		elseif type(character:GetAttribute("FlexFish")) == "string" then "Flex"
		elseif (character:GetAttribute("Equipped") == "Pickaxe" or character:GetAttribute("Equipped") == "FishingRod") and not (vehicle and seat) then "Carry"
		else nil
	local toolModel = character:GetAttribute("ToolModel")
	toolModel = if type(toolModel) == "string" and toolModel ~= "" then toolModel else nil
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
	if active and mode == "Mining" then
		-- v113: the real pickaxe model (Config.Mining); v114: the one you're holding
		local pick = character:GetAttribute("MinePick")
		toolKind = "Item:" .. (if toolType(toolModel) == "Pick" then toolModel elseif type(pick) == "string" and pick ~= "" and character:GetAttribute("MineOre") then pick else "IronPick")
	elseif active and mode == "Digging" then
		toolKind = mode
	elseif active and mode == "Fishing" then
		local rod = character:GetAttribute("FishRod")
		toolKind = "Item:" .. (if type(rod) == "string" and rod ~= "" then rod elseif toolType(toolModel) == "Rod" then toolModel else "ReedRod")
	elseif active and mode == "Carry" then
		toolKind = "Item:" .. (toolModel or (if character:GetAttribute("Equipped") == "Pickaxe" then "StonePick" else "ReedRod"))
	elseif active and mode == "Flex" then
		toolKind = "Item:" .. character:GetAttribute("FlexFish")
	elseif active and mode == "Cheer" and character:GetAttribute("CheerKind") == "Break" then
		local pick = character:GetAttribute("MinePick")
		toolKind = "Item:" .. (if toolType(toolModel) == "Pick" then toolModel elseif type(pick) == "string" and pick ~= "" then pick else "IronPick")
	elseif timed and type(actionItem) == "string" then
		-- the grenade leaves the hand at release; a placed item leaves it when it's set down
		local holding = (mode == "Healing") or (mode == "Throwing" and actionT < THROW_RELEASE) or (mode == "Placing" and actionT < 0.55)
		toolKind = if holding then "Item:" .. actionItem else nil
	end
	attachTool(character, rig, toolKind)
	setHeldItemHidden(character, active and (toolKind ~= nil and mode == "Cheer" or mode == "Mining" or mode == "Digging" or mode == "Fishing" or mode == "Glide" or mode == "Flex" or mode == "Carry" or timed))
	-- both hands on the pick / rod
	local twoHanded = active and (mode == "Mining" or mode == "Fishing" or mode == "Carry") and toolKind ~= nil and toolType(string.sub(toolKind, 6)) ~= nil
	local r2 = rig :: any
	r2.LeftW = (r2.LeftW or 0) + ((if twoHanded then 1 else 0) - (r2.LeftW or 0)) * math.min(1, dt * 10)
	-- (the bait hand lets go while reeling: it's on the crank)
	local fishPhase = character:GetAttribute("FishPhase")
	local leftWeight = r2.LeftW * (if mode == "Fishing" and fishPhase == "Catch" then 0.4 else 1)
	leftGrip(character, rig, if twoHanded then leftWeight else 0)
	if mode == "Fishing" and active then
		local phase = character:GetAttribute("FishPhase")
		local ft = workspace:GetServerTimeNow() - (character:GetAttribute("FishPhaseAt") or 0)
		updateFishFx(character, rig, if type(phase) == "string" then phase else "Wait", ft, os.clock())
	elseif rig.Fish then
		clearFish(rig)
	end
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
		rig.Mode = nil;
		(rig :: any).Smooth = nil
		return
	end

	local clock = os.clock()
	local pose: Pose
	local m = rig.Mode
	if m == "Mining" then
		local prev = rig.Clock
		local glance = false
		if character:GetAttribute("MineClick") then
			-- strike minigame: wait at the ready, every strike (MineSwingAt) is one full swing
			-- (your own client swings at once and the server confirms a moment later: that's one swing)
			local swingAt = character:GetAttribute("MineSwingAt") or -10
			local r = rig :: any
			if r.SwingAt and swingAt > r.SwingAt and swingAt - r.SwingAt < 0.3 then
				swingAt = r.SwingAt
			else
				r.SwingAt = swingAt
			end
			local since = workspace:GetServerTimeNow() - swingAt
			rig.Clock = math.clamp(since, 0, MINE_RECOVER)
			if since < prev then
				prev = -1 -- a new swing started
			end
			glance = character:GetAttribute("MineQuality") == "Miss"
		else
			-- holding the prompt: swing again and again
			rig.Clock = (rig.Clock + dt) % MINE_CYCLE
			if rig.Clock < prev then
				prev = -1
			end
		end
		pose = sample(if glance then MINE_FRAMES_GLANCE else MINE_FRAMES, math.min(rig.Clock, MINE_RECOVER))
		local t = rig.Clock
		if t >= MINE_RECOVER - 0.01 then
			-- at the ready: breathing, re-gripping, eyes on the vein
			local b = math.sin(clock * 2.1)
			pose = table.clone(pose)
			pose.Waist = (pose.Waist :: CFrame) * A(b * 0.035, math.sin(clock * 0.9) * 0.03)
			pose.RS = (pose.RS :: CFrame) * A(b * 0.04)
			pose.LS = (pose.LS :: CFrame) * A(b * 0.04)
			pose.Neck = (pose.Neck :: CFrame) * A(-b * 0.02)
		elseif t > MINE_IMPACT and t < 0.4 then
			-- the haft shudders in the hands after the bite
			local k = math.exp(-(t - MINE_IMPACT) * 16) * math.sin((t - MINE_IMPACT) * 95) * (if glance then 0.05 else 0.09)
			pose = table.clone(pose)
			pose.RS = (pose.RS :: CFrame) * A(k)
			pose.LS = (pose.LS :: CFrame) * A(k * 0.8)
			pose.Waist = (pose.Waist :: CFrame) * A(k * 0.3)
		end
		-- v117: a PERFECT strike gets a proud little hop as the pick springs back up
		if character:GetAttribute("MineClick") and character:GetAttribute("MineQuality") == "Perfect" and t > 0.2 and t < 0.62 then
			local h = math.sin((t - 0.2) / 0.42 * math.pi)
			pose = table.clone(pose)
			pose.Root = (pose.Root or CFrame.identity) * CFrame.new(0, h * 0.32, 0)
			pose.Waist = (pose.Waist :: CFrame) * A(h * 0.25)
			pose.Neck = (pose.Neck :: CFrame) * A(-h * 0.25)
			pose.RK = (pose.RK or CFrame.identity) * A(h * 0.35)
			pose.LK = (pose.LK or CFrame.identity) * A(h * 0.35)
		end
		-- the pick bites: sparks, chips of rock and crystal, dust, a flash and a camera jolt
		if active and prev < MINE_IMPACT and rig.Clock >= MINE_IMPACT and rig.Tool then
			local tip = rig.Tool.PrimaryPart and rig.Tool.PrimaryPart:FindFirstChild("Muzzle") :: Attachment?
			local at = if tip then tip.WorldPosition else rig.Tool:GetPivot().Position
			local quality = character:GetAttribute("MineQuality")
			local oreColor = MINE_ORE_COLORS[character:GetAttribute("MineOre") or ""] or Color3.fromRGB(255, 160, 40)
			local perfect = quality == "Perfect"
			local Sfx = require(script.Parent.SfxController)
			Sfx.Fx("PickaxeHit", at, if perfect then 1.15 else 0.9, (if glance then 1.35 elseif perfect then 0.85 else 1) + math.random() * 0.1, 90)
			burst(at, Color3.fromRGB(255, 220, 140), if perfect then 12 else (if glance then 5 else 7), if perfect then 26 else 18, Enum.Material.Neon)
			if not glance then
				burst(at, oreColor, if perfect then 8 else 5, 16, Enum.Material.Glass)
				burst(at, Color3.fromRGB(95, 88, 92), 5, 11, Enum.Material.Slate)
			end
			local cam = workspace.CurrentCamera
			if cam and (cam.CFrame.Position - at).Magnitude < 120 then
				local dust = Instance.new("Part")
				dust.Shape = Enum.PartType.Ball
				dust.Anchored = true
				dust.CanCollide = false
				dust.CanQuery = false
				dust.CanTouch = false
				dust.Material = Enum.Material.SmoothPlastic
				dust.Color = Color3.fromRGB(150, 140, 135)
				dust.Transparency = 0.55
				dust.Size = Vector3.one * 1.2
				dust.CFrame = CFrame.new(at)
				dust.Parent = cam
				game:GetService("TweenService"):Create(dust, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * (if perfect then 6 else 4), Transparency = 1, CFrame = CFrame.new(at + Vector3.new(0, 1.2, 0)) }):Play()
				Debris:AddItem(dust, 0.65)
				local flash = Instance.new("PointLight")
				flash.Color = if perfect then oreColor else Color3.fromRGB(255, 200, 120)
				flash.Range = if perfect then 18 else 10
				flash.Brightness = if perfect then 4 else 2
				flash.Parent = dust
			end
			if character == Players.LocalPlayer.Character then
				require(script.Parent.CameraShake).AddTrauma(if perfect then 0.38 elseif glance then 0.12 else 0.24)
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
	elseif m == "Fishing" then
		local phase = character:GetAttribute("FishPhase")
		local ft = workspace:GetServerTimeNow() - (character:GetAttribute("FishPhaseAt") or 0)
		pose = fishPose(if type(phase) == "string" then phase else "Wait", ft, clock)
	elseif m == "Flex" then
		-- v108 show off a fish: held up high and proud, giving it a little shake; the other hand on
		-- the hip. Legs are left alone so you can walk around with it.
		local bob = math.sin(clock * 3)
		pose = {
			Waist = A(0.08, -0.12 + bob * 0.04),
			Neck = A(-0.25, 0.15),
			RS = A(2.75 + bob * 0.1, 0, -0.18), RE = A(0.2), RW = A(0, math.sin(clock * 6) * 0.35, 0),
			LS = A(0.25, 0, 0.75), LE = A(1.2), LW = A(0.3),
		}
	elseif m == "Carry" then
		-- v114: tool out, both hands on it; a little bob in step with the walk
		local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local speed = if hrp then Vector3.new(hrp.AssemblyLinearVelocity.X, 0, hrp.AssemblyLinearVelocity.Z).Magnitude else 0
		local walk = math.clamp(speed / 16, 0, 1)
		local step = math.sin(clock * (5 + walk * 5)) * walk
		local b = math.sin(clock * 1.9)
		local rod = character:GetAttribute("Equipped") == "FishingRod"
		local base = if rod then CARRY_ROD else CARRY_PICK
		pose = table.clone(base)
		pose.RS = (pose.RS :: CFrame) * A(b * 0.03 + step * 0.06, 0, 0)
		pose.Waist = (pose.Waist :: CFrame) * A(b * 0.02, step * 0.05)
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
	elseif m == "Cheer" then
		local kind = character:GetAttribute("CheerKind")
		pose = cheerPose(if type(kind) == "string" then kind else "Level", math.max(0, cheerT))
	else
		pose = {}
	end

	local w = smooth(rig.Weight)
	-- v114: every joint eases toward its target instead of snapping from key to key (no more choppy
	-- swings), quicker for the pick strike so the hit still lands hard
	local r3 = rig :: any
	r3.Smooth = r3.Smooth or {}
	local rate = if m == "Mining" then 26 elseif m == "Fishing" or m == "Carry" or m == "Flex" or m == "Cheer" then 14 else 0
	local alpha = if rate > 0 then 1 - math.exp(-dt * rate) else 1
	for name, j in rig.Joints do
		local target = pose[name]
		if target then
			local final = if w >= 1 then target else j.Transform:Lerp(target, w)
			if alpha < 1 then
				local prev = r3.Smooth[name]
				final = if prev then prev:Lerp(final, alpha) else final
			end
			r3.Smooth[name] = final
			j.Transform = final
		else
			r3.Smooth[name] = nil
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
