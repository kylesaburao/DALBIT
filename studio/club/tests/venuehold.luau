--!strict
-- Offline tests of a show venue's house hold driven by its zone's hand (the pure module studio/club/VenueHold.luau): a hand calls
-- the stage's hold once with the music on air and the stands that make room, and lights the player's stands; the release lets go
-- and clears them; a repeat of either does nothing. Run from the repo root:
--     luau studio/club/tests/venuehold.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local MixShowStands = require("../../services/ReplicatedStorage/DalbitMix/MixShowStands")
local VenueHold = require("../VenueHold")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local success, err = pcall(function()
		fn()
	end)
	if success then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a: any, b: any, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

type Spot = { stand: number, room: { number }, back: number }
type Call = { on: boolean, source: (() -> ())?, spot: Spot? }

local LIT = { 2, 3 }
local SPOT: Spot = { stand = 2, room = LIT, back = 1.5 }
local function source() end

local function rig(): (VenueHold.Hold, { Call }, { string? })
	local calls: { Call } = {}
	local written: { string? } = {}
	local hold = VenueHold.new({
		hold = function(on: boolean, s: (() -> ())?, spot: Spot?)
			table.insert(calls, { on = on, source = s, spot = spot })
		end,
		source = source,
		spot = SPOT,
		lit = LIT,
		stands = function(value: string?)
			table.insert(written, value or false :: any)
		end,
		encode = MixShowStands.encode,
	})
	return hold, calls, written
end

test("a hand holds the stage with the source and the spot, and lights the player's stands (catches no hold)", function()
	local hold, calls, written = rig()
	hold.handed(true)
	eq(#calls, 1, "one hold")
	eq(calls[1].on, true, "on")
	eq(calls[1].source, source, "the music on air")
	eq(calls[1].spot, SPOT, "the stands that make room")
	eq(written[1], MixShowStands.encode(LIT), "both stands lit, in ShowStands' encoding")
	local stands = MixShowStands.decode(written[1])
	eq(stands ~= nil and stands[1] == 2 and stands[2] == 3, true, "the value reads back as stands 2 and 3")
	eq(hold.held(), true, "held")
end)

test("the release lets go and clears the stands (catches a stage held after the turn)", function()
	local hold, calls, written = rig()
	hold.handed(true)
	hold.handed(false)
	eq(#calls, 2, "a hold and a release")
	eq(calls[2].on, false, "off")
	eq(calls[2].source, nil, "no source")
	eq(written[2], false, "the stands cleared")
	eq(hold.held(), false, "not held")
end)

test("a repeat of the same hand does nothing (catches a hold walked again on every attribute write)", function()
	local hold, calls = rig()
	hold.handed(false)
	eq(#calls, 0, "no release before a hold")
	hold.handed(true)
	hold.handed(true)
	eq(#calls, 1, "one hold")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("venuehold: " .. table.concat(failed, ", "))
end
