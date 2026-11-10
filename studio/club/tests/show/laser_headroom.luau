--!strict
-- Offline tests for the laser engine's clearance rule and shared field (studio/club/client/Show/Laser/LaserHeadroom.luau
-- and LaserField.luau, brief 51 items 6, 26, 34, 35, 40, 46 and 69), on the rig fixture's anchors
-- (studio/club/tests/show/fixtures/laserrig.luau), the real stadium plan's lasers and Kit's Rig and
-- LaserEngine.Shapes. Each check names the failure it catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_headroom.luau kit studio/npc/tests/kit.luau studio/club/client/Show/Laser/LaserHeadroom.luau studio/club/client/Show/Laser/LaserField.luau studio/club/client/Show/Laser/LaserAimWorld.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsSrc, clearanceSrc, fieldSrc, aimSrc = ...
local Fixture = require("./fixtures/laserrig")
local LaserHeadroom = require("../../client/Show/Laser/LaserHeadroom")
local LaserField = require("../../client/Show/Laser/LaserField")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local RigRows = require("../../client/RigRows")
local RigTypes = require("../../client/RigTypes")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local Shapes = require("./fixtures/lasershapes")
local Kit = require("../KitShim")(kitSrc, stubsSrc)

type Point = RigTypes.Point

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

-- studs and radians: arithmetic rounding
local EPS = 1e-9
local NAMES: RigTypes.KitNames = Kit.LaserRigNames
local STADIUM: RigTypes.KitRig = Kit.ShowVenues.hanmadang.Rig
local ECLIPSE: RigTypes.KitRig = Kit.ShowVenues.eclipse.Rig
local TUNING: LaserField.Tuning = Kit.LaserEngine.Shapes
local PHASE = LaserNames.Phase

local function noWarn() end

local stadium = RigRows.stadiumAnchors(Fixture.Stadium.Anchors :: RigTypes.StadiumAnchors)
local eclipse = RigRows.eclipseAnchors(Fixture.Eclipse :: RigTypes.EclipsePlan, noWarn) :: RigTypes.Anchors
local sb = LaserHeadroom.bounds(stadium, STADIUM.Clearance)
local eb = LaserHeadroom.bounds(eclipse, ECLIPSE.Clearance)
local floor = stadium.floorCentre

local function at(x: number, y: number, z: number): Point
	return { x = x, y = y, z = z }
end

-- the bounds read the anchors and Kit's clearance (catches a plane or a band measured from the wrong floor)
do
	check(
		sb.low == stadium.ceiling and sb.high == nil,
		"stadium: the plane is the ceiling anchor, with no band over it"
	)
	check(
		math.abs(
			(eb.high :: number) - (eclipse.ceiling - ECLIPSE.Clearance.OverFloor + (ECLIPSE.Clearance.Under :: number))
		) < EPS,
		"ECLIPSE: the band's top is Under over the floor the plane stands OverFloor over"
	)
	local lowest = math.huge
	for _, g in stadium.ringGaps :: { RigTypes.Gap } do
		lowest = math.min(lowest, g.zLowest)
	end
	check(
		LaserHeadroom.rigUnder(sb) == lowest and LaserHeadroom.rigUnder(eb) == nil,
		"the rig's underside is the lowest gap's"
	)
end

-- the floor's stretch of a beam (catches a wrong ellipse test)
do
	local r = stadium.halo.rx
	local _, _, outside = LaserHeadroom.over(sb, at(floor.x + 2 * r, floor.y, 50), floor.x + 2 * r, floor.y + r)
	local ta, tb, across = LaserHeadroom.over(sb, at(floor.x - 2 * r, floor.y, 50), floor.x + 2 * r, floor.y)
	check(not outside, "a beam wholly off the floor has no stretch over it")
	check(
		across and math.abs(ta - 0.25) < EPS and math.abs(tb - 0.75) < EPS,
		"a beam across the floor's middle is over it from a quarter to three quarters"
	)
end

-- the fit (catches a target left under the plane, a lens under it passed, a stage lens refused)
do
	local high = at(floor.x - stadium.halo.rx - 10, floor.y, 65)
	local z, ok = LaserHeadroom.fit(sb, high, floor.x, floor.y, 0, false, false)
	check(ok and math.abs(z - sb.low) < EPS, "a target on the floor is lifted to the plane")
	local far, okFar = LaserHeadroom.fit(sb, high, floor.x + stadium.halo.rx + 20, floor.y, 0, false, false)
	check(
		okFar and LaserHeadroom.holds(sb, high, floor.x + stadium.halo.rx + 20, floor.y, far, false, false),
		"a beam crossing the floor to a low point past it is lifted until its stretch over the floor clears"
	)
	local _, under = LaserHeadroom.fit(sb, at(floor.x, floor.y, 1), floor.x + 10, floor.y, 40, false, false)
	check(not under, "a lens under the plane over the crowd can't keep the rule")
	local zs, stage = LaserHeadroom.fit(sb, at(floor.x, floor.y, 1), floor.x + 10, floor.y, 40, true, false)
	check(stage and zs == 40, "a stage lens rising from the deck keeps a target over the plane")
	local zr = LaserHeadroom.fit(sb, high, floor.x, floor.y, 200, false, false)
	check(zr == LaserHeadroom.rigUnder(sb), "a beam that isn't a roof beam ends under the ring rig")
	local ze, okE = LaserHeadroom.fit(
		eb,
		at(eclipse.stage.x, eclipse.stage.y, eclipse.stage.z),
		eclipse.floorCentre.x,
		eclipse.floorCentre.y,
		40,
		false,
		false
	)
	check(okE and math.abs(ze - (eb.high :: number)) < EPS, "ECLIPSE: a target over the band is brought down to Under")
	local stands = stadium.stands :: RigTypes.Stands
	local sx = floor.x + (stands.innerR + stands.outerR) / 2
	local zt = LaserHeadroom.fit(sb, at(floor.x, floor.y, 60), sx, floor.y, 0, false, false)
	check(
		math.abs(zt - ((stands.zMin + stands.zMax) / 2 + STADIUM.Clearance.OverFloor)) < EPS,
		"a target in the stands stays OverFloor over the terrace"
	)
end

-- the ring rig's gaps (catches a roof beam through a ring or a cross member)
do
	local g = (stadium.ringGaps :: { RigTypes.Gap })[1]
	local mid = (g.from + g.to) / 2
	local r = (g.innerR + g.outerR) / 2
	local x, y = floor.x + r * math.cos(mid), floor.y + r * math.sin(mid)
	check(LaserHeadroom.threads(sb, at(x, y, 0), x, y, 200), "an upright beam in a gap's middle threads it")
	local mx, my =
		floor.x + r * math.cos(g.to + (2 * math.pi / 4 - (g.to - g.from)) / 2),
		floor.y + r * math.sin(g.to + (2 * math.pi / 4 - (g.to - g.from)) / 2)
	check(
		not LaserHeadroom.threads(sb, at(mx, my, 0), mx, my, 200),
		"an upright beam through a cross member doesn't thread"
	)
	local lens = at(floor.x + r, floor.y, 9)
	local tx, ty, tz, threaded = LaserHeadroom.roofTarget(sb, lens, mid, TUNING.Venue.RoofLift)
	check(
		threaded and LaserHeadroom.holds(sb, lens, tx, ty, tz, true, true),
		"a deck lens's roof target threads a gap and keeps the rule"
	)
	local _, _, ez, eThreaded =
		LaserHeadroom.roofTarget(eb, at(eclipse.stage.x, eclipse.stage.y, eclipse.stage.z), mid, TUNING.Venue.RoofLift)
	check(not eThreaded and ez == eb.high, "ECLIPSE, with no gaps: a roof target stays under the overhead rig")
end

-- the field's timing and meeting points (items 27, 34 and 35)
do
	local x0, y0, z0 = LaserField.meetPoint(stadium, TUNING, 0)
	local x1, y1, z1 = LaserField.meetPoint(stadium, TUNING, 1)
	local x2, y2, z2 = LaserField.meetPoint(stadium, TUNING, 2)
	local xw, yw = LaserField.meetPoint(stadium, TUNING, TUNING.Meet.Spots + 2)
	local share = TUNING.Meet.RadiusShare * stadium.halo.rx
	check(
		x0 == stadium.stage.x and y0 == stadium.stage.y and z0 == stadium.stage.z,
		"the first meeting point is the stage point"
	)
	check(x1 == floor.x and y1 == floor.y and z1 == stadium.stage.z, "the second is over the floor's centre")
	check(
		math.abs(x2 - (stadium.halo.centre.x + share)) < EPS and y2 == stadium.halo.centre.y and z2 == stadium.stage.z,
		"then round the bowl, from east"
	)
	check(xw == x0 and yw == y0, "and round again to the stage")
	local bars = TUNING.TurnBars
	check(
		LaserField.turnBars(TUNING, PHASE.Drop) == bars.Drop
			and LaserField.turnBars(TUNING, PHASE.Main) == bars.Main
			and LaserField.turnBars(TUNING, PHASE.Calm) == bars.Soft
			and LaserField.turnBars(TUNING, PHASE.Build, 0, 4) == bars.Calm
			and LaserField.turnBars(TUNING, PHASE.Build, 4, 4) == bars.Drop,
		"a turn takes Soft's bars in calm (brief 55 item 9), Main's, Drop's, and a build steps from Calm's to Drop's"
	)
	local mid = LaserField.turnBars(TUNING, PHASE.Build, 2, 4)
	check(mid < bars.Calm and mid > bars.Drop, "a build's middle step turns between")
	local frame: LaserField.Frame = {
		bar = 0,
		length = 4,
		beat = 0,
		barBeats = 4,
		turnBars = 1,
		chaseStep = 1 / 16,
		meet = stadium.stage,
		energy = 1,
		hold = 0,
		holdBeats = math.huge, -- no hold step: the shape alone
		shift = 0,
	}
	local seen: { number } = {}
	for step = 0, 9 do
		frame.bar = step / 16
		table.insert(seen, LaserField.chase(frame, 5, true))
	end
	check(
		table.concat(seen, " ") == "1 2 3 4 5 4 3 2 1 2",
		"a chase there and back walks 1 to 5 and back a step at a time"
	)
	frame.beat = 1.1
	local onBeat, onDown = LaserField.hit(frame, TUNING, false), LaserField.hit(frame, TUNING, true)
	check(onBeat and not onDown, "a hit falls at each beat's start, and only the bar's first for a downbeat hit")
	check(
		LaserField.spread(1, 5) == -1 and LaserField.spread(5, 5) == 1 and LaserField.spread(1, 1) == 0,
		"a fan's beams spread from -1 to 1"
	)
end

-- the layout over the stadium plan's live lasers (catches lost pairs, groups or a core that isn't the Centre ring)
do
	local said: { string } = {}
	local emitters = RigRows.stadium(SeoulPlan.Production, STADIUM, NAMES, noWarn)
	local layout = LaserField.layout(emitters, stadium, STADIUM, NAMES, TUNING, function(reason: string)
		table.insert(said, reason)
	end)
	local mutual, covered = true, 0
	for i, j in layout.partner do
		mutual = mutual and layout.partner[j] == i and layout.primary[i] ~= layout.primary[j]
	end
	for _, members in layout.groups do
		covered += #members
	end
	check(mutual and next(layout.partner) ~= nil, "every pair names each other and one of the two is primary")
	check(covered == #layout.order and #layout.order == #emitters, "the groups hold every live emitter once")
	local x, y, z = LaserField.mirrorPoint(layout, 10, 20, 5)
	local bx, by = LaserField.mirrorPoint(layout, x, y, z)
	check(math.abs(bx - 10) < EPS and math.abs(by - 20) < EPS and z == 5, "the Round mirror twice is no move")
	local count = STADIUM.Sets[NAMES.Set.Centre].Count :: number
	local centreOnly = true
	for _, i in layout.core do
		centreOnly = centreOnly and layout.emitters[i].set == NAMES.Set.Centre
	end
	check(
		#said == 0 and #layout.core == count and centreOnly,
		"with the Centre ring live (brief 55 item 20), the core is its lasers, with no warning"
	)
	local ring = layout.emitters[layout.core[1]].position
	local r1 = math.sqrt((ring.x - floor.x) ^ 2 + (ring.y - floor.y) ^ 2)
	local same = true
	for _, i in layout.core do
		local p = layout.emitters[i].position
		same = same and math.abs(math.sqrt((p.x - floor.x) ^ 2 + (p.y - floor.y) ^ 2) - r1) < 1e-3
	end
	check(same, "the core is one whole ring of equals")
end

-- ECLIPSE's Across mirror (catches a reflection about the wrong line)
do
	local layout = LaserField.layout({}, eclipse, ECLIPSE, NAMES, TUNING, noWarn)
	local s = eclipse.stage
	local x, y = LaserField.mirrorPoint(layout, s.x, s.y, s.z)
	local ox, oy = LaserField.mirrorPoint(layout, s.x, s.y + 7, s.z)
	check(math.abs(x - s.x) < EPS and math.abs(y - s.y) < EPS, "ECLIPSE: the stage point is its own mirror image")
	check(
		math.abs(ox - s.x) < EPS and math.abs(oy - (s.y - 7)) < EPS,
		"ECLIPSE: a point beside the axis mirrors across it"
	)
	check(LaserField.mirrorBeam(layout, 1, 5) == 5, "ECLIPSE: a reflected fan's first beam is its partner's last")
end

-- no random source in the laser path (item 66)
for name, src in { LaserHeadroom = clearanceSrc, LaserField = fieldSrc, LaserAimWorld = aimSrc } do
	local found = Shapes.randomRequires(src)
	check(#found == 0, `{name} names no random source {table.concat(found, ", ")}`)
end

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} tests failed`)
end
