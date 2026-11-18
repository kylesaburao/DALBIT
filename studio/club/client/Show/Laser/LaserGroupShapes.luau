--!strict
-- LaserGroupShapes: the neighbour group level's shapes (brief 51 items 10, 12, 14, 30, 31, 32 and 93): the emitters of
-- one cluster (a stadium tower's lasers, ECLIPSE's truss or wall) drawing one shape together, every beam of the group's
-- fans numbered across it (j of J: each live emitter's place in the group, then its fan's beams). Each laser draws the
-- part of a shape it faces (item 93): along a line shape (sheet, cage, joined fan, X, crossfire) the places go by how far
-- each laser's facing points along the line (LaserField.rankAlong), so each takes the share on its side; elsewhere they
-- go by slot in azimuth order; a target behind a laser leaves that beam dark (LaserField.put). Group
-- shapes mirror (item 6): a pair's primary computes and its partner draws the mirror image (LaserField.putPair); converge
-- alone doesn't, since every group meets at the one meeting point wherever it stands (symmetric when it stands on the
-- mirror's axis).
-- Targets are held to the clearance by LaserField. Angles and lengths are Kit.LaserEngine.Shapes.Group's; the turn and
-- the meeting point the frame's (items 34 and 35). A beam's place along a line shape and across a chase's fan takes the
-- frame's hold step (LaserField.place, brief 55 item 15), so a beam the shape holds still steps at each hold's end.
--   converge    -- every beam on a ring round the meeting point, Converge across as the shape opens and closing to the
--               -- point itself over the shape's length (item 31: tightening each step), turning once a turn; a laser
--               -- whose beam to the point would be lifted off it by the clearance or held off it by its window
--               -- (LaserField.reaches, brief 55 items 25 and 32) stays dark
--   sheet       -- the beams evenly along a line through the meeting point, square to the group's bearing to it,
--               -- SheetShare of the halo's radius either way, drifting SheetSwing across the floor once a turn
--   joined_fan  -- one fan Joined wide from the group's centre toward the meeting point, its beams the group's, swinging
--               -- the fan level's Sweep once a turn
--   cross_x     -- groups paired in azimuth order: each aims its joined fan at the point between the meeting point and
--               -- its pair's centre, so the two cross in an X; the pairs' partners mirror it
--   crossfire   -- every group fires along one line over the floor's centre at the meeting point's height, square to its
--               -- bearing, Cross either way: groups facing across the floor meet head on; a hit on each beat
--   cage        -- the sheet, turned Cage either way of square by the group's parity in azimuth order, so neighbouring
--               -- sheets cross into a grid
--   group_chase -- each emitter's fan on its facing at the meeting point's elevation (LaserField.fanAim), one emitter lit
--               -- at a time across the group's drawing members and back (LaserField.rankIn: a thinned layer chases
--               -- over its own lasers), a chase step each (item 31: speeding as the turn quickens); a group of one
--               -- drawing laser steps on and off on alternate chase steps, lit on even ones
--   tunnel      -- the beams on a circle Tunnel across, square to the line from the group's centre to the meeting
--               -- point, turning once a turn: a tube of light (item 30)
-- API:
--   LaserGroupShapes.Shapes: { Shape }      the shapes this module draws
--   LaserGroupShapes.Mirrored: { [Shape]: true }   the shapes drawn mirrored: all but converge
--   LaserGroupShapes.evaluate(shape, layout, frame, members) -> boolean
--     writes every member's beams for the frame (members: emitter indices, nil every live one; an emitter's fan beams
--     only, the rest dark); false, writing nothing, for a shape this level doesn't draw
-- Pure: no Roblox API, no Kit, no random source. Allocation: none. State: none. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserGroupShapes. Mirror of studio/club/client/Show/Laser/LaserGroupShapes.luau.
-- Test: studio/club/tests/show/laser_group_shapes.luau.
local LaserField = require("./LaserField")
local LaserNames = require("./LaserNames")

type Layout = LaserField.Layout
type Frame = LaserField.Frame
type Shape = LaserNames.Shape

local SHAPE = LaserNames.Shape
local TURN = 2 * math.pi

-- one beam's place: emitter i in group g, beam j of the group's J by slot, beam c of its fan's n -> its target, lit and
-- hit
type Field = (
	layout: Layout,
	frame: Frame,
	i: number,
	g: number,
	j: number,
	jn: number,
	c: number,
	n: number
) -> (number, number, number, boolean, boolean)

-- the unit plan direction from the group's centre to the meeting point
local function bearing(layout: Layout, g: number, frame: Frame): (number, number)
	local c, m = layout.groupCentre[g], frame.meet
	local dx, dy = m.x - c.x, m.y - c.y
	local d = math.sqrt(dx * dx + dy * dy)
	if d <= 0 then
		return 1, 0
	end
	return dx / d, dy / d
end

-- a point on the line through (px, py) along (ux, uy), u of the way along its half length h either way
local function onLine(px: number, py: number, ux: number, uy: number, h: number, u: number): (number, number)
	return px + ux * h * u, py + uy * h * u
end

-- beam c of emitter i's n across a line shape along (ux, uy), -1 to 1: the laser's place by its facing (item 93),
-- with the frame's hold step
local function across(
	layout: Layout,
	frame: Frame,
	i: number,
	c: number,
	n: number,
	jn: number,
	ux: number,
	uy: number
): number
	return LaserField.spread((LaserField.rankAlong(layout, i, ux, uy) - 1) * n + LaserField.place(frame, c), jn)
end

-- the group's place in azimuth order
local function rank(layout: Layout, g: number): number
	return table.find(layout.groupOrder, g) or 1
end

-- a joined fan from the group's centre toward a point, beam c of emitter i's n at its share across it
local function joined(
	layout: Layout,
	frame: Frame,
	i: number,
	c: number,
	n: number,
	jn: number,
	tx: number,
	ty: number,
	tz: number
): (number, number, number)
	local centre = layout.groupCentre[layout.groupOf[i]]
	local yaw, pitch, reach = LaserField.toward(centre, tx, ty, tz)
	local u = across(layout, frame, i, c, n, jn, -math.sin(yaw), math.cos(yaw))
	local swing = math.rad(layout.tuning.Fan.Sweep) * LaserField.swing(frame, layout.tuning)
	local offset = u * math.rad(layout.tuning.Group.Joined) / 2 + swing * math.sin(LaserField.turn(frame))
	return LaserField.along(centre, yaw + offset, pitch, reach)
end

-- the sheet's line, turned by angle from square to the group's bearing; beam c of emitter i's n at its share along it
local function sheet(layout: Layout, frame: Frame, i: number, c: number, n: number, jn: number, angle: number)
	local bx, by = bearing(layout, layout.groupOf[i], frame)
	local ca, sa = math.cos(angle), math.sin(angle)
	local ux, uy = -by * ca - bx * sa, bx * ca - by * sa
	local u = across(layout, frame, i, c, n, jn, ux, uy)
	local halo = layout.anchors.halo
	local group = layout.tuning.Group
	local drift = group.SheetSwing * halo.rx * math.sin(LaserField.turn(frame))
	local m = frame.meet
	return onLine(m.x + bx * drift, m.y + by * drift, ux, uy, group.SheetShare * halo.rx, u)
end

local FIELDS: { [Shape]: Field } = {
	[SHAPE.Converge] = function(layout, frame, i, _g, j, jn)
		local closed = math.clamp(frame.bar / frame.length, 0, 1)
		local r = layout.tuning.Group.Converge * (1 - closed)
		local a = TURN * (j - 1) / jn + LaserField.turn(frame)
		local m = frame.meet
		-- a laser whose beam to the meeting point would be lifted off it (item 79: reached level or from below) or
		-- held off it by its window (brief 55 item 32) is left out, dark by design like a target behind its laser
		local lit = LaserField.reaches(layout, i, m.x, m.y, m.z)
		return m.x + r * math.cos(a), m.y + r * math.sin(a), m.z, lit, false
	end,
	[SHAPE.Sheet] = function(layout, frame, i, _g, _j, jn, c, n)
		local x, y = sheet(layout, frame, i, c, n, jn, 0)
		return x, y, frame.meet.z, true, false
	end,
	[SHAPE.JoinedFan] = function(layout, frame, i, _g, _j, jn, c, n)
		local m = frame.meet
		local x, y, z = joined(layout, frame, i, c, n, jn, m.x, m.y, m.z)
		return x, y, z, true, false
	end,
	[SHAPE.CrossX] = function(layout, frame, i, g, _j, jn, c, n)
		local order = layout.groupOrder
		local r = rank(layout, g)
		local pair = if r % 2 == 1 then order[r % #order + 1] else order[r - 1]
		local m, other = frame.meet, layout.groupCentre[pair]
		local x, y, z = joined(layout, frame, i, c, n, jn, (m.x + other.x) / 2, (m.y + other.y) / 2, m.z)
		return x, y, z, true, false
	end,
	[SHAPE.Crossfire] = function(layout, frame, i, g, _j, jn, c, n)
		local bx, by = bearing(layout, g, frame)
		local f = layout.anchors.floorCentre
		local x, y = onLine(f.x, f.y, -by, bx, layout.tuning.Group.Cross, across(layout, frame, i, c, n, jn, -by, bx))
		return x, y, frame.meet.z, true, LaserField.hit(frame, layout.tuning, false)
	end,
	[SHAPE.Cage] = function(layout, frame, i, g, _j, jn, c, n)
		local side = if rank(layout, g) % 2 == 1 then 1 else -1
		local x, y = sheet(layout, frame, i, c, n, jn, side * math.rad(layout.tuning.Group.Cage))
		return x, y, frame.meet.z, true, false
	end,
	[SHAPE.GroupChase] = function(layout, frame, i, g, _j, _jn, c, n)
		local e = layout.emitters[i]
		local yaw, pitch, reach = LaserField.fanAim(layout, i, frame.meet)
		local u = LaserField.spread(LaserField.place(frame, c), n) * math.rad(layout.tuning.Fan.Spread) / 2
		local x, y, z = LaserField.along(e.position, yaw + u, pitch, reach)
		local place, count = LaserField.rankIn(layout, layout.groups[g], i, true)
		if count <= 1 then
			-- no neighbour to hand the beam to: a lone laser is lit on every other step (each holds a flash)
			local step = math.floor(frame.bar / LaserField.flashStep(frame.chaseStep, frame))
			return x, y, z, step % 2 == 0, false
		end
		return x, y, z, place == LaserField.chase(frame, count, true), false
	end,
	[SHAPE.Tunnel] = function(layout, frame, _i, g, j, jn)
		local centre, m = layout.groupCentre[g], frame.meet
		local ax, ay, az = m.x - centre.x, m.y - centre.y, m.z - centre.z
		local len = math.sqrt(ax * ax + ay * ay + az * az)
		if len <= 0 then
			return m.x, m.y, m.z, true, false
		end
		ax, ay, az = ax / len, ay / len, az / len
		-- the circle's axes: level and square to the line, then square to both
		local level = math.sqrt(ax * ax + ay * ay)
		local ux, uy = if level > 0 then -ay / level else 1, if level > 0 then ax / level else 0
		local vx, vy, vz = -az * uy, az * ux, ax * uy - ay * ux
		local a = TURN * (j - 1) / jn + LaserField.turn(frame)
		local r = layout.tuning.Group.Tunnel
		local c, s = r * math.cos(a), r * math.sin(a)
		return m.x + c * ux + s * vx, m.y + c * uy + s * vy, m.z + s * vz, true, false
	end,
}

local SHAPES: { Shape } = {}
for shape in FIELDS do
	table.insert(SHAPES, shape)
end
table.sort(SHAPES)
local MIRRORED: { [Shape]: true } = {
	[SHAPE.Sheet] = true,
	[SHAPE.JoinedFan] = true,
	[SHAPE.CrossX] = true,
	[SHAPE.Crossfire] = true,
	[SHAPE.Cage] = true,
	[SHAPE.GroupChase] = true,
	[SHAPE.Tunnel] = true,
}

local LaserGroupShapes = {}

LaserGroupShapes.Shapes = table.freeze(SHAPES)
LaserGroupShapes.Mirrored = table.freeze(MIRRORED)

-- an emitter's beams (and, mirrored, its partner's): its fan beams by the field, the rest dark
local function draw(layout: Layout, frame: Frame, field: Field, i: number, mirrored: boolean)
	local g = layout.groupOf[i]
	local first, n = LaserField.fanBeams(layout, i)
	local jn = #layout.groups[g] * n
	local base = (layout.slot[i] - 1) * n
	for k = 1, #layout.beams[i] do
		local c = k - first + 1
		if c >= 1 and c <= n then
			local x, y, z, lit, hit = field(layout, frame, i, g, base + c, jn, c, n)
			if mirrored then
				LaserField.putPair(layout, i, k, x, y, z, lit, hit)
			else
				LaserField.put(layout, i, k, x, y, z, lit, hit, false)
			end
		elseif mirrored then
			LaserField.dark(layout, i, k)
		else
			local b = layout.beams[i][k]
			b.lit, b.hit = false, false
		end
	end
end

function LaserGroupShapes.evaluate(shape: Shape, layout: Layout, frame: Frame, members: { number }?): boolean
	local field = FIELDS[shape]
	if field == nil then
		return false
	end
	local mirrored = MIRRORED[shape] == true
	for _, i in LaserField.select(layout, members) do
		if layout.member[i] and (not mirrored or LaserField.leads(layout, i)) then
			draw(layout, frame, field, i, mirrored)
		end
	end
	return true
end

return table.freeze(LaserGroupShapes)
