-- Offline tests for the updraft (brief 30: the pure module studio/player/client/UpdraftRules.luau and its names,
-- UpdraftNames, on the repo's Plan, Kit.Updraft (GUST's ring, Kit.Updraft.Ring) and SKY GATE's park page's stand-in,
-- studio/context/tests/skygatepark_fixture.luau). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/updraft.luau kit studio/npc/tests/kit.luau
-- (Kit's source and the stubs' host are its arguments, loaded by kit_arg.luau beside this file with
-- studio/build/Plan.luau as its Plan). It prints one line per test, the carries' measured peaks and times, and the
-- totals; it exits with an error when a test fails. Each owner has its frame, as the scripts give them: the Building
-- on the site's own frame (Kit.Site, so its plan point is Kit.world's) except the frame's own test, which turns and
-- raises it, and the park on the page's turned FRAME (studio/build/BuildingFrame.luau). A test point is a world point,
-- taken into every owner's terms as the scripts take a root's. studio/player/tests/updraft_ring.luau has the ring's
-- runs and sectors. The storey test samples its volume on a coarse grid.
-- The avatar's numbers are the tests' own: Roblox's defaults for an R15 (HipHeight 2 and a 2-stud root, so the root
-- stands 3 over the feet; a 7.2-stud jump under 196.2 gravity; a 16 walk), the sprint Kit.Player's scale of it.
local Kit = require("./kit_arg").load(...)
local Park = require("../../context/tests/skygatepark_fixture")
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
type Frames = { [string]: BuildingFrame.Frame }
-- each owner's frame: the Building on the site's own frame, the park on its page's
local FRAMES: Frames = { [OWNER.Building] = Kit.Site, [OWNER.Park] = Park.FRAME }
-- a world point's place in each owner's terms, and the net's bottom (a site height) in each, on frames
local function placed(frames: Frames, wx: number, wy: number, wz: number): Rules.Places
	local out: Rules.Places = {}
	for owner, f in frames do
		out[owner] = { BuildingFrame.worldToPlate(f, wx, wy, wz) }
	end
	return out
end
local function bottoms(frames: Frames): Rules.Heights
	local out: Rules.Heights = {}
	for owner, f in frames do
		local _, _, z = BuildingFrame.worldToPlate(f, 0, Kit.Y0 + NET_BOTTOM, 0)
		out[owner] = z
	end
	return out
end
local NET_BOTTOMS = bottoms(FRAMES)
-- a point in the Building's plan terms as a world point
local function building(x: number, y: number, z: number): (number, number, number)
	return BuildingFrame.plateToWorld(FRAMES[OWNER.Building], x, y, z)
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

local edges = Rules.edges(Kit.Detail, Park, K)
local byName = {}
for _, e in edges do
	byName[e.name] = e
end
-- the park's guards: the page's EDGES in order (the fixture's south guard, out -y, then its north, out +y, whose
-- side the deck reaches)
local parkSouth, parkNorth = byName[Rules.ParkEdge .. 1], byName[Rules.ParkEdge .. 2]
-- GUST's ring's runs, by Kit.Updraft.Ring's entries: a face's and a chamfer's, and the run (row pair) along it
local RING = K.Ring
local function entryOf(name: string)
	for _, entry in RING.Edges do
		if entry.Name == name then
			return entry
		end
	end
	error("no ring entry " .. name)
end
-- the run at a face's middle (the flat rail, its level eave), at its first end (lifted toward the corner) and a
-- chamfer's first
local function middleRun(name: string): number
	return #entryOf(name).Rail // 2
end
local FACE_E, FACE_N, CHAMFER = "East", "North", "NorthEast"
local east = byName[FACE_E .. middleRun(FACE_E)]
local north = byName[FACE_N .. middleRun(FACE_N)]
local corner = byName[FACE_E .. 1]
local chamfer = byName[CHAMFER .. 1]
local HUB = { x = RING.Hub[1], y = RING.Hub[2] }

-- the world point in front of edge e (a along, o out, h up), through its owner's frame
local function at(e, a, o, h)
	return BuildingFrame.plateToWorld(FRAMES[e.owner], Rules.toPlan(e, a, o, h))
end
local function zone(wx, wy, wz)
	return Rules.zoneOf(edges, K, placed(FRAMES, wx, wy, wz), NET_BOTTOMS, ROOT_UP)
end
local function past(wx, wy, wz): boolean
	return Rules.pastGuard(edges, K, placed(FRAMES, wx, wy, wz), NET_BOTTOMS, ROOT_UP)
end
local function trigger(e)
	return e.outer + K.BodyHalf
end
local function mid(e): number
	return (e.a0 + e.a1) / 2
end

-- ---------------------------------------------------------------- the edges
-- Catches a lost source of edges: the park's guards dropped, or a ring run missing.
test("the edges: the park's two guards and the ring's runs, one per straight run of its rail", function()
	local runs = 0
	for _, entry in RING.Edges do
		runs += #entry.Rail - 1
	end
	near(#edges, 2 + runs, "edges")
	truthy(parkSouth and parkNorth, "the park's two guards")
	near(#Rules.edges(Kit.Detail, nil, K), runs, "no park page: the ring's runs alone")
	for _, e in { east, north, corner, chamfer } do
		truthy(e ~= nil and e.owner == OWNER.Building, "a ring run, the Building's")
	end
end)

test("live edges resolve each owner once per scan and match per-edge publication", function()
	local function exercise(park: Rules.Park?)
		local actual = Rules.edges(Kit.Detail, park, K)
		local reference = Rules.edges(Kit.Detail, park, K)
		local roots: { [string]: {} } = {}

		local function scan(label: string)
			local expected: { Rules.Edge } = {}
			local calls: { [string]: number } = {}
			for _, e in reference do
				calls[e.owner] = 0
				local live = roots[e.owner] ~= nil
				if live ~= e.live then
					e.live = live
					table.insert(expected, e)
				end
			end

			local writes = 0
			Rules.refreshLive(actual, function(owner)
				calls[owner] += 1
				return roots[owner] ~= nil
			end, function(e, live)
				writes += 1
				local wanted = expected[writes]
				truthy(wanted ~= nil and wanted.name == e.name, label .. " publication order at " .. e.name)
				truthy(wanted.live == live and e.live == live, label .. " published flag at " .. e.name)
			end)
			near(writes, #expected, label .. " writes")
			for owner, count in calls do
				near(count, 1, label .. " resolutions for " .. owner)
			end
			for i, e in actual do
				truthy(e.live == reference[i].live, label .. " flag at " .. e.name)
			end
		end

		scan("initially absent")
		scan("still absent")
		roots[OWNER.Building] = {}
		scan("building appears")
		roots[OWNER.Park] = {}
		scan("both present")
		roots[OWNER.Building] = {}
		roots[OWNER.Park] = {}
		scan("roots replaced")
		roots[OWNER.Building] = nil
		scan("building removed")
		roots[OWNER.Park] = nil
		scan("park removed")
	end
	exercise(nil)
	exercise(Park)
end)

-- Catches a ring run read off its row (its line, floor or guard from the wrong row or field).
test("the ring's runs: on the rail's centre line, outward, the eave's floor, the rail's top, J's roof", function()
	local rows = entryOf(FACE_E).Rail
	local i = middleRun(FACE_E)
	local p, q = rows[i], rows[i + 1]
	near(east.x, p[1], "east x: its row's")
	near(east.y, p[2], "east y: its row's")
	local qx, qy = Rules.toPlan(east, east.a1, 0, 0)
	near(qx, q[1], "east's end x: the next row's", 1e-6)
	near(qy, q[2], "east's end y: the next row's", 1e-6)
	truthy(east.nx > 0.99, "the east face's run leads out east")
	near(east.floor, p[4], "east floor: the eave's top")
	near(east.guardTop, math.max(p[3], q[3]), "east guard: the rail's top")
	near(east.ceil, Plan.Z_DECK_TOP, "east ceil: J's roof")
	near(east.outer, RING.RailT / 2, "east outer: the rail's face")
	near(east.slab, RING.Slab, "east slab: the eave's edge")
	near(Rules.floorAt(east, K, mid(east)), 0, "the face's middle eave is level")
	truthy(corner.slope ~= 0, "the face's end eave rises toward the corner")
	near(
		corner.floor + Rules.floorAt(corner, K, corner.a1),
		entryOf(FACE_E).Rail[2][4],
		"a run's floor at its end",
		1e-6
	)
end)

-- Catches a park edge whose frame, step or fields stopped matching its page when edges became unit directions.
test("the park: the page's edges, its guard's shoe and top, the deck a step on the side it reaches", function()
	local g, D = Park.GUARD, Park.DECK
	for i, e in { parkSouth, parkNorth } do
		local pe = Park.EDGES[i]
		truthy(e.owner == OWNER.Park, e.name .. ": the park's")
		local along = if pe.axis == Rules.Axis.X then { 1, 0 } else { 0, 1 }
		near(e.ux, along[1], e.name .. " along x: the page's axis")
		near(e.uy, along[2], e.name .. " along y: the page's axis")
		local _, o = Rules.toLocal(
			e,
			if pe.axis == Rules.Axis.X then 0 else pe.line,
			if pe.axis == Rules.Axis.X then pe.line else 0,
			0
		)
		near(o, 0, e.name .. " line: the page's")
		local _, out = Rules.vecLocal(
			e,
			if pe.axis == Rules.Axis.X then 0 else pe.out,
			if pe.axis == Rules.Axis.X then pe.out else 0,
			0
		)
		near(out, 1, e.name .. " out: the page's")
		near(e.a0, pe.a0, e.name .. " a0")
		near(e.a1, pe.a1, e.name .. " a1")
		near(e.floor, 0, e.name .. " floor: the park's datum")
		near(e.slope, 0, e.name .. ": level")
		near(e.guardTop, g.top, e.name .. " guard top")
		near(e.ceil, Park.BOX.z1, e.name .. " ceil: the visit box's top")
		near(e.outer, g.shoe / 2, e.name .. " outer: the shoe's face")
		near(e.inner, g.shoe / 2, e.name .. " inner")
		local _, sy = Rules.toPlan(e, 0, e.slab, 0)
		near(sy, if pe.out < 0 then g.rect.y0 else g.rect.y1, e.name .. " slab edge on the rect")
		truthy(e.cx == nil and #e.spared == 0, e.name .. ": no hub, nothing spared")
	end
	-- the floor under a set-down: the deck's top on the deck (by the north guard), the park's floor elsewhere
	near(Rules.floorAt(parkNorth, K, (D.rect.x0 + D.rect.x1) / 2), D.rise, "the north side over the deck")
	near(Rules.floorAt(parkNorth, K, 0), 0, "the north side on the paving")
	near(Rules.floorAt(parkSouth, K, (D.rect.x0 + D.rect.x1) / 2), 0, "the deck doesn't reach the south side")
	near(east.stepRise, 0, "the ring has no step")
end)

-- Catches a frame that doesn't round trip, or an outward direction that leads inward.
test("plan and edge terms round trip, points and vectors; outward leads away from each owner's middle", function()
	for _, e in edges do
		local x, y, z = Rules.toPlan(e, 37.5, -2.25, 4.5)
		local a, o, h = Rules.toLocal(e, x, y, z)
		near(a, 37.5, e.name .. " a", 1e-9)
		near(o, -2.25, e.name .. " o", 1e-9)
		near(h, 4.5, e.name .. " h", 1e-9)
		local va, vo, vh = Rules.vecLocal(e, Rules.vecPlan(e, 1.5, -3, 7))
		near(va, 1.5, e.name .. " va", 1e-9)
		near(vo, -3, e.name .. " vo", 1e-9)
		near(vh, 7, e.name .. " vh", 1e-9)
	end
	local B = Park.BOX
	local middle = {
		[OWNER.Building] = { HUB.x, HUB.y },
		[OWNER.Park] = { (B.x0 + B.x1) / 2, (B.y0 + B.y1) / 2 },
	}
	for _, e in edges do
		local x0, y0 = Rules.toPlan(e, mid(e), 0, 0)
		local x1, y1 = Rules.toPlan(e, mid(e), 10, 0)
		local cx, cy = middle[e.owner][1], middle[e.owner][2]
		truthy((x1 - cx) ^ 2 + (y1 - cy) ^ 2 > (x0 - cx) ^ 2 + (y0 - cy) ^ 2, e.name .. ": out leads inward")
	end
end)

-- a published child's reader, as the server writes it: its fields and its kind (UpdraftRules.CHILD)
local function childReader(q, kind: string)
	return function(k)
		return if k == Rules.CHILD then kind else q[k]
	end
end

-- Catches a published field the client doesn't read back (a hub, a slope, a spared box lost on the way).
test("published fields round trip (fromConfig): every edge, a hub's absence and a spared box", function()
	local all = table.clone(edges)
	local boxed = table.clone(east)
	boxed.spared = { { x0 = 1, y0 = 2, z0 = 3, x1 = 4, y1 = 5, z1 = 6 } }
	table.insert(all, boxed)
	for _, e in all do
		local readers = {}
		for _, b in e.spared do
			table.insert(readers, childReader(b, Rules.Child.Spared))
		end
		local c = Rules.fromConfig(function(k)
			return e[k]
		end, readers)
		near(#c.spared, #e.spared, e.name .. " spared boxes")
		for i, b in e.spared do
			for _, k in Rules.SPARED do
				near(c.spared[i][k], b[k], e.name .. " spared box " .. i .. " " .. k)
			end
		end
		for _, k in Rules.STRINGS do
			truthy(c[k] == e[k], e.name .. " " .. k)
		end
		for _, k in Rules.NUMBERS do
			truthy(c[k] == e[k], e.name .. " " .. k)
		end
	end
	truthy(not pcall(Rules.fromConfig, function(k)
		return east[k]
	end, { childReader({}, "Piece") }), "a child of another kind is an error")
end)

-- ---------------------------------------------------------------- the zones
-- Catches a body caught while it still stands inside a guard, on its top or on the eave inside it.
test("standing inside, on the rail top or on the eave inside it: no zone", function()
	for _, e in { east, corner, chamfer } do
		truthy(not zone(at(e, mid(e), -K.ReturnInset, ROOT_UP)), e.name .. ": standing inside")
		truthy(not zone(at(e, mid(e), 0, e.guardTop - e.floor + ROOT_UP)), e.name .. ": on the rail top")
		truthy(not zone(at(e, mid(e), -e.outer - 0.05, ROOT_UP)), e.name .. ": on the eave against the rail")
	end
	truthy(not zone(at(parkNorth, 0, 0, Park.GUARD.top + ROOT_UP)), "on the park's rail")
	truthy(not zone(at(parkSouth, 0, -4, ROOT_UP)), "standing inside the park")
end)

-- Catches a band that misses a body just past a guard, or one that takes it over the ceiling.
test("past the guard by a body's half: the band, the edge's own", function()
	for _, e in { east, north, corner, chamfer } do
		local z = zone(at(e, mid(e), trigger(e) + 0.01, 8))
		truthy(z and z.kind == "Band" and z.edge == e, e.name .. ": just past it")
		truthy(not zone(at(e, mid(e), trigger(e) - 0.01, 8)), e.name .. ": not yet past")
	end
	local z = zone(at(parkNorth, -90, 3, 6))
	truthy(z and z.kind == "Band" and z.edge == parkNorth, "off the park's deck")
	z = zone(at(parkSouth, 60, 3, 2))
	truthy(z and z.kind == "Band" and z.edge == parkSouth, "off the park's south guard")
	z = zone(at(east, mid(east), 6, east.ceil - east.floor + 1))
	truthy(not z or z.kind ~= "Band", "over J's roof: no band")
end)

-- Catches a set-down off its span or outside its guard.
test("the set-down point: ReturnInset inside the line, SetSide in from the span's ends", function()
	local z = zone(at(parkSouth, parkSouth.a0 + 1, 3, 8)) -- by the park's west end
	truthy(z ~= nil and z.edge == parkSouth, "the park's end in a band")
	near(z.ra, parkSouth.a0 + K.SetSide, "the park's set-down clamped along")
	near(z.ro, -K.ReturnInset, "inside the line")
	local x, y = Rules.toPlan(z.edge, z.ra, z.ro, 0)
	local g = Park.GUARD
	truthy(x > g.rect.x0 and y > g.rect.y0 + g.shoe, "the park's set-down inside its guard and its end")
	z = zone(at(corner, 0.5, 3, 8)) -- by the ring's corner
	truthy(z ~= nil and z.edge == corner, "the ring's corner run in a band")
	near(z.ra, corner.a0 + K.SetSide, "the corner's set-down clamped along")
end)

-- Catches a net that misses a falling body under a guard, or a far one not set down directly.
test("the net: under the floor by NetDepth, Net within GustReach, Direct beyond", function()
	local z = zone(at(east, mid(east), 4, -K.NetDepth - 1))
	truthy(z and z.kind == "Net" and z.edge == east, "just under the net's top")
	z = zone(at(east, mid(east), 4, -K.NetDepth + 1))
	truthy(z and z.kind == "Band", "over the net's top the band holds")
	z = zone(at(east, mid(east), 4, -K.GustReach - 10))
	truthy(z and z.kind == "Direct", "far under: direct")
	z = zone(at(east, mid(east), K.NetOut + 1, -50))
	truthy(not z or z.edge ~= east, "past NetOut out: not this net")
end)

-- Catches a catch of a body on the street or by a dead edge.
test("never the street, never a dead edge", function()
	-- the street's players: their feet never over the highest head the street reaches (a body tall prop on the deck,
	-- jumping, puts the feet there); a body whose feet are over it, out there, is netted
	local wx, _, wz = at(east, mid(east), 20, 0)
	local _, street = building(0, 0, NET_BOTTOM + ROOT_UP)
	truthy(not zone(wx, street, wz), "feet at the street's reach")
	local z = zone(wx, street + 1, wz)
	truthy(z and z.kind == "Direct", "feet over the street's reach, far under the ring")
	east.live = false
	z = zone(at(east, mid(east), 4, 8))
	east.live = nil
	truthy(not z or z.edge ~= east, "a dead edge took a body")
end)

-- Catches the net under a guard taking a body that is still in its band.
test("a band beats a net: under the ring's floor, over its net", function()
	local z = zone(at(east, mid(east), 4, -5))
	truthy(z and z.kind == "Band" and z.edge == east, "the ring's band wins")
end)

-- ---------------------------------------------------------------- inside GUST's storey (brief 66 21.37)
-- the distance from the ring's hub to its rail along direction (dx, dy), by the ray's crossing with each run of Kit's
-- rows: the tests' own reading of "inside the rail", sharing nothing with the edges' sectors
local function railAlong(dx: number, dy: number): number
	local best = math.huge
	for _, entry in RING.Edges do
		for i = 1, #entry.Rail - 1 do
			local a, b = entry.Rail[i], entry.Rail[i + 1]
			local ex, ey = b[1] - a[1], b[2] - a[2]
			local den = dx * ey - dy * ex
			if den ~= 0 then
				local wx, wy = a[1] - HUB.x, a[2] - HUB.y
				local t = (wx * ey - wy * ex) / den
				local s = (wx * dy - wy * dx) / den
				if t > 0 and s >= 0 and s <= 1 then
					best = math.min(best, t)
				end
			end
		end
	end
	return best
end
local function insideRail(x: number, y: number): boolean
	local dx, dy = x - HUB.x, y - HUB.y
	local r = math.sqrt(dx * dx + dy * dy)
	return r == 0 or r < railAlong(dx / r, dy / r) - K.BodyHalf
end

-- Catches any catch inside GUST's junction storey (the user: "just disable the safety lift inside gust skyfloor
-- entirely"): a walker or a faller anywhere inside the ring's rail (the court, the hall's tower and its stair, the
-- portal's deck, a fall off the main floor's corridor end, the ring's slab and eave), from under J's floor up to its
-- roof, is in no zone and never seen out past a guard.
test("a walker or faller anywhere inside the storey is never caught, never seen out", function()
	local xs, ys = { math.huge, -math.huge }, { math.huge, -math.huge }
	for _, entry in RING.Edges do
		for _, r in entry.Rail do
			xs = { math.min(xs[1], r[1]), math.max(xs[2], r[1]) }
			ys = { math.min(ys[1], r[2]), math.max(ys[2], r[2]) }
		end
	end
	local step = 14 -- studs: a sample of the storey's volume, wide against the zones a broken rule would leave
	local checked = 0
	local z = Plan.Z_DECK_BOT - K.NetDepth * 2
	while z <= Plan.Z_DECK_TOP do
		local x = xs[1]
		while x <= xs[2] do
			local y = ys[1]
			while y <= ys[2] do
				if insideRail(x, y) then
					local wx, wy, wz = building(x, y, z)
					truthy(not zone(wx, wy, wz), "caught inside the storey at " .. x .. ", " .. y .. ", " .. z)
					truthy(not past(wx, wy, wz), "seen out inside the storey at " .. x .. ", " .. y .. ", " .. z)
					checked += 1
				end
				y += step
			end
			x += step
		end
		z += step
	end
	-- the portal's decks and the sitting steps (Kit.Room's keep-outs), standing on the main floor and falling from it
	-- past each corridor end down to J's floor
	local KO = Kit.Room.KeepOut
	for name, b in { DeckN = KO.DeckN, DeckS = KO.DeckS, StepsW = KO.StepsW, StepsN = KO.StepsN } do
		local cx, cy = (b[1] + b[4]) / 2, (b[2] + b[5]) / 2
		local h = Plan.Z_MAIN + ROOT_UP
		while h >= Plan.Z_DECK_BOT do
			local wx, wy, wz = building(cx, cy, h)
			truthy(not zone(wx, wy, wz) and not past(wx, wy, wz), name .. ": caught at plan z " .. h)
			checked += 1
			h -= 1
		end
	end
	print(string.format("      %d points inside the storey checked", checked))
end)

-- ---------------------------------------------------------------- the carry
-- the carry's peaks (out past the line, the root's height and the feet's), its time and its end; checks that the feet
-- clear the guard wherever the body is over it, that the path is continuous with velocities that match its slope,
-- that it starts at the entry velocity and that it ends at rest on its set-down point, inside its guard and in no
-- zone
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
	near(h, path.rh + ROOT_UP + K.SetDrop, label .. " ends just over standing")
	near(path.rh, Rules.floorAt(e, K, a), label .. " on the floor there")
	near(va1 + vo1 + vh1, 0, label .. " ends at rest", 1e-9)
	truthy(not zone(at(e, a, o, h)), label .. ": set down in a zone")
	print(
		string.format(
			"      %-34s peak out %.2f past the line, root %.2f (feet %.2f) over the floor, %.2f s",
			label,
			peakO,
			peakH,
			peakH - ROOT_UP,
			path.duration
		)
	)
	return peakO, peakH, path.duration
end

-- a running jump from the floor at a over edge e's guard, crossing the trigger line at the top of its arc
local function apexJump(e, v, a: number?)
	local lift = Rules.floorAt(e, K, a or mid(e))
	return trigger(e) + 0.01, lift + ROOT_UP + JUMP_V ^ 2 / (2 * GRAVITY), v, 0
end

-- the furthest out a carry takes a body that entered nearer: OutMax (the user's "about 4-6 studs past the balustrade"),
-- or clear of the floor's outer edge where it stands further out (the ring's eave, past its rail)
local function reach(e): number
	return math.max(K.OutMax, e.slab + K.BodyHalf + K.Clear)
end

-- Catches a face's carry that goes too far out, too high or too long (the user's "out 4-6, about 2 s").
test(
	"a walking jump over the ring's rail at a face: out 4-6 or clear of the eave, lifted a few studs, about 2 s",
	function()
		local o0, h0, vo, vh = apexJump(east, WALK)
		local peakO, peakH, total = run("walk, ring east", east, mid(east), o0, h0, 0, vo, vh, "Band")
		truthy(peakO >= 4 and peakO <= reach(east) + 1e-9, "peak out " .. peakO)
		truthy(peakH >= h0 + K.Lift - 1e-9, "lifted " .. (peakH - h0))
		near(total, K.OutTime + K.HangTime + K.BackTime, "total")
	end
)

test("a sprinting jump: no further out than OutMax, or than clear of the eave", function()
	local o0, h0, vo, vh = apexJump(north, SPRINT)
	local peakO = run("sprint, ring north", north, mid(north), o0, h0, 0, vo, vh, "Band")
	truthy(peakO >= 4 and peakO <= reach(north) + 1e-9, "peak out " .. peakO)
	o0, h0, vo, vh = apexJump(parkSouth, SPRINT, 30)
	peakO = run("sprint, park south", parkSouth, 30, o0, h0, 0, vo, vh, "Band")
	truthy(peakO >= 4 and peakO <= K.OutMax + 1e-9, "the park's peak out " .. peakO)
end)

-- Catches a lifted run (a face's end, a chamfer) whose sloped eave or high rail the carry lands in or clips: the
-- outer edge's catch at every kind of run (brief 66 21.37, "a player cannot jump off gust tower").
test("a running jump over the rail at a face's end and at a chamfer: caught and set down on the ring", function()
	for _, e in { corner, chamfer } do
		for _, a in { e.a0 + K.SetSide, mid(e), e.a1 - K.SetSide } do
			local o0, h0, vo, vh = apexJump(e, SPRINT, a)
			run("sprint, ring " .. e.name .. " at " .. string.format("%.1f", a), e, a, o0, h0, 0, vo, vh, "Band")
		end
	end
end)

test("a jump off the rail top, rising: caught, held under a few studs' lift", function()
	local o0, h0 = trigger(east) + 0.01, east.guardTop - east.floor + ROOT_UP
	local _, peakH = run("rail top, rising, ring east", east, mid(east), o0, h0, 0, WALK, JUMP_V, "Band")
	truthy(peakH - h0 < JUMP_V ^ 2 / (2 * GRAVITY), "lifted no higher than the jump would have gone")
end)

test("a diagonal sprint off the park's deck and a falling body at its south guard", function()
	local o0, h0 = trigger(parkNorth) + 0.01, Park.GUARD.top - Park.DECK.rise + ROOT_UP
	run("diagonal sprint, park deck", parkNorth, -90, o0, h0, SPRINT * 0.7, SPRINT * 0.7, 10, "Band")
	run("falling past, park south", parkSouth, 100, 3, -3, 0, 2, -40, "Band")
end)

-- Catches a net gust that drags a rising body through the floor's outer edge.
test("the net's gust: up from under the floor, off the slab's edge, set down", function()
	for _, e in { east, chamfer } do
		local o0, h0 = trigger(e) + 0.01, -K.NetDepth - 1
		local zn = zone(at(e, mid(e), o0, h0))
		truthy(zn and zn.kind == "Net", e.name .. ": in the net")
		local path = Rules.carry(zn, K, ROOT_UP, 0, 0, -60)
		local head = Plan.AVATAR_H - ROOT_UP
		local t = 0
		while t <= path.duration do
			local _, o, h = Rules.sample(path, t)
			if h + head > 0 and h - ROOT_UP < 0 then
				truthy(
					o >= e.slab + K.BodyHalf,
					e.name .. ": into the floor's edge at t " .. t .. ": o " .. o .. " h " .. h
				)
			end
			t += 1 / 240
		end
		truthy(path.duration <= K.NetRiseMax + K.NetHang + K.BackTime + 1e-9, "net gust's time")
		run("net gust, ring " .. e.name, e, mid(e), trigger(e) + 3, -K.NetDepth - 20, 0, 5, -90, "Net")
	end
end)

-- Catches a set-down point that itself lies in a zone (a carry that sets down only to start another) or off its span.
test("every set-down point along every edge is inside its guard and in no zone", function()
	local checked = 0
	for _, e in edges do
		local a = e.a0 - K.BandSide
		while a <= e.a1 + K.BandSide do
			local ra, ro, rh = Rules.returnPoint(e, K, a)
			truthy(ra >= e.a0 + K.SetSide - 1e-9 and ra <= e.a1 - K.SetSide + 1e-9, e.name .. ": off the span at " .. a)
			near(rh, Rules.floorAt(e, K, ra), e.name .. ": the floor there")
			local wx, wy, wz = at(e, ra, ro, rh + ROOT_UP)
			truthy(not zone(wx, wy, wz) and not past(wx, wy, wz), e.name .. ": set down at " .. ra .. " in a zone")
			checked += 1
			a += 0.5
		end
	end
	print(string.format("      %d set-down points checked", checked))
end)

test(
	"the published Configuration's name is not the client script's (both under ReplicatedStorage.DalbitPlayer)",
	function()
		truthy(K.Config ~= "Updraft", "Kit.Updraft.Config clashes with the client script Updraft")
	end
)

test("the descent starts inside the guard's inner face on every edge (ReturnInset past it)", function()
	for _, e in edges do
		truthy(K.ReturnInset > e.inner + K.BodyHalf, e.name .. ": ReturnInset inside its guard")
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
local function placeAt(e, a, o, h): Rules.Places
	return placed(FRAMES, at(e, a, o, h))
end
local function outside(e)
	return Rules.pastGuard(edges, K, placeAt(e, mid(e), K.BandOut * 2, ROOT_UP), NET_BOTTOMS, ROOT_UP)
end
local function onRow(e)
	local ra, ro, rh = Rules.returnPoint(e, K, mid(e))
	return Rules.atRow(edges, K, placeAt(e, ra, ro, rh + ROOT_UP), ROOT_UP)
end
local function inside(e)
	local p = placeAt(e, mid(e), -K.ReturnInset * 4, ROOT_UP)
	return Rules.pastGuard(edges, K, p, NET_BOTTOMS, ROOT_UP), Rules.atRow(edges, K, p, ROOT_UP)
end

test("the request's places: out past every guard, on every set-down row, neither well inside", function()
	for _, e in edges do
		truthy(outside(e), e.name .. ": out past the guard")
		truthy(onRow(e), e.name .. ": on its set-down row")
		local out, row = inside(e)
		truthy(not out and not row, e.name .. ": well inside is neither")
	end
	local ra, ro, rh = Rules.returnPoint(east, K, mid(east))
	truthy(
		not Rules.atRow(edges, K, placeAt(east, ra, ro, rh + ROOT_UP + K.RowSlack * 2), ROOT_UP),
		"a body high over the row is not on it"
	)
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
			truthy(K[e.owner] ~= nil, e.name .. ": an Owner")
		end
	end
)

-- ---------------------------------------------------------------- the frames, turned and raised
-- The scripts place a world point in each owner's terms through that owner's frame, and the net's bottom (a site
-- height) likewise. With the building frame turned and raised (the move's: plate (68, 134) on site (1460.116, 231.491),
-- yaw -30.928, y0 12), a root past the ring, given in the frame's world, still finds its run's zone; the park's root is
-- found on its own turned frame whatever the Building's.
local MOVE: BuildingFrame.Frame =
	{ plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -30.928, y0 = 12 }
local MOVED: Frames = { [OWNER.Building] = MOVE, [OWNER.Park] = Park.FRAME }

test("a turned, raised building frame: each edge reads its own owner's place", function()
	local x, y, z = Rules.toPlan(east, mid(east), trigger(east) + 1, ROOT_UP)
	local want = Rules.zoneOf(edges, K, placed(FRAMES, building(x, y, z)), NET_BOTTOMS, ROOT_UP) :: Rules.Zone
	truthy(want and want.edge == east and want.kind == "Band", "the plan point is in the east run's band")
	local got =
		Rules.zoneOf(edges, K, placed(MOVED, BuildingFrame.plateToWorld(MOVE, x, y, z)), bottoms(MOVED), ROOT_UP)
	truthy(got and got.edge == east and got.kind == want.kind, "turned: the ring's world point finds its run")
	local g = got :: Rules.Zone
	near(g.a, want.a, "along", 1e-9)
	near(g.o, want.o, "out", 1e-9)
	near(g.h, want.h, "up", 1e-9)
	near(bottoms(MOVED)[OWNER.Building], Kit.Y0 + NET_BOTTOM - MOVE.y0, "the net's bottom in the raised plate's terms")
	-- the park's root stands where its own frame puts it, whatever the Building's
	local pwant = zone(at(parkSouth, 0, trigger(parkSouth) + 1, ROOT_UP)) :: Rules.Zone
	truthy(pwant and pwant.edge == parkSouth, "the park's point is past its south guard")
	local pgot = Rules.zoneOf(
		edges,
		K,
		placed(MOVED, at(parkSouth, 0, trigger(parkSouth) + 1, ROOT_UP)),
		bottoms(MOVED),
		ROOT_UP
	)
	truthy(pgot and pgot.edge == parkSouth and pgot.kind == pwant.kind, "turned: the park's root finds its guard")
	near((pgot :: Rules.Zone).o, pwant.o, "the park's out, unchanged", 0)
end)

-- Catches a park edge tested in world axes: a jump just past the turned park's guard, given as a world point, is in
-- that guard's band and is carried back inside it; the same world point read on the site's axes (no park frame) is
-- in no zone.
test("an updraft edge in the park's frame turns back a jump past its guard", function()
	local o0, h0, vo, vh = apexJump(parkSouth, WALK, 30)
	local wx, wy, wz = at(parkSouth, 30, o0, h0)
	local z = zone(wx, wy, wz)
	truthy(z and z.edge == parkSouth and z.kind == "Band", "the park's world point is in its guard's band")
	near((z :: Rules.Zone).o, o0, "out past the guard, in the park's terms", 1e-9)
	run("walk, park south", parkSouth, 30, o0, h0, 0, vo, vh, "Band")
	local unframed: Frames = { [OWNER.Building] = Kit.Site, [OWNER.Park] = Kit.Site }
	truthy(
		not Rules.zoneOf(edges, K, placed(unframed, wx, wy, wz), bottoms(unframed), ROOT_UP),
		"read on the site's axes, the same point is in no zone"
	)
end)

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
