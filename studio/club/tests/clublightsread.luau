-- Offline tests for ClubLightsRead (studio/club/client/ClubLightsRead.luau): ClubLightsRig's typed attribute reads.
-- Run from the repo root:
--     luau studio/club/tests/clublightsread.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Read = require("../client/ClubLightsRead")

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

test("number keeps a number, drops everything else", function()
	same(Read.number(3.5), 3.5, "number")
	same(Read.number(0), 0, "zero")
	same(Read.number("3"), nil, "string")
	same(Read.number(true), nil, "boolean")
	same(Read.number(nil), nil, "nil")
end)

test("text keeps a string, drops everything else", function()
	same(Read.text("a=1"), "a=1", "string")
	same(Read.text(""), "", "empty string")
	same(Read.text(2), nil, "number")
	same(Read.text(nil), nil, "nil")
end)

test("published types each field on its own", function()
	local p = Read.published("K", 5, 9)
	same(p.kind, "K", "kind")
	same(p.at, 5, "at")
	same(p.untilAt, 9, "until")
	local q = Read.published(7, "5", nil)
	same(q.kind, nil, "kind not a string")
	same(q.at, nil, "at not a number")
	same(q.untilAt, nil, "until nil")
	local r = Read.published("K", nil, 9)
	same(r.kind, "K", "kind alone")
	same(r.at, nil, "no at")
	same(r.untilAt, 9, "until alone")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
