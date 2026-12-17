--!strict
-- Offline tests for a venue's crowd runner (studio/club/VenueCrowd.luau) with fake adapters, a fake level signal and a
-- fake clock: ECLIPSE's level counts from its fixed cast and event dancers, a synthetic stadium (60/90/120) ramping on
-- level changes, Off emptying the floor, arrivals spawning at entrances, leavers retiring at the exit nearest their
-- spot, the switch, two runners sharing nothing, stop() retiring every body and disconnecting, and a lost body
-- leaving the count.
-- Run from the repo root:
--     luau studio/club/tests/venuecrowd.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values are the
-- tests' own (the venue fields' shapes, not Kit's numbers), so the expectations don't move when Kit is tuned.
local VenueCrowd = require("../VenueCrowd")
local KeyedRandom = require("../client/Show/KeyedRandom")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a: any, b: any, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

type Point = VenueCrowd.Point

local function pt(x: number, y: number, z: number): Point
	return { x = x, y = y, z = z }
end

local function around(n: number, r: number, z: number): { Point }
	local out = {}
	for k = 0, n - 1 do
		local a = k * 2 * math.pi / n
		table.insert(out, pt(r * math.cos(a), r * math.sin(a), z))
	end
	return out
end

local LEVELS = { Off = "off", Low = "low", Night = "night", Full = "full" }
local STADIUM = { Low = 60, Night = 90, Full = 120 }
local HALF = 0.5 -- the Night share of the event dancers (Kit.ClubLife.NightShare's shape)
local FLOW = { ArriveRate = 10, LeaveRate = 10 }
local SPACING, INSET = 4, 2
local FLOOR = { Centre = pt(0, 0, 0), InnerR = 25, OuterR = 223, Z = 0, Exclusions = {} }
local ENTRANCES = around(4, 230, 0)
local EXITS = around(12, 230, 0)
local TICK = 0.5
local SETTLE = 40 -- ticks: enough for any level change at FLOW's rates

type FakeBody = { id: number, look: number, at: Point, walk: number, retiredAt: Point? }

-- a fake world: the adapter records bodies and walks; walks finish when finish() runs them
local function world()
	local w = {
		bodies = {} :: { FakeBody },
		pending = {} :: { { body: FakeBody, point: Point, done: () -> (), walk: number } },
		retired = {} :: { FakeBody },
		spawnFails = false,
	}
	local adapter: VenueCrowd.Adapter = {
		spawn = function(lookIndex: number, at: Point): VenueCrowd.Body?
			if w.spawnFails then
				return nil
			end
			local b: FakeBody = { id = #w.bodies + 1, look = lookIndex, at = at, walk = 0 }
			table.insert(w.bodies, b)
			return b
		end,
		walkTo = function(body: VenueCrowd.Body, point: Point, done: () -> ())
			local b = body :: FakeBody
			b.walk += 1
			table.insert(w.pending, { body = b, point = point, done = done, walk = b.walk })
		end,
		retire = function(body: VenueCrowd.Body)
			local b = body :: FakeBody
			check(b.retiredAt == nil, "a body retired twice")
			b.retiredAt = b.at
			table.insert(w.retired, b)
		end,
		look = function(arrival: number): number
			return arrival
		end,
	}
	w.adapter = adapter
	function w.finish()
		local walks = w.pending
		w.pending = {}
		for _, p in walks do
			p.body.at = p.point
			p.done()
		end
	end
	return w
end

-- a fake level attribute and clock, each recording its connections
local function signals(initial: string?)
	local s = {
		value = initial,
		onChange = {} :: { () -> () },
		onTick = {} :: { (number) -> () },
		disconnected = 0,
		now = 0,
		enabled = true,
		warnings = {} :: { string },
	}
	function s.set(v: string?)
		s.value = v
		for _, cb in s.onChange do
			cb()
		end
	end
	local function connect<T>(list: { T }, cb: T): () -> ()
		table.insert(list, cb)
		return function()
			local i = table.find(list, cb)
			if i ~= nil then
				table.remove(list, i)
				s.disconnected += 1
			end
		end
	end
	s.level = function(): string?
		return s.value
	end
	s.changed = function(cb: () -> ()): () -> ()
		return connect(s.onChange, cb)
	end
	s.tick = function(cb: (number) -> ()): () -> ()
		return connect(s.onTick, cb)
	end
	s.isEnabled = function(): boolean
		return s.enabled
	end
	s.warn = function(reason: string, _detail: string?)
		table.insert(s.warnings, reason)
	end
	return s
end

type World = typeof(world())
type Signals = typeof(signals(nil))

local function opts(w: World, s: Signals, counts: VenueCrowd.Counts, id: string, seed: number): VenueCrowd.Opts
	return {
		id = id,
		levels = LEVELS,
		counts = counts,
		flow = FLOW,
		spots = VenueCrowd.spots({ floor = FLOOR, spacing = SPACING, inset = INSET }, s.warn),
		entrances = ENTRANCES,
		exits = EXITS,
		seed = seed,
		keyed = KeyedRandom.unit,
		level = s.level,
		changed = s.changed,
		enabled = s.isEnabled,
		tick = s.tick,
		adapter = w.adapter,
		warn = s.warn,
	}
end

local function runner(w: World, s: Signals, counts: VenueCrowd.Counts, id: string, seed: number): VenueCrowd.Runner
	return VenueCrowd.new(opts(w, s, counts, id, seed))
end

-- n ticks of the fake clock, finishing every walk after each
local function run(w: World, s: Signals, n: number)
	for _ = 1, n do
		s.now += TICK
		for _, cb in table.clone(s.onTick) do
			cb(s.now)
		end
		w.finish()
	end
end

local function isOneOf(p: Point, list: { Point }): boolean
	for _, q in list do
		if q.x == p.x and q.y == p.y and q.z == p.z then
			return true
		end
	end
	return false
end

local function nearest(p: Point, list: { Point }): Point
	local best, bestD = list[1], math.huge
	for _, q in list do
		local d = (q.x - p.x) ^ 2 + (q.y - p.y) ^ 2 + (q.z - p.z) ^ 2
		if d < bestD then
			best, bestD = q, d
		end
	end
	return best
end

test("ECLIPSE's counts: the fixed cast, plus half the event dancers rounded down, plus all of them", function()
	local c = VenueCrowd.castCounts(16, 16, HALF)
	eq(c.Low, 16, "Low")
	eq(c.Night, 24, "Night")
	eq(c.Full, 32, "Full")
	local odd = VenueCrowd.castCounts(16, 7, HALF)
	eq(odd.Night, 19, "Night rounds half down")
	eq(odd.Full, 23, "Full")
end)

test("ECLIPSE's levels through a runner: Off 0, Low 16, Night 24, Full 32", function()
	local w, s = world(), signals(LEVELS.Off)
	local r = runner(w, s, VenueCrowd.castCounts(16, 16, HALF), "Eclipse", 1)
	r:start()
	run(w, s, SETTLE)
	eq(r:count(), 0, "Off")
	s.set(nil)
	run(w, s, SETTLE)
	eq(r:count(), 16, "unset is Low")
	s.set(LEVELS.Night)
	run(w, s, SETTLE)
	eq(r:count(), 24, "Night")
	s.set(LEVELS.Full)
	run(w, s, SETTLE)
	eq(r:count(), 32, "Full")
	r:stop()
end)

for _, restart in { false, true } do
	test("a suspended arrival batch ends at stop, restart=" .. tostring(restart), function()
		local w, s = world(), signals(LEVELS.Low)
		local spawnBody = w.adapter.spawn
		w.adapter.spawn = function(look, at)
			w.adapter.spawn = spawnBody
			coroutine.yield()
			return spawnBody(look, at)
		end
		local r = runner(w, s, STADIUM, "Stadium", 2)
		r:start()
		local tick = coroutine.create(function()
			run(w, s, 2)
		end)
		assert(coroutine.resume(tick))
		r:stop()
		if restart then
			r:start()
		end
		assert(coroutine.resume(tick))
		eq(r:count(), 0, "obsolete tick admitted arrivals")
		eq(#w.bodies, 1, "obsolete tick built another body")
		eq(#w.retired, 1, "late build retired once")
		if restart then
			run(w, s, 2)
			eq(r:count(), FLOW.ArriveRate * TICK, "fresh ticks still admit arrivals")
			r:stop()
		end
	end)
end

test("cancelled unseen arrivals never walk out or accumulate across repeated level changes", function()
	local w, s = world(), signals(LEVELS.Full)
	local o = opts(w, s, { Low = 0, Night = 1, Full = 1 }, "Lift", 1)
	o.adapter.unseen = function()
		return true
	end
	local r = VenueCrowd.new(o)
	r:start()
	local function tick()
		s.now += TICK
		for _, cb in s.onTick do
			cb(s.now)
		end
	end
	tick()
	for cycle = 1, 3 do
		s.set(LEVELS.Full)
		tick()
		eq(r:bodies(), 1, "waiting to appear")
		s.set(LEVELS.Low)
		tick()
		eq(r:bodies(), 0, "no hidden leaver")
		eq(#w.retired, cycle, "one retirement")
		eq(#w.pending, 1, "no departure walk")
		w.finish()
	end
	r:stop()
end)

test("a competing claim during construction changes the destination or defers admission", function()
	for _, available in { true, false } do
		local w, s = world(), signals(LEVELS.Full)
		local o = opts(w, s, { Low = 0, Night = 1, Full = 1 }, "Claim", 1)
		o.free = function(i)
			return if #w.bodies == 0 then i == 1 else available and i == 2
		end
		local r = VenueCrowd.new(o)
		r:start()
		run(w, s, 2)
		if available then
			check(w.bodies[1].at == o.spots[2], "walked to occupied spot")
		else
			eq(r:bodies(), 0, "no placement remains")
			eq(#w.retired, 1, "unplaced body removed")
		end
		r:stop()
	end
end)

test("free: a spot others hold is never taken, and the runner stops short when none is free", function()
	local w, s = world(), signals(LEVELS.Low)
	local o = opts(w, s, STADIUM, "Shared", 3)
	local held: { [number]: boolean } = {}
	for i = 1, #o.spots, 2 do
		held[i] = true -- every other spot is another crowd's
	end
	local free = 0
	for i = 1, #o.spots do
		if not held[i] then
			free += 1
		end
	end
	o.free = function(i: number): boolean
		return held[i] == nil
	end
	local r = VenueCrowd.new(o)
	r:start()
	run(w, s, SETTLE)
	eq(r:count(), math.min(free, STADIUM.Low), "only the free spots are danced on")
	local heldSpots: { Point } = {}
	for i in held do
		table.insert(heldSpots, o.spots[i])
	end
	for _, b in w.bodies do
		check(not isOneOf(b.at, heldSpots), "a body stands on another crowd's spot")
	end
	r:stop()
end)

test("the stadium ramps at the flow's rate on each level change, never past the target", function()
	local w, s = world(), signals(LEVELS.Low)
	local r = runner(w, s, STADIUM, "Stadium", 2)
	r:start()
	run(w, s, 1)
	eq(r:count(), 0, "the first tick only starts the clock")
	run(w, s, 1)
	eq(r:count(), FLOW.ArriveRate * TICK, "a tick's arrivals")
	run(w, s, SETTLE)
	eq(r:count(), 60, "Low")
	s.set(LEVELS.Full)
	run(w, s, 1)
	eq(r:count(), 60 + FLOW.ArriveRate * TICK, "ramping up, not popping")
	run(w, s, SETTLE)
	eq(r:count(), 120, "Full")
	s.set(LEVELS.Night)
	run(w, s, 1)
	eq(r:count(), 120 - FLOW.LeaveRate * TICK, "ramping down")
	run(w, s, SETTLE)
	eq(r:count(), 90, "Night")
	eq(r:bodies(), 90, "every leaver retired")
	r:stop()
end)

test("Off empties the floor through the exits", function()
	local w, s = world(), signals(LEVELS.Full)
	local r = runner(w, s, STADIUM, "Stadium", 3)
	r:start()
	run(w, s, SETTLE)
	eq(r:count(), 120, "Full")
	s.set(LEVELS.Off)
	run(w, s, SETTLE)
	eq(r:count(), 0, "Off")
	eq(r:bodies(), 0, "no body left")
	eq(#w.retired, 120, "every body retired")
	for _, b in w.retired do
		check(b.retiredAt ~= nil and isOneOf(b.retiredAt, EXITS), "retired at an exit")
	end
	r:stop()
end)

test("arrivals spawn at entrances and walk to distinct spots", function()
	local w, s = world(), signals(LEVELS.Full)
	local r = runner(w, s, STADIUM, "Stadium", 4)
	r:start()
	local spawnedAt: { Point } = {}
	local used: { [Point]: boolean } = {}
	local spawn = w.adapter.spawn
	w.adapter.spawn = function(lookIndex: number, at: Point): VenueCrowd.Body?
		table.insert(spawnedAt, at)
		return spawn(lookIndex, at)
	end
	run(w, s, SETTLE)
	eq(#spawnedAt, 120, "spawns")
	local entranceUsed: { [Point]: boolean } = {}
	for _, p in spawnedAt do
		check(isOneOf(p, ENTRANCES), "spawned off an entrance")
		entranceUsed[p] = true
	end
	local entrances = 0
	for _ in entranceUsed do
		entrances += 1
	end
	check(entrances > 1, "arrivals spread over the entrances")
	for _, b in w.bodies do
		check(not used[b.at], "two dancers on one spot")
		used[b.at] = true
		check(not isOneOf(b.at, ENTRANCES), "walked off the entrance")
	end
	r:stop()
end)

test("leavers walk to the exit nearest their spot", function()
	local w, s = world(), signals(LEVELS.Full)
	local r = runner(w, s, STADIUM, "Stadium", 5)
	r:start()
	run(w, s, SETTLE)
	local spotOf: { [FakeBody]: Point } = {}
	for _, b in w.bodies do
		spotOf[b] = b.at
	end
	s.set(LEVELS.Low)
	run(w, s, SETTLE)
	eq(#w.retired, 60, "leavers")
	for _, b in w.retired do
		local exit = b.retiredAt :: Point
		local want = nearest(spotOf[b], EXITS)
		check(exit.x == want.x and exit.y == want.y, "retired at the nearest exit")
	end
end)

test("the switch off: ticks do nothing", function()
	local w, s = world(), signals(LEVELS.Full)
	s.enabled = false
	local r = runner(w, s, STADIUM, "Stadium", 6)
	r:start()
	run(w, s, SETTLE)
	eq(#w.bodies, 0, "no spawns while off")
	s.enabled = true
	run(w, s, SETTLE)
	eq(r:count(), 120, "fills once on")
	r:stop()
end)

test("two runners share nothing: one Off, one Full", function()
	local wa, sa = world(), signals(LEVELS.Off)
	local wb, sb = world(), signals(LEVELS.Full)
	local a = runner(wa, sa, STADIUM, "A", 7)
	local b = runner(wb, sb, STADIUM, "B", 7)
	a:start()
	b:start()
	run(wa, sa, SETTLE)
	run(wb, sb, SETTLE)
	eq(a:count(), 0, "A off")
	eq(#wa.bodies, 0, "A spawned nothing")
	eq(b:count(), 120, "B full")
	eq(#wb.bodies, 120, "B's bodies in B's world")
	sb.set(LEVELS.Off)
	sa.set(LEVELS.Full)
	run(wa, sa, SETTLE)
	run(wb, sb, SETTLE)
	eq(a:count(), 120, "A full")
	eq(b:count(), 0, "B off")
	eq(#wa.retired, 0, "A retired nothing")
	a:stop()
	b:stop()
end)

test("stop() retires every body, mid-walk included, and disconnects", function()
	local w, s = world(), signals(LEVELS.Full)
	local r = runner(w, s, STADIUM, "Stadium", 8)
	r:start()
	run(w, s, SETTLE)
	s.set(LEVELS.Low)
	s.now += TICK
	for _, cb in table.clone(s.onTick) do
		cb(s.now)
	end
	check(#w.pending > 0, "leavers mid-walk")
	r:stop()
	eq(#w.retired, 120, "every body retired")
	eq(r:bodies(), 0, "none held")
	eq(s.disconnected, 2, "both connections disconnected")
	eq(#s.onTick + #s.onChange, 0, "nothing still connected")
	w.finish()
	eq(#w.retired, 120, "a late walk's done does nothing")
	r:stop()
	eq(s.disconnected, 2, "stop is idempotent")
end)

test("a restarted runner ignores the walks of the run before it", function()
	local w, s = world(), signals(LEVELS.Full)
	local r = runner(w, s, STADIUM, "Stadium", 10)
	r:start()
	run(w, s, SETTLE)
	s.set(LEVELS.Low)
	s.now += TICK
	for _, cb in table.clone(s.onTick) do
		cb(s.now)
	end
	r:stop()
	r:start()
	w.finish()
	eq(#w.retired, 120, "no body retired twice")
	eq(r:bodies(), 0, "the restart holds none of the old bodies")
	r:stop()
end)

test("a leaver's exit is the one nearest the spot the adapter's at says it dances on now", function()
	local w, s = world(), signals(LEVELS.Low)
	local drifted = EXITS[3]
	w.adapter.at = function(): Point?
		return drifted
	end
	local r = runner(w, s, STADIUM, "Stadium", 10)
	r:start()
	run(w, s, SETTLE)
	s.set(LEVELS.Off)
	s.now += TICK
	for _, cb in table.clone(s.onTick) do
		cb(s.now)
	end
	check(#w.pending > 0, "someone walks out")
	for _, p in w.pending do
		eq(p.point, EXITS[3], "the exit nearest where it is")
	end
	r:stop()
end)

test("failures warn: no spots, a failed spawn, an unknown level", function()
	local w, s = world(), signals("loud")
	local spots = VenueCrowd.spots({ spacing = SPACING, inset = INSET }, s.warn)
	eq(#spots, 0, "no spots")
	eq(s.warnings[1], VenueCrowd.Reason.NoSpots, "NoSpots")
	local r = runner(w, s, STADIUM, "Stadium", 9)
	w.spawnFails = true
	r:start()
	run(w, s, 3)
	check(table.find(s.warnings, VenueCrowd.Reason.Unknown) ~= nil, "Unknown warned")
	check(table.find(s.warnings, VenueCrowd.Reason.SpawnFailed) ~= nil, "SpawnFailed warned")
	eq(r:count(), 0, "nothing held")
	r:stop()
end)

-- catches a lost body (a failed off-tick build) staying counted: the crowd would stay one short for good
test("lost: a body that will never stand leaves the count and its spot, and the next tick admits another", function()
	local w, s = world(), signals(LEVELS.Low)
	local counts = { Low = 3, Night = 3, Full = 3 }
	local r = runner(w, s, counts, "Stadium", 11)
	r:start()
	run(w, s, SETTLE)
	eq(r:count(), 3, "the crowd in")
	local gone = w.bodies[2]
	r:lost(gone)
	eq(r:count(), 2, "off the count")
	eq(r:bodies(), 2, "off the bodies")
	eq(gone.retiredAt, nil, "not retired: it never stood")
	r:lost(gone)
	eq(r:count(), 2, "a second loss of it does nothing")
	run(w, s, SETTLE)
	eq(r:count(), 3, "another admitted")
	eq(#w.bodies, 4, "one new body")
	eq(w.bodies[4].at, gone.at, "on the lost body's spot, the first free one")
	r:stop()
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("venuecrowd: " .. table.concat(failed, ", "))
end
