-- Tablet: the Chronos wrist-tablet shell. Every menu is an "app" on it.
-- Apps register with Tablet.RegisterApp({ Id, Title, Order, Build(container), OnOpen?(), OnClose?() }).
-- Keys: Tab or T = toggle tablet, M = Map app. Gamepad: D-pad up. B closes.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Controllers = script.Parent.Parent.Controllers
local State = require(Controllers.State)
local UIKit = require(script.Parent.UIKit)
local Icons = require(game:GetService("ReplicatedStorage").Shared.Config.Icons)
local Theme = UIKit.Theme

local Tablet = {}

export type App = {
	Id: string,
	Title: string,
	Order: number?,
	Build: (Frame) -> (),
	OnOpen: (() -> ())?,
	OnClose: (() -> ())?,
}

local apps: { [string]: App } = {}
local appOrder: { App } = {}
local built: { [string]: Frame } = {}
local buttons: { [string]: TextButton } = {}

local gui: ScreenGui
local device: Frame
local content: Frame
local appBar: Frame
local titleLabel: TextLabel
local currentApp: string? = nil
local isOpen = false

-- centred on screen; slides up into place
local CLOSED_POS = UDim2.new(0.5, 0, 1.5, 0)
local OPEN_POS = UDim2.fromScale(0.5, 0.5)
local backdrop: TextButton

-- sidebar icon per app (cells of the skill icon sheet)
local APP_ICONS = {
	Map = "ScanRadius",
	Journal = "UnawareDamage",
	Armory = "WeaponDamage",
	Gear = "GadgetCooldown",
	Garage = "SprintSpeed",
	Skills = "XPGain",
	GeneLab = "PetDamage",
	Quests = "CaptureCredits",
	Store = "KillCredits",
	Settings = "TurretPower",
	Inventory = "DamageReduction",
}

local Cartoon = require(script.Parent.Cartoon)
local selectors: { [string]: (boolean) -> () } = {}

local function refreshButtons()
	for id, set in selectors do
		set(id == currentApp)
	end
	-- the header picks up the open app's colour
	local color = Cartoon.Colors[currentApp or ""]
	if color and Tablet._headerRule then
		Tablet._headerRule.BackgroundColor3 = color
	end
end

local function showApp(id: string)
	local app = apps[id]
	if not app then
		return
	end
	if currentApp and currentApp ~= id then
		local old = apps[currentApp]
		if built[currentApp] then
			built[currentApp].Visible = false
		end
		if old and old.OnClose then
			task.spawn(old.OnClose)
		end
	end
	currentApp = id
	if not built[id] then
		local frame = Instance.new("Frame")
		frame.Name = id
		frame.BackgroundTransparency = 1
		frame.Size = UDim2.fromScale(1, 1)
		frame.ClipsDescendants = true
		frame.Parent = content
		built[id] = frame
		app.Build(frame)
	end
	built[id].Visible = true
	-- tutorial step 5: opening the Armory / Gear counts
	if (Players.LocalPlayer:GetAttribute("TutorialStep") or 99) <= 6 then
		require(game:GetService("ReplicatedStorage").Shared.Modules.Net).Get("Tutorial"):FireServer("Opened", id)
	end
	titleLabel.Text = string.upper(app.Title)
	refreshButtons()
	if app.OnOpen then
		task.spawn(app.OnOpen)
	end
end

function Tablet.Open(appId: string?)
	local id = appId or currentApp or (appOrder[1] and appOrder[1].Id)
	if not id then
		return
	end
	if not isOpen then
		isOpen = true
		gui.Enabled = true
		State.Set("TabletOpen", true)
		State.SetMouseFree("Tablet", true)
		device.Position = CLOSED_POS
		TweenService:Create(device, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = OPEN_POS }):Play()
		backdrop.BackgroundTransparency = 1
		TweenService:Create(backdrop, TweenInfo.new(0.3), { BackgroundTransparency = 0.45 }):Play()
	end
	showApp(id)
end

function Tablet.Close()
	if not isOpen then
		return
	end
	isOpen = false
	State.Set("TabletOpen", false)
	State.SetMouseFree("Tablet", false)
	if currentApp and apps[currentApp] and apps[currentApp].OnClose then
		task.spawn(apps[currentApp].OnClose)
	end
	TweenService:Create(backdrop, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
	local tween = TweenService:Create(device, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = CLOSED_POS })
	tween:Play()
	tween.Completed:Once(function()
		if not isOpen then
			gui.Enabled = false
		end
	end)
end

function Tablet.Toggle(appId: string?)
	if isOpen and (appId == nil or appId == currentApp) then
		Tablet.Close()
	else
		Tablet.Open(appId)
	end
end

function Tablet.IsOpen(): boolean
	return isOpen
end

function Tablet.RegisterApp(app: App)
	apps[app.Id] = app
	table.insert(appOrder, app)
	table.sort(appOrder, function(a, b)
		return (a.Order or 99) < (b.Order or 99)
	end)
	if appBar then
		Tablet._rebuildBar()
	end
end

function Tablet._rebuildBar()
	for _, b in buttons do
		b:Destroy()
	end
	table.clear(buttons)
	table.clear(selectors)
	-- v94: chunky cartoon buttons, a painted icon + the name, one colour per app
	local rowH = math.clamp(math.floor(530 / math.max(#appOrder, 1)) - 6, 34, 44)
	for i, app in appOrder do
		local b, set = Cartoon.Button({
			Parent = appBar,
			Name = app.Id,
			Text = string.upper(app.Title),
			Icon = if Icons.HasUI(app.Id) then app.Id else nil,
			Color = Cartoon.Colors[app.Id],
			LayoutOrder = i,
			Size = UDim2.new(1, -8, 0, rowH),
			IconSize = rowH - 8,
			TextSize = 14,
		})
		if not Icons.HasUI(app.Id) then
			-- apps without a cartoon icon fall back to the skill sheet
			local icon = Instance.new("ImageLabel")
			icon.BackgroundTransparency = 1
			icon.AnchorPoint = Vector2.new(0, 0.5)
			icon.Position = UDim2.new(0, 8, 0.5, 0)
			icon.Size = UDim2.fromOffset(rowH - 12, rowH - 12)
			icon.Parent = b
			Icons.SkillImage(icon, APP_ICONS[app.Id] or "Ultimate")
			local l = b:FindFirstChild("Label") :: TextLabel
			l.Position = UDim2.fromOffset(rowH + 2, 0)
			l.Size = UDim2.new(1, -rowH - 8, 1, 0)
		end
		b.Activated:Connect(function()
			showApp(app.Id)
		end)
		buttons[app.Id] = b
		selectors[app.Id] = set
	end
	refreshButtons()
end

function Tablet.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_Tablet"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 40
	gui.Enabled = false
	gui.IgnoreGuiInset = true
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- dim the game behind the tablet; clicking outside closes it
	backdrop = Instance.new("TextButton")
	backdrop.Name = "Backdrop"
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.BackgroundColor3 = Color3.fromRGB(6, 8, 6)
	backdrop.BackgroundTransparency = 1
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.Parent = gui
	backdrop.Activated:Connect(Tablet.Close)

	device = UIKit.Panel({
		Name = "Device",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = CLOSED_POS,
		Size = UDim2.fromOffset(980, 600),
		BackgroundTransparency = 0.04,
		Parent = gui,
	})
	UIKit.Stroke(device, Theme.Accent, 2, 0.15)
	local constraint = Instance.new("UISizeConstraint")
	constraint.MaxSize = Vector2.new(980, 600)
	constraint.Parent = device
	local aspect = Instance.new("UIScale")
	aspect.Parent = device
	-- Fill most of the screen: scales UP on big monitors (bigger, readable text) and down on
	-- phones, always centred.
	local function rescale()
		local vp = workspace.CurrentCamera.ViewportSize
		aspect.Scale = math.clamp(math.min((vp.X - 40) / 980, (vp.Y - 70) / 600), 0.45, 1.55)
	end
	rescale()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

	-- header strip
	local header = Instance.new("Frame")
	header.BackgroundColor3 = Color3.fromRGB(22, 25, 20)
	header.BorderSizePixel = 0
	header.Size = UDim2.new(1, 0, 0, 40)
	header.Parent = device
	UIKit.Corner(header, 10)
	local headerRule = Instance.new("Frame")
	headerRule.BackgroundColor3 = Theme.Accent
	headerRule.BorderSizePixel = 0
	headerRule.Position = UDim2.new(0, 0, 1, -2)
	headerRule.Size = UDim2.new(1, 0, 0, 3)
	headerRule.Parent = header
	Tablet._headerRule = headerRule
	-- fossils, leaves and ferns tucked around the tablet's edges (v94)
	Cartoon.Decorate(device, {
		{ "Fern", 0, 1, -14, 6, 78, -18 },
		{ "Leaf", 0, 1, 34, 16, 50, 28 },
		{ "Bone", 1, 1, -6, 12, 62, -20 },
		{ "Leaf", 1, 1, -48, 18, 46, -30 },
		{ "Ammonite", 1, 0, -54, -10, 40, 0 },
		{ "Footprint", 0, 0, 120, -8, 30, -15 },
		{ "Leaf", 0, 0, -12, 18, 44, -50 },
	}, 6)
	UIKit.Label({ Text = "CHRONOS", FontFace = Theme.Display, TextColor3 = Theme.Accent, TextSize = 13, Position = UDim2.fromOffset(16, 0), Size = UDim2.new(0, 90, 1, 0), Parent = header })
	titleLabel = UIKit.Label({ Text = "", FontFace = Theme.Display, TextColor3 = Theme.Text, TextSize = 20, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(104, 0), Size = UDim2.new(1, -170, 1, 0), Parent = header })
	local close = Instance.new("TextButton")
	close.Text = "X"
	close.FontFace = Theme.Display
	close.TextSize = 16
	close.TextColor3 = Color3.new(1, 1, 1)
	close.BackgroundColor3 = Color3.fromRGB(150, 40, 36)
	close.AnchorPoint = Vector2.new(1, 0.5)
	close.Position = UDim2.new(1, -8, 0, 20)
	close.Size = UDim2.fromOffset(30, 28)
	close.Parent = device
	UIKit.Corner(close, 6)
	close.Activated:Connect(Tablet.Close)

	appBar = Instance.new("Frame")
	appBar.BackgroundTransparency = 1
	appBar.Position = UDim2.fromOffset(10, 50)
	appBar.Size = UDim2.new(0, 148, 1, -60)
	appBar.Parent = device
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = appBar
	local barPad = Instance.new("UIPadding")
	barPad.PaddingLeft = UDim.new(0, 4)
	barPad.PaddingTop = UDim.new(0, 3)
	barPad.Parent = appBar

	content = Instance.new("Frame")
	content.Name = "Content"
	content.BackgroundColor3 = Color3.fromRGB(24, 28, 22)
	content.BackgroundTransparency = 0.1
	content.Position = UDim2.fromOffset(166, 50)
	content.Size = UDim2.new(1, -176, 1, -60)
	content.ClipsDescendants = true
	content.Parent = device
	UIKit.Corner(content, 8)

	Tablet._rebuildBar()

	require(script.Parent.Parent.Controllers.Actions).Bind("PH_Tablet", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			Tablet.Toggle()
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.Tab, Enum.KeyCode.T, Enum.KeyCode.DPadUp)
	ContextActionService:SetTitle("PH_Tablet", "Tablet")
	ContextActionService:SetPosition("PH_Tablet", UDim2.new(1, -95, 0, 70))
	-- Outpost terminals open their app (Armory, Gear, Garage, Skills, Gene Lab, Store, Codes).
	game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
		local node = prompt.Parent
		while node and node ~= workspace do
			if node:IsA("Model") and node:GetAttribute("App") then
				local app = node:GetAttribute("App")
				if app == "Codes" then
					app = "Store" -- codes live at the bottom of the Store app
				end
				if apps[app] then
					Tablet.Open(app)
				else
					require(script.Parent.NotifyUI).Toast("This terminal comes online soon.", "Info")
				end
				return
			end
			node = node.Parent
		end
	end)

	ContextActionService:BindAction("PH_Map", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			Tablet.Toggle("Map")
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.M)
	ContextActionService:BindAction("PH_Inventory", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			Tablet.Toggle("Inventory")
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.I)
	ContextActionService:BindAction("PH_TabletClose", function(_, inputState)
		if inputState == Enum.UserInputState.Begin and isOpen then
			Tablet.Close()
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.ButtonB)
end

return Tablet
