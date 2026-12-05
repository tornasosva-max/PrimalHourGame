-- Device: one place that decides "is this a phone / tablet?" so every UI agrees.
--  Real devices: touch screen and no keyboard.
--  Studio Device Simulator reports a keyboard too, so in Studio a touch screen with a small,
--  phone-sized viewport also counts (lets us test the mobile UI in the simulator).

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Device = {}

function Device.IsMobile(): boolean
	if not UserInputService.TouchEnabled then
		return false
	end
	if not UserInputService.KeyboardEnabled then
		return true
	end
	if RunService:IsStudio() then
		local vp = workspace.CurrentCamera.ViewportSize
		return math.min(vp.X, vp.Y) < 900
	end
	return false
end

-- Phones (not tablets): the screen is short, so panels shrink further.
function Device.IsPhone(): boolean
	if not Device.IsMobile() then
		return false
	end
	local vp = workspace.CurrentCamera.ViewportSize
	return math.min(vp.X, vp.Y) < 560
end

return Device
