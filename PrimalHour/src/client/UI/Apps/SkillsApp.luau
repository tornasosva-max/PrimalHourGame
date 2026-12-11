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
local Theme = UIKit.Theme

local SkillsApp = {}
local P = Classes.Progression

local BRANCH_COLORS = { Color3.fromRGB(255, 150, 40), Color3.fromRGB(90, 180, 255), Color3.fromRGB(220, 80, 90) }
local LOCKED = Color3.fromRGB(38, 40, 36)

local roster: ScrollingFrame
local canvas: Frame
local detail: Frame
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
	f.Size = UDim2.fromOffset(d.Magnitude, if lit then 4 else 2)
	f.Rotation = math.deg(math.atan2(d.Y, d.X))
	f.BackgroundColor3 = if lit then color else Color3.fromRGB(70, 72, 66)
	f.BackgroundTransparency = if lit then 0 else 0.3
	f.BorderSizePixel = 0
	f.ZIndex = 1
	f.Parent = parent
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
	local b = Instance.new("TextButton")
	b.Text = text
	b.FontFace = Theme.Mono
	b.TextSize = 13
	b.TextWrapped = true
	b.AutoButtonColor = enabled
	b.BackgroundColor3 = if enabled then Theme.Accent else Color3.fromRGB(60, 62, 56)
	b.TextColor3 = if enabled then Theme.Panel else Theme.TextDim
	b.AnchorPoint = Vector2.new(0.5, 1)
	b.Position = UDim2.new(0.5, 0, 1, -14)
	b.Size = UDim2.new(1, -28, 0, 38)
	b.Parent = detail
	UIKit.Corner(b, 6)
	if enabled then
		b.Activated:Connect(onClick)
	end
end

local function showClassDetail(classId: string)
	clearDetail()
	local def = Classes.List[classId]
	local data = classes()
	local owned = data.Owned[classId]
	local emblem = Instance.new("ImageLabel")
	emblem.BackgroundTransparency = 1
	emblem.Position = UDim2.new(0.5, -44, 0, 12)
	emblem.Size = UDim2.fromOffset(88, 88)
	emblem.Parent = detail
	Icons.ClassImage(emblem, classId)
	detailText(string.upper(def.Name), 106, 18, Theme.Accent, Theme.Display).TextXAlignment = Enum.TextXAlignment.Center
	detailText(string.upper(def.Tier), 130, 11, Theme.TextDim).TextXAlignment = Enum.TextXAlignment.Center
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
	detailText(string.upper(nd.Name), 124, 17, Theme.Text, Theme.Display, 40).TextXAlignment = Enum.TextXAlignment.Center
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
		local b = Instance.new("ImageButton")
		b.LayoutOrder = i
		b.Size = UDim2.fromOffset(56, 56)
		b.BackgroundTransparency = 1
		b.Parent = roster
		Icons.ClassImage(b, id)
		b.ImageTransparency = if owned then 0 else 0.55
		if id == (viewing or data.Active) then
			local ring = Instance.new("ImageLabel")
			ring.BackgroundTransparency = 1
			ring.AnchorPoint = Vector2.new(0.5, 0.5)
			ring.Position = UDim2.fromScale(0.5, 0.5)
			ring.Size = UDim2.fromScale(1.2, 1.2)
			ring.Image = Icons.HexRing
			ring.ImageColor3 = Theme.Accent
			ring.Rotation = 90
			ring.Parent = b
		end
		if data.Active == id then
			UIKit.Label({ Text = "ACTIVE", TextSize = 8, FontFace = Theme.Mono, TextColor3 = Color3.fromRGB(110, 220, 140), TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.3, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 2), Size = UDim2.new(1, 0, 0, 10), Parent = b })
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
	canvas:ClearAllChildren()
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
		UIKit.Label({ Text = string.upper(branch.Name), TextSize = 11, FontFace = Theme.Mono, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(cx + dir * spread, 444), Size = UDim2.fromOffset(150, 14), Parent = board })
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
			pips.Size = UDim2.fromOffset(nd.MaxRank * 10, 6)
			pips.ZIndex = 5
			pips.Parent = node
			local pl = Instance.new("UIListLayout")
			pl.FillDirection = Enum.FillDirection.Horizontal
			pl.HorizontalAlignment = Enum.HorizontalAlignment.Center
			pl.Padding = UDim.new(0, 3)
			pl.Parent = pips
			for r = 1, nd.MaxRank do
				local dot = Instance.new("Frame")
				dot.Size = UDim2.fromOffset(7, 5)
				dot.BackgroundColor3 = if r <= rank then color else Color3.fromRGB(60, 62, 56)
				dot.BorderSizePixel = 0
				dot.ZIndex = 5
				dot.Parent = pips
			end
			if nd.Ultimate and entry and entry.Ult == nd.Id then
				UIKit.Label({ Text = "F", TextSize = 12, FontFace = Theme.Mono, TextColor3 = Theme.Panel, BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(110, 220, 140),
					TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(16, 16), ZIndex = 6, Parent = node })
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

function SkillsApp.Build(container: Frame)
	UIKit.Label({ Text = "CLASSES & SKILLS", FontFace = Theme.Display, TextSize = 20, TextColor3 = Theme.Accent, Position = UDim2.fromOffset(14, 8), Size = UDim2.new(0.5, 0, 0, 24), Parent = container })
	header = UIKit.Label({ Text = "", TextSize = 12, TextColor3 = Theme.Text, Position = UDim2.fromOffset(86, 36), Size = UDim2.new(1, -330, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd, Parent = container })

	roster = Instance.new("ScrollingFrame")
	roster.BackgroundTransparency = 1
	roster.BorderSizePixel = 0
	roster.Position = UDim2.fromOffset(10, 38)
	roster.Size = UDim2.new(0, 70, 1, -46)
	roster.ScrollBarThickness = 3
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

	canvas = Instance.new("Frame")
	canvas.BackgroundColor3 = Color3.fromRGB(16, 18, 15)
	canvas.BackgroundTransparency = 0.2
	canvas.ClipsDescendants = true
	canvas.Position = UDim2.fromOffset(86, 58)
	canvas.Size = UDim2.new(1, -320, 1, -66)
	canvas.Parent = container
	UIKit.Corner(canvas, 8)

	detail = UIKit.Panel({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), Size = UDim2.new(0, 220, 1, -18), Parent = container })
	UIKit.Stroke(detail, Theme.Accent, 1.2, 0.4)

	local respec = Instance.new("TextButton")
	respec.Text = `RESPEC {fmt(P.RespecCost)} CR`
	respec.FontFace = Theme.Mono
	respec.TextSize = 10
	respec.BackgroundColor3 = Theme.PanelLight
	respec.TextColor3 = Theme.Text
	respec.AnchorPoint = Vector2.new(1, 0)
	respec.Position = UDim2.new(1, -238, 0, 32)
	respec.Size = UDim2.fromOffset(110, 22)
	respec.Parent = container
	UIKit.Corner(respec, 5)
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
	if canvas then
		renderRoster()
		SkillsApp.RenderTree()
	end
end

return {
	Id = "Skills",
	Title = "Skills",
	Order = 6,
	Build = SkillsApp.Build,
	OnOpen = SkillsApp.OnOpen,
}
