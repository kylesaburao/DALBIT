-- Offline tests for NpcSlide's pure parts (brief 66 answer 25): a bench slide takes SlideTime per seat it passes, and a
-- sitter waits for a bench's way to clear for RegroupWait plus the longest slide that bench can hold. Run from the repo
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

-- ---------------------------------------------------------------- benchWait
-- fails when a sitter behind a slide stops waiting before the longest slide its bench can hold is over (it then walks
-- to its seat's own approach, inside the booth)
test("benchWait: the wait past the longest slide a bench holds", function()
	-- a U booth's nine seats: the longest slide passes eight
	eq(NpcSlide.benchWait(9, 4, 1.5), 4 + 8 * 1.5, "a U booth")
	eq(NpcSlide.benchWait(3, 4, 1.5), 4 + 2 * 1.5, "a three-seat bench")
	eq(NpcSlide.benchWait(1, 4, 1.5), 4, "one seat: no slide")
	eq(NpcSlide.benchWait(0, 4, 1.5), 4, "no seats")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
