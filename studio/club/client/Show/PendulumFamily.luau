--!strict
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
local Pendulum = require("./Pendulum")

type Reason = ShowTypes.Reason
type ScoreCue = ShowTypes.ScoreCue
type SceneContext = SceneTypes.SceneContext
type CompiledCue = SceneTypes.CompiledCue
type PreparedScene = SceneTypes.PreparedScene
type PatternFamily = SceneTypes.PatternFamily
type PendulumFixture = Pendulum.PendulumFixture

local REASON = ShowNames.Reason

local function prepare(scene: SceneContext): PreparedScene
	local spec = scene.spec
	local prepared: { [number]: PendulumFixture } = {}
	for i, f in scene.fixtures do
		if scene.aims[i] then
			local slot = scene.grouped.slots[i]
			prepared[i] = Pendulum.prepare(f, scene.rests[i], slot, spec, scene.zone, scene.shortestBeat)
		end
	end
	local function compile(cue: ScoreCue, _motionScale: number): CompiledCue
		local swing = Pendulum.compile(cue.startBeat, cue.variationKey, spec.periodBeats)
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
	return table.freeze({ compile = compile })
end

local PendulumFamily: PatternFamily = table.freeze({ valid = Pendulum.valid, prepare = prepare })

return PendulumFamily
