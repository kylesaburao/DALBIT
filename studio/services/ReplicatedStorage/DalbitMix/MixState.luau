--!strict
-- MixState: the hall mix's state contract. Pure Luau, no Roblox API; requires MixBrakeRules, MixNames and MixConfig.
-- The types: DeckState (one deck: track, anchor, pos, playing, preview, tempo, nudge, cue, hotCues, loop, held, resume, scrubSerial, scrubKind, keyLock, brakeBeats, braked, ramp, owner), ChannelState (low, mid,
-- high, filter, fader knobs 0..1), MixState (both decks, both channels, the crossfader 0..1 with deck A at 0, who owns it, and
-- the server's held louder deck, nil with none), and Request, the one table a client sends through MixNames.Remote.Request: one
-- shape per verb, listed in MixState.Shape.
--   MixState.empty()               -- a state with both decks empty and every control at MixConfig.Defaults
--   MixState.encode(state)         -- the attributes of ReplicatedStorage.HallMix: { [key]: string | number | boolean }. A deck's
--                                     field is MixNames.Attr.key(deck, Attr.Deck.<Field>), a control's is key(deck, Control.<Name>),
--                                     the shared three are Attr.Shared.* (Louder is a deck id, or Encoding.NoDeck for none). An empty deck's Track is Encoding.NoTrack; no loop is
--                                     LoopLength = Encoding.NoLoop. A hot cue pad is
--                                     Attr.hotCue(deck, pad), its song time or Encoding.NoHotCue when empty. nudge is -1, 0 or 1 (the sign of the held button). held, resume, scrubSerial and scrubKind
--                                     are Attr.Deck.Held, Resume, ScrubSerial and ScrubKind (the jog top's scrub, MixScrubRules).
--                                     keyLock, brakeBeats, braked and ramp (from, to, seconds: MixBrakeRules) are Attr.Deck.KeyLock,
--                                     BrakeBeats, Braked, RampFrom, RampTo and RampSeconds.
--   MixState.decode(attributes)    -- the inverse, for Instance:GetAttributes(): (MixState, nil), or (nil, "missing or wrong type: <key>")
--   MixState.Shape[verb]           -- the Request fields a verb carries (MixNames.Field names), in the order parseRequest reads them
--   MixState.parseRequest(raw)     -- the server's check of an untrusted remote argument: (Request, nil), or (nil, MixNames.Reject
--                                     reason). Wrong types, NaN and infinity are refused; a Scrub's value (a song time) is left to the deck's clamp, a BrakeLength's value must be one of MixConfig.Brake.Beats (else Reject.Value), a KeyLock's is 1 (on) or 0, a knob value is clamped to 0..1 and a
--                                     tempo to MixConfig.Tempo.Range; a Scrub's value (a song time) is left to the deck's clamp. Whether the sender may do it is the server's, not here. A verb in
--                                     MixState.Sequenced keeps its MixNames.Field.Seq as `seq` when it is a whole number from 1, has
--                                     none when it is absent (a client that numbers nothing), and is refused (Reject.Seq) otherwise
--   MixState.Sequenced[verb]       -- true for the verbs that carry a Seq: every MixDecks verb, none of the line's
--   MixState.seqOf(raw)            -- the Seq an untrusted remote argument carries, read before any other check (so the server can
--                                     echo a request parseRequest refuses), or nil when it has none that reads
--   MixState.Act                   -- the rate classes of the MixDecks verbs: Transport (a press, Rate.TransportPerSecond in any
--                                     Rate.TransportWindowSeconds; Hype among them), Release (CueRelease, NudgeRelease, ScrubRelease: free when
--                                     they let go of something held, else a press) and Continuous (Tempo, Scrub, Channel, Crossfader:
--                                     absolute values, at Rate.ControlPerSecond per control)
--   MixState.actOf(verb)           -- the verb's MixState.Act, nil for the line's verbs
--   MixState.Settings[verb]        -- true for KeyLock and BrakeLength: the settings a deck takes while empty (every other deck verb needs a track)
-- Tested by studio/services/ReplicatedStorage/DalbitMix/tests/mix_state.luau.
local MixConfig = require("./MixConfig")
local MixBrakeRules = require("./MixBrakeRules")
local MixGridRules = require("./MixGridRules")
local MixNames = require("./MixNames")

local Attr, Encoding, Field, Reject, Verb =
	MixNames.Attr, MixNames.Encoding, MixNames.Field, MixNames.Reject, MixNames.Verb

type DeckId = MixNames.DeckId
type ControlName = MixNames.ControlName
type VerbName = MixNames.VerbName
type RejectReason = string

export type Loop = { start: number, length: number }
export type DeckState = {
	track: string, -- a hall track key, or Encoding.NoTrack
	anchor: number, -- the server time pos was true at
	pos: number, -- the song position at anchor, in seconds
	playing: boolean,
	preview: boolean, -- a held CUE is playing from the cue and returns on release
	tempo: number, -- the fader as a fraction: 0.03 is +3%
	nudge: number, -- -1, 0 or 1: a held nudge button's direction
	cue: number,
	hotCues: { [number]: number }, -- pad 1..MixConfig.HotCue.Count to song time; an empty pad has no entry
	loop: Loop?,
	held: boolean, -- the jog's top is held: the deck is paused (playing false) and Scrub moves pos
	resume: boolean, -- the deck plays again from pos when the hold is released
	scrubSerial: number, -- counts the backspin and chop events of Scrub (never reset)
	scrubKind: string, -- the last event's MixNames.ScrubKind
	keyLock: boolean, -- KEY: the speed keeps the key (the pitch shifter cancels it); off, the speed changes the pitch
	brakeBeats: number, -- the length BRAKE and the spin-up take, one of MixConfig.Brake.Beats
	braked: boolean, -- the deck stopped by a BRAKE: PLAY spins it back up
	ramp: MixBrakeRules.Ramp, -- the wind-down or spin-up since anchor (seconds 0: none)
	owner: number, -- the controlling player's UserId, 0 for the house
}
export type ChannelState = { low: number, mid: number, high: number, filter: number, fader: number }
export type MixState = {
	decks: { [string]: DeckState }, -- by MixNames.Deck id
	channels: { [string]: ChannelState },
	crossfader: number,
	crossOwner: number,
	-- the louder deck as the server holds it (MixDecks: the judge's reading once it holds Judge.HoldSeconds; while the house
	-- holds the decks, its held deck), nil with none
	louder: DeckId?,
}
export type AttrValue = string | number | boolean
export type PressVerb = string -- the verbs MixState.Shape gives deck and at
export type PlainVerb = string -- the verbs that carry nothing
-- seq: the press sequence number (MixNames.Field.Seq) of a Sequenced verb, nil when the client numbers nothing
export type PressRequest = { verb: PressVerb, deck: DeckId, at: number, seq: number? }
export type LoadRequest = { verb: "Load", deck: DeckId, track: string, at: number, seq: number? }
export type TempoRequest = { verb: "Tempo", deck: DeckId, value: number, at: number, seq: number? }
export type ScrubRequest = { verb: "Scrub", deck: DeckId, value: number, at: number, seq: number? }
export type ChannelRequest = { verb: "Channel", deck: DeckId, control: ControlName, value: number, seq: number? }
export type CrossfaderRequest = { verb: "Crossfader", value: number, seq: number? }
export type SettingRequest = { verb: PressVerb, deck: DeckId, value: number, at: number, seq: number? }
export type HotCueRequest = {
	verb: PressVerb,
	deck: DeckId,
	pad: number,
	at: number,
	quantize: boolean?,
	seq: number?,
}
export type GridRequest = {
	verb: PressVerb,
	deck: DeckId,
	size: number,
	at: number,
	quantize: boolean?,
	seq: number?,
}
export type InviteRequest = { verb: "Invite", guest: number }
export type PlainRequest = { verb: PlainVerb, seq: number? } -- seq: Hype's; the line's plain verbs carry none
export type Request =
	PressRequest
	| LoadRequest
	| TempoRequest
	| ScrubRequest
	| SettingRequest
	| ChannelRequest
	| CrossfaderRequest
	| HotCueRequest
	| GridRequest
	| InviteRequest
	| PlainRequest

local DeckField = Attr.Deck
local Shared = Attr.Shared

local MixState = {}

local PRESS_FIELDS = { Field.Deck, Field.At }
local PLAIN_FIELDS: { string } = {}
local Shape: { [string]: { string } } = {
	[Verb.Load] = { Field.Deck, Field.Track, Field.At },
	[Verb.Tempo] = { Field.Deck, Field.Value, Field.At },
	[Verb.Scrub] = { Field.Deck, Field.Value, Field.At },
	[Verb.KeyLock] = { Field.Deck, Field.Value, Field.At },
	[Verb.BrakeLength] = { Field.Deck, Field.Value, Field.At },
	[Verb.Channel] = { Field.Deck, Field.Control, Field.Value },
	[Verb.Crossfader] = { Field.Value },
	[Verb.Invite] = { Field.Guest },
	[Verb.Loop] = { Field.Deck, Field.Size, Field.At },
	[Verb.JumpBack] = { Field.Deck, Field.Size, Field.At },
	[Verb.JumpFwd] = { Field.Deck, Field.Size, Field.At },
	[Verb.HotCueSet] = { Field.Deck, Field.Pad, Field.At },
	[Verb.HotCueJump] = { Field.Deck, Field.Pad, Field.At },
	[Verb.HotCueClear] = { Field.Deck, Field.Pad, Field.At },
	[Verb.HotCueErase] = { Field.Deck, Field.Pad, Field.At },
}
local PRESS_VERBS: { string } = {
	Verb.Play,
	Verb.Pause,
	Verb.Cue,
	Verb.CueHold,
	Verb.CueRelease,
	Verb.Sync,
	Verb.NudgeDown,
	Verb.NudgeUp,
	Verb.NudgeRelease,
	Verb.ScrubHold,
	Verb.ScrubRelease,
	Verb.CueClear,
	Verb.Loop4,
	Verb.Loop8,
	Verb.LoopHalve,
	Verb.LoopDouble,
	Verb.LoopExit,
	Verb.Brake,
}
local PLAIN_VERBS: { string } = {
	Verb.Hype,
	Verb.Leave,
	Verb.Accept,
	Verb.Decline,
	Verb.JoinLine,
	Verb.LeaveLine,
	Verb.TakeDecks,
	Verb.VoteStart,
	Verb.VoteYes,
	Verb.VoteNo,
}
for _, verb in PRESS_VERBS do
	Shape[verb] = PRESS_FIELDS
end
for _, verb in PLAIN_VERBS do
	Shape[verb] = PLAIN_FIELDS
end
for _, fields in Shape do
	if not table.isfrozen(fields) then
		table.freeze(fields)
	end
end
MixState.Shape = table.freeze(Shape)

-- the line's verbs (MixLineArgs): the only ones without a Seq
local LINE_VERBS: { string } = {
	Verb.Leave,
	Verb.Invite,
	Verb.Accept,
	Verb.Decline,
	Verb.JoinLine,
	Verb.LeaveLine,
	Verb.TakeDecks,
	Verb.VoteStart,
	Verb.VoteYes,
	Verb.VoteNo,
}
local Sequenced: { [string]: boolean } = {}
for verb in Shape do
	if table.find(LINE_VERBS, verb) == nil then
		Sequenced[verb] = true
	end
end
MixState.Sequenced = table.freeze(Sequenced)

local Act = table.freeze({ Transport = "transport", Release = "release", Continuous = "continuous" })
MixState.Act = Act
local ACT_OF: { [string]: string } = {}
local TRANSPORT_VERBS: { string } = {
	Verb.Load,
	Verb.Play,
	Verb.Pause,
	Verb.Cue,
	Verb.CueHold,
	Verb.Sync,
	Verb.NudgeDown,
	Verb.NudgeUp,
	Verb.ScrubHold,
	Verb.CueClear,
	Verb.Loop4,
	Verb.Loop8,
	Verb.Loop,
	Verb.LoopHalve,
	Verb.LoopDouble,
	Verb.JumpBack,
	Verb.JumpFwd,
	Verb.LoopExit,
	Verb.Brake,
	Verb.KeyLock,
	Verb.BrakeLength,
	Verb.HotCueSet,
	Verb.HotCueJump,
	Verb.HotCueClear,
	Verb.HotCueErase,
	Verb.Hype,
}
local RELEASE_VERBS: { string } = { Verb.CueRelease, Verb.NudgeRelease, Verb.ScrubRelease }
local CONTINUOUS_VERBS: { string } = { Verb.Tempo, Verb.Scrub, Verb.Channel, Verb.Crossfader }
for _, verb in TRANSPORT_VERBS do
	ACT_OF[verb] = Act.Transport
end
for _, verb in RELEASE_VERBS do
	ACT_OF[verb] = Act.Release
end
for _, verb in CONTINUOUS_VERBS do
	ACT_OF[verb] = Act.Continuous
end
table.freeze(ACT_OF)

-- the verbs that set a deck's own setting and work on an empty deck too (KEY and the BRAKE length)
local SETTINGS: { [string]: boolean } = { [Verb.KeyLock] = true, [Verb.BrakeLength] = true }
MixState.Settings = table.freeze(SETTINGS)

function MixState.actOf(verb: string): string?
	return ACT_OF[verb]
end

local function emptyDeck(): DeckState
	return {
		track = Encoding.NoTrack,
		anchor = 0,
		pos = 0,
		playing = false,
		preview = false,
		tempo = MixConfig.Defaults.Tempo,
		nudge = 0,
		cue = 0,
		hotCues = {},
		loop = nil,
		held = false,
		resume = false,
		scrubSerial = 0,
		scrubKind = MixNames.ScrubKind.None,
		keyLock = MixConfig.KeyLock.Enabled,
		brakeBeats = MixConfig.Brake.DefaultBeats,
		braked = false,
		ramp = MixBrakeRules.NoRamp,
		owner = 0,
	}
end

local function emptyChannel(): ChannelState
	local knob = MixConfig.Defaults.Knob
	return { low = knob, mid = knob, high = knob, filter = knob, fader = MixConfig.Defaults.Fader }
end

function MixState.empty(): MixState
	return {
		decks = { A = emptyDeck(), B = emptyDeck() },
		channels = { A = emptyChannel(), B = emptyChannel() },
		crossfader = MixConfig.Defaults.Crossfader,
		crossOwner = 0,
		louder = nil,
	}
end

local function encodeDeck(out: { [string]: AttrValue }, id: DeckId, deck: DeckState)
	local loop = deck.loop
	out[Attr.key(id, DeckField.Track)] = deck.track
	out[Attr.key(id, DeckField.Anchor)] = deck.anchor
	out[Attr.key(id, DeckField.Pos)] = deck.pos
	out[Attr.key(id, DeckField.Playing)] = deck.playing
	out[Attr.key(id, DeckField.Preview)] = deck.preview
	out[Attr.key(id, DeckField.Tempo)] = deck.tempo
	out[Attr.key(id, DeckField.Nudge)] = deck.nudge
	out[Attr.key(id, DeckField.Cue)] = deck.cue
	out[Attr.key(id, DeckField.LoopStart)] = if loop ~= nil then loop.start else 0
	out[Attr.key(id, DeckField.LoopLength)] = if loop ~= nil then loop.length else Encoding.NoLoop
	out[Attr.key(id, DeckField.Owner)] = deck.owner
	out[Attr.key(id, DeckField.Held)] = deck.held
	out[Attr.key(id, DeckField.Resume)] = deck.resume
	out[Attr.key(id, DeckField.ScrubSerial)] = deck.scrubSerial
	out[Attr.key(id, DeckField.ScrubKind)] = deck.scrubKind
	out[Attr.key(id, DeckField.KeyLock)] = deck.keyLock
	out[Attr.key(id, DeckField.BrakeBeats)] = deck.brakeBeats
	out[Attr.key(id, DeckField.Braked)] = deck.braked
	out[Attr.key(id, DeckField.RampFrom)] = deck.ramp.from
	out[Attr.key(id, DeckField.RampTo)] = deck.ramp.to
	out[Attr.key(id, DeckField.RampSeconds)] = deck.ramp.seconds
	for pad = 1, MixConfig.HotCue.Count do
		out[Attr.hotCue(id, pad)] = if deck.hotCues[pad] ~= nil then deck.hotCues[pad] else Encoding.NoHotCue
	end
end

local function encodeChannel(out: { [string]: AttrValue }, id: DeckId, channel: ChannelState)
	out[Attr.key(id, Attr.Control.Low)] = channel.low
	out[Attr.key(id, Attr.Control.Mid)] = channel.mid
	out[Attr.key(id, Attr.Control.High)] = channel.high
	out[Attr.key(id, Attr.Control.Filter)] = channel.filter
	out[Attr.key(id, Attr.Control.Fader)] = channel.fader
end

function MixState.encode(state: MixState): { [string]: AttrValue }
	local out: { [string]: AttrValue } = {}
	for _, id in MixNames.Deck.Ids do
		encodeDeck(out, id, state.decks[id])
		encodeChannel(out, id, state.channels[id])
	end
	out[Shared.Crossfader] = state.crossfader
	out[Shared.CrossOwner] = state.crossOwner
	local louder = state.louder
	out[Shared.Louder] = if louder ~= nil then louder else Encoding.NoDeck
	return out
end

-- the attribute `key` as a number, or nil with the key recorded as the failure
local function readNumber(attrs: { [string]: unknown }, key: string): number?
	local v = attrs[key]
	if type(v) == "number" and v == v then
		return v
	end
	return nil
end

local function decodeDeck(attrs: { [string]: unknown }, id: DeckId): (DeckState?, string?)
	local key = function(field: string): string
		return Attr.key(id, field)
	end
	local track, playing, preview =
		attrs[key(DeckField.Track)], attrs[key(DeckField.Playing)], attrs[key(DeckField.Preview)]
	if type(track) ~= "string" then
		return nil, key(DeckField.Track)
	end
	if type(playing) ~= "boolean" then
		return nil, key(DeckField.Playing)
	end
	if type(preview) ~= "boolean" then
		return nil, key(DeckField.Preview)
	end
	local held, resume, scrubKind =
		attrs[key(DeckField.Held)], attrs[key(DeckField.Resume)], attrs[key(DeckField.ScrubKind)]
	if type(held) ~= "boolean" then
		return nil, key(DeckField.Held)
	end
	if type(resume) ~= "boolean" then
		return nil, key(DeckField.Resume)
	end
	if type(scrubKind) ~= "string" then
		return nil, key(DeckField.ScrubKind)
	end
	local keyLock, braked = attrs[key(DeckField.KeyLock)], attrs[key(DeckField.Braked)]
	if type(keyLock) ~= "boolean" then
		return nil, key(DeckField.KeyLock)
	end
	if type(braked) ~= "boolean" then
		return nil, key(DeckField.Braked)
	end
	local numbers: { [string]: number } = {}
	for _, field in
		{
			DeckField.Anchor,
			DeckField.Pos,
			DeckField.Tempo,
			DeckField.Nudge,
			DeckField.Cue,
			DeckField.LoopStart,
			DeckField.ScrubSerial,
			DeckField.BrakeBeats,
			DeckField.RampFrom,
			DeckField.RampTo,
			DeckField.RampSeconds,
		}
	do
		local n = readNumber(attrs, key(field))
		if n == nil then
			return nil, key(field)
		end
		numbers[field] = n
	end
	local length, owner = readNumber(attrs, key(DeckField.LoopLength)), readNumber(attrs, key(DeckField.Owner))
	if length == nil then
		return nil, key(DeckField.LoopLength)
	end
	if owner == nil then
		return nil, key(DeckField.Owner)
	end
	local hotCues: { [number]: number } = {}
	for pad = 1, MixConfig.HotCue.Count do
		local cue = readNumber(attrs, Attr.hotCue(id, pad))
		if cue == nil then
			return nil, Attr.hotCue(id, pad)
		end
		if cue ~= Encoding.NoHotCue then
			hotCues[pad] = cue
		end
	end
	local loop: Loop? = nil
	if length ~= Encoding.NoLoop then
		loop = { start = numbers[DeckField.LoopStart], length = length }
	end
	return {
		track = track,
		anchor = numbers[DeckField.Anchor],
		pos = numbers[DeckField.Pos],
		playing = playing,
		preview = preview,
		tempo = numbers[DeckField.Tempo],
		nudge = numbers[DeckField.Nudge],
		cue = numbers[DeckField.Cue],
		hotCues = hotCues,
		loop = loop,
		held = held,
		resume = resume,
		scrubSerial = numbers[DeckField.ScrubSerial],
		scrubKind = scrubKind,
		keyLock = keyLock,
		brakeBeats = numbers[DeckField.BrakeBeats],
		braked = braked,
		ramp = {
			from = numbers[DeckField.RampFrom],
			to = numbers[DeckField.RampTo],
			seconds = numbers[DeckField.RampSeconds],
		},
		owner = owner,
	},
		nil
end

local function decodeChannel(attrs: { [string]: unknown }, id: DeckId): (ChannelState?, string?)
	local knobs: { [string]: number } = {}
	for _, name in MixNames.Control.Ids do
		local n = readNumber(attrs, Attr.key(id, name))
		if n == nil then
			return nil, Attr.key(id, name)
		end
		knobs[name] = n
	end
	local C = Attr.Control
	return {
		low = knobs[C.Low],
		mid = knobs[C.Mid],
		high = knobs[C.High],
		filter = knobs[C.Filter],
		fader = knobs[C.Fader],
	},
		nil
end

function MixState.decode(attrs: { [string]: unknown }): (MixState?, string?)
	local state = MixState.empty()
	for _, id in MixNames.Deck.Ids do
		local deck, badDeck = decodeDeck(attrs, id)
		if deck == nil then
			return nil, "missing or wrong type: " .. tostring(badDeck)
		end
		local channel, badChannel = decodeChannel(attrs, id)
		if channel == nil then
			return nil, "missing or wrong type: " .. tostring(badChannel)
		end
		state.decks[id], state.channels[id] = deck, channel
	end
	local crossfader, crossOwner = readNumber(attrs, Shared.Crossfader), readNumber(attrs, Shared.CrossOwner)
	if crossfader == nil then
		return nil, "missing or wrong type: " .. Shared.Crossfader
	end
	if crossOwner == nil then
		return nil, "missing or wrong type: " .. Shared.CrossOwner
	end
	state.crossfader, state.crossOwner = crossfader, crossOwner
	local louder = attrs[Shared.Louder]
	if louder == Encoding.NoDeck then
		state.louder = nil
	elseif type(louder) == "string" and table.find(MixNames.Deck.Ids, louder) ~= nil then
		state.louder = louder :: DeckId
	else
		return nil, "missing or wrong type: " .. Shared.Louder
	end
	return state, nil
end

local function finite(v: unknown): number?
	if type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge then
		return v
	end
	return nil
end

local function isMember(list: { string }, v: unknown): boolean
	return type(v) == "string" and table.find(list, v) ~= nil
end

-- One field of a request: its checked value, or the reason it is refused.
local function readField(raw: { [string]: unknown }, name: string): (unknown, RejectReason?)
	local v = raw[name]
	if name == Field.Deck then
		return v, if isMember(MixNames.Deck.Ids, v) then nil else Reject.Deck
	elseif name == Field.Control then
		return v, if isMember(MixNames.Control.Ids, v) then nil else Reject.Control
	elseif name == Field.Track then
		local ok = type(v) == "string" and #v > 0 and #v <= MixConfig.Request.MaxTrackKeyLength
		return v, if ok then nil else Reject.Track
	elseif name == Field.Pad then
		local n = finite(v)
		local ok = n ~= nil and n == math.floor(n) and n >= 1 and n <= MixConfig.HotCue.Count
		return v, if ok then nil else Reject.Pad
	elseif name == Field.Size then
		local n = finite(v)
		return v, if n ~= nil and MixGridRules.validSize(n) then nil else Reject.Value
	elseif name == Field.Guest then
		local n = finite(v)
		return v, if n ~= nil and n > 0 and n == math.floor(n) then nil else Reject.Guest
	end
	local n = finite(v)
	if n == nil then
		return nil, Reject.Value
	end
	return n, nil
end

-- the verbs that may carry the optional Quantize boolean (snap to the beat; absent is off)
local QUANTIZED: { [string]: boolean } = {
	[Verb.Loop] = true,
	[Verb.JumpBack] = true,
	[Verb.JumpFwd] = true,
	[Verb.HotCueJump] = true,
}

-- a Seq as the remote sent it: a whole number from 1, or nil
local function readSeq(v: unknown): number?
	local n = finite(v)
	if n ~= nil and n >= 1 and n == math.floor(n) then
		return n
	end
	return nil
end

function MixState.seqOf(raw: unknown): number?
	if type(raw) ~= "table" then
		return nil
	end
	return readSeq((raw :: { [string]: unknown })[Field.Seq])
end

-- The checked fields as the Request of `verb` (with its checked seq), or nil when a field the shape needs is not there.
local function buildRequest(verb: string, v: { [string]: unknown }, seq: number?): Request?
	local deck, at, value, track, control, guest, pad, size =
		v[Field.Deck],
		v[Field.At],
		v[Field.Value],
		v[Field.Track],
		v[Field.Control],
		v[Field.Guest],
		v[Field.Pad],
		v[Field.Size]
	local quantize = v[Field.Quantize]
	if verb == Verb.Load then
		if type(deck) == "string" and type(track) == "string" and type(at) == "number" then
			return { verb = Verb.Load, deck = deck, track = track, at = at, seq = seq }
		end
	elseif verb == Verb.Tempo then
		if type(deck) == "string" and type(value) == "number" and type(at) == "number" then
			return { verb = Verb.Tempo, deck = deck, value = value, at = at, seq = seq }
		end
	elseif verb == Verb.Scrub then
		if type(deck) == "string" and type(value) == "number" and type(at) == "number" then
			return { verb = Verb.Scrub, deck = deck, value = value, at = at, seq = seq }
		end
	elseif verb == Verb.KeyLock or verb == Verb.BrakeLength then
		if type(deck) == "string" and type(value) == "number" and type(at) == "number" then
			local setting: SettingRequest = { verb = verb, deck = deck, value = value, at = at, seq = seq }
			return setting
		end
	elseif verb == Verb.Channel then
		if type(deck) == "string" and type(control) == "string" and type(value) == "number" then
			return { verb = Verb.Channel, deck = deck, control = control, value = value, seq = seq }
		end
	elseif verb == Verb.Crossfader then
		if type(value) == "number" then
			return { verb = Verb.Crossfader, value = value, seq = seq }
		end
	elseif
		verb == Verb.HotCueSet
		or verb == Verb.HotCueJump
		or verb == Verb.HotCueClear
		or verb == Verb.HotCueErase
	then
		if type(deck) == "string" and type(pad) == "number" and type(at) == "number" then
			local cue: HotCueRequest = {
				verb = verb,
				deck = deck,
				pad = pad,
				at = at,
				quantize = if type(quantize) == "boolean" then quantize else nil,
				seq = seq,
			}
			return cue
		end
	elseif verb == Verb.Loop or verb == Verb.JumpBack or verb == Verb.JumpFwd then
		if type(deck) == "string" and type(size) == "number" and type(at) == "number" then
			local grid: GridRequest = {
				verb = verb,
				deck = deck,
				size = size,
				at = at,
				quantize = if type(quantize) == "boolean" then quantize else nil,
				seq = seq,
			}
			return grid
		end
	elseif verb == Verb.Invite then
		if type(guest) == "number" then
			return { verb = Verb.Invite, guest = guest }
		end
	elseif MixState.Shape[verb] == PRESS_FIELDS then
		if type(deck) == "string" and type(at) == "number" then
			return { verb = verb, deck = deck, at = at, seq = seq }
		end
	else
		return { verb = verb, seq = seq }
	end
	return nil
end

function MixState.parseRequest(raw: unknown): (Request?, RejectReason?)
	if type(raw) ~= "table" then
		return nil, Reject.Shape
	end
	local args = raw :: { [string]: unknown }
	local verb = args[Field.Verb]
	local fields = if type(verb) == "string" then MixState.Shape[verb] else nil
	if fields == nil then
		return nil, Reject.Verb
	end
	local out: { [string]: unknown } = { [Field.Verb] = verb }
	for _, name in fields do
		local value, reason = readField(args, name)
		if reason ~= nil then
			return nil, reason
		end
		out[name] = value
	end
	local quantize = args[Field.Quantize]
	if QUANTIZED[verb :: string] == true and quantize ~= nil then
		if type(quantize) ~= "boolean" then
			return nil, Reject.Shape
		end
		out[Field.Quantize] = quantize
	end
	local value = out[Field.Value]
	if verb == Verb.BrakeLength and type(value) == "number" and not MixBrakeRules.isBeats(value) then
		return nil, Reject.Value
	end
	if type(value) == "number" and verb ~= Verb.Scrub and verb ~= Verb.BrakeLength then
		local limit = if verb == Verb.Tempo then MixConfig.Tempo.Range else 1
		local floor = if verb == Verb.Tempo then -limit else 0
		out[Field.Value] = math.clamp(value, floor, limit)
	end
	local seq: number? = nil
	if MixState.Sequenced[verb :: string] == true and args[Field.Seq] ~= nil then
		seq = readSeq(args[Field.Seq])
		if seq == nil then
			return nil, Reject.Seq
		end
	end
	local request = buildRequest(verb :: string, out, seq)
	if request == nil then
		return nil, Reject.Shape
	end
	return request, nil
end

return table.freeze(MixState)
