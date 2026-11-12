--!strict
-- Offline test of the players' venues (DalbitMix/MixVenuePresence.luau, brief 61 items 147 and 148): the first venue in order whose
-- test holds is the player's, and a change of venue is one event, fired exactly once per change and never on a stay; a player who
-- left the server is forgotten without one. Composed with two venue lines (the hall's and HANMADANG's, MixLineRules over the real
-- MixConfig) fed from it as Mix.server feeds them (item 148.4): only the players in a venue can start or join a SKIP DJ vote on
-- that venue's DJ, either way round, and a player who walks between venues before a vote starts votes where they stand. Each test
-- names the failure it catches. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitMix/tests/mix_venue_presence.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixConfig = require("../../../ReplicatedStorage/DalbitMix/MixConfig")
local MixLineRules = require("../../../ReplicatedStorage/DalbitMix/MixLineRules")
local MixVenueNames = require("../../../ReplicatedStorage/DalbitMix/MixVenueNames")
local MixVenuePresence = require("../MixVenuePresence")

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

-- ---------------------------------------------------------------- the venue lines fed from presence (item 148.4)
local Kind, Refusal = MixLineRules.Kind, MixLineRules.Refusal
local Vote = MixConfig.Vote
-- the tests' own player ids: the DJ, and the bases each crowd counts up from
local DJ = 1
local HERE, THERE, WALKERS = 100, 200, 300

-- one line per venue, fed from one MixVenuePresence keyed by user id as Mix.server feeds its venues' lines: the listener mirrors its
-- presence.connect (out to the venue left, then in to the venue entered), walk mirrors the tick's presence.set(player,
-- venueAt(player)), and the clock stands in for MixLine.setInHall's deps.now()
type Venues = {
	lines: { [VenueId]: MixLineRules.Line },
	presence: MixVenuePresence.Presence<number>,
	clock: { now: number },
}

local function newVenues(): Venues
	local lines: { [VenueId]: MixLineRules.Line } = {}
	for _, venue in ORDER do
		lines[venue] = MixLineRules.new()
	end
	local clock = { now = 0 }
	local presence: MixVenuePresence.Presence<number> = MixVenuePresence.new()
	presence.connect(function(id: number, from: VenueId?, to: VenueId?)
		local left = if from ~= nil then lines[from] else nil
		if left ~= nil then
			MixLineRules.setInHall(left, id, false, clock.now)
		end
		local entered = if to ~= nil then lines[to] else nil
		if entered ~= nil then
			MixLineRules.setInHall(entered, id, true, clock.now)
		end
	end)
	return { lines = lines, presence = presence, clock = clock }
end

local function walk(venues: Venues, id: number, venue: VenueId?)
	venues.presence.set(id, venue)
end

-- `count` players, ids base + 1 onwards, walk into `venue`
local function crowd(venues: Venues, venue: VenueId, base: number, count: number)
	for i = 1, count do
		walk(venues, base + i, venue)
	end
end

-- every venue's line clocks, as the server's tick does after setting presence
local function tickAll(venues: Venues)
	for _, venue in ORDER do
		MixLineRules.tick(venues.lines[venue], venues.clock.now)
	end
end

local function find(events: { MixLineRules.Event }, kind: string): MixLineRules.Event?
	for _, event in events do
		if event.kind == kind then
			return event
		end
	end
	return nil
end

local function refusedAs(events: { MixLineRules.Event }, reason: string): boolean
	local refused = find(events, Kind.Refused)
	return refused ~= nil and refused.reason == reason
end

-- the DJ walks into `venue` and takes its decks at the clock's time
local function seatDj(venues: Venues, venue: VenueId)
	walk(venues, DJ, venue)
	local line = venues.lines[venue]
	MixLineRules.join(line, DJ, venues.clock.now)
	expect(
		find(MixLineRules.takeDecks(line, DJ, venues.clock.now), Kind.TookDecks) ~= nil,
		"taking the decks was refused"
	)
end

-- a vote on the DJ is offered at the clock's time, so a refusal after it is about the voter alone
local function offered(venues: Venues, venue: VenueId)
	local line = venues.lines[venue]
	expect(MixLineRules.djOf(line) == DJ, "the DJ lost the seat in their own venue")
	local ok, why = MixLineRules.canStartVote(line, venues.clock.now)
	expect(ok, "no vote offered: " .. tostring(why))
end

-- a DJ on one venue's line with MinVoters players there and more in the other venue: the other venue's players can neither start
-- nor join the vote, the venue's own can, and the voters are the venue's own
local function onlyTheVenueVotes(djVenue: VenueId, otherVenue: VenueId)
	local venues = newVenues()
	seatDj(venues, djVenue)
	crowd(venues, djVenue, HERE, Vote.MinVoters)
	crowd(venues, otherVenue, THERE, Vote.MinVoters + 1)
	venues.clock.now = Vote.NotBeforeSeconds
	tickAll(venues)
	offered(venues, djVenue)
	local line, now = venues.lines[djVenue], venues.clock.now
	expect(
		refusedAs(MixLineRules.voteStart(line, THERE + 1, now), Refusal.NotVoter),
		"the other venue's player started a vote"
	)
	local started = find(MixLineRules.voteStart(line, HERE + 1, now), Kind.VoteStarted)
	expect(started ~= nil, "the venue's own player could not start the vote")
	local voters = if started ~= nil then started.voters else nil
	expect(voters == Vote.MinVoters, "the voters are not the venue's own players: " .. tostring(voters))
	expect(
		refusedAs(MixLineRules.voteCast(line, THERE + 2, true, now), Refusal.NotVoter),
		"the other venue's player voted"
	)
	expect(
		find(MixLineRules.voteCast(line, HERE + 2, true, now), Kind.VoteBallot) ~= nil,
		"the venue's own player could not vote"
	)
end

test(
	"item 148.4: a hall player can neither start nor join a vote on HANMADANG's DJ; the stadium's players can",
	function()
		onlyTheVenueVotes(STADIUM, HALL)
	end
)

test(
	"item 148.4: a HANMADANG player can neither start nor join a vote on the hall's DJ; the hall's players can",
	function()
		onlyTheVenueVotes(HALL, STADIUM)
	end
)

test(
	"item 148.4: one who walks from the stadium to the hall before the vote is no stadium voter; one who walks in is",
	function()
		local venues = newVenues()
		seatDj(venues, STADIUM)
		crowd(venues, STADIUM, HERE, Vote.MinVoters)
		local leaver, comer = WALKERS + 1, WALKERS + 2
		walk(venues, leaver, STADIUM)
		walk(venues, comer, HALL)
		venues.clock.now = Vote.NotBeforeSeconds - 1
		walk(venues, leaver, HALL)
		walk(venues, comer, STADIUM)
		venues.clock.now = Vote.NotBeforeSeconds
		tickAll(venues)
		offered(venues, STADIUM)
		local line, now = venues.lines[STADIUM], venues.clock.now
		expect(
			refusedAs(MixLineRules.voteStart(line, leaver, now), Refusal.NotVoter),
			"the player who walked out started a vote"
		)
		local started = find(MixLineRules.voteStart(line, HERE + 1, now), Kind.VoteStarted)
		local voters = if started ~= nil then started.voters else nil
		expect(
			voters == Vote.MinVoters + 1,
			"the voters are not the stadium's players at the start: " .. tostring(voters)
		)
		expect(
			refusedAs(MixLineRules.voteCast(line, leaver, true, now), Refusal.NotVoter),
			"the player who walked out voted"
		)
		expect(
			find(MixLineRules.voteCast(line, comer, true, now), Kind.VoteBallot) ~= nil,
			"the player who walked in could not vote"
		)
	end
)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mix_venue_presence: " .. table.concat(failed, ", "))
end
