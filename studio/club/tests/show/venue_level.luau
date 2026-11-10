--!strict
-- Offline test of a venue rig's level (studio/club/client/VenueLevel.luau): energy over its running peak for the track,
-- eased; a new track starting over; a par's breath; a haze cabinet's rate; the strips' hit: an accepted strobe on a row,
-- a grid beat with no row, none with no source, each strip held to its own gap by its own limiter (a held wall not
-- asked, a cue's on-edge on every strip), and the lifted level by LED_PEAK's knee. The values are
-- the test's own. Run from the
-- repo root:
--     luau studio/club/tests/show/venue_level.luau
-- It prints one line per test and errors on a failure. The level on a real stadium track is seoul_room.luau's.
local FlashGuard = require("../../client/Show/FlashGuard")
local RoomNames = require("../../client/Show/RoomNames")
local VenueLevel = require("../../client/VenueLevel")

local FAMILY: RoomNames.RoomFamily = RoomNames.RoomFamily.Architecture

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

-- the strips' hit: one source, each strip through its own limiter (FlashGuard.emitter, brief 55 items 6, 7 and 23)
local GAP, FRAME = 1 / 3, 1 / 60
local RATE = 1 / GAP
local KNEE = 0.6
local A, B = "wallA", "wallB"
local state = FlashGuard.emitters()
local function limiter(key: string, t: number): boolean
	return FlashGuard.emitter(state, key, t, RATE)
end
local KEYS = { [A] = FlashGuard.emitterKey(FAMILY, A), [B] = FlashGuard.emitterKey(FAMILY, B) }
local h = VenueLevel.newHit(KEYS, limiter)
local clock = 0
-- one frame of dt seconds: the source, then each strip's hits (held: walls left to another writer; shown false: a cue's)
local function frame(
	row: boolean,
	strobing: boolean,
	beat: number?,
	dt: number,
	held: any?,
	shown: boolean?
): (number?, any)
	clock += dt
	local source = VenueLevel.hit(h, row, strobing, beat, dt, SMOOTH)
	return source, VenueLevel.strips(h, clock, held, shown ~= false)
end
local function both(hits: any, holds: (number) -> boolean): boolean
	return hits ~= nil and holds(hits[A]) and holds(hits[B])
end
do
	local source, hits = frame(false, false, nil, FRAME)
	test("no row and no grid: no hit source", source == nil and hits == nil)
	source, hits = frame(false, false, 4, FRAME)
	test("a new beat with no row hits every strip", source == 1 and both(hits, function(v)
		return v == 1
	end))
	source, hits = frame(false, false, 4, SMOOTH)
	test(
		"the same beat eases, the source and each strip",
		near(assert(source, "a source"), math.exp(-1)) and both(hits, function(v)
			return near(v, math.exp(-1))
		end)
	)
	source = frame(true, false, 5, LONG)
	test("a row ignores the beat", assert(source, "a source") < TOL)
	source, hits = frame(true, true, 6, FRAME)
	test("a row's accepted strobe hits on its rise", source == 1 and both(hits, function(v)
		return v == 1
	end))
	source = frame(true, true, 7, FRAME)
	test("a strobe held isn't a new hit", assert(source, "a source") < 1)
	frame(true, false, 8, LONG)
	frame(false, false, 9, FRAME)
	source, hits = frame(false, false, 10, FRAME)
	test(
		"a beat within a strip's gap: the source takes it, every strip leaves it out",
		source == 1 and both(hits, function(v)
			return v < 1
		end)
	)
	-- each strip its own: a wall another writer holds isn't asked, so it takes the next onset the other refuses
	frame(false, false, 11, LONG, nil, false)
	source, hits = frame(false, false, 12, FRAME, { [A] = true })
	test("a held wall isn't asked: it eases, the other hits", hits[A] < 1 and hits[B] == 1)
	source, hits = frame(false, false, 13, FRAME)
	test(
		"then each strip by its own limiter: the unasked one hits, the other's gap holds",
		hits[A] == 1 and hits[B] < 1
	)
	frame(false, false, 13, LONG)
	source, hits = frame(false, false, 14, FRAME, nil, false)
	test(
		"a cue's lit in place of the levels asks none",
		both(hits, function(v)
			return v < 1
		end)
	)
	test("a cue's on-edge asks every strip: accepted", VenueLevel.flash(h, clock))
	clock += FRAME
	test("a cue's next on-edge within the gap: refused on every strip", not VenueLevel.flash(h, clock))
	test("most: the largest strip hit", VenueLevel.most({ [A] = 0.25, [B] = 0.5 }) == 0.5)
	test("most: 0 with none", VenueLevel.most({}) == 0)
	VenueLevel.clearHit(h)
	source, hits = frame(true, false, nil, FRAME)
	test("clear forgets the hit", source == 0 and both(hits, function(v)
		return v == 0
	end))
end
-- onsets on every other frame, rows and beats mixed: each strip's limiter holds it to the rate on its own
do
	local countedState = FlashGuard.emitters()
	local counted = VenueLevel.newHit(KEYS, function(key: string, t: number): boolean
		return FlashGuard.emitter(countedState, key, t, RATE)
	end)
	local hits, last = { [A] = 0, [B] = 0 }, { [A] = 0, [B] = 0 }
	local t = clock + LONG
	for i = 1, 600 do
		t += FRAME
		VenueLevel.hit(counted, i % 4 < 2, i % 4 == 1, i, FRAME, SMOOTH)
		local at = assert(VenueLevel.strips(counted, t, nil, true), "the strips' hits")
		for _, wall in { A, B } do
			if at[wall] == 1 then
				hits[wall] += 1
				test("each strip's hits keep its gap", last[wall] == 0 or (i - last[wall]) * FRAME >= GAP - TOL)
				last[wall] = i
			end
		end
	end
	for _, wall in { A, B } do
		test("a mix of onsets stays at each strip's rate", hits[wall] > 0 and hits[wall] <= 600 * FRAME / GAP + 1)
	end
end
test("between hits a loud level holds at the knee", VenueLevel.lifted(1, 0, KNEE) == KNEE)
test("on a hit a loud level reaches full", near(VenueLevel.lifted(1, 1, KNEE), 1))
test("a quiet level stays quiet between hits", VenueLevel.lifted(0.3, 0, KNEE) == 0.3)
test("a quiet level's hit stays under the knee", VenueLevel.lifted(0.3, 1, KNEE) < KNEE)

if failed > 0 then
	error("venue_level: " .. failed .. " failed")
end
print("DONE ALL PASS")
