-- Place (v170): which of the game's places is this server? The same code runs in all of them.
--   World     the open world (no PlaceKind value: the place that existed before v170)
--   Lobby     the time-lab hallway with the play pads and the big portal
--   Survival  one co-op run (a private server per team)
-- tools/make_place.py writes ReplicatedStorage.PlaceKind into the extra places.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local value = ReplicatedStorage:FindFirstChild("PlaceKind")
local kind = if value and value:IsA("StringValue") then value.Value else "World"

local Place = {
	Kind = kind,
	IsWorld = kind == "World",
	IsLobby = kind == "Lobby",
	IsSurvival = kind == "Survival",
}

return Place
