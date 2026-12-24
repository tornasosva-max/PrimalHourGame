-- AudioController: mood music (v169: exploring, fights, being a dino), ambience, stingers, and the
-- master "muffle" filter used by the low-health effect.
-- Every sound id lives in Config.Audio; blank ids are skipped silently.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Audio = require(Shared.Config.Audio)
local Clock = require(Shared.Modules.DayNightClock)

local AudioController = {}

local masterGroup: SoundGroup
local muffle: EqualizerSoundEffect
local musicGroup: SoundGroup
local sfxGroup: SoundGroup
local ambienceGroup: SoundGroup
local ambience: { [string]: Sound } = {}

local function makeSound(id: string, parent: Instance, looped: boolean, volume: number, group: SoundGroup?): Sound?
	if id == nil or id == "" then
		return nil
	end
	local sound = Instance.new("Sound")
	sound.SoundId = if string.find(id, "rbxassetid://", 1, true) then id else "rbxassetid://" .. id
	sound.Looped = looped
	sound.Volume = volume
	sound.SoundGroup = group or masterGroup
	sound.Parent = parent
	return sound
end

-- Plays a one-shot UI/stinger sound.
function AudioController.PlayOneShot(id: string, volume: number?)
	local sound = makeSound(id, SoundService, false, volume or 0.7, sfxGroup)
	if sound then
		sound:Play()
		sound.Ended:Once(function()
			sound:Destroy()
		end)
	end
end

-- Music (v169) ---------------------------------------------------------------------------------------------
-- One "mood" plays at a time (Config.Audio.Music lists the tracks of each). Fights cut in at once; the tune
-- that was playing is only paused, and goes on where it stopped when the fight is over.

type Playing = { Mood: string, Track: any, Sound: Sound, Background: boolean, Started: boolean? }
local M = Audio.Music
local music: Playing? = nil
local parked: Playing? = nil -- the exploring tune, waiting under a fight
local ready: { [string]: Playing } = {} -- fight tracks loaded ahead, so they start without a gap
local lastTrack: { [string]: string } = {}

local function isFight(mood: string): boolean
	return mood == "Combat" or mood == "Boss" or mood == "DinoFight" or mood == "FreeDino" or mood == "FreeRival"
end

local function listOf(mood: string): { any }
	local kind, name = string.match(mood, "^(%a+):(.+)$")
	local list = if kind then (M[kind] or {})[name] else M[mood]
	return list or {}
end

-- a track of this mood, not the one that played last
local function load(mood: string): Playing?
	local list = listOf(mood)
	if #list == 0 then
		return nil
	end
	local pick = list[math.random(#list)]
	if #list > 1 and pick[1] == lastTrack[mood] then
		pick = list[table.find(list, pick) :: number % #list + 1]
	end
	-- (the free T-Rex turn always opens with its first track: that one begins with a bang)
	if (mood == "FreeDino" or mood == "FreeRival") and not lastTrack[mood] then
		pick = list[1]
	end
	lastTrack[mood] = pick[1]
	local sound = makeSound(pick[1], SoundService, #list == 1, 0, musicGroup)
	if not sound then
		return nil
	end
	sound.Name = "PH_Track_" .. mood
	return { Mood = mood, Track = pick, Sound = sound, Background = not isFight(mood) }
end

-- Load a mood's next track before it's needed (a second of silence would spoil the moment).
function AudioController.PrepareMusic(mood: string)
	if not ready[mood] and not (music and music.Mood == mood) then
		ready[mood] = load(mood)
	end
end

local function fadeTo(sound: Sound, volume: number, seconds: number, after: (() -> ())?)
	local tween = TweenService:Create(sound, TweenInfo.new(seconds, Enum.EasingStyle.Sine), { Volume = volume })
	if after then
		tween.Completed:Once(function(state)
			if state == Enum.PlaybackState.Completed then -- (not when a newer fade took over)
				after()
			end
		end)
	end
	tween:Play()
end

local playMood
local function begin(p: Playing, fade: number)
	music = p
	local s = p.Sound
	if p.Started then
		if s.IsPaused then
			s:Resume()
		end
	else
		p.Started = true
		s:Play()
		local start = p.Track[3]
		if start then
			task.spawn(function()
				if not s.IsLoaded then
					s.Loaded:Wait()
				end
				s.TimePosition = start
			end)
		end
		-- the tune is over: the next one of the same mood
		s.Ended:Connect(function()
			if music == p then
				playMood(p.Mood, 1.5, true)
			end
		end)
		-- a file that never loads must not leave you in silence
		task.delay(15, function()
			if music == p and not s.IsLoaded and #listOf(p.Mood) > 1 then
				playMood(p.Mood, 1, true)
			end
		end)
	end
	fadeTo(s, p.Track[2], fade)
end

function playMood(mood: string, fade: number, nextTrack: boolean?)
	local old = music
	if old and old.Mood == mood and not nextTrack then
		return
	end
	-- the one that stops
	if old then
		local s = old.Sound
		if old.Background and isFight(mood) then
			if parked and parked ~= old then
				parked.Sound:Destroy()
			end
			parked = old
			fadeTo(s, 0, fade, function()
				if music ~= old then
					s:Pause()
				end
			end)
		else
			fadeTo(s, 0, fade, function()
				s:Destroy()
			end)
		end
	end
	music = nil
	-- the one that starts
	local p: Playing? = nil
	if parked and not isFight(mood) then
		if parked.Mood == mood then
			p = parked
		else
			local s = parked.Sound -- (you came out of the fight somewhere else)
			fadeTo(s, 0, 1, function()
				s:Destroy()
			end)
		end
		parked = nil
	end
	if not p then
		p = ready[mood] or load(mood)
		ready[mood] = nil
	end
	if p then
		begin(p, fade)
	end
end

function AudioController.MusicMood(): string?
	return music and music.Mood
end
local function setAmbience(name: string, on: boolean)
	local sound = ambience[name]
	if not sound then
		return
	end
	TweenService:Create(sound, TweenInfo.new(3), { Volume = on and Audio.Ambience.Volume or 0 }):Play()
end

-- Which mood it is right now: free T-Rex turn > boss > being a dino > fight > cave > night > biome > time of day.
local State = require(script.Parent.State)
local player = game:GetService("Players").LocalPlayer
local bossNear = false
local caveNow: string? = nil -- v118: the cave the camera is in (cave music)
local inLair = false -- ...and inside its living Elder's lair (boss music)
local fightUntil = 0
local fighting = false
local freeTurn = false -- the free T-Rex turn is running (from the white flash to the end)
local turnOver = false -- ...its time is up: the music plays on till you stand there as yourself again
local calmUntil = 0 -- (and what was chasing the T-Rex is no fight of yours)

local Place = require(Shared.Modules.Place)
local function pickMood(): string
	if Place.IsLobby then
		return "Lobby"
	end
	local phase = ReplicatedStorage:GetAttribute(Clock.Attr.Phase) or "Day"
	if freeTurn and turnOver and State.DinoMode then
		return music and music.Mood or "Dino"
	elseif freeTurn and not turnOver then
		return if player:GetAttribute("DinoRival") then "FreeRival" else "FreeDino"
	elseif bossNear or inLair then
		return "Boss"
	elseif State.DinoMode then
		return if fighting then "DinoFight" else "Dino"
	elseif fighting then
		return "Combat"
	elseif caveNow then
		return if M.Caves[caveNow] then "Caves:" .. caveNow else "Cave"
	elseif phase == "Night" then
		return if Clock.IsBloodMoon() then "BloodMoon" else "Night"
	elseif M.Biomes[State.Biome or ""] then
		return "Biomes:" .. State.Biome
	end
	return if M[phase] then phase else "Day"
end

local lastHit = -100
local function refreshMusic()
	local mood = pickMood()
	local old = music and music.Mood or ""
	if mood == old then
		return
	end
	local into = isFight(mood)
	if into and not isFight(old) and os.clock() - lastHit > 25 and mood ~= "FreeDino" then
		lastHit = os.clock()
		local hit = makeSound(M.Hit[1], SoundService, false, M.Hit[2], musicGroup)
		if hit then
			hit:Play()
			game:GetService("Debris"):AddItem(hit, 8)
		end
	end
	playMood(mood, if into then M.FightIn elseif isFight(old) then M.FightOut else M.FadeSeconds)
end

-- Something is fighting you (or you it): the fight music starts now and stays for `seconds`.
function AudioController.Fight(seconds: number?)
	if os.clock() < calmUntil then
		return
	end
	fightUntil = math.max(fightUntil, os.clock() + (seconds or M.FightHold))
	if not fighting then
		fighting = true
		refreshMusic()
	end
end

-- That dino is beaten: calm down soon (unless another one is still on you).
function AudioController.FightWon()
	fightUntil = math.min(fightUntil, os.clock() + M.FightWin)
end

local function watchFights()
	local Net = require(Shared.Modules.Net)
	Net.Get("PlayerHit").OnClientEvent:Connect(function()
		AudioController.Fight()
	end)
	Net.Get("HitConfirm").OnClientEvent:Connect(function(_, _, _, killed)
		AudioController.Fight()
		if killed then
			AudioController.FightWon()
		end
	end)
	Net.Get("ItemFx").OnClientEvent:Connect(function(kind, _, data)
		if kind == "DinoHit" then
			AudioController.Fight()
			if type(data) == "table" and data.Killed then
				AudioController.FightWon()
			end
		end
	end)
	local function free()
		-- (DinoFree lingers a moment after the turn; DinoFreeUntil is the turn itself)
		if player:GetAttribute("DinoFree") and not freeTurn then
			freeTurn, turnOver = true, false
		end
		refreshMusic()
	end
	player:GetAttributeChangedSignal("DinoFree"):Connect(function()
		if not player:GetAttribute("DinoFree") then
			freeTurn = false
		end
		free()
	end)
	player:GetAttributeChangedSignal("DinoFreeUntil"):Connect(function()
		if player:GetAttribute("DinoFreeUntil") == nil then
			turnOver = true
			fightUntil, calmUntil = 0, os.clock() + 9
			fighting = false
		end
	end)
	player:GetAttributeChangedSignal("DinoRival"):Connect(refreshMusic)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local c = player.Character
			local hum = c and c:FindFirstChildOfClass("Humanoid")
			if not hum or hum.Health <= 0 then
				fightUntil = 0
			elseif (player:GetAttribute("Threat") or 0) >= M.Threat then
				AudioController.Fight(4)
			end
			if fighting and os.clock() > fightUntil then
				fighting = false
				refreshMusic()
			end
			-- the next fight's track waits, loaded
			if music and not isFight(music.Mood) and player:GetAttribute("PH_Loaded") then
				AudioController.PrepareMusic(if State.DinoMode then "DinoFight" else "Combat")
			end
		end
	end)
end
local function onPhase(phase: string?, isBloodMoon: boolean, isChange: boolean)
	if not phase then
		return
	end
	refreshMusic()

	local isDark = phase == "Dusk" or phase == "Night"
	setAmbience("Birdsong", not isDark)
	setAmbience("NightInsects", isDark)

	if isChange and not caveNow then -- (no dusk siren / nightfall horn down in the mines)
		if phase == "Dusk" then
			-- (v177: the long siren belongs to the outpost; out in the forest there is nobody to sound it)
			if not require(game:GetService("ReplicatedStorage").Shared.Modules.Place).IsSurvival then
				AudioController.PlayOneShot(Audio.Stingers.DuskSiren, 0.8)
			end
		elseif phase == "Night" then
			AudioController.PlayOneShot(isBloodMoon and Audio.Stingers.BloodMoon or Audio.Stingers.Nightfall, 0.8)
		end
	end
end

-- 0 = clear, 1 = fully muffled (low health).
function AudioController.SetMuffle(amount: number)
	amount = math.clamp(amount, 0, 1)
	muffle.HighGain = -40 * amount
	muffle.MidGain = -14 * amount
	muffle.Enabled = amount > 0.01
end

function AudioController.SetRain(on: boolean)
	setAmbience("Rain", on)
end

-- v123: the howling wind of the Ice Age blizzard
function AudioController.SetWind(on: boolean)
	setAmbience("Wind", on)
end

function AudioController.GetMasterGroup(): SoundGroup
	return masterGroup
end

-- Weapons, dinos, hits, UI clicks: everything that isn't music or ambience.
function AudioController.GetSfxGroup(): SoundGroup
	return sfxGroup or masterGroup
end

-- Settings app: 0..1 per channel.
function AudioController.SetVolumes(music: number, sfx: number, amb: number)
	if musicGroup then
		musicGroup.Volume = math.clamp(music, 0, 1)
	end
	if sfxGroup then
		sfxGroup.Volume = math.clamp(sfx, 0, 1)
	end
	if ambienceGroup then
		ambienceGroup.Volume = math.clamp(amb, 0, 1)
	end
end

function AudioController.Init()
	masterGroup = Instance.new("SoundGroup")
	masterGroup.Name = "PH_Master"
	masterGroup.Volume = 1
	masterGroup.Parent = SoundService

	muffle = Instance.new("EqualizerSoundEffect")
	muffle.Name = "Muffle"
	muffle.LowGain = 0
	muffle.MidGain = 0
	muffle.HighGain = 0
	muffle.Enabled = false
	muffle.Parent = masterGroup

	musicGroup = Instance.new("SoundGroup")
	musicGroup.Name = "PH_Music"
	musicGroup.Parent = masterGroup

	-- player-adjustable channels (Settings app)
	sfxGroup = Instance.new("SoundGroup")
	sfxGroup.Name = "PH_Sfx"
	sfxGroup.Parent = masterGroup
	ambienceGroup = Instance.new("SoundGroup")
	ambienceGroup.Name = "PH_Ambience"
	ambienceGroup.Parent = masterGroup

	-- v115: the surface sounds share a group that fades out underground
	local surfaceGroup = Instance.new("SoundGroup")
	surfaceGroup.Name = "PH_Surface"
	surfaceGroup.Parent = ambienceGroup
	for name, id in { Birdsong = Audio.Ambience.Birdsong, NightInsects = Audio.Ambience.NightInsects, Rain = Audio.Ambience.Rain, Wind = Audio.Ambience.Wind } do
		local sound = makeSound(id, SoundService, true, 0, surfaceGroup)
		if sound then
			sound:Play()
			ambience[name] = sound
		end
	end

	onPhase(ReplicatedStorage:GetAttribute(Clock.Attr.Phase), Clock.IsBloodMoon(), false)
	ReplicatedStorage:GetAttributeChangedSignal(Clock.Attr.Serial):Connect(function()
		onPhase(ReplicatedStorage:GetAttribute(Clock.Attr.Phase), Clock.IsBloodMoon(), true)
	end)
	-- new biome -> new theme (crossfaded)
	State.Changed:Connect(function(key)
		if key == "Biome" or key == "DinoMode" then
			refreshMusic()
		end
	end)
	watchFights()
	-- v115 cave ambience: each cave's bed loop + random drips / creaks; the surface goes quiet
	local Mining = require(Shared.Config.Mining)
	local caveCfg = Audio.Caves
	local beds: { [string]: Sound } = {}
	for name, id in caveCfg.Beds do
		local s = makeSound(id, SoundService, true, 0, ambienceGroup)
		if s then
			beds[name] = s
		end
	end
	local drone = caveCfg.Drone and makeSound(caveCfg.Drone.Id, SoundService, true, 0, ambienceGroup)
	local CollectionService = game:GetService("CollectionService")
	local currentCave: string? = nil
	local nextAccent = 0
	task.spawn(function()
		while true do
			task.wait(0.5)
			local cam = workspace.CurrentCamera
			local cave = cam and Mining.CaveAt(cam.CFrame.Position)
			local id = cave and cave.Id
			local def = id and caveCfg.List[id]
			-- v118: inside a living Elder's lair -> boss music
			local lair = false
			if id and cam then
				local folder = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Mines") and workspace.World.Mines:FindFirstChild(id)
				local center, radius = folder and folder:GetAttribute("LairCenter"), folder and folder:GetAttribute("LairRadius")
				if typeof(center) == "Vector3" and type(radius) == "number" and (cam.CFrame.Position - center).Magnitude < radius + 6 then
					for _, m in CollectionService:GetTagged("Dino") do
						if m:GetAttribute("Guardian") == id and (m:GetAttribute("Health") or 0) > 0 then
							lair = true
							break
						end
					end
				end
			end
			if id ~= caveNow or lair ~= inLair then
				caveNow, inLair = id, lair
				refreshMusic()
			end
			if id ~= currentCave then
				currentCave = id
				TweenService:Create(surfaceGroup, TweenInfo.new(2.5), { Volume = if id then 0 else 1 }):Play()
				if drone then
					if id and not drone.IsPlaying then
						drone:Play()
					end
					TweenService:Create(drone, TweenInfo.new(3), { Volume = if id then caveCfg.Drone.Volume else 0 }):Play()
				end
				for name, s in beds do
					local on = def ~= nil and def.Bed == name
					if on and not s.IsPlaying then
						s:Play()
					end
					TweenService:Create(s, TweenInfo.new(2.5), { Volume = if on then def.Volume else 0 }):Play()
				end
				nextAccent = os.clock() + 3
			end
			local accent = def and caveCfg.Accents[def.Accent]
			-- v118: now and then something more unsettling instead (a far rumble, falling rocks, a growl)
			if accent and caveCfg.Extras and math.random() < (caveCfg.ExtraChance or 0) then
				accent = caveCfg.Accents[caveCfg.Extras[math.random(1, #caveCfg.Extras)]] or accent
			end
			if accent and os.clock() >= nextAccent then
				nextAccent = os.clock() + math.random(caveCfg.AccentGap[1] * 10, caveCfg.AccentGap[2] * 10) / 10
				local s = makeSound(accent.Id, SoundService, false, (accent.Volume or 0.35) + math.random() * 0.2, ambienceGroup)
				if s then
					s.PlaybackSpeed = (accent.Pitch or 1) * (0.85 + math.random() * 0.3)
					s.TimePosition = math.random() * math.max(0, accent.Length - 4)
					s:Play()
					task.delay(3, function()
						TweenService:Create(s, TweenInfo.new(0.8), { Volume = 0 }):Play()
						task.wait(0.9)
						s:Destroy()
					end)
				end
			end
		end
	end)
	-- boss music while you're near the night boss
	task.spawn(function()
		while true do
			task.wait(1)
			local near = false
			local boss = ReplicatedStorage:GetAttribute("NightBossPos")
			local cam = workspace.CurrentCamera
			if typeof(boss) == "Vector3" and ReplicatedStorage:GetAttribute("NightBossAlive") and cam then
				near = (cam.CFrame.Position - boss).Magnitude < (M.BossRadius or 220)
			end
			if near ~= bossNear then
				bossNear = near
				refreshMusic()
			end
		end
	end)
end

return AudioController
