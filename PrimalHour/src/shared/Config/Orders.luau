-- Orders (v159): the DAILY ORDERS at the Fishing Hut and the Pickaxe Stand.
--
-- Every day each board has three orders for you: EASY, MEDIUM and HARD ("bring 4 Mud Skippers",
-- "bring 3 Sapphires"). Hand the goods in at the board and you get more Credits than selling them
-- would, plus AMBER (what weapon upgrades cost). Do all three and there's a bonus on top.
-- The orders are the same on the server and the client: they come from your UserId, the day and what
-- you could reach when the day's orders were first looked at (Ctx: 1 = you own a heatproof rod; for
-- ore, your best pickaxe's Power). FishingService / MiningService store { Day, Ctx, Done, Bonus }.

local Fishing = require(script.Parent.Fishing)
local Mining = require(script.Parent.Mining)

local Orders = {}

Orders.Amber = { 6, 14, 30 } -- easy / medium / hard
Orders.Pay = 1.6 -- Credits = what the goods sell for x this
Orders.Bonus = { Credits = 400, Amber = 20 } -- all three done today
Orders.Names = { "EASY", "MEDIUM", "HARD" }

export type Order = { Kind: string, Id: string, Item: string, Need: number, Credits: number, Amber: number, Tier: number }

function Orders.Day(): number
	return math.floor(os.time() / 86400)
end

-- seconds until the next day's orders
function Orders.ResetIn(): number
	return 86400 - os.time() % 86400
end

local function round5(n: number): number
	return math.max(5, math.floor(n / 5 + 0.5) * 5)
end

-- The three orders of a board ("Fish" | "Ore") for a player on a day.
function Orders.For(board: string, userId: number, day: number, ctx: number): { Order }
	local rng = Random.new((math.abs(userId) % 1000003) * 7919 + day * 104729 + (if board == "Fish" then 11 else 23))
	local list: { Order } = {}
	if board == "Fish" then
		local pools = { "Common", "Uncommon", "Rare" }
		local counts = { { 3, 5 }, { 2, 3 }, { 1, 2 } }
		for t = 1, 3 do
			local opts = {}
			for _, id in Fishing.FishOrder do
				local f = Fishing.Fish[id]
				if f.Rarity == pools[t] and (f.Zone == "Water" or ctx >= 1) then
					table.insert(opts, id)
				end
			end
			local id = opts[rng:NextInteger(1, #opts)]
			local need = rng:NextInteger(counts[t][1], counts[t][2])
			table.insert(list, {
				Kind = "Fish", Id = id, Item = id, Need = need, Tier = t,
				Credits = round5(Fishing.Fish[id].Price * need * Orders.Pay), Amber = Orders.Amber[t],
			})
		end
	else
		-- ores your pickaxe can mine, commonest first
		local reach = {}
		for _, oid in Mining.OreOrder do
			if Mining.Ores[oid].Power <= math.max(1, ctx) then
				table.insert(reach, oid)
			end
		end
		local picks = { reach[1], reach[1], reach[#reach] }
		if #reach >= 3 then
			picks[2] = reach[rng:NextInteger(2, #reach - 1)]
		elseif #reach == 2 then
			picks[2] = reach[2]
		end
		-- (bigger orders of the cheap ores, small ones of the rare ones)
		local counts = { { 6, 10 }, { 3, 6 }, { 2, 4 } }
		for t = 1, 3 do
			local oid = picks[t]
			local ore = Mining.Ores[oid]
			local lo, hi = counts[t][1], counts[t][2]
			if ore.Rarity == "Legendary" or ore.Rarity == "Mythic" then
				lo, hi = 1, 2
			elseif ore.Rarity == "Epic" then
				lo, hi = math.min(lo, 2), math.min(hi, 3)
			end
			local need = rng:NextInteger(lo, hi)
			-- (a new player can only reach one or two ores: then a harder order asks for more of the same)
			local prev = list[t - 1]
			if prev and prev.Id == oid and need <= prev.Need then
				need = prev.Need + rng:NextInteger(2, 4)
			end
			table.insert(list, {
				Kind = "Ore", Id = oid, Item = ore.Drop[1], Need = need, Tier = t,
				Credits = round5(ore.Price * need * Orders.Pay), Amber = Orders.Amber[t],
			})
		end
	end
	return list
end

-- Display name of what an order wants
function Orders.ItemName(o: Order): string
	if o.Kind == "Fish" then
		return Fishing.Fish[o.Id].Name
	end
	return Mining.Ores[o.Id].Name
end

return Orders
