--!strict
-- Offline test of the beat grid's arithmetic (DalbitMix/MixGridRules.luau): the size picker, quantized and free loops, HALVE and
-- DOUBLE limits, beat jumps and the phrase countdown (brief 61 items 215 and 216). Each test names the failure it catches;
-- the beat spacing is a stand-in and every limit is MixConfig's. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_grid_rules.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixConfig = require("../MixConfig")
local MixGridRules = require("../MixGridRules")

local SPACING = 0.5 -- seconds a beat (120 BPM)
local COUNT = 100
local UNIT = MixConfig.Judge.Phrase.Units[1]
local EPS = 1e-6
local beats: { number } = {}
for i = 1, COUNT do
	beats[i] = 1 + (i - 1) * SPACING
end
local grid = { beats = beats, firstBeat = 0, phrases = { 0 } }
local passed, failed = 0, {}
local function expect(ok: boolean, what: string?)
	if not ok then
		error(what or "expectation failed", 2)
	end
end
local function near(a: number, b: number): boolean
	return math.abs(a - b) < EPS
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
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

test("new settings start at the default size with QUANTIZE on (a fresh deck must snap)", function()
	local s = MixGridRules.new()
	expect(s.size == MixConfig.Grid.DefaultSize and s.quantize == MixConfig.Grid.Quantize)
	expect(MixGridRules.validSize(s.size))
end)

test("the size picker visits every size once and wraps (a stuck picker could not reach 16)", function()
	local seen: { number } = {}
	local size = MixConfig.Grid.Sizes[1]
	for _ = 1, #MixConfig.Grid.Sizes do
		table.insert(seen, size)
		size = MixGridRules.cycleSize(size)
	end
	expect(#seen == #MixConfig.Grid.Sizes and size == MixConfig.Grid.Sizes[1])
	expect(MixGridRules.cycleSize(-3) == MixConfig.Grid.DefaultSize, "an unknown size falls back to the default")
	expect(not MixGridRules.validSize(3) and not MixGridRules.validSize(0))
end)

test("beatTime extends past both ends at the mean spacing (a jump near the start or end must not index nil)", function()
	expect(
		near(MixGridRules.beatTime(beats, 1), 1)
			and near(MixGridRules.beatTime(beats, COUNT + 2), beats[COUNT] + 2 * SPACING)
	)
	expect(near(MixGridRules.beatTime(beats, -1), 1 - 2 * SPACING))
	expect(MixGridRules.spacing({ 1 }) == nil and near(MixGridRules.spacing(beats) :: number, SPACING))
end)

test("a quantized loop starts on the beat and a free one at the playhead, both one picker size long", function()
	local snapped = MixGridRules.loopOf(beats, 3, 2.1, 4, true)
	local free = MixGridRules.loopOf(beats, 3, 2.1, 4, false)
	expect(snapped ~= nil and free ~= nil)
	if snapped ~= nil and free ~= nil then
		expect(near(snapped.start, beats[3]) and near(snapped.length, 4 * SPACING))
		expect(near(free.start, 2.1) and near(free.length, 4 * SPACING))
	end
	expect(MixGridRules.loopOf({ 1 }, 1, 1, 4, true) == nil, "no spacing, no loop")
end)

test("a loop near the last beat still gets its full length (the loop must not shrink at the end)", function()
	local loop = MixGridRules.loopOf(beats, COUNT - 1, beats[COUNT - 1], 8, true)
	expect(loop ~= nil)
	if loop ~= nil then
		expect(near(loop.length, 8 * SPACING))
	end
end)

test(
	"HALVE and DOUBLE scale the loop in place and stop at the limits (a loop shrinking to nothing would hang the deck)",
	function()
		local loop = { start = 5, length = 4 * SPACING }
		local half = MixGridRules.resized(loop, beats, true)
		local double = MixGridRules.resized(loop, beats, false)
		expect(half ~= nil and double ~= nil)
		if half ~= nil and double ~= nil then
			expect(half.start == 5 and near(half.length, 2 * SPACING) and near(double.length, 8 * SPACING))
		end
		local smallest = { start = 5, length = MixConfig.Grid.MinLoopBeats * SPACING }
		expect(MixGridRules.resized(smallest, beats, true) == nil, "halved past the minimum")
		expect(MixGridRules.resized(smallest, beats, false) ~= nil)
		local largest = { start = 5, length = MixConfig.Grid.MaxLoopBeats * SPACING }
		expect(MixGridRules.resized(largest, beats, false) == nil, "doubled past the maximum")
		expect(MixGridRules.resized(largest, beats, true) ~= nil)
	end
)

test("a quantized jump lands on a beat the size away; a free jump keeps its offset inside the beat", function()
	expect(near(MixGridRules.jumpTarget(beats, 5, 3.1, 4, 1, true, nil), beats[9]))
	expect(near(MixGridRules.jumpTarget(beats, 5, 3.1, 4, -1, true, nil), beats[1]))
	expect(near(MixGridRules.jumpTarget(beats, 5, 3.1, 4, 1, false, nil), 3.1 + 4 * SPACING))
	expect(near(MixGridRules.jumpTarget(beats, 5, 3.1, 4, -1, false, nil), 3.1 - 4 * SPACING))
end)

test("a jump past either end clamps to the track (the playhead must stay inside it)", function()
	expect(MixGridRules.jumpTarget(beats, 2, 1.5, 16, -1, true, nil) == 0)
	local duration = beats[COUNT] + 1
	expect(MixGridRules.jumpTarget(beats, COUNT, beats[COUNT], 16, 1, true, duration) == duration)
end)

test("the phrase countdown reads the unit on a line, one just before the next, and never zero", function()
	local line = (UNIT + 0) * SPACING + beats[1]
	expect(MixGridRules.beatsToPhrase(grid, line, UNIT) == UNIT, "on a line")
	expect(MixGridRules.beatsToPhrase(grid, line + SPACING, UNIT) == UNIT - 1)
	expect(MixGridRules.beatsToPhrase(grid, line + (UNIT - 0.2) * SPACING, UNIT) == 1)
	expect(MixGridRules.beatsToPhrase(grid, line - 1e-9, UNIT) >= 1)
end)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
