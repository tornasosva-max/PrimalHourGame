-- DayNightService: the server owns the clock.
-- It publishes the cycle epoch + current phase + Blood Moon flag as ReplicatedStorage
-- attributes. Clients render lighting from the same math (Shared.Modules.DayNightClock).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.DayNight)
local Clock = require(Shared.Modules.DayNightClock)
local Signal = require(Shared.Modules.Signal)

local DayNightService = {}
DayNightService.PhaseChanged = Signal.new() -- (newPhase, oldPhase, isBloodMoon)

local epoch = 0
local currentPhase: string? = nil
local bloodMoon = false
local bloodMoonQueued = false -- forced for the next night (debug / Summon Blood Moon product)
local nightsElapsed = 0
local serial = 0 -- bumps on every phase start, so clients notice even Night -> Night (Blood Moon)

local function publish(phaseStarted: boolean)
	-- Serial is written last so clients read the final Phase/BloodMoon when it changes.
	ReplicatedStorage:SetAttribute(Clock.Attr.Epoch, epoch)
	ReplicatedStorage:SetAttribute(Clock.Attr.BloodMoon, bloodMoon)
	ReplicatedStorage:SetAttribute(Clock.Attr.Phase, currentPhase)
	if phaseStarted then
		serial += 1
		ReplicatedStorage:SetAttribute(Clock.Attr.Serial, serial)
	end
end

local function enterPhase(newPhase: string)
	local old = currentPhase
	currentPhase = newPhase

	if newPhase == "Night" then
		nightsElapsed += 1
		bloodMoon = bloodMoonQueued or (math.random() < Config.BloodMoon.Chance)
		bloodMoonQueued = false
	elseif newPhase == "Dawn" then
		bloodMoon = false
	end

	-- Every client shows the phase banner (including the Blood Moon variant) when it
	-- sees the phase serial change, so this is announced server-wide automatically.
	publish(true)
	DayNightService.PhaseChanged:Fire(newPhase, old, bloodMoon)
end

local function tick()
	local info = Clock.GetPhaseInfo(Clock.GetCycleTime(epoch))
	if info.Name ~= currentPhase then
		enterPhase(info.Name)
	end
end

-- Public API ------------------------------------------------------------------

function DayNightService.GetPhase(): string
	return currentPhase or Config.StartPhase
end

function DayNightService.GetPhaseInfo()
	return Clock.GetPhaseInfo(Clock.GetCycleTime(epoch))
end

function DayNightService.IsNight(): boolean
	return currentPhase == "Night"
end

function DayNightService.IsBloodMoon(): boolean
	return bloodMoon
end

-- Multiplier for Credits/XP right now (night x1.75, Blood Moon x2).
function DayNightService.GetRewardMultiplier(): number
	if bloodMoon then
		return Config.BloodMoon.RewardMultiplier
	end
	return Config.RewardMultiplier[DayNightService.GetPhase()] or 1
end

function DayNightService.GetHearingMultiplier(): number
	return Config.HearingMultiplier[DayNightService.GetPhase()] or 1
end

-- Move the clock forward by `seconds` (debug / admin).
function DayNightService.Skip(seconds: number)
	epoch -= seconds
	publish(false)
	tick()
end

-- Jump straight to a phase (progress 0..1 inside it).
function DayNightService.SetPhase(phaseName: string, progress: number?)
	epoch = Clock.EpochFor(phaseName, progress or 0)
	publish(false)
	tick()
end

-- Start a Blood Moon. immediate = jump to nightfall now; otherwise the next night.
function DayNightService.TriggerBloodMoon(immediate: boolean)
	bloodMoonQueued = true
	if immediate then
		epoch = Clock.EpochFor("Night", 0)
		currentPhase = nil -- force a fresh Night start even if it is already night
		tick()
	end
end

function DayNightService.GetNightsElapsed(): number
	return nightsElapsed
end

function DayNightService.Init()
	epoch = Clock.EpochFor(Config.StartPhase, Config.StartProgress)
	tick()

	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator >= 0.25 then
			accumulator = 0
			tick()
		end
	end)
end

return DayNightService
