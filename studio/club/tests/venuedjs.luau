--!strict
-- Offline tests for a venue's DJ runner, the "counter" rotation kind (studio/club/VenueDjs.luau) with fake adapters:
-- the start's spawn, the headliner's walk at each track change, the hype DJs' drop move, a restart, a fast double
-- track change, two runners side by side, the enabled switch, stop, and the rejected kinds. Run from the repo root:
--     luau studio/club/tests/venuedjs.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The ring, cast,
-- path cfg and drop move are the tests' own: 10 counters on a circle, a headliner and 6 hype DJs.
local DjRotation = require("../DjRotation")
local KeyedRandom = require("../client/Show/KeyedRandom")
local VenueDjs = require("../VenueDjs")

type Point = DjRotation.Point
type Counter = VenueDjs.Counter

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local success, err = pcall(function()
		fn()
	end)
	if success then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local EPS = 1e-6

local function eq(a: any, b: any, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function ok(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

local function near(p: Point, q: Point, what: string)
	ok(math.abs(p.x - q.x) < EPS and math.abs(p.y - q.y) < EPS and math.abs(p.z - q.z) < EPS, what)
end

local N = 10
local HYPE = 6
local RADIUS = 20
local HEIGHT = 8
local CENTRE: Point = { x = 40, y = -12, z = HEIGHT }
local DROP = "TestDrop"
-- the rotation's names (Kit.ShowVenueRotation's shape; the test's own values)
local ROTATION: VenueDjs.RotationNames = { Handover = "handover", Counter = "counter", Track = "track" }
local TRACKS = 12
local LISTS = { { "a1", "a2", "a3" }, { "b1", "b2" } }

local counters: { Counter } = {}
for i = 1, N do
	local angle = (i - 1) * 2 * math.pi / N
	table.insert(counters, {
		Station = "C" .. i,
		Stand = { x = CENTRE.x + RADIUS * math.cos(angle), y = CENTRE.y + RADIUS * math.sin(angle), z = HEIGHT },
		Facing = angle + math.pi,
	})
end

local ring: { DjRotation.Counter } = {}
for _, c in counters do
	table.insert(ring, { Station = c.Station, Stand = c.Stand })
end

local function counterOf(station: string): Counter
	for _, c in counters do
		if c.Station == station then
			return c
		end
	end
	error("no counter " .. station)
end

local hypeLooks: { string } = {}
for j = 1, HYPE do
	table.insert(hypeLooks, "hype" .. j)
end

local function djs(kind: string, every: string): VenueDjs.Djs<string>
	return {
		Cast = { Headliner = "head", Hype = hypeLooks },
		Rotation = { Kind = kind, Every = every },
		Lane = -3,
		Step = 2,
	}
end

type Body = { look: string, at: Point, yaw: number, removed: boolean, moves: { Point }, played: { string } }
type Walk = { body: Body, points: { Point }, done: () -> () }
type Fake = {
	adapters: VenueDjs.Adapters<string, Body>,
	bodies: { Body },
	walks: { Walk },
	warnings: { string },
	track: ((VenueDjs.TrackId) -> ())?,
	drop: (() -> ())?,
	connected: number,
	on: boolean,
	onClock: ((number?, number) -> ())?,
	legs: { any }?,
}

-- fake adapters: bodies are tables, a walk is recorded and finishes only when the test calls its done
local function fake(): Fake
	local f: Fake
	f = {
		bodies = {},
		walks = {},
		warnings = {},
		track = nil,
		drop = nil,
		connected = 0,
		on = true,
		adapters = {
			enabled = function()
				return f.on
			end,
			spawn = function(look, at, yaw)
				local b: Body = { look = look, at = at, yaw = yaw, removed = false, moves = {}, played = {} }
				table.insert(f.bodies, b)
				return b
			end,
			remove = function(b)
				b.removed = true
			end,
			walkPath = function(b, points, done)
				table.insert(f.walks, { body = b, points = points, done = done })
				b.at = points[#points]
				table.insert(b.moves, b.at)
			end,
			place = function(b, at, yaw)
				b.at, b.yaw = at, yaw
				table.insert(b.moves, at)
			end,
			face = function(b, yaw)
				b.yaw = yaw
			end,
			play = function(b, move)
				table.insert(b.played, move)
			end,
			trackChanged = function(cb)
				f.track = cb
				f.connected += 1
				return function()
					f.track = nil
					f.connected -= 1
				end
			end,
			onDrop = function(cb)
				f.drop = cb
				f.connected += 1
				return function()
					f.drop = nil
					f.connected -= 1
				end
			end,
			warn = function(m)
				table.insert(f.warnings, m)
			end,
		},
	}
	return f
end

local function opts(f: Fake, id: string, track: VenueDjs.TrackId?): VenueDjs.Opts<string, Body>
	return {
		id = id,
		counters = counters,
		centre = CENTRE,
		djs = djs(ROTATION.Counter, ROTATION.Track),
		lists = LISTS,
		dropMove = DROP,
		track = track,
		keyed = KeyedRandom,
		rotation = ROTATION,
		adapters = f.adapters,
	}
end

local function fire(f: Fake, track: VenueDjs.TrackId)
	local cb = f.track
	assert(cb ~= nil, "trackChanged connected")
	cb(track)
end

local function finishAll(f: Fake)
	for _, w in f.walks do
		w.done()
	end
end

local function stations(): { string }
	local out = {}
	for _, c in counters do
		table.insert(out, c.Station)
	end
	return out
end

test("start: seven DJs spawned at DjRotation.assign's counters, each facing its Facing", function()
	local f = fake()
	local r = VenueDjs.new(opts(f, "stadium"))
	assert(r ~= nil, "a runner")
	local a = DjRotation.assign(stations(), 1 + HYPE)
	assert(a ~= nil, "assigned")
	eq(#f.bodies, 1 + HYPE, "seven bodies")
	for i, b in f.bodies do
		local c = counterOf(a.seats[i])
		near(b.at, c.Stand, "DJ " .. i .. " on its Stand")
		eq(b.yaw, c.Facing, "DJ " .. i .. " faces its counter's Facing")
	end
	eq(f.bodies[1].look, "head", "cast 1 is the headliner")
	eq(f.connected, 2, "two signals connected")
	eq(#f.warnings, 0, "no warnings")
end)

test("on stage: only the first of the cast spawn and rotate, the rest have no body", function()
	local onStage = 4
	local f = fake()
	local o = opts(f, "stadium")
	local d = table.clone(o.djs)
	d.OnStage = onStage
	o.djs = d
	local r = VenueDjs.new(o)
	assert(r ~= nil, "a runner")
	eq(#f.bodies, onStage, "a body for each DJ on stage")
	eq(r.assignment().castSize, onStage, "the rotation seats those on stage")
	eq(f.bodies[1].look, "head", "the headliner first")
	for i = 2, onStage do
		eq(f.bodies[i].look, hypeLooks[i - 1], "the hype DJs in the cast's order")
	end
	eq(#f.warnings, 0, "no warnings")
	r.stop()
end)

test("on stage: more than the cast warns and spawns the whole cast", function()
	local f = fake()
	local o = opts(f, "stadium")
	local d = table.clone(o.djs)
	d.OnStage = 2 + HYPE
	o.djs = d
	local r = VenueDjs.new(o)
	assert(r ~= nil, "a runner")
	eq(#f.bodies, 1 + HYPE, "the whole cast")
	eq(#f.warnings, 1, "one warning")
	r.stop()
end)

test("tracks: the headliner walks the ring path to its next counter and faces it; hype DJs stay", function()
	local f = fake()
	local r = VenueDjs.new(opts(f, "stadium"))
	assert(r ~= nil, "a runner")
	local head = f.bodies[1]
	local hypeAt: { Point } = {}
	for i = 2, #f.bodies do
		hypeAt[i] = f.bodies[i].at
	end
	local a = DjRotation.assign(stations(), 1 + HYPE)
	assert(a ~= nil, "assigned")
	for t = 2, TRACKS do
		local after, move = DjRotation.next(a, t, "stadium", KeyedRandom)
		assert(move ~= nil, "a move")
		fire(f, t)
		local w = f.walks[#f.walks]
		eq(#f.walks, t - 1, "one walk per track")
		eq(w.body, head, "the headliner walks")
		local path = DjRotation.ringPath(ring, CENTRE, move.from, move.to, { Lane = -3, Step = 2 })
		assert(path ~= nil, "a path")
		eq(#w.points, #path, "the walk is ringPath's")
		near(w.points[1], counterOf(move.from).Stand, "from its counter")
		w.done()
		near(head.at, counterOf(move.to).Stand, "on its new Stand")
		eq(head.yaw, counterOf(move.to).Facing, "facing its new counter's Facing")
		eq(r.assignment().seats[1], move.to, "the runner's assignment")
		a = after
	end
	for i = 2, #f.bodies do
		eq(f.bodies[i].at, hypeAt[i], "hype DJ " .. i .. " never moves")
		eq(#f.bodies[i].moves, 0, "hype DJ " .. i .. " never walked")
	end
end)

test("drops: each hype DJ plays the drop move, the headliner does not", function()
	local f = fake()
	assert(VenueDjs.new(opts(f, "stadium")) ~= nil, "a runner")
	local drop = f.drop
	assert(drop ~= nil, "onDrop connected")
	drop()
	drop()
	eq(#f.bodies[1].played, 0, "the headliner keeps mixing")
	for i = 2, #f.bodies do
		eq(#f.bodies[i].played, 2, "hype DJ " .. i .. " danced twice")
		eq(f.bodies[i].played[1], DROP, "the passed drop move")
	end
end)

test("restart at track k matches the chained result", function()
	for k = 2, TRACKS do
		local live = fake()
		local r = VenueDjs.new(opts(live, "stadium"))
		assert(r ~= nil, "a runner")
		for t = 2, k do
			fire(live, t)
			finishAll(live)
		end
		local again = fake()
		local r2 = VenueDjs.new(opts(again, "stadium", k))
		assert(r2 ~= nil, "a restarted runner")
		for i = 1, 1 + HYPE do
			eq(r2.assignment().seats[i], r.assignment().seats[i], "track " .. k .. " DJ " .. i)
			near(again.bodies[i].at, live.bodies[i].at, "track " .. k .. " DJ " .. i .. " spawned where it stands")
		end
	end
end)

test("key track ids: a key's index is its place in the lists, and lands as a restart would", function()
	eq(VenueDjs.trackIndex(LISTS, "a1"), 1, "the first key")
	eq(VenueDjs.trackIndex(LISTS, "b2"), 5, "the hard set follows the club set")
	eq(VenueDjs.trackIndex(LISTS, "zz"), nil, "an unknown key")
	local f = fake()
	local r = VenueDjs.new(opts(f, "stadium"))
	assert(r ~= nil, "a runner")
	fire(f, "b1")
	local at = DjRotation.at(stations(), 1 + HYPE, 4, "stadium", KeyedRandom)
	assert(at ~= nil, "at")
	eq(r.assignment().seats[1], at.seats[1], "b1 is track 4")
	fire(f, "zz")
	fire(f, 0)
	fire(f, 2.5)
	eq(#f.warnings, 1, "unknown ids warn once")
	eq(r.assignment().track, 4, "and are ignored")
end)

test("a fast double track change finishes the first walk and starts the second from its target", function()
	local f = fake()
	local r = VenueDjs.new(opts(f, "stadium"))
	assert(r ~= nil, "a runner")
	local head = f.bodies[1]
	fire(f, 2)
	local first = r.assignment().seats[1]
	fire(f, 3)
	local second = r.assignment().seats[1]
	eq(#f.walks, 2, "two walks")
	near(head.moves[2], counterOf(first).Stand, "the first walk finished on its target")
	near(f.walks[2].points[1], counterOf(first).Stand, "the second starts from the first's target")
	local yaw = head.yaw
	f.walks[1].done()
	eq(head.yaw, yaw, "the first walk's late done is ignored")
	eq(#head.moves, 3, "no extra move")
	f.walks[2].done()
	eq(head.yaw, counterOf(second).Facing, "faces the second target")
	fire(f, 3)
	eq(#f.walks, 2, "the same track again does nothing")
end)

test("two runners share nothing", function()
	local fa, fb = fake(), fake()
	local ra = VenueDjs.new(opts(fa, "stadium"))
	local rb = VenueDjs.new(opts(fb, "arena"))
	assert(ra ~= nil and rb ~= nil, "two runners")
	local differ = false
	for t = 2, TRACKS do
		fire(fa, t)
		finishAll(fa)
		if t == 2 then
			eq(#fb.walks, 0, "a's track change moves nothing of b's")
		end
		fire(fb, t)
		finishAll(fb)
		differ = differ or ra.assignment().seats[1] ~= rb.assignment().seats[1]
	end
	ok(differ, "the seeds differ, so the headliners' counters do")
	local drop = fa.drop
	assert(drop ~= nil, "a's drop")
	drop()
	eq(#fb.bodies[2].played, 0, "a's drop plays nothing of b's")
	ra.stop()
	eq(fb.connected, 2, "stopping a leaves b connected")
	eq(fb.bodies[1].removed, false, "and b's bodies")
end)

test("stop removes the bodies, disconnects, ignores a late done, and is idempotent", function()
	local f = fake()
	local r = VenueDjs.new(opts(f, "stadium"))
	assert(r ~= nil, "a runner")
	fire(f, 2)
	local yaw = f.bodies[1].yaw
	r.stop()
	r.stop()
	eq(f.connected, 0, "both signals disconnected")
	for i, b in f.bodies do
		eq(b.removed, true, "body " .. i .. " removed")
	end
	f.walks[1].done()
	eq(f.bodies[1].yaw, yaw, "a done after stop does nothing")
end)

test("enabled off: nothing spawned or connected at new; events ignored while off", function()
	local off = fake()
	off.on = false
	local r = VenueDjs.new(opts(off, "stadium"))
	assert(r ~= nil, "an idle runner")
	eq(#off.bodies, 0, "no bodies")
	eq(off.connected, 0, "no signals")
	r.stop()
	local f = fake()
	assert(VenueDjs.new(opts(f, "stadium")) ~= nil, "a runner")
	f.on = false
	fire(f, 2)
	local drop = f.drop
	assert(drop ~= nil, "onDrop connected")
	drop()
	eq(#f.walks, 0, "no walk while off")
	eq(#f.bodies[2].played, 0, "no drop move while off")
end)

test("rejects: the handover kind, an unknown kind, a cadence other than track, too few counters", function()
	local f = fake()
	local o = opts(f, "eclipse")
	o.djs = djs(ROTATION.Handover, ROTATION.Track)
	local r, why = VenueDjs.new(o)
	eq(r, nil, "handover: no runner")
	eq(why, VenueDjs.REASON.HANDOVER_KIND, "handover's reason")
	o.djs = djs("other", ROTATION.Track)
	r, why = VenueDjs.new(o)
	eq(why, VenueDjs.REASON.UNKNOWN_KIND, "unknown kind")
	o.djs = djs(ROTATION.Counter, "phrase")
	r, why = VenueDjs.new(o)
	eq(why, VenueDjs.REASON.UNKNOWN_EVERY, "unknown cadence")
	o.djs = djs(ROTATION.Counter, ROTATION.Track)
	o.counters = { counters[1] }
	r, why = VenueDjs.new(o)
	eq(r, nil, "one counter: no runner")
	eq(why, DjRotation.REASON.TOO_FEW_COUNTERS, "DjRotation's reason")
	eq(#f.bodies, 0, "nothing spawned on a reject")
end)

test("too many DJs: the unseated hype DJs are not spawned and it warns once", function()
	local f = fake()
	local o = opts(f, "small")
	o.counters = { counters[1], counters[2], counters[3] }
	local r = VenueDjs.new(o)
	assert(r ~= nil, "a runner")
	eq(#f.bodies, 3, "three counters, three bodies")
	eq(#f.warnings, 2, "TOO_MANY_DJS and UNSEATED, once each")
	fire(f, 2)
	eq(#f.walks, 0, "no free counter: no walk")
	eq(#f.warnings, 3, "NO_FREE_COUNTER once")
	fire(f, 3)
	eq(#f.warnings, 3, "and not again")
end)

-- a straight way from a green room to the deck, for the swaps
local function swapOpts(f: Fake, track: VenueDjs.TrackId?): any
	local o: any = opts(f, "stadium")
	local d = table.clone(o.djs)
	d.OnStage = 4
	o.djs = d
	o.track = track
	local spots = {}
	for i = 1, HYPE + 1 - d.OnStage do
		table.insert(spots, { at = { x = -100 - i, y = 0, z = 0 }, yaw = 0 })
	end
	f.onClock = nil
	f.legs = {}
	o.swap = {
		route = {
			spots = spots,
			inside = { x = -95, y = 0, z = 0 },
			gate = { hinge = { x = -90, y = 0, z = 0 }, width = 8, at = { x = -90, y = 0, z = 0 }, openYaw = 90 },
			body = { { x = -80, y = 0, z = 0 }, { x = CENTRE.x, y = CENTRE.y, z = HEIGHT } },
		},
		doorTime = 0,
		clock = function(callback: (number?, number) -> ()): () -> ()
			f.onClock = callback
			return function()
				f.onClock = nil
			end
		end,
		adapters = {
			speedOf = function(): number
				return 8
			end,
			walk = function(b: Body, points: { Point }, _: number, upto: number, _: number, done: () -> ())
				b.at = points[upto]
				done()
			end,
			delay = function(_: number, fn: () -> ())
				fn()
			end,
			settle = function() end,
			pickAct = function() end,
			holdDoor = function() end,
			releaseDoor = function() end,
			warn = function(message: string)
				table.insert(f.warnings, message)
			end,
		},
	}
	return o
end

test(
	"swaps: the whole cast spawns, the DJs waiting off the counters, and a restart at a play finds the same",
	function()
		local f = fake()
		local r = VenueDjs.new(swapOpts(f, nil))
		assert(r ~= nil, "a runner")
		eq(#f.bodies, 1 + HYPE, "the whole cast")
		eq(r.assignment().castSize, 4, "the counters seat those on stage")
		eq(f.bodies[6].at.x < -100, true, "a waiter in the green room")
		eq(r.onCounter(2), true, "the first hype DJ at a counter")
		eq(r.onCounter(5), false, "the fourth waits")
		r.stop()
		local g = fake()
		local again = VenueDjs.new(swapOpts(g, 4))
		assert(again ~= nil, "a runner")
		eq(again.onCounter(2), false, "at play 4 the first hype DJ waits")
		eq(again.onCounter(5), true, "and the fourth is on")
		again.stop()
	end
)

test("swaps: a change swaps the DJs, the first signal only names the track, and only those at counters drop", function()
	local f = fake()
	local r = VenueDjs.new(swapOpts(f, nil))
	assert(r ~= nil, "a runner")
	local track = assert(f.track, "track signal")
	track("a2")
	eq(r.onCounter(2), true, "the first signal swaps no one")
	track("b1")
	eq(r.onCounter(2), false, "the one on longest went")
	eq(r.onCounter(5), true, "the one off longest came")
	assert(f.drop, "drop signal")()
	eq(#f.bodies[2].played, 0, "the DJ gone plays no drop")
	eq(#f.bodies[5].played, 1, "the DJ come does")
	eq(#f.bodies[1].played, 0, "the headliner keeps mixing")
	r.stop()
	eq(f.onClock, nil, "the clock is disconnected")
end)

test(
	"swaps: a clock before the first track signal sets no one off, and every set-off is followed by its swap",
	function()
		local f = fake()
		local r = VenueDjs.new(swapOpts(f, nil))
		assert(r ~= nil, "a runner")
		local waiter = f.bodies[5]
		local spot = waiter.at
		assert(f.onClock, "the clock")(0, 0)
		eq(waiter.at, spot, "no set-off before the track is named")
		local track = assert(f.track, "track signal")
		track("a2")
		assert(f.onClock, "the clock")(0, 0)
		ok(waiter.at ~= spot, "named, it sets off")
		track("b1")
		eq(r.onCounter(2), false, "the change that follows swaps")
		eq(r.onCounter(5), true, "the DJ set off takes the counter")
		r.stop()
	end
)

test("swaps: a key the lists don't hold still counts as the track playing", function()
	local f = fake()
	local r = VenueDjs.new(swapOpts(f, nil))
	assert(r ~= nil, "a runner")
	local track = assert(f.track, "track signal")
	track("no such key")
	eq(r.onCounter(2), true, "it names the track")
	track("a2")
	eq(r.onCounter(2), false, "the next key is a change")
	eq(#f.warnings, 1, "the key warned")
	track("no such key either")
	eq(r.onCounter(3), false, "a key the lists don't hold is a change too")
	r.stop()
end)

test("swaps: a route that can't make its paths warns and the DJs stay", function()
	local f = fake()
	local o = swapOpts(f, nil)
	local d = table.clone(o.djs)
	d.Lane = -2 * RADIUS -- the lane's radius below zero
	o.djs = d
	local r = VenueDjs.new(o)
	assert(r ~= nil, "a runner")
	eq(#f.bodies, 4, "only those on stage")
	eq(#f.warnings >= 1, true, "warned")
	ok(string.find(f.warnings[1], VenueDjs.REASON.NO_SWAPS, 1, true) ~= nil, "named: " .. f.warnings[1])
	r.stop()
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " VenueDjs test(s) failed: " .. table.concat(failed, "; "))
end
