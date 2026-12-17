--!strict
-- MixAudioRules: what each client's copy of the hall mix should sound like, pure (values passed in, no Roblox API); requires
-- DeckMath, MixBrakeRules, MixConfig, MixNames and MixState (types). The audio runtime (MixEngine) applies these and owns nothing else about
-- the maths. Every number is MixConfig's (Listener, KeyLock, Filter, Eq, Audio).
--   MixAudioRules.targets(state, t, durations, listener?)  -- { [deck]: DeckTarget } for the decoded state at time t (a listener's clock is
--       -- ListenerClock's; with listener true no playhead is placed before its deck's anchor, ListenerClock.floorAtAnchor). durations holds
--                                                  each deck's track length (nil or absent: position isn't held at the end).
--                                                  A DeckTarget: track, playing (the deck plays or is winding down to a BRAKE's stop), position,
--                                                  speed (the state's, nudge included), factor (its wind-down or spin-up share of
--                                                  that speed at t, MixBrakeRules), ramping (the factor is still moving: the
--                                                  runtime re-sets the rate each Brake.StepSeconds), keyLock (the deck's KEY),
--                                                  eq (lowDb, midDb, highDb), lowpass and highpass (bypass, hz), fader (the
--                                                  channel knob as a volume) and crossGain (the crossfader's gain for the deck).
--   MixAudioRules.sync(localPosition, target)   -- the decision for one deck's copy: action Seek (error over Listener.SeekSeconds
--                                                  while playing: set TimePosition to seekTo), Bend (Listener.BandSeconds to
--                                                  SeekSeconds: bend multiplies the speed by 1 minus or plus Listener.BendMax
--                                                  against the error) or Hold; errorMs is local minus target in ms. A paused deck
--                                                  seeks when more than BandSeconds off and never bends.
--   MixAudioRules.playback(target, decision, level) -- what the deck's nodes are set to: rate (PlaybackSpeed: the speed, the bend and the
--                                                  factor, never under Brake.MinRate), pitch (the key-lock shifter: 1 over the speed
--                                                  and bend, not the factor, when the deck's KEY is on and that is not 1, else 1, so a
--                                                  BRAKE still drops the pitch with KEY on), makeupGain (KeyLock.MakeupDb as a gain
--                                                  while KEY is on and the state's speed is not 1, else 1) and volume (channel fader x
--                                                  makeupGain x level)
--   MixAudioRules.loadFailed(startedAt, known, now), MixAudioRules.loadStatus(startedAt, failedAt, ready, now)  -- a set track that did not become ready; the
--                                                  MixNames.LoadStatus word the panel shows (Failed for Load.FailedSeconds), nil when none
--   MixAudioRules.routeIntact(samePlayer, alive) -- whether the crossfaders' output wires still stand: the hall player is the one
--                                                  they were wired for and the outputs (alive: one flag per output, still
--                                                  parented) are non-empty and all alive. No outputs is never intact, so the
--                                                  runtime asks again until the hall player's wires replicate.
--   MixAudioRules.Action, MixAudioRules.Names   -- the decision names; the instance, attribute and tag names the runtime uses
-- Tested by studio/services/ReplicatedStorage/DalbitMix/tests/mix_audio_rules.luau.
local DeckMath = require("./DeckMath")
local ListenerClock = require("./ListenerClock")
local MixBrakeRules = require("./MixBrakeRules")
local MixConfig = require("./MixConfig")
local MixNames = require("./MixNames")
local MixState = require("./MixState")

local MS_PER_SECOND = 1000
local DB_PER_BEL = 20 -- amplitude ratio from dB

export type Pass = { bypass: boolean, hz: number }
export type EqDb = { lowDb: number, midDb: number, highDb: number }
export type DeckTarget = {
	track: string,
	playing: boolean,
	position: number,
	speed: number,
	factor: number,
	ramping: boolean,
	keyLock: boolean,
	eq: EqDb,
	lowpass: Pass,
	highpass: Pass,
	fader: number,
	crossGain: number,
}
export type Decision = { action: string, seekTo: number?, bend: number, errorMs: number }
export type Playback = { rate: number, pitch: number, makeupGain: number, volume: number }

local Action = table.freeze({ Seek = "Seek", Bend = "Bend", Hold = "Hold" })

local Names = table.freeze({
	Container = "HallMixAudio", -- the folder under SoundService that holds the client's copy of the chain
	LoadAttribute = "MixLoad", -- on the local Player: MixLoad_<deck>, the MixNames.LoadStatus word while loading or failed
	ErrorAttribute = "MixErrorMs", -- on the local Player: MixErrorMs_<deck>, local TimePosition minus target, in ms
	PhonesAttribute = "MixPhones", -- on the local Player: MixPhones_<deck> (a boolean) and MixPhonesLevel_<deck> (0..1)
	PhonesLevelAttribute = "MixPhonesLevel",
	Node = table.freeze({
		Player = "Player",
		Shifter = "Shifter",
		Equalizer = "Equalizer",
		Lowpass = "Lowpass",
		Highpass = "Highpass",
		Channel = "Channel",
		Crossfader = "Crossfader",
		Phones = "Phones",
		PhonesOut = "PhonesOut",
	}),
})

local MixAudioRules = { Action = Action, Names = Names }

local function passOf(setting: DeckMath.FilterSetting, mode: string, openHz: number): Pass
	if setting.mode == mode and setting.cutoffHz ~= nil then
		return { bypass = false, hz = setting.cutoffHz }
	end
	return { bypass = true, hz = openHz }
end

local function channelTarget(
	id: string,
	state: MixState.MixState,
	t: number,
	durations: { [string]: number },
	gains: { [string]: number },
	listener: boolean
): DeckTarget
	local deck, channel = state.decks[id], state.channels[id]
	local setting = DeckMath.filter(channel.filter)
	local at = ListenerClock.floorAtAnchor(t, deck.anchor, listener)
	return {
		track = deck.track,
		playing = (not listener or t >= deck.anchor) and DeckMath.audible(deck, at),
		position = DeckMath.position(deck, at, durations[id]),
		speed = DeckMath.speed(deck),
		factor = MixBrakeRules.factor(deck.ramp, at - deck.anchor),
		ramping = (not listener or t >= deck.anchor) and MixBrakeRules.active(deck.ramp, at - deck.anchor),
		keyLock = deck.keyLock,
		eq = {
			lowDb = DeckMath.eqDb(channel.low),
			midDb = DeckMath.eqDb(channel.mid),
			highDb = DeckMath.eqDb(channel.high),
		},
		lowpass = passOf(setting, MixNames.Filter.Lowpass, MixConfig.Filter.Lowpass.OpenHz),
		highpass = passOf(setting, MixNames.Filter.Highpass, MixConfig.Filter.Highpass.OpenHz),
		fader = channel.fader,
		crossGain = gains[id],
	}
end

function MixAudioRules.targets(
	state: MixState.MixState,
	t: number,
	durations: { [string]: number },
	listener: boolean?
): { [string]: DeckTarget }
	local gainA, gainB = DeckMath.crossfaderGains(state.crossfader)
	local gains: { [string]: number } = { [MixNames.Deck.A] = gainA, [MixNames.Deck.B] = gainB }
	local out: { [string]: DeckTarget } = {}
	for _, id in MixNames.Deck.Ids do
		out[id] = channelTarget(id, state, t, durations, gains, listener == true)
	end
	return out
end

function MixAudioRules.sync(localPosition: number, target: DeckTarget): Decision
	local off = localPosition - target.position
	local size = math.abs(off)
	local errorMs = off * MS_PER_SECOND
	local listener = MixConfig.Listener
	if size > listener.SeekSeconds or (not target.playing and size > listener.BandSeconds) then
		return { action = Action.Seek, seekTo = target.position, bend = 1, errorMs = errorMs }
	end
	if target.playing and size >= listener.BandSeconds then
		local bend = if off > 0 then 1 - listener.BendMax else 1 + listener.BendMax
		return { action = Action.Bend, seekTo = nil, bend = bend, errorMs = errorMs }
	end
	return { action = Action.Hold, seekTo = nil, bend = 1, errorMs = errorMs }
end

-- Whether a track that was set at startedAt and is still not ready has failed: Kit has no asset for it, or Load.TimeoutSeconds ran out.
function MixAudioRules.loadFailed(startedAt: number, known: boolean, now: number): boolean
	return not known or now - startedAt >= MixConfig.Load.TimeoutSeconds
end

-- The deck's load as the panel shows it: Failed for Load.FailedSeconds after failedAt, Loading while a set track is not ready,
-- else nil.
function MixAudioRules.loadStatus(startedAt: number?, failedAt: number?, ready: boolean, now: number): string?
	if failedAt ~= nil and now - failedAt < MixConfig.Load.FailedSeconds then
		return MixNames.LoadStatus.Failed
	end
	if startedAt ~= nil and not ready then
		return MixNames.LoadStatus.Loading
	end
	return nil
end

function MixAudioRules.playback(target: DeckTarget, decision: Decision, level: number): Playback
	local keyed = target.speed * decision.bend
	local rate = math.max(keyed * target.factor, MixConfig.Brake.MinRate)
	local pitch = if target.keyLock and keyed ~= 1 then DeckMath.keyLockPitch(keyed) else 1
	local makeup = if target.keyLock and target.speed ~= 1 then 10 ^ (MixConfig.KeyLock.MakeupDb / DB_PER_BEL) else 1
	return { rate = rate, pitch = pitch, makeupGain = makeup, volume = target.fader * makeup * level }
end

function MixAudioRules.routeIntact(samePlayer: boolean, alive: { boolean }): boolean
	if not samePlayer or #alive == 0 then
		return false
	end
	for _, isAlive in alive do
		if not isAlive then
			return false
		end
	end
	return true
end

return table.freeze(MixAudioRules)
