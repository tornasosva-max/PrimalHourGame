-- PlainPrompt (v175): the small [E] pill of the survival place, in place of Roblox's big grey bubble.
-- Every ProximityPrompt in the world gets it (chests, workbench, trader, raid buttons, a friend who is down).
-- On a phone you tap the pill itself. Prompts called "Take" have no pill: the label over the thing says it.

local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")

local Plain = require(script.Parent.Plain)

local PlainPrompt = {}

local shown: { [ProximityPrompt]: () -> () } = {}
local gui: ScreenGui

local PAD = { ButtonX = "X", ButtonY = "Y", ButtonA = "A", ButtonB = "B" }

local function show(prompt: ProximityPrompt, input: Enum.ProximityPromptInputType)
	local host = prompt.Parent
	if prompt.Name == "Take" or shown[prompt] or not host or not (host:IsA("BasePart") or host:IsA("Attachment")) then
		return
	end
	local touch = input == Enum.ProximityPromptInputType.Touch
	local k = Plain.Scale()
	local board = Instance.new("BillboardGui")
	board.Name = "Prompt"
	board.Adornee = host
	board.AlwaysOnTop = true
	board.Active = true
	board.ClipsDescendants = false
	board.LightInfluence = 0
	board.Size = UDim2.fromOffset(190 * k, 40 * k)
	board.ResetOnSpawn = false

	local pill = Plain.Button(board, 99, Plain.DARK, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, if touch then 38 else 32), BackgroundTransparency = 0.3, AutoButtonColor = false, ClipsDescendants = true,
	})
	local fit = Instance.new("UIScale")
	fit.Scale = k
	fit.Parent = pill
	local fill = Plain.Box(pill, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Plain.GREEN, BackgroundTransparency = 0.35 })
	Plain.Corner(fill, 99)
	local row = Plain.Box(pill, { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), ZIndex = 2 })
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 7)
	list.Parent = row
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, if touch then 14 else 5), UDim.new(0, 14)
	pad.Parent = row
	if not touch then
		local key = if input == Enum.ProximityPromptInputType.Gamepad
			then (PAD[prompt.GamepadKeyCode.Name] or "X")
			else prompt.KeyboardKeyCode.Name
		local cap = Plain.Glass(row, 99, { Size = UDim2.fromOffset(23, 23), BackgroundColor3 = Plain.WHITE, BackgroundTransparency = 0, LayoutOrder = 1 })
		local letter = Plain.Text(cap, key, 15, { Size = UDim2.fromScale(1, 1), TextColor3 = Plain.DARK })
		letter:FindFirstChildOfClass("UIStroke"):Destroy()
	end
	local word = Plain.Text(row, prompt.ActionText, 15, { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })

	local links: { RBXScriptConnection } = {}
	table.insert(links, prompt:GetPropertyChangedSignal("ActionText"):Connect(function()
		word.Text = prompt.ActionText
	end))
	-- hold it: the pill fills up green
	local tween: Tween? = nil
	table.insert(links, prompt.PromptButtonHoldBegan:Connect(function()
		if prompt.HoldDuration > 0 then
			tween = TweenService:Create(fill, TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) })
			;(tween :: Tween):Play()
		end
	end))
	table.insert(links, prompt.PromptButtonHoldEnded:Connect(function()
		if tween then
			tween:Cancel()
			tween = nil
		end
		fill.Size = UDim2.fromScale(0, 1)
	end))
	local holding = false
	table.insert(links, pill.InputBegan:Connect(function(i)
		if (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1) and i.UserInputState ~= Enum.UserInputState.Change then
			holding = true
			prompt:InputHoldBegin()
		end
	end))
	table.insert(links, pill.InputEnded:Connect(function(i)
		if holding and (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1) then
			holding = false
			prompt:InputHoldEnd()
		end
	end))
	board.Parent = gui
	shown[prompt] = function()
		if holding then
			prompt:InputHoldEnd()
		end
		for _, c in links do
			c:Disconnect()
		end
		board:Destroy()
	end
end

local function hide(prompt: ProximityPrompt)
	local close = shown[prompt]
	if close then
		shown[prompt] = nil
		close()
	end
end

function PlainPrompt.Init()
	gui = Plain.Gui("PH_Prompts", 4)
	local function take(d: Instance)
		if d:IsA("ProximityPrompt") then
			d.Style = Enum.ProximityPromptStyle.Custom
		end
	end
	for _, d in workspace:GetDescendants() do
		take(d)
	end
	workspace.DescendantAdded:Connect(take)
	ProximityPromptService.PromptShown:Connect(show)
	ProximityPromptService.PromptHidden:Connect(hide)
end

return PlainPrompt