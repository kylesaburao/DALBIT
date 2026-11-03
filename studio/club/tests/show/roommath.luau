--!strict
-- Offline tests for the show core's room primitives (studio/club/client/Show/RoomMath.luau): every golden row of
-- fixtures/roommath.luau (ring distance, halo lobe, laser fan ray by ray, density, preparation source, optical
-- visibility, particle position, flash schedule) and every error row the reference rejects, plus the non-finite
-- inputs a fixture can't hold. Run from the repo root:
--     luau studio/club/tests/show/roommath.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
-- Tolerance: 1e-9, absolute for values up to magnitude 1 and relative above it. These are scalar primitives in the
-- reference's own operation order, so they hold far tighter than the 1e-6 of archive docs/18 (which is for replayed
-- target positions). The expm1 functions (densityAt, preparationSource, opticalVisibility, particlePosition) are
-- also held to 1e-9 relative at every magnitude, so a naive 1 - exp at tiny arguments fails.
local RoomMath = require("../../client/Show/RoomMath")
local ShowTypes = require("../../client/Show/ShowTypes")
local fixtures = require("./fixtures/roommath")

type Vec3 = ShowTypes.Vec3

local TOLERANCE = 1e-9
local NAN = 0 / 0
local INF = math.huge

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
	if not (math.abs(a - b) <= TOLERANCE * math.max(1, math.abs(b))) then
		error(string.format("%s: expected %.17g, got %.17g", what, b, a), 2)
	end
end

local function relative(a: number, b: number, what: string)
	if not (math.abs(a - b) <= TOLERANCE * math.abs(b)) then
		error(string.format("%s: expected %.17g, got %.17g (relative)", what, b, a), 2)
	end
end

local function raises(fn: () -> (), what: string)
	local ok = pcall(fn)
	if ok then
		error(what .. ": expected an error", 2)
	end
end

local function vec(t: { number }): Vec3
	return { x = t[1], y = t[2], z = t[3] }
end

test("ringDistance matches every golden row", function()
	for i, row in fixtures.ringDistance do
		near(RoomMath.ringDistance(row.a, row.b), row.distance, "ring row " .. i)
	end
end)

test("haloLobe matches every golden row and raises on each error row", function()
	for i, row in fixtures.haloLobe do
		near(RoomMath.haloLobe(row.coordinate, row.phase, row.width), row.value, "lobe row " .. i)
	end
	for i, row in fixtures.haloLobeErrors do
		raises(function()
			RoomMath.haloLobe(row.coordinate, row.phase, row.width)
		end, "lobe error row " .. i)
	end
end)

test("fanPan replays laser_fan's lists ray by ray", function()
	for i, row in fixtures.laserFan do
		if #row.pans ~= row.count then
			error("fan row " .. i .. ": the fixture lists " .. #row.pans .. " rays for count " .. row.count)
		end
		for ray, pan in row.pans do
			near(RoomMath.fanPan(row.centerPan, row.spread, ray, row.count), pan, "fan row " .. i .. " ray " .. ray)
		end
		raises(function()
			RoomMath.fanPan(row.centerPan, row.spread, row.count + 1, row.count)
		end, "fan row " .. i .. " past the last ray")
	end
end)

test("fanPan raises on each reference error row and on a fan of 0 rays", function()
	for i, row in fixtures.laserFanErrors do
		raises(function()
			RoomMath.fanPan(0, row.spread, 1, row.count)
		end, "fan error row " .. i)
	end
	raises(function()
		RoomMath.fanPan(0, 1, 1, 0)
	end, "count 0")
	raises(function()
		RoomMath.fanPan(0, 1, 0, 3)
	end, "index 0")
	raises(function()
		RoomMath.fanPan(0, 1, 1.5, 3)
	end, "fractional index")
	raises(function()
		RoomMath.fanPan(0, 1, 1, 2.5)
	end, "fractional count")
	raises(function()
		RoomMath.fanPan(0, NAN, 1, 3)
	end, "NaN spread")
end)

test("fanCoordinate is (index - 1) / (count - 1), and 0.5 for one ray", function()
	near(RoomMath.fanCoordinate(1, 1), 0.5, "single ray")
	near(RoomMath.fanCoordinate(1, 2), 0, "first of two")
	near(RoomMath.fanCoordinate(2, 2), 1, "last of two")
	near(RoomMath.fanCoordinate(4, 7), 0.5, "middle of seven")
	near(RoomMath.fanCoordinate(2, 7), 1 / 6, "second of seven")
	raises(function()
		RoomMath.fanCoordinate(1, 0)
	end, "count 0")
	raises(function()
		RoomMath.fanCoordinate(8, 7)
	end, "past the last ray")
end)

test("densityAt matches every golden row and raises on each error row", function()
	for i, row in fixtures.densityAt do
		local v = RoomMath.densityAt(row.initial, row.source, row.loss, row.seconds)
		near(v, row.value, "density row " .. i)
		relative(v, row.value, "density row " .. i)
	end
	for i, row in fixtures.densityAtErrors do
		raises(function()
			RoomMath.densityAt(row.initial, row.source, row.loss, row.seconds)
		end, "density error row " .. i)
	end
	raises(function()
		RoomMath.densityAt(0, 1, 1, INF)
	end, "infinite seconds")
	raises(function()
		RoomMath.densityAt(NAN, 1, 1, 1)
	end, "NaN initial")
end)

test("preparationSource matches every golden row and raises on each error row", function()
	for i, row in fixtures.preparationSource do
		local v = RoomMath.preparationSource(row.initial, row.desired, row.loss, row.seconds, row.cap)
		near(v, row.value, "preparation row " .. i)
		relative(v, row.value, "preparation row " .. i)
	end
	for i, row in fixtures.preparationSourceErrors do
		raises(function()
			RoomMath.preparationSource(row.initial, row.desired, row.loss, row.seconds, row.cap)
		end, "preparation error row " .. i)
	end
	raises(function()
		RoomMath.preparationSource(0, 1, 1, 1, INF)
	end, "infinite cap")
	raises(function()
		RoomMath.preparationSource(0, 1, NAN, 1, 1)
	end, "NaN loss")
end)

test("opticalVisibility matches every golden row and raises on each error row", function()
	for i, row in fixtures.opticalVisibility do
		local v = RoomMath.opticalVisibility(row.density, row.length, row.extinction)
		near(v, row.value, "optical row " .. i)
		relative(v, row.value, "optical row " .. i)
	end
	for i, row in fixtures.opticalVisibilityErrors do
		raises(function()
			RoomMath.opticalVisibility(row.density, row.length, row.extinction)
		end, "optical error row " .. i)
	end
	raises(function()
		RoomMath.opticalVisibility(INF, 1, 1)
	end, "infinite density")
end)

test("particlePosition matches every golden row into its out record", function()
	local out: Vec3 = { x = 0, y = 0, z = 0 }
	for i, row in fixtures.particlePosition do
		local p =
			RoomMath.particlePosition(vec(row.origin), vec(row.velocity), vec(row.acceleration), row.drag, row.age, out)
		if p ~= out then
			error("particle row " .. i .. ": did not return its out record")
		end
		near(p.x, row.position[1], "particle row " .. i .. " x")
		near(p.y, row.position[2], "particle row " .. i .. " y")
		near(p.z, row.position[3], "particle row " .. i .. " z")
		relative(p.x, row.position[1], "particle row " .. i .. " x")
		relative(p.y, row.position[2], "particle row " .. i .. " y")
		relative(p.z, row.position[3], "particle row " .. i .. " z")
	end
end)

test("particlePosition may write into its origin", function()
	local row = fixtures.particlePosition[3]
	local origin = vec(row.origin)
	RoomMath.particlePosition(origin, vec(row.velocity), vec(row.acceleration), row.drag, row.age, origin)
	near(origin.x, row.position[1], "aliased x")
	near(origin.y, row.position[2], "aliased y")
	near(origin.z, row.position[3], "aliased z")
end)

test("particlePosition raises on each error row and a non-finite drag or age", function()
	local zero = { x = 0, y = 0, z = 0 }
	for i, row in fixtures.particlePositionErrors do
		raises(function()
			RoomMath.particlePosition(zero, zero, zero, row.drag, row.age, { x = 0, y = 0, z = 0 })
		end, "particle error row " .. i)
	end
	raises(function()
		RoomMath.particlePosition(zero, zero, zero, INF, 1, { x = 0, y = 0, z = 0 })
	end, "infinite drag")
	raises(function()
		RoomMath.particlePosition(zero, zero, zero, 0, NAN, { x = 0, y = 0, z = 0 })
	end, "NaN age")
end)

test("flashSchedule matches every golden row and leaves its input unchanged", function()
	for _, row in fixtures.flashSchedule do
		local before = table.clone(row.times)
		local accepted = RoomMath.flashSchedule(row.times, row.maximum, row.window)
		if #accepted ~= #row.accepted then
			error(row.name .. ": expected " .. #row.accepted .. " accepted, got " .. #accepted)
		end
		for i, t in row.accepted do
			near(accepted[i], t, row.name .. " flash " .. i)
		end
		for i, t in before do
			if row.times[i] ~= t then
				error(row.name .. ": the input changed")
			end
		end
	end
end)

test("flashSchedule raises on each error row and a non-finite time or window", function()
	for i, row in fixtures.flashScheduleErrors do
		raises(function()
			RoomMath.flashSchedule({ 0 }, row.maximum, row.window)
		end, "flash error row " .. i)
	end
	raises(function()
		RoomMath.flashSchedule({ 0, NAN }, 3, 1)
	end, "NaN time")
	raises(function()
		RoomMath.flashSchedule({ INF }, 3, 1)
	end, "infinite time")
	raises(function()
		RoomMath.flashSchedule({ 0 }, 3, INF)
	end, "infinite window")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("roommath: " .. #failed .. " failed: " .. table.concat(failed, ", "))
end
