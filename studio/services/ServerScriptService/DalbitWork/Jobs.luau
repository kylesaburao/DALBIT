-- A clocked-in player's jobs on 6b's queue (phase 6c2; docs/detail-notes/6c/6c2-plan.md, "Each role's jobs" and "How a
-- player's job slots into the queue"; 6c-design.md decisions 4 and 8-11, 14): the station prompts a player is offered,
-- the presses they send, the job in hand and the PASS card. The player is the taker key on FoodBus.kitchen.q (6b's one
-- Service queue): Jobs takes, steps, finishes and releases there, and Kitchen.update (Life's) moves a ticket on after a
-- finish as after any taker's, so a player's job needs no Life code. Queue times are Life's clock, os.clock().
--
--   Jobs.new(ctx) -> jobs   ctx: { kitchen = fn() -> FoodBus.kitchen or nil, StaffBus (the module), hook = fn(name) ->
--                           the watched module of Kit.Work.Hooks[name] or nil (Tables, Setting, ServiceLift), held = fn()
--                           -> { [rosterName] = true } (the entries players hold, Work's book), done = fn(player, verb)
--                           (a job finished: verb a Kit.Work.Verbs key; the profile's Job event and its stat) }
--   jobs:start(player, chip, entry)  -- the player works chip (WorkRules.chips' copy) as roster entry (nil for a seat
--                           -- chip): its role, its zones (WorkRules.zonesOf: none for an entry that works no queue), its
--                           -- pickup, its counter (Kit.Work.Posts)
--   jobs:stop(player)       -- the job in hand goes back open (Service.giveBack); the player's offers end
--   jobs:step(now)          -- every Kit.Work.Tick with os.clock(): a job dropped meanwhile (its party left) leaves the
--                           -- hand; one not stepped on for HoldSeconds goes back open with the line Released (decision
--                           -- 4, WorkRules.stale); the cover (an open ticket job older than CoverSeconds that only
--                           -- held entries could take, WorkRules.stalled) is taken by the house and finished after its
--                           -- act time (job.duration, else Kit.Npc.ActTime), a lower tray's taken off the car first;
--                           -- the called trays and passing lines expire
--   jobs:view(player)       -- State.job: { offers, card, pass, mix, line } (JobRules.offers, card, passCard), nil off
--                           -- shift; every point a { x, y, z } list
--   jobs:request(player, verb, a, b) -- a press, checked here (the offer is current, the root within StationReach +
--                           -- ReachSlack of its point, the step is the next): ("Do", offerVerb, offerId),
--                           -- ("Match", plateId, ticketId), ("Call", ticketId), ("Mix", taps, method), ("Close")
--                           -- (the mixer); true when the view may have changed
--   jobs:scan()             -- the stations found again in the Building (done on first use and whenever a found part
--                           -- has left it: a new Building)
--
-- The presses (offer verbs): Cook (COOK at the ticket rail: the oldest Cook job in the entry's zones, its method by
-- JobRules.cookMethod), Step (a cook step at its station, by Kit.Work.Cook.Stations names, the nearest such part to the
-- kitchen's centre; the last finishes the Cook), Run (RUN at the service lift on 151: a Lift job taken and finished, the
-- tray loaded), Carry (TAKE TRAY at the entry's pickup: the oldest ready Carry in its zones whose table has a place, a
-- lower tray taken off the car by StaffBus.unload), Deliver (at the ticket's table: the Carry finished; Food lays the
-- tray), Mix (at the bar's counter: the lane's Plate job taken and the mixer opened with its drink, or the mixer opened
-- for free mixing with none), Greet (at the host desk: StaffBus.greet; with an arrival the server plays Kit.Npc.Anim.Bow
-- on the player and fires ReplicatedStorage.DalbitHouse.HostLine over their head, as the house's host). The PASS card
-- (decision 9): Match takes and finishes a Ready ticket's Plate job when the plate is its own (a wrong one takes
-- nothing); Call rings Kit.Work.Pass.Bell at the ticket rail and marks the tray called for CallGlow seconds (a TAKE
-- TRAY offer's glow, a carried tray's card). Mix (the mixer's SHAKE, STIR or POUR): with a lane's job, JobRules.mix's
-- look is kept on the ticket's payload under Kit.Work.Bar.LookKey (a player's ticket) and the Plate finished; without
-- one, free mixing names the recipe (JobRules.named) and finishes nothing. A finished drink or a free mix shows on the
-- card for Kit.Work.Client.LineSeconds. No press can block, move or touch another player.
-- ModuleScript at ServerScriptService.DalbitWork.Jobs. Mirror of
-- studio/services/ServerScriptService/DalbitWork/Jobs.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local build = ServerStorage:WaitForChild("DalbitBuild")
local Kit = require(build:WaitForChild("Kit"))
local Plan = require(build:WaitForChild("Plan"))
local npcs = ServerScriptService:WaitForChild("DalbitNpcs")
local Service = require(npcs:WaitForChild("Service"))
local Kitchen = require(npcs:WaitForChild("Kitchen"))
local HouseRules = require(npcs:WaitForChild("HouseRules"))
local rules = ReplicatedStorage:WaitForChild("DalbitWork")
local WorkRules = require(rules:WaitForChild("WorkRules"))
local JobRules = require(rules:WaitForChild("JobRules"))
local MenuData = require(ReplicatedStorage:WaitForChild("DalbitFood"):WaitForChild("MenuData"))

local W, N, F = Kit.Work, Kit.Npc, Kit.Food
local FLOORS = Kit.Lifts.Floors
local KITCHEN = F.Kitchen

local menu = {}
for _, item in MenuData.items do
	menu[item.key] = item.class
end

-- the house's own hand on a job it covers (Service's taker key)
local COVER = table.freeze({ name = "DalbitWork.Cover" })

-- plan points as the house uses them, and the world points the prompts stand at
local PLACES = JobRules.places(Plan, HouseRules.post, N.AisleGap)
local function offerAt(p: { number }, floor: string): Vector3
	return Kit.world(p[1], p[2], FLOORS[floor].z + W.OfferHeight)
end
local KITCHEN_CENTRE = Kit.world((Plan.KITCHEN[1] + Plan.KITCHEN[3]) / 2, (Plan.KITCHEN[2] + Plan.KITCHEN[4]) / 2,
	Plan.Z_MAIN)
local RAIL = "TicketRail" -- the pass's ticket rail (Build.Service.pass's part name)

local function point(v: Vector3?): { number }?
	return v and { v.X, v.Y, v.Z }
end

local Jobs = {}
Jobs.__index = Jobs

function Jobs.new(ctx)
	local self = setmetatable({}, Jobs)
	self.ctx = ctx
	self.players = {} -- player -> its record (start)
	self.called = {} -- ticket id -> os.clock() its call ends
	self.covered = {} -- jobs the house has in hand
	self.found = nil -- station key (and RAIL) -> its BasePart
	return self
end

-- ---------------------------------------------------------------- stations

function Jobs:scan()
	local found = {}
	local dalbit = workspace:FindFirstChild("Dalbit")
	local building = dalbit and dalbit:FindFirstChild("Building")
	if building then
		local want = { [RAIL] = RAIL }
		for key, name in W.Cook.Stations do
			want[name] = key
		end
		local best = {}
		for _, d in building:GetDescendants() do
			local key = d:IsA("BasePart") and want[d.Name]
			if key then
				local dist = (d.Position - KITCHEN_CENTRE).Magnitude
				if not best[key] or dist < best[key] then
					found[key], best[key] = d, dist
				end
			end
		end
	end
	self.found = found
end

function Jobs:station(key: string): BasePart?
	if not self.found then
		self:scan()
	end
	local p = self.found[key]
	if p and not p:IsDescendantOf(workspace) then
		self:scan()
		p = self.found[key]
	end
	return p
end

-- ---------------------------------------------------------------- tables

local function modelPoint(x: Instance?): Vector3?
	if not x then
		return nil
	elseif x:IsA("BasePart") then
		return x.Position
	elseif x:IsA("Attachment") then
		return x.WorldPosition
	end
	return nil
end

-- where a ticket's tray goes: the seat it was ordered from (a player's), its table's grill or tablet place, else its
-- party's seat group (an NPC party at a lounge with neither)
function Jobs:tableAt(t): Vector3?
	if typeof(t.seat) == "Instance" and t.seat:IsA("BasePart") and t.seat.Parent then
		return t.seat.Position
	end
	local tables = self.ctx.hook("Tables")
	if tables and type(t.key) == "string" then
		local p = modelPoint(tables.partOf(t.key)) or modelPoint(tables.anchorOf(t.key))
		if p then
			return p
		end
	end
	local group = type(t.owner) == "table" and t.owner.group
	return if type(group) == "table" and typeof(group.centre) == "Vector3" then group.centre else nil
end

function Jobs:numberOf(key: any): number?
	local setting = self.ctx.hook("Setting")
	if setting and type(key) == "string" then
		local ok, n = pcall(setting.numberOf, key)
		return if ok and type(n) == "number" then n else nil
	end
	return nil
end

-- ---------------------------------------------------------------- shifts

function Jobs:start(player: Player, chip, entry)
	local verbs = {}
	for _, v in chip.jobs do
		verbs[v] = true
	end
	local p = { player = player, chip = chip, entry = entry, verbs = verbs, role = entry and entry.role or chip.role,
		zones = entry and WorkRules.zonesOf(entry, N.JobRoles, KITCHEN) }
	local post = entry and W.Posts[entry.post]
	local counter = post and JobRules.counter(Plan, post, HouseRules.post, N.CounterGap)
	if counter then
		p.counter = offerAt(counter, post.floor)
	end
	local pickup = entry and entry.pickup
	if pickup and PLACES[pickup] then
		p.pickup = offerAt(PLACES[pickup], W.Pickups[pickup])
	elseif pickup and W.Pickups[pickup] and Plan[W.CartPickup] then
		p.pickup = offerAt(Plan[W.CartPickup], W.Pickups[pickup])
	else
		p.pickup = p.counter -- a bartender with no pickup fetches at its post, as the house's
	end
	if verbs.Greet then
		local desk = W.Posts.HostDesk
		p.desk = offerAt(JobRules.counter(Plan, desk, HouseRules.post, N.CounterGap) :: { number }, desk.floor)
	end
	self.players[player] = p
end

local function queue(self)
	local k = self.ctx.kitchen()
	return k, k and k.q
end

function Jobs:drop(p, line: string?)
	p.job, p.ticket, p.cook, p.mix = nil, nil, nil, nil
	if line then
		p.line, p.lineAt = line, os.clock()
	end
end

function Jobs:stop(player: Player)
	local p = self.players[player]
	self.players[player] = nil
	local _, q = queue(self)
	if p and q then
		Service.giveBack(q, player)
	end
end

-- ---------------------------------------------------------------- offers

-- whether an open job of kind waits for the player in its zones (one it may take, its place known)
function Jobs:openOf(p, q, kind: string): (boolean, boolean)
	if not (p.zones and Service.mayTake(p.role, kind, N)) then
		return false, false
	end
	local k = self.ctx.kitchen()
	local skip = JobRules.skip(kind, { can = if kind == "Carry" then function(job)
		local t = job.ticket and Kitchen.get(k, job.ticket)
		return t ~= nil and self:tableAt(t) ~= nil
	end else nil })
	local any, glow = false, false
	local now = os.clock()
	for _, job in Service.open(q, p.zones) do
		if not skip(job) then
			any = true
			glow = glow or (job.ticket ~= nil and (self.called[job.ticket] or 0) > now)
		end
	end
	return any, glow
end

function Jobs:liftAt(): Vector3
	local lift = self.ctx.hook("ServiceLift")
	if lift and type(lift.stand) == "function" then
		local ok, at = pcall(lift.stand, Kit.Lifts.MAIN)
		if ok and typeof(at) == "CFrame" then
			return at.Position + Vector3.yAxis * W.OfferHeight
		elseif ok and typeof(at) == "Instance" and at:IsA("BasePart") then
			return at.Position + Vector3.yAxis * W.OfferHeight
		end
	end
	return offerAt(PLACES.LiftLoad, Kit.Lifts.MAIN)
end

function Jobs:offers(p)
	local k, q = queue(self)
	if not q then
		return {}
	end
	local open, glow = {}, false
	if not p.job then
		open.Cook = p.verbs.Cook and self:openOf(p, q, "Cook")
		open.Lift = p.verbs.Run and self:openOf(p, q, "Lift")
		if p.verbs.Carry then
			open.Carry, glow = self:openOf(p, q, "Carry")
		end
	end
	local ticket = p.ticket and Kitchen.get(k, p.ticket)
	local rail = self:station(RAIL)
	local at = {
		rail = rail and rail.Position,
		lift = p.verbs.Run and self:liftAt() or nil,
		pickup = p.pickup,
		bar = p.counter,
		desk = p.desk,
		table = ticket and p.job and p.job.kind == "Carry" and self:tableAt(ticket) or nil,
		station = function(key)
			local s = self:station(key)
			return s and s.Position
		end,
	}
	return JobRules.offers({ verbs = p.verbs, job = p.job, cook = p.cook, open = open, glow = glow, at = at }, W)
end

-- ---------------------------------------------------------------- the step

function Jobs:finishCover(job)
	local _, q = queue(self)
	self.covered[job] = nil
	if q and job.staff == COVER and table.find(q.jobs, job) then
		Service.finish(q, job)
	end
end

function Jobs:step(now: number)
	local k, q = queue(self)
	if not q then
		return
	end
	for _, p in self.players do
		if p.job and (p.job.done or p.job.staff ~= p.player or not table.find(q.jobs, p.job)) then
			self:drop(p) -- its party left, or the job went on without the player
		elseif p.job and WorkRules.stale(p.steppedAt, now, W) then
			Service.release(q, p.job)
			self:drop(p, W.Client.Released)
		end
		if p.line and now - p.lineAt >= W.Client.LineSeconds then
			p.line = nil
		end
		if p.result and now >= p.result.untilAt then
			p.result = nil
		end
	end
	for id, untilAt in self.called do
		if now >= untilAt then
			self.called[id] = nil
		end
	end
	-- the cover: an open ticket job only players' entries could take, the house's after CoverSeconds
	local held = self.ctx.held()
	if next(held) == nil then
		return
	end
	for _, job in table.clone(q.jobs) do
		if job.staff == nil and Service.TICKET_KINDS[job.kind] then
			local stalled = WorkRules.stalled(N.Staff, held, job.kind, job.zone, N.JobRoles, KITCHEN)
			if WorkRules.cover(job, now, W, not stalled) then
				job.staff = COVER
				self.covered[job] = true
				local t = job.ticket and Kitchen.get(k, job.ticket)
				if job.kind == "Carry" and t and t.lift and self.ctx.StaffBus.unload then
					pcall(self.ctx.StaffBus.unload, t.id)
				end
				task.delay(job.duration or N.ActTime[job.kind] or 0, self.finishCover, self, job)
			end
		end
	end
end

-- ---------------------------------------------------------------- the view

function Jobs:view(player: Player)
	local p = self.players[player]
	if not p then
		return nil
	end
	local k = self.ctx.kitchen()
	local offers = {}
	for _, o in self:offers(p) do
		local c = table.clone(o)
		c.at = point(o.at)
		table.insert(offers, c)
	end
	local ticket = k and p.ticket and Kitchen.get(k, p.ticket)
	local card
	if p.job then
		card = JobRules.card(p.job, ticket, p.cook, menu, W, F, ticket and self:numberOf(ticket.key), {
			called = p.job.kind == "Carry" and (self.called[p.ticket] or 0) > os.clock() or nil })
	elseif p.result then
		card = { verb = "Mix", dish = p.result.dish, look = p.result.look, table = p.result.table }
	end
	local pass
	if p.verbs.Plate and k then
		local ready = {}
		for _, t in Kitchen.rail(k) do
			if t.state == "Ready" then
				table.insert(ready, t)
			end
		end
		local calls = {}
		for id in self.called do
			table.insert(calls, id)
		end
		table.sort(calls)
		pass = JobRules.passCard(ready, menu, F, player.UserId, function(key)
			return self:numberOf(key)
		end, p.picked, calls)
	end
	return { offers = offers, card = card, pass = pass, mix = p.mix, line = p.line }
end

-- ---------------------------------------------------------------- presses

local function rootOf(player: Player): BasePart?
	local c = player.Character
	local r = c and c:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

local function inReach(player: Player, at: Vector3?): boolean
	local root = rootOf(player)
	return at ~= nil and root ~= nil and (root.Position - at).Magnitude <= W.StationReach + W.ReachSlack
end

function Jobs:take(p, q, kind: string, opts)
	local job = Service.takeAs(q, p.player, p.role, p.zones or {}, os.clock(), N, JobRules.skip(kind, opts))
	if job then
		p.job, p.ticket, p.steppedAt, p.result = job, job.ticket, os.clock(), nil
	end
	return job
end

function Jobs:finish(p, q, verb: string)
	if p.job and table.find(q.jobs, p.job) then
		Service.finish(q, p.job)
	end
	self:drop(p)
	self.ctx.done(p.player, verb)
end

-- the bow on the player's own body and the house's greeting over their head (as Life's host)
local function greet(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if animator and N.Anim.Bow ~= 0 then
		local anim = Instance.new("Animation")
		anim.AnimationId = "rbxassetid://" .. N.Anim.Bow
		local ok, track = pcall(animator.LoadAnimation, animator, anim)
		if ok and track then
			track.Priority = Enum.AnimationPriority.Action
			track.Looped = false
			track:Play()
		end
	end
	local house = ReplicatedStorage:FindFirstChild("DalbitHouse")
	local line = house and house:FindFirstChild("HostLine")
	local head = character and character:FindFirstChild("Head")
	if line and line:IsA("RemoteEvent") and head then
		line:FireAllClients(head)
	end
end

function Jobs:bell()
	local rail = self:station(RAIL)
	local asset = Kit.Sound.Assets[W.Pass.Bell]
	if rail and asset then
		local s = Instance.new("Sound")
		s.Name = W.Pass.Bell
		s.SoundId = "rbxassetid://" .. asset.id
		s.Volume = asset.volume or 1
		s.Parent = rail
		s.Ended:Once(function()
			s:Destroy()
		end)
		s:Play()
	end
end

function Jobs:press(p, q, k, offer)
	local verb = offer.verb
	if verb == "Cook" then
		local job = self:take(p, q, "Cook")
		local t = job and Kitchen.get(k, job.ticket)
		local method = t and JobRules.cookMethod(t, menu, W, F)
		if job and method then
			p.cook = JobRules.newCook(method)
		elseif job then
			self:finish(p, q, "Cook") -- nothing on it is cooked: done at the rail
		end
	elseif verb == "Step" then
		local ok, done = JobRules.step(p.cook, offer.step, W)
		if ok then
			p.steppedAt = os.clock()
			if done then
				self:finish(p, q, "Cook")
			end
		end
	elseif verb == "Run" then
		if self:take(p, q, "Lift") then
			self:finish(p, q, "Run")
		end
	elseif verb == "Carry" then
		local job = self:take(p, q, "Carry", { can = function(job)
			local t = job.ticket and Kitchen.get(k, job.ticket)
			return t ~= nil and self:tableAt(t) ~= nil
		end })
		local t = job and Kitchen.get(k, job.ticket)
		if t and t.lift and self.ctx.StaffBus.unload then
			pcall(self.ctx.StaffBus.unload, t.id)
		end
	elseif verb == "Deliver" then
		self:finish(p, q, "Carry")
	elseif verb == "Mix" then
		if not p.job then
			self:take(p, q, "Plate")
		end
		local t = p.job and p.ticket and Kitchen.get(k, p.ticket)
		p.mix = { drink = t and (JobRules.drinkOf(t, W) or JobRules.dish(t, menu, F)) or nil }
	elseif verb == "Greet" then
		local size = self.ctx.StaffBus.greet and self.ctx.StaffBus.greet(p.player)
		if size ~= nil then
			greet(p.player)
			self.ctx.done(p.player, "Greet")
		else
			p.line, p.lineAt = W.Client.NoGuest, os.clock()
		end
	end
end

local function validTaps(taps: any): boolean
	if type(taps) ~= "table" or #taps > W.Bar.MaxTaps then
		return false
	end
	for i, tap in taps do
		if type(i) ~= "number" or type(tap) ~= "string" or not table.find(W.Bar.BackBar, tap) then
			return false
		end
	end
	return true
end

function Jobs:request(player: Player, verb: string, a: any, b: any): boolean
	local p = self.players[player]
	local k, q = queue(self)
	if not p then
		return false
	end
	if verb == "Do" then
		if not q then
			return false
		end
		for _, o in self:offers(p) do
			if o.id == b and o.verb == a then
				if not inReach(player, o.at) then
					return false
				end
				self:press(p, q, k, o)
				return true
			end
		end
		return false
	elseif verb == "Match" then
		local rail = self:station(RAIL)
		if not (q and p.verbs.Plate and type(a) == "number" and type(b) == "number") then
			return false
		end
		if not (rail and inReach(player, rail.Position)) or not JobRules.match(a, b) then
			return false -- a wrong match takes nothing (the card flashes on the client)
		end
		local t = Kitchen.get(k, b)
		if not (t and t.state == "Ready" and t.lane == KITCHEN.Zone) then
			return false
		end
		if self:take(p, q, "Plate", { ticket = b }) then
			p.picked = b
			self:finish(p, q, "Plate")
		end
		return true
	elseif verb == "Call" then
		local rail = self:station(RAIL)
		if not (k and p.verbs.Plate and type(a) == "number" and Kitchen.get(k, a)) then
			return false
		end
		if rail and inReach(player, rail.Position) then
			self.called[a] = os.clock() + W.Pass.CallGlow
			self:bell()
			return true
		end
		return false
	elseif verb == "Mix" then
		if not (p.mix and validTaps(a) and type(b) == "string" and table.find(W.Bar.Methods, b)) then
			return false
		end
		local untilAt = os.clock() + W.Client.LineSeconds
		local t = q and p.job and p.job.kind == "Plate" and p.ticket and Kitchen.get(k, p.ticket)
		if t and p.mix.drink then
			local drink = p.mix.drink
			local look = JobRules.mix(drink, a, b, W)
			if type(t.payload) == "table" then
				t.payload[W.Bar.LookKey] = look
			end
			local number = self:numberOf(t.key)
			self:finish(p, q, "Mix")
			p.result = { dish = drink, look = look, table = number, untilAt = untilAt }
		else
			local dish, look = JobRules.named(a, b, W)
			p.mix = nil
			p.result = { dish = dish, look = look, untilAt = untilAt }
		end
		return true
	elseif verb == "Close" then
		p.mix = nil
		return true
	end
	return false
end

return Jobs
