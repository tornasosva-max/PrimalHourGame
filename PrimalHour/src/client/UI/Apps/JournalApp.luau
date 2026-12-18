-- JournalApp (rebuilt v161 "pictures first"): the dino collection book. A dino you haven't met is a dark
-- shadow with "???". Beat, catch or take a photo of one and it lights up. Each page shows what it eats,
-- when it's out, how strong it is, and three little jobs (beat 10, catch 5, photo) that pay Fossil Shards
-- (Config.Dinos.Milestones). One button: the arrow to the nearest one.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local DinosConfig = require(Shared.Config.Dinos)
local DinoMode = require(Shared.Config.DinoMode)
local DinoBuilder = require(Shared.Modules.DinoBuilder)

local UI = script.Parent.Parent
local Controllers = UI.Parent.Controllers
local ClientData = require(Controllers.ClientData)
local Cartoon = require(UI.Cartoon)
local PicKit = require(UI.PicKit)
local ShopRow = require(UI.ShopRow)

local JournalApp = {}

local ORDER = {
	"Compsognathus", "Gallimimus", "Parasaurolophus", "Pachycephalosaurus", "Triceratops", "Ankylosaurus",
	"Dilophosaurus", "Pteranodon", "Velociraptor", "Utahraptor", "Therizinosaurus", "Deinosuchus",
	"MireWraith", "AshbornCarnotaurus", "ShadowbackAllosaurus", "GlowjawSpinosaurus", "TyrannusRex", "Cinderwing", "HollowTitan",
}
local EATS = { Herbivore = { "Leaf", "EATS PLANTS" }, Carnivore = { "Bone", "EATS MEAT" }, Omnivore = { "Fern", "EATS ALL" }, Piscivore = { "Fishing", "EATS FISH" } }
-- what you do for each research job, as a picture and a word
local JOBS = { Kills = { "Target", "BEAT" }, Tranqs = { "Paw", "CATCH" }, Photos = { "Journal", "PHOTO" } }

local top: Frame
local list: any
local panel: any
local selected: string? = nil

local function entry(species: string): any
	return (ClientData.Get("Journal") or {})[species]
end

local function found(e: any): boolean
	return e ~= nil and (e.Scanned or (e.Kills or 0) > 0 or (e.Tranqs or 0) > 0 or (e.Photos or 0) > 0) == true
end

local function modelOf(species: string): () -> Model?
	return function()
		local ok, m = pcall(DinoBuilder.Build, species, math.min(DinosConfig.List[species].Size, 12))
		return if ok then m else nil
	end
end

local function colorOf(species: string): Color3
	return DinosConfig.DangerClasses[DinosConfig.List[species].Danger].Color
end

local function nightOnly(def: any): boolean
	return #def.Times == 1 and def.Times[1] == "Night"
end

-- how many of the jobs are done
local function jobsDone(e: any): number
	local n = 0
	for _, m in DinosConfig.Milestones do
		if e and e.Milestones and e.Milestones[m.Id] then
			n += 1
		end
	end
	return n
end

local function show(species: string)
	local def = DinosConfig.List[species]
	local e = entry(species)
	local known = found(e)
	local steps = {}
	for _, m in DinosConfig.Milestones do
		local job = JOBS[m.Stat]
		local have = math.min(if e then e[m.Stat] or 0 else 0, m.Need)
		local done = e ~= nil and e.Milestones ~= nil and e.Milestones[m.Id] ~= nil
		table.insert(steps, { job[1], 30, `{job[2]} {have}/{m.Need}`, if done then "done" else "now" })
	end
	local rarity = DinoMode.Rarity[def.Danger] or DinoMode.Rarity.Docile
	panel:Show({
		Key = species .. tostring(known), Name = if known then string.upper(def.DisplayName) else "???", Color = colorOf(species), Model = modelOf(species), Dark = not known,
		Tag = if not known then nil elseif jobsDone(e) == #DinosConfig.Milestones then "ALL DONE!" else "FOUND!",
		TagColor = Cartoon.GREEN,
		Facts = if known
			then { EATS[def.Diet] or EATS.Carnivore, if nightOnly(def) then { "Moon", "NIGHT" } else { "Sun", "DAY" } }
			else { if nightOnly(def) then { "Moon", "COMES OUT AT NIGHT" } else { "Sun", "OUT IN THE DAY" } },
		Bars = { { "Skull", "STRONG", (rarity.Power - 0.6) / 1.7, Cartoon.RED } },
		Steps = if known then steps else nil,
		Note = if known then def.Description else "Who is this? Beat it, catch it or take its photo to find out!",
		Button = { Text = if known then "FIND ONE" else "GO FIND IT!", Icon = "Target", Color = PicKit.FIND, Shine = not known, OnTap = function()
			require(UI.FindIt).Dino(species, if known then def.DisplayName else "mystery dino", "Beat it, catch it or take its photo!")
		end },
	})
end

local function render()
	if not list then
		return
	end
	local met, shadows = {}, {}
	for _, species in ORDER do
		table.insert(if found(entry(species)) then met else shadows, species)
	end
	top:ClearAllChildren()
	ShopRow.Card(top, {
		Id = "Found", Height = 92, Color = Color3.fromRGB(52, 108, 78), Glow = Color3.fromRGB(150, 240, 150), Pic = "Journal",
		Name = if #met == #ORDER then "YOU FOUND THEM ALL!" else `YOU FOUND {#met} OF {#ORDER} DINOS!`,
		Bar = { #met, #ORDER, PicKit.GO },
		Facts = { { "FossilShards", "DO JOBS FOR SHARDS!" } },
	})
	list:Begin()
	for _, s in { { "Met", "YOU MET THESE", PicKit.GO, "Check", met }, { "Shadow", "WHO ARE THEY?", Color3.fromRGB(190, 120, 235), "Footprint", shadows } } :: { any } do
		list:Section(s[1], s[2], s[3], s[4])
		for _, species in s[5] do
			local known = s[1] == "Met"
			local done = jobsDone(entry(species))
			list:Tile({
				Id = species, Name = if known then string.upper(DinosConfig.List[species].DisplayName) else "???",
				Color = if known then colorOf(species) else Color3.fromRGB(150, 120, 185), Model = modelOf(species), Shadow = not known,
				Look = if known and done == #DinosConfig.Milestones then "On" elseif known then "Mine" else "Plain",
				Count = if known then `{done}/{#DinosConfig.Milestones}` else nil,
				OnTap = function()
					selected = species
					list:Select(species)
					show(species)
				end,
			})
		end
	end
	list:End()
	local pick = selected or met[1] or shadows[1]
	list:Select(pick)
	show(pick)
end

function JournalApp.Build(container: Frame)
	top = Instance.new("Frame")
	top.Name = "Top"
	top.BackgroundTransparency = 1
	top.Position = UDim2.fromOffset(12, 12)
	top.Size = UDim2.new(1, -324, 0, 92)
	top.Parent = container
	list = PicKit.List(container, { Position = UDim2.fromOffset(8, 110), Size = UDim2.new(1, -316, 1, -116), Cell = Vector2.new(144, 142) })
	panel = PicKit.Panel(container, { Position = UDim2.new(1, -298, 0, 12), Width = 288, Height = 496 })
	render()
	ClientData.Changed:Connect(function(key)
		if key == "Journal" and require(UI.Tablet).Showing("Journal") then
			render()
		end
	end)
end

return {
	Id = "Journal",
	Title = "Journal",
	Order = 2,
	Build = JournalApp.Build,
	OnOpen = function()
		render()
	end,
}
