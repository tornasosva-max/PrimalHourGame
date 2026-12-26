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
	if Place.IsLobby then -- (v179: an island in the sun; the sun stands behind you when you look at the skull)
		Lighting.Ambient = Color3.fromRGB(88, 84, 104)
		Lighting.OutdoorAmbient = Color3.fromRGB(108, 110, 134)
		Lighting.GeographicLatitude = 58
		Lighting.ClockTime = 10
		Lighting.Brightness = 2.1
		Lighting.EnvironmentDiffuseScale = 0.6
		child("Atmosphere", "Atmosphere", { Density = 0.27, Offset = 0.2, Color = Color3.fromRGB(180, 218, 250), Decay = Color3.fromRGB(150, 196, 240), Glare = 0, Haze = 1.4 })
	end
	child("DepthOfFieldEffect", "DepthOfField", { FarIntensity = 0.1, FocusDistance = 0.05, InFocusRadius = 30, NearIntensity = 0.75, Enabled = false })
end

-- the dinos a place needs: the lobby only shows a handful behind its windows
local LOBBY_DINOS = { "Triceratops", "Parasaurolophus", "Gallimimus", "Ankylosaurus", "TyrannusRex", "Pteranodon", "Velociraptor", "BoingoBronto" }

-- a survival run: everything Config.Survival can send, plus the Stalker and the flyer that hits the helicopter
local function runDinos(): { string }
	local Run = require(ReplicatedStorage.Shared.Config.Survival)
	local out = { "Stalker", "Pteranodon", "TyrannusRex", "Parasaurolophus" } -- (Parasaurolophus: the ending, Controllers/RunFinale)
	local function add(id: string)
		if not table.find(out, id) then
			table.insert(out, id)
		end
	end
	for _, r in Run.Raids do
		for _, room in r.Rooms do
			for _, group in room do
				for id in group do
					add(id)
				end
			end
		end
	end
	for _, e in Run.Serum.Dinos do -- (v180: what a serum can turn you into)
		add(e.Id)
	end
	for id in Run.Fight.Kinds do -- (v178: everything that can fight)
		add(id)
	end
	local Bosses = require(ReplicatedStorage.Shared.Config.NightBosses)
	for _, b in Run.Bosses do
		local def = (Bosses.List or Bosses)[b.Id]
		if def and def.Species then
			add(def.Species)
		end
	end
	return out
end

-- v176 the light of a flashlight as a cone you can see (client: Controllers/RunHands). A block with everything
-- outside the cone cut away: tip up, 10 high, 10 wide
local function lightCone(parent: Instance)
	local H, R, N = 10, 5, 16
	local tmp = Instance.new("Folder")
	tmp.Parent = workspace
	local function block(cf: CFrame, size: Vector3): Part
		local p = Instance.new("Part")
		p.Anchored, p.Size, p.CFrame = true, size, cf + Vector3.new(0, 400, 0)
		p.Parent = tmp
		return p
	end
	local base = block(CFrame.identity, Vector3.new(R * 2 + 4, H, R * 2 + 4))
	local tip = Vector3.new(0, H / 2, 0)
	local lean = math.atan(R / H)
	local cut = {}
	for i = 1, N do
		local a = i / N * math.pi * 2
		local out = Vector3.new(math.cos(a) * math.cos(lean), math.sin(lean), math.sin(a) * math.cos(lean))
		table.insert(cut, block(CFrame.lookAt(tip + out * 20, tip), Vector3.new(40, 40, 40)))
	end
	local cone = base:SubtractAsync(cut, Enum.CollisionFidelity.Box, Enum.RenderFidelity.Precise)
	tmp:Destroy()
	cone.Name = "LightCone"
	cone.UsePartColor = true
	cone.Anchored, cone.CanCollide, cone.CanQuery, cone.CanTouch, cone.CastShadow = true, false, false, false, false
	cone.Material, cone.Color, cone.Transparency = Enum.Material.Neon, Color3.fromRGB(255, 236, 170), 0.9
	cone.CFrame = CFrame.new(0, -200, 0)
	cone.Parent = parent
end

function PlaceSetup.DinosAsync(): number
	local BoxDino = require(script.Parent.Voxel.BoxDino)
	local Dinos = require(ReplicatedStorage.Shared.Config.Dinos).List
	local n = 0
	local wanted = if Place.IsLobby then LOBBY_DINOS else runDinos()
	for _, m in script.Parent.Voxel.BoxRigs:GetChildren() do
		if Dinos[m.Name] and table.find(wanted, m.Name) then
			BoxDino.Rig(m.Name)
			n += 1
			task.wait()
		end
	end
	if Place.IsSurvival then -- v180: the people of a run
		for name, size in { DocRosa = 4.3, DocFinn = 4.4, DocMei = 4.1, DocOtto = 4.2, OldTrader = 4.5 } do
			BoxDino.Rig(name, size)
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
		if kit and string.sub(kit, 1, 3) == "Run" then -- (v181: the studded models of the survival run)
			report[m.Name] = require(script.Parent.Run.RunSkin).Install(m)
		elseif kit then
			local r = PropKit.Install(kit, m)
			if Place.IsSurvival then -- (v181: thousands of plants on one map: phones get the light version)
				for _, d in PropKit.Folder(kit):GetDescendants() do
					if d:IsA("MeshPart") then
						d.RenderFidelity = Enum.RenderFidelity.Performance
					end
				end
			end
			report["Kit_" .. kit] = `{r.installed} props, {#r.missing} unknown, {#r.sizeMismatch} wrong size`
		end
	end
	report.Dinos = PlaceSetup.DinosAsync()
	if Place.IsLobby then
		report.Lobby = require(script.Parent.LobbyBuilder).BuildAsync()
	end
	if Place.IsSurvival then
		-- the map itself is built by the server when the run starts (Build/Run/RunBuilder); what the clients'
		-- arrival cutscene needs waits in ReplicatedStorage
		local folder = ReplicatedStorage:FindFirstChild("RunModels") or Instance.new("Folder")
		folder.Name = "RunModels"
		folder:ClearAllChildren()
		folder.Parent = ReplicatedStorage
		require(script.Parent.Run.RunProps).Helicopter(folder, CFrame.identity, false)
		lightCone(folder)
		local spawn = workspace:FindFirstChild("RunSpawn") or Instance.new("SpawnLocation")
		spawn.Name = "RunSpawn"
		spawn.Anchored, spawn.CanCollide, spawn.Transparency, spawn.Neutral, spawn.Duration = true, true, 1, true, 0 -- (the floor until the map is there)
		spawn.Size = Vector3.new(12, 1, 6)
		spawn.CFrame = CFrame.lookAt(Vector3.new(0, 23, -13), Vector3.new(0, 23, 0))
		spawn.Parent = workspace
	end
	report.Tagged = #CollectionService:GetTagged("LobbyPad")
	return report
end

return PlaceSetup
