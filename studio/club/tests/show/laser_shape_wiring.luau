--!strict
-- Offline tests for the laser engine's shared surface for brief 76's coordinated shapes (studio/club/client/Show/Laser:
-- LaserNames, LaserDraw, LaserChaseShapes, LaserSnapShapes, brief 85's LaserCoordFigures, LaserSync, LaserFire) on the
-- shape fixture's venues (studio/club/tests/show/fixtures/lasershapes.luau). Each check names the failure it catches: a
-- shape added without its level, its family or a draw module; a shape two modules claim; a room-level shape no module
-- draws by shape; a shape-dispatched shape the venue's record holds before its module lists it ready; a level-dispatched
-- shape left out of the record; a draw module or a firing rule that changes what the engine draws before its package
-- fills it in; a together sync that moves a laser off the shape's own move. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_shape_wiring.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...` (KitShim). It prints
-- one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsSrc = ...
local LaserChaseShapes = require("../../client/Show/Laser/LaserChaseShapes")
local LaserCoordFigures = require("../../client/Show/Laser/LaserCoordFigures")
local LaserDraw = require("../../client/Show/Laser/LaserDraw")
local LaserField = require("../../client/Show/Laser/LaserField")
local LaserFire = require("../../client/Show/Laser/LaserFire")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local LaserSnapShapes = require("../../client/Show/Laser/LaserSnapShapes")
local LaserSync = require("../../client/Show/Laser/LaserSync")
local Shapes = require("./fixtures/lasershapes")
local Kit, Plan = require("../KitShim")(kitSrc, stubsSrc)

type Shape = LaserNames.Shape

local LEVEL = LaserNames.Level
-- each shape module's dispatch surface (LaserDraw's ShapeModule)
local MODULES: { { Shapes: { Shape }, Ready: { [Shape]: true } } } =
	{ LaserChaseShapes, LaserSnapShapes, LaserCoordFigures }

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

-- the shapes each shape module claims, and the shapes claimed twice
local claimed: { [string]: boolean } = {}
local twice: { string } = {}
for _, module in MODULES do
	for _, shape in module.Shapes do
		if claimed[shape] then
			table.insert(twice, shape)
		end
		claimed[shape] = true
	end
end
check(#twice == 0, `no shape is drawn by two shape modules ({table.concat(twice, " ")})`)

-- every shape a module claims has a level, a family and the dispatch by shape
do
	local bad: { string } = {}
	for shape in claimed do
		local typed = shape :: Shape
		if
			LaserNames.LevelOf[typed] == nil
			or LaserNames.FamilyOf[typed] == nil
			or not LaserDraw.drawsByShape(shape)
		then
			table.insert(bad, shape)
		end
	end
	check(
		#bad == 0,
		`every shape module's shape has a LevelOf, a FamilyOf and a draw dispatch entry ({table.concat(bad, " ")})`
	)
end

-- every shape name of LaserNames has a level, a family and, at the room level, its own draw module: a name added to
-- LaserNames.Shape without the rest of its wiring
do
	local bad: { string } = {}
	for _, shape in LaserNames.Shape do
		local level = LaserNames.LevelOf[shape]
		if
			level == nil
			or LaserNames.FamilyOf[shape] == nil
			or (level == LEVEL.Room and not LaserDraw.drawsByShape(shape))
		then
			table.insert(bad, shape)
		end
	end
	check(#bad == 0, `every LaserNames.Shape name is wired: a level, a family, a draw ({table.concat(bad, " ")})`)
end

-- every shape of LaserNames has a family (brief 76 item 4: any hero's accent comes from its family); every room-level
-- shape is drawn by its own module, and only those are
do
	local noFamily, undrawn, stray = {}, {}, {}
	for shape, level in LaserNames.LevelOf do
		if LaserNames.FamilyOf[shape] == nil then
			table.insert(noFamily, shape)
		end
		if level == LEVEL.Room and not LaserDraw.drawsByShape(shape) then
			table.insert(undrawn, shape)
		end
		if level ~= LEVEL.Room and LaserDraw.drawsByShape(shape) then
			table.insert(stray, shape)
		end
	end
	check(#noFamily == 0, `every shape has a family ({table.concat(noFamily, " ")})`)
	check(#undrawn == 0, `every room-level shape has its own draw module ({table.concat(undrawn, " ")})`)
	check(#stray == 0, `no fan, group or venue shape is dispatched by shape ({table.concat(stray, " ")})`)
end

-- readiness: a level-dispatched shape is always ready; a shape-dispatched one exactly when its module lists it
do
	local bad: { string } = {}
	for shape in LaserNames.LevelOf do
		local want = true
		for _, module in MODULES do
			if table.find(module.Shapes, shape) ~= nil then
				want = module.Ready[shape] == true
			end
		end
		if LaserDraw.isReady(shape) ~= want then
			table.insert(bad, shape)
		end
	end
	check(#bad == 0, `LaserDraw.isReady follows each module's Ready list ({table.concat(bad, " ")})`)
	check(not LaserDraw.isReady("not_a_shape"), "LaserDraw.isReady refuses a name that is no shape")
end

-- the sync modes are the four of brief 76 items 1 and 14
do
	local n = 0
	for _ in LaserNames.Sync do
		n += 1
	end
	check(n == 4, "LaserNames.Sync holds together, mirrored, wave and kaleidoscope")
end

-- on each venue: the unready shapes draw nothing, and the sync offsets and firing rule keep every beam as it is drawn
-- the layouts' warnings are the shape suites' to check; here they pass unread
local function warn(_reason: string, _detail: string?) end
local syncTuning: LaserSync.Tuning = Kit.LaserEngine.Shapes.Sync
local fireTuning: LaserFire.Tuning = Kit.LaserEngine.Engine.Fire
for _, case in Shapes.cases(Kit, Plan, warn) do
	local layout = case.build()
	local frames = Shapes.frames(Kit, layout)
	local drewNothing, identity, steady = true, true, true
	for shape in claimed do
		if LaserDraw.isReady(shape) then
			continue
		end
		local level = LaserNames.LevelOf[shape :: Shape]
		for _, frame in frames do
			LaserField.clear(layout)
			local drawn = LaserDraw.draw(level, shape, layout, frame, nil)
			for _, beams in layout.beams do
				for _, beam in beams do
					drewNothing = drewNothing and not drawn and not beam.lit
				end
			end
		end
	end
	-- together (and no sync) keeps every laser on the shape's own move; mirrored, wave and kaleidoscope move them by
	-- their places (brief 76 items 1 and 14), which laser_sync checks
	for _, i in layout.order do
		local lag, sign = LaserSync.offset(syncTuning, LaserNames.Sync.Together, layout, i)
		local noLag, noSign = LaserSync.offset(syncTuning, nil, layout, i)
		identity = identity and lag == 0 and sign == 1 and noLag == 0 and noSign == 1
	end
	for _, frame in frames do
		steady = steady and LaserFire.isOn(fireTuning, nil, frame)
	end
	check(drewNothing, `{case.name}: a shape its module doesn't list ready draws nothing`)
	check(identity, `{case.name}: together and no sync keep each laser on the shape's own move`)
	check(steady, `{case.name}: a stretch with no firing record keeps every drawn beam on`)
end

print(`laser shape wiring: {passed} passed, {failed} failed`)
if failed > 0 then
	error(`laser shape wiring: {failed} failed`)
end
