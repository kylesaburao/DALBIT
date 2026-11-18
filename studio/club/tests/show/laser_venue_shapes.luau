--!strict
-- Offline tests for the laser engine's venue level (studio/club/client/Show/Laser/LaserVenueShapes.luau, brief 51 items 11, 15,
-- 20, 39, 40, 41 and 46) on the real stadium plan's lasers, the rig fixture's new sets and ECLIPSE's tuples, laid out by LaserField
-- with Kit.LaserEngine.Shapes (studio/club/tests/show/fixtures/lasershapes.luau). Each check names the failure it
-- catches: a non-finite target; a lit beam that breaks the clearance (by LaserHeadroom's rule and by sampling the
-- beam); a fan lighting more than its 5 beams; a frame drawing differently twice; a mirrored shape whose partner beams
-- aren't its primaries' mirror images; the star not meeting at the stage point; a random source in the module; a laser
-- the whole-rig hit (the sweep and facing) leaves dark. The reach of
-- every shape by aim class prints as INFO lines (the share of lit beams outside their emitter's span, under the
-- class windows as they stand and with today's classes' low opened), and the shapes today's stadium lasers throw clear
-- of every clamp are pinned. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_venue_shapes.luau kit studio/npc/tests/kit.luau studio/club/client/Show/Laser/LaserVenueShapes.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsSrc, moduleSrc = ...
local LaserVenueShapes = require("../../client/Show/Laser/LaserVenueShapes")
local LaserField = require("../../client/Show/Laser/LaserField")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local Shapes = require("./fixtures/lasershapes")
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

local SHAPE = LaserNames.Shape

-- every venue-level shape of the menu is drawn here, and nothing else
do
	local want: { string } = {}
	for shape, level in LaserNames.LevelOf do
		if level == LaserNames.Level.Venue then
			table.insert(want, shape)
		end
	end
	-- and the venue sweep (item 39), LaserNames' sweep drawn at the venue level
	table.insert(want, SHAPE.Sweep)
	table.sort(want)
	check(
		table.concat(want, " ") == table.concat(LaserVenueShapes.Shapes, " "),
		"LaserVenueShapes draws every venue-level shape of LaserNames, and the venue sweep"
	)
end

local stats = Shapes.levelSuite(Kit, Plan, {
	label = "venue shapes",
	evaluate = LaserVenueShapes.evaluate,
	shapes = LaserVenueShapes.Shapes,
	mirrored = LaserVenueShapes.Mirrored,
	roof = LaserVenueShapes.Roof,
	meets = {
		[SHAPE.Star] = function(layout)
			return layout.anchors.stage
		end,
	},
	source = moduleSrc,
}, check)

-- today's stadium lasers: the venue shapes some aim class throws with no clamp at all under its derived window (Kit's
-- Rig.Aims, studio/club/tests/show/laser_aim_windows.luau), printed for the record. The roof shapes: while Kit has the
-- Centre ring live it threads every sunburst and vortex beam through a gap; without it their stand-ins (the sector ring,
-- at the ring rig's height) keep under the rig, no beam of theirs threading a gap
do
	local today = stats["stadium today"]
	print(`INFO stadium today, clear of every clamp: {table.concat(Shapes.throwable(today), ", ")}`)
	local names = Kit.LaserRigNames
	if Kit.ShowVenues.hanmadang.Rig.Sets[names.Set.Centre].Live then
		check(
			today[SHAPE.Sunburst].unthreaded == 0 and today[SHAPE.Vortex].unthreaded == 0,
			"venue shapes: today's live Centre ring threads every sunburst and vortex beam through a gap"
		)
	else
		check(
			today[SHAPE.Sunburst].unthreaded == today[SHAPE.Sunburst].lit,
			"venue shapes: today's sunburst stand-ins keep every beam under the ring rig"
		)
	end
	local built = stats["stadium built"]
	check(
		built[SHAPE.Sunburst].unthreaded == 0 and built[SHAPE.Vortex].unthreaded == 0,
		"venue shapes: the built Centre ring threads every sunburst and vortex beam through a gap"
	)
end

-- the lasers of a drawn layout not lighting exactly one beam ahead of their lens, by id, added to dark once each
local function notOneAhead(layout: LaserField.Layout, dark: { string })
	for _, i in layout.order do
		local lit = 0
		for _, b in layout.beams[i] do
			lit += if b.lit and LaserField.ahead(layout, i, b.x, b.y) then 1 else 0
		end
		if lit ~= 1 and table.find(dark, layout.emitters[i].id) == nil then
			table.insert(dark, layout.emitters[i].id)
		end
	end
end

-- facing (brief 76 items 4 and 17), on every case and frame: the whole-rig hit (the sweep, then facing with awayOnly)
-- and facing on every laser (a dark accent's last resort) each light one beam ahead of every live laser; catches a
-- laser either leaves dark (a lens whose sweep point stands behind it)
for _, case in Shapes.cases(Kit, Plan, function() end) do
	local layout = case.build()
	local hitDark, allDark = {}, {}
	for _, frame in Shapes.frames(Kit, layout) do
		LaserField.clear(layout)
		LaserVenueShapes.evaluate(SHAPE.Sweep, layout, frame, nil)
		LaserVenueShapes.facing(layout, frame, layout.order, true)
		notOneAhead(layout, hitDark)
		LaserField.clear(layout)
		LaserVenueShapes.facing(layout, frame, layout.order, false)
		notOneAhead(layout, allDark)
	end
	check(#hitDark == 0, `{case.name}: the hit lights one beam ahead of every laser ({table.concat(hitDark, " ")})`)
	check(#allDark == 0, `{case.name}: facing lights one beam ahead of every laser ({table.concat(allDark, " ")})`)
end

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} tests failed`)
end
