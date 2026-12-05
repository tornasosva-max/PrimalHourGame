-- BossBarUI: while a night boss is alive, a bar under the compass shows its name, health and
-- how far away it is (it's also pinned on the map and compass).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local State = require(Controllers.State)
local UIKit = require(UI.UIKit)
local Theme = UIKit.Theme

local player = Players.LocalPlayer

local BossBarUI = {}

function BossBarUI.Init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "PH_BossBar"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 30
	gui.Parent = player:WaitForChild("PlayerGui")

	local panel = UIKit.Panel({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 148), Size = UDim2.fromOffset(380, 44), Visible = false, Parent = gui })
	if require(script.Parent.Parent.Controllers.Device).IsMobile() then
		-- phones: right under the compass, above the action buttons
		panel.Position = UDim2.new(0.5, 0, 0, 30)
		local sc = Instance.new("UIScale")
		sc.Scale = 0.8
		sc.Parent = panel
	end
	UIKit.Stroke(panel, Color3.fromRGB(220, 30, 30), 1.5, 0)
	local name = UIKit.Label({ TextSize = 13, FontFace = Theme.Display, TextColor3 = Color3.fromRGB(255, 70, 60), TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -110, 0, 16), Parent = panel })
	local dist = UIKit.Label({ TextSize = 11, TextColor3 = Theme.TextDim, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(1, -110, 0, 5), Size = UDim2.fromOffset(100, 14), Parent = panel })
	local track = Instance.new("Frame")
	track.BackgroundColor3 = Color3.fromRGB(40, 16, 16)
	track.BorderSizePixel = 0
	track.Position = UDim2.fromOffset(10, 25)
	track.Size = UDim2.new(1, -20, 0, 10)
	track.Parent = panel
	UIKit.Corner(track, 3)
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = Color3.fromRGB(220, 30, 30)
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(1, 1)
	fill.Parent = track
	UIKit.Corner(fill, 3)
	local hpText = UIKit.Label({ TextSize = 9, TextColor3 = Theme.Text, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = track })

	-- Loot panel (v92): within LOOT_RANGE of the boss, list what it can drop and the chances.
	local Loot = require(ReplicatedStorage.Shared.Config.Loot)
	local Items = require(ReplicatedStorage.Shared.Modules.Items)
	local LOOT_RANGE = 300
	local lootPanel = UIKit.Panel({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 6), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 0.2, Visible = false, Parent = panel })
	UIKit.Stroke(lootPanel, Color3.fromRGB(255, 200, 80), 1, 0.4)
	local lootPad = Instance.new("UIPadding")
	lootPad.PaddingTop = UDim.new(0, 5)
	lootPad.PaddingBottom = UDim.new(0, 6)
	lootPad.PaddingLeft = UDim.new(0, 10)
	lootPad.PaddingRight = UDim.new(0, 10)
	lootPad.Parent = lootPanel
	local lootList = Instance.new("UIListLayout")
	lootList.SortOrder = Enum.SortOrder.LayoutOrder
	lootList.Padding = UDim.new(0, 1)
	lootList.Parent = lootPanel
	local lootFor: string? = nil
	local function buildLoot(bossId: string)
		lootFor = bossId
		for _, c in lootPanel:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		UIKit.Label({ Text = "POSSIBLE DROPS  (everyone who deals damage rolls)", FontFace = Theme.Mono, TextSize = 10, TextColor3 = Color3.fromRGB(255, 200, 80), LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 14), Parent = lootPanel })
		for i, row in Loot.BossTable(bossId) do
			local line = Instance.new("Frame")
			line.BackgroundTransparency = 1
			line.LayoutOrder = i
			line.Size = UDim2.new(1, 0, 0, 14)
			line.Parent = lootPanel
			local color = Items.RarityColors[row.Rarity] or Theme.Text
			local label = row.Name .. (if row.Note then "  " .. row.Note else "") .. (if row.Kind == "Weapon" then "  ★ WEAPON" else "")
			UIKit.Label({ Text = label, FontFace = if row.Kind == "Weapon" then Theme.Display else Theme.MonoRegular, TextSize = 11, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -60, 1, 0), Parent = line })
			local pct = row.Chance * 100
			UIKit.Label({ Text = if pct >= 100 then "100%" elseif pct >= 10 then string.format("%d%%", pct) else string.format("%g%%", pct), FontFace = Theme.Mono, TextSize = 11, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 56, 1, 0), Parent = line })
		end
	end

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.2 then
			return
		end
		acc = 0
		local alive = ReplicatedStorage:GetAttribute("NightBossAlive") == true
		panel.Visible = alive and not State.TabletOpen and not State.Cinematic
		if not alive then
			return
		end
		name.Text = "☠ " .. string.upper(ReplicatedStorage:GetAttribute("NightBossName") or "NIGHT BOSS")
		local pos = ReplicatedStorage:GetAttribute("NightBossPos")
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local d = math.huge
		if typeof(pos) == "Vector3" and root then
			d = (pos - root.Position).Magnitude
			dist.Text = string.format("%d m away", math.floor(d))
		end
		-- health: the boss model only exists on our client when it's streamed in nearby
		local boss = CollectionService:GetTagged("NightBoss")[1]
		local bossId = boss and boss:GetAttribute("Boss") or ReplicatedStorage:GetAttribute("NightBossId")
		local showLoot = d <= LOOT_RANGE and type(bossId) == "string" and Loot.BossMaterial[bossId] ~= nil
		if showLoot and lootFor ~= bossId then
			buildLoot(bossId)
		end
		lootPanel.Visible = showLoot
		if boss then
			local hp, max = boss:GetAttribute("Health") or 0, boss:GetAttribute("MaxHealth") or 1
			fill.Size = UDim2.fromScale(math.clamp(hp / max, 0, 1), 1)
			hpText.Text = string.format("%d / %d", math.ceil(hp), math.floor(max))
		else
			fill.Size = UDim2.fromScale(1, 1)
			hpText.Text = "too far to scan"
		end
	end)
end

return BossBarUI
