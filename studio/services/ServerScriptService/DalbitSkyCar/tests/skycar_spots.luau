--!strict
-- Offline tests for the sky car server glue's pure parts (ServerScriptService.DalbitSkyCar.SkyCarSpots; brief 68). They
-- catch: a parked car off its pad's touchdown point, at the wrong hover, or not facing its rest heading; a CFrame whose
-- columns are not right, up and back, or not a rotation; a press seated in a taken seat or not the nearest free one; a
-- boarding point that is not the nearer; a RIDE prompt that a rider in one of the stand-in car's seats can't reach (its
-- middle seats stand past a standing player's reach from either RideAt) or that reaches less than a standing player's;
-- an exit spot
-- handed out on top of a body while a clear one is left, or a full row that picks a crowded spot; a board point inside
-- the car, on the wrong side, off the deck or facing away from its seat; and a Dests attribute out of key order or with
-- the wrong separators; a turned part's bounds wrong along Root's axes; a cabin not spanning the floor's footprint up to the dome's top; a character standing in the
-- cabin left aboard at departure, a seated rider or a character outside the car set out (item 98); and people set out
-- onto a crowded spot while one is free, or all onto one spot once the row is full. Test data only, no Kit. Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitSkyCar/tests/skycar_spots.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Place = require("../SkyCarPilotPlace")
local SkyCarModel = require("../SkyCarModel")
local SkyCarSpots = require("../SkyCarSpots")
local SkyCarNames = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarNames")
local SkyCarTypes = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarTypes")
local SkyCarVec = require("../../../ReplicatedStorage/DalbitSkyCar/SkyCarVec")

type Vec = SkyCarTypes.Vec
type Pose = SkyCarTypes.Pose

local v = SkyCarVec.new
-- the tests' own tolerance for a float's last bits
local EPS = 1e-9

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end
local function near(a: Vec, b: Vec): boolean
	return SkyCarVec.len(SkyCarVec.sub(a, b)) < EPS
end

-- a pad as SkyCarPads gives it (test data)
local PAD: SkyCarTypes.Pad = {
	id = "TestPad",
	bay = "TestBay",
	bayName = "TEST",
	role = SkyCarNames.Role.Home,
	pos = v(10, 600, -4),
	out = v(0, 0, -1),
	climb = 30,
}

-- ---------------------------------------------------------------- tests
test("rest: the Root hover studs over the pad's touchdown point, facing its rest heading, upright", function()
	-- either heading along the pad's line: the car rests as it arrived (item 70)
	for _, look in { PAD.out, SkyCarVec.scale(PAD.out, -1) } do
		local pose = SkyCarSpots.rest(PAD, 2.5, look)
		check(near(pose.pos, v(10, 602.5, -4)), "not over the touchdown point at the hover")
		check(near(pose.look, look) and near(pose.up, SkyCarVec.UP), "not facing its rest heading and upright")
	end
end)

test("matrix: the columns are right (look x up), up and back, orthonormal", function()
	local look = SkyCarVec.unit(v(1, 0, 1)) :: Vec
	local up = SkyCarVec.UP
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 =
		SkyCarSpots.matrix({ pos = v(1, 2, 3), look = look, up = up })
	check(x == 1 and y == 2 and z == 3, "the position")
	local right, upCol, back = v(r00, r10, r20), v(r01, r11, r21), v(r02, r12, r22)
	check(near(right, SkyCarVec.cross(look, up)), "the right column is not look x up")
	check(near(upCol, up), "the up column")
	check(near(back, SkyCarVec.scale(look, -1)), "the back column is not -look")
	check(math.abs(SkyCarVec.dot(right, upCol)) < EPS and math.abs(SkyCarVec.len(right) - 1) < EPS, "not orthonormal")
	-- facing -Z (Roblox's identity look) gives the identity rotation
	local _, _, _, a, b, c, d, e, f, g, h, i = SkyCarSpots.matrix({ pos = v(0, 0, 0), look = v(0, 0, -1), up = up })
	check(
		a == 1 and e == 1 and i == 1 and b == 0 and c == 0 and d == 0 and f == 0 and g == 0 and h == 0,
		"not identity"
	)
end)

test("nearestSeat: the nearest free seat; a taken seat is skipped; nil when all are taken", function()
	local seats = { v(0, 0, 0), v(4, 0, 0), v(8, 0, 0) }
	check(SkyCarSpots.nearestSeat(seats, {}, v(7, 0, 1)) == 3, "not the nearest")
	check(SkyCarSpots.nearestSeat(seats, { [3] = true }, v(7, 0, 1)) == 2, "a taken seat was given")
	check(SkyCarSpots.nearestSeat(seats, {}, v(2, 0, 0)) == 1, "a tie takes the lower index")
	check(SkyCarSpots.nearestSeat(seats, { true, true, true }, v(0, 0, 0)) == nil, "a full car gave a seat")
end)

test("reach: every seat's nearer boarding point plus the margin, never under a standing player's", function()
	-- a standing player's reach and the margin (test data)
	local least, margin = 10, 2
	local points = { v(5, 0, 0), v(-5, 0, 0) }
	check(SkyCarSpots.reach({ v(4, 0, 0), v(0, 0, 9) }, points, 1, margin) == math.sqrt(106) + margin, "the farthest")
	check(SkyCarSpots.reach({ v(4, 0, 0) }, points, least, margin) == least, "under a standing player's")
	check(
		SkyCarSpots.reach({}, points, least, margin) == least and SkyCarSpots.reach(points, {}, least, margin) == least,
		"none"
	)
	-- the stand-in car: each seat's centre against its nearer RideAt, as the server builds them
	local seats, rideAts = {}, {}
	for _, p in SkyCarModel.pieces() do
		if p.kind == SkyCarModel.Kind.Seat then
			table.insert(seats, p.at.pos)
		elseif
			p.kind == SkyCarModel.Kind.Attachment
			and p.parent == SkyCarNames.Part.Root
			and p.name ~= SkyCarNames.Part.ThrustAt
		then
			table.insert(rideAts, p.at.pos)
		end
	end
	local reach = SkyCarSpots.reach(seats, rideAts, least, margin)
	local beyond = false
	for _, seat in seats do
		local nearer = math.huge
		for _, point in rideAts do
			nearer = math.min(nearer, SkyCarVec.len(SkyCarVec.sub(seat, point)))
		end
		beyond = beyond or nearer > least
		check(reach >= nearer + margin - EPS, "a seat the prompt does not reach")
	end
	check(beyond, "the stand-in's middle seats stand past a standing player's reach (the case this rule is for)")
end)

test("nearest: the nearer boarding point from either side; nil with none", function()
	-- a car's two boarding points, one each side (test data)
	local points = { v(5, 0, 0), v(-5, 0, 0) }
	check(SkyCarSpots.nearest(points, v(6, 0, 3)) == 1, "the right side's point not taken")
	check(SkyCarSpots.nearest(points, v(-4, 0, -3)) == 2, "the left side's point not taken")
	check(SkyCarSpots.nearest({}, v(0, 0, 0)) == nil, "a point from none")
end)

test("freeExit: the first clear spot; with none clear, the least crowded", function()
	local function spot(x: number): Pose
		return { pos = v(x, 0, 0), look = v(0, 0, 1), up = SkyCarVec.UP }
	end
	local spots = { spot(0), spot(3), spot(6) }
	check(SkyCarSpots.freeExit(spots, {}, 1.5) == 1, "an empty deck takes the first spot")
	check(SkyCarSpots.freeExit(spots, { v(0, 5, 0.5) }, 1.5) == 2, "a body's spot was handed out (height ignored)")
	check(SkyCarSpots.freeExit(spots, { v(0, 0, 0), v(3, 0, 0), v(6.2, 0, 0) }, 1.5) == 3, "not the least crowded")
end)

test("boardPoint: out past the seat's side of the car, on the deck, facing the seat", function()
	local centre, right = v(0, 601, 0), v(1, 0, 0)
	local left = SkyCarSpots.boardPoint(v(-2, 601.5, 1), centre, right, 5, 600)
	check(near(left.pos, v(-7, 600, 1)), "the left seat's point is not out on the left")
	check(near(left.look, v(1, 0, 0)), "the left point does not face the seat")
	local rightPoint = SkyCarSpots.boardPoint(v(2, 601.5, 1), centre, right, 5, 600)
	check(near(rightPoint.pos, v(7, 600, 1)) and near(rightPoint.look, v(-1, 0, 0)), "the right seat's point")
end)

-- a stand-in car's body in Root's frame (test data, the Lens car's rough proportions): the cabin floor's box and the
-- dome's
local FLOOR: SkyCarSpots.Box = { min = v(-5.2, 1, -10.2), max = v(5.2, 1.3, 10.2) }
local DOME: SkyCarSpots.Box = { min = v(-5.5, 4, -10.5), max = v(5.5, 7.6, 10.5) }

test("boxOf: a turned box's bounds along Root's axes", function()
	local half = v(10, 0.5, 5)
	local straight = SkyCarSpots.boxOf(v(1, 2, 3), v(1, 0, 0), v(0, 1, 0), v(0, 0, 1), half)
	check(near(straight.min, v(-9, 1.5, -2)) and near(straight.max, v(11, 2.5, 8)), "an unturned box")
	-- a quarter turn about up: its X along Root's -z, its Z along Root's x
	local quarter = SkyCarSpots.boxOf(v(0, 0, 0), v(0, 0, -1), v(0, 1, 0), v(1, 0, 0), half)
	check(near(quarter.min, v(-5, -0.5, -10)) and near(quarter.max, v(5, 0.5, 10)), "a quarter turn")
	-- an eighth turn: each flat extent is (10 + 5) / sqrt 2
	local r = math.sqrt(0.5)
	local eighth = SkyCarSpots.boxOf(v(0, 0, 0), v(r, 0, -r), v(0, 1, 0), v(r, 0, r), half)
	local e = 15 * r
	check(near(eighth.min, v(-e, -0.5, -e)) and near(eighth.max, v(e, 0.5, e)), "an eighth turn")
end)

test("cabin: the floor's footprint from its bottom up to the dome's top", function()
	local cabin = SkyCarSpots.cabin(FLOOR, DOME)
	check(near(cabin.min, v(-5.2, 1, -10.2)), "not from the floor's bottom corner")
	check(near(cabin.max, v(5.2, 7.6, 10.2)), "not up to the dome's top over the floor's footprint")
end)

test("standers: a character standing in the cabin is set out; a seated rider and anyone outside stay", function()
	local cabin = SkyCarSpots.cabin(FLOOR, DOME)
	local bodies: { SkyCarSpots.Body } = {
		{ at = v(0, 4, 3), seated = false }, -- walked in through a door: set out
		{ at = v(2, 3, -4), seated = true }, -- a rider in this car's seat: stays
		{ at = v(8, 3, 0), seated = false }, -- beside the car on the deck: stays
		{ at = v(0, 9, 0), seated = false }, -- over the dome: stays
		{ at = v(-4, 2, 9), seated = false }, -- at the cabin's far end: set out
	}
	local out = SkyCarSpots.standers(cabin, bodies)
	check(#out == 2 and out[1] == 1 and out[2] == 5, "got " .. table.concat(out, ", "))
	check(#SkyCarSpots.standers(cabin, {}) == 0, "nobody aboard sets nobody out")
end)

test("setOutSpots: free spots first, in order; once all are crowded the spots again in order", function()
	local function spot(x: number): Pose
		return { pos = v(x, 0, 0), look = v(0, 0, 1), up = SkyCarVec.UP }
	end
	local spots = { spot(0), spot(3), spot(6) }
	local empty = SkyCarSpots.setOutSpots(spots, {}, 1.5, 2)
	check(#empty == 2 and empty[1] == 1 and empty[2] == 2, "an empty deck: " .. table.concat(empty, ", "))
	-- a body already on spot 1: spots 2 and 3 first, then 1, 2, ... again
	local full = SkyCarSpots.setOutSpots(spots, { v(0, 0, 0) }, 1.5, 5)
	local want = { 2, 3, 1, 2, 3 }
	for k, i in want do
		check(full[k] == i, "a full row: " .. table.concat(full, ", "))
	end
end)

test("destsText: key Pair NAME, joined by Entry, sorted by key", function()
	local sep = SkyCarNames.Dests
	local text = SkyCarSpots.destsText({ { key = "Zed", name = "ZED" }, { key = "Alpha", name = "SKY GARDEN" } }, sep)
	check(text == "Alpha" .. sep.Pair .. "SKY GARDEN" .. sep.Entry .. "Zed" .. sep.Pair .. "ZED", "got " .. text)
	check(SkyCarSpots.destsText({}, sep) == "", "no destinations is the empty string")
end)

test("recovery reserves distinct supported door spots, including a single rider's side alternatives", function()
	local centre = v(0, 2, 0)
	local doors = { v(5, 2, 0), v(-5, 2, 0) }
	local gap, reach, span = 2, 3, 8
	local function resolve(count: number, support: Place.Support)
		return Place.exits(doors, centre, reach, gap, count, span, support)
	end
	local function floor(_door: Vec, p: Vec): Vec
		return v(p.x, 0, p.z)
	end
	local all = assert(resolve(6, floor))
	for i, exit in all do
		check(exit.floor.y == 0, "standing point ignored the hit")
		for j = 1, i - 1 do
			check(SkyCarVec.len(SkyCarVec.sub(exit.floor, all[j].floor)) >= gap, "crowded exit reused")
		end
	end
	for _, sign in { -1, 1 } do
		local side = assert(resolve(1, function(d, p)
			return if p.x * sign > 0 and p.z * sign > 0 and math.abs(p.x) < 8 then floor(d, p) else nil
		end))
		check(side[1].floor.z * sign == gap, "near inward alternative missed")
	end
	check(resolve(1, function(_, p)
		return if math.abs(p.x) < 1 then p else nil
	end) == nil, "central ledge")
	check(resolve(2, function()
		return centre
	end) == nil, "overlapping floor points")
	check(resolve(1, function()
		return nil
	end) == nil, "no floor or blocked headroom")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_spots: " .. table.concat(failed, ", "))
end
