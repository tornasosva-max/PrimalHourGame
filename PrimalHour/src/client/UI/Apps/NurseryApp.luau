-- NurseryApp (v99, rebuilt v161 "pictures first"): raise your own dino (Config.Nursery, NurseryService).
--  left:  MY DINOS, NESTS (your eggs with a live timer) and GET AN EGG, all as picture tiles
--  right: the one you tapped, big. A dino: how grown up it is (four dinos getting bigger), its level bar,
--         FEED IT! / BRING IT!. An egg: what hatches out of it, how long it takes, BUY EGG / HATCH!
-- It opens on the thing that needs you: an egg that's ready, a hungry dino, or the first egg to buy.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Nursery = require(Shared.Config.Nursery)
local Levels = require(Shared.Config.Levels)
local DinoBuilder = require(Shared.Modules.DinoBuilder)

local UI = script.Parent.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local ShopKit = require(UI.ShopKit)
local Cartoon = require(UI.Cartoon)
local PicKit = require(UI.PicKit)

local player = Players.LocalPlayer

local NurseryApp = {}

local EGG: { [string]: any } = {}
for _, e in Nursery.Eggs do
	EGG[e.Species] = e
end
local TOP_BITE = Nursery.Eggs[#Nursery.Eggs].Bite

local list: any
local panel: any
local selected: string? = nil
local timers: { [string]: () -> () } = {} -- live countdowns (tiles), by tile id
local panelTimer: (() -> ())? = nil
local hatched: number? = nil -- this nest just hatched: go and look at the baby once it's empty

local function now(): number
	return workspace:GetServerTimeNow()
end

-- "2h 05m", "3m 20s", "9s"
local function duration(sec: number): string
	sec = math.max(0, math.floor(sec))
	if sec >= 3600 then
		return string.format("%dh %02dm", sec // 3600, (sec % 3600) // 60)
	elseif sec >= 60 then
		return string.format("%dm %02ds", sec // 60, sec % 60)
	end
	return `{sec}s`
end

local function hatchTime(minutes: number): string
	if minutes < 60 then
		return `{minutes} MIN`
	end
	local h = minutes / 60
	return if h == 1 then "1 HOUR" else `{math.floor(h * 10 + 0.5) / 10} HOURS`
end

local function data()
	return ClientData.Get("Nursery") or { Nests = {}, Pets = {}, Out = {} }
end

local function slots(): number
	return if player:GetAttribute("ExtraPetSlot") then Nursery.PetSlotsWithPass else Nursery.PetSlots
end

local function stageOf(level: number)
	local index = 1
	for i, s in Nursery.Stages do
		if level >= s.Level then
			index = i
		end
	end
	return Nursery.Stages[index], index
end

local function dinoModel(egg, size: number)
	return function()
		local ok, m = pcall(DinoBuilder.Build, egg.Species, egg.Size * size)
		return if ok then m else nil
	end
end

local function hungryAt(pet): number
	return pet.LastFed + Nursery.XP.FeedHours * 3600
end

local function isHungry(pet): boolean
	return now() >= hungryAt(pet) and pet.Level < Nursery.MaxLevel
end

local function invoke(action: string, arg: any)
	return ShopKit.Invoke("Nursery", action, arg)
end

local select: (string) -> ()

-- Your dinos -----------------------------------------------------------------------------------------------

local function showPet(id: string)
	local n = data()
	local pet = n.Pets[id]
	local egg = pet and EGG[pet.Species]
	if not egg then
		return
	end
	local stage, index = stageOf(pet.Level)
	local out = table.find(n.Out or {}, id) ~= nil
	local hungry = isHungry(pet)
	local maxed = pet.Level >= Nursery.MaxLevel
	local name = string.upper(egg.Name)
	local steps = {}
	for i, s in Nursery.Stages do
		table.insert(steps, { "DinoHead", 16 + i * 6, if i == index then (if i == 1 then "BABY" else string.upper(s.Name)) else `LV {s.Level}`, if i < index then "done" elseif i == index then "now" else "later" })
	end
	local bring = {
		Text = if out then "LET IT REST" else "BRING IT!", Icon = if out then "Moon" else "Footprint",
		Color = if out then PicKit.MINE else PicKit.GO,
		OnTap = function()
			-- somebody else is following you already: swap them
			local outNow = data().Out or {}
			if not out and #outNow >= slots() then
				invoke("Toggle", outNow[1])
			end
			invoke("Toggle", id)
		end,
	}
	local feed = {
		Text = "FEED IT!", Icon = "Heart", Color = PicKit.FIND, Shine = true,
		OnTap = function()
			if invoke("Feed", id).Ok then
				PicKit.Yay({ Title = "YUM YUM!", Sub = `{egg.Name} is growing!`, Model = dinoModel(egg, 1), Color = egg.Color })
			end
		end,
	}
	local need = Nursery.XPForLevel(pet.Level)
	panel:Show({
		Key = "Pet" .. id .. index, Name = name, Color = egg.Color, Model = dinoModel(egg, stage.Size),
		Zoom = math.clamp(0.72 / stage.Size, 0.6, 1.25), -- (a baby looks small, an Alpha fills the stand)
		Tag = `LV {pet.Level}`, TagColor = Cartoon.GREEN,
		Facts = { { "Target", `BITE {math.floor(Nursery.BiteAtLevel(egg.Bite, pet.Level) + 0.5)}` }, if out then { "Footprint", "WITH YOU", Color3.fromRGB(60, 140, 60) } else { "Moon", "RESTING" } },
		Steps = steps,
		Bars = { { "Sparkle", if maxed then "BIGGEST!" else `TO LV {pet.Level + 1}`, if maxed then 1 else pet.XP / need, Color3.fromRGB(90, 190, 255) } },
		Button = if hungry then feed else bring,
		Button2 = if hungry then bring elseif maxed then nil else { Text = "FULL", Icon = "Heart", Color = PicKit.OFF },
	})
	local label = panel.Label2
	if not hungry and not maxed and label then
		panelTimer = function()
			local left = hungryAt(pet) - now()
			if left <= 0 then
				select(id)
			else
				label.Text = `HUNGRY IN {duration(left)}`
			end
		end
	end
end

-- Nests ------------------------------------------------------------------------------------------------------

local function bestEgg(): string
	local best = Nursery.Eggs[1].Species
	for _, egg in Nursery.Eggs do
		if PicKit.Have("Credits") >= egg.Credits and PicKit.Have("FossilShards") >= egg.Shards then
			best = egg.Species
		end
	end
	return "Egg" .. best
end

local function hatch(index: number, egg)
	if invoke("Hatch", index).Ok then
		hatched = index
		NurseryApp.Render()
		PicKit.Yay({ Title = `IT'S A {string.upper(egg.Name)}!`, Sub = "Your baby dino is here!", Egg = egg.Color, Model = dinoModel(egg, 0.45), Color = egg.Color, Sound = "LevelUp", Time = 2.6 })
	end
end

local function showNest(index: number)
	local nest = (data().Nests or {})[index] or {}
	local egg = nest.Species and EGG[nest.Species]
	if not egg then
		panel:Show({
			Key = "Nest" .. index, Name = "EMPTY NEST", Color = Color3.fromRGB(190, 150, 90), Nest = true,
			Note = "Put an egg in here and a baby dino hatches!",
			Button = { Text = "GET AN EGG", Icon = "Egg", Color = PicKit.GO, Shine = true, OnTap = function()
				local id = bestEgg()
				list:ScrollTo(id)
				select(id)
			end },
		})
		return
	end
	local total = egg.HatchMinutes * 60
	local function left(): number
		return (nest.HatchAt or 0) - now()
	end
	local ready = left() <= 0
	panel:Show({
		Key = `Nest{index}{egg.Species}`, Name = string.upper(egg.Name) .. " EGG", Color = egg.Color, Egg = egg.Color, Nest = true,
		Tag = if ready then "READY!" else nil,
		Note = if ready then "It's moving! Tap HATCH!" else "It keeps warming up even when you're not playing.",
		Bars = { { "Egg", "WARM", math.clamp(1 - left() / total, 0, 1), Color3.fromRGB(255, 165, 50) } },
		Button = if ready then { Text = "HATCH!", Icon = "Egg", Color = PicKit.GO, Shine = true, OnTap = function()
			hatch(index, egg)
		end } else { Text = "", Icon = "Clock", Color = PicKit.OFF },
	})
	local label, set, art = panel.Label, panel.BarSet[1], panel.Stage and panel.Stage:FindFirstChild("EggArt")
	panelTimer = function()
		local l = left()
		if l <= 0 and not ready then
			select("Nest" .. index)
			return
		end
		if not ready then
			label.Text = duration(l)
			set(math.clamp(1 - l / total, 0.04, 1))
		end
		if art then
			-- it wobbles more the closer it is
			art.Rotation = (if ready then 12 else 4) * math.sin(os.clock() * (if ready then 12 else 4))
		end
	end
end

-- Egg shop -----------------------------------------------------------------------------------------------------

local function locked(): number?
	local lv = Levels.Features.Nursery or 1
	return if (player:GetAttribute("ExplorerLevel") or 1) < lv then lv else nil
end

local function freeNest(): number?
	local nests = data().Nests or {}
	for i = 1, Nursery.Nests do
		if not (nests[i] and nests[i].Species) then
			return i
		end
	end
	return nil
end

local function eggCost(egg)
	return { Credits = egg.Credits, FossilShards = egg.Shards }
end

local function showEgg(egg)
	local need, ok, missing = PicKit.Cost(eggCost(egg))
	local lv = locked()
	local button, button2
	if lv then
		button = { Text = `OPENS AT LEVEL {lv}`, Icon = "Lock", Color = PicKit.OFF }
	elseif not freeNest() then
		button = { Text = "NESTS ARE FULL", Icon = "Egg", Color = PicKit.OFF, OnTap = function()
			list:ScrollTo("Nest1")
			select("Nest1")
		end }
	elseif ok then
		button = { Text = "BUY EGG!", Icon = "Egg", Color = PicKit.GO, Shine = true, OnTap = function()
			local at = freeNest()
			if invoke("BuyEgg", egg.Species).Ok and at then
				selected = "Nest" .. at -- straight to the nest it's in
				NurseryApp.Render()
				list:Top()
			end
		end }
	else
		button = PicKit.FindButton(missing :: string, eggCost(egg)[missing])
		button2 = PicKit.TopUp(need, function()
			invoke("BuyEgg", egg.Species)
		end)
	end
	panel:Show({
		Key = "Egg" .. egg.Species, Name = string.upper(egg.Name), Color = egg.Color, Model = dinoModel(egg, 1),
		Tag = if egg.Rarity == "Legendary" then "WOW!" else nil,
		Facts = { { "Clock", `HATCHES IN {hatchTime(egg.HatchMinutes)}` } },
		Bars = { { "Target", "BITE", egg.Bite / TOP_BITE, Cartoon.RED } },
		NeedTitle = "IT COSTS", Need = need,
		OnMissing = function(id: string)
			require(UI.FindIt).Start(id, eggCost(egg)[id])
		end,
		Button = button, Button2 = button2,
	})
end

-- Everything -------------------------------------------------------------------------------------------------------

select = function(id: string)
	selected = id
	panelTimer = nil
	list:Select(id)
	if string.sub(id, 1, 4) == "Nest" then
		showNest(tonumber(string.sub(id, 5)) or 1)
	elseif string.sub(id, 1, 3) == "Egg" then
		showEgg(EGG[string.sub(id, 4)])
	else
		showPet(id)
	end
	if panelTimer then
		pcall(panelTimer)
	end
end

local function nestTile(i: number, nest)
	local egg = nest.Species and EGG[nest.Species]
	local id = "Nest" .. i
	local ready = egg ~= nil and now() >= (nest.HatchAt or 0)
	list:Tile({
		Id = id, Name = if egg then string.upper(egg.Name) .. " EGG" else "EMPTY NEST",
		Color = Color3.fromRGB(205, 160, 90), Look = if ready then "Ready" elseif egg then "Plain" else "Later",
		Key = `{nest.Species or ""}{nest.HatchAt or 0}`,
		Art = function(art: Frame)
			-- a straw nest with the egg sitting in it
			local shape = PicKit.Egg(art, egg and egg.Color, 96, 2, true)
			shape.Position = UDim2.fromScale(0.5, 0.46)
			if not egg then
				timers[id] = nil
				return
			end
			local time = Cartoon.Text(art, "", 17, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.new(0, 0, 1, -24), Size = UDim2.new(1, 0, 0, 20), ZIndex = 5 })
			timers[id] = function()
				if not art.Parent then
					timers[id] = nil
					return
				end
				local left = (nest.HatchAt or 0) - now()
				if left <= 0 and not ready then
					NurseryApp.Render() -- (it just became ready: the tile turns green)
					return
				end
				time.Text = if ready then "HATCH!" else duration(left)
				time.TextColor3 = if ready then Color3.fromRGB(255, 230, 110) else Color3.new(1, 1, 1)
				shape.Rotation = if ready then 12 * math.sin(os.clock() * 11) else 0
			end
		end,
		OnTap = function()
			select(id)
		end,
	})
end

function NurseryApp.Render()
	if not list then
		return
	end
	local n = data()
	local out = n.Out or {}
	local first: string? = nil
	if hatched and not ((n.Nests or {})[hatched] or {}).Species then
		hatched, selected = nil, nil
	end
	list:Begin()

	-- an egg that's ready comes before everything
	for i = 1, Nursery.Nests do
		local nest = (n.Nests or {})[i]
		if nest and nest.Species and now() >= (nest.HatchAt or 0) then
			first = first or "Nest" .. i
		end
	end

	list:Section("Pets", "MY DINOS", PicKit.GO, "Paw")
	local ids = {}
	for id, pet in n.Pets or {} do
		if EGG[pet.Species] then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a, b)
		local ao, bo = table.find(out, a) ~= nil, table.find(out, b) ~= nil
		if ao ~= bo then
			return ao
		end
		if n.Pets[a].Level ~= n.Pets[b].Level then
			return n.Pets[a].Level > n.Pets[b].Level
		end
		return a < b
	end)
	for _, id in ids do
		local pet = n.Pets[id]
		local egg = EGG[pet.Species]
		local stage, index = stageOf(pet.Level)
		local hungry = isHungry(pet)
		if hungry then
			first = first or id
		end
		list:Tile({
			Id = id, Name = string.upper(egg.Name), Color = egg.Color, Model = dinoModel(egg, stage.Size),
			Zoom = math.clamp(0.72 / stage.Size, 0.6, 1.1), Key = tostring(index) .. tostring(hungry),
			Look = if table.find(out, id) then "On" else "Mine",
			Count = `LV {pet.Level}`,
			Price = if hungry then { "Heart", "HUNGRY", false } else nil,
			OnTap = function()
				select(id)
			end,
		})
	end
	first = first or ids[1]

	list:Section("Nests", "NESTS", Color3.fromRGB(255, 190, 90), "Egg")
	for i = 1, Nursery.Nests do
		nestTile(i, (n.Nests or {})[i] or {})
	end

	list:Section("Shop", "GET AN EGG", Color3.fromRGB(255, 205, 70), "CoinStack")
	local lv = locked()
	for _, egg in Nursery.Eggs do
		local id = "Egg" .. egg.Species
		local _, ok = PicKit.Cost(eggCost(egg))
		list:Tile({
			Id = id, Name = string.upper(egg.Name), Color = egg.Color, Look = "Plain", Level = lv,
			Price = { "Credits", PicKit.Num(egg.Credits), ok },
			Art = function(art: Frame)
				local e = PicKit.Egg(art, egg.Color, 84, 2)
				e.Position = UDim2.fromScale(0.5, 0.42)
			end,
			OnTap = function()
				select(id)
			end,
		})
	end
	list:End()
	for _, fn in timers do
		pcall(fn)
	end
	if not list:Has(selected) then
		selected = first or bestEgg()
	end
	select(selected :: string)
end

function NurseryApp.Build(container: Frame)
	list = PicKit.List(container, { Position = UDim2.fromOffset(8, 4), Size = UDim2.new(1, -316, 1, -10), Cell = Vector2.new(144, 142) })
	panel = PicKit.Panel(container, { Position = UDim2.new(1, -298, 0, 12), Width = 288, Height = 496 })
	NurseryApp.Render()
	local function refresh()
		if require(UI.Tablet).Showing("Nursery") then
			NurseryApp.Render()
		end
	end
	ClientData.Changed:Connect(function(key)
		if key == "Nursery" then
			refresh()
		end
	end)
	player:GetAttributeChangedSignal("ExtraPetSlot"):Connect(refresh)
	task.spawn(function()
		while container.Parent do
			local on = require(UI.Tablet).Showing("Nursery")
			if on then
				for _, fn in timers do
					pcall(fn)
				end
				if panelTimer then
					pcall(panelTimer)
				end
			end
			task.wait(if on then 0.06 else 1)
		end
	end)
end

return {
	Id = "Nursery",
	Title = "Nursery",
	Order = 8.5,
	Build = NurseryApp.Build,
	OnOpen = function()
		selected = nil -- (start on whatever needs you)
		NurseryApp.Render()
	end,
}