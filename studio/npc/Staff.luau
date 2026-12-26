--!strict
-- The staff's state machines (phase 6a, extended in 6b1): servers, cooks and the pass working the service queue, and
-- the host greeting arrivals. Pure Luau, no Roblox API: the runtime walks and animates, reports arrivals as events,
-- and passes the time in. The rest of the staff (bartenders, the hall DJ, ECLIPSE's coat check, security and VIP host)
-- keep their posts and need no machine: the runtime loops their work animations there.
--
-- A worker has a role (Server, Cook, Pass) and covers some zones. At its post it takes the best open job in them that
-- its role may take (Service.takeAs; cfg.JobRoles). What it does with the job depends on the kind:
--   Order, Bill, Visit  straight to the table (a Visit finishes with no party event); a ride-along Bill (job.ride: the
--                       Kit.Lifts floor of a table no server there covers, posted in the ride-along servers' area)
--                       first rides the service car up there (Riding with no tray, s.ride nil, away), then walks to
--                       the table once it stands on that floor; dropped on the way (a new CHECK, the guest left) it
--                       goes home once it has landed
--   Carry               first to its pickup for the tray (the kitchen pass on the main floor, the service lift
--                       downstairs; the job is posted once the tray is ready there, or for a tray riding the service
--                       car as it boards, marked waiting: the taker then waits at the pickup (AtPickup) till Kitchen
--                       clears job.waiting at the car's report), then to the table. At the
--                       pickup it takes a second ready Carry for the same area if it carries two (trays), and
--                       serves both tables in one walk, finishing each as it serves it (Staff.aim picks the
--                       nearer first). A table it cannot reach gives only that tray back
--   Lift                to the service lift on 151 to load the tray, then back; a ride-along Lift (job.ride: the
--                       tray goes to a floor whose trays a server rides with, Kitchen.ride) instead rides the
--                       service car with it (Riding: the runtime's ride, its goal "Ride", reports Arrived once the
--                       worker stands on the tray's floor). Kitchen posts the tray's Carry as the load ends, already
--                       taken by this worker; Riding adopts it and goes on to the table once it has landed and the
--                       car has reported the tray (job.waiting cleared). A worker that rode is away (s.away) until it
--                       is back at its post: its Returning is the runtime's way home (a walk to the landing, the ride
--                       down, the walk to its post), and nothing preempts it while away. Landed with no Carry (its
--                       ticket was dropped on the way) it goes home
--   Cook, Plate         acts at its post and stays there (a cook at the line, the pass at the pass), up to its
--                       slots at once (a line cook works several pans; Staff.new's slots, 1 by default)
--   WipeSpill, EmptyScrap, ClearPot, ClearOpenTable, CollectEmpties  the table's own jobs (C6): straight to the table
--                       (the runtime walks to the job's spot there), and as an Order; a ride-along one (job.ride)
--                       rides first as a Bill. EmptyScrap and ClearPot walk back to the post holding what they took
--                       away (s.held, used)
--   SwapGrate, ReplaceWater  first to its pickup, where it takes the clean grate or the full bottle (s.held, fresh),
--                       then to the table, acting there (the swap, the bottle set down), then back to its post holding
--                       the old one (s.held, used), put down at its post
-- Preemption (cfg.Priority, Kit.Npc.Priority): a worker with nothing in hand and not acting (walking to its pickup or
-- waiting there for a riding tray, no tray picked up yet; walking to a table for an Order, Bill or Visit; walking back
-- to its post) takes a waiting job it may take that is above both cfg.Priority.Player and the job it holds (a guest's
-- bill); the job it held goes back open as it was (Service.release). A player's ticket turns nobody: it goes first at
-- the next take, and turning walkers for it would starve the NPCs' trays at a full house. A worker holding a table job's
-- thing (s.held) is never turned. Jobs at the post (Cook,
-- Plate) and ones in its cooldown are not taken this way. Without cfg.Priority nobody is turned. A worker away on
-- another floor after a ride, or riding there (Riding, a ride-along Lift's or Bill's), is never turned.
-- It acts for the job's duration, or cfg.ActTime[kind], finishes the job (a party's job sends the party its event;
-- a ticket's step is seen finished by Kitchen) and walks back to its post. A walk that fails gives the job back for
-- another taker, and this worker passes it over for cfg.JobCooldown seconds (when set), so a place it cannot reach
-- does not hold it from the newer jobs. Every failed walk counts on the job (job.fails, whoever walked); once it has
-- cfg.JobGiveUp of them (when set) the job must be reached (Staff.mustReach): the runtime sets its next taker onto the
-- place when that walk gives up too, as it does a rider off its post's floor, so the job is served, never retried
-- forever or dropped; a job gone meanwhile (its party moved on, its ticket dropped, the queue
-- replaced on a new Building) is abandoned on the way or in its act at a table or the lift, which ends then: a gone
-- Carry's ticket id never reads as one this worker still carries.
--   AtPost -> ToTable -> Acting -> Returning -> AtPost                 (Order, Bill, Visit)
--   AtPost -> Riding -> ToTable -> Acting -> Returning -> AtPost       (a ride-along Bill, also turned to from a walk)
--   AtPost -> ToPickup [-> AtPickup] -> ToTable -> Acting -> Returning -> AtPost     (Carry)
--   AtPost -> ToLift -> Acting -> Returning -> AtPost                  (Lift)
--   AtPost -> ToLift -> Acting -> Riding -> ToTable -> Acting -> Returning -> AtPost    (a ride-along Lift)
--   AtPost -> Acting -> AtPost                                         (Cook, Plate)
--   AtPost -> ToTable -> Acting -> Returning -> AtPost                 (WipeSpill, EmptyScrap, ClearPot, ClearOpenTable,
--                                                                      CollectEmpties)
--   AtPost -> ToPickup -> ToTable -> Acting -> Returning -> AtPost     (SwapGrate, ReplaceWater)
--
-- The host keeps a queue of arrivals (parties and, by the user's round 3, possibly players) at the host desk and
-- greets them in turn, cfg.GreetTime seconds each; a party greeted gets its Greeted.
--
--   Staff.new(id, role, zones, now, slots, trays) -- zones: a set { [zone] = true }; slots: jobs done at the post
--                                        -- at once; trays: Carry jobs taken on one trip (default 1)
--   Staff.newServer(id, zones, now)      -- Staff.new with the role Server
--   Staff.update(s, q, now, cfg, passOver?) -- moves a worker on by the queue and its timers; returns { party, event }.
--                                        -- passOver(job), when given, is a further skip on every job it would take
--                                        -- when it finished a party's job (send event to that party), else nil
--   Staff.handle(s, event, now, q, cfg)  -- Arrived or Failed for the worker's walk; true when the state changed
--                                        -- (a Failed walk with a job counts on it: job.fails)
--   Staff.mustReach(job, cfg)            -- true once job has cfg.JobGiveUp failed walks (false without JobGiveUp):
--                                        -- its walk is set onto its place when it gives up
--   Staff.goal(s)                        -- where the worker is going: Pickup, Lift, Table, Post, Ride (the
--                                        -- service car's ride: with a ride-along tray, s.ride its ticket id, to the
--                                        -- tray's floor; for a ride-along Bill, s.ride nil, to s.job.ride), or nil
--   Staff.aim(s, job)                    -- of the trays it carries (s.carry, at most s.trays), the one it serves next:
--                                        -- the runtime calls it when the worker enters ToTable, with the table nearest
--   Staff.acting(s)                      -- the kind of the job it is acting on (Cook at the line, Plate at the pass,
--                                        -- Order at a table...), or nil when it is not acting; s.acts lists the jobs
--                                        -- it works at the post (s.job is the first)
--   Staff.held(s)                        -- what it holds on a table job: the job's kind and whether it is what it
--                                        -- took away (true) or fresh from the pickup (false); nil, false when nothing
--   Staff.fetches(kind)                  -- whether a job of kind starts with a fetch at the pickup (it never rides)
--   Staff.STATE, Staff.EVENT, Staff.GOAL -- its states, the walk's events (Arrived, Failed) and the goals, by name
--   Staff.newHost(now)
--   Staff.arrive(h, key, party)          -- queues an arrival (party: a record or id, or nil for a player)
--   Staff.crossCore(h, key, holder, wasInside, inside, atDesk) -- queue a guest exiting onto the hall
--   Staff.pruneHost(h, holder, waiting) -- discard stale and self greetings, including the current one
--   Staff.takeGuest(h, holder, waiting, serve) -- next valid guest's size, zero for a player, nil for none
--   Staff.leave(h, key)                  -- drops an arrival that went on without a greeting
--   Staff.updateHost(h, now, cfg)        -- the host's next greeting; returns { key, party } when one ends, else nil
-- Mirror of studio/npc/Staff.luau in the project folder.
local Service = require(if script then script.Parent.Service else "./Service") :: any

local Staff = {}

local function keyed(list: { string }): { [string]: string }
	local out: { [string]: string } = {}
	for _, name in list do
		out[name] = name
	end
	return table.freeze(out)
end

local KIND = Service.KIND
local STATE =
	keyed({ "AtPost", "ToPickup", "AtPickup", "ToTable", "ToLift", "Acting", "Returning", "Riding", "Greeting" })
local EVENT = keyed({ "Arrived", "Failed" })
local GOAL = keyed({ "Pickup", "Lift", "Table", "Post", "Ride" })
local ROLE = keyed({ "Server" })
Staff.STATE = STATE
Staff.EVENT = EVENT
Staff.GOAL = GOAL

-- what a worker holds on a table job (C6): the kind's thing, fresh from the pickup (used false) or taken away (true)
export type Held = { kind: string, used: boolean }
export type Server = {
	id: any,
	role: string,
	zones: { [string]: boolean },
	state: string,
	job: any?,
	since: number,
	deadline: number?,
	cooldown: { [any]: number },
	slots: number,
	acts: { { job: any, deadline: number } },
	trays: number,
	carry: { any },
	ride: number?,
	landed: boolean?,
	away: boolean?,
	held: Held?,
}
type Arrival = { key: any, party: any }
export type Host = {
	queue: { Arrival },
	current: Arrival?,
	deadline: number?,
	state: string,
}

local function enter(s: Server, state: string, now: number, timer: number?)
	s.state = state
	s.since = now
	s.deadline = if timer ~= nil then now + timer else nil
end

function Staff.new(
	id: any,
	role: string,
	zones: { [string]: boolean },
	now: number,
	slots: number?,
	trays: number?
): Server
	return {
		id = id,
		role = role,
		zones = zones,
		state = STATE.AtPost,
		job = nil,
		since = now,
		deadline = nil,
		cooldown = {},
		slots = slots or 1,
		acts = {},
		trays = trays or 1,
		carry = {},
	}
end

function Staff.newServer(id: any, zones: { [string]: boolean }, now: number): Server
	return Staff.new(id, ROLE.Server, zones, now)
end

local GOALS: { [string]: string } = table.freeze({
	[STATE.ToPickup] = GOAL.Pickup,
	[STATE.ToLift] = GOAL.Lift,
	[STATE.ToTable] = GOAL.Table,
	[STATE.Returning] = GOAL.Post,
	[STATE.Riding] = GOAL.Ride,
})

-- where a job starts for its taker; a kind not listed goes straight to the table, or rides first (start)
local FIRST: { [string]: string } = table.freeze({
	[KIND.Carry] = STATE.ToPickup,
	[KIND.Lift] = STATE.ToLift,
	[KIND.SwapGrate] = STATE.ToPickup,
	[KIND.ReplaceWater] = STATE.ToPickup,
})
-- the table jobs (C6) whose taker fetches what it brings at its pickup first (the clean grate, the full bottle) and
-- holds it from there to the table; and those it walks back to its post holding what it took away
local FETCH: { [string]: boolean } = table.freeze({ [KIND.SwapGrate] = true, [KIND.ReplaceWater] = true })
local BRINGS_BACK: { [string]: boolean } = table.freeze({
	[KIND.SwapGrate] = true,
	[KIND.ReplaceWater] = true,
	[KIND.EmptyScrap] = true,
	[KIND.ClearPot] = true,
})
-- the jobs done at the post, as many at once as the taker has slots (s.acts)
local AT_POST: { [string]: boolean } = table.freeze({ [KIND.Cook] = true, [KIND.Plate] = true })
local WALKING: { [string]: boolean } =
	table.freeze({ [STATE.ToPickup] = true, [STATE.ToLift] = true, [STATE.ToTable] = true })
-- the states with nothing in hand that a waiting job of a higher priority turns (ToTable only with no tray carried)
local PREEMPTS: { [string]: boolean } = table.freeze({
	[STATE.ToPickup] = true,
	[STATE.AtPickup] = true,
	[STATE.ToTable] = true,
	[STATE.Returning] = true,
})

-- a waiting job above a player's ticket and above what the worker holds, taken for it; the job it held goes back open.
-- Nil when there is none, or the worker has a tray or a table job's thing in hand
local function preempt(s: Server, q: any, now: number, cfg: any, passOver: ((any) -> boolean)?): any
	if
		not PREEMPTS[s.state]
		or (s.state == STATE.ToTable and #s.carry > 0)
		or s.held ~= nil
		or cfg.Priority == nil
		or s.away
	then
		return nil
	end
	local held = math.max(cfg.Priority.Player, if s.job ~= nil then s.job.priority else cfg.Priority.Player)
	local job = Service.takeAs(q, s.id, s.role, s.zones, now, cfg, function(j)
		return j.priority <= held
			or s.cooldown[j] ~= nil
			or AT_POST[j.kind] == true
			or (passOver ~= nil and passOver(j))
	end)
	if job ~= nil and s.job ~= nil then
		Service.release(q, s.job)
	end
	return job
end

-- the worker sets out on a job it took, at its post or turning on the way: a ride-along Bill (job.ride on a job that
-- does not start at the lift) rides the service car to its floor first, away from then on
local function start(s: Server, job: any, now: number)
	s.job = job
	s.carry = if job.kind == KIND.Carry then { job } else {}
	s.held = nil
	if job.ride and not FIRST[job.kind] then
		s.ride, s.landed, s.away = nil, nil, true
		enter(s, STATE.Riding, now)
	else
		enter(s, FIRST[job.kind] or STATE.ToTable, now)
	end
end

function Staff.aim(s: Server, job: any)
	if s.state == STATE.ToTable and table.find(s.carry, job) then
		s.job = job
	end
end

function Staff.goal(s: Server): string?
	return GOALS[s.state]
end

function Staff.acting(s: Server): string?
	return if s.state == STATE.Acting and s.job ~= nil then s.job.kind else nil
end

-- whether a job of kind starts with a fetch at the taker's pickup (SwapGrate, ReplaceWater): such a job never rides
function Staff.fetches(kind: string): boolean
	return FETCH[kind] == true
end

-- what the worker holds on a table job (C6), or nil: the kind, and whether it is what it took away
function Staff.held(s: Server): (string?, boolean)
	local h = s.held
	if h == nil then
		return nil, false
	end
	return h.kind, h.used
end

-- seconds the taker acts on the job: the job's own (a ticket's cook or plate time), else the kind's
local function actTime(job: any, cfg: any): number
	local t = job.duration or cfg.ActTime[job.kind]
	assert(t, "Staff: no act time for a " .. tostring(job.kind) .. " job")
	return t
end

-- the taker drops a job that no longer exists (its party moved on, its ticket was dropped) and heads back, or on
-- to the next tray it carries
local function abandoned(s: Server, q: any, now: number): boolean
	for i = #s.carry, 1, -1 do
		if not table.find(q.jobs, s.carry[i]) then
			table.remove(s.carry, i)
		end
	end
	if s.job and not table.find(q.jobs, s.job) then
		s.job = s.carry[1]
		enter(s, if s.job then STATE.ToTable else STATE.Returning, now)
		return true
	end
	return false
end

-- at the pickup with its first tray: a second ready Carry for the same area, if the server carries more than one
-- (s.trays), is taken too (not one whose tray still rides to the pickup); it is served in the same walk
local function takeTrays(s: Server, q: any, now: number, cfg: any)
	local first = s.carry[1]
	while first and #s.carry < s.trays do
		local more = Service.takeAs(q, s.id, s.role, s.zones, now, cfg, function(j)
			return j.kind ~= KIND.Carry or j.zone ~= first.zone or s.cooldown[j] ~= nil or j.waiting == true
		end)
		if not more then
			break
		end
		table.insert(s.carry, more)
	end
end

function Staff.update(
	s: Server,
	q: any,
	now: number,
	cfg: any,
	passOver: ((any) -> boolean)?
): { party: any, event: string }?
	if s.state == STATE.AtPost or (s.state == STATE.Acting and #s.acts > 0) then
		-- the jobs done at the post run side by side, up to s.slots: those that ran their time are finished, those
		-- whose ticket was dropped are let go
		for i = #s.acts, 1, -1 do
			local act = s.acts[i]
			if not table.find(q.jobs, act.job) then
				table.remove(s.acts, i)
			elseif now >= act.deadline then
				table.remove(s.acts, i)
				Service.finish(q, act.job)
			end
		end
		-- the jobs this worker could not reach lately are passed over until their cooldown ends
		for job, untilTime in s.cooldown do
			if now >= untilTime then
				s.cooldown[job] = nil
			end
		end
		while #s.acts < s.slots do
			local busy = #s.acts > 0 -- a worker at its pans takes no job that would walk it away
			local job = Service.takeAs(q, s.id, s.role, s.zones, now, cfg, function(j)
				return s.cooldown[j] ~= nil or (busy and not AT_POST[j.kind]) or (passOver ~= nil and passOver(j))
			end)
			if not job then
				break
			end
			if AT_POST[job.kind] then
				table.insert(s.acts, { job = job, deadline = now + actTime(job, cfg) })
			else
				start(s, job, now)
				return nil
			end
		end
		if #s.acts > 0 then
			if s.state ~= STATE.Acting then
				enter(s, STATE.Acting, now)
			end
			s.job = s.acts[1].job
			s.deadline = s.acts[1].deadline
			for _, act in s.acts do
				s.deadline = math.min(s.deadline :: number, act.deadline)
			end
		else
			s.job = nil
			if s.state ~= STATE.AtPost then
				enter(s, STATE.AtPost, now)
			end
		end
		return nil
	end
	if s.state == STATE.Riding then
		-- what it rides for: a ride-along Lift's tray Carry (posted taken by it as the load ended, s.ride its ticket) or
		-- a ride-along Bill (s.job); once landed it walks it to the table, or goes home without one
		local job = s.job
		if job and not table.find(q.jobs, job) then
			job = nil
		end
		if not job and s.ride then
			for _, j in q.jobs do
				if j.kind == KIND.Carry and j.staff == s.id and j.ticket == s.ride then
					job = j
					break
				end
			end
		end
		s.job = job
		s.carry = if job and job.kind == KIND.Carry then { job } else {}
		if s.landed and not job then
			enter(s, STATE.Returning, now)
		elseif s.landed and not job.waiting then
			enter(s, STATE.ToTable, now)
		end
		return nil
	end
	-- an act away from the post (s.acts is empty here) is abandoned as a walk is
	if (WALKING[s.state] or s.state == STATE.AtPickup or s.state == STATE.Acting) and abandoned(s, q, now) then
		return nil
	end
	local better = preempt(s, q, now, cfg, passOver)
	if better then
		start(s, better, now)
		return nil
	end
	-- at the pickup, its tray on the car: off once the car has reported it there
	if s.state == STATE.AtPickup and s.job and not s.job.waiting then
		takeTrays(s, q, now, cfg)
		enter(s, STATE.ToTable, now)
		return nil
	end
	if s.state == STATE.Acting and s.deadline and now >= s.deadline then
		local job = s.job
		local at = table.find(s.carry, job)
		if at then
			table.remove(s.carry, at)
		end
		s.job = s.carry[1] -- the next tray, if it carries two
		if job and BRINGS_BACK[job.kind] then
			s.held = { kind = job.kind, used = true } -- what it took away, walked back to its post
		end
		if job and job.kind == KIND.Lift and job.ride then
			-- it rides with the tray: its Carry comes as Kitchen sees the load end
			s.ride, s.landed, s.away = job.ticket, nil, true
			enter(s, STATE.Riding, now)
		else
			enter(s, if s.job then STATE.ToTable else STATE.Returning, now)
		end
		local event = job and Service.finish(q, job)
		if job and event then
			return { party = job.party, event = event }
		end
	end
	return nil
end

function Staff.mustReach(job: any, cfg: any): boolean
	local limit = cfg.JobGiveUp
	return limit ~= nil and job.fails >= limit
end

function Staff.handle(s: Server, event: string, now: number, q: any, cfg: any): boolean
	if s.state == STATE.Riding and (event == EVENT.Arrived or event == EVENT.Failed) then
		-- the ride is over either way (the runtime sets a rider it could not carry onto the floor's landing): it stands
		-- on the floor it rode to, and update moves it on
		s.landed = true
		return false
	end
	if event == EVENT.Failed and WALKING[s.state] then
		if s.job ~= nil then
			s.job.fails += 1
		end
		if s.job and cfg.JobCooldown then
			s.cooldown[s.job] = now + cfg.JobCooldown
		end
		if s.state == STATE.ToTable and #s.carry > 1 then
			-- one table it cannot reach: that tray goes back open, the other is still served
			local failed = s.job
			table.remove(s.carry, table.find(s.carry, failed) :: number)
			failed.staff = nil
			s.job = s.carry[1]
			enter(s, STATE.ToTable, now)
			return true
		end
		Service.giveBack(q, s.id)
		s.job, s.carry = nil, {}
		enter(s, STATE.Returning, now)
		return true
	end
	if event == EVENT.Failed and s.state == STATE.Returning then
		s.away = nil
		s.held = nil
		enter(s, STATE.AtPost, now) -- the runtime puts it back at its post
		return true
	end
	if event ~= EVENT.Arrived then
		return false
	end
	if s.state == STATE.ToPickup and s.job and s.job.waiting then
		enter(s, STATE.AtPickup, now) -- its tray still rides: it waits for the car
	elseif s.state == STATE.ToPickup then
		takeTrays(s, q, now, cfg)
		if s.job ~= nil and FETCH[s.job.kind] then
			s.held = { kind = s.job.kind, used = false } -- the clean grate, the full bottle
		end
		enter(s, STATE.ToTable, now)
	elseif s.state == STATE.ToTable or s.state == STATE.ToLift then
		enter(s, STATE.Acting, now, actTime(s.job, cfg))
	elseif s.state == STATE.Returning then
		s.away = nil
		s.held = nil -- put down at its post
		enter(s, STATE.AtPost, now)
	else
		return false
	end
	return true
end

function Staff.newHost(_now: number): Host
	return { queue = {}, current = nil, deadline = nil, state = STATE.AtPost }
end

function Staff.arrive(h: Host, key: any, party: any)
	if h.current and h.current.key == key then
		return
	end
	for _, a in h.queue do
		if a.key == key then
			return
		end
	end
	table.insert(h.queue, { key = key, party = party })
end

local function clearGreeting(h: Host)
	h.current, h.deadline, h.state = nil, nil, STATE.AtPost
end

function Staff.leave(h: Host, key: any)
	if h.current and h.current.key == key then
		clearGreeting(h)
	end
	for i = #h.queue, 1, -1 do
		if h.queue[i].key == key then
			table.remove(h.queue, i)
		end
	end
end

function Staff.crossCore(h: Host, key: any, holder: any, wasInside: boolean?, inside: boolean?, atDesk: boolean)
	if key == holder or not atDesk or inside ~= false then
		Staff.leave(h, key)
	elseif wasInside then
		Staff.arrive(h, key, nil)
	end
end

type Waiting = (any, any) -> boolean

function Staff.pruneHost(h: Host, holder: any, waiting: Waiting)
	local current = h.current
	if current and (current.key == holder or not waiting(current.key, current.party)) then
		clearGreeting(h)
	end
	for i = #h.queue, 1, -1 do
		local a = h.queue[i]
		if a.key == holder or not waiting(a.key, a.party) then
			table.remove(h.queue, i)
		end
	end
end

function Staff.takeGuest(h: Host, holder: any, waiting: Waiting, serve: (any) -> boolean): number?
	Staff.pruneHost(h, holder, waiting)
	while h.current or #h.queue > 0 do
		local arrival = h.current or table.remove(h.queue, 1)
		clearGreeting(h)
		if arrival then
			if arrival.party == nil then
				return 0
			elseif serve(arrival.party) then
				return arrival.party.size
			end
		end
	end
	return nil
end

function Staff.updateHost(h: Host, now: number, cfg: any): Arrival?
	if h.current and h.deadline and now >= h.deadline then
		local done = h.current
		clearGreeting(h)
		return done
	end
	if not h.current and #h.queue > 0 then
		h.current = table.remove(h.queue, 1)
		h.deadline = now + cfg.GreetTime
		h.state = STATE.Greeting
	end
	return nil
end

return Staff
