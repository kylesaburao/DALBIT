--!strict
-- Offline test of the hall player DJ's line, turn, back to back, vote, seat and pause rules (DalbitMix/MixLineRules.luau,
-- MixLineSeat under it). Each test names the
-- failure it catches; every limit is read from MixConfig. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_rules.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixConfig = require("../MixConfig")
local MixHallRelease = require("../MixHallRelease")
local MixLineRules = require("../MixLineRules")
local MixNames = require("../MixNames")

local Kind, Outcome, Refusal = MixLineRules.Kind, MixLineRules.Outcome, MixLineRules.Refusal
local SeatPhase, SeatEnd = MixLineRules.SeatPhase, MixLineRules.SeatEnd
local Side = require("../MixLineSpot").Side
local Turns, LineCfg, VoteCfg, B2bCfg = MixConfig.Turn, MixConfig.Line, MixConfig.Vote, MixConfig.B2b
local LineState = MixNames.LineState

local passed, failed = 0, {}
local function expect(ok: boolean, what: string?)
	if not ok then
		error(what or "expectation failed", 2)
	end
end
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

local function find(events: { MixLineRules.Event }, kind: string): MixLineRules.Event?
	for _, e in events do
		if e.kind == kind then
			return e
		end
	end
	return nil
end
local function has(events: { MixLineRules.Event }, kind: string): boolean
	return find(events, kind) ~= nil
end

-- a line with the given players in the hall
local function hallWith(ids: { number }): MixLineRules.Line
	local line = MixLineRules.new()
	for _, id in ids do
		MixLineRules.setInHall(line, id, true, 0)
	end
	return line
end

-- player `id` joins an idle booth and takes the decks at time `at`; returns the line
local function seated(line: MixLineRules.Line, id: number, at: number)
	MixLineRules.join(line, id, at)
	local took = MixLineRules.takeDecks(line, id, at)
	expect(has(took, Kind.TookDecks), "taking the decks was refused")
end

-- puts one song on air at `at` and lets it count
local function playSong(line: MixLineRules.Line, at: number): { MixLineRules.Event }
	local events = MixLineRules.onAir(line, at)
	for _, e in MixLineRules.tick(line, at + Turns.OnAirSeconds) do
		table.insert(events, e)
	end
	return events
end

test(
	"a joiner at an idle booth is called up at once and a first miss sends them to the back, a second drops them",
	function()
		local line = hallWith({ 1, 2 })
		local joined = MixLineRules.join(line, 1, 0)
		expect(has(joined, Kind.CallUp), "an idle booth did not call the head")
		MixLineRules.join(line, 2, 1)
		expect(
			MixLineRules.placeText(line, 2) == "YOU ARE 2ND",
			"position words wrong: " .. tostring(MixLineRules.placeText(line, 2))
		)
		local first = MixLineRules.tick(line, LineCfg.CallUpSeconds)
		local missed = find(first, Kind.Missed)
		expect(missed ~= nil and missed.id == 1, "the first miss was not reported")
		expect(MixLineRules.placeOf(line, 1) == 2, "a miss must send the player to the back")
		local call = find(first, Kind.CallUp)
		expect(call ~= nil and call.id == 2, "the next player was not called after a miss")
		local second = MixLineRules.tick(line, LineCfg.CallUpSeconds * 2)
		expect(find(second, Kind.Missed) ~= nil, "player 2's first miss missing")
		local third = MixLineRules.tick(line, LineCfg.CallUpSeconds * 3)
		local dropped = find(third, Kind.Dropped)
		expect(dropped ~= nil and dropped.id == 1, "a second miss must drop the player")
		expect(MixLineRules.stateOf(line, 1) == nil, "a dropped player is still in the line")
	end
)

test("a late take of the decks is refused (the window is the doc's, not the tick's)", function()
	local line = hallWith({ 1 })
	MixLineRules.join(line, 1, 0)
	local took = MixLineRules.takeDecks(line, 1, LineCfg.CallUpSeconds + 1)
	expect(has(took, Kind.Refused) and not has(took, Kind.TookDecks))
end)

test(
	"a 3-song turn with nobody waiting is spent, and the next song starts a new turn that completes the old one",
	function()
		local line = hallWith({ 1 })
		seated(line, 1, 0)
		local at = 0
		for _ = 1, Turns.Songs do
			local events = playSong(line, at)
			expect(not has(events, Kind.TurnEnd), "the turn ended before its next song")
			at += Turns.OnAirSeconds
		end
		expect(MixLineRules.stateOf(line, 1) == LineState.OnDecks)
		local nextSong = MixLineRules.onAir(line, at + 1)
		local ended = find(nextSong, Kind.TurnEnd)
		expect(ended ~= nil and ended.outcome == Outcome.Completed and ended.carryOn == true, "no Completed rollover")
		expect(ended ~= nil and ended.count == Turns.Songs)
		expect(MixLineRules.djOf(line) == 1, "the DJ must carry on")
	end
)

test("a song flicked off air before the clock does not count (a crossfader flick must not burn songs)", function()
	local line = hallWith({ 1, 2 })
	seated(line, 1, 0)
	MixLineRules.join(line, 2, 0)
	MixLineRules.onAir(line, 0)
	MixLineRules.offAir(line)
	local events = MixLineRules.tick(line, Turns.OnAirSeconds * 2)
	expect(not has(events, Kind.SongCounted), "an off-air song was counted")
end)

test(
	"a 3-song turn with someone waiting calls them up at the last count, hands over on their first song, and completes",
	function()
		local line = hallWith({ 1, 2 })
		seated(line, 1, 0)
		MixLineRules.join(line, 2, 1)
		expect(not has(playSong(line, 10), Kind.CallUp), "called before the last song")
		expect(not has(playSong(line, 100), Kind.CallUp))
		local last = playSong(line, 200)
		expect(has(last, Kind.HandoverBegan) and has(last, Kind.CallUp), "the last count must start the handover")
		local took = MixLineRules.takeDecks(line, 2, 260)
		expect(has(took, Kind.TookDecks))
		expect(
			MixLineRules.stateOf(line, 1) == LineState.HandingOver and MixLineRules.djOf(line) == 1,
			"the outgoing DJ keeps the decks"
		)
		local done = MixLineRules.onAir(line, 300)
		local ended = find(done, Kind.TurnEnd)
		expect(
			ended ~= nil and ended.id == 1 and ended.outcome == Outcome.Completed,
			"all songs counted must be Completed"
		)
		expect(MixLineRules.djOf(line) == 2, "the incoming DJ takes the turn on their first song")
	end
)

test("the cap starts the handover only while someone is waiting", function()
	local line = hallWith({ 1, 2 })
	seated(line, 1, 0)
	local cap = MixLineRules.capSeconds(line)
	expect(cap == Turns.Songs * Turns.CapFallbackTrackSeconds + Turns.CapExtraSeconds, "cap formula wrong")
	expect(not has(MixLineRules.tick(line, cap + 1), Kind.HandoverBegan), "an empty line must not cap a turn")
	local joined = MixLineRules.join(line, 2, cap + 2)
	expect(has(joined, Kind.HandoverBegan) and has(joined, Kind.CallUp), "a late joiner after the cap is called up")
	MixLineRules.takeDecks(line, 2, cap + 3)
	local handed = MixLineRules.onAir(line, cap + 10)
	local ended = find(handed, Kind.TurnEnd)
	expect(ended ~= nil and ended.outcome == Outcome.Completed, "a turn handed over at the cap ends Completed")
	MixLineRules.setLongestTrack(line, 100)
	expect(
		MixLineRules.capSeconds(line) == Turns.Songs * 100 + Turns.CapExtraSeconds,
		"the longest hall track sets the cap"
	)
end)

test("before the cap a waiting player is not called up", function()
	local line = hallWith({ 1, 2 })
	seated(line, 1, 0)
	local joined = MixLineRules.join(line, 2, 5)
	expect(not has(joined, Kind.CallUp) and not has(joined, Kind.HandoverBegan))
	expect(not has(MixLineRules.tick(line, MixLineRules.capSeconds(line) - 1), Kind.HandoverBegan))
	expect(
		has(MixLineRules.tick(line, MixLineRules.capSeconds(line)), Kind.HandoverBegan),
		"the cap must start the handover"
	)
end)

test("the DJ leaving early ends the turn Left and calls the next, leaving after all songs is Completed", function()
	local line = hallWith({ 1, 2 })
	seated(line, 1, 0)
	MixLineRules.join(line, 2, 1)
	local events = MixLineRules.leaveDecks(line, 1, 5)
	local ended = find(events, Kind.TurnEnd)
	expect(ended ~= nil and ended.outcome == Outcome.Left, "an early leave must be Left")
	expect(has(events, Kind.CallUp), "the next DJ is called up")
	local line2 = hallWith({ 1 })
	seated(line2, 1, 0)
	for i = 1, Turns.Songs do
		playSong(line2, (i - 1) * Turns.OnAirSeconds)
	end
	local late = find(MixLineRules.leaveDecks(line2, 1, 500), Kind.TurnEnd)
	expect(late ~= nil and late.outcome == Outcome.Completed, "leaving after the last song must still be Completed")
end)

test("a second house fill ends the turn softly, and the first counts as a ROUGH song", function()
	local line = hallWith({ 1 })
	seated(line, 1, 0)
	local first = find(MixLineRules.fill(line, 10), Kind.SongCounted)
	expect(first ~= nil and first.rough == true and first.count == 1, "a fill must count one rough song")
	expect(MixLineRules.djOf(line) == 1)
	local second = MixLineRules.fill(line, 50)
	local ended = find(second, Kind.TurnEnd)
	expect(ended ~= nil and ended.outcome == Outcome.Short, "a second fill must end the turn")
	expect(MixLineRules.djOf(line) == nil)
end)

test("a fill during a handover belongs to nobody", function()
	local line = hallWith({ 1, 2 })
	seated(line, 1, 0)
	MixLineRules.join(line, 2, 1)
	MixLineRules.tick(line, MixLineRules.capSeconds(line))
	expect(#MixLineRules.fill(line, MixLineRules.capSeconds(line) + 1) == 0, "a handover fill must emit nothing")
end)

-- a DJ (1) with players 2 to 5 in the hall, `at` seconds into the turn
local function voteRoom(extra: { number }): MixLineRules.Line
	local ids = { 1 }
	for _, id in extra do
		table.insert(ids, id)
	end
	local line = hallWith(ids)
	seated(line, 1, 0)
	return line
end

test(
	"a vote is not offered under the minimum voters, in the first 120 s, or with a guest and the DJ counted as voters",
	function()
		local few = voteRoom({ 2, 3 })
		local ok, why = MixLineRules.canStartVote(few, VoteCfg.NotBeforeSeconds)
		expect(not ok and why == Refusal.TooFew, "two voters must not offer a vote")
		local early = voteRoom({ 2, 3, 4 })
		ok, why = MixLineRules.canStartVote(early, VoteCfg.NotBeforeSeconds - 1)
		expect(not ok and why == Refusal.TooEarly, "a vote in the first 120 s must be refused")
		ok = MixLineRules.canStartVote(early, VoteCfg.NotBeforeSeconds)
		expect(ok, "a vote from the 2-minute mark with 3 voters must be offered")
		MixLineRules.invite(early, 1, 4, 10, true)
		MixLineRules.accept(early, 4, 11)
		ok, why = MixLineRules.canStartVote(early, VoteCfg.NotBeforeSeconds)
		expect(not ok and why == Refusal.TooFew, "a guest must not count as a voter")
	end
)

test(
	"a vote passes on a majority with at least the minimum YES, bars 15 min, ends the turn Forfeit and covers the guest",
	function()
		local line = voteRoom({ 2, 3, 4, 5, 6 })
		MixLineRules.invite(line, 1, 6, 10, true)
		MixLineRules.accept(line, 6, 11)
		local t0 = VoteCfg.NotBeforeSeconds
		local started = MixLineRules.voteStart(line, 2, t0)
		local vs = find(started, Kind.VoteStarted)
		expect(
			vs ~= nil and vs.voters == 4 and vs.needed == 3,
			"voters are the hall minus DJ and guest; needed is a majority of at least 3"
		)
		expect(
			MixLineRules.tallyText(line) == "YES 1 OF 3 NEEDED",
			"the line reads yes so far and the needed count: " .. tostring(MixLineRules.tallyText(line))
		)
		expect(has(MixLineRules.voteCast(line, 1, true, t0 + 1), Kind.Refused), "the DJ must not vote")
		expect(has(MixLineRules.voteCast(line, 2, true, t0 + 1), Kind.Refused), "one ballot each")
		MixLineRules.voteCast(line, 3, true, t0 + 2)
		local final = MixLineRules.voteCast(line, 4, true, t0 + 3)
		expect(has(final, Kind.VotePassed), "3 of 4 must pass")
		local ended = find(final, Kind.TurnEnd)
		expect(
			ended ~= nil and ended.outcome == Outcome.Forfeit and ended.other == 6,
			"the pair is clocked out as Forfeit"
		)
		expect(
			MixLineRules.isBarred(line, 1, t0 + 3) and MixLineRules.isBarred(line, 6, t0 + 3),
			"the guest is barred too"
		)
		expect(MixLineRules.isBarred(line, 1, t0 + 3 + VoteCfg.BarSeconds - 1))
		expect(not MixLineRules.isBarred(line, 1, t0 + 3 + VoteCfg.BarSeconds), "the bar must expire")
		expect(has(MixLineRules.join(line, 1, t0 + 10), Kind.Refused), "a barred player cannot join the line")
	end
)

test("a vote needs the minimum YES even when a bare majority is smaller", function()
	local line = voteRoom({ 2, 3, 4 })
	MixLineRules.voteStart(line, 2, VoteCfg.NotBeforeSeconds)
	local second = MixLineRules.voteCast(line, 3, true, VoteCfg.NotBeforeSeconds + 1)
	expect(not has(second, Kind.VotePassed), "2 YES of 3 voters is a majority but under the minimum")
	expect(has(MixLineRules.voteCast(line, 4, true, VoteCfg.NotBeforeSeconds + 2), Kind.VotePassed))
end)

test("a failed vote spends the turn's one vote and leaves the DJ on", function()
	local line = voteRoom({ 2, 3, 4 })
	local t0 = VoteCfg.NotBeforeSeconds
	MixLineRules.voteStart(line, 2, t0)
	local failedEvents = MixLineRules.tick(line, t0 + VoteCfg.Seconds)
	expect(has(failedEvents, Kind.VoteFailed), "an unfinished vote fails at its deadline")
	expect(MixLineRules.djOf(line) == 1)
	local ok, why = MixLineRules.canStartVote(line, t0 + 100)
	expect(not ok and why == Refusal.VoteSpent, "a second vote in one turn must be refused")
	expect(has(MixLineRules.voteStart(line, 3, t0 + 100), Kind.Refused))
end)

test("no vote starts once the handover begins", function()
	local line = voteRoom({ 2, 3, 4, 5 })
	MixLineRules.join(line, 5, 1)
	MixLineRules.tick(line, MixLineRules.capSeconds(line))
	local ok, why = MixLineRules.canStartVote(line, MixLineRules.capSeconds(line) + 1)
	expect(not ok and why == Refusal.Handover, "no vote once the handover begins")
end)

test("a running vote survives the handover beginning, and a pass still forfeits and bars the DJ", function()
	local line = voteRoom({ 2, 3, 4, 5 })
	MixLineRules.join(line, 5, 1)
	local t0 = VoteCfg.NotBeforeSeconds
	playSong(line, 0)
	playSong(line, Turns.OnAirSeconds)
	MixLineRules.onAir(line, t0 - 20)
	MixLineRules.voteStart(line, 2, t0)
	local counted = MixLineRules.tick(line, t0 - 20 + Turns.OnAirSeconds)
	expect(has(counted, Kind.HandoverBegan), "the last song counting begins the handover")
	expect(MixLineRules.tally(line) ~= nil, "a vote already running must survive the handover")
	MixLineRules.voteCast(line, 3, true, t0 + 11)
	local passedEvents = MixLineRules.voteCast(line, 4, true, t0 + 12)
	local ended = find(passedEvents, Kind.TurnEnd)
	expect(
		has(passedEvents, Kind.VotePassed) and ended ~= nil and ended.outcome == Outcome.Forfeit,
		"the running vote still passes"
	)
	expect(MixLineRules.isBarred(line, 1, t0 + 12))
end)

test("a waiting player out of the hall for the limit is dropped, and coming back resets the clock", function()
	local line = hallWith({ 1, 2, 3 })
	seated(line, 1, 0)
	MixLineRules.join(line, 2, 1)
	MixLineRules.setInHall(line, 2, false, 10)
	expect(#MixLineRules.tick(line, 10 + LineCfg.OutOfHallSeconds - 1) == 0, "dropped early")
	local dropped = find(MixLineRules.tick(line, 10 + LineCfg.OutOfHallSeconds), Kind.Dropped)
	expect(dropped ~= nil and dropped.id == 2, "out of the hall for the limit must drop")
	MixLineRules.join(line, 3, 100)
	MixLineRules.setInHall(line, 3, false, 100)
	MixLineRules.setInHall(line, 3, true, 130)
	MixLineRules.setInHall(line, 3, false, 140)
	expect(MixLineRules.stateOf(line, 3) == LineState.Waiting)
	expect(
		find(MixLineRules.tick(line, 140 + LineCfg.OutOfHallSeconds - 1), Kind.Dropped) == nil,
		"coming back resets the clock"
	)
end)

-- leaving the music area (MixLinePresence): one rule for every line state. The player in each state at time `at`, everyone in
-- the hall: 1 the DJ, 2 next in line (called up, then the incoming DJ), 3 behind them, 5 the B2B guest, 9 a stranger
-- held: the state is a place in the line; deck: it holds a deck (the DJ, the outgoing DJ, the incoming DJ, the guest)
type StateCase = { name: string, held: boolean, deck: boolean, make: () -> (MixLineRules.Line, number, number) }
local INCOMING, STRANGER = "incoming DJ", "stranger"
local function lineAt(): MixLineRules.Line
	local line = hallWith({ 1, 2, 3, 5, 9 })
	seated(line, 1, 0)
	return line
end
local function queued(): (MixLineRules.Line, number)
	local line = lineAt()
	MixLineRules.join(line, 2, 1)
	MixLineRules.join(line, 3, 1)
	local cap = MixLineRules.capSeconds(line)
	expect(has(MixLineRules.tick(line, cap), Kind.CallUp), "the cap did not call the next player")
	return line, cap
end
local function handingOver(): (MixLineRules.Line, number)
	local line, cap = queued()
	expect(has(MixLineRules.takeDecks(line, 2, cap), Kind.TookDecks), "the called-up player could not take the decks")
	return line, cap
end
local STATE_CASES: { StateCase } = {
	{
		name = LineState.Waiting,
		held = true,
		deck = false,
		make = function()
			local line, cap = queued()
			return line, 3, cap
		end,
	},
	{
		name = LineState.CalledUp,
		held = true,
		deck = false,
		make = function()
			local line, cap = queued()
			return line, 2, cap
		end,
	},
	{
		name = LineState.OnDecks,
		held = true,
		deck = true,
		make = function()
			return lineAt(), 1, 1
		end,
	},
	{
		name = LineState.HandingOver,
		held = true,
		deck = true,
		make = function()
			local line, cap = handingOver()
			return line, 1, cap
		end,
	},
	{
		name = INCOMING,
		held = true,
		deck = true,
		make = function()
			local line, cap = handingOver()
			return line, 2, cap
		end,
	},
	{
		name = LineState.Guest,
		held = true,
		deck = true,
		make = function()
			local line = lineAt()
			MixLineRules.invite(line, 1, 5, 1, true)
			expect(has(MixLineRules.accept(line, 5, 1), Kind.GuestJoined), "the guest could not join")
			return line, 5, 1
		end,
	},
	{
		name = STRANGER,
		held = false,
		deck = false,
		make = function()
			return lineAt(), 9, 1
		end,
	},
}

-- events about player `id` (as the one the event is about)
local function about(events: { MixLineRules.Event }, id: number): number
	local n = 0
	for _, e in events do
		if e.id == id then
			n += 1
		end
	end
	return n
end

-- the place's end: gone at `at`, its events about the player, and nothing more a grace later
local function endsAt(case: StateCase, line: MixLineRules.Line, id: number, at: number, why: string)
	local events = MixLineRules.tick(line, at)
	expect(MixLineRules.stateOf(line, id) == nil, case.name .. ": " .. why .. ", the player still holds a place")
	expect((about(events, id) > 0) == case.held, case.name .. ": the place's end made no event, or a stranger's did")
	expect(
		about(MixLineRules.tick(line, at + 2 * LineCfg.OutOfHallSeconds), id) == 0,
		case.name .. ": the place ended twice"
	)
end

-- brief 86 item 7.5: a deck holder present out of the area ends at the first tick; waiting and called-up players, and a deck
-- holder with no character (absent), keep the grace; coming back in before an end keeps the place
test(
	"each line state against in, out and absent once: a present deck holder out ends at once, the rest after the grace",
	function()
		local named: { [string]: boolean } = {}
		for _, case in STATE_CASES do
			named[case.name] = true
		end
		for _, state in pairs(LineState) do
			expect(named[state] == true or state == LineState.Dropped, state .. ": a line state has no presence case")
		end
		local grace = LineCfg.OutOfHallSeconds
		for _, case in STATE_CASES do
			-- present and out: catches a DJ teleported away who stays on the decks (deck), or a waiting player dropped early
			local line, id, at = case.make()
			expect((MixLineRules.stateOf(line, id) ~= nil) == case.held, case.name .. ": the case is not in its state")
			MixLineRules.setInHall(line, id, false, at)
			if case.deck then
				endsAt(case, line, id, at, "present out of the area at a tick")
			else
				MixLineRules.tick(line, at + grace - 1)
				expect(
					(MixLineRules.stateOf(line, id) ~= nil) == case.held,
					case.name .. ": out of the area, the place ended early"
				)
				endsAt(case, line, id, at + grace, "out past the grace")
			end

			-- absent (no character): catches a respawning DJ removed before the grace
			local gone, goneId, goneAt = case.make()
			MixLineRules.setAbsent(gone, goneId, true)
			MixLineRules.setInHall(gone, goneId, false, goneAt)
			MixLineRules.tick(gone, goneAt + grace - 1)
			expect(
				(MixLineRules.stateOf(gone, goneId) ~= nil) == case.held,
				case.name .. ": absent, the place ended before the grace"
			)
			endsAt(case, gone, goneId, goneAt + grace, "absent past the grace")

			-- absent, then present still out: catches a respawn outside the venue keeping the decks for the grace
			local back, backId, backAt = case.make()
			MixLineRules.setAbsent(back, backId, true)
			MixLineRules.setInHall(back, backId, false, backAt)
			MixLineRules.tick(back, backAt + 1)
			MixLineRules.setAbsent(back, backId, false)
			if case.deck then
				endsAt(case, back, backId, backAt + 2, "present again out of the area")
			end

			-- out and back in before any tick: catches a place lost to a step out and back
			local again, againId, againAt = case.make()
			MixLineRules.setInHall(again, againId, false, againAt)
			MixLineRules.setInHall(again, againId, true, againAt + 1)
			MixLineRules.tick(again, againAt + grace)
			expect(
				(MixLineRules.stateOf(again, againId) ~= nil) == case.held,
				case.name .. ": back in the area before the grace, the place was lost"
			)
		end
	end
)

-- the events' kinds, players and outcomes as one comparable line
local function shape(events: { MixLineRules.Event }): string
	local parts: { string } = {}
	for _, e in events do
		table.insert(
			parts,
			string.format("%s:%s:%s:%s", e.kind, tostring(e.id), tostring(e.other), tostring(e.outcome))
		)
	end
	return table.concat(parts, " ")
end

-- brief 86 item 7: the panel's LEAVE (SeatEnd.Asked) and CLOCK OUT (the shift book's ShiftEnded) are one leave: catches a leave path
-- that ends the turn, the guest or the handover differently from the other
test("Asked ends each line state as ShiftEnded does: the same events and the same place after", function()
	for _, case in STATE_CASES do
		local results: { [string]: { shape: string, state: string? } } = {}
		for _, why in { SeatEnd.Asked, SeatEnd.ShiftEnded } do
			local line, id, at = case.make()
			if case.deck then
				MixLineRules.seated(line, id, true)
			end
			local events = MixLineRules.seatEnded(line, id, why, at + 1)
			results[why] = { shape = shape(events), state = MixLineRules.stateOf(line, id) }
		end
		local asked, ended = results[SeatEnd.Asked], results[SeatEnd.ShiftEnded]
		expect(
			asked.shape == ended.shape,
			case.name .. ": Asked gave " .. asked.shape .. ", ShiftEnded " .. ended.shape
		)
		expect(asked.state == ended.state, case.name .. ": Asked and ShiftEnded left the player in other places")
		if case.deck then
			expect(asked.state == nil, case.name .. ": the player still holds the decks after asking to leave")
		end
	end
end)

test("a place taken out of the area gets the whole grace, however long the player was out before", function()
	local line = lineAt()
	local joinedAt = 1 + 10 * LineCfg.OutOfHallSeconds
	MixLineRules.setInHall(line, 3, false, 1)
	MixLineRules.join(line, 3, joinedAt)
	MixLineRules.tick(line, joinedAt + LineCfg.OutOfHallSeconds - 1)
	expect(MixLineRules.stateOf(line, 3) == LineState.Waiting, "the time out before joining counted against the place")
	local dropped = find(MixLineRules.tick(line, joinedAt + LineCfg.OutOfHallSeconds), Kind.Dropped)
	expect(dropped ~= nil and dropped.id == 3, "a place taken out of the area was never dropped")
end)

test("a player joining from outside the hall is dropped after the limit unless they arrive", function()
	local line = MixLineRules.new()
	MixLineRules.join(line, 1, 0)
	MixLineRules.join(line, 2, 0)
	local events = MixLineRules.tick(line, LineCfg.OutOfHallSeconds)
	expect(MixLineRules.stateOf(line, 2) == nil or find(events, Kind.Missed) ~= nil)
end)

test("leaving the server drops a line holder at once and ends a DJ's turn", function()
	local line = hallWith({ 1, 2, 3 })
	seated(line, 1, 0)
	MixLineRules.join(line, 2, 1)
	MixLineRules.join(line, 3, 1)
	local gone = MixLineRules.seatEnded(line, 3, SeatEnd.Left, 5)
	expect(has(gone, Kind.LeftLine) and MixLineRules.stateOf(line, 3) == nil, "a disconnect leaves a ghost in the line")
	local dj = MixLineRules.seatEnded(line, 1, SeatEnd.Left, 6)
	expect(has(dj, Kind.TurnEnd) and has(dj, Kind.CallUp), "a disconnected DJ ends the turn and calls the next")
end)

test("an invite expires, one is pending at a time, and two declines block the pair for the turn", function()
	local line = hallWith({ 1, 2, 3 })
	seated(line, 1, 0)
	local sent = find(MixLineRules.invite(line, 1, 2, 10, true), Kind.InviteSent)
	expect(sent ~= nil and sent.expiresAt == 10 + B2bCfg.InviteSeconds)
	expect(has(MixLineRules.invite(line, 1, 3, 11, true), Kind.Refused), "only one invite pending")
	expect(
		has(MixLineRules.accept(line, 2, 10 + B2bCfg.InviteSeconds), Kind.Refused),
		"an expired invite cannot be accepted"
	)
	expect(has(MixLineRules.tick(line, 10 + B2bCfg.InviteSeconds), Kind.InviteExpired))
	local sentAgain = MixLineRules.invite(line, 1, 2, 40, true)
	expect(has(sentAgain, Kind.InviteSent), "an expiry is not a decline")
	local first = find(MixLineRules.decline(line, 2), Kind.InviteDeclined)
	expect(first ~= nil and first.count == 1 and first.blocked == false)
	MixLineRules.invite(line, 1, 2, 60, true)
	local second = find(MixLineRules.decline(line, 2), Kind.InviteDeclined)
	expect(second ~= nil and second.blocked == true, "the second decline blocks")
	expect(has(MixLineRules.invite(line, 1, 2, 80, true), Kind.Refused), "a blocked pair cannot be invited again")
	expect(has(MixLineRules.invite(line, 1, 3, 80, true), Kind.InviteSent), "the block is per pair")
end)

test(
	"a guest is anyone in the hall, carries the may flag, keeps their line place, and the host leaving makes them the DJ",
	function()
		local line = hallWith({ 1, 2, 3 })
		seated(line, 1, 0)
		MixLineRules.join(line, 2, 1)
		MixLineRules.join(line, 3, 1)
		expect(MixLineRules.placeOf(line, 2) == 1)
		MixLineRules.invite(line, 1, 2, 10, false)
		local joined = find(MixLineRules.accept(line, 2, 12), Kind.GuestJoined)
		expect(joined ~= nil and joined.may == false, "the may flag rides on GuestJoined")
		expect(
			MixLineRules.stateOf(line, 2) == LineState.Guest and MixLineRules.placeOf(line, 2) == 1,
			"the guest keeps the line place"
		)
		local left = MixLineRules.leaveDecks(line, 1, 20)
		expect(
			has(left, Kind.HostLeft) and not has(left, Kind.TurnEnd),
			"the host leaving must not end the guest's turn"
		)
		expect(MixLineRules.djOf(line) == 2 and MixLineRules.guestOf(line) == nil)
	end
)

test("a guest at the head of the line is skipped by the call-up and keeps the place", function()
	local line = hallWith({ 1, 2, 3 })
	seated(line, 1, 0)
	MixLineRules.join(line, 2, 1)
	MixLineRules.join(line, 3, 1)
	MixLineRules.invite(line, 1, 2, 5, true)
	MixLineRules.accept(line, 2, 6)
	local events = MixLineRules.tick(line, MixLineRules.capSeconds(line))
	local call = find(events, Kind.CallUp)
	expect(call ~= nil and call.id == 3, "the call-up must skip the guest")
	expect(MixLineRules.placeOf(line, 2) == 1)
end)

test("a guest leaving returns the decks to the host", function()
	local line = hallWith({ 1, 2 })
	seated(line, 1, 0)
	MixLineRules.invite(line, 1, 2, 5, true)
	MixLineRules.accept(line, 2, 6)
	expect(has(MixLineRules.leaveDecks(line, 2, 9), Kind.GuestLeft))
	expect(MixLineRules.djOf(line) == 1 and MixLineRules.guestOf(line) == nil)
end)

test("staff removal ends the turn Forfeit and bars only when asked", function()
	local line = hallWith({ 1, 2 })
	seated(line, 1, 0)
	local ended = find(MixLineRules.remove(line, 5, false), Kind.TurnEnd)
	expect(ended ~= nil and ended.outcome == Outcome.Forfeit and not MixLineRules.isBarred(line, 1, 6))
	local line2 = hallWith({ 1 })
	seated(line2, 1, 0)
	MixLineRules.remove(line2, 5, true)
	expect(MixLineRules.isBarred(line2, 1, 6))
end)

test("position words use the right ordinals", function()
	local line = MixLineRules.new()
	for id = 1, 23 do
		MixLineRules.join(line, id, 0)
	end
	-- player 1 is called up (still placed 1ST); 2 -> 2ND, 3 -> 3RD, 11 -> 11TH, 12 -> 12TH, 21 -> 21ST, 22 -> 22ND
	expect(MixLineRules.placeText(line, 1) == "YOU ARE 1ST")
	expect(MixLineRules.placeText(line, 3) == "YOU ARE 3RD")
	expect(MixLineRules.placeText(line, 11) == "YOU ARE 11TH")
	expect(MixLineRules.placeText(line, 12) == "YOU ARE 12TH")
	expect(MixLineRules.placeText(line, 21) == "YOU ARE 21ST")
	expect(MixLineRules.placeText(line, 22) == "YOU ARE 22ND")
	expect(MixLineRules.placeText(line, 99) == nil)
end)

test(
	"a take the decks refused is undone: no turn, the player first in the line and called again ahead of those behind them",
	function()
		local line = hallWith({ 1, 2 })
		seated(line, 1, 0)
		MixLineRules.join(line, 2, 1)
		local events = MixLineRules.untake(line, 1, 2)
		expect(MixLineRules.djOf(line) == nil, "the refused take kept its turn")
		local called = find(events, Kind.CallUp)
		expect(called ~= nil and called.id == 1, "the refused player was not called again")
		expect(MixLineRules.placeOf(line, 1) == 1, "the refused player is not first in the line")
		expect(MixLineRules.stateOf(line, 2) == LineState.Waiting, "the player behind was called instead")
	end
)

test(
	"a take the decks refused keeps the player's earlier misses and resets only the call window (the rollback forgave a miss)",
	function()
		local line = hallWith({ 1 })
		MixLineRules.join(line, 1, 0)
		local missed = find(MixLineRules.tick(line, LineCfg.CallUpSeconds), Kind.Missed)
		expect(missed ~= nil and missed.count == 1, "the first call did not count a miss")
		local tookAt = LineCfg.CallUpSeconds + 1
		expect(has(MixLineRules.takeDecks(line, 1, tookAt), Kind.TookDecks), "taking the decks was refused")
		local untookAt = tookAt + 1
		local called = find(MixLineRules.untake(line, 1, untookAt), Kind.CallUp)
		expect(called ~= nil and called.id == 1, "the refused player was not called again")
		local half = untookAt + LineCfg.CallUpSeconds / 2
		expect(
			not has(MixLineRules.tick(line, half), Kind.Missed),
			"the call window was not reset: a miss came before a full CallUpSeconds"
		)
		local late = MixLineRules.tick(line, untookAt + LineCfg.CallUpSeconds)
		local dropped = find(late, Kind.Dropped)
		expect(
			dropped ~= nil and dropped.id == 1 and not has(late, Kind.Missed),
			"the miss after the rollback was not the player's second (MissesBeforeDrop)"
		)
	end
)

-- the seat (MixLineSeat): what each way a seat ends means, as the audit's rule states it. gone: the player left the server (the
-- hall and the line drop them, a B2B host gets no card); closed: the shift book closed the shift already (the record goes Off);
-- forfeit: staff removal or a passed vote ends the turn Forfeit
local SEAT_ENDS: { MixLineRules.SeatEnd } =
	{ SeatEnd.Left, SeatEnd.ShiftEnded, SeatEnd.Idle, SeatEnd.Removed, SeatEnd.OutOfArea }
local GONE: { [string]: boolean } = { [SeatEnd.Left] = true }
local CLOSED: { [string]: boolean } = { [SeatEnd.ShiftEnded] = true, [SeatEnd.Idle] = true }
local FORFEIT: { [string]: boolean } = { [SeatEnd.Removed] = true }

-- player 1 in each seat phase: Off waits in the line behind DJ 2; Seated is the solo DJ; Ending is that DJ while the line closes
-- the shift
local function inPhase(phase: MixLineRules.SeatPhase): MixLineRules.Line
	local line = hallWith({ 1, 2 })
	if phase == SeatPhase.Off then
		seated(line, 2, 0)
		MixLineRules.seated(line, 2, true)
		MixLineRules.join(line, 1, 1)
	else
		seated(line, 1, 0)
		MixLineRules.seated(line, 1, true)
		if phase == SeatPhase.Ending then
			expect(MixLineRules.closing(line, 1), "a Seated seat did not start closing")
		end
	end
	return line
end

test("each seat phase against each way a seat ends: one rule, the why only says gone, closed and forfeit", function()
	for _, why in SEAT_ENDS do
		local off = inPhase(SeatPhase.Off)
		local offEvents = MixLineRules.seatEnded(off, 1, why, 5)
		if GONE[why] == true then
			expect(has(offEvents, Kind.LeftLine), why .. ": a gone line holder stays in the line")
			expect(MixLineRules.stateOf(off, 1) == nil and off.hall[1] == nil, why .. ": a gone player left a trace")
		else
			expect(#offEvents == 0, why .. ": a waiting player's seat end changed the line")
			expect(MixLineRules.placeOf(off, 1) == 1, why .. ": a waiting player lost their place")
		end
		expect(MixLineRules.djOf(off) == 2, why .. ": another player's seat end moved the DJ")

		local seatedLine = inPhase(SeatPhase.Seated)
		local seatedEvents = MixLineRules.seatEnded(seatedLine, 1, why, 5)
		local ended = find(seatedEvents, Kind.TurnEnd)
		local outcome = if FORFEIT[why] == true then Outcome.Forfeit else Outcome.Left
		expect(ended ~= nil and ended.outcome == outcome, why .. ": a Seated DJ's turn did not end " .. outcome)
		expect(MixLineRules.djOf(seatedLine) == nil, why .. ": the DJ is still on")
		local phase = MixLineRules.seatOf(seatedLine, 1).phase
		local expected = if CLOSED[why] == true then SeatPhase.Off else SeatPhase.Seated
		expect(phase == expected, why .. ": the seat is " .. phase .. ", not " .. expected)

		local ending = inPhase(SeatPhase.Ending)
		local endingEvents = MixLineRules.seatEnded(ending, 1, why, 5)
		expect(#endingEvents == 0, why .. ": a seat end while the line closes the seat made events")
		expect(MixLineRules.djOf(ending) == 1, why .. ": a seat end while Ending changed the turn")
		expect(MixLineRules.seatOf(ending, 1).phase == SeatPhase.Ending, why .. ": the Ending seat moved")
	end
end)

test(
	"a closed shift with no seat of the line's (the one a seat clocks the player out of) leaves the turn as it is",
	function()
		local line = hallWith({ 1 })
		seated(line, 1, 0)
		for _, why in SEAT_ENDS do
			if CLOSED[why] == true then
				local events = MixLineRules.seatEnded(line, 1, why, 1)
				expect(
					#events == 0 and MixLineRules.djOf(line) == 1,
					why .. ": another shift's close ended the new turn"
				)
			end
		end
	end
)

test("the two leave orders give one outcome: the book's stopped inside the line's close changes nothing", function()
	-- a 3-song DJ with a player waiting leaves the server; the line closes the shift (Ending), and inside that close the shift
	-- book's stopped callback arrives as ShiftEnded. Without the Ending phase that second end would end the turn again.
	local function leave(withStopped: boolean): { MixLineRules.Event }
		local line = hallWith({ 1, 2 })
		seated(line, 1, 0)
		MixLineRules.seated(line, 1, true)
		local at = 0
		for _ = 1, Turns.Songs do
			playSong(line, at)
			at += Turns.OnAirSeconds
		end
		MixLineRules.join(line, 2, at)
		local events = MixLineRules.seatEnded(line, 1, SeatEnd.Left, at)
		expect(MixLineRules.closing(line, 1), "the left DJ's seat was not Seated for the line to close")
		if withStopped then
			for _, e in MixLineRules.seatEnded(line, 1, SeatEnd.ShiftEnded, at) do
				table.insert(events, e)
			end
		end
		MixLineRules.closed(line, 1)
		return events
	end
	local alone, both = leave(false), leave(true)
	expect(#alone == #both, "the book's stopped added events")
	local ended = find(both, Kind.TurnEnd)
	expect(ended ~= nil and ended.outcome == Outcome.Completed, "a 3-song DJ who left was not Completed")
	local turnEnds = 0
	for _, e in both do
		turnEnds += if e.kind == Kind.TurnEnd then 1 else 0
	end
	expect(turnEnds == 1, "the turn ended " .. turnEnds .. " times")
end)

test(
	"the seat record: seated, placed, closing and closed; a gone B2B host's HostLeft carries gone and its outcome",
	function()
		local line = hallWith({ 1, 5 })
		seated(line, 1, 0)
		expect(MixLineRules.seatOf(line, 1).phase == SeatPhase.Off, "a take without the book's seat is already seated")
		MixLineRules.placed(line, 1, Side.Spot)
		expect(MixLineRules.seatOf(line, 1).slot == nil, "a player with no seat got a slot")
		MixLineRules.seated(line, 1, false)
		MixLineRules.placed(line, 1, Side.Rear)
		local seat = MixLineRules.seatOf(line, 1)
		expect(seat.phase == SeatPhase.Seated and seat.slot == Side.Rear and seat.earns == false, "the record")
		seat.slot = Side.Spot
		expect(MixLineRules.seatOf(line, 1).slot == Side.Rear, "seatOf handed out the record itself")
		local at = 0
		for _ = 1, Turns.Songs do
			playSong(line, at)
			at += Turns.OnAirSeconds
		end
		MixLineRules.invite(line, 1, 5, at, true)
		MixLineRules.accept(line, 5, at)
		local left = find(MixLineRules.seatEnded(line, 1, SeatEnd.Left, at), Kind.HostLeft)
		expect(left ~= nil and left.gone == true, "a host gone from the server would get a card")
		expect(left ~= nil and left.outcome == Outcome.Completed, "a host leaving after all songs is not Completed")
		expect(MixLineRules.closing(line, 1) and not MixLineRules.closing(line, 1), "closing is not once")
		MixLineRules.closed(line, 1)
		expect(MixLineRules.seatOf(line, 1).phase == SeatPhase.Off, "a closed seat is still held")
	end
)

-- ---------------------------------------------------------------- the pause (MixLineRules.setClosed, brief 61 items 146.3, 190.3)

-- pauses (closed true) or resumes the line at `at`; returns the events
local function setClosed(line: MixLineRules.Line, closed: boolean, at: number): { MixLineRules.Event }
	local events: { MixLineRules.Event } = {}
	MixLineRules.setClosed(line, closed, at, events)
	return events
end
local function count(events: { MixLineRules.Event }, kind: string): number
	local n = 0
	for _, e in events do
		if e.kind == kind then
			n += 1
		end
	end
	return n
end

test(
	"pausing emits one LineClosed and resuming one LineOpened; setting what the line already is emits nothing",
	function()
		local line = hallWith({ 1 })
		local closed = setClosed(line, true, 1)
		expect(count(closed, Kind.LineClosed) == 1 and #closed == 1, "pausing an idle line made other events")
		expect(#setClosed(line, true, 2) == 0, "pausing a paused line emitted again")
		local opened = setClosed(line, false, 3)
		expect(count(opened, Kind.LineOpened) == 1 and #opened == 1, "resuming an empty line made other events")
		expect(#setClosed(line, false, 4) == 0, "resuming an open line emitted again")
	end
)

test("while paused nobody is called, JOIN and LEAVE work and the order is kept", function()
	local line = hallWith({ 1, 2, 3 })
	setClosed(line, true, 0)
	expect(not has(MixLineRules.join(line, 1, 1), Kind.CallUp), "a paused line called a joiner at an idle booth")
	MixLineRules.join(line, 2, 2)
	MixLineRules.join(line, 3, 3)
	expect(has(MixLineRules.leaveLine(line, 2, 4), Kind.LeftLine), "LEAVE did not work in a paused line")
	expect(MixLineRules.placeOf(line, 1) == 1 and MixLineRules.placeOf(line, 3) == 2, "the paused line's order changed")
	expect(not has(MixLineRules.tick(line, 4 + LineCfg.CallUpSeconds), Kind.CallUp), "a tick called someone")
	expect(MixLineRules.stateOf(line, 1) == LineState.Waiting, "the head of a paused line is not waiting")
end)

test("(a) a call outstanding at the pause is withdrawn: the player stays first with their misses", function()
	local line = hallWith({ 1, 2 })
	seated(line, 1, 0)
	MixLineRules.join(line, 2, 1)
	local at = 0
	for _ = 1, Turns.Songs do
		playSong(line, at)
		at += Turns.OnAirSeconds
	end
	expect(MixLineRules.stateOf(line, 2) == LineState.CalledUp, "the rig's player 2 is not called up")
	local closed = setClosed(line, true, at)
	expect(has(closed, Kind.HandoverCancelled), "the handover begun for the withdrawn call was not cancelled")
	expect(
		MixLineRules.stateOf(line, 2) == LineState.Waiting and MixLineRules.placeOf(line, 2) == 1,
		"the withdrawn player is not first and waiting"
	)
	expect(line.entries[2].misses == 0, "withdrawing the call counted a miss")
	expect(has(MixLineRules.takeDecks(line, 2, at + 1), Kind.Refused), "a withdrawn call could still take the decks")
	expect(
		not has(MixLineRules.tick(line, at + LineCfg.CallUpSeconds), Kind.Missed),
		"the withdrawn call ran out as a miss"
	)
	expect(MixLineRules.stateOf(line, 1) == LineState.OnDecks, "the DJ is not back on the decks")
end)

test("(b) a handover under way completes into the incoming DJ's turn, and nobody is called after it", function()
	local line = hallWith({ 1, 2, 3 })
	seated(line, 1, 0)
	MixLineRules.join(line, 2, 1)
	MixLineRules.join(line, 3, 1)
	local at = 0
	for _ = 1, Turns.Songs do
		playSong(line, at)
		at += Turns.OnAirSeconds
	end
	expect(has(MixLineRules.takeDecks(line, 2, at), Kind.TookDecks), "the called-up player could not take the decks")
	local closed = setClosed(line, true, at + 1)
	expect(not has(closed, Kind.HandoverCancelled), "the pause unwound a handover under way")
	local ended = find(MixLineRules.onAir(line, at + 2), Kind.TurnEnd)
	expect(ended ~= nil and ended.id == 1 and ended.outcome == Outcome.Completed, "the outgoing turn did not complete")
	expect(MixLineRules.djOf(line) == 2, "the incoming DJ did not take the turn")
	at += 2
	for _ = 1, Turns.Songs do
		local events = MixLineRules.tick(line, at + Turns.OnAirSeconds)
		expect(not has(events, Kind.CallUp) and not has(events, Kind.HandoverBegan), "a paused line called the next")
		at += Turns.OnAirSeconds
		expect(not has(MixLineRules.onAir(line, at), Kind.CallUp), "a paused line called the next at a song")
	end
	expect(MixLineRules.djOf(line) == nil, "the incoming DJ's spent turn did not end at their next song")
	expect(MixLineRules.stateOf(line, 3) == LineState.Waiting, "player 3 is not waiting")
end)

test("(b) the incoming DJ leaving while paused cancels the handover and the outgoing DJ plays on", function()
	local line = hallWith({ 1, 2 })
	seated(line, 1, 0)
	MixLineRules.join(line, 2, 1)
	local at = 0
	for _ = 1, Turns.Songs do
		playSong(line, at)
		at += Turns.OnAirSeconds
	end
	MixLineRules.takeDecks(line, 2, at)
	setClosed(line, true, at)
	local left = MixLineRules.leaveDecks(line, 2, at + 1)
	expect(has(left, Kind.IncomingLeft) and has(left, Kind.HandoverCancelled), "the handover was not cancelled")
	expect(MixLineRules.stateOf(line, 1) == LineState.OnDecks, "the outgoing DJ is not on the decks")
end)

test(
	"closing never ends a turn before it is spent (the cap and a B2B guest's included); a spent turn ends at its next song",
	function()
		local line = hallWith({ 1, 2, 5 })
		seated(line, 1, 0)
		MixLineRules.invite(line, 1, 5, 1, true)
		MixLineRules.accept(line, 5, 1)
		MixLineRules.join(line, 2, 2)
		setClosed(line, true, 3)
		local cap = MixLineRules.capSeconds(line)
		local capped = MixLineRules.tick(line, cap + 1)
		expect(not has(capped, Kind.HandoverBegan) and not has(capped, Kind.TurnEnd), "the cap ended a paused turn")
		local at = cap + 2
		for _ = 1, Turns.Songs do
			expect(not has(playSong(line, at), Kind.TurnEnd), "a paused turn ended before it was spent")
			at += Turns.OnAirSeconds
		end
		expect(MixLineRules.djOf(line) == 1 and MixLineRules.guestOf(line) == 5, "the pair is not on the decks")
		local next = MixLineRules.onAir(line, at)
		local ended = find(next, Kind.TurnEnd)
		expect(
			ended ~= nil and ended.outcome == Outcome.Completed and ended.other == 5 and ended.carryOn ~= true,
			"the spent turn did not end Completed at the next song"
		)
		expect(MixLineRules.djOf(line) == nil and not has(next, Kind.CallUp), "a new turn started in a paused line")
		expect(MixLineRules.placeOf(line, 2) == 1, "the waiting player lost their place")
		expect(MixHallRelease.due(true, line), "the hall did not go back to the house with the line paused")
	end
)

test("a spent turn in a paused line ends at a house fill too, which counts no song", function()
	local line = hallWith({ 1 })
	seated(line, 1, 0)
	setClosed(line, true, 1)
	local at = 1
	for _ = 1, Turns.Songs do
		playSong(line, at)
		at += Turns.OnAirSeconds
	end
	local filled = MixLineRules.fill(line, at)
	local ended = find(filled, Kind.TurnEnd)
	expect(ended ~= nil and ended.outcome == Outcome.Completed, "the fill did not end the spent turn Completed")
	expect(not has(filled, Kind.SongCounted), "the fill that ended the turn counted a song")
end)

test("(c) resuming during a running turn calls nobody early; the call comes when the turn is due", function()
	local line = hallWith({ 1, 2 })
	seated(line, 1, 0)
	setClosed(line, true, 1)
	MixLineRules.join(line, 2, 2)
	local opened = setClosed(line, false, 3)
	expect(not has(opened, Kind.CallUp) and not has(opened, Kind.HandoverBegan), "resuming called someone early")
	local due = MixLineRules.tick(line, MixLineRules.capSeconds(line))
	local call = find(due, Kind.CallUp)
	expect(has(due, Kind.HandoverBegan) and call ~= nil and call.id == 2, "the due turn did not call the next")
end)

test("(d) resuming with no running turn calls the first in line at once", function()
	local line = hallWith({ 1, 2 })
	setClosed(line, true, 0)
	MixLineRules.join(line, 1, 1)
	MixLineRules.join(line, 2, 2)
	local call = find(setClosed(line, false, 3), Kind.CallUp)
	expect(call ~= nil and call.id == 1, "resuming did not call the first in line")
end)

test(
	"leaving the music area while waiting in a paused line is the one presence event: out past the grace drops",
	function()
		local line = hallWith({ 3 })
		setClosed(line, true, 0)
		MixLineRules.join(line, 3, 1)
		MixLineRules.setInHall(line, 3, false, 2)
		MixLineRules.tick(line, 2 + LineCfg.OutOfHallSeconds - 1)
		expect(MixLineRules.stateOf(line, 3) == LineState.Waiting, "the place ended before the grace")
		local dropped = find(MixLineRules.tick(line, 2 + LineCfg.OutOfHallSeconds), Kind.Dropped)
		expect(dropped ~= nil and dropped.id == 3, "a paused line kept a player out past the grace")
	end
)

test(
	"a B2B guest leaving mid-turn in a paused line, by LEAVE or out of the area, returns the decks to the host",
	function()
		local line = hallWith({ 1, 5 })
		seated(line, 1, 0)
		MixLineRules.invite(line, 1, 5, 1, true)
		MixLineRules.accept(line, 5, 1)
		setClosed(line, true, 3)
		expect(has(MixLineRules.leaveDecks(line, 5, 4), Kind.GuestLeft), "the guest could not leave")
		expect(MixLineRules.djOf(line) == 1 and MixLineRules.guestOf(line) == nil, "the host lost the decks")
		expect(MixLineRules.stateOf(line, 5) == nil, "the guest still holds a place")
		local out = hallWith({ 1, 5 })
		seated(out, 1, 0)
		MixLineRules.invite(out, 1, 5, 1, true)
		MixLineRules.accept(out, 5, 1)
		setClosed(out, true, 3)
		MixLineRules.setInHall(out, 5, false, 4)
		MixLineRules.tick(out, 4 + LineCfg.OutOfHallSeconds)
		expect(MixLineRules.stateOf(out, 5) == nil, "a guest out of the area past the grace kept the decks")
		expect(MixLineRules.djOf(out) == 1 and MixLineRules.guestOf(out) == nil, "the host lost the decks")
	end
)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
