-- SettingsApp: personal settings (audio channels, camera shake, screen effects).
-- Changes apply instantly and are saved to your profile.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local SettingsConfig = require(ReplicatedStorage.Shared.Config.Settings)

local UI = script.Parent.Parent
local Controllers = UI.Parent.Controllers
local SettingsController = require(Controllers.SettingsController)
local UIKit = require(UI.UIKit)
local Theme = UIKit.Theme

local SettingsApp = {}

local refreshers: { [string]: (any) -> () } = {}

local function percent(def, v: number): string
	if def.Key == "CameraShake" then
		return if v <= 0 then "OFF" else `{math.floor(v * 100 + 0.5)}%`
	end
	return if v <= 0 then "MUTED" else `{math.floor(v * 100 + 0.5)}%`
end

local function slider(parent: Instance, def, order: number)
	local row = Instance.new("Frame")
	row.BackgroundColor3 = Theme.PanelLight
	row.BackgroundTransparency = 0.3
	row.Size = UDim2.new(1, 0, 0, 52)
	row.LayoutOrder = order
	row.Parent = parent
	UIKit.Corner(row, 8)
	UIKit.Label({ Text = def.Label, TextSize = 14, Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -120, 0, 18), Parent = row })
	local valueLabel = UIKit.Label({ Text = "", TextSize = 14, TextColor3 = Theme.Accent, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 6), Size = UDim2.fromOffset(100, 18), Parent = row })

	local track = Instance.new("TextButton")
	track.Name = "Track"
	track.Text = ""
	track.AutoButtonColor = false
	track.BackgroundColor3 = Color3.fromRGB(20, 22, 18)
	track.Position = UDim2.new(0, 14, 0, 32)
	track.Size = UDim2.new(1, -28, 0, 10)
	track.Parent = row
	UIKit.Corner(track, 5)
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = Theme.Accent
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0.5, 1)
	fill.Parent = track
	UIKit.Corner(fill, 5)
	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.BackgroundColor3 = Theme.Text
	knob.Position = UDim2.fromScale(0.5, 0.5)
	knob.Size = UDim2.fromOffset(18, 18)
	knob.ZIndex = 2
	knob.Parent = track
	UIKit.Corner(knob, 9)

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
	local row = Instance.new("TextButton")
	row.Name = def.Key
	row.Text = ""
	row.AutoButtonColor = true
	row.BackgroundColor3 = Theme.PanelLight
	row.BackgroundTransparency = 0.3
	row.Size = UDim2.new(1, 0, 0, 40)
	row.LayoutOrder = order
	row.Parent = parent
	UIKit.Corner(row, 8)
	UIKit.Label({ Text = def.Label, TextSize = 14, Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -120, 1, 0), Parent = row })
	local pill = Instance.new("Frame")
	pill.AnchorPoint = Vector2.new(1, 0.5)
	pill.Position = UDim2.new(1, -14, 0.5, 0)
	pill.Size = UDim2.fromOffset(64, 24)
	pill.Parent = row
	UIKit.Corner(pill, 12)
	local pillText = UIKit.Label({ Text = "", TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = pill })
	local function show(v: boolean)
		pill.BackgroundColor3 = if v then Theme.Accent else Color3.fromRGB(70, 74, 64)
		pillText.Text = if v then "ON" else "OFF"
		pillText.TextColor3 = if v then Color3.new(0, 0, 0) else Theme.Text
	end
	refreshers[def.Key] = show
	row.Activated:Connect(function()
		local v = not SettingsController.Get(def.Key)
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
	scroll.ScrollBarThickness = 4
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
			UIKit.Label({ Text = def.Section, TextSize = 13, TextColor3 = Theme.Accent, Size = UDim2.new(1, 0, 0, 22), LayoutOrder = order, Parent = scroll })
		end
		order += 1
		if def.Kind == "Slider" then
			slider(scroll, def, order)
		else
			toggle(scroll, def, order)
		end
	end
	order += 1
	local reset = Instance.new("TextButton")
	reset.Text = "RESET TO DEFAULTS"
	reset.FontFace = Theme.Mono
	reset.TextSize = 13
	reset.TextColor3 = Theme.Text
	reset.BackgroundColor3 = Color3.fromRGB(90, 40, 34)
	reset.Size = UDim2.fromOffset(200, 32)
	reset.LayoutOrder = order
	reset.Parent = scroll
	UIKit.Corner(reset, 6)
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
