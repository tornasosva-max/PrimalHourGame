-- OrdersKit (v159): draws the DAILY ORDERS tab of the Fishing Hut and the Pickaxe Stand (Config.Orders).
-- The shop passes its own row / actionButton helpers so the cards match the rest of its panel.
-- Server side: FishingService / MiningService "Orders" (make today's orders) and "Order" index (hand in).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Orders = require(Shared.Config.Orders)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local Cartoon = require(UI.Cartoon)
local ShopKit = require(UI.ShopKit)
local UIKit = require(UI.UIKit)

local player = Players.LocalPlayer

local OrdersKit = {}

local TIER_COLOR = { Color3.fromRGB(80, 170, 80), Color3.fromRGB(60, 140, 220), Color3.fromRGB(190, 90, 220) }
local GREEN = Color3.fromRGB(70, 175, 75)

local asked: { [string]: number } = {}

local function small(parent: Instance, text: string, size: number, props: { [string]: any }?): TextLabel
	local l = UIKit.Label({ Text = text, TextSize = size, TextColor3 = Color3.fromRGB(235, 228, 210), TextWrapped = true, Parent = parent })
	for k, v in props or {} do
		(l :: any)[k] = v
	end
	return l
end

local function haveOf(o: Orders.Order): number
	if o.Kind == "Fish" then
		return ((ClientData.Get("Fishing") or {}).Fish or {})[o.Id] or 0
	end
	local pouch = (ClientData.Get("Mining") or {}).Pouch or {}
	return (pouch[o.Item] or 0) + ((ClientData.Get("Materials") or {})[o.Item] or 0)
end

local function timeLeft(): string
	local s = Orders.ResetIn()
	local h = math.floor(s / 3600)
	local m = math.floor((s % 3600) / 60)
	return if h > 0 then `{h}h {m}m` else `{m}m`
end

-- board "Fish" | "Ore"; remote "Fishing" | "Mining"; helpers = { Row = fn(order, height, color), Button = fn(parent, text, color, enabled, onClick) }
function OrdersKit.Draw(board: string, remote: string, helpers)
	local key = if board == "Fish" then "Fishing" else "Mining"
	local rec = (ClientData.Get(key) or {}).Orders
	local day = Orders.Day()
	if type(rec) ~= "table" or rec.Day ~= day then
		-- today's orders aren't made yet: ask once (the redraw comes with the data)
		if asked[board] ~= day then
			asked[board] = day
			task.spawn(function()
				pcall(function()
					require(Shared.Modules.Net).Get(remote):InvokeServer("Orders")
				end)
			end)
		end
		local r = helpers.Row(0, 60, Color3.fromRGB(90, 80, 70))
		small(r, "Getting today's orders...", 15, { Size = UDim2.fromScale(1, 1), ZIndex = 3, TextXAlignment = Enum.TextXAlignment.Center })
		return
	end
	local list = Orders.For(board, player.UserId, rec.Day, rec.Ctx or 0)
	local done = rec.Done or {}
	local nDone = 0
	for i = 1, 3 do
		if done[i] or done[tostring(i)] then
			nDone += 1
		end
	end

	local top = helpers.Row(0, 70, Color3.fromRGB(200, 140, 40))
	Cartoon.Icon(top, "Amber", 46, { Position = UDim2.fromOffset(10, 12), ZIndex = 4 })
	Cartoon.Text(top, `DAILY ORDERS  {nDone}/3`, 20, { Position = UDim2.fromOffset(66, 8), Size = UDim2.new(1, -80, 0, 26), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 })
	small(top, if nDone >= 3 then `All done! New orders in {timeLeft()}.`
		else `Bring what they ask for: Credits + AMBER (for weapon upgrades). All 3 = +{Orders.Bonus.Amber} Amber bonus. New ones in {timeLeft()}.`, 13,
		{ Position = UDim2.fromOffset(66, 34), Size = UDim2.new(1, -80, 0, 32), ZIndex = 3, TextXAlignment = Enum.TextXAlignment.Left })

	for i, o in list do
		local isDone = done[i] or done[tostring(i)]
		local have = haveOf(o)
		local color = TIER_COLOR[o.Tier] or GREEN
		local r = helpers.Row(i, 86, if isDone then Color3.fromRGB(70, 110, 70) else Color3.fromRGB(70, 60, 54):Lerp(color, 0.3))
		local medal = Cartoon.ItemMedal(r, 66, color, o.Item)
		medal.Position = UDim2.fromOffset(8, 10)
		Cartoon.Text(r, `{Orders.Names[o.Tier]}: BRING {o.Need} {string.upper(Orders.ItemName(o))}`, 17,
			{ Position = UDim2.fromOffset(84, 8), Size = UDim2.new(1, -270, 0, 24), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3, TextScaled = true })
		small(r, `You have {math.min(have, o.Need)}/{o.Need}`, 13, { Position = UDim2.fromOffset(84, 34), Size = UDim2.new(1, -270, 0, 18), ZIndex = 3, TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = if have >= o.Need then Color3.fromRGB(170, 240, 160) else Color3.fromRGB(255, 190, 160) })
		small(r, `Pays {o.Credits} CR + {o.Amber} Amber`, 13, { Position = UDim2.fromOffset(84, 54), Size = UDim2.new(1, -270, 0, 18), ZIndex = 3, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 225, 140) })
		if isDone then
			helpers.Button(r, "DONE!", GREEN, false)
		else
			helpers.Button(r, if have >= o.Need then "HAND IN" else `NEED {o.Need - have}`, Color3.fromRGB(230, 170, 40), have >= o.Need, function()
				ShopKit.Invoke(remote, "Order", i)
			end)
		end
	end
end

return OrdersKit
