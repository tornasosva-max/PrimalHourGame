-- BossBarUI: while a night boss is alive, a slim bar under the compass shows its name, health and
-- how far away it is (it's also pinned on the map and compass).
--
-- Boss drops (v92, reworked v93): within LOOT_RANGE of the boss a small "BOSS DROPS" tab appears
-- on the side of the screen, out of the way of the crosshair. Click / tap it (or press L) to open
-- the list of rewards and their chances; it stays closed unless you open it. On phones the tab
-- sits on the left edge (the action buttons own the right side) and is sized for a thumb.

local ContextActionService = game:GetService("ContextActionService")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local State = require(Controllers.State)
local Device = require(Controllers.Device)
local UIKit = require(UI.UIKit)
local Theme = UIKit.Theme

local player = Players.LocalPlayer

local BossBarUI = {}

local GOLD = Color3.fromRGB(255, 200, 80)
local RED = Color3.fromRGB(220, 30, 30)

function BossBarUI.Init()
	local mobile = Device.IsMobile()
	local gui = Instance.new("ScreenGui")
	gui.Name = "PH_BossBar"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 30
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Health bar ------------------------------------------------------------------------------
	-- v141: a dark red cartoon card with a skull medallion, the boss name in big letters, how far it
	-- is, and a chunky red health bar
	local Cartoon = require(UI.Cartoon)
	local panel = Cartoon.Card(gui, Color3.fromRGB(110, 42, 38), {
		Name = "BossBar",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 54),
		Size = UDim2.fromOffset(360, 60),
		SliceScale = 0.3,
		Visible = false,
	})
	if mobile then
		-- phones: right under the compass, above the action buttons
		panel.Position = UDim2.new(0.5, 0, 0, 28)
	end
	-- both boss panels follow the HUD's own screen-size scale (see the Heartbeat below)
	local panelScale = Instance.new("UIScale")
	panelScale.Scale = if mobile then 0.72 else 1
	panelScale.Parent = panel
	local medal = Instance.new("ImageLabel")
	medal.Name = "Medallion"
	medal.BackgroundTransparency = 1
	medal.Image = require(ReplicatedStorage.Shared.Config.Icons).Pre.Medallion
	medal.ImageColor3 = Color3.fromRGB(235, 130, 115)
	medal.AnchorPoint = Vector2.new(0.5, 0.5)
	medal.Position = UDim2.new(0, 10, 0.5, 0)
	medal.Size = UDim2.fromOffset(64, 64)
	medal.ZIndex = 3
	medal.Parent = panel
	Cartoon.Icon(medal, "Skull", 44, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), ZIndex = 4 })
	local name = Cartoon.TitleText(panel, "", 17, {
		TextColor3 = Color3.fromRGB(255, 225, 120),
		Position = UDim2.fromOffset(48, 6),
		Size = UDim2.new(1, -124, 0, 20),
		TextScaled = true,
		ZIndex = 2,
	})
	local nameCap = Instance.new("UITextSizeConstraint")
	nameCap.MaxTextSize = 17
	nameCap.Parent = name
	local dist = Cartoon.Text(panel, "", 13, {
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.new(1, -80, 0, 8),
		Size = UDim2.fromOffset(68, 16),
		ZIndex = 2,
	})
	local _, setHp = Cartoon.Bar(panel, RED, {
		Position = UDim2.fromOffset(48, 30),
		Size = UDim2.new(1, -60, 0, 22),
		ZIndex = 2,
	})
	local hpText = Cartoon.Text(panel, "", 12, {
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(48, 30),
		Size = UDim2.new(1, -60, 0, 20),
		ZIndex = 4,
	})

	-- Drops tab -------------------------------------------------------------------------------------
	local Loot = require(ReplicatedStorage.Shared.Config.Loot)
	local Items = require(ReplicatedStorage.Shared.Modules.Items)
	local LOOT_RANGE = 300
	local WIDTH = if mobile then 190 else 215
	local HEADER_H = if mobile then 34 else 24

	local drops = Instance.new("Frame")
	drops.Name = "BossDrops"
	drops.BackgroundTransparency = 1
	drops.Size = UDim2.fromOffset(WIDTH, 0)
	drops.AutomaticSize = Enum.AutomaticSize.Y
	drops.Visible = false
	drops.Parent = gui
	-- top-left, just right of the app buttons column: away from the crosshair, the kill feed
	-- (right edge) and the phone joystick / action buttons (bottom corners)
	drops.AnchorPoint = Vector2.new(0, 0)
	drops.Position = UDim2.fromOffset(64, 58)
	if mobile then
		drops.Position = UDim2.fromOffset(8, 64)
	end
	local dropsScale = Instance.new("UIScale")
	dropsScale.Scale = if mobile then 0.85 else 1
	dropsScale.Parent = drops
	local dropsList = Instance.new("UIListLayout")
	dropsList.SortOrder = Enum.SortOrder.LayoutOrder
	dropsList.Padding = UDim.new(0, 3)
	dropsList.Parent = drops

	local header = Instance.new("TextButton")
	header.Name = "Header"
	header.AutoButtonColor = true
	header.Text = ""
	header.LayoutOrder = 0
	header.BackgroundColor3 = Color3.fromRGB(110, 42, 38)
	header.BackgroundTransparency = 0
	header.Size = UDim2.new(1, 0, 0, HEADER_H + 6)
	header.Parent = drops
	UIKit.Corner(header, 12)
	local headerStroke = UIKit.Stroke(header, UIKit.INK, 2.5, 0)
	Cartoon.Icon(header, "Chest", HEADER_H, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 4, 0.5, 0) })
	local headerText = Cartoon.Text(header, "", if mobile then 14 else 13, { TextColor3 = GOLD, Position = UDim2.fromOffset(HEADER_H + 8, 0), Size = UDim2.new(1, -HEADER_H - 42, 1, 0) })
	local arrow = Cartoon.Text(header, "+", if mobile then 20 else 17, { TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 0), Size = UDim2.new(0, 26, 1, 0) })

	local body = UIKit.Panel({ LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 0.05, Visible = false, Parent = drops })
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 5)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = body
	local bodyList = Instance.new("UIListLayout")
	bodyList.SortOrder = Enum.SortOrder.LayoutOrder
	bodyList.Padding = UDim.new(0, 1)
	bodyList.Parent = body

	local open = false
	local lootFor: string? = nil
	local function setOpen(v: boolean)
		open = v
		body.Visible = v
		arrow.Text = if v then "–" else "+"
	end
	local function buildLoot(bossId: string)
		lootFor = bossId
		for _, c in body:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		UIKit.Label({ Text = "Everyone who hits it gets a roll!", FontFace = Theme.Body, TextSize = 11, TextColor3 = Color3.fromRGB(255, 240, 215), TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 14), Parent = body })
		local rowH = if mobile then 17 else 15
		for i, row in Loot.BossTable(bossId) do
			local line = Instance.new("Frame")
			line.BackgroundTransparency = 1
			line.LayoutOrder = i
			line.Size = UDim2.new(1, 0, 0, rowH)
			line.Parent = body
			local color = Items.RarityColors[row.Rarity] or Theme.Text
			local label = (if row.Kind == "Weapon" then "★ " else "") .. row.Name .. (if row.Note then " " .. row.Note else "")
			UIKit.Label({ Text = label, FontFace = Theme.Display, TextSize = if mobile then 12 else 11, TextColor3 = color, TextStrokeColor3 = UIKit.INK, TextStrokeTransparency = 0.2, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, -40, 1, 0), Parent = line })
			local pct = row.Chance * 100
			UIKit.Label({ Text = if pct >= 100 then "100%" elseif pct >= 10 then string.format("%d%%", pct) else string.format("%g%%", pct), FontFace = Theme.Display, TextSize = if mobile then 12 else 11, TextColor3 = color, TextStrokeColor3 = UIKit.INK, TextStrokeTransparency = 0.2, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 38, 1, 0), Parent = line })
		end
	end
	header.Activated:Connect(function()
		setOpen(not open)
	end)
	ContextActionService:BindAction("PH_BossDrops", function(_, inputState)
		if inputState == Enum.UserInputState.Begin and drops.Visible then
			setOpen(not open)
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.L)

	local wasInRange = false
	local function pulse()
		-- one gold flash of the outline when you come in range (then back to ink)
		headerStroke.Color = GOLD
		headerStroke.Thickness = 4.5
		TweenService:Create(headerStroke, TweenInfo.new(1.2, Enum.EasingStyle.Quad), { Color = UIKit.INK, Thickness = 2.5 }):Play()
	end

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.2 then
			return
		end
		acc = 0
		local alive = ReplicatedStorage:GetAttribute("NightBossAlive") == true
		local hidden = State.TabletOpen or State.Cinematic
		panel.Visible = alive and not hidden
		if not alive then
			drops.Visible = false
			wasInRange = false
			return
		end
		name.Text = string.upper(ReplicatedStorage:GetAttribute("NightBossName") or "NIGHT BOSS")
		local pos = ReplicatedStorage:GetAttribute("NightBossPos")
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local d = math.huge
		if typeof(pos) == "Vector3" and root then
			d = (pos - root.Position).Magnitude
			dist.Text = string.format("%d m", math.floor(d))
		end
		-- health: the boss model only exists on our client when it's streamed in nearby
		local boss = CollectionService:GetTagged("NightBoss")[1]
		local bossId = boss and boss:GetAttribute("Boss") or ReplicatedStorage:GetAttribute("NightBossId")
		local inRange = d <= LOOT_RANGE and type(bossId) == "string" and Loot.BossMaterial[bossId] ~= nil
		if inRange and lootFor ~= bossId then
			buildLoot(bossId)
		end
		drops.Visible = inRange and not hidden
		if inRange and not wasInRange then
			pulse()
		end
		wasInRange = inRange
		-- follow the (UIScaled) HUD: the bar sits right under the compass, the drops tab right of
		-- the app-button column
		local hudRoot = player.PlayerGui:FindFirstChild("PH_HUD") and player.PlayerGui.PH_HUD:FindFirstChild("Root")
		local hudScale = hudRoot and hudRoot:FindFirstChildOfClass("UIScale")
		if hudScale then
			-- phones keep the old extra shrink (their HUD scale is already height-based)
			panelScale.Scale = hudScale.Scale * (if mobile then 0.9 else 1)
			dropsScale.Scale = hudScale.Scale * (if mobile then 1.05 else 1)
		end
		local compass = hudRoot and hudRoot:FindFirstChild("Compass") :: GuiObject?
		local top = 0
		local phaseGui = player.PlayerGui:FindFirstChild("PH_Phase")
		local dial = phaseGui and phaseGui.Enabled and phaseGui:FindFirstChild("PhaseDial") :: GuiObject?
		for _, o in { compass, dial } do
			if o and o.Visible and o.AbsoluteSize.Y > 0 then
				top = math.max(top, o.AbsolutePosition.Y + o.AbsoluteSize.Y + 6)
			end
		end
		if top > 0 then
			panel.Position = UDim2.new(0.5, 0, 0, top)
		end
		local launch = hudRoot and hudRoot:FindFirstChild("Launch") :: GuiObject?
		local x, y = drops.AbsolutePosition.X, drops.AbsolutePosition.Y
		if launch and launch.Visible and launch.AbsoluteSize.X > 0 then
			x, y = launch.AbsolutePosition.X + launch.AbsoluteSize.X + 8, launch.AbsolutePosition.Y
		end
		-- small screens: never cover the compass or the boss bar
		local w = drops.AbsoluteSize.X
		for _, o in { compass, panel } do
			if o and o.Visible and o.AbsoluteSize.X > 0 and x + w > o.AbsolutePosition.X and x < o.AbsolutePosition.X + o.AbsoluteSize.X then
				y = math.max(y, o.AbsolutePosition.Y + o.AbsoluteSize.Y + 6)
			end
		end
		drops.Position = UDim2.fromOffset(x, y)
		headerText.Text = if mobile then "BOSS DROPS" else "BOSS DROPS  [L]"
		if boss then
			local hp, max = boss:GetAttribute("Health") or 0, boss:GetAttribute("MaxHealth") or 1
			setHp(hp / max)
			-- v131: its health grows with every player fighting it; show how many hunters it's sized for
			local hunters = boss:GetAttribute("BossHunters") or 1
			hpText.Text = string.format("%d / %d   %s", math.ceil(hp), math.floor(max), if hunters > 1 then `{hunters} hunters` else "solo")
		else
			setHp(1)
			hpText.Text = "too far to scan"
		end
	end)
end

return BossBarUI
