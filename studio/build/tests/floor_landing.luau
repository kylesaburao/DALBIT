--!strict
-- Offline test of the lift floors' landings (studio/build/FloorLanding.luau): a floor's landing from Kit-shaped data
-- (frames passed as values, never Kit's), its height, and a ride's carry. At today's frames (the Building and the site
-- both the identity) a ride is a straight rise and every number is the plate's own; with the move's turned, raised
-- Building and the G hall's frame in GUST's ground hall, a rider standing at the G spawn's plate point (68, 138) facing
-- the core door lands on 151 at the same plate point and plate yaw on the turned Building, 30 degrees turned in the
-- world, and a staff landing faces into the lobby through each floor's frame. Run from the repo root:
--   luau studio/build/tests/floor_landing.luau
-- Prints one line per check and "ALL PASS"; errors on a failure.
local BuildingFrame = require("../BuildingFrame")
local FloorLanding = require("../FloorLanding")

type Frame = BuildingFrame.Frame

local IDENTITY: Frame = table.freeze({ plateX = 0, plateY = 0, siteX = 0, siteY = 0, yaw = 0, y0 = 0 })
-- the move's Building (the common brief's turned, raised frame) and the G hall's (Kit.GroundHall's numbers)
local MOVE: Frame =
	table.freeze({ plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -30.928, y0 = 12 })
local HALL: Frame =
	table.freeze({ plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -60.928, y0 = -1999.8 })
local STREET_Z = -1999.8 -- G's level on the site (ContextPlan.GROUND_Z plus a floor finish), as Kit.Lifts.Floors.G.z
local MAIN_Z = 20 -- 151's plan z (Plan.Z_MAIN)
local SPAWN = { 68, 138 } -- Plan.LOBBY_SPAWN
local SPAWN_YAW = 180 -- Plan.LOBBY_SPAWN_YAW: plate -y, the core door
local TELEPORT = { x = 61.9, y = 134, toward = 1 }
local TOL = 1e-9
local DESIGN_TOL = 1e-3 -- the design notes' world numbers are rounded to 0.001

local passed = 0
local function check(ok: boolean, what: string)
	if not ok then
		error("FAIL " .. what, 2)
	end
	print("ok    " .. what)
	passed += 1
end
local function near(a: number, b: number): boolean
	return math.abs(a - b) <= TOL
end
-- two yaws the same turn, whatever their wrap
local function sameYaw(a: number, b: number): boolean
	local d = (a - b) % 360
	return d <= TOL or 360 - d <= TOL
end

-- Kit-shaped data: G on the hall or the site by `gust`, 151 on `building`
local function kitOf(building: Frame, gust: boolean): FloorLanding.KitData
	return {
		Lifts = {
			Floors = {
				G = if gust then { frame = "GroundHall", level = 0 } else { frame = "Site", level = STREET_Z },
				["151"] = { frame = "Building", level = MAIN_Z },
			},
		},
		Frames = { Building = building, GroundHall = HALL, Site = IDENTITY },
		Site = IDENTITY,
	}
end

-- ---------------------------------------------------------------- today: the identity frames
do
	local kit = kitOf(IDENTITY, false)
	local g, main = FloorLanding.of(kit, "G"), FloorLanding.of(kit, "151")
	check(g.z == STREET_Z and main.z == MAIN_Z, "today: each landing's level is its floor's z")
	check(FloorLanding.height(g) == STREET_Z and FloorLanding.height(main) == MAIN_Z, "today: heights are the z")
	check(FloorLanding.sameTurn(g, main), "today: G to 151 is a straight rise")
	local x, y, z, yaw = FloorLanding.carry(g, main, SPAWN[1], STREET_Z + 3, -SPAWN[2], SPAWN_YAW)
	check(
		x == SPAWN[1] and y == MAIN_Z + 3 and z == -SPAWN[2] and yaw == SPAWN_YAW,
		"today: a ride keeps x, z and the yaw exactly and rises by the levels' difference"
	)
	local s = FloorLanding.site(kit, 5)
	check(s.frame == IDENTITY and s.z == 5, "a tower floor stands on the site at its level")
	local ok = pcall(FloorLanding.of, kit, "181")
	check(not ok, "a floor Kit does not have is an error")
end

-- ---------------------------------------------------------------- the move: G in GUST's hall, the Building turned
do
	local kit = kitOf(MOVE, true)
	local g, main = FloorLanding.of(kit, "G"), FloorLanding.of(kit, "151")
	check(g.frame == HALL and g.z == 0, "gust: G stands on the hall's frame at its plate z 0")
	check(near(FloorLanding.height(g), HALL.y0) and near(FloorLanding.height(main), MOVE.y0 + MAIN_Z), "gust: heights")
	check(not FloorLanding.sameTurn(g, main), "gust: G to 151 turns")
	-- the rider at the G spawn, root 3 over the floor, facing the door
	local wx, wy, wz = BuildingFrame.plateToWorld(HALL, SPAWN[1], SPAWN[2], 3)
	check(
		math.abs(wx - 1463.612) < DESIGN_TOL and near(wy, HALL.y0 + 3) and math.abs(wz + 233.435) < DESIGN_TOL,
		"gust: the G spawn's world point (1463.612, street, -233.435)"
	)
	local yawG = SPAWN_YAW + HALL.yaw
	check(math.abs(yawG - 119.072) < DESIGN_TOL, "gust: the G spawn faces world yaw 119.072, the core door")
	local x, y, z, yaw = FloorLanding.carry(g, main, wx, wy, wz, yawG)
	local px, py, pz = BuildingFrame.worldToPlate(MOVE, x, y, z)
	check(near(px, SPAWN[1]) and near(py, SPAWN[2]), "gust: the rider lands at the same plate point on 151")
	check(near(pz, MAIN_Z + 3), "gust: the rider stands as high over 151's floor as over G's")
	local ex, ey, ez = BuildingFrame.plateToWorld(MOVE, SPAWN[1], SPAWN[2], MAIN_Z + 3)
	check(near(x, ex) and near(y, ey) and near(z, ez), "gust: the world point is 151's plate point on the Building")
	check(sameYaw(yaw, SPAWN_YAW + MOVE.yaw), "gust: the rider keeps its plate yaw on the Building")
	check(sameYaw(yaw - yawG, MOVE.yaw - HALL.yaw), "gust: the rider turns by the frames' difference")
	check(near(MOVE.yaw - HALL.yaw, 30), "gust: the Building stands 30 degrees off the G hall")
	-- and back down: a round trip returns the rider where it started
	local bx, by, bz, byaw = FloorLanding.carry(main, g, x, y, z, yaw)
	check(near(bx, wx) and near(by, wy) and near(bz, wz) and sameYaw(byaw, yawG), "gust: 151 to G undoes the ride")
end

-- ---------------------------------------------------------------- the staff landing through each floor's frame
-- (FloorLanding.teleport builds Vector3s, so its numbers are checked here through the conversions it calls)
do
	local g = FloorLanding.of(kitOf(MOVE, true), "G")
	local dx, _, dz = BuildingFrame.plateVectorToWorld(g.frame, TELEPORT.toward, 0, 0)
	local hx, _, hz = BuildingFrame.plateVectorToWorld(HALL, 0, -1, 0) -- the hall's door way, plate -y
	check(near(dx * hz - dz * hx, -1) or near(dx * hz - dz * hx, 1), "gust: the landing faces across the lobby")
	local ix, _, iz = BuildingFrame.plateVectorToWorld(IDENTITY, TELEPORT.toward, 0, 0)
	check(ix == TELEPORT.toward and iz == 0, "today: the landing faces plan +x, world +X")
end

print("ALL PASS (" .. passed .. " checks)")
