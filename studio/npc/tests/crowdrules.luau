-- Offline tests for the crowd level's rule (CrowdRules, Crowd's validation): a known level passes, anything else is
-- refused, and a refused or missing value reads as the default. The levels here are the test's own, not Kit's.
-- Run from the repo root: luau studio/npc/tests/crowdrules.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local CrowdRules = require("../CrowdRules")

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

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local SCALE = { Quiet = 0.25, Usual = 1, Packed = 3 }
local DEFAULT = "Usual"

test("level: every level of the scale passes as itself", function()
	for level in SCALE do
		eq(CrowdRules.level(level, SCALE), level, level)
	end
end)

test("level: an unknown name, a wrong case, an empty string and a non-string are refused", function()
	eq(CrowdRules.level("Heaving", SCALE), nil, "unknown")
	eq(CrowdRules.level("quiet", SCALE), nil, "case")
	eq(CrowdRules.level("", SCALE), nil, "empty")
	eq(CrowdRules.level(1, SCALE), nil, "number")
	eq(CrowdRules.level(true, SCALE), nil, "boolean")
	eq(CrowdRules.level(nil, SCALE), nil, "nil")
	eq(CrowdRules.level({}, SCALE), nil, "table")
end)

test("read: a level reads as itself; missing or unknown reads as the default", function()
	eq(CrowdRules.read("Packed", SCALE, DEFAULT), "Packed", "known")
	eq(CrowdRules.read(nil, SCALE, DEFAULT), DEFAULT, "missing")
	eq(CrowdRules.read("Heaving", SCALE, DEFAULT), DEFAULT, "unknown")
	eq(CrowdRules.read(0.25, SCALE, DEFAULT), DEFAULT, "a factor, not a level")
end)

test("the module is frozen", function()
	eq(table.isfrozen(CrowdRules), true, "frozen")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("crowdrules: " .. table.concat(failed, "; "))
end
