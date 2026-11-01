--!strict
-- Offline tests for the loading screen's ready rule (studio/first/LoadingRules.luau): loaded and a Humanoid that
-- stands on a floor or sits in a seat. Run from the repo root:
--     luau studio/first/tests/loading_rules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local LoadingRules = require("../LoadingRules")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local err: string? = nil
	local ok = xpcall(fn, function(e: unknown)
		err = tostring(e)
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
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

local function ready(loaded: boolean, hasHumanoid: boolean, onFloor: boolean, seated: boolean): boolean
	return LoadingRules.ready({ loaded = loaded, hasHumanoid = hasHumanoid, onFloor = onFloor, seated = seated })
end

test("standing on a floor: ready", function()
	eq(ready(true, true, true, false), true, "loaded, on a floor")
end)

test("seated in the air: ready", function()
	eq(ready(true, true, false, true), true, "loaded, seated, FloorMaterial Air")
	eq(ready(true, true, true, true), true, "loaded, seated, on a floor")
end)

test("in the air, not seated: not ready", function()
	eq(ready(true, true, false, false), false, "loaded, falling")
end)

test("not loaded: not ready", function()
	eq(ready(false, true, true, false), false, "on a floor")
	eq(ready(false, true, false, true), false, "seated")
end)

test("no humanoid: not ready", function()
	eq(ready(true, false, false, false), false, "no humanoid")
	eq(ready(true, false, true, true), false, "no humanoid, whatever the floor and seat say")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("loading_rules: " .. #failed .. " failed: " .. table.concat(failed, ", "))
end
