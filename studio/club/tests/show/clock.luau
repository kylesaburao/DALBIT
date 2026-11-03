--!strict
-- Offline tests for the show core's clock (studio/club/client/Show/BeatMap.luau, Transport.luau and EventCursor.luau):
-- every row of the golden fixture (fixtures/clock.luau, written from the archive's psc/clock.py) within the tolerance of
-- the archive's docs/18 (beat and time 1e-9; event ids exact and in order), then the explicit failures. Run from the
-- repo root:
--     luau studio/club/tests/show/clock.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
-- Two reference behaviours the rows hold and the ports keep: timeAt at the last beat interpolates the last segment, so
-- it can differ from the last knot by rounding (lastKnotRounding: 0.22000000000000003); and an event exactly maxLate
-- late fires through the lateness margin (play: "edge" at 3.6 for time 3.5, maxLate 0.1).
local BeatMap = require("../../client/Show/BeatMap")
local Transport = require("../../client/Show/Transport")
local EventCursor = require("../../client/Show/EventCursor")
local ShowNames = require("../../client/Show/ShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")
local clock = require("./fixtures/clock")

type BeatMap = BeatMap.BeatMap
type EventCursor = EventCursor.EventCursor
type ShowEvent = ShowTypes.ShowEvent
type TransportSnapshot = ShowTypes.TransportSnapshot

-- docs/18's beat and time tolerance on reference doubles
local TOLERANCE = 1e-9

-- the fixture's cursor step ops
local OP = table.freeze({ Advance = "advance", Reset = "reset" })

-- the snapshot fields the reference's Transport doesn't have, filled with the tests' own values
local SESSION = "session-test"
local TRACK = "track-test"
local DIGEST = "digest-test"
local VENUE_REVISION = 1

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	-- the wrapper returns one value, so pcall's second result is typed (the error, or nil on success)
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

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function near(a: number?, b: number, what: string)
	if a == nil or math.abs(a - b) > TOLERANCE then
		error(string.format("%s: expected %.17g, got %s", what, b, tostring(a)), 2)
	end
end

local function mapOf(times: { number }, firstBeat: number): BeatMap
	local made = BeatMap.new(times, firstBeat)
	if not made.ok then
		error("map rejected: " .. made.reason, 2)
	end
	return made.value
end

local function cursorOf(events: { ShowEvent }): EventCursor
	local made = EventCursor.new(events)
	if not made.ok then
		error("cursor rejected: " .. made.reason, 2)
	end
	return made.value
end

local function event(id: string, time: number, maxLate: number): ShowEvent
	return { id = id, time = time, maxLate = maxLate, recovery = ShowNames.Recovery.SkipOnSeek }
end

local function snapshot(
	epoch: number,
	revision: number,
	serverAnchor: number,
	songAnchor: number,
	rate: number,
	paused: boolean
): TransportSnapshot
	return {
		sessionId = SESSION,
		epoch = epoch,
		revision = revision,
		serverAnchor = serverAnchor,
		songAnchor = songAnchor,
		rate = rate,
		paused = paused,
		discontinuity = false,
		trackKey = TRACK,
		showDigest = DIGEST,
		venueRevision = VENUE_REVISION,
	}
end

local function idsOf(events: { ShowEvent }?): { string }
	if events == nil then
		error("advance rejected its input", 2)
	end
	local ids = {}
	for i, e in ipairs(events) do
		ids[i] = e.id
	end
	return ids
end

local function sameIds(got: { string }, want: { string }, what: string)
	eq(#got, #want, what .. ": count")
	for i, id in ipairs(want) do
		eq(got[i], id, string.format("%s: id %d", what, i))
	end
end

local function isInvalid<T>(outcome: ShowTypes.Outcome<T>, what: string)
	if outcome.ok then
		error(what .. ": expected a failure", 2)
	else
		eq(outcome.reason, ShowNames.Reason.InvalidInput, what)
	end
end

for _, row in ipairs(clock.beatMaps) do
	test("beat map " .. row.name .. ": beatAt and timeAt match the reference", function()
		local map = mapOf(row.times, row.firstBeat)
		for _, s in ipairs(row.beatAt) do
			near(BeatMap.beatAt(map, s.time), s.beat, string.format("beatAt(%.17g)", s.time))
		end
		for _, s in ipairs(row.timeAt) do
			near(BeatMap.timeAt(map, s.beat), s.time, string.format("timeAt(%.17g)", s.beat))
		end
	end)
end

for i, row in ipairs(clock.transports) do
	test(string.format("transport %d: position matches the reference", i), function()
		local snap = snapshot(row.epoch, row.revision, row.serverAnchor, row.songAnchor, row.rate, row.paused)
		eq(Transport.validate(snap).ok, true, "valid")
		for _, s in ipairs(row.samples) do
			near(Transport.position(snap, s.serverTime), s.position, string.format("position(%.17g)", s.serverTime))
		end
	end)
end

for _, row in ipairs(clock.cursors) do
	test("cursor " .. row.name .. ": fired ids match the reference", function()
		local events = {}
		for i, e in ipairs(row.events) do
			events[i] = event(e.id, e.time, e.maxLate)
		end
		local cursor = cursorOf(events)
		for n, step in ipairs(row.steps) do
			local what = string.format("step %d (%s %d %.17g)", n, step.op, step.epoch, step.position)
			if step.op == OP.Reset then
				eq(cursor.reset(step.epoch, step.position), true, what)
			elseif step.op == OP.Advance then
				sameIds(idsOf(cursor.advance(step.epoch, step.position, step.discontinuity)), step.ids, what)
			else
				error(what .. ": unknown op")
			end
		end
	end)
end

test("a beat map follows the analysis' beats and first beat", function()
	local made = BeatMap.fromAnalysis({
		key = TRACK,
		revision = 1,
		duration = 4,
		beats = { 1, 2, 3 },
		firstBeat = 4,
		downbeats = {},
		phrases = {},
		sections = {},
		curves = {},
		missing = {},
		confidence = nil,
		reason = ShowNames.Reason.Unknown,
	})
	if not made.ok then
		error("analysis rejected")
	end
	near(BeatMap.beatAt(made.value, 2.5), 5.5, "beatAt")
	near(BeatMap.timeAt(made.value, 6), 3, "timeAt")
end)

test("invalid beat maps fail with a reason", function()
	isInvalid(BeatMap.new({}, 0), "no knots")
	isInvalid(BeatMap.new({ 1 }, 0), "one knot")
	isInvalid(BeatMap.new({ 0, 0 / 0, 2 }, 0), "NaN knot")
	isInvalid(BeatMap.new({ 0, math.huge }, 0), "infinite knot")
	isInvalid(BeatMap.new({ 0, 1, 1, 2 }, 0), "equal knots")
	isInvalid(BeatMap.new({ 0, 2, 1 }, 0), "decreasing knots")
	isInvalid(BeatMap.new({ 0, 1 }, 0 / 0), "NaN first beat")
end)

test("a map copies its knots and rejects non-finite queries", function()
	local times = { 0, 1, 2 }
	local map = mapOf(times, 0)
	times[2] = 1.5
	near(BeatMap.beatAt(map, 1), 1, "the map keeps its own knots")
	eq(table.isfrozen(map.times), true, "knots frozen")
	eq(BeatMap.beatAt(map, 0 / 0), nil, "NaN time")
	eq(BeatMap.timeAt(map, -math.huge), nil, "infinite beat")
end)

test("bisectRight counts the elements at or below x", function()
	local sorted = { 1, 2, 2, 3 }
	eq(BeatMap.bisectRight(sorted, 0), 0, "below all")
	eq(BeatMap.bisectRight(sorted, 2), 3, "after the equal run")
	eq(BeatMap.bisectRight(sorted, 2.5), 3, "between")
	eq(BeatMap.bisectRight(sorted, 3), 4, "at the end")
	eq(BeatMap.bisectRight({}, 1), 0, "empty")
end)

test("invalid transports fail with a reason", function()
	isInvalid(Transport.validate(snapshot(1, 0, 0, 0, 0, false)), "zero rate")
	isInvalid(Transport.validate(snapshot(1, 0, 0, 0, -1, false)), "negative rate")
	isInvalid(Transport.validate(snapshot(-1, 0, 0, 0, 1, false)), "negative epoch")
	isInvalid(Transport.validate(snapshot(1, -1, 0, 0, 1, false)), "negative revision")
	isInvalid(Transport.validate(snapshot(1.5, 0, 0, 0, 1, false)), "fractional epoch")
	isInvalid(Transport.validate(snapshot(1, 0, 0 / 0, 0, 1, false)), "NaN server anchor")
	isInvalid(Transport.validate(snapshot(1, 0, 0, math.huge, 1, false)), "infinite song anchor")
	eq(Transport.position(snapshot(1, 0, 0, 0, 0, false), 1), nil, "position of an invalid snapshot")
	eq(Transport.position(snapshot(1, 0, 0, 0, 1, false), 0 / 0), nil, "position at a NaN server time")
end)

test("the beat at a server time goes through the beat map", function()
	local map = mapOf({ 0, 0.5, 1 }, 8)
	local snap = snapshot(1, 0, 100, 0, 1, false)
	near(Transport.beatAt(snap, map, 100.25), 8.5, "mid first beat")
	near(Transport.beatAt(snap, map, 200), 10, "held after the map")
	eq(Transport.beatAt(snapshot(1, 0, 100, 0, 0, false), map, 100), nil, "invalid snapshot")
end)

test("invalid events fail with a reason", function()
	isInvalid(EventCursor.new({ event("a", 1, 0.1), event("a", 2, 0.1) }), "duplicate id")
	isInvalid(EventCursor.new({ event("", 1, 0.1) }), "empty id")
	isInvalid(EventCursor.new({ event("a", 1, -0.1) }), "negative maxLate")
	isInvalid(EventCursor.new({ event("a", 1, math.huge) }), "infinite maxLate")
	isInvalid(EventCursor.new({ event("a", 0 / 0, 0.1) }), "NaN time")
end)

test("a cursor rejects non-finite steps and stays as it was", function()
	local cursor = cursorOf({ event("a", 1, 0.1) })
	eq(cursor.reset(1, 0), true, "reset")
	eq(cursor.advance(1, 0 / 0, false), nil, "NaN position")
	eq(cursor.reset(0 / 0, 0), false, "NaN epoch")
	eq(cursor.epoch(), 1, "epoch kept")
	eq(cursor.previous(), 0, "position kept")
	sameIds(idsOf(cursor.advance(1, 1, false)), { "a" }, "fires after the rejected steps")
end)

test("a cursor sorts equal times by id and copies its input", function()
	local events = { event("z", 1, 0.1), event("m", 1, 0.1), event("a", 1, 0.1) }
	local cursor = cursorOf(events)
	events[1] = event("late", 0.5, 0.1)
	eq(cursor.reset(1, 0), true, "reset")
	sameIds(idsOf(cursor.advance(1, 1, false)), { "a", "m", "z" }, "ordered by id")
end)

test("a seek far ahead replays nothing", function()
	local cursor = cursorOf({ event("a", 1, 0.1), event("b", 2, 0.1) })
	eq(cursor.reset(1, 0), true, "reset")
	sameIds(idsOf(cursor.advance(1, 10, true)), {}, "the seek")
	sameIds(idsOf(cursor.advance(1, 11, false)), {}, "after the seek")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " show clock test(s) failed: " .. table.concat(failed, "; "))
end
