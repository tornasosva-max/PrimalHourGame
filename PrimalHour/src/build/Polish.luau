-- Polish: final passes over the built world.
--  * FixZFighting: finds parts whose faces lie in the same plane, face the same way and
--    overlap (they flicker / "glitch" as the camera moves) and lifts the smaller one off
--    the shared plane, so every layer sits at its own level.
--  * TagProps: small loose decoration (lanterns, crates, rocks, plants...) goes in the "Props"
--    collision group, which vehicles drive through instead of bouncing off.

local PhysicsService = game:GetService("PhysicsService")

local Polish = {}

local LIFT = 0.06 -- studs a smaller face is raised off a shared plane
local PLANE_Q = 0.02 -- plane distance bucket size

function Polish.RegisterGroups()
	for _, g in { "Vehicles", "Props" } do
		pcall(function()
			if not PhysicsService:IsCollisionGroupRegistered(g) then
				PhysicsService:RegisterCollisionGroup(g)
			end
		end)
	end
	pcall(function()
		PhysicsService:CollisionGroupSetCollidable("Vehicles", "Props", false)
	end)
end

local FACES = {
	{ Vector3.xAxis, "X", "Y", "Z" },
	{ -Vector3.xAxis, "X", "Y", "Z" },
	{ Vector3.yAxis, "Y", "X", "Z" },
	{ -Vector3.yAxis, "Y", "X", "Z" },
	{ Vector3.zAxis, "Z", "X", "Y" },
	{ -Vector3.zAxis, "Z", "X", "Y" },
}

local function axisVec(cf: CFrame, a: string): Vector3
	return if a == "X" then cf.RightVector elseif a == "Y" then cf.UpVector else -cf.LookVector
end

local function q(n: number, step: number): number
	return math.floor(n / step + 0.5)
end

type Face = { Part: BasePart, N: Vector3, D: number, C: Vector3, U: Vector3, V: Vector3, HU: number, HV: number, Area: number }

-- 2D separating-axis test for two rectangles lying in the same plane.
local function overlapArea(a: Face, b: Face): boolean
	for _, axis in { a.U, a.V, b.U, b.V } do
		local ca, cb = a.C:Dot(axis), b.C:Dot(axis)
		local ra = math.abs(a.U:Dot(axis)) * a.HU + math.abs(a.V:Dot(axis)) * a.HV
		local rb = math.abs(b.U:Dot(axis)) * b.HU + math.abs(b.V:Dot(axis)) * b.HV
		if math.abs(ca - cb) >= ra + rb - 0.05 then
			return false
		end
	end
	return true
end

local function eligible(p: Instance): boolean
	if not p:IsA("BasePart") or not p.Anchored or p.Transparency >= 0.98 then
		return false
	end
	if p:IsA("Part") and p.Shape ~= Enum.PartType.Block then
		return false
	end
	if p:IsA("MeshPart") or p:IsA("UnionOperation") then
		return false
	end
	return true
end

function Polish.FixZFighting(root: Instance): number
	local buckets: { [string]: { [number]: { Face } } } = {}
	local n = 0
	for _, p in root:GetDescendants() do
		if eligible(p) then
			local part = p :: BasePart
			local cf, size = part.CFrame, part.Size
			for _, f in FACES do
				local axis, ua, va = f[2], f[3], f[4]
				local sign = if f[1].X + f[1].Y + f[1].Z > 0 then 1 else -1
				local nrm = axisVec(cf, axis) * sign
				local half = (size :: any)[axis] / 2
				local c = cf.Position + nrm * half
				local d = nrm:Dot(c)
				local key = `{q(nrm.X, 0.02)},{q(nrm.Y, 0.02)},{q(nrm.Z, 0.02)}`
				local dq = q(d, PLANE_Q)
				local face: Face = {
					Part = part, N = nrm, D = d, C = c,
					U = axisVec(cf, ua), V = axisVec(cf, va),
					HU = (size :: any)[ua] / 2, HV = (size :: any)[va] / 2,
					Area = (size :: any)[ua] * (size :: any)[va],
				}
				local byD = buckets[key]
				if not byD then
					byD = {}
					buckets[key] = byD
				end
				local list = byD[dq]
				if not list then
					list = {}
					byD[dq] = list
				end
				table.insert(list, face)
			end
			n += 1
			if n % 4000 == 0 then
				task.wait()
			end
		end
	end
	local moved: { [BasePart]: boolean } = {}
	local fixes = 0
	local checks = 0
	local function pairsOf(list: { Face }, other: { Face }?)
		for i = 1, #list do
			local a = list[i]
			local from, to = if other then 1 else i + 1, if other then #other else #list
			local against = other or list
			for j = from, to do
				local b = against[j]
					if a.Part ~= b.Part and math.abs(a.D - b.D) < 0.015 and overlapArea(a, b) then
						-- lift the smaller face's part (a trim strip, a rug, a sign) off the shared plane
						local small = if a.Area <= b.Area then a else b
						if not moved[small.Part] then
							moved[small.Part] = true
							small.Part.CFrame = small.Part.CFrame + small.N * LIFT
							fixes += 1
						end
					end
				end
			checks += to - from + 1
			if checks > 200000 then
				checks = 0
				task.wait()
			end
		end
	end
	for _, byD in buckets do
		for dq, list in byD do
			if #list < 800 then
				if #list > 1 then
					pairsOf(list, nil)
				end
				local nextList = byD[dq + 1]
				if nextList and #nextList < 800 then
					pairsOf(list, nextList)
				end
			end
		end
	end
	return fixes
end

-- Small loose decoration: vehicles pass through it (players still bump into it).
local PROP_MODELS = { Cycad = true, Bones = true, Leaf = true, MethaneVent = true, GlowFungus = true, Fern = true, Reeds = true, GrassTuft = true, Flowers = true }
local TREES = { CanopyTree = true, Cypress = true, Araucaria = true, DeadTree = true, TreeFern = true }

function Polish.TagProps(root: Instance): number
	local n = 0
	for _, p in root:GetDescendants() do
		if not p:IsA("BasePart") or not p.CanCollide then
			continue
		end
		local m = p:FindFirstAncestorWhichIsA("Model")
		local mName = m and m.Name or ""
		-- trees: only the trunk stops a vehicle; roots, branches and leaves don't
		local treeBit = TREES[mName] and not string.find(p.Name, "Trunk")
		-- field boulders (not cliffs / landmark rocks): vehicles roll over them instead of ramping off
		local rock = (p.Name == "Boulder" or p.Name == "RockChunk" or p.Name == "Moss") and p.Size.Magnitude < 16
		if p.Size.Magnitude < 7.5 or PROP_MODELS[mName] or treeBit or rock then
			p.CollisionGroup = "Props"
			n += 1
		end
	end
	return n
end

return Polish
