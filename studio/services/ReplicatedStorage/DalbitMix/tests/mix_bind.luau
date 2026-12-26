--!strict
-- Offline test of which venue a client's player DJ parts bind to (DalbitMix/MixBind.luau, brief 61 items 140 and 146 to 148): the
-- venue whose decks the player owns a deck of, else the venue whose line holds them (LineVenue), else the venue they stand in, else
-- the venue bound now, else the first (the hall). With the hall alone enabled every input binds the hall; with all three (the
-- order mix_venues checks MixVenues.enabled gives, MixBound's), ECLIPSE's room, line and decks bind ECLIPSE. Each test names the
-- failure it catches. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_bind.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MusicBinding = require("../../../../sound/client/MusicBinding")
local MixBind = require("../MixBind")
local MixVenueNames = require("../MixVenueNames")

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
		fn()
		return nil
	end)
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

local HALL, STADIUM, CLUB = MixVenueNames.Id.Hall, MixVenueNames.Id.Hanmadang, MixVenueNames.Id.Eclipse
local BOTH: { MixVenueNames.VenueId } = { HALL, STADIUM }
local ALL: { MixVenueNames.VenueId } = { HALL, STADIUM, CLUB } -- MixVenues' enabled order
local HALL_ONLY: { MixVenueNames.VenueId } = { HALL }
local NOBODY: { [string]: boolean } = {}

local function seen(owns: { [string]: boolean }, lineVenue: unknown, area: unknown, bound: string?): MixBind.Seen
	return { owns = owns, lineVenue = lineVenue, area = area, bound = bound }
end

test("the hall alone: every input binds the hall (the hall unchanged)", function()
	for _, area in { nil, HALL, STADIUM, true, 3 } :: { unknown } do
		for _, lineVenue in { nil, HALL, STADIUM } :: { unknown } do
			for _, owns in { NOBODY, { [HALL] = true }, { [STADIUM] = true } } do
				local got = MixBind.choose(HALL_ONLY, seen(owns, lineVenue, area, HALL))
				expect(got == HALL, "bound " .. tostring(got) .. " for area " .. tostring(area))
			end
		end
	end
end)

test("standing in a venue binds it; out of every venue keeps the venue bound, else the first, the hall", function()
	expect(MixBind.choose(BOTH, seen(NOBODY, nil, STADIUM, nil)) == STADIUM, "in HANMADANG")
	expect(MixBind.choose(BOTH, seen(NOBODY, nil, HALL, STADIUM)) == HALL, "back in the hall")
	expect(MixBind.choose(BOTH, seen(NOBODY, nil, nil, STADIUM)) == STADIUM, "out of every venue: still HANMADANG")
	expect(MixBind.choose(BOTH, seen(NOBODY, nil, nil, nil)) == HALL, "out of every venue, none bound: the hall")
end)

test("a turn's end at HANMADANG keeps HANMADANG while the area attribute is still cleared", function()
	-- on the decks: the server clears the area; the turn ends: the deck and the line state go first, the area comes next tick
	local onDecks = MixBind.choose(BOTH, seen({ [STADIUM] = true }, STADIUM, nil, STADIUM))
	local ended = MixBind.choose(BOTH, seen(NOBODY, nil, nil, onDecks))
	local nextTick = MixBind.choose(BOTH, seen(NOBODY, nil, STADIUM, ended))
	expect(onDecks == STADIUM and ended == STADIUM and nextTick == STADIUM, "the binding flapped to the hall")
end)

test("an area value that names no enabled venue reads as none", function()
	expect(MixBind.choose(BOTH, seen(NOBODY, nil, MixVenueNames.Id.Eclipse, nil)) == HALL, "a venue not enabled")
	expect(MixBind.choose(BOTH, seen(NOBODY, nil, true, nil)) == HALL, "a boolean")
	expect(MixBind.choose(BOTH, seen(NOBODY, nil, true, STADIUM)) == STADIUM, "a boolean keeps the binding")
	expect(MixBind.choose(HALL_ONLY, seen(NOBODY, nil, STADIUM, nil)) == HALL, "HANMADANG while it is off")
end)

test("owning a deck binds that venue wherever the area says (the attribute is cleared on the decks)", function()
	expect(MixBind.choose(BOTH, seen({ [STADIUM] = true }, STADIUM, nil, STADIUM)) == STADIUM, "on HANMADANG's decks")
	expect(MixBind.choose(BOTH, seen({ [STADIUM] = true }, nil, HALL, HALL)) == STADIUM, "owning beats standing")
	expect(MixBind.choose(BOTH, seen({ [HALL] = true }, HALL, STADIUM, STADIUM)) == HALL, "on the hall's decks")
end)

test("the venue whose line holds the player binds it (catches a line's HUD on the wrong venue)", function()
	expect(MixBind.choose(BOTH, seen(NOBODY, STADIUM, nil, STADIUM)) == STADIUM, "queued at HANMADANG, walked out")
	expect(MixBind.choose(BOTH, seen(NOBODY, HALL, STADIUM, STADIUM)) == HALL, "queued at the hall, in HANMADANG")
	expect(MixBind.choose(BOTH, seen(NOBODY, HALL, STADIUM, nil)) == HALL, "joined the hall's line from HANMADANG")
	expect(MixBind.choose(BOTH, seen(NOBODY, nil, STADIUM, HALL)) == STADIUM, "out of the line: where they stand")
	expect(MixBind.choose(BOTH, seen(NOBODY, STADIUM, HALL, nil)) == STADIUM, "queued at HANMADANG, in the hall")
end)

test("a LineVenue that names no enabled venue reads as none", function()
	expect(MixBind.choose(BOTH, seen(NOBODY, MixVenueNames.Id.Eclipse, STADIUM, nil)) == STADIUM, "a venue not enabled")
	expect(MixBind.choose(BOTH, seen(NOBODY, true, nil, STADIUM)) == STADIUM, "a boolean")
	expect(MixBind.choose(HALL_ONLY, seen(NOBODY, STADIUM, nil, nil)) == HALL, "HANMADANG's line while it is off")
end)

test(
	"ECLIPSE enabled: its room, its line and its decks bind it (catches the club's DJ parts left on another venue)",
	function()
		expect(MixBind.choose(ALL, seen(NOBODY, nil, CLUB, nil)) == CLUB, "standing in ECLIPSE's room")
		expect(MixBind.choose(ALL, seen(NOBODY, nil, CLUB, HALL)) == CLUB, "walked from the hall into ECLIPSE")
		expect(MixBind.choose(ALL, seen(NOBODY, nil, nil, CLUB)) == CLUB, "out of every venue: still ECLIPSE")
		expect(MixBind.choose(ALL, seen(NOBODY, CLUB, HALL, HALL)) == CLUB, "queued at ECLIPSE, in the hall")
		expect(MixBind.choose(ALL, seen({ [CLUB] = true }, CLUB, nil, CLUB)) == CLUB, "on ECLIPSE's decks")
		expect(MixBind.choose(ALL, seen(NOBODY, nil, STADIUM, CLUB)) == STADIUM, "walked from ECLIPSE into HANMADANG")
	end
)

test("no venue enabled binds none", function()
	expect(MixBind.choose({}, seen(NOBODY, HALL, HALL, HALL)) == nil, "bound with no venue")
end)

test("a hall queue keeps controls while staggered handoffs independently own their graphs", function()
	local bound = MixBind.choose(ALL, seen(NOBODY, HALL, CLUB, nil))
	local live: { [string]: number } = {}
	local callbacks: { [number]: () -> boolean } = {}
	local builds = 0
	local function slot(id: string)
		return MusicBinding.venue(function(config: number, current: () -> boolean)
			expect(live[id] == nil, "duplicate " .. id)
			live[id] = config
			builds += 1
			callbacks[config] = current
			return function()
				expect(not current(), "callback survived teardown")
				live[id] = nil
			end
		end)
	end
	local hall, club = slot(HALL), slot(CLUB)
	hall(1, bound == HALL, nil)
	club(2, bound == CLUB, nil)
	expect(live[HALL] == 1 and live[CLUB] == nil, "queue")
	club(nil, false, 100)
	expect(live[CLUB] == nil, "no configuration")
	club(2, false, 100)
	hall(1, true, 102)
	expect(live[CLUB] == 2 and live[HALL] == 1, "missing public graph")
	for _ = 1, 10 do
		hall(1, false, 102)
		club(2, true, 100)
		hall(1, true, 102)
		club(2, false, 100)
	end
	expect(builds == 2, "transfers rebuilt handed graphs")
	club(3, false, 100)
	expect(not callbacks[2]() and callbacks[3](), "stale callback")
	hall(1, false, nil)
	expect(live[HALL] == nil and live[CLUB] == 3, "hall release")
	hall(4, false, 105)
	club(3, false, nil)
	expect(live[HALL] == 4 and live[CLUB] == nil, "club release")
	hall(nil, true, 105)
	club(5, false, math.huge)
	expect(next(live) == nil, "teardown or invalid handoff")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mix_bind: " .. table.concat(failed, ", "))
end
