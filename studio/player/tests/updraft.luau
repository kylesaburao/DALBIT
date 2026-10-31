-- Offline tests for the updraft (brief 30: the pure module studio/player/client/UpdraftRules.luau, on the repo's Plan,
-- SkyGardenPlan and Kit.Updraft). Run from the repo root:
--     sh studio/player/tests/updraft.sh
-- (it rebuilds the stubbed Kit copy this file requires, then runs it). It prints one line per test, the carries'
-- measured peaks and times, and the totals; it exits with an error when a test fails.
-- The avatar's numbers are the tests' own: Roblox's defaults for an R15 (HipHeight 2 and a 2-stud root, so the root
-- stands 3 over the feet; a 7.2-stud jump under 196.2 gravity; a 16 walk), the sprint Kit.Player's scale of it.
local Kit = require("./.kitcheck/Kit")
local SkyGardenPlan = require("../../context/SkyGardenPlan")
local Rules = require("../client/UpdraftRules")

local Plan = Kit.Plan
local K = Kit.Updraft
local ROOT_UP = 3
local GRAVITY = 196.2
local JUMP_V = math.sqrt(2 * GRAVITY * 7.2)
local WALK = 16
local SPRINT = WALK * Kit.Player.SprintScale
local DistrictPlan = require("../../context/DistrictPlan")
local NET_BOTTOM = DistrictPlan.GROUND_Z + DistrictPlan.REACH -- the server's: the district's reach over the street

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

local edges = Rules.edges(Plan, Kit.Detail, SkyGardenPlan)
local byName = {}
for _, e in edges do
	byName[e.name] = e
end
local south, north = byName.PortalSouth, byName.PortalNorth
local deck, sgSouth, sgEast = byName.ObservationDeck, byName.SkyGardenSouth, byName.SkyGardenEast

-- a plan point in front of edge e: a along, o out, h up
local function at(e, a, o, h)
	return Rules.toPlan(e, a, o, h)
end
local function zone(x, y, z)
	return Rules.zoneOf(edges, K, x, y, z, NET_BOTTOM)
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

test("the Sky Garden: the guard ring's centre line, the deck's top on the sides it reaches", function()
	local g = SkyGardenPlan.GUARD
	local deckTop = SkyGardenPlan.Z + SkyGardenPlan.DECK.rise
	near(deck.line, g.rect[1] + g.shoe / 2, "deck line")
	near(deck.out, -1, "deck outward is -x (west)")
	near(deck.floor, deckTop, "the observation deck's floor")
	near(sgSouth.floor, deckTop, "the south side meets the deck")
	near(sgEast.floor, SkyGardenPlan.Z, "the east side is the garden's floor")
	near(sgEast.line, g.rect[3] - g.shoe / 2, "east line")
	for _, e in { deck, sgSouth, sgEast, byName.SkyGardenNorth } do
		near(e.guardTop, SkyGardenPlan.Z + g.top, e.name .. " guard top")
		near(e.ceil, SkyGardenPlan.CEIL, e.name .. " ceil")
		near(e.line + e.out * e.slab, if e.out < 0 then g.rect[if e.axis == "x" then 2 else 1] else g.rect[if e.axis == "x" then 4 else 3],
			e.name .. " slab edge on the rect")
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

test("published fields round trip (fromConfig)", function()
	for _, e in edges do
		local c = Rules.fromConfig(function(k)
			return e[k]
		end)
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
	for _, p in { { 68, 138, Plan.Z_MAIN + ROOT_UP }, { 82, 100, Plan.Z_LOWER + ROOT_UP }, { 170, 120, -500 },
		{ 1, 1, Plan.Z_LOWER + ROOT_UP }, { 239, 239, SkyGardenPlan.Z + ROOT_UP } } do
		truthy(not zone(p[1], p[2], p[3]), "a zone inside the plate at " .. table.concat(p, ","))
	end
	-- the street's players: under the net's bottom
	truthy(not zone(170, -40, NET_BOTTOM - 1), "the street under the portal")
	-- a dead edge is skipped
	south.live = false
	local z = zone(at(south, 170, 4, 8))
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
		pa, po, ph = a, o, h
		t += dt
	end
	local a, o, h, va1, vo1, vh1 = Rules.sample(path, path.duration)
	near(o, -K.ReturnInset, label .. " ends inside the rail")
	truthy(a >= e.a0 + K.SetSide - 1e-9 and a <= e.a1 - K.SetSide + 1e-9, label .. " ends inside the span: " .. a)
	near(h, ROOT_UP + K.SetDrop, label .. " ends just over standing")
	near(va1 + vo1 + vh1, 0, label .. " ends at rest", 1e-9)
	print(string.format("      %-34s peak out %.2f past the line, root %.2f (feet %.2f) over the floor, %.2f s",
		label, peakO, peakH, peakH - ROOT_UP, path.duration))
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

test("the published Configuration's name is not the client script's (both under ReplicatedStorage.DalbitPlayer)", function()
	truthy(K.Config ~= "Updraft", "Kit.Updraft.Config clashes with the client script Updraft")
end)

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

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("updraft: " .. table.concat(failed, ", "))
end
