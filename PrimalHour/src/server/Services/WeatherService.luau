-- WeatherService: rolls weather per biome on a random timer.
-- Publishes ReplicatedStorage attribute "WX_<Biome>" = weather type name.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Biomes = require(Shared.Config.Biomes)
local DayNight = require(Shared.Config.DayNight)
local Signal = require(Shared.Modules.Signal)

local WeatherService = {}
WeatherService.WeatherChanged = Signal.new() -- (biome, weatherType)

local current: { [string]: string } = {}

local function weightedPick(weights: { [string]: number }): string
	local total = 0
	for _, w in weights do
		total += w
	end
	local roll = math.random() * total
	for name, w in weights do
		roll -= w
		if roll <= 0 then
			return name
		end
	end
	return "Clear"
end

function WeatherService.Get(biome: string): string
	return current[biome] or "Clear"
end

function WeatherService.Set(biome: string, weatherType: string)
	if not Biomes.List[biome] or not DayNight.Weather.Types[weatherType] then
		return
	end
	current[biome] = weatherType
	ReplicatedStorage:SetAttribute(`WX_{biome}`, weatherType)
	WeatherService.WeatherChanged:Fire(biome, weatherType)
end

function WeatherService.Init()
	for biome, def in Biomes.List do
		WeatherService.Set(biome, weightedPick(def.Weather))
		task.spawn(function()
			while true do
				task.wait(math.random(DayNight.Weather.RollIntervalMin, DayNight.Weather.RollIntervalMax))
				WeatherService.Set(biome, weightedPick(def.Weather))
			end
		end)
	end
end

return WeatherService
