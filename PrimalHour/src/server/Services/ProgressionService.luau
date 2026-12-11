-- ProgressionService: class XP and levels. Only the active class earns XP.
-- Each level grants Skill Points (spent in the Skills app, Phase 7).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Classes = require(Shared.Config.Classes)
local Signal = require(Shared.Modules.Signal)
local Net = require(Shared.Modules.Net)

local Services = ServerScriptService.Server.Services
local DataService = require(Services.DataService)
local DayNightService = require(Services.DayNightService)

local ProgressionService = {}
ProgressionService.LeveledUp = Signal.new() -- (player, classId, newLevel)

-- XP multiplier hooks (boosts, perks): fn(player) -> number
ProgressionService.XPModifiers = {} :: { (Player) -> number }

-- raw = true skips the night / boost multipliers (admin panel).
function ProgressionService.AddXP(player: Player, amount: number, reason: string?, raw: boolean?)
	local data = DataService.GetData(player)
	if not data or amount <= 0 then
		return
	end
	local mult = if raw then 1 else DayNightService.GetRewardMultiplier()
	if not raw then
		for _, fn in ProgressionService.XPModifiers do
			mult *= fn(player)
		end
	end
	amount = math.floor(amount * mult + 0.5)
	-- v138: the same XP also goes to your Explorer Level (LevelService; already multiplied here)
	if amount > 0 then
		local ok, err = pcall(function()
			require(Services.LevelService).AddXP(player, amount, reason, { Already = true })
		end)
		if not ok then
			warn("[ProgressionService] Explorer XP:", err)
		end
	end
	local classId = data.Classes.Active
	local entry = data.Classes.Owned[classId]
	if not entry then
		return
	end
	entry.XP += amount
	local P = Classes.Progression
	local leveled = false
	while entry.Level < P.MaxLevel and entry.XP >= P.XPForLevel(entry.Level) do
		entry.XP -= P.XPForLevel(entry.Level)
		entry.Level += 1
		entry.Points += P.SkillPointsPerLevel
		leveled = true
		ProgressionService.LeveledUp:Fire(player, classId, entry.Level)
	end
	if entry.Level >= P.MaxLevel then
		entry.XP = math.min(entry.XP, P.XPForLevel(entry.Level))
	end
	DataService.Replicate(player, "Classes")
	if leveled then
		player:SetAttribute("ClassLevel", entry.Level)
		-- golden burst + fanfare on the Ranger (everyone nearby sees it); the levelling player also
		-- gets the big "LEVEL UP!" pop-up (UI/UltimateUI)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if player.Character then -- v117: a fist-pump (PlayerPoseController)
			player.Character:SetAttribute("CheerKind", "Level")
			player.Character:SetAttribute("CheerAt", workspace:GetServerTimeNow())
		end
		Net.Get("ItemFx"):FireAllClients("RangerLevelUp", if root then root.Position else Vector3.zero, {
			Player = player,
			Level = entry.Level,
			Class = Classes.List[classId].Name,
		})
	end
end

function ProgressionService.Init() end

return ProgressionService
