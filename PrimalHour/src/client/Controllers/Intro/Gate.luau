-- Intro/Gate (v144): the outpost Time Gate as the intro shows it. A local copy of the real gate
-- stands in while the real one is hidden: whole at first (the broken cell put back, the two fallen
-- pieces still up in the ring), then it breaks in scene 6 and the pieces fall to exactly where the
-- real wreckage lies, so swapping back to the real gate behind the black screen is seamless.
-- Also lays two ground power cables for the little dinos to chew. No lights are added.

local CollectionService = game:GetService("CollectionService")

local Kit = require(script.Parent.Kit)

local Gate = {}
Gate.__index = Gate

Gate.RC = Vector3.new(0, 39.4, 942) -- ring centre
Gate.PORTAL_RADIUS = 10.4

local ORANGE = Color3.fromRGB(236, 120, 40)
local STONE = Color3.fromRGB(162, 154, 138)

export type Gate = typeof(setmetatable({} :: { [string]: any }, Gate))

local function near(a: Vector3, b: Vector3, r: number): boolean
	return (a - b).Magnitude <= r
end

local function sameColor(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 0.06
end

function Gate.new(parent: Instance): Gate
	local self = setmetatable({}, Gate) :: any
	self.Folder = Instance.new("Folder")
	self.Folder.Name = "Gate"
	self.Folder.Parent = parent
	self.Hidden = {}
	self.Emitters = {}
	self.Pieces = {}
	self.Cores = {}
	self.Sparks = {}
	self.CoreGlow = 0 -- 0 = cores hidden (portal working), 1 = broken flicker like the real gate
	self.CableParts = {}

	local world = workspace:FindFirstChild("World")
	local outpost = world and world:FindFirstChild("Outpost")
	local real = outpost and outpost:FindFirstChild("TimeGate")
	self.Real = real
	if real then
		-- hide the real gate (its own light is left alone)
		for _, d in real:GetDescendants() do
			if d:IsA("BasePart") then
				self.Hidden[d] = d.LocalTransparencyModifier
				d.LocalTransparencyModifier = 1
			elseif d:IsA("Decal") or d:IsA("Texture") then
				self.Hidden[d] = d.LocalTransparencyModifier
				d.LocalTransparencyModifier = 1
			elseif d:IsA("ParticleEmitter") or d:IsA("Beam") then
				self.Emitters[d] = d.Enabled
				d.Enabled = false
			end
		end
		local ok, clone = pcall(function()
			local wasArchivable = real.Archivable
			real.Archivable = true
			local c = real:Clone()
			real.Archivable = wasArchivable
			return c
		end)
		if ok and clone then
			self:_prepare(clone)
		end
	end
	self:_cables()
	return self
end

function Gate._prepare(self: Gate, clone: Model)
	clone.Name = "IntroGate"
	for _, d in clone:GetDescendants() do
		for _, tag in CollectionService:GetTags(d) do
			CollectionService:RemoveTag(d, tag)
		end
		if d:IsA("Light") or d:IsA("Script") or d:IsA("LocalScript") or d:IsA("ProximityPrompt") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			d.LocalTransparencyModifier = 0
			if d.Name == "Core" then
				table.insert(self.Cores, { Part = d, Base = d.Transparency })
				d.Transparency = 1
			end
		elseif d:IsA("ParticleEmitter") then
			d.Enabled = false
			table.insert(self.Sparks, d)
		end
	end
	for _, d in clone:GetDescendants() do
		if d:IsA("BasePart") then
			-- the two fallen pieces go back up into the ring, slightly proud so they don't flicker
			local rc = Gate.RC
			if near(d.Position, Vector3.new(9, 26.4, 947), 1.6) and sameColor(d.Color, STONE) then
				-- 4 deep: centred just in front of the ring centre plane so its face sits 0.06 proud
				table.insert(self.Pieces, { Part = d, Final = d.CFrame, Start = CFrame.new(rc + Vector3.new(9.5, 8.5, -0.06)), Delay = 0.25 })
			elseif near(d.Position, Vector3.new(12, 26.4, 939), 1.6) and sameColor(d.Color, ORANGE) then
				-- 3 deep: pulled forward half a stud more for the same 0.06 margin
				table.insert(self.Pieces, { Part = d, Final = d.CFrame, Start = CFrame.new(rc + Vector3.new(11.8, 5.5, -0.56)), Delay = 0 })
			end
		end
	end
	-- put the broken cell back (it falls onto the dais when the gate breaks)
	local cell = Kit.Part({
		Name = "MissingCell",
		Color = ORANGE,
		Size = Vector3.new(2, 2, 4),
		CFrame = CFrame.new(Gate.RC + Vector3.new(7, 9, 0)),
		Studs = true,
		Parent = clone,
	})
	table.insert(self.Pieces, {
		Part = cell,
		Final = CFrame.new(6.2, 26.4, 934.5) * CFrame.Angles(0.4, 0.7, 0.15),
		Start = cell.CFrame,
		Delay = 0.12,
	})
	for _, p in self.Pieces do
		p.Part.CFrame = p.Start
	end
	clone.Parent = self.Folder
	self.Clone = clone
end

-- chunky ground cables from each pylon foot over the dais to the ring base
function Gate._cables(self: Gate)
	local rc = Gate.RC
	self.CableRuns = {}
	for _, s in { -1, 1 } do
		local pts = {
			Vector3.new(s * 18.6, 24.55, rc.Z - 1.5),
			Vector3.new(s * 15.6, 24.55, rc.Z - 2.5),
			Vector3.new(s * 14.6, 25.75, rc.Z - 2.5),
			Vector3.new(s * 10.5, 25.75, rc.Z - 1.6),
		}
		for i = 1, #pts - 1 do
			local part = Kit.Beam(pts[i], pts[i + 1], 0.8, 0.7, { Name = "IntroCable", Color = Color3.fromRGB(32, 34, 40), Parent = self.Folder })
			table.insert(self.CableParts, part)
			-- the coupler only on the stretch in view (the first one runs inside the pylon's base)
			if i == 3 then
				Kit.Beam(pts[i]:Lerp(pts[i + 1], 0.45), pts[i]:Lerp(pts[i + 1], 0.55), 1.1, 1, { Name = "IntroCoupler", Color = ORANGE, Parent = self.Folder })
			end
		end
		-- the stretch lying on the upper dais, in the open: where the little dinos chew (cable centre line)
		self.CableRuns[s] = { pts[3], pts[4] }
	end
end

-- t = seconds since the break started: pieces drop with a little bounce
function Gate.StepBreak(self: Gate, t: number)
	for _, p in self.Pieces do
		local k = math.clamp((t - p.Delay) / 0.55, 0, 1)
		if k <= 0 then
			p.Part.CFrame = p.Start
		elseif k < 1 then
			local fall = k * k
			local pos = p.Start.Position:Lerp(p.Final.Position, fall)
			local rot = p.Start.Rotation:Lerp(p.Final.Rotation, k)
			p.Part.CFrame = CFrame.new(pos) * rot
		else
			p.Part.CFrame = p.Final
		end
	end
end

function Gate.Step(self: Gate, _dt: number)
	if #self.Cores == 0 then
		return
	end
	local glow = self.CoreGlow
	for _, c in self.Cores do
		if glow <= 0 then
			c.Part.Transparency = 1
		else
			local on = math.random() < 0.55 + 0.4 * glow
			c.Part.Transparency = if on then c.Base else 0.92
		end
	end
end

function Gate.SetSparks(self: Gate, on: boolean)
	for _, e in self.Sparks do
		e.Enabled = on
	end
end

-- puts the real gate back and removes the stand-in
function Gate.Restore(self: Gate)
	for inst, ltm in self.Hidden do
		if inst.Parent then
			(inst :: any).LocalTransparencyModifier = ltm
		end
	end
	table.clear(self.Hidden)
	for e, enabled in self.Emitters do
		if e.Parent then
			e.Enabled = enabled
		end
	end
	table.clear(self.Emitters)
	self.Folder:Destroy()
end

return Gate
