--!strict
-- MixLineRules: the hall player DJ's line, turn, back to back and SKIP DJ vote as a state machine over plain data
-- (docs/detail-notes/61/dj-workflow.md sections 1, 2 and 4, brief 61 items 77 to 93). Pure Luau, no Roblox API: time is passed in
-- (seconds on one clock), nothing runs by itself, and every call returns the Events it caused, so the server only applies them.
-- This is the facade over MixLineQueue (the line and call-up), MixLineTurn (the turn and handover), MixLineB2b, MixLineVote (the vote
-- and bars), MixLinePresence (the hall), MixLineSeat (a DJ's seat) and MixLineHolds (who holds the decks); the names are
-- MixLineNames'. Every number is MixConfig's, every screen word MixNames'. The state is a Line table the caller owns (MixLineRules.new()); no module-level state.
-- Types: Line, Event (kind plus the fields that kind sets), Tally, Turn, Vote, Entry, Seat, SeatPhase, SeatEnd, Holds.
-- Names: Kind, Outcome, Refusal, Reason, SeatPhase, SeatEnd (MixLineNames; see there).
-- The seat (MixLineSeat; the one record of who holds a DJ seat, at which slot, earning or not): seated(line, id, earns),
--   placed(line, id, slot), closing(line, id) -> boolean, closed(line, id), seatOf(line, id) -> Seat, gone(why) -> boolean, and
--   seatEnded(line, id, why, now) -> { Event }: the one input for every way a seat ends (why a MixLineNames.SeatEnd: the player
--   left the server, the shift book ended the shift, idle, staff removal, out of the area: tick feeds that one, the player
--   asked to leave the decks: MixLine's Verb.Leave). However the seat ends, the turn's
--   outcome, the cards and the line's events are decided here once; a seat already Ending (the line is closing it) is left as
--   it is, so the order two ends arrive in changes nothing.
-- The area: setInHall(line, id, inHall, now), the one in or out of the music area event for every player, line or not, and
--   setAbsent(line, id, absent), whether the player has no character to place. A place holder out of the area loses every place
--   they hold through one path (MixLinePresence): the line drops their entry and their seat ends as SeatEnd.OutOfArea; a deck
--   holder (the DJ, the guest, the incoming DJ) present out of the area at the next tick, anyone else (and an absent deck holder)
--   once out for MixConfig.Line.OutOfHallSeconds.
-- The line: new(), join(line, id, now), leaveLine(line, id, now), tick(line, now), placeOf(line, id), placeText(line, id)
--   (YOU ARE 3RD), stateOf(line, id) (a MixNames.LineState name, nil for a stranger), djOf(line), guestOf(line).
-- The decks: takeDecks(line, id, now), untake(line, id, now) (a take the decks refused: back at the head of the line with the
--   misses they had, called again with a fresh call window),
--   onAir(line, now), offAir(line), fill(line, now), leaveDecks(line, id, now) (the turn left with no seat to end: a refused
--   seat's roll back; a player's own leave is seatEnded(..., SeatEnd.Asked)),
--   remove(line, now, bar) (staff), setLongestTrack(line, seconds or nil), capSeconds(line),
--   longestTrack(keys, lengthOf) (the longest of the keys' lengths, nil with none). See MixLineTurn.
-- Who holds the decks (MixLineHolds; a projection of the line, never a copy of it): decksOf(line, now) -> Holds (each deck's
--   owner, who is locked Idle or ReadOnly, who is cap locked), dealGuest(line, guest, deck) (the glue records the deck a joining
--   guest holds) and guestDeck(line).
-- The pause (brief 61 items 146.3 and 190.3: a venue's event night): setClosed(line, closed, now, events) appends LineClosed when it
--   pauses the line and LineOpened when it resumes it (nothing when the line already is so), then settles. Its rules:
--   - closing never ends or shortens a turn before it is spent (a B2B guest's included); while paused a spent turn does not carry
--     on: it ends Completed at its natural end, the DJ's next song or a house fill (MixLineTurn), and no new turn starts after it;
--   - while paused nobody is called and no handover begins: the line counts as empty for calling (MixLineQueue.hasCallable,
--     callNext), so MixHallRelease.due gives the hall back to the house once the last turn ends, whoever waits;
--   - JOIN and LEAVE work while paused and the order is kept; SKIP DJ, the presence rule and every seat end are unchanged;
--   - (a) a call outstanding when the line pauses (called, not yet on the decks) is withdrawn: that player stays first, waiting,
--     with their misses; a handover begun for that call is cancelled (HandoverCancelled);
--   - (b) a handover already under way (the incoming DJ took the decks in the overlap) completes into the incoming DJ's turn, which
--     runs as any turn does while paused;
--   - (c) resuming during a running turn calls nobody early: the line calls as usual when that turn is due (a turn already spent
--     or past its cap is due at once, so its handover begins and the first in line is called);
--   - (d) resuming with no running turn calls the first in line at once.
-- Back to back: invite(line, host, guest, now, may), accept(line, guest, now), decline(line, guest). GuestJoined carries the invitation
--   snapshot `may` for information. The server determines earnings at booking and payment.
-- The vote: canStartVote(line, now), voteStart(line, id, now), voteCast(line, id, approve, now), tally(line), tallyText(line) (YES 2 OF 3
--   NEEDED), isBarred(line, id, now).
-- Tested by studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_rules.luau.
local MixLineB2b = require("./MixLineB2b")
local MixLineData = require("./MixLineData")
local MixLineHolds = require("./MixLineHolds")
local MixLineNames = require("./MixLineNames")
local MixLinePresence = require("./MixLinePresence")
local MixLineQueue = require("./MixLineQueue")
local MixLineSeat = require("./MixLineSeat")
local MixLineTurn = require("./MixLineTurn")
local MixLineVote = require("./MixLineVote")

export type Event = MixLineData.Event
export type Entry = MixLineData.Entry
export type Invite = MixLineData.Invite
export type Turn = MixLineData.Turn
export type Vote = MixLineData.Vote
export type Line = MixLineData.Line
export type Tally = MixLineData.Tally
export type Seat = MixLineData.Seat
export type SeatPhase = MixLineNames.SeatPhase
export type SeatEnd = MixLineNames.SeatEnd
export type Holds = MixLineHolds.Holds

local MixLineRules = {
	Kind = MixLineNames.Kind,
	Outcome = MixLineNames.Outcome,
	Refusal = MixLineNames.Refusal,
	Reason = MixLineNames.Reason,
	SeatPhase = MixLineNames.SeatPhase,
	SeatEnd = MixLineNames.SeatEnd,
	new = MixLineData.new,
	seated = MixLineSeat.seated,
	placed = MixLineSeat.placed,
	closing = MixLineSeat.closing,
	closed = MixLineSeat.closed,
	seatOf = MixLineSeat.seatOf,
	gone = MixLineSeat.gone,
	setLongestTrack = MixLineData.setLongestTrack,
	capSeconds = MixLineData.capSeconds,
	longestTrack = MixLineData.longestTrack,
	isBarred = MixLineData.isBarred,
	setInHall = MixLinePresence.setInHall,
	setAbsent = MixLinePresence.setAbsent,
	placeOf = MixLineQueue.placeOf,
	placeText = MixLineQueue.placeText,
	stateOf = MixLineQueue.stateOf,
	offAir = MixLineTurn.offAir,
	canStartVote = MixLineVote.canStartVote,
	tally = MixLineVote.tally,
	tallyText = MixLineVote.tallyText,
	decksOf = MixLineHolds.decksOf,
	dealGuest = MixLineHolds.deal,
	guestDeck = MixLineHolds.guestDeck,
}

-- after every change: a handover begins or is cancelled and the next player is called (MixLineTurn.advance), and every place
-- holder out of the music area has its clock (MixLinePresence.track)
local function settle(line: Line, now: number, events: { Event })
	MixLineTurn.advance(line, now, events)
	MixLinePresence.track(line, now)
end

function MixLineRules.djOf(line: Line): number?
	local t = line.turn
	if t == nil then
		return nil
	end
	return t.dj
end

function MixLineRules.guestOf(line: Line): number?
	local t = line.turn
	if t == nil then
		return nil
	end
	return t.guest
end

function MixLineRules.setClosed(line: Line, closed: boolean, now: number, events: { Event })
	MixLineQueue.setClosed(line, closed, now, events)
	settle(line, now, events)
end

function MixLineRules.join(line: Line, id: number, now: number): { Event }
	local events: { Event } = {}
	MixLineQueue.join(line, id, now, events)
	settle(line, now, events)
	return events
end

function MixLineRules.leaveLine(line: Line, id: number, now: number): { Event }
	local events: { Event } = {}
	MixLineQueue.leave(line, id, events)
	settle(line, now, events)
	return events
end

function MixLineRules.seatEnded(line: Line, id: number, why: SeatEnd, now: number): { Event }
	local events: { Event } = {}
	MixLineSeat.ended(line, id, why, now, events)
	settle(line, now, events)
	return events
end

function MixLineRules.takeDecks(line: Line, id: number, now: number): { Event }
	local events: { Event } = {}
	MixLineTurn.takeDecks(line, id, now, events)
	settle(line, now, events)
	return events
end

function MixLineRules.untake(line: Line, id: number, now: number): { Event }
	local events: { Event } = {}
	MixLineTurn.untake(line, id, now, events)
	settle(line, now, events)
	return events
end

function MixLineRules.onAir(line: Line, now: number): { Event }
	local events: { Event } = {}
	MixLineTurn.onAir(line, now, events)
	settle(line, now, events)
	return events
end

function MixLineRules.fill(line: Line, now: number): { Event }
	local events: { Event } = {}
	MixLineTurn.fill(line, now, events)
	settle(line, now, events)
	return events
end

function MixLineRules.leaveDecks(line: Line, id: number, now: number): { Event }
	local events: { Event } = {}
	MixLineTurn.leaveDecks(line, id, now, events)
	settle(line, now, events)
	return events
end

function MixLineRules.remove(line: Line, now: number, barThem: boolean): { Event }
	local events: { Event } = {}
	MixLineVote.remove(line, now, barThem, events)
	settle(line, now, events)
	return events
end

function MixLineRules.invite(line: Line, host: number, guest: number, now: number, may: boolean): { Event }
	local events: { Event } = {}
	MixLineB2b.invite(line, host, guest, now, may, events)
	return events
end

function MixLineRules.accept(line: Line, guest: number, now: number): { Event }
	local events: { Event } = {}
	MixLineB2b.accept(line, guest, now, events)
	MixLinePresence.track(line, now)
	return events
end

function MixLineRules.decline(line: Line, guest: number): { Event }
	local events: { Event } = {}
	MixLineB2b.decline(line, guest, events)
	return events
end

function MixLineRules.voteStart(line: Line, id: number, now: number): { Event }
	local events: { Event } = {}
	MixLineVote.start(line, id, now, events)
	settle(line, now, events)
	return events
end

function MixLineRules.voteCast(line: Line, id: number, approve: boolean, now: number): { Event }
	local events: { Event } = {}
	MixLineVote.cast(line, id, approve, now, events)
	settle(line, now, events)
	return events
end

-- The booking holder also drives expiry when the venue tick is gone.
function MixLineRules.deadlineFor(line: Line): (number) -> { Event }
	return function(now: number)
		local events: { Event } = {}
		MixLineVote.check(line, now, events)
		settle(line, now, events)
		return events
	end
end

function MixLineRules.tick(line: Line, now: number): { Event }
	local events: { Event } = {}
	MixLineB2b.expire(line, now, events)
	MixLineQueue.expireCalls(line, now, events)
	MixLinePresence.endOutOfArea(line, now, events)
	MixLineVote.check(line, now, events)
	MixLineTurn.count(line, now, events)
	settle(line, now, events)
	return events
end

return table.freeze(MixLineRules)
