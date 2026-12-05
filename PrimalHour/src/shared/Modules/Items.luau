-- Items: one lookup over weapons, gadgets and consumables.

local Config = script.Parent.Parent.Config
local Weapons = require(Config.Weapons)
local Gadgets = require(Config.Gadgets)
local Consumables = require(Config.Consumables)

local Items = {}

export type ItemInfo = { Id: string, Kind: "Weapon" | "Gadget" | "Consumable", Def: any }

function Items.Get(id: string?): ItemInfo?
	if type(id) ~= "string" or id == "" then
		return nil
	end
	if Weapons.List[id] then
		return { Id = id, Kind = "Weapon", Def = Weapons.List[id] }
	elseif Gadgets[id] then
		return { Id = id, Kind = "Gadget", Def = Gadgets[id] }
	elseif Consumables[id] then
		return { Id = id, Kind = "Consumable", Def = Consumables[id] }
	end
	return nil
end

-- Does this data table own the item (count > 0 for consumables)?
function Items.Owns(data, id: string): boolean
	local info = Items.Get(id)
	if not info or not data then
		return false
	end
	if info.Kind == "Weapon" then
		return data.Weapons[id] ~= nil
	elseif info.Kind == "Gadget" then
		return data.Gadgets[id] == true
	else
		return (data.Consumables[id] or 0) > 0
	end
end

Items.RarityColors = {
	Common = Color3.fromRGB(160, 160, 155),
	Uncommon = Color3.fromRGB(90, 200, 110),
	Rare = Color3.fromRGB(80, 150, 255),
	Epic = Color3.fromRGB(170, 90, 240),
	Legendary = Color3.fromRGB(255, 150, 30),
	Mythic = Color3.fromRGB(255, 60, 70), -- boss drops (v92)
}

return Items
