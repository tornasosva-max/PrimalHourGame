-- RunSkinList (v181): everything that gets a studded model from Blender: key -> how to build it once at the origin
-- (RunSkin.RecordAsync, Edit only). Numbers that are random in a run are fixed here.

local run = script.Parent
local RunForts, RunPlaces, RunProps = require(run.RunForts), require(run.RunPlaces), require(run.RunProps)
local ZERO = CFrame.identity

local LIST: { [string]: (Instance) -> () } = {}

for _, id in { "Nest", "Plane", "Temple", "Tower", "Crystals", "Lab" } do
	LIST["Hall" .. id] = function(to)
		RunForts.Build(id, to, ZERO, Random.new(7))
	end
end
for _, id in { "LightTower", "MineA", "MineB", "Gas", "Barn", "Bus", "Tents", "Cabin", "Cage1" } do
	LIST["Place" .. id] = function(to)
		RunPlaces.Build({ Id = id }, to, ZERO, Random.new(3))
	end
end
for kind in RunForts.Covers do
	LIST["Cover" .. kind] = function(to)
		RunForts.Cover(kind, to, ZERO)
	end
end
for _, kind in { "Wood", "Iron", "Gold", "Raid" } do
	LIST["Chest" .. kind] = function(to)
		RunProps.Chest(to, ZERO, kind)
	end
end
function LIST.Totem(to)
	RunProps.Totem(to, ZERO)
end
function LIST.Board(to)
	RunPlaces.Board(to, ZERO)
end

return LIST
