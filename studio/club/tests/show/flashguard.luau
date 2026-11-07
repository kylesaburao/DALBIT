--!strict
-- Offline tests for the room's aggregate flash guard (studio/club/client/Show/FlashGuard.luau): the cap holds in
-- every window over many keyed random multi-family streams, a higher-ranked family displaces a lower one, onsets
-- within the cluster window count as one flash, one rank and one priority equal RoomMath.flashSchedule, reduced
-- motion accepts nothing, compiles are deterministic and order-free, the gate's tolerance edges, two plans queried
-- interleaved answer independently (no module-level state), and invalid input.
-- Run from the repo root:
--     luau studio/club/tests/show/flashguard.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
-- The params here are test values: the adapter fills the real ones from Kit.
local FlashGuard = require("../../client/Show/FlashGuard")
local KeyedRandom = require("../../client/Show/KeyedRandom")
local RoomMath = require("../../client/Show/RoomMath")
local RoomNames = require("../../client/Show/RoomNames")
local RoomTypes = require("../../client/Show/RoomTypes")
local ShowNames = require("../../client/Show/ShowNames")

type FlashRequest = RoomTypes.FlashRequest
type FlashParams = RoomTypes.FlashParams
type FlashPlan = RoomTypes.FlashPlan
type RoomFamily = RoomTypes.RoomFamily
type FlashGate = RoomTypes.FlashGate

local Family = RoomNames.RoomFamily
local NAN = 0 / 0
local INF = math.huge

-- the user's order: heads, then the architecture tier, then lasers, then events; atmosphere last
local RANK: RoomTypes.FlashRank = {
	[Family.Heads] = 4,
	[Family.Architecture] = 3,
	[Family.Lasers] = 2,
	[Family.Events] = 1,
	[Family.Atmosphere] = 0,
}
local FAMILIES: { RoomFamily } = { Family.Heads, Family.Architecture, Family.Lasers, Family.Events, Family.Atmosphere }
local MAX_RATE = 3
local WINDOW = 1
-- a power of two, so a member exactly CLUSTER after its start is exact in binary
local CLUSTER = 1 / 16
local STREAMS = 200
local STREAM_REQUESTS = 80
local STREAM_SECONDS = 12

local function params(clusterWindow: number): FlashParams
	return { maxRate = MAX_RATE, window = WINDOW, clusterWindow = clusterWindow, rank = RANK }
end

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

local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

local function compiled(requests: { FlashRequest }, p: FlashParams, reduceMotion: boolean): FlashPlan
	local outcome = FlashGuard.compile(requests, p, reduceMotion)
	if not outcome.ok then
		error("compile failed: " .. outcome.reason, 2)
	end
	return outcome.value
end

local function rejected(requests: { FlashRequest }, p: FlashParams, what: string)
	local outcome = FlashGuard.compile(requests, p, false)
	check(not outcome.ok, what .. ": accepted")
	if not outcome.ok then
		check(outcome.reason == ShowNames.Reason.InvalidInput, what .. ": wrong reason " .. outcome.reason)
	end
end

local EMPTY: { number } = table.freeze({})

-- a family's accepted onset times, empty when it has none
local function timesOf(plan: FlashPlan, family: RoomFamily): { number }
	local times = plan.familyTimes[family]
	if times == nil then
		return EMPTY
	end
	return times
end

local function request(id: string, time: number, family: RoomFamily, priority: number): FlashRequest
	return { id = id, time = time, family = family, priority = priority }
end

local function unit(stream: number, i: number, field: string): number
	return KeyedRandom.unit({ "flashguard", KeyedRandom.fromInt(stream), KeyedRandom.fromInt(i), field })
end

-- a dense keyed random stream over every family, times quantised to milliseconds so equal times occur
local function stream(n: number, families: { RoomFamily }, samePriority: boolean): { FlashRequest }
	local out = {}
	for i = 1, STREAM_REQUESTS do
		local time = math.floor(unit(n, i, "time") * STREAM_SECONDS * 1000) / 1000
		local family: RoomFamily = families[1 + math.floor(unit(n, i, "family") * #families)]
		local priority = if samePriority then 0 else math.floor(unit(n, i, "priority") * 4)
		table.insert(out, request("r" .. i, time, family, priority))
	end
	return out
end

local function sameList(a: { number }, b: { number }, what: string)
	check(#a == #b, string.format("%s: %d vs %d entries", what, #a, #b))
	for i = 1, #a do
		check(a[i] == b[i], string.format("%s: entry %d %.17g vs %.17g", what, i, a[i], b[i]))
	end
end

local function sameSet(a: { [string]: boolean }, b: { [string]: boolean }, what: string)
	for id in a do
		check(b[id] == true, what .. ": " .. id .. " only in the first")
	end
	for id in b do
		check(a[id] == true, what .. ": " .. id .. " only in the second")
	end
end

test("the cap holds in every window over keyed random multi-family streams", function()
	for n = 1, STREAMS do
		local plan = compiled(stream(n, FAMILIES, false), params(CLUSTER), false)
		check(#plan.starts > 0, "stream " .. n .. ": nothing accepted")
		for _, s in plan.starts do
			local inWindow = FlashGuard.count(plan, s - WINDOW, s)
			check(
				inWindow <= MAX_RATE * WINDOW,
				string.format("stream %d: %d starts in the window ending %g", n, inWindow, s)
			)
		end
		-- every accepted member's time is in its family's list
		local members = 0
		for k = 1, #FAMILIES do
			local family: RoomFamily = FAMILIES[k]
			members += #timesOf(plan, family)
		end
		local ids = 0
		for _ in FlashGuard.acceptedIds(plan) do
			ids += 1
		end
		check(members == ids, "stream " .. n .. ": family times and ids disagree")
		-- the stream is denser than the cap, so the guard must drop some
		check(ids < STREAM_REQUESTS, "stream " .. n .. ": nothing dropped")
	end
end)

test("the count takes the guard's window: a start on the window's edge, by float noise, isn't in it", function()
	local late = WINDOW - RoomMath.FLASH_SLACK / 2
	local plan = compiled({
		request("first", 0, Family.Lasers, 0),
		request("second", late, Family.Lasers, 0),
	}, { maxRate = 1, window = WINDOW, clusterWindow = 0, rank = RANK }, false)
	check(FlashGuard.accepted(plan, "first") and FlashGuard.accepted(plan, "second"), "the guard refused an edge start")
	check(FlashGuard.count(plan, late - WINDOW, late) == 1, "the count took the edge start into the window")
	check(FlashGuard.count(plan, -INF, INF) == 2, "not two starts")
end)

test("a heads onset displaces a laser onset in the same window", function()
	local plan = compiled({
		request("laser1", 0, Family.Lasers, 9),
		request("laser2", 0.25, Family.Lasers, 9),
		request("laser3", 0.5, Family.Lasers, 9),
		request("heads", 0.75, Family.Heads, 0),
	}, params(0), false)
	check(FlashGuard.accepted(plan, "heads"), "heads dropped")
	check(FlashGuard.accepted(plan, "laser1") and FlashGuard.accepted(plan, "laser2"), "early lasers dropped")
	check(not FlashGuard.accepted(plan, "laser3"), "the third laser kept")
	check(FlashGuard.count(plan, -INF, INF) == MAX_RATE, "not three starts")
end)

test("the architecture tier displaces lasers, and lasers displace events", function()
	local plan = compiled({
		request("events", 0, Family.Events, 0),
		request("lasers", 0.25, Family.Lasers, 0),
		request("arch", 0.5, Family.Architecture, 0),
	}, { maxRate = 2, window = WINDOW, clusterWindow = 0, rank = RANK }, false)
	check(FlashGuard.accepted(plan, "arch") and FlashGuard.accepted(plan, "lasers"), "a higher tier dropped")
	check(not FlashGuard.accepted(plan, "events"), "events kept over higher tiers")
end)

test("two families within the cluster window are one flash, both accepted", function()
	local plan = compiled({
		request("heads", 1, Family.Heads, 0),
		request("laser", 1 + CLUSTER, Family.Lasers, 0),
		request("late", 1 + 2 * CLUSTER + CLUSTER, Family.Lasers, 0),
	}, params(CLUSTER), false)
	check(FlashGuard.accepted(plan, "heads") and FlashGuard.accepted(plan, "laser"), "a cluster member dropped")
	check(FlashGuard.count(plan, 0, 1) == 1, "the cluster counted more than once")
	check(FlashGuard.count(plan, -INF, INF) == 2, "the late laser isn't its own cluster")
	check(FlashGuard.allowedAt(plan, Family.Lasers, 1 + CLUSTER, 0), "the laser member's own time not allowed")
end)

test("a cluster takes its highest member's rank", function()
	local plan = compiled({
		request("laser1", 0, Family.Lasers, 0),
		request("laser2", 0.25, Family.Lasers, 0),
		request("laser3", 0.5, Family.Lasers, 0),
		request("events", 0.75, Family.Events, 0),
		request("heads", 0.75 + CLUSTER, Family.Heads, 0),
	}, params(CLUSTER), false)
	check(
		FlashGuard.accepted(plan, "events") and FlashGuard.accepted(plan, "heads"),
		"the heads-ranked cluster dropped"
	)
	check(not FlashGuard.accepted(plan, "laser3"), "the third laser kept")
end)

test("one rank and one priority equal RoomMath.flashSchedule", function()
	for n = 1, STREAMS do
		local requests = stream(n, { Family.Lasers }, true)
		local times = {}
		for _, r in requests do
			table.insert(times, r.time)
		end
		for _, p in { params(0), { maxRate = MAX_RATE, window = 2, clusterWindow = 0, rank = RANK } } do
			local plan = compiled(requests, p, false)
			local expected = RoomMath.flashSchedule(times, math.floor(p.maxRate * p.window), p.window)
			sameList(plan.starts, expected, "stream " .. n)
		end
	end
end)

test("reduced motion accepts nothing and still checks its input", function()
	local plan = compiled(stream(1, FAMILIES, false), params(CLUSTER), true)
	check(next(FlashGuard.acceptedIds(plan)) == nil, "an id accepted")
	check(FlashGuard.count(plan, -INF, INF) == 0, "a start accepted")
	for k = 1, #FAMILIES do
		local family: RoomFamily = FAMILIES[k]
		check(#timesOf(plan, family) == 0, family .. " has times")
	end
	local outcome = FlashGuard.compile({ request("bad", NAN, Family.Heads, 0) }, params(CLUSTER), true)
	check(not outcome.ok, "NaN accepted under reduced motion")
end)

test("two compiles are equal and input order is irrelevant", function()
	for n = 1, STREAMS do
		local requests = stream(n, FAMILIES, false)
		local reversed = {}
		for i = #requests, 1, -1 do
			table.insert(reversed, requests[i])
		end
		local a = compiled(requests, params(CLUSTER), false)
		local b = compiled(requests, params(CLUSTER), false)
		local c = compiled(reversed, params(CLUSTER), false)
		sameList(a.starts, b.starts, "stream " .. n .. " twice")
		sameList(a.starts, c.starts, "stream " .. n .. " reversed")
		sameSet(a.acceptedIds, c.acceptedIds, "stream " .. n .. " reversed ids")
		for k = 1, #FAMILIES do
			local family: RoomFamily = FAMILIES[k]
			sameList(timesOf(a, family), timesOf(c, family), "stream " .. n .. " " .. family)
		end
	end
end)

test("the gate holds at its tolerance edges", function()
	local tolerance = 0.25
	local plan = compiled({ request("heads", 2, Family.Heads, 0) }, params(0), false)
	local gate: FlashGate = FlashGuard.gate(plan, Family.Heads, tolerance)
	for _, t in { 2, 2 - tolerance, 2 + tolerance } do
		check(FlashGuard.allowedAt(plan, Family.Heads, t, tolerance), "edge " .. t .. " refused")
		check(gate(t), "gate edge " .. t .. " refused")
	end
	for _, t in { 2 - tolerance - 1e-9, 2 + tolerance + 1e-9, NAN, INF, -INF } do
		check(not FlashGuard.allowedAt(plan, Family.Heads, t, tolerance), "outside " .. t .. " allowed")
		check(not gate(t), "gate outside " .. t .. " allowed")
	end
	check(not FlashGuard.allowedAt(plan, Family.Lasers, 2, tolerance), "another family allowed")
	check(not FlashGuard.allowedAt(plan, Family.Heads, 2.1, 0), "zero tolerance allowed off the onset")
end)

test("two plans from different requests answer independently when queried interleaved", function()
	local tolerance = 0.25
	local first = compiled({ request("a", 1, Family.Heads, 0) }, params(0), false)
	local second = compiled({ request("b", 3, Family.Heads, 0), request("c", 5, Family.Lasers, 0) }, params(0), false)
	local firstGate: FlashGate = FlashGuard.gate(first, Family.Heads, tolerance)
	local secondGate: FlashGate = FlashGuard.gate(second, Family.Heads, tolerance)
	for _ = 1, 3 do
		check(firstGate(1) and not secondGate(1), "first's onset leaked")
		check(secondGate(3) and not firstGate(3), "second's onset leaked")
		check(FlashGuard.accepted(first, "a") and not FlashGuard.accepted(second, "a"), "first's id leaked")
		check(FlashGuard.accepted(second, "c") and not FlashGuard.accepted(first, "c"), "second's id leaked")
		check(FlashGuard.count(first, -INF, INF) == 1 and FlashGuard.count(second, -INF, INF) == 2, "counts mixed")
		check(not FlashGuard.allowedAt(first, Family.Lasers, 5, tolerance), "second's laser leaked")
		check(FlashGuard.allowedAt(second, Family.Lasers, 5, tolerance), "second's laser lost")
	end
end)

test("invalid input is rejected", function()
	local good = request("a", 0, Family.Heads, 0)
	rejected({ good, request("a", 1, Family.Lasers, 0) }, params(0), "duplicate id")
	rejected({ request("", 0, Family.Heads, 0) }, params(0), "empty id")
	rejected({ request("nan", NAN, Family.Heads, 0) }, params(0), "NaN time")
	rejected({ request("inf", INF, Family.Heads, 0) }, params(0), "infinite time")
	rejected({ request("p", 0, Family.Heads, NAN) }, params(0), "NaN priority")
	rejected({ good }, { maxRate = MAX_RATE, window = 0, clusterWindow = 0, rank = RANK }, "zero window")
	rejected({ good }, { maxRate = MAX_RATE, window = INF, clusterWindow = 0, rank = RANK }, "infinite window")
	rejected({ good }, { maxRate = -1, window = WINDOW, clusterWindow = 0, rank = RANK }, "negative rate")
	rejected({ good }, { maxRate = NAN, window = WINDOW, clusterWindow = 0, rank = RANK }, "NaN rate")
	rejected({ good }, { maxRate = MAX_RATE, window = WINDOW, clusterWindow = -1, rank = RANK }, "negative cluster")
	rejected({ good }, { maxRate = MAX_RATE, window = WINDOW, clusterWindow = 0, rank = {} }, "missing rank")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("flashguard: " .. #failed .. " failed: " .. table.concat(failed, ", "))
end
