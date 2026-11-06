--!strict
-- prepareData returns immutable numerical scene constants; bind restores evaluator records without sampling.
-- The prepared scene separates prepareCue (pure data) from bindCue (closures and fresh playback scratch).
-- prepare and compile compose those same operations for the authoritative unbaked path.
-- The pendulum pattern's PatternFamily (brief 41 item 15): a thin adapter over Pendulum, so a scene whose heads row is
-- pattern pendulum (HYPNOSIS on spatial_banks) runs as a spec. Each Aim fixture is prepared once per scene at its slot
-- (Pendulum.prepare: its centre aim, its bank's side and its amplitude bounds at the beat map's shortest beat); each
-- cue compiles to its keyed direction (Pendulum.compile) and aims by Pendulum.aim. Pendulum shrinks the swing under
-- comfort at run time, so a cue compiles to the same aim at either motion scale.
-- Returns its PatternFamily (SceneTypes), frozen. Pure: no Roblox API, no Kit; requires ShowTypes, ShowNames,
-- SceneTypes and Pendulum. ModuleScript at ReplicatedStorage.DalbitClub.Show.PendulumFamily. Mirror of
-- studio/club/client/Show/PendulumFamily.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local SceneTypes = require("./SceneTypes")
local FamilyDataTypes = require("./FamilyDataTypes")
local Pendulum = require("./Pendulum")

type Reason = ShowTypes.Reason
type ScoreCue = ShowTypes.ScoreCue
type SceneContext = SceneTypes.SceneContext
type CompiledCue = SceneTypes.CompiledCue
type PreparedScene = SceneTypes.PreparedScene
type PatternFamily = SceneTypes.PatternFamily
type SceneData = FamilyDataTypes.SceneData
type CueData = FamilyDataTypes.CueData
type PendulumFixture = Pendulum.PendulumFixture

local REASON = ShowNames.Reason

local function prepareData(scene: SceneContext): SceneData
	local prepared: { [number]: FamilyDataTypes.PendulumConstants } = {}
	for i, f in scene.fixtures do
		if scene.aims[i] then
			local p =
				Pendulum.prepare(f, scene.rests[i], scene.grouped.slots[i], scene.spec, scene.zone, scene.shortestBeat)
			prepared[i] = table.freeze({
				centre = table.freeze({ pan = p.centre.pan, tilt = p.centre.tilt }),
				fallback = p.fallback,
				side = p.side,
				u = p.u,
				slotLag = p.slotLag,
				wanted = p.wanted,
				velocityBound = p.velocityBound,
				otherBound = p.otherBound,
				room = p.room,
			})
		end
	end
	return table.freeze({ pendulum = table.freeze({ fixtures = table.freeze(prepared) }) })
end

local function bind(scene: SceneContext, data: SceneData): PreparedScene
	local constants = data.pendulum
	assert(constants ~= nil, "PendulumFamily: missing scene data")
	local spec = scene.spec
	local prepared: { [number]: PendulumFixture } = {}
	for i, p in constants.fixtures do
		prepared[i] = table.freeze({
			fixture = scene.fixtures[i],
			centre = p.centre,
			fallback = p.fallback,
			side = p.side,
			u = p.u,
			slotLag = p.slotLag,
			wanted = p.wanted,
			velocityBound = p.velocityBound,
			otherBound = p.otherBound,
			room = p.room,
		})
	end
	local function prepareCue(cue: ScoreCue, _motionScale: number): CueData
		local swing = Pendulum.compile(cue.startBeat, cue.variationKey, spec.periodBeats)
		return table.freeze({ pendulum = swing })
	end
	local function bindCue(_cue: ScoreCue, cueData: CueData): CompiledCue
		local plan = cueData.pendulum
		assert(plan ~= nil, "PendulumFamily: missing cue data")
		local swing = plan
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
				return Pendulum.aim(fixture, swing, beat, motionScale)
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

local PendulumFamily: PatternFamily =
	table.freeze({ valid = Pendulum.valid, prepare = prepare, prepareData = prepareData, bind = bind })

return PendulumFamily
