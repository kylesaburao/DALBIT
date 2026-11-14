--!strict
-- MixJudge: the blend judge, pure (time and values passed in, no Roblox API); requires DeckMath, MixBeat, MixConfig, MixNames and
-- MixState (types). Every threshold is MixConfig.Judge, MixConfig.Silence, MixConfig.Sync or MixConfig.Set; the words are MixNames.
-- docs/detail-notes/61/dj-workflow.md section 3 "The judge" and section 1 "The set word".
--   MixJudge.deckLevels(id, deck, curves, channel, crossfader) -- { level, bass } of one deck in the house: level = rms x (the
--       effective band energy / the plain band energy) x fader x crossfader gain, each band's effective energy its curve x
--       DeckMath.eqGain x the filter's pass at that band's centre (Eq.Bands); a low-pass passes (cutoff / centre)^2 above its
--       cutoff, a high-pass the mirror; bass = bass curve x LOW gain x filter pass at 100 Hz x fader x crossfader gain. A deck
--       that is paused or previewing (PHONES) is 0.
--   MixJudge.deckLevel(...)                                    -- the level alone
--   MixJudge.levelsAt(id, state, info, t)                     -- { level, bass } of the state's deck `id` at server time t: deckLevels
--       over info's curves at the deck's position (held at info.duration); with no analysis (info nil) a deck heard (playing, not
--       previewing, loaded) reads UNANALYSED_LEVEL, else 0. The server's silence and LOAD rules and the DJ's client call this one rule
--   MixJudge.heardWithin(id, state, info, t, seconds)          -- true when that deck read audible at t or at any rms knot of the
--       `seconds` of song time before it (the curve's own hop), through its strip and crossfader at t: the pause grace's "the hall
--       heard it", so a PAUSE between two hits of a sparse section is still the DJ's own silence
--   MixJudge.new()                                              -- a fresh judge: { phase, onAir, ... }, mutated by step
--   MixJudge.step(judge, sample)                                -- Sample = { time, decks = { [DeckId]: DeckInput } }: one look at
--       both decks, every Judge.SampleSeconds. DeckInput = { track, pos (song seconds), bpm (effective), level, bass }. Returns an
--       Event when a blend closes or a cut lands, else nil.
--   MixJudge.reset(judge)                                       -- forget the open blend and the on-air deck (a new turn, a handover)
--   MixJudge.nearestMultiplier(bpmIn, bpmOut)                  -- (multiplier, share): the Sync.Multipliers entry nearest the pair, and how far off
--   MixJudge.gridGap(incoming, outgoing, multiplier)           -- (gap, beatSeconds): GridSide = { track, pos, bpm }; the signed grid gap in the faster deck's beats
--   MixJudge.isAudible(level), MixJudge.louderOf(levelA, levelB)  -- above Silence.Audible; the louder deck id (A on a tie), nil with neither audible
--   MixJudge.heldFrom(id, deck, track, channel, crossfader)    -- the first song second from which that deck's level holds at or above
--       Silence.Audible for Silence.FillSeconds (where a house fill starts, so it is not silence itself); nil when it never does
--   MixJudge.setWord(ratings)                                   -- GREAT SET, GOOD SET or SET DONE for a turn's ratings (no blend: SET DONE)
-- Decisions where the doc leaves room:
--   A blend opens when the incoming deck is audible while the on-air deck is, and stays open until the outgoing deck has been
--   inaudible while the incoming one is audible for Judge.HoldSeconds (a level wobbling at Audible does not close it); a blend whose
--   incoming deck has been inaudible while the outgoing one is audible for Judge.HoldSeconds is dropped with no event (a faded-out
--   deck popping back over Audible is not a new blend); samples with both inaudible are the blend's silence, the longest run being the measure.
--   Tempo is the quieter-deck-weighted mean over the blend of the nearest of Sync.Multipliers (CLEAN also needs the drift under
--   Tempo.DriftBeats over Tempo.DriftWindowBeats). Beats are the gap between the grids in the faster deck's beats (a half or
--   double tempo pairing compares on the faster grid), weighted by the quieter deck's level, the worst taken over the samples where
--   both are audible. Phrase is taken the first time the incoming deck is the louder one. SMOOTH's "no silence" is the silence
--   measure passing. A cut is rated SMOOTH when the incoming grid is within Cut.GridMs of the outgoing grid's continuation and the
--   incoming deck sits within Phrase.Beats of a phrase line; otherwise ROUGH. A cut is rated as it lands and raised once the
--   incoming deck has stayed audible, and the outgoing one inaudible, for Judge.HoldSeconds. Overlap and bass beats count at the outgoing deck's
--   effective tempo.
-- Types: TrackInfo, GridSide, DeckInput, Sample, Measures, Event, Judge. Tested by studio/services/ReplicatedStorage/DalbitMix/tests/mix_judge.luau.
local DeckMath = require("./DeckMath")
local MixBeat = require("./MixBeat")
local MixConfig = require("./MixConfig")
local MixNames = require("./MixNames")
local MixState = require("./MixState")

local Deck, Rating, SetWord = MixNames.Deck, MixNames.Rating, MixNames.SetWord
local Filter = MixNames.Filter

type DeckId = MixNames.DeckId
type RatingName = MixNames.RatingName

export type TrackInfo = { analysis: MixBeat.Track, duration: number } -- a track's beat analysis and length in seconds
export type GridSide = { track: MixBeat.Track, pos: number, bpm: number }
export type DeckInput = { track: MixBeat.Track, pos: number, bpm: number, level: number, bass: number }
export type Sample = { time: number, decks: { [string]: DeckInput } }
export type DeckLevels = { level: number, bass: number }
export type Measures = {
	tempoShare: number,
	driftBeats: number,
	meanGapMs: number,
	worstGapMs: number,
	phraseOk: boolean,
	bassBeats: number,
	silenceSeconds: number,
	overlapBeats: number,
}
export type EventKind = "Blend" | "Cut"
export type Event = {
	kind: EventKind,
	rating: RatingName,
	incoming: DeckId,
	outgoing: DeckId,
	time: number,
	measures: Measures?, -- a blend's
	gapMs: number?, -- a cut's: the incoming grid against the outgoing grid's continuation
	onPhraseLine: boolean?, -- a cut's
}

type GapPoint = { beat: number, gap: number }
type Blend = {
	incoming: DeckId,
	outgoing: DeckId,
	weight: number,
	tempoWeighted: number,
	gapWeighted: number,
	worstGapMs: number,
	phraseOk: boolean?,
	bassBeats: number,
	silenceRun: number,
	silenceMax: number,
	overlapBeats: number,
	history: { GapPoint },
	rawGap: number?,
	unwrapped: number,
	closingSince: number?, -- since when the outgoing deck has been inaudible with the incoming one audible
	fallingSince: number?, -- since when the incoming deck has been inaudible with the outgoing one audible
}
-- the on-air deck gone quiet since `since`; a cut that landed waits in `cut` (rated at its landing, at `cutAt`) until it holds
type Silent = { outgoing: DeckId, since: number, cut: Event?, cutAt: number? }
export type Judge = { onAir: DeckId?, last: number?, blend: Blend?, silent: Silent? }

local MS = 1000
-- A playing deck whose track has no analysis is heard at full as far as the silence rule goes: the room hears it, the curves are unknown.
local UNANALYSED_LEVEL = 1
local SECONDS_PER_MINUTE = 60

local MixJudge = {}

local function otherDeck(id: DeckId): DeckId
	if id == Deck.A then
		return Deck.B
	end
	return Deck.A
end

-- The share of a deck's band that the filter lets through at a centre frequency.
local function filterPass(setting: DeckMath.FilterSetting, centreHz: number): number
	local cutoff = setting.cutoffHz
	if cutoff == nil then
		return 1
	end
	if setting.mode == Filter.Lowpass then
		return if centreHz <= cutoff then 1 else (cutoff / centreHz) ^ 2
	end
	return if centreHz >= cutoff then 1 else (centreHz / cutoff) ^ 2
end

local function crossfaderGain(id: DeckId, crossfader: number): number
	local gainA, gainB = DeckMath.crossfaderGains(crossfader)
	return if id == Deck.A then gainA else gainB
end

function MixJudge.deckLevels(
	id: DeckId,
	deck: MixState.DeckState,
	curves: MixBeat.Curves,
	channel: MixState.ChannelState,
	crossfader: number
): DeckLevels
	if not deck.playing or deck.preview then
		return { level = 0, bass = 0 }
	end
	local bands = MixConfig.Eq.Bands
	local setting = DeckMath.filter(channel.filter)
	local lowPass = DeckMath.eqGain(channel.low) * filterPass(setting, bands[1])
	local midPass = DeckMath.eqGain(channel.mid) * filterPass(setting, bands[2])
	local highPass = DeckMath.eqGain(channel.high) * filterPass(setting, bands[3])
	local plain = curves.bass + curves.mid + curves.high
	local effective = curves.bass * lowPass + curves.mid * midPass + curves.high * highPass
	local share = if plain > 0 then effective / plain else 0
	local output = channel.fader * crossfaderGain(id, crossfader)
	return { level = curves.rms * share * output, bass = curves.bass * lowPass * output }
end

function MixJudge.deckLevel(
	id: DeckId,
	deck: MixState.DeckState,
	curves: MixBeat.Curves,
	channel: MixState.ChannelState,
	crossfader: number
): number
	return MixJudge.deckLevels(id, deck, curves, channel, crossfader).level
end

function MixJudge.levelsAt(id: DeckId, state: MixState.MixState, info: TrackInfo?, t: number): DeckLevels
	local deck = state.decks[id]
	if info == nil then
		local heard = deck.playing and not deck.preview and deck.track ~= MixNames.Encoding.NoTrack
		return { level = if heard then UNANALYSED_LEVEL else 0, bass = 0 }
	end
	local curves = MixBeat.curvesAt(info.analysis, DeckMath.position(deck, t, info.duration))
	return MixJudge.deckLevels(id, deck, curves, state.channels[id], state.crossfader)
end

-- Whether the state's deck `id` read audible (isAudible) at any point of the `seconds` of song time up to its position at server
-- time t: levelsAt at t, then deckLevel at the window's start and at every knot of the rms curve (its own hop) inside the window,
-- through the deck's strip and crossfader as they are at t. The rms curve is linear between knots, so a hit between two quiet
-- knots is read at its knot whatever the curve's spacing. A window reaching back past the curve's start begins there; with no
-- analysis the deck reads as levelsAt has it.
function MixJudge.heardWithin(
	id: DeckId,
	state: MixState.MixState,
	info: TrackInfo?,
	t: number,
	seconds: number
): boolean
	if MixJudge.isAudible(MixJudge.levelsAt(id, state, info, t).level) then
		return true
	end
	if info == nil then
		return false
	end
	local track = info.analysis
	local rms = track.curves.rms
	if rms == nil or rms.hop <= 0 or #rms.values == 0 then
		return false
	end
	local deck, channel = state.decks[id], state.channels[id]
	local pos = DeckMath.position(deck, t, info.duration)
	local from = math.max(pos - seconds, rms.start)
	local function heardAt(songTime: number): boolean
		local curves = MixBeat.curvesAt(track, songTime)
		return MixJudge.isAudible(MixJudge.deckLevel(id, deck, curves, channel, state.crossfader))
	end
	if heardAt(from) then
		return true
	end
	local first = math.max(math.ceil((from - rms.start) / rms.hop), 0)
	local last = math.min(math.floor((pos - rms.start) / rms.hop), #rms.values - 1)
	for knot = first, last do
		if heardAt(rms.start + knot * rms.hop) then
			return true
		end
	end
	return false
end

function MixJudge.new(): Judge
	return { onAir = nil, last = nil, blend = nil, silent = nil }
end

function MixJudge.reset(judge: Judge)
	judge.onAir = nil
	judge.last = nil
	judge.blend = nil
	judge.silent = nil
end

-- Whether a deck's level is audible (above Silence.Audible).
function MixJudge.isAudible(level: number): boolean
	return level > MixConfig.Silence.Audible
end

local function audible(input: DeckInput): boolean
	return MixJudge.isAudible(input.level)
end

-- The louder deck of the two levels, nil while neither is audible: deck A on a tie. The server's on-air deck and the panel's ON AIR tag.
function MixJudge.louderOf(levelA: number, levelB: number): string?
	if MixJudge.isAudible(levelA) or MixJudge.isAudible(levelB) then
		return if levelA >= levelB then Deck.A else Deck.B
	end
	return nil
end

-- The first knot of the track's rms curve from which the deck's level (deckLevels through this strip and crossfader) holds at or
-- above Silence.Audible, the silence rule's own test, at every knot for Silence.FillSeconds. A house fill started there is not
-- silence itself, whatever the phase of the ticks that read it. Past its last knot a curve reads its last value (MixBeat.curvesAt),
-- so a hold that reaches the last knot holds on. nil when the track never holds that long, or has no rms curve.
function MixJudge.heldFrom(
	id: DeckId,
	deck: MixState.DeckState,
	track: MixBeat.Track,
	channel: MixState.ChannelState,
	crossfader: number
): number?
	local rms = track.curves.rms
	if rms == nil or rms.hop <= 0 then
		return nil
	end
	local span = math.ceil(MixConfig.Silence.FillSeconds / rms.hop)
	local heldSince: number? = nil
	for i = 1, #rms.values do
		local t = rms.start + (i - 1) * rms.hop
		local level = MixJudge.deckLevels(id, deck, MixBeat.curvesAt(track, t), channel, crossfader).level
		if level < MixConfig.Silence.Audible then
			heldSince = nil
		elseif heldSince == nil then
			heldSince = i
		end
		if heldSince ~= nil and i - heldSince >= span then
			break
		end
	end
	if heldSince == nil then
		return nil
	end
	return rms.start + (heldSince - 1) * rms.hop
end

-- The signed distance to the nearest whole number, in -0.5 up to 0.5.
local function wrapUnit(x: number): number
	return x - math.floor(x + 0.5)
end

-- The multiplier in Sync.Multipliers (incoming tempo = outgoing tempo x it) nearest the pair, and the share it is off by.
function MixJudge.nearestMultiplier(bpmIn: number, bpmOut: number): (number, number)
	local best, bestShare = 1, math.huge
	for _, multiplier in MixConfig.Sync.Multipliers do
		local share = math.abs(bpmIn / (bpmOut * multiplier) - 1)
		if share < bestShare then
			best, bestShare = multiplier, share
		end
	end
	return best, bestShare
end

-- The gap between the two grids at this sample, in the faster deck's beats (signed), and that deck's beat length in seconds.
function MixJudge.gridGap(incoming: GridSide, outgoing: GridSide, multiplier: number): (number, number)
	local posIn = MixBeat.beatNumberAt(incoming.track, incoming.pos)
	local posOut = MixBeat.beatNumberAt(outgoing.track, outgoing.pos)
	if multiplier >= 1 then
		return wrapUnit(posIn - multiplier * posOut), SECONDS_PER_MINUTE / incoming.bpm
	end
	return wrapUnit(posOut - posIn / multiplier), SECONDS_PER_MINUTE / outgoing.bpm
end

-- Whether both decks sit at the same place in a phrase, within Phrase.Beats, on any accepted unit.
local function phrasesAgree(incoming: DeckInput, outgoing: DeckInput, multiplier: number): boolean
	local limit = MixConfig.Judge.Phrase.Beats
	for _, unit in MixConfig.Judge.Phrase.Units do
		local here = MixBeat.phrasePosition(outgoing.track, outgoing.pos, unit)
		local there = MixBeat.phrasePosition(incoming.track, incoming.pos, unit * multiplier) / multiplier
		local apart = (here - there + unit / 2) % unit - unit / 2
		if math.abs(apart) <= limit then
			return true
		end
	end
	return false
end

local function onPhraseLine(input: DeckInput): boolean
	local limit = MixConfig.Judge.Phrase.Beats
	for _, unit in MixConfig.Judge.Phrase.Units do
		local at = MixBeat.phrasePosition(input.track, input.pos, unit)
		if math.min(at, unit - at) <= limit then
			return true
		end
	end
	return false
end

local function openBlend(incoming: DeckId): Blend
	return {
		incoming = incoming,
		outgoing = otherDeck(incoming),
		weight = 0,
		tempoWeighted = 0,
		gapWeighted = 0,
		worstGapMs = 0,
		phraseOk = nil,
		bassBeats = 0,
		silenceRun = 0,
		silenceMax = 0,
		overlapBeats = 0,
		history = {},
		rawGap = nil,
		unwrapped = 0,
		closingSince = nil,
		fallingSince = nil,
	}
end

-- Folds one sample where both decks are audible into the blend's sums.
local function accumulateBoth(blend: Blend, incoming: DeckInput, outgoing: DeckInput, dt: number)
	local weight = math.min(incoming.level, outgoing.level)
	local multiplier, share = MixJudge.nearestMultiplier(incoming.bpm, outgoing.bpm)
	local gap, beatSeconds = MixJudge.gridGap(incoming, outgoing, multiplier)
	local previous = blend.rawGap
	if previous ~= nil then
		blend.unwrapped += wrapUnit(gap - previous)
	else
		blend.unwrapped = gap
	end
	blend.rawGap = gap
	table.insert(blend.history, { beat = MixBeat.beatNumberAt(outgoing.track, outgoing.pos), gap = blend.unwrapped })
	local gapMs = math.abs(gap) * beatSeconds * MS
	blend.weight += weight
	blend.tempoWeighted += share * weight
	blend.gapWeighted += gapMs * weight
	blend.worstGapMs = math.max(blend.worstGapMs, gapMs)
	local beats = dt * outgoing.bpm / SECONDS_PER_MINUTE
	blend.overlapBeats += beats
	if incoming.bass > MixConfig.Judge.Bass.Level and outgoing.bass > MixConfig.Judge.Bass.Level then
		blend.bassBeats += beats
	end
	if blend.phraseOk == nil and incoming.level > outgoing.level then
		blend.phraseOk = phrasesAgree(incoming, outgoing, multiplier)
	end
end

-- The most the unwrapped grid gap moves inside any DriftWindowBeats of the outgoing deck, in the faster deck's beats.
local function driftOf(history: { GapPoint }): number
	local window = MixConfig.Judge.Tempo.DriftWindowBeats
	local worst = 0
	for j = 2, #history do
		local i = j - 1
		while i >= 1 and history[j].beat - history[i].beat <= window do
			worst = math.max(worst, math.abs(history[j].gap - history[i].gap))
			i -= 1
		end
	end
	return worst
end

local function measuresOf(blend: Blend, incoming: DeckInput, outgoing: DeckInput): Measures
	local weight = blend.weight
	local phraseOk: boolean
	if blend.phraseOk ~= nil then
		phraseOk = blend.phraseOk
	else
		phraseOk = phrasesAgree(incoming, outgoing, (MixJudge.nearestMultiplier(incoming.bpm, outgoing.bpm)))
	end
	return {
		tempoShare = if weight > 0 then blend.tempoWeighted / weight else math.huge,
		driftBeats = driftOf(blend.history),
		meanGapMs = if weight > 0 then blend.gapWeighted / weight else math.huge,
		worstGapMs = blend.worstGapMs,
		phraseOk = phraseOk,
		bassBeats = blend.bassBeats,
		silenceSeconds = blend.silenceMax,
		overlapBeats = blend.overlapBeats,
	}
end

local function rate(m: Measures): RatingName
	local judge = MixConfig.Judge
	local tempoOk = m.tempoShare <= judge.Tempo.Share and m.driftBeats <= judge.Tempo.DriftBeats
	local beatsOk = m.meanGapMs <= judge.Beats.MeanMs and m.worstGapMs <= judge.Beats.WorstMs
	local bassOk = m.bassBeats <= judge.Bass.MaxBeats
	local silenceOk = m.silenceSeconds <= judge.Silence.MaxSeconds
	local lengthOk = m.overlapBeats >= judge.Length.MinBeats
	if tempoOk and beatsOk and m.phraseOk and bassOk and silenceOk and lengthOk then
		return Rating.Clean
	end
	local smooth = judge.Smooth
	local missed = (if m.phraseOk then 0 else 1) + (if bassOk then 0 else 1)
	if
		m.tempoShare <= smooth.TempoShare
		and m.meanGapMs <= smooth.MeanMs
		and silenceOk
		and missed <= smooth.MaxMissed
		and m.overlapBeats >= smooth.MinBeats
	then
		return Rating.Smooth
	end
	return Rating.Rough
end

local function closeBlend(judge: Judge, blend: Blend, sample: Sample): Event
	local incoming, outgoing = sample.decks[blend.incoming], sample.decks[blend.outgoing]
	local measures = measuresOf(blend, incoming, outgoing)
	judge.blend = nil
	judge.onAir = blend.incoming
	return {
		kind = "Blend",
		rating = rate(measures),
		incoming = blend.incoming,
		outgoing = blend.outgoing,
		time = sample.time,
		measures = measures,
		gapMs = nil,
		onPhraseLine = nil,
	}
end

local function stepBlend(judge: Judge, blend: Blend, sample: Sample, dt: number): Event?
	local incoming, outgoing = sample.decks[blend.incoming], sample.decks[blend.outgoing]
	local inHeard, outHeard = audible(incoming), audible(outgoing)
	local hold = MixConfig.Judge.HoldSeconds
	if not inHeard or outHeard then
		blend.closingSince = nil
	elseif blend.closingSince == nil then
		blend.closingSince = sample.time
	end
	if inHeard or not outHeard then
		blend.fallingSince = nil
	elseif blend.fallingSince == nil then
		blend.fallingSince = sample.time
	end
	if inHeard and outHeard then
		blend.silenceMax = math.max(blend.silenceMax, blend.silenceRun)
		blend.silenceRun = 0
		accumulateBoth(blend, incoming, outgoing, dt)
	elseif not inHeard and not outHeard then
		blend.silenceRun += dt
		blend.silenceMax = math.max(blend.silenceMax, blend.silenceRun)
	elseif inHeard then
		local since = blend.closingSince :: number
		if sample.time - since >= hold then
			blend.silenceMax = math.max(blend.silenceMax, blend.silenceRun)
			return closeBlend(judge, blend, sample)
		end
	else
		blend.silenceRun = 0
		-- the incoming deck fell away and stayed away: no blend, the on-air deck carries on
		if sample.time - (blend.fallingSince :: number) >= hold then
			judge.blend = nil
		end
	end
	return nil
end

local function cutEvent(silent: Silent, sample: Sample, incomingId: DeckId): Event
	local incoming, outgoing = sample.decks[incomingId], sample.decks[silent.outgoing]
	local multiplier = MixJudge.nearestMultiplier(incoming.bpm, outgoing.bpm)
	local gap, beatSeconds = MixJudge.gridGap(incoming, outgoing, multiplier)
	local gapMs = math.abs(gap) * beatSeconds * MS
	local onLine = onPhraseLine(incoming)
	local smooth = gapMs <= MixConfig.Judge.Cut.GridMs and onLine
	return {
		kind = "Cut",
		rating = if smooth then Rating.Smooth else Rating.Rough,
		incoming = incomingId,
		outgoing = silent.outgoing,
		time = sample.time,
		measures = nil,
		gapMs = gapMs,
		onPhraseLine = onLine,
	}
end

-- The on-air deck has gone quiet: a cut when the other deck is already audible (rated as it lands, raised once it has held
-- Judge.HoldSeconds), else the silence starts.
local function stepSilent(judge: Judge, silent: Silent, sample: Sample): Event?
	local outgoing = sample.decks[silent.outgoing]
	local incomingId = otherDeck(silent.outgoing)
	if audible(outgoing) then
		judge.silent = nil
		judge.onAir = silent.outgoing
		return nil
	end
	if not audible(sample.decks[incomingId]) then
		silent.cut, silent.cutAt = nil, nil
		return nil
	end
	local cut, cutAt = silent.cut, silent.cutAt
	if cut ~= nil and cutAt ~= nil then
		if sample.time - cutAt >= MixConfig.Judge.HoldSeconds then
			judge.silent = nil
			judge.onAir = incomingId
			return cut
		end
		return nil
	end
	if sample.time - silent.since <= MixConfig.Silence.CutGapSeconds then
		silent.cut, silent.cutAt = cutEvent(silent, sample, incomingId), sample.time
		return nil
	end
	judge.silent = nil
	judge.onAir = incomingId
	return nil
end

local function stepIdle(judge: Judge, sample: Sample): Event?
	local heardA, heardB = audible(sample.decks[Deck.A]), audible(sample.decks[Deck.B])
	local onAir = judge.onAir
	if onAir == nil then
		if heardA and heardB then
			local louder = if sample.decks[Deck.A].level >= sample.decks[Deck.B].level then Deck.A else Deck.B
			judge.onAir = louder
		elseif heardA or heardB then
			judge.onAir = if heardA then Deck.A else Deck.B
		end
		return nil
	end
	local incomingId = otherDeck(onAir)
	local onAirHeard = if onAir == Deck.A then heardA else heardB
	local otherHeard = if onAir == Deck.A then heardB else heardA
	if onAirHeard and otherHeard then
		local blend = openBlend(incomingId)
		judge.blend = blend
		return stepBlend(judge, blend, sample, 0)
	end
	if not onAirHeard then
		local silent: Silent = { outgoing = onAir, since = sample.time, cut = nil, cutAt = nil }
		judge.silent = silent
		return stepSilent(judge, silent, sample)
	end
	return nil
end

function MixJudge.step(judge: Judge, sample: Sample): Event?
	local last = judge.last
	local dt = if last ~= nil then math.max(sample.time - last, 0) else 0
	judge.last = sample.time
	local blend, silent = judge.blend, judge.silent
	if blend ~= nil then
		return stepBlend(judge, blend, sample, dt)
	elseif silent ~= nil then
		return stepSilent(judge, silent, sample)
	end
	return stepIdle(judge, sample)
end

function MixJudge.setWord(ratings: { RatingName }): MixNames.SetWordName
	if #ratings == 0 then
		return SetWord.SetDone
	end
	local clean = 0
	for _, rating in ratings do
		if rating == Rating.Clean then
			clean += 1
		elseif rating ~= Rating.Smooth then
			return SetWord.SetDone
		end
	end
	if clean >= MixConfig.Set.GreatCleanBlends then
		return SetWord.GreatSet
	end
	return SetWord.GoodSet
end

return table.freeze(MixJudge)
