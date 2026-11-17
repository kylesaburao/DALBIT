--!strict
-- HallPulseRules: what the entrance hall's light fixtures do with the mix, pure (time and values passed in, no Roblox API;
-- requires MixConfig, MixJudge and DalbitShared.BuildingFrame). docs/detail-notes/61/hall-lights.md "Behaviour". The client HallPulse feeds it the
-- louder deck's beat number and phrase position, the room's effective bass and the clock, and writes what it returns.
-- Every Kit value it uses arrives in Params (the client builds it from Kit.Detail FLASH_*, Kit.HallLights Rest and
-- StripRest); the design's own numbers are MixConfig.Lights. Nothing allocates after new().
--   HallPulseRules.Config                      -- the design's numbers (MixConfig.Lights)
--   HallPulseRules.PhraseUnit                  -- the phrase line's length in beats (MixConfig.Judge.Phrase.Units[1])
--   HallPulseRules.bassFull(curves)            -- the 95th percentile of every bass value in the curves (a list of value lists),
--                                                 nil when there are none: the bass that counts as full level, taken from HallTrackData
--   HallPulseRules.source(handed, hasState, anyOwner) -- (decks, scale): what drives the lights. The decks only while the hall
--                                                 zone is handed to them (SoundSync's Handed_<zone>) and their state reads, the
--                                                 house track otherwise (no player DJ, or after a release); full height while a
--                                                 player owns a deck, Config.HouseScale while the house holds the decks or plays
--   HallPulseRules.gate(frontX, frontY, zMin, zMax) -- the Gate: DJ_FRONT's plan x and y, the main floor's z span, Config.GateRadius
--   HallPulseRules.inGate(x, y, z, gate)       -- true when a plan-space point is on the main floor and within the radius of DJ_FRONT
--   HallPulseRules.inGateWorld(x, y, z, frame, gate) -- inGate for a world point (X, Y up, Z) on the Building: its plate
--                                                 point in the building frame (a BuildingFrame.Frame, Kit.Building).
--                                                 HallPulse tests the player, ProfileFxClient each lightstick
--   HallPulseRules.inGap(gaps, time)           -- true when the time is inside one of a curve's unknown spans
--   HallPulseRules.lead(louder, first, second) -- which of the two deck feeds (by id) the fixtures follow: 1 or 2 for the server's held
--                                                 louder deck (MixState.louder, so the lights agree with the judge), nil with none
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
--   HallPulseRules.pulse(state, beatSeconds, params) -- 0..1: rise over flashOn, then an e-fold of a quarter beat
--   HallPulseRules.height(weight, level, scale) -- a pulse's height: scale x weight x (HeightBase + HeightLevel x L)
--   HallPulseRules.lift(beats, beatSeconds, delayBeats, riseBeats, reduce, params) -- 0..1 phrase lift envelope, beats since the
--                                                 phrase line: rise over max(riseBeats, 1/FLASH_CALM_RATE), hold a bar, fall a bar;
--                                                 reduce motion: a fixed slow rise and fall
--   HallPulseRules.canBrightness(peak, level, drive, params) -- cans and the kick wash: peak x min(1, Rest + LevelShare x L + DriveShare x drive)
--   HallPulseRules.lightValue(peak, built, frame, drive, params) -- a can's or the wash's value in a Frame: canBrightness at the
--                                                 frame's L (the house scale is in the pulse and lift heights, never in L),
--                                                 faded from the built value by the frame's gate
--   HallPulseRules.roomLevel(bass, room)       -- the house track's bass (its L) at the hall zone's MusicRooms level (its
--                                                 music fader's Volume on this client, held to 0..1)
--   HallPulseRules.houseWeight(rms, room)      -- the house track's weight: 1 while its rms at the room level (roomLevel) is
--                                                 audible (MixJudge.isAudible), else 0, so it doesn't pulse where the hall's
--                                                 fader is 0; room nil (the fader missing) takes the curve's rms
--   HallPulseRules.published(frame, hasLead)   -- the hall's beat for the lightsticks (MixNames.Lights.Pulse): while the lights
--                                                 run (gate above 0) with a lead feed, the frame's pulse over a full-weight
--                                                 beat's height at its L and scale (height(1, level, scale)), held to 0..1, so
--                                                 a full-weight beat peaks at 1 under the house track and the decks as
--                                                 ECLIPSE's Beat does (in a deck blend a beat peaks at its deck's weight); nil
--                                                 otherwise (the lightsticks then stay as built)
--   HallPulseRules.stripTransparency(drive, params) -- StripRest less StripDrive x drive
--   HallPulseRules.panelBrightness(base, lift)  -- a hanji panel's: base x (1 + PanelLift x lift)
--   HallPulseRules.fade(rest, value, gate)     -- from the built state at gate 0 to the value at gate 1
--   HallPulseRules.stepGate(gate, on, dt)      -- the gate's fade: 1/FadeSeconds a second toward on
--   HallPulseRules.changed(last, value, range) -- true when value moved Config.WriteStep of the range from the last written value
-- Frame: what HallPulse hands HallPulseFixtures each frame: level (L, 0..1, smoothed), pulse (0..1), phraseBeats (beats
-- since the phrase line, nil with no louder deck), beatSeconds, reduce (reduce motion), scale (1, or HouseScale for the
-- house track: the pulse and lift heights), gate (0..1).
-- Types: Params, Gate, State, Frame. Tested by studio/services/ReplicatedStorage/DalbitMix/tests/hall_pulse_rules.luau.
local BuildingFrame = require("../DalbitShared/BuildingFrame")
local MixConfig = require("./MixConfig")
local MixJudge = require("./MixJudge")

export type Params = {
	flashOn: number, -- Kit.ClubLife.Show.Flash.OnSeconds: seconds a flash takes to rise
	capRate: number, -- Kit.Detail.FLASH_CAP_RATE: flashes a second at most
	calmRate: number, -- Kit.Detail.FLASH_CALM_RATE: the floor of every rise, fade and ramp
	rest: number, -- Kit.HallLights.Rest: a built light's share of its peak
	stripRest: number, -- Kit.HallLights.StripRest: a built strip's transparency
}
export type Gate = { frontX: number, frontY: number, zMin: number, zMax: number, radius: number }
export type Frame = {
	level: number,
	pulse: number,
	phraseBeats: number?,
	beatSeconds: number,
	reduce: boolean,
	scale: number,
	gate: number,
}
export type State = {
	level: number,
	gapSeconds: number,
	peak: number,
	age: number,
}

local Config = MixConfig.Lights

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

function HallPulseRules.source(handed: boolean, hasState: boolean, anyOwner: boolean): (boolean, number)
	local decks = handed and hasState
	return decks, if decks and anyOwner then 1 else Config.HouseScale
end

function HallPulseRules.gate(frontX: number, frontY: number, zMin: number, zMax: number): Gate
	return { frontX = frontX, frontY = frontY, zMin = zMin, zMax = zMax, radius = Config.GateRadius }
end

function HallPulseRules.inGate(x: number, y: number, z: number, gate: Gate): boolean
	if z < gate.zMin or z > gate.zMax then
		return false
	end
	local dx, dy = x - gate.frontX, y - gate.frontY
	return dx * dx + dy * dy <= gate.radius * gate.radius
end

function HallPulseRules.inGateWorld(x: number, y: number, z: number, frame: BuildingFrame.Frame, gate: Gate): boolean
	local px, py, pz = BuildingFrame.worldToPlate(frame, x, y, z)
	return HallPulseRules.inGate(px, py, pz, gate)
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

function HallPulseRules.lead(louder: string?, first: string, second: string): number?
	if louder == first then
		return 1
	elseif louder == second then
		return 2
	end
	return nil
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

function HallPulseRules.lightValue(peak: number, built: number, frame: Frame, drive: number, params: Params): number
	return HallPulseRules.fade(built, HallPulseRules.canBrightness(peak, frame.level, drive, params), frame.gate)
end

function HallPulseRules.roomLevel(bass: number, room: number): number
	return bass * math.clamp(room, 0, 1)
end

function HallPulseRules.houseWeight(rms: number, room: number?): number
	local level = if room ~= nil then HallPulseRules.roomLevel(rms, room) else rms
	return if MixJudge.isAudible(level) then 1 else 0
end

function HallPulseRules.published(frame: Frame, hasLead: boolean): number?
	if not hasLead or frame.gate <= 0 then
		return nil
	end
	return math.clamp(frame.pulse / HallPulseRules.height(1, frame.level, frame.scale), 0, 1)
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
