-- UIKit: small builders shared by every screen.
-- v141: restyled to the cartoon look (warm clay panels with a thick dark ink outline and a glossy
-- top, rounded Fredoka text, ink-outlined big numbers). Cartoon.luau has the bigger pieces
-- (stone slabs, glossy cards, windows, stickers, ribbons, bars).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require(ReplicatedStorage.Shared.Config.Game).Theme

local UIKit = {}
UIKit.Theme = Theme

local INK = Color3.fromRGB(34, 22, 16)
UIKit.INK = INK

function UIKit.Corner(parent: Instance, radius: number?)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius or 8)
	corner.Parent = parent
	return corner
end

-- v165: a hand-cut corner set: every corner a little different, so boxes don't look machine-made.
-- (`flip` mirrors it, so neighbours don't match). For boxes only: circles keep UIKit.Corner.
function UIKit.HandCorner(parent: Instance, radius: number, flip: boolean?)
	local corner = UIKit.Corner(parent, radius)
	local a, b, c, d = 0.72, 1.3, 0.85, 1.42
	if flip then
		a, b, c, d = b, a, d, c
	end
	local function r(k: number): UDim
		return UDim.new(0, math.floor(radius * k + 0.5))
	end
	corner.TopLeftRadius, corner.TopRightRadius = r(a), r(b)
	corner.BottomRightRadius, corner.BottomLeftRadius = r(c), r(d)
	return corner
end

-- One outline per object: a second call re-colours the outline that is already there (v141: panels
-- start with an ink outline; several UIStrokes on one object don't stack).
function UIKit.Stroke(parent: Instance, color: Color3?, thickness: number?, transparency: number?)
	local stroke = parent:FindFirstChildOfClass("UIStroke")
	if not stroke then
		stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = parent
	end
	local s = stroke :: UIStroke
	s.Color = color or Theme.Accent
	s.Thickness = math.max(thickness or 2, 2)
	s.Transparency = math.min(transparency or 0.1, 0.4)
	return s
end

-- Rounded clay panel: thick ink outline, lighter top, darker bottom (v141).
function UIKit.Panel(props: { [string]: any }): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = Theme.Panel
	frame.BackgroundTransparency = 0.06
	frame.BorderSizePixel = 0
	for key, value in props do
		(frame :: any)[key] = value
	end
	UIKit.HandCorner(frame, 12)
	local sheen = Instance.new("UIGradient")
	sheen.Rotation = 90
	sheen.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(246, 240, 236)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(222, 206, 204)),
	})
	sheen.Parent = frame
	local ink = Instance.new("UIStroke")
	ink.Name = "Ink"
	ink.Color = INK
	ink.Thickness = 2.5
	ink.Transparency = 0.05
	ink.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ink.Parent = frame
	return frame
end

-- v141: the old scanline overlay is gone (it was the "tech" look, and 60 frames each); kept as an
-- empty holder so callers still work.
function UIKit.Scanlines(parent: GuiObject, _spacing: number?)
	local holder = Instance.new("Frame")
	holder.Name = "Scanlines"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.Visible = false
	holder.Parent = parent
	return holder
end

-- Text label. Big text (18+) gets the dark ink outline unless the caller sets its own (v141).
function UIKit.Label(props: { [string]: any }): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.TextColor3 = Theme.Text
	label.FontFace = Theme.Mono
	label.TextScaled = false
	label.TextSize = 16
	label.TextXAlignment = Enum.TextXAlignment.Left
	for key, value in props do
		(label :: any)[key] = value
	end
	if props.TextStrokeTransparency == nil and label.TextSize >= 18 and not label.TextScaled then
		label.TextStrokeColor3 = INK
		label.TextStrokeTransparency = 0.25
	end
	return label
end

local function circle(parent: Instance, size: number, color: Color3, position: UDim2?, z: number?): Frame
	local c = Instance.new("Frame")
	c.AnchorPoint = Vector2.new(0.5, 0.5)
	c.Position = position or UDim2.fromScale(0.5, 0.5)
	c.Size = UDim2.fromOffset(size, size)
	c.BackgroundColor3 = color
	c.BorderSizePixel = 0
	c.ZIndex = z or 2
	UIKit.Corner(c, size)
	c.Parent = parent
	return c
end

-- Draws a phase icon (Sun / Dusk / Moon / BloodMoon) out of frames, no image assets needed.
-- `background` is the color behind the icon (used to cut the moon's crescent).
function UIKit.PhaseIcon(parent: Instance, kind: string, size: number, background: Color3): Frame
	local holder = Instance.new("Frame")
	holder.Name = "PhaseIcon"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(size, size)
	holder.Parent = parent

	if kind == "Sun" or kind == "Dusk" then
		local color = if kind == "Sun" then Color3.fromRGB(255, 196, 60) else Color3.fromRGB(255, 110, 70)
		local clip = holder
		if kind == "Dusk" then
			-- Half-set sun: clip the lower half, add a horizon line.
			clip = Instance.new("Frame")
			clip.BackgroundTransparency = 1
			clip.Size = UDim2.fromScale(1, 0.62)
			clip.ClipsDescendants = true
			clip.Parent = holder
			local horizon = Instance.new("Frame")
			horizon.BackgroundColor3 = color
			horizon.BorderSizePixel = 0
			horizon.Position = UDim2.fromScale(0, 0.64)
			horizon.Size = UDim2.new(1, 0, 0, 2)
			horizon.Parent = holder
		end
		for i = 0, 7 do
			local ray = Instance.new("Frame")
			ray.AnchorPoint = Vector2.new(0.5, 0.5)
			ray.Position = UDim2.fromOffset(size / 2, size / 2)
			ray.Size = UDim2.fromOffset(size * 0.9, math.max(2, size * 0.06))
			ray.Rotation = i * 22.5
			ray.BackgroundColor3 = color
			ray.BackgroundTransparency = 0.35
			ray.BorderSizePixel = 0
			ray.ZIndex = 1
			ray.Parent = clip
		end
		circle(clip, size * 0.56, color, UDim2.fromOffset(size / 2, size / 2), 2)
		circle(clip, size * 0.44, color:Lerp(Color3.new(1, 1, 1), 0.35), UDim2.fromOffset(size / 2, size / 2), 3)
	elseif kind == "Moon" or kind == "BloodMoon" then
		local color = if kind == "Moon" then Color3.fromRGB(210, 224, 255) else Color3.fromRGB(230, 40, 50)
		local moon = circle(holder, size * 0.7, color, nil, 2)
		if kind == "BloodMoon" then
			UIKit.Stroke(moon, Color3.fromRGB(255, 60, 60), 3, 0.3)
		else
			circle(holder, size * 0.6, background, UDim2.fromScale(0.68, 0.38), 3) -- crescent cut
		end
	end
	return holder
end

return UIKit
