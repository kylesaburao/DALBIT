-- Offline tests for SeatPrompt's rules (sit on any seat, phase 5q) over stand-in seats and the shared Claims. Run from
-- the repo root:
--     luau studio/npc/tests/seatprompts.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. A stand-in seat is a
-- plain table with the fields the rules read (ClassName, Occupant, Disabled, Parent).
local SeatPrompt = require("../SeatPrompt")
local Claims = require("../Claims")

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	Claims.reset()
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

local PLACE = {} -- a stand-in parent: the seat is in the place
local function seat(fields: { [string]: any }?)
	local s = { ClassName = "Seat", Occupant = nil, Disabled = false, Parent = PLACE }
	for k, v in fields or {} do
		s[k] = v
	end
	return s
end
local function point(x: number, y: number, z: number)
	return { X = x, Y = y, Z = z }
end

-- ---------------------------------------------------------------- eligible
test("eligible: a Seat takes a prompt", function()
	eq(SeatPrompt.eligible(seat()), true)
end)

test("eligible: a VehicleSeat or a plain Part named Seat (an air taxi's) does not", function()
	eq(SeatPrompt.eligible({ ClassName = "VehicleSeat" }), false, "VehicleSeat")
	eq(SeatPrompt.eligible({ ClassName = "Part", Name = "Seat" }), false, "Part")
end)

-- ---------------------------------------------------------------- shown
test("shown: a free seat shows its prompt", function()
	eq(SeatPrompt.shown(seat()), true)
end)

test("shown: hidden while someone sits on it", function()
	eq(SeatPrompt.shown(seat({ Occupant = {} })), false)
end)

test("shown: hidden while an NPC holds it in Claims, shown again once freed", function()
	local s = seat()
	local party = {}
	Claims.claim(s, party)
	eq(SeatPrompt.shown(s), false, "claimed")
	Claims.release(s, party)
	eq(SeatPrompt.shown(s), true, "released")
end)

test("shown: any Claims owner hides it (a ClubLife dancer's record as much as a party)", function()
	local s = seat()
	Claims.claim(s, { name = "Dancer1" })
	eq(SeatPrompt.shown(s), false)
end)

test("shown: hidden while Disabled or out of the place", function()
	eq(SeatPrompt.shown(seat({ Disabled = true })), false, "disabled")
	local gone = seat()
	gone.Parent = nil
	eq(SeatPrompt.shown(gone), false, "unparented")
end)

test("shown: hidden while a prompt-sit slides toward it, not for other seats", function()
	local s, other = seat(), seat()
	local heading = { [s] = {} }
	eq(SeatPrompt.shown(s, heading), false, "heading")
	eq(SeatPrompt.shown(other, heading), true, "other")
end)

-- ---------------------------------------------------------------- within
test("within: at, inside and just past the limit", function()
	eq(SeatPrompt.within(point(0, 0, 0), point(3, 4, 0), 5), true, "exactly at")
	eq(SeatPrompt.within(point(0, 0, 0), point(3, 0, 0), 5), true, "inside")
	eq(SeatPrompt.within(point(0, 0, 0), point(3, 4, 0.1), 5), false, "past")
end)

test("within: height counts (a seat a floor below is out of reach)", function()
	eq(SeatPrompt.within(point(0, 20, 0), point(0, 0, 0), 12), false)
end)

-- ---------------------------------------------------------------- pathFree
test("pathFree: an empty, unreserved bench is free", function()
	eq(SeatPrompt.pathFree({ seat(), seat(), seat() }, {}), true)
end)

test("pathFree: another sitter on the way blocks it; the player's own seat does not", function()
	local me, them = {}, {}
	eq(SeatPrompt.pathFree({ seat(), seat({ Occupant = them }), seat() }, me), false, "someone on the way")
	eq(SeatPrompt.pathFree({ seat({ Occupant = me }), seat(), seat() }, me), true, "the player's own")
end)

test("pathFree: a seat on the way held in Claims or by another slide blocks it", function()
	local a, b, c = seat(), seat(), seat()
	Claims.claim(b, {})
	eq(SeatPrompt.pathFree({ a, b, c }, {}), false, "claimed")
	Claims.reset()
	eq(SeatPrompt.pathFree({ a, b, c }, {}, { [c] = {} }), false, "heading")
	eq(SeatPrompt.pathFree({ a, b, c }, {}, {}), true, "none")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
