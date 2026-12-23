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
local Lanes = require(script.Parent.Lanes)
local Theme = UIKit.Theme

local BiomeBannerUI = {}

local SETTLE = 0.8 -- seconds you must stay in the new biome before the banner shows
local REPEAT = 25 -- don't show the same biome again within this many seconds
local HOLD = 3.6 -- (2.6 on phones)

local gui: ScreenGui
local current: Frame? = nil

local function show(id: string)
	local def = Biomes[id]
	if not def or State.HideUI or Players.LocalPlayer:GetAttribute("DinoFree") then
		return
	end
	if current then
		current:Destroy()
		current = nil
	end
	local color = def.MapColor or Theme.Accent
	local fit = math.clamp(workspace.CurrentCamera.ViewportSize.X / 1100, 0.6, 1)
	-- v147 phones: a slim name strip low on the screen, above the quick bar (it used to cover half
	-- the view up top): no description line, and a lot smaller
	local mobile = require(script.Parent.Parent.Controllers.Device).IsMobile()

	local card = Instance.new("Frame")
	card.Name = "BiomeBanner"
	card.BackgroundTransparency = 1
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Size = UDim2.fromOffset(560, 120)
	-- v167: just under the dial / compass / boss bar, never on top of them (the ribbon sticks out 18 px)
	local function lane(): number
		return Lanes.Top(gui, 280 * fit) + 10 + math.floor(18 * fit)
	end
	card.Position = UDim2.new(0.5, 0, 0, lane())
	if mobile then
		fit = math.clamp(workspace.CurrentCamera.ViewportSize.Y / 900, 0.36, 0.55)
		card.AnchorPoint = Vector2.new(0.5, 1)
		card.Position = UDim2.new(0.5, 0, 1, -70)
		card.Size = UDim2.fromOffset(560, 80)
	end
	card.Parent = gui
	current = card

	-- v141: a glossy cartoon card in the biome's colour, sun rays behind the emoji medallion, a
	-- NOW ENTERING ribbon on top and the name in the big title font
	local slab = Cartoon.Card(card, Cartoon.Lighten(color, 0.06), {
		Name = "Slab",
		Size = UDim2.fromScale(1, 1),
		SliceScale = 0.55,
		ZIndex = 1,
	})
	Cartoon.Burst(card, Cartoon.Lighten(color, 0.6), 200, { Position = UDim2.new(0, 48, 0.5, 0), ImageTransparency = 0.45, ZIndex = 2 })

	-- emoji on a round medallion
	local medal = Instance.new("ImageLabel")
	medal.Name = "Medallion"
	medal.BackgroundTransparency = 1
	medal.Image = Icons.Pre.Medallion
	medal.ImageColor3 = Cartoon.Lighten(color, 0.5)
	medal.AnchorPoint = Vector2.new(0, 0.5)
	medal.Position = UDim2.new(0, -18, 0.5, 0)
	medal.Size = UDim2.fromOffset(132, 132)
	medal.ZIndex = 3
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
	emoji.ZIndex = 4
	emoji.Parent = medal

	Cartoon.Ribbon(card, "NOW ENTERING", Cartoon.Darken(color, 0.3), {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 334, 0, 0),
		Size = UDim2.fromOffset(232, 36),
		ZIndex = 6,
	})
	local title = Cartoon.TitleText(card, string.upper(def.DisplayName), 40, {
		Name = "Title",
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(126, if mobile then 20 else 22),
		Size = UDim2.new(1, -144, 0, if mobile then 50 else 46),
		TextScaled = true,
		ZIndex = 4,
	})
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = if mobile then 46 else 40
	cap.Parent = title
	if mobile then
		medal.Size = UDim2.fromOffset(104, 104)
	end
	local desc = Cartoon.BodyText(card, def.Description or "", 17, {
		Name = "Description",
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeColor3 = Cartoon.INK,
		TextStrokeTransparency = 0.35,
		Position = UDim2.fromOffset(126, 70),
		Size = UDim2.new(1, -144, 0, 42),
		ZIndex = 4,
	})
	desc.Visible = not mobile
	Cartoon.Shine(slab, 2.6, 26) -- (gone with the banner)

	-- pop in, wobble the emoji, hold, then slide away
	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = card
	TweenService:Create(scale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = fit }):Play()
	medal.Rotation = -25
	TweenService:Create(medal, TweenInfo.new(0.9, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Rotation = 0 }):Play()
	task.spawn(function()
		local since = os.clock()
		local hold = if mobile then HOLD - 1 else HOLD
		while current == card and os.clock() - since < hold and not Lanes.Blocked("BiomeBanner") do
			task.wait(0.15)
			if not mobile and math.abs(lane() - card.Position.Y.Offset) > 2 and os.clock() - since > 0.5 then
				card.Position = UDim2.new(0.5, 0, 0, lane()) -- (the boss bar turned up)
			end
		end
		if current ~= card then
			return
		end
		if mobile then
			TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 }):Play()
		else
			TweenService:Create(card, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Position = UDim2.new(0.5, 0, 0, -160) }):Play()
		end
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
			-- (v167: waits its turn while a menu, a level-up card or the day/night banner is up)
			if pending and pending ~= shownBiome and os.clock() - pendingAt >= SETTLE and not Lanes.Blocked("BiomeBanner") then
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
