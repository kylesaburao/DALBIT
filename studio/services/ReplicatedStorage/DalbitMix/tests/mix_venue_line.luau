--!strict
-- Offline test of the rules across the venues' DJ lines (DalbitMix/MixVenueLine.luau, brief 61 items 147 and 148): a request goes
-- to the venue whose line holds the player, else the one they stand in, else the first; joining one line leaves any other line the
-- player waits in, and is refused while they hold a turn elsewhere. Each test names the failure it catches. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_venue_line.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixLineNames = require("../MixLineNames")
local MixNames = require("../MixNames")
local MixVenueLine = require("../MixVenueLine")
local MixVenueNames = require("../MixVenueNames")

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

local HALL, STADIUM = MixVenueNames.Id.Hall, MixVenueNames.Id.Hanmadang
local ORDER: { MixVenueNames.VenueId } = { HALL, STADIUM }
local Phase, LineState = MixLineNames.SeatPhase, MixNames.LineState

test("a request goes to the venue whose line holds the player, wherever they stand", function()
	local held = function(venue: MixVenueNames.VenueId): boolean
		return venue == STADIUM
	end
	expect(MixVenueLine.venueOf(ORDER, held, HALL) == STADIUM, "the holding line wins over where they stand")
end)

test("no line holds them: the venue they stand in, else the first venue", function()
	local none = function(_venue: MixVenueNames.VenueId): boolean
		return false
	end
	expect(MixVenueLine.venueOf(ORDER, none, STADIUM) == STADIUM, "the venue they stand in")
	expect(MixVenueLine.venueOf(ORDER, none, nil) == HALL, "out of every venue: the first, as the hall always took it")
	expect(MixVenueLine.venueOf({ HALL }, none, STADIUM) == HALL, "a venue that is not built is not a target")
	expect(MixVenueLine.venueOf({}, none, nil) == nil, "no venue built: none")
end)

test("holds: any line state or a seat that is not Off", function()
	expect(not MixVenueLine.holds({ venue = HALL, state = nil, phase = Phase.Off }), "a stranger")
	expect(MixVenueLine.holds({ venue = HALL, state = LineState.Waiting, phase = Phase.Off }), "waiting")
	expect(MixVenueLine.holds({ venue = HALL, state = nil, phase = Phase.Ending }), "a seat still ending")
end)

test("joining leaves the line the player waits in elsewhere", function()
	local join = MixVenueLine.join(STADIUM, {
		{ venue = HALL, state = LineState.Waiting, phase = Phase.Off },
		{ venue = STADIUM, state = nil, phase = Phase.Off },
	})
	expect(join.refusedBy == nil, "not refused")
	expect(#join.leave == 1 and join.leave[1] == HALL, "the hall's line is left first")
	local fresh = MixVenueLine.join(HALL, { { venue = STADIUM, state = nil, phase = Phase.Off } })
	expect(fresh.refusedBy == nil and #fresh.leave == 0, "in no other line: nothing to leave")
end)

test("joining is refused while the player holds a turn at another venue", function()
	local onDecks = MixVenueLine.join(STADIUM, { { venue = HALL, state = LineState.OnDecks, phase = Phase.Off } })
	expect(onDecks.refusedBy == HALL and #onDecks.leave == 0, "on the hall's decks")
	local seated = MixVenueLine.join(STADIUM, { { venue = HALL, state = nil, phase = Phase.Seated } })
	expect(seated.refusedBy == HALL, "seated at the hall")
	local own = MixVenueLine.join(HALL, { { venue = HALL, state = LineState.OnDecks, phase = Phase.Seated } })
	expect(own.refusedBy == nil, "the venue's own line decides for itself")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mix_venue_line: " .. table.concat(failed, ", "))
end
