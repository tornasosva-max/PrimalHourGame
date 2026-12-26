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
	elseif id == "Pickaxe" then
		return not require(script.Parent.Place).IsSurvival -- everyone has at least the Stone Pick (v174: a run has its own)
	elseif id == "FishingRod" then
		local f = data.Fishing
		return f ~= nil and type(f.Rods) == "table" and next(f.Rods) ~= nil
	elseif info.Kind == "Gadget" then
		return data.Gadgets[id] == true
	else
		return (data.Consumables[id] or 0) > 0
	end
end

-- Two quick bars (v108): slots 1-5 are the GUN bar (data.Hotbar: guns and melee), slots 6-10 the
-- UTILITY bar (data.UtilityBar: heals, throwables, turrets, gadgets).
Items.BarSize = 5
-- v180: in a survival run the utility bar grows with what you find (only slots with something in them are shown), so
-- nothing you pick up is ever lost
Items.UtilitySize = if require(script.Parent.Place).IsSurvival then 10 else 5
Items.LastSlot = Items.BarSize + Items.UtilitySize

function Items.IsUtility(id: string?): boolean
	local info = Items.Get(id)
	return info ~= nil and info.Kind ~= "Weapon" and not info.Def.Passive
end

-- The item id in a quick-bar slot (1-10), or "" when empty.
function Items.SlotItem(data, slot: number): string
	if not data or type(slot) ~= "number" then
		return ""
	end
	if slot >= 1 and slot <= 5 then
		return (data.Hotbar or {})[slot] or ""
	elseif slot >= 6 and slot <= Items.LastSlot then
		return (data.UtilityBar or {})[slot - 5] or ""
	end
	return ""
end

-- The order new utility items drop into the utility bar.
Items.UtilityOrder = {
	"Pickaxe", "FishingRod", "Bandage", "MedSyringe", "Flashbang", "SmokeBomb", "TarGrenade", "AutoTurret", "FencePost",
	"TripwireSnare", "Adrenaline", "MeatBait", "FernBundle", "GrappleHook", "MotionScanner",
	"NightVision", "DinoCall", "ScentMask",
}

-- Keeps the two bars tidy (server, on the live data): non-weapons leave the gun bar for the
-- utility bar, and every utility item you own gets a utility slot (an empty one, or one holding
-- something you ran out of). Returns hotbarChanged, utilityChanged.
function Items.FillUtility(data): (boolean, boolean)
	if not data then
		return false, false
	end
	data.Hotbar = data.Hotbar or {}
	data.UtilityBar = data.UtilityBar or {}
	local ub = data.UtilityBar
	local changedH, changedU = false, false
	for i = 1, Items.UtilitySize do
		if type(ub[i]) ~= "string" or (ub[i] ~= "" and not Items.IsUtility(ub[i])) then
			ub[i] = ""
			changedU = true
		end
		if i <= Items.BarSize then
			data.Hotbar[i] = data.Hotbar[i] or ""
		end
	end
	local function put(id: string)
		if table.find(ub, id) then
			return
		end
		for i = 1, Items.UtilitySize do
			if ub[i] == "" then
				ub[i] = id
				changedU = true
				return
			end
		end
		for i = 1, Items.UtilitySize do
			if not Items.Owns(data, ub[i]) then
				ub[i] = id
				changedU = true
				return
			end
		end
	end
	for i = 1, Items.BarSize do
		local id = data.Hotbar[i]
		local info = Items.Get(id)
		if info and info.Kind ~= "Weapon" then
			data.Hotbar[i] = ""
			changedH = true
			if Items.IsUtility(id) and Items.Owns(data, id) then
				put(id)
			end
		end
	end
	-- v114: the Pickaxe and the Fishing Rod are tools you must hold. The first time (per tool), make
	-- room for them even on a full bar (the last slots give way; those items stay in the BAG).
	data.ToolsOnBar = data.ToolsOnBar or {}
	for n, id in { "Pickaxe", "FishingRod" } do
		if not data.ToolsOnBar[id] and Items.Owns(data, id) then
			data.ToolsOnBar[id] = true
			if not table.find(ub, id) then
				local free = table.find(ub, "")
				ub[free or (Items.BarSize - 2 + n)] = id
				changedU = true
			end
		end
	end
	for _, id in Items.UtilityOrder do
		if Items.Owns(data, id) then
			put(id)
		end
	end
	return changedH, changedU
end

-- v114: is this character holding a tool (Equipped attribute set by WeaponService)?
function Items.Holding(character: Instance?, id: string): boolean
	return character ~= nil and character:GetAttribute("Equipped") == id
end

Items.RarityColors = {
	Common = Color3.fromRGB(160, 160, 155),
	Uncommon = Color3.fromRGB(90, 200, 110),
	Rare = Color3.fromRGB(80, 150, 255),
	Epic = Color3.fromRGB(170, 90, 240),
	Legendary = Color3.fromRGB(255, 150, 30),
	Mythic = Color3.fromRGB(255, 60, 70), -- boss drops (v92)
	Rebirth = Color3.fromRGB(70, 235, 255), -- rebirth shop gear (v139)
}

return Items
