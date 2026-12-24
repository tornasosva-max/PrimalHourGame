-- Survival/Places (v177): what you can take at the places of the map (Build/Run/RunPlaces):
--   * the light tower: a shelf of flashlights, one for everybody (nobody starts with one)
--   * the mines: a rack with a better pickaxe for everybody, and most of the amber of the map
--   * the empty old places: a chest and things lying around
-- (The mark that shows the way to the tower is drawn by the client: SurvivalController.stepLost)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Survival)
local Net = require(Shared.Modules.Net)
local Services = ServerScriptService.Server.Services
local DownedService = require(Services.DownedService)
local Gather = require(Services.Survival.Gather)
local Loose = require(Services.Survival.Loose)


local Places = {}


local Run: any
local list: { any } = {}


local function def(id: string): any
	for _, d in Config.Places do
		if d.Id == id then
			return d
		end
	end
	return nil
end

local function shelf(info: any)
	local what = if info.Def.Kind == "Tower" then "Light" else "Pick"
	local tier = info.Def.Tier or 1
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "TAKE"
	prompt.ObjectText = if what == "Light" then "Flashlight" else "Better Pickaxe"
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 11
	prompt.RequiresLineOfSight = false
	prompt.Parent = info.Shelf.At
	prompt.Triggered:Connect(function(player)
		if Run.State ~= "Play" or DownedService.IsDowned(player) or Run.P(player).Dead then
			return
		end
		if not Gather.Give(player, what, tier) then
			Net.Get("Run"):FireClient(player, "HaveIt", { What = what })
			return
		end
		local item = table.remove(info.Shelf.Items)
		if item then
			item:Destroy()
		end
	end)
end

function Places.Setup(run: any, places: { any }, folder: Instance)
	Run = run
	Places.Clear()
	for _, info in places do
		info.Def = def(info.Id)
		if info.Def.Kind == "Cage" then
			continue -- (Survival/Lost)
		end
		table.insert(list, info)
		if info.Shelf then
			shelf(info)
		end
		for _, cf in info.Chests do
			Gather.AddChest(folder, cf)
		end
		for _, pos in info.Rocks do
			Gather.AddAmber(folder, pos)
		end
		for _, l in info.Loose do
			local kind = if l[1] == "Junk" then Loose.Junk(info.Def.Ring) else l[1]
			Loose.Spawn(kind, CFrame.new(l[2]), Vector3.new(0, -2, 0))
		end
	end
end


function Places.All(): { any }
	return list
end

function Places.Clear()
	table.clear(list)
end

return Places