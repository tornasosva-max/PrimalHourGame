-- InventoryApp (v92, rebuilt v161 "pictures first"): everything you've collected.
--  * MY STUFF: a painted picture and a number for each material you have. Tap one: where it comes from,
--    what you can make with it, and a GET MORE button (UI.FindIt puts the arrow on it).
--    Things you haven't found yet are dark shapes at the bottom, like a sticker album.
--  * ARMOUR: what you own (tap to wear) and the next ones to make.
-- The server (LootService, "Craft" remote) checks everything.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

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

local InventoryApp = {}

local list: any
local panel: any
local tab = "Stuff"
local selected: { [string]: string? } = {}

local function armor()
	local a = ClientData.Get("Armor") or {}
	return a.Owned or {}, a.Equipped or ""
end

local function armorModel(id: string)
	return function()
		return ArmorModels.Build(id)
	end
end

-- the first few things a material goes into
local function usedFor(id: string): { string }
	local out = {}
	for _, kid in Loot.RecipeOrder do
		if Loot.Recipes[kid].Cost[id] and #out < 2 then
			table.insert(out, Consumables[kid].Name)
		end
	end
	for _, aid in Loot.ArmorOrder do
		if Loot.Armor[aid].Cost[id] and #out < 2 then
			table.insert(out, Loot.Armor[aid].Name)
		end
	end
	return out
end

local function showMaterial(id: string)
	local def = Loot.Materials[id]
	local n = PicKit.Have(id)
	local w = require(UI.FindIt).Where(id)
	local uses = usedFor(id)
	panel:Show({
		Key = "Mat" .. id .. tostring(n > 0), Name = string.upper(def.Name), Color = def.Color, Pic = id,
		Tag = if n > 0 then `x{n}` else "NEW!",
		TagColor = if n > 0 then Cartoon.GREEN else nil,
		Facts = { { w.Icon, string.upper(w.Short) } },
		Note = if #uses > 0 then `Makes: {table.concat(uses, ", ")}` elseif def.Mining then "Makes pickaxes and crystal guns" elseif def.Fishing then "Makes fishing rods" else nil,
		Button = { Text = if n > 0 then "GET MORE" else "FIND IT", Icon = w.Icon, Color = PicKit.FIND, OnTap = function()
			require(UI.FindIt).Start(id)
		end },
	})
end

local function showArmor(id: string)
	local def = Loot.Armor[id]
	local owned, equipped = armor()
	local need, missing, button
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
		need, _, missing = PicKit.Cost(def.Cost)
		button = if missing then PicKit.FindButton(missing, def.Cost[missing], "Crafting") else { Text = "GO CRAFT IT", Icon = "Crafting", Color = PicKit.GO, Shine = true, OnTap = function()
			require(UI.FindIt).Station()
		end }
	end
	panel:Show({
		Key = "Armor" .. id, Name = string.upper(def.Name), Color = PicKit.Rarity(def.Rarity), Model = armorModel(id), Pic = PicKit.PicOf(id),
		Tag = if equipped == id then "WEARING" elseif owned[id] then "YOURS" else nil,
		TagColor = Cartoon.GREEN,
		Facts = PicKit.ArmorFacts(def),
		Note = if def.Rebirth and owned[id] then "Gets stronger when you level up!" else nil,
		Need = need,
		OnMissing = function(mid: string)
			require(UI.FindIt).Start(mid, def.Cost[mid], "Crafting")
		end,
		Button = button,
	})
end

local function select(id: string)
	selected[tab] = id
	list:Select(id)
	if tab == "Stuff" then
		showMaterial(id)
	else
		showArmor(id)
	end
end

local function materialTile(id: string, n: number)
	local def = Loot.Materials[id]
	list:Tile({
		Id = id, Name = string.upper(def.Name), Pic = id, Color = def.Color,
		Look = if n > 0 then "Plain" else "Later",
		Count = if n > 0 then `x{n}` else nil,
		OnTap = function()
			select(id)
		end,
	})
end

local function renderStuff(): string?
	local first: string? = nil
	list:Section("Have", "YOU HAVE", PicKit.GO, "Inventory")
	for _, id in Loot.MaterialOrder do
		local n = PicKit.Have(id)
		if n > 0 then
			first = first or id
			materialTile(id, n)
		end
	end
	list:Section("Missing", "STILL TO FIND", Color3.fromRGB(214, 172, 255), "Target")
	for _, id in Loot.MaterialOrder do
		if PicKit.Have(id) <= 0 then
			first = first or id
			materialTile(id, 0)
		end
	end
	return first
end

local function renderArmor(): string?
	local owned, equipped = armor()
	local mine, entries = {}, {}
	-- v139: rebirth armour you own comes first (it's never crafted)
	for _, id in Loot.RebirthArmorOrder or {} do
		if owned[id] then
			table.insert(mine, id)
		end
	end
	for _, id in Loot.ArmorOrder do
		if owned[id] then
			table.insert(mine, id)
		else
			table.insert(entries, { Id = id, Cost = Loot.Armor[id].Cost })
		end
	end
	local first: string? = if owned[equipped] then equipped else nil
	local function tile(id: string, look: string, missing: string?)
		local def = Loot.Armor[id]
		first = first or id
		list:Tile({
			Id = id, Name = string.upper(def.Name), Color = PicKit.Rarity(def.Rarity), Model = armorModel(id), Pic = PicKit.PicOf(id), Look = look, Missing = missing,
			OnTap = function()
				select(id)
			end,
		})
	end
	list:Section("Mine", "YOURS", PicKit.MINE, "Armor")
	for _, id in mine do
		tile(id, if equipped == id then "On" else "Mine")
	end
	local state = PicKit.Sort(entries, 3)
	for _, g in { { "Ready", "MAKE NOW!", PicKit.GO, "Check" }, { "Next", "ALMOST!", PicKit.ALMOST, "Hourglass" }, { "Later", "LATER", Color3.fromRGB(214, 172, 255), "Lock" } } do
		list:Section(g[1], g[2], g[3], g[4])
		for _, e in entries do
			if state[e.Id] == g[1] then
				local _, _, missing = PicKit.Cost(e.Cost)
				tile(e.Id, g[1], if g[1] == "Next" then missing else nil)
			end
		end
	end
	return first
end

local function render()
	if not list then
		return
	end
	list:Begin()
	local first = if tab == "Stuff" then renderStuff() else renderArmor()
	list:End()
	local id = selected[tab]
	if not list:Has(id) then
		id = first
	end
	if id then
		select(id)
	end
end

function InventoryApp.Build(container: Frame)
	local _, selectTab = Cartoon.TabRow(container, {
		{ "Stuff", "MY STUFF", "Inventory" },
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
	selectTab(tab)
	ClientData.Changed:Connect(function(key)
		-- v145: only while on screen (OnOpen redraws)
		if (key == "Materials" or key == "Armor") and require(UI.Tablet).Showing("Inventory") then
			render()
		end
	end)
end

return {
	Id = "Inventory",
	Title = "Inventory",
	Order = 4.5,
	Build = InventoryApp.Build,
	OnOpen = function()
		render()
	end,
}