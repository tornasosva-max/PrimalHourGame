-- NotifyUI: toasts (center-top) and reward chips that float toward the currency
-- counter (top right). Listens to the Notify remote; other client code can call
-- NotifyUI.Toast / NotifyUI.Chip directly.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Modules.Net)
local GameConfig = require(Shared.Config.Game)
local UIKit = require(script.Parent.UIKit)
local Theme = UIKit.Theme

local NotifyUI = {}

local gui: ScreenGui
local toastStack: Frame
local chipLayer: Frame

local KIND_COLORS = {
	Info = Theme.Text,
	Warning = Color3.fromRGB(255, 200, 60),
	Danger = Theme.Danger,
	Drop = Theme.Accent,
	Reward = Theme.Accent,
}

function NotifyUI.Toast(text: string, kind: string?)
	local color = KIND_COLORS[kind or "Info"] or Theme.Text
	local frame = UIKit.Panel({
		Size = UDim2.fromOffset(0, 34),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 0.15,
		Parent = toastStack,
	})
	UIKit.Stroke(frame, color, 1.2, 0.3)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 14)
	pad.PaddingRight = UDim.new(0, 14)
	pad.Parent = frame
	local label = UIKit.Label({
		Text = text,
		TextColor3 = color,
		TextSize = 15,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		Parent = frame,
	})
	label.TextTransparency = 1
	TweenService:Create(label, TweenInfo.new(0.25), { TextTransparency = 0 }):Play()
	task.delay(4, function()
		TweenService:Create(label, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
		TweenService:Create(frame, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		task.wait(0.45)
		frame:Destroy()
	end)
end

-- A "+150 CR" chip that pops near the screen center and flies to the top-right counter.
function NotifyUI.Chip(kind: string, amount: number, delay: number?)
	local def = GameConfig.Currencies[kind]
	if not def then
		return
	end
	local chip = UIKit.Panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, math.random(-40, 40), 0.58, math.random(-10, 10)),
		Size = UDim2.fromOffset(120, 30),
		BackgroundTransparency = 0.1,
		Parent = chipLayer,
	})
	UIKit.Stroke(chip, def.Color, 1.5, 0.1)
	UIKit.Label({
		Text = `+{amount} {def.Short}`,
		TextColor3 = def.Color,
		TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = chip,
	})
	local scale = Instance.new("UIScale")
	scale.Scale = 0.3
	scale.Parent = chip
	task.delay(delay or 0, function()
		TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		task.wait(0.9)
		local fly = TweenService:Create(chip, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.new(1, -110, 0, 30) })
		TweenService:Create(scale, TweenInfo.new(0.6), { Scale = 0.4 }):Play()
		fly:Play()
		fly.Completed:Wait()
		chip:Destroy()
	end)
end

function NotifyUI.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_Notify"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 30
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	toastStack = Instance.new("Frame")
	toastStack.BackgroundTransparency = 1
	toastStack.AnchorPoint = Vector2.new(0.5, 0)
	toastStack.Position = UDim2.new(0.5, 0, 0, 190)
	toastStack.Size = UDim2.new(0, 600, 0, 200)
	toastStack.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.Parent = toastStack

	chipLayer = Instance.new("Frame")
	chipLayer.BackgroundTransparency = 1
	chipLayer.Size = UDim2.fromScale(1, 1)
	chipLayer.Parent = gui

	Net.Get("JournalUpdate").OnClientEvent:Connect(function(species, _, discoveredNow)
		if discoveredNow then
			local def = require(Shared.Config.Dinos).List[species]
			NotifyUI.Toast(`NEW JOURNAL ENTRY: {def and def.DisplayName or species}`, "Reward")
		end
	end)

	Net.Get("Notify").OnClientEvent:Connect(function(data)
		if type(data) ~= "table" then
			return
		end
		if data.Kind == "Reward" then
			local i = 0
			for _, kind in { "Credits", "Amber", "FossilShards" } do
				if type(data[kind]) == "number" and data[kind] > 0 then
					NotifyUI.Chip(kind, data[kind], i * 0.15)
					i += 1
				end
			end
			if type(data.Text) == "string" and data.Text ~= "" then
				NotifyUI.Toast(data.Text, "Reward")
			end
		elseif type(data.Text) == "string" then
			NotifyUI.Toast(data.Text, data.Kind)
		end
	end)
end

return NotifyUI
