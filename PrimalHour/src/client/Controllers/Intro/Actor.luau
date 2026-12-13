-- Intro/Actor (v144): the player's own avatar as the CHRONOS scientist in the intro cutscene.
-- A local copy of the character (scripts and held items stripped) dressed in a lab coat and
-- goggles, with the starter pistol in a hip holster. The root is anchored and placed by the
-- director every frame; walk/run/idle use the avatar's own animations, and procedural poses are
-- blended over them after the Animator runs (PreSimulation), joint by joint. Arms that must touch
-- something exact (the lever knob, aiming) use an IKControl instead.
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
local ARM_JOINTS = { Right = { RS = true, RE = true, RW = true }, Left = { LS = true, LE = true, LW = true } }

local function A(x: number, y: number?, z: number?): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y or 0), math.rad(z or 0))
end

-- poses: function(t) -> { joint = transform }
local POSES: { [string]: (number) -> { [string]: CFrame } } = {
	Shield = function(t)
		local s = math.sin(t * 20) * 2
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
		return { Neck = A(6, 38 * math.sin(t * 1.2)), Waist = A(0, 14 * math.sin(t * 1.2 - 0.5)) }
	end,
	Fright = function(t)
		local s = math.sin(t * 31) * 1.5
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
		local b = math.sin(t * 5.5) * 4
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
		local b = math.sin(t * 5.5) * 4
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
	Dangle = function(t)
		local k = math.sin(t * 8)
		return {
			Root = A(-6),
			Neck = A(-12),
			RS = A(150 + 14 * math.sin(t * 9), 0, 14),
			RE = A(40),
			LS = A(150 + 14 * math.sin(t * 9 + 2), 0, -14),
			LE = A(40),
			RH = A(26 * k),
			RK = A(-28 - 22 * math.sin(t * 8 + 1)),
			LH = A(-26 * k),
			LK = A(-28 - 22 * math.sin(t * 8 + 2.4)),
		}
	end,
	Draw = function(_t)
		return { RS = A(-12, 0, 14), RE = A(34), RW = A(0) }
	end,
	CrawlBack = function(t)
		local s = math.sin(t * 6.5)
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
		local s = math.sin(t * 2) * 3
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
			RS = A(140 + 20 * math.sin(t * 12), 0, 40),
			LS = A(140 + 20 * math.sin(t * 12 + 1), 0, -40),
			RE = A(20),
			LE = A(20),
			RH = A(30 * math.sin(t * 10)),
			LH = A(-30 * math.sin(t * 10)),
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
	Aim = function(_t)
		return { Neck = A(30), Waist = A(8), LS = A(60, 0, -30), LE = A(70) }
	end,
	Brace = function(t)
		local s = math.sin(t * 14) * 2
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

local function anims(character: Model): { [string]: string }
	local ids = {
		Idle = "rbxassetid://507766388",
		Walk = "rbxassetid://507777826",
		Run = "rbxassetid://507767714",
		Fall = "rbxassetid://507767968",
	}
	local animate = character:FindFirstChild("Animate")
	if animate then
		local function read(folder: string, name: string): string?
			local f = animate:FindFirstChild(folder)
			local a = f and (f:FindFirstChild(name) or f:FindFirstChildWhichIsA("Animation"))
			if a and a:IsA("Animation") and a.AnimationId ~= "" then
				return a.AnimationId
			end
			return nil
		end
		ids.Idle = read("idle", "Animation1") or ids.Idle
		ids.Walk = read("walk", "WalkAnim") or ids.Walk
		ids.Run = read("run", "RunAnim") or ids.Run
		ids.Fall = read("fall", "FallAnim") or ids.Fall
	end
	return ids
end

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

function Actor.new(player: Player, parent: Instance): Actor?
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
	local ids = anims(character or model)
	-- strip everything that is not body, clothes or accessories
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

	self.Joints = {}
	for name, path in JOINTS do
		local part = model:FindFirstChild(path[1])
		local j = part and part:FindFirstChild(path[2])
		if j and (j:IsA("Motor6D") or j:IsA("AnimationConstraint")) then
			self.Joints[name] = j
		end
	end

	self.CF = CFrame.new(0, 3000, 0) -- parked out of sight until the director places it
	self.Move = "Idle"
	self.MoveSpeed = 0
	self.Visible = true
	self.Clip = nil
	self.Poses = {}
	self.Weights = {}
	self.IKs = {}
	self.Steps = false
	self._stepDist = 0
	self._last = nil
	self._t = 0
	self._written = {}
	self._base = {}
	self._shown = {}

	self:_dress()
	self:_pistol()

	-- animations
	local animator = hum:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = hum
	end
	self.Animator = animator
	self.Tracks = {}
	model.Parent = parent
	for name, id in ids do
		local anim = Instance.new("Animation")
		anim.AnimationId = id
		local ok, track = pcall(function()
			return (animator :: Animator):LoadAnimation(anim)
		end)
		if ok and track then
			track.Looped = true
			track.Priority = Enum.AnimationPriority.Core
			track:Play(0, if name == "Idle" then 1 else 0.001, 1)
			self.Tracks[name] = track
			self.Weights[name] = if name == "Idle" then 1 else 0
		end
	end
	self:Step(0)
	return self
end

-- Wardrobe ----------------------------------------------------------------------------------------------

local COAT = Color3.fromRGB(238, 240, 244)
local COAT_SHADE = Color3.fromRGB(206, 210, 218)
local ORANGE = Color3.fromRGB(236, 120, 40)

function Actor._attach(self: Actor, body: BasePart?, offset: CFrame, size: Vector3, color: Color3, name: string, material: Enum.Material?): Part?
	if not body then
		return nil
	end
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Anchored = false
	p.CastShadow = true
	p.CFrame = body.CFrame * offset
	local w = Instance.new("Weld")
	w.Part0 = body
	w.Part1 = p
	w.C0 = offset
	w.Parent = p
	p.Parent = self.Model
	table.insert(self.Parts, p)
	return p
end

function Actor._dress(self: Actor)
	local m = self.Model
	local V = Vector3.new
	local ut = m:FindFirstChild("UpperTorso") :: BasePart?
	local lt = m:FindFirstChild("LowerTorso") :: BasePart?
	if ut then
		local s = ut.Size
		local t = 0.1
		self:_attach(ut, CFrame.new(0, 0, s.Z / 2 + 0.04), V(s.X + 0.14, s.Y + 0.08, t), COAT, "CoatBack")
		for _, side in { -1, 1 } do
			self:_attach(ut, CFrame.new(side * (s.X / 2 + 0.05), 0, 0), V(t, s.Y + 0.08, s.Z + 0.1), COAT_SHADE, "CoatSide")
			self:_attach(ut, CFrame.new(side * (s.X * 0.33), 0, -(s.Z / 2 + 0.04)), V(s.X * 0.36, s.Y + 0.08, t), COAT, "CoatFront")
			-- lapels
			self:_attach(ut, CFrame.new(side * (s.X * 0.17), s.Y * 0.32, -(s.Z / 2 + 0.08)) * CFrame.Angles(0, 0, math.rad(side * -24)), V(0.16, s.Y * 0.42, 0.06), COAT_SHADE, "Lapel")
			self:_attach(ut, CFrame.new(side * (s.X * 0.36), s.Y / 2 + 0.02, 0), V(s.X * 0.3, 0.1, s.Z + 0.12), COAT, "CoatShoulder")
		end
		self:_attach(ut, CFrame.new(-s.X * 0.3, s.Y * 0.18, -(s.Z / 2 + 0.1)), V(0.32, 0.24, 0.04), ORANGE, "Badge", Enum.Material.Neon)
		self:_attach(ut, CFrame.new(s.X * 0.32, s.Y * 0.12, -(s.Z / 2 + 0.1)), V(0.08, 0.36, 0.04), Color3.fromRGB(60, 120, 220), "Pen")
	end
	if lt then
		local s = lt.Size
		local tail = math.max(1.1, s.Y * 2.6)
		local y = -tail / 2 + s.Y / 2
		self:_attach(lt, CFrame.new(0, y, s.Z / 2 + 0.06), V(s.X + 0.16, tail, 0.1), COAT, "CoatTail")
		for _, side in { -1, 1 } do
			self:_attach(lt, CFrame.new(side * (s.X / 2 + 0.06), y, 0), V(0.1, tail, s.Z + 0.14), COAT_SHADE, "CoatTailSide")
			self:_attach(lt, CFrame.new(side * (s.X * 0.33), y + tail * 0.12, -(s.Z / 2 + 0.06)), V(s.X * 0.36, tail * 0.76, 0.1), COAT, "CoatTailFront")
		end
	end
	for _, name in { "RightUpperArm", "LeftUpperArm", "RightLowerArm", "LeftLowerArm" } do
		local arm = m:FindFirstChild(name) :: BasePart?
		if arm then
			local s = arm.Size
			local lower = string.find(name, "Lower") ~= nil
			local h = if lower then s.Y * 0.8 else s.Y + 0.04
			self:_attach(arm, CFrame.new(0, if lower then s.Y * 0.1 else 0, 0), V(s.X + 0.12, h, s.Z + 0.12), COAT, "Sleeve")
		end
	end
	local head = m:FindFirstChild("Head") :: BasePart?
	if head then
		local s = head.Size
		self:_attach(head, CFrame.new(0, s.Y * 0.24, 0), V(s.X + 0.08, 0.16, s.Z + 0.08), Color3.fromRGB(40, 40, 46), "GoggleStrap")
		for _, side in { -1, 1 } do
			local lens = self:_attach(head, CFrame.new(side * s.X * 0.2, s.Y * 0.27, -(s.Z / 2 + 0.06)), V(0.34, 0.28, 0.12), Color3.fromRGB(255, 170, 60), "GoggleLens", Enum.Material.Neon)
			if lens then
				lens.Transparency = 0.15
			end
			self:_attach(head, CFrame.new(side * s.X * 0.2, s.Y * 0.27, -(s.Z / 2 + 0.03)), V(0.42, 0.36, 0.1), Color3.fromRGB(40, 40, 46), "GoggleFrame")
		end
	end
end

function Actor._pistol(self: Actor)
	local m = self.Model
	local lt = m:FindFirstChild("LowerTorso") :: BasePart?
	local hand = m:FindFirstChild("RightHand") :: BasePart?
	if not lt or not hand then
		return
	end
	local s = lt.Size
	self.HolsterCF = CFrame.new(s.X / 2 + 0.24, -0.25, 0) * CFrame.Angles(math.rad(-90), 0, 0)
	self.GripCF = CFrame.new(0, -0.35, 0) * CFrame.Angles(math.rad(-90), 0, 0)
	self:_attach(lt, CFrame.new(s.X / 2 + 0.2, -0.5, 0), Vector3.new(0.45, 1.1, 0.7), Color3.fromRGB(110, 70, 40), "Holster")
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

-- true = in the right hand, false = back in the holster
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
	if w > 0 and p.Target <= 0 then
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

-- reach an arm to a world point with IK (weight 0 releases it)
function Actor.IK(self: Actor, side: string, target: Vector3?, weight: number)
	local ik = self.IKs[side]
	if not ik then
		local m = self.Model
		local upper = m:FindFirstChild(side .. "UpperArm")
		local hand = m:FindFirstChild(side .. "Hand")
		if not upper or not hand then
			return
		end
		local att = Instance.new("Attachment")
		att.Name = "PH_IntroIK" .. side
		att.Parent = workspace.Terrain
		table.insert(Kit.Attachments, att)
		local pole = Instance.new("Attachment")
		pole.Name = "PH_IntroPole" .. side
		pole.Parent = workspace.Terrain
		table.insert(Kit.Attachments, pole)
		local c = Instance.new("IKControl")
		c.Name = "Intro" .. side
		c.Type = Enum.IKControlType.Position
		c.ChainRoot = upper
		c.EndEffector = hand:FindFirstChild(side .. "GripAttachment") or hand
		c.Target = att
		c.Pole = pole
		c.SmoothTime = 0.04
		c.Weight = 0
		c.Parent = self.Humanoid
		ik = { Control = c, Target = att, Pole = pole, W = 0 }
		self.IKs[side] = ik
	end
	if target then
		ik.Target.WorldPosition = target
	end
	ik.W = weight
	ik.Control.Weight = weight
	ik.Control.Enabled = weight > 0.001
	local sideSign = if side == "Right" then 1 else -1
	ik.Pole.WorldPosition = (self.HRP.CFrame * CFrame.new(sideSign * 2.5, -1.5, 1.5)).Position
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

function Actor.Step(self: Actor, dt: number)
	self._t += dt
	self.HRP.CFrame = self.CF
	-- locomotion blend (Idle / Walk / Run / Fall / None)
	local speedK = Kit.Speed
	for name, track in self.Tracks do
		local target = if self.Move == name then 1 else 0
		local w = self.Weights[name] or 0
		w += (target - w) * math.min(1, dt * 7)
		self.Weights[name] = w
		track:AdjustWeight(math.max(w, 0.001), 0)
		if name == "Walk" then
			track:AdjustSpeed(math.clamp(self.MoveSpeed / 11, 0.5, 1.6) * speedK)
		elseif name == "Run" then
			track:AdjustSpeed(math.clamp(self.MoveSpeed / 17, 0.6, 1.5) * speedK)
		else
			track:AdjustSpeed(speedK)
		end
	end
	-- footsteps by distance walked
	local pos = self.CF.Position
	if self._last and self.Steps and (self.Move == "Walk" or self.Move == "Run") then
		local d = Vector3.new(pos.X - self._last.X, 0, pos.Z - self._last.Z).Magnitude
		self._stepDist += d
		local stride = if self.Move == "Run" then 6.5 else 4.2
		if self._stepDist > stride then
			self._stepDist = 0
			Kit.Play("Step", { Vol = if self.Move == "Run" then 0.9 else 0.6, Pitch = 0.9 + math.random() * 0.2 })
		end
	end
	self._last = pos
	-- pose weights
	for _, p in self.Poses do
		local d = p.Target - p.W
		local stepW = p.Rate * dt
		p.W = if math.abs(d) <= stepW then p.Target else p.W + math.sign(d) * stepW
	end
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

-- called in PreSimulation, after the Animator wrote this frame's transforms
function Actor.ApplyPoses(self: Actor)
	local skip = {}
	for side, ik in self.IKs do
		if ik.W > 0.05 then
			for j in ARM_JOINTS[side] do
				skip[j] = true
			end
		end
	end
	local active = {}
	for name, p in self.Poses do
		if p.W > 0.001 and POSES[name] then
			table.insert(active, { Pose = POSES[name](self._t - p.T0), W = p.W })
		end
	end
	for name, j in self.Joints do
		local any = false
		if not skip[name] then
			for _, a in active do
				if a.Pose[name] then
					any = true
					break
				end
			end
		end
		if any then
			local cur = j.Transform
			local base = cur
			if self._written[name] and cur == self._written[name] then
				base = self._base[name] or CFrame.identity -- the Animator left this joint alone
			else
				self._base[name] = cur
			end
			local final = base
			for _, a in active do
				local target = a.Pose[name]
				if target then
					final = final:Lerp(target, math.min(a.W, 1))
				end
			end
			j.Transform = final
			self._written[name] = final
		else
			self._written[name] = nil
		end
	end
end

function Actor.Destroy(self: Actor)
	self.Model:Destroy()
end

return Actor
