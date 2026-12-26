-- RunArrival (v171, survival place only): how a run begins.
--   1. falling through time   2. the helicopter over the jungle   3. a giant flyer hits it   4. black, crash
--   5. you wake up in the grass, look up at the trees, then at a campfire ... SURVIVE 30 DAYS!
-- Hand-off with the loading screen like the big intro (PH_IntroPlay / PH_IntroState). HOLD TO SKIP works for
-- everybody on their own screen; the first one through tells the server to start the clock ("Ready").

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Audio = require(Shared.Config.Audio)
local Config = require(Shared.Config.Survival)
local Net = require(Shared.Modules.Net)
local Place = require(Shared.Modules.Place)

local Controllers = script.Parent
local AudioController = require(Controllers.AudioController)
local State = require(Controllers.State)
local TimeTunnel = require(Controllers.TimeTunnel)
local Actor = require(Controllers.Intro.Actor)
local Kit = require(Controllers.Intro.Kit)
local Overlay = require(Controllers.Intro.Overlay)
local Puppet = require(Controllers.Intro.Puppet)

local RunArrival = {}

local player = Players.LocalPlayer
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local SEATS = { V(1.5, 0, -3.2), V(-1.5, 0, -3.2), V(-1.7, 0, 1), V(1.7, 0, 1), V(0, 0, 1.6) }
local SKIP = "PH_ARRIVAL_SKIP"

local playing: { Sound } = {}
local function sound(name: string, volume: number?, pitch: number?, loop: boolean?): Sound?
	local def = Audio.Intro[name] or Audio.Fx[name]
	if not def then
		return nil
	end
	local id = tostring(def.Id)
	local s = Instance.new("Sound")
	s.SoundId = if string.find(id, "^rbxasset") then id else "rbxassetid://" .. id
	s.Volume = (def.Volume or 0.7) * (volume or 1)
	s.PlaybackSpeed = (def.Pitch or 1) * (pitch or 1)
	s.Looped = loop == true
	s.Parent = game:GetService("SoundService")
	s:Play()
	table.insert(playing, s)
	if not loop then
		s.Ended:Once(function()
			s:Destroy()
		end)
	end
	return s
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end


function RunArrival.Play()
	player:SetAttribute("PH_IntroState", "Playing")
	State.Set("Cinematic", true)
	GuiService.TouchControlsEnabled = false
	local overlay = Overlay.new(player:WaitForChild("PlayerGui"))
	overlay.Gui.Parent = player.PlayerGui
	overlay:Fade(1, 0)
	overlay:Bars(true, 0)
	local folder = Instance.new("Folder")
	folder.Name = "PH_Arrival"
	folder.Parent = workspace

	local skipped = false
	overlay:EnableSkip(function()
		skipped = true
	end)
	local function wait(seconds: number)
		local t0 = os.clock()
		while os.clock() - t0 < seconds do
			if skipped then
				error(SKIP, 0)
			end
			task.wait()
		end
	end

	local tunnel: any = nil
	local actors: { any } = {}
	local sim: RBXScriptConnection? = nil
	local bound = false
	local shake = 0
	local anchored: BasePart? = nil

	local ok, err = pcall(function()
		local root = player.Character and player.Character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
		if root then
			root.Anchored = true
			anchored = root
		end
		-- 1. falling through time ---------------------------------------------------------------------------
		local ids = {}
		for _, p in Players:GetPlayers() do
			table.insert(ids, p.UserId)
		end
		-- the actors for the helicopter load while we fall
		local heliTemplate = ReplicatedStorage:WaitForChild("RunModels"):WaitForChild("Helicopter") :: Model
		local heli = heliTemplate:Clone()
		for _, d in heli:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false
			end
		end
		heli:PivotTo(CF(0, 2000, 0))
		heli.Parent = folder
		for i, p in Players:GetPlayers() do
			if i <= 5 then
				task.spawn(function()
					local got, a = pcall(Actor.new, p, folder)
					if got and a then
						if folder.Parent then
							actors[i] = a
							a:Pose("Scoot", 1, 100)
							a.Paddle = 0
						else
							a:Destroy()
						end
					end
				end)
			end
		end
		tunnel = TimeTunnel.new(ids)
		sound("Rush", 0.8)
		sound("Warp", 0.7)
		overlay:Fade(0, 0.5)
		wait(3.4)
		overlay:SetWhite(1, 0.35)
		sound("WarpOut", 0.8)
		wait(0.4)
		tunnel:Destroy()
		tunnel = nil

		-- 2. over the jungle -----------------------------------------------------------------------------------
		local flyer = Puppet.new("Pteranodon", 42, folder)
		local from, to = V(250, 104, 190), V(40, 82, 26)
		local dir = (to - from).Unit
		local base = CFrame.lookAt(from, from + dir)
		local FLY, FALL = 7.2, 2.7
		local HIT = 5.7
		local started = os.clock()
		local rotor, tail = heli:FindFirstChild("Rotor") :: Model?, heli:FindFirstChild("TailRotor") :: Model?
		local rel0 = rotor and heli:GetPivot():ToObjectSpace(rotor:GetPivot())
		local relT = tail and heli:GetPivot():ToObjectSpace(tail:GetPivot())
		local heliCF = base
		local function pose(t: number): CFrame
			local p = from + dir * 32 * math.min(t, HIT) + V(0, math.sin(t * 1.3) * 1.2, 0)
			local cf = CFrame.lookAt(p, p + dir) * ANG(-0.1, 0, math.sin(t * 0.9) * 0.05)
			if t > HIT then -- it falls, spinning
				local k = t - HIT
				p += dir * 26 * k + V(0, -9 * k * k, 0)
				cf = CFrame.lookAt(p, p + dir) * ANG(-0.1 - k * 0.22, k * 3.4, math.sin(k * 5) * 0.4)
			end
			return cf
		end
		local flap = 0
		sim = RunService.PreSimulation:Connect(function(dt)
			local t = os.clock() - started
			heliCF = pose(t)
			heli:PivotTo(heliCF)
			local spin = t * (if t > HIT then 9 else 26)
			if rotor and rel0 then
				rotor:PivotTo(heliCF * rel0 * ANG(0, spin, 0))
			end
			if tail and relT then
				tail:PivotTo(heliCF * relT * ANG(spin, 0, 0))
			end
			for i, a in actors do
				local s = SEATS[i]
				a:Seat(heliCF * CF(s.X, 2.5, s.Z) * ANG(0, math.pi, 0), 90)
				pcall(function()
					a:Step(dt)
					a:ApplyPoses()
				end)
			end
			if flyer then
				-- it comes from behind, high up, and rams the tail
				local k = (t - 2.6) / (HIT - 2.6)
				local hit = pose(HIT)
				local start = hit * V(46, 58, 150)
				local at = if k < 1 then start:Lerp(hit * V(1, 5, 7), smooth(math.max(k, 0)) ^ 1.6) else (hit * V(1, 5, 7)) + (hit.LookVector * -0.4 + V(0.6, 0.55, 0)) * (t - HIT) * 60
				local ahead = if k < 1 then hit * V(1, 5, 7) else at + V(40, 34, 20)
				flyer.CF = CFrame.lookAt(at, ahead) * ANG(0, 0, math.sin(t * 1.4) * 0.15)
				flyer.Visible = k > -0.1
				flyer.Jaw = if k > 0.45 and k < 1.1 then 1.1 else 0.2
				flap += dt * (if k > 0.75 then 3 else 7)
				flyer.ArmReach = math.sin(flap)
				flyer:Step(dt)
			end
			shake = math.max(0, shake - dt * 1.4)
		end)
		local fire: ParticleEmitter? = nil
		local shot = 1
		RunService:BindToRenderStep("PH_Arrival", Enum.RenderPriority.Camera.Value + 30, function()
			local t = os.clock() - started
			local cam = workspace.CurrentCamera
			local cf, fov
			if shot == 1 then -- beside it, the jungle rushing by
				local k = smooth(t / 3.2)
				cf = CFrame.lookAt(heliCF * V(26 - k * 8, 5 - k * 2, -20 + k * 12), heliCF * V(0, 3, -1))
				fov = 58
			elseif shot == 2 then -- in front, looking back: something is coming
				cf = CFrame.lookAt(heliCF * V(-7, 3.4, -20), heliCF * V(4, 8, 24))
				fov = 60
			else -- from the side: it gets rammed and goes down
				cf = CFrame.lookAt(pose(HIT) * V(-44, 9, -26), heliCF.Position + V(0, 3, 0))
				fov = 60
			end
			local n = os.clock() * 22
			local s = shake + 0.03
			cam.CameraType = Enum.CameraType.Scriptable
			cam.CFrame = cf * ANG(math.noise(n, 1) * 0.09 * s, math.noise(n, 5) * 0.09 * s, math.noise(n, 9) * 0.07 * s)
			cam.FieldOfView = fov
			cam.Focus = CF(heliCF.Position)
		end)
		bound = true
		local engine = sound("AirboatEngine", 0.6, 1.25, true)
		sound("Jungle", 0.6)
		overlay:SetWhite(0, 0.7)
		overlay:Caption("DINO LAND", "100 million years ago", 1.6)
		wait(3.0)
		shot = 2
		sound("Roar", 0.9, 1.5)
		sound("WingFlap", 1.2, 0.6)
		wait(1.4)
		sound("DangerMusic", 0.9)
		sound("Roar", 1, 1.3)
		wait(0.45)
		shot = 3
		wait(HIT - 4.85)
		-- 3. the hit
		shake = 1.6
		overlay:Flash(0.9, 0.5)
		sound("VehicleCrash", 1.2)
		sound("MetalHit", 1.2)
		sound("Boom", 0.8)
		local body = heli.PrimaryPart
		if body then
			for _, look in { { Color3.fromRGB(255, 170, 50), Color3.fromRGB(230, 60, 20), 2.6, 60, 0.4 }, { Color3.fromRGB(70, 66, 74), Color3.fromRGB(30, 28, 34), 5, 40, 1.5 } } do
				local e = Instance.new("ParticleEmitter")
				e.Texture = "rbxasset://textures/particles/smoke_main.dds"
				e.Color = ColorSequence.new(look[1], look[2])
				e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, look[3]), NumberSequenceKeypoint.new(1, look[3] * 2.4) })
				e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
				e.Rate = look[4]
				e.Lifetime = NumberRange.new(look[5], look[5] * 1.5)
				e.Speed = NumberRange.new(2, 6)
				e.Parent = body
				fire = e
			end
		end
		sound("Gasp", 0.8)
		if engine then
			engine.PlaybackSpeed *= 0.7
		end
		wait(FALL - 0.6)
		-- 4. black
		overlay:Fade(1, 0.35)
		wait(0.4)
		sound("AnnihilationHit", 0.9)
		sound("Explosion", 0.8)
		if engine then
			engine:Destroy()
		end
		wait(1.5)
		if sim then
			sim:Disconnect()
			sim = nil
		end
		folder:ClearAllChildren()
		table.clear(actors)
		-- 5. awake: a blurry look at the sky and the treetops, then at the campfire
		local home = V(0, 22, 0)
		local eye = V(-17, 23.4, -12)
		local t5 = os.clock()
		RunService:UnbindFromRenderStep("PH_Arrival")
		RunService:BindToRenderStep("PH_Arrival", Enum.RenderPriority.Camera.Value + 30, function()
			local t = os.clock() - t5
			local cam = workspace.CurrentCamera
			local k = smooth((t - 1.9) / 2.3)
			local up = smooth((t - 1.2) / 2)
			local at = eye + V(0, up * 2.6, 0)
			local a = CFrame.lookAt(at, at + V(-0.9, 1 - up * 0.3, 0.5)) * ANG(0, 0, 0.35 * (1 - up))
			local b = CFrame.lookAt(at, home + V(0, 3.5, 0))
			cam.CameraType = Enum.CameraType.Scriptable
			cam.CFrame = a:Lerp(b, k) * ANG(math.noise(t, 2) * 0.03, math.noise(t, 6) * 0.03, 0)
			cam.FieldOfView = 68
			cam.Focus = CF(home)
		end)
		sound("Heartbeat", 0.9)
		overlay:Fade(0.35, 0.7) -- blinking
		wait(0.8)
		overlay:Fade(1, 0.25)
		wait(0.35)
		sound("Heartbeat", 0.8)
		overlay:Fade(0, 0.8)
		sound("Fire", 0.6)
		wait(2.1)
		sound("PowerUp", 0.6)
		wait(1.7)
	end)
	if not ok and err ~= SKIP then
		warn("[PRIMAL HOUR] arrival failed:", err)
	end

	overlay:Fade(1, if ok then 0.3 else 0.15)
	task.wait(0.32)
	if tunnel then
		tunnel:Destroy()
	end
	if sim then
		sim:Disconnect()
	end
	if bound then
		RunService:UnbindFromRenderStep("PH_Arrival")
	end
	for _, a in actors do
		pcall(function()
			a:Destroy()
		end)
	end
	folder:Destroy()
	for _, s in playing do
		if s.Parent then
			game:GetService("TweenService"):Create(s, TweenInfo.new(0.6), { Volume = 0 }):Play()
			game:GetService("Debris"):AddItem(s, 0.7)
		end
	end
	table.clear(playing)
	if anchored and anchored.Parent then
		anchored.Anchored = false
	end
	GuiService.TouchControlsEnabled = true
	overlay:SetWhite(0, 0)
	State.Set("Cinematic", false)
	pcall(function()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			require(Controllers.CameraController).LookToward((V(0, root.Position.Y, 0) - root.Position).Unit, -4)
		end
	end)
	player:SetAttribute("PH_IntroState", "Done")
	player:SetAttribute("PH_IntroPlay", nil)
	task.delay(0.3, function()
		overlay:Destroy()
	end)
	Net.Get("Run"):FireServer("Ready")
	-- (the run may be on already: a friend was faster)
	if ReplicatedStorage:GetAttribute("Run_State") == "Play" then
		task.wait(0.9)
		require(Controllers.Parent.UI.RunUI).Title(`SURVIVE {Config.Nights} DAYS!`, "Keep the fire burning!")
	end
end

function RunArrival.Init()
	task.spawn(function()
		-- the loading screen asks for it right after the loading bar
		while not player:GetAttribute("PH_IntroPlay") and not player:GetAttribute("PH_Loaded") do
			task.wait(0.1)
		end
		if player:GetAttribute("PH_IntroPlay") and player:GetAttribute("Run_Return") then
			-- v181: back in a run they know: straight to the camp
			player:SetAttribute("PH_IntroState", "Playing")
			task.wait(0.4)
			player:SetAttribute("PH_IntroState", "Done")
			player:SetAttribute("PH_IntroPlay", nil)
			Net.Get("Run"):FireServer("Ready")
			task.wait(1.5)
			require(Controllers.Parent.UI.RunUI).Title("WELCOME BACK!", `Day {ReplicatedStorage:GetAttribute("Run_Night") or 1}`)
		elseif player:GetAttribute("PH_IntroPlay") then
			RunArrival.Play()
		else
			Net.Get("Run"):FireServer("Ready")
		end
	end)
end

return RunArrival
