-- Offline test of the HUD overlap gate's maths (studio/player/client/HudOverlapRules.luau) on fake boxes: the failure
-- it catches is a built screen whose leaves overlap, leave their pane or overflow their words while Play captures only
-- show a picture. It covers the pairwise intersection, the one-holds-the-other exclusion, the pane containment, the
-- text overflow, the scroller cut, TOLERANCE as the only threshold and the report. The Roblox walk
-- (studio/gates/hud_overlap.luau) is not run here. Run from the repo root:
--     luau studio/player/tests/hud_overlap.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local HudOverlapRules = require("../client/HudOverlapRules")

type Leaf = HudOverlapRules.Leaf
type Pane = HudOverlapRules.Pane
type Rect = HudOverlapRules.Rect

local TOL = HudOverlapRules.TOLERANCE
local F = HudOverlapRules.Fault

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

local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function box(x: number, y: number, w: number, h: number): Rect
	return { x = x, y = y, w = w, h = h }
end

local PANE: { Pane } = { { path = "Screen", box = box(0, 0, 400, 300) } }

local function leaf(path: string, b: Rect): Leaf
	return { path = path, box = b, pane = 1 }
end

local function kinds(findings: { HudOverlapRules.Finding }): string
	local out = {}
	for _, f in findings do
		table.insert(out, f.kind)
	end
	return table.concat(out, ",")
end

test("two leaves apart pass", function()
	local leaves = { leaf("A", box(10, 10, 50, 20)), leaf("B", box(70, 10, 50, 20)) }
	eq(#HudOverlapRules.check(leaves, PANE), 0, "findings")
end)

test("two leaves crossing by more than TOLERANCE overlap", function()
	local leaves = { leaf("A", box(10, 10, 50, 20)), leaf("B", box(50, 15, 50, 20)) }
	local findings = HudOverlapRules.check(leaves, PANE)
	eq(kinds(findings), F.Overlap, "kinds")
	eq(findings[1].leaf, 1, "first")
	eq(findings[1].other, 2, "second")
end)

test("a crossing of TOLERANCE or less is sub-pixel rounding, not a fault", function()
	local leaves = { leaf("A", box(10, 10, 50, 20)), leaf("B", box(60 - TOL, 10, 50, 20)) }
	eq(#HudOverlapRules.check(leaves, PANE), 0, "findings")
end)

test("a leaf inside the leaf that holds it is not an overlap, at any depth", function()
	local button = leaf("Button", box(10, 10, 100, 40))
	local words = leaf("Button.Words", box(20, 15, 80, 30))
	words.holder = 1
	local inner = leaf("Button.Words.Glyph", box(25, 20, 10, 10))
	inner.holder = 2
	eq(#HudOverlapRules.check({ button, words, inner }, PANE), 0, "findings")
end)

test("a leaf outside its pane by more than TOLERANCE fails, one inside within TOLERANCE passes", function()
	local panes: { Pane } = { PANE[1], { path = "Pane", box = box(100, 100, 200, 100) } }
	local out = leaf("Out", box(250, 120, 60, 20))
	out.pane = 2
	local edge = leaf("Edge", box(100 - TOL, 150, 50, 20))
	edge.pane = 2
	local findings = HudOverlapRules.check({ out, edge }, panes)
	eq(kinds(findings), F.OutsidePane, "kinds")
	eq(findings[1].leaf, 1, "the leaf outside")
end)

test("words that don't fit, or bounds past the box, overflow", function()
	local unfit = leaf("Unfit", box(10, 10, 100, 20))
	unfit.text = { fits = false, w = 90, h = 18 }
	local wide = leaf("Wide", box(10, 50, 100, 20))
	wide.text = { fits = true, w = 100 + 2 * TOL, h = 18 }
	local fits = leaf("Fits", box(10, 90, 100, 20))
	fits.text = { fits = true, w = 100 + TOL, h = 20 }
	local findings = HudOverlapRules.check({ unfit, wide, fits }, PANE)
	eq(kinds(findings), F.TextOverflow .. "," .. F.TextOverflow, "kinds")
	eq(findings[1].leaf, 1, "unfit")
	eq(findings[2].leaf, 2, "wide")
end)

test("a scroller's window cuts its rows: a row scrolled out is dropped, one half in is cut", function()
	local window = box(0, 100, 200, 100)
	local out = leaf("List.Out", box(0, 220, 200, 40))
	out.clip = window
	local half = leaf("List.Half", box(0, 180, 200, 40))
	half.clip = window
	local below = leaf("Below", box(0, 205, 200, 40)) -- outside the list, where the scrolled-out row would be
	eq(HudOverlapRules.visibleBox(out), nil, "scrolled out")
	local cut = HudOverlapRules.visibleBox(half)
	assert(cut ~= nil, "half in")
	eq(cut.h, 20, "cut height")
	eq(#HudOverlapRules.check({ out, half, below }, PANE), 0, "findings")
end)

test("cut gives the shared part of two boxes, nil when they share no area", function()
	local c = HudOverlapRules.cut(box(0, 0, 10, 10), box(5, 5, 10, 10))
	assert(c ~= nil, "shared")
	eq(c.x, 5, "x")
	eq(c.w, 5, "w")
	eq(HudOverlapRules.cut(box(0, 0, 10, 10), box(10, 0, 10, 10)), nil, "edge to edge")
end)

test("the report passes a clean screen and names both paths and boxes of a fault", function()
	local clean = { leaf("A", box(10, 10, 50, 20)) }
	local pass = HudOverlapRules.report({ "root Screen" }, clean, PANE, {})
	eq(pass, "root Screen\nPASS", "pass")
	local leaves = { leaf("A", box(10, 10, 50, 20)), leaf("B", box(50, 15, 50, 20)) }
	local fail = HudOverlapRules.report({}, leaves, PANE, HudOverlapRules.check(leaves, PANE))
	assert(string.find(fail, "A [10,10 50x20]", 1, true) ~= nil, "first path and box: " .. fail)
	assert(string.find(fail, "B [50,15 50x20]", 1, true) ~= nil, "second path and box: " .. fail)
	assert(string.find(fail, "FAIL 1", 1, true) ~= nil, "verdict: " .. fail)
end)

test("the report names at most MAX_LISTED faults and counts the rest", function()
	local leaves = {}
	local n = HudOverlapRules.MAX_LISTED + 3
	for i = 1, n do
		table.insert(leaves, leaf("L" .. i, box(10, 10, 50, 20))) -- all on one spot
	end
	local findings = HudOverlapRules.check(leaves, PANE)
	eq(#findings, n * (n - 1) / 2, "pairs")
	local report = HudOverlapRules.report({}, leaves, PANE, findings)
	local lines = string.split(report, "\n")
	eq(#lines, HudOverlapRules.MAX_LISTED + 2, "listed, the rest, the verdict")
	assert(
		string.find(lines[#lines - 1], "and " .. (#findings - HudOverlapRules.MAX_LISTED) .. " more", 1, true) ~= nil
	)
end)

test("a walk with no leaf on screen fails: an empty screen proves nothing", function()
	local out = leaf("List.Out", box(0, 220, 200, 40))
	out.clip = box(0, 100, 200, 100)
	for _, leaves in { {}, { out } } do
		local report = HudOverlapRules.report({}, leaves, PANE, HudOverlapRules.check(leaves, PANE))
		local lines = string.split(report, "\n")
		eq(lines[#lines], "FAIL", "verdict")
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("hud_overlap: " .. table.concat(failed, ", "))
end
