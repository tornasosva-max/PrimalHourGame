-- Popups (v153): "one thing at a time". Cards that open by themselves (daily prize, the controls
-- card, level-up cards, the tutorial welcome card) ask here first and wait until nothing else big
-- is on screen, so a new Ranger never gets four windows stacked on top of each other.
--
-- It reads the screen instead of asking each UI (no circular requires): a big window counts as
-- "on screen" while it's visible.

local Players = game:GetService("Players")

local Controllers = script.Parent.Parent.Controllers
local State = require(Controllers.State)

local player = Players.LocalPlayer

local Popups = {}

local function shown(guiName: string, child: string?): boolean
	local pg = player:FindFirstChild("PlayerGui")
	local gui = pg and pg:FindFirstChild(guiName)
	if not gui or (gui:IsA("ScreenGui") and not gui.Enabled) then
		return false
	end
	if not child then
		return true
	end
	local c = gui:FindFirstChild(child, true)
	return c ~= nil and c:IsA("GuiObject") and c.Visible
end

-- Is something big already asking for the player's attention? `except` = the asker itself.
function Popups.Busy(except: string?): boolean
	if workspace:FindFirstChild("PH_IntroSet") or shown("PH_Intro") then
		return true -- the opening cutscene
	end
	if not player:GetAttribute("PH_Loaded") then
		return true -- still on the loading screen
	end
	if State.TabletOpen or State.Downed then
		return true
	end
	if except ~= "Daily" and shown("PH_DailySupply") then
		return true
	end
	if except ~= "Welcome" and shown("PH_Tutorial", "Card") then
		return true
	end
	if except ~= "Level" then
		local lv = player.PlayerGui:FindFirstChild("PH_LevelFx")
		if lv and lv:FindFirstChild("LevelCard", true) then
			return true
		end
	end
	if except ~= "DinoReveal" and shown("PH_DinoReveal", "BigCard") then
		return true -- (v158 NEW DINO READY / YOU ARE A ...!)
	end
	-- v168: the free T-Rex card, and nothing else pops up while you ARE the T-Rex
	if except ~= "FreeDino" and (shown("PH_FreeDino", "Card") or player:GetAttribute("DinoFree")) then
		return true
	end
	if shown("PH_Crate") or shown("PH_DinoEvolve") or shown("PH_Discovery", "FieldLog") then
		return true
	end
	return false
end

-- Waits until the screen has been free for `calm` seconds (default 1.5), then returns.
-- Gives up after `maxWait` seconds (default forever) so nothing is lost for good.
function Popups.WaitTurn(except: string?, calm: number?, maxWait: number?)
	local need = calm or 1.5
	local free = 0
	local waited = 0
	while free < need do
		local dt = task.wait(0.25)
		if player:GetAttribute("DinoFree") and except ~= "FreeDino" then
			waited = 0 -- (v168: the free T-Rex turn is never interrupted, however long you waited)
		end
		waited += dt
		if maxWait and waited > maxWait then
			return
		end
		if Popups.Busy(except) then
			free = 0
		else
			free += dt
		end
	end
end

return Popups
