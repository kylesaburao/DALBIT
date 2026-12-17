--!strict
-- Built-clearance gate (run with execute_luau, datamodel "Edit"). Measures key widths in
-- the built geometry under a root folder (default Workspace.Dalbit.Building) by casting
-- rays both ways from a probe point and adding the two distances; rays only hit collidable
-- parts, so decor (props, glow and LED strips, brass rings) counts as open, while Seats
-- (stools, cushions) and the swing leaves, measured as built parked open (the ECLIPSE flush
-- door, UMBRA's bookcases), are solid. Probes and the plan values they are compared with are
-- derived from Plan (and, for build-detail sizes such as a door leaf's thickness, from
-- Kit.Detail). Each line: label, built, plan, the parts hit. Probes are plate points and plan axes, set in the world
-- through the building frame (Kit.Building, converted by BuildingFrame), so the gate follows the Building wherever it
-- stands.
-- Root parameter: to gate another build (e.g. a sibling rebuild), set _G.gateRoot to its
-- folder before running; it is cleared on use, so a later run measures the default again.
-- The first output line names the root measured.
type PlanApi = typeof(require(game.ServerStorage.DalbitBuild.Plan))
type KitApi = typeof(require(game.ServerStorage.DalbitBuild.Kit))
type FrameApi = typeof(require(game.ServerStorage.DalbitBuild.BuildingFrame))
local root: Instance = _G.gateRoot or workspace.Dalbit.Building
_G.gateRoot = nil
local Plan = require(game.ServerStorage.DalbitBuild.Plan:Clone()) :: PlanApi
-- Kit requires its sibling Plan, so copy the whole kit folder (fresh, like Plan above)
local kit = game.ServerStorage.DalbitBuild:Clone()
local Kit = require(kit.Kit) :: KitApi
local BuildingFrame = require(kit.BuildingFrame) :: FrameApi
local D, frame = Kit.Detail, Kit.Building
local REACH = 2 * Plan.PLATE -- ray length: longer than any span in the plate
local params = RaycastParams.new()
params.FilterDescendantsInstances = { root }
params.FilterType = Enum.RaycastFilterType.Include
params.RespectCanCollide = true
local function W(x: number, y: number, z: number)
	return BuildingFrame.toWorld(frame, x, y, z)
end
local dirs = {
	x = BuildingFrame.toWorldVector(frame, 1, 0, 0),
	y = BuildingFrame.toWorldVector(frame, 0, 1, 0),
	z = BuildingFrame.toWorldVector(frame, 0, 0, 1),
}
local function hit(o: Vector3, d: Vector3): (number, string)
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
local mid = function(a: number, b: number): number
	return (a + b) / 2
end

gap("core <-> centre column", mid(core[3], crossW), P.CROSS[2], zM, "x", crossW - core[3])
gap(
	"core south face <-> void balustrade",
	mid(P.CORE_DOOR[2], core[3]),
	mid(core[2], void[4]),
	zM,
	"y",
	core[2] - void[4]
)
gap(
	"kitchen wall <-> core",
	mid(P.KITCHEN[3], core[1]),
	mid(P.KITCHEN[2], P.KITCHEN_DOOR[1]),
	zM,
	"x",
	core[1] - P.KITCHEN[3]
)
gap("centre column <-> portal glass", mid(crossE, P.INT_X), P.CROSS[2], zM, "x", P.INT_X - crossE)
gap("club inner door <-> pit rail", mid(vest[3], dance[1]), mid(vest[2], P.CLUB_DOOR[1]), zL, "x", dance[1] - vest[3])
gap(
	"VIP rail <-> pit rail",
	mid(dance[1], P.VIP_GAP[1]),
	mid(P.VIP_RAIL_Y, dance[2]),
	zL,
	"y",
	dance[2] - P.VIP_RAIL_Y - P.VIP_RAIL_T
)
gap("core door (main)", P.AXIS_X, core[2] + P.CORE_WALL / 2, zM, "x", P.CORE_DOOR[2] - P.CORE_DOOR[1])
gap("core door (lower)", P.AXIS_X, core[2] + P.CORE_WALL / 2, zL, "x", P.CORE_DOOR[2] - P.CORE_DOOR[1])
gap(
	"glass bar door",
	mid(P.BAR_DOOR[1], P.BAR_DOOR[2]),
	P.BAR_GLASS[4] - P.BAR_GLASS_T / 2,
	zL,
	"x",
	P.BAR_DOOR[2] - P.BAR_DOOR[1]
)
gap(
	"portal sliding opening",
	P.INT_X,
	mid(P.PORTAL_DOOR[1], P.PORTAL_DOOR[2]),
	zM,
	"y",
	P.PORTAL_DOOR[2] - P.PORTAL_DOOR[1]
)
gap(
	"east wing sliding opening",
	P.PORTAL_X1,
	mid(P.WING_DOOR[1], P.WING_DOOR[2]),
	zM,
	"y",
	P.WING_DOOR[2] - P.WING_DOOR[1]
)
gap("ECLIPSE flush door", P.INT_X + P.INT_WALL / 2, P.CLUB_AXIS_Y, zL, "y", P.CLUB_DOOR[2] - P.CLUB_DOOR[1])
gap("ECLIPSE inner door", vest[3] - P.VESTIBULE_WALL / 2, P.CLUB_AXIS_Y, zL, "y", P.CLUB_DOOR[2] - P.CLUB_DOOR[1])
gap(
	"kitchen door",
	P.KITCHEN[3] - P.ROOM_WALL / 2,
	mid(P.KITCHEN_DOOR[1], P.KITCHEN_DOOR[2]),
	zM,
	"y",
	P.KITCHEN_DOOR[2] - P.KITCHEN_DOOR[1]
)
gap(
	"UMBRA hidden door (bar lounge)",
	P.INT_X + P.INT_WALL / 2,
	mid(P.UMBRA_DOOR[1], P.UMBRA_DOOR[2]),
	zL,
	"y",
	P.UMBRA_DOOR[2] - P.UMBRA_DOOR[1]
)
gap(
	"UMBRA hidden door (ECLIPSE)",
	mid(P.SPEAK_DOOR[1], P.SPEAK_DOOR[2]),
	P.PARTITION_Y + P.PARTITION_T / 2,
	zL,
	"x",
	P.SPEAK_DOOR[2] - P.SPEAK_DOOR[1]
)
-- (the private rooms' screen openings: the walk-in gaps, one line per room, in phase 4 below)
local nr = P.NORTH_ROOMS[2]
gap("north room 2 inside width", nr[3], P.NORTH_ROOM_Y + P.TABLE_DEPTH_SMALL, zL, "x", nr[2] - nr[1] - 2 * P.ROOM_WALL)
local yMidFlight = mid(P.LANDING_Y, void[4])
local zWest = P.Z_LANDING + (yMidFlight - P.LANDING_Y) / P.STAIR_TREAD * P.STAIR_RISER + P.AVATAR_H / 2
local zEast = P.Z_LANDING - (yMidFlight - P.LANDING_Y) / P.STAIR_TREAD * P.STAIR_RISER + P.AVATAR_H / 2
gap("west flight clear width", mid(w[1], w[2]), yMidFlight, zWest, "x", w[2] - w[1])
gap("east flight clear width", mid(e[1], e[2]), yMidFlight, zEast, "x", e[2] - e[1])
gap(
	"landing depth between the flights",
	P.AXIS_X,
	mid(void[2], P.LANDING_Y),
	P.Z_LANDING + P.AVATAR_H / 2,
	"y",
	P.LANDING_N - void[2]
)
gap("lift lobby width (main)", P.AXIS_X, P.LOBBY_SPAWN[2], zM, "x", P.LOBBY[3] - P.LOBBY[1])
gap("lift lobby width (lower)", P.AXIS_X, P.LOBBY_SPAWN[2], zL, "x", P.LOBBY[3] - P.LOBBY[1])
local eps = P.STAIR_RISER / 10 -- start just above the floor
above(
	"headroom under the landing",
	mid(w[1], w[2]),
	mid(void[2], P.LANDING_Y),
	P.Z_LOWER + eps,
	P.Z_LANDING - P.LANDING_SLAB
)
above("headroom under the west flight, mid-run", mid(w[1], w[2]), yMidFlight, P.Z_LOWER + eps, "> 9")
above("lift lobby ceiling (main)", P.AXIS_X, P.LOBBY_SPAWN[2], P.Z_MAIN + eps, P.Z_MAIN + P.LOBBY_H)
above("lift lobby ceiling (lower)", P.AXIS_X, P.LOBBY_SPAWN[2], P.Z_LOWER + eps, P.Z_LOWER + P.LOBBY_H)
above("lower ceiling", P.CROSS[1], P.CROSS[2] + P.CROSS_SPAN, P.Z_LOWER + eps, P.Z_LOWER_CEIL)
above(
	"door head (glass bar)",
	mid(P.BAR_DOOR[1], P.BAR_DOOR[2]),
	P.BAR_GLASS[4] - P.BAR_GLASS_T / 2,
	P.Z_LOWER + eps,
	P.Z_LOWER + P.DOOR_H
)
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
-- through a grill table top's upper layer (the A7 border, its full size; the edge band under it is set in)
local zTable = P.Z_MAIN + P.TABLE_TOP_Z + P.TABLE_TOP_T - P.TABLE_TOP_T / 2 / 2
local zChair = P.Z_MAIN + P.TABLE_TOP_Z -- through a grill-table chair's back (floor to table top), under the top
local zOnTable = P.Z_MAIN + P.TABLE_TOP_Z + P.TABLE_TOP_T + eps -- just above a grill table's top
local zSeat = P.Z_MAIN + P.SEAT_Z - eps -- through a chair's, a bench's or a floor cushion's seat
local zStoolM = P.Z_MAIN + P.BAR_SEAT_Z - eps -- through a main-floor counter stool's seat
local zNosing = P.Z_MAIN + D.DINING_PLATFORM_RISE - D.NOSING_H / 2 -- through the floor-seating platform's nosing
-- a 6-seat table's centre to its chairs' backs (table_bbox): the terrace grills'
local chairs = P.TABLE_DEPTH / 2 + P.CHAIR_GAP + P.CHAIR_DEPTH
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
-- the middle of the first planter bay's overlap with plan y a0..a1, or nil
local function bayOverlap(a0: number, a1: number): number?
	for _, b in P.PLANTER_BAYS do
		local lo, hi = math.max(a0, b[2]), math.min(a1, b[4])
		if hi > lo then
			return mid(lo, hi)
		end
	end
	return nil
end

-- The main floor's dining (phase 5c3) as built from Plan's tuples: a grill table {cx, cy, seats, rot, sides}
-- (DINING_*), a booth {cx, cy, seats, rot, the plan yaw its mouth faces} (BOOTHS_*), a window ledge {x0, y0, x1, y1,
-- the plan yaw its front faces} (DINING_LEDGES). Plan values are the registered footprints' (render_plan.py's
-- table_bbox, booth_bbox, window_ledge_box). A Korean modern chair's back stiles stand STOOL_LEG_INSET inside its
-- footprint's back edge, on lines `stile` either side of its centre: probes run on a stile line, so a lane bounded by
-- chairs reads STOOL_LEG_INSET more per chair than its plan value.
local stile = P.CHAIR_W / 2 - D.STOOL_LEG_INSET - D.STOOL_LEG / 2
-- a grill table's top: its length along its axis and depth across (a 6-seat table's depth, else the small one's)
local function topSize(t: { number })
	return P.SEAT_PITCH * t[3] / 2, t[3] == 6 and P.TABLE_DEPTH or P.TABLE_DEPTH_SMALL
end
local function topRect(t: { number }) -- its top's plan rect
	local len, dep = topSize(t)
	local hx, hy = t[4] == 1 and dep / 2 or len / 2, t[4] == 1 and len / 2 or dep / 2
	return { t[1] - hx, t[2] - hy, t[1] + hx, t[2] + hy }
end
local function reach(t: { number }) -- its centre to its chairs' backs (the footprint), across its axis
	local _, dep = topSize(t)
	return dep / 2 + P.CHAIR_GAP + P.CHAIR_DEPTH
end
local function firstPlace(t: { number }) -- its first chair place's offset along its axis from its centre
	return -(t[3] / 2 - 1) / 2 * P.SEAT_PITCH
end
local function chaired(t: { number }) -- its chaired long sides: high (+y, +x when turned), low
	return bit32.band(t[5], P.SIDES_HIGH) ~= 0, bit32.band(t[5], P.SIDES_LOW) ~= 0
end
local function tableBox(t: { number }) -- render_plan.py's table_bbox: the top, and its chairs on the chaired sides
	local r, hi, lo = topRect(t), chaired(t)
	local c = P.CHAIR_GAP + P.CHAIR_DEPTH
	if t[4] == 1 then
		return { r[1] - (lo and c or 0), r[2], r[3] + (hi and c or 0), r[4] }
	end
	return { r[1], r[2] - (lo and c or 0), r[3], r[4] + (hi and c or 0) }
end
local function boothBox(t: { number }) -- booth_bbox: the table's top along its axis, a bench BANQUETTE_GAP off each long side
	local len, dep = topSize(t)
	local half = dep / 2 + P.BANQUETTE_GAP + P.BANQUETTE_DEPTH
	if t[4] == 1 then
		return { t[1] - half, t[2] - len / 2, t[1] + half, t[2] + len / 2 }
	end
	return { t[1] - len / 2, t[2] - half, t[1] + len / 2, t[2] + half }
end
-- a window ledge's footprint with its stools (window_ledge_box), and its stools' centre line across it
local function ledgeBox(r: { number })
	local s, set = P.WINDOW_LEDGE_REACH - P.WINDOW_LEDGE_D, P.COMMUNAL_STOOL_SET
	return ({
		[P.FACE_N] = { { r[1], r[2], r[3], r[4] + s }, r[4] + set },
		[P.FACE_S] = { { r[1], r[2] - s, r[3], r[4] }, r[2] - set },
		[P.FACE_E] = { { r[1], r[2], r[3] + s, r[4] }, r[3] + set },
		[P.FACE_W] = { { r[1] - s, r[2], r[3], r[4] }, r[1] - set },
	})[r[5]]
end
local TOWARD = { [P.FACE_N] = { 0, 1 }, [P.FACE_S] = { 0, -1 }, [P.FACE_E] = { 1, 0 }, [P.FACE_W] = { -1, 0 } }
local TABLES = { P.DINING_SOUTH, P.DINING_CORE, P.DINING_NORTH, P.DINING_NORTH_BANQUETTE, P.DINING_WING }
-- Like gap, along the plan direction from point p toward point q ({x, y} each), from their midpoint at z: a pinch
-- that is not square to the plan's axes (a column's face to a footprint's corner).
local function toward(label: string, p: { number }, q: { number }, z: number, plan: number | string)
	local d = BuildingFrame.toWorldVector(frame, q[1] - p[1], q[2] - p[2], 0).Unit
	local o = W(mid(p[1], q[1]), mid(p[2], q[2]), z)
	local a, an = hit(o, d)
	local b, bn = hit(o, -d)
	table.insert(out, string.format("%-44s %7.2f  plan %-6s [%s | %s]", label, a + b, tostring(plan), bn, an))
end
-- column c {x, y}'s face <-> plan rect r, on the line from the column's centre to r's nearest point (render_plan.py's
-- column check: that distance less COL_R); the built ray runs on to the first solid beyond the footprint's edge
local function columnTo(label, c, r, z)
	local qx, qy = math.clamp(c[1], r[1], r[3]), math.clamp(c[2], r[2], r[4])
	local dx, dy = qx - c[1], qy - c[2]
	local dist = math.sqrt(dx * dx + dy * dy)
	toward(label, { c[1] + dx / dist * P.COL_R, c[2] + dy / dist * P.COL_R }, { qx, qy }, z, num(dist - P.COL_R))
	return dist - P.COL_R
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
	-- westmost south table's top (DINING_SOUTH; its chairs sit along its long sides, off this line)
	cube = P.CHANNELS[2][3] - inset
	local ws = P.DINING_SOUTH[1]
	for _, t in P.DINING_SOUTH do
		if t[1] < ws[1] then
			ws = t
		end
	end
	local tx0, ty = topRect(ws)[1], ws[2]
	x = mid(cube, tx0)
	span("hall south-dining lane: cubes <-> table end", { x, cubeY(ty), zF }, { x, ty, zTable }, "x", num(tx0 - cube))
	-- the window ledges on the south glass: a stool's back (through its seat) <-> the nearest standing top's south
	-- edge (just under the top); plan: the registered lane + STAND_REACH, as the lanes above
	local best: { a: number, sx: number, y0: number }?
	for i, r in P.DINING_LEDGES do
		for _, h in P.LEDGES_HALL do
			if r[1] == h[1] and r[2] == h[2] and r[3] == h[3] and r[4] == h[4] then
				local box = ledgeBox(r)[1]
				for _, sx in P.STAND_X do
					for _, a in P.DINING_LEDGE_STOOLS[i] do
						if not best or math.abs(a - sx) < math.abs(best.a - sx) then
							best = { a = a, sx = sx, y0 = box[4] }
						end
					end
				end
			end
		end
	end
	assert(best, "no window ledge on the hall's south glass")
	local yTop0 = P.STAND_Y[1] - stand
	y = mid(best.y0, yTop0)
	span("hall ledge stool <-> standing top", { best.a, y, zStoolM }, { best.sx, y, zWork }, "y", num(yTop0 - best.y0))
end

-- Kitchen
do
	local k, isl = P.KITCHEN, P.KITCHEN_ISLAND
	local xIn = k[3] - P.ROOM_WALL -- the east wall's inside face
	local kx, iy = mid(k[1], k[3]), mid(isl[2], isl[4])
	-- aisles between work-top edges, just under the work tops (a ray at zM would hit the
	-- doors set back under them)
	gap(
		"kitchen west aisle: work tops",
		mid(P.KITCHEN_WEST[3], isl[1]),
		iy,
		zWork,
		"x",
		num(isl[1] - P.KITCHEN_WEST[3])
	)
	gap("kitchen east aisle: island top <-> wall", mid(isl[3], xIn), iy, zWork, "x", num(xIn - isl[3]))
	-- butcher display's back (its case is open at the back above the body, so the ray runs at
	-- half the body's height) <-> island's south face
	gap(
		"kitchen butcher body <-> island",
		kx,
		mid(P.BUTCHER[4], isl[2]),
		P.Z_MAIN + D.BUTCHER_BODY_H / 2,
		"y",
		num(isl[2] - P.BUTCHER[4])
	)
	gap(
		"kitchen island <-> pass: work tops",
		kx,
		mid(isl[4], P.KITCHEN_PASS[2]),
		zWork,
		"y",
		num(P.KITCHEN_PASS[2] - isl[4])
	)
	-- east aisle north of the island: the island top's east edge (ray just inside its north
	-- end) <-> the door leaf parked flat on the wall's inside face north of the door (ray at
	-- zM just north of the door); plan: the east aisle less the leaf (accepted at 6.8)
	local leaf = xIn - D.LEAF_T
	local x = mid(isl[3], leaf)
	span(
		"kitchen east aisle: island <-> parked leaf",
		{ x, isl[4] - eps, zWork },
		{ x, P.KITCHEN_DOOR[2] + eps, zM },
		"x",
		num(leaf - isl[3])
	)
	-- column A2's north face <-> the butcher display's glass front, on the column's centreline
	local a2x, a2y = P.RING[1], P.RING[2]
	gap(
		"column A2 <-> butcher display",
		a2x,
		mid(a2y + P.COL_R, P.BUTCHER[2]),
		zM,
		"y",
		num(P.BUTCHER[2] - a2y - P.COL_R)
	)
	-- (the kitchen door opening is the "kitchen door" line above)
end

-- Dining west of the portal: chair backs at zChair, table tops at zTable, seats at zSeat
do
	-- north dining's two rows (DINING_NORTH by y): a 6-seat table of each, the second row's nearest the first's
	local ys = {}
	for _, t in P.DINING_NORTH do
		if not table.find(ys, t[2]) then
			table.insert(ys, t[2])
		end
	end
	table.sort(ys)
	-- the 6-seat table of `list` at y (the one nearest plan x `near`)
	local function sixIn(list: { { number } }, y: number?, near: number): { number }
		local best: { number }?
		for _, t in list do
			if
				t[3] == 6
				and (not y or t[2] == y)
				and (not best or math.abs(t[1] - near) < math.abs(best[1] - near))
			then
				best = t
			end
		end
		return assert(best, "no 6-seat table to probe")
	end
	local r1 = sixIn(P.DINING_NORTH, ys[1], -math.huge)
	local r2 = sixIn(P.DINING_NORTH, ys[2], r1[1])
	-- row 1's north chairs <-> row 2's south chairs (staggered: each ray on its own chair's stile line)
	local yN, yS = r1[2] + reach(r1), r2[2] - reach(r2)
	local y = mid(yN, yS)
	span(
		"north dining: row 1 <-> row 2 chairs",
		{ r1[1] + firstPlace(r1) + stile, y, zChair },
		{ r2[1] + firstPlace(r2) + stile, y, zChair },
		"y",
		num(yS - yN)
	)
	-- row 2's north chairs <-> the first banquette table's south chairs (row 2's table nearest it)
	local bq = P.DINING_NORTH_BANQUETTE[1]
	local r2b = sixIn(P.DINING_NORTH, ys[2], bq[1])
	yN, yS = r2b[2] + reach(r2b), bq[2] - reach(bq)
	y = mid(yN, yS)
	span(
		"north dining: row 2 <-> banquette chairs",
		{ r2b[1] + firstPlace(r2b) + stile, y, zChair },
		{ bq[1] + firstPlace(bq) + stile, y, zChair },
		"y",
		num(yS - yN)
	)
	-- each glass bench's seat front <-> its first table's edge: the table top's edge (just under its top) and the seat
	-- cushion's front (through it); plan BANQUETTE_GAP. The north banquette's and the wing's first tables, the first
	-- booth's high side
	local function benchGap(label, t, sign)
		local r = topRect(t)
		local axis = t[4] == 1 and "x" or "y"
		local edge = (sign > 0) and (axis == "x" and r[3] or r[4]) or (axis == "x" and r[1] or r[2])
		local seat = edge + sign * P.BANQUETTE_GAP
		local c = mid(edge, seat)
		local tp = axis == "x" and { c, t[2], zTable } or { t[1], c, zTable }
		local sp = axis == "x" and { c, t[2], zSeat } or { t[1], c, zSeat }
		if sign > 0 then
			span(label, tp, sp, axis, num(P.BANQUETTE_GAP))
		else
			span(label, sp, tp, axis, num(P.BANQUETTE_GAP))
		end
	end
	for _, l in
		{
			{ label = "north banquette", tables = P.DINING_NORTH_BANQUETTE },
			{ label = "wing banquette", tables = P.DINING_WING },
		}
	do
		for _, t in l.tables do
			local hi, lo = chaired(t)
			if hi ~= lo then
				benchGap(l.label .. ": table <-> bench seat", t, hi and -1 or 1)
				break
			end
		end
	end
	benchGap("booth: table <-> bench seat", P.DINING_BOOTHS[1], 1)
	-- each booth: its mouth's width between the two benches' seat fronts, through the seats just inside its open end;
	-- and its mouth <-> the end of the nearest table top in front of it on its centre line, where one stands within
	-- CLEAR_PRIMARY (a lane in front of the mouth)
	for _, b in P.DINING_BOOTHS do
		local len, dep = topSize(b)
		local d = TOWARD[b[5]]
		local alongX = b[4] ~= 1
		local a = (alongX and b[1] or b[2]) + (alongX and d[1] or d[2]) * (len / 2 - eps)
		gap(
			string.format("booth (%g, %g) mouth: bench fronts", b[1], b[2]),
			alongX and a or b[1],
			alongX and b[2] or a,
			zSeat,
			alongX and "y" or "x",
			num(dep + 2 * P.BANQUETTE_GAP)
		)
		local s = alongX and d[1] or d[2]
		local mouth = (alongX and b[1] or b[2]) + s * len / 2
		local line = alongX and b[2] or b[1]
		local near
		for _, list in TABLES do
			for _, t in list do
				local r = topRect(t)
				local c0, c1 = alongX and r[2] or r[1], alongX and r[4] or r[3]
				local endAt = s > 0 and (alongX and r[1] or r[2]) or (alongX and r[3] or r[4])
				local g = s * (endAt - mouth)
				if line > c0 and line < c1 and g > 0 and (not near or g < near.g) then
					near = { g = g, e = endAt }
				end
			end
		end
		if near and near.g <= P.CLEAR_PRIMARY then
			local m = mid(mouth, near.e)
			gap(
				string.format("booth (%g, %g) mouth <-> table end", b[1], b[2]),
				alongX and m or line,
				alongX and line or m,
				zTable,
				alongX and "x" or "y",
				num(near.g)
			)
		end
	end
	-- the floor-seating platform (one riser high; its edges are its nosing's): the core route west of it to the wine
	-- wall, the centre column's north tip south of it, the booths on the portal glass north of it
	local pl = P.DINING_PLATFORM
	if #pl > 0 then
		local py = mid(pl[2], pl[4])
		local ww = P.WINE_WALL
		local x = mid(ww[3], pl[1])
		span("core route: wine wall <-> platform", { x, py, zM }, { x, py, zNosing }, "x", num(pl[1] - ww[3]))
		local tip = P.CROSS[2] + P.CROSS_SPAN / 2
		y = mid(tip, pl[2])
		span("centre column <-> platform", { P.CROSS[1], y, zM }, { P.CROSS[1], y, zNosing }, "y", num(pl[2] - tip))
		local nb
		for _, b in P.DINING_BOOTHS do
			local r = boothBox(b)
			if r[1] < pl[3] and r[3] > pl[1] and r[2] >= pl[4] and (not nb or r[2] < nb[2]) then
				nb = r
			end
		end
		if nb then
			local bx = mid(math.max(nb[1], pl[1]), math.min(nb[3], pl[3]))
			y = mid(pl[4], nb[2])
			span(
				"platform <-> booth on the portal glass",
				{ bx, y, zNosing },
				{ bx, y, zChair },
				"y",
				num(nb[2] - pl[4])
			)
		end
	end
end

-- Columns <-> the dining: each main-floor ring column's face <-> the nearest registered dining footprint (tables with
-- their chairs, booths, benches, window ledges with their stools, the platform, the stations), where one stands within
-- CLEAR_PRIMARY of it, on the line from the column's centre to the footprint's nearest point; then the way north past
-- C2, between it and the wing banquette's first table north of it
do
	local pieces: { { name: string, r: { number } } } = {}
	local function add(name: string, r: { number })
		table.insert(pieces, { name = name, r = r })
	end
	for _, list in TABLES do
		for _, t in list do
			add(string.format("table (%g, %g)", t[1], t[2]), tableBox(t))
		end
	end
	for _, b in P.DINING_BOOTHS do
		add(string.format("booth (%g, %g)", b[1], b[2]), boothBox(b))
	end
	for _, b in P.DINING_BENCHES do
		add(string.format("bench (%g, %g)", b[1], b[2]), b)
	end
	for _, l in P.DINING_LEDGES do
		add(string.format("window ledge (%g, %g)", l[1], l[2]), ledgeBox(l)[1])
	end
	if #P.DINING_PLATFORM > 0 then
		add("platform", P.DINING_PLATFORM)
	end
	for _, s in P.STATIONS do
		add(string.format("station (%g, %g)", s[1], s[2]), s)
	end
	local names = { "A", "B", "C" }
	local function ringIndex(v: number): number
		return assert(table.find(P.RING, v), "column coordinate not on the ring")
	end
	local function label(c: { number })
		return names[ringIndex(c[1])] .. ringIndex(c[2])
	end
	local function near(c: { number }, keep: ((piece: { name: string, r: { number } }) -> boolean)?)
		local best, bd: number?
		for _, q in pieces do
			if not keep or keep(q) then
				local dx = math.max(q.r[1] - c[1], 0, c[1] - q.r[3])
				local dy = math.max(q.r[2] - c[2], 0, c[2] - q.r[4])
				local d = math.sqrt(dx * dx + dy * dy)
				if not bd or d < bd then
					best, bd = q, d
				end
			end
		end
		return best, bd
	end
	for _, c in P.COLS do
		local q, d = near(c)
		if q and d - P.COL_R <= P.CLEAR_PRIMARY then
			columnTo(string.format("column %s <-> %s", label(c), q.name), c, q.r, zChair)
		end
	end
	-- the way north past C2: the wing banquette's first table north of C2 (the north run's first)
	local c2 = { P.RING[3], P.RING[2] }
	local q = near(c2, function(piece)
		return string.find(piece.name, "^table") ~= nil and piece.r[2] > c2[2] and piece.r[3] < c2[1]
	end)
	if q then
		columnTo(string.format("way past C2: column C2 <-> %s", q.name), c2, q.r, zChair)
	end
end

-- Window ledges and service stations
do
	-- the east wing's middle aisles, on its first wing-banquette table and first 2-top (DINING_WING): the banquette
	-- chairs' backs <-> the 2-top's west end; the 2-top's east end <-> the window-ledge stools on the east glass; two
	-- 2-tops' chairs across the aisle between them
	local bq, two, two2
	for _, t in P.DINING_WING do
		local hi, lo = chaired(t)
		if hi ~= lo and not bq then
			bq = t
		elseif t[3] == 2 and not two then
			two = t
		elseif t[3] == 2 and not two2 then
			two2 = t
		end
	end
	if bq and two then
		-- the banquette chair whose stile line crosses the 2-top's top
		local tr = topRect(two)
		local cy
		for k = 0, bq[3] / 2 - 1 do
			local line = bq[2] + firstPlace(bq) + k * P.SEAT_PITCH + stile
			if line > tr[2] and line < tr[4] then
				cy = line
			end
		end
		local back = bq[1] + reach(bq)
		if cy then
			local x = mid(back, tr[1])
			span("wing: banquette chairs <-> 2-top end", { x, cy, zChair }, { x, cy, zTable }, "x", num(tr[1] - back))
		end
		-- the 2-top's east end <-> the stool on the east-glass ledge in line with it
		for i, l in P.DINING_LEDGES do
			if l[5] == P.FACE_W and l[2] < two[2] and l[4] > two[2] then
				local sx = ledgeBox(l)[1][1]
				local sy
				for _, a in P.DINING_LEDGE_STOOLS[i] do
					if a > tr[2] and a < tr[4] then
						sy = a
					end
				end
				if sy then
					local x = mid(tr[3], sx)
					span(
						"wing: 2-top end <-> ledge stools",
						{ x, sy, zTable },
						{ x, sy, zStoolM },
						"x",
						num(sx - tr[3])
					)
				end
			end
		end
		if two2 then
			local y0, y1 = two[2] + reach(two), two2[2] - reach(two2)
			gap(
				"wing: 2-tops' chairs across the aisle",
				two[1] + firstPlace(two) + stile,
				mid(y0, y1),
				zChair,
				"y",
				num(y1 - y0)
			)
		end
	end
	-- each station's clearance on the side the plan measures: the north station's front <-> the row-1 chair in front
	-- of it; the others' ends <-> the booth, the platform or the bench beside them; the wing station's front <->
	-- column C3. Through the station's top just under COUNTER_Z
	for _, s in P.STATIONS do
		local face = s[5]
		local sx, sy = mid(s[1], s[3]), mid(s[2], s[4])
		local label = string.format("station (%g, %g)", s[1], s[2])
		if face == P.FACE_N then
			-- the row-1 chair (DINING_NORTH's lowest row) whose stile line runs through the station's width
			local best: { t: { number }, line: number }?
			for _, t in P.DINING_NORTH do
				for k = 0, t[3] / 2 - 1 do
					local line = t[1] + firstPlace(t) + k * P.SEAT_PITCH + stile
					if
						line > s[1]
						and line < s[3]
						and t[2] > s[4]
						and (
							not best
							or t[2] < best.t[2]
							or (t[2] == best.t[2] and math.abs(line - sx) < math.abs(best.line - sx))
						)
					then
						best = { t = t, line = line }
					end
				end
			end
			if best then
				local yb = best.t[2] - reach(best.t)
				local y = mid(s[4], yb)
				span(
					label .. " front <-> row 1 chairs",
					{ best.line, y, zWork },
					{ best.line, y, zChair },
					"y",
					num(yb - s[4])
				)
			end
		else
			-- along the station's run (its y), the nearest booth, bench or platform past either end, in its width
			local function pastEnd(sign)
				local best: { name: string, g: number, e: number, z: number }?
				local function try(name: string, r: { number }, z: number)
					local endAt = sign > 0 and r[2] or r[4]
					local g = sign * (endAt - (sign > 0 and s[4] or s[2]))
					if r[1] < sx and r[3] > sx and g >= 0 and (not best or g < best.g) then
						best = { name = name, g = g, e = endAt, z = z }
					end
				end
				for _, b in P.DINING_BOOTHS do
					try("booth", boothBox(b), zChair)
				end
				for _, b in P.DINING_BENCHES do
					try("bench", b, zChair)
				end
				if #P.DINING_PLATFORM > 0 then
					try("platform", P.DINING_PLATFORM, zNosing)
				end
				return best
			end
			for _, sign in { 1, -1 } do
				local b = pastEnd(sign)
				if b and b.g <= P.CLEAR_PRIMARY then
					local se = sign > 0 and s[4] or s[2]
					local y = mid(se, b.e)
					if sign > 0 then
						span(label .. " <-> " .. b.name, { sx, y, zWork }, { sx, y, b.z }, "y", num(b.g))
					else
						span(label .. " <-> " .. b.name, { sx, y, b.z }, { sx, y, zWork }, "y", num(b.g))
					end
				end
			end
			-- the front: the wing station's (facing east) <-> column C3, on the station's centre line
			if face == P.FACE_E then
				local c3 = { P.RING[3], P.RING[3] }
				local off = sy - c3[2]
				if math.abs(off) < P.COL_R then
					local cf = c3[1] - math.sqrt(P.COL_R * P.COL_R - off * off)
					local x = mid(s[3], cf)
					span(label .. " front <-> column C3", { x, sy, zWork }, { x, sy, zM }, "x", num(cf - s[3]))
				end
			end
		end
	end
end

-- Portal
do
	local gx, gy = P.TERRACE_X, P.TERRACE_Y[1]
	-- the first terrace grill's west chairs' backs <-> the x 144 glass; plan to the glass
	-- centreline (the walk check's glass solid is wider: a literal in render_plan.py), so the
	-- built value reads less by half the glass (GLASS_T / 2)
	gap(
		"terrace chairs <-> portal glass (centreline)",
		mid(P.INT_X, gx - chairs),
		gy,
		zChair,
		"x",
		num(gx - chairs - P.INT_X)
	)
	-- its east chairs' backs <-> the lawn's west kerb, under the kerb's LAWN_RISE top
	local lawn = P.LAWN_RECT[1]
	gap(
		"terrace chairs <-> lawn kerb",
		mid(gx + chairs, lawn),
		gy,
		P.Z_MAIN + P.LAWN_RISE / 2,
		"x",
		num(lawn - gx - chairs)
	)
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

-- Heights (absolute plan z)
do
	-- the first 6-seat table of north dining's first row (DINING_NORTH), and the aisle north of its row
	local n1
	for _, t in P.DINING_NORTH do
		if t[3] == 6 and (not n1 or t[2] < n1[2] or (t[2] == n1[2] and t[1] < n1[1])) then
			n1 = t
		end
	end
	-- raft over the aisle north of that row, on the table's axis: its slats and glow diffuser are decor, so
	-- the first collidable surface is the top panel's underside (the visible underside, the
	-- slats', is Z_RAFT: 24 above the floor)
	above(
		"raft over the north aisle (top panel)",
		n1[1],
		n1[2] + reach(n1) + P.CLEAR_AISLE / 2,
		zF,
		num(P.Z_RAFT + P.RAFT_T - D.TOP_PANEL_T)
	)
	-- hood over that table, from just above its top, in the hood wall (off
	-- centre by HOOD_R - HOOD_WALL / 2, clear of the cavity): its brass ring (HOOD_RING_T at
	-- the bottom edge, HOOD_Z[1] above the floor) is decor, so the collidable body starts
	-- HOOD_RING_T higher
	above(
		"hood underside (body above its ring)",
		n1[1] + P.HOOD_R - D.HOOD_WALL / 2,
		n1[2],
		zOnTable,
		num(P.Z_MAIN + P.HOOD_Z[1] + P.HOOD_RING_T)
	)
	-- terrace vent over the first terrace grill, up its centre from just above the top: its
	-- brass underside strip (VENT_BRASS at VENT_Z) is decor, so the vent body starts higher
	above(
		"terrace vent underside (body above brass)",
		P.TERRACE_X,
		P.TERRACE_Y[1],
		zOnTable,
		num(P.Z_MAIN + P.VENT_Z + D.VENT_BRASS)
	)
	-- a kitchen work top: down onto the pass from head height
	floor(
		"kitchen work top (pass)",
		mid(P.KITCHEN[1], P.KITCHEN[3]),
		mid(P.KITCHEN_PASS[2], P.KITCHEN_PASS[4]),
		P.Z_MAIN + P.AVATAR_H,
		num(P.Z_MAIN + P.COUNTER_Z)
	)
	-- west channel's water between its first two cubes, from zM
	local chx, chy = mid(P.CHANNELS[1][1], P.CHANNELS[1][3]), mid(P.CHANNEL_CUBE_Y[1], P.CHANNEL_CUBE_Y[2])
	floor("water surface (west channel)", chx, chy, zM, num(P.Z_MAIN - P.CHANNEL_DROP))
	-- the slab under it: a ray down from inside the basin under the water (a ray ignores the
	-- part it starts in) must land on the slab recessed to the basin's bottom; a result at or
	-- below Z_LOWER_CEIL means the slab is missing under the channel
	floor(
		"slab under the west channel's basin",
		chx,
		chy,
		P.Z_MAIN - P.CHANNEL_DROP - D.WATER_T - eps,
		num(P.Z_MAIN - P.CHANNEL_DROP - D.BASIN_D)
	)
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
local function nearest(list: { number }, v: number): number -- the entry of list nearest v
	local best = list[1]
	for _, c in list do
		if math.abs(c - v) < math.abs(best - v) then
			best = c
		end
	end
	return best
end
local function within(v: number, a: number, b: number): boolean -- v strictly between a and b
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
	gap(
		"glass bar aisle: back-bar <-> counter",
		mid(bc[1], bc[3]),
		mid(P.BACK_BAR[4], bc[2]),
		zLWork,
		"y",
		num((P.BAR_FRONT - P.BAR_DEPTH) - (P.LOWER_WALL[2] + P.BACK_BAR_D))
	)
	-- door line <-> the stools' north edges: the first stool's seat (it stands in the door, where
	-- there is no glass) and the north glass west of the door (clear of its mullions; the parked
	-- door panels stand east of the door)
	local yS = P.BAR_FRONT + P.BAR_STOOL_SET + P.STOOL_HALF
	local y = mid(yS, bg[4])
	span(
		"glass bar door line <-> stools",
		{ P.BAR_STOOLS[1], y, zStool },
		{ mid(bg[1], P.BAR_DOOR[1]), y, zStool },
		"y",
		num(bg[4] - yS)
	)
end

-- UMBRA bar and ECLIPSE service bar: the aisle behind each counter, between its back and the
-- back-bar cabinet's front
do
	local ub, uk = P.UMBRA_BAR, P.UMBRA_BACK
	gap(
		"UMBRA bar aisle: counter <-> back-bar",
		mid(ub[1], ub[3]),
		mid(ub[4], uk[2]),
		zLWork,
		"y",
		num((P.PARTITION_Y - P.BACK_BAR_D) - (P.UMBRA_FRONT + P.BAR_DEPTH))
	)
	local sb, sk = P.SERVICE_BAR, P.SERVICE_BACK
	gap(
		"service bar aisle: back-bar <-> counter",
		mid(sk[3], sb[1]),
		mid(sb[2], sb[4]),
		zLWork,
		"x",
		num((P.SERVICE_FRONT - P.BAR_DEPTH) - (P.INT_X + P.INT_WALL + P.BACK_BAR_D))
	)
end

-- Communal counter: its two CLEAR_PRIMARY lanes, through a stool's seat, on the stool nearest
-- the wall between north rooms 2 and 3, where the room fronts are solid (between the screen
-- openings) and so is the core's north face (between its two doors); plan: the registered lanes
do
	local c = P.COMMUNAL
	local set = P.COMMUNAL_STOOL_SET + P.STOOL_HALF -- counter edge to a stool row's outer edge
	local x = nearest(P.COMMUNAL_STOOLS, P.NORTH_ROOMS[2][2])
	assert(
		not within(x, P.SVC_DOOR_LOWER[1], P.SVC_DOOR_LOWER[2])
			and not within(x, P.FIRE_DOOR_LOWER[1], P.FIRE_DOOR_LOWER[2]),
		"communal probe stool faces a core door"
	)
	for _, r in P.NORTH_ROOMS do
		assert(
			not within(x, r[1] + P.ROOM_OPEN_INSET, r[2] - P.ROOM_OPEN_INSET),
			"communal probe stool faces a room's screen opening"
		)
	end
	local yS, yN = c[2] - set, c[4] + set
	gap("communal south lane: core <-> stools", x, mid(core[4], yS), zLow, "y", num(yS - core[4]))
	gap("communal north lane: stools <-> room fronts", x, mid(yN, P.NORTH_ROOM_Y), zLow, "y", num(P.NORTH_ROOM_Y - yN))
end

-- Private rooms: each walk-in gap, in the front wall's centre plane; the rays end on the fixed
-- screens' end stiles (or on the opening's jamb where the gap meets it). The parked leaf stands
-- on the room side, off this plane
do
	local rw = P.ROOM_WALL
	for i, g in P.NORTH_SCREEN_DOORS do
		gap(
			string.format("north room %d screen door", i),
			mid(g[1], g[2]),
			P.NORTH_ROOM_Y + rw / 2,
			zL,
			"x",
			P.SCREEN_DOOR
		)
	end
	for i, g in P.WEST_SCREEN_DOORS do
		if i ~= P.WEST_RESTROOM_ROOM + 1 then -- the restroom room has no screen front (Plan's index is 0-based)
			gap(
				string.format("west room %d screen door", i),
				P.WEST_ROOM_X - rw / 2,
				mid(g[1], g[2]),
				zL,
				"y",
				P.SCREEN_DOOR
			)
		end
	end
end

-- Bar lounge (brief 20): the horseshoe booths' backs (LOUNGE_BOOTH_R out from a booth's centre round its
-- LOUNGE_BOOTH_WRAP; its opening, centred on its LOUNGE_BOOTH_OPEN, shows the table, LOUNGE_BOOTH_TABLE_R) along each
-- column of booths (one x) between neighbours, and the booth north of column B2 to the cruciform's north end. The
-- banquette is built in facets inside its arcs, so a probe off a facet corner reads a little more than the plan
do
	local G, O = P.LOUNGE_GROUPS, P.LOUNGE_BOOTH_OPEN
	-- a booth's reach from its centre toward plan direction a (degrees): its back's, or its table's in the opening
	local function boothReach(i: number, a: number)
		local into = (a - O[i] + 180) % 360 - 180 -- a from the opening's middle, -180 to 180
		return math.abs(into) < (360 - P.LOUNGE_BOOTH_WRAP) / 2 and P.LOUNGE_BOOTH_TABLE_R or P.LOUNGE_BOOTH_R
	end
	local neighbours = 0
	for i, g in G do
		-- the nearest booth north of g on its column
		local j = nil
		for k, q in G do
			if q[1] == g[1] and q[2] > g[2] and (not j or q[2] < G[j][2]) then
				j = k
			end
		end
		if j then
			local q = G[j]
			local y0, y1 = g[2] + boothReach(i, 90), q[2] - boothReach(j, 270)
			gap(
				string.format("bar lounge aisle: booths %d <-> %d north-south", i, j),
				g[1],
				mid(y0, y1),
				zLow,
				"y",
				num(y1 - y0)
			)
			neighbours += 1
		end
	end
	assert(neighbours > 0, "no two bar-lounge booths share a column")
	-- the booth north of column B2 (on its north arm's line) <-> the cruciform's north end
	local b2
	for i, q in G do
		if q[2] > P.CROSS[2] and math.abs(q[1] - P.CROSS[1]) < P.CROSS_ARM / 2 then
			b2 = i
		end
	end
	assert(b2, "no bar-lounge booth north of column B2")
	local crossN = P.CROSS[2] + P.CROSS_SPAN / 2
	local yb = G[b2][2] - boothReach(b2, 270)
	gap("bar lounge booth <-> column B2", G[b2][1], mid(crossN, yb), zLow, "y", num(yb - crossN))
end

-- ECLIPSE (the VIP rail <-> the pit rail, 6.8 on plan, is the "VIP rail <-> pit rail" line above)
do
	local dj = P.DJ_PLATFORM
	-- pit rim <-> DJ plinth on the club axis: the rim has no rail on the DJ side, so the west
	-- ray runs inside the floor finish (a ray ignores the part it starts in) to the rim riser's
	-- face; the east ray runs under the plinth's top
	local x = mid(dance[3], dj[1])
	span(
		"ECLIPSE pit rim <-> DJ plinth",
		{ x, P.CLUB_AXIS_Y, P.Z_LOWER - D.FINISH_T / 2 },
		{ x, P.CLUB_AXIS_Y, P.Z_LOWER + P.DJ_PLINTH / 2 },
		"x",
		num(dj[1] - dance[3])
	)
	-- the east VIP booth's east arm (its back) <-> the east rail, which runs outside the ledge's
	-- edge; plan 0 (no slot). The rail's glass stands on the rail strip's centreline, so the built
	-- value reads more by VIP_RAIL_T / 2 - GLASS_T / 2
	local bx = P.VIP_BOOTH_X[#P.VIP_BOOTH_X] + P.BOOTH
	gap(
		"VIP booth east arm <-> ledge edge (rail)",
		mid(vip[3], vip[3] + P.VIP_RAIL_T / 2),
		P.VIP_BOOTH_Y + P.BOOTH / 2,
		zL,
		"x",
		num(vip[3] - bx)
	)
	-- service-bar stools' east edge <-> the pit's west rim rail, through the first stool's seat;
	-- plan to the rim; the rail stands SHOE_D / 2 inside it, so the built value reads more by
	-- SHOE_D / 2 - GLASS_T / 2
	local sx = P.SERVICE_FRONT + P.BAR_STOOL_SET + P.STOOL_HALF
	gap("ECLIPSE service stools <-> pit rail", mid(sx, dance[1]), P.SERVICE_STOOLS[1], zStool, "x", num(dance[1] - sx))
	-- the flush door's clear width with its leaf parked: its south jamb (in the wall) <-> the
	-- parked leaf's end at the hinge (on the HWA side)
	span(
		"ECLIPSE flush door: jamb <-> parked leaf",
		{ P.INT_X + P.INT_WALL / 2, P.CLUB_AXIS_Y, zL },
		{ P.INT_X - D.LEAF_T / 2, P.CLUB_AXIS_Y, zL },
		"y",
		P.CLUB_DOOR[2] - P.CLUB_DOOR[1]
	)
end

-- UMBRA
do
	local ud, ul, sd, sl = P.UMBRA_DOOR, P.UMBRA_DOOR_LEAF, P.SPEAK_DOOR, P.SPEAK_DOOR_LEAF
	-- each bookcase door's clear width with its leaf parked: the far jamb (in the wall) <-> the
	-- parked leaf's end at the hinge (inside UMBRA, over its plan footprint; built INT_WALL or
	-- PARTITION_T less LEAF_T deep, so the ray runs through the footprint's middle)
	local uy, ux = mid(ud[1], ud[2]), mid(ul[1], ul[3])
	span(
		"UMBRA bookcase (bar lounge): jamb <-> leaf",
		{ P.INT_X + P.INT_WALL / 2, uy, zL },
		{ ux, uy, zL },
		"y",
		ud[2] - ud[1]
	)
	local sx = mid(sd[1], sd[2])
	span(
		"UMBRA bookcase (ECLIPSE): jamb <-> leaf",
		{ sx, P.PARTITION_Y + P.PARTITION_T / 2, zL },
		{ sx, mid(sl[2], sl[4]), zL },
		"x",
		sd[2] - sd[1]
	)
	-- the inside target's lane: the piano case's north edge (ray from the target point; the piano
	-- stands between the target and the tinted facade) <-> the parked bar-lounge leaf's south end
	-- (ray on the leaf's line); the second ray alone is the target's margin to the leaf
	local t = targetPoint("UMBRA hidden door (inside)")
	span(
		"UMBRA inside target: piano <-> leaf",
		{ t[1], t[2], zL },
		{ ux, t[2], zL },
		"y",
		num(ul[2] - (P.UMBRA_PIANO[2] + P.UMBRA_PIANO_L / 2))
	)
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
	above(
		"UMBRA chandelier bottom over a cluster",
		c1[1] + D.CHANDELIER_INNER_R,
		c1[2],
		P.Z_LOWER + P.LOUNGE_TABLE_H + eps,
		num(P.Z_LOWER + D.CHANDELIER_Z)
	)
	-- the bulkhead over the spine, between the bar-lounge leaf and the partition's bulkhead band
	above(
		"UMBRA bulkhead underside",
		sp[1] + D.UMBRA_SOFFIT_W / 2,
		mid(ul[4], P.PARTITION_Y - D.UMBRA_SOFFIT_W),
		zL,
		num(P.Z_LOWER_CEIL - D.UMBRA_SOFFIT_DROP)
	)
end

-- Lower floor heights (absolute plan z)
do
	local bc, c = P.BAR_COUNTER, P.COMMUNAL
	local zHead = P.Z_LOWER + P.AVATAR_H
	floor("glass bar counter top", mid(bc[1], bc[3]), mid(bc[2], bc[4]), zHead, num(P.Z_LOWER + P.COUNTER_Z))
	floor("glass bar stool seat", P.BAR_STOOLS[1], P.BAR_FRONT + P.BAR_STOOL_SET, zHead, num(P.Z_LOWER + P.BAR_SEAT_Z))
	-- the communal top between its south edge and the trench, clear of the trench's rim and slots
	floor(
		"communal counter top",
		mid(c[1], c[3]),
		mid(c[2], mid(c[2], c[4]) - P.TRENCH_W / 2),
		zHead,
		num(P.Z_LOWER + P.TABLE_TOP_Z + P.TABLE_TOP_T)
	)
	-- north room 1's hood as built (raised; the seating response drops it in Play only), from just
	-- above the table's top in the hood wall, as on the main floor: its brass ring is decor, so the
	-- collidable body starts HOOD_RING_T above HOOD_Z[1]
	local r = P.NORTH_ROOMS[1]
	above(
		"room hood underside (body above ring)",
		r[3] + P.HOOD_R_SMALL - D.HOOD_WALL / 2,
		P.NORTH_ROOM_TABLE_Y,
		zLOnTable,
		num(P.Z_LOWER + P.HOOD_Z[1] + P.HOOD_RING_T)
	)
	-- up from the pit floor at its centre, on the club axis: inside the halo's inner ring and the
	-- corona, under neither, so the ray reads the ceiling
	above(
		"ceiling over the pit (centre)",
		mid(dance[1], dance[3]),
		P.CLUB_AXIS_Y,
		P.Z_LOWER - P.PIT_DEPTH + eps,
		num(P.Z_LOWER_CEIL)
	)
	-- the first VIP booth's back-arm cushion, mid-depth in front of the back
	floor(
		"VIP booth seat (back arm)",
		P.VIP_BOOTH_X[1] + P.BOOTH / 2,
		P.VIP_BOOTH_Y + (D.BACK_T + P.BOOTH_ARM) / 2,
		P.Z_LOWER + P.VIP_RISE + P.AVATAR_H,
		num(P.Z_LOWER + P.VIP_RISE + P.SEAT_Z)
	)
end
return table.concat(out, "\n")
