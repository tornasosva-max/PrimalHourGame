-- MovementController: sprint (with stamina), aim, walk speed, tar slow, downed crawl.
-- Keyboard: Shift = sprint, RMB = aim, Alt = free / lock the cursor (toggle).
-- Gamepad: L3 = sprint, L2 = aim. Touch: on-screen Sprint / Aim buttons.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local GameConfig = require(ReplicatedStorage.Shared.Config.Game)
local WorldConfig = require(ReplicatedStorage.Shared.Config.World)
local DinoMode = require(ReplicatedStorage.Shared.Config.DinoMode)
local WorldShape = require(ReplicatedStorage.Shared.Modules.WorldShape)
local State = require(script.Parent.State)
local Actions = require(script.Parent.Actions)

local player = Players.LocalPlayer
local Move = GameConfig.Movement

local LOBBY = require(ReplicatedStorage.Shared.Modules.Place).IsLobby

local MovementController = {}
MovementController.SpeedMultiplier = 1 -- gadgets / perks / Chrono slow etc. can change this
MovementController.InfiniteStamina = LOBBY -- Adrenaline Shot (and the lobby: run as long as you like)

local sprintHeld = false
local touchSprintToggled = false
local stamina = Move.MaxStamina
local lastDrain = 0
local exhausted = false
local wasDino = false
local tarParams = RaycastParams.new()
tarParams.FilterType = Enum.RaycastFilterType.Exclude

local function onSprint(_, inputState, input)
	if input.UserInputType == Enum.UserInputType.Touch then
		if inputState == Enum.UserInputState.Begin then
			touchSprintToggled = not touchSprintToggled
		end
	else
		sprintHeld = inputState == Enum.UserInputState.Begin
	end
	return Enum.ContextActionResult.Pass
end

local function onAim(_, inputState)
	State.Set("Aiming", inputState == Enum.UserInputState.Begin and not State.Downed)
	return Enum.ContextActionResult.Pass
end

-- Alt toggles the free mouse: press once to unlock it, press again to lock it (no holding).
local altFree = false
local function onFreeMouse(_, inputState)
	if inputState == Enum.UserInputState.Begin then
		altFree = not altFree
		State.SetMouseFree("AltHeld", altFree)
	end
	return Enum.ContextActionResult.Pass
end

local function update(dt: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local downed = character:GetAttribute("Downed") == true
	if downed ~= State.Downed then
		State.Set("Downed", downed)
		if downed then
			State.Set("Aiming", false)
		end
	end

	local moving = humanoid.MoveDirection.Magnitude > 0.1
	if not moving then
		touchSprintToggled = false
	end
	local wantsSprint = (sprintHeld or touchSprintToggled) and not State.Aiming and not downed and moving
	if LOBBY and moving and UserInputService.PreferredInput == Enum.PreferredInput.Touch then
		wantsSprint = true -- (v179: phones always run there, no button needed)
	end

	-- Stamina drains while sprinting. Running out only stops the sprint: you drop back to your
	-- normal walk speed (never slower) until it has refilled to MinStaminaToSprint.
	local isDino = character:GetAttribute("IsDino") == true
	local maxStamina, regen, drain, minToSprint, regenDelay
	if isDino then
		-- dinos: a big, slow-draining tank built for crossing the map (Config.DinoMode.Movement)
		local DM = DinoMode.Movement
		maxStamina, regen, minToSprint, regenDelay = DM.MaxStamina, DM.Regen, DM.MinToSprint, DM.RegenDelay
		drain = character:GetAttribute("DinoStaminaDrain") or DM.SprintDrain
		if wasDino ~= true then
			stamina = maxStamina -- fresh dino, full tank
		end
	else
		maxStamina = Move.MaxStamina * (1 + (player:GetAttribute("PerkMaxStamina") or 0))
		regen = Move.StaminaRegen * (1 + (player:GetAttribute("PerkStaminaRegen") or 0))
		drain, minToSprint, regenDelay = Move.SprintDrain, Move.MinStaminaToSprint, Move.RegenDelay
		stamina = math.min(stamina, maxStamina)
	end
	wasDino = isDino
	if exhausted and stamina >= minToSprint then
		exhausted = false
	end
	local sprinting = wantsSprint and not exhausted and stamina > 0
	if sprinting and not MovementController.InfiniteStamina then
		stamina = math.max(0, stamina - drain * dt)
		lastDrain = os.clock()
		if stamina <= 0 then
			exhausted = true
		end
	elseif os.clock() - lastDrain > regenDelay then
		stamina = math.min(maxStamina, stamina + regen * dt)
	end
	State.Set("Sprinting", sprinting)
	State.Stamina = stamina / maxStamina

	-- Tar slows you only on real tar (terrain Asphalt), never on the base's asphalt road parts
	local onTar = false
	if humanoid.FloorMaterial == Enum.Material.SmoothPlastic then
		-- v121: the Candy biome's melted chocolate (SmoothPlastic blocks on the old tar cells)
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local p = root.Position
			onTar = WorldShape.IsTar(p.X, p.Z) and p.Y < (WorldShape.Level.TarPits or 22) + 7
		end
	elseif humanoid.FloorMaterial == Enum.Material.Asphalt then
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			tarParams.FilterDescendantsInstances = { character }
			local hit = workspace:Raycast(root.Position, Vector3.new(0, -8, 0), tarParams)
			onTar = hit ~= nil and hit.Instance:IsA("Terrain")
		end
	end

	local speed = Move.WalkSpeed
	if character:GetAttribute("IsDino") then
		-- Dino Mode: species walk / run speeds
		speed = if sprinting then (character:GetAttribute("DinoRun") or 24) else (character:GetAttribute("DinoWalk") or 12)
		if onTar then
			speed *= WorldConfig.Hazards.TarSlow
		end
		humanoid.WalkSpeed = speed * MovementController.SpeedMultiplier
		return
	end
	if downed then
		speed = Move.CrawlSpeed
	elseif State.Aiming then
		speed = Move.AimWalkSpeed
	elseif sprinting then
		speed = Move.SprintSpeed * (1 + (player:GetAttribute("PerkSprintSpeed") or 0))
	end
	if onTar then
		speed *= WorldConfig.Hazards.TarSlow -- tar pits
	end
	humanoid.WalkSpeed = speed * MovementController.SpeedMultiplier
	humanoid.JumpHeight = if downed then 0 else 7.2
end

-- Mobile SPRINT button lights up while the tap-to-sprint toggle is on
function MovementController.IsSprintToggled(): boolean
	return touchSprintToggled
end

function MovementController.GetStamina(): number
	return State.Stamina
end

function MovementController.RestoreStamina(amount: number)
	stamina = math.min(Move.MaxStamina, stamina + amount)
end

local function onCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	-- Downed system: the server decides when a Ranger really dies.
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	humanoid.BreakJointsOnDeath = false
	stamina = Move.MaxStamina
end

function MovementController.Init()
	Actions.Bind("PH_Sprint", onSprint, not LOBBY, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3)
	if not LOBBY then -- (nothing to aim in the lobby)
		ContextActionService:SetTitle("PH_Sprint", "Sprint")
		ContextActionService:SetPosition("PH_Sprint", UDim2.new(1, -95, 1, -230))
		Actions.Bind("PH_Aim", onAim, true, Enum.UserInputType.MouseButton2, Enum.KeyCode.ButtonL2)
		ContextActionService:SetTitle("PH_Aim", "Aim")
		ContextActionService:SetPosition("PH_Aim", UDim2.new(1, -170, 1, -230))
	end

	ContextActionService:BindAction("PH_FreeMouse", onFreeMouse, false, Enum.KeyCode.LeftAlt)

	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	player.CharacterAdded:Connect(onCharacter)
	RunService.Heartbeat:Connect(update)

	-- Reset Character (Roblox menu): our characters can't use the normal "Health = 0" death (the
	-- Dead state is off for the downed system), so the server does the reset instead.
	local resetEvent = Instance.new("BindableEvent")
	resetEvent.Event:Connect(function()
		require(ReplicatedStorage.Shared.Modules.Net).Get("ResetCharacter"):FireServer()
	end)
	task.spawn(function()
		local StarterGui = game:GetService("StarterGui")
		for _ = 1, 30 do
			if pcall(function()
				StarterGui:SetCore("ResetButtonCallback", resetEvent)
			end) then
				return
			end
			task.wait(1)
		end
	end)
end

return MovementController
