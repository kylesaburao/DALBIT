--!strict
-- prepareData returns immutable numerical scene constants; bind restores evaluator records without sampling.
-- The prepared scene separates prepareCue (pure data) from bindCue (closures and fresh playback scratch).
-- prepare and compile compose those same operations for the authoritative unbaked path.
-- The hold_fan pattern's PatternFamily (brief 41 item 15): a thin adapter over Hammer's plans, so a scene whose heads
-- row is pattern hold_fan (HAMMER, FRACTURE, IGNITION) runs as a spec. The spec maps to Hammer's parameters with
-- holdBeats = periodBeats and spreadShare; the fan's groups come from the scene's grouping, not Hammer.groups: a
-- fixture in group 2 with a partner (mirror_pairs' right side) is HAMMER's group B and mirrors its partner's target
-- across spec.mirror, and every other Aim fixture is group A with fan slot o = 2u - 1. Under mirror_pairs this is
-- exactly Hammer.groups (the same lefts and solos in id order). Each cue compiles by Hammer.compile at its motion
-- scale and aims by Hammer.aim. The light is Envelopes', never Hammer.light.
-- Returns its PatternFamily (SceneTypes), frozen. Pure: no Roblox API, no Kit; requires ShowTypes,
-- SceneTypes, Hammer, Patterns and Vec. ModuleScript at ReplicatedStorage.DalbitClub.Show.HoldFanFamily. Mirror of
-- studio/club/client/Show/HoldFanFamily.luau.
local ShowTypes = require("./ShowTypes")
local SceneTypes = require("./SceneTypes")
local FamilyDataTypes = require("./FamilyDataTypes")
local Hammer = require("./Hammer")
local Patterns = require("./Patterns")
local Vec = require("./Vec")

type SceneSpec = ShowTypes.SceneSpec
type HammerParams = ShowTypes.HammerParams
type MirrorPlane = ShowTypes.MirrorPlane
type Zone = ShowTypes.Zone
type Reason = ShowTypes.Reason
type ScoreCue = ShowTypes.ScoreCue
type SceneContext = SceneTypes.SceneContext
type CompiledCue = SceneTypes.CompiledCue
type PreparedScene = SceneTypes.PreparedScene
type PatternFamily = SceneTypes.PatternFamily
type SceneData = FamilyDataTypes.SceneData
type CueData = FamilyDataTypes.CueData
type HammerGroups = Hammer.HammerGroups

local GROUP = Patterns.PairGroup
-- mirror_pairs' right side, whose fixtures mirror their partner
local RIGHT_GROUP = 2
-- shares are in (0, 1]
local SHARE_MIN = 0
local SHARE_MAX = 1

-- the plane a scene without mirror pairs carries for Hammer's record: no fixture is group B then, so it is never read
local UNUSED_PLANE: MirrorPlane = table.freeze({
	point = table.freeze(Vec.new(0, 0, 0)),
	normal = table.freeze(Vec.new(1, 0, 0)),
	centerTolerance = 0,
	maximumMismatch = 1,
})

local function paramsOf(spec: SceneSpec): HammerParams
	local plane = if spec.mirror ~= nil then spec.mirror else UNUSED_PLANE
	return {
		zoneId = spec.zoneId,
		holdBeats = spec.periodBeats,
		spreadShare = spec.spreadShare,
		planePoint = plane.point,
		planeNormal = plane.normal,
		centerTolerance = plane.centerTolerance,
		maximumMismatch = plane.maximumMismatch,
		floor = spec.floor,
		peak = spec.peak,
		every = spec.pulseEvery,
		width = spec.pulseWidth,
	}
end

local function valid(spec: SceneSpec, zones: { [string]: Zone }): boolean
	return zones[spec.zoneId] ~= nil
		and Vec.finite(spec.periodBeats)
		and spec.periodBeats > 0
		and spec.spreadShare > SHARE_MIN
		and spec.spreadShare <= SHARE_MAX
end

local function groupsOf(scene: SceneContext): HammerGroups
	local groups: HammerGroups = { group = {}, slot = {}, partner = {} }
	for i, f in scene.fixtures do
		if scene.aims[i] then
			local slot = scene.grouped.slots[i]
			local partner = slot.partner
			if slot.group == RIGHT_GROUP and partner ~= nil then
				groups.group[f.id] = GROUP.B
				groups.partner[f.id] = scene.fixtures[partner].id
			else
				groups.group[f.id] = GROUP.A
				groups.slot[f.id] = 2 * slot.u - 1
			end
		end
	end
	table.freeze(groups.group)
	table.freeze(groups.slot)
	table.freeze(groups.partner)
	return table.freeze(groups)
end

local function prepareData(scene: SceneContext): SceneData
	return table.freeze({
		holdFan = table.freeze({ params = table.freeze(paramsOf(scene.spec)), groups = groupsOf(scene) }),
	})
end

local function bind(scene: SceneContext, data: SceneData): PreparedScene
	local constants = data.holdFan
	assert(constants ~= nil, "HoldFanFamily: missing scene data")
	local params, groups = constants.params, constants.groups
	local function prepareCue(cue: ScoreCue, motionScale: number): CueData
		local plan =
			Hammer.compile(scene.fixtures, scene.rests, groups, params, scene.zone, scene.map, cue, motionScale)
		return table.freeze({ holdFan = plan })
	end
	local function bindCue(_cue: ScoreCue, cueData: CueData): CompiledCue
		local plan = cueData.holdFan
		assert(plan ~= nil, "HoldFanFamily: missing cue data")

		return table.freeze({
			aim = function(
				index: number,
				songTime: number,
				beat: number,
				scale: number
			): (number?, number?, number, Reason?)
				return Hammer.aim(plan, index, songTime, beat, scale)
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

local HoldFanFamily: PatternFamily =
	table.freeze({ valid = valid, prepare = prepare, prepareData = prepareData, bind = bind })

return HoldFanFamily
