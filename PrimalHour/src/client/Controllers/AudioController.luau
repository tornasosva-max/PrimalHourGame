-- AudioController: phase music (crossfaded), ambience, stingers, and the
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
local currentMusic: Sound? = nil
local currentMusicId = ""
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

local function crossfadeMusic(id: string, volume: number?)
	if id == currentMusicId then
		return
	end
	currentMusicId = id
	local fade = TweenInfo.new(Audio.Music.FadeSeconds, Enum.EasingStyle.Sine)
	local old = currentMusic
	if old then
		local tween = TweenService:Create(old, fade, { Volume = 0 })
		tween.Completed:Once(function()
			old:Destroy()
		end)
		tween:Play()
	end
	currentMusic = makeSound(id, SoundService, true, 0, musicGroup)
	if currentMusic then
		currentMusic:Play()
		TweenService:Create(currentMusic, fade, { Volume = volume or Audio.Music.Volume }):Play()
	end
end

local function setAmbience(name: string, on: boolean)
	local sound = ambience[name]
	if not sound then
		return
	end
	TweenService:Create(sound, TweenInfo.new(3), { Volume = on and Audio.Ambience.Volume or 0 }):Play()
end

-- Which track should play right now: boss fight > night/blood moon > biome theme > phase.
local State = require(script.Parent.State)
local bossNear = false
local caveNow: string? = nil -- v118: the cave the camera is in (cave music)
local inLair = false -- ...and inside its living Elder's lair (boss music)
local function pickTrack(phase: string?, isBloodMoon: boolean): (string, number?)
	if (bossNear or inLair) and Audio.Music.Boss and Audio.Music.Boss ~= "" then
		return Audio.Music.Boss
	end
	if caveNow then
		local id = (Audio.Music.Caves or {})[caveNow] or Audio.Music.Cave
		if id and id ~= "" then
			return id, Audio.Music.CaveVolume
		end
	end
	if phase == "Night" then
		return Audio.Music[if isBloodMoon then "BloodMoon" else "Night"] or ""
	end
	local biomeTrack = Audio.Music.Biomes and Audio.Music.Biomes[State.Biome or ""]
	if biomeTrack and biomeTrack ~= "" then
		return biomeTrack
	end
	return Audio.Music[phase or "Day"] or ""
end

local function refreshMusic()
	crossfadeMusic(pickTrack(ReplicatedStorage:GetAttribute(Clock.Attr.Phase), Clock.IsBloodMoon()))
end

local function onPhase(phase: string?, isBloodMoon: boolean, isChange: boolean)
	if not phase then
		return
	end
	crossfadeMusic(pickTrack(phase, isBloodMoon))

	local isDark = phase == "Dusk" or phase == "Night"
	setAmbience("Birdsong", not isDark)
	setAmbience("NightInsects", isDark)

	if isChange and not caveNow then -- (no dusk siren / nightfall horn down in the mines)
		if phase == "Dusk" then
			AudioController.PlayOneShot(Audio.Stingers.DuskSiren, 0.8)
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
		if key == "Biome" then
			refreshMusic()
		end
	end)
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
				near = (cam.CFrame.Position - boss).Magnitude < (Audio.Music.BossRadius or 220)
			end
			if near ~= bossNear then
				bossNear = near
				refreshMusic()
			end
		end
	end)
end

return AudioController
