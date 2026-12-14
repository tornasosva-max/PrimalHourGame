-- Intro/Moves (v144): the intro cutscene's own dinosaur choreography. Scripted, no animation
-- assets, and nothing shared with the game's dino animations (DinoClient never sees these puppets).
-- Each move writes a Puppet's pose fields for this frame from a clock t (and a per-dino seed so a
-- pack never moves in step); the director picks the move per dino per frame. Blend() mixes two
-- moves for smooth changes of behaviour.

local Moves = {}

local sin, cos, max, clamp = math.sin, math.cos, math.max, math.clamp

local FIELDS = { "Lean", "Roll", "NeckPitch", "NeckYaw", "HeadPitch", "HeadYaw", "HeadRoll", "Jaw", "TailLift", "TailSway", "ArmReach" }

local function smooth(x: number): number
	x = clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
Moves.Smooth = smooth

-- capture / restore the pose fields (for blending two moves)
function Moves.Snapshot(p: any): { [string]: number }
	local s = {}
	for _, f in FIELDS do
		s[f] = p[f]
	end
	return s
end

-- p's fields = lerp(a, current p fields, k): run move A, Snapshot, run move B, then Blend(p, a, k)
function Moves.Blend(p: any, a: { [string]: number }, k: number)
	k = clamp(k, 0, 1)
	for _, f in FIELDS do
		p[f] = a[f] + (p[f] - a[f]) * k
	end
end

-- calm standing: breathing, slow head drift, tail sway, small weight shifts
function Moves.Idle(p: any, t: number, seed: number)
	p.Gait = 0
	p.Lean = 0.04 + sin(t * 0.7 + seed) * 0.02
	p.Roll = sin(t * 0.5 + seed) * 0.03
	p.NeckPitch = 0.08 + sin(t * 0.9 + seed) * 0.05
	p.NeckYaw = sin(t * 0.43 + seed * 2) * 0.22
	p.HeadPitch = sin(t * 1.3 + seed) * 0.04
	p.HeadYaw = sin(t * 0.61 + seed) * 0.14
	p.HeadRoll = 0
	p.Jaw = 0.04 + max(0, sin(t * 0.37 + seed)) ^ 8 * 0.3 -- the odd yawn-like gape
	p.TailLift = 0.1
	p.TailSway = 1
	p.ArmReach = 0
end

-- nose to the ground, sniffing in quick bursts, sweeping side to side
function Moves.Sniff(p: any, t: number, seed: number)
	local burst = smooth((sin(t * 0.9 + seed) - 0.1) * 3)
	p.Gait = 0
	p.Lean = 0.24
	p.Roll = sin(t * 0.6 + seed) * 0.03
	p.NeckPitch = -0.58 + sin(t * 15) * 0.04 * burst
	p.HeadPitch = -0.22 + sin(t * 15 + 0.6) * 0.06 * burst
	p.NeckYaw = sin(t * 0.8 + seed) * 0.35
	p.HeadYaw = sin(t * 1.1 + seed) * 0.15
	p.HeadRoll = sin(t * 0.5) * 0.05
	p.Jaw = 0.03
	p.TailLift = 0.35
	p.TailSway = 0.8
	p.ArmReach = 0.1
end

-- head up, scanning around in steps (turn - hold - turn), with a curious tilt on each stop
function Moves.LookAround(p: any, t: number, seed: number)
	local u = (t + seed) / 1.4
	local step = math.floor(u)
	local frac = u - step
	local target = sin(step * 2.7 + seed) * 0.95
	local prev = sin((step - 1) * 2.7 + seed) * 0.95
	local k = smooth(frac / 0.22)
	local yaw = prev + (target - prev) * k
	p.Gait = 0
	p.Lean = -0.02
	p.Roll = 0
	p.NeckPitch = 0.28 + sin(step * 1.3) * 0.06
	p.NeckYaw = yaw * 0.6
	p.HeadYaw = yaw * 0.4
	p.HeadPitch = 0.04
	p.HeadRoll = sin(step * 1.9 + seed) * 0.2 * smooth((frac - 0.25) / 0.2)
	p.Jaw = 0.05
	p.TailLift = 0.2
	p.TailSway = 0.9
	p.ArmReach = 0
end

-- tearing at something on the ground: dip, grab, tug up with a head shake
function Moves.Feed(p: any, t: number, seed: number)
	local c = (t * 0.8 + seed) % 1
	local dip = smooth(c / 0.25) * (1 - smooth((c - 0.45) / 0.25))
	local tug = smooth((c - 0.3) / 0.15) * (1 - smooth((c - 0.6) / 0.2))
	p.Gait = 0
	p.Lean = 0.28 - tug * 0.1
	p.Roll = sin(t * 13) * 0.04 * tug
	p.NeckPitch = -0.35 - dip * 0.4 + tug * 0.15
	p.HeadPitch = -0.25 + tug * 0.15
	p.NeckYaw = sin(t * 0.7 + seed) * 0.15 + sin(t * 16) * 0.12 * tug
	p.HeadYaw = sin(t * 16 + 1) * 0.08 * tug
	p.HeadRoll = 0
	p.Jaw = 0.55 * dip * (1 - tug) + 0.08
	p.TailLift = 0.45
	p.TailSway = 0.6
	p.ArmReach = 0.15
end

-- something heard: head up high and still, nostrils working (tiny quick twitches)
function Moves.Alert(p: any, t: number, seed: number)
	p.Gait = 0
	p.Lean = -0.06
	p.Roll = 0
	p.NeckPitch = 0.42
	p.NeckYaw = sin(seed) * 0.2
	p.HeadPitch = 0.08 + sin(t * 22) * 0.012
	p.HeadYaw = sin(seed * 1.7) * 0.12
	p.HeadRoll = 0
	p.Jaw = 0.02
	p.TailLift = 0.3
	p.TailSway = 0.25
	p.ArmReach = 0.2
end

-- predator stance after locking on: body low, head forward and down, tail up, jaw ajar, hissing
-- (call after LookAt so the aim stays and this adds the crouch on top)
function Moves.Stalk(p: any, t: number, k: number)
	p.Lean = 0.3 * k + p.Lean * (1 - k)
	p.NeckPitch += -0.18 * k
	p.HeadPitch += 0.12 * k
	p.Jaw = 0.25 * k + 0.12 * max(0, sin(t * 2.3)) ^ 2 * k + p.Jaw * (1 - k)
	p.TailLift = 0.7 * k + p.TailLift * (1 - k)
	p.TailSway = 0.4
	p.ArmReach = 0.35 * k
end

-- a roar: rear back a touch, neck up and forward, jaw wide with a shudder (k = 0..1 strength)
function Moves.Roar(p: any, t: number, k: number)
	local shudder = sin(t * 38) * 0.04 * k
	p.Lean = p.Lean * (1 - k) - 0.08 * k
	p.NeckPitch = p.NeckPitch + (0.38 + shudder) * k
	p.HeadPitch = p.HeadPitch + (0.1 - shudder) * k
	p.Jaw = p.Jaw * (1 - k) + 1.15 * k
	p.TailLift = p.TailLift + 0.3 * k
	p.ArmReach = 0.5 * k
end

-- chewing a cable in front of it: dip and bite, tug back with a shake, let go, again.
-- Returns true on the frame the bite lands (the director throws sparks from the mouth).
function Moves.Chew(p: any, t: number, seed: number, last: number?): (boolean, number)
	local period = 1.05 + (seed % 0.3)
	local c = ((t + seed) % period) / period
	local cycle = math.floor((t + seed) / period)
	local dip = smooth(c / 0.22) -- head down to the cable
	local hold = smooth((c - 0.22) / 0.05) * (1 - smooth((c - 0.72) / 0.12))
	local tug = smooth((c - 0.3) / 0.12) * (1 - smooth((c - 0.7) / 0.15))
	local up = smooth((c - 0.8) / 0.2)
	p.Gait = 0
	-- the tug stays low: the jaws keep hold of the cable while the body pulls back and shakes
	p.Lean = 0.2 - tug * 0.12
	p.Roll = sin(t * 17 + seed) * 0.06 * tug
	p.NeckPitch = -0.35 - dip * 0.45 * (1 - up) + tug * 0.08
	p.HeadPitch = -0.3 + tug * 0.1
	p.NeckYaw = sin(t * 15 + seed) * 0.22 * tug
	p.HeadYaw = sin(t * 15 + seed + 0.8) * 0.12 * tug
	p.HeadRoll = sin(t * 9) * 0.1 * tug
	p.Jaw = 0.7 * (1 - hold) * (1 - up * 0.6) + 0.05
	p.TailLift = 0.4 + tug * 0.2
	p.TailSway = 1.3
	p.ArmReach = 0.3 + tug * 0.2
	local bit = c > 0.24 and (last == nil or last ~= cycle)
	return bit, cycle
end

-- scared (v144): cringing away from the threat, nothing like the low, head-forward, jaw-open stalk
-- or the roar: the body leans back, the head ducks with the chin tucked in (the snout points at the
-- ground, not at the threat; the eyes stay on it through the yaw LookAt left), the jaw clamped shut
-- with the teeth chattering, the head trembling, the little arms held up in front of the chest and
-- the tail clamped down. Goes on top of the pose already written; k = 0..1 strength
function Moves.Cower(p: any, t: number, k: number)
	k = clamp(k, 0, 1)
	local function to(field: string, v: number)
		p[field] = p[field] + (v - p[field]) * k
	end
	to("Lean", -0.06)
	to("Roll", sin(t * 9) * 0.05)
	to("NeckPitch", -0.12)
	to("HeadPitch", -0.42 + sin(t * 21) * 0.05)
	p.HeadYaw += sin(t * 13) * 0.12 * k
	to("HeadRoll", sin(t * 17 + 1) * 0.08)
	to("Jaw", 0.03 + 0.07 * max(0, sin(t * 40)))
	to("TailLift", -0.55)
	to("TailSway", 0.25)
	to("ArmReach", 0.4 + sin(t * 23) * 0.06)
end

-- running away scared: low and fast, head down and tucked, tail low, a scrambling roll; `look`
-- (0..1) turns the head back over the shoulder for a frightened glance
function Moves.Flee(p: any, t: number, look: number)
	p.Lean = 0.2
	p.Roll = sin(t * 9) * 0.05
	p.NeckPitch = -0.28 + sin(t * 18) * 0.03
	p.HeadPitch = 0.12
	p.NeckYaw = look * 0.45
	p.HeadYaw = look * 0.35
	p.HeadRoll = 0
	p.Jaw = 0.2
	p.TailLift = -0.45
	p.TailSway = 0.5
	p.ArmReach = -0.15
end

-- running flat out: body level, head low and forward, tail straight back
function Moves.Run(p: any, t: number)
	p.Lean = 0.12
	p.Roll = 0
	p.NeckPitch = -0.12 + sin(t * 18) * 0.03
	p.HeadPitch = 0.05
	p.NeckYaw = 0
	p.HeadYaw = 0
	p.HeadRoll = 0
	p.TailLift = 0.45
	p.TailSway = 0.3
	p.ArmReach = 0.2
end

return Moves
