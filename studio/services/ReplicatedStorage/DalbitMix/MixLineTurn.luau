--!strict
-- MixLineTurn: the DJ's turn and the handover. Pure Luau, no Roblox API; requires MixConfig, MixLineNames, MixLineData and
-- MixLineQueue. Time is passed in; each function appends the Events it caused to the list it is given.
-- "On air" is the doc's own 30 s of being the louder deck, so the last song going on air is its count. A turn that has counted all its
-- songs with nobody waiting is spent: the DJ's next song (or fill) starts a new turn, while a join, or the cap, begins the handover.
-- At the cap the handover begins as if the last song had gone on air, so it ends Completed. An incoming DJ's turn starts when their
-- first song is the louder deck. While the line is paused (MixLineQueue.setClosed) it counts as empty for calling, and a spent turn
-- does not carry on: the DJ's next song (or a fill) ends it Completed instead, so no new turn starts.
--   advance(line, now, events)         -- begins or cancels a handover and calls the next player; runs after every change; while
--                                         the line is paused it begins none, cancels one with nobody called and calls nobody
--   takeDecks(line, id, now, events)   -- the called-up player (with a DJ still on, the incoming one waits)
--   untake(line, id, now, events)      -- a take the decks refused: the turn (or the incoming one) it began is undone and the player is
--                                         back at the head of the line with the misses they had, called again with a fresh call
--                                         window (MixLineQueue.callNext's CallUp)
--   onAir(line, now, events), offAir(line), fill(line, now, events), count(line, now, events)
--   leaveDecks(line, id, now, events)  -- the DJ, the guest or the incoming DJ gives up the decks; the DJ's TurnEnd, or a B2B
--                                         host's HostLeft, carries the outcome: Completed after all songs counted, else Left
--   TurnPending reserves a completed turn's SHIFT until its vote resolves while the incoming DJ starts immediately.
--   finish(line, outcome, now, events) -- ends the turn; an incoming DJ becomes the turn
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLineTurn. Tested through tests/mix_line_rules.luau.
local MixBallot = require("./MixBallot")
local MixConfig = require("./MixConfig")
local MixLineData = require("./MixLineData")
local MixLineNames = require("./MixLineNames")
local MixLineQueue = require("./MixLineQueue")

type Line = MixLineData.Line
type Turn = MixLineData.Turn
type Event = MixLineData.Event

local Kind, Outcome, Refusal, Reason =
	MixLineNames.Kind, MixLineNames.Outcome, MixLineNames.Refusal, MixLineNames.Reason
local Turns, LineCfg = MixConfig.Turn, MixConfig.Line
local emit, refuse, isSpent = MixLineData.emit, MixLineData.refuse, MixLineData.isSpent

local MixLineTurn = {}

local function beginHandover(t: Turn, events: { Event })
	t.handover = true
	emit(events, { kind = Kind.HandoverBegan, id = t.dj, other = t.guest })
end

function MixLineTurn.advance(line: Line, now: number, events: { Event })
	local t = line.turn
	if t ~= nil and line.incoming == nil then
		local due = isSpent(t) or (not t.handover and now - t.startedAt >= MixLineData.capSeconds(line))
		if due and not t.handover and MixLineQueue.hasCallable(line) then
			beginHandover(t, events)
		elseif t.handover and not MixLineQueue.anyCalled(line) and not MixLineQueue.hasCallable(line) then
			t.handover = false
			emit(events, { kind = Kind.HandoverCancelled, id = t.dj })
		end
	end
	MixLineQueue.callNext(line, now, events)
end

-- all songs counted is Completed, else Short (a soft end)
local function softOutcome(t: Turn): string
	if t.counted >= Turns.Songs then
		return Outcome.Completed
	end
	return Outcome.Short
end

-- Bind the work end before changing controllers, even if the verdict lands on the same tick.
local function endWork(line: Line, event: Event, events: { Event })
	if line.candidate then
		local vote = line.vote
		local state = if vote ~= nil then vote.subject else nil
		local closes: { MixBallot.Close } = {}
		local function close(id: number?)
			if id == nil then
				return
			end
			local seat = line.seats[id]
			if seat ~= nil and seat.token ~= nil then
				table.insert(closes, MixBallot.detach(state, id, seat.token, event.outcome))
			end
		end
		close(event.id)
		if event.kind == Kind.TurnEnd then
			close(event.other)
		end
		event.closes = closes
	end
	emit(events, event)
end

-- The departing player gives up the decks immediately. The vote still covers both shifts.
local function leavePair(line: Line, t: Turn, event: Event, events: { Event })
	local vote = line.vote
	if vote ~= nil and vote.turn == t and t.handover and vote.departed == nil then
		vote.departed = event
	else
		endWork(line, event, events)
	end
end

function MixLineTurn.finish(line: Line, outcome: string, now: number, events: { Event })
	local t = line.turn :: Turn
	local vote = line.vote
	if vote ~= nil and vote.turn == t and outcome == Outcome.Completed then
		emit(events, { kind = Kind.TurnPending, id = t.dj, other = t.guest })
	else
		if vote ~= nil and vote.turn == t then
			emit(events, { kind = Kind.VoteFailed, id = t.dj, reason = Reason.Ended })
			if vote.departed ~= nil then
				emit(events, vote.departed)
			end
			line.vote = nil
		end
		endWork(line, { kind = Kind.TurnEnd, id = t.dj, other = t.guest, outcome = outcome, count = t.counted }, events)
	end
	line.turn = line.incoming
	line.incoming = nil
	local nextTurn = line.turn
	if nextTurn ~= nil then
		nextTurn.startedAt = now
	end
end

local function rollover(line: Line, now: number, events: { Event })
	local old = line.turn :: Turn
	endWork(line, {
		kind = Kind.TurnEnd,
		id = old.dj,
		other = old.guest,
		outcome = Outcome.Completed,
		count = old.counted,
		carryOn = true,
	}, events)
	local fresh = MixLineTurn.newTurn(old.dj, now)
	fresh.guest, fresh.may, fresh.invite, fresh.dealt = old.guest, old.may, old.invite, old.dealt
	local vote = line.vote
	if vote ~= nil and vote.turn == old then
		vote.turn = fresh
	end
	line.turn = fresh
end

-- a spent turn at the DJ's next song or a fill: it carries on in a new turn, or ends Completed while the line is paused; true
-- when it ended
local function endSpent(line: Line, now: number, events: { Event }): boolean
	if line.closed == true then
		MixLineTurn.finish(line, Outcome.Completed, now, events)
		return true
	end
	rollover(line, now, events)
	return false
end

function MixLineTurn.newTurn(dj: number, now: number): Turn
	return {
		dj = dj,
		guest = nil,
		may = false,
		startedAt = now,
		counted = 0,
		onAirSince = nil,
		fills = 0,
		handover = false,
		voteSpent = false,
		invite = nil,
		declines = {},
		misses = 0,
		dealt = nil,
	}
end

function MixLineTurn.takeDecks(line: Line, id: number, now: number, events: { Event })
	local entry = line.entries[id]
	if entry == nil or entry.calledAt == nil then
		refuse(events, id, Refusal.NotCalled)
	elseif now - entry.calledAt >= LineCfg.CallUpSeconds then
		refuse(events, id, Refusal.Expired)
	else
		MixLineQueue.dequeue(line, id)
		local turn = MixLineTurn.newTurn(id, now)
		turn.misses = entry.misses
		local outgoing = line.turn
		if outgoing == nil then
			line.turn = turn
		else
			line.incoming = turn
		end
		emit(events, { kind = Kind.TookDecks, id = id, other = if outgoing ~= nil then outgoing.dj else nil })
	end
end

function MixLineTurn.untake(line: Line, id: number, now: number, events: { Event })
	local t, incoming = line.turn, line.incoming
	local undone: Turn
	if incoming ~= nil and incoming.dj == id then
		undone, line.incoming = incoming, nil
	elseif t ~= nil and t.dj == id then
		undone, line.turn = t, nil
	else
		refuse(events, id, Refusal.NotDj)
		return
	end
	line.entries[id] = { id = id, misses = undone.misses, calledAt = nil }
	table.insert(line.queue, 1, id)
	MixLineQueue.callNext(line, now, events)
end

-- a deck became the louder one: starts the 30 s clock; with an incoming DJ their first song ends the handover
function MixLineTurn.onAir(line: Line, now: number, events: { Event })
	local t = line.turn
	if t == nil then
		refuse(events, 0, Refusal.NoTurn)
	elseif line.incoming ~= nil then
		MixLineTurn.finish(line, Outcome.Completed, now, events)
		local nextTurn = line.turn
		if nextTurn ~= nil then
			nextTurn.onAirSince = now
		end
	elseif not t.handover then
		if isSpent(t) then
			if endSpent(line, now, events) then
				return
			end
			t = line.turn :: Turn
		end
		t.onAirSince = now
	end
end

function MixLineTurn.offAir(line: Line)
	local t = line.turn
	if t ~= nil then
		t.onAirSince = nil
	end
end

local function countSong(t: Turn, rough: boolean, events: { Event })
	t.counted += 1
	t.onAirSince = nil
	emit(events, { kind = Kind.SongCounted, id = t.dj, count = t.counted, rough = rough })
end

-- the on-air song counts once its clock has run
function MixLineTurn.count(line: Line, now: number, events: { Event })
	local t = line.turn
	if t ~= nil and t.onAirSince ~= nil and t.counted < Turns.Songs and now - t.onAirSince >= Turns.OnAirSeconds then
		countSong(t, false, events)
	end
end

-- the house filled silence: one ROUGH song, nobody's during a handover; a second fill ends the turn softly
function MixLineTurn.fill(line: Line, now: number, events: { Event })
	local t = line.turn
	if t == nil then
		refuse(events, 0, Refusal.NoTurn)
	elseif line.incoming == nil and not t.handover then
		if isSpent(t) then
			if endSpent(line, now, events) then
				return
			end
			t = line.turn :: Turn
		end
		t.fills += 1
		countSong(t, true, events)
		if t.fills >= Turns.Fills then
			MixLineTurn.finish(line, softOutcome(t), now, events)
		end
	end
end

function MixLineTurn.leaveDecks(line: Line, id: number, now: number, events: { Event })
	local t, incoming = line.turn, line.incoming
	if t ~= nil and t.dj == id then
		local guest = t.guest
		-- leaving after all songs counted is Completed, before it Left
		local outcome = if t.counted >= Turns.Songs then Outcome.Completed else Outcome.Left
		if guest ~= nil then
			leavePair(
				line,
				t,
				{ kind = Kind.HostLeft, id = id, other = guest, count = t.counted, outcome = outcome },
				events
			)
			t.dj, t.guest = guest, nil
			t.invite = nil
		else
			MixLineTurn.finish(line, outcome, now, events)
		end
	elseif t ~= nil and t.guest == id then
		leavePair(line, t, { kind = Kind.GuestLeft, id = id, other = t.dj, count = t.counted }, events)
		t.guest = nil
	elseif incoming ~= nil and incoming.dj == id then
		line.incoming = nil
		endWork(line, { kind = Kind.IncomingLeft, id = id }, events)
	else
		refuse(events, id, Refusal.NotDj)
	end
end

return table.freeze(MixLineTurn)
