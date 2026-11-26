--!strict
-- Offline tests for the landing light's pure half (brief 85 item 6, studio/club/client/Show/Coord/LandingLights.luau):
-- the distance back from the hit is radius / tan(Angle / 2) with Kit's Angle (60 degrees or more: ECLIPSE's radius of
-- 8 gives 14 studs, the stadium's 12 gives 21), the origin lies on the beam's own line that far back (so the line
-- through it and the hit is the beam's), and the pick:
--   takes every spot when the budget covers them; none real on a budget of 0 and nothing on a count of 0;
--   with more spots than budget takes exactly the nearest ones (checked against a plain sort), nearest first, the rest
--     drawn in index order, every index in exactly one list;
--   breaks a tie of distance by index (the earlier index stays real);
--   counts only the first count spots and reuses its record with no leftover from a larger previous frame;
-- and each venue's lights have their own Folder name (a shared one would read one venue's dark lights as the other's);
-- a light stands in front of its fixture, nearer and wider on a short throw (a light behind the fixture is shadowed by
-- its body), and none needs a Range past the SpotLight's longest (a longer one is clamped and never reaches the rim).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_landing.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit from them. It prints one line per test and ends with the totals; it exits with an error when a test fails.
local CoordTypes = require("../../client/Show/Coord/CoordTypes")
local LandingLights = require("../../client/Show/Coord/LandingLights")
local kitSrc, stubsHostSrc = ...
local Kit = require("../KitShim")(kitSrc, stubsHostSrc)

type Vec3 = CoordTypes.Vec3
type LandingSpot = CoordTypes.LandingSpot

local LANDING = Kit.ShowCoord.Landing
-- the radii the design names (docs/detail-notes/85-coordinated-firing/INDEX.md "Landing light"): ECLIPSE's is Kit's, the
-- stadium's the cone's own radius at a straight-down throw, about 12
local ECLIPSE_RADIUS, STADIUM_RADIUS = LANDING.EclipseRadius, 12
local EPSILON = 1e-9

local passed, failed = 0, 0
local function check(ok: boolean, what: string)
	if ok then
		passed += 1
		print("PASS " .. what)
	else
		failed += 1
		print("FAIL " .. what)
	end
end

local function spotAt(x: number, y: number, z: number): LandingSpot
	return {
		hit = { x = x, y = y, z = z },
		direction = { x = 0, y = -1, z = 0 },
		radius = ECLIPSE_RADIUS,
		level = 1,
		colour = { x = 1, y = 1, z = 1 },
	}
end

local PLAYER: Vec3 = { x = 0, y = 0, z = 0 }

-- the indices of list[1 .. count] as a string, for comparing
local function listed(list: { number }, count: number): string
	local parts = {}
	for i = 1, count do
		parts[i] = tostring(list[i])
	end
	return table.concat(parts, ",")
end

-- folders ------------------------------------------------------------------------------------------------------------

do
	local eclipse = LandingLights.folderName(Kit.ShowVenues.eclipse.Id)
	local stadium = LandingLights.folderName(Kit.ShowVenues.hanmadang.Id)
	check(eclipse ~= stadium, "each venue's lights have their own Folder, so one venue's never reads as the other's")
	check(
		string.sub(eclipse, 1, #LandingLights.Names.Folder) == LandingLights.Names.Folder
			and string.find(eclipse, Kit.ShowVenues.eclipse.Id, 1, true) ~= nil,
		"a venue's Folder is the stem and the venue's id"
	)
end

-- standing -------------------------------------------------------------------------------------------------------------

do
	local angle, margin, clear = LANDING.Angle, LANDING.RangeMargin, LANDING.LensClear
	local back = LandingLights.distance(ECLIPSE_RADIUS, angle)
	local d, a = LandingLights.stand(ECLIPSE_RADIUS, 2 * back, angle, clear, margin)
	check(d == back and a == angle, "a long throw stands the light r / tan(Angle / 2) back at Angle")
	local short = back -- a throw no longer than the distance back: the light would sit at or behind the fixture
	local d2, a2 = LandingLights.stand(ECLIPSE_RADIUS, short, angle, clear, margin)
	check(
		d2 ~= nil and math.abs(d2 - (short - clear)) < EPSILON,
		"a short throw stands the light LensClear in front of its fixture (never behind it, in its body's shadow)"
	)
	check(
		d2 ~= nil and a2 > angle and math.abs(math.tan(math.rad(a2) / 2) * d2 - ECLIPSE_RADIUS) < 1e-6,
		"standing nearer, the light opens wider so its cone still just covers the pool"
	)
	check(
		LandingLights.stand(ECLIPSE_RADIUS, clear, angle, clear, margin) == nil,
		"a throw with no room holds no light"
	)
	check(
		math.abs(LandingLights.range(ECLIPSE_RADIUS, back, margin) - (back / math.cos(math.rad(angle) / 2) + margin))
			< 1e-9,
		"range reaches the pool's rim, the distance over cos of half the angle at Angle, plus the margin"
	)
	-- the widest radius whose range at Angle is the SpotLight's longest, and a little more
	local widest = (LandingLights.RangeMax - margin) * math.sin(math.rad(angle) / 2)
	local far = 10 * LandingLights.distance(widest, angle)
	check(
		LandingLights.stand(widest, far, angle, clear, margin) ~= nil,
		"a pool whose range is the SpotLight's longest holds a light"
	)
	check(
		LandingLights.stand(widest * 1.01, far, angle, clear, margin) == nil,
		"a pool needing a Range past the SpotLight's longest holds none (it would never reach its rim)"
	)
	local ringDrop = 99 -- studs: the stadium's ring heads hang about this far over the floor (SeoulShowPlan)
	check(
		LandingLights.stand(STADIUM_RADIUS, ringDrop, angle, clear, margin) ~= nil,
		"the stadium's design pool on a straight-down ring throw holds a light"
	)
end

-- placement ---------------------------------------------------------------------------------------------------------

do
	local half = math.rad(LANDING.Angle) / 2
	check(
		math.abs(LandingLights.distance(ECLIPSE_RADIUS, LANDING.Angle) - ECLIPSE_RADIUS / math.tan(half)) < EPSILON,
		"distance is radius over tan of half the angle"
	)
	check(
		LandingLights.distance(STADIUM_RADIUS, LANDING.Angle) > LandingLights.distance(ECLIPSE_RADIUS, LANDING.Angle),
		"a wider pool stands further back"
	)
	check(
		LandingLights.distance(ECLIPSE_RADIUS, LANDING.Angle)
			< LandingLights.distance(ECLIPSE_RADIUS, LANDING.Angle - 10),
		"a narrower light stands further back for the same pool"
	)

	-- a slanted beam: the origin must be on the line through the hit along the direction
	local dir = { x = 0.6, y = -0.8, z = 0 }
	local spot: LandingSpot = {
		hit = { x = 10, y = 0, z = 5 },
		direction = dir,
		radius = STADIUM_RADIUS,
		level = 1,
		colour = { x = 1, y = 1, z = 1 },
	}
	local at, d = LandingLights.origin(spot, LANDING.Angle)
	local expected = LandingLights.distance(STADIUM_RADIUS, LANDING.Angle)
	check(math.abs(d - expected) < EPSILON, "origin returns the distance")
	local bx, by, bz = spot.hit.x - at.x, spot.hit.y - at.y, spot.hit.z - at.z
	local length = math.sqrt(bx * bx + by * by + bz * bz)
	check(math.abs(length - d) < 1e-6, "origin stands exactly that far from the hit")
	check(
		math.abs((bx * dir.x + by * dir.y + bz * dir.z) / length - 1) < 1e-6,
		"origin lies on the beam's own line, the head's side of the hit"
	)
end

-- the pick ----------------------------------------------------------------------------------------------------------

do
	local out = LandingLights.newPick(4)
	check(LandingLights.pick({}, 0, PLAYER, LANDING.Budget, out) == 0, "no spots: nothing real")
	check(out.realCount == 0 and out.drawnCount == 0, "no spots: both lists empty")

	local spots = { spotAt(5, 0, 0), spotAt(1, 0, 0), spotAt(3, 0, 0) }
	check(LandingLights.pick(spots, 3, PLAYER, 0, out) == 0 and out.drawnCount == 3, "budget 0: every spot drawn")
	check(listed(out.drawn, out.drawnCount) == "1,2,3", "budget 0: the drawn are in index order")

	check(LandingLights.pick(spots, 3, PLAYER, LANDING.Budget, out) == 3, "budget over the count: every spot real")
	check(out.drawnCount == 0, "budget over the count: none drawn")
	check(listed(out.real, out.realCount) == "2,3,1", "the real spots are nearest first")

	check(LandingLights.pick(spots, 3, PLAYER, 2, out) == 2, "budget 2 of 3: two real")
	check(
		listed(out.real, out.realCount) == "2,3" and listed(out.drawn, out.drawnCount) == "1",
		"the nearest two are real"
	)

	-- a count short of the table's length ignores the rest
	check(LandingLights.pick(spots, 1, PLAYER, 2, out) == 1 and out.drawnCount == 0, "count limits the spots read")
end

do
	-- equal distances: the earlier index stays real
	local spots = { spotAt(2, 0, 0), spotAt(-2, 0, 0), spotAt(0, 2, 0), spotAt(0, 0, 2) }
	local out = LandingLights.newPick(4)
	LandingLights.pick(spots, 4, PLAYER, 2, out)
	check(listed(out.real, out.realCount) == "1,2", "a tie of distance goes to the earlier index")
	check(listed(out.drawn, out.drawnCount) == "3,4", "the later tied spots are drawn, in index order")
end

do
	-- many spots in a scrambled order against a plain sort, at the user's budget and under it
	local n = LANDING.Budget + 8
	local spots: { LandingSpot } = {}
	local seed = 17
	for i = 1, n do
		seed = (seed * 1103515245 + 12345) % 2147483648
		local x = (seed % 997) / 10
		seed = (seed * 1103515245 + 12345) % 2147483648
		local z = (seed % 991) / 10
		spots[i] = spotAt(x, 0, z)
	end
	local player: Vec3 = { x = 40, y = 0, z = 30 }
	local order: { number } = {}
	for i = 1, n do
		order[i] = i
	end
	local function farness(i: number): number
		local h = spots[i].hit
		return (h.x - player.x) ^ 2 + (h.y - player.y) ^ 2 + (h.z - player.z) ^ 2
	end
	table.sort(order, function(a: number, b: number): boolean
		local da, db = farness(a), farness(b)
		if da ~= db then
			return da < db
		end
		return a < b
	end)
	for _, budget in { LANDING.Budget, 10 } do
		local out = LandingLights.newPick(n)
		LandingLights.pick(spots, n, player, budget, out)
		local want = {}
		for k = 1, budget do
			want[k] = order[k]
		end
		check(
			listed(out.real, out.realCount) == listed(want, budget),
			"budget " .. budget .. " of " .. n .. ": the nearest, nearest first"
		)
		local seen: { [number]: number } = {}
		for k = 1, out.realCount do
			seen[out.real[k]] = (seen[out.real[k]] or 0) + 1
		end
		for k = 1, out.drawnCount do
			seen[out.drawn[k]] = (seen[out.drawn[k]] or 0) + 1
		end
		local once = true
		for i = 1, n do
			once = once and seen[i] == 1
		end
		check(
			once and out.realCount + out.drawnCount == n,
			"budget " .. budget .. ": every spot is in exactly one list"
		)
		local ascending = true
		for k = 2, out.drawnCount do
			ascending = ascending and out.drawn[k - 1] < out.drawn[k]
		end
		check(ascending, "budget " .. budget .. ": the drawn are in index order")
	end

	-- reuse: a smaller frame after a larger one leaves nothing of the first in the counts
	local out = LandingLights.newPick(n)
	LandingLights.pick(spots, n, player, 10, out)
	LandingLights.pick(spots, 3, player, 10, out)
	check(out.realCount == 3 and out.drawnCount == 0, "a record reused for fewer spots counts only the new ones")
end

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("coord_landing: " .. failed .. " failed")
end
