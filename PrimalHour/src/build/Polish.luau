-- Polish: final passes over the built world.
--  * FixZFighting: finds parts whose faces lie in the same plane, face the same way and
--    overlap (they flicker / "glitch" as the camera moves) and pushes the smaller one's face
--    off the shared plane, so every layer sits at its own level. (v133: over several roots at
--    once - the World AND the Landscape blocks - with no size limit, wedges included, and the face
--    is GROWN out by 0.05 instead of the whole part being moved, so nothing opens a gap on its
--    other side. Parts under a "fixed" root, the ground, are only grown when both are ground.)
--  * TagProps: small loose decoration (lanterns, crates, rocks, plants...) goes in the "Props"
--    collision group, which vehicles drive through instead of bouncing off.

local PhysicsService = game:GetService("PhysicsService")

local Polish = {}

local EPS = 0.05 -- studs a face is pushed off a shared plane
local PLANE_Q = 0.02 -- plane distance bucket size
local SAME = 0.02 -- two faces closer than this are in the same plane (v162: was 0.015)
local TILE = 32 -- in-plane spatial hash cell

-- v145: the last step of EVERY builder that changes the world, not only WorldBuilder.BuildAsync.
-- Partial rebuilds (bridges, ground chunks, amber/fossil nodes) used to skip it, which is how 239
-- flickering face pairs and unmerged lights got into the saved place. Both passes are idempotent.
function Polish.FinishWorld(): number
	local world = workspace:FindFirstChild("World")
	local land = workspace:FindFirstChild("Landscape")
	local roots = {}
	if world then
		table.insert(roots, world)
	end
	if land then
		table.insert(roots, land)
	end
	if #roots == 0 then
		return 0
	end
	local fixes = Polish.FixZFighting(roots, if land then { land } else nil)
	require(script.Parent.LightBudget).Apply(roots)
	return fixes
end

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

local function eligible(p: Instance): boolean
	if not p:IsA("BasePart") or not p.Anchored or p.Transparency >= 0.98 then
		return false
	end
	if p:IsA("Part") then
		-- (v162: cylinders too, for their two flat ends)
		return p.Shape == Enum.PartType.Block or p.Shape == Enum.PartType.Cylinder
	end
	return p:IsA("WedgePart") -- (MeshParts, unions, balls, cylinders: no flat rectangles to compare)
end

-- local axis i (1 = X, 2 = Y, 3 = Z) of a CFrame as a world vector, and the size along it
local function localAxis(cf: CFrame, i: number): Vector3
	return if i == 1 then cf.RightVector elseif i == 2 then cf.UpVector else -cf.LookVector
end
local function sizeOn(s: Vector3, i: number): number
	return if i == 1 then s.X elseif i == 2 then s.Y else s.Z
end
local UNIT = { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis }

-- 1..6 for faces looking along +X, -X, +Y, -Y, +Z, -Z; 7 for every other direction
local function groupOf(n: Vector3): number
	if n.X > 0.9999 then
		return 1
	elseif n.X < -0.9999 then
		return 2
	elseif n.Y > 0.9999 then
		return 3
	elseif n.Y < -0.9999 then
		return 4
	elseif n.Z > 0.9999 then
		return 5
	elseif n.Z < -0.9999 then
		return 6
	end
	return 7
end

local function normalKey(n: Vector3): number
	return (math.round(n.X * 500) + 500) * 1002001 + (math.round(n.Y * 500) + 500) * 1001 + (math.round(n.Z * 500) + 500)
end

-- the in-plane axes used to hash faces with normal key nk
local bases: { [number]: { Vector3 } } = {}
local function basisOf(nk: number, n: Vector3): (Vector3, Vector3)
	local b = bases[nk]
	if not b then
		local ref = if math.abs(n.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis
		local e1 = n:Cross(ref).Unit
		b = { e1, n:Cross(e1).Unit }
		bases[nk] = b
	end
	return b[1], b[2]
end

-- the rectangle of face (local axis i, side sgn) of part p: centre, in-plane axes and half sizes
local function faceRect(p: BasePart, i: number, sgn: number): (Vector3, Vector3, Vector3, number, number)
	local cf, s = p.CFrame, p.Size
	local j, k = i % 3 + 1, (i + 1) % 3 + 1
	local c = cf.Position + localAxis(cf, i) * (sgn * sizeOn(s, i) / 2)
	if p:IsA("Part") and p.Shape == Enum.PartType.Cylinder then
		local r = math.min(s.Y, s.Z) / 2 * 0.8 -- (a square a bit smaller than the round end)
		return c, localAxis(cf, j), localAxis(cf, k), r, r
	end
	return c, localAxis(cf, j), localAxis(cf, k), sizeOn(s, j) / 2, sizeOn(s, k) / 2
end

-- 2D separating-axis test for two rectangles lying in the same plane (more than 0.05 of overlap).
local function rectsOverlap(ca: Vector3, ua: Vector3, va: Vector3, hua: number, hva: number, cb: Vector3, ub: Vector3, vb: Vector3, hub: number, hvb: number): boolean
	for _, axis in { ua, va, ub, vb } do
		local ra = math.abs(ua:Dot(axis)) * hua + math.abs(va:Dot(axis)) * hva
		local rb = math.abs(ub:Dot(axis)) * hub + math.abs(vb:Dot(axis)) * hvb
		if math.abs(ca:Dot(axis) - cb:Dot(axis)) >= ra + rb - 0.05 then
			return false
		end
	end
	return true
end

-- would these two faces flicker? (two faces that render exactly alike don't show it - unless studded)
local function looksAlike(a: BasePart, b: BasePart, i: number, sgn: number, j: number, sgnB: number): boolean
	if a.Color ~= b.Color or a.Material ~= b.Material or a.Transparency ~= b.Transparency or a.Reflectance ~= b.Reflectance then
		return false
	end
	if a:FindFirstChildWhichIsA("Decal") or b:FindFirstChildWhichIsA("Decal") then
		return false -- (v162: the picture on one of them would flicker)
	end
	local function studded(p: BasePart, ax: number, sg: number): boolean
		return ax == 2 and ((sg > 0 and p.TopSurface ~= Enum.SurfaceType.Smooth) or (sg < 0 and p.BottomSurface ~= Enum.SurfaceType.Smooth))
	end
	return not studded(a, i, sgn) and not studded(b, j, sgnB)
end

-- `roots`: an Instance or a list of them. `fixed`: roots whose parts are only grown when the other face
-- is fixed too (the ground). Yields. Returns how many faces were pushed and how many pairs were found.
-- `report` (v162): a list to fill with { partA, partB, normal } instead of moving anything (a check run).
function Polish.FixZFighting(roots: any, fixed: { Instance }?, report: { any }?): (number, number)
	if typeof(roots) == "Instance" then
		roots = { roots }
	end
	local parts: { BasePart } = {}
	local isFixed: { [number]: boolean } = {}
	for _, root in roots do
		local fx = false
		for _, f in fixed or {} do
			if root == f then
				fx = true
			end
		end
		local n = 0
		for _, p in root:GetDescendants() do
			n += 1
			if n % 20000 == 0 then
				task.wait()
			end
			if eligible(p) and (p :: BasePart).Position.Y > -5000 then
				table.insert(parts, p :: BasePart)
				if fx then
					isFixed[#parts] = true
				end
			end
		end
	end
	local fixes, found = 0, 0
	local work = 0
	local function tick(amount: number)
		work += amount
		if work > 60000 then
			work = 0
			task.wait()
		end
	end
	-- one pass per face direction (keeps the face lists small). Rounds repeat until nothing moves: two
	-- faces pushed off the same plane can land together on the next one, so they need another look.
	for round = 1, 5 do
		local before = fixes
		for pass = 1, 7 do
			-- faces: struct of arrays
			local FP, FI, FS, FD, FA, FK = {}, {}, {}, {}, {}, {}
			local U0, U1, V0, V1, EX = {}, {}, {}, {}, {}
			local buckets: { [number]: { [number]: { number } } } = {}
			for k, p in parts do
				local cf = p.CFrame
				local wedge = p:IsA("WedgePart")
				for i = 1, 3 do
					if i ~= 1 and not wedge and (p :: Part).Shape == Enum.PartType.Cylinder then
						continue
					end
					local L = localAxis(cf, i)
					for _, sgn in { 1, -1 } do
						if wedge and not ((i == 2 and sgn < 0) or (i == 3 and sgn > 0)) then
							continue -- (a wedge's only flat rectangles are its bottom and its back)
						end
						local n = L * sgn
						if groupOf(n) ~= pass then
							continue
						end
						local c, u, v, hu, hv = faceRect(p, i, sgn)
						if hu < 0.03 or hv < 0.03 then
							continue
						end
						local nk = normalKey(n)
						local e1, e2 = basisOf(nk, n)
						local cu, cv = c:Dot(e1), c:Dot(e2)
						local eu = math.abs(u:Dot(e1)) * hu + math.abs(v:Dot(e1)) * hv
						local ev = math.abs(u:Dot(e2)) * hu + math.abs(v:Dot(e2)) * hv
						local id = #FP + 1
						FP[id], FI[id], FS[id], FD[id], FA[id], FK[id] = k, i, sgn, c:Dot(n), hu * hv, nk
						U0[id], U1[id], V0[id], V1[id] = cu - eu, cu + eu, cv - ev, cv + ev
						EX[id] = math.abs(u:Dot(e1)) > 0.9999 or math.abs(u:Dot(e2)) > 0.9999 -- (the box is the rectangle)
						local byD = buckets[nk]
						if not byD then
							byD = {}
							buckets[nk] = byD
						end
						local dq = math.round(FD[id] / PLANE_Q)
						local list = byD[dq]
						if not list then
							list = {}
							byD[dq] = list
						end
						table.insert(list, id)
					end
				end
				if k % 8000 == 0 then
					task.wait()
				end
			end
			-- v162: first collect every pair, then give each face its own level (biggest first, see below).
			-- Pushing pair by pair never settled for a ring of pieces that each overlap the next (fence rails).
			local near: { [number]: { number } } = {}
			local function resolve(a: number, b: number)
				local pa, pb = parts[FP[a]], parts[FP[b]]
				if looksAlike(pa, pb, FI[a], FS[a], FI[b], FS[b]) then
					return
				end
				found += 1
				if report then
					table.insert(report, { pa, pb, localAxis(pa.CFrame, FI[a]) * FS[a] })
					return
				end
				near[a] = near[a] or {}
				near[b] = near[b] or {}
				table.insert(near[a], b)
				table.insert(near[b], a)
			end
			local function check(listA: { number }, listB: { number }, same: boolean)
				-- hash listB's faces into in-plane tiles (huge faces go in a list of their own)
				local grid: { [number]: { number } } = {}
				local huge: { number } = {}
				for _, f in listB do
					local tu0, tu1 = math.floor(U0[f] / TILE), math.floor(U1[f] / TILE)
					local tv0, tv1 = math.floor(V0[f] / TILE), math.floor(V1[f] / TILE)
					if (tu1 - tu0 + 1) * (tv1 - tv0 + 1) > 256 then
						table.insert(huge, f)
					else
						for tu = tu0, tu1 do
							for tv = tv0, tv1 do
								local key = tu * 131072 + tv
								local g = grid[key]
								if not g then
									g = {}
									grid[key] = g
								end
								table.insert(g, f)
							end
						end
					end
				end
				for _, a in listA do
					local tested: { [number]: boolean } = {}
					local function try(b: number)
						if tested[b] or b == a or (same and b < a) then
							return
						end
						tested[b] = true
						if FP[a] == FP[b] or math.abs(FD[a] - FD[b]) >= SAME then
							return
						end
						if math.min(U1[a], U1[b]) - math.max(U0[a], U0[b]) <= 0.05 or math.min(V1[a], V1[b]) - math.max(V0[a], V0[b]) <= 0.05 then
							return
						end
						if not (EX[a] and EX[b]) then
							local ca, ua, va, hua, hva = faceRect(parts[FP[a]], FI[a], FS[a])
							local cb, ub, vb, hub, hvb = faceRect(parts[FP[b]], FI[b], FS[b])
							if not rectsOverlap(ca, ua, va, hua, hva, cb, ub, vb, hub, hvb) then
								return
							end
						end
						resolve(a, b)
					end
					local tu0, tu1 = math.floor(U0[a] / TILE), math.floor(U1[a] / TILE)
					local tv0, tv1 = math.floor(V0[a] / TILE), math.floor(V1[a] / TILE)
					if (tu1 - tu0 + 1) * (tv1 - tv0 + 1) > 256 then
						for _, b in listB do -- (a huge face: test everything)
							try(b)
						end
						tick(#listB)
					else
						for tu = tu0, tu1 do
							for tv = tv0, tv1 do
								local g = grid[tu * 131072 + tv]
								if g then
									for _, b in g do
										try(b)
									end
									tick(#g)
								end
							end
						end
						for _, b in huge do
							try(b)
						end
					end
				end
			end
			for _, byD in buckets do
				for dq, list in byD do
					if #list > 1 then
						check(list, list, true)
					end
					local nextList = byD[dq + 1]
					if nextList then
						check(list, nextList, false)
					end
					tick(#list)
				end
			end
			-- the ground keeps its place, then the biggest faces; every later face goes to the first level
			-- none of its neighbours uses
			local order: { number } = {}
			for f in near do
				table.insert(order, f)
			end
			table.sort(order, function(a, b)
				local fa, fb = isFixed[FP[a]] == true, isFixed[FP[b]] == true
				if fa ~= fb then
					return fa
				elseif FA[a] ~= FA[b] then
					return FA[a] > FA[b]
				end
				return a < b
			end)
			local level: { [number]: number } = {}
			for _, f in order do
				local l, clear = -1, false
				while not clear do
					l += 1
					clear = true
					for _, g in near[f] do
						if level[g] and math.abs((FD[f] + l * EPS) - (FD[g] + level[g] * EPS)) < SAME then
							clear = false
							break
						end
					end
				end
				level[f] = l
				if l > 0 then
					local p = parts[FP[f]]
					local i = FI[f]
					local n = localAxis(p.CFrame, i) * FS[f]
					p.Size += UNIT[i] * (EPS * l)
					p.CFrame += n * (EPS * l / 2)
					fixes += 1
				end
			end
			task.wait()
		end
		if fixes == before then
			break
		end
	end
	return fixes, found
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
