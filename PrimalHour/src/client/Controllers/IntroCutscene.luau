-- IntroCutscene (v144): plays the PRIMAL HOUR opening cutscene once per player (the server keeps
-- the "IntroSeen" flag in their save). Hand-off with the loading screen: after DEPLOY fades to
-- black, the loading screen sets PH_IntroPlay and waits while PH_IntroState is "Playing"; when this
-- sets "Done" the loading screen finishes its own restore and fades into the game. A debug replay
-- (DebugCommand "ResetIntro") plays it standalone, doing its own hiding/restoring.
-- Everything is local to this player: a client-built set, their own avatar as the actor, other
-- players hidden. Controls are off, the server keeps the character safe (SafeUntil) meanwhile.
-- Lighting is never touched; no lights are created. Hold Space / B / the button to skip.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Modules.Net)
local Audio = require(ReplicatedStorage.Shared.Config.Audio)
local Controllers = script.Parent
local State = require(Controllers.State)
local CameraController = require(Controllers.CameraController)
local Intro = Controllers.Intro
local Kit = require(Intro.Kit)
local Overlay = require(Intro.Overlay)
local Director = require(Intro.Director)

local IntroCutscene = {}

local player = Players.LocalPlayer
local playing = false

local function getTitleCard(): any
	local ok, mod = pcall(function()
		local loading = ReplicatedFirst:FindFirstChild("Loading")
		local m = loading and loading:FindFirstChild("TitleCard")
		return if m then require(m) else nil
	end)
	return if ok then mod else nil
end

-- hides every player character (and their name/health/billboards) for this client
local Hider = {}
Hider.__index = Hider

function Hider.new()
	local self = setmetatable({}, Hider)
	self.Parts = {} :: { [Instance]: number }
	self.Humanoids = {} :: { [Humanoid]: { number } }
	self.Guis = {} :: { [Instance]: boolean }
	self.Clock = 0
	return self
end

function Hider:Step(dt: number)
	self.Clock -= dt
	if self.Clock > 0 then
		-- cheap pass: keep the parts we already know hidden
		for inst in self.Parts do
			if inst.Parent and (inst :: any).LocalTransparencyModifier ~= 1 then
				(inst :: any).LocalTransparencyModifier = 1
			end
		end
		return
	end
	self.Clock = 0.5
	for _, p in Players:GetPlayers() do
		local char = p.Character
		if char then
			for _, d in char:GetDescendants() do
				if d:IsA("BasePart") or d:IsA("Decal") then
					if self.Parts[d] == nil then
						self.Parts[d] = (d :: any).LocalTransparencyModifier
					end
					(d :: any).LocalTransparencyModifier = 1
				elseif d:IsA("BillboardGui") or d:IsA("SurfaceGui") then
					if self.Guis[d] == nil then
						self.Guis[d] = d.Enabled
					end
					d.Enabled = false
				elseif d:IsA("Humanoid") then
					if self.Humanoids[d] == nil then
						self.Humanoids[d] = { d.NameDisplayDistance, d.HealthDisplayDistance }
					end
					d.NameDisplayDistance = 0
					d.HealthDisplayDistance = 0
				end
			end
		end
	end
end

function Hider:Restore()
	for inst, v in self.Parts do
		if inst.Parent then
			(inst :: any).LocalTransparencyModifier = v
		end
	end
	for g, v in self.Guis do
		if g.Parent then
			(g :: any).Enabled = v
		end
	end
	for h, v in self.Humanoids do
		if h.Parent then
			h.NameDisplayDistance = v[1]
			h.HealthDisplayDistance = v[2]
		end
	end
end

local function fire(what: string)
	pcall(function()
		Net.Get("Intro"):FireServer(what)
	end)
end

local function hipOffset(char: Model?): number
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hum and hrp then
		if hum.RigType == Enum.HumanoidRigType.R6 then
			return 3
		end
		return hum.HipHeight + hrp.Size.Y / 2
	end
	return 3
end

-- standalone = the loading screen is not covering for us (debug replay / late start)
function IntroCutscene.Play(standalone: boolean)
	if playing then
		return
	end
	playing = true
	player:SetAttribute("PH_IntroState", "Playing")
	fire("Start")

	local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
	local restore: { () -> () } = {}
	local conns: { RBXScriptConnection } = {}
	local overlay: any = nil
	local director: any = nil
	local hider = Hider.new()
	local skipped = false

	local ok, err = xpcall(function()
		-- the screen starts black
		overlay = Overlay.new(playerGui)
		overlay:Fade(1, 0)

		-- standalone: hide the game's UI ourselves
		if standalone then
			local shown = {}
			for _, g in playerGui:GetChildren() do
				if g:IsA("ScreenGui") and g ~= overlay.Gui and g.Enabled then
					g.Enabled = false
					table.insert(shown, g)
				end
			end
			table.insert(restore, function()
				for _, g in shown do
					if g.Parent then
						g.Enabled = true
					end
				end
			end)
			pcall(function()
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
			end)
			table.insert(restore, function()
				pcall(function()
					StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, true)
					StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, true)
					StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.EmotesMenu, true)
				end)
			end)
			ContextActionService:BindActionAtPriority("PH_IntroSink", function()
				return Enum.ContextActionResult.Sink
			end, false, 3050, Enum.PlayerActions.CharacterForward, Enum.PlayerActions.CharacterBackward, Enum.PlayerActions.CharacterLeft, Enum.PlayerActions.CharacterRight, Enum.PlayerActions.CharacterJump, Enum.UserInputType.MouseButton1, Enum.UserInputType.MouseButton2, Enum.KeyCode.Tab, Enum.KeyCode.E, Enum.KeyCode.F, Enum.KeyCode.Q, Enum.KeyCode.R, Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY, Enum.KeyCode.ButtonR2, Enum.KeyCode.ButtonL2)
			table.insert(restore, function()
				ContextActionService:UnbindAction("PH_IntroSink")
			end)
		end

		-- sounds: the cutscene's own groups; the game's music and ambience step aside
		local master = SoundService:FindFirstChild("PH_Master") or SoundService
		local musicGroup = Instance.new("SoundGroup")
		musicGroup.Name = "PH_IntroMusic"
		musicGroup.Volume = 1
		musicGroup.Parent = master
		local sfxGroup = Instance.new("SoundGroup")
		sfxGroup.Name = "PH_IntroSfx"
		sfxGroup.Volume = 1
		sfxGroup.Parent = master
		Kit.MusicGroup, Kit.SfxGroup = musicGroup, sfxGroup
		table.insert(restore, function()
			musicGroup:Destroy()
			sfxGroup:Destroy()
		end)
		for _, name in { "PH_Music", "PH_Ambience" } do
			local g = master:FindFirstChild(name, true)
			if g and g:IsA("SoundGroup") then
				local before = g.Volume
				TweenService:Create(g, TweenInfo.new(1), { Volume = 0 }):Play()
				table.insert(restore, function()
					TweenService:Create(g, TweenInfo.new(1.5), { Volume = before }):Play()
				end)
			end
		end

		-- the set
		local folder = Instance.new("Folder")
		folder.Name = "PH_IntroSet"
		folder.Parent = workspace
		Kit.Folder = folder
		Kit.ResetClock()
		table.insert(restore, function()
			folder:Destroy()
		end)
		Kit.LoadSounds(Audio.Intro or {})

		-- the real character waits, invisible, where it is
		local char = player.Character or player.CharacterAdded:Wait()
		local hrp = char:WaitForChild("HumanoidRootPart", 10) :: BasePart?
		local wasAnchored = hrp and hrp.Anchored
		if hrp then
			hrp.Anchored = true
		end
		table.insert(restore, function()
			local c = player.Character
			local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				root.Anchored = if root == hrp then (wasAnchored or false) else false
			end
		end)
		pcall(function()
			player:RequestStreamAroundAsync(Vector3.new(0, 30, 925), 6)
		end)

		director = Director.new({
			Player = player,
			Folder = folder,
			Overlay = overlay,
			TitleCard = getTitleCard(),
		})
		if not director.Actor then
			error("could not build the scientist from the avatar")
		end
		Kit.Preload(3)

		-- game state
		State.Set("Cinematic", true)
		State.SetMouseFree("Intro", true)
		local promptsWere = ProximityPromptService.Enabled
		ProximityPromptService.Enabled = false
		table.insert(restore, function()
			State.Set("Cinematic", false)
			State.SetMouseFree("Intro", false)
			ProximityPromptService.Enabled = promptsWere
		end)

		-- skip
		overlay:EnableSkip(function()
			skipped = true
			Kit.Skipped = true
		end)

		-- run: the clock, the director and the scripted poses tick in PreSimulation (the cutscene
		-- figures have no Animator: every joint is written here)
		local errored = false
		local studio = RunService:IsStudio()
		table.insert(conns, RunService.PreSimulation:Connect(function(dt)
			if skipped then
				return
			end
			dt = math.min(dt, 1 / 15)
			local sdt = dt * Kit.Speed
			if studio then
				-- Studio review: PH_IntroRate speeds the clock up, PH_IntroHold stops it at a time
				sdt *= player:GetAttribute("PH_IntroRate") or 1
				local hold = player:GetAttribute("PH_IntroHold")
				if hold and Kit.T + sdt >= hold then
					sdt = math.max(0, hold - Kit.T)
				end
				player:SetAttribute("PH_IntroT", math.floor((Kit.T + sdt) * 100) / 100)
			end
			Kit.T += sdt
			Kit.RunDue()
			local okUpdate, updErr = pcall(function()
				director:Update(Kit.T, sdt)
				director.Actor:ApplyPoses()
			end)
			if not okUpdate and not errored then
				errored = true
				warn("[PRIMAL HOUR] intro update error:", updErr)
			end
			hider:Step(dt)
		end))
		local camera = workspace.CurrentCamera
		RunService:BindToRenderStep("PH_IntroCamera", Enum.RenderPriority.Camera.Value + 10, function(dt)
			local cam = workspace.CurrentCamera
			if not cam or skipped then
				return
			end
			local okCam, cf, fov = pcall(function()
				return director:Camera(Kit.T, dt * Kit.Speed)
			end)
			if okCam and cf then
				cam.CameraType = Enum.CameraType.Scriptable
				cam.CFrame = cf * Kit.ShakeCF(dt)
				cam.FieldOfView = fov or 60
				-- the engine draws and details the world around Focus: keep it in front of the lens,
				-- or the lab (far from the waiting character) is not drawn at all
				cam.Focus = cf * CFrame.new(0, 0, -12)
			end
		end)
		table.insert(restore, function()
			RunService:UnbindFromRenderStep("PH_IntroCamera")
		end)
		local _ = camera

		-- wait for the end (or a skip)
		while Kit.T < Director.LENGTH and not skipped do
			task.wait()
		end
		if skipped then
			overlay:DisableSkip()
			overlay:Fade(1, 0.35)
			Kit.StopAll(0.35)
			task.wait(0.4)
		else
			overlay:DisableSkip()
			overlay:Fade(1, 0)
		end

		-- put the real character where the scientist ended up: by the broken gate, facing it
		local c = player.Character
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - Vector3.new(0, 25, 905)).Magnitude < 140 then
			root.CFrame = director:FinalCF(hipOffset(c))
			pcall(function()
				CameraController.LookToward(Vector3.new(0, 0, 1), -6)
			end)
		end
	end, debug.traceback)
	if not ok then
		warn("[PRIMAL HOUR] intro cutscene failed:", err)
	end

	-- restore everything, then hand back
	for _, c in conns do
		c:Disconnect()
	end
	if director then
		pcall(function()
			director:Destroy()
		end)
	end
	pcall(Kit.Cleanup)
	pcall(function()
		hider:Restore()
	end)
	for i = #restore, 1, -1 do
		pcall(restore[i])
	end
	Kit.Speed = 1
	fire("Done")
	player:SetAttribute("PH_IntroState", "Done")
	player:SetAttribute("PH_IntroPlay", nil)
	if overlay then
		if standalone then
			overlay:Fade(0, 0.8)
			task.delay(0.9, function()
				overlay:Destroy()
			end)
		else
			-- the loading screen's own black frame takes over before this one goes
			task.delay(0.3, function()
				overlay:Destroy()
			end)
		end
	end
	playing = false
end

function IntroCutscene.Init()
	task.spawn(function()
		-- the server sets IntroSeen when the save loads
		local t0 = os.clock()
		while player:GetAttribute("IntroSeen") == nil and os.clock() - t0 < 60 do
			task.wait(0.2)
		end
		local function maybePlay()
			if playing or player:GetAttribute("IntroSeen") ~= false then
				return
			end
			if player:GetAttribute("PH_Loaded") then
				IntroCutscene.Play(true)
			else
				-- the loading screen asks for it right after DEPLOY
				while not player:GetAttribute("PH_Loaded") and not player:GetAttribute("PH_IntroPlay") do
					task.wait(0.1)
				end
				if player:GetAttribute("PH_IntroPlay") and not player:GetAttribute("PH_Loaded") then
					IntroCutscene.Play(false)
				elseif player:GetAttribute("IntroSeen") == false then
					IntroCutscene.Play(true)
				end
			end
		end
		maybePlay()
		player:GetAttributeChangedSignal("IntroSeen"):Connect(function()
			if player:GetAttribute("IntroSeen") == false then
				task.defer(maybePlay)
			end
		end)
	end)
end

return IntroCutscene
