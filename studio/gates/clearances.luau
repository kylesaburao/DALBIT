-- Built-clearance gate (run with execute_luau, datamodel "Edit"). Measures key widths in
-- the built geometry under a root folder (default Workspace.Dalbit.Building) by casting
-- rays both ways from a probe point and adding the two distances; rays only hit collidable
-- parts, so decor (props, glow and LED strips, brass rings) counts as open, while Seats
-- (stools, cushions) and the swing leaves, measured as built parked open (the ECLIPSE flush
-- door, UMBRA's bookcases), are solid. Probes and the plan values they are compared with are
-- derived from Plan (and, for build-detail sizes such as a door leaf's thickness, from
-- Kit.Detail). Each line: label, built, plan, the parts hit.
-- Root parameter: to gate another build (e.g. a sibling rebuild), set _G.gateRoot to its
-- folder before running; it is cleared on use, so a later run measures the default again.
-- The first output line names the root measured.
local root = _G.gateRoot or workspace.Dalbit.Building
_G.gateRoot = nil
local Plan = require(game.ServerStorage.DalbitBuild.Plan:Clone())
-- Kit requires its sibling Plan, so copy the whole kit folder (fresh, like Plan above)
local D = require(game.ServerStorage.DalbitBuild:Clone().Kit).Detail
local REACH = 2 * Plan.PLATE -- ray length: longer than any span in the plate
local params = RaycastParams.new()
params.FilterDescendantsInstances = { root }
params.FilterType = Enum.RaycastFilterType.Include
params.RespectCanCollide = true
local function W(x, y, z)
	return Vector3.new(x, z, -y)
end
local dirs = { x = Vector3.new(1, 0, 0), y = Vector3.new(0, 0, -1), z = Vector3.new(0, 1, 0) }
local function hit(o, d)
	local r = workspace:Raycast(o, d * REACH, params)
	return r and (r.Position - o).Magnitude or math.huge, r and r.Instance.Name or "-"
end
local out = { "root " .. root:GetFullName() }
local function gap(label, x, y, z, axis, plan)
	local o, d = W(x, y, z), dirs[axis]
	local a, an = hit(o, d)
	local b, bn = hit(o, -d)
	table.insert(out, string.format("%-44s %7.2f  plan %-6s [%s | %s]", label, a + b, tostring(plan), bn, an))
end
-- Like gap, but each ray starts from its own plan point {x, y, z}: b casts toward -axis and
-- a toward +axis, and the two share the axis coordinate. For a lane whose two sides are
-- solid at different heights or on different lines (a low channel cube on one side, a
-- standing-table top on the other).
local function span(label, b, a, axis, plan)
	local d = dirs[axis]
	local db, bn = hit(W(b[1], b[2], b[3]), -d)
	local da, an = hit(W(a[1], a[2], a[3]), d)
	table.insert(out, string.format("%-44s %7.2f  plan %-6s [%s | %s]", label, db + da, tostring(plan), bn, an))
end
local function above(label, x, y, z, plan)
	local a, an = hit(W(x, y, z), dirs.z)
	table.insert(out, string.format("%-44s %7.2f  plan %-6s [%s]", label, z + a, tostring(plan), an))
end
local function floor(label, x, y, z, plan)
	local a, an = hit(W(x, y, z), -dirs.z)
	table.insert(out, string.format("%-44s %7.2f  plan %-6s [%s]", label, z - a, tostring(plan), an))
end
local P = Plan
local zM, zL = P.Z_MAIN + P.AVATAR_H / 2, P.Z_LOWER + P.AVATAR_H / 2 -- probe heights: below the balustrade tops
local crossW, crossE = P.CROSS[1] - P.CROSS_SPAN / 2, P.CROSS[1] + P.CROSS_SPAN / 2
local core, void, vest, dance, vip = P.CORE, P.VOID, P.VESTIBULE, P.DANCE, P.VIP_LEDGE
local w, e = P.FLIGHT_W[1], P.FLIGHT_W[2]
local mid = function(a, b) return (a + b) / 2 end

gap("core <-> centre column", mid(core[3], crossW), P.CROSS[2], zM, "x", crossW - core[3])
gap("core south face <-> void balustrade", mid(P.CORE_DOOR[2], core[3]), mid(core[2], void[4]), zM, "y",
	core[2] - void[4])
gap("kitchen wall <-> core", mid(P.KITCHEN[3], core[1]), mid(P.KITCHEN[2], P.KITCHEN_DOOR[1]), zM, "x",
	core[1] - P.KITCHEN[3])
gap("centre column <-> portal glass", mid(crossE, P.INT_X), P.CROSS[2], zM, "x", P.INT_X - crossE)
gap("club inner door <-> pit rail", mid(vest[3], dance[1]), mid(vest[2], P.CLUB_DOOR[1]), zL, "x",
	dance[1] - vest[3])
gap("VIP rail <-> pit rail", mid(dance[1], P.VIP_GAP[1]), mid(P.VIP_RAIL_Y, dance[2]), zL, "y",
	dance[2] - P.VIP_RAIL_Y - P.VIP_RAIL_T)
gap("core door (main)", P.AXIS_X, core[2] + P.CORE_WALL / 2, zM, "x", P.CORE_DOOR[2] - P.CORE_DOOR[1])
gap("core door (lower)", P.AXIS_X, core[2] + P.CORE_WALL / 2, zL, "x", P.CORE_DOOR[2] - P.CORE_DOOR[1])
gap("glass bar door", mid(P.BAR_DOOR[1], P.BAR_DOOR[2]), P.BAR_GLASS[4] - P.BAR_GLASS_T / 2, zL, "x",
	P.BAR_DOOR[2] - P.BAR_DOOR[1])
gap("portal sliding opening", P.INT_X, mid(P.PORTAL_DOOR[1], P.PORTAL_DOOR[2]), zM, "y",
	P.PORTAL_DOOR[2] - P.PORTAL_DOOR[1])
gap("east wing sliding opening", P.PORTAL_X1, mid(P.WING_DOOR[1], P.WING_DOOR[2]), zM, "y",
	P.WING_DOOR[2] - P.WING_DOOR[1])
gap("ECLIPSE flush door", P.INT_X + P.INT_WALL / 2, P.CLUB_AXIS_Y, zL, "y", P.CLUB_DOOR[2] - P.CLUB_DOOR[1])
gap("ECLIPSE inner door", vest[3] - P.VESTIBULE_WALL / 2, P.CLUB_AXIS_Y, zL, "y", P.CLUB_DOOR[2] - P.CLUB_DOOR[1])
gap("kitchen door", P.KITCHEN[3] - P.ROOM_WALL / 2, mid(P.KITCHEN_DOOR[1], P.KITCHEN_DOOR[2]), zM, "y",
	P.KITCHEN_DOOR[2] - P.KITCHEN_DOOR[1])
gap("UMBRA hidden door (bar lounge)", P.INT_X + P.INT_WALL / 2, mid(P.UMBRA_DOOR[1], P.UMBRA_DOOR[2]), zL, "y",
	P.UMBRA_DOOR[2] - P.UMBRA_DOOR[1])
gap("UMBRA hidden door (ECLIPSE)", mid(P.SPEAK_DOOR[1], P.SPEAK_DOOR[2]), P.PARTITION_Y + P.PARTITION_T / 2, zL,
	"x", P.SPEAK_DOOR[2] - P.SPEAK_DOOR[1])
-- (the private rooms' screen openings: the walk-in gaps, one line per room, in phase 4 below)
local nr = P.NORTH_ROOMS[2]
gap("north room 2 inside width", nr[3], P.NORTH_ROOM_Y + P.TABLE_DEPTH_SMALL, zL, "x",
	nr[2] - nr[1] - 2 * P.ROOM_WALL)
local yMidFlight = mid(P.LANDING_Y, void[4])
local zWest = P.Z_LANDING + (yMidFlight - P.LANDING_Y) / P.STAIR_TREAD * P.STAIR_RISER + P.AVATAR_H / 2
local zEast = P.Z_LANDING - (yMidFlight - P.LANDING_Y) / P.STAIR_TREAD * P.STAIR_RISER + P.AVATAR_H / 2
gap("west flight clear width", mid(w[1], w[2]), yMidFlight, zWest, "x", w[2] - w[1])
gap("east flight clear width", mid(e[1], e[2]), yMidFlight, zEast, "x", e[2] - e[1])
gap("landing depth between the flights", P.AXIS_X, mid(void[2], P.LANDING_Y), P.Z_LANDING + P.AVATAR_H / 2, "y",
	P.LANDING_N - void[2])
gap("lift lobby width (main)", P.AXIS_X, P.LOBBY_SPAWN[2], zM, "x", P.LOBBY[3] - P.LOBBY[1])
gap("lift lobby width (lower)", P.AXIS_X, P.LOBBY_SPAWN[2], zL, "x", P.LOBBY[3] - P.LOBBY[1])
local eps = P.STAIR_RISER / 10 -- start just above the floor
above("headroom under the landing", mid(w[1], w[2]), mid(void[2], P.LANDING_Y), P.Z_LOWER + eps,
	P.Z_LANDING - P.LANDING_SLAB)
above("headroom under the west flight, mid-run", mid(w[1], w[2]), yMidFlight, P.Z_LOWER + eps, "> 9")
above("lift lobby ceiling (main)", P.AXIS_X, P.LOBBY_SPAWN[2], P.Z_MAIN + eps, P.Z_MAIN + P.LOBBY_H)
above("lift lobby ceiling (lower)", P.AXIS_X, P.LOBBY_SPAWN[2], P.Z_LOWER + eps, P.Z_LOWER + P.LOBBY_H)
above("lower ceiling", P.CROSS[1], P.CROSS[2] + P.CROSS_SPAN, P.Z_LOWER + eps, P.Z_LOWER_CEIL)
above("door head (glass bar)", mid(P.BAR_DOOR[1], P.BAR_DOOR[2]), P.BAR_GLASS[4] - P.BAR_GLASS_T / 2,
	P.Z_LOWER + eps, P.Z_LOWER + P.DOOR_H)
above("door head (ECLIPSE flush)", P.INT_X + P.INT_WALL / 2, P.CLUB_AXIS_Y, P.Z_LOWER + eps, P.Z_LOWER + P.DOOR_H)
floor("pit step", dance[1] + P.DANCE_STEP / 2, mid(dance[2], dance[4]), zL, -P.PIT_DEPTH / 2)
floor("pit floor", mid(dance[1], dance[3]), mid(dance[2], dance[4]), zL, -P.PIT_DEPTH)
floor("VIP ledge", mid(vip[1], vip[3]), mid(vip[2], vip[4]), zL, P.VIP_RISE)
floor("landing", P.AXIS_X, mid(void[2], P.LANDING_Y), P.Z_MAIN, P.Z_LANDING)

-- Phase 3: the furnished main floor. Each probe sits at the height of the surface that
-- bounds the lane physically (not blindly at zM). Where the plan registers a reach round an
-- obstacle (a standing table's STAND_REACH round its top) the line measures the solid top
-- and the plan value is the registered lane plus that reach. The water channels are
-- walkable; their stone cubes are the solid obstacles.
local num = function(v) -- a plan value to 6 significant figures (float noise off)
	return string.format("%g", v)
end
local zF = P.Z_MAIN + eps -- just above the floor: hits every channel cube, low ones too
local zWork = P.Z_MAIN + P.COUNTER_Z - eps -- just under the COUNTER_Z surfaces: standing-table and work tops
local zTable = P.Z_MAIN + P.TABLE_TOP_Z + P.TABLE_TOP_T / 2 -- through a grill table's top
local zChair = P.Z_MAIN + P.TABLE_TOP_Z -- through a grill-table chair's back (floor to table top), under the top
local zOnTable = P.Z_MAIN + P.TABLE_TOP_Z + P.TABLE_TOP_T + eps -- just above a grill table's top
-- places per long side of a grill table: render_plan.py's table() default (seats=6) and
-- Furniture.grillTable's; not exported to Plan
local PER_SIDE = 3
local tableHalf = P.SEAT_PITCH * PER_SIDE / 2 -- grill table centre to the end of its top
local chairs = P.TABLE_DEPTH / 2 + P.CHAIR_GAP + P.CHAIR_DEPTH -- centre to its chairs' backs (table_bbox)
local stand = P.STAND_TOP / 2 -- standing table centre to the edge of its top
local inset = P.CHANNEL_CUBE_INSET
local function cubeY(y) -- the channel cube centre (CHANNEL_CUBE_Y) nearest plan y
	local best = P.CHANNEL_CUBE_Y[1]
	for _, c in P.CHANNEL_CUBE_Y do
		if math.abs(c - y) < math.abs(best - y) then
			best = c
		end
	end
	return best
end
local function bayOverlap(a0, a1) -- the middle of the first planter bay's overlap with plan y a0..a1, or nil
	for _, b in P.PLANTER_BAYS do
		local lo, hi = math.max(a0, b[2]), math.min(a1, b[4])
		if hi > lo then
			return mid(lo, hi)
		end
	end
	return nil
end

-- Hall
do
	local sw, se, sy = P.STAND_X[1], P.STAND_X[2], P.STAND_Y[1]
	local cw, ce = P.CHANNELS[1][3] - inset, P.CHANNELS[2][1] + inset -- the cubes' hall-side faces
	-- west lane: west cubes' east face (ray just above the floor through the cube nearest the
	-- table row) <-> the west standing top's west edge (ray just under the top along its row);
	-- plan: the registered lane (to the reach) + STAND_REACH
	local x = mid(cw, sw - stand)
	span("hall west lane: cubes <-> standing top", { x, cubeY(sy), zF }, { x, sy, zWork }, "x", num(sw - stand - cw))
	-- east lane: the east standing top's east edge <-> east cubes' west face; plan as above
	x = mid(se + stand, ce)
	span("hall east lane: standing top <-> cubes", { x, sy, zWork }, { x, cubeY(sy), zF }, "x", num(ce - se - stand))
	-- axis lane: between the two tops of the southern pair; plan: registered lane + 2 reaches
	gap("hall axis lane: standing tops", P.AXIS_X, sy, zWork, "x", num(se - sw - 2 * stand))
	-- north standing top's north edge (ray just under the top) <-> the void's south balustrade
	-- (ray at zM, under its BALUSTRADE_H top); plan: to the void edge, registered lane +
	-- STAND_REACH. The balustrade stands on the slab outside the void, so the built value reads
	-- less by the glass's offset outside the void edge (SHOE_D / 2 + GLASS_T / 2)
	local yTop = P.STAND_Y[2] + stand
	local y = mid(yTop, void[2])
	span("hall standing top <-> void balustrade", { sw, y, zWork }, { sw, y, zM }, "y", num(void[2] - yTop))
	-- lanes beside the void: a channel cube's hall-side face <-> the void balustrade's shoe (ray just
	-- above the floor through the cube nearest the void's mid y); plan: to the void edge. The shoe
	-- stands SHOE_D outside the void edge, so the built value reads less by SHOE_D
	local vy = cubeY(mid(void[2], void[4]))
	gap("hall west lane beside the void: cubes <-> shoe", mid(cw, void[1]), vy, zF, "x", num(void[1] - cw))
	gap("hall east lane beside the void: shoe <-> cubes", mid(void[3], ce), vy, zF, "x", num(ce - void[3]))
	-- lounge lane: the east sofa's back (at SEAT_Z, on the back above the plinth) <-> west
	-- cubes' west face (just above the floor), through the cube nearest the southern group
	local sofa, cube = P.LOUNGE_SOFA_X[2][2], P.CHANNELS[1][1] + inset
	local ly = cubeY(P.LOUNGE_Y[1])
	x = mid(sofa, cube)
	span("hall lounge lane: sofa <-> west cubes", { x, ly, P.Z_MAIN + P.SEAT_Z }, { x, ly, zF }, "x", num(cube - sofa))
	-- south-dining lane: east cubes' east face (just above the floor) <-> the west end of the
	-- south table's top (the registered footprint's west edge; its chairs sit inside it)
	cube = P.CHANNELS[2][3] - inset
	local tx0, ty = P.SOUTH_TABLE_X[1] - tableHalf, P.SOUTH_TABLE_Y[1]
	x = mid(cube, tx0)
	span("hall south-dining lane: cubes <-> table end", { x, cubeY(ty), zF }, { x, ty, zTable }, "x", num(tx0 - cube))
end

-- Kitchen
do
	local k, isl = P.KITCHEN, P.KITCHEN_ISLAND
	local xIn = k[3] - P.ROOM_WALL -- the east wall's inside face
	local kx, iy = mid(k[1], k[3]), mid(isl[2], isl[4])
	-- aisles between work-top edges, just under the work tops (a ray at zM would hit the
	-- doors set back under them)
	gap("kitchen west aisle: work tops", mid(P.KITCHEN_WEST[3], isl[1]), iy, zWork, "x",
		num(isl[1] - P.KITCHEN_WEST[3]))
	gap("kitchen east aisle: island top <-> wall", mid(isl[3], xIn), iy, zWork, "x", num(xIn - isl[3]))
	-- butcher display's back (its case is open at the back above the body, so the ray runs at
	-- half the body's height) <-> island's south face
	gap("kitchen butcher body <-> island", kx, mid(P.BUTCHER[4], isl[2]), P.Z_MAIN + D.BUTCHER_BODY_H / 2, "y",
		num(isl[2] - P.BUTCHER[4]))
	gap("kitchen island <-> pass: work tops", kx, mid(isl[4], P.KITCHEN_PASS[2]), zWork, "y",
		num(P.KITCHEN_PASS[2] - isl[4]))
	-- east aisle north of the island: the island top's east edge (ray just inside its north
	-- end) <-> the door leaf parked flat on the wall's inside face north of the door (ray at
	-- zM just north of the door); plan: the east aisle less the leaf (accepted at 6.8)
	local leaf = xIn - D.LEAF_T
	local x = mid(isl[3], leaf)
	span("kitchen east aisle: island <-> parked leaf", { x, isl[4] - eps, zWork },
		{ x, P.KITCHEN_DOOR[2] + eps, zM }, "x", num(leaf - isl[3]))
	-- column A2's north face <-> the butcher display's glass front, on the column's centreline
	local a2x, a2y = P.RING[1], P.RING[2]
	gap("column A2 <-> butcher display", a2x, mid(a2y + P.COL_R, P.BUTCHER[2]), zM, "y",
		num(P.BUTCHER[2] - a2y - P.COL_R))
	-- (the kitchen door opening is the "kitchen door" line above)
end

-- Dining: chair backs at zChair, table tops at zTable
do
	local nx, ny = P.NORTH_TABLE_X, P.NORTH_TABLE_Y
	-- between the two north rows, through the first column of tables' centre chairs
	gap("north dining: aisle between the rows", nx[1], mid(ny[1], ny[2]), zChair, "y",
		num(ny[2] - ny[1] - 2 * chairs))
	-- the northern row's north chairs (centre chair of its second table) <-> the banquette
	-- tables' south chairs (centre chair of the first)
	local yN, yB = ny[2] + chairs, P.BANQUETTE_TABLE_Y - chairs
	local y = mid(yN, yB)
	span("north dining row <-> banquette chairs", { nx[2], y, zChair }, { P.BANQUETTE_TABLE_X[1], y, zChair }, "y",
		num(yB - yN))
	-- the core's east face <-> the west end of the first core-side table's top
	local cx0 = P.CORE_SIDE_TABLE_X[1] - tableHalf
	gap("core <-> core-side table end", mid(core[3], cx0), P.CORE_SIDE_TABLE_Y, zTable, "x", num(cx0 - core[3]))
end

-- Portal
do
	local gx, gy = P.TERRACE_X, P.TERRACE_Y[1]
	-- the first terrace grill's west chairs' backs <-> the x 144 glass; plan to the glass
	-- centreline (the walk check's glass solid is wider: a literal in render_plan.py), so the
	-- built value reads less by half the glass (GLASS_T / 2)
	gap("terrace chairs <-> portal glass (centreline)", mid(P.INT_X, gx - chairs), gy, zChair, "x",
		num(gx - chairs - P.INT_X))
	-- its east chairs' backs <-> the lawn's west kerb, under the kerb's LAWN_RISE top
	local lawn = P.LAWN_RECT[1]
	gap("terrace chairs <-> lawn kerb", mid(gx + chairs, lawn), gy, P.Z_MAIN + P.LAWN_RISE / 2, "x",
		num(lawn - gx - chairs))
	-- the first cabana's east corner post (the one facing a planter bay) <-> that planter,
	-- above the lawn kerb and under the planter rim (the drapes are decor)
	local half, cy = P.CABANA / 2, P.CABANA_Y[1]
	local py = bayOverlap(cy - half, cy - half + D.POST) or bayOverlap(cy + half - D.POST, cy + half)
	assert(py, "no planter bay beside the first cabana's east posts")
	local cx1, px0 = P.CABANA_X + half, P.PLANTER_X[1]
	gap("cabana post <-> planter", mid(cx1, px0), py, P.Z_MAIN + P.PLANTER_H / 2, "x", num(px0 - cx1))
	-- the south garden bench's east end <-> the planter beside it, through the bench's
	-- block (between its kick and its Seats)
	local row = P.BENCH_ROWS[1]
	local by = assert(bayOverlap(row[1], row[2]), "no planter bay beside the south bench")
	gap("garden bench <-> planter", mid(P.BENCH_X[2], px0), by, P.Z_MAIN + P.SEAT_Z / 2, "x", num(px0 - P.BENCH_X[2]))
end

-- East wing: the first table's top ends <-> the x 200 glass and the east facade glass;
-- plans to the glass centrelines (built reads less by GLASS_T / 2)
do
	local wx0, wx1, wy = P.WING_TABLE_X - tableHalf, P.WING_TABLE_X + tableHalf, P.WING_TABLE_Y[1]
	local facade = P.PLATE - P.GLASS_IN
	gap("x 200 glass <-> east wing table end", mid(P.PORTAL_X1, wx0), wy, zTable, "x", num(wx0 - P.PORTAL_X1))
	gap("east wing table end <-> east facade", mid(wx1, facade), wy, zTable, "x", num(facade - wx1))
end

-- Heights (absolute plan z)
do
	local nx, ny = P.NORTH_TABLE_X, P.NORTH_TABLE_Y
	-- raft over the aisle between the north rows: its slats and glow diffuser are decor, so
	-- the first collidable surface is the top panel's underside (the visible underside, the
	-- slats', is Z_RAFT: 24 above the floor)
	above("raft over the north aisle (top panel)", nx[1], mid(ny[1], ny[2]), zF,
		num(P.Z_RAFT + P.RAFT_T - D.TOP_PANEL_T))
	-- hood over the first north table, from just above its top, in the hood wall (off
	-- centre by HOOD_R - HOOD_WALL / 2, clear of the cavity): its brass ring (HOOD_RING_T at
	-- the bottom edge, HOOD_Z[1] above the floor) is decor, so the collidable body starts
	-- HOOD_RING_T higher
	above("hood underside (body above its ring)", nx[1] + P.HOOD_R - D.HOOD_WALL / 2, ny[1], zOnTable,
		num(P.Z_MAIN + P.HOOD_Z[1] + P.HOOD_RING_T))
	-- terrace vent over the first terrace grill, up its centre from just above the top: its
	-- brass underside strip (VENT_BRASS at VENT_Z) is decor, so the vent body starts higher
	above("terrace vent underside (body above brass)", P.TERRACE_X, P.TERRACE_Y[1], zOnTable,
		num(P.Z_MAIN + P.VENT_Z + D.VENT_BRASS))
	-- a kitchen work top: down onto the pass from head height
	floor("kitchen work top (pass)", mid(P.KITCHEN[1], P.KITCHEN[3]), mid(P.KITCHEN_PASS[2], P.KITCHEN_PASS[4]),
		P.Z_MAIN + P.AVATAR_H, num(P.Z_MAIN + P.COUNTER_Z))
	-- west channel's water between its first two cubes, from zM
	local chx, chy = mid(P.CHANNELS[1][1], P.CHANNELS[1][3]), mid(P.CHANNEL_CUBE_Y[1], P.CHANNEL_CUBE_Y[2])
	floor("water surface (west channel)", chx, chy, zM, num(P.Z_MAIN - P.CHANNEL_DROP))
	-- the slab under it: a ray down from inside the basin under the water (a ray ignores the
	-- part it starts in) must land on the slab recessed to the basin's bottom; a result at or
	-- below Z_LOWER_CEIL means the slab is missing under the channel
	floor("slab under the west channel's basin", chx, chy, P.Z_MAIN - P.CHANNEL_DROP - D.WATER_T - eps,
		num(P.Z_MAIN - P.CHANNEL_DROP - D.BASIN_D))
end

-- Lower floor fit-out (phase 4). As in phase 3, each probe sits at the height of the surface
-- that bounds the lane: just under COUNTER_Z for the bar counters and back-bar cabinets, through
-- a stool's seat, or low through an armchair's arms, a booth's cushions and a seat block's back.
-- The bookcase leaves and the flush-door leaf are built parked open (their plan footprints
-- UMBRA_DOOR_LEAF, SPEAK_DOOR_LEAF; the flush leaf flat on the bar-lounge wall's HWA face north
-- of its opening).
local zLWork = P.Z_LOWER + P.COUNTER_Z - eps -- just under the bar counters' and back-bar cabinets' tops
local zStool = P.Z_LOWER + P.BAR_SEAT_Z - eps -- through a bar stool's seat (SEAT_T thick)
-- through a low stool's seat, an armchair's arms, a booth's cushions and a seat block's back
local zLow = P.Z_LOWER + P.SEAT_Z - eps
local zLOnTable = P.Z_LOWER + P.TABLE_TOP_Z + P.TABLE_TOP_T + eps -- just above a grill table's top
local function nearest(list, v) -- the entry of list nearest v
	local best = list[1]
	for _, c in list do
		if math.abs(c - v) < math.abs(best - v) then
			best = c
		end
	end
	return best
end
local function within(v, a, b) -- v strictly between a and b
	return v > a and v < b
end
local function targetPoint(name) -- the first point of the exported walk target `name`
	for _, t in P.TARGETS do
		if t.name == name then
			return t.points[1]
		end
	end
	error("no walk target " .. name)
end

-- Glass bar. Plans to the glass line (the outer face of the BAR_GLASS_T strip); the glass
-- stands on the strip's centreline, so those lines read less by BAR_GLASS_T / 2 + GLASS_T / 2
do
	local bc, bg = P.BAR_COUNTER, P.BAR_GLASS
	local yc = mid(bc[2], bc[4])
	-- each counter end <-> the side glass, just under the top (between the side mullions);
	-- plan: BAR_END, the strip plus the aisle
	gap("glass bar west end <-> side glass", mid(bg[1], bc[1]), yc, zLWork, "x", num(bc[1] - bg[1]))
	gap("glass bar east end <-> side glass", mid(bc[3], bg[3]), yc, zLWork, "x", num(bg[3] - bc[3]))
	-- behind the counter: the back-bar cabinet's front <-> the counter's back
	gap("glass bar aisle: back-bar <-> counter", mid(bc[1], bc[3]), mid(P.BACK_BAR[4], bc[2]), zLWork, "y",
		num((P.BAR_FRONT - P.BAR_DEPTH) - (P.LOWER_WALL[2] + P.BACK_BAR_D)))
	-- door line <-> the stools' north edges: the first stool's seat (it stands in the door, where
	-- there is no glass) and the north glass west of the door (clear of its mullions; the parked
	-- door panels stand east of the door)
	local yS = P.BAR_FRONT + P.BAR_STOOL_SET + P.STOOL_HALF
	local y = mid(yS, bg[4])
	span("glass bar door line <-> stools", { P.BAR_STOOLS[1], y, zStool }, { mid(bg[1], P.BAR_DOOR[1]), y, zStool },
		"y", num(bg[4] - yS))
end

-- UMBRA bar and ECLIPSE service bar: the aisle behind each counter, between its back and the
-- back-bar cabinet's front
do
	local ub, uk = P.UMBRA_BAR, P.UMBRA_BACK
	gap("UMBRA bar aisle: counter <-> back-bar", mid(ub[1], ub[3]), mid(ub[4], uk[2]), zLWork, "y",
		num((P.PARTITION_Y - P.BACK_BAR_D) - (P.UMBRA_FRONT + P.BAR_DEPTH)))
	local sb, sk = P.SERVICE_BAR, P.SERVICE_BACK
	gap("service bar aisle: back-bar <-> counter", mid(sk[3], sb[1]), mid(sb[2], sb[4]), zLWork, "x",
		num((P.SERVICE_FRONT - P.BAR_DEPTH) - (P.INT_X + P.INT_WALL + P.BACK_BAR_D)))
end

-- Communal counter: its two CLEAR_PRIMARY lanes, through a stool's seat, on the stool nearest
-- the wall between north rooms 2 and 3, where the room fronts are solid (between the screen
-- openings) and so is the core's north face (between its two doors); plan: the registered lanes
do
	local c = P.COMMUNAL
	local set = P.COMMUNAL_STOOL_SET + P.STOOL_HALF -- counter edge to a stool row's outer edge
	local x = nearest(P.COMMUNAL_STOOLS, P.NORTH_ROOMS[2][2])
	assert(not within(x, P.SVC_DOOR_LOWER[1], P.SVC_DOOR_LOWER[2])
		and not within(x, P.FIRE_DOOR_LOWER[1], P.FIRE_DOOR_LOWER[2]), "communal probe stool faces a core door")
	for _, r in P.NORTH_ROOMS do
		assert(not within(x, r[1] + P.ROOM_OPEN_INSET, r[2] - P.ROOM_OPEN_INSET),
			"communal probe stool faces a room's screen opening")
	end
	local yS, yN = c[2] - set, c[4] + set
	gap("communal south lane: core <-> stools", x, mid(core[4], yS), zLow, "y", num(yS - core[4]))
	gap("communal north lane: stools <-> room fronts", x, mid(yN, P.NORTH_ROOM_Y), zLow, "y",
		num(P.NORTH_ROOM_Y - yN))
end

-- Private rooms: each walk-in gap, in the front wall's centre plane; the rays end on the fixed
-- screens' end stiles (or on the opening's jamb where the gap meets it). The parked leaf stands
-- on the room side, off this plane
do
	local rw = P.ROOM_WALL
	for i, g in P.NORTH_SCREEN_DOORS do
		gap(string.format("north room %d screen door", i), mid(g[1], g[2]), P.NORTH_ROOM_Y + rw / 2, zL, "x",
			P.SCREEN_DOOR)
	end
	for i, g in P.WEST_SCREEN_DOORS do
		if i ~= P.WEST_RESTROOM_ROOM + 1 then -- the restroom room has no screen front (Plan's index is 0-based)
			gap(string.format("west room %d screen door", i), P.WEST_ROOM_X - rw / 2, mid(g[1], g[2]), zL, "y",
				P.SCREEN_DOOR)
		end
	end
end

-- Bar lounge: seat block backs (LOUNGE_SEAT_OFF + LOUNGE_SEAT_HALF out from a group's centre, up
-- to LOUNGE_SOFA_H) on a group's axis
do
	local G = P.LOUNGE_GROUPS
	local back = P.LOUNGE_SEAT_OFF + P.LOUNGE_SEAT_HALF -- group centre to its seats' backs
	-- the first group and its neighbours east (same row) and north (same column)
	local g, east, north = G[1], G[2], G[3]
	assert(east[2] == g[2] and north[1] == g[1], "bar-lounge groups 2 and 3 are not group 1's neighbours")
	gap("bar lounge aisle: groups east-west", mid(g[1] + back, east[1] - back), g[2], zLow, "x",
		num(east[1] - g[1] - 2 * back))
	gap("bar lounge aisle: groups north-south", g[1], mid(g[2] + back, north[2] - back), zLow, "y",
		num(north[2] - g[2] - 2 * back))
	-- the group north of column B2 (on its north arm's line) <-> the cruciform's north end
	local b2
	for _, q in G do
		if q[2] > P.CROSS[2] and math.abs(q[1] - P.CROSS[1]) < P.CROSS_ARM / 2 then
			b2 = q
		end
	end
	assert(b2, "no bar-lounge group north of column B2")
	local crossN = P.CROSS[2] + P.CROSS_SPAN / 2
	gap("bar lounge group <-> column B2", b2[1], mid(crossN, b2[2] - back), zLow, "y", num(b2[2] - back - crossN))
end

-- ECLIPSE (the VIP rail <-> the pit rail, 6.8 on plan, is the "VIP rail <-> pit rail" line above)
do
	local dj = P.DJ_PLATFORM
	-- pit rim <-> DJ plinth on the club axis: the rim has no rail on the DJ side, so the west
	-- ray runs inside the floor finish (a ray ignores the part it starts in) to the rim riser's
	-- face; the east ray runs under the plinth's top
	local x = mid(dance[3], dj[1])
	span("ECLIPSE pit rim <-> DJ plinth", { x, P.CLUB_AXIS_Y, P.Z_LOWER - D.FINISH_T / 2 },
		{ x, P.CLUB_AXIS_Y, P.Z_LOWER + P.DJ_PLINTH / 2 }, "x", num(dj[1] - dance[3]))
	-- the east VIP booth's east arm (its back) <-> the east rail, which runs outside the ledge's
	-- edge; plan 0 (no slot). The rail's glass stands on the rail strip's centreline, so the built
	-- value reads more by VIP_RAIL_T / 2 - GLASS_T / 2
	local bx = P.VIP_BOOTH_X[#P.VIP_BOOTH_X] + P.BOOTH
	gap("VIP booth east arm <-> ledge edge (rail)", mid(vip[3], vip[3] + P.VIP_RAIL_T / 2),
		P.VIP_BOOTH_Y + P.BOOTH / 2, zL, "x", num(vip[3] - bx))
	-- service-bar stools' east edge <-> the pit's west rim rail, through the first stool's seat;
	-- plan to the rim; the rail stands SHOE_D / 2 inside it, so the built value reads more by
	-- SHOE_D / 2 - GLASS_T / 2
	local sx = P.SERVICE_FRONT + P.BAR_STOOL_SET + P.STOOL_HALF
	gap("ECLIPSE service stools <-> pit rail", mid(sx, dance[1]), P.SERVICE_STOOLS[1], zStool, "x",
		num(dance[1] - sx))
	-- the flush door's clear width with its leaf parked: its south jamb (in the wall) <-> the
	-- parked leaf's end at the hinge (on the HWA side)
	span("ECLIPSE flush door: jamb <-> parked leaf", { P.INT_X + P.INT_WALL / 2, P.CLUB_AXIS_Y, zL },
		{ P.INT_X - D.LEAF_T / 2, P.CLUB_AXIS_Y, zL }, "y", P.CLUB_DOOR[2] - P.CLUB_DOOR[1])
end

-- UMBRA
do
	local ud, ul, sd, sl = P.UMBRA_DOOR, P.UMBRA_DOOR_LEAF, P.SPEAK_DOOR, P.SPEAK_DOOR_LEAF
	-- each bookcase door's clear width with its leaf parked: the far jamb (in the wall) <-> the
	-- parked leaf's end at the hinge (inside UMBRA, over its plan footprint; built INT_WALL or
	-- PARTITION_T less LEAF_T deep, so the ray runs through the footprint's middle)
	local uy, ux = mid(ud[1], ud[2]), mid(ul[1], ul[3])
	span("UMBRA bookcase (bar lounge): jamb <-> leaf", { P.INT_X + P.INT_WALL / 2, uy, zL }, { ux, uy, zL }, "y",
		ud[2] - ud[1])
	local sx = mid(sd[1], sd[2])
	span("UMBRA bookcase (ECLIPSE): jamb <-> leaf", { sx, P.PARTITION_Y + P.PARTITION_T / 2, zL },
		{ sx, mid(sl[2], sl[4]), zL }, "x", sd[2] - sd[1])
	-- the inside target's lane: the piano case's north edge (ray from the target point; the piano
	-- stands between the target and the tinted facade) <-> the parked bar-lounge leaf's south end
	-- (ray on the leaf's line); the second ray alone is the target's margin to the leaf
	local t = targetPoint("UMBRA hidden door (inside)")
	span("UMBRA inside target: piano <-> leaf", { t[1], t[2], zL }, { ux, t[2], zL }, "y",
		num(ul[2] - (P.UMBRA_PIANO[2] + P.UMBRA_PIANO_L / 2)))
	-- the clusters' seat footprints as the plan registers them: each seat's box, 2 x CLUB_CHAIR_HALF
	-- deep radially and n times that along the tangent, turned by angle + yaw + twist, bounded
	local seats = {}
	for k, c in P.UMBRA_CLUSTERS do
		for _, s in c[4] do
			local th = math.rad(s[1] + c[3])
			local x, y = c[1] + s[2] * math.cos(th), c[2] + s[2] * math.sin(th)
			local q = th + math.rad(s[4])
			local hr, ht = P.CLUB_CHAIR_HALF, s[3] * P.CLUB_CHAIR_HALF
			local ex = math.abs(math.cos(q)) * hr + math.abs(math.sin(q)) * ht
			local ey = math.abs(math.sin(q)) * hr + math.abs(math.cos(q)) * ht
			table.insert(seats, { k = k, x0 = x - ex, y0 = y - ey, x1 = x + ex, y1 = y + ey, x = x, y = y })
		end
	end
	-- the spine: UMBRA's west wall face <-> the westmost seat, on the line of that seat's box edge
	-- farther from the bar-lounge bookcase opening (on the seat's centre line the ray can leave
	-- UMBRA through the open doorway)
	local west = seats[1]
	for _, s in seats do
		if s.x0 < west.x0 then
			west = s
		end
	end
	local sp = P.UMBRA_SPINE
	local wy = math.abs(west.y0 - mid(ud[1], ud[2])) > math.abs(west.y1 - mid(ud[1], ud[2])) and west.y0 + eps
		or west.y1 - eps
	gap("UMBRA spine: west wall <-> westmost seat", mid(sp[1], west.x0), wy, zLow, "x", num(west.x0 - sp[1]))
	-- one aisle between two clusters: the narrowest gap along x between seats of different clusters
	-- whose boxes overlap by more than a chair's half along y, measured in the overlap's middle
	local best
	for _, a in seats do
		for _, b in seats do
			local overlap = math.min(a.y1, b.y1) - math.max(a.y0, b.y0)
			if a.k ~= b.k and b.x0 > a.x1 and overlap > P.CLUB_CHAIR_HALF then
				if not best or b.x0 - a.x1 < best.g then
					best = { g = b.x0 - a.x1, x = mid(a.x1, b.x0), y = mid(math.max(a.y0, b.y0), math.min(a.y1, b.y1)) }
				end
			end
		end
	end
	gap("UMBRA aisle between clusters", best.x, best.y, zLow, "x", num(best.g))
	-- the bar stools' band: the stool row's front <-> the nearest seat under a stool (its box's
	-- north edge), on that stool's line
	local yS = P.UMBRA_FRONT - P.BAR_STOOL_SET - P.STOOL_HALF
	local near
	for _, s in seats do
		local stoolX = nearest(P.UMBRA_STOOLS, s.x)
		if within(stoolX, s.x0, s.x1) and s.y1 < yS and (not near or s.y1 > near.y1) then
			near = { y1 = s.y1, x = stoolX }
		end
	end
	local yb = mid(near.y1, yS)
	span("UMBRA cluster <-> bar stools", { near.x, yb, zLow }, { near.x, yb, zStool }, "y", num(yS - near.y1))
	-- a chandelier over a cluster: up from just above the first cluster's table top, under its inner
	-- ring's first drop (on plan +x of its centre, the lowest)
	local c1 = P.UMBRA_CHANDELIERS[1]
	above("UMBRA chandelier bottom over a cluster", c1[1] + D.CHANDELIER_INNER_R, c1[2],
		P.Z_LOWER + P.LOUNGE_TABLE_H + eps, num(P.Z_LOWER + D.CHANDELIER_Z))
	-- the bulkhead over the spine, between the bar-lounge leaf and the partition's bulkhead band
	above("UMBRA bulkhead underside", sp[1] + D.UMBRA_SOFFIT_W / 2,
		mid(ul[4], P.PARTITION_Y - D.UMBRA_SOFFIT_W), zL, num(P.Z_LOWER_CEIL - D.UMBRA_SOFFIT_DROP))
end

-- Lower floor heights (absolute plan z)
do
	local bc, c = P.BAR_COUNTER, P.COMMUNAL
	local zHead = P.Z_LOWER + P.AVATAR_H
	floor("glass bar counter top", mid(bc[1], bc[3]), mid(bc[2], bc[4]), zHead, num(P.Z_LOWER + P.COUNTER_Z))
	floor("glass bar stool seat", P.BAR_STOOLS[1], P.BAR_FRONT + P.BAR_STOOL_SET, zHead,
		num(P.Z_LOWER + P.BAR_SEAT_Z))
	-- the communal top between its south edge and the trench, clear of the trench's rim and slots
	floor("communal counter top", mid(c[1], c[3]), mid(c[2], mid(c[2], c[4]) - P.TRENCH_W / 2), zHead,
		num(P.Z_LOWER + P.TABLE_TOP_Z + P.TABLE_TOP_T))
	-- north room 1's hood as built (raised; the seating response drops it in Play only), from just
	-- above the table's top in the hood wall, as on the main floor: its brass ring is decor, so the
	-- collidable body starts HOOD_RING_T above HOOD_Z[1]
	local r = P.NORTH_ROOMS[1]
	above("room hood underside (body above ring)", r[3] + P.HOOD_R_SMALL - D.HOOD_WALL / 2,
		P.NORTH_ROOM_TABLE_Y, zLOnTable, num(P.Z_LOWER + P.HOOD_Z[1] + P.HOOD_RING_T))
	-- up from the pit floor at its centre, on the club axis: inside the halo's inner ring and the
	-- corona, under neither, so the ray reads the ceiling
	above("ceiling over the pit (centre)", mid(dance[1], dance[3]),
		P.CLUB_AXIS_Y, P.Z_LOWER - P.PIT_DEPTH + eps, num(P.Z_LOWER_CEIL))
	-- the first VIP booth's back-arm cushion, mid-depth in front of the back
	floor("VIP booth seat (back arm)", P.VIP_BOOTH_X[1] + P.BOOTH / 2, P.VIP_BOOTH_Y + (D.BACK_T + P.BOOTH_ARM) / 2,
		P.Z_LOWER + P.VIP_RISE + P.AVATAR_H, num(P.Z_LOWER + P.VIP_RISE + P.SEAT_Z))
end
return table.concat(out, "\n")
