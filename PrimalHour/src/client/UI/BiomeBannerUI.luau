-- BiomeBannerUI (v103): walking into a biome pops up a big cartoon title card at the top of the
-- screen: the biome's emoji, its name and a one-line description (Config.Biomes Emoji /
-- Description), on a stone slab painted in the biome's map colour.
-- Waits until you've really crossed the border (no flicker when you walk along the edge) and
-- doesn't repeat the same biome within a short time.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Biomes = require(Shared.Config.Biomes).List
local Icons = require(Shared.Config.Icons)

local State = require(script.Parent.Parent.Controllers.State)
local UIKit = require(script.Parent.UIKit)
local Cartoon = require(script.Parent.Cartoon)
local Theme = UIKit.Theme

local BiomeBannerUI = {}

local SETTLE = 0.8 -- seconds you must stay in the new biome before the banner shows
local REPEAT = 25 -- don't show the same biome again within this many seconds
local HOLD = 3.6

local gui: ScreenGui
local current: Frame? = nil

local function show(id: string)
	local def = Biomes[id]
	if not def then
		return
	end
	if current then
		current:Destroy()
		current = nil
	end
	local color = def.MapColor or Theme.Accent
	local fit = math.clamp(workspace.CurrentCamera.ViewportSize.X / 1100, 0.6, 1)

	local card = Instance.new("Frame")
	card.Name = "BiomeBanner"
	card.BackgroundTransparency = 1
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Position = UDim2.new(0.5, 0, 0, 96)
	card.Size = UDim2.fromOffset(560, 120)
	card.Parent = gui
	current = card

	local slab = Instance.new("ImageLabel")
	slab.Name = "Slab"
	slab.BackgroundTransparency = 1
	slab.Image = Icons.Pre.BtnStone
	slab.ScaleType = Enum.ScaleType.Slice
	slab.SliceCenter = Rect.new(40, 30, 216, 66)
	slab.SliceScale = 0.7
	slab.Size = UDim2.fromScale(1, 1)
	slab.ImageColor3 = Cartoon.Lighten(color, 0.15)
	slab.Parent = card
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(175, 175, 175))
	grad.Parent = slab

	-- emoji on a round medallion
	local medal = Instance.new("ImageLabel")
	medal.Name = "Medallion"
	medal.BackgroundTransparency = 1
	medal.Image = Icons.Pre.Medallion
	medal.ImageColor3 = Cartoon.Lighten(color, 0.5)
	medal.AnchorPoint = Vector2.new(0, 0.5)
	medal.Position = UDim2.new(0, -18, 0.5, 0)
	medal.Size = UDim2.fromOffset(132, 132)
	medal.ZIndex = 2
	medal.Parent = card
	local emoji = Instance.new("TextLabel")
	emoji.Name = "Emoji"
	emoji.BackgroundTransparency = 1
	emoji.AnchorPoint = Vector2.new(0.5, 0.5)
	emoji.Position = UDim2.fromScale(0.5, 0.5)
	emoji.Size = UDim2.fromScale(0.7, 0.7)
	emoji.Text = def.Emoji or "🦖"
	emoji.TextScaled = true
	emoji.FontFace = Font.fromEnum(Enum.Font.BuilderSans)
	emoji.ZIndex = 3
	emoji.Parent = medal

	local function text(name: string, t: string, size: number, y: number, h: number, font: Font, props: { [string]: any }?)
		local l = Instance.new("TextLabel")
		l.Name = name
		l.BackgroundTransparency = 1
		l.Text = t
		l.FontFace = font
		l.TextSize = size
		l.TextColor3 = Color3.new(1, 1, 1)
		l.TextStrokeColor3 = Cartoon.INK
		l.TextStrokeTransparency = 0
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextYAlignment = Enum.TextYAlignment.Center
		l.TextWrapped = true
		l.Position = UDim2.new(0, 126, 0, y)
		l.Size = UDim2.new(1, -144, 0, h)
		l.ZIndex = 3
		for k, v in props or {} do
			(l :: any)[k] = v
		end
		l.Parent = card
		return l
	end
	text("Entering", "NOW ENTERING", 14, 12, 16, Theme.Display, { TextColor3 = Cartoon.Lighten(color, 0.75) })
	local title = text("Title", string.upper(def.DisplayName), 40, 28, 44, Theme.Display, { TextWrapped = false, TextScaled = true })
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 40
	cap.Parent = title
	text("Description", def.Description or "", 17, 74, 38, Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold), { TextYAlignment = Enum.TextYAlignment.Top })

	-- pop in, wobble the emoji, hold, then slide away
	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = card
	TweenService:Create(scale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = fit }):Play()
	medal.Rotation = -25
	TweenService:Create(medal, TweenInfo.new(0.9, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Rotation = 0 }):Play()
	task.delay(HOLD, function()
		if current ~= card then
			return
		end
		TweenService:Create(card, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Position = UDim2.new(0.5, 0, 0, -160) }):Play()
		task.wait(0.45)
		if current == card then
			current = nil
		end
		card:Destroy()
	end)
end

function BiomeBannerUI.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_BiomeBanner"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = 24
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local pending: string? = nil
	local pendingAt = 0
	local shownBiome: string? = nil
	local lastShown: { [string]: number } = {}
	State.Changed:Connect(function(key, value)
		if key == "Biome" and value ~= pending then
			pending = value
			pendingAt = os.clock()
		end
	end)
	task.spawn(function()
		-- nothing behind the loading / title screen; then greet the biome you're standing in
		local player = Players.LocalPlayer
		while not player:GetAttribute("PH_Loaded") do
			task.wait(0.5)
		end
		task.wait(1.5)
		pending = State.Biome
		pendingAt = os.clock() - SETTLE
		while true do
			task.wait(0.25)
			if pending and pending ~= shownBiome and os.clock() - pendingAt >= SETTLE then
				local now = os.clock()
				shownBiome = pending
				if not lastShown[pending] or now - lastShown[pending] > REPEAT then
					lastShown[pending] = now
					show(pending)
				end
			end
		end
	end)
end

BiomeBannerUI.Show = show -- (debug / testing)

return BiomeBannerUI
