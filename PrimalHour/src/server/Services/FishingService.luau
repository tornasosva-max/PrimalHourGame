-- FishingService (v107): casting, bites, the reel, catches, and the Fishing Hut shop.
--
-- Flow (Fishing remote, Config.Fishing):
--   Cast(pos)  server checks your rod, that you stand still near the water / lava and that pos is
--              water (or lava, with a Heatproof rod). Character Action = "Fishing" (everyone sees the
--              cast, the bobber and the line: PlayerPoseController). After a random wait: Bite.
--   Hook       within HookWindow of the bite: the catch was rolled at the bite, the reel minigame
--              starts (client). Returns the difficulty + rarity (not what it is: that's the surprise).
--   Land       the minigame was won (server checks it took long enough): you get the catch.
--   Lose       the fish got away.
--   Stop       reel in and stop fishing.
--   Buy / Craft / Equip rodId, Sell fishId|"All"   at a Fishing Hut (Fishing.NearHut)
-- A missed bite just means waiting for the next one. Moving away, dying, becoming a dino or getting
-- into a vehicle stops fishing.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Fishing = require(Shared.Config.Fishing)
local Loot = require(Shared.Config.Loot)
local Weapons = require(Shared.Config.Weapons)
local Net = require(Shared.Modules.Net)
local Signal = require(Shared.Modules.Signal)

local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local RewardService = require(Services.RewardService)

local FishingService = {}
FishingService.Caught = Signal.new() -- (player, catch)

type Session = {
	Token: number,
	Origin: Vector3,
	Target: Vector3,
	Zone: string,
	Rod: string,
	Phase: string, -- "Waiting" | "Bite" | "Reel"
	BiteAt: number,
	Catch: any?,
	HookedAt: number?,
}

local sessions: { [Player]: Session } = {}
local nextToken = 0
local rng = Random.new()

local function result(ok: boolean, message: string, extra: { [string]: any }?)
	local r = { Ok = ok, Message = message }
	for k, v in extra or {} do
		r[k] = v
	end
	return r
end

local function now(): number
	return workspace:GetServerTimeNow()
end

local function fishingData(data)
	data.Fishing = data.Fishing or {}
	local f = data.Fishing
	f.Rods = f.Rods or {}
	f.Fish = f.Fish or {}
	f.Caught = f.Caught or {}
	f.Rod = f.Rod or ""
	f.Total = f.Total or 0
	return f
end

-- Water / lava zone and surface height at x, z (nil when it's dry land).
local zoneAt = Fishing.ZoneAt
FishingService.ZoneAt = zoneAt

local function setPhase(player: Player, phase: string?)
	local c = player.Character
	if c then
		c:SetAttribute("FishPhase", phase)
		c:SetAttribute("FishPhaseAt", now())
	end
end

local function stop(player: Player, reason: string?)
	local s = sessions[player]
	sessions[player] = nil
	local c = player.Character
	if c then
		if c:GetAttribute("Action") == "Fishing" then
			c:SetAttribute("Action", nil)
		end
		c:SetAttribute("FishPhase", nil)
		c:SetAttribute("FishTarget", nil)
		c:SetAttribute("FishRod", nil)
		c:SetAttribute("FishZone", nil)
	end
	if s and reason then
		Net.Get("FishingEvent"):FireClient(player, "Stopped", reason)
	end
end
FishingService.Stop = stop

-- v139: a rod as it works for this player right now (rebirth rods grow with the Explorer Level)
local function rodOf(player: Player, rodId: string?): any
	return Fishing.RodFor(rodId, player:GetAttribute("ExplorerLevel") or 1)
end

local function scheduleBite(player: Player, s: Session)
	local rod = rodOf(player, s.Rod)
	local wait = rng:NextNumber(Fishing.BiteTime[1], Fishing.BiteTime[2]) * (rod and rod.Bite or 1)
	s.Phase = "Waiting"
	s.Catch = nil
	s.BiteAt = now() + wait
	setPhase(player, "Wait")
end

-- Grants -----------------------------------------------------------------------------------------

local function grant(player: Player, data, catch)
	local f = fishingData(data)
	f.Total += 1
	if catch.Kind == "Fish" then
		local def = Fishing.Fish[catch.Id]
		local wasCaught = (f.Caught[catch.Id] or 0) > 0
		f.Fish[catch.Id] = (f.Fish[catch.Id] or 0) + 1
		f.Caught[catch.Id] = (f.Caught[catch.Id] or 0) + 1
		-- v159: its size, the Fish Book page, a TROPHY / GOLDEN bonus
		local size = catch.Size or 1
		local kg = Fishing.KgOf(catch.Id, size)
		catch.Kg = kg
		f.Book = if type(f.Book) == "table" then f.Book else {}
		local page = f.Book[catch.Id]
		if type(page) ~= "table" then
			page = { Kg = 0 }
			f.Book[catch.Id] = page
		end
		if page.Kg > 0 and kg > page.Kg then
			catch.Record = true
		end
		page.Kg = math.max(page.Kg, kg)
		local credits, amber = 0, 0
		local why = {}
		if not wasCaught then
			local r = Fishing.BookReward[def.Rarity] or Fishing.BookReward.Common
			credits += r.Credits or 0
			amber += r.Amber or 0
			catch.NewSpecies = { Credits = r.Credits, Amber = r.Amber }
			table.insert(why, "new in your Fish Book")
		end
		if size >= Fishing.Trophy and def.Rarity ~= "Junk" then
			local bonus = math.floor(def.Price * size * Fishing.TrophyPay + 0.5)
			credits += bonus
			catch.Trophy = bonus
			table.insert(why, "TROPHY size")
		end
		if catch.Golden then
			page.Gold = true
			local a = Fishing.GoldenAmber[def.Rarity] or 6
			amber += a
			credits += def.Price * Fishing.GoldenPay
			table.insert(why, "GOLDEN")
			Net.Get("Feed"):FireAllClients({ Text = `{player.DisplayName} caught a GOLDEN {string.upper(def.Name)}!`, Color = Color3.fromRGB(255, 210, 80) })
		end
		DataService.Replicate(player, "Fishing")
		Net.Get("Notify"):FireClient(player, {
			Kind = "Pickup",
			Items = { { catch.Id, 1 } },
			Sub = if def.Rarity == "Junk" then "Junk! Sells for a tiny bit" else `{Fishing.KgText(kg)} · in your fish bag`,
			Text = `+1 {def.Name}`,
		})
		if credits > 0 or amber > 0 then
			RewardService.Grant(player, { Credits = credits, Amber = if amber > 0 then amber else nil }, "Fishing", { TimeOfDay = false, Exact = true, Text = string.upper(table.concat(why, " + ")) })
		end
		-- Fish Book milestones (every few species)
		local kinds = 0
		for _, n in f.Caught do
			if n > 0 then
				kinds += 1
			end
		end
		f.BookMs = f.BookMs or 0
		for i, ms in Fishing.BookMilestones do
			if i > f.BookMs and kinds >= ms.At then
				f.BookMs = i
				task.delay(1.5, function()
					if player.Parent then
						RewardService.Grant(player, { Credits = ms.Credits, Amber = ms.Amber }, "Fishing", { TimeOfDay = false, Exact = true, Text = `FISH BOOK: {ms.At} KINDS CAUGHT!` })
					end
				end)
			end
		end
		if def.Rarity == "Legendary" and not catch.Golden then
			Net.Get("Feed"):FireAllClients({ Text = `{player.DisplayName} caught a {string.upper(def.Name)} ({Fishing.KgText(kg)})!`, Color = Color3.fromRGB(255, 210, 80) })
		end
	elseif catch.Kind == "Material" then
		DataService.Replicate(player, "Fishing")
		require(Services.LootService).AddMaterials(player, { [catch.Id] = catch.Amount }, "Fishing")
		if catch.Boss then
			local mat = Loot.Materials[catch.Id]
			Net.Get("Feed"):FireAllClients({ Text = `{player.DisplayName} fished up a {string.upper(mat and mat.Name or catch.Id)}!`, Color = Color3.fromRGB(200, 120, 255) })
		end
	elseif catch.Kind == "Treasure" then
		DataService.Replicate(player, "Fishing")
		local t = Fishing.Treasure
		local mult = if catch.Zone == "Lava" then Fishing.LavaTreasureBonus else 1
		local rewards = { Credits = math.floor(rng:NextInteger(t.Credits[1], t.Credits[2]) * mult) }
		if rng:NextNumber() < t.AmberChance then
			rewards.Amber = math.floor(rng:NextInteger(t.Amber[1], t.Amber[2]) * mult)
		end
		if rng:NextNumber() < t.ShardChance then
			rewards.FossilShards = rng:NextInteger(t.Shards[1], t.Shards[2])
		end
		RewardService.Grant(player, rewards, "Fishing", { TimeOfDay = false, Exact = true, Text = "Sunken treasure" })
	elseif catch.Kind == "Gun" then
		DataService.Replicate(player, "Fishing")
		local w = Weapons.List[catch.Id]
		if data.Weapons[catch.Id] then
			RewardService.Grant(player, { FossilShards = Fishing.GunShards[catch.Tier] or 15 }, "Fishing", { TimeOfDay = false, Exact = true, Text = `Duplicate {w.Name}: salvaged for Shards` })
		else
			data.Weapons[catch.Id] = { Tier = 1 }
			DataService.Replicate(player, "Weapons")
			Net.Get("Notify"):FireClient(player, { Kind = "RareDrop", Text = `{string.upper(catch.Rarity)} CATCH: {w.Name}! It's in your Armory.`, Rarity = catch.Rarity })
			Net.Get("Notify"):FireClient(player, { Kind = "Pickup", Items = { { catch.Id, 1 } }, Sub = "Fished up! It's in your Armory", Text = w.Name })
			if catch.Rarity ~= "Rare" then
				Net.Get("Announce"):FireAllClients({
					Icon = "Star",
					Text = `{string.upper(player.DisplayName)} FISHED UP THE {string.upper(w.Name)}`,
					Subtext = `A {string.lower(catch.Rarity)} catch from the {if catch.Zone == "Lava" then "lava" else "water"}!`,
					Color = if catch.Rarity == "Mythic" then Color3.fromRGB(255, 60, 70) else Color3.fromRGB(255, 200, 60),
				})
			end
		end
	end
	FishingService.Caught:Fire(player, catch)
end

-- Remote actions --------------------------------------------------------------------------------------

local actions = {}

local function rootOf(player: Player): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

actions.Cast = function(player: Player, data, pos)
	if typeof(pos) ~= "Vector3" then
		return result(false, "Bad cast.")
	end
	local f = fishingData(data)
	local rodId = f.Rod
	local rod = Fishing.Rods[rodId]
	if not rod or not f.Rods[rodId] then
		return result(false, "You need a fishing rod! Buy one at the Fishing Hut by the river.", { NeedRod = true })
	end
	local c = player.Character
	local root = rootOf(player)
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if not c or not root or not hum or hum.Health <= 0 then
		return result(false, "You can't fish right now.")
	end
	if c:GetAttribute("IsDino") or c:GetAttribute("Downed") or hum.SeatPart then
		return result(false, "You can't fish right now.")
	end
	local action = c:GetAttribute("Action")
	if action ~= nil and action ~= "Fishing" then
		return result(false, "You're busy.")
	end
	-- v114: you have to be holding your rod (utility bar)
	if c:GetAttribute("Equipped") ~= "FishingRod" then
		return result(false, "Take out your FISHING ROD first! It's on your utility bar.", { NeedTool = "FishingRod" })
	end
	local zone, surface = zoneAt(pos.X, pos.Z)
	if not zone then
		return result(false, "Cast into water (or lava)!")
	end
	if zone == "Lava" and not rod.Heatproof then
		return result(false, `Your {rod.Name} would burn! Lava fishing needs a HEATPROOF rod (Obsidian Rod or better).`, { NeedHeatproof = true })
	end
	local flat = Vector3.new(pos.X - root.Position.X, 0, pos.Z - root.Position.Z).Magnitude
	if flat > Fishing.MaxCastDistance then
		return result(false, "Too far away.")
	end
	local target = Vector3.new(pos.X, surface :: number, pos.Z)
	c:SetAttribute("FlexFish", nil) -- put the fish you were showing off away
	nextToken += 1
	local s: Session = {
		Token = nextToken,
		Origin = root.Position,
		Target = target,
		Zone = zone,
		Rod = rodId,
		Phase = "Waiting",
		BiteAt = 0,
	}
	sessions[player] = s
	c:SetAttribute("Action", "Fishing")
	c:SetAttribute("FishRod", rodId)
	c:SetAttribute("FishTarget", target)
	c:SetAttribute("FishZone", zone)
	setPhase(player, "Cast")
	task.delay(0.9, function()
		if sessions[player] == s and s.Phase == "Waiting" then
			scheduleBite(player, s)
		end
	end)
	s.BiteAt = math.huge -- set once the bobber has landed
	return result(true, "Cast!", { Target = target, Zone = zone })
end

actions.Hook = function(player: Player)
	local s = sessions[player]
	if not s or s.Phase ~= "Bite" or not s.Catch then
		return result(false, "Too early!")
	end
	if now() > s.BiteAt + Fishing.HookWindow + 0.35 then
		return result(false, "Too late!")
	end
	s.Phase = "Reel"
	s.HookedAt = now()
	setPhase(player, "Reel")
	local rod = rodOf(player, s.Rod)
	return result(true, "Hooked!", {
		Difficulty = s.Catch.Difficulty,
		Rarity = s.Catch.Rarity,
		Kind = if s.Catch.Kind == "Fish" then "Fish" else "Mystery",
		Zone = s.Zone,
		Reel = rod and rod.Reel or 1,
		Seed = rng:NextInteger(1, 1e6),
	})
end

actions.Land = function(player: Player, data)
	local s = sessions[player]
	if not s or s.Phase ~= "Reel" or not s.Catch or not s.HookedAt then
		return result(false, "Nothing on the line.")
	end
	local held = now() - s.HookedAt
	if held < 1.6 or held > Fishing.MaxReelTime then
		stop(player)
		return result(false, "It got away!")
	end
	local catch = s.Catch
	catch.Zone = s.Zone
	setPhase(player, "Catch")
	sessions[player] = nil
	grant(player, data, catch)
	task.delay(1.4, function()
		if not sessions[player] then
			stop(player)
		end
	end)
	local name = if catch.Kind == "Fish" then Fishing.Fish[catch.Id].Name
		elseif catch.Kind == "Material" then (Loot.Materials[catch.Id] and Loot.Materials[catch.Id].Name or catch.Id)
		elseif catch.Kind == "Gun" then Weapons.List[catch.Id].Name
		else "Sunken Treasure"
	return result(true, "Caught!", { Catch = {
		Kind = catch.Kind, Id = catch.Id, Amount = catch.Amount, Rarity = catch.Rarity, Name = name, Zone = s.Zone,
		-- v159
		Size = catch.Size, Kg = catch.Kg, Golden = catch.Golden, Trophy = catch.Trophy, NewSpecies = catch.NewSpecies, Record = catch.Record,
	} })
end

actions.Lose = function(player: Player)
	local s = sessions[player]
	if not s then
		return result(false, "")
	end
	setPhase(player, "Lost")
	sessions[player] = nil
	task.delay(0.9, function()
		if not sessions[player] then
			stop(player)
		end
	end)
	return result(true, "It got away!")
end

actions.Stop = function(player: Player)
	stop(player)
	return result(true, "")
end

-- Fishing Hut ----------------------------------------------------------------------------------------

local function atHut(player: Player): boolean
	local root = rootOf(player)
	return root ~= nil and Fishing.NearHut(root.Position) ~= nil
end
local HUT_MSG = "Go to a Fishing Hut to do that (by the Shipwreck Bay camp, or the lava dock on the lava river in the Magma Fields)."

actions.Buy = function(player: Player, data, rodId)
	local rod = type(rodId) == "string" and Fishing.Rods[rodId]
	if not rod or not rod.Buy then
		return result(false, "You can't buy that rod. Craft it instead!")
	end
	if not atHut(player) then
		return result(false, HUT_MSG)
	end
	local f = fishingData(data)
	if f.Rods[rodId] then
		return result(false, "You already have it.")
	end
	local open, why = require(Services.LevelService).Check(player, rodId) -- v138 level gates
	if not open then
		return result(false, why or "Locked.")
	end
	if not DataService.SpendCurrency(player, "Credits", rod.Buy, "Rod:" .. rodId) then
		return result(false, "Not enough Credits.")
	end
	f.Rods[rodId] = true
	f.Rod = rodId
	DataService.Replicate(player, "Fishing")
	Net.Get("ItemFx"):FireClient(player, "Crafted", Vector3.zero, { Id = rodId })
	return result(true, `You got the {rod.Name}! Walk to the water and press B to fish.`)
end

actions.Craft = function(player: Player, data, rodId)
	local rod = type(rodId) == "string" and Fishing.Rods[rodId]
	if not rod or not rod.Cost then
		return result(false, "Unknown rod.")
	end
	if not atHut(player) then
		return result(false, HUT_MSG)
	end
	local f = fishingData(data)
	if f.Rods[rodId] then
		return result(false, "You already have it.")
	end
	local open, why = require(Services.LevelService).Check(player, rodId) -- v138 level gates
	if not open then
		return result(false, why or "Locked.")
	end
	data.Materials = data.Materials or {}
	local lacking = {}
	local credits = 0
	for id, n in rod.Cost do
		if id == "Credits" then
			credits = n
		elseif (data.Materials[id] or 0) < n then
			local m = Loot.Materials[id]
			table.insert(lacking, `{n - (data.Materials[id] or 0)} {m and m.Name or id}`)
		end
	end
	if #lacking > 0 then
		return result(false, "Missing: " .. table.concat(lacking, ", "))
	end
	if (data.Currencies.Credits or 0) < credits then
		return result(false, "Not enough Credits.")
	end
	if credits > 0 and not DataService.SpendCurrency(player, "Credits", credits, "Rod:" .. rodId) then
		return result(false, "Not enough Credits.")
	end
	for id, n in rod.Cost do
		if id ~= "Credits" then
			data.Materials[id] -= n
		end
	end
	f.Rods[rodId] = true
	f.Rod = rodId
	DataService.Replicate(player, "Materials")
	DataService.Replicate(player, "Fishing")
	Net.Get("ItemFx"):FireClient(player, "Crafted", Vector3.zero, { Id = rodId })
	return result(true, `{rod.Name} crafted and equipped!`)
end

actions.Equip = function(player: Player, data, rodId)
	local f = fishingData(data)
	if type(rodId) ~= "string" or not Fishing.Rods[rodId] or not f.Rods[rodId] then
		return result(false, "You don't have that rod.")
	end
	f.Rod = rodId
	DataService.Replicate(player, "Fishing")
	return result(true, `{Fishing.Rods[rodId].Name} equipped.`)
end

actions.Sell = function(player: Player, data, which)
	if not atHut(player) then
		return result(false, HUT_MSG)
	end
	local f = fishingData(data)
	local total, count = 0, 0
	for id, n in f.Fish do
		local def = Fishing.Fish[id]
		if def and n > 0 and (which == "All" or which == id) then
			total += def.Price * n
			count += n
			f.Fish[id] = nil
		end
	end
	if count == 0 then
		return result(false, "No fish to sell.")
	end
	DataService.Replicate(player, "Fishing")
	RewardService.Grant(player, { Credits = total }, "FishSold", { TimeOfDay = false, Text = `Sold {count} fish` })
	local c = player.Character
	local flex = c and c:GetAttribute("FlexFish")
	if flex and (f.Fish[flex] or 0) <= 0 then
		c:SetAttribute("FlexFish", nil)
	end
	return result(true, `Sold {count} fish!`)
end

-- v108: hold a fish from your bucket up high to show it off (everyone sees it). Same id again, or
-- nil, puts it away; equipping anything or casting puts it away too.
actions.Flex = function(player: Player, data, id)
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if not c or not hum or hum.Health <= 0 then
		return result(false, "")
	end
	if id == nil or id == "" or c:GetAttribute("FlexFish") == id then
		c:SetAttribute("FlexFish", nil)
		return result(true, "")
	end
	local def = type(id) == "string" and Fishing.Fish[id]
	if not def then
		return result(false, "That's not a fish.")
	end
	if (fishingData(data).Fish[id] or 0) <= 0 then
		return result(false, "You need one in your fish bucket to show it off!")
	end
	if c:GetAttribute("Action") or c:GetAttribute("IsDino") or c:GetAttribute("Downed") or hum.SeatPart then
		return result(false, "Finish what you're doing first.")
	end
	require(Services.WeaponService).EquipSlot(player, 0) -- empty hands first
	c:SetAttribute("FlexFish", id)
	return result(true, `Showing off your {def.Name}!`)
end

-- v159 DAILY ORDERS (Config.Orders, OrderService) -------------------------------------------------------
actions.Orders = function(player: Player, data)
	local rec = require(Services.OrderService).Today(player, data, "Fish")
	return result(true, "", { Day = rec.Day })
end

actions.Order = function(player: Player, data, index)
	if not atHut(player) then
		return result(false, HUT_MSG)
	end
	return require(Services.OrderService).Turn(player, data, "Fish", index)
end

-- Ticking ----------------------------------------------------------------------------------------------

local function tick()
	local t = now()
	for player, s in sessions do
		local c = player.Character
		local root = rootOf(player)
		local hum = c and c:FindFirstChildOfClass("Humanoid")
		if not c or not root or not hum or hum.Health <= 0 or c:GetAttribute("IsDino") or c:GetAttribute("Downed") or hum.SeatPart then
			stop(player)
			continue
		end
		if c:GetAttribute("Action") ~= "Fishing" then
			stop(player)
			continue
		end
		if c:GetAttribute("Equipped") ~= "FishingRod" then
			stop(player, "You put your rod away, so you stopped fishing.")
			continue
		end
		if (Vector3.new(root.Position.X, 0, root.Position.Z) - Vector3.new(s.Origin.X, 0, s.Origin.Z)).Magnitude > 7 then
			stop(player, "You walked away, so you reeled in.")
			continue
		end
		if s.Phase == "Waiting" and t >= s.BiteAt then
			local rod = rodOf(player, s.Rod)
			s.Catch = Fishing.Roll(s.Zone, rod and rod.Luck or 1, rng)
			if s.Catch.Kind == "Fish" then -- v159: how big, and is it golden?
				local luck = rod and rod.Luck or 1
				s.Catch.Size = Fishing.RollSize(rng, luck)
				s.Catch.Golden = s.Catch.Rarity ~= "Junk" and rng:NextNumber() < Fishing.GoldenChance * math.sqrt(luck)
			end
			s.Phase = "Bite"
			s.BiteAt = t
			setPhase(player, "Bite")
			Net.Get("FishingEvent"):FireClient(player, "Bite", { Rarity = s.Catch.Rarity, Window = Fishing.HookWindow })
		elseif s.Phase == "Bite" and t > s.BiteAt + Fishing.HookWindow + 0.4 then
			Net.Get("FishingEvent"):FireClient(player, "Escaped")
			scheduleBite(player, s)
		elseif s.Phase == "Reel" and s.HookedAt and t - s.HookedAt > Fishing.MaxReelTime then
			stop(player, "The line snapped!")
		end
	end
end

function FishingService.Init()
	Net.OnServerInvoke("Fishing", 8, 16, function(player, action, arg)
		local handler = type(action) == "string" and actions[action]
		local data = DataService.GetData(player)
		if not handler or not data then
			return result(false, "Unavailable.")
		end
		return handler(player, data, arg)
	end)
	RunService.Heartbeat:Connect(tick)
	Players.PlayerRemoving:Connect(function(player)
		sessions[player] = nil
	end)
end

-- Admin / debug: give a rod (and equip it).
function FishingService.GiveRod(player: Player, rodId: string): boolean
	local data = DataService.GetData(player)
	if not data or not Fishing.Rods[rodId] then
		return false
	end
	local f = fishingData(data)
	f.Rods[rodId] = true
	f.Rod = rodId
	DataService.Replicate(player, "Fishing")
	return true
end

-- Admin / debug (v159): land a fish right away (no minigame), pay it out for real and show its catch card.
function FishingService.DebugCatch(player: Player, id: string?, size: number?, golden: boolean?)
	local data = DataService.GetData(player)
	local fishId = if id and Fishing.Fish[id] then id else Fishing.FishOrder[rng:NextInteger(1, #Fishing.FishOrder)]
	if not data then
		return
	end
	fishingData(data)
	local def = Fishing.Fish[fishId]
	local catch = { Kind = "Fish", Id = fishId, Amount = 1, Rarity = def.Rarity, Size = size or Fishing.RollSize(rng, 1), Golden = golden == true, Zone = def.Zone }
	grant(player, data, catch)
	Net.Get("FishingEvent"):FireClient(player, "Preview", {
		Kind = "Fish", Id = fishId, Amount = 1, Rarity = def.Rarity, Name = def.Name, Zone = def.Zone,
		Size = catch.Size, Kg = catch.Kg, Golden = catch.Golden, Trophy = catch.Trophy, NewSpecies = catch.NewSpecies, Record = catch.Record,
	})
end

return FishingService
