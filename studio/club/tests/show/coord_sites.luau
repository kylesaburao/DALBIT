--!strict
-- Offline tests for the show coordination layer's venue sites (studio/club/client/Show/Coord/CoordSites.luau, brief 85
-- items 2 and 5) on the real venues: ECLIPSE's laser layout, head manifest and Plan, the stadium's laser layout, SeoulManifest
-- and SeoulShowPlan rows, each fed to FixtureOrders.build under Kit.ShowCoord.Orders' rules. Each check names the failure it
-- catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_sites.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and the Roblox stubs' host in as `...`. It prints one line per check and the totals; it
-- exits with an error when a check fails.
local kitSrc, stubsSrc = ...
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordSites = require("../../client/Show/Coord/CoordSites")
local CoordTypes = require("../../client/Show/Coord/CoordTypes")
local EclipseManifest = require("../../client/EclipseManifest")
local EclipseShowNames = require("../../client/EclipseShowNames")
local FixtureOrders = require("../../client/Show/Coord/FixtureOrders")
local LaserCoordEclipse = require("../../client/Show/Laser/LaserCoordEclipse")
local LaserEngine = require("../../client/Show/Laser/LaserEngine")
local LaserVenueInput = require("../../client/Show/Laser/LaserVenueInput")
local SeoulManifest = require("../../client/SeoulManifest")
local SeoulShowPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local Kit, Plan = require("../KitShim")(kitSrc, stubsSrc)

type Site = CoordTypes.Site
type FixtureRef = CoordTypes.FixtureRef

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

local function warn() end

local ORDER = CoordNames.Order
local LAYER = CoordNames.Layer
local ECLIPSE_ID = Kit.ShowVenues.eclipse.Id
local STADIUM_ID = Kit.ShowVenues.hanmadang.Id
local TURN_DEGREES = 360

-- the ids of a layer's sites in index order, and whether their indices run 1, 2, 3 ...
local function layerIds(sites: { Site }, layer: string): ({ string }, boolean)
	local ids: { string } = {}
	local indexed = true
	for _, s in sites do
		if s.ref.layer == layer then
			table.insert(ids, s.ref.id)
			indexed = indexed and s.ref.index == #ids
		end
	end
	return ids, indexed
end

local function sameList(a: { string }, b: { string }): boolean
	if #a ~= #b then
		return false
	end
	for i, id in a do
		if b[i] ~= id then
			return false
		end
	end
	return true
end

local function idsOf(group: { FixtureRef }, layer: string): { string }
	local ids: { string } = {}
	for _, ref in group do
		if ref.layer == layer then
			table.insert(ids, ref.id)
		end
	end
	return ids
end

-- a layer's ids in the order of an order's groups of that layer, flattened
local function flat(orders: CoordTypes.Orders, order: string, layer: string): { string }
	local out: { string } = {}
	for _, group in FixtureOrders.groupsOf(orders, order, layer) do
		for _, ref in group do
			table.insert(out, ref.id)
		end
	end
	return out
end

local function rigOf(input: LaserEngine.RigInput?): LaserEngine.Rig
	assert(input ~= nil, "the venue's laser input")
	local out = LaserEngine.rig(input)
	assert(out.ok, "the venue's laser rig")
	return out.value
end

local function position(sites: { Site }, layer: string, id: string): CoordTypes.Vec3
	for _, s in sites do
		if s.ref.layer == layer and s.ref.id == id then
			return s.position
		end
	end
	error(layer .. "/" .. id .. " has no site")
end

-- ECLIPSE ---------------------------------------------------------------------------------------------------------

local eclipseRig = rigOf(LaserVenueInput.eclipse(Plan, Kit, ECLIPSE_ID, warn))
local eclipseManifest = EclipseManifest.build(Plan, Kit)
local eclipseOut = CoordSites.eclipse(Plan, eclipseRig.layout.emitters, eclipseManifest)
assert(eclipseOut.ok, "ECLIPSE's sites")
local eclipse = eclipseOut.value
local eclipseRules: CoordTypes.OrderRules = Kit.ShowCoord.Orders[ECLIPSE_ID]
local eclipseBuilt = FixtureOrders.build(ECLIPSE_ID, eclipse.sites, eclipse.planAnchors, eclipseRules)
assert(eclipseBuilt.ok, "FixtureOrders.build on ECLIPSE's real sites")
local eclipseOrders = eclipseBuilt.value

do
	local laserIds, lasersIndexed = layerIds(eclipse.sites, LAYER.Lasers)
	local layoutIds: { string } = {}
	for _, e in eclipseRig.layout.emitters do
		table.insert(layoutIds, e.id)
	end
	check(
		#layoutIds > 0 and sameList(laserIds, layoutIds) and lasersIndexed,
		"ECLIPSE's laser sites are the layout's emitters once each, indexed by their place in it (the engine's frame index)"
	)
	local headIds, headsIndexed = layerIds(eclipse.sites, LAYER.Heads)
	local manifestIds: { string } = {}
	for _, f in eclipseManifest.fixtures do
		table.insert(manifestIds, f.id)
	end
	check(
		#manifestIds > 0 and sameList(headIds, manifestIds) and headsIndexed,
		"ECLIPSE's head sites are the manifest's fixtures once each, indexed by their place in it"
	)
	local washIds, washIndexed = layerIds(eclipse.sites, LAYER.Wash)
	local strobeIds, strobeIndexed = layerIds(eclipse.sites, LAYER.Strobes)
	local ledIds, ledIndexed = layerIds(eclipse.sites, LAYER.Led)
	check(
		#washIds == #Plan.WASH_PARS and washIndexed,
		"ECLIPSE has one par site for each Plan.WASH_PARS angle (catches a par lost or counted twice)"
	)
	check(
		#strobeIds == #Plan.HALO_OUTER_STROBES + #Plan.HALO_INNER_STROBES and strobeIndexed,
		"ECLIPSE has one strobe site for each outer and inner ring angle"
	)
	check(sameList(ledIds, {
		CoordSites.LedId.Dj,
		CoordSites.LedId.Wall,
		CoordSites.LedId.HaloE,
		CoordSites.LedId.HaloN,
		CoordSites.LedId.HaloW,
		CoordSites.LedId.HaloS,
		CoordSites.LedId.Inner,
		CoordSites.LedId.Corona,
	}) and ledIndexed, "ECLIPSE's LED is the eight elements dj, wall, haloE, haloN, haloW, haloS, inner, corona")
	local ledCount = 0
	for _ in CoordSites.LedId do
		ledCount += 1
	end
	check(ledCount == #ledIds, "CoordSites.LedId names every LED element the sites hold")
end

do
	local pit = Plan.DANCE
	local dj, centre = eclipse.planAnchors.dj, eclipse.planAnchors.centre
	check(
		math.abs(dj.x - (pit[3] - Plan.DANCE_STEP)) < 1e-9
			and math.abs(dj.y - Plan.CLUB_AXIS_Y) < 1e-9
			and centre.x == Plan.CLUB_LASER_FLOOR[1]
			and centre.y == Plan.CLUB_LASER_FLOOR[2],
		"ECLIPSE's dj is the dance floor's edge on the DJ's side at the room axis row, its centre Plan.CLUB_LASER_FLOOR"
	)
	-- one meeting point for heads and lasers: the lasers' figures read the same Plan values through Kit
	local coord = Kit.LaserEngine.Shapes.Room.Coord
	local mx, my = LaserCoordEclipse.meetPoint(coord.Dance, coord.DanceStep)
	check(
		dj.x == mx and dj.y == my,
		"ECLIPSE's dj is the lasers' meeting point (LaserCoordEclipse.meetPoint on Kit's Dance)"
	)
	local world = eclipse.worldAnchors
	check(
		world.dj.x == dj.x
			and world.dj.z == -dj.y
			and world.centre.z == -centre.y
			and world.dj.y == Plan.CLUB_LASER_FLOOR[3]
			and world.centre.y == Plan.CLUB_LASER_FLOOR[3],
		"ECLIPSE's world anchors are the plan anchors in the manifest frame (z = -plan y) at floor height"
	)
	-- the manifest frame's pit floor is the same height
	local pitFloor = nil
	for _, z in eclipseManifest.zones do
		if z.id == EclipseShowNames.Zone.Pit then
			pitFloor = z.center.y
		end
	end
	check(pitFloor == world.centre.y, "the world anchors' height is the pit floor's in the manifest")
	local n = eclipse.planAnchors.mirrorNormal
	check(
		n.x == 0 and n.y == 1,
		"ECLIPSE's mirror normal points north (the room axis turned a quarter turn clockwise), so Lanes run south first"
	)
end

do
	local rows = eclipseOrders[ORDER.Rows].groups
	check(
		#rows == eclipseRules.Rows
			and sameList(idsOf(rows[1], LAYER.Heads), { "outer_0", "flood_22.5", "flood_337.5" })
			and #idsOf(rows[1], LAYER.Lasers) == 6
			and #idsOf(rows[2], LAYER.Lasers) == 2
			and #idsOf(rows[3], LAYER.Lasers) == 2
			and #idsOf(rows[4], LAYER.Lasers) == 2,
		"ECLIPSE's rows on the real sites: the DJ's six lasers and three heads in row 1, then 2, 2 and 2 lasers"
	)
	local expectLasers = { "Booth1", "Booth2", "Booth3", "Booth4", "Stacks1", "Stacks2" }
	local got = idsOf(rows[1], LAYER.Lasers)
	table.sort(got)
	check(sameList(got, expectLasers), "row 1's lasers are Booth1 to 4 and Stacks1 and 2")
	local expectHeads = {
		{ "outer_0", "flood_22.5", "flood_337.5" },
		{ "inner_45", "inner_315" },
		{ "outer_90", "outer_270", "inner_135", "inner_225" },
		{ "outer_180", "flood_157.5", "flood_202.5" },
	}
	local headsOk = true
	for k, ids in expectHeads do
		local have = idsOf(rows[k], LAYER.Heads)
		table.sort(have)
		table.sort(ids)
		headsOk = headsOk and sameList(have, ids)
	end
	check(headsOk, "the heads' rows are the spec's: H1 H9 H12, H5 H8, H2 H4 H6 H7, H3 H10 H11")
end

do
	-- Lanes: the DJ's six lasers across the room from the south, the spec's Stacks1, Booth1 to 4, Stacks2
	local lanes = flat(eclipseOrders, ORDER.Lanes, LAYER.Lasers)
	local dj: { string } = {}
	for _, id in lanes do
		if id == "Stacks1" or id == "Stacks2" or string.sub(id, 1, 5) == "Booth" then
			table.insert(dj, id)
		end
	end
	check(
		sameList(dj, { "Stacks1", "Booth1", "Booth2", "Booth3", "Booth4", "Stacks2" }),
		"Lanes puts the DJ's lasers south to north: Stacks1, Booth1, Booth2, Booth3, Booth4, Stacks2"
	)
	check(
		sameList(flat(eclipseOrders, ORDER.RingSites, LAYER.Strobes), {
			"Strobe45",
			"Strobe135",
			"Strobe225",
			"Strobe315",
			"Strobe90",
			"Strobe270",
		}),
		"RingSites runs the strobes' outer ring 45, 135, 225, 315 then the inner ring 90, 270"
	)
	local depth = flat(eclipseOrders, ORDER.Depth, LAYER.Led)
	local at: { [string]: number } = {}
	for i, id in depth do
		at[id] = i
	end
	local ids = CoordSites.LedId
	check(
		#depth == 8
			and at[ids.Wall] < at[ids.Dj]
			and at[ids.Dj] < at[ids.HaloE]
			and at[ids.HaloE] < at[ids.Inner]
			and at[ids.Inner] < at[ids.HaloW]
			and at[ids.Corona] < at[ids.HaloW],
		"Depth runs the LED from the DJ back: wall, DJ light, east arc, inner ring and corona, west arc"
	)
end

-- the stadium ------------------------------------------------------------------------------------------------------

local stadiumRig = rigOf(LaserVenueInput.stadium(SeoulShowPlan, Kit, STADIUM_ID, warn))
local stadiumManifest = SeoulManifest.build(SeoulShowPlan, Kit)
local front = LaserVenueInput.stageFront(SeoulShowPlan, warn)
assert(front ~= nil, "the stadium's front")
local stadiumOut = CoordSites.stadium(SeoulShowPlan, stadiumRig.layout.emitters, stadiumManifest, front)
assert(stadiumOut.ok, "the stadium's sites")
local stadium = stadiumOut.value
local stadiumRules: CoordTypes.OrderRules = Kit.ShowCoord.Orders[STADIUM_ID]
local stadiumBuilt = FixtureOrders.build(STADIUM_ID, stadium.sites, stadium.planAnchors, stadiumRules)
assert(stadiumBuilt.ok, "FixtureOrders.build on the stadium's real sites")
local stadiumOrders = stadiumBuilt.value
local P = SeoulShowPlan.Production

do
	local family = P.Names.Family
	local expected: { [string]: { string } } = {
		[LAYER.Lasers] = {},
		[LAYER.Heads] = {},
		[LAYER.Wash] = {},
		[LAYER.Led] = {},
		[LAYER.LedBars] = {},
		[LAYER.Strobes] = {},
	}
	for _, e in stadiumRig.layout.emitters do
		table.insert(expected[LAYER.Lasers], e.id)
	end
	for _, f in stadiumManifest.fixtures do
		table.insert(expected[LAYER.Heads], f.id)
	end
	for _, row in P.Fixtures do
		if row.Family == family.Wash then
			table.insert(expected[LAYER.Wash], row.BindingKey)
		elseif row.Family == family.LedStrip then
			table.insert(expected[LAYER.Led], row.BindingKey)
		elseif row.Family == family.LedBar then
			table.insert(expected[LAYER.LedBars], row.BindingKey)
			table.insert(expected[LAYER.Strobes], row.BindingKey)
		end
	end
	local total = 0
	for layer, ids in expected do
		local got, indexed = layerIds(stadium.sites, layer)
		total += #ids
		check(
			#ids > 0 and sameList(got, ids) and indexed,
			`the stadium's {layer} sites are its runtime list once each, indexed by their place in it ({#ids})`
		)
	end
	check(#stadium.sites == total, "the stadium's sites hold no layer beyond those (catches a stray site)")
	check(
		#layerIds(stadium.sites, LAYER.Heads) == 72 and #layerIds(stadium.sites, LAYER.Strobes) == 24,
		"the stadium has its 72 heads and 24 strobes (one per LED bar)"
	)
end

do
	local blocks = stadiumOrders[ORDER.Blocks].groups
	local pylons: { [number]: boolean } = {}
	local bearingOf: { [number]: number } = {}
	for _, s in stadium.sites do
		if s.pylon ~= nil and s.pylon > 0 and s.azimuth ~= nil then
			pylons[s.pylon] = true
			bearingOf[s.pylon] = bearingOf[s.pylon] or s.azimuth
		end
	end
	local count = 0
	for _ in pylons do
		count += 1
	end
	check(#blocks == count and count == #P.Pylons, `the stadium's blocks are one per pylon ({#blocks} of {#P.Pylons})`)
	-- every fixture of one pylon is in one block (the pylon's lasers, heads and the rest)
	local blockOf: { [number]: number } = {}
	local whole = true
	for _, s in stadium.sites do
		if s.pylon ~= nil and s.pylon > 0 then
			local rank = FixtureOrders.rankOf(stadiumOrders[ORDER.Blocks], s.ref)
			if rank == nil then
				whole = false
			elseif blockOf[s.pylon] == nil then
				blockOf[s.pylon] = rank
			else
				whole = whole and blockOf[s.pylon] == rank
			end
		end
	end
	check(whole, "every fixture of a pylon is in its one block")
	-- B1 is the pylon nearest the stage front and the blocks rise by bearing from it
	local frontDegrees = math.deg(front)
	local function fromFront(pylon: number): number
		return (bearingOf[pylon] - frontDegrees) % TURN_DEGREES
	end
	local nearest, nearestOffset = 0, math.huge
	for pylon in pylons do
		local offset = math.min(fromFront(pylon), TURN_DEGREES - fromFront(pylon))
		if offset < nearestOffset then
			nearest, nearestOffset = pylon, offset
		end
	end
	check(blockOf[nearest] == 0, "block 1 (rank 0) is the pylon nearest the stage front")
	local risingOk = true
	for a in pylons do
		for b in pylons do
			if a ~= b and blockOf[a] < blockOf[b] then
				-- counted from the first block's bearing, rising
				local from = bearingOf[nearest]
				risingOk = risingOk and (bearingOf[a] - from) % TURN_DEGREES < (bearingOf[b] - from) % TURN_DEGREES
			end
		end
	end
	check(risingOk, "the blocks rise by bearing from block 1")
	local halves = stadiumOrders[ORDER.Halves].groups
	local front4: { [number]: boolean } = {}
	for _, ref in halves[1] do
		local rank = FixtureOrders.rankOf(stadiumOrders[ORDER.Blocks], ref)
		if rank ~= nil then
			front4[rank + 1] = true
		end
	end
	check(
		front4[7] and front4[8] and front4[1] and front4[2] and not front4[3] and not front4[6],
		"the stadium's front half is blocks B7, B8, B1 and B2"
	)
end

do
	local rings = stadiumOrders[ORDER.Rings]
	local counts: { [string]: number } = {}
	for _, group in rings.groups do
		for _, ref in group do
			local key = ref.layer .. "\0" .. ref.id
			counts[key] = (counts[key] or 0) + 1
		end
	end
	local once = true
	for _, s in stadium.sites do
		once = once and counts[s.ref.layer .. "\0" .. s.ref.id] == 1
	end
	check(once, "every stadium fixture is in exactly one ring")
	-- bands rise with radius: no site of an outer group is nearer the centre than one of an inner group, per layer
	local c = stadium.planAnchors.centre
	local function radius(layer: string, id: string): number
		local p = position(stadium.sites, layer, id)
		return math.sqrt((p.x - c.x) ^ 2 + (p.y - c.y) ^ 2)
	end
	local ordered = true
	for _, layer in { LAYER.Lasers, LAYER.Heads, LAYER.Led, LAYER.LedBars, LAYER.Wash } do
		local previous = -math.huge
		for _, group in rings.groups do
			local low, high = math.huge, -math.huge
			for _, ref in group do
				if ref.layer == layer then
					local r = radius(layer, ref.id)
					low, high = math.min(low, r), math.max(high, r)
				end
			end
			if low < math.huge then
				ordered = ordered and low >= previous
				previous = high
			end
		end
	end
	check(ordered, "the stadium's rings run from the stage out (catches a ring out of radius order)")
	local world = stadium.worldAnchors
	local plan = stadium.planAnchors
	check(
		world.centre.x == plan.centre.x
			and world.centre.z == -plan.centre.y
			and world.centre.y == SeoulShowPlan.Root.z + P.Anchors.FloorCentre.z,
		"the stadium's world anchors are the plan anchors in the manifest frame, the centre at Root.z + the plan's floor z"
	)
	local ahead = {
		x = plan.dj.x - plan.centre.x,
		y = plan.dj.y - plan.centre.y,
	}
	check(
		math.abs(math.atan2(ahead.y, ahead.x) - front) < 1e-9
			and math.abs(plan.mirrorNormal.x - math.cos(front)) < 1e-9
			and math.abs(plan.mirrorNormal.y - math.sin(front)) < 1e-9,
		"the stadium's dj lies on the stage front from the centre and the mirror normal is the front direction"
	)
end

do
	-- InvalidInput: a laser the plan's rows don't hold, and a repeated id
	local stray = table.clone(stadiumRig.layout.emitters)
	local copy = table.clone(stray[1])
	copy.id = "no_such_laser"
	table.insert(stray, copy)
	check(
		not CoordSites.stadium(SeoulShowPlan, stray, stadiumManifest, front).ok,
		"a stadium laser with no plan row is InvalidInput (catches a laser with no azimuth or pylon)"
	)
	local twice = table.clone(eclipseRig.layout.emitters)
	table.insert(twice, twice[1])
	check(
		not CoordSites.eclipse(Plan, twice, eclipseManifest).ok,
		"a repeated laser id is InvalidInput (catches a fixture counted twice)"
	)
end

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error(string.format("coord_sites: %d checks failed", failed))
end
