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
-- What each event does to the decks and the shift book (docs/detail-notes/61/dj-workflow.md sections 1 and 4):
--   TookDecks      seat the player (the first DJ retires the NPC DJ unless deps.retiresNpc is false, an incoming DJ books beside
--                  it; with retiresNpc false every seat is booked apart, so it never takes over the NPC's name; a refused seat
--                  rolls them back),
--                  give the decks over (refused: unseated and called again at the head of the line, MixLineRules.untake), lock the
--                  outgoing DJ's controls on a handover, and stand the player at DJ_SPOT (deps.place, MixLineSpot.Side.Spot). On a
--                  handover the outgoing DJ steps to the booth's rear first (Side.Rear) and an outgoing guest to the rear on the
--                  side of the deck the held-deck rule does not pick then (decks:airDeck: Side.RearLeft for deck A, RearRight for
--                  deck B), so nobody shares the spot
--   HandoverBegan  the outgoing DJ's (and guest's) idle deck locks; at the turn cap their transport and loop-in lock too
--   HandoverCancelled   the turn's DJ (and guest) get the decks back with those locks lifted; a pair a handover sent to the rear
--                  goes back (deps.place: the DJ to Side.Spot, the guest to their deck's side)
--   GuestJoined    seat the guest beside the host; the guest takes the deck the held-deck rule does not pick (decks:airDeck: the
--                  louder deck; with none, A when it plays, else B) and stands beside DJ_SPOT on that deck's side (deps.place:
--                  deck A Left, deck B Right)
--   GuestLeft      the guest is unseated as Left and both decks go back to the host (an incoming DJ holding them keeps them); during
--                  a handover the host's idle-deck lock (and at the cap the cap lock) stays on
--   HostLeft       the host is unseated with the event's outcome and, still in the server (not gone), gets the turn-end card
--                  reading LEFT EARLY (its pay as TurnEnd's); the guest holds both decks (an incoming DJ holding them keeps them), locked as GuestLeft
--   IncomingLeft   the incoming DJ is unseated as Left; the turn's DJ (and guest) get the decks back unlocked and go back from the
--                  rear as on HandoverCancelled, and their idle deck locks again while the handover goes on (another player is
--                  called); with no turn the house holds the decks
--   TurnEnd        each of the turn's players gets the turn-end card (MixLineView.SetCard, for MixLineConfig.SetWord.Seconds
--                  from the turn's end): a Completed turn's set word and its grades, SKIPPED for a Forfeit, LEFT EARLY for a Left
--                  or Short; the SHIFT pay (deps.pay.shift, the player's multiplier applied) when a Completed turn pays the
--                  player SHIFT, and the sum of deps.pay.job for each JOB the shift book paid (each rounded as the profile
--                  credits it); each is shown their turn's Outcome name (the DJ LINE panel's TurnResult) for the same time. A B2B guest
--                  who left the decks before the end is no turn player: no card. A Completed
--                  turn with a GOOD or GREAT SET bumps the stat and fires the Goals bus for each paid player; the turn's players are unseated with the outcome (Short is a Left: it pays no SHIFT); a rollover renews each player's shift through
--                  hooks.renew (absent or refused: the player is unseated and seated again), a handover gives the decks to the next DJ, otherwise the house takes the decks back
--   SongCounted    a house fill is a ROUGH song in the turn's ratings
--   VotePassed, VoteFailed (too few yes)   the strip's result words for MixConfig.Vote.ResultSeconds
--   Missed         the player's notice MISSED, BACK OF DJ LINE for MixLineConfig.Notice.Seconds
--   Dropped        for a second miss or out of the hall, the player's notice LEFT THE DJ LINE for MixLineConfig.Notice.Seconds
--   Refused        a warning with the player and the reason, once per reason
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
local MixLineTypes = require("./MixLineTypes")

type Ctx = MixLineTypes.Ctx
type Event = MixLineRules.Event

local Kind, Outcome, Reason = MixLineRules.Kind, MixLineRules.Outcome, MixLineRules.Reason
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

-- whether the player's seat earns (the seat record's; false with no seat)
local function earns(ctx: Ctx, id: number): boolean
	return MixLineRules.seatOf(ctx.line, id).earns
end

-- the shift book takes the player's seat, earning `earning`; false (warned) when it refuses
local function seatIn(ctx: Ctx, id: number, retireNpc: boolean, earning: boolean): boolean
	local ok, seated = pcall(ctx.deps.hooks.seat, id, ctx.deps.chipId, retireNpc, ctx.deps.retiresNpc == false)
	if not ok or seated ~= true then
		ctx.deps.say(
			"seat",
			MODULE .. "the shift book refused the seat of " .. ctx.deps.nameOf(id) .. ", so they leave the turn"
		)
		return false
	end
	MixLineRules.seated(ctx.line, id, earning)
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

-- a player whose seat was refused leaves the turn again; the events that causes join the ones still to apply
local function rollBack(ctx: Ctx, id: number, now: number, more: { Event })
	for _, event in MixLineRules.leaveDecks(ctx.line, id, now) do
		table.insert(more, event)
	end
end

-- a take the decks refused (nothing of the hall list plays to hand over): the player is unseated and called again at the head of
-- the line, so a later take can hand the hall over
local function untake(ctx: Ctx, id: number, now: number, more: { Event })
	ctx.deps.say(
		"untake",
		MODULE
			.. "the decks refused the take of "
			.. ctx.deps.nameOf(id)
			.. ", so they are called again at the head of the line"
	)
	unseat(ctx, id, ctx.deps.outcomes.Left)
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

-- the deck a back to back guest holds: the one the held-deck rule (decks:airDeck) does not pick
local function guestDeck(ctx: Ctx): string
	return if ctx.deps.decks:airDeck() == MixNames.Deck.A then MixNames.Deck.B else MixNames.Deck.A
end

-- the outgoing DJ, and their guest if any, step off DJ_SPOT and the deck sides to the booth's rear
local function stepBack(ctx: Ctx, outgoing: number)
	place(ctx, outgoing, Side.Rear)
	local turn = ctx.line.turn
	if turn ~= nil and turn.dj == outgoing and turn.guest ~= nil then
		place(ctx, turn.guest, GUEST_REAR[guestDeck(ctx)])
	end
end

-- whether the player's seat stands at the booth's rear
local function atRear(ctx: Ctx, id: number): boolean
	local slot = MixLineRules.seatOf(ctx.line, id).slot
	return slot ~= nil and table.find(REAR, slot) ~= nil
end

-- a handover called off: the turn's DJ and guest, still on, go back from the rear to DJ_SPOT and the guest's deck side (after
-- ownPair, so the guest's deck is the one they hold); a player never sent to the rear stays where they are
local function stepForward(ctx: Ctx, dj: number, guest: number?)
	if atRear(ctx, dj) then
		place(ctx, dj, Side.Spot)
	end
	if guest ~= nil and atRear(ctx, guest) then
		place(ctx, guest, GUEST_SIDE[guestDeck(ctx)])
	end
end

local function onTookDecks(ctx: Ctx, event: Event, now: number, more: { Event })
	local id = event.id :: number
	local outgoing = event.other
	if not seatIn(ctx, id, outgoing == nil and ctx.deps.retiresNpc ~= false, ctx.deps.hooks.may(id)) then
		rollBack(ctx, id, now, more)
		return
	end
	if not ctx.deps.decks:take(id) then
		untake(ctx, id, now, more)
		return
	end
	if outgoing ~= nil then
		ctx.deps.decks:lockHandover(outgoing)
		stepBack(ctx, outgoing)
	end
	ctx.houseHeld = false
	place(ctx, id, Side.Spot)
end

-- the host and a guest hold the decks: the host keeps the deck the held-deck rule picks (decks:airDeck) and the guest takes
-- the other; with no guest the host holds both
local function ownPair(ctx: Ctx, host: number, guest: number?)
	if guest == nil then
		ctx.deps.decks:setOwners(host, host)
	elseif ctx.deps.decks:airDeck() == MixNames.Deck.A then
		ctx.deps.decks:setOwners(host, guest)
	else
		ctx.deps.decks:setOwners(guest, host)
	end
end

local function onGuestJoined(ctx: Ctx, event: Event, now: number, more: { Event })
	local guest, host = event.id :: number, event.other :: number
	-- a guest earns only when they may DJ (the invite's may) and the role lock agrees
	if not seatIn(ctx, guest, false, event.may == true and ctx.deps.hooks.may(guest)) then
		rollBack(ctx, guest, now, more)
		return
	end
	local deck = guestDeck(ctx)
	ownPair(ctx, host, guest)
	place(ctx, guest, GUEST_SIDE[deck])
end

-- the outgoing DJ's (and guest's) idle deck locks for the handover, and at the turn cap their transport and loop-in too
local function lockOutgoing(ctx: Ctx, dj: number, guest: number?, now: number)
	local turn = ctx.line.turn
	local capped = turn ~= nil and now - turn.startedAt >= MixLineRules.capSeconds(ctx.line)
	local pair: { number } = { dj }
	if guest ~= nil then
		table.insert(pair, guest)
	end
	for _, id in pair do
		ctx.deps.decks:lockIdle(id)
		if capped then
			ctx.deps.decks:capLock(id)
		end
	end
end

-- a turn's card for one of its players: a Completed turn's set word and grades, SKIPPED for a Forfeit, LEFT EARLY otherwise;
-- SHIFT only when a Completed turn pays the player, and the MOON of the JOBs the shift book paid
local function setCard(ctx: Ctx, id: number, outcome: string?, word: string?, now: number): MixLineView.SetCard
	local completed = outcome == Outcome.Completed
	local headline = if word ~= nil then word elseif outcome == Outcome.Forfeit then Words.Skipped else Words.LeftEarly
	local paid = ctx.jobsMoon[id]
	return {
		word = headline,
		endsAt = now + MixLineConfig.SetWord.Seconds,
		outcome = if outcome ~= nil then outcome else Outcome.Left,
		grades = if completed and #ctx.ratings > 0 then table.concat(ctx.ratings, Words.GradeSeparator) else nil,
		shift = if completed and earns(ctx, id) then ctx.deps.pay.shift(id) else 0,
		jobs = if paid ~= nil then paid else 0,
	}
end

-- the one of a pair who stays holds both decks, still locked while the handover goes on
local function keepPair(ctx: Ctx, stays: number, now: number)
	ctx.deps.decks:setOwners(stays, stays)
	local turn = ctx.line.turn
	if turn ~= nil and turn.handover then
		lockOutgoing(ctx, stays, nil, now)
	end
end

-- an incoming DJ who has taken the decks keeps them while the outgoing pair leaves
local function onGuestLeft(ctx: Ctx, event: Event, now: number)
	unseat(ctx, event.id :: number, ctx.deps.outcomes.Left)
	if ctx.line.incoming == nil then
		keepPair(ctx, event.other :: number, now)
	end
end

local function onHostLeft(ctx: Ctx, event: Event, now: number)
	local id = event.id :: number
	local outcome = shiftOutcome(ctx, event.outcome)
	if event.gone ~= true then
		ctx.sets[id] = setCard(ctx, id, outcome, nil, now)
	end
	unseat(ctx, id, outcome)
	if ctx.line.incoming == nil then
		keepPair(ctx, event.other :: number, now)
	end
end

-- the turn's DJ (and guest) get the decks back unlocked; a handover still on (the next player is being called) locks their
-- idle deck again. With no turn left the house holds the decks.
local function onIncomingLeft(ctx: Ctx, event: Event, now: number)
	unseat(ctx, event.id :: number, ctx.deps.outcomes.Left)
	local turn = ctx.line.turn
	if turn == nil then
		ctx.deps.say("incomingleft", MODULE .. "an incoming DJ left with no turn on, so the house holds the decks")
		ctx.deps.decks:fadeToHouse()
		ctx.houseHeld = true
		return
	end
	ownPair(ctx, turn.dj, turn.guest)
	stepForward(ctx, turn.dj, turn.guest)
	if turn.handover then
		lockOutgoing(ctx, turn.dj, turn.guest, now)
	end
end

local function payGoodSet(ctx: Ctx, id: number, word: string)
	if not earns(ctx, id) then
		return
	end
	local ok, counted = pcall(ctx.deps.bump, id, MixLineNames.Stat.GreatSets)
	if not ok or counted ~= true then
		ctx.deps.say("bump", MODULE .. "a " .. word .. " was not counted for " .. ctx.deps.nameOf(id))
	end
	ctx.deps.setRated(id, word)
end

-- a rollover's player seated again with what their closed seat had: its earning and where they stand
local function reseat(ctx: Ctx, id: number, was: MixLineRules.Seat, now: number, more: { Event })
	if not seatIn(ctx, id, false, was.earns) then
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

local function onTurnEnd(ctx: Ctx, event: Event, now: number, more: { Event })
	local members = turnPair(event)
	local word = if event.outcome == Outcome.Completed then MixJudge.setWord(ctx.ratings) else nil
	local was: { [number]: MixLineRules.Seat } = {}
	local renewed: { [number]: boolean } = {}
	for _, id in members do
		was[id] = MixLineRules.seatOf(ctx.line, id)
		if event.outcome ~= nil then
			ctx.results[id] = { word = event.outcome, endsAt = now + MixLineConfig.SetWord.Seconds }
		end
		ctx.sets[id] = setCard(ctx, id, event.outcome, word, now)
		if word == SetWord.GreatSet or word == SetWord.GoodSet then
			payGoodSet(ctx, id, word)
		end
		local seated = was[id].phase == MixLineRules.SeatPhase.Seated
		if event.carryOn == true and event.outcome == Outcome.Completed and seated then
			renewed[id] = renewShift(ctx, id)
		end
		if renewed[id] ~= true then
			unseat(ctx, id, shiftOutcome(ctx, event.outcome))
		end
	end
	ctx.ratings, ctx.jobs, ctx.jobsMoon, ctx.played = {}, {}, {}, {}
	if event.carryOn == true then
		for _, id in members do
			if renewed[id] ~= true then
				reseat(ctx, id, was[id], now, more)
			end
		end
		return
	end
	local nextDj = MixLineRules.djOf(ctx.line)
	if nextDj ~= nil then
		ctx.deps.decks:setOwners(nextDj, nextDj)
	else
		ctx.deps.decks:fadeToHouse()
		ctx.houseHeld = true
	end
end

local function onHandoverBegan(ctx: Ctx, event: Event, now: number)
	lockOutgoing(ctx, event.id :: number, event.other, now)
end

-- nobody is called any more: the turn's DJ (and guest) hold the decks again with no handover lock
local function onHandoverCancelled(ctx: Ctx)
	local turn = ctx.line.turn
	if turn ~= nil then
		ownPair(ctx, turn.dj, turn.guest)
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
		local endsAt = now + MixLineConfig.Notice.Seconds
		ctx.notices[id] = { word = word, endsAt = endsAt }
		ctx.kept[id] = endsAt
	end
end

local function onRefused(ctx: Ctx, event: Event)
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
	if kind == Kind.TookDecks then
		onTookDecks(ctx, event, now, more)
	elseif kind == Kind.GuestJoined then
		onGuestJoined(ctx, event, now, more)
	elseif kind == Kind.GuestLeft then
		onGuestLeft(ctx, event, now)
	elseif kind == Kind.HostLeft then
		onHostLeft(ctx, event, now)
	elseif kind == Kind.IncomingLeft then
		onIncomingLeft(ctx, event, now)
	elseif kind == Kind.HandoverBegan then
		onHandoverBegan(ctx, event, now)
	elseif kind == Kind.HandoverCancelled then
		onHandoverCancelled(ctx)
	elseif kind == Kind.TurnEnd then
		onTurnEnd(ctx, event, now, more)
	elseif kind == Kind.SongCounted then
		if event.rough == true then
			table.insert(ctx.ratings, Rating.Rough)
		end
	elseif kind == Kind.VotePassed or kind == Kind.VoteFailed then
		onVote(ctx, event, now)
	elseif kind == Kind.Missed or kind == Kind.Dropped then
		onLineNotice(ctx, event, now)
	elseif kind == Kind.Refused then
		onRefused(ctx, event)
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
	settle(ctx, now)
	for _, mark in MixLineDisc.marks(ctx.line, pending) do
		ctx.marks[mark.id] = { at = now, endsAt = mark.endsAt }
	end
end

function MixLineApply.rated(ctx: Ctx, deckId: string, rating: string, owners: { number })
	local good = rating == Rating.Clean or rating == Rating.Smooth
	if rating == Rating.Clean or rating == Rating.Smooth or rating == Rating.Rough then
		table.insert(ctx.ratings, rating :: MixNames.RatingName)
	else
		ctx.deps.say("rating", MODULE .. "deck " .. deckId .. " reported an unknown rating " .. tostring(rating))
		return
	end
	if not good then
		return
	end
	for _, id in owners do
		local paid = ctx.jobs[id] or 0
		if earns(ctx, id) and paid < Songs then
			ctx.jobs[id] = paid + 1
			if ctx.deps.hooks.job(id) then
				local moon = ctx.jobsMoon[id]
				ctx.jobsMoon[id] = (if moon ~= nil then moon else 0) + ctx.deps.pay.job(id)
			end
		end
	end
	ctx.deps.crowd(rating)
end

return table.freeze(MixLineApply)
