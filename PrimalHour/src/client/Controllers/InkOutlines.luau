-- InkOutlines (v128): the black cartoon outline round dinos, held weapons, gadgets, turrets, backpacks,
-- armour and vehicles in the world.
-- Each outline is a Highlight with no fill. Roblox draws at most 31 Highlights at once, and the game uses
-- some for itself (abilities, Eagle Eye, night-boss glow, mining), so this keeps a budget: it counts the
-- other Highlights and hands what is left to the closest things, your own gear first.
-- What gets one: box-rig dinos (model attribute Outline, tag "Dino") and models tagged "Ink"
-- (Shared.Modules.BlockKit.Ink: ItemModels, DeployModels, VehicleBuilder, BackpackBuilder, ArmorModels).
-- (This took over from the dino-only outline code in DinoClient, v126.)
-- v129 (phones): every Highlight costs the GPU a pass, so phones get at most 10 outlines (and only for
-- things a bit closer), low graphics settings 16, everything else 30. Dinos win a tie with props.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Device = require(script.Parent.Device)

local InkOutlines = {}

local MAX_TOTAL = 30 -- Roblox's limit is 31; keep one spare
local MIN_BUDGET = 4
local DINO_RANGE = 360
local NAME = "CartoonOutline"

-- how many outlines this device may draw, and how far out (x the normal range)
local deviceBudget, rangeScale, every = MAX_TOTAL, 1, 0.3
local function refreshDevice()
	local ok, level = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	if Device.IsMobile() then
		deviceBudget, rangeScale, every = 10, 0.6, 0.5
	elseif ok and level > 0 and level <= 4 then
		deviceBudget, rangeScale, every = 16, 0.8, 0.4
	else
		deviceBudget, rangeScale, every = MAX_TOTAL, 1, 0.3
	end
end

local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

-- v145: outlines fade from FADE_START of their reach to nothing at its end
local FADE_START = 0.55

-- roughly how far you can see through the current fog: the Atmosphere's density (day ~0.27 ->
-- ~440 studs, night/Blood Moon ~0.45 -> ~270) and Lighting.FogEnd (caves use 160)
local function visibility(): number
	local v = 2000
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo and atmo.Density > 0.01 then
		v = math.clamp(120 / atmo.Density, 140, 2000)
	end
	return math.min(v, Lighting.FogEnd)
end

local player = Players.LocalPlayer
local outlines: { [Model]: Highlight } = {}
local sizes: { [Model]: number } = {} -- how big each tagged model is (bigger = outlined from further away)
local foreign: { [Highlight]: boolean } = {}

local function isOurs(h: Highlight): boolean
	return h.Name == NAME
end

local function watchHighlights(root: Instance)
	for _, d in root:GetDescendants() do
		if d:IsA("Highlight") and not isOurs(d) then
			foreign[d] = true
		end
	end
	root.DescendantAdded:Connect(function(d)
		if d:IsA("Highlight") and not isOurs(d) then
			foreign[d] = true
		end
	end)
	root.DescendantRemoving:Connect(function(d)
		if foreign[d :: any] then
			foreign[d :: any] = nil
		end
	end)
end

local function foreignCount(): number
	local n = 0
	for h in foreign do
		if h.Parent and h.Enabled then
			n += 1
		end
	end
	return n
end

local function rangeFor(model: Model): number
	local s = sizes[model]
	if not s then
		local ok, size = pcall(function()
			return model:GetExtentsSize().Magnitude
		end)
		s = if ok then size else 4
		sizes[model] = s
	end
	-- a pistol (~2 studs) shows its outline up to ~90 studs away, a truck (~25) up to 360
	return math.clamp(s * 22, 90, DINO_RANGE)
end

-- your own gear: held in your hands, on your back, or the vehicle you sit in
local function isMine(model: Model): boolean
	local char = player.Character
	if char and model:IsDescendantOf(char) then
		return true
	end
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	return seat ~= nil and seat:IsDescendantOf(model)
end

local function update()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	-- v144: the opening cutscene's puppets carry their own outlines; nothing else shows meanwhile
	if player:GetAttribute("PH_IntroState") == "Playing" then
		for model, h in outlines do
			h:Destroy()
			outlines[model] = nil
		end
		return
	end
	local camPos = cam.CFrame.Position
	local vis = visibility()
	local near = {}
	local fade: { [Model]: number } = {}
	local function consider(model: Model, range: number, mine: boolean, weight: number)
		if not model:IsDescendantOf(workspace) then
			return -- previews inside ViewportFrames use ViewportInk instead
		end
		local ok, pivot = pcall(model.GetPivot, model)
		if not ok then
			return
		end
		local d = (pivot.Position - camPos).Magnitude
		-- v145: the outline ends where the fog/haze hides the model, so no crisp black shape floats in
		-- the fog; it fades out over the last part of that distance instead of popping
		local far = math.min(range * rangeScale, vis)
		if mine or d < far then
			table.insert(near, { Model = model, Score = if mine then d - 10000 else d * weight })
			fade[model] = if mine then 0 else math.clamp((d - far * FADE_START) / (far * (1 - FADE_START)), 0, 1)
		end
	end
	for _, m in CollectionService:GetTagged("Dino") do
		if m:IsA("Model") and m:GetAttribute("Outline") and not m:GetAttribute("Dead") then
			consider(m, DINO_RANGE, false, 0.75)
		end
	end
	for _, m in CollectionService:GetTagged("Ink") do
		if m:IsA("Model") then
			consider(m, rangeFor(m), isMine(m), 1)
		end
	end
	table.sort(near, function(a, b)
		return a.Score < b.Score
	end)
	local budget = math.max(MIN_BUDGET, math.min(deviceBudget, MAX_TOTAL - foreignCount()))
	local keep = {}
	for i = 1, math.min(#near, budget) do
		keep[near[i].Model] = true
	end
	for model, h in outlines do
		if not keep[model] or h.Parent ~= cam or not model.Parent then
			h:Destroy()
			outlines[model] = nil
		end
	end
	for model in keep do
		local target = fade[model] or 0
		local h = outlines[model]
		if not h then
			h = Instance.new("Highlight")
			h.Name = NAME
			h.FillTransparency = 1
			h.OutlineColor = Color3.new(0, 0, 0)
			h.OutlineTransparency = 1 -- fades in (no pop when a dino walks into range)
			h.DepthMode = Enum.HighlightDepthMode.Occluded -- never drawn through scenery
			h.Adornee = model
			h.Parent = cam
			outlines[model] = h
		end
		if math.abs(h.OutlineTransparency - target) > 0.02 then
			TweenService:Create(h, TweenInfo.new(every, Enum.EasingStyle.Linear), { OutlineTransparency = target }):Play()
		end
	end
end

-- v153: a quick white flash when a dino gets hit (reuses its outline Highlight, so it costs nothing
-- extra; dinos without an outline right now just skip the flash)
local flashToken: { [Model]: number } = {}
function InkOutlines.Flash(model: Model, strength: number?)
	local h = outlines[model]
	if not h or not h.Parent then
		return
	end
	local token = (flashToken[model] or 0) + 1
	flashToken[model] = token
	h.FillColor = Color3.new(1, 1, 1)
	h.FillTransparency = 1 - 0.55 * math.clamp(strength or 1, 0.3, 1)
	TweenService:Create(h, TweenInfo.new(0.14, Enum.EasingStyle.Quad), { FillTransparency = 1 }):Play()
	task.delay(0.2, function()
		if flashToken[model] == token then
			flashToken[model] = nil
		end
	end)
end

function InkOutlines.Init()
	watchHighlights(workspace)
	task.spawn(function()
		watchHighlights(player:WaitForChild("PlayerGui"))
	end)
	CollectionService:GetInstanceRemovedSignal("Ink"):Connect(function(m)
		sizes[m :: any] = nil
	end)
	task.spawn(function()
		local sinceDevice = math.huge
		while true do
			if sinceDevice > 3 then -- the graphics slider can move mid-game
				sinceDevice = 0
				pcall(refreshDevice)
			end
			local ok, err = pcall(update)
			if not ok then
				warn("[InkOutlines]", err)
			end
			task.wait(every)
			sinceDevice += every
		end
	end)
end

return InkOutlines
