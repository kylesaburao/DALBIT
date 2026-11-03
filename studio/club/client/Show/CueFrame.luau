--!strict
-- The show core's one-cue frame (brief 41 items 5, 6 and 15): one fixture's aim, light and pulse subdivision under
-- one compiled cue, the pieces ShowCore's frame and Transitions' windows both evaluate. Pure: no Roblox API, no Kit, no
-- venue names, no state.
--
--   CueFrame.beatSeconds(map, beat) -> number      the seconds of the beat map segment holding beat
--   CueFrame.aim(c, i, plan, cue, songTime, beat, energy, motion) -> (pan?, tilt?, speed?, reason?)
--       manifest fixture i under cue (nil: BASELINE): a fixture without Aim gives MissingCapability; a spec scene its
--       family's compiled cue for the motion scale (full at 1, the calm share's below), carrying the grouping's
--       Downgraded reason when the aim has none of its own; ORBIT and HAMMER without a spec their own aim; BASELINE
--       BaselineScan's at the frame's smoothed energy
--   CueFrame.light(c, i, plan, cue, songTime, beat, every) -> (number, Vec3?)
--       the fixture's light and colour: a spec scene Envelopes.light by its envelope for a lit fixture (dark, 0, for
--       one outside the active share's subset), ORBIT and HAMMER without a spec their own, BASELINE
--       config.baselineSource's. Scenes give colour nil (the venue's own)
--   CueFrame.cap(i, cue, songTime, beat, motion) -> number?
--       the fixture's light ceiling: a spec scene's family cue's cap for the motion scale (SceneTypes.CompiledCue.cap),
--       nil where the family gives none and for every other scene
--   CueFrame.every(c, cue, beat, comfort) -> number?
--       the frame's pulse subdivision: a spec's envelope (Envelopes.every), HAMMER's pairs (Hammer.every), else nil
--   CueFrame.zoneOf(c, cue) -> Zone      the zone the cue plays over: a spec's zoneId, ORBIT's, HAMMER's, else
--                                         BASELINE's scan zone
-- aim, light and every allocate nothing themselves; the calls they make allocate as ShowCore's header lists. Requires
-- ShowTypes, ShowNames, BeatMap, BaselineScan, Orbit, Hammer, Envelopes and ShowCompile (types). ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.CueFrame. Mirror of studio/club/client/Show/CueFrame.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local BeatMap = require("./BeatMap")
local BaselineScan = require("./BaselineScan")
local Orbit = require("./Orbit")
local Hammer = require("./Hammer")
local Envelopes = require("./Envelopes")
local ShowCompile = require("./ShowCompile")

type ComfortPolicy = ShowTypes.ComfortPolicy
type Reason = ShowTypes.Reason
type Vec3 = ShowTypes.Vec3
type Zone = ShowTypes.Zone
type BeatMap = BeatMap.BeatMap
type Compiled = ShowCompile.Compiled
type CuePlan = ShowCompile.CuePlan
type FixturePlan = ShowCompile.FixturePlan

local REASON = ShowNames.Reason
local SCENE = ShowNames.SceneId
-- intensities are fractions of the calibrated maximum: a fixture outside the lit subset is dark
local DARK = 0
-- full motion: comfort never speeds up
local FULL_MOTION = 1

local CueFrame = {}

function CueFrame.beatSeconds(map: BeatMap, beat: number): number
	local times = map.times
	local k = math.clamp(math.floor(beat - map.firstBeat), 0, #times - 2)
	return times[k + 2] - times[k + 1]
end

function CueFrame.aim(
	c: Compiled,
	i: number,
	plan: FixturePlan,
	cue: CuePlan?,
	songTime: number,
	beat: number,
	energy: number,
	motion: number
): (number?, number?, number?, Reason?)
	if not plan.aims then
		return nil, nil, nil, REASON.MissingCapability
	end
	local spec = if cue ~= nil then cue.spec else nil
	if spec ~= nil then
		local compiled = if motion < FULL_MOTION then spec.calm else spec.full
		local pan: number?, tilt: number?, speed: number, reason: Reason? = compiled.aim(i, songTime, beat, motion)
		if reason == nil then
			reason = spec.reason
		end
		return pan, tilt, speed, reason
	end
	local orbit = plan.orbit
	if cue ~= nil and cue.cue.sceneId == SCENE.Orbit and orbit ~= nil then
		return Orbit.aim(orbit, c.config.orbit, cue.cue.startBeat, cue.direction, beat, motion)
	end
	if cue ~= nil and cue.cue.sceneId == SCENE.Hammer then
		local hammer = if motion < FULL_MOTION then cue.calm else cue.full
		if hammer ~= nil then
			return Hammer.aim(hammer, i, songTime, beat, motion)
		end
	end
	local scan = plan.scan
	if scan == nil then
		return nil, nil, nil, REASON.MissingCapability
	end
	return BaselineScan.aim(scan, c.config.baselineScan, songTime, energy, motion)
end

function CueFrame.light(
	c: Compiled,
	i: number,
	plan: FixturePlan,
	cue: CuePlan?,
	songTime: number,
	beat: number,
	every: number?
): (number, Vec3?)
	local config = c.config
	local spec = if cue ~= nil then cue.spec else nil
	if spec ~= nil then
		local light = if spec.lit[i] then Envelopes.light(spec.envelope, spec.slots[i], beat, every) else DARK
		return light, nil
	end
	if cue ~= nil and cue.cue.sceneId == SCENE.Orbit then
		return Orbit.light(config.orbit, cue.cue.startBeat, beat), nil
	end
	if cue ~= nil and cue.cue.sceneId == SCENE.Hammer then
		return Hammer.light(config.hammer, plan.group, cue.cue.startBeat, beat, every), nil
	end
	local source = config.baselineSource(plan.fixture.id, songTime, beat)
	return source.intensity, source.color
end

function CueFrame.cap(i: number, cue: CuePlan?, songTime: number, beat: number, motion: number): number?
	local spec = if cue ~= nil then cue.spec else nil
	if spec == nil then
		return nil
	end
	local compiled = if motion < FULL_MOTION then spec.calm else spec.full
	local cap = compiled.cap
	return if cap ~= nil then cap(i, songTime, beat) else nil
end

function CueFrame.every(c: Compiled, cue: CuePlan?, beat: number, comfort: ComfortPolicy): number?
	if cue == nil then
		return nil
	end
	local spec = cue.spec
	if spec ~= nil then
		return Envelopes.every(spec.envelope.spec, CueFrame.beatSeconds(c.map, beat), comfort)
	end
	if cue.cue.sceneId == SCENE.Hammer then
		return Hammer.every(c.config.hammer, CueFrame.beatSeconds(c.map, beat), comfort)
	end
	return nil
end

function CueFrame.zoneOf(c: Compiled, cue: CuePlan?): Zone
	local config = c.config
	local zoneId = config.baselineScan.zoneId
	local spec = if cue ~= nil then cue.spec else nil
	if spec ~= nil then
		zoneId = spec.envelope.spec.zoneId
	elseif cue ~= nil and cue.cue.sceneId == SCENE.Orbit then
		zoneId = config.orbit.zoneId
	elseif cue ~= nil and cue.cue.sceneId == SCENE.Hammer then
		zoneId = config.hammer.zoneId
	end
	return c.zones[zoneId]
end

return table.freeze(CueFrame)
