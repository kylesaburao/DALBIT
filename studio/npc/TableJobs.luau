--!strict
-- A table's own jobs on the service queue (6b3, contract C6 in docs/detail-notes/6b/interfaces.md "6b3"): the pure part
-- of FoodBus.postJob, which LifeJobs fills. Pure Luau, no Roblox API, so the offline tests drive it
-- (studio/npc/tests/tablejobs.luau).
--
-- A table job is a Service job of a Service.TABLE_KINDS kind (WipeSpill, SwapGrate, ReplaceWater, EmptyScrap, ClearPot,
-- ClearOpenTable) at the table with a key (a grill key or a TabletPlace Key) and, on it, a spot (a C1 spot id; nil for
-- the whole table). Its party is TableJobs.party(kind, key, spot), so there is one open job per (kind, key, spot):
-- Service.post's "a new one replaces the old" is the repost. A repost while a taker is already on the job keeps that job
-- (its taker is not turned back) and returns it. Whoever finishes the job (Staff, or a clocked-in player through
-- Service.finish) calls its onDone with the payload { kind, key, spot, id } and the job's taker (job.staff: a server's
-- Staff id, its staff record in the house).
--
--   TableJobs.party(kind, key, spot?) -> string    -- the job's party key: PREFIX .. kind .. SEP .. key .. SEP .. spot
--   TableJobs.post(q, spec) -> Job?                 -- posts (or keeps) the job; nil when spec.zone is nil (nobody
--                                                   -- covers the table's area). spec { kind, key, spot?, zone?, now,
--                                                   -- priority?, ride? (Service.post's opts.ride), onDone(done,
--                                                   -- taker) }
--   TableJobs.payload(kind, key, spot?, id) -> Done -- the finished job's record, as FoodBus.JobDone fires it
--   TableJobs.warnDue(book, reason, now, gap) -> boolean -- a rate-limited warning's gate: true (and booked) when reason
--                                                   -- was last warned gap seconds ago or never
--   TableJobs.skipGrillFor(job, now, staff, cover) -> boolean -- whether an NPC server passes over a job: a GrillFor (a
--                                                   -- diner's REQUEST GRILL) posted under cover seconds ago (now and
--                                                   -- job.posted on the queue's clock) while staff (a player on shift
--                                                   -- could take it) is true, so the player's visit comes first; the
--                                                   -- house's servers answer once it is cover old. Other kinds are
--                                                   -- never passed over
--   TableJobs.service returns the local zone, venue and floor for standing orders, bills and Open cleanup.
--   A detached top takes its registered service place when no group is on its floor.
--   TableJobs.standPoints(centre, right, look, hx, hz, reach) -> { Point } -- where a server stands at a table with no
--                                                   -- seat (an Open table's extent, C1 and C8): the middle of each of
--                                                   -- the box's four sides pushed reach out from its edge, at the
--                                                   -- centre's height, in the order +right, -right, +look, -look; a
--                                                   -- point extent (hx = hz = 0) gives the four points reach round it.
--                                                   -- right and look are the box's flat unit axes (x and z), hx and hz
--                                                   -- its half extents along them
-- Mirror of studio/npc/TableJobs.luau in the project folder.
local Service = require("./Service")

local TableJobs = {}

export type Done = { kind: string, key: string, spot: string?, id: number }
export type Point = { x: number, y: number, z: number }
export type Flat = { x: number, z: number }
export type Spec = {
	kind: string,
	key: string,
	spot: string?,
	zone: string?,
	now: number,
	priority: number?,
	ride: (boolean | string)?,
	onDone: (Done, any?) -> (),
}

-- the party key's prefix and separator (a table job's party is a string, as a Bill's "Bill:<table>")
TableJobs.PREFIX = "Job:"
TableJobs.SEP = ":"

function TableJobs.party(kind: string, key: string, spot: string?): string
	return TableJobs.PREFIX .. kind .. TableJobs.SEP .. key .. TableJobs.SEP .. (spot or "")
end

function TableJobs.payload(kind: string, key: string, spot: string?, id: number): Done
	return { kind = kind, key = key, spot = spot, id = id }
end

function TableJobs.post(q: any, spec: Spec): any
	assert(Service.TABLE_KINDS[spec.kind], "TableJobs.post: not a table job: " .. tostring(spec.kind))
	if spec.zone == nil then
		return nil
	end
	local party = TableJobs.party(spec.kind, spec.key, spec.spot)
	for _, job in q.jobs do
		if job.party == party and job.staff ~= nil then
			return job -- a taker is on it: the repost is the job under way
		end
	end
	local kind, key, spot, onDone = spec.kind, spec.key, spec.spot, spec.onDone
	return Service.post(q, kind, party, spec.zone, spec.now, {
		priority = spec.priority,
		ride = spec.ride,
		onDone = function(job: any)
			onDone(TableJobs.payload(kind, key, spot, job.id), job.staff)
		end,
	})
end

function TableJobs.warnDue(book: { [string]: number }, reason: string, now: number, gap: number): boolean
	local last = book[reason]
	if last ~= nil and now - last < gap then
		return false
	end
	book[reason] = now
	return true
end

function TableJobs.skipGrillFor(
	job: { kind: string, posted: number },
	now: number,
	staff: boolean,
	cover: number
): boolean
	return staff and job.kind == Service.KIND.GrillFor and now - job.posted < cover
end

function TableJobs.service(
	groups: { any },
	at: Vector3,
	servicePlace: string?,
	floorAt: (Vector3) -> string?,
	closed: (string?) -> boolean
): (string?, string?, string?)
	local floor = floorAt(at)
	if floor == nil or closed(floor) then
		return nil, nil, nil
	end
	local best, bestDistance = nil, math.huge
	for _, group in groups do
		local point = group.centre
		if floorAt(point) == floor then
			local distance = (point.X - at.X) ^ 2 + (point.Z - at.Z) ^ 2
			if distance < bestDistance then
				best, bestDistance = group, distance
			end
		end
	end
	if best == nil then
		return servicePlace, nil, floor
	end
	return best.zone, best.venue, floor
end

function TableJobs.standPoints(centre: Point, right: Flat, look: Flat, hx: number, hz: number, reach: number): { Point }
	local sides: { { axis: Flat, off: number } } = {
		{ axis = right, off = hx + reach },
		{ axis = right, off = -(hx + reach) },
		{ axis = look, off = hz + reach },
		{ axis = look, off = -(hz + reach) },
	}
	local out: { Point } = {}
	for _, side in sides do
		table.insert(
			out,
			{ x = centre.x + side.axis.x * side.off, y = centre.y, z = centre.z + side.axis.z * side.off }
		)
	end
	return out
end

return table.freeze(TableJobs)
