--!strict
-- Offline test of the players' venues (DalbitMix/MixVenuePresence.luau, brief 61 items 147 and 148): the first venue in order whose
-- test holds is the player's, and a change of venue is one event, fired exactly once per change and never on a stay; a player who
-- left the server is forgotten without one. Each test names the failure it catches. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitMix/tests/mix_venue_presence.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixVenueNames = require("../../../ReplicatedStorage/DalbitMix/MixVenueNames")
local MixVenuePresence = require("../MixVenuePresence")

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
local function expect(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end

type VenueId = MixVenueNames.VenueId
local HALL, STADIUM = MixVenueNames.Id.Hall, MixVenueNames.Id.Hanmadang
local ORDER: { VenueId } = { HALL, STADIUM }

test("venueAt: the first venue in order whose test holds, nil in none", function()
	expect(MixVenuePresence.venueAt(ORDER, function(venue)
		return venue == STADIUM
	end) == STADIUM, "the stadium")
	expect(MixVenuePresence.venueAt(ORDER, function(_venue)
		return true
	end) == HALL, "both hold: the first")
	expect(MixVenuePresence.venueAt(ORDER, function(_venue)
		return false
	end) == nil, "none")
end)

test("changed fires exactly once per change, never on a stay", function()
	local presence = MixVenuePresence.new()
	local heard: { string } = {}
	presence.connect(function(player: number, from: VenueId?, to: VenueId?)
		table.insert(heard, string.format("%d:%s>%s", player, tostring(from), tostring(to)))
	end)
	presence.set(1, nil)
	expect(#heard == 0, "out of every venue from the start: no change")
	presence.set(1, HALL)
	presence.set(1, HALL)
	expect(#heard == 1 and heard[1] == "1:nil>Hall", "entering the hall once, staying silent")
	presence.set(1, STADIUM)
	expect(#heard == 2 and heard[2] == "1:Hall>Hanmadang", "one event straight from venue to venue")
	presence.set(1, nil)
	presence.set(1, nil)
	expect(#heard == 3 and heard[3] == "1:Hanmadang>nil", "leaving a music area is one event, from ~= nil")
	expect(presence.of(1) == nil, "in none")
	presence.set(2, HALL)
	expect(#heard == 4 and heard[4] == "2:nil>Hall" and presence.of(2) == HALL, "each player on their own")
end)

test("forget drops a player without an event; a removed listener hears nothing", function()
	local presence = MixVenuePresence.new()
	local count = 0
	local stop = presence.connect(function(_player: number, _from: VenueId?, _to: VenueId?)
		count += 1
	end)
	presence.set(1, HALL)
	presence.forget(1)
	expect(count == 1 and presence.of(1) == nil, "forgotten silently")
	stop()
	presence.set(1, STADIUM)
	expect(count == 1, "the removed listener is not called")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mix_venue_presence: " .. table.concat(failed, ", "))
end
