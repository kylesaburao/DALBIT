--!strict
-- Offline tests for the show core's head motion (studio/club/client/Show/Motion.luau): every row of the golden vectors
-- from the archive's Python reference (fixtures/motion.luau) within docs/18's value tolerance (1e-6), the duration
-- bound met by the profile's own sampled peaks, and the two-axis plan: the longest axis sets the common duration, a
-- move that can't fit before its beat is Infeasible with the duration it needs (I12), and bad limits are invalid.
-- Run from the repo root:
--     luau studio/club/tests/show/motion.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local Motion = require("../../client/Show/Motion")
local Golden = require("./fixtures/motion")

type Limits = ShowTypes.Limits

local VALUE_TOLERANCE = 1e-6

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

local function near(a: number, b: number, what: string)
	if not (math.abs(a - b) <= VALUE_TOLERANCE) then
		error(string.format("%s: expected %.17g, got %.17g", what, b, a), 2)
	end
end

local function value(o: ShowTypes.Outcome<number>, what: string): number
	if not o.ok then
		error(what .. ": " .. o.reason, 2)
	end
	return o.value
end

local function limits(): Limits
	return {
		panMin = -3 * math.pi,
		panMax = 3 * math.pi,
		tiltMin = -math.pi / 2,
		tiltMax = 0,
		panVelocity = 2,
		tiltVelocity = 1,
		panAcceleration = 3,
		tiltAcceleration = 3,
		jerk = 20,
	}
end

test("smooth5 matches every golden row", function()
	for _, row in Golden.smooth5 do
		near(Motion.smooth5(row.u), row.value, "smooth5 " .. row.u)
	end
end)

test("minimumDuration matches every golden row", function()
	for i, row in Golden.minimumDuration do
		local jmax = if row.hasJerk then row.jmax else nil
		near(
			value(Motion.minimumDuration(row.distance, row.vmax, row.amax, jmax), "row " .. i),
			row.result,
			"row " .. i
		)
	end
end)

test("sinusoidPeriod matches every golden row", function()
	for i, row in Golden.sinusoidPeriod do
		local jmax = if row.hasJerk then row.jmax else nil
		near(
			value(Motion.sinusoidPeriod(row.amplitude, row.vmax, row.amax, jmax), "row " .. i),
			row.result,
			"row " .. i
		)
	end
end)

test("the transition samples match every golden row", function()
	for i, row in Golden.axisTransition do
		local tr = Motion.transition(row.start, row.finish, row.startTime, row.duration)
		if not tr.ok then
			error("transition " .. i .. ": " .. tr.reason)
		end
		for _, s in row.samples do
			local got = Motion.sample(tr.value, s.time)
			if not got.ok then
				error("sample " .. i .. ": " .. got.reason)
			end
			local what = string.format("transition %d at %g", i, s.time)
			near(got.value.position, s.position, what .. " position")
			near(got.value.velocity, s.velocity, what .. " velocity")
			near(got.value.acceleration, s.acceleration, what .. " acceleration")
			near(got.value.jerk, s.jerk, what .. " jerk")
		end
	end
end)

test("a move at its minimum duration stays inside every cap", function()
	local vmax, amax, jmax, distance = 2, 3, 20, 4.5
	local t = value(Motion.minimumDuration(distance, vmax, amax, jmax), "duration")
	local tr = Motion.transition(0, distance, 0, t)
	if not tr.ok then
		error("transition: " .. tr.reason)
	end
	local steps = 2000
	for k = 0, steps do
		local s = Motion.sample(tr.value, t * k / steps)
		if not s.ok then
			error("sample: " .. s.reason)
		end
		local margin = 1 + VALUE_TOLERANCE
		if math.abs(s.value.velocity) > vmax * margin or math.abs(s.value.acceleration) > amax * margin then
			error(string.format("cap exceeded at %g", t * k / steps))
		end
		if math.abs(s.value.jerk) > jmax * margin then
			error(string.format("jerk cap exceeded at %g", t * k / steps))
		end
	end
end)

test("planMove takes the longest axis' bound", function()
	local l = limits()
	local from, to = { pan = 0, tilt = -1.5 }, { pan = 2, tilt = -0.5 }
	local pan = value(Motion.minimumDuration(2, l.panVelocity, l.panAcceleration, l.jerk), "pan")
	local tilt = value(Motion.minimumDuration(1, l.tiltVelocity, l.tiltAcceleration, l.jerk), "tilt")
	local plan = Motion.planMove(from, to, l, 10)
	if not plan.ok then
		error("plan: " .. plan.reason)
	end
	near(plan.value.panDuration, pan, "pan bound")
	near(plan.value.tiltDuration, tilt, "tilt bound")
	near(plan.value.duration, math.max(pan, tilt), "common duration")
	-- a standing head needs no time
	local still = Motion.planMove(from, from, l, 0)
	if not still.ok then
		error("still: " .. still.reason)
	end
	eq(still.value.duration, 0, "still duration")
end)

test("a move that can't fit before its beat is infeasible, not clamped", function()
	local l = limits()
	local from, to = { pan = 0, tilt = -1.5 }, { pan = 6, tilt = -0.2 }
	local need = Motion.planMove(from, to, l, 1e9)
	if not need.ok then
		error("unbounded plan: " .. need.reason)
	end
	local short = Motion.planMove(from, to, l, need.value.duration * 0.5)
	if short.ok then
		error("a half-length window gave a plan")
	end
	eq(short.reason, ShowNames.Reason.Infeasible, "reason")
	local required = short.required
	if required == nil then
		error("an infeasible move carries no required duration")
	end
	near(required, need.value.duration, "required duration")
	-- exactly the needed window fits
	local exact = Motion.planMove(from, to, l, need.value.duration)
	eq(exact.ok, true, "the exact window fits")
end)

test("invalid inputs are explicit failures", function()
	local bad = Motion.minimumDuration(1, 0, 1)
	eq(bad.ok, false, "zero vmax")
	local nanDistance = Motion.minimumDuration(0 / 0, 1, 1)
	eq(nanDistance.ok, false, "NaN distance")
	local badJerk = Motion.sinusoidPeriod(1, 1, 1, -2)
	eq(badJerk.ok, false, "negative jerk")
	local zeroTime = Motion.transition(0, 1, 0, 0)
	eq(zeroTime.ok, false, "travel in zero time")
	local negative = Motion.transition(0, 0, 0, -1)
	eq(negative.ok, false, "negative duration")
	local l = limits()
	l.tiltAcceleration = 0
	local plan = Motion.planMove({ pan = 0, tilt = 0 }, { pan = 1, tilt = -1 }, l, 10)
	if plan.ok then
		error("zero acceleration cap gave a plan")
	end
	eq(plan.reason, ShowNames.Reason.InvalidInput, "plan reason")
	eq(plan.required, nil, "no required duration for invalid input")
	local tr = Motion.transition(0, 1, 0, 1)
	if tr.ok then
		eq(Motion.sample(tr.value, 0 / 0).ok, false, "NaN time")
	end
end)

test("the module is frozen", function()
	eq(table.isfrozen(Motion), true, "Motion frozen")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " show motion test(s) failed: " .. table.concat(failed, "; "))
end
