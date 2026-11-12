--!strict
-- Offline test of one cook's step progress (DalbitLine/LineSteps.luau). Every band and share is read from LineConfig, so
-- the expectations move with it. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitLine/tests/linesteps.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local LineConfig = require("../LineConfig")
local LineNames = require("../LineNames")
local LineRules = require("../LineRules")
local LineSteps = require("../LineSteps")

local Mark, Step = LineNames.Mark, LineNames.Step
local passed, failed = 0, {}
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
local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

local COOK = 45 -- a dish's cook seconds: the test's own number
local T0 = 100
local SLICE, ADD, FRY = "Slice", "Add", "Fry" -- untimed steps: any name LineConfig.Kinds does not list
local function dish(steps: { string }, cook: number?): LineSteps.State
	return LineSteps.new({ ticket = 1, steps = steps, cookSeconds = cook }, T0)
end
local function greenHold(step: string): number
	local b = LineConfig.Holds[step]
	return (b.greenFrom + b.greenTo) / 2
end

test("SIMMER released early returns false and keeps the step (a cancel must not advance)", function()
	local s = dish({ Step.Simmer })
	local b = LineConfig.Holds[Step.Simmer]
	eq(LineSteps.hold(s, Step.Simmer, T0), true, "hold")
	eq(LineSteps.press(s, Step.Simmer, T0 + b.greenFrom - 0.1), false, "early")
	eq(LineSteps.current(s), Step.Simmer, "still current")
	eq(LineSteps.done(s), false, "not done")
	eq(s.holdStart, nil, "hold cleared")
end)

test("a held SIMMER inside green gives a PERFECT dish", function()
	local s = dish({ Step.Simmer })
	LineSteps.hold(s, Step.Simmer, T0)
	eq(LineSteps.press(s, Step.Simmer, T0 + greenHold(Step.Simmer)), true, "press")
	eq(LineSteps.done(s), true, "done")
	eq(LineSteps.mark(s), Mark.Perfect, "mark")
end)

test("a missing hold-begin still completes as PLAIN (a lost event never blocks a dish)", function()
	local s = dish({ Step.Simmer })
	eq(LineSteps.press(s, Step.Simmer, T0 + 1), true, "press")
	eq(LineSteps.done(s), true, "done")
	eq(LineSteps.mark(s), Mark.Plain, "mark")
end)

test("unhold forgets the hold start: the next press with no fresh hold is PLAIN, not one long hold", function()
	-- catches a hold the server ended ungraded (LineHooks.holdEnded) leaving its start behind to grade a later press
	local s = dish({ Step.Simmer })
	local b = LineConfig.Holds[Step.Simmer]
	eq(LineSteps.hold(s, Step.Simmer, T0), true, "hold")
	LineSteps.unhold(s)
	eq(s.holdStart, nil, "hold start forgotten")
	eq(LineSteps.current(s), Step.Simmer, "the step stays current")
	eq(LineSteps.press(s, Step.Simmer, T0 + b.amberTo * 10), true, "a later press with no hold")
	eq(LineSteps.mark(s), Mark.Plain, "graded as no hold, not a long one")
end)

test("hold on a non-current or unheld step is ignored", function()
	local s = dish({ Step.Plate, Step.Simmer })
	eq(LineSteps.hold(s, Step.Simmer, T0), false, "not current")
	eq(LineSteps.hold(s, Step.Plate, T0), false, "not held")
	eq(s.holdStart, nil, "no hold start")
end)

test("a FRY to FLIP gap is graded by flipMark", function()
	local flipAt = T0 + LineConfig.FlipShares.DoneAt * COOK + 0.5
	local s = dish({ Step.Simmer, Step.Flip }, COOK)
	LineSteps.press(s, Step.Simmer, T0)
	-- the previous press (T0) is the FRY time
	eq(LineSteps.press(s, Step.Flip, flipAt), true, "press")
	eq(LineSteps.mark(s), LineRules.dishMark({ Mark.Plain, LineRules.flipMark(T0, flipAt, COOK) }), "mark")
	local f = dish({ SLICE, Step.Flip }, COOK)
	LineSteps.press(f, SLICE, T0)
	LineSteps.press(f, Step.Flip, flipAt)
	eq(LineSteps.mark(f), LineRules.flipMark(T0, flipAt, COOK), "flip only")
end)

test("FLIP with no cook seconds or no previous press is PLAIN", function()
	local a = dish({ FRY, Step.Flip })
	LineSteps.press(a, FRY, T0)
	LineSteps.press(a, Step.Flip, T0 + COOK / 2)
	eq(LineSteps.mark(a), Mark.Plain, "no cookSeconds")
	local b = dish({ Step.Flip }, COOK)
	LineSteps.press(b, Step.Flip, T0 + COOK / 2)
	eq(LineSteps.mark(b), Mark.Plain, "no previous press")
end)

test("a ring tap with lead shifts the phase", function()
	local ring = LineConfig.Rings[Step.Plate]
	-- arrives one period plus a bit past the green band's end; the lead pulls it back into green
	local green = (ring.greenFrom + ring.greenTo) / 2
	local lead = 0.2
	local at = T0 + green * ring.period + lead
	local early = dish({ Step.Plate })
	LineSteps.press(early, Step.Plate, at, lead)
	eq(LineSteps.mark(early), Mark.Perfect, "with lead")
	local late = dish({ Step.Plate })
	LineSteps.press(late, Step.Plate, at + ring.period * (1 - green) + ring.period * 0.1)
	eq(LineSteps.mark(late), Mark.Plain, "wrapped to start of cycle, no lead")
end)

test("a wrong-step press is refused and changes nothing", function()
	local s = dish({ Step.Plate, Step.Scoop })
	eq(LineSteps.press(s, Step.Scoop, T0 + 1), false, "wrong step")
	eq(LineSteps.current(s), Step.Plate, "still plate")
	eq(#s.marks, 0, "no marks")
end)

test("a dish of only plain taps marks nil and advances since", function()
	local s = dish({ SLICE, ADD })
	eq(LineSteps.press(s, SLICE, T0 + 2), true, "slice")
	local step, since = LineSteps.current(s)
	eq(step, ADD, "next")
	eq(since, T0 + 2, "since")
	LineSteps.press(s, ADD, T0 + 3)
	eq(LineSteps.done(s), true, "done")
	eq(LineSteps.current(s), nil, "no current")
	eq(LineSteps.mark(s), nil, "no mark")
end)

test("a mixed dish marks per dishMark", function()
	local s = dish({ SLICE, Step.Simmer, Step.Steam })
	LineSteps.press(s, SLICE, T0)
	LineSteps.hold(s, Step.Simmer, T0)
	LineSteps.press(s, Step.Simmer, T0 + greenHold(Step.Simmer))
	local t = T0 + 10
	LineSteps.hold(s, Step.Steam, t)
	LineSteps.press(s, Step.Steam, t + LineConfig.Holds[Step.Steam].amberTo)
	eq(LineSteps.mark(s), LineRules.dishMark({ Mark.Perfect, Mark.Good }), "mark")
	eq(LineSteps.mark(s), Mark.Good, "good")
end)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
