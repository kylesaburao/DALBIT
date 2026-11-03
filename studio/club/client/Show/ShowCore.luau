--!strict
-- The show core's entry point (brief 41 items 5, 6 and 15): ShowCore.new compiles one track's show from the
-- ShowConfig an adapter fills, and the Show it returns fills one FixtureIntent per manifest fixture each frame. Pure:
-- no Roblox API, no Kit, no venue names, and no module-level state: everything a Show reads is in what new returns,
-- so any number of Shows (venues) run side by side (evaluateForced's cache is the Show's own).
--
--   ShowCore.new(config: ShowConfig) -> Outcome<Show>
--       validates the manifest (Manifest.validate; its schemaVersion must be ShowNames.SchemaVersion) and the config
--       (ShowCompile.valid: the seed, calmShare, hardMax, BASELINE's scan, eventBeats and every listed scene's spec
--       or parameters; a listed scene with no registered family or no spec is invalid), each failure InvalidInput (or
--       the manifest check's own reason); builds the BeatMap from the analysis (its failure passes through), then
--       ShowCompile.compile: the Energy signal, the score, and for the scenes the score plays every fixture's
--       constants, HAMMER's mirror groups, each spec scene's grouping and prepared family, and every cue's plan, all
--       once. A listed scene the score never plays can't fail new.
--   show.score: ShowScore
--   show.evaluate(songTime: number, comfort: ComfortPolicy, out: { FixtureIntent }) -> number
--       fills out[i] for manifest.fixtures[i] and returns the fixture count. It reuses out's records, creating one only
--       where out[i] is nil, and never touches entries past the count. Every channel of an intent is written here and
--       nowhere else (I03). Per frame:
--         - beat = BeatMap.beatAt(songTime); a non-finite song time writes every intent dark, valid false, reason
--           InvalidInput;
--         - the cue: the last cue starting at or before the beat (binary search) when the beat is before its end,
--           else BASELINE. A cue is whatever span the score gives (a phrase or part of one);
--         - BASELINE: intensity and colour from config.baselineSource, aim from BaselineScan; a spec scene: its
--           family's compiled cue for the aim, and Envelopes.light by the spec's envelope for a lit fixture (dark, 0,
--           for one outside the active share's subset); ORBIT and HAMMER without a spec: their own light and aim.
--           Scenes write colour nil (the venue's own). A spec aim with no reason of its own carries the grouping's
--           Downgraded reason when its grouping fell back;
--         - comfort: Comfort.motionScale lowers motion (BASELINE's speed and spread, ORBIT's circle, HAMMER's and a
--           spec cue's calm plan), and pulses take Envelopes.every or Hammer.every (the flash cap, or the floor under
--           reduced motion); comfort only lowers (I04: the beat map never changes);
--         - intensity = Compositor.composeScalar(light, no layers, hardMax, 1): never above hardMax or the unit
--           range. A light that isn't finite and non-negative is dark, valid false, reason InvalidInput;
--         - a fixture without Aim gets pan, tilt and speed nil with reason MissingCapability; an unreachable target
--           gives pan and tilt nil with reason Unreachable (valid stays true, I12); a lowered path gives Downgraded.
--   show.evaluateForced(sceneId: SceneId, songTime: number, comfort: ComfortPolicy, out: { FixtureIntent }) -> number
--       the same frame with sceneId's whole-track forced cue (ShowCompile.forced) in place of the score's. The first
--       call for a scene compiles its cue (both motion scales) and keeps it in this Show's own state; a scene that
--       config.scenes doesn't list (InvalidInput) or whose preparation fails (Hammer.groups' reason) writes every
--       intent dark, valid false, with that reason, and keeps answering so without retrying.
--       Determinism: an intent is a pure function of (songTime, comfort) and the compiled show, so evaluation order, a
--       seek and a late join all agree (A04, A11).
--       Allocation per frame: none in the core itself. The calls it makes allocate: Aim.aimAt's result records (every
--       aiming fixture), BaselineScan's target record, Patterns.orbit's two records (ORBIT), Compositor.composeScalar's
--       layer copy and id set (every fixture), whatever a family's aim allocates, and whatever config.baselineSource
--       returns (BASELINE). HAMMER's aim and light and Envelopes.light allocate nothing.
-- Requires ShowTypes, ShowNames, BeatMap, Comfort, Compositor, Energy, Manifest, BaselineScan, Orbit, Hammer,
-- Envelopes, ShowCompile and Vec. ModuleScript at ReplicatedStorage.DalbitClub.Show.ShowCore. Mirror of
-- studio/club/client/Show/ShowCore.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local BeatMap = require("./BeatMap")
local Comfort = require("./Comfort")
local Compositor = require("./Compositor")
local Energy = require("./Energy")
local Manifest = require("./Manifest")
local BaselineScan = require("./BaselineScan")
local Orbit = require("./Orbit")
local Hammer = require("./Hammer")
local Envelopes = require("./Envelopes")
local ShowCompile = require("./ShowCompile")
local Vec = require("./Vec")

type ShowConfig = ShowTypes.ShowConfig
type Show = ShowTypes.Show
type SceneId = ShowTypes.SceneId
type Fixture = ShowTypes.Fixture
type FixtureIntent = ShowTypes.FixtureIntent
type ComfortPolicy = ShowTypes.ComfortPolicy
type Zone = ShowTypes.Zone
type Reason = ShowTypes.Reason
type Vec3 = ShowTypes.Vec3
type Layer = ShowTypes.Layer
type Outcome<T> = ShowTypes.Outcome<T>
type BeatMap = BeatMap.BeatMap
type Compiled = ShowCompile.Compiled
type CuePlan = ShowCompile.CuePlan
type FixturePlan = ShowCompile.FixturePlan

local REASON = ShowNames.Reason
local SCENE = ShowNames.SceneId
-- intensities are fractions of the calibrated maximum; the comfort ceiling is the whole range
local INTENSITY_MAX = 1
local DARK = 0
-- no compositor layers: the core is the channel's one writer
local NO_LAYERS: { Layer } = table.freeze({})
-- full motion: comfort never speeds up
local FULL_MOTION = 1

local ShowCore = {}

local function fail<T>(reason: Reason): Outcome<T>
	return { ok = false, reason = reason }
end

local function zonesOf(config: ShowConfig): { [string]: Zone }
	local zones: { [string]: Zone } = {}
	for _, zone in config.manifest.zones do
		zones[zone.id] = zone
	end
	return zones
end

-- the seconds of the beat map segment holding beat
local function beatSeconds(map: BeatMap, beat: number): number
	local times = map.times
	local k = math.clamp(math.floor(beat - map.firstBeat), 0, #times - 2)
	return times[k + 2] - times[k + 1]
end

local function write(
	intent: FixtureIntent,
	pan: number?,
	tilt: number?,
	speed: number?,
	intensity: number,
	color: Vec3?,
	reason: Reason?
)
	intent.pan = pan
	intent.tilt = tilt
	intent.speed = speed
	intent.intensity = intensity
	intent.color = color
	intent.beamWidth = nil
	intent.valid = reason ~= REASON.InvalidInput
	intent.reason = reason
end

-- out[i] for fixture f, created only where it is missing
local function intentAt(out: { FixtureIntent }, i: number, f: Fixture): FixtureIntent
	local intent = out[i]
	if intent == nil then
		intent = { fixtureId = f.id, intensity = DARK, valid = true }
		out[i] = intent
	end
	intent.fixtureId = f.id
	return intent
end

-- one fixture's aim under the cue's scene: (pan, tilt, speed, reason)
local function aimOf(
	c: Compiled,
	i: number,
	plan: FixturePlan,
	cue: CuePlan?,
	songTime: number,
	beat: number,
	energy: number,
	motion: number
): (number?, number?, number?, Reason?)
	if not plan.aims then
		return nil, nil, nil, REASON.MissingCapability
	end
	local spec = if cue ~= nil then cue.spec else nil
	if spec ~= nil then
		local compiled = if motion < FULL_MOTION then spec.calm else spec.full
		local pan: number?, tilt: number?, speed: number, reason: Reason? = compiled.aim(i, songTime, beat, motion)
		if reason == nil then
			reason = spec.reason
		end
		return pan, tilt, speed, reason
	end
	local orbit = plan.orbit
	if cue ~= nil and cue.cue.sceneId == SCENE.Orbit and orbit ~= nil then
		return Orbit.aim(orbit, c.config.orbit, cue.cue.startBeat, cue.direction, beat, motion)
	end
	if cue ~= nil and cue.cue.sceneId == SCENE.Hammer then
		local hammer = if motion < FULL_MOTION then cue.calm else cue.full
		if hammer ~= nil then
			return Hammer.aim(hammer, i, songTime, beat, motion)
		end
	end
	local scan = plan.scan
	if scan == nil then
		return nil, nil, nil, REASON.MissingCapability
	end
	return BaselineScan.aim(scan, c.config.baselineScan, songTime, energy, motion)
end

-- one fixture's light under the cue's scene: (intensity, colour)
local function lightOf(
	c: Compiled,
	i: number,
	plan: FixturePlan,
	cue: CuePlan?,
	songTime: number,
	beat: number,
	every: number?
)
	local config = c.config
	local spec = if cue ~= nil then cue.spec else nil
	if spec ~= nil then
		local light = if spec.lit[i] then Envelopes.light(spec.envelope, spec.slots[i], beat, every) else DARK
		return light, nil :: Vec3?
	end
	if cue ~= nil and cue.cue.sceneId == SCENE.Orbit then
		return Orbit.light(config.orbit, cue.cue.startBeat, beat), nil :: Vec3?
	end
	if cue ~= nil and cue.cue.sceneId == SCENE.Hammer then
		return Hammer.light(config.hammer, plan.group, cue.cue.startBeat, beat, every), nil :: Vec3?
	end
	local source = config.baselineSource(plan.fixture.id, songTime, beat)
	return source.intensity, source.color
end

-- the frame's pulse subdivision for the cue's scene: a spec's envelope, HAMMER's pairs, else none
local function everyOf(c: Compiled, cue: CuePlan?, beat: number, comfort: ComfortPolicy): number?
	if cue == nil then
		return nil
	end
	local spec = cue.spec
	if spec ~= nil then
		return Envelopes.every(spec.envelope.spec, beatSeconds(c.map, beat), comfort)
	end
	if cue.cue.sceneId == SCENE.Hammer then
		return Hammer.every(c.config.hammer, beatSeconds(c.map, beat), comfort)
	end
	return nil
end

-- every intent dark and invalid, with reason
local function darkAll(c: Compiled, out: { FixtureIntent }, reason: Reason): number
	for i, plan in c.fixtures do
		local intent = intentAt(out, i, plan.fixture)
		write(intent, nil, nil, nil, DARK, nil, reason)
		intent.valid = false
	end
	return #c.fixtures
end

-- every fixture's intent under cue (nil: BASELINE) at songTime and its beat
local function frame(
	c: Compiled,
	cue: CuePlan?,
	songTime: number,
	beat: number,
	comfort: ComfortPolicy,
	out: { FixtureIntent }
): number
	local config = c.config
	local motion = Comfort.motionScale(comfort, config.calmShare)
	local energy = Energy.smoothed(c.energy, songTime, config.baselineScan.energySmooth)
	local every = everyOf(c, cue, beat, comfort)
	for i, plan in c.fixtures do
		local pan: number?, tilt: number?, speed: number?, reason: Reason? =
			aimOf(c, i, plan, cue, songTime, beat, energy, motion)
		local light, color = lightOf(c, i, plan, cue, songTime, beat, every)
		if not (Vec.finite(light) and light >= 0) then
			light, reason = DARK, REASON.InvalidInput
		end
		local intensity = Compositor.composeScalar(light, NO_LAYERS, config.hardMax, INTENSITY_MAX)
		write(intentAt(out, i, plan.fixture), pan, tilt, speed, intensity, color, reason)
	end
	return #c.fixtures
end

local function evaluator(c: Compiled): (number, ComfortPolicy, { FixtureIntent }) -> number
	return function(songTime: number, comfort: ComfortPolicy, out: { FixtureIntent }): number
		local beat = BeatMap.beatAt(c.map, songTime)
		if beat == nil then
			return darkAll(c, out, REASON.InvalidInput)
		end
		local k = BeatMap.bisectRight(c.starts, beat)
		local cue = if k > 0 and beat < c.cues[k].cue.endBeat then c.cues[k] else nil
		return frame(c, cue, songTime, beat, comfort, out)
	end
end

-- evaluateForced: each scene's forced cue compiled on its first ask and kept in this Show's own table, a failure
-- kept too, so a scene compiles once and answers the same ever after
local function forcedEvaluator(c: Compiled): (SceneId, number, ComfortPolicy, { FixtureIntent }) -> number
	local forced: { [string]: Outcome<Compiled> } = {}
	return function(sceneId: SceneId, songTime: number, comfort: ComfortPolicy, out: { FixtureIntent }): number
		local made = forced[sceneId]
		if made == nil then
			made = ShowCompile.forced(c, sceneId)
			forced[sceneId] = made
		end
		local beat = BeatMap.beatAt(c.map, songTime)
		if not made.ok then
			return darkAll(c, out, made.reason)
		end
		local f = made.value
		if beat == nil then
			return darkAll(f, out, REASON.InvalidInput)
		end
		return frame(f, f.cues[1], songTime, beat, comfort, out)
	end
end

function ShowCore.new(config: ShowConfig): Outcome<Show>
	local manifest = Manifest.validate(config.manifest)
	if not manifest.ok then
		return fail(manifest.reason)
	end
	if config.manifest.schemaVersion ~= ShowNames.SchemaVersion then
		return fail(REASON.InvalidInput)
	end
	local map = BeatMap.fromAnalysis(config.analysis)
	if not map.ok then
		return fail(map.reason)
	end
	local zones = zonesOf(config)
	if not ShowCompile.valid(config, zones) then
		return fail(REASON.InvalidInput)
	end
	local compiled = ShowCompile.compile(config, map.value, zones)
	if not compiled.ok then
		return fail(compiled.reason)
	end
	local c = compiled.value
	local show: Show = table.freeze({ score = c.score, evaluate = evaluator(c), evaluateForced = forcedEvaluator(c) })
	return { ok = true, value = show }
end

return table.freeze(ShowCore)
