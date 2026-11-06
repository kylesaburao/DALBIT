--!strict
-- The show core's scene-family contract (brief 41 item 15): the types a head pattern family and the core share, so
-- every family sits in Scenes' one registry with no casts. Types only: the module returns an empty frozen table. It
-- sits beside ShowTypes because a scene's context holds a BeatMap (BeatMap requires ShowTypes).
--
-- A family's life in one show:
--   - Scenes.valid checks a SceneSpec once (the shared fields, then the family's own valid);
--   - ShowCore.new forms the scene's grouping (Groupings.form), then calls family.prepare(scene) once per scene with
--     its SceneContext, for the per-scene work (per-fixture constants, rate checks). prepareData saves that numerical
--     work and bind restores the evaluator records from saved data without those rate checks;
--   - each cue playing the scene (the score's cues, any span: a phrase or part of one, and the scene's whole-track
--     forced cue) is compiled by prepared.compile(cue, motionScale) twice, at full motion (1) and at the config's
--     calm share, as HAMMER is; the frame uses the compiled cue for its comfort motion scale. prepareCue saves its
--     pure numerical cue plan, and bindCue constructs the same evaluator from that plan without numerical planning;
--   - per frame, compiled.aim(index, songTime, beat, motionScale) gives manifest fixture index's pan, tilt, speed share
--     and reason, allocating nothing beyond what Aim.aimAt returns. pan and tilt nil with Unreachable is an
--     unreachable target (I12); a lowered move is Downgraded. The core only calls aim for Aim fixtures;
--   - per frame, compiled.cap(index, songTime, beat), when the family gives one, is fixture index's light ceiling in
--     [0, 1] (a family's own dark or dim intervals, such as its moves); the core applies it through the compositor as
--     a Cap layer, so it only ever lowers (I03, I04), and leaves the light alone where cap is nil. A ceiling that
--     isn't finite and non-negative makes the fixture dark, valid false, reason InvalidInput.
-- The light is never the family's: the core runs Envelopes by spec.envelope over the lit subset (Groupings.lit).
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.SceneTypes. Mirror of studio/club/client/Show/SceneTypes.luau.
local ShowTypes = require("./ShowTypes")
local BeatMap = require("./BeatMap")
local FamilyDataTypes = require("./FamilyDataTypes")

type Fixture = ShowTypes.Fixture
type RestPose = ShowTypes.RestPose
type Zone = ShowTypes.Zone
type Reason = ShowTypes.Reason
type ScoreCue = ShowTypes.ScoreCue
type SceneId = ShowTypes.SceneId
type SceneSpec = ShowTypes.SceneSpec
type Grouping = ShowTypes.Grouping

-- one fixture's place in its scene's grouping: group in 1..groupCount, u in [0, 1) its position in the grouping's
-- stable order (centred: rank r of n is (r - 0.5) / n; radial_sectors' is its angle round the zone centre in turns),
-- and partner the manifest index of its mirror partner (mirror_pairs only, else nil)
export type GroupSlot = { group: number, groupCount: number, u: number, partner: number? }

-- a scene's grouping as formed: the grouping asked for, the one formed, reason Downgraded when they differ, and one
-- slot per manifest fixture in order (a fixture without Aim holds Groupings.UNGROUPED)
export type Grouped = { asked: Grouping, grouping: Grouping, reason: Reason?, slots: { GroupSlot } }

-- what a family knows of its scene, once per show: the manifest's fixtures in order with their rests and whether
-- each aims, the zones by id and the spec's zone, the beat map and its shortest beat in seconds, and the grouping
export type SceneContext = {
	sceneId: SceneId,
	spec: SceneSpec,
	fixtures: { Fixture },
	rests: { RestPose },
	aims: { boolean },
	zones: { [string]: Zone },
	zone: Zone,
	map: BeatMap.BeatMap,
	shortestBeat: number,
	grouped: Grouped,
}

-- one cue compiled at one motion scale: the aim of manifest fixture index at (songTime, beat) under the frame's
-- comfort motion scale, as (pan?, tilt?, speed share, reason?), and optionally its light ceiling in [0, 1]
export type CompiledCue = {
	aim: (index: number, songTime: number, beat: number, motionScale: number) -> (number?, number?, number, Reason?),
	cap: ((index: number, songTime: number, beat: number) -> number)?,
}

-- Plain immutable family plans; none contains closures or mutable playback scratch.
export type PreparedFamilyScene = FamilyDataTypes.SceneData
export type PreparedFamilyCue = FamilyDataTypes.CueData

-- prepareCue performs numerical planning; bindCue only constructs evaluators and fresh scratch.
-- compile composes those same authoritative operations for unbaked/offline consumers.
export type PreparedScene = {
	compile: (cue: ScoreCue, motionScale: number) -> CompiledCue,
	prepareCue: (cue: ScoreCue, motionScale: number) -> PreparedFamilyCue,
	bindCue: (cue: ScoreCue, data: PreparedFamilyCue) -> CompiledCue,
}

-- a head pattern family: valid checks the family's own spec needs (Scenes.valid has checked the shared fields),
-- prepare does its per-scene work. Each family module returns its PatternFamily, frozen.
export type PatternFamily = {
	valid: (spec: SceneSpec, zones: { [string]: Zone }) -> boolean,
	prepare: (scene: SceneContext) -> PreparedScene,
	prepareData: (scene: SceneContext) -> PreparedFamilyScene,
	bind: (scene: SceneContext, data: PreparedFamilyScene) -> PreparedScene,
}

return table.freeze({})
