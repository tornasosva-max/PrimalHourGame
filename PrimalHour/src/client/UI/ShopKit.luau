-- ShopKit: shared pieces for the tablet shop apps.
--  * Card(): item card with rarity border, rotating 3D preview, title, price, button
--  * Invoke(): calls the Shop/Vehicle remote function, shows the result, and hands
--    "not enough currency" results to ShopKit.OnMissing (the smart top-up, Phase 10)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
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

function ShopKit.Card(parent: Instance, o: CardOptions): Frame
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

function ShopKit.Init()
	RunService.RenderStepped:Connect(function(dt)
		for vp, model in spinning do
			if vp.Visible and vp.Parent then
				model:PivotTo(model:GetPivot() * CFrame.Angles(0, dt * 0.6, 0))
				local copies = inkCopies[vp]
				if copies then
					ViewportInk.Sync(model, copies)
				end
			end
		end
	end)
end

return ShopKit
