-- Offline tests for ECLIPSE's B2B schedule (the pure module studio/club/B2B.luau): the tempo from a cue map's drops,
-- the phrase grid, the handovers in a track and across track changes, and the rotation. Run from the repo root:
--     luau studio/club/tests/b2b.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The cfg is the tests'
-- own (Kit.ClubLife.B2B's shape, not its numbers), so the expectations don't move when Kit is tuned; the two maps are
-- copies of Kit.ClubLife.Cues' MusicEclipse and EclipseDarkTechno strings as measured, for real drop spacings.
local B2B = require("../B2B")
local ClubCues = require("../client/ClubCues")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local EPS = 1e-6 -- float tolerance for times built by repeated addition

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > EPS then
		error(string.format("%s: expected %.4f, got %.4f", what, b, a), 2)
	end
end

local function eq(a, b, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function list(actual: { number }, expected: { number }, what: string)
	eq(#actual, #expected, what .. " count")
	for i, v in expected do
		near(actual[i], v, what .. " [" .. i .. "]")
	end
end

local CFG = { PhraseBeats = 32, HandoverPhrases = 2, TempoRange = { 100, 200 }, NominalBpm = 120 }

local MUSIC_ECLIPSE = "11.65 break, 16.05 drop, 27.65 break, 32.05 drop, 60.00 break, 64.05 drop, 91.65 break, "
	.. "96.05 drop, 119.65 break, 160.05 drop, 187.65 break, 192.05 drop, 219.65 break, 224.05 break"
local DARK_TECHNO = "42.90 break, 47.25 drop, 74.35 break, 78.70 drop, 106.10 break, 110.20 drop, 133.35 break, "
	.. "141.65 drop, 164.85 break, 236.10 drop, 263.20 break, 267.55 drop, 290.75 break, 299.05 drop, 322.25 break, "
	.. "330.50 drop, 362.60 break"

local function cues(map)
	return (ClubCues.parse(map))
end

test("the tempo folds a map's median drop spacing into the range", function()
	-- MusicEclipse: drops 16 s apart mostly (32 and 64 too): 32 beats in 32 s is 60 BPM, doubled to 120
	near(B2B.tempo(cues(MUSIC_ECLIPSE), CFG) :: number, 120, "MusicEclipse")
	-- EclipseDarkTechno: median spacing 31.45 s: 61.05 BPM, doubled
	near(B2B.tempo(cues(DARK_TECHNO), CFG) :: number, 2 * 32 * 60 / 31.45, "EclipseDarkTechno")
	eq(B2B.tempo(cues("10 drop, 20 break"), CFG), nil, "one drop")
	eq(B2B.tempo(nil, CFG), nil, "no map")
	-- a spacing that reads too fast is halved
	near(B2B.tempo(cues("0 drop, 8 drop"), CFG) :: number, 120, "8 s spacing")
end)

test("a phrase is PhraseBeats beats", function()
	near(B2B.phrase(120, CFG), 16, "120 BPM")
	near(B2B.phrase(128, CFG), 15, "128 BPM")
end)

test("with no drops the grid runs from the start", function()
	list(B2B.boundaries(70, {}, 16), { 16, 32, 48, 64 }, "boundaries")
end)

test("drops anchor the grid: points run from each drop, giving way to the next", function()
	-- a drop off the grid (50) re-aligns it; the point at 46 (under half a phrase before 50) gives way, and the one at
	-- 4 (under half a phrase from the start) is left out
	list(B2B.boundaries(100, { 20, 50 }, 16), { 20, 36, 50, 66, 82, 98 }, "boundaries")
	list(B2B.boundaries(100, { 30 }, 16), { 14, 30, 46, 62, 78, 94 }, "back from the first drop")
	-- back from the first drop stops half a phrase from the start; a drop under half a phrase after another merges
	list(B2B.boundaries(60, { 10, 14, 26 }, 16), { 10, 26, 42, 58 }, "merged")
	-- a drop past the end is ignored
	list(B2B.boundaries(30, { 40 }, 16), { 16 }, "drop past the end")
end)

test("handovers fall on every second boundary, none with under a phrase left", function()
	local h, phrase = B2B.handovers(70, nil, nil, CFG)
	near(phrase, 16, "nominal phrase")
	-- boundaries 16, 32, 48, 64: 32 and 64, but 64 has 6 s left, so only 32
	list(h, { 32 }, "nominal")
	h = B2B.handovers(100, nil, nil, CFG)
	list(h, { 32, 64 }, "100 s")
end)

test("handovers on MusicEclipse land on its drops", function()
	local h = B2B.handovers(250, cues(MUSIC_ECLIPSE), nil, CFG)
	list(h, { 32.05, 64.05, 96.05, 128.05, 160.05, 192.05, 224.05 }, "handovers")
end)

test("a beat period, when known, sets the phrase", function()
	local h, phrase = B2B.handovers(100, cues(MUSIC_ECLIPSE), 0.5, CFG)
	near(phrase, 16, "phrase at 0.5 s a beat")
	eq(#h > 0, true, "some handovers")
	local _, fast = B2B.handovers(100, nil, 60 / 150, CFG)
	near(fast, 32 * 60 / 150, "150 BPM phrase")
end)

test("the schedule hands over at each track change, the count starting again", function()
	local times = B2B.schedule({
		{ start = 1000, length = 70 },
		{ start = 1070, length = 100 },
		{ start = 1170, length = 20 },
	}, CFG)
	list(times, { 1032, 1070, 1102, 1134, 1170 }, "times")
end)

test("the rotation is round-robin: nobody primary twice running", function()
	eq(B2B.nextPrimary(1, 3), 2, "1 of 3")
	eq(B2B.nextPrimary(3, 3), 1, "3 of 3")
	eq(B2B.nextPrimary(1, 1), 1, "alone")
	eq(B2B.nextPrimary(2, 2), 1, "2 of 2")
	local times = { 10, 20, 30, 40 }
	local seen = {}
	local last = nil
	for t = 0, 45, 5 do
		local p = B2B.primaryAt(times, t, 1, 3)
		if t == 0 then
			eq(p, 1, "before the first")
		end
		if last and p ~= last then
			eq(p, B2B.nextPrimary(last, 3), "at " .. t)
		end
		seen[p] = true
		last = p
	end
	eq(B2B.primaryAt(times, 10, 1, 3), 2, "at the first handover")
	eq(B2B.primaryAt(times, 40, 1, 3), 2, "after four")
	eq(B2B.primaryAt(times, 25, 3, 3), 2, "from 3")
	eq(seen[1] and seen[2] and seen[3], true, "each takes a turn")
end)

-- a plan with the fields B2B.route reads (the tests' own numbers)
local PLAN = {
	DJ_CLUB = { 223, 158, 227, 182 },
	DJ_CLUB_SPEAKERS = { { 223, 150, 237, 156 }, { 223, 184, 237, 190 } },
	TARGETS = {
		{ name = "club flush door (outside)", points = { { 138, 170 } } },
		{ name = "club vestibule", points = { { 155, 170 } } },
		{ name = "club DJ (front)", points = { { 218.5, 170 } } },
	},
}
local BOOTH = { Hype = { { 232, 160.4 }, { 232, 179.6 } } }

test("the route: the service lift, the club's door, the vestibule, the DJ's front, the booth's end, the hype spot", function()
	local r = B2B.route({ 52, 167 }, 1, PLAN, BOOTH)
	eq(#r, 7, "points")
	near(r[1].x, 52, "start x")
	near(r[2].x, 138, "door x")
	near(r[5].y, 157, "the south end, between the speaker and the console")
	near(r[7].y, 160.4, "the hype spot")
	for i = 1, 5 do
		eq(r[i].walk, true, "leg to " .. i)
	end
	eq(r[6].walk, false, "onto the plinth, scripted")
	eq(r[7].walk, false, "to the hype spot, scripted")
	near(B2B.route({ 52, 167 }, 2, PLAN, BOOTH)[5].y, 183, "the north end")
end)

test("legs in and out; turning round walks the same legs back", function()
	local r = B2B.route({ 52, 167 }, 1, PLAN, BOOTH)
	local to, walk = B2B.leg(r, 1, true)
	eq(to, 2, "in from the lift")
	eq(walk, true, "walked")
	to, walk = B2B.leg(r, 5, true)
	eq(to, 6, "onto the plinth")
	eq(walk, false, "scripted")
	eq(B2B.leg(r, 7, true), nil, "at the hype spot")
	-- out: the leg 7 -> 6 is the one walked 6 -> 7, scripted; 5 -> 4 walked
	to, walk = B2B.leg(r, 7, false)
	eq(to, 6, "out from the hype spot")
	eq(walk, false, "scripted")
	to, walk = B2B.leg(r, 6, false)
	eq(to, 5, "off the plinth")
	eq(walk, false, "scripted")
	to, walk = B2B.leg(r, 5, false)
	eq(walk, true, "walked")
	eq(B2B.leg(r, 1, false), nil, "at the lift")
	-- an event that ends on the way in (at 3): the way back is 2 then 1
	local pos, seen = 3, {}
	while true do
		local nxt = B2B.leg(r, pos, false)
		if not nxt then
			break
		end
		table.insert(seen, nxt)
		pos = nxt
	end
	eq(table.concat(seen, ","), "2,1", "turned round")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " B2B test(s) failed: " .. table.concat(failed, "; "))
end
