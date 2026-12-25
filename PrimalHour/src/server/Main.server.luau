-- PRIMAL HOUR server entry point. Services are initialised in dependency order.

local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Creates all remotes before any client asks for them.
require(ReplicatedStorage.Shared.Modules.Net)

-- Custom textures (Config.Materials) for parts and terrain.
pcall(function()
	require(ReplicatedStorage.Shared.Modules.MaterialSkins).Apply()
end)

local Services = ServerScriptService.Server.Services

-- v170: the game is three places with one code (Modules.Place): the open world, the lobby and survival runs.
local Place = require(ReplicatedStorage.Shared.Modules.Place)

local LOBBY = {
	"DataService",
	"SettingsService",
	"TravelService",
	"LevelService",
	"ClassService",
	"MonetizationService",
	"LobbyService",
}

-- one survival run. SurvivalService comes last: it builds the map, then the game starts
local SURVIVAL = {
	"DataService",
	"SettingsService",
	"DayNightService",
	"WeatherService",
	"EffectsService",
	"RewardService",
	"MapPinService",
	"HazardService",
	"TravelService",
	"DownedService",
	"DamageService",
	"WeaponService",
	"ItemService",
	"LevelService",
	"ProgressionService",
	"DinoService",
	"HuntService",
	"ClassService",
	"PetService",
	"UltimateService",
	"DinoModeService",
	"AntiExploitService",
	"SurvivalService",
}

local ORDER = if Place.IsLobby then LOBBY elseif Place.IsSurvival then SURVIVAL else {
	"DataService",
	"SettingsService",
	"DayNightService",
	"WeatherService",
	"EffectsService",
	"RewardService",
	"MapPinService",
	"ExplorationService",
	"HazardService",
	"ResourceService",
	"SupplyDropService",
	"DownedService",
	"DamageService",
	"WeaponService",
	"ItemService",
	"LevelService",
	"BiomeLockService",
	"ProgressionService",
	"DinoService",
	"HuntService",
	"BaseService",
	"CargoService",
	"ShopService",
	"VehicleService",
	"BoatLootService",
	"SkyCourseService",
	"ClassService",
	"PetService",
	"NurseryService",
	"LootService",
	"FishingService",
	"MiningService",
	"UltimateService",
	"DinoModeService",
	"QuestService",
	"TutorialService",
	"JourneyService",
	"RebirthService",
	"LeaderboardService",
	"RetentionService",
	"CozyService",
	"MonetizationService",
	"AntiExploitService",
	"AdminService",
	"IntroService",
	"DebugService",
}

for _, name in ORDER do
	local service = require(Services[name])
	local ok, err = pcall(service.Init)
	if not ok then
		warn(`[PRIMAL HOUR] {name}.Init failed: {err}`)
	end
end

ReplicatedStorage:SetAttribute("ServerReady", true) -- the loading screen waits for this
print(`[PRIMAL HOUR] Server ready ({require(ReplicatedStorage.Shared.Config.Game).Version})`)
