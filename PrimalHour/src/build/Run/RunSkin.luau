-- RunSkin (v181): puts the studded models from Blender (tools/voxel, made with the skill of the dinosaurs) over the
-- buildings, places and props of a run. The plain blocks the builders make stay where they are as invisible walls and
-- floors, so rooms, ramps and everything that happens in them work exactly as before. Without the kit (RunKit in
-- ReplicatedStorage) nothing changes and you see the plain blocks.
--   RunSkin.Dress(model, key, cf)   key = name of the skin in RunSkinData, cf = where the model stands
--   RunSkin.RecordAsync()           Edit only: builds everything once into workspace.VoxSource; save the place, then
--                                   tools/voxel/build.ps1 reads the blocks out of the file and makes the kit

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RunSkin = {}

RunSkin.Turn = CFrame.Angles(0, math.pi, 0) -- (the importer turns every mesh half round)

local PLAIN = { Block = true, Trim = true }
local WINDOW = { Window = true, WindowTrim = true }
local LOOSE = { Item = true } -- (little models inside that are taken away: they stay as they are)

-- does the skin draw this block?
local function drawn(p: BasePart): boolean
	if not PLAIN[p.Name] or not p:IsA("Part") or p.Transparency > 0 or p.Material == Enum.Material.Neon then
		return false
	end
	for _, c in p:GetChildren() do
		if c:IsA("SurfaceGui") or c:IsA("Light") or c:IsA("ParticleEmitter") then
			return false
		end
	end
	return true
end
RunSkin.Drawn = drawn

-- every model inside with its path ("" = the model itself). Cover_... models have a skin of their own
local function units(model: Instance, path: string, out: { any })
	local parts = {}
	table.insert(out, { Path = path, Model = model, Parts = parts })
	local seen: { [string]: number } = {}
	local function walk(at: Instance)
		for _, c in at:GetChildren() do
			if c:IsA("BasePart") then
				table.insert(parts, c)
			elseif c:IsA("Folder") then
				walk(c)
			elseif c:IsA("Model") and not LOOSE[c.Name] and not c:GetAttribute("Skin") then
				seen[c.Name] = (seen[c.Name] or 0) + 1
				units(c, `{path}/{c.Name}{seen[c.Name]}`, out)
			end
		end
	end
	walk(model)
end

function RunSkin.Has(key: string): boolean
	local kit = ReplicatedStorage:FindFirstChild("RunKit")
	return kit ~= nil and kit:FindFirstChild(key .. "_1", true) ~= nil
end

function RunSkin.Dress(model: Model, key: string, cf: CFrame)
	model:SetAttribute("Skin", key)
	local kit = ReplicatedStorage:FindFirstChild("RunKit")
	local data = require(script.Parent.RunSkinData)[key]
	if not data or not RunSkin.Has(key) then
		return
	end
	local list = {}
	units(model, "", list)
	local at = {}
	for _, u in list do
		at[u.Path] = u.Model
		for _, p in u.Parts do
			if WINDOW[p.Name] then
				p:Destroy()
			elseif drawn(p) then
				if p.CanCollide then
					p.Transparency, p.CastShadow = 1, false
				else
					p:Destroy()
				end
			end
		end
	end
	if string.match(key, "^Hall") or string.match(key, "^Place") then
		cf += Vector3.new(0, 0.12, 0) -- (their floor is as high as the dirt below it: a hair up, or the two flicker)
	end
	for _, piece in data do -- { mesh, path, x, y, z, glow? }
		local where, mesh = at[piece[2]], (kit :: any):FindFirstChild(piece[1], true)
		if where and mesh then
			local p = mesh:Clone()
			p.Name = "Skin"
			p.CFrame = cf * CFrame.new(piece[3], piece[4], piece[5]) * RunSkin.Turn
			p.Parent = where
		end
	end
end

-- Edit ------------------------------------------------------------------------------------------------------------------

-- the meshes of an imported kit -> ReplicatedStorage.RunKit
function RunSkin.Install(imported: Instance): number
	local kit = ReplicatedStorage:FindFirstChild("RunKit") or Instance.new("Folder")
	kit.Name = "RunKit"
	kit.Parent = ReplicatedStorage
	local n = 0
	for _, d in imported:GetDescendants() do
		if d:IsA("MeshPart") then
			local glow = string.match(d.Name, "_g(%x%x%x%x%x%x)$")
			d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery = true, false, false, false
			d.CastShadow = not glow and d.Size.Magnitude > 3
			-- (white walls would glare in the sun: a big house is toned down a little)
			local tone = if string.sub(d.Name, 1, 7) == "HallLab" then 0.74 elseif string.sub(d.Name, 1, 4) == "Hall" then 0.84 elseif string.sub(d.Name, 1, 5) == "Place" then 0.92 else 1
			d.Color = if glow then Color3.fromHex(glow) else Color3.new(tone, tone, tone)
			d.Material = if glow then Enum.Material.Neon else Enum.Material.Plastic
			d.PivotOffset = CFrame.identity
			d.CFrame = CFrame.identity
			local old = kit:FindFirstChild(d.Name)
			if old then
				old:Destroy()
			end
			d.Parent = kit
			n += 1
		end
	end
	imported:Destroy()
	return n
end

function RunSkin.RecordAsync(): string
	local old = workspace:FindFirstChild("VoxSource")
	if old then
		old:Destroy()
	end
	local kit = ReplicatedStorage:FindFirstChild("RunKit") -- (record the plain blocks, not the skins)
	if kit then
		kit.Parent = nil
	end
	local all = Instance.new("Folder")
	all.Name = "VoxSource"
	local run = script.Parent
	local names = {}
	for key, build in require(run.RunSkinList) do
		local holder = Instance.new("Folder")
		holder.Name = key
		local ok, err = pcall(build, holder)
		if not ok then
			warn(key, err)
		end
		for _, m in holder:GetDescendants() do -- (what has its own skin is recorded on its own)
			if m:IsA("Model") and m:GetAttribute("Skin") and m:GetAttribute("Skin") ~= key then
				m:Destroy()
			end
		end
		holder.Parent = all
		table.insert(names, key)
		task.wait()
	end
	all.Parent = workspace
	if kit then
		kit.Parent = ReplicatedStorage
	end
	return table.concat(names, " ")
end

return RunSkin
