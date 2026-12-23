-- CraftingApp (v94, rebuilt v161 "pictures first"): the screen of the Crafting Station stall in the base.
--  * tabs: HEALS & BOMBS (Config.Loot.Recipes) and ARMOUR (Config.Loot.Armor)
--  * left: picture tiles in groups: MAKE NOW (green), ALMOST (shows the one thing that's missing), LATER
--  * right: the one you tapped, big and spinning; what you need as pictures; one big button:
--    CRAFT!  or  FIND <what's missing>  (UI.FindIt puts the arrow on it, then walks you back)
-- You can look from anywhere, but crafting only works standing at the station (the server checks).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Loot = require(Shared.Config.Loot)
local Consumables = require(Shared.Config.Consumables)
local ArmorModels = require(Shared.Modules.ArmorModels)

local UI = script.Parent.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local ShopKit = require(UI.ShopKit)
local Cartoon = require(UI.Cartoon)
local PicKit = require(UI.PicKit)

local CraftingApp = {}

local list: any
local panel: any
local tab = "Kits"
local selected: { [string]: string? } = {}
local atStation = false
local watch: RBXScriptConnection?

local function nearStation(): boolean
	local char = Players.LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return hrp ~= nil and Loot.NearStation(hrp.Position)
end

local function kitModel(id: string)
	return function()
		return ShopKit.ItemModel(id)
	end
end

local function armorModel(id: string)
	return function()
		return ArmorModels.Build(id)
	end
end

local function carried(id: string): number
	return (ClientData.Get("Consumables") or {})[id] or 0
end

local function armor()
	local a = ClientData.Get("Armor") or {}
	return a.Owned or {}, a.Equipped or ""
end

-- CRAFT!, GO TO THE STATION or FIND <missing>
local function makeButton(cost, onCraft: () -> ())
	local _, ok, missing = PicKit.Cost(cost)
	if not ok and missing then
		return PicKit.FindButton(missing, cost[missing], "Crafting")
	elseif not atStation then
		return { Text = "GO CRAFT IT", Icon = "Crafting", Color = PicKit.FIND, OnTap = function()
			require(UI.FindIt).Station()
		end }
	end
	return { Text = "CRAFT!", Icon = "Crafting", Color = PicKit.GO, Shine = true, OnTap = onCraft }
end

local function findMissing(cost)
	return function(id: string)
		require(UI.FindIt).Start(id, cost[id], "Crafting")
	end
end

local function showKit(id: string)
	local r, item = Loot.Recipes[id], Consumables[id]
	local n, max = carried(id), item.MaxStack or 99
	local gives = r.Gives or 1
	local color = PicKit.Rarity(item.Rarity)
	panel:Show({
		Key = "Kit" .. id, Name = string.upper(item.Name), Color = color, Model = kitModel(id), Pic = PicKit.PicOf(id),
		Tag = if gives > 1 then `GET {gives}!` else nil,
		Facts = PicKit.KitFacts(id),
		Need = PicKit.Cost(r.Cost), OnMissing = findMissing(r.Cost),
		Button = if n >= max then { Text = `BAG FULL ({n})`, Icon = "ThumbsUp", Color = PicKit.MINE } else makeButton(r.Cost, function()
			if ShopKit.Invoke("Craft", "Kit", id).Ok then
				PicKit.Yay({ Title = `+{gives} {string.upper(item.Name)}!`, Model = kitModel(id), Pic = PicKit.PicOf(id), Color = color })
			end
		end),
	})
end

local function showArmor(id: string)
	local def = Loot.Armor[id]
	local owned, equipped = armor()
	local color = PicKit.Rarity(def.Rarity)
	local button, need
	if equipped == id then
		button = { Text = "TAKE OFF", Icon = "Armor", Color = PicKit.OFF, OnTap = function()
			ShopKit.Invoke("Craft", "Unequip", id)
		end }
	elseif owned[id] then
		button = { Text = "WEAR IT!", Icon = "Armor", Color = PicKit.GO, Shine = true, OnTap = function()
			if ShopKit.Invoke("Craft", "Equip", id).Ok then
				pcall(function()
					require(Controllers.SfxController).Fx("ArmorEquip")
				end)
			end
		end }
	else
		need = PicKit.Cost(def.Cost)
		button = makeButton(def.Cost, function()
			if ShopKit.Invoke("Craft", "Craft", id).Ok then
				PicKit.Yay({ Title = string.upper(def.Name) .. "!", Sub = `+{def.HP} HEALTH`, Model = armorModel(id), Pic = PicKit.PicOf(id), Color = color, Sound = "ArmorEquip" })
			end
		end)
	end
	panel:Show({
		Key = "Armor" .. id, Name = string.upper(def.Name), Color = color, Model = armorModel(id), Pic = PicKit.PicOf(id),
		Tag = if equipped == id then "WEARING" elseif owned[id] then "YOURS" else nil,
		TagColor = Cartoon.GREEN,
		Facts = PicKit.ArmorFacts(def),
		Need = need, OnMissing = findMissing(def.Cost),
		Button = button,
	})
end

local function select(id: string)
	selected[tab] = id
	list:Select(id)
	if tab == "Kits" then
		showKit(id)
	else
		showArmor(id)
	end
end

local GROUPS = {
	{ "Ready", "MAKE NOW!", PicKit.GO, "Check" },
	{ "Next", "ALMOST!", PicKit.ALMOST, "Hourglass" },
	{ "Later", "LATER", Color3.fromRGB(214, 172, 255), "Lock" },
}

local function render()
	if not list then
		return
	end
	local kits = tab == "Kits"
	local entries, mine = {}, {}
	local owned, equipped = armor()
	for _, id in if kits then Loot.RecipeOrder else Loot.ArmorOrder do
		if not kits and owned[id] then
			table.insert(mine, id)
		else
			table.insert(entries, { Id = id, Cost = if kits then Loot.Recipes[id].Cost else Loot.Armor[id].Cost })
		end
	end
	local state = PicKit.Sort(entries, 3)
	local first: string? = nil
	list:Begin()
	for _, g in GROUPS do
		list:Section(tab .. g[1], g[2], g[3], g[4])
		for _, e in entries do
			if state[e.Id] == g[1] then
				local id = e.Id
				local def = if kits then Consumables[id] else Loot.Armor[id]
				local n = if kits then carried(id) else 0
				local full = kits and n >= (def.MaxStack or 99)
				local _, _, missing = PicKit.Cost(e.Cost)
				first = first or id
				list:Tile({
					Id = id, Name = string.upper(def.Name), Color = PicKit.Rarity(def.Rarity),
					Model = if kits then kitModel(id) else armorModel(id), Pic = PicKit.PicOf(id),
					Look = if full then "Mine" else g[1],
					Count = if n > 0 then `x{n}` else nil,
					Missing = if g[1] == "Next" then missing else nil,
					OnTap = function()
						select(id)
					end,
				})
			end
		end
	end
	if #mine > 0 then
		list:Section("ArmorMine", "YOURS", PicKit.MINE, "Armor")
		for _, id in mine do
			local def = Loot.Armor[id]
			first = first or id
			list:Tile({
				Id = id, Name = string.upper(def.Name), Color = PicKit.Rarity(def.Rarity), Model = armorModel(id), Pic = PicKit.PicOf(id),
				Look = if equipped == id then "On" else "Mine",
				OnTap = function()
					select(id)
				end,
			})
		end
	end
	list:End()
	-- whatever is tapped stays; a new tab starts on the first thing you can make
	local id = selected[tab]
	if not list:Has(id) then
		id = first
	end
	if id then
		select(id)
	end
end

function CraftingApp.Build(container: Frame)
	local _, selectTab = Cartoon.TabRow(container, {
		{ "Kits", "HEALS & BOMBS", "Consumables" },
		{ "Armor", "ARMOUR", "Armor" },
	}, function(id)
		tab = id
		if list then
			list:Top()
			render()
		end
	end, { Position = UDim2.fromOffset(14, 4), Width = 224, Height = 44 })

	list = PicKit.List(container, { Position = UDim2.fromOffset(8, 56), Size = UDim2.new(1, -316, 1, -62), Cell = Vector2.new(144, 142) })
	panel = PicKit.Panel(container, { Position = UDim2.new(1, -298, 0, 12), Width = 288, Height = 496 })

	atStation = nearStation()
	selectTab(tab)
	ClientData.Changed:Connect(function(key)
		-- v145: redraw only while on screen (OnOpen catches up)
		if (key == "Materials" or key == "Armor" or key == "Consumables") and require(UI.Tablet).Showing("Crafting") then
			render()
		end
	end)
end

function CraftingApp.OnOpen()
	atStation = nearStation()
	selected = {} -- (start on the first thing you can make)
	render()
	-- walking up to / away from the station flips the button live
	if watch then
		watch:Disconnect()
	end
	local t = 0
	watch = RunService.Heartbeat:Connect(function(dt)
		t += dt
		if t < 0.5 then
			return
		end
		t = 0
		local now = nearStation()
		if now ~= atStation then
			atStation = now
			render()
		end
	end)
end

function CraftingApp.OnClose()
	if watch then
		watch:Disconnect()
		watch = nil
	end
end

return {
	Id = "Crafting",
	Title = "Crafting",
	Order = 4.6,
	Build = CraftingApp.Build,
	OnOpen = CraftingApp.OnOpen,
	OnClose = CraftingApp.OnClose,
}