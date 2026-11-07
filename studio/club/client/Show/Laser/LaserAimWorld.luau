--!strict
-- LaserAimWorld: a world target as an emitter's aim (brief 51 items 58 and 62). The laser engine's shapes give each beam
-- a world target point; a renderer turns it into the emitter's pan and tilt here, clamped to the emitter's aim span. The
-- inverse of a laser's aim, not a moving head's (Show/Aim is the heads' inverse, in the mount's own frame and limits).
--
-- Frames: the venue's plan frame (RigTypes): x east, y north, z up, studs; yaw counter-clockwise from +x, pitch up from
-- level, radians. A Span is an emitter's reach in that frame: the world yaw at its pan's middle (centre), the pan either
-- side of it, and the lowest and highest elevations a beam runs between. The lens frame is the emitter's yaw then its
-- tilt: local pan counter-clockwise from the lens's forward, local tilt up from the lens's level.
--
-- API:
--   LaserAimWorld.windowSpan(emitter, window) -> Span
--     a new set's span from its Rig.Aims window (degrees): Pan either side of the emitter's yaw, Low to High
--   LaserAimWorld.scanSpan(emitter, window, centre, wallR, wallZ) -> Span
--     a stadium Towers emitter's span from its LaserScan class window (radians): its pan centres on the bearing from
--     the lens to the bowl's centre, its lowest elevation LaserScan.lowest's at that bearing (its line meets the wall
--     of plan radius wallR at height wallZ), its highest the window's
--   LaserAimWorld.spans(emitters, rig, scan, warn) -> { Span? }
--     each emitter's span by its index: windowSpan when rig.Aims has its aim class with a Low, else scanSpan when scan
--     is given and LaserScan.window knows the class (today's stadium classes: their Rig.Aims windows carry no Low, as
--     their lowest is the plan's LaserScan.lowest); nil, warned with the emitter's id, when neither applies
--   LaserAimWorld.solve(span, from, x, y, z) -> (yaw, pitch, clamped)
--     the world yaw and pitch from the point from to (x, y, z), clamped into span; clamped is true when either moved, or
--     when the target is at the lens (no direction: the span's centre at its lowest)
--   LaserAimWorld.toLocal(emitter, yaw, pitch) -> (pan, tilt)
--     a world yaw and pitch in the emitter's lens frame
--   LaserAimWorld.aim(emitter, span, x, y, z) -> (pan, tilt, clamped)
--     solve then toLocal: the reachable aim at a world target and whether it was clamped
--   LaserAimWorld.direction(yaw, pitch) -> (x, y, z)
--     the plan-frame unit direction of a world yaw and pitch
-- Pure: no Roblox API, no Kit; the rig and the scan windows are passed in. Allocation: windowSpan, scanSpan and spans
-- build their records; the rest none. State: none. ModuleScript at ReplicatedStorage.DalbitClub.Show.Laser.LaserAimWorld.
-- Mirror of studio/club/client/Show/Laser/LaserAimWorld.luau. Test: studio/club/tests/show/laser_aim_world.luau.
local LaserScan = require("../../LaserScan")
local RigTypes = require("../../RigTypes")

type Emitter = RigTypes.Emitter
type Point = RigTypes.Point
type Point2 = RigTypes.Point2

export type Span = { centre: number, pan: number, low: number, high: number }
-- today's stadium classes' windows (VenueBeams.laserScan) and what LaserScan reads beside them
export type Scan = {
	classes: LaserScan.Classes,
	names: LaserScan.Names,
	centre: Point2,
	wallR: number,
	wallZ: number,
}
export type Warn = (reason: string, detail: string?) -> ()

local TURN = 2 * math.pi
-- a clamp smaller than this (radians) is rounding, not a move
local CLAMP_EPS = 1e-9

local LaserAimWorld = {}

-- an angle wrapped into (-pi, pi]
local function wrap(a: number): number
	local w = a % TURN
	return if w > math.pi then w - TURN else w
end

function LaserAimWorld.windowSpan(emitter: Emitter, window: RigTypes.KitWindow): Span
	local low = window.Low
	if low == nil then
		error(`a Rig.Aims window without Low has no window span ({emitter.id})`)
	end
	return table.freeze({
		centre = emitter.yaw,
		pan = math.rad(window.Pan),
		low = math.rad(low),
		high = math.rad(window.High),
	})
end

function LaserAimWorld.scanSpan(
	emitter: Emitter,
	window: LaserScan.Window,
	centre: Point2,
	wallR: number,
	wallZ: number
): Span
	local p = emitter.position
	local bearing = math.atan2(centre.y - p.y, centre.x - p.x)
	-- LaserScan's world terms: X = x, Y = z, Z = -y
	local low = LaserScan.lowest(p.x, p.z, -p.y, bearing, centre.x, centre.y, wallR, wallZ)
	return table.freeze({ centre = bearing, pan = window.pan, low = low, high = math.max(window.high, low) })
end

function LaserAimWorld.spans(emitters: { Emitter }, rig: RigTypes.KitRig, scan: Scan?, warn: Warn): { Span? }
	local out: { Span? } = {}
	for i, e in emitters do
		local window = rig.Aims[e.aim]
		local scanWindow = if scan ~= nil then LaserScan.window(scan.classes, scan.names, e.aim) else nil
		if window ~= nil and window.Low ~= nil then
			out[i] = LaserAimWorld.windowSpan(e, window)
		elseif scan ~= nil and scanWindow ~= nil then
			out[i] = LaserAimWorld.scanSpan(e, scanWindow, scan.centre, scan.wallR, scan.wallZ)
		else
			warn("an emitter's aim class has no window in the rig or the scan; it has no span", e.id)
		end
	end
	return out
end

function LaserAimWorld.solve(span: Span, from: Point, x: number, y: number, z: number): (number, number, boolean)
	local dx, dy, dz = x - from.x, y - from.y, z - from.z
	local level = math.sqrt(dx * dx + dy * dy)
	if level + math.abs(dz) <= 0 then
		return span.centre, span.low, true
	end
	local offset = wrap(math.atan2(dy, dx) - span.centre)
	local pitch = math.atan2(dz, level)
	local clampedOffset = math.clamp(offset, -span.pan, span.pan)
	local clampedPitch = math.clamp(pitch, span.low, span.high)
	local moved = math.abs(clampedOffset - offset) > CLAMP_EPS or math.abs(clampedPitch - pitch) > CLAMP_EPS
	return span.centre + clampedOffset, clampedPitch, moved
end

function LaserAimWorld.direction(yaw: number, pitch: number): (number, number, number)
	local level = math.cos(pitch)
	return level * math.cos(yaw), level * math.sin(yaw), math.sin(pitch)
end

function LaserAimWorld.toLocal(emitter: Emitter, yaw: number, pitch: number): (number, number)
	local level = math.cos(pitch)
	local rel = yaw - emitter.yaw
	-- turn by the emitter's yaw, then by its tilt about the lens's right axis
	local x1, y1, z1 = level * math.cos(rel), level * math.sin(rel), math.sin(pitch)
	local c, s = math.cos(emitter.tilt), math.sin(emitter.tilt)
	local x2, z2 = x1 * c + z1 * s, z1 * c - x1 * s
	return math.atan2(y1, x2), math.asin(math.clamp(z2, -1, 1))
end

function LaserAimWorld.aim(emitter: Emitter, span: Span, x: number, y: number, z: number): (number, number, boolean)
	local yaw, pitch, clamped = LaserAimWorld.solve(span, emitter.position, x, y, z)
	local pan, tilt = LaserAimWorld.toLocal(emitter, yaw, pitch)
	return pan, tilt, clamped
end

return table.freeze(LaserAimWorld)
