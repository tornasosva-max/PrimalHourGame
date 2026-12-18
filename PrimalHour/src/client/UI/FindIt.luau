-- FindIt (v161): "FIND HIDE" buttons. Missing something for a recipe? Tap its picture (or the orange button)
-- and the goal tracker + the arrow in the world take you to where it comes from. When you have enough it
-- says so, and if you were crafting it walks you back to the station.
-- The tracker, marker, guide line and edge arrow are TutorialUI's (TutorialUI.Find); this file only knows
-- WHERE each thing comes from.
--
--   FindIt.Where(id)                -> { Icon, Short = "Hunt dinos", Title, Hint, Label, Target }
--   FindIt.Start(id, need?, back?)  a material or currency; back = "Crafting": guide back to the station
--   FindIt.Station()                the way to the Crafting Station
--   FindIt.Dino(species, name?, hint?)  the nearest one of that species (or the way to its biome)
--   FindIt.Place(id, title)         where that thing is, with your own words (Quests: SHOW ME)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Loot = require(Shared.Config.Loot)
local NightBosses = require(Shared.Config.NightBosses)
local Levels = require(Shared.Config.Levels)
local Mining = require(Shared.Config.Mining)
local SpawnTables = require(Shared.Config.SpawnTables)

local UI = script.Parent

local player = Players.LocalPlayer

local FindIt = {}

local function tutorial()
	return require(UI.TutorialUI)
end

local function myPos(): Vector3?
	local c = player.Character
	local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	return r and r.Position
end

local function biomeName(b: string): string
	return Levels.BiomeName(b)
end

-- the nearest living wild dino that passes the test
local function dino(test: (Model) -> boolean): Instance?
	local me = myPos()
	local best, bestD = nil, math.huge
	for _, m in CollectionService:GetTagged("Dino") do
		if m:IsA("Model") and m.PrimaryPart and not m:GetAttribute("PlayerDino") and not m:GetAttribute("Ally") and not m:GetAttribute("Dead")
			and m:GetAttribute("BossPayout") == nil and (m:GetAttribute("Health") or 0) > 0 and test(m) then
			local d = if me then (m.PrimaryPart.Position - me).Magnitude else 0
			if d < bestD then
				best, bestD = m, d
			end
		end
	end
	return best
end

local TOUGH = { Predator = true, Mutant = true, Apex = true }
local TOP = { Mutant = true, Apex = true }

-- the nearest cave you can already reach with a good amount of this ore, else the one it's in at all
local function caveFor(oreId: string): any
	local T = tutorial().Targets
	local me = myPos()
	local open, most, any = {}, 0, nil
	for _, c in Mining.Caves do
		local w = 0
		for _, band in c.Bands do
			w += band.Ores[oreId] or 0
		end
		if w > 0 then
			any = any or c
			if T.OpenBiome(c.Biome) then
				most = math.max(most, w)
				table.insert(open, { Cave = c, W = w, D = if me then (c.Entrance - me).Magnitude else 0 })
			end
		end
	end
	local best: any = nil
	for _, o in open do
		if o.W >= most * 0.4 and (not best or o.D < best.D) then
			best = o
		end
	end
	return if best then best.Cave else any
end

local function oreNode(oreId: string, caveId: string): Instance?
	local me = myPos()
	local best, bestD = nil, math.huge
	for _, m in CollectionService:GetTagged("OreNode") do
		if m:GetAttribute("OreId") == oreId and m:GetAttribute("Cave") == caveId and not m:GetAttribute("Depleted") then
			local p = if m:IsA("Model") then m:GetPivot().Position elseif m:IsA("BasePart") then m.Position else nil
			local d = if p and me then (p - me).Magnitude else 0
			if d < bestD then
				best, bestD = m, d
			end
		end
	end
	return best
end

function FindIt.Where(id: string): any
	local T = tutorial().Targets
	local m = Loot.Materials[id]
	if id == "AncientResin" or id == "Amber" then
		return { Icon = "Pickaxe", Short = "Break amber", Title = if id == "Amber" then "MINE AMBER" else "FIND RESIN",
			Hint = "Break the glowing ORANGE crystals with your pickaxe.", Label = "AMBER", Target = T.Amber }
	elseif id == "FossilShards" then
		return { Icon = "Fossil", Short = "Dig fossils", Title = "FIND SHARDS", Hint = "Dig up a FOSSIL and bring it to the trader at base.", Label = "FOSSIL", Target = T.Fossil }
	elseif id == "Credits" then
		return { Icon = "Target", Short = "Hunt dinos", Title = "EARN COINS", Hint = "Every dino you beat pays coins. Selling amber pays too!", Label = "HUNT", Target = function()
			return T.WildDino(nil)
		end }
	elseif id == "Scales" or id == "ApexTooth" then
		local want = if id == "Scales" then TOUGH else TOP
		return { Icon = "Target", Short = if id == "Scales" then "Hunt BIG dinos" else "Beat mutants", Title = if id == "Scales" then "HUNT BIG DINOS" else "BEAT A MUTANT",
			Hint = if id == "Scales" then "Big meat-eaters drop hard scales. More of them come out at NIGHT." else "Only mutants and giant Apex dinos drop these. Look at NIGHT and bring friends!",
			Label = "HUNT", Target = function()
				return dino(function(d)
					return want[d:GetAttribute("Danger")] == true
				end) or (if id == "Scales" then T.WildDino(nil) else nil)
			end }
	elseif m and m.Fishing then
		local lava = id == "MoltenScale" or id == "MagmaPearl"
		return { Icon = "Fishing", Short = if lava then "Fish in lava" else "Go fishing", Title = `FISH FOR {string.upper(m.Name)}`,
			Hint = if lava then "Fish it out of the LAVA in the Magma Fields." else "Catch it at the water with your fishing rod.",
			Label = if lava then "LAVA DOCK" else "FISHING HUT", Target = function()
				if lava and not T.OpenBiome("Cinder") then
					return T.GateInto("Cinder")
				end
				return T.FishSpot(if lava then "Lava" else nil)
			end }
	elseif m and m.Mining then
		local oreId = "Ironstone"
		for oid, ore in Mining.Ores do
			if ore.Drop[1] == id then
				oreId = oid
			end
		end
		local ore = Mining.Ores[oreId]
		local c = caveFor(oreId)
		local pick = nil
		for _, pid in Mining.PickaxeOrder do
			if not pick and Mining.Pickaxes[pid].Power >= ore.Power then
				pick = Mining.Pickaxes[pid]
			end
		end
		return { Icon = "Pickaxe", Short = "Mine in caves", Title = `MINE {string.upper(m.Name)}`,
			Hint = `It's in the caves! Go to {c.Name}.` .. (if ore.Power > 1 and pick then ` You need the {pick.Name}.` else ""),
			Label = c.Name, Target = function()
				if not T.OpenBiome(c.Biome) then
					return T.GateInto(c.Biome)
				end
				local me = myPos()
				local inside = me and Mining.CaveAt(me)
				if inside and inside.Id == c.Id then
					return oreNode(oreId, c.Id)
				end
				return T.CaveEntrance(c.Id)
			end }
	elseif m and (m.Boss or id == "PrimalCore") then
		local boss = m.Boss and NightBosses.List[m.Boss]
		return { Icon = "Boss", Short = if boss then `Beat {boss.DisplayName}` else "Beat night bosses", Title = if boss then `BEAT {string.upper(boss.DisplayName)}` else "BEAT NIGHT BOSSES",
			Hint = if boss then `A boss! It comes out at NIGHT in {biomeName(boss.Biome)}. Bring friends!` else "One boss comes out every NIGHT. Any of them can drop it!",
			Label = if boss then string.upper(biomeName(boss.Biome)) else "BOSS", Target = function()
				if boss and player:GetAttribute("Biome") ~= boss.Biome then
					return T.GateInto(boss.Biome)
				end
				return nil
			end }
	end
	-- Hide, Bones, Scrap: any dino
	local name = if m then string.upper(m.Name) else "IT"
	return { Icon = "Target", Short = "Hunt dinos", Title = `HUNT FOR {name}`, Hint = "Any dino can drop it. Follow the arrow and shoot!", Label = "HUNT", Target = function()
		return T.WildDino(nil)
	end }
end

function FindIt.Start(id: string, need: number?, back: string?)
	local w = FindIt.Where(id)
	require(UI.Tablet).Close()
	tutorial().Find({
		Title = w.Title, Hint = w.Hint, Label = w.Label, Icon = id, Target = w.Target,
		Color = require(UI.PicKit).ColorOf(id),
		Need = need,
		Have = function(): number
			return require(UI.PicKit).Have(id)
		end,
		Back = back,
	})
end

-- (the same arrow as Start, without counting how many you have)
function FindIt.Place(id: string, title: string)
	local w = FindIt.Where(id)
	require(UI.Tablet).Close()
	tutorial().Find({
		Title = string.upper(title), Hint = w.Hint, Label = w.Label, Icon = w.Icon, Target = w.Target,
		Color = Color3.fromRGB(255, 170, 50),
	})
end

function FindIt.Station()
	require(UI.Tablet).Close()
	tutorial().Find({
		Title = "NOW GO CRAFT IT!", Hint = "Go to the CRAFTING station at the base.", Label = "CRAFTING", Icon = "Crafting",
		Color = Color3.fromRGB(80, 205, 80), Target = tutorial().Targets.Crafting, Got = true,
	})
end

function FindIt.Dino(species: string, name: string?, hint: string?)
	local T = tutorial().Targets
	local homes: { string } = {}
	for _, b in Levels.BiomeOrder do
		local t = SpawnTables.Biomes[b]
		if t and (t.DayTable[species] or t.NightTable[species]) then
			table.insert(homes, b)
		end
	end
	local apex = SpawnTables.Apex[species]
	if apex then
		for _, b in apex.Biomes do
			table.insert(homes, b)
		end
	end
	local cave: any = nil
	for _, c in Mining.Caves do
		for _, d in c.Dinos do
			if d.Id == species and not cave then
				cave = c
			end
		end
	end
	local home = homes[1]
	local night = home ~= nil and SpawnTables.Biomes[home].DayTable[species] == nil
	local shown = string.upper(name or species)
	local where = if home then `Look in {biomeName(home)}` .. (if night then " at NIGHT." else ".") elseif cave then `Look in the cave {cave.Name}.` else ""
	require(UI.Tablet).Close()
	tutorial().Find({
		Title = `FIND A {shown}`, Hint = `{where} {hint or "Beat it to get its DNA!"}`, Label = if hint then shown else "GET DNA", Icon = if hint then "DinoHead" else "DNA",
		Color = Color3.fromRGB(230, 90, 215),
		Target = function()
			local d = dino(function(x)
				return x:GetAttribute("Species") == species
			end)
			if d then
				return d
			end
			if home and not table.find(homes, player:GetAttribute("Biome") or "") then
				return T.GateInto(home)
			elseif not home and cave then
				return T.CaveEntrance(cave.Id)
			end
			return nil
		end,
	})
end

return FindIt
