-- SkillsApp: classes and their skill trees.
--  * Left: class roster (emblems). Click to view; buy or switch from the detail panel.
--  * Middle: the class's hex constellation. The class emblem sits at the top and three branches
--    fan out below it; each branch is three perks and an Ultimate (the big hex at the end).
--    Lit hexes are ranked, outlined hexes can be bought, dark hexes are still locked.
--  * Right: details for the selected class / skill with the action button.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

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
local Theme = UIKit.Theme
local CLAY = Color3.fromRGB(107, 59, 38)
local GOLD_TEXT = Color3.fromRGB(255, 214, 110)

local SkillsApp = {}
local P = Classes.Progression

local BRANCH_COLORS = { Color3.fromRGB(255, 150, 40), Color3.fromRGB(90, 180, 255), Color3.fromRGB(220, 80, 90) }
local LOCKED = Color3.fromRGB(68, 36, 25)

local roster: ScrollingFrame
local canvas: Frame
local detail: GuiObject
local header: TextLabel
local viewing: string? = nil -- class shown in the tree (defaults to the active class)
local selected: string? = nil -- node id selected in the tree ("" = the class itself)

local function classes()
	return ClientData.Get("Classes") or { Active = "Ranger", Owned = {} }
end

local function fmt(n: number): string
	local s = tostring(math.floor(n))
	return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

local function hexNode(parent: Instance, pos: UDim2, size: number, fillColor: Color3, ringColor: Color3?, ringAlpha: number): (ImageButton, ImageLabel)
	local b = Instance.new("ImageButton")
	b.BackgroundTransparency = 1
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = pos
	b.Size = UDim2.fromOffset(size, size)
	b.Image = Icons.HexFill
	b.ImageColor3 = fillColor
	b.ZIndex = 3
	b.Parent = parent
	if ringColor then
		local ring = Instance.new("ImageLabel")
		ring.BackgroundTransparency = 1
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.5)
		ring.Size = UDim2.fromScale(1.22, 1.22)
		ring.Image = Icons.HexRing
		ring.ImageColor3 = ringColor
		ring.ImageTransparency = ringAlpha
		ring.ZIndex = 2
		ring.Parent = b
	end
	local icon = Instance.new("ImageLabel")
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.47)
	icon.Size = UDim2.fromScale(0.62, 0.62)
	icon.ZIndex = 4
	icon.Parent = b
	return b, icon
end

local function link(parent: Instance, a: Vector2, b: Vector2, color: Color3, lit: boolean)
	local d = b - a
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
	f.Size = UDim2.fromOffset(d.Magnitude, if lit then 8 else 6)
	f.Rotation = math.deg(math.atan2(d.Y, d.X))
	f.BackgroundColor3 = if lit then color else Color3.fromRGB(97, 55, 36)
	f.BackgroundTransparency = 0
	f.BorderSizePixel = 0
	f.ZIndex = 1
	f.Parent = parent
	UIKit.Corner(f, 4)
	UIKit.Stroke(f, UIKit.INK, 2, 0)
end

-- Detail panel ------------------------------------------------------------------------------------

local function clearDetail()
	for _, c in detail:GetChildren() do
		if not c:IsA("UICorner") and not c:IsA("UIStroke") and not c:IsA("UIGradient") then
			c:Destroy()
		end
	end
end

local function detailText(text: string, y: number, size: number, color: Color3?, font: Font?, height: number?): TextLabel
	return UIKit.Label({
		Text = text, TextSize = size, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = color or Theme.Text, FontFace = font or Theme.MonoRegular,
		Position = UDim2.fromOffset(14, y), Size = UDim2.new(1, -28, 0, height or (size + 6)), Parent = detail,
	})
end

local function actionButton(text: string, enabled: boolean, onClick: () -> ())
	-- v141: a big glossy green button (grey when it can't be pressed)
	local b, l = Cartoon.GlossButton({
		Parent = detail,
		Name = "Action",
		Text = text,
		Color = if enabled then Cartoon.GREEN else Color3.fromRGB(128, 114, 106),
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.new(1, -24, 0, 46),
		TextSize = 15,
		ZIndex = 3,
	})
	l.TextWrapped = true
	if enabled then
		b.Activated:Connect(onClick)
	end
end

local function showClassDetail(classId: string)
	clearDetail()
	local def = Classes.List[classId]
	local data = classes()
	local owned = data.Owned[classId]
	Cartoon.Burst(detail, Color3.fromRGB(255, 205, 110), 156, { Position = UDim2.new(0.5, 0, 0, 56), ImageTransparency = 0.55 })
	local emblem = Instance.new("ImageLabel")
	emblem.BackgroundTransparency = 1
	emblem.Position = UDim2.new(0.5, -44, 0, 12)
	emblem.Size = UDim2.fromOffset(88, 88)
	emblem.ZIndex = 2
	emblem.Parent = detail
	Icons.ClassImage(emblem, classId)
	detailText(string.upper(def.Name), 102, 22, GOLD_TEXT, Theme.Title, 28).TextXAlignment = Enum.TextXAlignment.Center
	detailText(string.upper(def.Tier), 131, 12, Color3.fromRGB(230, 210, 190), Theme.Mono).TextXAlignment = Enum.TextXAlignment.Center
	detailText(def.Description, 154, 12, Theme.Text, nil, 70)
	local branches = {}
	for _, br in def.Branches do
		table.insert(branches, br.Name)
	end
	detailText("BRANCHES: " .. table.concat(branches, " · "), 230, 11, Theme.TextDim, nil, 32)
	if owned then
		detailText(`CLASS RANK {owned.Level}  ·  {owned.Points} POINT(S)`, 270, 12, Color3.fromRGB(110, 220, 140))
		local active = data.Active == classId
		actionButton(if active then "ACTIVE CLASS" else "SWITCH TO THIS CLASS", not active, function()
			ShopKit.Invoke("ClassAction" :: any, "SetActive", classId)
		end)
	else
		local price = `{fmt(def.Cost)} CR` .. (if def.FossilCost then ` + {def.FossilCost} SHARDS` else "")
		local lockedAt = ShopKit.LockedUntil(classId) -- v138 Explorer Level gates
		if lockedAt then
			ShopKit.LockVeil(emblem, lockedAt, 3)
			detailText(`Opens at Explorer Level {lockedAt}. Then: {price}.`, 270, 12, Color3.fromRGB(255, 205, 70), nil, 34)
			actionButton(`UNLOCKS AT LEVEL {lockedAt}`, false, function() end)
		else
			detailText("Not owned yet.", 270, 12, Theme.TextDim)
			actionButton("UNLOCK  " .. price, true, function()
				ShopKit.Invoke("ClassAction" :: any, "BuyClass", classId)
			end)
		end
	end
end

local function showNodeDetail(classId: string, branchIndex: number, nodeIndex: number)
	clearDetail()
	local def = Classes.List[classId]
	local branch = def.Branches[branchIndex]
	local nd = branch.Nodes[nodeIndex]
	local data = classes()
	local entry = data.Owned[classId]
	local rank = entry and entry.Nodes[nd.Id] or 0
	local spent = 0
	if entry then
		for _, n in branch.Nodes do
			spent += entry.Nodes[n.Id] or 0
		end
	end
	local gate = P.BranchGates[nodeIndex]
	local unlocked = entry ~= nil and spent >= gate
	local color = BRANCH_COLORS[branchIndex]
	local _, icon = hexNode(detail, UDim2.new(0.5, 0, 0, 56), 84, if rank > 0 then color else LOCKED, color, if rank > 0 then 0 else 0.5)
	Icons.SkillImage(icon, if nd.Ultimate then "Ultimate" else nd.Stat)
	detailText((if nd.Ultimate then "ULTIMATE · " else "") .. string.upper(branch.Name), 106, 11, color).TextXAlignment = Enum.TextXAlignment.Center
	detailText(string.upper(nd.Name), 122, 19, Color3.new(1, 1, 1), Theme.Title, 44).TextXAlignment = Enum.TextXAlignment.Center
	detailText(`RANK {rank} / {nd.MaxRank}`, 168, 12, if rank >= nd.MaxRank then Color3.fromRGB(110, 220, 140) else Theme.TextDim).TextXAlignment = Enum.TextXAlignment.Center
	detailText(nd.Description, 192, 12, Theme.Text, nil, 80)
	if nd.Ultimate then
		detailText(`Cooldown {nd.Cooldown} s · activate with F`, 276, 11, Theme.TextDim)
	end
	if not entry then
		detailText("Unlock this class first.", 296, 11, Theme.Danger)
		actionButton("CLASS LOCKED", false, function() end)
		return
	end
	if data.Active ~= classId then
		actionButton("SWITCH TO THIS CLASS FIRST", true, function()
			ShopKit.Invoke("ClassAction" :: any, "SetActive", classId)
		end)
		return
	end
	if not unlocked then
		detailText(`Needs {gate} points in {branch.Name} (have {spent}).`, 296, 11, Theme.Danger, nil, 30)
		actionButton("LOCKED", false, function() end)
	elseif nd.Ultimate and rank > 0 then
		local equipped = entry.Ult == nd.Id
		actionButton(if equipped then "EQUIPPED ON F" else "EQUIP ULTIMATE", not equipped, function()
			ShopKit.Invoke("ClassAction" :: any, "EquipUlt", nd.Id)
		end)
	elseif rank >= nd.MaxRank then
		actionButton("MAXED", false, function() end)
	else
		actionButton(`UPGRADE  (1 POINT · {entry.Points} LEFT)`, entry.Points > 0, function()
			ShopKit.Invoke("ClassAction" :: any, "SpendPoint", nd.Id)
		end)
	end
end

-- Roster ------------------------------------------------------------------------------------------

local function renderRoster()
	for _, c in roster:GetChildren() do
		if c:IsA("GuiButton") then
			c:Destroy()
		end
	end
	local data = classes()
	for i, id in Classes.Order do
		local owned = data.Owned[id] ~= nil
		-- v141: each class is a glossy chip; the one you're looking at is gold
		local isView = id == (viewing or data.Active)
		local b = Cartoon.Card(roster, if isView then Color3.fromRGB(255, 190, 60) elseif owned then CLAY else Color3.fromRGB(82, 50, 36), {
			Name = id,
			LayoutOrder = i,
			Size = UDim2.fromOffset(58, 58),
			SliceScale = 0.26,
		}, true) :: any
		Cartoon.Bouncy(b, 1.08, 0.94)
		local em = Instance.new("ImageLabel")
		em.BackgroundTransparency = 1
		em.AnchorPoint = Vector2.new(0.5, 0.5)
		em.Position = UDim2.fromScale(0.5, 0.5)
		em.Size = UDim2.fromScale(0.84, 0.84)
		em.Parent = b
		Icons.ClassImage(em, id)
		em.ImageTransparency = if owned then 0 else 0.55
		if not owned then
			Cartoon.Icon(b, "Lock", 20, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 2, 1, 2), ZIndex = 3 })
		end
		if data.Active == id then
			local tag = Cartoon.Card(b, Cartoon.GREEN, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 7), Size = UDim2.fromOffset(52, 17), SliceScale = 0.12, ZIndex = 3 })
			Cartoon.Text(tag, "ACTIVE", 10, { TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 4 })
		end
		b.Activated:Connect(function()
			viewing = id
			selected = ""
			renderRoster()
			SkillsApp.RenderTree()
		end)
	end
end

-- Tree --------------------------------------------------------------------------------------------

function SkillsApp.RenderTree()
	local oldBoard = canvas:FindFirstChild("Board")
	if oldBoard then
		oldBoard:Destroy()
	end
	local data = classes()
	local classId = viewing or data.Active
	local def = Classes.List[classId]
	local entry = data.Owned[classId]
	header.Text = if entry
		then `{string.upper(def.Name)}  ·  LEVEL {entry.Level}  ·  {entry.Points} SKILL POINT{if entry.Points == 1 then "" else "S"}`
		else `{string.upper(def.Name)}  ·  NOT UNLOCKED`
	-- The tree is drawn on a fixed-size board that is centred in the canvas and scaled to fit it.
	-- (canvas.AbsoluteSize already includes the tablet's UIScale, so laying nodes out in it
	-- directly pushed the tree off-centre and out of the clipped area, where nothing could be
	-- clicked.)
	local BW, BH = 540, 470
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
	fit.Scale = math.clamp(math.min((logical.X - 12) / BW, (logical.Y - 8) / BH), 0.3, 1.4)
	fit.Parent = board
	local W = BW
	local cx = W / 2
	local top = Vector2.new(cx, 46)
	-- class emblem
	local emblem = Instance.new("ImageButton")
	emblem.BackgroundTransparency = 1
	emblem.AnchorPoint = Vector2.new(0.5, 0.5)
	emblem.Position = UDim2.fromOffset(top.X, top.Y)
	emblem.Size = UDim2.fromOffset(84, 84)
	emblem.ZIndex = 3
	emblem.Parent = board
	Icons.ClassImage(emblem, classId)
	emblem.Activated:Connect(function()
		selected = ""
		showClassDetail(classId)
	end)
	-- branches fan out: left, middle, right; each node steps down and outward like a honeycomb
	local spread = math.min(150, W * 0.3)
	for b, branch in def.Branches do
		local color = BRANCH_COLORS[b]
		local dir = b - 2 -- -1, 0, 1
		local spent = 0
		if entry then
			for _, nd in branch.Nodes do
				spent += entry.Nodes[nd.Id] or 0
			end
		end
		local prev = top
		local prevLit = entry ~= nil
		Cartoon.Text(board, string.upper(branch.Name), 14, { TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.25), TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(cx + dir * spread, 442), Size = UDim2.fromOffset(160, 18) })
		for n, nd in branch.Nodes do
			local rank = entry and entry.Nodes[nd.Id] or 0
			local unlocked = entry ~= nil and spent >= P.BranchGates[n]
			local x = cx + dir * (spread * (0.45 + n * 0.17)) + (if n % 2 == 0 then dir * -12 else 0)
			local y = 46 + n * 84
			local pos = Vector2.new(x, y)
			link(board, prev, pos, color, rank > 0 and prevLit)
			local size = if nd.Ultimate then 76 else 60
			local fill = if rank > 0 then color:Lerp(Color3.new(0, 0, 0), 0.15) elseif unlocked then color:Lerp(Color3.new(0, 0, 0), 0.65) else LOCKED
			local node, icon = hexNode(board, UDim2.fromOffset(x, y), size, fill, color, if rank > 0 then 0 elseif unlocked then 0.35 else 0.85)
			Icons.SkillImage(icon, if nd.Ultimate then "Ultimate" else nd.Stat)
			icon.ImageTransparency = if unlocked or rank > 0 then 0 else 0.6
			if selected == nd.Id then
				local sel = Instance.new("UIScale")
				sel.Scale = 1.12
				sel.Parent = node
			end
			-- rank pips
			local pips = Instance.new("Frame")
			pips.BackgroundTransparency = 1
			pips.AnchorPoint = Vector2.new(0.5, 0)
			pips.Position = UDim2.new(0.5, 0, 1, -2)
			pips.Size = UDim2.fromOffset(nd.MaxRank * 12, 9)
			pips.ZIndex = 5
			pips.Parent = node
			local pl = Instance.new("UIListLayout")
			pl.FillDirection = Enum.FillDirection.Horizontal
			pl.HorizontalAlignment = Enum.HorizontalAlignment.Center
			pl.Padding = UDim.new(0, 3)
			pl.Parent = pips
			for r = 1, nd.MaxRank do
				local dot = Instance.new("Frame")
				dot.Size = UDim2.fromOffset(9, 9)
				dot.BackgroundColor3 = if r <= rank then color:Lerp(Color3.new(1, 1, 1), 0.2) else Color3.fromRGB(103, 55, 37)
				dot.BorderSizePixel = 0
				dot.ZIndex = 5
				dot.Parent = pips
				UIKit.Corner(dot, 5)
				UIKit.Stroke(dot, UIKit.INK, 2, 0)
			end
			if nd.Ultimate and entry and entry.Ult == nd.Id then
				local fTag = Cartoon.Text(node, "F", 14, { BackgroundTransparency = 0, BackgroundColor3 = Cartoon.GREEN,
					TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 3, 0, -3), Size = UDim2.fromOffset(21, 21), ZIndex = 6 })
				UIKit.Corner(fTag, 7)
				UIKit.Stroke(fTag, UIKit.INK, 2, 0)
			end
			node.Activated:Connect(function()
				selected = nd.Id
				SkillsApp.RenderTree()
				showNodeDetail(classId, b, n)
			end)
			-- gentle pulse on hexes you can afford right now
			if unlocked and rank < nd.MaxRank and entry and entry.Points > 0 and data.Active == classId and not (nd.Ultimate and rank > 0) then
				local ring = node:FindFirstChildOfClass("ImageLabel")
				if ring and ring.Image == Icons.HexRing then
					TweenService:Create(ring, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { ImageTransparency = 0 }):Play()
				end
			end
			prev = pos
			prevLit = rank > 0
		end
	end
	if selected == nil or selected == "" then
		showClassDetail(classId)
	end
end

function SkillsApp.Build(app: Frame)
	-- v142: two pages behind two tabs. CLASSES (UI.ClassPicker: you on a stand, spinning into each
	-- class's gear, with its perks) opens first; SKILL TREE is the tree below.
	local classPage = Instance.new("Frame")
	classPage.Name = "ClassesPage"
	classPage.BackgroundTransparency = 1
	classPage.Size = UDim2.fromScale(1, 1)
	classPage.Parent = app
	local container = Instance.new("Frame")
	container.Name = "TreePage"
	container.BackgroundTransparency = 1
	container.Position = UDim2.fromOffset(0, 8)
	container.Size = UDim2.new(1, 0, 1, -8)
	container.Visible = false
	container.Parent = app
	local function show(tab: string)
		classPage.Visible = tab == "ClassPick"
		container.Visible = tab == "SkillTree"
		if tab == "SkillTree" then
			ClassPicker.Hide()
			renderRoster()
			SkillsApp.RenderTree()
		else
			ClassPicker.Show()
		end
	end
	local tabs, selectTab = Cartoon.TabRow(app, { { "ClassPick", "CLASSES" }, { "SkillTree", "SKILL TREE" } }, show, {
		Position = UDim2.fromOffset(8, 4),
		Size = UDim2.fromOffset(250, 38),
		Width = 120,
		Height = 36,
	})
	tabs.ZIndex = 5
	-- the tab names shrink to fit on phones (the tablet is scaled down there)
	for _, d in tabs:GetDescendants() do
		if d:IsA("TextLabel") and (d.Text == "CLASSES" or d.Text == "SKILL TREE") then
			d.TextScaled = true
			d.TextWrapped = false
			local cap = Instance.new("UITextSizeConstraint")
			cap.MaxTextSize = 13
			cap.Parent = d
		end
	end
	SkillsApp.SelectTab = selectTab
	ClassPicker.Build(classPage, function(classId: string)
		viewing = classId
		selected = ""
		selectTab("SkillTree")
	end)

	header = Cartoon.Text(container, "", 14, { TextColor3 = Color3.fromRGB(255, 236, 205), Position = UDim2.fromOffset(88, 36), Size = UDim2.new(1, -340, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd })

	roster = Instance.new("ScrollingFrame")
	roster.BackgroundTransparency = 1
	roster.BorderSizePixel = 0
	roster.Position = UDim2.fromOffset(10, 38)
	roster.Size = UDim2.new(0, 70, 1, -46)
	roster.ScrollBarThickness = 4
	roster.ScrollBarImageColor3 = Color3.fromRGB(255, 205, 80)
	roster.AutomaticCanvasSize = Enum.AutomaticSize.Y
	roster.CanvasSize = UDim2.new()
	roster.Parent = container
	local rl = Instance.new("UIListLayout")
	rl.Padding = UDim.new(0, 6)
	rl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rl.SortOrder = Enum.SortOrder.LayoutOrder
	rl.Parent = roster
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.Parent = roster

	-- v141: the tree sits on a dark rounded board with a soft warm glow; details on a glossy clay card
	canvas = Instance.new("Frame")
	canvas.BackgroundColor3 = Color3.fromRGB(34, 25, 22)
	canvas.BackgroundTransparency = 0
	canvas.ClipsDescendants = true
	canvas.Position = UDim2.fromOffset(86, 58)
	canvas.Size = UDim2.new(1, -320, 1, -66)
	canvas.Parent = container
	UIKit.Corner(canvas, 14)
	UIKit.Stroke(canvas, UIKit.INK, 2.5, 0)
	Cartoon.Glow(canvas, Color3.fromRGB(255, 185, 110), 400, { Name = "Backdrop", ImageTransparency = 0.8, Size = UDim2.fromScale(1.15, 1.15) })

	detail = Cartoon.Card(container, CLAY, { Name = "Detail", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), Size = UDim2.new(0, 220, 1, -18), SliceScale = 0.32 })

	local respec = Cartoon.GlossButton({
		Parent = container,
		Name = "Respec",
		Text = `RESPEC {fmt(P.RespecCost)} CR`,
		Color = Color3.fromRGB(150, 110, 230),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -238, 0, 28),
		Size = UDim2.fromOffset(136, 28),
		TextSize = 12,
	})
	respec.Activated:Connect(function()
		ShopKit.Invoke("ClassAction" :: any, "Respec", "")
	end)

	renderRoster()
	task.defer(SkillsApp.RenderTree)
	canvas:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		SkillsApp.RenderTree()
	end)
	ClientData.Changed:Connect(function(key)
		if key == "Classes" then
			renderRoster()
			SkillsApp.RenderTree()
			-- keep the open detail in sync
			if selected and selected ~= "" then
				local classId = viewing or classes().Active
				for b, branch in Classes.List[classId].Branches do
					for n, nd in branch.Nodes do
						if nd.Id == selected then
							showNodeDetail(classId, b, n)
						end
					end
				end
			end
		end
	end)
end

function SkillsApp.OnOpen()
	viewing = nil
	selected = ""
	if SkillsApp.SelectTab then
		SkillsApp.SelectTab("ClassPick")
	elseif canvas then
		renderRoster()
		SkillsApp.RenderTree()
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
}
