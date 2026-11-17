--!strict
-- Offline tests for ProfileGrantMemory (the stored entry ids: `grants` and `refusals`). Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitProfile/tests/grant_memory.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The memory size is the
-- tests' own. The merge's use (a refused payment refused again) is tested in tests/profile.luau.
local ProfileGrantMemory = require("../ProfileGrantMemory")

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
local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local MEMORY = 2

test("decode: the text ids of both lists in order; a missing or wrong list is empty", function()
	local p: ProfileGrantMemory.Lists = { grants = {}, refusals = {} }
	local mixed: { unknown } = { "a", 5, "b" }
	ProfileGrantMemory.decode({ grants = mixed, refusals = "x" }, p)
	eq(table.concat(p.grants, ","), "a,b", "grants: strings in order")
	eq(#p.refusals, 0, "refusals: not a list")
	local withFalse: { unknown } = { "r1", false, "r2" }
	ProfileGrantMemory.decode({ refusals = withFalse }, p)
	eq(#p.grants, 0, "grants: missing")
	eq(table.concat(p.refusals, ","), "r1,r2", "refusals: strings in order")
end)

test("trim: each list keeps its newest ids", function()
	local p: ProfileGrantMemory.Lists = { grants = { "g1", "g2", "g3" }, refusals = { "r1", "r2", "r3", "r4" } }
	ProfileGrantMemory.trim(p, MEMORY)
	eq(table.concat(p.grants, ","), "g2,g3", "grants")
	eq(table.concat(p.refusals, ","), "r3,r4", "refusals")
	local short: ProfileGrantMemory.Lists = { grants = { "g1" }, refusals = {} }
	ProfileGrantMemory.trim(short, MEMORY)
	eq(table.concat(short.grants, ","), "g1", "under the memory: kept whole")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
