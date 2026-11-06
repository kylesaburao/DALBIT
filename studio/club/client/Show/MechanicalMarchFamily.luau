--!strict
-- prepareData returns immutable numerical scene constants; bind restores evaluator records without sampling.
-- The prepared scene separates prepareCue (pure data) from bindCue (closures and fresh playback scratch).
-- prepare and compile compose those same operations for the authoritative unbaked path.
-- The mechanical_march pattern's PatternFamily (brief 41 item 15; archive docs/07 "Mechanical march": discrete poses
-- joined by constrained motion in dark or dim intervals), for MACHINE (mirror_pairs, alternating light, period 8).
-- Every value is a pure function of (beat, song time) and the cue's compiled plan, so a seek or a late join agrees with
-- every frame (A04, A11).
--   - Steps: step k (k = 0, 1, ...) starts on beat b0 + k P, P = spec.periodBeats, b0 the cue's start; the last is cut
--     at the cue's end, so a cue shorter than P is one held step and a whole-track cue many.
--   - Poses: the rig steps between the POSES set, one per step, keyed by (variationKey, k) with KeyedRandom and never
--     the previous step's, so every step is a real step and the sequence is fixed per cue. A pose is a line of the
--     fan at bearing turns, its centre shifted by (shiftX, shiftZ): a fan fixture with slot o = 2u - 1 (its
--     GroupSlot's u) aims at the zone's floor centre plus spreadShare (h.x (m shiftX + (1 - m) o cos a), 0,
--     h.z (m shiftZ + (1 - m) o sin a)), a = 2 pi turns, m the shift share, so every target stays inside the spread
--     and a lone head (o = 0) steps too. m is the spec's extra march_shift_share (SceneExtras): default SHIFT_SHARE,
--     in (0, 1), so two poses never share a slot's point and the fan line never collapses; valid checks it.
--   - Groups: a fixture in group 2 with a partner (mirror_pairs' right side) takes its partner's target reflected
--     across spec.mirror, as HAMMER's B side does; every other Aim fixture (the left side, the solos, any other
--     grouping's fixtures) is a fan fixture. Under the alternating envelope the pairs' crossing lines alternate.
--   - Moves (the windows the cap holds at the floor, below): the move into step k >= 1 occupies the tail of
--     [b0 + (k - 1) P, b0 + k P): it is Motion.planMove from step k - 1's pose, landing exactly on beat b0 + k P and
--     starting as late as it can (its duration d before that beat's time); between moves every head is still. A move
--     that can't fit in its step is downgraded: the fixture holds its previous pose through the step, reason
--     Downgraded, never squeezed (I12). Step 0 has no planned move (the cue's entry is the renderer's). An
--     unreachable target gives pan and tilt nil with reason Unreachable for that step. StepMoves plans the holds.
--   - Comfort: each cue compiles at its motion scale s (StepMoves.scaled: velocity times s, acceleration s^2, jerk
--     s^3, so a move takes 1/s as long and may downgrade); speed is the frame's motion scale. Aim is Hammer.aim's.
-- The light is the core's (the spec's envelope); the family only caps it: its compiled cue's cap is spec.floor while
-- the fixture's own move runs, [moveStart, moveStart + d) in song seconds, and 1 elsewhere, so every move runs at or
-- below the floor and the envelope plays unchanged between moves (the core applies it as one Cap layer, which only
-- lowers). cap allocates nothing.
-- Returns its PatternFamily (SceneTypes), frozen. Pure: no Roblox API, no Kit; requires ShowTypes, ShowNames,
-- SceneTypes, Aim, BeatMap, Hammer, KeyedRandom, SceneExtras, StepMoves and Vec. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.MechanicalMarchFamily. Mirror of
-- studio/club/client/Show/MechanicalMarchFamily.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local SceneTypes = require("./SceneTypes")
local FamilyDataTypes = require("./FamilyDataTypes")
local Aim = require("./Aim")
local BeatMap = require("./BeatMap")
local Hammer = require("./Hammer")
local KeyedRandom = require("./KeyedRandom")
local SceneExtras = require("./SceneExtras")
local StepMoves = require("./StepMoves")
local Vec = require("./Vec")

type SceneSpec = ShowTypes.SceneSpec
type MirrorPlane = ShowTypes.MirrorPlane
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
type HammerHold = Hammer.HammerHold
type HammerPlan = Hammer.HammerPlan
type ExtraDef = SceneExtras.ExtraDef

-- one pose of the march: the fan line's bearing in turns and its centre's shift, as shares of the spread
export type MarchPose = { turns: number, shiftX: number, shiftZ: number }

-- a fixture's part in the march: a fan slot o, or the partner whose target it mirrors
type Role = FamilyDataTypes.Role

-- where the march plays: the zone, the spread share, the poses' shift share and the mirror plane
type Layout = { zone: Zone, spread: number, shift: number, mirror: MirrorPlane? }

local TAU = 2 * math.pi
-- mirror_pairs' right side, whose fixtures mirror their partner
local RIGHT_GROUP = 2
-- shares are in (0, 1]
local SHARE_MIN = 0
local SHARE_MAX = 1
-- the default share of the spread a pose's centre shift takes; the fan line keeps the rest
local SHIFT_SHARE = 0.35
local SHIFT_SHARE_DEF = SceneExtras.def(
	ShowNames.Extra.MarchShiftShare,
	SHIFT_SHARE,
	SHARE_MIN,
	SHARE_MAX,
	SceneExtras.OPEN,
	SceneExtras.OPEN
)
local EXTRAS: { ExtraDef } = table.freeze({ SHIFT_SHARE_DEF })

-- the march's poses: the two diagonals, the 1/8-turn line shifted to either side along z and the 3/8-turn line to
-- either side along x. Lines of the two bearings differ only in x for a slot, and their shifts differ in z, so any
-- two poses put every slot on a different point and every step moves every head
local POSES: { MarchPose } = table.freeze({
	table.freeze({ turns = 1 / 8, shiftX = 0, shiftZ = 1 }),
	table.freeze({ turns = 3 / 8, shiftX = 1, shiftZ = 0 }),
	table.freeze({ turns = 1 / 8, shiftX = 0, shiftZ = -1 }),
	table.freeze({ turns = 3 / 8, shiftX = -1, shiftZ = 0 }),
})

local function valid(spec: SceneSpec, zones: { [string]: Zone }): boolean
	return zones[spec.zoneId] ~= nil
		and Vec.finite(spec.periodBeats)
		and spec.periodBeats > 0
		and spec.spreadShare > SHARE_MIN
		and spec.spreadShare <= SHARE_MAX
		and SceneExtras.valid(spec, EXTRAS)
end

-- step k's pose index: keyed, never the previous step's
local function poseIndex(variationKey: string, k: number, previous: number?): number
	local u = KeyedRandom.unit({ variationKey, KeyedRandom.fromInt(k) })
	if previous == nil then
		return math.floor(u * #POSES) + 1
	end
	return (previous + math.floor(u * (#POSES - 1))) % #POSES + 1
end

-- a fan slot's target in a pose
local function fanPoint(layout: Layout, o: number, pose: MarchPose): Vec3
	local spread, shift = layout.spread, layout.shift
	local c, h, a = layout.zone.center, layout.zone.halfExtents, TAU * pose.turns
	local x = shift * pose.shiftX + (1 - shift) * o * math.cos(a)
	local z = shift * pose.shiftZ + (1 - shift) * o * math.sin(a)
	return Vec.new(c.x + spread * h.x * x, c.y - h.y, c.z + spread * h.z * z)
end

-- each Aim fixture's role from its grouping slot
local function rolesOf(scene: SceneContext): { [number]: Role }
	local roles: { [number]: Role } = {}
	for i in scene.fixtures do
		if scene.aims[i] then
			local slot = scene.grouped.slots[i]
			local partner = slot.partner
			if slot.group == RIGHT_GROUP and partner ~= nil and scene.spec.mirror ~= nil then
				roles[i] = table.freeze({ partner = partner })
			else
				roles[i] = table.freeze({ slot = 2 * slot.u - 1 })
			end
		end
	end
	return table.freeze(roles)
end

-- a fixture's target in a pose: its fan point, or its partner's reflected; nil when neither can be formed
local function target(roles: { [number]: Role }, layout: Layout, i: number, pose: MarchPose): Vec3?
	local role = roles[i]
	local slot = role.slot
	if slot ~= nil then
		return fanPoint(layout, slot, pose)
	end
	local partner = role.partner
	local partnerRole = if partner ~= nil then roles[partner] else nil
	local partnerSlot = if partnerRole ~= nil then partnerRole.slot else nil
	local mirror = layout.mirror
	if partnerSlot == nil or mirror == nil then
		return nil
	end
	local reflected = Aim.reflect(fanPoint(layout, partnerSlot, pose), mirror.point, mirror.normal)
	return if reflected.ok then reflected.value else nil
end

-- the cue's steps: first beats, their song times (nil for a beat with no time) and poses
local function stepsOf(scene: SceneContext, cue: ScoreCue): ({ number }, { number? }, { MarchPose })
	local starts: { number }, times: { number? }, poses: { MarchPose } = {}, {}, {}
	local period = scene.spec.periodBeats
	local k = 0
	local previous: number? = nil
	while cue.startBeat + k * period < cue.endBeat do
		local beat = cue.startBeat + k * period
		local index = poseIndex(cue.variationKey, k, previous)
		starts[k + 1] = beat
		times[k + 1] = BeatMap.timeAt(scene.map, beat)
		poses[k + 1] = POSES[index]
		previous = index
		k += 1
	end
	return starts, times, poses
end

local function compileCue(scene: SceneContext, roles: { [number]: Role }, cue: ScoreCue, scale: number): HammerPlan
	local starts, maybeTimes, poses = stepsOf(scene, cue)
	-- a step whose beat has no song time keeps the previous time and has no target (Unreachable)
	local times: { number } = table.create(#starts)
	for k in starts do
		local t = maybeTimes[k]
		times[k] = if t ~= nil then t elseif k > 1 then times[k - 1] else 0
	end
	local spec = scene.spec
	local layout: Layout = table.freeze({
		zone = scene.zone,
		spread = spec.spreadShare,
		shift = SceneExtras.value(spec, SHIFT_SHARE_DEF),
		mirror = spec.mirror,
	})
	local perFixture: { { HammerHold } } = {}
	for i, f in scene.fixtures do
		local limits = f.limits
		if limits == nil or roles[i] == nil then
			perFixture[i] = table.freeze({})
		else
			local targets: { Vec3? } = table.create(#starts)
			for k, pose in poses do
				targets[k] = if maybeTimes[k] ~= nil then target(roles, layout, i, pose) else nil
			end
			perFixture[i] = StepMoves.plan(f, scene.rests[i], targets, times, StepMoves.scaled(limits, scale))
		end
	end
	return table.freeze({ scale = scale, holdStarts = table.freeze(starts), fixtures = table.freeze(perFixture) })
end

-- the ceiling that leaves the light alone
local UNCAPPED = 1

-- fixture index's light ceiling at (time, beat): floor while its move into the next step runs, else UNCAPPED
local function capAt(plan: HammerPlan, floor: number, index: number, time: number, beat: number): number
	local holds = plan.fixtures[index]
	if holds == nil or #holds == 0 then
		return UNCAPPED
	end
	local k = math.clamp(BeatMap.bisectRight(plan.holdStarts, beat), 1, #holds)
	local nextHold = holds[k + 1]
	if nextHold == nil or nextHold.moveDuration <= 0 then
		return UNCAPPED
	end
	local start = nextHold.moveStart
	return if time >= start and time < start + nextHold.moveDuration then floor else UNCAPPED
end

local function prepareData(scene: SceneContext): SceneData
	return table.freeze({ mechanicalMarch = table.freeze({ roles = rolesOf(scene), floor = scene.spec.floor }) })
end

local function bind(scene: SceneContext, data: SceneData): PreparedScene
	local constants = data.mechanicalMarch
	assert(constants ~= nil, "MechanicalMarchFamily: missing scene data")
	local roles, floor = constants.roles, constants.floor
	local function prepareCue(cue: ScoreCue, motionScale: number): CueData
		local plan = compileCue(scene, roles, cue, motionScale)
		return table.freeze({ mechanicalMarch = plan })
	end
	local function bindCue(_cue: ScoreCue, cueData: CueData): CompiledCue
		local plan = cueData.mechanicalMarch
		assert(plan ~= nil, "MechanicalMarchFamily: missing cue data")

		return table.freeze({
			cap = function(index: number, songTime: number, beat: number): number
				return capAt(plan, floor, index, songTime, beat)
			end,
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

local MechanicalMarchFamily: PatternFamily =
	table.freeze({ valid = valid, prepare = prepare, prepareData = prepareData, bind = bind })

return MechanicalMarchFamily
