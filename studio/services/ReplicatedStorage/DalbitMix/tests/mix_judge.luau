--!strict
-- Offline test of the blend judge (DalbitMix/MixJudge.luau). Each test names the failure it catches; every threshold is read from
-- MixConfig. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_judge.luau
-- It prints one line per test and the totals; it exits with an error when a test fails. Two decks play the same synthetic track
-- (a beat every half second, a phrase line every 32 beats from beat 0) through MixJudge.deckLevels, so the levels, the EQ and the
-- crossfader are the real ones; a scenario moves the crossfader and the faders and each deck's position over time.
local HallTrackData = require("../../../../club/client/HallTrackData")
local DeckMath = require("../DeckMath")
local MixBeat = require("../MixBeat")
local MixConfig = require("../MixConfig")
local MixJudge = require("../MixJudge")
local MixNames = require("../MixNames")
local MixState = require("../MixState")

local Deck, Rating, SetWord = MixNames.Deck, MixNames.Rating, MixNames.SetWord
type DeckState = MixState.DeckState
type ChannelState = MixState.ChannelState
type Event = MixJudge.Event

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
local function near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 1e-9)
end

local SPACING = 0.5 -- seconds a beat
local BEATS = 2000
local UNIT = MixConfig.Judge.Phrase.Units[1]
local BASE_BPM = 60 / SPACING
local CENTRE = 96 -- a whole number of phrases in, in seconds
local RMS, BASS, MID, HIGH = 0.8, 0.8, 0.5, 0.5
local FLAT = MixConfig.Defaults.Knob
local OPEN = MixConfig.Defaults.Fader

local function trackOf(): MixBeat.Track
	local beats = {}
	for i = 1, BEATS do
		beats[i] = (i - 1) * SPACING
	end
	local function flat(value: number): MixBeat.Curve
		return { hop = 1, start = 0, values = { value, value } }
	end
	return {
		beats = beats,
		firstBeat = 0,
		phrases = { 0, UNIT },
		curves = { rms = flat(RMS), bass = flat(BASS), mid = flat(MID), high = flat(HIGH) },
	}
end
local TRACK = trackOf()

local function sweep(t: number, from: number, to: number): number
	return math.clamp((t - from) / (to - from), 0, 1)
end

type Moment = {
	posA: number,
	posB: number,
	speedB: number,
	crossfader: number,
	faderA: number,
	faderB: number,
	lowA: number,
	lowB: number,
}
local function moment(patch: { [string]: number }?): Moment
	local m: Moment = {
		posA = 0,
		posB = 0,
		speedB = 1,
		crossfader = 0,
		faderA = OPEN,
		faderB = OPEN,
		lowA = FLAT,
		lowB = FLAT,
	}
	if patch ~= nil then
		for key, value in patch do
			if key == "posA" then
				m.posA = value
			elseif key == "posB" then
				m.posB = value
			elseif key == "speedB" then
				m.speedB = value
			elseif key == "crossfader" then
				m.crossfader = value
			elseif key == "faderA" then
				m.faderA = value
			elseif key == "faderB" then
				m.faderB = value
			elseif key == "lowA" then
				m.lowA = value
			elseif key == "lowB" then
				m.lowB = value
			end
		end
	end
	return m
end

local function deckState(): DeckState
	local d = table.clone(MixState.empty().decks[Deck.A])
	d.playing = true
	return d
end
local function channel(low: number, fader: number): ChannelState
	return { low = low, mid = FLAT, high = FLAT, filter = FLAT, fader = fader }
end

local function input(
	id: string,
	pos: number,
	speed: number,
	low: number,
	fader: number,
	crossfader: number
): MixJudge.DeckInput
	local levels = MixJudge.deckLevels(id, deckState(), MixBeat.curvesAt(TRACK, pos), channel(low, fader), crossfader)
	return { track = TRACK, pos = pos, bpm = BASE_BPM * speed, level = levels.level, bass = levels.bass }
end

-- Runs the scenario to `last` seconds on the judge's own interval; returns every event it raised.
local function run(scenario: (t: number) -> Moment, last: number): { Event }
	local judge = MixJudge.new()
	local events: { Event } = {}
	local t = 0
	while t <= last do
		local m = scenario(t)
		local sample: MixJudge.Sample = {
			time = t,
			decks = {
				[Deck.A] = input(Deck.A, m.posA, 1, m.lowA, m.faderA, m.crossfader),
				[Deck.B] = input(Deck.B, m.posB, m.speedB, m.lowB, m.faderB, m.crossfader),
			},
		}
		local event = MixJudge.step(judge, sample)
		if event ~= nil then
			table.insert(events, event)
		end
		t += MixConfig.Judge.SampleSeconds
	end
	return events
end

local function only(events: { Event }): Event
	expect(#events == 1, "expected one event, got " .. #events)
	return events[1]
end

-- A matched blend: both decks on the same grid and phrase, the crossfader moving over `seconds` around CENTRE.
local function matched(seconds: number, patch: { [string]: number }?): (number) -> Moment
	return function(t: number): Moment
		local m = moment(patch)
		m.posA = t
		m.posB = t
		m.crossfader = sweep(t, CENTRE - seconds / 2, CENTRE + seconds / 2)
		return m
	end
end

-- A sweep long enough that both decks are audible for over the clean overlap, short enough that both basses are loud for under the swap allowance.
local FULL_BLEND_SECONDS = 1.5 * MixConfig.Judge.Length.MinBeats * SPACING

test(
	"deck level folds EQ, filter and faders: killed bands, a shut filter either way, a paused deck are silent",
	function()
		local curves = MixBeat.curvesAt(TRACK, 0)
		local d = deckState()
		local open = MixJudge.deckLevel(Deck.A, d, curves, channel(FLAT, OPEN), 0)
		expect(near(open, RMS), "a flat deck at the crossfader's A end reads the rms")
		local killed: ChannelState = { low = 0, mid = 0, high = 0, filter = FLAT, fader = OPEN }
		expect(MixJudge.deckLevel(Deck.A, d, curves, killed, 0) == 0, "all three bands killed is silent")
		for key, analysis in HallTrackData do
			local c = analysis.curves
			local real = MixBeat.track(analysis, c.rms, c.bass, c.mid, c.high)
			for _, knob in { 0, 1 } do
				local shut: ChannelState = { low = FLAT, mid = FLAT, high = FLAT, filter = knob, fader = OPEN }
				for _, at in { analysis.duration / 4, analysis.duration / 2 } do
					local level = MixJudge.deckLevel(Deck.A, d, MixBeat.curvesAt(real, at), shut, 0)
					expect(
						level < MixConfig.Silence.Audible,
						key .. " with the filter shut at " .. knob .. " is audible: " .. level
					)
				end
			end
		end
		local paused = deckState()
		paused.playing = false
		expect(MixJudge.deckLevel(Deck.A, paused, curves, channel(FLAT, OPEN), 0) == 0, "a paused deck is silent")
		expect(MixJudge.deckLevel(Deck.B, d, curves, channel(FLAT, OPEN), 0) == 0, "deck B at the A end is silent")
		local noLow = MixJudge.deckLevels(Deck.A, d, curves, channel(0, OPEN), 0)
		expect(
			noLow.bass == 0 and noLow.level > 0 and noLow.level < open,
			"a killed LOW removes the bass and some of the level"
		)
	end
)

test("a matched blend is CLEAN", function()
	local event = only(run(matched(FULL_BLEND_SECONDS), CENTRE + FULL_BLEND_SECONDS))
	expect(event.kind == "Blend" and event.incoming == Deck.B and event.outgoing == Deck.A, "blend A to B")
	expect(event.rating == Rating.Clean, "rating " .. event.rating)
	local m = event.measures
	expect(m ~= nil and m.overlapBeats >= MixConfig.Judge.Length.MinBeats, "overlap")
	expect(m ~= nil and m.tempoShare <= MixConfig.Judge.Tempo.Share, "tempo")
end)

test("a blend whose incoming deck is 1% off tempo is SMOOTH, not CLEAN or ROUGH", function()
	local speed = 1 + 2 * MixConfig.Judge.Tempo.Share
	local scenario = function(t: number): Moment
		local m = matched(FULL_BLEND_SECONDS)(t)
		m.posB = CENTRE + (t - CENTRE) * speed
		m.speedB = speed
		return m
	end
	local event = only(run(scenario, CENTRE + FULL_BLEND_SECONDS))
	expect(event.rating == Rating.Smooth, "rating " .. event.rating)
	local m = event.measures
	expect(m ~= nil and m.tempoShare > MixConfig.Judge.Tempo.Share, "the tempo gap shows in the measure")
end)

test("a tempo 3% off is ROUGH: beyond SMOOTH's share", function()
	local speed = 1 + 2 * MixConfig.Judge.Smooth.TempoShare
	local scenario = function(t: number): Moment
		local m = matched(FULL_BLEND_SECONDS)(t)
		m.posB = CENTRE + (t - CENTRE) * speed
		m.speedB = speed
		return m
	end
	expect(only(run(scenario, CENTRE + FULL_BLEND_SECONDS)).rating == Rating.Rough, "a wide tempo gap passed")
end)

test("a double-tempo pairing counts as matched: half time against double", function()
	local scenario = function(t: number): Moment
		local m = matched(FULL_BLEND_SECONDS)(t)
		m.posB = CENTRE * 2 + (t - CENTRE) * 2 -- deck B runs at 2x: its beats pass twice as fast
		m.speedB = 2
		return m
	end
	local event = only(run(scenario, CENTRE + FULL_BLEND_SECONDS))
	expect(event.rating == Rating.Clean, "rating " .. event.rating)
end)

test("a beat gap of a quarter beat is ROUGH: the grids don't line up", function()
	local scenario = function(t: number): Moment
		local m = matched(FULL_BLEND_SECONDS)(t)
		m.posB = t + SPACING / 4 -- 125 ms late at every sample, past SMOOTH's mean gap
		return m
	end
	local event = only(run(scenario, CENTRE + FULL_BLEND_SECONDS))
	expect(event.rating == Rating.Rough, "rating " .. event.rating)
	local m = event.measures
	expect(m ~= nil and m.meanGapMs > MixConfig.Judge.Smooth.MeanMs, "the gap shows in the measure")
end)

local LATE = CENTRE + MixConfig.Judge.Length.MinBeats * SPACING / 2 -- after the overlap is long enough

test("a blend with 2 s of silence is ROUGH", function()
	local gap = 2 * MixConfig.Judge.Silence.MaxSeconds
	local scenario = function(t: number): Moment
		local m = matched(FULL_BLEND_SECONDS)(t)
		if t >= LATE and t < LATE + gap then
			m.faderA = 0
			m.faderB = 0
		elseif t >= LATE + gap then
			m.faderA = 0
		end
		return m
	end
	local event = only(run(scenario, CENTRE + FULL_BLEND_SECONDS))
	expect(event.rating == Rating.Rough, "rating " .. event.rating)
	local m = event.measures
	expect(m ~= nil and m.silenceSeconds >= gap, "the silence shows in the measure")
end)

test("a silence inside the allowance keeps the blend CLEAN", function()
	local gap = MixConfig.Judge.Silence.MaxSeconds / 2
	local scenario = function(t: number): Moment
		local m = matched(FULL_BLEND_SECONDS)(t)
		if t >= LATE and t < LATE + gap then
			m.faderA = 0
			m.faderB = 0
		elseif t >= LATE + gap then
			m.faderA = 0
		end
		return m
	end
	local event = only(run(scenario, CENTRE + FULL_BLEND_SECONDS))
	expect(event.rating == Rating.Clean, "rating " .. event.rating)
end)

-- A slow crossfade: both basses stay above the bass level for longer than the swap allowance.
local function slowSeconds(): number
	return 6 * MixConfig.Judge.Bass.MaxBeats * SPACING / 0.14 -- the clash share of an equal-power sweep is about 14%
end

test("a bass clash over 4 beats alone is SMOOTH: one missed measure", function()
	local seconds = slowSeconds()
	local event = only(run(matched(seconds), CENTRE + seconds))
	expect(event.rating == Rating.Smooth, "rating " .. event.rating)
	local m = event.measures
	expect(m ~= nil and m.bassBeats > MixConfig.Judge.Bass.MaxBeats, "the clash shows in the measure")
end)

test("a bass swap through LOW knobs keeps the long blend CLEAN", function()
	local seconds = slowSeconds()
	local scenario = function(t: number): Moment
		local m = matched(seconds)(t)
		-- LOW of the incoming deck stays killed until the crossfade's middle, the outgoing deck's is killed then
		local swapped = t >= CENTRE
		m.lowB = if swapped then FLAT else 0
		m.lowA = if swapped then 0 else FLAT
		return m
	end
	local event = only(run(scenario, CENTRE + seconds))
	expect(event.rating == Rating.Clean, "rating " .. event.rating)
end)

test("a bass clash and a phrase a bar off together are ROUGH: two missed measures", function()
	local seconds = slowSeconds()
	local scenario = function(t: number): Moment
		local m = matched(seconds)(t)
		m.posB = t + 8 * SPACING -- on the grid, 8 beats off the phrase
		return m
	end
	local event = only(run(scenario, CENTRE + seconds))
	expect(event.rating == Rating.Rough, "rating " .. event.rating)
	local m = event.measures
	expect(m ~= nil and not m.phraseOk, "the phrase measure fails")
end)

test("a phrase off by 8 beats alone is SMOOTH", function()
	local scenario = function(t: number): Moment
		local m = matched(FULL_BLEND_SECONDS)(t)
		m.posB = t + 8 * SPACING
		return m
	end
	local event = only(run(scenario, CENTRE + FULL_BLEND_SECONDS))
	expect(event.rating == Rating.Smooth, "rating " .. event.rating)
end)

test("a 16-beat shift passes the phrase measure: 16-beat units count", function()
	local scenario = function(t: number): Moment
		local m = matched(FULL_BLEND_SECONDS)(t)
		m.posB = t + MixConfig.Judge.Phrase.Units[2] * SPACING
		return m
	end
	expect(only(run(scenario, CENTRE + FULL_BLEND_SECONDS)).rating == Rating.Clean, "16-beat shift was refused")
end)

test("a short overlap is SMOOTH at the minimum and ROUGH under it", function()
	local function overlapRun(beats: number): Event
		local seconds = beats * SPACING * 2 -- the sweep's audible overlap is about half its length
		return only(run(matched(seconds), CENTRE + seconds + MixConfig.Judge.HoldSeconds)) -- a blend closes a hold after
	end
	local smooth = overlapRun(MixConfig.Judge.Length.MinBeats / 2)
	expect(smooth.rating == Rating.Smooth, "an overlap under clean's length but over smooth's: " .. smooth.rating)
	local rough = overlapRun(MixConfig.Judge.Smooth.MinBeats / 4)
	expect(rough.rating == Rating.Rough, "an overlap under smooth's minimum: " .. rough.rating)
end)

-- A cut: the crossfader flips at CUT, the incoming deck starting `offset` seconds off the outgoing grid and `shift` seconds off its phrase.
local CUT = CENTRE
local function cut(offset: number, shift: number, silenceBefore: number?): (number) -> Moment
	return function(t: number): Moment
		local m = moment()
		m.posA = t
		m.posB = t - CUT + offset + shift
		local at = CUT + (if silenceBefore ~= nil then silenceBefore else 0)
		m.crossfader = if t >= at then 1 else 0
		if silenceBefore ~= nil and t >= CUT and t < at then
			m.faderA = 0
			m.faderB = 0
			m.crossfader = 0.5
		end
		return m
	end
end

test("a cut on the grid and the phrase is SMOOTH, never CLEAN", function()
	local event = only(run(cut(0, 0), CUT + 4))
	expect(event.kind == "Cut" and event.incoming == Deck.B, "a cut to B")
	expect(event.rating == Rating.Smooth, "rating " .. event.rating)
	expect(
		event.onPhraseLine == true and event.gapMs ~= nil and event.gapMs <= MixConfig.Judge.Cut.GridMs,
		"its measures"
	)
end)

test("a cut off the grid is ROUGH", function()
	local offGrid = 2 * MixConfig.Judge.Cut.GridMs / 1000 + 0.01
	local event = only(run(cut(offGrid, 0), CUT + 4))
	expect(event.kind == "Cut" and event.rating == Rating.Rough, "rating " .. event.rating)
end)

test("a cut on the grid but off the phrase is ROUGH", function()
	local event = only(run(cut(0, 8 * SPACING), CUT + 4))
	expect(event.rating == Rating.Rough and event.onPhraseLine == false, "rating " .. event.rating)
end)

test("a gap longer than the cut allowance rates nothing: it is the house's silence, not a cut", function()
	local gap = MixConfig.Silence.CutGapSeconds + 1
	expect(#run(cut(0, 0, gap), CUT + gap + 4) == 0, "a long gap produced an event")
	local within = MixConfig.Silence.CutGapSeconds / 2
	expect(#run(cut(0, 0, within), CUT + within + 4) == 1, "a short gap was not a cut")
end)

test(
	"the set word: every blend good and enough CLEAN is GREAT, every blend good is GOOD, anything ROUGH is SET DONE",
	function()
		local c: MixNames.RatingName, s: MixNames.RatingName, r: MixNames.RatingName =
			Rating.Clean, Rating.Smooth, Rating.Rough
		local need = MixConfig.Set.GreatCleanBlends
		local greatList: { MixNames.RatingName } = {}
		for _ = 1, need do
			table.insert(greatList, c)
		end
		table.insert(greatList, s)
		expect(MixJudge.setWord(greatList) == SetWord.GreatSet, "clean x need and a smooth")
		expect(MixJudge.setWord({ c, s }) == SetWord.GoodSet, "one clean is only GOOD")
		expect(MixJudge.setWord({ s, s, s }) == SetWord.GoodSet, "all smooth is GOOD")
		expect(MixJudge.setWord({ c, c, r }) == SetWord.SetDone, "one rough spoils it")
		expect(MixJudge.setWord({}) == SetWord.SetDone, "no blend is no set")
	end
)

test("a whole turn through the judge: clean, smooth and rough blends give the right words", function()
	local clean: MixNames.RatingName = only(run(matched(FULL_BLEND_SECONDS), CENTRE + FULL_BLEND_SECONDS)).rating
	local smooth: MixNames.RatingName = only(run(cut(0, 0), CUT + 4)).rating
	local rough: MixNames.RatingName = only(run(cut(0, 8 * SPACING), CUT + 4)).rating
	expect(MixJudge.setWord({ clean, clean, smooth }) == SetWord.GreatSet, "two clean and a smooth cut")
	expect(MixJudge.setWord({ clean, smooth, smooth }) == SetWord.GoodSet, "one clean")
	expect(MixJudge.setWord({ clean, clean, rough }) == SetWord.SetDone, "a rough cut")
end)

test("two blends back to back are each rated, with the second deck's roles swapped", function()
	local scenario = function(t: number): Moment
		local first = matched(FULL_BLEND_SECONDS)(t)
		local secondCentre = CENTRE + 4 * FULL_BLEND_SECONDS
		local back = sweep(t, secondCentre - FULL_BLEND_SECONDS / 2, secondCentre + FULL_BLEND_SECONDS / 2)
		first.crossfader = first.crossfader * (1 - back)
		return first
	end
	local events = run(scenario, CENTRE + 6 * FULL_BLEND_SECONDS)
	expect(#events == 2, "events: " .. #events)
	expect(events[1].incoming == Deck.B and events[2].incoming == Deck.A, "the decks swap roles")
	expect(events[1].rating == Rating.Clean and events[2].rating == Rating.Clean, "both clean")
end)

test(
	"deck level uses DeckMath's filter and EQ: a half-closed low-pass lowers the level between open and shut",
	function()
		local curves = MixBeat.curvesAt(TRACK, 0)
		local d = deckState()
		local setting = DeckMath.filter(0.2)
		expect(setting.cutoffHz ~= nil, "knob 0.2 is a low-pass")
		local half: ChannelState = { low = FLAT, mid = FLAT, high = FLAT, filter = 0.2, fader = OPEN }
		local level = MixJudge.deckLevel(Deck.A, d, curves, half, 0)
		expect(level > 0 and level < RMS, "level " .. level)
	end
)

test(
	"a faded-out deck that wobbles around Silence.Audible is not a new blend: one rating for the crossfade (the judge rated the outgoing deck as incoming, again and again)",
	function()
		local wobbleFrom = CENTRE + FULL_BLEND_SECONDS / 2 + MixConfig.Judge.HoldSeconds * 3
		local centreGain = input(Deck.A, 0, 1, FLAT, OPEN, MixConfig.Defaults.Crossfader).level / OPEN
		local pop = MixConfig.Silence.Audible * 2 / centreGain -- deck A's fader that puts it just over Audible
		local beat = MixConfig.Judge.SampleSeconds * 2 -- each wobble lasts two samples
		local scenario = function(t: number): Moment
			local m = matched(FULL_BLEND_SECONDS)(t)
			if t >= wobbleFrom then
				local step = math.floor((t - wobbleFrom) / beat)
				m.crossfader = MixConfig.Defaults.Crossfader
				m.faderA = if step % 2 == 0 then pop else 0
				-- now and then the incoming deck's own dynamics dip it under Audible for one sample as A pops
				if step % 6 == 0 and (t - wobbleFrom) % beat < MixConfig.Judge.SampleSeconds then
					m.faderB = 0
				end
			end
			return m
		end
		local events = run(scenario, wobbleFrom + MixConfig.Judge.HoldSeconds * 12)
		expect(#events == 1, "the crossfade raised " .. #events .. " events, not one")
		expect(events[1].incoming == Deck.B, "the one rating is not deck B's")
	end
)

test("louderOf is the louder audible deck, A on a tie, nil with neither audible", function()
	local audible = MixConfig.Silence.Audible
	expect(MixJudge.louderOf(0, 0) == nil, "silence has no louder deck")
	expect(MixJudge.louderOf(audible, audible) == nil, "exactly Audible is not audible")
	expect(MixJudge.louderOf(0.5, 0.2) == "A", "A is louder")
	expect(MixJudge.louderOf(0.2, 0.5) == "B", "B is louder")
	expect(MixJudge.louderOf(0.4, 0.4) == "A", "a tie is deck A")
	expect(MixJudge.louderOf(0, audible + 0.01) == "B", "one audible deck is on air")
end)

-- heldFrom: where a house fill starts. A quiet intro (one knot of it over Audible) then the track at RMS.
local KNOT = MixConfig.Judge.SampleSeconds -- the analysis's curve spacing
local QUIET_SECONDS = MixConfig.Silence.FillSeconds * 2
local BLIP_KNOT = 3 -- the intro's one knot over Audible
local function introTrack(intro: number, blip: number): MixBeat.Track
	local track = trackOf()
	local values: { number } = {}
	for i = 1, math.floor((QUIET_SECONDS + MixConfig.Silence.FillSeconds * 2) / KNOT) do
		local t = (i - 1) * KNOT
		values[i] = if t >= QUIET_SECONDS then RMS elseif i == BLIP_KNOT then blip else intro
	end
	track.curves.rms = { hop = KNOT, start = 0, values = values }
	return track
end
local OPEN_STRIP: ChannelState = { low = FLAT, mid = FLAT, high = FLAT, filter = FLAT, fader = OPEN }

test(
	"heldFrom is the first knot from which the level holds at or above Audible for FillSeconds: a blip in a quiet intro is not it",
	function()
		local audible = MixConfig.Silence.Audible
		local track = introTrack(audible / 2, audible * 1.4)
		local at = MixJudge.heldFrom(Deck.A, deckState(), track, OPEN_STRIP, 0)
		expect(at == QUIET_SECONDS, "held from " .. tostring(at))
		expect(
			MixJudge.heldFrom(Deck.A, deckState(), trackOf(), OPEN_STRIP, 0) == 0,
			"a track loud from its start holds from 0"
		)
		expect(
			MixJudge.heldFrom(Deck.A, deckState(), introTrack(audible, audible), OPEN_STRIP, 0) == 0,
			"a level of exactly Audible is not silence to the fill rule, so it holds"
		)
	end
)

test(
	"heldFrom is nil for a track that never holds, and reads the deck through its strip (a closed fader never holds)",
	function()
		local audible = MixConfig.Silence.Audible
		local quiet = trackOf()
		quiet.curves.rms = { hop = KNOT, start = 0, values = { audible / 2, audible / 2 } }
		expect(MixJudge.heldFrom(Deck.A, deckState(), quiet, OPEN_STRIP, 0) == nil, "a quiet track held")
		local shut: ChannelState = { low = FLAT, mid = FLAT, high = FLAT, filter = FLAT, fader = 0 }
		expect(MixJudge.heldFrom(Deck.A, deckState(), trackOf(), shut, 0) == nil, "a closed fader held")
	end
)

test(
	"every hall track has a place a fill holds from, and from there ticks at any phase read no FillSeconds of silence for a FillSeconds after",
	function()
		local fill, audible = MixConfig.Silence.FillSeconds, MixConfig.Silence.Audible
		local step = KNOT * 1.2 -- ticks off the knots, as a live server's are
		local phases = 5
		for key, analysis in HallTrackData do
			local c = analysis.curves
			local track = MixBeat.track(analysis, c.rms, c.bass, c.mid, c.high)
			local at = MixJudge.heldFrom(Deck.A, deckState(), track, OPEN_STRIP, 0)
			expect(at ~= nil, key .. " has no place a fill holds from")
			local start = at :: number
			for phase = 0, phases - 1 do
				local t, silentSince = start + step * phase / phases, nil :: number?
				while t < start + fill * 2 do
					local level = MixJudge.deckLevel(Deck.A, deckState(), MixBeat.curvesAt(track, t), OPEN_STRIP, 0)
					if level >= audible then
						silentSince = nil
					else
						silentSince = if silentSince ~= nil then silentSince else t
						expect(
							t - (silentSince :: number) < fill,
							key .. " reads silent for FillSeconds from " .. start
						)
					end
					t += step
				end
			end
		end
	end
)

test(
	"levelsAt is deckLevels at the deck's position, held at the track's end, and an unanalysed deck reads heard only while it plays",
	function()
		local state = MixState.empty()
		local d = deckState()
		d.track, d.anchor, d.pos = "t1", 10, CENTRE
		state.decks[Deck.A] = d
		local info: MixJudge.TrackInfo = { analysis = TRACK, duration = CENTRE + 1 }
		local at = MixJudge.levelsAt(Deck.A, state, info, 12)
		local held = DeckMath.position(d, 12, info.duration)
		local want =
			MixJudge.deckLevels(Deck.A, d, MixBeat.curvesAt(TRACK, held), state.channels[Deck.A], state.crossfader)
		expect(near(at.level, want.level) and near(at.bass, want.bass), "levelsAt is not deckLevels at the position")
		expect(held == info.duration, "the position ran past the track's end")
		local heard = MixJudge.levelsAt(Deck.A, state, nil, 12)
		expect(
			heard.level > MixConfig.Silence.Audible and heard.bass == 0,
			"a playing deck with no analysis read silent"
		)
		d.preview = true
		expect(MixJudge.levelsAt(Deck.A, state, nil, 12).level == 0, "a PHONES preview read as heard")
		d.preview, d.playing = false, false
		expect(MixJudge.levelsAt(Deck.A, state, nil, 12).level == 0, "a paused deck read as heard")
		expect(MixJudge.levelsAt(Deck.B, state, nil, 12).level == 0, "an empty deck read as heard")
	end
)

-- heardWithin: one hit over Audible at HIT_AT in a quiet curve, read at the curve's own hop (the analysis's spacing and half of it)
local HIT_AT = MixConfig.Judge.HoldSeconds * 2
test(
	"heardWithin counts a press between hits whose last hit is inside Judge.HoldSeconds, and not one after HoldSeconds of quiet (a PAUSE between two hits of a sparse section lost its grace)",
	function()
		local audible, hold = MixConfig.Silence.Audible, MixConfig.Judge.HoldSeconds
		for _, hop in { KNOT, KNOT / 2 } do
			local track = trackOf()
			local hitKnot = math.floor(HIT_AT / hop + 0.5) + 1
			local values: { number } = {}
			for i = 1, math.floor((HIT_AT + hold * 2) / hop) + 1 do
				values[i] = if i == hitKnot then audible * 2 else audible / 2
			end
			track.curves.rms = { hop = hop, start = 0, values = values }
			local info: MixJudge.TrackInfo = { analysis = track, duration = HIT_AT + hold * 2 }
			local state = MixState.empty()
			state.channels[Deck.A], state.crossfader = OPEN_STRIP, 0
			local function pressAt(songTime: number): (boolean, number)
				local d = deckState()
				d.track, d.anchor, d.pos = "t1", CENTRE, songTime
				state.decks[Deck.A] = d
				return MixJudge.heardWithin(Deck.A, state, info, CENTRE, hold),
					MixJudge.levelsAt(Deck.A, state, info, CENTRE).level
			end
			local between, level = pressAt(HIT_AT + hold / 2 + hop / 2)
			expect(level < audible, "the press between hits is not quiet at its instant (hop " .. hop .. ")")
			expect(between, "a hit inside HoldSeconds before the press was not heard (hop " .. hop .. ")")
			local after, quiet = pressAt(HIT_AT + hold + hop)
			expect(quiet < audible, "the press after the quiet is not quiet at its instant (hop " .. hop .. ")")
			expect(not after, "a hit HoldSeconds or more before the press was heard (hop " .. hop .. ")")
			expect((pressAt(HIT_AT)), "a press on the hit itself was not heard (hop " .. hop .. ")")
		end
	end
)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
