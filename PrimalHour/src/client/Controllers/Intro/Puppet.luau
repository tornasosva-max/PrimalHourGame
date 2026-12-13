-- Intro/Puppet (v144): a dinosaur actor for the intro cutscene. Clones a template from
-- ReplicatedStorage.DinoModels, scales it, anchors the Root and poses the joints itself every frame
-- (it is NOT tagged "Dino", so the game's dino systems leave it alone).
-- Template joints all have identity C0/C1 rotations, so joint transforms are in model axes:
-- +X rotation lifts the front (-Z); +Y rotation turns the front toward -X.
-- The director drives it through fields: CF (root at standing height), Lean (+ = nose down, legs
-- stay planted), NeckPitch/NeckYaw, HeadPitch/HeadYaw (+ pitch = up), Jaw (0..1), TailSway,
-- ArmReach, Gait (0 = stand still, 1 = full stride), plus LookAt().

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)

local Puppet = {}
Puppet.__index = Puppet

local JAW_SIGN = -1
local JAW_MAX = math.rad(42)

export type Puppet = typeof(setmetatable({} :: { [string]: any }, Puppet))

local MOTORS = { "Pelvis", "LegL", "LegR", "Neck", "ArmL", "ArmR", "Tail1", "Tail2", "Tail3", "Head", "Jaw" }

function Puppet.new(species: string, size: number, parent: Instance?): Puppet?
	local folder = ReplicatedStorage:FindFirstChild("DinoModels")
	local template = folder and folder:FindFirstChild(species)
	if not template then
		warn("[PRIMAL HOUR] intro: missing dino template", species)
		return nil
	end
	local self = setmetatable({}, Puppet) :: any
	local model = template:Clone() :: Model
	model.Name = "Intro" .. species
	local base = template:GetAttribute("Size") or size
	local scale = size / base
	model:ScaleTo(scale)
	self.Model = model
	self.Scale = scale
	self.Hip = (template:GetAttribute("HipHeight") or 3) * scale
	self.Root = model.PrimaryPart or model:FindFirstChild("Root")
	self.Parts = {}
	for _, d in model:GetDescendants() do
		for _, tag in CollectionService:GetTags(d) do
			CollectionService:RemoveTag(d, tag)
		end
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Highlight") or d:IsA("BillboardGui") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = d == self.Root
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			if d.Transparency < 1 then
				table.insert(self.Parts, d)
			end
		end
	end
	model:SetAttribute("Species", nil)
	self.Motors = {}
	self.C0 = {}
	self.C1 = {}
	for _, name in MOTORS do
		local m = model:FindFirstChild(name, true)
		if m and m:IsA("Motor6D") then
			self.Motors[name] = m
			self.C0[name] = m.C0
			self.C1[name] = m.C1
		end
	end
	-- hip point (in root space) used to keep the feet planted while leaning
	local legL = self.Motors.LegL
	self.HipPoint = if legL then Vector3.new(0, legL.C0.Position.Y, legL.C0.Position.Z) else Vector3.zero

	self.CF = CFrame.new(math.random(-200, 200), 3000, math.random(-200, 200)) -- parked out of sight
	self.Visible = false
	self.Lean = 0
	self.Roll = 0
	self.NeckPitch, self.NeckYaw = 0, 0
	self.HeadPitch, self.HeadYaw = 0, 0
	self.Jaw = 0
	self.TailSway = 1
	self.ArmReach = 0
	self.Gait = 0
	self.Stride = self.Hip * 0.8
	self.Breath = 1
	self.Phase = 0
	self.Bob = 0
	self.Clip = nil
	self._lastPos = nil
	self._t = math.random() * 10
	self._shown = {}

	local hl = Instance.new("Highlight")
	hl.Name = "Ink"
	hl.FillTransparency = 1
	hl.OutlineColor = Color3.fromRGB(16, 12, 10)
	hl.OutlineTransparency = 0.1
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Adornee = model
	hl.Parent = model
	self.Outline = hl

	model.Parent = parent or Kit.Folder
	self:Step(0)
	return self
end

-- root CFrame for standing on `ground` facing `yaw`
function Puppet.Stand(self: Puppet, ground: Vector3, yaw: number): CFrame
	return CFrame.new(ground + Vector3.new(0, self.Hip, 0)) * CFrame.fromEulerAnglesYXZ(0, yaw, 0)
end

-- aim neck + head at a world point (k = 0..1 how far), 60% neck / 40% head
function Puppet.LookAt(self: Puppet, target: Vector3, k: number)
	local neck = self.C0.Neck
	if not neck then
		return
	end
	local rel = self.CF:PointToObjectSpace(target) - neck.Position
	local yaw = math.atan2(-rel.X, -rel.Z)
	local flat = math.sqrt(rel.X * rel.X + rel.Z * rel.Z)
	local pitch = math.atan2(rel.Y, flat) + self.Lean
	yaw = math.clamp(yaw, -1.3, 1.3) * k
	pitch = math.clamp(pitch, -1.1, 0.9) * k
	self.NeckYaw, self.HeadYaw = yaw * 0.6, yaw * 0.4
	self.NeckPitch, self.HeadPitch = pitch * 0.6, pitch * 0.4
end

local function chain(cf: CFrame, c0: CFrame, t: CFrame, c1: CFrame): CFrame
	return cf * c0 * t * c1:Inverse()
end

function Puppet.Step(self: Puppet, dt: number)
	local M = self.Motors
	self._t += dt
	local t = self._t
	-- gait phase from how far the root moved (feet keep pace with the ground)
	local pos = self.CF.Position
	if self._lastPos then
		local d = Vector3.new(pos.X - self._lastPos.X, 0, pos.Z - self._lastPos.Z).Magnitude
		if d < self.Hip * 3 then
			self.Phase += d / math.max(self.Stride, 0.1) * math.pi
		end
	end
	self._lastPos = pos
	local gait = math.clamp(self.Gait, 0, 1.4)
	local swing = math.sin(self.Phase) * 0.55 * gait
	local bob = math.abs(math.cos(self.Phase)) * self.Hip * 0.05 * gait

	-- pelvis lean (+ breathing), with the root shifted so the hips stay put
	local breathe = math.sin(t * 1.7) * 0.02 * self.Breath
	local pelvisT = CFrame.fromEulerAnglesYXZ(-self.Lean + breathe, 0, self.Roll + swing * 0.08)
	local rootCF = self.CF
	if M.Pelvis then
		local c0, c1 = self.C0.Pelvis, self.C1.Pelvis
		local hip = self.HipPoint
		local moved = (c0 * pelvisT * c1:Inverse()) * hip
		local still = (c0 * c1:Inverse()) * hip
		rootCF = rootCF * CFrame.new(still - moved)
		M.Pelvis.Transform = pelvisT
	end
	rootCF = rootCF + Vector3.new(0, bob + self.Bob, 0)
	if self.Root then
		self.Root.CFrame = rootCF
	end
	if M.LegL then
		M.LegL.Transform = CFrame.Angles(self.Lean + swing, 0, 0)
	end
	if M.LegR then
		M.LegR.Transform = CFrame.Angles(self.Lean - swing, 0, 0)
	end
	local neckT = CFrame.fromEulerAnglesYXZ(self.NeckPitch + breathe * 0.5, self.NeckYaw, 0)
	local headT = CFrame.fromEulerAnglesYXZ(self.HeadPitch, self.HeadYaw, 0)
	local jawT = CFrame.Angles(JAW_SIGN * math.clamp(self.Jaw, 0, 1.2) * JAW_MAX, 0, 0)
	if M.Neck then
		M.Neck.Transform = neckT
	end
	if M.Head then
		M.Head.Transform = headT
	end
	if M.Jaw then
		M.Jaw.Transform = jawT
	end
	local sway = self.TailSway
	for i, name in { "Tail1", "Tail2", "Tail3" } do
		local m = M[name]
		if m then
			local yaw = math.sin(t * 1.6 - i * 0.7) * 0.12 * sway + math.sin(self.Phase - i * 0.5) * 0.1 * gait
			m.Transform = CFrame.fromEulerAnglesYXZ(0.04 * i * self.Lean, yaw, 0)
		end
	end
	local reach = self.ArmReach
	if M.ArmL then
		M.ArmL.Transform = CFrame.Angles(reach * 0.9 + math.sin(t * 2.3) * 0.05, 0, 0)
	end
	if M.ArmR then
		M.ArmR.Transform = CFrame.Angles(reach * 0.9 + math.sin(t * 2.3 + 1) * 0.05, 0, 0)
	end

	-- where the skull and jaw are this frame (computed, so held things don't lag a frame)
	if M.Pelvis and M.Neck and M.Head and M.Jaw then
		local pelvis = chain(rootCF, self.C0.Pelvis, pelvisT, self.C1.Pelvis)
		local neck = chain(pelvis, self.C0.Neck, neckT, self.C1.Neck)
		local skull = chain(neck, self.C0.Head, headT, self.C1.Head)
		self.SkullCF = skull
		self.JawCF = chain(skull, self.C0.Jaw, jawT, self.C1.Jaw)
	end

	-- visibility: hidden entirely, or only the parts past the portal plane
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
	local outline = self.Visible and clip == nil
	if self.Outline.Enabled ~= outline then
		self.Outline.Enabled = outline
	end
end

-- a point on the snout (along the skull, 0 = centre, 1 = tip), in world space
function Puppet.Snout(self: Puppet, along: number?): Vector3
	local skull = self.Model:FindFirstChild("Skull") :: BasePart?
	local cf = self.SkullCF or (skull and skull.CFrame) or self.CF
	local len = if skull then skull.Size.Z / 2 else self.Hip * 0.4
	return (cf * CFrame.new(0, -len * 0.15, -len * (along or 0.9))).Position
end

-- where something held in the mouth sits (between the jaws, near the front)
function Puppet.Bite(self: Puppet): CFrame
	local jaw = self.Model:FindFirstChild("Jaw") :: BasePart?
	local cf = self.JawCF or (jaw and jaw.CFrame) or self.CF
	local len = if jaw then jaw.Size.Z / 2 else self.Hip * 0.3
	local h = if jaw then jaw.Size.Y / 2 else 0
	return cf * CFrame.new(0, h, -len * 0.75)
end

function Puppet.Destroy(self: Puppet)
	self.Model:Destroy()
end

return Puppet
