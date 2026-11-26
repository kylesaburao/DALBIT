--!strict
-- Offline tests for the show coordination layer's fixture orders (studio/club/client/Show/Coord/FixtureOrders.luau,
-- brief 85 item 2) on the real venues: ECLIPSE's lasers (LaserVenueInput), heads (EclipseManifest), pars, strobes and halo
-- LED arcs from the Plan, and the stadium's SeoulShowPlan rows, both under Kit.ShowCoord.Orders' rules. Each check names
-- the failure it catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_orders.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and the Roblox stubs' host in as `...`. It prints one line per check and the totals; it
-- exits with an error when a check fails.
local kitSrc, stubsSrc = ...
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordTypes = require("../../client/Show/Coord/CoordTypes")
local EclipseManifest = require("../../client/EclipseManifest")
local FixtureOrders = require("../../client/Show/Coord/FixtureOrders")
local LaserVenueInput = require("../../client/Show/Laser/LaserVenueInput")
local SeoulShowPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local ShowNames = require("../../client/Show/ShowNames")
local Kit, Plan = require("../KitShim")(kitSrc, stubsSrc)

type Site = CoordTypes.Site
type Orders = CoordTypes.Orders
type Order = CoordTypes.Order
type FixtureRef = CoordTypes.FixtureRef
type Anchors = CoordTypes.Anchors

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

local ORDER = CoordNames.Order
local LAYER = CoordNames.Layer
local ECLIPSE_ID = Kit.ShowVenues.eclipse.Id
local STADIUM_ID = Kit.ShowVenues.hanmadang.Id
local ECLIPSE_RULES: CoordTypes.OrderRules = Kit.ShowCoord.Orders[ECLIPSE_ID]
local STADIUM_RULES: CoordTypes.OrderRules = Kit.ShowCoord.Orders[STADIUM_ID]
local TURN_DEGREES = 360

local function warn() end

local function point(x: number, y: number): CoordTypes.Vec3
	return { x = x, y = y, z = 0 }
end

-- a point of a plan oval { cx, cy, rx, ry } at a plan angle in degrees
local function onOval(oval: { number }, degrees: number): CoordTypes.Vec3
	local radians = math.rad(degrees)
	return point(oval[1] + oval[3] * math.cos(radians), oval[2] + oval[4] * math.sin(radians))
end

local function site(layer: string, index: number, id: string, position: CoordTypes.Vec3): Site
	return { ref = { layer = layer, index = index, id = id }, position = position }
end

local function build(venue: string, sites: { Site }, anchors: Anchors, rules: CoordTypes.OrderRules): Orders
	local out = FixtureOrders.build(venue, sites, anchors, rules)
	assert(out.ok, venue .. ": build failed")
	return out.value
end

-- the ids of a group, as a set
local function idSet(group: { FixtureRef }): { [string]: boolean }
	local set: { [string]: boolean } = {}
	for _, ref in group do
		set[ref.id] = true
	end
	return set
end

-- true when the group's ids of layer are exactly ids
local function groupIs(group: { FixtureRef }, layer: string, ids: { string }): boolean
	local have: { [string]: boolean } = {}
	local count = 0
	for _, ref in group do
		if ref.layer == layer then
			have[ref.id] = true
			count += 1
		end
	end
	if count ~= #ids then
		return false
	end
	for _, id in ids do
		if not have[id] then
			return false
		end
	end
	return true
end

-- true when every site is in exactly one group of the order
local function partitions(order: Order, sites: { Site }): boolean
	local counts: { [string]: number } = {}
	for _, group in order.groups do
		for _, ref in group do
			local key = ref.layer .. "/" .. ref.id
			counts[key] = (counts[key] or 0) + 1
		end
	end
	for _, s in sites do
		if counts[s.ref.layer .. "/" .. s.ref.id] ~= 1 then
			return false
		end
	end
	return true
end

-- ECLIPSE ---------------------------------------------------------------------------------------------------------

local eclipseInput = LaserVenueInput.eclipse(Plan, Kit, ECLIPSE_ID, warn)
assert(eclipseInput ~= nil, "ECLIPSE's laser input")
local eclipseSites: { Site } = {}
local function addEclipse(layer: string, id: string, position: CoordTypes.Vec3)
	table.insert(eclipseSites, site(layer, #eclipseSites + 1, id, position))
end
for _, emitter in eclipseInput.emitters do
	addEclipse(LAYER.Lasers, emitter.id, point(emitter.position.x, emitter.position.y))
end
-- the manifest is in world frame: plan north is world -z
for _, head in EclipseManifest.build(Plan, Kit).fixtures do
	addEclipse(LAYER.Heads, head.id, point(head.position.x, -head.position.z))
end
for _, degrees in Plan.WASH_PARS do
	addEclipse(LAYER.Wash, string.format("Par%g", degrees), onOval(Plan.HALO_OUTER, degrees))
end
for _, degrees in Plan.HALO_OUTER_STROBES do
	addEclipse(LAYER.Strobes, string.format("Strobe%g", degrees), onOval(Plan.HALO_OUTER, degrees))
end
for _, degrees in Plan.HALO_INNER_STROBES do
	addEclipse(LAYER.Strobes, string.format("Strobe%g", degrees), onOval(Plan.HALO_INNER, degrees))
end
-- the LED's eight elements (the spec's keys), each at its centre: the DJ light at the stage point, the wall, the halo's
-- four arcs on the outer oval at plan angles 0, 90, 180 and 270, the inner ring and the corona at their ovals' centres
local LED_ELEMENTS: { { id: string, at: CoordTypes.Vec3 } } = {
	{ id = "dj", at = point(Plan.CLUB_LASER_STAGE[1], Plan.CLUB_LASER_STAGE[2]) },
	{
		id = "wall",
		at = point(
			(Plan.CLUB_LED_WALL[1] + Plan.CLUB_LED_WALL[3]) / 2,
			(Plan.CLUB_LED_WALL[2] + Plan.CLUB_LED_WALL[4]) / 2
		),
	},
	{ id = "haloE", at = onOval(Plan.HALO_OUTER, 0) },
	{ id = "haloN", at = onOval(Plan.HALO_OUTER, 90) },
	{ id = "haloW", at = onOval(Plan.HALO_OUTER, 180) },
	{ id = "haloS", at = onOval(Plan.HALO_OUTER, 270) },
	{ id = "inner", at = point(Plan.HALO_INNER[1], Plan.HALO_INNER[2]) },
	{ id = "corona", at = point(Plan.CORONA[1], Plan.CORONA[2]) },
}
for _, element in LED_ELEMENTS do
	addEclipse(LAYER.Led, element.id, element.at)
end
-- the DJ point only gives the room axis and the depths' zero here: the stage point is on the axis, and rows and
-- quarters are the same wherever on it the DJ's floor point sits
local eclipseAnchors: Anchors = {
	dj = point(Plan.CLUB_LASER_STAGE[1], Plan.CLUB_LASER_STAGE[2]),
	centre = point(Plan.CLUB_LASER_FLOOR[1], Plan.CLUB_LASER_FLOOR[2]),
	mirrorNormal = point(0, 1),
}
local eclipse = build(ECLIPSE_ID, eclipseSites, eclipseAnchors, ECLIPSE_RULES)

check(
	#eclipseSites == 12 + 12 + 4 + 6 + 8,
	`ECLIPSE's sites are its 12 lasers, 12 heads, 4 pars, 6 strobes and 8 LED elements ({#eclipseSites})`
)
check(
	partitions(eclipse[ORDER.Rows], eclipseSites) and #eclipse[ORDER.Rows].groups == ECLIPSE_RULES.Rows,
	"every ECLIPSE fixture is in exactly one of Rows' groups (catches a site lost or counted twice)"
)
-- the inner ring and the corona stand on the centre, which has no angle: they are in no quarter
local offCentre: { Site } = {}
for _, s in eclipseSites do
	if s.ref.id ~= "inner" and s.ref.id ~= "corona" then
		table.insert(offCentre, s)
	end
end
check(
	partitions(eclipse[ORDER.Quarters], offCentre) and #eclipse[ORDER.Quarters].groups == ECLIPSE_RULES.Quarters,
	"every ECLIPSE fixture off the centre is in exactly one of Quarters' groups"
)
check(
	FixtureOrders.rankOf(eclipse[ORDER.Quarters], { layer = LAYER.Led, index = 0, id = "inner" }) == nil
		and FixtureOrders.rankOf(eclipse[ORDER.Quarters], { layer = LAYER.Led, index = 0, id = "corona" }) == nil,
	"a site on the centre (the inner ring, the corona) is in no quarter"
)
check(#eclipse[ORDER.All].groups == 1 and partitions(eclipse[ORDER.All], eclipseSites), "All holds every site once")
check(eclipse[ORDER.Blocks] == nil, "ECLIPSE builds only the orders its rules name (no blocks)")

do
	local rows = eclipse[ORDER.Rows].groups
	check(
		groupIs(rows[1], LAYER.Lasers, { "Booth1", "Booth2", "Booth3", "Booth4", "Stacks1", "Stacks2" })
			and groupIs(rows[2], LAYER.Lasers, { "Walls4", "Walls6" })
			and groupIs(rows[3], LAYER.Lasers, { "Walls3", "Walls5" })
			and groupIs(rows[4], LAYER.Lasers, { "Walls1", "Walls2" }),
		"the lasers' rows are the spec's: the DJ's six, Walls4 and 6, Walls3 and 5, Walls1 and 2"
	)
	check(
		groupIs(rows[1], LAYER.Heads, { "outer_0", "flood_22.5", "flood_337.5" })
			and groupIs(rows[2], LAYER.Heads, { "inner_45", "inner_315" })
			and groupIs(rows[3], LAYER.Heads, { "outer_90", "outer_270", "inner_135", "inner_225" })
			and groupIs(rows[4], LAYER.Heads, { "outer_180", "flood_157.5", "flood_202.5" }),
		"the heads' rows are the spec's: H1 H9 H12, H5 H8, H2 H4 H6 H7, H3 H10 H11"
	)
	check(
		groupIs(rows[1], LAYER.Wash, { "Par67.5", "Par292.5" })
			and groupIs(rows[2], LAYER.Wash, { "Par112.5", "Par247.5" }),
		"the pars' two depths are rows 1 and 2 of their layer: the front pair (67.5, 292.5), then the back pair"
	)
	-- rows run front to back: no site of a later row is nearer the DJ than one of an earlier row, per layer
	local byId: { [string]: Site } = {}
	for _, s in eclipseSites do
		byId[s.ref.layer .. "/" .. s.ref.id] = s
	end
	local ordered = true
	for _, layer in { LAYER.Lasers, LAYER.Heads, LAYER.Wash, LAYER.Strobes, LAYER.Led } do
		local previousFarthest = -math.huge
		for _, group in rows do
			local nearest, farthest = math.huge, -math.huge
			for _, ref in group do
				if ref.layer == layer then
					local d = eclipseAnchors.dj.x - byId[layer .. "/" .. ref.id].position.x
					nearest, farthest = math.min(nearest, d), math.max(farthest, d)
				end
			end
			if nearest < math.huge then
				ordered = ordered and nearest >= previousFarthest
				previousFarthest = farthest
			end
		end
	end
	check(ordered, "ECLIPSE's rows are ordered by distance from the DJ per layer (catches rows out of order)")
	check(
		FixtureOrders.rankOf(eclipse[ORDER.Rows], { layer = LAYER.Lasers, index = 0, id = "Walls1" }) == 3
			and FixtureOrders.rankOf(eclipse[ORDER.Rows], { layer = LAYER.Lasers, index = 0, id = "none" }) == nil,
		"rankOf is the 0-based group of a fixture, nil for one the order doesn't hold"
	)
end

do
	local quarters = eclipse[ORDER.Quarters].groups
	check(
		groupIs(quarters[1], LAYER.Heads, { "outer_0", "flood_22.5", "flood_337.5" })
			and groupIs(quarters[2], LAYER.Heads, { "outer_90", "inner_45", "inner_135" })
			and groupIs(quarters[3], LAYER.Heads, { "outer_180", "flood_157.5", "flood_202.5" })
			and groupIs(quarters[4], LAYER.Heads, { "outer_270", "inner_225", "inner_315" }),
		"the heads' quarters E, N, W, S are the spec's: H1 H9 H12, H2 H5 H6, H3 H10 H11, H4 H7 H8"
	)
	check(
		groupIs(quarters[1], LAYER.Led, { "dj", "wall", "haloE" })
			and groupIs(quarters[2], LAYER.Led, { "haloN" })
			and groupIs(quarters[3], LAYER.Led, { "haloW" })
			and groupIs(quarters[4], LAYER.Led, { "haloS" }),
		"the halo's LED arcs take the heads' quarters (the DJ light and the wall lie on the east axis)"
	)
	check(
		groupIs(quarters[2], LAYER.Wash, { "Par67.5", "Par112.5" })
			and groupIs(quarters[4], LAYER.Wash, { "Par247.5", "Par292.5" }),
		"the north pars are with quarter N and the south pars with quarter S"
	)
end

do
	local mirror = eclipse[ORDER.Mirror].groups
	local byId: { [string]: Site } = {}
	for _, s in eclipseSites do
		byId[s.ref.layer .. "/" .. s.ref.id] = s
	end
	local function lateral(ref: FixtureRef): number
		return byId[ref.layer .. "/" .. ref.id].position.y - eclipseAnchors.centre.y
	end
	local pairsOk = true
	for _, group in mirror do
		if #group == 2 then
			pairsOk = pairsOk and group[1].layer == group[2].layer and lateral(group[1]) * lateral(group[2]) < 0
		end
	end
	check(
		partitions(eclipse[ORDER.Mirror], eclipseSites) and pairsOk,
		"every mirror pair is two fixtures of one layer on opposite sides of the line"
	)
	check(
		groupIs(mirror[1], LAYER.Lasers, { "Booth2", "Booth3" })
			and groupIs(mirror[2], LAYER.Lasers, { "Booth1", "Booth4" }),
		"the booth lasers pair from the line outward: Booth2 and 3, then Booth1 and 4"
	)
	-- a heads pair is symmetric: the same place along the room, equal distance either side
	local symmetric = true
	for _, group in mirror do
		if #group == 2 and group[1].layer == LAYER.Heads then
			local a, b = byId["Heads/" .. group[1].id], byId["Heads/" .. group[2].id]
			symmetric = symmetric
				and math.abs(a.position.x - b.position.x) < 1e-6
				and math.abs(lateral(group[1]) + lateral(group[2])) < 1e-6
		end
	end
	check(symmetric, "the heads' mirror pairs are symmetric about the line")
	local halves = eclipse[ORDER.Halves].groups
	check(
		#halves == 2
			and groupIs(halves[1], LAYER.Lasers, { "Booth3", "Booth4", "Stacks2", "Walls2", "Walls3", "Walls4" }),
		"Halves is the north side then the south (Booth3, Booth4, Stacks2 and the north walls first)"
	)
end

do
	-- the strobes' ring order (RISER's chase): the inner two, then the outer four in the plan's angle order, in the
	-- order the group lists them
	local rings = eclipse[ORDER.Rings].groups
	local inner, outer = {}, {}
	for _, ref in rings[1] do
		if ref.layer == LAYER.Strobes then
			table.insert(inner, ref.id)
		end
	end
	for _, ref in rings[2] do
		if ref.layer == LAYER.Strobes then
			table.insert(outer, ref.id)
		end
	end
	check(#rings == ECLIPSE_RULES.Rings, "ECLIPSE's Rings has Rules.Rings groups")
	check(
		table.concat(inner, ",") == "Strobe90,Strobe270"
			and table.concat(outer, ",") == "Strobe45,Strobe135,Strobe225,Strobe315",
		"the strobes' rings are the inner 90, 270 then the outer 45, 135, 225, 315, each in azimuth order"
	)
	local ringed = true
	for _, group in rings do
		for _, ref in group do
			ringed = ringed and FixtureOrders.rankOf(eclipse[ORDER.Rings], ref) ~= nil
		end
	end
	check(ringed, "every ECLIPSE ring member has a rank")
end

do
	local stations = eclipse[ORDER.Stations].groups
	local fence = ECLIPSE_RULES.Fence :: { { string } }
	check(#stations == ECLIPSE_RULES.Stations, "Stations has Rules.Stations groups")
	local lasers = true
	for k, ids in fence do
		lasers = lasers and groupIs(stations[k], LAYER.Lasers, ids)
	end
	check(lasers, "the lasers' stations are Rules.Fence's by id (FRONT, NE, NW, SW, SE)")
	check(
		groupIs(stations[1], LAYER.Heads, { "outer_0", "flood_22.5", "flood_337.5" })
			and groupIs(stations[3], LAYER.Heads, { "outer_90", "inner_45", "inner_135" })
			and groupIs(stations[5], LAYER.Heads, { "outer_180", "flood_157.5", "flood_202.5" })
			and groupIs(stations[7], LAYER.Heads, { "outer_270", "inner_225", "inner_315" })
			and #stations[2] == #fence[2]
			and #stations[4] == #fence[4],
		"the heads' quarters take stations 1, 3, 5, 7 and the sides between hold only lasers"
	)
	check(
		groupIs(stations[3], LAYER.Wash, { "Par67.5", "Par112.5" })
			and groupIs(stations[7], LAYER.Wash, { "Par247.5", "Par292.5" })
			and groupIs(stations[1], LAYER.Led, { "haloE" })
			and groupIs(stations[1], LAYER.Strobes, {}),
		"the pars and LED arcs follow the heads' stations and the strobes are in none"
	)
	check(
		FixtureOrders.rankOf(eclipse[ORDER.Stations], { layer = LAYER.Led, index = 0, id = "dj" }) == nil
			and FixtureOrders.rankOf(eclipse[ORDER.Stations], { layer = LAYER.Led, index = 0, id = "wall" }) == nil
			and FixtureOrders.rankOf(eclipse[ORDER.Stations], { layer = LAYER.Led, index = 0, id = "inner" }) == nil
			and FixtureOrders.rankOf(eclipse[ORDER.Stations], { layer = LAYER.Led, index = 0, id = "corona" })
				== nil,
		"the DJ light, the LED wall, the inner ring and the corona are in no station (they only hold)"
	)
	local mixes = false
	for _, ref in stations[1] do
		mixes = mixes or ref.layer == LAYER.Lasers
	end
	local heads = false
	for _, ref in stations[1] do
		heads = heads or ref.layer == LAYER.Heads
	end
	check(mixes and heads, "a station mixes layers (station 1 holds the front lasers and quarter E's heads)")
	check(
		FixtureOrders.rankOf(eclipse[ORDER.Stations], { layer = LAYER.Lasers, index = 0, id = "Booth1" }) == nil,
		"a laser of no fence side (a booth laser) is in no station"
	)
end

-- the ids of a layer's groups of an order, each group's ids joined: the layer-local view a plan's `groups` index
local function localIds(orders: Orders, name: string, layer: string): { string }
	local out: { string } = {}
	for _, group in FixtureOrders.groupsOf(orders, name, layer) do
		local ids: { string } = {}
		for _, ref in group do
			table.insert(ids, ref.id)
		end
		table.sort(ids)
		table.insert(out, table.concat(ids, ","))
	end
	return out
end

-- the layer-local groups, numbered 1.. in rank, with a group of no member of the layer left out
do
	check(
		table.concat(localIds(eclipse, ORDER.Rows, LAYER.Lasers), ";")
			== "Booth1,Booth2,Booth3,Booth4,Stacks1,Stacks2;Walls4,Walls6;Walls3,Walls5;Walls1,Walls2",
		"groupsOf: the lasers' rows are groups 1 to 4 of their layer"
	)
	check(
		table.concat(localIds(eclipse, ORDER.Rows, LAYER.Wash), ";") == "Par292.5,Par67.5;Par112.5,Par247.5",
		"groupsOf: the pars, with two depths, have two row groups (1 front, 2 back), not four"
	)
	check(
		table.concat(localIds(eclipse, ORDER.Stations, LAYER.Lasers), ";")
			== "Stacks1,Stacks2;Walls4;Walls2,Walls3;Walls1,Walls5;Walls6",
		"groupsOf: the lasers' stations are FRONT, NE, NW, SW, SE as groups 1 to 5 (the empty stations left out)"
	)
	check(
		#FixtureOrders.groupsOf(eclipse, ORDER.Stations, LAYER.Heads) == 4,
		"groupsOf: the heads have the four quarter stations"
	)
	check(
		#FixtureOrders.groupsOf(eclipse, ORDER.Blocks, LAYER.Heads) == 0,
		"groupsOf: an order not built has no groups"
	)
end

-- the per-site orders: one site to a group
do
	local function ids(name: string, layer: string): string
		local out: { string } = {}
		for _, group in FixtureOrders.groupsOf(eclipse, name, layer) do
			assert(#group == 1, name .. ": a group of a layer holds one site")
			table.insert(out, group[1].id)
		end
		return table.concat(out, ",")
	end
	-- Lanes: south first; the spec's CANOPY booth lasers and RUNWAY's [Stacks1, Booth1 to Booth4, Stacks2]
	local lanes = ids(ORDER.Lanes, LAYER.Lasers)
	check(
		string.find(lanes, "Stacks1,Booth1,Booth2,Booth3,Booth4,Stacks2", 1, true) ~= nil,
		"Lanes runs the lasers south to north: Stacks1, Booth1 to Booth4, Stacks2 (CANOPY's booths, RUNWAY's six)"
	)
	check(
		ids(ORDER.Lanes, LAYER.Heads):sub(1, 8) == "outer_27",
		"Lanes gives the heads from the south (outer_270 first)"
	)
	-- Depth: nearest the DJ first
	check(
		ids(ORDER.Depth, LAYER.Led) == "wall,dj,haloE,corona,haloN,haloS,inner,haloW",
		"Depth orders the LED elements by distance from the DJ: wall, dj, the east arc, the north-south tie by id, the west arc"
	)
	local nearestFirst = true
	for _, name in { LAYER.Lasers, LAYER.Heads } do
		local previous = -math.huge
		for _, group in FixtureOrders.groupsOf(eclipse, ORDER.Depth, name) do
			for _, s in eclipseSites do
				if s.ref.layer == name and s.ref.id == group[1].id then
					local depth = eclipseAnchors.dj.x - s.position.x
					nearestFirst = nearestFirst and depth >= previous - 1e-9
					previous = depth
				end
			end
		end
	end
	check(nearestFirst, "Depth runs the lasers and heads from the DJ outward")
	-- RingSites: the strobes outer first then inner, each by azimuth
	check(
		ids(ORDER.RingSites, LAYER.Strobes) == "Strobe45,Strobe135,Strobe225,Strobe315,Strobe90,Strobe270",
		"RingSites gives the strobes the spec's order: outer 45, 135, 225, 315 then inner 90, 270"
	)
	local everySite = true
	for _, name in { ORDER.Lanes, ORDER.Depth, ORDER.RingSites } do
		for _, layer in { LAYER.Lasers, LAYER.Heads, LAYER.Wash, LAYER.Strobes, LAYER.Led } do
			local count = 0
			for _, group in FixtureOrders.groupsOf(eclipse, name, layer) do
				count += #group
			end
			local want = 0
			for _, s in eclipseSites do
				want += if s.ref.layer == layer then 1 else 0
			end
			everySite = everySite and count == want
		end
	end
	check(everySite, "each per-site order holds every site of every layer exactly once")
end

-- the stadium -----------------------------------------------------------------------------------------------------

local P = SeoulShowPlan.Production
local LAYER_OF: { [string]: string } = {
	[P.Names.Family.Laser] = LAYER.Lasers,
	Head = LAYER.Heads,
	LedBar = LAYER.LedBars,
	LedStrip = LAYER.Led,
	Wash = LAYER.Wash,
}
local stadiumSites: { Site } = {}
for _, row in P.Fixtures do
	local layer = LAYER_OF[row.Family]
	if layer ~= nil then
		table.insert(stadiumSites, {
			ref = { layer = layer, index = #stadiumSites + 1, id = row.Id },
			position = point(row.Position.x, row.Position.y),
			azimuth = row.Azimuth,
			pylon = row.Pylon,
		})
	end
end
local stageFront = LaserVenueInput.stageFront(SeoulShowPlan, warn)
assert(stageFront ~= nil, "the stadium's stage front")
local centre = point(P.Anchors.FloorCentre.x, P.Anchors.FloorCentre.y)
local stadiumAnchors: Anchors = {
	dj = point(centre.x + math.cos(stageFront), centre.y + math.sin(stageFront)),
	centre = centre,
	mirrorNormal = point(math.cos(stageFront), math.sin(stageFront)),
}
local stadium = build(STADIUM_ID, stadiumSites, stadiumAnchors, STADIUM_RULES)

local function radius(s: Site): number
	return math.sqrt((s.position.x - centre.x) ^ 2 + (s.position.y - centre.y) ^ 2)
end
local stadiumById: { [string]: Site } = {}
for _, s in stadiumSites do
	stadiumById[s.ref.id] = s
end

check(
	#stadiumSites == 92 + 72 + 24 + 30 + 24 and #stadiumSites > 0,
	`the stadium's sites are its 92 lasers, 72 heads, 24 LED bars, 30 LED strips and 24 washes ({#stadiumSites})`
)
check(
	stadium[ORDER.Rows] == nil and stadium[ORDER.Quarters] == nil and stadium[ORDER.Stations] == nil,
	"the stadium builds only the orders its rules name (no rows, quarters or stations)"
)

do
	local blocks = stadium[ORDER.Blocks]
	check(
		#blocks.groups == #P.Pylons,
		`the stadium's blocks are counted from its pylons ({#blocks.groups} of {#P.Pylons})`
	)
	check(
		partitions(blocks, stadiumSites),
		"every stadium fixture is in exactly one block (catches a site in no slice or two)"
	)
	-- the pylon heads of one pylon are in one block, and the eight pylons in eight blocks
	local blockOfPylon: { [number]: number } = {}
	local consistent = true
	for k, group in blocks.groups do
		for _, ref in group do
			local s = stadiumSites[ref.index]
			local pylon = s.pylon
			if pylon ~= nil and pylon >= 1 then
				consistent = consistent and (blockOfPylon[pylon] == nil or blockOfPylon[pylon] == k)
				blockOfPylon[pylon] = k
			end
		end
	end
	local distinct: { [number]: boolean } = {}
	for _, k in blockOfPylon do
		distinct[k] = true
	end
	local pylons, blocksUsed = 0, 0
	for _ in blockOfPylon do
		pylons += 1
	end
	for _ in distinct do
		blocksUsed += 1
	end
	check(
		consistent and pylons == #P.Pylons and blocksUsed == pylons,
		"each pylon's fixtures are in a block of their own"
	)
	-- numbered from the stage front by rising bearing: the first block's pylon is nearest the front and the offsets rise
	local frontBearing = math.deg(stageFront) % TURN_DEGREES
	local mean: { number } = {}
	for k, group in blocks.groups do
		local x, y = 0, 0
		for _, ref in group do
			local s = stadiumSites[ref.index]
			if s.pylon ~= nil and s.pylon >= 1 then
				x += math.cos(math.rad(s.azimuth :: number))
				y += math.sin(math.rad(s.azimuth :: number))
			end
		end
		mean[k] = math.deg(math.atan2(y, x)) % TURN_DEGREES
	end
	local nearestFront = true
	for k = 2, #mean do
		local function gap(b: number): number
			return math.abs((b - frontBearing + 180) % TURN_DEGREES - 180)
		end
		nearestFront = nearestFront and gap(mean[1]) <= gap(mean[k])
	end
	local rising = true
	for k = 2, #mean do
		rising = rising and (mean[k] - mean[1]) % TURN_DEGREES > (mean[k - 1] - mean[1]) % TURN_DEGREES
	end
	check(nearestFront, "block 1 is the pylon nearest the stage front")
	check(rising, "the blocks are numbered by rising bearing from the stage front")
	-- the spec's front half is blocks 7, 8, 1 and 2: each block is whole in one half and none is in both
	local halves = stadium[ORDER.Halves].groups
	local inHalf: { [string]: number } = {}
	for half, group in halves do
		for _, ref in group do
			inHalf[ref.id] = if inHalf[ref.id] == nil then half else 0
		end
	end
	local whole, spec = true, true
	local front: { [number]: boolean } = { [1] = true, [2] = true, [7] = true, [8] = true }
	for k, group in blocks.groups do
		for _, ref in group do
			whole = whole and inHalf[ref.id] ~= nil and inHalf[ref.id] ~= 0 and inHalf[ref.id] == inHalf[group[1].id]
			spec = spec and (inHalf[ref.id] == 1) == (front[k] == true)
		end
	end
	check(#halves == 2 and whole, "no stadium block is split across the halves or sits in both")
	check(spec, "the stadium's front half is blocks 7, 8, 1 and 2")
end

do
	local rings = stadium[ORDER.Rings]
	check(partitions(rings, stadiumSites), "every stadium fixture is in exactly one ring")
	check(
		#rings.groups == #(STADIUM_RULES.RingEdges :: { number }) + 1,
		"the rings are the bands between Rules.RingEdges"
	)
	local ordered, sorted = true, true
	local previousFarthest = -math.huge
	for _, group in rings.groups do
		local nearest, farthest = math.huge, -math.huge
		local previous: Site? = nil
		for _, ref in group do
			local s = stadiumById[ref.id]
			nearest, farthest = math.min(nearest, radius(s)), math.max(farthest, radius(s))
			if previous ~= nil then
				sorted = sorted and radius(previous) <= radius(s)
			end
			previous = s
		end
		ordered = ordered and nearest >= previousFarthest
		previousFarthest = farthest
	end
	check(ordered, "the rings run by radius from the stage (catches a ring out of order)")
	check(sorted, "each ring is sorted by RingSort's first key, radius")
	local function ringOf(id: string): number
		return FixtureOrders.rankOf(rings, { layer = stadiumById[id].ref.layer, index = 0, id = id }) :: number
	end
	local deck, rim, headRing, outerLaser, ledStrip = nil, nil, nil, nil, nil
	for _, s in stadiumSites do
		local r = radius(s)
		if s.ref.layer == LAYER.Lasers and r < 40 and deck == nil then
			deck = ringOf(s.ref.id)
		elseif s.ref.layer == LAYER.Lasers and r > 210 and rim == nil then
			rim = ringOf(s.ref.id)
		elseif s.ref.layer == LAYER.Heads and r > 135 and r < 142 and headRing == nil then
			headRing = ringOf(s.ref.id)
		elseif s.ref.layer == LAYER.Lasers and r > 143 and r < 148 and outerLaser == nil then
			outerLaser = ringOf(s.ref.id)
		elseif s.ref.layer == LAYER.Led and r > 144 and r < 148 and ledStrip == nil then
			ledStrip = ringOf(s.ref.id)
		end
	end
	local first = stadium[ORDER.RingSites].groups[1][1]
	local lastLaser: Site? = nil
	for _, group in FixtureOrders.groupsOf(stadium, ORDER.RingSites, LAYER.Lasers) do
		lastLaser = stadiumById[group[1].id]
	end
	local firstLaser = stadiumById[FixtureOrders.groupsOf(stadium, ORDER.RingSites, LAYER.Lasers)[1][1].id]
	check(
		first ~= nil and lastLaser ~= nil and radius(firstLaser) > radius(lastLaser :: Site),
		"RingSites starts at the outer ring and ends at the inner (the stadium's lasers, rim first, deck last)"
	)
	check(deck == 0 and rim == #rings.groups - 1, "the deck lasers are the first ring and the rim lasers the last")
	check(
		headRing ~= nil and headRing == outerLaser and outerLaser == ledStrip,
		"the outer head ring, the outer laser ring and its LED strip share one ring"
	)
end

-- failures --------------------------------------------------------------------------------------------------------

do
	local function reason(sites: { Site }, anchors: Anchors, rules: CoordTypes.OrderRules): string?
		local out = FixtureOrders.build(ECLIPSE_ID, sites, anchors, rules)
		return if out.ok then nil else out.reason
	end
	local twice = { eclipseSites[1], eclipseSites[1] }
	check(reason(twice, eclipseAnchors, ECLIPSE_RULES) == ShowNames.Reason.InvalidInput, "a ref twice is InvalidInput")
	check(
		reason({ site(LAYER.Heads, 1, "", point(0, 0)) }, eclipseAnchors, ECLIPSE_RULES)
			== ShowNames.Reason.InvalidInput,
		"a site with no id is InvalidInput"
	)
	check(
		reason(eclipseSites, eclipseAnchors, {}) == ShowNames.Reason.InvalidInput,
		"rules naming no order are InvalidInput"
	)
	check(
		reason(eclipseSites, eclipseAnchors, { Stations = ECLIPSE_RULES.Stations }) == ShowNames.Reason.InvalidInput,
		"Stations with no Quarters is InvalidInput"
	)
	check(
		reason(
			eclipseSites,
			{ dj = eclipseAnchors.centre, centre = eclipseAnchors.centre, mirrorNormal = point(0, 1) },
			ECLIPSE_RULES
		) == ShowNames.Reason.InvalidInput,
		"anchors with the DJ on the centre have no room axis: InvalidInput"
	)
	check(
		reason(eclipseSites, eclipseAnchors, { Blocks = true }) == ShowNames.Reason.InvalidInput,
		"Blocks with no pylon site is InvalidInput"
	)
	local again = build(ECLIPSE_ID, eclipseSites, eclipseAnchors, ECLIPSE_RULES)
	local same = true
	for name, order in eclipse do
		for k, group in order.groups do
			for i, ref in group do
				same = same and again[name].groups[k][i].id == ref.id
			end
		end
	end
	check(same, "building twice gives the same orders (no randomness)")
	check(idSet(eclipse[ORDER.All].groups[1])["Walls1"] == true, "All holds Walls1")
end

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("coord_orders: " .. failed .. " failed")
end
