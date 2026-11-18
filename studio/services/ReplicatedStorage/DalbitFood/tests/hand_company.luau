--!strict
-- Offline tests for who else sits at the eater's table (ReplicatedStorage/DalbitFood/HandCompany.luau). Run from the repo
-- root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/hand_company.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local HandCompany = require("../HandCompany")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local result = table.pack(pcall(fn))
	local ok, err = result[1], result[2]
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

test("eating alone: no company", function()
	eq(HandCompany.others({ "ann" }, "ann"), false)
	eq(HandCompany.others({}, "ann"), false, "no occupied seat at all")
end)

test("another diner at the table is company, a player or an NPC", function()
	eq(HandCompany.others({ "ann", "bo" }, "ann"), true)
	eq(HandCompany.others({ "Waiter7" }, "ann"), true, "self not seated here")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
