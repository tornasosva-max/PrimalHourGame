-- BackpackBuilder: the backpack model worn on your back (and shown in the shop).
-- Origin = the middle of the wearer's back; -Z faces into the back, +Z away from it.
-- A glass amber canister on the right side has an "AmberFill" part whose height shows how full
-- the bag is (BackpackBuilder.SetFill).
-- v128 blocky cartoon restyle: chunky boxes in flat bright colours, studs on the lid, pixel-round
-- bedroll, and the model is tagged for the black cartoon outline (BlockKit.Ink).

local Backpacks = require(script.Parent.Parent.Config.Backpacks)
local BlockKit = require(script.Parent.BlockKit)

local BackpackBuilder = {}

local STRAP = Color3.fromRGB(58, 48, 40)
local METAL = Color3.fromRGB(178, 186, 200)
local INK = Color3.fromRGB(28, 28, 36)
local AMBER = Color3.fromRGB(255, 160, 30)

local FILL_HEIGHT = 1.3

-- a little brighter and more saturated: the cartoon version of a config colour
local function pop(c: Color3): Color3
	local h, s, v = c:ToHSV()
	return Color3.fromHSV(h, math.min(1, s * 1.12), math.min(1, v * 1.22 + 0.05))
end

function BackpackBuilder.Build(id: string): Model
	local def = Backpacks.List[id] or Backpacks.List.FieldSatchel
	local s = def.Scale or 1
	local model = Instance.new("Model")
	model.Name = "PH_Backpack"
	local root = Instance.new("Part")
	root.Name = "PackRoot"
	root.Size = Vector3.new(0.2, 0.2, 0.2)
	root.Transparency = 1
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.Massless = true
	root.CFrame = CFrame.new()
	root.Parent = model
	model.PrimaryPart = root

	local function p(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, extra: { [string]: any }?)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size * s
		part.CFrame = CFrame.new(cf.Position * s) * cf.Rotation
		part.Color = color
		part.Material = if mat == Enum.Material.Neon or mat == Enum.Material.Glass then mat else Enum.Material.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CastShadow = false
		if extra then
			for k, v in extra do
				(part :: any)[k] = v
			end
		end
		part.Parent = model
		local w = Instance.new("WeldConstraint")
		w.Part0 = root
		w.Part1 = part
		w.Parent = part
		return part
	end
	local function boxFn(name: string)
		return function(size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?)
			return p(name, size, cf, color, mat)
		end
	end

	local body, accent = pop(def.Body), pop(def.Accent)
	local bodyD = BlockKit.Shade(body, 0.8)
	-- main bag + lid + front pocket
	p("Bag", Vector3.new(1.1, 1.35, 0.6), CFrame.new(0, 0, 0.35), body)
	p("Lid", Vector3.new(1.16, 0.3, 0.68), CFrame.new(0, 0.72, 0.36), bodyD, nil, { TopSurface = Enum.SurfaceType.Studs })
	p("LidEdge", Vector3.new(1.18, 0.08, 0.7), CFrame.new(0, 0.6, 0.36), accent)
	p("Pocket", Vector3.new(0.82, 0.56, 0.24), CFrame.new(0, -0.28, 0.74), bodyD)
	p("PocketFlap", Vector3.new(0.86, 0.16, 0.28), CFrame.new(0, 0.02, 0.75), accent)
	p("PocketTab", Vector3.new(0.16, 0.16, 0.06), CFrame.new(0, -0.08, 0.9), METAL)
	-- compression straps
	for _, x in { -0.3, 0.3 } do
		p("Strap", Vector3.new(0.12, 1.38, 0.64), CFrame.new(x, 0, 0.36), STRAP)
		p("Buckle", Vector3.new(0.18, 0.14, 0.06), CFrame.new(x, 0.2, 0.69), METAL)
	end
	-- shoulder straps curling over the shoulders to the front
	for _, x in { -0.42, 0.42 } do
		p("ShoulderStrap", Vector3.new(0.2, 0.14, 0.9), CFrame.new(x, 0.78, -0.25) * CFrame.Angles(math.rad(-15), 0, 0), STRAP)
		p("FrontStrap", Vector3.new(0.18, 1.0, 0.1), CFrame.new(x, 0.25, -0.85), STRAP)
	end
	-- bedroll on top (pixel round) with two ties
	BlockKit.Round(boxFn("Bedroll"), 1.3, 0.4, CFrame.new(0, 0.98, 0.35) * CFrame.Angles(0, math.rad(90), 0), accent:Lerp(body, 0.45))
	for _, x in { -0.4, 0.4 } do
		p("BedrollTie", Vector3.new(0.08, 0.44, 0.44), CFrame.new(x, 0.98, 0.35), STRAP)
	end
	-- amber canister on the right side (fills up with what you carry)
	p("Canister", Vector3.new(0.42, FILL_HEIGHT + 0.12, 0.42), CFrame.new(0.68, -0.05, 0.35), Color3.fromRGB(210, 230, 245), Enum.Material.Glass, { Transparency = 0.55 })
	p("CanisterCap", Vector3.new(0.48, 0.12, 0.48), CFrame.new(0.68, FILL_HEIGHT / 2 + 0.03, 0.35), METAL)
	p("CanisterBase", Vector3.new(0.48, 0.12, 0.48), CFrame.new(0.68, -FILL_HEIGHT / 2 - 0.13, 0.35), METAL)
	local fill = p("AmberFill", Vector3.new(0.34, 0.02, 0.34), CFrame.new(0.68, -FILL_HEIGHT / 2 - 0.05, 0.35), AMBER, Enum.Material.Neon)
	fill:SetAttribute("Scale", s)
	-- tier extras
	if id == "ExpeditionPack" or id == "HaulerFrame" or id == "ChronosVault" then
		p("SidePouch", Vector3.new(0.26, 0.6, 0.46), CFrame.new(-0.68, -0.25, 0.35), bodyD)
		p("SidePouchFlap", Vector3.new(0.28, 0.14, 0.48), CFrame.new(-0.68, 0.02, 0.35), accent)
		p("Cooler", Vector3.new(0.62, 0.36, 0.46), CFrame.new(0, -0.82, 0.42), Color3.fromRGB(240, 242, 246), nil, { TopSurface = Enum.SurfaceType.Studs })
		p("CoolerLid", Vector3.new(0.64, 0.1, 0.48), CFrame.new(0, -0.66, 0.42), Color3.fromRGB(70, 150, 255))
	end
	if id == "HaulerFrame" then
		for _, x in { -0.6, 0.6 } do
			p("FrameRail", Vector3.new(0.12, 2.0, 0.12), CFrame.new(x, 0.1, 0.05), METAL)
		end
		p("FrameBar", Vector3.new(1.32, 0.12, 0.12), CFrame.new(0, 1.1, 0.05), METAL)
		p("Crate", Vector3.new(0.9, 0.55, 0.55), CFrame.new(0, 1.42, 0.4), Color3.fromRGB(200, 140, 80), nil, { TopSurface = Enum.SurfaceType.Studs })
		for _, x in { -0.3, 0.3 } do
			p("CratePlank", Vector3.new(0.08, 0.57, 0.57), CFrame.new(x, 1.42, 0.4), Color3.fromRGB(150, 96, 52))
		end
	end
	if id == "ChronosVault" then
		local core = BlockKit.Knob(boxFn("Core"), 0.42, CFrame.new(0, 0.1, 0.7), accent, Enum.Material.Neon)
		-- square ring (a diamond) round the core
		local ring = CFrame.new(0, 0.1, 0.68) * CFrame.Angles(0, 0, math.rad(45))
		for k = 0, 3 do
			p("CoreRing", Vector3.new(0.6, 0.09, 0.09), ring * CFrame.Angles(0, 0, k * math.pi / 2) * CFrame.new(0, 0.3, 0), METAL)
		end
		local light = Instance.new("PointLight")
		light.Color = accent
		light.Range = 8
		light.Brightness = 1
		light.Parent = core
	end
	BlockKit.Ink(model)
	return model
end

-- k = 0..1 how full the bag is (by Amber).
function BackpackBuilder.SetFill(model: Model, k: number)
	local fill = model:FindFirstChild("AmberFill") :: BasePart?
	local root = model.PrimaryPart
	if not fill or not root then
		return
	end
	local s = fill:GetAttribute("Scale") or 1
	k = math.clamp(k, 0, 1)
	local h = math.max(0.02, FILL_HEIGHT * k) * s
	local weld = fill:FindFirstChildOfClass("WeldConstraint")
	if weld then
		weld.Enabled = false
	end
	fill.Size = Vector3.new(0.34 * s, h, 0.34 * s)
	fill.CFrame = root.CFrame * CFrame.new(0.68 * s, (-FILL_HEIGHT / 2 - 0.05) * s + h / 2, 0.35 * s)
	if weld then
		weld.Enabled = true
	end
end

return BackpackBuilder
