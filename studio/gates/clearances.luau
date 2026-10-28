-- Built-clearance gate (run with execute_luau, datamodel "Edit"). Measures key widths in
-- the built geometry under a root folder (default Workspace.Dalbit.Building) by casting
-- rays both ways from a probe point and adding the two distances; rays only hit collidable
-- parts, so walk-through hidden doors and decor count as open. Probes and the plan values
-- they are compared with are derived from Plan (and, for build-detail sizes such as a door
-- leaf's thickness, from Kit.Detail). Each line: label, built, plan, the parts hit.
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
local wr = P.WEST_ROOMS[1]
gap("west room 1 screen opening", P.WEST_ROOM_X - P.ROOM_WALL / 2, mid(wr[1], wr[2]), zL, "y",
	wr[2] - wr[1] - 2 * P.ROOM_OPEN_INSET)
local nr = P.NORTH_ROOMS[2]
gap("north room 2 screen opening", nr[3], P.NORTH_ROOM_Y + P.ROOM_WALL / 2, zL, "x",
	nr[2] - nr[1] - 2 * P.ROOM_OPEN_INSET)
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
return table.concat(out, "\n")
