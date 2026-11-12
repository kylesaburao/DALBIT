--!strict
-- Offline test of a deck's state as the club's Playing record (DalbitMix/DeckPlaying.luau): the empty deck, the place by
-- DeckMath (speed, loop, the length), a start that holds still while the deck plays, a paused deck, the deck picked from
-- a published state, and the reasons. Every tuning value is read from MixConfig. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/deck_playing.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local DeckMath = require("../DeckMath")
local DeckPlaying = require("../DeckPlaying")
local MixConfig = require("../MixConfig")
local MixNames = require("../MixNames")
local MixState = require("../MixState")

type DeckState = MixState.DeckState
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
local EPS = 1e-9
local function near(a: number, b: number, what: string)
	expect(math.abs(a - b) < EPS, string.format("%s: expected %.12f, got %.12f", what, b, a))
end

local KEY = "TestTrack"
local LENGTH = 200
local function lengthOf(key: string): number?
	return if key == KEY then LENGTH else nil
end
-- a deck playing KEY from pos at anchor, at tempo
local function deck(pos: number, anchor: number, tempo: number, playing: boolean): DeckState
	local d = MixState.empty().decks[MixNames.Deck.A]
	d.track, d.pos, d.anchor, d.tempo, d.playing = KEY, pos, anchor, tempo, playing
	return d
end

test("an empty deck gives no Playing and no reason", function()
	local p, why = DeckPlaying.of(MixState.empty().decks[MixNames.Deck.A], 10, lengthOf)
	expect(p == nil and why == nil, "nothing on an empty deck")
end)

test("a playing deck: its key, place by DeckMath at its speed, now, length and no next start", function()
	local tempo = MixConfig.Tempo.Range / 2
	local d = deck(30, 100, tempo, true)
	local p = assert(DeckPlaying.of(d, 110, lengthOf), "a Playing")
	expect(p.key == KEY, "the deck's track")
	near(p.pos, DeckMath.position(d, 110, LENGTH), "DeckMath's place")
	near(p.pos, 30 + 10 * (1 + tempo), "ten seconds at the deck's speed")
	expect(p.now == 110 and p.paused == false and p.length == LENGTH, "now, playing, the length")
	expect(p.nextStart == nil, "no house schedule")
end)

test("the start holds still while the deck plays, so the mix state sees one track", function()
	local d = deck(30, 100, MixConfig.Tempo.Range / 2, true)
	local a = assert(DeckPlaying.of(d, 105, lengthOf), "a Playing")
	local b = assert(DeckPlaying.of(d, 150, lengthOf), "a Playing later")
	near(a.start, b.start, "the same start at two nows")
	near(a.start, 100 - 30 / DeckMath.speed(d), "the time its start would have played at its speed")
end)

test("a paused deck is paused at its pos; a loop wraps the place; the length holds it", function()
	local paused = assert(DeckPlaying.of(deck(42, 100, 0, false), 500, lengthOf), "a Playing")
	expect(paused.paused == true, "paused")
	near(paused.pos, 42, "held at its pos")
	local looped = deck(10, 100, 0, true)
	looped.loop = { start = 10, length = 4 }
	near(assert(DeckPlaying.of(looped, 105, lengthOf), "a Playing").pos, 11, "five seconds round a four-second loop")
	local late = assert(DeckPlaying.of(deck(LENGTH - 1, 100, 0, true), 110, lengthOf), "a Playing")
	near(late.pos, LENGTH, "held at the track's length")
end)

test("a track with no known length gives the NO_LENGTH reason", function()
	local d = deck(0, 0, 0, true)
	d.track = "Unknown"
	local p, why = DeckPlaying.of(d, 1, lengthOf)
	expect(p == nil, "no Playing")
	expect(why ~= nil and string.find(why, DeckPlaying.REASON.NO_LENGTH, 1, true) ~= nil, "its reason")
end)

test("fromState picks the deck by id from the published attributes", function()
	local state = MixState.empty()
	state.decks[MixNames.Deck.B] = deck(20, 100, 0, true)
	local attrs = MixState.encode(state)
	local p = assert(DeckPlaying.fromState(attrs, MixNames.Deck.B, 104, lengthOf), "deck B's Playing")
	near(p.pos, 24, "deck B's place")
	local a, whyA = DeckPlaying.fromState(attrs, MixNames.Deck.A, 104, lengthOf)
	expect(a == nil and whyA == nil, "deck A is empty")
	local _, whyDeck = DeckPlaying.fromState(attrs, "C", 104, lengthOf)
	expect(whyDeck ~= nil and string.find(whyDeck, DeckPlaying.REASON.NO_DECK, 1, true) ~= nil, "NO_DECK")
	local _, whyState = DeckPlaying.fromState({}, MixNames.Deck.A, 104, lengthOf)
	expect(whyState ~= nil and string.find(whyState, DeckPlaying.REASON.NO_STATE, 1, true) ~= nil, "NO_STATE")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " DeckPlaying test(s) failed: " .. table.concat(failed, "; "))
end
