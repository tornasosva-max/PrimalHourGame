-- DayNightClock: pure math shared by server and client.
-- The server publishes one number (the cycle epoch, in server time) as a
-- ReplicatedStorage attribute. Everyone computes the time of day from
-- workspace:GetServerTimeNow(), so clients stay in sync with zero network traffic.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.Parent.Parent.Config.DayNight)

local Clock = {}

-- Attribute names on ReplicatedStorage (written only by the server).
Clock.Attr = {
	Epoch = "DN_Epoch", -- server time when the current cycle's Dawn began
	Phase = "DN_Phase", -- current phase name
	BloodMoon = "DN_BloodMoon", -- true while a Blood Moon night is active
	Serial = "DN_PhaseSerial", -- increments every time a phase starts (listen to this for banners)
}

-- Build the phase layout once ------------------------------------------------
local totalSeconds = Config.DayLengthMinutes * 60
local weightSum = 0
for _, phase in Config.Phases do
	weightSum += phase.Minutes
end

local layout = {} -- { Name, Start, Duration, ClockStart, ClockEnd, Index }
local byName = {}
do
	local cursor = 0
	for index, phase in Config.Phases do
		local duration = phase.Minutes / weightSum * totalSeconds
		local entry = {
			Name = phase.Name,
			Index = index,
			Start = cursor,
			Duration = duration,
			ClockStart = phase.ClockStart,
			ClockEnd = phase.ClockEnd,
		}
		table.insert(layout, entry)
		byName[phase.Name] = entry
		cursor += duration
	end
end

-- v146 sky moves: each phase holds the sun/moon at Config.SkyHold[phase] and, at the start of the
-- phase, moves there from the previous phase's spot (always forwards through the day).
local SkyMove = Config.SkyMove
local moves = {} -- [phase index] = { From, To, Seconds, LightSeconds }
do
	local n = #layout
	for i, p in layout do
		local prev = layout[(i - 2) % n + 1]
		local from = Config.SkyHold[prev.Name] or prev.ClockEnd
		local to = Config.SkyHold[p.Name] or p.ClockEnd
		while to <= from do
			to += 24
		end
		local seconds = math.clamp(SkyMove.Base + (to - from) * SkyMove.PerHour, SkyMove.Min, SkyMove.Max)
		seconds = math.min(seconds, p.Duration * 0.4)
		moves[i] = { From = from, To = to, Seconds = seconds, LightSeconds = math.min(seconds * SkyMove.LightStretch, p.Duration * 0.6) }
	end
end

Clock.TotalSeconds = totalSeconds
Clock.Layout = layout

function Clock.Now(): number
	return workspace:GetServerTimeNow()
end

function Clock.GetEpoch(): number
	return ReplicatedStorage:GetAttribute(Clock.Attr.Epoch) or 0
end

function Clock.IsBloodMoon(): boolean
	return ReplicatedStorage:GetAttribute(Clock.Attr.BloodMoon) == true
end

-- Seconds since the start of the current cycle's Dawn (0 .. TotalSeconds).
function Clock.GetCycleTime(epoch: number?, now: number?): number
	local t = (now or Clock.Now()) - (epoch or Clock.GetEpoch())
	return t % totalSeconds
end

export type PhaseInfo = {
	Name: string,
	Index: number,
	Progress: number, -- 0..1 through this phase
	Remaining: number, -- seconds until the next phase
	NextName: string,
}

function Clock.GetPhaseInfo(cycleTime: number): PhaseInfo
	for i, phase in layout do
		if cycleTime < phase.Start + phase.Duration or i == #layout then
			local into = math.clamp(cycleTime - phase.Start, 0, phase.Duration)
			local nextPhase = layout[i % #layout + 1]
			return {
				Name = phase.Name,
				Index = i,
				Progress = into / phase.Duration,
				Remaining = phase.Duration - into,
				NextName = nextPhase.Name,
			}
		end
	end
	error("unreachable")
end

-- v146: the sun and moon hold still through a phase, then sweep to the next spot (see
-- Config.SkyHold / SkyMove). The sweep glides in and out (sine ease, top speed ~1.9x the average,
-- so you can follow it), drifts a touch past the spot and settles back, like a cartoon move.
local MAIN = 0.84 -- share of the sweep spent getting there; the rest is the settle
local function easeMove(x: number, span: number): number
	x = math.clamp(x, 0, 1)
	local over = math.min(0.035, 0.3 / math.max(span, 0.01)) -- overshoot, as a share of the span
	if x < MAIN then
		return (1 + over) * (1 - math.cos(math.pi * x / MAIN)) / 2
	end
	return 1 + over * (1 + math.cos(math.pi * (x - MAIN) / (1 - MAIN))) / 2
end

export type SkyState = {
	Clock: number, -- Lighting.ClockTime (0..24)
	Moving: boolean, -- the sky is sweeping to a new spot right now
	Move: number, -- 0..1 through the sweep (1 when holding)
	Speed: number, -- clock hours per second right now (for trails)
}

-- Where the sky is at a cycle time: held, or part-way through a phase-change sweep.
function Clock.GetSky(cycleTime: number): SkyState
	local info = Clock.GetPhaseInfo(cycleTime)
	local mv = moves[info.Index]
	local into = info.Progress * layout[info.Index].Duration
	if into >= mv.Seconds then
		return { Clock = mv.To % 24, Moving = false, Move = 1, Speed = 0 }
	end
	local x = into / mv.Seconds
	local span = mv.To - mv.From
	local a, b = math.max(x - 0.02, 0), math.min(x + 0.02, 1)
	local speed = (easeMove(b, span) - easeMove(a, span)) / (b - a) * span / mv.Seconds
	return { Clock = (mv.From + span * easeMove(x, span)) % 24, Moving = true, Move = x, Speed = speed }
end

-- Lighting.ClockTime for a cycle time.
function Clock.GetClockTime(cycleTime: number): number
	return Clock.GetSky(cycleTime).Clock
end

-- The two lighting presets to blend and the blend alpha (smoothstepped). v146: each phase has its own
-- preset; the blend from the previous phase's runs over the sky sweep at the start of the phase.
function Clock.GetPresetBlend(cycleTime: number): (string, string, number)
	local info = Clock.GetPhaseInfo(cycleTime)
	local i = info.Index
	local prev = layout[(i - 2) % #layout + 1]
	local into = info.Progress * layout[i].Duration
	local alpha = math.clamp(into / moves[i].LightSeconds, 0, 1)
	alpha = alpha * alpha * (3 - 2 * alpha)
	return prev.Name, info.Name, alpha
end

Clock.Moves = moves

-- Epoch that puts the clock at (phaseName, progress) at server time `now`.
function Clock.EpochFor(phaseName: string, progress: number, now: number?): number
	local phase = byName[phaseName]
	assert(phase, `[DayNightClock] Unknown phase {phaseName}`)
	local cycleTime = phase.Start + phase.Duration * math.clamp(progress, 0, 0.999)
	return (now or Clock.Now()) - cycleTime
end

function Clock.FormatTime(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

return Clock
