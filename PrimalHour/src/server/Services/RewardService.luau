-- RewardService: every Credits/Amber/Fossil payout goes through here so multipliers
-- (night, Blood Moon, VIP, Double Hunt, server boosts, squad bonus) apply in one place
-- and the client gets a pickup chip.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Net = require(ReplicatedStorage.Shared.Modules.Net)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)

local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local DayNightService = require(Services.DayNightService)

local RewardService = {}
RewardService.Granted = Signal.new() -- (player, grantedTable, reason)

-- Extra multiplier providers registered by later systems: fn(player, kind, reason) -> number
local modifiers: { (Player, string, string) -> number } = {}

function RewardService.AddModifier(fn: (Player, string, string) -> number)
	table.insert(modifiers, fn)
end

export type GrantOptions = {
	TimeOfDay: boolean?, -- apply night / Blood Moon multiplier (default true for Credits)
	Silent: boolean?, -- no pickup chip
	Text: string?, -- chip label
	Exact: boolean?, -- skip every multiplier (purchases, codes, refunds)
}

-- rewards = { Credits = n, Amber = n, FossilShards = n }. Returns what was actually granted.
function RewardService.Grant(player: Player, rewards: { [string]: number }, reason: string, options: GrantOptions?)
	options = options or {}
	local granted = {}
	for kind, base in rewards do
		if type(base) ~= "number" or base <= 0 then
			continue
		end
		local mult = 1
		local useTime = options.TimeOfDay
		if useTime == nil then
			useTime = kind == "Credits"
		end
		if useTime then
			mult *= DayNightService.GetRewardMultiplier()
		end
		if not options.Exact then
			for _, fn in modifiers do
				mult *= fn(player, kind, reason)
			end
		end
		local amount = math.max(1, math.floor(base * mult + 0.5))
		if DataService.AddCurrency(player, kind, amount, reason) then
			granted[kind] = amount
		end
	end
	if next(granted) and not options.Silent then
		Net.Get("Notify"):FireClient(player, {
			Kind = "Reward",
			Text = options.Text or reason,
			Credits = granted.Credits,
			Amber = granted.Amber,
			FossilShards = granted.FossilShards,
		})
	end
	RewardService.Granted:Fire(player, granted, reason)
	return granted
end

-- Plain toast message.
function RewardService.Toast(player: Player, text: string, kind: string?)
	Net.Get("Notify"):FireClient(player, { Kind = kind or "Info", Text = text })
end

function RewardService.Init() end

return RewardService
