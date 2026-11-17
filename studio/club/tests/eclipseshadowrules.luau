-- Offline tests for EclipseShadowRules (studio/club/client/EclipseShadowRules.luau): EclipseShadow's per-frame
-- decisions. Run from the repo root:
--     luau studio/club/tests/eclipseshadowrules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Rules = require("../client/EclipseShadowRules")

local PER_MINUTE = 60

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function same(a: any, b: any, what: string)
	if a ~= b then
		error(what .. ": got " .. tostring(a) .. ", want " .. tostring(b), 2)
	end
end

test("reduceMotion needs a name and the flag exactly true", function()
	same(Rules.reduceMotion("Calm", true), true, "name and flag")
	same(Rules.reduceMotion("Calm", false), false, "flag false")
	same(Rules.reduceMotion("Calm", nil), false, "flag absent")
	same(Rules.reduceMotion("Calm", 1), false, "flag not a boolean")
	same(Rules.reduceMotion(nil, true), false, "no name")
	same(Rules.reduceMotion(5, true), false, "name not a string")
end)

test("beatGap prefers the given tempo, then the logged one, else 0", function()
	same(Rules.beatGap(120, 60, PER_MINUTE), PER_MINUTE / 120, "given wins")
	same(Rules.beatGap(nil, 90, PER_MINUTE), PER_MINUTE / 90, "logged")
	same(Rules.beatGap(nil, nil, PER_MINUTE), 0, "none")
end)

test("ready steps a plain track, waits for a TrackData track's warm-up", function()
	same(Rules.ready(false, nil), true, "no TrackData")
	same(Rules.ready(false, false), true, "no TrackData ignores warmed")
	same(Rules.ready(true, nil), nil, "not yet warmed")
	same(Rules.ready(true, true), true, "prepared")
	same(Rules.ready(true, false), false, "prepare raised")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
