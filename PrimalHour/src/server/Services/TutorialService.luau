-- TutorialService: the first-session guide. A brand-new Ranger learns the whole loop in about a
-- minute: leave the base -> shoot a dino -> mine amber -> sell it -> craft -> spend Credits.
--
-- Progress is saved in data.Tutorial (0 = not started, 1..#STEPS = current step, DONE = finished)
-- and mirrored to the player attribute "TutorialStep" for the client (TutorialUI), which draws
-- the welcome card, the objective tracker and the waypoint arrow. Each step pays a few Credits.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Modules.Net)

local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local RewardService = require(Services.RewardService)

local TutorialService = {}

-- Must match the client's step list (Config-free on purpose: the text lives in TutorialUI).
-- v95: "Craft" (make something at the Crafting Station) comes right after selling.
local STEPS = { "LeaveBase", "HitDino", "MineAmber", "SellCargo", "Craft", "OpenArmory", "OpenGeneLab" }
local REWARDS = { 100, 150, 200, 250, 250, 300, 300 }
local VERSION = 2 -- data.TutorialV: bumped when a step is inserted, so saved progress is shifted
local DONE = #STEPS + 1
TutorialService.Steps = STEPS

local function setStep(player: Player, step: number)
	local data = DataService.GetData(player)
	if not data then
		return
	end
	data.Tutorial = step
	player:SetAttribute("TutorialStep", step)
end

local function current(player: Player): string?
	local data = DataService.GetData(player)
	local step = data and data.Tutorial or DONE
	return STEPS[step]
end

-- A small, harmless herd right outside the gate, so step 2 always has something to shoot.
local function spawnPractiseHerd(player: Player)
	local DinoService = require(Services.DinoService)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local center = Vector3.new(0, 0, 690)
	for _, d in DinoService.All() do
		if not d.Owner and not d.Dead and d.Root and (d.Root.Position - center).Magnitude < 160 then
			return -- there's already something to shoot nearby
		end
	end
	if root and (root.Position - center).Magnitude > 400 then
		center = root.Position + root.CFrame.LookVector * 60
	end
	local group = {}
	for i = 1, 3 do
		local a = i / 3 * math.pi * 2
		DinoService.Spawn("Parasaurolophus", center + Vector3.new(math.cos(a) * 14, 0, math.sin(a) * 14), { Group = group, GroupIndex = i })
	end
end

local function advance(player: Player, finished: string)
	local data = DataService.GetData(player)
	if not data or STEPS[data.Tutorial] ~= finished or player:GetAttribute("DinoFree") then
		return -- (v168: the tutorial waits while you're the free T-Rex)
	end
	local step = data.Tutorial
	-- (no banner text: TutorialUI shows its own "STEP COMPLETE")
	RewardService.Grant(player, { Credits = REWARDS[step] }, "Tutorial", { TimeOfDay = false })
	-- v138: every step is worth Explorer XP too (the whole tutorial lands you on Level 2)
	require(Services.LevelService).AddXP(player, if step + 1 == DONE then 400 else 120, "Tutorial", { Raw = true })
	setStep(player, step + 1)
	Net.Get("Tutorial"):FireClient(player, "StepDone", step)
	local nextStep = STEPS[step + 1]
	if nextStep == "HitDino" then
		spawnPractiseHerd(player)
	elseif nextStep == "MineAmber" then
		-- mining needs a Pickaxe: the expedition issues a free one
		if not data.Gadgets.Pickaxe then
			data.Gadgets.Pickaxe = true
			DataService.Replicate(player, "Gadgets")
			RewardService.Toast(player, "You got a Pickaxe! Look for orange crystals.", "Reward")
		end
	elseif nextStep == "Craft" then
		-- enough Hide + Scrap that the first craft (a Bandage) always works
		require(Services.LootService).AddMaterials(player, { Hide = 4, Scrap = 3 }, "Tutorial", true)
		RewardService.Toast(player, "You got Hide and Scrap! Go craft with it.", "Reward")
	elseif step + 1 == DONE then
		RewardService.Grant(player, { Credits = 500 }, "Tutorial", { TimeOfDay = false })
	end
end

function TutorialService.Notify(player: Player, event: string)
	advance(player, event)
end

local function onLoaded(player: Player, data)
	if data.Tutorial == nil or data.Tutorial == 0 then
		-- returning players (from before the tutorial existed) skip it
		local veteran = (data.Stats and ((data.Stats.Kills or 0) > 0 or (data.Stats.CreditsEarned or 0) > 1500)) or next(data.Journal or {}) ~= nil
		data.Tutorial = if veteran then DONE else 1
	elseif (data.TutorialV or 1) < 2 and data.Tutorial >= 5 then
		-- saved before the Craft step existed: everything from step 5 on moved down one
		data.Tutorial += 1
	end
	data.TutorialV = VERSION
	player:SetAttribute("TutorialStep", data.Tutorial)
end

function TutorialService.Init()
	DataService.ProfileLoaded:Connect(onLoaded)
	for _, p in Players:GetPlayers() do
		local data = DataService.GetData(p)
		if data then
			onLoaded(p, data)
		end
	end

	-- 1. leave the base
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, p in Players:GetPlayers() do
				if current(p) == "LeaveBase" and p:GetAttribute("InMainBase") == false and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
					advance(p, "LeaveBase")
				end
			end
		end
	end)
	-- 2. hit any wild dino
	require(Services.DamageService).Damaged:Connect(function(target, _, info)
		local p = info and info.Player
		if p and typeof(p) == "Instance" and p:IsA("Player") and not target:GetAttribute("IsDino") and target:GetAttribute("Species") then
			advance(p, "HitDino")
		end
	end)
	-- 3. mine amber
	require(Services.ResourceService).AmberMined:Connect(function(p)
		advance(p, "MineAmber")
	end)
	-- 4. sell cargo
	require(Services.CargoService).Sold:Connect(function(p)
		advance(p, "SellCargo")
	end)
	-- 5. open the Armory (or buy anything)
	require(Services.ShopService).Purchased:Connect(function(p)
		advance(p, "OpenArmory")
	end)
	Net.OnServerEvent("Tutorial", 4, 6, function(player, action, arg)
		if action == "Skip" then
			local data = DataService.GetData(player)
			if data and data.Tutorial < DONE then
				-- skipping still hands out the Pickaxe so nobody gets stuck
				if not data.Gadgets.Pickaxe then
					data.Gadgets.Pickaxe = true
					DataService.Replicate(player, "Gadgets")
				end
				setStep(player, DONE)
			end
		elseif action == "Opened" and (arg == "Armory" or arg == "Gear") then
			advance(player, "OpenArmory")
		elseif action == "Opened" and arg == "GeneLab" then
			advance(player, "OpenGeneLab")
		elseif action == "Restart" then
			setStep(player, 1)
		end
	end)
end

return TutorialService
