--!strict
-- prepareData returns immutable numerical scene constants; bind restores evaluator records without sampling.
-- The prepared scene separates prepareCue (pure data) from bindCue (closures and fresh playback scratch).
-- prepare and compile compose those same operations for the authoritative unbaked path.
-- The hold pattern's PatternFamily (brief 41 item 15; archive docs/12 "REST" and "VOID"): a fixed pose per cue. Each
-- Aim fixture holds one target over the spec's zone for the whole cue, whatever its length (a phrase, part of one or
-- the whole-track forced cue):
--   - the target is the zone's floor centre (c.x, c.y - h.y, c.z) plus spreadShare (h.x (2 kx - 1), 0, h.z (2 kz - 1)),
--     where kx and kz are KeyedRandom.unit over (the cue's variationKey, the fixture's id, the axis name): keyed per
--     fixture and cue, so the heads spread over the zone for any fixture count and any grouping, whatever its slots,
--     and the pose is fixed per cue;
--   - the pose is Aim.aimAt's nearest the fixture's rest, solved once at compile; an unreachable target gives pan and
--     tilt nil with its reason (I12), never a clamped pose;
--   - the cue's entry is followed at the renderer's caps (the scene plans no entry move); the held pose turns no joint,
--     so it is within every cap and never Downgraded, and comfort changes nothing but the speed share;
--   - speed is the frame's motion scale; spec.periodBeats is checked (finite and positive) and moves nothing.
-- The light is never the family's: the core runs Envelopes by spec.envelope.
-- Returns its PatternFamily (SceneTypes), frozen. aim allocates nothing. Pure: no Roblox API, no Kit; requires ShowTypes,
-- ShowNames, SceneTypes, Aim, KeyedRandom and Vec. ModuleScript at ReplicatedStorage.DalbitClub.Show.HoldFamily.
-- Mirror of studio/club/client/Show/HoldFamily.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local SceneTypes = require("./SceneTypes")
local FamilyDataTypes = require("./FamilyDataTypes")
local Aim = require("./Aim")
local KeyedRandom = require("./KeyedRandom")
local Vec = require("./Vec")

type SceneSpec = ShowTypes.SceneSpec
type Fixture = ShowTypes.Fixture
type Zone = ShowTypes.Zone
type Reason = ShowTypes.Reason
type Vec3 = ShowTypes.Vec3
type ScoreCue = ShowTypes.ScoreCue
type SceneContext = SceneTypes.SceneContext
type CompiledCue = SceneTypes.CompiledCue
type PreparedScene = SceneTypes.PreparedScene
type PatternFamily = SceneTypes.PatternFamily
type SceneData = FamilyDataTypes.SceneData
type CueData = FamilyDataTypes.CueData

-- one fixture's held pose in a cue: pan and tilt nil with reason when it can't be held
type Held = FamilyDataTypes.Held

local REASON = ShowNames.Reason
-- the key fields naming each horizontal axis of the target's keyed offset
local AXIS = table.freeze({ X = "x", Z = "z" })
-- shares are in (0, 1]
local SHARE_MIN = 0
local SHARE_MAX = 1
-- a keyed unit value u in [0, 1) maps to the signed offset 2 u - 1
local SIGNED_SCALE = 2
local SIGNED_SHIFT = 1

-- what a fixture without Aim gives: no pose, reason MissingCapability
local UNAIMED: Held = table.freeze({ pan = nil, tilt = nil, reason = REASON.MissingCapability })

local function signed(variationKey: string, id: string, axis: string): number
	return SIGNED_SCALE * KeyedRandom.unit({ variationKey, id, axis }) - SIGNED_SHIFT
end

local function target(scene: SceneContext, fixture: Fixture, variationKey: string): Vec3
	local c, h, s = scene.zone.center, scene.zone.halfExtents, scene.spec.spreadShare
	return Vec.new(
		c.x + s * h.x * signed(variationKey, fixture.id, AXIS.X),
		c.y - h.y,
		c.z + s * h.z * signed(variationKey, fixture.id, AXIS.Z)
	)
end

local function valid(spec: SceneSpec, zones: { [string]: Zone }): boolean
	return zones[spec.zoneId] ~= nil
		and Vec.finite(spec.periodBeats)
		and spec.periodBeats > 0
		and spec.spreadShare > SHARE_MIN
		and spec.spreadShare <= SHARE_MAX
end

local function held(scene: SceneContext, index: number, variationKey: string): Held
	local fixture = scene.fixtures[index]
	if not scene.aims[index] then
		return UNAIMED
	end
	local pose = Aim.aimAt(fixture, target(scene, fixture, variationKey), scene.rests[index])
	if not pose.ok then
		return table.freeze({ pan = nil, tilt = nil, reason = pose.reason })
	end
	return table.freeze({ pan = pose.value.pan, tilt = pose.value.tilt, reason = nil })
end

local function prepareData(_scene: SceneContext): SceneData
	return table.freeze({ hold = true })
end

local function bind(scene: SceneContext, data: SceneData): PreparedScene
	assert(data.hold == true, "HoldFamily: missing scene data")
	local function prepareCue(cue: ScoreCue, _motionScale: number): CueData
		local poses: { Held } = table.create(#scene.fixtures)
		for i in scene.fixtures do
			poses[i] = held(scene, i, cue.variationKey)
		end
		table.freeze(poses)
		return table.freeze({ hold = table.freeze({ poses = poses }) })
	end
	local function bindCue(_cue: ScoreCue, cueData: CueData): CompiledCue
		local plan = cueData.hold
		assert(plan ~= nil, "HoldFamily: missing cue data")
		local poses = plan.poses
		return table.freeze({
			aim = function(
				index: number,
				_songTime: number,
				_beat: number,
				motionScale: number
			): (number?, number?, number, Reason?)
				local pose = poses[index]
				if pose == nil then
					return nil, nil, motionScale, REASON.MissingCapability
				end
				return pose.pan, pose.tilt, motionScale, pose.reason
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

local HoldFamily: PatternFamily =
	table.freeze({ valid = valid, prepare = prepare, prepareData = prepareData, bind = bind })

return HoldFamily
