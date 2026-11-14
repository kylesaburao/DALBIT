--!strict
-- Offline test of the brake ramp arithmetic (DalbitMix/MixBrakeRules.luau) and its use in DeckMath and MixAudioRules. Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitMix/tests/mix_brake_rules.luau
-- It prints one line per test and the totals; it exits with an error when a test fails.
local DeckMath = require("../DeckMath")
local MixAudioRules = require("../MixAudioRules")
local MixBrakeRules = require("../MixBrakeRules")
local MixConfig = require("../MixConfig")
local MixNames = require("../MixNames")
local MixPanelInputRules = require("../MixPanelInputRules")
local MixPanelNames = require("../MixPanelNames")
local MixState = require("../MixState")

local Verb = MixNames.Verb
local passed, failed = 0, {}
local function expect(ok: boolean, what: string?)
	if not ok then
		error(what or "expectation failed", 2)
	end
end
local function near(a: number, b: number, what: string)
	expect(math.abs(a - b) <= 1e-9, what .. ": " .. tostring(a) .. " vs " .. tostring(b))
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

local LENGTH = 2
local function playing(): MixState.DeckState
	local d = MixState.empty().decks.A
	d.track, d.playing, d.anchor, d.pos = "T", true, 10, 5
	return d
end
local function reanchor(d: MixState.DeckState, t: number, change: DeckMath.Change): MixState.DeckState
	local out, why = DeckMath.reanchor(d, t, change)
	expect(why == nil, tostring(why))
	return out
end

test("length is beats at the bpm, nil without one; only the offered beats are lengths", function()
	near(MixBrakeRules.length(2, 120) :: number, 1, "two beats at 120")
	expect(MixBrakeRules.length(1, 0) == nil)
	for _, beats in MixConfig.Brake.Beats do
		expect(MixBrakeRules.isBeats(beats))
	end
	expect(not MixBrakeRules.isBeats(3) and MixBrakeRules.beatsOr(3) == MixConfig.Brake.DefaultBeats)
end)

test("a wind-down's factor falls linearly to 0 and its distance is the area under it", function()
	local ramp = MixBrakeRules.windDown(1, LENGTH)
	near(MixBrakeRules.factor(ramp, LENGTH / 2), 0.5, "half way")
	near(MixBrakeRules.distance(ramp, LENGTH), LENGTH / 2, "a full wind-down travels half its length")
	near(MixBrakeRules.distance(ramp, LENGTH * 3), LENGTH / 2, "and holds after")
	-- failure caught: a deck that keeps creeping after its stop
end)

test("a rebase keeps the slope; a finished ramp holds its end", function()
	local ramp = MixBrakeRules.windDown(1, LENGTH)
	local rest = MixBrakeRules.rebase(ramp, LENGTH / 2)
	near(rest.from, 0.5, "from")
	near(rest.seconds, LENGTH / 2, "seconds")
	local done = MixBrakeRules.rebase(ramp, LENGTH)
	expect(done.seconds == 0 and done.to == 0 and not MixBrakeRules.active(done, 5))
end)

test("BRAKE stops a playing deck, which keeps travelling until the ramp ends, then holds", function()
	local d = reanchor(playing(), 12, { verb = Verb.Brake, brakeSeconds = LENGTH })
	expect(not d.playing and d.braked and DeckMath.audible(d, 12.5) and not DeckMath.audible(d, 14.5))
	local start = 5 + 2
	near(DeckMath.position(d, 12), start, "at the press")
	near(DeckMath.position(d, 14), start + LENGTH / 2, "ended")
	near(DeckMath.position(d, 99), start + LENGTH / 2, "held")
	near(DeckMath.speedAt(d, 13), 0.5, "rate half way")
end)

test("BRAKE on a stopped deck changes nothing; with no length it is refused; a held deck refuses it", function()
	local d = playing()
	d.playing = false
	expect(reanchor(d, 12, { verb = Verb.Brake }) == d)
	local _, why = DeckMath.reanchor(playing(), 12, { verb = Verb.Brake })
	expect(why ~= nil)
	local held = playing()
	held.held = true
	local _, heldWhy = DeckMath.reanchor(held, 12, { verb = Verb.Brake, brakeSeconds = LENGTH })
	expect(heldWhy ~= nil)
end)

test("PLAY after a BRAKE spins up over the same length from where it stopped, with no jump in position", function()
	local braked = reanchor(playing(), 12, { verb = Verb.Brake, brakeSeconds = LENGTH })
	local stoppedAt = DeckMath.position(braked, 20)
	local up = reanchor(braked, 20, { verb = Verb.Play, brakeSeconds = LENGTH })
	expect(up.playing and not up.braked and up.ramp.to == 1)
	near(DeckMath.position(up, 20), stoppedAt, "start")
	near(DeckMath.position(up, 20 + LENGTH), stoppedAt + LENGTH / 2, "after the spin-up")
	near(DeckMath.position(up, 20 + LENGTH + 1), stoppedAt + LENGTH / 2 + 1, "then full speed")
end)

test("PLAY mid wind-down spins up from the present factor; PAUSE ends the ramp; plain PLAY starts at once", function()
	local braked = reanchor(playing(), 12, { verb = Verb.Brake, brakeSeconds = LENGTH })
	local up = reanchor(braked, 13, { verb = Verb.Play, brakeSeconds = LENGTH })
	near(up.ramp.from, 0.5, "from the half-speed point")
	local paused = reanchor(braked, 13, { verb = Verb.Pause })
	expect(not paused.braked and paused.ramp.seconds == 0)
	local d = playing()
	d.playing = false
	local started = reanchor(d, 20, { verb = Verb.Play, brakeSeconds = LENGTH })
	near(DeckMath.speedAt(started, 20), 1, "full speed")
end)

test("a tempo change mid wind-down keeps winding down", function()
	local braked = reanchor(playing(), 12, { verb = Verb.Brake, brakeSeconds = LENGTH })
	local tempo = reanchor(braked, 13, { verb = Verb.Tempo, value = 0.05 })
	expect(MixBrakeRules.active(tempo.ramp, 0.2) and tempo.braked)
end)

test("KeyLock and BrakeLength set the deck's own fields; an unoffered length is refused", function()
	local d = playing()
	expect(not reanchor(d, 11, { verb = Verb.KeyLock, value = 0 }).keyLock)
	expect(reanchor(d, 11, { verb = Verb.BrakeLength, value = 4 }).brakeBeats == 4)
	local _, why = DeckMath.reanchor(d, 11, { verb = Verb.BrakeLength, value = 3 })
	expect(why ~= nil)
end)

test(
	"audio: with KEY on the pitch cancels the speed but a brake still drops it; off leaves the speed's pitch",
	function()
		local d = playing()
		d.tempo = 0.05
		local braked = reanchor(d, 12, { verb = Verb.Brake, brakeSeconds = LENGTH })
		local state = MixState.empty()
		state.decks.A = braked
		local target = MixAudioRules.targets(state, 13, {}).A
		local hold = { action = MixAudioRules.Action.Hold, bend = 1, errorMs = 0 }
		local keyed = MixAudioRules.playback(target, hold, 1)
		near(keyed.rate * keyed.pitch, 0.5, "net pitch is the factor")
		expect(target.playing and target.ramping)
		target.keyLock = false
		local free = MixAudioRules.playback(target, hold, 1)
		near(free.pitch, 1, "shifter idle")
		near(free.rate, 1.05 * 0.5, "turntable feel")
		target.factor = 0
		expect(MixAudioRules.playback(target, hold, 1).rate == MixConfig.Brake.MinRate, "never 0")
	end
)

test("the panel's BRAKE button cycles the lengths and KEY toggles", function()
	local lengths = MixConfig.Brake.Beats
	local beats = lengths[1]
	for _ = 1, #lengths do
		beats = MixPanelInputRules.nextBrakeBeats(beats)
	end
	expect(beats == lengths[1], "a full cycle returns")
	expect(MixPanelInputRules.brakeLengthWord(0.5) == "1/2 BEAT" and MixPanelInputRules.brakeLengthWord(1) == "1 BEAT")
	expect(MixPanelInputRules.brakeLengthWord(4) == "4 BEATS")
	local d = MixState.empty().decks.A
	local off = MixPanelInputRules.deckPress(MixPanelNames.DeckPart.Key, "A", d, 1)
	expect(off ~= nil and off[MixNames.Field.Value] == 0, "KEY on goes off")
end)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
