--!strict
-- Offline test of the DJ LINE disc's rules (DalbitMix/MixLineDisc.luau, brief 61 item 159): who sees the disc, which line events
-- mark it pending, when the mark clears (a call the pause withdrew at once), and which events still show a card of their own.
-- Each test names the failure it catches; every time is read from MixConfig and MixLineConfig. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_disc.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixConfig = require("../MixConfig")
local MixLineDisc = require("../MixLineDisc")
local MixLineNames = require("../MixLineNames")
local MixLineRules = require("../MixLineRules")
local MixLineView = require("../MixLineView")
local MixNames = require("../MixNames")

local Kind, Outcome = MixLineNames.Kind, MixLineNames.Outcome
local Turns, VoteCfg, LineCfg = MixConfig.Turn, MixConfig.Vote, MixConfig.Line
local LineState = MixNames.LineState
local Card = MixLineDisc.Card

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

local function hallWith(ids: { number }): MixLineRules.Line
	local line = MixLineRules.new()
	for _, id in ids do
		MixLineRules.setInHall(line, id, true, 0)
	end
	return line
end

local function seated(line: MixLineRules.Line, id: number, at: number)
	MixLineRules.join(line, id, at)
	local took = MixLineRules.takeDecks(line, id, at)
	expect(#took > 0 and took[1].kind == Kind.TookDecks, "taking the decks was refused")
end

local function marked(line: MixLineRules.Line, events: { MixLineRules.Event }): { [number]: boolean }
	local set: { [number]: boolean } = {}
	for _, mark in MixLineDisc.marks(line, events) do
		set[mark.id] = true
	end
	return set
end

local function markOf(line: MixLineRules.Line, events: { MixLineRules.Event }, id: number): MixLineDisc.Mark?
	for _, mark in MixLineDisc.marks(line, events) do
		if mark.id == id then
			return mark
		end
	end
	return nil
end

local function blankMine(state: string?): MixLineView.Mine
	return {
		state = state,
		place = nil,
		action = MixLineNames.Action.Join,
		calledEndsAt = nil,
		canVote = false,
		invite = nil,
		inviteEndsAt = nil,
		notice = nil,
		setWord = nil,
		setWordEndsAt = nil,
	}
end

test("the disc shows in a music area to anyone not on the decks (a DJ would get a second, useless control)", function()
	expect(MixLineDisc.shown(true, nil), "a listener in the hall")
	expect(MixLineDisc.shown(true, LineState.Waiting), "a player waiting in the line")
	expect(MixLineDisc.shown(true, LineState.CalledUp), "a called-up player, not yet on the decks")
	expect(not MixLineDisc.shown(true, LineState.OnDecks), "the DJ (and an incoming DJ who took the decks)")
	expect(not MixLineDisc.shown(true, LineState.Guest), "a B2B guest runs a deck on the DJ panel")
	expect(not MixLineDisc.shown(true, LineState.HandingOver), "the outgoing DJ keeps the read-only DJ panel")
	expect(not MixLineDisc.shown(false, nil), "out of every music area")
	expect(not MixLineDisc.shown(false, LineState.Waiting), "a line holder out of the area")
end)

test("a vote's start and result mark every listener in the hall, never the DJ or guest (who has no disc)", function()
	local line = hallWith({ 1, 2, 3, 4 })
	seated(line, 1, 0)
	local started = MixLineRules.voteStart(line, 2, VoteCfg.NotBeforeSeconds)
	local set = marked(line, started)
	expect(set[2] and set[3] and set[4], "every listener marked at the vote's start")
	expect(not set[1], "the DJ marked")
	MixLineRules.voteCast(line, 3, true, VoteCfg.NotBeforeSeconds + 1)
	local passedEvents = MixLineRules.voteCast(line, 4, true, VoteCfg.NotBeforeSeconds + 2)
	local passedVote = false
	for _, e in passedEvents do
		passedVote = passedVote or e.kind == Kind.VotePassed
	end
	expect(passedVote, "the vote did not pass")
	set = marked(line, passedEvents)
	expect(set[2] and set[3] and set[4], "every listener marked by the result")
end)

test("a vote that fails for want of yes votes marks the hall; a ballot alone marks nobody", function()
	local line = hallWith({ 1, 2, 3, 4, 5 })
	seated(line, 1, 0)
	MixLineRules.voteStart(line, 2, VoteCfg.NotBeforeSeconds)
	local ballot = MixLineRules.voteCast(line, 3, false, VoteCfg.NotBeforeSeconds + 1)
	expect(#MixLineDisc.marks(line, ballot) == 0, "a ballot marked someone")
	local ended = MixLineRules.tick(line, VoteCfg.NotBeforeSeconds + VoteCfg.Seconds + 1)
	local set = marked(line, ended)
	expect(set[2] and set[3] and set[4] and set[5], "the failed vote's result marked nobody")
	expect(not set[1], "the DJ marked by the failed vote")
end)

test("a call-up, a miss and a drop mark only the player they are about", function()
	local line = hallWith({ 1, 2, 3 })
	local joined = MixLineRules.join(line, 2, 0)
	local set = marked(line, joined)
	expect(set[2] and not set[1] and not set[3], "the call-up marks its player only")
	local missed = MixLineRules.tick(line, LineCfg.CallUpSeconds)
	set = marked(line, missed)
	expect(set[2], "a first miss marks the player")
	-- the miss called them again at once (an empty line): a second miss drops them
	local dropped = MixLineRules.tick(line, 2 * LineCfg.CallUpSeconds)
	local drop = false
	for _, e in dropped do
		drop = drop or e.kind == Kind.Dropped
	end
	expect(drop, "the second miss did not drop the player")
	expect(marked(line, dropped)[2], "a drop marks the player")
end)

test("a line holder dropped out of the hall is marked (the disc tells them on their return)", function()
	local line = hallWith({ 1, 2 })
	seated(line, 1, 0)
	MixLineRules.join(line, 2, 1)
	MixLineRules.setInHall(line, 2, false, 2)
	local events = MixLineRules.tick(line, 2 + LineCfg.OutOfHallSeconds)
	expect(marked(line, events)[2], "the out-of-hall drop marked nobody")
end)

test("a B2B invite marks its guest only, and a turn's end marks the pair; a rollover marks nobody", function()
	local line = hallWith({ 1, 2, 3 })
	seated(line, 1, 0)
	local invited = MixLineRules.invite(line, 1, 2, 1, true)
	local set = marked(line, invited)
	expect(set[2] and not set[1] and not set[3], "the invite marks its guest only")
	local turnEnd: MixLineRules.Event = { kind = Kind.TurnEnd, id = 1, other = 2, outcome = Outcome.Forfeit }
	set = marked(line, { turnEnd })
	expect(set[1] and set[2], "a turn's end marks the DJ and the guest")
	local rollover: MixLineRules.Event =
		{ kind = Kind.TurnEnd, id = 1, outcome = Outcome.Completed, count = Turns.Songs, carryOn = true }
	expect(#MixLineDisc.marks(line, { rollover }) == 0, "a rollover marks the DJ who carries on")
end)

test("joining or leaving the line by one's own press marks nobody (the player saw it happen)", function()
	local line = hallWith({ 1, 2, 3 })
	seated(line, 1, 0)
	local joined = MixLineRules.join(line, 2, 1)
	expect(#MixLineDisc.marks(line, joined) == 0, "a join marked")
	local left = MixLineRules.leaveLine(line, 2, 2)
	expect(#MixLineDisc.marks(line, left) == 0, "a leave marked")
end)

local NOW = 1000

test("the pending ring: a mark newer than the last time the panel was seen, while the panel is shut", function()
	expect(not MixLineDisc.pending(nil, nil, nil, false, NOW), "no mark yet")
	expect(MixLineDisc.pending(10, nil, nil, false, NOW), "a mark never seen")
	expect(MixLineDisc.pending(10, nil, 5, false, NOW), "a mark after the panel was last seen")
	expect(not MixLineDisc.pending(10, nil, 10, false, NOW), "a mark seen at its own time")
	expect(not MixLineDisc.pending(10, nil, 12, false, NOW), "a mark seen since")
	expect(not MixLineDisc.pending(10, nil, 5, true, NOW), "an open panel shows the mark's news, so no ring")
end)

test("opening clears the ring and an event while open stays clear: seenAt on open and on close", function()
	local seenAt: number? = nil
	local markAt = 100
	expect(MixLineDisc.pending(markAt, nil, seenAt, false, NOW), "the vote's start rings")
	seenAt = MixLineDisc.seen(seenAt, 105)
	expect(not MixLineDisc.pending(markAt, nil, seenAt, true, NOW), "open")
	markAt = 110 -- the vote's result while the panel is open
	expect(not MixLineDisc.pending(markAt, nil, seenAt, true, NOW), "a mark while open")
	seenAt = MixLineDisc.seen(seenAt, 112) -- closing
	expect(not MixLineDisc.pending(markAt, nil, seenAt, false, NOW), "a mark seen while open rings after the close")
	expect(MixLineDisc.pending(120, nil, seenAt, false, NOW), "a later mark rings again")
	expect(MixLineDisc.seen(130, 125) == 130, "seenAt never moves back")
end)

test("news that lapses unseen clears its ring (an invite or a call that ran out); news until seen stays", function()
	local line = hallWith({ 1, 2, 3 })
	seated(line, 1, 0)
	local invite = markOf(line, MixLineRules.invite(line, 1, 2, 1, true), 2)
	expect(invite ~= nil and invite.endsAt == 1 + MixConfig.B2b.InviteSeconds, "the invite's mark lapses with it")
	local endsAt = (invite :: MixLineDisc.Mark).endsAt
	expect(MixLineDisc.pending(1, endsAt, nil, false, 2), "an unseen invite rings")
	expect(not MixLineDisc.pending(1, endsAt, nil, false, endsAt :: number), "a lapsed invite still rings")
	local called = markOf(MixLineRules.new(), MixLineRules.join(hallWith({ 4 }), 4, 0), 4)
	expect(called ~= nil and called.endsAt == LineCfg.CallUpSeconds, "the call-up's mark lapses with the call")
	local turnEnd: MixLineRules.Event = { kind = Kind.TurnEnd, id = 1, outcome = Outcome.Forfeit }
	local result = markOf(line, { turnEnd }, 1)
	expect(result ~= nil and result.endsAt == nil, "a turn's end holds until seen")
	expect(MixLineDisc.pending(5, nil, nil, false, 1e9), "news until seen lapsed")
	-- a call-up and a miss in one batch: the miss holds until seen
	local both: { MixLineRules.Event } = {
		{ kind = Kind.CallUp, id = 3, expiresAt = 50 },
		{ kind = Kind.Missed, id = 3 },
	}
	local mark = markOf(line, both, 3)
	expect(mark ~= nil and mark.endsAt == nil, "the longer mark did not win")
end)

test("a call withdrawn by the pause stops the ring at once, in the same batch that takes the card away", function()
	local line = hallWith({ 1, 2 })
	local call = markOf(line, MixLineRules.join(line, 2, 0), 2)
	expect(call ~= nil and call.endsAt == LineCfg.CallUpSeconds, "the call-up did not mark its player until its end")
	local at = 1
	expect(
		MixLineDisc.pending(0, LineCfg.CallUpSeconds, nil, false, at),
		"the call's ring is not pulsing before the pause"
	)
	local closed: { MixLineRules.Event } = {}
	MixLineRules.setClosed(line, true, at, closed)
	local withdrawn = markOf(line, closed, 2)
	expect(withdrawn ~= nil and withdrawn.endsAt == at, "the withdrawn call's mark did not lapse at the pause")
	expect(
		not MixLineDisc.pending(at, (withdrawn :: MixLineDisc.Mark).endsAt, nil, false, at),
		"the ring still pulses for a withdrawn call"
	)
	local mine = MixLineView.mine(line, 2, at, function(_id: number): string
		return ""
	end)
	expect(#MixLineDisc.cards(mine, nil, nil, at) == 0, "the withdrawn call still shows its card")
	expect(markOf(line, closed, 1) == nil, "the pause marked a player with no call out")
	local both: { MixLineRules.Event } = {
		{ kind = Kind.CallUp, id = 3, at = 0, expiresAt = LineCfg.CallUpSeconds },
		{ kind = Kind.LineClosed, id = 3, at = at },
	}
	local same = markOf(line, both, 3)
	expect(same ~= nil and same.endsAt == at, "a call and its withdrawal in one batch kept the call's end")
end)

test("the call-up's card stays on top of an open edge panel; the turn-end card yields", function()
	expect(MixLineDisc.onTop(Card.CallUp), "the call-up yields")
	expect(not MixLineDisc.onTop(Card.TurnEnd), "the turn-end card stays on top")
end)

test("on a phone, the DJ LINE panel open hides the other discs, jump and RUN; nothing else does", function()
	local name = "DjLine"
	expect(MixLineDisc.phoneHides(true, name, name), "the open DJ LINE panel on a phone")
	expect(not MixLineDisc.phoneHides(false, name, name), "on desktop and tablet the rail stays")
	expect(not MixLineDisc.phoneHides(true, nil, name), "no panel open")
	expect(not MixLineDisc.phoneHides(true, "Moon", name), "another panel open")
end)

test(
	"cards: only the call-up's TAKE THE DECKS and the player's own turn end (every other event is the ring)",
	function()
		local now = 1000
		local mine = blankMine(LineState.CalledUp)
		mine.calledEndsAt = now + LineCfg.CallUpSeconds
		local cards = MixLineDisc.cards(mine, nil, nil, now)
		expect(#cards == 1 and cards[1] == Card.CallUp, "the call-up shows its card")
		expect(
			#MixLineDisc.cards(mine, nil, nil, now + LineCfg.CallUpSeconds) == 0,
			"an expired call-up keeps its card"
		)
		local stranger = blankMine(nil)
		stranger.invite, stranger.inviteEndsAt = "MINA", now + MixConfig.B2b.InviteSeconds
		stranger.notice = MixNames.Words.LeftLine
		expect(#MixLineDisc.cards(stranger, nil, nil, now) == 0, "an invite or a notice showed a card")
		local result = MixLineDisc.cards(stranger, Outcome.Forfeit, now + 5, now)
		expect(#result == 1 and result[1] == Card.TurnEnd, "the player's own skipped turn shows its card")
		expect(#MixLineDisc.cards(stranger, Outcome.Forfeit, now, now) == 0, "an expired turn result keeps its card")
		local set = blankMine(nil)
		set.setWord, set.setWordEndsAt = MixNames.Words.GoodSet, now + 5
		local setCards = MixLineDisc.cards(set, nil, nil, now)
		expect(#setCards == 1 and setCards[1] == Card.TurnEnd, "a set word shows the turn-end card")
	end
)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
