--!strict
-- Offline tests for the show core's pattern primitives (studio/club/client/Show/Patterns.luau): every golden row of
-- fixtures/patterns.luau (orbit, figure eight, travelling wave, pulse, smooth noise, its negative-zero rows included)
-- within 1e-6, mixedNoise's spread and determinism, plus decayPulse, the illumination envelopes (steady, breathing,
-- pairedPulse) and the parameter errors. Run from the repo root:
--     luau studio/club/tests/show/patterns.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The envelope cases
-- use the tests' own small parameters, so the expectations don't move when a scene is tuned.
local Patterns = require("../../client/Show/Patterns")
local ShowTypes = require("../../client/Show/ShowTypes")
local fixtures = require("./fixtures/patterns")

type Vec3 = ShowTypes.Vec3
type PairGroup = Patterns.PairGroup

-- the golden tolerance for replayed target values (archive docs/18-validation-and-acceptance.md)
local TOLERANCE = 1e-6
-- mixedNoise's spread check: a few keys, the knots 0..MIXED_KNOTS, and the least mean |difference| between neighbours
-- (independent uniform knots average 1/3; smoothNoise's average about 0.004)
local MIXED_KEYS = { "abc", "1234567", "nocturne-x", "" }
local MIXED_KNOTS = 64
local MIXED_MIN_SPREAD = 0.2

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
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

local function near(a: number, b: number, what: string)
	if not (math.abs(a - b) <= TOLERANCE) then
		error(string.format("%s: expected %.17g, got %.17g", what, b, a), 2)
	end
end

local function raises(fn: () -> (), what: string)
	local ok = pcall(fn)
	if ok then
		error(what .. ": expected an error", 2)
	end
end

local function vec(t: { number }): Vec3
	return { x = t[1], y = t[2], z = t[3] }
end

local function nearVec(a: Vec3, b: { number }, what: string)
	near(a.x, b[1], what .. " x")
	near(a.y, b[2], what .. " y")
	near(a.z, b[3], what .. " z")
end

test("orbit matches every golden row", function()
	for i, row in fixtures.orbit do
		local p = Patterns.orbit(vec(row.center), row.radii[1], row.radii[2], row.phase, row.height)
		nearVec(p, row.position, "orbit row " .. i)
	end
end)

test("figureEight matches every golden row", function()
	for i, row in fixtures.figureEight do
		local p = Patterns.figureEight(vec(row.center), row.radii[1], row.radii[2], row.phase)
		nearVec(p, row.position, "figureEight row " .. i)
	end
end)

test("travelingWave matches every golden row", function()
	for i, row in fixtures.travelingWave do
		near(Patterns.travelingWave(row.coordinate, row.beat, row.period, row.cycles), row.value, "wave row " .. i)
	end
end)

test("pulse matches every golden row", function()
	for i, row in fixtures.pulse do
		local v = Patterns.pulse(row.beat, row.every, row.width, row.phase, row.base, row.peak)
		near(v, row.value, "pulse row " .. i)
	end
end)

test("smoothNoise matches every golden row, negative zero included", function()
	for i, row in fixtures.smoothNoise do
		near(Patterns.smoothNoise(row.key, row.time, row.interval), row.value, "noise row " .. i)
	end
end)

test("mixedNoise's neighbouring knots land apart, deterministic and inside [0, 1)", function()
	for _, key in MIXED_KEYS do
		local total = 0
		for k = 0, MIXED_KNOTS - 1 do
			local a, b = Patterns.mixedNoise(key, k, 1), Patterns.mixedNoise(key, k + 1, 1)
			assert(a >= 0 and a < 1, "knot inside [0, 1)")
			assert(Patterns.mixedNoise(key, k, 1) == a, "the same knot twice")
			total += math.abs(b - a)
		end
		local mean = total / MIXED_KNOTS
		assert(mean > MIXED_MIN_SPREAD, string.format("%s: neighbouring knots %.4f apart on average", key, mean))
		-- between knots it blends, and a seek agrees with an earlier evaluation
		local mid = Patterns.mixedNoise(key, 2.5, 1)
		assert(Patterns.mixedNoise(key, 2.5, 1) == mid, "the same mid value twice")
		near(Patterns.mixedNoise(key, 5, 2), Patterns.mixedNoise(key, 2.5, 1), "time and interval scale together")
	end
	assert(Patterns.mixedNoise(MIXED_KEYS[1], 0, 1) ~= Patterns.mixedNoise(MIXED_KEYS[2], 0, 1), "keys differ")
end)

test("decayPulse decays from 1 and restarts each interval", function()
	near(Patterns.decayPulse(0, 1, 0.25, 0), 1, "at the pulse")
	near(Patterns.decayPulse(0.5, 1, 0.25, 0), math.exp(-2), "half a beat on")
	near(Patterns.decayPulse(1.5, 1, 0.25, 0), math.exp(-2), "next interval")
	near(Patterns.decayPulse(-0.5, 1, 0.25, 0), math.exp(-2), "before zero")
	near(Patterns.decayPulse(0.75, 2, 0.5, 0.25), math.exp(-1), "with a phase")
end)

test("steady holds its level", function()
	near(Patterns.steady(0.2), 0.2, "level")
	near(Patterns.steady(0), 0, "dark")
	raises(function()
		Patterns.steady(1.5)
	end, "above one")
end)

test("breathing rises from floor to peak and back over a period", function()
	near(Patterns.breathing(0, 8, 0, 0.3, 0.5), 0.3, "floor at the phase")
	near(Patterns.breathing(2, 8, 0, 0.3, 0.5), 0.4, "midway at a quarter")
	near(Patterns.breathing(4, 8, 0, 0.3, 0.5), 0.5, "peak at half")
	near(Patterns.breathing(8, 8, 0, 0.3, 0.5), 0.3, "floor after a period")
	near(Patterns.breathing(5, 8, 1, 0.3, 0.5), 0.5, "phase shifts the peak")
	near(Patterns.breathing(-4, 8, 0, 0.3, 0.5), 0.5, "before zero")
	for beat = 0, 16, 0.25 do
		local v = Patterns.breathing(beat, 8, 0, 0.3, 0.5)
		if v < 0.3 - TOLERANCE or v > 0.5 + TOLERANCE then
			error("breathing left [floor, peak] at beat " .. beat)
		end
	end
end)

test("pairedPulse alternates groups A and B by subdivision", function()
	local A: PairGroup, B: PairGroup = Patterns.PairGroup.A, Patterns.PairGroup.B
	local every, width, floor, peak = 1, 0.22, 0.12, 0.95
	-- mid-pulse of subdivisions 0, 1, 2, 3: A lights on even, B on odd
	for n = 0, 3 do
		local beat = n * every + width / 2
		local a = Patterns.pairedPulse(beat, A, every, width, 0, floor, peak)
		local b = Patterns.pairedPulse(beat, B, every, width, 0, floor, peak)
		if n % 2 == 0 then
			near(a, peak, "A peaks on subdivision " .. n)
			near(b, floor, "B holds on subdivision " .. n)
		else
			near(a, floor, "A holds on subdivision " .. n)
			near(b, peak, "B peaks on subdivision " .. n)
		end
	end
	-- between pulses both rest at the floor
	near(Patterns.pairedPulse(0.5, A, every, width, 0, floor, peak), floor, "A between pulses")
	near(Patterns.pairedPulse(0.5, B, every, width, 0, floor, peak), floor, "B between pulses")
	-- each group matches a plain pulse at twice the subdivision
	for beat = -2, 4, 0.05 do
		near(
			Patterns.pairedPulse(beat, B, 0.5, 0.2, 0.1, 0, 1),
			Patterns.pulse(beat, 1, 0.2, 0.6, 0, 1),
			"B is pulse offset by one subdivision at " .. beat
		)
	end
end)

test("invalid parameters raise", function()
	raises(function()
		Patterns.travelingWave(0, 0, 0, 1)
	end, "zero wave period")
	raises(function()
		Patterns.pulse(0, 1, 1.5, 0, 0, 1)
	end, "width above every")
	raises(function()
		Patterns.pulse(0, 1, 0.5, 0, 0.8, 0.2)
	end, "base above peak")
	raises(function()
		Patterns.pulse(0, 0 / 0, 0.5, 0, 0, 1)
	end, "NaN every")
	raises(function()
		Patterns.decayPulse(0, 1, 0, 0)
	end, "zero tau")
	raises(function()
		Patterns.smoothNoise("k", 0, 0)
	end, "zero interval")
	raises(function()
		Patterns.mixedNoise("k", 0, 0)
	end, "zero mixed interval")
	raises(function()
		Patterns.breathing(0, -1, 0, 0, 1)
	end, "negative breathing period")
	raises(function()
		Patterns.pairedPulse(0, Patterns.PairGroup.A, 1, 2, 0, 0, 1)
	end, "pair width above every")
	raises(function()
		Patterns.pairedPulse(0, Patterns.PairGroup.A, 1, 0.5, 0, 0, 1.5)
	end, "pair peak above one")
end)

test("the module and its names are frozen", function()
	if not (table.isfrozen(Patterns) and table.isfrozen(Patterns.PairGroup)) then
		error("not frozen")
	end
	if Patterns.PairGroup.A == Patterns.PairGroup.B then
		error("groups share a value")
	end
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " pattern test(s) failed: " .. table.concat(failed, "; "))
end
