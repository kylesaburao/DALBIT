--!strict
-- MixLineApply: applies the Events MixLineRules returns to the seams (the decks, the shift book, the profile counter and the Goals
-- and crowd buses). Thin: every decision is the rules' and every name and number is MixLineNames', MixNames' or MixConfig's.
-- Requires the rules, the judge (setWord), MixLineView (the SetCard type) and MixLineTypes. State lives in the Ctx MixLine passes in;
-- who holds a seat, where they stand and whether they earn is the Line's seat record (MixLineRules.seatOf), which this module feeds
-- (seated when the shift book takes a seat, placed when a player is stood somewhere, closing and closed around the book's close)
-- and reads, with no copy of its own.
--   MixLineApply.run(ctx, events, now)      applies the events in order, then each follow-up they cause (a refused seat rolls the
--       player back out of the turn; a take the decks refuse unseats them and calls them again at the head of the line), then settles
--       the house hold: once MixHallRelease.due, the hall is released at the held deck's end (decks:release), then stamps `now`
--       (and when its news lapses) as the DJ LINE disc's mark of each player the events mark (MixLineDisc.marks)
--   MixLineApply.rated(ctx, deckId, rating, owners)   a rated blend: it joins the turn's ratings, pays a JOB to each owner
--       who may (the line is the only payer: at most Turn.Songs a turn) and tells the crowd on CLEAN or SMOOTH
-- Who owns each deck and who is locked is not an event's: MixLine applies MixLineRules.decksOf after every run (MixDecks' apply).
-- What each event does to the decks and the shift book (docs/detail-notes/61/dj-workflow.md sections 1 and 4):
--   TookDecks      seat the player (the first DJ retires the NPC DJ unless deps.retiresNpc is false, an incoming DJ books beside
--                  it; with retiresNpc false every seat is booked apart, so it never takes over the NPC's name; a refused seat
--                  rolls them back),
--                  give the decks over (refused: unseated and called again at the head of the line, MixLineRules.untake), and
--                  stand the player at DJ_SPOT (deps.place, MixLineSpot.Side.Spot). On a
--                  handover the outgoing DJ steps to the booth's rear first (Side.Rear) and an outgoing guest to the rear on the
--                  side of the deck the held-deck rule does not pick then (decks:airDeck: Side.RearLeft for deck A, RearRight for
--                  deck B), so nobody shares the spot
--   HandoverCancelled   a pair a handover sent to the rear goes back (deps.place: the DJ to Side.Spot, the guest to their deck's side)
--   GuestJoined    seat the guest beside the host; the guest is dealt the deck the held-deck rule does not pick (decks:airDeck: the
--                  louder deck; with none, A when it plays, else B; MixLineRules.dealGuest) and stands beside DJ_SPOT on that deck's
--                  side (deps.place: deck A Left, deck B Right)
--   GuestLeft      the guest is unseated as Left
--   HostLeft       the host is unseated with the event's outcome and, still in the server (not gone), gets the turn-end card
--                  reading LEFT EARLY (its pay as TurnEnd's)
--   IncomingLeft   the incoming DJ is unseated as Left; the turn's DJ (and guest) go back from the rear as on HandoverCancelled;
--                  with no turn the house holds the decks
--   TurnPending    reserve grades and JOB pay for the outgoing pair until the vote decides their SHIFT
--   TurnEnd        each of the turn's players gets the turn-end card (MixLineView.SetCard, for MixLineConfig.SetWord.Seconds
--                  from the turn's end): a Completed turn's set word and its grades, SKIPPED for a Forfeit, LEFT EARLY for a Left
--                  or Short; the SHIFT pay (deps.pay.shift, the player's multiplier applied) when a Completed turn pays the
--                  player SHIFT, and the sum of deps.pay.job for each JOB the shift book paid (each rounded as the profile
--                  credits it); each is shown their turn's Outcome name (the DJ LINE panel's TurnResult) for the same time. A B2B guest
--                  who left the decks before the end is no turn player: no card. A Completed
--                  turn with a GOOD or GREAT SET bumps the stat and fires the Goals bus for each paid player; the turn's players are unseated with the outcome (Short is a Left: it pays no SHIFT); a rollover renews each player's shift through
--                  hooks.renew (absent or refused: the player is unseated and seated again); with no next DJ the house takes the decks back
--   SongCounted    a house fill is a ROUGH song in the turn's ratings
--   VotePassed, VoteFailed (too few yes)   the strip's result words for MixConfig.Vote.ResultSeconds
--   Missed         the player's notice MISSED, BACK OF DJ LINE for MixLineConfig.Notice.Seconds
--   Dropped        for a second miss or out of the hall, the player's notice LEFT THE DJ LINE for MixLineConfig.Notice.Seconds
--   Refused        a warning with the player and the reason, once per reason; and the player's notice, through the one table
--                  NOTICE (a MixLineNames.Refusal to its MixNames word, brief 86 items 6.2, 7.3 and 7.6): Barred REMOVED BY VOTE,
--                  TRY LATER; AlreadyQueued ALREADY IN THE LINE; NotCalled NOT YOUR TURN YET; Busy DECKS BUSY, TRY AGAIN;
--                  Handover HANDOVER UNDER WAY; Blocked CAN'T PAIR WITH THEM NOW; NoInvite INVITE
--                  EXPIRED; Expired CAN'T TAKE THE DECKS; OtherVenue LEAVE THE DECKS FIRST. Every other reason is silent (the panel
--                  shows it, or no press reaches it). A refusal about another player (the event's other set: MixLineData.refuse's
--                  about, a B2B invite the guest can't take) tells the host in the same table's about words (item 7.8): NotInHall
--                  THEY'RE NOT AT THE BOOTH, Busy THEY'RE BUSY, Barred THEY CAN'T DJ NOW; any other reason about a guest is silent
--   A seat the shift book refuses gives the player the notice CAN'T TAKE THE DECKS; a take the decks refuse gives DECKS BUSY, TRY AGAIN.
--   Every notice shows for MixLineConfig.Notice.Seconds, through MixLineApply.notify.
--   MixLineApply.noticeWord(reason, about) -> string?   the notice word for a refusal reason (about: the event's other is set), nil when silent
--   MixLineApply.notify(ctx, id, word, now)   the player's notice `word` (a MixNames word) for MixLineConfig.Notice.Seconds; the player
--       stays in the view that long
-- ModuleScript at ServerScriptService.DalbitMix.MixLineApply. Tested through tests/mix_line.luau, tests/mix_line_place.luau and
-- tests/mix_line_rear.luau.
local MixConfig = require("../../ReplicatedStorage/DalbitMix/MixConfig")
local MixHallRelease = require("../../ReplicatedStorage/DalbitMix/MixHallRelease")
local MixJudge = require("../../ReplicatedStorage/DalbitMix/MixJudge")
local MixLineConfig = require("../../ReplicatedStorage/DalbitMix/MixLineConfig")
local MixLineDisc = require("../../ReplicatedStorage/DalbitMix/MixLineDisc")
local MixLineNames = require("../../ReplicatedStorage/DalbitMix/MixLineNames")
local MixLineRules = require("../../ReplicatedStorage/DalbitMix/MixLineRules")
local MixLineSpot = require("../../ReplicatedStorage/DalbitMix/MixLineSpot")
local MixLineView = require("../../ReplicatedStorage/DalbitMix/MixLineView")
local MixNames = require("../../ReplicatedStorage/DalbitMix/MixNames")
local Bookings = require("./MixLineBookings")
local MixLineTypes = require("./MixLineTypes")

type Ctx = MixLineTypes.Ctx
type Event = MixLineRules.Event

local Kind, Outcome, Reason = MixLineRules.Kind, MixLineRules.Outcome, MixLineRules.Reason
local Refusal = MixLineNames.Refusal
local Rating, SetWord, Words = MixNames.Rating, MixNames.SetWord, MixNames.Words
local Songs = MixConfig.Turn.Songs
local Side = MixLineSpot.Side
-- the slots a handover sends the outgoing pair to (stepBack), which a called-off handover brings them back from (stepForward)
local REAR: { MixLineSpot.SideName } =
	table.freeze({ Side.Rear, Side.RearLeft, Side.RearRight } :: { MixLineSpot.SideName })
-- a back to back guest stands on their deck's side of the DJ: deck A on the DJ's left, deck B on the right
type SideOf = { [string]: MixLineSpot.SideName }
local GUEST_SIDE: SideOf = table.freeze({ [MixNames.Deck.A] = Side.Left, [MixNames.Deck.B] = Side.Right } :: SideOf)
-- at a handover an outgoing guest steps back on the side of the deck not on air (decks:airDeck)
local GUEST_REAR: SideOf =
	table.freeze({ [MixNames.Deck.A] = Side.RearLeft, [MixNames.Deck.B] = Side.RearRight } :: SideOf)
local MODULE = "DalbitMix.MixLineApply: "

local MixLineApply = {}

local function turnPair(event: Event): { number }
	local pair: { number } = {}
	if event.id ~= nil then
		table.insert(pair, event.id)
	end
	if event.other ~= nil then
		table.insert(pair, event.other)
	end
	return pair
end

-- the shift outcome of a turn's end: Short is no completed turn, so it is a plain Left
local function shiftOutcome(ctx: Ctx, outcome: string?): string
	local o = ctx.deps.outcomes
	if outcome == Outcome.Completed then
		return o.Completed
	elseif outcome == Outcome.Forfeit then
		return o.Forfeit
	end
	return o.Left
end

-- Default pay requires both a paid booking and current access. Candidate payments use the booking authority.
local function earns(ctx: Ctx, id: number): boolean
	return MixLineRules.seatOf(ctx.line, id).earns and (ctx.candidate ~= nil or ctx.deps.hooks.may(id))
end

-- Offline rigs can omit the GUID mint. Each rig owns its sequence.
local function startBooking(ctx: Ctx, id: number, slot: MixLineSpot.SideName?)
	MixLineRules.seated(ctx.line, id, ctx.deps.hooks.may(id))
	if slot ~= nil then
		MixLineRules.placed(ctx.line, id, slot)
	end
	local generate = ctx.deps.mint
	ctx.serial += 1
	ctx.line.seats[id].token = if generate ~= nil then generate() else tostring(ctx.serial)
end

-- the shift book takes the player's seat; false (warned) when it refuses
local function seatIn(ctx: Ctx, id: number, retireNpc: boolean, guest: boolean?): boolean
	local book = ctx.candidate
	if book ~= nil then
		local token, paid = book.seat(id, ctx.deps.chipId, retireNpc, ctx.deps.retiresNpc == false, guest == true)
		if token == nil then
			ctx.deps.say("seat", MODULE .. "booking refused for " .. ctx.deps.nameOf(id))
			return false
		end
		local host = MixLineRules.djOf(ctx.line)
		local partner = if guest == true and host ~= nil then Bookings.score(ctx, host) else nil
		Bookings.admit(ctx, id, token, paid, partner)
		return true
	end
	local ok, seated = pcall(ctx.deps.hooks.seat, id, ctx.deps.chipId, retireNpc, ctx.deps.retiresNpc == false)
	if not ok or seated ~= true then
		ctx.deps.say(
			"seat",
			MODULE .. "the shift book refused the seat of " .. ctx.deps.nameOf(id) .. ", so they leave the turn"
		)
		return false
	end
	startBooking(ctx, id, nil)
	return true
end

-- a Seated player's shift closes with the outcome; the seat is Ending while the shift book closes it (its stopped callback, which
-- comes back as a seat end, changes nothing then), then Off. A player with no Seated seat has nothing to close.
local function unseat(ctx: Ctx, id: number, outcome: string)
	if not MixLineRules.closing(ctx.line, id) then
		return
	end
	local ok = pcall(ctx.deps.hooks.unseat, id, ctx.deps.lineWord, outcome)
	MixLineRules.closed(ctx.line, id)
	if not ok then
		ctx.deps.say("unseat", MODULE .. "the shift book failed to end the shift of " .. ctx.deps.nameOf(id))
	end
end

function MixLineApply.notify(ctx: Ctx, id: number, word: string, now: number)
	local endsAt = now + MixLineConfig.Notice.Seconds
	ctx.notices[id] = { word = word, endsAt = endsAt }
	ctx.kept[id] = endsAt
end
local notify = MixLineApply.notify

-- the one map of a refusal to the player's notice: `own` when the refusal describes the presser's own press, `about` when it
-- is about another player (a B2B invite the guest can't take, the event's other set); a missing side is silent
type Notice = { own: string?, about: string? }
local NOTICE: { [string]: Notice } = {
	[Refusal.Barred] = { own = Words.RemovedByVote, about = Words.TheyCantDj },
	[Refusal.AlreadyQueued] = { own = Words.AlreadyInLine },
	[Refusal.NotCalled] = { own = Words.NotYourTurn },
	[Refusal.Busy] = { own = Words.DecksBusy, about = Words.TheyreBusy },
	[Refusal.NotInHall] = { about = Words.NotAtBooth },
	[Refusal.Handover] = { own = Words.HandoverUnderWay },
	[Refusal.Blocked] = { own = Words.CantPair },
	[Refusal.NoInvite] = { own = Words.InviteExpired },
	[Refusal.Expired] = { own = Words.CantTakeDecks },
	[Refusal.OtherVenue] = { own = Words.LeaveDecksFirst },
}
table.freeze(NOTICE)

function MixLineApply.noticeWord(reason: string?, about: boolean): string?
	local notice = if reason ~= nil then NOTICE[reason] else nil
	if notice == nil then
		return nil
	end
	return if about then notice.about else notice.own
end
local noticeWord = MixLineApply.noticeWord

-- a player whose seat was refused leaves the turn again; the events that causes join the ones still to apply
local function rollBack(ctx: Ctx, id: number, now: number, more: { Event })
	notify(ctx, id, Words.CantTakeDecks, now)
	for _, event in MixLineRules.leaveDecks(ctx.line, id, now) do
		table.insert(more, event)
	end
end

-- a take the decks refused (nothing of the hall list plays to hand over): the player is unseated and called again at the head of
-- the line, so a later take can hand the hall over
local function untake(ctx: Ctx, id: number, now: number, more: { Event })
	notify(ctx, id, Words.DecksBusy, now)
	ctx.deps.say(
		"untake",
		MODULE
			.. "the decks refused the take of "
			.. ctx.deps.nameOf(id)
			.. ", so they are called again at the head of the line"
	)
	if ctx.candidate ~= nil then
		Bookings.close(ctx, {
			kind = Kind.IncomingLeft,
			closes = {
				{
					id = id,
					token = (assert(ctx.line.seats[id].token, "MixLine: missing seat token")),
					pending = false,
					release = false,
				},
			},
		}, now, more)
	else
		unseat(ctx, id, ctx.deps.outcomes.Left)
	end
	for _, event in MixLineRules.untake(ctx.line, id, now) do
		table.insert(more, event)
	end
end

-- stands a player who took the decks, joined back to back or steps back at a handover: their seat records the slot, and deps.place
-- (absent in offline rigs) stands them there
local function place(ctx: Ctx, id: number, side: MixLineSpot.SideName)
	MixLineRules.placed(ctx.line, id, side)
	local stand = ctx.deps.place
	if stand ~= nil then
		stand(id, side)
	end
end

-- the deck the held-deck rule (decks:airDeck) does not pick now: the one a joining guest is dealt, and the side an outgoing guest
-- steps back on
local function offAirDeck(ctx: Ctx): string
	return if ctx.deps.decks:airDeck() == MixNames.Deck.A then MixNames.Deck.B else MixNames.Deck.A
end

-- the outgoing DJ, and their guest if any, step off DJ_SPOT and the deck sides to the booth's rear
local function stepBack(ctx: Ctx, outgoing: number)
	place(ctx, outgoing, Side.Rear)
	local turn = ctx.line.turn
	if turn ~= nil and turn.dj == outgoing and turn.guest ~= nil then
		place(ctx, turn.guest, GUEST_REAR[offAirDeck(ctx)])
	end
end

-- whether the player's seat stands at the booth's rear
local function atRear(ctx: Ctx, id: number): boolean
	local slot = MixLineRules.seatOf(ctx.line, id).slot
	return slot ~= nil and table.find(REAR, slot) ~= nil
end

-- a handover called off: the turn's DJ and guest, still on, go back from the rear to DJ_SPOT and the side of the deck the guest
-- was dealt (MixLineRules.guestDeck); a player never sent to the rear stays where they are
local function stepForward(ctx: Ctx, dj: number, guest: number?)
	if atRear(ctx, dj) then
		place(ctx, dj, Side.Spot)
	end
	local deck = MixLineRules.guestDeck(ctx.line)
	if guest ~= nil and deck ~= nil and atRear(ctx, guest) then
		place(ctx, guest, GUEST_SIDE[deck])
	end
end

local function onTookDecks(ctx: Ctx, event: Event, now: number, more: { Event })
	local id = event.id :: number
	local outgoing = event.other
	if not seatIn(ctx, id, outgoing == nil and ctx.deps.retiresNpc ~= false) then
		rollBack(ctx, id, now, more)
		return
	end
	if outgoing ~= nil and ctx.candidate == nil then
		local token = assert(ctx.line.seats[id].token, "MixLine: missing incoming token")
		ctx.scores[token] = Bookings.newScore()
	end
	if not ctx.deps.decks:take(id) then
		if ctx.candidate == nil then
			table.clear(ctx.scores)
		end
		untake(ctx, id, now, more)
		return
	end
	if outgoing ~= nil then
		stepBack(ctx, outgoing)
	end
	ctx.houseHeld = false
	place(ctx, id, Side.Spot)
end

local function onGuestJoined(ctx: Ctx, event: Event, now: number, more: { Event })
	local guest = event.id :: number
	if not seatIn(ctx, guest, false, true) then
		rollBack(ctx, guest, now, more)
		return
	end
	local deck = offAirDeck(ctx)
	MixLineRules.dealGuest(ctx.line, guest, deck)
	place(ctx, guest, GUEST_SIDE[deck])
end

-- a turn's card for one of its players: a Completed turn's set word and grades, SKIPPED for a Forfeit, LEFT EARLY otherwise;
-- SHIFT only when a Completed turn pays the player, and the MOON of the JOBs the shift book paid
local function setCard(
	ctx: Ctx,
	score: MixLineTypes.Score,
	id: number,
	outcome: string?,
	word: string?,
	now: number
): MixLineView.SetCard
	local completed = outcome == Outcome.Completed
	local headline = if word ~= nil then word elseif outcome == Outcome.Forfeit then Words.Skipped else Words.LeftEarly
	local paid = score.jobsMoon[id]
	return {
		word = headline,
		endsAt = now + MixLineConfig.SetWord.Seconds,
		outcome = if outcome ~= nil then outcome else Outcome.Left,
		grades = if completed and #score.ratings > 0 then table.concat(score.ratings, Words.GradeSeparator) else nil,
		shift = if completed and earns(ctx, id) then ctx.deps.pay.shift(id) else 0,
		jobs = if paid ~= nil then paid else 0,
	}
end

local function onGuestLeft(ctx: Ctx, event: Event)
	unseat(ctx, event.id :: number, shiftOutcome(ctx, event.outcome))
end

local function scoreOf(ctx: Ctx, event: Event): MixLineTypes.Score
	return if event.deferred == true
		then assert(ctx.pending, "MixLineApply: missing outgoing set")
		else { ratings = ctx.ratings, jobsMoon = ctx.jobsMoon }
end

local function onHostLeft(ctx: Ctx, event: Event, now: number)
	local id = event.id :: number
	local outcome = shiftOutcome(ctx, event.outcome)
	if event.gone ~= true then
		ctx.sets[id] = setCard(ctx, scoreOf(ctx, event), id, outcome, nil, now)
	end
	unseat(ctx, id, outcome)
end

-- the turn's DJ (and guest) come back from the rear; with no turn left the house holds the decks
local function onIncomingLeft(ctx: Ctx, event: Event)
	if ctx.candidate == nil then
		table.clear(ctx.scores)
		unseat(ctx, event.id :: number, ctx.deps.outcomes.Left)
	end
	local turn = ctx.line.turn
	if turn == nil then
		ctx.deps.say("incomingleft", MODULE .. "an incoming DJ left with no turn on, so the house holds the decks")
		ctx.deps.decks:fadeToHouse()
		ctx.houseHeld = true
		return
	end
	stepForward(ctx, turn.dj, turn.guest)
end

local function sourceOf(ctx: Ctx, id: number, now: number): MixLineTypes.Source
	return table.freeze({ token = assert(ctx.line.seats[id].token, "MixLine: missing seat token"), at = now })
end

local function payGoodSet(ctx: Ctx, id: number, word: string, now: number, score: MixLineTypes.Score)
	if not earns(ctx, id) then
		return
	end
	local source = if score.sources ~= nil then score.sources[id] else sourceOf(ctx, id, now)
	local ok, counted = pcall(ctx.deps.bump, id, MixLineNames.Stat.GreatSets, source)
	if not ok or counted ~= true then
		ctx.deps.say("bump", MODULE .. "a " .. word .. " was not counted for " .. ctx.deps.nameOf(id))
	end
	ctx.deps.setRated(id, word, source)
end

-- A rollover starts a fresh booking at the same slot.
local function reseat(ctx: Ctx, id: number, was: MixLineRules.Seat, now: number, more: { Event })
	if not seatIn(ctx, id, false) then
		rollBack(ctx, id, now, more)
		return
	end
	local slot: MixLineSpot.SideName? = was.slot
	if slot ~= nil then
		MixLineRules.placed(ctx.line, id, slot)
	end
end

-- a rollover's shift closes as Completed and opens again on the same chip through hooks.renew; true when it did
local function renewShift(ctx: Ctx, id: number): boolean
	local renew = ctx.deps.hooks.renew
	if renew == nil then
		ctx.deps.say("renew", MODULE .. "DeckHooks.renew is not there yet, so a rollover unseats and seats again")
		return false
	end
	local ok, renewed = pcall(renew, id)
	if not ok or renewed ~= true then
		ctx.deps.say("renewed", MODULE .. "the shift book refused to renew the shift of " .. ctx.deps.nameOf(id))
		return false
	end
	return true
end

local function holdIfEmpty(ctx: Ctx)
	if MixLineRules.djOf(ctx.line) == nil then
		ctx.deps.decks:fadeToHouse()
		ctx.houseHeld = true
	end
end

local function resetSet(ctx: Ctx)
	-- Default handover switches the active set only after capturing the outgoing
	-- results. The incoming booking may have earned a JOB before the switch.
	local dj = MixLineRules.djOf(ctx.line)
	local seat = if dj ~= nil then ctx.line.seats[dj] else nil
	local incoming = if seat ~= nil and seat.token ~= nil then ctx.scores[seat.token] else nil
	local score = if incoming ~= nil then incoming else Bookings.newScore()
	ctx.ratings, ctx.jobs, ctx.jobsMoon, ctx.played = score.ratings, score.jobs, score.jobsMoon, {}
	table.clear(ctx.scores)
end

local function onTurnEnd(ctx: Ctx, event: Event, now: number, more: { Event })
	local members = turnPair(event)
	local score = scoreOf(ctx, event)
	local word = if event.outcome == Outcome.Completed then MixJudge.setWord(score.ratings) else nil
	local was: { [number]: MixLineRules.Seat } = {}
	local renewed: { [number]: boolean } = {}
	for _, id in members do
		was[id] = MixLineRules.seatOf(ctx.line, id)
		if event.outcome ~= nil then
			ctx.results[id] = { word = event.outcome, endsAt = now + MixLineConfig.SetWord.Seconds }
		end
		ctx.sets[id] = setCard(ctx, score, id, event.outcome, word, now)
		if word == SetWord.GreatSet or word == SetWord.GoodSet then
			payGoodSet(ctx, id, word, now, score)
		end
		local seated = was[id].phase == MixLineRules.SeatPhase.Seated
		if event.carryOn == true and event.outcome == Outcome.Completed and seated then
			renewed[id] = renewShift(ctx, id)
			if renewed[id] then
				startBooking(ctx, id, was[id].slot)
			end
		end
		if renewed[id] ~= true then
			unseat(ctx, id, shiftOutcome(ctx, event.outcome))
		end
	end
	if event.deferred == true then
		ctx.pending = nil
		return
	end
	resetSet(ctx)
	if event.carryOn == true then
		for _, id in members do
			if renewed[id] ~= true then
				reseat(ctx, id, was[id], now, more)
			end
		end
		return
	end
	holdIfEmpty(ctx)
end

-- nobody is called any more: a pair the handover sent to the rear comes back
local function onHandoverCancelled(ctx: Ctx)
	local turn = ctx.line.turn
	if turn ~= nil then
		stepForward(ctx, turn.dj, turn.guest)
	end
end

local function onVote(ctx: Ctx, event: Event, now: number)
	local word = nil
	if event.kind == Kind.VotePassed then
		word = Words.DjSkipped
	elseif event.reason == Reason.TooFew then
		word = Words.VoteFailed
	end
	if word ~= nil then
		ctx.result = { word = word, endsAt = now + MixConfig.Vote.ResultSeconds }
	end
end

-- a miss or a drop the player did not choose: their notice says so
local function onLineNotice(ctx: Ctx, event: Event, now: number)
	local id = event.id
	local word: string? = nil
	if event.kind == Kind.Missed then
		word = Words.Missed
	elseif event.reason == Reason.Missed or event.reason == Reason.OutOfHall then
		word = Words.LeftLine
	end
	if id ~= nil and word ~= nil then
		notify(ctx, id, word, now)
	end
end

local function onRefused(ctx: Ctx, event: Event, now: number)
	local word = noticeWord(event.reason, event.other ~= nil)
	if event.id ~= nil and event.id ~= 0 and word ~= nil then
		notify(ctx, event.id, word, now)
	end
	local who = if event.id ~= nil and event.id ~= 0 then ctx.deps.nameOf(event.id) else ""
	ctx.deps.say(
		"refused:" .. tostring(event.reason),
		MODULE
			.. "a line request"
			.. (if who ~= "" then " of " .. who else "")
			.. " was refused: "
			.. tostring(event.reason)
	)
end

local function handle(ctx: Ctx, event: Event, now: number, more: { Event })
	local kind = event.kind
	if event.closes ~= nil then
		Bookings.close(ctx, event, now, more)
		if ctx.shutdown then
			return
		end
		if kind == Kind.TurnEnd then
			ctx.played = {}
			holdIfEmpty(ctx)
		elseif kind == Kind.IncomingLeft then
			onIncomingLeft(ctx, event)
		end
	elseif kind == Kind.TookDecks then
		onTookDecks(ctx, event, now, more)
	elseif kind == Kind.GuestJoined then
		onGuestJoined(ctx, event, now, more)
	elseif kind == Kind.GuestLeft then
		onGuestLeft(ctx, event)
	elseif kind == Kind.HostLeft then
		onHostLeft(ctx, event, now)
	elseif kind == Kind.IncomingLeft then
		onIncomingLeft(ctx, event)
	elseif kind == Kind.HandoverCancelled then
		onHandoverCancelled(ctx)
	elseif kind == Kind.TurnPending then
		local sources: { [number]: MixLineTypes.Source } = {}
		for _, id in turnPair(event) do
			-- Capture paid bookings even when access temporarily lapses before the verdict.
			if MixLineRules.seatOf(ctx.line, id).earns then
				sources[id] = sourceOf(ctx, id, now)
			end
		end
		ctx.pending = { ratings = ctx.ratings, jobsMoon = ctx.jobsMoon, sources = sources }
		resetSet(ctx)
		holdIfEmpty(ctx)
	elseif kind == Kind.TurnEnd then
		onTurnEnd(ctx, event, now, more)
	elseif kind == Kind.SongCounted then
		if event.rough == true then
			local id = event.id
			if ctx.candidate == nil or (id ~= nil and ctx.line.seats[id] ~= nil) then
				table.insert(Bookings.score(ctx, id :: number).ratings, Rating.Rough)
			end
		end
	elseif kind == Kind.VotePassed or kind == Kind.VoteFailed then
		Bookings.verdict(ctx, event, now)
		onVote(ctx, event, now)
	elseif kind == Kind.Missed or kind == Kind.Dropped then
		onLineNotice(ctx, event, now)
	elseif kind == Kind.Refused then
		onRefused(ctx, event, now)
	end
end

-- with nobody on, called, waiting or incoming, the house that holds the decks plays its held deck (decks:heldDeck) out and takes the
-- music back, and the hall is released (MixHallRelease)
local function settle(ctx: Ctx, now: number)
	if MixHallRelease.due(ctx.houseHeld, ctx.line) then
		ctx.houseHeld = false
		local held = ctx.deps.decks:heldDeck()
		local endsAt = if held ~= nil then ctx.deps.decks:endsAt(held) else nil
		if endsAt == nil then
			ctx.deps.say(
				"endsAt",
				MODULE .. "the held deck gives no track end, so the house takes the hall back at once"
			)
		end
		ctx.deps.decks:release(MixHallRelease.at(endsAt, now))
	end
end

function MixLineApply.run(ctx: Ctx, events: { Event }, now: number)
	local pending = events
	local at = 1
	while at <= #pending do
		handle(ctx, pending[at], now, pending)
		at += 1
	end
	if ctx.shutdown then
		return
	end
	settle(ctx, now)
	for _, mark in MixLineDisc.marks(ctx.line, pending) do
		ctx.marks[mark.id] = { at = now, endsAt = mark.endsAt }
	end
end

function MixLineApply.rated(ctx: Ctx, deckId: string, rating: string, owners: { number })
	local good = rating == Rating.Clean or rating == Rating.Smooth
	if rating == Rating.Clean or rating == Rating.Smooth or rating == Rating.Rough then
		table.insert(Bookings.score(ctx, owners[1]).ratings, rating :: MixNames.RatingName)
	else
		ctx.deps.say("rating", MODULE .. "deck " .. deckId .. " reported an unknown rating " .. tostring(rating))
		return
	end
	if not good then
		return
	end
	for _, id in owners do
		local score = Bookings.score(ctx, id)
		local paid = score.jobs[id] or 0
		if earns(ctx, id) and paid < Songs then
			score.jobs[id] = paid + 1
			local book = ctx.candidate
			local amount: number? = nil
			if book ~= nil then
				amount = book.job((assert(ctx.line.seats[id].token, "MixLine: missing seat token")))
			elseif ctx.deps.hooks.job(id) then
				amount = ctx.deps.pay.job(id)
			end
			if amount ~= nil then
				score.jobsMoon[id] = (score.jobsMoon[id] or 0) + amount
			end
		end
	end
	ctx.deps.crowd(rating)
end

return table.freeze(MixLineApply)
