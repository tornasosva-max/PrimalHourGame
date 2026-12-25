-- ShopKit: shared pieces for the tablet shop apps.
--  * Card(): item card with rarity border, rotating 3D preview, title, price, button
--  * Invoke(): calls the Shop/Vehicle remote function, shows the result, and hands
--    "not enough currency" results to ShopKit.OnMissing (the smart top-up, Phase 10)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Levels = require(Shared.Config.Levels)
local Icons = require(Shared.Config.Icons)
local Items = require(Shared.Modules.Items)
local ItemModels = require(Shared.Modules.ItemModels)
local Net = require(Shared.Modules.Net)

local UI = script.Parent
local UIKit = require(UI.UIKit)
local NotifyUI = require(UI.NotifyUI)
local Theme = UIKit.Theme

local ShopKit = {}

-- Set by the Store (Phase 10): fn(missing: { Credits = n }, retry: () -> ())
ShopKit.OnMissing = nil :: ((any, () -> ()) -> ())?

local ViewportInk = require(UI.ViewportInk)

local spinning: { [ViewportFrame]: Model } = {}
local inkCopies: { [ViewportFrame]: { Model } } = {} -- v128: black outline copies that spin with the preview

-- v161: the middle and the size of what you can SEE (held items have an invisible grip off to one side:
-- they used to swing round it and slide out of the picture)
local function visibleBox(model: Model): (Vector3, Vector3)
	local lo, hi = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 0.98 then
			local c, h = p.CFrame, p.Size / 2
			local r, u, l = c.RightVector, c.UpVector, c.LookVector
			local e = Vector3.new(
				math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(l.X) * h.Z,
				math.abs(r.Y) * h.X + math.abs(u.Y) * h.Y + math.abs(l.Y) * h.Z,
				math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(l.Z) * h.Z
			)
			lo, hi = lo:Min(c.Position - e), hi:Max(c.Position + e)
		end
	end
	if lo.X > hi.X then
		local cf, size = model:GetBoundingBox()
		return cf.Position, size
	end
	return (lo + hi) / 2, hi - lo
end

-- 3D preview of any model in a ViewportFrame that slowly rotates (still = it stands still, 3/4 view).
function ShopKit.Preview(parent: Instance, model: Model?, zoom: number?, still: boolean?): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromScale(1, 1)
	vp.Ambient = Color3.fromRGB(134, 156, 235)
	vp.LightColor = Color3.fromRGB(255, 245, 230)
	vp.LightDirection = Vector3.new(-1, -1, -1)
	vp.Parent = parent
	if model then
		model.Parent = vp
		model:PivotTo(CFrame.new())
		local middle, size = visibleBox(model)
		model.PrimaryPart = nil
		model.WorldPivot = CFrame.new(middle) -- (it spins round its middle)
		model:PivotTo(CFrame.new(middle) * CFrame.Angles(0, math.rad(-103), 0)) -- (its front, turned to you)
		local cam = Instance.new("Camera")
		cam.FieldOfView = 35
		local dist = (size.Magnitude * 1.5 + 1) * (zoom or 1)
		cam.CFrame = CFrame.lookAt(middle + Vector3.new(dist * 0.5, dist * 0.35, dist * 0.8), middle)
		cam.Parent = vp
		vp.CurrentCamera = cam
		local copies = ViewportInk.Add(vp, model)
		if still then
			return vp
		end
		spinning[vp] = model
		inkCopies[vp] = copies
		vp.Destroying:Connect(function()
			spinning[vp] = nil
			inkCopies[vp] = nil
		end)
	end
	return vp
end

export type CardOptions = {
	Id: string,
	Title: string,
	Subtitle: string?,
	Rarity: string?,
	Model: (Model | () -> Model?)?, -- v145: may be a function, so a reused card never builds a model
	Pic: string?, -- v167: a painted picture instead of the model
	Price: string?,
	ButtonText: string?,
	ButtonEnabled: boolean?,
	Owned: boolean?,
	LayoutOrder: number?,
	OnClick: (() -> ())?,
	OnSelect: (() -> ())?,
	Key: string?, -- v145: extra state that changes the card's look (e.g. a car's paint)
}

-- Hover: the card lifts a little and its border lights up.
local function hoverLift(card: GuiObject, stroke: UIStroke, baseAlpha: number)
	local scale = Instance.new("UIScale")
	scale.Parent = card
	local TweenService = game:GetService("TweenService")
	card.MouseEnter:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.12), { Scale = 1.035 }):Play()
		TweenService:Create(stroke, TweenInfo.new(0.12), { Transparency = 0 }):Play()
	end)
	card.MouseLeave:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.15), { Scale = 1 }):Play()
		TweenService:Create(stroke, TweenInfo.new(0.15), { Transparency = baseAlpha }):Play()
	end)
end
ShopKit.HoverLift = hoverLift

-- v138: the Explorer Level an id opens at, if the local player isn't there yet (else nil).
function ShopKit.LockedUntil(id: string?): number?
	local gate = Levels.GateFor(id)
	local mine = Players.LocalPlayer:GetAttribute("ExplorerLevel") or 1
	return if gate > mine then gate else nil
end

-- A dark veil with a lock and "LEVEL n" over a picture (shop cards, rods, pickaxes, classes).
function ShopKit.LockVeil(parent: GuiObject, level: number, zIndex: number?): Frame
	local z = zIndex or 4
	local veil = Instance.new("Frame")
	veil.Name = "LevelLock"
	veil.BackgroundColor3 = Color3.fromRGB(18, 16, 43)
	veil.BackgroundTransparency = 0.25
	veil.BorderSizePixel = 0
	veil.Size = UDim2.fromScale(1, 1)
	veil.ZIndex = z
	veil.Parent = parent
	UIKit.Corner(veil, 10)
	local lock = Instance.new("ImageLabel")
	lock.BackgroundTransparency = 1
	lock.AnchorPoint = Vector2.new(0.5, 0.5)
	lock.Position = UDim2.fromScale(0.5, 0.4)
	lock.Size = UDim2.fromScale(0.34, 0.34)
	lock.ScaleType = Enum.ScaleType.Fit
	lock.ZIndex = z + 1
	Icons.UIImage(lock, "Lock")
	lock.Parent = veil
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.Parent = lock
	local label = UIKit.Label({
		Text = `LEVEL {level}`,
		FontFace = Theme.Title or Theme.Display,
		TextSize = 18,
		TextColor3 = Color3.fromRGB(255, 205, 70),
		TextStrokeColor3 = UIKit.INK,
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.6, 0),
		Size = UDim2.new(1, -8, 0, 22),
		ZIndex = z + 1,
		Parent = veil,
	})
	label.TextStrokeTransparency = 0
	return veil
end

-- v141: the cartoon shop card (same look as the Store): a glossy clay card, the 3D preview on sun rays
-- in the rarity's colour, a rarity pill, the name in bold white and a big glossy button.
local CLAY = Color3.fromRGB(39, 49, 135)
local OFF = Color3.fromRGB(69, 88, 194)

-- v145: card grids are updated in place instead of rebuilt.
--   ShopKit.BeginCards(grid)  -- before an app's render loop (instead of destroying every card)
--   ShopKit.Card(grid, ...)   -- for each card: a card whose look did not change is KEPT as it is
--   ShopKit.EndCards(grid)    -- removes the cards that are no longer listed, keeps the scroll spot
-- Before, every EQUIP / buy destroyed and rebuilt every card (each with a 3D model and its ink
-- copies): a ~1 s hitch with many items, and the emptied grid snapped the list back to the top.
local pending: { [Instance]: { Stale: { [Instance]: boolean }, Canvas: Vector2 } } = {}
local handlers: { [Instance]: { OnClick: (() -> ())?, OnSelect: (() -> ())? } } = setmetatable({}, { __mode = "k" }) :: any

local function signature(o: CardOptions, lockedAt: number?): string
	return table.concat({
		o.Title, o.Subtitle or "", o.Rarity or "", o.ButtonText or "", o.Price or "",
		tostring(o.ButtonEnabled ~= false), tostring(o.Owned == true), tostring(lockedAt or 0),
		tostring(o.OnClick ~= nil), tostring(o.OnSelect ~= nil), o.Key or "",
	}, "|")
end

function ShopKit.BeginCards(grid: Instance)
	local stale = {}
	for _, c in grid:GetChildren() do
		if c:IsA("GuiObject") and c:GetAttribute("CardSig") ~= nil then
			stale[c] = true
		elseif c:IsA("GuiButton") then
			c:Destroy() -- (cards from before v145 / not made by ShopKit.Card)
		end
	end
	pending[grid] = { Stale = stale, Canvas = if grid:IsA("ScrollingFrame") then grid.CanvasPosition else Vector2.zero }
end

function ShopKit.EndCards(grid: Instance)
	local p = pending[grid]
	pending[grid] = nil
	if not p then
		return
	end
	for c in p.Stale do
		c:Destroy()
	end
	if grid:IsA("ScrollingFrame") then
		-- the list keeps its place (clamped once the layout has sized the canvas)
		local want = p.Canvas
		grid.CanvasPosition = want
		task.defer(function()
			if grid.Parent then
				local maxY = math.max(0, grid.AbsoluteCanvasSize.Y - grid.AbsoluteWindowSize.Y)
				grid.CanvasPosition = Vector2.new(want.X, math.min(want.Y, maxY))
			end
		end)
	end
end

function ShopKit.Card(parent: Instance, o: CardOptions): Frame
	local Cartoon = require(UI.Cartoon)
	-- v138: gear above your Explorer Level shows the level it opens at (Config.Levels.Gates)
	local lockedAt = if o.Owned then nil else ShopKit.LockedUntil(o.Id)
	local sig = signature(o, lockedAt)
	local batch = pending[parent]
	if batch then
		local old = parent:FindFirstChild(o.Id)
		if old and batch.Stale[old] and old:GetAttribute("CardSig") == sig then
			-- unchanged: keep the card (and its spinning model) exactly where it is
			batch.Stale[old] = nil
			;(old :: GuiObject).LayoutOrder = o.LayoutOrder or 0
			local h = handlers[old]
			if h then
				h.OnClick = if lockedAt then nil else o.OnClick
				h.OnSelect = o.OnSelect
			end
			return old :: any
		end
	end
	if type(o.Model) == "function" and not o.Pic then
		o = table.clone(o)
		o.Model = (o.Model :: any)()
	end
	if lockedAt then
		o = table.clone(o)
		o.ButtonEnabled = false
		o.ButtonText = `UNLOCKS AT LEVEL {lockedAt}`
		o.OnClick = nil
	end
	local rarityColor = Items.RarityColors[o.Rarity or "Common"] or Theme.TextDim
	local card = Cartoon.Card(parent, if o.Owned then CLAY:Lerp(Color3.fromRGB(70, 160, 80), 0.25) else CLAY, {
		Name = o.Id,
		LayoutOrder = o.LayoutOrder or 0,
		SliceScale = 0.3,
	}, true) :: any
	Cartoon.Bouncy(card, 1.03, 0.97)

	-- big 3D preview on a rarity-tinted glow with sun rays
	local art = Instance.new("Frame")
	art.Name = "Art"
	art.BackgroundColor3 = Color3.new(1, 1, 1) -- the gradient below sets the real colours
	art.Position = UDim2.fromOffset(8, 8)
	art.Size = UDim2.new(1, -16, 1, -104)
	art.ClipsDescendants = true
	art.Parent = card
	UIKit.Corner(art, 10)
	local artStroke = Instance.new("UIStroke")
	artStroke.Color = UIKit.INK
	artStroke.Thickness = 2
	artStroke.Parent = art
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, rarityColor:Lerp(Color3.new(1, 1, 1), 0.1)),
		ColorSequenceKeypoint.new(0.65, rarityColor:Lerp(Color3.new(0, 0, 0), 0.45)),
		ColorSequenceKeypoint.new(1, rarityColor:Lerp(Color3.new(0, 0, 0), 0.7)),
	})
	grad.Rotation = 90
	grad.Parent = art
	local rays = Cartoon.Burst(art, Color3.new(1, 1, 1), 260, { ImageTransparency = 0.82 })
	rays.SizeConstraint = Enum.SizeConstraint.RelativeXX
	rays.Size = UDim2.fromScale(1.5, 1.5)
	if o.Pic then
		local pic = Cartoon.ItemMedal(art, 10, Color3.new(1, 1, 1), o.Pic)
		pic.AnchorPoint = Vector2.new(0.5, 0.5)
		pic.Position = UDim2.fromScale(0.5, 0.56)
		pic.Size = UDim2.fromScale(0.82, 0.82)
		pic.SizeConstraint = Enum.SizeConstraint.RelativeYY
	else
		ShopKit.Preview(art, o.Model :: any)
	end
	-- rarity pill
	local tag = UIKit.Label({
		Text = string.upper(o.Rarity or "Common"),
		FontFace = Theme.Display,
		TextSize = 11,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeColor3 = UIKit.INK,
		TextStrokeTransparency = 0,
		TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundTransparency = 0,
		BackgroundColor3 = rarityColor:Lerp(Color3.new(0, 0, 0), 0.1),
		Position = UDim2.fromOffset(6, 6),
		Size = UDim2.fromOffset(0, 20),
		AutomaticSize = Enum.AutomaticSize.X, -- long names (UNCOMMON, LEGENDARY) fit
		ZIndex = 3,
		Parent = art,
	})
	local tagPad = Instance.new("UIPadding")
	tagPad.PaddingLeft = UDim.new(0, 8)
	tagPad.PaddingRight = UDim.new(0, 8)
	tagPad.Parent = tag
	UIKit.Corner(tag, 10)
	UIKit.Stroke(tag, UIKit.INK, 2, 0)
	if o.Owned then
		local owned = Cartoon.Card(art, Cartoon.GREEN, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -6, 0, 5),
			Size = UDim2.fromOffset(86, 24),
			SliceScale = 0.18,
			ZIndex = 3,
		})
		Cartoon.Icon(owned, "Check", 20, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0), ZIndex = 4 })
		Cartoon.Text(owned, "OWNED", 12, { Position = UDim2.fromOffset(24, 0), Size = UDim2.new(1, -28, 1, 0), ZIndex = 4 })
	end
	if lockedAt then
		ShopKit.LockVeil(art, lockedAt, 4)
	end

	local title = Cartoon.Text(card, o.Title, 16, {
		TextColor3 = rarityColor:Lerp(Color3.new(1, 1, 1), 0.45),
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.new(0, 10, 1, -92),
		Size = UDim2.new(1, -20, 0, 20),
	})
	title.Name = "Title"
	if o.Subtitle then
		Cartoon.BodyText(card, o.Subtitle, 12, {
			TextColor3 = Cartoon.CREAM,
			TextYAlignment = Enum.TextYAlignment.Top,
			Position = UDim2.new(0, 10, 1, -71),
			Size = UDim2.new(1, -20, 0, 30),
		})
	end
	local enabled = o.ButtonEnabled ~= false
	local button = Cartoon.GlossButton({
		Parent = card,
		Name = "Action",
		Text = o.ButtonText or o.Price or "BUY",
		Color = if not enabled then OFF elseif o.Owned then Cartoon.BLUE else Cartoon.GREEN,
		Position = UDim2.new(0, 8, 1, -40),
		Size = UDim2.new(1, -16, 0, 34),
		TextSize = 16,
	})
	-- the handlers go through `handlers`, so a card kept by a later render runs that render's callbacks
	handlers[card] = { OnClick = o.OnClick, OnSelect = o.OnSelect }
	card.Destroying:Connect(function()
		handlers[card] = nil
	end)
	if o.OnClick and enabled then
		button.Activated:Connect(function()
			local h = handlers[card]
			if h and h.OnClick then
				h.OnClick()
			end
		end)
	end
	if o.OnSelect then
		card.Activated:Connect(function()
			local h = handlers[card]
			if h and h.OnSelect then
				h.OnSelect()
			end
		end)
	end
	card:SetAttribute("CardSig", sig)
	return card :: any
end

function ShopKit.ItemModel(id: string): Model?
	local ok, m = pcall(ItemModels.Build, id)
	return if ok then m else nil
end

-- Calls the server and reports. Returns the result table.
-- remoteName: "Shop" | "Vehicle" | "ClassAction" | "Store" (any RemoteFunction returning { Ok, Message, Missing? })
function ShopKit.Invoke(remoteName: string, action: string, id: string?, a: any?, b: any?)
	local ok, res = pcall(function()
		return Net.Get(remoteName):InvokeServer(action, id, a, b)
	end)
	if not ok or type(res) ~= "table" then
		NotifyUI.Toast("Connection hiccup. Try again.", "Warning")
		return { Ok = false }
	end
	if res.Message and res.Message ~= "" then
		NotifyUI.Toast(res.Message, if res.Ok then "Reward" else "Warning")
	end
	if not res.Ok and res.Missing and ShopKit.OnMissing then
		ShopKit.OnMissing(res.Missing, function()
			ShopKit.Invoke(remoteName, action, id, a, b)
		end)
	end
	return res
end

-- v179: the store, from anywhere (the lobby has no HUD: there it opens right on the tablet)
function ShopKit.OpenStore(section: string)
	if require(Shared.Modules.Place).IsLobby then
		require(UI.Tablet).Open("Store")
		require(UI.Apps.StoreApp).Focus(section)
	else
		require(UI.HUD).OpenStore(section)
	end
end

function ShopKit.Grid(parent: Instance, cell: Vector2): ScrollingFrame
	local grid = Instance.new("ScrollingFrame")
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.ScrollBarThickness = 8
	grid.ScrollBarImageColor3 = Color3.fromRGB(120, 140, 255)
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.CanvasSize = UDim2.new()
	grid.Parent = parent
	local layout = Instance.new("UIGridLayout")
	-- cards are taller than the apps ask for: room for the bigger title, description and button
	layout.CellSize = UDim2.fromOffset(math.floor(cell.X * 1.12), cell.Y + 64)
	layout.CellPadding = UDim2.fromOffset(12, 12)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingLeft = UDim.new(0, 4)
	pad.Parent = grid
	return grid
end

-- v129 (phones): is this preview really on screen? Its whole parent chain visible, its ScreenGui
-- enabled, and inside the visible window of any scrolling list it is in. Hidden previews (closed apps,
-- other tabs, cards scrolled away) don't spin: each turn makes the ViewportFrame draw again.
local function onScreen(vp: ViewportFrame): boolean
	local pos, size = vp.AbsolutePosition, vp.AbsoluteSize
	if size.X < 1 or size.Y < 1 then
		return false
	end
	local node: Instance? = vp
	while node do
		if node:IsA("GuiObject") then
			if not node.Visible then
				return false
			end
			if node:IsA("ScrollingFrame") or node.ClipsDescendants then
				local p2, s2 = node.AbsolutePosition, node.AbsoluteSize
				if pos.X > p2.X + s2.X or pos.Y > p2.Y + s2.Y or pos.X + size.X < p2.X or pos.Y + size.Y < p2.Y then
					return false
				end
			end
		elseif node:IsA("LayerCollector") then
			return node.Enabled
		end
		node = node.Parent
	end
	return false
end

function ShopKit.Init()
	local Device = require(UI.Parent.Controllers.Device)
	local shown: { [ViewportFrame]: boolean } = {}
	local sinceCheck, sinceStep, step = 1, 0, 0
	RunService.RenderStepped:Connect(function(dt)
		if next(spinning) == nil then
			return
		end
		-- who is on screen: checked 4 times a second, not every frame
		sinceCheck += dt
		if sinceCheck >= 0.25 then
			sinceCheck = 0
			table.clear(shown)
			for vp in spinning do
				if vp.Parent and onScreen(vp) then
					shown[vp] = true
				end
			end
			-- phones turn the previews 30 times a second instead of every frame (half the redraws)
			step = if Device.IsMobile() then 1 / 30 else 0
		end
		sinceStep += dt
		if sinceStep < step then
			return
		end
		local turn = sinceStep * 0.6
		sinceStep = 0
		for vp in shown do
			local model = spinning[vp]
			if model and vp.Parent then
				model:PivotTo(model:GetPivot() * CFrame.Angles(0, turn, 0))
				local copies = inkCopies[vp]
				if copies then
					ViewportInk.Sync(model, copies)
				end
			end
		end
	end)
end

return ShopKit
