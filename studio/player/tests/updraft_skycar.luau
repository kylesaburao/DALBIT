--!strict
-- Offline tests for the updraft's sky car changes (brief 68 (c), docs/detail-notes/68/proposals.md): the rider
-- exemption (UpdraftRules.exempt, Kit.Updraft.ExemptSeatTags) and the stand boxes (studio/player/client/UpdraftStand.luau
-- through UpdraftRules.edges), on the repo's Kit (GUST's ring, Kit.Updraft.Ring) and SKY GATE's park page's stand-in,
-- studio/context/tests/skygatepark_fixture.luau. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/updraft_skycar.luau kit studio/npc/tests/kit.luau
-- (Kit's source and the stubs' host are its arguments, loaded by kit_arg.luau beside this file). It prints one line per
-- test and the totals, and exits with an error when a test fails. Each test's comment names the failure it catches.
-- A stand box is made as the server makes it: given in one owner's plan terms, taken to the world through that owner's
-- frame (a Part's centre and axes), then into every owner's terms through each frame (UpdraftRules.standBox). The
-- boxes' sizes are the tests' own: a deck straddling the ring's flat south run, the bays' MOONLIGHT deck, and one past
-- the fixture's ParkEdge1, its inner face on the guard's centre line (as the bays' Sky Garden deck overlaps its shoe).
-- The avatar's numbers are updraft.luau's: Roblox's R15 defaults, the root 3 over the feet.
local Kit = require("./kit_arg").load(...)
local Park = require("../../context/tests/skygatepark_fixture")
local Rules = require("../client/UpdraftRules")
local Stand = require("../client/UpdraftStand")
local BuildingFrame = require("../../build/BuildingFrame")
local DistrictPlan = require("../../context/DistrictPlan")

local K = Kit.Updraft
local OWNER = Rules.Owner
local ROOT_UP = 3
local NET_BOTTOM = DistrictPlan.GROUND_Z + DistrictPlan.REACH -- the server's: the district's reach over the street
type Frames = { [string]: BuildingFrame.Frame }
type Edge = Rules.Edge
-- each owner's frame: the Building on the site's own frame, the park on its page's; and the move's turned, raised
-- building frame (updraft.luau's MOVE)
local FRAMES: Frames = { [OWNER.Building] = Kit.Site, [OWNER.Park] = Park.FRAME }
local MOVE: BuildingFrame.Frame =
	{ plateX = 68, plateY = 134, siteX = 1460.116, siteY = 231.491, yaw = -30.928, y0 = 12 }
local MOVED: Frames = { [OWNER.Building] = MOVE, [OWNER.Park] = Park.FRAME }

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
local function truthy(v: any, what: string)
	if not v then
		error(what, 2)
	end
end
local function near(a: number, b: number, what: string, tol: number?)
	if math.abs(a - b) > (tol or 1e-6) then
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

-- a world point's place in each owner's terms, and the net's bottom in each, on frames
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

-- a stand box as the server reads it: centre c (plan x, y, z) and footprint axis (ux, uy) in owner's plan terms on
-- frames, size { along u, along the quarter turn, height }; taken to the world, then into every owner's terms
type Spec = { owner: string, c: { number }, ux: number, uy: number, size: { number } }
local function standOf(frames: Frames, s: Spec): Rules.Stand
	local f = frames[s.owner]
	local wc = { BuildingFrame.plateToWorld(f, s.c[1], s.c[2], s.c[3]) }
	local waxes = {
		{ BuildingFrame.plateVectorToWorld(f, s.ux, s.uy, 0) },
		{ BuildingFrame.plateVectorToWorld(f, -s.uy, s.ux, 0) },
		{ BuildingFrame.plateVectorToWorld(f, 0, 0, 1) },
	}
	local stand: Rules.Stand = {}
	for owner, g in frames do
		local axes = {}
		for _, v in waxes do
			table.insert(axes, { BuildingFrame.worldVectorToPlate(g, v[1], v[2], v[3]) })
		end
		stand[owner] = Rules.standBox({ BuildingFrame.worldToPlate(g, wc[1], wc[2], wc[3]) }, axes, s.size)
	end
	return stand
end

-- a world kit: the edges with the given stands on frames, by name, and the zone of a point given in an owner's plan
-- terms (taken through that owner's frame, as a root's world position)
type World = {
	edges: { Edge },
	byName: { [string]: Edge },
	report: Rules.StandReport,
	zone: (owner: string, x: number, y: number, z: number) -> Rules.Zone?,
}
local function world(frames: Frames, specs: { Spec }): World
	local stands = {}
	for _, s in specs do
		table.insert(stands, standOf(frames, s))
	end
	local edges, report = Rules.edges(Kit.Detail, Park, K, stands)
	local byName = {}
	for _, e in edges do
		byName[e.name] = e
	end
	local nb = bottoms(frames)
	local function zone(owner: string, x: number, y: number, z: number): Rules.Zone?
		return Rules.zoneOf(edges, K, placed(frames, BuildingFrame.plateToWorld(frames[owner], x, y, z)), nb, ROOT_UP)
	end
	return { edges = edges, byName = byName, report = report, zone = zone }
end

-- the ring's flat south run (its entry's middle run), and a deck straddling it: along its middle DECK_LONG, from
-- DECK_IN inside its line to DECK_OUT outside it, its top DECK_RISE over the rail's top (the bays' deck stands over
-- GUST's band), DECK_T thick
local SOUTH = "South"
local function southEntry()
	for _, entry in K.Ring.Edges do
		if entry.Name == SOUTH then
			return entry
		end
	end
	error("no ring entry " .. SOUTH)
end
local RUN = SOUTH .. (#southEntry().Rail // 2)
local DECK_LONG, DECK_IN, DECK_OUT, DECK_RISE, DECK_T = 40, 10, 40, 10, 2
local base = world(FRAMES, {}).byName[RUN]
local DECK_TOP = base.guardTop + DECK_RISE
local function ringDeck(): Spec
	local mid = (base.a0 + base.a1) / 2
	local x, y = Rules.toPlan(base, mid, (DECK_OUT - DECK_IN) / 2, 0)
	return {
		owner = OWNER.Building,
		c = { x, y, DECK_TOP - DECK_T / 2 },
		ux = base.ux,
		uy = base.uy,
		size = { DECK_LONG, DECK_IN + DECK_OUT, DECK_T },
	}
end
-- a point in the south run's terms (a along from its middle, o out past its line, z plan) in the Building's plan
local function onRun(a: number, o: number, z: number): (number, number, number)
	local x, y = Rules.toPlan(base, (base.a0 + base.a1) / 2 + a, o, 0)
	return x, y, z
end
local STAND1 = Rules.StandEdge .. 1

-- Catches a rider caught as the car flies out past a guard: a sky car seat's tag exempts, any other seat or none
-- doesn't, and the root it spares is one the zones would catch (both scripts skip an exempt player before zoneOf).
test("a seated sky car rider past the edge is not caught", function()
	local seatTag = Kit.SkyCar.Names.SeatTag
	truthy(table.find(K.ExemptSeatTags, seatTag) ~= nil, "Kit.Updraft.ExemptSeatTags holds the sky car's seat tag")
	truthy(Rules.exempt({ seatTag }, K.ExemptSeatTags), "a sky car seat exempts its rider")
	truthy(not Rules.exempt(nil, K.ExemptSeatTags), "not seated: not exempt")
	truthy(not Rules.exempt({}, K.ExemptSeatTags), "an untagged seat: not exempt")
	truthy(not Rules.exempt({ K.StandTag }, K.ExemptSeatTags), "another tag: not exempt")
	local w = world(FRAMES, {})
	local z = w.zone(OWNER.Building, onRun(0, base.outer + K.BodyHalf + 1, base.floor + ROOT_UP))
	truthy(z ~= nil, "the rider's root past the run is in a zone, so only the exemption spares it")
end)

-- Catches a change to today's edges with no stand box: none passed and an empty list give the same edges, none a
-- stand's, no spared box oriented, so the published Configurations are as they were.
test("no stand box: the edges are today's", function()
	local plain = Rules.edges(Kit.Detail, Park, K)
	local empty, report = Rules.edges(Kit.Detail, Park, K, {})
	truthy(#plain == #empty and #report.unplaced == 0 and #report.shared == 0, "the same edges, nothing reported")
	for i, e in plain do
		local f = empty[i]
		truthy(e.stand == nil and f.stand == nil, e.name .. ": no stand flag")
		for _, k in Rules.NUMBERS do
			truthy(e[k] == f[k], e.name .. "." .. k)
		end
		truthy(#e.spared == #f.spared, e.name .. ": its spared boxes")
		for _, b in e.spared do
			truthy(b.ux == nil and b.uy == nil, e.name .. ": a spared box along plan x and y")
		end
	end
end)

-- Catches a deck the ring's band still catches: the box joins the Spared list of the ring entry it overlaps (every
-- run of it, one shared list, once), not a far entry's; its faces are the Building's edges.
test("a stand box overlapping a ring entry is in its Spared list", function()
	local w = world(FRAMES, { ringDeck() })
	truthy(#w.report.unplaced == 0 and #w.report.shared == 0, "placed, with one owner")
	local run = w.byName[RUN]
	truthy(#run.spared == 1, "the run it straddles spares it once")
	truthy(run.spared[1].ux ~= nil, "an oriented footprint")
	truthy(w.byName[SOUTH .. 1].spared == run.spared, "the entry's runs share the list")
	truthy(#w.byName["North1"].spared == 0, "a far entry doesn't take it")
	for n = 1, 4 do
		local f = w.byName[STAND1 .. Stand.Face .. n]
		truthy(f ~= nil and f.stand == true and f.owner == OWNER.Building, "face " .. n .. ": the Building's")
		near(f.floor, DECK_TOP, "face " .. n .. ": the box's top is its floor")
	end
end)

-- Catches a deck the ring's catch carries its walkers off: a body on the box past the rail is in no zone, where
-- without the box the ring's band takes it.
test("a body on a stand box is not caught", function()
	local x, y, z = onRun(0, DECK_OUT / 2, DECK_TOP + ROOT_UP)
	truthy(world(FRAMES, {}).zone(OWNER.Building, x, y, z) ~= nil, "without the box, the ring's band takes it")
	local w = world(FRAMES, { ringDeck() })
	truthy(w.zone(OWNER.Building, x, y, z) == nil, "on the box: no zone")
	truthy(w.zone(OWNER.Building, onRun(DECK_LONG / 2 - 1, DECK_OUT - 1, DECK_TOP + ROOT_UP)) == nil, "at its corner")
end)

-- Catches a deck with no guard of its own: a body past the box's outer face is in a stand face's band, set down
-- ReturnInset inside it on the box's top.
test("a body beyond a stand box's guard is caught and set down on the box", function()
	local w = world(FRAMES, { ringDeck() })
	local z = w.zone(OWNER.Building, onRun(0, DECK_OUT + K.BodyHalf + 1, DECK_TOP + ROOT_UP))
	truthy(z ~= nil and z.kind == Rules.Kind.Band and z.edge.stand == true, "a stand face's band")
	local zz = z :: Rules.Zone
	local sx, sy, sz = Rules.toPlan(zz.edge, zz.ra, zz.ro, zz.rh)
	local _, o = Rules.toLocal(base, sx, sy, 0)
	truthy(o > 0 and o < DECK_OUT, "set down on the deck, past the rail")
	near(sz, DECK_TOP, "on the box's top")
	truthy(w.zone(OWNER.Building, sx, sy, sz + ROOT_UP) == nil, "the set-down point is in no zone")
	-- past a side face, outside the rail: the side face takes it
	local s = w.zone(OWNER.Building, onRun(DECK_LONG / 2 + K.BodyHalf + 1, DECK_OUT / 2, DECK_TOP + ROOT_UP))
	truthy(s ~= nil and s.edge.stand == true, "past a side face outside the rail: a stand face")
end)

-- Catches a stand face catching where its owner's ground is: past the box's inner face (inside the rail, where a
-- lobby stands) and on GUST's eave inside the rail beside it, more than NetDepth under its top, nothing is caught.
test("a stand box's faces never catch inside the rail", function()
	local w = world(FRAMES, { ringDeck() })
	truthy(
		w.zone(OWNER.Building, onRun(0, -DECK_IN - K.BodyHalf - 2, DECK_TOP + ROOT_UP)) == nil,
		"past the inner face, inside the rail"
	)
	local eave = base.floor + ROOT_UP
	truthy(DECK_TOP - eave > K.NetDepth, "the eave is in a face's net depth")
	truthy(
		w.zone(OWNER.Building, onRun(DECK_LONG / 2 + K.BandSide, -base.inner - K.BodyHalf - 1, eave)) == nil,
		"on the eave inside the rail beside the box"
	)
	-- every base edge's set-down point stays out of every zone
	local nb = bottoms(FRAMES)
	for _, e in w.edges do
		if e.stand ~= true and e.live ~= false then
			local ra, ro, rh = Rules.returnPoint(e, K, (e.a0 + e.a1) / 2)
			local wx, wy, wz = BuildingFrame.plateToWorld(FRAMES[e.owner], Rules.toPlan(e, ra, ro, rh + ROOT_UP))
			local z = Rules.zoneOf(w.edges, K, placed(FRAMES, wx, wy, wz), nb, ROOT_UP)
			truthy(z == nil or z.edge.stand ~= true, e.name .. ": its set-down point in no stand's zone")
		end
	end
end)

-- Catches a footprint spared in the wrong owner's terms (gust-sky: the Building is turned -30.928 since turn 3): with
-- the building frame turned and raised, the box still joins its run, and spares and catches as on the site's axes.
test("a turned building frame: the box spares and catches in the Building's terms", function()
	local w = world(MOVED, { ringDeck() })
	truthy(#w.report.unplaced == 0 and #w.byName[RUN].spared == 1, "joined to its run")
	truthy(w.zone(OWNER.Building, onRun(0, DECK_OUT / 2, DECK_TOP + ROOT_UP)) == nil, "on the box: no zone")
	local z = w.zone(OWNER.Building, onRun(0, DECK_OUT + K.BodyHalf + 1, DECK_TOP + ROOT_UP))
	truthy(z ~= nil and z.edge.stand == true, "past its outer face: a stand face")
	near((z :: Rules.Zone).o, K.BodyHalf + 1, "out past the face, in the Building's terms")
end)

-- the bays' MOONLIGHT deck (set U, brief 68 bays: J x 79.55 to 178.45, J z 185.0 to 245.45, J x = plate x - 68, J z = 134
-- - plate y) over the ring's skewed south runs, its top BAY_RISE over every south rail top (the deck stands over GUST's
-- band); the rail's plan y at plate x by the south entry's rows
local BAY = { x0 = 79.55 + 68, x1 = 178.45 + 68, y0 = 134 - 245.45, y1 = 134 - 185.0 }
local BAY_RISE = 10
local function bayDeck(): (Spec, number)
	local top = -math.huge
	for _, row in southEntry().Rail do
		top = math.max(top, row[3] + BAY_RISE)
	end
	return {
		owner = OWNER.Building,
		c = { (BAY.x0 + BAY.x1) / 2, (BAY.y0 + BAY.y1) / 2, top - DECK_T / 2 },
		ux = 1,
		uy = 0,
		size = { BAY.x1 - BAY.x0, BAY.y1 - BAY.y0, DECK_T },
	},
		top
end
local function railY(x: number): number
	local rail = southEntry().Rail
	for i = 1, #rail - 1 do
		local p, q = rail[i], rail[i + 1]
		if (x - p[1]) * (x - q[1]) <= 0 then
			return p[2] + (q[2] - p[2]) * (x - p[1]) / (q[1] - p[1])
		end
	end
	error("no south rail at x " .. x)
end

-- Catches a stand face that takes nothing where the ring's runs are skewed to the hub (a run's sector slides along it
-- going out) or a ring run still catching on the deck: with the bays' MOONLIGHT box, on the site's axes and the turned
-- frame, every stud past its front face and past its side faces outside the rail is a stand face's band, set down on
-- the box, and every stud on it is in no zone.
test("the bays' MOONLIGHT box: every stud past its outer faces is taken and set down on it, none on it", function()
	for _, frames in { FRAMES, MOVED } do
		local spec, top = bayDeck()
		local w = world(frames, { spec })
		local out = K.BodyHalf + 1
		local h = top + ROOT_UP
		local points = {}
		for x = math.ceil(BAY.x0), math.floor(BAY.x1) do
			table.insert(points, { x, BAY.y0 - out })
		end
		for y = math.ceil(BAY.y0), math.floor(BAY.y1) do
			for _, x in { BAY.x0 - out, BAY.x1 + out } do
				if y < railY(x) - out then
					table.insert(points, { x, y })
				end
			end
		end
		for _, p in points do
			local z = w.zone(OWNER.Building, p[1], p[2], h)
			local label = string.format("(%.2f, %.2f)", p[1], p[2])
			truthy(z ~= nil and z.edge.stand == true and z.kind == Rules.Kind.Band, label .. ": a stand face's band")
			local zz = z :: Rules.Zone
			local sx, sy, sz = Rules.toPlan(zz.edge, zz.ra, zz.ro, zz.rh)
			truthy(sx > BAY.x0 and sx < BAY.x1 and sy > BAY.y0 and sy < BAY.y1, label .. ": set down on the box")
			near(sz, top, label .. ": on its top")
		end
		truthy(w.zone(OWNER.Building, (BAY.x0 + BAY.x1) / 2, BAY.y1 + out, h) == nil, "past its lobby face: nothing")
		-- and every stud on it is in no zone
		for x = math.ceil(BAY.x0), math.floor(BAY.x1) do
			for y = math.ceil(BAY.y0), math.floor(BAY.y1) do
				truthy(w.zone(OWNER.Building, x, y, h) == nil, string.format("on the box at (%d, %d)", x, y))
			end
		end
	end
end)

-- the fixture's guard that stands for ParkEdge1 (its EDGES' first, out -y; the bays' Sky Garden deck is past ParkEdge1)
-- and a deck past it, its inner face on the guard's centre line (over the shoe), PARK_DECK deep and wide from x 0, its
-- top the page's DECK.rise over the datum; a point d out past the line (along the guard's out) at x
local PARK_DECK, PARK_T = 78, 2
local GUARD1 = Park.EDGES[1]
local function parkDeck(): Spec
	return {
		owner = OWNER.Park,
		c = { PARK_DECK / 2, GUARD1.line + GUARD1.out * PARK_DECK / 2, Park.DECK.rise - PARK_T / 2 },
		ux = 1,
		uy = 0,
		size = { PARK_DECK, PARK_DECK, PARK_T },
	}
end
local function outPast(d: number): number
	return GUARD1.line + GUARD1.out * d
end

-- Catches the Sky Garden's gate (skygate-sky's point): a walk from the park through ParkEdge1's guard onto the deck,
-- down its middle and just inside its side face (the gate's end), is never caught (ParkEdge1 spares the box, and its
-- inner face catches nothing in the park), and a body past its front guard is set down on it.
test("a walk from the park through the gate onto a stand box is not caught", function()
	local w = world(FRAMES, { parkDeck() })
	truthy(#w.byName[Rules.ParkEdge .. 1].spared == 1, "ParkEdge1 spares the box")
	truthy(#w.byName[Rules.ParkEdge .. 2].spared == 0, "the far guard doesn't")
	truthy(#w.report.shared == 0, "one owner")
	truthy(w.byName[STAND1 .. Stand.Face .. 1].owner == OWNER.Park, "its faces are the park's")
	for _, x in { PARK_DECK / 2, K.BodyHalf } do
		for d = -20, PARK_DECK - 1, 0.5 do
			local floor = if d >= 0 then Park.DECK.rise else 0
			local z = w.zone(OWNER.Park, x, outPast(d), floor + ROOT_UP)
			truthy(
				z == nil,
				string.format("walking at x %g, %g out: caught by %s", x, d, if z ~= nil then z.edge.name else "")
			)
		end
	end
	local z = w.zone(OWNER.Park, PARK_DECK / 2, outPast(PARK_DECK + K.BodyHalf + 1), Park.DECK.rise + ROOT_UP)
	truthy(z ~= nil and z.edge.stand == true, "past the front guard: a stand face")
	local zz = z :: Rules.Zone
	local _, sy, sz = Rules.toPlan(zz.edge, zz.ra, zz.ro, zz.rh)
	local d = (sy - GUARD1.line) * GUARD1.out
	truthy(d > 0 and d < PARK_DECK, "set down on the deck")
	near(sz, Park.DECK.rise, "on its top")
end)

-- Catches a deck the ring's net still takes (gust-sky's nit; bays may be added anywhere, brief 68 item 45): a deck past
-- the run's band (beyond BandOut) but within NetOut, its top more than NetDepth under the run's floor, joins the run's
-- Spared list, and a body on it, which the net takes without it, is in no zone.
test("a stand box in a run's net only is spared", function()
	local drop, side = K.NetDepth * 2, DECK_LONG / 2
	local o = (K.BandOut + K.NetOut) / 2
	local x, y = onRun(0, o, 0)
	local top = base.floor - drop
	local spec: Spec = {
		owner = OWNER.Building,
		c = { x, y, top - DECK_T / 2 },
		ux = base.ux,
		uy = base.uy,
		size = { side * 2, side * 2, DECK_T },
	}
	local px, py, pz = onRun(0, o, top + ROOT_UP)
	local bare = world(FRAMES, {}).zone(OWNER.Building, px, py, pz)
	truthy(bare ~= nil and bare.kind ~= Rules.Kind.Band, "without the box, the run's net takes the point")
	local w = world(FRAMES, { spec })
	truthy(#w.byName[RUN].spared == 1, "the run spares it")
	truthy(w.zone(OWNER.Building, px, py, pz) == nil, "on the box: no zone")
end)

-- Catches a box silently dropped: one that meets no edge's band is reported, with no faces.
test("a stand box meeting no edge is reported and left out", function()
	local far = ringDeck()
	far.c = { far.c[1], far.c[2], far.c[3] }
	local x, y = onRun(0, K.NetOut * 2, 0)
	far.c[1], far.c[2] = x, y
	local w = world(FRAMES, { far })
	truthy(#w.report.unplaced == 1 and w.report.unplaced[1] == 1, "reported")
	truthy(w.byName[STAND1 .. Stand.Face .. 1] == nil, "no faces")
end)

-- Catches a client that reads a stand face or an oriented spared box as a plain one: published and read back
-- (UpdraftRules.fromConfig), the stand flag and the footprint's axis survive.
test("published: a stand face and an oriented spared box read back whole", function()
	local w = world(FRAMES, { ringDeck() })
	local function readBack(e: Edge): Edge
		local children = {}
		for _, b in e.spared do
			table.insert(children, function(k: string): any
				return if k == Rules.CHILD then Rules.Child.Spared else (b :: any)[k]
			end)
		end
		return Rules.fromConfig(function(k: string): any
			return (e :: any)[k]
		end, children)
	end
	local face = readBack(w.byName[STAND1 .. Stand.Face .. 1])
	truthy(face.stand == true, "the stand flag")
	local run = readBack(w.byName[RUN])
	truthy(run.stand == nil, "a ring run: no flag")
	for _, list in { Rules.SPARED, Rules.SPARED_AXIS } do
		for _, k in list do
			truthy(run.spared[1][k] == w.byName[RUN].spared[1][k], "spared " .. k)
		end
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("updraft_skycar: " .. table.concat(failed, ", "))
end
