-- RunItems (v174): the things you carry in a survival run, as small models: logs, amber chunks, scrap, seeds
-- and batteries. The server drops them in the world, the client uses the same models as pictures in the sack.
-- Every model is one solid "Root" part with a few light bits welded on.

local RunItems = {}

local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local C3 = Color3.fromRGB
local SMOOTH, NEON, METAL = Enum.Material.SmoothPlastic, Enum.Material.Neon, Enum.Material.Metal

type Bit = { Size: Vector3, At: CFrame, Color: Color3, Material: Enum.Material? }

local DEFS: { [string]: { Root: Bit, Bits: { Bit } } } = {
	Wood = {
		Root = { Size = V(1.3, 1.3, 3.8), At = CF(), Color = C3(150, 98, 56) },
		Bits = {
			{ Size = V(1.66, 0.8, 3.5), At = CF(), Color = C3(132, 84, 48) },
			{ Size = V(0.8, 1.66, 3.5), At = CF(), Color = C3(132, 84, 48) },
			{ Size = V(1, 1, 3.94), At = CF(), Color = C3(232, 188, 124) }, -- the light rings at both ends
			{ Size = V(0.5, 0.5, 4), At = CF(), Color = C3(190, 140, 84) },
			{ Size = V(0.4, 0.8, 0.4), At = CF(0.5, 0.95, -0.7) * ANG(0, 0, -0.5), Color = C3(116, 74, 42) }, -- a twig
			{ Size = V(0.6, 0.3, 0.7), At = CF(0.86, 1.4, -0.7) * ANG(0, 0, -0.5), Color = C3(96, 180, 70) },
		},
	},
	Amber = {
		Root = { Size = V(1.5, 1.7, 1.4), At = CF(), Color = C3(240, 128, 18), Material = NEON },
		Bits = {
			{ Size = V(1, 1.1, 1), At = CF(0.1, 1.1, 0) * ANG(0, 0.5, 0.1), Color = C3(255, 172, 44), Material = NEON },
			{ Size = V(0.9, 1, 0.9), At = CF(0.8, -0.25, 0.3) * ANG(0.2, 0.7, -0.4), Color = C3(206, 92, 10), Material = NEON },
			{ Size = V(0.7, 0.9, 0.7), At = CF(-0.75, -0.2, -0.3) * ANG(0, 0.3, 0.45), Color = C3(255, 150, 30), Material = NEON },
		},
	},
	Scrap = {
		Root = { Size = V(2.1, 0.7, 1.7), At = CF(), Color = C3(122, 132, 150), Material = METAL },
		Bits = {
			{ Size = V(1.2, 0.5, 1.9), At = CF(-0.5, 0.35, 0) * ANG(0, 0.3, 0.12), Color = C3(176, 98, 54) },
			{ Size = V(1.7, 0.4, 0.44), At = CF(0.4, 0.85, 0) * ANG(0.5, 0, 0), Color = C3(196, 204, 218) }, -- a cog
			{ Size = V(1.7, 0.4, 0.44), At = CF(0.4, 0.85, 0) * ANG(0.5, 1.05, 0), Color = C3(196, 204, 218) },
			{ Size = V(1.7, 0.4, 0.44), At = CF(0.4, 0.85, 0) * ANG(0.5, 2.1, 0), Color = C3(196, 204, 218) },
			{ Size = V(0.6, 0.56, 0.6), At = CF(0.4, 0.85, 0) * ANG(0.5, 0.4, 0), Color = C3(255, 138, 36) },
		},
	},
	Seed = {
		Root = { Size = V(1, 1.1, 1), At = CF(), Color = C3(176, 112, 56) },
		Bits = {
			{ Size = V(1.24, 0.5, 1.24), At = CF(0, 0.5, 0), Color = C3(108, 70, 40) }, -- the acorn's cap
			{ Size = V(0.24, 0.6, 0.24), At = CF(0, 1, 0), Color = C3(120, 200, 70) },
			{ Size = V(0.9, 0.2, 0.5), At = CF(0.45, 1.3, 0) * ANG(0, 0, 0.4), Color = C3(120, 220, 80) },
			{ Size = V(0.9, 0.2, 0.5), At = CF(-0.45, 1.3, 0) * ANG(0, 0, -0.4), Color = C3(150, 240, 100) },
		},
	},
	Battery = {
		Root = { Size = V(1.1, 1.9, 1.1), At = CF(), Color = C3(40, 44, 60) },
		Bits = {
			{ Size = V(1.2, 0.8, 1.2), At = CF(0, 0.4, 0), Color = C3(255, 190, 40) },
			{ Size = V(0.5, 0.4, 0.5), At = CF(0, 1.1, 0), Color = C3(220, 226, 236), Material = METAL },
			{ Size = V(1.24, 0.22, 1.24), At = CF(0, -0.35, 0), Color = C3(90, 255, 120), Material = NEON },
			{ Size = V(1.24, 0.22, 1.24), At = CF(0, -0.7, 0), Color = C3(90, 255, 120), Material = NEON },
		},
	},
}

local function put(b: Bit, root: BasePart?): BasePart
	local p = Instance.new("Part")
	p.Size, p.Color, p.Material = b.Size, b.Color, b.Material or SMOOTH
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.CanTouch, p.CanQuery = false, false
	if root then
		p.Name = "Bit"
		p.CanCollide, p.CastShadow, p.Massless = false, false, true
		p.CFrame = root.CFrame * b.At
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = root, p
		w.Parent = p
	end
	return p
end

function RunItems.Build(kind: string): Model
	local def = DEFS[kind] or DEFS.Scrap
	local m = Instance.new("Model")
	m.Name = kind
	local root = put(def.Root, nil)
	root.Name = "Root"
	root.CustomPhysicalProperties = PhysicalProperties.new(0.4, 0.9, 0.1)
	for _, b in def.Bits do
		put(b, root).Parent = m
	end
	root.Parent = m
	m.PrimaryPart = root
	m:SetAttribute("Item", kind)
	return m
end

-- a picture of the thing for a screen
function RunItems.Picture(parent: Instance, kind: string, size: number, props: { [string]: any }?): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.Name = "Picture"
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromOffset(size, size)
	vp.Ambient = C3(205, 200, 210)
	vp.LightColor = C3(255, 250, 235)
	vp.LightDirection = V(-0.5, -1, -0.7)
	for k, v in props or {} do
		(vp :: any)[k] = v
	end
	local m = RunItems.Build(kind)
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	m.Parent = vp
	local at, box = m:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.CFrame = CFrame.lookAt(at.Position + V(1, 0.75, 0.8).Unit * (box.Magnitude * 1.95), at.Position)
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Parent = parent
	return vp
end

return RunItems
