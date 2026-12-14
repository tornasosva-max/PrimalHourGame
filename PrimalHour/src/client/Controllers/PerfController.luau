-- PerfController: client-side level of detail for decorative lights. The world has a few
-- hundred small glow lights (fungus, lava); only the ones near the camera are switched on,
-- with a shorter range on phones / low graphics settings. Neon materials still glow, so
-- distant clusters keep their look without the per-light cost.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local PerfController = {}

-- v145: the Deep Mines too (~1,000 crystal / ore / lantern lights, the biggest light count in the place)
local DECOR = { GlowFungus = true, LavaGlow = true, Mines = true }
-- light -> its nearest Model (ore veins switch their lights off with a "Depleted" attribute, which
-- this LOD must not undo)
local lights: { [Light]: Instance | boolean } = {}

local function isDecor(light: Instance): boolean
	local node = light.Parent
	while node and node ~= workspace do
		if DECOR[node.Name] then
			return true
		end
		node = node.Parent
	end
	return false
end

local function track(inst: Instance)
	if inst:IsA("Light") and isDecor(inst) then
		lights[inst] = inst:FindFirstAncestorWhichIsA("Model") or true
	end
end

local function lowEnd(): boolean
	local ok, level = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	local mobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	return mobile or (ok and level > 0 and level <= 4)
end

function PerfController.Init()
	task.spawn(PerfController.Run) -- never block the other controllers' Init
end

function PerfController.Run()
	local world = workspace:WaitForChild("World", 30)
	if not world then
		return
	end
	for _, d in world:GetDescendants() do
		track(d)
	end
	world.DescendantAdded:Connect(track) -- streamed-in parts
	world.DescendantRemoving:Connect(function(d)
		lights[d :: any] = nil
	end)
	task.spawn(function()
		while true do
			local radius = if lowEnd() then 70 else 160
			local cam = workspace.CurrentCamera
			local pos = cam and cam.CFrame.Position
			if pos then
				for light, model in lights do
					local part = light.Parent
					if part and part:IsA("BasePart") then
						local depleted = typeof(model) == "Instance" and model:GetAttribute("Depleted") == true
						light.Enabled = not depleted and (part.Position - pos).Magnitude < radius
					end
				end
			end
			task.wait(1)
		end
	end)
	local _ = Players.LocalPlayer
end

return PerfController
