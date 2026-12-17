-- DebugService: Studio-only test commands (F2 panel on the client).
-- Does nothing in live servers, even if Config.Game.DEBUG is left on.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.Config.Game)
local DayNightConfig = require(Shared.Config.DayNight)
local Net = require(Shared.Modules.Net)

local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local DayNightService = require(Services.DayNightService)
local WeatherService = require(Services.WeatherService)
local EffectsService = require(Services.EffectsService)

local DebugService = {}

DebugService.Enabled = RunService:IsStudio() and GameConfig.DEBUG == true

-- A big walking block that tests the footstep camera rumble until real dinos exist.
local function spawnRumbler(player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local model = Instance.new("Model")
	model.Name = "DebugRumbler"
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = Vector3.new(10, 14, 26)
	body.Color = Color3.fromRGB(60, 72, 50)
	body.Material = Enum.Material.Slate
	body.Anchored = true
	body.CanCollide = false
	body.Parent = model
	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(7, 7, 9)
	head.Color = Color3.fromRGB(70, 84, 58)
	head.Material = Enum.Material.Slate
	head.Anchored = true
	head.CanCollide = false
	head.Parent = model
	model.PrimaryPart = body
	model:SetAttribute("ShakeSize", 30) -- same scale as Dinos.Size
	model:SetAttribute("StepInterval", 0.85)
	CollectionService:AddTag(model, "BigFootsteps")
	model.Parent = workspace

	local center = root.Position
	local radius = 55
	local angle = 0
	local started = os.clock()
	local connection
	connection = RunService.Heartbeat:Connect(function(dt)
		if os.clock() - started > 45 or not model.Parent then
			connection:Disconnect()
			model:Destroy()
			return
		end
		angle += dt * 0.22
		local pos = center + Vector3.new(math.cos(angle) * radius, 7, math.sin(angle) * radius)
		local forward = Vector3.new(-math.sin(angle), 0, math.cos(angle))
		local cf = CFrame.lookAt(pos, pos + forward)
		body.CFrame = cf
		head.CFrame = cf * CFrame.new(0, 4, -16)
	end)

	EffectsService.ShakeAt(center, 0.6, 160) -- "roar" on spawn
end

local commands: { [string]: (Player, any) -> () } = {
	GiveCurrency = function(player, args)
		if type(args) == "table" and type(args.Kind) == "string" and type(args.Amount) == "number" then
			DataService.AddCurrency(player, args.Kind, math.floor(args.Amount), "Debug")
		end
	end,
	SkipSeconds = function(_, seconds)
		if type(seconds) == "number" then
			DayNightService.Skip(math.clamp(seconds, 1, 3600))
		end
	end,
	NextPhase = function()
		local info = DayNightService.GetPhaseInfo()
		DayNightService.SetPhase(info.NextName, 0)
	end,
	SetPhase = function(_, name)
		for _, phase in DayNightConfig.Phases do
			if phase.Name == name then
				DayNightService.SetPhase(name, 0)
			end
		end
	end,
	BloodMoon = function()
		DayNightService.TriggerBloodMoon(true)
	end,
	SetWeather = function(_, args)
		if type(args) == "table" and type(args.Biome) == "string" and type(args.Type) == "string" then
			WeatherService.Set(args.Biome, args.Type)
		end
	end,
	SpawnRumbler = function(player)
		spawnRumbler(player)
	end,
	Hurt = function(player, amount)
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid and type(amount) == "number" then
			humanoid:TakeDamage(math.clamp(amount, 0, 1000))
		end
	end,
	-- v99: finish every egg, make every nursery pet hungry, make the free crate ready; optional {PetXP = n}
	NurseryRush = function(player, args)
		local data = DataService.GetData(player)
		if not data then
			return
		end
		for _, nest in data.Nursery.Nests do
			if nest.Species then
				nest.HatchAt = 0
			end
		end
		for _, pet in data.Nursery.Pets do
			pet.LastFed = 0
		end
		data.FreeCrate.NextAt = 0
		player:SetAttribute("CrateReadyAt", 0)
		local NurseryService = require(script.Parent.NurseryService)
		if type(args) == "table" and type(args.PetXP) == "number" then
			for id in data.Nursery.Pets do
				NurseryService.AddXP(player, id, args.PetXP)
			end
		end
		NurseryService.Publish(player)
	end,
	Heal = function(player)
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.Health = humanoid.MaxHealth
		end
	end,
	GiveGadget = function(player, id)
		local data = DataService.GetData(player)
		if data and type(id) == "string" then
			data.Gadgets[id] = true
			DataService.Replicate(player, "Gadgets")
		end
	end,
	SpawnSupplyDrop = function()
		require(Services.SupplyDropService).SpawnDrop()
	end,
	-- Teleport to a landmark id or biome name.
	Teleport = function(player, target)
		local character = player.Character
		if not character or type(target) ~= "string" then
			return
		end
		local pos: Vector2?
		for _, l in require(Shared.Config.Landmarks) do
			if l.Id == target then
				pos = l.Pos + Vector2.new(0, 70)
			end
		end
		local biome = require(Shared.Config.Biomes).List[target]
		if biome then
			pos = biome.Center
		end
		if pos then
			local y = require(Shared.Modules.WorldShape).Height(pos.X, pos.Y)
			player:SetAttribute("MoveGraceUntil", workspace:GetServerTimeNow() + 3)
			character:PivotTo(CFrame.new(pos.X, y + 8, pos.Y))
		end
	end,
	ResetProgress = function(player)
		local data = DataService.GetData(player)
		if data then
			data.Landmarks, data.FieldLogs, data.MapRevealed = {}, {}, ""
			DataService.Replicate(player, "Landmarks")
			DataService.Replicate(player, "FieldLogs")
			DataService.Replicate(player, "MapRevealed")
		end
	end,
	GiveAllItems = function(player)
		local data = DataService.GetData(player)
		if not data then
			return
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
		for _, key in { "Weapons", "Gadgets", "Consumables" } do
			DataService.Replicate(player, key)
		end
	end,
	GiveMaterials = function(player)
		-- 20 of every crafting material (v92)
		local gains = {}
		for id in require(Shared.Config.Loot).Materials do
			gains[id] = 20
		end
		require(ServerScriptService.Server.Services.LootService).AddMaterials(player, gains, "Debug")
	end,
	GiveRod = function(player, rodId)
		-- v138: own a fishing rod (no id = the Reed Rod)
		local data = DataService.GetData(player)
		local id = if type(rodId) == "string" then rodId else "ReedRod"
		if data and require(Shared.Config.Fishing).Rods[id] then
			data.Fishing.Rods[id] = true
			DataService.Replicate(player, "Fishing")
		end
	end,
	FishCatch = function(player, args)
		-- v159: land a fish now: args = "Coelacanth" or { Id, Size, Golden }
		local a = if type(args) == "table" then args else { Id = args }
		require(Services.FishingService).DebugCatch(player, a.Id, tonumber(a.Size), a.Golden == true)
	end,
	GiveGeodes = function(player, n)
		-- v159: geodes to crack at a Pickaxe Stand
		local data = DataService.GetData(player)
		if data then
			data.Mining = data.Mining or {}
			data.Mining.Geodes = (data.Mining.Geodes or 0) + (tonumber(n) or 5)
			DataService.Replicate(player, "Mining")
		end
	end,
	GivePickaxe = function(player, pickId)
		-- v113: own + equip a pickaxe (no id = the best one)
		require(ServerScriptService.Server.Services.MiningService).GivePickaxe(player, if type(pickId) == "string" then pickId else "VoidPick")
	end,
	BossLoot = function(player, bossId)
		-- roll a night boss' rewards without killing it (v92)
		require(ServerScriptService.Server.Services.LootService).BossReward(player, if type(bossId) == "string" then bossId else "ThornjawRex", "Test Boss")
	end,
	Loadout = function(player, name)
		local loadouts = {
			Guns = { "BambooPopper", "ThornBow", "Blunderbuss", "JellyBeanBlaster", "DartStorm", "GlacierLance", "MoltenCoreRifle" },
			Special = { "BeehiveLauncher", "LullabyConch", "SkippingCannon", "SharkHarpoon", "GumballBouncer", "CandyBomb", "BottleRocket", "WindUpWalker", "BlizzardCannon", "AuroraBeam", "DragonsBreath", "MeteorMortar" },
			Melee = { "LeafbladeMachete", "AnchorSmasher", "LollipopHammer", "SpringPunch", "FrostbiteGreatsword", "VolcanoGreataxe" },
			Gadgets = { "MotionScanner", "GrappleHook", "NightVision", "MedSyringe", "AutoTurret" },
			Throwables = { "Flashbang", "SmokeBomb", "TarGrenade", "TripwireSnare", "FencePost" },
		}
		-- v143: one loadout per biome ("Fernwood", "Riverbend", ... = that biome's weapons)
		if type(name) == "string" and not loadouts[name] then
			local Weapons = require(Shared.Config.Weapons)
			local list = {}
			for _, id in Weapons.ShopOrder do
				if Weapons.List[id].Biome == name then
					table.insert(list, id)
				end
			end
			if #list > 0 then
				loadouts[name] = list
			end
		end
		if loadouts[name] then
			require(Services.WeaponService).SetHotbar(player, loadouts[name])
		end
	end,
	UpgradeEquipped = function(player)
		local id = require(Services.WeaponService).GetEquipped(player)
		DataService.AddCurrency(player, "Amber", 1000, "Debug")
		DataService.AddCurrency(player, "Credits", 50000, "Debug")
		require(Services.WeaponService).Upgrade(player, id)
	end,
	SpawnTarget = function(player)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		local base = root.CFrame * CFrame.new(0, 0, -30)
		local function build()
			local m = Instance.new("Model")
			m.Name = "TrainingTarget"
			local function part(name, size, offset, zone, color)
				local p = Instance.new("Part")
				p.Name = name
				p.Size = size
				p.CFrame = base * offset
				p.Anchored = true
				p.Color = color
				p.Material = Enum.Material.SmoothPlastic
				p:SetAttribute("Zone", zone)
				p.Parent = m
				return p
			end
			local body = part("Body", Vector3.new(5, 5, 10), CFrame.new(0, 4, 0), "Body", Color3.fromRGB(90, 110, 70))
			part("Belly", Vector3.new(4, 1.2, 7), CFrame.new(0, 1.2, 0), "Belly", Color3.fromRGB(200, 170, 120))
			part("Head", Vector3.new(3, 3, 4), CFrame.new(0, 6, -7), "Head", Color3.fromRGB(220, 90, 60))
			part("Tail", Vector3.new(1.6, 1.6, 8), CFrame.new(0, 4, 9), "Tail", Color3.fromRGB(90, 110, 70))
			for _, x in { -1.5, 1.5 } do
				part("Leg", Vector3.new(1.4, 3, 1.4), CFrame.new(x, 0.5, 0), "Body", Color3.fromRGB(70, 90, 60))
			end
			m.PrimaryPart = body
			m:SetAttribute("Health", 600)
			m:SetAttribute("MaxHealth", 600)
			m:SetAttribute("Size", 8)
			m:SetAttribute("Species", "Training Target")
			CollectionService:AddTag(m, "Damageable")
			local gui = Instance.new("BillboardGui")
			gui.Size = UDim2.fromOffset(200, 40)
			gui.StudsOffset = Vector3.new(0, 6, 0)
			gui.AlwaysOnTop = true
			gui.Parent = body
			local label = Instance.new("TextLabel")
			label.Size = UDim2.fromScale(1, 1)
			label.BackgroundTransparency = 1
			label.TextColor3 = Color3.new(1, 1, 1)
			label.TextStrokeTransparency = 0
			label.TextScaled = true
			label.Parent = gui
			local function refresh()
				local status = {}
				local t = workspace:GetServerTimeNow()
				for _, a in { "StunnedUntil", "RootedUntil", "SlowUntil", "SleepingUntil", "EncasedUntil", "StaggerUntil", "ScaredUntil" } do
					if (m:GetAttribute(a) or 0) > t then
						table.insert(status, (string.gsub(a, "Until", "")))
					end
				end
				if m:GetAttribute("Burning") then table.insert(status, "Burning") end
				if m:GetAttribute("Bleeding") then table.insert(status, "Bleeding") end
				label.Text = `HP {math.floor(m:GetAttribute("Health"))}/600  SED {math.floor(m:GetAttribute("Sedation") or 0)}\n{table.concat(status, " ")}`
			end
			refresh()
			m.AttributeChanged:Connect(refresh)
			m.Parent = workspace
			task.spawn(function()
				while m.Parent do
					task.wait(0.5)
					refresh()
					if (m:GetAttribute("Health") or 0) <= 0 then
						task.wait(2)
						m:Destroy()
						build()
					end
				end
			end)
		end
		build()
	end,
	SpawnDino = function(player, species)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local def = type(species) == "string" and require(Shared.Config.Dinos).List[species]
		if not root or not def then
			return
		end
		local DinoService = require(Services.DinoService)
		if def.Danger == "Apex" then
			DinoService.Spawn(species, root.Position + root.CFrame.LookVector * 90)
			return
		end
		local group = {}
		local n = def.GroupSize[2]
		for i = 1, n do
			local offset = root.CFrame.LookVector * 60 + Vector3.new(math.random(-8, 8), 0, math.random(-8, 8))
			DinoService.Spawn(species, root.Position + offset, { Group = group, GroupIndex = i })
		end
	end,
	SedateNearest = function(player)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		local best, bestDist = nil, 120
		for model in require(Services.DinoService).All() do
			local d = (model:GetPivot().Position - root.Position).Magnitude
			if d < bestDist then
				best, bestDist = model, d
			end
		end
		if best then
			require(Services.DamageService).Sedate(best, 1000, player)
		end
	end,
	KillDinos = function()
		local DinoService = require(Services.DinoService)
		for model, d in DinoService.All() do
			if not d.Owner then
				DinoService.Despawn(model)
			end
		end
	end,
	-- +10 class levels and a full ultimate bar for testing skill trees
	LevelUp = function(player)
		local data = DataService.GetData(player)
		if not data then
			return
		end
		local entry = data.Classes.Owned[data.Classes.Active]
		entry.Level = math.min(40, entry.Level + 10)
		entry.Points += 10
		DataService.Replicate(player, "Classes")
		player:SetAttribute("ClassLevel", entry.Level)
		player:SetAttribute("UltCharge", 1)
	end,
	-- research + unlock a species for Dino Mode testing
	UnlockGenome = function(player, species)
		local data = DataService.GetData(player)
		if data and type(species) == "string" then
			data.Journal[species] = { Seen = true, Scanned = true, Kills = 10, Tranqs = 5, Photos = 1, Milestones = { Kill10 = true, Tranq5 = true, Photo1 = true } }
			data.DinoSpecies[species] = true
			DataService.Replicate(player, "Journal")
			DataService.Replicate(player, "DinoSpecies")
		end
	end,
	-- complete every daily contract and the current weekly step
	CompleteQuests = function(player)
		local QuestService = require(script.Parent.QuestService)
		local Quests = require(ReplicatedStorage.Shared.Config.Quests)
		local data = DataService.GetData(player)
		if not data then
			return
		end
		for _, c in data.Contracts.List do
			local def = Quests.DailyPool[c.Pool]
			QuestService.Record(player, def.Type, { Species = def.Species, Night = true, Amount = def.Need })
		end
		local step = Quests.Weekly.Steps[data.Weekly.Step]
		if step then
			local species = if step.Danger == "Mutant" then "ShadowbackAllosaurus" else nil
			QuestService.Record(player, step.Type, { Species = species, Night = true, Amount = step.Need })
		end
	end,
	ResetQuests = function(player)
		local data = DataService.GetData(player)
		if data then
			data.Contracts.Day = 0
			data.Weekly.Week = 0
			data.DailyStreak.LastClaimDay -= 1
			require(script.Parent.QuestService).Record(player, "None")
			require(script.Parent.QuestService).RefreshStreak(player)
			DataService.Replicate(player, "Contracts")
			DataService.Replicate(player, "Weekly")
		end
	end,
	-- run a dev product / pass through the real receipt path (fake purchase id)
	Buy = function(player, args)
		local key, purchaseId = args, nil
		if type(args) == "table" then
			key, purchaseId = args[1], args[2]
		end
		local decision = require(script.Parent.MonetizationService).DebugBuy(player, key, purchaseId)
		print("[Debug] Buy", key, purchaseId, "->", decision)
		player:SetAttribute("DebugLastBuy", tostring(decision))
	end,
	-- spawn tonight's boss now (optional boss id), right next to you for testing if `near`
	NightBoss = function(player, id)
		local DinoService = require(script.Parent.DinoService)
		local existing = DinoService.GetNightBoss()
		if existing and existing.Parent then
			DinoService.Despawn(existing)
			task.wait(0.6)
		end
		DinoService.SpawnNightBoss(if type(id) == "string" then id else nil, false)
	end,
	-- make tonight's boss use one of its powers on you right now (BossPowers.Sets power name)
	BossPower = function(player, name)
		local DinoService = require(script.Parent.DinoService)
		local boss = DinoService.GetNightBoss()
		if boss and boss.Parent and type(name) == "string" then
			player:SetAttribute("DebugLastBossPower", tostring(DinoService.ForceBossPower(boss, player, name)))
		end
	end,
	-- v132: the nearest wild creature uses one of its moves (CreatureMoves key or name), e.g. "HornCharge"
	CreatureMove = function(player, name)
		local DinoService = require(script.Parent.DinoService)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or type(name) ~= "string" then
			return
		end
		local best, bd = nil, 200
		for model, d in DinoService.All() do
			if not d.Owner and not d.Dead and model.PrimaryPart then
				local dist = (model.PrimaryPart.Position - root.Position).Magnitude
				if dist < bd then
					best, bd = model, dist
				end
			end
		end
		player:SetAttribute("DebugLastCreatureMove", if best then `{best.Name}:{DinoService.ForceCreatureMove(best, player, name)}` else "none")
	end,
	NightBossNearMe = function(player)
		local DinoService = require(script.Parent.DinoService)
		local boss = DinoService.GetNightBoss()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if boss and boss.PrimaryPart and root then
			local p = root.Position + root.CFrame.LookVector * 45
			boss:PivotTo(CFrame.new(p.X, boss.PrimaryPart.Position.Y - (boss.PrimaryPart.Position.Y - p.Y) + 6, p.Z))
			local d = DinoService.Get(boss)
			if d then
				d.Align.Position = boss.PrimaryPart.Position
			end
		end
	end,
	ToggleGate = function(player)
		local BaseService = require(script.Parent.BaseService)
		BaseService.SetGate(not BaseService.IsGateOpen(), player)
	end,
	-- teleport to a biome's camp
	Camp = function(player, biome)
		local WorldShape = require(Shared.Modules.WorldShape)
		local floor = type(biome) == "string" and WorldShape.CampFloor(biome)
		local character = player.Character
		if floor and character then
			player:SetAttribute("MoveGraceUntil", workspace:GetServerTimeNow() + 3)
			character:PivotTo(CFrame.new(floor + Vector3.new(0, 6, 4)))
		end
	end,
	GiveCargo = function(player)
		require(script.Parent.CargoService).Add(player, { Amber = 30, Fossils = 3, FossilValue = 810, Shards = 2 }, "DEBUG")
	end,
	-- drop a small, a medium and a huge dino inside the base yard
	IntruderTest = function(player)
		local DinoService = require(script.Parent.DinoService)
		DinoService.Spawn("Compsognathus", Vector3.new(-30, 0, 860))
		DinoService.Spawn("Velociraptor", Vector3.new(30, 0, 860))
		DinoService.Spawn("Utahraptor", Vector3.new(0, 0, 870))
		DinoService.Spawn("TyrannusRex", Vector3.new(0, 0, 840))
	end,
	RefreshBoards = function()
		require(script.Parent.LeaderboardService).Refresh()
	end,
	FullUlt = function(player)
		player:SetAttribute("UltCharge", 1)
	end,
	Threat = function(player)
		player:SetAttribute("Threat", 1)
		task.delay(5, function()
			player:SetAttribute("Threat", 0)
		end)
	end,
	FeedTest = function(player)
		Net.Get("Feed"):FireAllClients({ Text = `{player.DisplayName} captured a Triceratops (+45 CR)`, Color = Color3.fromRGB(80, 220, 160) })
	end,
	Explosion = function(player)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			EffectsService.ShakeAt((root :: BasePart).Position + Vector3.new(20, 0, 0), 0.9, 80)
		end
	end,
	-- v138 Explorer Level
	ExplorerXP = function(player, amount)
		require(script.Parent.LevelService).AddXP(player, tonumber(amount) or 1000, "Debug", { Raw = true })
	end,
	ExplorerLevel = function(player, level)
		require(script.Parent.LevelService).SetLevel(player, tonumber(level) or 1, true)
	end,
	-- back to a brand-new Level 1 account (no kept biomes, no catch-up)
	ExplorerReset = function(player)
		local data = DataService.GetData(player)
		if data then
			data.Explorer = { Level = 1, XP = 0, Total = 0, Unlocked = {}, Migrated = true }
			local LevelService = require(script.Parent.LevelService)
			LevelService.Mirror(player, data)
			DataService.Replicate(player, "Explorer")
		end
	end,
	-- redo the one-time catch-up for this save (what an existing player gets on their first v138 join)
	ExplorerMigrate = function(player)
		local data = DataService.GetData(player)
		if data then
			data.Explorer = { Level = 1, XP = 0, Total = 0, Unlocked = {}, Migrated = false }
			local LevelService = require(script.Parent.LevelService)
			LevelService.Migrate(player, data)
			LevelService.Mirror(player, data)
			DataService.Replicate(player, "Explorer")
		end
	end,
	ExplorerInfo = function(player)
		local data = DataService.GetData(player)
		if data then
			player:SetAttribute("DebugExplorer", game:GetService("HttpService"):JSONEncode(data.Explorer))
		end
	end,
	-- v154 playtime gifts: "GiftTime 300" sets today's played seconds ("GiftTime 0" also resets claims)
	GiftTime = function(player, arg)
		local data = DataService.GetData(player)
		if data and data.PlayGifts then
			local s = tonumber(arg) or 0
			data.PlayGifts.Day = os.time() // 86400
			data.PlayGifts.Seconds = s
			if s == 0 then
				data.PlayGifts.Claimed = 0
			end
			player:SetAttribute("GiftReadyAt", nil) -- (re-published on the next 5 s tick)
		end
	end,
	-- v138 Journey: "JourneySet 2:3" jumps to chapter 2 step 3 ("JourneySet 1" = the start)
	JourneySet = function(player, arg)
		local data = DataService.GetData(player)
		if data then
			local c, s = string.match(tostring(arg or "1"), "^(%d+):?(%d*)$")
			data.Journey = { Chapter = tonumber(c) or 1, Step = tonumber(s) or 1, Progress = 0 }
			require(script.Parent.JourneyService).Check(player)
			player:SetAttribute("Journey", `{data.Journey.Chapter}:{data.Journey.Step}:0`)
		end
	end,
	-- count one of the current goal's kind (Kill, Mine, Fish, ...) as if it happened
	JourneyTick = function(player, arg)
		local data = DataService.GetData(player)
		local def = data and require(game.ReplicatedStorage.Shared.Config.Journey).Step(data.Journey.Chapter, data.Journey.Step)
		if def then
			require(script.Parent.JourneyService).Progress(player, def.Kind, tonumber(arg) or 1, {
				Biome = def.Biome, Species = def.Species, Night = def.Night, Cave = def.Cave, Zone = def.Zone,
			})
		end
	end,
	-- v139 Rebirths: "RebirthTokens 10" adds tokens, "RebirthNow" rebirths at once (whatever the level),
	-- "RebirthInfo" puts the rebirth record in the DebugRebirth attribute
	RebirthTokens = function(player, n)
		require(script.Parent.RebirthService).AddTokens(player, math.floor(tonumber(n) or 10))
	end,
	RebirthNow = function(player)
		local LevelService = require(script.Parent.LevelService)
		if LevelService.Level(player) < 40 then
			LevelService.SetLevel(player, 40, false)
		end
		require(script.Parent.RebirthService).Rebirth(player)
	end,
	RebirthInfo = function(player)
		local data = DataService.GetData(player)
		if data then
			player:SetAttribute("DebugRebirth", game:GetService("HttpService"):JSONEncode(data.Rebirth))
		end
	end,
	-- v144: play the opening cutscene again
	ResetIntro = function(player)
		require(script.Parent.IntroService).Reset(player)
	end,
}

function DebugService.Init()
	if not DebugService.Enabled then
		return
	end
	ReplicatedStorage:SetAttribute("DebugEnabled", true)
	Net.OnServerEvent("DebugCommand", 5, 10, function(player, name, args)
		local command = type(name) == "string" and commands[name]
		if command then
			command(player, args)
		end
	end)
	print("[PRIMAL HOUR] Debug commands enabled (Studio). Press F2 in-game for the panel.")
end

return DebugService
