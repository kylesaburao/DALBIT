--!strict
-- Offline tests for the DJs' beat grid (studio/club/client/DjPlanGrid.luau): a constant tempo's bar lines, a beat
-- map's through gridFrom, the nearest fitting bar to a middle, and a slot's end on the next bar line. Run from the repo
-- root:
--     luau studio/club/tests/djplangrid.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The tempi are the
-- tests' own, a beat of a power of two seconds, so the arithmetic is exact.
local DjPlanGrid = require("../client/DjPlanGrid")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok: boolean, err: unknown = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local BPM = 120 -- half a second a beat
local BAR = 4 -- beats a bar

test("linear: beats from the origin and back", function()
	local g = DjPlanGrid.linear(10, BPM)
	eq(g.beatsAt(10), 0, "the origin is beat 0")
	eq(g.beatsAt(12), 4, "two seconds is four beats")
	eq(g.timeAt(8), 14, "beat 8")
	eq(g.timeAt(-2), 9, "before the origin")
end)

test("beatsAfter and barUp", function()
	local g = DjPlanGrid.linear(10, BPM)
	eq(DjPlanGrid.beatsAfter(g, 11, 3), 12.5, "three beats after 11")
	eq(DjPlanGrid.beatsAfter(g, 11, -2), 10, "two beats before")
	eq(DjPlanGrid.barUp(g, 12, BAR), 12, "on a bar line it stays")
	eq(DjPlanGrid.barUp(g, 12.25, BAR), 14, "else the next one")
end)

test("gridFrom: song seconds from trackStart", function()
	local g = DjPlanGrid.gridFrom(100, function(seconds: number): number?
		return seconds * 2 - 1
	end, function(beats: number): number?
		return (beats + 1) / 2
	end)
	eq(g.beatsAt(101), 1, "a second in")
	eq(g.timeAt(3), 102, "beat 3")
end)

test("gridFrom passes a map's nil on", function()
	local g = DjPlanGrid.gridFrom(0, function(): number?
		return nil
	end, function(): number?
		return nil
	end)
	eq(g.beatsAt(1), nil, "no beat")
	eq(DjPlanGrid.barUp(g, 1, BAR), nil, "no bar line")
	eq(DjPlanGrid.slotEnd(g, 1, BAR, BAR, 50), 50, "a slot runs to nextStart")
end)

test("nearestBar: the middle's bar, else the nearest that fits, the earlier first", function()
	local g = DjPlanGrid.linear(0, BPM) -- a bar is two seconds
	local function always(): boolean
		return true
	end
	eq(DjPlanGrid.nearestBar(g, 0, 40, 21, BAR, always), 10, "bar 5, nearest beat 21")
	eq(
		DjPlanGrid.nearestBar(g, 0, 40, 20, BAR, function(t: number): boolean
			return t ~= 10
		end),
		8,
		"bar 5 taken: bar 4 before bar 6"
	)
	eq(
		DjPlanGrid.nearestBar(g, 0, 40, 20, BAR, function(t: number): boolean
			return t > 15
		end),
		16,
		"the first that fits further out"
	)
	eq(
		DjPlanGrid.nearestBar(g, 0, 40, 20, BAR, function(): boolean
			return false
		end),
		nil,
		"none fits"
	)
	eq(
		DjPlanGrid.nearestBar(g, 6, 34, 20, BAR, function(t: number): boolean
			return t < 4 or t > 17
		end),
		nil,
		"only the bars from first to last"
	)
end)

test("slotEnd: its beats, then the next bar line, capped at nextStart", function()
	local g = DjPlanGrid.linear(0, BPM)
	eq(DjPlanGrid.slotEnd(g, 0, 8, BAR, 50), 4, "two bars from a bar line")
	eq(DjPlanGrid.slotEnd(g, 1, 4, BAR, 50), 4, "off a bar line, up to the next")
	eq(DjPlanGrid.slotEnd(g, 0, 8, BAR, 3), 3, "capped")
	eq(DjPlanGrid.slotEnd(g, 2, 0, BAR, 50), 50, "no later bar line: nextStart")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("djplangrid: " .. table.concat(failed, ", "))
end
