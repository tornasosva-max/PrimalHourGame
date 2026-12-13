-- MeleeAnim: hand-keyed combo animations for every melee weapon, posed procedurally on the
-- arm / torso joints after the Animator runs (CombatController.poseCharacters calls in here).
--
--   Machete        3-hit combo: diagonal chop, backhand, spinning sweep
--   Bone Club      2-hit combo, two-handed: overhead skull-crusher, wide haymaker
--   Obsidian Spear 3-hit combo: jab, high thrust, sweeping slash (moves the two-handed weld)
--   Raptor Claws   3-hit combo, one claw per hand: right rake, left rake, double X-slash
--   v143 biome melee use these by their Config.Weapons Anim: Blade = the machete set, Heavy = the
--   club set (2 big hits), Punch = jab, uppercut, haymaker (Spring Punch). Trail = their own colour.
--
-- Swings replicate through character attributes SwingAt (server time) + SwingCombo, set by
-- WeaponService; the local player predicts its own swing instantly.
--
-- Pose = { R = {pitch, yaw, roll, elbow, wrist}, L = {...}?, W = {yaw, pitch}? } in degrees.
--   pitch + raises the arm forward/up, yaw + swings it toward the body's left,
--   roll + lifts it out to that arm's side, elbow + bends the forearm forward.

local Players = game:GetService("Players")
local VfxTextures = require(game:GetService("ReplicatedStorage").Shared.Config.VfxTextures)
local WeaponsConfig = require(game:GetService("ReplicatedStorage").Shared.Config.Weapons)

local player = Players.LocalPlayer

local MeleeAnim = {}

type Pose = { R: { number }?, L: { number }?, W: { number }? }
type Anim = { Dur: number, Times: { number }, Poses: { Pose } }

local READY: { [string]: Pose } = {
	Machete = { R = { 40, 10, 0, 70, -20 }, W = { -6, 0 } },
	BoneClub = { R = { 35, 30, 0, 45, -10 }, L = { 35, 35, 0, 50, 0 }, W = { -8, 0 } },
	RaptorClaws = { R = { 55, 18, 5, 70, 0 }, L = { 55, 18, 5, 70, 0 }, W = { 0, 0.05 } },
	Punch = { R = { 60, 25, 5, 95, 0 }, L = { 55, 30, 5, 100, 0 }, W = { -10, 0 } }, -- boxer's guard
}

-- Combos: list of Anims, cycled while you keep swinging.
local COMBOS: { [string]: { Anim } } = {
	Machete = {
		{ -- diagonal chop, top-right to bottom-left
			Dur = 0.34, Times = { 0, 0.22, 0.5, 1 },
			Poses = {
				{ R = { 40, 10, 0, 70, -20 }, W = { -6, 0 } },
				{ R = { 155, -25, 35, 55, -10 }, W = { -28, -4 } },
				{ R = { 30, 55, 0, 8, 10 }, W = { 26, 8 } },
				{ R = { 40, 35, 0, 45, -10 }, W = { 10, 0 } },
			},
		},
		{ -- backhand, left to right
			Dur = 0.34, Times = { 0, 0.25, 0.52, 1 },
			Poses = {
				{ R = { 40, 35, 0, 45, -10 }, W = { 10, 0 } },
				{ R = { 95, 70, -10, 100, 20 }, W = { 32, 0 } },
				{ R = { 80, -55, 30, 5, -20 }, W = { -32, 4 } },
				{ R = { 55, -25, 10, 40, -15 }, W = { -12, 0 } },
			},
		},
		{ -- spinning horizontal sweep
			Dur = 0.42, Times = { 0, 0.28, 0.6, 1 },
			Poses = {
				{ R = { 55, -25, 10, 40, -15 }, W = { -12, 0 } },
				{ R = { 90, -70, 45, 25, 0 }, W = { -55, 0 } },
				{ R = { 90, 75, 0, 0, 0 }, W = { 50, 6 } },
				{ R = { 40, 10, 0, 70, -20 }, W = { -6, 0 } },
			},
		},
	},
	BoneClub = {
		{ -- overhead skull-crusher
			Dur = 0.8, Times = { 0, 0.45, 0.62, 0.78, 1 },
			Poses = {
				{ R = { 35, 30, 0, 45, -10 }, L = { 35, 35, 0, 50, 0 }, W = { -8, 0 } },
				{ R = { 175, 12, 10, 75, -20 }, L = { 170, 20, -10, 75, 0 }, W = { 0, -14 } },
				{ R = { 45, 18, 0, 5, 10 }, L = { 45, 25, 0, 5, 0 }, W = { 0, 22 } },
				{ R = { 40, 18, 0, 10, 10 }, L = { 40, 25, 0, 10, 0 }, W = { 0, 18 } },
				{ R = { 35, 30, 0, 45, -10 }, L = { 35, 35, 0, 50, 0 }, W = { -8, 0 } },
			},
		},
		{ -- wide haymaker, right to left
			Dur = 0.75, Times = { 0, 0.4, 0.62, 1 },
			Poses = {
				{ R = { 35, 30, 0, 45, -10 }, L = { 35, 35, 0, 50, 0 }, W = { -8, 0 } },
				{ R = { 85, -60, 35, 25, 0 }, L = { 80, -20, 0, 40, 0 }, W = { -60, -4 } },
				{ R = { 85, 70, 0, 0, 0 }, L = { 85, 85, 0, 10, 0 }, W = { 60, 6 } },
				{ R = { 35, 30, 0, 45, -10 }, L = { 35, 35, 0, 50, 0 }, W = { -8, 0 } },
			},
		},
	},
	Punch = {
		{ -- jab
			Dur = 0.32, Times = { 0, 0.25, 0.5, 1 },
			Poses = {
				{ R = { 60, 25, 5, 95, 0 }, L = { 55, 30, 5, 100, 0 }, W = { -10, 0 } },
				{ R = { 50, 15, 5, 125, 0 }, L = { 60, 30, 5, 100, 0 }, W = { -20, 0 } },
				{ R = { 90, -5, 0, 0, 0 }, L = { 55, 35, 5, 105, 0 }, W = { 22, 4 } },
				{ R = { 60, 25, 5, 95, 0 }, L = { 55, 30, 5, 100, 0 }, W = { -10, 0 } },
			},
		},
		{ -- uppercut
			Dur = 0.36, Times = { 0, 0.3, 0.55, 1 },
			Poses = {
				{ R = { 60, 25, 5, 95, 0 }, L = { 55, 30, 5, 100, 0 }, W = { -10, 0 } },
				{ R = { 15, 10, 0, 105, 0 }, L = { 60, 30, 5, 100, 0 }, W = { -14, -10 } },
				{ R = { 155, 5, 0, 35, 0 }, L = { 55, 35, 5, 100, 0 }, W = { 18, -14 } },
				{ R = { 60, 25, 5, 95, 0 }, L = { 55, 30, 5, 100, 0 }, W = { -10, 0 } },
			},
		},
		{ -- haymaker
			Dur = 0.5, Times = { 0, 0.4, 0.62, 1 },
			Poses = {
				{ R = { 60, 25, 5, 95, 0 }, L = { 55, 30, 5, 100, 0 }, W = { -10, 0 } },
				{ R = { 85, -70, 40, 60, 0 }, L = { 60, 40, 5, 100, 0 }, W = { -55, -4 } },
				{ R = { 90, 30, 0, 0, 0 }, L = { 50, 20, 5, 110, 0 }, W = { 48, 8 } },
				{ R = { 60, 25, 5, 95, 0 }, L = { 55, 30, 5, 100, 0 }, W = { -10, 0 } },
			},
		},
	},
	RaptorClaws = {
		{ -- right rake
			Dur = 0.3, Times = { 0, 0.3, 0.6, 1 },
			Poses = {
				{ R = { 55, 18, 5, 70, 0 }, L = { 55, 18, 5, 70, 0 }, W = { 0, 0.05 } },
				{ R = { 130, -25, 40, 70, 0 }, L = { 60, 25, 5, 80, 0 }, W = { -22, -4 } },
				{ R = { 25, 50, 0, 10, 0 }, L = { 50, 10, 5, 80, 0 }, W = { 22, 10 } },
				{ R = { 55, 18, 5, 70, 0 }, L = { 55, 18, 5, 70, 0 }, W = { 0, 0.05 } },
			},
		},
		{ -- left rake
			Dur = 0.3, Times = { 0, 0.3, 0.6, 1 },
			Poses = {
				{ R = { 55, 18, 5, 70, 0 }, L = { 55, 18, 5, 70, 0 }, W = { 0, 0.05 } },
				{ R = { 60, 25, 5, 80, 0 }, L = { 130, -25, 40, 70, 0 }, W = { 22, -4 } },
				{ R = { 50, 10, 5, 80, 0 }, L = { 25, 50, 0, 10, 0 }, W = { -22, 10 } },
				{ R = { 55, 18, 5, 70, 0 }, L = { 55, 18, 5, 70, 0 }, W = { 0, 0.05 } },
			},
		},
		{ -- double X-slash
			Dur = 0.42, Times = { 0, 0.35, 0.62, 1 },
			Poses = {
				{ R = { 55, 18, 5, 70, 0 }, L = { 55, 18, 5, 70, 0 }, W = { 0, 0.05 } },
				{ R = { 160, -20, 45, 60, 0 }, L = { 160, -20, 45, 60, 0 }, W = { 0, -16 } },
				{ R = { 25, 55, 0, 5, 0 }, L = { 25, 55, 0, 5, 0 }, W = { 0, 24 } },
				{ R = { 55, 18, 5, 70, 0 }, L = { 55, 18, 5, 70, 0 }, W = { 0, 0.05 } },
			},
		},
	},
}

-- Spear: offsets applied to the two-handed weld (studs / degrees), plus torso.
type SpearKey = { Z: number, Y: number, Yaw: number, Pitch: number, W: { number } }
local SPEAR: { { Dur: number, Times: { number }, Keys: { SpearKey } } } = {
	{ -- quick jab
		Dur = 0.4, Times = { 0, 0.3, 0.5, 1 },
		Keys = {
			{ Z = 0, Y = 0, Yaw = 0, Pitch = 0, W = { 0, 0 } },
			{ Z = 0.9, Y = 0.1, Yaw = 0, Pitch = 4, W = { -14, -4 } },
			{ Z = -3.2, Y = 0, Yaw = 0, Pitch = -2, W = { 16, 10 } },
			{ Z = 0, Y = 0, Yaw = 0, Pitch = 0, W = { 0, 0 } },
		},
	},
	{ -- high thrust
		Dur = 0.48, Times = { 0, 0.35, 0.55, 1 },
		Keys = {
			{ Z = 0, Y = 0, Yaw = 0, Pitch = 0, W = { 0, 0 } },
			{ Z = 1.2, Y = 0.9, Yaw = 0, Pitch = 20, W = { -18, -10 } },
			{ Z = -3.6, Y = 0.5, Yaw = 0, Pitch = -10, W = { 20, 14 } },
			{ Z = 0, Y = 0, Yaw = 0, Pitch = 0, W = { 0, 0 } },
		},
	},
	{ -- sweeping slash
		Dur = 0.55, Times = { 0, 0.35, 0.65, 1 },
		Keys = {
			{ Z = 0, Y = 0, Yaw = 0, Pitch = 0, W = { 0, 0 } },
			{ Z = -0.5, Y = 0.3, Yaw = -70, Pitch = 0, W = { -45, 0 } },
			{ Z = -1.2, Y = 0.1, Yaw = 75, Pitch = -6, W = { 45, 6 } },
			{ Z = 0, Y = 0, Yaw = 0, Pitch = 0, W = { 0, 0 } },
		},
	},
}

-- Local swing prediction ------------------------------------------------------------------------------------

local localSwing = { At = -10, Combo = 1, Weapon = "" }
local COMBO_RESET = 1.1

-- which combo set a weapon swings with (v143: by its Anim)
local ANIM_SET = { Blade = "Machete", Heavy = "BoneClub", Punch = "Punch" }
local function animKey(weaponId: string): string
	if COMBOS[weaponId] then
		return weaponId
	end
	local def = WeaponsConfig.List[weaponId]
	return def and def.Anim and ANIM_SET[def.Anim] or weaponId
end

local function comboCount(weaponId: string): number
	if weaponId == "ObsidianSpear" then
		return #SPEAR
	end
	local key = animKey(weaponId)
	return COMBOS[key] and #COMBOS[key] or 1
end

-- Call when the local player swings. Returns the combo index used.
function MeleeAnim.LocalSwing(weaponId: string, forceCombo: number?): number
	local now = workspace:GetServerTimeNow()
	local combo = 1
	if forceCombo then
		combo = forceCombo
	elseif localSwing.Weapon == weaponId and now - localSwing.At < COMBO_RESET then
		combo = localSwing.Combo % comboCount(weaponId) + 1
	end
	localSwing.At, localSwing.Combo, localSwing.Weapon = now, combo, weaponId
	return combo
end

local function swingOf(character: Model, isLocal: boolean): (number, number)
	if isLocal and character == player.Character then
		return workspace:GetServerTimeNow() - localSwing.At, localSwing.Combo
	end
	return workspace:GetServerTimeNow() - (character:GetAttribute("SwingAt") or -10), character:GetAttribute("SwingCombo") or 1
end

-- Interpolation -----------------------------------------------------------------------------------------------

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function lerpArr(a: { number }?, b: { number }?, k: number): { number }?
	if not a and not b then
		return nil
	end
	a = a or b
	b = b or a
	local out = {}
	for i = 1, math.max(#(a :: any), #(b :: any)) do
		local x, y = (a :: any)[i] or 0, (b :: any)[i] or 0
		out[i] = x + (y - x) * k
	end
	return out
end

local function sample(anim: Anim, t: number): Pose
	local times, poses = anim.Times, anim.Poses
	if t <= 0 then
		return poses[1]
	end
	for i = 2, #times do
		if t <= times[i] then
			local k = smooth((t - times[i - 1]) / (times[i] - times[i - 1]))
			local a, b = poses[i - 1], poses[i]
			return { R = lerpArr(a.R, b.R, k), L = lerpArr(a.L, b.L, k), W = lerpArr(a.W, b.W, k) }
		end
	end
	return poses[#poses]
end

-- Joint writing ---------------------------------------------------------------------------------------------------

local function okJoint(j: any): boolean
	return j ~= nil and (j:IsA("Motor6D") or j:IsA("AnimationConstraint"))
end

local function armCFrame(arm: { number }, side: number, pitchAdd: number): CFrame
	-- yaw applied last so it swings the raised arm horizontally; mirrored for the left arm
	local pitch, yaw, roll = math.rad(arm[1] + pitchAdd), math.rad(arm[2] * side), math.rad((arm[3] or 0) * side)
	return CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, 0, roll)
end

local function writeArm(rig: Model, arm: { number }?, sideName: string, pitchAdd: number)
	if not arm then
		return
	end
	local side = if sideName == "Right" then 1 else -1
	local upper = rig:FindFirstChild(sideName .. "UpperArm")
	local shoulder = upper and upper:FindFirstChild(sideName .. "Shoulder")
	local lower = rig:FindFirstChild(sideName .. "LowerArm")
	local elbow = lower and lower:FindFirstChild(sideName .. "Elbow")
	local hand = rig:FindFirstChild(sideName .. "Hand")
	local wrist = hand and hand:FindFirstChild(sideName .. "Wrist")
	if okJoint(shoulder) then
		(shoulder :: any).Transform = armCFrame(arm, side, pitchAdd)
	end
	if okJoint(elbow) then
		(elbow :: any).Transform = CFrame.Angles(math.rad(arm[4] or 0), 0, 0)
	end
	if okJoint(wrist) then
		(wrist :: any).Transform = CFrame.Angles(math.rad(arm[5] or 0), 0, 0)
	end
end

local function writeWaist(rig: Model, w: { number }?)
	if not w then
		return
	end
	local torso = rig:FindFirstChild("UpperTorso")
	local waist = torso and torso:FindFirstChild("Waist")
	if okJoint(waist) then
		(waist :: any).Transform = (waist :: any).Transform * CFrame.Angles(math.rad(w[2] or 0), math.rad(w[1] or 0), 0)
	end
end

-- Trails on the blade while it's swinging.
local trails: { [Instance]: { Trail } } = setmetatable({}, { __mode = "k" }) :: any
local function ensureTrails(character: Model): { Trail }
	local list = {}
	for _, name in { "HeldItem", "HeldItemL" } do
		local held = character:FindFirstChild(name)
		if held and held:IsA("Model") and held.PrimaryPart then
			local cached = trails[held]
			if not cached then
				local handle = held.PrimaryPart
				local muzzle = handle:FindFirstChild("Muzzle", true) :: Attachment?
				local a0 = Instance.new("Attachment")
				a0.Name = "TrailBase"
				a0.Position = Vector3.new(0, 0, -0.6)
				a0.Parent = handle
				local a1 = Instance.new("Attachment")
				a1.Name = "TrailTip"
				a1.Position = if muzzle then muzzle.Position else Vector3.new(0, 0, -2)
				a1.Parent = handle
				local tr = Instance.new("Trail")
				tr.Attachment0 = a0
				tr.Attachment1 = a1
				tr.Lifetime = 0.18
				tr.MinLength = 0.05
				tr.FaceCamera = false
				-- a bright swoosh: white-hot along the blade's edge fading into the weapon's colour
				tr.Texture = VfxTextures.Trail
				tr.TextureMode = Enum.TextureMode.Stretch
				tr.LightEmission = 0.8
				tr.Brightness = 2
				tr.LightInfluence = 0
				local itemId = held:GetAttribute("ItemId")
				local def = WeaponsConfig.List[itemId or ""]
				local c = if def and typeof(def.Trail) == "Color3" then def.Trail elseif itemId == "RaptorClaws" then Color3.fromRGB(255, 90, 70) elseif itemId == "ObsidianSpear" then Color3.fromRGB(170, 120, 255) elseif itemId == "BoneClub" then Color3.fromRGB(255, 230, 190) else Color3.fromRGB(220, 235, 255)
				tr.Color = ColorSequence.new(c:Lerp(Color3.new(1, 1, 1), 0.6), c)
				tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.5, 0.4), NumberSequenceKeypoint.new(1, 1) })
				tr.WidthScale = NumberSequence.new(1, 0.3)
				tr.Enabled = false
				tr.Parent = handle
				cached = { tr }
				trails[held] = cached
			end
			for _, t in cached do
				table.insert(list, t)
			end
		end
	end
	return list
end

-- Poses a one-handed / dual melee weapon (Hold = "Melee"). Returns true if it handled the arms.
function MeleeAnim.PoseArms(character: Model, weaponId: string, isLocal: boolean, aimPitch: number): boolean
	local key = animKey(weaponId)
	local ready = READY[key] or READY.Machete
	local combos = COMBOS[key] or COMBOS.Machete
	local since, combo = swingOf(character, isLocal)
	local anim = combos[math.clamp(combo, 1, #combos)]
	local pose = ready
	local swinging = since >= 0 and since < anim.Dur
	if swinging then
		pose = sample(anim, since / anim.Dur)
	end
	local pitchAdd = math.deg(aimPitch) * 0.35
	writeArm(character, pose.R, "Right", pitchAdd)
	writeArm(character, pose.L, "Left", pitchAdd)
	writeWaist(character, pose.W)
	-- trail only through the fast middle of the swing
	local on = swinging and since / anim.Dur > anim.Times[2] * 0.8 and since / anim.Dur < (anim.Times[3] or 1) + 0.12
	for _, t in ensureTrails(character) do
		t.Enabled = on
	end
	return true
end

-- Extra offset for the two-handed spear weld (and torso twist) during a thrust.
function MeleeAnim.SpearOffset(character: Model, isLocal: boolean): CFrame
	local since, combo = swingOf(character, isLocal)
	local anim = SPEAR[math.clamp(combo, 1, #SPEAR)]
	local trailsOn = false
	local out = CFrame.identity
	if since >= 0 and since < anim.Dur then
		local t = since / anim.Dur
		local times, keys = anim.Times, anim.Keys
		local a, b, k = keys[1], keys[1], 0
		for i = 2, #times do
			if t <= times[i] then
				a, b = keys[i - 1], keys[i]
				k = smooth((t - times[i - 1]) / (times[i] - times[i - 1]))
				break
			end
		end
		local z = a.Z + (b.Z - a.Z) * k
		local y = a.Y + (b.Y - a.Y) * k
		local yaw = a.Yaw + (b.Yaw - a.Yaw) * k
		local pitch = a.Pitch + (b.Pitch - a.Pitch) * k
		out = CFrame.new(0, y, z) * CFrame.Angles(math.rad(pitch), math.rad(yaw), 0)
		writeWaist(character, lerpArr(a.W, b.W, k))
		trailsOn = t > times[2] * 0.8 and t < times[3] + 0.15
	end
	for _, tr in ensureTrails(character) do
		tr.Enabled = trailsOn
	end
	return out
end

return MeleeAnim
