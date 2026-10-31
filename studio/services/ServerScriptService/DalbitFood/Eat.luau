-- Eating, drinking, pouring and the toast on the server (phase 6b1, decisions 8, 9, 22, e; brief 22 A6). The server
-- owns what a diner holds: the character attributes HeldItem, HeldKind and SipAt, and the held model welded under the
-- character as Model "Held" (docs/detail-notes/6b/interfaces.md). Diners are character Models, players' and NPCs'
-- alike, so the NPC runtime calls the same functions a player's click reaches through the Act remote.
--
--   Eat.connect(remotes, Tables, Setting) -> api   publishes Kit.Food.Eat (Eat.publish), binds Toast to remotes.ToastCue,
--       wires remotes.Act (the client's ("pick", model) | ("bite") | ("sip") | ("pour", glass) | ("toast") | ("drop")),
--       puts a held item back when its holder's character goes, and makes the command-bar bridge
--       ServerStorage.DalbitFood.EatCall. The runtime calls it once, with its Tables registry (and Setting, the
--       contract's; the live setting's dishes and glasses are found under Workspace.DalbitFood/Tables); remotes is
--       ReplicatedStorage.DalbitFood.Remotes, where it makes Act and ToastCue if they are missing (or a table of them).
--   After connect, for the NPC runtime (each returns true, or false and Interact's reason):
--   Eat.pick(model, item)        picks up a dish's food with chopsticks (HeldKind Food), a glass or a bottle
--   Eat.bite(model) / Eat.sip(model)   a bite of the held food, a sip of the held glass; the dish or glass empties in
--                                visible stages (FoodModels.setLevel, setFill)
--   Eat.pour(fromModel, toGlass, bottle?)   fills toGlass from the held bottle, or (an NPC with a free hand) from
--                                `bottle` or the fullest bottle at its table; the bottle drops a shot
--   Eat.toast(model)             starts the group toast: everyone seated at the model's table holding a glass, NPC
--                                diners with a free hand picking theirs up (Toast.start)
--   Eat.drop(model)              puts the held item back where it was picked up (food goes back to the dish)
--   Eat.heldOf(model)            -> HeldKind?, HeldItem?
--   Eat.onAct(fn)                fn(model, act, item) after every act that stands (the meal's bites and sips)
-- An NPC's gesture plays here (Toast.gesture); a player plays their own on their Animator (FoodClient) as they click.
-- The rules are Interact's (ReplicatedStorage.DalbitFood.Interact); Eat.core(world, cfg, Interact, toast) is the logic
-- on a world of functions, which the offline tests drive with stand-ins.
-- ModuleScript at ServerScriptService.DalbitFood.Eat. Mirror of studio/services/ServerScriptService/DalbitFood/Eat.luau
-- in the project folder.
local Eat = {}

-- the functions the command-bar bridge may run
Eat.CALLS = table.freeze({
	pick = true, bite = true, sip = true, pour = true, toast = true, drop = true, heldOf = true, seatInfo = true,
})

-- ---------------------------------------------------------------- the logic

-- world: now(); spawn(fn, ...) (task.spawn); alive(char); isPlayer(char); seatKey(char) -> GrillKey?; tableOf(model) -> GrillKey?; kindOf(model)
-- -> FoodKind | cfg.Piece | nil; holderOf(model) -> char?; distance(char, model); level(model); setLevel(model, level);
-- fill(model); setFill(model, f); item(model); nameOf(model); hold(char, model) -> held model?; holdFood(char, source)
-- -> held model?; release(char, record); consume(model); setHeld(char, item?, kind?); setSipAt(char, t);
-- play(char, act); seats(key) -> { seat }; occupant(seat) -> char?; glassFor(key, char) -> model?;
-- bottleFor(key, char) -> model?; near(char, radius) -> { char }; seatInfo(seat) -> key?, { seat }
-- toast: a Toast runner ({ start(origin, members, opts), busy(model) })
function Eat.core(world, cfg, Interact, toast)
	local api = {}
	local limiter = Interact.limiter(cfg.Gaps)
	local held: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any -- [char] = { kind, item, name, model, source, bites, home }
	local dishBites: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any -- [dish] = { level, n }: bites at its level
	local listeners = {}

	local function emit(char, act: string, item)
		for _, fn in listeners do
			world.spawn(fn, char, act, item)
		end
	end

	local function facts(char, target)
		local rec = held[char]
		return {
			alive = world.alive(char),
			seatKey = world.seatKey(char),
			held = rec and rec.kind,
			fill = rec and rec.model and world.fill(rec.model),
			targetKey = target and world.tableOf(target),
			targetKind = target and world.kindOf(target),
			targetHeld = target and world.holderOf(target) ~= nil,
			distance = target and world.distance(char, target),
			empty = target and world.level(target) == cfg.Levels[#cfg.Levels],
		}
	end

	local function finish(char)
		local rec = held[char]
		held[char] = nil
		if rec then
			world.release(char, rec)
		end
		world.setHeld(char, nil, nil)
	end

	-- the act stands: Interact's check, then the rate limit (unless forced, as an NPC's toast pick-up), so only an act
	-- that would stand spends the diner's gap
	local function allowed(char, act: string, target, forced: boolean?): (boolean, string?)
		local ok, why = Interact.check(act, facts(char, target), cfg)
		if not ok then
			return false, why
		end
		if not forced and not limiter.allow(char, act, world.now()) then
			return false, "rate"
		end
		return true
	end

	local function gesture(char, act: string)
		if not world.isPlayer(char) then
			world.play(char, act)
		end
	end

	local function pick(char, model, forced: boolean?): (boolean, string?)
		local ok, why = allowed(char, "pick", model, forced)
		if not ok then
			return false, why
		end
		local kind = Interact.heldKindOf(world.kindOf(model), cfg.Piece)
		local rec = { kind = kind, item = world.item(model), name = world.nameOf(model), source = model, bites = 0 }
		rec.model = if kind == "Food" then world.holdFood(char, model) else world.hold(char, model)
		if not rec.model then
			return false, "noHand"
		end
		held[char] = rec
		world.setHeld(char, rec.item, kind)
		emit(char, "pick", rec.item)
		return true
	end

	function api.pick(char, model)
		return pick(char, model, false)
	end

	function api.bite(char): (boolean, string?)
		local ok, why = allowed(char, "bite", nil)
		if not ok then
			return false, why
		end
		local rec = held[char]
		local source = rec.source
		gesture(char, "bite")
		world.setSipAt(char, world.now())
		emit(char, "bite", rec.item)
		local kind = source and source.Parent and world.kindOf(source)
		if kind == cfg.Piece then
			rec.bites += 1
			if rec.bites >= cfg.Bites[cfg.Piece] then
				world.consume(source)
				finish(char)
			end
			return true
		end
		local perStep = kind and cfg.Bites[kind]
		local levels = cfg.Levels
		local level = perStep and world.level(source)
		local index = level and table.find(levels, level)
		if not index or index == #levels then
			-- the dish is gone or was emptied by another diner: this was the last morsel
			finish(char)
			return true
		end
		local mine = dishBites[source]
		if not mine or mine.level ~= level then
			mine = { level = level, n = 0 }
		end
		mine.n += 1
		local after = Interact.bite(levels, perStep, (index - 1) * perStep + mine.n)
		if after ~= level then
			world.setLevel(source, after)
			mine = { level = after, n = 0 }
		end
		dishBites[source] = mine
		if after == levels[#levels] then
			finish(char)
		end
		return true
	end

	function api.sip(char): (boolean, string?)
		local ok, why = allowed(char, "sip", nil)
		if not ok then
			return false, why
		end
		local rec = held[char]
		world.setFill(rec.model, Interact.sip(world.fill(rec.model), Interact.sipsFor(rec.name, cfg)))
		gesture(char, "sip")
		world.setSipAt(char, world.now())
		emit(char, "sip", rec.item)
		return true
	end

	function api.pour(char, glass, bottle): (boolean, string?)
		local rec = held[char]
		local from = rec and rec.kind == "Bottle" and rec.model
		local f
		if from then
			local ok, why = allowed(char, "pour", glass)
			if not ok then
				return false, why
			end
		else
			-- an NPC with a free hand pours from a bottle on its table without picking it up
			if world.isPlayer(char) then
				return false, "noBottle"
			end
			local key = world.seatKey(char) or world.tableOf(glass)
			from = bottle or (key and world.bottleFor(key, char))
			local fact = facts(char, glass)
			fact.held, fact.fill = "Bottle", from and world.fill(from) or 0
			local ok, why = Interact.check("pour", fact, cfg)
			if not ok then
				return false, why
			end
			if not limiter.allow(char, "pour", world.now()) then
				return false, "rate"
			end
		end
		f = Interact.pour(world.fill(from), cfg.PourShots)
		if f == nil then
			return false, "emptyBottle"
		end
		world.setFill(from, f)
		world.setFill(glass, 1)
		gesture(char, "pour")
		emit(char, "pour", world.item(glass))
		return true
	end

	function api.toast(char): (boolean, string?)
		if toast.busy(char) then
			return false, "busy"
		end
		local ok, why = allowed(char, "toast", nil)
		if not ok then
			return false, why
		end
		local key = world.seatKey(char)
		local diners, seen = {}, {}
		local function add(c, mayPick: boolean)
			if seen[c] then
				return
			end
			seen[c] = true
			local rec = held[c]
			local d = { model = c, held = rec and rec.kind, npc = not world.isPlayer(c) }
			if mayPick and d.npc and d.held == nil and key then
				d.glass = world.glassFor(key, c)
			end
			table.insert(diners, d)
		end
		add(char, false)
		if key then
			for _, seat in world.seats(key) do
				local c = world.occupant(seat)
				if c then
					add(c, true)
				end
			end
		else
			for _, c in world.near(char, cfg.Reach) do
				add(c, false)
			end
		end
		local members, toPick = Interact.toastMembers(diners)
		for _, d in toPick do
			if not pick(d.model, d.glass, true) then
				table.remove(members, table.find(members, d.model) :: number)
			end
		end
		for i = #members, 1, -1 do
			if members[i] ~= char and toast.busy(members[i]) then
				table.remove(members, i)
			end
		end
		toast.start(char, members, { key = key })
		emit(char, "toast", held[char] and held[char].item)
		return true
	end

	function api.drop(char): (boolean, string?)
		local ok, why = allowed(char, "drop", nil)
		if not ok then
			return false, why
		end
		local item = held[char].item
		finish(char)
		emit(char, "drop", item)
		return true
	end

	-- the character is going (death, respawn, leaving, an NPC removed): its item goes back, with no rate limit
	function api.forget(char)
		if held[char] then
			finish(char)
		end
		limiter.forget(char)
	end

	function api.heldOf(char)
		local rec = held[char]
		return rec and rec.kind, rec and rec.item
	end

	function api.seatInfo(seat)
		return world.seatInfo(seat)
	end

	function api.onAct(fn)
		table.insert(listeners, fn)
	end

	return api
end

-- ---------------------------------------------------------------- publishing Kit.Food.Eat to the clients

-- The Configuration ReplicatedStorage.DalbitFood.<ConfigName> (replacing an old one): each number, string or boolean
-- of Kit.Food.Eat an attribute; a table's scalar entries as <name>_<key>; the anims as Anim_<act> (Kit.Npc.Anim's ids;
-- an id of 0 or none is left out, as the emotes'); Kit.Food.Grill as GrillJson.
function Eat.publish(folder: Instance, Kit)
	local HttpService = game:GetService("HttpService")
	local V = Kit.Food.Eat
	local old = folder:FindFirstChild(V.ConfigName)
	if old then
		old:Destroy()
	end
	local config = Instance.new("Configuration")
	config.Name = V.ConfigName
	local function scalar(v)
		local t = type(v)
		return t == "number" or t == "string" or t == "boolean"
	end
	for name, value in V do
		if scalar(value) then
			config:SetAttribute(name, value)
		elseif type(value) == "table" and name ~= "Anims" then
			for k, v in value do
				if scalar(v) then
					config:SetAttribute(name .. "_" .. k, v)
				end
			end
		end
	end
	for act, key in V.Anims do
		local id = Kit.Npc.Anim[key]
		if id and id ~= 0 then
			config:SetAttribute("Anim_" .. act, id)
		end
	end
	config:SetAttribute("GrillJson", HttpService:JSONEncode(Kit.Food.Grill))
	config.Parent = folder
	return config
end

-- ---------------------------------------------------------------- the game's world

local HELD_WELD, HELD_GRIP = "HeldWeld", "HeldGrip"

local function weld(a: BasePart, b: BasePart, name: string)
	local w = Instance.new("WeldConstraint")
	w.Name = name
	w.Part0, w.Part1 = a, b
	w.Parent = b
	return w
end

local function parts(model: Instance): { BasePart }
	local out = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(out, d)
		end
	end
	return out
end

-- the largest part that is not a liquid or a foam (setFill resizes those): the held model's PrimaryPart
local function largest(model: Model): BasePart?
	local best, size = nil, -1
	for _, p in parts(model) do
		local v = p.Size.X * p.Size.Y * p.Size.Z
		if p.Name ~= "Liquid" and p.Name ~= "Foam" and v > size then
			best, size = p, v
		end
	end
	return best
end

local function robloxWorld(V, Kit, Tables, FoodModels, Grill)
	local Players = game:GetService("Players")
	local CollectionService = game:GetService("CollectionService")

	local function root(char): BasePart?
		return char and (char.PrimaryPart or char:FindFirstChild("HumanoidRootPart"))
	end
	local function humanoid(char): Humanoid?
		return char and char:FindFirstChildOfClass("Humanoid")
	end
	local function foodFolder(name: string): Instance?
		local f = workspace:FindFirstChild(V.WorkspaceFolder)
		return f and f:FindFirstChild(name)
	end

	local world = {}
	world.homes = setmetatable({}, { __mode = "k" }) -- [held model] = where it was picked up, and its parts' state

	function world.now()
		return workspace:GetServerTimeNow()
	end
	world.spawn = task.spawn
	function world.alive(char)
		local h = humanoid(char)
		return h ~= nil and h.Health > 0 and char.Parent ~= nil
	end
	function world.isPlayer(char)
		return Players:GetPlayerFromCharacter(char) ~= nil
	end
	function world.seatKey(char)
		local h = humanoid(char)
		local seat = h and h.SeatPart
		return seat and Tables.ofSeat(seat)
	end
	function world.holderOf(model)
		local parent = model.Parent
		if model.Name == V.HeldName and parent and parent:FindFirstChildOfClass("Humanoid") then
			return parent
		end
		return nil
	end
	-- the grill an item belongs to: its holder's table, or the <GrillKey> folder it lies under in Workspace.DalbitFood
	function world.tableOf(model)
		local holder = world.holderOf(model)
		if holder then
			return world.seatKey(holder)
		end
		local tables, grills = foodFolder(V.TablesFolder), foodFolder(V.GrillsFolder)
		local node = model
		while node and node.Parent do
			if node.Parent == tables or node.Parent == grills then
				return node.Name
			end
			node = node.Parent
		end
		return nil
	end
	-- a Grill-encoded piece is a piece whatever else it carries: taken (Frozen), it is eaten; on the grill, the Grill
	-- remote's
	function world.kindOf(model)
		if model:GetAttribute(Grill.ATTR.Id) ~= nil then
			return if model:GetAttribute(Grill.ATTR.Frozen) == true then V.Piece else nil
		end
		return model:GetAttribute(V.KindAttribute)
	end
	function world.distance(char, model)
		local r = root(char)
		return r and (r.Position - model:GetPivot().Position).Magnitude
	end
	function world.level(model)
		return model:GetAttribute(V.LevelAttribute)
	end
	function world.setLevel(model, level)
		FoodModels.setLevel(model, level)
	end
	function world.fill(model)
		return model:GetAttribute(V.FillAttribute) or 1
	end
	-- a held glass's liquid and foam are welded to its PrimaryPart: they come off for setFill to move them, and back on
	function world.setFill(model, f)
		local primary = model.PrimaryPart
		local loose = {}
		for _, name in { "Liquid", "Foam" } do
			local p = model:FindFirstChild(name)
			local w = p and p:FindFirstChild(HELD_WELD)
			if w then
				w:Destroy()
				table.insert(loose, p)
			end
		end
		FoodModels.setFill(model, f)
		for _, p in loose do
			weld(primary, p, HELD_WELD)
		end
		model:SetAttribute(V.FillAttribute, f)
	end
	function world.item(model)
		return model:GetAttribute(V.ItemAttribute) or model:GetAttribute(Grill.ATTR.Cut)
	end
	function world.nameOf(model)
		return model.Name
	end

	local function hand(char): BasePart?
		return char:FindFirstChild(V.GripPart) or char:FindFirstChild(V.GripPartR6)
	end

	-- welds the model's parts to its PrimaryPart and that to the hand, unanchored and weightless
	local function attach(char, model: Model, grip: BasePart, primary: BasePart)
		for _, p in parts(model) do
			if p ~= primary then
				weld(primary, p, HELD_WELD)
			end
		end
		weld(grip, primary, HELD_GRIP)
		for _, p in parts(model) do
			p.Anchored = false
			p.Massless = true
			p.CanCollide = false
			p.CanTouch = false
		end
		model.Name = V.HeldName
		model.Parent = char
	end

	function world.hold(char, model)
		local grip = hand(char)
		local primary = largest(model)
		if not grip or not primary then
			return nil
		end
		local home = { parent = model.Parent, pivot = model:GetPivot(), name = model.Name, primary = model.PrimaryPart,
			held = primary, offset = primary.PivotOffset, props = {} }
		for _, p in parts(model) do
			home.props[p] = { p.Anchored, p.Massless, p.CanCollide, p.CanTouch }
		end
		-- the held part leads, and the model's pivot stays where it was on it (a part's PivotOffset)
		model.PrimaryPart = primary
		primary.PivotOffset = primary.CFrame:ToObjectSpace(home.pivot)
		local height = model:GetExtentsSize().Y
		model:PivotTo(grip.CFrame * CFrame.new(0, -height * V.GripDown, -V.GripOut))
		attach(char, model, grip, primary)
		world.homes[model] = home
		return model
	end

	-- a part of the dish that shows its food: a piece's tone part, or a dish's visible stage part
	local function sample(source)
		for _, d in source:GetDescendants() do
			if d:IsA("BasePart") and (d:GetAttribute(V.RoleAttribute) == "tone" or d:GetAttribute("Keep"))
				and d.Transparency < 1 then
				return d
			end
		end
		return nil
	end

	function world.holdFood(char, source)
		local grip = hand(char)
		if not grip then
			return nil
		end
		local C, M = V.Chopsticks, V.Morsel
		local m = Instance.new("Model")
		local base = grip.CFrame * CFrame.new(0, 0, -V.GripOut)
		local function part(name, size, at, material, color)
			local p = Instance.new("Part")
			p.Name = name
			p.Size = size
			p.CFrame = at
			p.Material, p.Color = material, color
			p.Anchored = true
			p.Parent = m
			return p
		end
		local stick
		for i = -1, 1, 2 do
			stick = part("Chopstick", Vector3.new(C.W, C.W, C.L), base * CFrame.new(i * C.Gap / 2, 0, -C.L / 2),
				C.Finish[1], C.Finish[2])
		end
		local look = sample(source)
		part("Morsel", Vector3.new(M.W, M.H, M.L), base * CFrame.new(0, 0, -C.L),
			if look then look.Material else C.Finish[1], if look then look.Color else C.Finish[2])
		m.PrimaryPart = stick
		attach(char, m, grip, stick)
		return m
	end

	function world.release(char, rec)
		local model = rec.model
		if not model then
			return
		end
		local home = world.homes[model]
		if not home then
			model:Destroy() -- the chopsticks: the food stays in the dish
			return
		end
		world.homes[model] = nil
		local ok = pcall(function()
			for _, p in parts(model) do
				local g = p:FindFirstChild(HELD_GRIP)
				if g then
					g:Destroy()
				end
			end
			for _, p in parts(model) do
				local was = home.props[p]
				if was then
					p.Anchored, p.Massless, p.CanCollide, p.CanTouch = was[1], was[2], was[3], was[4]
				end
				local w = p:FindFirstChild(HELD_WELD)
				if w then
					w:Destroy()
				end
			end
			model.Name = home.name
			if home.parent and home.parent.Parent then
				-- moved while the pivot still follows the held PrimaryPart, then the model's own pivot is restored
				model:PivotTo(home.pivot)
				home.held.PivotOffset = home.offset
				model.PrimaryPart = home.primary
				if not home.primary then
					model.WorldPivot = home.pivot
				end
				model.Parent = home.parent
			else
				model:Destroy() -- its table was cleared while it was held
			end
		end)
		if not ok then
			model:Destroy()
		end
	end
	function world.consume(model)
		model:Destroy()
	end
	function world.setHeld(char, item, kind)
		char:SetAttribute(V.HeldItemAttribute, item)
		char:SetAttribute(V.HeldKindAttribute, kind)
	end
	function world.setSipAt(char, t)
		char:SetAttribute(V.SipAtAttribute, t)
	end
	function world.play(char, act)
		local id = Kit.Npc.Anim[V.Anims[act]]
		if id and id ~= 0 then
			world.gesture(char, id)
		end
	end
	function world.seats(key)
		return Tables.seatsOf(key) or {}
	end
	function world.occupant(seat)
		local h = seat.Occupant
		return h and h.Parent
	end
	-- the items of a kind lying free on the table: the delivered food under Workspace.DalbitFood/Tables/<key> and the
	-- live setting's pieces under Settings/<key>; nearest the character first
	local function nearest(key, char, kind: string, best: ((Model) -> number)?)
		local r = root(char)
		if not r then
			return nil
		end
		local pick, score = nil, math.huge
		for _, name in { V.TablesFolder, Kit.Food.Table.SettingsFolder } do
			local folder = foodFolder(name)
			local mine = folder and folder:FindFirstChild(key)
			for _, d in if mine then mine:GetDescendants() else {} do
				if d:IsA("Model") and d:GetAttribute(V.KindAttribute) == kind then
					local dist = (d:GetPivot().Position - r.Position).Magnitude
					local s = if best then best(d) else dist
					if dist <= V.Reach and s < score then
						pick, score = d, s
					end
				end
			end
		end
		return pick
	end
	function world.glassFor(key, char)
		return nearest(key, char, "Glass")
	end
	function world.bottleFor(key, char)
		return nearest(key, char, "Bottle", function(b)
			return -world.fill(b)
		end)
	end
	function world.near(char, radius)
		local out = {}
		local r = root(char)
		if not r then
			return out
		end
		local function consider(c)
			local cr = root(c)
			if cr and (cr.Position - r.Position).Magnitude <= radius then
				table.insert(out, c)
			end
		end
		for _, p in Players:GetPlayers() do
			if p.Character then
				consider(p.Character)
			end
		end
		for _, npc in CollectionService:GetTagged(Kit.Npc.Tag) do
			consider(npc)
		end
		return out
	end
	function world.seatInfo(seat)
		local key = Tables.ofSeat(seat)
		return key, key and Tables.seatsOf(key)
	end
	return world
end

-- ---------------------------------------------------------------- the game's wiring

local live = nil

function Eat.connect(remotes, Tables, Setting)
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local ServerStorage = game:GetService("ServerStorage")
	local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
	local V = Kit.Food.Eat
	local shared = ReplicatedStorage:WaitForChild(Kit.Food.Menu.Folder) -- ReplicatedStorage.DalbitFood, Menu's
	local Interact = require(shared:WaitForChild("Interact"))
	local Grill = require(shared:WaitForChild("Grill"))
	local FoodModels = require(script.Parent:WaitForChild("FoodModels"))
	local Toast = require(script.Parent:WaitForChild("Toast"))

	Eat.publish(shared, Kit)
	-- Act and ToastCue in the Remotes Folder, made here when the runtime has not (a table of remotes is used as given)
	if typeof(remotes) == "Instance" then
		for _, name in { V.RemoteAct, V.RemoteToastCue } do
			if not remotes:FindFirstChild(name) then
				local r = Instance.new("RemoteEvent")
				r.Name = name
				r.Parent = remotes
			end
		end
	end
	local cfg = table.clone(V)
	cfg.Levels = Kit.Food.Models.Levels
	-- ServerStorage.<ServerFolder>: the toast's done event (6c's) and, below, the command-bar bridge
	local serverFolder = ServerStorage:FindFirstChild(V.ServerFolder)
	if not serverFolder then
		serverFolder = Instance.new("Folder")
		serverFolder.Name = V.ServerFolder
		serverFolder.Parent = ServerStorage
	end
	local doneEvent = serverFolder:FindFirstChild(V.ToastEvent)
	if not doneEvent then
		doneEvent = Instance.new("BindableEvent")
		doneEvent.Name = V.ToastEvent
		doneEvent.Parent = serverFolder
	end
	local runner = Toast.bind(remotes[V.RemoteToastCue], {
		anim = Kit.Npc.Anim[V.Anims.toast],
		clink = V.Clink.id,
		lead = V.ToastLead,
		settle = V.ToastSettle,
	}, doneEvent)
	local world = robloxWorld(V, Kit, Tables, FoodModels, Grill)
	world.gesture = Toast.gesture
	-- Setting is the contract's; the live setting's dishes and glasses are found under Workspace.DalbitFood/Tables
	local api = Eat.core(world, cfg, Interact, runner)
	live = api

	-- a player's clicks: the act's name, and for pick and pour the Model it is on; the rest is Interact's
	local acts = {}
	for _, a in Interact.ACTS do
		acts[a] = true
	end
	remotes[V.RemoteAct].OnServerEvent:Connect(function(player, act, target)
		local char = player.Character
		if not char or type(act) ~= "string" or not acts[act] then
			return
		end
		if act == "pick" or act == "pour" then
			if typeof(target) ~= "Instance" or not target:IsA("Model") then
				return
			end
			api[act](char, target)
		else
			api[act](char)
		end
	end)

	-- the held item goes back when the character does (death, respawn, leaving); an NPC's when its model leaves the
	-- place (the NPC runtime may also call Eat.drop as a party leaves)
	local function watch(player: Player)
		player.CharacterRemoving:Connect(function(char)
			api.forget(char)
		end)
		player.CharacterAdded:Connect(function(char)
			local h = char:WaitForChild("Humanoid", 10)
			if h then
				(h :: Humanoid).Died:Once(function()
					api.forget(char)
				end)
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	local watched = setmetatable({}, { __mode = "k" })
	api.onAct(function(char, act)
		if act == "pick" and not world.isPlayer(char) and not watched[char] then
			watched[char] = true
			char.AncestryChanged:Connect(function()
				if not char.Parent then
					api.forget(char)
				end
			end)
		end
	end)

	-- the command-bar bridge: a command-bar require is not the game's, so a Play run reaches the live Eat through it
	local old = serverFolder:FindFirstChild(V.CallName)
	if old then
		old:Destroy()
	end
	local bridge = Instance.new("BindableFunction")
	bridge.Name = V.CallName
	bridge.OnInvoke = function(name, ...)
		assert(Eat.CALLS[name], "EatCall: no call " .. tostring(name))
		return api[name](...)
	end
	bridge.Parent = serverFolder
	return api
end

local function connected()
	assert(live, "Eat: not connected (the runtime calls Eat.connect)")
	return live
end

function Eat.pick(model, item)
	return connected().pick(model, item)
end
function Eat.bite(model)
	return connected().bite(model)
end
function Eat.sip(model)
	return connected().sip(model)
end
function Eat.pour(fromModel, toGlass, bottle)
	return connected().pour(fromModel, toGlass, bottle)
end
function Eat.toast(model)
	return connected().toast(model)
end
function Eat.drop(model)
	return connected().drop(model)
end
function Eat.heldOf(model)
	return connected().heldOf(model)
end
function Eat.onAct(fn)
	return connected().onAct(fn)
end

return Eat
