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

-- 3D preview of any model in a ViewportFrame that slowly rotates.
function ShopKit.Preview(parent: Instance, model: Model?, zoom: number?): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromScale(1, 1)
	vp.Ambient = Color3.fromRGB(160, 160, 150)
	vp.LightColor = Color3.fromRGB(255, 245, 230)
	vp.LightDirection = Vector3.new(-1, -1, -1)
	vp.Parent = parent
	if model then
		model.Parent = vp
		model:PivotTo(CFrame.new())
		local cf, size = model:GetBoundingBox()
		local cam = Instance.new("Camera")
		cam.FieldOfView = 35
		local dist = (size.Magnitude * 1.5 + 1) * (zoom or 1)
		cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(dist * 0.5, dist * 0.35, dist * 0.8), cf.Position)
		cam.Parent = vp
		vp.CurrentCamera = cam
		spinning[vp] = model
		inkCopies[vp] = ViewportInk.Add(vp, model)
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
	Model: Model?,
	Price: string?,
	ButtonText: string?,
	ButtonEnabled: boolean?,
	Owned: boolean?,
	LayoutOrder: number?,
	OnClick: (() -> ())?,
	OnSelect: (() -> ())?,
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
	veil.BackgroundColor3 = Color3.fromRGB(10, 10, 14)
	veil.BackgroundTransparency = 0.3
	veil.BorderSizePixel = 0
	veil.Size = UDim2.fromScale(1, 1)
	veil.ZIndex = z
	veil.Parent = parent
	UIKit.Corner(veil, 8)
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
		FontFace = Theme.Display,
		TextSize = 18,
		TextColor3 = Color3.fromRGB(255, 205, 70),
		TextXAlignment = Enum.TextXAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.6, 0),
		Size = UDim2.new(1, -8, 0, 22),
		ZIndex = z + 1,
		Parent = veil,
	})
	label.TextStrokeTransparency = 0.2
	return veil
end

function ShopKit.Card(parent: Instance, o: CardOptions): Frame
	-- v138: gear above your Explorer Level shows the level it opens at (Config.Levels.Gates)
	local lockedAt = if o.Owned then nil else ShopKit.LockedUntil(o.Id)
	if lockedAt then
		o = table.clone(o)
		o.ButtonEnabled = false
		o.ButtonText = `UNLOCKS AT LEVEL {lockedAt}`
		o.OnClick = nil
	end
	local rarityColor = Items.RarityColors[o.Rarity or "Common"] or Theme.TextDim
	local card = Instance.new("TextButton")
	card.Name = o.Id
	card.Text = ""
	card.AutoButtonColor = false
	card.BackgroundColor3 = Color3.fromRGB(34, 38, 32)
	card.LayoutOrder = o.LayoutOrder or 0
	card.Parent = parent
	UIKit.Corner(card, 10)
	local cardGrad = Instance.new("UIGradient")
	cardGrad.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 175, 165))
	cardGrad.Rotation = 90
	cardGrad.Parent = card
	local baseAlpha = if o.Owned then 0 else 0.3
	local stroke = UIKit.Stroke(card, rarityColor, 2.5, baseAlpha)
	hoverLift(card, stroke, baseAlpha)

	-- big 3D preview on a rarity-tinted glow
	local art = Instance.new("Frame")
	art.BackgroundColor3 = Color3.new(1, 1, 1) -- the gradient below sets the real colours
	art.Position = UDim2.fromOffset(6, 6)
	art.Size = UDim2.new(1, -12, 1, -98)
	art.ClipsDescendants = true
	art.Parent = card
	UIKit.Corner(art, 8)
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, rarityColor:Lerp(Color3.new(0, 0, 0), 0.35)),
		ColorSequenceKeypoint.new(0.6, rarityColor:Lerp(Color3.new(0, 0, 0), 0.75)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(14, 16, 12)),
	})
	grad.Rotation = 90
	grad.Parent = art
	ShopKit.Preview(art, o.Model)
	-- rarity tag
	local tag = UIKit.Label({ Text = string.upper(o.Rarity or "Common"), FontFace = Theme.Mono, TextSize = 10, TextColor3 = Color3.fromRGB(20, 20, 18), TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 0, BackgroundColor3 = rarityColor, Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(74, 16), ZIndex = 3, Parent = art })
	UIKit.Corner(tag, 4)
	if o.Owned then
		local owned = UIKit.Label({ Text = "✓ OWNED", FontFace = Theme.Mono, TextSize = 10, TextColor3 = Color3.fromRGB(150, 255, 170), TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 6), Size = UDim2.fromOffset(80, 16), ZIndex = 3, Parent = art })
		owned.TextStrokeTransparency = 0.4
	end
	if lockedAt then
		ShopKit.LockVeil(art, lockedAt, 4)
	end

	UIKit.Label({ Text = o.Title, TextSize = 16, FontFace = Theme.Display, TextColor3 = rarityColor:Lerp(Color3.new(1, 1, 1), 0.25), TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.new(0, 10, 1, -88), Size = UDim2.new(1, -20, 0, 20), Parent = card })
	if o.Subtitle then
		UIKit.Label({ Text = o.Subtitle, TextSize = 12, FontFace = Theme.MonoRegular, TextColor3 = Color3.fromRGB(200, 204, 192), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.new(0, 10, 1, -66), Size = UDim2.new(1, -20, 0, 30), Parent = card })
	end
	local button = Instance.new("TextButton")
	button.Name = "Action"
	button.Text = o.ButtonText or o.Price or "BUY"
	button.FontFace = Theme.Display
	button.TextSize = 15
	button.TextColor3 = if o.ButtonEnabled == false then Theme.TextDim else Color3.fromRGB(24, 22, 16)
	button.BackgroundColor3 = if o.ButtonEnabled == false then Color3.fromRGB(60, 62, 56) elseif o.Owned then Color3.fromRGB(90, 200, 120) else Theme.Accent
	button.AutoButtonColor = o.ButtonEnabled ~= false
	button.Position = UDim2.new(0, 8, 1, -34)
	button.Size = UDim2.new(1, -16, 0, 28)
	button.Parent = card
	UIKit.Corner(button, 6)
	if o.ButtonEnabled ~= false then
		local bg = Instance.new("UIGradient")
		bg.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 190, 170))
		bg.Rotation = 90
		bg.Parent = button
	end
	if o.OnClick and o.ButtonEnabled ~= false then
		button.Activated:Connect(o.OnClick)
	end
	if o.OnSelect then
		card.Activated:Connect(o.OnSelect)
	end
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

function ShopKit.Grid(parent: Instance, cell: Vector2): ScrollingFrame
	local grid = Instance.new("ScrollingFrame")
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.ScrollBarThickness = 5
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
