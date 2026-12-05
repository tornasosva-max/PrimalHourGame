-- SettingsController: the player's personal settings (Settings app on the tablet).
-- Values load from the saved profile, apply instantly, and are saved back (debounced).
-- Keys and ranges are defined in Config.Settings and re-checked by the server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Modules.Net)
local Signal = require(Shared.Modules.Signal)
local SettingsConfig = require(Shared.Config.Settings)

local Controllers = script.Parent
local ClientData = require(Controllers.ClientData)
local State = require(Controllers.State)

local SettingsController = {}
SettingsController.Changed = Signal.new() -- (key, value)

local values: { [string]: any } = {}
for _, def in SettingsConfig.List do
	values[def.Key] = def.Default
end

local saveQueued = false

local function apply()
	local AudioController = require(Controllers.AudioController)
	AudioController.SetVolumes(values.MusicVolume, values.SfxVolume, values.AmbienceVolume)
	require(Controllers.CameraShake).Scale = values.CameraShake
	State.Set("ShoulderRight", values.ShoulderRight)
end

function SettingsController.Get(key: string): any
	return values[key]
end

function SettingsController.Set(key: string, value: any)
	local def = SettingsConfig.ByKey[key]
	if not def then
		return
	end
	value = SettingsConfig.Clean(def, value)
	if value == nil or values[key] == value then
		return
	end
	values[key] = value
	apply()
	SettingsController.Changed:Fire(key, value)
	if not saveQueued then
		saveQueued = true
		task.delay(1.5, function()
			saveQueued = false
			Net.Get("SaveSettings"):FireServer(values)
		end)
	end
end

function SettingsController.Init()
	task.spawn(function()
		local data = ClientData.Wait()
		local saved = data and data.Settings
		if type(saved) == "table" then
			for key, def in SettingsConfig.ByKey do
				local v = SettingsConfig.Clean(def, saved[key])
				if v ~= nil then
					values[key] = v
				end
			end
		end
		apply()
		for key, v in values do
			SettingsController.Changed:Fire(key, v)
		end
	end)
	-- the camera's own shoulder-swap key keeps the setting in sync
	State.Changed:Connect(function(key, value)
		if key == "ShoulderRight" and value ~= values.ShoulderRight then
			SettingsController.Set("ShoulderRight", value)
		end
	end)
end

return SettingsController
