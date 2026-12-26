--!strict
-- MixLineData: the DJ line's state types and the small helpers every line module shares. Pure Luau, no Roblox API; requires
-- MixConfig, MixLineNames and MixLineSpot (types). The Line is a plain table the caller owns (new()); no module-level state.
-- Types: Event (kind plus the fields that kind sets), Entry, Invite, Dealt, Turn, Vote, Seat (a DJ seat's record: MixLineSeat), Line
-- (its hall, away and absent are MixLinePresence's; closed is MixLineQueue.setClosed's, nil or true), Tally.
--   new()                      -- an empty Line
--   emit(events, event)        -- appends an event
--   refuse(events, id, reason, about?) -- appends a Refused event with a MixLineNames.Refusal reason; `about` (the event's other)
--                              -- names the other player a B2B invite's refusal is about (the guest, when the host's pair is
--                              -- busy, the guest is out of the hall or barred), nil when it describes the presser's own press
--   isPair(line, id)           -- the DJ or the guest of the current turn
--   isSpent(turn)              -- every song counted and no handover begun
--   isBarred(line, id, now)    -- a vote's bar is still running
--   setLongestTrack(line, seconds or nil), capSeconds(line) -- the turn cap: songs x longest track + extra
--   longestTrack(keys, lengthOf) -- the longest length lengthOf gives among keys (nil for a key without one), nil with none
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLineData. Tested through tests/mix_line_rules.luau and, for the turn cap and
-- longestTrack, ServerScriptService/DalbitMix/tests/mix_line_cap.luau.
local MixBallot = require("./MixBallot")
local MixConfig = require("./MixConfig")
local MixLineNames = require("./MixLineNames")
local MixLineSpot = require("./MixLineSpot")

local Turns = MixConfig.Turn
local Kind = MixLineNames.Kind

export type Event = {
	kind: string,
	closes: { MixBallot.Close }?,
	verdicts: { MixBallot.Verdict }?,
	suppressCard: boolean?,
	id: number?, -- the player the event is about
	other: number?, -- the second player: the guest or host, the next DJ
	place: number?,
	outcome: string?,
	reason: string?,
	at: number?,
	expiresAt: number?,
	count: number?, -- songs counted, or declines so far
	yes: number?,
	needed: number?,
	voters: number?,
	approve: boolean?,
	may: boolean?,
	deferred: boolean?, -- TurnEnd settles a handover after the vote
	carryOn: boolean?, -- the turn ended on a rollover: the same DJ carries on in a new turn
	rough: boolean?, -- the song counted was a house fill
	blocked: boolean?,
	gone: boolean?, -- a HostLeft's host left the server (MixLineRules.seatEnded, SeatEnd.Left)
}
export type Entry = { id: number, misses: number, calledAt: number? }
export type Invite = { guest: number, may: boolean, expiresAt: number }
-- the deck a back to back guest holds (the host holds the other), as the glue dealt it when they joined (MixLineHolds.deal)
export type Dealt = { guest: number, deck: string }
export type Turn = {
	dj: number,
	guest: number?,
	may: boolean, -- the guest may DJ
	startedAt: number,
	counted: number,
	onAirSince: number?,
	fills: number,
	handover: boolean,
	voteSpent: boolean,
	invite: Invite?,
	declines: { [string]: number },
	misses: number, -- the call-ups the DJ missed in the line before this take, kept if the decks refuse it (MixLineTurn.untake)
	dealt: Dealt?, -- the guest's deck; it counts only while its guest is the turn's guest
}
export type Vote = {
	subject: MixBallot.State?,
	departed: Event?, -- host or guest who left a completed pair before its vote settled
	turn: Turn,
	voters: { [number]: boolean },
	ballots: { [number]: boolean },
	voterCount: number,
	needed: number,
	endsAt: number,
}
-- a DJ seat: its phase (never Off: an Off seat has no record), where its player stands (nil until placed) and whether they earn
export type Seat = { token: string?, phase: MixLineNames.SeatPhase, slot: MixLineSpot.SideName?, earns: boolean }
export type Line = {
	candidate: boolean?,
	entries: { [number]: Entry },
	queue: { number },
	hall: { [number]: boolean },
	away: { [number]: number }, -- since when a place holder has been out of the music area (MixLinePresence)
	absent: { [number]: boolean }, -- the players with no character to place (MixLinePresence.setAbsent), true while absent
	bars: { [number]: number },
	vote: Vote?, -- MixLineVote owns the ballot, whose turn can outlast a handover
	turn: Turn?,
	incoming: Turn?,
	seats: { [number]: Seat }, -- the one record of who holds a DJ seat (MixLineSeat)
	longestTrackSeconds: number?,
	closed: boolean?, -- the line is paused: nobody is called and no new turn starts (MixLineQueue.setClosed); nil while open
}
export type Tally = { yes: number, needed: number, voters: number, endsAt: number }

local MixLineData = {}

function MixLineData.new(): Line
	return {
		entries = {},
		queue = {},
		hall = {},
		away = {},
		absent = {},
		bars = {},
		vote = nil,
		turn = nil,
		incoming = nil,
		seats = {},
		longestTrackSeconds = nil,
		closed = nil,
	}
end

function MixLineData.emit(events: { Event }, event: Event)
	table.insert(events, event)
end

function MixLineData.refuse(events: { Event }, id: number, reason: string, about: number?)
	local event: Event = { kind = Kind.Refused, id = id, reason = reason, other = about }
	table.insert(events, event)
end

function MixLineData.setLongestTrack(line: Line, seconds: number?)
	line.longestTrackSeconds = seconds
end

function MixLineData.longestTrack(keys: { string }, lengthOf: (key: string) -> number?): number?
	local longest: number? = nil
	for _, key in keys do
		local seconds = lengthOf(key)
		if seconds ~= nil and (longest == nil or seconds > longest) then
			longest = seconds
		end
	end
	return longest
end

function MixLineData.capSeconds(line: Line): number
	local longest = line.longestTrackSeconds
	if longest == nil then
		longest = Turns.CapFallbackTrackSeconds
	end
	return Turns.Songs * (longest :: number) + Turns.CapExtraSeconds
end

function MixLineData.isPair(line: Line, id: number): boolean
	local t = line.turn
	return t ~= nil and (t.dj == id or t.guest == id)
end

-- An outgoing pair awaiting settlement cannot take another seat on the same line.
function MixLineData.awaitingVote(line: Line, id: number): boolean
	local vote = line.vote
	if vote ~= nil and vote.subject ~= nil then
		return MixBallot.pending(vote.subject, id)
	end
	return vote ~= nil
		and (
			(vote.departed ~= nil and vote.departed.id == id)
			or (vote.turn ~= line.turn and (vote.turn.dj == id or vote.turn.guest == id))
		)
end

function MixLineData.isSpent(t: Turn): boolean
	return t.counted >= Turns.Songs and not t.handover
end

function MixLineData.isBarred(line: Line, id: number, now: number): boolean
	local barEnd = line.bars[id]
	return barEnd ~= nil and now < barEnd
end

return table.freeze(MixLineData)
