-- IntroService (v144): the opening cutscene is shown once per player. The flag lives in the save
-- (data.IntroSeen) and is mirrored to the player attribute "IntroSeen" for the client
-- (Controllers/IntroCutscene). While it plays ("Start") the character is kept safe with the same
-- SafeUntil window DamageService already honours; "Done" (watched or skipped) saves the flag.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Net = require(ReplicatedStorage.Shared.Modules.Net)
local DataService = require(ServerScriptService.Server.Services.DataService)

local IntroService = {}

local MAX_LENGTH = 400 -- seconds of protection at most (the cutscene is about two minutes)

local function onLoaded(player: Player, data: { [string]: any })
	player:SetAttribute("IntroSeen", data.IntroSeen == true)
end

local function protect(player: Player, seconds: number)
	local char = player.Character
	if char then
		char:SetAttribute("SafeUntil", workspace:GetServerTimeNow() + seconds)
	end
end

-- debug: forget the flag so the cutscene plays again right away
function IntroService.Reset(player: Player)
	local data = DataService.GetData(player)
	if data then
		data.IntroSeen = false
	end
	player:SetAttribute("IntroSeen", false)
end

function IntroService.Init()
	DataService.ProfileLoaded:Connect(onLoaded)
	for _, p in Players:GetPlayers() do
		local data = DataService.GetData(p)
		if data then
			onLoaded(p, data)
		end
	end
	Net.OnServerEvent("Intro", 2, 4, function(player, action)
		if action == "Start" then
			if player:GetAttribute("InIntro") then
				return
			end
			player:SetAttribute("InIntro", true)
			player:SetAttribute("IntroStarted", workspace:GetServerTimeNow())
			protect(player, MAX_LENGTH)
		elseif action == "Done" then
			if not player:GetAttribute("InIntro") then
				return
			end
			player:SetAttribute("InIntro", nil)
			player:SetAttribute("IntroStarted", nil)
			protect(player, 3) -- a moment to get your bearings
			local data = DataService.GetData(player)
			if data then
				data.IntroSeen = true
			end
			player:SetAttribute("IntroSeen", true)
		end
	end)
	-- a respawn mid-cutscene keeps the protection
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function()
			if player:GetAttribute("InIntro") then
				local started = player:GetAttribute("IntroStarted") or 0
				local left = MAX_LENGTH - (workspace:GetServerTimeNow() - started)
				if left > 0 then
					task.defer(protect, player, left)
				end
			end
		end)
	end)
end

return IntroService
