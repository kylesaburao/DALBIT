--!strict
-- Offline test of the show deck feed (DalbitMix/MixShowDeckFeed.luau) and the lit deck read (MixShowDeck.litAt): a synthetic blend
-- from deck A to deck B as a real MixState, fed on the judge's interval, publishes A at once, then B once with ShowAt ahead; a reset
-- (a new turn) publishes again whatever the first sample gives; a deck with no analysis is left out; a feed seeded from what the
-- server published carries on as the server's. Each test names the failure it catches. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_show_deck_feed.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local MixBeat = require("../MixBeat")
local MixConfig = require("../MixConfig")
local MixNames = require("../MixNames")
local MixShowDeck = require("../MixShowDeck")
local MixShowDeckFeed = require("../MixShowDeckFeed")
local MixState = require("../MixState")

local Deck = MixNames.Deck
type Change = MixShowDeck.Change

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

local DT = MixConfig.Judge.SampleSeconds
local SPACING = 0.5 -- seconds a beat of the synthetic track
local BEATS = 400
local LEVEL = 0.8 -- every curve's value: loud enough to be heard (above MixConfig.Silence.Audible)
local KEY_A, KEY_B = "SyntheticA", "SyntheticB"

local function flat(value: number): MixBeat.Curve
	return { hop = 1, start = 0, values = { value, value } }
end
local TRACK: MixBeat.Track = (function()
	local beats = {}
	for i = 1, BEATS do
		beats[i] = (i - 1) * SPACING
	end
	return MixBeat.track(
		{ beats = beats, firstBeat = 0, phrases = { 0 } },
		flat(LEVEL),
		flat(LEVEL),
		flat(LEVEL),
		flat(LEVEL)
	)
end)()
local function analysed(key: string): MixBeat.Track?
	return if key == KEY_A or key == KEY_B then TRACK else nil
end

-- deck A then deck B playing their tracks, the crossfader swept from A to B between `from` and `to` seconds
local function blendAt(t: number, from: number, to: number, keyB: string): MixState.MixState
	local mix = MixState.empty()
	local a, b = mix.decks[Deck.A], mix.decks[Deck.B]
	a.track, a.playing, a.anchor = KEY_A, true, 0
	b.track, b.playing, b.anchor = keyB, true, 0
	mix.crossfader = math.clamp((t - from) / (to - from), 0, 1)
	return mix
end

local function feedRun(feed: MixShowDeckFeed.Feed, last: number, keyB: string): { { t: number, change: Change } }
	local log = {}
	for i = 0, math.floor(last / DT) do
		local t = i * DT
		local change = MixShowDeckFeed.sample(feed, blendAt(t, 4, 12, keyB), t, analysed)
		if change ~= nil then
			table.insert(log, { t = t, change = change })
		end
	end
	return log
end

test(
	"a blend publishes A at once, then B once with ShowAt ahead (catches a feed that publishes every sample)",
	function()
		local log = feedRun(MixShowDeckFeed.new(), 16, KEY_B)
		expect(#log == 2, "two changes, got " .. #log)
		expect(log[1].t == 0 and log[1].change.showDeck == Deck.A and log[1].change.showAt == 0, "A at once")
		expect(log[2].change.showDeck == Deck.B and log[2].change.showAt >= log[2].t, "then B, landing ahead")
	end
)

test("a reset publishes the next sample whatever it gives (catches a show deck left lit from the last turn)", function()
	local feed = MixShowDeckFeed.new()
	feedRun(feed, 16, KEY_B)
	MixShowDeckFeed.reset(feed)
	local silent = MixState.empty()
	local change = MixShowDeckFeed.sample(feed, silent, 20, analysed)
	assert(change ~= nil, "the first sample after a reset is published")
	expect(change.showDeck == nil and change.showAt == 20, "none, at once")
	expect(MixShowDeckFeed.sample(feed, silent, 20 + DT, analysed) == nil, "and only once")
end)

test("a deck with no analysis is left out (catches an unknown track leading the show)", function()
	local log = feedRun(MixShowDeckFeed.new(), 16, "NotAnalysed")
	expect(log[1].change.showDeck == Deck.A, "A first")
	for _, logged in log do
		expect(logged.change.showDeck ~= Deck.B, "B never leads")
	end
end)

test("the lit deck is the other until ShowAt, then the show deck (catches lights switching before the bar)", function()
	local A, B = Deck.A, Deck.B
	expect(MixShowDeck.litAt(B, 20, 15) == A, "A stays lit before B's ShowAt")
	expect(MixShowDeck.litAt(B, 20, 19.99) == A, "A stays lit just before")
	expect(MixShowDeck.litAt(B, 20, 20) == B, "B lit at its ShowAt")
	expect(MixShowDeck.litAt(B, 20, 30) == B, "B stays lit")
	expect(MixShowDeck.litAt(A, 20, 15) == B, "the switch back holds B until its ShowAt")
	expect(MixShowDeck.litAt(A, 20, 20) == A, "A at its ShowAt")
end)

test("a switch at once (ShowAt now, or no number) lights the deck now (catches a dark show)", function()
	expect(MixShowDeck.litAt(Deck.A, 10, 10) == Deck.A, "ShowAt now")
	expect(MixShowDeck.litAt(Deck.B, "soon", 14) == Deck.B, "a ShowAt that is no number")
	expect(MixShowDeck.litAt(Deck.B, nil, 14) == Deck.B, "no ShowAt")
end)

test("nothing published, or no deck id, lights none (catches a show lit from an unreadable attribute)", function()
	expect(MixShowDeck.litAt(nil, nil, 100) == nil, "a deck lit with nothing published")
	expect(MixShowDeck.litAt(nil, 50, 100) == nil, "a deck lit with ShowDeck cleared")
	expect(MixShowDeck.litAt(MixNames.Encoding.NoDeck, 50, 100) == nil, "a deck lit for NoDeck")
	expect(MixShowDeck.litAt("C", 50, 100) == nil, "an unknown deck lit")
	expect(MixShowDeck.litAt(true, 50, 100) == nil, "a boolean lit")
end)

test(
	"a feed seeded from the server's published switch carries on as the server's (catches a second feed that disagrees)",
	function()
		local server = MixShowDeckFeed.new()
		local log = feedRun(server, 16, KEY_B)
		local switch = log[2]
		for _, from in { log[1], switch } do
			-- a second feed starts one interval after the server published, from what it published
			local seeded = MixShowDeckFeed.new()
			local twin = MixShowDeckFeed.new()
			feedRun(twin, from.t, KEY_B)
			local start = from.t + DT
			MixShowDeckFeed.seed(seeded, from.change.showDeck, from.change.showAt, start)
			for i = math.floor(start / DT), math.floor(24 / DT) do
				local t = i * DT
				local mix = blendAt(t, 4, 12, KEY_B)
				local mine, theirs =
					MixShowDeckFeed.sample(seeded, mix, t, analysed), MixShowDeckFeed.sample(twin, mix, t, analysed)
				expect((mine == nil) == (theirs == nil), "the same samples publish at " .. t)
				if mine ~= nil and theirs ~= nil then
					expect(
						mine.showDeck == theirs.showDeck and mine.showAt == theirs.showAt,
						"the same change at " .. t
					)
				end
				expect(
					seeded.state.phase == twin.state.phase and seeded.state.deck == twin.state.deck,
					"the same state at " .. t
				)
			end
		end
	end
)

test("a seed publishes only what changes (catches a seeded feed republishing its seed)", function()
	local feed = MixShowDeckFeed.new()
	MixShowDeckFeed.seed(feed, Deck.A, 0, 4)
	expect(MixShowDeckFeed.sample(feed, blendAt(4, 4, 12, KEY_B), 4, analysed) == nil, "A as seeded: nothing new")
	local dark = MixShowDeckFeed.new()
	MixShowDeckFeed.seed(dark, MixNames.Encoding.NoDeck, 0, 20)
	expect(MixShowDeckFeed.sample(dark, MixState.empty(), 20, analysed) == nil, "none as seeded: nothing new")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("mix_show_deck_feed: " .. table.concat(failed, ", "))
end
