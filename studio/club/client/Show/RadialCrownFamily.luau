--!strict
-- prepareData returns immutable numerical scene constants; bind restores evaluator records without sampling.
-- The prepared scene separates prepareCue (pure data) from bindCue (closures and fresh playback scratch).
-- prepare and compile compose those same operations for the authoritative unbaked path.
-- The radial_crown pattern's PatternFamily (brief 41 item 15; archive docs/12 SUPERNOVA): a wide crown, every head
-- thrown out to the spread's rim at its radial sector's angle, the whole crown turning slowly, so the impact lands on
-- a decisive, open shape. In a cue from beat b0:
--   - the target is RingPath's ring of the spec's zone at radius share spreadShare and angle
--     u + direction * s * rotation * (beat - b0) / periodBeats turns: u the fixture's GroupSlot.u (radial_sectors: its
--     angle round the zone centre; a fallback grouping's rank still spreads the heads round the ring), direction (+1
--     or -1) Orbit.direction of the cue's variationKey, fixed per cue, rotation turns a period;
--   - s is the turn's factor (I12): at prepare each Aim fixture's worst share of its caps round the whole rim at the
--     full turn rate (the beat map's shortest beat; RingPath.share, skipping the singular cone and unreachable
--     samples as Orbit does) is measured and the scene keeps the worst, so the crown turns as one. Rates are linear
--     in the turn rate, so at compile s is RingPath.rateScale(worst, m, m) at motion scale m: under comfort the crown
--     turns m times as fast, and a turn the caps can't follow is slower, down to a held crown, with reason Downgraded
--     on every frame of the cue. A held crown is still and always fits; its entry is the renderer's caps';
--   - speed is the frame's motionScale; pan and tilt are RingPath.aim's (Unreachable gives nil, never clamped).
-- rotation is the spec's extra radial_rotation (SceneExtras), turns of the crown per periodBeats: default ROTATION, in
-- [0, inf), 0 a held crown; valid checks it.
-- The light is Envelopes' (impact, at Comfort's FlashMaxRate subdivision), never this module's.
-- Returns its PatternFamily (SceneTypes), frozen. Pure: no Roblox API, no Kit; requires ShowTypes, ShowNames,
-- SceneTypes, Orbit, RingPath, SceneExtras and Vec. ModuleScript at ReplicatedStorage.DalbitClub.Show.RadialCrownFamily.
-- Mirror of studio/club/client/Show/RadialCrownFamily.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local SceneTypes = require("./SceneTypes")
local FamilyDataTypes = require("./FamilyDataTypes")
local Orbit = require("./Orbit")
local RingPath = require("./RingPath")
local SceneExtras = require("./SceneExtras")
local Vec = require("./Vec")

type SceneSpec = ShowTypes.SceneSpec
type Zone = ShowTypes.Zone
type Reason = ShowTypes.Reason
type ScoreCue = ShowTypes.ScoreCue
type SceneContext = SceneTypes.SceneContext
type CompiledCue = SceneTypes.CompiledCue
type PreparedScene = SceneTypes.PreparedScene
type PatternFamily = SceneTypes.PatternFamily
type SceneData = FamilyDataTypes.SceneData
type CueData = FamilyDataTypes.CueData
type Ring = RingPath.Ring
type ExtraDef = SceneExtras.ExtraDef

local REASON = ShowNames.Reason
-- the default turns of the crown per periodBeats: one turn in 32 periods, slow against the impacts
local ROTATION = 1 / 32
-- the rate check's points round the rim
local SAMPLES = 192
-- shares are in (0, 1]
local SHARE_MIN = 0
local SHARE_MAX = 1

local ROTATION_DEF = SceneExtras.def(
	ShowNames.Extra.RadialRotation,
	ROTATION,
	0,
	SceneExtras.UNBOUNDED,
	SceneExtras.CLOSED,
	SceneExtras.OPEN
)
local EXTRAS: { ExtraDef } = table.freeze({ ROTATION_DEF })

local function positive(x: number): boolean
	return Vec.finite(x) and x > 0
end

local function valid(spec: SceneSpec, zones: { [string]: Zone }): boolean
	return zones[spec.zoneId] ~= nil
		and positive(spec.periodBeats)
		and spec.spreadShare > SHARE_MIN
		and spec.spreadShare <= SHARE_MAX
		and SceneExtras.valid(spec, EXTRAS)
end

-- the worst share of the scene's Aim fixtures' caps round the rim at the full turn rate
local function measure(scene: SceneContext, ring: Ring, rim: number, rotation: number): number
	local turnRate = rotation / (scene.spec.periodBeats * scene.shortestBeat)
	local worst = 0
	for i, f in scene.fixtures do
		if scene.aims[i] then
			for k = 0, SAMPLES - 1 do
				worst = math.max(worst, RingPath.share(f, ring, k / SAMPLES, turnRate, rim, 0))
			end
		end
	end
	return worst
end

local function prepareData(scene: SceneContext): SceneData
	local spec = scene.spec
	local ring = RingPath.of(scene.zone)
	table.freeze(ring.center)
	local rim = spec.spreadShare
	local rotation = SceneExtras.value(spec, ROTATION_DEF)
	return table.freeze({
		radialCrown = table.freeze({
			ring = ring,
			rim = rim,
			rotation = rotation,
			worst = measure(scene, ring, rim, rotation),
		}),
	})
end

local function bind(scene: SceneContext, data: SceneData): PreparedScene
	local constants = data.radialCrown
	assert(constants ~= nil, "RadialCrownFamily: missing scene data")
	local ring, rim, rotation, worst = constants.ring, constants.rim, constants.rotation, constants.worst
	local slots, period = scene.grouped.slots, scene.spec.periodBeats
	local function prepareCue(cue: ScoreCue, motionScale: number): CueData
		local turn, slowed = RingPath.rateScale(worst, motionScale, motionScale)
		local reason: Reason? = if slowed then REASON.Downgraded else nil
		local spin = Orbit.direction(cue.variationKey) * turn * rotation / period
		local startBeat = cue.startBeat
		return table.freeze({ radialCrown = table.freeze({ spin = spin, startBeat = startBeat, reason = reason }) })
	end
	local function bindCue(_cue: ScoreCue, cueData: CueData): CompiledCue
		local plan = cueData.radialCrown
		assert(plan ~= nil, "RadialCrownFamily: missing cue data")
		local spin, startBeat = plan.spin, plan.startBeat
		local reason: Reason? = plan.reason
		return table.freeze({
			aim = function(
				index: number,
				_songTime: number,
				beat: number,
				scale: number
			): (number?, number?, number, Reason?)
				if not scene.aims[index] then
					return nil, nil, scale, REASON.MissingCapability
				end
				local turns = slots[index].u + spin * (beat - startBeat)
				return RingPath.aim(scene.fixtures[index], scene.rests[index], ring, turns, rim, scale, reason)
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

local RadialCrownFamily: PatternFamily =
	table.freeze({ valid = valid, prepare = prepare, prepareData = prepareData, bind = bind })

return RadialCrownFamily
