-- Offline test of a hotbar slot's ring (brief 37 answers 35, 38, 39, 44, 92): the pure module
-- studio/services/ReplicatedStorage/DalbitFood/HotbarRing.luau (segments per bite, their strengths, an empty vessel,
-- gear). Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/hotbar_ring.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The tests use their
-- own sizes and strengths (V), so the expectations don't move when Kit's are tuned.
local HotbarRing = require("../HotbarRing")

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

local function near(actual: number, expected: number, what: string?)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

-- the test's own Kit.Food.Tools.Hotbar
local V = {
	Slot = 60,
	Corner = 10,
	SegmentGap = 4,
	LitTransparency = 0.05,
	RestTransparency = 0.5,
	EatenTransparency = 0.9,
	EmptyScale = 0.3,
	EmptyText = "GONE",
}
local LIT, REST, EATEN = V.LitTransparency, V.RestTransparency, V.EatenTransparency

local function food(bites: number, left: number): HotbarRing.Item
	return { bites = bites, left = left, vessel = false, gear = false, dance = false, work = false }
end

local function glass(sips: number, left: number): HotbarRing.Item
	return { bites = sips, left = left, vessel = true, gear = false, dance = false, work = false }
end

local function strengths(ring: HotbarRing.Ring): string
	local out = {}
	for _, s in ring.segments do
		table.insert(out, tostring(s.transparency))
	end
	return table.concat(out, ",")
end

local function row(...: number): string
	local out = {}
	for _, t in { ... } do
		table.insert(out, tostring(t))
	end
	return table.concat(out, ",")
end

-- ---------------------------------------------------------------- geometry
test("the rounded square's perimeter", function()
	near(HotbarRing.perimeter(60, 10), 4 * 40 + 2 * math.pi * 10)
	near(HotbarRing.perimeter(60, 0), 240, "square")
	near(HotbarRing.perimeter(60, 99), math.pi * 60, "corners clamp to a circle")
end)

test("one segment per bite, SegmentGap apart, a gap centred at twelve (35)", function()
	local around = HotbarRing.perimeter(V.Slot, V.Corner)
	local arcs = HotbarRing.arcs(V, 3)
	eq(#arcs, 3)
	near(arcs[1].start, V.SegmentGap / 2, "first after half a gap")
	for i, a in arcs do
		near(a.length, around / 3 - V.SegmentGap, "length " .. i)
	end
	near(arcs[2].start - (arcs[1].start + arcs[1].length), V.SegmentGap, "gap between")
	near(around - (arcs[3].start + arcs[3].length), V.SegmentGap / 2, "half a gap before twelve")
end)

test("one bite or sip is the whole ring, no gap (74)", function()
	local arcs = HotbarRing.arcs(V, 1)
	eq(#arcs, 1)
	eq(arcs[1].start, 0)
	near(arcs[1].length, HotbarRing.perimeter(V.Slot, V.Corner))
end)

-- ---------------------------------------------------------------- strengths
test("equipped food: the bites left lit, the eaten first from twelve at EatenTransparency (35, 38)", function()
	local r = HotbarRing.ring(V, food(5, 3), true)
	eq(strengths(r), row(EATEN, EATEN, LIT, LIT, LIT))
	eq(r.segments[1].eaten, true)
	eq(r.segments[3].eaten, false)
	eq(r.tone, HotbarRing.TONE.Plain)
	eq(r.model, 1, "full model")
	eq(r.emptyText, nil)
end)

test("food at rest: the bites left at RestTransparency (38)", function()
	eq(strengths(HotbarRing.ring(V, food(3, 2), false)), row(EATEN, REST, REST))
	eq(strengths(HotbarRing.ring(V, food(2, 2), false)), row(REST, REST), "untouched")
end)

test("a sip lands: its segment drops, nothing marks it before (92)", function()
	local before = HotbarRing.ring(V, glass(3, 3), true)
	local after = HotbarRing.ring(V, glass(3, 2), true)
	eq(strengths(before), row(LIT, LIT, LIT))
	eq(strengths(after), row(EATEN, LIT, LIT))
end)

test("an empty glass: every segment at EatenTransparency, the model at EmptyScale, EMPTY (39)", function()
	for _, equipped in { true, false } do
		local r = HotbarRing.ring(V, glass(3, 0), equipped)
		eq(strengths(r), row(EATEN, EATEN, EATEN), tostring(equipped))
		eq(r.model, V.EmptyScale)
		eq(r.emptyText, V.EmptyText)
	end
	local shot = HotbarRing.ring(V, glass(1, 0), false)
	eq(strengths(shot), row(EATEN), "an empty shot glass")
	eq(shot.emptyText, V.EmptyText)
end)

test("a full glass is no empty vessel", function()
	local r = HotbarRing.ring(V, glass(1, 1), false)
	eq(strengths(r), row(REST))
	eq(r.model, 1)
	eq(r.emptyText, nil)
end)

test("left past the range clamps", function()
	eq(strengths(HotbarRing.ring(V, food(2, 9), true)), row(LIT, LIT))
	eq(strengths(HotbarRing.ring(V, food(2, -1), true)), row(EATEN, EATEN))
end)

-- ---------------------------------------------------------------- gear
test("glowsticks: one violet DANCE ring, no bite segments (44)", function()
	local sticks = { bites = 0, left = 0, vessel = false, gear = true, dance = true, work = false }
	local r = HotbarRing.ring(V, sticks, false)
	eq(r.tone, HotbarRing.TONE.Dance)
	eq(#r.segments, 1)
	near(r.segments[1].length, HotbarRing.perimeter(V.Slot, V.Corner), "the whole ring")
	eq(r.segments[1].transparency, REST, "at rest")
	eq(HotbarRing.ring(V, sticks, true).segments[1].transparency, LIT, "equipped")
	eq(r.emptyText, nil)
	eq(r.model, 1)
end)

test("a work tool: one WORK ring, no bite segments (brief 61)", function()
	local tool = { bites = 0, left = 0, vessel = false, gear = true, dance = false, work = true }
	local r = HotbarRing.ring(V, tool, false)
	eq(r.tone, HotbarRing.TONE.Work)
	eq(#r.segments, 1)
	near(r.segments[1].length, HotbarRing.perimeter(V.Slot, V.Corner), "the whole ring")
	eq(r.segments[1].transparency, REST, "at rest")
	eq(HotbarRing.ring(V, tool, true).segments[1].transparency, LIT, "equipped")
end)

test("other gear: the plain ring (44)", function()
	local r =
		HotbarRing.ring(V, { bites = 0, left = 0, vessel = false, gear = true, dance = false, work = false }, true)
	eq(r.tone, HotbarRing.TONE.Plain)
	eq(#r.segments, 1)
	eq(r.segments[1].transparency, LIT)
end)

-- ---------------------------------------------------------------- a bite's moment (brief 74 item 15)
local M = HotbarRing.MOMENT

-- catches: a flash that leaves the eaten segments dark, or does not return to the plain ring at level 0
test("a flash lifts every segment, the eaten ones too, level of the way to lit; level 0 is the plain ring", function()
	local plain = strengths(HotbarRing.ring(V, food(4, 2), true))
	eq(strengths(HotbarRing.ring(V, food(4, 2), true, { kind = M.Flash, level = 0 })), plain, "level 0")
	eq(
		strengths(HotbarRing.ring(V, food(4, 2), true, { kind = M.Flash, level = 1 })),
		row(LIT, LIT, LIT, LIT),
		"level 1"
	)
	local half = HotbarRing.ring(V, food(4, 2), true, { kind = M.Flash, level = 0.5 })
	near(half.segments[1].transparency, (EATEN + LIT) / 2, "an eaten segment half way")
	near(half.segments[4].transparency, LIT, "a lit one stays lit")
end)

-- catches: a pulse that dims the eaten segments, or does not reach the resting strength
test("a pulse dips the remaining segments toward rest and leaves the eaten ones", function()
	local r = HotbarRing.ring(V, food(4, 2), true, { kind = M.Pulse, level = 1 })
	eq(strengths(r), row(EATEN, EATEN, REST, REST), "level 1 reaches rest")
	local soft = HotbarRing.ring(V, food(4, 2), true, { kind = M.Pulse, level = 0.5 })
	near(soft.segments[3].transparency, (LIT + REST) / 2, "half way")
	near(soft.segments[1].transparency, EATEN, "eaten untouched")
end)

-- catches: a moment drawn on gear, or a level outside 0..1 overshooting a strength
test("gear ignores a moment; a level out of range is clamped", function()
	local gear = { bites = 0, left = 0, vessel = false, gear = true, dance = false, work = false }
	eq(HotbarRing.ring(V, gear, true, { kind = M.Flash, level = 1 }).segments[1].transparency, LIT)
	eq(HotbarRing.ring(V, gear, false, { kind = M.Pulse, level = 1 }).segments[1].transparency, REST)
	near(HotbarRing.ring(V, food(2, 1), true, { kind = M.Pulse, level = 7 }).segments[2].transparency, REST, "high")
	near(HotbarRing.ring(V, food(2, 1), true, { kind = M.Pulse, level = -3 }).segments[2].transparency, LIT, "low")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hotbar_ring: " .. table.concat(failed, ", "))
end
