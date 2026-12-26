--!strict
-- Offline test of what the hall DJ line's server publishes for the DJ LINE disc and panel (brief 61 item 159; DalbitMix/MixLine.luau
-- and MixLineApply over the real rules): who's next, the bar's end, the player's turn result, the notices MISSED, BACK OF DJ LINE
-- and LEFT THE DJ LINE, the disc's marks (MixLineDisc.marks) and each player's line state for the disc's presence. Stub decks, a
-- stub shift book and a stub clock. Each test names the failure it catches. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitMix/tests/mix_line_panel_server.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixConfig = require("../../../ReplicatedStorage/DalbitMix/MixConfig")
local MixLineNames = require("../../../ReplicatedStorage/DalbitMix/MixLineNames")
local MixLinePanel = require("../../../ReplicatedStorage/DalbitMix/MixLinePanel")
local MixLineView = require("../../../ReplicatedStorage/DalbitMix/MixLineView")
local MixNames = require("../../../ReplicatedStorage/DalbitMix/MixNames")
local MixLine = require("../MixLine")

local VoteCfg, LineCfg = MixConfig.Vote, MixConfig.Line
local Words, LineState, Deck = MixNames.Words, MixNames.LineState, MixNames.Deck
local Outcome = MixLineNames.Outcome
local START = 1000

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
local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end
local function expect(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end

type Seen = {
	strip: MixLineView.Strip?,
	closed: { [number]: string },
	mine: { [number]: MixLineView.Mine },
	panel: MixLinePanel.Published?,
}
type Rig = { line: MixLine.MixLine, clock: { now: number }, seen: Seen, locked: { [number]: boolean } }

local function newRig(): Rig
	local clock = { now = START }
	local seen: Seen = { closed = {}, mine = {}, panel = nil }
	local locked: { [number]: boolean } = {}
	local decks: MixLine.Decks = {
		take = function(_self, _owner)
			return true
		end,
		apply = function(_self, _holds) end,
		fadeToHouse = function(_self) end,
		release = function(_self, _endsAt) end,
		endsAt = function(_self, _deckId)
			return nil
		end,
		louder = function(_self)
			return nil
		end,
		heldDeck = function(_self)
			return nil
		end,
		airDeck = function(_self)
			return Deck.A
		end,
		trackOf = function(_self, _deckId)
			return nil
		end,
		destroy = function(_self) end,
	}
	local line = MixLine.new({
		decks = decks,
		hooks = {
			seat = function(_id, _chipId, _retireNpc)
				return true
			end,
			unseat = function(id, _lineWord, outcome)
				assert(seen.closed[id] == nil, "duplicate close")
				seen.closed[id] = outcome
			end,
			job = function(_id)
				return true
			end,
			busy = function(_id)
				return true
			end,
			may = function(id)
				return locked[id] ~= true
			end,
			renew = function(_id)
				return true
			end,
		},
		pay = {
			job = function(_id)
				return 1
			end,
			shift = function(_id)
				return 1
			end,
		},
		outcomes = { Completed = "Completed", Forfeit = "Forfeit", Left = "Left" },
		chipId = "ChipId",
		lineWord = nil,
		now = function()
			return clock.now
		end,
		nameOf = function(id)
			return "P" .. id
		end,
		bump = function(_id, _stat)
			return true
		end,
		setRated = function(_id, _word) end,
		crowd = function(_rating) end,
		distanceToSpot = function(_id)
			return nil
		end,
		publish = function(strip, mine, panel)
			seen.strip = strip
			seen.mine, seen.panel = mine, panel
		end,
		say = function(_reason, _message) end,
	})
	return { line = line, clock = clock, seen = seen, locked = locked }
end

local function stripOf(rig: Rig): MixLineView.Strip
	return assert(rig.seen.strip, "no strip was published")
end

local function panelOf(rig: Rig): MixLinePanel.Published
	local panel = rig.seen.panel
	if panel == nil then
		error("no panel was published", 2)
	end
	return panel
end

-- a player's published mark time, nil without one
local function markAt(rig: Rig, id: number): number?
	local mark = panelOf(rig).marks[id]
	return if mark ~= nil then mark.at else nil
end

local function inHall(rig: Rig, ids: { number })
	for _, id in ids do
		rig.line.setInHall(id, true)
	end
end

local function seatDj(rig: Rig, id: number)
	rig.line.join(id)
	rig.line.takeDecks(id)
end

test("who's next is published by name without the DJ, and the DJ's line state is on the decks", function()
	local rig = newRig()
	inHall(rig, { 1, 2, 3, 4 })
	seatDj(rig, 1)
	rig.line.join(2)
	rig.line.join(3)
	local hall = panelOf(rig).hall
	eq(hall.nextName, "P2", "the next name")
	eq(hall.nextMore, 1, "how many more wait")
	eq(rig.line.stateOf(1), LineState.OnDecks, "the DJ's state, which hides their disc")
	eq(rig.line.stateOf(2), LineState.Waiting, "a waiting player's state")
	eq(rig.line.stateOf(4), nil, "a stranger's state")
	eq(hall.onDecks, true, "a player DJs")
	eq(hall.skipRefusal, MixLineNames.Refusal.TooEarly, "SKIP DJ's refusal in the DJ's first minutes")
	eq(hall.skipOpensAt, START + VoteCfg.NotBeforeSeconds, "when voting opens")
	local panel = panelOf(rig)
	eq(panel.mine[3].place, 2, "a waiting player's place")
	eq(panel.mine[4].locked, false, "a player with the DJ role reads locked")
end)

test("a player without the DJ role is published as locked, and a voter's ballot as voted", function()
	local rig = newRig()
	rig.locked[5] = true
	inHall(rig, { 1, 2, 3, 4, 5 })
	seatDj(rig, 1)
	rig.clock.now += VoteCfg.NotBeforeSeconds
	rig.line.voteStart(2)
	local panel = panelOf(rig)
	eq(panel.mine[5].locked, true, "the locked player")
	eq(panel.mine[2].voted, true, "the starter's ballot")
	eq(panel.mine[3].voted, false, "a voter yet to vote")
end)

test("a vote's start marks every listener at its time, never the DJ", function()
	local rig = newRig()
	inHall(rig, { 1, 2, 3, 4 })
	seatDj(rig, 1)
	rig.clock.now += VoteCfg.NotBeforeSeconds
	rig.line.voteStart(2)
	for _, id in { 2, 3, 4 } do
		eq(markAt(rig, id), rig.clock.now, "player " .. id .. "'s mark")
		eq(panelOf(rig).marks[id].endsAt, rig.clock.now + VoteCfg.Seconds, "the vote's mark lapses with it")
	end
	expect(markAt(rig, 1) ~= rig.clock.now, "the DJ marked by the vote (their own call-up marked them before)")
	local hall = panelOf(rig).hall
	eq(hall.skipRefusal, MixLineNames.Refusal.VoteRunning, "SKIP DJ's refusal while the vote runs")
end)

test("a decisive late ballot before the next tick leaves the DJ playing", function()
	local rig = newRig()
	inHall(rig, { 1, 2, 3, 4 })
	seatDj(rig, 1)
	rig.clock.now += VoteCfg.NotBeforeSeconds
	rig.line.voteStart(2)
	rig.line.vote(3, true)
	rig.clock.now += VoteCfg.Seconds + 0.01
	rig.line.vote(4, true)
	eq(rig.seen.closed[1], nil, "no shift close")
	eq(rig.line.stateOf(1), LineState.OnDecks, "DJ stays on")
	eq(rig.seen.mine[1].barEndsAt, nil, "no bar")
	eq(panelOf(rig).hall.skipRefusal, MixLineNames.Refusal.VoteSpent, "the failed vote is spent")
end)

local function finalSongVote(pair: boolean, waiter: boolean): (Rig, number)
	local Turns, Rating = MixConfig.Turn, MixNames.Rating
	local rig = newRig()
	inHall(rig, { 1, 2, 3, 4 })
	seatDj(rig, 1)
	if pair then
		inHall(rig, { 5 })
		rig.line.invite(1, 5)
		rig.line.accept(5)
	end
	if waiter then
		rig.line.join(2)
	end
	local start = rig.clock.now + VoteCfg.NotBeforeSeconds
	for _ = 1, Turns.Songs - 1 do
		rig.line.onRated(Deck.A, Rating.Clean, { 1 })
		rig.line.onLouder(Deck.A)
		rig.clock.now += Turns.OnAirSeconds
		rig.line.tick()
	end
	rig.clock.now = start - Turns.OnAirSeconds + 1
	rig.line.onRated(Deck.A, Rating.Clean, { 1 })
	rig.line.onLouder(Deck.A)
	rig.clock.now = start
	rig.line.voteStart(2)
	rig.line.vote(3, true)
	rig.clock.now += 1
	rig.line.tick()
	return rig, start
end

local function rolloverVote(fill: boolean): (Rig, number)
	local rig, start = finalSongVote(false, false)
	local original = stripOf(rig)
	local tenure = rig.line.tenure()
	if fill then
		rig.line.onFilled(Deck.B)
	else
		rig.line.onLouder(Deck.B)
	end
	eq(rig.line.stateOf(1), LineState.OnDecks, "the DJ carries on")
	expect(rig.line.tenure() ~= tenure, "a fresh turn starts")
	rig.line.voteStart(4)
	eq(panelOf(rig).hall.skipRefusal, MixLineNames.Refusal.VoteRunning, "no overlapping vote")
	eq(panelOf(rig).mine[4].voted, false, "the refused start casts no ballot")
	local strip = stripOf(rig)
	eq(strip.voteText, original.voteText, "the original tally survives")
	eq(strip.voteEndsAt, start + VoteCfg.Seconds, "the original deadline survives")
	return rig, start + VoteCfg.Seconds
end

test("a carried vote can still pass before its deadline", function()
	local rig = rolloverVote(false)
	rig.line.vote(4, true)
	eq(stripOf(rig).result, Words.DjSkipped, "the original vote passes")
	eq(rig.seen.mine[1].barEndsAt, rig.clock.now + VoteCfg.BarSeconds, "the DJ is barred")
end)

test("a carried timeout leaves one vote for the fresh turn after its own opening delay", function()
	for _, fill in { false, true } do
		local rig, deadline = rolloverVote(fill)
		local opens = rig.clock.now + VoteCfg.NotBeforeSeconds
		rig.clock.now = deadline
		rig.line.tick()
		eq(stripOf(rig).result, Words.VoteFailed, "the carried vote expires at its deadline")
		eq(panelOf(rig).hall.skipRefusal, MixLineNames.Refusal.TooEarly, "the fresh vote is unspent")
		eq(panelOf(rig).hall.skipOpensAt, opens, "opening measured from rollover")
		rig.clock.now = opens - 1
		rig.line.voteStart(2)
		eq(panelOf(rig).hall.skipRefusal, MixLineNames.Refusal.TooEarly, "refused just before opening")
		rig.clock.now = opens
		rig.line.tick()
		eq(stripOf(rig).canSkip, true, "the server permits a new vote")
		eq(panelOf(rig).hall.skipRefusal, nil, "the panel permits a new vote")
		rig.line.voteStart(2)
		eq(stripOf(rig).voteEndsAt, opens + VoteCfg.Seconds, "a new ballot starts")
		if fill then
			rig.line.vote(3, true)
			rig.line.vote(4, true)
			eq(stripOf(rig).result, Words.DjSkipped, "the new vote passes")
		else
			rig.clock.now += VoteCfg.Seconds
			rig.line.tick()
			eq(stripOf(rig).result, Words.VoteFailed, "the new vote expires")
			eq(panelOf(rig).hall.skipRefusal, MixLineNames.Refusal.VoteSpent, "only one vote per turn")
		end
	end
end)

test("a host who leaves after the final count shares the outgoing vote with the guest", function()
	for _, pass in { true, false } do
		local rig, start = finalSongVote(true, true)
		rig.line.seatEnded(1, MixLineNames.SeatEnd.Asked)
		eq(rig.seen.closed[1], nil, "host awaits the vote")
		eq(rig.line.pendingVote(1), true, "host SHIFT protected")
		eq(rig.line.stateOf(5), LineState.OnDecks, "guest takes over")
		rig.line.takeDecks(2)
		rig.line.onLouder(Deck.B)
		if pass then
			rig.line.vote(4, true)
		else
			rig.clock.now = start + VoteCfg.Seconds
			rig.line.tick()
		end
		for _, id in { 1, 5 } do
			eq(rig.line.pendingVote(id), false, "hold released")
			eq(rig.seen.closed[id], if pass then Outcome.Forfeit else Outcome.Completed, "pair outcome")
			eq(rig.seen.mine[id].barEndsAt, if pass then rig.clock.now + VoteCfg.BarSeconds else nil, "pair bar")
		end
		eq(rig.seen.closed[2], nil, "incoming shift remains open")
	end
end)

test("handover settles the outgoing SHIFT only when the vote resolves", function()
	for _, delay in { 0, VoteCfg.Seconds, VoteCfg.Seconds + 0.01 } do
		local pass = delay == 0
		local rig, start = finalSongVote(false, true)
		rig.line.takeDecks(2)
		rig.line.onLouder(Deck.B)
		eq(rig.line.stateOf(2), MixNames.LineState.OnDecks, "the incoming DJ takes over immediately")
		eq(rig.seen.closed[1], nil, "SHIFT awaits the result")
		eq(rig.line.pendingVote(1), true, "pending shift blocks ordinary clock-out")
		eq(rig.line.pendingVote(2), false, "incoming shift independent")
		eq(rig.seen.mine[4].canVote, true, "the last voter still sees the ballot")
		rig.line.onRated(Deck.B, MixNames.Rating.Rough, { 2 })
		if pass then
			rig.line.vote(4, true)
			eq(rig.seen.mine[1].setShift, 0, "forfeit")
			eq(rig.seen.mine[1].barEndsAt, rig.clock.now + VoteCfg.BarSeconds, "outgoing bar")
		else
			rig.clock.now = start + delay
			rig.line.vote(4, true)
			eq(rig.seen.mine[1].barEndsAt, nil, "late ballot rejected")
			eq(rig.seen.mine[1].setShift, 1, "completed SHIFT")
			eq(rig.seen.mine[1].setWord, MixNames.SetWord.GreatSet, "outgoing grades only")
		end
		local outcome = if pass then Outcome.Forfeit else Outcome.Completed
		eq(rig.seen.closed[1], outcome, "outgoing shift closed once")
		eq(rig.line.stateOf(2), MixNames.LineState.OnDecks, "incoming DJ stays on")
		eq(rig.seen.mine[2].barEndsAt, nil, "no incoming bar")
		eq(rig.seen.closed[2], nil, "incoming shift remains open")
	end
end)

test("a passed vote publishes the DJ's bar and turn result (SKIPPED, DJ LINE BACK IN), and marks them", function()
	local rig = newRig()
	inHall(rig, { 1, 2, 3, 4 })
	seatDj(rig, 1)
	rig.clock.now += VoteCfg.NotBeforeSeconds
	rig.line.voteStart(2)
	rig.line.vote(3, true)
	rig.line.vote(4, true)
	local panel = panelOf(rig)
	local dj = panel.mine[1]
	expect(dj ~= nil, "nothing published for the skipped DJ")
	eq(dj.barredUntil, rig.clock.now + VoteCfg.BarSeconds, "the bar's end")
	eq(dj.turnResult, Outcome.Forfeit, "the turn result")
	expect(dj.turnResultEndsAt ~= nil and dj.turnResultEndsAt > rig.clock.now, "the turn result's time")
	eq(markAt(rig, 1), rig.clock.now, "the skipped DJ's mark")
	eq(panel.marks[1].endsAt, nil, "the turn's end holds until seen")
	rig.clock.now += VoteCfg.BarSeconds
	rig.line.tick()
	eq(panelOf(rig).mine[1].barredUntil, nil, "a bar published after its end")
end)

test("a first miss publishes MISSED, BACK OF DJ LINE; the second LEFT THE DJ LINE", function()
	local rig = newRig()
	inHall(rig, { 1 })
	rig.line.join(1)
	rig.clock.now += LineCfg.CallUpSeconds
	rig.line.tick()
	eq(rig.seen.mine[1].notice, Words.Missed, "the first miss's notice")
	eq(markAt(rig, 1), rig.clock.now, "the miss's mark")
	rig.clock.now += LineCfg.CallUpSeconds
	rig.line.tick()
	eq(rig.seen.mine[1].notice, Words.LeftLine, "the drop's notice")
end)

test("a line holder dropped out of the hall gets LEFT THE DJ LINE, and their mark outlives the notice", function()
	local rig = newRig()
	inHall(rig, { 1, 2 })
	seatDj(rig, 1)
	rig.line.join(2)
	rig.line.setInHall(2, false)
	rig.clock.now += LineCfg.OutOfHallSeconds
	rig.line.tick()
	local mine = rig.seen.mine[2]
	expect(mine ~= nil, "the dropped player left the view with their notice unseen")
	eq(mine.notice, Words.LeftLine, "the drop's notice")
	local droppedAt = rig.clock.now
	eq(markAt(rig, 2), droppedAt, "the drop's mark")
	rig.clock.now += LineCfg.OutOfHallSeconds
	rig.line.tick()
	eq(rig.seen.mine[2], nil, "the player still in view after the notice")
	eq(markAt(rig, 2), droppedAt, "the mark went with the view")
	rig.line.seatEnded(2, MixLineNames.SeatEnd.Left)
	eq(markAt(rig, 2), nil, "a player who left the server keeps a mark")
end)

test("leaving the line by one's own press marks nothing and gives no notice", function()
	local rig = newRig()
	inHall(rig, { 1, 2 })
	seatDj(rig, 1)
	rig.line.join(2)
	rig.line.leaveLine(2)
	eq(markAt(rig, 2), nil, "a mark for the player's own leave")
	eq(rig.seen.mine[2].notice, nil, "a notice for the player's own leave")
end)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
