--!strict
-- DeckMath: the arithmetic of two decks and a mixer, pure (values passed in, no Roblox API); requires MixConfig, MixNames
-- and MixState (types). Every number is MixConfig's. The server, the judge, the client's audio and its panel all call it, so
-- they agree on where a deck is and what the knobs do.
--   speed(deck)                           -- 1 + tempo + nudge x Nudge.Bend
--   speedAt(deck, t)                      -- speed(deck) under the deck's wind-down or spin-up (MixBrakeRules.factor of the time since its anchor)
--   audible(deck, t)                      -- playing, or still winding down to a stop at t
--   brakeSeconds(deck, baseBpm?)          -- the seconds a full wind-down or spin-up over the deck's brakeBeats takes at its effective BPM; nil without a BPM
--   position(deck, t, duration?)          -- anchor + (t - anchor) x speed while playing, wrapped inside a loop, held at duration; a wind-down or
--                                            spin-up (deck.ramp) moves it by MixBrakeRules.distance x speed, so a braked deck (playing false)
--                                            still travels until it stops
--   reanchor(deck, t, change)             -- (new deck, nil), or (the deck unchanged, a refusal reason): re-anchors at t. A Change is
--                                            { verb = Load, track } | Play | Pause | Cue | CueHold | CueRelease | Tempo, Sync
--                                            ({ value = the tempo fraction }, clamped to Tempo.Range; Sync takes DeckMath.sync's)
--                                            | NudgeDown | NudgeUp | NudgeRelease | ScrubHold, ScrubRelease, Scrub (the jog top's scrub: ScrubHold pauses
--                                            the deck at its playhead, drops its nudge and loop and keeps whether it played in `resume`;
--                                            Scrub moves a held deck to { value = the target song time } clamped to 0..duration and counts a
--                                            backward Backspin or Chop step (MixScrubRules.kind of the step over the time since the deck's
--                                            anchor) in scrubSerial and scrubKind; ScrubRelease plays on from there when `resume`. A held
--                                            deck refuses Play, Pause, Cue, CueHold, CueRelease, NudgeDown, NudgeUp, Loop4, Loop8 and
--                                            HotCueJump; a Load clears the hold) | Loop4, Loop8 ({ beats = the track's beat
--                                            times }) | Loop ({ beats, size = a MixConfig.Grid size, quantize }: size beats from the nearest beat when quantize, else from the playhead) | LoopHalve, LoopDouble ({ beats }: the active loop's length halved or doubled within MixConfig.Grid's limits; no loop or a limit changes nothing, no refusal) | JumpBack, JumpFwd ({ beats, size, quantize, duration? }: the playhead size beats back or on, from the nearest beat when quantize, else keeping its place in the beat; leaves any loop, keeps playing or paused, ends a brake ramp like HotCueJump, refused during a CUE preview) | LoopExit | HotCueSet, HotCueJump, HotCueClear, HotCueErase ({ pad = 1..HotCue.Count, duration? = the
--                                            track length, which clamps a set }) | Brake, Play ({ brakeSeconds = DeckMath.brakeSeconds }) | KeyLock
--                                            ({ value = 1 or 0 }), BrakeLength ({ value = one of MixConfig.Brake.Beats }). Brake stops a playing deck by
--                                            winding it down over its brake length (playing false, braked true; a stopped deck or a CUE preview
--                                            is left, a missing brakeSeconds refused); Play on a braked deck spins it up over the same length from
--                                            the factor it stopped at, and any other Play starts at once; Pause, Cue, CueHold, CueRelease, Load,
--                                            HotCueJump and the scrub verbs end the ramp and braked. A held deck refuses Brake.
--                                            HotCueSet stores the playhead in the pad (an occupied pad is overwritten), playing or paused,
--                                            not snapped to the beat; HotCueJump moves the playhead to the pad (the nearest beat to it when change.quantize and beats) and keeps playing or
--                                            paused as it was, leaves any loop and is refused on an empty pad or during a CUE preview;
--                                            HotCueClear empties the pad on a PAUSED deck only; on a playing deck it recalls like
--                                            HotCueJump, and on an empty pad it changes nothing (the deck returned unchanged, no
--                                            refusal). HotCueErase empties the pad playing or paused, never recalling it (a pad already empty: the deck
--                                            unchanged); CueClear sets the main cue back to 0 (the start), playing or paused. Load clears every pad.
--   acceptPress(at, now)                  -- the press time the server uses: at when 0 to Press.WindowSeconds old, else now
--   nudgeEndsAt(deck)                     -- when a held nudge is released at the latest, or nil
--   effectiveBpm(baseBpm, tempo, nudge)   -- baseBpm x (1 + tempo + nudge x Nudge.Bend): the deck's BPM as played at its speed,
--                                            nudge the deck's held nudge (-1, 0 or 1); the server and every client readout call it
--   sync(thisBpm, otherEffBpm, range)     -- the tempo fraction that matches the other deck at x1, x0.5 or x2 (first inside range), or nil
--   syncTempo(ownBpm, otherBpm, other)    -- SYNC's tempo for a deck: sync(ownBpm, the other deck's effectiveBpm from its track's own
--                                            otherBpm, Tempo.Range); nil when either track's BPM is unknown or none fits. The server and
--                                            the DJ's client both call it
--   stepTempo(tempo, direction, size)     -- one fader step up (1) or down (-1) of Tempo.Step or FineStep, on the step grid, clamped
--   keyLockPitch(speed)                   -- 1 / speed: the pitch shifter's setting that keeps the key
--   loopCount(loop, beats)                -- Loop.Short or Loop.Long: the beats an active loop spans on this grid, nil when none or neither
--   nearestBeat(beats, seconds)           -- (index, time) of the beat nearest seconds, or nil when there are none
--   crossfaderGains(x)                    -- (gain A, gain B), equal power: cos and sin of x x pi/2
--   phonesGain(level, makeup, knob)       -- PHONES' gain for a deck: the hall path's gain with the channel full and the crossfader
--                                            at its centre (Defaults.Crossfader): level (the track's asset volume) x makeup (the
--                                            key-lock makeup the Channel applies) x the centre gain x Audio.PhonesShare, times the
--                                            HEADPHONE LEVEL knob's share of its top (knob clamped to 0..Audio.HeadphoneLevel, over
--                                            it). A pre-fader cue: the channel fader and the crossfader's position don't enter it
--   hallDuck(knob?)                       -- the gain on the DJ's own local hall copy of a deck: 1 while PHONES is off for it (knob
--                                            nil), else 1 minus PHONES' share of the hall path's gain (phonesGain over it), at least
--                                            0. So ducked hall plus cue never pass the hall path's gain, coherent, and two cued decks
--                                            stay at the hall alone's level. Every other listener's copy has no PHONES, so it's 1
--   filter(knob)                          -- { mode = MixNames.Filter.*, cutoffHz? }: low-pass left of centre, high-pass right, Flat in the dead zone
--   eqDb(knob), eqGain(knob)              -- the EQ knob as dB (MinDb..MaxDb, 0 dB at CentreKnob), and as a linear gain (0 at the kill)
-- Tested by studio/services/ReplicatedStorage/DalbitMix/tests/deck_math.luau.
local MixBrakeRules = require("./MixBrakeRules")
local MixConfig = require("./MixConfig")
local MixGridRules = require("./MixGridRules")
local MixNames = require("./MixNames")
local MixScrubRules = require("./MixScrubRules")
local MixState = require("./MixState")

local Verb, Filter = MixNames.Verb, MixNames.Filter

type DeckState = MixState.DeckState
export type Change = {
	verb: MixNames.VerbName,
	value: number?,
	track: string?,
	beats: { number }?,
	pad: number?,
	duration: number?, -- the loaded track's length, for clamping a set
	brakeSeconds: number?, -- Brake and Play: the deck's full wind-down length (DeckMath.brakeSeconds)
	size: number?, -- Loop, JumpBack, JumpFwd: the picked MixConfig.Grid size in beats
	quantize: boolean?, -- Loop, JumpBack, JumpFwd, HotCueJump: snap to the beat grid (nil is off)
}
export type Patch = {
	track: string?,
	playing: boolean?,
	preview: boolean?,
	tempo: number?,
	nudge: number?,
	cue: number?,
	hotCues: { [number]: number }?,
	loop: MixState.Loop?,
	held: boolean?,
	resume: boolean?,
	scrubSerial: number?,
	scrubKind: string?,
	keyLock: boolean?,
	brakeBeats: number?,
	braked: boolean?,
	ramp: MixBrakeRules.Ramp?,
	settle: boolean?, -- the playhead moved or stopped on its own: the ramp and braked end
}
export type FilterSetting = { mode: MixNames.FilterMode, cutoffHz: number? }

local DeckMath = {}

local DB_PER_BEL = 20 -- amplitude ratio from dB
local LOOP_EPSILON = 1e-6 -- seconds: a loop of the grid's own spacing is this close to a fresh one

-- the speed a tempo fraction and a held nudge (-1, 0 or 1) play at, one rule for speed and effectiveBpm
local function rate(tempo: number, nudge: number): number
	return 1 + tempo + nudge * MixConfig.Nudge.Bend
end

function DeckMath.speed(deck: DeckState): number
	return rate(deck.tempo, deck.nudge)
end

-- the speed `deck` plays at t: its set speed under its wind-down or spin-up
function DeckMath.speedAt(deck: DeckState, t: number): number
	return DeckMath.speed(deck) * MixBrakeRules.factor(deck.ramp, t - deck.anchor)
end

-- whether the deck's audio still runs at t: playing, or winding down to a stop
function DeckMath.audible(deck: DeckState, t: number): boolean
	return deck.playing or MixBrakeRules.active(deck.ramp, t - deck.anchor)
end

-- the seconds a full wind-down or spin-up takes on this deck (brakeBeats at its effective BPM), nil when the BPM is unknown
function DeckMath.brakeSeconds(deck: DeckState, baseBpm: number?): number?
	if baseBpm == nil then
		return nil
	end
	return MixBrakeRules.length(deck.brakeBeats, DeckMath.effectiveBpm(baseBpm, deck.tempo, deck.nudge))
end

function DeckMath.position(deck: DeckState, t: number, duration: number?): number
	local ramp = deck.ramp
	if not deck.playing and ramp.seconds <= 0 then
		return deck.pos
	end
	local elapsed = t - deck.anchor
	local travel = if ramp.seconds > 0 then MixBrakeRules.distance(ramp, elapsed) else elapsed
	local p = deck.pos + travel * DeckMath.speed(deck)
	local loop = deck.loop
	if loop ~= nil and loop.length > 0 and p >= loop.start + loop.length then
		p = loop.start + (p - loop.start) % loop.length
	end
	if duration ~= nil and p > duration then
		p = duration
	end
	return math.max(p, 0)
end

function DeckMath.acceptPress(at: number, now: number): number
	local age = now - at
	if age >= 0 and age <= MixConfig.Press.WindowSeconds then
		return at
	end
	return now
end

function DeckMath.nudgeEndsAt(deck: DeckState): number?
	if deck.nudge == 0 then
		return nil
	end
	return deck.anchor + MixConfig.Nudge.MaxSeconds
end

function DeckMath.effectiveBpm(baseBpm: number, tempo: number, nudge: number): number
	return baseBpm * rate(tempo, nudge)
end

function DeckMath.sync(thisBpm: number, otherEffBpm: number, range: number): number?
	if thisBpm <= 0 or otherEffBpm <= 0 then
		return nil
	end
	for _, multiplier in MixConfig.Sync.Multipliers do
		local tempo = otherEffBpm * multiplier / thisBpm - 1
		if math.abs(tempo) <= range then
			return tempo
		end
	end
	return nil
end

function DeckMath.syncTempo(ownBpm: number?, otherBpm: number?, other: DeckState): number?
	if ownBpm == nil or otherBpm == nil then
		return nil
	end
	return DeckMath.sync(ownBpm, DeckMath.effectiveBpm(otherBpm, other.tempo, other.nudge), MixConfig.Tempo.Range)
end

local function clampTempo(tempo: number): number
	local range = MixConfig.Tempo.Range
	return math.clamp(tempo, -range, range)
end

function DeckMath.stepTempo(tempo: number, direction: number, size: number): number
	local steps = math.round(tempo / size) + (if direction >= 0 then 1 else -1)
	return clampTempo(steps * size)
end

function DeckMath.keyLockPitch(speed: number): number
	return 1 / speed
end

function DeckMath.nearestBeat(beats: { number }, seconds: number): (number?, number?)
	local count = #beats
	if count == 0 then
		return nil, nil
	end
	local lo, hi = 1, count
	while lo < hi do
		local mid = (lo + hi) // 2
		if beats[mid] < seconds then
			lo = mid + 1
		else
			hi = mid
		end
	end
	if lo > 1 and seconds - beats[lo - 1] <= beats[lo] - seconds then
		lo -= 1
	end
	return lo, beats[lo]
end

function DeckMath.crossfaderGains(x: number): (number, number)
	local angle = math.clamp(x, 0, 1) * math.pi / 2
	return math.cos(angle), math.sin(angle)
end

-- PHONES' gain as a share of the hall path's gain (the channel full, the crossfader at its centre)
local function cueShare(knob: number): number
	local audio = MixConfig.Audio
	return audio.PhonesShare * math.clamp(knob, 0, audio.HeadphoneLevel) / audio.HeadphoneLevel
end

function DeckMath.phonesGain(level: number, makeup: number, knob: number): number
	local centre = DeckMath.crossfaderGains(MixConfig.Defaults.Crossfader)
	return level * makeup * centre * cueShare(knob)
end

function DeckMath.hallDuck(knob: number?): number
	if knob == nil then
		return 1
	end
	return math.clamp(1 - cueShare(knob), 0, 1)
end

local function logSweep(fromHz: number, toHz: number, share: number): number
	return fromHz * (toHz / fromHz) ^ share
end

function DeckMath.filter(knob: number): FilterSetting
	local centre, dead = MixConfig.Defaults.Knob, MixConfig.Filter.DeadZone
	local offset = knob - centre
	if math.abs(offset) <= dead then
		return { mode = Filter.Flat, cutoffHz = nil }
	end
	local travel = centre - dead
	local share = math.clamp((math.abs(offset) - dead) / travel, 0, 1)
	local sweep = if offset < 0 then MixConfig.Filter.Lowpass else MixConfig.Filter.Highpass
	local mode: MixNames.FilterMode = if offset < 0 then Filter.Lowpass else Filter.Highpass
	return { mode = mode, cutoffHz = logSweep(sweep.OpenHz, sweep.ClosedHz, share) }
end

function DeckMath.eqDb(knob: number): number
	local eq = MixConfig.Eq
	local k = math.clamp(knob, 0, 1)
	if k >= eq.CentreKnob then
		return eq.MaxDb * (k - eq.CentreKnob) / (1 - eq.CentreKnob)
	end
	return eq.MinDb * (1 - k / eq.CentreKnob) ^ eq.CutExponent
end

function DeckMath.eqGain(knob: number): number
	local db = DeckMath.eqDb(knob)
	if db <= MixConfig.Eq.MinDb then
		return 0
	end
	return 10 ^ (db / DB_PER_BEL)
end

local function pick<T>(patched: T?, current: T): T
	if patched ~= nil then
		return patched
	end
	return current
end

-- A copy of the deck anchored at t on `pos`, with the patched fields changed (and its loop dropped when dropLoop).
local function moved(deck: DeckState, t: number, pos: number, patch: Patch, dropLoop: boolean?): DeckState
	local loop = patch.loop
	if loop == nil and dropLoop ~= true then
		loop = deck.loop
	end
	local settled = patch.settle == true
	local carried = if settled then MixBrakeRules.NoRamp else MixBrakeRules.rebase(deck.ramp, t - deck.anchor)
	local ramp = pick(patch.ramp, carried)
	return {
		track = pick(patch.track, deck.track),
		anchor = t,
		pos = pos,
		playing = pick(patch.playing, deck.playing),
		preview = pick(patch.preview, deck.preview),
		tempo = pick(patch.tempo, deck.tempo),
		nudge = pick(patch.nudge, deck.nudge),
		cue = pick(patch.cue, deck.cue),
		hotCues = pick(patch.hotCues, deck.hotCues),
		loop = loop,
		held = pick(patch.held, deck.held),
		resume = pick(patch.resume, deck.resume),
		scrubSerial = pick(patch.scrubSerial, deck.scrubSerial),
		scrubKind = pick(patch.scrubKind, deck.scrubKind),
		keyLock = pick(patch.keyLock, deck.keyLock),
		brakeBeats = pick(patch.brakeBeats, deck.brakeBeats),
		braked = if settled then false else pick(patch.braked, deck.braked),
		ramp = ramp,
		owner = deck.owner,
	}
end

-- The loop of `beats` beats from the beat nearest `pos`: its length is the track's own beat spacing there.
local function loopFrom(beats: { number }, pos: number, count: number): MixState.Loop?
	local index = DeckMath.nearestBeat(beats, pos)
	if index == nil then
		return nil
	end
	return MixGridRules.loopOf(beats, index, pos, count, true)
end

-- How many beats (Loop.Short or Loop.Long) an active loop spans on this beat grid: the one whose length a LOOP verb at the loop's own
-- start would set. nil when the deck has no loop or it matches neither.
function DeckMath.loopCount(loop: MixState.Loop?, beats: { number }): number?
	if loop == nil then
		return nil
	end
	for _, count in { MixConfig.Loop.Short, MixConfig.Loop.Long } do
		local made = loopFrom(beats, loop.start, count)
		if made ~= nil and math.abs(made.length - loop.length) <= LOOP_EPSILON then
			return count
		end
	end
	return nil
end

-- PLAY: a deck a BRAKE stopped spins back up over its brake length from where the wind-down left it; any other starts at once
local function play(deck: DeckState, t: number, pos: number, change: Change): DeckState
	local length = change.brakeSeconds
	if deck.braked and length ~= nil then
		local factor = MixBrakeRules.factor(deck.ramp, t - deck.anchor)
		return moved(deck, t, pos, {
			playing = true,
			preview = false,
			braked = false,
			ramp = MixBrakeRules.spinUp(factor, length),
		})
	end
	return moved(deck, t, pos, {
		playing = true,
		preview = false,
		braked = false,
		ramp = if deck.playing then nil else MixBrakeRules.NoRamp,
	})
end

-- BRAKE: a playing deck stops, winding down from its present factor over its brake length; a stopped one (or a CUE preview) is left
local function brake(deck: DeckState, t: number, pos: number, change: Change): (DeckState?, string?)
	if not deck.playing or deck.preview then
		return deck, nil
	end
	local length = change.brakeSeconds
	if length == nil then
		return nil, "Brake without a tempo"
	end
	local factor = MixBrakeRules.factor(deck.ramp, t - deck.anchor)
	return moved(deck, t, pos, { playing = false, braked = true, ramp = MixBrakeRules.windDown(factor, length) }), nil
end

-- the deck's own settings: KEY (value 1 on, 0 off) and the BRAKE length (one of MixConfig.Brake.Beats)
local function setting(deck: DeckState, t: number, pos: number, change: Change): (DeckState?, string?)
	local value = change.value
	if value == nil then
		return nil, change.verb .. " without a value"
	end
	if change.verb == Verb.KeyLock then
		return moved(deck, t, pos, { keyLock = value >= 0.5 }), nil
	elseif not MixBrakeRules.isBeats(value) then
		return nil, change.verb .. " with a length that is not offered"
	end
	return moved(deck, t, pos, { brakeBeats = value }), nil
end

local function transport(deck: DeckState, t: number, pos: number, change: Change): (DeckState?, string?)
	local verb = change.verb
	if verb == Verb.Play then
		return play(deck, t, pos, change), nil
	elseif verb == Verb.Pause then
		return moved(deck, t, pos, { playing = false, preview = false, settle = true }), nil
	elseif verb == Verb.Cue then
		if deck.playing then
			return moved(deck, t, deck.cue, { playing = false, preview = false, settle = true }), nil
		end
		return moved(deck, t, pos, { cue = pos }), nil
	elseif verb == Verb.CueHold then
		if deck.playing then
			return nil, "CUE hold while playing"
		end
		return moved(deck, t, deck.cue, { playing = true, preview = true, settle = true }), nil
	elseif verb == Verb.CueRelease then
		if not deck.preview then
			return nil, "CUE release with no preview"
		end
		return moved(deck, t, deck.cue, { playing = false, preview = false, settle = true }), nil
	end
	return nil, nil
end

-- The hot cue verbs: the pad's checked index, then the deck moved or its pad changed.
local function hotCue(deck: DeckState, t: number, pos: number, change: Change): (DeckState?, string?)
	local pad = change.pad
	if pad == nil or pad ~= math.floor(pad) or pad < 1 or pad > MixConfig.HotCue.Count then
		return nil, change.verb .. " without a pad in range"
	end
	local stored = deck.hotCues[pad]
	local clearing = change.verb == Verb.HotCueClear or change.verb == Verb.HotCueErase
	if clearing and stored == nil then
		return deck, nil
	end
	if change.verb == Verb.HotCueJump or (change.verb == Verb.HotCueClear and deck.playing) then
		if stored == nil then
			return nil, "HotCueJump on an empty pad"
		end
		if deck.preview then
			return nil, "HotCueJump during a CUE preview"
		end
		local target = stored
		if change.quantize == true and change.beats ~= nil then
			local _, snapped = DeckMath.nearestBeat(change.beats, stored)
			target = if snapped ~= nil then snapped else stored
		end
		return moved(deck, t, target, { settle = true }, true), nil
	end
	local cues: { [number]: number } = table.clone(deck.hotCues)
	if change.verb == Verb.HotCueSet then
		if deck.track == MixNames.Encoding.NoTrack then
			return nil, "HotCueSet on an empty deck"
		end
		cues[pad] = if change.duration ~= nil then math.min(pos, change.duration) else pos
	else
		cues[pad] = nil
	end
	return moved(deck, t, pos, { hotCues = cues }), nil
end

-- The beat grid verbs: a loop of the picked size, a loop halved or doubled, a jump of that many beats back or forward. The track's
-- beats and `size` (a MixConfig.Grid size) come in the change; QUANTIZE (change.quantize) snaps to the beat.
local function gridVerb(deck: DeckState, t: number, pos: number, change: Change): (DeckState?, string?)
	local verb, beats = change.verb, change.beats
	if verb == Verb.LoopHalve or verb == Verb.LoopDouble then
		local loop = deck.loop
		if loop == nil or beats == nil then
			return deck, nil
		end
		local resized = MixGridRules.resized(loop, beats, verb == Verb.LoopHalve)
		if resized == nil then
			return deck, nil
		end
		return moved(deck, t, pos, { loop = resized }), nil
	end
	local size = change.size
	if beats == nil or size == nil or not MixGridRules.validSize(size) then
		return nil, verb .. " without a beat list and a picked size"
	end
	local index = DeckMath.nearestBeat(beats, pos)
	if index == nil then
		return nil, verb .. " without a beat list and a picked size"
	end
	if verb == Verb.Loop then
		local loop = MixGridRules.loopOf(beats, index, pos, size, change.quantize == true)
		if loop == nil then
			return nil, verb .. " without a beat spacing"
		end
		return moved(deck, t, pos, { loop = loop }), nil
	end
	if deck.preview then
		return nil, verb .. " during a CUE preview"
	end
	local direction = if verb == Verb.JumpBack then -1 else 1
	local target = MixGridRules.jumpTarget(beats, index, pos, size, direction, change.quantize == true, change.duration)
	return moved(deck, t, target, { settle = true }, true), nil
end

local GRID_VERBS: { [string]: boolean } = {
	[Verb.Loop] = true,
	[Verb.LoopHalve] = true,
	[Verb.LoopDouble] = true,
	[Verb.JumpBack] = true,
	[Verb.JumpFwd] = true,
}

-- the verbs a held deck refuses: the transport and the playhead moves that would play it or leave the hold
local HELD_REFUSES: { [string]: boolean } = {
	[Verb.Play] = true,
	[Verb.Pause] = true,
	[Verb.Cue] = true,
	[Verb.CueHold] = true,
	[Verb.CueRelease] = true,
	[Verb.NudgeDown] = true,
	[Verb.NudgeUp] = true,
	[Verb.Loop4] = true,
	[Verb.Loop8] = true,
	[Verb.Loop] = true,
	[Verb.LoopHalve] = true,
	[Verb.LoopDouble] = true,
	[Verb.JumpBack] = true,
	[Verb.JumpFwd] = true,
	[Verb.HotCueJump] = true,
	[Verb.Brake] = true,
}

-- the scrub verbs: the hold, a step to the target, the release
local function scrub(deck: DeckState, t: number, pos: number, change: Change): (DeckState?, string?)
	local verb = change.verb
	if verb == Verb.ScrubHold then
		if deck.held then
			return deck, nil
		end
		return moved(deck, t, pos, {
			playing = false,
			preview = false,
			nudge = 0,
			held = true,
			resume = deck.playing and not deck.preview,
			settle = true,
		}, true),
			nil
	elseif not deck.held then
		return nil, verb .. " without a hold"
	elseif verb == Verb.ScrubRelease then
		return moved(deck, t, pos, { playing = deck.resume, held = false, resume = false, settle = true }), nil
	elseif change.value == nil then
		return nil, verb .. " without a value"
	end
	local target = MixScrubRules.clampTarget(change.value, change.duration)
	local kind = MixScrubRules.kind(target - pos, t - deck.anchor)
	if kind == MixNames.ScrubKind.None then
		return moved(deck, t, target, { settle = true }), nil
	end
	return moved(deck, t, target, { scrubSerial = deck.scrubSerial + 1, scrubKind = kind, settle = true }), nil
end

function DeckMath.reanchor(deck: DeckState, t: number, change: Change): (DeckState, string?)
	local verb = change.verb
	local pos = DeckMath.position(deck, t)
	if deck.held and HELD_REFUSES[verb] == true then
		return deck, verb .. " while the jog is held"
	end
	local result, refusal = transport(deck, t, pos, change)
	if result == nil and refusal == nil then
		if verb == Verb.ScrubHold or verb == Verb.ScrubRelease or verb == Verb.Scrub then
			result, refusal = scrub(deck, t, pos, change)
		elseif verb == Verb.Load then
			if change.track == nil then
				return deck, "Load without a track"
			end
			result = moved(deck, t, 0, {
				track = change.track,
				playing = false,
				preview = false,
				cue = 0,
				hotCues = {},
				held = false,
				resume = false,
				settle = true,
			}, true)
		elseif verb == Verb.Tempo or verb == Verb.Sync then
			if change.value == nil then
				return deck, verb .. " without a value"
			end
			result = moved(deck, t, pos, { tempo = clampTempo(change.value) })
		elseif verb == Verb.NudgeDown or verb == Verb.NudgeUp or verb == Verb.NudgeRelease then
			local direction = if verb == Verb.NudgeDown then -1 elseif verb == Verb.NudgeUp then 1 else 0
			result = moved(deck, t, pos, { nudge = direction })
		elseif verb == Verb.Loop4 or verb == Verb.Loop8 then
			local count = if verb == Verb.Loop4 then MixConfig.Loop.Short else MixConfig.Loop.Long
			local loop = if change.beats ~= nil then loopFrom(change.beats, pos, count) else nil
			if loop == nil then
				return deck, verb .. " without a beat list"
			end
			result = moved(deck, t, pos, { loop = loop })
		elseif GRID_VERBS[verb] == true then
			result, refusal = gridVerb(deck, t, pos, change)
		elseif verb == Verb.LoopExit then
			result = moved(deck, t, pos, {}, true)
		elseif verb == Verb.Brake then
			result, refusal = brake(deck, t, pos, change)
		elseif verb == Verb.KeyLock or verb == Verb.BrakeLength then
			result, refusal = setting(deck, t, pos, change)
		elseif verb == Verb.CueClear then
			result = moved(deck, t, pos, { cue = 0 })
		elseif
			verb == Verb.HotCueSet
			or verb == Verb.HotCueJump
			or verb == Verb.HotCueClear
			or verb == Verb.HotCueErase
		then
			result, refusal = hotCue(deck, t, pos, change)
		else
			return deck, "not a transport change: " .. verb
		end
	end
	if result == nil then
		return deck, refusal
	end
	return result, nil
end

return table.freeze(DeckMath)
