-- AdminService: owner-only admin commands for LIVE servers (the F4 admin panel).
-- Security: every request goes through the "Admin" RemoteFunction and is checked against
-- IsAdmin() here on the server. The client panel is only a remote control; a non-admin who
-- fires the remote gets nothing (and the attempt is logged).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage.Shared
local Admins = require(Shared.Config.Admins)
local DayNightConfig = require(Shared.Config.DayNight)
local GameConfig = require(Shared.Config.Game)
local Net = require(Shared.Modules.Net)

local Services = script.Parent
local DataService = require(Services.DataService)

local AdminService = {}

local admins: { [Player]: boolean } = {}
local godOn: { [Player]: boolean } = {}
local invisOn: { [Player]: boolean } = {}
local startedAt = os.clock()

type Result = { Ok: boolean, Message: string?, Data: any? }

local function ok(message: string?, data: any?): Result
	return { Ok = true, Message = message, Data = data }
end
local function fail(message: string): Result
	return { Ok = false, Message = message }
end

local function computeAdmin(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	if table.find(Admins.UserIds, player.UserId) then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User then
		return player.UserId == game.CreatorId
	end
	local okRank, rank = pcall(function()
		return player:GetRankInGroup(game.CreatorId)
	end)
	return okRank and rank >= (Admins.GroupMinRank or 255)
end

function AdminService.IsAdmin(player: Player): boolean
	return admins[player] == true
end

-- helpers --------------------------------------------------------------------------------

local function rootOf(player: Player): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function humOf(player: Player): Humanoid?
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function findTarget(userId: any): Player?
	if type(userId) ~= "number" then
		return nil
	end
	return Players:GetPlayerByUserId(userId)
end

local function grace(player: Player)
	player:SetAttribute("MoveGraceUntil", workspace:GetServerTimeNow() + 3)
end

local function teleport(player: Player, cf: CFrame)
	local c = player.Character
	if c then
		grace(player)
		c:PivotTo(cf)
	end
end

local function filterBroadcast(from: Player, text: string): string?
	local okFilter, result = pcall(function()
		return TextService:FilterStringAsync(text, from.UserId):GetNonChatStringForBroadcastAsync()
	end)
	return if okFilter then result else nil
end

local function applyGod(player: Player)
	local c = player.Character
	if not c then
		return
	end
	local existing = c:FindFirstChild("AdminGod")
	if godOn[player] and not existing then
		local ff = Instance.new("ForceField")
		ff.Name = "AdminGod"
		ff.Visible = false
		ff.Parent = c
	elseif not godOn[player] and existing then
		existing:Destroy()
	end
end

local function applyInvisible(player: Player)
	local c = player.Character
	if not c then
		return
	end
	local on = invisOn[player] == true
	for _, d in c:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			if on then
				if d:GetAttribute("AdminOrigT") == nil then
					d:SetAttribute("AdminOrigT", d.Transparency)
				end
				d.Transparency = 1
			elseif d:GetAttribute("AdminOrigT") ~= nil then
				d.Transparency = d:GetAttribute("AdminOrigT")
				d:SetAttribute("AdminOrigT", nil)
			end
		end
	end
	local h = c:FindFirstChildOfClass("Humanoid")
	if h then
		h.DisplayDistanceType = if on then Enum.HumanoidDisplayDistanceType.None else Enum.HumanoidDisplayDistanceType.Viewer
	end
end

local function biomeSpot(name: string): CFrame?
	local WorldShape = require(Shared.Modules.WorldShape)
	local okFloor, floor = pcall(WorldShape.CampFloor, name)
	if okFloor and typeof(floor) == "Vector3" then
		return CFrame.new(floor + Vector3.new(0, 6, 4))
	end
	local biome = require(Shared.Config.Biomes).List[name]
	if biome and biome.Center then
		local y = WorldShape.Height(biome.Center.X, biome.Center.Y)
		return CFrame.new(biome.Center.X, y + 8, biome.Center.Y)
	end
	return nil
end

-- commands -------------------------------------------------------------------------------
-- Each gets (admin, args) and returns a Result. args is whatever table the panel sent.

local commands: { [string]: (Player, any) -> Result } = {}

-- info for the panel
commands.Info = function()
	local list = {}
	for _, p in Players:GetPlayers() do
		local h = humOf(p)
		table.insert(list, {
			UserId = p.UserId,
			Name = p.Name,
			DisplayName = p.DisplayName,
			Health = if h then math.floor(h.Health) else 0,
			Credits = p:GetAttribute("Credits") or 0,
			Admin = admins[p] == true,
			God = godOn[p] == true,
			Frozen = (function()
				local r = rootOf(p)
				return r ~= nil and r.Anchored
			end)(),
		})
	end
	local DinoService = require(Services.DinoService)
	local dinoCount = 0
	for _ in DinoService.All() do
		dinoCount += 1
	end
	local boss = DinoService.GetNightBoss()
	return ok(nil, {
		Players = list,
		Uptime = math.floor(os.clock() - startedAt),
		Phase = require(Services.DayNightService).GetPhaseInfo().Name,
		Dinos = dinoCount,
		Boss = if boss and boss.Parent then boss:GetAttribute("DisplayName") else nil,
		Gate = require(Services.BaseService).IsGateOpen(),
		Version = GameConfig.Version,
		JobId = game.JobId,
	})
end

-- players --------------------------------------------------------------------------------

commands.Goto = function(admin, args)
	local t = findTarget(args.UserId)
	local r = t and rootOf(t)
	if not r then
		return fail("Player has no character.")
	end
	teleport(admin, r.CFrame * CFrame.new(0, 0, 5))
	return ok(`Teleported to {t.DisplayName}.`)
end

commands.Bring = function(admin, args)
	local t = findTarget(args.UserId)
	local r = rootOf(admin)
	if not t or not r then
		return fail("Player not found.")
	end
	teleport(t, r.CFrame * CFrame.new(0, 0, -5))
	return ok(`Brought {t.DisplayName}.`)
end

commands.Heal = function(_, args)
	local t = findTarget(args.UserId)
	local h = t and humOf(t)
	if not h then
		return fail("Player has no character.")
	end
	h.Health = h.MaxHealth
	return ok(`Healed {t.DisplayName}.`)
end

commands.Down = function(_, args)
	local t = findTarget(args.UserId)
	local h = t and humOf(t)
	if not h then
		return fail("Player has no character.")
	end
	h:TakeDamage(h.MaxHealth * 10)
	return ok(`Downed {t.DisplayName}.`)
end

commands.Respawn = function(_, args)
	local t = findTarget(args.UserId)
	if not t then
		return fail("Player not found.")
	end
	t:LoadCharacter()
	return ok(`Respawned {t.DisplayName}.`)
end

commands.Freeze = function(_, args)
	local t = findTarget(args.UserId)
	local r = t and rootOf(t)
	if not r then
		return fail("Player has no character.")
	end
	r.Anchored = not r.Anchored
	return ok(`{t.DisplayName} {if r.Anchored then "frozen" else "unfrozen"}.`)
end

commands.God = function(_, args)
	local t = findTarget(args.UserId)
	if not t then
		return fail("Player not found.")
	end
	godOn[t] = not godOn[t]
	applyGod(t)
	return ok(`God mode {if godOn[t] then "ON" else "OFF"} for {t.DisplayName}.`)
end

commands.Invisible = function(_, args)
	local t = findTarget(args.UserId)
	if not t then
		return fail("Player not found.")
	end
	invisOn[t] = not invisOn[t]
	applyInvisible(t)
	return ok(`{t.DisplayName} is now {if invisOn[t] then "invisible" else "visible"}.`)
end

commands.GiveCurrency = function(_, args)
	local t = findTarget(args.UserId)
	local kind, amount = args.Kind, args.Amount
	if not t then
		return fail("Player not found.")
	end
	if type(kind) ~= "string" or GameConfig.Currencies[kind] == nil then
		return fail("Unknown currency.")
	end
	if type(amount) ~= "number" or amount ~= amount or amount == 0 then
		return fail("Enter an amount (negative to take away).")
	end
	amount = math.clamp(math.floor(amount), -10_000_000, 10_000_000)
	if amount > 0 then
		DataService.AddCurrency(t, kind, amount, "Admin")
		return ok(`Gave {amount} {kind} to {t.DisplayName}.`)
	end
	local balance = t:GetAttribute(kind) or 0
	local take = math.min(-amount, balance)
	if take > 0 then
		DataService.SpendCurrency(t, kind, take, "Admin")
	end
	return ok(`Took {take} {kind} from {t.DisplayName}.`)
end

commands.GiveAllItems = function(_, args)
	local t = findTarget(args.UserId)
	local data = t and DataService.GetData(t)
	if not data then
		return fail("Player data not loaded.")
	end
	for id in require(Shared.Config.Weapons).List do
		data.Weapons[id] = data.Weapons[id] or { Tier = 1 }
	end
	for id in require(Shared.Config.Gadgets) do
		data.Gadgets[id] = true
	end
	for id, def in require(Shared.Config.Consumables) do
		data.Consumables[id] = def.MaxStack
	end
	for id in require(Shared.Config.Vehicles).List do
		data.Vehicles[id] = data.Vehicles[id] or { Paint = "Olive", Decal = "" }
	end
	data.Backpacks = data.Backpacks or {}
	for id in require(Shared.Config.Backpacks).List do
		data.Backpacks[id] = true
	end
	data.DinoSpecies = data.DinoSpecies or {}
	for id in require(Shared.Config.Dinos).List do
		data.DinoSpecies[id] = true
	end
	for _, key in { "Weapons", "Gadgets", "Consumables", "Vehicles", "Backpacks", "DinoSpecies" } do
		DataService.Replicate(t, key)
	end
	return ok(`Gave every item, vehicle and backpack to {t.DisplayName}.`)
end

commands.Kick = function(admin, args)
	local t = findTarget(args.UserId)
	if not t then
		return fail("Player not found.")
	end
	if t == admin then
		return fail("You can't kick yourself.")
	end
	local reason = if type(args.Reason) == "string" and args.Reason ~= "" then args.Reason else "Removed by an admin."
	reason = filterBroadcast(admin, reason) or "Removed by an admin."
	t:Kick(reason)
	return ok(`Kicked {t.DisplayName}.`)
end

commands.Ban = function(admin, args)
	local userId = args.UserId
	if type(userId) ~= "number" or userId <= 0 then
		return fail("Pick a player or enter a UserId.")
	end
	if userId == admin.UserId then
		return fail("You can't ban yourself.")
	end
	local days = if type(args.Days) == "number" and args.Days == args.Days then args.Days else 0
	local reason = if type(args.Reason) == "string" and args.Reason ~= "" then args.Reason else "Banned by an admin."
	local shown = filterBroadcast(admin, reason) or "Banned by an admin."
	local okBan, err = pcall(function()
		Players:BanAsync({
			UserIds = { userId },
			ApplyToUniverse = true,
			Duration = if days <= 0 then -1 else math.floor(days * 86400),
			DisplayReason = shown,
			PrivateReason = `By {admin.Name} ({admin.UserId}): {reason}`,
			ExcludeAltAccounts = false,
		})
	end)
	if not okBan then
		return fail(`Ban failed: {err}`)
	end
	return ok(`Banned {userId} {if days <= 0 then "permanently" else `for {days} day(s)`}.`)
end

commands.Unban = function(_, args)
	local userId = args.UserId
	if type(userId) ~= "number" or userId <= 0 then
		return fail("Enter a UserId to unban.")
	end
	local okUnban, err = pcall(function()
		Players:UnbanAsync({ UserIds = { userId }, ApplyToUniverse = true })
	end)
	if not okUnban then
		return fail(`Unban failed: {err}`)
	end
	return ok(`Unbanned {userId}.`)
end

-- progression & loot testing (v93) -----------------------------------------------------------

local function classEntry(t: Player?)
	local data = t and DataService.GetData(t)
	if not data then
		return nil, nil
	end
	return data, data.Classes.Owned[data.Classes.Active]
end

local function refreshClass(t: Player)
	DataService.Replicate(t, "Classes")
	require(Services.ClassService).Recompute(t)
end

commands.GiveXP = function(_, args)
	local t = findTarget(args.UserId)
	local data, entry = classEntry(t)
	if not data or not entry then
		return fail("Player data not loaded.")
	end
	local amount = if type(args.Amount) == "number" then math.clamp(math.floor(args.Amount), 1, 100_000_000) else 0
	if amount <= 0 then
		return fail("Enter an XP amount.")
	end
	local before = entry.Level
	require(Services.ProgressionService).AddXP(t, amount, "Admin", true)
	refreshClass(t)
	return ok(`Gave {amount} XP to {t.DisplayName}: level {before} -> {entry.Level}, {entry.Points} skill point(s) to spend.`)
end

commands.SetLevel = function(_, args)
	local t = findTarget(args.UserId)
	local data, entry = classEntry(t)
	if not data or not entry then
		return fail("Player data not loaded.")
	end
	local P = require(Shared.Config.Classes).Progression
	local level = if type(args.Amount) == "number" then math.clamp(math.floor(args.Amount), 1, P.MaxLevel) else P.MaxLevel
	local gained = level - entry.Level
	entry.Level = level
	entry.XP = 0
	if gained > 0 then
		entry.Points += gained * P.SkillPointsPerLevel
	end
	refreshClass(t)
	return ok(`{t.DisplayName} is now level {level} ({entry.Points} skill point(s) to spend).`)
end

commands.SkillPoints = function(_, args)
	local t = findTarget(args.UserId)
	local data, entry = classEntry(t)
	if not data or not entry then
		return fail("Player data not loaded.")
	end
	local n = if type(args.Amount) == "number" then math.clamp(math.floor(args.Amount), -999, 999) else 10
	entry.Points = math.max(0, entry.Points + n)
	refreshClass(t)
	return ok(`{t.DisplayName} has {entry.Points} skill point(s).`)
end

commands.ResetSkills = function(_, args)
	local t = findTarget(args.UserId)
	local data, entry = classEntry(t)
	if not data or not entry then
		return fail("Player data not loaded.")
	end
	local spent = 0
	for _, rank in entry.Nodes or {} do
		spent += rank
	end
	entry.Points += spent
	entry.Nodes = {}
	entry.Ult = nil
	refreshClass(t)
	return ok(`Reset {t.DisplayName}'s skill tree for free (refunded {spent} point(s)).`)
end

commands.FullUlt = function(_, args)
	local t = findTarget(args.UserId)
	if not t then
		return fail("Player not found.")
	end
	t:SetAttribute("UltCharge", 1)
	return ok(if t:GetAttribute("UltId") then `{t.DisplayName}'s ultimate is charged.` else `{t.DisplayName} has no ultimate unlocked yet (pick one in the skill tree).`)
end

commands.GiveMaterials = function(_, args)
	local t = findTarget(args.UserId)
	local data = t and DataService.GetData(t)
	if not data then
		return fail("Player data not loaded.")
	end
	local n = if type(args.Amount) == "number" then math.clamp(math.floor(args.Amount), 1, 9999) else 50
	local Loot = require(Shared.Config.Loot)
	local gains = {}
	for id in Loot.Materials do
		gains[id] = n
	end
	require(Services.LootService).AddMaterials(t, gains, "Admin", true)
	return ok(`Gave {n} of every material to {t.DisplayName}.`)
end

-- v107 fishing: every rod (equips the best), or a bucket of fish to sell
commands.GiveRods = function(_, args)
	local t = findTarget(args.UserId)
	if not t or not DataService.GetData(t) then
		return fail("Player data not loaded.")
	end
	local Fishing = require(Shared.Config.Fishing)
	local FishingService = require(Services.FishingService)
	for _, id in Fishing.RodOrder do
		FishingService.GiveRod(t, id)
	end
	return ok(`Gave {t.DisplayName} every fishing rod.`)
end

commands.GiveFish = function(_, args)
	local t = findTarget(args.UserId)
	local data = t and DataService.GetData(t)
	if not data then
		return fail("Player data not loaded.")
	end
	local Fishing = require(Shared.Config.Fishing)
	data.Fishing = data.Fishing or { Rods = {}, Rod = "", Fish = {}, Caught = {}, Total = 0 }
	data.Fishing.Fish = data.Fishing.Fish or {}
	for _, id in Fishing.FishOrder do
		data.Fishing.Fish[id] = (data.Fishing.Fish[id] or 0) + 3
	end
	DataService.Replicate(t, "Fishing")
	return ok(`Gave {t.DisplayName} 3 of every fish.`)
end

commands.ClearMaterials = function(_, args)
	local t = findTarget(args.UserId)
	local data = t and DataService.GetData(t)
	if not data then
		return fail("Player data not loaded.")
	end
	data.Materials = {}
	DataService.Replicate(t, "Materials")
	return ok(`Cleared {t.DisplayName}'s materials.`)
end

commands.GiveAllArmor = function(_, args)
	local t = findTarget(args.UserId)
	local data = t and DataService.GetData(t)
	if not data then
		return fail("Player data not loaded.")
	end
	data.Armor = data.Armor or { Owned = {}, Equipped = "" }
	for id in require(Shared.Config.Loot).Armor do
		data.Armor.Owned[id] = true
	end
	DataService.Replicate(t, "Armor")
	return ok(`{t.DisplayName} now owns every armour. Equip one in the ITEMS app or below.`)
end

commands.EquipArmor = function(_, args)
	local t = findTarget(args.UserId)
	local data = t and DataService.GetData(t)
	if not data then
		return fail("Player data not loaded.")
	end
	local Loot = require(Shared.Config.Loot)
	data.Armor = data.Armor or { Owned = {}, Equipped = "" }
	local id = if type(args.Id) == "string" then args.Id else ""
	if id ~= "" and not Loot.Armor[id] then
		return fail("Unknown armour.")
	end
	if id ~= "" then
		data.Armor.Owned[id] = true
	end
	data.Armor.Equipped = id
	DataService.Replicate(t, "Armor")
	require(Services.LootService).ApplyArmor(t)
	local h = humOf(t)
	if h then
		h.Health = h.MaxHealth
	end
	return ok(if id == "" then `Removed {t.DisplayName}'s armour.` else `{t.DisplayName} is wearing {Loot.Armor[id].Name} (+{Loot.Armor[id].HP} HP, max HP now {if h then math.floor(h.MaxHealth) else "?"}).`)
end

commands.ClearArmor = function(_, args)
	local t = findTarget(args.UserId)
	local data = t and DataService.GetData(t)
	if not data then
		return fail("Player data not loaded.")
	end
	data.Armor = { Owned = {}, Equipped = "" }
	DataService.Replicate(t, "Armor")
	require(Services.LootService).ApplyArmor(t)
	return ok(`Removed all of {t.DisplayName}'s armour (to test crafting again).`)
end

commands.GiveMythics = function(_, args)
	local t = findTarget(args.UserId)
	local data = t and DataService.GetData(t)
	if not data then
		return fail("Player data not loaded.")
	end
	local n = 0
	for id, def in require(Shared.Config.Weapons).List do
		if def.Rarity == "Mythic" then
			data.Weapons[id] = data.Weapons[id] or { Tier = 1 }
			n += 1
		end
	end
	DataService.Replicate(t, "Weapons")
	return ok(`Gave {n} mythic boss weapons to {t.DisplayName}. New ones fill empty gun-bar slots; swap the rest in from the BAG.`)
end

commands.MaxWeapons = function(_, args)
	local t = findTarget(args.UserId)
	local data = t and DataService.GetData(t)
	if not data then
		return fail("Player data not loaded.")
	end
	for _, w in data.Weapons do
		if type(w) == "table" then
			w.Tier = 5
		end
	end
	DataService.Replicate(t, "Weapons")
	return ok(`Every weapon {t.DisplayName} owns is now Tier V.`)
end

commands.BossLoot = function(_, args)
	local t = findTarget(args.UserId)
	if not t then
		return fail("Player not found.")
	end
	local Loot = require(Shared.Config.Loot)
	local id = if type(args.Id) == "string" and Loot.BossMaterial[args.Id] then args.Id else "ThornjawRex"
	local def = require(Shared.Config.NightBosses).List[id]
	require(Services.LootService).BossReward(t, id, def and def.DisplayName or id)
	return ok(`Rolled {def and def.DisplayName or id}'s rewards for {t.DisplayName}.`)
end

-- world ----------------------------------------------------------------------------------

commands.SetPhase = function(_, args)
	for _, phase in DayNightConfig.Phases do
		if phase.Name == args.Phase then
			require(Services.DayNightService).SetPhase(phase.Name, 0)
			return ok(`Time set to {phase.Name}.`)
		end
	end
	return fail("Unknown phase.")
end

commands.Skip = function(_, args)
	local s = if type(args.Seconds) == "number" then math.clamp(args.Seconds, 1, 3600) else 60
	require(Services.DayNightService).Skip(s)
	return ok(`Skipped {s} s.`)
end

commands.BloodMoon = function()
	require(Services.DayNightService).TriggerBloodMoon(true)
	return ok("Blood Moon started.")
end

commands.NightBoss = function(_, args)
	local DinoService = require(Services.DinoService)
	local existing = DinoService.GetNightBoss()
	if existing and existing.Parent then
		DinoService.Despawn(existing)
		task.wait(0.6)
	end
	local id = if type(args.Id) == "string" and require(Shared.Config.NightBosses).List[args.Id] then args.Id else nil
	local boss = DinoService.SpawnNightBoss(id, false)
	return if boss then ok(`Spawned {boss:GetAttribute("DisplayName") or "night boss"}.`) else fail("Couldn't find a spot for the boss.")
end

commands.BossToMe = function(admin)
	local DinoService = require(Services.DinoService)
	local boss = DinoService.GetNightBoss()
	local r = rootOf(admin)
	if not (boss and boss.PrimaryPart and r) then
		return fail("No night boss alive.")
	end
	local p = r.Position + r.CFrame.LookVector * 45
	boss:PivotTo(CFrame.new(p.X, p.Y + 6, p.Z))
	local d = DinoService.Get(boss)
	if d then
		d.Align.Position = boss.PrimaryPart.Position
	end
	return ok("Boss brought to you.")
end

commands.KillBoss = function()
	local DinoService = require(Services.DinoService)
	local boss = DinoService.GetNightBoss()
	if not (boss and boss.Parent) then
		return fail("No night boss alive.")
	end
	DinoService.Despawn(boss)
	return ok("Night boss removed.")
end

commands.SpawnDino = function(admin, args)
	local def = type(args.Species) == "string" and require(Shared.Config.Dinos).List[args.Species]
	local r = rootOf(admin)
	if not def or not r then
		return fail("Unknown species.")
	end
	local DinoService = require(Services.DinoService)
	local n = if def.Danger == "Apex" then 1 else math.clamp(def.GroupSize and def.GroupSize[2] or 1, 1, 6)
	local group = {}
	for i = 1, n do
		local offset = r.CFrame.LookVector * (if def.Danger == "Apex" then 90 else 60) + Vector3.new(math.random(-8, 8), 0, math.random(-8, 8))
		DinoService.Spawn(args.Species, r.Position + offset, { Group = group, GroupIndex = i })
	end
	return ok(`Spawned {n} {def.DisplayName}.`)
end

commands.ClearDinos = function()
	local DinoService = require(Services.DinoService)
	local n = 0
	for model, d in DinoService.All() do
		if not d.Owner then
			DinoService.Despawn(model)
			n += 1
		end
	end
	return ok(`Removed {n} wild dinos.`)
end

commands.Weather = function(_, args)
	if type(args.Type) ~= "string" then
		return fail("Pick a weather type.")
	end
	local WeatherService = require(Services.WeatherService)
	for name in require(Shared.Config.Biomes).List do
		pcall(WeatherService.Set, name, args.Type)
	end
	return ok(`Weather set to {args.Type} everywhere.`)
end

commands.SupplyDrop = function()
	require(Services.SupplyDropService).SpawnDrop()
	return ok("Supply drop incoming.")
end

commands.Gate = function(admin)
	local BaseService = require(Services.BaseService)
	if BaseService.SetGate(not BaseService.IsGateOpen(), admin) == false then
		return fail("The gate is still moving; try again in a moment.")
	end
	return ok(`Main gate {if BaseService.IsGateOpen() then "opening" else "closing"}.`)
end

commands.TeleportTo = function(admin, args)
	if type(args.Place) ~= "string" then
		return fail("Pick a place.")
	end
	if args.Place == "Outpost" then
		teleport(admin, CFrame.new(0, 30, 900)) -- v130: the spawn pad on the plaza
		return ok("Teleported to the Outpost.")
	end
	for _, spot in require(Shared.Config.Fishing).Spots do
		if args.Place == "Fishing" .. spot.Id then
			local dir = Vector3.new(spot.Facing.X, 0, spot.Facing.Y).Unit
			-- in front of the counter (the dock side), looking at the shop
			local p = Vector3.new(spot.Pos.X, 0, spot.Pos.Y) + dir * 6
			dir = -dir
			local WorldShape = require(Shared.Modules.WorldShape)
			local y = WorldShape.Height(p.X, p.Z) + 6
			teleport(admin, CFrame.lookAt(Vector3.new(p.X, y, p.Z), Vector3.new(p.X, y, p.Z) + dir))
			return ok(`Teleported to the {spot.Name}.`)
		end
	end
	local cf = biomeSpot(args.Place)
	if not cf then
		return fail("Unknown place.")
	end
	teleport(admin, cf)
	return ok(`Teleported to {args.Place}.`)
end

-- server ---------------------------------------------------------------------------------

commands.Announce = function(admin, args)
	if type(args.Text) ~= "string" or #args.Text < 1 then
		return fail("Type a message first.")
	end
	local text = filterBroadcast(admin, args.Text)
	if not text then
		return fail("Roblox's text filter is unavailable; try again.")
	end
	Net.Get("Announce"):FireAllClients({ Icon = "Sun", Text = "ANNOUNCEMENT", Subtext = text, Color = Color3.fromRGB(255, 170, 60) })
	Net.Get("Feed"):FireAllClients({ Text = `[ADMIN] {text}`, Color = Color3.fromRGB(255, 170, 60) })
	return ok("Announcement sent.")
end

commands.Shutdown = function(admin, args)
	local msg = if type(args.Text) == "string" and args.Text ~= "" then filterBroadcast(admin, args.Text) else nil
	msg = msg or "The server is restarting for an update. Please rejoin!"
	for _, p in Players:GetPlayers() do
		if p ~= admin then
			p:Kick(msg)
		end
	end
	task.delay(1, function()
		admin:Kick(msg)
	end)
	return ok("Shutting down.")
end

-- wiring ---------------------------------------------------------------------------------

local function onPlayer(player: Player)
	task.spawn(function()
		local isAdmin = computeAdmin(player)
		if not player.Parent then
			return
		end
		admins[player] = isAdmin
		if isAdmin then
			player:SetAttribute("IsAdmin", true)
		end
	end)
	player.CharacterAdded:Connect(function(character)
		character:WaitForChild("HumanoidRootPart", 10)
		task.wait(0.2)
		applyGod(player)
		if invisOn[player] then
			applyInvisible(player)
		end
	end)
end

function AdminService.Init()
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		admins[p], godOn[p], invisOn[p] = nil, nil, nil
	end)

	Net.OnServerInvoke("Admin", 8, 16, function(player, action, args)
		if not admins[player] then
			warn(`[Admin] Rejected '{tostring(action)}' from non-admin {player.Name} ({player.UserId})`)
			return fail("Not allowed.")
		end
		local command = type(action) == "string" and commands[action]
		if not command then
			return fail("Unknown command.")
		end
		if type(args) ~= "table" then
			args = {}
		end
		-- only flat values from the panel; long strings are cut, NaN numbers dropped
		local clean = {}
		for k, v in args do
			if type(k) == "string" then
				if type(v) == "string" then
					clean[k] = string.sub(v, 1, 200)
				elseif type(v) == "number" and v == v and math.abs(v) ~= math.huge then
					clean[k] = v
				elseif type(v) == "boolean" then
					clean[k] = v
				end
			end
		end
		args = clean
		local okRun, result = pcall(command, player, args)
		if not okRun then
			warn(`[Admin] {action} failed: {result}`)
			return fail("That command hit an error (see server log).")
		end
		if action ~= "Info" then
			print(`[Admin] {player.Name}: {action} -> {result.Message or ""}`)
		end
		return result
	end)
end

return AdminService
