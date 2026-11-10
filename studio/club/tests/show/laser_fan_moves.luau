--!strict
-- Offline tests for the laser engine's fan level (studio/club/client/Show/Laser/LaserFanMoves.luau, brief 51 items 7, 9,
-- 13 and 30) on the real stadium plan's lasers, the rig fixture's new sets and ECLIPSE's tuples, laid out by LaserField
-- with Kit.LaserEngine.Shapes (studio/club/tests/show/fixtures/lasershapes.luau). Each check names the failure it
-- catches: a non-finite target; a lit beam that breaks the clearance (by LaserHeadroom's rule and by sampling the
-- beam); a fan lighting more than its 5 beams; a frame drawing differently twice; a random source in the module. The
-- reach of every move by aim class prints as INFO lines (the share of lit beams outside their emitter's span, under the
-- class windows as they stand and with today's classes' low opened), and the moves today's stadium lasers throw clear
-- of every clamp are pinned. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_fan_moves.luau kit studio/npc/tests/kit.luau studio/club/client/Show/Laser/LaserFanMoves.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsSrc, moduleSrc = ...
local LaserFanMoves = require("../../client/Show/Laser/LaserFanMoves")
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

-- every fan-level shape of the menu is drawn here, and nothing else
do
	local want: { string } = {}
	for shape, level in LaserNames.LevelOf do
		if level == LaserNames.Level.Fan then
			table.insert(want, shape)
		end
	end
	table.sort(want)
	check(
		table.concat(want, " ") == table.concat(LaserFanMoves.Shapes, " "),
		"LaserFanMoves draws every fan-level shape of LaserNames"
	)
end

local stats = Shapes.levelSuite(Kit, Plan, {
	label = "fan moves",
	evaluate = LaserFanMoves.evaluate,
	shapes = LaserFanMoves.Shapes,
	mirrored = {},
	roof = {},
	meets = {},
	source = moduleSrc,
}, check)

-- today's stadium lasers: the moves some aim class throws with no clamp at all, under the windows as they stand and with
-- the scan's low opened (LaserAimWorld.scanSpan; the open question of slice 5's renderer)
do
	local today = stats["stadium today"]
	local standing, open = Shapes.throwable(today, false), Shapes.throwable(today, true)
	print(`INFO stadium today, windows as they stand: {table.concat(standing, ", ")}`)
	print(`INFO stadium today, today's low opened: {table.concat(open, ", ")}`)
	check(#standing == 0, "fan moves: today's stadium lasers throw no fan move clear of their scan's lowest")
	check(
		table.concat(open, " ") == table.concat(LaserFanMoves.Shapes, " "),
		"fan moves: with today's low opened, the Out and Down lasers (facing the bowl's centre, item 93) throw every move"
	)
end

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} tests failed`)
end
