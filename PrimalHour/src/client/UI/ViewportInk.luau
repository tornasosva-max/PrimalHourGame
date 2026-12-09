-- ViewportInk (v128): the black cartoon outline for 3D previews in ViewportFrames (shop cards, hotbar,
-- backpack). Highlights don't draw inside ViewportFrames, so this puts four all-black copies of the
-- preview right behind it, each nudged a couple of pixels up / down / left / right: their edges peek out
-- round the real model as an outline.
--  ViewportInk.Add(vp, model, px?) -> { Model }: call after the model is posed in vp (and before
--  anything else moves it). Returns the black copies so a spinning preview can turn them with it
--  (ViewportInk.Sync).

local ViewportInk = {}

local OFFSETS = { Vector2.new(1, 0), Vector2.new(-1, 0), Vector2.new(0, 1), Vector2.new(0, -1) }
local MIRROR = { "Visible", "Size", "AnchorPoint", "Position", "Rotation" }

function ViewportInk.Add(vp: ViewportFrame, model: Model, px: number?): { Model }
	local parent = vp.Parent
	if not parent then
		return {}
	end
	local cam = vp.CurrentCamera
	local d = px or 2
	local copies = {}
	local frames = {}
	for _, o in OFFSETS do
		local ink = Instance.new("ViewportFrame")
		ink.Name = vp.Name .. "Ink"
		ink.BackgroundTransparency = 1
		ink.ImageColor3 = Color3.new(0, 0, 0) -- everything drawn in it comes out black
		ink.Ambient = Color3.new(0, 0, 0)
		ink.LightColor = Color3.new(0, 0, 0)
		ink.ZIndex = vp.ZIndex - 1
		local clone = model:Clone()
		for _, x in clone:GetDescendants() do
			if x:IsA("ParticleEmitter") or x:IsA("Light") or x:IsA("Highlight") then
				x:Destroy()
			end
		end
		clone.Parent = ink
		if cam then
			local c = cam:Clone()
			c.Parent = ink
			ink.CurrentCamera = c
		end
		table.insert(copies, clone)
		table.insert(frames, { Frame = ink, Offset = o * d })
	end
	local function sync()
		for _, f in frames do
			local ink = f.Frame
			for _, prop in MIRROR do
				(ink :: any)[prop] = (vp :: any)[prop]
			end
			ink.Position = vp.Position + UDim2.fromOffset(f.Offset.X, f.Offset.Y)
			ink.ZIndex = vp.ZIndex - 1
		end
	end
	sync()
	for _, f in frames do
		f.Frame.Parent = parent
	end
	for _, prop in { "Visible", "Size", "AnchorPoint", "Position", "Rotation", "ZIndex" } do
		vp:GetPropertyChangedSignal(prop):Connect(sync)
	end
	vp.AncestryChanged:Connect(function()
		if vp.Parent ~= parent then
			for _, f in frames do
				f.Frame:Destroy()
			end
		end
	end)
	vp.Destroying:Connect(function()
		for _, f in frames do
			f.Frame:Destroy()
		end
	end)
	return copies
end

-- turns the black copies to match the real model
function ViewportInk.Sync(model: Model, copies: { Model })
	local pivot = model:GetPivot()
	for _, c in copies do
		c:PivotTo(pivot)
	end
end

return ViewportInk
