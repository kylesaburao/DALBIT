-- Offline tests for a table's own jobs (6b3 contract C6: studio/npc/TableJobs.luau over Service and Staff, and
-- FoodBus.JobDone's offline stand-in). Run from the repo root:
--     luau studio/npc/tests/tablejobs.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values below are
-- the tests' own (not Kit's), and every expected time is worked out by hand from them.
local Service = require("../Service")
local Staff = require("../Staff")
local TableJobs = require("../TableJobs")
local FoodBus = require("../FoodBus")

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

local K = Service.KIND
local ST = Staff.STATE
local EV = Staff.EVENT
local CFG = {
	Priority = { Party = 0, Player = 1, Bill = 2 },
	ActTime = {
		Order = 6,
		Bill = 4,
		WipeSpill = 3,
		SwapGrate = 5,
		ReplaceWater = 2,
		EmptyScrap = 3,
		ClearPot = 3,
		ClearOpenTable = 4,
	},
	JobRoles = {
		Order = { Server = true },
		Bill = { Server = true },
		WipeSpill = { Server = true },
		SwapGrate = { Server = true },
		ReplaceWater = { Server = true },
		EmptyScrap = { Server = true },
		ClearPot = { Server = true },
		ClearOpenTable = { Server = true },
	},
}
local ZONES = { Dining = true }

-- a spec for TableJobs.post at table T1 in the Dining area, its finished payloads collected in done
local function spec(kind: string, spot: string?, now: number, done: { any }, zone: string?)
	return {
		kind = kind,
		key = "T1",
		spot = spot,
		zone = zone,
		now = now,
		onDone = function(d)
			table.insert(done, d)
		end,
	}
end

-- ---------------------------------------------------------------- the kinds
test("Service.KIND: the six table kinds are kinds, table kinds, and no ticket's", function()
	for _, kind in { "WipeSpill", "SwapGrate", "ReplaceWater", "EmptyScrap", "ClearPot", "ClearOpenTable" } do
		eq(K[kind], kind, kind)
		eq(Service.KINDS[kind], true, kind .. " a kind")
		eq(Service.TABLE_KINDS[kind], true, kind .. " a table kind")
		eq(Service.TICKET_KINDS[kind], nil, kind .. " no ticket's")
		eq(Service.EVENT[kind], nil, kind .. " sends no party event")
	end
	eq(Service.TABLE_KINDS[K.Order], nil, "an Order is a party's")
end)

test("Service.post: each job gets the next id", function()
	local q = Service.new()
	eq(Service.post(q, K.Order, "p1", "Dining", 0).id, 1)
	eq(Service.post(q, K.Order, "p2", "Dining", 0).id, 2)
	eq(Service.post(q, K.Order, "p1", "Dining", 1).id, 3, "a repost is a new job")
end)

-- ---------------------------------------------------------------- post and repost
test("post: one open job per (kind, key, spot); a repost replaces an open one", function()
	local q, done = Service.new(), {}
	local a = TableJobs.post(q, spec(K.WipeSpill, "Drink_1", 0, done, "Dining"))
	local b = TableJobs.post(q, spec(K.WipeSpill, "Drink_2", 0, done, "Dining"))
	local c = TableJobs.post(q, spec(K.EmptyScrap, "Drink_1", 0, done, "Dining"))
	eq(#q.jobs, 3, "another spot or kind is another job")
	local a2 = TableJobs.post(q, spec(K.WipeSpill, "Drink_1", 2, done, "Dining"))
	eq(#q.jobs, 3, "the repost replaced it")
	truthy(table.find(q.jobs, a) == nil, "the old one is gone")
	truthy(table.find(q.jobs, a2) ~= nil and a2.id ~= a.id, "a new job with a new id")
	eq(a2.posted, 2)
	truthy(table.find(q.jobs, b) ~= nil and table.find(q.jobs, c) ~= nil, "the others stay")
end)

test("post: a repost of a job a taker is on keeps it", function()
	local q, done = Service.new(), {}
	local a = TableJobs.post(q, spec(K.SwapGrate, "Grill", 0, done, "Dining"))
	eq(Service.takeAs(q, "s1", "Server", ZONES, 0, CFG), a)
	eq(TableJobs.post(q, spec(K.SwapGrate, "Grill", 3, done, "Dining")), a, "the job under way")
	eq(#q.jobs, 1)
	eq(a.staff, "s1", "its taker kept")
end)

test("post: nil when nobody covers the table's area (no zone)", function()
	local q, done = Service.new(), {}
	eq(TableJobs.post(q, spec(K.ClearPot, "Bowl_1", 0, done, nil)), nil)
	eq(#q.jobs, 0)
end)

test("post: the whole table (no spot) is its own job", function()
	local q, done = Service.new(), {}
	local a = TableJobs.post(q, spec(K.ClearOpenTable, nil, 0, done, "Dining"))
	eq(a.party, TableJobs.party(K.ClearOpenTable, "T1", nil))
	truthy(a.party ~= TableJobs.party(K.ClearOpenTable, "T1", "Stand"), "not a spot's")
end)

test("post: only a table kind", function()
	local q = Service.new()
	truthy(not pcall(TableJobs.post, q, spec(K.Order, nil, 0, {}, "Dining")), "an Order is refused")
end)

-- ---------------------------------------------------------------- role gating
test("takeAs: the table jobs are the roles' JobRoles give them; a cook takes none", function()
	local q, done = Service.new(), {}
	local job = TableJobs.post(q, spec(K.WipeSpill, "Plate_1", 0, done, "Dining"))
	eq(Service.takeAs(q, "cook", "Cook", ZONES, 0, CFG), nil, "a cook")
	eq(Service.takeAs(q, "bar", "Bartender", ZONES, 0, CFG), nil, "a bartender")
	eq(Service.takeAs(q, "player", "Server", ZONES, 0, CFG), job, "a clocked-in player as a server")
end)

test("finish: a clocked-in player's finish fires the payload", function()
	local q, done = Service.new(), {}
	local job = TableJobs.post(q, spec(K.ClearPot, "Bowl_1", 0, done, "Dining"))
	Service.takeAs(q, "player", "Server", ZONES, 0, CFG)
	eq(Service.finish(q, job), nil, "no party event")
	eq(#done, 1)
	eq(done[1].kind, K.ClearPot)
	eq(done[1].key, "T1")
	eq(done[1].spot, "Bowl_1")
	eq(done[1].id, job.id)
	eq(Service.finish(q, job), nil, "a second finish")
	eq(#done, 1, "fires once")
end)

test("drop: a replaced or dropped job never fires", function()
	local q, done = Service.new(), {}
	local a = TableJobs.post(q, spec(K.WipeSpill, "Plate_1", 0, done, "Dining"))
	TableJobs.post(q, spec(K.WipeSpill, "Plate_1", 1, done, "Dining"))
	eq(Service.finish(q, a), nil)
	eq(#done, 0)
end)

-- ---------------------------------------------------------------- the routes
-- one worker run a second at a time over [from, to]; each walk takes 2 s; returns the states it entered, in order
local function drive(s, q, from: number, to: number, states: { string }?)
	local seen = states or {}
	local arrive = nil
	for now = from, to do
		if Staff.goal(s) and arrive == nil then
			arrive = now + 2
		elseif Staff.goal(s) and now >= arrive then
			arrive = nil
			Staff.handle(s, EV.Arrived, now, q, CFG)
		end
		Staff.update(s, q, now, CFG)
		if seen[#seen] ~= s.state then
			table.insert(seen, s.state)
		end
	end
	return seen
end

test("SwapGrate: the pickup first, the clean grate held to the table, the old one back", function()
	local q, done = Service.new(), {}
	local s = Staff.newServer("s1", ZONES, 0)
	TableJobs.post(q, spec(K.SwapGrate, "Grill", 0, done, "Dining"))
	Staff.update(s, q, 0, CFG)
	eq(s.state, ST.ToPickup, "first to its pickup")
	eq(Staff.goal(s), Staff.GOAL.Pickup)
	eq(Staff.held(s), nil, "nothing in hand yet")
	Staff.handle(s, EV.Arrived, 2, q, CFG)
	eq(s.state, ST.ToTable)
	local kind, used = Staff.held(s)
	eq(kind, K.SwapGrate, "the grate in hand")
	eq(used, false, "the clean one")
	Staff.handle(s, EV.Arrived, 4, q, CFG)
	eq(s.state, ST.Acting)
	Staff.update(s, q, 8, CFG)
	eq(#done, 0, "acting till 9 (5 s)")
	Staff.update(s, q, 9, CFG)
	eq(#done, 1, "the swap is done")
	eq(done[1].spot, "Grill")
	eq(s.state, ST.Returning)
	kind, used = Staff.held(s)
	eq(kind, K.SwapGrate)
	eq(used, true, "the old grate back")
	Staff.handle(s, EV.Arrived, 11, q, CFG)
	eq(s.state, ST.AtPost)
	eq(Staff.held(s), nil, "put down at its post")
end)

test("ReplaceWater: the same route, by the driver", function()
	local q, done = Service.new(), {}
	local s = Staff.newServer("s1", ZONES, 0)
	TableJobs.post(q, spec(K.ReplaceWater, "Bottle", 0, done, "Dining"))
	local seen = drive(s, q, 0, 12)
	eq(table.concat(seen, ","), "ToPickup,ToTable,Acting,Returning,AtPost")
	eq(#done, 1)
	eq(Staff.fetches(K.ReplaceWater), true)
	eq(Staff.fetches(K.WipeSpill), false)
end)

test("WipeSpill, ClearOpenTable: straight to the table, nothing held", function()
	for _, kind in { K.WipeSpill, K.ClearOpenTable } do
		local q, done = Service.new(), {}
		local s = Staff.newServer("s1", ZONES, 0)
		TableJobs.post(q, spec(kind, nil, 0, done, "Dining"))
		Staff.update(s, q, 0, CFG)
		eq(s.state, ST.ToTable, kind)
		Staff.handle(s, EV.Arrived, 2, q, CFG)
		Staff.update(s, q, 2 + CFG.ActTime[kind], CFG)
		eq(#done, 1, kind .. " done")
		eq(s.state, ST.Returning)
		eq(Staff.held(s), nil, kind .. " walks back empty-handed")
	end
end)

test("EmptyScrap, ClearPot: straight to the table, the dish or pot walked back", function()
	for _, kind in { K.EmptyScrap, K.ClearPot } do
		local q, done = Service.new(), {}
		local s = Staff.newServer("s1", ZONES, 0)
		TableJobs.post(q, spec(kind, "Scrap", 0, done, "Dining"))
		Staff.update(s, q, 0, CFG)
		eq(s.state, ST.ToTable, kind)
		eq(Staff.held(s), nil)
		Staff.handle(s, EV.Arrived, 2, q, CFG)
		Staff.update(s, q, 2 + CFG.ActTime[kind], CFG)
		local held, used = Staff.held(s)
		eq(held, kind, kind .. " held back")
		eq(used, true)
	end
end)

test("preemption: a server holding the clean grate is not turned for a bill", function()
	local q, done = Service.new(), {}
	local s = Staff.newServer("s1", ZONES, 0)
	local swap = TableJobs.post(q, spec(K.SwapGrate, "Grill", 0, done, "Dining"))
	Staff.update(s, q, 0, CFG)
	Staff.handle(s, EV.Arrived, 2, q, CFG)
	local bill = Service.post(q, K.Bill, "Bill:T2", "Dining", 3, { priority = CFG.Priority.Bill })
	Staff.update(s, q, 3, CFG)
	eq(s.job, swap, "keeps its swap")
	eq(bill.staff, nil, "the bill waits for another")
end)

test("preemption: on its way to the pickup (nothing in hand yet) it turns for a bill", function()
	local q, done = Service.new(), {}
	local s = Staff.newServer("s1", ZONES, 0)
	local swap = TableJobs.post(q, spec(K.SwapGrate, "Grill", 0, done, "Dining"))
	Staff.update(s, q, 0, CFG)
	local bill = Service.post(q, K.Bill, "Bill:T2", "Dining", 1, { priority = CFG.Priority.Bill })
	Staff.update(s, q, 1, CFG)
	eq(s.job, bill, "turned")
	eq(swap.staff, nil, "the swap back open")
end)

test("a job replaced on the way: the taker goes back holding what it fetched", function()
	local q, done = Service.new(), {}
	local s = Staff.newServer("s1", ZONES, 0)
	local swap = TableJobs.post(q, spec(K.SwapGrate, "Grill", 0, done, "Dining"))
	Staff.update(s, q, 0, CFG)
	Staff.handle(s, EV.Arrived, 2, q, CFG)
	Service.drop(q, swap.party) -- the table emptied
	Staff.update(s, q, 3, CFG)
	eq(s.state, ST.Returning)
	local held, used = Staff.held(s)
	eq(held, K.SwapGrate, "the clean grate goes back")
	eq(used, false)
	eq(#done, 0)
end)

test("a failed walk to the table gives the job back; the grate goes back to the post", function()
	local q, done = Service.new(), {}
	local s = Staff.newServer("s1", ZONES, 0)
	local swap = TableJobs.post(q, spec(K.SwapGrate, "Grill", 0, done, "Dining"))
	Staff.update(s, q, 0, CFG)
	Staff.handle(s, EV.Arrived, 2, q, CFG)
	Staff.handle(s, EV.Failed, 4, q, CFG)
	eq(swap.staff, nil, "open again")
	eq(s.state, ST.Returning)
	Staff.handle(s, EV.Failed, 6, q, CFG)
	eq(s.state, ST.AtPost)
	eq(Staff.held(s), nil, "set back at its post, empty-handed")
end)

test("a ride-along table job (job.ride) rides first, as a ride-along Bill", function()
	local q, done = Service.new(), {}
	local s = Staff.newServer("s1", ZONES, 0)
	local job = TableJobs.post(q, {
		kind = K.WipeSpill,
		key = "G1",
		spot = nil,
		zone = "Dining",
		now = 0,
		ride = "Garden",
		onDone = function(d)
			table.insert(done, d)
		end,
	})
	eq(job.ride, "Garden")
	Staff.update(s, q, 0, CFG)
	eq(s.state, ST.Riding)
	eq(#done, 0, "no completion before arrival")
end)

-- ---------------------------------------------------------------- JobDone and the warnings
test("FoodBus.JobDone: the offline stand-in carries the payload", function()
	local got = nil
	FoodBus.JobDone.Event:Connect(function(d)
		got = d
	end)
	FoodBus.JobDone:Fire(TableJobs.payload(K.EmptyScrap, "T9", "Scrap", 7))
	truthy(got ~= nil, "fired")
	eq(got.kind, K.EmptyScrap)
	eq(got.key, "T9")
	eq(got.spot, "Scrap")
	eq(got.id, 7)
	eq(FoodBus.EVENT.JobDone, "JobDone")
end)

test("warnDue: once per reason per gap", function()
	local book = {}
	eq(TableJobs.warnDue(book, "a", 0, 30), true)
	eq(TableJobs.warnDue(book, "a", 29, 30), false)
	eq(TableJobs.warnDue(book, "b", 29, 30), true, "another reason")
	eq(TableJobs.warnDue(book, "a", 30, 30), true)
end)

-- ---------------------------------------------------------------- a table with no seat (an Open table's extent)
local function near(a: number, b: number, what: string)
	if math.abs(a - b) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function at(p, x: number, y: number, z: number, what: string)
	near(p.x, x, what .. ".x")
	near(p.y, y, what .. ".y")
	near(p.z, z, what .. ".z")
end

test("Open routes use a group on the actual floor or leave the detached place to its own staff", function()
	local function floorAt(point)
		return point.floor
	end
	local other = { centre = { X = 0, Z = 0, floor = "upper" }, zone = "loft" }
	local closest = { centre = { X = 2, Z = 1, floor = "cart" }, zone = "terrace", venue = "outside" }
	local far = { centre = { X = 8, Z = 1, floor = "cart" }, zone = "hall" }
	local function route(level, place)
		local top: any = { X = 0, Z = 0, floor = level }
		return TableJobs.service({ other, far, closest }, top, place, floorAt, function(floor)
			return floor == "closed"
		end)
	end
	local area, venue, level = route("cart", "cart")
	eq(area, "terrace")
	eq(venue, "outside")
	eq(level, "cart")
	eq(route("park", "tea"), "tea", "detached service")
	eq(route("park", nil), nil, "unknown service")
	eq(route("closed", "tea"), nil, "closed floor")
	eq(route(nil, "tea"), nil, "unknown floor")
end)

test("standPoints: a box on the world axes, each side's middle reach past its edge", function()
	local pts = TableJobs.standPoints({ x = 10, y = 3, z = -4 }, { x = 1, z = 0 }, { x = 0, z = 1 }, 2, 1, 1.5)
	eq(#pts, 4, "four sides")
	at(pts[1], 13.5, 3, -4, "+right")
	at(pts[2], 6.5, 3, -4, "-right")
	at(pts[3], 10, 3, -1.5, "+look")
	at(pts[4], 10, 3, -6.5, "-look")
end)

test("standPoints: a turned box follows its own axes", function()
	local h = math.sqrt(0.5)
	local pts = TableJobs.standPoints({ x = 0, y = 0, z = 0 }, { x = h, z = h }, { x = -h, z = h }, 1, 3, 1)
	at(pts[1], 2 * h, 0, 2 * h, "+right")
	at(pts[2], -2 * h, 0, -2 * h, "-right")
	at(pts[3], -4 * h, 0, 4 * h, "+look")
	at(pts[4], 4 * h, 0, -4 * h, "-look")
end)

test("standPoints: a point extent stands reach round the point", function()
	local pts = TableJobs.standPoints({ x = 5, y = 1, z = 5 }, { x = 1, z = 0 }, { x = 0, z = 1 }, 0, 0, 2)
	for i, p in pts do
		near(math.sqrt((p.x - 5) ^ 2 + (p.z - 5) ^ 2), 2, "point " .. i .. " off the point")
		eq(p.y, 1, "point " .. i .. " height")
	end
	at(pts[1], 7, 1, 5, "+right")
	at(pts[4], 5, 1, 3, "-look")
end)

-- ---------------------------------------------------------------- GrillFor waits for a player on shift
-- The failure these catch: a diner's REQUEST GRILL is taken by an NPC server at once, so a player on shift with the Grill
-- verb never gets the visit. Times are the test's own: a job posted at 100, cover 90.
local function grillJob(posted: number)
	return { kind = K.GrillFor, posted = posted }
end

test("skipGrillFor: a fresh GrillFor is passed over while staff are on", function()
	eq(TableJobs.skipGrillFor(grillJob(100), 100, true, 90), true, "just posted")
	eq(TableJobs.skipGrillFor(grillJob(100), 189, true, 90), true, "a second short of the cover")
end)

test("skipGrillFor: a cover-old GrillFor is taken", function()
	eq(TableJobs.skipGrillFor(grillJob(100), 190, true, 90), false, "exactly cover old")
	eq(TableJobs.skipGrillFor(grillJob(100), 400, true, 90), false, "long after")
end)

test("skipGrillFor: with no staff on it is taken at once", function()
	eq(TableJobs.skipGrillFor(grillJob(100), 100, false, 90), false)
end)

test("skipGrillFor: no other kind is ever passed over", function()
	for _, kind in { K.WipeSpill, K.SwapGrate, K.ClearPot, K.Order, K.Bill } do
		eq(TableJobs.skipGrillFor({ kind = kind, posted = 100 }, 100, true, 90), false, tostring(kind))
	end
end)

test(
	"Staff.update: a server at its post leaves a passed-over GrillFor open and takes it once not passed over",
	function()
		local q = Service.new()
		local s = Staff.newServer(1, ZONES, 0)
		Staff.update(s, q, 0, CFG)
		Service.post(q, K.GrillFor, "G1", "Dining", 100, { priority = CFG.Priority.Player })
		local cfg = { Priority = CFG.Priority, ActTime = CFG.ActTime, JobRoles = { GrillFor = { Server = true } } }
		local pass = function(job)
			return TableJobs.skipGrillFor(job, 100, true, 90)
		end
		Staff.update(s, q, 100, cfg, pass)
		eq(s.job, nil, "passed over")
		Staff.update(s, q, 190, cfg, function(job)
			return TableJobs.skipGrillFor(job, 190, true, 90)
		end)
		truthy(s.job ~= nil, "taken once cover old")
	end
)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "), 0)
end
