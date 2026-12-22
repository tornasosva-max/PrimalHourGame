-- ClassPicker (v142): the CLASSES page of the tablet's Classes app (Apps/SkillsApp; its other page is
-- the skill tree).
--  * left: your Credits / Shards and a grid of class cards (emblem, tier tag, price or EQUIPPED)
--  * middle: the class name and a short tagline, then YOU standing on a stand. Picking a class spins
--    you round and swaps your hat / armband / hip item for that class's gear (Shared.Modules.ClassGear,
--    the same gear your character wears in the game). Drag to turn yourself. The stand's rim takes the
--    class colour. Under it: EQUIP / UNLOCK / NEED X MORE (which opens the Credits offer).
--  * right: PERKS - what the class does in three short lines, its three Ultimates, and a button to its
--    skill tree.
-- Phones: one ViewportFrame that only redraws while you spin or drag; the copy of you is made when the
-- page opens and dropped when the tablet closes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Classes = require(Shared.Config.Classes)
local Icons = require(Shared.Config.Icons)
local ClassGear = require(Shared.Modules.ClassGear)

local UI = script.Parent
local ClientData = require(UI.Parent.Controllers.ClientData)
local UIKit = require(UI.UIKit)
local ShopKit = require(UI.ShopKit)
local Cartoon = require(UI.Cartoon)
local ViewportInk = require(UI.ViewportInk)

local ClassPicker = {}
local player = Players.LocalPlayer

local CLAY = Color3.fromRGB(107, 59, 38)
local DARK = Color3.fromRGB(62, 35, 24)
local ROW = Color3.fromRGB(84, 46, 31)
local OFF = Color3.fromRGB(128, 114, 106)
local TIER_COLORS = {
	Starter = Color3.fromRGB(40, 155, 175),
	Specialist = Color3.fromRGB(165, 80, 215),
	Elite = Color3.fromRGB(225, 70, 50),
}
local BASE_YAW = math.rad(-20)
local SPIN_TIME = 0.85

local page: Frame
local grid: ScrollingFrame
local creditsLabel: TextLabel
local shardsLabel: TextLabel
local nameLabel: TextLabel
local tagLabel: TextLabel
local underline: Frame
local stageBurst: ImageLabel
local vp: ViewportFrame
local world: WorldModel
local rim: BasePart
local actionHolder: Frame
local perkBody: Frame
local dummy: Model? = nil
local footY = 3
local yaw = BASE_YAW
local spinConn: RBXScriptConnection? = nil
local spinStart = 0
local viewing: string = Classes.Default
local openTree: (string) -> () = function() end
local dirty = false

local function classes()
	return ClientData.Get("Classes") or { Active = Classes.Default, Owned = {} }
end

local function fmt(n: number): string
	local s = tostring(math.floor(n))
	return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

local function short(n: number): string
	if n >= 1000 then
		local k = n / 1000
		return (if k == math.floor(k) then tostring(math.floor(k)) else string.format("%.1f", k)) .. "K"
	end
	return tostring(n)
end

local function money(kind: string): number
	return player:GetAttribute(kind) or 0
end

-- "Active" | "Owned" | "Level" (opens at an Explorer Level) | "Buy" | "Short" (can't afford yet)
local function statusOf(id: string): (string, number?)
	local data = classes()
	if data.Active == id then
		return "Active"
	end
	if data.Owned[id] then
		return "Owned"
	end
	local lockedAt = ShopKit.LockedUntil(id)
	if lockedAt then
		return "Level", lockedAt
	end
	local def = Classes.List[id]
	if money("Credits") < def.Cost or money("FossilShards") < (def.FossilCost or 0) then
		return "Short"
	end
	return "Buy"
end

local function onScreen(): boolean
	local node: Instance? = page
	while node do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		end
		if node:IsA("ScreenGui") then
			return node.Enabled
		end
		node = node.Parent
	end
	return false
end

-- The copy of you on the stand -----------------------------------------------------------------

local BODY = {
	HumanoidRootPart = true, Head = true, UpperTorso = true, LowerTorso = true,
	LeftUpperArm = true, LeftLowerArm = true, LeftHand = true, RightUpperArm = true, RightLowerArm = true, RightHand = true,
	LeftUpperLeg = true, LeftLowerLeg = true, LeftFoot = true, RightUpperLeg = true, RightLowerLeg = true, RightFoot = true,
	Torso = true, ["Left Arm"] = true, ["Right Arm"] = true, ["Left Leg"] = true, ["Right Leg"] = true,
}
local KEEP_MODELS = { PH_Backpack = true, ArmorPlate = true, PH_ClassGear = true }
local DROP = { "LuaSourceContainer", "Sound", "ParticleEmitter", "Light", "BillboardGui", "SurfaceGui", "ProximityPrompt",
	"Trail", "Beam", "Highlight", "Fire", "Smoke", "Sparkles", "ForceField", "Tool", "ClickDetector" }

local function cloneMe(): Model?
	local copy: Model? = nil
	local char = player.Character
	if char and char:FindFirstChild("HumanoidRootPart") and char:FindFirstChildOfClass("Humanoid") then
		local was = char.Archivable
		char.Archivable = true
		local ok, c = pcall(char.Clone, char)
		char.Archivable = was
		if ok and c then
			copy = c
		end
	end
	if not copy then
		local ok, c = pcall(function()
			return Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
		end)
		if ok and c then
			copy = c
		end
	end
	if not copy then
		return nil
	end
	for _, d in copy:GetChildren() do
		if (d:IsA("BasePart") and not BODY[d.Name]) or (d:IsA("Model") and not KEEP_MODELS[d.Name]) then
			d:Destroy()
		end
	end
	for _, d in copy:GetDescendants() do
		local drop = false
		for _, class in DROP do
			if d:IsA(class) then
				drop = true
				break
			end
		end
		if drop then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = false
			d.LocalTransparencyModifier = 0
		end
	end
	local hum = copy:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	local root = copy:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.Anchored = true
		root.Transparency = 1
		copy.PrimaryPart = root
	end
	copy.Name = "Me"
	return copy
end

-- v151: the black cartoon outline round the class gear (Highlights don't draw in ViewportFrames, so
-- ViewportInk puts a black copy behind it that turns with it)
local gearInk: { Model } = {}
local function gearModel(): Model?
	local g = dummy and dummy:FindFirstChild("PH_ClassGear")
	return if g and g:IsA("Model") and g.PrimaryPart then g else nil
end
local function clearInk()
	for _, c in gearInk do
		c:Destroy()
	end
	gearInk = {}
end
local function inkGear()
	clearInk()
	local g = gearModel()
	if g and vp then
		gearInk = ViewportInk.Add(vp, g, 2)
	end
end

local function place(a: number)
	if dummy then
		dummy:PivotTo(CFrame.new(0, footY, 0) * CFrame.Angles(0, a, 0))
		local g = gearModel()
		if g and #gearInk > 0 then
			ViewportInk.Sync(g, gearInk)
		end
	end
end

local function makeDummy()
	clearInk()
	if dummy then
		dummy:Destroy()
		dummy = nil
	end
	local m = cloneMe()
	if not m then
		return
	end
	local hum = m:FindFirstChildOfClass("Humanoid")
	local root = m.PrimaryPart
	footY = if hum and root and hum.RigType == Enum.HumanoidRigType.R15 then hum.HipHeight + root.Size.Y / 2 else 3
	m.Parent = world
	dummy = m
	place(yaw)
end

-- one full turn, fast then settling (only runs while spinning)
local function spin()
	spinStart = os.clock()
	if spinConn then
		return
	end
	spinConn = RunService.RenderStepped:Connect(function()
		local t = math.min(1, (os.clock() - spinStart) / SPIN_TIME)
		local e = 1 - (1 - t) ^ 3
		place(yaw - (1 - e) * math.pi * 2)
		if t >= 1 and spinConn then
			spinConn:Disconnect()
			spinConn = nil
		end
	end)
end

-- Cards ------------------------------------------------------------------------------------------

local function pill(parent: Instance, text: string, color: Color3, props: { [string]: any }): ImageLabel
	local w = #text * 7 + 16
	local p = Cartoon.Card(parent, color, { Size = UDim2.fromOffset(w, 20), SliceScale = 0.14, ZIndex = 4 })
	for k, v in props do
		(p :: any)[k] = v
	end
	local l = Cartoon.Text(p, text, 11, { TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -6, 1, -4), TextScaled = true, ZIndex = p.ZIndex + 1 })
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 11
	cap.Parent = l
	return p
end

local function statusLine(parent: Instance, id: string, size: number)
	local def = Classes.List[id]
	local st, lvl = statusOf(id)
	local row = Instance.new("Frame")
	row.Name = "Status"
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromOffset(8, 104)
	row.Size = UDim2.new(1, -16, 0, 22)
	row.Parent = parent
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 3)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = row
	local function txt(t: string, color: Color3, order: number)
		local l = Cartoon.Text(row, t, size, { TextColor3 = color, Size = UDim2.fromOffset(0, 20), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = order })
		return l
	end
	local function icon(name: string, order: number)
		Cartoon.Icon(row, name, 18, { LayoutOrder = order })
	end
	if st == "Active" then
		icon("Check", 1)
		txt("EQUIPPED", Color3.fromRGB(125, 235, 120), 2)
	elseif st == "Owned" then
		txt("OWNED", Color3.fromRGB(150, 205, 255), 1)
	elseif st == "Level" then
		icon("Lock", 1)
		txt(`LEVEL {lvl}`, Color3.fromRGB(255, 205, 70), 2)
	else
		local can = money("Credits") >= def.Cost
		icon("Coin", 1)
		txt(short(def.Cost), if can then Color3.fromRGB(255, 214, 90) else Color3.fromRGB(255, 110, 100), 2)
		if def.FossilCost then
			icon("Shard", 3)
			txt(tostring(def.FossilCost), if money("FossilShards") >= def.FossilCost then Color3.fromRGB(255, 214, 90) else Color3.fromRGB(255, 110, 100), 4)
		end
	end
end

local select: (string, boolean?) -> ()

local function renderGrid()
	for _, c in grid:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	for i, id in Classes.Order do
		local def = Classes.List[id]
		local st = statusOf(id)
		local isView = id == viewing
		local base = if isView then Color3.fromRGB(255, 190, 60) elseif st == "Active" then Color3.fromRGB(78, 118, 70) else CLAY
		local card = Cartoon.Card(grid, base, { Name = id, LayoutOrder = i, SliceScale = 0.28 }, true) :: any
		Cartoon.Bouncy(card, 1.04, 0.95)
		local art = Instance.new("Frame")
		art.Name = "Art"
		art.BackgroundColor3 = Color3.new(1, 1, 1)
		art.Position = UDim2.fromOffset(7, 7)
		art.Size = UDim2.new(1, -14, 0, 72)
		art.ClipsDescendants = true
		art.Parent = card
		UIKit.Corner(art, 10)
		UIKit.Stroke(art, Cartoon.INK, 2, 0)
		local grad = Instance.new("UIGradient")
		grad.Color = ColorSequence.new(def.Color:Lerp(Color3.new(1, 1, 1), 0.15), def.Color:Lerp(Color3.new(0, 0, 0), 0.55))
		grad.Rotation = 90
		grad.Parent = art
		Cartoon.Burst(art, Cartoon.Lighten(def.Color, 0.5), 140, { ImageTransparency = 0.6 })
		local em = Instance.new("ImageLabel")
		em.BackgroundTransparency = 1
		em.AnchorPoint = Vector2.new(0.5, 0.5)
		em.Position = UDim2.fromScale(0.5, 0.5)
		em.Size = UDim2.fromOffset(64, 64)
		em.ZIndex = 2
		em.Parent = art
		Icons.ClassImage(em, id)
		if st == "Level" then
			em.ImageTransparency = 0.45
		end
		pill(art, string.upper(def.Tier), TIER_COLORS[def.Tier] or OFF, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -3, 1, -3) })
		local name = Cartoon.Text(card, string.upper(def.Name), 13, { Position = UDim2.fromOffset(8, 83), Size = UDim2.new(1, -16, 0, 17), TextScaled = true })
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = 13
		cap.Parent = name
		statusLine(card, id, 13)
		card.Activated:Connect(function()
			select(id)
		end)
	end
end

-- Action button ----------------------------------------------------------------------------------

local function buy(id: string)
	local res = ShopKit.Invoke("ClassAction" :: any, "BuyClass", id)
	-- a new class goes straight on while you're at the outpost
	if res and res.Ok and player:GetAttribute("InMainBase") == true then
		ShopKit.Invoke("ClassAction" :: any, "SetActive", id)
	end
end

local function refreshAction()
	actionHolder:ClearAllChildren()
	local id = viewing
	local def = Classes.List[id]
	local st, lvl = statusOf(id)
	local text, color, icon = "EQUIPPED", OFF, nil :: string?
	local onClick: (() -> ())? = nil
	if st == "Owned" then
		text, color = "EQUIP", Cartoon.GREEN
		onClick = function()
			ShopKit.Invoke("ClassAction" :: any, "SetActive", id)
		end
	elseif st == "Level" then
		text, icon = `OPENS AT LEVEL {lvl}`, "Lock"
	elseif st == "Buy" then
		text = `UNLOCK  {fmt(def.Cost)}` .. (if def.FossilCost then ` + {def.FossilCost} SHARDS` else "")
		color, icon = Cartoon.GOLD, "Coin"
		onClick = function()
			buy(id)
		end
	elseif st == "Short" then
		local need = def.Cost - money("Credits")
		if need > 0 then
			text, icon = `NEED {fmt(need)} MORE`, "Coin"
		else
			text = `NEED {(def.FossilCost or 0) - money("FossilShards")} MORE SHARDS`
		end
		color = Color3.fromRGB(245, 135, 40)
		onClick = function()
			buy(id) -- the server answers with what's missing and the Credits offer pops up
		end
	end
	local b = Cartoon.GlossButton({
		Parent = actionHolder,
		Name = "Action",
		Text = text,
		Color = color,
		Icon = icon,
		IconSize = 34,
		Size = UDim2.fromScale(1, 1),
		TextSize = 22,
	})
	if onClick then
		b.Activated:Connect(onClick)
		if st == "Buy" or st == "Short" then
			Cartoon.Shine(b, 2.6, 18)
		end
	end
end

-- Perks panel ------------------------------------------------------------------------------------

local function renderPerks()
	perkBody:ClearAllChildren()
	local id = viewing
	local def = Classes.List[id]
	local st, lvl = statusOf(id)
	-- emblem
	local well = Instance.new("Frame")
	well.BackgroundColor3 = DARK
	well.Position = UDim2.fromOffset(14, 38)
	well.Size = UDim2.fromOffset(78, 78)
	well.ClipsDescendants = true
	well.Parent = perkBody
	UIKit.Corner(well, 12)
	UIKit.Stroke(well, Cartoon.INK, 2.5, 0)
	Cartoon.Burst(well, def.Color, 130, { ImageTransparency = 0.45 })
	local em = Instance.new("ImageLabel")
	em.BackgroundTransparency = 1
	em.AnchorPoint = Vector2.new(0.5, 0.5)
	em.Position = UDim2.fromScale(0.5, 0.5)
	em.Size = UDim2.fromOffset(70, 70)
	em.ZIndex = 2
	em.Parent = well
	Icons.ClassImage(em, id)
	-- status + tier
	local stText, stColor = "LOCKED", Color3.fromRGB(255, 95, 90)
	if st == "Active" then
		stText, stColor = "EQUIPPED", Color3.fromRGB(125, 235, 120)
	elseif st == "Owned" then
		stText, stColor = "OWNED", Color3.fromRGB(150, 205, 255)
	elseif st == "Level" then
		stText, stColor = `LEVEL {lvl}`, Color3.fromRGB(255, 205, 70)
	end
	Cartoon.TitleText(perkBody, stText, 24, { TextColor3 = stColor, Position = UDim2.fromOffset(102, 44), Size = UDim2.new(1, -112, 0, 28), TextScaled = true })
	pill(perkBody, string.upper(def.Tier), TIER_COLORS[def.Tier] or OFF, { Position = UDim2.fromOffset(102, 80), Size = UDim2.fromOffset(#def.Tier * 9 + 22, 24) })
	Cartoon.BodyText(perkBody, def.Blurb, 13, {
		Position = UDim2.fromOffset(14, 124),
		Size = UDim2.new(1, -28, 0, 38),
		TextYAlignment = Enum.TextYAlignment.Top,
		TextScaled = true,
	})
	-- three perk rows
	for i, perk in def.Perks do
		local row = Cartoon.Card(perkBody, ROW, { Position = UDim2.new(0, 10, 0, 166 + (i - 1) * 58), Size = UDim2.new(1, -20, 0, 52), SliceScale = 0.22 })
		local tile = Cartoon.Card(row, def.Color, { Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(40, 40), SliceScale = 0.16, ZIndex = 2 })
		local ic = Instance.new("ImageLabel")
		ic.BackgroundTransparency = 1
		ic.AnchorPoint = Vector2.new(0.5, 0.5)
		ic.Position = UDim2.fromScale(0.5, 0.5)
		ic.Size = UDim2.fromOffset(34, 34)
		ic.ZIndex = 3
		ic.Parent = tile
		Icons.SkillImage(ic, perk[1])
		local title = Cartoon.Text(row, perk[2], 15, { Position = UDim2.fromOffset(54, 6), Size = UDim2.new(1, -60, 0, 18), TextScaled = true, ZIndex = 2 })
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = 15
		cap.Parent = title
		Cartoon.BodyText(row, perk[3], 12, { Position = UDim2.fromOffset(54, 25), Size = UDim2.new(1, -60, 0, 22), TextColor3 = Color3.fromRGB(222, 206, 188), TextScaled = true, ZIndex = 2 })
	end
	-- the three Ultimates
	local ults = {}
	for _, br in def.Branches do
		for _, nd in br.Nodes do
			if nd.Ultimate then
				table.insert(ults, string.upper(nd.Name))
			end
		end
	end
	local box = Cartoon.Card(perkBody, DARK, { Position = UDim2.fromOffset(10, 344), Size = UDim2.new(1, -20, 0, 66), SliceScale = 0.22 })
	Cartoon.Icon(box, "Lightning", 22, { Position = UDim2.fromOffset(8, 6), ZIndex = 2 })
	Cartoon.Text(box, "ULTIMATES", 13, { TextColor3 = Color3.fromRGB(255, 214, 90), Position = UDim2.fromOffset(34, 7), Size = UDim2.new(1, -40, 0, 18), ZIndex = 2 })
	Cartoon.BodyText(box, table.concat(ults, "  ·  "), 12, { Position = UDim2.fromOffset(10, 29), Size = UDim2.new(1, -20, 0, 32), TextScaled = true, ZIndex = 2 })
	-- to the skill tree
	local tree = Cartoon.GlossButton({
		Parent = perkBody,
		Name = "Tree",
		Text = "SKILL TREE",
		Color = Cartoon.BLUE,
		Icon = "Blueprint",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.new(1, -24, 0, 44),
		TextSize = 18,
	})
	tree.Activated:Connect(function()
		openTree(id)
	end)
end

-- Selecting ---------------------------------------------------------------------------------------

local function refreshWallet()
	creditsLabel.Text = fmt(money("Credits"))
	shardsLabel.Text = fmt(money("FossilShards"))
end

local function refreshAll()
	dirty = false
	refreshWallet()
	renderGrid()
	refreshAction()
	renderPerks()
end

select = function(id: string, quiet: boolean?)
	if not Classes.List[id] then
		return
	end
	local changed = id ~= viewing
	viewing = id
	local def = Classes.List[id]
	nameLabel.Text = string.upper(def.Name)
	tagLabel.Text = def.Tagline
	TweenService:Create(underline, TweenInfo.new(0.25), { BackgroundColor3 = def.Color }):Play()
	TweenService:Create(rim, TweenInfo.new(0.3), { Color = def.Color }):Play()
	stageBurst.ImageColor3 = Cartoon.Lighten(def.Color, 0.55)
	if dummy then
		local ok, err = pcall(ClassGear.Apply, dummy, id)
		if not ok then
			warn("[ClassPicker] gear:", err)
		end
		inkGear()
	end
	if changed and not quiet then
		spin()
	end
	refreshAll()
end

-- Build ---------------------------------------------------------------------------------------------

function ClassPicker.Build(container: Frame, onOpenTree: (string) -> ())
	page = container
	openTree = onOpenTree

	-- wallet: Credits + Shards, and a green + to the Credits offers
	local wallet = Cartoon.Card(page, DARK, { Name = "Wallet", Position = UDim2.fromOffset(8, 46), Size = UDim2.fromOffset(250, 38), SliceScale = 0.22 })
	Cartoon.Icon(wallet, "Coin", 26, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), ZIndex = 2 })
	creditsLabel = Cartoon.Text(wallet, "0", 17, { TextColor3 = Color3.fromRGB(255, 220, 100), Position = UDim2.fromOffset(38, 0), Size = UDim2.new(0, 92, 1, 0), TextScaled = true, ZIndex = 2 })
	local cc = Instance.new("UITextSizeConstraint")
	cc.MaxTextSize = 17
	cc.Parent = creditsLabel
	Cartoon.Icon(wallet, "Shard", 24, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 134, 0.5, 0), ZIndex = 2 })
	shardsLabel = Cartoon.Text(wallet, "0", 17, { TextColor3 = Color3.fromRGB(200, 225, 255), Position = UDim2.fromOffset(162, 0), Size = UDim2.new(0, 46, 1, 0), TextScaled = true, ZIndex = 2 })
	local sc = Instance.new("UITextSizeConstraint")
	sc.MaxTextSize = 17
	sc.Parent = shardsLabel
	local plus = Cartoon.Card(wallet, Cartoon.GREEN, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -5, 0.5, 0), Size = UDim2.fromOffset(32, 30), SliceScale = 0.16, ZIndex = 2 }, true) :: any
	Cartoon.Text(plus, "+", 24, { TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 3 })
	Cartoon.Bouncy(plus, 1.12)
	plus.Activated:Connect(function()
		local ok, HUD = pcall(require, UI.HUD)
		if ok and HUD.OpenStore then
			HUD.OpenStore("Credits")
		end
	end)

	-- the class grid
	grid = Instance.new("ScrollingFrame")
	grid.Name = "Grid"
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.Position = UDim2.fromOffset(4, 90)
	grid.Size = UDim2.fromOffset(258, 418)
	grid.ScrollBarThickness = 6
	grid.ScrollBarImageColor3 = Color3.fromRGB(255, 205, 80)
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.CanvasSize = UDim2.new()
	grid.Parent = page
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(118, 132)
	layout.CellPadding = UDim2.fromOffset(8, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingLeft = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.Parent = grid

	-- name + tagline
	local band = Cartoon.Card(page, DARK, { Name = "NameBand", Position = UDim2.fromOffset(268, 4), Size = UDim2.fromOffset(262, 76), SliceScale = 0.28 })
	nameLabel = Cartoon.TitleText(band, "", 30, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 34), TextScaled = true, ZIndex = 2 })
	local nc = Instance.new("UITextSizeConstraint")
	nc.MaxTextSize = 30
	nc.Parent = nameLabel
	tagLabel = Cartoon.Text(band, "", 12, { TextColor3 = Color3.fromRGB(205, 190, 175), TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(10, 41), Size = UDim2.new(1, -20, 0, 16), TextScaled = true, ZIndex = 2 })
	local tc = Instance.new("UITextSizeConstraint")
	tc.MaxTextSize = 13
	tc.Parent = tagLabel
	underline = Instance.new("Frame")
	underline.AnchorPoint = Vector2.new(0.5, 0)
	underline.Position = UDim2.new(0.5, 0, 0, 61)
	underline.Size = UDim2.new(1, -44, 0, 6)
	underline.BorderSizePixel = 0
	underline.ZIndex = 2
	underline.Parent = band
	UIKit.Corner(underline, 3)
	UIKit.Stroke(underline, Cartoon.INK, 1.5, 0)

	-- the stage: a sunny sky over sand, sun rays, and you on a stand
	local stage = Instance.new("Frame")
	stage.Name = "Stage"
	stage.BackgroundColor3 = Color3.new(1, 1, 1)
	stage.Position = UDim2.fromOffset(268, 86)
	stage.Size = UDim2.fromOffset(262, 356)
	stage.ClipsDescendants = true
	stage.Parent = page
	UIKit.Corner(stage, 14)
	UIKit.Stroke(stage, Cartoon.INK, 3, 0)
	local sky = Instance.new("UIGradient")
	sky.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(110, 180, 230)),
		ColorSequenceKeypoint.new(0.6, Color3.fromRGB(250, 222, 170)),
		ColorSequenceKeypoint.new(0.61, Color3.fromRGB(214, 172, 112)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 108, 70)),
	})
	sky.Rotation = 90
	sky.Parent = stage
	stageBurst = Cartoon.Burst(stage, Color3.new(1, 1, 1), 420, { Position = UDim2.fromScale(0.5, 0.46), ImageTransparency = 0.7 })
	vp = Instance.new("ViewportFrame")
	vp.Name = "You"
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromScale(1, 1)
	vp.Ambient = Color3.fromRGB(170, 160, 150)
	vp.LightColor = Color3.fromRGB(255, 246, 232)
	vp.LightDirection = Vector3.new(0.35, -0.85, 0.6)
	vp.Active = true
	vp.ZIndex = 2
	vp.Parent = stage
	world = Instance.new("WorldModel")
	world.Parent = vp
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 4.2, -14.6), Vector3.new(0, 2.6, 0))
	cam.Parent = vp
	vp.CurrentCamera = cam
	local function disc(name: string, height: number, dia: number, y: number, color: Color3): Part
		local d = Instance.new("Part")
		d.Name = name
		d.Shape = Enum.PartType.Cylinder
		d.Anchored = true
		d.Size = Vector3.new(height, dia, dia)
		d.CFrame = CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.pi / 2)
		d.Color = color
		d.Material = Enum.Material.SmoothPlastic
		d.Parent = world
		return d
	end
	disc("Base", 0.34, 5.7, -0.86, Color3.fromRGB(238, 228, 208))
	rim = disc("Rim", 0.36, 5.2, -0.52, Classes.List[viewing].Color)
	disc("Top", 0.38, 4.75, -0.18, Color3.fromRGB(77, 47, 36))
	Cartoon.Text(stage, "DRAG TO SPIN", 11, { TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.fromOffset(160, 14), TextTransparency = 0.25, ZIndex = 3 })

	-- drag to turn
	local drag: InputObject? = nil
	local lastX = 0
	vp.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			drag = input
			lastX = input.Position.X
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not drag then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input == drag then
			local dx = input.Position.X - lastX
			lastX = input.Position.X
			yaw += dx * 0.016
			if not spinConn then
				place(yaw)
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == drag or input.UserInputType == Enum.UserInputType.MouseButton1 then
			drag = nil
		end
	end)

	-- EQUIP / UNLOCK
	actionHolder = Instance.new("Frame")
	actionHolder.Name = "Action"
	actionHolder.BackgroundTransparency = 1
	actionHolder.Position = UDim2.fromOffset(268, 450)
	actionHolder.Size = UDim2.fromOffset(262, 56)
	actionHolder.Parent = page

	-- PERKS
	local perks = Cartoon.Card(page, CLAY, { Name = "Perks", Position = UDim2.fromOffset(538, 4), Size = UDim2.new(1, -546, 0, 504), SliceScale = 0.32 })
	local head = Cartoon.Card(perks, Cartoon.GOLD, { Position = UDim2.fromOffset(8, 6), Size = UDim2.new(1, -16, 0, 26), SliceScale = 0.14, ZIndex = 2 })
	Cartoon.Icon(head, "Lightning", 22, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0), ZIndex = 3 })
	Cartoon.TitleText(head, "PERKS", 20, { Position = UDim2.fromOffset(32, 1), Size = UDim2.new(1, -40, 1, 0), ZIndex = 3 })
	perkBody = Instance.new("Frame")
	perkBody.Name = "Body"
	perkBody.BackgroundTransparency = 1
	perkBody.Size = UDim2.fromScale(1, 1)
	perkBody.Parent = perks

	local function changed()
		if onScreen() then
			refreshAll()
		else
			dirty = true
		end
	end
	for _, kind in { "Credits", "FossilShards", "ExplorerLevel", "InMainBase" } do
		player:GetAttributeChangedSignal(kind):Connect(changed)
	end
	ClientData.Changed:Connect(function(key)
		if key == "Classes" then
			changed()
		end
	end)
	nameLabel.Text = string.upper(Classes.List[viewing].Name)
end

-- Called when the CLASSES page shows: a fresh copy of you (your current look), your class selected,
-- and a spin.
function ClassPicker.Show()
	if not page then
		return
	end
	makeDummy()
	local active = classes().Active
	viewing = if Classes.List[active] then active else Classes.Default
	yaw = BASE_YAW
	select(viewing, true)
	spin()
end

function ClassPicker.Hide()
	if spinConn then
		spinConn:Disconnect()
		spinConn = nil
	end
	clearInk()
	if dummy then
		dummy:Destroy()
		dummy = nil
	end
end

function ClassPicker.Refresh()
	if dirty and page then
		refreshAll()
	end
end

return ClassPicker
