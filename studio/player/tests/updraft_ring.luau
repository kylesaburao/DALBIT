--!strict
-- Offline tests for GUST's ring as the updraft's fall edges (brief 66 21.37, the user: "Keep it so a player cannot jump
-- off gust tower"): the pure modules studio/player/client/UpdraftRing.luau and UpdraftEdge.luau on the repo's Kit
-- (Kit.Updraft.Ring, which tools/rs/seoul-facades/tests/gust_ring_kit.rs holds to GUST's built band). Run from the repo
-- root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/updraft_ring.luau kit studio/npc/tests/kit.luau
-- (Kit's source and the stubs' host are its arguments, loaded by kit_arg.luau beside this file). It prints one line per
-- test and the totals, and exits with an error when a test fails. Each test's comment names the failure it catches.
local Kit = require("./kit_arg").load(...)
local Ring = require("../client/UpdraftRing")
local Edge = require("../client/UpdraftEdge")

local K = Kit.Updraft
local OWNER = "TestOwner" -- any owner key: the ring's edges carry the one they are given
local AXIS = { x = Kit.Building.plateX, y = Kit.Building.plateY } -- GUST's axis in plate terms
local TOL = 1e-6
local edges = Ring.edges(K.Ring, OWNER)
local outline = Ring.outline(K.Ring)

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function truthy(v: any, what: string)
	if not v then
		error(what, 2)
	end
end
local function near(a: number, b: number, what: string)
	if math.abs(a - b) > TOL then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

-- Catches a dropped or reordered row, an entry that doesn't share its corner row with the next, or a ring that
-- doesn't close: a gap in the rail's line where nothing catches.
test("one edge per straight run of the rail, end to end round the ring, closed", function()
	local runs = 0
	for _, entry in K.Ring.Edges do
		runs += #entry.Rail - 1
	end
	truthy(runs > 0 and #edges == runs, "edges " .. #edges .. " for " .. runs .. " runs")
	truthy(#outline == runs, "the outline has " .. #outline .. " points for " .. runs .. " runs")
	for i, e in edges do
		local nxt = edges[i % #edges + 1]
		local x, y = Edge.toPlan(e, e.a1, 0, 0)
		near(x, nxt.x, e.name .. "'s end x")
		near(y, nxt.y, e.name .. "'s end y")
	end
end)

-- Catches an outward direction turned inward (the ring's winding misread): every catch would face into GUST.
test("every edge's outward direction leads away from GUST's axis, square to its run", function()
	for _, e in edges do
		local _, o = Edge.toLocal(e, AXIS.x, AXIS.y, 0)
		truthy(o < 0, e.name .. ": GUST's axis is out past it (" .. o .. ")")
		near(e.ux * e.nx + e.uy * e.ny, 0, e.name .. ": along and out are not square")
		near(e.nx * e.nx + e.ny * e.ny, 1, e.name .. ": out is not a unit")
	end
end)

-- the distance from GUST's axis to the rail's line along direction (dx, dy), by the rays' crossing with each run: an
-- oracle for UpdraftEdge.inside that shares nothing with it
local function railAlong(dx: number, dy: number): number
	local best = math.huge
	for i, a in outline do
		local b = outline[i % #outline + 1]
		local ex, ey = b.x - a.x, b.y - a.y
		local den = dx * ey - dy * ex
		if math.abs(den) > TOL then
			local wx, wy = a.x - AXIS.x, a.y - AXIS.y
			local t = (wx * ey - wy * ex) / den
			local s = (wx * dy - wy * dx) / den
			if t > 0 and s >= 0 and s <= 1 then
				best = math.min(best, t)
			end
		end
	end
	return best
end

-- Catches a root inside the rail read as outside it (a walker on the ring, in J or on the court caught) or one past
-- the rail read as inside (a jump over it let go): every direction round GUST's axis, just inside and just outside.
test("inside the rail's line is spared on every edge, past it on none, all round", function()
	local steps = 720
	local margin = K.BodyHalf
	for k = 0, steps - 1 do
		local ang = 2 * math.pi * k / steps
		local dx, dy = math.cos(ang), math.sin(ang)
		local r = railAlong(dx, dy)
		truthy(r < math.huge, "no rail at " .. k)
		for _, f in { 0, 0.25, 0.5, 0.75 } do
			local x, y = AXIS.x + dx * (r * f), AXIS.y + dy * (r * f)
			truthy(Edge.inside(outline, x, y), "a point " .. r * f .. " out from the axis at " .. k .. " is outside")
		end
		local ix, iy = AXIS.x + dx * (r - margin), AXIS.y + dy * (r - margin)
		local ox, oy = AXIS.x + dx * (r + margin), AXIS.y + dy * (r + margin)
		truthy(Edge.inside(outline, ix, iy), "just inside the rail at " .. k .. " reads outside")
		truthy(not Edge.inside(outline, ox, oy), "just past the rail at " .. k .. " reads inside")
		for _, e in edges do
			truthy(Edge.spares(e, ix, iy, e.floor), e.name .. " catches inside the rail at " .. k)
			truthy(not Edge.spares(e, ox, oy, e.floor), e.name .. " spares past the rail at " .. k)
		end
	end
end)

-- Catches a set-down floor under the eave (a body set down inside the eave's slope) or a guard under its floor.
test("each edge's floor is the higher of its two rows' and its guard stands over it", function()
	local i = 0
	for _, entry in K.Ring.Edges do
		for j = 1, #entry.Rail - 1 do
			i += 1
			local e, p, q = edges[i], entry.Rail[j], entry.Rail[j + 1]
			near(e.floor, math.max(p[4], q[4]), e.name .. "'s floor")
			near(e.guardTop, math.max(p[3], q[3]), e.name .. "'s guard top")
			truthy(e.guardTop > e.floor, e.name .. ": its guard's top is not over its floor")
			near(e.ceil, Kit.Plan.Z_DECK_TOP, e.name .. "'s ceil (J's roof)")
			near(e.outer, K.Ring.RailT / 2, e.name .. "'s outer face")
		end
	end
end)

-- Catches a spared box lost or with its fields misread on the way to the edges: an opening through the rail (a bay's)
-- would still catch.
test("an entry's spared box spares its edges inside it and nothing outside it", function()
	local ring = table.clone(K.Ring)
	local entries = table.clone(ring.Edges)
	local first = table.clone(entries[1])
	local p: { number }, q: { number } = first.Rail[1], first.Rail[2]
	local cx, cy = (p[1] + q[1]) / 2, (p[2] + q[2]) / 2
	local half = K.BandOut
	first.Spared = { { cx - half, cy - half, p[4] - half, cx + half, cy + half, p[3] + half } }
	entries[1] = first
	ring.Edges = entries
	local spared = Ring.edges(ring, OWNER)
	local e = spared[1]
	local x, y = Edge.toPlan(e, e.a1 / 2, K.BandOut / 2, 0)
	truthy(Edge.spares(e, x, y, e.floor), "a root in the box past the rail is caught")
	truthy(not Edge.spares(e, x, y, p[3] + 2 * half), "a root over the box is spared")
	local last = spared[#spared]
	truthy(#last.spared == 0, "another entry's edge took the box")
end)

-- Catches a sign or a swapped axis in the edge's frame: a carry's points and velocities would land off the curve.
test("plan and edge terms round trip, points and vectors, on every edge", function()
	for _, e in edges do
		local a, o, h = Edge.toLocal(e, e.x + 3, e.y - 7, e.floor + 2)
		local x, y, z = Edge.toPlan(e, a, o, h)
		near(x, e.x + 3, e.name .. " x")
		near(y, e.y - 7, e.name .. " y")
		near(z, e.floor + 2, e.name .. " z")
		local va, vo, vh = Edge.vecLocal(e, 5, -2, 1)
		local dx, dy, dz = Edge.vecPlan(e, va, vo, vh)
		near(dx, 5, e.name .. " dx")
		near(dy, -2, e.name .. " dy")
		near(dz, 1, e.name .. " dz")
		local _, out = Edge.vecLocal(e, e.nx, e.ny, 0)
		near(out, 1, e.name .. ": its outward direction is not o")
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("updraft_ring: " .. table.concat(failed, ", "))
end
