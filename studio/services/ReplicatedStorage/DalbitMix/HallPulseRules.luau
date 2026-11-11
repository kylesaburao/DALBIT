--!strict
-- HallPulseRules: what the entrance hall's light fixtures do with the mix, pure (time and values passed in, no Roblox API;
-- requires MixConfig and MixJudge). docs/detail-notes/61/hall-lights.md "Behaviour". The client HallPulse feeds it the
-- louder deck's beat number and phrase position, the room's effective bass and the clock, and writes what it returns.
-- Every Kit value it uses arrives in Params (the client builds it from Kit.Detail FLASH_*, Kit.HallLights Rest and
-- StripRest); the design's own numbers are Config. Nothing allocates after new().
--   HallPulseRules.Config                      -- the design's numbers (frozen)
--   HallPulseRules.PhraseUnit                  -- the phrase line's length in beats (MixConfig.Judge.Phrase.Units[1])
--   HallPulseRules.bassFull(curves)            -- the 95th percentile of every bass value in the curves (a list of value lists),
--                                                 nil when there are none: the bass that counts as full level, taken from HallTrackData
--   HallPulseRules.inGate(x, y, z, gate)       -- true when a plan-space point is on the main floor and within the radius of DJ_FRONT
--   HallPulseRules.inGap(gaps, time)           -- true when the time is inside one of a curve's unknown spans
--   HallPulseRules.weights(levelA, levelB)     -- the two decks' shares of the room (each level over the sum), 0 and 0 when silent
--   HallPulseRules.beatSeconds(bpm, speed)     -- the seconds of one beat at the track's tempo and the deck's speed
--   HallPulseRules.crossed(last, now, maxStep) -- true when the beat number moved forward over a whole number by at most maxStep:
--                                                 a jump (CUE, hot cue, loop wrap, load, a hidden tab) moves it without firing
--   HallPulseRules.new() -> State              -- level (L), the shared pulse envelope and the gap clock, mutated by the calls below
--   HallPulseRules.setLevel(state, target, dt, reduce, params) -- smooth L toward target (0..1); target nil is a gap in the
--                                                 curves: L holds Config.GapHoldSeconds, then falls to 0 over Config.GapFallSeconds
--   HallPulseRules.fire(state, height, params, reduce) -- a beat landed: starts a pulse of that height (0..1), or merges
--                                                 into the open one when it is closer than 1/FLASH_CAP_RATE (the larger height wins);
--                                                 nothing under reduce motion
--   HallPulseRules.advance(state, dt)          -- the clock
--   HallPulseRules.pulse(state, beatSeconds, params) -- 0..1: rise over FLASH_ON, then an e-fold of a quarter beat
--   HallPulseRules.height(weight, level, scale) -- a pulse's height: scale x weight x (HeightBase + HeightLevel x L)
--   HallPulseRules.lift(beats, beatSeconds, delayBeats, riseBeats, reduce, params) -- 0..1 phrase lift envelope, beats since the
--                                                 phrase line: rise over max(riseBeats, 1/FLASH_CALM_RATE), hold a bar, fall a bar;
--                                                 reduce motion: a fixed slow rise and fall
--   HallPulseRules.canBrightness(peak, level, drive, params) -- cans and the kick wash: peak x min(1, Rest + LevelShare x L + DriveShare x drive)
--   HallPulseRules.stripTransparency(drive, params) -- StripRest less StripDrive x drive
--   HallPulseRules.panelBrightness(base, lift)  -- a hanji panel's: base x (1 + PanelLift x lift)
--   HallPulseRules.fade(rest, value, gate)     -- from the built state at gate 0 to the value at gate 1
--   HallPulseRules.stepGate(gate, on, dt)      -- the gate's fade: 1/FadeSeconds a second toward on
--   HallPulseRules.changed(last, value, range) -- true when value moved Config.WriteStep of the range from the last written value
-- Types: Params, Gate, State. Tested by studio/services/ReplicatedStorage/DalbitMix/tests/hall_pulse_rules.luau.
local MixConfig = require("./MixConfig")
local MixJudge = require("./MixJudge")

export type Params = {
	flashOn: number, -- Kit.Detail.FLASH_ON: seconds a flash takes to rise
	capRate: number, -- Kit.Detail.FLASH_CAP_RATE: flashes a second at most
	calmRate: number, -- Kit.Detail.FLASH_CALM_RATE: the floor of every rise, fade and ramp
	rest: number, -- Kit.HallLights.Rest: a built light's share of its peak
	stripRest: number, -- Kit.HallLights.StripRest: a built strip's transparency
}
export type Gate = { frontX: number, frontY: number, zMin: number, zMax: number, radius: number }
export type State = {
	level: number,
	gapSeconds: number,
	peak: number,
	age: number,
}

local Config = table.freeze({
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
})

local HallPulseRules = { Config = Config }

local PHRASE_UNIT = MixConfig.Judge.Phrase.Units[1]
local BEATS_PER_BAR = MixConfig.Takeback.BeatsPerBar
local SECONDS_PER_MINUTE = 60

local function sortedPercentile(values: { number }, share: number): number
	table.sort(values)
	local index = math.clamp(math.ceil(#values * share), 1, #values)
	return values[index]
end

function HallPulseRules.bassFull(curves: { { number } }): number?
	local all: { number } = {}
	for _, values in curves do
		for _, v in values do
			table.insert(all, v)
		end
	end
	if #all == 0 then
		return nil
	end
	return sortedPercentile(all, Config.BassPercentile)
end

function HallPulseRules.inGate(x: number, y: number, z: number, gate: Gate): boolean
	if z < gate.zMin or z > gate.zMax then
		return false
	end
	local dx, dy = x - gate.frontX, y - gate.frontY
	return dx * dx + dy * dy <= gate.radius * gate.radius
end

function HallPulseRules.inGap(gaps: { { startTime: number, endTime: number } }?, time: number): boolean
	if gaps == nil then
		return false
	end
	for _, gap in gaps do
		if time >= gap.startTime and time < gap.endTime then
			return true
		end
	end
	return false
end

function HallPulseRules.weights(levelA: number, levelB: number): (number, number)
	local audibleA, audibleB = MixJudge.isAudible(levelA), MixJudge.isAudible(levelB)
	local a = if audibleA then levelA else 0
	local b = if audibleB then levelB else 0
	local sum = a + b
	if sum <= 0 then
		return 0, 0
	end
	return a / sum, b / sum
end

function HallPulseRules.beatSeconds(bpm: number, speed: number): number
	return SECONDS_PER_MINUTE / (bpm * math.max(speed, 1e-3))
end

function HallPulseRules.crossed(last: number?, now: number, maxStep: number): boolean
	if last == nil or now <= last or now - last > maxStep then
		return false
	end
	return math.floor(now) > math.floor(last)
end

function HallPulseRules.new(): State
	return { level = 0, gapSeconds = 0, peak = 0, age = math.huge }
end

local function onePole(current: number, target: number, dt: number, attack: number, release: number): number
	local tau = if target > current then attack else release
	return current + (target - current) * (1 - math.exp(-dt / tau))
end

function HallPulseRules.setLevel(state: State, target: number?, dt: number, reduce: boolean, params: Params)
	if target == nil then
		state.gapSeconds += dt
		if state.gapSeconds > Config.GapHoldSeconds then
			state.level = math.max(0, state.level - dt / Config.GapFallSeconds)
		end
		return
	end
	state.gapSeconds = 0
	local attack = if reduce then Config.ReduceAttack else 1 / params.calmRate
	local release = if reduce then Config.ReduceRelease else Config.LevelRelease
	state.level = onePole(state.level, math.clamp(target, 0, 1), dt, attack, release)
end

function HallPulseRules.fire(state: State, height: number, params: Params, reduce: boolean)
	if reduce or height <= 0 then
		return
	end
	if state.age < 1 / params.capRate then
		state.peak = math.max(state.peak, height)
		return
	end
	state.peak = height
	state.age = 0
end

function HallPulseRules.advance(state: State, dt: number)
	state.age += dt
end

function HallPulseRules.pulse(state: State, beatSeconds: number, params: Params): number
	local age = state.age
	if age == math.huge then
		return 0
	end
	local shape = if age < params.flashOn
		then age / params.flashOn
		else math.exp(-(age - params.flashOn) / (Config.DecayBeats * beatSeconds))
	return math.clamp(state.peak * shape, 0, 1)
end

function HallPulseRules.height(weight: number, level: number, scale: number): number
	return scale * weight * (Config.HeightBase + Config.HeightLevel * level)
end

function HallPulseRules.lift(
	beats: number,
	beatSeconds: number,
	delayBeats: number,
	riseBeats: number,
	reduce: boolean,
	params: Params
): number
	local t = (beats - delayBeats) * beatSeconds
	local bar = BEATS_PER_BAR * beatSeconds
	local rise = if reduce then Config.ReduceLiftSeconds else math.max(riseBeats * beatSeconds, 1 / params.calmRate)
	local fall = if reduce then Config.ReduceLiftSeconds else Config.FallBars * bar
	local hold = Config.HoldBars * bar
	if t <= 0 then
		return 0
	elseif t < rise then
		return t / rise
	elseif t < rise + hold then
		return 1
	elseif t < rise + hold + fall then
		return 1 - (t - rise - hold) / fall
	end
	return 0
end

function HallPulseRules.canBrightness(peak: number, level: number, drive: number, params: Params): number
	return peak * math.min(1, params.rest + Config.LevelShare * level + Config.DriveShare * drive)
end

function HallPulseRules.stripTransparency(drive: number, params: Params): number
	return params.stripRest - Config.StripDrive * drive
end

function HallPulseRules.panelBrightness(base: number, lift: number): number
	return base * (1 + Config.PanelLift * lift)
end

function HallPulseRules.fade(rest: number, value: number, gate: number): number
	return rest + (value - rest) * gate
end

function HallPulseRules.stepGate(gate: number, on: boolean, dt: number): number
	local step = dt / Config.FadeSeconds
	return if on then math.min(1, gate + step) else math.max(0, gate - step)
end

function HallPulseRules.changed(last: number, value: number, range: number): boolean
	return math.abs(value - last) >= Config.WriteStep * range
end

HallPulseRules.PhraseUnit = PHRASE_UNIT

return table.freeze(HallPulseRules)
