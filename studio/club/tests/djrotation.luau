--!strict
-- Offline tests for a venue's DJ counters, the "counter" rotation kind (the pure module studio/club/DjRotation.luau):
-- the start's assignment, the headliner's move at each track change, the replay a restarted server uses, the walk round
-- the ring, and the fallbacks. Run from the repo root:
--     luau studio/club/tests/djrotation.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The ring is the
-- tests' own (the stadium's shape, not its numbers): 10 counters on a 39-stud circle (a 24 m deck) at height 8.3,
-- and a cast of 7 (a headliner and 6 hype DJs); the path cfg is the tests' own too.
local DjRotation = require("../DjRotation")
local KeyedRandom = require("../client/Show/KeyedRandom")

type Point = DjRotation.Point
type Counter = DjRotation.Counter
type Assignment = DjRotation.Assignment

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

local N = 10
local CAST = 7
local COUNTER_KIND = "counter" -- the assignment's kind label (the test's own value)
local RADIUS = 39 / 2
local HEIGHT = 8.3
local CENTRE: Point = { x = 40, y = -12, z = HEIGHT }
local CFG: DjRotation.PathCfg = { Lane = -3, Step = 2 }
local CLEAR = 2.5 -- how near a hype DJ's Stand the lane may come (the lane is 3 studs in)
local SEED = "stadium"
local TRACKS = 25

local stations: { string } = {}
local counters: { Counter } = {}
for i = 1, N do
	local angle = (i - 1) * 2 * math.pi / N
	local station = "C" .. i
	table.insert(stations, station)
	table.insert(counters, {
		Station = station,
		Stand = {
			x = CENTRE.x + RADIUS * math.cos(angle),
			y = CENTRE.y + RADIUS * math.sin(angle),
			z = HEIGHT,
		},
	})
end

local function stand(station: string): Point
	for _, c in counters do
		if c.Station == station then
			return c.Stand
		end
	end
	error("no counter " .. station)
end

local function distinctSeats(a: Assignment, what: string)
	local seen: { [string]: boolean } = {}
	for i = 1, a.castSize do
		local s = a.seats[i]
		ok(s ~= nil, what .. ": DJ " .. i .. " has a counter")
		ok(not seen[s], what .. ": two DJs share " .. s)
		ok(table.find(stations, s) ~= nil, what .. ": " .. s .. " is a counter")
		seen[s] = true
	end
end

-- the run of a show: assign, then next for every track change
local function run(): { Assignment }
	local a = DjRotation.assign(stations, CAST)
	assert(a ~= nil, "assign")
	local out = { a }
	for t = 2, TRACKS do
		local after, move, reason = DjRotation.next(a, t, SEED, KeyedRandom)
		eq(reason, nil, "track " .. t .. " reason")
		assert(move ~= nil, "track " .. t .. " has a move")
		eq(move.from, a.seats[1], "the move starts at the headliner's counter")
		eq(move.to, after.seats[1], "the move ends at its new counter")
		eq(move.track, t, "the move's track")
		a = after
		table.insert(out, a)
	end
	return out
end

test("assign: seven DJs on seven different counters, hype spread round the ring", function()
	local a, reason = DjRotation.assign(stations, CAST, COUNTER_KIND)
	assert(a ~= nil, "assigned")
	eq(reason, nil, "no fallback")
	eq(a.kind, COUNTER_KIND, "kind")
	eq(a.track, 1, "the first track's")
	distinctSeats(a, "start")
	local expected = { "C1", "C2", "C4", "C6", "C7", "C9" } -- floor((j - 1) * 10 / 6) + 1
	for j, s in expected do
		eq(a.seats[1 + j], s, "hype DJ " .. j)
	end
	eq(a.seats[1], "C3", "the headliner on the first free counter as far as any from a hype DJ")
end)

test("assign: four on stage across the ten counters", function()
	local a, reason = DjRotation.assign(stations, 4, COUNTER_KIND)
	assert(a ~= nil, "assigned")
	eq(reason, nil, "no fallback")
	distinctSeats(a, "four on stage")
	local expected = { "C1", "C4", "C7" } -- floor((j - 1) * 10 / 3) + 1
	for j, s in expected do
		eq(a.seats[1 + j], s, "hype DJ " .. j)
	end
	eq(a.seats[1], "C9", "the headliner on the free counter farthest from a hype DJ")
	eq(a.seats[5], nil, "no fifth seat")
end)

test("next: the headliner moves every track, never to its last counter or a hype DJ's", function()
	local shows = run()
	local hype = table.clone(shows[1].seats)
	for t = 2, #shows do
		local before, after = shows[t - 1], shows[t]
		distinctSeats(after, "track " .. t)
		ok(after.seats[1] ~= before.seats[1], "track " .. t .. ": the headliner moved")
		for i = 2, CAST do
			eq(after.seats[i], hype[i], "track " .. t .. ": hype DJ " .. (i - 1) .. " keeps its counter")
		end
	end
end)

test("next: the headliner visits more than one free counter over a show", function()
	local seen: { [string]: boolean } = {}
	local count = 0
	for _, a in run() do
		if not seen[a.seats[1]] then
			seen[a.seats[1]] = true
			count += 1
		end
	end
	ok(count >= 3, "visited " .. count .. " counters")
end)

test("determinism: same inputs, same counters; at() replays the chain for every track", function()
	local one, two = run(), run()
	for t = 1, TRACKS do
		eq(one[t].seats[1], two[t].seats[1], "track " .. t .. " repeats")
		local replay, move = DjRotation.at(stations, CAST, t, SEED, KeyedRandom)
		assert(replay ~= nil, "replayed")
		eq(replay.seats[1], one[t].seats[1], "track " .. t .. " replays")
		eq(replay.track, t, "the replay's track")
		if t == 1 then
			eq(move, nil, "no move into the first track")
		else
			assert(move ~= nil, "a move into track " .. t)
			eq(move.from, one[t - 1].seats[1], "the replay's move starts where the chain was")
		end
	end
	local other = DjRotation.at(stations, CAST, TRACKS, "another venue", KeyedRandom)
	assert(other ~= nil, "another seed")
	local differs = false
	for t = 2, TRACKS do
		local a = DjRotation.at(stations, CAST, t, "another venue", KeyedRandom)
		assert(a ~= nil, "another seed's track")
		differs = differs or a.seats[1] ~= one[t].seats[1]
	end
	ok(differs, "another seed gives another sequence")
end)

test("ringPath: from Stand to Stand along the lane, clear of the hype DJs, the shorter way", function()
	local start = DjRotation.assign(stations, CAST)
	assert(start ~= nil, "assigned")
	local hype = table.clone(start.seats)
	table.remove(hype, 1)
	for _, pair in { { "C3", "C5" }, { "C5", "C3" }, { "C3", "C10" }, { "C8", "C3" }, { "C10", "C5" } } do
		local from, to = pair[1], pair[2]
		local path, reason = DjRotation.ringPath(counters, CENTRE, from, to, CFG)
		eq(reason, nil, from .. " to " .. to .. " reason")
		assert(path ~= nil, "a path")
		local p, q = stand(from), stand(to)
		eq(path[1].x, p.x, "starts at the Stand")
		eq(path[#path].y, q.y, "ends at the new Stand")
		local swept = 0
		for i = 2, #path - 1 do
			local pt = path[i]
			local r = math.sqrt((pt.x - CENTRE.x) ^ 2 + (pt.y - CENTRE.y) ^ 2)
			ok(math.abs(r - (RADIUS + CFG.Lane)) < EPS, "on the lane")
			ok(math.abs(pt.z - HEIGHT) < EPS, "at the deck's height")
			for _, s in hype do
				local h = stand(s)
				ok(math.sqrt((pt.x - h.x) ^ 2 + (pt.y - h.y) ^ 2) > CLEAR, "clear of hype DJ at " .. s)
			end
			if i > 2 then
				local prev = path[i - 1]
				local step = math.sqrt((pt.x - prev.x) ^ 2 + (pt.y - prev.y) ^ 2)
				ok(step <= CFG.Step + EPS, "steps no longer than the cfg's")
				swept += step / (RADIUS + CFG.Lane)
			end
		end
		ok(swept <= math.pi + 1e-3, from .. " to " .. to .. " goes the shorter way (" .. swept .. " rad)")
		local i0, i1 = table.find(stations, from), table.find(stations, to)
		assert(i0 ~= nil and i1 ~= nil, "indices")
		local d = math.abs(i0 - i1)
		local expected = math.min(d, N - d) * 2 * math.pi / N
		ok(math.abs(swept - expected) < 0.05, "sweeps the shorter arc")
	end
end)

test("ringPath: the same station is its Stand; unknown stations and a bad cfg fall back", function()
	local path = DjRotation.ringPath(counters, CENTRE, "C3", "C3", CFG)
	assert(path ~= nil, "a path")
	eq(#path, 1, "one point")
	local none, reason = DjRotation.ringPath(counters, CENTRE, "C3", "nowhere", CFG)
	eq(none, nil, "no path")
	eq(reason, DjRotation.REASON.UNKNOWN_STATION, "unknown station")
	none, reason = DjRotation.ringPath(counters, CENTRE, "C3", "C5", { Lane = -3, Step = 0 })
	eq(none, nil, "no path with no step")
	eq(reason, DjRotation.REASON.BAD_PATH_CFG, "bad step")
	none, reason = DjRotation.ringPath(counters, CENTRE, "C3", "C5", { Lane = -RADIUS, Step = 2 })
	eq(reason, DjRotation.REASON.BAD_PATH_CFG, "lane at the centre")
end)

test("fallbacks: one counter (the handover kind's), duplicates, an empty cast", function()
	local a, reason = DjRotation.assign({ "Deck" }, 3)
	eq(a, nil, "the counter kind rejects one counter")
	eq(reason, DjRotation.REASON.TOO_FEW_COUNTERS, "too few counters")
	a, reason = DjRotation.assign({ "A", "B", "A" }, 2)
	eq(a, nil, "duplicate stations")
	eq(reason, DjRotation.REASON.DUPLICATE_STATION, "duplicate reason")
	a, reason = DjRotation.assign(stations, 0)
	eq(a, nil, "empty cast")
	eq(reason, DjRotation.REASON.EMPTY_CAST, "empty cast reason")
	local none = DjRotation.at({ "Deck" }, 3, 4, SEED, KeyedRandom)
	eq(none, nil, "at() rejects one counter too")
end)

test("fallbacks: more DJs than counters, and no free counter (H + 1 == N)", function()
	local four = { "A", "B", "C", "D" }
	local a, reason = DjRotation.assign(four, 6)
	assert(a ~= nil, "seated what fits")
	eq(reason, DjRotation.REASON.TOO_MANY_DJS, "too many DJs")
	for i = 1, 4 do
		ok(a.seats[i] ~= nil, "DJ " .. i .. " seated")
	end
	eq(a.seats[5], nil, "the fifth has no counter")
	eq(a.seats[6], nil, "the sixth has no counter")
	local after, move, why = DjRotation.next(a, 2, SEED, KeyedRandom)
	eq(move, nil, "nowhere to move")
	eq(why, DjRotation.REASON.NO_FREE_COUNTER, "no free counter")
	eq(after.seats[1], a.seats[1], "the headliner stays")
	local full = DjRotation.assign(four, 4)
	assert(full ~= nil, "a full ring")
	local _, m, w = DjRotation.next(full, 2, SEED, KeyedRandom)
	eq(m, nil, "H + 1 == N: no move")
	eq(w, DjRotation.REASON.NO_FREE_COUNTER, "H + 1 == N: no free counter")
	local solo = DjRotation.assign(four, 1)
	assert(solo ~= nil, "a headliner alone")
	eq(solo.seats[1], "A", "alone, on the first counter")
	local _, sm = DjRotation.next(solo, 2, SEED, KeyedRandom)
	assert(sm ~= nil, "alone, it moves")
	ok(sm.to ~= "A", "to another counter")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " DjRotation test(s) failed: " .. table.concat(failed, "; "))
end
