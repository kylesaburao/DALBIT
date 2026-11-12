--!strict
-- MixPanelInputRules: the hall player DJ panel's input arithmetic, pure (values passed in, no Roblox API); requires
-- MixConfig, MixNames, MixPanelClientConfig and DeckMath. MixPanelInput (the glue) feeds it pointers, keys and clocks.
-- Every rate is MixConfig's (Input.KnobPixels, Keys, Press.LocalHoldSeconds, Rate.ControlHz, HotCue.ClearHoldSeconds).
--   knobDrag(start, dy, fine)                        a knob's value after a drag of dy px down the screen (up turns it up)
--   faderPointer(start, startPos, pos, from, length, flip, fine)  a fader's value: at the pointer, or a quarter-rate drag when fine
--   tempoFromFader(v, fine), faderFromTempo(t)       the tempo fader (its top is -Tempo.Range, as a CDJ's) and the tempo fraction, on the step grid
--   crossfaderHeld(start, dir, held, fine)           the crossfader after a key held for `held` s (a tap is TapTravel)
--   stickStep(value, axis, dt, fine)                 a control moved by a stick for dt s (dead zone, full travel in StickSeconds)
--   doubleClick(last, key, now) -> (hit, next)       whether this press on `key` resets it, and the state to keep
--   longPressDue(pressedAt, now)                     whether a touch press has been held HotCue.ClearHoldSeconds
--   angleOf(cx, cy, x, y), turnDegrees(prev, now)    a pointer's angle round a centre and the wrapped change between two
--   jogVerb(degrees)                                 NudgeUp for a turn clockwise, NudgeDown against, nil under JogMinDegrees
--   padVerb(set, playing, clear)                     a hot cue pad's verb: set, recall or clear (clear only on a paused deck)
--   cueVerb(playing, pos, cue)                       a CUE press: Cue, or CueHold at the cue point while paused
--   playVerb(playing)                                Pause or Play
--   readoutBpm(beats, tempo, nudge)                  a deck's BPM shown: the track's own from its beats, as played
--                                                    (DeckMath.effectiveBpm: nudge the deck's held nudge, bent by Nudge.Bend)
--   Throttle: newThrottle(), put(t, key, value), take(t, now)   continuous controls, latest wins, at Rate.ControlHz
--   LocalHold: newHold(), hold(h, key, value, now), read(h, key, now, published)   the DJ's own value kept Press.LocalHoldSeconds
--   Requests: press(verb, deck, at), pad(verb, deck, pad, at), tempo(deck, value, at), channel(deck, control, value),
--             crossfader(value), load(deck, track, at), invite(guest), plain(verb)   MixState's shapes, keyed by MixNames.Field
--   target(name)                                     what a layout element is: Target { kind (Kind.Deck, Pad, Channel, Shared), deck?, part, pad? }
--   listOf(names)                                    the values of a name table, as a list
--   Kind                                             the Target kinds
-- Tested by tests/mix_panel_input.luau.
local DeckMath = require("./DeckMath")
local MixConfig = require("./MixConfig")
local MixNames = require("./MixNames")
local MixPanelClientConfig = require("./MixPanelClientConfig")
local MixPanelNames = require("./MixPanelNames")

local Verb, Field = MixNames.Verb, MixNames.Field
local FULL_TURN = 360
local HALF_TURN = 180
local SECONDS_PER_MINUTE = 60

export type DoubleClick = { key: string, at: number }
export type Throttle = { pending: { [string]: number }, order: { string }, last: number }
export type Hold = { [string]: { value: number, at: number } }
export type Request = { [string]: string | number }
export type Sent = { key: string, value: number }

export type Target = { kind: string, deck: string?, part: string, pad: number? }

local Kind = table.freeze({ Deck = "Deck", Pad = "Pad", Channel = "Channel", Shared = "Shared" })
local targets: { [string]: Target } = {}

local function listOf(names: { [string]: string }): { string }
	local out: { string } = {}
	for _, name in names do
		table.insert(out, name)
	end
	return out
end

for _, id in MixNames.Deck.Ids do
	for _, part in listOf(MixPanelNames.DeckPart) do
		targets[MixPanelNames.deck(id, part)] = { kind = Kind.Deck, deck = id, part = part }
	end
	for index, part in MixPanelNames.PadParts do
		targets[MixPanelNames.deck(id, part)] = { kind = Kind.Pad, deck = id, part = part, pad = index }
	end
	for _, part in listOf(MixPanelNames.ChannelPart) do
		targets[MixPanelNames.channel(id, part)] = { kind = Kind.Channel, deck = id, part = part }
	end
end
for _, part in listOf(MixPanelNames.Element) do
	targets[part] = { kind = Kind.Shared, part = part }
end

local MixPanelInputRules = {}
MixPanelInputRules.Kind = Kind
MixPanelInputRules.listOf = listOf

function MixPanelInputRules.target(name: string): Target?
	return targets[name]
end

local function clamp01(v: number): number
	return math.clamp(v, 0, 1)
end

local function fineScale(fine: boolean): number
	if fine then
		return MixConfig.Keys.FineScale
	end
	return 1
end

function MixPanelInputRules.knobDrag(start: number, dy: number, fine: boolean): number
	return clamp01(start - dy / MixConfig.Input.KnobPixels * fineScale(fine))
end

function MixPanelInputRules.faderPointer(
	start: number,
	startPos: number,
	pos: number,
	from: number,
	length: number,
	flip: boolean,
	fine: boolean
): number
	if length <= 0 then
		return clamp01(start)
	end
	local sign = if flip then -1 else 1
	if fine then
		return clamp01(start + sign * (pos - startPos) / length * MixConfig.Keys.FineScale)
	end
	local share = (pos - from) / length
	if flip then
		share = 1 - share
	end
	return clamp01(share)
end

local function onGrid(value: number, step: number): number
	return math.round(value / step) * step
end

function MixPanelInputRules.tempoFromFader(v: number, fine: boolean): number
	local range = MixConfig.Tempo.Range
	local raw = (MixConfig.Defaults.Knob - clamp01(v)) * 2 * range -- the top is -range, as on the boards and a CDJ
	local step = if fine then MixConfig.Tempo.FineStep else MixConfig.Tempo.Step
	return math.clamp(onGrid(raw, step), -range, range)
end

function MixPanelInputRules.faderFromTempo(t: number): number
	local range = MixConfig.Tempo.Range
	return clamp01(MixConfig.Defaults.Knob - t / (2 * range))
end

function MixPanelInputRules.crossfaderHeld(start: number, dir: number, held: number, fine: boolean): number
	local keys = MixConfig.Keys.Crossfader
	local travel = math.max(keys.TapTravel, held / keys.HoldSeconds) * fineScale(fine)
	return clamp01(start + dir * travel)
end

function MixPanelInputRules.stickStep(value: number, axis: number, dt: number, fine: boolean): number
	if math.abs(axis) < MixPanelClientConfig.Input.StickDeadzone then
		return value
	end
	return clamp01(value + axis * dt / MixConfig.Input.StickSeconds * fineScale(fine))
end

function MixPanelInputRules.doubleClick(last: DoubleClick?, key: string, now: number): (boolean, DoubleClick)
	local hit = last ~= nil and last.key == key and now - last.at <= MixPanelClientConfig.Input.DoubleClickSeconds
	if hit then
		return true, { key = key, at = -math.huge }
	end
	return false, { key = key, at = now }
end

function MixPanelInputRules.longPressDue(pressedAt: number, now: number): boolean
	return now - pressedAt >= MixConfig.HotCue.ClearHoldSeconds
end

function MixPanelInputRules.angleOf(cx: number, cy: number, x: number, y: number): number
	return math.deg(math.atan2(y - cy, x - cx))
end

function MixPanelInputRules.turnDegrees(prev: number, now: number): number
	local delta = (now - prev) % FULL_TURN
	if delta > HALF_TURN then
		delta -= FULL_TURN
	end
	return delta
end

function MixPanelInputRules.jogVerb(degrees: number): string?
	if math.abs(degrees) < MixPanelClientConfig.Input.JogMinDegrees then
		return nil
	end
	if degrees > 0 then
		return Verb.NudgeUp
	end
	return Verb.NudgeDown
end

function MixPanelInputRules.padVerb(set: boolean, playing: boolean, clear: boolean): string
	if not set then
		return Verb.HotCueSet
	end
	if clear and not playing then
		return Verb.HotCueClear
	end
	return Verb.HotCueJump
end

function MixPanelInputRules.cueVerb(playing: boolean, pos: number, cue: number): string
	if not playing and math.abs(pos - cue) <= MixPanelClientConfig.Input.CueEpsilonSeconds then
		return Verb.CueHold
	end
	return Verb.Cue
end

function MixPanelInputRules.playVerb(playing: boolean): string
	if playing then
		return Verb.Pause
	end
	return Verb.Play
end

function MixPanelInputRules.readoutBpm(beats: { number }, tempo: number, nudge: number): number?
	local count = #beats
	if count < 2 or beats[count] <= beats[1] then
		return nil
	end
	local own = SECONDS_PER_MINUTE * (count - 1) / (beats[count] - beats[1])
	return DeckMath.effectiveBpm(own, tempo, nudge)
end

function MixPanelInputRules.newThrottle(): Throttle
	return { pending = {}, order = {}, last = -math.huge }
end

function MixPanelInputRules.put(t: Throttle, key: string, value: number)
	if t.pending[key] == nil then
		table.insert(t.order, key)
	end
	t.pending[key] = value
end

-- The values due now (one per key, the latest), or none while the interval since the last send has not passed.
function MixPanelInputRules.take(t: Throttle, now: number): { Sent }
	local out: { Sent } = {}
	if #t.order == 0 or now - t.last < 1 / MixConfig.Rate.ControlHz then
		return out
	end
	for _, key in t.order do
		table.insert(out, { key = key, value = t.pending[key] })
	end
	t.pending, t.order, t.last = {}, {}, now
	return out
end

function MixPanelInputRules.newHold(): Hold
	return {}
end

function MixPanelInputRules.hold(h: Hold, key: string, value: number, now: number)
	h[key] = { value = value, at = now }
end

function MixPanelInputRules.read(h: Hold, key: string, now: number, published: number): number
	local held = h[key]
	if held ~= nil and now - held.at < MixConfig.Press.LocalHoldSeconds then
		return held.value
	end
	return published
end

function MixPanelInputRules.press(verb: string, deck: string, at: number): Request
	return { [Field.Verb] = verb, [Field.Deck] = deck, [Field.At] = at }
end

function MixPanelInputRules.pad(verb: string, deck: string, pad: number, at: number): Request
	return { [Field.Verb] = verb, [Field.Deck] = deck, [Field.Pad] = pad, [Field.At] = at }
end

function MixPanelInputRules.tempo(deck: string, value: number, at: number): Request
	return { [Field.Verb] = Verb.Tempo, [Field.Deck] = deck, [Field.Value] = value, [Field.At] = at }
end

function MixPanelInputRules.channel(deck: string, control: string, value: number): Request
	return { [Field.Verb] = Verb.Channel, [Field.Deck] = deck, [Field.Control] = control, [Field.Value] = value }
end

function MixPanelInputRules.crossfader(value: number): Request
	return { [Field.Verb] = Verb.Crossfader, [Field.Value] = value }
end

function MixPanelInputRules.load(deck: string, track: string, at: number): Request
	return { [Field.Verb] = Verb.Load, [Field.Deck] = deck, [Field.Track] = track, [Field.At] = at }
end

function MixPanelInputRules.invite(guest: number): Request
	return { [Field.Verb] = Verb.Invite, [Field.Guest] = guest }
end

function MixPanelInputRules.plain(verb: string): Request
	return { [Field.Verb] = verb }
end

return table.freeze(MixPanelInputRules)
