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
	Material = Color3.fromRGB(150, 230, 255), -- crafting materials (v92)
	RareDrop = Color3.fromRGB(255, 80, 90), -- boss weapon drops
}

local function fx(name: string)
	pcall(function()
		require(script.Parent.Parent.Controllers.SfxController).Fx(name)
	end)
end

-- Big centre banner for mythic boss drops.
local function rareBanner(text: string)
	local frame = UIKit.Panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.32),
		Size = UDim2.fromOffset(560, 70),
		BackgroundTransparency = 0.1,
		Parent = gui,
	})
	local stroke = UIKit.Stroke(frame, KIND_COLORS.RareDrop, 3, 0)
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(Color3.fromRGB(120, 20, 30), Color3.fromRGB(30, 10, 14))
	grad.Rotation = 90
	grad.Parent = frame
	UIKit.Label({ Text = text, TextSize = 24, FontFace = Theme.Display, TextColor3 = Color3.fromRGB(255, 225, 200), TextXAlignment = Enum.TextXAlignment.Center, TextScaled = true, Size = UDim2.new(1, -24, 1, -16), Position = UDim2.fromOffset(12, 8), Parent = frame })
	local scale = Instance.new("UIScale")
	scale.Scale = 0.2
	scale.Parent = frame
	TweenService:Create(scale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.spawn(function()
		for _ = 1, 8 do
			TweenService:Create(stroke, TweenInfo.new(0.25), { Color = Color3.fromRGB(255, 220, 90) }):Play()
			task.wait(0.3)
			TweenService:Create(stroke, TweenInfo.new(0.25), { Color = KIND_COLORS.RareDrop }):Play()
			task.wait(0.3)
		end
		TweenService:Create(scale, TweenInfo.new(0.3), { Scale = 0 }):Play()
		task.wait(0.32)
		frame:Destroy()
	end)
end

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

-- v104: rewards show up in the pickup feed on the right (one row per item, with its picture).
local function feed(id: string, amount: number, subtitle: string?)
	require(script.Parent.PickupFeedUI).Add(id, amount, subtitle)
end

-- Readable subtitle from a reward reason ("FIELD LOG" -> "Field log").
local function nice(text: any): string?
	if type(text) ~= "string" or text == "" then
		return nil
	end
	local lower = string.lower(text)
	return string.upper(string.sub(lower, 1, 1)) .. string.sub(lower, 2)
end

function NotifyUI.Chip(kind: string, amount: number, delay: number?)
	task.delay(delay or 0, feed, kind, amount)
end

-- (old v1 chip that flew to the counter; kept for reference, no longer used)
function NotifyUI.FlyChip(kind: string, amount: number, delay: number?)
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
	-- v111 phones: y=190 landed on the FISH pill / hotbar of a short screen. Sit just under the
	-- crosshair instead, a bit smaller.
	if require(script.Parent.Parent.Controllers.Device).IsMobile() then
		local toastScale = Instance.new("UIScale")
		toastScale.Parent = toastStack
		local function place()
			local h = workspace.CurrentCamera.ViewportSize.Y - game:GetService("GuiService"):GetGuiInset().Y
			toastScale.Scale = math.clamp(h / 430, 0.65, 1)
			toastStack.Position = UDim2.new(0.5, 0, 0, math.floor(h * 0.47))
		end
		place()
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	end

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
		if type(data.Items) == "table" then
			-- v104 pickups (cargo, materials): { { id, amount }, ... }, one feed row each
			for i, item in data.Items do
				if type(item) == "table" and type(item[1]) == "string" and type(item[2]) == "number" then
					task.delay((i - 1) * 0.12, feed, item[1], item[2], nice(data.Sub))
				end
			end
			if data.Kind == "RareDrop" and type(data.Text) == "string" then
				rareBanner(data.Text)
				fx("RareDrop")
			end
			return
		end
		if data.Kind == "Reward" then
			local i = 0
			local any = false
			for _, kind in { "Credits", "Amber", "FossilShards" } do
				if type(data[kind]) == "number" and data[kind] > 0 then
					task.delay(i * 0.12, feed, kind, data[kind], nice(data.Text))
					i += 1
					any = true
				end
			end
			if not any and type(data.Text) == "string" and data.Text ~= "" then
				NotifyUI.Toast(data.Text, "Reward")
			end
		elseif data.Kind == "RareDrop" and type(data.Text) == "string" then
			rareBanner(data.Text)
			fx("RareDrop")
		elseif type(data.Text) == "string" then
			NotifyUI.Toast(data.Text, data.Kind)
			if data.Kind == "Material" then
				fx(if data.Rarity == "Epic" or data.Rarity == "Legendary" then "RareMaterial" else "Pickup")
			end
		end
	end)
end

return NotifyUI
