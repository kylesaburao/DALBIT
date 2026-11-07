--!strict
-- Offline tests for the laser clearance check (brief 51 items 46, 63 and 69:
-- studio/club/client/LaserClearance.luau, StadiumClearance.luau and EclipseClearance.luau here), on the real Kit and
-- plans and the rig contract's fixture (studio/club/tests/show/fixtures/laserrig.luau): the primitives' known answers;
-- then in each venue, beams from the fixture's emitters to ends built from plan values. The stadium (whose hangers and
-- cross members all ride the ring rig's ripple): one clean, one stopped by a ring band at its built height, one stopped
-- only at the ripple's lowest, one under the crowd's clearance and one threading a ring gap window between two cross
-- members. ECLIPSE (no ring rig, so no ripple or gap): one clean, level at exactly the crowd's clearance (a crowd zone's
-- top face is open), one a thousandth of a stud under it, one stopped by a moving head, one under the crowd's clearance
-- and one rising into the overhead rig's band, which an end on the rig allows.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_clearance.luau kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsSrc = ...
local EclipseClearance = require("./EclipseClearance")
local LaserClearance = require("../../client/LaserClearance")
local RigRows = require("../../client/RigRows")
local RigTypes = require("../../client/RigTypes")
local SeoulPlanProduction = require("../../../context/SeoulPlanProduction")
local SeoulShowPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local StadiumClearance = require("./StadiumClearance")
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

type Point = RigTypes.Point
type Finding = LaserClearance.Finding
type Segment = LaserClearance.Segment

local RULE, END, KIND = LaserClearance.Rule, LaserClearance.End, LaserClearance.Kind
local NAMES: RigTypes.KitNames = Kit.LaserRigNames
local HANMADANG = Kit.ShowVenues.hanmadang
local STADIUM_RIG: RigTypes.KitRig = HANMADANG.Rig
local ECLIPSE_RIG: RigTypes.KitRig = Kit.ShowVenues.eclipse.Rig
local TRAVEL: number = HANMADANG.Ripple.Travel
local TUPLE, HALO = RigTypes.TUPLE, RigTypes.HALO
local EPS = 1e-9 -- the primitives' answers are exact up to rounding
-- studs a threading beam passes under a ring's lowest underside: a clear margin, not a plan value
local THREAD_MARGIN = 1
local PROBE = "probe" -- the emitter id of a beam from no rig emitter
-- studs under a crowd zone's open top a beam is met at: the plan's rounding step, the least a real beam can sit below
local UNDER_TOP = 0.001

-- the findings' summary for a failing line: rule and id each
local function said(found: { Finding }): string
	local parts: { string } = {}
	for _, f in found do
		table.insert(parts, f.rule .. ":" .. f.id)
	end
	return if #parts > 0 then " [" .. table.concat(parts, ", ") .. "]" else ""
end

local function has(found: { Finding }, rule: string, id: string?): boolean
	for _, f in found do
		if f.rule == rule and (id == nil or f.id == id) then
			return true
		end
	end
	return false
end

local function only(found: { Finding }, rule: string): boolean
	for _, f in found do
		if f.rule ~= rule then
			return false
		end
	end
	return #found > 0
end

local function one(venue: LaserClearance.Venue, seg: Segment): { Finding }
	return LaserClearance.check(venue, { seg })
end

-- the primitives
do
	local slab = LaserClearance.slab(0, 0, 2, 2, 4, 4, 0, 1)
	local down = slab.hit({ x = 0, y = 0, z = 2 }, { x = 0, y = 0, z = -1 })
	local across = slab.hit({ x = -10, y = 0, z = 0.5 }, { x = 10, y = 0, z = 0.5 })
	local band = slab.hit({ x = 3, y = 0, z = 2 }, { x = 3, y = 0, z = -1 })
	check(
		down == nil and across ~= nil and math.abs(across - 0.3) < EPS and band ~= nil and math.abs(band - 1 / 3) < EPS,
		"slab: the hole is clear, the band is met where the beam enters it"
	)
	local oval = LaserClearance.slab(0, 0, 1, 2, 2, 4, 0, 1)
	local inHole = oval.hit({ x = 0, y = -6, z = 0.5 }, { x = 0, y = 6, z = 0.5 })
	check(inHole ~= nil and math.abs(inHole - 1 / 6) < EPS, "slab: an elliptic band is met at its outer semi-axis")
	local member = LaserClearance.member({ x = 0, y = 0, z = 0 }, { x = 10, y = 10, z = 0 }, 1, 2)
	local under = member.hit({ x = 5, y = 5, z = -3 }, { x = 5, y = 5, z = 3 })
	local beside = member.hit({ x = 6, y = 4, z = -3 }, { x = 6, y = 4, z = 3 })
	check(
		under ~= nil and math.abs(under - 1 / 3) < EPS and beside == nil,
		"member: met inside its width and height only"
	)
	local room = LaserClearance.room({ x = 0, y = 0, z = 0 }, { x = 10, y = 10, z = 10 })
	local out = room.hit({ x = 5, y = 5, z = 5 }, { x = 15, y = 5, z = 5 })
	check(
		out ~= nil and math.abs(out - 0.5) < EPS and room.hit({ x = 1, y = 1, z = 1 }, { x = 9, y = 9, z = 9 }) == nil,
		"room: a beam is stopped where it leaves"
	)
	local zone = LaserClearance.under({ x = 0, y = 0, z = 0 }, { x = 10, y = 10, z = 2 })
	local atTop = zone.hit({ x = -5, y = 5, z = 2 }, { x = 15, y = 5, z = 2 })
	local belowTop = zone.hit({ x = -5, y = 5, z = 2 - UNDER_TOP }, { x = 15, y = 5, z = 2 - UNDER_TOP })
	local touch = zone.hit({ x = 5, y = 5, z = 4 }, { x = 5, y = 5, z = 2 })
	local downThrough = zone.hit({ x = 5, y = 5, z = 4 }, { x = 5, y = 5, z = 0 })
	local wall = zone.hit({ x = -5, y = 5, z = 0 }, { x = 15, y = 5, z = 0 })
	check(
		atTop == nil
			and belowTop ~= nil
			and math.abs(belowTop - 0.25) < EPS
			and touch == nil
			and downThrough ~= nil
			and math.abs(downThrough - 0.5) < EPS
			and wall ~= nil
			and math.abs(wall - 0.25) < EPS,
		"under: its top face is open (level at it or touching it is clear), its other faces closed"
	)
	local ring = LaserClearance.slabUnder(0, 0, 2, 2, 4, 4, 0, 1)
	local ringTop = ring.hit({ x = -10, y = 0, z = 1 }, { x = 10, y = 0, z = 1 })
	local ringBelow = ring.hit({ x = -10, y = 0, z = 1 - UNDER_TOP }, { x = 10, y = 0, z = 1 - UNDER_TOP })
	local ringTouch = ring.hit({ x = 3, y = 0, z = 2 }, { x = 3, y = 0, z = 1 })
	local ringDown = ring.hit({ x = 3, y = 0, z = 2 }, { x = 3, y = 0, z = -1 })
	check(
		ringTop == nil
			and ringBelow ~= nil
			and math.abs(ringBelow - 0.3) < EPS
			and ringTouch == nil
			and ringDown ~= nil
			and math.abs(ringDown - 1 / 3) < EPS,
		"slabUnder: its top face is open, its band met below it as a slab's"
	)
	local short = LaserClearance.check(
		{ groups = {}, crowd = {} },
		{ { emitter = PROBE, from = { x = 0, y = 0, z = 0 }, to = { x = 0, y = 0, z = 0 }, ends = END.Open } }
	)
	check(#short == 1 and short[1].rule == RULE.Short, "a beam within the slacks is reported, not passed")
end

-- the stadium
local stadium = StadiumClearance.venue(STADIUM_RIG, TRAVEL)
do
	local warned: { string } = {}
	local production: RigTypes.StadiumProduction = { Names = Fixture.Stadium.Names, Fixtures = {} }
	for _, row in Fixture.Stadium.Fixtures do
		table.insert(production.Fixtures, row :: RigTypes.PlanRow)
	end
	local emitters = RigRows.stadium(production, STADIUM_RIG, NAMES, function(reason: string, detail: string?)
		table.insert(warned, reason .. (if detail ~= nil then " " .. detail else ""))
	end)
	check(#warned == 0, "stadium: the fixture's emitters read with no warning")
	-- every hanger and cross member hangs from or spans the rings, so each rides one and sweeps with the ripple
	local members, riding = 0, 0
	for _, ob in stadium.groups[1].obstacles do
		if ob.kind == KIND.Member then
			members += 1
			riding += if ob.lowest ~= nil then 1 else 0
		end
	end
	check(
		members == #SeoulPlanProduction.Rig.Hangers + #SeoulPlanProduction.Rig.CrossMembers and riding == members,
		"stadium: every hanger and cross member rides a ring through the ripple"
	)
	local floor = SeoulShowPlan.Production.Spots.Floor
	local cx, cy = floor.Centre.x, floor.Centre.y
	local rings = SeoulShowPlan.Production.Rings
	local function radius(p: Point): number
		return math.sqrt((p.x - cx) ^ 2 + (p.y - cy) ^ 2)
	end
	local function bearing(p: Point): number
		return math.deg(math.atan2(p.y - cy, p.x - cx)) % 360
	end
	local function radial(deg: number, r: number, z: number): Point
		return { x = cx + r * math.cos(math.rad(deg)), y = cy + r * math.sin(math.rad(deg)), z = z }
	end
	local function apart(a: number, b: number): number
		local d = math.abs(a - b) % 360
		return math.min(d, 360 - d)
	end
	-- the members' bearings, so a beam's bearing keeps clear of them
	local memberBearings: { number } = {}
	local function addBearing(a: { number }, b: { number })
		table.insert(
			memberBearings,
			bearing({ x = (a[TUPLE.X] + b[TUPLE.X]) / 2, y = (a[TUPLE.Y] + b[TUPLE.Y]) / 2, z = 0 })
		)
	end
	for _, row in SeoulPlanProduction.Rig.CrossMembers do
		addBearing(row.A, row.B)
	end
	for _, row in SeoulPlanProduction.Rig.Hangers do
		addBearing(row.A, row.B)
	end
	local function clearance(deg: number): number
		local least = math.huge
		for _, m in memberBearings do
			least = math.min(least, apart(deg, m))
		end
		return least
	end
	-- the centre ring's emitter farthest in bearing from every member, and an edge emitter
	local centre: RigTypes.Emitter? = nil
	local edge: RigTypes.Emitter? = nil
	for _, e in emitters do
		if
			e.set == NAMES.Set.Centre
			and (centre == nil or clearance(bearing(e.position)) > clearance(bearing(centre.position)))
		then
			centre = e
		elseif e.set == NAMES.Set.Edge and edge == nil then
			edge = e
		end
	end
	assert(centre ~= nil and edge ~= nil, "the fixture has centre and edge emitters")
	local c, ed = centre.position, edge.position
	local az, edgeAz = bearing(c), bearing(ed)
	-- the rings by radius: the band the gap lies in is between the two inner rings that cross members span
	local byRadius = table.clone(rings)
	table.sort(byRadius, function(a, b)
		return a.InnerR < b.InnerR
	end)
	local inner, outer = byRadius[2], byRadius[3]
	local function seg(from: Point, to: Point, emitter: string): Segment
		return { emitter = emitter, from = from, to = to, ends = END.Open }
	end

	local clean = one(
		stadium,
		seg(ed, radial(edgeAz, (floor.InnerR + floor.OuterR) / 2, ed.z + STADIUM_RIG.Clearance.OverFloor), edge.id)
	)
	check(#clean == 0, "stadium: an edge beam rising over the crowd is clear" .. said(clean))

	local mid = (outer.InnerR + outer.OuterR) / 2
	local built = one(stadium, seg(c, radial(az, mid, outer.ZMax + (outer.ZMax - outer.ZMin)), centre.id))
	check(
		has(built, RULE.Blocked, outer.Id),
		"stadium: a beam up through a ring band is stopped at its built height" .. said(built)
	)

	local trough = one(stadium, seg(c, radial(az, mid, outer.ZMin - TRAVEL / 2), centre.id))
	check(
		only(trough, RULE.BlockedLowest) and has(trough, RULE.BlockedLowest, outer.Id),
		"stadium: a beam ending under a ring is stopped only at the ripple's lowest" .. said(trough)
	)

	local crowdEnd = radial(edgeAz, (floor.InnerR + floor.OuterR) / 2, floor.Z + STADIUM_RIG.Clearance.OverFloor / 2)
	local low = one(stadium, seg(ed, crowdEnd, edge.id))
	check(only(low, RULE.Crowd), "stadium: a beam dipping over the crowd is under the clearance" .. said(low))

	-- through the gap between the inner ring and the next, under the inner ring's lowest underside and over the next
	-- ring's top, on the bearing midway between two cross members
	local under = { r = inner.OuterR, z = inner.ZMin - TRAVEL - THREAD_MARGIN }
	local rise = (under.z - c.z) / (under.r - radius(c))
	local far = outer.InnerR
	local farZ = under.z + rise * (far - under.r)
	assert(farZ > outer.ZMax, "the threading beam clears the next ring's top")
	local inWindow = false
	for _, gap in Fixture.Stadium.Anchors.RingGaps :: { RigTypes.StadiumGap } do
		inWindow = inWindow
			or (gap.InnerR == inner.OuterR and gap.OuterR == outer.InnerR and az >= gap.From and az <= gap.To)
	end
	check(inWindow, "stadium: the threading bearing lies in one of the fixture's ring gap windows")
	local thread = one(stadium, seg(c, radial(az, far, farZ), centre.id))
	check(#thread == 0, "stadium: a beam threading a ring gap between cross members is clear" .. said(thread))
end

-- ECLIPSE
local eclipse = EclipseClearance.venue(Plan, Kit.Detail, ECLIPSE_RIG)
do
	local booth = Fixture.Eclipse.CLUB_LASERS_BOOTH
	local wall = Fixture.Eclipse.CLUB_LASERS_WALL
	local function at(t: { number }): Point
		return { x = t[TUPLE.X], y = t[TUPLE.Y], z = t[TUPLE.Z] }
	end
	local o = Plan.HALO_OUTER
	-- the first booth lens past the DJ's axis: its level beam passes between the halo's fixtures
	local pick = #booth // 2 + 1
	local lens = at(booth[pick])
	local function seg(to: Point, ends: string): Segment
		return { emitter = NAMES.Set.Booth .. pick, from = lens, to = to, ends = ends }
	end

	local clean = one(eclipse, seg({ x = o[HALO.X] - o[HALO.RX], y = lens.y, z = lens.z }, END.Open))
	check(#clean == 0, "ECLIPSE: a level booth beam across the floor under the halo is clear" .. said(clean))

	-- the same path level at exactly the crowd's clearance, and a thousandth of a stud under it
	local clearZ = Plan.Z_LOWER + ECLIPSE_RIG.Clearance.OverFloor
	check(lens.z == clearZ, "ECLIPSE: the booth lens is at exactly the crowd's clearance")
	local function level(z: number): Segment
		return {
			emitter = PROBE,
			from = { x = lens.x, y = lens.y, z = z },
			to = { x = o[HALO.X] - o[HALO.RX], y = lens.y, z = z },
			ends = END.Open,
		}
	end
	local atClear = one(eclipse, level(clearZ))
	check(#atClear == 0, "ECLIPSE: a level beam at exactly the crowd's clearance is clear" .. said(atClear))
	local underClear = one(eclipse, level(clearZ - UNDER_TOP))
	check(
		only(underClear, RULE.Crowd) and has(underClear, RULE.Crowd, EclipseClearance.Id.Crowd),
		"ECLIPSE: a level beam a thousandth under the crowd's clearance is under it" .. said(underClear)
	)

	local headZ = (Plan.CLUB_RIG_MIN_Z + Kit.Detail.HALO_Z) / 2
	local headX = o[HALO.X] + o[HALO.RX] -- the outer halo's head at 0 degrees
	local blocked = one(eclipse, seg({ x = headX - Kit.Detail.HEAD_BASE_L, y = o[HALO.Y], z = headZ }, END.Open))
	check(
		#blocked > 0 and blocked[1].rule == RULE.Blocked and blocked[1].kind == KIND.Fixture,
		"ECLIPSE: a beam through a moving head's hang is stopped there" .. said(blocked)
	)

	local floorMid = { x = (Plan.DANCE[1] + Plan.DANCE[3]) / 2, y = (Plan.DANCE[2] + Plan.DANCE[4]) / 2 }
	local wallLens = at(wall[1])
	local low = LaserClearance.check(eclipse, {
		{
			emitter = NAMES.Set.Walls .. 1,
			from = wallLens,
			to = { x = floorMid.x, y = floorMid.y, z = Plan.Z_LOWER + ECLIPSE_RIG.Clearance.OverFloor / 2 },
			ends = END.Open,
		},
	})
	check(only(low, RULE.Crowd), "ECLIPSE: a wall beam dipping over the floor is under the clearance" .. said(low))

	local high = { x = o[HALO.X], y = o[HALO.Y], z = (Kit.Detail.HALO_TOP + Plan.Z_LOWER_CEIL) / 2 }
	local rising = one(eclipse, seg(high, END.Open))
	check(
		has(rising, RULE.RigBand),
		"ECLIPSE: a beam rising over the halo's underside enters the rig band" .. said(rising)
	)
	local onRig = one(eclipse, seg(high, END.Rig))
	check(not has(onRig, RULE.RigBand), "ECLIPSE: a beam meant to end on the rig may enter its band" .. said(onRig))
end

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} tests failed`)
end
