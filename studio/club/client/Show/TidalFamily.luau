--!strict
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
local Tide = require("./Tide")

type Reason = ShowTypes.Reason
type ScoreCue = ShowTypes.ScoreCue
type SceneContext = SceneTypes.SceneContext
type CompiledCue = SceneTypes.CompiledCue
type PreparedScene = SceneTypes.PreparedScene
type PatternFamily = SceneTypes.PatternFamily
type TideFixture = Tide.TideFixture

local REASON = ShowNames.Reason

local function prepare(scene: SceneContext): PreparedScene
	local spec = scene.spec
	local shape = Tide.shape(spec)
	local prepared: { [number]: TideFixture } = {}
	for i, f in scene.fixtures do
		if scene.aims[i] then
			local u = scene.grouped.slots[i].u
			prepared[i] = Tide.prepare(f, scene.rests[i], u, spec, scene.zone, scene.shortestBeat)
		end
	end
	local function compile(cue: ScoreCue, _motionScale: number): CompiledCue
		local tide = Tide.compile(cue.startBeat, cue.variationKey, spec.periodBeats, shape)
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
	return table.freeze({ compile = compile })
end

local TidalFamily: PatternFamily = table.freeze({ valid = Tide.valid, prepare = prepare })

return TidalFamily
