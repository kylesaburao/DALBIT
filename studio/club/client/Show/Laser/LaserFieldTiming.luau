--!strict
-- LaserFieldTiming: the shape fields' timing and direction helpers, their contract LaserField's header (fanBeams,
-- meetPoint, turnBars, holdShift, place, turn, hit, flashFloors, flashStep, chase, spread, swing, toward, along).
-- LaserField re-exports each one, so callers name them LaserField.x.
-- Pure: no Roblox API, no Kit, no random source. Allocation: none. State: none. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserFieldTiming. Mirror of
-- studio/club/client/Show/Laser/LaserFieldTiming.luau. Test: studio/club/tests/show/laser_headroom.luau.
local LaserFieldTypes = require("./LaserFieldTypes")
local LaserNames = require("./LaserNames")
local RigTypes = require("../../RigTypes")

type Anchors = RigTypes.Anchors
type Point = RigTypes.Point
type Frame = LaserFieldTypes.Frame
type Layout = LaserFieldTypes.Layout
type Tuning = LaserFieldTypes.Tuning

local TURN = 2 * math.pi
local PHASE = LaserNames.Phase

local LaserFieldTiming = {}

function LaserFieldTiming.fanBeams(layout: Layout, i: number): (number, number)
	local n = layout.emitters[i].beams
	local count = math.min(n, layout.tuning.FanBeams)
	local first = (n - count) // 2 + 1
	if layout.oneBeam and count > 0 then
		return first + (count - 1) // 2, 1
	end
	return first, count
end

function LaserFieldTiming.meetPoint(
	anchors: Anchors,
	tuning: Tuning,
	hop: number,
	height: number?
): (number, number, number)
	local stage, centre = anchors.stage, anchors.floorCentre
	local z = if height ~= nil then height else stage.z
	local place = hop % (tuning.Meet.Spots + 2)
	if place == 0 then
		return stage.x, stage.y, z
	elseif place == 1 then
		return centre.x, centre.y, z
	end
	local a = TURN * (place - 2) / tuning.Meet.Spots
	local halo, share = anchors.halo, tuning.Meet.RadiusShare
	return halo.centre.x + share * halo.rx * math.cos(a), halo.centre.y + share * halo.ry * math.sin(a), z
end

function LaserFieldTiming.turnBars(tuning: Tuning, phase: LaserNames.Phase, step: number?, steps: number?): number
	local bars = tuning.TurnBars
	if phase == PHASE.Drop then
		return bars.Drop
	elseif phase == PHASE.Calm or phase == PHASE.Intro or phase == PHASE.Rest then
		return bars.Soft
	elseif phase == PHASE.Main then
		return bars.Main
	elseif phase == PHASE.Build and step ~= nil and steps ~= nil and steps > 0 then
		local share = math.clamp(step / steps, 0, 1)
		return 1 / (1 / bars.Calm + share * (1 / bars.Drop - 1 / bars.Calm))
	end
	return bars.Calm
end

function LaserFieldTiming.holdShift(tuning: Tuning, hold: number): number
	return tuning.HoldStep * (if hold % 2 == 0 then -1 else 1) / 2
end

function LaserFieldTiming.place(frame: Frame, c: number): number
	return c + frame.shift
end

function LaserFieldTiming.turn(frame: Frame): number
	return TURN * frame.bar / frame.turnBars
end

function LaserFieldTiming.hit(frame: Frame, tuning: Tuning, downbeat: boolean): boolean
	local into = if downbeat then frame.beat else frame.beat % 1
	return into < tuning.HitBeats
end

function LaserFieldTiming.flashFloors(frame: Frame): (number, number)
	local on, gap = frame.flashOn, frame.flashGap
	return if on ~= nil then on else 0, if gap ~= nil then gap else 0
end

function LaserFieldTiming.flashStep(bars: number, frame: Frame): number
	local on = LaserFieldTiming.flashFloors(frame)
	local least = on / frame.barBeats
	if not (bars > 0 and least < math.huge) then
		return bars
	end
	local step = bars
	while step < least do
		step *= 2
	end
	return step
end

function LaserFieldTiming.chase(frame: Frame, count: number, back: boolean): number
	if count <= 1 then
		return 1
	end
	local step = math.floor(frame.bar / frame.chaseStep)
	if not back then
		return step % count + 1
	end
	local period = 2 * (count - 1)
	local at = step % period
	return (if at < count then at else period - at) + 1
end

function LaserFieldTiming.spread(k: number, n: number): number
	return if n > 1 then 2 * (k - 1) / (n - 1) - 1 else k - 1
end

function LaserFieldTiming.swing(frame: Frame, tuning: Tuning): number
	local floor = tuning.EnergyFloor
	return floor + (1 - floor) * math.clamp(frame.energy, 0, 1)
end

function LaserFieldTiming.toward(from: Point, x: number, y: number, z: number): (number, number, number)
	local dx, dy, dz = x - from.x, y - from.y, z - from.z
	local level = math.sqrt(dx * dx + dy * dy)
	return math.atan2(dy, dx), math.atan2(dz, level), math.sqrt(level * level + dz * dz)
end

function LaserFieldTiming.along(from: Point, yaw: number, pitch: number, distance: number): (number, number, number)
	local level = distance * math.cos(pitch)
	return from.x + level * math.cos(yaw), from.y + level * math.sin(yaw), from.z + distance * math.sin(pitch)
end

return table.freeze(LaserFieldTiming)
