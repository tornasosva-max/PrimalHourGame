-- SettingsService: saves the player's Settings-app choices into their profile.
-- Only known keys with valid values are stored (Config.Settings.Clean).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Modules.Net)
local SettingsConfig = require(Shared.Config.Settings)

local DataService = require(script.Parent.DataService)

local SettingsService = {}

function SettingsService.Init()
	Net.OnServerEvent("SaveSettings", 1, 4, function(player, incoming)
		if type(incoming) ~= "table" then
			return
		end
		local data = DataService.GetData(player)
		if not data then
			return
		end
		data.Settings = data.Settings or {}
		for key, def in SettingsConfig.ByKey do
			local v = SettingsConfig.Clean(def, incoming[key])
			if v ~= nil then
				data.Settings[key] = v
			end
		end
	end)
end

return SettingsService
