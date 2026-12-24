-- Plain (v175): the quiet look of the survival place. Small dark glass tiles, thin bars, white letters: nothing
-- glossy, nothing big. Used by RunHud, RunUI, RunHands and SurvivalController.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local UI = script.Parent
local Device = require(UI.Parent.Controllers.Device)
-- v177: a plain, serious font instead of the round one; a narrow one for titles (Config.Game)
local Theme = require(game:GetService("ReplicatedStorage").Shared.Config.Game).Theme
local FONT, TITLE = Theme.Body, Theme.Title

local Plain = {}

local C3 = Color3.fromRGB
Plain.DARK = C3(20, 21, 28)
Plain.WHITE = C3(255, 255, 255)
Plain.GREY = C3(190, 194, 206)
Plain.ORANGE = C3(255, 150, 40)
Plain.YELLOW = C3(255, 214, 70)
Plain.RED = C3(255, 82, 72)
Plain.GREEN = C3(98, 205, 88)

-- how big: 1 on a normal phone
function Plain.Scale(): number
	local h = workspace.CurrentCamera.ViewportSize.Y
	return if Device.IsMobile() then math.clamp(h / 390, 0.85, 1.7) else math.clamp(h / 820, 0.85, 1.6)
end

-- a UIScale that keeps fitting the screen
function Plain.Fit(g: GuiObject, k: number?)
	local s = Instance.new("UIScale")
	s.Name = "Fit"
	s.Parent = g
	local function fit()
		s.Scale = Plain.Scale() * (k or 1)
	end
	fit()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
end

function Plain.Gui(name: string, order: number): ScreenGui
	local g = Instance.new("ScreenGui")
	g.Name = name
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.DisplayOrder = order
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return g
end

local function set(x: Instance, props: { [string]: any }?)
	for k, v in props or {} do
		(x :: any)[k] = v
	end
end

function Plain.Corner(g: GuiObject, px: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px)
	c.Parent = g
end

function Plain.Box(parent: Instance?, props: { [string]: any }?): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundTransparency = 1
	set(f, props)
	f.Parent = parent
	return f
end

-- a piece of dark glass
function Plain.Glass(parent: Instance?, corner: number, props: { [string]: any }?): Frame
	local f = Plain.Box(nil, { BackgroundColor3 = Plain.DARK, BackgroundTransparency = 0.45 })
	set(f, props)
	Plain.Corner(f, corner)
	f.Parent = parent
	return f
end

function Plain.Text(parent: Instance, text: string, size: number, props: { [string]: any }?): TextLabel
	local t = Instance.new("TextLabel")
	t:SetAttribute("NoFit", true)
	t.BackgroundTransparency = 1
	t.FontFace = FONT
	t.TextSize = size
	t.TextColor3 = Plain.WHITE
	t.Text = text
	set(t, props)
	local st = Instance.new("UIStroke")
	st.Color, st.Thickness, st.Transparency = C3(12, 12, 18), math.clamp(size / 17, 1, 1.6), 0.3
	st.Parent = t
	t.Parent = parent
	return t
end

function Plain.Title(parent: Instance, text: string, size: number, props: { [string]: any }?): TextLabel
	local t = Plain.Text(parent, text, size, props)
	t.FontFace = TITLE
	return t
end

function Plain.Button(parent: Instance, corner: number, color: Color3, props: { [string]: any }?): TextButton
	local b = Instance.new("TextButton")
	b.Text = ""
	b.AutoButtonColor = true
	b.BorderSizePixel = 0
	b.BackgroundColor3 = color
	set(b, props)
	Plain.Corner(b, corner)
	b.Parent = parent
	return b
end

function Plain.Line(g: GuiObject, color: Color3, px: number): UIStroke
	local st = Instance.new("UIStroke")
	st.Color, st.Thickness, st.ApplyStrokeMode = color, px, Enum.ApplyStrokeMode.Border
	st.Parent = g
	return st
end

-- a thin bar; returns it and set(0..1, color?)
function Plain.Bar(parent: Instance, color: Color3, props: { [string]: any }?): (Frame, (number, Color3?) -> ())
	local f = Plain.Glass(parent, 99, props)
	local fill = Plain.Box(f, { Name = "Fill", BackgroundTransparency = 0, BackgroundColor3 = color, Size = UDim2.fromScale(1, 1) })
	Plain.Corner(fill, 99)
	local now = -1
	return f, function(v: number, c: Color3?)
		v = math.clamp(v, 0, 1)
		if c then
			fill.BackgroundColor3 = c
		end
		if math.abs(v - now) > 0.002 then
			now = v
			fill.Visible = v > 0.01
			TweenService:Create(fill, TweenInfo.new(0.25), { Size = UDim2.fromScale(math.max(v, 0.04), 1) }):Play()
		end
	end
end

function Plain.Pop(g: GuiObject, k: number?)
	local s = g:FindFirstChild("Pop") :: UIScale?
	if not s then
		local new = Instance.new("UIScale")
		new.Name = "Pop"
		new.Parent = g
		s = new
	end
	(s :: UIScale).Scale = k or 1.25
	TweenService:Create(s :: UIScale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

-- a small window with a title and an X. Returns { Frame, Body, Close }
function Plain.Window(parent: Instance, title: string, w: number, h: number, onClose: () -> ()): any
	local f = Plain.Glass(parent, 14, { Name = title, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromOffset(w, h), BackgroundTransparency = 0.12, Active = true })
	Plain.Fit(f, if Device.IsMobile() then 1 else 1.15)
	Plain.Title(f, title, 21, { Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -60, 0, 26), TextXAlignment = Enum.TextXAlignment.Left })
	local x = Plain.Button(f, 8, Plain.RED, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(30, 28), ZIndex = 5 })
	Plain.Text(x, "X", 17, { Size = UDim2.fromScale(1, 1), ZIndex = 6 })
	x.Activated:Connect(onClose)
	local body = Plain.Box(f, { Name = "Body", Position = UDim2.fromOffset(12, 42), Size = UDim2.new(1, -24, 1, -54) })
	return { Frame = f, Body = body }
end

return Plain