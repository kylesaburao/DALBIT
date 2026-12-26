--!strict
-- MixLineVote: the SKIP DJ vote and its bars. Pure Luau, no Roblox API; requires MixConfig, MixNames, MixLineNames, MixLineData,
-- MixLineQueue and MixLineSeat. Voters are frozen at the start as the players in the hall minus the DJ and guest; the starter's
-- press is YES; it passes when more than the majority share vote YES, with at least MinYes, within the vote's seconds; one vote per turn; a
-- running vote finishes; a pass bars the DJ and the guest and drops them from the line.
--   canStartVote(line, now) -- (true, nil), or (false, Refusal reason): the HUD offers SKIP DJ on true
--   start(line, id, now, events), cast(line, id, approve, now, events), check(line, now, events) (pass at once, fail at the deadline)
--   tally(line), tallyText(line) -- YES <yes so far> OF <needed> NEEDED
--   remove(line, now, barThem, events) -- staff: a passed vote without the vote
-- A deferred vote settles only its outgoing pair. For a current turn, a passed vote and a staff removal end the turn as one seat end of the DJ (MixLineSeat.ended, SeatEnd.Removed: Forfeit).
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLineVote. Tested through tests/mix_line_rules.luau.
local MixBallot = require("./MixBallot")
local MixLineTurn = require("./MixLineTurn")
local MixConfig = require("./MixConfig")
local MixLineData = require("./MixLineData")
local MixLineNames = require("./MixLineNames")
local MixLineQueue = require("./MixLineQueue")
local MixLineSeat = require("./MixLineSeat")
local MixNames = require("./MixNames")

type Line = MixLineData.Line
type Turn = MixLineData.Turn
type Vote = MixLineData.Vote
type Event = MixLineData.Event

local Kind, Refusal, Reason = MixLineNames.Kind, MixLineNames.Refusal, MixLineNames.Reason
local VoteCfg = MixConfig.Vote
local emit, refuse, isPair, isSpent = MixLineData.emit, MixLineData.refuse, MixLineData.isPair, MixLineData.isSpent
local FIRST = 1

local MixLineVote = {}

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

function MixLineVote.canStartVote(line: Line, now: number): (boolean, string?)
	local t = line.turn
	if line.candidate and line.vote ~= nil then
		return false, Refusal.VoteRunning
	elseif t == nil then
		return false, Refusal.NoTurn
	elseif t.handover or line.incoming ~= nil or isSpent(t) then
		return false, Refusal.Handover
	elseif line.vote ~= nil then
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

local function yesCount(vote: Vote): number
	local yes = 0
	for id, approve in vote.ballots do
		if approve and vote.voters[id] and id ~= vote.turn.dj and id ~= vote.turn.guest then
			yes += 1
		end
	end
	return yes
end

function MixLineVote.tally(line: Line): MixLineData.Tally?
	local vote = line.vote
	if vote == nil then
		return nil
	end
	return { yes = yesCount(vote), needed = vote.needed, voters = vote.voterCount, endsAt = vote.endsAt }
end

function MixLineVote.tallyText(line: Line): string?
	local tally = MixLineVote.tally(line)
	if tally == nil then
		return nil
	end
	return string.format(MixNames.Words.VoteTally, tally.yes, tally.needed)
end

local function bar(line: Line, id: number, now: number, events: { Event })
	local expiresAt = now + VoteCfg.BarSeconds
	line.bars[id] = expiresAt
	emit(events, { kind = Kind.Barred, id = id, expiresAt = expiresAt, reason = Reason.Barred })
	if line.entries[id] ~= nil then
		MixLineQueue.drop(line, id, Reason.Barred, events)
	end
end

-- the DJ (and any guest) is clocked out without SHIFT; barThem adds the bar time to both
local function forfeit(line: Line, t: Turn, barThem: boolean, now: number, events: { Event })
	local dj, guest = t.dj, t.guest
	if barThem then
		bar(line, dj, now, events)
		if guest ~= nil then
			bar(line, guest, now, events)
		end
	end
	if t == line.turn then
		MixLineSeat.ended(line, dj, MixLineNames.SeatEnd.Removed, now, events)
	end
end

-- Stop the voted performer, preserving any unrelated DJ, incoming player or new booking.
local function leaveSubject(line: Line, member: MixBallot.Verdict, now: number, events: { Event })
	if not MixLineData.isPair(line, member.id) then
		return
	end
	MixLineTurn.leaveDecks(line, member.id, now, events)
	local event = events[#events]
	event.suppressCard = member.detached
	event.outcome = if member.detached then MixLineNames.Outcome.Left else MixLineNames.Outcome.Forfeit
end

function MixLineVote.check(line: Line, now: number, events: { Event })
	local vote = line.vote
	if vote == nil then
		return
	end
	local t = vote.turn
	local yes = yesCount(vote)
	local passed = now < vote.endsAt and yes >= vote.needed
	if not passed and now < vote.endsAt then
		return
	end
	line.vote = nil
	local state = vote.subject
	if state ~= nil then
		local verdicts = MixBallot.finish(state)
		if passed then
			for _, member in verdicts do
				bar(line, member.id, now, events)
				leaveSubject(line, member, now, events)
			end
		end
		emit(events, {
			kind = if passed then Kind.VotePassed else Kind.VoteFailed,
			id = t.dj,
			other = t.guest,
			yes = yes,
			needed = vote.needed,
			reason = if passed then nil else Reason.TooFew,
			verdicts = verdicts,
		})
		return
	end
	local deferred = t ~= line.turn
	local departed = vote.departed
	if departed ~= nil then
		if passed then
			bar(line, departed.id :: number, now, events)
			departed.outcome = MixLineNames.Outcome.Forfeit
		end
		departed.deferred = deferred
		emit(events, departed)
	end
	if passed then
		emit(events, { kind = Kind.VotePassed, id = t.dj, other = t.guest, yes = yes, needed = vote.needed })
		forfeit(line, t, true, now, events)
	else
		emit(events, {
			kind = Kind.VoteFailed,
			id = t.dj,
			yes = yes,
			needed = vote.needed,
			reason = Reason.TooFew,
		})
	end
	if deferred then
		emit(events, {
			kind = Kind.TurnEnd,
			id = t.dj,
			other = t.guest,
			count = t.counted,
			deferred = true,
			outcome = if passed then MixLineNames.Outcome.Forfeit else MixLineNames.Outcome.Completed,
		})
	end
end

function MixLineVote.start(line: Line, id: number, now: number, events: { Event })
	local ok, why = MixLineVote.canStartVote(line, now)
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
		if line.candidate then
			local function subject(member: number): MixBallot.Subject
				return { id = member, token = assert(line.seats[member].token, "MixLine: missing ballot token") }
			end
			vote.subject = MixBallot.start(subject(t.dj), if t.guest ~= nil then subject(t.guest) else nil)
			vote.turn = table.freeze(table.clone(t))
			table.freeze(voters)
			table.freeze(vote)
		end
		line.vote, t.voteSpent = vote, true
		emit(events, {
			kind = Kind.VoteStarted,
			id = id,
			other = t.dj,
			needed = needed,
			voters = n,
			expiresAt = vote.endsAt,
		})
		MixLineVote.check(line, now, events)
	end
end

function MixLineVote.cast(line: Line, id: number, approve: boolean, now: number, events: { Event })
	MixLineVote.check(line, now, events)
	local vote = line.vote
	if vote == nil then
		refuse(events, id, Refusal.NoVote)
	elseif not vote.voters[id] then
		refuse(events, id, Refusal.NotVoter)
	elseif vote.ballots[id] ~= nil then
		refuse(events, id, Refusal.Voted)
	else
		vote.ballots[id] = approve
		emit(events, {
			kind = Kind.VoteBallot,
			id = id,
			approve = approve,
			yes = yesCount(vote),
			needed = vote.needed,
		})
		MixLineVote.check(line, now, events)
	end
end

function MixLineVote.remove(line: Line, now: number, barThem: boolean, events: { Event })
	local t = line.turn
	if t == nil then
		refuse(events, 0, Refusal.NoTurn)
	else
		if line.vote ~= nil and line.vote.turn == t then
			if line.vote.departed ~= nil then
				emit(events, line.vote.departed)
			end
			line.vote = nil
		end
		forfeit(line, t, barThem, now, events)
		local vote = line.vote
		if vote ~= nil and vote.subject ~= nil then
			for _, member in vote.subject.subjects do
				if MixBallot.pending(vote.subject, member.id) then
					return
				end
			end
			line.vote = nil
		end
	end
end

return table.freeze(MixLineVote)
