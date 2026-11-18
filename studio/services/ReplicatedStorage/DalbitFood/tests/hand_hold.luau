--!strict
-- Offline tests for the held press with a hot piece out (ReplicatedStorage/DalbitFood/HandHold.luau): released before the
-- hold length it is a bite, held to it a blow at once, nothing after a blow's release, and one input's hold. Run from the
-- repo root:
--     luau studio/services/ReplicatedStorage/DalbitFood/tests/hand_hold.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The hold length is the
-- tests' own (not Kit's).
local HandHold = require("../HandHold")
local ToolNames = require("../ToolNames")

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

local ACT = ToolNames.ACT
local HOLD, CLICK, TAP = 0.5, "Click", "Tap"

test("released before the hold length is a bite of the tool's kind", function()
	local h = HandHold.new(HOLD)
	h:begin(CLICK, "Piece", 10)
	eq(h:step(10.2), nil, "still waiting")
	local r = h:release(CLICK, 10.4)
	assert(r ~= nil, "a use")
	eq(r.act, ACT.Use)
	eq(r.kind, "Piece")
	eq(h:active(), false, "the hold is over")
end)

test("held to the hold length blows once, at once", function()
	local h = HandHold.new(HOLD)
	h:begin(CLICK, "Piece", 10)
	local r = h:step(10.5)
	assert(r ~= nil, "a blow")
	eq(r.act, ACT.Blow)
	eq(r.kind, "Piece")
	eq(h:step(11), nil, "one blow per hold")
end)

test("the release after a blow does nothing", function()
	local h = HandHold.new(HOLD)
	h:begin(CLICK, "Piece", 10)
	h:step(10.6)
	eq(h:release(CLICK, 12), nil)
	eq(h:active(), false)
end)

test("a release past the hold length that no step saw is no bite", function()
	local h = HandHold.new(HOLD)
	h:begin(CLICK, "Piece", 10)
	eq(h:release(CLICK, 11), nil, "late: no bite")
end)

test("another input's release leaves the hold alone", function()
	local h = HandHold.new(HOLD)
	h:begin(CLICK, "Piece", 10)
	eq(h:release(TAP, 10.1), nil)
	eq(h:active(), true)
	local r = h:release(CLICK, 10.2)
	assert(r ~= nil, "its own release")
	eq(r.act, ACT.Use)
end)

test("no hold: nothing to step or release; cancel drops one", function()
	local h = HandHold.new(HOLD)
	eq(h:step(1), nil)
	eq(h:release(CLICK, 1), nil)
	h:begin(CLICK, "Piece", 1)
	h:cancel()
	eq(h:active(), false)
	eq(h:release(CLICK, 1.1), nil)
end)

test("a new hold after a finished one starts clean", function()
	local h = HandHold.new(HOLD)
	h:begin(CLICK, "Piece", 10)
	h:step(10.6)
	h:release(CLICK, 10.7)
	h:begin(CLICK, "Piece", 20)
	eq(h:step(20.1), nil)
	local r = h:release(CLICK, 20.2)
	assert(r ~= nil)
	eq(r.act, ACT.Use)
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
