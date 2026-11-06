--!strict
-- prepareData returns immutable numerical scene constants; bind restores evaluator records without sampling.
-- The prepared scene separates prepareCue (pure data) from bindCue (closures and fresh playback scratch).
-- prepare and compile compose those same operations for the authoritative unbaked path.
-- The tidal pattern's PatternFamily (brief 41 item 15): a thin adapter over Tide, so a scene whose heads row is
-- pattern tidal (TIDAL on spatial_banks, AFTERGLOW on distributed) runs as a spec. Each Aim fixture is prepared once
-- per scene at its slot's u (Tide.prepare, its rate check at the beat map's shortest beat); each cue compiles to its
-- keyed direction and reversal interval (Tide.compile) at the scene's shape (Tide.shape: the spec's extras, Tide's
-- header) and aims by Tide.aim. valid is Tide.valid, extras included. Tide shrinks the wave under comfort at
-- run time, so a cue compiles to the same aim at either motion scale.
-- Returns its PatternFamily (SceneTypes), frozen. Pure: no Roblox API, no Kit; requires ShowTypes, ShowNames,
-- SceneTypes and Tide. ModuleScript at ReplicatedStorage.DalbitClub.Show.TidalFamily. Mirror of
-- studio/club/client/Show/TidalFamily.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local SceneTypes = require("./SceneTypes")
local FamilyDataTypes = require("./FamilyDataTypes")
local Tide = require("./Tide")
local Vec = require("./Vec")

type Reason = ShowTypes.Reason
type ScoreCue = ShowTypes.ScoreCue
type SceneContext = SceneTypes.SceneContext
type CompiledCue = SceneTypes.CompiledCue
type PreparedScene = SceneTypes.PreparedScene
type PatternFamily = SceneTypes.PatternFamily
type SceneData = FamilyDataTypes.SceneData
type CueData = FamilyDataTypes.CueData
type TideFixture = Tide.TideFixture

local REASON = ShowNames.Reason

local function prepareData(scene: SceneContext): SceneData
	local shape = Tide.shape(scene.spec)
	local prepared: { [number]: FamilyDataTypes.TideConstants } = {}
	for i, f in scene.fixtures do
		if scene.aims[i] then
			local p =
				Tide.prepare(f, scene.rests[i], scene.grouped.slots[i].u, scene.spec, scene.zone, scene.shortestBeat)
			prepared[i] = table.freeze({
				u = p.u,
				place = p.place,
				alongX = p.alongX,
				amplitude = p.amplitude,
				shares = p.shares,
			})
		end
	end
	return table.freeze({ tidal = table.freeze({ shape = shape, fixtures = table.freeze(prepared) }) })
end

local function bind(scene: SceneContext, data: SceneData): PreparedScene
	local constants = data.tidal
	assert(constants ~= nil, "TidalFamily: missing scene data")
	local spec, shape = scene.spec, constants.shape
	local prepared: { [number]: TideFixture } = {}
	for i, p in constants.fixtures do
		prepared[i] = table.freeze({
			fixture = scene.fixtures[i],
			rest = scene.rests[i],
			u = p.u,
			place = p.place,
			alongX = p.alongX,
			amplitude = p.amplitude,
			shares = p.shares,
			shape = shape,
			scratch = Vec.new(0, 0, 0),
		})
	end
	local function prepareCue(cue: ScoreCue, _motionScale: number): CueData
		local tide = Tide.compile(cue.startBeat, cue.variationKey, spec.periodBeats, shape)
		return table.freeze({ tidal = tide })
	end
	local function bindCue(_cue: ScoreCue, cueData: CueData): CompiledCue
		local plan = cueData.tidal
		assert(plan ~= nil, "TidalFamily: missing cue data")
		local tide = plan
		return table.freeze({
			aim = function(
				index: number,
				_songTime: number,
				beat: number,
				motionScale: number
			): (number?, number?, number, Reason?)
				local fixture = prepared[index]
				if fixture == nil then
					return nil, nil, motionScale, REASON.MissingCapability
				end
				return Tide.aim(fixture, tide, beat, motionScale)
			end,
		})
	end
	local function compile(cue: ScoreCue, motionScale: number): CompiledCue
		return bindCue(cue, prepareCue(cue, motionScale))
	end
	return table.freeze({ compile = compile, prepareCue = prepareCue, bindCue = bindCue })
end

local function prepare(scene: SceneContext): PreparedScene
	return bind(scene, prepareData(scene))
end

local TidalFamily: PatternFamily =
	table.freeze({ valid = Tide.valid, prepare = prepare, prepareData = prepareData, bind = bind })

return TidalFamily
