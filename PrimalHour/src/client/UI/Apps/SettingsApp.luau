-- SettingsApp: personal settings (audio channels, camera shake, screen effects).
-- Changes apply instantly and are saved to your profile.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local SettingsConfig = require(ReplicatedStorage.Shared.Config.Settings)

local UI = script.Parent.Parent
local Controllers = UI.Parent.Controllers
local SettingsController = require(Controllers.SettingsController)
local UIKit = require(UI.UIKit)
local Cartoon = require(UI.Cartoon)
local Theme = UIKit.Theme
local CLAY = Color3.fromRGB(107, 59, 38)
local GOLD_TEXT = Color3.fromRGB(255, 214, 110)

local SettingsApp = {}

local refreshers: { [string]: (any) -> () } = {}

local function percent(def, v: number): string
	if def.Key == "CameraShake" then
		return if v <= 0 then "OFF" else `{math.floor(v * 100 + 0.5)}%`
	end
	return if v <= 0 then "MUTED" else `{math.floor(v * 100 + 0.5)}%`
end

local function slider(parent: Instance, def, order: number)
	-- v141: a glossy clay card, a chunky ink-outlined track with a gold fill and a big white knob
	local row = Cartoon.Card(parent, CLAY, {
		Name = def.Key,
		Size = UDim2.new(1, -8, 0, 58),
		LayoutOrder = order,
		SliceScale = 0.26,
	})
	Cartoon.Text(row, def.Label, 15, { Position = UDim2.fromOffset(16, 6), Size = UDim2.new(1, -130, 0, 22) })
	local valueLabel = Cartoon.Text(row, "", 15, { TextColor3 = GOLD_TEXT, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 6), Size = UDim2.fromOffset(100, 22) })

	local track = Instance.new("TextButton")
	track.Name = "Track"
	track.Text = ""
	track.AutoButtonColor = false
	track.BackgroundColor3 = Color3.fromRGB(40, 30, 27)
	track.Position = UDim2.new(0, 18, 0, 35)
	track.Size = UDim2.new(1, -36, 0, 13)
	track.Parent = row
	UIKit.Corner(track, 7)
	UIKit.Stroke(track, UIKit.INK, 2, 0)
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = Color3.fromRGB(255, 190, 50)
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0.5, 1)
	fill.Parent = track
	UIKit.Corner(fill, 7)
	local fillGrad = Instance.new("UIGradient")
	fillGrad.Rotation = 90
	fillGrad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(205, 170, 150))
	fillGrad.Parent = fill
	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.BackgroundColor3 = Color3.fromRGB(255, 248, 235)
	knob.Position = UDim2.fromScale(0.5, 0.5)
	knob.Size = UDim2.fromOffset(24, 24)
	knob.ZIndex = 2
	knob.Parent = track
	UIKit.Corner(knob, 12)
	UIKit.Stroke(knob, UIKit.INK, 2.5, 0)

	local function show(v: number)
		local k = (v - def.Min) / (def.Max - def.Min)
		fill.Size = UDim2.fromScale(k, 1)
		knob.Position = UDim2.fromScale(k, 0.5)
		valueLabel.Text = percent(def, v)
	end
	refreshers[def.Key] = show

	local dragging = false
	local function setFromX(x: number)
		local k = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		local v = def.Min + k * (def.Max - def.Min)
		v = math.floor(v * 20 + 0.5) / 20 -- 5% steps
		show(v)
		SettingsController.Set(def.Key, v)
	end
	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			setFromX(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			setFromX(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	show(SettingsController.Get(def.Key))
end

local function toggle(parent: Instance, def, order: number)
	-- v141: the whole glossy card is the switch; a green ON / grey OFF pill on the right
	local row = Cartoon.Card(parent, CLAY, {
		Name = def.Key,
		Size = UDim2.new(1, -8, 0, 46),
		LayoutOrder = order,
		SliceScale = 0.26,
	}, true) :: any
	Cartoon.Bouncy(row, 1.02, 0.97)
	Cartoon.Text(row, def.Label, 15, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, 0), Size = UDim2.new(1, -130, 0, 22) })
	local pill = Instance.new("Frame")
	pill.AnchorPoint = Vector2.new(1, 0.5)
	pill.Position = UDim2.new(1, -16, 0.5, 0)
	pill.Size = UDim2.fromOffset(72, 28)
	pill.Parent = row
	UIKit.Corner(pill, 14)
	UIKit.Stroke(pill, UIKit.INK, 2.5, 0)
	local pillText = Cartoon.Text(pill, "", 15, { TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1) })
	local function show(v: boolean)
		pill.BackgroundColor3 = if v then Cartoon.GREEN else Color3.fromRGB(130, 116, 108)
		pillText.Text = if v then "ON" else "OFF"
	end
	refreshers[def.Key] = show
	row.Activated:Connect(function()
		local v = not SettingsController.Get(def.Key)
		show(v)
		SettingsController.Set(def.Key, v)
	end)
	show(SettingsController.Get(def.Key))
end

-- v154: a card that steps through its options on each tap (Language: Auto / English / Español)
local function choice(parent: Instance, def, order: number)
	local row = Cartoon.Card(parent, CLAY, {
		Name = def.Key,
		Size = UDim2.new(1, -8, 0, 46),
		LayoutOrder = order,
		SliceScale = 0.26,
	}, true) :: any
	Cartoon.Bouncy(row, 1.02, 0.97)
	Cartoon.Text(row, def.Label, 15, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, 0), Size = UDim2.new(1, -170, 0, 22) })
	local pill = Instance.new("Frame")
	pill.AnchorPoint = Vector2.new(1, 0.5)
	pill.Position = UDim2.new(1, -16, 0.5, 0)
	pill.Size = UDim2.fromOffset(140, 28)
	pill.BackgroundColor3 = Color3.fromRGB(70, 150, 220)
	pill.Parent = row
	UIKit.Corner(pill, 14)
	UIKit.Stroke(pill, UIKit.INK, 2.5, 0)
	local pillText = Cartoon.Text(pill, "", 15, { TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -18, 1, -4) })
	pillText:SetAttribute("NoTranslate", true) -- (the language names stay as they are)
	local function show(v: string)
		pillText.Text = if v == "Español" then "ESPAÑOL" else string.upper(v)
	end
	refreshers[def.Key] = show
	row.Activated:Connect(function()
		local i = table.find(def.Options, SettingsController.Get(def.Key)) or 1
		local v = def.Options[i % #def.Options + 1]
		show(v)
		SettingsController.Set(def.Key, v)
	end)
	show(SettingsController.Get(def.Key))
end

function SettingsApp.Build(container: Frame)
	local scroll = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Position = UDim2.fromOffset(16, 12)
	scroll.Size = UDim2.new(1, -32, 1, -24)
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = Color3.fromRGB(255, 205, 80)
	scroll.Parent = container
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll

	local order = 0
	local lastSection = nil
	for _, def in SettingsConfig.List do
		if def.Section ~= lastSection then
			lastSection = def.Section
			order += 1
			Cartoon.TitleText(scroll, string.upper(def.Section), 18, { TextColor3 = GOLD_TEXT, Size = UDim2.new(1, 0, 0, 26), LayoutOrder = order })
		end
		order += 1
		if def.Kind == "Slider" then
			slider(scroll, def, order)
		elseif def.Kind == "Choice" then
			choice(scroll, def, order)
		else
			toggle(scroll, def, order)
		end
	end
	order += 1
	local reset = Cartoon.GlossButton({
		Parent = scroll,
		Name = "Reset",
		Text = "RESET TO DEFAULTS",
		Color = Cartoon.RED,
		Size = UDim2.fromOffset(230, 40),
		TextSize = 15,
		LayoutOrder = order,
	})
	reset.Activated:Connect(function()
		for _, def in SettingsConfig.List do
			SettingsController.Set(def.Key, def.Default)
		end
	end)

	-- keep the controls in sync when values load or change elsewhere (e.g. shoulder-swap key)
	SettingsController.Changed:Connect(function(key, value)
		local fn = refreshers[key]
		if fn then
			fn(value)
		end
	end)
end

return {
	Id = "Settings",
	Title = "Settings",
	Order = 20,
	Build = SettingsApp.Build,
}
