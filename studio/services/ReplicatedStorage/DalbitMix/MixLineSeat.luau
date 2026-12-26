--!strict
-- MixLineSeat: a DJ's seat on the line chip's shift as a state machine over the Line's `seats` record (brief 61 item 174, the
-- state audit's findings 1 and 7). Pure Luau, no Roblox API; requires MixLineData, MixLineNames, MixLineQueue and MixLineTurn.
-- The record is the one source of who holds a seat, where they stand (a MixLineSpot.SideName) and whether they earn; the server
-- glue (MixLineApply) feeds the shift book's answers in and reads the record, and keeps no copy.
-- The phases (MixLineNames.SeatPhase): Off (no record), Seated (the shift book holds the seat), Ending (the line is closing the
-- shift: a seat end that arrives meanwhile, such as the shift book's own stopped callback inside the close, changes nothing).
--   seated(line, id, earns)          the shift book took the seat: Seated, earning `earns`, at no slot yet
--   placed(line, id, slot)           a seated player stands at slot (nothing for a player with no seat)
--   closing(line, id) -> boolean     Seated becomes Ending; true when it was Seated (the caller then closes the shift and calls
--                                    closed), false otherwise (nothing to close)
--   closed(line, id)                 the shift is closed: Off
--   seatOf(line, id) -> Seat         a copy of the record; Off (no slot, no earning) without one
--   ended(line, id, why, now, events) -- every way a seat ends (MixLineNames.SeatEnd), one rule: a seat that is Ending stays as
--       it is; otherwise the player leaves the turn (MixLineTurn.leaveDecks: the outcome is the turn's, the same whatever ended
--       it). What `why` changes is only what END says of it: gone (the player left the server: they leave the hall and the line,
--       and a B2B host's HostLeft carries gone, so no card), forfeit (staff removal or a passed SKIP DJ vote: the turn the player
--       is the DJ or guest of ends Forfeit, SKIPPED with no SHIFT, rather than by the songs counted; OutOfArea, fed by
--       MixLinePresence, and Asked, the player's own LEAVE, change nothing of it: the shift book has closed nothing, so the
--       line closes the seat as the turn ends and the card reads as any other leave) and closed (the shift book has closed a shift already: when it holds
--       the player's seat, the record goes Off and the line does not close it again; when it holds none, the shift that closed
--       was another one, such as the one a seat clocks the player out of, and the turn is left as it is)
--   gone(why) -> boolean             END's gone for why
--   holdsDecks(line, id) -> boolean  the player holds a deck: the turn's DJ or guest, or the incoming DJ
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLineSeat. Tested through tests/mix_line_rules.luau and the server's
-- tests/mix_line.luau.
local MixLineData = require("./MixLineData")
local MixLineNames = require("./MixLineNames")
local MixLineQueue = require("./MixLineQueue")
local MixLineSpot = require("./MixLineSpot")
local MixLineTurn = require("./MixLineTurn")

type Line = MixLineData.Line
type Seat = MixLineData.Seat
type Event = MixLineData.Event
type SeatEnd = MixLineNames.SeatEnd

local Phase, Kind, Outcome = MixLineNames.SeatPhase, MixLineNames.Kind, MixLineNames.Outcome

-- what each way a seat ends means for the line
type EndRule = { gone: boolean, closed: boolean, forfeit: boolean }
local END: { [SeatEnd]: EndRule } = table.freeze({
	Left = table.freeze({ gone = true, closed = false, forfeit = false }),
	ShiftEnded = table.freeze({ gone = false, closed = true, forfeit = false }),
	Idle = table.freeze({ gone = false, closed = true, forfeit = false }),
	Removed = table.freeze({ gone = false, closed = false, forfeit = true }),
	OutOfArea = table.freeze({ gone = false, closed = false, forfeit = false }),
	Asked = table.freeze({ gone = false, closed = false, forfeit = false }),
} :: { [SeatEnd]: EndRule })

local MixLineSeat = {}

function MixLineSeat.seated(line: Line, id: number, earns: boolean)
	line.seats[id] = { phase = Phase.Seated, slot = nil, earns = earns }
end

function MixLineSeat.placed(line: Line, id: number, slot: MixLineSpot.SideName)
	local seat = line.seats[id]
	if seat ~= nil then
		seat.slot = slot
	end
end

function MixLineSeat.closing(line: Line, id: number): boolean
	local seat = line.seats[id]
	if seat == nil or seat.phase ~= Phase.Seated then
		return false
	end
	seat.phase = Phase.Ending
	return true
end

function MixLineSeat.closed(line: Line, id: number)
	line.seats[id] = nil
end

function MixLineSeat.seatOf(line: Line, id: number): Seat
	local seat = line.seats[id]
	if seat == nil then
		return { phase = Phase.Off, slot = nil, earns = false }
	end
	return table.clone(seat)
end

function MixLineSeat.gone(why: SeatEnd): boolean
	return END[why].gone
end

function MixLineSeat.holdsDecks(line: Line, id: number): boolean
	local incoming = line.incoming
	return MixLineData.isPair(line, id) or (incoming ~= nil and incoming.dj == id)
end

function MixLineSeat.ended(line: Line, id: number, why: SeatEnd, now: number, events: { Event })
	local rule = END[why]
	if rule.gone then
		line.hall[id] = nil
		line.absent[id] = nil
		if line.entries[id] ~= nil then
			MixLineQueue.leave(line, id, events)
		end
	end
	local seat = line.seats[id]
	if seat ~= nil and seat.phase == Phase.Ending then
		return
	end
	if rule.closed and not line.candidate then
		if seat == nil then
			return
		end
		line.seats[id] = nil
	end
	if not MixLineSeat.holdsDecks(line, id) then
		return
	end
	if rule.forfeit and MixLineData.isPair(line, id) then
		MixLineTurn.finish(line, Outcome.Forfeit, now, events)
		return
	end
	local from = #events + 1
	MixLineTurn.leaveDecks(line, id, now, events)
	if rule.gone then
		for at = from, #events do
			local event = events[at]
			if (line.candidate or event.kind == Kind.HostLeft) and event.id == id then
				event.gone = true
			end
		end
	end
end

return table.freeze(MixLineSeat)
