--!strict
-- MixLine: the hall player DJ's line, turn, back to back and SKIP DJ vote on the server (docs/detail-notes/61/dj-workflow.md
-- sections 1, 2 and 4, brief 61 items 77 to 93). It owns one MixLineRules Line, applies each Event through MixLineApply to the
-- seams in its Deps (the decks, the shift book, the profile counter, the Goals and crowd buses), then applies who owns each deck and
-- who is locked as the line projects it (MixLineRules.decksOf through deps.decks:apply: the decks set what differs), and publishes
-- what the hall and each player see through deps.publish. No Roblox API: every player is a user id and every seam is passed in (Mix.server wires the
-- real ones), so tests/mix_line.luau drives it with stubs. Requires the rules, the view, MixLineApply and MixLineTypes.
--   MixLine.new(deps) -> MixLine   the line's turn cap reads deps.longestTrackSeconds (MixLineRules.setLongestTrack)
--   The player's acts (each runs the rules, applies the events and publishes; a refusal is a warning and the player's notice
--   (MixLineApply's NOTICE), never a throw):
--     join(id) (needs the DJ role through deps.hooks.may: a locked player sees UNLOCK), leaveLine(id), takeDecks(id),
--     invite(host, guest), accept(id), decline(id), voteStart(id), vote(id, approve). Leaving the decks is a seat end:
--     seatEnded(id, SeatEnd.Asked) (MixLineAct's Verb.Leave), however the player asked
--   refuse(id, reason)        a refusal decided outside the line's rules (Mix.server's one line at a time: Refusal.OtherVenue),
--                             applied as the rules' own Refused event (its warning and notice), then published
--   tenure()                the current staff target, renewed at a turn or pair change and a handoff
--   MixLine.removeAt(lines, zone, handed, tenure, bar) removes only the current target of that handed zone
--   remove(bar)               staff: REMOVE DJ (bar: and bar them)
--   seatEnded(id, why)        the one input for every way a player's seat ends (why a MixLineNames.SeatEnd: Mix.server feeds Left
--                             when the player leaves the server and ShiftEnded from DeckHooks' stopped callback, and
--                             MixLineAct feeds Asked for the player's own LEAVE): the rules
--                             decide the outcome once (MixLineRules.seatEnded), so the order two ends arrive in changes nothing;
--                             for a player gone from the server (MixLineRules.gone) their disc mark, notice and turn result go
--                             any seat end leaves the booth: after every act, seat end and tick, each player who held a seat
--                             (MixLineRules.seatOf: a phase other than Off) before it and holds none after is carried off
--                             through deps.carryOff (absent: nobody is moved), however the seat ended; a rollover that closes
--                             and opens a seat in one act keeps its player on the booth
--   pendingVote(id)           the vote still owns the player's SHIFT
--   seatOf(id)                the player's seat record (MixLineRules.Seat: phase, slot, earns), a copy
--   setInHall(id, inHall)     the one in or out of the music area event (Mix.server feeds it when the player's venue changes)
--   setAbsent(id, absent)     whether the player has no character to place (Mix.server feeds MixLineAbsence's answer every tick,
--                             before tick): an absent deck holder keeps the area's grace (MixLinePresence)
--   setClosed(closed)         the venue's pause (MixLineRules.setClosed: its rules are there), settled and published as an act;
--                             MixVenue feeds it when the venue's closed feed changes
--   tick()                    the clocks (the 30 s on air, the call-up, the vote, the invite, the area absence), the AFK stamp
--                             (each tick a deck is on air and an owner stands within MixConfig.Afk.StandRadiusStuds of DJ_SPOT,
--                             deps.hooks.busy), then publishes
--   onRated(deckId, rating, owners)   MixDecks' callback: the blend joins the turn's ratings, a CLEAN or SMOOTH pays an owner a JOB (the line is the only payer)
--   onLouder(deckId)          MixDecks' callback: a deck became the louder one (nil: none); starts the on-air clock
--   onFilled(deckId)          MixDecks' callback: the house filled silence; a ROUGH song of the turn
--   onRequest(id)             MixDecks' callback: an accepted control; the DJ's idle clock restarts
--   publish adds the turn's played track keys (the tracks that were on air, Strip.played) to the strip, and hands the DJ LINE
--                             panel's part (MixLinePanel.Published: who's next and SKIP DJ's state, each viewed player's
--                             place, ballot, role lock (deps.hooks.may), bar and turn result, every player's disc mark)
--                             beside them; a player told of a miss or a drop, or with a turn result still showing, stays in
--                             the view while it shows, so a line holder dropped out of the hall still gets LEFT THE DJ LINE
--   actionOf(id)              the MixLineNames.Action the console prompt does for this player now
--   pressed(id)               counts one handled console prompt press of the player (allowed or dropped: MixLineAct.press) and
--                             publishes it as Mine.answered, so the client always sees an answer
--   stateOf(id)               the player's MixNames.LineState name, nil for a stranger (the DJ LINE disc's presence,
--                             MixLineDisc.shown)
-- Types: MixLine (the table new returns), plus MixLineTypes' Deps, Decks and Hooks.
-- ModuleScript at ServerScriptService.DalbitMix.MixLine. Tested through tests/mix_line.luau and tests/mix_line_cap.luau.
local MixConfig = require("../../ReplicatedStorage/DalbitMix/MixConfig")
local MixLineConfig = require("../../ReplicatedStorage/DalbitMix/MixLineConfig")
local MixLineData = require("../../ReplicatedStorage/DalbitMix/MixLineData")
local MixLineNames = require("../../ReplicatedStorage/DalbitMix/MixLineNames")
local MixLinePanel = require("../../ReplicatedStorage/DalbitMix/MixLinePanel")
local MixLineRules = require("../../ReplicatedStorage/DalbitMix/MixLineRules")
local MixLineView = require("../../ReplicatedStorage/DalbitMix/MixLineView")
local MixNames = require("../../ReplicatedStorage/DalbitMix/MixNames")
local Bookings = require("./MixLineBookings")
local MixLineApply = require("./MixLineApply")
local MixLineTypes = require("./MixLineTypes")

export type Deps = MixLineTypes.Deps
export type Decks = MixLineTypes.Decks
export type Hooks = MixLineTypes.Hooks
export type MixLine = {
	join: (id: number) -> (),
	leaveLine: (id: number) -> (),
	takeDecks: (id: number) -> (),
	invite: (host: number, guest: number) -> (),
	accept: (id: number) -> (),
	decline: (id: number) -> (),
	voteStart: (id: number) -> (),
	vote: (id: number, approve: boolean) -> (),
	remove: (bar: boolean) -> (),
	tenure: () -> number?,
	refuse: (id: number, reason: string) -> (),
	seatEnded: (id: number, why: MixLineRules.SeatEnd, token: string?) -> (),
	pendingVote: (id: number) -> boolean,
	seatOf: (id: number) -> MixLineRules.Seat,
	setInHall: (id: number, inHall: boolean) -> (),
	setAbsent: (id: number, absent: boolean) -> (),
	setClosed: (closed: boolean) -> (),
	stateOf: (id: number) -> string?,
	tick: () -> (),
	shutdown: () -> (),
	onRated: (deckId: string, rating: string, owners: { number }) -> (),
	onLouder: (deckId: string?) -> (),
	onFilled: (deckId: string) -> (),
	onRequest: (id: number) -> (),
	actionOf: (id: number) -> string,
	pressed: (id: number) -> (),
}
type Event = MixLineRules.Event
type Ctx = MixLineTypes.Ctx

local MODULE = "DalbitMix.MixLine: "

local MixLine = {}

local function newCtx(deps: Deps): Ctx
	local book = deps.candidate
	local line = MixLineRules.new()
	if book ~= nil then
		assert(
			type(book.zone) == "string"
				and book.zone ~= ""
				and type(book.seat) == "function"
				and type(book.hold) == "function"
				and type(book.job) == "function"
				and type(book.busy) == "function"
				and type(book.detach) == "function"
				and type(book.resolve) == "function"
				and type(book.release) == "function"
				and type(book.active) == "function"
				and type(book.present) == "function",
			"MixLine: incomplete booking capability"
		)
		line.candidate = true
	end
	return {
		candidate = if book ~= nil then table.freeze(table.clone(book)) else nil,
		receipts = {},
		scores = {},
		serial = 0,
		line = line,
		deps = deps,
		ratings = {},
		played = {},
		jobs = {},
		jobsMoon = {},
		houseHeld = false,
		result = nil,
		notices = {},
		answered = {},
		sets = {},
		results = {},
		kept = {},
		marks = {},
	}
end

-- every player with something to see: in the hall, in the line, on a turn, holding a turn-end card until it ends (wherever
-- they are, even after they leave: the publisher skips a player who is gone), told of a miss or a drop, or shown their own
-- turn's result; an ended card or tell is dropped here
local function viewIds(ctx: Ctx, now: number): { [number]: boolean }
	local ids: { [number]: boolean } = {}
	for id, set in ctx.sets do
		if now < set.endsAt then
			ids[id] = true
		else
			ctx.sets[id] = nil
		end
	end
	local line = ctx.line
	for id, keptUntil in ctx.kept do
		if now < keptUntil then
			ids[id] = true
		else
			ctx.kept[id] = nil
		end
	end
	for id, result in ctx.results do
		if now < result.endsAt then
			ids[id] = true
		end
	end
	for id in line.hall do
		ids[id] = true
	end
	for id in line.entries do
		ids[id] = true
	end
	for _, turn in { line.turn, line.incoming } do
		if turn ~= nil then
			ids[turn.dj] = true
			if turn.guest ~= nil then
				ids[turn.guest] = true
			end
		end
	end
	return ids
end

-- the on-air deck's track joins the turn's played list the first time it is on air
local function notePlayed(ctx: Ctx)
	local deps = ctx.deps
	local louder = deps.decks:louder()
	if louder == nil or ctx.line.turn == nil then
		return
	end
	local track = deps.decks:trackOf(louder)
	if track ~= nil and not table.find(ctx.played, track) then
		table.insert(ctx.played, track)
	end
end

-- the DJ LINE panel's part of the view: who's next and SKIP DJ's state, each viewed player's place, ballot, role lock, bar and
-- turn result, and every player's disc mark
local function panelOf(ctx: Ctx, mine: { [number]: MixLineView.Mine }, now: number): MixLinePanel.Published
	local extras: { [number]: MixLinePanel.Extra } = {}
	for id in mine do
		extras[id] = MixLinePanel.extra(ctx.line, id, now, ctx.results[id], ctx.deps.hooks.may(id))
	end
	return { hall = MixLinePanel.hall(ctx.line, ctx.deps.nameOf, now), mine = extras, marks = table.clone(ctx.marks) }
end

local function publish(ctx: Ctx, now: number)
	local deps = ctx.deps
	notePlayed(ctx)
	local mine: { [number]: MixLineView.Mine } = {}
	for id in viewIds(ctx, now) do
		local view = MixLineView.mine(ctx.line, id, now, deps.nameOf)
		local notice = ctx.notices[id]
		if notice ~= nil and now < notice.endsAt then
			view.notice = notice.word
		end
		view.answered = ctx.answered[id]
		local set = ctx.sets[id]
		if set ~= nil then
			view.setWord, view.setWordEndsAt, view.setOutcome = set.word, set.endsAt, set.outcome
			view.setGrades, view.setShift, view.setJobs = set.grades, set.shift, set.jobs
		end
		mine[id] = view
	end
	local strip = MixLineView.strip(ctx.line, now, ctx.result)
	if #ctx.played > 0 then
		strip.played = table.concat(ctx.played, MixLineNames.Encoding.PlayedSeparator)
	end
	deps.publish(strip, mine, panelOf(ctx, mine, now))
end

local function stampBusy(ctx: Ctx)
	local deps = ctx.deps
	if deps.decks:louder() == nil then
		return
	end
	local owners: { number } = {}
	local dj, guest = MixLineRules.djOf(ctx.line), MixLineRules.guestOf(ctx.line)
	if dj ~= nil then
		table.insert(owners, dj)
	end
	if guest ~= nil then
		table.insert(owners, guest)
	end
	for _, id in owners do
		local distance = deps.distanceToSpot(id)
		if distance ~= nil and distance <= MixConfig.Afk.StandRadiusStuds then
			Bookings.busy(ctx, id)
		end
	end
end

function MixLine.removeAt(
	lines: { [string]: MixLine },
	zone: string,
	handed: boolean,
	tenure: number,
	bar: boolean
): boolean
	local target = lines[zone]
	if not handed or target == nil or target.tenure() ~= tenure then
		return false
	end
	target.remove(bar)
	return true
end

function MixLine.new(deps: Deps): MixLine
	local ctx = newCtx(deps)
	local line = ctx.line
	MixLineRules.setLongestTrack(line, deps.longestTrackSeconds)

	-- The turn table changes even on a same-DJ rollover. Pair changes mutate
	-- it in place, so snapshot both members as well as the handover identity.
	local serial = 0
	local turn, incoming = line.turn, line.incoming
	local priorHost: number? = nil
	local priorGuest: number? = nil
	local function tenure(): number?
		local t = line.turn
		local dj = if t ~= nil then t.dj else nil
		local partner = if t ~= nil then t.guest else nil
		if turn ~= t or incoming ~= line.incoming or priorHost ~= dj or priorGuest ~= partner then
			turn, incoming, priorHost, priorGuest = t, line.incoming, dj, partner
			serial += 1
		end
		return if t ~= nil then serial else nil
	end

	-- the players who hold a seat now, in any phase but Off
	local function seated(): { [number]: boolean }
		local ids: { [number]: boolean } = {}
		for id in line.seats do
			ids[id] = true
		end
		return ids
	end

	-- any seat end leaves the booth: each of `before` who holds no seat now is carried off
	local function carryEnded(before: { [number]: boolean })
		local carryOff = deps.carryOff
		if carryOff == nil then
			return
		end
		for id in before do
			if MixLineRules.seatOf(line, id).phase == MixLineRules.SeatPhase.Off then
				carryOff(id)
			end
		end
	end

	-- the events applied, then who holds the decks as the line now projects it, then a seat they ended carried off
	local function settle(events: { Event }, before: { [number]: boolean }, now: number)
		tenure()
		MixLineApply.run(ctx, events, now)
		deps.decks:apply(MixLineRules.decksOf(line, now))
		carryEnded(before)
	end

	-- runs one of the rules' acts: its events are settled, then the view is published
	local function act(rules: (now: number) -> { Event })
		if ctx.shutdown then
			return
		end
		local now = deps.now()
		local before = seated()
		settle(rules(now), before, now)
		publish(ctx, now)
	end

	local self: MixLine = {
		tenure = tenure,
		join = function(id)
			if not deps.hooks.may(id) then
				ctx.notices[id] = { word = MixNames.Words.Unlock, endsAt = deps.now() + MixLineConfig.Notice.Seconds }
				deps.say("locked", MODULE .. deps.nameOf(id) .. " has no DJ role, so the line refuses them (UNLOCK)")
				publish(ctx, deps.now())
				return
			end
			act(function(now)
				return MixLineRules.join(line, id, now)
			end)
		end,
		leaveLine = function(id)
			act(function(now)
				return MixLineRules.leaveLine(line, id, now)
			end)
		end,
		takeDecks = function(id)
			act(function(now)
				return MixLineRules.takeDecks(line, id, now)
			end)
		end,
		refuse = function(id, reason)
			act(function(_now)
				local events: { Event } = {}
				MixLineData.refuse(events, id, reason)
				return events
			end)
		end,
		invite = function(host, guest)
			act(function(now)
				return MixLineRules.invite(line, host, guest, now, deps.hooks.may(guest))
			end)
		end,
		accept = function(id)
			act(function(now)
				return MixLineRules.accept(line, id, now)
			end)
		end,
		decline = function(id)
			act(function(_now)
				return MixLineRules.decline(line, id)
			end)
		end,
		voteStart = function(id)
			act(function(now)
				local prior = line.vote
				local events = MixLineRules.voteStart(line, id, now)
				local vote, book = line.vote, ctx.candidate
				if prior == nil and vote ~= nil and book ~= nil then
					local tokens: { string } = {}
					for _, subject in assert(vote.subject, "MixLine: missing ballot subject").subjects do
						table.insert(tokens, subject.token)
					end
					if
						not book.hold(tokens, vote.endsAt, function()
							if line.vote == vote and deps.now() >= vote.endsAt then
								local deadline = MixLineRules.deadlineFor(line)
								if ctx.shutdown then
									local at = deps.now()
									MixLineApply.run(ctx, deadline(at), at)
								else
									act(deadline)
								end
							end
						end)
					then
						line.vote = nil
						assert(line.turn, "MixLine: missing turn").voteSpent = false
						table.clear(events)
						MixLineData.refuse(events, id, MixLineNames.Refusal.Busy)
					end
				end
				return events
			end)
		end,
		vote = function(id, approve)
			act(function(now)
				return MixLineRules.voteCast(line, id, approve, now)
			end)
		end,
		remove = function(bar)
			act(function(now)
				return MixLineRules.remove(line, now, bar)
			end)
		end,
		seatEnded = function(id, why, token)
			local seat = line.seats[id]
			if ctx.candidate ~= nil then
				if token ~= nil and (seat == nil or seat.token ~= token) then
					return
				end
				if seat ~= nil and seat.phase == MixLineRules.SeatPhase.Ending then
					return
				end
				if token == nil and (why == MixLineRules.SeatEnd.ShiftEnded or why == MixLineRules.SeatEnd.Idle) then
					return
				end
			elseif token ~= nil then
				return
			end
			local now = deps.now()
			local before = seated()
			settle(MixLineRules.seatEnded(line, id, why, now), before, now)
			if MixLineRules.gone(why) then
				ctx.marks[id], ctx.notices[id], ctx.results[id], ctx.kept[id] = nil, nil, nil, nil
				ctx.answered[id] = nil
				if ctx.candidate ~= nil then
					ctx.sets[id] = nil
				end
			end
			publish(ctx, now)
		end,
		pendingVote = function(id)
			local t = line.turn
			return MixLineData.awaitingVote(line, id)
				or (
					t ~= nil
					and t.handover
					and line.vote ~= nil
					and line.vote.turn == t
					and MixLineData.isPair(line, id)
				)
		end,
		seatOf = function(id)
			return MixLineRules.seatOf(line, id)
		end,
		setInHall = function(id, inHall)
			MixLineRules.setInHall(line, id, inHall, deps.now())
		end,
		setAbsent = function(id, absent)
			MixLineRules.setAbsent(line, id, absent)
		end,
		setClosed = function(closed)
			act(function(now)
				local events: { Event } = {}
				MixLineRules.setClosed(line, closed, now, events)
				return events
			end)
		end,
		shutdown = function()
			if ctx.candidate == nil or ctx.shutdown then
				return
			end
			ctx.shutdown = true
			local now = deps.now()
			for id in seated() do
				MixLineApply.run(ctx, MixLineRules.seatEnded(line, id, MixLineRules.SeatEnd.Left, now), now)
			end
		end,
		tick = function()
			act(function(now)
				return MixLineRules.tick(line, now)
			end)
			stampBusy(ctx)
		end,
		onRated = function(deckId, rating, owners)
			local book = ctx.candidate
			if book ~= nil then
				for _, id in owners do
					local seat = line.seats[id]
					if seat == nil or seat.token == nil or not book.active(seat.token) then
						return
					end
				end
				if #owners == 0 then
					return
				end
			end
			MixLineApply.rated(ctx, deckId, rating, owners)
		end,
		onLouder = function(deckId)
			act(function(now)
				if deckId == nil then
					MixLineRules.offAir(line)
					return {}
				end
				return MixLineRules.onAir(line, now)
			end)
		end,
		onFilled = function(_deckId)
			act(function(now)
				return MixLineRules.fill(line, now)
			end)
		end,
		onRequest = function(id)
			Bookings.busy(ctx, id)
		end,
		pressed = function(id)
			ctx.answered[id] = (ctx.answered[id] or 0) + 1
			publish(ctx, deps.now())
		end,
		actionOf = function(id)
			return MixLineView.actionOf(line, id)
		end,
		stateOf = function(id)
			return MixLineRules.stateOf(line, id)
		end,
	}
	return self
end

return table.freeze(MixLine)
