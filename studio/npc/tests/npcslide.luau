-- Offline tests for NpcSlide's pure parts (brief 66 answer 25): a bench slide takes SlideTime per seat it passes, and a
-- sitter waits for its bench's way for RegroupWait plus every partymate slide queued ahead of it, in and out. Run from the repo
-- root:
--     luau studio/npc/tests/npcslide.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The times are the
-- tests' own numbers, written out by hand.
local NpcSlide = require("../NpcSlide")

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

-- ---------------------------------------------------------------- duration
-- fails when a slide's time stays one SlideTime however far it goes (a U booth's slide past five seats in a second)
test("duration: one SlideTime per seat passed", function()
	eq(NpcSlide.duration(1, 1.5), 1.5, "to the next seat")
	eq(NpcSlide.duration(5, 1.5), 7.5, "from a U's end to the far end of its back")
	eq(NpcSlide.duration(0, 1.5), 0, "no seat passed")
end)

-- ---------------------------------------------------------------- the queue (a U booth's group of six)
-- Booth_168's group of six along its joined bench from its open end (the arm's end seat, A3): the arm's A2 and A1,
-- then the back's B1, B2 and B3. Each sitter's slide is its bench path from A3 to its seat; A3's own sitter sits from
-- the floor and slides nowhere. The test's own times: RegroupWait 4, SlideTime 1.
local REGROUP, SLIDE = 4, 1
local ORDER = { "A3", "A2", "A1", "B1", "B2", "B3" }
local function slidesOf(group)
	local out = {}
	for depth = 2, #group do
		table.insert(out, table.move(group, 1, depth, 1, {}))
	end
	return out
end
local function sum(list)
	local n = 0
	for _, x in list do
		n += x
	end
	return n
end
-- the slides one at a time, as LifeWalk's sitters take them: in, the deepest first (a seat waits for every partymate
-- still to slide past it, and a slide for its way to be empty), so each starts when all deeper ones are done; out, the
-- nearest the open end first (its way must be empty). Each sitter's wait: the slides done before its own begins
local function waits(leaving)
	local slides = slidesOf(ORDER)
	local passes = { [ORDER[1]] = 0 }
	for _, path in slides do
		passes[path[#path]] = #path - 1
	end
	local out, t = {}, 0
	for i = 1, #ORDER do
		local seat = ORDER[if leaving then i else #ORDER + 1 - i]
		out[seat] = t
		t += SLIDE * passes[seat]
	end
	return out, slides
end

-- fails when a sitter's bound is one slide (RegroupWait plus the bench's longest slide): the open end's own sitter
-- waits 15 s and the arm's middle 14 s for the deeper partymates' slides in, and gives up into the booth
test("queueWait and through: no sitter of a booth's six times out while its partymates slide in", function()
	local wait, slides = waits(false)
	for _, seat in ORDER do
		local bound = NpcSlide.queueWait(REGROUP, SLIDE, NpcSlide.through(seat, slides))
		assert(wait[seat] <= bound, string.format("%s waits %.1f s past its bound %.1f s", seat, wait[seat], bound))
	end
	eq(wait.A3, 15, "the open end's sitter waits for all five slides in (5 + 4 + 3 + 2 + 1)")
	eq(NpcSlide.queueWait(REGROUP, SLIDE, NpcSlide.through("A3", slides)), REGROUP + 15, "its bound")
	eq(NpcSlide.queueWait(REGROUP, SLIDE, NpcSlide.through("B3", slides)), REGROUP, "the deepest waits for none")
	assert(wait.A2 > REGROUP + 8, "one slide's bound (the bench's longest, 8 seats) would not cover the arm's middle")
end)

-- fails when a sitter leaving does not wait for the partymates nearer the open end to slide out first
test("queueWait and within: no sitter of a booth's six times out while its partymates slide out", function()
	local wait, slides = waits(true)
	for depth, seat in ORDER do
		local path = table.move(ORDER, 1, depth, 1, {})
		local bound = NpcSlide.queueWait(REGROUP, SLIDE, NpcSlide.within(path, slides))
		assert(wait[seat] <= bound, string.format("%s waits %.1f s past its bound %.1f s", seat, wait[seat], bound))
	end
	eq(wait.B3, 10, "the deepest waits for the four slides out ahead (1 + 2 + 3 + 4)")
	eq(sum(NpcSlide.within(ORDER, slides)), 10, "its slides ahead")
	eq(#NpcSlide.within({ "A3" }, slides), 0, "the open end's sitter goes first")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
