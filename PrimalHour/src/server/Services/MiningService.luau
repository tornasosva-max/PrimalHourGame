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
MiningService.Perfect = Signal.new() -- (player) v116: a PERFECT strike (quests)
MiningService.GuardianBeaten = Signal.new() -- (player, caveId) v116 (quests)

-- v116 Crystal Bloom: the cave that's blooming right now (ReplicatedStorage attributes, so clients see it)
function MiningService.Blooming(caveId: string?): boolean
	return caveId ~= nil and ReplicatedStorage:GetAttribute("BloomCave") == caveId
		and workspace:GetServerTimeNow() < (ReplicatedStorage:GetAttribute("BloomUntil") or 0)
end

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
	-- v115
	m.Found = m.Found or {}
	m.Pouch = m.Pouch or {}
	m.PouchLvl = m.PouchLvl or 1
	m.Lamp = m.Lamp or 1
	m.Trophies = m.Trophies or {}
	if m.AutoSell == nil then
		m.AutoSell = false
	end
	-- v116
	m.Explored = m.Explored or {} -- [caveId] = "0"/"1" per maze cell (the cave map remembers)
	m.Lift = m.Lift or {} -- [caveId] = true once you've reached the Elder's chamber
	return m
end

-- v116: a pet out with you carries some ore too (Mining.PetPouch extra slots)
local function hasPet(player: Player?): boolean
	if not player then
		return false
	end
	for _, d in require(Services.DinoService).All() do
		if d.Owner == player and not d.Dead then
			return true
		end
	end
	return false
end

-- v115 Ore Pouch ------------------------------------------------------------------------------------------
local function pouchCount(m): number
	local n = 0
	for _, v in m.Pouch do
		n += v
	end
	return n
end

local function pouchCap(m, player: Player?): number
	local p = Mining.Pouches[m.PouchLvl] or Mining.Pouches[1]
	return p.Cap + (if hasPet(player) then Mining.PetPouch else 0)
end

-- v115 Strike streak (PERFECTs in a row, across veins) ----------------------------------------------------
local streaks: { [Player]: { N: number, At: number } } = {}
local function streakBonus(n: number): number
	return math.min(math.floor(n / Mining.StreakStep), Mining.StreakMax)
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
	local st = streaks[player]
	local extra = st and streakBonus(st.N) or 0
	if extra > 0 then
		amount += extra
		table.insert(bonus, `STREAK +{extra}`)
	end
	-- v116 Crystal Bloom: +1 ore in the blooming cave
	local blooming = MiningService.Blooming(model:GetAttribute("Cave"))
	if blooming then
		amount += Mining.Bloom.Bonus
		table.insert(bonus, `BLOOM +{Mining.Bloom.Bonus}`)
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
	-- v115: into the ore pouch (empty it at any Pickaxe Stand)
	local m = miningData(data)
	local room = math.max(0, pouchCap(m, player) - pouchCount(m))
	local kept = math.min(amount, room)
	if kept > 0 then
		m.Pouch[mat] = (m.Pouch[mat] or 0) + kept
	end
	if kept < amount then
		table.insert(bonus, "POUCH FULL")
	end
	m.Mined[s.Ore] = (m.Mined[s.Ore] or 0) + 1
	m.Total += 1
	DataService.Replicate(player, "Mining")
	local gotWeapon = false
	if found then
		gotWeapon = grantWeapon(player, data, found, "FIND")
	end
	Net.Get("MiningEvent"):FireClient(player, "Done", {
		Token = s.Token, Ore = s.Ore, Material = mat, Amount = kept, Bonus = bonus,
		Pouch = pouchCount(m), PouchCap = pouchCap(m, player),
		Weapon = if gotWeapon then found else nil, Combo = s.BestCombo, Flawless = s.Perfects == s.Strikes,
	})
	-- v117: the "dig out" pose (PlayerPoseController): pick raised high over the broken vein
	if player.Character then
		player.Character:SetAttribute("CheerKind", "Break")
		player.Character:SetAttribute("CheerAt", workspace:GetServerTimeNow())
	end
	if ore.Rarity == "Mythic" or ore.Rarity == "Legendary" then
		Net.Get("Feed"):FireAllClients({ Text = `{player.DisplayName} mined a {string.upper(ore.Name)}!`, Color = ore.Glow })
	end
	MiningService.Mined:Fire(player, s.Ore, amount)
	task.delay(if blooming then ore.Respawn * Mining.Bloom.Regrow else ore.Respawn, function()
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
	local mm = miningData(data)
	if pouchCount(mm) >= pouchCap(mm, player) then
		return result(false, "Your ore pouch is full! Walk back to a Pickaxe Stand to empty it.", { PouchFull = true })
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
		Pouch = pouchCount(mm), PouchCap = pouchCap(mm, player),
		Streak = if streaks[player] and os.clock() - streaks[player].At <= Mining.StreakTimeout then streaks[player].N else 0,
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
	local st = streaks[player]
	if not st or now - st.At > Mining.StreakTimeout then
		st = { N = 0, At = now }
		streaks[player] = st
	end
	st.At = now
	if quality == "Perfect" then
		s.Perfects += 1
		s.Combo += 1
		s.BestCombo = math.max(s.BestCombo, s.Combo)
		st.N += 1
		MiningService.Perfect:Fire(player)
	else
		s.Combo = 0
		st.N = 0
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
	return result(true, "", { Hp = s.Hp, Max = s.Max, Quality = quality, Combo = s.Combo, Damage = dmg, Streak = st.N, StreakBonus = streakBonus(st.N) })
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

-- v115: pouch, headlamp and auto-sell upgrades at the stand ------------------------------------------------

actions.UpgradePouch = function(player: Player, data)
	if not atStand(player) then
		return result(false, STAND_MSG)
	end
	local m = miningData(data)
	local nxt = Mining.Pouches[m.PouchLvl + 1]
	if not nxt then
		return result(false, "Your pouch is already the biggest there is!")
	end
	local ok, msg = pay(player, data, nxt.Cost, "Pouch")
	if not ok then
		return result(false, msg or "Can't afford that.")
	end
	m.PouchLvl += 1
	DataService.Replicate(player, "Mining")
	Net.Get("ItemFx"):FireClient(player, "Crafted", Vector3.zero, { Id = "Pouch" })
	return result(true, `{nxt.Name}! You can carry {nxt.Cap} ore now.`)
end

actions.UpgradeLamp = function(player: Player, data)
	if not atStand(player) then
		return result(false, STAND_MSG)
	end
	local m = miningData(data)
	local nxt = Mining.Headlamps[m.Lamp + 1]
	if not nxt then
		return result(false, "Your headlamp is already the brightest there is!")
	end
	local ok, msg = pay(player, data, nxt.Cost, "Headlamp")
	if not ok then
		return result(false, msg or "Can't afford that.")
	end
	m.Lamp += 1
	DataService.Replicate(player, "Mining")
	if player.Character then
		player.Character:SetAttribute("Headlamp", m.Lamp)
	end
	Net.Get("ItemFx"):FireClient(player, "Crafted", Vector3.zero, { Id = "Headlamp" })
	return result(true, `{nxt.Name} fitted! The caves just got brighter.`)
end

actions.AutoSell = function(player: Player, data, on)
	local m = miningData(data)
	m.AutoSell = on == true
	DataService.Replicate(player, "Mining")
	return result(true, if m.AutoSell then "Auto-sell ON: Ironstone and Jade sell when you empty your pouch." else "Auto-sell OFF.")
end

-- Empty the pouch into your materials (auto-selling the common ore if you turned that on).
local function deposit(player: Player, data)
	local m = miningData(data)
	if not next(m.Pouch) then
		return
	end
	local keep, sold, credits = {}, 0, 0
	for id, n in m.Pouch do
		if n > 0 then
			if m.AutoSell and Mining.AutoSellIds[id] and PRICE[id] then
				sold += n
				credits += PRICE[id] * n
			else
				keep[id] = n
			end
		end
	end
	m.Pouch = {}
	DataService.Replicate(player, "Mining")
	if next(keep) then
		require(Services.LootService).AddMaterials(player, keep, "Mining")
	end
	if credits > 0 then
		RewardService.Grant(player, { Credits = credits }, "OreSold", { TimeOfDay = false, Text = `Auto-sold {sold} ore` })
	end
	Net.Get("MiningEvent"):FireClient(player, "Deposited", { Sold = sold, Credits = credits })
end

-- v115 Cave guardians: an Elder lives in the deepest chamber of every cave -----------------------------------
local guardians: { [string]: Model } = {}
local guardianBack: { [string]: number } = {}

local function lairOf(cave): Vector3
	local folder = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Mines")
	local f = folder and folder:FindFirstChild(cave.Id)
	local at = f and f:GetAttribute("LairCenter")
	if typeof(at) == "Vector3" then
		return at
	end
	return cave.Base + cave.InDir * (cave.Depth - Mining.Cell / 2)
end

local function spawnGuardian(cave)
	local g = cave.Guardian
	local DinoService = require(Services.DinoService)
	local def = require(Shared.Config.Dinos).List[g.Species]
	if not def then
		return
	end
	local model = DinoService.Spawn(g.Species, lairOf(cave) + Vector3.new(0, 2, 0), { Size = def.Size * g.Scale })
	if not model then
		return
	end
	guardians[cave.Id] = model
	model:SetAttribute("Guardian", cave.Id)
	model:SetAttribute("DisplayName", g.Name)
	model:SetAttribute("Health", g.Health)
	model:SetAttribute("MaxHealth", g.Health)
	model:SetAttribute("Level", 40 + cave.Tier * 5)
	model:SetAttribute("Size", def.Size * g.Scale)
	model:SetAttribute("SedationResist", 1)
	if def.Size * g.Scale >= 12 then
		model:SetAttribute("ShakeSize", def.Size * g.Scale)
		CollectionService:AddTag(model, "BigFootsteps")
	end
end

local function lairRadius(cave): number
	local folder = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Mines")
	local f = folder and folder:FindFirstChild(cave.Id)
	return (f and f:GetAttribute("LairRadius")) or 30
end

local function playersIn(cave): number
	local n = 0
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root and Mining.CaveAt(root.Position) == cave then
			n += 1
		end
	end
	return n
end

local function guardianLoop()
	while true do
		task.wait(2)
		for _, cave in Mining.Caves do
			local g = guardians[cave.Id]
			local alive = g ~= nil and g.Parent ~= nil and (g:GetAttribute("Health") or 0) > 0
			local here = playersIn(cave)
			if not alive and cave.Guardian and os.clock() >= (guardianBack[cave.Id] or 0) then
				-- only wake it up when someone is in its cave
				if here > 0 then
					spawnGuardian(cave)
				end
			elseif alive and g then
				-- v116: tougher with more Rangers in the cave (never drops below what's already been dealt)
				local want = cave.Guardian.Health * (1 + Mining.GuardianPerPlayer * math.max(0, here - 1))
				local max = g:GetAttribute("MaxHealth") or want
				if want > max then
					local hp = g:GetAttribute("Health") or max
					g:SetAttribute("MaxHealth", want)
					g:SetAttribute("Health", hp + (want - max))
				end
				-- v116 leash: dragged too far from its chamber, it stomps back home and heals up
				local d = require(Services.DinoService).Get(g)
				local lair = lairOf(cave)
				if d and d.Root and (d.Root.Position - lair).Magnitude > lairRadius(cave) + Mining.GuardianLeash then
					local back = lair + Vector3.new(0, (g:GetAttribute("HipHeight") or 3) + 1, 0)
					d.Target = nil
					d.State = "Wander"
					d.Goal = nil
					d.StateSince = os.clock()
					if d.Align then
						d.Align.Position = back
					end
					g:PivotTo(CFrame.new(back) * d.Root.CFrame.Rotation)
					g:SetAttribute("Health", g:GetAttribute("MaxHealth"))
					g:SetAttribute("RoarAt", workspace:GetServerTimeNow())
				end
			end
		end
	end
end

-- v117: the first time a Ranger steps into an Elder's lair, every client plays its entrance
-- (ElderFx: camera, roar, name card). The Elder holds still for it instead of biting them mid-scene.
local lairSeen: { [Model]: { [Player]: boolean } } = {}
local function lairEntryLoop()
	while true do
		task.wait(0.25)
		for _, cave in Mining.Caves do
			local g = guardians[cave.Id]
			if g and g.Parent and (g:GetAttribute("Health") or 0) > 0 then
				local seen = lairSeen[g]
				if not seen then
					seen = {}
					lairSeen[g] = seen
					g.Destroying:Once(function()
						lairSeen[g] = nil
					end)
				end
				local center, radius = lairOf(cave), lairRadius(cave)
				for _, player in Players:GetPlayers() do
					local r = rootOf(player)
					if r and not seen[player] then
						local flat = Vector3.new(r.Position.X - center.X, 0, r.Position.Z - center.Z).Magnitude
						if flat < radius * 0.95 and math.abs(r.Position.Y - center.Y) < 30 then
							seen[player] = true
							local untilT = workspace:GetServerTimeNow() + 3.6
							g:SetAttribute("WakingUntil", untilT)
							-- v118: the player can't steer during the shot, so nothing gets a free bite:
							-- they're untouchable and every dino chasing them nearby freezes too
							-- (+0.6 s so they get a moment to react once the camera comes back)
							if player.Character then
								player.Character:SetAttribute("SafeUntil", untilT + 0.6)
							end
							for _, m in CollectionService:GetTagged("Dino") do
								local mr = m:IsA("Model") and m.PrimaryPart
								if mr and m ~= g and (mr.Position - r.Position).Magnitude < 160 then
									m:SetAttribute("WakingUntil", untilT + 0.6)
								end
							end
						end
					end
				end
			end
		end
	end
end

local function onGuardianKilled(target: Model)
	local caveId = target:GetAttribute("Guardian")
	local cave = caveId and Mining.CaveById[caveId]
	if not cave or target:GetAttribute("GuardianPaid") then
		return
	end
	target:SetAttribute("GuardianPaid", true)
	guardians[caveId] = nil
	guardianBack[caveId] = os.clock() + Mining.GuardianRespawn
	local g = cave.Guardian
	local winners = {}
	for player, dealt in require(Services.DamageService).GetShares(target) do
		local data = player.Parent and DataService.GetData(player)
		if data and dealt > 0 then
			table.insert(winners, player.DisplayName)
			local m = miningData(data)
			m.Trophies[caveId] = (m.Trophies[caveId] or 0) + 1
			DataService.Replicate(player, "Mining")
			RewardService.Grant(player, { Credits = g.Credits }, "Guardian", { TimeOfDay = false, Text = string.upper(g.Name) })
			require(Services.LootService).AddMaterials(player, g.Ore, "Guardian")
			Net.Get("MiningEvent"):FireClient(player, "Trophy", { Cave = caveId, Name = g.Name, Trophy = g.Trophy, Count = m.Trophies[caveId], Credits = g.Credits })
			MiningService.GuardianBeaten:Fire(player, caveId)
			MiningService.RefreshBadge(player)
			if player.Character then -- v117: both arms up (PlayerPoseController)
				player.Character:SetAttribute("CheerKind", "Trophy")
				player.Character:SetAttribute("CheerAt", workspace:GetServerTimeNow())
			end
		end
	end
	if #winners > 0 then
		Net.Get("Announce"):FireAllClients({
			Icon = "Star",
			Text = `{string.upper(g.Name)} DEFEATED`,
			Subtext = `{table.concat(winners, ", ")} won the {g.Trophy} in {cave.Name}!`,
			Color = cave.Crystal,
		})
	end
end

-- v116 Deep Lift: reach the Elder's chamber once, then ride straight down from the stand --------------------
local liftSpots: { [string]: Vector3 } = {}

local function caveFolder(caveId: string): Instance?
	local mines = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Mines")
	return mines and mines:FindFirstChild(caveId)
end

local function cellCenter(cave, i: number, j: number): Vector3
	return cave.Base + cave.Right * ((i - 0.5) * Mining.Cell - cave.HalfW) + cave.InDir * ((j - 0.5) * Mining.Cell)
end

-- the nearest plain tunnel cell just outside the Elder's chamber
local function computeLift(cave): Vector3?
	local f = caveFolder(cave.Id)
	local map = f and f:GetAttribute("Map")
	if type(map) ~= "string" then
		return nil
	end
	local lair, radius = lairOf(cave), lairRadius(cave)
	local best, bestD = nil, math.huge
	local j = 0
	for line in string.gmatch(map, "[^/]+") do
		j += 1
		for i = 1, #line do
			local bits = tonumber(string.sub(line, i, i), 16) or 0
			if bit32.band(bits, 4) == 0 then
				local c = cellCenter(cave, i, j)
				local d = (Vector3.new(c.X, 0, c.Z) - Vector3.new(lair.X, 0, lair.Z)).Magnitude
				if d >= radius + 12 and d < bestD then
					best, bestD = c, d
				end
			end
		end
	end
	if not best then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain, f :: Instance }
	local hit = workspace:Raycast(Vector3.new(best.X, cave.Floor + 20, best.Z), Vector3.new(0, -60, 0), params)
	return Vector3.new(best.X, if hit then hit.Position.Y else cave.Floor, best.Z)
end

local function standOf(caveId: string): Model?
	local f = caveFolder(caveId)
	local s = f and f:FindFirstChild("PickaxeStand")
	return if s and s:IsA("Model") and s.PrimaryPart then s else nil
end

local function buildLift(cave, spot: Vector3)
	local f = caveFolder(cave.Id)
	if not f or f:FindFirstChild("DeepLift") then
		return
	end
	local m = Instance.new("Model")
	m.Name = "DeepLift"
	local function part(name, size, cf, color, mat, shape)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = mat
		if shape then
			p.Shape = shape
		end
		p.TopSurface = Enum.SurfaceType.Smooth
		p.Parent = m
		return p
	end
	local base = part("Platform", Vector3.new(1, 12, 12), CFrame.new(spot + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(70, 66, 64), Enum.Material.DiamondPlate, Enum.PartType.Cylinder)
	local ring = part("Ring", Vector3.new(0.3, 12.6, 12.6), CFrame.new(spot + Vector3.new(0, 1.05, 0)) * CFrame.Angles(0, 0, math.rad(90)), cave.Crystal, Enum.Material.Neon, Enum.PartType.Cylinder)
	ring.CanCollide = false
	ring.Transparency = 0.3
	for k = 0, 3 do
		local a = k * math.pi / 2 + math.pi / 4
		part("Post", Vector3.new(0.8, 12, 0.8), CFrame.new(spot + Vector3.new(math.cos(a) * 5.2, 6.5, math.sin(a) * 5.2)), Color3.fromRGB(150, 110, 70), Enum.Material.Wood)
	end
	local top = part("Top", Vector3.new(12, 0.8, 12), CFrame.new(spot + Vector3.new(0, 12.6, 0)), Color3.fromRGB(120, 85, 55), Enum.Material.Wood)
	top.CanCollide = false
	local light = Instance.new("PointLight")
	light.Color = cave.Crystal
	light.Range = 18
	light.Brightness = 1.2
	light.Parent = ring
	m.PrimaryPart = base
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "DeepLift"
	prompt.ActionText = "Ride up to the surface"
	prompt.ObjectText = "Deep Lift"
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = base
	prompt.Triggered:Connect(function(player)
		local stand = standOf(cave.Id)
		local c = player.Character
		if stand and c and not c:GetAttribute("IsDino") then
			if sessions[player] then
				endSession(player)
			end
			c:PivotTo(stand.PrimaryPart.CFrame * CFrame.new(0, 3, -8))
			Net.Get("ItemFx"):FireClient(player, "Crafted", Vector3.zero, { Id = "Lift" })
		end
	end)
	m.Parent = f
end

actions.Lift = function(player: Player, data)
	local root = rootOf(player)
	if not root or not atStand(player) then
		return result(false, STAND_MSG)
	end
	-- the cave whose stand you're at
	local caveId, best = nil, math.huge
	for _, cave in Mining.Caves do
		local s = standOf(cave.Id)
		local d = s and (s.PrimaryPart.Position - root.Position).Magnitude or math.huge
		if d < best then
			caveId, best = cave.Id, d
		end
	end
	local cave = caveId and Mining.CaveById[caveId]
	local m = miningData(data)
	if not cave then
		return result(false, "No lift here.")
	end
	if not m.Lift[cave.Id] then
		return result(false, `Reach the Elder's chamber in {cave.Name} once (★ on your cave map) to unlock its Deep Lift.`)
	end
	local spot = liftSpots[cave.Id]
	if not spot or player.Character:GetAttribute("IsDino") then
		return result(false, "The lift isn't working right now.")
	end
	if sessions[player] then
		endSession(player)
	end
	player.Character:PivotTo(CFrame.new(spot + Vector3.new(0, 4, 0)) * CFrame.Angles(0, math.atan2(cave.InDir.X, cave.InDir.Z) + math.pi, 0))
	return result(true, `Down you go! The Deep Lift will bring you back up.`)
end

-- v116 trophy badge over your head (everyone sees it) ---------------------------------------------------------
function MiningService.RefreshBadge(player: Player)
	local data = DataService.GetData(player)
	local c = player.Character
	local head = c and c:FindFirstChild("Head")
	if not data or not head then
		return
	end
	local n = 0
	for _, v in miningData(data).Trophies do
		n += v
	end
	player:SetAttribute("Trophies", n)
	local old = head:FindFirstChild("PH_TrophyBadge")
	if n <= 0 then
		if old then
			old:Destroy()
		end
		return
	end
	local gui = old or Instance.new("BillboardGui")
	gui.Name = "PH_TrophyBadge"
	gui.Size = UDim2.fromOffset(160, 22)
	gui.StudsOffset = Vector3.new(0, 3.4, 0)
	gui.MaxDistance = 70
	gui.LightInfluence = 0
	local label = gui:FindFirstChild("Text") or Instance.new("TextLabel")
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 215, 90)
	label.TextStrokeTransparency = 0.2
	label.Text = `★ {n} ELDER TROPH{if n == 1 then "Y" else "IES"}`
	label.Parent = gui
	gui.Parent = head
end

-- v116 the cave map remembers: explored cells saved per cave -----------------------------------------------
local function markExplored(player: Player, m, cave, pos: Vector3): boolean
	local cells = cave.Cols * cave.Rows
	local s = m.Explored[cave.Id]
	if type(s) ~= "string" or #s ~= cells then
		s = string.rep("0", cells)
	end
	local d = pos - cave.Base
	local ci = math.floor((d:Dot(cave.Right) + cave.HalfW) / Mining.Cell) + 1
	local cj = math.floor(d:Dot(cave.InDir) / Mining.Cell) + 1
	local bytes = { string.byte(s, 1, -1) }
	local changed = false
	for dj = -1, 1 do
		for di = -1, 1 do
			local i, j = ci + di, cj + dj
			if i >= 1 and i <= cave.Cols and j >= 1 and j <= cave.Rows then
				local idx = (j - 1) * cave.Cols + i
				if bytes[idx] ~= 49 then
					bytes[idx] = 49
					changed = true
				end
			end
		end
	end
	if changed then
		m.Explored[cave.Id] = string.char(table.unpack(bytes))
	elseif m.Explored[cave.Id] ~= s then
		m.Explored[cave.Id] = s
	end
	return changed
end

-- v116 Crystal Bloom: every so often one cave's ore blooms (faster regrowth + bonus ore) ---------------------
local function bloomLoop()
	while true do
		task.wait(math.random(Mining.Bloom.Every[1], Mining.Bloom.Every[2]))
		local cave = Mining.Caves[math.random(1, #Mining.Caves)]
		MiningService.StartBloom(cave.Id)
		task.wait(Mining.Bloom.Duration)
	end
end

function MiningService.StartBloom(caveId: string)
	local cave = Mining.CaveById[caveId]
	if not cave then
		return
	end
	local untilT = workspace:GetServerTimeNow() + Mining.Bloom.Duration
	ReplicatedStorage:SetAttribute("BloomCave", caveId)
	ReplicatedStorage:SetAttribute("BloomUntil", untilT)
	for _, m in CollectionService:GetTagged("OreNode") do
		if m:GetAttribute("Cave") == caveId and m:GetAttribute("Depleted") then
			setDepleted(m, false)
		end
	end
	Net.Get("Announce"):FireAllClients({
		Icon = "Star",
		Text = `CRYSTAL BLOOM: {cave.Name}`,
		Subtext = `Ore is bursting out of the walls for {math.floor(Mining.Bloom.Duration / 60)} minutes: +{Mining.Bloom.Bonus} ore per vein and fast regrowth!`,
		Color = cave.Crystal,
	})
	Net.Get("Feed"):FireAllClients({ Text = `CRYSTAL BLOOM in {cave.Name}!`, Color = cave.Crystal })
	task.delay(Mining.Bloom.Duration, function()
		if ReplicatedStorage:GetAttribute("BloomUntil") == untilT then
			ReplicatedStorage:SetAttribute("BloomCave", nil)
			ReplicatedStorage:SetAttribute("BloomUntil", nil)
		end
	end)
end

-- v116 Hall of Elders at the outpost: one pedestal per cave Elder; your own trophies light up (CaveController)
local function buildHall()
	local outpost = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Outpost")
	if not outpost or outpost:FindFirstChild("HallOfElders") then
		return
	end
	local hall = Instance.new("Model")
	hall.Name = "HallOfElders"
	local c = Mining.Hall.Center
	local stone = Color3.fromRGB(120, 112, 104)
	local function part(name, size, cf, color, mat)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = mat
		p.TopSurface = Enum.SurfaceType.Smooth
		p.Parent = hall
		return p
	end
	local base = part("Base", Vector3.new(32, 1, 13), CFrame.new(c + Vector3.new(0, 0.5, 0)), Color3.fromRGB(90, 84, 80), Enum.Material.Slate)
	hall.PrimaryPart = base
	local back = part("Back", Vector3.new(32, 9, 1.2), CFrame.new(c + Vector3.new(0, 5, 6)), Color3.fromRGB(70, 62, 58), Enum.Material.Cobblestone)
	local sign = Instance.new("SurfaceGui")
	sign.Face = Enum.NormalId.Front
	sign.CanvasSize = Vector2.new(880, 180)
	sign.LightInfluence = 0
	sign.Parent = back
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, 0, 0, 60)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(255, 215, 90)
	t.TextStrokeTransparency = 0.3
	t.Text = "HALL OF ELDERS"
	t.Parent = sign
	local n = #Mining.Caves
	for i, cave in Mining.Caves do
		local x = (i - (n + 1) / 2) * 5
		local ped = part("Pedestal", Vector3.new(3.4, 3.4, 3.4), CFrame.new(c + Vector3.new(x, 2.7, 0)), stone, Enum.Material.Marble)
		ped:SetAttribute("Cave", cave.Id)
		local gem = part("Trophy", Vector3.new(1.8, 2.6, 1.8), CFrame.new(c + Vector3.new(x, 6, 0)) * CFrame.Angles(0, math.rad(45), 0), Color3.fromRGB(60, 58, 60), Enum.Material.Glass)
		gem.CanCollide = false
		gem.Transparency = 0.5
		gem:SetAttribute("Cave", cave.Id)
		CollectionService:AddTag(gem, "EldersTrophy")
		local plate = Instance.new("SurfaceGui")
		plate.Face = Enum.NormalId.Front
		plate.CanvasSize = Vector2.new(200, 200)
		plate.LightInfluence = 0
		plate.Parent = ped
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, 1)
		l.Font = Enum.Font.FredokaOne
		l.TextScaled = true
		l.TextWrapped = true
		l.TextColor3 = cave.Crystal:Lerp(Color3.new(1, 1, 1), 0.3)
		l.Text = `{string.upper(cave.Guardian.Trophy)}\n{cave.Name}`
		l.Parent = plate
	end
	-- v117: a grand front: two carved columns and a lintel with a crystal keystone (an archway over
	-- the whole hall), banners on the back wall between the trophies, and torches on the columns
	local dark = Color3.fromRGB(70, 62, 58)
	for _, sx in { -1, 1 } do
		local x = sx * 15.4
		part("Column", Vector3.new(2.4, 12, 2.4), CFrame.new(c + Vector3.new(x, 7, -5.6)), stone, Enum.Material.Marble)
		part("ColumnFoot", Vector3.new(3.2, 1, 3.2), CFrame.new(c + Vector3.new(x, 1.5, -5.6)), dark, Enum.Material.Slate)
		part("ColumnCap", Vector3.new(3.2, 1, 3.2), CFrame.new(c + Vector3.new(x, 13.4, -5.6)), dark, Enum.Material.Slate)
		part("BackPillar", Vector3.new(2.4, 12, 2.4), CFrame.new(c + Vector3.new(x, 7, 6)), stone, Enum.Material.Marble)
		-- torch on the inner face of the column
		local bracket = part("TorchBracket", Vector3.new(0.4, 0.4, 1.6), CFrame.new(c + Vector3.new(x - sx * 1.5, 8, -5.6)), Color3.fromRGB(60, 60, 64), Enum.Material.Metal)
		bracket.CanCollide = false
		local stick = part("Torch", Vector3.new(0.5, 2, 0.5), CFrame.new(c + Vector3.new(x - sx * 2, 8.8, -5.6)), Color3.fromRGB(105, 72, 45), Enum.Material.Wood)
		stick.CanCollide = false
		local flame = part("TorchFlame", Vector3.new(0.8, 1, 0.8), CFrame.new(c + Vector3.new(x - sx * 2, 10.2, -5.6)), Color3.fromRGB(255, 170, 60), Enum.Material.Neon)
		flame.CanCollide = false
		flame.Transparency = 0.2
		local fire = Instance.new("Fire")
		fire.Size = 2.5
		fire.Heat = 6
		fire.Color = Color3.fromRGB(255, 150, 50)
		fire.SecondaryColor = Color3.fromRGB(255, 220, 120)
		fire.Parent = flame
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 180, 90)
		light.Range = 22
		light.Brightness = 1.6
		light.Shadows = false
		light.Parent = flame
	end
	part("Lintel", Vector3.new(33.6, 1.6, 2.8), CFrame.new(c + Vector3.new(0, 14.7, -5.6)), stone, Enum.Material.Marble)
	part("LintelTrim", Vector3.new(34, 0.5, 3.2), CFrame.new(c + Vector3.new(0, 15.7, -5.6)), dark, Enum.Material.Slate)
	for _, sx in { -1, 1 } do -- roof beams back to the wall
		part("Beam", Vector3.new(1.4, 1.2, 12.4), CFrame.new(c + Vector3.new(sx * 15.4, 14.6, 0.2)), dark, Enum.Material.Wood)
	end
	part("BackTop", Vector3.new(33.2, 4, 1.2), CFrame.new(c + Vector3.new(0, 11.5, 6)), Color3.fromRGB(70, 62, 58), Enum.Material.Cobblestone)
	local key = part("Keystone", Vector3.new(2.2, 3, 1.4), CFrame.new(c + Vector3.new(0, 15.2, -7.2)) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(255, 215, 90), Enum.Material.Neon)
	key.CanCollide = false
	local keyLight = Instance.new("PointLight")
	keyLight.Color = Color3.fromRGB(255, 215, 90)
	keyLight.Range = 14
	keyLight.Brightness = 1
	keyLight.Parent = key
	-- banners: deep red with gold trim and a gold star, hanging between the trophies
	for k = -2, 2 do
		local x = k * 5
		local cloth = part("Banner", Vector3.new(2, 5.2, 0.12), CFrame.new(c + Vector3.new(x, 4.6, 5.3)), Color3.fromRGB(140, 30, 40), Enum.Material.Fabric)
		cloth.CanCollide = false
		local rod = part("BannerRod", Vector3.new(2.4, 0.25, 0.25), CFrame.new(c + Vector3.new(x, 7.3, 5.25)), Color3.fromRGB(200, 170, 80), Enum.Material.Metal)
		rod.CanCollide = false
		local trim = part("BannerTrim", Vector3.new(2, 0.35, 0.14), CFrame.new(c + Vector3.new(x, 2.15, 5.28)), Color3.fromRGB(230, 190, 80), Enum.Material.Fabric)
		trim.CanCollide = false
		local star = Instance.new("SurfaceGui")
		star.Face = Enum.NormalId.Front
		star.CanvasSize = Vector2.new(100, 200)
		star.LightInfluence = 0.4
		star.Parent = cloth
		local s = Instance.new("TextLabel")
		s.BackgroundTransparency = 1
		s.Size = UDim2.fromScale(1, 0.6)
		s.Position = UDim2.fromScale(0, 0.15)
		s.Font = Enum.Font.FredokaOne
		s.TextScaled = true
		s.TextColor3 = Color3.fromRGB(255, 215, 90)
		s.Text = "★"
		s.Parent = star
	end
	-- v117: built facing -Z, then turned to face the yard (-X): it sits in the 35-stud gap between the
	-- Garage and the Time Gate, so it's 32 wide
	hall:PivotTo(CFrame.new(base.Position) * CFrame.Angles(0, math.rad(90), 0))
	hall.Parent = outpost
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
	-- v115: walk up to a stand to empty your pouch; everyone's headlamp level on their character
	task.spawn(function()
		while true do
			task.wait(0.75)
			for _, player in Players:GetPlayers() do
				local data = DataService.GetData(player)
				local c = player.Character
				local root = rootOf(player)
				if data and c and root then
					local m = miningData(data)
					if c:GetAttribute("Headlamp") ~= m.Lamp then
						c:SetAttribute("Headlamp", m.Lamp)
					end
					-- v116: remember the explored maze + unlock the Deep Lift at the Elder's chamber
					local cave = Mining.CaveAt(root.Position)
					if cave then
						local dirty = markExplored(player, m, cave, root.Position)
						if not m.Lift[cave.Id] and (root.Position - lairOf(cave)).Magnitude < lairRadius(cave) + 10 then
							m.Lift[cave.Id] = true
							dirty = true
							Net.Get("MiningEvent"):FireClient(player, "LiftUnlocked", { Cave = cave.Id })
						end
						if dirty then
							DataService.Replicate(player, "Mining")
						end
					end
					if next(m.Pouch) and not sessions[player] and Mining.NearStand(root.Position) then
						deposit(player, data)
					end
				end
			end
		end
	end)
	task.spawn(guardianLoop)
	task.spawn(lairEntryLoop)
	-- v116: deep lifts, the bloom timer, the Hall of Elders and trophy badges
	task.defer(function()
		for _, cave in Mining.Caves do
			local ok, spot = pcall(computeLift, cave)
			if ok and spot then
				liftSpots[cave.Id] = spot
				buildLift(cave, spot)
			elseif not ok then
				warn("[MiningService] lift", cave.Id, spot)
			end
		end
		local ok, err = pcall(buildHall)
		if not ok then
			warn("[MiningService] hall", err)
		end
	end)
	task.spawn(bloomLoop)
	local function hookBadge(player: Player)
		player.CharacterAdded:Connect(function(c)
			c:WaitForChild("Head", 10)
			task.wait(1)
			MiningService.RefreshBadge(player)
		end)
		if player.Character then
			task.delay(2, MiningService.RefreshBadge, player)
		end
	end
	for _, p in Players:GetPlayers() do
		hookBadge(p)
	end
	Players.PlayerAdded:Connect(hookBadge)
	require(Services.DamageService).Killed:Connect(function(target)
		if typeof(target) == "Instance" and target:GetAttribute("Guardian") then
			onGuardianKilled(target)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		streaks[player] = nil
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
