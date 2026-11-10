--!strict
-- Offline tests for the per-emitter flash limit (studio/club/client/Show/FlashGuard.luau): one emitter flashes at most
-- RATE times a second, different emitters are independent (no shared room count, across and within families), the
-- same flash asked twice is one flash and a seek back starts the emitter again, reduced motion accepts nothing, every
-- emitter's accepted flashes stand at least 1 / RATE apart over many keyed random multi-family streams, compiles are
-- deterministic and order-free, the gate's tolerance edges, two plans queried interleaved answer independently (no
-- module-level state), and invalid input.
-- Run from the repo root:
--     luau studio/club/tests/show/flashguard.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
-- The params here are test values: the adapter fills the real ones from Kit.
local FlashGuard = require("../../client/Show/FlashGuard")
local KeyedRandom = require("../../client/Show/KeyedRandom")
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

local FAMILIES: { RoomFamily } = { Family.Heads, Family.Architecture, Family.Lasers, Family.Events, Family.Atmosphere }
local RATE = 10
local GAP = 1 / RATE
-- a dyadic frame step, so frame times are exact in binary
local FRAME = 1 / 64
local RUN_SECONDS = 5
local STREAMS = 200
local STREAM_REQUESTS = 80
local STREAM_SECONDS = 12
-- the emitter ids a stream's event requests draw from
local STREAM_EMITTERS = { "jet1", "jet2", "jet3" }

local PARAMS: FlashParams = { maxRate = RATE }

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

local function request(id: string, time: number, family: RoomFamily, emitters: { string }?): FlashRequest
	return { id = id, time = time, family = family, priority = 0, emitters = emitters }
end

local function unit(stream: number, i: number, field: string): number
	return KeyedRandom.unit({ "flashguard", KeyedRandom.fromInt(stream), KeyedRandom.fromInt(i), field })
end

-- a dense keyed random stream over every family, times quantised to milliseconds so equal times occur; an events
-- request names one or two of STREAM_EMITTERS
local function stream(n: number): { FlashRequest }
	local out = {}
	for i = 1, STREAM_REQUESTS do
		local time = math.floor(unit(n, i, "time") * STREAM_SECONDS * 1000) / 1000
		local family: RoomFamily = FAMILIES[1 + math.floor(unit(n, i, "family") * #FAMILIES)]
		local emitters: { string }? = nil
		if family == Family.Events then
			local first = 1 + math.floor(unit(n, i, "emitter") * #STREAM_EMITTERS)
			emitters = { STREAM_EMITTERS[first] }
			if unit(n, i, "pair") < 0.5 then
				table.insert(emitters, STREAM_EMITTERS[first % #STREAM_EMITTERS + 1])
			end
		end
		table.insert(out, request("r" .. i, time, family, emitters))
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

-- the most of times (ascending) in any half-open second (s - 1, s]
local function busiestSecond(times: { number }): number
	local most, first = 0, 1
	for k, s in times do
		while times[first] <= s - 1 do
			first += 1
		end
		most = math.max(most, k - first + 1)
	end
	return most
end

-- an emitter asked every frame for RUN_SECONDS: its accepted times
local function everyFrame(state: FlashGuard.EmitterState, key: string): { number }
	local times = {}
	for i = 0, RUN_SECONDS / FRAME do
		local t = i * FRAME
		if FlashGuard.emitter(state, key, t, RATE) then
			table.insert(times, t)
		end
	end
	return times
end

test("one emitter flashes at most RATE times a second, each flash at least 1 / RATE after the last", function()
	local times = everyFrame(FlashGuard.emitters(), "laser1")
	check(#times > RUN_SECONDS, "the emitter barely flashed: " .. #times)
	check(busiestSecond(times) <= RATE, "more than RATE in a second: " .. busiestSecond(times))
	for k = 2, #times do
		check(times[k] - times[k - 1] >= GAP, string.format("two flashes %.4f s apart", times[k] - times[k - 1]))
	end
end)

test("different emitters are independent: one emitter's flashes take nothing from another's", function()
	local state = FlashGuard.emitters()
	local alone = everyFrame(FlashGuard.emitters(), "lamp2")
	local first = everyFrame(state, "lamp1")
	local second = everyFrame(state, "lamp2")
	sameList(second, alone, "lamp2 beside lamp1")
	sameList(first, alone, "lamp1 beside lamp2")
	-- in a plan: two families at one moment, and two events on different jets, are all accepted
	local plan = compiled({
		request("heads", 1, Family.Heads),
		request("laser", 1 + FRAME, Family.Lasers),
		request("arch", 1 + 2 * FRAME, Family.Architecture),
		request("jetA", 1, Family.Events, { "jet1" }),
		request("jetB", 1 + FRAME, Family.Events, { "jet2" }),
	}, PARAMS, false)
	for _, id in { "heads", "laser", "arch", "jetA", "jetB" } do
		check(FlashGuard.accepted(plan, id), id .. " refused beside another emitter")
	end
end)

test("an emitter's second flash inside its gap is refused, whatever the family's other emitters do", function()
	local plan = compiled({
		request("laser1", 0, Family.Lasers),
		request("laser2", GAP / 2, Family.Lasers),
		request("laser3", GAP, Family.Lasers),
		request("jetA", 0, Family.Events, { "jet1", "jet2" }),
		request("jetB", GAP / 2, Family.Events, { "jet2", "jet3" }),
		request("jetC", GAP / 2, Family.Events, { "jet3" }),
	}, PARAMS, false)
	check(FlashGuard.accepted(plan, "laser1") and FlashGuard.accepted(plan, "laser3"), "a lasers flash on its gap lost")
	check(not FlashGuard.accepted(plan, "laser2"), "a lasers flash inside the gap kept")
	check(not FlashGuard.accepted(plan, "jetB"), "an event sharing a jet inside its gap kept")
	check(FlashGuard.accepted(plan, "jetC"), "an event on a free jet refused")
	local times = FlashGuard.emitterTimes(plan)
	sameList(times[FlashGuard.emitterKey(Family.Events, "jet3")], { GAP / 2 }, "jet3's flashes")
	sameList(times[FlashGuard.emitterKey(Family.Lasers, nil)], { 0, GAP }, "the lasers' flashes")
end)

test("the same flash asked twice is one flash, and a seek back starts the emitter again", function()
	local state = FlashGuard.emitters()
	check(FlashGuard.emitter(state, "head1", 4, RATE), "the first flash refused")
	check(FlashGuard.emitter(state, "head1", 4, RATE), "the same flash refused")
	check(not FlashGuard.emitter(state, "head1", 4 + GAP / 2, RATE), "a flash inside the gap accepted")
	check(FlashGuard.emitter(state, "head1", 1, RATE), "a seek back refused")
	check(not FlashGuard.emitter(state, "head1", 1 + GAP / 2, RATE), "the seek back didn't start the emitter again")
	check(not FlashGuard.emitter(state, "head1", NAN, RATE), "a NaN time accepted")
	check(not FlashGuard.emitter(state, "head2", 0, 0), "a zero rate accepted")
	check(not FlashGuard.emitter(state, "head2", 0, NAN), "a NaN rate accepted")
	local plan = compiled({ request("a", 2, Family.Heads), request("b", 2, Family.Heads) }, PARAMS, false)
	check(FlashGuard.accepted(plan, "a") and FlashGuard.accepted(plan, "b"), "a same-time member refused")
	sameList(FlashGuard.emitterTimes(plan)[Family.Heads], { 2 }, "one flash")
end)

test("every emitter's accepted flashes stand 1 / RATE apart over keyed random multi-family streams", function()
	for n = 1, STREAMS do
		local plan = compiled(stream(n), PARAMS, false)
		local ids = 0
		for _ in FlashGuard.acceptedIds(plan) do
			ids += 1
		end
		check(ids > 0, "stream " .. n .. ": nothing accepted")
		check(ids < STREAM_REQUESTS, "stream " .. n .. ": nothing dropped")
		for key, times in FlashGuard.emitterTimes(plan) do
			check(busiestSecond(times) <= RATE, "stream " .. n .. ": " .. key .. " over RATE in a second")
			for k = 2, #times do
				check(times[k] - times[k - 1] >= GAP, "stream " .. n .. ": " .. key .. " inside its gap")
			end
		end
		local members = 0
		for k = 1, #FAMILIES do
			local family: RoomFamily = FAMILIES[k]
			members += #timesOf(plan, family)
		end
		check(members == ids, "stream " .. n .. ": family times and ids disagree")
	end
end)

test("reduced motion accepts nothing and still checks its input", function()
	local plan = compiled(stream(1), PARAMS, true)
	check(next(FlashGuard.acceptedIds(plan)) == nil, "an id accepted")
	check(next(FlashGuard.emitterTimes(plan)) == nil, "an emitter flashed")
	for k = 1, #FAMILIES do
		local family: RoomFamily = FAMILIES[k]
		check(#timesOf(plan, family) == 0, family .. " has times")
	end
	local outcome = FlashGuard.compile({ request("bad", NAN, Family.Heads) }, PARAMS, true)
	check(not outcome.ok, "NaN accepted under reduced motion")
end)

test("two compiles are equal and input order is irrelevant", function()
	for n = 1, STREAMS do
		local requests = stream(n)
		local reversed = {}
		for i = #requests, 1, -1 do
			table.insert(reversed, requests[i])
		end
		local a = compiled(requests, PARAMS, false)
		local b = compiled(requests, PARAMS, false)
		local c = compiled(reversed, PARAMS, false)
		sameSet(a.acceptedIds, b.acceptedIds, "stream " .. n .. " twice")
		sameSet(a.acceptedIds, c.acceptedIds, "stream " .. n .. " reversed ids")
		for k = 1, #FAMILIES do
			local family: RoomFamily = FAMILIES[k]
			sameList(timesOf(a, family), timesOf(c, family), "stream " .. n .. " " .. family)
		end
	end
end)

test("the gate holds at its tolerance edges", function()
	local tolerance = 0.25
	local plan = compiled({ request("heads", 2, Family.Heads) }, PARAMS, false)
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
	local first = compiled({ request("a", 1, Family.Heads) }, PARAMS, false)
	local second = compiled({ request("b", 3, Family.Heads), request("c", 5, Family.Lasers) }, PARAMS, false)
	local firstGate: FlashGate = FlashGuard.gate(first, Family.Heads, tolerance)
	local secondGate: FlashGate = FlashGuard.gate(second, Family.Heads, tolerance)
	for _ = 1, 3 do
		check(firstGate(1) and not secondGate(1), "first's onset leaked")
		check(secondGate(3) and not firstGate(3), "second's onset leaked")
		check(FlashGuard.accepted(first, "a") and not FlashGuard.accepted(second, "a"), "first's id leaked")
		check(FlashGuard.accepted(second, "c") and not FlashGuard.accepted(first, "c"), "second's id leaked")
		check(not FlashGuard.allowedAt(first, Family.Lasers, 5, tolerance), "second's laser leaked")
		check(FlashGuard.allowedAt(second, Family.Lasers, 5, tolerance), "second's laser lost")
	end
end)

test("invalid input is rejected", function()
	local good = request("a", 0, Family.Heads)
	rejected({ good, request("a", 1, Family.Lasers) }, PARAMS, "duplicate id")
	rejected({ request("", 0, Family.Heads) }, PARAMS, "empty id")
	rejected({ request("nan", NAN, Family.Heads) }, PARAMS, "NaN time")
	rejected({ request("inf", INF, Family.Heads) }, PARAMS, "infinite time")
	rejected({ { id = "p", time = 0, family = Family.Heads, priority = NAN } }, PARAMS, "NaN priority")
	rejected({ request("e", 0, Family.Events, { "" }) }, PARAMS, "empty emitter id")
	rejected({ good }, { maxRate = 0 }, "zero rate")
	rejected({ good }, { maxRate = -1 }, "negative rate")
	rejected({ good }, { maxRate = NAN }, "NaN rate")
	rejected({ good }, { maxRate = INF }, "infinite rate")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("flashguard: " .. #failed .. " failed: " .. table.concat(failed, ", "))
end
