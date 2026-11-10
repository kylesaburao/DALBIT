--!strict
-- Offline tests for a venue's DJ sets, the "set" rotation kind (the pure module studio/club/DjRotation.luau): the runs of
-- tracks at each set and their replay, the stand that plays each track, the walk between stands round the lane, the
-- walk between sets round the side given, and the fallbacks. Run from the repo root:
--     luau studio/club/tests/djrotation.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The ring is the
-- tests' own (the stadium's shape, not its numbers): 10 stations on a 39-stud circle at height 8.3, two sets of four,
-- runs of 1 to 4 tracks; the path cfg is the tests' own too.
local DjRotation = require("../DjRotation")
local KeyedRandom = require("../client/Show/KeyedRandom")

type Point = DjRotation.Point
type Counter = DjRotation.Counter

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
local RADIUS = 39 / 2
local HEIGHT = 8.3
local CENTRE: Point = { x = 40, y = -12, z = HEIGHT }
local CFG: DjRotation.PathCfg = { Lane = -3, Step = 2 }
local CLEAR = 2.5 -- how near another Stand the lane may come (the lane is 3 studs in)
local SEED = "stadium"
local TRACKS = 60
local SETS = 2
local RUN = { 1, 4 }
local ON_STAGE = 4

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

local function bearing(p: Point): number
	return math.atan2(p.y - CENTRE.y, p.x - CENTRE.x)
end

test("runAt: runs from track 1 at set 1, each 1 to 4 tracks, the sets taking turns", function()
	local prev = nil
	local lengths: { [number]: boolean } = {}
	for t = 1, TRACKS do
		local r, reason = DjRotation.runAt(t, SETS, SEED, KeyedRandom, RUN)
		eq(reason, nil, "track " .. t .. " reason")
		assert(r ~= nil, "a run")
		ok(r.start <= t and t < r.start + r.length, "track " .. t .. " in its run")
		ok(r.length >= RUN[1] and r.length <= RUN[2], "a run of 1 to 4")
		lengths[r.length] = true
		if t == 1 then
			eq(r.set, 1, "the first run at the first set")
			eq(r.start, 1, "from the first track")
		elseif prev ~= nil and r.start ~= prev.start then
			eq(r.start, prev.start + prev.length, "the next run follows on")
			eq(r.set, prev.set % SETS + 1, "at the other set")
		elseif prev ~= nil then
			eq(r.set, prev.set, "within a run, the same set")
		end
		prev = r
	end
	for n = RUN[1], RUN[2] do
		ok(lengths[n] == true, "a run of " .. n .. " over " .. TRACKS .. " tracks")
	end
end)

test("runAt: the same for the same seed and track, whatever was asked before; another seed differs", function()
	local differs = false
	for t = TRACKS, 1, -1 do
		local a = DjRotation.runAt(t, SETS, SEED, KeyedRandom, RUN)
		local b = DjRotation.runAt(t, SETS, SEED, KeyedRandom, RUN)
		local c = DjRotation.runAt(t, SETS, "another venue", KeyedRandom, RUN)
		assert(a ~= nil and b ~= nil and c ~= nil, "runs")
		eq(a.set, b.set, "the replay's set")
		eq(a.start, b.start, "the replay's start")
		differs = differs or a.start ~= c.start
	end
	ok(differs, "another seed gives other runs")
end)

test("runAt: one track a run and one set never moves; a fixed run is that long", function()
	for t = 1, 12 do
		local one = assert(DjRotation.runAt(t, 1, SEED, KeyedRandom, RUN))
		eq(one.set, 1, "one set")
		local fixed = assert(DjRotation.runAt(t, SETS, SEED, KeyedRandom, { 3, 3 }))
		eq(fixed.start, 1 + math.floor((t - 1) / 3) * 3, "runs of three")
		eq(fixed.set, math.floor((t - 1) / 3) % SETS + 1, "sets in turn")
	end
end)

test("runAt: no set or a bad run gives nothing", function()
	local none, reason = DjRotation.runAt(3, 0, SEED, KeyedRandom, RUN)
	eq(none, nil, "no sets")
	eq(reason, DjRotation.REASON.NO_SETS, "no sets reason")
	for _, bad in { { 0, 4 }, { 3, 2 }, { 1.5, 4 }, { 1 } } do
		none, reason = DjRotation.runAt(3, SETS, SEED, KeyedRandom, bad)
		eq(none, nil, "a bad run")
		eq(reason, DjRotation.REASON.BAD_RUN, "bad run reason")
	end
end)

test("playing: the stand passes back to back, one a track, round the stands on stage", function()
	for t = 1, 12 do
		eq(DjRotation.playing(t, ON_STAGE), (t - 1) % ON_STAGE + 1, "track " .. t)
	end
	eq(DjRotation.playing(5, 1), 1, "one on stage plays every track")
end)

test("ringPath: from Stand to Stand along the lane, clear of the other stands, the shorter way", function()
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
			for _, s in stations do
				local h = stand(s)
				ok(math.sqrt((pt.x - h.x) ^ 2 + (pt.y - h.y) ^ 2) > CLEAR, "clear of the stand at " .. s)
			end
			if i > 2 then
				local prev = path[i - 1]
				local step = math.sqrt((pt.x - prev.x) ^ 2 + (pt.y - prev.y) ^ 2)
				ok(step <= CFG.Step + EPS, "steps no longer than the cfg's")
				swept += step / (RADIUS + CFG.Lane)
			end
		end
		local i0, i1 = table.find(stations, from), table.find(stations, to)
		assert(i0 ~= nil and i1 ~= nil, "indices")
		local d = math.abs(i0 - i1)
		local expected = math.min(d, N - d) * 2 * math.pi / N
		ok(math.abs(swept - expected) < 0.05, from .. " to " .. to .. " sweeps the shorter arc")
	end
end)

test("bandPath: between opposite stands, round the side via names, either way", function()
	local p, q = stand("C1"), stand("C6") -- bearings 0 and pi from the centre
	for _, via in { math.pi / 2, -math.pi / 2 } do
		local path = assert(DjRotation.bandPath(p, q, CENTRE, CFG, via))
		local side = math.sin(via)
		for i = 3, #path - 2 do
			ok(math.sin(bearing(path[i])) * side >= -EPS, "on the side via names")
		end
		local mid = path[math.floor(#path / 2) + 1]
		ok(math.abs(math.sin(bearing(mid)) - side) < 0.1, "through via at the middle")
	end
	local back = assert(DjRotation.bandPath(q, p, CENTRE, CFG, math.pi / 2))
	local mid = back[math.floor(#back / 2) + 1]
	ok(math.abs(math.sin(bearing(mid)) - 1) < 0.1, "back the same side")
end)

test("bandPath: via on the shorter arc keeps it; via off it takes the long way round", function()
	local p, q = stand("C2"), stand("C4") -- 36 and 108 degrees
	local short = assert(DjRotation.bandPath(p, q, CENTRE, CFG, math.rad(72)))
	local long = assert(DjRotation.bandPath(p, q, CENTRE, CFG, math.rad(-90)))
	ok(#long > #short * 3, "the long way has more steps")
	local passes = false
	for _, pt in long do
		passes = passes or math.abs(bearing(pt) + math.pi / 2) < 0.1
	end
	ok(passes, "the long way passes via")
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

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " DjRotation test(s) failed: " .. table.concat(failed, "; "))
end
