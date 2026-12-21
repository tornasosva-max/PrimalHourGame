-- TutorialUI: makes the game obvious in the first minute.
--   * Welcome card right after DEPLOY: who you are and the whole loop in three pictures.
--   * Objective tracker (top-left): STEP n/5, what to do, how (keys adapt to touch / gamepad).
--   * Waypoint: a glowing marker over the goal (distance shown), a guide line from you to it,
--     and an arrow on the screen edge when it's behind you.
--   * Step complete burst + sound; a "you're ready" card at the end.
--   * v138: after the last step the tracker carries on as the JOURNEY (Config.Journey): one goal per
--     biome chapter, coloured like that biome, with the marker and a level bar on "Reach Level N" steps.
--     HIDE tucks it into a small pill; optional goals (bosses, Elders) can be skipped.
-- Server side: TutorialService (player attribute "TutorialStep"), JourneyService (attribute "Journey").

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Modules.Net)
local WorldConfig = require(ReplicatedStorage.Shared.Config.World)
local JourneyConfig = require(ReplicatedStorage.Shared.Config.Journey)
local Levels = require(ReplicatedStorage.Shared.Config.Levels)
local Landmarks = require(ReplicatedStorage.Shared.Config.Landmarks)
local MiningConfig = require(ReplicatedStorage.Shared.Config.Mining)
local FishingConfig = require(ReplicatedStorage.Shared.Config.Fishing)
local BiomesConfig = require(ReplicatedStorage.Shared.Config.Biomes)
local WorldShape = require(ReplicatedStorage.Shared.Modules.WorldShape)

local UI = script.Parent
local Controllers = UI.Parent.Controllers
local State = require(Controllers.State)
local ClientData = require(Controllers.ClientData)
local UIKit = require(UI.UIKit)
local Theme = UIKit.Theme

local player = Players.LocalPlayer

local TutorialUI = {}

local ORANGE = Color3.fromRGB(255, 150, 40)
local DONE = 8 -- #STEPS + 1 (v95 added the Craft step)

local function touch(): boolean
	return require(script.Parent.Parent.Controllers.Device).IsMobile()
end

local function key(pc: string, mobile: string): string
	return if touch() then mobile else pc
end

type Step = { Title: string, Hint: () -> string, Target: () -> Vector3?, Label: string, Icon: string? }

-- Targets ------------------------------------------------------------------------------------------------

local function root(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function pivotOf(inst: Instance): Vector3?
	if inst:IsA("Model") then
		return inst:GetPivot().Position
	elseif inst:IsA("BasePart") then
		return inst.Position
	end
	return nil
end

local function nearest(candidates: { Vector3 }): Vector3?
	local r = root()
	if not r then
		return candidates[1]
	end
	local best, bestD = nil, math.huge
	for _, p in candidates do
		local d = (p - r.Position).Magnitude
		if d < bestD then
			best, bestD = p, d
		end
	end
	return best
end

local function gateTarget(): Vector3?
	if ReplicatedStorage:GetAttribute("MainGateOpen") then
		return Vector3.new(0, 26, 770) -- just outside the gate
	end
	-- the control panel on the inside of the gate
	local list = {}
	for _, panel in CollectionService:GetTagged("GateControl") do
		local p = pivotOf(panel)
		if p and p.Z > WorldConfig.Outpost.Min.Y and p.Y < WorldConfig.Base.FloorY + 10 then -- the inner panel, not the one on the wall walk
			table.insert(list, p)
		end
	end
	return nearest(list) or Vector3.new(0, 26, 815)
end

local function dinoTarget(): Vector3?
	local list = {}
	for _, m in CollectionService:GetTagged("Dino") do
		if m:IsA("Model") and m.PrimaryPart and not m:GetAttribute("PlayerDino") and not m:GetAttribute("Ally") and (m:GetAttribute("Health") or 0) > 0 then
			table.insert(list, m.PrimaryPart.Position)
		end
	end
	return nearest(list)
end

local function amberTarget(): Vector3?
	local list = {}
	local nodes = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Nodes")
	if nodes then
		for _, m in nodes:GetChildren() do
			if m:IsA("Model") and m:GetAttribute("NodeType") == "Amber" and not m:GetAttribute("Depleted") then
				local p = pivotOf(m)
				if p then
					table.insert(list, p)
				end
			end
		end
	end
	return nearest(list)
end

-- inside the main base walls (Config.World.Outpost)
local function inBase(p: Vector3): boolean
	local o = WorldConfig.Outpost
	return p.X > o.Min.X and p.X < o.Max.X and p.Z > o.Min.Y and p.Z < o.Max.Y
end

local function traderTarget(): Vector3?
	local list = {}
	for _, m in CollectionService:GetTagged("Trader") do
		local p = pivotOf(m)
		-- the one inside the main base
		if p and inBase(p) then
			table.insert(list, p)
		end
	end
	return nearest(list)
end

local function inMainBase(p: Vector3): boolean
	return inBase(p)
end

-- The Armory counter inside the main base (camps have Armory terminals too: skip those).
local function armoryTarget(): Vector3?
	local list = {}
	for _, m in CollectionService:GetTagged("Terminal") do
		local p = pivotOf(m)
		if m:GetAttribute("App") == "Armory" and p and inMainBase(p) then
			table.insert(list, p)
		end
	end
	return nearest(list)
end

-- The Crafting Station counter inside the main base (v95).
local function craftingTarget(): Vector3?
	local list = {}
	for _, m in CollectionService:GetTagged("Terminal") do
		local p = pivotOf(m)
		if m:GetAttribute("App") == "Crafting" and p and inMainBase(p) then
			table.insert(list, p)
		end
	end
	return nearest(list)
end

-- The Gene Lab counter inside the main base.
local function geneLabTarget(): Vector3?
	local list = {}
	for _, m in CollectionService:GetTagged("Terminal") do
		local p = pivotOf(m)
		if m:GetAttribute("App") == "GeneLab" and p and inMainBase(p) then
			table.insert(list, p)
		end
	end
	return nearest(list)
end

local STEPS: { Step } = {
	{
		Title = "OPEN THE GATE & HEAD OUT", Label = "GATE", Icon = "Lock",
		Hint = function()
			if ReplicatedStorage:GetAttribute("MainGateOpen") then
				return "The gate is open. Walk outside the walls."
			end
			return `Walk to the gate panel and {key("press [E]", "tap the button that pops up")} to open the gate.`
		end,
		Target = gateTarget,
	},
	{
		Title = "SHOOT A DINOSAUR", Label = "DINO", Icon = "Target",
		Hint = function()
			return if touch() then "Follow the marker. Tap FIRE to shoot it. Dinos pay Credits!" else "Follow the marker. Hold [Right-click] to aim, [Left-click] to fire. Dinos pay Credits!"
		end,
		Target = dinoTarget,
	},
	{
		Title = "MINE AMBER", Label = "AMBER", Icon = "Amber",
		Hint = function()
			return `Go to the glowing orange crystal and {key("press [E]", "tap the MINE button")}. {key("Click", "Tap")} the targets to swing your pickaxe.`
		end,
		Target = amberTarget,
	},
	{
		Title = "SELL YOUR AMBER", Label = "TRADER", Icon = "CoinStack",
		Hint = function()
			return `Bring it back to base, {key("press [E]", "tap the button")} at the Salvage Trader and pick SELL EVERYTHING FOR CREDITS.`
		end,
		Target = traderTarget,
	},
	{
		Title = "CRAFT SOMETHING", Label = "CRAFTING", Icon = "Crafting",
		Hint = function()
			return `Go to the Crafting Station across the runway from the trader, {key("press [E]", "tap the button")} and CRAFT a Bandage. Scrap from dinos makes better gear!`
		end,
		Target = craftingTarget,
	},
	{
		Title = "SPEND YOUR CREDITS", Label = "ARMORY", Icon = "Armory",
		Hint = function()
			return `Walk to the ARMORY in the base and {key("press [E]", "tap the button")} at the counter to buy better weapons.`
		end,
		Target = armoryTarget,
	},
	{
		Title = "BECOME A DINOSAUR", Label = "GENE LAB", Icon = "GeneLab",
		Hint = function()
			return `Go upstairs in the Command HQ to the GENE LAB and {key("press [E]", "tap the button")}: hunt a species for DNA, then play as it!`
		end,
		Target = geneLabTarget,
	},
}

-- Journey (v138) ------------------------------------------------------------------------------------------------
-- After the tutorial the tracker shows the current Journey goal (Config.Journey, JourneyService).

-- "chapter:step:progress" (nil while the tutorial runs, "done" at the end)
local function journeyState(): (number?, number?, number?)
	local v = player:GetAttribute("Journey")
	if type(v) ~= "string" then
		return nil, nil, nil
	end
	local c, s, p = string.match(v, "^(%d+):(%d+):(%d+)$")
	if not c then
		return nil, nil, nil
	end
	return tonumber(c), tonumber(s), tonumber(p)
end

local function openBiome(b: string?): boolean
	if not b or b == "Outpost" or b == "Fernwood" then
		return true
	end
	for x in string.gmatch(player:GetAttribute("OpenBiomes") or "", "[^,]+") do
		if x == b then
			return true
		end
	end
	return false
end

local function ground(x: number, z: number): Vector3
	local ok, h = pcall(WorldShape.Height, x, z)
	return Vector3.new(x, (if ok and type(h) == "number" then h else 26) + 2, z)
end

local function nearestOf(list: { Instance }): Instance?
	local r = root()
	local best, bestD = nil, math.huge
	for _, inst in list do
		local p = pivotOf(inst)
		if p then
			local d = if r then (p - r.Position).Magnitude else 0
			if d < bestD then
				best, bestD = inst, d
			end
		end
	end
	return best
end

-- the gateway arch at the far end of a bridge into this biome, from a side you can already reach
local function gateInto(biome: string): Vector3?
	local folder = ReplicatedStorage:FindFirstChild("GateSpots")
	local open, any = {}, {}
	for _, spot in (folder and folder:GetChildren()) or {} do
		if spot:IsA("BasePart") and spot:GetAttribute("Biome") == biome then
			local p = spot.Position + Vector3.new(0, 2, 0)
			table.insert(any, p)
			if openBiome(spot:GetAttribute("Other")) then
				table.insert(open, p)
			end
		end
	end
	local p = nearest(if #open > 0 then open else any)
	if p then
		return p
	end
	local b = BiomesConfig.List[biome]
	return if b then ground(b.Center.X, b.Center.Y) else nil
end

local function biomeTarget(biome: string?): Vector3?
	if not biome or player:GetAttribute("Biome") == biome then
		return nil
	end
	return gateInto(biome)
end

-- the nearest wild dino (in that biome), never a night boss
local function wildDino(biome: string?): Instance?
	local r = root()
	local best, bestD = nil, math.huge
	for _, m in CollectionService:GetTagged("Dino") do
		if m:IsA("Model") and m.PrimaryPart and not m:GetAttribute("PlayerDino") and not m:GetAttribute("Ally") and not m:GetAttribute("Dead")
			and m:GetAttribute("BossPayout") == nil and (m:GetAttribute("Health") or 0) > 0 then
			local p = m.PrimaryPart.Position
			if not biome or WorldShape.BiomeAt(p.X, p.Z) == biome then
				local d = if r then (p - r.Position).Magnitude else 0
				if d < bestD then
					best, bestD = m, d
				end
			end
		end
	end
	return best
end

-- v152 the capture goal walks you through it, one small step at a time (the game used to say "capture
-- a dino" and never what to capture it WITH):
--   1 get the Lullaby Conch (marker: the Armory)   2 hold it   3 play it at a dino until it falls asleep
--   4 a dino is asleep: run over and hold [E] / CAPTURE on it
local SLEEP_WEAPON = "LullabyConch"
local SLEEP_COST = require(ReplicatedStorage.Shared.Config.Weapons).List[SLEEP_WEAPON].Cost

local function sleepingDino(): Instance?
	local r = root()
	local best, bestD = nil, 160
	local t = workspace:GetServerTimeNow()
	for _, m in CollectionService:GetTagged("Dino") do
		if m:IsA("Model") and m.PrimaryPart and m:GetAttribute("Capturable") and (m:GetAttribute("SleepingUntil") or 0) > t
			and not m:GetAttribute("Dead") and not m:GetAttribute("Ally") then
			local d = if r then (m.PrimaryPart.Position - r.Position).Magnitude else 0
			if d < bestD then
				best, bestD = m, d
			end
		end
	end
	return best
end

-- an easy dino to sing to sleep: the nearest one that isn't a boss / Apex, small and gentle ones first
local function sleepyTarget(): Instance?
	local r = root()
	local best, bestScore = nil, math.huge
	for _, m in CollectionService:GetTagged("Dino") do
		if m:IsA("Model") and m.PrimaryPart and not m:GetAttribute("PlayerDino") and not m:GetAttribute("Ally") and not m:GetAttribute("Dead")
			and m:GetAttribute("BossPayout") == nil and not m:GetAttribute("Boss") and m:GetAttribute("Danger") ~= "Apex"
			and (m:GetAttribute("Health") or 0) > 0 then
			local d = if r then (m.PrimaryPart.Position - r.Position).Magnitude else 0
			local score = d * (1 + ((m:GetAttribute("SedationResist") or 1) - 1) * 0.5)
			if score < bestScore then
				best, bestScore = m, score
			end
		end
	end
	return best
end

local function captureStage(): number
	if sleepingDino() then
		return 4
	end
	if not (ClientData.Get("Weapons") or {})[SLEEP_WEAPON] then
		return 1
	end
	local item = State.Hotbar and State.Hotbar[State.ActiveSlot]
	if not item or item.Id ~= SLEEP_WEAPON then
		return 2
	end
	return 3
end

-- v158 the "BECOME A DINO" goal walks you through it the same way:
--   1 collect DNA (marker: the nearest wild dino; shows your best species so far)
--   2 DNA complete: SEQUENCE it at the Gene Lab (the first one is free)   3 INJECT it at the Gene Lab
local DinoModeConfig = require(ReplicatedStorage.Shared.Config.DinoMode)
local DinosList = require(ReplicatedStorage.Shared.Config.Dinos).List
local DinoForms = require(ReplicatedStorage.Shared.Config.DinoForms)

local function dinoStage(): (number, string?, number, number)
	local owned = ClientData.Get("DinoSpecies") or {}
	if next(owned) ~= nil then
		return 3, nil, 0, 0
	end
	local dna = ClientData.Get("DinoDNA") or {}
	local best, bestK, bestHave, bestNeed = nil, -1, 0, 0
	for sp, have in dna do
		local def = DinosList[sp]
		if def then
			local need = DinoModeConfig.DNARequired[def.Danger] or 20
			if have >= need then
				return 2, sp, have, need
			end
			local k = have / need
			if k > bestK then
				best, bestK, bestHave, bestNeed = sp, k, have, need
			end
		end
	end
	return 1, best, bestHave, bestNeed
end

local function dinoHint(): string
	local stage, sp, have, need = dinoStage()
	local name = sp and DinosList[sp] and string.upper(DinosList[sp].DisplayName) or nil
	if stage == 3 then
		return "Go to the GENE LAB and tap INJECT. You become the dino! Use its 3 special moves."
	elseif stage == 2 then
		return `Your {name} DNA is complete! Go to the GENE LAB and tap SEQUENCE. Your first dino is FREE!`
	end
	local photo = key("press [P]", "tap PHOTO")
	local best = if name then ` Best so far: {name} {have}/{need}.` else ""
	return `Collect DNA from ONE kind of dino: hunt it, capture it or {photo} near it.{best} Easy ones need only 6!`
end

local CAPTURE_HINTS = {
	`First get the LULLABY CONCH at the Armory ({SLEEP_COST} Credits). Its sleepy song puts dinos to sleep!`,
	"Step 1 of 3: Hold your LULLABY CONCH (the pink shell). Pick it on your gun bar, or add it from your BAG.",
	"Step 2 of 3: Aim at a dino and play the Conch again and again until its SLEEP bar is full.",
	"Step 3 of 3: It's ASLEEP! Run to it and HOLD [E] next to it to capture it. Hurry, it wakes up soon!",
}

local function caveEntrance(caveId: string?): Vector3?
	if caveId then
		local c = MiningConfig.CaveById[caveId]
		return if c then c.Entrance + Vector3.new(0, 2, 0) else nil
	end
	local list = {}
	for _, c in MiningConfig.Caves do
		if openBiome(c.Biome) then
			table.insert(list, c.Entrance + Vector3.new(0, 2, 0))
		end
	end
	return nearest(list)
end

-- outside: the cave; inside: the nearest vein your pickaxe can break
local function oreTarget(caveId: string?): any
	local r = root()
	local inCave = r and MiningConfig.CaveAt(r.Position)
	if not inCave or (caveId and inCave.Id ~= caveId) then
		return caveEntrance(caveId)
	end
	local mining = ClientData.Get("Mining") or {}
	local pickId = if mining.Pickaxe and mining.Pickaxe ~= "" and MiningConfig.Pickaxes[mining.Pickaxe] then mining.Pickaxe else "StonePick"
	local pick = MiningConfig.PickFor(pickId, Players.LocalPlayer:GetAttribute("ExplorerLevel") or 1) -- (v139 rebirth picks grow with you)
	local list = {}
	for _, m in CollectionService:GetTagged("OreNode") do
		local ore = MiningConfig.Ores[m:GetAttribute("OreId") or ""]
		if not m:GetAttribute("Depleted") and m:GetAttribute("Cave") == inCave.Id and (not ore or ore.Power <= pick.Power) then
			table.insert(list, m)
		end
	end
	return nearestOf(list)
end

local function fossilTarget(): Instance?
	local list = {}
	local nodes = workspace:FindFirstChild("World") and workspace.World:FindFirstChild("Nodes")
	for _, m in (nodes and nodes:GetChildren()) or {} do
		if m:IsA("Model") and m:GetAttribute("NodeType") == "Fossil" and not m:GetAttribute("Depleted") then
			table.insert(list, m)
		end
	end
	return nearestOf(list)
end

local function fishSpot(zone: string?): Vector3?
	local want = if zone == "Lava" then "Lava" else "River"
	for _, spot in FishingConfig.Spots do
		if spot.Id == want then
			return ground(spot.Pos.X, spot.Pos.Y)
		end
	end
	return nil
end

local function landmarkDef(id: string): any
	for _, def in Landmarks do
		if def.Id == id then
			return def
		end
	end
	return nil
end

local BASE_CENTER = Vector3.new(
	(WorldConfig.Outpost.Min.X + WorldConfig.Outpost.Max.X) / 2,
	WorldConfig.Base.FloorY + 3,
	(WorldConfig.Outpost.Min.Y + WorldConfig.Outpost.Max.Y) / 2
)

local function isNight(): boolean
	local phase = ReplicatedStorage:GetAttribute("DN_Phase")
	return phase == "Night" or phase == "Dusk"
end

-- What the marker points at: a position, a model (followed every frame) or nil (nothing to walk to).
local function journeyTarget(def): any
	local k = def.Kind
	if k == "Capture" then
		local stage = captureStage()
		if stage == 1 then
			return armoryTarget()
		elseif stage == 4 then
			return sleepingDino()
		end
		return sleepyTarget()
	elseif k == "Kill" then
		if def.Biome and player:GetAttribute("Biome") ~= def.Biome then
			return biomeTarget(def.Biome)
		end
		return wildDino(def.Biome)
	elseif k == "Mine" then
		return oreTarget(def.Cave)
	elseif k == "Fish" then
		return fishSpot(def.Zone)
	elseif k == "Fossil" then
		return fossilTarget()
	elseif k == "Landmark" then
		local l = landmarkDef(def.Id)
		return if l then ground(l.Pos.X, l.Pos.Y) else nil
	elseif k == "Cave" then
		return caveEntrance(def.Id)
	elseif k == "Biome" then
		return biomeTarget(def.Biome)
	elseif k == "Night" then
		local r = root()
		if isNight() and not (r and inBase(r.Position)) then
			return BASE_CENTER
		end
		return nil
	elseif k == "Guardian" then
		local r = root()
		if r and MiningConfig.CaveAt(r.Position) then
			return nil -- (the Elder waits in the deepest chamber)
		end
		return caveEntrance(def.Cave)
	elseif k == "Own" then
		if def.Rod then
			return nearestOf(CollectionService:GetTagged("FishingHut")) or fishSpot(nil)
		elseif def.Pick then
			return nearestOf(CollectionService:GetTagged("PickaxeStand"))
		end
		return armoryTarget()
	elseif k == "Dino" then
		if def.Biome then
			-- "PLAY AS A GUMMY DINO": DNA from that biome first (any of its dinos you own works)
			local owned = ClientData.Get("DinoSpecies") or {}
			for _, g in DinoForms.Groups do
				if g.Id == def.Biome then
					for _, f in g.Forms do
						if owned[f.Species] then
							return geneLabTarget()
						end
					end
				end
			end
			if player:GetAttribute("Biome") ~= def.Biome then
				return biomeTarget(def.Biome)
			end
			return wildDino(def.Biome)
		end
		if dinoStage() == 1 then
			return wildDino(nil)
		end
		return geneLabTarget()
	end
	return nil -- Level, Boss: nothing to walk to
end

local function journeyLabel(def): string
	local k = def.Kind
	if k == "Landmark" then
		local l = landmarkDef(def.Id)
		return if l then string.upper(l.Name) else "LANDMARK"
	elseif k == "Cave" or (k == "Mine" and def.Cave) or (k == "Guardian" and def.Cave) then
		local r = root()
		local inside = r and MiningConfig.CaveAt(r.Position)
		if k == "Mine" and inside then
			return "ORE"
		end
		local c = MiningConfig.CaveById[def.Id or def.Cave]
		return if c then c.Name else "CAVE"
	elseif k == "Biome" or ((k == "Kill" or k == "Capture") and def.Biome and player:GetAttribute("Biome") ~= def.Biome) then
		return string.upper(Levels.BiomeName(def.Biome))
	elseif k == "Kill" then
		return "HUNT"
	elseif k == "Capture" then
		local stage = captureStage()
		return if stage == 1 then "ARMORY" elseif stage == 4 then "CAPTURE IT!" else "SING TO SLEEP"
	elseif k == "Mine" then
		return "ORE"
	elseif k == "Fish" then
		return if def.Zone == "Lava" then "LAVA DOCK" else "FISHING HUT"
	elseif k == "Fossil" then
		return "FOSSIL"
	elseif k == "Night" then
		return "BASE"
	elseif k == "Guardian" then
		return "CAVE"
	elseif k == "Own" then
		return if def.Rod then "FISHING HUT" elseif def.Pick then "PICKAXE STAND" else "ARMORY"
	elseif k == "Dino" then
		local t = journeyTarget(def)
		return if t == geneLabTarget() then "GENE LAB" else "GET DNA"
	end
	return ""
end

-- hints are written for PC
local function adapt(text: string): string
	if touch() then
		text = (string.gsub(text, "press %[E%]", "tap the button"))
		text = (string.gsub(text, "Press %[E%]", "Tap the button"))
	end
	return text
end

-- the target is looked up a few times a second (models are then followed every frame)
local function throttled(fn: () -> any): () -> Vector3?
	local last, cached = -1, nil
	return function()
		if os.clock() - last > 0.3 then
			last = os.clock()
			cached = fn()
		end
		if typeof(cached) == "Instance" then
			if not cached.Parent then
				last = -1
				return nil
			end
			return pivotOf(cached)
		end
		return cached
	end
end

local journeyCache = { Key = "", Def = nil :: any }
local function journeyDef(): any
	local c, s = journeyState()
	local def = c and JourneyConfig.Step(c, s)
	if not def then
		return nil
	end
	local key = `{c}:{s}`
	if journeyCache.Key ~= key then
		journeyCache.Key = key
		journeyCache.Def = {
			Title = def.Title,
			Label = "",
			Hint = function()
				return adapt(def.Hint)
			end,
			Target = throttled(function()
				return journeyTarget(def)
			end),
			Raw = def,
		}
	end
	return journeyCache.Def
end

-- UI ---------------------------------------------------------------------------------------------------------

local gui: ScreenGui
local tracker: Frame
local refs = {} :: any
local marker: BillboardGui
local markerAnchor: Part
local beam: Beam
local beamAtt0: Attachment
local edgeArrow: Frame

local function sfx(name: string, pitch: number?)
	pcall(function()
		require(Controllers.SfxController).Fx(name, nil, 1, pitch or 1)
	end)
end

local function step(): number
	return player:GetAttribute("TutorialStep") or DONE
end

local function chevron(parent: Instance, color: Color3, size: number): Frame
	-- an arrow drawn from two bars (points along +X)
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Size = UDim2.fromOffset(size, size)
	holder.Parent = parent
	for _, s in { -1, 1 } do
		local bar = Instance.new("Frame")
		bar.BackgroundColor3 = color
		bar.BorderSizePixel = 0
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.new(0.5, 0, 0.5, s * size * 0.17)
		bar.Size = UDim2.fromOffset(size * 0.62, size * 0.2)
		bar.Rotation = -s * 40 -- top bar slopes down to the tip on the right: ">"
		bar.Parent = holder
		UIKit.Corner(bar, 3)
		local st = UIKit.Stroke(bar, UIKit.INK, 2, 0)
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	end
	return holder
end

local mode: string? = nil -- "Tutorial" | "Journey" (v138)
local finding: any = nil -- v161 a FIND IT goal (UI.FindIt) sits on top of either until it's done or stopped
local accent = ORANGE
local journeyHidden = false -- HIDE pressed (this session)
local expandUntil = 0 -- v147 phones: the full card shows until then, otherwise the one-line strip
local compactShown: boolean? = nil
local applyCompact: (boolean?) -> () -- (below)
local lastHint = 0
local journeyBlocked = false -- the "you're ready" card is still up

local function buildTracker()
	-- v141: a glossy clay card with a coloured tab on top (orange tutorial / the biome's colour on the
	-- Journey), ink-outlined text, chunky step pips and little key-cap buttons
	local Cartoon = require(UI.Cartoon)
	tracker = Cartoon.Card(gui, Color3.fromRGB(78, 61, 52), { Name = "Tracker", Position = UDim2.fromOffset(18, 70), Size = UDim2.fromOffset(360, 118), SliceScale = 0.42 }) :: any
	local scale = Instance.new("UIScale")
	scale.Parent = tracker
	local function rescale()
		local vp = workspace.CurrentCamera.ViewportSize
		if touch() then
			-- phones: tucked right under the compass (HUD scale = vp.Y / 560), clear of the stats
			-- (left), the buttons (right) and the crosshair (center). v147: a one-line strip most of
			-- the time (see applyCompact), so this scale reads well without covering the view.
			local hudScale = math.clamp(vp.Y / 560, 0.6, 1)
			tracker.AnchorPoint = Vector2.new(0.5, 0)
			tracker.Position = UDim2.new(0.5, 0, 0, math.floor(4 + 30 * hudScale + 6))
			scale.Scale = math.clamp(vp.Y / 620, 0.55, 0.9)
		else
			tracker.AnchorPoint = Vector2.new(0, 0)
			tracker.Position = UDim2.fromOffset(18, 70)
			scale.Scale = require(Controllers.Device).HudScale() -- (v163: was up to 125 %)
		end
	end
	rescale()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	-- the coloured tab hanging over the top edge: "JOURNEY 1/8 · THE JUNGLE"
	local tab = Instance.new("Frame")
	tab.Name = "Tab"
	tab.BackgroundColor3 = ORANGE
	tab.AutomaticSize = Enum.AutomaticSize.X
	tab.Position = UDim2.fromOffset(12, -12)
	tab.Size = UDim2.fromOffset(40, 24)
	tab.ZIndex = 2
	tab.Parent = tracker
	UIKit.Corner(tab, 12)
	UIKit.Stroke(tab, UIKit.INK, 2.5, 0)
	local tabPad = Instance.new("UIPadding")
	tabPad.PaddingLeft = UDim.new(0, 10)
	tabPad.PaddingRight = UDim.new(0, 10)
	tabPad.Parent = tab
	refs.trackerTab = tab
	refs.stepLabel = UIKit.Label({
		Text = "",
		FontFace = Theme.Display,
		TextSize = 12,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeColor3 = UIKit.INK,
		TextStrokeTransparency = 0,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 24),
		ZIndex = 3,
		Parent = tab,
	})
	refs.title = UIKit.Label({
		Text = "",
		FontFace = Theme.Display,
		TextSize = 21,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeColor3 = UIKit.INK,
		TextStrokeTransparency = 0,
		Position = UDim2.fromOffset(14, 18),
		Size = UDim2.new(1, -28, 0, 26),
		ZIndex = 2,
		Parent = tracker,
	})
	-- (long Journey titles shrink instead of running off the panel)
	refs.title.TextScaled = true
	-- v154: a big picture of the goal on a round badge (kids who can't read yet still get it):
	-- hangs off the right edge on PC, the left edge on phones (fitBadge)
	local Icons = require(ReplicatedStorage.Shared.Config.Icons)
	local badge = Instance.new("ImageLabel")
	badge.Name = "GoalIcon"
	badge.BackgroundTransparency = 1
	badge.Image = Icons.Pre.Medallion
	badge.ImageColor3 = Color3.fromRGB(255, 236, 200)
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Size = UDim2.fromOffset(62, 62)
	badge.ZIndex = 4
	badge.Parent = tracker
	local badgeScale = Instance.new("UIScale")
	badgeScale.Parent = badge
	local pic = Instance.new("ImageLabel")
	pic.Name = "Pic"
	pic.BackgroundTransparency = 1
	pic.ScaleType = Enum.ScaleType.Fit
	pic.AnchorPoint = Vector2.new(0.5, 0.5)
	pic.Position = UDim2.fromScale(0.5, 0.5)
	pic.Size = UDim2.fromScale(0.72, 0.72)
	pic.ZIndex = 5
	pic.Parent = badge
	refs.goalBadge, refs.goalPic, refs.goalScale = badge, pic, badgeScale
	local titleFit = Instance.new("UITextSizeConstraint")
	titleFit.MaxTextSize = 21
	titleFit.MinTextSize = 12
	titleFit.Parent = refs.title
	refs.titleFit = titleFit
	refs.hint = UIKit.Label({
		Text = "",
		FontFace = Theme.Body,
		TextSize = 14,
		TextColor3 = Color3.fromRGB(255, 240, 215),
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(14, 46),
		Size = UDim2.new(1, -28, 0, 40),
		ZIndex = 2,
		Parent = tracker,
	})
	-- v138 the level bar on "Reach Level N" Journey goals (where the step pips are)
	local xpBack = Instance.new("Frame")
	xpBack.BackgroundColor3 = Color3.fromRGB(40, 30, 26)
	xpBack.BorderSizePixel = 0
	xpBack.Position = UDim2.new(0, 14, 1, -21)
	xpBack.Size = UDim2.new(1, -150, 0, 10)
	xpBack.Visible = false
	xpBack.ZIndex = 2
	xpBack.Parent = tracker
	UIKit.Corner(xpBack, 5)
	UIKit.Stroke(xpBack, UIKit.INK, 1.5, 0)
	local xpFill = Instance.new("Frame")
	xpFill.BackgroundColor3 = ORANGE
	xpFill.BorderSizePixel = 0
	xpFill.Size = UDim2.fromScale(0, 1)
	xpFill.ZIndex = 3
	xpFill.Parent = xpBack
	UIKit.Corner(xpFill, 5)
	refs.xpBack, refs.xpFill = xpBack, xpFill
	refs.pips = {}
	for i = 1, #STEPS do
		local pip = Instance.new("Frame")
		pip.BorderSizePixel = 0
		pip.Position = UDim2.new(0, 14 + (i - 1) * 40, 1, -20)
		pip.Size = UDim2.fromOffset(34, 9)
		pip.ZIndex = 2
		pip.Parent = tracker
		UIKit.Corner(pip, 5)
		UIKit.Stroke(pip, UIKit.INK, 1.5, 0)
		refs.pips[i] = pip
	end
	refs.distance = UIKit.Label({
		Text = "",
		FontFace = Theme.Display,
		TextSize = 12,
		TextColor3 = ORANGE,
		TextStrokeColor3 = UIKit.INK,
		TextStrokeTransparency = 0,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -14, 1, -11),
		Size = UDim2.fromOffset(120, 14),
		ZIndex = 2,
		Parent = tracker,
	})
	-- little key-cap buttons (top right)
	local function capButton(text: string, color: Color3, textColor: Color3, w: number, x: number): TextButton
		local b = Instance.new("TextButton")
		b.Text = text
		b.FontFace = Theme.Display
		b.TextSize = 11
		b.TextColor3 = textColor
		b.BackgroundColor3 = color
		b.AutoButtonColor = true
		b.AnchorPoint = Vector2.new(1, 0)
		b.Position = UDim2.new(1, x, 0, -9)
		b.Size = UDim2.fromOffset(w, 20)
		b.ZIndex = 3
		b.Parent = tracker
		UIKit.Corner(b, 10)
		UIKit.Stroke(b, UIKit.INK, 2, 0)
		return b
	end
	local skip = capButton("SKIP", Color3.fromRGB(245, 240, 225), UIKit.INK, 54, -10)
	refs.skip = skip
	-- v138 optional Journey goals (bosses, Elders) can be skipped
	local skipStep = capButton("SKIP GOAL", Color3.fromRGB(170, 110, 55), Color3.new(1, 1, 1), 78, -70)
	skipStep.TextStrokeColor3 = UIKit.INK
	skipStep.TextStrokeTransparency = 0
	skipStep.Visible = false
	skipStep.Activated:Connect(function()
		Net.Get("Journey"):FireServer("Skip")
	end)
	refs.skipStep = skipStep
	-- v147 phones: tapping the strip opens the full card (the hint) for a few seconds
	local tap = Instance.new("TextButton")
	tap.Name = "Tap"
	tap.Text = ""
	tap.BackgroundTransparency = 1
	tap.Size = UDim2.fromScale(1, 1)
	tap.ZIndex = 1
	tap.Parent = tracker
	refs.tap = tap
	tracker.Visible = false
end

-- v138 the Journey tucked away: a small pill that brings it back
local function buildPill(onOpen: () -> ())
	local pill = Instance.new("TextButton")
	pill.Name = "JourneyPill"
	pill.Text = "+ JOURNEY"
	pill.FontFace = Theme.Display
	pill.TextSize = 15
	pill.TextColor3 = Color3.new(1, 1, 1)
	pill.TextStrokeColor3 = UIKit.INK
	pill.TextStrokeTransparency = 0
	pill.BackgroundColor3 = ORANGE
	pill.Size = UDim2.fromOffset(132, 32)
	pill.Visible = false
	pill.Parent = gui
	UIKit.Corner(pill, 16)
	UIKit.Stroke(pill, UIKit.INK, 2.5, 0)
	pill.Activated:Connect(onOpen)
	refs.pill = pill
end

local function buildWaypoint()
	markerAnchor = Instance.new("Part")
	markerAnchor.Name = "PH_TutorialTarget"
	markerAnchor.Anchored = true
	markerAnchor.CanCollide = false
	markerAnchor.CanQuery = false
	markerAnchor.CanTouch = false
	markerAnchor.Transparency = 1
	markerAnchor.Size = Vector3.one
	markerAnchor.Parent = workspace.CurrentCamera
	marker = Instance.new("BillboardGui")
	marker.AlwaysOnTop = true
	marker.LightInfluence = 0
	marker.Size = UDim2.fromOffset(120, 90)
	marker.StudsOffset = Vector3.new(0, 7, 0)
	marker.Adornee = markerAnchor
	marker.Parent = gui
	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0)
	ring.Position = UDim2.fromScale(0.5, 0)
	ring.Size = UDim2.fromOffset(44, 44)
	ring.BackgroundColor3 = ORANGE
	ring.Parent = marker
	UIKit.Corner(ring, 22)
	UIKit.Stroke(ring, UIKit.INK, 3, 0)
	refs.markerIcon = UIKit.Label({ Text = "!", FontFace = Theme.Display, TextSize = 28, TextColor3 = Color3.new(1, 1, 1), TextStrokeColor3 = UIKit.INK, TextStrokeTransparency = 0, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = ring })
	refs.markerRing = ring
	refs.markerText = UIKit.Label({ Text = "", FontFace = Theme.Display, TextSize = 15, TextColor3 = Color3.new(1, 1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextStrokeColor3 = UIKit.INK, TextStrokeTransparency = 0, Position = UDim2.fromOffset(0, 48), Size = UDim2.new(1, 0, 0, 18), Parent = marker })
	refs.markerDist = UIKit.Label({ Text = "", FontFace = Theme.Mono, TextSize = 13, TextColor3 = ORANGE, TextXAlignment = Enum.TextXAlignment.Center, TextStrokeColor3 = UIKit.INK, TextStrokeTransparency = 0, Position = UDim2.fromOffset(0, 68), Size = UDim2.new(1, 0, 0, 16), Parent = marker })
	-- the guide line on the ground, from your feet to the goal
	local tgt = Instance.new("Attachment")
	tgt.Parent = markerAnchor
	beamAtt0 = Instance.new("Attachment")
	beam = Instance.new("Beam")
	beam.Attachment1 = tgt
	beam.Color = ColorSequence.new(ORANGE)
	beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.7, 0.45), NumberSequenceKeypoint.new(1, 1) })
	beam.Width0 = 0.6
	beam.Width1 = 0.6
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.Segments = 1
	beam.Parent = markerAnchor
	marker.Enabled = false
	beam.Enabled = false
	-- arrow on the screen edge when the goal is behind you / off screen
	edgeArrow = Instance.new("Frame")
	edgeArrow.Name = "EdgeArrow"
	edgeArrow.BackgroundTransparency = 1
	edgeArrow.AnchorPoint = Vector2.new(0.5, 0.5)
	edgeArrow.Size = UDim2.fromOffset(56, 56)
	edgeArrow.Visible = false
	edgeArrow.Parent = gui
	local bg = Instance.new("Frame")
	bg.AnchorPoint = Vector2.new(0.5, 0.5)
	bg.Position = UDim2.fromScale(0.5, 0.5)
	bg.Size = UDim2.fromOffset(52, 52)
	bg.BackgroundColor3 = Color3.fromRGB(56, 43, 37)
	bg.BackgroundTransparency = 0.25
	bg.Parent = edgeArrow
	UIKit.Corner(bg, 26)
	refs.edgeStroke = UIKit.Stroke(bg, ORANGE, 2.5, 0)
	local arrow = chevron(edgeArrow, ORANGE, 34)
	arrow.Position = UDim2.fromScale(0.5, 0.5)
	refs.edgeInner = arrow
end

local function burst(text: string, sub: string?)
	-- v141: big gold Luckiest Guy letters popping out over sun rays
	local Cartoon = require(UI.Cartoon)
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.36)
	holder.Size = UDim2.fromOffset(640, 100)
	holder.Parent = gui
	local pop = Instance.new("UIScale")
	local size = if touch() then 0.55 else 1 -- v147: smaller on phones, it sits over the crosshair
	pop.Scale = 0.55 * size
	pop.Parent = holder
	TweenService:Create(pop, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = size }):Play()
	Cartoon.Burst(holder, Color3.fromRGB(255, 205, 90), 300, { Position = UDim2.fromOffset(320, 30), ImageTransparency = 0.45 })
	Cartoon.TitleText(holder, text, 48, {
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Color3.fromRGB(255, 215, 80),
		Size = UDim2.new(1, 0, 0, 56),
		ZIndex = 2,
	})
	if sub then
		Cartoon.Text(holder, sub, 20, {
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(0, 60),
			Size = UDim2.new(1, 0, 0, 26),
			ZIndex = 2,
		})
	end
	task.delay(1.8, function()
		for _, d in holder:GetDescendants() do
			if d:IsA("TextLabel") then
				TweenService:Create(d, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			elseif d:IsA("ImageLabel") then
				TweenService:Create(d, TweenInfo.new(0.4), { ImageTransparency = 1 }):Play()
			end
		end
		task.wait(0.45)
		holder:Destroy()
	end)
end

-- Cards -------------------------------------------------------------------------------------------------------

-- v155: a toy-brick window (owner: "give it that stud texture, more detail, cool things"): an orange
-- brick with studs on top and over the header, slow sun rays turning behind it, a gold title that
-- rocks a little, the subtitle on a red ribbon, twinkling sparkles, a studded baseplate inside, three
-- picture tiles that hop in one by one (number medallion, big bobbing icon on a glow, studs on top),
-- arrows nudging between them and a big green brick button with a pulsing glow. Every animation is a
-- tween owned by the card and cancelled when it closes (nothing runs per frame).
-- tiles: { { heading, text, icon? } }
local function card(title: string, subtitle: string, tiles: { { string } }, button: string, onGo: () -> (), secondary: string?, onSecondary: (() -> ())?)
	State.SetMouseFree("TutorialCard", true)
	local Cartoon = require(UI.Cartoon)
	local INK = UIKit.INK
	local BRICK = Color3.fromRGB(240, 150, 45)
	local W, H = 760, 490
	local tweens: { Tween } = {}
	local function loop(inst: Instance, info: TweenInfo, goal: { [string]: any }): Tween
		local tw = TweenService:Create(inst, info, goal)
		tw:Play()
		table.insert(tweens, tw)
		return tw
	end
	local forever = function(t: number): TweenInfo
		return TweenInfo.new(t, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	end

	local dim = Instance.new("Frame")
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 1
	dim.Size = UDim2.fromScale(1, 1)
	dim.ZIndex = 20
	dim.Parent = gui
	TweenService:Create(dim, TweenInfo.new(0.3), { BackgroundTransparency = 0.4 }):Play()
	-- big soft rays turning behind the whole card
	local rays = Cartoon.Burst(dim, Color3.fromRGB(255, 215, 110), 1100, { ImageTransparency = 1, Rotation = 0 })
	TweenService:Create(rays, TweenInfo.new(0.5), { ImageTransparency = 0.72 }):Play()
	loop(rays, TweenInfo.new(40, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), { Rotation = 360 })

	local panel = Instance.new("Frame")
	panel.Name = "Card"
	panel.BackgroundTransparency = 1
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.55)
	panel.Size = UDim2.fromOffset(W, H)
	panel.ZIndex = 21
	panel.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local vp = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.clamp(math.min((vp.X - 30) / W, (vp.Y - 50) / H, require(Controllers.Device).MenuScale()), 0.45, 1.3)
	TweenService:Create(panel, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Position = UDim2.fromScale(0.5, 0.5) }):Play()
	local slab = Cartoon.Slab(panel, BRICK, 0.6)
	slab.ZIndex = 21
	Cartoon.StudFace(slab, Cartoon.Lighten(BRICK, 0.22), { Position = UDim2.fromOffset(14, 12), Size = UDim2.new(1, -28, 0, 98), Transparency = 0.45, Stud = 24 })
	Cartoon.StudTop(panel, BRICK, { Width = 30, Inset = 44, ZIndex = 22 })

	local well = Instance.new("Frame")
	well.Name = "Body"
	well.BackgroundColor3 = Cartoon.WELL
	well.BackgroundTransparency = 0.04
	well.Position = UDim2.fromOffset(16, 118)
	well.Size = UDim2.new(1, -32, 1, -134)
	well.ZIndex = 22
	well.Parent = panel
	UIKit.Corner(well, 14)
	local ws = Instance.new("UIStroke")
	ws.Color = INK
	ws.Thickness = 2.5
	ws.Parent = well
	Cartoon.StudFace(well, Color3.fromRGB(150, 125, 110), { Transparency = 0.86, Inset = 6, Stud = 30 })

	-- the title: big gold letters, rocking gently
	local titleLabel = Cartoon.TitleText(panel, title, 46, {
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Color3.fromRGB(255, 226, 90),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 6),
		Size = UDim2.new(1, -120, 0, 52),
		TextScaled = true,
		Rotation = -1.5,
		ZIndex = 24,
	})
	local tcap = Instance.new("UITextSizeConstraint")
	tcap.MaxTextSize = 46
	tcap.Parent = titleLabel
	loop(titleLabel, forever(1.7), { Rotation = 1.5 })
	-- the subtitle on a red ribbon
	local ribbon = Cartoon.Ribbon(panel, subtitle, Color3.fromRGB(205, 60, 50), {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 62),
		Size = UDim2.fromOffset(math.clamp(#subtitle * 11 + 130, 320, 620), 44),
		ZIndex = 24,
	})
	ribbon.Name = "Subtitle"
	-- twinkling sparkles around the title
	for k, spot in { { 0.14, 22, 30 }, { 0.86, 26, 26 }, { 0.22, 70, 20 }, { 0.79, 74, 22 } } do
		local sp = Cartoon.Icon(panel, "Sparkle", spot[3], {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(spot[1], 0, 0, spot[2]),
			ZIndex = 25,
		})
		sp.Interactable = false
		local big = spot[3] + 12
		task.delay(k * 0.35, function()
			if sp.Parent then
				loop(sp, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Size = UDim2.fromOffset(big, big), Rotation = 45 })
			end
		end)
	end
	Cartoon.Decorate(panel, {
		{ "Fern", 0, 1, -14, 12, 60, -18 },
		{ "Leaf", 0, 1, 22, 18, 40, 30 },
		{ "Bone", 1, 1, 8, 14, 48, -15 },
		{ "Ammonite", 1, 0, 12, -12, 40, 0 },
	}, 26)

	-- the tiles: they hop in one after another
	local TILE_COLORS = { Color3.fromRGB(215, 70, 60), Color3.fromRGB(60, 150, 225), Color3.fromRGB(120, 190, 70) }
	local n = #tiles
	local w, gap, th, ty = 212, 22, 204, 150
	local x0 = (W - (n * w + (n - 1) * gap)) / 2
	for i, t in tiles do
		local color = TILE_COLORS[(i - 1) % #TILE_COLORS + 1]
		local tile = Cartoon.Card(panel, color:Lerp(Color3.fromRGB(70, 54, 46), 0.5), {
			Name = "Tile" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(x0 + (i - 1) * (w + gap) + w / 2, ty + th / 2),
			Size = UDim2.fromOffset(w, th),
			SliceScale = 0.42,
			ZIndex = 23,
		})
		Cartoon.StudTop(tile, color:Lerp(Color3.fromRGB(70, 54, 46), 0.5), { Width = 24, Inset = 34 })
		local hop = Instance.new("UIScale")
		hop.Scale = 0
		hop.Parent = tile
		TweenService:Create(hop, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0, false, 0.15 + i * 0.13), { Scale = 1 }):Play()
		-- the step number on a medallion on the top-left corner
		local medal = Instance.new("ImageLabel")
		medal.Name = "Number"
		medal.BackgroundTransparency = 1
		medal.Image = require(ReplicatedStorage.Shared.Config.Icons).Pre.Medallion
		medal.ImageColor3 = Cartoon.Lighten(color, 0.35)
		medal.AnchorPoint = Vector2.new(0.5, 0.5)
		medal.Position = UDim2.fromOffset(16, 14)
		medal.Size = UDim2.fromOffset(48, 48)
		medal.Rotation = -10
		medal.ZIndex = 26
		medal.Parent = tile
		Cartoon.TitleText(medal, tostring(i), 26, { TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 27 })
		-- a big picture on a glow, bobbing
		if t[3] then
			local tileRays = Cartoon.Burst(tile, Cartoon.Lighten(color, 0.6), 150, { Position = UDim2.new(0.5, 0, 0, 52), ImageTransparency = 0.3, ZIndex = 24 })
			loop(tileRays, TweenInfo.new(9 + i, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), { Rotation = if i % 2 == 0 then -360 else 360 })
			local icon = Cartoon.Icon(tile, t[3], 70, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 52), ZIndex = 25 })
			loop(icon, forever(1.1 + i * 0.17), { Position = UDim2.new(0.5, 0, 0, 45), Rotation = if i % 2 == 0 then 6 else -6 })
		end
		local head = Cartoon.Text(tile, t[1], 22, { TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(8, 94), Size = UDim2.new(1, -16, 0, 28), TextScaled = true, ZIndex = 25 })
		local hcap = Instance.new("UITextSizeConstraint")
		hcap.MaxTextSize = 22
		hcap.Parent = head
		Cartoon.BodyText(tile, t[2], 17, {
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Top,
			Position = UDim2.fromOffset(12, 124),
			Size = UDim2.new(1, -24, 0, 74),
			ZIndex = 25,
		})
		if i < n then
			local arrow = chevron(panel, Color3.fromRGB(255, 205, 60), 26)
			local ax = x0 + i * (w + gap) - gap / 2
			arrow.Position = UDim2.fromOffset(ax, ty + th / 2)
			arrow.ZIndex = 25
			for _, d in arrow:GetChildren() do
				(d :: Frame).ZIndex = 25
			end
			loop(arrow, forever(0.5), { Position = UDim2.fromOffset(ax + 5, ty + th / 2) })
		end
	end

	-- the big green brick button, with a glow pulsing behind it
	local goY = if secondary then -48 else -30
	local goGlow = Cartoon.Glow(panel, Color3.fromRGB(140, 255, 120), 360, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 1, goY - 29),
		Size = UDim2.fromOffset(380, 110),
		ImageTransparency = 0.7,
		ZIndex = 23,
	})
	loop(goGlow, forever(0.8), { ImageTransparency = 0.35, Size = UDim2.fromOffset(420, 130) })
	local close
	local go = Cartoon.GlossButton({
		Parent = panel,
		Name = "Go",
		Text = button,
		Color = Color3.fromRGB(70, 205, 80),
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, goY),
		Size = UDim2.fromOffset(300, 58),
		TextSize = 28,
		ZIndex = 24,
	})
	Cartoon.Shine(go, 2.5, 18)
	local function finish(fn: (() -> ())?)
		if not panel.Parent then
			return
		end
		for _, tw in tweens do
			tw:Cancel()
		end
		TweenService:Create(rays, TweenInfo.new(0.2), { ImageTransparency = 1 }):Play()
		TweenService:Create(dim, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
		panel:Destroy()
		task.delay(0.3, function()
			dim:Destroy()
		end)
		State.SetMouseFree("TutorialCard", false)
		if fn then
			fn()
		end
	end
	close = finish
	go.Activated:Connect(function()
		finish(onGo)
	end)
	if secondary then
		local s = Instance.new("TextButton")
		s.Text = secondary
		s.FontFace = Theme.Body
		s.TextSize = 14
		s.TextColor3 = Color3.fromRGB(215, 200, 180)
		s.BackgroundTransparency = 1
		s.AnchorPoint = Vector2.new(0.5, 1)
		s.Position = UDim2.new(0.5, 0, 1, -22)
		s.Size = UDim2.fromOffset(240, 22)
		s.ZIndex = 24
		s.Parent = panel
		s.Activated:Connect(function()
			finish(onSecondary)
		end)
	end
	-- keyboard / gamepad: Enter, Space or A starts
	local conn
	conn = UserInputService.InputBegan:Connect(function(input)
		if not panel.Parent then
			conn:Disconnect()
			return
		end
		if input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
			conn:Disconnect()
			close(onGo)
		end
	end)
	sfx("TabletOpen")
end

local trackerOn = false
local function applyVisible(on: boolean)
	trackerOn = on
	tracker.Visible = on
	marker.Enabled = on
	beam.Enabled = on
	if not on then
		edgeArrow.Visible = false
	end
end

-- v154 the goal picture's room: (left inset, right inset) for the text beside it
local function badgePads(): (number, number)
	if touch() then
		return 22, 0
	end
	return 0, 22
end

-- the badge sits on the left edge on phones (the strip is centred) and the right edge on PC
-- (the card is against the left of the screen)
local function fitBadge(compact: boolean)
	local b = refs.goalBadge
	if not b then
		return
	end
	local size = if compact then 50 else 62
	b.Size = UDim2.fromOffset(size, size)
	b.Position = if touch() then UDim2.new(0, 2, 0.5, 0) else UDim2.new(1, -2, 0.5, 0)
end

-- names from the UI sheets or the item / fish pictures (like Cartoon.Icon)
local GOAL_ICONS = {
	Kill = "Target", Landmark = "Map", Cave = "Mining", Mine = "Pickaxe", Night = "Moon", Level = "XP",
	Biome = "Footprint", Own = "Armory", Fish = "Fishing", Fossil = "Fossil", Capture = "Paw",
	Guardian = "Boss", Boss = "Boss", Dino = "GeneLab",
}
local shownIcon = ""
local function setGoalIcon(name: string?)
	local pic = refs.goalPic
	if not pic then
		return
	end
	name = name or "Info"
	if name == shownIcon then
		return
	end
	shownIcon = name
	local Icons = require(ReplicatedStorage.Shared.Config.Icons)
	if not Icons.HasUI(name) and Icons.HasItem(name) then
		Icons.ItemImage(pic, name)
	else
		Icons.UIImage(pic, name)
	end
	-- a little pop so the eye goes to it
	refs.goalScale.Scale = 1.35
	TweenService:Create(refs.goalScale, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

-- v138: the tutorial is orange; each Journey chapter takes its biome's colour
local function setLook(kind: string?)
	local journey = kind == "Journey"
	local c = journeyState()
	local chapter = c and JourneyConfig.Chapters[c]
	accent = if finding then finding.Color elseif journey and chapter then (Levels.BiomeColors[chapter.Biome] or ORANGE) else ORANGE
	refs.trackerTab.BackgroundColor3 = accent
	refs.distance.TextColor3 = accent
	refs.markerRing.BackgroundColor3 = accent
	refs.markerDist.TextColor3 = accent
	refs.edgeStroke.Color = accent
	for _, bar in refs.edgeInner:GetChildren() do
		if bar:IsA("Frame") then
			bar.BackgroundColor3 = accent
		end
	end
	refs.xpFill.BackgroundColor3 = accent
	refs.pill.BackgroundColor3 = accent
	beam.Color = ColorSequence.new(accent)
	refs.skip.Text = if finding then "STOP" elseif journey then "HIDE" else "SKIP"
	tracker.Size = UDim2.fromOffset(360, if journey then 134 else 118)
	local inL, inR = badgePads()
	refs.hint.Size = UDim2.new(1, -28 - inL - inR, 0, if journey then 56 else 40)
	if not journey then
		refs.skipStep.Visible = false
		refs.xpBack.Visible = false
		for _, pip in refs.pips do
			pip.Visible = not finding
		end
	end
	compactShown = nil -- (re-apply the phone strip on the next frame)
end

-- v147 phones: the tracker is a one-line strip (goal + distance) so it never covers the view. It opens
-- into the full card (the how-to hint, step pips) for a few seconds when a new goal starts or when you
-- tap it, then folds back up.
local EXPAND_SECONDS = 6
local function expandFor(seconds: number)
	expandUntil = os.clock() + seconds
end
applyCompact = function(force: boolean?)
	local compact = touch() and os.clock() >= expandUntil
	if compact == compactShown and not force then
		if compact then
			-- (render() turns the pips / level bar back on every half second)
			refs.xpBack.Visible = false
			for _, pip in refs.pips do
				pip.Visible = false
			end
		end
		return
	end
	compactShown = compact
	local journey = mode == "Journey" or finding ~= nil
	local inL, inR = badgePads()
	fitBadge(compact)
	if compact then
		tracker.Size = UDim2.fromOffset(410, 50)
		refs.hint.Visible = false
		refs.xpBack.Visible = false
		for _, pip in refs.pips do
			pip.Visible = false
		end
		refs.title.Position = UDim2.fromOffset(14 + inL, 14)
		refs.title.Size = UDim2.new(1, -112 - inL, 0, 28)
		refs.titleFit.MinTextSize = 9
		refs.distance.AnchorPoint = Vector2.new(1, 0.5)
		refs.distance.Position = UDim2.new(1, -12, 0, 29)
		refs.distance.Size = UDim2.fromOffset(88, 18)
		refs.distance.TextSize = 15
	else
		refs.titleFit.MinTextSize = 12
		tracker.Size = UDim2.fromOffset(360, if journey then 134 else 118)
		refs.hint.Visible = true
		refs.title.Position = UDim2.fromOffset(14 + inL, 18)
		refs.title.Size = UDim2.new(1, -28 - inL - inR, 0, 26)
		refs.hint.Position = UDim2.fromOffset(14 + inL, 46)
		refs.hint.Size = UDim2.new(1, -28 - inL - inR, 0, if journey then 56 else 40)
		refs.distance.AnchorPoint = Vector2.new(1, 1)
		refs.distance.Position = UDim2.new(1, -14, 1, -11)
		refs.distance.Size = UDim2.fromOffset(120, 14)
		refs.distance.TextSize = 12
		if not journey then
			for _, pip in refs.pips do
				pip.Visible = true
			end
		end
		lastHint = 0 -- (render now: the Journey pips / level bar come back)
	end
end

local function showTracker(on: boolean)
	if finding then
		return -- (stopFinding brings the right goal back)
	end
	if on and step() >= DONE then
		on = false -- (skipped while the welcome card was still up)
	end
	if on then
		mode = "Tutorial"
		setLook(mode)
	elseif mode == "Tutorial" then
		mode = nil
	end
	applyVisible(on)
end

local render -- (forward)

-- v138: once the tutorial is done the tracker shows the Journey (unless HIDE was pressed)
local function showJourney()
	if step() < DONE or finding then
		return
	end
	local c = journeyState()
	if not c or journeyBlocked then
		if mode == "Journey" then
			mode = nil
		end
		applyVisible(false)
		return
	end
	mode = "Journey"
	setLook(mode)
	applyVisible(not journeyHidden)
	render()
end

local function hideJourney(hidden: boolean)
	journeyHidden = hidden
	if hidden then
		applyVisible(false)
	else
		showJourney()
	end
	sfx("TabletOpen", if hidden then 0.85 else 1.1)
end

local function welcome()
	-- (v153: a few big words per box; kids don't read paragraphs)
	card("WELCOME, RANGER", "You're stuck in a valley full of dinosaurs!", {
		{ "HUNT", "Shoot dinos. Earn Credits!", "Target" },
		{ "SELL & CRAFT", "Sell amber at the base. Craft cool gear.", "CoinStack" },
		{ "BECOME A DINO!", "Collect a dino's DNA, then PLAY AS IT!", "DinoHead" },
	}, "LET'S GO", function()
		showTracker(true)
	end, "skip the tutorial", function()
		Net.Get("Tutorial"):FireServer("Skip")
	end)
end

local function finished()
	showTracker(false)
	journeyBlocked = true -- (the Journey starts after the "you're ready" card)
	burst("TRAINING COMPLETE", "+500 Credits")
	sfx("LevelUp")
	task.delay(2.2, function()
		-- wait until the tablet is closed and the level-up card is gone (v153: one card at a time)
		require(script.Parent.Popups).WaitTurn("Welcome", 0.6, 30)
		card("YOU'RE READY", "Now follow your Journey!", {
			{ "FOLLOW THE JOURNEY", "Your next goal is in the corner. Follow the arrow!", "Footprint" },
			{ "LEVEL UP", "New levels open new places and new gear.", "Rocket" },
			{ "NIGHT FALLS", "Big dinos and a boss come out. Team up!", "RedMoon" },
		}, "LET'S GO", function()
			journeyBlocked = false
			showJourney()
		end)
	end)
end

-- Loop ------------------------------------------------------------------------------------------------------------

-- v138: where a "Reach Level N" goal started (the level before it), for the bar
local function levelStart(c: number, s: number): number
	local chapter = JourneyConfig.Chapters[c]
	for i = s - 1, 1, -1 do
		local d = chapter.Steps[i]
		if d.Kind == "Level" then
			return d.Level
		end
	end
	local prev = JourneyConfig.Chapters[c - 1]
	return if prev then prev.EndLevel else 1
end

local function renderJourney()
	local c, s, p = journeyState()
	local chapter = c and JourneyConfig.Chapters[c]
	local def = chapter and s and chapter.Steps[s]
	if not def then
		return
	end
	local need = JourneyConfig.Need(def)
	refs.stepLabel.Text = `JOURNEY {c}/{#JourneyConfig.Chapters}  ·  {chapter.Name}`
	refs.title.Text = if need > 1 then `{def.Title}   {math.min(p or 0, need)}/{need}` else def.Title
	local hint = adapt(def.Hint)
	local isLevel = def.Kind == "Level"
	if isLevel then
		-- the bar fills from the level this goal started at to the one it asks for
		local lv = player:GetAttribute("ExplorerLevel") or 1
		local xp = player:GetAttribute("ExplorerXP") or 0
		local from = levelStart(c, s)
		local have = Levels.TotalTo(lv) + xp - Levels.TotalTo(from)
		local want = math.max(1, Levels.TotalTo(def.Level) - Levels.TotalTo(from))
		refs.xpFill.Size = UDim2.fromScale(math.clamp(have / want, 0, 1), 1)
		refs.distance.Text = `LV {lv}  ·  GOAL {def.Level}`
		local tip = Levels.Tips[1 + math.floor(os.clock() / 7) % #Levels.Tips]
		hint ..= ` Tip: {tip}`
	elseif def.Kind == "Night" and isNight() then
		hint = "It's night! Survive until dawn: stay inside the base walls, or hunt for x1.75 XP."
	elseif def.Kind == "Dino" and not def.Biome then
		hint = dinoHint()
	elseif def.Kind == "Capture" then
		local stage = captureStage()
		hint = CAPTURE_HINTS[stage]
		if stage == 2 then
			for i, item in State.Hotbar or {} do
				if item and item.Id == SLEEP_WEAPON then
					hint = `Step 1 of 3: Hold your LULLABY CONCH (the pink shell): {key(`press [{i}]`, `tap slot {i}`)} on your gun bar.`
					break
				end
			end
		end
		if touch() then
			hint = (string.gsub(hint, "HOLD %[E%] next to it", "HOLD the CAPTURE button"))
		end
		if stage == 1 then
			local need = SLEEP_COST - (player:GetAttribute("Credits") or 0)
			if need > 0 then
				hint ..= ` You need {need} more Credits: hunt dinos to earn them.`
			end
		end
	end
	refs.hint.Text = hint
	setGoalIcon(GOAL_ICONS[def.Kind])
	refs.xpBack.Visible = isLevel
	refs.markerText.Text = journeyLabel(def)
	for i, pip in refs.pips do
		pip.Visible = i <= #chapter.Steps and not isLevel
		pip.BackgroundColor3 = if i < s then Color3.fromRGB(120, 220, 120) elseif i == s then accent else Color3.fromRGB(150, 128, 110)
	end
	refs.skipStep.Visible = def.Optional == true
end

local lastGoalKey = ""
local function newGoal(key: string)
	-- v147 phones: a new goal opens the full card for a moment so the hint gets read
	-- (only once you can see it: not behind the welcome card or a menu)
	if key ~= lastGoalKey and tracker.Visible then
		lastGoalKey = key
		if touch() then
			expandFor(EXPAND_SECONDS)
		end
	end
end

-- v161 FIND IT: what you're missing, how many you have, and how to get it
local function stopFinding()
	if not finding then
		return
	end
	finding = nil
	mode = nil
	if step() < DONE then
		showTracker(true)
	else
		applyVisible(false)
		showJourney()
	end
end

local function renderFind()
	local f = finding
	local have = if f.Need then math.min(f.Have(), f.Need) else 0
	if f.Need and have >= f.Need and not f.Got then
		f.Got = true
		sfx("Reward", 1.1)
		burst("YOU GOT IT!", if f.Back then "Now go back and craft it!" else nil)
		if not f.Back then
			stopFinding()
			return
		end
		f.Title, f.Hint, f.Label, f.Icon = "NOW GO CRAFT IT!", "Go back to the CRAFTING station at the base.", "CRAFTING", "Crafting"
		f.Target = throttled(craftingTarget)
		f.Color = Color3.fromRGB(80, 205, 80)
		setLook(mode)
		expandFor(EXPAND_SECONDS)
	end
	refs.stepLabel.Text = if f.Got then "YOU HAVE ENOUGH!" else "FIND IT"
	refs.title.Text = if f.Need and not f.Got then `{f.Title}   {have}/{f.Need}` else f.Title
	refs.hint.Text = f.Hint
	setGoalIcon(f.Icon)
	refs.markerText.Text = f.Label
	refs.skipStep.Visible = false
	for _, pip in refs.pips do
		pip.Visible = false
	end
	refs.xpBack.Visible = f.Need ~= nil and not f.Got
	if f.Need then
		refs.xpFill.Size = UDim2.fromScale(math.clamp(have / f.Need, 0, 1), 1)
	end
end

-- def = { Title, Hint, Label, Icon, Color, Target = fn, Need?, Have? = fn, Back? = "Crafting" }
function TutorialUI.Find(def: any)
	if step() < DONE and not trackerOn then
		return -- (the welcome card is still up)
	end
	local f = table.clone(def)
	f.Target = throttled(def.Target)
	finding = f
	setLook(mode)
	applyVisible(true)
	expandFor(EXPAND_SECONDS)
	render()
	sfx("TabletOpen", 1.2)
end

function TutorialUI.StopFinding()
	stopFinding()
end

-- where things are (UI.FindIt)
TutorialUI.Targets = {
	Amber = amberTarget, Fossil = fossilTarget, WildDino = wildDino, FishSpot = fishSpot,
	GateInto = gateInto, CaveEntrance = caveEntrance, OpenBiome = openBiome, Crafting = craftingTarget,
}

function render()
	if finding then
		renderFind()
		return
	end
	if mode == "Journey" then
		renderJourney()
		local c, s = journeyState()
		local def = c and JourneyConfig.Step(c, s)
		-- (the capture goal's card pops open again at each of its little steps)
		newGoal(if def and def.Kind == "Capture" then `J{c}.{s}.{captureStage()}` elseif def and def.Kind == "Dino" then `J{c}.{s}.{(dinoStage())}` else `J{c}.{s}`)
		return
	end
	local s = step()
	local def = STEPS[s]
	if not def then
		return
	end
	newGoal(`T{s}`)
	refs.stepLabel.Text = `TUTORIAL  ·  STEP {s}/{#STEPS}`
	refs.title.Text = def.Title
	refs.hint.Text = def.Hint()
	setGoalIcon(def.Icon)
	refs.markerText.Text = def.Label
	for i, pip in refs.pips do
		pip.BackgroundColor3 = if i < s then Color3.fromRGB(120, 220, 120) elseif i == s then ORANGE else Color3.fromRGB(150, 128, 110)
	end
end

local function currentDef(): any
	if finding then
		return finding
	end
	if mode == "Journey" then
		return journeyDef()
	end
	return STEPS[step()]
end

local MODAL_IGNORE = { Downed = true, AltHeld = true, AdminPanel = true, DebugPanel = true, TutorialCard = true }
local function update()
	-- a menu / minigame owns the screen: tuck the tracker away so it never covers its buttons
	local modal = State.TabletOpen or State.Downed or State.MouseFreeExcept(MODAL_IGNORE)
	-- v159: the Ranger steps mean nothing while you're a dino: tuck it away until you turn back
	local ch = player.Character
	if ch and ch:GetAttribute("IsDino") == true then
		modal = true
	end
	local daily = player.PlayerGui:FindFirstChild("PH_DailySupply")
	if daily and daily:IsA("ScreenGui") and daily.Enabled then
		modal = true -- (the Daily Supply window doesn't take the mouse, but it is a full-screen window)
	end
	-- v138 the tucked-away Journey pill sits where the tracker would
	local pillOn = mode == "Journey" and journeyHidden and not modal and not finding
	refs.pill.Visible = pillOn
	if not trackerOn and not pillOn then
		return
	end
	tracker.Visible = trackerOn and not modal
	applyCompact()
	-- v111 phones: sit right under the compass, measured live (the old fixed guess covered the
	-- compass and the day dial on short screens)
	if touch() then
		local hud = player.PlayerGui:FindFirstChild("PH_HUD")
		local hudRoot = hud and hud:FindFirstChild("Root")
		local compass = hudRoot and hudRoot:FindFirstChild("Compass")
		-- v150: phones hide the compass, so the card sits right under the day dial
		local phase = player.PlayerGui:FindFirstChild("PH_Phase")
		local dial = phase and phase:FindFirstChild("PhaseDial")
		local above = if compass and compass:IsA("GuiObject") and compass.Visible then compass else dial
		if above and above:IsA("GuiObject") and above.AbsoluteSize.Y > 0 then
			local inset = game:GetService("GuiService"):GetGuiInset().Y
			tracker.Position = UDim2.new(0.5, 0, 0, math.floor(above.AbsolutePosition.Y + above.AbsoluteSize.Y + inset + 4))
		end
	else
		-- PC: to the right of the MAP / SKILLS / GEAR button column so it never hides the top icon
		local hud = player.PlayerGui:FindFirstChild("PH_HUD")
		local hudRoot = hud and hud:FindFirstChild("Root")
		local launch = hudRoot and hudRoot:FindFirstChild("Launch")
		local x = 18
		if launch and launch:IsA("GuiObject") and launch.Visible and hudRoot.Visible then
			x = math.floor(launch.AbsolutePosition.X + launch.AbsoluteSize.X + 14)
		end
		tracker.Position = UDim2.fromOffset(x, 70)
	end
	refs.pill.AnchorPoint = tracker.AnchorPoint
	refs.pill.Position = tracker.Position
	if modal or not trackerOn then
		edgeArrow.Visible = false
		return
	end
	local def = currentDef()
	local r = root()
	if not def or not r then
		return
	end
	if os.clock() - lastHint > 0.5 then
		lastHint = os.clock()
		render()
	end
	if finding and finding.Got and require(ReplicatedStorage.Shared.Config.Loot).NearStation(r.Position) then
		stopFinding() -- (back at the station)
		return
	end
	local target = def.Target()
	if not target then
		marker.Enabled = false
		beam.Enabled = false
		edgeArrow.Visible = false
		if finding or mode ~= "Journey" then
			refs.distance.Text = if finding then "" else "searching..."
		elseif def.Raw and def.Raw.Kind ~= "Level" then
			refs.distance.Text = "" -- (nothing to walk to: the Journey hint says what to do)
		end
		return
	end
	marker.Enabled = true
	beam.Enabled = true
	markerAnchor.CFrame = CFrame.new(target)
	-- the guide line starts at your feet
	if beamAtt0.Parent ~= r then
		beamAtt0.Parent = r
		beamAtt0.Position = Vector3.new(0, -2.5, 0)
		beam.Attachment0 = beamAtt0
	end
	local dist = (target - r.Position).Magnitude
	refs.markerDist.Text = `{math.floor(dist)} m`
	refs.distance.Text = `{math.floor(dist)} m away`
	-- marker pulses
	local pulse = 1 + math.sin(os.clock() * 5) * 0.08
	refs.markerRing.Size = UDim2.fromOffset(44 * pulse, 44 * pulse)
	-- edge arrow when the goal is off screen
	local cam = workspace.CurrentCamera
	local screen, onScreen = cam:WorldToViewportPoint(target + Vector3.new(0, 7, 0))
	local vp = cam.ViewportSize
	if onScreen and screen.X > 40 and screen.X < vp.X - 40 and screen.Y > 40 and screen.Y < vp.Y - 40 then
		edgeArrow.Visible = false
	else
		edgeArrow.Visible = true
		local rel = cam.CFrame:PointToObjectSpace(target)
		local dir = Vector2.new(rel.X, -rel.Y)
		if dir.Magnitude < 0.01 then
			dir = Vector2.new(0, 1)
		end
		if rel.Z > 0 and math.abs(dir.Y) < math.abs(dir.X) * 0.2 then
			dir = Vector2.new(dir.X, 1) -- straight behind: point down
		end
		dir = dir.Unit
		local center = vp / 2
		local p
		if touch() then
			-- v147 phones: the arrow circles the crosshair (the screen edges are full of buttons)
			local r = math.floor(math.min(vp.Y * 0.22, 110))
			p = center + dir * r
			if not edgeArrow:FindFirstChildOfClass("UIScale") then
				local s = Instance.new("UIScale")
				s.Scale = 0.7
				s.Parent = edgeArrow
			end
		else
			-- v164: a small circle round the crosshair, like on phones (at the screen edges it sat on the
			-- health panel and the quick bar; v163's big oval left it floating in the middle of the world)
			local r = math.floor(math.min(vp.Y * 0.17, 140))
			p = center + dir * r
			if not edgeArrow:FindFirstChildOfClass("UIScale") then
				local s = Instance.new("UIScale")
				s.Scale = 0.75
				s.Parent = edgeArrow
			end
		end
		edgeArrow.Position = UDim2.fromOffset(p.X, p.Y)
		refs.edgeInner.Rotation = math.deg(math.atan2(dir.Y, dir.X))
	end
end

function TutorialUI.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PH_Tutorial"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 48 -- above the tablet (47), so step messages show while it's open
	gui.Parent = player:WaitForChild("PlayerGui")
	buildTracker()
	buildWaypoint()
	buildPill(function()
		hideJourney(false)
	end)
	refs.tap.Activated:Connect(function()
		if touch() then
			expandFor(if os.clock() < expandUntil then 0 else EXPAND_SECONDS)
		end
	end)
	-- SKIP during the tutorial, HIDE on the Journey
	refs.skip.Activated:Connect(function()
		if finding then
			stopFinding()
		elseif mode == "Journey" then
			hideJourney(true)
		else
			Net.Get("Tutorial"):FireServer("Skip")
		end
	end)

	Net.Get("Tutorial").OnClientEvent:Connect(function(kind, s)
		if kind == "StepDone" and type(s) == "number" then
			local def = STEPS[s]
			sfx("Reward", 1.1)
			if s < #STEPS then
				burst("STEP COMPLETE", def and def.Title or nil)
			end
		end
	end)

	-- v138 Journey goals done: a burst (after any level-up card, one at a time)
	local burstFreeAt = 0
	local function queueBurst(fn: () -> ())
		local function go()
			local wait = burstFreeAt - os.clock()
			if wait > 0 then
				task.delay(wait, go)
				return
			end
			burstFreeAt = os.clock() + 2.4
			fn()
		end
		local ok = pcall(function()
			require(UI.LevelUI).After(go)
		end)
		if not ok then
			go()
		end
	end
	Net.Get("Journey").OnClientEvent:Connect(function(kind, c, s, reward)
		if kind == "StepDone" and type(c) == "number" and type(s) == "number" then
			local def = JourneyConfig.Step(c, s)
			local r = if type(reward) == "table" then reward else {}
			queueBurst(function()
				sfx("Reward", 1.1)
				burst("GOAL COMPLETE!", `{def and def.Title or ""}   +{r.XP or 0} XP   +{r.Credits or 0} CR`)
			end)
		elseif kind == "ChapterDone" and type(c) == "number" then
			local chapter = JourneyConfig.Chapters[c]
			local b = if type(s) == "table" then s else {}
			local last = c >= #JourneyConfig.Chapters
			queueBurst(function()
				sfx("LevelUp")
				burst(if last then "JOURNEY COMPLETE!" else "CHAPTER COMPLETE!", `{chapter and chapter.Name or ""}   +{b.Credits or 0} CREDITS`)
			end)
		end
	end)
	player:GetAttributeChangedSignal("Journey"):Connect(function()
		if step() >= DONE then
			showJourney()
		end
	end)
	for _, a in { "ExplorerLevel", "ExplorerXP", "OpenBiomes" } do
		player:GetAttributeChangedSignal(a):Connect(function()
			if mode == "Journey" and trackerOn then
				render()
			end
		end)
	end

	player:GetAttributeChangedSignal("TutorialStep"):Connect(function()
		local s = step()
		if s >= DONE then
			if trackerOn and mode == "Tutorial" then
				finished()
			elseif mode ~= "Journey" then
				showTracker(false)
				showJourney()
			end
		else
			if mode == "Journey" then
				showTracker(true) -- (the tutorial was restarted)
			end
			render()
		end
	end)

	-- after the loading screen: welcome card for new Rangers
	task.spawn(function()
		while not player:GetAttribute("PH_Loaded") do
			task.wait(0.3)
		end
		local t = 0
		while player:GetAttribute("TutorialStep") == nil and t < 20 do
			t += task.wait(0.3)
		end
		local s = step()
		if s == 1 then
			task.wait(0.6)
			welcome()
		elseif s < DONE then
			-- returning mid-tutorial: just bring the tracker back
			showTracker(true)
			render()
		else
			-- v138 tutorial done: the Journey
			task.wait(1)
			showJourney()
		end
	end)
	RunService.RenderStepped:Connect(update)
end

return TutorialUI
