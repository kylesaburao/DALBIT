--!strict
-- The show core's entry point (brief 41 items 5, 6 and 15): ShowCore.new compiles one track's show from the
-- ShowConfig an adapter fills, and the Show it returns fills one FixtureIntent per manifest fixture each frame. Pure:
-- no Roblox API, no Kit, no venue names, and no module-level state: everything a Show reads is in what new returns,
-- so any number of Shows (venues) run side by side (evaluateForced's cache is the Show's own).
--
--   ShowCore.new(config: ShowConfig, sceneData?) -> Outcome<Show>
--       optional published scene data replaces only family.prepareData; grouping, cue plans and transitions keep
--       their original compiler, and lazy forced cues use the same scene data. With nil data this is the offline oracle.
--       validates the manifest (Manifest.validate; its schemaVersion must be ShowNames.SchemaVersion) and the config
--       (ShowCompile.valid: the seed, calmShare, hardMax, BASELINE's scan, eventBeats, transitionBeats and every listed
--       scene's spec or parameters; a listed scene with no registered family or no spec is invalid), each failure
--       InvalidInput (or
--       the manifest check's own reason); builds the BeatMap from the analysis (its failure passes through), then
--       ShowCompile.compile: the Energy signal, the score, and for the scenes the score plays every fixture's
--       constants, HAMMER's mirror groups, each spec scene's grouping and prepared family, and every cue's plan, all
--       once; then Transitions.compile, every cue boundary's transition window at both motion scales, once (I05). A
--       listed scene the score never plays can't fail new.
--   show.score: ShowScore
--   show.evaluate(songTime: number, comfort: ComfortPolicy, out: { FixtureIntent }) -> number
--       fills out[i] for manifest.fixtures[i] and returns the fixture count. It reuses out's records, creating one only
--       where out[i] is nil, and never touches entries past the count. Every channel of an intent is written here and
--       nowhere else (I03). Per frame:
--         - beat = BeatMap.beatAt(songTime); a non-finite song time writes every intent dark, valid false, reason
--           InvalidInput;
--         - the cue: the last cue starting at or before the beat (binary search) when the beat is before its end,
--           else BASELINE. A cue is whatever span the score gives (a phrase or part of one);
--         - inside the window that ends the cue (Transitions.at), each fixture's raw aim and light are
--           Transitions.sample's (the exit and the next cue's entry, Transitions' header); elsewhere CueFrame's below;
--         - CueFrame: BASELINE: intensity and colour from config.baselineSource, aim from BaselineScan; a spec scene:
--           its family's compiled cue for the aim, and Envelopes.light by the spec's envelope for a lit fixture (dark,
--           0, for one outside the active share's subset); ORBIT and HAMMER without a spec: their own light and aim.
--           Scenes write colour nil (the venue's own). A spec aim with no reason of its own carries the grouping's
--           Downgraded reason when its grouping fell back;
--         - comfort: Comfort.motionScale lowers motion (BASELINE's speed and spread, ORBIT's circle, HAMMER's and a
--           spec cue's calm plan), and pulses take Envelopes.every or Hammer.every (the flash cap, or the floor under
--           reduced motion); comfort only lowers (I04: the beat map never changes);
--         - intensity = Compositor.composeScalar(light, layers, hardMax, 1): never above hardMax or the unit range.
--           layers is none, or one Cap layer (ShowNames.LayerId.SceneCap) holding the frame's light ceiling: a spec
--           cue's family cap (CueFrame.cap, SceneTypes.CompiledCue.cap) or a transition window's (Transitions.sample),
--           so a ceiling only lowers. A light or ceiling that isn't finite and non-negative is dark, valid false,
--           reason InvalidInput;
--         - a fixture without Aim gets pan, tilt and speed nil with reason MissingCapability; an unreachable target
--           gives pan and tilt nil with reason Unreachable (valid stays true, I12); a lowered path gives Downgraded.
--   show.evaluateForced(sceneId: SceneId, songTime: number, comfort: ComfortPolicy, out: { FixtureIntent }) -> number
--       the same frame with sceneId's whole-track forced cue (ShowCompile.forced) in place of the score's, with no
--       transition window (one cue has no boundary). The first
--       call for a scene compiles its cue (both motion scales) and keeps it in this Show's own state; a scene that
--       config.scenes doesn't list (InvalidInput) or whose preparation fails (Hammer.groups' reason) writes every
--       intent dark, valid false, with that reason, and keeps answering so without retrying.
--   show.onsets(comfort: ComfortPolicy) -> Outcome<{ Onset }>
--       every pulse start the heads flash over the track under comfort, for a venue's flash guard:
--       HeadOnsets.fromCompiled over this Show's own compiled show and transition windows, both compiled once in new.
--       Determinism: an intent is a pure function of (songTime, comfort) and the compiled show, so evaluation order, a
--       seek and a late join all agree (A04, A11).
--       Allocation per frame: none in the core itself. The calls it makes allocate: Aim.aimAt's result records (every
--       aiming fixture), BaselineScan's target record, Patterns.orbit's two records (ORBIT), Compositor.composeScalar's
--       layer copy and id set (every capped fixture; the cap layer itself is the Show's own, reused), whatever a
--       family's aim and cap allocate, and whatever config.baselineSource returns (BASELINE). HAMMER's aim and light
--       and Envelopes.light allocate nothing.
-- Requires ShowTypes, ShowNames, BeatMap, Comfort, Compositor, Energy, Manifest, ShowCompile, CueFrame, Transitions,
-- HeadOnsets and Vec. ModuleScript at ReplicatedStorage.DalbitClub.Show.ShowCore. Mirror of
-- studio/club/client/Show/ShowCore.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local BeatMap = require("./BeatMap")
local Comfort = require("./Comfort")
local Compositor = require("./Compositor")
local Energy = require("./Energy")
local Manifest = require("./Manifest")
local ShowCompile = require("./ShowCompile")
local CueFrame = require("./CueFrame")
local Transitions = require("./Transitions")
local HeadOnsets = require("./HeadOnsets")
local Vec = require("./Vec")
local PreparedShow = require("./PreparedShow")
local PreparedSceneData = require("../PreparedSceneData")

type ShowConfig = ShowTypes.ShowConfig
type Show = ShowTypes.Show
type SceneId = ShowTypes.SceneId
type Fixture = ShowTypes.Fixture
type FixtureIntent = ShowTypes.FixtureIntent
type ComfortPolicy = ShowTypes.ComfortPolicy
type Onset = ShowTypes.Onset
type Reason = ShowTypes.Reason
type Vec3 = ShowTypes.Vec3
type Layer = ShowTypes.Layer
type Outcome<T> = ShowTypes.Outcome<T>
type BeatMap = BeatMap.BeatMap
type Compiled = ShowCompile.Compiled
type CuePlan = ShowCompile.CuePlan
type Window = Transitions.Window
type Windows = Transitions.Windows

local REASON = ShowNames.Reason
-- intensities are fractions of the calibrated maximum; the comfort ceiling is the whole range
local INTENSITY_MAX = 1
local DARK = 0
-- no compositor layers: the core is the channel's one writer
local NO_LAYERS: { Layer } = table.freeze({})
local LAYER_ID = ShowNames.LayerId
local LAYER_OP = ShowNames.LayerOp
-- the cap layer's order among layers: the only layer the core writes, so any number orders it
local CAP_PRIORITY = 0

local ShowCore = {}

local function fail<T>(reason: Reason): Outcome<T>
	return { ok = false, reason = reason }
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

-- every intent dark and invalid, with reason
local function darkAll(c: Compiled, out: { FixtureIntent }, reason: Reason): number
	for i, plan in c.fixtures do
		local intent = intentAt(out, i, plan.fixture)
		write(intent, nil, nil, nil, DARK, nil, reason)
		intent.valid = false
	end
	return #c.fixtures
end

-- a Show's own one-layer list for a light ceiling, its value set per fixture where a ceiling applies
local function capLayers(): { Layer }
	return { { id = LAYER_ID.SceneCap, priority = CAP_PRIORITY, op = LAYER_OP.Cap, value = INTENSITY_MAX } }
end

-- the intensity of light under the ceiling cap (nil: none) through the compositor, with cap's InvalidInput
local function compose(c: Compiled, light: number, cap: number?, layers: { Layer }, reason: Reason?): (number, Reason?)
	if not (Vec.finite(light) and light >= 0) or (cap ~= nil and not (Vec.finite(cap) and cap >= 0)) then
		return DARK, REASON.InvalidInput
	end
	if cap == nil then
		return Compositor.composeScalar(light, NO_LAYERS, c.config.hardMax, INTENSITY_MAX), reason
	end
	layers[1].value = cap
	return Compositor.composeScalar(light, layers, c.config.hardMax, INTENSITY_MAX), reason
end

-- every fixture's intent under cue (nil: BASELINE) at songTime and its beat, through window when the beat is in one;
-- layers is the Show's cap layer list
local function frame(
	c: Compiled,
	cue: CuePlan?,
	window: Window?,
	songTime: number,
	beat: number,
	comfort: ComfortPolicy,
	out: { FixtureIntent },
	layers: { Layer }
): number
	local config = c.config
	local motion = Comfort.motionScale(comfort, config.calmShare)
	local energy = Energy.smoothed(c.energy, songTime, config.baselineScan.energySmooth)
	local every = CueFrame.every(c, cue, beat, comfort)
	for i, plan in c.fixtures do
		local pan: number?, tilt: number?, speed: number?, reason: Reason?, light: number, color: Vec3?, cap: number?
		if window ~= nil then
			pan, tilt, speed, reason, light, color, cap =
				Transitions.sample(c, window, i, plan, songTime, beat, energy, comfort, motion)
		else
			pan, tilt, speed, reason = CueFrame.aim(c, i, plan, cue, songTime, beat, energy, motion)
			light, color = CueFrame.light(c, i, plan, cue, songTime, beat, every)
			cap = CueFrame.cap(i, cue, songTime, beat, motion)
		end
		local intensity
		intensity, reason = compose(c, light, cap, layers, reason)
		write(intentAt(out, i, plan.fixture), pan, tilt, speed, intensity, color, reason)
	end
	return #c.fixtures
end

local function evaluator(c: Compiled, windows: Windows): (number, ComfortPolicy, { FixtureIntent }) -> number
	local layers = capLayers()
	return function(songTime: number, comfort: ComfortPolicy, out: { FixtureIntent }): number
		local beat = BeatMap.beatAt(c.map, songTime)
		if beat == nil then
			return darkAll(c, out, REASON.InvalidInput)
		end
		local k = BeatMap.bisectRight(c.starts, beat)
		local cue = if k > 0 and beat < c.cues[k].cue.endBeat then c.cues[k] else nil
		local window = if cue ~= nil then Transitions.at(windows, k, beat) else nil
		return frame(c, cue, window, songTime, beat, comfort, out, layers)
	end
end

-- evaluateForced: each scene's forced cue compiled on its first ask and kept in this Show's own table, a failure
-- kept too, so a scene compiles once and answers the same ever after
local function forcedEvaluator(
	c: Compiled,
	ready: { [string]: Compiled }?
): (SceneId, number, ComfortPolicy, { FixtureIntent }) -> number
	local forced: { [string]: Outcome<Compiled> } = {}
	if ready ~= nil then
		for id, compiled in ready do
			forced[id] = { ok = true, value = compiled }
		end
	end
	local layers = capLayers()
	return function(sceneId: SceneId, songTime: number, comfort: ComfortPolicy, out: { FixtureIntent }): number
		local made = forced[sceneId]
		if made == nil then
			made = if ready ~= nil then fail(REASON.InvalidInput) else ShowCompile.forced(c, sceneId)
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
		return frame(f, f.cues[1], nil, songTime, beat, comfort, out, layers)
	end
end

function ShowCore.new(config: ShowConfig, sceneData: PreparedSceneData.SceneNumerics?): Outcome<Show>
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
	local zones = ShowCompile.zonesOf(config)
	if not ShowCompile.valid(config, zones) then
		return fail(REASON.InvalidInput)
	end
	local compiled = ShowCompile.compile(config, map.value, zones, sceneData)
	if not compiled.ok then
		return fail(compiled.reason)
	end
	local c = compiled.value
	local windows = Transitions.compile(c)
	local show: Show = table.freeze({
		score = c.score,
		evaluate = evaluator(c, windows),
		evaluateForced = forcedEvaluator(c),
		onsets = function(comfort: ComfortPolicy): Outcome<{ Onset }>
			return HeadOnsets.fromCompiled(c, windows, comfort)
		end,
	})
	return { ok = true, value = show }
end

-- Offline preparation retains the compiler as the single source of planning formulas.
function ShowCore.prepare(config: ShowConfig): Outcome<PreparedShow.PreparedShow>
	local checked = Manifest.validate(config.manifest)
	local zones = ShowCompile.zonesOf(config)
	if not checked.ok then
		return fail(checked.reason)
	end
	if config.manifest.schemaVersion ~= ShowNames.SchemaVersion or not ShowCompile.valid(config, zones) then
		return fail(REASON.InvalidInput)
	end
	local map = BeatMap.fromAnalysis(config.analysis)
	if not map.ok then
		return fail(map.reason)
	end
	local made = ShowCompile.prepare(config, map.value, zones)
	if not made.ok then
		return fail(made.reason)
	end
	local c = made.value.compiled
	local forced: { [SceneId]: ShowCompile.PreparedCompiled } = {}
	for scene: SceneId, compiled in made.value.forced do
		forced[scene] = ShowCompile.export(compiled)
	end
	return {
		ok = true,
		value = {
			config = PreparedShow.config(config),
			compiled = ShowCompile.export(c),
			windows = Transitions.export(Transitions.compile(c)),
			forced = forced,
		},
	}
end

function ShowCore.hydrate(data: PreparedShow.PreparedShow, baselineSource: ShowTypes.BaselineSource): Show
	local config = PreparedShow.bindConfig(data.config, baselineSource)
	local c = ShowCompile.hydrate(config, data.compiled)
	local windows = Transitions.hydrate(data.windows, c.cues)
	local forced: { [string]: Compiled } = {}
	for scene, saved in data.forced do
		forced[scene] = ShowCompile.hydrate(config, saved)
	end
	return table.freeze({
		score = c.score,
		evaluate = evaluator(c, windows),
		evaluateForced = forcedEvaluator(c, forced),
		onsets = function(comfort: ComfortPolicy): Outcome<{ Onset }>
			return HeadOnsets.fromCompiled(c, windows, comfort)
		end,
	})
end

return table.freeze(ShowCore)
