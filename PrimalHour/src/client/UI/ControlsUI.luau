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
	{ "P", "Photo a dino (gives DNA!)" },
	{ "T / TAB", "Wrist tablet (map, items, pets, skills...)" },
	{ "M", "Map" },
	{ "U", "Hide / show the UI" },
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
	{ "U", "Hide / show the UI" },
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
local card: ImageLabel
local list: Frame
local header: TextLabel
local moreButton: ImageButton
local moreLabel: TextLabel
local cardScale: UIScale
local currentSet = nil
local expanded = false
local tooSmall = false -- v153: no room between the backpack card and the weapon card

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
	-- v153: measure the real gap under the backpack card (it used to assume 160 px and overlapped it
	-- on smaller screens); if the gap is tiny the card simply hides until there's room
	local top = 160
	local cargo = player.PlayerGui:FindFirstChild("PH_Cargo")
	local pill = cargo and cargo:FindFirstChild("BackpackPill") :: GuiObject?
	if pill and pill.Visible and pill.AbsoluteSize.Y > 0 then
		top = pill.AbsolutePosition.Y + pill.AbsoluteSize.Y + 8
	end
	-- (both cards live in ScreenGuis under the top bar, so measure in that space)
	local height = if gui and gui.AbsoluteSize.Y > 0 then gui.AbsoluteSize.Y else vp.Y
	local room = height - 172 - top -- weapon card + ultimate meter below, backpack card above
	local scale = room / math.max(card.Size.Y.Offset, 1)
	cardScale.Scale = math.clamp(math.min(scale, require(Controllers.Device).HudScale()), 0.45, 1) -- (v163: HUD size)
	tooSmall = scale < 0.45
	if tooSmall and card.Visible then
		card.Visible = false
	end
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
		row.Size = UDim2.new(1, 0, 0, 19)
		row.Parent = list
		-- v141: cream key caps with an ink outline (like the quick-bar keys)
		local key = Instance.new("TextLabel")
		key.BackgroundColor3 = Color3.fromRGB(255, 244, 222)
		key.BorderSizePixel = 0
		key.FontFace = Theme.Display
		key.TextSize = 11
		key.TextColor3 = UIKit.INK
		key.Text = entry[1]
		key.Size = UDim2.fromOffset(64, 17)
		key.Position = UDim2.fromOffset(1, 1)
		key.TextTruncate = Enum.TextTruncate.AtEnd
		key.Parent = row
		UIKit.Corner(key, 6)
		UIKit.Stroke(key, UIKit.INK, 2, 0)
		UIKit.Label({ Text = entry[2], FontFace = Theme.Body, TextSize = 12, TextColor3 = Color3.fromRGB(255, 240, 215), TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(74, 0), Size = UDim2.new(1, -74, 1, 0), Parent = row })
	end
	local hasMore = set == ESSENTIAL or set == ON_FOOT
	moreButton.Visible = hasMore
	moreLabel.Text = if expanded then "FEWER KEYS  -" else "MORE KEYS  +"
	card.Size = UDim2.fromOffset(244, 42 + #set * 21 + (if hasMore then 58 else 28))
	fit()
end

local function setShown(shown: boolean, animate: boolean?)
	-- phones / tablets have no keys: the labelled touch buttons explain themselves instead
	gui.Enabled = not require(Controllers.Device).IsMobile()
	fit()
	shown = shown and not tooSmall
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

	-- v141: a clay cartoon card like the rest of the HUD
	local Cartoon = require(UI.Cartoon)
	card = Cartoon.Card(gui, Color3.fromRGB(97, 54, 35), {
		Name = "Card",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -16, 1, -162), -- clears the weapon card even when the HUD scales up
		Size = UDim2.fromOffset(244, 300),
		SliceScale = 0.3,
		ImageTransparency = 0.06,
	}) :: any

	Cartoon.Icon(card, "Keyboard", 26, { Position = UDim2.fromOffset(10, 7) })
	header = Cartoon.TitleText(card, "CONTROLS", 16, {
		TextColor3 = Color3.fromRGB(255, 205, 80),
		Position = UDim2.fromOffset(42, 9),
		Size = UDim2.new(1, -82, 0, 20),
		TextScaled = true,
	})
	local hcap = Instance.new("UITextSizeConstraint")
	hcap.MaxTextSize = 16
	hcap.Parent = header

	local close = Cartoon.Card(card, Cartoon.RED, {
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 7),
		Size = UDim2.fromOffset(30, 28),
		SliceScale = 0.2,
	}, true) :: any
	Cartoon.Icon(close, "Close", 20, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48) })
	Cartoon.Bouncy(close, 1.1)
	close.Activated:Connect(function()
		SettingsController.Set("ShowControls", false)
	end)

	list = Instance.new("Frame")
	list.BackgroundTransparency = 1
	list.Position = UDim2.fromOffset(12, 40)
	list.Size = UDim2.new(1, -22, 1, -60)
	list.Parent = card
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 2)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	UIKit.Label({ Text = "Press C to bring this back.", FontFace = Theme.Body, TextSize = 11, TextColor3 = Color3.fromRGB(210, 190, 170), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -7), Size = UDim2.new(1, -20, 0, 14), Parent = card })

	local b, l = Cartoon.GlossButton({
		Parent = card,
		Name = "More",
		Text = "MORE KEYS  +",
		Color = Cartoon.BLUE,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -24),
		Size = UDim2.new(1, -24, 0, 28),
		TextSize = 13,
	})
	moreButton, moreLabel = b :: any, l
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
		-- v153: after the welcome card / daily prize, not at the same time
		require(UI.Popups).WaitTurn(nil, 1, 40)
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
			-- (v153: the backpack card can move / resize: hide or bring the card back to match)
			local was = tooSmall
			fit()
			if was and not tooSmall and player:GetAttribute("PH_Loaded") and SettingsController.Get("ShowControls") ~= false then
				setShown(true, true)
			end
		end
	end)
	UserInputService.LastInputTypeChanged:Connect(render)
end

return ControlsUI
