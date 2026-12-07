-- MiningService (v113): ore veins in the Deep Mines, the strike minigame and the Pickaxe Stand.
--
-- Flow (Mining remote, Config.Mining):
--   Start(oreModel)   checks reach and your pickaxe's Power. Character Action = "Mining" (everyone
--                     sees the swings), MineClick = true. Returns the vein's HP, sweet-spot size and
--                     needle speed for the strike meter (MiningUI).
--   Strike({Token, Quality})   one swing: "Perfect" | "Good" | "Miss" (rate limited). Perfect hits
--                     do double damage; 3 in a row is a combo (+1 ore). When HP hits 0 the vein
--                     shatters: you get its material, a roll for a Crystal weapon, and it regrows.
--   Stop              walk away from the vein.
--   Buy / Craft / Equip pickId, Forge weaponId, Kit index, Sell materialId|"All"   at the Pickaxe Stand
-- Moving away, dying, becoming a dino or getting into a vehicle ends the session.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Mining = require(Shared.Config.Mining)
local Loot = require(Shared.Config.Loot)
local Weapons = require(Shared.Config.Weapons)
local Net = require(Shared.Modules.Net)
local Signal = require(Shared.Modules.Signal)

local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local RewardService = require(Services.RewardService)

local MiningService = {}
MiningService.Mined = Signal.new() -- (player, oreId, amount)

type Session = {
	Token: number,
	Model: Model,
	Ore: string,
	Pick: string,
	Hp: number,
	Max: number,
	LastStrike: number,
	LastAt: number,
	Combo: number,
	BestCombo: number,
	Perfects: number,
	Strikes: number,
}

local sessions: { [Player]: Session } = {}
local nextToken = 0
local rng = Random.new()

local RARITY_RANK = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6 }

local function result(ok: boolean, message: string, extra: { [string]: any }?)
	local r = { Ok = ok, Message = message }
	for k, v in extra or {} do
		r[k] = v
	end
	return r
end

local function miningData(data)
	data.Mining = data.Mining or {}
	local m = data.Mining
	m.Pickaxes = m.Pickaxes or {}
	m.Mined = m.Mined or {}
	m.Pickaxe = m.Pickaxe or ""
	m.Total = m.Total or 0
	return m
end

-- The pick you mine with (everyone has the Stone Pick).
local function currentPick(data): string
	local m = miningData(data)
	if m.Pickaxe ~= "" and Mining.Pickaxes[m.Pickaxe] and (m.Pickaxes[m.Pickaxe] or m.Pickaxe == "StonePick") then
		return m.Pickaxe
	end
	return "StonePick"
end
MiningService.CurrentPick = function(player: Player): string
	local data = DataService.GetData(player)
	return if data then currentPick(data) else "StonePick"
end

local function rootOf(player: Player): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function setDepleted(model: Model, depleted: boolean)
	model:SetAttribute("Depleted", depleted)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and CollectionService:HasTag(d, "OreCrystal") then
			d.Transparency = if depleted then 1 else (d:GetAttribute("BaseTransparency") or 0)
		elseif d:IsA("ProximityPrompt") or d:IsA("PointLight") or d:IsA("ParticleEmitter") then
			d.Enabled = not depleted
		end
	end
end

local function endSession(player: Player, reason: string?)
	local s = sessions[player]
	if not s then
		return
	end
	sessions[player] = nil
	if s.Model:GetAttribute("BeingMined") == player.UserId then
		s.Model:SetAttribute("BeingMined", nil)
	end
	local c = player.Character
	if c then
		c:SetAttribute("MineClick", nil)
		c:SetAttribute("MineOre", nil)
		task.delay(0.5, function()
			if sessions[player] == nil and c:GetAttribute("Action") == "Mining" then
				c:SetAttribute("Action", nil)
			end
		end)
	end
	Net.Get("MiningEvent"):FireClient(player, "Ended", { Token = s.Token, Reason = reason })
end

-- Weapons ------------------------------------------------------------------------------------------------

local function grantWeapon(player: Player, data, wid: string, how: string): boolean
	local w = Weapons.List[wid]
	if not w then
		return false
	end
	if data.Weapons[wid] then
		local shards = Mining.DuplicateShards[w.Rarity] or 15
		RewardService.Grant(player, { FossilShards = shards }, "Mining", { TimeOfDay = false, Exact = true, Text = `Duplicate {w.Name}: smashed into Shards` })
		return false
	end
	data.Weapons[wid] = { Tier = 1 }
	DataService.Replicate(player, "Weapons")
	Net.Get("Notify"):FireClient(player, { Kind = "RareDrop", Text = `{string.upper(w.Rarity)} {how}: {w.Name}! It's in your Armory.`, Rarity = w.Rarity })
	Net.Get("Notify"):FireClient(player, { Kind = "Pickup", Items = { { wid, 1 } }, Sub = "It's in your Armory", Text = w.Name })
	if w.Rarity ~= "Rare" then
		Net.Get("Announce"):FireAllClients({
			Icon = "Star",
			Text = `{string.upper(player.DisplayName)} {if how == "FIND" then "DUG UP" else "FORGED"} THE {string.upper(w.Name)}`,
			Subtext = if how == "FIND" then `A {string.lower(w.Rarity)} find in the Deep Mines!` else "At the Pickaxe Stand forge!",
			Color = if w.Rarity == "Mythic" then Color3.fromRGB(255, 70, 180) else Color3.fromRGB(255, 200, 60),
		})
	end
	return true
end

-- The vein -----------------------------------------------------------------------------------------------

local function finish(player: Player, data, s: Session)
	local model = s.Model
	local ore = Mining.Ores[s.Ore]
	sessions[player] = nil
	model:SetAttribute("BeingMined", nil)
	local c = player.Character
	if c then
		c:SetAttribute("MineClick", nil)
		c:SetAttribute("MineOre", nil)
		task.delay(0.6, function()
			if sessions[player] == nil and c:GetAttribute("Action") == "Mining" then
				c:SetAttribute("Action", nil)
			end
		end)
	end
	-- yield: the ore's roll, +1 for a 3x PERFECT combo, +1 more for a flawless vein
	local mat, lo, hi = ore.Drop[1], ore.Drop[2], ore.Drop[3]
	local amount = rng:NextInteger(lo, hi)
	local bonus = {}
	if s.BestCombo >= Mining.ComboBonus then
		amount += 1
		table.insert(bonus, "COMBO +1")
	end
	if s.Perfects == s.Strikes and s.Strikes > 0 then
		amount += 1
		table.insert(bonus, "FLAWLESS +1")
	end
	-- the weapon roll: every weapon this ore can drop, rarest first
	local found = nil
	local chances = Mining.WeaponChances(s.Ore, s.Pick)
	local best = -1
	for wid, chance in chances do
		if rng:NextNumber() < chance then
			local w = Weapons.List[wid]
			local r = w and RARITY_RANK[w.Rarity] or 0
			if r > best then
				found, best = wid, r
			end
		end
	end
	local pos = model.PrimaryPart.Position
	Net.Get("ItemFx"):FireAllClients("OreShatter", pos, { Ore = s.Ore })
	setDepleted(model, true)
	require(Services.LootService).AddMaterials(player, { [mat] = amount }, "Mining")
	local m = miningData(data)
	m.Mined[s.Ore] = (m.Mined[s.Ore] or 0) + 1
	m.Total += 1
	DataService.Replicate(player, "Mining")
	local gotWeapon = false
	if found then
		gotWeapon = grantWeapon(player, data, found, "FIND")
	end
	Net.Get("MiningEvent"):FireClient(player, "Done", {
		Token = s.Token, Ore = s.Ore, Material = mat, Amount = amount, Bonus = bonus,
		Weapon = if gotWeapon then found else nil, Combo = s.BestCombo, Flawless = s.Perfects == s.Strikes,
	})
	if ore.Rarity == "Mythic" or ore.Rarity == "Legendary" then
		Net.Get("Feed"):FireAllClients({ Text = `{player.DisplayName} mined a {string.upper(ore.Name)}!`, Color = ore.Glow })
	end
	MiningService.Mined:Fire(player, s.Ore, amount)
	task.delay(ore.Respawn, function()
		if model.Parent then
			setDepleted(model, false)
		end
	end)
end

local actions = {}

actions.Start = function(player: Player, data, model)
	if typeof(model) ~= "Instance" or not model:IsA("Model") or not CollectionService:HasTag(model, "OreNode") or not model.PrimaryPart then
		return result(false, "That's not an ore vein.")
	end
	local ore = Mining.Ores[model:GetAttribute("OreId")]
	if not ore then
		return result(false, "That's not an ore vein.")
	end
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local root = rootOf(player)
	if not c or not hum or not root or hum.Health <= 0 or c:GetAttribute("IsDino") or c:GetAttribute("Downed") or hum.SeatPart then
		return result(false, "You can't mine right now.")
	end
	if (root.Position - model.PrimaryPart.Position).Magnitude > 16 then
		return result(false, "Get closer to the vein.")
	end
	if model:GetAttribute("Depleted") then
		return result(false, "This vein is mined out. It grows back soon.")
	end
	-- v114: you have to be holding your pickaxe (utility bar)
	if c:GetAttribute("Equipped") ~= "Pickaxe" then
		return result(false, "Take out your PICKAXE first! It's on your utility bar.", { NeedTool = "Pickaxe" })
	end
	local other = model:GetAttribute("BeingMined")
	if other and other ~= player.UserId then
		return result(false, "Someone is already mining this vein.")
	end
	local pickId = currentPick(data)
	local pick = Mining.Pickaxes[pickId]
	if ore.Power > pick.Power then
		-- name the cheapest pick that can do it
		local need = "a better pickaxe"
		for _, id in Mining.PickaxeOrder do
			if Mining.Pickaxes[id].Power >= ore.Power then
				need = `a {Mining.Pickaxes[id].Name}`
				break
			end
		end
		return result(false, `Too hard! {ore.Name} needs {need}. Get one at the Pickaxe Stand.`, { NeedPower = ore.Power })
	end
	if sessions[player] then
		endSession(player)
	end
	nextToken += 1
	local s: Session = {
		Token = nextToken, Model = model, Ore = model:GetAttribute("OreId"), Pick = pickId,
		Hp = ore.Hits, Max = ore.Hits, LastStrike = 0, LastAt = os.clock(),
		Combo = 0, BestCombo = 0, Perfects = 0, Strikes = 0,
	}
	sessions[player] = s
	model:SetAttribute("BeingMined", player.UserId)
	c:SetAttribute("Action", "Mining")
	c:SetAttribute("MineClick", true)
	c:SetAttribute("MineOre", s.Ore)
	c:SetAttribute("MinePick", pickId)
	c:SetAttribute("MineAt", model.PrimaryPart.Position)
	local weapons = {}
	for wid, chance in Mining.WeaponChances(s.Ore, pickId) do
		local w = Weapons.List[wid]
		table.insert(weapons, { Id = wid, Name = w and w.Name or wid, Rarity = w and w.Rarity or "Rare", Chance = chance, Owned = data.Weapons[wid] ~= nil })
	end
	table.sort(weapons, function(a, b)
		return (RARITY_RANK[a.Rarity] or 0) < (RARITY_RANK[b.Rarity] or 0)
	end)
	return result(true, "", {
		Token = s.Token, Ore = s.Ore, Pick = pickId, Hp = s.Hp, Max = s.Max,
		Zone = math.clamp(ore.Zone + pick.Zone, 0.05, 0.4), Speed = ore.Speed, Damage = pick.Damage,
		Pos = model.PrimaryPart.Position, Weapons = weapons,
	})
end

actions.Strike = function(player: Player, data, arg)
	local s = sessions[player]
	if type(arg) ~= "table" or not s or arg.Token ~= s.Token then
		return result(false, "")
	end
	local now = os.clock()
	if now - s.LastStrike < Mining.MinStrikeGap then
		return result(false, "", { Hp = s.Hp, Max = s.Max })
	end
	local root = rootOf(player)
	if not root or (root.Position - s.Model.PrimaryPart.Position).Magnitude > 18 then
		endSession(player, "You walked away from the vein.")
		return result(false, "")
	end
	if player.Character and player.Character:GetAttribute("Equipped") ~= "Pickaxe" then
		endSession(player, "You put your pickaxe away.")
		return result(false, "")
	end
	local quality = if arg.Quality == "Perfect" or arg.Quality == "Good" then arg.Quality else "Miss"
	-- a perfect strike needs the needle to have swung back round at least a little
	if quality == "Perfect" and now - s.LastStrike < 0.42 then
		quality = "Good"
	end
	s.LastStrike = now
	s.LastAt = now
	s.Strikes += 1
	local pick = Mining.Pickaxes[s.Pick]
	local dmg = Mining.Strike[quality] or 0
	if dmg > 0 then
		dmg += pick.Damage
	end
	if quality == "Perfect" then
		s.Perfects += 1
		s.Combo += 1
		s.BestCombo = math.max(s.BestCombo, s.Combo)
	else
		s.Combo = 0
	end
	s.Hp = math.max(0, s.Hp - dmg)
	local c = player.Character
	if c then
		c:SetAttribute("MineSwingAt", workspace:GetServerTimeNow())
		c:SetAttribute("MineQuality", quality)
	end
	Net.Get("ItemFx"):FireAllClients("OreHit", s.Model.PrimaryPart.Position, { Ore = s.Ore, Progress = 1 - s.Hp / s.Max, Quality = quality })
	if s.Hp <= 0 then
		task.delay(0.15, function()
			if sessions[player] == s then
				finish(player, data, s)
			end
		end)
	end
	return result(true, "", { Hp = s.Hp, Max = s.Max, Quality = quality, Combo = s.Combo, Damage = dmg })
end

actions.Stop = function(player: Player)
	endSession(player)
	return result(true, "")
end

-- The Pickaxe Stand ---------------------------------------------------------------------------------------

local STAND_MSG = "Go to a Pickaxe Stand. There is one at the mouth of every cave in the mountains around the map."

local function atStand(player: Player): boolean
	local root = rootOf(player)
	return root ~= nil and Mining.NearStand(root.Position)
end

-- Checks and spends a cost table (materials + Credits). Returns ok, message.
local function pay(player: Player, data, cost: { [string]: number }, reason: string): (boolean, string?)
	data.Materials = data.Materials or {}
	local lacking = {}
	local credits = 0
	for id, n in cost do
		if id == "Credits" then
			credits = n
		elseif (data.Materials[id] or 0) < n then
			local m = Loot.Materials[id]
			table.insert(lacking, `{n - (data.Materials[id] or 0)} {m and m.Name or id}`)
		end
	end
	if #lacking > 0 then
		return false, "Missing: " .. table.concat(lacking, ", ")
	end
	if (data.Currencies.Credits or 0) < credits then
		return false, "Not enough Credits."
	end
	if credits > 0 and not DataService.SpendCurrency(player, "Credits", credits, reason) then
		return false, "Not enough Credits."
	end
	for id, n in cost do
		if id ~= "Credits" then
			data.Materials[id] -= n
		end
	end
	DataService.Replicate(player, "Materials")
	return true
end

actions.Buy = function(player: Player, data, pickId)
	local pick = type(pickId) == "string" and Mining.Pickaxes[pickId]
	if not pick or pick.Buy == nil then
		return result(false, "You can't buy that pickaxe. Craft it instead!")
	end
	if not atStand(player) then
		return result(false, STAND_MSG)
	end
	local m = miningData(data)
	if m.Pickaxes[pickId] or pickId == "StonePick" then
		m.Pickaxes[pickId] = true
		m.Pickaxe = pickId
		DataService.Replicate(player, "Mining")
		return result(true, `{pick.Name} equipped.`)
	end
	if pick.Buy > 0 and not DataService.SpendCurrency(player, "Credits", pick.Buy, "Pickaxe:" .. pickId) then
		return result(false, "Not enough Credits.")
	end
	m.Pickaxes[pickId] = true
	m.Pickaxe = pickId
	DataService.Replicate(player, "Mining")
	Net.Get("ItemFx"):FireClient(player, "Crafted", Vector3.zero, { Id = pickId })
	return result(true, `You got the {pick.Name}! Head down into the mines.`)
end

actions.Craft = function(player: Player, data, pickId)
	local pick = type(pickId) == "string" and Mining.Pickaxes[pickId]
	if not pick or not pick.Cost then
		return result(false, "Unknown pickaxe.")
	end
	if not atStand(player) then
		return result(false, STAND_MSG)
	end
	local m = miningData(data)
	if m.Pickaxes[pickId] then
		return result(false, "You already have it.")
	end
	local ok, msg = pay(player, data, pick.Cost, "Pickaxe:" .. pickId)
	if not ok then
		return result(false, msg or "Can't craft that.")
	end
	m.Pickaxes[pickId] = true
	m.Pickaxe = pickId
	DataService.Replicate(player, "Mining")
	Net.Get("ItemFx"):FireClient(player, "Crafted", Vector3.zero, { Id = pickId })
	return result(true, `{pick.Name} forged and equipped!`)
end

actions.Equip = function(player: Player, data, pickId)
	local m = miningData(data)
	if type(pickId) ~= "string" or not Mining.Pickaxes[pickId] or not (m.Pickaxes[pickId] or pickId == "StonePick") then
		return result(false, "You don't have that pickaxe.")
	end
	m.Pickaxe = pickId
	DataService.Replicate(player, "Mining")
	return result(true, `{Mining.Pickaxes[pickId].Name} equipped.`)
end

actions.Forge = function(player: Player, data, wid)
	local cost = type(wid) == "string" and Mining.WeaponRecipes[wid]
	if not cost then
		return result(false, "Unknown weapon.")
	end
	if not atStand(player) then
		return result(false, STAND_MSG)
	end
	if data.Weapons[wid] then
		return result(false, "You already own it.")
	end
	local ok, msg = pay(player, data, cost, "Forge:" .. wid)
	if not ok then
		return result(false, msg or "Can't forge that.")
	end
	grantWeapon(player, data, wid, "FORGED")
	Net.Get("ItemFx"):FireClient(player, "Crafted", Vector3.zero, { Id = wid })
	return result(true, `{Weapons.List[wid].Name} forged!`)
end

actions.Kit = function(player: Player, data, index)
	local kit = type(index) == "number" and Mining.Kits[index]
	local item = kit and require(Shared.Config.Consumables)[kit.Id]
	if not kit or not item then
		return result(false, "Unknown kit.")
	end
	if not atStand(player) then
		return result(false, STAND_MSG)
	end
	data.Consumables = data.Consumables or {}
	local have = data.Consumables[kit.Id] or 0
	local room = (item.MaxStack or 99) - have
	if room <= 0 then
		return result(false, `Your {item.Name} pouch is full ({have}/{item.MaxStack}).`)
	end
	local ok, msg = pay(player, data, kit.Cost, "Kit:" .. kit.Id)
	if not ok then
		return result(false, msg or "Can't make that.")
	end
	local give = math.min(kit.Gives or 1, room)
	data.Consumables[kit.Id] = have + give
	DataService.Replicate(player, "Consumables")
	Net.Get("ItemFx"):FireClient(player, "Crafted", Vector3.zero, { Id = kit.Id })
	return result(true, `Made {give} {item.Name}!`)
end

-- sell price of a mining material (the price of the ore it comes from)
local PRICE = {}
for _, ore in Mining.Ores do
	PRICE[ore.Drop[1]] = ore.Price
end
MiningService.Price = PRICE

actions.Sell = function(player: Player, data, which)
	if not atStand(player) then
		return result(false, STAND_MSG)
	end
	data.Materials = data.Materials or {}
	local total, count = 0, 0
	for id, price in PRICE do
		local n = data.Materials[id] or 0
		if n > 0 and which == id then
			total += price * n
			count += n
			data.Materials[id] = 0
		end
	end
	if count == 0 then
		return result(false, "Nothing to sell.")
	end
	DataService.Replicate(player, "Materials")
	RewardService.Grant(player, { Credits = total }, "OreSold", { TimeOfDay = false, Text = `Sold {count} ore` })
	return result(true, `Sold {count} for {total} Credits!`)
end

-- Ticking --------------------------------------------------------------------------------------------------

local function tick()
	local now = os.clock()
	for player, s in sessions do
		local c = player.Character
		local root = rootOf(player)
		local hum = c and c:FindFirstChildOfClass("Humanoid")
		if not c or not root or not hum or hum.Health <= 0 or c:GetAttribute("IsDino") or c:GetAttribute("Downed") or hum.SeatPart then
			endSession(player)
		elseif c:GetAttribute("Action") ~= "Mining" then
			endSession(player)
		elseif (root.Position - s.Model.PrimaryPart.Position).Magnitude > 20 then
			endSession(player, "You walked away from the vein.")
		elseif now - s.LastAt > Mining.SessionTime then
			endSession(player, "You stopped mining.")
		end
	end
end

function MiningService.Init()
	Net.OnServerInvoke("Mining", 12, 24, function(player, action, arg)
		local handler = type(action) == "string" and actions[action]
		local data = DataService.GetData(player)
		if not handler or not data then
			return result(false, "Unavailable.")
		end
		return handler(player, data, arg)
	end)
	RunService.Heartbeat:Connect(tick)
	Players.PlayerRemoving:Connect(function(player)
		local s = sessions[player]
		sessions[player] = nil
		if s then
			s.Model:SetAttribute("BeingMined", nil)
		end
	end)
	-- Crystalback Geodons shed the gems off their backs when they fall
	require(Services.HuntService).Killed:Connect(function(player, species)
		if species ~= "CrystalbackGeodon" or not player then
			return
		end
		local roll = math.random()
		local gains = { IronOre = math.random(2, 4), JadeShard = math.random(1, 3) }
		if roll < 0.6 then
			gains.Sapphire = math.random(1, 2)
		end
		if roll < 0.3 then
			gains.Amethyst = 1
		end
		if roll < 0.08 then
			gains.Sunstone = 1
		end
		require(Services.LootService).AddMaterials(player, gains, "Geodon")
	end)
	-- the ore veins' prompts open the minigame on the client (MiningUI); hide them while mined out
	for _, m in CollectionService:GetTagged("OreNode") do
		if m:GetAttribute("Depleted") then
			setDepleted(m, false)
		end
	end
end

-- Admin / debug: give a pickaxe (and equip it).
function MiningService.GivePickaxe(player: Player, pickId: string): boolean
	local data = DataService.GetData(player)
	if not data or not Mining.Pickaxes[pickId] then
		return false
	end
	local m = miningData(data)
	m.Pickaxes[pickId] = true
	m.Pickaxe = pickId
	DataService.Replicate(player, "Mining")
	return true
end

return MiningService
