-- DinoBuilder: builds a stylized, rigged dinosaur from parts for any species in
-- Config.Dinos. Used by the server (live dinos) and by the client (Journal sketches,
-- death screen, Gene Lab previews).
--
-- Rig: an invisible "Root" part (PrimaryPart, carries physics movers) with visual parts
-- attached by Motor6Ds named for the procedural animator:
--   LegL / LegR (bipeds), LegFL / LegFR / LegBL / LegBR (quadrupeds), Neck, Head, Jaw,
--   Tail1..Tail3, WingL / WingR. Parts carry attribute Zone for weak points.
-- Model forward is -Z. The Root sits at body center; attribute HipHeight = root height above ground.

local Dinos = require(script.Parent.Parent.Config.Dinos)

local DinoBuilder = {}

type Ctx = { Model: Model, Root: BasePart, Pelvis: BasePart, Look: any, Def: any, Parts: { BasePart } }

local function shade(c: Color3, f: number): Color3
	return Color3.new(math.clamp(c.R * f, 0, 1), math.clamp(c.G * f, 0, 1), math.clamp(c.B * f, 0, 1))
end

-- parts that keep a plain finish (eyes, teeth, claws, horns, glowing bits)
local NO_SKIN = { Tooth = true, Claw = true, SickleClaw = true, Horn = true, NoseHorn = true, Eye = true, Pupil = true, Lure = true, GlowCrack = true, Sail = true, Membrane = true, Stripe = true }

local function part(ctx: Ctx, name: string, size: Vector3, cf: CFrame, color: Color3, zone: string?, opts: { [string]: any }?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.new(math.max(size.X, 0.2), math.max(size.Y, 0.2), math.max(size.Z, 0.2))
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = false
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = true
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if zone then
		p:SetAttribute("Zone", zone)
	end
	if opts then
		for k, v in opts do
			(p :: any)[k] = v
		end
	end
	-- cartoon painted skin (Config.Materials DinoScales / DinoHide), tinted by the part color
	if p.Material == Enum.Material.SmoothPlastic and p.Shape == Enum.PartType.Block and not NO_SKIN[name] then
		local soft = name == "Belly" or name == "Jaw" or name == "Snout" or color == ctx.Look.Secondary
		p.MaterialVariant = if soft then "PH_DinoHide" else "PH_DinoScales"
	end
	p.Parent = ctx.Model
	table.insert(ctx.Parts, p)
	return p
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
end

-- Motor6D whose joint sits at world CFrame `at`.
local function motor(name: string, p0: BasePart, p1: BasePart, at: CFrame): Motor6D
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = p0
	m.Part1 = p1
	m.C0 = p0.CFrame:Inverse() * at
	m.C1 = p1.CFrame:Inverse() * at
	m.Parent = p0
	return m
end

local function eye(ctx: Ctx, head: BasePart, offset: Vector3, size: number)
	local glow = ctx.Look.GlowEyes
	local e = part(ctx, "Eye", Vector3.one * size, head.CFrame * CFrame.new(offset), if glow then ctx.Look.Accent else Color3.fromRGB(240, 200, 40), "Head", { Shape = Enum.PartType.Ball, Material = if glow then Enum.Material.Neon else Enum.Material.Glass })
	weld(head, e)
	local pupil = part(ctx, "Pupil", Vector3.one * size * 0.55, head.CFrame * CFrame.new(offset + Vector3.new(math.sign(offset.X) * size * 0.25, 0, -size * 0.15)), Color3.fromRGB(10, 10, 10), "Head", { Shape = Enum.PartType.Ball })
	weld(head, pupil)
end

-- Head with skull, jaw, eyes, teeth and head features. Returns the skull part.
local function buildHead(ctx: Ctx, attachTo: BasePart, at: CFrame, len: number, motorName: string): BasePart
	local L = ctx.Look
	local h = len * 0.55
	local w = len * 0.5
	if L.Beak or L.LongSnout then
		h *= 0.75
		w *= 0.8
	end
	local skull = part(ctx, "Skull", Vector3.new(w, h, len), at * CFrame.new(0, 0, -len / 2), L.Primary, "Head")
	motor(motorName, attachTo, skull, at)
	local snoutLen = if L.LongSnout then len * 0.9 elseif L.Beak then len * 0.5 else len * 0.35
	local snout = part(ctx, "Snout", Vector3.new(w * 0.7, h * 0.55, snoutLen), skull.CFrame * CFrame.new(0, h * 0.1, -len / 2 - snoutLen / 2 + 0.05), if L.Beak then shade(L.Secondary, 0.8) else L.Primary, "Head")
	weld(skull, snout)
	local jawLen = len * 0.85 + snoutLen * 0.8
	local jawAt = skull.CFrame * CFrame.new(0, -h * 0.35, len * 0.35)
	local jaw = part(ctx, "Jaw", Vector3.new(w * 0.75, h * 0.3, jawLen), jawAt * CFrame.new(0, -h * 0.1, -jawLen / 2), L.Secondary, "Head")
	motor("Jaw", skull, jaw, jawAt)
	if not L.Beak then
		for i = 1, 4 do
			for _, side in { -1, 1 } do
				local t = part(ctx, "Tooth", Vector3.new(w * 0.08, h * 0.18, w * 0.08), jaw.CFrame * CFrame.new(side * w * 0.3, h * 0.2, -jawLen / 2 + i * jawLen / 5), Color3.fromRGB(240, 235, 220), "Head", { CanQuery = false })
				weld(jaw, t)
			end
		end
	end
	local eyeSize = math.max(0.25, len * 0.14)
	for _, side in { -1, 1 } do
		eye(ctx, skull, Vector3.new(side * w * 0.48, h * 0.22, -len * 0.05), eyeSize)
	end
	-- Head features
	if L.BrowRidges then
		for _, side in { -1, 1 } do
			local r = part(ctx, "Brow", Vector3.new(w * 0.22, h * 0.25, len * 0.45), skull.CFrame * CFrame.new(side * w * 0.38, h * 0.5, -len * 0.05), shade(L.Primary, 0.8), "Crest")
			weld(skull, r)
		end
	end
	if L.Horns then
		local n = L.Horns
		if n >= 2 then
			for _, side in { -1, 1 } do
				local horn = part(ctx, "Horn", Vector3.new(len * 0.12, len * 0.12, len * (if n == 3 then 0.7 else 0.35)), skull.CFrame * CFrame.new(side * w * 0.35, h * 0.55, -len * 0.25) * CFrame.Angles(math.rad(35), 0, 0), Color3.fromRGB(230, 220, 200), "Crest")
				weld(skull, horn)
			end
		end
		if n == 3 then
			local nose = part(ctx, "NoseHorn", Vector3.new(len * 0.1, len * 0.1, len * 0.35), snout.CFrame * CFrame.new(0, h * 0.35, 0) * CFrame.Angles(math.rad(50), 0, 0), Color3.fromRGB(230, 220, 200), "Crest")
			weld(skull, nose)
		end
	end
	if L.Frill then
		local frill = part(ctx, "Frill", Vector3.new(w * 2.4, h * 2, len * 0.12), skull.CFrame * CFrame.new(0, h * 0.6, len * 0.5) * CFrame.Angles(math.rad(-25), 0, 0), L.Accent, "Crest")
		weld(skull, frill)
	end
	if L.Dome then
		local dome = part(ctx, "Dome", Vector3.new(w * 1.1, h * 0.9, len * 0.8), skull.CFrame * CFrame.new(0, h * 0.45, len * 0.1), L.Accent, "Crest", { Shape = Enum.PartType.Ball })
		weld(skull, dome)
	end
	if L.Crest == "Tube" then
		local c = part(ctx, "Crest", Vector3.new(w * 0.25, w * 0.25, len * 1.4), skull.CFrame * CFrame.new(0, h * 0.6, len * 0.6) * CFrame.Angles(math.rad(-25), 0, 0), L.Accent, "Crest")
		weld(skull, c)
	elseif L.Crest == "Back" then
		local c = part(ctx, "Crest", Vector3.new(w * 0.15, h * 0.8, len * 0.9), skull.CFrame * CFrame.new(0, h * 0.3, len * 0.8), L.Accent, "Crest")
		weld(skull, c)
	end
	if L.DoubleCrest then
		for _, side in { -1, 1 } do
			local c = part(ctx, "Crest", Vector3.new(w * 0.08, h * 0.7, len * 0.7), skull.CFrame * CFrame.new(side * w * 0.18, h * 0.6, -len * 0.1), L.Accent, "Crest")
			weld(skull, c)
		end
	end
	if L.GlowLure then
		local lure = part(ctx, "Lure", Vector3.one * len * 0.22, jaw.CFrame * CFrame.new(0, -h * 0.6, -jawLen * 0.3), L.Accent, "Head", { Shape = Enum.PartType.Ball, Material = Enum.Material.Neon })
		weld(jaw, lure)
		local light = Instance.new("PointLight")
		light.Color = L.Accent
		light.Range = 24
		light.Brightness = 1.4 -- v145 light budget (was 3 / 30)
		light.Shadows = false
		light.Parent = lure
	end
	return skull
end

local function buildTail(ctx: Ctx, at: CFrame, length: number, thickness: number)
	local L = ctx.Look
	local prev = ctx.Pelvis
	local joint = at
	local segLen = length / 3
	for i = 1, 3 do
		local t = thickness * (1 - (i - 1) * 0.3)
		local seg = part(ctx, "Tail" .. i, Vector3.new(t, t * 0.9, segLen), joint * CFrame.new(0, 0, segLen / 2), L.Primary, "Tail")
		if L.Stripes then
			local stripe = part(ctx, "Stripe", Vector3.new(t * 1.02, t * 0.3, segLen * 0.3), seg.CFrame * CFrame.new(0, t * 0.35, 0), L.Accent, "Tail")
			weld(seg, stripe)
		end
		motor("Tail" .. i, prev, seg, joint)
		prev = seg
		joint = joint * CFrame.new(0, 0, segLen)
		if i == 3 and L.Club then
			local club = part(ctx, "Club", Vector3.new(t * 3, t * 1.6, t * 2.2), joint, shade(L.Primary, 0.8), "Tail", { Shape = Enum.PartType.Ball })
			weld(seg, club)
		end
	end
end

-- Leg: thigh + shin + foot welded together, swung by a hip Motor6D.
local function buildLeg(ctx: Ctx, name: string, hip: CFrame, length: number, thickness: number, digitigrade: boolean)
	local L = ctx.Look
	local thighLen = length * 0.5
	local thigh = part(ctx, name .. "Thigh", Vector3.new(thickness, thighLen, thickness * 1.2), hip * CFrame.new(0, -thighLen / 2, if digitigrade then -thickness * 0.15 else 0), L.Primary, "Body")
	motor(name, ctx.Pelvis, thigh, hip)
	local shinLen = length * 0.55
	local shin = part(ctx, name .. "Shin", Vector3.new(thickness * 0.7, shinLen, thickness * 0.75), hip * CFrame.new(0, -thighLen - shinLen / 2 + thickness * 0.2, if digitigrade then thickness * 0.25 else 0), shade(L.Primary, 0.9), "Body")
	weld(thigh, shin)
	local foot = part(ctx, name .. "Foot", Vector3.new(thickness * 0.9, thickness * 0.3, thickness * 1.5), hip * CFrame.new(0, -length + thickness * 0.15, -thickness * 0.35), shade(L.Primary, 0.7), "Body")
	weld(thigh, foot)
	if L.Claws and digitigrade then
		local claw = part(ctx, "SickleClaw", Vector3.new(thickness * 0.15, thickness * 0.5, thickness * 0.35), foot.CFrame * CFrame.new(-thickness * 0.3, thickness * 0.3, 0) * CFrame.Angles(math.rad(-30), 0, 0), Color3.fromRGB(30, 30, 30), "Body")
		weld(thigh, claw)
	end
end

local function decorateBody(ctx: Ctx, body: BasePart, len: number, h: number, w: number)
	local L = ctx.Look
	local belly = part(ctx, "Belly", Vector3.new(w * 0.75, h * 0.25, len * 0.7), body.CFrame * CFrame.new(0, -h * 0.4, 0), L.Secondary, "Belly")
	weld(body, belly)
	if L.Stripes then
		for i = -1, 1 do
			local s = part(ctx, "Stripe", Vector3.new(w * 1.02, h * 0.15, len * 0.08), body.CFrame * CFrame.new(0, h * 0.25, i * len * 0.22), L.Accent, "Body")
			weld(body, s)
		end
	end
	if L.Feathers then
		for i = 1, 4 do
			local f = part(ctx, "Feather", Vector3.new(w * 0.25, h * 0.45, len * 0.12), body.CFrame * CFrame.new(0, h * 0.5, -len * 0.3 + i * len * 0.15) * CFrame.Angles(math.rad(-30), 0, 0), L.Accent, "Body")
			weld(body, f)
		end
	end
	if L.Sail then
		local sail = part(ctx, "Sail", Vector3.new(w * 0.12, h * 1.6, len * 0.85), body.CFrame * CFrame.new(0, h * 1.1, 0), L.Accent, "Crest", { Material = Enum.Material.Neon, Transparency = 0.2 })
		weld(body, sail)
	end
	if L.Plates then
		for i = -2, 2 do
			for _, side in { -1, 1 } do
				local plate = part(ctx, "Plate", Vector3.new(w * 0.2, h * 0.2, len * 0.1), body.CFrame * CFrame.new(side * w * 0.42, h * 0.45, i * len * 0.18) * CFrame.Angles(0, 0, side * math.rad(30)), L.Accent, "Body")
				weld(body, plate)
			end
		end
	end
	if L.Crystals then
		-- v113 Crystalback Geodon: a ridge of glowing gem spikes down the back, tilting out to the sides
		local gems = { L.Accent, Color3.fromRGB(90, 150, 255), Color3.fromRGB(255, 120, 210) }
		for i = -2, 2 do
			for _, side in { -1, 0, 1 } do
				if side == 0 or (i ~= -2 and i ~= 2) then
					local tall = h * (if side == 0 then 0.9 else 0.6) * (1 - math.abs(i) * 0.15)
					local gem = part(ctx, "Crystal", Vector3.new(w * 0.16, tall, w * 0.16),
						body.CFrame * CFrame.new(side * w * 0.3, h * 0.5 + tall * 0.4, i * len * 0.17) * CFrame.Angles(math.rad(i * 6), 0, side * math.rad(-28)) * CFrame.Angles(0, math.rad(45), 0),
						gems[(i + side + 6) % 3 + 1], "Body", { Material = Enum.Material.Neon, Transparency = 0.1 })
					weld(body, gem)
				end
			end
		end
		local light = Instance.new("PointLight")
		light.Color = L.Accent
		light.Range = math.max(14, len * 1.6)
		light.Brightness = 1.6
		light.Parent = body
	end
	if L.GlowCracks then
		-- v117: jagged lava veins (zig-zag pairs) running over the back and down the flanks
		for i = 1, 5 do
			local z = (i - 3) * len * 0.15
			local y = h * (if i % 2 == 0 then 0.18 else -0.05)
			for seg = -1, 1, 2 do
				local crack = part(ctx, "GlowCrack", Vector3.new(w * 0.56, h * 0.045, len * 0.035),
					body.CFrame * CFrame.new(seg * w * 0.24, y + seg * h * 0.06, z + seg * len * 0.02) * CFrame.Angles(0.25 * seg, (i % 3 - 1) * 0.25, 0.35 * seg),
					L.Accent, "Body", { Material = Enum.Material.Neon })
				weld(body, crack)
			end
		end
		-- a branching vein along the spine
		for i = -2, 2 do
			local vein = part(ctx, "GlowCrack", Vector3.new(w * 0.05, h * 0.04, len * 0.2),
				body.CFrame * CFrame.new(((i % 2) - 0.5) * w * 0.08, h * 0.5, i * len * 0.19) * CFrame.Angles(0, (if i % 2 == 0 then 0.3 else -0.3), 0),
				L.Accent, "Body", { Material = Enum.Material.Neon })
			weld(body, vein)
		end
	end
	if L.Shards then
		-- v117: cave-grown crystal shards poking out of the spine
		for i = -1, 2 do
			local tall = h * (0.45 - math.abs(i - 0.5) * 0.08)
			local gem = part(ctx, "Crystal", Vector3.new(w * 0.12, tall, w * 0.12),
				body.CFrame * CFrame.new(((i % 2) - 0.5) * w * 0.18, h * 0.5 + tall * 0.3, i * len * 0.2) * CFrame.Angles(math.rad(-20), 0, ((i % 2) - 0.5) * 0.6) * CFrame.Angles(0, math.rad(45), 0),
				L.Accent, "Body", { Material = Enum.Material.Neon, Transparency = 0.15 })
			weld(body, gem)
		end
	end
end

-- Forms ------------------------------------------------------------------------------------------

local forms = {}

forms.Biped = function(ctx: Ctx, s: number)
	local L = ctx.Look
	local slim = if L.Slim then 0.75 else 1
	local len, h, w = s * 1.0, s * 0.5 * slim, s * 0.45 * slim
	local legLen = s * (if L.Slim then 1.0 else 0.85)
	local hip = legLen + h * 0.15
	ctx.Model:SetAttribute("HipHeight", hip)
	local body = part(ctx, "Body", Vector3.new(w, h, len), CFrame.new(0, 0, 0) * CFrame.Angles(math.rad(-8), 0, 0), L.Primary, "Body", { Shape = Enum.PartType.Block })
	weld(ctx.Pelvis, body)
	decorateBody(ctx, body, len, h, w)
	for _, side in { -1, 1 } do
		buildLeg(ctx, if side < 0 then "LegL" else "LegR", CFrame.new(side * w * 0.42, -h * 0.2, len * 0.15), legLen, s * 0.18 * slim, true)
	end
	-- arms: shoulder -> upper arm -> forearm -> hand with claws, swung by ArmL / ArmR motors
	local armLen = s * (if L.BigClaws then 0.62 elseif L.BigHead then 0.24 elseif L.Slim then 0.4 else 0.5)
	local armT = s * (if L.BigClaws then 0.1 elseif L.BigHead then 0.07 else 0.085) * slim
	armT = math.max(armT, 0.22)
	for _, side in { -1, 1 } do
		local shoulder = CFrame.new(side * w * 0.47, -h * 0.12, -len * 0.34)
		local joint = shoulder * CFrame.Angles(math.rad(-8), 0, side * math.rad(12))
		local upLen = armLen * 0.48
		local upper = part(ctx, if side < 0 then "ArmLUpper" else "ArmRUpper", Vector3.new(armT, upLen, armT * 1.1), joint * CFrame.new(0, -upLen / 2, 0), L.Primary, "Body")
		motor(if side < 0 then "ArmL" else "ArmR", ctx.Pelvis, upper, joint)
		local cap = part(ctx, "Shoulder", Vector3.one * armT * 1.35, joint, L.Primary, "Body", { Shape = Enum.PartType.Ball })
		weld(upper, cap)
		local elbow = joint * CFrame.new(0, -upLen, 0) * CFrame.Angles(math.rad(75), 0, 0)
		local foreLen = armLen * 0.42
		local fore = part(ctx, "Forearm", Vector3.new(armT * 0.85, foreLen, armT * 0.9), elbow * CFrame.new(0, -foreLen / 2, 0), shade(L.Primary, 0.92), "Body")
		weld(upper, fore)
		local elbowBall = part(ctx, "Elbow", Vector3.one * armT * 0.95, elbow, shade(L.Primary, 0.92), "Body", { Shape = Enum.PartType.Ball })
		weld(upper, elbowBall)
		local wrist = elbow * CFrame.new(0, -foreLen, 0)
		local hand = part(ctx, "Hand", Vector3.new(armT * 1.1, armT * 0.7, armT * 0.9), wrist * CFrame.new(0, -armT * 0.25, 0), shade(L.Primary, 0.8), "Body")
		weld(upper, hand)
		local clawLen = if L.BigClaws then s * 0.36 else armT * 1.3
		local nClaws = if L.BigHead then 2 else 3
		for c = 1, nClaws do
			local off = (c - (nClaws + 1) / 2) * armT * 0.38
			local claw = part(ctx, "Claw", Vector3.new(armT * 0.22, clawLen, armT * 0.3), wrist * CFrame.new(off, -armT * 0.45, 0) * CFrame.Angles(math.rad(-35), 0, 0) * CFrame.new(0, -clawLen / 2, 0), Color3.fromRGB(235, 228, 210), "Body", { CanQuery = false })
			weld(upper, claw)
		end
	end
	local neckLen = s * 0.4 * (L.Neck or 1)
	local neckAt = CFrame.new(0, h * 0.25, -len * 0.45) * CFrame.Angles(math.rad(35 + ((L.Neck or 1) - 1) * 25), 0, 0)
	local neck = part(ctx, "NeckPart", Vector3.new(w * 0.45, w * 0.45, neckLen), neckAt * CFrame.new(0, 0, -neckLen / 2), L.Primary, "Body")
	motor("Neck", ctx.Pelvis, neck, neckAt)
	local headLen = s * 0.42 * (if L.BigHead then 1.35 elseif L.Slim then 0.8 else 1)
	local headAt = neckAt * CFrame.new(0, 0, -neckLen) * CFrame.Angles(math.rad(-35 - ((L.Neck or 1) - 1) * 25), 0, 0)
	buildHead(ctx, neck, headAt, headLen, "Head")
	buildTail(ctx, CFrame.new(0, h * 0.1, len * 0.45) * CFrame.Angles(math.rad(8), 0, 0), s * 1.15, w * 0.55)
end

forms.Quad = function(ctx: Ctx, s: number)
	local L = ctx.Look
	local len, h, w = s * 1.05, s * 0.55, s * 0.6
	if L.LowBody then
		h *= 0.75
		w *= 1.15
	end
	local legLen = s * (if L.LowBody then 0.35 else 0.5)
	local hip = legLen + h * 0.2
	ctx.Model:SetAttribute("HipHeight", hip)
	local body = part(ctx, "Body", Vector3.new(w, h, len), CFrame.new(), L.Primary, "Body", { Shape = Enum.PartType.Block })
	weld(ctx.Pelvis, body)
	decorateBody(ctx, body, len, h, w)
	for _, def in { { "LegFL", -1, -1 }, { "LegFR", 1, -1 }, { "LegBL", -1, 1 }, { "LegBR", 1, 1 } } do
		buildLeg(ctx, def[1], CFrame.new(def[2] * w * 0.38, -h * 0.3, def[3] * len * 0.35), legLen + h * 0.1, s * 0.2, false)
	end
	local neckLen = s * 0.2
	local neckAt = CFrame.new(0, -h * 0.05, -len * 0.48) * CFrame.Angles(math.rad(-10), 0, 0)
	local neck = part(ctx, "NeckPart", Vector3.new(w * 0.5, h * 0.55, neckLen), neckAt * CFrame.new(0, 0, -neckLen / 2), L.Primary, "Body")
	motor("Neck", ctx.Pelvis, neck, neckAt)
	buildHead(ctx, neck, neckAt * CFrame.new(0, 0, -neckLen) * CFrame.Angles(math.rad(10), 0, 0), s * 0.45, "Head")
	buildTail(ctx, CFrame.new(0, 0, len * 0.48) * CFrame.Angles(math.rad(10), 0, 0), s * 0.85, w * 0.4)
end

forms.Sauropod = function(ctx: Ctx, s: number)
	local L = ctx.Look
	local len, h, w = s * 0.6, s * 0.35, s * 0.32
	local legLen = s * 0.38
	ctx.Model:SetAttribute("HipHeight", legLen + h * 0.2)
	local body = part(ctx, "Body", Vector3.new(w, h, len), CFrame.new(), L.Primary, "Body", { Shape = Enum.PartType.Block })
	weld(ctx.Pelvis, body)
	decorateBody(ctx, body, len, h, w)
	for _, def in { { "LegFL", -1, -1 }, { "LegFR", 1, -1 }, { "LegBL", -1, 1 }, { "LegBR", 1, 1 } } do
		buildLeg(ctx, def[1], CFrame.new(def[2] * w * 0.35, -h * 0.3, def[3] * len * 0.32), legLen + h * 0.1, s * 0.11, false)
	end
	local neckLen = s * 0.95
	local neckAt = CFrame.new(0, h * 0.2, -len * 0.45) * CFrame.Angles(math.rad(45), 0, 0)
	local neck = part(ctx, "NeckPart", Vector3.new(w * 0.3, w * 0.3, neckLen), neckAt * CFrame.new(0, 0, -neckLen / 2), L.Primary, "Body")
	motor("Neck", ctx.Pelvis, neck, neckAt)
	buildHead(ctx, neck, neckAt * CFrame.new(0, 0, -neckLen) * CFrame.Angles(math.rad(-45), 0, 0), s * 0.12, "Head")
	buildTail(ctx, CFrame.new(0, h * 0.1, len * 0.45) * CFrame.Angles(math.rad(12), 0, 0), s * 1.0, w * 0.35)
end

forms.Flyer = function(ctx: Ctx, s: number)
	local L = ctx.Look
	local len, h, w = s * 0.4, s * 0.18, s * 0.18
	ctx.Model:SetAttribute("HipHeight", s * 0.35)
	local body = part(ctx, "Body", Vector3.new(w, h, len), CFrame.new(), L.Primary, "Body")
	weld(ctx.Pelvis, body)
	decorateBody(ctx, body, len, h, w)
	for _, side in { -1, 1 } do
		local wingAt = CFrame.new(side * w * 0.5, h * 0.3, -len * 0.1)
		local wing = part(ctx, if side < 0 then "WingLPart" else "WingRPart", Vector3.new(s * 0.8, s * 0.03, s * 0.35), wingAt * CFrame.new(side * s * 0.4, 0, len * 0.1), L.Secondary, "Body")
		motor(if side < 0 then "WingL" else "WingR", ctx.Pelvis, wing, wingAt)
		local membrane = part(ctx, "Membrane", Vector3.new(s * 0.75, s * 0.02, s * 0.28), wing.CFrame * CFrame.new(0, 0, s * 0.12), L.Accent, "Body", { Transparency = 0.15 })
		weld(wing, membrane)
	end
	local neckAt = CFrame.new(0, h * 0.3, -len * 0.5) * CFrame.Angles(math.rad(20), 0, 0)
	local neck = part(ctx, "NeckPart", Vector3.new(w * 0.4, w * 0.4, s * 0.15), neckAt * CFrame.new(0, 0, -s * 0.075), L.Primary, "Body")
	motor("Neck", ctx.Pelvis, neck, neckAt)
	ctx.Look = table.clone(L)
	ctx.Look.Beak = true
	buildHead(ctx, neck, neckAt * CFrame.new(0, 0, -s * 0.15) * CFrame.Angles(math.rad(-20), 0, 0), s * 0.3, "Head")
	for _, side in { -1, 1 } do
		buildLeg(ctx, if side < 0 then "LegL" else "LegR", CFrame.new(side * w * 0.3, -h * 0.4, len * 0.3), s * 0.18, s * 0.04, true)
	end
end

forms.Croc = function(ctx: Ctx, s: number)
	local L = ctx.Look
	local len, h, w = s * 1.1, s * 0.22, s * 0.38
	local legLen = s * 0.16
	ctx.Model:SetAttribute("HipHeight", legLen + h * 0.3)
	local body = part(ctx, "Body", Vector3.new(w, h, len), CFrame.new(), L.Primary, "Body")
	weld(ctx.Pelvis, body)
	decorateBody(ctx, body, len, h, w)
	for i = -2, 2 do
		local scute = part(ctx, "Scute", Vector3.new(w * 0.5, h * 0.2, len * 0.12), body.CFrame * CFrame.new(0, h * 0.55, i * len * 0.18), L.Accent, "Body")
		weld(body, scute)
	end
	for _, def in { { "LegFL", -1, -1 }, { "LegFR", 1, -1 }, { "LegBL", -1, 1 }, { "LegBR", 1, 1 } } do
		buildLeg(ctx, def[1], CFrame.new(def[2] * w * 0.6, -h * 0.2, def[3] * len * 0.3), legLen + h * 0.3, s * 0.09, false)
	end
	ctx.Look = table.clone(L)
	ctx.Look.LongSnout = true
	buildHead(ctx, ctx.Pelvis, CFrame.new(0, 0, -len * 0.5), s * 0.35, "Head")
	buildTail(ctx, CFrame.new(0, 0, len * 0.5), s * 0.95, w * 0.5)
end

-- Public -------------------------------------------------------------------------------------------

-- Blocky restyle: a rigged Blender model at ReplicatedStorage.DinoModels.<Species> (made at edit
-- time by Build/Voxel/DinoRig) replaces the procedural build. Same rig names, zones and attributes.
-- v122: a theme ("Candy" / "Toy" / "Ice") picks DinoModels.<Theme>_<Species> first (the fantasy
-- biomes' Gummy / Toy / Woolly dinos); the model keeps Species = the real species and gets Theme.
local function fromTemplate(species: string, def: any, s: number, theme: string?): Model?
	local folder = game:GetService("ReplicatedStorage"):FindFirstChild("DinoModels")
	local template = folder and theme and folder:FindFirstChild(theme .. "_" .. species)
	if not (template and template:IsA("Model")) then
		theme = nil
		template = folder and folder:FindFirstChild(species)
	end
	if not (template and template:IsA("Model")) then
		return nil
	end
	local model = template:Clone()
	local base = template:GetAttribute("Size") or def.Size
	local f = s / base
	if math.abs(f - 1) > 1e-3 then
		model:ScaleTo(f)
	end
	model.Name = species
	model:SetAttribute("Species", species)
	model:SetAttribute("Size", s)
	model:SetAttribute("Form", def.Form)
	model:SetAttribute("HipHeight", (template:GetAttribute("HipHeight") or base * 0.6) * f)
	model:SetAttribute("Theme", theme)
	-- v145: every blocky model gets the cartoon outline (the themed Ice_/Toy_/Candy_/Pirate_ variants
	-- were made without the attribute, so dinos in those biomes had none)
	model:SetAttribute("Outline", true)
	model:SetAttribute("AnimStyle", def.AnimStyle) -- v135 biome creatures: a themed walk (DinoClient)
	-- flyers: thin wings are hard to hit, so they get the same generous hitbox as the procedural build
	if def.Form == "Flyer" and not model:FindFirstChild("Hitbox") then
		local pelvis = model:FindFirstChild("Pelvis") :: BasePart?
		if pelvis then
			local hb = Instance.new("Part")
			hb.Name = "Hitbox"
			hb.Transparency = 1
			hb.Size = Vector3.new(s * 1.5, s * 0.45, s * 0.9)
			hb.CFrame = pelvis.CFrame
			hb.CanCollide = false
			hb.CanTouch = false
			hb.CanQuery = true
			hb.Massless = true
			hb:SetAttribute("Zone", "Body")
			hb.Parent = model
			weld(pelvis, hb)
		end
	end
	return model
end

-- Builds the dino model. Size override (e.g. Beastmaster pets) is optional; theme picks a themed model.
function DinoBuilder.Build(species: string, sizeOverride: number?, theme: string?): Model
	local def = Dinos.List[species]
	assert(def, "Unknown species " .. tostring(species))
	local s = (sizeOverride or def.Size)
	local templated = fromTemplate(species, def, s, theme)
	if templated then
		return templated
	end
	local model = Instance.new("Model")
	model.Name = species
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Transparency = 1
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.Size = Vector3.new(s * 0.5, s * 0.5, s * 1)
	root.CFrame = CFrame.new()
	root.Parent = model
	model.PrimaryPart = root
	-- Pelvis: invisible, sits at the root and carries the whole body. The client animator moves
	-- it (bob, lean, bank, lunge, fall over) through the "Pelvis" Motor6D.
	local pelvis = Instance.new("Part")
	pelvis.Name = "Pelvis"
	pelvis.Transparency = 1
	pelvis.Size = Vector3.one * 0.4
	pelvis.CanCollide = false
	pelvis.CanQuery = false
	pelvis.CanTouch = false
	pelvis.Massless = true
	pelvis.CFrame = root.CFrame
	pelvis.Parent = model
	local pm = Instance.new("Motor6D")
	pm.Name = "Pelvis"
	pm.Part0 = root
	pm.Part1 = pelvis
	pm.Parent = root
	local ctx: Ctx = { Model = model, Root = root, Pelvis = pelvis, Look = def.Look or {}, Def = def, Parts = {} }
	local build = forms[def.Form] or forms.Biped
	build(ctx, s)
	-- Flyers: thin wings are nearly impossible to hit, so give them a generous invisible hitbox.
	if def.Form == "Flyer" then
		local hb = Instance.new("Part")
		hb.Name = "Hitbox"
		hb.Transparency = 1
		hb.Size = Vector3.new(s * 1.5, s * 0.45, s * 0.9)
		hb.CFrame = pelvis.CFrame
		hb.CanCollide = false
		hb.CanTouch = false
		hb.CanQuery = true
		hb.Massless = true
		hb:SetAttribute("Zone", "Body")
		hb.Parent = model
		weld(pelvis, hb)
	end
	model:SetAttribute("Species", species)
	model:SetAttribute("Size", s)
	model:SetAttribute("Form", def.Form)
	return model
end

return DinoBuilder
