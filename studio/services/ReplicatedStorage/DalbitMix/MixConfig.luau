--!strict
-- MixConfig: every number of the hall player DJ, frozen, each with its reason (docs/detail-notes/61/dj-workflow.md and
-- brief 61 items 77 to 93). Pure Luau, no Roblox API; requires MixNames only. Seconds are seconds, fractions are shares
-- (0.01 is 1%), knobs run 0..1. "proposal" marks a value the doc itself calls a proposal, which waits for the user's look.
-- Values another system owns are read through houseFadeSeconds and idleSeconds, never copied.
--   Press       WindowSeconds (a press older than this at the server falls back to the receipt time)
--   Listener    CheckSeconds, SeekSeconds, BandSeconds, BendMax, SkewSeconds (a listener's copy against the state), BufferSeconds (how far
--               behind the DJ a listener plays, ListenerClock's; a runtime value the show compiler doesn't read)
--   Fade        Seconds (MixFadeRules: the micro-fade around each discontinuity of a deck)
--   Tempo       Range, Step, FineStep, TouchStep; Nudge: Bend, MaxSeconds; Sync: Multipliers (tried in order)
--   Grid        Sizes, DefaultSize (the size picker, beats), MinLoopBeats, MaxLoopBeats (HALVE and DOUBLE's limits), Quantize (its default)
--   Loop        Short, Long (beats); HotCue: Count (pads per deck), ClearHoldSeconds; Load: ReplaceSeconds, GapSeconds, TimeoutSeconds, FailedSeconds
--   Eq          MinDb, MaxDb, CentreKnob, CutExponent, Bands (centre Hz of low, mid, high)
--   Filter      DeadZone, Lowpass and Highpass (OpenHz, ClosedHz)
--   Defaults    Knob, Fader, Crossfader, Tempo
--   Turn        Songs, OnAirSeconds, CapExtraSeconds, CapFallbackTrackSeconds, Fills (a second fill ends the turn)
--   Line        CallUpSeconds, MissesBeforeDrop, OutOfHallSeconds
--   Vote        Seconds, MajorityShare (more than), MinYes, MinVoters, NotBeforeSeconds, BarSeconds, ResultSeconds
--   B2b         InviteSeconds, GuestOffsetStuds, DeclinesBlock
--   Silence     Audible, FillSeconds, PauseGraceSeconds, CutGapSeconds
--   OnAir       FaderFloor, GainFloor (MixAirRule: a deck is on air above both)
--   Takeback    FlatBars, BeatsPerBar, ChannelSeconds, OtherFadeSeconds, HandLeadSeconds
--   Afk         StandRadiusStuds
--   Handover    RearStuds
--   Rate        TransportPerSecond, TransportWindowSeconds, ControlHz, ControlPerSecond, JoinLeaveSeconds, InviteGapSeconds
--   Request     MaxTrackKeyLength
--   Scrub       ChopSpeed, BackspinSpeed, ToleranceSeconds, FollowPerSecond, JumpSeconds, ChopVolumeShare, OneShotVolume, BackspinAssetId, ChopAssetId
--   Keys        the key table: Deck (per deck, by verb), Crossfader (Left, Right, TapTravel, HoldSeconds), FineScale
--   Input       KnobPixels, TouchTarget, TabsBelowHeight, StickSeconds
--   Wave        WindowSeconds, WindowBars, PlayheadShare, OverviewBars, StateHz, CurveHopSeconds, Colors (Low, Mid; RGB 0..255)
--   Judge       SampleSeconds, HoldSeconds, Tempo/Beats/Phrase/Bass/Silence/Length (the clean measures), Smooth (the looser ones), Cut
--   Rating      ShowSeconds; Set: GreatCleanBlends
--   Crowd       RadiusStuds, StaggerSeconds
--   KeyLock     Enabled (each deck's KEY starts as this), MakeupDb, WindowSize (an Enum.AudioWindowSize name, the same on both decks)
--   Brake       Beats (the lengths BRAKE offers, in beats), DefaultBeats, MinRate (the slowest PlaybackSpeed of a wind-down), StepSeconds (the engine's tick while a deck winds)
--   Audio       HallZone (the Kit.Sound.Playlists zone the mix replaces), FilterQ, FilterTypes (Enum.AudioFilterType names),
--               EqMid (the equalizer's mid band, Hz), HeadphoneLevel (the HEADPHONE LEVEL knob's start and
--               top), PhonesShare (PHONES at the knob's top as a share of the deck's hall path level, DeckMath.phonesGain)
--   Lights      the hall lights' numbers (HallPulseRules, HallPulse): gate, level smoothing, pulse height and decay, lift envelope, brightness shares
-- ModuleScript at ReplicatedStorage.DalbitMix.MixConfig. Tested by studio/services/ReplicatedStorage/DalbitMix/tests/mix_names.luau, deck_math.luau and mix_audio_rules.luau.
local MixNames = require("./MixNames")

local Verb, Deck = MixNames.Verb, MixNames.Deck

export type Rgb = { r: number, g: number, b: number }
export type DeckKeys = { [string]: string }
export type ScrubConfig = {
	ChopSpeed: number,
	BackspinSpeed: number,
	ToleranceSeconds: number,
	FollowPerSecond: number,
	JumpSeconds: number,
	ChopVolumeShare: number,
	OneShotVolume: number,
	BackspinAssetId: number?,
	ChopAssetId: number?,
}
export type MixConfig = {
	Press: { WindowSeconds: number },
	Listener: {
		CheckSeconds: number,
		SeekSeconds: number,
		BandSeconds: number,
		BendMax: number,
		SkewSeconds: number,
		BufferSeconds: number,
	},
	Fade: { Seconds: number },
	Tempo: { Range: number, Step: number, FineStep: number, TouchStep: number },
	Nudge: { Bend: number, MaxSeconds: number },
	Sync: { Multipliers: { number } },
	Grid: { Sizes: { number }, DefaultSize: number, MinLoopBeats: number, MaxLoopBeats: number, Quantize: boolean },
	Loop: { Short: number, Long: number },
	Brake: { Beats: { number }, DefaultBeats: number, MinRate: number, StepSeconds: number },
	HotCue: { Count: number, ClearHoldSeconds: number },
	Load: { ReplaceSeconds: number, GapSeconds: number, TimeoutSeconds: number, FailedSeconds: number },
	Eq: { MinDb: number, MaxDb: number, CentreKnob: number, CutExponent: number, Bands: { number } },
	Filter: {
		DeadZone: number,
		Lowpass: { OpenHz: number, ClosedHz: number },
		Highpass: { OpenHz: number, ClosedHz: number },
	},
	Defaults: { Knob: number, Fader: number, Crossfader: number, Tempo: number },
	Turn: {
		Songs: number,
		OnAirSeconds: number,
		CapExtraSeconds: number,
		CapFallbackTrackSeconds: number,
		Fills: number,
	},
	Line: { CallUpSeconds: number, MissesBeforeDrop: number, OutOfHallSeconds: number },
	Vote: {
		Seconds: number,
		MajorityShare: number,
		MinYes: number,
		MinVoters: number,
		NotBeforeSeconds: number,
		BarSeconds: number,
		ResultSeconds: number,
	},
	B2b: { InviteSeconds: number, GuestOffsetStuds: number, DeclinesBlock: number },
	Silence: { Audible: number, FillSeconds: number, PauseGraceSeconds: number, CutGapSeconds: number },
	OnAir: { FaderFloor: number, GainFloor: number },
	Takeback: {
		FlatBars: number,
		BeatsPerBar: number,
		ChannelSeconds: number,
		OtherFadeSeconds: number,
		HandLeadSeconds: number,
	},
	Afk: { StandRadiusStuds: number },
	Handover: { RearStuds: number },
	Rate: {
		TransportPerSecond: number,
		TransportWindowSeconds: number,
		ControlHz: number,
		ControlPerSecond: number,
		JoinLeaveSeconds: number,
		InviteGapSeconds: number,
	},
	Request: { MaxTrackKeyLength: number },
	Scrub: ScrubConfig,
	Keys: {
		Deck: { [string]: DeckKeys },
		Crossfader: { Left: string, Right: string, TapTravel: number, HoldSeconds: number },
		FineScale: number,
	},
	Input: {
		KnobPixels: number,
		TouchTarget: number,
		TabsBelowHeight: number,
		StickSeconds: number,
	},
	Wave: {
		WindowSeconds: number,
		WindowBars: number,
		PlayheadShare: number,
		OverviewBars: number,
		StateHz: number,
		CurveHopSeconds: number,
		Colors: { Low: Rgb, Mid: Rgb },
	},
	Judge: {
		SampleSeconds: number,
		HoldSeconds: number,
		Tempo: { Share: number, DriftBeats: number, DriftWindowBeats: number },
		Beats: { MeanMs: number, WorstMs: number },
		Phrase: { Beats: number, Units: { number } },
		Bass: { Level: number, MaxBeats: number },
		Silence: { MaxSeconds: number },
		Length: { MinBeats: number },
		Smooth: { TempoShare: number, MeanMs: number, MaxMissed: number, MinBeats: number },
		Cut: { GridMs: number },
	},
	Rating: { ShowSeconds: number },
	Set: { GreatCleanBlends: number },
	Crowd: { RadiusStuds: number, StaggerSeconds: number },
	KeyLock: { Enabled: boolean, MakeupDb: number, WindowSize: string },
	Audio: {
		HallZone: string,
		FilterQ: number,
		FilterTypes: { Lowpass: string, Highpass: string },
		EqMid: { Min: number, Max: number },
		HeadphoneLevel: number,
		PhonesShare: number,
	},
	Lights: {
		GateRadius: number,
		FadeSeconds: number,
		BassPercentile: number,
		LevelRelease: number,
		ReduceAttack: number,
		ReduceRelease: number,
		GapHoldSeconds: number,
		GapFallSeconds: number,
		HeightBase: number,
		HeightLevel: number,
		DecayBeats: number,
		StepSlack: number,
		LevelShare: number,
		DriveShare: number,
		StripDrive: number,
		PanelLift: number,
		HoldBars: number,
		FallBars: number,
		LiftRiseBeats: number,
		RunRiseBeats: number,
		RunStepBeats: number,
		ReduceLiftSeconds: number,
		HouseScale: number,
		WriteStep: number,
		GateCheckSeconds: number,
		StreamWarnSeconds: number,
	},
	houseFadeSeconds: (decks: { Fade: { Default: number } }) -> number,
	idleSeconds: (work: { IdleSeconds: number }) -> number,
}

local TEMPO_RANGE = 0.08 -- item 62: the tempo fader's reach, as on a CDJ's default range
local TEMPO_STEP = 0.0005 -- 0.05% a step
local CONTROL_HZ = 10 -- a held control sends this often, latest value wins
local CROSSFADER_TAP_STEPS = 16 -- a tap moves the crossfader 1/16 of its travel
local FINE_SCALE = 0.25 -- Ctrl or Cmd drags and holds, and LB on a pad, move at a quarter of the rate
local LONG_TRACK_SECONDS = 300 -- the stand-in for the longest hall track until the analysis gives its length (5 minutes)

-- The house crossfade that takes the music back is the decks' own (WorkConfig.Decks.Fade.Default); passed WorkConfig.Decks.
local function houseFadeSeconds(decks: { Fade: { Default: number } }): number
	return decks.Fade.Default
end

-- The AFK clock is the shift book's (WorkConfig.IdleSeconds); passed WorkConfig.
local function idleSeconds(work: { IdleSeconds: number }): number
	return work.IdleSeconds
end

local function keysOf(pairs: { { string } }): DeckKeys
	local out: DeckKeys = {}
	for _, pair in pairs do
		out[pair[1]] = pair[2]
	end
	return table.freeze(out)
end
local DECK_KEYS: { [string]: DeckKeys } = {}
DECK_KEYS[Deck.A] = keysOf({ { Verb.Cue, "Z" }, { Verb.Play, "X" }, { Verb.NudgeDown, "C" }, { Verb.NudgeUp, "V" } })
DECK_KEYS[Deck.B] =
	keysOf({ { Verb.NudgeDown, "N" }, { Verb.NudgeUp, "M" }, { Verb.Cue, "Comma" }, { Verb.Play, "Period" } })
table.freeze(DECK_KEYS)

local MixConfig: MixConfig = {
	Press = table.freeze({
		WindowSeconds = 0.3, -- a press 0 to 0.3 s old keeps its stamp, so a bad ping still lands on the heard beat
	}),
	Listener = table.freeze({
		CheckSeconds = 0.25, -- each client compares its copy with the state this often
		SeekSeconds = 0.08, -- 80 ms off: seek
		BandSeconds = 0.01, -- 10 ms to 80 ms: bend the speed; within 10 ms: leave it
		BendMax = 0.01, -- the bend is at most 1% (about 10 ms gained a second)
		SkewSeconds = 0.02, -- the goal: decks within 20 ms of each other on every client, under the 20 to 30 ms where kicks flam
		BufferSeconds = 0.2, -- listeners play 0.2 s behind the DJ, so a late update becomes a bend rather than a skip (0 for the DJ)
	}),
	Fade = table.freeze({
		Seconds = 0.008, -- a few ms: long enough to remove the click of a seek, start or stop, too short to hear as a dip
	}),
	Tempo = table.freeze({
		Range = TEMPO_RANGE,
		Step = TEMPO_STEP,
		FineStep = 0.0002, -- 0.02% fine
		TouchStep = TEMPO_STEP, -- TEMPO - and + on touch: item 85, 0.05% a step
	}),
	Nudge = table.freeze({
		Bend = 0.04, -- a held nudge bends the speed by 4%
		MaxSeconds = 2, -- and is released after 2 s at most
	}),
	Sync = table.freeze({ Multipliers = table.freeze({ 1, 0.5, 2 }) }), -- SYNC tries the same, half and double tempo, in this order
	-- the beat grid's size picker (shared by LOOP and the jump arrows), in beats; a loop halves and doubles within the limits;
	-- QUANTIZE starts on and snaps loops, jumps and cue recalls to the beat
	Grid = table.freeze({
		Sizes = table.freeze({ 1, 2, 4, 8, 16 }),
		DefaultSize = 4,
		MinLoopBeats = 0.25,
		MaxLoopBeats = 32,
		Quantize = true,
	}),
	Loop = table.freeze({ Short = 4, Long = 8 }), -- LOOP 4 and LOOP 8, in beats
	-- BRAKE (brief 61 item 213): the lengths it winds a deck down over, and PLAY spins it back up over, in beats of the deck's
	-- effective BPM. MinRate keeps PlaybackSpeed off 0 while a deck winds; StepSeconds is how often the engine re-sets the rate
	-- then (proposal: about two frames at 60 Hz)
	Brake = table.freeze({
		Beats = table.freeze({ 0.5, 1, 2, 4 }),
		DefaultBeats = 1,
		MinRate = 0.05,
		StepSeconds = 0.03,
	}),
	-- 4 pads per deck, set at the playhead and not snapped to the beat (cues are not snapped); the user chose a row of pads (item 115)
	-- ClearHoldSeconds: a touch long press clears a pad on a paused deck (item 115); Ctrl/Cmd-click and LB+A are the other gestures
	HotCue = table.freeze({ Count = 4, ClearHoldSeconds = 0.5 }),
	Load = table.freeze({
		ReplaceSeconds = 2, -- LOAD AGAIN TO REPLACE shows 2 s, and a second press inside it loads over an audible deck (item 93)
		GapSeconds = 2, -- the most one deck loads: once per 2 s
		TimeoutSeconds = 10, -- a track still not ready this long after it was set has failed to load
		FailedSeconds = 4, -- LOAD FAILED shows this long in the deck's name row (the States board)
	}),
	Eq = table.freeze({
		MinDb = -80, -- the kill
		MaxDb = 6, -- proposal: the top, as on club mixers (the player's range reaches +10)
		CentreKnob = 0.5, -- 0 dB
		CutExponent = 2, -- proposal: the cut half of the knob follows (1 - knob / centre) ^ 2, so a quarter turn is already deep
		Bands = table.freeze({ 100, 1000, 8000 }), -- centre Hz of the low, mid and high bands: the judge folds EQ and filter at these
	}),
	Filter = table.freeze({
		DeadZone = 0.05, -- flat within 5% of the knob's centre
		-- Shut means silent (doc section 3): the sweep runs past every band centre in Eq.Bands (100 Hz, 1 kHz, 8 kHz), so a fully
		-- closed filter leaves each band only the square-law pass (cutoff / centre)^2 or its mirror, far under the audible level.
		Lowpass = table.freeze({ OpenHz = 20000, ClosedHz = 20 }), -- proposal: left of centre, log sweep from open to closed
		Highpass = table.freeze({ OpenHz = 20, ClosedHz = 20000 }), -- proposal: right of centre
	}),
	Defaults = table.freeze({ Knob = 0.5, Fader = 1, Crossfader = 0.5, Tempo = 0 }),
	Turn = table.freeze({
		Songs = 3, -- item 77: a turn is 3 songs
		OnAirSeconds = 30, -- a song counts once its deck has been the louder one this long
		CapExtraSeconds = 180, -- the turn cap with a line waiting: songs x the longest track + 3 minutes of blends
		CapFallbackTrackSeconds = LONG_TRACK_SECONDS,
		Fills = 2, -- the second house fill in one turn ends it softly
	}),
	Line = table.freeze({
		CallUpSeconds = 45, -- a called-up player's window: the far corner is about 11 s away
		MissesBeforeDrop = 2, -- the first miss sends you to the back, the second drops you
		OutOfHallSeconds = 60, -- a place holder out of the music area this long loses every place they hold (MixLinePresence)
	}),
	Vote = table.freeze({
		Seconds = 30,
		MajorityShare = 0.5, -- more than this share of the voters
		MinYes = 3,
		MinVoters = 3, -- fewer eligible voters and SKIP DJ is not offered
		NotBeforeSeconds = 120, -- a vote may start from the 2-minute mark
		BarSeconds = 900, -- a passed vote bars the DJ for 15 minutes
		ResultSeconds = 3, -- DJ SKIPPED or VOTE FAILED shows this long
	}),
	B2b = table.freeze({
		InviteSeconds = 20, -- one invite pending at a time, expiring after this
		GuestOffsetStuds = 3, -- the guest stands this far to the side of DJ_SPOT
		DeclinesBlock = 2, -- two declines block that pair for the turn
	}),
	Silence = table.freeze({
		Audible = 0.1, -- a deck's level above this is audible
		FillSeconds = 4, -- this long under it and the house fills
		PauseGraceSeconds = 30, -- after a DJ's PAUSE (or a CUE that stops a playing deck) the house waits this long before it fills: one 16-bar phrase at the hall's tempo
		CutGapSeconds = 1, -- an incoming deck within this of the outgoing going silent is a cut
	}),
	OnAir = table.freeze({
		FaderFloor = 0.05, -- a channel fader at or under this is down: the deck is not on air
		GainFloor = 0.05, -- a crossfader gain for the deck at or under this is a cut: the deck is not on air
	}),
	Takeback = table.freeze({
		FlatBars = 2, -- a house-held deck's EQ, filter and loop go flat over this many bars
		BeatsPerBar = 4, -- a bar of the hall's house and lounge tracks, for the flat time
		ChannelSeconds = 4, -- its channel and the crossfader come to it over this long
		OtherFadeSeconds = 4, -- the other deck fades out in the same time (a passed skip vote too)
		HandLeadSeconds = 1, -- Playlists.hand: deck A takes over at a server time this far ahead
	}),
	Afk = table.freeze({ StandRadiusStuds = 12 }), -- a deck on air with its owner this close to DJ_SPOT stamps the idle clock
	-- at a handover the outgoing DJ and guest step this far back from their places, off the plinth's rear edge onto the hall floor
	-- between it and the south glass (Plan.DJ_BASE, Plan.GLASS_IN), so the incoming DJ has DJ_SPOT to themselves
	Handover = table.freeze({ RearStuds = 2.5 }),
	Rate = table.freeze({
		TransportPerSecond = 8,
		TransportWindowSeconds = 1, -- the rolling window TransportPerSecond counts over: its "per second"
		ControlHz = CONTROL_HZ,
		ControlPerSecond = 30,
		JoinLeaveSeconds = 3,
		InviteGapSeconds = 10,
	}),
	Request = table.freeze({ MaxTrackKeyLength = 64 }),
	-- the jog's top scrub (brief 61 items 205 to 208). Speeds are rewind speeds as multiples of normal play (song seconds moved
	-- backward per second of the hand's time): a backward step at or over BackspinSpeed plays the backspin sound, one at or over
	-- ChopSpeed a short quiet chop, a slower one is silent. ToleranceSeconds: the DJ's predicted position is kept while it is
	-- within this of the published one (MixScrubPredict). The two asset ids are nil until the sounds are uploaded or chosen:
	-- nil plays nothing and raises no error.
	Scrub = table.freeze({
		ChopSpeed = 0.45,
		BackspinSpeed = 4.5,
		ToleranceSeconds = 0.05,
		FollowPerSecond = 12, -- a listener's shown position closes this share of its gap to the published one each second
		JumpSeconds = 1.5, -- a gap over this is a jump (a hot cue, a load), not a drag: it snaps
		ChopVolumeShare = 0.4, -- a chop plays this share of OneShotVolume
		OneShotVolume = 0.8,
		BackspinAssetId = 78686973939594,
		ChopAssetId = 82213595634202,
	}),
	Keys = table.freeze({
		Deck = DECK_KEYS,
		Crossfader = table.freeze({
			Left = "F",
			Right = "G",
			TapTravel = 1 / CROSSFADER_TAP_STEPS,
			HoldSeconds = 0.8, -- a hold moves the full travel in this long
		}),
		FineScale = FINE_SCALE,
	}),
	Input = table.freeze({
		KnobPixels = 200, -- a mouse drag turns a knob fully over this many pixels, whatever its drawn size
		TouchTarget = 44, -- the smallest touch target, in pixels
		TabsBelowHeight = 640, -- below this screen height the panel splits into DECK A, MIXER, DECK B (item 129: the full panel
		-- never scales below 1, so 12 px text and 44 px targets hold); the width threshold is MixPanelLayout.fullMinWidth
		StickSeconds = 1, -- a pad's right stick moves a control its full travel in this long
	}),
	Wave = table.freeze({
		WindowSeconds = 16,
		WindowBars = 64,
		PlayheadShare = 1 / 3, -- the playhead a third of the way in
		OverviewBars = 128,
		StateHz = CONTROL_HZ, -- deck state drives the waveform at 10 Hz
		CurveHopSeconds = 0.25, -- the hall analysis's curve spacing
		-- the DJ waveforms' three bands (the user, brief 61 item 116): LOW #3D7BFF, MID #F2A43A; HIGH is the house Led
		-- (Kit.Display.Led), passed in by the caller so no colour is copied here
		Colors = table.freeze({
			Low = table.freeze({ r = 0x3D, g = 0x7B, b = 0xFF }),
			Mid = table.freeze({ r = 0xF2, g = 0xA4, b = 0x3A }),
		}),
	}),
	Judge = table.freeze({
		SampleSeconds = 0.25,
		-- a level change must hold this long to count: a blend closes, a blend whose incoming deck falls away is dropped, and
		-- the louder deck changes. It is in seconds, not beats or bars, because a deck may have no tempo (a track with no
		-- analysis, an empty deck), so no beat clock is sure to exist; two beats at 120 BPM
		HoldSeconds = 1,
		Tempo = table.freeze({ Share = 0.005, DriftBeats = 0.1, DriftWindowBeats = 16 }),
		Beats = table.freeze({ MeanMs = 25, WorstMs = 50 }),
		Phrase = table.freeze({ Beats = 1, Units = table.freeze({ 32, 16 }) }), -- 16-beat units count: lounge house may be noisy
		Bass = table.freeze({ Level = 0.5, MaxBeats = 4 }), -- both basses above Level for at most this many beats allows the swap
		Silence = table.freeze({ MaxSeconds = 1 }),
		Length = table.freeze({ MinBeats = 16 }),
		Smooth = table.freeze({ TempoShare = 0.015, MeanMs = 60, MaxMissed = 1, MinBeats = 4 }),
		Cut = table.freeze({ GridMs = 60 }), -- a cut within this of the outgoing grid's continuation, on a phrase line, is SMOOTH
	}),
	Rating = table.freeze({ ShowSeconds = 4 }),
	Set = table.freeze({ GreatCleanBlends = 2 }), -- GREAT SET: every blend good and at least this many CLEAN
	Crowd = table.freeze({ RadiusStuds = 40, StaggerSeconds = 1.5 }),
	KeyLock = table.freeze({
		Enabled = true, -- the user, brief 61 items 111 and 214: every deck's KEY starts on
		MakeupDb = 2.4, -- the shifter measured 2.34 to 2.45 dB quiet at 8% off speed; applied only while a deck's speed is not 1 (at 1 the shifter sits at Pitch 1, transparent within 0.04 dB)
		WindowSize = "Medium", -- one window on both decks, so their delays are equal (the spike's setting)
	}),
	Audio = table.freeze({
		HallZone = "Dj", -- the hall's Kit.Sound.Playlists zone: the mix goes to the targets its player is wired to
		FilterQ = 0.707, -- proposal: a flat-passband filter (Butterworth)
		FilterTypes = table.freeze({ Lowpass = "Lowpass12dB", Highpass = "Highpass12dB" }), -- proposal: a 12 dB slope
		EqMid = table.freeze({ Min = 400, Max = 4000 }), -- proposal: the mid band between the low and high shelves
		HeadphoneLevel = 1, -- the HEADPHONE LEVEL knob's top, where it starts when the DJ turns PHONES on
		-- at the knob's top the DJ hears half cue and half hall copy (the user, brief 61 item 194.2: "Headphones at most
		-- half"); the hall copy ducks by the same share (DeckMath.hallDuck), so cue plus hall never pass the hall alone
		PhonesShare = 0.5,
	}),
	Lights = table.freeze({
		GateRadius = 120, -- studs from DJ_FRONT
		FadeSeconds = 1, -- the gate's fade in and out
		BassPercentile = 0.95,
		LevelRelease = 1, -- seconds, L's one-pole release
		ReduceAttack = 1, -- reduce motion: L's attack and release
		ReduceRelease = 2,
		GapHoldSeconds = 2,
		GapFallSeconds = 1,
		HeightBase = 0.5, -- a pulse's height: weight x (HeightBase + HeightLevel x L)
		HeightLevel = 0.5,
		DecayBeats = 0.25, -- the pulse's e-fold
		StepSlack = 3, -- a beat step over this many frame-times of the deck's own pace is a jump, not play
		LevelShare = 0.25, -- a can's brightness: Rest + LevelShare x L + DriveShare x drive
		DriveShare = 0.35,
		StripDrive = 0.4, -- a strip's transparency falls by this x drive
		PanelLift = 0.5, -- a hanji panel's brightness: +50% at the phrase lift's top
		HoldBars = 1, -- the phrase lift
		FallBars = 1,
		LiftRiseBeats = 1, -- a fixture's rise, at least 1/FLASH_CALM_RATE
		RunRiseBeats = 0.5, -- a kerb segment's rise
		RunStepBeats = 0.5, -- each kerb segment starts this many beats after the one before
		ReduceLiftSeconds = 2, -- reduce motion: the lift's rise and fall
		HouseScale = 0.5, -- the house track's heights
		WriteStep = 0.02, -- a value is written when it moved this share of its range
		GateCheckSeconds = 0.5, -- how often the player's place is checked against the gate (it has no event)
		StreamWarnSeconds = 30, -- one warning after this long inside the hall gate with no fixture streamed in
	}),
	houseFadeSeconds = houseFadeSeconds,
	idleSeconds = idleSeconds,
}

return table.freeze(MixConfig)
