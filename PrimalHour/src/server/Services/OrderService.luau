-- OrderService (v159): the daily orders (Config.Orders) at the Fishing Hut ("Fish") and the Pickaxe
-- Stand ("Ore"). Not a service of its own (nothing to Init): FishingService and MiningService call it
-- from their remotes ("Orders" = make sure today's orders exist, "Order" index = hand one in).
-- Stored in the profile as Fishing.Orders / Mining.Orders = { Day, Ctx, Done = { ["1".."3"] = true }, Bonus }.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Orders = require(Shared.Config.Orders)
local Fishing = require(Shared.Config.Fishing)
local Mining = require(Shared.Config.Mining)

local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local RewardService = require(Services.RewardService)

local OrderService = {}

local function section(data, board: string)
	if board == "Fish" then
		data.Fishing = data.Fishing or {}
		return data.Fishing, "Fishing"
	end
	data.Mining = data.Mining or {}
	return data.Mining, "Mining"
end

-- what the player can reach today (decides which goods the orders ask for)
local function ctxOf(data, board: string): number
	if board == "Fish" then
		for id in (data.Fishing and data.Fishing.Rods) or {} do
			local rod = Fishing.Rods[id]
			if rod and rod.Heatproof then
				return 1
			end
		end
		return 0
	end
	local best = 1
	for id in (data.Mining and data.Mining.Pickaxes) or {} do
		local p = Mining.Pickaxes[id]
		if p and p.Power then
			best = math.max(best, p.Power)
		end
	end
	return best
end

-- Today's order record (a new day = new orders).
function OrderService.Today(player: Player, data, board: string)
	local sec, key = section(data, board)
	local day = Orders.Day()
	local rec = sec.Orders
	if type(rec) ~= "table" or rec.Day ~= day then
		rec = { Day = day, Ctx = ctxOf(data, board), Done = {}, Bonus = false }
		sec.Orders = rec
		DataService.Replicate(player, key)
	end
	return rec
end

local function have(data, o: Orders.Order): number
	if o.Kind == "Fish" then
		return ((data.Fishing and data.Fishing.Fish) or {})[o.Id] or 0
	end
	local pouch = (data.Mining and data.Mining.Pouch) or {}
	return (pouch[o.Item] or 0) + ((data.Materials or {})[o.Item] or 0)
end

local function take(data, o: Orders.Order)
	if o.Kind == "Fish" then
		local bag = data.Fishing.Fish
		bag[o.Id] = (bag[o.Id] or 0) - o.Need
		if bag[o.Id] <= 0 then
			bag[o.Id] = nil
		end
		return
	end
	-- the ore pouch first, then the stash
	local left = o.Need
	local pouch = data.Mining and data.Mining.Pouch
	if pouch and (pouch[o.Item] or 0) > 0 then
		local n = math.min(pouch[o.Item], left)
		pouch[o.Item] -= n
		if pouch[o.Item] <= 0 then
			pouch[o.Item] = nil
		end
		left -= n
	end
	if left > 0 then
		data.Materials[o.Item] = (data.Materials[o.Item] or 0) - left
	end
end

-- Hand in order `index` (1..3). Returns { Ok, Message, Bonus? }.
function OrderService.Turn(player: Player, data, board: string, index: any)
	local rec = OrderService.Today(player, data, board)
	local i = tonumber(index)
	if not i or i < 1 or i > 3 or i ~= math.floor(i) then
		return { Ok = false, Message = "Unknown order." }
	end
	if rec.Done[tostring(i)] then
		return { Ok = false, Message = "You already did that order today." }
	end
	local o = Orders.For(board, player.UserId, rec.Day, rec.Ctx)[i]
	local n = have(data, o)
	if n < o.Need then
		return { Ok = false, Message = `You need {o.Need - n} more {Orders.ItemName(o)}!` }
	end
	take(data, o)
	rec.Done[tostring(i)] = true
	local _, key = section(data, board)
	DataService.Replicate(player, key)
	if o.Kind == "Ore" then
		DataService.Replicate(player, "Materials")
	end
	RewardService.Grant(player, { Credits = o.Credits, Amber = o.Amber }, "Order", { TimeOfDay = false, Exact = true, Text = `{Orders.Names[o.Tier]} ORDER DONE!` })
	local all = rec.Done["1"] and rec.Done["2"] and rec.Done["3"]
	if all and not rec.Bonus then
		rec.Bonus = true
		DataService.Replicate(player, key)
		task.delay(1.2, function()
			if player.Parent then
				RewardService.Grant(player, table.clone(Orders.Bonus), "Order", { TimeOfDay = false, Exact = true, Text = "ALL ORDERS DONE! Bonus!" })
			end
		end)
	end
	return { Ok = true, Message = "", Done = i, AllDone = all }
end

return OrderService
