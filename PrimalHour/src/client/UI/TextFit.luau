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
	-- v145: the constraint works in SCREEN pixels (after UIScale), so on a small/phone screen a
	-- scaled-down 12-px box is only ~7 px tall and a fixed 8-px minimum pushed the text out of it.
	-- The minimum now never exceeds the label's real height, so the text always stays inside.
	local function update()
		constraint.MaxTextSize = math.max(1, math.floor(label.TextSize))
		local h = math.floor(label.AbsoluteSize.Y)
		constraint.MinTextSize = math.clamp(if h > 0 then h else MIN_SIZE, 1, math.min(MIN_SIZE, constraint.MaxTextSize))
	end
	update()
	label.TextScaled = true
	-- scripts that change TextSize later still get their size; a resize/UIScale change re-fits
	label:GetPropertyChangedSignal("TextSize"):Connect(update)
	label:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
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
