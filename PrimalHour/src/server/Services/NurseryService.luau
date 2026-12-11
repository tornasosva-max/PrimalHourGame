-- NurseryService (v99): the Dino Nursery (Config.Nursery). Buy an egg -> it incubates in a nest
-- (real time, also offline) -> hatch it -> it follows you and fights -> it levels up from fighting,
-- feeding and time out with you, and grows at each stage (Hatchling, Juvenile, Adult, Alpha).
--
-- Data: data.Nursery = { Nests = { {Species, HatchAt}|{} }, Pets = { [id] = {Species, Level, XP,
-- LastFed, Born} }, Out = { petId... }, NextId }. Pets that are "out" are spawned as allied dinos
-- (DinoService Owner pets: they can't be hurt and bite whatever is hunting you).
-- Player attribute NurseryDot = an egg is ready to hatch or a pet can be fed (HUD / tablet dot).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Nursery = require(Shared.Config.Nursery)
local DinosConfig = require(Shared.Config.Dinos)
local Net = require(Shared.Modules.Net)

local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local DinoService = require(Services.DinoService)
local DamageService = require(Services.DamageService)
local RewardService = require(Services.RewardService)

local NurseryService = {}

local EGG: { [string]: any } = {}
for i, e in Nursery.Eggs do
	EGG[e.Species] = e
	e.Order = i
end

local spawned: { [Player]: { [string]: Model } } = {}
local dirty: { [Player]: boolean } = {}

local function result(ok: boolean, message: string, extra: { [string]: any }?)
	local r = { Ok = ok, Message = message }
	for k, v in extra or {} do
		r[k] = v
	end
	return r
end

local function slots(player: Player): number
	return if player:GetAttribute("ExtraPetSlot") then Nursery.PetSlotsWithPass else Nursery.PetSlots
end

function NurseryService.StageOf(level: number)
	local stage, index = Nursery.Stages[1], 1
	for i, s in Nursery.Stages do
		if level >= s.Level then
			stage, index = s, i
		end
	end
	return stage, index
end

local function petName(pet): string
	local egg = EGG[pet.Species]
	return if egg then egg.Name else pet.Species
end

local function markDirty(player: Player)
	dirty[player] = true
end

-- Spawning ---------------------------------------------------------------------------------------------

local function despawn(player: Player, id: string)
	local list = spawned[player]
	local m = list and list[id]
	if m then
		list[id] = nil
		if m.Parent then
			DinoService.Despawn(m)
		end
	end
end

local function despawnAll(player: Player)
	for id in spawned[player] or {} do
		despawn(player, id)
	end
end

local function spawnPet(player: Player, id: string, pet, index: number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local egg = EGG[pet.Species]
	if not root or not egg or not DinosConfig.List[pet.Species] then
		return
	end
	local stage = NurseryService.StageOf(pet.Level)
	local side = if index % 2 == 0 then -1 else 1
	local at = root.Position - root.CFrame.LookVector * 6 + root.CFrame.RightVector * side * 5
	local model = DinoService.Spawn(pet.Species, at, {
		Owner = player,
		Size = egg.Size * stage.Size,
		PetDamage = Nursery.BiteAtLevel(egg.Bite, pet.Level),
		GroupIndex = 1 + index, -- 1 is the Beastmaster companion's spot
	})
	if model then
		model:SetAttribute("NurseryPet", id)
		model:SetAttribute("DisplayName", `{player.DisplayName}'s {petName(pet)} · {string.upper(stage.Name)}`)
		model:SetAttribute("Level", pet.Level)
		spawned[player] = spawned[player] or {}
		spawned[player][id] = model
	end
end

-- Make the spawned pets match data.Nursery.Out (and the current stage sizes).
local function sync(player: Player)
	local data = DataService.GetData(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not data or not humanoid or humanoid.Health <= 0 or character:GetAttribute("IsDino") then
		despawnAll(player)
		return
	end
	local n = data.Nursery
	-- trim to the slots you have (the pass may have gone)
	while #n.Out > slots(player) do
		table.remove(n.Out)
		markDirty(player)
	end
	local want = {}
	for i, id in n.Out do
		local pet = n.Pets[id]
		if pet then
			want[id] = true
			local m = spawned[player] and spawned[player][id]
			local stage = NurseryService.StageOf(pet.Level)
			if m and (not m.Parent or m:GetAttribute("NurseryStage") ~= stage.Name) then
				despawn(player, id)
				m = nil
			end
			if not m then
				spawnPet(player, id, pet, i)
				local fresh = spawned[player] and spawned[player][id]
				if fresh then
					fresh:SetAttribute("NurseryStage", stage.Name)
				end
			end
		end
	end
	for id in spawned[player] or {} do
		if not want[id] then
			despawn(player, id)
		end
	end
end

-- XP / levels -------------------------------------------------------------------------------------------

function NurseryService.AddXP(player: Player, id: string, amount: number)
	local data = DataService.GetData(player)
	local pet = data and data.Nursery.Pets[id]
	if not pet or amount <= 0 or pet.Level >= Nursery.MaxLevel then
		return
	end
	pet.XP += amount
	local oldStage = NurseryService.StageOf(pet.Level)
	local leveled = false
	while pet.Level < Nursery.MaxLevel and pet.XP >= Nursery.XPForLevel(pet.Level) do
		pet.XP -= Nursery.XPForLevel(pet.Level)
		pet.Level += 1
		leveled = true
	end
	if pet.Level >= Nursery.MaxLevel then
		pet.XP = 0
	end
	markDirty(player)
	if not leveled then
		return
	end
	local stage = NurseryService.StageOf(pet.Level)
	local m = spawned[player] and spawned[player][id]
	if m then
		m:SetAttribute("Level", pet.Level)
		m:SetAttribute("PetDamage", Nursery.BiteAtLevel(EGG[pet.Species].Bite, pet.Level))
	end
	if stage.Name ~= oldStage.Name then
		-- grew up! respawn bigger and throw a party
		local nextStage = nil
		for _, s in Nursery.Stages do
			if s.Level > pet.Level then
				nextStage = s
				break
			end
		end
		sync(player)
		local nm = spawned[player] and spawned[player][id]
		local pos = if nm and nm.PrimaryPart then nm.PrimaryPart.Position else Vector3.zero
		Net.Get("ItemFx"):FireClient(player, "PetGrew", pos, {
			Name = petName(pet),
			Stage = stage.Name,
			Level = pet.Level,
			Next = if nextStage then `{string.upper(nextStage.Name)} at Lv {nextStage.Level}` else "FULLY GROWN!",
		})
	else
		RewardService.Toast(player, `{string.upper(petName(pet))} reached Lv {pet.Level}! Bites harder now.`, "Reward")
	end
end

-- Actions -------------------------------------------------------------------------------------------------

local function freeNest(n): number?
	for i = 1, Nursery.Nests do
		n.Nests[i] = n.Nests[i] or {}
		if not n.Nests[i].Species then
			return i
		end
	end
	return nil
end

-- Put an egg in a free nest (also used by the free supply crate). Returns the nest or nil.
function NurseryService.GiveEgg(player: Player, species: string): number?
	local data = DataService.GetData(player)
	local egg = EGG[species]
	if not data or not egg then
		return nil
	end
	local nest = freeNest(data.Nursery)
	if not nest then
		return nil
	end
	data.Nursery.Nests[nest] = { Species = species, HatchAt = os.time() + egg.HatchMinutes * 60 }
	markDirty(player)
	return nest
end

local function buyEgg(player: Player, species: any)
	local data = DataService.GetData(player)
	local egg = type(species) == "string" and EGG[species]
	if not data or not egg then
		return result(false, "Unknown egg.")
	end
	-- v138: the Dino Nursery opens at Explorer Level 5 (Config.Levels.Features)
	local open, why = require(Services.LevelService).CheckFeature(player, "Nursery", "The Dino Nursery")
	if not open then
		return result(false, why or "Locked.")
	end
	if not freeNest(data.Nursery) then
		return result(false, "Both nests are busy. Hatch an egg first!")
	end
	local credits, shards = data.Currencies.Credits or 0, data.Currencies.FossilShards or 0
	if credits < egg.Credits or shards < egg.Shards then
		local missing = {}
		if credits < egg.Credits then
			missing.Credits = egg.Credits - credits
		end
		if shards < egg.Shards then
			missing.FossilShards = egg.Shards - shards
		end
		return result(false, "Not enough to buy this egg.", { Missing = missing })
	end
	if not DataService.SpendCosts(player, { Credits = egg.Credits, FossilShards = egg.Shards }, "NurseryEgg") then
		return result(false, "Not enough to buy this egg.")
	end
	NurseryService.GiveEgg(player, species)
	NurseryService.Publish(player)
	return result(true, `{egg.Name} egg is in the nest! It hatches in {if egg.HatchMinutes == 60 then "1 hour" elseif egg.HatchMinutes > 60 then `{egg.HatchMinutes / 60} hours` else `{egg.HatchMinutes} minutes`}.`)
end

local function hatch(player: Player, nestIndex: any)
	local data = DataService.GetData(player)
	if not data or type(nestIndex) ~= "number" then
		return result(false, "Unknown nest.")
	end
	local n = data.Nursery
	local nest = n.Nests[nestIndex]
	if not nest or not nest.Species then
		return result(false, "That nest is empty.")
	end
	if os.time() < (nest.HatchAt or 0) then
		return result(false, "Not ready yet. It's still warming up!")
	end
	local species = nest.Species
	n.Nests[nestIndex] = {}
	local id = "p" .. tostring(n.NextId)
	n.NextId += 1
	n.Pets[id] = { Species = species, Level = 1, XP = 0, LastFed = 0, Born = os.time() }
	local out = #n.Out < slots(player)
	if out then
		table.insert(n.Out, id)
	end
	NurseryService.Publish(player)
	sync(player)
	local m = spawned[player] and spawned[player][id]
	Net.Get("ItemFx"):FireClient(player, "PetHatched", if m and m.PrimaryPart then m.PrimaryPart.Position else Vector3.zero, {
		Name = EGG[species].Name,
		Out = out,
	})
	return result(true, if out then "" else "Hatched! Bring it along in the Nursery when you have a free spot.")
end

local function feed(player: Player, id: any)
	local data = DataService.GetData(player)
	local pet = data and type(id) == "string" and data.Nursery.Pets[id]
	if not pet then
		return result(false, "Unknown dino.")
	end
	local wait = pet.LastFed + Nursery.XP.FeedHours * 3600 - os.time()
	if wait > 0 then
		return result(false, `{petName(pet)} is still full. Feed it again in {math.ceil(wait / 3600)}h.`)
	end
	pet.LastFed = os.time()
	local xp = Nursery.XP.Feed + Nursery.XP.FeedPerLevel * pet.Level
	NurseryService.AddXP(player, id, xp)
	NurseryService.Publish(player)
	return result(true, `Yum! {petName(pet)} got +{xp} XP. Come back tomorrow to feed it again!`)
end

local function toggle(player: Player, id: any)
	local data = DataService.GetData(player)
	local n = data and data.Nursery
	if not n or type(id) ~= "string" or not n.Pets[id] then
		return result(false, "Unknown dino.")
	end
	local at = table.find(n.Out, id)
	if at then
		table.remove(n.Out, at)
		NurseryService.Publish(player)
		sync(player)
		return result(true, `{petName(n.Pets[id])} is resting in the nursery.`)
	end
	if #n.Out >= slots(player) then
		return result(false, if slots(player) < Nursery.PetSlotsWithPass
			then "Only 1 dino can follow you. Put the other one away first (Pet Companion Plus lets 2 follow you)."
			else "2 dinos are already following you. Put one away first.")
	end
	table.insert(n.Out, id)
	NurseryService.Publish(player)
	sync(player)
	return result(true, `{petName(n.Pets[id])} is following you!`)
end

-- Replication + the "something's ready" dot ------------------------------------------------------------

local function refreshDot(player: Player)
	local data = DataService.GetData(player)
	if not data then
		return
	end
	local now = os.time()
	local ready = false
	for _, nest in data.Nursery.Nests do
		if nest.Species and now >= (nest.HatchAt or 0) then
			ready = true
		end
	end
	for _, pet in data.Nursery.Pets do
		if now >= pet.LastFed + Nursery.XP.FeedHours * 3600 then
			ready = true
		end
	end
	player:SetAttribute("NurseryDot", ready)
end

-- Re-check which nursery pets should be out right now (e.g. right after turning into a dino).
function NurseryService.Refresh(player: Player)
	pcall(sync, player)
end

function NurseryService.Publish(player: Player)
	dirty[player] = nil
	DataService.Replicate(player, "Nursery")
	refreshDot(player)
end

function NurseryService.Init()
	Net.OnServerInvoke("Nursery", 4, 8, function(player, action, arg)
		if action == "BuyEgg" then
			return buyEgg(player, arg)
		elseif action == "Hatch" then
			return hatch(player, arg)
		elseif action == "Feed" then
			return feed(player, arg)
		elseif action == "Toggle" then
			return toggle(player, arg)
		end
		return result(false, "Unknown action.")
	end)

	-- XP: damage your pet deals, kills you make while it's out
	DamageService.Damaged:Connect(function(_, dealt, info)
		local pet = info and info.Pet
		local player = info and info.Player
		if pet and player and info.Kind == "Pet" then
			local id = pet:GetAttribute("NurseryPet")
			if id then
				NurseryService.AddXP(player, id, dealt * Nursery.XP.PerDamage)
			end
		end
	end)
	require(Services.HuntService).Killed:Connect(function(player)
		for id in spawned[player] or {} do
			NurseryService.AddXP(player, id, Nursery.XP.PerKill)
		end
	end)

	DataService.ProfileLoaded:Connect(function(player, data)
		local n = data.Nursery
		for i = 1, Nursery.Nests do
			n.Nests[i] = n.Nests[i] or {}
		end
		NurseryService.Publish(player)
		-- welcome back: tell them what's waiting
		task.delay(8, function()
			if not player.Parent then
				return
			end
			for _, nest in n.Nests do
				if nest.Species and os.time() >= (nest.HatchAt or 0) then
					RewardService.Toast(player, `Your {EGG[nest.Species] and EGG[nest.Species].Name or "dino"} egg is ready to HATCH! Open the Nursery.`, "Reward")
					return
				end
			end
			for _, pet in n.Pets do
				if os.time() >= pet.LastFed + Nursery.XP.FeedHours * 3600 then
					RewardService.Toast(player, `{string.upper(petName(pet))} is hungry! Feed it in the Nursery for bonus XP.`, "Info")
					return
				end
			end
		end)
		player.CharacterAdded:Connect(function()
			task.wait(1.5)
			sync(player)
		end)
		task.delay(2, sync, player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		despawnAll(player)
		spawned[player] = nil
		dirty[player] = nil
	end)

	-- keep pets with their owner, give time-out XP, push changes, refresh the dot
	task.spawn(function()
		local tick = 0
		while true do
			task.wait(3)
			tick += 1
			for _, player in Players:GetPlayers() do
				pcall(sync, player)
				if tick % 10 == 0 then -- every 30 s
					for id in spawned[player] or {} do
						NurseryService.AddXP(player, id, Nursery.XP.PerHalfMinute)
					end
				end
				if dirty[player] then
					NurseryService.Publish(player)
				elseif tick % 5 == 0 then
					refreshDot(player)
				end
			end
		end
	end)
end

return NurseryService
