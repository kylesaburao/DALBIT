-- Offline tests for the updraft (brief 30: the pure module studio/player/client/UpdraftRules.luau and its names,
-- UpdraftNames, on the repo's Plan, SkyGardenPlan and Kit.Updraft). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/updraft.luau kit studio/npc/tests/kit.luau
-- (Kit's source and the stubs' host are its arguments, loaded by kit_arg.luau beside this file with
-- studio/build/Plan.luau as its Plan). It prints one line per test, the carries' measured peaks and times, and the
-- totals; it exits with an error when a test fails. A root's place is given in each edge owner's terms; the tests
-- give the same plan point to both (the building frame at today's identity) except the frame's own test, which turns
-- and raises it (studio/build/BuildingFrame.luau).
-- The avatar's numbers are the tests' own: Roblox's defaults for an R15 (HipHeight 2 and a 2-stud root, so the root
-- stands 3 over the feet; a 7.2-stud jump under 196.2 gravity; a 16 walk), the sprint Kit.Player's scale of it.
local Kit = require("./kit_arg").load(...)
local SkyGardenPlan = require("../../context/SkyGardenPlan")
local Rules = require("../client/UpdraftRules")
local BuildingFrame = require("../../build/BuildingFrame")
local Names = require("../client/UpdraftNames")
local Limiter = require("../../services/ReplicatedStorage/DalbitShared/Limiter")
local SayOnce = require("../../services/ReplicatedStorage/DalbitShared/SayOnce")

local Plan = Kit.Plan
local K = Kit.Updraft
local ROOT_UP = 3
local GRAVITY = 196.2
local JUMP_V = math.sqrt(2 * GRAVITY * 7.2)
local WALK = 16
local SPRINT = WALK * Kit.Player.SprintScale
local DistrictPlan = require("../../context/DistrictPlan")
local NET_BOTTOM = DistrictPlan.GROUND_Z + DistrictPlan.REACH -- the server's: the district's reach over the street
local OWNER = Rules.Owner
-- one plan for both owners (the building frame at the identity): the net's bottom and a root's place in each
local NET_BOTTOMS = { [OWNER.Building] = NET_BOTTOM, [OWNER.SkyGarden] = NET_BOTTOM }
local function both(x: number, y: number, z: number): Rules.Places
	return { [OWNER.Building] = { x, y, z }, [OWNER.SkyGarden] = { x, y, z } }
end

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

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

local function near(a: number, b: number, what: string, tol: number?)
	if math.abs(a - b) > (tol or 1e-9) then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

-- the edges as without the walls (Kit.Room not built: today's catch), which the tests run on, and with them (F6)
local roomOff, roomOn = table.clone(Kit.Room), table.clone(Kit.Room)
roomOff.Built = false
roomOn.Built = true
local edges = Rules.edges(Plan, Kit.Detail, SkyGardenPlan, K, roomOff)
local walled = Rules.edges(Plan, Kit.Detail, SkyGardenPlan, K, roomOn)
local pieces = Rules.pieces(Plan, Kit.Detail, SkyGardenPlan, Kit.Room)
local byName = {}
for _, e in edges do
	byName[e.name] = e
end
local south, north = byName.PortalSouth, byName.PortalNorth
local walledBy = {}
for _, e in walled do
	walledBy[e.name] = e
end
local wSouth, wNorth = walledBy.PortalSouth, walledBy.PortalNorth
local deck, sgSouth, sgEast = byName.ObservationDeck, byName.SkyGardenSouth, byName.SkyGardenEast

-- a plan point in front of edge e: a along, o out, h up
local function at(e, a, o, h)
	return Rules.toPlan(e, a, o, h)
end
local function zone(x, y, z)
	return Rules.zoneOf(edges, K, both(x, y, z), NET_BOTTOMS, ROOT_UP)
end
local function trigger(e)
	return e.outer + K.BodyHalf
end

-- ---------------------------------------------------------------- the edges
test("six edges: the portal's two ends and the Sky Garden's four sides", function()
	near(#edges, 6, "edges")
	for _, n in { "PortalSouth", "PortalNorth", "SkyGardenSouth", "SkyGardenNorth", "ObservationDeck", "SkyGardenEast" } do
		truthy(byName[n], "no edge " .. n)
	end
end)

test("the portal ends: the balustrade's line, outward, span, floor, guard, ceiling, lean rail", function()
	near(south.line, Plan.BALUSTRADE_INSET, "south line")
	near(north.line, Plan.PLATE - Plan.BALUSTRADE_INSET, "north line")
	near(south.out, -1, "south outward is -y")
	near(north.out, 1, "north outward is +y")
	for _, e in { south, north } do
		near(e.a0, Plan.INT_X, e.name .. " a0")
		near(e.a1, Plan.PORTAL_X1, e.name .. " a1")
		near(e.floor, Plan.Z_MAIN, e.name .. " floor")
		near(e.guardTop - e.floor, Plan.BALUSTRADE_H, e.name .. " guard")
		near(e.ceil, Plan.Z_SOFFIT, e.name .. " ceil")
		near(e.outer, Kit.Detail.SHOE_D / 2, e.name .. " outer: the shoe's face")
		local r = Plan.LEAN_RAILS[1]
		near(e.inner, r[4] - r[2], e.name .. " inner: the lean rail's depth")
		near(e.slab, Plan.BALUSTRADE_INSET, e.name .. " slab edge: the plate edge")
	end
end)

test("the Sky Garden: the guard ring's centre line, the deck a step on the sides it reaches", function()
	local g = SkyGardenPlan.GUARD
	local D = SkyGardenPlan.DECK
	near(deck.line, g.rect[1] + g.shoe / 2, "deck line")
	near(deck.out, -1, "deck outward is -x (west)")
	for _, e in { deck, sgSouth, sgEast, byName.SkyGardenNorth } do
		near(e.floor, SkyGardenPlan.Z, e.name .. " floor: the garden's")
	end
	-- the floor under a set-down: the deck's top on the deck, the garden's floor on the paving
	near(Rules.floorAt(deck, K, 120), D.rise, "the observation deck's floor")
	near(Rules.floorAt(sgSouth, K, (D.rect[1] + D.rect[3]) / 2), D.rise, "the south side over the deck")
	near(Rules.floorAt(sgSouth, K, 120), 0, "the south side on the paving")
	near(Rules.floorAt(byName.SkyGardenNorth, K, 120), 0, "the north side on the paving")
	near(Rules.floorAt(sgEast, K, 120), 0, "the east side is the garden's floor")
	near(Rules.floorAt(south, K, 170), 0, "the portal has no step")
	near(sgEast.line, g.rect[3] - g.shoe / 2, "east line")
	for _, e in { deck, sgSouth, sgEast, byName.SkyGardenNorth } do
		near(e.guardTop, SkyGardenPlan.Z + g.top, e.name .. " guard top")
		near(e.ceil, SkyGardenPlan.CEIL, e.name .. " ceil")
		near(
			e.line + e.out * e.slab,
			if e.out < 0 then g.rect[if e.axis == "x" then 2 else 1] else g.rect[if e.axis == "x" then 4 else 3],
			e.name .. " slab edge on the rect"
		)
	end
end)

test("plan and edge terms round trip, points and vectors", function()
	for _, e in edges do
		local x, y, z = Rules.toPlan(e, 37.5, -2.25, 4.5)
		local a, o, h = Rules.toLocal(e, x, y, z)
		near(a, 37.5, e.name .. " a")
		near(o, -2.25, e.name .. " o")
		near(h, 4.5, e.name .. " h")
		local va, vo, vh = Rules.vecLocal(e, Rules.vecPlan(e, 1.5, -3, 7))
		near(va, 1.5, e.name .. " va")
		near(vo, -3, e.name .. " vo")
		near(vh, 7, e.name .. " vh")
	end
	-- outward really is away from the plate's centre
	for _, e in edges do
		local x0, y0 = Rules.toPlan(e, (e.a0 + e.a1) / 2, 0, 0)
		local x1, y1 = Rules.toPlan(e, (e.a0 + e.a1) / 2, 10, 0)
		local c = Plan.PLATE / 2
		truthy((x1 - c) ^ 2 + (y1 - c) ^ 2 > (x0 - c) ^ 2 + (y0 - c) ^ 2, e.name .. ": out leads inward")
	end
end)

-- a published child's reader, as the server writes it: its fields and its kind (UpdraftRules.CHILD)
local function childReader(q, kind: string)
	return function(k)
		return if k == Rules.CHILD then kind else q[k]
	end
end

test("published fields round trip (fromConfig): pieces, spared boxes and courts, without and with the walls", function()
	local all = table.clone(edges)
	table.move(walled, 1, #walled, #all + 1, all)
	for _, e in all do
		local readers = {}
		for _, q in e.pieces do
			table.insert(readers, childReader(q, Rules.Child.Piece))
		end
		for _, b in e.spared do
			table.insert(readers, childReader(b, Rules.Child.Spared))
		end
		for _, b in e.courts do
			table.insert(readers, childReader(b, Rules.Child.Court))
		end
		local c = Rules.fromConfig(function(k)
			return e[k]
		end, readers)
		near(#c.pieces, #e.pieces, e.name .. " pieces")
		for i, q in e.pieces do
			for _, k in Rules.PIECE do
				near(c.pieces[i][k], q[k], e.name .. " piece " .. i .. " " .. k)
			end
		end
		near(#c.spared, #e.spared, e.name .. " spared boxes")
		for i, b in e.spared do
			for _, k in Rules.SPARED do
				near(c.spared[i][k], b[k], e.name .. " spared box " .. i .. " " .. k)
			end
		end
		near(#c.courts, #e.courts, e.name .. " courts")
		for i, b in e.courts do
			for _, k in Rules.COURT do
				near(c.courts[i][k], b[k], e.name .. " court " .. i .. " " .. k)
			end
		end
		for _, k in Rules.STRINGS do
			truthy(c[k] == e[k], e.name .. " " .. k)
		end
		for _, k in Rules.NUMBERS do
			near(c[k], e[k], e.name .. " " .. k)
		end
	end
end)

-- ---------------------------------------------------------------- the zones
test("standing inside, on the rail top, or on the strip outside the glass: no zone", function()
	truthy(not zone(at(south, 170, -4, ROOT_UP)), "standing inside")
	truthy(not zone(at(south, 170, 0, Plan.BALUSTRADE_H + ROOT_UP)), "on the rail top")
	truthy(not zone(at(south, 170, south.slab - 0.05, ROOT_UP)), "on the slab's strip outside the glass")
	truthy(not zone(at(deck, 120, 0, SkyGardenPlan.GUARD.top + ROOT_UP)), "on the garden's rail")
end)

test("past the guard by a body's half: the band, the edge's own", function()
	local z = zone(at(south, 170, trigger(south) + 0.01, 8))
	truthy(z and z.kind == "Band" and z.edge == south, "just past the south end")
	z = zone(at(north, 199, 5, 12))
	truthy(z and z.kind == "Band" and z.edge == north, "north end, at the glass line")
	z = zone(at(south, south.a0 - K.BandSide + 0.5, 4, 8))
	truthy(z and z.kind == "Band", "past the span's end by less than BandSide")
	z = zone(at(deck, 120, 3, 6))
	truthy(z and z.kind == "Band" and z.edge == deck, "off the observation deck")
	z = zone(at(sgEast, 60, 3, 2))
	truthy(z and z.kind == "Band" and z.edge == sgEast, "off the garden's east side")
	truthy(not zone(at(south, 170, trigger(south) - 0.01, 8)), "not yet past")
	z = zone(at(south, 170, 6, Plan.Z_SOFFIT - Plan.Z_MAIN + 1))
	truthy(not z or z.kind ~= "Band", "over the ceiling: no band")
end)

test("the set-down point: ReturnInset inside the line, SetSide in from the span's ends", function()
	local z = zone(at(south, south.a0 - 2, 5, 8))
	near(z.ra, south.a0 + K.SetSide, "clamped along")
	near(z.ro, -K.ReturnInset, "inside the line")
	z = zone(at(deck, 1, 3, 8)) -- the south-west corner
	truthy(z ~= nil, "corner in a band")
	local x, y = Rules.toPlan(z.edge, z.ra, z.ro, 0)
	local g = SkyGardenPlan.GUARD
	truthy(x > g.rect[1] + g.shoe and y > g.rect[2] + g.shoe, "the corner's set-down inside both guards")
end)

test("the net: under the floor by NetDepth, Net within GustReach, Direct beyond", function()
	local z = zone(at(south, 170, 4, -K.NetDepth - 1))
	truthy(z and z.kind == "Net" and z.edge == south, "just under the net's top")
	z = zone(at(south, 170, 4, -K.NetDepth + 1))
	truthy(z and z.kind == "Band", "over the net's top the band holds")
	z = zone(at(south, 170, 4, -K.GustReach - 10))
	truthy(z and z.kind == "Direct", "far under: direct")
	z = zone(at(south, 170, K.NetOut + 1, -50))
	truthy(not z or z.edge ~= south, "past NetOut out: not this net")
end)

test("never inside the plate, never the street, never a dead edge", function()
	for _, p in
		{
			{ 68, 138, Plan.Z_MAIN + ROOT_UP },
			{ 82, 100, Plan.Z_LOWER + ROOT_UP },
			{ 170, 120, -500 },
			{ 1, 1, Plan.Z_LOWER + ROOT_UP },
			{ 239, 239, SkyGardenPlan.Z + ROOT_UP },
		}
	do
		truthy(not zone(p[1], p[2], p[3]), "a zone inside the plate at " .. table.concat(p, ","))
		local out = Rules.pastGuard(edges, K, both(p[1], p[2], p[3]), NET_BOTTOMS, ROOT_UP)
		truthy(not out, "out past a guard inside the plate at " .. table.concat(p, ","))
	end
	-- the street's players: their feet never over the highest head the street reaches (a body tall prop on the deck,
	-- jumping, puts the feet there); a body whose feet are over it, out there, is netted
	truthy(not zone(170, -40, NET_BOTTOM + ROOT_UP), "feet at the street's reach")
	local z = zone(170, -40, NET_BOTTOM + ROOT_UP + 1)
	truthy(z and z.kind == "Direct", "feet over the street's reach, far under the portal")
	-- a dead edge is skipped
	south.live = false
	z = zone(at(south, 170, 4, 8))
	south.live = nil
	truthy(not z or z.edge ~= south, "a dead edge took a body")
end)

test("a band beats a net: under the main floor's band, over the garden's net", function()
	local x, y, zz = at(south, 170, 4, -5)
	local z = zone(x, y, zz)
	truthy(z and z.kind == "Band" and z.edge == south, "the portal's band wins")
end)

-- ---------------------------------------------------------------- the carry
-- the carry's peaks (out past the line, the root's height and the feet's), its time and its end; checks that the feet
-- clear the guard wherever the body is over it, that the path is continuous with velocities that match its slope,
-- that it starts at the entry velocity and that it ends at rest on its set-down point
local function run(label: string, e, a0: number, o0: number, h0: number, va: number, vo: number, vh: number, kindWant)
	local x, y, z = at(e, a0, o0, h0)
	local zn = zone(x, y, z)
	truthy(zn and zn.edge == e and zn.kind == kindWant, label .. ": zone " .. tostring(zn and zn.kind))
	local path = Rules.carry(zn, K, ROOT_UP, va, vo, vh)
	local dt = 1 / 240
	local peakO, peakH = -math.huge, -math.huge
	local pa, po, ph = Rules.sample(path, 0)
	near(pa, a0, label .. " start a")
	near(po, o0, label .. " start o")
	near(ph, h0, label .. " start h")
	local _, _, _, sva, svo, svh = Rules.sample(path, 0)
	near(sva, va, label .. " start va", 1e-6)
	near(svo, vo, label .. " start vo", 1e-6)
	near(svh, math.clamp(vh, -K.EntrySpeedMax, K.EntrySpeedMax), label .. " start vh", 1e-6)
	local guard = e.guardTop - e.floor
	local minClear = math.huge
	local t = 0
	while t <= path.duration do
		local a, o, h, va1, vo1, vh1 = Rules.sample(path, t)
		peakO, peakH = math.max(peakO, o), math.max(peakH, h)
		-- continuity: no jump from the last step
		truthy(math.abs(a - pa) < 1 and math.abs(o - po) < 1 and math.abs(h - ph) < 1, label .. ": jump at t " .. t)
		-- the velocity matches the slope
		if t > dt and t < path.duration - dt then
			local a2, o2, h2 = Rules.sample(path, t + dt / 10)
			local a1, o1, h1 = Rules.sample(path, t - dt / 10)
			local s = dt / 5
			near((a2 - a1) / s, va1, label .. " va at " .. t, 0.5)
			near((o2 - o1) / s, vo1, label .. " vo at " .. t, 0.5)
			near((h2 - h1) / s, vh1, label .. " vh at " .. t, 0.5)
		end
		-- over the guard (within a body's half of its footprint) the feet clear its top
		if o < e.outer + K.BodyHalf and o > -(e.inner + K.BodyHalf) and t > 0 then
			truthy(h - ROOT_UP >= guard, label .. ": feet at " .. (h - ROOT_UP) .. " over the guard at o " .. o)
		end
		-- over a piece (within a body's half of it) the feet clear its top
		for _, q in e.pieces do
			if a > q.a0 - K.BodyHalf and a < q.a1 + K.BodyHalf and o > q.o0 - K.BodyHalf and o < q.o1 + K.BodyHalf then
				local c = e.floor + h - ROOT_UP - q.top
				minClear = math.min(minClear, c)
				truthy(c >= 0, label .. ": feet " .. c .. " into a piece at t " .. t)
			end
		end
		pa, po, ph = a, o, h
		t += dt
	end
	local a, o, h, va1, vo1, vh1 = Rules.sample(path, path.duration)
	near(o, -K.ReturnInset, label .. " ends inside the rail")
	truthy(a >= e.a0 + K.SetSide - 1e-9 and a <= e.a1 - K.SetSide + 1e-9, label .. " ends inside the span: " .. a)
	near(h, path.rh + ROOT_UP + K.SetDrop, label .. " ends just over standing")
	near(path.rh, Rules.floorAt(e, K, a), label .. " on the floor there")
	near(va1 + vo1 + vh1, 0, label .. " ends at rest", 1e-9)
	print(
		string.format(
			"      %-34s peak out %.2f past the line, root %.2f (feet %.2f) over the floor, %.2f s%s",
			label,
			peakO,
			peakH,
			peakH - ROOT_UP,
			path.duration,
			if minClear < math.huge then string.format(", feet %.2f over a piece at least", minClear) else ""
		)
	)
	return peakO, peakH, path.duration
end

-- a running jump from the floor, crossing the trigger line at the top of its arc
local function apexJump(e, v)
	return trigger(e) + 0.01, ROOT_UP + JUMP_V ^ 2 / (2 * GRAVITY), v, 0
end

test("a walking jump at the portal: out 4-6, lifted a few studs, about 2 s", function()
	local o0, h0, vo, vh = apexJump(south, WALK)
	local peakO, peakH, total = run("walk, portal south", south, 170, o0, h0, 0, vo, vh, "Band")
	truthy(peakO >= 4 and peakO <= K.OutMax, "peak out " .. peakO)
	truthy(peakH >= h0 + K.Lift - 1e-9, "lifted " .. (peakH - h0))
	near(total, K.OutTime + K.HangTime + K.BackTime, "total")
end)

test("a sprinting jump: no further out than OutMax", function()
	local o0, h0, vo, vh = apexJump(north, SPRINT)
	local peakO = run("sprint, portal north", north, 160, o0, h0, 0, vo, vh, "Band")
	truthy(peakO >= 4 and peakO <= K.OutMax + 1e-9, "peak out " .. peakO)
end)

test("a jump off the rail top, rising: caught, held under a few studs' lift", function()
	local o0, h0 = trigger(south) + 0.01, Plan.BALUSTRADE_H + ROOT_UP
	local _, peakH = run("rail top, rising, portal south", south, 150, o0, h0, 0, WALK, JUMP_V, "Band")
	truthy(peakH - h0 < JUMP_V ^ 2 / (2 * GRAVITY), "lifted no higher than the jump would have gone")
end)

test("a diagonal sprint off the deck and a falling body at the garden's east side", function()
	local o0, h0 = trigger(deck) + 0.01, SkyGardenPlan.GUARD.top - SkyGardenPlan.DECK.rise + ROOT_UP
	run("diagonal sprint, observation deck", deck, 230, o0, h0, SPRINT * 0.7, SPRINT * 0.7, 10, "Band")
	run("falling past, garden east", sgEast, 100, 3, -3, 0, 2, -40, "Band")
end)

test("the net's gust: up from under the floor, off the slab's edge, set down", function()
	-- a body just past the trigger, falling, under the net's top: it must stand off the slab's edge before its head
	-- reaches the floor's underside
	local e = south
	local o0, h0 = trigger(e) + 0.01, -K.NetDepth - 1
	local x, y, z = at(e, 170, o0, h0)
	local zn = zone(x, y, z)
	truthy(zn and zn.kind == "Net", "in the net")
	local path = Rules.carry(zn, K, ROOT_UP, 0, 0, -60)
	local head = Plan.AVATAR_H - ROOT_UP
	local slabBottom = Plan.Z_LOWER_CEIL - Plan.Z_MAIN
	local t = 0
	while t <= path.duration do
		local _, o, h = Rules.sample(path, t)
		if h + head > slabBottom and h - ROOT_UP < 0 then
			truthy(o >= e.slab + K.BodyHalf, "into the slab at t " .. t .. ": o " .. o .. " h " .. h)
		end
		t += 1 / 240
	end
	truthy(path.duration <= K.NetRiseMax + K.NetHang + K.BackTime + 1e-9, "net gust's time")
	run("net gust, portal south", e, 170, trigger(e) + 3, -K.NetDepth - 20, 0, 5, -90, "Net")
end)

test(
	"the pieces by the edges: the portal's telescopes and the deck's telescopes and plates, not the loungers",
	function()
		local function count(e)
			return #e.pieces
		end
		near(count(wSouth), 1, "the south end's telescope outside the gate")
		near(count(wNorth), 1, "the north end's telescope outside the gate")
		near(count(deck), #SkyGardenPlan.SCOPES + #SkyGardenPlan.PLATES, "the deck's telescopes and plates")
		near(count(sgEast), 0, "nothing by the east side")
		for _, e in { south, north } do
			truthy(e.clearTop > e.guardTop, e.name .. ": a telescope stands over the guard's top")
		end
	end
)

test("no set-down point puts a body in any piece, along every edge", function()
	local checked = 0
	for _, e in edges do
		local a = e.a0 - K.BandSide
		while a <= e.a1 + K.BandSide do
			local ra, ro, rh = Rules.returnPoint(e, K, a)
			truthy(ra >= e.a0 + K.SetSide - 1e-9 and ra <= e.a1 - K.SetSide + 1e-9, e.name .. ": off the span at " .. a)
			local x0, y0 = Rules.toPlan(e, ra - K.BodyHalf, ro - K.BodyHalf, 0)
			local x1, y1 = Rules.toPlan(e, ra + K.BodyHalf, ro + K.BodyHalf, 0)
			local bx0, by0, bx1, by1 = math.min(x0, x1), math.min(y0, y1), math.max(x0, x1), math.max(y0, y1)
			for _, p in pieces do
				local hit = bx0 < p.x1 and bx1 > p.x0 and by0 < p.y1 and by1 > p.y0
				truthy(not hit or p.owner ~= e.owner, e.name .. ": a body set down at " .. ra .. " stands in a piece")
			end
			near(rh, Rules.floorAt(e, K, ra), e.name .. ": the floor there")
			checked += 1
			a += 0.25
		end
	end
	print(string.format("      %d set-down points checked", checked))
end)

test("the corridor ends' opening: no telescope piece inside the gate, each lean rail ends at LeanRailEnd", function()
	local R = Kit.Room
	local want = 0
	for _, t in Plan.TELESCOPES do
		if not (R.Gate[1] <= t[1] and t[1] <= R.Gate[2]) then
			want += 1
		end
	end
	truthy(want < #Plan.TELESCOPES, "the plan has a telescope inside the gate")
	local buildingPieces = 0
	for _, p in pieces do
		if p.owner == OWNER.Building then
			buildingPieces += 1
		end
	end
	local loungers = #Plan.LOUNGER_ROWS * #Plan.LOUNGER_X
	near(buildingPieces - loungers, want, "telescope pieces: those outside the gate")
	truthy(Rules.inGate(R, R.Gate[1]) and not Rules.inGate(R, R.Gate[1] - 1), "inGate's bounds")
	for i, r in Rules.leanRails(Plan, R) do
		near(r[3], math.min(Plan.LEAN_RAILS[i][3], R.LeanRailEnd), "rail " .. i .. " east end")
		near(r[1], Plan.LEAN_RAILS[i][1], "rail " .. i .. " west end")
	end
	truthy(R.LeanRailEnd < Plan.LEAN_RAILS[1][3], "the rail is shortened")
	local synthetic =
		{ LEAN_RAILS = { { R.LeanRailEnd, 1, R.LeanRailEnd + 5, 2 }, { R.LeanRailEnd - 5, 3, R.LeanRailEnd + 5, 4 } } }
	local kept = Rules.leanRails(synthetic, R)
	near(#kept, 1, "a rail wholly east of LeanRailEnd is left out")
	near(kept[1][3], R.LeanRailEnd, "the straddling rail is clamped")
end)

test("without the room's walls (Built false) the telescopes and the lean rails are uncut", function()
	local open = table.clone(Kit.Room)
	open.Built = false
	truthy(not Rules.inGate(open, open.Gate[1]), "nothing is inside the gate")
	local buildingPieces = 0
	for _, p in Rules.pieces(Plan, Kit.Detail, SkyGardenPlan, open) do
		if p.owner == OWNER.Building then
			buildingPieces += 1
		end
	end
	near(buildingPieces, #Plan.TELESCOPES + #Plan.LOUNGER_ROWS * #Plan.LOUNGER_X, "every telescope has its piece")
	local rails = Rules.leanRails(Plan, open)
	near(#rails, #Plan.LEAN_RAILS, "every lean rail is kept")
	for i, r in rails do
		for j = 1, 4 do
			near(r[j], Plan.LEAN_RAILS[i][j], "rail " .. i .. " value " .. j, 0)
		end
	end
end)

test("a jump straight at a telescope is set down beside it, over it at a clear height", function()
	local t = Plan.TELESCOPES[1]
	local o0, h0, vo, vh = trigger(south) + 0.01, ROOT_UP + JUMP_V ^ 2 / (2 * GRAVITY), WALK, 0
	run("walk at a telescope, portal south", south, t[1], o0, h0, 0, vo, vh, "Band")
	local d = SkyGardenPlan.SCOPES[1]
	run(
		"walk at a telescope, observation deck",
		deck,
		d[2],
		trigger(deck) + 0.01,
		SkyGardenPlan.GUARD.top + ROOT_UP,
		0,
		WALK,
		0,
		"Band"
	)
end)

test(
	"the published Configuration's name is not the client script's (both under ReplicatedStorage.DalbitPlayer)",
	function()
		truthy(K.Config ~= "Updraft", "Kit.Updraft.Config clashes with the client script Updraft")
	end
)

test("the descent starts inside the guard's inner pieces on every edge (ReturnInset past them)", function()
	for _, e in edges do
		truthy(K.ReturnInset > e.inner + K.BodyHalf, e.name .. ": ReturnInset inside its pieces")
	end
	truthy(K.BandOut > K.OutMax, "the band reaches past the carry's furthest out")
	truthy(K.NetGrace > K.NetRiseMax, "the server waits past the gust's rise")
	truthy(K.GustReach <= K.NetOut, "a gust reaches no further than the net")
end)

-- ---------------------------------------------------------------- the sound and the streaks
test("the gust's sound: swells over the rise, rises in pitch, fades to nothing at the end", function()
	local g = Rules.gust("Band", K)
	near(g.total, K.OutTime + K.HangTime + K.BackTime, "band gust total")
	local v0, p0 = Rules.envelope(g, K, 0)
	near(v0, 0, "silent at the start")
	near(p0, K.SoundPitchFrom, "low at the start")
	local v1, p1 = Rules.envelope(g, K, g.rise)
	near(v1, 1, "full at the rise's end")
	near(p1, K.SoundPitchTo, "high at the rise's end")
	near((Rules.envelope(g, K, g.total)), 0, "silent at the end")
	near((Rules.envelope(g, K, g.total - g.fade / 2)), 0.5, "half way down the fade")
	truthy(Rules.gust("Net", K).total > Rules.gust("Direct", K).total, "a direct set-down's gust is short")
end)

test("one announcement per carry: a Direct set-down announces, a second within its gust doesn't", function()
	local s = { busyUntil = 0 }
	truthy(Rules.announce(s, "Direct", 10, K), "the first Direct set-down's gust")
	local g = Rules.gust("Direct", K)
	truthy(not Rules.announce(s, "Direct", 10 + g.total / 2, K), "a repeat within its gust")
	truthy(not Rules.announce(s, "Net", 10 + g.total / 2, K), "the scan's late sight of the same fall")
	truthy(Rules.announce(s, "Band", 10 + g.total, K), "the next carry")
	near(s.busyUntil, 10 + g.total + Rules.gust("Band", K).total, "its end")
end)

-- ---------------------------------------------------------------- a client's Direct request (F6-04)
local VERDICT = Rules.Verdict
-- whether a root out past edge e's guard, on its set-down row, or standing well inside is out or on a row
local function outside(e)
	local x, y, z = Rules.toPlan(e, (e.a0 + e.a1) / 2, K.BandOut * 2, ROOT_UP)
	return Rules.pastGuard(edges, K, both(x, y, z), NET_BOTTOMS, ROOT_UP)
end
local function onRow(e)
	local ra, ro, rh = Rules.returnPoint(e, K, (e.a0 + e.a1) / 2)
	local x, y, z = Rules.toPlan(e, ra, ro, rh + ROOT_UP)
	return Rules.atRow(edges, K, both(x, y, z), ROOT_UP)
end
local function inside(e)
	local x, y, z = Rules.toPlan(e, (e.a0 + e.a1) / 2, -K.ReturnInset * 4, ROOT_UP)
	return Rules.pastGuard(edges, K, both(x, y, z), NET_BOTTOMS, ROOT_UP), Rules.atRow(edges, K, both(x, y, z), ROOT_UP)
end

test("the request's places: out past every guard, on every set-down row, neither well inside", function()
	for _, e in edges do
		truthy(outside(e), e.name .. ": out past the guard")
		truthy(onRow(e), e.name .. ": on its set-down row")
		local out, row = inside(e)
		truthy(not out and not row, e.name .. ": well inside is neither")
	end
	local ra, ro, rh = Rules.returnPoint(south, K, (south.a0 + south.a1) / 2)
	local x, y, z = Rules.toPlan(south, ra, ro, rh + ROOT_UP + K.RowSlack * 2)
	truthy(not Rules.atRow(edges, K, both(x, y, z), ROOT_UP), "a body high over the row is not on it")
end)

test("a request with no fall seen past a guard is refused", function()
	local s: Rules.Announcements = { busyUntil = 0, requested = 10 }
	truthy(Rules.settle(s, false, true, 10, K) == nil, "standing on the row, never out: waits for a late sight")
	truthy(Rules.settle(s, false, true, 10 + K.NetLatency * 2, K) == VERDICT.Unseen, "still never out: Unseen")
	truthy(s.requested == nil, "the request is spent")
	truthy(Rules.settle(s, false, true, 10 + K.NetLatency * 3, K) == nil, "nothing pending after")
end)

test("a request after a seen set-down plays once; a second for the same set-down is refused", function()
	local s: Rules.Announcements = { busyUntil = 0 }
	truthy(Rules.settle(s, true, false, 10, K) == nil, "a scan sees the fall out past the guard")
	near(s.outAt :: number, 10, "marked out")
	s.requested = 10 + K.Scan / 2
	truthy(Rules.settle(s, false, false, 10 + K.Scan, K) == nil, "waits while the set-down hasn't replicated")
	truthy(Rules.settle(s, false, true, 10 + 2 * K.Scan, K) == VERDICT.Play, "the row seen: Play")
	truthy(Rules.announce(s, "Direct", 10 + 2 * K.Scan, K), "its gust announced")
	truthy(s.outAt == nil and s.requested == nil, "the announcement spends the record")
	local later = 10 + 2 * K.Scan + Rules.gust("Direct", K).total
	s.requested = later
	truthy(Rules.settle(s, false, true, later, K) == nil, "a replay for the same set-down: not played")
	truthy(Rules.settle(s, false, true, later + K.NetLatency * 2, K) == VERDICT.Unseen, "and refused: Unseen")
end)

test("a request too long after the fall, or never set down, is refused; one the scan announced is covered", function()
	local s: Rules.Announcements = { busyUntil = 0 }
	Rules.settle(s, true, false, 10, K)
	local late = 10 + K.SetDownWindow * 2
	s.requested = late
	truthy(Rules.settle(s, false, true, late, K) == nil, "past SetDownWindow: not played")
	truthy(Rules.settle(s, false, true, late + K.NetLatency * 2, K) == VERDICT.Unseen, "past SetDownWindow: Unseen")
	Rules.settle(s, true, false, 20, K)
	s.requested = 20 + K.Scan
	truthy(Rules.settle(s, false, false, 20 + K.Scan + K.NetLatency / 2, K) == nil, "still waiting for the row")
	truthy(
		Rules.settle(s, false, false, 20 + K.Scan + K.NetLatency * 2, K) == VERDICT.NotSetDown,
		"no row within NetLatency: NotSetDown"
	)
	local c: Rules.Announcements = { busyUntil = 0 }
	Rules.settle(c, true, false, 30, K)
	truthy(Rules.announce(c, "Direct", 30 + K.Scan, K), "the scan saw the net itself and announced")
	truthy(not Rules.settle(c, true, false, 30 + 2 * K.Scan, K), "no outAt marked while its gust runs")
	truthy(c.outAt == nil, "out during the gust leaves no record")
	c.requested = 30 + 2 * K.Scan
	truthy(Rules.settle(c, false, true, 30 + 3 * K.Scan, K) == VERDICT.Covered, "the late request: Covered")
	truthy(c.requested == nil, "and spent")
end)

-- Catches a row seen only before the request lands (TestPlace's walk-off from the W steps: the set-down replicated
-- before the GustRequest, and the body walked on off the row before the next scan), which was refused NotSetDown.
test("a set-down row seen just before the request lands plays; one before the fall, or too early, does not", function()
	local s: Rules.Announcements = { busyUntil = 0 }
	Rules.settle(s, true, false, 10, K)
	truthy(Rules.settle(s, false, true, 10 + K.Scan, K) == nil, "the row seen with no request yet")
	s.requested = 10 + K.Scan * 1.5
	truthy(Rules.settle(s, false, false, 10 + K.Scan * 2, K) == VERDICT.Play, "walked on off the row: still Play")
	-- a row seen before the body went out is not this set-down's
	local b: Rules.Announcements = { busyUntil = 0 }
	Rules.settle(b, false, true, 20, K)
	Rules.settle(b, true, false, 20 + K.Scan, K)
	b.requested = 20 + K.Scan * 1.5
	truthy(Rules.settle(b, false, false, 20 + K.Scan * 2, K) == nil, "a row before the fall: waits")
	truthy(
		Rules.settle(b, false, false, 20 + K.Scan * 2 + K.NetLatency * 2, K) == VERDICT.NotSetDown,
		"a row before the fall: NotSetDown"
	)
	-- a row seen more than NetLatency before the request is not its set-down's (the fall still inside SetDownWindow)
	local e: Rules.Announcements = { busyUntil = 0 }
	Rules.settle(e, true, false, 30, K)
	Rules.settle(e, false, true, 30 + K.Scan / 4, K)
	local asked = 30 + K.NetLatency + K.Scan / 2
	e.requested = asked
	truthy(Rules.settle(e, false, false, asked, K) == nil, "a row long before the request: waits")
	truthy(
		Rules.settle(e, false, false, asked + K.NetLatency * 2, K) == VERDICT.NotSetDown,
		"a row long before the request: NotSetDown"
	)
end)

test(
	"the request's limiter: one per GustRequestGap per player, the gap a Direct gust's length; forget clears",
	function()
		near(K.GustRequestGap, Rules.gust("Direct", K).total, "the gap is a Direct gust's length")
		near(K.SetDownWindow, K.Scan + K.NetLatency, "the window: a scan and a round trip")
		local said = {}
		local limiter = Limiter.new(
			{ [K.GustRequest] = K.GustRequestGap },
			SayOnce.new(function(m: string)
				table.insert(said, m)
			end)
		)
		local a, b = {}, {}
		truthy(limiter.allow(a, K.GustRequest, 10), "the first")
		truthy(not limiter.allow(a, K.GustRequest, 10 + K.GustRequestGap / 2), "inside the gap")
		truthy(limiter.allow(b, K.GustRequest, 10 + K.GustRequestGap / 2), "another player's own")
		truthy(limiter.allow(a, K.GustRequest, 10 + K.GustRequestGap), "after the gap")
		limiter.forget(a)
		truthy(limiter.allow(a, K.GustRequest, 10 + K.GustRequestGap * 1.5), "forget clears the record")
		truthy(#said == 0, "no warning for a known act")
	end
)

test("a streak fades in and out, faint at its most", function()
	local r0, t0 = Rules.streak(0, K)
	near(r0, 0, "starts at its base")
	near(t0, 1, "invisible at birth")
	local _, tm = Rules.streak(K.StreakLife / 2, K)
	near(tm, K.StreakTransparency, "faint mid-life")
	local rl, tl = Rules.streak(K.StreakLife, K)
	near(rl, K.StreakSpeed * K.StreakLife, "risen")
	near(tl, 1, "gone at the end", 1e-9)
end)

test(
	"names: UpdraftNames' (Attr, Class, Instance) and UpdraftRules' tables frozen; the owners Kit.Updraft's keys",
	function()
		truthy(table.isfrozen(Names), "UpdraftNames frozen")
		for what, t in
			{
				Attr = Names.Attr,
				Class = Names.Class,
				Instance = Names.Instance,
				Kind = Rules.Kind,
				Child = Rules.Child,
			}
		do
			truthy(table.isfrozen(t), what .. " frozen")
			for k, v in t do
				truthy(v == k, what .. "." .. k .. " is its key")
			end
		end
		truthy(table.isfrozen(Rules.Owner) and table.isfrozen(Rules.Axis), "Owner and Axis frozen")
		for _, key in Rules.Owner do
			truthy(type(K[key]) == "string", "Kit.Updraft." .. key .. " names an owner's path")
		end
		for _, e in edges do
			truthy(table.find({ Rules.Axis.X, Rules.Axis.Y }, e.axis) ~= nil, e.name .. ": an Axis")
			truthy(K[e.owner] ~= nil, e.name .. ": an Owner")
		end
	end
)

-- ---------------------------------------------------------------- the building frame, turned and raised
-- The scripts place a world point in each owner's terms: the Building's through the building frame, the Sky Garden's by
-- Kit.world's inverse (x, -z, y - Kit.Y0), and the net's bottom (a site height) likewise. With the frame turned and
-- raised (the move's: plate (68, 134) on site (1460.116, 231.491), yaw -30.928, y0 12), a root past a portal end,
-- given in the frame's world, still finds that end's zone, and a root past the Sky Garden still finds the garden's.
local MOVE: BuildingFrame.Frame =
	{ plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -30.928, y0 = 12 }
local function placed(frame: BuildingFrame.Frame, wx: number, wy: number, wz: number): Rules.Places
	local bx, by, bz = BuildingFrame.worldToPlate(frame, wx, wy, wz)
	return { [OWNER.Building] = { bx, by, bz }, [OWNER.SkyGarden] = { wx, -wz, wy - Kit.Y0 } }
end
local function bottoms(frame: BuildingFrame.Frame): Rules.Heights
	local _, _, bz = BuildingFrame.worldToPlate(frame, 0, Kit.Y0 + NET_BOTTOM, 0)
	return { [OWNER.Building] = bz, [OWNER.SkyGarden] = NET_BOTTOM }
end

test(
	"a turned, raised building frame: each edge reads its own owner's place, and at the identity nothing moves",
	function()
		local x, y, z = at(south, (south.a0 + south.a1) / 2, trigger(south) + 1, ROOT_UP)
		local want = zone(x, y, z) :: Rules.Zone
		truthy(want and want.edge == south and want.kind == "Band", "the plan point is in the south end's band")
		local got =
			Rules.zoneOf(edges, K, placed(MOVE, BuildingFrame.plateToWorld(MOVE, x, y, z)), bottoms(MOVE), ROOT_UP)
		truthy(got and got.edge == south and got.kind == want.kind, "turned: the portal's world point finds its end")
		local g = got :: Rules.Zone
		near(g.a, want.a, "along", 1e-9)
		near(g.o, want.o, "out", 1e-9)
		near(g.h, want.h, "up", 1e-9)
		near(
			bottoms(MOVE)[OWNER.Building],
			Kit.Y0 + NET_BOTTOM - MOVE.y0,
			"the net's bottom in the raised plate's terms"
		)
		-- the Sky Garden's root stands where Kit.world puts it, whatever the frame
		local gx, gy, gz = at(sgSouth, (sgSouth.a0 + sgSouth.a1) / 2, trigger(sgSouth) + 1, ROOT_UP)
		local gwant = zone(gx, gy, gz) :: Rules.Zone
		truthy(gwant and gwant.edge == sgSouth, "the plan point is past the garden's south side")
		local ggot = Rules.zoneOf(edges, K, placed(MOVE, gx, Kit.Y0 + gz, -gy), bottoms(MOVE), ROOT_UP)
		truthy(ggot and ggot.edge == sgSouth and ggot.kind == gwant.kind, "turned: the garden's root finds its side")
		near((ggot :: Rules.Zone).o, gwant.o, "the garden's out, unchanged", 0)
		-- at the identity frame both owners read the site's numbers exactly
		local identity: BuildingFrame.Frame = { plateX = 0, plateY = 0, siteX = 0, siteY = 0, yaw = 0, y0 = Kit.Y0 }
		local p = placed(identity, x, Kit.Y0 + z, -y)
		for i = 1, 3 do
			truthy(p[OWNER.Building][i] == p[OWNER.SkyGarden][i], "identity: the same number, component " .. i)
		end
		truthy(bottoms(identity)[OWNER.Building] == NET_BOTTOM, "identity: the same net bottom")
	end
)

-- ---------------------------------------------------------------- the walls built (F6)
-- With the walls built (Kit.Room) a portal end catches only a root under the deck's top (Kit.Room.Deck.Boards') and
-- never one inside the sitting steps' boxes (Kit.Room.KeepOut.StepsW, StepsN, plate terms): a body on the deck, the
-- steps or over them stays where it is; one on the open slab past the steps, or falling past the deck, is carried
-- back as without the walls (the tests above).
local R = Kit.Room
local ST = R.Steps
local DECK_TOP = R.Deck.Boards[2]
local SEATED_UP = ROOT_UP / 2 -- a seated body's root over its seat: the tests' own, under a standing one's
-- the portal ends alone, with and without the walls: the tests give one plan point to both owners, so a point by
-- the portal also stands under the Sky Garden, whose net is not the portal's
local ENDS, ENDS_TODAY = { wSouth, wNorth }, { south, north }
local function zoneIn(list, x: number, y: number, z: number)
	return Rules.zoneOf(list, K, both(x, y, z), NET_BOTTOMS, ROOT_UP)
end
local function pastIn(list, x: number, y: number, z: number): boolean
	return Rules.pastGuard(list, K, both(x, y, z), NET_BOTTOMS, ROOT_UP)
end
local function sameZone(got, want, what: string)
	truthy(got ~= nil and want ~= nil, what .. ": caught both ways")
	truthy(got.kind == want.kind and got.edge.name == want.edge.name, what .. ": the same kind and edge")
	for _, k in { "a", "o", "h", "ra", "ro", "rh", "dist" } do
		near(got[k], want[k], what .. " " .. k)
	end
end
-- a root standing (or seated, up) on tier i of a face's steps (0: the slab they stand on, past the first riser),
-- mid-tread: the north face mid-run, the west face past the portal's north end
local function onTier(face: string, i: number, up: number): (number, number, number)
	local d = (ST.Tiers + 0.5 - i) * ST.Tread
	local z = ST.Base + ST.Rise * i + up
	if face == "north" then
		return (ST.NorthRun[1] + ST.NorthRun[2]) / 2, Plan.PLATE + d, z
	end
	return -d, Plan.PLATE + ST.Run / 2, z
end

test("the walls built: the portal ends catch under the deck's top and spare the steps' boxes; off, as today", function()
	for _, e in { wSouth, wNorth } do
		near(e.catchTop, DECK_TOP, e.name .. " catches under the deck's top")
		near(#e.spared, 2, e.name .. " spares the two steps' boxes")
		for i, b in { R.KeepOut.StepsW, R.KeepOut.StepsN } do
			for j, k in Rules.SPARED do
				near(e.spared[i][k], b[j], e.name .. " spared box " .. i .. " " .. k)
			end
		end
	end
	for _, e in { south, north } do
		near(e.catchTop, e.ceil, e.name .. " without the walls: up to its ceiling")
		near(#e.spared, 0, e.name .. " without the walls: spares nothing")
		near(#e.courts, 0, e.name .. " without the walls: no court")
	end
end)

test(
	"on the deck past each portal end, standing, seated or walking on out at its level: caught only without the walls",
	function()
		local x = (R.Gate[1] + R.Gate[2]) / 2
		for _, we in ENDS do
			for _, o in { we.slab + R.Deck.Out / 2, K.BandOut / 2 } do
				for _, up in { ROOT_UP, SEATED_UP } do
					local px, py, pz = Rules.toPlan(we, x, o, DECK_TOP + up - we.floor)
					local what = we.name .. " o " .. o .. " up " .. up
					truthy(zoneIn(ENDS, px, py, pz) == nil, what .. ": carried back off the deck")
					truthy(not pastIn(ENDS, px, py, pz), what .. ": seen out past the guard")
					truthy(zoneIn(ENDS_TODAY, px, py, pz) ~= nil, what .. ": without the walls the band takes it")
				end
			end
		end
	end
)

test(
	"on every tier of the steps, standing or seated: never caught, seen on the court; on the slab past them: as today",
	function()
		for _, face in { "north", "west" } do
			for i = 1, ST.Tiers do
				for _, up in { ROOT_UP, SEATED_UP } do
					local x, y, z = onTier(face, i, up)
					local what = face .. " tier " .. i .. " up " .. up
					truthy(zoneIn(ENDS, x, y, z) == nil, what .. ": carried back off the steps")
					-- seen on the court: a walk-off from the steps is set down within a frame of leaving them, so the
					-- server's scans must have seen the body here for its Direct request to be announced
					truthy(pastIn(ENDS, x, y, z), what .. ": not seen on the court")
					truthy(zoneIn(ENDS_TODAY, x, y, z) ~= nil, what .. ": without the walls the net takes it")
				end
			end
			local x, y, z = onTier(face, 0, ROOT_UP)
			sameZone(zoneIn(ENDS, x, y, z), zoneIn(ENDS_TODAY, x, y, z), face .. " slab")
			truthy(pastIn(ENDS, x, y, z), face .. " slab: seen out past the guard")
		end
	end
)

test("falling past either deck outside the steps' boxes: caught and set down as today", function()
	-- just under the deck's top the band, under the net's top the net, far under a direct set-down
	local kinds =
		{ { DECK_TOP - Plan.Z_MAIN - 1, "Band" }, { -K.NetDepth - 1, "Net" }, { -K.GustReach - 10, "Direct" } }
	for _, we in ENDS do
		for _, hk in kinds do
			local x, y, z = Rules.toPlan(we, (we.a0 + we.a1) / 2, trigger(we) + 1, hk[1])
			local what = we.name .. " h " .. hk[1]
			local got = zoneIn(ENDS, x, y, z)
			sameZone(got, zoneIn(ENDS_TODAY, x, y, z), what)
			truthy(got.kind == hk[2] and got.edge == we, what .. ": " .. hk[2] .. " at its own end")
			truthy(pastIn(ENDS, x, y, z), what .. ": seen out past the guard")
		end
	end
end)

test("the walls change no other edge, and no portal field but its catch", function()
	for _, e in edges do
		local we = walledBy[e.name]
		local portal = e == south or e == north
		for _, k in Rules.NUMBERS do
			if not (portal and k == "catchTop") then
				near(we[k], e[k], e.name .. " " .. k)
			end
		end
		if portal then
			truthy(#we.pieces <= #e.pieces, e.name .. " pieces: the walls only leave out the telescopes in the gate")
		else
			near(#we.pieces, #e.pieces, e.name .. " pieces")
		end
		if not portal then
			near(#we.spared, 0, e.name .. " spares nothing")
			near(#we.courts, 0, e.name .. " has no court")
		end
	end
	for _, p in { { at(deck, 120, 3, 6) }, { at(sgEast, 60, 3, 2) }, { at(sgSouth, 120, 4, -K.NetDepth - 1) } } do
		sameZone(zoneIn(walled, p[1], p[2], p[3]), zoneIn(edges, p[1], p[2], p[3]), "the Sky Garden at " .. p[2])
	end
end)

test(
	"the steps' boxes are the plate's: a turned, raised frame spares a seated root on a tier, not one on the slab",
	function()
		for _, i in { 0, 1, ST.Tiers } do
			local x, y, z = onTier("north", i, SEATED_UP)
			local got =
				Rules.zoneOf(ENDS, K, placed(MOVE, BuildingFrame.plateToWorld(MOVE, x, y, z)), bottoms(MOVE), SEATED_UP)
			if i == 0 then
				truthy(got ~= nil and got.edge.name == wNorth.name, "turned: the slab past the steps is caught")
			else
				truthy(got == nil, "turned: tier " .. i .. " is spared")
			end
		end
	end
)

-- ---------------------------------------------------------------- the court round the plate (F6)
-- With the walls built the court (GUST's slab round the plate, Plan.Z_DECK_BOT) has no way out: each portal end
-- catches a root anywhere on it inside J (Kit.Updraft.Court) bar the steps' boxes, and none outside J.
local COURT_Z = Plan.Z_DECK_BOT + ROOT_UP
local J = K.Court
local PLATE_BOX = R.KeepOut.Plate

test(
	"J's interior bounds the court: Kit.Updraft.Court about Kit.Building's plate point; each walled end's court",
	function()
		near((J[1] + J[3]) / 2, Kit.Building.plateX, "J's middle along x: GUST's axis")
		near((J[2] + J[4]) / 2, Kit.Building.plateY, "J's middle along y: GUST's axis")
		near(J[3] - J[1], K.CourtBlock[1] - 2 * K.CourtOffset, "J's length along x")
		near(J[4] - J[2], K.CourtBlock[2] - 2 * K.CourtOffset, "J's depth along y")
		truthy(J[1] < 0 and J[2] < 0 and J[3] > Plan.PLATE and J[4] > Plan.PLATE, "J stands round the plate")
		for _, e in ENDS do
			near(#e.courts, 1, e.name .. " has the court")
			local c = e.courts[1]
			for i, k in { "x0", "y0", "x1", "y1" } do
				near(c[k], J[i], e.name .. " court " .. k)
			end
			for k, i in { px0 = 1, py0 = 2, px1 = 4, py1 = 5 } do
				near(c[k], PLATE_BOX[i], e.name .. " court " .. k .. ": the plate's")
			end
		end
	end
)

-- Catches a court root left where it stands (dir1's TestPlace case: a walk-off from the W steps onto the court at x
-- -39): anywhere on the court beside the plate is a Direct set-down at the nearer end's set-down point, however near
-- (a gust runs only from out past a guard), seen by the server's checks so its request plays.
test(
	"the court beside the plate: west of the W steps and east of the plate, set down directly at the nearer end",
	function()
		for _, case in
			{
				{ -39, 200, wNorth },
				{ -39, 40, wSouth },
				{ J[1] + 1, Plan.PLATE / 2 + 1, wNorth },
				{ Plan.PLATE + 1, Plan.PLATE - 10, wNorth },
				{ J[3] - 1, 20, wSouth },
			}
		do
			local x, y, want = case[1], case[2], case[3]
			local what = "court at " .. x .. ", " .. y
			local z = zoneIn(ENDS, x, y, COURT_Z)
			truthy(z ~= nil, what .. ": not caught")
			local zz = z :: Rules.Zone
			truthy(zz.kind == Rules.Kind.Direct and zz.edge == want, what .. ": " .. zz.kind .. " at " .. zz.edge.name)
			local ra, ro, rh = Rules.returnPoint(want, K, zz.a)
			near(zz.ra, ra, what .. " set-down along")
			near(zz.ro, ro, what .. " set-down in")
			near(zz.rh, rh, what .. " set-down floor")
			truthy(zoneIn(ENDS_TODAY, x, y, COURT_Z) == nil, what .. ": without the walls not caught")
			-- the server agrees: seen on the court, then on the set-down row, its Direct request plays
			truthy(pastIn(ENDS, x, y, COURT_Z), what .. ": not seen out")
			local sx, sy, sz = Rules.toPlan(want, ra, ro, rh + ROOT_UP)
			truthy(Rules.atRow(ENDS, K, both(sx, sy, sz), ROOT_UP), what .. ": its set-down not on a row")
			local s: Rules.Announcements = { busyUntil = 0 }
			Rules.settle(s, true, false, 10, K)
			s.requested = 10 + K.Scan / 2
			truthy(Rules.settle(s, false, true, 10 + K.Scan, K) == VERDICT.Play, what .. ": its request not played")
		end
		-- east of the plate, near the north end's set-down point: within GustReach, still Direct
		local z = zoneIn(ENDS, Plan.PLATE + 1, Plan.PLATE - 10, COURT_Z) :: Rules.Zone
		truthy(z.dist <= K.GustReach, "the east case is within GustReach (it tests the rule)")
	end
)

test("the court's bounds: not inside the plate (lower or main floor), not on the deck, not outside J", function()
	for _, p in
		{
			{ 82, 100, Plan.Z_LOWER + ROOT_UP, "the lower floor inside the plate" },
			{ 1, 1, Plan.Z_LOWER + ROOT_UP, "the lower floor's corner" },
			{ 68, 138, Plan.Z_MAIN + ROOT_UP, "the main floor" },
			{ (R.Gate[1] + R.Gate[2]) / 2, Plan.PLATE + R.Deck.Out / 2, DECK_TOP + ROOT_UP, "the north deck" },
			{ (R.Gate[1] + R.Gate[2]) / 2, -R.Deck.Out / 2, DECK_TOP + ROOT_UP, "the south deck" },
			{ J[1] - 1, Plan.PLATE / 2, COURT_Z, "west of J" },
			{ 170, J[4] + 1, COURT_Z, "north of J, at the court's level" },
			{ 170, J[2] - 1, COURT_Z - 50, "south of J, under the court" },
			{ 170, -500, COURT_Z, "the city" },
		}
	do
		truthy(zoneIn(ENDS, p[1], p[2], p[3]) == nil, p[4] .. ": caught")
		truthy(not pastIn(ENDS, p[1], p[2], p[3]), p[4] .. ": seen out")
	end
	-- the net's lower bound keeps its meaning on the court: feet at the street's reach are never caught
	truthy(zoneIn(ENDS, -39, 120, NET_BOTTOM + ROOT_UP) == nil, "feet at the street's reach")
end)

-- dir1's case (a body teleported to rest on the court at plate (190, 265), in the north opening's line, beside one at x
-- 148): at rest inside the net each is a Net gust that rises under the soffit, over the guard and the pieces, and
-- ends on its set-down row on the floor, the same at both.
test(
	"a body at rest on the court in the north opening's line and at x 148: the same Net gust, under the soffit",
	function()
		local head = Plan.AVATAR_H - ROOT_UP
		local peaks = {}
		for _, x in { 190, 148 } do
			local z = zoneIn(ENDS, x, 265, COURT_Z) :: Rules.Zone
			truthy(z ~= nil and z.kind == Rules.Kind.Net and z.edge == wNorth, "x " .. x .. ": not the north end's net")
			near(z.ra, x, "x " .. x .. ": set down in its line")
			local path = Rules.carry(z, K, ROOT_UP, 0, 0, 0)
			local peak = -math.huge
			local t = 0
			while t <= path.duration do
				local _, _, h = Rules.sample(path, t)
				peak = math.max(peak, h)
				t += 1 / 240
			end
			truthy(wNorth.floor + peak + head < wNorth.ceil, "x " .. x .. ": the head over the soffit")
			local a, o, h = Rules.sample(path, path.duration)
			near(a, x, "x " .. x .. ": ends along")
			near(o, -K.ReturnInset, "x " .. x .. ": ends inside")
			near(h, ROOT_UP + K.SetDrop, "x " .. x .. ": ends over the floor")
			peaks[x] = peak
		end
		near(peaks[190], peaks[148], "the same rise")
	end
)

-- Catches a throw on a broken carry (the body CarryBreak off its curve, stopped or moved by something else): the body
-- leaves at no more than the curve's speed, never the speed the force drove it to, up to Gain * CarryBreak over the
-- curve's (dir1's case: a body lifted to plate z 77 and falling, over and over).
test(
	"a broken carry never throws: the body keeps no more than the curve's speed, at rest where the curve is",
	function()
		local thrown = K.Gain * K.CarryBreak + K.NetSpeed
		near(thrown * Rules.release(thrown, K.NetSpeed), K.NetSpeed, "a throw cut to the curve's speed")
		near(thrown * Rules.release(thrown, 0), 0, "at rest where the curve is")
		near(Rules.release(K.NetSpeed / 2, K.NetSpeed), 1, "a slower body keeps its speed")
		near(Rules.release(0, 0), 1, "a body at rest stays at rest")
	end
)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("updraft: " .. table.concat(failed, ", "))
end
