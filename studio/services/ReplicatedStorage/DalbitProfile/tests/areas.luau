-- Offline tests for the profile's areas (phase 6c1): the pure module
-- studio/services/ReplicatedStorage/DalbitProfile/ProfileAreas.luau on the real plans (Plan, ContextPlan,
-- SeoulShowPlan), SKY GATE's park page's stand-in (studio/context/tests/skygatepark_fixture.luau, its frame turned) and
-- Kit's world mapping, Kit.clubPlate and Kit.umbraPlate (and Kit.umbraBox, MusicRooms' rect), at the identity building
-- frame (the test's own), on Kit.Building as it is, and at a turned, raised one passed as a value: there the Building's
-- areas turn and rise with it and the site's and the park's stay. Plan.luau and Kit.luau are passed in as source
-- text and loaded in a shim environment (as tests/profile.luau's). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitProfile/tests/areas.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. Each point is
-- worked by hand in plan coordinates (x east, y north, z above the lower floor) from the plan values named beside it,
-- one inside and one just outside each area; world = (x, z, -y).
local ProfileAreas = require("../ProfileAreas")
local BuildingFrame = require("../../DalbitShared/BuildingFrame")
local ContextPlan = require("../../../../context/ContextPlan")
local Park = require("../../../../context/tests/skygatepark_fixture")
local SeoulShowPlan = require("../../DalbitShared/SeoulShowPlan")

local planSrc, kitSrc = ...
assert(planSrc and kitSrc, "pass Plan.luau and Kit.luau source (see the header)")

-- ---------------------------------------------------------------- Kit, offline
local function enumProxy(path)
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
	})
end
local VectorMeta = {}
local function vector(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, VectorMeta)
end
VectorMeta.__index = {
	Min = function(a, b)
		return vector(math.min(a.X, b.X), math.min(a.Y, b.Y), math.min(a.Z, b.Z))
	end,
	Max = function(a, b)
		return vector(math.max(a.X, b.X), math.max(a.Y, b.Y), math.max(a.Z, b.Z))
	end,
}
local function rect(x0, y0, x1, y1)
	return { Min = { X = x0, Y = y0 }, Max = { X = x1, Y = y1 } }
end
local modules = {}
local function load(src, name)
	local env = setmetatable({
		script = { Parent = { Plan = "Plan" } },
		require = function(m)
			return assert(modules[m], "no module " .. tostring(m))
		end,
		Color3 = {
			fromRGB = function(r, g, b)
				return { R = r / 255, G = g / 255, B = b / 255 }
			end,
			new = function(r, g, b)
				return { R = r, G = g, B = b }
			end,
		},
		Enum = enumProxy("Enum"),
		Vector3 = { new = vector },
		Rect = { new = rect },
	}, { __index = _G })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end
modules.Plan = load(planSrc, "Plan")
local Plan = modules.Plan
local Kit = load(kitSrc, "Kit")

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local umbraMin, umbraMax = Kit.umbraBox()
local function boxesOn(frame)
	local clubLo, clubHi = Kit.clubPlate()
	local umbraLo, umbraHi = Kit.umbraPlate()
	return ProfileAreas.boxes({
		frame = frame,
		world = Kit.world,
		club = { min = clubLo, max = clubHi },
		umbra = { min = umbraLo, max = umbraHi },
		Plan = Plan,
		ContextPlan = ContextPlan,
		SeoulShowPlan = SeoulShowPlan,
		park = Park,
	})
end
-- the identity frame (every field 0: no turn, no offset), the test's own: BuildingFrame names no identity value
local IDENTITY = table.freeze({ plateX = 0, plateY = 0, siteX = 0, siteY = 0, yaw = 0, y0 = 0 })
local boxes = boxesOn(IDENTITY)

-- the area at plan (x, y, z) on the identity frame (world = (x, z, -y))
local function at(x, y, z)
	return ProfileAreas.areaOf({ X = x, Y = z, Z = -y }, boxes)
end
local function is(area, x, y, z, what)
	eq(at(x, y, z), area, what .. string.format(" (plan %g, %g, %g)", x, y, z))
end

-- ---------------------------------------------------------------- the plan values the points stand on
test("the plan values the points are worked from", function()
	-- INT_X 144, INT_WALL 2 (the club's and UMBRA's west face x 146), PORTAL_X1 200, PLATE 240, PARTITION_Y 80,
	-- PARTITION_T 2 (UMBRA to y 82), Z_LOWER 0, PIT_DEPTH 2, Z_LOWER_CEIL 16, Z_MAIN 20, Z_DECK_TOP 80, Z_DECK_BOT -12;
	-- ContextPlan GROUND_Z -2000, FALL_Z GROUND_Z - FALL_MARGIN
	eq(Plan.INT_X + Plan.INT_WALL, 146, "west face")
	eq(Plan.PORTAL_X1, 200, "portal's east line")
	eq(Plan.PLATE, 240, "plate")
	eq(Plan.PARTITION_Y + Plan.PARTITION_T, 82, "partition's north face")
	eq(Plan.Z_LOWER - Plan.PIT_DEPTH, -2, "pit floor")
	eq(Plan.Z_LOWER_CEIL, 16, "lower ceiling")
	eq(Plan.Z_MAIN, 20, "main floor")
	eq(Plan.Z_DECK_TOP, 80, "deck top")
	eq(Plan.Z_DECK_BOT, -12, "deck bottom")
	eq(ContextPlan.GROUND_Z, -2000, "street")
	eq(ContextPlan.FALL_Z, ContextPlan.GROUND_Z - ContextPlan.FALL_MARGIN, "fall height")
	-- the bookcase door in the bar-lounge wall at y 27..33 and the partition's doorway at x 150..156
	eq(table.concat(Plan.UMBRA_DOOR, ","), "27,33", "bookcase door")
	eq(table.concat(Plan.SPEAK_DOOR, ","), "150,156", "partition doorway")
end)

-- ---------------------------------------------------------------- the stadium
test("Stadium: the plan's venue zone, the street just past it", function()
	local zone, ground = SeoulShowPlan.Production.Spots.Zone, SeoulShowPlan.Root.z
	local x, y = (zone.Min.x + zone.Max.x) / 2, (zone.Min.y + zone.Max.y) / 2
	is("Stadium", x, y, ground + zone.Min.z + 1, "the bowl's floor")
	is("Stadium", x, y, ground + zone.Max.z, "the zone's top, ends included")
	is("Stadium", zone.Min.x, zone.Min.y, ground + 1, "a corner")
	is("Street", zone.Max.x + 1, y, ground + 1, "east of it")
	is("Street", zone.Min.x - 1, y, ground + 1, "west of it")
	is("Street", x, zone.Max.y + 1, ground + 1, "north of it")
	is("Street", x, zone.Min.y - 1, ground + 1, "south of it")
	is("Street", x, y, ground + zone.Min.z - 1, "below it")
	is("Street", x, y, ground + zone.Max.z + 1, "above it")
end)

-- ---------------------------------------------------------------- Kit.umbraBox
test("Kit.umbraBox: MusicRooms' UMBRA rect unchanged", function()
	eq(umbraMin.X, 146, "min x")
	eq(umbraMax.X, 240, "max x")
	eq(umbraMin.Y, 0, "floor")
	eq(umbraMax.Y, 16, "lower ceiling")
	eq(umbraMin.Z, -82, "north face (world -y)")
	eq(umbraMax.Z, 0, "south edge")
	-- the rect MusicRooms read before (Kit.worldRect of the same footprint) against the one it reads now
	local before = Kit.worldRect(Plan.INT_X + Plan.INT_WALL, 0, Plan.PLATE, Plan.PARTITION_Y + Plan.PARTITION_T)
	local now = rect(umbraMin.X, umbraMin.Z, umbraMax.X, umbraMax.Z)
	for _, k in { "Min", "Max" } do
		eq(now[k].X, before[k].X, k .. ".X")
		eq(now[k].Y, before[k].Y, k .. ".Y")
	end
	-- the four numbers (the south edge is -0 both ways, world -y of plan y 0, equal to 0)
	local four = { now.Min.X, now.Min.Y, now.Max.X, now.Max.Y }
	for i, v in { 146, -82, 240, 0 } do
		eq(four[i], v, "rect number " .. i)
	end
end)

-- ---------------------------------------------------------------- each area: one point in, one just out
test("Eclipse: the club box, the dance pit included", function()
	is("Eclipse", 190, 150, 3, "the dance floor")
	is("Eclipse", 190, 150, -1.5, "in the pit")
	is("HwaLower", 145.5, 150, 3, "inside the club's west wall: the lower floor's rest")
end)

test("Umbra: the bookcase threshold and the partition doorway", function()
	is("Umbra", 190, 40, 3, "the bar room")
	is("Umbra", 146.5, 30, 3, "just inside the bookcase door")
	is("HwaLower", 145.5, 30, 3, "in the bookcase door's wall, on the HWA side of UMBRA's face")
	is("Umbra", 153, 81, 3, "in the partition's doorway")
	is("Eclipse", 153, 82.5, 3, "just past the doorway: ECLIPSE")
	is("HwaLower", 190, 40, 16.5, "over UMBRA's ceiling, under the main floor")
end)

test("Terrace: the wind portal on the main floor", function()
	is("Terrace", 170, 120, 23, "the portal")
	is("HwaMain", 143.5, 120, 23, "just west of the portal")
	is("HwaMain", 200.5, 120, 23, "just east: the east wing")
	is("Eclipse", 170, 120, 3, "under the portal: ECLIPSE")
end)

test("HwaMain: the main floor plate and its volume", function()
	is("HwaMain", 60, 120, 23, "the hall")
	is("HwaMain", 60, 120, 79.5, "under the deck top")
	is(nil, 60, 240.5, 23, "off the plate's north edge")
end)

test("HwaLower: the lower floor outside ECLIPSE and UMBRA", function()
	is("HwaLower", 60, 120, 3, "the lower dining")
	is("HwaLower", 60, 120, 19.5, "just under the main floor")
	is("HwaMain", 60, 120, 20.5, "just over it: the main floor")
	is(nil, 60, 120, -2.5, "under the pit's floor, in the deck")
end)

-- SKY GATE's park: the page's BOX on its turned FRAME. The area at park-local (x, y, z), through the page's frame
local function parkAt(frameBoxes, x, y, z)
	local wx, wy, wz = BuildingFrame.plateToWorld(Park.FRAME, x, y, z)
	return ProfileAreas.areaOf({ X = wx, Y = wy, Z = wz }, frameBoxes)
end

-- Catches a park box tested in world axes: a point just past the turned box's corner, still inside the world-axis
-- bounds of the box's turned corners (where a world-axis box would hold it), reads Street; one just inside reads
-- SkyGarden.
test("SkyGarden: SKY GATE's park, on its turned frame", function()
	local b = Park.BOX
	local d = 0.5
	eq(parkAt(boxes, b.x1 - d, b.y1 - d, b.z0 + d), "SkyGarden", "just inside the corner")
	eq(parkAt(boxes, (b.x0 + b.x1) / 2, (b.y0 + b.y1) / 2, b.z1 - d), "SkyGarden", "under the box's top")
	-- the world-axis bounds of the box's four turned corners
	local loX, hiX, loZ, hiZ = math.huge, -math.huge, math.huge, -math.huge
	for _, c in { { b.x0, b.y0 }, { b.x1, b.y0 }, { b.x0, b.y1 }, { b.x1, b.y1 } } do
		local wx, _, wz = BuildingFrame.plateToWorld(Park.FRAME, c[1], c[2], b.z0)
		loX, hiX, loZ, hiZ = math.min(loX, wx), math.max(hiX, wx), math.min(loZ, wz), math.max(hiZ, wz)
	end
	-- just past the corner along the box's x edge, which the turn leaves inside the world-axis bounds
	local found = false
	for _, c in { { b.x1 + d, b.y1 - d }, { b.x1 + d, b.y0 + d }, { b.x0 - d, b.y1 - d }, { b.x0 - d, b.y0 + d } } do
		local wx, _, wz = BuildingFrame.plateToWorld(Park.FRAME, c[1], c[2], b.z0 + d)
		if wx > loX and wx < hiX and wz > loZ and wz < hiZ then
			found = true
			eq(parkAt(boxes, c[1], c[2], b.z0 + d), "Street", "just past a corner, inside the world-axis bounds")
		end
	end
	eq(found, true, "a point past a corner inside the world-axis bounds (the fixture's turn)")
	eq(parkAt(boxes, 0, 0, b.z0 - d), "Street", "under the box")
end)

test("Street: the ground district under the deck", function()
	is("Street", 300, -400, -1997, "on the street")
	is("Street", -900, 1200, -1990, "far across the district")
	is("Street", 300, -400, ContextPlan.FALL_Z + 1, "just over the fall height")
	is(nil, 300, -400, ContextPlan.FALL_Z - 1, "under the fall height")
	is(nil, 120, 120, -11.5, "in Moonlight's deck")
end)

-- ---------------------------------------------------------------- a turned, raised building frame
-- the test's own turned, raised frame, kept apart from Kit so the turn is tested whatever Kit.Building holds
local TURNED = table.freeze({ plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -30.928, y0 = 12 })
local turned = boxesOn(TURNED)
-- the area at the Building's plan (x, y, z) on frame, its boxes made on it
local function onFrame(frame, frameBoxes, x, y, z)
	local wx, wy, wz = BuildingFrame.plateToWorld(frame, x, y, z)
	return ProfileAreas.areaOf({ X = wx, Y = wy, Z = wz }, frameBoxes)
end

-- each Building area holds its own plan points through frame (what names it)
local function holdsOwn(frame, frameBoxes, what)
	local function on(x, y, z)
		return onFrame(frame, frameBoxes, x, y, z)
	end
	eq(on(190, 150, 3), "Eclipse", what .. ": the dance floor")
	eq(on(190, 150, -1.5), "Eclipse", what .. ": in the pit")
	eq(on(190, 40, 3), "Umbra", what .. ": the bar room")
	eq(on(146.5, 30, 3), "Umbra", what .. ": just inside the bookcase door")
	eq(on(170, 120, 23), "Terrace", what .. ": the portal")
	eq(on(60, 120, 23), "HwaMain", what .. ": the hall")
	eq(on(60, 120, 79.5), "HwaMain", what .. ": under the deck top")
	eq(on(60, 120, 3), "HwaLower", what .. ": the lower dining")
	eq(on(145.5, 150, 3), "HwaLower", what .. ": inside the club's west wall")
	eq(on(60, 240.5, 23), nil, what .. ": off the plate's north edge")
	eq(on(120, 120, -11.5), nil, what .. ": in Moonlight's deck (raised with the frame)")
end

test("Kit as it is: each Building area holds its own plan points through Kit.Building", function()
	holdsOwn(Kit.Building, boxesOn(Kit.Building), "Kit.Building")
end)

test("turned and raised: each Building area holds its own plan points through the frame", function()
	holdsOwn(TURNED, turned, "turned")
end)

test("turned and raised: the hall's world point at the identity is no longer the hall", function()
	-- plan (60, 120, 23)'s identity world point lies far from the moved plate: off every Building area
	eq(ProfileAreas.areaOf({ X = 60, Y = 23, Z = -120 }, turned), nil, "the old place")
end)

test("turned and raised: the site's areas stay where they are, the street's top on the frame's deck bottom", function()
	local zone, ground = SeoulShowPlan.Production.Spots.Zone, SeoulShowPlan.Root.z
	local x, y = (zone.Min.x + zone.Max.x) / 2, (zone.Min.y + zone.Max.y) / 2
	eq(ProfileAreas.areaOf({ X = x, Y = ground + zone.Min.z + 1, Z = -y }, turned), "Stadium", "the bowl")
	eq(ProfileAreas.areaOf({ X = 300, Y = -1997, Z = 400 }, turned), "Street", "on the street")
	eq(parkAt(turned, 0, 0, 1), "SkyGarden", "the park's middle")
	-- the deck's bottom raised by the frame's y0: the street reaches it
	local top = TURNED.y0 + Plan.Z_DECK_BOT
	eq(ProfileAreas.areaOf({ X = 5000, Y = top - 0.5, Z = 5000 }, turned), "Street", "under the raised deck")
	eq(ProfileAreas.areaOf({ X = 5000, Y = top + 0.5, Z = 5000 }, turned), nil, "over it")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, "; "))
end
