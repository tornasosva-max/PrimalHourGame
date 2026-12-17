-- RebirthService (v139): Rebirths (Config.Rebirth, PROGRESSION_PLAN.md section 12).
--
--  * At Explorer Level 40 the REBIRTH app on the tablet rewinds your run: back to Level 1, keeping what
--    the plan keeps (Robux things, lucky drop weapons, classes at rank 1, dinos and pets at level 1,
--    cosmetics, logs and stats). You get Rebirth Tokens (2, +1 every 5th rebirth) and a permanent
--    +25% XP and Credits per rebirth (up to +250%).
--  * Tokens buy Rebirth gear (6 weapons, 2 picks, 2 rods, 3 armours) that grows with your level
--    (Config.Rebirth.PowerAt / Pick / Rod / Armor, applied by WeaponService, MiningService,
--    FishingService and LootService).
--  * Show-off: Level and Rebirths in the player list (leaderstats), a rebirth star over your head in
--    your title colour, and the MOST REBIRTHS board (Stats.Rebirths).
--
-- Net "Rebirth" (Function): ("Rebirth") | ("Buy", itemId) | ("Equip", itemId) -> { Ok, Message }
-- Player attributes: RebirthCount, RebirthTokens.

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Rebirth = require(Shared.Config.Rebirth)
local Weapons = require(Shared.Config.Weapons)
local Mining = require(Shared.Config.Mining)
local Fishing = require(Shared.Config.Fishing)
local Loot = require(Shared.Config.Loot)
local Theme = require(Shared.Config.Game).Theme
local Items = require(Shared.Modules.Items)
local Net = require(Shared.Modules.Net)
local Signal = require(Shared.Modules.Signal)

local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local RewardService = require(Services.RewardService)
local LevelService = require(Services.LevelService)

local RebirthService = {}
RebirthService.Reborn = Signal.new() -- (player, count)

local CURRENCIES = { "Credits", "Amber", "FossilShards" }
local busy: { [Player]: boolean } = {}

local function result(ok: boolean, message: string, extra: { [string]: any }?)
	local r = { Ok = ok, Message = message }
	for k, v in extra or {} do
		r[k] = v
	end
	return r
end

-- The rebirth record, cleaned up (old saves, bad values).
local function rebirthData(data)
	local r = data.Rebirth
	if type(r) ~= "table" then
		r = {}
		data.Rebirth = r
	end
	r.Count = math.max(0, math.floor(tonumber(r.Count) or 0))
	r.Tokens = math.max(0, math.floor(tonumber(r.Tokens) or 0))
	if type(r.Items) ~= "table" then
		r.Items = {}
	end
	if type(r.Paid) ~= "table" then
		r.Paid = {}
	end
	for _, kind in CURRENCIES do
		r.Paid[kind] = math.max(0, math.floor(tonumber(r.Paid[kind]) or 0))
	end
	return r
end
RebirthService.Data = rebirthData

function RebirthService.Count(player: Player): number
	local data = DataService.GetData(player)
	return if data then rebirthData(data).Count else (player:GetAttribute("RebirthCount") or 0)
end

-- Show-off --------------------------------------------------------------------------------------------

-- Level and Rebirths in the Roblox player list.
local function leaderstats(player: Player)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		ls.Parent = player
	end
	local function stat(name: string, value: number)
		local v = ls:FindFirstChild(name)
		if not v then
			local iv = Instance.new("IntValue")
			iv.Name = name
			iv.Parent = ls
			v = iv
		end
		if v:IsA("IntValue") then
			v.Value = value
		end
	end
	stat("Level", player:GetAttribute("ExplorerLevel") or 1)
	stat("Rebirths", player:GetAttribute("RebirthCount") or 0)
end

-- A rebirth star over your head (above your name), in your title colour. One small BillboardGui, only
-- for players who rebirthed.
local function tag(player: Player)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	local old = head:FindFirstChild("PH_RebirthTag")
	if old then
		old:Destroy()
	end
	local count = player:GetAttribute("RebirthCount") or 0
	local title = Rebirth.Title(count)
	if count < 1 or not title or character:GetAttribute("IsDino") then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "PH_RebirthTag"
	gui.Size = UDim2.fromOffset(64, 20)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 3.4, 0)
	gui.MaxDistance = 70
	gui.LightInfluence = 0
	gui.PlayerToHideFrom = player -- (v156: not over your own head in the middle of your screen)
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Rebirth.Dark
	label.BackgroundTransparency = 0.15
	label.Text = `★ {count}`
	label.TextColor3 = title.Color
	label.TextScaled = true
	label.FontFace = Theme.Mono
	label.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = label
	local stroke = Instance.new("UIStroke")
	stroke.Color = title.Color
	stroke.Thickness = 1.5
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = label
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 2)
	pad.PaddingBottom = UDim.new(0, 2)
	pad.Parent = label
	gui.Parent = head
end

-- Attributes, player list, star and board for this player's record.
local function mirror(player: Player, data)
	local r = rebirthData(data)
	player:SetAttribute("RebirthCount", r.Count)
	player:SetAttribute("RebirthTokens", r.Tokens)
	data.Stats.Rebirths = r.Count
	leaderstats(player)
	tag(player)
end
RebirthService.Mirror = mirror

-- Granting / equipping rebirth gear ---------------------------------------------------------------------

local function equipItem(player: Player, data, item): string
	local id = item.Id
	if item.Kind == "Weapon" then
		data.Hotbar = data.Hotbar or {}
		local slot = table.find(data.Hotbar, id)
		if not slot then
			for i = 1, Items.BarSize do
				if (data.Hotbar[i] or "") == "" then
					slot = i
					break
				end
			end
			slot = slot or Items.BarSize
			data.Hotbar[slot] = id
			DataService.Replicate(player, "Hotbar")
		end
		require(Services.WeaponService).EquipSlot(player, slot)
		return `{Weapons.List[id].Name} is in slot {slot} of your gun bar.`
	elseif item.Kind == "Pickaxe" then
		data.Mining = data.Mining or {}
		data.Mining.Pickaxes = data.Mining.Pickaxes or {}
		data.Mining.Pickaxes[id] = true
		data.Mining.Pickaxe = id
		DataService.Replicate(player, "Mining")
		return `{Mining.Pickaxes[id].Name} equipped.`
	elseif item.Kind == "Rod" then
		data.Fishing = data.Fishing or {}
		data.Fishing.Rods = data.Fishing.Rods or {}
		data.Fishing.Rods[id] = true
		data.Fishing.Rod = id
		DataService.Replicate(player, "Fishing")
		return `{Fishing.Rods[id].Name} equipped.`
	elseif item.Kind == "Armor" then
		data.Armor = data.Armor or { Owned = {}, Equipped = "" }
		data.Armor.Owned[id] = true
		data.Armor.Equipped = id
		DataService.Replicate(player, "Armor")
		require(Services.LootService).ApplyArmor(player)
		return `{Loot.Armor[id].Name} equipped.`
	end
	return ""
end

-- Puts a rebirth item where its kind lives (the shop buy, and a safety net after a rebirth).
local function grant(player: Player, data, item)
	if item.Kind == "Weapon" then
		data.Weapons[item.Id] = data.Weapons[item.Id] or { Tier = 1 }
		DataService.Replicate(player, "Weapons") -- (WeaponService puts new guns on the gun bar)
	else
		equipItem(player, data, item) -- picks, rods and armour go straight on
	end
end

local function itemName(item): string
	if item.Kind == "Weapon" then
		return Weapons.List[item.Id].Name
	elseif item.Kind == "Pickaxe" then
		return Mining.Pickaxes[item.Id].Name
	elseif item.Kind == "Rod" then
		return Fishing.Rods[item.Id].Name
	end
	return Loot.Armor[item.Id].Name
end

local function buy(player: Player, data, id: any)
	local item = type(id) == "string" and Rebirth.ById[id]
	if not item then
		return result(false, "Unknown item.")
	end
	local r = rebirthData(data)
	if r.Items[id] then
		return result(false, "You already own it.")
	end
	if r.Tokens < item.Tokens then
		return result(false, `You need {item.Tokens} Rebirth Tokens (you have {r.Tokens}). Rebirth at Level {Rebirth.MinLevel} to earn more!`)
	end
	r.Tokens -= item.Tokens
	r.Items[id] = true
	grant(player, data, item)
	DataService.Replicate(player, "Rebirth")
	mirror(player, data)
	Net.Get("ItemFx"):FireClient(player, "Crafted", Vector3.zero, { Id = id })
	pcall(function()
		AnalyticsService:LogEconomyEvent(player, Enum.AnalyticsEconomyFlowType.Sink, "RebirthTokens", item.Tokens, r.Tokens, Enum.AnalyticsEconomyTransactionType.Shop.Name, "Rebirth:" .. id)
	end)
	return result(true, `You got the {itemName(item)}! It grows stronger as you level up.`)
end

local function equip(player: Player, data, id: any)
	local item = type(id) == "string" and Rebirth.ById[id]
	if not item then
		return result(false, "Unknown item.")
	end
	if not rebirthData(data).Items[id] then
		return result(false, "You don't own that yet.")
	end
	grant(player, data, item) -- (in case it went missing)
	return result(true, equipItem(player, data, item))
end

-- The rebirth ------------------------------------------------------------------------------------------

local function isRebirthGear(kind: string, id: string): boolean
	local item = Rebirth.ById[id]
	return item ~= nil and item.Kind == kind
end

-- Wipes the run (PROGRESSION_PLAN 12, "What you keep / what you lose") on the live data.
local function wipe(player: Player, data)
	local r = rebirthData(data)

	-- currency: keep what's left of what you bought with Robux (bought currency counts as spent last)
	for _, kind in CURRENCIES do
		local have = math.floor(data.Currencies[kind] or 0)
		local keep = math.min(have, r.Paid[kind])
		data.Currencies[kind] = keep
		r.Paid[kind] = keep
		player:SetAttribute(kind, keep)
		if keep ~= have then
			DataService.CurrencyChanged:Fire(player, kind, keep, keep - have, "Rebirth")
		end
	end

	-- the Explorer Level and the Journey start over (biomes open again by level)
	data.Explorer = { Level = 1, XP = 0, Total = 0, Unlocked = {}, Migrated = true }
	data.Journey = { Chapter = 1, Step = 1, Progress = 0 }

	-- weapons: lucky drops and rebirth weapons stay (with their tiers), the starter pistol comes back fresh
	local kept = {}
	for id, entry in data.Weapons or {} do
		local def = Weapons.List[id]
		if def and type(entry) == "table" and (def.BossDrop or def.FishDrop or def.MineDrop or def.Rebirth) then
			kept[id] = entry
		end
	end
	kept.BambooPopper = { Tier = 1 }
	data.Weapons = kept
	for _, item in Rebirth.Items do
		if item.Kind == "Weapon" and r.Items[item.Id] and not kept[item.Id] then
			kept[item.Id] = { Tier = 1 } -- (bought but missing: put it back)
		end
	end

	-- the bars and loadouts only keep what you still own
	data.Hotbar = data.Hotbar or {}
	for i = 1, Items.BarSize do
		local id = data.Hotbar[i]
		if type(id) ~= "string" or not kept[id] then
			data.Hotbar[i] = ""
		end
	end
	if not table.find(data.Hotbar, "BambooPopper") and data.Hotbar[1] == "" then
		data.Hotbar[1] = "BambooPopper"
	end
	for _, loadout in data.Loadouts or {} do
		if type(loadout) == "table" and type(loadout.Slots) == "table" then
			for i, id in loadout.Slots do
				if type(id) ~= "string" or not kept[id] then
					loadout.Slots[i] = ""
				end
			end
		end
	end
	data.UtilityBar = { "", "", "", "", "" }

	-- gear bought with Credits or crafted goes; rebirth gear stays
	data.Gadgets = {}
	data.Consumables = {}
	data.Materials = {}
	data.Vehicles = {}
	data.Backpacks = { FieldSatchel = true }
	data.Backpack = "FieldSatchel"

	local armor = data.Armor or {}
	local owned = {}
	for id in armor.Owned or {} do
		if isRebirthGear("Armor", id) then
			owned[id] = true
		end
	end
	data.Armor = { Owned = owned, Equipped = if owned[armor.Equipped or ""] then armor.Equipped else "" }

	local f = data.Fishing or {}
	local rods = {}
	for id in f.Rods or {} do
		if isRebirthGear("Rod", id) then
			rods[id] = true
		end
	end
	f.Rods = rods
	f.Rod = if rods[f.Rod or ""] then f.Rod else (if rods.EternityRod then "EternityRod" elseif rods.RiftRod then "RiftRod" else "")
	f.Fish = {}
	data.Fishing = f -- (Caught and Total, the fish log, stay)

	local m = data.Mining or {}
	local picks = {}
	for id in m.Pickaxes or {} do
		if isRebirthGear("Pickaxe", id) then
			picks[id] = true
		end
	end
	m.Pickaxes = picks
	m.Pickaxe = if picks[m.Pickaxe or ""] then m.Pickaxe else (if picks.EternityPick then "EternityPick" elseif picks.RiftPick then "RiftPick" else "")
	m.Pouch = {}
	m.PouchLvl = 1
	m.Lamp = 1
	m.Found = {}
	m.Explored = {}
	m.Lift = {}
	data.Mining = m -- (Mined and Total, the ore log, and Trophies stay)

	-- classes you own stay, back to Class Rank 1 with no skill points
	for _, entry in (data.Classes and data.Classes.Owned) or {} do
		if type(entry) == "table" then
			entry.Level = 1
			entry.XP = 0
			entry.Points = 0
			entry.Nodes = {}
			entry.Ult = nil
		end
	end

	-- explore again for XP again
	data.FieldLogs = {}
	data.Landmarks = {}
	data.MapRevealed = ""

	-- dinos you can play as stay, back to level 1; so do your nursery pets
	data.DinoLevels = {}
	for _, pet in (data.Nursery and data.Nursery.Pets) or {} do
		if type(pet) == "table" then
			pet.Level = 1
			pet.XP = 0
		end
	end

	-- the new run
	r.Count += 1
	local tokens = Rebirth.TokensFor(r.Count)
	r.Tokens += tokens
	data.Stats.Rebirths = r.Count
	return tokens
end

-- Everything the client and the other services keep about this player, after the wipe.
local KEYS = {
	"Currencies", "Explorer", "Journey", "Weapons", "Hotbar", "UtilityBar", "Loadouts", "Gadgets", "Consumables",
	"Materials", "Vehicles", "Backpacks", "Backpack", "Armor", "Fishing", "Mining", "Classes", "FieldLogs",
	"Landmarks", "MapRevealed", "DinoLevels", "Nursery", "Rebirth",
}

local function refresh(player: Player, data)
	local function try(fn)
		local ok, err = pcall(fn)
		if not ok then
			warn("[RebirthService]", err)
		end
	end
	try(function()
		require(Services.WeaponService).ForgetKnown(player)
	end)
	Items.FillUtility(data) -- the Pickaxe (and the Fishing Rod if you kept a rod) back on the utility bar
	for _, key in KEYS do
		DataService.Replicate(player, key)
	end
	LevelService.Mirror(player, data)
	mirror(player, data)
	try(function()
		require(Services.JourneyService).Reset(player)
	end)
	try(function()
		require(Services.ClassService).Recompute(player)
	end)
	try(function()
		require(Services.LootService).ApplyArmor(player)
	end)
	try(function()
		require(Services.NurseryService).Publish(player)
	end)
	try(function()
		local CargoService = require(Services.CargoService)
		CargoService.Clear(player)
		if CargoService.RefreshFill then
			CargoService.RefreshFill(player)
		end
	end)
end

-- Rebirth now. Returns ok, message.
function RebirthService.Rebirth(player: Player): (boolean, string)
	local data = DataService.GetData(player)
	if not data then
		return false, "Your save isn't loaded yet."
	end
	if busy[player] then
		return false, "Rebirthing..."
	end
	local level = LevelService.Explorer(data).Level
	if level < Rebirth.MinLevel then
		return false, `Rebirth unlocks at Explorer Level {Rebirth.MinLevel} (you are Level {level}).`
	end
	local character = player.Character
	if character and character:GetAttribute("Downed") then
		return false, "Get back on your feet first!"
	end
	busy[player] = true

	-- stop whatever you are doing (dino mode, driving, fishing, cargo)
	pcall(function()
		local DinoModeService = require(Services.DinoModeService)
		if DinoModeService.IsDino(player) then
			DinoModeService.EndSession(player, false)
		end
	end)
	pcall(function()
		require(Services.VehicleService).Recall(player)
	end)
	pcall(function()
		require(Services.FishingService).Stop(player)
	end)

	local tokens = wipe(player, data)
	local r = rebirthData(data)
	refresh(player, data)

	-- the save goes out right away (a rebirth is too big to lose to a crash)
	pcall(function()
		local profile = DataService.GetProfile(player)
		if profile and profile.Save then
			profile:Save()
		end
	end)
	pcall(function()
		AnalyticsService:LogCustomEvent(player, "Rebirth", r.Count)
		AnalyticsService:LogEconomyEvent(player, Enum.AnalyticsEconomyFlowType.Source, "RebirthTokens", tokens, r.Tokens, Enum.AnalyticsEconomyTransactionType.Gameplay.Name, "Rebirth")
	end)

	local bonus = math.floor(Rebirth.Bonus(r.Count) * 100 + 0.5)
	Net.Get("Announce"):FireAllClients({
		Icon = "Star",
		Text = `{string.upper(player.DisplayName)} REBIRTHED!`,
		Subtext = `Rebirth {r.Count}: back to Level 1 with +{bonus}% XP and Credits for good.`,
		Color = Rebirth.Color,
	})
	Net.Get("Feed"):FireAllClients({ Text = `{player.DisplayName} rebirthed (Rebirth {r.Count})!`, Color = Rebirth.Color })
	RebirthService.Reborn:Fire(player, r.Count)

	-- wake up at the Outpost (after the client's rewind effect has covered the screen)
	task.delay(1.6, function()
		busy[player] = nil
		if player.Parent == Players then
			player:LoadCharacter()
			task.delay(4, function()
				if player.Parent == Players then
					RewardService.Toast(player, `REBIRTH {r.Count}! +{tokens} Rebirth Tokens. Spend them at the TIME MACHINE in the Command HQ.`, "Reward")
				end
			end)
		end
	end)
	return true, `Rebirth {r.Count}!`
end

-- Admin / debug: add tokens.
function RebirthService.AddTokens(player: Player, n: number)
	local data = DataService.GetData(player)
	if not data or type(n) ~= "number" or n == 0 then
		return
	end
	local r = rebirthData(data)
	r.Tokens = math.max(0, r.Tokens + math.floor(n))
	DataService.Replicate(player, "Rebirth")
	mirror(player, data)
end

-- Init -------------------------------------------------------------------------------------------------

function RebirthService.Init()
	-- the permanent bonus: +25% XP and Credits per rebirth (up to +250%)
	local function bonus(player: Player): number
		return 1 + Rebirth.Bonus(player:GetAttribute("RebirthCount") or 0)
	end
	LevelService.Modifiers[#LevelService.Modifiers + 1] = bonus
	local ProgressionService = require(Services.ProgressionService)
	ProgressionService.XPModifiers[#ProgressionService.XPModifiers + 1] = bonus
	RewardService.AddModifier(function(player, kind)
		return if kind == "Credits" then bonus(player) else 1
	end)

	Net.OnServerInvoke("Rebirth", 3, 6, function(player, action, arg)
		local data = DataService.GetData(player)
		if not data then
			return result(false, "Your save isn't loaded yet.")
		end
		if action == "Rebirth" then
			local ok, message = RebirthService.Rebirth(player)
			return result(ok, message)
		elseif action == "Buy" then
			return buy(player, data, arg)
		elseif action == "Equip" then
			return equip(player, data, arg)
		end
		return result(false, "Unknown action.")
	end)

	local function loaded(player: Player, data)
		local r = rebirthData(data)
		-- (safety net) rebirth gear you bought is always yours
		for _, item in Rebirth.Items do
			if r.Items[item.Id] then
				if item.Kind == "Weapon" and not data.Weapons[item.Id] then
					data.Weapons[item.Id] = { Tier = 1 }
				elseif item.Kind == "Pickaxe" and data.Mining and data.Mining.Pickaxes then
					data.Mining.Pickaxes[item.Id] = true
				elseif item.Kind == "Rod" and data.Fishing and data.Fishing.Rods then
					data.Fishing.Rods[item.Id] = true
				elseif item.Kind == "Armor" and data.Armor and data.Armor.Owned then
					data.Armor.Owned[item.Id] = true
				end
			end
		end
		mirror(player, data)
	end
	DataService.ProfileLoaded:Connect(loaded)
	for _, p in Players:GetPlayers() do
		local data = DataService.GetData(p)
		if data then
			loaded(p, data)
		end
	end

	local function watch(player: Player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Head", 10)
			tag(player)
			-- turning into a dino (or back) changes the character: the tag follows
			character:GetAttributeChangedSignal("IsDino"):Connect(function()
				tag(player)
			end)
		end)
		player:GetAttributeChangedSignal("ExplorerLevel"):Connect(function()
			leaderstats(player)
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
	end)

	-- rebirth armour grows with your level: re-apply it on level up
	LevelService.LeveledUp:Connect(function(player)
		local data = DataService.GetData(player)
		local id = data and data.Armor and data.Armor.Equipped
		if id and Loot.Armor[id] and Loot.Armor[id].Rebirth then
			require(Services.LootService).ApplyArmor(player)
		end
	end)
end

return RebirthService
