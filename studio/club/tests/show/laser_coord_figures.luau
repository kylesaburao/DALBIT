--!strict
-- Offline tests for brief 85's pattern laser figures (studio/club/client/Show/Laser/LaserCoordFigures.luau and its parts
-- LaserCoordEclipse and LaserCoordStadium) on the shape fixture's venues (studio/club/tests/show/fixtures/
-- lasershapes.luau: the stadium today, ECLIPSE with every set built), with Kit.LaserEngine.Shapes. The beam counts are
-- the accepted spec's (docs/detail-notes/85-coordinated-firing: each pattern README's "What each fixture does" and
-- INDEX.md's checker table). Each check names the failure it catches: a pattern look (CoordNames.LaserLook) no module
-- draws, or a figure that isn't ready at the room level; a figure lighting a beam count other than the spec's on its
-- venue, or any beam on the other venue; count() disagreeing with what the figure draws; a lit beam breaking the
-- clearance (LaserHeadroom's rule and the fixture's sampled check, the lowest beam over the floor included), a target
-- behind its laser, or an aim outside its laser's window (its Pan of 90 either side of its facing, Kit's Low and High),
-- or a beam moved off its figure's plan line or raised over its target's elevation (the clearance may only lower it:
-- LaserHeadroom's Under and the ring rig's underside); a frame drawing differently twice; a beams list lighting other
-- beams than it names (BURST's halves); the iris not passing the meeting point at value 0 or its open point at 1;
-- CANOPY's far ends off their range, or lowered by the clearance (its top sits under it); a hoop beam not ending on the
-- next laser of its own ring, or the pylon rings not split low and high; a member list's other lasers lit. Run from
-- the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_coord_figures.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...` (KitShim). It prints
-- one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsSrc = ...
local CoordNames = require("../../client/Show/Coord/CoordNames")
local LaserCoordEclipse = require("../../client/Show/Laser/LaserCoordEclipse")
local LaserCoordFigures = require("../../client/Show/Laser/LaserCoordFigures")
local LaserCoordStadium = require("../../client/Show/Laser/LaserCoordStadium")
local LaserDraw = require("../../client/Show/Laser/LaserDraw")
local LaserField = require("../../client/Show/Laser/LaserField")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local Shapes = require("./fixtures/lasershapes")
local Kit, Plan = require("../KitShim")(kitSrc, stubsSrc)

type Shape = LaserNames.Shape
type Layout = LaserField.Layout
type Frame = LaserField.Frame

local SHAPE = LaserNames.Shape
local LOOK = CoordNames.LaserLook
local COORD: LaserCoordFigures.Tuning = Kit.LaserEngine.Shapes.Room.Coord
-- studs: two targets agree when they differ by float rounding only
local EPS = 1e-6
-- the fixture's case names (Shapes.sampled: one case per venue)
local STADIUM = "stadium"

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

-- each figure's beams on its venue with every beam lit, the spec's counts (the README named beside each)
local ECLIPSE_BEAMS: { [Shape]: number } = {
	[SHAPE.RunwaySheet] = 12, -- runway: six DJ lasers, two beams each by bar 8
	[SHAPE.CarouselFence] = 10, -- carousel: the fence's ten beams
	[SHAPE.KickFan] = 16, -- kickwave: row 0, the DJ's 16-beam fan
	[SHAPE.KickFanThin] = 10, -- kickwave REDUCE MOTION: the fan thinned to 10
	[SHAPE.KickCross] = 18, -- kickwave: rows 1 to 3, three beams a side laser
	[SHAPE.KickCrossThin] = 12, -- kickwave REDUCE MOTION: the crossings at two beams each
	[SHAPE.BurstFan] = 24, -- burst: the full fan
	[SHAPE.BurstRungs] = 12, -- burst: the side lasers' 12 rung beams
	[SHAPE.EclipseIris] = 12, -- riser: all 12, one beam each
	[SHAPE.CanopySheet] = 20, -- canopy: the sheet's 20 beams
}
local STADIUM_BEAMS: { [Shape]: number } = {
	[SHAPE.DeckFan] = 16, -- kickwave rank 0, burst: the deck's 16
	[SHAPE.DeckFanWide] = 24, -- runway: 24 beams by bar 8
	[SHAPE.HoopRim] = 12, -- carousel: the 12 floor-rim lasers
	[SHAPE.HoopInner] = 12, -- kickwave rank 1: the inner ring's 12
	[SHAPE.HoopOuter] = 12, -- carousel: the 12 outer-ring lasers
	[SHAPE.HoopPylonLow] = 8, -- carousel: the 8 lower pylon lasers
	[SHAPE.HoopPylonHigh] = 8, -- kickwave rank 3: both pylon hoops are 16
	[SHAPE.StadiumIris] = 28, -- riser: 28 steady beams
	[SHAPE.CanopyTent] = 24, -- canopy: the tent's 24
}

-- every pattern look is a figure this module draws, ready at the room level, and every figure is a look
do
	local looks: { [string]: boolean } = {}
	local bad: { string } = {}
	for _, shape: Shape in LOOK :: { [string]: Shape } do
		looks[shape] = true
		if
			table.find(LaserCoordFigures.Shapes, shape) == nil
			or not LaserDraw.isReady(shape)
			or not LaserDraw.drawsByShape(shape)
			or LaserNames.LevelOf[shape] ~= LaserNames.Level.Room
		then
			table.insert(bad, shape)
		end
	end
	for _, shape: Shape in LaserCoordFigures.Shapes do
		if not looks[shape] or (ECLIPSE_BEAMS[shape] == nil and STADIUM_BEAMS[shape] == nil) then
			table.insert(bad, shape)
		end
	end
	check(#bad == 0, `every pattern look is a ready room figure and every figure a look ({table.concat(bad, " ")})`)
end

local function lit(layout: Layout): number
	local n = 0
	for _, beams in layout.beams do
		for _, b in beams do
			n += if b.lit then 1 else 0
		end
	end
	return n
end

-- a still frame with a figure's coord
local function frameWith(layout: Layout, value: { number }?, beams: { number }?): Frame
	local frame = table.clone(Shapes.frames(Kit, layout)[1])
	if value ~= nil then
		frame.coord = { value = value, beams = beams }
	elseif beams ~= nil then
		frame.coord = { value = {}, beams = beams }
	end
	return frame
end

-- every emitter at one value
local function all(layout: Layout, v: number): { number }
	local out: { number } = {}
	for i in layout.emitters do
		out[i] = v
	end
	return out
end

local function draw(layout: Layout, shape: Shape, frame: Frame, members: { number }?)
	LaserField.clear(layout)
	LaserCoordFigures.evaluate(shape, layout, frame, members)
end

-- the part's own target for emitter i's beam k
local function target(shape: Shape, layout: Layout, i: number, k: number, v: number): (number, number, number)
	if table.find(LaserCoordEclipse.Shapes, shape) ~= nil then
		return LaserCoordEclipse.target(shape, COORD, layout, i, k, v)
	end
	return LaserCoordStadium.target(shape, COORD, layout, i, k, v)
end

-- lit beams off their figure's plan line from the lens, or over its target's elevation (the clearance may only lower a
-- beam)
local function moved(layout: Layout, shape: Shape, v: number): number
	local n = 0
	for i, beams in layout.beams do
		local p = layout.emitters[i].position
		for k, b in beams do
			if b.lit then
				local x, y, z = target(shape, layout, i, k, v)
				local cross = (b.x - p.x) * (y - p.y) - (b.y - p.y) * (x - p.x)
				local ahead = (b.x - p.x) * (x - p.x) + (b.y - p.y) * (y - p.y)
				local run = math.sqrt((b.x - p.x) ^ 2 + (b.y - p.y) ^ 2)
				local want = math.sqrt((x - p.x) ^ 2 + (y - p.y) ^ 2)
				local rises = math.atan2(b.z - p.z, run) > math.atan2(z - p.z, want) + EPS
				if math.abs(cross) > EPS * want or ahead <= 0 or rises then
					n += 1
				end
			end
		end
	end
	return n
end

-- the figures' draw as the fixture's Evaluate, which names a shape by its text (a figure's name: Shapes.run passes the
-- shape it is given)
local function evaluate(name: string, layout: Layout, frame: Frame, members: { number }?): boolean
	return LaserCoordFigures.evaluate(name :: Shape, layout, frame, members)
end

local cases = Shapes.sampled(Shapes.cases(Kit, Plan, function() end))
for _, case in cases do
	local isStadium = string.sub(case.name, 1, #STADIUM) == STADIUM
	local layout = case.build()
	local frame = frameWith(layout, nil, nil)
	for _, shape: Shape in LaserCoordFigures.Shapes do
		local own = if isStadium then STADIUM_BEAMS[shape] else ECLIPSE_BEAMS[shape]
		draw(layout, shape, frame, nil)
		local n = lit(layout)
		check(n == (own or 0), `{case.name} {shape}: lights {own or 0} beams (got {n})`)
		check(LaserCoordFigures.count(shape, layout) == n, `{case.name} {shape}: count() is the beams it draws`)
		check(moved(layout, shape, 1) == 0, `{case.name} {shape}: every beam on its figure's line, never raised`)
		local stats = Shapes.run(Kit, evaluate, shape, case, false)
		check(
			stats.nonFinite == 0 and stats.breaks == 0 and stats.sampledBreaks == 0,
			`{case.name} {shape}: every beam keeps the clearance`
		)
		check(stats.behind == 0, `{case.name} {shape}: no target behind its laser`)
		check(stats.clamps == 0, `{case.name} {shape}: every aim inside its laser's window`)
		local one, two = case.build(), case.build()
		draw(one, shape, frameWith(one, nil, nil), nil)
		draw(two, shape, frameWith(two, nil, nil), nil)
		check(Shapes.same(one, two), `{case.name} {shape}: the same frame draws the same beams`)
	end

	if not isStadium then
		-- BURST's halves: beams {1, 3} and {2, 4} light 12 each, apart
		draw(layout, SHAPE.BurstFan, frameWith(layout, nil, { 1, 3 }), nil)
		local a = lit(layout)
		local odd = true
		for _, beams in layout.beams do
			for k, b in beams do
				odd = odd and (not b.lit or k % 2 == 1)
			end
		end
		draw(layout, SHAPE.BurstFan, frameWith(layout, nil, { 2, 4 }), nil)
		check(a == 12 and lit(layout) == 12 and odd, "ECLIPSE burst fan: each half lights its own 12 beams")
		-- the iris (the spec's construction): at value 1 each beam through the point Radius (at most Reach of the laser's
		-- distance) to the left of the meeting point, square to the line from the laser; at 0 through the point itself
		local mx, my = LaserCoordEclipse.meetPoint(COORD.Dance, COORD.DanceStep)
		local iris = COORD.EclipseIris
		local through, count = true, 0
		for _, v in { 0, 1 } do
			draw(layout, SHAPE.EclipseIris, frameWith(layout, all(layout, v), nil), nil)
			for i, beams in layout.beams do
				local b, p = beams[1], layout.emitters[i].position
				if b.lit then
					count += 1
					local ux, uy = mx - p.x, my - p.y
					local far = math.sqrt(ux * ux + uy * uy)
					local r = v * math.min(iris.Radius, iris.Reach * far)
					local px, py = mx - uy / far * r, my + ux / far * r
					local dx, dy = b.x - p.x, b.y - p.y
					local off = math.abs(dx * (py - p.y) - dy * (px - p.x)) / math.sqrt(dx * dx + dy * dy)
					through = through and off < EPS
				end
			end
		end
		check(
			through and count == 2 * ECLIPSE_BEAMS[SHAPE.EclipseIris],
			"ECLIPSE iris: through the meeting point at 0, open to its radius at 1"
		)
		-- CANOPY: the figure's far ends at FarLow at 0 and its top (FarHigh under the room's headroom) at 1, drawn there,
		-- so the clearance flattens no part of the wave
		local sheet, ends = COORD.CanopySheet, true
		for _, v in { 0, 1 } do
			draw(layout, SHAPE.CanopySheet, frameWith(layout, all(layout, v), nil), nil)
			local want = if v == 0 then sheet.FarLow else LaserCoordEclipse.canopyTop(COORD, layout)
			for i, beams in layout.beams do
				for k, b in beams do
					if b.lit then
						local _, _, z = target(SHAPE.CanopySheet, layout, i, k, v)
						ends = ends and math.abs(z - want) < EPS and math.abs(b.z - z) < EPS
					end
				end
			end
		end
		check(
			ends and LaserCoordEclipse.canopyTop(COORD, layout) <= sheet.FarHigh,
			"ECLIPSE canopy sheet: far ends at FarLow at 0 and its top at 1, none lowered"
		)
	else
		-- the stadium iris closes on the floor's centre at Z
		draw(layout, SHAPE.StadiumIris, frameWith(layout, all(layout, 0), nil), nil)
		local c, centred = layout.anchors.floorCentre, lit(layout) > 0
		for _, beams in layout.beams do
			local b = beams[1]
			centred = centred
				and (
					not b.lit
					or (
						math.abs(b.x - c.x) < EPS
						and math.abs(b.y - c.y) < EPS
						and math.abs(b.z - COORD.StadiumIris.Z) < EPS
					)
				)
		end
		check(centred, "stadium iris: every beam through the floor's centre at Z at value 0")
		-- each hoop beam ends on another laser of its ring (same aim class, same height); the pylon rings split
		local onRing, lowZ, highZ = true, -math.huge, math.huge
		for _, shape: Shape in
			{ SHAPE.HoopRim, SHAPE.HoopInner, SHAPE.HoopOuter, SHAPE.HoopPylonLow, SHAPE.HoopPylonHigh }
		do
			draw(layout, shape, frame, nil)
			for i, beams in layout.beams do
				local b, e = beams[1], layout.emitters[i]
				if b.lit then
					local hits = false
					for j, f in layout.emitters do
						local q = f.position
						hits = hits
							or (
								j ~= i
								and f.aim == e.aim
								and q.z == e.position.z
								and math.abs(q.x - b.x) < EPS
								and math.abs(q.y - b.y) < EPS
							)
					end
					onRing = onRing and hits
					if shape == SHAPE.HoopPylonLow then
						lowZ = math.max(lowZ, e.position.z)
					elseif shape == SHAPE.HoopPylonHigh then
						highZ = math.min(highZ, e.position.z)
					end
				end
			end
		end
		check(onRing, "stadium hoops: every beam ends on the next laser of its own ring")
		check(lowZ < highZ, "stadium pylon hoops: the low ring's lasers all under the high ring's")
	end

	-- a member list: only those lasers light
	local some = { layout.order[1], layout.order[2] }
	local stray = 0
	for _, shape: Shape in LaserCoordFigures.Shapes do
		draw(layout, shape, frame, some)
		for i, beams in layout.beams do
			for _, b in beams do
				stray += if b.lit and table.find(some, i) == nil then 1 else 0
			end
		end
	end
	check(stray == 0, `{case.name}: a figure lights only the members it is given`)
end

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("laser_coord_figures: " .. failed .. " test(s) failed")
end
