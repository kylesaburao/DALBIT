--!strict
-- Offline tests for the indoor haze (studio/sky/client/IndoorHaze.luau) with a fake sky mask: a roof over x 0..10.
-- Run from the repo root:
--     luau studio/sky/tests/indoorhaze.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local IndoorHaze = require("../client/IndoorHaze")
local WeatherConfig = require("../client/WeatherConfig")

local passed = 0
local failed: { string } = {}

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

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local ROOF_X0, ROOF_X1, EASE_S = 0, 10, 2
local function covered(x: number): boolean -- the fake mask's lookup
	return x >= ROOF_X0 and x <= ROOF_X1
end

test("a first look shows the target: none indoors, all outdoors", function()
	near(IndoorHaze.toward(nil, covered(5), 0.1, EASE_S), 0, "under the roof")
	near(IndoorHaze.toward(nil, covered(20), 0.1, EASE_S), 1, "in the open")
end)

test("walking in eases the haze out, walking out eases it back, never faster than 1/easeS", function()
	local shown: number? = 1
	local x = 20
	for _ = 1, 100 do -- walk in at 1 stud per 0.1 s, then out
		x = math.max(x - 0.5, 5)
		local nextShown = IndoorHaze.toward(shown, covered(x), 0.1, EASE_S)
		assert(shown ~= nil and math.abs(nextShown - shown) <= 0.1 / EASE_S + 1e-9, "step too large")
		shown = nextShown
	end
	near(shown :: number, 0, "fully out under the roof")
	for _ = 1, 100 do
		shown = IndoorHaze.toward(shown, false, 0.1, EASE_S)
	end
	near(shown :: number, 1, "fully back in the open")
	near(IndoorHaze.toward(0.5, true, -3, EASE_S), 0.5, "no step back in time")
end)

test("regular and sparse weather evaluations use the same elapsed time", function()
	local function after(schedule: { number }): number
		local shown, last = 1, 0
		for _, t in schedule do
			shown = IndoorHaze.toward(shown, true, t - last, EASE_S)
			last = t
		end
		return shown
	end
	near(after({ 0.25, 0.5, 0.75, 1 }), after({ 1 }), "equal elapsed time")
	near(after({ 0.1, EASE_S }), 0, "full transition")
end)

test("the factor takes the haze to its indoor scale and no further", function()
	local scale = WeatherConfig.Indoor.Scale.Atmosphere.Haze
	near(IndoorHaze.factor(scale, 1), 1, "outdoors")
	near(IndoorHaze.factor(scale, 0), scale, "indoors")
	near(IndoorHaze.factor(scale, 0.5), (1 + scale) / 2, "half way")
	near(IndoorHaze.factor(scale, 7), 1, "clamped")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
