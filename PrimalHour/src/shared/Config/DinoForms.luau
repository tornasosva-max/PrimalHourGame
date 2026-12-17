-- DinoForms (v158): the playable dinos as you actually MEET them in the valley.
-- A wild dino in a fantasy biome wears that biome's look (DinoModels.<Theme>_<Species>): a Gummy
-- Triceratops in Candy Land, a Megalodon in Shipwreck Bay, a Toy Velociraptor in the Toy Box...
-- The Gene Lab shows each biome's creatures in the look you see there, and you play as that look.
-- Underneath it is still the species: DNA, the one-time sequencing, levels and abilities are per
-- species, so hunting a Gummy Triceratops fills the Triceratops bar and unlocks every Triceratops look.
--
--   DinoForms.Groups          { { Id, Name, Forms = { Form } } } in the order the Gene Lab shows them
--   DinoForms.Get(species, theme?) -> Form?   (a look you can play as, or nil)
--   DinoForms.Name(species, theme?) -> string (what the world calls it: "Gummy Triceratops")
--   DinoForms.BiomeTheme[biome] -> theme?     (which look a biome dresses its wild dinos in)
-- Form = { Id, Species, Theme?, Name, Group }

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Dinos = require(script.Parent.Dinos).List
local Biomes = require(script.Parent.Biomes)
local SpawnTables = require(script.Parent.SpawnTables)
local Mining = require(script.Parent.Mining)

local DinoForms = {}

DinoForms.BiomeTheme = { TarPits = "Candy", Redstone = "Toy", Mirelight = "Ice", Riverbend = "Pirate" }
DinoForms.ThemePrefix = { Candy = "Gummy", Toy = "Toy", Ice = "Woolly" }
-- Shipwreck Bay's creatures aren't dinosaurs at all: they have their own names (v124)
DinoForms.ThemeNames = {
	Pirate = {
		Parasaurolophus = "Colossus Penguin", Gallimimus = "Terror Bird", Triceratops = "Archelon",
		Pteranodon = "Giant Parrot", Deinosuchus = "Megalodon", Utahraptor = "Bone Buccaneer",
		Therizinosaurus = "Gigantopithecus",
	},
}

local DANGER_ORDER = { Docile = 1, Territorial = 2, Predator = 3, Mutant = 4, Apex = 5 }

-- Is there a dressed model for this look? (DinoBuilder falls back to the plain one when there isn't,
-- so a Gummy Bear in Candy Land is just "Gummy Bear".)
local function hasLook(species: string, theme: string?): boolean
	if not theme then
		return true
	end
	local folder = ReplicatedStorage:FindFirstChild("DinoModels")
	return folder ~= nil and folder:FindFirstChild(theme .. "_" .. species) ~= nil
end

function DinoForms.Name(species: string, theme: string?): string
	local def = Dinos[species]
	local plain = if def then def.DisplayName else species
	if not theme or not hasLook(species, theme) then
		return plain
	end
	local names = DinoForms.ThemeNames[theme]
	if names and names[species] then
		return names[species]
	end
	local prefix = DinoForms.ThemePrefix[theme]
	return if prefix then `{prefix} {plain}` else plain
end

local groups = {}
local byKey: { [string]: any } = {}

local function sortForms(list)
	table.sort(list, function(a, b)
		local da = DANGER_ORDER[Dinos[a.Species].Danger] or 9
		local db = DANGER_ORDER[Dinos[b.Species].Danger] or 9
		if da ~= db then
			return da < db
		end
		return a.Name < b.Name
	end)
end

local function addGroup(id: string, name: string, species: { string }, theme: string?, when: { [string]: string }?)
	local g = { Id = id, Name = name, Forms = {} }
	local seen = {}
	for _, sp in species do
		if Dinos[sp] and not seen[sp] then
			seen[sp] = true
			local t = if hasLook(sp, theme) then theme else nil
			local form = {
				Id = if t then `{t}_{sp}` else sp, Species = sp, Theme = t, Name = DinoForms.Name(sp, t), Group = id,
				When = if when then when[sp] else nil, -- "DAY" / "NIGHT" / "DAY & NIGHT" in a biome
			}
			table.insert(g.Forms, form)
			byKey[form.Id] = form
		end
	end
	sortForms(g.Forms)
	table.insert(groups, g)
end

local BIOME_ORDER = { "Fernwood", "Riverbend", "TarPits", "Redstone", "Mirelight", "Cinder" }

local function build()
	table.clear(groups)
	table.clear(byKey)
	for _, biome in BIOME_ORDER do
		local t = SpawnTables.Biomes[biome]
		if t then
			local list = {}
			local when = {}
			for sp in t.DayTable or {} do
				table.insert(list, sp)
				when[sp] = "DAY"
			end
			for sp in t.NightTable or {} do
				table.insert(list, sp)
				when[sp] = if when[sp] then "DAY & NIGHT" else "NIGHT"
			end
			local b = Biomes.List[biome]
			addGroup(biome, string.upper(if b then b.DisplayName else biome), list, DinoForms.BiomeTheme[biome], when)
		end
	end
	local caves = {}
	for _, c in Mining.Caves do
		for _, e in c.Dinos or {} do
			table.insert(caves, e.Id)
		end
	end
	addGroup("Caves", "CAVES", caves, nil)
	local apex = {}
	for sp in SpawnTables.Apex do
		table.insert(apex, sp)
	end
	addGroup("Legends", "LEGENDS", apex, nil)
end
build()

DinoForms.Groups = groups

-- The dressed models live in ReplicatedStorage and may still be streaming in when this first loads
-- on a client: build again once they're there.
task.spawn(function()
	local folder = ReplicatedStorage:WaitForChild("DinoModels", 30)
	if folder then
		task.wait(1)
		build()
	end
end)

function DinoForms.Get(species: string, theme: string?): any?
	return byKey[if theme then `{theme}_{species}` else species]
end

-- Every look a species has in the valley (for the server to check a look you asked for).
function DinoForms.Looks(species: string): { any }
	local out = {}
	for _, f in byKey do
		if f.Species == species then
			table.insert(out, f)
		end
	end
	return out
end

return DinoForms
