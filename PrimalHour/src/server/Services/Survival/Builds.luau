-- Survival/Builds (v176): everything the team puts up in the camp with the workbench: walls and gates, spikes,
-- storage crates, beds, a farm, torches, machines. The client (Controllers/RunBuild) shows where it will stand and
-- asks; this file checks, takes the scrap and keeps them alive. The hammer gives the scrap back.
--   * attackers stop at walls and break them (Survival/Fighters asks Builds.InWay / Hit); traps: Survival/Traps
--   * every KIND of bed = one more day a night. Machines and furniture can't be broken.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Survival)
local Net = require(Shared.Modules.Net)
local RunBuilds = require(Shared.Modules.RunBuilds)
local WorldShape = require(Shared.Modules.WorldShape)
local Services = ServerScriptService.Server.Services
local DamageService = require(Services.DamageService)
local DinoService = require(Services.DinoService)
local DownedService = require(Services.DownedService)
local Loose = require(Services.Survival.Loose)
local Traps = require(Services.Survival.Traps)

local Builds = {}

local FLAT = Vector3.new(1, 0, 1)
local Run: any
type Built = { Show: (() -> ())?, Id: string, Def: any, Model: Model, CFrame: CFrame, Half: Vector3, Health: number?, Cost: number, Items: { string }?, Prompt: any?, Next: number }
local list: { Built } = {}
Builds.List = list

local function all(kind: string, data: any)
	Net.Get("Run"):FireAllClients(kind, data)
end
local function toast(player: Player, text: string)
	Net.Get("Notify"):FireClient(player, { Kind = "Warning", Text = text })
end

function Builds.Count(id: string): number
	local n = 0
	for _, b in list do
		if b.Id == id then
			n += 1
		end
	end
	return n
end

function Builds.Entry(id: any): any?
	for _, e in Config.Bench do
		if e.Id == id and e.Build then
			return e
		end
	end
	return nil
end

-- the whole team knows what stands: beds count days, some things switch something on
local function changed()
	local beds = 0
	local has = {}
	for _, b in list do
		if b.Def.Days and not has[b.Id] then
			beds += b.Def.Days
		end
		has[b.Id] = true
	end
	Run.Has = has
	Run.SetBeds(beds)
	local names = {}
	for id in has do
		table.insert(names, id)
	end
	table.sort(names)
	ReplicatedStorage:SetAttribute("Run_Has", table.concat(names, ","))
end

local function remove(b: Built)
	local i = table.find(list, b)
	if i then
		table.remove(list, i)
	end
	for _, kind in b.Items or {} do
		Loose.Burst(kind, 1, b.CFrame.Position + Vector3.new(0, 1, 0), 0.7)
	end
	b.Model:Destroy()
	changed()
end

-- what you can do with it -----------------------------------------------------------------------------------------

local function free(player: Player): boolean
	return Run.State == "Play" and not DownedService.IsDowned(player) and not Run.P(player).Dead
end

local function prompt(parent: BasePart, action: string, object: string, key: Enum.KeyCode, pad: Enum.KeyCode, fn: (Player) -> ()): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.ActionText, p.ObjectText = action, object
	p.KeyboardKeyCode, p.GamepadKeyCode = key, pad
	p.MaxActivationDistance = 8
	p.RequiresLineOfSight = false
	p.Parent = parent
	p.Triggered:Connect(function(player)
		if free(player) then
			fn(player)
		end
	end)
	return p
end

local function spot(b: Built, offset: Vector3): BasePart
	local p = Instance.new("Part")
	p.Name = "Prompt"
	p.Size, p.Transparency = Vector3.one, 1
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.CFrame = b.CFrame * CFrame.new(offset)
	p.Parent = b.Model
	return p
end

local USE: { [string]: (Built) -> () } = {}

-- v180 the storage crate: OPEN shows two rows of pictures, the crate and your sack. Tap a picture and it goes over to
-- the other side. A thing you drag and let go over the crate falls in. The whole team shares it
function USE.Crate(b: Built)
	b.Items = {}
	local open = prompt(spot(b, Vector3.new(0, 3.4, 0)), "OPEN", "", Enum.KeyCode.E, Enum.KeyCode.ButtonX, function(player)
		Net.Get("Run"):FireClient(player, "Crate", { Model = b.Model })
	end)
	b.Show = function()
		b.Model:SetAttribute("Items", table.concat(b.Items :: { string }, ","))
		open.ObjectText = `Crate {#(b.Items :: { string })}/{b.Def.Holds}`
	end
	b.Model:SetAttribute("Holds", b.Def.Holds)
	b.Show()
end

-- into = from your sack into the crate; kind = one thing of this kind, nil = everything
function Builds.Move(player: Player, model: any, into: any, kind: any)
	local root = Run.Root(player)
	if not root or not free(player) then
		return
	end
	for _, b in list do
		if b.Model == model and b.Items and b.Show and (b.CFrame.Position - root.Position).Magnitude < 16 then
			local sack = Run.P(player).Sack
			local from, to = if into then sack else b.Items, if into then b.Items else sack
			local room = if into then b.Def.Holds - #b.Items else Loose.Room(player)
			if room <= 0 then
				toast(player, if into then "The crate is full!" else "Your sack is full!")
				return
			end
			for i = #from, 1, -1 do
				if room > 0 and (kind == nil or from[i] == kind) then
					table.insert(to, table.remove(from, i) :: string)
					room -= 1
					if kind ~= nil then
						break
					end
				end
			end
			Run.PublishPlayer(player)
			b.Show()
			return
		end
	end
end

-- something was let go here: over a crate it goes in (Survival/Loose)
function Builds.IntoCrate(kind: string, pos: Vector3): boolean
	for _, b in list do
		if b.Items and b.Show and #b.Items < b.Def.Holds then
			local o = b.CFrame:PointToObjectSpace(pos)
			if math.abs(o.X) < b.Half.X + 1 and math.abs(o.Z) < b.Half.Z + 1 and o.Y > -1 and o.Y < 9 then
				table.insert(b.Items, kind)
				b.Show()
				all("CrateIn", { Kind = kind, Pos = b.CFrame.Position + Vector3.new(0, 3, 0) })
				return true
			end
		end
	end
	return false
end

local function ripe(b: Built, on: boolean)
	b.Prompt.Enabled = on
	for _, d in b.Model:GetChildren() do
		if d.Name == "Gem" then
			(d :: BasePart).Transparency = if on then 0 else 1
		end
	end
end

function USE.Farm(b: Built)
	b.Prompt = prompt(spot(b, Vector3.new(0, 2.6, 0)), "EAT", "Berries", Enum.KeyCode.E, Enum.KeyCode.ButtonX, function(player)
		if Run.Eat(player, b.Def.Food) then
			ripe(b, false)
			Net.Get("Run"):FireClient(player, "Got", { Kind = "Berries", Pos = b.CFrame.Position + Vector3.new(0, 3, 0), N = 1 })
		end
	end)
end

function USE.Torch(b: Built)
	local lamp = b.Model:FindFirstChild("Lamp")
	if lamp then
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows = Color3.fromRGB(255, 190, 110), b.Def.Light + 6, 0.8, false
		l.Parent = lamp
	end
end

function USE.Time(b: Built)
	b.Prompt = prompt(spot(b, Vector3.new(0, 3.5, -1.5)), "SKIP NIGHT", `🔩 {b.Def.Use}`, Enum.KeyCode.E, Enum.KeyCode.ButtonX, function(player)
		if Run.Skip then
			toast(player, "The next night is skipped!")
		elseif Run.IsNight then
			toast(player, "Only in the daytime!")
		elseif Run.Gears < b.Def.Use then
			toast(player, "You need more scrap!")
		else
			Run.AddGears(-b.Def.Use)
			Run.Skip = true
			all("SkipSet", { Pos = b.CFrame.Position })
		end
	end)
	b.Prompt.HoldDuration = 0.8
end

-- Putting down, taking away ------------------------------------------------------------------------------------------

-- it stands (Place has checked it; Survival/Keep puts a saved camp back with it)
function Builds.Put(id: string, cf: CFrame, health: number?, cost: number?, items: { string }?)
	local def = Config.Builds[id]
	local m = RunBuilds.Build(id)
	m:PivotTo(cf)
	m:SetAttribute("Cost", cost or 0)
	CollectionService:AddTag(m, "RunBuild")
	local hp = if def.Health then math.min(def.Health, health or def.Health) else nil
	local b: Built = { Id = id, Def = def, Model = m, CFrame = cf, Half = def.Size / 2, Health = hp, Cost = cost or 0, Next = 0 }
	table.insert(list, b)
	m.Parent = workspace:FindFirstChild("World")
	if USE[id] then
		USE[id](b)
	end
	if items and b.Items and b.Show then
		for _, kind in items do
			table.insert(b.Items, kind)
		end
		b.Show()
	end
	changed()
end

function Builds.Place(player: Player, id: any, x: any, z: any, yaw: any)
	local entry = Builds.Entry(id)
	local root = Run.Root(player)
	if not entry or not root or not free(player) or type(x) ~= "number" or type(z) ~= "number" or type(yaw) ~= "number" then
		return
	end
	if x ~= x or z ~= z or yaw ~= yaw or math.abs(x) > 400 or math.abs(z) > 400 or math.abs(yaw) > 100 then
		return
	end
	local cf = CFrame.new(x, WorldShape.Height(x, z), z) * CFrame.Angles(0, yaw, 0)
	if ((cf.Position - root.Position) * FLAT).Magnitude > 26 or Run.Bench < (entry.Bench or 1) then
		return
	end
	if entry.AfterBoss and not Run.BossPast then
		toast(player, "Beat the first boss first!")
		return
	end
	if entry.Max and Builds.Count(id) >= entry.Max then
		toast(player, "You have that already!")
		return
	end
	if #list >= Config.BuildsMax then
		toast(player, "Your camp is full!")
		return
	end
	if Run.Gears < entry.Cost then
		toast(player, "You need more scrap!")
		return
	end
	local ok, why = RunBuilds.Check(id, cf, Run.CampLight(), list)
	if not ok then
		toast(player, why or "Not here!")
		return
	end
	local def = Config.Builds[id]
	for _, o in table.clone(list) do -- (an iron wall over a wooden one: that one comes down and is paid back)
		if def.Over == o.Id and ((o.CFrame.Position - cf.Position) * FLAT).Magnitude < 0.6 then
			Run.AddGears(o.Cost)
			remove(o)
		end
	end
	Builds.Put(id, cf, nil, entry.Cost)
	Run.AddGears(-entry.Cost)
	all("BuiltUp", { Id = id, Pos = cf.Position, By = player.UserId, Beds = if def.Days then Run.Beds else nil })
end

-- the hammer: gone, and the scrap comes back (less for a broken one)
function Builds.Unbuild(player: Player, model: any)
	local root = Run.Root(player)
	if not root or not free(player) or typeof(model) ~= "Instance" then
		return
	end
	for _, b in list do
		if b.Model == model then
			if (b.CFrame.Position - root.Position).Magnitude < 26 then
				local k = if b.Health then b.Health / b.Def.Health else 1
				Run.AddGears(math.floor(b.Cost * k + 0.5))
				all("Unbuilt", { Pos = b.CFrame.Position })
				remove(b)
			end
			return
		end
	end
end

-- Attackers -------------------------------------------------------------------------------------------------------------

function Builds.Of(inst: Instance): Built?
	for _, b in list do
		if b.Health and inst:IsDescendantOf(b.Model) then
			return b
		end
	end
	return nil
end

-- the first wall on the way: from a point, along a flat direction
function Builds.InWay(from: Vector3, dir: Vector3, len: number): (Built?, Vector3)
	local best: Built?, near = nil, len
	for _, b in list do
		if b.Def.Block and ((b.CFrame.Position - from) * FLAT).Magnitude < len + b.Half.X + 1 then
			local o, d = b.CFrame:PointToObjectSpace(from), b.CFrame:VectorToObjectSpace(dir)
			local t0, t1 = 0, near
			local ok = true
			for _, a in { { o.X, d.X, b.Half.X + 0.4 }, { o.Z, d.Z, b.Half.Z + 0.4 } } do
				if math.abs(a[2]) < 1e-4 then
					ok = ok and math.abs(a[1]) <= a[3]
				else
					local p, q = (-a[3] - a[1]) / a[2], (a[3] - a[1]) / a[2]
					t0, t1 = math.max(t0, math.min(p, q)), math.min(t1, math.max(p, q))
				end
			end
			if ok and t0 <= t1 then
				best, near = b, t0
			end
		end
	end
	return best, from + dir * near
end

function Builds.Hit(b: Built, amount: number, at: Vector3)
	if not b.Health or not table.find(list, b) then
		return
	end
	b.Health = math.max(0, b.Health - amount)
	local up = Vector3.new(at.X, b.CFrame.Y + 3, at.Z)
	all("BuildHit", { Model = b.Model, Pos = up, Left = b.Health / b.Def.Health })
	if b.Health <= 0 then
		all("Broke", { Kind = "Scrap", Pos = up })
		remove(b)
	end
end

function Builds.HitNear(at: Vector3, radius: number, amount: number)
	for _, b in table.clone(list) do
		if b.Health and b.Def.Block then
			local o = b.CFrame:PointToObjectSpace(at)
			local dx, dz = math.max(0, math.abs(o.X) - b.Half.X), math.max(0, math.abs(o.Z) - b.Half.Z)
			if dx * dx + dz * dz < radius * radius then
				Builds.Hit(b, amount, b.CFrame.Position)
			end
		end
	end
end

-- a torch keeps its own small circle safe
function Builds.Lit(pos: Vector3): boolean
	for _, b in list do
		if b.Def.Light and ((b.CFrame.Position - pos) * FLAT).Magnitude < b.Def.Light then
			return true
		end
	end
	return false
end

-- five times a second
function Builds.Step()
	local t = os.clock()
	for _, b in table.clone(list) do
		if b.Def.Trap then
			Traps.Step(b, t, list)
			if (b.Health :: number) <= 0 then
				if b.Id ~= "Boom" then
					all("Broke", { Kind = "Scrap", Pos = b.CFrame.Position + Vector3.new(0, 1, 0) })
				end
				remove(b)
			end
		elseif b.Def.Fuel and t > b.Next then
			if b.Next > 0 and not Run.FireFull() then
				all("Toss", { Kind = "Amber", From = b.CFrame.Position + Vector3.new(0, 2, 0), To = Loose.Mouth.Fire, Where = "Fire", N = 1 })
				Run.AddFuel(b.Def.Fuel)
			end
			b.Next = t + b.Def.Every
		end
	end
end

-- every sunrise the farm is ripe again and the walls get mended a bit
function Builds.Dawn()
	for _, b in list do
		if b.Id == "Farm" then
			ripe(b, true)
		elseif b.Health then
			b.Health = math.min(b.Def.Health, b.Health + b.Def.Health * 0.6)
		end
	end
end

function Builds.Setup(run: any)
	Run = run
	Builds.Clear()
end

function Builds.Clear()
	for _, b in list do
		b.Model:Destroy()
	end
	table.clear(list)
	Run.Skip = false
	changed()
end

return Builds