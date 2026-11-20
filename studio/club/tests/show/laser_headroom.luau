--!strict
-- Offline tests for the laser engine's clearance rule and shared field (studio/club/client/Show/Laser/LaserHeadroom.luau
-- and LaserField.luau, brief 51 items 6, 26, 34, 35, 40, 46 and 69; brief 55 item 31's hold), on the rig fixture's anchors
-- (studio/club/tests/show/fixtures/laserrig.luau), the real stadium plan's lasers and Kit's Rig and
-- LaserEngine.Shapes. Each check names the failure it catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_headroom.luau kit studio/npc/tests/kit.luau studio/club/client/Show/Laser/LaserHeadroom.luau studio/club/client/Show/Laser/LaserField.luau studio/club/client/Show/Laser/LaserAimWorld.luau studio/club/client/Show/Laser/LaserFieldLayout.luau studio/club/client/Show/Laser/LaserFieldPut.luau studio/club/client/Show/Laser/LaserFieldTiming.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsSrc, clearanceSrc, fieldSrc, aimSrc, layoutSrc, putSrc, timingSrc = ...
local Fixture = require("./fixtures/laserrig")
local LaserHeadroom = require("../../client/Show/Laser/LaserHeadroom")
local LaserDraw = require("../../client/Show/Laser/LaserDraw")
local LaserEngine = require("../../client/Show/Laser/LaserEngine")
local LaserField = require("../../client/Show/Laser/LaserField")
local LaserGroupShapes = require("../../client/Show/Laser/LaserGroupShapes")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local LaserVenueInput = require("../../client/Show/Laser/LaserVenueInput")
local LaserVenueShapes = require("../../client/Show/Laser/LaserVenueShapes")
local RigRows = require("../../client/RigRows")
local RigTypes = require("../../client/RigTypes")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local Shapes = require("./fixtures/lasershapes")
local Kit, Plan = require("../KitShim")(kitSrc, stubsSrc)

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
-- studs: rounding across a beam carried past its target to the bowl's far side
local ROUND = 1e-6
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
	local reach = LaserHeadroom.wall(sb, high, floor.x, floor.y) :: number
	check(
		ok and math.abs(z - (high.z + (sb.low - high.z) / reach)) < EPS,
		"a target on the floor is lifted until the line past it meets the far wall at the plane"
	)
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

-- the line past the target (item 79: a beam carries on to its first hit; catches a downward beam over the crowd whose
-- line past its target ends on the floor or under the plane)
do
	local stands = stadium.stands :: RigTypes.Stands
	local lens = at(floor.x - stands.outerR, floor.y, stadium.stage.z)
	local tx = floor.x
	local z, ok = LaserHeadroom.fit(sb, lens, tx, floor.y, 0, false, false)
	local reach = LaserHeadroom.wall(sb, lens, tx, floor.y)
	check(
		reach ~= nil and math.abs(lens.x + reach * (tx - lens.x) - (floor.x + stands.innerR)) < ROUND,
		"the line leaves the stands' inner radius on the far side"
	)
	local atWall = if reach ~= nil then lens.z + reach * (z - lens.z) else -math.huge
	check(
		ok and z > sb.low and math.abs(atWall - sb.low) < ROUND,
		"a downward target over the floor is lifted until the line past it meets the far wall at the plane"
	)
	check(
		LaserHeadroom.holds(sb, lens, tx, floor.y, z, false, false)
			and not LaserHeadroom.holds(sb, lens, tx, floor.y, sb.low, false, false),
		"a target on the plane whose line past it dips under it doesn't keep the rule"
	)
	local up = LaserHeadroom.fit(sb, lens, tx, floor.y, lens.z + 10, false, false)
	check(up == lens.z + 10, "a rising beam's line past it is left alone")
	local deck = at(floor.x, floor.y, 1)
	local rim = floor.x + stadium.halo.rx - 1
	local zd, okD = LaserHeadroom.fit(sb, deck, rim, floor.y, 0, true, false)
	check(
		okD and math.abs(zd - sb.low) < EPS and not LaserHeadroom.dips(sb, deck, rim, floor.y, zd, true),
		"a stage lens rising from under the plane still reaches it by the floor's rim"
	)
	local ex, ey = eclipse.floorCentre.x, eclipse.floorCentre.y
	local eLens = at(eclipse.stage.x, eclipse.stage.y, eclipse.stage.z)
	local eLow = LaserHeadroom.range(eb, eLens, ex, ey, false, false)
	check(
		LaserHeadroom.wall(eb, eLens, ex, ey) == nil and math.abs(eLow - eb.low) < EPS,
		"ECLIPSE, with no stands: the segment's stretch alone"
	)
end

-- every shape on the stadium's menu, drawn at sampled frames (item 69 with item 79): no drawn beam's ray, carried on past
-- its target across the bowl, dips under the crowd clearance (the renderer's latch test, LaserHeadroom.dips) or meets
-- the stands' wall under the plane
do
	local venue = Kit.ShowVenues.hanmadang
	local outcome = LaserEngine.rig(LaserVenueInput.stadium(SeoulPlan, Kit, venue.Id, noWarn))
	assert(outcome.ok, "the engine refused the stadium")
	local rig = outcome.value
	local layout = rig.layout
	local anchors = layout.anchors
	local stands = anchors.stands :: RigTypes.Stands
	local keys: { string } = {}
	for key in rig.members do
		table.insert(keys, key)
	end
	table.sort(keys)
	local turnBars: number = TUNING.TurnBars.Drop
	local step: number = Kit.LaserEngine.Score.ChaseStep.Fast
	local frame: LaserField.Frame = {
		bar = 0,
		length = turnBars,
		beat = 0,
		barBeats = Kit.LaserEngine.Sections.BarBeats,
		turnBars = turnBars,
		chaseStep = step,
		meet = anchors.stage,
		energy = 1,
		hold = 0,
		holdBeats = math.huge, -- no hold step: the shape alone
		shift = 0,
	}
	local drawn = 0
	local bad: { [string]: boolean } = {}
	for _, key in keys do
		local m = rig.members[key]
		for hop = 0, TUNING.Meet.Spots + 1 do
			local mx, my, mz = LaserField.meetPoint(anchors, TUNING, hop, layout.meetZ)
			frame.meet = at(mx, my, mz)
			for _, energy in { 0, 1 } do
				frame.energy = energy
				for s = 0, math.floor(turnBars / step) - 1 do
					frame.bar = s * step
					frame.beat = (frame.bar % 1) * frame.barBeats
					LaserField.clear(layout)
					LaserDraw.draw(m.level, m.shape, layout, frame, m.members)
					for i, beams in layout.beams do
						local e = layout.emitters[i]
						local p = e.position
						local far = 2 * stands.outerR + math.sqrt((p.x - floor.x) ^ 2 + (p.y - floor.y) ^ 2)
						for _, b in beams do
							local ok, dx, dy, dz = false, 0, 0, 0
							if b.lit then
								ok, dx, dy, dz = LaserDraw.aim(rig, i, b)
							end
							if ok then
								drawn += 1
								local tx, ty, tz = p.x + dx * far, p.y + dy * far, p.z + dz * far
								local reach = LaserHeadroom.wall(layout.bounds, p, tx, ty)
								local low = reach ~= nil and p.z + reach * (tz - p.z) < layout.bounds.low - ROUND
								if LaserHeadroom.dips(layout.bounds, p, tx, ty, tz, e.stage) or low then
									bad[key] = true
								end
							end
						end
					end
				end
			end
		end
	end
	local named: { string } = {}
	for key in bad do
		table.insert(named, key)
	end
	table.sort(named)
	print(`INFO stadium menu: {#keys} shapes, {drawn} drawn beams sampled`)
	check(
		#keys > 0 and drawn > 0 and #named == 0,
		`stadium: no drawn beam's ray past its target dips under the crowd clearance {table.concat(named, ", ")}`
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
	-- the plan's stage front, as the live input gives it (brief 76 item 1: the sync modes' left and right)
	local anchors = table.clone(stadium)
	anchors.front = LaserVenueInput.stageFront(SeoulPlan, noWarn)
	local layout = LaserField.layout(emitters, anchors, STADIUM, NAMES, TUNING, function(reason: string)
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

-- the hold on the live stadium rig (brief 55 item 31): a target past its laser's pan slides along the pan's edge at each
-- hold step and stays inside the span (catches a held beam left still across a hold, item 19), and a Deck target whose
-- window's Low rises over the ring rig's lowest underside is pulled in along its line to that underside and lit
-- (catches the deck's far targets left dark)
do
	local outcome = LaserEngine.rig(LaserVenueInput.stadium(SeoulPlan, Kit, Kit.ShowVenues.hanmadang.Id, noWarn))
	assert(outcome.ok, "the engine refused the stadium")
	local rig = outcome.value
	local layout = rig.layout
	local said = 0
	layout.warn = function()
		said += 1
	end
	local deck: number?
	for _, i in layout.order do
		if deck == nil and layout.emitters[i].aim == NAMES.Aim.Deck and layout.windows[i] ~= nil then
			deck = i
		end
	end
	assert(deck ~= nil, "the stadium has no live Deck laser with a window")
	local i: number = deck
	local w = layout.windows[i]
	local p = layout.emitters[i].position
	local rigLow = LaserHeadroom.rigUnder(layout.bounds) :: number
	LaserField.select(layout, nil)
	-- past the pan: half a pan beyond its edge, at the run where the Low meets the underside, mid-height
	local edge = (rigLow - p.z) / math.tan(w.low) / 2
	local yaw = w.centre + w.pan * 3 / 2
	local x, y = p.x + edge * math.cos(yaw), p.y + edge * math.sin(yaw)
	local z = p.z + edge * math.tan((w.low + w.high) / 2)
	local seen: { { number } } = {}
	for hold = 0, 1 do
		layout.shift = LaserField.holdShift(TUNING, hold)
		LaserField.put(layout, i, 1, x, y, z, true, false, false)
		local b = layout.beams[i][1]
		local inside = LaserDraw.aim(rig, i, b)
		table.insert(seen, { b.x, b.y, b.z, if b.lit and inside then 1 else 0 })
	end
	local a, b = seen[1], seen[2]
	check(
		a[4] == 1 and b[4] == 1 and (a[1] ~= b[1] or a[2] ~= b[2] or a[3] ~= b[3]),
		"a target past the pan stays lit at the edge and slides along it from one hold to the next"
	)
	-- far past where the Low meets the underside, straight ahead: pulled in to it and lit on the steel
	layout.shift = 0
	local far = 4 * (rigLow - p.z) / math.tan(w.low)
	LaserField.put(
		layout,
		i,
		1,
		p.x + far * math.cos(w.centre),
		p.y + far * math.sin(w.centre),
		p.z,
		true,
		false,
		false
	)
	local d = layout.beams[i][1]
	local run = math.sqrt((d.x - p.x) ^ 2 + (d.y - p.y) ^ 2)
	check(
		d.lit
			and LaserDraw.aim(rig, i, d)
			and math.abs(d.z - rigLow) < ROUND
			and math.abs(run - (rigLow - p.z) / math.tan(w.low)) < ROUND
			and said == 0,
		"a Deck target past where its Low meets the ring rig's underside is pulled in to it and stays lit"
	)
	layout.shift = 0
	-- a target at its own laser's foot (a line shape's point where the line passes the laser): a lens over the ring
	-- rig's underside can end no beam that near, since the line past the target would dive onto the crowd, while the
	-- same plan line holds from farther out. The beam is dark with no warning (catches the compile of a track whose
	-- cage crosses a tower laser failing on the warning); a target no run of its line holds still warns
	local over: number?
	for _, n in layout.order do
		local e = layout.emitters[n]
		if over == nil and e.position.z > rigLow and not e.stage and layout.windows[n] ~= nil then
			over = n
		end
	end
	assert(over ~= nil, "the stadium has no live laser over the ring rig's underside")
	local o: number = over
	local op, ow = layout.emitters[o].position, layout.windows[o]
	local foot = (op.z - rigLow) / 2
	local fx, fy = op.x + foot * math.cos(ow.centre), op.y + foot * math.sin(ow.centre)
	local reach = 2 * (op.z - layout.bounds.low)
	local rx, ry = op.x + reach * math.cos(ow.centre), op.y + reach * math.sin(ow.centre)
	said = 0
	LaserField.put(layout, o, 1, rx, ry, layout.bounds.low, true, false, false)
	local held = layout.beams[o][1].lit
	LaserField.put(layout, o, 1, fx, fy, layout.bounds.low, true, false, false)
	check(
		held
			and not layout.beams[o][1].lit
			and not LaserField.fits(layout, o, fx, fy, layout.bounds.low, false)
			and said == 0,
		"a target at its laser's foot, on a line that holds from farther out, is dark with no warning"
	)
	-- the same target for a laser whose window only looks up: no run of the line ends at or under the rig
	local windows = layout.windows :: { [number]: typeof(ow) }
	windows[o] = { centre = ow.centre, pan = ow.pan, low = math.rad(1), high = ow.high }
	LaserField.put(layout, o, 1, fx, fy, layout.bounds.low, true, false, false)
	windows[o] = ow
	check(not layout.beams[o][1].lit and said == 1, "a target no run of its line holds is dark and warns")
end

-- meeting-point shapes after the hold (brief 55 item 32), on each venue's live input: in a star (the stage point) and a
-- converge (every meeting point of a phrase's hops), a laser whose beam to the point keeps the clearance unlifted but
-- whose window's hold would move it (outside the pan, or under Low or over High) is left out of the shape, all its
-- beams dark (catches a member drawn off the point at its window's edge). INFO lines count the lasers left out per venue
do
	local eInput = LaserVenueInput.eclipse(Plan, Kit, Kit.ShowVenues.eclipse.Id, noWarn)
	assert(eInput ~= nil, "ECLIPSE's plan has no laser anchors")
	local venues: { { name: string, input: LaserEngine.RigInput } } = {
		{ name = "ECLIPSE", input = eInput },
		{ name = "stadium", input = LaserVenueInput.stadium(SeoulPlan, Kit, Kit.ShowVenues.hanmadang.Id, noWarn) },
	}
	-- whether emitter i's window would move the point: outside its pan, or under its Low or over its High
	local function heldOff(layout: LaserField.Layout, i: number, x: number, y: number, z: number): boolean
		local w = layout.windows[i]
		if w == nil then
			return false
		end
		local p = layout.emitters[i].position
		local hx, hy = LaserField.held(w, p, x, y)
		local pitch = math.atan2(z - p.z, math.sqrt((x - p.x) ^ 2 + (y - p.y) ^ 2))
		return hx ~= x or hy ~= y or pitch < w.low or pitch > w.high
	end
	-- the members whose beam to the point keeps the clearance and faces it but which the window holds off it
	local function offPoint(layout: LaserField.Layout, x: number, y: number, z: number): { number }
		local found: { number } = {}
		for _, i in layout.order do
			local e = layout.emitters[i]
			if
				LaserHeadroom.holds(layout.bounds, e.position, x, y, z, e.stage, false)
				and LaserField.ahead(layout, i, x, y)
				and heldOff(layout, i, x, y, z)
			then
				table.insert(found, i)
			end
		end
		return found
	end
	local function anyLit(layout: LaserField.Layout, i: number): boolean
		for _, b in layout.beams[i] do
			if b.lit then
				return true
			end
		end
		return false
	end
	local total = 0
	for _, v in venues do
		local outcome = LaserEngine.rig(v.input)
		assert(outcome.ok, `the engine refused {v.name}`)
		local layout = outcome.value.layout
		local anchors = layout.anchors
		local frame: LaserField.Frame = {
			bar = 0,
			length = TUNING.TurnBars.Drop,
			beat = 0,
			barBeats = Kit.LaserEngine.Sections.BarBeats,
			turnBars = TUNING.TurnBars.Drop,
			chaseStep = Kit.LaserEngine.Score.ChaseStep.Fast,
			meet = anchors.stage,
			energy = 1,
			hold = 0,
			holdBeats = math.huge, -- no hold step: the shape alone
			shift = 0,
		}
		local s = anchors.stage
		local starOut, drawnOff = offPoint(layout, s.x, s.y, s.z), 0
		for hold = 0, 1 do
			frame.hold = hold
			LaserField.clear(layout)
			LaserVenueShapes.evaluate(LaserNames.Shape.Star, layout, frame, nil)
			for _, i in starOut do
				drawnOff += if anyLit(layout, i) then 1 else 0
			end
		end
		frame.hold = 0
		local convergeOut: { [number]: boolean } = {}
		for hop = 0, TUNING.Meet.Spots + 1 do
			local mx, my, mz = LaserField.meetPoint(anchors, TUNING, hop, layout.meetZ)
			frame.meet = at(mx, my, mz)
			LaserField.clear(layout)
			LaserGroupShapes.evaluate(LaserNames.Shape.Converge, layout, frame, nil)
			for _, i in offPoint(layout, mx, my, mz) do
				convergeOut[i] = true
				drawnOff += if anyLit(layout, i) then 1 else 0
			end
		end
		local convergeCount = 0
		for _ in convergeOut do
			convergeCount += 1
		end
		total += #starOut + convergeCount
		print(`INFO {v.name}: left out by the hold: star {#starOut} lasers, converge {convergeCount} lasers`)
		check(drawnOff == 0, `{v.name}: no star or converge member the window holds off the point is drawn`)
	end
	check(total > 0, "the live inputs have meeting-point members the window holds off the point")
end

-- no random source in the laser path (item 66)
local SOURCES: { [string]: string } = {
	LaserHeadroom = clearanceSrc,
	LaserField = fieldSrc,
	LaserAimWorld = aimSrc,
	LaserFieldLayout = layoutSrc,
	LaserFieldPut = putSrc,
	LaserFieldTiming = timingSrc,
}
for name, src in SOURCES do
	local found = Shapes.randomRequires(src)
	check(#found == 0, `{name} names no random source {table.concat(found, ", ")}`)
end

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} tests failed`)
end
