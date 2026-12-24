-- HuntService: what happens when dinos are killed, sedated, captured, scanned,
-- photographed or simply seen: payouts, XP, drops, kill feed, Dino Journal and
-- research milestones.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local DinosConfig = require(Shared.Config.Dinos)
local Weapons = require(Shared.Config.Weapons)
local Net = require(Shared.Modules.Net)
local Signal = require(Shared.Modules.Signal)

local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local DamageService = require(Services.DamageService)
local DayNightService = require(Services.DayNightService)
local RewardService = require(Services.RewardService)
local ProgressionService = require(Services.ProgressionService)
local DinoService = require(Services.DinoService)
local ItemService = require(Services.ItemService)

local Dinos = DinosConfig.List

local HuntService = {}
HuntService.Killed = Signal.new() -- (player, species, isNight, wasApex)
HuntService.Captured = Signal.new() -- (player, species, isNight)
HuntService.Photographed = Signal.new() -- (player, species)
HuntService.RunKill = nil :: ((Model, Player?, any) -> ())? -- v171 set by SurvivalService

-- Payout multiplier hooks (Double Hunt pass, Hauler truck, perks): fn(player, species, kind) -> number
HuntService.PayoutModifiers = {} :: { (Player, string, string) -> number }

local function payoutMult(player: Player, species: string, kind: string): number
	local m = 1
	for _, fn in HuntService.PayoutModifiers do
		m *= fn(player, species, kind)
	end
	return m
end

-- DNA ------------------------------------------------------------------------------------------------
-- Every kill / capture of a species collects its DNA. Enough DNA (Config.DinoMode.DNARequired, by
-- rarity) unlocks sequencing that species' Primal Serum in the Gene Lab.

-- theme: the look of the dino it came from (a Gummy / Toy / Woolly / Pirate model), for the DNA card.
-- v158: the client shows a DNA card with the dino's picture and its bar ("collect 6 to PLAY AS IT!")
-- instead of a one-line toast, and a big "NEW DINO READY!" card when the bar is full.
function HuntService.AddDNA(player: Player, species: string, amount: number, theme: string?)
	local data = DataService.GetData(player)
	local def = Dinos[species]
	if not data or not def or amount <= 0 then
		return
	end
	data.DinoDNA = data.DinoDNA or {}
	local DinoMode = require(Shared.Config.DinoMode)
	local need = DinoMode.DNARequired[def.Danger] or 20
	local before = data.DinoDNA[species] or 0
	if data.DinoSpecies[species] or before >= need then
		data.DinoDNA[species] = before + amount -- still counted (shown in the Gene Lab)
		DataService.Replicate(player, "DinoDNA")
		return
	end
	local now = math.min(need, before + amount)
	data.DinoDNA[species] = now
	DataService.Replicate(player, "DinoDNA")
	local formName = require(Shared.Config.DinoForms).Name(species, theme)
	Net.Get("ItemFx"):FireClient(player, "DnaGained", Vector3.zero, {
		Species = species, Theme = theme, Name = formName, Amount = amount, Have = now, Need = need,
		Complete = now >= need, Free = next(data.DinoSpecies) == nil,
	})
	pcall(function()
		require(Services.JourneyService).Check(player)
	end)
end

-- Journal ------------------------------------------------------------------------------------------

local function entryFor(data, species: string)
	local e = data.Journal[species]
	if not e then
		e = { Seen = false, Scanned = false, Kills = 0, Tranqs = 0, Photos = 0, Milestones = {} }
		data.Journal[species] = e
	end
	return e
end

local function journal(player: Player, species: string, fn: (any) -> ())
	local data = DataService.GetData(player)
	if not data or not Dinos[species] then
		return
	end
	local e = entryFor(data, species)
	local wasDiscovered = e.Scanned or e.Kills > 0 or e.Tranqs > 0 or e.Photos > 0
	fn(e)
	local discovered = e.Scanned or e.Kills > 0 or e.Tranqs > 0 or e.Photos > 0
	-- milestones
	for _, m in DinosConfig.Milestones do
		if not e.Milestones[m.Id] and (e[m.Stat] or 0) >= m.Need then
			e.Milestones[m.Id] = true
			RewardService.Grant(player, { FossilShards = m.Shards }, "Research", { TimeOfDay = false, Text = `RESEARCH: {Dinos[species].DisplayName} ({m.Id})` })
		end
	end
	DataService.Replicate(player, "Journal." .. species)
	Net.Get("JournalUpdate"):FireClient(player, species, e, discovered and not wasDiscovered)
end

-- Kills ---------------------------------------------------------------------------------------------

local function dropLoot(player: Player, def, biomeTier: number, isNight: boolean)
	local extra = {}
	if math.random() < DinosConfig.AmberDropChance then
		extra.Amber = math.max(1, biomeTier) * DinosConfig.AmberPerTier
	end
	local fossilChance = if isNight then DinosConfig.FossilChanceNight else DinosConfig.FossilChanceDay
	if def.Danger == "Mutant" then
		fossilChance *= 3
	elseif def.Danger == "Apex" then
		fossilChance = 1
	end
	if math.random() < fossilChance then
		extra.FossilShards = if def.Danger == "Apex" then 5 else 1
	end
	if next(extra) then
		-- loot goes in the cargo bag: sell it at a camp or the outpost
		require(Services.CargoService).Add(player, { Amber = extra.Amber or 0, Shards = extra.FossilShards or 0 }, "DROPPED LOOT")
	end
	-- crafting materials (v92) go straight to the inventory
	pcall(function()
		require(Services.LootService).RollKill(player, def, isNight)
	end)
end

local function onKilled(target: Model, killer: Player?, info)
	local d = DinoService.Get(target)
	if not d or d.Dead then
		return
	end
	d.Dead = true
	local def = d.Def
	local species = d.Species
	local isNight = DayNightService.IsNight()
	local tier = (require(Shared.Config.Biomes).List[d.Biome] or {}).Tier or 1
	local weak = target:GetAttribute("LastHitWeak") == true

	local bossId = target:GetAttribute("Boss")
	if HuntService.RunKill then
		HuntService.RunKill(target, killer, d) -- v171: a survival run has its own prizes
	elseif def.Danger == "Apex" or bossId then
		-- Split the payout by damage share (night bosses pay their own, much bigger bounty)
		local shares = DamageService.GetShares(target)
		local total = 0
		for _, dmg in shares do
			total += dmg
		end
		local name = target:GetAttribute("DisplayName") or def.DisplayName
		local payout = target:GetAttribute("BossPayout") or def.Payout
		-- v131 night bosses are their own species; their kills, DNA and Journal credit go to the dino they're
		-- based on (Config.Dinos Base), so the Journal and Gene Lab pages still fill up
		local credit = if def.Base and Dinos[def.Base] then def.Base else species
		for player, dmg in shares do
			if player.Parent == Players and total > 0 then
				local frac = dmg / total
				local credits = math.floor(payout * math.max(frac, 0.1) * payoutMult(player, species, "Kill"))
				RewardService.Grant(player, { Credits = credits }, "Apex", { Text = if bossId then `NIGHT BOSS SLAIN: {name}` else `APEX SLAIN: {def.DisplayName}` })
				if bossId then
					RewardService.Grant(player, { FossilShards = target:GetAttribute("BossShards") or 10 }, "Boss", { TimeOfDay = false, Exact = true, Text = "BOSS TROPHY" })
					-- v138: bonus Explorer XP for helping, and a Magma boss opens The Fracture
					pcall(function()
						local nb = require(Shared.Config.NightBosses).List[bossId]
						require(Services.LevelService).BossBeaten(player, bossId, if nb then nb.Biome else d.Biome)
					end)
					task.delay(1.5, function()
						pcall(function()
							require(Services.LootService).BossReward(player, bossId, name)
						end)
						pcall(function()
							require(Services.RetentionService).BossKilled(player, bossId, name) -- Boss Calendar bounty
						end)
					end)
				end
				ProgressionService.AddXP(player, credits * DinosConfig.XPPerCredit, "Apex")
				dropLoot(player, def, tier, isNight)
				journal(player, credit, function(e)
					e.Kills += 1
				end)
				-- apex / boss DNA: everyone who helped gets a sample (night bosses give a big one)
				HuntService.AddDNA(player, credit, if bossId then 5 else 3)
				HuntService.Killed:Fire(player, credit, isNight, true)
			end
		end
		Net.Get("Feed"):FireAllClients({ Text = `{string.upper(name)} HAS FALLEN`, Color = Color3.fromRGB(255, 80, 80) })
		if bossId then
			Net.Get("Announce"):FireAllClients({ Icon = "Sun", Text = string.upper(name) .. " IS BEATEN!", Subtext = "Everyone who helped gets a prize!", Color = Color3.fromRGB(255, 200, 80) })
		end
	elseif killer and (d.Owner or target:GetAttribute("Minion")) then
		-- summoned pack dinos / boss minions: a small bounty, no DNA or journal credit (no farming)
		RewardService.Grant(killer, { Credits = 15 }, "Kill", { Text = "" })
	elseif killer then
		-- tougher biome dinos pay more (+50% of their extra power)
		local powerBonus = 1 + ((target:GetAttribute("Power") or 1) - 1) * 0.5
		local base = def.Payout * powerBonus * (if weak then 1 + Weapons.WeakPointCreditBonus else 1)
		-- v139 shared kill rewards: everyone who did 10%+ of the damage gets their share of the Credits and
		-- XP (the killer keeps the rest), so a newcomer who helped a stronger player always gets paid
		local shares = DamageService.GetShares(target)
		local total = 0
		for _, dmg in shares do
			total += dmg
		end
		local killerShare = 1
		if total > 0 then
			for p, dmg in shares do
				local frac = dmg / total
				if p ~= killer and p.Parent == Players and frac >= 0.1 then
					killerShare -= frac
					local c = math.floor(base * frac * payoutMult(p, species, "Kill"))
					if c > 0 then
						RewardService.Grant(p, { Credits = c }, "Kill", { Text = `ASSIST: {def.DisplayName}` })
						ProgressionService.AddXP(p, c * DinosConfig.XPPerCredit, "Kill")
					end
				end
			end
		end
		local credits = math.floor(base * math.max(killerShare, 0.1) * payoutMult(killer, species, "Kill"))
		local granted = RewardService.Grant(killer, { Credits = credits }, "Kill", { Text = "" })
		ProgressionService.AddXP(killer, credits * DinosConfig.XPPerCredit, "Kill")
		dropLoot(killer, def, tier, isNight)
		journal(killer, species, function(e)
			e.Kills += 1
		end)
		killer:SetAttribute("BiggestKill", math.max(killer:GetAttribute("BiggestKill") or 0, def.Size))
		local data = DataService.GetData(killer)
		if data then
			data.Stats.Kills += 1
			data.Stats.BiggestKill = math.max(data.Stats.BiggestKill, def.Size)
		end
		Net.Get("Feed"):FireAllClients({ Text = `{killer.DisplayName} killed a {def.DisplayName} (+{granted.Credits or credits} Coins)`, Color = if weak then Color3.fromRGB(255, 150, 40) else nil })
		HuntService.AddDNA(killer, species, 1, target:GetAttribute("Theme"))
		HuntService.Killed:Fire(killer, species, isNight, false)
	end

	-- Death animation then cleanup
	target:SetAttribute("Dead", true)
	target:SetAttribute("DiedAt", workspace:GetServerTimeNow())
	d.Align.Enabled = false
	d.Orient.Enabled = false
	CollectionService:RemoveTag(target, "Damageable")
	task.delay(0.1, function()
		local root = target.PrimaryPart
		if not (target.Parent and root) then
			return
		end
		root.Anchored = true
		if def.Flyer then
			-- flyers drop out of the sky instead of freezing mid-air
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.RespectCanCollide = true -- land on the ground, not on zone volumes / effects
			local ignore = { target }
			for _, p in Players:GetPlayers() do
				if p.Character then
					table.insert(ignore, p.Character)
				end
			end
			params.FilterDescendantsInstances = ignore
			local hit = workspace:Raycast(root.Position, Vector3.new(0, -600, 0), params)
			if hit then
				local fallTime = math.clamp((root.Position.Y - hit.Position.Y) / 60, 0.4, 1.6)
				local goal = CFrame.new(hit.Position + Vector3.new(0, (target:GetAttribute("Size") or 6) * 0.15, 0)) * root.CFrame.Rotation
				game:GetService("TweenService"):Create(root, TweenInfo.new(fallTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = goal }):Play()
			end
		end
	end)
	task.delay(10, function()
		if target.Parent then
			DinoService.Despawn(target)
		end
	end)
end

-- Capture -----------------------------------------------------------------------------------------------

-- v153 capture eggs (see capture()). Themed look-alikes ("Pirate_Gallimimus") count as the plain kind.
local EGG_CHANCE = { Common = 0.12, Rare = 0.06, Epic = 0.03, Legendary = 0.01 }
function HuntService.CaptureEgg(player: Player, species: string, firstCatch: boolean)
	local Nursery = require(Shared.Config.Nursery)
	local base = string.match(species, "^%a+_(%a+)$") or species
	local egg
	for _, e in Nursery.Eggs do
		if e.Species == base then
			egg = e
		end
	end
	if not egg then
		return
	end
	if not firstCatch and math.random() > (EGG_CHANCE[egg.Rarity] or 0.05) then
		return
	end
	local open = require(Services.LevelService).CheckFeature(player, "Nursery", "The Dino Nursery")
	if not open then
		return
	end
	local NurseryService = require(Services.NurseryService)
	if NurseryService.GiveEgg(player, base) then
		NurseryService.Publish(player)
		Net.Get("Notify"):FireClient(player, { Kind = "RareDrop", Text = `{string.upper(egg.Name)} EGG! Hatch it in PETS!`, Rarity = egg.Rarity })
	else
		RewardService.Toast(player, `It left an egg, but your nests are full! Go to PETS.`, "Reward")
	end
end

local function capture(target: Model, player: Player)
	local d = DinoService.Get(target)
	if not d or d.Dead or (target:GetAttribute("SleepingUntil") or 0) < workspace:GetServerTimeNow() then
		return
	end
	d.Dead = true
	local def = d.Def
	local species = d.Species
	local isNight = DayNightService.IsNight()
	local powerBonus = 1 + ((d.Model:GetAttribute("Power") or 1) - 1) * 0.5
	local credits = math.floor(def.Payout * powerBonus * DinosConfig.CaptureMultiplier * payoutMult(player, species, "Capture"))
	RewardService.Grant(player, { Credits = credits }, "Capture", { Text = `CAPTURED: {def.DisplayName}` })
	ProgressionService.AddXP(player, math.floor(credits * DinosConfig.XPPerCredit), "Capture")
	local firstCatch = false
	journal(player, species, function(e)
		firstCatch = (e.Tranqs or 0) == 0
		e.Tranqs += 1
	end)
	local data = DataService.GetData(player)
	if data then
		data.Stats.Captures += 1
	end
	-- v153: a capture can leave its EGG for your Dino Nursery (hatch it, raise it as your pet).
	-- Your first catch of each kind always does; after that it's a small lucky chance.
	if not d.Owner and not target:GetAttribute("Minion") then
		task.spawn(HuntService.CaptureEgg, player, species, firstCatch)
	end
	-- a live capture gives a clean sample: 3x the DNA of a kill
	if not d.Owner and not target:GetAttribute("Minion") then
		HuntService.AddDNA(player, species, 3, target:GetAttribute("Theme"))
	end
	Net.Get("Feed"):FireAllClients({ Text = `{player.DisplayName} captured a {def.DisplayName} (+{credits} Coins)`, Color = Color3.fromRGB(90, 200, 255) })
	Net.Get("ItemFx"):FireAllClients("Capture", target:GetPivot().Position, { Size = def.Size })
	HuntService.Captured:Fire(player, species, isNight)
	task.delay(0.6, function()
		DinoService.Despawn(target)
	end)
end

-- Sleeping dinos are captured by holding E next to them (client UI in DinoClient);
-- the server checks the dino is asleep and the player is close enough.
local function onSlept(target: Model, sedatedBy: Player?)
	local d = DinoService.Get(target)
	if not d then
		return
	end
	if d.Def.Danger == "Apex" then
		target:SetAttribute("SleepingUntil", 0) -- Apex shrug off full sedation
		return
	end
	target:SetAttribute("Capturable", true)
	if sedatedBy then
		-- (one sentence: phones show only the first one)
		RewardService.Toast(sedatedBy, `{target:GetAttribute("DisplayName") or d.Def.DisplayName} is ASLEEP! Go catch it!`, "Reward")
	end
end

local function onCaptureRequest(player: Player, model: any)
	if typeof(model) ~= "Instance" or not model:IsA("Model") then
		return
	end
	local d = DinoService.Get(model)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not d or not root or not model:GetAttribute("Capturable") then
		return
	end
	local reach = 14 + d.Def.Size * 0.8
	if (model:GetPivot().Position - root.Position).Magnitude > reach then
		return
	end
	capture(model, player)
end

-- Photos / scans / sightings -------------------------------------------------------------------------

local lastPhoto: { [Player]: number } = {}

local function onPhoto(player: Player, model: any)
	if typeof(model) ~= "Instance" or not model:IsA("Model") then
		return
	end
	local d = DinoService.Get(model)
	local head = player.Character and player.Character:FindFirstChild("Head") :: BasePart?
	if not d or d.Dead or not head or os.clock() - (lastPhoto[player] or 0) < 2 then
		return
	end
	if (d.Root.Position - head.Position).Magnitude > 180 then
		return
	end
	lastPhoto[player] = os.clock()
	journal(player, d.Species, function(e)
		e.Photos += 1
		e.Seen = true
	end)
	-- v158: photos have a job now: a photo of a wild dino is a DNA sample (one per dino you snap, so a
	-- peaceful Guardian-to-be can collect a dino without hurting any). Pets and summons don't count.
	local model = d.Model
	local snapped = model:GetAttribute("PhotoBy") or ""
	local tag = `,{player.UserId},`
	local data = DataService.GetData(player)
	local owned = data ~= nil and data.DinoSpecies[d.Species] == true
	if not owned and not d.Owner and not model:GetAttribute("Minion") and not string.find(snapped, tag, 1, true) then
		model:SetAttribute("PhotoBy", (if snapped == "" then "," else snapped) .. `{player.UserId},`)
		HuntService.AddDNA(player, d.Species, 1, model:GetAttribute("Theme"))
	elseif owned then
		RewardService.Toast(player, `PHOTO LOGGED: {model:GetAttribute("DisplayName") or d.Def.DisplayName}. You can already play as it!`, "Reward")
	else
		RewardService.Toast(player, `PHOTO LOGGED: {model:GetAttribute("DisplayName") or d.Def.DisplayName} (already photographed: find another one for DNA)`, "Reward")
	end
	HuntService.Photographed:Fire(player, d.Species)
end

local function sightingsLoop()
	while true do
		task.wait(3)
		for _, player in Players:GetPlayers() do
			local data = DataService.GetData(player)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if data and root then
				for _, d in DinoService.All() do
					local e = data.Journal[d.Species]
					if not (e and e.Seen) and (d.Root.Position - root.Position).Magnitude < 90 then
						journal(player, d.Species, function(entry)
							entry.Seen = true
						end)
					end
				end
			end
		end
	end
end

function HuntService.Init()
	DamageService.Killed:Connect(onKilled)
	DamageService.Slept:Connect(onSlept)
	ItemService.Scanned:Connect(function(player, targets)
		for _, target in targets do
			local d = DinoService.Get(target)
			if d then
				journal(player, d.Species, function(e)
					e.Scanned = true
					e.Seen = true
				end)
			end
		end
	end)
	Net.OnServerEvent("Photo", 1, 3, onPhoto)
	Net.OnServerEvent("Capture", 1, 3, onCaptureRequest)
	Players.PlayerRemoving:Connect(function(p)
		lastPhoto[p] = nil
	end)
	task.spawn(sightingsLoop)
end

return HuntService
