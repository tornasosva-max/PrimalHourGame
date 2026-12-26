-- BossAnims (v145): every boss moves like itself. DinoClient poses all dinos the same way (gait, bite,
-- flinch, roar); for a night boss or an Apex dino it then calls BossAnims.Layer, which adds that boss's
-- own character on top of the same Motor6D Transforms:
--   * idle     - a signature loop (the Rex prowls, the Gummy King jiggles, the Wind-Up Tyrant ticks...)
--   * walk     - weight, swagger, crouch and bounce in its stride
--   * attack   - a bigger, heavier wind-up and follow-through on its bites/rams/swipes
--   * reaction - its own way of taking a hit (snarl, shrug, jelly wobble, clockwork clank, ghost flicker)
--     and a one-off thrash when it becomes ENRAGED
--   * powers   - BossPowers' announce() used to play one "rear up and roar" for every power; each power
--     now gets a pose that shows what it does: Slam, SkyCast, Breath, Charge, Guard, Spin, Summon, Roar.
-- Everything is driven by the attributes the server already sets (AbilityKind/At/Duration,
-- BossPowerName/At, BossEnraged, Health), so it stays in step with the AI and every client sees the
-- same thing. Purely visual: no positions, hitboxes or timings change.

local BossAnims = {}

export type Profile = {
	Idle: string, -- Prowl | Proud | Sway | Swagger | Hover | Bounce | Tick | Shiver | Smolder | Paw
	Hit: string, -- Snarl | Shrug | Wobble | Clank | Flicker
	Weight: number, -- heavy plod (0..1.5)
	Swagger: number, -- shoulder roll in the stride
	Crouch: number, -- stalks low
	Bounce: number, -- springy hop
	Head: number, -- head carried high (+) or low (-), radians
	TailLash: number, -- idle tail lashing
	AttackAmp: number, -- attack wind-up / follow-through multiplier (1 = like a normal dino)
}

local function P(idle, hit, weight, swagger, crouch, bounce, head, tail, attack): Profile
	return { Idle = idle, Hit = hit, Weight = weight, Swagger = swagger, Crouch = crouch, Bounce = bounce, Head = head, TailLash = tail, AttackAmp = attack }
end

-- night bosses (Boss attribute) first, then the Apex species
local PROFILES: { [string]: Profile } = {
	ThornjawRex = P("Prowl", "Snarl", 0.6, 0.5, 0.6, 0, -0.12, 0.5, 1.3),
	MossbackMatriarch = P("Sway", "Shrug", 1, 0.2, 0, 0, 0.05, 0.15, 1.1),
	CaptainSnapjaw = P("Swagger", "Snarl", 0.5, 1, 0.2, 0, 0.15, 0.4, 1.25),
	GhostsailSpino = P("Hover", "Flicker", 0.3, 0.3, 0, 0, 0.1, 0.6, 1.2),
	GummyKing = P("Bounce", "Wobble", 0.4, 0.3, 0, 1, 0.2, 0.3, 1.2),
	SirJawbreaker = P("Proud", "Clank", 0.8, 0.4, 0, 0.2, 0.25, 0.2, 1.2),
	WindupTyrant = P("Tick", "Clank", 0.7, 0.6, 0, 0, 0.05, 0.2, 1.3),
	BoingoBronto = P("Bounce", "Wobble", 0.6, 0.2, 0, 1.3, 0.1, 0.4, 1.1),
	FrostbiteMammoth = P("Shiver", "Shrug", 1.2, 0.3, 0.1, 0, -0.05, 0.1, 1.15),
	Frostwing = P("Hover", "Flicker", 0.2, 0, 0, 0, 0.1, 0.5, 1.2),
	VolcanoRex = P("Smolder", "Snarl", 1, 0.5, 0.2, 0, 0, 0.4, 1.35),
	ObsidianTrike = P("Paw", "Shrug", 1.1, 0.2, 0.3, 0, -0.15, 0.15, 1.2),
	-- v180: a survival run's
	HuskKing = P("Proud", "Snarl", 0.9, 0.7, 0.1, 0, 0.12, 0.4, 1.35),
	HuskHorn = P("Paw", "Shrug", 1, 0.3, 0.2, 0, -0.12, 0.15, 1.2),
	HuskSail = P("Prowl", "Flicker", 0.5, 0.4, 0.6, 0, -0.1, 0.7, 1.3),
	HuskTomb = P("Sway", "Clank", 1.3, 0.2, 0, 0, 0, 0.3, 1.15),
	HuskBone = P("Smolder", "Shrug", 1.2, 0.3, 0.1, 0, -0.05, 0.1, 1.15),
	HuskLord = P("Hover", "Flicker", 0.2, 0.2, 0, 0, 0.05, 0, 1.25),
	TyrannusRex = P("Proud", "Snarl", 1, 0.6, 0.1, 0, 0.05, 0.4, 1.35),
	HollowTitan = P("Sway", "Shrug", 1.4, 0.2, 0, 0, -0.1, 0.1, 1.1),
	Cinderwing = P("Hover", "Flicker", 0.2, 0, 0, 0, 0.1, 0.5, 1.2),
}
BossAnims.Profiles = PROFILES

-- which pose a power plays, from its name (first match wins, so "QUAKE ROAR" is a Slam)
local CASTS = {
	{ "Guard", { "SHELL", "FREEZE", "BONE COAT", "GRAVEYARD" } },
	{ "Summon", { "CALL", "CREW", "MARCH", "PACK", "JACK" } },
	{ "Charge", { "CHARGE", "RUSH", "ROLL", "DIVE", "STAMPEDE", "STEP", "BOUNCE" } },
	{ "Spin", { "SPIN", "WHIRLPOOL", "SCYTHE" } },
	{ "Breath", { "BREATH", "FLOOD", "TIDAL", "BLOOM", "FIRESTORM", "WHITEOUT" } },
	{ "Slam", { "STOMP", "QUAKE", "SPLITTER", "ERUPTION", "FISSURE", "TIMBER", "GEYSER", "SPIKES", "SNARE", "PRISON", "DRUMS", "HANDS", "PIT" } },
	{ "SkyCast", { "RAIN", "SHOWER", "STORM", "AVALANCHE", "BARRAGE", "BOMBS", "ROCKETS", "VOLLEY", "DROP", "METEOR", "WRATH", "FALLING", "FLYING", "CROWN" } },
	{ "Roar", { "ROAR", "HOWL" } },
}
local castCache: { [string]: string } = {}

function BossAnims.CastOf(powerName: string): string
	local c = castCache[powerName]
	if c then
		return c
	end
	local up = string.upper(powerName)
	c = "Roar"
	for _, entry in CASTS do
		for _, word in entry[2] do
			if string.find(up, word, 1, true) then
				c = entry[1]
				break
			end
		end
		if c ~= "Roar" then
			break
		end
	end
	castCache[powerName] = c
	return c
end

-- The boss profile for a dino model, or nil for a regular dino.
function BossAnims.ProfileFor(model: Model): Profile?
	local id = model:GetAttribute("Boss")
	if type(id) == "string" and PROFILES[id] then
		return PROFILES[id]
	end
	if id ~= nil or model:GetAttribute("Guardian") ~= nil then
		local species = model:GetAttribute("Species")
		return if type(species) == "string" then PROFILES[species] else nil
	end
	-- Apex dinos fight with boss powers too
	local species = model:GetAttribute("Species")
	if type(species) == "string" and PROFILES[species] then
		local ok, def = pcall(function()
			return require(game:GetService("ReplicatedStorage").Shared.Config.Dinos).List[species]
		end)
		if ok and def and def.Danger == "Apex" then
			return PROFILES[species]
		end
	end
	return nil
end

-- The power pose playing right now (announce() sets AbilityKind "Power" and BossPowerAt together),
-- or nil.
function BossAnims.CastNow(model: Model, t: number): string?
	if model:GetAttribute("AbilityKind") ~= "Power" then
		return nil
	end
	local at = model:GetAttribute("AbilityAt") or -10
	if t - at > (model:GetAttribute("AbilityDuration") or 0.9) then
		return nil
	end
	local powerAt = model:GetAttribute("BossPowerAt")
	local name = model:GetAttribute("BossPowerName")
	if type(name) ~= "string" or type(powerAt) ~= "number" or math.abs(powerAt - at) > 0.1 then
		return nil
	end
	return BossAnims.CastOf(name)
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function keys(t: number, times: { number }, values: { number }): number
	if t <= times[1] then
		return values[1]
	end
	for i = 2, #times do
		if t <= times[i] then
			local k = smooth((t - times[i - 1]) / (times[i] - times[i - 1]))
			return values[i - 1] + (values[i] - values[i - 1]) * k
		end
	end
	return values[#values]
end

local ATTACK_T = { 0, 0.16, 0.3, 0.4, 0.62 } -- same beats as DinoClient's bite

export type Ctx = {
	Dt: number,
	Clock: number,
	Size: number,
	Run: number, -- 0 idle .. 1 full run
	Swing: number, -- stride amplitude 0..1
	Phase: number, -- stride phase (radians)
	Moving: boolean,
	Flyer: boolean,
	Attacking: boolean,
	AttackSince: number,
	Cast: string?,
	CastSince: number,
	CastDur: number,
	Busy: boolean, -- stunned / asleep / staggered: no idle loop
}

-- Adds the boss's own motion on top of the pose DinoClient just set. `a` is DinoClient's Anim record.
function BossAnims.Layer(a: any, c: Ctx)
	local prof: Profile = a.Boss
	local M = a.Motors
	local function mul(name: string, cf: CFrame)
		local m = M[name]
		if m then
			m.Transform = m.Transform * cf
		end
	end
	local clock, size = c.Clock, c.Size
	local seed = a.Seed or 0

	-- weights, smoothed so states blend instead of snapping
	local idleTarget = if c.Moving or c.Attacking or c.Cast or c.Busy then 0 else 1
	a.BossIdleK = (a.BossIdleK or 0) + (idleTarget - (a.BossIdleK or 0)) * math.min(1, c.Dt * 3)
	local ik = a.BossIdleK
	local walk = c.Swing * (if c.Flyer then 0 else 1)

	local px, py, pz = 0, 0, 0 -- pelvis offset (studs)
	local pPitch, pYaw, pRoll = 0, 0, 0
	local nPitch, nYaw, nRoll = prof.Head * (1 - 0.5 * c.Run), 0, 0
	local jaw = 0
	local tailYaw, tailPitch = 0, 0
	local arms = 0
	local legPaw = 0

	-- WALK: the boss's stride ---------------------------------------------------------------------
	if walk > 0.01 then
		local s = math.sin(c.Phase)
		py += -math.abs(math.cos(c.Phase)) * size * 0.02 * prof.Weight * walk -- heavy footfalls
		pPitch += math.sin(c.Phase * 2) * 0.03 * prof.Weight * walk
		pRoll += s * 0.06 * prof.Swagger * walk
		pYaw += s * 0.04 * prof.Swagger * walk
		nYaw -= s * 0.05 * prof.Swagger * walk -- the head stays on target while the shoulders roll
		py -= size * 0.03 * prof.Crouch * walk
		pPitch -= 0.06 * prof.Crouch * walk
		py += math.abs(s) * size * 0.04 * prof.Bounce * walk
	end

	-- IDLE: a signature loop ---------------------------------------------------------------------
	if ik > 0.01 then
		local idle = prof.Idle
		if idle == "Prowl" then
			nPitch -= 0.15 * ik
			nYaw += math.sin(clock * 0.7 + seed) * 0.4 * ik
			px += math.sin(clock * 0.7 + seed) * size * 0.015 * ik
			tailYaw += math.sin(clock * 2.2 + seed) * 0.35 * ik
		elseif idle == "Proud" then
			pPitch += 0.06 * ik
			nPitch += 0.15 * ik
			nYaw += math.sin(clock * 0.4 + seed) * 0.3 * ik
			jaw += math.max(0, math.sin(clock * 0.9 + seed) - 0.85) * 2.5 * ik -- a snort now and then
		elseif idle == "Sway" then
			pRoll += math.sin(clock * 0.8 + seed) * 0.05 * ik
			nYaw += math.sin(clock * 0.8 + seed + 1) * 0.2 * ik
			py += math.sin(clock * 1.6) * size * 0.006 * ik
		elseif idle == "Swagger" then
			pRoll += math.sin(clock * 1.6 + seed) * 0.08 * ik
			nRoll -= math.sin(clock * 1.6 + seed) * 0.08 * ik
			nYaw += math.sin(clock * 0.5 + seed) * 0.35 * ik
			jaw += (0.15 + math.sin(clock * 3) * 0.05) * ik -- a toothy grin
		elseif idle == "Hover" then
			py += math.sin(clock * 1.5 + seed) * size * 0.03 * ik
			pPitch += math.sin(clock * 1.5 + seed + 0.8) * 0.04 * ik
			tailYaw += math.sin(clock * 1.8 + seed) * 0.3 * ik
		elseif idle == "Bounce" then
			py += math.abs(math.sin(clock * 3 + seed)) * size * 0.035 * ik
			pPitch += math.sin(clock * 6 + seed) * 0.03 * ik
			nRoll += math.sin(clock * 3 + seed) * 0.1 * ik
		elseif idle == "Tick" then
			-- clockwork: the head snaps from position to position, the body jitters on each tick
			local step = math.floor(clock * 2 + seed)
			nYaw += math.sin(step * 2.3) * 0.4 * ik
			nPitch += math.cos(step * 1.7) * 0.1 * ik
			local tick = 1 - smooth((clock * 2 + seed) % 1 / 0.15)
			pRoll += tick * 0.04 * ik
		elseif idle == "Shiver" then
			py += math.sin(clock * 0.9 + seed) * size * 0.01 * ik -- slow heavy breaths
			local burst = if (clock + seed) % 7 < 0.7 then 1 else 0
			pRoll += math.sin(clock * 40) * 0.03 * burst * ik
			nYaw += math.sin(clock * 34) * 0.06 * burst * ik
		elseif idle == "Smolder" then
			local breath = math.sin(clock * 1.1 + seed)
			py += breath * size * 0.012 * ik
			pPitch += breath * 0.03 * ik
			nPitch -= 0.08 * ik
			jaw += math.max(0, breath) * 0.3 * ik -- embers puff out on each breath
			nYaw += math.sin(clock * 13) * 0.02 * ik -- a low growl
		elseif idle == "Paw" then
			nPitch -= 0.2 * ik
			local scrape = if (clock + seed) % 4 < 1.2 then 1 else 0
			legPaw += math.sin(clock * 9) * 0.5 * scrape * ik
			jaw += scrape * 0.2 * ik
		end
		tailYaw += math.sin(clock * 1.3 + seed) * 0.15 * prof.TailLash * ik
	end

	-- ATTACK: heavier wind-up and follow-through -------------------------------------------------
	if c.Attacking and prof.AttackAmp > 1 then
		local extra = (prof.AttackAmp - 1) * 2
		nPitch += keys(c.AttackSince, ATTACK_T, { 0, 0.2, -0.3, -0.2, 0 }) * extra
		pz += keys(c.AttackSince, ATTACK_T, { 0, 0.05, -0.1, -0.06, 0 }) * size * extra
		pPitch += keys(c.AttackSince, ATTACK_T, { 0, 0.05, -0.08, -0.05, 0 }) * extra
		jaw += keys(c.AttackSince, ATTACK_T, { 0, 0.2, 0.15, 0, 0 }) * extra
	end

	-- REACTION: its own way of taking a hit ------------------------------------------------------
	local rk = math.clamp(1 - (clock - (a.HitAt or -10)) / 0.55, 0, 1)
	if rk > 0 then
		local side = a.HitSide or 1
		local hit = prof.Hit
		if hit == "Snarl" then
			nYaw += 0.3 * rk * side
			nPitch += 0.1 * rk
			jaw += 0.6 * rk
			pz += size * 0.02 * rk
		elseif hit == "Shrug" then
			pRoll += math.sin(clock * 16) * 0.04 * rk
			nYaw += math.sin(clock * 20) * 0.12 * rk
		elseif hit == "Wobble" then
			pRoll += math.sin(clock * 18) * 0.12 * rk
			pPitch += math.sin(clock * 15 + 1) * 0.08 * rk
			nRoll += math.sin(clock * 18 + 2) * 0.15 * rk
		elseif hit == "Clank" then
			local jolt = if rk > 0.6 then 1 else 0
			nPitch += 0.2 * jolt
			pRoll += 0.05 * jolt * side
			jaw += 0.3 * jolt
		elseif hit == "Flicker" then
			px += side * size * 0.04 * rk
			pRoll += side * 0.1 * rk
		end
	end

	-- ENRAGED: a one-off thrash when it flips into rage ------------------------------------------
	if a.Model:GetAttribute("BossEnraged") then
		if not a.EnragedAt then
			a.EnragedAt = clock
		end
		local ek = math.clamp(1 - (clock - a.EnragedAt) / 1.6, 0, 1)
		if ek > 0 then
			local e = smooth(math.min(1, (clock - a.EnragedAt) / 0.2)) * ek
			nYaw += math.sin(clock * 14) * 0.45 * e
			nPitch += 0.2 * e
			jaw = math.max(jaw, 0.9 * e)
			pRoll += math.sin(clock * 10) * 0.08 * e
			tailYaw += math.sin(clock * 12) * 0.5 * e
			arms -= 0.6 * e
		end
	end

	-- POWERS: a pose that shows what the power does ----------------------------------------------
	local cast = c.Cast
	if cast then
		local p = math.clamp(c.CastSince / math.max(c.CastDur, 0.3), 0, 1)
		local env = math.sin(p * math.pi)
		if cast == "Roar" then
			-- (DinoClient already plays the roar) - chest out, arms spread, tail up
			pPitch += 0.15 * env
			arms -= 0.8 * env
			tailPitch += 0.12 * env
		elseif cast == "Slam" then
			-- rears up, hangs, then slams down at the beat the shockwave lands
			local up = keys(p, { 0, 0.45, 0.6, 0.75, 1 }, { 0, 0.55, 0.6, -0.2, 0 })
			py += math.max(up, 0) * size * 0.18
			pPitch += up
			nPitch += -0.4 * math.max(-up, 0) * 4 + 0.3 * math.max(up, 0)
			jaw += 0.8 * env
			arms -= 1.2 * math.max(up, 0)
		elseif cast == "SkyCast" then
			-- head thrown to the sky, jaw wide, arms raised: calling the volley down
			py += size * 0.03 * env
			pPitch += 0.25 * env
			nPitch += 0.75 * env
			nYaw += math.sin(clock * 3) * 0.1 * env
			jaw += 0.9 * env
			arms -= 1.3 * env
			tailPitch += 0.15 * env
		elseif cast == "Breath" then
			-- head low and forward, sweeping the arc the breath will cover
			pPitch -= 0.08 * env
			pz -= size * 0.03 * env
			nPitch -= 0.1 * env
			nYaw += math.sin(p * math.pi * 2) * 0.5 * env
			jaw += 1 * env
		elseif cast == "Charge" then
			-- crouched, head down, pawing the ground before it goes
			py -= size * 0.07 * env
			pz += size * 0.05 * env
			pPitch -= 0.22 * env
			nPitch -= 0.45 * env
			legPaw += math.sin(clock * 14) * 0.5 * env
			jaw += 0.3 * env
		elseif cast == "Guard" then
			-- hunkers down and tucks in behind its armour
			py -= size * 0.1 * env
			nPitch -= 0.5 * env
			arms += 0.6 * env
			tailYaw += 0.3 * env
		elseif cast == "Spin" then
			-- winds its whole body round before it lets go
			pYaw += keys(p, { 0, 0.7, 1 }, { 0, -0.6, 0 })
			nYaw += keys(p, { 0, 0.7, 1 }, { 0, 0.4, 0 })
			jaw += 0.5 * env
		elseif cast == "Summon" then
			-- head tossed up and side to side, calling the pack in
			nPitch += 0.5 * env
			nYaw += math.sin(p * math.pi * 3) * 0.35 * env
			jaw += 0.8 * env
			tailYaw += math.sin(clock * 12) * 0.4 * env
		end
	end

	-- apply ----------------------------------------------------------------------------------------
	mul("Pelvis", CFrame.new(px, py, pz) * CFrame.Angles(pPitch, pYaw, pRoll))
	mul("Neck", CFrame.Angles(nPitch, nYaw, nRoll))
	if jaw > 0 then
		local m = M.Jaw
		if m then
			-- the wider of the two (DinoClient's jaw and ours), never past DinoClient's "wide open"
			local current = m.Transform:ToEulerAnglesXYZ()
			m.Transform = CFrame.Angles(math.max(current, math.rad(50) * math.min(jaw, 1)), 0, 0)
		end
	end
	if tailYaw ~= 0 or tailPitch ~= 0 then
		for i = 1, 3 do
			mul("Tail" .. i, CFrame.Angles(tailPitch * (4 - i) * 0.5, tailYaw * (0.6 + i * 0.2), 0))
		end
	end
	if arms ~= 0 then
		mul("ArmL", CFrame.Angles(arms, 0, -0.15 * math.abs(arms)))
		mul("ArmR", CFrame.Angles(arms, 0, 0.15 * math.abs(arms)))
	end
	if legPaw ~= 0 and not c.Flyer then
		mul(if M.LegFR then "LegFR" else "LegR", CFrame.Angles(legPaw, 0, 0))
	end
end

return BossAnims
