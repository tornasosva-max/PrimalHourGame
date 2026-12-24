-- DinoModeService: Primal Serum. Players become a researched species.
--
-- The player keeps their Humanoid (smooth movement, camera) but the avatar is hidden
-- and a DinoBuilder model is welded on. The character is tagged Damageable with
-- Health/MaxHealth attributes, so Rangers' weapons hit it like any dino (weak points
-- included). AI dinos ignore dino players. Death sends you back to the outpost as a
-- Ranger with a cooldown before you can inject again.
--
-- Sides: Guardian (Good, blue eyes) can't hurt Rangers and can't be hurt by them; it fights
-- wild dinos and heals Rangers around it. Rogue (Bad, red eyes) hunts Rangers. Switch with G.
-- Evolution: each species levels up (XP from fighting / healing). Levels give stat points for
-- Speed, Damage and Durability (Config.DinoMode.Stats), saved per species in data.DinoLevels.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local DinosConfig = require(Shared.Config.Dinos)
local DinoMode = require(Shared.Config.DinoMode)
local DinoBuilder = require(Shared.Modules.DinoBuilder)
local Net = require(Shared.Modules.Net)

local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local DamageService = require(Services.DamageService)
local DayNightService = require(Services.DayNightService)
local EffectsService = require(Services.EffectsService)
local HazardService = require(Services.HazardService)
local PetService = require(Services.PetService)
local RewardService = require(Services.RewardService)

local Dinos = DinosConfig.List
local Levels = DinoMode.Levels

local DinoModeService = {}

type Tally = { Hits: number, Damage: number, Healed: number }
type Session = {
	Species: string, Hunger: number, Cooldowns: { [number]: number }, ShellUntil: number, Downed: { [Player]: boolean },
	Side: string, SideAt: number, DamageMult: number, Tally: Tally?, BiteCount: number?,
	Character: Model?,
	Dir: Vector3?, Type: string?, Aim: Vector3?, -- v168: the attack that is running: where to, which one
	Pushed: { [Model]: number }?,
	Free: boolean?, Began: number?, Kills: number?, Total: number?, -- v168: the free T-Rex turn and its score
}
local sessions: { [Player]: Session } = {}
local deathCooldown: { [Player]: number } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function result(ok: boolean, message: string, missing: any?)
	return { Ok = ok, Message = message, Missing = missing }
end

local function researched(data, species: string, full: boolean): boolean
	local e = data.Journal[species]
	if not e then
		return false
	end
	if full then
		for _, m in DinosConfig.Milestones do
			if not (e.Milestones and e.Milestones[m.Id]) then
				return false
			end
		end
		return true
	end
	return e.Scanned or (e.Kills or 0) > 0 or (e.Tranqs or 0) > 0 or (e.Photos or 0) > 0
end

local function cap(): number
	local c = DinoMode.Cap
	return c.Base + math.floor(#Players:GetPlayers() / c.PerPlayers) + (if DayNightService.IsNight() then c.NightBonus else 0)
end

function DinoModeService.IsDino(player: Player): boolean
	return sessions[player] ~= nil
end

local function rootOf(player: Player): BasePart?
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function isRanger(p: Player): boolean
	local c = p.Character
	return c ~= nil and not c:GetAttribute("IsDino")
end

-- Evolution ----------------------------------------------------------------------------------------------

local function levelEntry(data, species: string)
	data.DinoLevels = data.DinoLevels or {}
	local e = data.DinoLevels[species]
	if not e then
		e = { Level = 1, XP = 0, Points = 0, Speed = 0, Damage = 0, Durability = 0 }
		data.DinoLevels[species] = e
	end
	return e
end

local function publishLevel(player: Player, e)
	player:SetAttribute("DinoLevel", e.Level)
	player:SetAttribute("DinoXP", e.XP)
	player:SetAttribute("DinoXPNeed", if e.Level >= Levels.Max then 0 else DinoMode.XPForLevel(e.Level))
	player:SetAttribute("DinoPoints", e.Points)
end

-- Applies the species' stat points to the live dino (speed, health, damage, resistance).
local function applyStats(player: Player, s: Session)
	local data = DataService.GetData(player)
	local character = player.Character
	if not data or not character then
		return
	end
	-- (the free turn is a strong ready-made T-Rex; nothing of it is saved)
	local F = DinoMode.Free
	local e = if s.Free then { Level = F.Level, XP = 0, Points = 0, Speed = F.Speed, Damage = 0, Durability = F.Durability } else levelEntry(data, s.Species)
	local def = Dinos[s.Species]
	local M = DinoMode.Movement
	local speedMult = 1 + e.Speed * 0.025
	local walk = math.clamp(def.Speed.Walk * M.WalkMult, M.MinWalk, M.MaxWalk) * speedMult
	local run = math.clamp(def.Speed.Run * M.RunMult, M.MinRun, M.MaxRun) * speedMult
	character:SetAttribute("DinoWalk", walk)
	character:SetAttribute("DinoRun", run)
	character:SetAttribute("DinoStaminaDrain", M.SprintDrain * math.max(0.5, 1 - e.Speed * 0.02))
	local rarity = DinoMode.Rarity[def.Danger] or DinoMode.Rarity.Docile
	s.DamageMult = (1 + e.Damage * 0.05) * rarity.Power
	character:SetAttribute("DinoRarity", rarity.Name)
	local form = character:FindFirstChild("DinoForm")
	if form then
		form:SetAttribute("DinoRarity", rarity.Name) -- Epic / Legendary get a sparkle aura (DinoClient)
	end
	character:SetAttribute("DinoResist", e.Durability * 0.015)
	local baseHp = math.clamp(def.Health * DinoMode.HealthScale, DinoMode.MinHealth, DinoMode.MaxHealth) * rarity.Power
	local maxHp = baseHp * (1 + e.Durability * 0.05)
	local oldMax = character:GetAttribute("MaxHealth") or maxHp
	local hp = character:GetAttribute("Health") or maxHp
	local model = character:FindFirstChild("DinoForm")
	for _, target in { character, model } do
		if target then
			target:SetAttribute("MaxHealth", maxHp)
			target:SetAttribute("Health", math.min(maxHp, hp + math.max(0, maxHp - oldMax)))
			target:SetAttribute("Level", e.Level)
		end
	end
	publishLevel(player, e)
end

local function gainXP(player: Player, amount: number)
	local s = sessions[player]
	local data = DataService.GetData(player)
	if not s or not data or amount <= 0 or s.Free then
		return
	end
	local e = levelEntry(data, s.Species)
	if e.Level >= Levels.Max then
		return
	end
	e.XP += amount
	local leveled = false
	while e.Level < Levels.Max and e.XP >= DinoMode.XPForLevel(e.Level) do
		e.XP -= DinoMode.XPForLevel(e.Level)
		e.Level += 1
		e.Points += Levels.PointsPerLevel
		leveled = true
	end
	if e.Level >= Levels.Max then
		e.XP = 0
	end
	publishLevel(player, e)
	if leveled then
		DataService.Replicate(player, "DinoLevels")
		applyStats(player, s)
		RewardService.Toast(player, `{Dinos[s.Species].DisplayName} reached level {e.Level}! +{Levels.PointsPerLevel} stat points (press P)`, "Reward")
		local root = rootOf(player)
		if root then
			Net.Get("ItemFx"):FireAllClients("DinoLevelUp", root.Position, { Model = player.Character and player.Character:FindFirstChild("DinoForm") })
		end
	end
end

local function invest(player: Player, data, species: string, stat: string)
	if not data.DinoSpecies[species] then
		return result(false, "Unlock this species first.")
	end
	local valid = false
	for _, st in DinoMode.Stats do
		if st.Id == stat then
			valid = true
		end
	end
	if not valid then
		return result(false, "Unknown stat.")
	end
	local e = levelEntry(data, species)
	if e.Points <= 0 then
		return result(false, "No points yet! Fight as this dino.")
	end
	if e[stat] >= Levels.StatMax then
		return result(false, `{stat} is maxed.`)
	end
	e.Points -= 1
	e[stat] += 1
	DataService.Replicate(player, "DinoLevels")
	local s = sessions[player]
	if s and s.Species == species then
		applyStats(player, s)
	end
	return result(true, `{stat} +1`)
end

-- Damage ---------------------------------------------------------------------------------------------------

-- v168: every hit shows at once on the attacker's screen (a burst, the number, KO!)
local function tellHit(attacker: Player, at: Vector3, dealt: number, killed: boolean?)
	Net.Get("ItemFx"):FireClient(attacker, "DinoHit", at, { Damage = math.floor(dealt), Killed = killed == true })
end

-- Damage a Ranger from a Rogue dino player (credits + hunger + XP for the attacker).
local function hurtRanger(attacker: Player, victim: Player, amount: number, tally: Tally?)
	local s = sessions[attacker]
	local c = victim.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not s or s.Side == "Good" or not h or h.Health <= 0 or c:GetAttribute("IsDino") or c:GetAttribute("Downed") or victim:GetAttribute("InCamp") or (victim:GetAttribute("InMainBase") and not attacker:GetAttribute("InMainBase")) then
		return
	end
	amount *= s.DamageMult
	if s.Hunger > 70 then
		amount *= 1 + DinoMode.FedDamageBonus
	end
	local before = h.Health
	c:SetAttribute("LastHitBy", `{attacker.DisplayName} ({Dinos[s.Species].DisplayName})`)
	h:TakeDamage(amount)
	local dealt = before - math.max(0, h.Health)
	if tally and dealt > 0 then
		tally.Hits += 1
		tally.Damage += dealt
	end
	local victimRoot = rootOf(victim)
	if dealt > 0 and victimRoot then
		tellHit(attacker, victimRoot.Position, dealt, c:GetAttribute("Downed") == true or h.Health <= 0)
	end
	local attackerRoot = rootOf(attacker)
	if dealt > 0.5 and attackerRoot then
		Net.Get("PlayerHit"):FireClient(victim, attackerRoot.Position, dealt, Dinos[s.Species].Size)
	end
	s.Hunger = math.min(100, s.Hunger + dealt * DinoMode.HungerPerDamage)
	attacker:SetAttribute("Hunger", s.Hunger)
	local credits = math.floor(dealt * DinoMode.CreditsPerDamage)
	if credits > 0 then
		DataService.AddCurrency(attacker, "Credits", credits, "DinoMode")
	end
	gainXP(attacker, dealt * Levels.XPPerDamage)
	task.delay(0.3, function()
		if c:GetAttribute("Downed") and not s.Downed[victim] then
			s.Downed[victim] = true
			local order = DinosConfig.DangerClasses[Dinos[s.Species].Danger].Order
			RewardService.Grant(attacker, { Credits = DinoMode.DownBonus * order }, "DinoMode", { TimeOfDay = false, Text = `DOWNED {string.upper(victim.DisplayName)}` })
			gainXP(attacker, Levels.XPDown)
			Net.Get("Feed"):FireAllClients({ Text = `{attacker.DisplayName} the {Dinos[s.Species].DisplayName} downed {victim.DisplayName}`, Color = Color3.fromRGB(220, 50, 200) })
		end
	end)
end

-- Damage a wild (AI) dino or other damageable target.
local function hurtWild(attacker: Player, t: Model, amount: number, tally: Tally?)
	local s = sessions[attacker]
	if not s or t == attacker.Character or t:GetAttribute("IsDino") or t:GetAttribute("Ally") then
		return
	end
	local size = t:GetAttribute("Size") or 4
	local at = (if t.PrimaryPart then t.PrimaryPart.Position else t:GetPivot().Position) + Vector3.new(0, size * 0.25, 0)
	local dealt, killed = DamageService.Apply(t, amount * s.DamageMult, { Player = attacker, Kind = "DinoBite" })
	if dealt and dealt > 0 then
		tellHit(attacker, at, dealt, killed)
		s.Total = (s.Total or 0) + dealt
		s.Kills = (s.Kills or 0) + (if killed then 1 else 0)
		-- v168: smaller dinos are thrown back and stumble, so your bite looks as strong as it is
		local mine = math.min(Dinos[s.Species].Size, 30)
		local me = rootOf(attacker)
		s.Pushed = s.Pushed or {}
		if not killed and me and not t:GetAttribute("Boss") and size < mine * 0.9 and os.clock() > ((s.Pushed :: any)[t] or 0) then
			(s.Pushed :: any)[t] = os.clock() + 0.9
			DamageService.Knockback(t, me.Position, math.clamp(mine * 1.7, 12, 46))
			DamageService.Stagger(t, 0.7)
		end
		if tally then
			tally.Hits += 1
			tally.Damage += dealt
		end
		s.Hunger = math.min(100, s.Hunger + dealt * DinoMode.HungerPerDamage * 0.5)
		attacker:SetAttribute("Hunger", s.Hunger)
		gainXP(attacker, dealt * Levels.XPPerDamage)
		if s.Side == "Good" then
			local credits = math.floor(dealt * DinoMode.GuardianCreditsPerDamage)
			if credits > 0 then
				DataService.AddCurrency(attacker, "Credits", credits, "DinoMode")
			end
		end
	end
end

-- v168: attacks are measured from the FEET. (They were measured from the hip: 24 studs up on a T-Rex, so
-- everything standing right in front of you was out of reach and big dinos always missed.)
local function feet(player: Player): Vector3?
	local root = rootOf(player)
	if not root then
		return nil
	end
	local character = player.Character :: Model
	local form = character:FindFirstChild("DinoForm")
	return root.Position - Vector3.new(0, math.max(0, ((form and form:GetAttribute("HipHeight")) or 3) - 3), 0)
end

-- Where a bite closes: on what you aim at, up to one lunge away. (The lunge moves you on your own screen
-- first; the server sees it a moment later, so it must not measure from where you still seem to stand.)
local function jaws(s: Session, from: Vector3, reach: number): Vector3
	local dir = s.Dir :: Vector3
	local far = ((s.Aim :: Vector3 - from) * Vector3.new(1, 0, 1)).Magnitude
	return dir * math.clamp(far, reach * 0.7, reach * 0.7 + math.min(Dinos[s.Species].Size, 30) * 0.8 + 6)
end

-- Everything an attack can hit near a point: Rangers (Rogues only) and wild dinos.
local function hitArea(attacker: Player, position: Vector3, radius: number, damage: number, onRanger: ((Player) -> ())?, count: Tally?)
	local s = sessions[attacker]
	local tally = count or (s and s.Tally)
	for _, p in Players:GetPlayers() do
		local r = rootOf(p)
		if p ~= attacker and r and isRanger(p) and (r.Position - position).Magnitude <= radius and s and s.Side ~= "Good" then
			hurtRanger(attacker, p, damage, tally)
			if onRanger then
				onRanger(p)
			end
		end
	end
	for _, t in DamageService.TargetsInRadius(position, radius) do
		hurtWild(attacker, t, damage, tally)
	end
end

-- Transform -------------------------------------------------------------------------------------------

-- Eye colour shows the side: blue Guardians, red Rogues.
local function paintEyes(model: Instance, side: string)
	local cfg = DinoMode.Sides[side] or DinoMode.Sides.Good
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Eye" then
			d.Color = cfg.Eye
			d.Material = Enum.Material.Neon
			local light = d:FindFirstChildOfClass("PointLight") or Instance.new("PointLight")
			light.Color = cfg.Eye
			light.Range = 6
			light.Brightness = 1.5
			light.Parent = d
		end
	end
end

local function applySide(player: Player, s: Session)
	local character = player.Character
	if not character then
		return
	end
	local cfg = DinoMode.Sides[s.Side]
	local def = Dinos[s.Species]
	character:SetAttribute("DinoSide", s.Side)
	player:SetAttribute("DinoSide", s.Side)
	local model = character:FindFirstChild("DinoForm")
	if model then
		paintEyes(model, s.Side)
		model:SetAttribute("DinoSide", s.Side)
		model:SetAttribute("DisplayName", `[{cfg.Name}] {player.DisplayName} ({model:GetAttribute("FormName") or def.DisplayName})`)
		-- Guardians read as friendly on nametags
		model:SetAttribute("Danger", if s.Side == "Good" then "Docile" else def.Danger)
	end
	character:SetAttribute("Danger", if s.Side == "Good" then "Docile" else def.Danger)
end

local function transform(player: Player, species: string, theme: string?, free: boolean?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local hrp = rootOf(player)
	local def = Dinos[species]
	if not character or not humanoid or not hrp then
		return false
	end
	local size = math.min(def.Size, 30)
	-- v158: you play as the look you picked in the Gene Lab (the one you meet in that biome)
	local model = DinoBuilder.Build(species, size, theme)
	local formName = require(Shared.Config.DinoForms).Name(species, theme)
	model.Name = "DinoForm"
	-- hide the Ranger avatar
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") and d ~= hrp then
			d.Transparency = 1
			d.CanQuery = false
		elseif d:IsA("Decal") then
			d.Transparency = 1
		end
	end
	for _, n in { "HeldItem", "HeldItemL" } do
		local held = character:FindFirstChild(n)
		if held then
			held:Destroy()
		end
	end
	local hip = model:GetAttribute("HipHeight") or 3
	humanoid.HipHeight = math.max(0.5, hip - hrp.Size.Y / 2)
	local root = model.PrimaryPart :: BasePart
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Massless = true
			p.CanCollide = false
			p.Anchored = false
		end
	end
	model:PivotTo(hrp.CFrame)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hrp
	weld.Part1 = root
	weld.Parent = root
	model:SetAttribute("PlayerDino", player.UserId)
	model:SetAttribute("DisplayName", `{player.DisplayName} ({formName})`)
	model:SetAttribute("FormName", formName)
	model:SetAttribute("Level", 1)
	model:SetAttribute("Danger", def.Danger)
	model.Parent = character
	CollectionService:AddTag(model, "Dino")

	local maxHp = math.clamp(def.Health * DinoMode.HealthScale, DinoMode.MinHealth, DinoMode.MaxHealth)
	for _, target in { character, model } do
		target:SetAttribute("Health", maxHp)
		target:SetAttribute("MaxHealth", maxHp)
		target:SetAttribute("Species", species)
		target:SetAttribute("Size", size)
		target:SetAttribute("Flyer", def.Flyer == true)
	end
	character:SetAttribute("IsDino", true)
	character:SetAttribute("Danger", def.Danger)
	character:SetAttribute("Equipped", "")
	character:SetAttribute("LavaImmune", def.LavaImmune or nil)
	humanoid.JumpHeight = if size <= 6 then 12 else 7
	CollectionService:AddTag(character, "Damageable")
	if size >= 12 then
		model:SetAttribute("ShakeSize", size)
		model:SetAttribute("StepInterval", math.clamp(size / 30, 0.5, 1.4))
		CollectionService:AddTag(model, "BigFootsteps")
	end
	character:GetAttributeChangedSignal("Health"):Connect(function()
		model:SetAttribute("Health", character:GetAttribute("Health"))
	end)
	local side = player:GetAttribute("PreferredDinoSide")
	if free or (side ~= "Good" and side ~= "Bad") then
		side = DinoMode.DefaultSide
	end
	local s: Session = { Species = species, Hunger = 100, Cooldowns = {}, ShellUntil = 0, Downed = {}, Side = side, SideAt = 0, DamageMult = 1, Character = character, Free = free, Began = os.clock() }
	sessions[player] = s
	-- whatever ends this body (death, reset, falling out of the world, leaving) ends the dino:
	-- you come back as a plain Ranger and the death cooldown starts
	character.AncestryChanged:Connect(function(_, parent)
		if parent == nil and sessions[player] == s then
			DinoModeService.EndSession(player, true)
		end
	end)
	-- no pets while you're a dino (class companion, tamed dinos and nursery pets all go home)
	PetService.DismissAll(player)
	pcall(function()
		require(Services.NurseryService).Refresh(player)
	end)
	player:SetAttribute("DinoSpecies", species)
	player:SetAttribute("DinoFormName", formName)
	character:SetAttribute("DinoFormName", formName)
	player:SetAttribute("Hunger", 100)
	applySide(player, s)
	applyStats(player, s)
	return true
end

-- Forget the dino session (attributes + cooldown) without touching the character.
-- died = true: full death cooldown; false: the short cooldown for turning back on purpose.
function DinoModeService.EndSession(player: Player, died: boolean?)
	local s = sessions[player]
	if not s then
		return
	end
	sessions[player] = nil
	for _, a in { "DinoSpecies", "DinoFormName", "Hunger", "DinoSide", "DinoLevel", "DinoXP", "DinoXPNeed", "DinoPoints", "DinoFreeUntil", "DinoRival" } do
		player:SetAttribute(a, nil)
	end
	if s.Run then -- v171: the DNA of a survival run just wears off
		player:SetAttribute("DinoFree", nil)
		return
	end
	if s.Free then
		task.delay(2.5, function() -- (a moment later: you still stand outside the base until you respawn)
			if not sessions[player] then
				player:SetAttribute("DinoFree", nil)
			end
		end)
		-- the free turn is over: no cooldown, and a card with your score that shows how to get your own
		local data = DataService.GetData(player)
		if data then
			data.DinoFreeUsed = true
			DataService.Replicate(player, "DinoFreeUsed")
		end
		Net.Get("ItemFx"):FireClient(player, "DinoFreeOver", Vector3.zero, { Kills = s.Kills or 0, Damage = math.floor(s.Total or 0), Species = s.Species })
		return
	end
	local cd = if died then DinoMode.Cooldown else (DinoMode.RevertCooldown or 20)
	deathCooldown[player] = math.max(deathCooldown[player] or 0, os.clock() + cd)
	player:SetAttribute("DinoCooldownUntil", workspace:GetServerTimeNow() + cd)
end

function DinoModeService.Revert(player: Player, died: boolean?)
	if not sessions[player] then
		return
	end
	local root = rootOf(player)
	local at = if sessions[player].Run and root then root.CFrame else nil
	DinoModeService.EndSession(player, died)
	player:LoadCharacter() -- back to the outpost as a Ranger
	if at and player.Character then -- (in a survival run: right where you were)
		player:SetAttribute("MoveGraceUntil", workspace:GetServerTimeNow() + 3)
		player.Character:PivotTo(CFrame.new(at.Position.X, require(Shared.Modules.WorldShape).Height(at.Position.X, at.Position.Z) + 4, at.Position.Z))
		player.Character:SetAttribute("SafeUntil", workspace:GetServerTimeNow() + 5) -- (time to get away)
		local field = Instance.new("ForceField")
		field.Parent = player.Character
		task.delay(5, field.Destroy, field)
	end
end

-- v171 survival: DNA turns you into a dino for a short while, on the spot
function DinoModeService.RunTurn(player: Player, species: string, seconds: number): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if sessions[player] or not character or not humanoid or humanoid.Health <= 0 or character:GetAttribute("Downed") or character:GetAttribute("Dead") then
		return false
	end
	player:SetAttribute("DinoFree", true)
	if not transform(player, species, nil, true) then
		player:SetAttribute("DinoFree", nil)
		return false
	end
	local s = sessions[player]
	s.Run = true
	player:SetAttribute("DinoFreeUntil", workspace:GetServerTimeNow() + seconds)
	task.delay(seconds, function()
		if sessions[player] == s then
			DinoModeService.Revert(player, false)
		end
	end)
	return true
end

local function inject(player: Player, data, species: string, theme: any)
	local def = Dinos[species]
	if not def then
		return result(false, "Unknown species.")
	end
	-- v158: a look this species really has in the valley, or the plain one
	if type(theme) ~= "string" or not require(Shared.Config.DinoForms).Get(species, theme) then
		theme = nil
	end
	if not data.DinoSpecies[species] then
		return result(false, "Unlock this species first.")
	end
	-- v138: strong dinos wait for your Explorer Level (Config.Levels.DinoLevel: by danger; Magma dinos 20)
	local needLevel = require(Shared.Config.Levels).DinoLevel(species)
	if require(Services.LevelService).Level(player) < needLevel then
		return result(false, `{def.DisplayName} opens at LEVEL {needLevel}!`)
	end
	if sessions[player] then
		return result(false, "You are already a dino.")
	end
	if os.clock() < (deathCooldown[player] or 0) then
		return result(false, `Wait a bit! Try again in {math.ceil(deathCooldown[player] - os.clock())} s.`)
	end
	local count = 0
	for _, other in sessions do
		if not other.Free then
			count += 1
		end
	end
	if count >= cap() then
		return result(false, `Too many player dinos right now! Try again soon.`)
	end
	-- leave the outpost through the gate before transforming (dinos can't be inside)
	local character = player.Character
	if character then
		player:SetAttribute("MoveGraceUntil", workspace:GetServerTimeNow() + 3)
		character:PivotTo(CFrame.new(0, 40, 720))
	end
	task.wait(0.3)
	if not transform(player, species, theme) then
		return result(false, "The serum failed. Try again.")
	end
	local side = DinoMode.Sides[sessions[player].Side].Name
	local formName = require(Shared.Config.DinoForms).Name(species, theme)
	Net.Get("Feed"):FireAllClients({ Text = `{player.DisplayName} became a {formName} ({side})`, Color = Color3.fromRGB(220, 50, 200) })
	-- v158: the big "YOU ARE A ...!" moment on your screen, and the Journey goal
	Net.Get("ItemFx"):FireClient(player, "DinoTransformed", Vector3.zero, { Species = species, Theme = theme, Name = formName, Side = sessions[player].Side, First = not data.DinoTried })
	data.DinoTried = true
	pcall(function()
		-- (Biome: the biome whose look this is, for "PLAY AS A GUMMY DINO")
		local themeBiome = nil
		for biome, t in require(Shared.Config.DinoForms).BiomeTheme do
			if t == theme then
				themeBiome = biome
			end
		end
		require(Services.JourneyService).Progress(player, "Dino", 1, { Biome = themeBiome })
	end)
	return result(true, `You are {if string.find(formName, "^[AEIOU]") then "an" else "a"} {formName}! Go bite something!`)
end

-- v168 The free turn: every player can be a T-Rex ONCE, from anywhere, before owning anything. Owner: "make a
-- dino free that you can play once, so players can feel how cool it is, then grind for the best dinos".
local function prey(player: Player, s: Session, species: string, count: number, distance: number, extra: { [string]: any }?): Model?
	local root = rootOf(player)
	if not root then
		return nil
	end
	local outpost = require(Shared.Config.World).Outpost
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 0.1 then look.Unit else Vector3.new(0, 0, -1)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { player.Character :: Instance }
	for try = 1, 10 do
		local dir = CFrame.Angles(0, (math.random() - 0.5) * (0.5 + try * 0.25), 0):VectorToWorldSpace(look)
		local at = root.Position + dir * distance
		local inBase = at.X > outpost.Min.X - 20 and at.X < outpost.Max.X + 20 and at.Z > outpost.Min.Y - 20 and at.Z < outpost.Max.Y + 20
		local hit = workspace:Raycast(at + Vector3.new(0, 90, 0), Vector3.new(0, -220, 0), params)
		if hit and not inBase and hit.Material ~= Enum.Material.Water and hit.Normal.Y > 0.8 then
			local group = {}
			local made: Model? = nil
			for i = 1, count do
				local a = i / count * math.pi * 2
				local spread = 6 + (Dinos[species].Size or 5) * 0.8
				local opts: any = { Group = group, GroupIndex = i }
				for k, v in extra or {} do
					opts[k] = v
				end
				made = require(Services.DinoService).Spawn(species, hit.Position + Vector3.new(math.cos(a) * spread, 0, math.sin(a) * spread), opts) or made
			end
			return made
		end
	end
	return nil
end

-- v169 the big finish of the free turn: a giant rival comes straight for you
local function rival(player: Player, s: Session)
	local R = DinoMode.Free.Rival
	local model = prey(player, s, R.Species, 1, 85, { Size = R.Size, TargetPlayer = player, Enraged = true })
	if not model then
		return false
	end
	local def = Dinos[s.Species]
	local hp = math.floor(math.max(14, (def.PlayerBite or def.Damage) * 1.4) * s.DamageMult * R.Bites)
	model:SetAttribute("MaxHealth", hp)
	model:SetAttribute("Health", hp)
	model:SetAttribute("DisplayName", R.Name)
	model:SetAttribute("RoarAt", workspace:GetServerTimeNow() + 0.4)
	player:SetAttribute("DinoRival", true) -- (the music goes wild: AudioController)
	Net.Get("ItemFx"):FireClient(player, "DinoRival", model:GetPivot().Position, { Name = R.Name })
	task.spawn(function()
		while sessions[player] == s and model.Parent and (model:GetAttribute("Health") or 0) > 0 do
			task.wait(0.2)
		end
		if sessions[player] == s and (model:GetAttribute("Health") or 0) <= 0 then
			Net.Get("ItemFx"):FireClient(player, "DinoRivalBeaten", Vector3.zero, { Name = R.Name })
		elseif model.Parent and (model:GetAttribute("Health") or 0) > 0 then
			require(Services.DinoService).Despawn(model) -- (time's up: it must not hunt you as a human)
		end
	end)
	return true
end

local function freeTurn(player: Player, data)
	local F = DinoMode.Free
	if data.DinoFreeUsed then
		return result(false, "You already had your free turn!")
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if sessions[player] or not character or not humanoid or humanoid.Health <= 0 or character:GetAttribute("Downed") then
		return result(false, "Try again in a moment!")
	end
	if humanoid.SeatPart then
		humanoid.Sit = false
		task.wait(0.2)
	end
	player:SetAttribute("DinoFree", true) -- (set first: the tutorial waits, cards stay away)
	player:SetAttribute("MoveGraceUntil", workspace:GetServerTimeNow() + 3)
	character:PivotTo(CFrame.new(0, 40, 720))
	task.wait(0.3)
	if not transform(player, F.Species, nil, true) then
		player:SetAttribute("DinoFree", nil)
		return result(false, "Try again in a moment!")
	end
	local s = sessions[player]
	player:SetAttribute("DinoFreeUntil", workspace:GetServerTimeNow() + F.Seconds)
	Net.Get("Feed"):FireAllClients({ Text = `{player.DisplayName} became a T-REX!`, Color = Color3.fromRGB(255, 150, 40) })
	task.spawn(function()
		-- always something to bite: a herd in front of you, and a new one whenever the place is empty
		prey(player, s, "Parasaurolophus", 3, 70)
		prey(player, s, "Gallimimus", 3, 95)
		prey(player, s, "Triceratops", 1, 120)
		local waves = { "Triceratops", "Velociraptor", "Parasaurolophus", "Ankylosaurus", "Gallimimus" }
		local wave = 0
		while sessions[player] == s do
			task.wait(4)
			local root = rootOf(player)
			if sessions[player] ~= s or not root then
				break
			end
			if not data.DinoFreeUsed and os.clock() - (s.Began or 0) > 20 then
				data.DinoFreeUsed = true -- (leaving the game now doesn't give you another turn)
			end
			if os.clock() - (s.Began or 0) >= F.Seconds then
				DinoModeService.Revert(player, false)
				break
			end
			if not (s :: any).Rival and os.clock() - (s.Began or 0) >= F.Rival.At then
				(s :: any).Rival = rival(player, s)
			end
			local near = 0
			for _, t in DamageService.TargetsInRadius(root.Position, 130) do
				if t ~= player.Character and not t:GetAttribute("IsDino") then
					near += 1
				end
			end
			if near < 3 then
				wave = wave % #waves + 1
				prey(player, s, waves[wave], if waves[wave] == "Triceratops" or waves[wave] == "Ankylosaurus" then 2 else 4, 75)
			end
		end
	end)
	return result(true, "")
end

local function unlock(player: Player, data, species: string)
	local def = Dinos[species]
	if not def then
		return result(false, "Unknown species.")
	end
	if data.DinoSpecies[species] then
		return result(false, "Already unlocked.")
	end
	-- the grind: hunt this species for its DNA (rarer species need far more)
	local needDNA = DinoMode.DNARequired[def.Danger] or 20
	local haveDNA = (data.DinoDNA or {})[species] or 0
	if haveDNA < needDNA then
		return result(false, `Collect more {def.DisplayName} DNA first ({haveDNA}/{needDNA}). Kill one = 1, capture one = 3.`)
	end
	local shards = DinoMode.ShardCost[def.Danger] or 30
	local credits = DinoMode.CreditCost[def.Danger] or 10000
	-- v158: your FIRST dino costs only its DNA (a kid's first "I can be a dino!" shouldn't wait on a bank)
	if next(data.DinoSpecies) == nil then
		shards, credits = 0, 0
	end
	local missing = {}
	if data.Currencies.FossilShards < shards then
		missing.FossilShards = shards - data.Currencies.FossilShards
	end
	if data.Currencies.Credits < credits then
		missing.Credits = credits - data.Currencies.Credits
	end
	if next(missing) then
		return result(false, "Not enough to sequence this genome.", missing)
	end
	if shards > 0 then
		DataService.SpendCurrency(player, "FossilShards", shards, "Genome:" .. species)
	end
	if credits > 0 then
		DataService.SpendCurrency(player, "Credits", credits, "Genome:" .. species)
	end
	data.DinoSpecies[species] = true
	levelEntry(data, species)
	DataService.Replicate(player, "DinoSpecies")
	DataService.Replicate(player, "DinoLevels")
	Net.Get("ItemFx"):FireClient(player, "DinoUnlocked", Vector3.zero, { Species = species })
	pcall(function()
		require(Services.JourneyService).Check(player)
	end)
	return result(true, `{def.DisplayName} serum ready! Tap INJECT to become it.`)
end

local function setSide(player: Player, side: any)
	if side ~= "Good" and side ~= "Bad" then
		return result(false, "Pick Guardian or Rogue.")
	end
	player:SetAttribute("PreferredDinoSide", side)
	local s = sessions[player]
	if not s then
		return result(true, `You'll inject as a {DinoMode.Sides[side].Name}.`)
	end
	if s.Free then
		return result(false, "Not on your free turn!")
	end
	if s.Side == side then
		return result(false, `You're already a {DinoMode.Sides[side].Name}.`)
	end
	local wait = s.SideAt + DinoMode.SideSwitchCooldown - os.clock()
	if wait > 0 then
		return result(false, `Wait a bit! Switch again in {math.ceil(wait)} s.`)
	end
	s.Side = side
	s.SideAt = os.clock()
	applySide(player, s)
	local cfg = DinoMode.Sides[side]
	Net.Get("Feed"):FireAllClients({ Text = `{player.DisplayName} is now a {cfg.Name}`, Color = cfg.Color })
	return result(true, if side == "Good" then "GUARDIAN: you protect Rangers and fight wild dinos." else "BAD DINO! You and the Rangers can fight.")
end

-- Abilities -----------------------------------------------------------------------------------------------


-- Every ability shows on the dino for everyone: an animation pose plus an area burst.
local function abilityFx(player: Player, kind: string, radius: number?, at: Vector3?, duration: number?)
	local character = player.Character
	local dino = character and character:FindFirstChild("DinoForm")
	if dino then
		dino:SetAttribute("AbilityKind", kind)
		dino:SetAttribute("AbilityDuration", duration or 0.8)
		dino:SetAttribute("AbilityAt", now())
	end
	local root = rootOf(player)
	if root then
		local s = sessions[player]
		local color = if s then DinoMode.Sides[s.Side].Color else Color3.new(1, 1, 1)
		-- (Type + Aim: Controllers/DinoFx draws a player dino's moves by ability type)
		Net.Get("ItemFx"):FireAllClients("DinoAbility", at or root.Position, { Kind = kind, Type = s and s.Type, Aim = s and s.Aim, Radius = radius, Color = color, Model = dino })
	end
end

local abilityHandlers: { [string]: (Player, Session, any, Vector3) -> () } = {}

abilityHandlers.Bite = function(player, s)
	local root = rootOf(player)
	local def = Dinos[s.Species]
	if not root then
		return
	end
	local reach = DinoMode.BiteReach(def)
	local dino = player.Character:FindFirstChild("DinoForm")
	if dino then
		-- combo: bipeds alternate bite and claw swipe, horned dinos headbutt, club tails whip
		s.BiteCount = (s.BiteCount or 0) + 1
		dino:SetAttribute("AttackStyle", DinoMode.BiteStyle(def, s.BiteCount))
		dino:SetAttribute("AttackAt", now())
	end
	-- v168: where you AIM (not where the body still faces), when the teeth meet (the lunge carried you in)
	local tally, front = s.Tally, (feet(player) :: Vector3) + jaws(s, root.Position, reach)
	task.delay(0.16, function()
		local at = feet(player)
		if sessions[player] == s and at then
			hitArea(player, front, reach * 0.65, math.max(14, (def.PlayerBite or def.Damage) * 1.4), nil, tally)
		end
	end)
end

-- Hits everything that comes within `radius` of the dino over `duration` (each target once).
local function windowHits(player: Player, duration: number, radius: number, damage: number, onRanger: ((Player) -> ())?)
	local s = sessions[player]
	local tally = s and s.Tally
	task.spawn(function()
		local hit = {}
		local endT = os.clock() + duration
		while os.clock() < endT and sessions[player] do
			local at = feet(player)
			local me = sessions[player]
			local body = rootOf(player)
			if at and me and body then
				at += body.CFrame.LookVector * math.min(Dinos[me.Species].Size, 30) * 0.5 -- (the head end does the hitting)
				for _, p in Players:GetPlayers() do
					local r = rootOf(p)
					if p ~= player and not hit[p] and isRanger(p) and me.Side ~= "Good" and r and (r.Position - at).Magnitude <= radius then
						hit[p] = true
						hurtRanger(player, p, damage, tally)
						if onRanger then
							onRanger(p)
						end
					end
				end
				for _, t in DamageService.TargetsInRadius(at, radius) do
					if not hit[t] then
						hit[t] = true
						hurtWild(player, t, damage, tally)
					end
				end
			end
			task.wait(0.1)
		end
	end)
end

abilityHandlers.Pounce = function(player, s, a, aim)
	local size = math.min(Dinos[s.Species].Size, 30)

	abilityFx(player, "Pounce", nil, nil, 0.9)
	windowHits(player, 1.3, 6 + size * 0.7, a.Damage)
end

abilityHandlers.Charge = function(player, s, a)
	local size = math.min(Dinos[s.Species].Size, 30)

	abilityFx(player, "Charge", nil, nil, a.Duration)
	windowHits(player, a.Duration, 6 + size * 0.7, a.Damage, function(victim)
		local me = rootOf(player)
		if me then
			Net.Get("ItemFx"):FireClient(victim, "Knock", Vector3.zero, { Velocity = (me.CFrame.LookVector * 60 + Vector3.new(0, 35, 0)) })
		end
	end)
end

abilityHandlers.Sprint = function(player, _, a)

	abilityFx(player, "Sprint", nil, nil, a.Duration)
end

abilityHandlers.Roar = function(player, s, a)
	local root = rootOf(player)
	if not root then
		return
	end
	local dino = player.Character:FindFirstChild("DinoForm")
	if dino then
		dino:SetAttribute("RoarAt", now())
	end
	abilityFx(player, "Roar", a.Radius, nil, 1.6)
	EffectsService.ShakeAt(root.Position, 0.8, a.Radius * 2)
	if s.Side ~= "Good" then
		for _, p in Players:GetPlayers() do
			local r = rootOf(p)
			if p ~= player and r and isRanger(p) and (r.Position - root.Position).Magnitude <= a.Radius then
				Net.Get("ItemFx"):FireClient(p, "Stun", r.Position, { Duration = a.Stun })
				if s.Tally then
					s.Tally.Hits += 1
				end
			end
		end
	end
	for _, t in DamageService.TargetsInRadius(feet(player) :: Vector3, a.Radius) do
		if t ~= player.Character and not t:GetAttribute("IsDino") and not t:GetAttribute("Ally") then
			DamageService.Stun(t, a.Stun)
			if s.Tally then
				s.Tally.Hits += 1
			end
		end
	end
end

abilityHandlers.TailSweep = function(player, s, a)
	local root = rootOf(player)
	if root then
		local dino = player.Character:FindFirstChild("DinoForm")
		if dino then
			dino:SetAttribute("SweepAt", now())
		end
		abilityFx(player, "TailSweep", a.Radius, nil, 0.7)
		hitArea(player, feet(player) :: Vector3, math.max(a.Radius, math.min(Dinos[s.Species].Size, 30) * 1.35), a.Damage)
	end
end

abilityHandlers.BiteShake = function(player, s, a)
	local root = rootOf(player)
	if not root then
		return
	end
	local dino = player.Character:FindFirstChild("DinoForm")
	if dino then
		dino:SetAttribute("AttackAt", now())
	end
	local size = math.min(Dinos[s.Species].Size, 30)
	local reach = math.max(6 + size * 0.45, DinoMode.BiteReach(Dinos[s.Species]))
	local tally, front = s.Tally, (feet(player) :: Vector3) + jaws(s, root.Position, reach)
	abilityFx(player, "BiteShake", reach * 0.6, front, 1)
	-- v168: three crunches, one for each time the jaws close
	for i = 0, 2 do
		task.delay(0.16 + i * 0.19, function()
			local at = feet(player)
			if sessions[player] ~= s or not at then
				return
			end
			hitArea(player, front, reach * 0.65, a.Damage / 3, if i == 0
				then function(victim)
					Net.Get("ItemFx"):FireClient(victim, "Stun", Vector3.zero, { Duration = a.Pin })
				end
				else nil, tally)
			if i == 0 then
				for _, t in DamageService.TargetsInRadius(front, reach * 0.65) do
					if not t:GetAttribute("IsDino") then
						DamageService.Stun(t, a.Pin)
					end
				end
			end
		end)
	end
end

abilityHandlers.Spit = function(player, s, a, aim)
	local root = rootOf(player)
	if not root then
		return
	end
	if (aim - root.Position).Magnitude > a.Range then
		aim = root.Position + (aim - root.Position).Unit * a.Range
	end
	abilityFx(player, "Spit", nil, nil, 0.5)

	local tally = s.Tally
	task.delay(0.4, function()
		local me = sessions[player]
		if not me then
			return
		end
		if me.Side ~= "Good" then
			for _, p in Players:GetPlayers() do
				local r = rootOf(p)
				if p ~= player and r and isRanger(p) and (r.Position - aim).Magnitude < 9 then
					hurtRanger(player, p, a.Damage, tally)
					Net.Get("ItemFx"):FireClient(p, "Blind", r.Position, { Duration = a.Blind })
				end
			end
		end
		for _, t in DamageService.TargetsInRadius(aim, 9) do
			hurtWild(player, t, a.Damage * 1.5, tally)
		end
	end)
end

abilityHandlers.FireBreath = function(player, s, a)
	local dino = player.Character:FindFirstChild("DinoForm")
	if dino then
		Net.Get("ItemFx"):FireAllClients("Breath", dino:GetPivot().Position, { Model = dino, Duration = a.Duration, Range = a.Range })
	end
	abilityFx(player, "FireBreath", nil, nil, a.Duration)
	local tally = s.Tally
	task.spawn(function()
		local t = 0
		local hitOnce = {}
		while t < a.Duration and sessions[player] do
			local root = rootOf(player)
			local me = sessions[player]
			if root and me then
				local look = root.CFrame.LookVector
				local function inCone(pos: Vector3): boolean
					local to = (pos - root.Position) * Vector3.new(1, 0, 1)
					return to.Magnitude < a.Range and to.Magnitude > 0.1 and math.deg(math.acos(math.clamp(to.Unit:Dot(look), -1, 1))) < a.Angle / 2
				end
				if me.Side ~= "Good" then
					for _, p in Players:GetPlayers() do
						local r = rootOf(p)
						if p ~= player and r and isRanger(p) and inCone(r.Position) then
							hurtRanger(player, p, a.Dps * 0.25, if hitOnce[p] then nil else tally)
							hitOnce[p] = true
						end
					end
				end
				for _, target in DamageService.TargetsInRadius((feet(player) :: Vector3) + look * a.Range * 0.5, a.Range * 0.6) do
					if target.PrimaryPart and inCone(target.PrimaryPart.Position) then
						hurtWild(player, target, a.Dps * 0.25, if hitOnce[target] then nil else tally)
						hitOnce[target] = true
					end
				end
			end
			task.wait(0.25)
			t += 0.25
		end
	end)
end

abilityHandlers.Stomp = function(player, s, a)
	local tally = s.Tally
	local root = rootOf(player)
	if not root then
		return
	end
	abilityFx(player, "Stomp", a.Radius, nil, 0.9)
	-- the slam lands a beat after the rear-up
	task.delay(0.38, function()
		if sessions[player] then
			EffectsService.ShakeAt(root.Position, 0.8, a.Radius * 3)
			hitArea(player, feet(player) or root.Position, a.Radius, a.Damage, nil, tally)
		end
	end)
end

abilityHandlers.Shell = function(player, s, a)
	s.ShellUntil = os.clock() + a.Duration
	local character = player.Character
	if character then
		local base = character:GetAttribute("DinoResist") or 0
		character:SetAttribute("DinoResist", math.max(base, a.Reduction))
		task.delay(a.Duration, function()
			local me = sessions[player]
			if me and player.Character == character then
				applyStats(player, me)
			end
		end)
	end
	abilityFx(player, "Shell", nil, nil, a.Duration)
end

abilityHandlers.Stealth = function(player, _, a)
	local character = player.Character
	if character then
		character:SetAttribute("DinoStealthUntil", now() + a.Duration)
	end
	abilityFx(player, "Stealth", nil, nil, a.Duration)
end

abilityHandlers.Hum = function(player, s, a)
	local root = rootOf(player)
	if not root then
		return
	end
	abilityFx(player, "Hum", a.Radius, nil, 1.2)
	local healed = 0
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local r = rootOf(p)
		if c and r and (r.Position - root.Position).Magnitude < a.Radius then
			if c:GetAttribute("IsDino") then
				local before = c:GetAttribute("Health")
				c:SetAttribute("Health", math.min(c:GetAttribute("MaxHealth"), before + a.Heal))
				if p ~= player then
					healed += c:GetAttribute("Health") - before
				end
			elseif s.Side == "Good" then
				-- Guardians heal Rangers too
				local h = c:FindFirstChildOfClass("Humanoid")
				if h and h.Health > 0 and not c:GetAttribute("Downed") then
					local before = h.Health
					h.Health = math.min(h.MaxHealth, h.Health + a.Heal)
					healed += h.Health - before
				end
			end
		end
	end
	if s.Tally then
		s.Tally.Healed += healed
	end
	gainXP(player, healed * Levels.XPPerHeal)
	Net.Get("ItemFx"):FireAllClients("HealZone", root.Position, { Radius = a.Radius, Duration = 1 })
end

abilityHandlers.PackCall = function(player, s, a)
	PetService.SpawnTemporary(player, if s.Species == "Compsognathus" then "Compsognathus" else "Velociraptor", a.Count, a.Duration, 10 * s.DamageMult, "Pack")
	local dino = player.Character and player.Character:FindFirstChild("DinoForm")
	if dino then
		dino:SetAttribute("RoarAt", now())
	end
	abilityFx(player, "Roar", 20, nil, 1)
	if s.Tally then
		s.Tally.Hits += a.Count
	end
end

abilityHandlers.Lure = function(player, _, a)
	Net.Get("ItemFx"):FireClient(player, "RevealRangers", Vector3.zero, { Radius = a.Radius, Duration = a.Duration })
	abilityFx(player, "Lure", a.Radius, nil, a.Duration)
end

abilityHandlers.Flight = function(player)

	abilityFx(player, "Flight", nil, nil, 0.6)
end

abilityHandlers.DiveBomb = function(player, s, a, aim)

	abilityFx(player, "Dive", nil, nil, 1.2)
	windowHits(player, 1.5, 8 + math.min(Dinos[s.Species].Size, 30) * 0.3, a.Damage)
end

abilityHandlers.Snatch = function(player, s, a)
	local root = rootOf(player)
	if not root then
		return
	end
	abilityFx(player, "Dive", 14, nil, a.Duration)
	if s.Side ~= "Good" then
		for _, p in Players:GetPlayers() do
			local r = rootOf(p)
			local c = p.Character
			if p ~= player and r and c and isRanger(p) and (r.Position - root.Position).Magnitude < 14 then
				local weld = Instance.new("WeldConstraint")
				r.CFrame = root.CFrame * CFrame.new(0, -6, 0)
				weld.Part0 = root
				weld.Part1 = r
				weld.Parent = r
				hurtRanger(player, p, a.Damage, s.Tally)
				task.delay(a.Duration, function()
					weld:Destroy()
				end)
				return
			end
		end
	end
	-- no Ranger in reach (or a Guardian): rake the nearest wild dino instead
	for _, t in DamageService.TargetsInRadius(feet(player) :: Vector3, 16) do
		hurtWild(player, t, a.Damage * 2, s.Tally)
		DamageService.Stun(t, a.Duration * 0.5)
		return
	end
end

local WINDOWED = { Bite = 0.25, BiteShake = 0.7, Pounce = 1.4, Charge = 2, DiveBomb = 1.6, FireBreath = 2.2, Spit = 0.6, Stomp = 0.5 }

local function onAbility(player: Player, slot: any, aim: any)
	local s = sessions[player]
	if not s or type(slot) ~= "number" or typeof(aim) ~= "Vector3" then
		return
	end
	local root = rootOf(player)
	if not root then
		return
	end
	if (aim - root.Position).Magnitude > 150 then
		aim = root.Position + (aim - root.Position).Unit * 150
	end
	local ability
	if slot == 0 then
		ability = { Type = "Bite", Name = "Bite", Cooldown = math.max(0.7, Dinos[s.Species].AttackCooldown * 0.7 * (if s.Free then 0.6 else 1)) }
	else
		ability = (DinoMode.Abilities[s.Species] or {})[slot]
	end
	if not ability then
		return
	end
	if os.clock() < (s.Cooldowns[slot] or 0) - 0.15 then
		return
	end
	s.Cooldowns[slot] = os.clock() + ability.Cooldown * (if s.Free and slot ~= 0 then DinoMode.Free.CooldownMult else 1)
	local flat = (aim - root.Position) * Vector3.new(1, 0, 1)
	s.Dir = if flat.Magnitude > 0.5 then flat.Unit else root.CFrame.LookVector
	s.Type, s.Aim = ability.Type, aim
	local handler = abilityHandlers[ability.Type]
	if not handler then
		return
	end
	local tally: Tally = { Hits = 0, Damage = 0, Healed = 0 }
	s.Tally = tally
	local ok, err = pcall(handler, player, s, ability, aim)
	s.Tally = nil
	if not ok then
		warn("[DinoMode] ability failed:", ability.Type, err)
	end
	-- tell the attacker what landed (hit marker / damage number on their screen)
	local waitFor = WINDOWED[ability.Type] or 0
	task.delay(waitFor, function()
		if player.Parent then
			Net.Get("ItemFx"):FireClient(player, "DinoHits", Vector3.zero, { Slot = slot, Name = ability.Name, Type = ability.Type, Hits = tally.Hits, Damage = math.floor(tally.Damage), Healed = math.floor(tally.Healed) })
		end
	end)
end

-- Init -------------------------------------------------------------------------------------------------------

function DinoModeService.Init()
	Net.OnServerInvoke("DinoMode", 6, 12, function(player, action, species, extra)
		local data = DataService.GetData(player)
		if not data or type(action) ~= "string" then
			return result(false, "Unavailable.")
		end
		if action == "Revert" then
			if not sessions[player] then
				return result(false, "You're not a dino.")
			end
			DinoModeService.Revert(player, false)
			return result(true, `You're human again!`)
		end
		if action == "FreeTurn" then
			return freeTurn(player, data)
		end
		if action == "SetSide" then
			return setSide(player, species)
		end
		if type(species) ~= "string" then
			return result(false, "Pick a species.")
		end
		if action == "Unlock" then
			return unlock(player, data, species)
		elseif action == "Invest" then
			return invest(player, data, species, if type(extra) == "string" then extra else "")
		elseif action == "Inject" then
			if player:GetAttribute("InMainBase") ~= true then
				return result(false, "Inject at the Gene Lab in the outpost.")
			end
			return inject(player, data, species, extra)
		end
		return result(false, "Unknown action.")
	end)
	Net.OnServerEvent("DinoAbility", 10, 10, onAbility)

	-- Rangers who kill a Rogue dino player get paid; the dino player goes back to being a Ranger.
	DamageService.Killed:Connect(function(target, killer)
		if not target:IsA("Model") or not target:GetAttribute("IsDino") then
			return
		end
		local victim = Players:GetPlayerFromCharacter(target)
		if not victim then
			return
		end
		local species = target:GetAttribute("Species")
		local def = Dinos[species]
		if killer and def then
			RewardService.Grant(killer, { Credits = def.Payout * DinoMode.KillReward }, "PvP", { Text = `HUNTED {string.upper(victim.DisplayName)}` })
			Net.Get("Feed"):FireAllClients({ Text = `{killer.DisplayName} hunted {victim.DisplayName} the {def.DisplayName}`, Color = Color3.fromRGB(255, 150, 40) })
		end
		if not victim:GetAttribute("DinoFree") then
			Net.Get("PlayerDied"):FireClient(victim, nil, 4)
		end
		task.delay(1.5, function()
			DinoModeService.Revert(victim, true)
		end)
	end)

	-- Hunger, Guardian aura, camp ban
	task.spawn(function()
		local aura = DinoMode.GuardianAura
		while true do
			task.wait(1)
			for player, s in sessions do
				local character = player.Character
				local root = rootOf(player)
				if not character or not root then
					continue
				end
				s.Hunger = if s.Free then 100 else math.max(0, s.Hunger - DinoMode.HungerDrain)
				player:SetAttribute("Hunger", s.Hunger)
				if s.Hunger <= 0 then
					DamageService.Apply(character, DinoMode.StarvingDps, { Kind = "Starving" })
				end
				-- Guardians mend the Rangers around them
				if s.Side == "Good" then
					local healed = 0
					for _, p in Players:GetPlayers() do
						local c = p.Character
						local r = rootOf(p)
						local h = c and c:FindFirstChildOfClass("Humanoid")
						if p ~= player and h and r and isRanger(p) and h.Health > 0 and h.Health < h.MaxHealth and not c:GetAttribute("Downed") and (r.Position - root.Position).Magnitude < aura.Radius then
							local before = h.Health
							h.Health = math.min(h.MaxHealth, h.Health + aura.HealPerSecond)
							healed += h.Health - before
						end
					end
					if healed > 0 then
						gainXP(player, healed * Levels.XPPerHeal)
					end
				end
				if HazardService.InCamp(root.Position, 3) and s.Side ~= "Good" then
					-- camp guards drive Rogue dinos back out (push away from the camp centre)
					for _, camp in HazardService.Camps() do
						local away = Vector3.new(root.Position.X - camp.Center.X, 0, root.Position.Z - camp.Center.Z)
						if away.Magnitude < camp.Radius + 3 then
							local dir = if away.Magnitude > 0.1 then away.Unit else Vector3.new(1, 0, 0)
							local out = camp.Center + dir * (camp.Radius + 14)
							player:SetAttribute("MoveGraceUntil", workspace:GetServerTimeNow() + 3)
							character:PivotTo(CFrame.new(out.X, camp.Center.Y + 8, out.Z))
							break
						end
					end
					DamageService.Apply(character, 40, { Kind = "Shock" })
					RewardService.Toast(player, "Camp guards drive you off!", "Danger")
				end
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		sessions[player] = nil
		deathCooldown[player] = nil
	end)
	-- safety net: a fresh character is always a Ranger, never a leftover dino session
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(character)
			local s = sessions[player]
			if s and s.Character ~= character then
				DinoModeService.EndSession(player, true)
			end
		end)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function(character)
			local s = sessions[player]
			if s and s.Character ~= character then
				DinoModeService.EndSession(player, true)
			end
		end)
	end
end

return DinoModeService
