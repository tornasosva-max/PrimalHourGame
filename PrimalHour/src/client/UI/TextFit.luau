-- TextFit: makes every text label in the game's UI shrink to fit its box instead of spilling
-- out of it. Each label keeps its designed TextSize as the maximum (UITextSizeConstraint), so
-- text that already fits looks exactly the same; only text that's too long gets smaller.
-- Works on everything, including labels created later (shop cards, quest rows, toasts...).

local Players = game:GetService("Players")

local TextFit = {}

local MIN_SIZE = 8
local done = setmetatable({}, { __mode = "k" })

local function fit(obj: Instance)
	if done[obj] or not (obj:IsA("TextLabel") or obj:IsA("TextButton")) then
		return
	end
	local label = obj :: TextLabel
	if label.TextScaled or label.AutomaticSize ~= Enum.AutomaticSize.None then
		return
	end
	if label:GetAttribute("NoFit") or label:FindFirstAncestor("PH_Loading") then
		return
	end
	done[obj] = true
	local constraint = label:FindFirstChildOfClass("UITextSizeConstraint")
	if not constraint then
		constraint = Instance.new("UITextSizeConstraint")
		constraint.Parent = label
	end
	constraint.MaxTextSize = math.max(1, math.floor(label.TextSize))
	constraint.MinTextSize = math.min(MIN_SIZE, constraint.MaxTextSize)
	label.TextScaled = true
	-- scripts that change TextSize later still get their size
	label:GetPropertyChangedSignal("TextSize"):Connect(function()
		constraint.MaxTextSize = math.max(1, math.floor(label.TextSize))
		constraint.MinTextSize = math.min(MIN_SIZE, constraint.MaxTextSize)
	end)
end

function TextFit.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	for _, d in playerGui:GetDescendants() do
		fit(d)
	end
	playerGui.DescendantAdded:Connect(function(d)
		-- wait for the builder to finish setting the label's properties
		task.defer(fit, d)
	end)
end

return TextFit
