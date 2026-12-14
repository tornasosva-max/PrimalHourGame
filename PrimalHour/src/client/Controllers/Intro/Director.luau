-- Intro/Director (v144): the intro cutscene's timeline. Seven scenes on one clock (Kit.T):
--   S1 the CHRONOS lab: the scientist walks in and pulls the lever
--   S2 the machine powers up, sparks fly, the portal opens, the scientist steps through
--   S3 66 million years ago at the outpost: raptors notice, the scientist runs back into the portal
--   S4 back in the lab: silence... then a giant rex head pushes through the portal and roars; as
--      the scientist leaps away it catches them by the legs and drags them back through
--   S5 the same moment at the outpost: the rex stands at the gate with only its head and neck in
--      the portal and yanks its catch out; it shakes them, slow motion, one pistol shot on the
--      nose: the rex yelps, drops them and runs off scared
--   S6 little dinos chew the gate's cables: the portal flickers, collapses, the ring breaks
--   S7 alone at the broken gate, pull back, black, the PRIMAL HOUR title
-- About 72 seconds in all (v144 pass 3 cut the pauses: was two minutes).
-- Continuous motion is computed every frame in Update(T, dt) from the scene time; one-off beats
-- (sounds, flashes, captions) are scheduled with Kit.At. The camera picks the shot for the time.
-- Every creature move is scripted here and in Intro/Moves (no animation assets, nothing from the
-- game's dino animations). The rex keyframes were measured so its head and neck stay inside the
-- portal rings and clear of the floor; the held scientist hangs from a frame on the rex's lower jaw
-- (legs in the mouth), so the grab is one continuous motion from the lab to the outpost.

local Kit = require(script.Parent.Kit)
local Lab = require(script.Parent.Lab)
local Portal = require(script.Parent.Portal)
local Gate = require(script.Parent.Gate)
local Puppet = require(script.Parent.Puppet)
local Actor = require(script.Parent.Actor)
local Moves = require(script.Parent.Moves)

local Director = {}
Director.__index = Director

local S1, S2, S3, S4, S5, S6, S7 = 0, 9.0, 17.5, 29.6, 40.1, 48.1, 59.1
Director.LENGTH = S7 + 11.8
Director.SCENES = { S1, S2, S3, S4, S5, S6, S7 }

-- S4 plays the lab choreography measured in v144 (the rex's head clear of the ring and the dais)
-- on a tighter clock: { scene time, choreography time } keys, 1:1 after the last key. The rest
-- of the long kneel, the slow look round and the slow emergence are what got cut.
local S4_CLOCK = { { 0, 0 }, { 1.5, 1.5 }, { 2.6, 4.8 }, { 3.3, 5.6 }, { 4.5, 8.2 }, { 6.1, 10.25 }, { 7.3, 11.75 }, { 7.9, 12.6 }, { 8.4, 13.2 } }
local function s4Clock(r: number): number
	for i = 2, #S4_CLOCK do
		local a, b = S4_CLOCK[i - 1], S4_CLOCK[i]
		if r <= b[1] then
			return a[2] + (r - a[1]) * (b[2] - a[2]) / (b[1] - a[1])
		end
	end
	local last = S4_CLOCK[#S4_CLOCK]
	return last[2] + (r - last[1])
end

local O = Lab.ORIGIN
local function L(x: number, y: number, z: number): Vector3
	return O * Vector3.new(x, y, z)
end
local RC = Gate.RC
local V = Vector3.new
local PLANE_LAB = { L(0, 0, 18), V(0, 0, 1) }
local PLANE_OUT = { V(0, 0, RC.Z), V(0, 0, 1) }
local FINAL_SPOT = V(2, 23, 914.5)

-- the grab: the scientist's hips sit just in front of the rex's lower jaw, legs along it
local REX_SIZE = 16
local HOLD_JAW = 0.32 -- jaw opening while holding the legs
local HOLD_UP = 0.55 -- legs' centre line above the lower jaw's top
local HOLD_IN = -1.1 -- hips this far in front of the lower jaw's tip
local FLIP = CFrame.Angles(0, 0, math.pi) -- caught from behind: face down

-- rex poses (L lean, N/NY neck, H/HY/HR head, J jaw). Lab ones are in lab space: At = skull
-- centre, Tip = lower jaw tip. Measured clear of the ring tube and the dais.
local LAB = {
	E0 = { N = 0.05, J = 0.12, At = V(0, 11, 23.5) },
	E1 = { N = 0.05, J = 0.14, At = V(0, 11.2, 12.5) },
	ROAR = { N = 0.35, H = 0.15, J = 1.15, At = V(0, 13.4, 12.8) },
	LOOKL = { N = 0.02, NY = 0.26, H = -0.12, HY = 0.22, J = 0.1, At = V(-2.6, 10.8, 11.6) },
	LOOKR = { N = 0.02, NY = -0.26, H = -0.12, HY = -0.22, J = 0.1, At = V(2.6, 10.8, 11.6) },
	LOCK = { N = -0.18, H = -0.24, J = 0.12, At = V(0, 10.6, 11.8) },
	ANTIC = { N = 0.15, H = 0.35, J = 1.0, At = V(0, 13.2, 14.2) },
	CATCH = { L = 0.5, N = 0.05, H = 0.9, J = 1.0, Tip = V(0, 3.8, 1.0) },
	CLOSE = { L = 0.5, N = 0.1, H = 0.35, J = HOLD_JAW, Tip = V(0, 3.8, 1.0) },
	TUG = { L = 0.35, N = 0.05, H = 0.35, J = HOLD_JAW, Tip = V(0, 5.5, 3.5) },
	PULL = { L = 0, N = 0.05, H = 0.08, J = HOLD_JAW },
}
local LAB_PULL = { V(0, 5.5, 3.5), V(0, 8, 9), V(0, 9.5, 16), V(0, 9.8, 22), V(0, 10, 34) }

-- at the gate (S5): the rex stands on the plaza facing +Z (the gate). REACH = its head and neck in
-- the portal as the lab pull left them (the lean is solved so the feet stay on the ground), LIFT =
-- the catch held up by the legs, FLINCH = the shot on the nose (head thrown back, jaw wide open).
-- The head turns to the -X side (its right, the side every S5 lens is on), so the catch hangs
-- toward the lenses and the rex later turns tail away from the scientist, not across them
local GATE = {
	REACH = { L = 0.3, N = 0.05, H = 0.38, J = HOLD_JAW },
	UP = { L = 0.05, N = 0.08, H = 0.22, J = HOLD_JAW },
	LIFT = { L = 0.12, N = 0.0, H = 0.32, NY = -0.38, J = HOLD_JAW },
	FLINCH = { L = -0.16, N = 0.62, H = 0.42, NY = -0.1, J = 1.15 },
}
local GATE_ROOT = V(0, 0, 909) -- where the rex stands while it holds the catch up (v144: 3.2 back)
-- the lab pull's last frame, as seen from the outpost side: where the lower jaw's tip is when S5 starts
-- (lab point (x, y, z) <-> outpost (-x, y + 28.8, 960 - z): the lab portal at z 18 is the gate at 942)
local REACH_TIP = V(0, 37.1, 949.6)
Director.POSES = { LAB = LAB, GATE = GATE, HOLD = { HOLD_JAW, HOLD_UP, HOLD_IN } }

local range, smooth = Kit.Range, Kit.Smooth
local function ease(t: number, t0: number, t1: number): number
	return smooth(range(t, t0, t1))
end

local function lerp(a: number, b: number, k: number): number
	return a + (b - a) * k
end

local function labGround(x: number, z: number): number
	local lp = O:PointToObjectSpace(V(x, O.Y, z))
	return O.Y + Lab.GroundY(nil :: any, lp.X, lp.Z)
end

local function outGround(x: number, z: number): number
	return Kit.GroundAt(x, z, 23, 60)
end

local function flatYaw(dir: Vector3): number
	return Kit.YawToward(Vector3.zero, dir)
end

-- Catmull-Rom through the points, k = 0..1 over the whole path
local function spline(pts: { Vector3 }, k: number): Vector3
	local n = #pts
	local f = math.clamp(k, 0, 1) * (n - 1)
	local i = math.min(math.floor(f) + 1, n - 1)
	local u = f - (i - 1)
	local p0, p1, p2, p3 = pts[math.max(i - 1, 1)], pts[i], pts[i + 1], pts[math.min(i + 2, n)]
	local u2, u3 = u * u, u * u * u
	return 0.5 * ((2 * p1) + (p2 - p0) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u2 + (3 * p1 - p0 - 3 * p2 + p3) * u3)
end

-- puppet pose tables
local FIELDS = { L = "Lean", N = "NeckPitch", NY = "NeckYaw", H = "HeadPitch", HY = "HeadYaw", HR = "HeadRoll", J = "Jaw" }

local function setPose(p: any, t: { [string]: any })
	for key, field in FIELDS do
		p[field] = t[key] or 0
	end
end

local function mix(a: { [string]: any }, b: { [string]: any }, k: number): { [string]: any }
	local out = {}
	for key in FIELDS do
		out[key] = lerp(a[key] or 0, b[key] or 0, k)
	end
	return out
end

local function readPose(p: any): { [string]: any }
	local out = {}
	for key, field in FIELDS do
		out[key] = p[field]
	end
	return out
end

export type Director = typeof(setmetatable({} :: { [string]: any }, Director))

function Director.new(ctx: { [string]: any }): Director
	local self = setmetatable({}, Director) :: any
	self.Ctx = ctx
	self.Overlay = ctx.Overlay
	local folder = ctx.Folder
	self.Folder = folder

	self.Lab = Lab.new(folder)
	self.LabPortal = Portal.new(CFrame.lookAt(L(0, 10.6, 18), L(0, 10.6, 17)), Lab.RING_RADIUS, folder)
	self.Gate = Gate.new(folder)
	self.GatePortal = Portal.new(CFrame.lookAt(RC, RC - V(0, 0, 1)), Gate.PORTAL_RADIUS, folder)

	self.Actor = Actor.new(ctx.Player, folder)
	self.Rex = Puppet.new("TyrannusRex", REX_SIZE, folder)
	self.Raptors = {}
	for i = 1, 3 do
		local p = Puppet.new("Velociraptor", 4.5, folder)
		if p then
			p.Seed = i * 1.7
			table.insert(self.Raptors, p)
		end
	end
	self.Compies = {}
	for i = 1, 3 do
		local p = Puppet.new("Compsognathus", 1.5, folder)
		if p then
			p.Seed = i * 2.3
			table.insert(self.Compies, p)
		end
	end

	self.aYaw = 0
	self.aY = nil
	self.Shots = {}
	self.Loops = {}
	self.Hold = nil
	self:_paths()
	self:_beats()
	self:_shots()
	return self
end

-- Paths ------------------------------------------------------------------------------------------------

function Director._paths(self: Director)
	-- S1: in through the door, then (a cut skips the middle of the room) on to the lever
	self.WalkIn = Kit.Path({ L(-18, 0, -40), L(-18, 0, -31), L(-11, 0, -18) }, 7.5, S1 + 2.0)
	self.WalkOn = Kit.Path({ L(-4, 0, -11), L(3, 0, -4), L(8.5, 0, 0.4), L(8.5, 0, 2) }, 7.5, S1 + 4.3)
	self.ToPortal = Kit.Path({ L(8.5, 0, 2), L(3, 0, 6), L(0.5, 0, 11), L(0, 0, 21.5) }, 6, S2 + 4.6)
	self.Explore = Kit.Path({ V(0, 0, 935.5), V(-1.5, 0, 926), V(-4.5, 0, 917), V(-8, 0, 910.5) }, 6.8, S3 + 2.0)
	-- the run starts where the scared back-off step ends
	self.Flee = Kit.Path({ V(-6.5, 0, 910.5), V(-3, 0, 921), V(0, 0, 931.5), V(0, 0, 935.5) }, 17, S3 + 9.4)
	self.Retreat = Kit.Path({ V(0.2, 0, 934.4), V(0.8, 0, 925), V(2, 0, 914.5) }, 3.6, S7 + 0.8)
end

-- Sound + one-off beats ---------------------------------------------------------------------------------

function Director._beats(self: Director)
	local ov = self.Overlay
	local lab = self.Lab
	local At = Kit.At
	local function play(t: number, name: string, opts: { [string]: any }?)
		At(t, function()
			Kit.Play(name, opts)
		end)
	end
	local function loop(t: number, key: string, name: string, opts: { [string]: any }?)
		At(t, function()
			local o = opts or {}
			o.Loop = true
			self.Loops[key] = Kit.Play(name, o)
		end)
	end
	local function stop(t: number, key: string, fade: number?)
		At(t, function()
			Kit.Stop(self.Loops[key], fade or 0.6)
			self.Loops[key] = nil
		end)
	end
	local function feet(a: any): Vector3
		return a.CF.Position - V(0, a.HipOffset, 0)
	end

	-- S1: the lab (CHRONOS and the machine in the first shot, the scientist in by 3 s)
	At(S1, function()
		ov:Fade(0, 0.8)
	end)
	loop(S1, "LabHum", "LabHum", { FadeIn = 1 })
	loop(S1, "LabMusic", "LabMusic", { FadeIn = 1.2 })
	At(S1 + 0.2, function()
		ov:Caption("CHRONOS RESEARCH FACILITY", "PRESENT DAY  ·  TIME LAB 07", 0.6)
	end)
	play(S1 + 1.9, "Door")
	-- (the caption has faded by now: both sit bottom left)
	At(S1 + 3.5, function()
		local name = string.upper(self.Ctx.Player.DisplayName)
		ov:NameCard("DR. " .. name, "CHRONOS  ·  TEMPORAL RESEARCH", 1.8)
	end)
	play(S1 + 7.95, "Lever")
	At(S1 + 8.0, function()
		Kit.Shake(0.25)
		lab:SetScreens({ "CHARGING", "ONLINE", "66,000,000 BC" }, Color3.fromRGB(255, 160, 60))
	end)
	play(S1 + 8.1, "PowerUp")
	stop(S1 + 8.3, "LabMusic", 2)

	-- S2: power-up and portal
	for i, t in { 0.2, 0.5, 0.8, 1.1 } do
		play(S2 + t, "CoilZap", { Pitch = 0.85 + i * 0.1, Vol = 0.8 })
	end
	play(S2 + 0.3, "Charge")
	At(S2 + 2.0, function()
		Kit.Play("Zap1")
		Kit.Rumble = 0.08
	end)
	At(S2 + 2.35, function()
		Kit.Play("Zap2", { Vol = 1 })
		Kit.Burst("Sparks", L(11, 2.5, 6), 40)
		Kit.Burst("Flash", L(11, 2.5, 6), 1)
		Kit.Shake(0.7)
	end)
	play(S2 + 2.8, "Zap1", { Pitch = 1.2 })
	play(S2 + 3.2, "Zap2", { Pitch = 0.9 })
	At(S2 + 3.5, function()
		Kit.Play("Warp", { Vol = 1 })
		Kit.Play("Rush", { Vol = 0.8 })
	end)
	At(S2 + 3.6, function()
		Kit.Play("Boom", { Vol = 0.5 })
		ov:Flash(0.5, 0.7)
		Kit.Shake(1.1)
		Kit.Rumble = 0.05
		lab:SetScreens({ "STABLE", "MAX", "66,000,000 BC" }, Color3.fromRGB(110, 230, 255))
	end)
	loop(S2 + 3.7, "PortalHum", "PortalHum", { FadeIn = 1.2 })
	play(S2 + 7.5, "Rush", { Vol = 0.8 })
	At(S2 + 7.85, function()
		Kit.Play("WarpOut", { Vol = 1 })
		ov:SetWhite(1, 0.15)
	end)
	stop(S2 + 8.35, "LabHum", 0.1)
	stop(S2 + 8.35, "PortalHum", 0.1)

	-- S3: 66 million years ago
	At(S3, function()
		Kit.Rumble = 0
		ov:SetWhite(0, 1.1)
		Kit.ClearGround()
	end)
	loop(S3, "Jungle", "Jungle", { FadeIn = 1.2 })
	loop(S3, "GateHum", "PortalHum", { Vol = 0.55, FadeIn = 0.5 })
	At(S3 + 0.9, function()
		Kit.Play("Thud")
		Kit.Shake(0.55)
		Kit.Burst("Dust", feet(self.Actor), 6)
	end)
	-- a quiet, curious bed while they look round: the notice cuts it dead
	loop(S3 + 1.2, "Wonder", "LabMusic", { Vol = 0.8, FadeIn = 1.5 })
	At(S3 + 1.5, function()
		ov:Caption("CRETACEOUS OUTPOST", "66,000,000 YEARS AGO", 1.0)
	end)
	play(S3 + 6.4, "Raptor1", { Vol = 0.55 }) -- the leader lifts its head: something is there
	-- THE NOTICE: the leader's head snaps round onto the scientist with a shriek, a stinger, the
	-- music turns to danger in the same instant and the scientist gasps
	At(S3 + 7.3, function()
		Kit.Stop(self.Loops.Wonder, 0.08)
		self.Loops.Wonder = nil
		Kit.Play("Raptor2", { Vol = 1.2, Pitch = 1.05 })
		Kit.Play("AnnihilationHit", { Vol = 0.75 })
		Kit.Shake(0.45)
		self.Loops.Danger = Kit.Play("DangerMusic", { Loop = true })
	end)
	play(S3 + 7.4, "Gasp", { Vol = 1, MaxSeconds = 0.9 })
	play(S3 + 7.45, "Whoosh", { Vol = 0.55, Pitch = 1.3 })
	play(S3 + 7.55, "Raptor1", { Pitch = 1.2, Vol = 0.9 })
	play(S3 + 7.65, "Heartbeat", { Vol = 1, Pitch = 1.1 })
	play(S3 + 7.75, "Raptor3", { Pitch = 1.15, Vol = 0.8 })
	At(S3 + 8.35, function()
		Kit.Play("Raptor3", { Vol = 1.15 })
		Kit.Shake(0.35)
	end)
	play(S3 + 9.25, "Whoosh", { Vol = 0.6 })
	play(S3 + 9.6, "Raptor1", { Pitch = 1.15, Vol = 1 })
	play(S3 + 10.3, "Raptor2", { Pitch = 1.1, Vol = 0.9 })
	play(S3 + 10.75, "Rush", { Vol = 0.8 })
	At(S3 + 11.65, function()
		Kit.Play("Warp", { Vol = 1 })
		ov:SetWhite(1, 0.12)
	end)
	stop(S3 + 12.0, "Jungle", 0.1)
	stop(S3 + 12.0, "GateHum", 0.1)
	stop(S3 + 12.0, "Danger", 0.2)

	-- S4: back in the lab... and the head
	At(S4, function()
		ov:SetWhite(0, 0.9)
		Kit.Play("Thud", { Vol = 0.8 })
		lab:SetScreens({ "UNSTABLE", "OVERLOAD", "66,000,000 BC" }, Color3.fromRGB(255, 90, 70))
	end)
	loop(S4, "LabHum", "LabHum", { Vol = 0.8 })
	loop(S4, "PortalHum", "PortalHum", { Vol = 0.9 })
	At(S4 + 0.9, function()
		Kit.Play("Thud")
		Kit.Shake(0.5)
		Kit.Burst("Dust", feet(self.Actor), 5)
	end)
	-- (S4 times below are scene times; the choreography clock behind them is s4Clock)
	play(S4 + 2.78, "Heartbeat", { Vol = 1 })
	At(S4 + 3.39, function()
		Kit.Play("Rumble", { Vol = 0.9 })
		Kit.Rumble = 0.12
	end)
	play(S4 + 3.67, "Presence", { Vol = 0.9 })
	At(S4 + 3.76, function()
		lab:SetScreens({ "BREACH", "!!!", "SOMETHING IS COMING" }, Color3.fromRGB(255, 60, 50))
	end)
	At(S4 + 4.5, function()
		Kit.Play("Boom", { Vol = 0.8 })
		Kit.Play("AnnihilationHit", { Vol = 0.7 })
		ov:Flash(0.3, 0.4)
		Kit.Shake(1.2)
		Kit.Rumble = 0.16
		Kit.Burst("BlueSparks", L(0, 10.4, 17.6), 30)
	end)
	play(S4 + 4.7, "Zap2", { Vol = 0.7 })
	play(S4 + 5.2, "Zap1", { Vol = 0.6, Pitch = 0.9 })
	play(S4 + 5.67, "Zap2", { Vol = 0.6, Pitch = 1.1 })
	At(S4 + 6.22, function()
		Kit.Play("Roar", { Vol = 1.25, Start = 0 })
		ov:Flash(0.2, 0.3)
		Kit.Shake(1.8)
		Kit.Rumble = 0.2
		Kit.Burst("Debris", L(0, 2, 15), 16)
		Kit.Burst("BlueSparks", L(-6, 14, 17.6), 20)
		Kit.Burst("BlueSparks", L(6, 7, 17.6), 20)
	end)
	play(S4 + 7.41, "Presence", { Vol = 0.8, Pitch = 1.15 })
	play(S4 + 7.98, "Heartbeat", { Vol = 1, Pitch = 1.2 })
	play(S4 + 8.36, "Whoosh", { Vol = 0.9 })
	At(S4 + 8.7, function()
		Kit.Play("Bite", { Vol = 1.1 })
		Kit.Shake(0.8)
	end)
	play(S4 + 9.7, "Whoosh", { Vol = 0.8, Pitch = 0.8 })
	play(S4 + 9.85, "Roar", { Pitch = 0.85, Vol = 0.75 })
	At(S4 + 10.3, function()
		Kit.Play("Rush", { Vol = 0.8 })
		Kit.Burst("BlueSparks", L(0, 9, 17.6), 24)
	end)

	-- S5: the same instant at the outpost (a hard cut on the pull, masked by a portal flash): the
	-- rex stands at the gate with its head and neck in the portal and yanks its catch out
	At(S5, function()
		ov:Flash(0.55, 0.3, Color3.fromRGB(200, 240, 255))
		Kit.Rumble = 0
		Kit.Stop(self.Loops.LabHum, 0.1)
		Kit.Stop(self.Loops.PortalHum, 0.1)
		self.Loops.LabHum, self.Loops.PortalHum = nil, nil
		Kit.ClearGround()
		if self.Lab then
			self.Lab:Destroy()
			self.Lab = nil
		end
		self.LabPortal:Destroy()
		Kit.Play("Warp", { Vol = 0.7, Pitch = 1.1 })
		Kit.Shake(0.7)
		Kit.Burst("BlueSparks", V(0, 36.5, 941.6), 30)
	end)
	loop(S5, "Jungle", "Jungle", { FadeIn = 0.6 })
	loop(S5, "GateHum", "PortalHum", { Vol = 0.55 })
	loop(S5 + 0.05, "Chase", "ChaseMusic", { FadeIn = 0.3 })
	At(S5 + 0.3, function()
		Kit.Play("Roar", { Pitch = 0.9, Vol = 0.8, MaxSeconds = 1.6 }) -- a growl through a full mouth
		Kit.Burst("BlueSparks", V(0, 35, 941.6), 24)
	end)
	-- two heavy steps back with the catch
	for _, t in { 0.55, 1.05 } do
		At(S5 + t, function()
			Kit.Play("BigStep", { Vol = 1 })
			Kit.Shake(0.6)
			if self.Rex then
				Kit.Burst("Dust", self.Rex.CF.Position - V(0, self.Rex.Hip, 0), 8)
			end
		end)
	end
	play(S5 + 1.3, "Presence", { Vol = 0.8 })
	play(S5 + 1.45, "Whoosh", { Vol = 0.6 })
	play(S5 + 1.75, "Whoosh", { Vol = 0.6, Pitch = 1.1 })
	play(S5 + 2.05, "Whoosh", { Vol = 0.7 })
	At(S5 + 2.8, function()
		Kit.Speed = 0.35
		Kit.Play("TimeStop", { Vol = 0.9 })
		Kit.Play("Heartbeat", { Vol = 1, Pitch = 0.8 })
		if Kit.MusicGroup then
			game:GetService("TweenService"):Create(Kit.MusicGroup, TweenInfo.new(0.4), { Volume = 0.2 }):Play()
		end
	end)
	-- THE SHOT: muzzle flash, tracer and the hit on the nose on the same frame as the bang
	At(S5 + 3.7, function()
		Kit.Speed = 1
		Kit.Play("Pistol", { Vol = 1.3 })
		Kit.Shake(0.7)
		ov:Flash(0.16, 0.18)
		local muzzle = self.Actor:MuzzlePos()
		-- (on the nose's front face, toward the gun: a point inside the skull would hide the hit)
		local snout = if self.Rex then self.Rex:Snout(1.03) else nil
		if muzzle then
			Kit.Burst("Muzzle", muzzle, 2)
			Kit.Burst("Sparks", muzzle, 8)
			if snout then
				Kit.Tracer(muzzle, snout)
			end
		end
		if snout then
			Kit.Burst("Hit", snout, 1)
			Kit.Burst("Puff", snout, 8)
			Kit.Burst("Sparks", snout, 16)
		end
		if Kit.MusicGroup then
			game:GetService("TweenService"):Create(Kit.MusicGroup, TweenInfo.new(0.5), { Volume = 1 }):Play()
		end
	end)
	-- the startled yelp (a big dino squealing, not roaring) the moment it is hit
	At(S5 + 3.72, function()
		Kit.Play("Roar", { Pitch = 1.65, Vol = 1.1, MaxSeconds = 0.8 })
		Kit.Play("Raptor3", { Pitch = 0.8, Vol = 0.9, MaxSeconds = 0.7 })
	end)
	At(S5 + 4.2, function()
		Kit.Play("Thud", { Vol = 0.9 })
		Kit.Burst("Dust", feet(self.Actor), 5)
	end)
	for _, t in { 4.15, 4.55 } do
		At(S5 + t, function()
			Kit.Play("BigStep", { Vol = 0.75, Pitch = 1.1 })
			if self.Rex then
				Kit.Burst("Dust", self.Rex.CF.Position - V(0, self.Rex.Hip, 0), 5)
			end
		end)
	end
	-- whimpers as it backs off and runs
	play(S5 + 4.4, "Raptor2", { Pitch = 0.62, Vol = 0.75, MaxSeconds = 0.9 })
	play(S5 + 5.75, "Roar", { Pitch = 1.5, Vol = 0.45, MaxSeconds = 0.7 })
	for i, t in { 5.5, 5.95, 6.4, 6.85 } do
		play(S5 + t, "BigStep", { Vol = 0.8 - i * 0.15 })
	end
	stop(S5 + 6.6, "Chase", 1.6)

	-- S6: the malfunction
	At(S6, function()
		if self.Rex then
			self.Rex:Destroy()
			self.Rex = nil
		end
		for _, p in self.Raptors do
			p:Destroy()
		end
		table.clear(self.Raptors)
		self.Actor:Draw(false)
		self.Actor:IK("Right", nil, 0)
		self.Actor:IK("Left", nil, 0)
	end)
	play(S6 + 0.15, "Compy1", { Vol = 0.7 })
	play(S6 + 1.8, "ElecDown", { Vol = 0.9 })
	play(S6 + 2.3, "Zap2", { Vol = 0.6 })
	play(S6 + 2.9, "Zap1", { Vol = 0.6 })
	play(S6 + 3.95, "Compy2", { Vol = 0.9 })
	play(S6 + 4.9, "Compy1", { Pitch = 1.3, Vol = 0.7 })
	play(S6 + 5.2, "GenDown", { Vol = 1 })
	play(S6 + 5.5, "PowerDown", { Vol = 0.9 })
	At(S6 + 6.8, function()
		Kit.Play("WarpOut", { Vol = 0.8, Pitch = 0.8 })
		task.spawn(function()
			self.GatePortal:Collapse(0.4)
		end)
	end)
	At(S6 + 7.2, function()
		Kit.Play("Boom", { Vol = 0.7 })
		ov:Flash(0.45, 0.6)
		Kit.Shake(0.9)
		Kit.Stop(self.Loops.GateHum, 0.3)
		self.Loops.GateHum = nil
	end)
	play(S6 + 7.7, "Creak", { Vol = 1.1 })
	At(S6 + 8.7, function()
		Kit.Play("MetalHit", { Vol = 1.1 })
		Kit.Play("Thud", { Vol = 0.9 })
		Kit.Shake(0.95)
		for _, p in self.Gate.Pieces do
			Kit.Burst("Dust", p.Final.Position, 5)
			Kit.Burst("Debris", p.Final.Position + V(0, 1, 0), 6)
		end
	end)
	At(S6 + 8.8, function()
		self.Gate:SetSparks(true)
		self.Gate.CoreGlow = 1
		Kit.Play("Zap1", { Vol = 0.5 })
	end)
	loop(S6 + 9.0, "Sinister", "SinisterMusic", { FadeIn = 2 })
	At(S6 + 9.6, function()
		ov:Caption("TIME GATE OFFLINE", "NO WAY HOME.", 1.8)
	end)

	-- S7: alone, then the title
	At(S7, function()
		for _, p in self.Compies do
			p:Destroy()
		end
		table.clear(self.Compies)
	end)
	At(S7 + 4.2, function()
		ov:Fade(1, 1.2)
		Kit.StopAll(1.6)
		table.clear(self.Loops)
	end)
	At(S7 + 5.4, function()
		task.spawn(function()
			self:_title()
		end)
	end)
end

function Director._title(self: Director)
	local TitleCard = self.Ctx.TitleCard
	if not TitleCard then
		return
	end
	local ov = self.Overlay
	local ok, card = pcall(function()
		return TitleCard.new(ov.TitleHolder, { ZIndex = 31 })
	end)
	if not ok or not card then
		return
	end
	self.Card = card
	local function fit()
		local cam = workspace.CurrentCamera
		local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
		pcall(function()
			card:SetScale(math.min(vp.X / 1150, vp.Y / 560))
		end)
	end
	fit()
	pcall(function()
		card:PlayIntro({
			ClockFirst = true,
			Cue = function(name: string)
				if name == "Clock" then
					Kit.Play("Tick", { Vol = 0.8, MaxSeconds = 1.9 })
				elseif name == "Boom" then
					Kit.Play("TrailerHit", { Vol = 1 })
					Kit.Play("Boom", { Vol = 0.45 })
				elseif name == "Slash" then
					Kit.Play("Whoosh", { Vol = 0.7, Pitch = 1.5 })
					Kit.Play("MetalHit", { Vol = 0.3, Pitch = 1.7 })
				elseif name == "Sub" then
					Kit.Play("MayhemHit", { Vol = 0.55 })
				end
			end,
		})
	end)
	task.wait(1.4)
	pcall(function()
		card:FadeOut(0.8)
	end)
end

-- Camera shots -----------------------------------------------------------------------------------------

function Director._shots(self: Director)
	local shots = self.Shots
	-- dolly from p0->p1 while looking l0->l1 (look can be a function for tracking shots)
	local function shot(t0: number, t1: number, p0: Vector3, p1: Vector3, l0: any, l1: any, fov0: number, fov1: number?, smoothLook: number?)
		table.insert(shots, {
			T0 = t0,
			T1 = t1,
			Smooth = smoothLook,
			Fn = function(T: number)
				local k = ease(T, t0, t1)
				local pos = p0:Lerp(p1, k)
				local look = if type(l0) == "function" then l0(T) else (l0 :: Vector3):Lerp(l1, k)
				return pos, look, fov0 + ((fov1 or fov0) - fov0) * k
			end,
		})
	end
	local a = self.Actor
	local function actorHead(): Vector3
		return if a then a:Head() else L(0, 5, 0)
	end
	local function actorBody(): Vector3
		return a.CF.Position
	end
	local function knob(): Vector3
		return if self.Lab then self.Lab:KnobPosition() else L(7, 4.4, 4)
	end
	local function rexHead(): Vector3
		local rex = self.Rex
		return if rex then rex:Snout(0.2) else V(0, 40, 920)
	end
	local lead = self.Raptors[1]
	local function leadHead(): Vector3
		return if lead then lead:Snout(0.1) else V(-30, 28, 918)
	end
	-- between the heads of the two compies on the left cable (while they are still around)
	local function compyPair(): Vector3
		local sum, n = Vector3.zero, 0
		for i = 1, 2 do
			local p = self.Compies[i]
			if p and p.Visible ~= false and not p._gone then
				sum += p:Snout(0.5)
				n += 1
			end
		end
		return if n > 0 then sum / n else V(-12.8, 26.9, 941.7)
	end

	-- S1: CHRONOS and its time machine first, then straight to the scientist
	shot(S1, S1 + 1.8, L(27, 23, -27), L(23.5, 20, -24.2), L(-3, 8, 16), L(-1.8, 7.4, 14.8), 62)
	shot(S1 + 1.8, S1 + 4.3, L(-7.5, 5.4, -23), L(-4.8, 5.6, -19.8), function(T)
		local door = L(-18, 5, -33)
		return door:Lerp(actorHead(), ease(T, S1 + 2.7, S1 + 3.7))
	end, nil, 50, 52, 5)
	-- the scientist walks away from us toward the machine
	shot(S1 + 4.3, S1 + 6.2, L(4.5, 3.6, -21), L(5, 4, -18), L(0, 8, 18), L(1.6, 7.2, 14.6), 56, 54)
	-- one slow push-in from the front, just right of the lever: the scientist walks up to it, grabs
	-- it and slams it down, the face in the middle, the red knob beside it, the door behind (the
	-- old left lens showed the back of the head, and its cut to a profile for the pull was one too many)
	shot(S1 + 6.2, S2, L(9.9, 5.5, 10.4), L(9.5, 5.25, 8.6), function()
		return actorHead():Lerp(knob(), 0.15)
	end, nil, 48, 44, 6)
	-- S2
	shot(S2, S2 + 2.0, L(-22, 6, -8), L(-18.5, 7.8, -11.5), L(0, 9, 18), L(1.4, 9, 16.6), 60, 58)
	shot(S2 + 2.0, S2 + 3.6, L(13.8, 3.6, -5.2), L(13.1, 3.8, -4.5), L(5, 6.5, 10), L(4.3, 6.9, 10.7), 55, 53)
	shot(S2 + 3.6, S2 + 5.6, L(10.8, 3.4, -7.2), L(9.8, 3.8, -5.7), L(1, 9, 18), L(1, 9.5, 18), 58, 56)
	shot(S2 + 5.6, S2 + 7.0, L(4.5, 3, -4.5), L(3.2, 3.3, 0.4), L(0, 8, 18), L(0, 8, 18), 58, 56)
	shot(S2 + 7.0, S3, L(1.9, 5, 6.2), L(1, 4.8, 11.2), L(0, 6, 20), L(0, 6.5, 20), 52, 48)
	-- S3: thrown out of the gate, the outpost, the raptors
	shot(S3, S3 + 2.0, V(4.5, 27.5, 924), V(4.2, 27.8, 925.2), V(0, 31, 940), V(0.3, 29.5, 938.2), 55, 53)
	shot(S3 + 2.0, S3 + 5.6, V(-2.5, 27.5, 931), V(-21, 44, 945), function(T)
		return actorHead():Lerp(V(-14, 25, 909), ease(T, S3 + 2.2, S3 + 5.3))
	end, nil, 60, 66, 4)
	-- the pack feeding in the foreground, the scientist small and unaware beyond them; the leader
	-- lifts its head, then it snaps round onto the scientist and the lens punches in on it
	table.insert(shots, {
		T0 = S3 + 5.6,
		T1 = S3 + 7.5,
		Smooth = 6,
		Fn = function(T: number)
			local punch = ease(T, S3 + 7.3, S3 + 7.46)
			local pos = V(-47, 29, 922):Lerp(V(-46.4, 28.9, 921.6), ease(T, S3 + 5.6, S3 + 7.3))
			local look = V(-14, 26.5, 911):Lerp(leadHead(), 0.55 * punch)
			return pos, look, 50 - 14 * punch
		end,
	})
	-- the reaction, from the pack's side at eye level: they have whipped round to face the pack (and
	-- the lens), flinching back
	shot(S3 + 7.5, S3 + 8.3, V(-15.2, 27.9, 912.6), V(-14.5, 27.85, 912.3), function()
		return actorHead()
	end, nil, 48, 43, 7)
	-- the leader roars: a medium shot from the scientist's side of the line, at eye level
	shot(S3 + 8.3, S3 + 9.3, V(-16.6, 28.5, 910.0), V(-16.9, 28.6, 910.4), function()
		return leadHead():Lerp(V(-30, 27.5, 914), 0.25)
	end, nil, 46, 43, 5)
	-- the run for the portal, from beside the path (clear of the ring), raptors behind
	-- (wide enough of the run line that the raptor on their heels shows beside them, not behind)
	shot(S3 + 9.3, S3 + 10.95, V(9.6, 27.8, 925), V(8.9, 28, 926.7), function()
		return actorHead()
	end, nil, 60, 58, 5)
	-- the dive, from high on the right behind them (the pack's run line passes well below and left of
	-- the lens: the old low lens on the left had the raptors running straight under it)
	shot(S3 + 10.95, S4, V(6.5, 37, 922), V(6, 37.5, 923.5), V(-0.5, 33, 940), V(0, 34, 941), 58, 56)
	-- S4: thrown back into the lab (scene times: the choreography runs on s4Clock)
	shot(S4, S4 + 2.0, L(-3.2, 3.4, -9.5), L(-2.8, 3.5, -8.6), L(0, 5, 12), L(0.4, 3.0, 4.5), 56, 54)
	-- kneeling, out of breath, the portal still open behind
	shot(S4 + 2.0, S4 + 3.39, L(3.4, 3.1, -3.6), L(3.1, 3.15, -3.1), function()
		return actorHead():Lerp(L(0, 8, 18), 0.3)
	end, nil, 50, 48, 4)
	-- from the portal side: their back, then they turn to face the rumbling portal (and us)
	shot(S4 + 3.39, S4 + 4.5, L(2.7, 4.6, 10.9), L(2.55, 4.55, 10.4), function()
		return actorHead()
	end, nil, 46, 42, 6)
	-- the head pushes through the portal
	shot(S4 + 4.5, S4 + 6.22, L(-12.5, 5.2, -3.5), L(-11.2, 5.6, -2.2), L(0, 8.5, 11), L(0, 9, 10), 58, 54)
	-- low behind the scientist: the roar
	shot(S4 + 6.22, S4 + 7.41, L(3.6, 1.9, -4.6), L(3.5, 2.0, -4.2), function()
		return rexHead()
	end, nil, 62, 60, 5)
	-- two shot: the sniff, the head finds them
	shot(S4 + 7.41, S4 + 8.32, L(-12.6, 4.3, -2.2), L(-12.2, 4.3, -1.8), function()
		return actorHead():Lerp(rexHead(), 0.4) - V(0, 0.8, 0)
	end, nil, 56, 55, 5)
	-- side on: the leap, the lunge, the catch
	shot(S4 + 8.32, S4 + 9.6, L(-16, 5.2, 1.2), L(-15.4, 5.4, 1.8), L(0, 5, 3), L(0, 5.5, 4), 56, 58)
	-- from the door: the tug, and the yank back toward the portal (cut mid-pull)
	shot(S4 + 9.6, S5, L(-3.5, 4.2, -11.5), L(-3.1, 4.5, -10.7), L(0, 5.5, 8), L(0, 7.6, 12.5), 54, 52)
	-- S5: the same instant at the outpost: side on to the rex at the gate, its neck into the
	-- portal, yanking its head and its catch out (the lens far out to the left, clear of the ring,
	-- the pylons and the lamps, so the portal never sits between it and the action)
	shot(S5, S5 + 1.35, V(-31, 31, 921), V(-30, 31.6, 919.5), V(0, 37, 934), V(-1, 38.5, 928), 58, 60)
	-- from the gate side, level with its catch: the scientist dangling, shaken like a toy
	shot(S5 + 1.35, S5 + 2.8, V(-14, 33.5, 933), V(-14.6, 34.5, 932.2), function()
		return actorBody():Lerp(rexHead(), 0.4)
	end, nil, 54, 50, 4)
	-- slow motion, side on to the snout and the scientist (on the rex's right, square to its turned
	-- jaw, a fixed direction so the breathing head never swings the lens): they twist round, sit up,
	-- draw, aim at the nose and fire. The lens holds for the bang (both hands on the gun, the flash,
	-- the tracer, the hit on the nose), then pulls back and up fast so the head thrown back stays in
	-- frame while the scientist drops out of the bottom of it
	local fired: Vector3? = nil
	local SIDE = V(-0.93, 0.05, -0.36).Unit
	table.insert(shots, {
		T0 = S5 + 2.8,
		T1 = S5 + 4.05,
		Smooth = 6,
		Fn = function(T: number)
			local rex = self.Rex
			local head = actorHead()
			local snout = if rex then rex:Snout(1.0) else head + V(0, 4, 0)
			local k = ease(T, S5 + 2.8, S5 + 3.7)
			local back = ease(T, S5 + 3.71, S5 + 3.9)
			local focus
			if T < S5 + 3.7 or not fired then
				focus = head:Lerp(snout, 0.5)
				fired = if T < S5 + 3.7 then focus else fired
			else
				focus = (fired :: Vector3):Lerp(rexHead(), 0.45 * back)
			end
			return focus + SIDE * (15 - 2 * k + 7 * back) + V(0, 0.8 + 2 * back, 0), focus, 44 - 4 * k + 16 * back
		end,
	})
	-- low beside the gate, in front of the left pylon (clear of the ring), over the scientist on the
	-- ground: they get up with the gun on the rex as it cowers back, turns tail and runs off
	-- (wide at first: the cringing rex is still close and tall, its head must stay in the frame)
	shot(S5 + 4.05, S5 + 6.3, V(-14.5, 29.5, 937.5), V(-14.8, 29.7, 937.9), function()
		return actorBody():Lerp(rexHead(), 0.35)
	end, nil, 74, 64, 3)
	-- low in front of the gate: up on their feet, pistol still on the rex as it goes, backing home
	shot(S5 + 6.3, S6, V(-7, 28, 922), V(-7.4, 28.2, 921), function()
		return actorHead()
	end, nil, 52, 50, 4)
	-- S6
	-- close and low across the cable: two little dinos gnawing it, sparks at their teeth
	shot(S6, S6 + 1.8, V(-10.1, 27.15, 935.1), V(-10.4, 27.08, 935.4), V(-12.5, 26.35, 941.4), V(-12.6, 26.35, 941.5), 40, 38.5)
	shot(S6 + 1.8, S6 + 3.6, V(7.5, 27.8, 921.5), V(7, 27.95, 922.2), V(0, 35, 942), V(0, 35.5, 942), 52, 50)
	-- back to the compies: they stop chewing and look up at the scientist (just right of the
	-- lens), then bolt off behind the gate; the look follows the pair, and the lens stays left of
	-- the ring's foot so the run away stays in the clear
	shot(S6 + 3.6, S6 + 5.6, V(-9.6, 27.8, 936.6), V(-9.9, 27.9, 937), function()
		return compyPair()
	end, nil, 42, 46, 5)
	shot(S6 + 5.6, S6 + 7.8, V(2.6, 29.4, 921.5), V(2.2, 29.7, 920), V(0, 36, 942), V(0, 36, 942), 56, 58)
	shot(S6 + 7.8, S6 + 9.5, V(-16, 33, 916), V(-15.2, 33.4, 915.2), V(3.5, 36, 940), V(4.7, 33.6, 938.4), 58, 56)
	-- side on: down on the knees, facing the dead gate (frame right), the fallen power cell lying
	-- behind them; a slow pull back
	shot(S6 + 9.5, S7, V(-8.6, 28.3, 933.6), V(-9.1, 28.45, 933.35), V(0.6, 28, 935.6), V(0.6, 28.1, 935.6), 50, 48)
	-- S7
	shot(S7, S7 + 5.4, V(3.5, 29, 926), V(-4.5, 44, 884), V(1, 29.5, 932), V(1, 30.7, 930.4), 52, 62)
	shot(S7 + 5.4, Director.LENGTH + 5, V(-4.5, 44, 884), V(-4.5, 44, 884), V(1, 30.7, 930.4), V(1, 30.7, 930.4), 62, 62)
	table.sort(shots, function(x, y)
		return x.T0 < y.T0
	end)
end

function Director.Camera(self: Director, T: number, dt: number): (CFrame, number)
	local shots = self.Shots
	local current = shots[1]
	for _, s in shots do
		if T >= s.T0 then
			current = s
		else
			break
		end
	end
	local pos, look, fov = current.Fn(T)
	if current ~= self._shot then
		self._shot = current
		self._look = look
	elseif current.Smooth then
		self._look = self._look:Lerp(look, math.min(1, dt * current.Smooth))
	else
		self._look = look
	end
	return CFrame.lookAt(pos, self._look), fov
end

-- Per-frame helpers --------------------------------------------------------------------------------------

function Director._follow(self: Director, path: Kit.Path, T: number, dt: number, mode: string, ground: (number, number) -> number): boolean
	local a = self.Actor
	local pos, dir, done = Kit.PathAt(path, T)
	local gy = ground(pos.X, pos.Z)
	self.aY = if self.aY then self.aY + (gy - self.aY) * math.min(1, dt * 10) else gy
	self.aYaw = Kit.LerpAngle(self.aYaw, flatYaw(dir), math.min(1, dt * 8))
	a.CF = a:Stand(V(pos.X, self.aY, pos.Z), self.aYaw)
	a.Move = if done then "Idle" else mode
	a.MoveSpeed = path.Speed
	return done
end

function Director._hold(self: Director, ground: Vector3, yaw: number?, dt: number, rate: number?, lift: number?)
	local a = self.Actor
	if yaw then
		self.aYaw = Kit.LerpAngle(self.aYaw, yaw, math.min(1, dt * (rate or 6)))
	end
	self.aY = ground.Y
	a.CF = a:Stand(ground, self.aYaw, lift)
	a.Move = "Idle"
end

-- stand exactly at a spot / yaw (scripted turns)
function Director._place(self: Director, ground: Vector3, yaw: number, lift: number?, move: string?)
	local a = self.Actor
	self.aYaw = yaw
	self.aY = ground.Y
	a.CF = a:Stand(ground, yaw, lift)
	a.Move = move or "Idle"
end

-- ground under the gate's ring (cast from below the ring, so it never lands on top of it)
local function lowGround(x: number, z: number): number
	return Kit.GroundAt(x, z, 23, 30)
end

-- move a dino toward a point at `speed`, turning as it goes; returns the distance left
local function chase(p: any, target: Vector3, speed: number, dt: number, stopAt: number?, ground: ((number, number) -> number)?): number
	local pos = p.CF.Position
	local flat = V(target.X - pos.X, 0, target.Z - pos.Z)
	local dist = flat.Magnitude
	p.Yaw = p.Yaw or 0
	if dist > 0.2 then
		p.Yaw = Kit.LerpAngle(p.Yaw, flatYaw(flat), math.min(1, dt * 5))
	end
	local go = math.min(dist - (stopAt or 0), speed * dt)
	local new = pos
	if go > 0 then
		new = pos + V(-math.sin(p.Yaw), 0, -math.cos(p.Yaw)) * go
	end
	p.CF = p:Stand(V(new.X, (ground or outGround)(new.X, new.Z), new.Z), p.Yaw)
	p.Gait = if go > 0.001 then math.clamp(speed / (p.Hip * 3), 0.6, 1.3) else 0
	return dist
end

local function place(p: any, x: number, z: number, yaw: number)
	p.Yaw = yaw
	p.CF = p:Stand(V(x, outGround(x, z), z), yaw)
end

local function stepPuppet(p: any, dt: number)
	if p.Visible or p._wasVisible then
		p:Step(dt)
	end
	p._wasVisible = p.Visible
end

-- where the scientist's hips sit when held by the legs (pivot for Actor:Seat). `roll` (radians about
-- the legs, pi = face down) overrides faceDown for a twist; `inOffset` replaces HOLD_IN (more negative
-- = held further out, by the feet)
local function holdPivot(rex: any, faceDown: boolean, roll: number?, inOffset: number?): CFrame
	local base = rex:JawFrame(0, HOLD_UP, inOffset or HOLD_IN)
	if roll then
		return base * CFrame.Angles(0, 0, roll)
	end
	return if faceDown then base * FLIP else base
end

-- the hold pivot the rex WILL have in a pose (worked out without disturbing this frame)
local function dryPivot(rex: any, pose: { [string]: any }, cf: CFrame?, tipAt: Vector3?, skullAt: Vector3?): CFrame
	local saved = readPose(rex)
	local savedCF, savedTip, savedSkull = rex.CF, rex.TipAt, rex.SkullAt
	local savedBreath = rex.Breath
	setPose(rex, pose)
	if cf then
		rex.CF = cf
	end
	rex.TipAt, rex.SkullAt = tipAt, skullAt
	rex.Breath = 0
	rex:Step(0)
	local pivot = holdPivot(rex, true)
	setPose(rex, saved)
	rex.CF, rex.TipAt, rex.SkullAt, rex.Breath = savedCF, savedTip, savedSkull, savedBreath
	rex:Step(0)
	return pivot
end

-- hip flex for a held / leaping body, limited so the reaching hands stay above the ground
local function safeSit(a: any, pivot: CFrame, want: number, floorY: number): number
	local reach = 5.6
	local hips = pivot.Position
	local sit = want
	for _ = 1, 30 do
		local s = math.rad(sit)
		local axis = -pivot.ZVector * math.cos(s) + pivot.YVector * math.sin(s)
		if hips.Y + axis.Y * reach >= floorY + 0.35 or sit <= -20 then
			break
		end
		sit -= 3
	end
	local _ = a
	return sit
end

function Director.Update(self: Director, T: number, dt: number)
	local a = self.Actor
	self.Overlay:SetDark(0)
	self.Hold = nil
	local scene = 1
	for i, s in Director.SCENES do
		if T >= s then
			scene = i
		end
	end
	if scene ~= self._scene then
		self._scene = scene
		a:ClearPoses(6)
	end
	local fns = { self._s1, self._s2, self._s3, self._s4, self._s5, self._s6, self._s7 }
	local r = T - Director.SCENES[scene]
	if scene == 4 then
		r = s4Clock(r)
	end
	fns[scene](self, r, dt)
	-- dinos first, so a held scientist uses this frame's jaw
	if self.Rex then
		stepPuppet(self.Rex, dt)
	end
	for _, list in { self.Raptors, self.Compies } do
		for _, p in list do
			stepPuppet(p, dt)
		end
	end
	local hold = self.Hold
	if hold and self.Rex then
		local pivot = holdPivot(self.Rex, hold.FaceDown, hold.Roll, hold.In)
		if hold.From and hold.Blend < 1 then
			pivot = hold.From:Lerp(pivot, hold.Blend)
		end
		local sit = if hold.Floor then safeSit(a, pivot, hold.Sit, hold.Floor) else hold.Sit
		a:Seat(pivot, sit)
	end
	a:Step(dt)
	if self.Lab then
		self.Lab:Step(dt)
	end
	if self.LabPortal and self.LabPortal.Folder.Parent then
		self.LabPortal:Step(dt)
	end
	self.GatePortal:Step(dt)
	self.Gate:Step(dt)
end

-- S1: walk in, pull the lever -----------------------------------------------------------------------------

function Director._s1(self: Director, r: number, dt: number)
	local a, lab = self.Actor, self.Lab
	a.Visible = true
	a.Clip = nil
	a.Steps = true
	lab.Door = ease(r, 1.9, 2.8) * (1 - ease(r, 5.0, 5.8))
	lab.Lever = Lab.LEVER_UP
	if r < 2.0 then
		self.aYaw = math.pi
		self:_hold(L(-18, 0, -40), math.pi, dt)
	elseif r < 4.3 then
		-- through the door (the cut at 4.3 skips the middle of the room)
		self:_follow(self.WalkIn, S1 + r, dt, "Walk", labGround)
	elseif r < 6.8 then
		self:_follow(self.WalkOn, S1 + r, dt, "Walk", labGround)
		a:Pose("Look", if r > 4.6 and r < 6 then 0.4 else 0, 2)
	else
		self:_hold(L(8.5, 0, 2), math.pi, dt, 8)
	end
	-- straight to the lever, a breath, pull it down
	if r >= 6.75 then
		local pull = Kit.In(range(r, 7.55, 7.95))
		local angle = Lab.LEVER_UP + (Lab.LEVER_DOWN - Lab.LEVER_UP) * pull
		lab.Lever = angle
		a:IK("Right", lab:KnobPosition(angle), ease(r, 6.75, 7.25))
		a:Pose("Pull", if r > 7.45 then 1 else 0, 6)
		a:Pose("Look", 0, 3)
	end
end

-- S2: power up, portal, step through -----------------------------------------------------------------------

function Director._s2(self: Director, r: number, dt: number)
	local a, lab, portal = self.Actor, self.Lab, self.LabPortal
	local ov = self.Overlay
	a.Steps = true
	lab.Lever = Lab.LEVER_DOWN
	lab.Door = 0
	lab.PylonBands = (if r >= 0.2 then 1 else 0) + (if r >= 0.5 then 1 else 0) + (if r >= 0.8 then 1 else 0) + (if r >= 1.1 then 1 else 0)
	local coils = 0
	for _, t in { 0.5, 0.75, 1.0, 1.25, 1.5, 1.75 } do
		if r >= t then
			coils += 1
		end
	end
	lab.RingCoils = coils
	lab.Power = math.clamp(r / 2.0, 0, 1) * 0.7 + (if r > 3.6 then 0.3 else 0)
	-- sparks + flicker while it strains
	if r > 2.0 and r < 3.6 then
		lab.LightFlicker = 0.55
		lab.Arcs = 0.75
		ov:SetDark(if math.random() < 0.25 then 0.18 + math.random() * 0.25 else 0)
		self._sparkClock = (self._sparkClock or 0) - dt
		if self._sparkClock <= 0 then
			self._sparkClock = 0.18 + math.random() * 0.2
			local parts = lab.RingCoilParts
			local pick = parts[math.random(1, #parts)]
			if pick then
				Kit.Burst("BlueSparks", pick.Position + V(0, 0, -1.8), 12)
			end
			if math.random() < 0.5 then
				local band = lab.BandParts[math.random(1, 2)][math.random(1, 4)]
				if band then
					Kit.Burst("Sparks", band.Position, 10)
				end
			end
		end
	else
		lab.LightFlicker = 0
		lab.Arcs = if r > 3.6 and r < 4.4 then 0.3 else 0
	end
	lab.LightsDim = if r > 3.6 then 0.7 else 0
	-- portal opens with a little overshoot
	if r >= 3.6 then
		local k = range(r, 3.6, 5.6)
		local open = Kit.Out(k) * (1 + math.sin(k * math.pi) * 0.08)
		portal:SetOpen(open)
		portal.Spin = 1 + (1 - k) * 2.5
		portal.Flicker = if r < 4.1 then 0.3 else 0.04
	else
		portal:SetOpen(0)
	end
	-- the scientist: braces in the sparks, turns to the open portal and walks straight in
	if r < 4.6 then
		a:IK("Right", lab:KnobPosition(Lab.LEVER_DOWN), 1 - ease(r, 0, 0.4))
		a:Pose("Pull", 0, 3)
		a:Pose("Look", if r > 0.4 and r < 2.0 then 0.35 else 0, 2)
		a:Pose("Shield", if r > 2.35 and r < 3.4 then 1 else 0, 8)
		a:Pose("Brace", if r > 2.35 and r < 3.4 then 1 else 0, 8)
		local yaw = if r > 3.7 then flatYaw(L(0, 0, 18) - L(8.5, 0, 2)) else math.pi
		self:_hold(L(8.5, 0, 2), yaw, dt, 4)
	else
		self:_follow(self.ToPortal, S2 + r, dt, "Walk", labGround)
		a:Pose("Shield", 0, 8)
		a:Pose("Brace", 0, 8)
		a:Pose("Reach", if r > 6.0 and r < 7.9 then 1 else 0, 3)
	end
	a.Clip = PLANE_LAB
end

-- S3: the outpost, 66 million years ago --------------------------------------------------------------------

function Director._s3(self: Director, r: number, dt: number)
	local a, portal = self.Actor, self.GatePortal
	portal:SetOpen(1)
	portal.Spin = 1
	portal.Flicker = 0.05
	a.Clip = PLANE_OUT
	a:IK("Right", nil, 0)
	-- thrown out of the portal
	if r < 0.9 then
		local k = r / 0.9
		local p0 = V(0, 32.5, 944)
		local p1 = V(0, 25.4 + a.HipOffset, 935.5)
		local pos = p0:Lerp(p1, k) + V(0, math.sin(k * math.pi) * 1.6, 0)
		a.CF = CFrame.new(pos) * CFrame.Angles(-k * 0.6, 0, 0)
		a.Move = "Fall"
		a:Pose("Fall", 1, 20)
		self.aYaw = 0
		self.aY = 25.4
	elseif r < 2.0 then
		local g = V(0, outGround(0, 935.5), 935.5)
		local lift = -1.1 * ease(r, 0.9, 1.25) * (1 - ease(r, 1.55, 1.95))
		self:_hold(g, 0, dt, 6, lift)
		a:Pose("Fall", 0, 12)
		a:Pose("Stumble", if r < 1.3 then 1 else 0, 10)
		a:Pose("Kneel", if r > 1.15 and r < 1.6 then 1 else 0, 6)
		a:Pose("Look", if r > 1.5 then 0.8 else 0, 2)
	elseif r < 9.25 then
		local done = self:_follow(self.Explore, S3 + r, dt, "Walk", outGround)
		a:Pose("Look", if r < 7.2 then 0.6 else 0, 3)
		if done then
			-- the pack spots them: they whip round to face it, flinch back a step, frozen with
			-- fright through the roar, a second step back
			local face = flatYaw(V(-31, 0, 913) - V(-8, 0, 910.5))
			local yaw = if r > 7.33 then face else self.aYaw
			local back = ease(r, 7.38, 7.75) * 1.0 + ease(r, 8.55, 9.05) * 0.5
			local pos = V(-8 + back, outGround(-8 + back, 910.5), 910.5)
			self:_hold(pos, yaw, dt, 15)
			if (r > 7.38 and r < 7.75) or (r > 8.55 and r < 9.05) then
				a.Move = "Walk"
			end
			a:Pose("Recoil", if r > 7.33 and r < 8.15 then 1 else 0, 16)
			a:Pose("Fright", if r > 7.9 then 1 else 0, 6)
			a:Pose("Shield", if r > 8.35 and r < 9.1 then 0.8 else 0, 9)
		end
	else
		-- a snap turn for the portal, the run, the dive
		if r < 9.4 then
			local pos = V(-6.5, outGround(-6.5, 910.5), 910.5)
			self:_hold(pos, flatYaw(V(-3, 0, 921) - V(-6.5, 0, 910.5)), dt, 18)
			a:Pose("Recoil", 0, 10)
			a:Pose("Shield", 0, 10)
			a:Pose("Fright", 0, 6)
		elseif r < 10.95 then
			self:_follow(self.Flee, S3 + r, dt, "Run", outGround)
			a:Pose("Fright", 0, 6)
			a:Pose("Recoil", 0, 6)
		else
			local k = range(r, 10.95, 11.7)
			local p0 = V(0, 25.4 + a.HipOffset, 935.5)
			local p1 = V(0, 33, 944.5)
			local pos = p0:Lerp(p1, k) + V(0, math.sin(k * math.pi) * 2.5, 0)
			a.CF = CFrame.new(pos) * CFrame.fromEulerAnglesYXZ(-k * 1.2, math.pi, 0)
			a.Move = "Fall"
			a:Pose("Dive", 1, 14)
		end
	end
	-- raptors: feeding / sniffing / looking around, the leader lifts its head, then the whole pack
	-- snaps onto the scientist in quick succession (no curious pause: a lock-on), crouches and
	-- creeps closer hissing, the leader roars, they charge
	local spots = { { -30, 918, 0.4 }, { -34, 905, -1.9 }, { -39, 913, 2.6 } }
	local calm = { Moves.Feed, Moves.Sniff, Moves.LookAround }
	for i, p in self.Raptors do
		p.Visible = true
		p.Clip = PLANE_OUT
		p.HeadRoll = 0
		local spot = spots[i]
		local seed = p.Seed or i
		if p.Yaw == nil or r < 0.05 then
			place(p, spot[1], spot[2], spot[3])
		end
		local notice = 7.3 + (i - 1) * 0.15
		if r < 9.3 then
			calm[i](p, r, seed)
			if i == 1 and r > 6.4 then
				-- the leader hears something first: head up, still
				local base = Moves.Snapshot(p)
				Moves.Alert(p, r, seed)
				Moves.Blend(p, base, ease(r, 6.4, 6.75))
			end
			if r >= notice then
				-- freeze, and the head snaps round onto the scientist with a shriek
				local base = Moves.Snapshot(p)
				Moves.Alert(p, r, seed)
				Moves.Blend(p, base, ease(r, notice, notice + 0.06))
				p:LookAt(a:Head(), ease(r, notice, notice + 0.16))
				p.Jaw = 0.75 * ease(r, notice, notice + 0.06) * (1 - ease(r, notice + 0.3, notice + 0.5))
				if r > notice + 0.35 then
					-- crouch, turn to face the scientist and creep closer, hissing
					local k = ease(r, notice + 0.35, notice + 0.75)
					Moves.Stalk(p, r + seed, k)
					local from = V(spot[1], 0, spot[2])
					local dir = (V(-8, 0, 910.5) - from).Unit
					local pos = from + dir * 2.4 * ease(r, notice + 0.45, notice + 2.0)
					p.Yaw = Kit.LerpAngle(spot[3], flatYaw(dir), ease(r, notice + 0.35, notice + 0.8))
					p.CF = p:Stand(V(pos.X, outGround(pos.X, pos.Z), pos.Z), p.Yaw)
					p.Gait = if r < notice + 2.0 then 0.5 else 0
				end
				if i == 1 and r > 8.3 and r < 9.2 then
					Moves.Roar(p, r, ease(r, 8.3, 8.45) * (1 - ease(r, 8.95, 9.2)))
				end
			end
		elseif r < 11.3 or i ~= 1 then
			Moves.Run(p, r)
			p:LookAt(a:Head(), 1)
			chase(p, a.CF.Position, 19 - i, dt, 3)
			p.Jaw = 0.5 + 0.4 * math.abs(math.sin(r * 7 + i))
		else
			-- the leader leaps at the portal after the scientist
			local k = range(r, 11.3, 11.8)
			p.Lean = -0.2
			p.LegTuck = k
			local from = p._leapFrom or p.CF.Position
			p._leapFrom = from
			local to = V(0, 36, 943)
			local pos = from:Lerp(to, k) + V(0, math.sin(k * math.pi) * 3, 0)
			p.CF = CFrame.new(pos) * CFrame.fromEulerAnglesYXZ(0, flatYaw(to - from), 0)
			p.Jaw = 1
			p.Gait = 0
		end
	end
end

-- S4: back in the lab, the head ------------------------------------------------------------------------------

function Director._rexLab(self: Director, r: number)
	local rex = self.Rex
	local a = self.Actor
	rex.Visible = r >= 8.15 and r < 16.45
	rex.Clip = PLANE_LAB
	rex.Gait, rex.Roll, rex.ArmReach, rex.LegTuck, rex.TailLift = 0, 0, 0, 0, 0
	rex.TailSway = 0.4
	rex.Breath = if r > 13.2 then 0 else 1
	rex.SkullAt, rex.TipAt = nil, nil
	local function at(pose: { [string]: any }, pos: Vector3?)
		setPose(rex, pose)
		local p = pos or pose.At
		rex.SkullAt = O * p
	end
	if r < 8.2 then
		at(LAB.E0, V(0, 11, 40))
	elseif r < 10.25 then
		-- the snout breaks the surface with a jolt, then pushes slowly through, sniffing
		local jolt = Kit.Out(range(r, 8.2, 8.36))
		local push = ease(r, 8.4, 10.2)
		local z = 23.5 - 1.6 * jolt - (21.9 - 12.5) * push
		local strain = math.exp(-math.max(r - 8.3, 0) * 1.2)
		local pose = mix(LAB.E0, LAB.E1, push)
		pose.NY = math.sin(r * 47) * 0.05 * strain
		pose.H = (pose.H or 0) + math.sin(r * 9) * 0.03 + math.sin(r * 23) * 0.015
		pose.J = 0.12 + 0.1 * math.max(0, math.sin(r * 5.3)) ^ 3
		at(pose, V(0, lerp(11, 11.2, push), z))
	elseif r < 11.75 then
		-- ROAR: rears up, jaw wide, shuddering
		local k = ease(r, 10.3, 10.55) * (1 - ease(r, 11.35, 11.75))
		local pose = mix(LAB.E1, LAB.ROAR, k)
		pose.N += math.sin(r * 38) * 0.035 * k
		pose.H -= math.sin(r * 38) * 0.03 * k
		at(pose, LAB.E1.At:Lerp(LAB.ROAR.At, k))
	elseif r < 12.6 then
		-- sniffs, looks left, right, then finds the scientist
		local kL = ease(r, 11.7, 11.95) * (1 - ease(r, 12.0, 12.2))
		local kR = ease(r, 12.0, 12.2) * (1 - ease(r, 12.3, 12.5))
		local pose = mix(LAB.E1, LAB.LOOKL, kL)
		local pos = LAB.E1.At:Lerp(LAB.LOOKL.At, kL)
		if kR > 0 then
			pose = mix(pose, LAB.LOOKR, kR)
			pos = pos:Lerp(LAB.LOOKR.At, kR)
		end
		local kLock = ease(r, 12.3, 12.55)
		if kLock > 0 then
			pose = mix(pose, LAB.LOCK, kLock)
			pos = pos:Lerp(LAB.LOCK.At, kLock)
		end
		pose.H += math.sin(r * 16) * 0.03 -- sniffing
		at(pose, pos)
		if kLock > 0 then
			rex:LookAt(a:Head(), kLock * 0.9)
			rex.Jaw = LAB.LOCK.J
		end
	elseif r < 13.25 then
		-- anticipation: the head draws back and up, the mouth opens wide
		local k = ease(r, 12.6, 13.15)
		local pose = mix(LAB.LOCK, LAB.ANTIC, k)
		pose.J = lerp(LAB.LOCK.J, LAB.ANTIC.J, ease(r, 12.75, 13.2))
		at(pose, LAB.LOCK.At:Lerp(LAB.ANTIC.At, k))
		self._lungeFrom = nil
	elseif r < 13.5 then
		-- the lunge: led by the lower jaw, straight under the leaping legs
		if not self._lungeFrom then
			self._lungeFrom = O:PointToObjectSpace(rex:JawFrame(0, 0.05, 0).Position)
		end
		local k = Kit.Out(range(r, 13.25, 13.5))
		setPose(rex, mix(LAB.ANTIC, LAB.CATCH, k))
		rex.TipAt = O * self._lungeFrom:Lerp(LAB.CATCH.Tip, k)
	elseif r < 13.75 then
		-- the jaws close on the legs
		local k = ease(r, 13.5, 13.72)
		setPose(rex, mix(LAB.CATCH, LAB.CLOSE, k))
		rex.TipAt = O * LAB.CATCH.Tip
	elseif r < 14.6 then
		-- a tug back and a shake
		local k = ease(r, 13.75, 14.5)
		local pose = mix(LAB.CLOSE, LAB.TUG, k)
		local shake = math.sin(r * 15) * 0.1 * (1 - range(r, 13.9, 14.6))
		pose.NY = shake
		pose.HR = -shake * 0.6
		setPose(rex, pose)
		rex.TipAt = O * LAB.CLOSE.Tip:Lerp(LAB.TUG.Tip, k)
	else
		-- the yank back toward the portal: S4 cuts away mid-pull (choreography clock 15.3, the jaw's
		-- tip at lab (0, 8.4, 10.3)) and S5 picks up that same instant from the outpost side
		local k = range(r, 14.6, 15.3)
		setPose(rex, mix(LAB.TUG, LAB.PULL, ease(r, 14.6, 15.3)))
		rex.TipAt = O * spline(LAB_PULL, 0.3 * k * k)
	end
end

function Director._s4(self: Director, r: number, dt: number)
	local a, lab, portal, rex = self.Actor, self.Lab, self.LabPortal, self.Rex
	local ov = self.Overlay
	for _, p in self.Raptors do
		p.Visible = false
	end
	portal:SetOpen(1)
	portal.Spin = 1
	portal.Flicker = if r > 8.2 and r < 10.5 then 0.6 elseif r > 14.6 then 0.45 elseif r > 5.6 then 0.25 else 0.08
	lab.Lever = Lab.LEVER_DOWN
	lab.RingCoils, lab.PylonBands, lab.Power = 6, 4, 1
	lab.LightsDim = 0.5
	lab.LightFlicker = if r > 8.2 and r < 11.6 then 0.9 elseif r > 5.6 then 0.3 else 0.05
	lab.Arcs = if r > 8.2 and r < 10.4 then 0.8 else 0
	if r > 8.2 and r < 11.6 then
		ov:SetDark(if math.random() < 0.3 then 0.2 + math.random() * 0.3 else 0)
		Kit.Rumble = 0.18 * (1 - range(r, 8.2, 11.6)) + 0.05
	elseif r > 5.6 and r < 8.2 then
		Kit.Rumble = 0.06 + range(r, 5.6, 8.2) * 0.1
	end
	-- the rex
	if rex then
		self:_rexLab(r)
		-- sparks where the head and neck push through the portal surface
		if r > 8.3 and r < 10.6 then
			self._sparkClock = (self._sparkClock or 0) - dt
			if self._sparkClock <= 0 then
				self._sparkClock = 0.1 + math.random() * 0.08
				local ang = math.random() * math.pi * 2
				local rad = 3 + math.random() * 1.6
				Kit.Burst("BlueSparks", L(math.cos(ang) * rad, 10.4 + math.sin(ang) * rad * 0.9, 17.7), 8)
			end
		end
	end
	if not self._catchLab and rex then
		self._catchLab = dryPivot(rex, LAB.CATCH, nil, O * LAB.CATCH.Tip, nil)
	end
	-- the scientist
	a.Clip = PLANE_LAB
	a.Visible = true
	a.Steps = r > 4.8 and r < 13.2
	a.Kick = 1
	a.HeldArms = 0
	local spot = L(0.5, 0, 4.0)
	local function ground(x: number, z: number): Vector3
		return V(x, labGround(x, z), z)
	end
	if r < 0.95 then
		-- thrown out of the portal, tumbling
		local k = r / 0.95
		local p0 = L(0, 5.6, 19.5)
		local land = L(0.4, a.HipOffset - 0.5, 4.6)
		local pos = p0:Lerp(land, k) + V(0, math.sin(k * math.pi) * 1.4, 0)
		a.CF = CFrame.new(pos) * CFrame.Angles(-k * math.pi * 1.6, 0, 0)
		a.Move = "Fall"
		a:Pose("Tumble", 1, 20)
		self.aYaw = 0
	elseif r < 1.5 then
		-- roll forward onto the knees
		local k = smooth(range(r, 0.95, 1.5))
		local pos = L(0.4, a.HipOffset - 0.5, 4.6):Lerp(spot + V(0, a.HipOffset - 1.1, 0), k)
		a.CF = CFrame.new(pos) * CFrame.Angles(-math.pi * (1.6 + 0.4 * k), 0, 0)
		a:Pose("Tumble", 0, 6)
		a:Pose("Kneel", 1, 6)
		a.Move = "Fall"
	elseif r < 5.6 then
		-- on the knees, out of breath; then up
		local lift = -1.1 * (1 - ease(r, 4.8, 5.5))
		self:_place(ground(spot.X, spot.Z), 0, lift)
		a:Pose("Tumble", 0, 6)
		a:Pose("Kneel", if r < 4.9 then 1 else 0, 3)
		a:Pose("Pant", if r > 1.6 and r < 4.9 then 0.7 else 0, 3)
	elseif r < 12.6 then
		-- hears it: a look over the shoulder, turns round, backs away from the portal, the roar
		local yaw = -math.pi * ease(r, 6.25, 7.05)
		local z = spot.Z - O.Z
		z -= 0.5 * ease(r, 7.6, 8.3) + 0.4 * ease(r, 8.5, 9.4) + 0.3 * ease(r, 10.45, 10.85)
		local moving = (r > 7.6 and r < 8.3) or (r > 8.5 and r < 9.4) or (r > 10.45 and r < 10.85)
		self:_place(ground(spot.X, O.Z + z), yaw, 0, if moving then "Walk" else "Idle")
		a:Pose("LookBack", if r > 5.6 and r < 6.5 then 1 else 0, 5)
		a:Pose("Fright", if r > 7.0 and r < 10.4 then 0.55 elseif r > 11.4 then 0.8 else 0, 4)
		a:Pose("Shield", if r > 10.4 and r < 11.5 then 1 else 0, 8)
		a:Pose("Brace", if r > 10.4 and r < 11.5 then 1 else 0, 8)
	elseif r < 13.2 then
		-- turns to run: round toward the door, one quick step, crouch
		local yaw = -math.pi - math.pi * ease(r, 12.6, 12.95)
		local z = spot.Z - O.Z - 1.2 - 0.45 * ease(r, 12.85, 13.1)
		local lift = -0.45 * ease(r, 13.0, 13.2)
		self:_place(ground(spot.X, O.Z + z), yaw, lift, if r > 12.85 then "Run" else "Idle")
		a:Pose("Fright", 0, 6)
		a:Pose("Shield", 0, 8)
		a:Pose("Brace", 0, 8)
		self._leapFrom = nil
	elseif r < 13.5 then
		-- the leap: up and forward, legs kicking up behind... straight into the open jaws
		if not self._leapFrom then
			self._leapFrom = a:PivotFromCF(a.CF)
		end
		local k = Kit.Out(range(r, 13.2, 13.5))
		local from, to = self._leapFrom, self._catchLab or self._leapFrom
		local pos = from.Position:Lerp(to.Position, k) + V(0, math.sin(k * math.pi) * 0.35, 0)
		local rot = from.Rotation:Lerp(to.Rotation, smooth(range(r, 13.2, 13.45)))
		a:Seat(CFrame.new(pos) * rot, -8 * k)
		a:ClearPoses(10)
		a:Pose("Held", 1, 12)
		a.Kick = 1 - k
	else
		-- caught by the legs: held, tugged, dragged back through the portal
		local sit
		if r < 13.75 then
			sit = lerp(-8, 0, ease(r, 13.5, 13.75))
		elseif r < 14.6 then
			sit = lerp(0, 42, ease(r, 13.75, 14.45)) + math.sin(r * 15) * 6 * (1 - range(r, 13.9, 14.6))
		else
			sit = lerp(42, 10, ease(r, 14.6, 15.4))
		end
		a:Pose("Held", 1, 12)
		a.Kick = 0
		a.Move = "None"
		self.Hold = {
			FaceDown = true,
			Sit = sit,
			From = self._catchLab,
			Blend = ease(r, 13.45, 13.65),
			Floor = O.Y,
		}
	end
end

-- S5: the same instant at the outpost ----------------------------------------------------------------------

-- the rex standing on the plaza facing the gate (+Z) with the tip of its lower jaw at `tip`: finds the
-- lean that puts the tip at that height with the feet on the ground (the head kept level as the body
-- bows), then the root's place in front of the gate. Dry steps; the puppet is restored after.
local function solveReach(rex: any, base: { [string]: any }, tip: Vector3): ({ [string]: any }, Vector3)
	local saved = readPose(rex)
	local keep = { rex.CF, rex.TipAt, rex.SkullAt, rex.Breath, rex.Gait, rex.Roll, rex.Bob }
	rex.TipAt, rex.SkullAt = nil, nil
	rex.Breath, rex.Gait, rex.Roll, rex.Bob = 0, 0, 0, 0
	local pose = table.clone(base)
	local rootZ = tip.Z - 30
	local ground = V(0, outGround(0, rootZ), rootZ)
	local function tipFor(lean: number): Vector3
		pose.L = lean
		pose.H = (base.H or 0) - (base.L or 0) + lean
		setPose(rex, pose)
		rex.CF = rex:Stand(ground, math.pi)
		rex:Step(0)
		return rex:JawFrame(0, 0.05, 0).Position
	end
	for _ = 1, 3 do
		local lo, hi = -0.3, 1.0
		for _ = 1, 16 do
			local mid = (lo + hi) / 2
			if tipFor(mid).Y > tip.Y then
				lo = mid -- still too high: bow deeper
			else
				hi = mid
			end
		end
		local at = tipFor((lo + hi) / 2)
		rootZ = ground.Z + (tip.Z - at.Z)
		ground = V(0, outGround(0, rootZ), rootZ) -- the ground under the new spot, then once more
	end
	setPose(rex, saved)
	rex.CF, rex.TipAt, rex.SkullAt, rex.Breath, rex.Gait, rex.Roll, rex.Bob = table.unpack(keep, 1, 7)
	rex:Step(0)
	return pose, ground
end

function Director._rexGate(self: Director, r: number, dt: number)
	local rex = self.Rex
	local a = self.Actor
	rex.Visible = r < 7.9
	rex.Clip = if r < 1.0 then PLANE_OUT else nil
	rex.SkullAt, rex.TipAt = nil, nil
	rex.Roll, rex.HeadRoll, rex.HeadYaw, rex.ArmReach, rex.Bob, rex.LegTuck = 0, 0, 0, 0, 0, 0
	rex.TailSway = 1
	rex.TailLift = 0.15
	rex.Breath = 1
	rex.Gait = 0
	if not self._reach then
		local pose, ground = solveReach(rex, GATE.REACH, REACH_TIP)
		self._reach = { Pose = pose, Ground = ground }
	end
	local reach = self._reach
	local holdZ = GATE_ROOT.Z - 3.2
	-- (the height eases over the dais' edge as it steps off it, so the rex and its catch never pop)
	local function standAt(z: number, yaw: number, lift: number?)
		local gy = outGround(0, z)
		local y = self._rexY
		y = if y == nil then gy else y + (gy - y) * math.min(1, dt * 7)
		self._rexY = y
		rex.Yaw = yaw
		rex.CF = rex:Stand(V(0, y, z), yaw) + V(0, lift or 0, 0)
	end
	if r < 1.3 then
		-- the yank: two heavy steps back, the head and neck sliding out of the portal with the catch
		-- (the same speed the lab saw the pull leave at)
		local k = range(r, 0, 1.3)
		standAt(lerp(reach.Ground.Z, holdZ, 1 - (1 - k) * (1 - k)), math.pi)
		setPose(rex, mix(reach.Pose, GATE.LIFT, ease(r, 0.1, 1.3)))
		rex.Gait = 0.9 * ease(r, 0, 0.1) * (1 - ease(r, 1.0, 1.3))
		rex.TailLift = 0.15 + 0.15 * (1 - ease(r, 1.0, 1.3))
		rex.Breath = 0 -- as in the lab's pull: the jaw tip exactly where the lab left it
	elseif r < 3.7 then
		-- hoisted high and shaken like a toy, then held up (slow motion from 2.8)
		standAt(holdZ, math.pi)
		local pose = mix(GATE.LIFT, GATE.LIFT, 0)
		local s = math.sin((r - 1.3) * math.pi * 2 * 2.4)
		local k = ease(r, 1.3, 1.45) * (1 - ease(r, 2.1, 2.35))
		pose.NY += s * 0.42 * k + math.sin(r * 6) * 0.04 * (1 - k)
		pose.HR = -s * 0.22 * k
		pose.H += math.cos((r - 1.3) * 15) * 0.05 * k
		setPose(rex, pose)
		rex.Breath = if r > 2.8 then 0.4 else 1
	elseif r < 4.05 then
		-- hit on the nose: the head is thrown back at once, the jaw flies open (it lets go), a
		-- startled hop back with the little arms flung up and the tail dropping
		local k = Kit.Out(range(r, 3.7, 3.78))
		local wobble = k * (1 - ease(r, 3.85, 4.05))
		local pose = mix(GATE.LIFT, GATE.FLINCH, k)
		pose.NY += math.sin(r * 23) * 0.2 * wobble
		pose.HR = math.sin(r * 17) * 0.1 * wobble
		setPose(rex, pose)
		local hop = range(r, 3.7, 4.05)
		standAt(holdZ - 2.6 * Kit.Out(hop), math.pi, math.sin(hop * math.pi) * 1.1)
		rex.LegTuck = 0.3 * math.sin(hop * math.pi)
		rex.ArmReach = 0.8 * k
		rex.TailLift = 0.15 - 0.5 * k
		rex.Breath = 0
	elseif r < 4.85 then
		-- cowering: head ducked and shaking, tail clamped down, it backs off fast, eyes on the gun
		standAt(holdZ - 2.6 - 3.6 * ease(r, 4.1, 4.8), math.pi)
		setPose(rex, mix(GATE.FLINCH, GATE.UP, ease(r, 4.05, 4.4)))
		local base = Moves.Snapshot(rex)
		rex:LookAt(a:Head(), 0.6)
		Moves.Blend(rex, base, ease(r, 4.05, 4.35))
		rex.ArmReach = 0.8 * (1 - ease(r, 4.05, 4.4))
		rex.TailLift = -0.35
		Moves.Cower(rex, r, ease(r, 4.05, 4.35))
		rex.Gait = ease(r, 4.05, 4.25)
	elseif r < 5.4 then
		-- turns tail (away from the scientist), still crouched, the eyes leaving the gun last
		local turn = ease(r, 4.85, 5.4)
		standAt(holdZ - 6.2 - 1.2 * turn, math.pi + math.pi * turn)
		setPose(rex, GATE.UP)
		local base = Moves.Snapshot(rex)
		rex:LookAt(a:Head(), 0.6)
		Moves.Blend(rex, base, 1 - ease(r, 4.85, 5.3))
		rex.TailLift = -0.35
		Moves.Cower(rex, r, 1)
		rex.Gait = 1 - 0.2 * ease(r, 4.85, 5.1)
	else
		-- and runs off south between the lamps, low and fast, with one scared look back
		local run = r - 5.4
		local d = if run < 0.6 then 5 * run + 9.2 * run * run else 6.3 + 16 * (run - 0.6)
		local z = holdZ - 7.4 - d
		standAt(z, 0)
		setPose(rex, GATE.UP)
		rex.TailLift = -0.35
		Moves.Cower(rex, r, 1)
		local base = Moves.Snapshot(rex)
		Moves.Flee(rex, r, ease(r, 5.9, 6.2) * (1 - ease(r, 6.6, 6.9)))
		Moves.Blend(rex, base, ease(r, 5.4, 5.7))
		rex.Gait = lerp(0.8, 1.25, ease(r, 5.4, 5.8))
		rex.Visible = z > 850
	end
end

function Director._s5(self: Director, r: number, dt: number)
	local a, rex, portal = self.Actor, self.Rex, self.GatePortal
	portal:SetOpen(1)
	portal.Spin = 1
	portal.Flicker = if r < 1.0 then 0.5 else 0.06
	a.Steps = true
	a.Visible = true
	if not rex then
		a.Clip = nil
		self:_hold(V(0.2, outGround(0.2, 935.6), 935.6), math.pi, dt)
		return
	end
	self:_rexGate(r, dt)
	a.HeldArms = 0
	a.Kick = 0
	if r < 3.72 then
		-- still in the jaws from the lab (one grab, never let go): yanked out of the portal, hoisted,
		-- shaken. Then in slow motion they swing up level, twist round face up and sit up out in front
		-- of the snout (held by the feet now), draw, steady the gun with both hands on the nose, fire
		a.Clip = if r < 1.1 then PLANE_OUT else nil
		a:Pose("Held", 1, 12)
		a.Move = "None"
		local sit, roll, slide = 0, math.pi, 0
		if r < 1.3 then
			sit = lerp(11, 40, ease(r, 0, 0.9)) + math.sin(r * 6) * 8 * ease(r, 0.3, 0.8) * (1 - ease(r, 1.0, 1.3))
		elseif r < 2.8 then
			local shake = ease(r, 1.3, 1.45) * (1 - ease(r, 2.1, 2.35))
			sit = lerp(40, 90, ease(r, 1.3, 1.8)) + math.sin((r - 1.3) * math.pi * 2 * 2.4 + 1) * 22 * shake
		else
			sit = lerp(lerp(90, 8, ease(r, 2.8, 3.0)), 60, ease(r, 3.08, 3.36))
			roll = math.pi * (1 - ease(r, 2.92, 3.16))
			slide = ease(r, 2.85, 3.3)
		end
		a.HeldArms = ease(r, 2.8, 3.0)
		self.Hold = { FaceDown = true, Roll = roll, Sit = sit, Floor = 23, In = HOLD_IN - 0.9 * slide }
		if r > 2.8 then
			-- the right hand goes to the holster and draws; then both hands on the gun, on the nose
			local hip = a:HolsterPos()
			local arm = a.Model:FindFirstChild("RightUpperArm") :: BasePart?
			local shoulder = if arm then arm.Position else a:Hand("Right")
			local dir = (rex:Snout(1.0) - shoulder).Unit
			local aim = shoulder + dir * 2.4
			local toAim = ease(r, 3.2, 3.55)
			a:IK("Right", hip:Lerp(aim, toAim), ease(r, 2.82, 3.0))
			a:IK("Left", aim - dir * 0.35, ease(r, 3.3, 3.55))
			a:Pose("Aim", toAim, 6)
			if r > 3.12 and not a:InHand() then
				a:Draw(true)
				Kit.Play("Click", { Vol = 0.8 })
			end
		end
		self._dropFrom = nil
	elseif r < 4.2 then
		-- the jaw flies open: they drop, turning onto the back
		a.Clip = nil
		a:IK("Left", nil, 1 - ease(r, 3.72, 3.85))
		a:IK("Right", nil, 1 - ease(r, 3.72, 3.95))
		a:Pose("Aim", 0, 6)
		a.HeldArms = 1 - ease(r, 3.72, 3.9)
		if not self._dropFrom then
			self._dropFrom = a.CF
			self._dropSit = a.Sit
			local x, z = a.CF.X, a.CF.Z
			local pivot = a:FloorPivot(V(x, outGround(x, z), z), rex.CF.Position)
			self._dropPivot = pivot
			self._dropCF = a:SeatCF(pivot, 10)
		end
		local k = range(r, 3.72, 4.2)
		a.Sit = lerp(self._dropSit or 10, 10, smooth(k))
		local from, to = self._dropFrom, self._dropCF
		local pos = V(lerp(from.X, to.X, k), lerp(from.Y, to.Y, k * k), lerp(from.Z, to.Z, k))
		a.CF = CFrame.new(pos) * from.Rotation:Lerp(to.Rotation, smooth(k))
		a.Move = "Fall"
		a:Pose("Held", 0, 8)
		a:Pose("Fall", 1, 10)
	elseif r < 5.0 then
		-- lands, sits up, gets up facing the rex as it cowers, the gun coming back up onto it
		a.Clip = nil
		if a:InHand() then
			local arm = a.Model:FindFirstChild("RightUpperArm") :: BasePart?
			local shoulder = if arm then arm.Position else a:Hand("Right")
			local target = rex:Snout(0.5)
			a:IK("Right", shoulder + (target - shoulder).Unit * 2.4, ease(r, 4.55, 4.95))
		else
			a:IK("Right", nil, 0)
		end
		if not self._dropPivot then
			local x, z = a.CF.X, a.CF.Z
			self._dropPivot = a:FloorPivot(V(x, outGround(x, z), z), rex.CF.Position)
		end
		local pivot = self._dropPivot
		local p = pivot.Position
		local yaw = flatYaw(rex.CF.Position - p)
		self.aYaw = yaw
		a.Sit = lerp(10, 75, ease(r, 4.25, 4.6))
		a:Pose("Aim", ease(r, 4.55, 4.95) * 0.6, 4)
		local seat = a:SeatCF(pivot, a.Sit)
		local stand = a:Stand(V(p.X, outGround(p.X, p.Z), p.Z), yaw, -1.1 * (1 - ease(r, 4.65, 5.0)))
		a.CF = seat:Lerp(stand, ease(r, 4.5, 4.95))
		a.Move = "Idle"
		a:Pose("Fall", 0, 10)
		a:Pose("Scoot", if r < 4.65 then 1 else 0, 8)
		a:Pose("Kneel", if r > 4.55 and r < 4.95 then 1 else 0, 6)
		self.aY = nil
		self._backFrom = nil
	else
		-- backs toward the gate keeping the pistol on the rex as it runs, then turns to the portal
		a.Clip = nil
		a:Pose("Scoot", 0, 8)
		a:Pose("Kneel", 0, 6)
		if not self._backFrom then
			self._backFrom = a.CF.Position
		end
		local home = V(0.2, 0, 935.6)
		local k = ease(r, 5.05, 7.3)
		local pos = self._backFrom:Lerp(home, k)
		local facing = if r < 6.7 then flatYaw(rex.CF.Position - pos) else math.pi
		self.aYaw = Kit.LerpAngle(self.aYaw, facing, math.min(1, dt * (if r < 6.7 then 6 else 3)))
		local gy = outGround(pos.X, pos.Z)
		self.aY = if self.aY then self.aY + (gy - self.aY) * math.min(1, dt * 10) else gy
		a.CF = a:Stand(V(pos.X, self.aY, pos.Z), self.aYaw)
		a.Move = if k > 0.01 and k < 0.99 then "Walk" else "Idle"
		local aimW = 1 - ease(r, 6.0, 6.5)
		if a:InHand() then
			local arm = a.Model:FindFirstChild("RightUpperArm") :: BasePart?
			local shoulder = if arm then arm.Position else a:Hand("Right")
			local target = rex:Snout(0.5)
			a:IK("Right", shoulder + (target - shoulder).Unit * 2.4, aimW)
		end
		a:Pose("Aim", aimW * 0.6, 4)
		a:Pose("Pant", if r > 7.2 then 0.7 else 0, 2)
		if r > 6.95 and a:InHand() then
			a:Draw(false)
			a:IK("Right", nil, 0)
		end
	end
end

-- S6: the malfunction ---------------------------------------------------------------------------------------

-- the little dinos chew the cables from behind (the gate side), facing the plaza and the camera:
-- { side of the gate, how far along the cable's open stretch }, then the way out behind the gate
local COMPY_SPOTS = { { -1, 0.28 }, { -1, 0.76 }, { 1, 0.3 } }
local COMPY_EXITS = {
	{ V(-13.9, 0, 951), V(-14.6, 0, 982) },
	{ V(-11.4, 0, 951), V(-8.6, 0, 982) },
	{ V(13.1, 0, 951), V(13.8, 0, 982) },
}
-- root to the cable's centre line: the bite point sits 1.5 in front of a size-1.5 compy's root
-- (measured), so the jaws close just over the cable's far top edge
local COMPY_REACH = 1.8

-- stand a compy behind the cable, facing it (and the plaza)
local function fitChew(p: any, gate: any, side: number, k: number)
	local run = gate.CableRuns[side]
	local a, b = run[1], run[2]
	local along = V(b.X - a.X, 0, b.Z - a.Z).Unit
	local n = V(along.Z, 0, -along.X)
	if n.Z > 0 then
		n = -n -- the cable's normal toward the plaza
	end
	local spot = a:Lerp(b, k) - n * COMPY_REACH
	local yaw = flatYaw(n)
	p.Yaw = yaw
	p.CF = p:Stand(V(spot.X, lowGround(spot.X, spot.Z), spot.Z), yaw)
end

function Director._s6(self: Director, r: number, dt: number)
	local a, portal, gate = self.Actor, self.GatePortal, self.Gate
	a.Clip = nil
	a.Steps = false
	-- portal sputters, turns orange then red, shrinks, collapses at 6.8
	if r < 6.8 then
		if r > 1.8 then
			portal.Flicker = 0.45 + range(r, 1.8, 6.8) * 0.45
			if r > 3.4 then
				portal:SetColor(Color3.fromRGB(255, 70, 50), Color3.fromRGB(255, 190, 150))
			elseif r > 2.1 then
				portal:SetColor(Color3.fromRGB(255, 140, 60), Color3.fromRGB(255, 225, 170))
			end
		else
			portal.Flicker = 0.08
		end
		portal.Spin = 1 - range(r, 5.2, 6.8) * 0.7
		if r > 5.2 then
			portal:SetOpen(1 - ease(r, 5.2, 6.6) * 0.45)
		else
			portal:SetOpen(1)
		end
	end
	if r > 8.1 then
		gate:StepBreak(r - 8.1)
	end
	-- the scientist watches, backs off, shields, then sinks to the knees
	local z = 935.6 - ease(r, 2.1, 2.8) * 1.2
	self:_hold(V(0.2, outGround(0.2, z), z), math.pi, dt, 4, if r > 9.4 then -1.1 * ease(r, 9.4, 10.2) else 0)
	if r > 2.1 and r < 2.8 then
		a.Move = "Walk"
	end
	a:Pose("Look", if r > 1.8 and r < 3.4 then 0.45 else 0, 2)
	a:Pose("Recoil", if r > 2.1 and r < 3.2 then 0.6 else 0, 4)
	a:Pose("Shield", if (r > 7.15 and r < 8.3) or (r > 8.6 and r < 9.6) then 1 else 0, 9)
	a:Pose("Kneel", if r > 9.4 then 1 else 0, 2.5)
	-- compies: chewing the cables (sparks from the bite), they notice the scientist, then scatter
	for i, p in self.Compies do
		local seed = p.Seed or i
		p.Visible = r < 7.7 and not p._gone
		p.Clip = nil
		p.HeadRoll = 0
		if r < 4.85 then
			if not p._fitted then
				p._fitted = true
				fitChew(p, gate, COMPY_SPOTS[i][1], COMPY_SPOTS[i][2])
			end
			-- (just after the cut to them: chewing, heads up, a look, and only then the run)
			local noticeAt = 3.75 + i * 0.1
			local bit, cycle = Moves.Chew(p, r, seed, p._chewCycle)
			if r < noticeAt then
				if bit then
					p._chewCycle = cycle
					Kit.Burst("Sparks", p:Snout(1), 7)
					if i ~= 2 then
						Kit.Play("Zap1", { Vol = 0.3, Pitch = 1.3 + math.random() * 0.3 })
					end
				end
			else
				-- heads up, a quick tilt, eyes on the scientist
				local base = Moves.Snapshot(p)
				Moves.Alert(p, r, seed)
				Moves.Blend(p, base, ease(r, noticeAt, noticeAt + 0.2))
				p.HeadRoll = 0.3 * ease(r, noticeAt + 0.15, noticeAt + 0.35) * (1 - ease(r, noticeAt + 0.6, noticeAt + 0.8))
				if r > noticeAt + 0.35 then
					p:LookAt(a:Head(), ease(r, noticeAt + 0.35, noticeAt + 0.6))
				end
			end
			p.Gait = 0
		else
			-- a squeak, a quick spin away from the scientist, then they bolt off behind the gate
			local path = COMPY_EXITS[i]
			if not p._flee then
				p._flee = { Yaw = p.Yaw or 0, Leg = 1 }
			end
			local f = p._flee
			Moves.Run(p, r)
			p.Jaw = 0.3
			if r < 5.07 then
				local want = flatYaw(path[1] - p.CF.Position)
				p.Yaw = Kit.LerpAngle(f.Yaw, want, ease(r, 4.85, 5.05))
				local pos = p.CF.Position
				local hop = math.sin(range(r, 4.85, 5.07) * math.pi) * 0.3
				p.CF = p:Stand(V(pos.X, lowGround(pos.X, pos.Z) + hop, pos.Z), p.Yaw)
				p.Gait = 0.9
			elseif f.Leg <= #path then
				if chase(p, path[f.Leg], 13 + i * 0.8, dt, 0, lowGround) < 0.6 then
					f.Leg += 1
					if f.Leg > #path then
						p._gone = true
					end
				end
			end
		end
	end
end

-- S7: alone at the broken gate -------------------------------------------------------------------------------

function Director._s7(self: Director, r: number, dt: number)
	local a = self.Actor
	a.Steps = true
	a:Pose("Kneel", 0, 2)
	if r < 0.8 then
		self:_hold(V(0.2, outGround(0.2, 934.4), 934.4), math.pi, dt, 3, -1.1 * (1 - ease(r, 0.05, 0.75)))
	else
		local done = self:_follow(self.Retreat, S7 + r, dt, "Walk", outGround)
		if done then
			self:_hold(V(FINAL_SPOT.X, outGround(FINAL_SPOT.X, FINAL_SPOT.Z), FINAL_SPOT.Z), math.pi, dt, 2)
		end
	end
end

-- where the real character should stand when the game takes over (facing the broken gate)
function Director.FinalCF(_self: Director, hipOffset: number): CFrame
	local ground = Kit.GroundAt(FINAL_SPOT.X, FINAL_SPOT.Z, 23, 60)
	return CFrame.new(V(FINAL_SPOT.X, ground + hipOffset, FINAL_SPOT.Z)) * CFrame.fromEulerAnglesYXZ(0, math.pi, 0)
end

function Director.Destroy(self: Director)
	if self.Card then
		pcall(function()
			self.Card:Destroy()
		end)
	end
	if self.Gate then
		self.Gate:Restore()
	end
	if self.Lab then
		self.Lab:Destroy()
	end
end

return Director
