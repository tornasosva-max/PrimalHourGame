-- RunBuilds (v176): what you can build with the workbench and put down in your camp, as models made of blocks.
-- The server builds the real ones, the client uses the same ones as see-through preview and as pictures, and both
-- ask RunBuilds.Check whether a place is free. Prices: Config.Survival.Bench, numbers: Config.Survival.Builds.
-- Origin = the ground in the middle, front = -Z.

local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config.Survival)
local WorldShape = require(Shared.Modules.WorldShape)
local PropModel = require(Shared.Modules.PropModel)

local RunBuilds = {}

local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local C3 = Color3.fromRGB

function RunBuilds.Has(id: string): boolean
	return Config.Builds[id] ~= nil
end

-- (v180: the models are made in Blender, tools/props)
function RunBuilds.Build(id: string): Model
	local m = PropModel.Build(id)
	m:SetAttribute("Id", id)
	return m
end

function RunBuilds.Picture(parent: Instance, id: string, size: number, props: { [string]: any }?): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.Name = "Picture"
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromOffset(size, size)
	vp.Ambient, vp.LightColor, vp.LightDirection = C3(205, 200, 210), C3(255, 250, 235), V(-0.5, -1, 0.7)
	for k, v in props or {} do
		(vp :: any)[k] = v
	end
	local m = RunBuilds.Build(id)
	m.Parent = vp
	local at, box = m:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.CFrame = CFrame.lookAt(at.Position + V(0.8, 0.62, -1).Unit * (box.Magnitude * 1.95), at.Position)
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Parent = parent
	return vp
end

-- Where it can stand -------------------------------------------------------------------------------------------------

local FLAT = V(1, 0, 1)

-- do two flat boxes touch? (h = half sizes)
local function touch(a: CFrame, ah: Vector3, b: CFrame, bh: Vector3): boolean
	local to = (b.Position - a.Position) * FLAT
	for _, axis in { a.RightVector, a.LookVector, b.RightVector, b.LookVector } do
		local ra = math.abs(a.RightVector:Dot(axis)) * ah.X + math.abs(a.LookVector:Dot(axis)) * ah.Z
		local rb = math.abs(b.RightVector:Dot(axis)) * bh.X + math.abs(b.LookVector:Dot(axis)) * bh.Z
		if math.abs(to:Dot(axis)) >= ra + rb then
			return false
		end
	end
	return true
end

-- others = { { Id, CFrame } }, light = the safe circle. Returns fine?, and a short reason when not
function RunBuilds.Check(id: string, cf: CFrame, light: number, others: { any }): (boolean, string?)
	local def = Config.Builds[id]
	local pos = cf.Position * FLAT
	if pos.Magnitude > light + (def.Far or 8) then
		return false, "Too far from the fire!"
	end
	local half = def.Size / 2
	if pos.Magnitude < 6.5 + math.min(half.X, half.Z) then
		return false, "Too close to the fire!"
	end
	for _, spot in { Config.BenchPos, Config.Grinder.Pos } do
		if touch(cf, half, CFrame.lookAt(spot, Vector3.zero), V(4.4, 0, 4)) then
			return false, "Not here!"
		end
	end
	local cell = WorldShape.CellAt(pos.X, pos.Z)
	if cell.Kind == "water" or cell.Kind == "wall" or cell.Kind == "bank" or cell.Bridge then
		return false, "Not here!"
	end
	for _, o in others do
		local od = Config.Builds[o.Id]
		if def.Over == o.Id and ((o.CFrame.Position - pos) * FLAT).Magnitude < 0.6 and math.abs(o.CFrame.LookVector:Dot(cf.LookVector)) > 0.99 then
			continue -- (v180: an iron wall takes the place of a wooden one)
		end
		local oh = od.Size / 2
		local a, b = half, oh
		if def.Snap and od.Snap then -- (walls may meet at a corner)
			a, b = half - V(0.9, 0, 0.3), oh - V(0.9, 0, 0.3)
		else
			a, b = half - V(0.1, 0, 0.1), oh - V(0.1, 0, 0.1)
		end
		if ((o.CFrame.Position - pos) * FLAT).Magnitude < 14 and touch(cf, a, o.CFrame, b) then
			return false, "Something is in the way!"
		end
	end
	-- trees, rocks, houses (a bit over the ground, so the ground itself doesn't count)
	local world = workspace:FindFirstChild("World")
	if world then
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { world }
		params.RespectCanCollide = true
		for _, part in workspace:GetPartBoundsInBox(cf * CFrame.new(0, 3.2, 0), V(def.Size.X - 0.4, 3, math.max(1, def.Size.Z - 0.4)), params) do
			local m = part.Parent
			if not (m and (m:HasTag("RunBuild") or m:HasTag("RunItem"))) then
				return false, "Something is in the way!"
			end
		end
	end
	return true, nil
end

-- walls jump to the end of the wall next to them
function RunBuilds.Snap(id: string, cf: CFrame, others: { any }): CFrame
	local def = Config.Builds[id]
	if not def.Snap then
		return cf
	end
	if def.Over then
		for _, o in others do
			if o.Id == def.Over and ((o.CFrame.Position - cf.Position) * FLAT).Magnitude < 3 then
				return o.CFrame
			end
		end
	end
	local best, gap = cf, 3.6
	local w = def.Size.X / 2
	for _, o in others do
		local od = Config.Builds[o.Id]
		if od.Snap then
			for _, s in { -1, 1 } do
				local tip = o.CFrame.Position + o.CFrame.RightVector * s * od.Size.X / 2
				for _, k in { -1, 1 } do
					local at = tip + cf.RightVector * k * w
					local g = ((at - cf.Position) * FLAT).Magnitude
					if g < gap then
						best, gap = CFrame.new(at.X, cf.Y, at.Z) * cf.Rotation, g
					end
				end
			end
		end
	end
	return best
end

return RunBuilds