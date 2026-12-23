-- TimeTunnel (v170): falling through time. Used when a team leaves the lobby and again while the survival
-- place loads. A shaft of glowing blocks rushes up past the camera while the team tumbles down the middle.
-- All local, all our own blocks, no lights: about 100 anchored parts moved with one BulkMoveTo a frame.
--   local t = TimeTunnel.new(userIds)   t:Destroy()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Controllers = script.Parent
local Actor = require(Controllers.Intro.Actor)

local TimeTunnel = {}
TimeTunnel.__index = TimeTunnel

local BASE = Vector3.new(0, 6000, 0)
local RINGS, SIDES, GAP, R = 13, 8, 15, 19
local COLORS = { Color3.fromRGB(70, 200, 255), Color3.fromRGB(150, 100, 255), Color3.fromRGB(255, 160, 50), Color3.fromRGB(90, 255, 200) }

local function part(folder: Instance, material: Enum.Material, color: Color3, size: Vector3): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material = material
	p.Color = color
	p.Size = size
	p.Parent = folder
	return p
end

function TimeTunnel.new(userIds: { number })
	local self = setmetatable({}, TimeTunnel) :: any
	local folder = Instance.new("Folder")
	folder.Name = "PH_TimeTunnel"
	folder.Parent = workspace
	self.Folder = folder
	self.Parts, self.CFs, self.Actors = {}, {}, {}
	self.T = 0
	for i = 0, RINGS - 1 do
		for k = 0, SIDES - 1 do
			local neon = (i + k) % 3 ~= 0
			table.insert(self.Parts, part(
				folder,
				if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic,
				if neon then COLORS[i % #COLORS + 1]:Lerp(Color3.new(0, 0, 0), 0.25) else Color3.fromRGB(28, 30, 84),
				if neon then Vector3.new(1.1, 9 + k % 3 * 3, 1.1) else Vector3.new(9, 6, 3)
			))
			table.insert(self.CFs, CFrame.identity)
		end
	end
	-- a dark tube behind it, so no sky shows
	for k = 0, SIDES - 1 do
		local wall = part(folder, Enum.Material.Neon, Color3.fromRGB(10, 10, 40), Vector3.new(26, 420, 1))
		wall.CFrame = CFrame.new(BASE - Vector3.new(0, 130, 0)) * CFrame.Angles(0, k / SIDES * math.pi * 2, 0) * CFrame.new(0, 0, 27)
	end
	for i, id in userIds do
		local player = Players:GetPlayerByUserId(id)
		if player and i <= 5 then
			task.spawn(function()
				local ok, actor = pcall(Actor.new, player, folder)
				if ok and actor then
					if self.Folder then
						actor.Move = "Fall"
						self.Actors[i] = actor
					else
						actor:Destroy()
					end
				end
			end)
		end
	end
	self.Count = math.min(#userIds, 5)
	self.Sim = RunService.PreSimulation:Connect(function(dt)
		for i, a in self.Actors do
			local t = self.T + i * 1.7
			local ang = (i - 1) / math.max(self.Count, 1) * math.pi * 2 + self.T * 0.35
			local off = if self.Count == 1 then 0 else 4.2
			a.CF = CFrame.new(BASE + Vector3.new(math.cos(ang) * off + math.sin(t * 1.3), math.sin(t * 1.9) * 1.6, math.sin(ang) * off + math.cos(t) * 0.8))
				* CFrame.Angles(math.sin(t * 0.9) * 0.9 - 0.8, t * 0.9, math.sin(t * 1.4) * 0.6)
			pcall(function()
				a:Step(dt)
				a:ApplyPoses()
			end)
		end
	end)
	RunService:BindToRenderStep("PH_TimeTunnel", Enum.RenderPriority.Camera.Value + 20, function(dt)
		self:_step(dt)
	end)
	self:_step(0)
	return self
end

function TimeTunnel:_step(dt: number)
	self.T += dt
	local t = self.T
	local n = 0
	for i = 0, RINGS - 1 do
		local y = (i * GAP + t * 95) % (RINGS * GAP) - RINGS * GAP * 0.72 -- rushing up = we fall
		for k = 0, SIDES - 1 do
			n += 1
			local a = k / SIDES * math.pi * 2 + i * 0.4 + t * (if i % 2 == 0 then 0.5 else -0.35)
			self.CFs[n] = CFrame.new(BASE + Vector3.new(math.cos(a) * R, y, math.sin(a) * R)) * CFrame.Angles(0, -a + math.pi / 2, 0)
		end
	end
	workspace:BulkMoveTo(self.Parts, self.CFs, Enum.BulkMoveMode.FireCFrameChanged)
	local cam = workspace.CurrentCamera
	if cam then
		local spin = t * 0.3
		local from = BASE + Vector3.new(math.sin(spin) * 6, 17 - math.min(t, 3) * 1.2, math.cos(spin) * 6)
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = CFrame.lookAt(from, BASE + Vector3.new(0, -3, 0), Vector3.new(math.sin(spin), 0, math.cos(spin)))
			* CFrame.Angles(math.noise(t * 5, 1) * 0.03, math.noise(t * 5, 4) * 0.03, math.sin(t * 0.8) * 0.12)
		cam.FieldOfView = 82
		cam.Focus = CFrame.new(BASE)
	end
end

function TimeTunnel:Destroy()
	RunService:UnbindFromRenderStep("PH_TimeTunnel")
	self.Sim:Disconnect()
	local f = self.Folder
	self.Folder = nil
	for _, a in self.Actors do
		pcall(function()
			a:Destroy()
		end)
	end
	if f then
		f:Destroy()
	end
	local cam = workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = 70
	end
end

return TimeTunnel
