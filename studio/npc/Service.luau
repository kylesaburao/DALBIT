--!strict
-- The service queue (phase 6a, extended in 6b1): the jobs seated parties raise and the staff take. Pure Luau, no
-- Roblox API, so the offline tests drive it. One queue per server, created by the runtime (Service.new). It is the
-- house's only job queue: the party's own jobs and the kitchen's steps (Kitchen) are kinds of the same Job.
--
-- A party in Order raises an Order job (a server takes the order on a tablet), in Pay a Bill job (a server brings the
-- bill). A player sitting down at a table raises a Visit (a server comes by with the tablet, a look only until there is
-- a menu: the user's round 3); it sends no event. The food is the kitchen's: each ticket (Kitchen) posts one job at a
-- time, Cook (a cook cooks its hot items), Plate (the pass plates it under the heat lamps), Lift (the pass loads a
-- lower-floor tray into the service lift) and Carry (a server carries the plated tray to the table); a Carry of a
-- lower-floor tray is taken at the lift's pickup on 150. A job belongs to the zone of its table (the kitchen's steps to
-- the kitchen zone); a taker covers a set of zones and takes the best open job among them it may take. When the
-- taker is done the runtime finishes the job; a party's job sends the party its event (Service.EVENT), which moves
-- its Machine on, and a ticket's job is seen finished by Kitchen.
--
-- A taker is any key: an NPC's id, or a clocked-in player (6c). What it may take is its role (a key of the cfg.JobRoles
-- of each kind), so a player on the pass takes Plate and Lift jobs like the pass cook.
-- A table's own jobs (6b3, contract C6; posted by the food server through FoodBus.postJob, TableJobs): WipeSpill,
-- SwapGrate, ReplaceWater, EmptyScrap, ClearPot and ClearOpenTable, each one open per (kind, table key, spot), keyed by
-- its party (TableJobs.party). They send no party event; whoever finishes one (an NPC or a clocked-in player) calls
-- Service.finish, which calls the job's onDone. CollectEmpties is the house's own table job (LifeTidy posts it, never the
-- food server): a server collects the empty glasses and cups at a table.
--
--   Service.JOB[state]              -- the job a party's state raises: Order -> Order, Pay -> Bill (Wait raises none:
--                                   -- its food is the tickets')
--   Service.KIND.<k>                -- each job kind's name: Order, Bill, Visit, Cook, Plate, Lift, Carry, and the table
--                                   -- jobs WipeSpill, SwapGrate, ReplaceWater, EmptyScrap, ClearPot, ClearOpenTable,
--                                   -- CollectEmpties, GrillFor (a diner's REQUEST GRILL)
--   Service.KINDS                   -- the job kinds as a set
--   Service.TICKET_KINDS            -- the kinds a ticket posts: Cook, Plate, Lift, Carry
--   Service.TABLE_KINDS             -- the table jobs (C6), as a set
--   Service.EVENT[kind]             -- the party event a finished job sends: OrderTaken, Billed (the others: none)
--   Service.new()                   -- an empty queue; each job posted on it gets the next id (job.id, from 1)
--                                   -- and no failures yet (job.fails, 0: the walks to it that gave up, whoever
--                                   -- walked; Staff counts them)
--   Service.post(q, kind, party, zone, now, opts) -- raises a job. A party's own job (no opts.ticket): one open per
--                                   -- party, a new one replaces the old. A ticket's step (opts.ticket, the ticket's
--                                   -- id): party is the ticket's owner, and it replaces only that ticket's job.
--                                   -- opts.priority (default 0, Kit.Npc.Priority.Party; Priority.Player for a player's
--                                   -- ticket, Priority.Bill for a player's check): higher is taken first;
--                                   -- opts.duration: seconds the taker acts (default cfg.ActTime[kind]); opts.waiting:
--                                   -- its place is not ready yet (a tray still riding the service car to its pickup):
--                                   -- a taker may walk there and waits (Staff's AtPickup) till Kitchen clears job.waiting;
--                                   -- opts.taker: the job is posted already taken by that taker (a ride-along server's
--                                   -- Carry, Kitchen.loaded), so no other take sees it; opts.ride: its taker rides the
--                                   -- service car (Staff's Riding): true for a Lift (it rides with the tray after the
--                                   -- load), a Kit.Lifts floor key for a Bill (it rides to that floor first, then to
--                                   -- the table); opts.onDone(job): called by Service.finish when the job is finished
--   Service.mayTake(role, kind, cfg)  -- whether a taker in role may take jobs of kind (cfg.JobRoles[kind][role])
--   Service.take(q, staff, zones, now, skip) -- the best open job in zones (a set { [zone] = true }) for staff, or
--                                   -- nil: the highest priority, then the oldest; skip(job), when given, passes over
--                                   -- the jobs it returns true for
--   Service.release(q, job)         -- one taken job goes back open, as it was (its age, priority and ticket kept): its
--                                   -- taker dropped it for a waiting job of a higher priority (Staff.update)
--   Service.takeAs(q, staff, role, zones, now, cfg, skip) -- take limited to the kinds role may take
--   Service.finish(q, job)          -- removes a taken job and marks it done; returns the event to send its party
--   Service.giveBack(q, staff)      -- the jobs staff holds go back open (it could not reach the place)
--   Service.drop(q, party)          -- removes the party's own jobs (it moved on or left); a ticket's are Kitchen's
--   Service.dropTicket(q, ticket)   -- removes the ticket's job
--   Service.open(q, zones)          -- the open jobs in zones, oldest first
-- Mirror of studio/npc/Service.luau in the project folder.
local Service = {}

export type Job = {
	id: number,
	kind: string,
	party: any,
	zone: string,
	posted: number,
	staff: any?,
	ticket: number?,
	priority: number,
	duration: number?,
	waiting: boolean?,
	ride: (boolean | string)?,
	onDone: ((Job) -> ())?,
	done: boolean,
	fails: number,
}
export type Queue = { jobs: { Job }, nextId: number }
export type PostOpts = {
	ticket: number?,
	priority: number?,
	duration: number?,
	waiting: boolean?,
	taker: any?,
	ride: (boolean | string)?,
	onDone: ((Job) -> ())?,
}

local function keyed(list: { string }): { [string]: string }
	local out: { [string]: string } = {}
	for _, name in list do
		out[name] = name
	end
	return table.freeze(out)
end

local function setOf(list: { string }): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for _, name in list do
		out[name] = true
	end
	return table.freeze(out)
end

local KIND = keyed({
	"Order",
	"Bill",
	"Visit",
	"Cook",
	"Plate",
	"Lift",
	"Carry",
	"WipeSpill",
	"SwapGrate",
	"ReplaceWater",
	"EmptyScrap",
	"ClearPot",
	"ClearOpenTable",
	"CollectEmpties",
	"GrillFor",
})
Service.KIND = KIND
Service.JOB = table.freeze({ Order = KIND.Order, Pay = KIND.Bill }) :: { [string]: string }
Service.KINDS = setOf({
	KIND.Order,
	KIND.Bill,
	KIND.Visit,
	KIND.Cook,
	KIND.Plate,
	KIND.Lift,
	KIND.Carry,
	KIND.WipeSpill,
	KIND.SwapGrate,
	KIND.ReplaceWater,
	KIND.EmptyScrap,
	KIND.ClearPot,
	KIND.ClearOpenTable,
	KIND.CollectEmpties,
	KIND.GrillFor,
})
Service.TICKET_KINDS = setOf({ KIND.Cook, KIND.Plate, KIND.Lift, KIND.Carry })
Service.TABLE_KINDS = setOf({
	KIND.WipeSpill,
	KIND.SwapGrate,
	KIND.ReplaceWater,
	KIND.EmptyScrap,
	KIND.ClearPot,
	KIND.ClearOpenTable,
	KIND.CollectEmpties,
	KIND.GrillFor,
})
Service.EVENT = table.freeze({ [KIND.Order] = "OrderTaken", [KIND.Bill] = "Billed" }) :: { [string]: string }

function Service.new(): Queue
	return { jobs = {}, nextId = 0 }
end

function Service.drop(q: Queue, party: any)
	for i = #q.jobs, 1, -1 do
		local job = q.jobs[i]
		if job.party == party and job.ticket == nil then
			table.remove(q.jobs, i)
		end
	end
end

function Service.dropTicket(q: Queue, ticket: number)
	for i = #q.jobs, 1, -1 do
		if q.jobs[i].ticket == ticket then
			table.remove(q.jobs, i)
		end
	end
end

function Service.post(q: Queue, kind: string, party: any, zone: string, now: number, opts: PostOpts?): Job
	assert(Service.KINDS[kind], "Service.post: unknown job " .. tostring(kind))
	local o: PostOpts = opts or {}
	local ticket = o.ticket
	assert((ticket ~= nil) == (Service.TICKET_KINDS[kind] == true), "Service.post: " .. kind .. " and its ticket")
	if ticket ~= nil then
		Service.dropTicket(q, ticket)
	else
		Service.drop(q, party)
	end
	q.nextId += 1
	-- with no priority given the job is a party's own (Order, Bill, Visit posted without opts): the lowest tier, which is
	-- Kit.Npc.Priority.Party's 0 (this module reads no Kit; that entry stays 0 for it)
	local job: Job = {
		id = q.nextId,
		kind = kind,
		party = party,
		zone = zone,
		posted = now,
		staff = o.taker,
		ticket = ticket,
		priority = if o.priority ~= nil then o.priority else 0,
		duration = o.duration,
		waiting = o.waiting,
		ride = o.ride,
		onDone = o.onDone,
		done = false,
		fails = 0,
	}
	table.insert(q.jobs, job)
	return job
end

function Service.mayTake(role: string, kind: string, cfg: any): boolean
	local roles = cfg.JobRoles[kind]
	return roles ~= nil and roles[role] == true
end

-- jobs are kept in posting order, so of equal priority the first posted is the oldest
function Service.take(q: Queue, staff: any, zones: { [string]: boolean }, now: number, skip: ((Job) -> boolean)?): Job?
	local best: Job? = nil
	for _, job in q.jobs do
		if
			job.staff == nil
			and zones[job.zone]
			and job.posted <= now
			and not (skip ~= nil and skip(job))
			and (best == nil or job.priority > best.priority)
		then
			best = job
		end
	end
	if best ~= nil then
		best.staff = staff
	end
	return best
end

function Service.takeAs(
	q: Queue,
	staff: any,
	role: string,
	zones: { [string]: boolean },
	now: number,
	cfg: any,
	skip: ((Job) -> boolean)?
): Job?
	return Service.take(q, staff, zones, now, function(job)
		return not Service.mayTake(role, job.kind, cfg) or (skip ~= nil and skip(job))
	end)
end

function Service.finish(q: Queue, job: Job): string?
	local i = table.find(q.jobs, job)
	if i == nil then
		return nil -- dropped meanwhile: the party moved on without it
	end
	table.remove(q.jobs, i)
	job.done = true
	if job.onDone ~= nil then
		job.onDone(job)
	end
	return Service.EVENT[job.kind]
end

function Service.release(q: Queue, job: Job)
	if table.find(q.jobs, job) ~= nil then
		job.staff = nil
	end
end

function Service.giveBack(q: Queue, staff: any)
	for _, job in q.jobs do
		if job.staff == staff then
			job.staff = nil
		end
	end
end

function Service.open(q: Queue, zones: { [string]: boolean }): { Job }
	local out = {}
	for _, job in q.jobs do
		if job.staff == nil and zones[job.zone] then
			table.insert(out, job)
		end
	end
	return out
end

return Service
