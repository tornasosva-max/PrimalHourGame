-- PetService: allied dinos.
--  * Beastmaster: a permanent companion (raptor; Triceratops calf from class level 20)
--    whose damage grows with the class level
--  * Wrangler "Tame": capturing a small dino also gives it to you as a pet for 3 minutes
--  * Ultimates: temporary summoned packs, Alpha Roar growth

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Classes = require(Shared.Config.Classes)
local DinosConfig = require(Shared.Config.Dinos)

local Services = ServerScriptService.Server.Services
local DinoService = require(Services.DinoService)
local ClassService = require(Services.ClassService)
local RewardService = require(Services.RewardService)

local PetService = {}

local companions: { [Player]: Model } = {}
local temps: { [Player]: { Model } } = {}

local function rootOf(player: Player): BasePart?
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

function PetService.GetCompanion(player: Player): Model?
	return companions[player]
end

local function despawnCompanion(player: Player)
	local m = companions[player]
	companions[player] = nil
	if m and m.Parent then
		DinoService.Despawn(m)
	end
end

local function refreshCompanion(player: Player)
	local root = rootOf(player)
	if player:GetAttribute("ActiveClass") ~= "Beastmaster" or not root or (player.Character and player.Character:GetAttribute("IsDino")) then
		despawnCompanion(player)
		return
	end
	local petDef = Classes.List.Beastmaster.Pet
	local level = player:GetAttribute("ClassLevel") or 1
	local calf = level >= petDef.CalfAtLevel
	local species = if calf then petDef.CalfSpecies else petDef.Species
	local current = companions[player]
	if current and current.Parent and current:GetAttribute("Species") == species then
		current:SetAttribute("PetDamage", petDef.BaseDamage + petDef.DamagePerLevel * level)
		return
	end
	despawnCompanion(player)
	local model = DinoService.Spawn(species, root.Position - root.CFrame.LookVector * 6, {
		Owner = player,
		Size = if calf then petDef.CalfSize else petDef.Size,
		PetDamage = petDef.BaseDamage + petDef.DamagePerLevel * level,
		GroupIndex = 1,
	})
	if model then
		model:SetAttribute("DisplayName", `{player.DisplayName}'s {DinosConfig.List[species].DisplayName}`)
		companions[player] = model
	end
end

-- Temporary pets (tames, summons). Returns the models.
function PetService.SpawnTemporary(player: Player, species: string, count: number, duration: number, damage: number?): { Model }
	local root = rootOf(player)
	local out = {}
	if not root or not DinosConfig.List[species] then
		return out
	end
	temps[player] = temps[player] or {}
	for i = 1, count do
		local offset = Vector3.new(math.random(-6, 6), 0, math.random(-6, 6))
		local model = DinoService.Spawn(species, root.Position + offset, {
			Owner = player,
			PetDamage = damage or 12,
			GroupIndex = #temps[player] + 2,
		})
		if model then
			-- a dino player's Pack Call: real, killable dinos with low health (they used to be
			-- invulnerable pets, so a pack was impossible to fight)
			local character = player.Character
			if character and character:GetAttribute("IsDino") then
				local def = DinosConfig.List[species]
				local hp = math.clamp(def.Health * 0.3, 12, 45)
				model:SetAttribute("Health", hp)
				model:SetAttribute("MaxHealth", hp)
				model:SetAttribute("Minion", true)
				model:SetAttribute("DinoSide", character:GetAttribute("DinoSide"))
				game:GetService("CollectionService"):RemoveTag(model, "ShotIgnore")
				game:GetService("CollectionService"):AddTag(model, "Damageable")
			end
			table.insert(temps[player], model)
			table.insert(out, model)
			task.delay(duration, function()
				if model.Parent then
					DinoService.Despawn(model)
				end
			end)
		end
	end
	return out
end

-- Alpha Roar: companion grows huge and hits harder for a while.
function PetService.AlphaRoar(player: Player, duration: number, scale: number, damageMult: number)
	local pet = companions[player]
	if not pet or not pet.Parent then
		RewardService.Toast(player, "You need your companion nearby.", "Warning")
		return false
	end
	local species = pet:GetAttribute("Species")
	local size = pet:GetAttribute("Size") or 3.5
	local root = pet.PrimaryPart
	local pos = root and root.Position or Vector3.zero
	-- rebuild at the larger size
	DinoService.Despawn(pet)
	companions[player] = nil
	local big = DinoService.Spawn(species, pos, { Owner = player, Size = size * scale, PetDamage = pet:GetAttribute("PetDamage"), GroupIndex = 1 })
	if big then
		big:SetAttribute("PetDamageMult", damageMult)
		big:SetAttribute("ShakeSize", size * scale)
		companions[player] = big
		task.delay(duration, function()
			if companions[player] == big then
				DinoService.Despawn(big)
				companions[player] = nil
				refreshCompanion(player)
			end
		end)
	end
	return true
end

-- Dino Mode: send away every pet the player had as a Ranger (class companion + tamed dinos).
function PetService.DismissAll(player: Player)
	despawnCompanion(player)
	for _, m in temps[player] or {} do
		if m.Parent then
			DinoService.Despawn(m)
		end
	end
	temps[player] = {}
end

function PetService.Init()
	ClassService.Changed:Connect(function(player)
		task.defer(refreshCompanion, player)
	end)
	local function hook(player: Player)
		player.CharacterAdded:Connect(function()
			task.wait(1)
			refreshCompanion(player)
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, p in Players:GetPlayers() do
		hook(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		despawnCompanion(player)
		for _, m in temps[player] or {} do
			if m.Parent then
				DinoService.Despawn(m)
			end
		end
		temps[player] = nil
	end)

	-- Keep companions alive (respawn if lost, upgrade to the calf at level 20)
	task.spawn(function()
		while true do
			task.wait(5)
			for _, player in Players:GetPlayers() do
				local pet = companions[player]
				if not pet or not pet.Parent or player:GetAttribute("ActiveClass") ~= "Beastmaster" or (player.Character and player.Character:GetAttribute("IsDino")) then
					refreshCompanion(player)
				elseif not pet:GetAttribute("PetDamageMult") then
					refreshCompanion(player) -- level-based damage / calf upgrade
				end
			end
		end
	end)

	-- Wrangler Tame: captured small dinos follow you for 3 minutes
	local HuntService = require(Services.HuntService)
	HuntService.Captured:Connect(function(player, species)
		local def = DinosConfig.List[species]
		if def and def.Size <= DinosConfig.SmallSize and ClassService.HasFlag(player, "Tame") then
			PetService.SpawnTemporary(player, species, 1, 180, math.max(8, def.Damage or 8))
			RewardService.Toast(player, `TAMED: {def.DisplayName} (3 min)`, "Reward")
		end
	end)
end

return PetService
