-- Lanes (v167): the middle of the screen, shared. The day/night banner, the "now entering" card, the
-- level-up card and the little messages all want the same spot under the dial, so they ask here:
--   Lanes.Blocked(me)      is a menu, or somebody else's big card, up right now?
--   Lanes.Top(gui, half)   how far down (in that gui's own pixels) the first free line is
-- It reads the screen, so no UI has to know about another one.

local Players = game:GetService("Players")

local Controllers = script.Parent.Parent.Controllers
local State = require(Controllers.State)
local MOBILE = require(Controllers.Device).IsMobile()

local player = Players.LocalPlayer

local Lanes = {}

local KEEP = { AltHeld = true, AdminPanel = true, DebugPanel = true }
-- always at the top of the screen
local HUD = {
	{ "PH_Phase", "PhaseDial" },
	{ "PH_RunHud", "Day" }, -- (v175: the survival place)
	{ "PH_HUD", "Root", "Compass" },
	{ "PH_BossBar", "BossBar" },
	{ "PH_Tutorial", "Tracker" },
	{ "PH_Tutorial", "JourneyPill" },
}
-- big cards that come and go
local CARDS = {
	{ "PH_Phase", "PhaseBanner" },
	{ "PH_BiomeBanner", "BiomeBanner" },
	{ "PH_LevelFx", "LevelCard", "Plate" },
}

local function find(path: { string }, upTo: number?): Instance?
	local node: Instance? = player:FindFirstChild("PlayerGui")
	for i = 1, upTo or #path do
		node = node and node:FindFirstChild(path[i])
	end
	return node
end

function Lanes.Blocked(me: string?): boolean
	if State.TabletOpen or State.Downed or State.Cinematic or State.MouseFreeExcept(KEEP) then
		return true
	end
	for _, path in CARDS do
		-- (phones: the biome card is a strip low on the screen, in nobody's way)
		local apart = MOBILE and (path[2] == "BiomeBanner" or me == "BiomeBanner")
		if path[2] ~= me and not apart and find(path, 2) then
			return true
		end
	end
	return false
end

function Lanes.Top(gui: ScreenGui, half: number, cards: boolean?): number
	local top = gui.AbsolutePosition.Y
	local mid = gui.AbsolutePosition.X + gui.AbsoluteSize.X / 2
	local bottom = top
	local function look(list)
		for _, path in list do
			local node = find(path)
			if node and node:IsA("GuiObject") and node.Visible and node.AbsoluteSize.Y > 0 then
				local x, w = node.AbsolutePosition.X, node.AbsoluteSize.X
				if x < mid + half and x + w > mid - half and not (MOBILE and path[2] == "BiomeBanner") then
					bottom = math.max(bottom, node.AbsolutePosition.Y + node.AbsoluteSize.Y)
				end
			end
		end
	end
	look(HUD)
	if cards then
		look(CARDS)
	end
	return math.floor(bottom - top)
end

return Lanes
