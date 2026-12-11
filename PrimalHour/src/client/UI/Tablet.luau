-- Tablet: the Chronos wrist-tablet shell. Every menu is an "app" on it.
-- Apps register with Tablet.RegisterApp({ Id, Title, Order, Build(container), OnOpen?(), OnClose?() }).
-- Keys: Tab or T = toggle tablet, M = Map app. Gamepad: D-pad up. B closes.
--
-- v140 (kids found 14 tabs too much): the tablet only carries YOUR things (POCKET: map, items, pets,
-- quests, skills, settings) as big picture tiles. Every shop lives at its own stand in the world:
-- pressing E at a stand opens just that one screen (stand mode: no tab list), and walking away
-- closes it. The HUD STORE button may open the Store anywhere.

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
	Visible: (() -> boolean)?, -- v139: hidden from the app bar while this says false (Tablet.RefreshApps)
}

local apps: { [string]: App } = {}
local appOrder: { App } = {}
local built: { [string]: Frame } = {}
local buttons: { [string]: TextButton } = {}

-- v140: the apps you carry on the tablet; every other app opens only at its stand.
local POCKET = { Map = true, Inventory = true, Nursery = true, Quests = true, Skills = true, Settings = true }
-- short, kid-friendly names on the tiles
local TILE_NAMES = { Inventory = "ITEMS", Nursery = "PETS" }
Tablet.Pocket = POCKET

local gui: ScreenGui
local device: Frame
local content: Frame
local appBar: Frame
local titleLabel: TextLabel
local currentApp: string? = nil
local isOpen = false
local standMode = false -- one app opened at its stand: no tab list
local standFrom: Instance? = nil -- the stand it was opened at (walking away closes it)
local lastPocket: string? = nil
local setStandMode: (boolean) -> () = function() end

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
		if titleLabel then
			titleLabel.TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.55)
		end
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
	if POCKET[id] then
		lastPocket = id
	end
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
	if (Players.LocalPlayer:GetAttribute("TutorialStep") or 99) <= 7 then
		require(game:GetService("ReplicatedStorage").Shared.Modules.Net).Get("Tutorial"):FireServer("Opened", id)
	end
	titleLabel.Text = TILE_NAMES[id] or string.upper(app.Title)
	refreshButtons()
	if app.OnOpen then
		task.spawn(app.OnOpen)
	end
end

-- v140: a shop opened at its stand closes when you walk away from the stand
local watchToken = 0
local function watchStand(from: Instance)
	watchToken += 1
	local mine = watchToken
	task.spawn(function()
		while isOpen and standMode and standFrom == from and watchToken == mine do
			task.wait(0.4)
			local char = Players.LocalPlayer.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local at: Vector3? = nil
			if from:IsA("Model") then
				at = from:GetPivot().Position
			elseif from:IsA("BasePart") then
				at = from.Position
			end
			if hrp and at and (hrp.Position - at).Magnitude > 20 and isOpen and standMode and standFrom == from and watchToken == mine then
				Tablet.Close()
				return
			end
		end
	end)
end

-- appId nil = the tablet (your last pocket app). An app that isn't in your pocket opens alone (stand
-- mode, no tab list); `from` is the stand it was opened at.
function Tablet.Open(appId: string?, from: Instance?)
	local id = appId or lastPocket
	if not id then
		for _, app in appOrder do
			if POCKET[app.Id] then
				id = app.Id
				break
			end
		end
	end
	if not id or not apps[id] then
		return
	end
	local stand = not POCKET[id]
	if stand ~= standMode then
		setStandMode(stand)
	end
	standFrom = if stand then from else nil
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
	if stand and from then
		watchStand(from)
	end
end

function Tablet.Close()
	if not isOpen then
		return
	end
	isOpen = false
	standFrom = nil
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

local function isShown(app: App): boolean
	if not app.Visible then
		return true
	end
	local ok, shown = pcall(app.Visible)
	return not ok or shown == true
end

-- v139: show / hide apps whose Visible() changed (the REBIRTH app from Level 30).
local shownKey = ""
function Tablet.RefreshApps()
	local key = {}
	for _, app in appOrder do
		table.insert(key, if isShown(app) then "1" else "0")
	end
	local k = table.concat(key)
	if k ~= shownKey and appBar then
		Tablet._rebuildBar()
	end
end

function Tablet._rebuildBar()
	for _, b in buttons do
		b:Destroy()
	end
	table.clear(buttons)
	table.clear(selectors)
	local list = {}
	local key = {}
	for _, app in appOrder do
		local show = isShown(app)
		table.insert(key, if show then "1" else "0")
		if show and POCKET[app.Id] then
			table.insert(list, app)
		end
	end
	shownKey = table.concat(key)
	-- v140: only your own apps, as big picture tiles (icon on top, name underneath) like the HUD's
	-- launch column; the list ends above the fern in the bottom corner.
	local n = math.max(#list, 1)
	local tileH = math.clamp(math.floor((460 - 8 * (n - 1)) / n), 40, 78)
	for i, app in list do
		local b, set = Cartoon.Button({
			Parent = appBar,
			Name = app.Id,
			Text = TILE_NAMES[app.Id] or string.upper(app.Title),
			Icon = if Icons.HasUI(app.Id) then app.Id else nil,
			Color = Cartoon.Colors[app.Id],
			LayoutOrder = i,
			Size = UDim2.new(1, -10, 0, tileH),
			Vertical = true,
			IconSize = math.floor(tileH * 0.6),
			TextSize = 15,
			Corner = 12,
		})
		local medal = b:FindFirstChild("Medallion")
		if not Icons.HasUI(app.Id) and medal then
			-- apps without a cartoon icon fall back to the skill sheet
			local icon = Instance.new("ImageLabel")
			icon.BackgroundTransparency = 1
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Position = UDim2.fromScale(0.5, 0.48)
			icon.Size = UDim2.fromScale(0.7, 0.7)
			icon.ZIndex = 3
			icon.Parent = medal
			Icons.SkillImage(icon, APP_ICONS[app.Id] or "Ultimate")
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

	device = Instance.new("Frame")
	device.Name = "Device"
	device.AnchorPoint = Vector2.new(0.5, 0.5)
	device.Position = CLOSED_POS
	device.Size = UDim2.fromOffset(980, 600)
	device.BackgroundTransparency = 1
	device.Parent = gui
	local constraint = Instance.new("UISizeConstraint")
	constraint.MaxSize = Vector2.new(980, 600)
	constraint.Parent = device
	local aspect = Instance.new("UIScale")
	aspect.Parent = device
	-- v140: stand mode drops the tab column, so the device is 136 narrower (the app screen keeps
	-- exactly the same size, so no app has to lay itself out twice)
	local FULL_W, STAND_W = 980, 844
	local width = FULL_W
	-- Fill most of the screen: scales UP on big monitors (bigger, readable text) and down on
	-- phones, always centred.
	local function rescale()
		local vp = workspace.CurrentCamera.ViewportSize
		aspect.Scale = math.clamp(math.min((vp.X - 40) / width, (vp.Y - 70) / 600), 0.45, 1.55)
	end
	rescale()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

	-- v95 prehistoric look: a carved stone tablet with a wooden plank header, hanging vines,
	-- a fossil-imprint screen, bone brackets in the corners and ferns growing in.
	local Pre = Icons.Pre
	local function img(name: string, image: string, props: { [string]: any }): ImageLabel
		local i = Instance.new("ImageLabel")
		i.Name = name
		i.BackgroundTransparency = 1
		i.Image = image
		i.Interactable = false
		for k, v in props do
			(i :: any)[k] = v
		end
		i.Parent = props.Parent or device
		return i
	end
	img("Body", Pre.Frame, { ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(80, 80, 432, 432), SliceScale = 0.5, Size = UDim2.fromScale(1, 1), ZIndex = 0 })

	content = Instance.new("Frame")
	content.Name = "Content"
	content.BackgroundColor3 = Color3.fromRGB(26, 22, 18)
	content.BackgroundTransparency = 0
	content.Position = UDim2.fromOffset(160, 62)
	content.Size = UDim2.new(1, -184, 1, -86)
	content.ClipsDescendants = true
	content.Parent = device
	UIKit.Corner(content, 12)
	local cs = UIKit.Stroke(content, Cartoon.INK, 3, 0)
	cs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	img("Fossils", Pre.FossilTile, { Parent = content, ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(300, 300), Size = UDim2.fromScale(1, 1), ZIndex = 0, ImageTransparency = 0.05 })

	-- plank header with the title burnt into it
	local header = img("Header", Pre.Plank, { ScaleType = Enum.ScaleType.Slice, SliceCenter = Rect.new(48, 16, 464, 64), SliceScale = 0.6, Position = UDim2.fromOffset(18, 10), Size = UDim2.new(1, -36, 0, 46), ZIndex = 2 })
	local headerRule = Instance.new("Frame")
	headerRule.Name = "Rule"
	headerRule.BackgroundColor3 = Theme.Accent
	headerRule.BorderSizePixel = 0
	headerRule.AnchorPoint = Vector2.new(0.5, 0)
	headerRule.Position = UDim2.new(0.5, 0, 1, -3)
	headerRule.Size = UDim2.new(1, -60, 0, 4)
	headerRule.ZIndex = 3
	headerRule.Parent = header
	UIKit.Corner(headerRule, 2)
	Tablet._headerRule = headerRule
	-- vines hang from both ends of the plank, leaving the title in the middle clear
	img("VinesLeft", Pre.Vine, { ScaleType = Enum.ScaleType.Crop, Position = UDim2.fromOffset(150, -14), Size = UDim2.new(0.3, -150, 0, 76), ZIndex = 9 })
	img("VinesRight", Pre.Vine, { ScaleType = Enum.ScaleType.Crop, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -70, 0, -14), Size = UDim2.new(0.3, -70, 0, 76), ZIndex = 9 })
	local brand = UIKit.Label({ Text = "PRIMAL HOUR", FontFace = Theme.Display, TextColor3 = Color3.fromRGB(255, 196, 90), TextStrokeColor3 = Cartoon.INK, TextStrokeTransparency = 0, TextSize = 14, Position = UDim2.fromOffset(40, 0), Size = UDim2.new(0, 120, 1, 0), ZIndex = 4, Parent = header })
	_ = brand
	titleLabel = UIKit.Label({ Text = "", FontFace = Theme.Display, TextColor3 = Color3.new(1, 1, 1), TextStrokeColor3 = Cartoon.INK, TextStrokeTransparency = 0, TextSize = 26, TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.new(0.6, 0, 1, 0), ZIndex = 4, Parent = header })

	-- close: a red stone medallion with an X
	local close = Instance.new("ImageButton")
	close.Name = "Close"
	close.BackgroundTransparency = 1
	close.Image = Pre.Medallion
	close.ImageColor3 = Color3.fromRGB(235, 90, 70)
	close.AnchorPoint = Vector2.new(1, 0.5)
	close.Position = UDim2.new(1, -8, 0, 32)
	close.Size = UDim2.fromOffset(52, 52)
	close.ZIndex = 10
	close.Parent = device
	UIKit.Label({ Text = "X", FontFace = Theme.Display, TextSize = 24, TextColor3 = Color3.new(1, 1, 1), TextStrokeColor3 = Cartoon.INK, TextStrokeTransparency = 0, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 11, Parent = close })
	local closeScale = Instance.new("UIScale")
	closeScale.Parent = close
	close.MouseEnter:Connect(function()
		TweenService:Create(closeScale, TweenInfo.new(0.12, Enum.EasingStyle.Back), { Scale = 1.12 }):Play()
	end)
	close.MouseLeave:Connect(function()
		TweenService:Create(closeScale, TweenInfo.new(0.12), { Scale = 1 }):Play()
	end)
	close.Activated:Connect(Tablet.Close)

	appBar = Instance.new("Frame")
	appBar.Name = "AppBar"
	appBar.BackgroundTransparency = 1
	appBar.Position = UDim2.fromOffset(22, 64)
	appBar.Size = UDim2.new(0, 132, 1, -86)
	appBar.ZIndex = 3
	appBar.Parent = device
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = appBar
	local barPad = Instance.new("UIPadding")
	barPad.PaddingLeft = UDim.new(0, 6)
	barPad.PaddingTop = UDim.new(0, 2)
	barPad.Parent = appBar

	-- bone brackets on the screen's corners, ferns growing in from the bottom corners
	local corners = {
		{ UDim2.fromOffset(150, 52), 0 },
		{ UDim2.new(1, -16, 0, 52), 90 },
		{ UDim2.new(1, -16, 1, -16), 180 },
		{ UDim2.new(0, 150, 1, -16), 270 },
	}
	local leftCorners = {}
	for i, c in corners do
		local anchor = ({ Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(1, 1), Vector2.new(0, 1) })[i]
		local bone = img("BoneCorner", Pre.BoneCorner, { AnchorPoint = anchor, Position = c[1], Size = UDim2.fromOffset(52, 52), Rotation = c[2], ZIndex = 8 })
		if i == 1 or i == 4 then
			table.insert(leftCorners, bone)
		end
	end
	img("FernLeft", Pre.FernBig, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, -26, 1, 22), Size = UDim2.fromOffset(150, 150), ZIndex = 9 })
	img("FernRight", Pre.FernBig, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 30, 1, 26), Size = UDim2.fromOffset(130, 130), Rotation = 8, ZIndex = 9 })
	-- a few small fossils and leaves around the outside edges
	local decor = Cartoon.Decorate(device, {
		{ "Leaf", 1, 1, -150, 14, 44, -30 },
		{ "Ammonite", 0, 0, 14, 118, 40, 0 },
		{ "Footprint", 1, 0, -14, 160, 34, 20 },
		{ "Bone", 0, 1, 190, 14, 50, 12 },
	}, 9)
	local ammonite: GuiObject? = nil
	for _, d in decor:GetChildren() do
		if d:IsA("GuiObject") and d.Position.X.Scale == 0 and d.Position.Y.Offset == 118 then
			ammonite = d
		end
	end

	setStandMode = function(on: boolean)
		standMode = on
		width = if on then STAND_W else FULL_W
		device.Size = UDim2.fromOffset(width, 600)
		constraint.MaxSize = Vector2.new(width, 600)
		content.Position = UDim2.fromOffset(if on then 24 else 160, 62)
		content.Size = UDim2.new(1, if on then -48 else -184, 1, -86)
		appBar.Visible = not on
		for _, bone in leftCorners do
			bone.Position = UDim2.new(0, if on then 14 else 150, bone.Position.Y.Scale, bone.Position.Y.Offset)
		end
		if ammonite then
			ammonite.Visible = not on -- it sits where the screen's edge is in stand mode
		end
		rescale()
	end
	Tablet._rebuildBar()

	require(script.Parent.Parent.Controllers.Actions).Bind("PH_Tablet", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			Tablet.Toggle()
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.Tab, Enum.KeyCode.T, Enum.KeyCode.DPadUp)
	ContextActionService:SetTitle("PH_Tablet", "Tablet")
	ContextActionService:SetPosition("PH_Tablet", UDim2.new(1, -95, 0, 70))
	-- Outpost stands and camp terminals open their app (Armory, Gear, Garage, Skills, Gene Lab, Store,
	-- Codes, Time Machine...). v140: shops open alone (stand mode) and close when you walk away.
	game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt)
		local node = prompt.Parent
		while node and node ~= workspace do
			if node:IsA("Model") and node:GetAttribute("App") then
				local app = node:GetAttribute("App")
				if app == "Codes" then
					app = "Store" -- codes live at the bottom of the Store app
				end
				if apps[app] then
					Tablet.Open(app, node)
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
