-- Rebirth (v139): at Explorer Level 40 the Chronos time machine can rewind you to your first day.
-- You start again at Level 1 with Rebirth Tokens in your pocket, and the tokens buy Rebirth gear that
-- you can ONLY get by rebirthing (never sold for Credits or Robux, never dropped).
-- PROGRESSION_PLAN.md section 12 has the whole design.
--
-- Server: RebirthService. Client: the REBIRTH app (UI.Apps.RebirthApp), opened at the TIME MACHINE stand
-- upstairs in the Command HQ (v140).
-- The items themselves live with their kind (Config.Weapons, Config.Mining pickaxes, Config.Fishing
-- rods, Config.Loot armour) with Rebirth = true; this file has the shop list and the rules.
-- (Config.Levels requires Mining and Fishing, so this file only requires them inside functions.)

local Rebirth = {}

Rebirth.MinLevel = 40 -- the Explorer Level you can rebirth at
Rebirth.ShowLevel = 30 -- (v139 tablet tab; since v140 the app lives at the TIME MACHINE stand for everyone)
Rebirth.HoldSeconds = 3 -- hold the button this long, so nobody rebirths by mis-tap

-- the colours of everything Rebirth (the "time-cyan" rarity, above Mythic)
Rebirth.Color = Color3.fromRGB(70, 235, 255)
Rebirth.Gold = Color3.fromRGB(255, 205, 80)
Rebirth.Dark = Color3.fromRGB(28, 36, 70)

-- Tokens for your n-th rebirth: 2, plus 1 bonus token every 5th rebirth.
function Rebirth.TokensFor(n: number): number
	return 2 + (if n % 5 == 0 then 1 else 0)
end

-- Permanent bonus to XP and Credits: +25% per rebirth, up to +250% (Rebirth 10).
Rebirth.BonusPer = 0.25
Rebirth.BonusMax = 2.5
function Rebirth.Bonus(count: number): number
	return math.min(math.max(count, 0) * Rebirth.BonusPer, Rebirth.BonusMax)
end

-- Name colours (name tag and player list): the highest one you have reached.
Rebirth.Titles = {
	{ At = 1, Name = "BRONZE", Color = Color3.fromRGB(215, 140, 80) },
	{ At = 5, Name = "SILVER", Color = Color3.fromRGB(205, 215, 230) },
	{ At = 10, Name = "GOLD", Color = Color3.fromRGB(255, 205, 60) },
	{ At = 25, Name = "TIMELESS", Color = Color3.fromRGB(70, 235, 255) },
}
function Rebirth.Title(count: number): any
	local best = nil
	for _, t in Rebirth.Titles do
		if count >= t.At then
			best = t
		end
	end
	return best
end

-- Rebirth gear grows with your Explorer Level ------------------------------------------------------------
-- The curve follows how strong the best normal gear is at each level (the Survey Pistol at Level 1 ... the
-- Magma shop at Level 20), so rebirth gear is always the best you can hold without turning run 2 into a
-- one-shot fest in the jungle. Full power from Level 20 (the Magma Fields).
Rebirth.FullPowerLevel = 20
Rebirth.PowerCurve = { { 1, 0.25 }, { 3, 0.32 }, { 6, 0.45 }, { 10, 0.6 }, { 15, 0.8 }, { 20, 1 } }

-- Weapon damage and armour HP / DR multiplier at a level (0.25 .. 1).
function Rebirth.PowerAt(level: number): number
	local c = Rebirth.PowerCurve
	if level <= c[1][1] then
		return c[1][2]
	end
	for i = 2, #c do
		local a, b = c[i - 1], c[i]
		if level <= b[1] then
			return a[2] + (b[2] - a[2]) * (level - a[1]) / (b[1] - a[1])
		end
	end
	return 1
end

-- the best normal item in a shop list that is open at this level (the list goes from worst to best)
local function bestAt(order: { string }, list: any, level: number): any
	local Levels = require(script.Parent.Levels)
	local best = list[order[1]]
	for _, id in order do
		if list[id] and Levels.GateFor(id) <= level then
			best = list[id]
		end
	end
	return best
end

-- A rebirth pickaxe as it works for you right now: the best normal pick of your level (so it mines up to
-- your level's best ore), plus its Boost (more luck, a wider sweet spot, more damage).
function Rebirth.Pick(pickId: string, level: number): any
	local Mining = require(script.Parent.Mining)
	local def = Mining.Pickaxes[pickId]
	local base = bestAt(Mining.PickaxeOrder, Mining.Pickaxes, level)
	local b = def.Boost or {}
	local out = table.clone(def)
	out.Power = base.Power
	out.Luck = base.Luck * (b.Luck or 1)
	out.Zone = base.Zone + (b.Zone or 0)
	out.Damage = base.Damage + (b.Damage or 0)
	return out
end

-- A rebirth rod as it works for you right now: the best normal rod of your level, plus its Boost.
function Rebirth.Rod(rodId: string, level: number): any
	local Fishing = require(script.Parent.Fishing)
	local def = Fishing.Rods[rodId]
	local base = bestAt(Fishing.RodOrder, Fishing.Rods, level)
	local b = def.Boost or {}
	local out = table.clone(def)
	out.Luck = base.Luck * (b.Luck or 1)
	out.Bite = base.Bite * (b.Bite or 1)
	out.Reel = base.Reel + (b.Reel or 0)
	return out
end

-- Rebirth armour at a level: HP, DR
function Rebirth.Armor(def: any, level: number): (number, number)
	local k = Rebirth.PowerAt(level)
	return math.floor(def.HP * k + 0.5), def.DR * k
end

-- The shop ---------------------------------------------------------------------------------------------
-- All 13 items cost 36 tokens in total (everything after about 16 rebirths).
-- Kind = where the item lives: Weapon (Config.Weapons), Pickaxe (Config.Mining), Rod (Config.Fishing),
-- Armor (Config.Loot).
Rebirth.Items = {
	{ Id = "RiftPick", Kind = "Pickaxe", Tokens = 1 },
	{ Id = "RiftRod", Kind = "Rod", Tokens = 1 },
	{ Id = "ChronoVest", Kind = "Armor", Tokens = 1 },
	{ Id = "ParadoxPistol", Kind = "Weapon", Tokens = 2 },
	{ Id = "EchoBlade", Kind = "Weapon", Tokens = 2 },
	{ Id = "ChronoPlate", Kind = "Armor", Tokens = 3 },
	{ Id = "TimewarpScatter", Kind = "Weapon", Tokens = 3 },
	{ Id = "EternityPick", Kind = "Pickaxe", Tokens = 3 },
	{ Id = "EternityRod", Kind = "Rod", Tokens = 3 },
	{ Id = "EpochRifle", Kind = "Weapon", Tokens = 4 },
	{ Id = "DawnbreakerHammer", Kind = "Weapon", Tokens = 4 },
	{ Id = "InfinityArmour", Kind = "Armor", Tokens = 4 },
	{ Id = "FractureCannon", Kind = "Weapon", Tokens = 5 },
}
Rebirth.ById = {}
for i, item in Rebirth.Items do
	item.Order = i
	Rebirth.ById[item.Id] = item
end

-- The confirm screen: exactly what you keep, lose and get (PROGRESSION_PLAN.md section 12).
Rebirth.Keep = {
	"Everything bought with Robux (game passes, and bought Credits / Amber / Shards you haven't spent)",
	"Rebirth Tokens, Rebirth gear and your rebirth count",
	"Classes you own (back to Class Rank 1 with no skill points: rank them up again)",
	"Dino Mode species and Nursery pets (back to level 1)",
	"Cosmetics, lucky drop weapons, blueprints, Journal, fish and ore logs, stats",
	"Daily streak, contracts, codes and settings",
}
Rebirth.Lose = {
	"Explorer Level and XP (back to Level 1, biomes open again by level)",
	"Earned Credits, Amber and Fossil Shards",
	"Shop weapons and their upgrades, armour, pickaxes, rods",
	"Vehicles, backpacks, gadgets, consumables and materials",
	"Map, landmarks and Field Logs (explore again for XP again)",
}
Rebirth.Gain = {
	"+%d Rebirth Tokens",
	"+25%% XP and Credits for good (now +%d%%)",
	"A rebirth star next to your name",
}

return Rebirth
