-- ClassService: classes, skill trees, perk stats and the Ultimate charge.
-- Perk stats are mirrored to player/character attributes so other systems (and the
-- client) can read them without depending on this module:
--   player:  PerkSprintSpeed, PerkMaxStamina, PerkStaminaRegen, PerkGadgetCooldown,
--            PerkScanRadius, PerkConsumableHeal, PerkTurretPower, PerkReviveSpeed,
--            UltCharge (0..1), UltId, ActiveClass, ClassLevel
--   character: DamageReduction, Stealth, BleedOutBonus, LavaImmune

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Classes = require(Shared.Config.Classes)
local Weapons = require(Shared.Config.Weapons)
local Dinos = require(Shared.Config.Dinos)
local Net = require(Shared.Modules.Net)
local Signal = require(Shared.Modules.Signal)
local ClassGear = require(Shared.Modules.ClassGear)
-- v179: in a survival run the class also gives what Config.RunClasses says (nil everywhere else)
local RUN = if require(Shared.Modules.Place).IsSurvival then require(Shared.Config.RunClasses) else nil

local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local RewardService = require(Services.RewardService)
local ProgressionService = require(Services.ProgressionService)

local ClassService = {}
ClassService.Changed = Signal.new() -- (player)
ClassService.UltimateUsed = Signal.new() -- (player, nodeId, aim)

local P = Classes.Progression
local stats: { [Player]: { [string]: number } } = {}
local flags: { [Player]: { [string]: boolean } } = {}
local ultReadyAt: { [Player]: number } = {}

local function result(ok: boolean, message: string, missing: any?)
	return { Ok = ok, Message = message, Missing = missing }
end

local function activeEntry(data)
	local id = data.Classes.Active
	return id, data.Classes.Owned[id]
end

-- Recompute summed perk stats for the active class.
local function recompute(player: Player)
	local data = DataService.GetData(player)
	if not data then
		return
	end
	local classId, entry = activeEntry(data)
	local s, f = {}, {}
	if entry then
		for nodeId, rank in entry.Nodes or {} do
			local info = Classes.NodeIndex[classId .. "." .. nodeId]
			if info and rank > 0 then
				local nd = info.Node
				if nd.Stat then
					s[nd.Stat] = (s[nd.Stat] or 0) + nd.PerRank * rank
				end
				if nd.Flag then
					f[nd.Flag] = true
				end
			end
		end
	end
	local ultId = entry and entry.Ult or nil
	if RUN and RUN.List[classId] then
		for stat, amount in RUN.List[classId].Stats do
			s[stat] = (s[stat] or 0) + amount
		end
		ultId = RUN.PowerOf(classId, ultId)
	end
	stats[player] = s
	flags[player] = f
	player:SetAttribute("ActiveClass", classId)
	player:SetAttribute("ClassLevel", entry and entry.Level or 1)
	player:SetAttribute("UltId", ultId)
	for _, key in { "SprintSpeed", "MaxStamina", "StaminaRegen", "GadgetCooldown", "ScanRadius", "ConsumableHeal", "TurretPower", "ReviveSpeed", "UltCharge", "SedationPower", "PetDamage" } do
		player:SetAttribute("Perk" .. key, s[key] or 0)
	end
	local character = player.Character
	if character then
		ClassService.ApplyToCharacter(player, character)
	end
	ClassService.Changed:Fire(player)
end
ClassService.Recompute = recompute -- admin tools (v93)

function ClassService.GetStat(player: Player, stat: string): number
	local s = stats[player]
	return s and s[stat] or 0
end

function ClassService.HasFlag(player: Player, flag: string): boolean
	local f = flags[player]
	return f ~= nil and f[flag] == true
end

function ClassService.ApplyToCharacter(player: Player, character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		local frac = if humanoid.MaxHealth > 0 then humanoid.Health / humanoid.MaxHealth else 1
		-- crafted armour (LootService, v92) adds flat HP on top of the class perk
		humanoid.MaxHealth = 100 * (1 + ClassService.GetStat(player, "MaxHealth")) + (player:GetAttribute("ArmorHP") or 0)
		humanoid.Health = humanoid.MaxHealth * frac
	end
	character:SetAttribute("DamageReduction", math.min(0.6, ClassService.GetStat(player, "DamageReduction") + (player:GetAttribute("ArmorDR") or 0)))
	character:SetAttribute("Stealth", math.min(0.6, ClassService.GetStat(player, "Stealth")))
	character:SetAttribute("BleedOutBonus", ClassService.GetStat(player, "BleedOutTime"))
	character:SetAttribute("LavaImmune", ClassService.HasFlag(player, "LavaImmune") or nil)
	-- v142: wear the class's hat / armband / hip item (not while playing as a dino)
	if not character:GetAttribute("IsDino") then
		local ok, err = pcall(ClassGear.Apply, character, player:GetAttribute("ActiveClass"))
		if not ok then
			warn("[ClassService] gear:", err)
		end
	end
end

-- Actions --------------------------------------------------------------------------------------------

local actions = {}

actions.BuyClass = function(player, data, id)
	local def = Classes.List[id]
	if not def then
		return result(false, "Unknown class.")
	end
	if data.Classes.Owned[id] then
		return result(false, "Already owned.")
	end
	-- v138: classes open with your Explorer Level (Config.Levels)
	local open, why = require(script.Parent.LevelService).Check(player, id)
	if not open then
		return result(false, why or "Locked.")
	end
	local costs = { Credits = def.Cost, FossilShards = def.FossilCost or 0 }
	local missing = nil
	for kind, amount in costs do
		if amount > (data.Currencies[kind] or 0) then
			missing = missing or {}
			missing[kind] = amount - data.Currencies[kind]
		end
	end
	if missing then
		return result(false, "Not enough currency.", missing)
	end
	DataService.SpendCosts(player, costs, "Class:" .. id)
	data.Classes.Owned[id] = { Level = 1, XP = 0, Points = 0, Nodes = {} }
	DataService.Replicate(player, "Classes")
	return result(true, `{def.Name} unlocked.`)
end

actions.SetActive = function(player, data, id)
	if not data.Classes.Owned[id] then
		return result(false, "You don't own that class.")
	end
	if player:GetAttribute("InMainBase") ~= true then
		return result(false, "Change class at the outpost.")
	end
	data.Classes.Active = id
	DataService.Replicate(player, "Classes")
	player:SetAttribute("UltCharge", 0)
	recompute(player)
	return result(true, `Now playing as {Classes.List[id].Name}.`)
end

local function branchPoints(classId: string, entry, branchIndex: number): number
	local total = 0
	for _, nd in Classes.List[classId].Branches[branchIndex].Nodes do
		total += entry.Nodes[nd.Id] or 0
	end
	return total
end

actions.SpendPoint = function(player, data, nodeId)
	local classId, entry = activeEntry(data)
	local info = type(nodeId) == "string" and Classes.NodeIndex[classId .. "." .. nodeId]
	if not entry or not info then
		return result(false, "Unknown skill.")
	end
	if entry.Points <= 0 then
		return result(false, "No points yet! Play to rank up.")
	end
	local rank = entry.Nodes[nodeId] or 0
	if rank >= info.Node.MaxRank then
		return result(false, "Already maxed.")
	end
	local gate = P.BranchGates[info.Index]
	if branchPoints(classId, entry, info.Branch) < gate then
		return result(false, `Needs {gate} points in this branch first.`)
	end
	entry.Nodes[nodeId] = rank + 1
	entry.Points -= 1
	if info.Node.Ultimate and not entry.Ult then
		entry.Ult = nodeId
	end
	DataService.Replicate(player, "Classes")
	recompute(player)
	return result(true, `{info.Node.Name} rank {rank + 1}.`)
end

actions.EquipUlt = function(player, data, nodeId)
	local classId, entry = activeEntry(data)
	local info = type(nodeId) == "string" and Classes.NodeIndex[classId .. "." .. nodeId]
	if not entry or not info or not info.Node.Ultimate or (entry.Nodes[nodeId] or 0) < 1 then
		return result(false, "Unlock that Ultimate first.")
	end
	entry.Ult = nodeId
	player:SetAttribute("UltCharge", 0)
	DataService.Replicate(player, "Classes")
	recompute(player)
	return result(true, `{info.Node.Name} is ready!`)
end

actions.Respec = function(player, data)
	local _, entry = activeEntry(data)
	if not entry then
		return result(false, "No class.")
	end
	local spent = 0
	for _, rank in entry.Nodes do
		spent += rank
	end
	if spent == 0 then
		return result(false, "Nothing to reset.")
	end
	if data.Currencies.Credits < P.RespecCost then
		return result(false, "Not enough Coins.", { Credits = P.RespecCost - data.Currencies.Credits })
	end
	DataService.SpendCurrency(player, "Credits", P.RespecCost, "Respec")
	entry.Points += spent
	entry.Nodes = {}
	entry.Ult = nil
	DataService.Replicate(player, "Classes")
	recompute(player)
	return result(true, `Refunded {spent} skill points.`)
end

-- (tests in Studio: play as this class right away)
function ClassService.TestClass(player: Player, id: string)
	local data = DataService.GetData(player)
	data.Classes.Owned[id] = data.Classes.Owned[id] or { Level = 1, XP = 0, Points = 0, Nodes = {} }
	data.Classes.Active = id
	DataService.Replicate(player, "Classes")
	recompute(player)
end

-- Ultimate --------------------------------------------------------------------------------------------

function ClassService.AddUltCharge(player: Player, amount: number)
	if not player:GetAttribute("UltId") then
		return
	end
	local mult = 1 + ClassService.GetStat(player, "UltCharge")
	player:SetAttribute("UltCharge", math.clamp((player:GetAttribute("UltCharge") or 0) + amount * mult, 0, 1))
end

local function onUseUltimate(player: Player, aim: any)
	local data = DataService.GetData(player)
	local ultId = player:GetAttribute("UltId")
	local character = player.Character
	if not data or not ultId or not character or character:GetAttribute("Downed") then
		return
	end
	if (player:GetAttribute("UltCharge") or 0) < 1 or os.clock() < (ultReadyAt[player] or 0) then
		return
	end
	local info = Classes.NodeIndex[data.Classes.Active .. "." .. ultId]
	if not info then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if typeof(aim) ~= "Vector3" or not root then
		return
	end
	-- (v179: in a run a power lands right in front of you; you look level there, so it used to fly far away)
	local reach = if RUN then RUN.Reach else 120
	if (aim - root.Position).Magnitude > reach then
		aim = root.Position + (aim - root.Position).Unit * reach
	end
	player:SetAttribute("UltCharge", 0)
	ultReadyAt[player] = os.clock() + 3
	local node = info.Node
	if RUN and RUN.Params[ultId] then
		node = table.clone(node)
		node.Params = RUN.Params[ultId]
	end
	ClassService.UltimateUsed:Fire(player, ultId, aim, node)
end

-- Hooks into other systems -------------------------------------------------------------------------------

local SCOPED = { ThornBow = true, GlacierLance = true, AuroraBeam = true } -- v143 biome weapons
local FIRE = { MoltenCoreRifle = true, DragonsBreath = true, VolcanoGreataxe = true, MeteorMortar = true }

local function weaponDamageMult(player: Player, weaponId: string, target: Model?, zone: string?): number
	local m = 1 + ClassService.GetStat(player, "WeaponDamage")
	local def = Weapons.List[weaponId]
	if def then
		if def.Mode == "Melee" then
			m += ClassService.GetStat(player, "MeleeDamage")
		else
			m += ClassService.GetStat(player, "RangedDamage")
		end
	end
	if SCOPED[weaponId] then
		m += ClassService.GetStat(player, "ScopedDamage")
	end
	if FIRE[weaponId] then
		m += ClassService.GetStat(player, "FireDamage")
	end
	if target then
		local species = target:GetAttribute("Species")
		local d = species and Dinos.List[species]
		if d and d.Danger == "Apex" then
			m += ClassService.GetStat(player, "ApexDamage")
		end
		local state = target:GetAttribute("State")
		if state == nil or state == "Wander" then
			m += ClassService.GetStat(player, "UnawareDamage")
		end
		if zone and (Weapons.WeakPoints[zone] or 1) > 1 then
			m += ClassService.GetStat(player, "WeakPointDamage")
			-- Eagle Eye / Trophy Shot weak-point buffs
			if (player:GetAttribute("WeakBuffUntil") or 0) > workspace:GetServerTimeNow() then
				m += player:GetAttribute("WeakBuff") or 0
			end
		end
		local markedUntil = target:GetAttribute("MarkedUntil") or 0
		if markedUntil > workspace:GetServerTimeNow() then
			m += target:GetAttribute("MarkBonus") or 0
		end
	end
	local buffUntil = player:GetAttribute("DamageBuffUntil") or 0
	if buffUntil > workspace:GetServerTimeNow() then
		m += player:GetAttribute("DamageBuff") or 0
	end
	return m
end

function ClassService.Init()
	local WeaponService = require(Services.WeaponService)
	local HuntService = require(Services.HuntService)

	table.insert(WeaponService.DamageModifiers, weaponDamageMult)
	table.insert(HuntService.PayoutModifiers, function(player, _, kind)
		return 1 + ClassService.GetStat(player, if kind == "Capture" then "CaptureCredits" else "KillCredits")
	end)
	table.insert(ProgressionService.XPModifiers, function(player)
		return 1 + ClassService.GetStat(player, "XPGain")
	end)
	RewardService.AddModifier(function(player, kind, reason)
		if kind == "Amber" and reason == "Amber" then
			return 1 + ClassService.GetStat(player, "AmberYield")
		end
		return 1
	end)

	-- damage to dinos fills the Ultimate meter (not while the Ultimate itself is doing the damage)
	require(Services.DamageService).Damaged:Connect(function(target, dealt, info)
		local player = info and info.Player
		if typeof(player) ~= "Instance" or not player:IsA("Player") or not dealt or dealt <= 0 then
			return
		end
		if target:GetAttribute("IsPlayer") or game:GetService("Players"):GetPlayerFromCharacter(target) then
			return
		end
		if info.Kind == "Stampede" or os.clock() < (ultReadyAt[player] or 0) + 5 then
			return
		end
		local per, most = P.UltChargePerDamage, P.UltChargeMaxHit
		if RUN then
			per, most = RUN.Charge.PerDamage, RUN.Charge.MaxHit
		end
		ClassService.AddUltCharge(player, math.min(dealt * per, most))
	end)

	-- kill streaks: a chain of quick kills pays extra Ultimate charge (v177: quietly, no banner any more)
	local streaks: { [Player]: { Count: number, Last: number } } = {}
	Players.PlayerRemoving:Connect(function(p)
		streaks[p] = nil
	end)
	HuntService.Killed:Connect(function(player)
		ClassService.AddUltCharge(player, if RUN then RUN.Charge.PerKill else P.UltChargePerKill)
		local st = streaks[player]
		local t = os.clock()
		if st and t - st.Last <= P.StreakWindow then
			st.Count += 1
		else
			st = { Count = 1, Last = t }
			streaks[player] = st
		end
		st.Last = t
		if st.Count >= 2 then
			ClassService.AddUltCharge(player, math.min(P.StreakUltBonus * (st.Count - 1), P.StreakUltBonusMax))
		end
		if ClassService.HasFlag(player, "HealOnKill") then
			local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if h and h.Health > 0 then
				h.Health = math.min(h.MaxHealth, h.Health + 10)
			end
		end
	end)

	DataService.ProfileLoaded:Connect(function(player)
		recompute(player)
	end)
	local function hookPlayer(player: Player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Humanoid")
			task.wait(0.2)
			ClassService.ApplyToCharacter(player, character)
		end)
	end
	Players.PlayerAdded:Connect(hookPlayer)
	for _, p in Players:GetPlayers() do
		hookPlayer(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		stats[player], flags[player], ultReadyAt[player] = nil, nil, nil
	end)

	Net.OnServerInvoke("ClassAction", 4, 10, function(player, action, id)
		local handler = type(action) == "string" and actions[action]
		local data = DataService.GetData(player)
		if not handler or not data then
			return result(false, "Unavailable.")
		end
		local ok, res = pcall(handler, player, data, id)
		if not ok then
			warn("[ClassService]", res)
			return result(false, "Something went wrong.")
		end
		return res
	end)
	Net.OnServerEvent("UseUltimate", 1, 2, onUseUltimate)

	-- passive ult charge + health regen
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				ClassService.AddUltCharge(player, 1 / (if RUN then RUN.Charge.Seconds else P.UltChargeTime))
				local regen = ClassService.GetStat(player, "HealthRegen")
				local character = player.Character
				local h = character and character:FindFirstChildOfClass("Humanoid")
				if regen > 0 and h and h.Health > 0 and not character:GetAttribute("Downed") then
					h.Health = math.min(h.MaxHealth, h.Health + regen)
				end
			end
		end
	end)
end

return ClassService
