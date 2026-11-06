--!strict
-- Offline tests of DoorHold (studio/club/DoorHold.luau): the first taker opens, the last giver lets go, a drop lets go once.
-- Run from the repo root:
--     luau studio/club/tests/doorhold.luau
local DoorHold = require("../DoorHold")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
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

local function harness(): (DoorHold.Hold, { opens: number, shuts: number })
	local n = { opens = 0, shuts = 0 }
	local hold = DoorHold.new(function()
		n.opens += 1
	end, function()
		n.shuts += 1
	end)
	return hold, n
end

test("one walker opens it and lets it go", function()
	local hold, n = harness()
	hold.take()
	eq(n.opens, 1, "opened")
	eq(hold.count(), 1, "one holds it")
	hold.give()
	eq(n.shuts, 1, "let go")
	eq(hold.count(), 0, "none holds it")
end)

test("two overlapping walkers share one hold, let go by the last", function()
	local hold, n = harness()
	hold.take()
	hold.take()
	eq(n.opens, 1, "opened once")
	hold.give()
	eq(n.shuts, 0, "the other still holds it")
	hold.give()
	eq(n.shuts, 1, "let go by the last")
end)

test("a door let go opens again for the next walker", function()
	local hold, n = harness()
	hold.take()
	hold.give()
	hold.take()
	eq(n.opens, 2, "opened again")
end)

test("a drop lets go once, and a give after it does nothing", function()
	local hold, n = harness()
	hold.take()
	hold.take()
	hold.drop()
	eq(n.shuts, 1, "let go once")
	hold.give()
	hold.drop()
	eq(n.shuts, 1, "nothing more")
	eq(hold.count(), 0, "none holds it")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
