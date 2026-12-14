-- FullBleed (v149): full-screen tints and backdrops reach the real screen edges on notched phones.
--
-- A ScreenGui keeps its contents out of the phone's notch / rounded corners (CoreUISafeInsets) and also
-- clips them to the safe area, so a "whole screen" red Downed tint, a damage flash or a menu's dark
-- backdrop stopped short of the edges, leaving bright strips down both sides.
-- This watches every ScreenGui in PlayerGui. A full-screen frame sitting straight in a ScreenGui
-- (size 1x1 scale, at 0,0) gets, once it actually shows a colour or an image:
--   * the ScreenGui's clipping to the safe area turned off,
--   * stretched out past the safe area to the real screen edges,
--   * a UIPadding of exactly that much, so everything inside it stays where it was.
-- Transparent containers are left alone (nothing to see), so HUD layouts don't move.

local Players = game:GetService("Players")

local FullBleed = {}

local player = Players.LocalPlayer
local full = { Pos = Vector2.zero, Size = Vector2.zero }
local tracked: { [GuiObject]: boolean } = {} -- frame -> applied
local applyAll: () -> ()

local function isFullScreen(g: GuiObject): boolean
	return g.Size == UDim2.fromScale(1, 1) and g.Position == UDim2.new() and g.AnchorPoint == Vector2.zero
		or (tracked[g] ~= nil and g.AnchorPoint == Vector2.zero)
end

local function showsSomething(g: GuiObject): boolean
	if g.BackgroundTransparency < 1 then
		return true
	end
	if (g:IsA("ImageLabel") or g:IsA("ImageButton")) and (g :: any).Image ~= "" and (g :: any).ImageTransparency < 1 then
		return true
	end
	return false
end

local function padding(g: GuiObject): UIPadding
	local p = g:FindFirstChildOfClass("UIPadding")
	if p and p.Name ~= "PH_Bleed" and p:GetAttribute("PH_BaseL") == nil then
		-- the frame had its own padding: remember it, ours goes on top
		p:SetAttribute("PH_BaseL", p.PaddingLeft.Offset)
		p:SetAttribute("PH_BaseT", p.PaddingTop.Offset)
		p:SetAttribute("PH_BaseR", p.PaddingRight.Offset)
		p:SetAttribute("PH_BaseB", p.PaddingBottom.Offset)
	end
	if not p then
		p = Instance.new("UIPadding")
		p.Name = "PH_Bleed"
		p.Parent = g
	end
	return p :: UIPadding
end

-- Stretches one frame to the real screen edges (or puts it back to normal when there is no inset).
local function apply(g: GuiObject)
	local gui = g:FindFirstAncestorOfClass("ScreenGui")
	if not gui or full.Size.X <= 0 then
		return
	end
	-- the area the ScreenGui itself lays out in (= where a plain 1x1 frame would sit)
	local pos = g.AbsolutePosition - Vector2.new(g.Position.X.Offset, g.Position.Y.Offset)
	local size = g.AbsoluteSize - Vector2.new(g.Size.X.Offset, g.Size.Y.Offset)
	local l = math.max(0, math.floor(pos.X - full.Pos.X + 0.5))
	local t = math.max(0, math.floor(pos.Y - full.Pos.Y + 0.5))
	local r = math.max(0, math.floor(full.Pos.X + full.Size.X - (pos.X + size.X) + 0.5))
	local b = math.max(0, math.floor(full.Pos.Y + full.Size.Y - (pos.Y + size.Y) + 0.5))
	if l + t + r + b == 0 and not tracked[g] then
		return
	end
	tracked[g] = true
	gui.ClipToDeviceSafeArea = false
	g.Position = UDim2.fromOffset(-l, -t)
	g.Size = UDim2.new(1, l + r, 1, t + b)
	local p = padding(g)
	p.PaddingLeft = UDim.new(0, (p:GetAttribute("PH_BaseL") or 0) + l)
	p.PaddingTop = UDim.new(0, (p:GetAttribute("PH_BaseT") or 0) + t)
	p.PaddingRight = UDim.new(0, (p:GetAttribute("PH_BaseR") or 0) + r)
	p.PaddingBottom = UDim.new(0, (p:GetAttribute("PH_BaseB") or 0) + b)
end

local function watchFrame(g: Instance)
	if not g:IsA("GuiObject") or tracked[g] ~= nil or not isFullScreen(g) then
		return
	end
	tracked[g] = false
	local function check()
		if tracked[g] == false and showsSomething(g) then
			task.defer(apply, g) -- (after the layout has settled)
		end
	end
	check()
	g:GetPropertyChangedSignal("BackgroundTransparency"):Connect(check)
	if g:IsA("ImageLabel") or g:IsA("ImageButton") then
		g:GetPropertyChangedSignal("ImageTransparency"):Connect(check)
		g:GetPropertyChangedSignal("Image"):Connect(check)
	end
	g.Destroying:Connect(function()
		tracked[g] = nil
	end)
end

local function watchGui(gui: Instance)
	if not gui:IsA("ScreenGui") or gui.Name == "PH_BleedProbe" or gui.ScreenInsets == Enum.ScreenInsets.None and not gui.ClipToDeviceSafeArea then
		return
	end
	for _, c in gui:GetChildren() do
		watchFrame(c)
	end
	gui.ChildAdded:Connect(watchFrame)
end

function FullBleed.Init()
	local pg = player:WaitForChild("PlayerGui")
	-- a probe for where the real screen edges are
	local probeGui = Instance.new("ScreenGui")
	probeGui.Name = "PH_BleedProbe"
	probeGui.ResetOnSpawn = false
	probeGui.IgnoreGuiInset = true
	probeGui.ScreenInsets = Enum.ScreenInsets.None
	probeGui.ClipToDeviceSafeArea = false
	probeGui.DisplayOrder = -100
	local probe = Instance.new("Frame")
	probe.BackgroundTransparency = 1
	probe.Size = UDim2.fromScale(1, 1)
	probe.Parent = probeGui
	probeGui.Parent = pg
	local function measure()
		full.Pos, full.Size = probe.AbsolutePosition, probe.AbsoluteSize
		applyAll()
	end
	probe:GetPropertyChangedSignal("AbsoluteSize"):Connect(measure)
	probe:GetPropertyChangedSignal("AbsolutePosition"):Connect(measure)
	task.defer(measure)

	for _, gui in pg:GetChildren() do
		watchGui(gui)
	end
	pg.ChildAdded:Connect(watchGui)
end

applyAll = function()
	for g, applied in tracked do
		if applied then
			task.defer(apply, g)
		end
	end
end

return FullBleed
