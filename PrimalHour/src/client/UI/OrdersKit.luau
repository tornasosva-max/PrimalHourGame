-- OrdersKit (v159): draws the DAILY ORDERS tab of the Fishing Hut and the Pickaxe Stand (Config.Orders).
-- v161: picture cards (ShopRow): what they want, how many you have, what you get.
-- Server side: FishingService / MiningService "Orders" (make today's orders) and "Order" index (hand in).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Orders = require(Shared.Config.Orders)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local PicKit = require(UI.PicKit)
local ShopKit = require(UI.ShopKit)
local ShopRow = require(UI.ShopRow)

local player = Players.LocalPlayer

local OrdersKit = {}

local TIER_COLOR = { Color3.fromRGB(80, 170, 80), Color3.fromRGB(60, 140, 220), Color3.fromRGB(190, 90, 220) }
local asked: { [string]: number } = {}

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

-- body = the shop's scrolling list; board "Fish" | "Ore"; remote "Fishing" | "Mining"; close = closes the shop
function OrdersKit.Draw(body: Instance, board: string, remote: string, close: () -> ())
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
		ShopRow.Tip(body, 0, "Hourglass", "Getting today's orders...", Color3.fromRGB(49, 62, 159))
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

	ShopRow.Card(body, {
		Order = 0, Color = Color3.fromRGB(190, 125, 35), Pic = "Gift", Glow = Color3.fromRGB(255, 190, 60), Height = 108,
		Name = if nDone >= 3 then "ALL DONE! GREAT JOB!" else "DO ALL 3 FOR A BONUS!",
		Line = `New orders in {timeLeft()}`,
		Bar = { nDone, 3, PicKit.GO }, Pay = Orders.Bonus,
	})

	for i, o in list do
		local isDone = done[i] or done[tostring(i)]
		local have = haveOf(o)
		local color = TIER_COLOR[o.Tier] or PicKit.GO
		local want = `BRING {o.Need} {if o.Kind == "Fish" then string.upper(Orders.ItemName(o)) else PicKit.Short(o.Item)}`
		local button
		if isDone then
			button = { Text = "DONE!", Icon = "Check", Color = PicKit.MINE }
		elseif have >= o.Need then
			button = { Text = "GIVE IT!", Icon = "Gift", Color = PicKit.GO, Shine = true, OnTap = function()
				if ShopKit.Invoke(remote, "Order", i).Ok then
					PicKit.Yay({ Title = "ORDER DONE!", Sub = `+{PicKit.Num(o.Credits)} coins  +{o.Amber} amber`, Pic = "Credits", Color = Color3.fromRGB(255, 196, 40) })
				end
			end }
		else
			button = { Text = if board == "Fish" then "GO FISHING" else "GO MINING", Icon = "Target", Color = PicKit.FIND, OnTap = function()
				close()
				require(UI.FindIt).Place(if board == "Fish" then "FishBone" else o.Item, want)
			end }
		end
		ShopRow.Card(body, {
			Order = i, Id = "Order" .. i, Color = if isDone then Color3.fromRGB(62, 82, 60) else Color3.fromRGB(36, 45, 125):Lerp(color, 0.35), Glow = color, Pic = o.Item,
			Name = want, Line = Orders.Names[o.Tier],
			Bar = { if isDone then o.Need else have, o.Need, if isDone or have >= o.Need then PicKit.GO else Color3.fromRGB(255, 170, 50) },
			Pay = { Credits = o.Credits, Amber = o.Amber },
			Button = button,
		})
	end
end

return OrdersKit
