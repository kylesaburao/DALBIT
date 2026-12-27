--!strict
-- Run from root: luau studio/services/ServerScriptService/DalbitMix/tests/mix_vote_ownership.luau
-- Real line, controller, score and ballot owners. See mix_vote_profile for Work and Profile.
local Rig = require("./fixtures/MixVoteRig")
local MixLine = require("../MixLine")
local Types = require("../MixLineTypes")
local Config = require("../../../ReplicatedStorage/DalbitMix/MixConfig")
local N = require("../../../ReplicatedStorage/DalbitMix/MixNames")
local LineNames = require("../../../ReplicatedStorage/DalbitMix/MixLineNames")
local Turn, Vote = Config.Turn, Config.Vote
local End, Outcome = LineNames.SeatEnd, LineNames.Outcome
local A, B = N.Deck.A, N.Deck.B
local START = 1000
local OPEN = START + Vote.NotBeforeSeconds
local DEADLINE = OPEN + Vote.Seconds
local JOB, SHIFT = 7, 23
local function eq(value: unknown, expected: unknown, what: string)
	if value ~= expected then
		error(what .. ": " .. tostring(value) .. " expected " .. tostring(expected), 2)
	end
end

type Result = { forfeit: boolean, word: string?, at: number }
local function setup(candidate: boolean, pair: boolean, short: boolean?, zone: string?)
	local clock = { now = START }
	local live: { [number]: string } = {}
	local owner: { [string]: number } = {}
	local held: { [string]: boolean } = {}
	local detached: { [string]: string } = {}
	local results: { [string]: Result } = {}
	local log: { string } = {}
	local serial = 0
	local ref: { line: MixLine.MixLine? } = {}
	local options = { refuse = false, renew = true, hold = true }
	local function start(id: number): (string?, boolean)
		if options.refuse then
			return nil, false
		end
		assert(live[id] == nil, "double admission")
		serial += 1
		local token = tostring(serial)
		live[id], owner[token] = token, id
		table.insert(log, "seat " .. id .. " " .. token)
		return token, true
	end
	local driver: { check: (() -> ())? } = {}
	local book: Types.Candidate = {
		zone = zone or "hall",
		seat = start,
		job = function(token)
			eq(live[owner[token]], token, "JOB generation")
			table.insert(log, "job " .. token)
			return JOB
		end,
		busy = function()
			return true
		end,
		active = function(token)
			return live[owner[token]] == token
		end,
		present = function()
			return true
		end,
		hold = function(tokens, deadline, check)
			if not options.hold then
				return false
			end
			driver.check = check
			for _, token in tokens do
				assert(not held[token], "held twice")
				held[token] = true
				table.insert(log, "hold " .. token .. " " .. deadline)
			end
			return true
		end,
		detach = function(token, outcome, renew)
			local id = owner[token]
			eq(live[id], token, "duplicate/stale detach")
			live[id] = nil
			detached[token] = outcome
			table.insert(log, "detach " .. token .. " " .. outcome)
			local line = assert(ref.line, "no line")
			eq(line.seatOf(id).phase, LineNames.SeatPhase.Ending, "seat end guard")
			line.seatEnded(id, End.ShiftEnded, token)
			if renew and options.renew then
				return start(id)
			end
			return nil, false
		end,
		resolve = function(token, forfeit, word, venue, at)
			assert(detached[token] ~= nil and results[token] == nil, "resolve once after detach")
			eq(venue, zone or "hall", "venue")
			results[token] = { forfeit = forfeit, word = word, at = at }
			table.insert(log, "resolve " .. token .. " " .. tostring(forfeit) .. " " .. tostring(word))
			return if not forfeit and detached[token] == Outcome.Completed then SHIFT else 0
		end,
		release = function(token)
			assert(held[token], "hold released twice")
			if detached[token] ~= nil then
				assert(results[token] ~= nil, "released before settlement")
			end
			held[token] = nil
		end,
	}
	local rig = Rig.new(if candidate then book else nil, clock)
	local line = rig.line
	ref.line = line
	for _, id in { 1, 2, 3, 4 } do
		line.setInHall(id, true)
	end
	line.join(1)
	line.takeDecks(1)
	if pair then
		line.setInHall(5, true)
		line.invite(1, 5)
		line.accept(5)
	end
	local function grade()
		line.onRated(A, N.Rating.Clean, if pair then { 1, 5 } else { 1 })
	end
	if short then
		grade()
	else
		for _ = 1, Turn.Songs - 1 do
			grade()
			line.onLouder(A)
			clock.now += Turn.OnAirSeconds
			line.tick()
		end
		clock.now = OPEN - Turn.OnAirSeconds + 1
		grade()
		line.onLouder(A)
	end
	clock.now = OPEN
	line.voteStart(2)
	line.vote(3, true)
	local needed = math.max(Vote.MinYes, math.floor(3 * Vote.MajorityShare) + 1)
	local strip = assert(rig.seen.strip, "missing strip")
	eq(strip.voteText, string.format(N.Words.VoteTally, 2, needed), "initial tally")
	eq(strip.voteEndsAt, DEADLINE, "initial deadline")
	clock.now += 1
	line.tick()
	clock.now += 2
	local function verdict(pass: boolean)
		clock.now = if pass then OPEN + 5 else DEADLINE
		line.vote(4, true)
		line.tick()
		line.tick()
		local check = driver.check
		if check ~= nil then
			check()
		end
		eq(next(held), nil, "leaked ballot hold")
		eq(assert(rig.seen.strip, "missing verdict").voteText, nil, "ballot remains")
	end
	return {
		line = line,
		clock = clock,
		seen = rig.seen,
		locked = rig.locked,
		results = results,
		live = live,
		detached = detached,
		verdict = verdict,
		driver = driver,
		log = log,
		options = options,
	}
end

do
	local r = setup(false, true)
	local token = assert(r.line.seatOf(5).token, "guest booking")
	r.line.join(2)
	r.line.takeDecks(2)
	r.locked[5] = true
	local ended = r.clock.now
	r.line.onLouder(B)
	eq(r.line.pendingVote(5), true, "guest pending")
	r.locked[5] = false
	r.verdict(false)
	eq(r.seen.rated[2].token, token, "restored guest source")
	eq(r.seen.rated[2].at, ended, "original end time")
	eq(r.seen.rated[2], r.seen.bumps[2], "same source")
end

for _, pair in { false, true } do
	local base = setup(false, pair)
	if pair then
		base.line.seatEnded(1, End.Asked)
	else
		base.line.onLouder(B)
	end
	print("default before verdict", pair, base.seen.renewals, base.seen.closed[1], #base.seen.bumps)
	if not pair then
		eq(base.seen.rated[1], base.seen.bumps[1], "shared metadata")
		assert(table.isfrozen(base.seen.rated[1]), "mutable metadata")
	end
	base.verdict(true)
	print("default verdict", base.seen.closed[1], base.seen.closed[5], base.seen.mine[1].barEndsAt)
end

for _, pass in { true, false } do
	local bar = if pass then OPEN + 5 + Vote.BarSeconds else nil
	for _, fill in { true, false } do
		local r = setup(true, false)
		local line = r.line
		local old = r.live[1]
		local tenure = line.tenure()
		if fill then
			line.onFilled(B)
		else
			line.onLouder(B)
		end
		local successor = r.live[1]
		assert(successor ~= old and line.tenure() ~= tenure, "fresh booking and control")
		line.seatEnded(1, End.ShiftEnded, old)
		eq(r.live[1], successor, "stale stop")
		eq(r.results[old], nil, "pre-verdict credit")
		line.onRated(B, N.Rating.Rough, { 1 })
		line.voteStart(4)
		eq(assert(r.seen.panel, "missing panel").hall.skipRefusal, LineNames.Refusal.VoteRunning, "overlap")
		r.verdict(pass)
		eq(r.results[old].forfeit, pass, "voted receipt")
		eq(r.seen.mine[1].barEndsAt, bar, "original bar")
		eq(r.seen.mine[1].setJobs, JOB * Turn.Songs, "original JOBs")
		eq(r.seen.mine[1].setShift, if pass then 0 else SHIFT, "old payment")
		if pass then
			eq(r.results[successor].forfeit, false, "continuation forfeited")
			eq(r.detached[successor], Outcome.Left, "continuation close")
		else
			eq(r.results[old].word, N.SetWord.GreatSet, "frozen grades")
			eq(r.results[old].at, OPEN + 3, "work end")
			eq(r.live[1], successor, "retained control")
			eq(assert(r.seen.panel, "missing panel").hall.skipRefusal, LineNames.Refusal.TooEarly, "fresh delay")
			r.clock.now = OPEN + 3 + Vote.NotBeforeSeconds
			line.tick()
			eq(assert(r.seen.strip, "missing strip").canSkip, true, "fresh opening")
			line.voteStart(2)
			r.clock.now += Vote.Seconds
			line.tick()
			eq(assert(r.seen.panel, "missing panel").hall.skipRefusal, LineNames.Refusal.VoteSpent, "spent")
		end
		print("candidate rollover", pass, fill, table.concat(r.log, ", "))
	end

	for _, first in { 1, 5 } do
		for _, both in { false, true } do
			local r = setup(true, true)
			local old = r.live[first]
			local other = if first == 1 then 5 else 1
			local second = r.live[other]
			r.line.seatEnded(first, End.Asked)
			local card = r.seen.mine[first]
			eq(card.setWord, if first == 1 then N.Words.LeftEarly else nil, "departure card")
			if first == 1 then
				eq(card.setJobs, JOB * Turn.Songs, "host JOBs")
			end
			if both then
				r.line.seatEnded(other, End.Asked)
			end
			r.line.join(first)
			eq(r.results[old], nil, "early pair payment")
			r.verdict(pass)
			eq(r.results[old].forfeit, pass, "departed verdict")
			eq(r.seen.mine[first].setWordEndsAt, if pass then card.setWordEndsAt else nil, "duplicate card")
			eq(r.seen.mine[first].barEndsAt, bar, "departed bar")
			eq(r.seen.mine[other].barEndsAt, bar, "partner bar")
			if both or pass then
				eq(r.results[second].forfeit, pass, "partner verdict")
			else
				eq(r.live[other], second, "partner controls")
			end
		end
	end
	for _, cancel in { false, true } do
		local r = setup(true, false)
		local old = r.live[1]
		r.line.join(2)
		r.line.takeDecks(2)
		local incoming = r.live[2]
		if cancel then
			r.line.seatEnded(2, End.Asked)
		end
		r.line.onLouder(B)
		eq(r.results[old], nil, "handover credit")
		r.verdict(pass)
		eq(r.results[old].forfeit, pass, "handover outcome")
		if not cancel then
			eq(r.live[2], incoming, "incoming generation")
		end
	end
	for _, soft in { false, true } do
		local r = setup(true, false, true)
		local old = r.live[1]
		if soft then
			for _ = 1, Turn.Fills do
				r.line.onFilled(A)
			end
		else
			r.line.seatEnded(1, End.Asked)
		end
		eq(r.results[old], nil, "early close")
		r.verdict(pass)
		eq(r.results[old].forfeit, pass, "early verdict")
	end
	for _, pair in { false, true } do
		local r = setup(true, pair, true)
		local guest = r.live[5]
		if pair then
			r.line.seatEnded(5, End.Asked)
		end
		r.line.invite(1, 2)
		r.line.accept(2)
		local fresh = r.live[2]
		r.line.setInHall(6, true)
		r.line.vote(6, true)
		r.line.vote(2, true)
		eq(assert(r.seen.strip, "missing strip").voteEndsAt, DEADLINE, "electorate changed")
		r.verdict(pass)
		eq(r.live[2], fresh, "replacement removed")
		eq(r.seen.mine[2].barEndsAt, nil, "replacement barred")
		if pair then
			eq(r.results[guest].forfeit, pass, "replaced guest")
		end
		eq(r.seen.mine[1].barEndsAt, bar, "original host")
	end
end
print("PASS Mix candidate vote ownership")

for _, bar in { false, true } do
	local a, b = setup(true, true, true, "a"), setup(true, false, true, "b")
	local lines = { a = a.line, b = b.line }
	local old = assert(a.line.tenure(), "no staff tenure")
	local guest, host = a.live[5], a.live[1]
	a.line.seatEnded(5, End.Asked)
	assert(not MixLine.removeAt(lines, "a", true, old, bar), "stale staff removal")
	local current = assert(a.line.tenure(), "no current staff tenure")
	assert(MixLine.removeAt(lines, "a", true, current, bar), "remove ignored")
	assert(not MixLine.removeAt(lines, "a", true, current, bar), "double staff removal")
	eq(a.results[host].forfeit, true, "staff forfeit")
	local barEnd = if bar then a.clock.now + Vote.BarSeconds else nil
	eq(a.seen.mine[1].barEndsAt, barEnd, "staff choice")
	eq(a.results[guest], nil, "staff touched former guest")
	a.verdict(true)
	eq(a.results[guest].forfeit, true, "departed guest vote survived staff")
	eq(a.seen.mine[1].barEndsAt, barEnd, "staff choice overridden")
	eq(b.line.pendingVote(1), true, "second venue lost ballot")
	b.verdict(false)
	eq(b.seen.mine[1].barEndsAt, nil, "other venue barred")
	local r = setup(true, false)
	local voted = r.live[1]
	r.line.onLouder(B)
	local continuing = r.live[1]
	r.line.seatEnded(1, End.Asked)
	eq(r.results[continuing].forfeit, false, "continuation left")
	eq(r.results[voted], nil, "departure collapsed old vote")
	r.verdict(bar)
	eq(r.results[voted].forfeit, bar, "rollover departure")
end
do
	local r = setup(true, false)
	r.options.renew = false
	local old = r.live[1]
	r.line.onLouder(B)
	eq(r.line.tenure(), nil, "failed renewal retained controls")
	eq(r.results[old], nil, "failed renewal settled ballot")
	r.clock.now = DEADLINE
	local check = assert(r.driver.check, "missing independent deadline")
	check()
	eq(r.results[old].forfeit, false, "independent expiry")
	check()
end
do
	local r = setup(true, true, true)
	r.line.seatEnded(1, End.Left)
	r.verdict(true)
	eq(r.seen.mine[1], nil, "departed host card")
end
do
	local r = setup(false, false)
	r.line.onLouder(B)
	r.verdict(false)
	local first = r.seen.rated[1]
	for _ = 1, Turn.Songs do
		r.line.onRated(A, N.Rating.Clean, { 1 })
		r.line.onLouder(A)
		r.clock.now += Turn.OnAirSeconds
		r.line.tick()
	end
	r.line.onLouder(B)
	eq(r.seen.rated[2], r.seen.bumps[2], "legacy renewal metadata")
	assert(first.token ~= r.seen.rated[2].token, "legacy renewal token reused")
end
print("PASS staff isolation, renewal, departure and deadline")

do
	local r = setup(true, true)
	local host, guest = r.live[1], r.live[5]
	r.line.shutdown()
	r.line.shutdown()
	eq(next(r.live), nil, "shutdown left a seat")
	eq(next(r.results), nil, "shutdown forced verdict")
	r.clock.now = DEADLINE
	local check = assert(r.driver.check, "missing deadline")
	check()
	eq(r.results[host].forfeit, false, "host deadline")
	eq(r.results[guest].forfeit, false, "guest deadline")
end
print("PASS teardown with independent expiry")

-- Exercise a grade that arrives before handover, including cancellation.
local ratings: { N.RatingName } = { N.Rating.Clean, N.Rating.Rough }
for _, candidate in { false, true } do
	local job = if candidate then JOB else Rig.job
	for _, rating in ratings do
		for _, cancel in { true, false } do
			local r = setup(candidate, false)
			local old = r.live[1]
			r.line.join(2)
			r.line.takeDecks(2)
			local first = assert(r.line.seatOf(2).token, "missing first seat")
			r.line.onRated(B, rating, { 2 })
			if cancel then
				r.line.seatEnded(2, End.Asked)
				if candidate then
					eq(r.detached[first], Outcome.Left, "cancelled incoming close")
				else
					eq(r.seen.closed[2], Outcome.Left, "default cancelled close")
				end
				r.line.join(2)
				r.line.takeDecks(2)
				assert(r.line.seatOf(2).token ~= first, "re-admission needs a fresh booking")
			end
			local incoming = r.live[2]
			r.line.onLouder(B)
			r.line.onRated(A, N.Rating.Clean, { 2 })
			r.verdict(false)
			eq(r.seen.mine[1].setWord, N.SetWord.GreatSet, "incoming rating changed outgoing grade")
			if candidate then
				eq(r.results[old].word, N.SetWord.GreatSet, "deferred grade")
			else
				eq(r.seen.rated[1], r.seen.bumps[1], "default metadata")
			end
			eq(r.seen.mine[1].setJobs, job * Turn.Songs, "incoming JOB changed outgoing pay")
			local grades: { string } = { N.Rating.Clean }
			if not cancel then
				table.insert(grades, 1, rating)
			end
			for song = 1, Turn.Songs do
				if song > 1 then
					r.line.onLouder(A)
				end
				r.clock.now += Turn.OnAirSeconds
				r.line.tick()
			end
			r.line.seatEnded(2, End.Asked)
			eq(r.seen.mine[2].setGrades, table.concat(grades, N.Words.GradeSeparator), "incoming booking grade history")
			eq(
				r.seen.mine[2].setJobs,
				if not cancel and rating == N.Rating.Clean then job * 2 else job,
				"incoming credited JOBs"
			)
			if candidate then
				eq(r.results[incoming].forfeit, false, "unrelated forfeit")
			else
				eq(r.seen.closed[2], Outcome.Completed, "default incoming close")
			end
		end
	end
	print("PASS incoming ratings before and after transfer or cancellation", candidate)
end

-- An ordinary handover with no outstanding ballot closes through TurnEnd.
do
	local r = setup(false, false)
	r.verdict(false)
	r.line.join(2)
	r.line.takeDecks(2)
	r.line.onRated(B, N.Rating.Clean, { 2 })
	r.line.onLouder(B)
	eq(r.seen.closed[1], Outcome.Completed, "ordinary outgoing close")
	eq(r.seen.mine[1].setJobs, Rig.job * Turn.Songs, "ordinary outgoing JOBs")
	r.line.seatEnded(2, End.Asked)
	eq(r.seen.mine[2].setJobs, Rig.job, "first incoming JOB retained")
end
print("PASS default handover without a pending ballot")

-- A single cut can close the judge's hold and the louder hold on the same sample.
local Decks = require("./fixtures/MixDecksRig")
local function transition(r: typeof(setup(true, false)), pair: boolean, rating: N.RatingName)
	local host = { UserId = 1 }
	local guest = if pair then { UserId = 5 } else nil
	return Decks.crossfade(host, guest, {
		grade = if rating == N.Rating.Smooth then nil else rating,
		louder = function(h)
			r.line.onLouder(B)
			if r.line.tenure() == nil then
				Decks.own(h, nil, nil)
			end
		end,
		rated = function(grade, players)
			eq(grade, rating, "boundary grade")
			local ids = {}
			for _, player in players do
				table.insert(ids, player.UserId)
			end
			r.line.onRated(B, grade, ids)
		end,
	})
end

local cleanGrades = table.concat(table.create(Turn.Songs, N.Rating.Clean), N.Words.GradeSeparator)
local boundaryRatings: { N.RatingName } = { N.Rating.Smooth, N.Rating.Clean, N.Rating.Rough }
for _, candidate in { false, true } do
	local job = if candidate then JOB else Rig.job
	for _, pair in { false, true } do
		local members: { number } = if pair then { 1, 5 } else { 1 }
		for index = 1, #boundaryRatings do
			local rating: N.RatingName = boundaryRatings[index]
			for _, ballot in { false, true } do
				local r = setup(candidate, pair)
				if not ballot then
					r.verdict(false)
				end
				local old: { [number]: string } = {}
				for _, id in members do
					old[id] = assert(r.line.seatOf(id).token, "missing outgoing seat")
				end
				local h = transition(r, pair, rating)
				eq(#h.rated, 1, "one shared grade")
				if candidate and ballot then
					eq(r.results[old[1]], nil, "premature result")
					r.verdict(false)
				end
				for _, id in members do
					local card = r.seen.mine[id]
					eq(card.setGrades, cleanGrades, "outgoing grade history")
					eq(card.setWord, N.SetWord.GreatSet, "outgoing grade")
					eq(card.setJobs, job * Turn.Songs, "outgoing pay")
					assert(old[id] ~= r.line.seatOf(id).token, "booking did not renew")
					if candidate then
						eq(r.results[old[id]].word, N.SetWord.GreatSet, "old booking credit")
					end
				end
				if not candidate then
					eq(#r.seen.bumps, #members, "good sets")
					eq(#r.seen.rated, #members, "goal notifications")
					if ballot then
						r.verdict(false)
					end
				end
				for song = 1, Turn.Songs do
					if song > 1 then
						r.line.onLouder(A)
					end
					r.clock.now += Turn.OnAirSeconds
					r.line.tick()
				end
				r.line.onLouder(B)
				for _, id in members do
					local card = r.seen.mine[id]
					eq(card.setGrades, rating, "one successor grade")
					eq(card.setJobs, if rating == N.Rating.Rough then 0 else job, "one successor JOB")
				end
			end
		end
	end
	local paused = setup(candidate, false)
	paused.line.setClosed(true)
	eq(#transition(paused, false, N.Rating.Clean).rated, 0, "paused line credited")
	local passed = setup(candidate, false)
	local old = passed.live[1]
	transition(passed, false, N.Rating.Smooth)
	local current = passed.live[1]
	passed.verdict(true)
	if candidate then
		eq(passed.results[old].forfeit, true, "old ballot")
		eq(passed.results[current].forfeit, false, "successor ballot")
		eq(passed.seen.mine[1].setJobs, job * Turn.Songs, "old ballot JOBs")
	end
end
do
	local refused = setup(true, false)
	refused.options.renew = false
	eq(#transition(refused, false, N.Rating.Clean).rated, 0, "refused renewal credited")
	refused.verdict(false)
end
print("PASS same-sample rollover grades and JOBs")
