--!strict
-- Saved head-show contract. It contains only compiler values; the baseline source belongs to each live session.
local ShowTypes = require("./ShowTypes")
local ShowCompile = require("./ShowCompile")
local Transitions = require("./Transitions")

export type Config = {
	manifest: ShowTypes.Manifest,
	analysis: ShowTypes.TrackAnalysis,
	seed: number,
	scenes: { ShowTypes.SceneId },
	fits: { [ShowTypes.SceneId]: ShowTypes.SceneFit },
	baselineScan: ShowTypes.BaselineScan,
	orbit: ShowTypes.OrbitParams,
	hammer: ShowTypes.HammerParams,
	calmShare: number,
	hardMax: number,
	planner: ShowTypes.PlannerParams?,
	specs: { [ShowTypes.SceneId]: ShowTypes.SceneSpec }?,
	eventBeats: { number }?,
	set: ShowTypes.SetKind?,
	transitionBeats: number?,
}
export type PreparedShow = {
	config: Config,
	compiled: ShowCompile.PreparedCompiled,
	windows: Transitions.PreparedWindows,
	forced: { [ShowTypes.SceneId]: ShowCompile.PreparedCompiled },
}
local PreparedShow = {}
function PreparedShow.config(config: ShowTypes.ShowConfig): Config
	return {
		manifest = config.manifest,
		analysis = config.analysis,
		seed = config.seed,
		scenes = config.scenes,
		fits = config.fits,
		baselineScan = config.baselineScan,
		orbit = config.orbit,
		hammer = config.hammer,
		calmShare = config.calmShare,
		hardMax = config.hardMax,
		planner = config.planner,
		specs = config.specs,
		eventBeats = config.eventBeats,
		set = config.set,
		transitionBeats = config.transitionBeats,
	}
end
function PreparedShow.bindConfig(data: Config, baselineSource: ShowTypes.BaselineSource): ShowTypes.ShowConfig
	return {
		manifest = data.manifest,
		analysis = data.analysis,
		seed = data.seed,
		scenes = data.scenes,
		fits = data.fits,
		baselineScan = data.baselineScan,
		orbit = data.orbit,
		hammer = data.hammer,
		calmShare = data.calmShare,
		hardMax = data.hardMax,
		planner = data.planner,
		specs = data.specs,
		eventBeats = data.eventBeats,
		set = data.set,
		transitionBeats = data.transitionBeats,
		baselineSource = baselineSource,
	}
end
return table.freeze(PreparedShow)
