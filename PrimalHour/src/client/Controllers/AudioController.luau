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

local function crossfadeMusic(id: string)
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
		TweenService:Create(currentMusic, fade, { Volume = Audio.Music.Volume }):Play()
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
local function pickTrack(phase: string?, isBloodMoon: boolean): string
	if bossNear and Audio.Music.Boss and Audio.Music.Boss ~= "" then
		return Audio.Music.Boss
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

	if isChange then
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

	for name, id in { Birdsong = Audio.Ambience.Birdsong, NightInsects = Audio.Ambience.NightInsects, Rain = Audio.Ambience.Rain } do
		local sound = makeSound(id, SoundService, true, 0, ambienceGroup)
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
