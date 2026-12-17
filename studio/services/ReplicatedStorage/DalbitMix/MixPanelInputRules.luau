--!strict
-- MixPanelInputRules: the hall player DJ panel's input arithmetic, pure (values passed in, no Roblox API); requires
-- MixConfig, MixNames, MixPanelClientConfig, MixPanelNames, MixState and DeckMath. MixPanelInput (the glue) feeds it pointers,
-- keys and clocks, and the deck states it reads are the DJ's merged state (MixEngine.state), so a second press inside one round
-- trip sees the first. Every rate is MixConfig's (Input.KnobPixels, Keys, Rate.ControlHz, HotCue.ClearHoldSeconds).
--   knobDrag(start, dx, dy, fine)                    a knob's value after a drag of dx px right and dy px down (up or right turns it up)
--   knobOutside(cx, cy, x, y, radius)                whether a pointer is past a knob's edge
--   knobAngleValue(cx, cy, x, y)                     a knob's value when its mark points at the pointer (the drawn sweep, KnobSweepDegrees)
--   faderPointer(start, startPos, pos, from, length, flip, fine)  a fader's value: at the pointer, or a quarter-rate drag when fine
--   tempoFromFader(v, fine), faderFromTempo(t)       the tempo fader (its top is -Tempo.Range, as a CDJ's) and the tempo fraction, on the step grid
--   crossfaderHeld(start, dir, held, fine)           the crossfader after a key held for `held` s (a tap is TapTravel)
--   stickStep(value, axis, dt, fine)                 a control moved by a stick for dt s (dead zone, full travel in StickSeconds)
--   doubleClick(last, key, now) -> (hit, next)       whether this press on `key` resets it, and the state to keep
--   longPressDue(pressedAt, now)                     whether a touch press has been held HotCue.ClearHoldSeconds
--   angleOf(cx, cy, x, y), turnDegrees(prev, now)    a pointer's angle round a centre and the wrapped change between two
--   jogVerb(degrees)                                 NudgeUp for a turn clockwise, NudgeDown against, nil under JogMinDegrees
--   jogPoint(cx, cy, x, y, half) -> (zone, angle, usable)   a press or move on the jog: JogZone.Top inside JogTopShare of the radius,
--                                                    JogZone.Edge outside it (every point out to the corners); usable is false
--                                                    inside JogDeadShare, where the angle is noise
--   newJogTurn(angle), jogTurn(t, angle) -> degrees  a hand's turn round the jog: the wrapped change since the last usable angle
--   jogNudge(t, degrees) -> NudgeStep                the edge nudge from accumulated turn: press once past JogMinDegrees, hold it, and
--                                                    swap (release, press) only after JogMinDegrees against it; never on one quiet move
--   padVerb(set, playing, clear)                     a hot cue pad's verb: set, recall or erase (the clear gesture erases a set pad, playing or paused)
--   cueVerb(playing, pos, cue)                       a CUE press: Cue, or CueHold at the cue point while paused
--   playVerb(playing)                                Pause or Play
--   readoutBpm(beats, tempo, nudge)                  a deck's BPM shown: the track's own from its beats, as played
--                                                    (DeckMath.effectiveBpm: nudge the deck's held nudge, bent by Nudge.Bend)
--   Throttle: newThrottle(), put(t, key, value), take(t, now, force?)   continuous controls, latest wins, at Rate.ControlHz
--   driver(now, stamp, connect, move)   owns one heartbeat while keys, axes or queued values need it
--   capture(resolve, act)              keeps the pressed gamepad control through release or cancellation
--   Requests: press(verb, deck, at), pad(verb, deck, pad, at), setting(verb, deck, value, at), tempo(deck, value, at), scrub(deck, targetSeconds, at), channel(deck, control, value),
--             crossfader(value), load(deck, track, at), invite(guest), plain(verb)   MixState's shapes, keyed by MixNames.Field
--   nextBrakeBeats(beats), brakeLengthWord(beats)    the BRAKE length a press of its button picks next (MixConfig.Brake.Beats in order, wrapping),
--                                                    and the words on that button (MixPanelNames.Words.BrakePart, BrakeOne, BrakeMany)
--   deckPress(part, deck, state, now) -> Request?   the request a deck button's press makes on that deck's state: PLAY or
--                                                    PAUSE, CUE (or CueHold at the cue), SYNC, BRAKE (refused while the jog is held), the BRAKE length's next
--                                                    value, KEY toggled, a fine tempo step of Tempo.TouchStep; nil for any other part
--   grid(verb, deck, settings, at)                   a Loop, JumpBack or JumpFwd with the picked size and QUANTIZE; deckPress(..., grid?) makes LOOP
--                                                    (LoopExit while looping), HALVE, DOUBLE and the jump arrows when given the settings
--   padPress(deck, pad, state, clear, now) -> Request   a hot cue pad's press (padVerb on that deck's state)
--   continuous(name, value, fine, now) -> (Request?, shown)   a knob's, fader's, the tempo fader's or the crossfader's new
--                                                    value as its request and the value it shows (the tempo fader on the step
--                                                    grid); nil for any other element
--   keyOf(request) -> string                         a continuous request's MixNames.controlKey
--   target(name)                                     what a layout element is: Target { kind (Kind.Deck, Pad, Channel, Shared), deck?, part, pad? }
--   listOf(names)                                    the values of a name table, as a list
--   Kind                                             the Target kinds
-- Tested by tests/mix_panel_input.luau.
local DeckMath = require("./DeckMath")
local MixConfig = require("./MixConfig")
local MixGridRules = require("./MixGridRules")
local MixNames = require("./MixNames")
local MixPanelClientConfig = require("./MixPanelClientConfig")
local MixPanelNames = require("./MixPanelNames")
local MixState = require("./MixState")

local Verb, Field = MixNames.Verb, MixNames.Field
local FULL_TURN = 360
local HALF_TURN = 180
local QUARTER_TURN = 90
local SECONDS_PER_MINUTE = 60

export type DoubleClick = { key: string, at: number }
export type Throttle = { pending: { [string]: number }, order: { string }, last: number }
export type Request = { [string]: string | number | boolean }
export type Sent = { key: string, value: number }
export type JogTurn = { angle: number, accum: number, verb: string? }
export type NudgeStep = { release: boolean, press: string? }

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

local JogZone = table.freeze({ Top = "Top", Edge = "Edge" })

local MixPanelInputRules = {}
MixPanelInputRules.Kind = Kind
MixPanelInputRules.JogZone = JogZone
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

function MixPanelInputRules.knobDrag(start: number, dx: number, dy: number, fine: boolean): number
	return clamp01(start + (dx - dy) / MixConfig.Input.KnobPixels * fineScale(fine))
end

function MixPanelInputRules.knobOutside(cx: number, cy: number, x: number, y: number, radius: number): boolean
	local dx, dy = x - cx, y - cy
	return dx * dx + dy * dy > radius * radius
end

-- the value whose drawn mark (MixPanelView: (value - Defaults.Knob) x KnobSweepDegrees clockwise from the top) points at the
-- pointer; the gap under the sweep goes to the nearer end
function MixPanelInputRules.knobAngleValue(cx: number, cy: number, x: number, y: number): number
	local sweep = MixPanelClientConfig.Look.KnobSweepDegrees
	local fromTop = MixPanelInputRules.turnDegrees(0, MixPanelInputRules.angleOf(cx, cy, x, y) + QUARTER_TURN)
	if math.abs(fromTop) > sweep / 2 then
		return if fromTop > 0 then 1 else 0
	end
	return clamp01(MixConfig.Defaults.Knob + fromTop / sweep)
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

function MixPanelInputRules.jogPoint(
	cx: number,
	cy: number,
	x: number,
	y: number,
	half: number
): (string, number, boolean)
	local dx, dy = x - cx, y - cy
	local distance = math.sqrt(dx * dx + dy * dy)
	local input = MixPanelClientConfig.Input
	local zone = if distance <= input.JogTopShare * half then JogZone.Top else JogZone.Edge
	return zone, MixPanelInputRules.angleOf(cx, cy, x, y), distance > input.JogDeadShare * half
end

function MixPanelInputRules.newJogTurn(angle: number): JogTurn
	return { angle = angle, accum = 0, verb = nil }
end

function MixPanelInputRules.jogTurn(t: JogTurn, angle: number): number
	local degrees = MixPanelInputRules.turnDegrees(t.angle, angle)
	t.angle = angle
	return degrees
end

function MixPanelInputRules.jogNudge(t: JogTurn, degrees: number): NudgeStep
	local held = t.verb
	local min = MixPanelClientConfig.Input.JogMinDegrees
	if held == nil then
		t.accum += degrees
		local verb = MixPanelInputRules.jogVerb(t.accum)
		if verb ~= nil then
			t.verb, t.accum = verb, 0
		end
		return { release = false, press = verb }
	end
	local along = if held == Verb.NudgeUp then 1 else -1
	t.accum += degrees
	if t.accum * along >= 0 then
		t.accum = 0 -- moving on with the nudge, or still: nothing owed against it
		return { release = false, press = nil }
	end
	if math.abs(t.accum) < min then
		return { release = false, press = nil }
	end
	local verb = MixPanelInputRules.jogVerb(t.accum)
	t.verb, t.accum = verb, 0
	return { release = true, press = verb }
end

function MixPanelInputRules.padVerb(set: boolean, _playing: boolean, clear: boolean): string
	if not set then
		return Verb.HotCueSet
	end
	if clear then
		return Verb.HotCueErase -- empties the pad, playing or paused, and never recalls it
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
function MixPanelInputRules.take(t: Throttle, now: number, force: boolean?): { Sent }
	local out: { Sent } = {}
	if #t.order == 0 or (force ~= true and now - t.last < 1 / MixConfig.Rate.ControlHz) then
		return out
	end
	for _, key in t.order do
		table.insert(out, { key = key, value = t.pending[key] })
	end
	t.pending, t.order, t.last = {}, {}, now
	return out
end

export type Held = { [string]: { dir: number, start: number, at: number } }
export type Driver = {
	put: (string, number) -> (),
	key: (string, number?, number?) -> (),
	axes: (number?, number?, number?) -> (),
	flush: () -> (),
	close: () -> (),
}

function MixPanelInputRules.driver(
	now: () -> number,
	stamp: (string) -> (),
	connect: ((number) -> ()) -> () -> (),
	move: (Held, number, number, number, number) -> ()
): Driver
	local throttle = MixPanelInputRules.newThrottle()
	local held: Held = {}
	local stick, left, right = 0, 0, 0
	local disconnect: (() -> ())? = nil
	local function send(at: number, force: boolean)
		for _, sent in MixPanelInputRules.take(throttle, at, force) do
			stamp(sent.key)
		end
	end
	local function stop()
		local off = disconnect
		if off ~= nil then
			disconnect = nil
			off()
		end
	end
	local function tick(dt: number)
		local at = now()
		move(held, stick, right - left, at, dt)
		send(at, false)
		if next(held) == nil and right == left and stick == 0 and #throttle.order == 0 then
			stop()
		end
	end
	local function wake()
		if disconnect == nil then
			disconnect = connect(tick)
		end
	end
	local function flush()
		send(now(), true)
	end
	return {
		put = function(key, value)
			MixPanelInputRules.put(throttle, key, value)
			wake()
		end,
		key = function(action, dir, start)
			if dir ~= nil and start ~= nil then
				held[action] = { dir = dir, start = start, at = now() }
				wake()
			else
				held[action] = nil
			end
		end,
		axes = function(y, l, r)
			stick = if y ~= nil then y else stick
			left = if l ~= nil then l else left
			right = if r ~= nil then r else right
			if stick ~= 0 or right ~= left then
				wake()
			end
		end,
		flush = flush,
		close = function()
			table.clear(held)
			stick, left, right = 0, 0, 0
			flush()
			stop()
		end,
	}
end

function MixPanelInputRules.capture(resolve: () -> string?, act: (string, boolean) -> ()): (boolean) -> ()
	local pressed: string? = nil
	return function(down)
		if down then
			if pressed ~= nil then
				return
			end
			pressed = resolve()
		end
		local name = pressed
		if not down then
			pressed = nil
		end
		if name ~= nil then
			act(name, down)
		end
	end
end

function MixPanelInputRules.press(verb: string, deck: string, at: number): Request
	return { [Field.Verb] = verb, [Field.Deck] = deck, [Field.At] = at }
end

function MixPanelInputRules.setting(verb: string, deck: string, value: number, at: number): Request
	return { [Field.Verb] = verb, [Field.Deck] = deck, [Field.Value] = value, [Field.At] = at }
end

-- the BRAKE length after `beats` in MixConfig.Brake.Beats, wrapping from the longest to the shortest; the default when beats is not offered
function MixPanelInputRules.nextBrakeBeats(beats: number): number
	local lengths = MixConfig.Brake.Beats
	local index = table.find(lengths, beats)
	if index == nil then
		return MixConfig.Brake.DefaultBeats
	end
	return lengths[index % #lengths + 1]
end

-- the BRAKE length's words on its button: a part of a beat as 1/n BEAT, one beat BEAT, more BEATS
function MixPanelInputRules.brakeLengthWord(beats: number): string
	local words = MixPanelNames.Words
	if beats < 1 then
		return string.format(words.BrakePart, math.round(1 / beats))
	end
	return string.format(if beats == 1 then words.BrakeOne else words.BrakeMany, beats)
end

function MixPanelInputRules.pad(verb: string, deck: string, pad: number, at: number): Request
	return { [Field.Verb] = verb, [Field.Deck] = deck, [Field.Pad] = pad, [Field.At] = at }
end

-- a Loop, JumpBack or JumpFwd at the DJ's picked size, with QUANTIZE (MixGridRules.Settings)
function MixPanelInputRules.grid(verb: string, deck: string, grid: MixGridRules.Settings, at: number): Request
	return {
		[Field.Verb] = verb,
		[Field.Deck] = deck,
		[Field.Size] = grid.size,
		[Field.Quantize] = grid.quantize,
		[Field.At] = at,
	}
end

function MixPanelInputRules.tempo(deck: string, value: number, at: number): Request
	return { [Field.Verb] = Verb.Tempo, [Field.Deck] = deck, [Field.Value] = value, [Field.At] = at }
end

function MixPanelInputRules.scrub(deck: string, target: number, at: number): Request
	return { [Field.Verb] = Verb.Scrub, [Field.Deck] = deck, [Field.Value] = target, [Field.At] = at }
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

local DeckPart, Element = MixPanelNames.DeckPart, MixPanelNames.Element
local STEP_UP, STEP_DOWN = 1, -1

function MixPanelInputRules.deckPress(
	part: string,
	id: string,
	deck: MixState.DeckState,
	now: number,
	grid: MixGridRules.Settings?
): Request?
	local Rules = MixPanelInputRules
	if
		deck.held
		and (
			part == DeckPart.Play
			or part == DeckPart.Cue
			or part == DeckPart.Brake
			or part == DeckPart.Loop
			or part == DeckPart.Halve
			or part == DeckPart.Double
			or part == DeckPart.JumpBack
			or part == DeckPart.JumpFwd
		)
	then
		return nil -- a deck held by the platter's top refuses these until the hand lets go
	end
	if part == DeckPart.Play then
		return Rules.press(Rules.playVerb(deck.playing), id, now)
	elseif part == DeckPart.Cue then
		return Rules.press(Rules.cueVerb(deck.playing, DeckMath.position(deck, now, nil), deck.cue), id, now)
	elseif part == DeckPart.Sync then
		return Rules.press(Verb.Sync, id, now)
	elseif part == DeckPart.Brake then
		return Rules.press(Verb.Brake, id, now)
	elseif part == DeckPart.BrakeLength then
		return Rules.setting(Verb.BrakeLength, id, Rules.nextBrakeBeats(deck.brakeBeats), now)
	elseif part == DeckPart.Key then
		return Rules.setting(Verb.KeyLock, id, if deck.keyLock then 0 else 1, now)
	elseif grid ~= nil and part == DeckPart.Loop then
		return if deck.loop ~= nil then Rules.press(Verb.LoopExit, id, now) else Rules.grid(Verb.Loop, id, grid, now)
	elseif part == DeckPart.Halve or part == DeckPart.Double then
		return Rules.press(if part == DeckPart.Halve then Verb.LoopHalve else Verb.LoopDouble, id, now)
	elseif grid ~= nil and (part == DeckPart.JumpBack or part == DeckPart.JumpFwd) then
		return Rules.grid(if part == DeckPart.JumpBack then Verb.JumpBack else Verb.JumpFwd, id, grid, now)
	elseif part == DeckPart.TempoFineDown or part == DeckPart.TempoFineUp then
		local direction = if part == DeckPart.TempoFineUp then STEP_UP else STEP_DOWN
		return Rules.tempo(id, DeckMath.stepTempo(deck.tempo, direction, MixConfig.Tempo.TouchStep), now)
	end
	return nil
end

function MixPanelInputRules.padPress(
	id: string,
	pad: number,
	deck: MixState.DeckState,
	clear: boolean,
	now: number
): Request
	local verb = MixPanelInputRules.padVerb(deck.hotCues[pad] ~= nil, deck.playing, clear)
	return MixPanelInputRules.pad(verb, id, pad, now)
end

function MixPanelInputRules.continuous(name: string, value: number, fine: boolean, now: number): (Request?, number)
	local target = targets[name]
	if target == nil then
		return nil, value
	elseif target.part == Element.Crossfader then
		return MixPanelInputRules.crossfader(value), value
	elseif
		target.kind == Kind.Channel
		and target.deck ~= nil
		and table.find(MixNames.Control.Ids, target.part) ~= nil
	then
		return MixPanelInputRules.channel(target.deck, target.part, value), value
	elseif target.part == DeckPart.TempoFader and target.deck ~= nil then
		local tempo = MixPanelInputRules.tempoFromFader(value, fine)
		return MixPanelInputRules.tempo(target.deck, tempo, now), MixPanelInputRules.faderFromTempo(tempo)
	end
	return nil, value
end

function MixPanelInputRules.keyOf(request: Request): string
	local deck, control = request[Field.Deck], request[Field.Control]
	return MixNames.controlKey(
		tostring(request[Field.Verb]),
		if deck ~= nil then tostring(deck) else nil,
		if control ~= nil then tostring(control) else nil
	)
end

return table.freeze(MixPanelInputRules)
