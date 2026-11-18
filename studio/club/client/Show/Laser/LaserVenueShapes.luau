--!strict
-- LaserVenueShapes: the whole venue's shapes (brief 51 items 11, 15, 20, 39, 40, 41, 46 and 93): every member emitter (or
-- the venue's core, for the roof shapes) drawing one shape anchored to the venue (Anchors: the stage point, the floor's
-- centre, the halo, the clearance plane, the ring rig's gaps). A shape that lights one beam per laser (item 1: a
-- venue-wide shape is many lasers of one beam) lights its fan's middle beam. Mirrored shapes (item 6) are drawn by each
-- pair's primary and mirrored to its partner; the star is symmetric by its one point (on the mirror's axis), the halo
-- runs one way round, and the roof shapes aim each beam through its own gap. The sheets (ceiling, grid ceiling, light
-- walls) end on the wall face (the stands band's inner radius, the halo's rim without one) at their own height, so a
-- beam's first hit is the wall at or over the clearance plane (items 79 and 83). Each laser draws the part of a shape it
-- faces (item 93, LaserField's facing): a ring's point across the floor from it, the columns and the grid's sheet in
-- front of it; a target behind it (the star's point, a sheet's far side) is another laser's part, so its beam stays dark
-- (LaserField.put). Targets are held to the clearance by LaserField (LaserHeadroom). Angles and lengths are
-- Kit.LaserEngine.Shapes.Venue's; the turn the frame's (item 34). A beam's place across its fan (the sheets', the halo's,
-- the columns' and the sunburst's) takes the frame's hold step (LaserField.place, brief 55 item 15), so a beam the
-- shape holds still steps at each hold's end. θ is an emitter's azimuth about the floor's centre.
--   star         -- every beam meets the stage point (item 11), from the lasers that face it and reach it unlifted
--                -- (LaserField.reaches: a line through the point that would dip under the clearance before the wall,
--                -- or that its window would hold off the point, brief 55 item 32, leaves its laser out of the drawers,
--                -- dark by design); one beam per laser; a hit on each bar's
--                -- downbeat. Its step at each hold's end (brief 55 item 15): the members draw it in
--                -- turn, every other one in azimuth order on even holds and the rest on odd ones
--   ceiling      -- each fan across the floor to the wall face opposite (θ + half a turn, its beams HaloSpread apart), at the
--                -- clearance plane rising and dipping CeilingBob once a turn: a sheet just over heads (items 19, 26). A
--                -- lens mounted within that band (the Edge posts) throws level or up from its own height
--   halo         -- each fan on the halo's ring opposite, HaloSpread apart; a wave HaloWave of the ring long runs round
--                -- it once a turn and lights the beams it covers (one way, item 6). One beam per laser (a calm layer),
--                -- the wave steps through the members in azimuth order instead, HaloWave of them and at least one,
--                -- once round a turn. A laser whose halo point opposite (its fan's middle) stands behind it can never
--                -- light the halo (the stadium's Centre deck lenses face out), so it is left out of the halo's members
--                -- (canLight below; LaserPlan.rig) before any thinning, as brief 55 item 32 leaves a laser out of the
--                -- star: the calm rule's lasers and their turns (item 33) are then only lasers that light it
--   columns      -- tower columns: each laser fires across the ring at a column in front of it, the columns in front
--                -- counted round in azimuth order from its own group and the count stepping on each turn, or on
--                -- each hold when the hold is the shorter (brief 55 item 15), its fan up
--                -- that group's column from ColumnRise of its top's height
--                -- over the halo to its top, at its top alone when that stands under the halo (brief 46 item 64's
--                -- tower shapes, item 11)
--   sunburst     -- the core's spokes from the floor's centre outward and up, each beam through the gap window at
--                -- its spoke's azimuth to RoofLift over the ring rig (item 40), one beam per laser on the spoke itself
--                -- as a hero (brief 55 item 25); a hit on each beat (item 32). A stage
--                -- lens throws its own azimuth's spoke; a stand-in at the bowl's side throws the one across the centre
--   vortex       -- each core lens's beams run across its own share of the turn, staggered, through the gap windows
--                -- there: together a spiral over the floor turning once a turn (item 31), each beam inside its lens's
--                -- sector
--   light_walls  -- each fan an upright curtain on the wall face opposite, from the clearance plane (a lens within the
--                -- ceiling's band: its own height) up Walls as seen across the floor, drifting the fan level's Drift
--                -- once a turn
--   grid_ceiling -- two crossed sheets at the ceiling's height: each laser throws its fan along or across the stage's
--                -- axis, whichever of the four ways points nearest its facing, to the wall face (item 33)
--   sweep        -- the venue sweep (item 39, STAFF's LASER SWEEP; LaserNames' sweep, drawn here at the venue level):
--                -- one beam per laser at the halo's ring opposite, all swinging Sweep either way once a turn
-- Roof beams that can't thread a gap, and the roof shapes in a venue without gaps, stay under the rig (item 46).
-- API:
--   LaserVenueShapes.Shapes: { Shape }               the shapes this module draws
--   LaserVenueShapes.Mirrored: { [Shape]: true }      the shapes drawn mirrored
--   LaserVenueShapes.Roof: { [Shape]: true }          the roof shapes, drawn by the venue's core (LaserField's core)
--   LaserVenueShapes.OneBeam: { [Shape]: true }       the shapes that light one beam per laser (its fan's middle)
--   LaserVenueShapes.canLight(shape, layout, i) -> boolean
--     whether emitter i can light the shape at all: false for the halo when its halo point opposite stands behind it
--     (LaserField.ahead), true for every other shape; LaserPlan.rig leaves a laser that can't out of the shape's members
--   LaserVenueShapes.facing(layout, frame, members, awayOnly)
--     the last resort that keeps a laser lit: each member fires its fan's middle beam along its own facing at the
--     meeting point's height (LaserField.fanAim, always ahead of its lens), its other beams dark; with awayOnly only the
--     members whose halo point opposite stands behind them (the halo's canLight rule). Brief 76 items 4 and 17: a drop
--     downbeat's whole-rig hit, after the sweep, with awayOnly (the lasers that can't draw the sweep), so every laser
--     lights; a drop accent its shape and every fallback leave dark while its hero is lit, on all its lasers
--   LaserVenueShapes.evaluate(shape, layout, frame, members) -> boolean
--     writes every member's beams for the frame (members: emitter indices, nil every live one; a roof shape draws only
--     the members in the core); false, writing nothing, for a shape this level doesn't draw
-- Pure: no Roblox API, no Kit, no random source. Allocation: none. State: none. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserVenueShapes. Mirror of studio/club/client/Show/Laser/LaserVenueShapes.luau.
-- Test: studio/club/tests/show/laser_venue_shapes.luau.
local LaserHeadroom = require("./LaserHeadroom")
local LaserField = require("./LaserField")
local LaserNames = require("./LaserNames")

type Layout = LaserField.Layout
type Frame = LaserField.Frame
type Shape = LaserNames.Shape

local SHAPE = LaserNames.Shape
local TURN = 2 * math.pi

-- one beam: emitter i's beam c of its fan's n, and its place j among the shape's jn -> its target, lit, hit and whether
-- it is a roof beam
type Field = (
	layout: Layout,
	frame: Frame,
	i: number,
	c: number,
	n: number,
	j: number,
	jn: number
) -> (number, number, number, boolean, boolean, boolean)

-- the halo's point at an azimuth about its centre
local function rim(layout: Layout, a: number): (number, number)
	local halo = layout.anchors.halo
	return halo.centre.x + halo.rx * math.cos(a), halo.centre.y + halo.ry * math.sin(a)
end

-- the bowl's wall face's point at an azimuth about the halo's centre: the stands band's inner radius (the first inner
-- wall, Anchors.stands) where the venue has one, so a sheet ending there lands on the wall at its own height (item 79:
-- its first hit the wall face, item 83); else the halo's point
local function face(layout: Layout, a: number): (number, number)
	local stands = layout.anchors.stands
	if stands == nil then
		return rim(layout, a)
	end
	local c = layout.anchors.halo.centre
	return c.x + stands.innerR * math.cos(a), c.y + stands.innerR * math.sin(a)
end

-- the azimuth half a turn round from emitter i, and beam c of n's place HaloSpread apart about it
local function opposite(layout: Layout, i: number, c: number, n: number): number
	return layout.azimuth[i] + math.pi + (c - (n + 1) / 2) * math.rad(layout.tuning.Venue.HaloSpread)
end

-- a sheet's height for emitter i: z, or the lens's own height where the lens stands within the ceiling's band (at most
-- CeilingBob over the plane), so a lens mounted at ceiling height throws level or up, never down into its own band
local function sheetHeight(layout: Layout, i: number, z: number): number
	local lens = layout.emitters[i].position.z
	if lens <= layout.bounds.low + layout.tuning.Venue.CeilingBob then
		return math.max(z, lens)
	end
	return z
end

-- the ceiling's height at the frame for emitter i: the clearance plane, rising CeilingBob and back once a turn
local function ceiling(layout: Layout, frame: Frame, i: number): number
	local bob = layout.tuning.Venue.CeilingBob * (1 - math.cos(LaserField.turn(frame))) / 2
	return sheetHeight(layout, i, layout.bounds.low + bob)
end

-- the azimuth of emitter i's spoke: a stage set's lens (on the deck, facing out) throws its own; any other core lens
-- stands at the bowl's side facing in (LaserScan: today's lenses fire inward) and throws the spoke across the centre
local function spoke(layout: Layout, i: number): number
	local theta = layout.azimuth[i]
	return if layout.emitters[i].stage then theta else theta + math.pi
end

-- the far point where the line from (x, y) along (dx, dy) reaches the wall face (face's circle; the halo's ellipse
-- without stands); nil when it misses it
local function rimAlong(layout: Layout, x: number, y: number, dx: number, dy: number): (number?, number?)
	local halo, stands = layout.anchors.halo, layout.anchors.stands
	local rx = if stands ~= nil then stands.innerR else halo.rx
	local ry = if stands ~= nil then stands.innerR else halo.ry
	local px, py = (x - halo.centre.x) / rx, (y - halo.centre.y) / ry
	local qx, qy = dx / rx, dy / ry
	local a, half, c = qx * qx + qy * qy, px * qx + py * qy, px * px + py * py - 1
	local disc = half * half - a * c
	if a <= 0 or disc < 0 then
		return nil, nil
	end
	local t = (-half + math.sqrt(disc)) / a
	return x + t * dx, y + t * dy
end

-- a roof beam's end: through the gap window at the azimuth, else under the rig
local function roof(layout: Layout, i: number, a: number): (number, number, number, boolean)
	local e = layout.emitters[i]
	return LaserHeadroom.roofTarget(layout.bounds, e.position, a, layout.tuning.Venue.RoofLift)
end

-- the group whose column emitter i fires at (columns): counting round the groups in azimuth order from its own, the
-- columns in front of it (item 93), the count stepping on each turn or each hold, whichever is shorter; with none in
-- front, the group a step round, which LaserField.put leaves dark
local function column(layout: Layout, frame: Frame, i: number): number
	local order = layout.groupOrder
	local count = #order
	local here = table.find(order, layout.groupOf[i]) or 1
	local turns = math.floor(frame.bar / math.min(frame.turnBars, frame.holdBeats / frame.barBeats))
	local front = 0
	for step = 1, count - 1 do
		local g = order[(here - 1 + step) % count + 1]
		local centre = layout.groupCentre[g]
		front += if LaserField.ahead(layout, i, centre.x, centre.y) then 1 else 0
	end
	if front == 0 then
		return order[(here - 1 + (if count > 1 then 1 + turns % (count - 1) else 0)) % count + 1]
	end
	local pick = turns % front + 1
	for step = 1, count - 1 do
		local g = order[(here - 1 + step) % count + 1]
		local centre = layout.groupCentre[g]
		if LaserField.ahead(layout, i, centre.x, centre.y) then
			pick -= 1
			if pick == 0 then
				return g
			end
		end
	end
	return order[here]
end

-- the grid's way for emitter i (grid_ceiling): along or across the stage's axis, whichever of the four points nearest
-- its facing (item 93)
local function gridWay(layout: Layout, i: number): (number, number)
	local fx, fy = layout.facingX[i], layout.facingY[i]
	local ax, ay = layout.axisX, layout.axisY
	local along, square = fx * ax + fy * ay, fx * -ay + fy * ax
	if math.abs(along) >= math.abs(square) then
		local sign = if along >= 0 then 1 else -1
		return sign * ax, sign * ay
	end
	local sign = if square >= 0 then 1 else -1
	return -sign * ay, sign * ax
end

-- whether a beam is its fan's middle
local function middle(c: number, n: number): boolean
	return c == (n + 1) // 2
end

local FIELDS: { [Shape]: Field } = {
	[SHAPE.Star] = function(layout, frame, _i, c, n, j)
		local s = layout.anchors.stage
		-- the member's place among the drawers (j counts its fan's beams from (place - 1) * n)
		local inTurn = ((j - c) // n) % 2 == frame.hold % 2
		return s.x, s.y, s.z, middle(c, n) and inTurn, LaserField.hit(frame, layout.tuning, true), false
	end,
	[SHAPE.Ceiling] = function(layout, frame, i, c, n)
		local x, y = face(layout, opposite(layout, i, LaserField.place(frame, c), n))
		return x, y, ceiling(layout, frame, i), true, false, false
	end,
	[SHAPE.Halo] = function(layout, frame, i, c, n)
		local a = opposite(layout, i, LaserField.place(frame, c), n)
		local x, y = rim(layout, a)
		local wave, turn = layout.tuning.Venue.HaloWave, LaserField.turn(frame)
		local lit = (a - turn) % TURN < wave * TURN
		if layout.oneBeam then
			-- one beam per laser: the wave steps through the members in azimuth order, HaloWave of them and at least one
			local rank, count = LaserField.rankIn(layout, layout.order, i, false)
			local at = math.floor(turn / TURN * count)
			lit = (rank - 1 - at) % count < math.max(1, math.floor(wave * count))
		end
		return x, y, layout.anchors.halo.z, lit, false, false
	end,
	[SHAPE.Columns] = function(layout, frame, i, c, n)
		local target = column(layout, frame, i)
		local centre, top = layout.groupCentre[target], layout.groupTop[target]
		-- a column whose top stands under the halo is lit at its top alone
		local low = top - layout.tuning.Venue.ColumnRise * math.max(0, top - layout.anchors.halo.z)
		local share = if n > 1 then math.clamp((LaserField.place(frame, c) - 1) / (n - 1), 0, 1) else 1
		return centre.x, centre.y, low + share * (top - low), true, false, false
	end,
	[SHAPE.Sunburst] = function(layout, frame, i, c, n, _j, jn)
		local a = spoke(layout, i) + LaserField.spread(LaserField.place(frame, c), n) * math.pi * n / jn
		local x, y, z, threaded = roof(layout, i, a)
		return x, y, z, true, LaserField.hit(frame, layout.tuning, false), threaded
	end,
	[SHAPE.Vortex] = function(layout, frame, i, c, n, _j, jn)
		-- each beam runs across its lens's own share of the turn and starts again, the fan's beams staggered through
		-- it: the core's beams together turn round the floor once a turn
		local run = (LaserField.turn(frame) / TURN + (c - 1) / n) % 1
		local x, y, z, threaded = roof(layout, i, spoke(layout, i) + (2 * run - 1) * math.pi * n / jn)
		return x, y, z, true, false, threaded
	end,
	[SHAPE.LightWalls] = function(layout, frame, i, c, n)
		local drift = math.rad(layout.tuning.Fan.Drift) * LaserField.swing(frame, layout.tuning)
		local a = layout.azimuth[i] + math.pi + drift * math.sin(LaserField.turn(frame))
		local x, y = face(layout, a)
		local p = layout.emitters[i].position
		local across = math.sqrt((x - p.x) ^ 2 + (y - p.y) ^ 2)
		local share = if n > 1 then (c - 1) / (n - 1) else 0
		local base = sheetHeight(layout, i, layout.bounds.low)
		local z = base + share * across * math.tan(math.rad(layout.tuning.Venue.Walls))
		return x, y, z, true, false, false
	end,
	[SHAPE.GridCeiling] = function(layout, frame, i, c, n)
		local ux, uy = gridWay(layout, i)
		local p = layout.emitters[i].position
		local turn = (LaserField.place(frame, c) - (n + 1) / 2) * math.rad(layout.tuning.Venue.HaloSpread)
		local dx, dy = ux * math.cos(turn) - uy * math.sin(turn), ux * math.sin(turn) + uy * math.cos(turn)
		local x, y = rimAlong(layout, p.x, p.y, dx, dy)
		if x == nil or y == nil then
			x, y = face(layout, opposite(layout, i, LaserField.place(frame, c), n))
		end
		return x :: number, y :: number, ceiling(layout, frame, i), true, false, false
	end,
	[SHAPE.Sweep] = function(layout, frame, i, c, n)
		local swing = math.rad(layout.tuning.Venue.Sweep) * LaserField.swing(frame, layout.tuning)
		local x, y = rim(layout, layout.azimuth[i] + math.pi + swing * math.sin(LaserField.turn(frame)))
		return x, y, layout.anchors.halo.z, middle(c, n), false, false
	end,
}

local MIRRORED: { [Shape]: true } = {
	[SHAPE.Ceiling] = true,
	[SHAPE.Columns] = true,
	[SHAPE.LightWalls] = true,
	[SHAPE.GridCeiling] = true,
	[SHAPE.Sweep] = true,
}
local ROOF: { [Shape]: true } = { [SHAPE.Sunburst] = true, [SHAPE.Vortex] = true }
-- the fields that light only their fan's middle beam (middle above)
local ONE_BEAM: { [Shape]: true } = { [SHAPE.Star] = true, [SHAPE.Sweep] = true }

-- whether the halo's point opposite emitter i, its fan's middle, stands in front of it
local function facesOpposite(layout: Layout, i: number): boolean
	local x, y = rim(layout, opposite(layout, i, 1, 1))
	return LaserField.ahead(layout, i, x, y)
end

-- the shapes a laser can be left out of (canLight), each with its rule: whether emitter i can light the shape at all
local CAN_LIGHT: { [Shape]: (layout: Layout, i: number) -> boolean } = {
	[SHAPE.Halo] = facesOpposite,
}
table.freeze(CAN_LIGHT)

local SHAPES: { Shape } = {}
for shape in FIELDS do
	table.insert(SHAPES, shape)
end
table.sort(SHAPES)

local LaserVenueShapes = {}

LaserVenueShapes.Shapes = table.freeze(SHAPES)
LaserVenueShapes.Mirrored = table.freeze(MIRRORED)
LaserVenueShapes.Roof = table.freeze(ROOF)
LaserVenueShapes.OneBeam = table.freeze(ONE_BEAM)

function LaserVenueShapes.canLight(shape: Shape, layout: Layout, i: number): boolean
	local rule = CAN_LIGHT[shape]
	return rule == nil or rule(layout, i)
end

-- one emitter's fan beams by the field, the rest dark; mirrored to its partner when the shape mirrors
local function draw(layout: Layout, frame: Frame, field: Field, i: number, j0: number, jn: number, mirrored: boolean)
	local first, n = LaserField.fanBeams(layout, i)
	for k = 1, #layout.beams[i] do
		local c = k - first + 1
		if c >= 1 and c <= n then
			local x, y, z, lit, hit, isRoof = field(layout, frame, i, c, n, j0 + c, jn)
			if mirrored then
				LaserField.putPair(layout, i, k, x, y, z, lit, hit)
			else
				LaserField.put(layout, i, k, x, y, z, lit, hit, isRoof)
			end
		elseif mirrored then
			LaserField.dark(layout, i, k)
		else
			local b = layout.beams[i][k]
			b.lit, b.hit = false, false
		end
	end
end

-- the roof shapes: the members in the core, numbered round it
local function drawRoof(layout: Layout, frame: Frame, field: Field)
	local count = 0
	for _, i in layout.core do
		if layout.member[i] then
			count += 1
		end
	end
	local place = 0
	for _, i in layout.core do
		if layout.member[i] then
			local _, n = LaserField.fanBeams(layout, i)
			draw(layout, frame, field, i, place * n, count * n, false)
			place += 1
		end
	end
end

function LaserVenueShapes.facing(layout: Layout, frame: Frame, members: { number }, awayOnly: boolean)
	local oneBeam = layout.oneBeam
	layout.oneBeam = true
	for _, i in LaserField.select(layout, members) do
		if layout.member[i] and not (awayOnly and facesOpposite(layout, i)) then
			local first, n = LaserField.fanBeams(layout, i)
			local yaw, pitch, reach = LaserField.fanAim(layout, i, frame.meet)
			local x, y, z = LaserField.along(layout.emitters[i].position, yaw, pitch, reach)
			for k, b in layout.beams[i] do
				if k >= first and k < first + n then
					LaserField.put(layout, i, k, x, y, z, true, false, false)
				else
					b.lit, b.hit = false, false
				end
			end
		end
	end
	layout.oneBeam = oneBeam
end

function LaserVenueShapes.evaluate(shape: Shape, layout: Layout, frame: Frame, members: { number }?): boolean
	local field = FIELDS[shape]
	if field == nil then
		return false
	end
	local list = LaserField.select(layout, members)
	if ROOF[shape] then
		drawRoof(layout, frame, field)
		return true
	end
	local mirrored = MIRRORED[shape] == true
	local stage = layout.anchors.stage
	local place = 0
	for _, i in list do
		if not layout.member[i] or (mirrored and not LaserField.leads(layout, i)) then
			continue
		end
		if shape == SHAPE.Star and not LaserField.reaches(layout, i, stage.x, stage.y, stage.z) then
			-- a laser whose line through the stage point would dip under the clearance before the wall, or that its
			-- window would hold off the point, isn't a drawer
			for _, beam in layout.beams[i] do
				beam.lit, beam.hit = false, false
			end
		else
			local _, n = LaserField.fanBeams(layout, i)
			draw(layout, frame, field, i, place * n, 0, mirrored)
			place += 1
		end
	end
	return true
end

return table.freeze(LaserVenueShapes)
