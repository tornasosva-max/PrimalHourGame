-- Intro/Actor (v144): the player's own avatar as the CHRONOS scientist in the intro cutscene.
-- A local copy of the character exactly as it looks in the game (scripts and held items stripped,
-- no costume added, the saved avatar is never touched) with the starter pistol on the hip.
-- The root is anchored and placed by the director every frame. ALL body movement is scripted here,
-- no animation assets and no Animator: breathing, walk and run cycles driven by the distance
-- actually travelled, named procedural poses blended on top, and a two-bone arm solver for exact
-- reaches (the lever, the holster, aiming, grabbing the rex's jaw). Joints are only ever written
-- through .Transform, so Motor6D and AnimationConstraint avatars both work.
-- Seat(): sitting or lying with the hips at a pivot frame whose +Z is where the legs point (on the
-- floor scrambling backwards, or held in the rex's jaws), so moving between those is one motion.
-- R15 joint signs: +X shoulder swings the arm forward/up, +Z right shoulder = arm out (left: -Z),
-- +X root/waist leans back, +X neck looks up, +Y neck turns left, +X hip = leg forward, knees bend -X.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)

local Actor = {}
Actor.__index = Actor

export type Actor = typeof(setmetatable({} :: { [string]: any }, Actor))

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
local JOINT_NAMES = { "Root", "Waist", "Neck", "RS", "LS", "RE", "LE", "RW", "LW", "RH", "LH", "RK", "LK" }

local function A(x: number, y: number?, z: number?): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y or 0), math.rad(z or 0))
end

local I = CFrame.identity
local sin, cos, max, min, abs = math.sin, math.cos, math.max, math.min, math.abs

-- a joint's two frames (Part1 = Part0 * C0 * Transform * C1:Inverse()), read-only
local function jointFrames(j: Instance): (CFrame, CFrame)
	if j:IsA("Motor6D") then
		return j.C0, j.C1
	end
	local a0 = (j :: any).Attachment0 :: Attachment?
	local a1 = (j :: any).Attachment1 :: Attachment?
	return if a0 then a0.CFrame else I, if a1 then a1.CFrame else I
end

-- Locomotion (scripted cycles) ---------------------------------------------------------------------

local function idlePose(t: number): { [string]: CFrame }
	local b = sin(t * 1.8) -- breathing
	local sway = sin(t * 0.45)
	return {
		Root = A(0, 0, 0.7 * sway),
		Waist = A(1.4 * b, 1.2 * sway, 0),
		Neck = A(-1 * b, -0.8 * sway, 0),
		RS = A(1.6 * b, 0, 3),
		LS = A(1.6 * b, 0, -3),
		RE = A(7),
		LE = A(7),
		RW = I,
		LW = I,
		RH = A(0, 0, 1),
		LH = A(0, 0, -1),
		RK = A(-2),
		LK = A(-2),
	}
end

-- walk cycle: ph advances by pi per step; k = stride size 0..1
local function walkPose(ph: number, k: number): { [string]: CFrame }
	local s, c = sin(ph), cos(ph)
	local hip = 20 + 12 * k
	local arm = 16 + 12 * k
	return {
		Root = A(0, 0, 0),
		Waist = A(-2, -6 * s, 0),
		Neck = A(1, 5 * s, 0),
		RS = A(-arm * s, 0, 4),
		LS = A(arm * s, 0, -4),
		RE = A(12 + 16 * max(0, -s)),
		LE = A(12 + 16 * max(0, s)),
		RW = I,
		LW = I,
		RH = A(hip * s),
		LH = A(-hip * s),
		RK = A(-(6 + 44 * max(0, c) ^ 1.4)),
		LK = A(-(6 + 44 * max(0, -c) ^ 1.4)),
	}
end

local function runPose(ph: number, k: number): { [string]: CFrame }
	local s, c = sin(ph), cos(ph)
	local hip = 36 + 12 * k
	local arm = 44 + 14 * k
	return {
		Root = A(-6, 0, 0),
		Waist = A(-9, -10 * s, 0),
		Neck = A(10, 8 * s, 0),
		RS = A(-arm * s, 0, 7),
		LS = A(arm * s, 0, -7),
		RE = A(82 + 12 * s),
		LE = A(82 - 12 * s),
		RW = I,
		LW = I,
		RH = A(hip * s + 6),
		LH = A(-hip * s + 6),
		RK = A(-(16 + 86 * max(0, c) ^ 1.2)),
		LK = A(-(16 + 86 * max(0, -c) ^ 1.2)),
	}
end

local function fallPose(t: number): { [string]: CFrame }
	local s = sin(t * 11)
	return {
		Root = I,
		Waist = A(4),
		Neck = A(8),
		RS = A(40 + 25 * s, 0, 38),
		LS = A(40 - 25 * s, 0, -38),
		RE = A(30),
		LE = A(30),
		RW = I,
		LW = I,
		RH = A(20 + 18 * s),
		LH = A(10 - 18 * s),
		RK = A(-35),
		LK = A(-30),
	}
end

-- Poses (blended over the locomotion; each reads its own clock t and the actor) -----------------

local POSES: { [string]: (number, any) -> { [string]: CFrame } } = {
	Shield = function(t)
		local s = sin(t * 20) * 2
		return {
			Root = A(6),
			Waist = A(-12),
			Neck = A(-24 + s),
			RS = A(115, 0, -28),
			RE = A(95),
			LS = A(115, 0, 28),
			LE = A(95),
			RH = A(18),
			RK = A(-30),
			LH = A(8),
			LK = A(-24),
		}
	end,
	Look = function(t)
		return { Neck = A(6, 38 * sin(t * 1.2)), Waist = A(0, 14 * sin(t * 1.2 - 0.5)) }
	end,
	-- a quick look over the right shoulder toward something behind
	LookBack = function(t)
		local k = min(1, t * 3)
		return { Neck = A(4, -55 * k), Waist = A(-2, -25 * k), RS = A(-8, 0, 10), LS = A(10, 0, -8) }
	end,
	Fright = function(t)
		local s = sin(t * 31) * 1.5
		return {
			Root = A(14),
			Waist = A(6 + s),
			Neck = A(-4),
			RS = A(75, 0, 24),
			RE = A(72 + s),
			LS = A(75, 0, -24),
			LE = A(72 - s),
			RH = A(-12),
			RK = A(-18),
			LH = A(22),
			LK = A(-26),
		}
	end,
	Recoil = function(_t)
		return {
			Root = A(18),
			Waist = A(8),
			Neck = A(10),
			RS = A(80, 0, 30),
			RE = A(40),
			LS = A(80, 0, -30),
			LE = A(40),
			RH = A(25),
			RK = A(-20),
			LH = A(-5),
			LK = A(-10),
		}
	end,
	Stumble = function(_t)
		return {
			Root = A(-25, 0, 6),
			Waist = A(-10),
			Neck = A(16),
			RS = A(40, 0, 70),
			LS = A(30, 0, -80),
			RE = A(30),
			LE = A(20),
			RH = A(35),
			RK = A(-50),
			LH = A(-20),
			LK = A(-20),
		}
	end,
	Kneel = function(t)
		local b = sin(t * 5.5) * 4
		return {
			Root = A(-28),
			Waist = A(-12 + b),
			Neck = A(30),
			RS = A(52, 0, 8),
			RE = A(26),
			LS = A(52, 0, -8),
			LE = A(26),
			RH = A(72),
			RK = A(-96),
			LH = A(-8),
			LK = A(-100),
		}
	end,
	Pant = function(t)
		local b = sin(t * 5.5) * 4
		return {
			Root = A(-26),
			Waist = A(-10 + b),
			Neck = A(30),
			RS = A(42, 0, 10),
			RE = A(32),
			LS = A(42, 0, -10),
			LE = A(32),
			RH = A(40),
			RK = A(-50),
			LH = A(40),
			LK = A(-50),
		}
	end,
	Draw = function(_t)
		return { RS = A(-12, 0, 14), RE = A(34), RW = A(0) }
	end,
	-- sitting on the floor, leaning back on the hands, legs paddling: scrambling backwards
	-- (Seat() sets the torso; the hips bend by the seat angle so the legs point along the seat)
	Scoot = function(t, a)
		local s = sin(t * 7) * a.Paddle
		local sit = a.Sit
		return {
			Root = I,
			Waist = A(-6),
			Neck = A(-sit * 0.35 + 6),
			RS = A(-42 + 12 * s, 0, 18),
			RE = A(6),
			LS = A(-42 - 12 * s, 0, -18),
			LE = A(6),
			RH = A(sit + 16 + 20 * s, 0, 6),
			RK = A(-38 - 30 * s),
			LH = A(sit + 16 - 20 * s, 0, -6),
			LK = A(-38 + 30 * s),
		}
	end,
	-- the body straight-ish along a Seat() pivot (legs along it, hips bent by a.Sit): leaping,
	-- held in the jaws by the legs, hanging, dragged. a.HeldArms: 0 = arms reaching past the head,
	-- clawing and flailing; 1 = arms braced in front (sitting up in the jaws, ready to draw).
	-- a.Kick = how much the legs kick (0 when they are clamped in the jaws).
	Held = function(t, a)
		local sit = a.Sit
		local braced = a.HeldArms
		local reach = 1 - braced
		local f1, f2 = sin(t * 9), sin(t * 8 + 1.7)
		local kick = sin(t * 10) * 9 * a.Kick
		return {
			Root = I,
			Waist = A(-6 * reach + 5 * reach * sin(t * 5) - 4 * braced, 6 * reach * sin(t * 3.3)),
			Neck = A(26 * reach - 8 * braced, 12 * reach * sin(t * 2.6)),
			RS = A(158 * reach + 40 * braced + 16 * f1 * reach, 0, 16 * reach + 14 * braced),
			RE = A(16 * reach + 40 * braced + 14 * max(0, f2) * reach),
			LS = A(158 * reach + 60 * braced - 16 * f1 * reach, 0, -16 * reach - 20 * braced),
			LE = A(16 * reach + 46 * braced + 14 * max(0, -f2) * reach),
			RH = A(sit + kick, 0, 3),
			LH = A(sit - kick, 0, -3),
			RK = A(-5 - abs(kick) * 0.8),
			LK = A(-5 - abs(kick) * 0.5),
		}
	end,
	CrawlBack = function(t)
		local s = sin(t * 6.5)
		return {
			Neck = A(-22),
			Waist = A(-8),
			RH = A(72 + 22 * s, 0, 8),
			RK = A(-42 - 32 * s),
			LH = A(72 - 22 * s, 0, -8),
			LK = A(-42 + 32 * s),
			RS = A(-48 + 10 * s, 0, 16),
			RE = A(0),
			LS = A(-48 - 10 * s, 0, -16),
			LE = A(0),
		}
	end,
	Lie = function(t)
		local s = sin(t * 2) * 3
		return {
			Neck = A(-10 + s),
			RS = A(18, 0, 42),
			LS = A(18, 0, -42),
			RE = A(10),
			LE = A(10),
			RH = A(8, 0, 10),
			LH = A(12, 0, -10),
			RK = A(-10),
			LK = A(-25),
		}
	end,
	Dive = function(_t)
		return {
			RS = A(172, 0, 8),
			LS = A(172, 0, -8),
			RE = A(0),
			LE = A(0),
			Neck = A(22),
			RH = A(-15),
			LH = A(-10),
			RK = A(-12),
			LK = A(-20),
		}
	end,
	Tumble = function(_t)
		return {
			Root = A(-20),
			Waist = A(-25),
			Neck = A(-30),
			RH = A(100),
			RK = A(-120),
			LH = A(100),
			LK = A(-120),
			RS = A(70, 0, -20),
			RE = A(80),
			LS = A(70, 0, 20),
			LE = A(80),
		}
	end,
	Fall = function(t)
		return {
			RS = A(140 + 20 * sin(t * 12), 0, 40),
			LS = A(140 + 20 * sin(t * 12 + 1), 0, -40),
			RE = A(20),
			LE = A(20),
			RH = A(30 * sin(t * 10)),
			LH = A(-30 * sin(t * 10)),
			RK = A(-40),
			LK = A(-40),
			Neck = A(-10),
		}
	end,
	Reach = function(_t)
		return { LS = A(95, 0, -6), LE = A(10), Waist = A(-5, 10) }
	end,
	Pull = function(_t)
		return { Root = A(6), Waist = A(-4, -14), LS = A(12, 0, -10), LE = A(20), Neck = A(-14, -8) }
	end,
	-- aiming from the jaws: steady the gun hand with the other one, chin down along the arm
	Aim = function(_t)
		return { Neck = A(-6, 10), Waist = A(4, -8), LS = A(70, 0, 22), LE = A(60) }
	end,
	Brace = function(t)
		local s = sin(t * 14) * 2
		return {
			Root = A(-8),
			Waist = A(-6 + s),
			Neck = A(8),
			RH = A(30),
			RK = A(-40),
			LH = A(-10),
			LK = A(-20),
		}
	end,
}

-- Build --------------------------------------------------------------------------------------------

local KEEP = {
	BasePart = true,
	Accessory = true,
	Humanoid = true,
	Animator = true,
	Motor6D = true,
	AnimationConstraint = true,
	BallSocketConstraint = true,
	Weld = true,
	WeldConstraint = true,
	Attachment = true,
	Decal = true,
	Shirt = true,
	Pants = true,
	ShirtGraphic = true,
	BodyColors = true,
	SpecialMesh = true,
	WrapLayer = true,
	WrapTarget = true,
	SurfaceAppearance = true,
	NumberValue = true,
	StringValue = true,
	Vector3Value = true,
	HumanoidDescription = true,
	FaceControls = true,
}

local function keep(d: Instance): boolean
	for class in KEEP do
		if d:IsA(class) then
			return true
		end
	end
	return false
end

-- the avatar's clothes and accessories arrive a moment after the character: wait for them
local function waitForAppearance(player: Player, timeout: number)
	local ok, loaded = pcall(function()
		return player:HasAppearanceLoaded()
	end)
	if ok and loaded then
		return
	end
	local done = false
	local conn = player.CharacterAppearanceLoaded:Connect(function()
		done = true
	end)
	local t0 = os.clock()
	while not done and os.clock() - t0 < timeout do
		local ok2, now = pcall(function()
			return player:HasAppearanceLoaded()
		end)
		if ok2 and now then
			break
		end
		task.wait(0.1)
	end
	conn:Disconnect()
end

function Actor.new(player: Player, parent: Instance): Actor?
	waitForAppearance(player, 6)
	local character = player.Character
	local clone: Model? = nil
	if character then
		local was = character.Archivable
		character.Archivable = true
		local ok, c = pcall(function()
			return character:Clone()
		end)
		character.Archivable = was
		if ok then
			clone = c
		end
	end
	if not clone then
		local ok, c = pcall(function()
			return Players:CreateHumanoidModelFromUserIdAsync(player.UserId)
		end)
		if ok then
			clone = c
		end
	end
	if not clone then
		return nil
	end
	local self = setmetatable({}, Actor) :: any
	local model = clone :: Model
	model.Name = "IntroActor"
	-- strip everything that is not body, clothes or accessories (scripts, the game's held item...)
	for _, d in model:GetDescendants() do
		if d.Parent and not keep(d) then
			d:Destroy()
		end
	end
	local held = model:FindFirstChild("HeldItem")
	if held then
		held:Destroy()
	end
	for _, d in model:GetDescendants() do
		if d:IsA("Accessory") and not d:FindFirstChild("Handle") then
			d:Destroy()
		end
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	local hrp = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or not hrp then
		model:Destroy()
		return nil
	end
	self.Model = model
	self.Humanoid = hum
	self.HRP = hrp
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.NameDisplayDistance = 0
	hum.HealthDisplayDistance = 0
	hum.BreakJointsOnDeath = false
	hum.EvaluateStateMachine = false
	hum.RequiresNeck = false
	self.HipOffset = hum.HipHeight + hrp.Size.Y / 2
	if hum.RigType == Enum.HumanoidRigType.R6 then
		self.HipOffset = 3
	end
	self.Parts = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = d == hrp
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			if d ~= hrp then
				table.insert(self.Parts, d)
			end
			d.LocalTransparencyModifier = 0
		end
	end
	hrp.Transparency = 1

	-- the joints (Motor6D, or AnimationConstraint on upgraded R15 avatars): found by class, and only
	-- ever driven through .Transform
	self.Joints = {}
	self.JC0 = {}
	self.JC1 = {}
	for name, path in JOINTS do
		local part = model:FindFirstChild(path[1])
		local j = part and part:FindFirstChild(path[2])
		if j and (j:IsA("Motor6D") or j:IsA("AnimationConstraint")) then
			self.Joints[name] = j
			self.JC0[name], self.JC1[name] = jointFrames(j)
			j.Transform = I
		end
	end
	-- the hip pivot in root space (between the hip joints, rest pose), for Seat()
	self.HipPivot = Vector3.new(0, -1, 0)
	local C0, C1 = self.JC0, self.JC1
	if C0.Root and C0.RH and C0.LH then
		local lower = C0.Root * C1.Root:Inverse()
		local pr = (lower * C0.RH).Position
		local pl = (lower * C0.LH).Position
		self.HipPivot = Vector3.new(0, (pr.Y + pl.Y) / 2, (pr.Z + pl.Z) / 2)
	end
	-- the grip point of each hand (IK reaches with it)
	self.Grip = {}
	for _, side in { "Right", "Left" } do
		local hand = model:FindFirstChild(side .. "Hand")
		local att = hand and hand:FindFirstChild(side .. "GripAttachment")
		self.Grip[side] = if att and att:IsA("Attachment") then att.CFrame else I
	end

	self.CF = CFrame.new(0, 3000, 0) -- parked out of sight until the director places it
	self.Move = "Idle"
	self.MoveSpeed = 0
	self.Visible = true
	self.Clip = nil
	self.Poses = {}
	self.IKs = {}
	self.Steps = false
	self.Sit = 60
	self.Paddle = 1
	self.HeldArms = 0
	self.Kick = 1
	self._t = 0
	self._phase = 0
	self._speed = 0
	self._last = nil
	self._footIndex = 0
	self._w = { Idle = 1, Walk = 0, Run = 0, Fall = 0 }
	self._shown = {}

	self:_pistol()

	-- no Animator: nothing but the script below ever moves this body
	for _, d in model:GetDescendants() do
		if d:IsA("Animator") then
			d:Destroy()
		end
	end
	model.Parent = parent
	self:Step(0)
	self:ApplyPoses()
	return self
end

-- The pistol (story prop: the starter pistol, worn on the right hip) -------------------------------

function Actor._pistol(self: Actor)
	local m = self.Model
	local lt = m:FindFirstChild("LowerTorso") :: BasePart?
	local hand = m:FindFirstChild("RightHand") :: BasePart?
	if not lt or not hand then
		return
	end
	local s = lt.Size
	self.HolsterCF = CFrame.new(s.X / 2 + 0.18, -0.3, 0.05) * CFrame.Angles(math.rad(-90), 0, 0)
	self.GripCF = CFrame.new(0, -0.35, 0) * CFrame.Angles(math.rad(-90), 0, 0)
	local gun: Model? = nil
	local ok, built = pcall(function()
		local ItemModels = require(ReplicatedStorage.Shared.Modules.ItemModels)
		return ItemModels.Build("BambooPopper")
	end)
	if ok and typeof(built) == "Instance" and built:IsA("Model") and built.PrimaryPart then
		gun = built
	else
		local g = Instance.new("Model")
		local handle = Instance.new("Part")
		handle.Name = "Handle"
		handle.Size = Vector3.new(0.3, 0.7, 0.4)
		handle.Color = Color3.fromRGB(60, 60, 66)
		handle.Parent = g
		local barrel = Instance.new("Part")
		barrel.Size = Vector3.new(0.28, 0.3, 1.2)
		barrel.Color = Color3.fromRGB(120, 160, 90)
		barrel.CFrame = CFrame.new(0, 0.3, -0.45)
		barrel.Parent = g
		local w = Instance.new("WeldConstraint")
		w.Part0 = handle
		w.Part1 = barrel
		w.Parent = barrel
		local muzzle = Instance.new("Attachment")
		muzzle.Name = "Muzzle"
		muzzle.Position = Vector3.new(0, 0.3, -1.05)
		muzzle.Parent = handle
		g.PrimaryPart = handle
		gun = g
	end
	if not gun then
		return
	end
	for _, d in gun:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			table.insert(self.Parts, d)
		elseif d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Light") then
			d:Destroy()
		end
	end
	local handle = gun.PrimaryPart :: BasePart
	gun.Name = "IntroPistol"
	gun:PivotTo(lt.CFrame * self.HolsterCF)
	local weld = Instance.new("Weld")
	weld.Name = "GunWeld"
	weld.Part0 = lt
	weld.Part1 = handle
	weld.C0 = self.HolsterCF
	weld.Parent = handle
	gun.Parent = m
	self.Gun = gun
	self.GunWeld = weld
	self.Muzzle = gun:FindFirstChild("Muzzle", true)
end

-- true = in the right hand, false = back on the hip
function Actor.Draw(self: Actor, inHand: boolean)
	local m = self.Model
	if not self.GunWeld then
		return
	end
	if inHand then
		self.GunWeld.Part0 = m:FindFirstChild("RightHand")
		self.GunWeld.C0 = self.GripCF
	else
		self.GunWeld.Part0 = m:FindFirstChild("LowerTorso")
		self.GunWeld.C0 = self.HolsterCF
	end
end

function Actor.InHand(self: Actor): boolean
	local w = self.GunWeld
	return w ~= nil and w.Part0 ~= nil and w.Part0.Name == "RightHand"
end

-- where the holstered pistol sits (world)
function Actor.HolsterPos(self: Actor): Vector3
	local lt = self.Model:FindFirstChild("LowerTorso") :: BasePart?
	if lt and self.HolsterCF then
		return (lt.CFrame * self.HolsterCF).Position
	end
	return (self.CF * CFrame.new(1.1, -1.1, -0.2)).Position
end

function Actor.MuzzlePos(self: Actor): Vector3?
	local mz = self.Muzzle
	if mz and mz:IsA("Attachment") then
		return mz.WorldPosition
	end
	local hand = self.Model:FindFirstChild("RightHand") :: BasePart?
	return hand and hand.Position
end

-- Control --------------------------------------------------------------------------------------------

-- fade a pose toward weight `w` (rate = weight per second)
function Actor.Pose(self: Actor, name: string, w: number, rate: number?)
	local p = self.Poses[name]
	if not p then
		p = { W = 0, Target = 0, Rate = 6, T0 = self._t }
		self.Poses[name] = p
	end
	if w > 0 and p.Target <= 0 and p.W <= 0.001 then
		p.T0 = self._t
	end
	p.Target = w
	p.Rate = rate or 6
end

function Actor.ClearPoses(self: Actor, rate: number?)
	for name in self.Poses do
		self:Pose(name, 0, rate)
	end
end

-- reach an arm's grip point to a world point (weight 0 releases it). Solved by script every frame
-- in ApplyPoses (two-bone: shoulder swing + elbow bend, elbow pointed at `pole`, default down/out).
function Actor.IK(self: Actor, side: string, target: Vector3?, weight: number, pole: Vector3?)
	local ik = self.IKs[side]
	if not ik then
		ik = { Target = nil, W = 0, Pole = nil }
		self.IKs[side] = ik
	end
	if target then
		ik.Target = target
	end
	ik.W = math.clamp(weight, 0, 1)
	ik.Pole = pole
end

local ARM = {
	Right = { "RS", "RE", "RW", 1 },
	Left = { "LS", "LE", "LW", -1 },
}

-- shoulder and elbow transforms that put the grip on `target`; `posed` holds this frame's
-- Root and Waist transforms (the torso is worked out from them, not read back from the parts)
function Actor._solveArm(self: Actor, side: string, posed: { [string]: CFrame }, target: Vector3, pole: Vector3?): (CFrame?, CFrame?)
	local names = ARM[side]
	local C0, C1 = self.JC0, self.JC1
	local s, e, w = names[1], names[2], names[3]
	if not (C0[s] and C0[e] and C0[w] and C0.Root and C0.Waist) then
		return nil, nil
	end
	local lower = self.HRP.CFrame * C0.Root * (posed.Root or I) * C1.Root:Inverse()
	local upper = lower * C0.Waist * (posed.Waist or I) * C1.Waist:Inverse()
	local frame = upper * C0[s]
	local toElbow = C1[s]:Inverse() * C0[e]
	local fromElbow = C1[e]:Inverse() * C0[w] * C1[w]:Inverse() * self.Grip[side]
	local function handAt(bend: number): Vector3
		return (toElbow * CFrame.Angles(bend, 0, 0) * fromElbow).Position
	end
	local tgt = frame:PointToObjectSpace(target)
	local reachMax = handAt(0).Magnitude
	local reachMin = handAt(math.rad(150)).Magnitude
	local dist = math.clamp(tgt.Magnitude, reachMin + 0.01, reachMax - 0.01)
	local lo, hi = 0, math.rad(150)
	for _ = 1, 14 do
		local mid = (lo + hi) / 2
		if handAt(mid).Magnitude > dist then
			lo = mid
		else
			hi = mid
		end
	end
	local bend = (lo + hi) / 2
	local hand = handAt(bend)
	if hand.Magnitude < 1e-4 or tgt.Magnitude < 1e-4 then
		return nil, nil
	end
	local a, b = hand.Unit, tgt.Unit
	local axis = a:Cross(b)
	local swing = I
	if axis.Magnitude > 1e-6 then
		swing = CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(a:Dot(b), -1, 1)))
	end
	-- twist about the shoulder->target line so the elbow points at the pole
	local poleW = pole or (self.CF * CFrame.new(names[4] * 2.5, -2, 1.5)).Position
	local elbow = swing * toElbow.Position
	local poleL = frame:PointToObjectSpace(poleW)
	local ep = elbow - b * elbow:Dot(b)
	local pp = poleL - b * poleL:Dot(b)
	local twist = I
	if ep.Magnitude > 1e-4 and pp.Magnitude > 1e-4 then
		twist = CFrame.fromAxisAngle(b, math.atan2(ep:Cross(pp):Dot(b), ep:Dot(pp)))
	end
	return twist * swing, CFrame.Angles(bend, 0, 0)
end

function Actor.Hand(self: Actor, side: string): Vector3
	local hand = self.Model:FindFirstChild(side .. "Hand") :: BasePart?
	return if hand then hand.Position else self.CF.Position
end

function Actor.Head(self: Actor): Vector3
	local head = self.Model:FindFirstChild("Head") :: BasePart?
	return if head then head.Position else self.CF.Position + Vector3.new(0, 1.5, 0)
end

-- root CFrame standing on `ground` (world point) facing yaw
function Actor.Stand(self: Actor, ground: Vector3, yaw: number, lift: number?): CFrame
	return CFrame.new(ground + Vector3.new(0, self.HipOffset + (lift or 0), 0)) * CFrame.fromEulerAnglesYXZ(0, yaw, 0)
end

-- Sit / lie with the hips at `pivot`: the legs point along pivot +Z, pivot +Y is "up" for the
-- torso. sit = degrees the torso is raised from lying flat on its back (0) to upright (90).
-- Pair it with the Scoot or Held pose (their hips bend by the same angle).
function Actor.Seat(self: Actor, pivot: CFrame, sit: number)
	self.Sit = sit
	self.CF = self:SeatCF(pivot, sit)
	self.Move = "None"
end

-- the root CFrame Seat() would give (without moving anything)
function Actor.SeatCF(self: Actor, pivot: CFrame, sit: number): CFrame
	-- lying flat: head toward pivot -Z, face toward pivot +Y
	local lying = CFrame.fromMatrix(Vector3.zero, Vector3.new(-1, 0, 0), Vector3.new(0, 0, -1), Vector3.new(0, -1, 0))
	return pivot * lying * CFrame.Angles(-math.rad(sit), 0, 0) * CFrame.new(-self.HipPivot)
end

-- the Seat() pivot (sit 0) of a straight body at root CFrame `cf` (standing: legs down, face front)
function Actor.PivotFromCF(self: Actor, cf: CFrame): CFrame
	local lying = CFrame.fromMatrix(Vector3.zero, Vector3.new(-1, 0, 0), Vector3.new(0, 0, -1), Vector3.new(0, -1, 0))
	return cf * CFrame.new(self.HipPivot) * lying:Inverse()
end

-- the seat pivot for sitting on the ground at `ground` (world point), legs toward `toward`
function Actor.FloorPivot(self: Actor, ground: Vector3, toward: Vector3, lift: number?): CFrame
	local flat = Vector3.new(toward.X - ground.X, 0, toward.Z - ground.Z)
	flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, 1)
	local hipUp = 0.55 + (lift or 0) -- the seat bones above the floor
	return CFrame.lookAt(ground + Vector3.new(0, hipUp, 0), ground + Vector3.new(0, hipUp, 0) - flat)
end

-- Per frame ----------------------------------------------------------------------------------------

function Actor.Step(self: Actor, dt: number)
	self._t += dt
	-- distance travelled drives the stride (feet keep pace with the ground)
	local pos = self.CF.Position
	local d = 0
	local dir = 1
	if self._last then
		local flat = Vector3.new(pos.X - self._last.X, 0, pos.Z - self._last.Z)
		d = flat.Magnitude
		if d > 8 then
			d = 0 -- a cut / teleport, not a step
		elseif d > 1e-4 and flat:Dot(self.CF.LookVector) < -0.3 * d then
			dir = -1 -- backing away: the stride runs backwards
		end
	end
	self._last = pos
	if dt > 0 then
		self._speed += (d / dt - self._speed) * min(1, dt * 8)
	end
	local move = self.Move
	local moving = move == "Walk" or move == "Run"
	if moving then
		local stepLen = if move == "Run" then math.clamp(self._speed * 0.3, 3, 6) else math.clamp(self._speed * 0.45, 1.5, 3.4)
		local before = self._phase
		self._phase += dir * d / stepLen * math.pi
		-- footstep on each heel strike (the leg fully forward)
		local strike = math.floor((self._phase - math.pi / 2) / math.pi)
		local was = math.floor((before - math.pi / 2) / math.pi)
		if strike ~= was and self.Steps then
			Kit.Play("Step", { Vol = if move == "Run" then 0.9 else 0.55, Pitch = 0.9 + math.random() * 0.2 })
		end
	end
	-- locomotion weights
	for name, w in self._w do
		local target = if move == name then 1 else 0
		self._w[name] = w + (target - w) * min(1, dt * 7)
	end
	-- pose weights
	for _, p in self.Poses do
		local diff = p.Target - p.W
		local stepW = p.Rate * dt
		p.W = if abs(diff) <= stepW then p.Target else p.W + math.sign(diff) * stepW
	end
	-- the body bobs with the stride
	local walkK = self._w.Walk
	local runK = self._w.Run
	local s = sin(self._phase)
	local bob = walkK * (0.05 - 0.12 * abs(s)) + runK * (0.1 - 0.22 * abs(s))
	self.HRP.CFrame = self.CF * CFrame.new(0, bob, 0)
	-- visibility / portal clipping
	local clip = self.Clip
	for _, p in self.Parts do
		local hide = not self.Visible
		if not hide and clip then
			hide = (p.Position - clip[1]):Dot(clip[2]) > 0
		end
		local v = if hide then 1 else 0
		if self._shown[p] ~= v then
			self._shown[p] = v
			p.LocalTransparencyModifier = v
		end
	end
end

-- writes every joint: scripted locomotion, the active poses on top, then the IK arms
function Actor.ApplyPoses(self: Actor)
	local t = self._t
	local w = self._w
	local speedK = math.clamp(self._speed / 14, 0, 1)
	local layers = { { idlePose(t), w.Idle + (if self.Move == "None" then 1 else 0) } }
	if w.Walk > 0.001 then
		table.insert(layers, { walkPose(self._phase, speedK), w.Walk })
	end
	if w.Run > 0.001 then
		table.insert(layers, { runPose(self._phase, speedK), w.Run })
	end
	if w.Fall > 0.001 then
		table.insert(layers, { fallPose(t), w.Fall })
	end
	local active = {}
	for name, p in self.Poses do
		if p.W > 0.001 and POSES[name] then
			table.insert(active, { Pose = POSES[name](t - p.T0, self), W = min(p.W, 1) })
		end
	end
	local posed: { [string]: CFrame } = {}
	for _, name in JOINT_NAMES do
		-- normalised blend of the locomotion layers
		local cf = I
		local acc = 0
		for _, layer in layers do
			local lw = layer[2]
			if lw > 0.001 then
				acc += lw
				cf = cf:Lerp(layer[1][name] or I, lw / acc)
			end
		end
		for _, a in active do
			local target = a.Pose[name]
			if target then
				cf = cf:Lerp(target, a.W)
			end
		end
		posed[name] = cf
	end
	-- arms reaching for exact points (lever, holster, aim, the rex's jaw)
	for side, ik in self.IKs do
		if ik.W > 0.001 and ik.Target then
			local ok, sh, el = pcall(self._solveArm, self, side, posed, ik.Target, ik.Pole)
			if ok and sh and el then
				local names = ARM[side]
				posed[names[1]] = posed[names[1]]:Lerp(sh, ik.W)
				posed[names[2]] = posed[names[2]]:Lerp(el, ik.W)
				posed[names[3]] = posed[names[3]]:Lerp(I, ik.W)
			end
		end
	end
	for name, cf in posed do
		local j = self.Joints[name]
		if j then
			j.Transform = cf
		end
	end
end

function Actor.Destroy(self: Actor)
	self.Model:Destroy()
end

return Actor
