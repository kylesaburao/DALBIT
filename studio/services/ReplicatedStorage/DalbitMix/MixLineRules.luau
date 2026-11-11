--!strict
-- MixLineRules: the hall player DJ's line, turn, back to back and SKIP DJ vote as a state machine over plain data
-- (docs/detail-notes/61/dj-workflow.md sections 1, 2 and 4, brief 61 items 77 to 93). Pure Luau, no Roblox API: time is passed in
-- (seconds on one clock), nothing runs by itself, and every call returns the Events it caused, so the server only applies them.
-- Requires MixConfig and MixNames. Every number is MixConfig's, every screen word MixNames'. The state is a Line table the caller
-- owns (MixLineRules.new()); no module-level state.
-- Types: Line (the whole state), Event (kind plus the fields that kind sets), Tally (the vote's count), Turn, Vote, Entry.
--   MixLineRules.Kind      -- event kinds: Joined, LeftLine, CallUp, Missed, Dropped, TookDecks, HandoverBegan, HandoverCancelled,
--                             TurnEnd, SongCounted, InviteSent, InviteExpired, InviteDeclined, GuestJoined, GuestLeft, HostLeft,
--                             IncomingLeft, VoteStarted, VoteBallot, VotePassed, VoteFailed, Barred, Refused
--   MixLineRules.Outcome   -- a turn's end: Completed (all songs counted, voted off or not), Forfeit (voted off or removed), Left
--                             (left or disconnected before all songs counted), Short (ended by the cap or a second silence fill
--                             before all songs counted; not Forfeit, so the server decides its pay)
--   MixLineRules.Refusal   -- the reason of a Refused event, or of a returned (false, reason)
--   MixLineRules.Reason    -- the reason of a Dropped, VoteFailed or Barred event
-- The line: new(), join(line, id, now), leaveLine(line, id, now), playerLeft(line, id, now) (leaving the server: drops at once, and
--   ends a DJ or guest turn), setInHall(line, id, inHall, now) (every player in the hall, line or not; a waiting entry out of the
--   hall for MixConfig.Line.OutOfHallSeconds is dropped, a called-up one is not), tick(line, now), placeOf(line, id), placeText(line, id)
--   (YOU ARE 3RD), stateOf(line, id) (a MixNames.LineState name, nil for a stranger), djOf(line), guestOf(line).
-- The decks: takeDecks(line, id, now) (the called-up player; with a DJ still on, the incoming one waits until their first song is the
--   louder deck), onAir(line, now) (a deck became the louder one: starts the 30 s clock; with an incoming DJ it ends the handover),
--   offAir(line) (the louder deck changed back before the count), fill(line, now) (the house filled silence: one ROUGH song, nobody's
--   during a handover), leaveDecks(line, id, now), remove(line, now, bar) (staff), setLongestTrack(line, seconds or nil), capSeconds(line).
-- Back to back: invite(line, host, guest, now, may), accept(line, guest, now), decline(line, guest). `may` is whether the guest may
--   DJ (WorkAccess.may); GuestJoined carries it, and only a guest who may is paid JOBs.
-- The vote: canStartVote(line, now), voteStart(line, id, now), voteCast(line, id, approve, now), tally(line), tallyText(line) (YES 2 OF 3
--   NEEDED), isBarred(line, id, now).
-- Choices where the doc is silent: "on air" is the doc's own 30 s of being the louder deck, so the last song going on air is its count;
--   a turn that has counted all its songs with nobody waiting is spent, and the DJ's next song (or fill) starts a new turn (TurnEnd
--   Completed with carryOn) while a join, or a late cap, begins the handover at once; a guest at the head of the line is skipped by the
--   call-up and keeps the place; an incoming DJ's turn (cap, vote window) starts when their first song is the louder deck; a passed vote
--   also removes the pair from the line; the vote's count line is YES <yes so far> OF <needed> NEEDED.
-- Tested by studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_rules.luau.
local MixConfig = require("./MixConfig")
local MixNames = require("./MixNames")

local LineState, Words = MixNames.LineState, MixNames.Words
local Turns, LineCfg, VoteCfg, B2bCfg = MixConfig.Turn, MixConfig.Line, MixConfig.Vote, MixConfig.B2b

export type Event = {
	kind: string,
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
	carryOn: boolean?, -- the turn ended on a rollover: the same DJ carries on in a new turn
	rough: boolean?, -- the song counted was a house fill
	blocked: boolean?,
}
export type Entry = { id: number, misses: number, calledAt: number?, outSince: number? }
export type Invite = { guest: number, may: boolean, expiresAt: number }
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
	vote: Vote?,
	invite: Invite?,
	declines: { [string]: number },
}
export type Vote = {
	turn: Turn,
	voters: { [number]: boolean },
	ballots: { [number]: boolean },
	voterCount: number,
	needed: number,
	endsAt: number,
}
export type Line = {
	entries: { [number]: Entry },
	queue: { number },
	hall: { [number]: boolean },
	bars: { [number]: number },
	turn: Turn?,
	incoming: Turn?,
	longestTrackSeconds: number?,
}
export type Tally = { yes: number, needed: number, voters: number, endsAt: number }

local Kind = table.freeze({
	Joined = "Joined" :: "Joined",
	LeftLine = "LeftLine" :: "LeftLine",
	CallUp = "CallUp" :: "CallUp",
	Missed = "Missed" :: "Missed",
	Dropped = "Dropped" :: "Dropped",
	TookDecks = "TookDecks" :: "TookDecks",
	HandoverBegan = "HandoverBegan" :: "HandoverBegan",
	HandoverCancelled = "HandoverCancelled" :: "HandoverCancelled",
	TurnEnd = "TurnEnd" :: "TurnEnd",
	SongCounted = "SongCounted" :: "SongCounted",
	InviteSent = "InviteSent" :: "InviteSent",
	InviteExpired = "InviteExpired" :: "InviteExpired",
	InviteDeclined = "InviteDeclined" :: "InviteDeclined",
	GuestJoined = "GuestJoined" :: "GuestJoined",
	GuestLeft = "GuestLeft" :: "GuestLeft",
	HostLeft = "HostLeft" :: "HostLeft",
	IncomingLeft = "IncomingLeft" :: "IncomingLeft",
	VoteStarted = "VoteStarted" :: "VoteStarted",
	VoteBallot = "VoteBallot" :: "VoteBallot",
	VotePassed = "VotePassed" :: "VotePassed",
	VoteFailed = "VoteFailed" :: "VoteFailed",
	Barred = "Barred" :: "Barred",
	Refused = "Refused" :: "Refused",
})
local Outcome = table.freeze({
	Completed = "Completed" :: "Completed",
	Forfeit = "Forfeit" :: "Forfeit",
	Left = "Left" :: "Left",
	Short = "Short" :: "Short",
})
local Refusal = table.freeze({
	Barred = "barred",
	AlreadyQueued = "already queued",
	NotQueued = "not queued",
	NotCalled = "not called up",
	Expired = "call-up expired",
	Busy = "decks busy",
	NoTurn = "no turn",
	NotDj = "not the dj",
	NotInHall = "not in the hall",
	Handover = "handover under way",
	Self = "self",
	Blocked = "pair blocked",
	NoInvite = "no invite",
	TooEarly = "too early",
	TooFew = "too few voters",
	VoteSpent = "vote spent",
	VoteRunning = "vote running",
	NoVote = "no vote",
	NotVoter = "not a voter",
	Voted = "already voted",
})
local Reason = table.freeze({
	Missed = "missed",
	OutOfHall = "out of the hall",
	Barred = "barred",
	Ended = "turn ended",
	TooFew = "not enough yes votes",
})

local ORDINAL_SUFFIX = table.freeze({ [1] = "ST", [2] = "ND", [3] = "RD" })
local ORDINAL_OTHER = "TH"
local ORDINAL_TENS = 10 -- the last digit
local ORDINAL_HUNDRED = 100
local ORDINAL_TEEN_FIRST, ORDINAL_TEEN_LAST = 11, 13 -- 11TH, 12TH, 13TH
local PAIR_KEY = "%d:%d"
local FIRST = 1

local MixLineRules = {}
MixLineRules.Kind = Kind
MixLineRules.Outcome = Outcome
MixLineRules.Refusal = Refusal
MixLineRules.Reason = Reason

local function emit(events: { Event }, event: Event)
	table.insert(events, event)
end

local function refuse(events: { Event }, id: number, reason: string)
	emit(events, { kind = Kind.Refused, id = id, reason = reason })
end

function MixLineRules.new(): Line
	return { entries = {}, queue = {}, hall = {}, bars = {}, turn = nil, incoming = nil, longestTrackSeconds = nil }
end

function MixLineRules.setLongestTrack(line: Line, seconds: number?)
	line.longestTrackSeconds = seconds
end

function MixLineRules.capSeconds(line: Line): number
	local longest = line.longestTrackSeconds
	if longest == nil then
		longest = Turns.CapFallbackTrackSeconds
	end
	return Turns.Songs * (longest :: number) + Turns.CapExtraSeconds
end

local function isPair(line: Line, id: number): boolean
	local t = line.turn
	return t ~= nil and (t.dj == id or t.guest == id)
end

local function isSpent(t: Turn): boolean
	return t.counted >= Turns.Songs and not t.handover
end

function MixLineRules.isBarred(line: Line, id: number, now: number): boolean
	local until_ = line.bars[id]
	return until_ ~= nil and now < until_
end

local function dequeue(line: Line, id: number)
	local at = table.find(line.queue, id)
	if at ~= nil then
		table.remove(line.queue, at)
	end
	line.entries[id] = nil
end

local function hasCallable(line: Line): boolean
	for _, id in line.queue do
		if not isPair(line, id) then
			return true
		end
	end
	return false
end

local function anyCalled(line: Line): boolean
	for _, entry in line.entries do
		if entry.calledAt ~= nil then
			return true
		end
	end
	return false
end

-- calls the first waiting player who is not at the decks, if nobody is called and the decks are free or handing over
local function callNext(line: Line, now: number, events: { Event })
	local t = line.turn
	if (t ~= nil and not t.handover) or line.incoming ~= nil or anyCalled(line) then
		return
	end
	for _, id in line.queue do
		if not isPair(line, id) then
			local entry = line.entries[id]
			entry.calledAt = now
			emit(events, { kind = Kind.CallUp, id = id, at = now, expiresAt = now + LineCfg.CallUpSeconds })
			return
		end
	end
end

local function beginHandover(t: Turn, events: { Event })
	t.handover = true
	emit(events, { kind = Kind.HandoverBegan, id = t.dj, other = t.guest })
end

-- the one place that starts or cancels a handover and calls the next player; runs after every change
local function advance(line: Line, now: number, events: { Event })
	local t = line.turn
	if t ~= nil and line.incoming == nil then
		local due = isSpent(t) or (not t.handover and now - t.startedAt >= MixLineRules.capSeconds(line))
		if due and not t.handover and hasCallable(line) then
			beginHandover(t, events)
		elseif t.handover and not anyCalled(line) and not hasCallable(line) then
			t.handover = false
			emit(events, { kind = Kind.HandoverCancelled, id = t.dj })
		end
	end
	callNext(line, now, events)
end

local function outcomeOf(t: Turn): string
	if t.counted >= Turns.Songs then
		return Outcome.Completed
	end
	return Outcome.Short
end

-- the turn ends: the incoming DJ, if one has taken the decks, becomes the turn
local function finishTurn(line: Line, outcome: string, now: number, events: { Event })
	local t = line.turn :: Turn
	if t.vote ~= nil then
		emit(events, { kind = Kind.VoteFailed, id = t.dj, reason = Reason.Ended })
		t.vote = nil
	end
	emit(events, { kind = Kind.TurnEnd, id = t.dj, other = t.guest, outcome = outcome, count = t.counted })
	line.turn = line.incoming
	line.incoming = nil
	local nextTurn = line.turn
	if nextTurn ~= nil then
		nextTurn.startedAt = now
	end
end

local function rollover(line: Line, now: number, events: { Event })
	local old = line.turn :: Turn
	emit(events, {
		kind = Kind.TurnEnd,
		id = old.dj,
		other = old.guest,
		outcome = Outcome.Completed,
		count = old.counted,
		carryOn = true,
	})
	local fresh: Turn = {
		dj = old.dj,
		guest = old.guest,
		may = old.may,
		startedAt = now,
		counted = 0,
		onAirSince = nil,
		fills = 0,
		handover = false,
		voteSpent = old.vote ~= nil,
		vote = old.vote,
		invite = old.invite,
		declines = {},
	}
	if fresh.vote ~= nil then
		fresh.vote.turn = fresh
	end
	line.turn = fresh
end

-- The line ---------------------------------------------------------------------------------------------------------------

function MixLineRules.join(line: Line, id: number, now: number): { Event }
	local events: { Event } = {}
	if MixLineRules.isBarred(line, id, now) then
		refuse(events, id, Refusal.Barred)
	elseif line.entries[id] ~= nil or isPair(line, id) or (line.incoming ~= nil and line.incoming.dj == id) then
		refuse(events, id, Refusal.AlreadyQueued)
	else
		local entry: Entry = { id = id, misses = 0, calledAt = nil, outSince = nil }
		if not line.hall[id] then
			entry.outSince = now
		end
		line.entries[id] = entry
		table.insert(line.queue, id)
		emit(events, { kind = Kind.Joined, id = id, place = #line.queue })
		advance(line, now, events)
	end
	return events
end

local function leaveLineInto(line: Line, id: number, now: number, events: { Event })
	if line.entries[id] == nil then
		refuse(events, id, Refusal.NotQueued)
		return
	end
	dequeue(line, id)
	emit(events, { kind = Kind.LeftLine, id = id })
	advance(line, now, events)
end

function MixLineRules.leaveLine(line: Line, id: number, now: number): { Event }
	local events: { Event } = {}
	leaveLineInto(line, id, now, events)
	return events
end

function MixLineRules.placeOf(line: Line, id: number): number?
	return table.find(line.queue, id)
end

local function ordinal(n: number): string
	local tail = n % ORDINAL_HUNDRED
	local suffix = ORDINAL_OTHER
	if tail < ORDINAL_TEEN_FIRST or tail > ORDINAL_TEEN_LAST then
		local named = ORDINAL_SUFFIX[n % ORDINAL_TENS]
		if named ~= nil then
			suffix = named
		end
	end
	return tostring(n) .. suffix
end

function MixLineRules.placeText(line: Line, id: number): string?
	local place = MixLineRules.placeOf(line, id)
	if place == nil then
		return nil
	end
	return string.format(Words.YourPlace, ordinal(place))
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

function MixLineRules.stateOf(line: Line, id: number): string?
	local t, incoming = line.turn, line.incoming
	if t ~= nil and t.dj == id then
		if incoming ~= nil then
			return LineState.HandingOver
		end
		return LineState.OnDecks
	elseif incoming ~= nil and incoming.dj == id then
		return LineState.OnDecks
	elseif t ~= nil and t.guest == id then
		return LineState.Guest
	end
	local entry = line.entries[id]
	if entry == nil then
		return nil
	elseif entry.calledAt ~= nil then
		return LineState.CalledUp
	end
	return LineState.Waiting
end

-- Presence ---------------------------------------------------------------------------------------------------------------

function MixLineRules.setInHall(line: Line, id: number, inHall: boolean, now: number)
	local entry = line.entries[id]
	if inHall then
		line.hall[id] = true
		if entry ~= nil then
			entry.outSince = nil
		end
	else
		line.hall[id] = nil
		if entry ~= nil and entry.outSince == nil then
			entry.outSince = now
		end
	end
end

local function dropWaiting(line: Line, id: number, reason: string, now: number, events: { Event })
	dequeue(line, id)
	emit(events, { kind = Kind.Dropped, id = id, reason = reason })
	advance(line, now, events)
end

local function dropOutOfHall(line: Line, now: number, events: { Event })
	local gone: { number } = {}
	for _, id in line.queue do
		local entry = line.entries[id]
		if entry.calledAt == nil and entry.outSince ~= nil and now - entry.outSince >= LineCfg.OutOfHallSeconds then
			table.insert(gone, id)
		end
	end
	for _, id in gone do
		dropWaiting(line, id, Reason.OutOfHall, now, events)
	end
end

local function expireCalls(line: Line, now: number, events: { Event })
	local late: { number } = {}
	for _, id in line.queue do
		local entry = line.entries[id]
		if entry.calledAt ~= nil and now - entry.calledAt >= LineCfg.CallUpSeconds then
			table.insert(late, id)
		end
	end
	for _, id in late do
		local entry = line.entries[id]
		entry.misses += 1
		entry.calledAt = nil
		if entry.misses >= LineCfg.MissesBeforeDrop then
			dropWaiting(line, id, Reason.Missed, now, events)
		else
			table.remove(line.queue, table.find(line.queue, id) :: number)
			table.insert(line.queue, id)
			if not line.hall[id] then
				entry.outSince = now
			end
			emit(events, { kind = Kind.Missed, id = id, count = entry.misses, place = #line.queue })
			advance(line, now, events)
		end
	end
end

-- The decks --------------------------------------------------------------------------------------------------------------

local function newTurn(dj: number, now: number): Turn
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
		vote = nil,
		invite = nil,
		declines = {},
	}
end

function MixLineRules.takeDecks(line: Line, id: number, now: number): { Event }
	local events: { Event } = {}
	local entry = line.entries[id]
	if entry == nil or entry.calledAt == nil then
		refuse(events, id, Refusal.NotCalled)
	elseif now - entry.calledAt >= LineCfg.CallUpSeconds then
		refuse(events, id, Refusal.Expired)
	else
		dequeue(line, id)
		local turn = newTurn(id, now)
		local outgoing = line.turn
		if outgoing == nil then
			line.turn = turn
		else
			line.incoming = turn
		end
		emit(events, { kind = Kind.TookDecks, id = id, other = if outgoing ~= nil then outgoing.dj else nil })
		advance(line, now, events)
	end
	return events
end

function MixLineRules.onAir(line: Line, now: number): { Event }
	local events: { Event } = {}
	local t = line.turn
	if t == nil then
		refuse(events, 0, Refusal.NoTurn)
	elseif line.incoming ~= nil then
		finishTurn(line, outcomeOf(t), now, events)
		local nextTurn = line.turn
		if nextTurn ~= nil then
			nextTurn.onAirSince = now
		end
	elseif not t.handover then
		if isSpent(t) then
			rollover(line, now, events)
			t = line.turn :: Turn
		end
		t.onAirSince = now
		advance(line, now, events)
	end
	return events
end

function MixLineRules.offAir(line: Line)
	local t = line.turn
	if t ~= nil then
		t.onAirSince = nil
	end
end

local function countSong(line: Line, t: Turn, now: number, rough: boolean, events: { Event })
	t.counted += 1
	t.onAirSince = nil
	emit(events, { kind = Kind.SongCounted, id = t.dj, count = t.counted, rough = rough })
	advance(line, now, events)
end

function MixLineRules.fill(line: Line, now: number): { Event }
	local events: { Event } = {}
	local t = line.turn
	if t == nil then
		refuse(events, 0, Refusal.NoTurn)
	elseif line.incoming == nil and not t.handover then
		if isSpent(t) then
			rollover(line, now, events)
			t = line.turn :: Turn
		end
		t.fills += 1
		countSong(line, t, now, true, events)
		if t.fills >= Turns.Fills and line.turn == t then
			finishTurn(line, outcomeOf(t), now, events)
			advance(line, now, events)
		end
	end
	return events
end

local function counts(line: Line, now: number, events: { Event })
	local t = line.turn
	if t ~= nil and t.onAirSince ~= nil and t.counted < Turns.Songs and now - t.onAirSince >= Turns.OnAirSeconds then
		countSong(line, t, now, false, events)
	end
end

local function leaveDecksInto(line: Line, id: number, now: number, events: { Event })
	local t, incoming = line.turn, line.incoming
	if t ~= nil and t.dj == id then
		local guest = t.guest
		if guest ~= nil then
			emit(events, { kind = Kind.HostLeft, id = id, other = guest, count = t.counted })
			t.dj, t.guest = guest, nil
			t.invite = nil
		else
			local outcome = Outcome.Left
			if t.counted >= Turns.Songs then
				outcome = Outcome.Completed
			end
			finishTurn(line, outcome, now, events)
		end
	elseif t ~= nil and t.guest == id then
		t.guest = nil
		emit(events, { kind = Kind.GuestLeft, id = id, other = t.dj })
	elseif incoming ~= nil and incoming.dj == id then
		line.incoming = nil
		emit(events, { kind = Kind.IncomingLeft, id = id })
	else
		refuse(events, id, Refusal.NotDj)
		return
	end
	advance(line, now, events)
end

function MixLineRules.leaveDecks(line: Line, id: number, now: number): { Event }
	local events: { Event } = {}
	leaveDecksInto(line, id, now, events)
	return events
end

function MixLineRules.playerLeft(line: Line, id: number, now: number): { Event }
	local events: { Event } = {}
	line.hall[id] = nil
	if line.entries[id] ~= nil then
		leaveLineInto(line, id, now, events)
	end
	local t, incoming = line.turn, line.incoming
	if (t ~= nil and (t.dj == id or t.guest == id)) or (incoming ~= nil and incoming.dj == id) then
		leaveDecksInto(line, id, now, events)
	end
	return events
end

-- Back to back -----------------------------------------------------------------------------------------------------------

local function pairKey(host: number, guest: number): string
	return string.format(PAIR_KEY, host, guest)
end

function MixLineRules.invite(line: Line, host: number, guest: number, now: number, may: boolean): { Event }
	local events: { Event } = {}
	local t = line.turn
	if t == nil or t.dj ~= host then
		refuse(events, host, Refusal.NotDj)
	elseif t.handover or line.incoming ~= nil then
		refuse(events, host, Refusal.Handover)
	elseif guest == host then
		refuse(events, host, Refusal.Self)
	elseif t.guest ~= nil or t.invite ~= nil or line.incoming ~= nil then
		refuse(events, host, Refusal.Busy)
	elseif not line.hall[guest] then
		refuse(events, host, Refusal.NotInHall)
	elseif MixLineRules.isBarred(line, guest, now) then
		refuse(events, host, Refusal.Barred)
	elseif (t.declines[pairKey(host, guest)] or 0) >= B2bCfg.DeclinesBlock then
		refuse(events, host, Refusal.Blocked)
	else
		local expiresAt = now + B2bCfg.InviteSeconds
		t.invite = { guest = guest, may = may, expiresAt = expiresAt }
		emit(events, { kind = Kind.InviteSent, id = host, other = guest, may = may, expiresAt = expiresAt })
	end
	return events
end

function MixLineRules.accept(line: Line, guest: number, now: number): { Event }
	local events: { Event } = {}
	local t = line.turn
	local invite = if t ~= nil then t.invite else nil
	if t == nil or invite == nil or invite.guest ~= guest then
		refuse(events, guest, Refusal.NoInvite)
	elseif now >= invite.expiresAt then
		refuse(events, guest, Refusal.Expired)
	elseif t.handover or line.incoming ~= nil then
		refuse(events, guest, Refusal.Handover)
	else
		t.guest, t.may, t.invite = guest, invite.may, nil
		emit(events, { kind = Kind.GuestJoined, id = guest, other = t.dj, may = invite.may })
		advance(line, now, events)
	end
	return events
end

function MixLineRules.decline(line: Line, guest: number): { Event }
	local events: { Event } = {}
	local t = line.turn
	local invite = if t ~= nil then t.invite else nil
	if t == nil or invite == nil or invite.guest ~= guest then
		refuse(events, guest, Refusal.NoInvite)
	else
		local key = pairKey(t.dj, guest)
		local count = (t.declines[key] or 0) + 1
		t.declines[key] = count
		t.invite = nil
		emit(events, {
			kind = Kind.InviteDeclined,
			id = guest,
			other = t.dj,
			count = count,
			blocked = count >= B2bCfg.DeclinesBlock,
		})
	end
	return events
end

local function expireInvite(line: Line, now: number, events: { Event })
	local t = line.turn
	if t ~= nil and t.invite ~= nil and now >= t.invite.expiresAt then
		emit(events, { kind = Kind.InviteExpired, id = t.dj, other = t.invite.guest })
		t.invite = nil
	end
end

-- The vote ---------------------------------------------------------------------------------------------------------------

local function eligibleVoters(line: Line): { [number]: boolean }
	local voters: { [number]: boolean } = {}
	for id in line.hall do
		if not isPair(line, id) then
			voters[id] = true
		end
	end
	return voters
end

local function countOf(set: { [number]: boolean }): number
	local n = 0
	for _ in set do
		n += 1
	end
	return n
end

-- (true, nil) when a vote may start now, else (false, Refusal reason); the HUD offers SKIP DJ on true
function MixLineRules.canStartVote(line: Line, now: number): (boolean, string?)
	local t = line.turn
	if t == nil then
		return false, Refusal.NoTurn
	elseif t.handover or line.incoming ~= nil or isSpent(t) then
		return false, Refusal.Handover
	elseif t.vote ~= nil then
		return false, Refusal.VoteRunning
	elseif t.voteSpent then
		return false, Refusal.VoteSpent
	elseif now - t.startedAt < VoteCfg.NotBeforeSeconds then
		return false, Refusal.TooEarly
	elseif countOf(eligibleVoters(line)) < VoteCfg.MinVoters then
		return false, Refusal.TooFew
	end
	return true, nil
end

local function yesCount(line: Line, vote: Vote): number
	local yes = 0
	for id, approve in vote.ballots do
		if approve and vote.voters[id] and not isPair(line, id) then
			yes += 1
		end
	end
	return yes
end

function MixLineRules.tally(line: Line): Tally?
	local t = line.turn
	local vote = if t ~= nil then t.vote else nil
	if vote == nil then
		return nil
	end
	return { yes = yesCount(line, vote), needed = vote.needed, voters = vote.voterCount, endsAt = vote.endsAt }
end

function MixLineRules.tallyText(line: Line): string?
	local tally = MixLineRules.tally(line)
	if tally == nil then
		return nil
	end
	return string.format(Words.VoteTally, tally.yes, tally.needed)
end

local function bar(line: Line, id: number, now: number, events: { Event })
	local expiresAt = now + VoteCfg.BarSeconds
	line.bars[id] = expiresAt
	emit(events, { kind = Kind.Barred, id = id, expiresAt = expiresAt, reason = Reason.Barred })
	if line.entries[id] ~= nil then
		dequeue(line, id)
		emit(events, { kind = Kind.Dropped, id = id, reason = Reason.Barred })
	end
end

-- the DJ (and any guest) is clocked out without SHIFT; bar adds the bar time to both
local function forfeit(line: Line, t: Turn, barThem: boolean, now: number, events: { Event })
	local dj, guest = t.dj, t.guest
	if barThem then
		bar(line, dj, now, events)
		if guest ~= nil then
			bar(line, guest, now, events)
		end
	end
	finishTurn(line, Outcome.Forfeit, now, events)
	advance(line, now, events)
end

local function checkVote(line: Line, now: number, events: { Event })
	local t = line.turn
	local vote = if t ~= nil then t.vote else nil
	if t == nil or vote == nil then
		return
	end
	local yes = yesCount(line, vote)
	if yes >= vote.needed then
		t.vote = nil
		emit(events, { kind = Kind.VotePassed, id = t.dj, other = t.guest, yes = yes, needed = vote.needed })
		forfeit(line, t, true, now, events)
	elseif now >= vote.endsAt then
		t.vote = nil
		emit(events, {
			kind = Kind.VoteFailed,
			id = t.dj,
			yes = yes,
			needed = vote.needed,
			reason = Reason.TooFew,
		})
	end
end

function MixLineRules.voteStart(line: Line, id: number, now: number): { Event }
	local events: { Event } = {}
	local ok, why = MixLineRules.canStartVote(line, now)
	local voters = eligibleVoters(line)
	if not ok then
		refuse(events, id, why :: string)
	elseif not voters[id] then
		refuse(events, id, Refusal.NotVoter)
	else
		local t = line.turn :: Turn
		local n = countOf(voters)
		local needed = math.max(VoteCfg.MinYes, math.floor(n * VoteCfg.MajorityShare) + FIRST)
		local vote: Vote = {
			turn = t,
			voters = voters,
			ballots = { [id] = true },
			voterCount = n,
			needed = needed,
			endsAt = now + VoteCfg.Seconds,
		}
		t.vote, t.voteSpent = vote, true
		emit(
			events,
			{ kind = Kind.VoteStarted, id = id, other = t.dj, needed = needed, voters = n, expiresAt = vote.endsAt }
		)
		checkVote(line, now, events)
	end
	return events
end

function MixLineRules.voteCast(line: Line, id: number, approve: boolean, now: number): { Event }
	local events: { Event } = {}
	local t = line.turn
	local vote = if t ~= nil then t.vote else nil
	if vote == nil then
		refuse(events, id, Refusal.NoVote)
	elseif not vote.voters[id] then
		refuse(events, id, Refusal.NotVoter)
	elseif vote.ballots[id] ~= nil then
		refuse(events, id, Refusal.Voted)
	else
		vote.ballots[id] = approve
		emit(
			events,
			{ kind = Kind.VoteBallot, id = id, approve = approve, yes = yesCount(line, vote), needed = vote.needed }
		)
		checkVote(line, now, events)
	end
	return events
end

-- staff REMOVE DJ (bar false) or REMOVE AND BAR (bar true): a passed vote without the vote
function MixLineRules.remove(line: Line, now: number, barThem: boolean): { Event }
	local events: { Event } = {}
	local t = line.turn
	if t == nil then
		refuse(events, 0, Refusal.NoTurn)
	else
		t.vote = nil
		forfeit(line, t, barThem, now, events)
	end
	return events
end

-- The clock --------------------------------------------------------------------------------------------------------------

function MixLineRules.tick(line: Line, now: number): { Event }
	local events: { Event } = {}
	expireInvite(line, now, events)
	expireCalls(line, now, events)
	dropOutOfHall(line, now, events)
	checkVote(line, now, events)
	counts(line, now, events)
	advance(line, now, events)
	return events
end

return table.freeze(MixLineRules)
