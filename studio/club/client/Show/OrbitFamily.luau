--!strict
-- prepareData returns immutable numerical scene constants; bind restores evaluator records without sampling.
-- The prepared scene separates prepareCue (pure data) from bindCue (closures and fresh playback scratch).
-- prepare and compile compose those same operations for the authoritative unbaked path.
-- The orbit pattern's PatternFamily (brief 41 item 15): a thin adapter over Orbit, so a scene whose heads row is
-- pattern orbit (ORBIT, COUNTERPOINT) runs as a spec. The spec maps to Orbit's parameters as
-- { zoneId, periodBeats, radiusShare = spreadShare, floor, peak, breathBeats = periodBeats }; each Aim fixture is
-- prepared once per scene (Orbit.prepare, its rate check at the beat map's shortest beat) and every cue aims by
-- Orbit.aim from the cue's start in the cue's keyed direction. The stagger is each fixture's own Fixture.phase, as
-- ORBIT's; the grouping's slots aren't read. Orbit lowers the circle under comfort at run time, so a cue compiles to
-- the same aim at either motion scale.
-- Returns its PatternFamily (SceneTypes), frozen. Pure: no Roblox API, no Kit; requires ShowTypes, SceneTypes, Orbit
-- and ShowNames. ModuleScript at ReplicatedStorage.DalbitClub.Show.OrbitFamily. Mirror of
-- studio/club/client/Show/OrbitFamily.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local SceneTypes = require("./SceneTypes")
local FamilyDataTypes = require("./FamilyDataTypes")
local Orbit = require("./Orbit")

type SceneSpec = ShowTypes.SceneSpec
type OrbitParams = ShowTypes.OrbitParams
type Zone = ShowTypes.Zone
type Reason = ShowTypes.Reason
type ScoreCue = ShowTypes.ScoreCue
type SceneContext = SceneTypes.SceneContext
type CompiledCue = SceneTypes.CompiledCue
type PreparedScene = SceneTypes.PreparedScene
type PatternFamily = SceneTypes.PatternFamily
type SceneData = FamilyDataTypes.SceneData
type CueData = FamilyDataTypes.CueData
type OrbitFixture = Orbit.OrbitFixture

local REASON = ShowNames.Reason

local function paramsOf(spec: SceneSpec): OrbitParams
	return {
		zoneId = spec.zoneId,
		periodBeats = spec.periodBeats,
		radiusShare = spec.spreadShare,
		floor = spec.floor,
		peak = spec.peak,
		breathBeats = spec.periodBeats,
	}
end

local function valid(spec: SceneSpec, zones: { [string]: Zone }): boolean
	return Orbit.valid(paramsOf(spec), zones)
end

local function prepareData(scene: SceneContext): SceneData
	local params = table.freeze(paramsOf(scene.spec))
	local prepared: { [number]: FamilyDataTypes.OrbitConstants } = {}
	local center: ShowTypes.Vec3? = nil
	for i, f in scene.fixtures do
		if scene.aims[i] then
			local p = Orbit.prepare(f, scene.rests[i], params, scene.zone, scene.shortestBeat)
			if center == nil then
				center = table.freeze(p.center)
			end
			local commonCenter = center
			assert(commonCenter ~= nil, "OrbitFamily: missing prepared center")
			prepared[i] =
				table.freeze({ center = commonCenter, radiusX = p.radiusX, radiusZ = p.radiusZ, shares = p.shares })
		end
	end
	return table.freeze({ orbit = table.freeze({ params = params, fixtures = table.freeze(prepared) }) })
end

local function bind(scene: SceneContext, data: SceneData): PreparedScene
	local constants = data.orbit
	assert(constants ~= nil, "OrbitFamily: missing scene data")
	local params = constants.params
	local prepared: { [number]: OrbitFixture } = {}
	for i, p in constants.fixtures do
		prepared[i] = table.freeze({
			fixture = scene.fixtures[i],
			rest = scene.rests[i],
			center = p.center,
			radiusX = p.radiusX,
			radiusZ = p.radiusZ,
			shares = p.shares,
		})
	end
	local function prepareCue(cue: ScoreCue, _motionScale: number): CueData
		local direction = Orbit.direction(cue.variationKey)
		local startBeat = cue.startBeat
		return table.freeze({ orbit = table.freeze({ direction = direction, startBeat = startBeat }) })
	end
	local function bindCue(_cue: ScoreCue, cueData: CueData): CompiledCue
		local plan = cueData.orbit
		assert(plan ~= nil, "OrbitFamily: missing cue data")
		local direction, startBeat = plan.direction, plan.startBeat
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
				return Orbit.aim(fixture, params, startBeat, direction, beat, motionScale)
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

local OrbitFamily: PatternFamily =
	table.freeze({ valid = valid, prepare = prepare, prepareData = prepareData, bind = bind })

return OrbitFamily
