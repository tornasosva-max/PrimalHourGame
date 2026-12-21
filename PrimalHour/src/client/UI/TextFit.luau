-- TextFit: makes every text label in the game's UI shrink to fit its box instead of spilling
-- out of it. Each label keeps its designed TextSize as the maximum (UITextSizeConstraint), so
-- text that already fits looks exactly the same; only text that's too long gets smaller.
-- Works on everything, including labels created later (shop cards, quest rows, toasts...).

local Players = game:GetService("Players")

local TextFit = {}

local MIN_SIZE = 8
local done = setmetatable({}, { __mode = "k" }) -- label -> its update()
-- v154 "Bigger text" setting: every label may grow up to BIG x its designed size. It's still
-- TextScaled inside its own box, so bigger text never spills out (it only grows where there's room).
local BIG = 1.25
local bigOn = false

-- v163: labels whose own builder already made them TextScaled (most of the HUD, the Cartoon kit)
-- filled their box top to bottom too. They keep the biggest size their builder gave them, but now
-- also never get taller than 84 % of the box.
local function trim(label: TextLabel)
	local c = label:FindFirstChildOfClass("UITextSizeConstraint")
	local mine = false
	if not c then
		c = Instance.new("UITextSizeConstraint")
		c.MaxTextSize = 100
		c.Parent = label
		mine = true
	end
	local design = c.MaxTextSize
	local lastSet = -1
	local function update()
		if c.MaxTextSize ~= lastSet then
			design = c.MaxTextSize -- the builder changed it
		end
		local h = label.AbsoluteSize.Y
		if h <= 0 then
			return
		end
		local max = math.max(1, math.floor(math.min(design, h * 0.84)))
		if c.MinTextSize > max then
			c.MinTextSize = max
		end
		lastSet = max
		c.MaxTextSize = max
	end
	-- a builder that adds its own constraint a moment later wins over the stand-in
	label.ChildAdded:Connect(function(child)
		if mine and child:IsA("UITextSizeConstraint") and child ~= c then
			mine = false
			c:Destroy()
			c = child
			lastSet = -1
			c:GetPropertyChangedSignal("MaxTextSize"):Connect(update)
			update()
		end
	end)
	c:GetPropertyChangedSignal("MaxTextSize"):Connect(update)
	label:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
	update()
end

local function fit(obj: Instance)
	if done[obj] or not (obj:IsA("TextLabel") or obj:IsA("TextButton")) then
		return
	end
	local label = obj :: TextLabel
	if label.AutomaticSize ~= Enum.AutomaticSize.None then
		return
	end
	if label:GetAttribute("NoFit") or label:FindFirstAncestor("PH_Loading") then
		return
	end
	if label.TextScaled then
		done[obj] = function() end
		trim(label)
		return
	end
	local constraint = label:FindFirstChildOfClass("UITextSizeConstraint")
	if not constraint then
		constraint = Instance.new("UITextSizeConstraint")
		constraint.Parent = label
	end
	-- v145: the constraint works in SCREEN pixels (after UIScale), so on a small/phone screen a
	-- scaled-down 12-px box is only ~7 px tall and a fixed 8-px minimum pushed the text out of it.
	-- The minimum now never exceeds the label's real height, so the text always stays inside.
	-- v163: text used to fill its box right to the edges (a 26 px number in a 28 px box, outline
	-- and all), so it looked too big for its box, and it kept its full size when the panel around it
	-- was shrunk. Now the biggest size follows the panel's shrink and leaves a little room: at most
	-- 84 % of the box height.
	local function update()
		local k = 1
		local node: Instance? = label
		while node and not node:IsA("LayerCollector") do
			local s = node:FindFirstChildOfClass("UIScale")
			if s then
				k *= s.Scale
			end
			node = node.Parent
		end
		local h = math.floor(label.AbsoluteSize.Y)
		local want = label.TextSize * (if bigOn then BIG else 1) * k
		if h > 0 then
			want = math.min(want, h * 0.84)
		end
		constraint.MaxTextSize = math.max(1, math.floor(want))
		constraint.MinTextSize = math.clamp(if h > 0 then h else MIN_SIZE, 1, math.min(MIN_SIZE, constraint.MaxTextSize))
	end
	done[obj] = update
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
	-- v154 Bigger text (Settings)
	task.spawn(function()
		local SettingsController = require(script.Parent.Parent.Controllers.SettingsController)
		local function apply()
			local on = SettingsController.Get("BigText") == true
			if on == bigOn then
				return
			end
			bigOn = on
			for _, update in done do
				task.spawn(update)
			end
		end
		SettingsController.Changed:Connect(function(key)
			if key == "BigText" then
				apply()
			end
		end)
		apply()
	end)
end

return TextFit
