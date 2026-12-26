-- PropModel (v180): turns the camp props made in Blender (tools/props -> Shared.Modules.PropData) into models.
-- Origin = the ground in the middle, front = -Z. A moving piece (a saw blade, a swinging trunk) is a Model of its own
-- inside, with an invisible "Root" it turns round (PIVOT), so the client just calls PivotTo on it.

local PropData = require(script.Parent.PropData)

local PropModel = {}

local V = Vector3.new
-- where a moving piece turns (else the ground in the middle)
local PIVOT = {
	Swing = V(0, 8.4, 0), Blade = V(0, 1.2, 0), Dish = V(0, 4.6, 0.4), Ring = V(0, 4, 0),
}

function PropModel.Has(name: string): boolean
	return PropData.Props[name] ~= nil
end

local function hidden(at: CFrame): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Transparency = "Root", V(1, 0.2, 1), 1
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.CFrame = at
	return p
end

function PropModel.Build(name: string, scale: number?): Model
	local k = scale or 1
	local m = Instance.new("Model")
	m.Name = name
	local root = hidden(CFrame.identity)
	root.Parent = m
	m.PrimaryPart = root
	local groups: { [string]: Model } = {}
	for _, r in PropData.Props[name] do
		local size = V(r[2], r[3], r[4]) * k
		local p = Instance.new("Part")
		p.Anchored, p.CanTouch = true, false
		p.Size = size
		p.CFrame = CFrame.new(r[5] * k, r[6] * k, r[7] * k, r[8], r[9], r[10], r[11])
		p.Color = Color3.fromHex(r[12])
		p.Material = (Enum.Material :: any)[PropData.Mats[r[13]]]
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		if r[1] == "C" then
			p.Shape = Enum.PartType.Cylinder
		elseif r[1] == "S" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = p
		end
		local solid = r[14] == 1
		p.CanCollide, p.CanQuery = solid, solid
		p.CastShadow = size.X * size.Y * size.Z > 1.5 and p.Material ~= Enum.Material.Neon
		p.Transparency = r[17] or 0
		p.Name = r[15] or "Block"
		local where: Model = m
		if r[16] then
			where = groups[r[16]]
			if not where then
				where = Instance.new("Model")
				where.Name = r[16]
				local hub = hidden(CFrame.new((PIVOT[r[16]] or Vector3.zero) * k))
				hub.Parent = where
				where.PrimaryPart = hub
				where.Parent = m
				groups[r[16]] = where
			end
		end
		p.Parent = where
	end
	return m
end

return PropModel
