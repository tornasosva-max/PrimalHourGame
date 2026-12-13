-- Intro/Director (v144): the intro cutscene's timeline. Seven scenes on one clock (Kit.T):
--   S1 the CHRONOS lab: the scientist walks in and pulls the lever
--   S2 the machine powers up, sparks fly, the portal opens, the scientist steps through
--   S3 66 million years ago at the outpost: raptors notice, the scientist runs back into the portal
--   S4 back in the lab: silence... then a giant rex head pushes through the portal and roars; as
--      the scientist leaps away it catches them by the legs and drags them back through
--   S5 the escape: the rex leaps out of the gate with its catch, flings them, catches them again
--      at the portal, slow motion, one pistol shot on the nose, the rex lets go and leaves
--   S6 little dinos chew the gate's cables: the portal flickers, collapses, the ring breaks
--   S7 alone at the broken gate, pull back, black, the PRIMAL HOUR title
-- Continuous motion is computed every frame in Update(T, dt) from the scene time; one-off beats
-- (sounds, flashes, captions) are scheduled with Kit.At. The camera picks the shot for the time.
-- Every creature move is scripted here and in Intro/Moves (no animation assets, nothing from the
-- game's dino animations). The rex keyframes were measured so its head and neck stay inside the
-- portal rings and clear of the floor; the held scientist hangs from a frame on the rex's lower jaw
-- (legs in the mouth), so the grab is one continuous motion.

local Kit = require(script.Parent.Kit)
local Lab = require(script.Parent.Lab)
local Portal = require(script.Parent.Portal)
local Gate = require(script.Parent.Gate)
local Puppet = require(script.Parent.Puppet)
local Actor = require(script.Parent.Actor)
local Moves = require(script.Parent.Moves)

local Director = {}
Director.__index = Director

local S1, S2, S3, S4, S5, S6, S7 = 0, 18.5, 33.5, 54.9, 71.7, 90.3, 105.3
Director.LENGTH = S7 + 14.6
Director.SCENES = { S1, S2, S3, S4, S5, S6, S7 }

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

-- at the gate (S5): the rex stands on the plaza, facing +Z (toward the gate) for the catch
local GATE = {
	LEAP = { L = -0.05, N = -0.3, H = 0.05, J = HOLD_JAW },
	LAND = { L = 0.3, N = -0.35, H = 0.15, J = HOLD_JAW },
	UP = { L = 0.05, N = 0.08, H = 0.22, J = HOLD_JAW },
	CATCH = { L = 0.45, N = -0.15, H = 1.0, J = 1.0 },
	CLOSE = { L = 0.45, N = -0.1, H = 0.55, J = HOLD_JAW },
	LIFT = { L = 0.12, N = 0.0, H = 0.32, NY = 0.38, J = HOLD_JAW },
}
local GATE_ROOT = V(0, 0, 909) -- where the rex stands for the catch at the portal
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
	self.WalkIn = Kit.Path({ L(-18, 0, -45), L(-18, 0, -31), L(-9, 0, -15), L(3, 0, -4), L(8.5, 0, 0.4), L(8.5, 0, 2) }, 7.2, S1 + 5)
	self.ToPortal1 = Kit.Path({ L(8.5, 0, 2), L(3, 0, 6), L(0.5, 0, 11) }, 5.5, S2 + 10)
	self.ToPortal2 = Kit.Path({ L(0.5, 0, 11), L(0, 0, 21.5) }, 5, S2 + 12.95)
	self.Explore = Kit.Path({ V(0, 0, 935.5), V(-1.5, 0, 926), V(-4.5, 0, 917), V(-8, 0, 910.5) }, 4.2, S3 + 4.2)
	self.Flee = Kit.Path({ V(-8, 0, 910.5), V(-3, 0, 922), V(0, 0, 931.5), V(0, 0, 935.5) }, 17, S3 + 18.7)
	self.Dash = Kit.Path({ V(13, 0, 898), V(12.4, 0, 911), V(7.5, 0, 924), V(2.2, 0, 930.6) }, 18, S5 + 6.55)
	self.Retreat = Kit.Path({ V(0.2, 0, 934.4), V(0.8, 0, 925), V(2, 0, 914.5) }, 3.2, S7 + 1.2)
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

	-- S1: the lab
	At(S1, function()
		ov:Fade(0, 1.6)
	end)
	loop(S1, "LabHum", "LabHum", { FadeIn = 2 })
	loop(S1 + 0.4, "LabMusic", "LabMusic", { FadeIn = 3 })
	At(S1 + 1.2, function()
		ov:Caption("CHRONOS RESEARCH FACILITY", "PRESENT DAY  ·  TIME LAB 07", 2.4)
	end)
	play(S1 + 4.8, "Door")
	At(S1 + 6.6, function()
		local name = string.upper(self.Ctx.Player.DisplayName)
		ov:NameCard("DR. " .. name, "CHRONOS  ·  TEMPORAL RESEARCH", 2.6)
	end)
	play(S1 + 17.25, "Lever")
	At(S1 + 17.3, function()
		Kit.Shake(0.25)
		lab:SetScreens({ "CHARGING", "ONLINE", "66,000,000 BC" }, Color3.fromRGB(255, 160, 60))
	end)
	play(S1 + 17.4, "PowerUp")
	stop(S1 + 17.6, "LabMusic", 2.5)

	-- S2: power-up and portal
	for i, t in { 0.3, 0.9, 1.5, 2.1 } do
		play(S2 + t, "CoilZap", { Pitch = 0.85 + i * 0.1, Vol = 0.8 })
	end
	play(S2 + 0.5, "Charge")
	At(S2 + 3.6, function()
		Kit.Play("Zap1")
		Kit.Rumble = 0.08
	end)
	At(S2 + 4.1, function()
		Kit.Play("Zap2", { Vol = 1 })
		Kit.Burst("Sparks", L(11, 2.5, 6), 40)
		Kit.Burst("Flash", L(11, 2.5, 6), 1)
		Kit.Shake(0.7)
	end)
	play(S2 + 4.8, "Zap1", { Pitch = 1.2 })
	play(S2 + 5.6, "Zap2", { Pitch = 0.9 })
	At(S2 + 6.4, function()
		Kit.Play("Warp", { Vol = 1 })
		Kit.Play("Rush", { Vol = 0.8 })
	end)
	At(S2 + 6.5, function()
		Kit.Play("Boom", { Vol = 0.5 })
		ov:Flash(0.5, 0.7)
		Kit.Shake(1.1)
		Kit.Rumble = 0.05
		lab:SetScreens({ "STABLE", "MAX", "66,000,000 BC" }, Color3.fromRGB(110, 230, 255))
	end)
	loop(S2 + 6.6, "PortalHum", "PortalHum", { FadeIn = 1.5 })
	play(S2 + 14.1, "Rush", { Vol = 0.8 })
	At(S2 + 14.35, function()
		Kit.Play("WarpOut", { Vol = 1 })
		ov:SetWhite(1, 0.15)
	end)
	stop(S2 + 14.9, "LabHum", 0.1)
	stop(S2 + 14.9, "PortalHum", 0.1)

	-- S3: 66 million years ago
	At(S3, function()
		Kit.Rumble = 0
		ov:SetWhite(0, 1.1)
		Kit.ClearGround()
	end)
	loop(S3, "Jungle", "Jungle", { FadeIn = 1.5 })
	loop(S3, "GateHum", "PortalHum", { Vol = 0.55, FadeIn = 0.5 })
	At(S3 + 0.9, function()
		Kit.Play("Thud")
		Kit.Shake(0.55)
		Kit.Burst("Dust", feet(self.Actor), 6)
	end)
	At(S3 + 4.4, function()
		ov:Caption("CRETACEOUS OUTPOST", "66,000,000 YEARS AGO", 2.6)
	end)
	play(S3 + 10.6, "Raptor1", { Vol = 0.6 })
	play(S3 + 12.6, "Raptor2", { Vol = 0.9 })
	loop(S3 + 14.4, "Danger", "DangerMusic", { FadeIn = 1 })
	At(S3 + 15, function()
		Kit.Play("Raptor3", { Vol = 1.1 })
		Kit.Shake(0.35)
	end)
	play(S3 + 16.4, "Heartbeat", { Vol = 0.9 })
	play(S3 + 18.5, "Whoosh", { Vol = 0.6 })
	play(S3 + 18.9, "Raptor1", { Pitch = 1.15, Vol = 1 })
	play(S3 + 19.8, "Raptor2", { Pitch = 1.1, Vol = 0.9 })
	play(S3 + 20.5, "Rush", { Vol = 0.8 })
	At(S3 + 20.95, function()
		Kit.Play("Warp", { Vol = 1 })
		ov:SetWhite(1, 0.12)
	end)
	stop(S3 + 21.3, "Jungle", 0.1)
	stop(S3 + 21.3, "GateHum", 0.1)
	stop(S3 + 21.3, "Danger", 0.2)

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
	play(S4 + 5.0, "Heartbeat", { Vol = 1 })
	At(S4 + 5.8, function()
		Kit.Play("Rumble", { Vol = 0.9 })
		Kit.Rumble = 0.12
	end)
	play(S4 + 6.4, "Presence", { Vol = 0.9 })
	At(S4 + 6.6, function()
		lab:SetScreens({ "BREACH", "!!!", "SOMETHING IS COMING" }, Color3.fromRGB(255, 60, 50))
	end)
	At(S4 + 8.2, function()
		Kit.Play("Boom", { Vol = 0.8 })
		Kit.Play("AnnihilationHit", { Vol = 0.7 })
		ov:Flash(0.3, 0.4)
		Kit.Shake(1.2)
		Kit.Rumble = 0.16
		Kit.Burst("BlueSparks", L(0, 10.4, 17.6), 30)
	end)
	play(S4 + 8.45, "Zap2", { Vol = 0.7 })
	play(S4 + 9.1, "Zap1", { Vol = 0.6, Pitch = 0.9 })
	play(S4 + 9.7, "Zap2", { Vol = 0.6, Pitch = 1.1 })
	At(S4 + 10.4, function()
		Kit.Play("Roar", { Vol = 1.25, Start = 0 })
		ov:Flash(0.2, 0.3)
		Kit.Shake(1.8)
		Kit.Rumble = 0.2
		Kit.Burst("Debris", L(0, 2, 15), 16)
		Kit.Burst("BlueSparks", L(-6, 14, 17.6), 20)
		Kit.Burst("BlueSparks", L(6, 7, 17.6), 20)
	end)
	play(S4 + 11.9, "Presence", { Vol = 0.8, Pitch = 1.15 })
	play(S4 + 12.7, "Heartbeat", { Vol = 1, Pitch = 1.2 })
	play(S4 + 13.15, "Whoosh", { Vol = 0.9 })
	At(S4 + 13.5, function()
		Kit.Play("Bite", { Vol = 1.1 })
		Kit.Shake(0.8)
	end)
	play(S4 + 14.5, "Whoosh", { Vol = 0.8, Pitch = 0.8 })
	play(S4 + 14.65, "Roar", { Pitch = 0.85, Vol = 0.75 })
	At(S4 + 15.8, function()
		Kit.Play("Rush", { Vol = 0.7 })
		Kit.Burst("BlueSparks", L(0, 9, 17.6), 24)
	end)
	At(S4 + 16.4, function()
		ov:Fade(1, 0)
		Kit.Rumble = 0
		Kit.StopAll(0.15)
		table.clear(self.Loops)
	end)

	-- S5: the escape
	At(S5, function()
		ov:Fade(0, 0.5)
		Kit.ClearGround()
		if self.Lab then
			self.Lab:Destroy()
			self.Lab = nil
		end
		self.LabPortal:Destroy()
	end)
	loop(S5, "Jungle", "Jungle", { FadeIn = 1 })
	loop(S5, "GateHum", "PortalHum", { Vol = 0.55 })
	loop(S5 + 0.1, "Chase", "ChaseMusic", { FadeIn = 0.5 })
	At(S5 + 0.35, function()
		Kit.Play("Rush", { Vol = 0.9 })
		Kit.Play("Roar", { Pitch = 0.9, Vol = 0.9 })
		Kit.Shake(0.6)
		Kit.Burst("BlueSparks", RC + V(0, -4, -0.5), 30)
	end)
	At(S5 + 1.9, function()
		Kit.Play("Thud", { Vol = 1 })
		Kit.Play("BigStep", { Vol = 1 })
		Kit.Shake(1.2)
		Kit.Burst("Dust", V(-3, 23, 905), 10)
		Kit.Burst("Dust", V(3, 23, 907), 10)
	end)
	play(S5 + 2.9, "Presence", { Vol = 0.9 })
	play(S5 + 3.2, "Whoosh", { Vol = 0.5 })
	play(S5 + 3.6, "Whoosh", { Vol = 0.5, Pitch = 1.1 })
	play(S5 + 4.05, "Whoosh", { Vol = 0.9 })
	At(S5 + 4.9, function()
		Kit.Play("Thud", { Vol = 1 })
		Kit.Shake(0.6)
		Kit.Burst("Dust", V(13, 23, 898), 8)
	end)
	At(S5 + 6.0, function()
		Kit.Play("Roar", { Vol = 1.2 })
		Kit.Shake(0.9)
	end)
	for _, t in { 7.2, 8.0 } do
		At(S5 + t, function()
			Kit.Play("BigStep", { Vol = 1 })
			Kit.Shake(0.55)
			if self.Rex then
				Kit.Burst("Dust", self.Rex.CF.Position - V(0, self.Rex.Hip, 0), 6)
			end
		end)
	end
	play(S5 + 8.5, "Whoosh", { Vol = 0.9 })
	At(S5 + 8.9, function()
		Kit.Play("Bite", { Vol = 1.1 })
		Kit.Shake(0.6)
	end)
	At(S5 + 10.2, function()
		Kit.Speed = 0.3
		Kit.Play("TimeStop", { Vol = 0.9 })
		Kit.Play("Heartbeat", { Vol = 1, Pitch = 0.8 })
		if Kit.MusicGroup then
			game:GetService("TweenService"):Create(Kit.MusicGroup, TweenInfo.new(0.4), { Volume = 0.2 }):Play()
		end
	end)
	At(S5 + 11.6, function()
		Kit.Speed = 1
		Kit.Play("Pistol", { Vol = 1.2 })
		Kit.Play("Whoosh", { Vol = 0.5, Pitch = 1.3 })
		Kit.Shake(0.6)
		ov:Flash(0.25, 0.25)
		local muzzle = self.Actor:MuzzlePos()
		if muzzle then
			Kit.Burst("Muzzle", muzzle, 1)
			Kit.Burst("Sparks", muzzle, 10)
		end
		if self.Rex then
			local snout = self.Rex:Snout(0.85)
			Kit.Burst("Puff", snout, 6)
			Kit.Burst("Sparks", snout, 18)
		end
		if Kit.MusicGroup then
			game:GetService("TweenService"):Create(Kit.MusicGroup, TweenInfo.new(0.5), { Volume = 1 }):Play()
		end
	end)
	play(S5 + 11.75, "Roar", { Pitch = 1.22, Vol = 1 })
	At(S5 + 12.15, function()
		Kit.Play("Thud", { Vol = 0.9 })
		Kit.Burst("Dust", feet(self.Actor), 5)
	end)
	play(S5 + 14.2, "Roar", { Pitch = 0.85, Vol = 0.6 })
	for _, t in { 14.6, 15.6 } do
		play(S5 + t, "BigStep", { Vol = 0.6 })
	end
	play(S5 + 16.6, "Roar", { Pitch = 0.8, Vol = 0.45 })
	stop(S5 + 17, "Chase", 2.5)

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
	play(S6 + 0.2, "Compy1", { Vol = 0.7 })
	play(S6 + 2.8, "ElecDown", { Vol = 0.9 })
	play(S6 + 3.6, "Zap2", { Vol = 0.6 })
	play(S6 + 4.4, "Zap1", { Vol = 0.6 })
	play(S6 + 5.75, "Compy2", { Vol = 0.9 })
	play(S6 + 6.65, "Compy1", { Pitch = 1.3, Vol = 0.7 })
	play(S6 + 7.5, "GenDown", { Vol = 1 })
	play(S6 + 7.9, "PowerDown", { Vol = 0.9 })
	At(S6 + 9.4, function()
		Kit.Play("WarpOut", { Vol = 0.8, Pitch = 0.8 })
		task.spawn(function()
			self.GatePortal:Collapse(0.4)
		end)
	end)
	At(S6 + 9.8, function()
		Kit.Play("Boom", { Vol = 0.7 })
		ov:Flash(0.45, 0.6)
		Kit.Shake(0.9)
		Kit.Stop(self.Loops.GateHum, 0.3)
		self.Loops.GateHum = nil
	end)
	play(S6 + 10.7, "Creak", { Vol = 1.1 })
	At(S6 + 11.8, function()
		Kit.Play("MetalHit", { Vol = 1.1 })
		Kit.Play("Thud", { Vol = 0.9 })
		Kit.Shake(0.95)
		for _, p in self.Gate.Pieces do
			Kit.Burst("Dust", p.Final.Position, 5)
			Kit.Burst("Debris", p.Final.Position + V(0, 1, 0), 6)
		end
	end)
	At(S6 + 11.9, function()
		self.Gate:SetSparks(true)
		self.Gate.CoreGlow = 1
		Kit.Play("Zap1", { Vol = 0.5 })
	end)
	loop(S6 + 12.4, "Sinister", "SinisterMusic", { FadeIn = 2.5 })
	At(S6 + 13.6, function()
		ov:Caption("TIME GATE OFFLINE", "NO WAY HOME.", 2.4)
	end)

	-- S7: alone, then the title
	At(S7, function()
		for _, p in self.Compies do
			p:Destroy()
		end
		table.clear(self.Compies)
	end)
	At(S7 + 6.6, function()
		ov:Fade(1, 1.4)
		Kit.StopAll(1.8)
		table.clear(self.Loops)
	end)
	At(S7 + 8.2, function()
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

	-- S1
	shot(S1, S1 + 4.8, L(27, 23, -27), L(21, 18.5, -23), L(-3, 8, 16), L(-1, 7, 14), 62)
	shot(S1 + 4.8, S1 + 9.6, L(-7.5, 5.4, -23), L(-4.5, 5.6, -19.5), function(T)
		local door = L(-18, 5, -33)
		return door:Lerp(actorHead(), ease(T, S1 + 5.6, S1 + 7))
	end, nil, 50, 52, 5)
	-- the scientist walks away from us toward the machine
	shot(S1 + 9.6, S1 + 12.8, L(4.5, 3.6, -21), L(5, 4, -17), L(0, 8, 18), L(2, 7, 14), 56, 54)
	-- from the front: the lever in the foreground, the scientist's face behind it
	shot(S1 + 12.8, S1 + 15.8, L(3.4, 4.6, 8.4), L(3.9, 4.4, 7.6), L(8.2, 4.6, 2.4), L(8.1, 4.4, 2.5), 48, 46)
	-- side view of the pull
	shot(S1 + 15.8, S2, L(2, 3.4, 4.8), L(2.6, 3.3, 4.4), function()
		return knob():Lerp(actorHead(), 0.35)
	end, nil, 42, 40, 6)
	-- S2
	shot(S2, S2 + 3.6, L(-22, 6, -8), L(-17, 8.5, -13), L(0, 9, 18), L(2, 9, 16), 60, 58)
	shot(S2 + 3.6, S2 + 6.5, L(13.8, 3.6, -5.2), L(12.8, 3.9, -4.2), L(5, 6.5, 10), L(4, 7, 11), 55, 53)
	shot(S2 + 6.5, S2 + 10, L(10.8, 3.4, -7.2), L(9.6, 3.9, -5.4), L(1, 9, 18), L(1, 9.5, 18), 58, 56)
	shot(S2 + 10, S2 + 12.95, L(4.5, 3, -4.5), L(2.6, 3.4, 2.6), L(0, 8, 18), L(0, 8, 18), 58, 56)
	shot(S2 + 12.95, S3, L(1.9, 5, 6.2), L(1, 4.8, 11.2), L(0, 6, 20), L(0, 6.5, 20), 52, 48)
	-- S3: thrown out of the gate, the outpost, the raptors
	shot(S3, S3 + 3.6, V(4.5, 27.5, 924), V(4, 28, 926), V(0, 31, 940), V(0.5, 28.5, 937), 55, 52)
	shot(S3 + 3.6, S3 + 9, V(-2.5, 27.5, 931), V(-24, 47, 946), function(T)
		return actorHead():Lerp(V(-12, 25, 908), ease(T, S3 + 3.8, S3 + 8.6))
	end, nil, 60, 66, 4)
	shot(S3 + 9, S3 + 12, V(-1.5, 27.6, 902.5), V(-2.5, 27.4, 903.5), function()
		return actorHead()
	end, nil, 46, 44, 4)
	-- over the right shoulder (kept well back, so any avatar's head or hat stays small in frame):
	-- the raptors lift their heads one by one
	table.insert(shots, {
		T0 = S3 + 12,
		T1 = S3 + 14.6,
		Smooth = 3,
		Fn = function(T: number)
			local k = ease(T, S3 + 12, S3 + 14.6)
			local h = actorHead()
			local toward = V(-31 - h.X, 0, 913 - h.Z).Unit
			local right = V(-toward.Z, 0, toward.X)
			local pos = h - toward * (6.2 - 0.6 * k) + right * 2.1 + V(0, 0.55, 0)
			return pos, V(-31, 26.4, 913.5):Lerp(V(-29, 26.6, 914), k), 46 - 4 * k
		end,
	})
	-- the leader roars: a medium shot from the scientist's side of the line, at eye level
	shot(S3 + 14.6, S3 + 16.4, V(-16.6, 28.5, 910.0), V(-16.9, 28.6, 910.4), function()
		return leadHead():Lerp(V(-30, 27.5, 914), 0.25)
	end, nil, 46, 43, 5)
	-- from the pack's side: the scientist backs away, terrified
	shot(S3 + 16.4, S3 + 18.4, V(-15.2, 27.9, 912.6), V(-14.4, 27.8, 912.2), function()
		return actorHead()
	end, nil, 48, 44, 6)
	-- the run for the portal, from beside the path (clear of the ring), raptors behind
	-- (wide enough of the run line that the raptor on their heels shows beside them, not behind)
	shot(S3 + 18.4, S3 + 20.3, V(9.6, 27.8, 925), V(8.8, 28, 927), function()
		return actorHead()
	end, nil, 60, 58, 5)
	shot(S3 + 20.3, S4, V(-7, 32, 925), V(-6, 32.5, 927), V(0, 32, 941), V(0, 33, 941), 60, 58)
	-- S4: thrown back into the lab
	shot(S4, S4 + 3.0, L(-3.2, 3.4, -9.5), L(-2.8, 3.5, -8.6), L(0, 5, 12), L(0.4, 3.0, 4.5), 56, 54)
	-- kneeling, out of breath, the portal still open behind
	shot(S4 + 3.0, S4 + 5.8, L(3.4, 3.1, -3.6), L(2.9, 3.2, -2.8), function()
		return actorHead():Lerp(L(0, 8, 18), 0.3)
	end, nil, 50, 48, 4)
	-- from the portal side: their back, then they turn to face the rumbling portal (and us)
	shot(S4 + 5.8, S4 + 8.2, L(2.7, 4.6, 10.9), L(2.5, 4.5, 10.2), function()
		return actorHead()
	end, nil, 46, 42, 5)
	-- the head pushes through the portal
	shot(S4 + 8.2, S4 + 10.4, L(-12.5, 5.2, -3.5), L(-11.2, 5.6, -2.2), L(0, 8.5, 11), L(0, 9, 10), 58, 54)
	-- low behind the scientist: the roar
	shot(S4 + 10.4, S4 + 11.9, L(3.6, 1.9, -4.6), L(3.5, 2.0, -4.2), function()
		return rexHead()
	end, nil, 62, 60, 5)
	-- two shot: the sniff, the head finds them
	shot(S4 + 11.9, S4 + 13.1, L(-12.6, 4.3, -2.2), L(-12.2, 4.3, -1.8), function()
		return actorHead():Lerp(rexHead(), 0.4) - V(0, 0.8, 0)
	end, nil, 56, 55, 5)
	-- side on: the leap, the lunge, the catch
	shot(S4 + 13.1, S4 + 14.4, L(-16, 5.2, 1.2), L(-15.4, 5.4, 1.8), L(0, 5, 3), L(0, 5.5, 4), 56, 58)
	-- from the door: dragged back into the portal
	shot(S4 + 14.4, S5, L(-3.5, 4.2, -11.5), L(-3, 4.6, -10.5), L(0, 5.5, 8), L(0, 8, 14), 54, 52)
	-- S5: the rex leaps out of the gate with its catch
	-- (placed clear of the lamp posts and planters: nothing between the lens and the gate)
	shot(S5, S5 + 2.4, V(-21.5, 29.2, 893.5), V(-20.5, 29.5, 892), V(0, 38, 933), V(0, 36, 892), 62, 60)
	-- in front of the rex, level with its catch: the scientist dangling, shaken like a toy
	shot(S5 + 2.4, S5 + 4.15, V(-12.5, 32.8, 865.5), V(-11.5, 33.2, 866.5), function()
		return rexHead():Lerp(actorBody(), 0.6)
	end, nil, 50, 48, 4)
	-- flung across the plaza (from the rex's right, clear of its head, the lamps and planters)
	shot(S5 + 4.15, S5 + 6.4, V(21, 29, 914), V(21.6, 29.2, 913.2), function()
		return actorBody()
	end, nil, 52, 50, 4)
	-- the dash for the portal, the rex turning behind
	shot(S5 + 6.4, S5 + 8.45, V(6.5, 27.4, 939.5), V(6, 27.6, 939), function()
		return actorHead()
	end, nil, 62, 60, 5)
	-- side on: the leap for the portal, caught, lifted
	shot(S5 + 8.45, S5 + 10.2, V(-17, 29.5, 927), V(-16.5, 30, 926), function()
		return actorBody():Lerp(rexHead(), 0.3)
	end, nil, 58, 47, 4)
	-- slow motion, a side profile of the snout and the dangling scientist (kept on the same side
	-- as the shot before, 10 studs out so nothing of the rex comes near the lens): draw, aim, fire
	table.insert(shots, {
		T0 = S5 + 10.2,
		T1 = S5 + 11.6,
		Smooth = 5,
		Fn = function(T: number)
			local rex = self.Rex
			-- the scientist hangs head down from the jaw tip: frame from their head up to the nose
			local head = actorHead()
			local snout = if rex then rex:Snout(0.85) else head + V(0, 4, 0)
			local k = ease(T, S5 + 10.2, S5 + 11.6)
			local focus = head:Lerp(snout, 0.45)
			-- square to the rex's left side (it faces the gate, +Z, here): a fixed direction, so the
			-- shaking head never swings the lens into the jaw
			local side = V(-1, 0, 0.12).Unit
			return focus + side * (11.5 - 1.5 * k) + V(0, 0.5, 0), focus, 44 - 4 * k
		end,
	})
	-- the shot: wide from the same side, the rex rears back, the scientist drops to the dais
	shot(S5 + 11.6, S5 + 13, V(-24, 30, 921.5), V(-25, 30.4, 921), function(T)
		return rexHead():Lerp(actorBody(), 0.45 + 0.25 * ease(T, S5 + 11.8, S5 + 12.4))
	end, nil, 58, 56, 4)
	-- backing to the gate, pistol up, while the rex leaves (same side of the line, clear of the ring)
	shot(S5 + 13, S5 + 16, V(-9.2, 27.6, 936.2), V(-8.6, 27.8, 936.6), function()
		return actorHead():Lerp(rexHead(), 0.22)
	end, nil, 60, 58, 3)
	shot(S5 + 16, S6, V(3.2, 28.4, 925.5), V(2.6, 28.6, 927.6), V(0, 35.5, 942), V(0, 35, 942), 54, 52)
	-- S6
	-- close and low across the cable: two little dinos gnawing it, sparks at their teeth
	shot(S6, S6 + 2.6, V(-10.1, 27.15, 935.1), V(-10.5, 27.05, 935.5), V(-12.5, 26.35, 941.4), V(-12.6, 26.35, 941.5), 40, 38)
	shot(S6 + 2.6, S6 + 5.4, V(7.5, 27.8, 921.5), V(6.8, 28, 922.5), V(0, 35, 942), V(0, 35.5, 942), 52, 50)
	-- from beside the scientist: they look up, see them, spin round and run off behind the gate
	-- back to the compies: they stop chewing and look up at the scientist (just right of the
	-- lens), then bolt off behind the gate; the look follows the pair, and the lens stays left of
	-- the ring's foot so the run away stays in the clear
	shot(S6 + 5.4, S6 + 7.6, V(-9.6, 27.8, 936.6), V(-9.9, 27.9, 937), function()
		return compyPair()
	end, nil, 42, 46, 5)
	shot(S6 + 7.6, S6 + 10.6, V(2.6, 29.4, 921.5), V(2.1, 29.8, 919.5), V(0, 36, 942), V(0, 36, 942), 56, 58)
	shot(S6 + 10.6, S6 + 13.4, V(-16, 33, 916), V(-15, 33.5, 915), V(3.5, 36, 940), V(5, 33, 938), 58, 56)
	-- side on: down on the knees, facing the dead gate (frame right), the fallen power cell lying
	-- behind them; a slow pull back
	shot(S6 + 13.4, S7, V(-8.6, 28.3, 933.6), V(-9.2, 28.5, 933.3), V(0.6, 28, 935.6), V(0.6, 28.1, 935.6), 50, 48)
	-- S7
	shot(S7, S7 + 7.6, V(3.5, 29, 926), V(-6, 47, 878), V(1, 29.5, 932), V(1, 31, 930), 52, 64)
	shot(S7 + 7.6, Director.LENGTH + 5, V(-6, 47, 878), V(-6, 47, 878), V(1, 31, 930), V(1, 31, 930), 64, 64)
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

-- where the scientist's hips sit when held by the legs (pivot for Actor:Seat)
local function holdPivot(rex: any, faceDown: boolean): CFrame
	local base = rex:JawFrame(0, HOLD_UP, HOLD_IN)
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
	fns[scene](self, T - Director.SCENES[scene], dt)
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
		local pivot = holdPivot(self.Rex, hold.FaceDown)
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
	lab.Door = ease(r, 4.8, 5.9) * (1 - ease(r, 10.2, 11.2))
	lab.Lever = Lab.LEVER_UP
	if r < 5 then
		self.aYaw = math.pi
		self:_hold(L(-18, 0, -45), math.pi, dt)
	elseif r < 13.1 then
		self:_follow(self.WalkIn, S1 + r, dt, "Walk", labGround)
		a:Pose("Look", if r > 9.8 and r < 12 then 0.45 else 0, 2)
	else
		self:_hold(L(8.5, 0, 2), math.pi, dt, 8)
	end
	-- reach the lever, wait a beat, pull it down
	if r >= 13.2 then
		local pull = Kit.In(range(r, 16.85, 17.3))
		local angle = Lab.LEVER_UP + (Lab.LEVER_DOWN - Lab.LEVER_UP) * pull
		lab.Lever = angle
		a:IK("Right", lab:KnobPosition(angle), ease(r, 13.2, 14))
		a:Pose("Pull", if r > 16.7 then 1 else 0, 5)
		a:Pose("Look", if r > 14.4 and r < 15.8 then 0.5 else 0, 2)
	end
end

-- S2: power up, portal, step through -----------------------------------------------------------------------

function Director._s2(self: Director, r: number, dt: number)
	local a, lab, portal = self.Actor, self.Lab, self.LabPortal
	local ov = self.Overlay
	a.Steps = true
	lab.Lever = Lab.LEVER_DOWN
	lab.Door = 0
	lab.PylonBands = (if r >= 0.3 then 1 else 0) + (if r >= 0.9 then 1 else 0) + (if r >= 1.5 then 1 else 0) + (if r >= 2.1 then 1 else 0)
	local coils = 0
	for _, t in { 1, 1.5, 2, 2.5, 3, 3.5 } do
		if r >= t then
			coils += 1
		end
	end
	lab.RingCoils = coils
	lab.Power = math.clamp(r / 3.6, 0, 1) * 0.7 + (if r > 6.5 then 0.3 else 0)
	-- sparks + flicker while it strains
	if r > 3.6 and r < 6.5 then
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
		lab.Arcs = if r > 6.5 and r < 7.5 then 0.3 else 0
	end
	lab.LightsDim = if r > 6.5 then 0.7 else 0
	-- portal opens with a little overshoot
	if r >= 6.5 then
		local k = range(r, 6.5, 9.5)
		local open = Kit.Out(k) * (1 + math.sin(k * math.pi) * 0.08)
		portal:SetOpen(open)
		portal.Spin = 1 + (1 - k) * 2.5
		portal.Flicker = if r < 7.2 then 0.3 else 0.04
	else
		portal:SetOpen(0)
	end
	-- the scientist
	if r < 10 then
		a:IK("Right", lab:KnobPosition(Lab.LEVER_DOWN), 1 - ease(r, 0, 0.5))
		a:Pose("Pull", 0, 3)
		a:Pose("Look", if r > 0.6 and r < 3.6 then 0.35 else 0, 2)
		a:Pose("Shield", if r > 4.05 and r < 6.1 then 1 else 0, 7)
		a:Pose("Brace", if r > 4.05 and r < 6.1 then 1 else 0, 7)
		local yaw = if r > 6.5 then flatYaw(L(0, 0, 18) - L(8.5, 0, 2)) else math.pi
		self:_hold(L(8.5, 0, 2), yaw, dt, 2.5)
	elseif r < 12.95 then
		self:_follow(self.ToPortal1, S2 + r, dt, "Walk", labGround)
		a:Pose("Reach", if r > 11.6 then 1 else 0, 3)
	else
		self:_follow(self.ToPortal2, S2 + r, dt, "Walk", labGround)
		a:Pose("Reach", if r < 13.6 then 1 else 0, 3)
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
	elseif r < 4.2 then
		local g = V(0, outGround(0, 935.5), 935.5)
		local lift = -1.1 * ease(r, 0.9, 1.4) * (1 - ease(r, 3.4, 4.1))
		self:_hold(g, 0, dt, 6, lift)
		a:Pose("Fall", 0, 12)
		a:Pose("Stumble", if r < 1.5 then 1 else 0, 10)
		a:Pose("Kneel", if r > 1.3 and r < 3.5 then 1 else 0, 4)
		a:Pose("Look", if r > 3.1 then 0.8 else 0, 2)
	elseif r < 18.4 then
		local done = self:_follow(self.Explore, S3 + r, dt, "Walk", outGround)
		a.MoveSpeed = 4.2
		a:Pose("Look", if r < 10.4 then 0.7 else 0, 2)
		if done then
			-- hears the raptors and turns toward them, then backs off scared
			local yaw = if r > 10.9 then flatYaw(V(-31, 0, 913) - V(-8, 0, 910.5)) else self.aYaw
			local back = ease(r, 16.6, 17.8) * 1.6
			local pos = V(-8 + back, outGround(-8 + back, 910.5), 910.5)
			self:_hold(pos, yaw, dt, 4)
			if back > 0.01 and back < 1.59 then
				a.Move = "Walk"
			end
			a:Pose("Fright", if r > 16.4 then 1 else 0, 5)
			a:Pose("Recoil", if r > 15 and r < 16.4 then 0.7 else 0, 6)
		end
	else
		-- run for the portal and dive in
		if r < 20.25 then
			self:_follow(self.Flee, S3 + r, dt, "Run", outGround)
			a:Pose("Fright", 0, 6)
			a:Pose("Recoil", 0, 6)
		else
			local k = range(r, 20.25, 21)
			local p0 = V(0, 25.4 + a.HipOffset, 935.5)
			local p1 = V(0, 33, 944.5)
			local pos = p0:Lerp(p1, k) + V(0, math.sin(k * math.pi) * 2.5, 0)
			a.CF = CFrame.new(pos) * CFrame.fromEulerAnglesYXZ(-k * 1.2, math.pi, 0)
			a.Move = "Fall"
			a:Pose("Dive", 1, 14)
		end
	end
	-- raptors: feeding / sniffing / looking around, one hears something, they notice one by one,
	-- crouch and stalk, the leader roars, then they charge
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
		local notice = 12.6 + (i - 1) * 0.45
		if r < 18.4 then
			calm[i](p, r, seed)
			if i == 1 and r > 10.6 then
				-- the leader hears the call first: head up, still
				local base = Moves.Snapshot(p)
				Moves.Alert(p, r, seed)
				Moves.Blend(p, base, ease(r, 10.6, 11.2))
			end
			if r >= notice then
				-- freeze, a curious tilt, then the head swings round to the scientist
				local base = Moves.Snapshot(p)
				Moves.Alert(p, r, seed)
				Moves.Blend(p, base, ease(r, notice, notice + 0.2))
				p.HeadRoll = 0.28 * ease(r, notice + 0.05, notice + 0.3) * (1 - ease(r, notice + 0.55, notice + 0.8))
				if r > notice + 0.3 then
					p:LookAt(a:Head(), ease(r, notice + 0.3, notice + 0.75))
				end
				if r > notice + 0.8 then
					-- crouch, turn to face the scientist and creep a few slow steps closer, hissing
					local k = ease(r, notice + 0.8, notice + 1.4)
					Moves.Stalk(p, r + seed, k)
					local from = V(spot[1], 0, spot[2])
					local dir = (V(-8, 0, 910.5) - from).Unit
					local pos = from + dir * 2.4 * ease(r, notice + 0.9, notice + 3.4)
					p.Yaw = Kit.LerpAngle(spot[3], flatYaw(dir), ease(r, notice + 0.8, notice + 1.5))
					p.CF = p:Stand(V(pos.X, outGround(pos.X, pos.Z), pos.Z), p.Yaw)
					p.Gait = if r < notice + 3.4 then 0.45 else 0
				end
				if i == 1 and r > 14.85 and r < 16.4 then
					Moves.Roar(p, r, ease(r, 14.85, 15.1) * (1 - ease(r, 16.0, 16.4)))
				end
			end
		elseif r < 20.6 or i ~= 1 then
			Moves.Run(p, r)
			p:LookAt(a:Head(), 1)
			chase(p, a.CF.Position, 19 - i, dt, 3)
			p.Jaw = 0.5 + 0.4 * math.abs(math.sin(r * 7 + i))
		else
			-- the leader leaps at the portal after the scientist
			local k = range(r, 20.6, 21.1)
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
		-- and back through the portal
		local k = Kit.In(range(r, 14.6, 16.4))
		setPose(rex, mix(LAB.TUG, LAB.PULL, ease(r, 14.6, 15.6)))
		rex.TipAt = O * spline(LAB_PULL, k)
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

-- S5: the escape --------------------------------------------------------------------------------------------

function Director._rexGate(self: Director, r: number, dt: number)
	local rex = self.Rex
	local a = self.Actor
	rex.Visible = true
	rex.Clip = if r < 2.4 then PLANE_OUT else nil
	rex.SkullAt, rex.TipAt = nil, nil
	rex.TailSway = 1
	rex.Roll, rex.HeadRoll, rex.ArmReach, rex.Bob = 0, 0, 0, 0
	rex.Breath = 1
	local face = math.pi -- facing +Z, toward the gate
	if r < 1.9 then
		-- the leap out of the portal, legs tucked, the catch in its jaws
		local k = range(r, 0.4, 1.9)
		local pos = spline({ V(0, 36.2, 976), V(0, 36.6, 958), V(0, 37.4, 942), V(0, 39, 925), V(0, 37.86, 905) }, smooth(k * 0.85 + 0.15 * k * k))
		rex.Yaw = 0
		rex.CF = CFrame.new(pos)
		setPose(rex, mix(GATE.LEAP, GATE.LAND, ease(r, 1.45, 1.9)))
		rex.LegTuck = 1 - ease(r, 1.5, 1.85)
		rex.TailLift = 0.3
		rex.Gait = 0
	elseif r < 4.3 then
		-- lands with a thud, straightens, shakes its catch, flings it away
		rex.Yaw = 0
		rex.CF = rex:Stand(V(0, outGround(0, 905), 905), 0)
		rex.LegTuck, rex.TailLift, rex.Gait = 0, 0.15, 0
		local land = ease(r, 1.9, 2.15) * (1 - ease(r, 2.2, 2.9))
		local pose = mix(GATE.UP, GATE.LAND, land)
		if r > 2.9 and r < 3.95 then
			local s = math.sin((r - 2.9) * math.pi * 2 * 2.4)
			local k = ease(r, 2.9, 3.1) * (1 - ease(r, 3.75, 3.95))
			pose.NY = s * 0.42 * k
			pose.HR = -s * 0.22 * k
			pose.H += math.cos((r - 2.9) * 15) * 0.05 * k
		elseif r >= 3.95 then
			-- wind up to its left, then whip the head right (toward +X) and let go
			local wind = ease(r, 3.95, 4.05)
			local whip = Kit.Out(range(r, 4.05, 4.25))
			pose.NY = 0.45 * wind - 1.05 * whip
			pose.N += 0.15 * whip
			pose.J = if r > 4.15 then lerp(HOLD_JAW, 0.9, ease(r, 4.15, 4.22)) else HOLD_JAW
		end
		setPose(rex, pose)
	elseif r < 8.45 then
		-- watches, roars, turns round after the runner and strides toward the gate
		local turn = ease(r, 6.3, 8.2)
		rex.Yaw = -math.pi * turn
		local z = 905 + 4 * ease(r, 6.9, 8.4)
		rex.CF = rex:Stand(V(0, outGround(0, z), z), rex.Yaw)
		rex.Gait = if r > 6.4 and r < 8.3 then 0.7 else 0
		rex.LegTuck, rex.TailLift = 0, 0.15
		rex.Lean = 0.1
		rex:LookAt(a:Head(), 0.85)
		rex.Jaw = 0.9 * (1 - ease(r, 4.3, 4.8)) + 0.15
		local roar = ease(r, 5.85, 6.05) * (1 - ease(r, 6.9, 7.2))
		if roar > 0 then
			Moves.Roar(rex, r, roar)
		end
		self._lungeFromPose = nil
	elseif r < 8.9 then
		-- the lunge at the leaping scientist
		rex.Yaw = -math.pi
		rex.CF = rex:Stand(V(GATE_ROOT.X, outGround(GATE_ROOT.X, GATE_ROOT.Z), GATE_ROOT.Z), rex.Yaw)
		if not self._lungeFromPose then
			self._lungeFromPose = readPose(rex)
		end
		local k = Kit.Out(range(r, 8.45, 8.9))
		setPose(rex, mix(self._lungeFromPose, GATE.CATCH, k))
		rex.Gait, rex.LegTuck, rex.TailLift = 0, 0, 0.3 * k
		rex.Breath = 0
	elseif r < 11.6 then
		-- jaws shut, lifts the catch away from the portal, backs off a few steps
		local back = ease(r, 9.3, 10.4) * 3.2
		local z = GATE_ROOT.Z - back
		rex.Yaw = -math.pi
		rex.CF = rex:Stand(V(0, outGround(0, z), z), rex.Yaw)
		rex.Gait = if back > 0.05 and back < 3.15 then 0.45 else 0
		rex.LegTuck, rex.TailLift = 0, 0.2
		local pose
		if r < 9.15 then
			pose = mix(GATE.CATCH, GATE.CLOSE, ease(r, 8.9, 9.12))
		else
			pose = mix(GATE.CLOSE, GATE.LIFT, ease(r, 9.15, 10.1))
			pose.NY += math.sin(r * 6) * 0.04
		end
		rex.Breath = if r > 10.2 then 0.4 else 1
		setPose(rex, pose)
	elseif r < 13.6 then
		-- shot on the nose: the head snaps up, the jaw flies open, staggers back shaking its head
		local flinch = ease(r, 11.6, 11.72) * (1 - ease(r, 12.4, 13.4) * 0.8)
		local pose = mix(GATE.LIFT, GATE.UP, ease(r, 11.6, 12.4))
		pose.N += flinch * 0.55
		pose.H += flinch * 0.3
		pose.NY = math.sin(r * 19) * 0.3 * flinch + (1 - ease(r, 11.6, 12.4)) * GATE.LIFT.NY
		pose.J = if r < 12.6 then lerp(HOLD_JAW, 1.15, ease(r, 11.6, 11.68)) else lerp(1.15, 0.25, ease(r, 12.6, 13.2))
		setPose(rex, pose)
		local back = ease(r, 11.7, 13.4) * 3.5
		local z = GATE_ROOT.Z - 3.2 - back
		rex.CF = rex:Stand(V(0, outGround(0, z), z), rex.Yaw)
		rex.Gait = if r > 11.8 and r < 13.3 then 0.5 else 0
		rex.Lean = -0.05
	else
		-- turns away and walks off south between the lamps
		local dest = if rex.CF.Z > 884 then V(-8, 23, 878) else V(-8, 23, 840)
		chase(rex, dest, 7, dt, 0)
		setPose(rex, mix(GATE.UP, { N = -0.05, H = 0.05, J = 0.2 }, ease(r, 13.6, 14.6)))
		rex.Lean = 0.08
		if r > 14.05 and r < 15 then
			Moves.Roar(rex, r, ease(r, 14.15, 14.3) * (1 - ease(r, 14.7, 15)) * 0.7)
		end
	end
end

function Director._s5(self: Director, r: number, dt: number)
	local a, rex, portal = self.Actor, self.Rex, self.GatePortal
	portal:SetOpen(1)
	portal.Spin = 1
	portal.Flicker = if r > 0.3 and r < 1.0 then 0.55 else 0.06
	a.Steps = true
	a.Visible = true
	if not rex then
		return
	end
	self:_rexGate(r, dt)
	if not self._catchGate then
		local cf = rex:Stand(V(GATE_ROOT.X, outGround(GATE_ROOT.X, GATE_ROOT.Z), GATE_ROOT.Z), -math.pi)
		self._catchGate = dryPivot(rex, GATE.CATCH, cf, nil, nil)
	end
	a.HeldArms = 0
	a.Kick = 0
	if r < 4.15 then
		-- in the jaws: streaming out of the portal, then hanging, shaken
		a.Clip = if r < 2.4 then PLANE_OUT else nil
		a:Pose("Held", 1, 12)
		a.Move = "None"
		local sit
		if r < 1.9 then
			sit = 35 + math.sin(r * 6) * 8
		elseif r < 2.9 then
			sit = lerp(35, 90, ease(r, 1.9, 2.5)) + math.sin(r * 9) * 10 * (1 - range(r, 2.1, 2.9))
		else
			sit = 88 + math.sin((r - 2.9) * math.pi * 2 * 2.4 + 1) * 22 * (1 - ease(r, 3.75, 4.1))
		end
		self.Hold = { FaceDown = true, Sit = sit, Floor = 23 }
		self._release = nil
	elseif r < 4.9 then
		-- flung across the plaza, tumbling, landing on the back
		a.Clip = nil
		if not self._release then
			self._release = a.CF
			local landPivot = a:FloorPivot(V(13, outGround(13, 898), 898), V(0, 0, 900))
			self._landCF = a:SeatCF(landPivot, 0)
			self._landPivot = landPivot
		end
		local k = range(r, 4.15, 4.9)
		local from, to = self._release, self._landCF
		local pos = from.Position:Lerp(to.Position, k) + V(0, math.sin(k * math.pi) * 4.5, 0)
		local rot = from.Rotation:Lerp(to.Rotation, smooth(k)) * CFrame.Angles(-math.pi * 2 * smooth(k), 0, 0)
		a.CF = CFrame.new(pos) * rot
		a.Move = "Fall"
		a:Pose("Held", 0, 10)
		a:Pose("Fall", 1, 12)
	elseif r < 6.55 then
		-- dazed on the back, then rolls up and scrambles to the feet facing the gate
		a.Clip = nil
		local pivot = self._landPivot
		if r < 5.7 then
			a:Seat(pivot, 4 * math.sin(r * 2))
			a:Pose("Fall", 0, 10)
			a:Pose("Lie", 1, 8)
		else
			local k = ease(r, 5.7, 6.5)
			local seat = a:SeatCF(pivot, 70 * ease(r, 5.7, 6.0))
			local stand = a:Stand(V(13, outGround(13, 898), 898), flatYaw(V(12.4, 0, 911) - V(13, 0, 898)), -1.1 * (1 - ease(r, 6.1, 6.5)))
			a.CF = seat:Lerp(stand, ease(r, 5.85, 6.45))
			a.Move = "Idle"
			self.aYaw = flatYaw(V(12.4, 0, 911) - V(13, 0, 898))
			a:Pose("Lie", 0, 8)
			a:Pose("Scoot", if k < 0.5 then 1 else 0, 8)
			a:Pose("Kneel", if k > 0.3 and k < 0.9 then 1 else 0, 6)
			a:Pose("Shield", if r > 5.9 and r < 6.5 then 0.7 else 0, 8)
		end
		self.aY = nil
	elseif r < 8.55 then
		-- the dash for the portal
		a.Clip = PLANE_OUT
		a:Pose("Lie", 0, 8)
		a:Pose("Scoot", 0, 8)
		a:Pose("Kneel", 0, 6)
		a:Pose("Shield", 0, 8)
		self:_follow(self.Dash, S5 + r, dt, "Run", outGround)
		a:Pose("Fright", 0.25, 3)
		self._leapFrom = nil
	elseif r < 8.9 then
		-- the leap for the portal... caught at the last moment
		a.Clip = PLANE_OUT
		if not self._leapFrom then
			self._leapFrom = a:PivotFromCF(a.CF)
		end
		local k = Kit.Out(range(r, 8.55, 8.9))
		local from, to = self._leapFrom, self._catchGate
		local pos = from.Position:Lerp(to.Position, k) + V(0, math.sin(k * math.pi) * 0.6, 0)
		local rot = from.Rotation:Lerp(to.Rotation, smooth(range(r, 8.55, 8.85)))
		a:Seat(CFrame.new(pos) * rot, -8 * k)
		a:ClearPoses(10)
		a:Pose("Held", 1, 12)
		a.Kick = 1 - k
	elseif r < 11.65 then
		-- held by the legs, hanging; slow motion: curls up, grabs the jaw, draws, aims at the nose
		a.Clip = nil
		a:Pose("Held", 1, 12)
		a.Move = "None"
		local sit
		if r < 10.2 then
			sit = lerp(-8, 90, ease(r, 8.95, 9.9)) + math.sin(r * 8) * 8 * range(r, 9.4, 10.2)
		else
			sit = lerp(90, 128, ease(r, 10.25, 10.9))
		end
		a.HeldArms = ease(r, 10.2, 10.5)
		self.Hold = { FaceDown = true, Sit = sit, From = self._catchGate, Blend = ease(r, 8.85, 9.0), Floor = 23 }
		if r > 10.2 then
			-- left hand grabs the lower jaw's tip, right hand goes to the holster and draws
			local jawTip = rex:JawFrame(0, 0.6, -0.3).Position
			a:IK("Left", jawTip, ease(r, 10.3, 10.6))
			local hip = a:HolsterPos()
			local arm = a.Model:FindFirstChild("RightUpperArm") :: BasePart?
			local shoulder = if arm then arm.Position else a:Hand("Right")
			local snout = rex:Snout(0.85)
			local aim = shoulder + (snout - shoulder).Unit * 2.4
			local toAim = ease(r, 10.85, 11.35)
			a:IK("Right", hip:Lerp(aim, toAim), ease(r, 10.25, 10.5))
			a:Pose("Aim", toAim, 6)
			if r > 10.72 and not a:InHand() then
				a:Draw(true)
				Kit.Play("Click", { Vol = 0.8 })
			end
		end
		self._dropFrom = nil
	elseif r < 12.15 then
		-- the jaw flies open: falls, turning, onto the back
		a.Clip = nil
		a:IK("Left", nil, 0)
		a:IK("Right", nil, 1 - ease(r, 11.65, 11.9))
		a:Pose("Aim", 0, 6)
		if not self._dropFrom then
			self._dropFrom = a.CF
			local x, z = a.CF.X, a.CF.Z
			local toward = rex.CF.Position
			local pivot = a:FloorPivot(V(x, outGround(x, z), z), toward)
			self._dropPivot = pivot
			self._dropCF = a:SeatCF(pivot, 10)
		end
		local k = range(r, 11.65, 12.15)
		local from, to = self._dropFrom, self._dropCF
		local pos = V(lerp(from.X, to.X, k), lerp(from.Y, to.Y, k * k), lerp(from.Z, to.Z, k))
		a.CF = CFrame.new(pos) * from.Rotation:Lerp(to.Rotation, smooth(k))
		a.Move = "Fall"
		a:Pose("Held", 0, 8)
		a:Pose("Fall", 1, 10)
	elseif r < 12.95 then
		-- lands, sits up, gets up facing the rex, gun still in hand
		a.Clip = nil
		a:IK("Right", nil, 0)
		local pivot = self._dropPivot
		local p = pivot.Position
		local yaw = flatYaw(rex.CF.Position - p)
		self.aYaw = yaw
		local seat = a:SeatCF(pivot, lerp(10, 75, ease(r, 12.2, 12.55)))
		local stand = a:Stand(V(p.X, outGround(p.X, p.Z), p.Z), yaw, -1.1 * (1 - ease(r, 12.6, 12.95)))
		a.CF = seat:Lerp(stand, ease(r, 12.45, 12.9))
		a.Move = "Idle"
		a:Pose("Fall", 0, 10)
		a:Pose("Scoot", if r < 12.6 then 1 else 0, 8)
		a:Pose("Kneel", if r > 12.5 and r < 12.9 then 1 else 0, 6)
		self.aY = nil
		self._backFrom = nil
	else
		-- backs toward the gate keeping the pistol on the rex, then turns to the portal: home
		a.Clip = nil
		a:Pose("Scoot", 0, 8)
		a:Pose("Kneel", 0, 6)
		if not self._backFrom then
			self._backFrom = a.CF.Position
		end
		local home = V(0.2, 0, 935.6)
		local k = ease(r, 13.0, 16.8)
		local pos = self._backFrom:Lerp(home, k)
		local facing = if r < 15.4 then flatYaw(rex.CF.Position - pos) else math.pi
		self.aYaw = Kit.LerpAngle(self.aYaw, facing, math.min(1, dt * (if r < 15.4 then 6 else 2.5)))
		local gy = outGround(pos.X, pos.Z)
		self.aY = if self.aY then self.aY + (gy - self.aY) * math.min(1, dt * 10) else gy
		a.CF = a:Stand(V(pos.X, self.aY, pos.Z), self.aYaw)
		a.Move = if k > 0.01 and k < 0.99 then "Walk" else "Idle"
		local aimW = if r < 15.2 then 1 - ease(r, 14.6, 15.2) else 0
		if a:InHand() then
			local arm = a.Model:FindFirstChild("RightUpperArm") :: BasePart?
			local shoulder = if arm then arm.Position else a:Hand("Right")
			local target = rex:Snout(0.5)
			a:IK("Right", shoulder + (target - shoulder).Unit * 2.4, aimW)
		end
		a:Pose("Aim", aimW * 0.6, 4)
		a:Pose("Pant", if r > 16.6 and r < 18 then 0.7 else 0, 2)
		if r > 16.2 and a:InHand() then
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
	-- portal sputters, turns orange then red, shrinks, collapses at 9.4
	if r < 9.4 then
		if r > 2.6 then
			portal.Flicker = 0.45 + range(r, 2.6, 9.4) * 0.45
			if r > 5 then
				portal:SetColor(Color3.fromRGB(255, 70, 50), Color3.fromRGB(255, 190, 150))
			elseif r > 3 then
				portal:SetColor(Color3.fromRGB(255, 140, 60), Color3.fromRGB(255, 225, 170))
			end
		else
			portal.Flicker = 0.08
		end
		portal.Spin = 1 - range(r, 7.4, 9.4) * 0.7
		if r > 7.4 then
			portal:SetOpen(1 - ease(r, 7.4, 9.2) * 0.45)
		else
			portal:SetOpen(1)
		end
	end
	if r > 11.2 then
		gate:StepBreak(r - 11.2)
	end
	-- the scientist watches, backs off, shields, then sinks to the knees
	local z = 935.6 - ease(r, 3.2, 4) * 1.2
	self:_hold(V(0.2, outGround(0.2, z), z), math.pi, dt, 4, if r > 13.6 then -1.1 * ease(r, 13.6, 14.4) else 0)
	if r > 3.2 and r < 4 then
		a.Move = "Walk"
	end
	a:Pose("Look", if r > 2.6 and r < 5.4 then 0.45 else 0, 2)
	a:Pose("Recoil", if r > 3.2 and r < 4.6 then 0.6 else 0, 4)
	a:Pose("Shield", if (r > 9.75 and r < 10.9) or (r > 11.7 and r < 12.9) then 1 else 0, 9)
	a:Pose("Kneel", if r > 13.6 then 1 else 0, 2.5)
	-- compies: chewing the cables (sparks from the bite), they notice the scientist, then scatter
	for i, p in self.Compies do
		local seed = p.Seed or i
		p.Visible = r < 9.5 and not p._gone
		p.Clip = nil
		p.HeadRoll = 0
		if r < 6.6 then
			if not p._fitted then
				p._fitted = true
				fitChew(p, gate, COMPY_SPOTS[i][1], COMPY_SPOTS[i][2])
			end
			-- (just after the cut to them: chewing, heads up, a look, and only then the run)
			local noticeAt = 5.45 + i * 0.1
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
			if r < 6.82 then
				local want = flatYaw(path[1] - p.CF.Position)
				p.Yaw = Kit.LerpAngle(f.Yaw, want, ease(r, 6.6, 6.8))
				local pos = p.CF.Position
				local hop = math.sin(range(r, 6.6, 6.82) * math.pi) * 0.3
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
	if r < 1.2 then
		self:_hold(V(0.2, outGround(0.2, 934.4), 934.4), math.pi, dt, 3, -1.1 * (1 - ease(r, 0.3, 1.1)))
	else
		local done = self:_follow(self.Retreat, S7 + r, dt, "Walk", outGround)
		a.MoveSpeed = 3.2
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
