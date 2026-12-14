-- AdminPanel: the owner's admin panel (F4, or the ADMIN tab on the right edge).
-- Only built for players the server marked with the IsAdmin attribute. It is just a remote
-- control: every button asks the server's AdminService, which re-checks admin rights.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Modules.Net)
local Dinos = require(Shared.Config.Dinos)
local NightBosses = require(Shared.Config.NightBosses)
local Biomes = require(Shared.Config.Biomes)

local Controllers = script.Parent.Parent.Controllers
local State = require(Controllers.State)
local UIKit = require(script.Parent.UIKit)
local Theme = UIKit.Theme

local AdminPanel = {}

local player = Players.LocalPlayer
local GOOD = Color3.fromRGB(110, 220, 130)
local BAD = Color3.fromRGB(255, 90, 90)
local DANGER_BG = Color3.fromRGB(110, 34, 34)

local remote
local statusLabel: TextLabel
local selectedId: number? = nil
local refreshPlayers: () -> ()

-- small builders ---------------------------------------------------------------------------

local function text(parent: Instance, s: string, size: number?, color: Color3?): TextLabel
	return UIKit.Label({
		Text = s,
		TextSize = size or 13,
		TextColor3 = color or Theme.TextDim,
		Size = UDim2.new(1, 0, 0, (size or 13) + 6),
		Parent = parent,
	})
end

local function call(action: string, args: { [string]: any }?, after: (() -> ())?)
	task.spawn(function()
		local okCall, result = pcall(function()
			return remote:InvokeServer(action, args or {})
		end)
		if not okCall or type(result) ~= "table" then
			statusLabel.Text = "No answer from the server."
			statusLabel.TextColor3 = BAD
			return
		end
		if result.Message then
			statusLabel.Text = result.Message
			statusLabel.TextColor3 = if result.Ok then GOOD else BAD
		end
		if after then
			after()
		end
	end)
end

local function button(parent: Instance, label: string, onClick: () -> (), danger: boolean?): TextButton
	local b = Instance.new("TextButton")
	b.Name = (string.gsub(label, "%W", ""))
	b.Text = label
	b.FontFace = Theme.MonoRegular
	b.TextSize = 13
	b.TextColor3 = Theme.Text
	b.TextTruncate = Enum.TextTruncate.AtEnd
	b.BackgroundColor3 = if danger then DANGER_BG else Theme.PanelLight
	b.AutoButtonColor = true
	b.Parent = parent
	UIKit.Corner(b, 6)
	if danger then
		-- dangerous buttons need a second click within 3 s
		local armed = false
		b.Activated:Connect(function()
			if armed then
				armed = false
				b.Text = label
				onClick()
				return
			end
			armed = true
			b.Text = "Sure? click again"
			task.delay(3, function()
				if armed then
					armed = false
					b.Text = label
				end
			end)
		end)
	else
		b.Activated:Connect(onClick)
	end
	return b
end

local function input(parent: Instance, placeholder: string, width: number?): TextBox
	local box = Instance.new("TextBox")
	box.PlaceholderText = placeholder
	box.Text = ""
	box.ClearTextOnFocus = false
	box.FontFace = Theme.MonoRegular
	box.TextSize = 13
	box.TextColor3 = Theme.Text
	box.PlaceholderColor3 = Theme.TextDim
	box.BackgroundColor3 = Color3.fromRGB(24, 27, 21)
	box.Size = UDim2.new(width or 1, 0, 0, 28)
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.Parent = parent
	UIKit.Corner(box, 6)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.Parent = box
	return box
end

local function vlist(parent: Instance, padding: number?)
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, padding or 6)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = parent
	return l
end

-- a titled block of buttons laid out on a grid
local order = 0
local function section(parent: Instance, title: string, cellWidth: number?): Frame
	order += 1
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.new(1, -8, 0, 0)
	holder.AutomaticSize = Enum.AutomaticSize.Y
	holder.LayoutOrder = order
	holder.Parent = parent
	vlist(holder, 4)
	local t = text(holder, title, 13, Theme.Accent)
	t.LayoutOrder = 0
	local grid = Instance.new("Frame")
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.new(1, 0, 0, 0)
	grid.AutomaticSize = Enum.AutomaticSize.Y
	grid.LayoutOrder = 1
	grid.Parent = holder
	local g = Instance.new("UIGridLayout")
	g.CellSize = UDim2.fromOffset(cellWidth or 118, 28)
	g.CellPadding = UDim2.fromOffset(6, 6)
	g.SortOrder = Enum.SortOrder.LayoutOrder
	g.Parent = grid
	return grid
end

local function scroller(parent: Instance): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.Size = UDim2.fromScale(1, 1)
	s.CanvasSize = UDim2.new()
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.ScrollBarThickness = 4
	s.Parent = parent
	vlist(s, 10)
	return s
end

-- tabs -------------------------------------------------------------------------------------

local function buildPlayersTab(page: Frame)
	-- left: player list
	local listFrame = Instance.new("ScrollingFrame")
	listFrame.Name = "PlayerList"
	listFrame.BackgroundColor3 = Color3.fromRGB(24, 27, 21)
	listFrame.BackgroundTransparency = 0.2
	listFrame.BorderSizePixel = 0
	listFrame.Size = UDim2.new(0, 190, 1, 0)
	listFrame.CanvasSize = UDim2.new()
	listFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	listFrame.ScrollBarThickness = 4
	listFrame.Parent = page
	UIKit.Corner(listFrame, 8)
	vlist(listFrame, 4)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 6), UDim.new(0, 6), UDim.new(0, 6)
	pad.Parent = listFrame

	-- right: actions
	local right = Instance.new("Frame")
	right.BackgroundTransparency = 1
	right.Position = UDim2.fromOffset(200, 0)
	right.Size = UDim2.new(1, -200, 1, 0)
	right.Parent = page
	local s = scroller(right)

	local selLabel = text(s, "Select a player on the left.", 15, Theme.Text)
	selLabel.LayoutOrder = 0

	local function target(extra: { [string]: any }?): { [string]: any }?
		if not selectedId then
			statusLabel.Text = "Select a player first."
			statusLabel.TextColor3 = BAD
			return nil
		end
		local args = extra or {}
		args.UserId = selectedId
		return args
	end
	local function act(action: string, extra: { [string]: any }?)
		local args = target(extra)
		if args then
			call(action, args, refreshPlayers)
		end
	end

	local g1 = section(s, "PLAYER")
	button(g1, "Go to", function() act("Goto") end)
	button(g1, "Bring", function() act("Bring") end)
	button(g1, "Heal", function() act("Heal") end)
	button(g1, "Respawn", function() act("Respawn") end)
	button(g1, "Freeze / unfreeze", function() act("Freeze") end)
	button(g1, "God mode on/off", function() act("God") end)
	button(g1, "Invisible on/off", function() act("Invisible") end)
	button(g1, "Give all items", function() act("GiveAllItems") end)
	button(g1, "Down", function() act("Down") end, true)

	local g2 = section(s, "CURRENCY  (negative amount takes away)")
	local amount = input(g2, "Amount, e.g. 5000")
	button(g2, "Credits", function() act("GiveCurrency", { Kind = "Credits", Amount = tonumber(amount.Text) }) end)
	button(g2, "Amber", function() act("GiveCurrency", { Kind = "Amber", Amount = tonumber(amount.Text) }) end)
	button(g2, "Fossil Shards", function() act("GiveCurrency", { Kind = "FossilShards", Amount = tonumber(amount.Text) }) end)

	local g3 = section(s, "MODERATION")
	local reason = input(g3, "Reason")
	local days = input(g3, "Ban days (0 = forever)")
	button(g3, "Kick", function() act("Kick", { Reason = reason.Text }) end, true)
	button(g3, "Ban", function() act("Ban", { Reason = reason.Text, Days = tonumber(days.Text) or 0 }) end, true)

	local rows: { [number]: TextButton } = {}
	refreshPlayers = function()
		task.spawn(function()
			local okCall, result = pcall(function()
				return remote:InvokeServer("Info", {})
			end)
			if not okCall or type(result) ~= "table" or not result.Ok then
				return
			end
			local info = result.Data
			AdminPanel.OnInfo(info)
			local seen = {}
			for i, p in info.Players do
				seen[p.UserId] = true
				local row = rows[p.UserId]
				if not row then
					row = Instance.new("TextButton")
					row.Name = `Row_{p.UserId}`
					row.AutoButtonColor = true
					row.Size = UDim2.new(1, 0, 0, 38)
					row.FontFace = Theme.MonoRegular
					row.TextSize = 12
					row.TextXAlignment = Enum.TextXAlignment.Left
					row.TextWrapped = true
					row.Parent = listFrame
					UIKit.Corner(row, 6)
					local rp = Instance.new("UIPadding")
					rp.PaddingLeft = UDim.new(0, 6)
					rp.Parent = row
					local uid = p.UserId
					row.Activated:Connect(function()
						selectedId = uid
						refreshPlayers()
					end)
					rows[p.UserId] = row
				end
				row.LayoutOrder = i
				local tags = (if p.Admin then " [A]" else "") .. (if p.God then " [GOD]" else "") .. (if p.Frozen then " [FROZEN]" else "")
				row.Text = `{p.DisplayName}{tags}\n@{p.Name}  HP {p.Health}  CR {p.Credits}`
				local selected = p.UserId == selectedId
				row.BackgroundColor3 = if selected then Theme.Accent else Theme.PanelLight
				row.TextColor3 = if selected then Color3.new(0, 0, 0) else Theme.Text
				if selected then
					selLabel.Text = `Selected: {p.DisplayName} (@{p.Name}, id {p.UserId})`
				end
			end
			for id, row in rows do
				if not seen[id] then
					row:Destroy()
					rows[id] = nil
					if id == selectedId then
						selectedId = nil
						selLabel.Text = "Select a player on the left."
					end
				end
			end
		end)
	end
end

local function buildWorldTab(page: Frame)
	local s = scroller(page)

	local time = section(s, "TIME")
	for _, phase in { "Dawn", "Day", "Dusk", "Night" } do
		button(time, phase, function() call("SetPhase", { Phase = phase }) end)
	end
	button(time, "Skip 60 s", function() call("Skip", { Seconds = 60 }) end)
	button(time, "Blood Moon", function() call("BloodMoon") end)

	local boss = section(s, "NIGHT BOSS")
	button(boss, "Random boss", function() call("NightBoss", {}) end)
	local ids = {}
	for id in NightBosses.List do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		button(boss, NightBosses.List[id].DisplayName, function() call("NightBoss", { Id = id }) end)
	end
	button(boss, "Bring boss to me", function() call("BossToMe") end)
	button(boss, "Remove boss", function() call("KillBoss") end, true)

	local dinos = section(s, "SPAWN DINOS (in front of you)")
	local species = {}
	for id in Dinos.List do
		table.insert(species, id)
	end
	table.sort(species, function(a, b)
		return Dinos.List[a].DisplayName < Dinos.List[b].DisplayName
	end)
	for _, id in species do
		button(dinos, Dinos.List[id].DisplayName, function() call("SpawnDino", { Species = id }) end)
	end
	button(dinos, "Remove all wild dinos", function() call("ClearDinos") end, true)

	local weather = section(s, "WEATHER (all biomes)")
	for _, w in { "Clear", "Rain", "Fog", "AshFall", "Snow", "Blizzard", "AshStorm" } do
		button(weather, w, function() call("Weather", { Type = w }) end)
	end

	local misc = section(s, "BASE & EVENTS")
	button(misc, "Open / close gate", function() call("Gate") end)
	button(misc, "Supply drop", function() call("SupplyDrop") end)

	local tp = section(s, "TELEPORT ME")
	button(tp, "Outpost", function() call("TeleportTo", { Place = "Outpost" }) end)
	local names = {}
	for name in Biomes.List do
		if name ~= "Outpost" then
			table.insert(names, name)
		end
	end
	table.sort(names)
	for _, name in names do
		button(tp, name, function() call("TeleportTo", { Place = name }) end)
	end
end

local function buildServerTab(page: Frame)
	local s = scroller(page)

	local info = section(s, "SERVER INFO", 520)
	local infoLabel = text(info, "Loading...", 13, Theme.Text)
	infoLabel.TextWrapped = true
	infoLabel.Size = UDim2.new(1, 0, 0, 28)
	AdminPanel.OnInfo = function(data)
		local up = data.Uptime or 0
		infoLabel.Text = string.format(
			"Players %d   Uptime %dh %02dm   Time: %s   Dinos %d   Boss: %s   Gate: %s   v%s",
			#data.Players, up // 3600, (up % 3600) // 60, tostring(data.Phase), data.Dinos or 0,
			data.Boss or "none", if data.Gate then "open" else "closed", tostring(data.Version)
		)
	end

	local me = section(s, "ME")
	button(me, "God mode on/off", function() call("God", { UserId = player.UserId }, refreshPlayers) end)
	button(me, "Invisible on/off", function() call("Invisible", { UserId = player.UserId }, refreshPlayers) end)
	button(me, "Heal me", function() call("Heal", { UserId = player.UserId }) end)
	button(me, "Give me all items", function() call("GiveAllItems", { UserId = player.UserId }) end)

	local ann = section(s, "ANNOUNCEMENT (everyone sees it, Roblox-filtered)", 250)
	local msg = input(ann, "Message to all players")
	button(ann, "Send announcement", function()
		call("Announce", { Text = msg.Text })
	end)

	local unban = section(s, "UNBAN", 250)
	local uid = input(unban, "UserId to unban")
	button(unban, "Unban", function() call("Unban", { UserId = tonumber(uid.Text) }) end)

	local shut = section(s, "SHUT DOWN THIS SERVER (kicks everyone)", 250)
	local smsg = input(shut, "Message (optional)")
	button(shut, "Shut down server", function() call("Shutdown", { Text = smsg.Text }) end, true)
end

-- Testing tab (v93): everything acts on YOU, for testing progression, armour and loot.
local function buildTestingTab(page: Frame)
	local s = scroller(page)
	local Loot = require(Shared.Config.Loot)
	local function me(action: string, extra: { [string]: any }?)
		local args = extra or {}
		args.UserId = player.UserId
		call(action, args, refreshPlayers)
	end
	local function num(box: TextBox, default: number): number
		return tonumber((string.gsub(box.Text, "[,%s_]", ""))) or default
	end

	local intro = text(s, "Everything on this tab is applied to you.", 12, Theme.TextDim)
	intro.LayoutOrder = 0

	local xp = section(s, "XP & LEVEL  (your active class)")
	local xpBox = input(xp, "Amount, e.g. 50000")
	button(xp, "Give XP", function() me("GiveXP", { Amount = num(xpBox, 0) }) end)
	button(xp, "+10k XP", function() me("GiveXP", { Amount = 10_000 }) end)
	button(xp, "+100k XP", function() me("GiveXP", { Amount = 100_000 }) end)
	button(xp, "+1M XP", function() me("GiveXP", { Amount = 1_000_000 }) end)
	button(xp, "Set level (box)", function() me("SetLevel", { Amount = num(xpBox, 1) }) end)
	button(xp, "Max level", function() me("SetLevel", { Amount = 999 }) end)

	local sk = section(s, "SKILL TREE")
	button(sk, "+1 skill point", function() me("SkillPoints", { Amount = 1 }) end)
	button(sk, "+10 skill points", function() me("SkillPoints", { Amount = 10 }) end)
	button(sk, "+50 skill points", function() me("SkillPoints", { Amount = 50 }) end)
	button(sk, "Free reset", function() me("ResetSkills") end)
	button(sk, "Charge ultimate", function() me("FullUlt") end)

	local mats = section(s, "MATERIALS")
	button(mats, "+10 of each", function() me("GiveMaterials", { Amount = 10 }) end)
	button(mats, "+50 of each", function() me("GiveMaterials", { Amount = 50 }) end)
	button(mats, "+500 of each", function() me("GiveMaterials", { Amount = 500 }) end)
	button(mats, "Clear materials", function() me("ClearMaterials") end, true)

	local fish = section(s, "FISHING")
	button(fish, "Give all rods", function() me("GiveRods") end)
	button(fish, "+3 of every fish", function() me("GiveFish") end)
	button(fish, "TP: Fishing Hut", function() call("TeleportTo", { Place = "FishingRiver" }) end)
	button(fish, "TP: Lava Dock", function() call("TeleportTo", { Place = "FishingLava" }) end)

	local arm = section(s, "ARMOUR  (click one to wear it)", 180)
	button(arm, "Own every armour", function() me("GiveAllArmor") end)
	button(arm, "Take armour off", function() me("EquipArmor", { Id = "" }) end)
	button(arm, "Clear all armour", function() me("ClearArmor") end, true)
	for _, id in Loot.ArmorOrder do
		local def = Loot.Armor[id]
		if def then
			button(arm, `{def.Name}  +{def.HP}`, function() me("EquipArmor", { Id = id }) end)
		end
	end

	local wpn = section(s, "WEAPONS")
	button(wpn, "Mythic weapons", function() me("GiveMythics") end)
	button(wpn, "All items", function() me("GiveAllItems") end)
	button(wpn, "Max tier (V)", function() me("MaxWeapons") end)
	button(wpn, "Credits +100k", function() me("GiveCurrency", { Kind = "Credits", Amount = 100_000 }) end)
	button(wpn, "Amber +5000", function() me("GiveCurrency", { Kind = "Amber", Amount = 5000 }) end)

	local loot = section(s, "ROLL BOSS LOOT  (as if you helped kill it)", 180)
	local ids = {}
	for id in Loot.BossMaterial do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local def = NightBosses.List[id]
		button(loot, def and def.DisplayName or id, function() me("BossLoot", { Id = id }) end)
	end

	local surv = section(s, "SURVIVAL")
	button(surv, "God mode on/off", function() me("God") end)
	button(surv, "Heal me", function() me("Heal") end)
	button(surv, "Respawn", function() me("Respawn") end)
end

-- panel ------------------------------------------------------------------------------------

function AdminPanel.OnInfo(_) end

function AdminPanel.Init()
	if player:GetAttribute("IsAdmin") ~= true then
		player:GetAttributeChangedSignal("IsAdmin"):Wait()
	end
	if player:GetAttribute("IsAdmin") ~= true then
		return
	end
	remote = Net.Get("Admin")

	local gui = Instance.new("ScreenGui")
	gui.Name = "PH_Admin"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 110
	gui.IgnoreGuiInset = true
	gui.Parent = player:WaitForChild("PlayerGui")

	local panel = UIKit.Panel({
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(600, 480),
		Visible = false,
		Parent = gui,
	})
	UIKit.Stroke(panel, Theme.Accent, 1.5, 0.2)
	local constraint = Instance.new("UISizeConstraint")
	constraint.MaxSize = Vector2.new(600, 480)
	constraint.Parent = panel
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local function fit()
		local cam = workspace.CurrentCamera
		if cam then
			local v = cam.ViewportSize
			scale.Scale = math.min(1, (v.X - 20) / 600, (v.Y - 20) / 480)
		end
	end
	fit()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

	UIKit.Label({
		Text = "ADMIN PANEL",
		FontFace = Theme.Display,
		TextSize = 18,
		TextColor3 = Theme.Accent,
		Position = UDim2.fromOffset(14, 10),
		Size = UDim2.new(1, -60, 0, 22),
		Parent = panel,
	})
	local close = Instance.new("TextButton")
	close.Text = "X"
	close.FontFace = Theme.Mono
	close.TextSize = 16
	close.TextColor3 = Theme.Text
	close.BackgroundColor3 = Theme.PanelLight
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -10, 0, 8)
	close.Size = UDim2.fromOffset(28, 26)
	close.Parent = panel
	UIKit.Corner(close, 6)

	-- tab bar
	local tabBar = Instance.new("Frame")
	tabBar.BackgroundTransparency = 1
	tabBar.Position = UDim2.fromOffset(14, 40)
	tabBar.Size = UDim2.new(1, -28, 0, 28)
	tabBar.Parent = panel
	local tl = Instance.new("UIListLayout")
	tl.FillDirection = Enum.FillDirection.Horizontal
	tl.Padding = UDim.new(0, 6)
	tl.Parent = tabBar

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(14, 76)
	body.Size = UDim2.new(1, -28, 1, -110)
	body.Parent = panel

	statusLabel = UIKit.Label({
		Text = "Every action is checked by the server.",
		TextSize = 13,
		TextColor3 = Theme.TextDim,
		FontFace = Theme.MonoRegular,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 14, 1, -8),
		Size = UDim2.new(1, -28, 0, 20),
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = panel,
	})

	local pages: { [string]: Frame } = {}
	local tabButtons: { [string]: TextButton } = {}
	local function showTab(name: string)
		for n, p in pages do
			p.Visible = n == name
			tabButtons[n].BackgroundColor3 = if n == name then Theme.Accent else Theme.PanelLight
			tabButtons[n].TextColor3 = if n == name then Color3.new(0, 0, 0) else Theme.Text
		end
	end
	for _, def in { { "Testing", buildTestingTab }, { "Players", buildPlayersTab }, { "World", buildWorldTab }, { "Server", buildServerTab } } do
		local name = def[1]
		local page = Instance.new("Frame")
		page.Name = name
		page.BackgroundTransparency = 1
		page.Size = UDim2.fromScale(1, 1)
		page.Visible = false
		page.Parent = body
		pages[name] = page
		local tb = Instance.new("TextButton")
		tb.Text = string.upper(name)
		tb.FontFace = Theme.Mono
		tb.TextSize = 13
		tb.Size = UDim2.fromOffset(110, 28)
		tb.Parent = tabBar
		UIKit.Corner(tb, 6)
		tb.Activated:Connect(function()
			showTab(name)
		end)
		tabButtons[name] = tb
	end
	-- build in this order so OnInfo (server tab) exists before the first refresh
	buildServerTab(pages.Server)
	buildWorldTab(pages.World)
	buildPlayersTab(pages.Players)
	buildTestingTab(pages.Testing)
	showTab("Testing")

	-- edge tab to open it without the keyboard
	local edge = Instance.new("TextButton")
	edge.Text = "ADMIN"
	edge.FontFace = Theme.Mono
	edge.TextSize = 11
	edge.TextColor3 = Color3.new(0, 0, 0)
	edge.BackgroundColor3 = Theme.Accent
	edge.BackgroundTransparency = 0.15
	-- v111: top-right corner (mid-right used to sit on top of the CONTROLS card)
	edge.AnchorPoint = Vector2.new(1, 0)
	edge.Position = UDim2.new(1, -12, 0, 14)
	edge.Size = UDim2.fromOffset(52, 22)
	edge.Parent = gui
	UIKit.Corner(edge, 6)
	if require(script.Parent.Parent.Controllers.Device).IsMobile() then
		-- phones: the right edge belongs to the action buttons; sit in the top strip instead.
		-- v149: right after Roblox's own buttons (GuiService.TopbarInset = the free part of the top
		-- bar; a fixed x sat under the chat button on real phones). Its own gui laid out like the
		-- camera's viewport (DeviceSafeInsets + IgnoreGuiInset), the space TopbarInset is given in.
		local tabGui = Instance.new("ScreenGui")
		tabGui.Name = "PH_AdminTab"
		tabGui.ResetOnSpawn = false
		tabGui.DisplayOrder = gui.DisplayOrder
		tabGui.IgnoreGuiInset = true
		tabGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
		tabGui.Parent = gui.Parent
		edge.Parent = tabGui
		edge.AnchorPoint = Vector2.new(0, 0.5)
		edge.Size = UDim2.fromOffset(56, 28)
		local GuiService = game:GetService("GuiService")
		local function place()
			local ti = GuiService.TopbarInset
			if ti.Width > 0 then
				edge.Position = UDim2.fromOffset(ti.Min.X + 4, ti.Min.Y + ti.Height / 2)
			else
				edge.Position = UDim2.fromOffset(140, 22)
			end
		end
		place()
		GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(place)
	end

	local function setOpen(open: boolean)
		panel.Visible = open
		State.SetMouseFree("AdminPanel", open)
		if open then
			refreshPlayers()
		end
	end
	close.Activated:Connect(function()
		setOpen(false)
	end)
	edge.Activated:Connect(function()
		setOpen(not panel.Visible)
	end)
	UserInputService.InputBegan:Connect(function(inputObj, processed)
		if not processed and inputObj.KeyCode == Enum.KeyCode.F4 then
			setOpen(not panel.Visible)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(2)
			if panel.Visible then
				refreshPlayers()
			end
		end
	end)
end

return AdminPanel
