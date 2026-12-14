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

-- Keyframes converted to absolute cycle seconds, sorted.
local keyframes = {}
for _, k in Config.Keyframes do
	local phase = byName[k[1]]
	assert(phase, `[DayNightClock] Keyframe references unknown phase {k[1]}`)
	table.insert(keyframes, { Time = phase.Start + phase.Duration * k[2], Preset = k[3] })
end
table.sort(keyframes, function(a, b)
	return a.Time < b.Time
end)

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

-- v145: the sun and moon no longer change speed with a jolt at each phase change. Each phase used
-- to map ClockTime linearly at its own rate (Dawn 2 h in 3 min, Day 10.5 h in 10 min...), so the
-- sun's speed jumped at every boundary. Now ClockTime follows a smooth (C1) Hermite curve through
-- the same phase start/end times; the speed at a boundary is the average of the two phases' rates,
-- so every phase still starts and ends at exactly the same ClockTime as before.
local rates = {} -- clock hours per second at the START of each phase
do
	local n = #layout
	local function rateOf(p): number
		return (p.ClockEnd - p.ClockStart) / p.Duration
	end
	for i, p in layout do
		local prev = layout[(i - 2) % n + 1]
		rates[i] = (rateOf(prev) + rateOf(p)) / 2
	end
end

-- Lighting.ClockTime for a cycle time (smooth inside and across phases).
function Clock.GetClockTime(cycleTime: number): number
	local info = Clock.GetPhaseInfo(cycleTime)
	local i = info.Index
	local phase = layout[i]
	local t = info.Progress
	local d = phase.Duration
	local m0 = rates[i] * d
	local m1 = rates[i % #layout + 1] * d
	local t2, t3 = t * t, t * t * t
	local h00 = 2 * t3 - 3 * t2 + 1
	local h10 = t3 - 2 * t2 + t
	local h01 = -2 * t3 + 3 * t2
	local h11 = t3 - t2
	local clock = h00 * phase.ClockStart + h10 * m0 + h01 * phase.ClockEnd + h11 * m1
	return clock % 24
end

-- The two lighting presets to blend and the blend alpha (smoothstepped).
function Clock.GetPresetBlend(cycleTime: number): (string, string, number)
	local count = #keyframes
	for i = 1, count do
		local a = keyframes[i]
		local b = keyframes[i % count + 1]
		local aTime = a.Time
		local bTime = if i == count then b.Time + totalSeconds else b.Time
		local t = cycleTime
		if i == count and t < aTime then
			t += totalSeconds -- wrapped past midnight of the cycle
		end
		if t >= aTime and t < bTime then
			local alpha = (t - aTime) / math.max(bTime - aTime, 1e-3)
			alpha = alpha * alpha * (3 - 2 * alpha)
			return a.Preset, b.Preset, alpha
		end
	end
	-- cycleTime before the first keyframe: blend from the last one, wrapping.
	local last, first = keyframes[count], keyframes[1]
	local span = first.Time + totalSeconds - last.Time
	local alpha = (cycleTime + totalSeconds - last.Time) / span
	alpha = alpha * alpha * (3 - 2 * alpha)
	return last.Preset, first.Preset, alpha
end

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
