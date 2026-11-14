--!strict
-- Offline tests for the street's step aside from a sky car (the pure module studio/streets/StreetDodge.luau; brief 69
-- item 15): band spans every body's feet from LowUnder under to LowOver over; a still car orders no one aside; a
-- moving car low over a body inside its projected footprint orders it to the capsule's edge on its own side first,
-- then the far side; a car too high, too far below or off to the side orders no one; the projection reaches ahead
-- along the travel and not behind; a car coming straight down orders a body under it straight out (to +x at its
-- centre); a body on the axis steps to the right of the travel; a spot inside another car's capsule is dropped; a
-- still car orders no one aside and a way through its keep-out gets one waypoint whose two legs clear it, on the
-- nearer side (the right of a way through its centre), none for a clear way, a car over the head, a moving car or an
-- end inside it, the edge for a body inside it, and the first of two cars on the way; and the module table is frozen.
-- The config is the tests' own (Kit does not load offline), its values chosen apart from Kit.Streets.SkyCarDodge's so
-- no test leans on them. Run from the repo root:
--     luau studio/streets/tests/streetdodge.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local StreetDodge = require("../StreetDodge")

type Car = StreetDodge.Car
type Body = StreetDodge.Body

local CFG: StreetDodge.Config = {
	LowOver = 10,
	LowUnder = 2,
	AsideRoom = 3,
	AheadTime = 2,
	StillUnder = 0.5,
	StillOver = 6,
	PassRoom = 1,
}
local NEAR = 1e-6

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

local function near(a: number, b: number, what: string)
	assert(math.abs(a - b) <= NEAR, string.format("%s: %g, expected %g", what, a, b))
end

-- a car at (x, y, z) moving at (vx, 0, vz), footprint radius r
local function car(x: number, y: number, z: number, vx: number, vz: number, r: number): Car
	return { x = x, y = y, z = z, vx = vx, vy = 0, vz = vz, r = r }
end

local function body(x: number, y: number, z: number): Body
	return { x = x, y = y, z = z }
end

test("band spans every body from LowUnder under its feet to LowOver over", function()
	local lo, hi = StreetDodge.band({ a = body(0, 5, 0), b = body(9, 20, 9) }, CFG)
	assert(lo ~= nil and hi ~= nil, "a band for two bodies")
	near(lo, 5 - CFG.LowUnder, "lo")
	near(hi, 20 + CFG.LowOver, "hi")
	local none = StreetDodge.band({}, CFG)
	assert(none == nil, "no band with no bodies")
end)

test("moving is the car's whole speed against StillUnder, a vertical descent included", function()
	assert(not StreetDodge.moving(car(0, 0, 0, 0, 0, 1), CFG), "a still car")
	assert(StreetDodge.moving({ x = 0, y = 0, z = 0, vx = 0, vy = -1, vz = 0, r = 1 }, CFG), "a descending car")
	assert(StreetDodge.moving(car(0, 0, 0, 1, 0, 1), CFG), "a car on the move")
end)

test("a still car orders no one aside", function()
	local out = StreetDodge.asides({ car(0, 4, 0, 0, 0, 5) }, { a = body(1, 0, 0) }, CFG)
	assert(next(out) == nil, "no orders")
end)

test("a low moving car orders a body inside its footprint to the edge, its own side first", function()
	-- travelling +x; the body 2 studs to +z of the axis
	local c = car(0, 4, 0, 5, 0, 5)
	local out = StreetDodge.asides({ c }, { a = body(3, 0, 2) }, CFG)
	local spots = out.a
	assert(spots ~= nil and #spots == 2, "two spots")
	local rad = c.r + CFG.AsideRoom
	near(spots[1].x, 3, "own side x")
	near(spots[1].z, rad, "own side z")
	near(spots[2].x, 3, "far side x")
	near(spots[2].z, -rad, "far side z")
end)

test("height: within LowOver over the feet and LowUnder under them, no further", function()
	local bodies = { a = body(1, 0, 1) }
	assert(StreetDodge.asides({ car(0, CFG.LowOver, 0, 5, 0, 5) }, bodies, CFG).a ~= nil, "at LowOver")
	assert(StreetDodge.asides({ car(0, CFG.LowOver + 0.1, 0, 5, 0, 5) }, bodies, CFG).a == nil, "past LowOver")
	assert(StreetDodge.asides({ car(0, -CFG.LowUnder, 0, 5, 0, 5) }, bodies, CFG).a ~= nil, "at LowUnder")
	assert(StreetDodge.asides({ car(0, -CFG.LowUnder - 0.1, 0, 5, 0, 5) }, bodies, CFG).a == nil, "past LowUnder")
end)

test("the footprint reaches AheadTime seconds ahead along the travel, never behind or off to the side", function()
	local c = car(0, 4, 0, 10, 0, 2) -- reaches to x = 20, radius 5
	local rad = c.r + CFG.AsideRoom
	local out = StreetDodge.asides({ c }, {
		ahead = body(19, 0, 0),
		beyond = body(20 + rad + 0.1, 0, 0),
		behind = body(-rad - 0.1, 0, 0),
		aside = body(10, 0, rad + 0.1),
	}, CFG)
	assert(out.ahead ~= nil, "ahead on the travel")
	assert(out.beyond == nil, "past the projection")
	assert(out.behind == nil, "behind the car")
	assert(out.aside == nil, "off to the side")
end)

test("a body on the axis steps to the right of the travel first", function()
	-- travelling +x: its right, with x east and z south, is +z
	local c = car(0, 4, 0, 5, 0, 5)
	local spots = StreetDodge.asides({ c }, { a = body(4, 0, 0) }, CFG).a
	assert(spots ~= nil and #spots == 2, "two spots")
	near(spots[1].z, c.r + CFG.AsideRoom, "right of the travel")
end)

test("a car coming straight down orders a body under it straight out, one at its centre to +x", function()
	local c = { x = 0, y = 4, z = 0, vx = 0, vy = -2, vz = 0, r = 5 }
	local rad = c.r + CFG.AsideRoom
	local out = StreetDodge.asides({ c }, { off = body(0, 0, 3), centre = body(0, 0, 0) }, CFG)
	local off, centre = out.off, out.centre
	assert(off ~= nil and #off == 2, "the body off centre: two spots")
	near(off[1].x, 0, "off centre: straight out in x")
	near(off[1].z, rad, "off centre: straight out in z")
	assert(centre ~= nil and #centre == 2, "the body at the centre: two spots")
	near(centre[1].x, rad, "at the centre: to +x")
	near(centre[1].z, 0, "at the centre: z")
end)

test("a spot inside another moving car's capsule is dropped, and none left is an empty list", function()
	-- two cars side by side on +x, 10 apart in z; the body between them, nearer the first
	local first = car(0, 4, 0, 5, 0, 5)
	local second = car(0, 4, 10, 5, 0, 5)
	local spots = StreetDodge.asides({ first, second }, { a = body(4, 0, 2) }, CFG).a
	assert(spots ~= nil, "ordered aside")
	assert(#spots == 1, "only the far side is clear of the second car")
	near(spots[1].z, -(first.r + CFG.AsideRoom), "the far side")
	local boxed = StreetDodge.asides({ first, second, car(0, 4, -10, 5, 0, 5) }, { a = body(4, 0, 2) }, CFG).a
	assert(boxed ~= nil and #boxed == 0, "boxed in: no spot")
end)

-- the least distance from the circle's centre (cx, cz) to the segment from a to b
local function gap(ax: number, az: number, bx: number, bz: number, cx: number, cz: number): number
	local dx, dz = bx - ax, bz - az
	local t = math.clamp(((cx - ax) * dx + (cz - az) * dz) / (dx * dx + dz * dz), 0, 1)
	local px, pz = ax + dx * t - cx, az + dz * t - cz
	return math.sqrt(px * px + pz * pz)
end

test("a car parked on a footway is passed round through one waypoint, and no one is ordered to pause", function()
	local parked = car(0, 0, 0, 0, 0, 5)
	local from, to = body(-20, 0, 2), { x = 20, z = 2 }
	assert(next(StreetDodge.asides({ parked }, { a = from }, CFG)) == nil, "no order to step aside")
	local w = StreetDodge.around({ parked }, from, to, CFG)
	assert(w ~= nil, "a waypoint")
	local rad = parked.r + CFG.PassRoom
	assert(w.z > 0, "on the side the way passes nearer")
	assert(gap(from.x, from.z, w.x, w.z, 0, 0) >= rad - 1e-3, "the first leg clears the car")
	assert(gap(w.x, w.z, to.x, to.z, 0, 0) >= rad - 1e-3, "the second leg clears the car")
	-- from the waypoint, the way on is clear
	assert(StreetDodge.around({ parked }, body(w.x, 0, w.z), to, CFG) == nil, "nothing more to route round")
end)

test("a way through a still car's centre is routed to its right", function()
	local w = StreetDodge.around({ car(0, 0, 0, 0, 0, 5) }, body(-20, 0, 0), { x = 20, z = 0 }, CFG)
	assert(w ~= nil and w.z > 0, "to +z, the right of a way along +x")
end)

test("no waypoint for a way clear of the car, a car over a body's head, a moving car or an end inside it", function()
	local parked = car(0, 0, 0, 0, 0, 5)
	local rad = parked.r + CFG.PassRoom
	assert(StreetDodge.around({ parked }, body(-20, 0, rad + 0.1), { x = 20, z = rad + 0.1 }, CFG) == nil, "clear")
	local high = car(0, CFG.StillOver + 0.1, 0, 0, 0, 5)
	assert(StreetDodge.around({ high }, body(-20, 0, 0), { x = 20, z = 0 }, CFG) == nil, "over its head")
	local moving = car(0, 0, 0, 5, 0, 5)
	assert(StreetDodge.around({ moving }, body(-20, 0, 0), { x = 20, z = 0 }, CFG) == nil, "moving")
	assert(StreetDodge.around({ parked }, body(-20, 0, 0), { x = 1, z = 0 }, CFG) == nil, "the end inside")
end)

test("a body inside a still car's keep-out steps straight out to its edge", function()
	local parked = car(0, 0, 0, 0, 0, 5)
	local w = StreetDodge.around({ parked }, body(0, 0, 2), { x = 0, z = 20 }, CFG)
	assert(w ~= nil, "a waypoint")
	near(w.x, 0, "straight out in x")
	near(w.z, parked.r + CFG.PassRoom, "to the edge")
end)

test("of two still cars on the way, the first is routed round", function()
	local w = StreetDodge.around(
		{ car(30, 0, 0, 0, 0, 5), car(0, 0, 0, 0, 0, 5) },
		body(-20, 0, 1),
		{ x = 50, z = 1 },
		CFG
	)
	assert(w ~= nil and w.x < 15, "round the nearer car")
end)

test("the module table is frozen", function()
	assert(table.isfrozen(StreetDodge), "frozen")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("streetdodge: " .. table.concat(failed, ", "))
end
