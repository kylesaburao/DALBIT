--!strict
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

local function prepare(scene: SceneContext): PreparedScene
	local params = table.freeze(paramsOf(scene.spec))
	local prepared: { [number]: OrbitFixture } = {}
	for i, f in scene.fixtures do
		if scene.aims[i] then
			prepared[i] = Orbit.prepare(f, scene.rests[i], params, scene.zone, scene.shortestBeat)
		end
	end
	local function compile(cue: ScoreCue, _motionScale: number): CompiledCue
		local direction = Orbit.direction(cue.variationKey)
		local startBeat = cue.startBeat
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
	return table.freeze({ compile = compile })
end

local OrbitFamily: PatternFamily = table.freeze({ valid = valid, prepare = prepare })

return OrbitFamily
