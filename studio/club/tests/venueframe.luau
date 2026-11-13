--!strict
-- Offline tests for a show venue's frame as its lasers take it (studio/club/client/VenueFrame.luau) over the building
-- frame's conversions (studio/build/BuildingFrame.luau): a place's conversions are BuildingFrame's on its frame; raised
-- keeps every field but y0, frozen; at the identity frame raised to a plan datum (the stadium's site frame at Root.z) the
-- conversions give the stadium's own terms (X = x, Y = Root.z + z, Z = -y) and back exactly; on a turned, raised frame
-- toPlan undoes toWorld and a direction keeps its length and height. Run from the repo root:
--     luau studio/club/tests/venueframe.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The points are the
-- test's own.
local BuildingFrame = require("../../build/BuildingFrame")
local VenueFrame = require("../client/VenueFrame")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > 1e-9 then
		error(string.format("%s: expected %.12f, got %.12f", what, b, a), 2)
	end
end

local IDENTITY: VenueFrame.Frame = { plateX = 0, plateY = 0, siteX = 0, siteY = 0, yaw = 0, y0 = 0 }
local TURNED: VenueFrame.Frame =
	{ plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -30.928, y0 = 12 }
local ROOT_Z = -2000 -- a plan datum, the test's own
local POINTS = { { 0, 0, 0 }, { 12.5, -40.25, 3 }, { -300, 220, -7.5 }, { 1700, -200, 67 } }

test("raised: every field but y0 kept, y0 the one given, the copy frozen", function()
	local r = VenueFrame.raised(TURNED, ROOT_Z)
	eq(r.plateX, TURNED.plateX, "plateX")
	eq(r.plateY, TURNED.plateY, "plateY")
	eq(r.siteX, TURNED.siteX, "siteX")
	eq(r.siteY, TURNED.siteY, "siteY")
	eq(r.yaw, TURNED.yaw, "yaw")
	eq(r.y0, ROOT_Z, "y0")
	eq(TURNED.y0, 12, "the frame given is untouched")
	eq(table.isfrozen(r), true, "frozen")
end)

test("place: its conversions are BuildingFrame's on its frame", function()
	local place = VenueFrame.place(BuildingFrame, TURNED)
	eq(place.frame, TURNED, "the frame")
	eq(table.isfrozen(place), true, "frozen")
	for _, p in POINTS do
		local a, b, c = VenueFrame.toWorld(place, p[1], p[2], p[3])
		local x, y, z = BuildingFrame.plateToWorld(TURNED, p[1], p[2], p[3])
		eq(a, x, "toWorld x")
		eq(b, y, "toWorld y")
		eq(c, z, "toWorld z")
		a, b, c = VenueFrame.toPlan(place, p[1], p[2], p[3])
		x, y, z = BuildingFrame.worldToPlate(TURNED, p[1], p[2], p[3])
		eq(a, x, "toPlan x")
		eq(b, y, "toPlan y")
		eq(c, z, "toPlan z")
		a, b, c = VenueFrame.toWorldVector(place, p[1], p[2], p[3])
		x, y, z = BuildingFrame.plateVectorToWorld(TURNED, p[1], p[2], p[3])
		eq(a, x, "toWorldVector x")
		eq(b, y, "toWorldVector y")
		eq(c, z, "toWorldVector z")
	end
end)

test("identity raised to a datum: the stadium's terms exactly, both ways", function()
	local place = VenueFrame.place(BuildingFrame, VenueFrame.raised(IDENTITY, ROOT_Z))
	for _, p in POINTS do
		local x, y, z = p[1], p[2], p[3]
		local wx, wy, wz = VenueFrame.toWorld(place, x, y, z)
		eq(wx, x, "X = x")
		eq(wy, ROOT_Z + z, "Y = Root.z + z")
		eq(wz, -y, "Z = -y")
		local px, py, pz = VenueFrame.toPlan(place, x, ROOT_Z + z, -y)
		eq(px, x, "x back")
		eq(py, y, "y back")
		eq(pz, (ROOT_Z + z) - ROOT_Z, "z back, as the world height less Root.z")
		local dx, dy, dz = VenueFrame.toWorldVector(place, x, y, z)
		eq(dx, x, "direction X")
		eq(dy, z, "direction Y")
		eq(dz, -y, "direction Z")
	end
end)

test("turned and raised: toPlan undoes toWorld; a direction keeps its length and its height", function()
	local place = VenueFrame.place(BuildingFrame, TURNED)
	for _, p in POINTS do
		local x, y, z = VenueFrame.toPlan(place, VenueFrame.toWorld(place, p[1], p[2], p[3]))
		near(x, p[1], "x")
		near(y, p[2], "y")
		near(z, p[3], "z")
		local dx, dy, dz = VenueFrame.toWorldVector(place, p[1], p[2], p[3])
		near(dx * dx + dy * dy + dz * dz, p[1] * p[1] + p[2] * p[2] + p[3] * p[3], "length")
		near(dy, p[3], "height")
	end
	local _, wy = VenueFrame.toWorld(place, 0, 0, 0)
	eq(wy, TURNED.y0, "plan z 0 at the frame's y0")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("venueframe: " .. table.concat(failed, "; "))
end
