--!strict
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/stadium_head_cap.luau kit studio/npc/tests/kit.luau
-- The cap on the stadium's overhead ring heads (StadiumHeadCap, brief 46 item 63), on the real manifest and Kit's values with
-- intents the test writes: the ring heads' columns and rings; never more than the share lit, however the show's levels move;
-- with the show under it nothing dims; every head gets lit over a song; the selection rotates, one group of columns a step,
-- with every column holding one head standing down and no patch; a head at a hit keeps its light through a selection step;
-- a fade moves in the level's steps with no onset the show didn't have; a step never comes near the flash cap; reduce motion
-- (no beat) holds the selection; a reset takes places at once; ECLIPSE's manifest has no cap.
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsSrc = ...
local EclipseManifest = require("../../client/EclipseManifest")
local FixturePose = require("../../client/FixturePose")
local SeoulManifest = require("../../client/SeoulManifest")
local ShowTypes = require("../../client/Show/ShowTypes")
local StadiumHeadCap = require("../../client/StadiumHeadCap")
local VenueBeams = require("../../client/VenueBeams")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local Kit, Plan = require("../KitShim")(kitSrc, stubsSrc)

type FixtureIntent = ShowTypes.FixtureIntent
type Cap = StadiumHeadCap.Cap

local FRAME = 1 / 30 -- seconds a test frame lasts
local SONG_BEATS = 960 -- a long song's beats
local FULL = 1
local passed, failed = 0, 0

local function test(name: string, f: () -> ())
	local ok, err = pcall(function(): unknown
		f()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		failed += 1
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

local function warnLine(message: string)
	error("unexpected warning: " .. message)
end

local venue = Kit.ShowVenues.hanmadang
local fixtures = SeoulManifest.build(SeoulPlan, Kit).fixtures
local beams = VenueBeams.of(venue, warnLine)
local values = assert(VenueBeams.headCap(beams), "the stadium has no cap")
local steps = Kit.Detail.BEAM_FADE_STEPS
local fade = values.fade
local beatsPerFrame = 2 * FRAME -- a test song's beats a frame

local function newCap(): Cap
	return assert(StadiumHeadCap.new(fixtures, values, steps), "no cap")
end

-- every fixture's intent at level (a function of its fixture's index)
local function intents(level: (index: number) -> number): { FixtureIntent }
	local out: { FixtureIntent } = {}
	for i, f in fixtures do
		out[i] = { fixtureId = f.id, intensity = level(i), valid = true }
	end
	return out
end

local function setLevels(list: { FixtureIntent }, level: (index: number) -> number)
	for i, intent in list do
		intent.intensity = level(i)
	end
end

-- a frame's light as FixturePose.light gets it, for a ring head
local function levelOf(cap: Cap, slot: StadiumHeadCap.Slot, list: { FixtureIntent }, boost: number?): number
	return FixturePose.level(list[slot.index].intensity, steps, StadiumHeadCap.boost(cap, slot.index, boost))
end

local function litCount(cap: Cap, list: { FixtureIntent }, boost: number?): number
	local n = 0
	for _, slot in cap.slots do
		if levelOf(cap, slot, list, boost) > 0 then
			n += 1
		end
	end
	return n
end

local function all(_index: number): number
	return FULL
end

-- runs beats of the song on the level, calling each after every frame with the song's beat
local function play(cap: Cap, list: { FixtureIntent }, from: number, beats: number, each: (beat: number) -> ())
	local beat = from
	while beat < from + beats do
		StadiumHeadCap.step(cap, list, #list, math.floor(beat), FRAME, nil)
		each(beat)
		beat += beatsPerFrame
	end
end

test("the ring heads stand in 16 columns of 3, the pylons uncounted, and the share is 32", function()
	local cap = newCap()
	assert(#cap.slots == 48, "ring heads " .. #cap.slots)
	assert(cap.rings == 3, "rings " .. cap.rings)
	assert(cap.count == math.floor(#cap.slots * venue.Beams.HeadLitShare + 0.5), "count " .. cap.count)
	assert(cap.count == 32, "count " .. cap.count)
	local perColumn: { [number]: number } = {}
	for _, slot in cap.slots do
		perColumn[slot.column] = (perColumn[slot.column] or 0) + 1
		assert(fixtures[slot.index].coordinate.ringPhase ~= nil, "a pylon head counted")
	end
	for column = 1, 16 do
		assert(perColumn[column] == 3, "column " .. column)
	end
	for i, f in fixtures do
		if f.coordinate.ringPhase == nil then
			assert(StadiumHeadCap.boost(cap, i, 1.25) == 1.25, "a pylon's boost moved")
			assert(StadiumHeadCap.boost(cap, i, nil) == nil, "a pylon has a gain")
		end
	end
end)

test("never over the cap at any frame: all lit, chases, drops and flashes", function()
	local cap = newCap()
	local list = intents(all)
	local seed = 1
	local function pattern(beat: number): (index: number) -> number
		return function(i: number): number
			local section = math.floor(beat / 32) % 4
			if section == 0 then
				return FULL
			elseif section == 1 then
				return if (i + math.floor(beat)) % 2 == 0 then FULL else 0.02
			elseif section == 2 then
				seed = (seed * 16807) % 2147483647
				return if seed % 4 ~= 0 then seed % 50 / 50 else 0
			end
			return if math.floor(beat) % 8 == 0 then 0 else FULL
		end
	end
	local beat = 0
	while beat < SONG_BEATS do
		setLevels(list, pattern(beat))
		local boost = if math.floor(beat) % 4 == 0 and beat % 1 < 0.1 then 1.3 else nil
		StadiumHeadCap.step(cap, list, #list, math.floor(beat), FRAME, boost)
		local n = litCount(cap, list, boost)
		assert(n <= cap.count, "lit " .. n .. " at beat " .. beat)
		beat += beatsPerFrame
	end
end)

test("under the cap nothing dims; at it only the excess does", function()
	local cap = newCap()
	local under = 0
	local list = intents(function(i: number): number
		local on = under < cap.count and fixtures[i].coordinate.ringPhase ~= nil
		under += if on then 1 else 0
		return if on then FULL else 0
	end)
	assert(under == cap.count, "the test's lit heads " .. under)
	play(cap, list, 0, 64, function(_beat: number)
		assert(litCount(cap, list, nil) == cap.count, "a head dimmed under the cap")
	end)
	for _, slot in cap.slots do
		assert(slot.level == 0 or StadiumHeadCap.boost(cap, slot.index, nil) == nil, "a dimmed head under the cap")
	end
	local more = newCap()
	local all48 = intents(all)
	StadiumHeadCap.step(more, all48, #all48, 0, FRAME, nil)
	assert(litCount(more, all48, nil) == more.count, "all lit shows " .. litCount(more, all48, nil))
end)

test("every head is lit over a song, and each column holds one head standing down", function()
	local cap = newCap()
	local list = intents(all)
	local lit: { [number]: number } = {}
	play(cap, list, 0, SONG_BEATS, function(beat: number)
		local down: { [number]: number } = {}
		for _, slot in cap.slots do
			if slot.gain == 0 then
				down[slot.column] = (down[slot.column] or 0) + 1
			else
				lit[slot.index] = (lit[slot.index] or 0) + 1
			end
		end
		for column, n in down do
			assert(n == 1, "column " .. column .. " has " .. n .. " down at beat " .. beat)
		end
	end)
	local frames = SONG_BEATS / beatsPerFrame
	for _, slot in cap.slots do
		local share = (lit[slot.index] or 0) / frames
		assert(math.abs(share - venue.Beams.HeadLitShare) < 0.03, "head " .. slot.index .. " lit " .. share)
	end
end)

test("the selection rotates: a few columns a step, a spiral, no patch", function()
	local rings, groups = 3, values.groups
	local function restOf(column: number, step: number): number
		for ring = 1, rings do
			if StadiumHeadCap.phase(column, ring, step, rings, groups) == 0 then
				return ring
			end
		end
		error("no ring down")
	end
	for step = 0, 200 do
		local moved, run, longest = 0, 1, 1
		local perRing = { 0, 0, 0 }
		for column = 1, 16 do
			local ring = restOf(column, step)
			perRing[ring] += 1
			moved += if ring ~= restOf(column, step + 1) then 1 else 0
			if column > 1 and ring == restOf(column - 1, step) then
				run += 1
				longest = math.max(longest, run)
			else
				run = 1
			end
		end
		assert(moved == 16 / groups, "columns moved at step " .. step .. ": " .. moved)
		assert(longest <= 2, "a patch on one ring at step " .. step .. ": " .. longest)
		for ring, n in perRing do
			assert(n >= 3 and n <= 7, "ring " .. ring .. " holds " .. n .. " down at step " .. step)
		end
	end
	assert(restOf(1, 0) ~= restOf(1, groups), "a column's head doesn't move in its groups' turn")
	-- before the grid's anchor the beat is negative: the same rule
	assert(StadiumHeadCap.stepOf(-1, values.stepBeats) == -1, "a step before the anchor")
	assert(StadiumHeadCap.phase(1, 1, -1, rings, groups) >= 0, "a phase under 0")
end)

test("the selection is a function of the beat and place alone", function()
	local a, b = newCap(), newCap()
	local list = intents(all)
	StadiumHeadCap.step(a, list, #list, 0, FRAME, nil)
	StadiumHeadCap.step(a, list, #list, 16, FRAME, nil)
	StadiumHeadCap.step(b, list, #list, 16, FRAME, nil)
	for k, slot in a.order do
		assert(slot.index == b.order[k].index, "two clients' orders differ at " .. k)
	end
end)

test("a head at a hit keeps its light through a selection step; a flash holds the step", function()
	local cap = newCap()
	local list = intents(all)
	StadiumHeadCap.step(cap, list, #list, 0, FRAME, nil)
	-- during a flash the selection stays and no gain falls
	local before = cap.step
	local shownBefore: { [number]: number } = {}
	for _, slot in cap.slots do
		shownBefore[slot.index] = slot.gain
	end
	StadiumHeadCap.step(cap, list, #list, 4 * values.stepBeats, FRAME, 1.3)
	assert(cap.step == before, "a selection step landed in a flash")
	for _, slot in cap.slots do
		assert(slot.gain == shownBefore[slot.index], "a gain moved in a flash")
	end
	-- a step: the heads now to stand down fade while steady, but hold while their level rises
	StadiumHeadCap.step(cap, list, #list, 4 * values.stepBeats, FRAME, nil)
	local leaving: StadiumHeadCap.Slot? = nil
	for k = cap.count + 1, #cap.order do
		local slot = cap.order[k]
		if slot.gain > 0 then
			leaving = slot
		end
	end
	local out = assert(leaving, "no head fades at a step")
	assert(out.gain < FULL, "a head to stand down didn't start its fade")
	local rising = 0.5
	list[out.index].intensity = rising
	StadiumHeadCap.step(cap, list, #list, 4 * values.stepBeats, FRAME, nil)
	local gain = out.gain
	for _ = 1, 8 do
		rising += 0.05
		list[out.index].intensity = rising
		StadiumHeadCap.step(cap, list, #list, 4 * values.stepBeats, FRAME, nil)
		assert(out.gain == gain, "a head at a rising level faded")
	end
end)

test("a fade moves in the level's steps over its length, with no jump or onset the show lacks", function()
	local cap = newCap()
	local list = intents(all)
	StadiumHeadCap.step(cap, list, #list, 0, FRAME, nil)
	local last: { [number]: number } = {}
	for _, slot in cap.slots do
		last[slot.index] = levelOf(cap, slot, list, nil)
	end
	local biggest = 0
	play(cap, list, 1, 8 * values.stepBeats, function(_beat: number)
		for _, slot in cap.slots do
			local level = levelOf(cap, slot, list, nil)
			biggest = math.max(biggest, math.abs(level - last[slot.index]))
			assert(math.abs(level * steps - math.round(level * steps)) < 1e-6, "a level off the steps")
			last[slot.index] = level
		end
	end)
	assert(biggest > 0, "nothing faded")
	assert(biggest <= FRAME / fade + 1 / steps, "a head jumped " .. biggest)
	-- a whole fade takes at least the flash cap's shortest cycle, so a fade can't read as a flash
	assert(fade >= 1 / venue.Show.Flash.MaxRate, "a fade faster than the flash cap's gap")
end)

test("selection changes and head changes a second stay well under the flash cap", function()
	local cap = newCap()
	local list = intents(all)
	local changes, moves = 0, 0
	local step = cap.step
	local on: { [number]: boolean } = {}
	-- the grid's beat at its fastest: it never comes faster than the cap
	local maxRate = venue.Show.Flash.MaxRate
	local fastestBeats = 2 * maxRate * FRAME
	local beat = 0
	local frames = 0
	while beat < SONG_BEATS do
		StadiumHeadCap.step(cap, list, #list, math.floor(beat), FRAME, nil)
		if cap.step ~= step then
			step = cap.step
			changes += 1
		end
		for _, slot in cap.slots do
			local isOn = slot.gain > 0
			if on[slot.index] ~= nil and on[slot.index] ~= isOn then
				moves += 1
			end
			on[slot.index] = isOn
		end
		beat += fastestBeats / 2
		frames += 1
	end
	local seconds = frames * FRAME
	assert(changes / seconds <= maxRate / values.stepBeats + 0.01, "selection changes a second " .. changes / seconds)
	assert(changes / seconds < maxRate / 2, "a selection change near the cap: " .. changes / seconds)
	-- per head: one down and one up each whole lap of its column, far under the cap
	assert(moves / seconds / #cap.slots < maxRate / 10, "a head's changes a second " .. moves / seconds / #cap.slots)
end)

test("reduce motion: no beat holds the selection; a dark or absent intent frees its place", function()
	local cap = newCap()
	local list = intents(all)
	StadiumHeadCap.step(cap, list, #list, 32, FRAME, nil)
	local step = cap.step
	for _ = 1, 600 do
		StadiumHeadCap.step(cap, list, #list, nil, FRAME, nil)
		assert(cap.step == step, "the selection moved with no beat")
		assert(litCount(cap, list, nil) <= cap.count, "over the cap under reduce motion")
	end
	-- the show's own dark frees every place, and the next lit frame's heads take them at once at full
	setLevels(list, function(_i: number): number
		return 0
	end)
	StadiumHeadCap.step(cap, list, #list, nil, FRAME, nil)
	assert(litCount(cap, list, nil) == 0, "a dark frame shows light")
	setLevels(list, all)
	StadiumHeadCap.step(cap, list, #list, nil, FRAME, nil)
	assert(litCount(cap, list, nil) == cap.count, "a drop's hit shows " .. litCount(cap, list, nil))
	for k = 1, cap.count do
		assert(StadiumHeadCap.boost(cap, cap.order[k].index, nil) == nil, "a wanted head faded in on a hit")
	end
	-- an intent that isn't valid is dark
	local invalid = list[cap.order[1].index]
	invalid.valid = false
	StadiumHeadCap.step(cap, list, #list, nil, FRAME, nil)
	assert(cap.order[1].gain == 0, "an invalid head holds a place")
	invalid.valid = true
end)

test("reset: places taken at once on the next lit frame, at the song's own selection", function()
	local cap = newCap()
	local list = intents(all)
	play(cap, list, 0, 8, function(_beat: number) end)
	StadiumHeadCap.reset(cap)
	for _, slot in cap.slots do
		assert(slot.gain == 0 and slot.last == 0, "a reset left a gain")
	end
	StadiumHeadCap.step(cap, list, #list, 64, FRAME, nil)
	assert(litCount(cap, list, nil) == cap.count, "after a reset")
	assert(cap.step == StadiumHeadCap.stepOf(64, values.stepBeats), "the step after a reset")
end)

test("no ring heads, no cap: ECLIPSE's manifest and a list of pylons", function()
	local pylons = {}
	for _, f in fixtures do
		if f.coordinate.ringPhase == nil then
			table.insert(pylons, f)
		end
	end
	assert(#pylons > 0, "the stadium has no pylon heads")
	assert(StadiumHeadCap.new(pylons, values, steps) == nil, "pylons alone have a cap")
	assert(VenueBeams.headCap(VenueBeams.of(Kit.ShowVenues.eclipse, warnLine)) == nil, "ECLIPSE has a cap")
	assert(#EclipseManifest.build(Plan, Kit).fixtures > 0, "ECLIPSE's manifest is empty")
end)

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("stadium_head_cap: " .. failed .. " failed")
end
print("DONE")
