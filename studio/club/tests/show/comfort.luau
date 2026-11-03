--!strict
-- Offline tests for the show core's comfort filter (studio/club/client/Show/Comfort.luau): the flash subdivision at
-- 150 and 200 BPM under a cap of 3 a second, its exact boundary, that it never shortens a subdivision or touches the
-- beat, and that reduced motion only lowers speed and holds pulses. Run from the repo root:
--     luau studio/club/tests/show/comfort.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The cap, tempos and
-- calm share are the tests' own, so the expectations don't move when Kit is tuned.
local Comfort = require("../../client/Show/Comfort")
local ShowTypes = require("../../client/Show/ShowTypes")

type ComfortPolicy = ShowTypes.ComfortPolicy

local CAP = 3
local SECONDS_PER_MINUTE = 60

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

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function raises(fn: () -> (), what: string)
	local ok = pcall(fn)
	if ok then
		error(what .. ": expected an error", 2)
	end
end

local function beatSeconds(bpm: number): number
	return SECONDS_PER_MINUTE / bpm
end

local NORMAL: ComfortPolicy = { flashMaxRate = CAP, reduceMotion = false }
local CALM: ComfortPolicy = { flashMaxRate = CAP, reduceMotion = true }

test("150 BPM: a pulse every beat is 2.5 a second and stays", function()
	eq(Comfort.subdivision(beatSeconds(150), 1, CAP), 1, "every beat")
end)

test("200 BPM: a pulse every beat is 3.33 a second and becomes every 2 beats", function()
	eq(Comfort.subdivision(beatSeconds(200), 1, CAP), 2, "every two beats")
end)

test("fast subdivisions double until under the cap", function()
	-- 200 BPM half beats are 6.67 a second: 1 beat is still 3.33, so 2 beats
	eq(Comfort.subdivision(beatSeconds(200), 0.5, CAP), 2, "half beats at 200 BPM")
	-- 150 BPM half beats are 5 a second: 1 beat is 2.5
	eq(Comfort.subdivision(beatSeconds(150), 0.5, CAP), 1, "half beats at 150 BPM")
end)

test("a rate exactly at the cap stays", function()
	-- 0.5 s beats at a cap of 2: exactly 2 a second, which is allowed
	eq(Comfort.subdivision(0.5, 1, 2), 1, "at the cap")
end)

test("the subdivision never shortens and never touches the beat", function()
	for _, bpm in { 60, 90, 120, 150, 175, 200, 300 } do
		for _, every in { 0.25, 0.5, 1, 2, 4, 8 } do
			local seconds = beatSeconds(bpm)
			local slowed = Comfort.subdivision(seconds, every, CAP)
			if slowed < every then
				error(string.format("%d BPM every %g: shortened to %g", bpm, every, slowed))
			end
			if 1 / (slowed * seconds) > CAP then
				error(string.format("%d BPM every %g: %g is over the cap", bpm, every, slowed))
			end
			-- the result is every * 2^k, so beat and downbeat numbering stay on the musical grid
			local ratio = slowed / every
			local k = math.log(ratio, 2)
			if math.abs(k - math.round(k)) > 1e-9 then
				error(string.format("%d BPM every %g: %g is off the doubling grid", bpm, every, slowed))
			end
			eq(beatSeconds(bpm), seconds, "beat length unchanged")
		end
	end
end)

test("a generous cap never speeds a slow pulse up", function()
	eq(Comfort.subdivision(beatSeconds(150), 4, 1000), 4, "every 4 beats under a high cap")
	eq(Comfort.subdivision(beatSeconds(60), 8, CAP), 8, "every 8 beats at 60 BPM")
end)

test("reduced motion lowers speed, normal motion is full", function()
	eq(Comfort.motionScale(NORMAL, 0.4), 1, "normal")
	eq(Comfort.motionScale(CALM, 0.4), 0.4, "calm share")
	eq(Comfort.motionScale(CALM, 1), 1, "a calm share of 1 keeps speed")
end)

test("comfort refuses to raise motion", function()
	raises(function()
		Comfort.motionScale(CALM, 1.5)
	end, "calm share above 1")
	raises(function()
		Comfort.motionScale(NORMAL, 2)
	end, "calm share above 1 without reduced motion")
	raises(function()
		Comfort.motionScale(CALM, 0)
	end, "zero calm share")
	for _, share in { 0.1, 0.25, 0.5, 0.75, 1 } do
		if Comfort.motionScale(CALM, share) > 1 or Comfort.motionScale(NORMAL, share) > 1 then
			error("motion scale above 1 at share " .. share)
		end
	end
end)

test("pulses hold under reduced motion", function()
	eq(Comfort.allowsPulse(NORMAL), true, "normal")
	eq(Comfort.allowsPulse(CALM), false, "reduced motion")
end)

test("invalid subdivision input raises", function()
	raises(function()
		Comfort.subdivision(0, 1, CAP)
	end, "zero beat")
	raises(function()
		Comfort.subdivision(0.4, -1, CAP)
	end, "negative every")
	raises(function()
		Comfort.subdivision(0.4, 1, 0)
	end, "zero cap")
	raises(function()
		Comfort.subdivision(0.4, 1, 0 / 0)
	end, "NaN cap")
end)

test("the module is frozen", function()
	eq(table.isfrozen(Comfort), true, "frozen")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " comfort test(s) failed: " .. table.concat(failed, "; "))
end
