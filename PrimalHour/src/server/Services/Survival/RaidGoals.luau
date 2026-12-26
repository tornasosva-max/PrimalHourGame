-- Survival/RaidGoals (v180): what you have to do in each raid. Six buildings, six different jobs:
--   Nest      LOST HOTEL      a key is hidden in a cupboard on every floor. Search them, it opens the way up
--   Plane     AIR HANGAR      carry fuel drums to the plane, then guard it while the engines start: they blast the vault open
--   Temple    OLD TEMPLE      light the fire bowls. They must all burn at once, and the pack blows them out
--   Tower     RADIO STATION   turn on the power, go up on the roof and stay in the ring while the signal is sent
--   Crystals  AMBER FACTORY   smash the giant amber. The pack keeps coming until the last one is broken
--   Lab       DINO LAB        flip the switches in both wings. Then what is in the big tank gets out: beat it
-- Survival/Raids runs the raid (who is there, the pack, the chest, the 20 minutes); it hands every goal the same kit:
--   Kit.Send(r, room)   the next group of the pack out of the doors of that room      Kit.Living(r)
--   Kit.Open(r, gate)   slides a gate up        Kit.Goal(r, icon, text, n, of)   the line on everybody's screen
--   Kit.Say(r, kind, data)   an event for all clients
-- A goal: Begin(r) builds its things (again after 20 minutes); Step(r, here, t, dt) twice a second -> true when it is done;
-- Pause(r) when everybody has left (what was half done starts over).

local ServerStorage = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config.Survival)
local RunHalls: any -- (built things; ServerStorage.Build)

local Goals: { [string]: any } = {}
local Kit: any
local G = Config.RaidGoals
local rng = Random.new()

function Goals.Setup(kit: any)
	Kit = kit
	RunHalls = require(ServerStorage.Build.Run.RunHalls)
end

local function prompt(parent: Instance, action: string, object: string, hold: number, done: (Player) -> ()): ProximityPrompt
	local q = Instance.new("ProximityPrompt")
	q.ActionText, q.ObjectText, q.HoldDuration = action, object, hold
	q.MaxActivationDistance = 9
	q.RequiresLineOfSight = false
	q.Parent = parent
	require(script.Parent.Press).On(q, done)
	return q
end

-- a picture over a thing you need, seen through walls
local function mark(part: BasePart, icon: string, up: number?): BillboardGui
	local b = Instance.new("BillboardGui")
	b.Name = "GoalMark"
	b.Size = UDim2.fromOffset(34, 34)
	b.StudsOffsetWorldSpace = Vector3.new(0, up or 3, 0)
	b.AlwaysOnTop = true
	b.MaxDistance = 110
	b.LightInfluence = 0
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.TextScaled = true
	l.Text = icon
	l.Parent = b
	b.Parent = part
	return b
end

-- keep the pack coming: a new group as soon as few are left
local function feed(r: any, here: { Player }, t: number, room: number, gap: number)
	local most = 1 + math.ceil(#here * 0.8) + (r.Level - 1)
	if t > r.NextAt and Kit.Living(r) <= most then
		Kit.Send(r, room)
		r.NextAt = t + gap
	end
end

-- the room most of them are in
local function roomOf(r: any, here: { Player }): number
	local count, best, most = {}, 1, 0
	for _, p in here do
		local root = Kit.Run.Root(p)
		local n = root and r.Fort.RoomAt(root.Position) or 0
		if n > 0 then
			count[n] = (count[n] or 0) + 1
			if count[n] > most then
				best, most = n, count[n]
			end
		end
	end
	return best
end

-- LOST HOTEL --------------------------------------------------------------------------------------------------------------

Goals.Nest = {
	Begin = function(r)
		r.Phase = 1
		r.Search = {}
		for floor, spots in r.Info.Spots.Search do
			local list = { Tried = 0 }
			r.Search[floor] = list
			for _, cf in spots do
				local m = RunHalls.Cupboard(r.Things, cf)
				local icon = mark(m.PrimaryPart, "\u{2753}")
				local q
				q = prompt(m.PrimaryPart, "SEARCH", "Cupboard", 1.1, function(player)
					if r.State ~= "Fight" or r.Phase ~= floor or not q.Enabled then
						return
					end
					q.Enabled = false
					icon:Destroy()
					list.Tried += 1
					local drawer = m:FindFirstChild("Drawer") :: BasePart?
					if drawer then
						drawer.CFrame *= CFrame.new(0, 0, -1.1)
					end
					-- (never the first one you try, always there in the end)
					local found = list.Tried > 1 and rng:NextNumber() < (list.Tried - 1) / (#spots - 1)
					Kit.Say(r, "RaidSearch", { Pos = cf.Position, Found = found, By = player.UserId })
					if found then
						list.Found = true
					elseif rng:NextNumber() < 0.35 then
						Kit.Run.Drop(if rng:NextNumber() < 0.5 then "Scrap" else "CookedS", (cf * CFrame.new(0, 2, -2.5)).Position, 1)
					end
				end)
				table.insert(list, { Prompt = q, Icon = icon })
				q.Enabled, icon.Enabled = floor == 1, floor == 1
			end
		end
	end,
	Step = function(r, here, t)
		local floor = r.Phase
		Kit.Goal(r, "\u{1F511}", `Find the key! Floor {floor}`, floor - 1, 3)
		-- (the next floor sleeps until somebody is up there)
		if roomOf(r, here) == floor or Kit.Living(r) > 0 then
			feed(r, here, t, floor, if r.Sent[floor] and r.Sent[floor] >= 2 then 13 else 6)
		end
		if r.Search[floor].Found then
			for _, e in r.Search[floor] do
				if type(e) == "table" then
					e.Prompt.Enabled = false
					e.Icon:Destroy()
				end
			end
			if floor == 3 then
				return true
			end
			Kit.Open(r, floor + 1)
			r.Phase += 1
			r.NextAt = t + 1
			for _, e in r.Search[r.Phase] do
				if type(e) == "table" then
					e.Prompt.Enabled, e.Icon.Enabled = true, true
				end
			end
			Kit.Run.Drop("CookedS", r.Info.Rest[floor].Position, 1)
		end
		return false
	end,
	Pause = function() end,
}

-- AIR HANGAR --------------------------------------------------------------------------------------------------------------

local function dropDrum(r: any, player: Player)
	local e = r.Carry[player]
	r.Carry[player] = nil
	player:SetAttribute("RaidDrum", nil)
	if e then
		e.Held:Destroy()
	end
	return e
end

Goals.Plane = {
	Begin = function(r)
		r.Phase, r.Full, r.Charge = 1, 0, 0
		r.Carry = {}
		r.Drums = {}
		for i, cf in r.Info.Spots.Fuel do
			if i > G.Drums then
				break
			end
			local m = RunHalls.Drum(r.Things, cf)
			local d = { Model = m, Home = cf, Icon = mark(m.PrimaryPart, "\u{26FD}") }
			d.Prompt = prompt(m.PrimaryPart, "TAKE", "Fuel", 0.3, function(player)
				local c = player.Character
				local root = Kit.Run.Root(player)
				if r.State ~= "Fight" or r.Carry[player] or d.Gone or not c or not root then
					return
				end
				d.Gone = true
				-- on your back it goes
				local held = m:Clone()
				for _, p in held:GetDescendants() do
					if p:IsA("ProximityPrompt") or p:IsA("BillboardGui") then
						p:Destroy()
					elseif p:IsA("BasePart") then
						p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, false, true
					end
				end
				held:PivotTo(root.CFrame * CFrame.new(0, 0.6, 1.9))
				for _, p in held:GetDescendants() do
					if p:IsA("BasePart") then
						local w = Instance.new("WeldConstraint")
						w.Part0, w.Part1 = root, p
						w.Parent = p
					end
				end
				held.Parent = c
				r.Carry[player] = { Drum = d, Held = held }
				player:SetAttribute("RaidDrum", true)
				m.Parent = nil
				Kit.Say(r, "RaidTake", { Pos = root.Position, By = player.UserId })
			end)
			r.Drums[i] = d
		end
		local tank = r.Info.Spots.Tank :: BasePart
		r.TankIcon = mark(tank, "\u{2708}\u{FE0F}", 5)
		r.TankIcon.MaxDistance = 160
		r.Pump = prompt(tank, "FILL UP", "The plane", 0.8, function(player)
			if r.State == "Fight" and r.Phase == 1 and dropDrum(r, player) then
				r.Full += 1
				Kit.Say(r, "RaidFill", { Pos = tank.Position, N = r.Full })
			end
		end)
	end,
	Step = function(r, here, t, dt)
		for player, e in r.Carry do -- (down, gone or run away: the drum stands where it was)
			local root = player.Parent and Kit.Run.Root(player)
			if not root or not table.find(here, player) or not e.Held.Parent then
				dropDrum(r, player)
				e.Drum.Gone = nil
				e.Drum.Model.Parent = r.Things
			end
		end
		if r.Phase == 1 then
			Kit.Goal(r, "\u{26FD}", "Bring fuel to the plane!", r.Full, G.Drums)
			feed(r, here, t, 1, 8)
			if r.Full >= G.Drums then
				r.Phase, r.NextAt = 2, t + 2
				r.Pump.Enabled = false
				for _, hub in r.Info.Spots.Engines do
					hub.Material, hub.Color = Enum.Material.Neon, Color3.fromRGB(255, 170, 60)
				end
				Kit.Say(r, "RaidPhase", { Text = "GUARD THE PLANE!", Sub = "The engines are starting!", Pos = r.Info.CFrame.Position })
			end
			return false
		end
		local close = 0
		for _, p in here do
			local root = Kit.Run.Root(p)
			if root and ((root.Position - (r.Info.CFrame * Vector3.new(0, 0, -4))) * Vector3.new(1, 0, 1)).Magnitude < 28 then
				close += 1
			end
		end
		r.Charge = math.clamp(r.Charge + (if close > 0 then dt / G.Engine else -dt / 40), 0, 1)
		Kit.Goal(r, "\u{2708}\u{FE0F}", if close > 0 then "Guard the plane!" else "Go back to the plane!", math.floor(r.Charge * 100), 100)
		feed(r, here, t, 1, 5)
		if r.Charge >= 1 then
			Kit.Say(r, "RaidBlast", { Pos = (r.Info.Chest * CFrame.new(0, 4, -6)).Position })
			return true
		end
		return false
	end,
	Pause = function(r)
		for player, e in r.Carry do
			dropDrum(r, player)
			e.Drum.Gone = nil
			e.Drum.Model.Parent = r.Things
		end
		r.Charge = 0
	end,
	Stop = function(r)
		for _, hub in r.Info.Spots.Engines do
			hub.Material, hub.Color = Enum.Material.Metal, Color3.fromRGB(24, 22, 40)
		end
		r.TankIcon:Destroy()
		r.Pump:Destroy()
	end,
}

-- OLD TEMPLE --------------------------------------------------------------------------------------------------------------

local function burn(f: any, on: boolean)
	f.Lit = on
	for _, p in f.Core.Parent:GetChildren() do
		if p:IsA("BasePart") and (p.Name == "Fire" or p.Name == "Glow") then
			p.Transparency = if on then 0.45 else 1
			for _, e in p:GetChildren() do
				if e:IsA("ParticleEmitter") or e:IsA("Light") then
					(e :: any).Enabled = on
				end
			end
		end
	end
	if f.Icon then
		f.Icon.Enabled, f.Prompt.Enabled = not on, not on
	end
end

Goals.Temple = {
	Begin = function(r)
		r.Phase = 1
		r.Fires = {}
		local need = math.clamp(G.Fires + math.floor((#Kit.Near(r) - 1) * 0.7), G.Fires, #r.Info.Spots.Fires)
		local order = { 1, 4, 5, 2, 6, 3 } -- (on every step one, whatever the number)
		for k, i in order do
			local s = r.Info.Spots.Fires[i]
			local f: any = { Core = s.Core, Pos = s.CFrame.Position, Until = 0 }
			if not f.Core:FindFirstChildWhichIsA("Light") then
				local l = Instance.new("PointLight")
				l.Color, l.Range, l.Brightness = Color3.fromRGB(255, 150, 60), 24, 1.2
				l.Parent = f.Core
			end
			if k <= need then
				f.Icon = mark(f.Core, "\u{1F525}")
				f.Prompt = prompt(f.Core, "LIGHT", "Fire bowl", 0.9, function()
					if r.State == "Fight" and not f.Lit then
						f.Until = os.clock() + G.FireTime
						burn(f, true)
						Kit.Say(r, "RaidFire", { Pos = f.Pos })
					end
				end)
				burn(f, false)
				table.insert(r.Fires, f)
			else
				burn(f, true)
			end
		end
	end,
	Step = function(r, here, t)
		local lit = 0
		for _, f in r.Fires do
			if f.Lit then
				local out = t > f.Until
				for _, m in r.Mobs do -- (they hate it: standing next to it they blow it out)
					if m.Parent and (m:GetAttribute("Health") or 0) > 0 and (m:GetPivot().Position - f.Pos).Magnitude < 8 and rng:NextNumber() < 0.16 then
						out = true
					end
				end
				if out then
					burn(f, false)
					Kit.Say(r, "RaidFireOut", { Pos = f.Pos })
				else
					lit += 1
				end
			end
		end
		Kit.Goal(r, "\u{1F525}", "Light all the fires!", lit, #r.Fires)
		feed(r, here, t, roomOf(r, here), 7)
		return lit >= #r.Fires
	end,
	Pause = function(r)
		for _, f in r.Fires do
			burn(f, false)
		end
	end,
	Stop = function(r)
		for _, f in r.Fires do
			f.Icon:Destroy()
			f.Prompt:Destroy()
			f.Icon = nil
			burn(f, true)
		end
	end,
}

-- switches (the radio station and the lab) ------------------------------------------------------------------------------------

local function switches(r: any, spots: { CFrame }, pulled: (number) -> ())
	r.On = 0
	for i, cf in spots do
		local m = RunHalls.Switch(r.Things, cf)
		local icon = mark(m.PrimaryPart, "\u{26A1}")
		local q
		q = prompt(m.PrimaryPart, "PULL", "Power", 0.7, function()
			if r.State ~= "Fight" or not q.Enabled then
				return
			end
			q.Enabled = false
			icon:Destroy()
			r.On += 1
			RunHalls.SetSwitch(m, true, cf)
			Kit.Say(r, "RaidSwitch", { Pos = cf.Position, N = r.On })
			pulled(i)
		end)
	end
end

-- RADIO STATION -----------------------------------------------------------------------------------------------------------

Goals.Tower = {
	Begin = function(r)
		r.Phase, r.Charge = 1, 0
		switches(r, r.Info.Spots.Switches, function() end)
	end,
	Step = function(r, here, t, dt)
		if r.Phase == 1 then
			local all = #r.Info.Spots.Switches
			Kit.Goal(r, "\u{26A1}", "Turn on the power!", r.On, all)
			feed(r, here, t, 1, 8)
			if r.On >= all then
				r.Phase, r.NextAt = 2, t + 3
				Kit.Open(r, "Up")
				Kit.Say(r, "RaidPhase", { Text = "GO UP ON THE ROOF!", Sub = "Stand in the yellow ring!", Pos = r.Info.CFrame.Position })
			end
			return false
		end
		local mast, inside, foes = r.Info.Spots.Mast.Position, 0, 0
		for _, p in here do
			local root = Kit.Run.Root(p)
			local off = root and root.Position - mast
			if off and (off * Vector3.new(1, 0, 1)).Magnitude < 13.6 and off.Y > -1.5 and off.Y < 12 then
				inside += 1
			end
		end
		local was = r.Charge
		r.Charge = math.clamp(r.Charge + (if inside > 0 then dt / G.Signal * (1 + 0.15 * (inside - 1)) else -dt / 50), 0, 1)
		if (r.Charge > was) ~= r.Shining then
			r.Shining = r.Charge > was
			for _, m in r.Info.Spots.Ring do
				m.Color = if r.Shining then Color3.fromRGB(80, 230, 110) else Color3.fromRGB(255, 206, 70)
			end
		end
		Kit.Goal(r, "\u{1F4E1}", if inside > 0 then "Sending the signal!" else "Stand in the ring!", math.floor(r.Charge * 100), 100)
		if roomOf(r, here) == 2 or r.Charge > 0 then
			feed(r, here, t, 2, 5)
		else
			feed(r, here, t, 1, 14)
		end
		return r.Charge >= 1
	end,
	Pause = function(r)
		r.Charge = 0
	end,
	Stop = function(r)
		r.Shining = nil
		for _, m in r.Info.Spots.Ring do
			m.Color = Color3.fromRGB(255, 206, 70)
		end
	end,
}

-- AMBER FACTORY -----------------------------------------------------------------------------------------------------------

Goals.Crystals = {
	Begin = function(r)
		r.Phase = 1
		r.Big = {}
		local players = #Kit.Near(r)
		local spots = r.Info.Spots.Crystals
		local order = { 1, 5, 2, 4, 3, 6 }
		for k = 1, math.clamp(G.Crystals + players - 1, G.Crystals, #spots) do
			local cf = spots[order[k]]
			local m = RunHalls.Crystal(r.Things, cf)
			local hp = math.floor(G.CrystalHealth * (1 + 0.2 * (players - 1)) * (1 + 0.3 * (r.Level - 1)))
			m:SetAttribute("Health", hp)
			m:SetAttribute("MaxHealth", hp)
			m:SetAttribute("DisplayName", "Giant Amber")
			m:SetAttribute("Seal", true) -- (Survival/Events: not one of the night's totems)
			mark(m.PrimaryPart, "\u{1F48E}", 6)
			CollectionService:AddTag(m, "Damageable")
			CollectionService:AddTag(m, "RunTotem")
			r.Big[k] = { Model = m, Pos = cf.Position }
		end
	end,
	Step = function(r, here, t)
		local broken = 0
		for _, b in r.Big do
			if not b.Model.Parent or (b.Model:GetAttribute("Health") or 0) <= 0 then
				broken += 1
				if not b.Done then
					b.Done = true
					Kit.Run.Drop("Amber", b.Pos + Vector3.new(0, 3, 0), 1)
					Kit.Say(r, "RaidSmash", { Pos = b.Pos + Vector3.new(0, 3, 0) })
					r.NextAt = math.min(r.NextAt, t + 1) -- (that woke somebody up)
				end
			end
		end
		Kit.Goal(r, "\u{1F48E}", "Smash the giant amber!", broken, #r.Big)
		feed(r, here, t, roomOf(r, here), 6)
		return broken >= #r.Big
	end,
	Pause = function() end,
}

-- DINO LAB ----------------------------------------------------------------------------------------------------------------

Goals.Lab = {
	Begin = function(r)
		r.Phase, r.Beast = 1, nil
		local tank = r.Info.Spots.Tank :: Model
		r.Tank = r.Tank or tank:Clone()
		if not tank.Parent then
			r.Info.Spots.Tank = r.Tank:Clone()
			r.Info.Spots.Tank.Parent = r.Info.Model
		end
		switches(r, r.Info.Spots.Switches, function(i)
			Kit.Send(r, if i % 2 == 1 then 2 else 3) -- (1 and 3 are in the left wing)
		end)
	end,
	Step = function(r, here, t)
		local all = #r.Info.Spots.Switches
		if r.Phase == 1 then
			Kit.Goal(r, "\u{26A1}", "Turn on all the power!", r.On, all)
			feed(r, here, t, math.min(3, roomOf(r, here)), 11)
			if r.On >= all then
				r.Phase, r.NextAt = 2, t + 4
				Kit.Open(r, "Core")
				Kit.Say(r, "RaidPhase", { Text = "THE BIG DOOR IS OPEN!", Sub = "Something is in there...", Pos = r.Info.CFrame.Position })
			end
			return false
		elseif r.Phase == 2 then
			Kit.Goal(r, "\u{1F9EA}", "Go through the big door!", 0, 1)
			if roomOf(r, here) == 4 then
				local tank = r.Info.Spots.Tank :: Model
				Kit.Say(r, "RaidTank", { Pos = tank:GetPivot().Position })
				tank:Destroy()
				local at = r.Info.Spots.Beast
				local m = Kit.Spawn(r, "HuskBrute", at.Position, G.BeastHealth * (1 + 0.45 * (#here - 1)), 1.15)
				if m then
					m:SetAttribute("DisplayName", "Experiment 9")
					r.Beast = m
					r.Phase, r.NextAt = 3, t + 9
					Kit.Say(r, "RaidPhase", { Text = "EXPERIMENT 9 IS FREE!", Sub = "Beat it!", Pos = at.Position })
				end
			end
			return false
		end
		local m = r.Beast
		local hp, max = m and m.Parent and m:GetAttribute("Health") or 0, m and m:GetAttribute("MaxHealth") or 1
		Kit.Goal(r, "\u{1F9EA}", "Beat Experiment 9!", math.floor((1 - math.clamp(hp / max, 0, 1)) * 100), 100)
		if hp <= 0 then
			return true
		end
		feed(r, here, t, 4, 14)
		return false
	end,
	Pause = function(r)
		if r.Phase == 3 then -- (it is gone with the others: it waits in the core again)
			r.Phase, r.Beast = 2, nil
			r.Info.Spots.Tank = r.Tank:Clone()
			r.Info.Spots.Tank.Parent = r.Info.Model
		end
	end,
}

return Goals
