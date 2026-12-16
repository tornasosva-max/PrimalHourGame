-- ViewportInk (v128, made cheap for phones in v129): the black cartoon outline for 3D previews in
-- ViewportFrames (shop cards, hotbar, backpack). Highlights don't draw inside ViewportFrames.
-- v129: ONE all-black copy of the model goes into the SAME ViewportFrame, k times further from the camera
-- and k times bigger. On screen it lines up exactly with the real model, but it sits behind it, and every
-- part of it is grown by about 2 pixels, so only that rim peeks out round the model: the outline.
-- (v128 used four extra ViewportFrames with four copies: five renders per preview instead of one.)
--  ViewportInk.Add(vp, model, px?) -> { Model }: call once the model is posed in vp and vp.CurrentCamera
--  is set. Returns the black copy so a spinning preview can turn it with the model (ViewportInk.Sync).

local ViewportInk = {}

type Info = { K: number, Cam: Vector3 }
local info: { [Model]: Info } = setmetatable({}, { __mode = "k" }) :: any

local function strip(x: Instance): boolean
	return x:IsA("ParticleEmitter") or x:IsA("Light") or x:IsA("Highlight") or x:IsA("Decal") or x:IsA("Texture")
		or x:IsA("SurfaceGui") or x:IsA("BillboardGui") or x:IsA("Beam") or x:IsA("Trail") or x:IsA("Sparkles")
		or x:IsA("Fire") or x:IsA("Smoke")
		-- (v151: welds too - the class gear is welded to the character, and the copy must not be)
		or x:IsA("JointInstance") or x:IsA("WeldConstraint")
end

function ViewportInk.Add(vp: ViewportFrame, model: Model, px: number?): { Model }
	local cam = vp.CurrentCamera
	if not cam then
		return {}
	end
	local camCf = cam.CFrame
	local camPos = camCf.Position
	local bbCf, bbSize = model:GetBoundingBox()
	local r = bbSize.Magnitude / 2
	local d = (bbCf.Position - camPos):Dot(camCf.LookVector)
	if d <= r * 1.05 then
		return {} -- the camera is inside the model's reach: no room to put a copy behind it
	end
	-- far enough back that the nearest point of the copy is behind the furthest point of the model
	local k = math.clamp(1.5 * (d + r) / (d - r), 3, 12)

	local hull = model:Clone()
	hull.Name = model.Name .. "Ink"
	for _, x in hull:GetDescendants() do
		if strip(x) then
			x:Destroy()
		end
	end
	local parts: { BasePart } = {}
	for _, p in hull:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CastShadow = false
			if p.Transparency < 0.98 then
				p.Transparency = 0
				p.Color = Color3.new(0, 0, 0)
				p.Material = Enum.Material.Neon -- flat, no shine: pure black
				p.Reflectance = 0
				table.insert(parts, p)
			end
		end
	end
	local ok = pcall(function()
		hull:ScaleTo(hull:GetScale() * k)
	end)
	if not ok then
		hull:Destroy()
		return {}
	end
	local base: { [BasePart]: Vector3 } = {}
	for _, p in parts do
		base[p] = p.Size
	end
	local pivot = model:GetPivot()
	hull:PivotTo(CFrame.new(camPos + (pivot.Position - camPos) * k) * pivot.Rotation)
	info[hull] = { K = k, Cam = camPos }

	-- grow every part so the rim is `px` screen pixels wide at the model's distance
	local want = px or 2
	local tanHalf = math.tan(math.rad(cam.FieldOfView) / 2)
	local function regrow()
		local height = vp.AbsoluteSize.Y
		if height < 4 then
			height = 100 -- not laid out yet: AbsoluteSize changes once it is
		end
		local pixel = 2 * d * tanHalf / height -- studs per pixel at the model
		local grow = Vector3.one * (2 * want * pixel * k)
		for p, s in base do
			p.Size = s + grow
		end
	end
	regrow()
	hull.Parent = vp
	vp:GetPropertyChangedSignal("AbsoluteSize"):Connect(regrow)
	return { hull }
end

-- turns / moves the black copy to match the real model
function ViewportInk.Sync(model: Model, copies: { Model })
	local pivot = model:GetPivot()
	for _, c in copies do
		local i = info[c]
		if i then
			c:PivotTo(CFrame.new(i.Cam + (pivot.Position - i.Cam) * i.K) * pivot.Rotation)
		end
	end
end

return ViewportInk
