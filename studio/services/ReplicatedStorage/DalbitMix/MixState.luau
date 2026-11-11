--!strict
-- MixState: the hall mix's state contract. Pure Luau, no Roblox API; requires MixNames and MixConfig.
-- The types: DeckState (one deck: track, anchor, pos, playing, preview, tempo, nudge, cue, loop, owner), ChannelState (low, mid,
-- high, filter, fader knobs 0..1), MixState (both decks, both channels, the crossfader 0..1 with deck A at 0, and who owns it),
-- and Request, the one table a client sends through MixNames.Remote.Request: one shape per verb, listed in MixState.Shape.
--   MixState.empty()               -- a state with both decks empty and every control at MixConfig.Defaults
--   MixState.encode(state)         -- the attributes of ReplicatedStorage.HallMix: { [key]: string | number | boolean }. A deck's
--                                     field is MixNames.Attr.key(deck, Attr.Deck.<Field>), a control's is key(deck, Control.<Name>),
--                                     the shared two are Attr.Shared.*. An empty deck's Track is Encoding.NoTrack; no loop is
--                                     LoopLength = Encoding.NoLoop. nudge is -1, 0 or 1 (the sign of the held button).
--   MixState.decode(attributes)    -- the inverse, for Instance:GetAttributes(): (MixState, nil), or (nil, "missing or wrong type: <key>")
--   MixState.Shape[verb]           -- the Request fields a verb carries (MixNames.Field names), in the order parseRequest reads them
--   MixState.parseRequest(raw)     -- the server's check of an untrusted remote argument: (Request, nil), or (nil, MixNames.Reject
--                                     reason). Wrong types, NaN and infinity are refused; a knob value is clamped to 0..1 and a
--                                     tempo to MixConfig.Tempo.Range. Whether the sender may do it is the server's, not here.
-- Tested by studio/services/ReplicatedStorage/DalbitMix/tests/mix_state.luau.
local MixConfig = require("./MixConfig")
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
	loop: Loop?,
	owner: number, -- the controlling player's UserId, 0 for the house
}
export type ChannelState = { low: number, mid: number, high: number, filter: number, fader: number }
export type MixState = {
	decks: { [string]: DeckState }, -- by MixNames.Deck id
	channels: { [string]: ChannelState },
	crossfader: number,
	crossOwner: number,
}
export type AttrValue = string | number | boolean
export type PressVerb = string -- the verbs MixState.Shape gives deck and at
export type PlainVerb = string -- the verbs that carry nothing
export type PressRequest = { verb: PressVerb, deck: DeckId, at: number }
export type LoadRequest = { verb: "Load", deck: DeckId, track: string, at: number }
export type TempoRequest = { verb: "Tempo", deck: DeckId, value: number, at: number }
export type ChannelRequest = { verb: "Channel", deck: DeckId, control: ControlName, value: number }
export type CrossfaderRequest = { verb: "Crossfader", value: number }
export type InviteRequest = { verb: "Invite", guest: number }
export type PlainRequest = { verb: PlainVerb }
export type Request =
	PressRequest
	| LoadRequest
	| TempoRequest
	| ChannelRequest
	| CrossfaderRequest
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
	[Verb.Channel] = { Field.Deck, Field.Control, Field.Value },
	[Verb.Crossfader] = { Field.Value },
	[Verb.Invite] = { Field.Guest },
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
	Verb.Loop4,
	Verb.Loop8,
	Verb.LoopExit,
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
		loop = nil,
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
	local numbers: { [string]: number } = {}
	for _, field in
		{ DeckField.Anchor, DeckField.Pos, DeckField.Tempo, DeckField.Nudge, DeckField.Cue, DeckField.LoopStart }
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
		loop = loop,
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

-- The checked fields as the Request of `verb`, or nil when a field the shape needs is not there.
local function buildRequest(verb: string, v: { [string]: unknown }): Request?
	local deck, at, value, track, control, guest =
		v[Field.Deck], v[Field.At], v[Field.Value], v[Field.Track], v[Field.Control], v[Field.Guest]
	if verb == Verb.Load then
		if type(deck) == "string" and type(track) == "string" and type(at) == "number" then
			return { verb = Verb.Load, deck = deck, track = track, at = at }
		end
	elseif verb == Verb.Tempo then
		if type(deck) == "string" and type(value) == "number" and type(at) == "number" then
			return { verb = Verb.Tempo, deck = deck, value = value, at = at }
		end
	elseif verb == Verb.Channel then
		if type(deck) == "string" and type(control) == "string" and type(value) == "number" then
			return { verb = Verb.Channel, deck = deck, control = control, value = value }
		end
	elseif verb == Verb.Crossfader then
		if type(value) == "number" then
			return { verb = Verb.Crossfader, value = value }
		end
	elseif verb == Verb.Invite then
		if type(guest) == "number" then
			return { verb = Verb.Invite, guest = guest }
		end
	elseif MixState.Shape[verb] == PRESS_FIELDS then
		if type(deck) == "string" and type(at) == "number" then
			return { verb = verb, deck = deck, at = at }
		end
	else
		return { verb = verb }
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
	local value = out[Field.Value]
	if type(value) == "number" then
		local limit = if verb == Verb.Tempo then MixConfig.Tempo.Range else 1
		local floor = if verb == Verb.Tempo then -limit else 0
		out[Field.Value] = math.clamp(value, floor, limit)
	end
	local request = buildRequest(verb :: string, out)
	if request == nil then
		return nil, Reject.Shape
	end
	return request, nil
end

return table.freeze(MixState)
