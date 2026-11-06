--!strict
-- Offline test of a venue rig's level (studio/club/client/VenueLevel.luau): energy over its running peak for the track,
-- eased; a new track starting over; a par's breath; a haze cabinet's rate. The values are the test's own. Run from the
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

if failed > 0 then
	error("venue_level: " .. failed .. " failed")
end
print("DONE ALL PASS")
