--!strict
-- LaserCoordEclipse: ECLIPSE's pattern figures (brief 85 item 13; the accepted spec's ECLIPSE laser figures,
-- docs/detail-notes/85-coordinated-firing/spec/patterns.py), LaserCoordFigures' ECLIPSE part. Each figure names its own
-- lasers by set and place (RigRows.eclipseId) and gives each of their beams a target; LaserCoordFigures draws them.
--   fixed figures (RunwaySheet, CarouselFence, KickFan, KickFanThin, KickCross, KickCrossThin, BurstFan, BurstRungs,
--   CanopySheet): Kit lists each laser's beams (Beam below). A beam with an End ends there; any other runs along its
--   plan angle (Angle; else Turn off the line to its crossing point Cross studs down the room's centre line from the
--   meeting point; else the laser's facing) to the room's walls (Tuning.Room), where it stands at its far-end height (its
--   Z, else the figure's; CANOPY's from FarLow at value 0 to its top at 1, canopyTop)
--   EclipseIris (RISER): every laser's one beam passes the meeting point at value times Radius to its left (at most Reach
--   of its own distance from the point; value 0 on it), on to the walls at Z
-- The meeting point is the dance floor's edge in front of the DJ on the room axis (meetPoint: Plan.DANCE's east edge inset
-- by Plan.DANCE_STEP, at its middle row), the one point CoordSites gives the heads as their anchors.dj.
-- Frame: the venue's plan frame (RigTypes, x east and y north); angles in Kit are plan degrees, counter-clockwise from +x.
-- API:
--   LaserCoordEclipse.Shapes: { Shape }   the figures this part draws
--   LaserCoordEclipse.Moving: { [Shape]: true }   the figures whose targets follow the coord value (EclipseIris,
--                                         CanopySheet); the rest hold their targets
--   LaserCoordEclipse.count(shape, tuning, layout, i) -> number      beams emitter i has in the figure (0: none)
--   LaserCoordEclipse.target(shape, tuning, layout, i, k, value) -> (x, y, z)   beam k's target (k <= count)
--   LaserCoordEclipse.meetPoint(dance, step) -> (x, y)              the meeting point in plan, from Plan.DANCE (x0, y0,
--                                                                   x1, y1) and Plan.DANCE_STEP (Kit's Dance and
--                                                                   DanceStep carry them to the figures)
--   LaserCoordEclipse.canopyTop(tuning, layout) -> number           CANOPY's far-end height at value 1: FarHigh, lowered
--                                                                   to the highest every sheet beam keeps under the
--                                                                   clearance (the overhead rig's underside)
-- Types: Tuning (Kit.LaserEngine.Shapes.Room.Coord, the fields ECLIPSE's figures read), Beam, Fixed.
-- Pure: no Roblox API, no Kit, no random source. Allocation: none. State: none. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserCoordEclipse. Mirror of
-- studio/club/client/Show/Laser/LaserCoordEclipse.luau. Test: studio/club/tests/show/laser_coord_figures.luau.
local LaserField = require("./LaserField")
local LaserHeadroom = require("./LaserHeadroom")
local LaserNames = require("./LaserNames")
local RigRows = require("../../RigRows")

type Shape = LaserNames.Shape
type Layout = LaserField.Layout

-- one beam of a fixed figure (Kit's Coord tables): End a plan point { x, y, z }, or Angle, or Cross and Turn, or none
-- (the laser's facing); Z its far-end height on the walls
export type Beam = { End: { number }?, Angle: number?, Cross: number?, Turn: number?, Z: number? }
-- a fixed figure: its far-end height, and each set's lasers' beams by place
export type Fixed = { Z: number?, Lasers: { [string]: { { Beam } } } }
export type Tuning = {
	Room: { X0: number, X1: number, Y0: number, Y1: number },
	Dance: { number },
	DanceStep: number,
	RunwaySheet: Fixed,
	CarouselFence: Fixed,
	KickFan: Fixed,
	KickFanThin: Fixed,
	KickCross: Fixed,
	KickCrossThin: Fixed,
	BurstFan: Fixed,
	BurstRungs: Fixed,
	CanopySheet: Fixed & { FarLow: number, FarHigh: number, FarHeld: number },
	EclipseIris: { Radius: number, Reach: number, Z: number },
}

local SHAPE = LaserNames.Shape
-- a ray's parameter under this is parallel to a wall, or behind the lens
local RAY_EPS = 1e-9
-- a Kit beam with neither an End nor a far-end height (its own Z, its figure's, CANOPY's range): Kit's data error
-- Plan.DANCE's fields: { x0, y0, x1, y1 }
local DANCE_Y0, DANCE_X1, DANCE_Y1 = 2, 3, 4
local NO_HEIGHT = "LaserCoordEclipse: a figure's beam has no far-end height in Kit"

local FIXED: { [Shape]: (tuning: Tuning) -> Fixed } = {
	[SHAPE.RunwaySheet] = function(t)
		return t.RunwaySheet
	end,
	[SHAPE.CarouselFence] = function(t)
		return t.CarouselFence
	end,
	[SHAPE.KickFan] = function(t)
		return t.KickFan
	end,
	[SHAPE.KickFanThin] = function(t)
		return t.KickFanThin
	end,
	[SHAPE.KickCross] = function(t)
		return t.KickCross
	end,
	[SHAPE.KickCrossThin] = function(t)
		return t.KickCrossThin
	end,
	[SHAPE.BurstFan] = function(t)
		return t.BurstFan
	end,
	[SHAPE.BurstRungs] = function(t)
		return t.BurstRungs
	end,
	[SHAPE.CanopySheet] = function(t)
		return t.CanopySheet
	end,
}

local SHAPES: { Shape } = { SHAPE.EclipseIris }
for shape in FIXED do
	table.insert(SHAPES, shape)
end
table.sort(SHAPES)

local LaserCoordEclipse = {}

LaserCoordEclipse.Shapes = table.freeze(SHAPES)
LaserCoordEclipse.Moving = table.freeze({ [SHAPE.EclipseIris] = true, [SHAPE.CanopySheet] = true } :: { [Shape]: true })

function LaserCoordEclipse.meetPoint(dance: { number }, step: number): (number, number)
	return dance[DANCE_X1] - step, (dance[DANCE_Y0] + dance[DANCE_Y1]) / 2
end

-- emitter i's beams in a fixed figure: its set's list at its place; nil when the figure has none for it
local function laserBeams(fixed: Fixed, layout: Layout, i: number): { Beam }?
	local e = layout.emitters[i]
	local places = fixed.Lasers[e.set]
	if places == nil then
		return nil
	end
	for place, list in places do
		if RigRows.eclipseId(e.set, place) == e.id then
			return list
		end
	end
	return nil
end

-- whether emitter i is one of ECLIPSE's sets (the iris draws with every one)
local function isEclipse(layout: Layout, i: number): boolean
	local set, names = layout.emitters[i].set, layout.names.Set
	return set == names.Booth or set == names.Stacks or set == names.Walls
end

-- the point where a ray from (x, y) at plan yaw a meets the room's walls
local function onWalls(room: { X0: number, X1: number, Y0: number, Y1: number }, x: number, y: number, a: number)
	local dx, dy = math.cos(a), math.sin(a)
	local t = math.huge
	if dx > RAY_EPS then
		t = math.min(t, (room.X1 - x) / dx)
	elseif dx < -RAY_EPS then
		t = math.min(t, (room.X0 - x) / dx)
	end
	if dy > RAY_EPS then
		t = math.min(t, (room.Y1 - y) / dy)
	elseif dy < -RAY_EPS then
		t = math.min(t, (room.Y0 - y) / dy)
	end
	return x + dx * t, y + dy * t
end

function LaserCoordEclipse.count(shape: Shape, tuning: Tuning, layout: Layout, i: number): number
	if shape == SHAPE.EclipseIris then
		return if isEclipse(layout, i) then 1 else 0
	end
	local fixed = FIXED[shape]
	local list = if fixed ~= nil then laserBeams(fixed(tuning), layout, i) else nil
	return if list ~= nil then #list else 0
end

-- RISER's iris: emitter i's beam past the meeting point at value times Radius to its left, on to the walls
local function irisTarget(tuning: Tuning, layout: Layout, i: number, value: number): (number, number, number)
	local iris = tuning.EclipseIris
	local p = layout.emitters[i].position
	local mx, my = LaserCoordEclipse.meetPoint(tuning.Dance, tuning.DanceStep)
	local dx, dy = mx - p.x, my - p.y
	local n = math.sqrt(dx * dx + dy * dy)
	local r = math.min(iris.Radius * value, iris.Reach * n)
	local px, py = mx - dy / n * r, my + dx / n * r
	local x, y = onWalls(tuning.Room, p.x, p.y, math.atan2(py - p.y, px - p.x))
	return x, y, iris.Z
end

-- a fixed beam's plan yaw from emitter i: its angle, its turn off the line to its crossing point, or the facing
local function yawOf(tuning: Tuning, layout: Layout, i: number, b: Beam): number
	if b.Angle ~= nil then
		return math.rad(b.Angle)
	end
	if b.Cross ~= nil then
		local a = layout.anchors
		local mx, my = LaserCoordEclipse.meetPoint(tuning.Dance, tuning.DanceStep)
		local ux, uy = a.floorCentre.x - mx, a.floorCentre.y - my
		local n = math.sqrt(ux * ux + uy * uy)
		local cx, cy = mx + ux / n * b.Cross, my + uy / n * b.Cross
		local p = layout.emitters[i].position
		return math.atan2(cy - p.y, cx - p.x) + math.rad(b.Turn or 0)
	end
	return layout.facing[i]
end

-- CANOPY's top far-end height: FarHigh, lowered to the highest every sheet beam on the venue's live lasers keeps under
-- the clearance (LaserHeadroom.range: ECLIPSE's overhead rig's underside over the floor), so the whole wave keeps its
-- shape under the rig
function LaserCoordEclipse.canopyTop(tuning: Tuning, layout: Layout): number
	local sheet = tuning.CanopySheet
	local top = sheet.FarHigh
	for _, i in layout.order do
		local list = laserBeams(sheet, layout, i)
		if list == nil then
			continue
		end
		local e = layout.emitters[i]
		for _, b in list do
			local x, y = onWalls(tuning.Room, e.position.x, e.position.y, yawOf(tuning, layout, i, b))
			local _, high, ok = LaserHeadroom.range(layout.bounds, e.position, x, y, e.stage, false)
			if ok then
				top = math.min(top, high)
			end
		end
	end
	return top
end

function LaserCoordEclipse.target(
	shape: Shape,
	tuning: Tuning,
	layout: Layout,
	i: number,
	k: number,
	value: number
): (number, number, number)
	if shape == SHAPE.EclipseIris then
		return irisTarget(tuning, layout, i, value)
	end
	local fixed = FIXED[shape](tuning)
	local b = (laserBeams(fixed, layout, i) :: { Beam })[k]
	local stop = b.End
	if stop ~= nil then
		return stop[1], stop[2], stop[3]
	end
	local z = b.Z or fixed.Z
	local p = layout.emitters[i].position
	local x, y = onWalls(tuning.Room, p.x, p.y, yawOf(tuning, layout, i, b))
	if shape == SHAPE.CanopySheet then
		local low = tuning.CanopySheet.FarLow
		z = low + (LaserCoordEclipse.canopyTop(tuning, layout) - low) * value
	end
	return x, y, assert(z, NO_HEIGHT)
end

return table.freeze(LaserCoordEclipse)
