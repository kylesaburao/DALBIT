--!strict
-- Offline tests for the laser engine's venue level (studio/club/client/Show/Laser/LaserVenueShapes.luau, brief 51 items 11, 15,
-- 20, 39, 40, 41 and 46) on the real stadium plan's lasers, the rig fixture's new sets and ECLIPSE's tuples, laid out by LaserField
-- with Kit.LaserEngine.Shapes (studio/club/tests/show/fixtures/lasershapes.luau). Each check names the failure it
-- catches: a non-finite target; a lit beam that breaks the clearance (by LaserHeadroom's rule and by sampling the
-- beam); a fan lighting more than its 5 beams; a frame drawing differently twice; a mirrored shape whose partner beams
-- aren't its primaries' mirror images; the star not meeting at the stage point; a random source in the module. The reach of
-- every shape by aim class prints as INFO lines (the share of lit beams outside their emitter's span, under the
-- class windows as they stand and with today's classes' low opened), and the shapes today's stadium lasers throw clear
-- of every clamp are pinned. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_venue_shapes.luau kit studio/npc/tests/kit.luau studio/club/client/Show/Laser/LaserVenueShapes.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsSrc, moduleSrc = ...
local LaserVenueShapes = require("../../client/Show/Laser/LaserVenueShapes")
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

-- today's stadium lasers: the venue shapes some aim class throws with no clamp at all, under the windows as they stand
-- and with the scan's low opened (LaserAimWorld.scanSpan; the open question of slice 5's renderer). The roof shapes'
-- stand-ins (the sector ring, at the ring rig's height) keep under the rig: no beam of theirs threads a gap
do
	local today = stats["stadium today"]
	local standing, open = Shapes.throwable(today, false), Shapes.throwable(today, true)
	print(`INFO stadium today, windows as they stand: {table.concat(standing, ", ")}`)
	print(`INFO stadium today, today's low opened: {table.concat(open, ", ")}`)
	check(
		table.concat(standing, " ") == table.concat({ SHAPE.Star, SHAPE.Sunburst, SHAPE.Vortex }, " "),
		"venue shapes: today's stadium lasers throw the star, sunburst and vortex"
	)
	check(
		table.concat(open, " ")
			== table.concat({
				SHAPE.Ceiling,
				SHAPE.GridCeiling,
				SHAPE.Halo,
				SHAPE.LightWalls,
				SHAPE.Star,
				SHAPE.Sunburst,
				SHAPE.Sweep,
				SHAPE.Vortex,
			}, " "),
		"venue shapes: with today's low opened, they throw the ceiling, grid ceiling, halo, light walls, star, sunburst, sweep and vortex"
	)
	check(
		today[SHAPE.Sunburst].unthreaded == today[SHAPE.Sunburst].lit,
		"venue shapes: today's sunburst stand-ins keep every beam under the ring rig"
	)
	local built = stats["stadium built"]
	check(
		built[SHAPE.Sunburst].unthreaded == 0 and built[SHAPE.Vortex].unthreaded == 0,
		"venue shapes: the built Centre ring threads every sunburst and vortex beam through a gap"
	)
end

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} tests failed`)
end
