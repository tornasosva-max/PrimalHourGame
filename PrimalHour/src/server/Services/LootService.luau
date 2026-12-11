-- LootService (v92): crafting materials, night-boss rewards and armour.
--  * RollKill(player, def, isNight)      every dino kill (HuntService)
--  * BossReward(player, bossId, name)    every hunter who damaged a night boss (HuntService)
--  * fossils / amber roll through ResourceService's FossilDug / AmberMined signals
--  * "Craft" remote: Craft / Equip / Unequip armour (Config.Loot.Armor)
--  * armour adds max HP + a little damage reduction (player attributes ArmorHP / ArmorDR, read by
--    ClassService.ApplyToCharacter) and is welded onto the character as a chest plate.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Loot = require(Shared.Config.Loot)
local Weapons = require(Shared.Config.Weapons)
local Net = require(Shared.Modules.Net)
local Signal = require(Shared.Modules.Signal)
local ArmorModels = require(Shared.Modules.ArmorModels)

local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local RewardService = require(Services.RewardService)

local LootService = {}
LootService.Gained = Signal.new() -- (player, materialId, amount, source)

local function result(ok: boolean, message: string, missing: { [string]: number }?)
	return { Ok = ok, Message = message, Missing = missing }
end

-- Materials ------------------------------------------------------------------------------------------

function LootService.AddMaterials(player: Player, gains: { [string]: number }, source: string?, quiet: boolean?)
	local data = DataService.GetData(player)
	if not data or not next(gains) then
		return
	end
	data.Materials = data.Materials or {}
	local parts = {}
	local items = {}
	local best = "Common"
	local rank = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6 }
	for id, n in gains do
		local mat = Loot.Materials[id]
		if mat and n > 0 then
			data.Materials[id] = (data.Materials[id] or 0) + n
			table.insert(parts, `+{n} {mat.Name}`)
			table.insert(items, { id, n })
			if (rank[mat.Rarity] or 1) > (rank[best] or 1) then
				best = mat.Rarity
			end
			LootService.Gained:Fire(player, id, n, source)
		end
	end
	DataService.Replicate(player, "Materials")
	if not quiet and #parts > 0 then
		-- v104: Items -> one pickup-feed row per material, each with its own picture
		Net.Get("Notify"):FireClient(player, { Kind = "Material", Items = items, Sub = "Crafting material", Text = table.concat(parts, "   "), Rarity = best })
	end
end

local function roll(rows, mult: number?): { [string]: number }
	local out = {}
	for _, row in rows do
		local id, chance, lo, hi = row[1], row[2], row[3], row[4]
		if math.random() < math.min(1, chance * (mult or 1)) then
			out[id] = (out[id] or 0) + math.random(lo, hi)
		end
	end
	return out
end

function LootService.RollKill(player: Player, def, isNight: boolean)
	local rows = Loot.KillDrops[def.Danger] or Loot.DefaultKillDrops
	local gains = roll(rows, if isNight then Loot.NightBonus else 1)
	LootService.AddMaterials(player, gains, "Kill")
end

-- Night bosses ---------------------------------------------------------------------------------------

function LootService.BossReward(player: Player, bossId: string, bossName: string)
	local data = DataService.GetData(player)
	if not data then
		return
	end
	local gains = {}
	local matId = Loot.BossMaterial[bossId]
	if matId then
		gains[matId] = Loot.Boss.MaterialMin
		if math.random() < Loot.Boss.SecondChance then
			gains[matId] += 1
		end
	end
	for id, n in roll(Loot.Boss.BonusBasic) do
		gains[id] = (gains[id] or 0) + n
	end
	local gotCore = math.random() < Loot.Boss.CoreChance
	if gotCore then
		gains.PrimalCore = 1
	end
	LootService.AddMaterials(player, gains, "Boss")
	if gotCore then
		Net.Get("Feed"):FireAllClients({ Text = `{player.DisplayName} found a PRIMAL CORE!`, Color = Color3.fromRGB(255, 220, 90) })
	end

	-- the rare part: a boss weapon
	for _, wid in Loot.BossWeapons[bossId] or {} do
		local w = Weapons.List[wid]
		if w and math.random() < Loot.Boss.WeaponChance then
			if data.Weapons[wid] then
				RewardService.Grant(player, { FossilShards = Loot.Boss.DuplicateShards }, "Boss", { TimeOfDay = false, Exact = true, Text = `DUPLICATE {string.upper(w.Name)}: salvaged for Shards` })
			else
				data.Weapons[wid] = { Tier = 1 }
				DataService.Replicate(player, "Weapons")
				Net.Get("Notify"):FireClient(player, { Kind = "RareDrop", Text = `MYTHIC DROP: {w.Name}! It's in your Armory.`, Rarity = "Mythic" })
				Net.Get("Announce"):FireAllClients({
					Icon = "Star",
					Text = `{string.upper(player.DisplayName)} GOT THE {string.upper(w.Name)}`,
					Subtext = `A {Loot.Boss.WeaponChance * 100}% drop from {bossName}.`,
					Color = Color3.fromRGB(255, 60, 70),
				})
			end
		end
	end
end

-- Armour ---------------------------------------------------------------------------------------------

local function costsFor(def)
	local mats, credits = {}, 0
	for id, n in def.Cost do
		if id == "Credits" then
			credits = n
		else
			mats[id] = n
		end
	end
	return mats, credits
end

local function applyArmor(player: Player)
	local data = DataService.GetData(player)
	if not data then
		return
	end
	local id = data.Armor and data.Armor.Equipped or ""
	local def = Loot.Armor[id]
	local hp, dr = 0, 0
	if def and def.Rebirth then
		-- v139: rebirth armour grows with your Explorer Level
		hp, dr = require(Shared.Config.Rebirth).Armor(def, player:GetAttribute("ExplorerLevel") or 1)
	elseif def then
		hp, dr = def.HP, def.DR
	end
	player:SetAttribute("ArmorId", if def then id else nil)
	player:SetAttribute("ArmorHP", hp)
	player:SetAttribute("ArmorDR", dr)
	local character = player.Character
	if not character then
		return
	end
	local old = character:FindFirstChild("ArmorPlate")
	if old then
		old:Destroy()
	end
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	if def and torso and not character:GetAttribute("IsDino") then
		local model = ArmorModels.Build(id) :: Model
		model:PivotTo((torso :: BasePart).CFrame)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = torso :: BasePart
		weld.Part1 = model.PrimaryPart
		weld.Parent = model.PrimaryPart
		model.Parent = character
	end
	local ClassService = require(Services.ClassService)
	ClassService.ApplyToCharacter(player, character)
end
LootService.ApplyArmor = applyArmor

local actions = {}

-- Crafting station (v94): you have to stand at it (Config.Loot.StationRange) to craft.
local function atStation(player: Player): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	for _, m in game:GetService("CollectionService"):GetTagged("Terminal") do
		if m:GetAttribute("App") == "Crafting" and m:IsA("Model") and m.PrimaryPart then
			if (m.PrimaryPart.Position - root.Position).Magnitude <= Loot.StationRange then
				return true
			end
		end
	end
	return false
end
LootService.AtStation = atStation

local STATION_MSG = "Go to the Crafting Station in the base to craft (across the runway from the Salvage Trader)."

actions.Kit = function(player, data, id)
	local recipe = type(id) == "string" and Loot.Recipes[id]
	local item = recipe and require(Shared.Config.Consumables)[id]
	if not recipe or not item then
		return result(false, "Unknown recipe.")
	end
	if not atStation(player) then
		return result(false, STATION_MSG)
	end
	local have = (data.Consumables or {})[id] or 0
	local room = (item.MaxStack or 99) - have
	if room <= 0 then
		return result(false, `Your {item.Name} pouch is full ({have}/{item.MaxStack}).`)
	end
	local lacking = {}
	for mid, n in recipe.Cost do
		local h = data.Materials[mid] or 0
		if h < n then
			local m = Loot.Materials[mid]
			table.insert(lacking, `{n - h} {m and m.Name or mid}`)
		end
	end
	if #lacking > 0 then
		return result(false, "Missing: " .. table.concat(lacking, ", "))
	end
	for mid, n in recipe.Cost do
		data.Materials[mid] -= n
	end
	local give = math.min(recipe.Gives or 1, room)
	data.Consumables = data.Consumables or {}
	data.Consumables[id] = have + give
	DataService.Replicate(player, "Materials")
	DataService.Replicate(player, "Consumables")
	Net.Get("ItemFx"):FireClient(player, "Crafted", Vector3.zero, { Id = id })
	require(Services.TutorialService).Notify(player, "Craft")
	return result(true, `Crafted {give} {item.Name}! ({have + give}/{item.MaxStack})`)
end

actions.Craft = function(player, data, id)
	local def = Loot.Armor[id]
	if not def or not def.Cost then
		return result(false, if def and def.Rebirth then "Rebirth armour comes from the Rebirth shop." else "Unknown armour.")
	end
	if not atStation(player) then
		return result(false, STATION_MSG)
	end
	if data.Armor.Owned[id] then
		return result(false, "Already crafted.")
	end
	local mats, credits = costsFor(def)
	local lacking = {}
	for mid, n in mats do
		local have = data.Materials[mid] or 0
		if have < n then
			local m = Loot.Materials[mid]
			table.insert(lacking, `{n - have} {m and m.Name or mid}`)
		end
	end
	if #lacking > 0 then
		return result(false, "Missing: " .. table.concat(lacking, ", "))
	end
	if (data.Currencies.Credits or 0) < credits then
		return result(false, "Not enough Credits.", { Credits = credits - (data.Currencies.Credits or 0) })
	end
	if credits > 0 and not DataService.SpendCurrency(player, "Credits", credits, "Craft:" .. id) then
		return result(false, "Not enough Credits.")
	end
	for mid, n in mats do
		data.Materials[mid] -= n
	end
	data.Armor.Owned[id] = true
	data.Armor.Equipped = id
	DataService.Replicate(player, "Materials")
	DataService.Replicate(player, "Armor")
	applyArmor(player)
	Net.Get("ItemFx"):FireClient(player, "Crafted", Vector3.zero, { Id = id })
	require(Services.TutorialService).Notify(player, "Craft")
	return result(true, `{def.Name} crafted and equipped (+{def.HP} HP).`)
end

actions.Equip = function(player, data, id)
	if not Loot.Armor[id] or not data.Armor.Owned[id] then
		return result(false, "You don't own that armour.")
	end
	data.Armor.Equipped = id
	DataService.Replicate(player, "Armor")
	applyArmor(player)
	return result(true, `{Loot.Armor[id].Name} equipped.`)
end

actions.Unequip = function(player, data)
	data.Armor.Equipped = ""
	DataService.Replicate(player, "Armor")
	applyArmor(player)
	return result(true, "Armour removed.")
end

function LootService.Init()
	local ResourceService = require(Services.ResourceService)
	ResourceService.FossilDug:Connect(function(player)
		LootService.AddMaterials(player, roll(Loot.Fossil), "Fossil")
	end)
	ResourceService.AmberMined:Connect(function(player)
		LootService.AddMaterials(player, roll(Loot.Amber), "Amber")
	end)
	-- looting supply drops gives scrap (v94)
	local okSupply, SupplyDropService = pcall(require, Services.SupplyDropService)
	if okSupply and SupplyDropService.DropOpened then
		SupplyDropService.DropOpened:Connect(function(player)
			LootService.AddMaterials(player, roll(Loot.SupplyDrop), "SupplyDrop")
		end)
	end

	Net.OnServerInvoke("Craft", 4, 10, function(player, action, id)
		local handler = type(action) == "string" and actions[action]
		local data = DataService.GetData(player)
		if not handler or not data then
			return result(false, "Unavailable.")
		end
		data.Materials = data.Materials or {}
		data.Armor = data.Armor or { Owned = {}, Equipped = "" }
		return handler(player, data, id)
	end)

	DataService.ProfileLoaded:Connect(function(player)
		applyArmor(player)
	end)
	local function hook(player: Player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Humanoid")
			task.wait(0.35) -- after ClassService sets the base max HP
			applyArmor(player)
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, p in Players:GetPlayers() do
		hook(p)
	end
end

return LootService
