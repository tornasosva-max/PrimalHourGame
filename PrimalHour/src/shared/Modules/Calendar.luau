-- Calendar (v99): real-world days and weeks (UTC), shared by server and client so both agree.
--   * Day(t)          days since 1970 (changes at 00:00 UTC)
--   * Week(t)         weeks since 1970, starting Monday 00:00 UTC (weekly leaderboards reset)
--   * WeekEndsAt(t)   unix time the current week ends
--   * BossFor(day)    the featured night boss for that day (Boss Calendar). Neighbouring days are
--                     always different bosses.
-- On the client pass workspace:GetServerTimeNow(); on the server os.time() is used by default.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NightBosses = require(ReplicatedStorage.Shared.Config.NightBosses)

local Calendar = {}

local DAY = 86400
local WEEK = DAY * 7
local MONDAY_OFFSET = DAY * 4 -- 1 Jan 1970 was a Thursday

local function now(t: number?): number
	if t then
		return t
	end
	return if RunService:IsServer() then os.time() else workspace:GetServerTimeNow()
end

function Calendar.Now(): number
	return now()
end

function Calendar.Day(t: number?): number
	return math.floor(now(t) / DAY)
end

function Calendar.DayEndsAt(t: number?): number
	return (Calendar.Day(t) + 1) * DAY
end

function Calendar.Week(t: number?): number
	return math.floor((now(t) - MONDAY_OFFSET) / WEEK)
end

function Calendar.WeekEndsAt(t: number?): number
	return (Calendar.Week(t) + 1) * WEEK + MONDAY_OFFSET
end

local ids: { string }? = nil
function Calendar.BossFor(day: number): string
	if not ids then
		local list = {}
		for id, cfg in NightBosses.List do
			if not cfg.Run then -- (v180: those only live in survival runs)
				table.insert(list, id)
			end
		end
		table.sort(list)
		ids = list
	end
	local list = ids :: { string }
	local n = #list
	-- a step that shares no factor with n walks through every boss before repeating, and
	-- never picks the same one two days running
	local step = 2
	local function gcd(a: number, b: number): number
		while b ~= 0 do
			a, b = b, a % b
		end
		return a
	end
	while n > 2 and gcd(step, n) ~= 1 do
		step += 1
	end
	return list[(day * step) % n + 1]
end

function Calendar.BossToday(t: number?): string
	return Calendar.BossFor(Calendar.Day(t))
end

-- "3h 12m", "45m", "2d 4h"
function Calendar.Format(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local d = math.floor(seconds / DAY)
	local h = math.floor(seconds % DAY / 3600)
	local m = math.floor(seconds % 3600 / 60)
	if d > 0 then
		return `{d}d {h}h`
	elseif h > 0 then
		return `{h}h {m}m`
	elseif m > 0 then
		return `{m}m {seconds % 60}s`
	end
	return `{seconds}s`
end

return Calendar
