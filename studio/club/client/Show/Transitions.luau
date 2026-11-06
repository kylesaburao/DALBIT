--!strict
-- The show core's scene entries and exits (brief 41 item 15; archive docs/06 "Transition catalogue", docs/07
-- "Continuous-boundary transitions", "Late binding and visual pose" and "Hold and reveal"): at each boundary between
-- two cues the outgoing cue's exit and the incoming cue's entry make one transition window, compiled once per track
-- (I05). A frame inside a window is a pure function of song time, the comfort policy and what was compiled, so a seek
-- or a late join agrees with every frame (A04, A11). Pure: no Roblox API, no Kit, no venue names, no state.
--
-- The window:
--   - it ends on the boundary beat B and spans the outgoing cue's last w beats, [B - w, B): the incoming cue always
--     starts on its own beat, so a reveal lands on the exact event (docs/06 "release on exact event");
--   - w = min(config.transitionBeats, half the outgoing cue, half the incoming cue); transitionBeats nil plays
--     DEFAULT_BEATS and 0 plays no windows. A 4-beat cue at the default so gives each neighbouring window 2 beats;
--   - between two BASELINE cues there is no window: BASELINE's aim and light are functions of song time, not the cue;
--   - the words: a spec cue's SceneSpec.exit and the next cue's SceneSpec.entry; BASELINE and ORBIT and HAMMER
--     without a spec use DEFAULT_WORD (crossfade) for both;
--   - one word plays: the two words when they agree, else the first of them in PRECEDENCE (the dark words first so
--     a reveal keeps its beat, then the words that hold or reshape the beams, crossfade last);
--   - u = (beat - (B - w)) / w in [0, 1); s5 is Motion.smooth5; "out" is the outgoing cue's live aim and light, "into"
--     the incoming cue's aim at B (its first pose, held through the window so the incoming cue starts exactly where
--     the window ends) and its live light; "hold" the outgoing cue's aim and light at the window's start; "centre"
--     the pose nearest hold aiming at a zone's floor centre (centre.x, centre.y - halfExtents.y, centre.z).
-- What each word plays, one line each (aim; light a out + b into):
--   - crossfade: aim into, at the renderer's caps; a = 1 - u, b = u;
--   - morph: aim out + (into - out) s5(u), joint by joint; a = 1 - u, b = u (lit throughout);
--   - collapse: aim out + (centre - out) s5(u) on the outgoing cue's zone, the incoming cue starting from there at B;
--     a = 1 - u, b = u;
--   - expansion: on the incoming cue's zone, aim out + (centre - out) s5(2u) for u < 1/2, then centre + (into -
--     centre) s5(2u - 1), growing from the centre to the incoming spread; a = 1 - u, b = u;
--   - dark_travel: b = 1 under a ceiling of 0 (dark) while each head moves from hold to into by Motion.planMove, timed
--     to arrive at B and starting as late as it can; revealed on arrival, the incoming cue lit from B;
--   - blackout_reveal: dark as dark_travel, with aim into from the window's start (prepositioned), revealed at B,
--     which the fit check guarantees the pose has reached (Motion.planMove's bound within Motion.FIT_SLACK, the pose
--     tolerance);
--   - layer_removal: aim out, a = 1 - 2u for u < 1/2; then aim into, b = 2u - 1 (out fades to dark, into rises);
--   - freeze: aim hold and light hold through the window, a = 1 (the outgoing cue's last look held).
-- Comfort: the light weights follow the full-motion plan's word under either motion scale (or are dark, below), and
-- each side's light under reduced motion is at most its full-motion light (pulses at floor), so reduced motion never
-- raises an intensity; the incoming cue's pulses hold at floor inside the window, so a window never pulses faster than
-- the outgoing cue alone, and the dark words' one reveal at B is the cue change's own.
-- Each side's light is held under its family's ceiling (CueFrame.cap) before the mix, and the window's darkness is a
-- ceiling too: sample returns it, and ShowCore applies it as the compositor's Cap layer, so it only lowers (I03); a
-- side's ceiling that isn't finite and non-negative is returned instead, so ShowCore reports it InvalidInput.
-- Colour is the colour of the side with the larger weight (ties to into; nil where neither side is lit): scenes give
-- nil (the venue's own), BASELINE its source's.
-- Limits (I12): each window is compiled twice, at full motion and at the calm share s (velocity times s, acceleration
-- s^2, jerk s^3: Motion.scaledLimits), and the frame uses the one for its motion scale. A word that can't fit is
-- downgraded to crossfade, and a crossfade that can't fit to a cut (the outgoing cue plays to B, as with no window),
-- each with reason Downgraded on every intent of the window that carries no reason of its own; nothing is squeezed.
-- Under reduced motion a dark_travel or blackout_reveal whose planned move can't fit prepositions dark instead:
-- blackout_reveal's aim (into from the window's start, at the renderer's caps) and its dark light, revealed at B,
-- reason Downgraded, so no head swings lit after B. Fit, per aiming fixture whose ends are known:
--   - morph, collapse, expansion: the played path sampled at SAMPLES + 1 points across the window keeps every joint
--     velocity and acceleration (finite differences) within the scaled caps, and collapse and expansion's centre is
--     reachable (Aim.aimAt);
--   - dark_travel, blackout_reveal: Motion.planMove from hold to into fits in the window;
--   - crossfade: Motion.planMove from hold to into fits in the window; layer_removal: from out at the midpoint to into
--     in the second half; freeze always fits.
-- A fixture without Aim keeps MissingCapability; a fixture whose blend end is unknown (unreachable) takes into's aim
-- and reason. A blend, a planned move and a prepositioned aim give speed the motion scale; the others their side's.
--
-- API:
--   Transitions.DEFAULT_BEATS, Transitions.DEFAULT_WORD, Transitions.PRECEDENCE, Transitions.SAMPLES
--   Transitions.resolve(exit, entry) -> Transition                the one word a window plays
--   Transitions.compile(c) -> Windows                             compile time, frozen: Windows[k] is the window that
--                                                                 ends cue k, nil where there is none
--   Transitions.at(windows, k, beat) -> Window?                   cue k's window when beat is inside it
--   Transitions.sample(c, window, i, plan, songTime, beat, energy, comfort, motion)
--       -> (pan?, tilt?, speed?, reason?, light, colour?, cap?)    one fixture's raw aim, light and light ceiling
--                                                                 (nil: none) inside the window; ShowCore composes
--                                                                 the intensity (I03)
-- sample allocates nothing itself; the CueFrame calls it makes allocate as ShowCore's header lists. Requires
-- ShowTypes, ShowNames, Aim, BeatMap, Energy, Motion, Vec, CueFrame and ShowCompile (types). ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Transitions. Mirror of studio/club/client/Show/Transitions.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local Aim = require("./Aim")
local BeatMap = require("./BeatMap")
local Energy = require("./Energy")
local Motion = require("./Motion")
local Vec = require("./Vec")
local CueFrame = require("./CueFrame")
local ShowCompile = require("./ShowCompile")

type Word = ShowTypes.Transition
type Reason = ShowTypes.Reason
type Vec3 = ShowTypes.Vec3
type Zone = ShowTypes.Zone
type RestPose = ShowTypes.RestPose
type ComfortPolicy = ShowTypes.ComfortPolicy
type Compiled = ShowCompile.Compiled
type CuePlan = ShowCompile.CuePlan
type FixturePlan = ShowCompile.FixturePlan

-- one window's beats and times, its two cues and the word asked
export type Span = {
	startBeat: number,
	midBeat: number,
	endBeat: number,
	startTime: number,
	midTime: number,
	endTime: number,
	out: CuePlan,
	into: CuePlan,
	asked: Word,
}

-- one fixture's compiled ends at one motion scale: hold (the outgoing cue at the window's start), into (the incoming
-- cue at B), the centre pose when the asked word reshapes on a zone, and the planned move from hold to into (seconds
-- of song time; moveFits false when it can't arrive by B)
export type FixtureEnds = {
	holdPan: number?,
	holdTilt: number?,
	holdSpeed: number?,
	holdReason: Reason?,
	intoPan: number?,
	intoTilt: number?,
	intoSpeed: number?,
	intoReason: Reason?,
	centrePan: number?,
	centreTilt: number?,
	moveStart: number,
	moveDuration: number,
	moveFits: boolean,
}

-- one motion scale's plan: the word its aim plays (nil: a cut), Downgraded when it isn't the word asked, the word its
-- light plays, and each manifest fixture's ends in order
export type Leg = { word: Word?, reason: Reason?, light: Word?, ends: { FixtureEnds } }

-- one window: its span and its plans at full motion and at the calm share
export type Window = { span: Span, full: Leg, calm: Leg }

-- the track's windows, keyed by the index of the cue each one ends
export type Windows = { [number]: Window }

-- Published spans reference the adjacent cue plans by index; bound cue closures are session-local.
export type PreparedSpan = {
	startBeat: number,
	midBeat: number,
	endBeat: number,
	startTime: number,
	midTime: number,
	endTime: number,
	outIndex: number,
	intoIndex: number,
	asked: Word,
}
export type PreparedWindow = { span: PreparedSpan, full: Leg, calm: Leg }
export type PreparedWindows = { [number]: PreparedWindow }

local WORD = ShowNames.Transition
local REASON = ShowNames.Reason
local SCENE = ShowNames.SceneId
-- full motion: comfort never speeds up
local FULL_MOTION = 1
-- the two halves of a split window (expansion, layer_removal)
local HALF = 0.5
-- the dark words' light ceiling
local DARK = 0
-- a sample whose pose is unknown, so the rate check breaks the path there
local UNKNOWN = 0 / 0

local Transitions = {}

-- the window length, in beats, a config without transitionBeats plays
Transitions.DEFAULT_BEATS = 2
-- the word BASELINE and ORBIT and HAMMER without a spec use for their entry and exit
local DEFAULT_WORD: Word = WORD.Crossfade
Transitions.DEFAULT_WORD = DEFAULT_WORD
-- the order the window's two words resolve in when they differ: the first one listed plays
local PRECEDENCE: { Word } = {
	WORD.BlackoutReveal,
	WORD.DarkTravel,
	WORD.LayerRemoval,
	WORD.Freeze,
	WORD.Expansion,
	WORD.Collapse,
	WORD.Morph,
	WORD.Crossfade,
}
Transitions.PRECEDENCE = table.freeze(PRECEDENCE)
-- the intervals a blend's path is sampled at for its rate check
Transitions.SAMPLES = 32

function Transitions.resolve(exit: Word, entry: Word): Word
	if exit == entry then
		return exit
	end
	for _, word in PRECEDENCE do
		if word == exit or word == entry then
			return word
		end
	end
	return DEFAULT_WORD
end

local function pose(pan: number?, tilt: number?): RestPose?
	if pan == nil or tilt == nil then
		return nil
	end
	return { pan = pan, tilt = tilt }
end

local function energyAt(c: Compiled, time: number): number
	return Energy.smoothed(c.energy, time, c.config.baselineScan.energySmooth)
end

local function isBaseline(cue: CuePlan): boolean
	return cue.spec == nil and cue.cue.sceneId == SCENE.Baseline
end

local function exitOf(cue: CuePlan): Word
	local spec = cue.spec
	return if spec ~= nil then spec.envelope.spec.exit else DEFAULT_WORD
end

local function entryOf(cue: CuePlan): Word
	local spec = cue.spec
	return if spec ~= nil then spec.envelope.spec.entry else DEFAULT_WORD
end

local function floorCentre(zone: Zone): Vec3
	local c, h = zone.center, zone.halfExtents
	return Vec.new(c.x, c.y - h.y, c.z)
end

-- the zone the asked word reshapes on: the outgoing cue's for collapse, the incoming cue's for expansion
local function centreZone(c: Compiled, span: Span): Zone?
	if span.asked == WORD.Collapse then
		return CueFrame.zoneOf(c, span.out)
	elseif span.asked == WORD.Expansion then
		return CueFrame.zoneOf(c, span.into)
	end
	return nil
end

-- the pose nearest hold aiming at the zone's floor centre, nil when it is unreachable or hold is unknown
local function centreOf(plan: FixturePlan, zone: Zone?, hold: RestPose?): RestPose?
	if zone == nil or hold == nil or not plan.aims then
		return nil
	end
	local aimed = Aim.aimAt(plan.fixture, floorCentre(zone), hold)
	return if aimed.ok then aimed.value else nil
end

local function fixtureEnds(
	c: Compiled,
	span: Span,
	i: number,
	plan: FixturePlan,
	motion: number,
	zone: Zone?
): FixtureEnds
	local hp: number?, ht: number?, hs: number?, hr: Reason? =
		CueFrame.aim(c, i, plan, span.out, span.startTime, span.startBeat, energyAt(c, span.startTime), motion)
	local ip: number?, it: number?, is: number?, ir: Reason? =
		CueFrame.aim(c, i, plan, span.into, span.endTime, span.endBeat, energyAt(c, span.endTime), motion)
	local hold, into = pose(hp, ht), pose(ip, it)
	local centre = centreOf(plan, zone, hold)
	local limits = plan.fixture.limits
	local moveStart, moveDuration, moveFits = span.startTime, 0, true
	if hold ~= nil and into ~= nil and limits ~= nil then
		local move = Motion.planMove(hold, into, Motion.scaledLimits(limits, motion), span.endTime - span.startTime)
		moveFits = move.ok
		if move.ok then
			moveDuration = move.value.duration
			moveStart = span.endTime - moveDuration
		end
	end
	local ends: FixtureEnds = {
		holdPan = hp,
		holdTilt = ht,
		holdSpeed = hs,
		holdReason = hr,
		intoPan = ip,
		intoTilt = it,
		intoSpeed = is,
		intoReason = ir,
		centrePan = if centre ~= nil then centre.pan else nil,
		centreTilt = if centre ~= nil then centre.tilt else nil,
		moveStart = moveStart,
		moveDuration = moveDuration,
		moveFits = moveFits,
	}
	return table.freeze(ends)
end

-- a joint blend from (pan0, tilt0) to (pan1, tilt1) at weight k, or into's aim when an end is unknown
local function blend(
	pan0: number?,
	tilt0: number?,
	pan1: number?,
	tilt1: number?,
	k: number,
	e: FixtureEnds,
	motion: number
): (number?, number?, number?, Reason?)
	if pan0 == nil or tilt0 == nil or pan1 == nil or tilt1 == nil then
		return e.intoPan, e.intoTilt, e.intoSpeed, e.intoReason
	end
	return pan0 + (pan1 - pan0) * k, tilt0 + (tilt1 - tilt0) * k, motion, nil
end

-- dark_travel's planned move from hold to into at songTime
local function travel(e: FixtureEnds, songTime: number, motion: number): (number?, number?, number?, Reason?)
	local hp, ht, ip, it = e.holdPan, e.holdTilt, e.intoPan, e.intoTilt
	if hp == nil or ht == nil or ip == nil or it == nil then
		return e.intoPan, e.intoTilt, e.intoSpeed, e.intoReason
	end
	local k = 1
	if e.moveDuration > 0 then
		k = Motion.smooth5((songTime - e.moveStart) / e.moveDuration)
	elseif songTime < e.moveStart then
		k = 0
	end
	return hp + (ip - hp) * k, ht + (it - ht) * k, motion, nil
end

-- one aiming fixture's aim under word at u through the window
local function aimOf(
	c: Compiled,
	span: Span,
	e: FixtureEnds,
	i: number,
	plan: FixturePlan,
	word: Word?,
	songTime: number,
	beat: number,
	energy: number,
	motion: number,
	u: number
): (number?, number?, number?, Reason?)
	if word == nil or (word == WORD.LayerRemoval and u < HALF) then
		return CueFrame.aim(c, i, plan, span.out, songTime, beat, energy, motion)
	elseif word == WORD.Crossfade or word == WORD.BlackoutReveal or word == WORD.LayerRemoval then
		return e.intoPan, e.intoTilt, if word == WORD.BlackoutReveal then motion else e.intoSpeed, e.intoReason
	elseif word == WORD.Freeze then
		return e.holdPan, e.holdTilt, e.holdSpeed, e.holdReason
	elseif word == WORD.DarkTravel then
		return travel(e, songTime, motion)
	elseif word == WORD.Expansion and u >= HALF then
		return blend(e.centrePan, e.centreTilt, e.intoPan, e.intoTilt, Motion.smooth5(2 * u - 1), e, motion)
	end
	local pan, tilt, _, reason = CueFrame.aim(c, i, plan, span.out, songTime, beat, energy, motion)
	if reason ~= nil and (pan == nil or tilt == nil) then
		return e.intoPan, e.intoTilt, e.intoSpeed, e.intoReason
	end
	if word == WORD.Morph then
		return blend(pan, tilt, e.intoPan, e.intoTilt, Motion.smooth5(u), e, motion)
	end
	local k = if word == WORD.Expansion then Motion.smooth5(2 * u) else Motion.smooth5(u)
	return blend(pan, tilt, e.centrePan, e.centreTilt, k, e, motion)
end

-- whether one joint's sampled positions keep its velocity within vmax and its acceleration within amax (finite
-- differences); an unknown sample (NaN) breaks the path there
local function axisFits(q: { number }, times: { number }, vmax: number, amax: number): boolean
	local previous: number? = nil
	for k = 2, #q do
		local dt, dq = times[k] - times[k - 1], q[k] - q[k - 1]
		if dt > 0 and Vec.finite(dq) then
			local v = dq / dt
			if math.abs(v) > vmax or (previous ~= nil and math.abs(v - previous) / dt > amax) then
				return false
			end
			previous = v
		else
			previous = nil
		end
	end
	return true
end

-- the window's sample beats, their song times and smoothed energies
local function sampleTimes(c: Compiled, span: Span): ({ number }, { number }, { number })
	local samples = Transitions.SAMPLES
	local beats, times, energies = table.create(samples + 1), table.create(samples + 1), table.create(samples + 1)
	for k = 0, samples do
		local beat = span.startBeat + (span.endBeat - span.startBeat) * k / samples
		local t = BeatMap.timeAt(c.map, beat)
		local time = if t ~= nil then t else span.startTime
		beats[k + 1], times[k + 1], energies[k + 1] = beat, time, energyAt(c, time)
	end
	return beats, times, energies
end

-- whether the sampled path of a blend word keeps every aiming fixture within its scaled caps, its centre reachable
local function pathFits(c: Compiled, span: Span, ends: { FixtureEnds }, word: Word, motion: number): boolean
	local beats, times, energies = sampleTimes(c, span)
	local reshapes = word == WORD.Collapse or word == WORD.Expansion
	for i, plan in c.fixtures do
		local limits, e = plan.fixture.limits, ends[i]
		if plan.aims and limits ~= nil then
			if reshapes and e.holdPan ~= nil and e.centrePan == nil then
				return false
			end
			local pans, tilts = table.create(#beats), table.create(#beats)
			for k, beat in beats do
				local u = (k - 1) / Transitions.SAMPLES
				local pan, tilt = aimOf(c, span, e, i, plan, word, times[k], beat, energies[k], motion, u)
				pans[k] = if pan ~= nil then pan else UNKNOWN
				tilts[k] = if tilt ~= nil then tilt else UNKNOWN
			end
			local caps = Motion.scaledLimits(limits, motion)
			local panOk = axisFits(pans, times, caps.panVelocity, caps.panAcceleration)
			if not panOk or not axisFits(tilts, times, caps.tiltVelocity, caps.tiltAcceleration) then
				return false
			end
		end
	end
	return true
end

-- whether every aiming fixture's move to into fits between fromTime and B, from hold (fromBeat nil) or from the
-- outgoing cue's aim at fromBeat
local function movesFit(
	c: Compiled,
	span: Span,
	ends: { FixtureEnds },
	motion: number,
	fromTime: number,
	fromBeat: number?
): boolean
	for i, plan in c.fixtures do
		local limits, e = plan.fixture.limits, ends[i]
		local from = pose(e.holdPan, e.holdTilt)
		if fromBeat ~= nil then
			local pan, tilt = CueFrame.aim(c, i, plan, span.out, fromTime, fromBeat, energyAt(c, fromTime), motion)
			from = pose(pan, tilt)
		end
		local into = pose(e.intoPan, e.intoTilt)
		if plan.aims and limits ~= nil and from ~= nil and into ~= nil then
			if not Motion.planMove(from, into, Motion.scaledLimits(limits, motion), span.endTime - fromTime).ok then
				return false
			end
		end
	end
	return true
end

-- whether word plays dark through its window
local function isDark(word: Word): boolean
	return word == WORD.DarkTravel or word == WORD.BlackoutReveal
end

local function fits(c: Compiled, span: Span, ends: { FixtureEnds }, word: Word, motion: number): boolean
	if word == WORD.Freeze then
		return true
	elseif isDark(word) then
		for i, plan in c.fixtures do
			if plan.aims and not ends[i].moveFits then
				return false
			end
		end
		return true
	elseif word == WORD.Crossfade then
		return movesFit(c, span, ends, motion, span.startTime, nil)
	elseif word == WORD.LayerRemoval then
		return movesFit(c, span, ends, motion, span.midTime, span.midBeat)
	end
	return pathFits(c, span, ends, word, motion)
end

-- one motion scale's plan: the asked word, downgraded to crossfade and then to a cut until it fits; under reduced
-- motion a dark word that can't fit prepositions dark instead (blackout_reveal's aim and light, Downgraded). light is
-- the full plan's light word (nil: this is the full plan)
local function planLeg(c: Compiled, span: Span, motion: number, light: Word?): Leg
	local zone = centreZone(c, span)
	local ends: { FixtureEnds } = {}
	for i, plan in c.fixtures do
		ends[i] = fixtureEnds(c, span, i, plan, motion, zone)
	end
	local asked: Word = span.asked
	local calm = motion < FULL_MOTION
	local word: Word? = asked
	local reason: Reason? = nil
	local prepositioned = false
	if not fits(c, span, ends, asked, motion) then
		reason = REASON.Downgraded
		if calm and isDark(asked) then
			word, prepositioned = WORD.BlackoutReveal, true
		else
			word = if asked == WORD.Crossfade then nil else WORD.Crossfade
			if word ~= nil and not fits(c, span, ends, word, motion) then
				word = nil
			end
		end
	end
	local lightWord: Word? = if prepositioned then word elseif calm then light else word
	return table.freeze({
		word = word,
		reason = reason,
		light = lightWord,
		ends = table.freeze(ends),
	})
end

-- the window ending cue out, nil where the cues leave it no beats
local function spanOf(c: Compiled, out: CuePlan, into: CuePlan, beats: number): Span?
	local b = out.cue.endBeat
	local w = math.min(beats, (b - out.cue.startBeat) * HALF, (into.cue.endBeat - into.cue.startBeat) * HALF)
	local t0, tm, t1 = BeatMap.timeAt(c.map, b - w), BeatMap.timeAt(c.map, b - w * HALF), BeatMap.timeAt(c.map, b)
	if not (w > 0) or t0 == nil or tm == nil or t1 == nil then
		return nil
	end
	return table.freeze({
		startBeat = b - w,
		midBeat = b - w * HALF,
		endBeat = b,
		startTime = t0,
		midTime = tm,
		endTime = t1,
		out = out,
		into = into,
		asked = Transitions.resolve(exitOf(out), entryOf(into)),
	})
end

function Transitions.compile(c: Compiled): Windows
	local config = c.config
	local beats = if config.transitionBeats ~= nil then config.transitionBeats else Transitions.DEFAULT_BEATS
	local windows: Windows = {}
	if not (beats > 0) then
		return table.freeze(windows)
	end
	for k = 1, #c.cues - 1 do
		local out, into = c.cues[k], c.cues[k + 1]
		local span = if isBaseline(out) and isBaseline(into) then nil else spanOf(c, out, into, beats)
		if span ~= nil then
			local full = planLeg(c, span, FULL_MOTION, nil)
			windows[k] =
				table.freeze({ span = span, full = full, calm = planLeg(c, span, config.calmShare, full.light) })
		end
	end
	return table.freeze(windows)
end

-- Window k always bridges cues k and k + 1 (compile); only the references change at publication.
function Transitions.export(windows: Windows): PreparedWindows
	local saved: PreparedWindows = {}
	for k, window in windows do
		local s = window.span
		saved[k] = {
			span = {
				startBeat = s.startBeat,
				midBeat = s.midBeat,
				endBeat = s.endBeat,
				startTime = s.startTime,
				midTime = s.midTime,
				endTime = s.endTime,
				outIndex = k,
				intoIndex = k + 1,
				asked = s.asked,
			},
			full = window.full,
			calm = window.calm,
		}
	end
	return saved
end

function Transitions.hydrate(data: PreparedWindows, cues: { CuePlan }): Windows
	local windows: Windows = {}
	for k, window in data do
		local s = window.span
		local out, into = cues[s.outIndex], cues[s.intoIndex]
		assert(out ~= nil and into ~= nil, "Transitions: prepared cue reference is missing")
		windows[k] = {
			span = {
				startBeat = s.startBeat,
				midBeat = s.midBeat,
				endBeat = s.endBeat,
				startTime = s.startTime,
				midTime = s.midTime,
				endTime = s.endTime,
				out = out,
				into = into,
				asked = s.asked,
			},
			full = window.full,
			calm = window.calm,
		}
	end
	return windows
end

function Transitions.at(windows: Windows, k: number, beat: number): Window?
	local window = windows[k]
	if window ~= nil and beat >= window.span.startBeat and beat < window.span.endBeat then
		return window
	end
	return nil
end

-- the light weights (out, into) of word at u
local function weights(word: Word?, u: number): (number, number)
	if word == nil or word == WORD.Freeze then
		return 1, 0
	elseif isDark(word) then
		return 0, 1
	elseif word == WORD.LayerRemoval then
		if u < HALF then
			return 1 - 2 * u, 0
		end
		return 0, 2 * u - 1
	end
	return 1 - u, u
end

-- one side's light under its family's ceiling (CueFrame.cap), and the ceiling itself when it isn't finite and
-- non-negative, so ShowCore reports it
local function capped(light: number, cap: number?): (number, number?)
	if cap == nil then
		return light, nil
	end
	if not (Vec.finite(cap) and cap >= 0) then
		return light, cap
	end
	return math.min(light, cap), nil
end

-- the window's light, colour and ceiling: the outgoing cue's live (freeze: held at the start) and the incoming cue's
-- live with its pulses held at floor, so the window never pulses faster than the outgoing cue alone, each under its
-- family's ceiling; the dark words' ceiling is DARK
local function lightOf(
	c: Compiled,
	span: Span,
	leg: Leg,
	i: number,
	plan: FixturePlan,
	songTime: number,
	beat: number,
	comfort: ComfortPolicy,
	motion: number,
	u: number
): (number, Vec3?, number?)
	local word: Word? = leg.light
	local a, b = weights(word, u)
	local outLight, outColour: Vec3?, outBad: number? = 0, nil, nil
	if a > 0 then
		local t, at = songTime, beat
		if word == WORD.Freeze then
			t, at = span.startTime, span.startBeat
		end
		outLight, outColour = CueFrame.light(c, i, plan, span.out, t, at, CueFrame.every(c, span.out, at, comfort))
		outLight, outBad = capped(outLight, CueFrame.cap(i, span.out, t, at, motion))
	end
	local intoLight, intoColour: Vec3?, intoBad: number? = 0, nil, nil
	if b > 0 then
		intoLight, intoColour = CueFrame.light(c, i, plan, span.into, songTime, beat, nil)
		intoLight, intoBad = capped(intoLight, CueFrame.cap(i, span.into, songTime, beat, motion))
	end
	local cap: number? = if word ~= nil and isDark(word) then DARK else nil
	if outBad ~= nil or intoBad ~= nil then
		cap = if outBad ~= nil then outBad else intoBad
	end
	return a * outLight + b * intoLight, if a > b then outColour else intoColour, cap
end

function Transitions.sample(
	c: Compiled,
	window: Window,
	i: number,
	plan: FixturePlan,
	songTime: number,
	beat: number,
	energy: number,
	comfort: ComfortPolicy,
	motion: number
): (number?, number?, number?, Reason?, number, Vec3?, number?)
	local span = window.span
	local leg = if motion < FULL_MOTION then window.calm else window.full
	local u = math.clamp((beat - span.startBeat) / (span.endBeat - span.startBeat), 0, 1)
	local pan: number?, tilt: number?, speed: number?, reason: Reason? = nil, nil, nil, REASON.MissingCapability
	if plan.aims then
		pan, tilt, speed, reason = aimOf(c, span, leg.ends[i], i, plan, leg.word, songTime, beat, energy, motion, u)
	end
	if reason == nil then
		reason = leg.reason
	end
	local light, colour, cap = lightOf(c, span, leg, i, plan, songTime, beat, comfort, motion, u)
	return pan, tilt, speed, reason, light, colour, cap
end

return table.freeze(Transitions)
