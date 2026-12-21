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

-- v163: one size for the game's UI on computers (phones keep their own sizes, so these are 1 there).
-- The screens were built big; a 1080p screen now shows them at 90 %, a 1366 x 768 laptop at about 74 %.
--   HudScale:  everything that stays on screen while you play (health, quick bar, cards, buttons)
--   MenuScale: windows you open (shops, tablet, tutorial pages); a little bigger so they stay readable
function Device.HudScale(): number
	if Device.IsMobile() then
		return 1
	end
	local vp = workspace.CurrentCamera.ViewportSize
	return math.clamp(math.min(vp.X / 1800, vp.Y / 1040), 0.6, 0.9)
end

function Device.MenuScale(): number
	if Device.IsMobile() then
		return 1
	end
	local vp = workspace.CurrentCamera.ViewportSize
	return math.clamp(math.min(vp.X / 1500, vp.Y / 880), 0.6, 1)
end

return Device
