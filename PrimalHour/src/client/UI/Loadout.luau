-- Loadout (v110): one simple way to put things on your quick bars, shared by the BAG (BackpackUI)
-- and the tablet's Gear screen. Changes happen right away - there is no SAVE button to forget.
--   Loadout.SlotOf(id)            -> bar slot 1-10 (1-5 gun bar, 6-10 utility bar) or nil
--   Loadout.Equip(id, opts?)      -> puts it on its bar (first empty slot, else opts.Replace, else the
--                                    slot you're holding, else the last slot); opts.Hold = also take it out
--   Loadout.Remove(id)            -> takes it off its bar
--   Loadout.IsGun(id)             -> true for guns / melee (gun bar), false for utility items

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Items = require(Shared.Modules.Items)
local Net = require(Shared.Modules.Net)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local State = require(Controllers.State)
local NotifyUI = require(UI.NotifyUI)

local Loadout = {}

local _ = Players

function Loadout.IsGun(id: string): boolean
	local info = Items.Get(id)
	return info ~= nil and info.Kind == "Weapon"
end

local function barKey(gun: boolean): string
	return if gun then "Hotbar" else "UtilityBar"
end

local function readBar(gun: boolean): { string }
	local src = ClientData.Get(barKey(gun)) or {}
	local bar = {}
	for i = 1, Items.BarSize do
		bar[i] = src[i] or ""
	end
	return bar
end

function Loadout.SlotOf(id: string): number?
	for i, v in readBar(true) do
		if v == id then
			return i
		end
	end
	for i, v in readBar(false) do
		if v == id then
			return i + Items.BarSize
		end
	end
	return nil
end

local function send(gun: boolean, bar: { string }): boolean
	local ok, res = pcall(function()
		return Net.Get("Shop"):InvokeServer(if gun then "SetHotbar" else "SetUtilityBar", nil, bar)
	end)
	if not ok or type(res) ~= "table" or not res.Ok then
		NotifyUI.Toast("Couldn't change your bar. Try again.", "Warning")
		return false
	end
	task.wait(0.15) -- let the new bar arrive
	return true
end

local function flipTo(gun: boolean)
	local okHud, HUD = pcall(require, UI.HUD)
	if okHud and HUD.SetBarPage and State.BarPage ~= (if gun then "Guns" else "Utility") then
		task.spawn(HUD.SetBarPage, if gun then "Guns" else "Utility")
	end
end

type EquipOpts = { Replace: number?, Hold: boolean?, Quiet: boolean? }

function Loadout.Equip(id: string, opts: EquipOpts?): number?
	local o = opts or {}
	local info = Items.Get(id)
	if not info then
		return nil
	end
	local gun = info.Kind == "Weapon"
	local offset = if gun then 0 else Items.BarSize
	local slot = Loadout.SlotOf(id)
	if not slot then
		local bar = readBar(gun)
		local target: number? = nil
		if o.Replace and o.Replace >= 1 and o.Replace <= Items.BarSize then
			target = o.Replace
		end
		if not target then
			for i = 1, Items.BarSize do
				if bar[i] == "" then
					target = i
					break
				end
			end
		end
		if not target then
			local active = State.ActiveSlot or 0
			target = if active > offset and active <= offset + Items.BarSize then active - offset else Items.BarSize
		end
		local old = bar[target]
		bar[target] = id
		if not send(gun, bar) then
			return nil
		end
		slot = target + offset
		if not o.Quiet then
			local oldInfo = old ~= "" and Items.Get(old)
			NotifyUI.Toast(if oldInfo then `{info.Def.Name} swapped in for the {oldInfo.Def.Name} (slot {target}).` else `{info.Def.Name} is on your bar! Slot {target}.`, "Reward")
		end
	end
	if o.Hold and slot then
		flipTo(gun)
		if State.ActiveSlot ~= slot then
			State.Set("RequestSlot", { Slot = slot, At = os.clock() })
		end
	end
	return slot
end

function Loadout.Remove(id: string): boolean
	local slot = Loadout.SlotOf(id)
	if not slot then
		return false
	end
	local gun = slot <= Items.BarSize
	local bar = readBar(gun)
	bar[if gun then slot else slot - Items.BarSize] = ""
	return send(gun, bar)
end

return Loadout
