-- PropModel (v180): turns the camp props made in Blender (tools/props -> Shared.Modules.PropData) into models.
-- Origin = the ground in the middle, front = -Z. A moving piece (a saw blade, a swinging trunk) is a Model of its own
-- inside, with an invisible "Root" it turns round (PIVOT), so the client just calls PivotTo on it.
-- (v181) When the studded meshes are there (ReplicatedStorage.RunKit, PropSkinData from tools/voxel), they are what you
-- see; the solid blocks stay as invisible walls, and what the code looks for by name or what glows stays a block.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PropData = require(script.Parent.PropData)
local PropSkinData = require(script.Parent.PropSkinData)

local PropModel = {}

local V = Vector3.new
local TURN = CFrame.Angles(0, math.pi, 0) -- (the importer turns every mesh half round)
-- where a moving piece turns (else the ground in the middle)
local PIVOT = {
	Swing = V(0, 8.4, 0), Blade = V(0, 1.2, 0), Dish = V(0, 4.6, 0.4), Ring = V(0, 4, 0),
}

-- blocks that stay blocks with a skin as well
local KEEP = { Neon = true, Glass = true }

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
	local kit = ReplicatedStorage:FindFirstChild("RunKit")
	local skin = PropSkinData[name]
	if not kit or not skin or not kit:FindFirstChild(skin[1][1]) then
		skin = nil
	end
	local groups: { [string]: Model } = {}
	local function group(id: string?): Model
		if not id or id == "" then
			return m
		end
		local g = groups[id]
		if not g then
			g = Instance.new("Model")
			g.Name = id
			local hub = hidden(CFrame.new((PIVOT[id] or Vector3.zero) * k))
			hub.Parent = g
			g.PrimaryPart = hub
			g.Parent = m
			groups[id] = g
		end
		return g
	end
	for _, r in PropData.Props[name] do
		local covered = skin and not (r[15] and r[15] ~= "Door") and not KEEP[PropData.Mats[r[13]]] and not r[17]
		if covered and r[14] ~= 1 then
			continue
		end		local size = V(r[2], r[3], r[4]) * k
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
		p.Transparency = if covered then 1 else r[17] or 0
		if covered then
			p.CastShadow = false
		end
		p.Name = r[15] or "Block"
		p.Parent = group(r[16])
	end
	for _, s in skin or {} do -- { mesh, group, x, y, z }
		local mesh = (kit :: Instance):FindFirstChild(s[1])
		if mesh then
			local p = (mesh :: MeshPart):Clone()
			p.Name = "Skin"
			p.Size *= k
			p.CFrame = CFrame.new(s[3] * k, s[4] * k, s[5] * k) * TURN
			p.Parent = group(s[2])
		end
	end	return m
end

return PropModel
