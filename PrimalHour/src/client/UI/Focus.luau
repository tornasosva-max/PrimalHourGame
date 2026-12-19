-- Focus (v114): minigame focus mode. While a minigame runs (mining strike, fishing reel), every other
-- screen (HUD, quick bar, buttons, phone joystick...) fades smoothly out of the way and only the
-- minigame stays. When it ends they fade back in.
--   Focus.Enter(key, keep)   keep = { [ScreenGui name] = true } that stay on screen
--   Focus.Exit(key)
-- How: each hidden ScreenGui's GuiObjects fade their transparencies to 1 (one RenderStepped loop),
-- then the gui is disabled and every value is put straight back while nobody can see it. Coming
-- back, the live values are read again, set to 1, the gui is enabled and they fade up to them. So
-- nothing is ever left half-transparent, even if the HUD changed something in the meantime.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local State = require(script.Parent.Parent.Controllers.State)

local Focus = {}

local player = Players.LocalPlayer
local FADE = 0.32

-- guis that never fade (the loading screen, toasts that explain what happened, admin tools)
local ALWAYS = {
	PH_Notify = true, PH_PickupFeed = true, PH_Loading = true, PH_Admin = true, PH_Debug = true, Freecam = true,
	PH_LowHealth = true, PH_HitFX = true, PH_Downed = true, PH_BossFx = true, PH_UltimateFx = true,
}

local active: { [string]: { [string]: boolean } } = {}
local hidden: { [ScreenGui]: boolean } = {}
local fading: { [ScreenGui]: { any } } = {}

type Entry = { Obj: Instance, Prop: string, Base: number }

local PROPS = {
	TextLabel = { "BackgroundTransparency", "TextTransparency", "TextStrokeTransparency" },
	TextButton = { "BackgroundTransparency", "TextTransparency", "TextStrokeTransparency" },
	TextBox = { "BackgroundTransparency", "TextTransparency", "TextStrokeTransparency" },
	ImageLabel = { "BackgroundTransparency", "ImageTransparency" },
	ImageButton = { "BackgroundTransparency", "ImageTransparency" },
	Frame = { "BackgroundTransparency" },
	ScrollingFrame = { "BackgroundTransparency", "ScrollBarImageTransparency" },
	CanvasGroup = { "GroupTransparency" },
	ViewportFrame = { "BackgroundTransparency", "ImageTransparency" },
	UIStroke = { "Transparency" },
}

local function collect(gui: ScreenGui): { Entry }
	local list = {}
	for _, d in gui:GetDescendants() do
		local props = PROPS[d.ClassName]
		if props then
			for _, p in props do
				local v = (d :: any)[p]
				if type(v) == "number" and v < 1 then
					table.insert(list, { Obj = d, Prop = p, Base = v })
				end
			end
		end
	end
	return list
end

local function apply(list: { Entry }, k: number)
	-- k = 0: own values, k = 1: invisible
	for _, e in list do
		if e.Obj.Parent then
			(e.Obj :: any)[e.Prop] = e.Base + (1 - e.Base) * k
		end
	end
end

local function keepSet(): { [string]: boolean }
	local keep = table.clone(ALWAYS)
	for _, k in active do
		for name in k do
			keep[name] = true
		end
	end
	return keep
end

local function run(fadeOut: boolean, guis: { ScreenGui })
	local lists = {}
	for _, g in guis do
		-- a fade still running on this gui: put its own values back first
		local old = fading[g]
		if old then
			apply(old, 0)
		end
		local list = collect(g)
		lists[g] = list
		fading[g] = list
		if not fadeOut then
			apply(list, 1)
			g.Enabled = true
		end
	end
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = math.clamp((os.clock() - t0) / FADE, 0, 1)
		local e = t * t * (3 - 2 * t)
		local k = if fadeOut then e else 1 - e
		for g, list in lists do
			if fading[g] == list then
				apply(list, k)
			else
				lists[g] = nil -- a newer fade took this gui over
			end
		end
		if t >= 1 then
			conn:Disconnect()
			for g, list in lists do
				if fading[g] == list then
					fading[g] = nil
				end
			end
			if fadeOut then
				for g, list in lists do
					if hidden[g] then
						g.Enabled = false
					end
					apply(list, 0) -- back to their own values while switched off
				end
			else
				for _, list in lists do
					apply(list, 0)
				end
			end
		end
	end)
end

local function refresh()
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return
	end
	local want = next(active) ~= nil
	if want then
		local keep = keepSet()
		local toHide = {}
		for _, g in pg:GetChildren() do
			if g:IsA("ScreenGui") and g.Enabled and not keep[g.Name] and not hidden[g] then
				hidden[g] = true
				table.insert(toHide, g)
			end
		end
		-- a gui that is now kept (a second focus asked for it) comes back
		local toShow = {}
		for g in hidden do
			if keep[g.Name] then
				hidden[g] = nil
				table.insert(toShow, g)
			end
		end
		if #toHide > 0 then
			run(true, toHide)
		end
		if #toShow > 0 then
			run(false, toShow)
		end
		pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
		end)
	else
		local toShow = {}
		for g in hidden do
			if g.Parent then
				table.insert(toShow, g)
			end
		end
		table.clear(hidden)
		if #toShow > 0 then
			run(false, toShow)
		end
		pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, not State.HideUI)
		end)
	end
end

function Focus.Enter(key: string, keep: { [string]: boolean }?)
	active[key] = keep or {}
	refresh()
end

function Focus.Exit(key: string)
	if active[key] then
		active[key] = nil
		refresh()
	end
end

function Focus.IsActive(): boolean
	return next(active) ~= nil
end

-- dying / respawning ends every focus
player.CharacterAdded:Connect(function()
	if next(active) then
		table.clear(active)
		refresh()
	end
end)

return Focus
