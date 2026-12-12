-- ClassGear (v142): the hat, face piece, armband and hip item each class wears.
-- Shared: ClassService welds it onto your real character when your class changes, and the class
-- picker (UI.ClassPicker) puts it on the copy of you standing on the stand. Plain blocky parts: no
-- lights, no scripts, massless, not collidable and not hittable (tag ShotIgnore). The back (backpack)
-- and chest (armour) stay free. The Ranger, the starter class, keeps the classic look.
-- While a class hat is on, your avatar's own hats are hidden (hair stays); they come back with a
-- class that has no hat.

local CollectionService = game:GetService("CollectionService")

local ClassGear = {}

type Piece = { At: string, Size: Vector3, CF: CFrame, Color: Color3, Kind: string?, Mat: Enum.Material?, Wrap: boolean? }

local INK = Color3.fromRGB(34, 26, 24)
local BONE = Color3.fromRGB(240, 230, 204)
local LEATHER = Color3.fromRGB(105, 66, 40)
local GOLD = Color3.fromRGB(235, 185, 60)
local STEEL = Color3.fromRGB(165, 170, 180)
local NEON = Enum.Material.Neon

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local FACING = A(0, math.pi / 2, 0) -- a cylinder lying along Z: a disc facing forward
local UPRIGHT = A(0, 0, math.pi / 2) -- a cylinder standing up
local rad = math.rad

-- Anchors (piece.At):
--   Head   the top centre of the head (front = -Z)
--   Arm    the middle of the left upper arm; Wrap pieces add their X/Z to the arm's own size
--   ArmOut the outside face of the left upper arm
--   Hip    the right side of the lower torso
local function p(at: string, size: Vector3, cf: CFrame, color: Color3, kind: string?, mat: Enum.Material?): Piece
	return { At = at, Size = size, CF = cf, Color = color, Kind = kind, Mat = mat }
end

-- a horn / tooth / flame: two wedges back to back, pointing +Y of cf
local function spike(list: { Piece }, at: string, cf: CFrame, t: number, w: number, h: number, color: Color3, mat: Enum.Material?)
	table.insert(list, p(at, V(t, h, w / 2), cf * C(0, h / 2, -w / 4), color, "Wedge", mat))
	table.insert(list, p(at, V(t, h, w / 2), cf * C(0, h / 2, w / 4) * A(0, math.pi, 0), color, "Wedge", mat))
end

local GEAR: { [string]: { Piece } } = {}
GEAR.Ranger = {}

do -- Field Medic: head mirror band, red-cross armband, med pouch
	local L: { Piece } = {}
	local WHITE = Color3.fromRGB(245, 245, 242)
	local RED = Color3.fromRGB(220, 45, 45)
	table.insert(L, p("Head", V(1.28, 0.2, 1.28), C(0, -0.32, 0), WHITE))
	table.insert(L, p("Head", V(0.08, 0.62, 0.62), C(0, -0.16, -0.68) * FACING, Color3.fromRGB(95, 100, 112), "Cyl"))
	table.insert(L, p("Head", V(0.06, 0.48, 0.48), C(0, -0.16, -0.72) * FACING, Color3.fromRGB(215, 232, 245), "Cyl"))
	table.insert(L, p("Head", V(0.12, 0.12, 0.04), C(0, -0.16, -0.76), INK))
	table.insert(L, { At = "Arm", Wrap = true, Size = V(0.08, 0.34, 0.08), CF = C(0, 0.12, 0), Color = WHITE })
	table.insert(L, p("ArmOut", V(0.04, 0.26, 0.08), C(0, 0.12, 0), RED))
	table.insert(L, p("ArmOut", V(0.04, 0.08, 0.26), C(0, 0.12, 0), RED))
	table.insert(L, p("Hip", V(0.36, 0.56, 0.7), C(0.18, -0.36, 0), WHITE))
	table.insert(L, p("Hip", V(0.38, 0.16, 0.72), C(0.18, -0.1, 0), RED))
	table.insert(L, p("Hip", V(0.04, 0.28, 0.08), C(0.38, -0.42, 0), RED))
	table.insert(L, p("Hip", V(0.04, 0.08, 0.28), C(0.38, -0.42, 0), RED))
	GEAR.FieldMedic = L
end

do -- Wrangler: cowboy hat with curled brim, lasso on the hip
	local L: { Piece } = {}
	local HAT = Color3.fromRGB(175, 112, 60)
	local HAT_D = Color3.fromRGB(135, 84, 44)
	local ROPE = Color3.fromRGB(218, 182, 120)
	table.insert(L, p("Head", V(1.7, 0.1, 1.9), C(0, -0.22, 0), HAT_D))
	for _, s in { -1, 1 } do
		table.insert(L, p("Head", V(0.46, 0.1, 1.9), C(s * 1.04, -0.13, 0) * A(0, 0, rad(28 * s)), HAT_D))
	end
	table.insert(L, p("Head", V(1.22, 0.62, 1.25), C(0, 0.12, 0), HAT))
	table.insert(L, p("Head", V(0.3, 0.1, 0.95), C(0, 0.46, 0), HAT_D))
	table.insert(L, p("Head", V(1.27, 0.14, 1.3), C(0, -0.1, 0), Color3.fromRGB(60, 35, 22)))
	table.insert(L, p("Head", V(0.18, 0.14, 0.05), C(0, -0.1, -0.67), GOLD))
	table.insert(L, p("Hip", V(0.16, 1.0, 1.0), C(0.1, -0.45, 0), ROPE, "Cyl"))
	table.insert(L, p("Hip", V(0.18, 0.58, 0.58), C(0.1, -0.45, 0), Color3.fromRGB(120, 84, 50), "Cyl"))
	table.insert(L, p("Hip", V(0.22, 0.24, 0.24), C(0.12, 0.02, 0), ROPE))
	GEAR.Wrangler = L
end

do -- Paleo-Engineer: yellow hard hat with a headlamp, goggles, wrench on the hip
	local L: { Piece } = {}
	local YEL = Color3.fromRGB(250, 200, 40)
	table.insert(L, p("Head", V(1.3, 0.5, 1.32), C(0, 0.06, 0), YEL))
	table.insert(L, p("Head", V(1.0, 0.2, 1.04), C(0, 0.4, 0), Color3.fromRGB(255, 215, 75)))
	table.insert(L, p("Head", V(0.22, 0.12, 1.36), C(0, 0.54, 0), Color3.fromRGB(232, 178, 30)))
	table.insert(L, p("Head", V(1.46, 0.1, 1.62), C(0, -0.18, -0.08), Color3.fromRGB(240, 185, 30)))
	table.insert(L, p("Head", V(0.38, 0.28, 0.12), C(0, 0.1, -0.72), Color3.fromRGB(52, 52, 60)))
	table.insert(L, p("Head", V(0.26, 0.18, 0.04), C(0, 0.1, -0.79), Color3.fromRGB(255, 246, 205), nil, NEON))
	table.insert(L, p("Head", V(1.27, 0.16, 1.27), C(0, -0.4, 0), Color3.fromRGB(42, 38, 38)))
	for _, s in { -1, 1 } do
		table.insert(L, p("Head", V(0.38, 0.3, 0.12), C(s * 0.24, -0.4, -0.66), Color3.fromRGB(210, 120, 40)))
		table.insert(L, p("Head", V(0.26, 0.2, 0.04), C(s * 0.24, -0.4, -0.73), Color3.fromRGB(110, 205, 235)))
	end
	table.insert(L, p("Hip", V(0.08, 0.9, 0.16), C(0.06, -0.5, -0.1), STEEL))
	table.insert(L, p("Hip", V(0.08, 0.3, 0.42), C(0.06, -0.02, -0.1), STEEL))
	table.insert(L, p("Hip", V(0.1, 0.14, 0.14), C(0.06, 0.08, -0.1), INK))
	table.insert(L, p("Hip", V(0.12, 0.16, 0.3), C(0.04, -0.16, -0.1), LEATHER))
	GEAR.PaleoEngineer = L
end

do -- Tracker: bucket hat with a feather, face bandana, binoculars
	local L: { Piece } = {}
	local OLIVE = Color3.fromRGB(98, 124, 62)
	table.insert(L, p("Head", V(1.28, 0.42, 1.28), C(0, 0.04, 0), OLIVE))
	table.insert(L, p("Head", V(1.72, 0.08, 1.72), C(0, -0.18, 0), Color3.fromRGB(80, 104, 50)))
	table.insert(L, p("Head", V(1.3, 0.12, 1.3), C(0, -0.1, 0), Color3.fromRGB(62, 48, 32)))
	spike(L, "Head", C(0.68, -0.08, 0.25) * A(rad(-22), 0, rad(-12)), 0.06, 0.24, 0.75, Color3.fromRGB(235, 95, 50))
	table.insert(L, p("Head", V(1.27, 0.4, 1.27), C(0, -0.92, 0), Color3.fromRGB(40, 92, 74)))
	table.insert(L, p("Head", V(0.26, 0.26, 0.12), C(0, -0.86, 0.68), Color3.fromRGB(32, 74, 60)))
	for _, z in { -0.17, 0.17 } do
		table.insert(L, p("Hip", V(0.55, 0.26, 0.26), C(0.15, -0.42, z) * UPRIGHT, Color3.fromRGB(52, 56, 62), "Cyl"))
		table.insert(L, p("Hip", V(0.06, 0.2, 0.2), C(0.15, -0.7, z) * UPRIGHT, Color3.fromRGB(110, 205, 235), "Cyl"))
	end
	table.insert(L, p("Hip", V(0.2, 0.12, 0.36), C(0.15, -0.3, 0), Color3.fromRGB(40, 42, 46)))
	GEAR.Tracker = L
end

do -- Pyro-Vulcanist: welding helmet with a glowing visor slit and a flame crest, fuel can
	local L: { Piece } = {}
	table.insert(L, p("Head", V(1.32, 0.46, 1.32), C(0, 0.02, 0), Color3.fromRGB(180, 58, 34)))
	table.insert(L, p("Head", V(1.12, 0.62, 0.12), C(0, -0.6, -0.68), Color3.fromRGB(56, 48, 48)))
	table.insert(L, p("Head", V(0.86, 0.14, 0.04), C(0, -0.55, -0.75), Color3.fromRGB(255, 140, 40), nil, NEON))
	for _, s in { -1, 1 } do
		table.insert(L, p("Head", V(0.1, 0.24, 0.24), C(s * 0.66, -0.32, -0.5), Color3.fromRGB(70, 60, 58)))
	end
	spike(L, "Head", C(0, 0.22, 0.12) * A(rad(-14), 0, 0), 0.14, 0.62, 0.58, Color3.fromRGB(255, 120, 30))
	spike(L, "Head", C(0, 0.22, -0.26) * A(rad(-14), 0, 0), 0.16, 0.4, 0.36, Color3.fromRGB(255, 205, 50))
	table.insert(L, p("Hip", V(0.8, 0.5, 0.5), C(0.25, -0.45, 0) * UPRIGHT, Color3.fromRGB(210, 45, 35), "Cyl"))
	table.insert(L, p("Hip", V(0.12, 0.52, 0.52), C(0.25, -0.45, 0) * UPRIGHT, Color3.fromRGB(255, 200, 40), "Cyl"))
	table.insert(L, p("Hip", V(0.14, 0.24, 0.24), C(0.25, 0.0, 0) * UPRIGHT, Color3.fromRGB(60, 55, 55), "Cyl"))
	GEAR.PyroVulcanist = L
end

do -- Apex Hunter: pith helmet with a trophy tooth, big knife on the hip
	local L: { Piece } = {}
	local KHAKI = Color3.fromRGB(212, 192, 142)
	table.insert(L, p("Head", V(1.3, 0.5, 1.36), C(0, 0.06, 0), KHAKI))
	table.insert(L, p("Head", V(0.98, 0.2, 1.04), C(0, 0.4, 0), Color3.fromRGB(222, 204, 155)))
	table.insert(L, p("Head", V(0.2, 0.12, 0.2), C(0, 0.56, 0), Color3.fromRGB(196, 176, 128)))
	table.insert(L, p("Head", V(1.76, 0.1, 1.9), C(0, -0.2, 0), Color3.fromRGB(196, 176, 126)))
	table.insert(L, p("Head", V(1.33, 0.14, 1.4), C(0, -0.1, 0), Color3.fromRGB(110, 70, 40)))
	spike(L, "Head", C(0.69, -0.04, 0.15) * A(0, 0, math.pi), 0.08, 0.2, 0.34, BONE)
	table.insert(L, p("Hip", V(0.14, 0.9, 0.3), C(0.1, -0.55, 0), LEATHER))
	table.insert(L, p("Hip", V(0.16, 0.36, 0.18), C(0.1, 0.05, 0), BONE))
	table.insert(L, p("Hip", V(0.2, 0.08, 0.42), C(0.1, -0.12, 0), GOLD))
	GEAR.ApexHunter = L
end

do -- Chronoshifter: brass goggles with glowing lenses, a floating clock ring, pocket watch
	local L: { Piece } = {}
	local BRASS = Color3.fromRGB(215, 165, 70)
	local CYAN = Color3.fromRGB(70, 230, 255)
	table.insert(L, p("Head", V(1.27, 0.16, 1.27), C(0, -0.34, 0), Color3.fromRGB(72, 50, 40)))
	for _, s in { -1, 1 } do
		table.insert(L, p("Head", V(0.16, 0.38, 0.38), C(s * 0.24, -0.34, -0.68) * FACING, BRASS, "Cyl"))
		table.insert(L, p("Head", V(0.06, 0.26, 0.26), C(s * 0.24, -0.34, -0.77) * FACING, CYAN, "Cyl", NEON))
	end
	for i = 0, 7 do
		local a = i * math.pi / 4
		table.insert(L, p("Head", V(0.34, 0.1, 0.12), C(math.sin(a) * 0.8, 0.34, math.cos(a) * 0.8) * A(0, a, 0), GOLD))
		if i % 2 == 0 then
			table.insert(L, p("Head", V(0.13, 0.13, 0.13), C(math.sin(a) * 0.8, 0.45, math.cos(a) * 0.8) * A(0, a, 0), CYAN, nil, NEON))
		end
	end
	table.insert(L, p("Hip", V(0.12, 0.6, 0.6), C(0.08, -0.35, 0), GOLD, "Cyl"))
	table.insert(L, p("Hip", V(0.06, 0.46, 0.46), C(0.15, -0.35, 0), Color3.fromRGB(246, 240, 225), "Cyl"))
	table.insert(L, p("Hip", V(0.04, 0.2, 0.04), C(0.19, -0.29, 0), INK))
	table.insert(L, p("Hip", V(0.06, 0.32, 0.06), C(0.06, 0.0, 0), GOLD))
	GEAR.Chronoshifter = L
end

do -- Beastmaster: a dino skull worn as a helmet (snout, teeth, horns), claw charm on the hip
	local L: { Piece } = {}
	local DARK_BONE = Color3.fromRGB(200, 184, 148)
	table.insert(L, p("Head", V(1.36, 0.5, 1.4), C(0, 0.04, 0), BONE))
	table.insert(L, p("Head", V(0.92, 0.36, 0.7), C(0, -0.02, -0.95), Color3.fromRGB(246, 238, 214)))
	table.insert(L, p("Head", V(0.5, 0.12, 0.3), C(0, 0.2, -1.1), DARK_BONE))
	for _, s in { -1, 1 } do
		table.insert(L, p("Head", V(0.2, 0.06, 0.2), C(s * 0.28, 0.17, -0.82), INK))
		spike(L, "Head", C(s * 0.45, 0.26, 0.3) * A(rad(-25), 0, rad(-20 * s)), 0.16, 0.3, 0.55, DARK_BONE)
	end
	for _, x in { -0.3, 0, 0.3 } do
		spike(L, "Head", C(x, -0.2, -1.2) * A(0, 0, math.pi), 0.08, 0.12, 0.22, Color3.fromRGB(255, 252, 240))
	end
	table.insert(L, p("Hip", V(0.06, 0.4, 0.06), C(0.08, -0.2, 0), LEATHER))
	for _, z in { -0.16, 0, 0.16 } do
		spike(L, "Hip", C(0.1, -0.4, z) * A(0, 0, math.pi), 0.08, 0.14, 0.32, BONE)
	end
	table.insert(L, p("Hip", V(0.3, 0.3, 0.5), C(0.16, -0.04, 0), Color3.fromRGB(120, 82, 52)))
	GEAR.Beastmaster = L
end

ClassGear.List = GEAR

local function anchorOf(character: Model, at: string): (BasePart?, CFrame)
	if at == "Head" then
		local head = character:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			return head, C(0, head.Size.Y / 2, 0)
		end
	elseif at == "Arm" or at == "ArmOut" then
		local arm = character:FindFirstChild("LeftUpperArm") or character:FindFirstChild("Left Arm")
		if arm and arm:IsA("BasePart") then
			local y = if arm.Name == "Left Arm" then arm.Size.Y / 2 - 0.45 else 0
			if at == "ArmOut" then
				return arm, C(-(arm.Size.X / 2 + 0.06), y, 0)
			end
			return arm, C(0, y, 0)
		end
	elseif at == "Hip" then
		local lower = character:FindFirstChild("LowerTorso")
		if lower and lower:IsA("BasePart") then
			return lower, C(lower.Size.X / 2, 0, 0)
		end
		local torso = character:FindFirstChild("Torso")
		if torso and torso:IsA("BasePart") then
			return torso, C(torso.Size.X / 2, -torso.Size.Y / 2 + 0.2, 0)
		end
	end
	return nil, CFrame.identity
end

local function make(kind: string?): BasePart
	local part: BasePart
	if kind == "Wedge" then
		part = Instance.new("WedgePart")
	else
		local pt = Instance.new("Part")
		if kind == "Cyl" then
			pt.Shape = Enum.PartType.Cylinder
		end
		part = pt
	end
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

local function isHat(acc: Accessory, handle: BasePart): boolean
	return acc.AccessoryType == Enum.AccessoryType.Hat or handle:FindFirstChild("HatAttachment") ~= nil
end

local function setHats(character: Model, hide: boolean)
	character:SetAttribute("PH_HideHats", hide or nil)
	for _, acc in character:GetChildren() do
		if acc:IsA("Accessory") then
			local handle = acc:FindFirstChild("Handle")
			if handle and handle:IsA("BasePart") and isHat(acc, handle) then
				local saved = handle:GetAttribute("PH_Hat")
				if hide then
					if saved == nil then
						handle:SetAttribute("PH_Hat", handle.Transparency)
					end
					handle.Transparency = 1
				elseif saved ~= nil then
					handle.Transparency = saved
					handle:SetAttribute("PH_Hat", nil)
				end
			end
		end
	end
end

-- Puts classId's gear on a character (replacing any other class's gear). Safe to call again: the same
-- class is left alone. Returns the gear model (nil for a class with no gear).
function ClassGear.Apply(character: Model, classId: string?): Model?
	local old = character:FindFirstChild("PH_ClassGear")
	if old then
		if old:GetAttribute("ClassId") == classId then
			return old :: Model
		end
		old:Destroy()
	end
	local list = GEAR[classId or ""]
	local hasHat = false
	local model: Model? = nil
	if list and #list > 0 then
		local head = character:FindFirstChild("Head")
		local k = if head and head:IsA("BasePart") then math.clamp(head.Size.Y / 1.2, 0.6, 2) else 1
		local m = Instance.new("Model")
		m.Name = "PH_ClassGear"
		m:SetAttribute("ClassId", classId)
		for _, piece in list do
			local anchor, base = anchorOf(character, piece.At)
			if anchor then
				local part = make(piece.Kind)
				part.Name = piece.At .. "Gear"
				part.Size = if piece.Wrap
					then V(anchor.Size.X + piece.Size.X, piece.Size.Y * k, anchor.Size.Z + piece.Size.Z)
					else piece.Size * k
				part.Color = piece.Color
				if piece.Mat then
					part.Material = piece.Mat
				end
				local off = base * (C(piece.CF.Position * k) * piece.CF.Rotation)
				part.CFrame = anchor.CFrame * off
				local weld = Instance.new("Weld")
				weld.Part0 = anchor
				weld.Part1 = part
				weld.C0 = off
				weld.Parent = part
				part.Parent = m
				if piece.At == "Head" then
					hasHat = true
				end
			end
		end
		CollectionService:AddTag(m, "ShotIgnore")
		m.Parent = character
		model = m
	end
	setHats(character, hasHat)
	-- hats that load in later (avatar appearance) are hidden too while a class hat is on
	if not character:GetAttribute("PH_HatWatch") then
		character:SetAttribute("PH_HatWatch", true)
		character.ChildAdded:Connect(function(child)
			if child:IsA("Accessory") and character:GetAttribute("PH_HideHats") then
				task.defer(setHats, character, true)
			end
		end)
	end
	return model
end

return ClassGear
