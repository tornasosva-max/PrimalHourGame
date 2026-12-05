-- UIKit: small builders for the "Chronos wrist-tablet" look
-- (dark olive panels, safety-orange accents, rounded tech frames, mono numbers).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require(ReplicatedStorage.Shared.Config.Game).Theme

local UIKit = {}
UIKit.Theme = Theme

function UIKit.Corner(parent: Instance, radius: number?)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius or 8)
	corner.Parent = parent
	return corner
end

function UIKit.Stroke(parent: Instance, color: Color3?, thickness: number?, transparency: number?)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or Theme.Accent
	stroke.Thickness = thickness or 1.5
	stroke.Transparency = transparency or 0.2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

-- Rounded panel with a subtle vertical sheen.
function UIKit.Panel(props: { [string]: any }): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = Theme.Panel
	frame.BackgroundTransparency = 0.12
	frame.BorderSizePixel = 0
	for key, value in props do
		(frame :: any)[key] = value
	end
	UIKit.Corner(frame, 10)
	local sheen = Instance.new("UIGradient")
	sheen.Rotation = 90
	sheen.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 180))
	sheen.Parent = frame
	return frame
end

-- Faint horizontal scanlines over a frame.
function UIKit.Scanlines(parent: GuiObject, spacing: number?)
	local holder = Instance.new("Frame")
	holder.Name = "Scanlines"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.ClipsDescendants = true
	holder.ZIndex = (parent.ZIndex or 1) + 5
	holder.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, spacing or 3)
	layout.Parent = holder
	for _ = 1, 60 do
		local line = Instance.new("Frame")
		line.BackgroundColor3 = Color3.new(0, 0, 0)
		line.BackgroundTransparency = 0.88
		line.BorderSizePixel = 0
		line.Size = UDim2.new(1, 0, 0, 1)
		line.ZIndex = holder.ZIndex
		line.Parent = holder
	end
	return holder
end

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
