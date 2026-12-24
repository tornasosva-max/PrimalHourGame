-- Knock (v166): the ONE place where a hit pushes your character. Dinos used to fling you: every bite, burn
-- tick and special move set your speed on its own (up to 95 sideways / 95 up), on top of each other, and
-- in a car it set the whole car's speed. Now:
--  * in a seat nothing pushes you (the car has its own small shove, VehicleController)
--  * a bite is a short nudge, a special move is a stumble with a little hop: both keep you in the fight
--  * after a push you can't be pushed again for a moment (no juggling)
--  * slow steady pulls (vortexes) still work, they are weak and never lift you

local Players = game:GetService("Players")

local Knock = {}

local MAX_SIDE = 30 -- studs a second
local MAX_UP = 24 -- (a normal jump is 50)
local REST = 1.4 -- seconds before a big push can hit again
local REST_BITE = 0.9

local nextBig = 0
local nextBite = 0

-- your own root, when it can be pushed right now
local SURVIVAL = require(game:GetService("ReplicatedStorage").Shared.Modules.Place).IsSurvival
local function body(): BasePart?
	if SURVIVAL then
		return nil -- (v176: in a run a hit never moves you, or you could not fight back with an axe)
	end
	local c = Players.LocalPlayer.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or not root or hum.Health <= 0 or hum.Sit or hum.SeatPart or root.Anchored then
		return nil
	end
	if (c :: Model):GetAttribute("Downed") or (c :: Model):GetAttribute("Gliding") then
		return nil
	end
	return root
end

-- a dino's special move (the server sends the speed it would like)
function Knock.Special(velocity: Vector3)
	local root = body()
	if not root then
		return
	end
	local side = Vector3.new(velocity.X, 0, velocity.Z)
	local now = os.clock()
	if side.Magnitude <= 20 and velocity.Y <= 8 then
		-- a steady pull: lean on them, don't lift
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(side.X, v.Y, side.Z)
		return
	end
	if now < nextBig then
		return
	end
	nextBig = now + REST
	nextBite = now + REST_BITE
	local push = side * 0.45
	if push.Magnitude > MAX_SIDE then
		push = push.Unit * MAX_SIDE
	end
	local v = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(push.X, math.max(math.min(v.Y, 0), math.min(velocity.Y * 0.4, MAX_UP)), push.Z)
end

-- a normal bite: a nudge away from the dino, no lift
function Knock.Bite(from: Vector3, damage: number, size: number)
	local root = body()
	local now = os.clock()
	if not root or damage < 4 or now < nextBite then
		return -- (burning and other small ticks never push)
	end
	nextBite = now + REST_BITE
	local away = Vector3.new(root.Position.X - from.X, 0, root.Position.Z - from.Z)
	if away.Magnitude < 0.1 then
		return
	end
	local v = root.AssemblyLinearVelocity
	local push = away.Unit * math.clamp(8 + damage * 0.15 + size * 0.4, 9, 20)
	root.AssemblyLinearVelocity = Vector3.new(push.X, v.Y, push.Z)
end

return Knock
