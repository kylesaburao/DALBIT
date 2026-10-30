-- The service queue (phase 6a): the jobs seated parties raise and the staff take. Pure Luau, no Roblox API, so the
-- offline tests drive it. One queue per server, created by the runtime (Service.new).
--
-- A party in Order raises an Order job (a server takes the order on a tablet), in Wait a Serve job (a server carries
-- the food on a tray), in Pay a Bill job (a server brings the bill). A player sitting down at a table raises a Visit
-- (a server comes by with the tablet, a look only until there is a menu: the user's round 3); it sends no event. A
-- job belongs to the zone of its table; a server covers a set of zones and takes the oldest open job among them. When the server is done the
-- runtime finishes the job and sends the party its event (Service.EVENT), which moves the party's Machine on.
--
--   Service.JOB[state]              -- the job a party's state raises: Order -> Order, Wait -> Serve, Pay -> Bill
--   Service.KINDS                   -- the job kinds: Order, Serve, Bill, Visit
--   Service.EVENT[kind]             -- the party event a finished job sends: Served, Served, Billed (Visit: none)
--   Service.new()                   -- an empty queue
--   Service.post(q, kind, party, zone, now) -- raises a job for party (a party's id, or any key for a player's
--                                           -- table); one open job per party: a new one replaces the old
--   Service.take(q, staff, zones, now, skip) -- the oldest open job in zones (a set { [zone] = true }) for staff, or
--                                           -- nil; skip(job), when given, passes over the jobs it returns true for
--   Service.finish(q, job)          -- removes a taken job; returns the event to send its party
--   Service.giveBack(q, staff)      -- the jobs staff holds go back open (it could not reach the table)
--   Service.drop(q, party)          -- removes the party's jobs (it moved on or left)
--   Service.open(q, zones)          -- the open jobs in zones, oldest first
-- Mirror of studio/npc/Service.luau in the project folder.
local Service = {}

export type Job = { kind: string, party: any, zone: string, posted: number, staff: any? }
export type Queue = { jobs: { Job } }

Service.JOB = table.freeze({ Order = "Order", Wait = "Serve", Pay = "Bill" })
Service.KINDS = table.freeze({ Order = true, Serve = true, Bill = true, Visit = true })
Service.EVENT = table.freeze({ Order = "Served", Serve = "Served", Bill = "Billed" })

function Service.new(): Queue
	return { jobs = {} }
end

function Service.drop(q: Queue, party: any)
	for i = #q.jobs, 1, -1 do
		if q.jobs[i].party == party then
			table.remove(q.jobs, i)
		end
	end
end

function Service.post(q: Queue, kind: string, party: any, zone: string, now: number): Job
	assert(Service.KINDS[kind], "Service.post: unknown job " .. tostring(kind))
	Service.drop(q, party)
	local job = { kind = kind, party = party, zone = zone, posted = now, staff = nil }
	table.insert(q.jobs, job)
	return job
end

-- jobs are kept in posting order, so the first open match is the oldest
function Service.take(q: Queue, staff: any, zones: { [string]: boolean }, now: number, skip: ((Job) -> boolean)?): Job?
	for _, job in q.jobs do
		if job.staff == nil and zones[job.zone] and job.posted <= now and not (skip and skip(job)) then
			job.staff = staff
			return job
		end
	end
	return nil
end

function Service.finish(q: Queue, job: Job): string?
	local i = table.find(q.jobs, job)
	if not i then
		return nil -- dropped meanwhile: the party moved on without it
	end
	table.remove(q.jobs, i)
	return Service.EVENT[job.kind]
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
