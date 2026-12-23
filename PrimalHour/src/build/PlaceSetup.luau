-- PlaceSetup (edit time, v170): fills a place made by tools/make_place.py with everything that is
-- generated instead of stored: dino models, lighting, materials, prop kits, and the lobby itself.
--   require(game.ServerStorage.Build.PlaceSetup).RunAsync()
-- The prop kits are our own uploaded Blender models; insert them first with the Studio MCP
-- (insert_asset into ServerStorage, named Kit_<Name>), RunAsync then installs them.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Place = require(ReplicatedStorage.Shared.Modules.Place)

local PlaceSetup = {}

local function child(class: string, name: string, props: { [string]: any })
	local old = Lighting:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local inst = Instance.new(class)
	inst.Name = name
	for k, v in props do
		(inst :: any)[k] = v
	end
	inst.Parent = Lighting
end

function PlaceSetup.Lighting()
	local g = Color3.new(0.27451, 0.27451, 0.27451)
	Lighting.Ambient = g
	Lighting.OutdoorAmbient = g
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 1
	Lighting.ShadowSoftness = 0.2
	Lighting.GeographicLatitude = 0
	child("Sky", "Sky", {
		SkyboxBk = "rbxassetid://6444884337", SkyboxDn = "rbxassetid://6444884785", SkyboxFt = "rbxassetid://6444884337",
		SkyboxLf = "rbxassetid://6444884337", SkyboxRt = "rbxassetid://6444884337", SkyboxUp = "rbxassetid://6412503613",
		SunAngularSize = 11, MoonAngularSize = 11, StarCount = 3000,
		SunTextureId = "rbxassetid://6196665106", MoonTextureId = "rbxassetid://6444320592",
	})
	child("SunRaysEffect", "SunRays", { Intensity = 0.01, Spread = 0.1 })
	child("Atmosphere", "Atmosphere", { Density = 0.3, Offset = 0.25, Color = Color3.new(0.78, 0.78, 0.78), Decay = Color3.new(0.416, 0.439, 0.49), Glare = 0, Haze = 0 })
	child("BloomEffect", "Bloom", { Intensity = 1, Size = 24, Threshold = 2 })
	pcall(function()
		(Lighting :: any).LightingStyle = Enum.LightingStyle.Soft -- (not read from a generated place file)
	end)
	if Place.IsLobby then -- (indoors: the shade under the roof must still be bright and colourful)
		Lighting.Ambient = Color3.fromRGB(150, 146, 158)
		Lighting.OutdoorAmbient = Color3.fromRGB(150, 150, 160)
		Lighting.GeographicLatitude = 28
		Lighting.ClockTime = 10.2
		Lighting.Brightness = 2.6
	end
	child("DepthOfFieldEffect", "DepthOfField", { FarIntensity = 0.1, FocusDistance = 0.05, InFocusRadius = 30, NearIntensity = 0.75, Enabled = false })
end

-- the dinos a place needs: the lobby only shows a handful behind its windows
local LOBBY_DINOS = { "Triceratops", "Parasaurolophus", "Gallimimus", "Ankylosaurus", "TyrannusRex", "Pteranodon", "Velociraptor", "BoingoBronto" }

function PlaceSetup.DinosAsync(): number
	local BoxDino = require(script.Parent.Voxel.BoxDino)
	local Dinos = require(ReplicatedStorage.Shared.Config.Dinos).List
	local n = 0
	for _, m in script.Parent.Voxel.BoxRigs:GetChildren() do
		if Dinos[m.Name] and (not Place.IsLobby or table.find(LOBBY_DINOS, m.Name)) then
			BoxDino.Rig(m.Name)
			n += 1
			task.wait()
		end
	end
	return n
end

-- publish = true for the copy that goes to Roblox: also stores the custom materials in the place (Studio
-- then uploads compressed texture packs for them, so test copies skip it; the game makes them when it starts)
function PlaceSetup.RunAsync(publish: boolean?): { [string]: any }
	local report: { [string]: any } = { Kind = Place.Kind }
	assert(not Place.IsWorld, "PlaceSetup is for the extra places, not the open world")
	PlaceSetup.Lighting()
	if publish then
		require(ReplicatedStorage.Shared.Modules.MaterialSkins).Apply()
	end
	for _, name in { "Vehicles", "Props" } do
		pcall(function()
			PhysicsService:RegisterCollisionGroup(name)
		end)
	end
	local PropKit = require(script.Parent.Voxel.PropKit)
	for _, m in ServerStorage:GetChildren() do
		local kit = string.match(m.Name, "^Kit_(%w+)$")
		if kit then
			local r = PropKit.Install(kit, m)
			report["Kit_" .. kit] = `{r.installed} props, {#r.missing} unknown, {#r.sizeMismatch} wrong size`
		end
	end
	report.Dinos = PlaceSetup.DinosAsync()
	if Place.IsLobby then
		report.Lobby = require(script.Parent.LobbyBuilder).BuildAsync()
	end
	report.Tagged = #CollectionService:GetTagged("LobbyPad")
	return report
end

return PlaceSetup
