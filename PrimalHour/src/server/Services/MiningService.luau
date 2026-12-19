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
local VfxEmitters = require(Shared.Modules.VfxEmitters)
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

local RARITY_RANK = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6, Rebirth = 7 }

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

-- v139: a pick as it works for this player right now (rebirth picks grow with the Explorer Level)
local function pickOf(player: Player, pickId: string): any
	return Mining.PickFor(pickId, player:GetAttribute("ExplorerLevel") or 1)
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

-- v156 cave RNG ----------------------------------------------------------------------------------------------
-- The vein SPOTS come from the built cave, but what grows in each spot is rolled again every server and every
-- time it regrows, so a cave is never the same twice: deeper still means richer (the cave's Bands), and now and
-- then a vein comes up one ore better than its depth (LUCKY). About a third of the spots are empty at any time.
local ServerStorage = game:GetService("ServerStorage")
local LUCKY_CHANCE = 0.06
local EMPTY_CHANCE = 0.3
local caveBuilder
local function builder()
	if caveBuilder == nil then
		local ok, mod = pcall(function()
			return require(ServerStorage:WaitForChild("Build"):WaitForChild("CaveBuilder"))
		end)
		caveBuilder = if ok and mod and mod.OreNode and mod.PickOre then mod else false
		if not caveBuilder then
			warn("[MiningService] cave RNG off (CaveBuilder not available):", mod)
		end
	end
	return caveBuilder or nil
end

local function caveHasOre(cave, oreId: string): boolean
	for _, band in cave.Bands do
		if band.Ores[oreId] then
			return true
		end
	end
	return false
end

-- rolls a fresh ore for a vein spot and builds it in place of `model`; returns the new vein
local function rerollVein(model: Model, mustBeLucky: boolean?): Model?
	local cb = builder()
	local cave = Mining.CaveById[model:GetAttribute("Cave") or ""]
	local base = model.PrimaryPart
	local ground = model:GetAttribute("Ground")
	if not cb or not cave or not base or typeof(ground) ~= "Vector3" or not model.Parent then
		return nil
	end
	local normal = base.CFrame.LookVector
	-- how deep the spot is (0 at the mouth, 1 at the far end), with some wobble so the bands overlap
	local depth = math.clamp((ground - cave.Base):Dot(cave.InDir) / math.max(cave.Depth, 1), 0, 1)
	depth = math.clamp(depth + rng:NextNumber(-0.1, 0.15), 0, 1)
	local oreId = cb.PickOre(cave.Bands, depth, rng)
	local lucky = false
	if mustBeLucky or rng:NextNumber() < LUCKY_CHANCE then
		local i = table.find(Mining.OreOrder, oreId)
		local up = i and Mining.OreOrder[i + 1]
		if up and caveHasOre(cave, up) then
			oreId, lucky = up, true
		end
	end
	local spot = model:GetAttribute("Spot") or model.Name
	local parent = model.Parent
	local ok, fresh = pcall(cb.OreNode, parent, oreId, ground, normal, rng, rng:NextInteger(1, 999999), cave.Id)
	if not ok or not fresh then
		warn("[MiningService] vein reroll failed:", fresh)
		return nil
	end
	fresh:SetAttribute("Spot", spot)
	if lucky then
		fresh:SetAttribute("Lucky", true)
	end
	model:Destroy()
	return fresh
end

-- a vein spot comes back: usually with a new ore, sometimes it stays empty a while longer
local function regrow(model: Model, wait: number)
	task.delay(wait, function()
		if not model.Parent then
			return
		end
		if model:GetAttribute("BeingMined") then
			regrow(model, 10)
			return
		end
		if rng:NextNumber() < EMPTY_CHANCE * 0.5 then
			regrow(model, wait) -- (an empty spot for one more round)
			return
		end
		local fresh = rerollVein(model)
		setDepleted(fresh or model, false)
		-- v162: its crystals weren't there (or were invisible) when the cave had its flicker pass
		pcall(function()
			require(ServerStorage.Build.Polish).FixZFighting(fresh or model)
		end)
	end)
end

-- at server start (v159: right after the caves were rebuilt with a new maze and freshly rolled ore):
-- a few veins come up LUCKY (one ore better), and some start empty
local function shuffleCaves()
	for i, m in CollectionService:GetTagged("OreNode") do
		if i % 8 == 0 then
			task.wait() -- (spread over many frames: hundreds of veins)
		end
		if m:IsA("Model") and m.Parent and not m:GetAttribute("BeingMined") then
			local fresh = m
			if rng:NextNumber() < LUCKY_CHANCE then
				fresh = rerollVein(m, true) or m
			end
			if rng:NextNumber() < EMPTY_CHANCE then
				setDepleted(fresh, true)
				local ore = Mining.Ores[fresh:GetAttribute("OreId")]
				regrow(fresh, rng:NextNumber(20, (ore and ore.Respawn or 90) * 2))
			end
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
	-- v156 a LUCKY vein (rolled one ore better than its depth) gives +1 too
	if model:GetAttribute("Lucky") then
		amount += 1
		table.insert(bonus, "LUCKY VEIN +1")
	end
	-- v116 Crystal Bloom: +1 ore in the blooming cave
	local blooming = MiningService.Blooming(model:GetAttribute("Cave"))
	if blooming then
		amount += Mining.Bloom.Bonus
		table.insert(bonus, `BLOOM +{Mining.Bloom.Bonus}`)
	end
	-- the weapon roll: every weapon this ore can drop, rarest first
	local found = nil
	local chances = Mining.WeaponChances(s.Ore, s.Pick, player:GetAttribute("ExplorerLevel") or 1)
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
	-- v159: a GEODE now and then (crack it at a Pickaxe Stand)
	m.Geodes = m.Geodes or 0
	local geode = false
	if m.Geodes < Mining.GeodeMax and rng:NextNumber() < (Mining.GeodeChance[s.Ore] or 0.05) then
		m.Geodes += 1
		geode = true
		table.insert(bonus, "GEODE!")
	end
	DataService.Replicate(player, "Mining")
	local gotWeapon = false
	if found then
		gotWeapon = grantWeapon(player, data, found, "FIND")
	end
	Net.Get("MiningEvent"):FireClient(player, "Done", {
		Token = s.Token, Ore = s.Ore, Material = mat, Amount = kept, Bonus = bonus,
		Pouch = pouchCount(m), PouchCap = pouchCap(m, player),
		Weapon = if gotWeapon then found else nil, Combo = s.BestCombo, Flawless = s.Perfects == s.Strikes,
		Geode = geode,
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
	-- v156: it grows back as a freshly rolled ore (cave RNG)
	regrow(model, if blooming then ore.Respawn * Mining.Bloom.Regrow else ore.Respawn)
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
	local pick = pickOf(player, pickId)
	if ore.Power > pick.Power then
		-- name the cheapest pick that can do it
		local need, needId = "a better pickaxe", nil
		for _, id in Mining.PickaxeOrder do
			if Mining.Pickaxes[id].Power >= ore.Power then
				need, needId = `a {Mining.Pickaxes[id].Name}`, id
				break
			end
		end
		if pick.Rebirth and needId then
			-- v139: rebirth picks grow with your level
			local at = require(ReplicatedStorage.Shared.Config.Levels).GateFor(needId)
			return result(false, `Too hard for now! Your {pick.Name} can mine {ore.Name} from Level {at}.`, { NeedPower = ore.Power })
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
	for wid, chance in Mining.WeaponChances(s.Ore, pickId, player:GetAttribute("ExplorerLevel") or 1) do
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
	local pick = pickOf(player, s.Pick)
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

-- v159 GEODES: crack one open at the stand for a random prize (Mining.GeodePrizes)
actions.Crack = function(player: Player, data)
	if not atStand(player) then
		return result(false, "Crack geodes at a Pickaxe Stand.")
	end
	local m = miningData(data)
	if (m.Geodes or 0) <= 0 then
		return result(false, "No geodes! Break ore veins in the caves to find some.")
	end
	m.Geodes -= 1
	local total = 0
	for _, p in Mining.GeodePrizes do
		total += p.Weight
	end
	local roll = rng:NextNumber() * total
	local prize = Mining.GeodePrizes[1]
	for _, p in Mining.GeodePrizes do
		roll -= p.Weight
		if roll <= 0 then
			prize = p
			break
		end
	end
	local out = { Kind = prize.Kind }
	if prize.Kind == "Credits" or prize.Kind == "Amber" or prize.Kind == "FossilShards" or prize.Kind == "Jackpot" then
		local kind = if prize.Kind == "Jackpot" then "Amber" else prize.Kind
		local n = rng:NextInteger(prize.Min, prize.Max)
		out.Currency, out.Amount = kind, n
		RewardService.Grant(player, { [kind] = n }, "Geode", { TimeOfDay = false, Exact = true, Silent = true })
	elseif prize.Kind == "Ore" then
		local best = 1
		for _, oid in Mining.OreOrder do
			local power = Mining.Ores[oid].Power
			for id in m.Pickaxes do
				local p = Mining.Pickaxes[id]
				if p and p.Power and p.Power >= power then
					best = math.max(best, table.find(Mining.OreOrder, oid) or 1)
				end
			end
		end
		local row = Mining.GeodeOre[rng:NextInteger(1, math.min(best + 1, #Mining.GeodeOre))]
		local n = rng:NextInteger(row[2], row[3])
		out.Item, out.Amount = row[1], n
		require(Services.LootService).AddMaterials(player, { [row[1]] = n }, "Geode")
	else
		out.Item = prize.Id
		out.New = grantWeapon(player, data, prize.Id, "FIND")
	end
	DataService.Replicate(player, "Mining")
	return result(true, "", { Prize = out, Left = m.Geodes })
end

-- v159 DAILY ORDERS (Config.Orders, OrderService)
actions.Orders = function(player: Player, data)
	miningData(data)
	local rec = require(Services.OrderService).Today(player, data, "Ore")
	return result(true, "", { Day = rec.Day })
end

actions.Order = function(player: Player, data, index)
	if not atStand(player) then
		return result(false, "Hand in orders at a Pickaxe Stand.")
	end
	miningData(data)
	data.Materials = data.Materials or {}
	return require(Services.OrderService).Turn(player, data, "Ore", index)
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
	local open, why = require(Services.LevelService).Check(player, pickId) -- v138 level gates
	if not open then
		return result(false, why or "Locked.")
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
	local open, why = require(Services.LevelService).Check(player, pickId) -- v138 level gates
	if not open then
		return result(false, why or "Locked.")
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
	local open, why = require(Services.LevelService).Check(player, wid) -- v138 level gates
	if not open then
		return result(false, why or "Locked.")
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

local function lairRadius(cave): number
	local folder = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Mines")
	local f = folder and folder:FindFirstChild(cave.Id)
	return (f and f:GetAttribute("LairRadius")) or 30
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
	-- v156: it only hunts Rangers inside its chamber (DinoService validTarget reads these)
	model:SetAttribute("LairCenter", lairOf(cave))
	model:SetAttribute("LairRadius", lairRadius(cave) + 12)
	if def.Size * g.Scale >= 12 then
		model:SetAttribute("ShakeSize", def.Size * g.Scale)
		CollectionService:AddTag(model, "BigFootsteps")
	end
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

-- v156: is anyone standing inside the Elder's chamber right now?
local function inLair(cave, r: BasePart, extra: number?): boolean
	local center, radius = lairOf(cave), lairRadius(cave) + (extra or 0)
	local flat = Vector3.new(r.Position.X - center.X, 0, r.Position.Z - center.Z).Magnitude
	return flat < radius * 0.95 and math.abs(r.Position.Y - center.Y) < 30
end
local function anyoneInLair(cave, extra: number?): boolean
	for _, player in Players:GetPlayers() do
		local r = rootOf(player)
		if r and inLair(cave, r, extra) then
			return true
		end
	end
	return false
end

local guardianEmptySince: { [string]: number } = {}

local function guardianLoop()
	while true do
		task.wait(0.5)
		for _, cave in Mining.Caves do
			local g = guardians[cave.Id]
			local alive = g ~= nil and g.Parent ~= nil and (g:GetAttribute("Health") or 0) > 0
			local here = playersIn(cave)
			if not alive and cave.Guardian and os.clock() >= (guardianBack[cave.Id] or 0) then
				-- v156: the Elder only appears when someone walks INTO its chamber (and its entrance plays
				-- right then, lairEntryLoop). It used to wake as soon as anyone entered the cave, roam the
				-- tunnels and come at you before you'd ever seen its chamber.
				if here > 0 and anyoneInLair(cave) then
					spawnGuardian(cave)
				end
			elseif alive and g and here == 0 then
				-- v156: everyone left the cave: it goes back to sleep (fresh, no respawn wait)
				guardianEmptySince[cave.Id] = guardianEmptySince[cave.Id] or os.clock()
				if os.clock() - guardianEmptySince[cave.Id] > 15 then
					guardianEmptySince[cave.Id] = nil
					guardians[cave.Id] = nil
					require(Services.DinoService).Despawn(g)
				end
			elseif alive and g then
				guardianEmptySince[cave.Id] = nil
				-- v156: it never leaves its chamber. With nobody left inside, it walks back to the middle
				-- (the teleport leash below stays as the last resort)
				local dd = require(Services.DinoService).Get(g)
				if dd and dd.Root and not anyoneInLair(cave, 12) then
					local lair = lairOf(cave)
					if (dd.Root.Position - lair).Magnitude > lairRadius(cave) * 0.6 then
						dd.Target = nil
						dd.Goal = nil
						dd.Home = lair -- ("Return" walks it to Home, for every kind of dino AI)
						if dd.State ~= "Return" then
							dd.State = "Return"
							dd.StateSince = os.clock()
							dd.Path = nil
							g:SetAttribute("State", "Return")
						end
					end
				end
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
	local rock = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("CaveRock")
	params.FilterDescendantsInstances = if rock then { rock } else { workspace.Terrain, f :: Instance }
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
	-- v156: other players see your trophies; on your own screen it sat right in the middle, over everything
	gui.PlayerToHideFrom = player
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
	-- v159: a new server = a new maze, so the map you drew of the old one is wiped
	local f = caveFolder(cave.Id)
	local seed = f and f:GetAttribute("Seed")
	local reset = false
	if seed then
		m.ExploredSeed = if type(m.ExploredSeed) == "table" then m.ExploredSeed else {}
		if m.ExploredSeed[cave.Id] ~= seed then
			m.ExploredSeed[cave.Id] = seed
			s = nil
			reset = true
		end
	end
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
	return changed or reset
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

-- v116 Hall of Elders at the outpost: one pedestal per cave Elder; your own trophies light up (CaveController).
-- v130: rebuilt in the base's blocky voxel style on the east street, its open front facing the plaza (-X):
-- a stepped stone platform, coursed walls, four square columns under a beam with the sign, a stepped purple
-- roof with a pixel crystal emblem, purple banners with gold stars and two stepped-flame braziers.
local function buildHall()
	local outpost = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Outpost")
	if not outpost or outpost:FindFirstChild("HallOfElders") then
		return
	end
	local hall = Instance.new("Model")
	hall.Name = "HallOfElders"
	local c = Mining.Hall.Center
	local F = CFrame.lookAt(c, c + Vector3.new(-1, 0, 0)) -- local -z = the open front, toward the plaza
	local function rgb(r, g, b)
		return Color3.fromRGB(r, g, b)
	end
	local STONE = { rgb(176, 168, 150), rgb(162, 154, 138), rgb(188, 180, 162) }
	local STONE_LIGHT = rgb(206, 198, 180)
	local STONE_DARK = rgb(112, 106, 98)
	local PURPLE = { rgb(126, 72, 176), rgb(108, 60, 156) }
	local GOLD = rgb(240, 190, 60)
	local IRON = rgb(70, 76, 88)
	local WOOD = rgb(96, 64, 40)
	-- a block in the hall's frame between two corners; opts: deco, smooth, mat, transp, name
	local function box(name, x0, y0, z0, x1, y1, z1, color, o)
		o = o or {}
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Size = Vector3.new(math.abs(x1 - x0), math.abs(y1 - y0), math.abs(z1 - z0))
		p.CFrame = F * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
		p.Color = color
		p.Material = o.mat or Enum.Material.Plastic
		p.TopSurface = if o.smooth or o.deco then Enum.SurfaceType.Smooth else Enum.SurfaceType.Studs
		p.BottomSurface = Enum.SurfaceType.Smooth
		if o.transp then
			p.Transparency = o.transp
		end
		if o.deco then
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
		end
		p.Parent = hall
		return p
	end
	local function text(p, str, color, ppS)
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Front
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = ppS or 30
		g.LightInfluence = 0.2
		g.MaxDistance = 250
		g.Parent = p
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(0.92, 0.84)
		l.Position = UDim2.fromScale(0.04, 0.08)
		l.Font = Enum.Font.FredokaOne
		l.TextScaled = true
		l.TextWrapped = true
		l.TextColor3 = color
		l.TextStrokeColor3 = rgb(30, 24, 20)
		l.TextStrokeTransparency = 0
		l.Text = str
		l.Parent = g
		return g
	end
	local function light(p, color, range, brightness)
		local l = Instance.new("PointLight")
		l.Color = color
		l.Range = range
		l.Brightness = brightness
		l.Shadows = false
		l.Parent = p
	end

	-- stepped platform (floor at 2.4)
	box("Step", -22, 0, -11, 22, 0.8, 11, STONE_DARK)
	box("Step", -21, 0.8, -10, 21, 1.6, 11, STONE[2])
	local floor = box("Floor", -20, 1.6, -9, 20, 2.4, 11, STONE_LIGHT)
	hall.PrimaryPart = floor
	local FY, TOPY = 2.4, 16.8
	-- coursed walls: back wall + the back half of both sides (dark plinth course, then 3.2-stud courses)
	local function wall(x0, x1, z0, z1)
		box("Plinth", x0, FY, z0, x1, FY + 1.2, z1, STONE_DARK)
		local k, y = 0, FY + 1.2
		while y < TOPY - 0.01 do
			local yt = math.min(TOPY, y + 3.2)
			box("Wall", x0, y, z0, x1, yt, z1, STONE[k % 2 + 1])
			y, k = yt, k + 1
		end
	end
	wall(-20, 20, 9, 11)
	wall(-20, -18, -2, 9)
	wall(18, 20, -2, 9)
	-- light quoins on the wall ends
	for _, sx in { -1, 1 } do
		for k = 0, 3 do
			local y = FY + 1.2 + k * 3.4
			box("Quoin", sx * 20.4, y, -2.4, sx * 17.6, y + 1.6, -0.6, STONE_LIGHT)
		end
	end
	-- four square columns on the front edge (base, two-tone courses, cap)
	for _, x in { -19, -7, 7, 19 } do
		box("ColumnFoot", x - 1.6, FY, -9, x + 1.6, FY + 1, -5.8, STONE_DARK)
		local y, k = FY + 1, 0
		while y < 13 do
			local yt = math.min(13, y + 2.5)
			box("Column", x - 1.2, y, -8.6, x + 1.2, yt, -6.2, STONE[k % 2 * 2 + 1])
			y, k = yt, k + 1
		end
		box("ColumnCap", x - 1.6, 13, -9, x + 1.6, 14, -5.8, STONE_LIGHT)
	end
	-- beam over the columns with the sign, a light trim band, and the side walls' beams back to the wall
	box("Beam", -21, 14, -9.2, 21, TOPY - 0.8, -5.6, STONE[2])
	box("BeamTrim", -21.6, TOPY - 0.8, -9.8, 21.6, TOPY, -5, STONE_LIGHT)
	for _, sx in { -1, 1 } do
		box("SideBeam", sx * 20, 14, -5.6, sx * 18, TOPY, -2, STONE[2])
	end
	box("SignFrame", -11, 14.1, -9.6, 11, 16.1, -9.2, GOLD, { deco = true })
	local sign = box("Sign", -10.4, 14.4, -9.8, 10.4, 15.8, -9.4, WOOD, { deco = true, smooth = true })
	text(sign, "HALL OF ELDERS", GOLD)
	-- stepped purple roof
	local i = 0
	while true do
		local w, d = 46 - 4 * i, 25 - 4 * i
		if w < 8 or d < 6 then
			break
		end
		box("Roof", -w / 2, TOPY + i * 1.2, 1 - d / 2, w / 2, TOPY + (i + 1) * 1.2, 1 + d / 2, PURPLE[i % 2 + 1])
		i += 1
	end
	-- the crest: a dormer on the roof front with a pixel crystal on a purple plaque in a gold frame
	box("Dormer", -3.4, TOPY, -11.9, 3.4, TOPY + 7.4, -3, STONE[1])
	box("DormerCap", -4, TOPY + 7.4, -12.5, 4, TOPY + 8.2, -2.6, PURPLE[2])
	box("CrestFrame", -2.7, TOPY + 0.7, -12.3, 2.7, TOPY + 6.9, -11.8, GOLD, { deco = true })
	box("CrestPlaque", -2.2, TOPY + 1.2, -12.5, 2.2, TOPY + 6.4, -12, PURPLE[2], { deco = true, smooth = true })
	local mid
	for r, wdt in { 0.8, 1.6, 2.4, 1.6, 0.8 } do
		local y = TOPY + 1.8 + (r - 1) * 0.8
		local g = box("Keystone", -wdt / 2, y, -12.8, wdt / 2, y + 0.8, -12.4, rgb(255, 222, 120), { deco = true, mat = Enum.Material.Neon })
		if r == 3 then
			mid = g
		end
	end
	light(mid, rgb(255, 215, 90), 14, 1)
	-- pedestals: dark foot, stone shaft with the trophy's name, gold top plate; the trophy gem above
	local n = #Mining.Caves
	for k, cave in Mining.Caves do
		local x = (k - (n + 1) / 2) * 6.4
		box("PedestalFoot", x - 1.9, FY, 1.1, x + 1.9, FY + 0.8, 4.9, STONE_DARK)
		local ped = box("Pedestal", x - 1.4, FY + 0.8, 1.6, x + 1.4, FY + 3.4, 4.4, STONE[3])
		ped:SetAttribute("Cave", cave.Id)
		text(ped, `{string.upper(cave.Guardian.Trophy)}\n{cave.Name}`, cave.Crystal:Lerp(Color3.new(1, 1, 1), 0.35), 60)
		box("PedestalTop", x - 1.7, FY + 3.4, 1.3, x + 1.7, FY + 4, 4.7, GOLD)
		local gem = Instance.new("Part")
		gem.Name = "Trophy"
		gem.Anchored = true
		gem.Size = Vector3.new(1.8, 2.6, 1.8)
		gem.CFrame = F * CFrame.new(x, FY + 5.5, 3) * CFrame.Angles(0, math.rad(45), 0)
		gem.Color = rgb(60, 58, 60)
		gem.Material = Enum.Material.Glass
		gem.Transparency = 0.5
		gem.CanCollide = false
		gem.TopSurface = Enum.SurfaceType.Smooth
		gem.BottomSurface = Enum.SurfaceType.Smooth
		gem:SetAttribute("Cave", cave.Id)
		CollectionService:AddTag(gem, "EldersTrophy")
		gem.Parent = hall
	end
	-- purple banners with a gold star between the trophies (on the back wall)
	for k = 1, n - 1 do
		local x = (k - n / 2) * 6.4
		box("BannerRod", x - 1.6, 14, 8.3, x + 1.6, 14.5, 8.8, GOLD, { deco = true })
		local cloth = box("Banner", x - 1.2, 8.6, 8.7, x + 1.2, 14, 9, PURPLE[1], { deco = true, smooth = true })
		for _, s in { -1, 1 } do
			box("BannerTail", x + s * 0.6 - 0.55, 7.4, 8.7, x + s * 0.6 + 0.55, 8.6, 9, PURPLE[1], { deco = true, smooth = true })
		end
		box("BannerTrim", x - 1.2, 9, 8.65, x + 1.2, 9.4, 8.7, GOLD, { deco = true, smooth = true })
		text(cloth, "★", GOLD)
	end
	-- two braziers by the front columns: stepped iron bowl + stepped flame (wide base, narrow tip)
	for _, sx in { -1, 1 } do
		local x = sx * 13
		box("BrazierFoot", x - 0.9, FY, -8.4, x + 0.9, FY + 0.8, -6.6, STONE_DARK)
		box("BrazierStem", x - 0.5, FY + 0.8, -8, x + 0.5, FY + 2.4, -7, IRON, { smooth = true })
		box("BrazierBowl", x - 1.1, FY + 2.4, -8.6, x + 1.1, FY + 2.9, -6.4, IRON, { smooth = true })
		box("BrazierBowl", x - 1.5, FY + 2.9, -9, x + 1.5, FY + 3.5, -6, IRON, { smooth = true })
		box("Flame", x - 1, FY + 3.5, -8.5, x + 1, FY + 4.4, -6.5, rgb(255, 120, 30), { deco = true, mat = Enum.Material.Neon })
		local core = box("Flame", x - 0.6, FY + 4.4, -8.1, x + 0.6, FY + 5.3, -6.9, rgb(255, 170, 50), { deco = true, mat = Enum.Material.Neon })
		box("Flame", x - 0.3, FY + 5.3, -7.8, x + 0.3, FY + 5.9, -7.2, rgb(255, 225, 110), { deco = true, mat = Enum.Material.Neon })
		VfxEmitters.Fire(core, 0.8, nil, { NoSmoke = true, Rate = 0.8 })
		light(core, rgb(255, 180, 90), 22, 1.5)
	end
	-- two lanterns hanging inside (unlit cages: the braziers and the crest light the hall)
	for _, sx in { -1, 1 } do
		local x = sx * 9.6
		box("Chain", x - 0.12, 13.9, 2.88, x + 0.12, TOPY, 3.12, IRON, { deco = true, smooth = true })
		local y = 11.6
		box("Lantern", x - 0.75, y, 2.25, x + 0.75, y + 0.4, 3.75, IRON, { deco = true, smooth = true })
		for _, q in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
			box("Lantern", x + q[1] * 0.6 - 0.13, y + 0.4, 3 + q[2] * 0.6 - 0.13, x + q[1] * 0.6 + 0.13, y + 1.9, 3 + q[2] * 0.6 + 0.13, IRON, { deco = true, smooth = true })
		end
		box("LanternGlow", x - 0.48, y + 0.45, 2.52, x + 0.48, y + 1.75, 3.48, rgb(255, 214, 140), { deco = true, mat = Enum.Material.Neon })
		box("Lantern", x - 0.88, y + 1.9, 2.12, x + 0.88, y + 2.3, 3.88, IRON, { deco = true, smooth = true })
	end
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
	-- v159 RANDOM CAVES: every server builds a brand-new maze in every cave (block walls, chambers, ore,
	-- crystals, dino spawns, the Elder's lair), then the veins get their lucky / empty rolls, then the lifts
	task.spawn(function()
		local cb = builder()
		if cb and cb.Generate then
			local started = os.clock()
			for _, cave in Mining.Caves do
				local seed = rng:NextInteger(1, 999999)
				local ok, err = pcall(cb.Generate, cave, seed)
				if not ok then
					warn("[MiningService] cave", cave.Id, "kept its old layout:", err)
				end
			end
			print(string.format("[MiningService] %d caves rolled in %.1f s", #Mining.Caves, os.clock() - started))
		end
		MiningService.CavesReady = true
		shuffleCaves() -- v156 cave RNG
		-- v116: deep lifts, the bloom timer, the Hall of Elders and trophy badges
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
		-- v162: these are all built fresh on every server, so the flicker pass (no two faces in the same
		-- plane) has to run here too. Last, so nobody waits for it: it only grows faces by 0.05 studs.
		local build = game:GetService("ServerStorage"):FindFirstChild("Build")
		local world = workspace:FindFirstChild("World")
		if build and world then
			local Polish = require(build.Polish)
			local function polish(...: any)
				local roots = {}
				for _, path in { ... } do
					local parent = world:FindFirstChild(path[1])
					table.insert(roots, parent and parent:FindFirstChild(path[2]))
				end
				local fine, why = pcall(Polish.FixZFighting, roots)
				if not fine then
					warn("[MiningService] flicker pass", why)
				end
			end
			polish({ "Outpost", "HallOfElders" })
			for _, cave in Mining.Caves do
				polish({ "Mines", cave.Id }, { "CaveRock", cave.Id })
			end
			print("[MiningService] flicker pass done")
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
