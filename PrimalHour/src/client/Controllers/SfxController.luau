-- SfxController: 3D sound effects.
--  * gunshots (local shots instantly, other players / turrets / jeep gun from ShotFx)
--  * dino roars (RoarAt attribute) and growls when a predator turns hostile, pitched by size
--  * footsteps for player characters (replaces the default Roblox running sound) and heavy
--    footfalls for big dinos
-- Ids live in Config.Audio.Sfx; a blank id is silent.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Audio = require(Shared.Config.Audio)
local DinosConfig = require(Shared.Config.Dinos)
local Net = require(Shared.Modules.Net)
local WorldShape = require(Shared.Modules.WorldShape)

local AudioController = require(script.Parent.AudioController)

local SfxController = {}
local isWet: (BasePart, Humanoid) -> boolean
local floorMaterial: (BasePart, Humanoid) -> Enum.Material

local Sfx = Audio.Sfx
local rng = Random.new()

local function asset(id: string): string
	return if string.find(id, "rbxassetid://", 1, true) then id else "rbxassetid://" .. id
end

local playToken: { [Sound]: number } = setmetatable({}, { __mode = "k" }) :: any

-- v163: when the last sound that wasn't a footstep or a far-off call started (os.clock). Lets the
-- "every effect has a sound" fallback (GameSfxController) and pop-up messages see whether something
-- already made a noise, so nothing plays twice.
SfxController.LastPlay = 0
local ambient = false -- true while footsteps / distant calls play

local function cutOff(sound: Sound, seconds: number)
	local token = (playToken[sound] or 0) + 1
	playToken[sound] = token
	task.delay(seconds, function()
		-- only if this same playback is still going (a Restart starts a new token)
		if playToken[sound] == token and sound.Parent and sound.IsPlaying then
			local v = sound.Volume
			game:GetService("TweenService"):Create(sound, TweenInfo.new(0.12), { Volume = 0 }):Play()
			task.delay(0.13, function()
				if sound.Parent then
					sound:Stop()
					sound.Volume = v
				end
			end)
		end
	end)
end

-- Play a non-positional sound (hit marker, UI click). Only this player hears it.
-- v177: maxSeconds counts here too (it was only used for sounds in the world, so the error sound ran on for 8 seconds)
function SfxController.Play2D(id: string?, volume: number?, pitch: number?, maxSeconds: number?)
	if not id or id == "" then
		return
	end
	if not ambient then
		SfxController.LastPlay = os.clock()
	end
	local sound = Instance.new("Sound")
	sound.SoundId = asset(id)
	sound.Volume = volume or 0.6
	sound.PlaybackSpeed = pitch or 1
	sound.SoundGroup = AudioController.GetSfxGroup()
	sound.Parent = game:GetService("SoundService")
	sound:Play()
	if maxSeconds then
		cutOff(sound, maxSeconds)
	end
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	game:GetService("Debris"):AddItem(sound, if maxSeconds then maxSeconds + 0.4 else 6)
end

-- Play a one-shot 3D sound at a world position or attached to a part.
function SfxController.PlayAt(id: string?, at: Vector3 | BasePart, volume: number?, pitch: number?, maxDistance: number?, maxSeconds: number?)
	if not id or id == "" then
		return
	end
	if not ambient then
		SfxController.LastPlay = os.clock()
	end
	local parent: Instance
	local holder: Attachment? = nil
	if typeof(at) == "Vector3" then
		holder = Instance.new("Attachment")
		holder.WorldPosition = at
		holder.Parent = workspace.Terrain
		parent = holder
	else
		parent = at
	end
	local sound = Instance.new("Sound")
	sound.SoundId = asset(id)
	sound.Volume = volume or 0.8
	sound.PlaybackSpeed = (pitch or 1) * rng:NextNumber(0.95, 1.05)
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = 8
	sound.RollOffMaxDistance = maxDistance or 250
	sound.SoundGroup = AudioController.GetSfxGroup()
	sound.Parent = parent
	sound:Play()
	if maxSeconds then
		cutOff(sound, maxSeconds)
	end
	sound.Ended:Once(function()
		if holder then
			holder:Destroy()
		else
			sound:Destroy()
		end
	end)
	task.delay(10, function()
		if holder and holder.Parent then
			holder:Destroy()
		elseif sound.Parent then
			sound:Destroy()
		end
	end)
end

-- Named game sound from Config.Audio.Fx. `at` = world position / part (3D) or nil (2D, only you).
function SfxController.Fx(name: string, at: (Vector3 | BasePart)?, volumeMul: number?, pitchMul: number?, maxDistance: number?)
	local def = Audio.Fx and Audio.Fx[name]
	if not def or not def.Id or def.Id == "" then
		return
	end
	local volume = (def.Volume or 0.8) * (volumeMul or 1)
	local pitch = (def.Pitch or 1) * (pitchMul or 1)
	if at == nil then
		SfxController.Play2D(def.Id, volume, pitch, def.MaxSeconds)
	else
		SfxController.PlayAt(def.Id, at, volume, pitch, maxDistance, def.MaxSeconds)
	end
end

-- Gunshots ----------------------------------------------------------------------------------------

-- Restart sounds: one Sound per (shooter, weapon) that is rewound on every use.
local restartSounds: { [string]: { Sound: Sound, Holder: Attachment } } = {}

-- Weapon use sound (shots, swings, launches). `source` identifies who fired (for Restart).
function SfxController.Gunshot(weaponId: string?, position: Vector3, source: Instance?)
	local w = weaponId and Sfx.Weapons[weaponId]
	if not w then
		return -- not configured: silent
	end
	local id = if w.Id ~= "" then w.Id else Sfx.Gunshot
	if w.Layer and w.Layer.Id ~= "" then
		-- v143: a second sound on top (honey buzz on the hive, metal clang on the anchor ...)
		SfxController.PlayAt(w.Layer.Id, position, w.Layer.Volume, w.Layer.Pitch, 300, w.Layer.MaxSeconds)
	end
	if not w.Restart then
		SfxController.PlayAt(id, position, w.Volume, w.Pitch, 400, w.MaxSeconds)
		return
	end
	local key = (if source then source:GetFullName() else "?") .. "/" .. weaponId
	local entry = restartSounds[key]
	if not entry or not entry.Holder.Parent then
		local holder = Instance.new("Attachment")
		holder.Parent = workspace.Terrain
		local sound = Instance.new("Sound")
		sound.SoundId = asset(id)
		sound.Volume = w.Volume
		sound.PlaybackSpeed = w.Pitch
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = 8
		sound.RollOffMaxDistance = 400
		sound.SoundGroup = AudioController.GetSfxGroup()
		sound.Parent = holder
		entry = { Sound = sound, Holder = holder }
		restartSounds[key] = entry
		if source then
			source.Destroying:Connect(function()
				holder:Destroy()
				restartSounds[key] = nil
			end)
		end
	end
	entry.Holder.WorldPosition = position
	entry.Sound.Volume = w.Volume
	entry.Sound.TimePosition = 0
	entry.Sound:Play()
	if w.MaxSeconds then
		cutOff(entry.Sound, w.MaxSeconds)
	end
end

-- Dinos -------------------------------------------------------------------------------------------------

local function sizeOf(model: Model): number
	local def = DinosConfig.List[model:GetAttribute("Species") or ""]
	return def and def.Size or 6
end

-- v132: the creature's own voice (Config.Audio.Voices) when it has one
local function voiceOf(model: Model?): any
	if not model or not Audio.Voices or not Audio.VoiceOf then
		return nil
	end
	local species = model:GetAttribute("Species") or ""
	local theme = model:GetAttribute("Theme")
	local name = (theme and Audio.VoiceOf[`{theme}_{species}`]) or Audio.VoiceOf[species]
	return name and Audio.Voices[name]
end

-- Three roar sounds by body size, each nudged in pitch so dinos of one class still differ.
-- With a model, the creature's own voice is used instead (a random take, slightly varied in pitch).
local function roarFor(size: number, model: Model?): (string, number)
	local voice = voiceOf(model)
	if voice then
		return voice.Ids[math.random(1, #voice.Ids)], (voice.Pitch or 1) * (0.94 + math.random() * 0.12)
	end
	if size <= 6 then
		return Sfx.SmallRoar, math.clamp(1.25 - size * 0.04, 0.95, 1.25) -- compy 1.19, raptor 1.13
	elseif size >= 12 then
		return Sfx.BigRoar, math.clamp(1.15 - size * 0.012, 0.8, 1.05) -- 12 → 1.0, Apex ~0.85
	end
	return Sfx.Roar, math.clamp(1.3 - size * 0.03, 0.95, 1.15)
end

local growlCooldown: { [Model]: number } = {}

SfxController.RoarFor = roarFor

local function roar(model: Model, volume: number)
	local root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local size = sizeOf(model)
	local id, pitch = roarFor(size, model)
	SfxController.PlayAt(id, root, volume, pitch, 150 + size * 15)
end

local HOSTILE = { Alert = true, Stalk = true, Attack = true, Charge = true }

local function watchDino(model: Model)
	model:GetAttributeChangedSignal("RoarAt"):Connect(function()
		roar(model, 1)
	end)
	model:GetAttributeChangedSignal("State"):Connect(function()
		local state = model:GetAttribute("State")
		local def = DinosConfig.List[model:GetAttribute("Species") or ""]
		if not (HOSTILE[state] and def and def.Danger ~= "Docile") then
			return
		end
		local t = os.clock()
		if t < (growlCooldown[model] or 0) then
			return
		end
		growlCooldown[model] = t + 12
		roar(model, 0.55) -- shorter, quieter "you've been spotted" growl
	end)
	model.Destroying:Connect(function()
		growlCooldown[model] = nil
	end)
end

-- Footsteps -----------------------------------------------------------------------------------------------

type Walker = { Root: BasePart, Next: number, Last: Vector3? }
local walkers: { [Instance]: Walker } = {}

local function muteDefaultRunning(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root then
		return
	end
	local function mute(s: Instance)
		if s:IsA("Sound") and s.Name == "Running" then
			s.Volume = 0
			s:GetPropertyChangedSignal("Volume"):Connect(function()
				if s.Volume ~= 0 then
					s.Volume = 0
				end
			end)
		end
	end
	for _, s in root:GetChildren() do
		mute(s)
	end
	root.ChildAdded:Connect(mute)
end

local WET_MATERIALS = {
	[Enum.Material.Mud] = true,
	[Enum.Material.Water] = true,
}

-- Mud underfoot, or feet below the local water line (rivers, swamp, lake shallows).
function isWet(root: BasePart, hum: Humanoid): boolean
	if WET_MATERIALS[hum.FloorMaterial] then
		return true
	end
	local p = root.Position
	local ground = WorldShape.Height(p.X, p.Z)
	local water = WorldShape.WaterLevel(p.X, p.Z, ground)
	local feet = p.Y - root.Size.Y / 2 - hum.HipHeight
	return water ~= nil and feet < water + 0.6
end

-- v117: which footstep for the ground under you
local GRASS = {
	[Enum.Material.Grass] = true, [Enum.Material.LeafyGrass] = true, [Enum.Material.Ground] = true,
	[Enum.Material.Sand] = true, [Enum.Material.Snow] = true, [Enum.Material.Fabric] = true,
}
local WOOD = {
	[Enum.Material.Wood] = true, [Enum.Material.WoodPlanks] = true,
}
local STONE = {
	[Enum.Material.Rock] = true, [Enum.Material.Slate] = true, [Enum.Material.Basalt] = true, [Enum.Material.Limestone] = true,
	[Enum.Material.Sandstone] = true, [Enum.Material.Cobblestone] = true, [Enum.Material.Concrete] = true, [Enum.Material.Marble] = true,
	[Enum.Material.Granite] = true, [Enum.Material.Brick] = true, [Enum.Material.Pavement] = true, [Enum.Material.Asphalt] = true,
	[Enum.Material.CrackedLava] = true, [Enum.Material.Glacier] = true, [Enum.Material.Salt] = true, [Enum.Material.Metal] = true,
	[Enum.Material.DiamondPlate] = true, [Enum.Material.CorrodedMetal] = true, [Enum.Material.SmoothPlastic] = true, [Enum.Material.Plastic] = true,
}
local function pickOf(list: any): string?
	if type(list) == "table" and #list > 0 then
		return list[rng:NextInteger(1, #list)]
	end
	return nil
end
-- v121 blocky valley: the ground is Plastic blocks, so read what kind of ground the cell is
-- (grass, sand, snow, rock...) instead of trusting the material.
local GROUND_MAT = {
	Fernwood = Enum.Material.Grass, Riverbend = Enum.Material.Grass, TarPits = Enum.Material.Grass,
	Redstone = Enum.Material.Plastic, Mirelight = Enum.Material.Snow, Cinder = Enum.Material.Basalt,
	Fracture = Enum.Material.Salt, Outpost = Enum.Material.Ground,
}
function floorMaterial(root: BasePart, hum: Humanoid): Enum.Material
	local mat = hum.FloorMaterial
	if mat ~= Enum.Material.Plastic then
		return mat
	end
	local p = root.Position
	local c = WorldShape.CellAt(p.X, p.Z)
	local feet = p.Y - root.Size.Y / 2 - hum.HipHeight
	if math.abs(feet - c.H) > 1.5 then
		return mat -- on a prop or a building, not the ground
	end
	if c.Kind == "wall" then
		return Enum.Material.Rock
	elseif c.Kind == "bank" then
		return Enum.Material.Sand
	end
	return GROUND_MAT[c.Biome] or mat
end

local function surfaceStep(mat: Enum.Material): string?
	if GRASS[mat] then
		return pickOf(Sfx.GrassSteps) or Sfx.Footstep
	elseif WOOD[mat] then
		return pickOf(Sfx.WoodSteps) or Sfx.Footstep
	elseif STONE[mat] then
		return pickOf(Sfx.StoneSteps) or Sfx.Footstep
	end
	return Sfx.Footstep
end

-- v117: GroundFx hooks in here for footprints / splashes / dust on every step
SfxController.OnStep = function(_root: BasePart, _mat: Enum.Material, _wet: boolean, _size: number, _speed: number) end

local function stepCharacters(t: number, camPos: Vector3)
	for _, p in Players:GetPlayers() do
		local character = p.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = character and character:FindFirstChildOfClass("Humanoid")
		if not (root and hum) or hum.Health <= 0 or p:GetAttribute("DinoSpecies") then
			continue
		end
		if (root.Position - camPos).Magnitude > 120 then
			continue
		end
		local v = root.AssemblyLinearVelocity
		local speed = Vector3.new(v.X, 0, v.Z).Magnitude
		local grounded = hum.FloorMaterial ~= Enum.Material.Air and hum:GetState() ~= Enum.HumanoidStateType.Swimming
		local w = walkers[character]
		if not w then
			w = { Root = root, Next = 0 }
			walkers[character] = w
		end
		if grounded and speed > 3 and not hum.Sit then
			if t >= w.Next then
				local own = p == Players.LocalPlayer
				local wet = isWet(root, hum)
				local mat = floorMaterial(root, hum)
				local id = if wet then Sfx.WetStep else surfaceStep(mat)
				ambient = true
				SfxController.PlayAt(id, root, if own then 0.35 else 0.5, rng:NextNumber(0.92, 1.08), 70)
				ambient = false
				SfxController.OnStep(root, mat, wet, 2, speed)
				-- walk ~0.42 s between steps, sprint ~0.3 s
				w.Next = t + math.clamp(7 / speed, 0.26, 0.5)
			end
		else
			w.Next = t + 0.12
		end
	end
end

-- v137: creatures that don't walk like a dinosaur get their own steps (Config.Audio Fx key, pitch)
local CREATURE_STEP: { [string]: { any } } = {
	TinRobot = { "ToyClack", 1.5 }, GummyBear = { "GummySquish", 1.25 }, MagmaGolem = { "BigThud", 0.75 },
	Yeti = { "SnowThump", 1.1 }, WoollyRhino = { "SnowThump", 0.95 },
}
local packSteps: { number } = {} -- when the last pack footsteps played (a few at a time, however big the pack)

-- how far away a creature's steps can be heard
local function stepRange(size: number): number
	return if size < 6 then 55 elseif size < 10 then 90 else 150 + size * 6
end

-- One footstep for a creature. v137: every creature has steps now (only the big ones did, so a chasing
-- raptor or gummy bear was dead silent); they get louder the faster it runs, and pack / herd members are
-- much quieter, with only a few of them heard at once.
local function dinoStep(model: Model, root: BasePart, size: number, speed: number, t: number)
	local vol = math.clamp(speed / 14, 0.8, 1.3)
	if model:GetAttribute("Pack") then
		for i = #packSteps, 1, -1 do
			if t - packSteps[i] > 0.35 then
				table.remove(packSteps, i)
			end
		end
		if #packSteps >= 2 then
			return
		end
		table.insert(packSteps, t)
		vol *= 0.22
	end
	local range = stepRange(size)
	local own = CREATURE_STEP[model:GetAttribute("Species") or ""]
	if own then
		SfxController.Fx(own[1], root, math.clamp(size / 12, 0.35, 0.9) * vol, own[2] * rng:NextNumber(0.93, 1.07), range)
	elseif size >= 14 then
		-- real heavy dinosaur footfall for the big ones
		SfxController.Fx("DinoBigStep", root, math.clamp(size / 24, 0.6, 1.4) * vol, math.clamp(1.25 - size * 0.015, 0.6, 1.05), range)
	elseif size >= 6 then
		SfxController.PlayAt(Sfx.Footstep, root, math.clamp(size / 14, 0.45, 1.5) * vol, math.clamp(0.75 - size * 0.012, 0.35, 0.7) * rng:NextNumber(0.94, 1.06), range)
	else
		-- little ones: a soft, quick patter
		SfxController.PlayAt(Sfx.Footstep, root, 0.3 * vol, rng:NextNumber(1.25, 1.45), range)
	end
end

local function stepDinos(t: number, camPos: Vector3)
	for _, model in CollectionService:GetTagged("Dino") do
		local size = sizeOf(model)
		if model:GetAttribute("Dead") or model:GetAttribute("Form") == "Flyer" then
			continue
		end
		local root = model.PrimaryPart
		if not root or (root.Position - camPos).Magnitude > stepRange(size) then
			continue
		end
		local w = walkers[model]
		if not w then
			w = { Root = root, Next = 0, Last = root.Position }
			walkers[model] = w
			model.Destroying:Connect(function()
				walkers[model] = nil
			end)
		end
		-- dinos are server-moved, so derive speed from position change
		local pos = root.Position
		local speed = if w.Last then (Vector3.new(pos.X - w.Last.X, 0, pos.Z - w.Last.Z)).Magnitude / 0.1 else 0
		w.Last = pos
		-- (not while it's underground / camouflaged: a burrowing croc or prowling smilodon is silent)
		if speed > 3 and t >= w.Next and (model:GetAttribute("VanishUntil") or 0) < workspace:GetServerTimeNow() then
			SfxController.OnStep(root, Enum.Material.Air, false, size, speed) -- (v117 GroundFx works out the ground itself)
			ambient = true
			pcall(dinoStep, model, root, size, speed, t)
			ambient = false
			w.Next = t + math.clamp(0.2 + size * 0.03, 0.28, 1.1) * math.clamp(14 / speed, 0.6, 1.4)
		end
	end
end

local lastCrit = 0

function SfxController.Init()
	local localPlayer = Players.LocalPlayer

	-- reload (only when a reload actually starts) and hit marker
	Net.Get("AmmoUpdate").OnClientEvent:Connect(function(_, _, _, reloadSeconds)
		local root = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
		if type(reloadSeconds) == "number" and reloadSeconds > 0 and root then
			SfxController.PlayAt(Sfx.Reload, root :: BasePart, 0.6, 1, 60)
		end
	end)
	Net.Get("HitConfirm").OnClientEvent:Connect(function(_, _, weak, killed)
		SfxController.Play2D(Sfx.HitMarker, if killed then 0.8 else 0.55, if weak then 1.25 else if killed then 0.85 else 1)
		-- weak point: a bright "ding" + thunk, at most a few per second so shotguns don't stack them
		if weak and os.clock() - lastCrit > 0.12 then
			lastCrit = os.clock()
			SfxController.Fx("Crit", nil, 1, 0.95 + math.random() * 0.1)
			SfxController.Fx("CritPunch")
		end
	end)

	-- UI click on every button in our UI (not the Roblox touch buttons or the hotbar taps)
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	-- v117: a touch of pitch variety so rapid clicking doesn't sound robotic, and a soft tick when the
	-- mouse moves onto a button (throttled)
	local lastHover = 0
	local function hookButton(b: Instance)
		if b:IsA("GuiButton") and b.Name ~= "Tap" and not b:FindFirstAncestor("ContextActionGui") then
			b.Activated:Connect(function()
				SfxController.Play2D(Sfx.UiClick, 0.45, rng:NextNumber(0.95, 1.06))
			end)
			b.MouseEnter:Connect(function()
				local now = os.clock()
				if now - lastHover > 0.08 and UserInputService.MouseEnabled then
					lastHover = now
					ambient = true
					SfxController.Play2D(Sfx.UiClick, 0.12, 1.6)
					ambient = false
				end
			end)
		end
	end
	for _, d in playerGui:GetDescendants() do
		hookButton(d)
	end
	playerGui.DescendantAdded:Connect(hookButton)

	for _, m in CollectionService:GetTagged("Dino") do
		watchDino(m)
	end
	CollectionService:GetInstanceAddedSignal("Dino"):Connect(watchDino)

	local function onCharacter(character: Model)
		task.spawn(muteDefaultRunning, character)
		-- Dino Mode players roar through the same attribute
		character:GetAttributeChangedSignal("RoarAt"):Connect(function()
			roar(character, 1)
		end)
	end
	local function onPlayer(p: Player)
		if p.Character then
			onCharacter(p.Character)
		end
		p.CharacterAdded:Connect(onCharacter)
		p.CharacterRemoving:Connect(function(c)
			walkers[c] = nil
		end)
	end
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	Players.PlayerAdded:Connect(onPlayer)

	-- v117: distant dino calls, each biome with its own voice (out on the surface only; more at night)
	local CALLS = {
		Fernwood = { { "Roar", 0.9 }, { "SmallRoar", 0.8 } },
		Riverbend = { { "SmallRoar", 0.9 }, { "Roar", 1.1 } },
		TarPits = { { "BigRoar", 0.75 }, { "Roar", 0.7 } },
		Redstone = { { "Roar", 0.8 }, { "BigRoar", 0.9 } },
		Mirelight = { { "Roar", 0.65 }, { "SmallRoar", 0.6 } },
		Cinder = { { "BigRoar", 0.65 } },
		Fracture = { { "Roar", 1.25 }, { "SmallRoar", 1.3 } },
	}
	task.spawn(function()
		local State = require(script.Parent.State)
		while true do
			local night = false
			pcall(function()
				local Clock = require(Shared.Modules.DayNightClock)
				local name = Clock.GetPhaseInfo(Clock.GetCycleTime()).Name
				night = name == "Night" or name == "Dusk"
			end)
			task.wait(if night then rng:NextNumber(16, 30) else rng:NextNumber(28, 55))
			local list = CALLS[State.Biome or ""]
			local cam = workspace.CurrentCamera
			local inCave = false
			pcall(function()
				inCave = require(script.Parent.LightingController).InCave == true
			end)
			if list and cam and not inCave and not State.Cinematic then
				local pick = list[rng:NextInteger(1, #list)]
				local a = rng:NextNumber(0, math.pi * 2)
				local at = cam.CFrame.Position + Vector3.new(math.cos(a), 0.15, math.sin(a)) * rng:NextNumber(170, 260)
				ambient = true
				SfxController.PlayAt(Sfx[pick[1]], at, rng:NextNumber(0.5, 0.8), pick[2] * rng:NextNumber(0.92, 1.05), 420, 4)
				ambient = false
			end
		end
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local t = os.clock()
		stepCharacters(t, cam.CFrame.Position)
		acc += dt
		if acc >= 0.1 then
			acc = 0
			stepDinos(t, cam.CFrame.Position)
		end
	end)
end

return SfxController
