-- TravelService (v170): moves players between the places of the game (Config.Places).
--   TravelService.Go(players, "World")                      any public server of that place
--   TravelService.Go(players, "Survival", { RunId, Data })  a private server just for this team; the same
--                                                           RunId always leads to the same server (rejoin)
-- Tries a few times, and tells the caller when it really failed so nobody is left on a black screen.
-- Saves: ProfileStore ends the session when a player leaves (DataService), and the next server waits for
-- that before it loads the save, so nothing is lost or doubled on the way.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Places = require(ReplicatedStorage.Shared.Config.Places)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)

local TravelService = {}
TravelService.Failed = Signal.new() -- (player) the trip did not happen; let them move again

local TRIES = 4
local travelling: { [Player]: { Place: string, Options: TeleportOptions, Tries: number } } = {}

local function alive(list: { Player }): { Player }
	local out = {}
	for _, p in list do
		if p.Parent == Players then
			table.insert(out, p)
		end
	end
	return out
end

local function giveUp(list: { Player })
	for _, p in list do
		travelling[p] = nil
		if p.Parent == Players then
			TravelService.Failed:Fire(p)
		end
	end
end

-- Is there somewhere to go? (false before the place exists, and in a local file: Studio can only test trips
-- between places of the same experience)
function TravelService.CanGo(place: string): boolean
	return (Places[place] or 0) ~= 0 and (game.GameId ~= 0 or not RunService:IsStudio())
end

function TravelService.IsTravelling(player: Player): boolean
	return travelling[player] ~= nil
end

-- Yields until the teleport was accepted by Roblox. Returns false when it could not be started.
function TravelService.Go(players: { Player }, place: string, o: { RunId: string?, Data: any? }?): boolean
	local opts = o or {}
	local list = alive(players)
	if #list == 0 then
		return false
	end
	if not TravelService.CanGo(place) then
		giveUp(list)
		return false
	end
	local options = Instance.new("TeleportOptions")
	if opts.RunId then
		options.ReservedServerId = opts.RunId
	end
	if opts.Data or opts.RunId then
		local data = table.clone(opts.Data or {})
		data.Run = opts.RunId -- (the run's server remembers it: Survival/Keep)
		options:SetTeleportData(data)
	end
	for _, p in list do
		travelling[p] = { Place = place, Options = options, Tries = 1 }
	end
	for i = 1, TRIES do
		local ok, err = pcall(function()
			TeleportService:TeleportAsync(Places[place], alive(list), options)
		end)
		if ok then
			return true
		end
		warn("[TravelService] teleport to", place, "failed:", err)
		task.wait(i)
		list = alive(list)
		if #list == 0 then
			return false
		end
	end
	giveUp(list)
	return false
end

function TravelService.Init()
	-- one player of the group could not be moved: try them again on their own (same server)
	TeleportService.TeleportInitFailed:Connect(function(player, result, message)
		local t = travelling[player]
		if not t then
			return
		end
		warn("[TravelService]", player.Name, result, message)
		t.Tries += 1
		if t.Tries > TRIES or result == Enum.TeleportResult.Unauthorized or result == Enum.TeleportResult.GameNotFound then
			giveUp({ player })
			return
		end
		task.wait(if result == Enum.TeleportResult.Flooded then 12 else 1.5)
		if player.Parent == Players and travelling[player] == t then
			pcall(function()
				TeleportService:TeleportAsync(Places[t.Place], { player }, t.Options)
			end)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		travelling[player] = nil
	end)
end

return TravelService
