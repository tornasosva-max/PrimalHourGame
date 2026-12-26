-- RunGear (v180): gear as a real thing. In a run an axe, a sack, a gun or a bandage can lie on the ground like a log:
-- you can drag it, put it in your sack, equip it or leave it for a friend. Its kind is a word with colons:
--   "Axe:2" "Pick:3" "Sack:2" "Light:1" "Armor:2"   a tier of your own gear
--   "Gun:ThornBow:1"                                 a gun and its level
--   "Kit:Bandage:2"                                  helpers for your bar, and how many
-- Config.Survival.Items answers for all of them (through RunGear.Def), so everything that works with things works
-- with gear too.

local Config = script.Parent.Parent.Config

local RunGear = {}

local C3 = Color3.fromRGB
RunGear.Colors = { C3(235, 238, 245), C3(110, 230, 120), C3(90, 180, 255), C3(205, 120, 255), C3(255, 180, 50) }

local cache: { [string]: any } = {}

local function make(kind: string): any
	local w = string.split(kind, ":")
	local Survival = require(Config.Survival) :: any
	local what, tier = w[1], tonumber(w[2])
	if what == "Gun" then
		local def = (require(Config.Weapons) :: any).List[w[2]]
		if not def then
			return nil
		end
		local level = tonumber(w[3]) or 1
		local star = ({ Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 5 })[def.Rarity] or 3
		return { Name = if level > 1 then `{def.Name} +{level - 1}` else def.Name, Gear = "Gun", Id = w[2], Tier = level, Picture = w[2], Star = star, Scrap = 5, Act = "EQUIP" }
	elseif what == "Kit" then
		local def = (require(Config.Consumables) :: any)[w[2]]
		if not def then
			return nil
		end
		local n = tonumber(w[3]) or 1
		return { Name = if n > 1 then `{def.Name} x{n}` else def.Name, Gear = "Kit", Id = w[2], N = n, Picture = w[2], Star = 1, Act = "TAKE" }
	elseif not tier then
		return nil
	elseif what == "Axe" or what == "Pick" then
		local id = Survival.Tools[what][tier]
		return id and { Name = (require(Config.Weapons) :: any).List[id].Name, Gear = what, Tier = tier, Picture = id, Star = tier + 1, Scrap = tier * 2, Act = "EQUIP" }
	elseif what == "Sack" then
		local size = Survival.Sacks[tier]
		return size and { Name = `Sack for {size}`, Gear = what, Tier = tier, Picture = Survival.SackPictures[tier], Star = tier, Scrap = tier * 2, Act = "EQUIP" }
	elseif what == "Light" then
		local l = Survival.Lights[tier]
		return l and { Name = l.Name, Gear = what, Tier = tier, Picture = l.Id, Star = tier + 1, Scrap = tier * 2, Act = "EQUIP" }
	elseif what == "Armor" then
		local a = Survival.Armor[tier]
		return a and { Name = (require(Config.Loot) :: any).Armor[a.Id].Name, Gear = what, Tier = tier, Picture = a.Id, Star = tier + 1, Scrap = tier * 2, Act = "EQUIP" }
	end
	return nil
end

-- what this kind is, nil = no gear
function RunGear.Def(kind: any): any
	if type(kind) ~= "string" or not string.find(kind, ":", 1, true) then
		return nil
	end
	local def = cache[kind]
	if def == nil then
		def = make(kind) or false
		cache[kind] = def
	end
	return def or nil
end

function RunGear.Color(def: any): Color3
	return RunGear.Colors[math.clamp(def.Star or 1, 1, #RunGear.Colors)]
end

return RunGear
