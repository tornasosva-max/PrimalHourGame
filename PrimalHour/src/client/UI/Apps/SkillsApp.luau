-- SkillsApp (rebuilt v166 "tap the +"): CLASSES (UI.ClassPicker) and SKILLS, two pages behind two tabs.
-- SKILLS is as few words as possible, because the old one drowned kids in tiny text:
--   * three tall columns, one per branch: four big pictures from top to bottom, the big one is the Ultimate
--   * a green + on every picture you can upgrade right now, a lock on the ones that aren't open yet
--   * one card on the right: big picture, name, ONE short line, a big green number, ONE button
--   * a star badge says how many points you have
-- The short lines come from Config.Classes (Say, Amount).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Classes = require(Shared.Config.Classes)
local Icons = require(Shared.Config.Icons)

local UI = script.Parent.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local UIKit = require(UI.UIKit)
local ShopKit = require(UI.ShopKit)
local Cartoon = require(UI.Cartoon)
local ClassPicker = require(UI.ClassPicker)

local SkillsApp = {}
local LOBBY = require(Shared.Modules.Place).IsLobby -- (v179: the skills fill the whole screen there)
local P = Classes.Progression

local WHITE = Color3.new(1, 1, 1)
local CLAY = Color3.fromRGB(39, 49, 135)
local DARK = Color3.fromRGB(25, 30, 86)
local OFF = Color3.fromRGB(79, 100, 203)
local LOCKED = Color3.fromRGB(28, 35, 101)
local EMPTY = Color3.fromRGB(24, 29, 84)
local BRANCH_COLORS = { Color3.fromRGB(255, 150, 40), Color3.fromRGB(70, 165, 255), Color3.fromRGB(235, 80, 100) }
local BW, BH = 516, 452 -- the board is drawn at this size and scaled to fit
local NODE_Y = { 78, 178, 278, 388 }

local canvas: Frame
local column: Frame? = nil -- lobby: a picture of every class, to look at its skills
local detail: ImageLabel
local badge: ImageLabel
local badgeText: TextLabel
local viewing: string? = nil -- class shown (the one you came from on the CLASSES page)
local selected: string? = nil -- skill id

local function classes()
	return ClientData.Get("Classes") or { Active = "Ranger", Owned = {} }
end

local function capped(l: TextLabel, size: number): TextLabel
	l.TextScaled = true
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = size
	c.Parent = l
	return l
end

local function hex(parent: Instance, pos: UDim2, size: number, fill: Color3, ring: Color3, ringAlpha: number, z: number): (ImageButton, ImageLabel)
	local b = Instance.new("ImageButton")
	b.BackgroundTransparency = 1
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = pos
	b.Size = UDim2.fromOffset(size, size)
	b.Image = Icons.HexFill
	b.ImageColor3 = fill
	b.ZIndex = z + 1
	b.Parent = parent
	local r = Instance.new("ImageLabel")
	r.Name = "Ring"
	r.BackgroundTransparency = 1
	r.AnchorPoint = Vector2.new(0.5, 0.5)
	r.Position = UDim2.fromScale(0.5, 0.5)
	r.Size = UDim2.fromScale(1.2, 1.2)
	r.Image = Icons.HexRing
	r.ImageColor3 = ring
	r.ImageTransparency = ringAlpha
	r.ZIndex = z
	r.Parent = b
	local icon = Instance.new("ImageLabel")
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.48)
	icon.Size = UDim2.fromScale(0.68, 0.68)
	icon.ZIndex = z + 2
	icon.Parent = b
	return b, icon
end

-- the little dots: how often you upgraded it
local function dots(parent: Instance, rank: number, max: number, color: Color3, size: number, pos: UDim2, z: number)
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(0.5, 0)
	row.Position = pos
	row.Size = UDim2.fromOffset(max * (size + 5), size)
	row.ZIndex = z
	row.Parent = parent
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Padding = UDim.new(0, 5)
	list.Parent = row
	for r = 1, max do
		local d = Instance.new("Frame")
		d.Size = UDim2.fromOffset(size, size)
		d.BackgroundColor3 = if r <= rank then color:Lerp(WHITE, 0.2) else EMPTY
		d.BorderSizePixel = 0
		d.ZIndex = z
		d.Parent = row
		UIKit.Corner(d, size)
		UIKit.Stroke(d, UIKit.INK, 2, 0)
	end
end

-- how this skill stands: rank, points already in its branch, open yet?, can I press UPGRADE now?
local function stateOf(classId: string, b: number, n: number): (any, number, boolean, boolean)
	local data = classes()
	local entry = data.Owned[classId]
	local branch = Classes.List[classId].Branches[b]
	local nd = branch.Nodes[n]
	if not entry then
		return nd, 0, false, false
	end
	local spent = 0
	for _, x in branch.Nodes do
		spent += entry.Nodes[x.Id] or 0
	end
	local rank = entry.Nodes[nd.Id] or 0
	local open = spent >= P.BranchGates[n]
	return nd, rank, open, open and rank < nd.MaxRank and entry.Points > 0 and data.Active == classId
end

local function showDetail(classId: string, b: number, n: number)
	for _, c in detail:GetChildren() do
		if c:GetAttribute("Mine") then
			c:Destroy()
		end
	end
	local body = Instance.new("Frame")
	body.BackgroundTransparency = 1
	body.Size = UDim2.fromScale(1, 1)
	body:SetAttribute("Mine", true)
	body.Parent = detail
	local nd, rank, open, can = stateOf(classId, b, n)
	local data = classes()
	local entry = data.Owned[classId]
	local color = BRANCH_COLORS[b]
	Cartoon.Burst(body, color, 230, { Position = UDim2.new(0.5, 0, 0, 92), ImageTransparency = 0.5 })
	local _, icon = hex(body, UDim2.new(0.5, 0, 0, 92), 124, if rank > 0 then color else LOCKED, color, if rank > 0 then 0 else 0.4, 2)
	Icons.SkillImage(icon, if nd.Ultimate then "Ultimate" else nd.Stat)
	capped(Cartoon.TitleText(body, string.upper(nd.Name), 26, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(12, 172), Size = UDim2.new(1, -24, 0, 32), ZIndex = 3 }), 26)
	capped(Cartoon.Text(body, nd.Say, 18, { TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(16, 208), Size = UDim2.new(1, -32, 0, 50), ZIndex = 3 }), 18)
	if not nd.Ultimate then
		capped(Cartoon.TitleText(body, Classes.Amount(nd, math.min(rank + 1, nd.MaxRank)), 44, { TextColor3 = Color3.fromRGB(140, 240, 110), TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(12, 262), Size = UDim2.new(1, -24, 0, 50), ZIndex = 3 }), 44)
	end
	dots(body, rank, nd.MaxRank, color, 20, UDim2.new(0.5, 0, 0, 326), 3)

	-- the one button
	local text, tint, tap = "", OFF, nil :: (() -> ())?
	local iconName: string? = nil
	if not entry then
		text, tint, tap = "GET THIS CLASS", Cartoon.GOLD, function()
			SkillsApp.SelectTab("ClassPick")
		end
	elseif data.Active ~= classId then
		text, tint, tap = "USE THIS CLASS", Cartoon.GREEN, function()
			ShopKit.Invoke("ClassAction" :: any, "SetActive", classId)
		end
	elseif nd.Ultimate and rank > 0 then
		if entry.Ult == nd.Id then
			text, iconName = "READY!", "Check"
		else
			text, tint, tap = "USE THIS ONE", Cartoon.GREEN, function()
				ShopKit.Invoke("ClassAction" :: any, "EquipUlt", nd.Id)
			end
		end
	elseif rank >= nd.MaxRank then
		text, iconName = "MAX!", "Check"
	elseif not open then
		text, iconName = "TOP ONES FIRST", "Lock"
	elseif can then
		text, tint, tap = "UPGRADE!", Cartoon.GREEN, function()
			ShopKit.Invoke("ClassAction" :: any, "SpendPoint", nd.Id)
		end
	else
		text, iconName = "RANK UP FOR POINTS", nil
	end
	local btn, label = Cartoon.GlossButton({
		Parent = body, Name = "Action", Text = text, Color = tint, Icon = iconName, IconSize = 28,
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -48), Size = UDim2.new(1, -28, 0, 60), TextSize = 24, ZIndex = 3,
	})
	capped(label, 24)
	if tap then
		btn.Activated:Connect(tap)
		Cartoon.Shine(btn, 2.6, 18)
	end
	-- start over: small, and only when there is something to give back
	local used = false
	if entry and data.Active == classId then
		for _, r in entry.Nodes do
			used = used or r > 0
		end
	end
	if used then
		local again, al = Cartoon.GlossButton({
			Parent = body, Name = "StartOver", Text = `START OVER  {P.RespecCost}`, Color = Color3.fromRGB(150, 110, 230), Icon = "Coin", IconSize = 20,
			AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.fromOffset(176, 30), TextSize = 13, ZIndex = 3,
		})
		capped(al, 13)
		again.Activated:Connect(function()
			ShopKit.Invoke("ClassAction" :: any, "Respec", "")
		end)
	end
end

local function renderColumn(classId: string)
	local col = column
	if not col then
		return
	end
	for _, c in col:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local data = classes()
	for i, id in Classes.Order do
		local own = data.Owned[id] ~= nil
		local b = Cartoon.Card(col, if id == classId then Cartoon.GOLD elseif id == data.Active then Color3.fromRGB(78, 150, 70) else CLAY, { Name = id, LayoutOrder = i, SliceScale = 0.24 }, true) :: any
		local em = Instance.new("ImageLabel")
		em.BackgroundTransparency = 1
		em.AnchorPoint = Vector2.new(0.5, 0.5)
		em.Position = UDim2.fromScale(0.5, 0.47)
		em.Size = UDim2.fromScale(0.8, 0.8)
		em.ScaleType = Enum.ScaleType.Fit
		em.ImageTransparency = if own then 0 else 0.55
		em.ZIndex = 3
		em.Parent = b
		Icons.ClassImage(em, id)
		if not own then
			Cartoon.Icon(b, "Lock", 26, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -3, 1, -6), ZIndex = 4 })
		elseif data.Owned[id].Points > 0 then
			Cartoon.Icon(b, "Sparkle", 30, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 2, 0, -2), ZIndex = 4 })
		end
		Cartoon.Bouncy(b, 1.05)
		b.Activated:Connect(function()
			viewing = id
			selected = nil
			SkillsApp.RenderTree()
		end)
	end
end

function SkillsApp.RenderTree()
	local old = canvas:FindFirstChild("Board")
	if old then
		old:Destroy()
	end
	local data = classes()
	local classId = viewing or data.Active
	local def = Classes.List[classId]
	local entry = data.Owned[classId]
	local points = if entry then entry.Points else 0
	badge.ImageColor3 = if points > 0 then Color3.fromRGB(255, 184, 40) else CLAY
	badgeText.Text = if points == 1 then "1 POINT!" elseif points > 0 then `{points} POINTS!` else string.upper(def.Name)
	renderColumn(classId)

	local inherited = 1
	local p: Instance? = canvas
	while p do
		local s = p:FindFirstChildOfClass("UIScale")
		if s then
			inherited *= s.Scale
		end
		p = p.Parent
	end
	local logical = canvas.AbsoluteSize / math.max(inherited, 0.01)
	local board = Instance.new("Frame")
	board.Name = "Board"
	board.BackgroundTransparency = 1
	board.AnchorPoint = Vector2.new(0.5, 0.5)
	board.Position = UDim2.fromScale(0.5, 0.5)
	board.Size = UDim2.fromOffset(BW, BH)
	board.Parent = canvas
	local fit = Instance.new("UIScale")
	fit.Scale = math.clamp(math.min(logical.X / BW, logical.Y / BH), 0.3, if LOBBY then 2 else 1.4)
	fit.Parent = board

	-- open on the first thing you can upgrade
	local pickB, pickN = nil, nil
	for b, branch in def.Branches do
		for n, nd in branch.Nodes do
			if selected == nd.Id then
				pickB, pickN = b, n
			end
		end
	end
	for n = 1, 4 do
		for b = 1, 3 do
			local _, _, _, can = stateOf(classId, b, n)
			if can and not pickB then
				pickB, pickN = b, n
			end
		end
	end
	pickB, pickN = pickB or 1, pickN or 1
	selected = def.Branches[pickB].Nodes[pickN].Id

	for b, branch in def.Branches do
		local color = BRANCH_COLORS[b]
		local col = Cartoon.Card(board, DARK, { Name = "Path" .. b, Position = UDim2.fromOffset((b - 1) * 174, 0), Size = UDim2.fromOffset(168, BH), SliceScale = 0.32 })
		capped(Cartoon.TitleText(col, string.upper(branch.Name), 19, { TextColor3 = color:Lerp(WHITE, 0.3), TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(10, 9), Size = UDim2.new(1, -20, 0, 24), ZIndex = 3 }), 19)
		for n in branch.Nodes do
			local nd, rank, open, can = stateOf(classId, b, n)
			local y = NODE_Y[n]
			if n > 1 then
				local bar = Instance.new("Frame")
				bar.AnchorPoint = Vector2.new(0.5, 0)
				bar.Position = UDim2.new(0.5, 0, 0, NODE_Y[n - 1])
				bar.Size = UDim2.fromOffset(12, y - NODE_Y[n - 1])
				bar.BackgroundColor3 = if open then color else Color3.fromRGB(38, 49, 133)
				bar.BorderSizePixel = 0
				bar.ZIndex = 2
				bar.Parent = col
				UIKit.Stroke(bar, UIKit.INK, 2, 0)
			end
			local size = if nd.Ultimate then 92 else 70
			local on = selected == nd.Id
			local fill = if rank > 0 then color elseif open then color:Lerp(DARK, 0.6) else LOCKED
			local node, icon = hex(col, UDim2.new(0.5, 0, 0, y), if on then size + 8 else size, fill, if on then WHITE else color, if on or rank > 0 then 0 elseif open then 0.3 else 0.8, 3)
			node.Name = nd.Id
			Icons.SkillImage(icon, if nd.Ultimate then "Ultimate" else nd.Stat)
			icon.ImageTransparency = if open or rank > 0 then 0 else 0.55
			Cartoon.Bouncy(node, 1.08, 0.94)
			dots(node, rank, nd.MaxRank, color, 10, UDim2.new(0.5, 0, 1, if on then -3 else 1), 6)
			if can then
				local plus = Instance.new("Frame")
				plus.AnchorPoint = Vector2.new(0.5, 0.5)
				plus.Position = UDim2.new(1, -4, 0, 10)
				plus.Size = UDim2.fromOffset(28, 28)
				plus.BackgroundColor3 = Cartoon.GREEN
				plus.ZIndex = 7
				plus.Parent = node
				UIKit.Corner(plus, 14)
				UIKit.Stroke(plus, UIKit.INK, 2.5, 0)
				Cartoon.Text(plus, "+", 24, { TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 1, -2), ZIndex = 8 })
			elseif not open then
				Cartoon.Icon(node, "Lock", 26, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -8, 0, 14), ZIndex = 7 })
			elseif nd.Ultimate and entry and entry.Ult == nd.Id then
				Cartoon.Icon(node, "Check", 28, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -8, 0, 14), ZIndex = 7 })
			end
			node.Activated:Connect(function()
				selected = nd.Id
				SkillsApp.RenderTree()
			end)
		end
	end
	showDetail(classId, pickB, pickN)
end

function SkillsApp.Build(app: Frame)
	local classPage = Instance.new("Frame")
	classPage.Name = "ClassesPage"
	classPage.BackgroundTransparency = 1
	classPage.Size = UDim2.fromScale(1, 1)
	classPage.Parent = app
	local tree = Instance.new("Frame")
	tree.Name = "TreePage"
	tree.BackgroundTransparency = 1
	tree.Size = UDim2.fromScale(1, 1)
	tree.Visible = false
	tree.Parent = app
	local function show(tab: string)
		classPage.Visible = tab == "ClassPick"
		tree.Visible = tab == "SkillTree"
		if LOBBY then
			require(UI.Tablet).SetFull(tab == "SkillTree", if tab == "SkillTree" then "SKILLS" else "CLASSES")
		end
		if tab == "SkillTree" then
			ClassPicker.Hide()
			SkillsApp.RenderTree()
		else
			ClassPicker.Show()
		end
	end
	local tabs, selectTab = Cartoon.TabRow(app, { { "ClassPick", "CLASSES" }, { "SkillTree", "SKILLS" } }, show, {
		Position = UDim2.fromOffset(8, 4),
		Size = UDim2.fromOffset(250, 38),
		Width = 120,
		Height = 36,
	})
	tabs.ZIndex = 5
	-- the tab names shrink to fit on phones (the tablet is scaled down there)
	for _, d in tabs:GetDescendants() do
		if d:IsA("TextLabel") and (d.Text == "CLASSES" or d.Text == "SKILLS") then
			d.TextWrapped = false
			capped(d, 14)
		end
	end
	SkillsApp.SelectTab = selectTab
	ClassPicker.Build(classPage, function(classId: string)
		viewing = classId
		selected = nil
		selectTab("SkillTree")
	end)

	badge = Cartoon.Card(tree, CLAY, { Name = "Points", Position = UDim2.fromOffset(268, 2), Size = UDim2.fromOffset(256, 42), SliceScale = 0.24 })
	Cartoon.Icon(badge, "Skills", 32, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, -1), ZIndex = 3 })
	badgeText = capped(Cartoon.TitleText(badge, "", 22, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(46, 7), Size = UDim2.new(1, -58, 1, -16), ZIndex = 3 }), 22)

	canvas = Instance.new("Frame")
	canvas.Name = "Paths"
	canvas.BackgroundTransparency = 1
	canvas.Position = UDim2.fromOffset(8, 50)
	canvas.Size = UDim2.new(1, -280, 1, -58)
	canvas.Parent = tree
	if LOBBY then
		canvas.Position = UDim2.fromOffset(176, 52)
		canvas.Size = UDim2.new(1, -176 - 316, 1, -58)
		local col = Instance.new("Frame")
		col.Name = "Classes"
		col.BackgroundTransparency = 1
		col.Position = UDim2.fromOffset(10, 56)
		col.Size = UDim2.new(0, 160, 1, -60)
		col.Parent = tree
		local g = Instance.new("UIGridLayout")
		g.CellSize = UDim2.fromOffset(74, 78)
		g.CellPadding = UDim2.fromOffset(8, 10)
		g.SortOrder = Enum.SortOrder.LayoutOrder
		g.Parent = col
		column = col
	end

	detail = Cartoon.Card(tree, CLAY, { Name = "Detail", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 4), Size = UDim2.new(0, if LOBBY then 296 else 256, 1, -12), SliceScale = 0.32 })

	canvas:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if tree.Visible then
			SkillsApp.RenderTree()
		end
	end)
	ClientData.Changed:Connect(function(key)
		if key == "Classes" and tree.Visible then
			SkillsApp.RenderTree()
		end
	end)
end

function SkillsApp.OnOpen()
	viewing = nil
	selected = nil
	if SkillsApp.SelectTab then
		SkillsApp.SelectTab("ClassPick")
	end
end

function SkillsApp.OnClose()
	ClassPicker.Hide()
end

return {
	Id = "Skills",
	Title = "Classes",
	Order = 6,
	Build = SkillsApp.Build,
	OnOpen = SkillsApp.OnOpen,
	OnClose = SkillsApp.OnClose,
	SelectTab = function(tab: string) -- "ClassPick" | "SkillTree"
		SkillsApp.SelectTab(tab)
	end,
}
