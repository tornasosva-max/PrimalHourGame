-- ControlsUI: a small "CONTROLS" card on the right edge listing every key. Close it with the ✕
-- (it stays closed: setting ShowControls) and bring it back any time with C. Shows the
-- driving keys while you're in a vehicle and gamepad/touch hints on those devices.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local UIKit = require(UI.UIKit)
local SettingsController = require(Controllers.SettingsController)
local Theme = UIKit.Theme

local player = Players.LocalPlayer

local ControlsUI = {}

local ON_FOOT = {
	{ "WASD", "Move" },
	{ "SHIFT", "Sprint (uses stamina)" },
	{ "SPACE", "Jump" },
	{ "LMB", "Fire / swing" },
	{ "RMB", "Aim down sights" },
	{ "R", "Reload" },
	{ "1 - 5", "Quick-bar slot (same key again = holster)" },
	{ "Q", "Weapon alt-fire" },
	{ "G", "Throw grenade" },
	{ "H", "Heal (syringe / bandage)" },
	{ "E", "Interact · mine · dig · capture · else: swap guns / utility bar" },
	{ "F", "Class ultimate" },
	{ "V", "Swap camera shoulder" },
	{ "P", "Photo a dino" },
	{ "T / TAB", "Wrist tablet (map, items, pets, skills...)" },
	{ "M", "Map" },
	{ "ALT", "Free / lock the mouse" },
	{ "C", "Show / hide this card" },
}

-- What the card shows by default: just the keys you need every minute. MORE KEYS shows ON_FOOT.
local ESSENTIAL = {
	{ "WASD", "Move" },
	{ "SHIFT", "Sprint" },
	{ "SPACE", "Jump · open wingsuit" },
	{ "LMB / RMB", "Shoot / aim" },
	{ "E", "Interact · swap guns / utility" },
	{ "F", "Ultimate" },
	{ "T", "Tablet (map, items, pets...)" },
	{ "C", "Hide this card" },
}

local DRIVING = {
	{ "W / S", "Throttle / brake" },
	{ "A / D", "Steer" },
	{ "SPACE", "Get out" },
	{ "H", "Horn" },
	{ "F", "Flip the vehicle upright" },
	{ "LMB", "Passengers: shoot" },
	{ "C", "Show / hide this card" },
}

local GAMEPAD = {
	{ "L-STICK", "Move · click to sprint" },
	{ "A", "Jump" },
	{ "R2 / L2", "Fire / aim" },
	{ "X", "Reload" },
	{ "Y", "Alt-fire · interact" },
	{ "R1 / L1", "Next / previous slot" },
	{ "D-LEFT", "Throw grenade" },
	{ "D-UP", "Wrist tablet" },
	{ "D-RIGHT", "Swap shoulder" },
	{ "D-DOWN", "Photo" },
	{ "R3", "Class ultimate" },
}

local gui: ScreenGui
local card: Frame
local list: Frame
local header: TextLabel
local moreButton: TextButton
local cardScale: UIScale
local currentSet = nil
local expanded = false

local function seated(): boolean
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	return h ~= nil and h.SeatPart ~= nil
end

local function chooseSet()
	if UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then
		return GAMEPAD, "CONTROLS · GAMEPAD"
	end
	if seated() then
		return DRIVING, "CONTROLS · VEHICLE"
	end
	return if expanded then ON_FOOT else ESSENTIAL, "CONTROLS"
end

-- Keep the card between the backpack pill (top-right) and the weapon card: shrink it on short screens.
local function fit()
	if not card or not cardScale then
		return
	end
	local vp = workspace.CurrentCamera.ViewportSize
	local room = vp.Y - 172 - 160 -- weapon card + ultimate meter below, backpack pill above
	cardScale.Scale = math.clamp(room / math.max(card.Size.Y.Offset, 1), 0.55, 1)
end

local function render()
	local set, title = chooseSet()
	if set == currentSet then
		return
	end
	currentSet = set
	header.Text = title
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for i, entry in set do
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.LayoutOrder = i
		row.Size = UDim2.new(1, 0, 0, 17)
		row.Parent = list
		local key = Instance.new("TextLabel")
		key.BackgroundColor3 = Theme.PanelLight
		key.BorderSizePixel = 0
		key.FontFace = Theme.Mono
		key.TextSize = 11
		key.TextColor3 = Theme.Accent
		key.Text = entry[1]
		key.Size = UDim2.fromOffset(62, 15)
		key.Position = UDim2.fromOffset(0, 1)
		key.TextTruncate = Enum.TextTruncate.AtEnd
		key.Parent = row
		UIKit.Corner(key, 3)
		UIKit.Label({ Text = entry[2], TextSize = 11, TextColor3 = Theme.Text, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(70, 0), Size = UDim2.new(1, -70, 1, 0), Parent = row })
	end
	local hasMore = set == ESSENTIAL or set == ON_FOOT
	moreButton.Visible = hasMore
	moreButton.Text = if expanded then "FEWER KEYS  -" else "MORE KEYS  +"
	card.Size = UDim2.fromOffset(232, 34 + #set * 19 + (if hasMore then 50 else 24))
	fit()
end

local function setShown(shown: boolean, animate: boolean?)
	-- phones / tablets have no keys: the labelled touch buttons explain themselves instead
	gui.Enabled = not require(Controllers.Device).IsMobile()
	card.Visible = true
	-- sits above the weapon card + Ultimate meter (taller since v96)
	local target = if shown then UDim2.new(1, -16, 1, -172) else UDim2.new(1, 250, 1, -172)
	if animate then
		local t = TweenService:Create(card, TweenInfo.new(0.3, Enum.EasingStyle.Quart), { Position = target })
		t:Play()
		if not shown then
			t.Completed:Once(function()
				if card.Position == target then
					card.Visible = false
				end
			end)
		end
	else
		card.Position = target
		card.Visible = shown
	end
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_Controls"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")

	card = UIKit.Panel({
		Name = "Card",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -16, 1, -162), -- clears the weapon card even when the HUD scales up
		Size = UDim2.fromOffset(232, 300),
		Parent = gui,
	})
	card.BackgroundTransparency = 0.25
	UIKit.Stroke(card, Theme.PanelLight, 1, 0.1)

	local accent = Instance.new("Frame")
	accent.BackgroundColor3 = Theme.Accent
	accent.BorderSizePixel = 0
	accent.Size = UDim2.new(0, 3, 1, -16)
	accent.Position = UDim2.fromOffset(0, 8)
	accent.Parent = card

	header = UIKit.Label({ Text = "CONTROLS", FontFace = Theme.Display, TextSize = 13, TextColor3 = Theme.Accent, Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -44, 0, 18), Parent = card })

	local close = Instance.new("TextButton")
	close.Text = "X"
	close.FontFace = Theme.Display
	close.TextSize = 12
	close.TextColor3 = Theme.Text
	close.BackgroundColor3 = Theme.PanelLight
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -8, 0, 7)
	close.Size = UDim2.fromOffset(22, 22)
	close.Parent = card
	UIKit.Corner(close, 4)
	close.Activated:Connect(function()
		SettingsController.Set("ShowControls", false)
	end)

	list = Instance.new("Frame")
	list.BackgroundTransparency = 1
	list.Position = UDim2.fromOffset(12, 32)
	list.Size = UDim2.new(1, -20, 1, -58)
	list.Parent = card
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 2)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	UIKit.Label({ Text = "Press C to bring this back.", TextSize = 10, TextColor3 = Theme.TextDim, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -6), Size = UDim2.new(1, -20, 0, 14), Parent = card })

	moreButton = Instance.new("TextButton")
	moreButton.Name = "More"
	moreButton.FontFace = Theme.Display
	moreButton.TextSize = 12
	moreButton.TextColor3 = Theme.Text
	moreButton.BackgroundColor3 = Theme.PanelLight
	moreButton.AnchorPoint = Vector2.new(0, 1)
	moreButton.Position = UDim2.new(0, 12, 1, -24)
	moreButton.Size = UDim2.new(1, -24, 0, 22)
	moreButton.Parent = card
	UIKit.Corner(moreButton, 4)
	moreButton.Activated:Connect(function()
		expanded = not expanded
		currentSet = nil
		render()
	end)

	cardScale = Instance.new("UIScale")
	cardScale.Parent = card
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
end

function ControlsUI.Init()
	build()
	render()
	setShown(false)
	-- wait for saved settings + the loading screen before showing
	task.spawn(function()
		while not player:GetAttribute("PH_Loaded") do
			task.wait(0.5)
		end
		setShown(SettingsController.Get("ShowControls") ~= false, true)
	end)
	SettingsController.Changed:Connect(function(key, value)
		if key == "ShowControls" and player:GetAttribute("PH_Loaded") then
			setShown(value, true)
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or input.KeyCode ~= Enum.KeyCode.C then
			return
		end
		SettingsController.Set("ShowControls", not (SettingsController.Get("ShowControls") ~= false))
	end)
	-- swap between on-foot / vehicle lists
	task.spawn(function()
		while true do
			task.wait(0.5)
			render()
			gui.Enabled = not require(Controllers.Device).IsMobile()
		end
	end)
	UserInputService.LastInputTypeChanged:Connect(render)
end

return ControlsUI
