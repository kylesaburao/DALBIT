--!strict
-- Offline tests for ProximityGate (ReplicatedStorage.DalbitShared.ProximityGate). Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitShared/tests/proximitygate.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values are the
-- tests' own, not Kit's.
local ProximityGate = require("../ProximityGate")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local outcome = { pcall(fn) }
	local ok, err = outcome[1], outcome[2]
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local RANGE, HYST, INTERVAL = 80, 20, 0.5

test("boxDistance is 0 inside and on the box", function()
	eq(ProximityGate.boxDistance(0, 0, 0, 10, 20, 30), 0, "centre")
	eq(ProximityGate.boxDistance(10, -20, 30, 10, 20, 30), 0, "corner")
end)

test("boxDistance measures straight out of a face, an edge and a corner", function()
	eq(ProximityGate.boxDistance(15, 0, 0, 10, 20, 30), 5, "face")
	eq(ProximityGate.boxDistance(-13, 0, 0, 10, 20, 30), 3, "negative face")
	eq(ProximityGate.boxDistance(13, 24, 0, 10, 20, 30), 5, "edge: 3 and 4")
	eq(ProximityGate.boxDistance(13, 24, -42, 10, 20, 30), 13, "corner: 3, 4 and 12")
end)

test("decide wakes inside range and sleeps beyond range plus hysteresis", function()
	eq(ProximityGate.decide(false, RANGE, RANGE, HYST), true, "at range wakes")
	eq(ProximityGate.decide(true, RANGE + HYST + 1, RANGE, HYST), false, "beyond the band sleeps")
end)

test("decide keeps its state inside the band", function()
	eq(ProximityGate.decide(true, RANGE + 1, RANGE, HYST), true, "awake stays awake")
	eq(ProximityGate.decide(false, RANGE + 1, RANGE, HYST), false, "asleep stays asleep")
	eq(ProximityGate.decide(true, RANGE + HYST, RANGE, HYST), true, "the band's far edge is still inside it")
end)

test("decide with no distance is active", function()
	eq(ProximityGate.decide(false, nil, RANGE, HYST), true, "unknown wakes")
	eq(ProximityGate.decide(true, nil, RANGE, HYST), true, "unknown stays awake")
end)

test("due is true once the interval has passed", function()
	eq(ProximityGate.due(1.4, 1, INTERVAL), false, "not yet")
	eq(ProximityGate.due(1.5, 1, INTERVAL), true, "exactly")
	eq(ProximityGate.due(9, 1, INTERVAL), true, "long since")
end)

-- a measure that counts its calls and answers a scripted distance
type Meter = { calls: number, distance: number? }
local function meter(distance: number?): (Meter, () -> number?)
	local m: Meter = { calls = 0, distance = distance }
	return m, function(): number?
		m.calls += 1
		return m.distance
	end
end

test("a new gate is active and measures on its first step", function()
	local gate = ProximityGate.new(RANGE, HYST, INTERVAL)
	local m, measure = meter(500)
	local active, changed = ProximityGate.step(gate, 0.016, measure)
	eq(m.calls, 1, "measured at once")
	eq(active, false, "far: asleep")
	eq(changed, true, "that is a change from the start")
end)

test("step measures once each interval and reports a change only when the state moves", function()
	local gate = ProximityGate.new(RANGE, HYST, INTERVAL)
	local m, measure = meter(500)
	ProximityGate.step(gate, 0.016, measure)
	for _ = 1, 10 do
		local active, changed = ProximityGate.step(gate, 0.04, measure)
		eq(active, false, "stays asleep")
		eq(changed, false, "no change")
	end
	eq(m.calls, 1, "0.4 s later, still one measure")
	local _, changedAgain = ProximityGate.step(gate, 0.2, measure)
	eq(m.calls, 2, "the interval passed")
	eq(changedAgain, false, "still far")
	m.distance = 10
	for _ = 1, 13 do
		ProximityGate.step(gate, 0.04, measure)
	end
	eq(gate.active, true, "near again: awake")
end)

test("step wakes at range and does not flicker across the band", function()
	local gate = ProximityGate.new(RANGE, HYST, INTERVAL)
	local m, measure = meter(500)
	ProximityGate.step(gate, 0.016, measure)
	m.distance = RANGE + 1
	local active, changed = ProximityGate.step(gate, INTERVAL, measure)
	eq(active, false, "in the band, asleep stays asleep")
	eq(changed, false, "no change")
	m.distance = RANGE
	active, changed = ProximityGate.step(gate, INTERVAL, measure)
	eq(active, true, "at range, awake")
	eq(changed, true, "a change")
	m.distance = RANGE + 1
	active, changed = ProximityGate.step(gate, INTERVAL, measure)
	eq(active, true, "in the band, awake stays awake")
	eq(changed, false, "no change")
end)

test("an unmeasurable distance keeps the subject running", function()
	local gate = ProximityGate.new(RANGE, HYST, INTERVAL)
	local _, measure = meter(nil)
	local active, changed = ProximityGate.step(gate, 0.016, measure)
	eq(active, true, "runs")
	eq(changed, false, "no change from the start")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
