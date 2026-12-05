-- BackpackBuilder: the backpack model worn on your back (and shown in the shop).
-- Origin = the middle of the wearer's back; -Z faces into the back, +Z away from it.
-- A glass amber canister on the right side has an "AmberFill" part whose height shows how full
-- the bag is (BackpackBuilder.SetFill).

local Backpacks = require(script.Parent.Parent.Config.Backpacks)

local BackpackBuilder = {}

local STRAP = Color3.fromRGB(40, 36, 30)
local METAL = Color3.fromRGB(110, 112, 116)
local AMBER = Color3.fromRGB(255, 150, 30)

local FILL_HEIGHT = 1.3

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

	local function p(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, shape: Enum.PartType?, extra: { [string]: any }?)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size * s
		part.CFrame = CFrame.new(cf.Position * s) * cf.Rotation
		part.Color = color
		part.Material = mat or Enum.Material.Fabric
		if shape then
			part.Shape = shape
		end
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

	local body, accent = def.Body, def.Accent
	-- main bag + lid + front pocket
	p("Bag", Vector3.new(1.1, 1.35, 0.6), CFrame.new(0, 0, 0.35), body)
	p("Lid", Vector3.new(1.14, 0.3, 0.66), CFrame.new(0, 0.72, 0.36) * CFrame.Angles(math.rad(-8), 0, 0), body:Lerp(Color3.new(0, 0, 0), 0.15))
	p("Pocket", Vector3.new(0.8, 0.55, 0.22), CFrame.new(0, -0.28, 0.73), body:Lerp(Color3.new(0, 0, 0), 0.1))
	p("PocketFlap", Vector3.new(0.82, 0.14, 0.25), CFrame.new(0, 0.02, 0.74), accent, Enum.Material.SmoothPlastic)
	-- compression straps
	for _, x in { -0.3, 0.3 } do
		p("Strap", Vector3.new(0.1, 1.38, 0.64), CFrame.new(x, 0, 0.36), STRAP)
		p("Buckle", Vector3.new(0.14, 0.12, 0.04), CFrame.new(x, 0.2, 0.69), METAL, Enum.Material.SmoothPlastic)
	end
	-- shoulder straps curling over the shoulders to the front
	for _, x in { -0.42, 0.42 } do
		p("ShoulderStrap", Vector3.new(0.18, 0.12, 0.9), CFrame.new(x, 0.78, -0.25) * CFrame.Angles(math.rad(-15), 0, 0), STRAP)
		p("FrontStrap", Vector3.new(0.16, 1.0, 0.08), CFrame.new(x, 0.25, -0.85), STRAP)
	end
	-- bedroll on top
	p("Bedroll", Vector3.new(1.3, 0.38, 0.38), CFrame.new(0, 0.98, 0.35), accent:Lerp(body, 0.5), Enum.Material.Fabric, Enum.PartType.Cylinder)
	-- amber canister on the right side (fills up with what you carry)
	p("Canister", Vector3.new(0.42, FILL_HEIGHT + 0.12, 0.42), CFrame.new(0.68, -0.05, 0.35), Color3.fromRGB(200, 210, 220), Enum.Material.Glass, nil, { Transparency = 0.55 })
	p("CanisterCap", Vector3.new(0.46, 0.1, 0.46), CFrame.new(0.68, FILL_HEIGHT / 2 + 0.03, 0.35), METAL, Enum.Material.SmoothPlastic)
	p("CanisterBase", Vector3.new(0.46, 0.1, 0.46), CFrame.new(0.68, -FILL_HEIGHT / 2 - 0.13, 0.35), METAL, Enum.Material.SmoothPlastic)
	local fill = p("AmberFill", Vector3.new(0.34, 0.02, 0.34), CFrame.new(0.68, -FILL_HEIGHT / 2 - 0.05, 0.35), AMBER, Enum.Material.Neon)
	fill:SetAttribute("Scale", s)
	-- tier extras
	if id == "ExpeditionPack" or id == "HaulerFrame" or id == "ChronosVault" then
		p("SidePouch", Vector3.new(0.25, 0.6, 0.45), CFrame.new(-0.68, -0.25, 0.35), body:Lerp(Color3.new(0, 0, 0), 0.1))
		p("Cooler", Vector3.new(0.6, 0.35, 0.45), CFrame.new(0, -0.82, 0.42), Color3.fromRGB(230, 230, 225), Enum.Material.SmoothPlastic)
	end
	if id == "HaulerFrame" then
		for _, x in { -0.6, 0.6 } do
			p("FrameRail", Vector3.new(0.08, 2.0, 0.08), CFrame.new(x, 0.1, 0.05), METAL, Enum.Material.SmoothPlastic)
		end
		p("FrameBar", Vector3.new(1.3, 0.08, 0.08), CFrame.new(0, 1.1, 0.05), METAL, Enum.Material.SmoothPlastic)
		p("Crate", Vector3.new(0.9, 0.55, 0.55), CFrame.new(0, 1.42, 0.4), Color3.fromRGB(120, 90, 56), Enum.Material.WoodPlanks)
	end
	if id == "ChronosVault" then
		p("Core", Vector3.new(0.4, 0.4, 0.4), CFrame.new(0, 0.1, 0.68), accent, Enum.Material.Neon, Enum.PartType.Ball)
		p("CoreRing", Vector3.new(0.08, 0.6, 0.6), CFrame.new(0, 0.1, 0.66) * CFrame.Angles(0, math.rad(90), 0), METAL, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		local light = Instance.new("PointLight")
		light.Color = accent
		light.Range = 8
		light.Brightness = 1
		light.Parent = model:FindFirstChild("Core")
	end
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
