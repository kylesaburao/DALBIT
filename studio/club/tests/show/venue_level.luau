--!strict
-- Offline test of a venue rig's level (studio/club/client/VenueLevel.luau): energy over its running peak for the track,
-- eased; a new track starting over; a par's breath; a haze cabinet's rate; the strips' hit: an accepted strobe on a row,
-- a grid beat with no row, none with no source, held to the gap, and the lifted level by LED_PEAK's knee. The values are
-- the test's own. Run from the
-- repo root:
--     luau studio/club/tests/show/venue_level.luau
-- It prints one line per test and errors on a failure. The level on a real stadium track is seoul_room.luau's.
local VenueLevel = require("../../client/VenueLevel")

local TOL = 1e-9
local SMOOTH = 0.4
local LONG = 100 -- seconds: long enough to ease all the way
local failed = 0

local function test(name: string, ok: boolean)
	print((if ok then "PASS " else "FAIL ") .. name)
	if not ok then
		failed += 1
	end
end
local function near(a: number, b: number): boolean
	return math.abs(a - b) < TOL
end

local l = VenueLevel.new()
test("no energy heard gives 0", VenueLevel.step(l, "a", 0, LONG, SMOOTH) == 0)
test("the first energy is its own peak, eased to full", near(VenueLevel.step(l, "a", 0.3, LONG, SMOOTH), 1))
test("a bigger energy takes the peak", near(VenueLevel.step(l, "a", 0.6, LONG, SMOOTH), 1))
test("an energy under the peak is its share", near(VenueLevel.step(l, "a", 0.3, LONG, SMOOTH), 0.5))
local eased = VenueLevel.step(l, "a", 0.6, SMOOTH, SMOOTH)
test("a step eases by one time constant", near(eased, 0.5 + 0.5 * (1 - math.exp(-1))))
test("the peak holds through the track", l.peak == 0.6)
VenueLevel.step(l, "b", 0, SMOOTH, SMOOTH)
test("a new track starts the peak and the level over", l.peak == 0 and l.level == 0 and l.track == "b")
VenueLevel.step(l, "b", 0.2, LONG, SMOOTH)
VenueLevel.clear(l)
test("clear forgets the track, the peak and the level", l.track == nil and l.peak == 0 and l.level == 0)

test("breath low is the floor, whatever the level", VenueLevel.breath(1, 0.4, true) == 0.4)
test("breath runs from the floor", VenueLevel.breath(0, 0.4, false) == 0.4)
test("breath runs to full", near(VenueLevel.breath(1, 0.4, false), 1))
test("breath halfway", near(VenueLevel.breath(0.5, 0.4, false), 0.7))

test("a cabinet's rate at full energy is a burst over a life", near(VenueLevel.hazeRate(24, 0.5, 12, 1, false), 2))
test("a cabinet's rate follows the energy", near(VenueLevel.hazeRate(24, 0.5, 12, 0.25, false), 0.5))
test("a cabinet's rate stops with no energy", VenueLevel.hazeRate(24, 0.5, 12, 0, false) == 0)
test("calm holds the rate at base", near(VenueLevel.hazeRate(24, 0.5, 12, 0, true), 1))

-- the strips' hit
local GAP, FRAME = 1 / 3, 1 / 60
local KNEE = 0.6
local h = VenueLevel.newHit()
test("no row and no grid: no hit source", VenueLevel.hit(h, false, false, nil, FRAME, SMOOTH, GAP) == nil)
test("a new beat with no row hits", VenueLevel.hit(h, false, false, 4, FRAME, SMOOTH, GAP) == 1)
test("the same beat eases", near(assert(VenueLevel.hit(h, false, false, 4, SMOOTH, SMOOTH, GAP)), math.exp(-1)))
test("a row ignores the beat", assert(VenueLevel.hit(h, true, false, 5, LONG, SMOOTH, GAP)) < TOL)
test("a row's accepted strobe hits on its rise", VenueLevel.hit(h, true, true, 6, FRAME, SMOOTH, GAP) == 1)
test("a strobe held isn't a new hit", assert(VenueLevel.hit(h, true, true, 7, FRAME, SMOOTH, GAP)) < 1)
VenueLevel.hit(h, true, false, 8, LONG, SMOOTH, GAP)
VenueLevel.hit(h, false, false, 9, FRAME, SMOOTH, GAP)
test("a beat within the gap is left out", assert(VenueLevel.hit(h, false, false, 10, FRAME, SMOOTH, GAP)) < 1)
VenueLevel.clearHit(h)
test("clear forgets the hit", VenueLevel.hit(h, true, false, nil, FRAME, SMOOTH, GAP) == 0)
-- onsets on every other frame, rows and beats mixed: the gap holds them to its rate
local counted = VenueLevel.newHit()
local hits, last = 0, 0
for i = 1, 600 do
	local at = assert(VenueLevel.hit(counted, i % 4 < 2, i % 4 == 1, i, FRAME, SMOOTH, GAP))
	if at == 1 then
		hits += 1
		test("hits keep the gap", last == 0 or (i - last) * FRAME >= GAP - TOL)
		last = i
	end
end
test("a mix of onsets stays at the gap's rate", hits > 0 and hits <= 600 * FRAME / GAP + 1)
test("between hits a loud level holds at the knee", VenueLevel.lifted(1, 0, KNEE) == KNEE)
test("on a hit a loud level reaches full", near(VenueLevel.lifted(1, 1, KNEE), 1))
test("a quiet level stays quiet between hits", VenueLevel.lifted(0.3, 0, KNEE) == 0.3)
test("a quiet level's hit stays under the knee", VenueLevel.lifted(0.3, 1, KNEE) < KNEE)

if failed > 0 then
	error("venue_level: " .. failed .. " failed")
end
print("DONE ALL PASS")
