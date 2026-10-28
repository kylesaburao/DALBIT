-- Built-clearance gate (run with execute_luau, datamodel "Edit"). Measures key widths in
-- the built geometry of Workspace.Dalbit.Building by casting rays both ways from a probe
-- point and adding the two distances; rays only hit collidable parts, so walk-through
-- hidden doors count as open. Probes and the plan values they are compared with are
-- derived from Plan. Each line: label, built, plan, the two parts hit.
local Plan = require(game.ServerStorage.DalbitBuild.Plan:Clone())
local REACH = 2 * Plan.PLATE -- ray length: longer than any span in the plate
local params = RaycastParams.new()
params.FilterDescendantsInstances = { workspace.Dalbit.Building }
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
local out = {}
local function gap(label, x, y, z, axis, plan)
	local o, d = W(x, y, z), dirs[axis]
	local a, an = hit(o, d)
	local b, bn = hit(o, -d)
	table.insert(out, string.format("%-44s %7.2f  plan %-6s [%s | %s]", label, a + b, tostring(plan), bn, an))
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
return table.concat(out, "\n")
