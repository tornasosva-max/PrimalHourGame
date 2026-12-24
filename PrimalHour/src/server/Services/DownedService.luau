-- DownedService: Rangers get downed instead of dying. While downed they crawl and
-- bleed out over 30 s; a teammate can hold a prompt to revive them. Bleeding out
-- (or giving up) kills them: death screen on the client, respawn at the outpost.
--
-- How: the Dead humanoid state is disabled on server and client, so Health can hit 0
-- without Roblox killing the character. We then decide what happens.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local GameConfig = require(Shared.Config.Game)
local Net = require(Shared.Modules.Net)
local Signal = require(Shared.Modules.Signal)

local Cfg = GameConfig.Downed

local DownedService = {}
DownedService.Downed = Signal.new() -- (player)
DownedService.Revived = Signal.new() -- (player, reviver?)
DownedService.Died = Signal.new() -- (player, killerSpecies?)

-- Hooks other systems can register (e.g. Ranger "Second Wind" perk): fn(player) -> true to auto-revive
DownedService.AutoReviveChecks = {} :: { (Player) -> boolean }

local downedAt: { [Player]: number } = {}

local function getHumanoid(player: Player): Humanoid?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function killer(player: Player): string?
	local character = player.Character
	local species = character and character:GetAttribute("LastHitBy")
	return if type(species) == "string" then species else nil
end

function DownedService.IsDowned(player: Player): boolean
	return downedAt[player] ~= nil
end

function DownedService.Revive(player: Player, reviver: Player?)
	local humanoid = getHumanoid(player)
	if not humanoid or not downedAt[player] then
		return
	end
	downedAt[player] = nil
	local character = player.Character :: Model
	character:SetAttribute("Downed", nil)
	character:SetAttribute("DownedUntil", nil)
	humanoid.Health = humanoid.MaxHealth * Cfg.ReviveHealthFraction
	local root = character:FindFirstChild("HumanoidRootPart")
	local prompt = root and root:FindFirstChild("RevivePrompt")
	if prompt then
		prompt:Destroy()
	end
	DownedService.Revived:Fire(player, reviver)
	if reviver then
		Net.Get("Feed"):FireAllClients({ Text = `{reviver.DisplayName} revived {player.DisplayName}`, Color = Color3.fromRGB(80, 220, 160) })
	end
end

function DownedService.Kill(player: Player)
	local character = player.Character
	if not character or character:GetAttribute("Dead") then
		return
	end
	downedAt[player] = nil
	character:SetAttribute("Downed", nil)
	character:SetAttribute("Dead", true)
	local species = killer(player)
	DownedService.Died:Fire(player, species)
	Net.Get("PlayerDied"):FireClient(player, species, Cfg.RespawnSeconds)
	Net.Get("Feed"):FireAllClients({
		Text = if species then `{player.DisplayName} was taken by a {species}` else `{player.DisplayName} lost signal`,
		Color = Color3.fromRGB(220, 60, 60),
	})
	character:BreakJoints()
	if require(ReplicatedStorage.Shared.Modules.Place).IsSurvival then
		return -- v171: SurvivalService decides when (and if) you come back
	end
	task.delay(Cfg.RespawnSeconds, function()
		if player.Parent == Players then
			player:LoadCharacter()
		end
	end)
end

local function down(player: Player)
	local character = player.Character
	local humanoid = getHumanoid(player)
	if not character or not humanoid or downedAt[player] or character:GetAttribute("Dead") then
		return
	end
	if character:GetAttribute("IsDino") then
		-- a dino whose body hits 0 HP (reset, fall, anything) just dies and comes back as a Ranger
		local DinoModeService = require(script.Parent.DinoModeService)
		if DinoModeService.IsDino(player) then
			DinoModeService.Revert(player, true)
		else
			DownedService.Kill(player)
		end
		return
	end
	for _, check in DownedService.AutoReviveChecks do
		if check(player) then
			humanoid.Health = humanoid.MaxHealth * Cfg.ReviveHealthFraction
			return
		end
	end
	-- Second Wind ultimate: instant revive while the buff is up
	if (character:GetAttribute("SecondWindUntil") or 0) > workspace:GetServerTimeNow() then
		character:SetAttribute("SecondWindUntil", nil)
		humanoid.Health = humanoid.MaxHealth * 0.5
		Net.Get("Notify"):FireClient(player, { Kind = "Reward", Text = "SECOND WIND" })
		return
	end
	local bleedOut = Cfg.BleedOutSeconds + (character:GetAttribute("BleedOutBonus") or 0)
	downedAt[player] = os.clock()
	humanoid.Health = 1
	character:SetAttribute("Downed", true)
	character:SetAttribute("DownedUntil", workspace:GetServerTimeNow() + bleedOut)
	DownedService.Downed:Fire(player)

	local root = character:FindFirstChild("HumanoidRootPart")
	if root then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "RevivePrompt"
		prompt.ActionText = "Revive"
		prompt.ObjectText = player.DisplayName
		prompt.HoldDuration = Cfg.ReviveHoldSeconds
		prompt.MaxActivationDistance = 9
		prompt.RequiresLineOfSight = false
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		-- v149: the downed player's own client hides it (CargoUI hides prompts with your OwnerId) -
		-- they used to see "Revive" with their own name on it
		prompt:SetAttribute("OwnerId", player.UserId)
		prompt.Parent = root
		prompt.Triggered:Connect(function(reviver)
			if reviver ~= player and not DownedService.IsDowned(reviver) then
				DownedService.Revive(player, reviver)
			end
		end)
	end

	task.delay(bleedOut, function()
		if downedAt[player] and player.Character == character then
			DownedService.Kill(player)
		end
	end)
end

local function onCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	humanoid.BreakJointsOnDeath = false
	downedAt[player] = nil
	humanoid.HealthChanged:Connect(function(health)
		if health <= 0 and not downedAt[player] then
			down(player)
		elseif downedAt[player] and health < 1 then
			humanoid.Health = 1 -- keep downed players at 1 HP; the bleed-out timer decides
		end
	end)
	-- Falling out of the world is instant death.
	task.spawn(function()
		while character.Parent do
			local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root and root.Position.Y < workspace.FallenPartsDestroyHeight + 20 then
				DownedService.Kill(player)
				return
			end
			task.wait(1)
		end
	end)
end

function DownedService.Init()
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(character)
			onCharacter(player, character)
		end)
		if player.Character then
			task.spawn(onCharacter, player, player.Character)
		end
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function(character)
			onCharacter(player, character)
		end)
		if player.Character then
			task.spawn(onCharacter, player, player.Character)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		downedAt[player] = nil
	end)
	Net.OnServerEvent("GiveUp", 1, 2, function(player)
		if downedAt[player] then
			DownedService.Kill(player)
		end
	end)
	-- Reset Character (Roblox menu). Rangers die and respawn at the outpost; dinos die and come
	-- back as a Ranger (the normal dino death cooldown applies).
	local lastReset: { [Player]: number } = {}
	Net.OnServerEvent("ResetCharacter", 1, 2, function(player)
		if os.clock() - (lastReset[player] or 0) < 3 then
			return
		end
		lastReset[player] = os.clock()
		local DinoModeService = require(script.Parent.DinoModeService)
		if DinoModeService.IsDino(player) then
			Net.Get("PlayerDied"):FireClient(player, nil, 3)
			DinoModeService.Revert(player, true)
			return
		end
		if player:GetAttribute("Run_Dead") then
			return
		end
		local character = player.Character
		if character and not character:GetAttribute("Dead") then
			DownedService.Kill(player)
		elseif not character then
			player:LoadCharacter()
		end
	end)
end

return DownedService
