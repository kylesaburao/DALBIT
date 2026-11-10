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
--   LaserAimWorld.clearanceLow(emitter, anchors, facing, pan) -> number?
--     a lens's Low by item 69's clearance (LowRule Clearance, brief 51 item 94; brief 55 item 25): the steepest dip a
--     beam may take, the one that meets the clearance plane at the nearest point of the wall face (the stands band's
--     inner radius about the halo's centre) the lens reaches within pan of its facing (world yaw, radians):
--     -atan((lens z - the clearance plane) / run), run the shortest plan run from the lens to the wall face over those
--     yaws, along the yaw nearest the lens's outward radial (for a lens inside the face, a ray's run shrinks as it turns
--     toward that radial). A lens facing the centre with a quarter turn of pan runs square to its radial:
--     sqrt(innerR^2 - r^2). Any steeper dip meets the plane over the crowd. LaserHeadroom's fit and the renderer's dip
--     latch hold each actual ray to the clearance; this is the window's outer bound. Radians; nil in a venue without
--     stands
--   LaserAimWorld.windowSpan(emitter, window, names, anchors) -> Span
--     an emitter's span from its Rig.Aims window (degrees): Pan either side of its facing (LaserField.facingOf about the
--     floor's centre: brief 51 item 94, "Centre on facing"), Low (the window's, or its LowRule's for this lens) to High;
--     errors on a window with neither
--   LaserAimWorld.spans(emitters, rig, names, anchors, warn) -> { Span? }
--     each emitter's span by its index: windowSpan when rig.Aims has its aim class with a Low or a LowRule this venue can
--     work out; nil, warned with the emitter's id, otherwise
--   LaserAimWorld.solve(span, from, x, y, z) -> (yaw, pitch, clamped)
--     the world yaw and pitch from the point from to (x, y, z), clamped into span; clamped is true when either moved, or
--     when the target is at the lens (no direction: the span's centre at its lowest)
--   LaserAimWorld.toLocal(emitter, yaw, pitch) -> (pan, tilt)
--     a world yaw and pitch in the emitter's lens frame
--   LaserAimWorld.aim(emitter, span, x, y, z) -> (pan, tilt, clamped)
--     solve then toLocal: the reachable aim at a world target and whether it was clamped
--   LaserAimWorld.direction(yaw, pitch) -> (x, y, z)
--     the plan-frame unit direction of a world yaw and pitch
-- Pure: no Roblox API, no Kit; the rig and its names are passed in. Allocation: windowSpan and spans build their records;
-- the rest none. State: none. ModuleScript at ReplicatedStorage.DalbitClub.Show.Laser.LaserAimWorld.
-- Mirror of studio/club/client/Show/Laser/LaserAimWorld.luau. Test: studio/club/tests/show/laser_aim_world.luau.
local LaserField = require("./LaserField")
local RigTypes = require("../../RigTypes")

type Emitter = RigTypes.Emitter
type Point = RigTypes.Point
type Anchors = RigTypes.Anchors

export type Span = { centre: number, pan: number, low: number, high: number }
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

function LaserAimWorld.clearanceLow(emitter: Emitter, anchors: Anchors, facing: number, pan: number): number?
	local stands = anchors.stands
	if stands == nil then
		return nil
	end
	local c, p = anchors.halo.centre, emitter.position
	local px, py = p.x - c.x, p.y - c.y
	-- the yaw within the pan nearest the outward radial, and the run along it to the wall face
	local yaw = facing + math.clamp(wrap(math.atan2(py, px) - facing), -pan, pan)
	local along = px * math.cos(yaw) + py * math.sin(yaw)
	local run = -along + math.sqrt(along * along - (px * px + py * py - stands.innerR * stands.innerR))
	return -math.atan2(p.z - anchors.ceiling, run)
end

-- a window's Low for an emitter in radians: its own, or its rule's; nil when it has neither or the venue can't work the
-- rule out
local function lowOf(emitter: Emitter, window: RigTypes.KitWindow, names: RigTypes.KitNames, anchors: Anchors): number?
	if window.Low ~= nil then
		return math.rad(window.Low)
	end
	if window.LowRule == names.LowRule.Clearance then
		local facing = LaserField.facingOf(emitter, names, anchors.floorCentre)
		return LaserAimWorld.clearanceLow(emitter, anchors, facing, math.rad(window.Pan))
	end
	return nil
end

function LaserAimWorld.windowSpan(
	emitter: Emitter,
	window: RigTypes.KitWindow,
	names: RigTypes.KitNames,
	anchors: Anchors
): Span
	local low = lowOf(emitter, window, names, anchors)
	if low == nil then
		error(`a Rig.Aims window without a Low or a LowRule this venue works out has no span ({emitter.id})`)
	end
	return table.freeze({
		centre = LaserField.facingOf(emitter, names, anchors.floorCentre),
		pan = math.rad(window.Pan),
		low = low,
		high = math.rad(window.High),
	})
end

function LaserAimWorld.spans(
	emitters: { Emitter },
	rig: RigTypes.KitRig,
	names: RigTypes.KitNames,
	anchors: Anchors,
	warn: Warn
): { Span? }
	local out: { Span? } = {}
	for i, e in emitters do
		local window = rig.Aims[e.aim]
		if window ~= nil and lowOf(e, window, names, anchors) ~= nil then
			out[i] = LaserAimWorld.windowSpan(e, window, names, anchors)
		else
			warn(
				"an emitter's aim class has no window with a Low or a LowRule the venue works out; it has no span",
				e.id
			)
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
