--!strict
-- Offline tests for the laser engine's group level (studio/club/client/Show/Laser/LaserGroupShapes.luau, brief 51 items 10, 12,
-- 14, 30, 31 and 32) on the real stadium plan's lasers, the rig fixture's new sets and ECLIPSE's tuples, laid out by LaserField
-- with Kit.LaserEngine.Shapes (studio/club/tests/show/fixtures/lasershapes.luau). Each check names the failure it
-- catches: a non-finite target; a lit beam that breaks the clearance (by LaserHeadroom's rule and by sampling the
-- beam); a fan lighting more than its 5 beams; a frame drawing differently twice; a mirrored shape whose partner beams
-- aren't its primaries' mirror images; converge not meeting at the meeting point; a random source in the module. The reach of
-- every shape by aim class prints as INFO lines (the share of lit beams outside their emitter's span, under the
-- class windows as they stand and with today's classes' low opened), and the shapes today's stadium lasers throw clear
-- of every clamp are pinned. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_group_shapes.luau kit studio/npc/tests/kit.luau studio/club/client/Show/Laser/LaserGroupShapes.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsSrc, moduleSrc = ...
local LaserGroupShapes = require("../../client/Show/Laser/LaserGroupShapes")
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

-- every group-level shape of the menu is drawn here, and nothing else
do
	local want: { string } = {}
	for shape, level in LaserNames.LevelOf do
		if level == LaserNames.Level.Group then
			table.insert(want, shape)
		end
	end
	table.sort(want)
	check(
		table.concat(want, " ") == table.concat(LaserGroupShapes.Shapes, " "),
		"LaserGroupShapes draws every group-level shape of LaserNames"
	)
end

local stats = Shapes.levelSuite(Kit, Plan, {
	label = "group shapes",
	evaluate = LaserGroupShapes.evaluate,
	shapes = LaserGroupShapes.Shapes,
	mirrored = LaserGroupShapes.Mirrored,
	roof = {},
	meets = {
		[SHAPE.Converge] = function(_layout, frame)
			return frame.meet
		end,
	},
	source = moduleSrc,
}, check)

-- today's stadium lasers: the group shapes some aim class throws with no clamp at all, under the windows as they stand
-- and with the scan's low opened (LaserAimWorld.scanSpan; the open question of slice 5's renderer)
do
	local today = stats["stadium today"]
	local standing, open = Shapes.throwable(today, false), Shapes.throwable(today, true)
	print(`INFO stadium today, windows as they stand: {table.concat(standing, ", ")}`)
	print(`INFO stadium today, today's low opened: {table.concat(open, ", ")}`)
	check(
		standing[1] == SHAPE.Crossfire and #standing == 1,
		"group shapes: today's stadium lasers throw crossfire (Wall)"
	)
	check(
		table.concat(open, " ")
			== table.concat({ SHAPE.Converge, SHAPE.Crossfire, SHAPE.GroupChase, SHAPE.Tunnel }, " "),
		"group shapes: with today's low opened, they throw converge, crossfire, group chase and tunnel"
	)
end

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} tests failed`)
end
