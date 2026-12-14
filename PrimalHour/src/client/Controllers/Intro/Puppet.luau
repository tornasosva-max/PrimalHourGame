-- Intro/Puppet (v144): a dinosaur actor for the intro cutscene. Clones a template from
-- ReplicatedStorage.DinoModels, scales it, anchors the Root and poses the joints itself every frame
-- (it is NOT tagged "Dino", so the game's dino systems and gameplay animations leave it alone).
-- All movement is scripted here (no animation assets): the director sets fields each frame and the
-- cutscene choreography (Intro/Moves) builds sniffing, chewing, roaring etc. out of them.
-- Template joints all have identity C0/C1 rotations, so joint transforms are in model axes:
-- +X rotation lifts the front (-Z); +Y rotation turns the front toward -X.
-- Fields: CF (root at standing height), Lean (+ = nose down, legs stay planted), Roll,
-- NeckPitch/NeckYaw, HeadPitch/HeadYaw/HeadRoll (+ pitch = up), Jaw (0..1.25), TailSway,
-- TailLift (+ = tail up), ArmReach, LegTuck (legs folded back for a leap), Gait (0 = stand still,
-- 1 = full stride), Bob, Breath, plus LookAt(). SkullAt = a world point: the root is placed so the
-- skull's centre lands there (the head leads, the body follows - used for the portal entry).
-- TipAt = the same for the tip of the lower jaw (JawFrame(0, 0.05, 0)): used for the grab and hold.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)

local Puppet = {}
Puppet.__index = Puppet

local JAW_SIGN = -1
local JAW_MAX = math.rad(42)

export type Puppet = typeof(setmetatable({} :: { [string]: any }, Puppet))

local MOTORS = { "Pelvis", "LegL", "LegR", "Neck", "ArmL", "ArmR", "Tail1", "Tail2", "Tail3", "Head", "Jaw" }

-- Flicker fix (cutscene copies only): the box rigs have small accent blocks (eyes, belly plates,
-- teeth, claws) whose faces lie exactly on a neighbour's face. The smaller face is pushed a hair
-- outward so the two never fight for the same pixels. Worked out once per species.
local fixCache: { [string]: { { number } } } = {}

local function visualParts(model: Model): { Part }
	local list = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Part") and d.Shape == Enum.PartType.Block and d.Transparency < 1 then
			table.insert(list, d)
		end
	end
	return list
end

local function faceList(p: Part)
	local cf, s = p.CFrame, p.Size
	local axes = {
		{ cf.RightVector, s.X, cf.UpVector, s.Y, cf.LookVector, s.Z, 1 },
		{ cf.UpVector, s.Y, cf.RightVector, s.X, cf.LookVector, s.Z, 2 },
		{ cf.LookVector, s.Z, cf.RightVector, s.X, cf.UpVector, s.Y, 3 },
	}
	local out = {}
	for _, a in axes do
		for _, sign in { 1, -1 } do
			local n = a[1] * sign
			-- LookVector is -Z, so the +Z face of axis 3 is sign -1
			local localSign = if a[7] == 3 then -sign else sign
			table.insert(out, { N = n, C = cf.Position + n * a[2] / 2, U = a[3], HU = a[4] / 2, V = a[5], HV = a[6] / 2, Axis = a[7], Sign = localSign, Area = a[4] * a[6] })
		end
	end
	return out
end

local function overlaps(x, y): boolean
	for i = 0, 6 do
		for j = 0, 6 do
			local p = x.C + x.U * ((i / 6 - 0.5) * 2 * x.HU * 0.97) + x.V * ((j / 6 - 0.5) * 2 * x.HV * 0.97)
			local d = p - y.C
			if math.abs(d:Dot(y.U)) < y.HU - 0.004 and math.abs(d:Dot(y.V)) < y.HV - 0.004 then
				return true
			end
		end
	end
	return false
end

local function findFixes(list: { Part }): { { number } }
	local fixes = {}
	local seen = {}
	local faces = {}
	for i, p in list do
		faces[i] = faceList(p)
	end
	for i = 1, #list do
		local a = list[i]
		local ra = a.Size.Magnitude / 2
		for j = i + 1, #list do
			local b = list[j]
			if a.Color ~= b.Color and (a.Position - b.Position).Magnitude <= ra + b.Size.Magnitude / 2 + 0.05 then
				for _, x in faces[i] do
					for _, y in faces[j] do
						if x.N:Dot(y.N) > 0.999 and math.abs((y.C - x.C):Dot(x.N)) < 0.01 and (overlaps(x, y) or overlaps(y, x)) then
							-- push the smaller face out
							local idx, f = i, x
							if y.Area < x.Area then
								idx, f = j, y
							end
							local key = idx * 10 + f.Axis * 2 + (if f.Sign > 0 then 1 else 0)
							if not seen[key] then
								seen[key] = true
								table.insert(fixes, { idx, f.Axis, f.Sign })
							end
						end
					end
				end
			end
		end
	end
	return fixes
end

local function applyFixes(model: Model, list: { Part }, fixes: { { number } }, eps: number)
	-- every joint touching each part (worked out from the model: the copy is not in the world yet)
	local jointsOf: { [Instance]: { Instance } } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("WeldConstraint") or d:IsA("JointInstance") then
			for _, part in { (d :: any).Part0, (d :: any).Part1 } do
				if part then
					jointsOf[part] = jointsOf[part] or {}
					table.insert(jointsOf[part], d)
				end
			end
		end
	end
	for _, fix in fixes do
		local p = list[fix[1]]
		-- plain welded blocks only (never a part a Motor6D joint drives)
		local joints = if p then jointsOf[p] or {} else {}
		local ok = p ~= nil and #joints > 0
		for _, j in joints do
			if j:IsA("Motor6D") then
				ok = false
			end
		end
		if ok and p then
			local axis = if fix[2] == 1 then Vector3.xAxis elseif fix[2] == 2 then Vector3.yAxis else Vector3.zAxis
			-- re-weld with explicit Welds so the nudged block keeps its new offset
			local partners = {}
			for _, j in joints do
				local other = if (j :: any).Part0 == p then (j :: any).Part1 else (j :: any).Part0
				if other then
					table.insert(partners, other)
					local theirs = jointsOf[other]
					local at = theirs and table.find(theirs, j)
					if at then
						table.remove(theirs, at)
					end
				end
				j:Destroy()
			end
			local mine = {}
			jointsOf[p] = mine
			p.Size += axis * eps
			p.CFrame = p.CFrame * CFrame.new(axis * fix[3] * eps / 2)
			for _, other in partners do
				local w = Instance.new("Weld")
				w.Part0 = other
				w.Part1 = p
				w.C0 = other.CFrame:ToObjectSpace(p.CFrame)
				w.Parent = p
				table.insert(mine, w)
				jointsOf[other] = jointsOf[other] or {}
				table.insert(jointsOf[other], w)
			end
		end
	end
end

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
	self.Size = size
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
			d.CastShadow = d.Size.Magnitude > 1.2 -- tiny accent blocks don't need shadows
			if d.Transparency < 1 then
				table.insert(self.Parts, d)
			end
		end
	end
	model:SetAttribute("Species", nil)

	-- flicker fix (computed on the first copy of each species, reused after)
	local list = visualParts(model)
	local fixes = fixCache[species]
	if not fixes then
		fixes = findFixes(list)
		fixCache[species] = fixes
	end
	applyFixes(model, list, fixes, 0.02 + 0.002 * size)

	-- the joints (looked up by class: most motors share their name with a body part, so a plain
	-- FindFirstChild would find the part instead and that joint would never move)
	self.Motors = {}
	self.C0 = {}
	self.C1 = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") and table.find(MOTORS, d.Name) and not self.Motors[d.Name] then
			self.Motors[d.Name] = d
			self.C0[d.Name] = d.C0
			self.C1[d.Name] = d.C1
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
	self.HeadPitch, self.HeadYaw, self.HeadRoll = 0, 0, 0
	self.Jaw = 0
	self.TailSway = 1
	self.TailLift = 0
	self.ArmReach = 0
	self.LegTuck = 0
	self.Gait = 0
	self.Stride = self.Hip * 0.8
	self.Breath = 1
	self.Phase = 0
	self.Bob = 0
	self.Clip = nil
	self.SkullAt = nil
	self.TipAt = nil
	local jawPart = model:FindFirstChild("Jaw") :: BasePart?
	self.JawSize = if jawPart then jawPart.Size else Vector3.new(1, 1, 2)
	self._lastPos = nil
	self._lastYaw = nil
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
	-- gait phase from how far the root moved (feet keep pace with the ground); turning on the
	-- spot also shuffles the feet
	local pos = self.CF.Position
	local _, yawNow = self.CF:ToEulerAnglesYXZ()
	if self._lastPos then
		local flat = Vector3.new(pos.X - self._lastPos.X, 0, pos.Z - self._lastPos.Z)
		local d = flat.Magnitude
		-- backing away: the stride runs backwards (the feet step back, not moonwalk)
		local dir = if d > 1e-4 and flat:Dot(self.CF.LookVector) < -0.3 * d then -1 else 1
		if self._lastYaw then
			local dy = math.abs((yawNow - self._lastYaw + math.pi) % (math.pi * 2) - math.pi)
			d += dy * self.Hip * 0.45
		end
		if d < self.Hip * 3 then
			self.Phase += dir * d / math.max(self.Stride, 0.1) * math.pi
		end
	end
	self._lastPos = pos
	self._lastYaw = yawNow
	local gait = math.clamp(self.Gait, 0, 1.4)
	local swing = math.sin(self.Phase) * 0.55 * gait
	local bob = math.abs(math.cos(self.Phase)) * self.Hip * 0.05 * gait

	-- joint transforms for this frame
	local breathe = math.sin(t * 1.7) * 0.02 * self.Breath
	local pelvisT = CFrame.fromEulerAnglesYXZ(-self.Lean + breathe, 0, self.Roll + swing * 0.08)
	local neckT = CFrame.fromEulerAnglesYXZ(self.NeckPitch + breathe * 0.5, self.NeckYaw, 0)
	local headT = CFrame.fromEulerAnglesYXZ(self.HeadPitch, self.HeadYaw, self.HeadRoll)
	local jawT = CFrame.Angles(JAW_SIGN * math.clamp(self.Jaw, 0, 1.25) * JAW_MAX, 0, 0)

	-- pelvis lean with the root shifted so the hips stay put
	local shift = CFrame.identity
	if M.Pelvis then
		local c0, c1 = self.C0.Pelvis, self.C1.Pelvis
		local hip = self.HipPoint
		local moved = (c0 * pelvisT * c1:Inverse()) * hip
		local still = (c0 * c1:Inverse()) * hip
		shift = CFrame.new(still - moved)
		M.Pelvis.Transform = pelvisT
	end
	-- head-led placement: put the root where the skull lands on SkullAt (or where the tip of the
	-- lower jaw lands on TipAt: used while something is held in the mouth)
	if (self.SkullAt or self.TipAt) and M.Pelvis and M.Neck and M.Head then
		local chainCF = self.CF.Rotation * shift * self.C0.Pelvis * pelvisT * self.C1.Pelvis:Inverse() * self.C0.Neck * neckT * self.C1.Neck:Inverse() * self.C0.Head * headT * self.C1.Head:Inverse()
		local target = self.SkullAt
		if self.TipAt and M.Jaw then
			local size = self.JawSize
			chainCF = chainCF * self.C0.Jaw * jawT * self.C1.Jaw:Inverse() * CFrame.new(0, size.Y / 2 + 0.05, -size.Z / 2)
			target = self.TipAt
		end
		self.CF = CFrame.new(target - chainCF.Position) * self.CF.Rotation
	end
	local rootCF = self.CF * shift + Vector3.new(0, bob + self.Bob, 0)
	if self.Root then
		self.Root.CFrame = rootCF
	end
	local tuck = self.LegTuck
	if M.LegL then
		M.LegL.Transform = CFrame.Angles(self.Lean + swing - tuck, 0, 0)
	end
	if M.LegR then
		M.LegR.Transform = CFrame.Angles(self.Lean - swing - tuck * 0.85, 0, 0)
	end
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
	local lift = self.TailLift
	for i, name in { "Tail1", "Tail2", "Tail3" } do
		local m = M[name]
		if m then
			local yaw = math.sin(t * 1.6 - i * 0.7) * 0.12 * sway + math.sin(self.Phase - i * 0.5) * 0.1 * gait
			m.Transform = CFrame.fromEulerAnglesYXZ(0.04 * i * self.Lean - lift * 0.14, yaw, 0)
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
		self.NeckCF = neck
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

-- a frame on the lower jaw: x across, y up from its top face, z from its tip (+ = into the mouth)
function Puppet.JawFrame(self: Puppet, x: number, y: number, z: number): CFrame
	local jaw = self.Model:FindFirstChild("Jaw") :: BasePart?
	local cf = self.JawCF or (jaw and jaw.CFrame) or self.CF
	local size = if jaw then jaw.Size else Vector3.new(1, 1, 2)
	return cf * CFrame.new(x, size.Y / 2 + y, -size.Z / 2 + z)
end

function Puppet.Destroy(self: Puppet)
	self.Model:Destroy()
end

return Puppet
