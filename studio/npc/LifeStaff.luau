--!strict
-- The house's staff (Kit.Npc.Staff; 6b3-L, the Life split): each roster entry placed at its post (LifePlaces.place,
-- staff sharing a post spread along it) in its uniform's look (HouseRules.staffLooks), then either a server of the
-- service queue (servers, the kitchen's cooks and pass, a bartender whose roster zones cover a bar's lane: a Staff
-- machine walked by the walker loop) or anchored at its post looping its work (Kit.Npc.Work, and its errand); the host
-- is anchored too (LifeHost drives it). The sky car bays' staff (roster entries with a bay) stand at the bays' post
-- Attachments (LifeSkyCar.postings), after the rest, silently none without a post; a bay's host is its bay's greeting
-- record's (LifeSkyCar.hostPosted). A staff record is { name, entry (its roster entry), post (its place), postFloor (its
-- post's floor or staff site), npc, and for a server m (its Staff machine), since, pickup, kitchen, bar, want, ... };
-- S.staff holds them all, S.servers the servers.
--
--   LifeStaff.spawnStaff()        -- build the roster, SpawnGap apart (its own thread at start)
--   LifeStaff.serverStep(s, now)  -- a server's step in the pass: its walk's report (Staff.handle), the machine's update
--                                 -- (an order's event to its party), a new walk to its goal (serverWant), the tray off
--                                 -- the service car at the pickup, a grill helped now and then (FoodBus.help), a table
--                                 -- job's held prop and the trays it carries (LifeJobs.holdStep), its animation
--                                 -- (serverAnim), its carry and busy attributes, written on a change (a table job's
--                                 -- thing or trays in hand count as carrying)
--   LifeStaff.jobGroup(job)       -- the seat group a job is at: its party's, a player's ticket's or the visited one's
--   LifeStaff.serverWant(s, goal), serverAnim(s) -- a server's walk for its state's goal (a table job's: nearest its
--                                 -- spot first, LifeJobs.spotAt; a seatless group's stands; on a floor or site with a
--                                 -- route, FoodBus.route's way to the table, the pickup and the post), and its animation
--                                 -- (CarryTray with a table job's thing in hand, StaffAct[kind] acting)
--   LifeStaff.workLoop(r), staffMain(r, look), zoneSet(list) -- a posted worker's loop, a staff member's thread, a set
-- Kit values: Kit.Npc (Staff, BuildRetry, Work, Errands, JobRoles, StaffAct, ActTime, CarryAttribute, BusyAttribute, Once,
-- ServeGap, StandStep, NarrowVenues, SpotReach, SitReach, SpawnGap), Kit.Food.Kitchen (Bar.Role, Zone, Slots,
-- CarryTrays), Kit.Food.Table.HelpChance.
-- Mirror of studio/npc/LifeStaff.luau in the project folder.

local BuildRetry = require("./BuildRetry")
local TrayCarry = require("./TrayCarry")
local D = require("./LifeDeps")
local S = require("./LifeState")
local N = require("./LifeNames")
local LifeGeo = require("./LifeGeo")
local LifeLinks = require("./LifeLinks")
local LifePlaces = require("./LifePlaces")
local LifeBodies = require("./LifeBodies")
local LifeWalk = require("./LifeWalk")
local LifeWalkers = require("./LifeWalkers")
local LifeWalkerTick = require("./LifeWalkerTick")
local Food = require("./LifeFood")
local LifeJobs = require("./LifeJobs")
local TableJobs = require("./TableJobs")
local LifeSpeech = require("./LifeSpeech")
local ServeSpot = require("./ServeSpot")
local LifeSkyCar = require("./LifeSkyCar")

local Kit, Machine, Staff, HouseLooks = D.Kit, D.Machine, D.Staff, D.HouseLooks
local NpcBody, NpcWalk, HouseRules = D.NpcBody, D.NpcWalk, D.HouseRules
local Kitchen, FoodBus = D.Kitchen, D.FoodBus
local C = Kit.Npc
local MAIN = Kit.Lifts.MAIN
local Want, What = N.Want, N.What
local hold, facing, animate, setAction = NpcBody.hold, NpcBody.facing, NpcBody.animate, NpcBody.setAction
local flat = LifeGeo.flat
local find = LifeGeo.find
local POSTS, PICKUPS, place = LifePlaces.POSTS, LifePlaces.PICKUPS, LifePlaces.place
local makeBody, overlay, wholeTrack = LifeBodies.makeBody, LifeBodies.overlay, LifeBodies.wholeTrack
local go, setOnto, face = LifeWalk.go, LifeWalk.setOnto, LifeWalk.face
local animateOnly = LifeWalkers.animateOnly

-- a party (Machine's record), a guest, a server and a want: loose records many Life modules add fields to
type Party = any
type Member = any
type Staffer = any
type WantRecord = any

local LifeStaff = {}

local grillWarned: { [string]: number } = {}

-- the skip a server's job taking adds while a player on shift could take a GrillFor (FoodBus.grillStaff): nil otherwise
local function grillPassOver(now: number): ((any) -> boolean)?
	local staffOn = FoodBus.grillStaff
	if staffOn == nil or not staffOn() then
		return nil
	end
	local cover = FoodBus.grillCoverSeconds
	if cover == nil then
		if TableJobs.warnDue(grillWarned, "cover", now, C.JobWarnGap) then
			warn(
				"LifeStaff: FoodBus.grillStaff is set but FoodBus.grillCoverSeconds is not: servers take a GrillFor at once"
			)
		end
		return nil
	end
	return function(job: any): boolean
		return TableJobs.skipGrillFor(job, now, true, cover)
	end
end

-- the roles that work the kitchen's line and pass (Kit.Npc.JobRoles' Cook and Plate takers but the bars' own)
local KITCHEN_ROLES: { [string]: boolean } = {}
for _, kind in { N.Job.Cook, N.Job.Plate } do
	for role in C.JobRoles[kind] do
		if role ~= Food.FOOD.Bar.Role then
			KITCHEN_ROLES[role] = true
		end
	end
end

-- the seat group a job is at: its party's, a player's ticket's or the visited one's
local function jobGroup(job: any): any
	if type(job.party) == "table" then
		return job.party.group
	end
	return (job.ticket and S.ticketGroup[job.ticket]) or S.visitGroup[job.party]
end

-- a server's walk for its state's goal; every one halts (walkWant's halt) once a newer want replaces it, which happens
-- only when the server's state changes, so a server turning for a bill (Staff's preemption) leaves its walk at once
local function serverWant(s: Staffer, goal: string): WantRecord
	local postFloor = s.postFloor
	-- a job that JobGiveUp walks failed to reach (Staff.mustReach): a walk to its pickup, the lift or its table that
	-- gives up too sets the server onto the place, so the job is served
	local mustReach = s.m.job ~= nil and Staff.mustReach(s.m.job, C)
	-- where it stands (a floor, or a staff site: the park's) and, there, the route's way to a point (FoodBus.route:
	-- the park's over the stepping stones, never through the pool), else nil for pathfinding
	local here = LifeGeo.floorAt(s.npc.root.Position)
	local function routeTo(to: Vector3): (any, any)
		return FoodBus.route(here, s.npc, s.npc.root.Position, to)
	end
	if goal == N.Goal.Pickup then
		local path, hops = routeTo(s.pickup)
		return {
			kind = Want.Walk,
			points = { s.pickup },
			reach = C.SpotReach,
			what = What.Pickup,
			halt = true,
			reset = mustReach or nil,
			path = path,
			hops = hops,
		}
	elseif goal == N.Goal.Ride then
		-- up from the kitchen's floor: with a ride-along tray (s.m.ride its ticket) from the lift, where it loaded, to the
		-- tray's floor; for a ride-along Bill (no ticket) by the landing, to the bill's floor (job.ride)
		local t = s.m.ride and Kitchen.get(S.kitchen, s.m.ride)
		local to = if s.m.ride then t and t.floor else s.m.job and s.m.job.ride
		return {
			kind = Want.Ride,
			from = MAIN,
			to = to or LifeGeo.floorAt(s.npc.root.Position),
			ticket = s.m.ride,
			landing = s.m.ride == nil,
		}
	elseif goal == N.Goal.Post and s.m.away and here ~= postFloor then
		-- home from the floor it rode to
		return { kind = Want.Ride, from = here, to = postFloor, home = true }
	elseif goal == N.Goal.Post then
		local path, hops = routeTo(s.post.at)
		return {
			kind = Want.Walk,
			points = { s.post.at },
			reach = C.SpotReach,
			reset = true,
			face = s.post.face,
			what = What.Post,
			halt = true,
			path = path,
			hops = hops,
		}
	elseif goal == N.Goal.Lift then
		return {
			kind = Want.Walk,
			points = { LifePlaces.liftLoad() },
			reach = C.SpotReach,
			what = What.Lift,
			halt = true,
			reset = mustReach or nil,
		}
	end
	-- the table, the job's party's or the visited one: behind its seats (ServeGap past the back of each seat's chair,
	-- else past its Seat's own back face where only that has room: ServeSpot.reaches, the first where a body fits,
	-- NpcWalk.floorBy and clear), by turns with the seats' own approaches (a wall-backed booth or bench has no floor
	-- behind), each kind nearest first; those with room for the walk's path agent (a 2 * AgentRadius box clear, so
	-- the walk on from there finds a path) before those with room for a body alone. Every point is on the diners' own
	-- level: none more than StandStep below the highest of the seat's approaches (behind a raised platform's seats, the
	-- jeongja's maru, the floor below its railing is not a place to serve from). A table job at a spot (C6) takes the
	-- points nearest its spot first and faces it (LifeJobs.spotAt). A table with no seats (an Open table's group from
	-- LifeJobs) brings its stands, the floor points round its extent, taken as approaches
	local job = s.m.job
	local group = job and jobGroup(job)
	local spot = job and LifeJobs.spotAt(job)
	local behind, beside = {}, {}
	if group then
		for _, seat in group.seats do
			local back = flat(seat.CFrame.LookVector)
			if back.Magnitude > 1e-3 and seat.Parent then
				local near = NpcWalk.approaches(seat, S.cfg)
				local level = -math.huge
				for _, a in near do
					if a then
						level = math.max(level, a.Y)
					end
				end
				local function onLevel(p: Vector3): boolean
					return p.Y >= level - C.StandStep
				end
				for _, reach in ServeSpot.reaches(seat) do
					local p = NpcWalk.floorBy(seat, -back.Unit * (reach + C.ServeGap), S.cfg)
					if p and onLevel(p) and NpcWalk.clear(p, S.cfg) then
						table.insert(behind, p)
						break
					end
				end
				for _, a in near do
					if a and onLevel(a) then
						table.insert(beside, a)
					end
				end
			end
		end
		if group.stands ~= nil then
			for _, p in group.stands do
				table.insert(beside, p)
			end
		end
		local from = spot or s.npc.root.Position
		local function nearer(a: Vector3, b: Vector3): boolean
			return (a - from).Magnitude < (b - from).Magnitude
		end
		table.sort(behind, nearer)
		table.sort(beside, nearer)
	end
	local wide = 2 * (if group and C.NarrowVenues[group.venue] then S.narrowCfg else S.cfg).AgentRadius
	local function split(list)
		local roomy, tight = {}, {}
		for _, p in list do
			table.insert(if NpcWalk.clear(p, S.cfg, wide) then roomy else tight, p)
		end
		return roomy, tight
	end
	local behindRoomy, behindTight = split(behind)
	local besideRoomy, besideTight = split(beside)
	local points = HouseRules.interleave(behindRoomy, besideRoomy)
	for _, p in HouseRules.interleave(behindTight, besideTight) do
		table.insert(points, p)
	end
	-- on a floor with a route (FoodBus.setRoute) the walk follows it; off its post's floor (a rider), or on a job that
	-- must be reached, a walk that gives up is set onto its first point, so a ridden tray or that job is always served
	local path, hops = nil, nil
	if points[1] then
		path, hops = routeTo(points[1])
	end
	return {
		kind = Want.Walk,
		points = points,
		reach = C.SitReach,
		to = group and group.venue,
		face = spot or (group and group.centre),
		what = What.Table,
		halt = true,
		reset = here ~= postFloor or mustReach or nil,
		path = path,
		hops = hops,
	}
end

-- the animation over a server's walk or stand: the tray from the pickup to the table, the tablet while acting
local function serverAnim(s: Staffer): string?
	local job = s.m.job
	if s.kitchen or (s.bar and (s.m.state == N.Server.AtPost or Staff.acting(s.m) == N.Job.Plate)) then
		-- a cook and the pass: what they act on, the tray to the lift, else their Work loop as the idle fill; a
		-- bartender the same at its post (its Plate is the make); walking a drink out it animates as a server
		local acting, work = Staff.acting(s.m), C.Work[s.entry.work]
		if acting == N.Job.Plate and s.plateSince ~= s.m.since then
			s.plateSince, s.plateAnim = s.m.since, Machine.pick(work.anims, S.rng)
		end
		if acting == N.Job.Cook or acting == N.Job.Plate then
			return if acting == N.Job.Cook then N.Anim.Cook else s.plateAnim
		elseif acting == N.Job.Lift then
			return C.StaffAct.Lift
		elseif s.m.state == N.Server.ToLift then
			return N.Anim.CarryTray
		elseif os.clock() >= (s.fillUntil or 0) then
			s.fillAnim, s.fillUntil =
				Machine.pick(work.anims, S.rng), os.clock() + S.rng:NextNumber(work.gap[1], work.gap[2])
		end
		return s.fillAnim
	end
	if (Staff.held(s.m) ~= nil or LifeJobs.holdsTrays(s)) and s.m.state ~= N.Server.Acting then
		return N.Anim.CarryTray -- a table job's thing or its trays in hand (LifeJobs), to the table or back to its post
	end
	if not job then
		return nil
	end
	if os.clock() < (s.unloadUntil or 0) then
		return C.StaffAct.Unload -- taking its tray off the service car at the pickup
	elseif s.m.state == N.Server.Acting then
		return C.StaffAct[job.kind]
	elseif job.kind == N.Job.Carry or job.kind == N.Job.Lift then
		return if s.m.state == N.Server.ToTable or s.m.state == N.Server.ToLift then N.Anim.CarryTray else nil
	end
	return nil
end

-- a staff mark (true while on, else no attribute), written only when it changes, as the pass runs every ControlTick
local function markIf(model: Model, name: string, on: boolean)
	local value = if on then true else nil
	if model:GetAttribute(name) ~= value then
		model:SetAttribute(name, value)
	end
end

local function serverStep(s: Staffer, now: number)
	if s.npc.model.Parent == nil then
		return
	end
	-- the walk the machine waits on reports
	local w = s.want
	if w and w.done and w.since == s.m.since then
		s.want = nil
		local job = s.m.job
		Staff.handle(s.m, if w.ok then N.StaffEvent.Arrived else N.StaffEvent.Failed, now, S.q, C)
		if not w.ok and job ~= nil and job.fails == C.JobGiveUp then
			-- once per job: its count reaches the limit once
			local party = if type(job.party) == "table" then job.party.id else job.party
			warn(
				string.format(
					"Life: a %s job (party %s) failed %d walks: its next taker is set onto the place if its walk fails",
					tostring(job.kind),
					tostring(party),
					job.fails
				)
			)
		end
	end
	local acted = if s.m.state == N.Server.Acting then s.m.job else nil -- a Carry whose act ends sets its trays down
	local done = Staff.update(s.m, S.q, now, C, grillPassOver(now))
	if done and S.partySet[done.party] then
		Machine.handle(done.party, done.event, now, C, S.rng)
	end
	-- the machine moved on: a new walk to its goal, if it has one
	if s.m.since ~= s.since then
		s.since = s.m.since
		if s.m.state == N.Server.ToTable and #s.m.carry > 1 then
			-- two trays: the nearer table's first
			local best, bestD = nil, math.huge
			for _, j in s.m.carry do
				local g = jobGroup(j)
				local d = g and (g.centre - s.npc.root.Position).Magnitude or math.huge
				if d < bestD then
					best, bestD = j, d
				end
			end
			if best then
				Staff.aim(s.m, best)
			end
		end
		-- at the pickup (waiting there for the car, or leaving it with the trays): a tray on the car's rack is asked off,
		-- and the unload plays as the server leaves with a lower-floor tray
		if
			(s.prevState == N.Server.ToPickup or s.prevState == N.Server.AtPickup or s.prevState == N.Server.Riding)
			and LifeLinks.liftCar()
		then
			for _, j in s.m.carry do
				local t = j.ticket and Kitchen.get(S.kitchen, j.ticket)
				if t and t.lift and s.m.state == N.Server.ToTable then
					s.unloadUntil = os.clock() + C.ActTime.Lift
				end
				if t and S.aboard[t.id] then
					S.toUnload[t.id] = true -- kitchenStep takes it off the rack, calling the car till it can
				end
			end
		end
		s.prevState = s.m.state
		LifeSpeech.speakJob(s) -- the job's line in a chat bubble, as it begins acting on it
		local goal = Staff.goal(s.m)
		s.want = goal and serverWant(s, goal) or nil
		if s.want then
			s.want.since = s.m.since
		end
	end
	-- a server acting at a grill table now and then takes a long-done piece there onto a diner's plate (FoodBus.help)
	if
		FoodBus.help
		and not s.kitchen
		and s.m.state == N.Server.Acting
		and s.m.job
		and s.m.job.kind ~= N.Job.Lift
		and s.m.job.kind ~= N.Job.Plate
		and s.helped ~= s.m.since
	then
		s.helped = s.m.since
		local g = s.m.job and jobGroup(s.m.job)
		local keyOf = FoodBus.keyOf
		local key = if g and keyOf then keyOf(g.seats[1]) else nil
		if key and S.rng:NextNumber() < Kit.Food.Table.HelpChance then
			(FoodBus.help :: any)(key)
		end
	end
	-- what it holds on a table job (Staff.held), and the trays it carries (TrayCarry), in its hand
	LifeJobs.holdStep(s, acted)
	-- a once-off act plays once per state (overlay replays a once-off it is handed again)
	local anim = serverAnim(s)
	local key = if anim and C.Once[anim] then anim .. N.Key.Sep .. tostring(s.m.since) else nil
	if not key or key ~= s.onceKey then
		s.onceKey = key
		overlay(s.npc, anim)
	end
	-- a tray in hand, from the job (a Carry walked to its table, a tray walked to the lift), whatever the animation (the
	-- unload's plays as it leaves the pickup): right of way among the walkers
	local carrying = (s.m.state == N.Server.ToTable and #s.m.carry > 0)
		or (s.m.state == N.Server.ToLift and s.m.job ~= nil)
		or ((Staff.held(s.m) ~= nil or LifeJobs.holdsTrays(s)) and s.m.state ~= N.Server.Acting)
	markIf(s.npc.model, C.CarryAttribute, carrying)
	-- a server acting at a table, a cook at the line, the pass at its counter: a standing obstacle to the walkers
	markIf(s.npc.model, C.BusyAttribute, Staff.acting(s.m) ~= nil)
end

local function zoneSet(list: { string }): { [string]: boolean }
	local out = {}
	for _, z in list do
		out[z] = true
	end
	return out
end

-- a posted worker's loop (Kit.Npc.Work): its animations by weight, each for a gap; after a pick, a worker whose errand
-- is on (Kit.Npc.Errands) walks it at the errand's chance
local function workLoop(r: Staffer)
	local work = C.Work[r.entry.work]
	if not work then
		return
	end
	local errand = work.errand and C.Errands[work.errand]
	local pickupSpec = errand and PICKUPS[errand.pickup]
	local pickup = pickupSpec and place(pickupSpec, 1, 1, nil, r.name).at
	-- the errand (Kit.Npc.Errands; a walk not tied to an order): a seat of one of its targets (picked evenly, then a seat
	-- at random); from the post to the pickup, then carrying to the seat's first approach, a stay facing it, back to the
	-- pickup and to the post (set onto it if that walk gives up), held there again. The legs between the post and the
	-- pickup walk straight where no path is found (the cart's strip is narrower than the path agent)
	local function errandWalk()
		local t = errand.targets[S.rng:NextInteger(1, #errand.targets)]
		local folder = find(S.building, t.zone)
		local seats = {}
		for _, d in if folder then folder:GetDescendants() else {} do
			if d:IsA("Seat") then
				local holder, node = d, d.Parent
				while node and node ~= folder do
					if node:IsA("Model") then
						holder = node
					end
					node = node.Parent
				end
				if not t.holder or string.match(holder.Name, t.holder) then
					table.insert(seats, d)
				end
			end
		end
		if #seats == 0 then
			return
		end
		local seat = seats[S.rng:NextInteger(1, #seats)]
		local points = NpcWalk.approaches(seat, S.cfg)
		if #points == 0 then
			return
		end
		local npc = r.npc
		overlay(npc, nil)
		hold(npc, false)
		go(r, pickup, C.SpotReach, nil, nil, nil, nil, true)
		overlay(npc, errand.carry)
		if go(r, points[1], C.SitReach) then
			face(r, seat.Position)
			overlay(npc, nil)
			task.wait(errand.stay)
		end
		overlay(npc, nil)
		go(r, pickup, C.SpotReach)
		if not go(r, r.post.at, C.SpotReach, nil, nil, nil, nil, true) then
			setOnto(r, r.post.at, r.post.face, "its errand's walk back gave up")
		end
		face(r, r.post.face)
		hold(npc, true)
		animate(npc)
	end
	local current = nil
	r.npc.model:SetAttribute(C.BusyAttribute, true) -- working its post: a standing obstacle to the walkers
	while S.alive and r.npc.model.Parent do
		-- a player stands in for it (StaffBus): no work till it is back at its post
		if r.retired == true or r.returning == true then
			task.wait(C.Tick)
			continue
		end
		local name = if work.rotate
			then HouseRules.pickOther(work.anims, current, S.rng)
			else Machine.pick(work.anims, S.rng)
		current = name
		if work.whole then
			setAction(r.npc, name and wholeTrack(r.npc, name))
		else
			overlay(r.npc, name)
		end
		task.wait(S.rng:NextNumber(work.gap[1], work.gap[2]))
		if errand and errand.on and pickup and S.rng:NextNumber() < errand.chance then
			local ok: boolean, err: unknown = pcall(errandWalk)
			if not ok then
				warn("Life: " .. tostring(r.name) .. "'s errand: " .. tostring(err))
			end
			current = nil
		end
	end
end

local function enterPost(r: Staffer, look: any): boolean
	local npc = makeBody(look, r.name, N.Group.Staff)
	if not npc then
		return false
	end
	if not S.alive then
		npc.model:Destroy()
		return false
	end
	local ok, err = pcall(NpcBody.enter, npc, facing(r.post.at, r.post.face), S.house)
	if not ok or not S.alive or npc.model.Parent == nil then
		warn("Life: " .. tostring(r.name) .. " could not enter: " .. tostring(err))
		npc.model:Destroy()
		return false
	end
	r.npc = npc
	return true
end

local function postWorker(r: Staffer)
	local npc = r.npc
	local e = r.entry
	-- a bartender whose roster zones cover a bar's lane works the queue there; one with none keeps its work loop
	local bar = e.role == Food.FOOD.Bar.Role and e.zones ~= nil
	if e.role == N.Role.Server or KITCHEN_ROLES[e.role] or bar then
		hold(npc, false)
		local zones = zoneSet(e.zones or {})
		if KITCHEN_ROLES[e.role] or e.runner then
			zones[Food.FOOD.Zone] = true
		end
		r.kitchen = KITCHEN_ROLES[e.role]
		r.bar = bar
		r.m = Staff.new(
			r,
			e.role,
			zones,
			os.clock(),
			Food.FOOD.Slots[e.role],
			if r.kitchen then nil else Food.FOOD.CarryTrays
		)
		r.since = r.m.since
		local pickup = PICKUPS[e.pickup]
		local pickupPlace = if pickup then place(pickup, 1, 1, nil, r.name) else r.post
		r.pickup, r.pickupOut = pickupPlace.at, pickupPlace.out
		table.insert(S.servers, r)
		Food.refresh()
		LifeWalkerTick.run(r, animateOnly, LifeWalkers.runWant)
	else
		hold(npc, true)
		animate(npc)
		if e.role == N.Role.Host and e.bay ~= nil then
			LifeSkyCar.hostPosted(r)
		elseif e.role == N.Role.Host then
			S.host.npc, S.host.record = npc, r
		else
			workLoop(r)
		end
	end
end

-- A single thread owns the post across retries. A lost queue worker returns its jobs before rebuilding.
local function staffMain(r: Staffer, look: any)
	local retry = C.BuildRetry
	local function alive(): boolean
		return S.alive and not r.dead
	end
	local function enter(): boolean
		return enterPost(r, look)
	end
	while alive() do
		if not BuildRetry.post(retry.Tries, retry.Gap, alive, enter, task.wait) then
			if alive() and r.m then
				Food.postEmpty(r.m)
			end
			return
		end
		postWorker(r)
		if not r.m or not alive() then
			return
		end
		while r.retired and alive() do
			task.wait(C.Tick)
		end
		if not alive() then
			return
		end
		local index = table.find(S.servers, r)
		if index then
			table.remove(S.servers, index)
		end
		D.Service.giveBack(S.q, r)
		if r.trayHand then
			TrayCarry.handStep(r.trayHand, r, { tickets = {}, lift = false, atPost = true }, S.trays, S.trayOps)
		end
		r.npc, r.want, r.prevState, r.trayHand = nil, nil, nil, nil
		Food.refresh()
	end
end

local function spawnStaff()
	-- per post key: its staff count, how many are placed, and the plan points given out on it (place's taken)
	local counts: { [string]: number }, seen: { [string]: number }, given: { [string]: { any } } = {}, {}, {}
	for _, e in C.Staff do
		if e.bay == nil then
			counts[e.post] = (counts[e.post] or 0) + 1
		end
	end
	-- each uniform's looks in roster order, worn again past the last by the staff furthest from its wearers
	local lookOf = HouseRules.staffLooks(C.Staff, function(key)
		local pool = HouseLooks.STAFF[key]
		return if pool then #pool else 0
	end, function(e)
		local spec = POSTS[e.post]
		return { post = e.post, floor = spec and spec.floor }
	end)
	-- the servers' pickups count as given out on their posts' keys, so no post lands on a pickup
	for _, e in C.Staff do
		local pickup = PICKUPS[e.pickup]
		if pickup and not given[e.post] then
			given[e.post] = { place(pickup, 1, 1, nil, e.name).plan }
		end
	end
	for idx, e in C.Staff do
		local spec = POSTS[e.post]
		if e.bay ~= nil then
			continue -- a sky car bay's: posted at its bay's post below
		elseif not spec then
			warn("Life: no post " .. tostring(e.post) .. " for " .. tostring(e.name))
			continue
		end
		seen[e.post] = (seen[e.post] or 0) + 1
		given[e.post] = given[e.post] or {}
		local post = place(spec, seen[e.post], counts[e.post], given[e.post], e.name)
		local pool, k = HouseLooks.STAFF[e.look], lookOf[idx]
		local look = if pool and k then pool[k] else nil
		local r = { name = e.name, entry = e, post = post, postFloor = spec.floor }
		table.insert(S.staff, r)
		task.spawn(staffMain, r, look)
		task.wait(C.SpawnGap)
	end
	-- the sky car bays' host and bartender at their posts, in the uniform of the roster entry each is or copies
	for _, b in LifeSkyCar.postings() do
		local idx = table.find(C.Staff, b.source)
		local pool = if b.entry.look then HouseLooks.STAFF[b.entry.look] else nil
		local k = if idx ~= nil then lookOf[idx] else nil
		local look = if pool and k then pool[k] else nil
		local r =
			{ name = b.entry.name, entry = b.entry, post = place(b.spec, 1, 1, nil, b.entry.name), postFloor = b.floor }
		table.insert(S.staff, r)
		task.spawn(staffMain, r, look)
		task.wait(C.SpawnGap)
	end
end

LifeStaff.jobGroup = jobGroup
LifeStaff.serverWant = serverWant
LifeStaff.serverAnim = serverAnim
LifeStaff.serverStep = serverStep
LifeStaff.zoneSet = zoneSet
LifeStaff.workLoop = workLoop
LifeStaff.staffMain = staffMain
LifeStaff.spawnStaff = spawnStaff

return LifeStaff
