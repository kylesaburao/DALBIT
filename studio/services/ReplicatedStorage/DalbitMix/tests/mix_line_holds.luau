--!strict
-- Offline test of who holds the decks as a projection of the line (DalbitMix/MixLineHolds.luau through MixLineRules.decksOf, brief
-- 61 item 174, the state audit's finding 6): each turn phase once (nobody on, a waiting or called-up player, the DJ alone, back to
-- back, a handover before and at the cap, the incoming DJ's take, the turn's end, a rollover, a player dropped from the line) against its owners
-- and locks. It catches a lock that outlives its phase or a phase that forgets one, a guest who swaps decks with the host as the
-- louder deck changes, and a dealt deck that passes to the next guest. Every limit is read from MixConfig. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_line_holds.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixConfig = require("../MixConfig")
local MixLineRules = require("../MixLineRules")
local MixNames = require("../MixNames")

local Kind = MixLineRules.Kind
local Deck, Lock, LineState = MixNames.Deck, MixNames.Lock, MixNames.LineState
local Turns = MixConfig.Turn

local DJ, NEXT, GUEST, OTHER = 1, 2, 5, 6

local passed, failed = 0, {}
local function expect(ok: boolean, what: string)
	if not ok then
		error(what, 2)
	end
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function has(events: { MixLineRules.Event }, kind: string): boolean
	for _, e in events do
		if e.kind == kind then
			return true
		end
	end
	return false
end

-- the number of entries in a set
local function size(set: { [number]: unknown }): number
	local n = 0
	for _ in set do
		n += 1
	end
	return n
end

-- the projection is exactly: deck A's and deck B's owners, the locks given and the cap locks given
local function holds(
	got: MixLineRules.Holds,
	a: number?,
	b: number?,
	locked: { [number]: MixNames.LockName },
	capped: { number },
	what: string
)
	expect(got.owners[Deck.A] == a, what .. ": deck A's owner is " .. tostring(got.owners[Deck.A]))
	expect(got.owners[Deck.B] == b, what .. ": deck B's owner is " .. tostring(got.owners[Deck.B]))
	expect(size(got.locked) == size(locked), what .. ": " .. size(got.locked) .. " players are locked")
	for id, lock in locked do
		expect(got.locked[id] == lock, what .. ": " .. id .. " is locked " .. tostring(got.locked[id]))
	end
	expect(size(got.capLocked) == #capped, what .. ": " .. size(got.capLocked) .. " players are cap locked")
	for _, id in capped do
		expect(got.capLocked[id] == true, what .. ": " .. id .. " is not cap locked")
	end
end

local function hallWith(ids: { number }): MixLineRules.Line
	local line = MixLineRules.new()
	for _, id in ids do
		MixLineRules.setInHall(line, id, true, 0)
	end
	return line
end

local function seat(line: MixLineRules.Line, id: number, at: number)
	MixLineRules.join(line, id, at)
	expect(has(MixLineRules.takeDecks(line, id, at), Kind.TookDecks), "taking the decks was refused")
end

-- every song of the turn on air from `at`; returns the time after
local function playOut(line: MixLineRules.Line, at: number): number
	for _ = 1, Turns.Songs do
		MixLineRules.onAir(line, at)
		at += Turns.OnAirSeconds
		MixLineRules.tick(line, at)
	end
	return at
end

-- GUEST joins DJ's turn and is dealt `deck`
local function withGuest(line: MixLineRules.Line, deck: MixNames.DeckId, at: number)
	MixLineRules.invite(line, DJ, GUEST, at, true)
	expect(has(MixLineRules.accept(line, GUEST, at), Kind.GuestJoined), "the guest did not join")
	MixLineRules.dealGuest(line, GUEST, deck)
end

test("with nobody on, waiting or called up, nobody owns a deck and nobody is locked (the house holds them)", function()
	local line = hallWith({ DJ, NEXT })
	holds(MixLineRules.decksOf(line, 0), nil, nil, {}, {}, "an empty line")
	MixLineRules.join(line, DJ, 0)
	MixLineRules.join(line, NEXT, 0)
	expect(MixLineRules.stateOf(line, DJ) == LineState.CalledUp, "the first joiner was not called up")
	expect(MixLineRules.stateOf(line, NEXT) == LineState.Waiting, "the second joiner does not wait")
	holds(MixLineRules.decksOf(line, 0), nil, nil, {}, {}, "a called-up and a waiting player")
end)

test("the DJ alone on the decks owns both and is not locked", function()
	local line = hallWith({ DJ })
	seat(line, DJ, 0)
	expect(MixLineRules.stateOf(line, DJ) == LineState.OnDecks, "the DJ is not on the decks")
	holds(MixLineRules.decksOf(line, 0), DJ, DJ, {}, {}, "the DJ alone")
end)

test(
	"back to back the guest owns the deck they were dealt and the host the other, whatever is on air (no swap under the pair)",
	function()
		local line = hallWith({ DJ, GUEST })
		seat(line, DJ, 0)
		MixLineRules.invite(line, DJ, GUEST, 0, true)
		MixLineRules.accept(line, GUEST, 0)
		holds(MixLineRules.decksOf(line, 0), DJ, DJ, {}, {}, "a guest not dealt a deck yet")
		MixLineRules.dealGuest(line, GUEST, Deck.A)
		expect(MixLineRules.stateOf(line, GUEST) == LineState.Guest, "the guest is not a guest")
		holds(MixLineRules.decksOf(line, 0), GUEST, DJ, {}, {}, "the guest dealt deck A")
		MixLineRules.onAir(line, 1)
		holds(MixLineRules.decksOf(line, 1), GUEST, DJ, {}, {}, "the same pair a song later")
		MixLineRules.leaveDecks(line, GUEST, 2)
		holds(MixLineRules.decksOf(line, 2), DJ, DJ, {}, {}, "the guest gone")
	end
)

test("a deck dealt to a guest who left is not the next guest's", function()
	local line = hallWith({ DJ, GUEST, OTHER })
	seat(line, DJ, 0)
	withGuest(line, Deck.A, 0)
	MixLineRules.leaveDecks(line, GUEST, 1)
	MixLineRules.invite(line, DJ, OTHER, 2, true)
	MixLineRules.accept(line, OTHER, 2)
	expect(MixLineRules.guestDeck(line) == nil, "the new guest inherited a deck")
	holds(MixLineRules.decksOf(line, 2), DJ, DJ, {}, {}, "a new guest not dealt a deck yet")
end)

test(
	"a handover before the cap locks the outgoing pair Idle with their decks, and from the cap on they are cap locked too",
	function()
		local line = hallWith({ DJ, GUEST, NEXT })
		seat(line, DJ, 0)
		withGuest(line, Deck.B, 0)
		MixLineRules.join(line, NEXT, 0)
		local at = playOut(line, 0)
		expect(MixLineRules.stateOf(line, NEXT) == LineState.CalledUp, "the handover did not call the next player")
		local idle = { [DJ] = Lock.Idle, [GUEST] = Lock.Idle }
		holds(MixLineRules.decksOf(line, at), DJ, GUEST, idle, {}, "the handover before the cap")
		local cap = MixLineRules.capSeconds(line)
		holds(MixLineRules.decksOf(line, cap), DJ, GUEST, idle, { DJ, GUEST }, "the same handover at the cap")
	end
)

test("a handover the cap begins cap locks the DJ at once", function()
	local line = hallWith({ DJ, NEXT })
	seat(line, DJ, 0)
	MixLineRules.join(line, NEXT, 0)
	local cap = MixLineRules.capSeconds(line)
	expect(has(MixLineRules.tick(line, cap), Kind.HandoverBegan), "the cap did not begin the handover")
	holds(MixLineRules.decksOf(line, cap), DJ, DJ, { [DJ] = Lock.Idle }, { DJ }, "the handover at the cap")
end)

test("once the incoming DJ takes over they own both decks and the outgoing pair is read-only", function()
	local line = hallWith({ DJ, GUEST, NEXT, OTHER })
	seat(line, DJ, 0)
	withGuest(line, Deck.A, 0)
	MixLineRules.join(line, NEXT, 0)
	local at = playOut(line, 0)
	expect(has(MixLineRules.takeDecks(line, NEXT, at), Kind.TookDecks), "the incoming DJ could not take")
	expect(MixLineRules.stateOf(line, DJ) == LineState.HandingOver, "the outgoing DJ is not handing over")
	MixLineRules.join(line, OTHER, at)
	local readOnly = { [DJ] = Lock.ReadOnly, [GUEST] = Lock.ReadOnly }
	holds(MixLineRules.decksOf(line, at), NEXT, NEXT, readOnly, {}, "the incoming DJ's take")
	MixLineRules.leaveDecks(line, NEXT, at + 1)
	local idle = { [DJ] = Lock.Idle, [GUEST] = Lock.Idle }
	holds(
		MixLineRules.decksOf(line, at + 1),
		GUEST,
		DJ,
		idle,
		{},
		"the incoming DJ gone, the next called, the pair as dealt"
	)
end)

test("at the turn's end the next DJ owns both decks and the ended DJ owns nothing and is locked in nothing", function()
	local line = hallWith({ DJ, NEXT })
	seat(line, DJ, 0)
	MixLineRules.join(line, NEXT, 0)
	local at = playOut(line, 0)
	MixLineRules.takeDecks(line, NEXT, at)
	expect(has(MixLineRules.onAir(line, at + 1), Kind.TurnEnd), "the incoming DJ's song did not end the turn")
	holds(MixLineRules.decksOf(line, at + 1), NEXT, NEXT, {}, {}, "the next DJ's turn")
	MixLineRules.leaveDecks(line, NEXT, at + 2)
	holds(MixLineRules.decksOf(line, at + 2), nil, nil, {}, {}, "the house after the last turn")
end)

test("a rollover keeps the pair on the decks they were dealt, unlocked", function()
	local line = hallWith({ DJ, GUEST })
	seat(line, DJ, 0)
	withGuest(line, Deck.A, 0)
	local at = playOut(line, 0)
	local rolled = MixLineRules.onAir(line, at)
	expect(has(rolled, Kind.TurnEnd), "the next song did not roll the turn over")
	holds(MixLineRules.decksOf(line, at), GUEST, DJ, {}, {}, "the rolled-over turn")
end)

test("a player dropped from the line (two missed call-ups) owns nothing and is locked in nothing", function()
	local line = hallWith({ NEXT })
	MixLineRules.join(line, NEXT, 0)
	local calls = MixConfig.Line.CallUpSeconds
	MixLineRules.tick(line, calls)
	expect(has(MixLineRules.tick(line, calls * 2), Kind.Dropped), "two misses did not drop the player")
	holds(MixLineRules.decksOf(line, calls * 2), nil, nil, {}, {}, "after the drop")
end)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
