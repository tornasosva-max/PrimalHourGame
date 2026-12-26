-- PRIMAL HOUR client entry point.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

require(ReplicatedStorage.Shared.Modules.Net) -- waits for the server's remotes

-- Custom textures: overrides are applied locally too so they never depend on replication.
pcall(function()
	require(ReplicatedStorage.Shared.Modules.MaterialSkins).Apply()
end)

local Client = script.Parent
local Controllers = Client.Controllers
local UI = Client.UI

-- v170: one code, three places (Modules.Place)
local Place = require(ReplicatedStorage.Shared.Modules.Place)

local LOBBY = {
	Controllers.ClientData,
	UI.TextFit,
	UI.FullBleed,
	Controllers.AudioController,
	Controllers.SettingsController,
	Controllers.MovementController,
	Controllers.LobbyController,
	UI.ShopKit,
	UI.NotifyUI,
	UI.StoreUI,
	UI.Tablet,
	UI.LobbyUI,
}

-- one survival run: fighting, dinos and the run's own screens; no shops, tablet or fishing
local SURVIVAL = {
	Controllers.ClientData,
	UI.TextFit,
	UI.FullBleed,
	Controllers.AudioController,
	Controllers.SfxController,
	Controllers.GameSfxController,
	Controllers.CameraShake,
	Controllers.SettingsController,
	Controllers.CameraController,
	Controllers.MovementController,
	Controllers.LowHealthController,
	Controllers.HitFeedbackController,
	Controllers.LightingController,
	Controllers.WorldFXController,
	Controllers.PerfController,
	Controllers.CombatFx,
	Controllers.ImpactFx,
	Controllers.CombatController,
	Controllers.PlayerPoseController,
	Controllers.DinoClient,
	Controllers.DinoLod,
	Controllers.InkOutlines,
	Controllers.UltimateController,
	Controllers.DinoModeController,
	Controllers.BossFx,
	Controllers.CreatureFx,
	Controllers.SurvivalController,
	Controllers.RunFx,
	Controllers.RunNight,
	Controllers.RunBuild,
		Controllers.RunTraps,
		Controllers.RunPeople,
	Controllers.RunHands,
	Controllers.RunArrival,
	UI.ShopKit,
	UI.NotifyUI,
	UI.BossBarUI,
	UI.UltimateUI,
	UI.HUD,
	UI.DownedUI,
	UI.PhaseUI,
	UI.Reticle,
	UI.PlainPrompt,
	UI.RunUI,
	UI.Lang,
	UI.MobileControls,
}

local ORDER = if Place.IsLobby then LOBBY elseif Place.IsSurvival then SURVIVAL else {
	Controllers.ClientData,
	UI.TextFit,
	UI.FullBleed,
	Controllers.AudioController,
	Controllers.SfxController,
	Controllers.GameSfxController,
	Controllers.CameraShake,
	Controllers.SettingsController,
	Controllers.CameraController,
	Controllers.MovementController,
	Controllers.LowHealthController,
	Controllers.HitFeedbackController,
	Controllers.LightingController,
	Controllers.CaveController,
	Controllers.WorldFXController,
	Controllers.PerfController,
	Controllers.CombatFx,
	Controllers.ImpactFx,
	Controllers.CombatController,
	Controllers.PlayerPoseController,
	Controllers.DinoClient,
	Controllers.DinoLod,
	Controllers.InkOutlines,
	Controllers.ElderFx,
	Controllers.VehicleController,
	Controllers.GeyserController,
	Controllers.BiomeFxController,
	Controllers.BiomeLockController,
	Controllers.UltimateController,
	Controllers.DinoModeController,
	Controllers.BossFx,
	Controllers.CreatureFx,
	Controllers.IntroCutscene,
	UI.ShopKit,
	UI.NotifyUI,
	UI.PickupFeedUI,
	UI.StoreUI,
	UI.CargoUI,
	UI.BossBarUI,
	UI.UltimateUI,
	UI.LevelUI,
	UI.DinoRevealUI,
	UI.FreeDinoUI,
	UI.HUD,
	UI.DownedUI,
	UI.PhaseUI,
	UI.Reticle,
	UI.DiscoveryUI,
	UI.BiomeBannerUI,
	UI.AmberUI,
	UI.FishingUI,
	UI.FishingShopUI,
	UI.MiningUI,
	UI.MiningShopUI,
	UI.CaveMapUI,
	UI.BackpackUI,
	UI.TutorialUI,
	UI.RideUI,
	UI.Tablet,
	UI.DailyRewardsUI,
	UI.RetentionUI,
	UI.Lang,
	UI.ControlsUI,
	UI.MobileControls,
	UI.HideUI,
	UI.DebugPanel,
	UI.AdminPanel,
}

-- Tablet apps register before the tablet builds its app bar.
if Place.IsWorld then
	local Tablet = require(UI.Tablet)
	for _, appModule in UI.Apps:GetChildren() do
		if appModule:IsA("ModuleScript") then
			Tablet.RegisterApp(require(appModule))
		end
	end
end

if Place.IsLobby then -- (v179: the same classes, skills and shop as in the open world)
	local Tablet = require(UI.Tablet)
	Tablet.RegisterApp(require(UI.Apps.SkillsApp))
	Tablet.RegisterApp(require(UI.Apps.StoreApp))
end

for _, moduleScript in ORDER do
	local module = require(moduleScript)
	task.spawn(function()
		local ok, err = pcall(module.Init)
		if not ok then
			warn(`[PRIMAL HOUR] {moduleScript.Name}.Init failed: {err}`)
		end
	end)
end
