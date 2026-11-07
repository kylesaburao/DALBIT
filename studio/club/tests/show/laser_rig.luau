--!strict
-- Offline tests for the laser rig-data contract (brief 51 item 62: studio/club/client/RigTypes.luau, RigRows.luau and
-- Kit's LaserRigNames and ShowVenues.<id>.Rig), on the real Kit and plan and the illustrative fixture
-- studio/club/tests/show/fixtures/laserrig.luau: every name is its own single definition; each venue's sets, aims,
-- clusters, mounts, mirror rule and anchors resolve to Kit's names; the new sets are off (Live false) and today's on;
-- each fan's beams the plan's; the clearances derive from Plan.AVATAR_H and the rigs' heights; the stadium's rows (today's
-- 72 and the fixture's) read as emitters with their sets' counts, aims, clusters and half-turn partners, its anchors
-- as the engine's record; ECLIPSE's tuples in the contract's layout, its anchors read and a plan without them warned;
-- ECLIPSE's real plan (render_plan.py's emitters and anchors) as emitters: counts, clusters, mirror partners across the
-- stage's axis, lenses and anchors inside the clearance band, and a plan or tuple the adapter can't read warned.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_rig.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsSrc = ...
local RigRows = require("../../client/RigRows")
local RigTypes = require("../../client/RigTypes")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local Fixture = require("./fixtures/laserrig")
local Kit, Plan = require("../KitShim")(kitSrc, stubsSrc)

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

type Emitter = RigTypes.Emitter
type KitRig = RigTypes.KitRig

local NAMES: RigTypes.KitNames = Kit.LaserRigNames
local STADIUM: KitRig = Kit.ShowVenues.hanmadang.Rig
local ECLIPSE: KitRig = Kit.ShowVenues.eclipse.Rig
local TUPLE, HALO = RigTypes.TUPLE, RigTypes.HALO
local TURN = 2 * math.pi
local EPS = 1e-3 -- studs and radians: the fixture's positions are rounded to thousandths
-- the user's "11 studs" over a head (item 69) is two standing heights, the club rig's own clearance
local HEADS_OVER_HEAD = 2

local function collect(): (RigRows.Warn, { string })
	local said: { string } = {}
	return function(reason: string, detail: string?)
		table.insert(said, if detail ~= nil then reason .. " " .. detail else reason)
	end,
		said
end

local function valuesOf(t: { [string]: string }): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for _, v in t do
		out[v] = true
	end
	return out
end

-- the names: each value is its own key, so each string is written once, and every table is frozen
do
	local ok = table.isfrozen(NAMES)
	for _, group in NAMES :: { [string]: { [string]: string } } do
		ok = ok and table.isfrozen(group)
		for key, value in group do
			ok = ok and key == value
		end
	end
	check(ok, "Kit.LaserRigNames: every name is its own key, every table frozen")
end

local SETS, AIMS, CLUSTERS = valuesOf(NAMES.Set), valuesOf(NAMES.Aim), valuesOf(NAMES.Cluster)
local MIRRORS, ONS, ANCHORS = valuesOf(NAMES.Mirror), valuesOf(NAMES.On), valuesOf(NAMES.Anchor)
local TODAY = { [NAMES.Set.Towers] = true, [NAMES.Set.Stacks] = true }

-- each venue's Rig: every name resolves, every rule's values in range
local function rigChecks(label: string, rig: KitRig)
	local named, live, sized, windows, lenses, stage = true, true, true, true, true, true
	for name, set in rig.Sets do
		named = named
			and SETS[name] == true
			and CLUSTERS[set.Cluster] == true
			and (set.Aim == nil or (AIMS[set.Aim] == true and rig.Aims[set.Aim] ~= nil))
			and (set.On == nil or ONS[set.On] == true)
		live = live and set.Live == (TODAY[name] == true)
		if set.Cluster == NAMES.Cluster.Run then
			local size, count = set.ClusterSize, set.Count
			sized = sized and size ~= nil and count ~= nil and size > 0 and count % size == 0
		end
		if set.LensMin ~= nil then
			lenses = lenses and set.LensMin >= rig.Clearance.OverFloor
		end
		if set.Stage and set.Aim ~= nil then
			stage = stage and rig.Aims[set.Aim].Low > 0 and set.LensMin == nil
		end
	end
	for aim, w in rig.Aims do
		windows = windows and AIMS[aim] == true and w.Pan > 0 and w.Low <= w.High
	end
	local anchored = MIRRORS[rig.Mirror.Rule] == true
	for _, a in rig.Anchors do
		anchored = anchored and ANCHORS[a] == true
	end
	check(named, label .. ": every set, cluster rule, aim and mount names a Kit.LaserRigNames entry")
	check(live, label .. ": today's set is live and every new set is off until its rebuild")
	check(sized, label .. ": every run's ClusterSize divides its set's Count")
	check(windows, label .. ": every aim window names an aim class, with a pan and Low at or under High")
	check(lenses, label .. ": every set's LensMin is at or over the venue's clearance")
	check(stage, label .. ": a stage set aims only upward and has no lens floor")
	check(anchored, label .. ": the mirror rule and every anchor name a Kit.LaserRigNames entry")
end
rigChecks("stadium", STADIUM)
rigChecks("ECLIPSE", ECLIPSE)

-- beams per fan: every new set's the stadium plan's (item 7), today's ECLIPSE stacks' their build's
do
	local ok = true
	for _, set in STADIUM.Sets do
		ok = ok and set.Beams == SeoulPlan.Production.LaserBeams
	end
	for name, set in ECLIPSE.Sets do
		local want = if name == NAMES.Set.Stacks then Kit.Detail.LASER_BEAMS else SeoulPlan.Production.LaserBeams
		ok = ok and set.Beams == want
	end
	check(ok, "every new set's fan has the plan's LaserBeams; ECLIPSE's stacks keep their build's")
end

-- the clearances (item 69), derived, never written
do
	check(Plan.CLUB_RIG_MIN_Z == HEADS_OVER_HEAD * Plan.AVATAR_H, "the club rig's clearance is two standing heights")
	check(
		STADIUM.Clearance.OverFloor == Plan.AVATAR_H + Plan.CLUB_RIG_MIN_Z and STADIUM.Clearance.Under == nil,
		"stadium: beams over the crowd stay the club rig's clearance over a standing head"
	)
	local e = ECLIPSE.Clearance
	check(
		e.OverFloor == Plan.CLUB_RIG_MIN_Z - Plan.Z_LOWER
			and e.Under == Kit.Detail.HALO_Z - Plan.Z_LOWER
			and e.OverFloor < (e.Under :: number),
		"ECLIPSE: beams over the crowd stay between the rig's lowest point and the halo's underside"
	)
end

-- the stadium: today's rows and the fixture's as emitters
local production: RigTypes.StadiumProduction = { Names = Fixture.Stadium.Names, Fixtures = {} }
local todayCount = 0
for _, row in SeoulPlan.Production.Fixtures do
	if row.Family == SeoulPlan.Production.Names.Family.Laser then
		todayCount += 1
	end
	table.insert(production.Fixtures, row)
end
for _, row in Fixture.Stadium.Fixtures do
	table.insert(production.Fixtures, row :: RigTypes.PlanRow)
end
local warn, said = collect()
local emitters = RigRows.stadium(production, STADIUM, NAMES, warn)
local byId: { [string]: Emitter } = {}
local bySet: { [string]: { Emitter } } = {}
for _, e in emitters do
	byId[e.id] = e
	local list = bySet[e.set]
	if list == nil then
		list = {}
		bySet[e.set] = list
	end
	table.insert(list, e)
end
local centre = Fixture.Stadium.Anchors.FloorCentre

local function azimuth(e: Emitter): number
	return math.atan2(e.position.y - centre.y, e.position.x - centre.x) % TURN
end

local function near(a: number, b: number): boolean
	local d = (a - b) % TURN
	return math.min(d, TURN - d) < EPS
end

check(#said == 0, "stadium: every row reads with no warning")
check(
	#bySet[NAMES.Set.Towers] == todayCount and todayCount > 0,
	`stadium: today's {todayCount} laser rows are the Towers set`
)
for _, name in { NAMES.Set.Centre, NAMES.Set.Edge } do
	local set = STADIUM.Sets[name]
	local list = bySet[name]
	check(list ~= nil and #list == set.Count, `stadium {name}: the fixture's rows are the set's Count`)
	if list ~= nil then
		local aims, partners, clusters, lenses, even = true, true, true, true, true
		local sizes: { [string]: number } = {}
		local step = TURN / #list
		for k, e in list do
			aims = aims
				and e.aim == set.Aim
				and (Fixture.Stadium.Names.LaserAim :: { [string]: string })[e.aim] == e.aim
				and e.stage == set.Stage
				and e.beams == set.Beams
			local p = if e.partner ~= nil then byId[e.partner] else nil
			partners = partners and p ~= nil and p.set == name and near(azimuth(p), azimuth(e) + TURN / 2)
			sizes[e.cluster] = (sizes[e.cluster] or 0) + 1
			if set.LensMin ~= nil then
				lenses = lenses and e.position.z - centre.z >= set.LensMin
			end
			even = even and near(azimuth(e), azimuth(list[1]) + (k - 1) * step)
		end
		for _, n in sizes do
			clusters = clusters and n == set.ClusterSize
		end
		check(aims, `stadium {name}: every emitter's aim, stage and beams are its set's, the aim in the plan's names`)
		check(partners, `stadium {name}: every emitter's partner is in its set, half a turn round`)
		check(clusters, `stadium {name}: every cluster holds ClusterSize neighbours`)
		check(lenses, `stadium {name}: every lens stands at or over LensMin`)
		check(even, `stadium {name}: evenly round the floor's centre`)
	end
end

-- the stadium's anchors
do
	local a = Fixture.Stadium.Anchors :: RigTypes.StadiumAnchors
	local keys: { [string]: boolean } = {}
	for key in (a :: unknown) :: { [string]: unknown } do
		keys[key] = true
	end
	local same = true
	for _, name in STADIUM.Anchors do
		same = same and keys[name] == true
		keys[name] = nil
	end
	check(same and next(keys) == nil, "stadium: the plan's Anchors are exactly the Rig's anchor names")
	local record = RigRows.stadiumAnchors(a)
	check(
		record.ceiling == a.FloorCentre.z + STADIUM.Clearance.OverFloor,
		"stadium: the ceiling anchor is the clearance plane"
	)
	local gaps = record.ringGaps :: { RigTypes.Gap }
	local ok = #gaps == #a.RingGaps
	for _, g in gaps do
		ok = ok
			and g.innerR < g.outerR
			and g.from < g.to
			and g.zLowest == g.zBuilt - Kit.ShowVenues.hanmadang.Ripple.Travel
	end
	check(ok, "stadium: every ring gap is a band with an azimuth window, its lowest a ripple's travel under its built")
	check(record.stands ~= nil and record.halo.rx == record.halo.ry, "stadium: the stands read, the halo round")
end

-- a row the rig can't place is left out and warned
do
	local bad = table.clone(Fixture.Stadium.Fixtures[1])
	bad.Set = NAMES.Set.Booth
	local wrongAim = table.clone(Fixture.Stadium.Fixtures[1])
	wrongAim.Aim = NAMES.Aim.Rim
	local w, s = collect()
	local rows: { RigTypes.PlanRow } = { bad :: RigTypes.PlanRow, wrongAim :: RigTypes.PlanRow }
	local out = RigRows.stadium({ Names = Fixture.Stadium.Names, Fixtures = rows }, STADIUM, NAMES, w)
	check(
		#out == 0 and #s == 2,
		"stadium: a row of a set the rig lacks, or with another set's aim, is left out and warned"
	)
end

-- ECLIPSE's tuples and anchors
do
	local plan = Fixture.Eclipse :: RigTypes.EclipsePlan
	check(#plan.CLUB_LASERS == ECLIPSE.Sets[NAMES.Set.Stacks].Count, "ECLIPSE: the stacks are Plan's CLUB_LASERS")
	local booth, walls = plan.CLUB_LASERS_BOOTH :: { { number } }, plan.CLUB_LASERS_WALL :: { { number } }
	local boothSet, wallSet = ECLIPSE.Sets[NAMES.Set.Booth], ECLIPSE.Sets[NAMES.Set.Walls]
	check(
		#booth == boothSet.Count and #walls == wallSet.Count,
		"ECLIPSE: the booth and wall tuples are their sets' Counts"
	)
	local under = ECLIPSE.Clearance.Under :: number
	local laid = true
	for _, t in booth do
		laid = laid and #t == TUPLE.Partner and t[TUPLE.Z] >= (boothSet.LensMin :: number) and t[TUPLE.Z] <= under
	end
	local faces = { [Plan.FACE_N] = 0, [Plan.FACE_E] = 0, [Plan.FACE_S] = 0, [Plan.FACE_W] = 0 }
	for _, t in walls do
		local face = t[TUPLE.Face]
		laid = laid and #t == TUPLE.Face and faces[face] ~= nil
		laid = laid and t[TUPLE.Z] >= (wallSet.LensMin :: number) and t[TUPLE.Z] <= under
		if faces[face] ~= nil then
			faces[face] += 1
		end
	end
	check(
		laid,
		"ECLIPSE: every tuple in the contract's layout, its lens inside the clearance band, a wall's face Plan's"
	)
	local evenWalls, used = true, 0
	for _, n in faces do
		if n > 0 then
			used += 1
			evenWalls = evenWalls and n % 2 == 0
		end
	end
	check(evenWalls and used > 1, "ECLIPSE: the walls' clusters are whole pairs on more than one wall")
	local w, s = collect()
	local record = RigRows.eclipseAnchors(plan, w)
	check(
		record ~= nil
			and #s == 0
			and record.ceiling == ECLIPSE.Clearance.OverFloor
			and record.halo.rx == (plan.CLUB_LASER_HALO :: { number })[HALO.RX]
			and record.ringGaps == nil,
		"ECLIPSE: the anchors read, the ceiling the clearance, no ring gaps"
	)
	local w2, s2 = collect()
	check(
		RigRows.eclipseAnchors({ CLUB_LASERS = Plan.CLUB_LASERS }, w2) == nil and #s2 == 1,
		"ECLIPSE: a plan with no anchors gives none, warned"
	)
	local same = #Plan.CLUB_LASERS == #plan.CLUB_LASERS
	for k, xy in Plan.CLUB_LASERS do
		same = same and xy[TUPLE.X] == plan.CLUB_LASERS[k][TUPLE.X] and xy[TUPLE.Y] == plan.CLUB_LASERS[k][TUPLE.Y]
	end
	check(same, "ECLIPSE: the fixture's stacks are Plan's")
end

-- ECLIPSE's real plan (render_plan.py) through the adapter
local function mirrorOf(stage: RigTypes.Point, floor: RigTypes.Point, e: Emitter): (number, number, number)
	-- along the stage's axis (stage to floor centre), across it, and the yaw reflected across it
	local ux, uy = floor.x - stage.x, floor.y - stage.y
	local len = math.sqrt(ux * ux + uy * uy)
	ux, uy = ux / len, uy / len
	local dx, dy = e.position.x - stage.x, e.position.y - stage.y
	return dx * ux + dy * uy, dx * -uy + dy * ux, 2 * math.atan2(uy, ux) - e.yaw
end

do
	local plan = Plan :: RigTypes.EclipsePlan
	local w, s = collect()
	local list = RigRows.eclipse(plan, ECLIPSE, NAMES, w)
	local anchors = RigRows.eclipseAnchors(plan, w)
	check(#s == 0 and anchors ~= nil, "ECLIPSE plan: every emitter and anchor reads with no warning")
	local byIdE: { [string]: Emitter } = {}
	local counts: { [string]: number } = {}
	local clusters: { [string]: number } = {}
	for _, e in list do
		byIdE[e.id] = e
		counts[e.set] = (counts[e.set] or 0) + 1
		clusters[e.cluster] = (clusters[e.cluster] or 0) + 1
	end
	local boothSet, wallSet = ECLIPSE.Sets[NAMES.Set.Booth], ECLIPSE.Sets[NAMES.Set.Walls]
	check(
		counts[NAMES.Set.Booth] == boothSet.Count and counts[NAMES.Set.Walls] == wallSet.Count,
		"ECLIPSE plan: the booth and wall sets are their Counts"
	)
	local paired = true
	for key, n in clusters do
		paired = paired and (n == 2 or key == NAMES.Set.Booth)
	end
	check(paired and clusters[NAMES.Set.Booth] == boothSet.Count, "ECLIPSE plan: one booth cluster, a pair per wall")
	if anchors ~= nil then
		local under, over = ECLIPSE.Clearance.Under :: number, ECLIPSE.Clearance.OverFloor
		local highest = Plan.Z_LOWER + math.max(Plan.VIP_RISE, Plan.DJ_PLINTH)
		local mirrored, banded, aimed = true, true, true
		for _, e in list do
			local p = if e.partner ~= nil then byIdE[e.partner] else nil
			local along, across, yaw = mirrorOf(anchors.stage, anchors.floorCentre, e)
			if p == nil then
				mirrored = false
			else
				local pAlong, pAcross = mirrorOf(anchors.stage, anchors.floorCentre, p)
				mirrored = mirrored
					and p.partner == e.id
					and p.set == e.set
					and near(p.yaw, yaw)
					and math.abs(pAlong - along) < EPS
					and across * pAcross < 0
			end
			banded = banded and e.position.z - highest >= over and e.position.z <= under
			banded = banded and e.position.z >= (ECLIPSE.Sets[e.set].LensMin :: number)
			if e.set == NAMES.Set.Booth then
				-- the booth faces down the stage's axis, and its beams rise to the star's point (its aim's Low is level)
				local axis =
					math.atan2(anchors.floorCentre.y - anchors.stage.y, anchors.floorCentre.x - anchors.stage.x)
				aimed = aimed and near(e.yaw, axis) and anchors.stage.z >= e.position.z
			end
		end
		check(mirrored, "ECLIPSE plan: every partner is mutual, in its set, mirrored across the stage's axis")
		check(banded, "ECLIPSE plan: every lens stands the clearance over the highest floor, under the halo")
		check(aimed, "ECLIPSE plan: the booth faces the floor down the stage's axis, under the star's point")
		check(
			anchors.ceiling - highest >= over
				and anchors.ceiling <= under
				and anchors.halo.z == anchors.ceiling
				and anchors.stage.z <= under
				and anchors.floorCentre.z == Plan.Z_LOWER - Plan.PIT_DEPTH,
			"ECLIPSE plan: the ceiling and halo in the clearance band, the star under the halo, the floor the pit's"
		)
	end
end

-- ECLIPSE's wall emitters: on their walls' faces, each facing in along its wall's inward normal
do
	local walls = Plan.CLUB_LASERS_WALL :: { { number } }
	local west, south, glass =
		Plan.INT_X + Plan.INT_WALL, Plan.PARTITION_Y + Plan.PARTITION_T, Plan.PLATE - Plan.GLASS_IN
	-- a wall's inner face as its plan yaw (Plan.FACE_*), its line, and its inward normal's yaw (radians from +x)
	local faces = {
		[Plan.FACE_E] = { at = TUPLE.X, line = west, yaw = 0 },
		[Plan.FACE_N] = { at = TUPLE.Y, line = south, yaw = math.pi / 2 },
		[Plan.FACE_S] = { at = TUPLE.Y, line = glass, yaw = -math.pi / 2 },
	}
	local ok = #walls > 0
	for _, t in walls do
		local f = faces[t[TUPLE.Face]]
		ok = ok and f ~= nil and t[f.at] == f.line and near(math.rad(t[TUPLE.Yaw]), f.yaw)
	end
	check(ok, "ECLIPSE plan: every wall emitter on the west wall, the south partition or the north glass, facing in")
end

-- tuples the adapter can't read are left out and warned
do
	local booth = Plan.CLUB_LASERS_BOOTH :: { { number } }
	local short = { table.clone(booth[1]), table.clone(booth[2]) }
	table.remove(short[1])
	short[2][TUPLE.Partner] = 1
	local w, s = collect()
	local out = RigRows.eclipse({ CLUB_LASERS = Plan.CLUB_LASERS, CLUB_LASERS_BOOTH = short }, ECLIPSE, NAMES, w)
	check(
		#out == 1 and out[1].partner == nil and #s == 3,
		"ECLIPSE: a short tuple left out, a one-sided partner dropped and a missing set, each warned"
	)
end

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} tests failed`)
end
