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
local SURVIVAL = require(Shared.Modules.Place).IsSurvival

local gui: ScreenGui
local toastStack: Frame
local MOBILE = require(script.Parent.Parent.Controllers.Device).IsMobile()
local chipLayer: Frame

local function fx(name: string)
	pcall(function()
		require(script.Parent.Parent.Controllers.SfxController).Fx(name)
	end)
end

-- v141 cartoon toasts: a glossy pill tinted by kind, a little picture on the left, bold white text
-- with the ink outline. One pop-in tween and one fade-out tween each (nothing per frame).
local KIND_LOOK = {
	Info = { Color3.fromRGB(39, 49, 135), "Info" },
	Warning = { Color3.fromRGB(235, 140, 40), "Warning" },
	Danger = { Color3.fromRGB(215, 60, 55), "Warning" },
	Drop = { Color3.fromRGB(230, 165, 30), "Gift" },
	Reward = { Color3.fromRGB(230, 165, 30), "Gift" },
	Material = { Color3.fromRGB(55, 140, 220), "Sparkle" },
	RareDrop = { Color3.fromRGB(225, 60, 120), "Sparkle" },
}

local function fadeOut(root: GuiObject, t: number)
	for _, d in root:GetDescendants() do
		if d:IsA("TextLabel") then
			TweenService:Create(d, TweenInfo.new(t), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		elseif d:IsA("ImageLabel") then
			TweenService:Create(d, TweenInfo.new(t), { ImageTransparency = 1 }):Play()
		end
	end
	if root:IsA("ImageLabel") then
		TweenService:Create(root, TweenInfo.new(t), { ImageTransparency = 1 }):Play()
	end
end

-- Big centre banner for mythic boss drops: a pink card on gold sun rays with a RARE! sticker.
local function rareBanner(text: string)
	local Cartoon = require(script.Parent.Cartoon)
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.32)
	holder.Size = UDim2.fromOffset(560, 78)
	holder.Parent = gui
	Cartoon.Burst(holder, Color3.fromRGB(255, 210, 90), 420, { ImageTransparency = 0.4 })
	local card = Cartoon.Card(holder, Color3.fromRGB(225, 60, 120), { Size = UDim2.fromScale(1, 1), SliceScale = 0.4, ZIndex = 2 })
	local title = Cartoon.TitleText(card, text, 26, {
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Color3.fromRGB(255, 235, 150),
		Position = UDim2.fromOffset(54, 10),
		Size = UDim2.new(1, -72, 1, -22),
		TextScaled = true,
		ZIndex = 3,
	})
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 26
	cap.Parent = title
	Cartoon.Sticker(holder, "RARE!", Cartoon.GOLD, 74, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(14, 12), ZIndex = 6 })
	Cartoon.Shine(card, 1.6, 16)
	local scale = Instance.new("UIScale")
	scale.Scale = 0.2
	scale.Parent = holder
	local size = 1
	if require(script.Parent.Parent.Controllers.Device).IsMobile() then
		-- v147 phones: smaller and up top, clear of the crosshair
		size = 0.55
		holder.Position = UDim2.fromScale(0.5, 0.22)
	end
	TweenService:Create(scale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = size }):Play()
	task.delay(4.6, function()
		TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 }):Play()
		task.wait(0.32)
		holder:Destroy()
	end)
end

-- v167: little messages wait until the level-up card is gone (the newest three)
local held: { { string } } = {}
local function levelCard(): boolean
	local fxGui = Players.LocalPlayer.PlayerGui:FindFirstChild("PH_LevelFx")
	return fxGui ~= nil and fxGui:FindFirstChild("LevelCard") ~= nil
end

function NotifyUI.Toast(text: string, kind: string?)
	if Players.LocalPlayer:GetAttribute("DinoFree") then
		return -- (v168: nothing to read while you're the free T-Rex)
	end
	if levelCard() then
		table.insert(held, { text, kind or "Info" })
		if #held > 3 then
			table.remove(held, 1)
		elseif #held == 1 then
			task.spawn(function()
				repeat
					task.wait(0.2)
				until not levelCard()
				local list = held
				held = {}
				for _, t in list do
					NotifyUI.Toast(t[1], t[2])
				end
			end)
		end
		return
	end
	local Cartoon = require(script.Parent.Cartoon)
	local look = KIND_LOOK[kind or "Info"] or KIND_LOOK.Info
	-- v163: every message pops with a sound (unless whatever caused it just made one)
	local t0 = os.clock()
	task.delay(0.08, function()
		pcall(function()
			local Sfx = require(script.Parent.Parent.Controllers.SfxController)
			if Sfx.LastPlay < t0 - 0.1 then
				Sfx.Fx(if kind == "Warning" or kind == "Danger" then "Warning" else "Toast")
			end
		end)
	end)
	if MOBILE then
		-- v150 phones: first sentence only ("BACKPACK FULL! (Field Satchel)" - the how-to part made
		-- a strip across the whole screen)
		local cut = string.find(text, "%. ")
		if cut and cut >= 8 then
			text = string.sub(text, 1, cut - 1)
		end
	end
	if SURVIVAL then
		-- v177: a run has one quiet line on dark glass
		local Plain = require(script.Parent.Plain)
		local g = Plain.Glass(toastStack, 6, { Name = "Toast", Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 0.3 })
		local edge = Instance.new("UIPadding")
		edge.PaddingLeft, edge.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
		edge.Parent = g
		local bad = kind == "Warning" or kind == "Danger"
		local t = Plain.Text(g, text, 17, { Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, TextColor3 = if bad then Color3.fromRGB(255, 176, 120) else Plain.WHITE })
		task.delay(if bad then 1.8 else 3, function()
			TweenService:Create(g, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
			TweenService:Create(t, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
			local line = t:FindFirstChildOfClass("UIStroke")
			if line then
				TweenService:Create(line, TweenInfo.new(0.35), { Transparency = 1 }):Play()
			end
			task.wait(0.4)
			g:Destroy()
		end)
		return
	end
	local frame = Cartoon.Card(toastStack, look[1], {
		Name = "Toast",
		Size = UDim2.fromOffset(0, 40),
		AutomaticSize = Enum.AutomaticSize.X,
		SliceScale = 0.28,
	})
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 16)
	pad.Parent = frame
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = frame
	Cartoon.Icon(frame, look[2], 28, { LayoutOrder = 1 })
	Cartoon.Text(frame, text, 16, {
		LayoutOrder = 2,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 24),
	})
	local scale = Instance.new("UIScale")
	scale.Scale = 0.6
	scale.Parent = frame
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(if MOBILE then 3 else 4, function()
		fadeOut(frame, 0.4)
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
	-- v147 phones: small, at the top, newest one only. v167: every screen - under whatever is up there
	-- (dial, compass, boss bar, goal strip, a big card), and never a tower of them: 3 on a computer.
	local toastScale = Instance.new("UIScale")
	toastScale.Parent = toastStack
	local Lanes = require(script.Parent.Lanes)
	local function place()
		toastStack.Visible = not levelCard()
		local h = gui.AbsoluteSize.Y
		toastScale.Scale = if MOBILE then math.clamp(h / 600, 0.5, 0.75) else math.max(require(script.Parent.Parent.Controllers.Device).HudScale(), 0.8)
		local y = Lanes.Top(gui, 220 * toastScale.Scale, true) + if MOBILE then 6 else 12
		toastStack.Position = UDim2.new(0.5, 0, 0, math.min(y, math.floor(h * 0.72)))
	end
	toastStack.ChildAdded:Connect(function()
		place()
		local toasts = {}
		for _, c in toastStack:GetChildren() do
			if c:IsA("GuiObject") then
				table.insert(toasts, c)
			end
		end
		local most = if MOBILE then 1 else 3
		for i = 1, #toasts - most do -- (oldest first: children keep their add order)
			toasts[i]:Destroy()
		end
	end)
	task.spawn(function()
		while gui.Parent do
			if toastStack:FindFirstChild("Toast") then
				place()
			end
			task.wait(0.2)
		end
	end)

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
