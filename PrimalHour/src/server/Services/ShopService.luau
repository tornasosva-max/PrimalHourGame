-- ShopService: Armory (weapons + Amber upgrades), Gear (gadgets, consumables, loadout).
-- Everything is validated here: cost, blueprints, ownership, stack limits, and that the
-- player is at the outpost. Returns { Ok, Message, Missing = { Credits = n } } so the client
-- can offer the smallest Credit pack that covers the gap (smart top-up, Phase 10).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Weapons = require(Shared.Config.Weapons)
local Gadgets = require(Shared.Config.Gadgets)
local Consumables = require(Shared.Config.Consumables)
local Net = require(Shared.Modules.Net)
local Signal = require(Shared.Modules.Signal)

local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local WeaponService = require(Services.WeaponService)
local ItemService = require(Services.ItemService)

local ShopService = {}
ShopService.Purchased = Signal.new() -- (player, kind, id, costs)

-- Hooks for passes (Blueprint Archive skips blueprint requirements): fn(player) -> boolean
ShopService.SkipsBlueprints = {} :: { (Player) -> boolean }

-- Shops only work at the outpost (the terminals live there).
ShopService.RequireOutpost = true

local function result(ok: boolean, message: string, missing: { [string]: number }?)
	return { Ok = ok, Message = message, Missing = missing }
end

local function missingFor(data, costs: { [string]: number }): { [string]: number }?
	local missing = nil
	for kind, amount in costs do
		local have = data.Currencies[kind] or 0
		if amount > have then
			missing = missing or {}
			missing[kind] = amount - have
		end
	end
	return missing
end

local function atOutpost(player: Player): boolean
	return not ShopService.RequireOutpost or player:GetAttribute("InSafeZone") == true
end

local function hasBlueprint(player: Player, data, weaponId: string): boolean
	if data.Blueprints[weaponId] then
		return true
	end
	for _, fn in ShopService.SkipsBlueprints do
		if fn(player) then
			return true
		end
	end
	return false
end

-- v138: gear opens with your Explorer Level (Config.Levels.Gates); prices stay the same
local function levelOpen(player: Player, id: string): (boolean, string)
	local ok, why = require(Services.LevelService).Check(player, id)
	return ok, why or ""
end

local function pay(player: Player, data, costs: { [string]: number }, reason: string)
	local missing = missingFor(data, costs)
	if missing then
		return false, missing
	end
	return DataService.SpendCosts(player, costs, reason), nil
end

local actions: { [string]: (Player, any, any, any) -> any } = {}

actions.BuyWeapon = function(player, data, id)
	local def = Weapons.List[id]
	if not def or def.Cost <= 0 and not def.Starter then
		return result(false, "Unknown weapon.")
	end
	if data.Weapons[id] then
		return result(false, "Already owned.")
	end
	local open, why = levelOpen(player, id)
	if not open then
		return result(false, why)
	end
	if def.Blueprint and not hasBlueprint(player, data, id) then
		return result(false, "Requires a blueprint from a Field Log.")
	end
	local costs = { Credits = def.Cost, Amber = def.AmberCost or 0 }
	local ok, missing = pay(player, data, costs, "Weapon:" .. id)
	if not ok then
		return result(false, "Not enough currency.", missing)
	end
	data.Weapons[id] = { Tier = 1 }
	DataService.Replicate(player, "Weapons")
	ShopService.Purchased:Fire(player, "Weapon", id, costs)
	return result(true, `{def.Name} added to your Armory.`)
end

actions.UpgradeWeapon = function(player, data, id)
	local entry = data.Weapons[id]
	if not entry then
		return result(false, "You don't own that weapon.")
	end
	local nextTier = (entry.Tier or 1) + 1
	if nextTier > 5 then
		return result(false, "Already at tier V.")
	end
	local costs = { Amber = Weapons.Upgrades.AmberCost[nextTier], Credits = Weapons.Upgrades.CreditCost[nextTier] }
	local missing = missingFor(data, costs)
	if missing then
		return result(false, "Not enough currency.", missing)
	end
	local ok, message = WeaponService.Upgrade(player, id)
	if ok then
		ShopService.Purchased:Fire(player, "Upgrade", id, costs)
	end
	return result(ok, if ok then `Upgraded to tier {Weapons.Upgrades.Tiers[nextTier]}.` else message)
end

actions.BuyGadget = function(player, data, id)
	local def = Gadgets[id]
	if not def then
		return result(false, "Unknown gadget.")
	end
	if data.Gadgets[id] then
		return result(false, "Already owned.")
	end
	local open, why = levelOpen(player, id)
	if not open then
		return result(false, why)
	end
	local costs = { Credits = def.Cost }
	local ok, missing = pay(player, data, costs, "Gadget:" .. id)
	if not ok then
		return result(false, "Not enough Credits.", missing)
	end
	data.Gadgets[id] = true
	DataService.Replicate(player, "Gadgets")
	ShopService.Purchased:Fire(player, "Gadget", id, costs)
	return result(true, `{def.Name} purchased.`)
end

actions.BuyConsumable = function(player, data, id, quantity)
	local def = Consumables[id]
	quantity = if type(quantity) == "number" then math.clamp(math.floor(quantity), 1, 10) else 1
	if not def then
		return result(false, "Unknown item.")
	end
	local current = data.Consumables[id] or 0
	if current + quantity > def.MaxStack then
		return result(false, `You can carry at most {def.MaxStack}.`)
	end
	local costs = { Credits = def.Cost * quantity }
	local ok, missing = pay(player, data, costs, "Consumable:" .. id)
	if not ok then
		return result(false, "Not enough Credits.", missing)
	end
	ItemService.GiveConsumable(player, id, quantity)
	ShopService.Purchased:Fire(player, "Consumable", id, costs)
	-- v108: it drops into your UTILITY bar by itself (WeaponService.RefreshBars); G / H still work
	local hint = if def.Thrown then " Press G to throw it, or find it on your utility bar." elseif def.Heal then " Press H to use it, or find it on your utility bar." else " It's on your utility bar (arrow next to your hotbar)."
	return result(true, `+{quantity} {def.Name}.{hint}`)
end

-- Quick bar loadout: works anywhere (no purchase involved).
-- (handlers are called as (player, data, id, extra); the Gear app sends the slots as `extra`)
actions.SetHotbar = function(player, _, _, slots)
	if type(slots) ~= "table" then
		return result(false, "Couldn't read that loadout. Try again.")
	end
	WeaponService.SetHotbar(player, slots)
	return result(true, "Loadout saved.")
end

actions.SetUtilityBar = function(player, _, _, slots)
	if type(slots) ~= "table" then
		return result(false, "Couldn't read that. Try again.")
	end
	WeaponService.SetUtilityBar(player, slots)
	return result(true, "")
end

-- Backpacks ------------------------------------------------------------------------------------
local Backpacks = require(Shared.Config.Backpacks)

actions.BuyBackpack = function(player, data, id)
	local def = Backpacks.List[id]
	if not def then
		return result(false, "Unknown backpack.")
	end
	data.Backpacks = data.Backpacks or {}
	if data.Backpacks[id] then
		return result(false, "Already owned.")
	end
	local costs = { Credits = def.Cost }
	local ok, missing = pay(player, data, costs, "Backpack:" .. id)
	if not ok then
		return result(false, "Not enough Credits.", missing)
	end
	data.Backpacks[id] = true
	data.Backpack = id -- wear it right away
	DataService.Replicate(player, "Backpacks")
	DataService.Replicate(player, "Backpack")
	require(script.Parent.CargoService).MirrorPack(player)
	ShopService.Purchased:Fire(player, "Backpack", id, costs)
	return result(true, `{def.Name} equipped: carries {def.Amber} Amber and {def.Fossils} fossils.`)
end

actions.EquipBackpack = function(player, data, id)
	local def = Backpacks.List[id]
	if not def or not (data.Backpacks or {})[id] then
		return result(false, "You don't own that backpack.")
	end
	data.Backpack = id
	DataService.Replicate(player, "Backpack")
	require(script.Parent.CargoService).MirrorPack(player)
	return result(true, `Wearing the {def.Name}.`)
end

local ANYWHERE = { SetHotbar = true, SetUtilityBar = true, EquipBackpack = true }

function ShopService.Init()
	Net.OnServerInvoke("Shop", 4, 10, function(player, action, id, extra)
		local handler = type(action) == "string" and actions[action]
		local data = DataService.GetData(player)
		if not handler or not data then
			return result(false, "Unavailable.")
		end
		if not ANYWHERE[action] and not atOutpost(player) then
			return result(false, "Visit a terminal at Chronos Outpost to buy.")
		end
		local ok, response = pcall(handler, player, data, id, extra)
		if not ok then
			warn("[ShopService]", action, response)
			return result(false, "Something went wrong.")
		end
		return response
	end)
end

return ShopService
