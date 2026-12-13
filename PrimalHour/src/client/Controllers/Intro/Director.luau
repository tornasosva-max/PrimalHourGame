-- Intro/Director (v144): the intro cutscene's timeline. Seven scenes on one clock (Kit.T):
--   S1 the CHRONOS lab: the scientist walks in and pulls the lever
--   S2 the machine powers up, sparks fly, the portal opens, the scientist steps through
--   S3 66 million years ago at the outpost: raptors notice, the scientist runs back into the portal
--   S4 back in the lab: silence... then a giant rex head bursts through and drags them back
--   S5 the escape: tossed, grabbed again, slow motion, one pistol shot, the rex lets go
--   S6 little dinos chew the gate's cables: the portal flickers, collapses, the ring breaks
--   S7 alone at the broken gate, pull back, black, the PRIMAL HOUR title
-- Continuous motion is computed every frame in Update(T, dt) from the scene time; one-off beats
-- (sounds, flashes, captions) are scheduled with Kit.At. The camera picks the shot for the time.

local Kit = require(script.Parent.Kit)
local Lab = require(script.Parent.Lab)
local Portal = require(script.Parent.Portal)
local Gate = require(script.Parent.Gate)
local Puppet = require(script.Parent.Puppet)
local Actor = require(script.Parent.Actor)

local Director = {}
Director.__index = Director

local S1, S2, S3, S4, S5, S6, S7 = 0, 18.5, 33.5, 54.9, 68.9, 86.5, 101.5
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

local range, smooth = Kit.Range, Kit.Smooth
local function ease(t: number, t0: number, t1: number): number
	return smooth(range(t, t0, t1))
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
	self.Rex = Puppet.new("TyrannusRex", 20, folder)
	self.Raptors = {}
	for _ = 1, 3 do
		local p = Puppet.new("Velociraptor", 4.5, folder)
		if p then
			table.insert(self.Raptors, p)
		end
	end
	self.Compies = {}
	for _ = 1, 3 do
		local p = Puppet.new("Compsognathus", 1.5, folder)
		if p then
			table.insert(self.Compies, p)
		end
	end

	self.aYaw = 0
	self.aY = nil
	self.Shots = {}
	self.Loops = {}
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
		Kit.Burst("Dust", self.Actor.CF.Position - V(0, self.Actor.HipOffset, 0), 6)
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
	At(S4 + 0.75, function()
		Kit.Play("Thud")
		Kit.Shake(0.5)
	end)
	play(S4 + 5.2, "Heartbeat", { Vol = 1 })
	At(S4 + 5.8, function()
		Kit.Play("Rumble", { Vol = 0.9 })
		Kit.Rumble = 0.12
	end)
	play(S4 + 6.4, "Presence", { Vol = 0.9 })
	At(S4 + 6.6, function()
		lab:SetScreens({ "BREACH", "!!!", "SOMETHING IS COMING" }, Color3.fromRGB(255, 60, 50))
	end)
	At(S4 + 8.2, function()
		Kit.Play("Boom", { Vol = 1 })
		Kit.Play("AnnihilationHit", { Vol = 0.8 })
		Kit.Play("Roar", { Vol = 1.2, Start = 0 })
		ov:Flash(0.45, 0.5)
		Kit.Shake(1.9)
		Kit.Rumble = 0.2
		local p = L(0, 10.6, 17.5)
		Kit.Burst("BlueSparks", p + V(-6, 4, 0), 30)
		Kit.Burst("BlueSparks", p + V(6, -3, 0), 30)
		Kit.Burst("Debris", L(0, 2, 15), 20)
	end)
	At(S4 + 11.3, function()
		Kit.Play("Bite", { Vol = 1.1 })
		Kit.Shake(0.7)
	end)
	play(S4 + 11.9, "Whoosh", { Vol = 0.8 })
	play(S4 + 12.4, "Roar", { Pitch = 0.85, Vol = 0.7 })
	At(S4 + 13.4, function()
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
	play(S5 + 0.4, "Rush", { Vol = 0.8 })
	play(S5 + 0.6, "Roar", { Pitch = 0.9, Vol = 0.8 })
	play(S5 + 2.5, "Presence", { Vol = 0.9 })
	play(S5 + 4.0, "Whoosh", { Vol = 0.9 })
	At(S5 + 4.9, function()
		Kit.Play("Thud", { Vol = 1 })
		Kit.Shake(0.7)
		Kit.Burst("Dust", V(14, 23, 913), 8)
	end)
	for _, t in { 6.6, 7.6 } do
		At(S5 + t, function()
			Kit.Play("BigStep", { Vol = 1 })
			Kit.Shake(0.55)
			if self.Rex then
				Kit.Burst("Dust", self.Rex.CF.Position - V(0, self.Rex.Hip, 0), 6)
			end
		end)
	end
	At(S5 + 7.3, function()
		Kit.Play("Roar", { Vol = 1.2 })
		Kit.Shake(0.9)
	end)
	At(S5 + 9.05, function()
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
	At(S5 + 12.2, function()
		Kit.Play("Thud", { Vol = 0.9 })
		Kit.Burst("Dust", self.Actor.CF.Position - V(0, self.Actor.HipOffset, 0), 5)
	end)
	for _, t in { 14.8, 15.9 } do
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
	end)
	play(S6 + 0.2, "Compy1", { Vol = 0.7 })
	for i = 0, 6 do
		At(S6 + 0.3 + i * 0.34, function()
			local pts = self.Gate.ChewPoints
			local p = pts[(i % 2) + 1]
			Kit.Burst("Sparks", p, 7)
			if i % 2 == 0 then
				Kit.Play("Zap1", { Vol = 0.35, Pitch = 1.4 })
			end
		end)
	end
	play(S6 + 2.8, "ElecDown", { Vol = 0.9 })
	play(S6 + 3.6, "Zap2", { Vol = 0.6 })
	play(S6 + 4.4, "Zap1", { Vol = 0.6 })
	play(S6 + 5.9, "Compy2", { Vol = 0.9 })
	play(S6 + 6.4, "Compy1", { Pitch = 1.3, Vol = 0.7 })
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
	local function knob(): Vector3
		return if self.Lab then self.Lab:KnobPosition() else L(7, 4.4, 4)
	end
	local rex = self.Rex
	local function rexHead(): Vector3
		return if rex then rex:Snout(0.2) else V(0, 45, 925)
	end
	local lead = self.Raptors[1]
	local function leadHead(): Vector3
		return if lead then lead:Snout(0.1) else V(-30, 28, 918)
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
	-- S3
	shot(S3, S3 + 3.6, V(4.5, 27.5, 924), V(4, 28, 926), V(0, 31, 940), V(0.5, 28.5, 937), 55, 52)
	shot(S3 + 3.6, S3 + 9, V(-2.5, 27.5, 931), V(-24, 47, 946), function(T)
		return actorHead():Lerp(V(-10, 25, 906), ease(T, S3 + 3.8, S3 + 8.6))
	end, nil, 60, 66, 4)
	shot(S3 + 9, S3 + 12, V(-1.5, 27.6, 902.5), V(-2.5, 27.4, 903.5), function()
		return actorHead()
	end, nil, 46, 44, 4)
	shot(S3 + 12, S3 + 14.6, V(-4.2, 27.8, 911.6), V(-5, 27.6, 911.2), V(-30, 26, 912), V(-30, 27, 914), 44, 40)
	shot(S3 + 14.6, S3 + 16.4, V(-21.5, 25.8, 915.5), V(-22.5, 25.6, 915), function()
		return leadHead()
	end, nil, 40, 36, 6)
	shot(S3 + 16.4, S3 + 18.4, V(-12.6, 27.5, 911.6), V(-12, 27.4, 911.2), function()
		return actorHead()
	end, nil, 40, 36, 8)
	shot(S3 + 18.4, S3 + 20.3, V(5.5, 27.2, 937.5), V(5, 27.6, 937), function()
		return actorHead()
	end, nil, 62, 60, 5)
	shot(S3 + 20.3, S4, V(-7, 32, 925), V(-6, 32.5, 927), V(0, 32, 941), V(0, 33, 941), 60, 58)
	-- S4
	shot(S4, S4 + 3.2, L(-3.2, 3.2, -9.5), L(-2.8, 3.4, -8.8), L(0, 4.5, 10), L(0.4, 3.2, 4), 56, 54)
	shot(S4 + 3.2, S4 + 6.6, L(3.4, 5.4, -4.8), L(2.8, 5.2, -3.2), L(0, 8.6, 18), L(0, 8.4, 18), 50, 46)
	shot(S4 + 6.6, S4 + 8.2, L(0.25, 4.9, 6.6), L(0.3, 4.8, 5.2), function()
		return actorHead()
	end, nil, 38, 34, 8)
	shot(S4 + 8.2, S4 + 9.6, L(-15.5, 6.6, -3.5), L(-14.5, 6.4, -3), L(0, 8.6, 9), L(0, 8, 8), 60, 60)
	shot(S4 + 9.6, S4 + 11.2, L(1.6, 1.4, -8.2), L(1.4, 1.6, -7.4), function()
		return rexHead()
	end, nil, 58, 56, 5)
	shot(S4 + 11.2, S5, L(-17, 6, 1.5), L(-16, 6.4, 3), L(0, 6.5, 6), L(0, 9, 16), 58, 58)
	-- S5
	shot(S5, S5 + 2.4, V(-42, 34, 925), V(-40, 33, 921), V(0, 37, 930), V(0, 40, 922), 60, 58)
	shot(S5 + 2.4, S5 + 4, V(15, 25.5, 910), V(15.5, 25.8, 908.5), function()
		return rexHead()
	end, nil, 56, 54, 5)
	shot(S5 + 4, S5 + 6.4, V(30, 28.5, 925), V(31, 28.8, 923), function()
		return a.CF.Position
	end, nil, 55, 52, 4)
	shot(S5 + 6.4, S5 + 8.8, V(25.5, 24.6, 900.5), V(26.2, 24.8, 899.5), function()
		return rexHead()
	end, nil, 58, 56, 4)
	shot(S5 + 8.8, S5 + 10.2, V(13, 30, 893), V(12, 31, 892), function()
		return a.CF.Position + V(0, 1, 0)
	end, nil, 52, 50, 5)
	table.insert(shots, {
		T0 = S5 + 10.2,
		T1 = S5 + 11.6,
		Smooth = 6,
		Fn = function(T: number)
			local cf = a.CF
			local k = ease(T, S5 + 10.2, S5 + 11.6)
			local pos = (cf * CFrame.new(2.4, -0.2 + k * 1.2, -2.6 + k * 0.4)).Position
			local look = (cf * CFrame.new(0.9, -0.7, 0)).Position:Lerp(a:Hand("Right"), ease(T, S5 + 10.9, S5 + 11.4))
			return pos, look, 38
		end,
	})
	shot(S5 + 11.6, S5 + 13, V(-4, 30, 894), V(-6, 30.5, 893), function()
		return rexHead():Lerp(a.CF.Position, ease(Kit.T, S5 + 11.9, S5 + 12.6))
	end, nil, 60, 60, 4)
	shot(S5 + 13, S5 + 16, V(24, 29, 912), V(22, 29.5, 918), function()
		return a.CF.Position
	end, nil, 56, 54, 4)
	shot(S5 + 16, S6, V(3.2, 28.4, 925.5), V(2.6, 28.6, 927.6), V(0, 35.5, 942), V(0, 35, 942), 54, 52)
	-- S6
	shot(S6, S6 + 2.6, V(-12.8, 26.2, 933.5), V(-13.2, 26, 934.2), V(-16.8, 24.8, 939.4), V(-16.8, 24.8, 939.6), 40, 38)
	shot(S6 + 2.6, S6 + 5.4, V(7.5, 27.8, 921.5), V(6.8, 28, 922.5), V(0, 35, 942), V(0, 35.5, 942), 52, 50)
	shot(S6 + 5.4, S6 + 7.4, V(-11.5, 26.2, 931), V(-12, 26.4, 931.5), V(-17, 25, 938.5), V(-20, 25, 934), 46, 48)
	shot(S6 + 7.4, S6 + 10.6, V(2.6, 29.4, 921.5), V(2.1, 29.8, 919.5), V(0, 36, 942), V(0, 36, 942), 56, 58)
	shot(S6 + 10.6, S6 + 13.4, V(-16, 33, 916), V(-15, 33.5, 915), V(3.5, 36, 940), V(5, 33, 938), 58, 56)
	shot(S6 + 13.4, S7, V(6.5, 27.6, 930.5), V(6.8, 27.8, 929.8), V(-1, 30, 938.5), V(-1, 30, 938.5), 50, 48)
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

-- Per-frame motion ---------------------------------------------------------------------------------------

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

-- move a dino toward a point at `speed`, turning as it goes; returns the distance left
local function chase(p: any, target: Vector3, speed: number, dt: number, stopAt: number?): number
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
	p.CF = p:Stand(V(new.X, outGround(new.X, new.Z), new.Z), p.Yaw)
	p.Gait = if go > 0.001 then math.clamp(speed / (p.Hip * 3), 0.6, 1.3) else 0
	return dist
end

local function place(p: any, x: number, z: number, yaw: number)
	p.Yaw = yaw
	p.CF = p:Stand(V(x, outGround(x, z), z), yaw)
end

-- where the actor hangs when held in the rex's mouth by the front of the coat (facing the rex)
function Director._held(self: Director): CFrame
	local bite = self.Rex:Bite()
	local fwd = bite.LookVector
	local flat = V(fwd.X, 0, fwd.Z)
	flat = if flat.Magnitude > 0.05 then flat.Unit else V(0, 0, -1)
	local pos = bite.Position + flat * 0.9 - V(0, 1.0, 0)
	local sway = math.sin(os.clock() * 2.3) * 0.12
	return CFrame.lookAt(pos, pos - flat) * CFrame.Angles(0.15 + sway, 0, sway * 0.5)
end

local function stepPuppet(p: any, dt: number)
	if p.Visible or p._wasVisible then
		p:Step(dt)
	end
	p._wasVisible = p.Visible
end

function Director.Update(self: Director, T: number, dt: number)
	local a = self.Actor
	self.Overlay:SetDark(0)
	self.Held = nil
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
	-- dinos first, so a held scientist uses this frame's jaw position
	if self.Rex then
		stepPuppet(self.Rex, dt)
	end
	for _, list in { self.Raptors, self.Compies } do
		for _, p in list do
			stepPuppet(p, dt)
		end
	end
	if self.Held and self.Rex then
		local held = self:_held()
		local k = range(T, self.Held, self.Held + 0.15)
		a.CF = if k < 1 then a.CF:Lerp(held, k) else held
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

-- S1: walk in, pull the lever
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

-- S2: power up, portal, step through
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

-- S3: the outpost, 66 million years ago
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
	-- raptors: feeding, notice, roar, charge
	local spots = { { -30, 918, 0.4 }, { -34, 905, -1.9 }, { -39, 913, 2.6 } }
	for i, p in self.Raptors do
		p.Visible = true
		p.Clip = PLANE_OUT
		local spot = spots[i]
		if r < 18.4 then
			if p.Yaw == nil or r < 0.05 then
				place(p, spot[1], spot[2], spot[3])
			end
			local notice = 12.6 + (i - 1) * 0.45
			if r < notice then
				p.Gait = 0
				p.NeckPitch = -0.7 + math.sin(r * 1.3 + i) * 0.05
				p.HeadPitch = -0.2
				p.NeckYaw = math.sin(r * 0.8 + i * 2) * 0.15
				p.Jaw = 0.25 + 0.3 * math.abs(math.sin(r * 6 + i))
			else
				local target = a:Head()
				p:LookAt(target, ease(r, notice, notice + 0.4))
				local dist = chase(p, a.CF.Position, 2.2, dt, 18)
				local _ = dist
				p.Jaw = if r > 15 and r < 16.2 and i == 1 then 1 else 0.35 + 0.15 * math.sin(r * 9)
				if i == 1 and r > 15 and r < 16.2 then
					p.NeckPitch += 0.35
				end
			end
		elseif r < 20.6 or i ~= 1 then
			p:LookAt(a:Head(), 1)
			chase(p, a.CF.Position, 19 - i, dt, 3)
			p.Jaw = 0.5 + 0.4 * math.abs(math.sin(r * 7 + i))
		else
			-- the leader leaps at the portal after the scientist
			local k = range(r, 20.6, 21.1)
			p.Lean = -0.2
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

-- S4: back in the lab, the head
function Director._s4(self: Director, r: number, dt: number)
	local a, lab, portal, rex = self.Actor, self.Lab, self.LabPortal, self.Rex
	local ov = self.Overlay
	for _, p in self.Raptors do
		p.Visible = false
	end
	portal:SetOpen(1)
	portal.Spin = 1
	portal.Flicker = if r > 8.2 and r < 10.5 then 0.6 elseif r > 5.6 then 0.25 else 0.08
	lab.Lever = Lab.LEVER_DOWN
	lab.RingCoils, lab.PylonBands, lab.Power = 6, 4, 1
	lab.LightsDim = 0.5
	lab.LightFlicker = if r > 8.2 and r < 10.4 then 0.9 elseif r > 5.6 then 0.3 else 0.05
	lab.Arcs = if r > 8.2 and r < 9.6 then 0.8 else 0
	if r > 8.2 and r < 10.4 then
		ov:SetDark(if math.random() < 0.35 then 0.25 + math.random() * 0.35 else 0)
		Kit.Rumble = 0.2 * (1 - range(r, 8.2, 10.4)) + 0.05
	elseif r > 5.6 and r < 8.2 then
		Kit.Rumble = 0.06 + range(r, 5.6, 8.2) * 0.12
	end
	a.Clip = PLANE_LAB
	a.Steps = false
	local spot = L(0.6, 0, 1.2)
	-- thrown out of the lab portal
	if r < 1.2 then
		local p0 = L(0, 1.6 + a.HipOffset + 1, 19.5)
		local land = L(0.5, a.HipOffset, 3.2)
		if r < 0.75 then
			local k = r / 0.75
			local pos = p0:Lerp(land, k) + V(0, math.sin(k * math.pi) * 1.4, 0)
			a.CF = CFrame.new(pos) * CFrame.Angles(-k * math.pi * 1.6, 0, 0)
			a:Pose("Tumble", 1, 20)
		else
			local k = range(r, 0.75, 1.2)
			local pos = land:Lerp(spot + V(0, a.HipOffset - 1.1, 0), smooth(k))
			-- finish the forward roll (-1.6 pi -> -2 pi = upright)
			a.CF = CFrame.new(pos) * CFrame.Angles(-math.pi * (1.6 + 0.4 * smooth(k)), 0, 0)
			a:Pose("Tumble", 0, 6)
			a:Pose("Kneel", 1, 6)
		end
		a.Move = "Fall"
		self.aYaw = 0
	elseif r < 8.25 then
		local lift = -1.1 * (1 - ease(r, 3, 3.7))
		local yaw = if r > 3.6 then math.pi else 0
		self:_hold(V(spot.X, labGround(spot.X, spot.Z), spot.Z), yaw, dt, 2.2, lift)
		a:Pose("Kneel", if r < 3.1 then 1 else 0, 3)
		a:Pose("Pant", if r > 2.9 and r < 4.6 then 0.6 else 0, 3)
		a:Pose("Look", if r > 6.6 then 0.35 else 0, 2)
	elseif r < 11.35 then
		-- falls back and scrambles away from the head
		a:Pose("Look", 0, 8)
		a:Pose("Recoil", if r < 8.8 then 1 else 0, 10)
		a:Pose("CrawlBack", if r > 8.6 then 1 else 0, 6)
		local k = ease(r, 8.6, 11.2)
		local pos = spot:Lerp(L(0.8, 0, -3), k)
		local sit = ease(r, 8.3, 8.8)
		a.CF = CFrame.new(V(pos.X, labGround(pos.X, pos.Z) + a.HipOffset - sit * 1.9, pos.Z))
			* CFrame.fromEulerAnglesYXZ(sit * math.rad(32), math.pi, 0)
		a.Move = "Idle"
	else
		-- snatched by the coat and dragged back through the portal
		a:Pose("CrawlBack", 0, 10)
		a:Pose("Recoil", 0, 10)
		a:Pose("Dangle", 1, 8)
		self.Held = S4 + 11.35
		a.Move = "Fall"
	end
	-- the rex: hidden until the boom, then head out of the portal
	if rex then
		rex.Visible = r >= 8.18 and r < 13.4
		rex.Clip = PLANE_LAB
		rex.Lean = 0
		rex.Gait = 0
		rex.TailSway = 0
		local z: number
		if r < 8.2 then
			z = 60
		elseif r < 8.45 then
			z = 52 + (34.2 - 52) * Kit.Out(range(r, 8.2, 8.45))
		elseif r < 10.2 then
			z = 34.2 + (35.3 - 34.2) * ease(r, 8.45, 8.8)
		elseif r < 11.2 then
			z = 35.3 + (33.6 - 35.3) * ease(r, 10.2, 11.2)
		elseif r < 11.45 then
			z = 33.6 + (28.6 - 33.6) * Kit.Out(range(r, 11.2, 11.38))
		else
			z = 28.6 + (66 - 28.6) * Kit.In(range(r, 11.6, 13.1))
		end
		rex.CF = CFrame.new(L(0, 0.1, z))
		local shake = math.exp(-math.max(r - 8.5, 0) * 1.4) * math.sin(r * 55) * 0.12
		if r < 10.2 then
			rex.NeckPitch = 0.12 + shake
			rex.NeckYaw = shake * 0.8
			rex.HeadPitch = 0.1
			rex.HeadYaw = 0
			rex.Jaw = if r < 8.35 then 0.2 else 1.1 - ease(r, 9.4, 10.2) * 0.6
		elseif r < 11.2 then
			rex:LookAt(a:Head(), 0.8)
			rex.Jaw = 0.25 + 0.1 * math.sin(r * 12)
		elseif r < 11.45 then
			rex:LookAt(a:Head(), 1)
			rex.NeckPitch -= 0.15
			rex.Jaw = if r < 11.33 then 1 else 0.15
		else
			rex.NeckPitch = 0.08 + math.sin(r * 30) * 0.05
			rex.NeckYaw = math.sin(r * 18) * 0.12
			rex.HeadPitch, rex.HeadYaw = 0.05, 0
			rex.Jaw = 0.15
		end
	end
end

-- S5: the escape
function Director._s5(self: Director, r: number, dt: number)
	local a, rex, portal = self.Actor, self.Rex, self.GatePortal
	portal:SetOpen(1)
	portal.Flicker = 0.06
	a.Steps = true
	if not rex then
		return
	end
	rex.Visible = true
	rex.Clip = if r < 3 then PLANE_OUT else nil
	rex.TailSway = 1
	local up = math.pi -- facing +Z, toward the gate
	-- rex body
	if r < 4.6 then
		local z = 920 + (904 - 920) * ease(r, 0.4, 2.4)
		rex.Yaw = up
		rex.CF = rex:Stand(V(0, outGround(0, z), z), up)
		rex.Gait = if r > 0.4 and r < 2.4 then 0.6 else 0
		rex.Lean = 0.3 + (0.05 - 0.3) * ease(r, 0.4, 2.4)
		local shake = if r > 2.4 and r < 4.2 then math.sin(r * 14) * 0.45 * (1 - range(r, 3.6, 4.2) * 0.5) else 0
		if r < 4 then
			rex.NeckPitch = -0.25 + (0.35 + 0.25) * ease(r, 0.4, 2.8)
			rex.HeadPitch = 0.3 * (1 - ease(r, 0.4, 2.4))
			rex.NeckYaw = shake
			rex.HeadYaw = shake * 0.6
			rex.Jaw = 0.15
		else
			-- fling: the head swings to its left (world +X), where the scientist lands
			rex.NeckYaw = -0.3 + 0.9 * ease(r, 4, 4.25)
			rex.HeadYaw = 0.2
			rex.Jaw = if r > 4.05 then 0.7 else 0.15
		end
	elseif r < 8.6 then
		-- turns to the scientist and stomps closer, roaring
		local want = flatYaw(a.CF.Position - rex.CF.Position)
		rex.Yaw = Kit.LerpAngle(rex.Yaw, want, math.min(1, dt * 2))
		local stepLen = if r > 6.2 and r < 8.0 then 2.6 * dt else 0
		local p = rex.CF.Position + V(-math.sin(rex.Yaw), 0, -math.cos(rex.Yaw)) * stepLen
		rex.CF = rex:Stand(V(p.X, outGround(p.X, p.Z), p.Z), rex.Yaw)
		rex.Gait = if stepLen > 0 then 0.7 else 0
		rex.Lean = 0.12
		rex:LookAt(a:Head(), 0.9)
		rex.Jaw = if r > 7.3 and r < 8.4 then 1.1 else 0.2
		if r > 7.3 and r < 8.4 then
			rex.NeckPitch += 0.2
			rex.NeckYaw += math.sin(r * 40) * 0.05
		end
	elseif r < 11.6 then
		-- lunge, bite, lift, hold (slow motion from 10.2)
		local reach = ease(r, 8.6, 9.05) * (1 - ease(r, 9.1, 9.9) * 0.6)
		rex.Lean = 0.12 + reach * 0.42
		rex.CF = rex:Stand(V(rex.CF.X, outGround(rex.CF.X, rex.CF.Z), rex.CF.Z), rex.Yaw) - V(0, reach * 2.5, 0)
		if r < 9.05 then
			rex:LookAt(a:Head(), 1)
			rex.Jaw = 1
		else
			rex.NeckPitch = -0.1 + 0.25 * ease(r, 9.1, 9.9) + math.sin(r * 9) * 0.04
			rex.NeckYaw = math.sin(r * 7) * 0.12
			rex.HeadPitch, rex.HeadYaw = 0.1, 0
			rex.Jaw = 0.12
		end
		rex.Gait = 0
	else
		-- shot in the snout: flinch, let go, back off, walk away west
		local flinch = ease(r, 11.6, 11.85) * (1 - ease(r, 12.6, 13.6) * 0.7)
		rex.NeckPitch = 0.1 + flinch * 0.6
		rex.HeadPitch = flinch * 0.3
		rex.NeckYaw = math.sin(r * 20) * 0.25 * flinch
		rex.Jaw = if r < 12.6 then 1.15 else 0.3
		rex.Lean = 0.05
		if r < 13.5 then
			local back = V(-math.sin(rex.Yaw), 0, -math.cos(rex.Yaw)) * -2.2 * dt * ease(r, 11.6, 12)
			local p = rex.CF.Position + back
			rex.CF = rex:Stand(V(p.X, outGround(p.X, p.Z), p.Z), rex.Yaw)
			rex.Gait = 0.4
		else
			chase(rex, V(-85, 23, 868), 9, dt, 0)
			rex.NeckPitch = 0.05
			rex.NeckYaw = 0
		end
	end
	-- the scientist
	if r < 4 then
		a.Clip = PLANE_OUT
		a:Pose("Dangle", 1, 10)
		self.Held = S5 - 1
		a.Move = "Fall"
		self._release = nil
	elseif r < 4.9 then
		-- flung through the air
		a.Clip = nil
		self._release = self._release or a.CF.Position
		local k = range(r, 4, 4.9)
		local land = V(14, 23 + a.HipOffset, 913)
		local pos = self._release:Lerp(land, k) + V(0, math.sin(k * math.pi) * 5, 0)
		a.CF = CFrame.new(pos) * CFrame.fromEulerAnglesYXZ(-k * 4, math.rad(-120), k * 0.8)
		a:Pose("Dangle", 0, 10)
		a:Pose("Fall", 1, 12)
		a.Move = "Fall"
	elseif r < 6.4 then
		-- tumbles and ends on its back, feet toward the rex
		local k = ease(r, 4.9, 5.6)
		local x, z = 14 + 2.5 * k, 913 - 2 * k
		local yaw = flatYaw(rex.CF.Position - V(x, 0, z))
		a.CF = CFrame.new(V(x, outGround(x, z) + 0.7, z)) * CFrame.fromEulerAnglesYXZ(0, yaw, 0) * CFrame.Angles(math.rad(90) - (1 - k) * 3, 0, 0)
		a:Pose("Fall", 0, 10)
		a:Pose("Lie", 1, 8)
		a.Move = "Idle"
		self.aYaw = yaw
	elseif r < 9.05 then
		-- sits up and scrambles backwards away from the rex
		local k = ease(r, 6.4, 8.8)
		local x, z = 16.5 + 4.5 * k, 911 - 5 * k
		local yaw = flatYaw(rex.CF.Position - V(x, 0, z))
		self.aYaw = Kit.LerpAngle(self.aYaw, yaw, math.min(1, dt * 4))
		local sit = ease(r, 6.4, 6.9)
		local gy = outGround(x, z)
		local y = gy + 0.7 * (1 - sit) + (a.HipOffset - 1.9) * sit
		a.CF = CFrame.new(V(x, y, z)) * CFrame.fromEulerAnglesYXZ(math.rad(32) * sit + math.rad(90) * (1 - sit), self.aYaw, 0)
		a:Pose("Lie", 0, 6)
		a:Pose("CrawlBack", 1, 6)
		a.Move = "Idle"
	elseif r < 11.6 then
		-- in the jaws: struggle, then (slow motion) draw and aim
		a:Pose("CrawlBack", 0, 10)
		a:Pose("Dangle", 1, 8)
		self.Held = S5 + 9.05
		a.Move = "Fall"
		if r > 10.2 then
			local holster = a.Model:FindFirstChild("Holster") :: BasePart?
			local arm = a.Model:FindFirstChild("RightUpperArm") :: BasePart?
			local hip = if holster then holster.Position else (a.CF * CFrame.new(1.1, -1.1, -0.2)).Position
			local shoulder = if arm then arm.Position + V(0, 0.4, 0) else (a.CF * CFrame.new(1, 1.5, 0)).Position
			local snout = rex:Snout(0.85)
			local aim = shoulder + (snout - shoulder).Unit * 2.2
			local toAim = ease(r, 10.85, 11.35)
			local target = hip:Lerp(aim, toAim)
			a:IK("Right", target, ease(r, 10.2, 10.45))
			a:Pose("Aim", toAim, 6)
			if r > 10.75 and not self._drawn then
				self._drawn = true
				a:Draw(true)
				Kit.Play("Click", { Vol = 0.8 })
			end
		end
	else
		-- dropped: falls, lands, runs to the gate
		a:Pose("Dangle", 0, 10)
		a:Pose("Aim", 0, 4)
		a:IK("Right", nil, 1 - ease(r, 11.7, 12.1))
		if r < 12.2 then
			self._dropFrom = self._dropFrom or a.CF.Position
			local k = range(r, 11.6, 12.2)
			local from = self._dropFrom
			local gy = outGround(from.X, from.Z)
			local pos = V(from.X, from.Y + (gy + a.HipOffset - from.Y) * k * k, from.Z)
			a.CF = CFrame.new(pos) * CFrame.fromEulerAnglesYXZ(0, flatYaw(rex.CF.Position - pos), 0)
			a:Pose("Fall", 1, 10)
			a.Move = "Fall"
			self.aYaw = flatYaw(rex.CF.Position - pos)
		elseif r < 12.9 then
			local from = self._dropFrom
			self:_hold(V(from.X, outGround(from.X, from.Z), from.Z), nil, dt, 6, -1.1 * (1 - ease(r, 12.5, 12.9)))
			a:Pose("Fall", 0, 10)
			a:Pose("Kneel", if r < 12.6 then 1 else 0, 6)
		else
			if not self.Escape then
				local from = self._dropFrom
				self.Escape = Kit.Path({ V(from.X, 0, from.Z), V(8, 0, 922), V(2, 0, 931.5), V(0.5, 0, 934.8) }, 15, S5 + 12.9)
			end
			a:Pose("Kneel", 0, 6)
			local done = self:_follow(self.Escape, S5 + r, dt, "Run", outGround)
			if done then
				local yaw = if r < 16.2 then flatYaw(rex.CF.Position - a.CF.Position) else math.pi
				self:_hold(V(0.5, outGround(0.5, 934.8), 934.8), yaw, dt, 3)
				a:Pose("Pant", if r < 16.4 then 0.8 else 0, 3)
			end
			if r > 16.2 and a.GunWeld and a.GunWeld.Part0 and a.GunWeld.Part0.Name == "RightHand" then
				a:Draw(false)
			end
		end
	end
end

-- S6: the malfunction
function Director._s6(self: Director, r: number, dt: number)
	local a, portal, gate = self.Actor, self.GatePortal, self.Gate
	a.Clip = nil
	a.Steps = false
	a:IK("Right", nil, 0)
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
	a:Pose("Look", if r > 2.6 and r < 5.4 then 0.45 else 0, 2)
	a:Pose("Recoil", if r > 3.2 and r < 4.6 then 0.6 else 0, 4)
	a:Pose("Shield", if (r > 9.75 and r < 10.9) or (r > 11.7 and r < 12.9) then 1 else 0, 9)
	a:Pose("Kneel", if r > 13.6 then 1 else 0, 2.5)
	-- compies: chew the cables, notice, run off
	local spots = { { -16.2, 938.2, 1 }, { -18.3, 938.5, 1 }, { 16.3, 938.2, 2 } }
	local exits = { V(-36, 23, 922), V(-33, 23, 956), V(36, 23, 924) }
	for i, p in self.Compies do
		local s = spots[i]
		p.Visible = r < 9.5
		if r < 6.3 then
			local chew = gate.ChewPoints[s[3]]
			if p.Yaw == nil or r < 0.05 then
				place(p, s[1], s[2], flatYaw(chew - V(s[1], 0, s[2])))
			end
			p.Gait = 0
			if r < 5.4 + i * 0.15 then
				p.NeckPitch = -0.8 + math.sin(r * 9 + i) * 0.05
				p.HeadPitch = -0.3
				p.NeckYaw = math.sin(r * 5 + i) * 0.1
				p.Jaw = 0.55 * math.abs(math.sin(r * 13 + i))
			else
				p:LookAt(a:Head(), 1)
				p.Jaw = 0.4
			end
		else
			p:LookAt(exits[i] + V(0, 1, 0), 0.4)
			chase(p, exits[i], 14, dt, 0)
			p.Jaw = 0.3
		end
	end
end

-- S7: alone at the broken gate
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
