--!strict
-- Offline tests of a show venue's crowd bodies built off its clock (studio/club/VenueBuilds.luau) under the real VenueCrowd
-- runner, the builds fakes that yield until a test lets them land. The failures it catches: a tick that waits on a build
-- (the stadium's tick, its dance step and its music tick stalled by every arrival), a runner that admits past its count
-- while builds run, a failed build that keeps its spot or leaks a body, and a body built after its runner let it go.
-- Run from the repo root:
--     luau studio/club/tests/venuebuilds.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values are the
-- tests' own.
local VenueBuilds = require("../VenueBuilds")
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

local LEVELS = { Off = "off", Low = "low", Night = "night", Full = "full" }
local COUNT = 4
local COUNTS = { Low = COUNT, Night = COUNT, Full = COUNT }
local FLOW = { ArriveRate = 10, LeaveRate = 10 }
local SPOTS = { pt(1, 0, 0), pt(2, 0, 0), pt(3, 0, 0), pt(4, 0, 0), pt(5, 0, 0), pt(6, 0, 0) }
local ENTRANCES = { pt(0, 10, 0) }
local EXITS = { pt(0, -10, 0) }
local TICK = 0.5
local SETTLE = 20 -- ticks: the whole count admitted at FLOW's rate
local BOOM = "boom"

type FakeBody = { id: number, at: Point, walks: { Point }, retired: boolean }
-- how a build ends: "land" a body, "none" (the build gives nil) or "error"
local END = table.freeze({ Land = "land", None = "none", Error = "error" })

-- the inner adapter: each build yields (as a HumanoidDescription build does) until the test ends it
local function world()
	local w = {
		builds = {} :: { thread },
		ends = {} :: { string },
		bodies = {} :: { FakeBody },
		warnings = {} :: { string },
		lostCalls = 0,
		instant = nil :: string?, -- builds that end without yielding, and how
	}
	local function make(at: Point): FakeBody
		local b: FakeBody = { id = #w.bodies + 1, at = at, walks = {}, retired = false }
		table.insert(w.bodies, b)
		return b
	end
	local function ending(how: string, at: Point): VenueCrowd.Body?
		if how == END.Error then
			error(BOOM)
		end
		return if how == END.Land then make(at) else nil
	end
	w.inner = {
		spawn = function(_lookIndex: number, at: Point): VenueCrowd.Body?
			local instant = w.instant
			if instant ~= nil then
				return ending(instant, at)
			end
			table.insert(w.builds, coroutine.running())
			return ending(coroutine.yield(), at)
		end,
		walkTo = function(body: VenueCrowd.Body, point: Point, done: () -> ())
			local b = body :: FakeBody
			check(not b.retired, "a retired body walked")
			table.insert(b.walks, point)
			b.at = point
			done()
		end,
		retire = function(body: VenueCrowd.Body)
			local b = body :: FakeBody
			check(not b.retired, "a body retired twice")
			b.retired = true
		end,
		look = function(arrival: number): number
			return arrival
		end,
		at = function(body: VenueCrowd.Body): Point?
			return (body :: FakeBody).at
		end,
	} :: VenueCrowd.Adapter
	-- ends the oldest build under way, as how
	function w.finish(how: string)
		local co = table.remove(w.builds, 1)
		assert(co ~= nil, "no build under way")
		local ok, err = coroutine.resume(co, how)
		assert(ok, tostring(err))
	end
	function w.finishAll(how: string)
		while #w.builds > 0 do
			w.finish(how)
		end
	end
	return w
end
type World = typeof(world())

-- a runner over the wrapped adapter, its clock the test's
local function stadium(w: World, level: string?)
	local s = { value = level, onTick = {} :: { (number) -> () }, onChange = {} :: { () -> () }, now = 0 }
	local runner: VenueCrowd.Runner? = nil
	local adapter = VenueBuilds.wrap(w.inner, {
		-- task.spawn's shape: the thread runs at once, to its first yield
		spawn = function(fn: () -> ())
			local ok, err = coroutine.resume(coroutine.create(fn))
			assert(ok, tostring(err))
		end,
		lost = function(body: VenueCrowd.Body)
			w.lostCalls += 1
			if runner ~= nil then
				runner:lost(body)
			end
		end,
		warn = function(reason: string, detail: string?)
			table.insert(w.warnings, reason .. " " .. tostring(detail))
		end,
	})
	local r = VenueCrowd.new({
		id = "Stadium",
		levels = LEVELS,
		counts = COUNTS,
		flow = FLOW,
		spots = SPOTS,
		entrances = ENTRANCES,
		exits = EXITS,
		seed = 1,
		keyed = KeyedRandom.unit,
		level = function(): string?
			return s.value
		end,
		changed = function(cb: () -> ()): () -> ()
			table.insert(s.onChange, cb)
			return function() end
		end,
		enabled = function(): boolean
			return true
		end,
		tick = function(cb: (number) -> ()): () -> ()
			table.insert(s.onTick, cb)
			return function()
				table.clear(s.onTick)
			end
		end,
		adapter = adapter,
		warn = function() end,
	})
	runner = r
	function s.run(n: number)
		for _ = 1, n do
			s.now += TICK
			for _, cb in table.clone(s.onTick) do
				cb(s.now)
			end
		end
	end
	function s.set(v: string)
		s.value = v
		for _, cb in s.onChange do
			cb()
		end
	end
	return r, s, adapter
end

local function retiredCount(w: World): number
	local n = 0
	for _, b in w.bodies do
		if b.retired then
			n += 1
		end
	end
	return n
end

test("a tick never waits on a build: it returns with the builds under way, each arrival held for its body", function()
	local w = world()
	local r, s = stadium(w, LEVELS.Low)
	r:start()
	s.run(SETTLE)
	eq(#w.builds, COUNT, "every build under way, none landed")
	eq(#w.bodies, 0, "no body yet")
	w.finish(END.Land)
	eq(#w.bodies, 1, "the first body in")
	eq(#w.bodies[1].walks, 1, "its arrival walk handed on")
	eq(w.bodies[1].walks[1], SPOTS[1], "to the runner's spot")
	r:stop()
	w.finishAll(END.Land)
end)

test("a build under way counts as present: the runner admits no more than its count", function()
	local w = world()
	local r, s = stadium(w, LEVELS.Low)
	r:start()
	s.run(SETTLE * 2)
	eq(r:count(), COUNT, "the count held")
	eq(#w.builds, COUNT, "no build past it")
	r:stop()
	w.finishAll(END.Land)
end)

test("a failed build frees its spot, leaks no body, and the next tick admits another; each failure warned", function()
	local w = world()
	local r, s = stadium(w, LEVELS.Low)
	r:start()
	s.run(SETTLE)
	w.finish(END.None)
	w.finish(END.Error)
	eq(w.lostCalls, 2, "both lost")
	eq(r:count(), COUNT - 2, "off the count")
	eq(#w.bodies, 0, "no body made")
	eq(#w.warnings, 2, "the 1st and 2nd failures warned")
	check(string.find(w.warnings[2], BOOM, 1, true) ~= nil, "the error said: " .. w.warnings[2])
	s.run(SETTLE)
	eq(#w.builds, COUNT, "two more builds")
	w.finishAll(END.Land)
	eq(r:count(), COUNT, "the count whole")
	local seen: { [Point]: boolean } = {}
	for _, b in w.bodies do
		check(seen[b.walks[1]] == nil, "two bodies on one spot")
		seen[b.walks[1]] = true
	end
	r:stop()
	eq(retiredCount(w), COUNT, "every body retired: none leaked")
end)

test("failures are warned with their count on powers of two, so repeats are rate-limited but seen", function()
	local w = world()
	local r, s = stadium(w, LEVELS.Low)
	r:start()
	for _ = 1, 3 do
		s.run(SETTLE)
		w.finishAll(END.None)
	end
	eq(w.lostCalls, 3 * COUNT, "every one lost")
	-- 12 failures: warned at 1, 2, 4 and 8
	eq(#w.warnings, 4, "warned on powers of two")
	check(string.find(w.warnings[4], "8", 1, true) ~= nil, "the count said: " .. w.warnings[4])
	r:stop()
end)

test("a build that fails without yielding is lost once the runner holds it", function()
	local w = world()
	w.instant = END.Error
	local r, s = stadium(w, LEVELS.Low)
	r:start()
	s.run(SETTLE)
	eq(r:count(), 0, "none held")
	check(w.lostCalls > 0, "lost")
	w.instant = END.Land
	s.run(SETTLE)
	eq(r:count(), COUNT, "the count whole once builds land")
	r:stop()
	eq(retiredCount(w), COUNT, "every body retired")
end)

test("a stop while building: each body is retired as it lands, never walked", function()
	local w = world()
	local r, s = stadium(w, LEVELS.Low)
	r:start()
	s.run(SETTLE)
	r:stop()
	w.finishAll(END.Land)
	eq(#w.bodies, COUNT, "built")
	eq(retiredCount(w), COUNT, "every one retired")
	for _, b in w.bodies do
		eq(#b.walks, 0, "never walked")
	end
	eq(w.lostCalls, 0, "nothing lost")
end)

test("sent out while building: the runner retires it at once and its body goes as it lands", function()
	local w = world()
	local r, s = stadium(w, LEVELS.Low)
	r:start()
	s.run(SETTLE)
	s.set(LEVELS.Off)
	s.run(SETTLE)
	eq(r:bodies(), 0, "all retired by the runner")
	w.finishAll(END.Land)
	eq(retiredCount(w), COUNT, "each body retired as it landed")
	for _, b in w.bodies do
		eq(#b.walks, 0, "never walked")
	end
	r:stop()
end)

test("at: nil while building, the inner body's point once built", function()
	local w = world()
	local _, _, adapter = stadium(w, LEVELS.Low)
	local at = adapter.at
	assert(at ~= nil, "an at")
	local handle = adapter.spawn(1, ENTRANCES[1])
	assert(handle ~= nil, "a handle")
	eq(at(handle), nil, "nil while building")
	w.finish(END.Land)
	eq(at(handle), ENTRANCES[1], "the body's own")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("venuebuilds: " .. table.concat(failed, ", "))
end
