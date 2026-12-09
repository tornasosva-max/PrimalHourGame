-- InkOutlines (v128): the black cartoon outline round dinos, held weapons, gadgets, turrets, backpacks,
-- armour and vehicles in the world.
-- Each outline is a Highlight with no fill. Roblox draws at most 31 Highlights at once, and the game uses
-- some for itself (abilities, Eagle Eye, night-boss glow, mining), so this keeps a budget: it counts the
-- other Highlights and hands what is left to the closest things, your own gear first.
-- What gets one: box-rig dinos (model attribute Outline, tag "Dino") and models tagged "Ink"
-- (Shared.Modules.BlockKit.Ink: ItemModels, DeployModels, VehicleBuilder, BackpackBuilder, ArmorModels).
-- (This took over from the dino-only outline code in DinoClient, v126.)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local InkOutlines = {}

local MAX_TOTAL = 30 -- Roblox's limit is 31; keep one spare
local MIN_BUDGET = 4
local DINO_RANGE = 360
local NAME = "CartoonOutline"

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
	local camPos = cam.CFrame.Position
	local near = {}
	local function consider(model: Model, range: number, mine: boolean)
		if not model:IsDescendantOf(workspace) then
			return -- previews inside ViewportFrames use ViewportInk instead
		end
		local ok, pivot = pcall(model.GetPivot, model)
		if not ok then
			return
		end
		local d = (pivot.Position - camPos).Magnitude
		if mine or d < range then
			table.insert(near, { Model = model, Score = if mine then d - 10000 else d })
		end
	end
	for _, m in CollectionService:GetTagged("Dino") do
		if m:IsA("Model") and m:GetAttribute("Outline") and not m:GetAttribute("Dead") then
			consider(m, DINO_RANGE, false)
		end
	end
	for _, m in CollectionService:GetTagged("Ink") do
		if m:IsA("Model") then
			consider(m, rangeFor(m), isMine(m))
		end
	end
	table.sort(near, function(a, b)
		return a.Score < b.Score
	end)
	local budget = math.max(MIN_BUDGET, MAX_TOTAL - foreignCount())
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
		if not outlines[model] then
			local h = Instance.new("Highlight")
			h.Name = NAME
			h.FillTransparency = 1
			h.OutlineColor = Color3.new(0, 0, 0)
			h.OutlineTransparency = 0
			h.DepthMode = Enum.HighlightDepthMode.Occluded
			h.Adornee = model
			h.Parent = cam
			outlines[model] = h
		end
	end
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
		while true do
			local ok, err = pcall(update)
			if not ok then
				warn("[InkOutlines]", err)
			end
			task.wait(0.3)
		end
	end)
end

return InkOutlines
