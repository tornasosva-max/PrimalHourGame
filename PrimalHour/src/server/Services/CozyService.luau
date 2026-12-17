-- CozyService (v154): night is scary on purpose, but younger Rangers need a safe, cosy place too.
--  * At nightfall, newer Rangers out in the wild get a friendly heads-up: the base and camps are SAFE.
--  * The Cozy Campfire on the base plaza (OutpostBuilder.CozyCampfire): hold the prompt to roast a
--    marshmallow on a stick. It heals you to full. Roast one at night and you get a small
--    COZY NIGHT bonus at dawn if you're still safe (kept small: hunting at night pays more).

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local RewardService = require(Services.RewardService)
local DayNightService = require(Services.DayNightService)

local CozyService = {}

local COZY_BONUS = 40 -- Credits at dawn
local NEW_RANGER_LEVEL = 12 -- the nightfall heads-up goes to Rangers up to this level
local COOLDOWN = 8

local cozy: { [Player]: boolean } = {}
local lastRoast: { [Player]: number } = {}

-- a marshmallow on a stick in your right hand for a few seconds
local function roastStick(character: Model)
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	if not hand or not hand:IsA("BasePart") then
		return
	end
	local model = Instance.new("Model")
	model.Name = "PH_Marshmallow"
	local function piece(name: string, size: Vector3, offset: CFrame, color: Color3): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = Enum.Material.Plastic
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CFrame = hand.CFrame * offset
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = hand
		weld.Part1 = p
		weld.Parent = p
		p.Parent = model
		return p
	end
	local stickCf = CFrame.new(0, -hand.Size.Y / 2, -1.4) * CFrame.Angles(math.rad(-70), 0, 0)
	piece("Stick", Vector3.new(0.15, 0.15, 3), stickCf, Color3.fromRGB(120, 84, 50))
	local mallow = piece("Mallow", Vector3.new(0.55, 0.55, 0.7), stickCf * CFrame.new(0, 0, -1.6), Color3.fromRGB(255, 248, 236))
	model.Parent = character
	task.delay(1.6, function()
		if mallow.Parent then
			mallow.Color = Color3.fromRGB(214, 150, 80) -- golden brown!
		end
	end)
	task.delay(4, function()
		model:Destroy()
	end)
end

local function roast(player: Player)
	local now = os.clock()
	if now - (lastRoast[player] or 0) < COOLDOWN then
		return
	end
	lastRoast[player] = now
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 or character:GetAttribute("Downed") then
		return
	end
	humanoid.Health = humanoid.MaxHealth
	roastStick(character)
	if DayNightService.IsNight() then
		local first = not cozy[player]
		cozy[player] = true
		RewardService.Toast(player, if first then `Yum, a toasty marshmallow! You're safe here. Stay till morning for a COZY NIGHT bonus!` else "Yum! Another marshmallow!", "Reward")
	else
		RewardService.Toast(player, "Yum, a toasty marshmallow! Full health!", "Reward")
	end
end

local function hookCampfire()
	local world = workspace:FindFirstChild("World")
	local outpost = world and world:FindFirstChild("Outpost")
	local fire = outpost and outpost:FindFirstChild("CozyCampfire")
	local spot = fire and fire:FindFirstChild("RoastSpot")
	if not spot then
		warn("[PRIMAL HOUR] CozyService: no CozyCampfire in the Outpost (rebuild the base)")
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "RoastPrompt"
	prompt.ActionText = "Roast a marshmallow"
	prompt.ObjectText = "Cozy Campfire"
	prompt.HoldDuration = 1.2
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = spot
	prompt.Triggered:Connect(roast)
end

function CozyService.Init()
	task.spawn(hookCampfire)

	DayNightService.PhaseChanged:Connect(function(phase)
		if phase == "Night" then
			table.clear(cozy)
			local LevelService = require(Services.LevelService)
			for _, p in Players:GetPlayers() do
				if p:GetAttribute("InSafeZone") ~= true and LevelService.Level(p) <= NEW_RANGER_LEVEL then
					RewardService.Toast(p, "Night is here! Scared? The BASE and CAMPS are safe: dinos can't get in!", "Info")
				end
			end
		elseif phase == "Dawn" then
			for p in cozy do
				if p.Parent and p:GetAttribute("InSafeZone") == true then
					RewardService.Grant(p, { Credits = COZY_BONUS }, "CozyNight", { TimeOfDay = false, Exact = true, Text = "COZY NIGHT BONUS" })
				end
			end
			table.clear(cozy)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		cozy[p] = nil
		lastRoast[p] = nil
	end)
end

return CozyService
