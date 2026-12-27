--!strict
-- Offline test of the hall DJ line's server (DalbitMix/MixLine.luau, MixLineApply, MixLineView) over the real rules and MixConfig,
-- with stub decks, a stub shift book and a stub clock. The stub book calls the line back from inside its close, as DeckHooks.unseat
-- runs the stopped callback (SeatEnd.ShiftEnded). Each test names the failure it catches. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitMix/tests/mix_line.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixConfig = require("../../../ReplicatedStorage/DalbitMix/MixConfig")
local MixLineConfig = require("../../../ReplicatedStorage/DalbitMix/MixLineConfig")
local MixLineNames = require("../../../ReplicatedStorage/DalbitMix/MixLineNames")
local MixLineRules = require("../../../ReplicatedStorage/DalbitMix/MixLineRules")
local MixLineSpot = require("../../../ReplicatedStorage/DalbitMix/MixLineSpot")
local MixLineView = require("../../../ReplicatedStorage/DalbitMix/MixLineView")
local MixNames = require("../../../ReplicatedStorage/DalbitMix/MixNames")
local MixLine = require("../MixLine")
local MixLineAct = require("../MixLineAct")
local MixLineApply = require("../MixLineApply")
local MixLineArgs = require("../MixLineArgs")
local MixLinePay = require("../MixLinePay")
local Limiter = require("../../../ReplicatedStorage/DalbitShared/Limiter")

local Turns, VoteCfg, LineCfg = MixConfig.Turn, MixConfig.Vote, MixConfig.Line
local Rating, Deck, Lock = MixNames.Rating, MixNames.Deck, MixNames.Lock
local Action = MixLineNames.Action
local SeatEnd = MixLineRules.SeatEnd
local CHIP, WORD = "ChipId", "ChipWord"
local RENEW_OK, RENEW_REFUSED = "ok", "refused"
local OUTCOMES = { Completed = "Completed", Forfeit = "Forfeit", Left = "Left" }
-- the card's pay comes from the real MixLinePay over the tests' own store and earnings (the multiplier's factors included),
-- so a change to Kit's values never changes what the card is held to; a player's attributes are the rig's `attrs`
local STORE = {
	Multiplier = { Vip = 1.5, DoubleMoon = 2, Both = 3 },
	VipPass = "Vip",
	DoublePass = "DoubleMoon",
	PassOrder = { "Vip", "DoubleMoon" },
	PassAttributePrefix = "Pass_",
}
local EARN = { Shift = 40, Job = 7 } -- any distinct numbers; a JOB's 7 at VIP's 1.5 rounds (10.5 to 11)
local STAFF = "Staff"
local VIP_ATTRIBUTE = STORE.PassAttributePrefix .. STORE.VipPass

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

-- a rig: the stubs, a log of every seam call and a clock the test moves. The stub decks log what MixDecks would change: a take
-- gives the taker both decks, the house's fade gives them to nobody, and each apply logs a change of owners
-- ("owners:a,b") and each player newly locked ReadOnly ("lock:id"), Idle ("idle:id") or cap locked ("cap:id")
type Rig = {
	line: MixLine.MixLine,
	log: { string },
	clock: { now: number },
	locked: { [number]: boolean },
	refuseSeat: { [number]: boolean },
	refuseJob: { [number]: boolean },
	refuseTake: { [number]: boolean },
	onAir: { deck: string? },
	tracks: { [string]: string },
	near: { [number]: boolean },
	strip: { last: MixLineView.Strip?, mine: { [number]: MixLineView.Mine } },
	said: { string },
	attrs: { [number]: { [string]: unknown } },
	book: { [number]: boolean }, -- the stub shift book: who holds a line chip's shift (DeckHooks.active)
	held: Held, -- what the stub decks hold now
}
type Held = { owners: string, locked: { [number]: MixNames.LockName }, capped: { [number]: boolean } }

local function count(log: { string }, entry: string): number
	local n = 0
	for _, e in log do
		if e == entry then
			n += 1
		end
	end
	return n
end

local function newRig(renewMode: string?): Rig
	local log: { string } = {}
	local clock = { now = 1000 }
	local locked: { [number]: boolean } = {}
	local refuseSeat: { [number]: boolean } = {}
	local refuseJob: { [number]: boolean } = {}
	local refuseTake: { [number]: boolean } = {}
	local onAir: { deck: string? } = { deck = nil }
	local tracks: { [string]: string } = {}
	local near: { [number]: boolean } = {}
	local strip: { last: MixLineView.Strip?, mine: { [number]: MixLineView.Mine } } = { last = nil, mine = {} }
	local said: { string } = {}
	local attrs: { [number]: { [string]: unknown } } = {}
	local book: { [number]: boolean } = {}
	-- the line, once built: the stub book's close calls it back (DeckHooks.unseat runs the stopped callback)
	local built: { line: MixLine.MixLine? } = { line = nil }
	local function note(entry: string)
		table.insert(log, entry)
	end
	-- what the stub decks hold now
	local stub: Held = { owners = "owners:nil,nil", locked = {}, capped = {} }
	local LOCK_NOTE: { [string]: string } = { [Lock.ReadOnly] = "lock:", [Lock.Idle] = "idle:" }
	local decks: MixLine.Decks = {
		take = function(_self, owner)
			note("take:" .. owner)
			if refuseTake[owner] == true then
				return false
			end
			stub.owners = "owners:" .. owner .. "," .. owner
			return true
		end,
		apply = function(_self, holds)
			local owners = "owners:" .. tostring(holds.owners[Deck.A]) .. "," .. tostring(holds.owners[Deck.B])
			if owners ~= stub.owners then
				stub.owners = owners
				note(owners)
			end
			for id, lock in holds.locked do
				if stub.locked[id] ~= lock then
					note(LOCK_NOTE[lock] .. id)
				end
			end
			for id in holds.capLocked do
				if stub.capped[id] ~= true then
					note("cap:" .. id)
				end
			end
			stub.locked, stub.capped = table.clone(holds.locked), table.clone(holds.capLocked)
		end,
		fadeToHouse = function(_self)
			note("fade")
			stub.owners = "owners:nil,nil"
		end,
		release = function(_self, endsAt)
			note("release:" .. endsAt)
		end,
		endsAt = function(_self, deckId)
			note("endsAt:" .. deckId)
			return clock.now + 90
		end,
		louder = function(_self)
			return onAir.deck
		end,
		heldDeck = function(_self)
			return onAir.deck
		end,
		airDeck = function(_self)
			return if onAir.deck ~= nil then onAir.deck else Deck.A
		end,
		trackOf = function(_self, deckId)
			return tracks[deckId]
		end,
		destroy = function(_self) end,
	}
	local line = MixLine.new({
		decks = decks,
		hooks = {
			seat = function(id, chipId, retireNpc)
				note("seat:" .. id .. ":" .. chipId .. ":" .. tostring(retireNpc))
				if refuseSeat[id] == true then
					return false
				end
				book[id] = true
				return true
			end,
			unseat = function(id, lineWord, outcome)
				note("unseat:" .. id .. ":" .. tostring(lineWord) .. ":" .. outcome)
				book[id] = nil
				local reenter = built.line
				if reenter ~= nil then
					reenter.seatEnded(id, SeatEnd.ShiftEnded)
				end
			end,
			job = function(id)
				note("job:" .. id)
				return refuseJob[id] ~= true
			end,
			busy = function(id)
				note("busy:" .. id)
				return true
			end,
			may = function(id)
				local held = attrs[id]
				return locked[id] ~= true or (held ~= nil and held[STAFF] == true)
			end,
			renew = if renewMode ~= nil
				then function(id)
					note("renew:" .. id)
					return renewMode == RENEW_OK
				end
				else nil,
		},
		outcomes = OUTCOMES,
		pay = MixLinePay.new({
			store = STORE,
			earn = EARN,
			staffAttribute = STAFF,
			attribute = function(id, name)
				local held = attrs[id]
				return if held ~= nil then held[name] else nil
			end,
		}),
		chipId = CHIP,
		lineWord = WORD,
		now = function()
			return clock.now
		end,
		nameOf = function(id)
			return "P" .. id
		end,
		bump = function(id, stat)
			note("bump:" .. id .. ":" .. stat)
			return true
		end,
		setRated = function(id, word)
			note("goals:" .. id .. ":" .. word)
		end,
		crowd = function(rating)
			note("crowd:" .. rating)
		end,
		distanceToSpot = function(id)
			if near[id] == true then
				return 0
			end
			return MixConfig.Afk.StandRadiusStuds + 1
		end,
		publish = function(newStrip, newMine)
			strip.last, strip.mine = newStrip, newMine
		end,
		say = function(reason, message)
			table.insert(said, reason .. ": " .. message)
		end,
	})
	built.line = line
	return {
		line = line,
		log = log,
		clock = clock,
		locked = locked,
		refuseSeat = refuseSeat,
		refuseJob = refuseJob,
		refuseTake = refuseTake,
		onAir = onAir,
		tracks = tracks,
		near = near,
		strip = strip,
		said = said,
		attrs = attrs,
		book = book,
		held = stub,
	}
end

-- a song's worth of time on air: the deck becomes the louder one and the clock runs OnAirSeconds
local function playSong(rig: Rig, deck: string)
	rig.onAir.deck = deck
	rig.line.onLouder(deck)
	rig.clock.now += Turns.OnAirSeconds
	rig.line.tick()
end

local function stripOf(rig: Rig): MixLineView.Strip
	local strip = rig.strip.last
	if strip == nil then
		error("nothing was published", 2)
	end
	return strip
end

-- the published line state of player `id` (nil while they have no line view): MixNames.LineState.OnDecks for the DJ
local function stateOf(rig: Rig, id: number): string?
	local view = rig.strip.mine[id]
	return if view ~= nil then view.state else nil
end

local function payload(verb: string, guest: unknown): { [string]: unknown }
	local fields: { [string]: unknown } = { [MixNames.Field.Verb] = verb }
	fields[MixNames.Field.Guest] = guest
	return fields
end

local function seatDj(rig: Rig, id: number)
	rig.line.setInHall(id, true)
	rig.line.join(id)
	rig.line.takeDecks(id)
end

test("join with nobody on calls the player up and the prompt reads TAKE THE DECKS", function()
	local rig = newRig()
	rig.line.join(1)
	eq(rig.line.actionOf(1), Action.Take, "a called-up player's prompt")
	eq(rig.strip.mine[1].state, MixNames.LineState.CalledUp, "the published state")
	eq(rig.strip.mine[1].calledEndsAt, rig.clock.now + LineCfg.CallUpSeconds, "the call-up window")
	eq(rig.line.actionOf(2), Action.Join, "a stranger's prompt")
end)

test("a second joiner waits and sees LEAVE DJ LINE and their place", function()
	local rig = newRig()
	seatDj(rig, 1)
	rig.line.join(2)
	eq(rig.line.actionOf(2), Action.Leave, "a waiting player's prompt")
	eq(rig.strip.mine[2].place, "YOU ARE 1ST", "their place")
	eq(stateOf(rig, 1), MixNames.LineState.OnDecks, "the DJ's published state")
end)

test("a player without the DJ role is refused with UNLOCK and warned, and is not in the line", function()
	local rig = newRig()
	rig.locked[1] = true
	rig.line.join(1)
	eq(rig.line.actionOf(1), Action.Join, "still a stranger")
	eq(rig.strip.mine[1], nil, "no line view for them")
	eq(#rig.said, 1, "one warning")
end)

test("taking the decks seats the first DJ retiring the NPC and gives them the decks", function()
	local rig = newRig()
	seatDj(rig, 1)
	eq(count(rig.log, "seat:1:" .. CHIP .. ":true"), 1, "the first DJ retires the NPC")
	eq(count(rig.log, "take:1"), 1, "decks:take")
	-- catches the deck prompt doing nothing for the DJ (brief 86 item 7.4: it reads LEAVE THE DECKS and opens the confirm)
	eq(rig.line.actionOf(1), Action.LeaveDecks, "the prompt asks to leave the decks")
end)

test("a refused seat puts the player back out of the turn and warns", function()
	local rig = newRig()
	rig.refuseSeat[1] = true
	seatDj(rig, 1)
	eq(count(rig.log, "take:1"), 0, "the decks were not given")
	eq(count(rig.log, "unseat:1:" .. WORD .. ":Left"), 0, "never booked, so never unseated")
	eq(stateOf(rig, 1), nil, "nobody on the decks")
	eq(#rig.said >= 1, true, "a warning")
end)

test("a 3-song turn handed over unseats Completed, bumps greatSets and fires Goals on a good set", function()
	local rig = newRig()
	seatDj(rig, 1)
	rig.line.setInHall(2, true)
	rig.line.join(2)
	for _ = 1, Turns.Songs do
		rig.line.onRated(Deck.A, Rating.Clean, { 1 })
		playSong(rig, Deck.A)
	end
	eq(rig.line.actionOf(2), Action.Take, "the next DJ is called up")
	rig.line.takeDecks(2)
	eq(count(rig.log, "idle:1"), 1, "the outgoing DJ's idle deck locks when the handover begins")
	eq(count(rig.log, "cap:1"), 0, "no cap lock before the cap")
	eq(count(rig.log, "lock:1"), 1, "the outgoing DJ's controls lock")
	eq(count(rig.log, "seat:2:" .. CHIP .. ":false"), 1, "the incoming DJ books beside the NPC")
	rig.onAir.deck = Deck.B
	rig.line.onLouder(Deck.B)
	eq(count(rig.log, "unseat:1:" .. WORD .. ":Completed"), 1, "the turn pays SHIFT")
	eq(count(rig.log, "bump:1:" .. MixLineNames.Stat.GreatSets), 1, "greatSets bumped once")
	eq(count(rig.log, "goals:1:GREAT SET"), 1, "the Goals bus")
	eq(rig.strip.mine[1].setWord, MixNames.SetWord.GreatSet, "the DJ is shown the set word")
	eq(
		rig.strip.mine[1].setWordEndsAt,
		rig.clock.now + MixLineConfig.SetWord.Seconds,
		"the set word shows for its window"
	)
	eq(count(rig.log, "job:1"), Turns.Songs, "one JOB a clean blend, three a turn")
	eq(count(rig.log, "take:2"), 1, "the next DJ is given both decks")
	eq(count(rig.log, "owners:2,2"), 0, "the next DJ's decks are not set again as the turn ends")
	eq(count(rig.log, "fade"), 0, "the house does not take the decks on a handover")
end)

test(
	"an incoming DJ who leaves gives the decks back to the outgoing DJ, whose idle deck locks again while the next is called (the outgoing DJ stayed read-only)",
	function()
		local rig = newRig()
		seatDj(rig, 1)
		for _, id in { 2, 3 } do
			rig.line.setInHall(id, true)
			rig.line.join(id)
		end
		for _ = 1, Turns.Songs do
			playSong(rig, Deck.A)
		end
		rig.line.takeDecks(2)
		eq(count(rig.log, "lock:1"), 1, "the outgoing DJ's controls lock")
		rig.line.seatEnded(2, SeatEnd.Asked)
		eq(count(rig.log, "unseat:2:" .. WORD .. ":Left"), 1, "the incoming DJ is unseated as Left")
		eq(count(rig.log, "owners:1,1"), 1, "the decks go back to the outgoing DJ")
		eq(rig.log[#rig.log], "idle:1", "the outgoing DJ's idle deck locks again with the handover still on")
		eq(rig.line.actionOf(3), Action.Take, "the next in line is called up")
	end
)

test(
	"a handover called off (the called player leaves the line) gives the DJ their decks back unlocked (the NEXT DJ lock stayed for good)",
	function()
		local rig = newRig()
		seatDj(rig, 1)
		rig.line.setInHall(2, true)
		rig.line.join(2)
		for _ = 1, Turns.Songs do
			playSong(rig, Deck.A)
		end
		eq(count(rig.log, "idle:1"), 1, "the handover locks the idle deck")
		local before = #rig.log
		rig.line.leaveLine(2)
		eq(#rig.log, before, "the handover called off locked or moved something")
		eq(rig.held.locked[1], nil, "the DJ is still locked after the handover was called off")
		eq(rig.held.owners, "owners:1,1", "the DJ does not hold both decks")
	end
)

test("at the turn cap the handover also locks the outgoing DJ's transport", function()
	local rig = newRig()
	seatDj(rig, 1)
	rig.line.setInHall(2, true)
	rig.line.join(2)
	rig.onAir.deck = Deck.A
	rig.clock.now += MixLineRules.capSeconds(MixLineRules.new())
	rig.line.setInHall(1, true)
	rig.line.tick()
	eq(count(rig.log, "cap:1"), 1, "capLock")
	eq(count(rig.log, "idle:1"), 1, "lockIdle")
end)

test(
	"the strip's played list holds each track once that was on air in the turn, and clears when the turn ends",
	function()
		local rig = newRig()
		seatDj(rig, 1)
		rig.tracks[Deck.A], rig.tracks[Deck.B] = "one", "two"
		playSong(rig, Deck.A)
		playSong(rig, Deck.B)
		playSong(rig, Deck.A)
		local sep = MixLineNames.Encoding.PlayedSeparator
		eq(stripOf(rig).played, "one" .. sep .. "two", "each track once, in order")
		eq(#MixLineView.playedKeys(stripOf(rig).played), 2, "playedKeys splits it")
		rig.line.seatEnded(1, SeatEnd.Asked)
		eq(stripOf(rig).played, nil, "a new turn starts empty")
	end
)

test("a turn left before all songs counted pays no SHIFT and no set, and its card reads LEFT EARLY", function()
	local rig = newRig()
	seatDj(rig, 1)
	rig.line.onRated(Deck.A, Rating.Clean, { 1 })
	playSong(rig, Deck.A)
	rig.line.seatEnded(1, SeatEnd.Asked)
	eq(count(rig.log, "unseat:1:" .. WORD .. ":Left"), 1, "unseated as Left")
	eq(count(rig.log, "bump:1:" .. MixLineNames.Stat.GreatSets), 0, "no greatSets for a part set")
	local card = rig.strip.mine[1]
	eq(card ~= nil and card.setWord, MixNames.Words.LeftEarly, "a turn left early shows LEFT EARLY")
	eq(card.setOutcome, MixLineNames.Outcome.Left, "its outcome")
	eq(card.setShift, 0, "no SHIFT")
	eq(card.setJobs, EARN.Job, "the one clean blend's JOB")
	eq(card.setGrades, nil, "no grades on a turn left early")
	eq(card.setWordEndsAt, rig.clock.now + MixLineConfig.SetWord.Seconds, "the card's window")
end)

test("a completed turn's card carries its grades in order, the SHIFT and the JOBS it paid (BC-CARDS-1)", function()
	local rig = newRig()
	seatDj(rig, 1)
	rig.line.setInHall(2, true)
	rig.line.join(2)
	rig.line.onRated(Deck.A, Rating.Clean, { 1 })
	rig.line.onRated(Deck.B, Rating.Smooth, { 1 })
	rig.line.onRated(Deck.A, Rating.Rough, { 1 })
	for _ = 1, Turns.Songs do
		playSong(rig, Deck.A)
	end
	rig.line.takeDecks(2)
	rig.line.onLouder(Deck.B)
	local card = rig.strip.mine[1]
	local sep = MixNames.Words.GradeSeparator
	eq(card.setWord, MixNames.SetWord.SetDone, "the set word")
	eq(card.setOutcome, MixLineNames.Outcome.Completed, "its outcome")
	eq(card.setGrades, Rating.Clean .. sep .. Rating.Smooth .. sep .. Rating.Rough, "the grades in the order they came")
	eq(card.setShift, EARN.Shift, "SHIFT paid")
	eq(card.setJobs, 2 * EARN.Job, "two JOBs: the clean and the smooth blend")
	eq(card.barEndsAt, nil, "no bar")
end)

test("a JOB the shift book refuses shows no pay for it on the card", function()
	local rig = newRig()
	rig.refuseJob[1] = true
	seatDj(rig, 1)
	rig.line.onRated(Deck.A, Rating.Clean, { 1 })
	rig.line.seatEnded(1, SeatEnd.Asked)
	eq(rig.strip.mine[1].setJobs, 0, "a refused JOB pays nothing")
end)

for _, invited in { false, true } do
	for _, accepted in { false, true } do
		test(string.format("guest access at invite %s and ACCEPT %s", tostring(invited), tostring(accepted)), function()
			local rig = newRig()
			seatDj(rig, 1)
			rig.locked[5] = not invited
			rig.line.setInHall(5, true)
			rig.onAir.deck = Deck.A
			rig.line.invite(1, 5)
			rig.locked[5] = not accepted
			rig.line.accept(5)
			rig.line.setInHall(2, true)
			rig.line.join(2)
			rig.line.onRated(Deck.A, Rating.Clean, { 1, 5 })
			for _ = 1, Turns.Songs do
				playSong(rig, Deck.A)
			end
			rig.line.takeDecks(2)
			rig.line.onLouder(Deck.B)
			local host, guest = rig.strip.mine[1], rig.strip.mine[5]
			eq(guest.setOutcome, MixLineNames.Outcome.Completed, "guest completion")
			eq(guest.setShift, if accepted then EARN.Shift else 0, "guest SHIFT")
			eq(guest.setJobs, if accepted then EARN.Job else 0, "guest JOB")
			eq(count(rig.log, "job:5"), if accepted then 1 else 0, "guest CLEAN count")
			eq(host.setShift, EARN.Shift, "host SHIFT")
			eq(host.setJobs, EARN.Job, "host JOB")
			eq(stateOf(rig, 2), MixNames.LineState.OnDecks, "next DJ")
		end)
	end
end

test("expired invitation stays closed even for staff", function()
	local rig = newRig()
	seatDj(rig, 1)
	rig.line.setInHall(5, true)
	rig.locked[5] = true
	rig.line.invite(1, 5)
	rig.attrs[5] = { [STAFF] = true }
	rig.clock.now += MixConfig.B2b.InviteSeconds
	rig.line.accept(5)
	eq(rig.line.seatOf(5).phase, MixLineRules.SeatPhase.Off, "expired")
	rig.line.tick()
	rig.line.invite(1, 5)
	rig.line.accept(5)
	eq(rig.line.seatOf(5).earns, true, "staff access")
	rig.attrs[5] = {}
	rig.line.onRated(Deck.A, Rating.Clean, { 1, 5 })
	eq(count(rig.log, "job:5"), 0, "staff revoked")
end)

test(
	"the card shows the pay the player got: each JOB and the SHIFT with VIP applied, rounded per grant as the profile credits (item 169)",
	function()
		local rig = newRig()
		rig.attrs[1] = { [VIP_ATTRIBUTE] = true }
		seatDj(rig, 1)
		rig.line.setInHall(2, true)
		rig.line.join(2)
		rig.line.onRated(Deck.A, Rating.Clean, { 1 })
		rig.line.onRated(Deck.B, Rating.Smooth, { 1 })
		for _ = 1, Turns.Songs do
			playSong(rig, Deck.A)
		end
		rig.line.takeDecks(2)
		rig.line.onLouder(Deck.B)
		local card = rig.strip.mine[1]
		eq(card.setShift, 60, "SHIFT 40 at 1.5")
		eq(card.setJobs, 22, "two JOBs of 7 at 1.5, each rounded to 11 (the sum scaled would be 21)")
	end
)

test("a B2B guest who leaves the decks gets no card; the host's card comes at the turn's end (item 169)", function()
	local rig = newRig()
	seatDj(rig, 1)
	rig.line.setInHall(5, true)
	rig.onAir.deck = Deck.A
	rig.line.invite(1, 5)
	rig.line.accept(5)
	rig.line.onRated(Deck.A, Rating.Clean, { 1, 5 })
	rig.line.seatEnded(5, SeatEnd.Asked)
	eq(count(rig.log, "unseat:5:" .. WORD .. ":Left"), 1, "the guest is unseated")
	local guest = rig.strip.mine[5]
	eq(if guest ~= nil then guest.setWord else nil, nil, "a guest who left has a card")
	rig.line.seatEnded(1, SeatEnd.Asked)
	eq(rig.strip.mine[1].setWord, MixNames.Words.LeftEarly, "the host's card")
	guest = rig.strip.mine[5]
	eq(if guest ~= nil then guest.setWord else nil, nil, "the guest's card came at the turn's end")
end)

test(
	"the card reaches a DJ outside the hall at the turn's end, and goes at its end even after they leave the server",
	function()
		local rig = newRig()
		seatDj(rig, 1)
		rig.line.setInHall(1, false)
		rig.line.seatEnded(1, SeatEnd.Asked)
		local card = rig.strip.mine[1]
		eq(card ~= nil and card.setWord, MixNames.Words.LeftEarly, "a DJ outside the hall still gets the card")
		rig.line.seatEnded(1, SeatEnd.Left)
		eq(
			rig.strip.mine[1] ~= nil and rig.strip.mine[1].setWord,
			MixNames.Words.LeftEarly,
			"the card is kept to its end"
		)
		rig.clock.now += MixLineConfig.SetWord.Seconds
		rig.line.tick()
		eq(rig.strip.mine[1], nil, "the card ends")
	end
)

test("a rough blend makes the set SET DONE: Completed but no bump", function()
	local rig = newRig()
	seatDj(rig, 1)
	rig.line.setInHall(2, true)
	rig.line.join(2)
	rig.line.onRated(Deck.A, Rating.Clean, { 1 })
	rig.line.onRated(Deck.A, Rating.Rough, { 1 })
	for _ = 1, Turns.Songs do
		playSong(rig, Deck.A)
	end
	rig.line.takeDecks(2)
	rig.line.onLouder(Deck.B)
	eq(count(rig.log, "unseat:1:" .. WORD .. ":Completed"), 1, "still a completed turn")
	eq(count(rig.log, "bump:1:" .. MixLineNames.Stat.GreatSets), 0, "SET DONE counts nothing")
	eq(rig.strip.mine[1].setWord, MixNames.SetWord.SetDone, "SET DONE is still shown")
	eq(count(rig.log, "job:1"), 1, "only the clean blend paid")
end)

test("with nobody waiting a finished turn rolls over: Completed, then the same DJ is seated again", function()
	local rig = newRig()
	seatDj(rig, 1)
	for _ = 1, Turns.Songs do
		playSong(rig, Deck.A)
	end
	rig.line.onLouder(Deck.B)
	eq(count(rig.log, "unseat:1:" .. WORD .. ":Completed"), 1, "the turn's SHIFT")
	eq(count(rig.log, "seat:1:" .. CHIP .. ":false"), 1, "a new shift for the next turn")
	eq(count(rig.log, "fade"), 0, "the house stays out")
end)

test("a passed vote unseats Forfeit, bars the DJ, fades to the house and shows DJ SKIPPED", function()
	local rig = newRig()
	seatDj(rig, 1)
	for id = 11, 10 + VoteCfg.MinVoters do
		rig.line.setInHall(id, true)
	end
	rig.clock.now += VoteCfg.NotBeforeSeconds + 1
	rig.line.voteStart(11)
	for id = 12, 10 + VoteCfg.MinVoters do
		rig.line.vote(id, true)
	end
	eq(count(rig.log, "unseat:1:" .. WORD .. ":Forfeit"), 1, "no SHIFT")
	eq(count(rig.log, "fade"), 1, "the house takes the decks")
	eq(stripOf(rig).result, MixNames.Words.DjSkipped, "the result words")
	rig.line.join(1)
	eq(rig.line.actionOf(1), MixLineNames.Action.Join, "barred: rejoining does nothing")
	eq(rig.strip.mine[1] == nil or rig.strip.mine[1].state == nil, true, "not in the line")
	local card = rig.strip.mine[1]
	eq(card.setWord, MixNames.Words.Skipped, "the skipped DJ's card reads SKIPPED")
	eq(card.setOutcome, MixLineNames.Outcome.Forfeit, "its outcome")
	eq(card.setShift, 0, "no SHIFT")
	eq(card.barEndsAt, rig.clock.now + VoteCfg.BarSeconds, "the bar's end, for DJ LINE BACK IN")
end)

test("a vote that runs out shows VOTE FAILED and leaves the DJ on", function()
	local rig = newRig()
	seatDj(rig, 1)
	for id = 11, 10 + VoteCfg.MinVoters do
		rig.line.setInHall(id, true)
	end
	rig.clock.now += VoteCfg.NotBeforeSeconds + 1
	rig.line.voteStart(11)
	eq(stripOf(rig).voteText ~= nil, true, "the tally shows")
	rig.clock.now += VoteCfg.Seconds
	rig.line.tick()
	eq(stripOf(rig).result, MixNames.Words.VoteFailed, "the result words")
	eq(stateOf(rig, 1), MixNames.LineState.OnDecks, "the DJ stays on")
	eq(count(rig.log, "unseat:1:" .. WORD .. ":Forfeit"), 0, "nobody forfeited")
end)

test("staff REMOVE DJ forfeits without a bar and REMOVE AND BAR bars", function()
	local rig = newRig()
	seatDj(rig, 1)
	rig.line.remove(false)
	eq(count(rig.log, "unseat:1:" .. WORD .. ":Forfeit"), 1, "forfeit")
	rig.line.join(1)
	eq(rig.line.actionOf(1), Action.Take, "not barred: called up straight away")
	rig.line.takeDecks(1)
	rig.line.remove(true)
	rig.line.join(1)
	eq(rig.line.actionOf(1), Action.Join, "barred")
end)

test("with the line empty the house takes the decks and releases at the track's end", function()
	local rig = newRig()
	seatDj(rig, 1)
	rig.onAir.deck = Deck.B
	rig.line.seatEnded(1, SeatEnd.Asked)
	eq(count(rig.log, "fade"), 1, "fade to the house")
	eq(count(rig.log, "release:" .. rig.clock.now + 90), 1, "released at the on-air track's end")
	eq(count(rig.log, "endsAt:" .. Deck.B), 1, "asked the on-air deck's end")
end)

test("with someone called up the house holds the decks and does not release", function()
	local rig = newRig()
	seatDj(rig, 1)
	rig.line.join(2)
	rig.line.seatEnded(1, SeatEnd.Asked)
	eq(count(rig.log, "fade"), 1, "the house holds")
	eq(count(rig.log, "release:" .. rig.clock.now + 90), 0, "not released with a DJ called")
	rig.line.takeDecks(2)
	eq(count(rig.log, "take:2"), 1, "the called DJ takes the decks")
end)

test("back to back: any guest in the hall, the other deck, JOB only if they may", function()
	local rig = newRig()
	seatDj(rig, 1)
	rig.locked[5] = true
	rig.line.setInHall(5, true)
	rig.onAir.deck = Deck.A
	rig.line.invite(1, 5)
	rig.line.accept(5)
	eq(count(rig.log, "seat:5:" .. CHIP .. ":false"), 1, "the guest books beside the NPC")
	eq(count(rig.log, "owners:1,5"), 1, "the host keeps the on-air deck A and the guest holds B")
	rig.line.onRated(Deck.A, Rating.Clean, { 1, 5 })
	eq(count(rig.log, "job:1"), 1, "the host is paid")
	eq(count(rig.log, "job:5"), 0, "a guest without the role earns nothing")
	rig.line.seatEnded(5, SeatEnd.Asked)
	eq(count(rig.log, "unseat:5:" .. WORD .. ":Left"), 1, "the guest leaves")
	eq(count(rig.log, "owners:1,1"), 1, "both decks go back to the host")
end)

test("a B2B host who leaves makes the guest the DJ with both decks", function()
	local rig = newRig()
	seatDj(rig, 1)
	rig.line.setInHall(5, true)
	rig.line.invite(1, 5)
	rig.line.accept(5)
	rig.line.seatEnded(1, SeatEnd.Asked)
	eq(count(rig.log, "unseat:1:" .. WORD .. ":Left"), 1, "the host is unseated")
	eq(count(rig.log, "owners:5,5"), 1, "the guest holds both decks")
	eq(stateOf(rig, 5), MixNames.LineState.OnDecks, "the guest is the DJ")
	eq(count(rig.log, "fade"), 0, "the turn goes on")
end)

test("a B2B host who leaves the decks gets the turn-end card reading LEFT EARLY at once (item 169.4)", function()
	local rig = newRig()
	seatDj(rig, 1)
	rig.line.setInHall(5, true)
	rig.line.invite(1, 5)
	rig.line.accept(5)
	rig.line.seatEnded(1, SeatEnd.Asked)
	local card = rig.strip.mine[1]
	eq(card ~= nil and card.setWord, MixNames.Words.LeftEarly, "the host's card reads LEFT EARLY")
	eq(card.setOutcome, MixLineNames.Outcome.Left, "its outcome")
	eq(card.setWordEndsAt, rig.clock.now + MixLineConfig.SetWord.Seconds, "the card's window")
	local guest = rig.strip.mine[5]
	eq(if guest ~= nil then guest.setWord else nil, nil, "the guest, still on, has no card")
end)

test("a B2B host who leaves the server gets no card (item 169.4)", function()
	local rig = newRig()
	seatDj(rig, 1)
	rig.line.setInHall(5, true)
	rig.line.invite(1, 5)
	rig.line.accept(5)
	rig.line.seatEnded(1, SeatEnd.Left)
	eq(count(rig.log, "unseat:1:" .. WORD .. ":Left"), 1, "the host is unseated")
	eq(stateOf(rig, 5), MixNames.LineState.OnDecks, "the guest is the DJ")
	local host = rig.strip.mine[1]
	eq(if host ~= nil then host.setWord else nil, nil, "a host who left the server has a card")
end)

test("a shift that ends outside the line (the stopped callback) ends the turn without a second unseat", function()
	local rig = newRig()
	seatDj(rig, 1)
	rig.book[1] = nil -- the shift book closed the shift itself, then ran the stopped callback
	rig.line.seatEnded(1, SeatEnd.ShiftEnded)
	eq(stateOf(rig, 1), nil, "off the decks")
	eq(count(rig.log, "unseat:1:" .. WORD .. ":Left"), 0, "the shift book already ended it")
	eq(count(rig.log, "fade"), 1, "the house takes the decks")
end)

test("the AFK stamp: a deck on air with the owner near DJ_SPOT calls busy each tick, far away it does not", function()
	local rig = newRig()
	seatDj(rig, 1)
	rig.onAir.deck = Deck.A
	rig.line.tick()
	eq(count(rig.log, "busy:1"), 0, "out of the stand radius")
	rig.near[1] = true
	rig.line.tick()
	eq(count(rig.log, "busy:1"), 1, "within the stand radius")
	rig.onAir.deck = nil
	rig.line.tick()
	eq(count(rig.log, "busy:1"), 1, "no deck on air, no stamp")
end)

test("an accepted deck control restarts the idle clock", function()
	local rig = newRig()
	seatDj(rig, 1)
	rig.line.onRequest(1)
	eq(count(rig.log, "busy:1"), 1, "busy")
end)

test("a line holder who leaves the server drops at once", function()
	local rig = newRig()
	seatDj(rig, 1)
	rig.line.join(2)
	rig.line.seatEnded(2, SeatEnd.Left)
	eq(stateOf(rig, 2), nil, "out of the line")
end)

-- the shift book's plain clock-out (WorkShifts.clockOut): the shift closes, then Decks' stopped reaches the line as ShiftEnded
local function plainClose(rig: Rig, id: number)
	if rig.book[id] == true then
		table.insert(rig.log, "close:" .. id)
		rig.book[id] = nil
		rig.line.seatEnded(id, SeatEnd.ShiftEnded)
	end
end

-- Work's PlayerRemoving as WorkRequests runs it (a model: WorkRequests is Roblox glue): a line seat (DeckHooks.active) is left
-- to the line, and what runs once every PlayerRemoving handler has (task.defer) closes a seat the line left open; with no line
-- seat the plain clock-out at once has nothing of the line's to close
local function workLeaves(rig: Rig, id: number): () -> ()
	return function()
		plainClose(rig, id)
	end
end

test(
	"a 3-song DJ who quits is paid SHIFT once whichever PlayerRemoving handler runs first (audit finding 1)",
	function()
		local logs: { { string } } = {}
		for _, workFirst in { true, false } do
			local rig = newRig()
			seatDj(rig, 1)
			for _ = 1, Turns.Songs do
				playSong(rig, Deck.A)
			end
			rig.line.setInHall(2, true)
			rig.line.join(2)
			local from = #rig.log + 1
			local after: () -> ()
			if workFirst then
				after = workLeaves(rig, 1)
				rig.line.seatEnded(1, SeatEnd.Left)
			else
				rig.line.seatEnded(1, SeatEnd.Left)
				after = workLeaves(rig, 1)
			end
			after()
			eq(count(rig.log, "unseat:1:" .. WORD .. ":Completed"), 1, "the line closes the shift Completed once")
			eq(count(rig.log, "close:1"), 0, "Work's plain clock-out ran")
			eq(rig.line.seatOf(1).phase, MixLineRules.SeatPhase.Off, "the seat is closed")
			table.insert(logs, table.move(rig.log, from, #rig.log, 1, {}))
		end
		eq(table.concat(logs[1], " "), table.concat(logs[2], " "), "the two orders' seam calls")
	end
)

test(
	"a rollover without renew closes and reopens the seat once, the book's stopped inside the close ignored",
	function()
		local rig = newRig()
		seatDj(rig, 1)
		for _ = 1, Turns.Songs + 1 do
			playSong(rig, Deck.A)
		end
		eq(count(rig.log, "unseat:1:" .. WORD .. ":Completed"), 1, "the spent turn's shift closed Completed")
		eq(count(rig.log, "seat:1:" .. CHIP .. ":false"), 1, "and opened again")
		eq(stateOf(rig, 1), MixNames.LineState.OnDecks, "the DJ carries on")
		eq(rig.line.seatOf(1).phase, MixLineRules.SeatPhase.Seated, "seated in the new turn")
		eq(rig.line.seatOf(1).slot, MixLineSpot.Side.Spot, "the seat again still stands at DJ_SPOT")
	end
)

test("the seat record holds the slot a handover sends the outgoing DJ to, and the earning", function()
	local rig = newRig()
	seatDj(rig, 1)
	local seat = rig.line.seatOf(1)
	eq(seat.slot, MixLineSpot.Side.Spot, "the DJ stands at DJ_SPOT")
	eq(seat.earns, true, "a DJ who may earns")
	rig.line.setInHall(2, true)
	rig.line.join(2)
	for _ = 1, Turns.Songs do
		playSong(rig, Deck.A)
	end
	rig.line.takeDecks(2)
	eq(rig.line.seatOf(1).slot, MixLineSpot.Side.Rear, "the outgoing DJ at the rear")
	eq(rig.line.seatOf(2).slot, MixLineSpot.Side.Spot, "the incoming DJ at DJ_SPOT")
end)

test("a request must be a table naming a line verb; an invite needs a whole positive user id", function()
	local Verb, Reject = MixNames.Verb, MixNames.Reject
	local _, why = MixLineArgs.parse("JoinLine")
	eq(why, Reject.Shape, "a non-table")
	_, why = MixLineArgs.parse(payload(Verb.Play, nil))
	eq(why, Reject.Verb, "a transport verb is not the line's")
	_, why = MixLineArgs.parse(payload(Verb.Invite, 0 / 0))
	eq(why, Reject.Guest, "NaN guest")
	_, why = MixLineArgs.parse(payload(Verb.Invite, 1.5))
	eq(why, Reject.Guest, "fractional guest")
	_, why = MixLineArgs.parse(payload(Verb.Invite, "7"))
	eq(why, Reject.Guest, "string guest")
	local request = MixLineArgs.parse(payload(Verb.Invite, 7))
	eq(request ~= nil and request.guest, 7, "a good invite")
	eq(MixLineArgs.gapOf(Verb.JoinLine), MixConfig.Rate.JoinLeaveSeconds, "join and leave share a gap")
	eq(MixLineArgs.actOf(Verb.LeaveLine), MixLineArgs.actOf(Verb.JoinLine), "one act")
end)

-- a press through a real Limiter over the line's gaps, on the rig's clock
local function pressOf(rig: Rig, id: number, limiter: Limiter.Limiter<number>?)
	local gate: Limiter.Limiter<number> = limiter or Limiter.new(MixLineArgs.gaps(), function() end)
	MixLineAct.press(rig.line, id, function(act: string): boolean
		return gate.allow(id, act, rig.clock.now)
	end)
end

test("a TAKE press just after the JOIN press is not dropped by the join gap", function()
	-- catches: limiting every press as JoinLeave drops a TAKE within MixConfig.Rate.JoinLeaveSeconds of the JOIN press
	local rig = newRig()
	local limiter = Limiter.new(MixLineArgs.gaps(), function() end)
	rig.line.setInHall(1, true)
	pressOf(rig, 1, limiter)
	eq(rig.line.actionOf(1), Action.Take, "the join press called the player up")
	rig.clock.now += MixLineConfig.Rate.ActSeconds / 2 -- well inside the join gap
	pressOf(rig, 1, limiter)
	eq(stateOf(rig, 1), MixNames.LineState.OnDecks, "the take press made them the DJ")
end)

test("a console press does what the server's state says: join, then leave, then (called up) take", function()
	local rig = newRig()
	seatDj(rig, 1)
	rig.line.setInHall(2, true)
	pressOf(rig, 2)
	eq(rig.line.actionOf(2), Action.Leave, "a stranger's press joined")
	pressOf(rig, 2)
	eq(rig.line.actionOf(2), Action.Join, "a waiting player's press left the line")
	pressOf(rig, 1)
	eq(stateOf(rig, 1), MixNames.LineState.OnDecks, "the DJ's press does nothing")
end)

test("a client request runs the verb it names for the sender only", function()
	local rig = newRig()
	local request = MixLineArgs.parse(payload(MixNames.Verb.JoinLine, nil))
	eq(request ~= nil, true, "parsed")
	MixLineAct.request(rig.line, 4, request :: MixLineArgs.Request)
	eq(rig.line.actionOf(4), Action.Take, "the sender joined and is called up")
	eq(rig.line.actionOf(5), Action.Join, "nobody else moved")
end)

-- three clean songs, then the next song on air: the turn is spent and the same DJ carries on in a new turn
local function rollOver(rig: Rig)
	seatDj(rig, 1)
	for _ = 1, Turns.Songs do
		rig.line.onRated(Deck.A, Rating.Clean, { 1 })
		playSong(rig, Deck.A)
	end
	rig.line.onLouder(nil)
	rig.line.onLouder(Deck.A)
end

test("a rollover renews the shift through DeckHooks.renew and neither unseats nor seats again", function()
	local rig = newRig(RENEW_OK)
	rollOver(rig)
	eq(count(rig.log, "renew:1"), 1, "the shift was renewed")
	eq(count(rig.log, "unseat:1:" .. WORD .. ":Completed"), 0, "no unseat on a renew")
	eq(count(rig.log, "seat:1:" .. CHIP .. ":true"), 1, "no second seat")
	eq(count(rig.log, "bump:1:" .. MixLineNames.Stat.GreatSets), 1, "the set still counts")
	eq(#rig.said, 0, "nothing to warn about")
end)

test("a rollover without DeckHooks.renew unseats Completed and seats again, warned once", function()
	local rig = newRig()
	rollOver(rig)
	eq(count(rig.log, "unseat:1:" .. WORD .. ":Completed"), 1, "the shift closed as Completed")
	eq(count(rig.log, "seat:1:" .. CHIP .. ":false"), 1, "seated again")
	eq(#rig.said, 1, "one warning for the missing renew")
end)

test("a refused renew falls back to unseat and seat again with a warning", function()
	local rig = newRig(RENEW_REFUSED)
	rollOver(rig)
	eq(count(rig.log, "renew:1"), 1, "tried")
	eq(count(rig.log, "unseat:1:" .. WORD .. ":Completed"), 1, "the shift closed as Completed")
	eq(count(rig.log, "seat:1:" .. CHIP .. ":false"), 1, "seated again")
	eq(#rig.said, 1, "warned")
end)

test("a take the decks refuse shows DECKS BUSY, TRY AGAIN", function()
	-- catches: an untake that leaves the player no notice, so the refused press looks like nothing happened
	local rig = newRig()
	rig.refuseTake[1] = true
	seatDj(rig, 1)
	eq(rig.strip.mine[1].notice, MixNames.Words.DecksBusy, "the decks' refusal")
end)

test("a refused seat shows CAN'T TAKE THE DECKS", function()
	-- catches: a rolled-back take that leaves no notice
	local rig = newRig()
	rig.refuseSeat[1] = true
	seatDj(rig, 1)
	eq(rig.strip.mine[1].notice, MixNames.Words.CantTakeDecks, "the seat's refusal")
end)

test("a take after the call-up expired shows CAN'T TAKE THE DECKS", function()
	-- catches: an Expired refusal that only warns, so the late press looks like nothing happened
	local rig = newRig()
	rig.line.setInHall(1, true)
	rig.line.join(1)
	rig.clock.now += LineCfg.CallUpSeconds + 1
	rig.line.takeDecks(1)
	eq(rig.strip.mine[1].notice, MixNames.Words.CantTakeDecks, "the expired call-up")
end)

test("a press the limiter drops still bumps the player's answered count", function()
	-- catches: a dropped press that changes nothing the player sees, so the client's pending pulse never ends
	local rig = newRig()
	rig.line.setInHall(1, true)
	local function press(allowed: boolean)
		MixLineAct.press(rig.line, 1, function(): boolean
			return allowed
		end)
	end
	press(true)
	local first = rig.strip.mine[1].answered
	press(false)
	local second = rig.strip.mine[1].answered
	eq(first, 1, "an allowed press is counted")
	eq(second, 2, "a dropped press is counted")
	eq(rig.line.actionOf(1), Action.Take, "the dropped press did nothing else")
end)

-- brief 86 items 6.2, 7.3 and 7.6: each refusal's notice, the user's approved words; a reason not here is silent
local Refusal, Words = MixLineNames.Refusal, MixNames.Words
local NOTICE_OF: { [string]: string } = {
	[Refusal.Barred] = Words.RemovedByVote,
	[Refusal.AlreadyQueued] = Words.AlreadyInLine,
	[Refusal.NotCalled] = Words.NotYourTurn,
	[Refusal.Busy] = Words.DecksBusy,
	[Refusal.Handover] = Words.HandoverUnderWay,
	[Refusal.Blocked] = Words.CantPair,
	[Refusal.NoInvite] = Words.InviteExpired,
	[Refusal.Expired] = Words.CantTakeDecks,
	[Refusal.OtherVenue] = Words.LeaveDecksFirst,
}

test("every refusal reaches the player as its own notice, and the silent ones show none", function()
	-- catches: a refused press that tells the player nothing, or a silent refusal that shows words
	local reasons: { [string]: string } = Refusal
	for _, reason in reasons do
		local rig = newRig()
		rig.line.setInHall(1, true)
		rig.line.refuse(1, reason)
		local mine = rig.strip.mine[1]
		eq(if mine ~= nil then mine.notice else nil, NOTICE_OF[reason], "the notice for " .. reason)
		eq(#rig.said, 1, "the refusal of " .. reason .. " is warned")
	end
end)

test("a JOIN twice gets ALREADY IN THE LINE from the line's own refusal", function()
	-- catches: a rules refusal that skips the notice table
	local rig = newRig()
	seatDj(rig, 1)
	rig.line.setInHall(2, true)
	rig.line.join(2)
	rig.line.join(2)
	eq(rig.strip.mine[2].notice, Words.AlreadyInLine, "the second join's refusal")
end)

test(
	"an invite refused for the guest tells the host about the guest, in the about words (brief 86 item 7.8)",
	function()
		-- catches: a silent invite refusal, or the host reading DECKS BUSY (about themselves) when it is the guest who is busy
		local rig = newRig()
		seatDj(rig, 1)
		rig.line.invite(1, 5)
		eq(rig.strip.mine[1].notice, Words.NotAtBooth, "a guest out of the hall")
		rig.line.setInHall(5, true)
		rig.line.setInHall(6, true)
		rig.line.invite(1, 5)
		rig.line.invite(1, 6)
		eq(rig.strip.mine[1].notice, Words.TheyreBusy, "an invite pending")
	end
)

test("a refusal about another player has its own words, and no other reason speaks for a guest", function()
	-- catches: Barred about the guest reading REMOVED BY VOTE (the host's own bar), or a reason with no about words speaking
	eq(MixLineApply.noticeWord(Refusal.Barred, true), Words.TheyCantDj, "a barred guest")
	eq(MixLineApply.noticeWord(Refusal.Barred, false), Words.RemovedByVote, "the presser's own bar")
	local reasons: { [string]: string } = Refusal
	for _, reason in reasons do
		local word = MixLineApply.noticeWord(reason, true)
		local spoken = reason == Refusal.Barred or reason == Refusal.Busy or reason == Refusal.NotInHall
		eq(word ~= nil, spoken, "about words for " .. reason)
	end
end)

test("the panel's LEAVE (Verb.Leave) and CLOCK OUT end the turn the same way, each closing the shift once", function()
	-- catches: two leave paths that differ: one leaves the shift open, closes it twice, or ends the turn otherwise. The decks'
	-- end state is compared, not the order of their calls (the line's close runs the shift book's stopped callback inside it)
	local function run(leave: (rig: Rig) -> ()): Rig
		local rig = newRig()
		seatDj(rig, 1)
		leave(rig)
		return rig
	end
	local asked = run(function(rig)
		MixLineAct.request(rig.line, 1, { verb = MixNames.Verb.Leave })
	end)
	local clocked = run(function(rig)
		plainClose(rig, 1)
	end)
	eq(asked.held.owners, clocked.held.owners, "the decks' owners after the leave")
	eq(count(asked.log, "fade"), count(clocked.log, "fade"), "the house takes the decks back the same way")
	eq(count(asked.log, "fade"), 1, "the house takes the decks back")
	eq(count(asked.log, "unseat:1:" .. WORD .. ":Left"), 1, "LEAVE: the line closes the shift once")
	eq(count(asked.log, "close:1"), 0, "LEAVE: the shift book closes nothing itself")
	eq(count(clocked.log, "close:1"), 1, "CLOCK OUT: the shift book closes it once")
	eq(count(clocked.log, "unseat:1:" .. WORD .. ":Left"), 0, "CLOCK OUT: the line closes nothing again")
	for _, rig in { asked, clocked } do
		eq(stateOf(rig, 1), nil, "off the decks")
		eq(rig.strip.mine[1].setWord, Words.LeftEarly, "the LEFT EARLY card")
		eq(rig.book[1], nil, "no shift left open")
	end
end)

test("a deck prompt press while on the decks does nothing but is answered", function()
	-- catches: the LEAVE THE DECKS prompt leaving the decks without the confirm, or a press left unanswered
	local rig = newRig()
	seatDj(rig, 1)
	eq(rig.line.actionOf(1), Action.LeaveDecks, "the prompt reads LEAVE THE DECKS")
	eq(MixLineAct.promptVerb(rig.line, 1), nil, "no verb on the server")
	MixLineAct.press(rig.line, 1, function(): boolean
		return true
	end)
	eq(stateOf(rig, 1), MixNames.LineState.OnDecks, "still on the decks")
	eq(rig.strip.mine[1].answered, 1, "the press is answered")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
