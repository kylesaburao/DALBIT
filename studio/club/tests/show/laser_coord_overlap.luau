--!strict
-- Offline tests for the bind-time check that no laser lies in two laser figures that play at once
-- (studio/club/client/Show/Laser/LaserCoordOverlap.luau; brief 85 round 2's renderer contract, the Lasers row). On the
-- shape fixture's sampled venues (studio/club/tests/show/fixtures/lasershapes.luau) with the real patterns (CoordPatterns
-- over PatternValues.fromKit): the committed patterns hold no overlap at either venue (KICK WAVE's six stadium figures
-- and CAROUSEL's three hoops sit on their own lasers); and planted stages catch what it must: two figures sharing
-- lasers in one stage (a REDUCE MOTION stage too), named with the first shared laser and the count, while two plans of
-- one figure (BURST's halves), plans that never play together (afterBuild true and false) and plans of other layers
-- pass; two plans of one figure whose beams differ are found when they can be lit at once at different levels (a hold
-- under another) and pass when their unison grids never fire together (BURST's beat and off-beat eighths). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_coord_overlap.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...` (KitShim). It prints
-- one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsSrc = ...
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordPatterns = require("../../client/Show/Coord/CoordPatterns")
local CoordTypes = require("../../client/Show/Coord/CoordTypes")
local LaserCoordFigures = require("../../client/Show/Laser/LaserCoordFigures")
local LaserCoordOverlap = require("../../client/Show/Laser/LaserCoordOverlap")
local LaserField = require("../../client/Show/Laser/LaserField")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local PatternValues = require("../../client/Show/Coord/Patterns/PatternValues")
local Shapes = require("./fixtures/lasershapes")
local Kit, Plan = require("../KitShim")(kitSrc, stubsSrc)

type LayerPlan = CoordTypes.LayerPlan
type Layout = LaserField.Layout
type Shape = LaserNames.Shape

local LAYER = CoordNames.Layer
local ROLE = CoordNames.Role
local SHAPE = LaserNames.Shape
-- the fixture's case names (Shapes.sampled: one case per venue)
local STADIUM = "stadium"
local PLANTED = "planted"
-- a planted level under full, and an eighth note in beats (the planted grids' step)
local OFFBEAT = 0.6
local EIGHTH = Kit.ShowCoord.Grid.StepBeats * 2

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

local warnings: { string } = {}
local PATTERNS = CoordPatterns.build(PatternValues.fromKit(Kit), function(message: string)
	table.insert(warnings, message)
end)
check(#warnings == 0, "the patterns build without a warning")

-- a hold plan on a layer with a look, its beams and afterBuild
local function plan(layer: CoordNames.Layer, look: string?, beams: { number }?, afterBuild: boolean?): LayerPlan
	return {
		layer = layer,
		role = ROLE.Hold,
		look = look,
		beams = beams,
		afterBuild = afterBuild,
		levels = { base = 1 },
		colours = { base = LaserNames.Colour.Hero },
	}
end

-- one pattern at venue with these plans as its one stage, or its one REDUCE MOTION stage
local function planted(venue: string, plans: { LayerPlan }, reduced: boolean): { CoordTypes.Pattern }
	local stage: CoordTypes.Stage = { start = { share = 0, beats = 0 }, lead = { LAYER.Lasers }, plans = plans }
	local venuePlan: CoordTypes.VenuePlan = {
		stages = if reduced then {} else { stage },
		reduced = if reduced then { stage } else {},
	}
	return {
		{
			name = PLANTED,
			entries = { { section = LaserNames.Phase.Main, venues = { [venue] = venuePlan } } },
			landing = { base = 0, hot = 0 },
		},
	}
end

-- the lasers two figures share on the layout
local function shared(layout: Layout, a: Shape, b: Shape): number
	local n = 0
	for _, i in layout.order do
		local inA = LaserCoordFigures.perLaser(a, layout, i) > 0
		local inB = LaserCoordFigures.perLaser(b, layout, i) > 0
		n += if inA and inB then 1 else 0
	end
	return n
end

for _, case in Shapes.sampled(Shapes.cases(Kit, Plan, function() end)) do
	local isStadium = string.sub(case.name, 1, #STADIUM) == STADIUM
	local venue = if isStadium then Kit.ShowVenues.hanmadang.Id else Kit.ShowVenues.eclipse.Id
	local layout = case.build()

	local found = LaserCoordOverlap.find(venue, PATTERNS, layout)
	local details: { string } = {}
	for _, o in found do
		table.insert(details, LaserCoordOverlap.detail(o))
	end
	check(
		#found == 0,
		`{case.name}: the committed patterns put no laser in two figures at once ({table.concat(details, "; ")})`
	)

	-- two figures that share lasers on this venue: the stadium's iris holds the outer ring as its hoop does; ECLIPSE's
	-- iris holds every laser the runway sheet does
	local a: Shape = if isStadium then SHAPE.HoopOuter else SHAPE.RunwaySheet
	local b: Shape = if isStadium then SHAPE.StadiumIris else SHAPE.EclipseIris
	local want = shared(layout, a, b)
	check(want > 0, `{case.name}: the planted pair {a} and {b} share lasers ({want})`)
	for _, reduced in { false, true } do
		local hits = LaserCoordOverlap.find(
			venue,
			planted(venue, { plan(LAYER.Lasers, a), plan(LAYER.Lasers, b) }, reduced),
			layout
		)
		local o = hits[1]
		check(
			#hits == 1
				and o.shared == want
				and o.reduced == reduced
				and o.stage == 1
				and o.shapes[1] == a
				and o.shapes[2] == b,
			`{case.name}: two figures sharing lasers in one {if reduced then "REDUCE MOTION " else ""}stage are found ({#hits}, {if o
					~= nil
				then o.shared
				else 0} of {want})`
		)
		if o ~= nil then
			local first = nil
			for _, i in layout.order do
				if LaserCoordFigures.perLaser(a, layout, i) > 0 and LaserCoordFigures.perLaser(b, layout, i) > 0 then
					first = layout.emitters[i].id
					break
				end
			end
			check(o.laser == first, `{case.name}: the overlap names the first shared laser ({o.laser})`)
			check(
				string.find(LaserCoordOverlap.detail(o), PLANTED, 1, true) ~= nil,
				`{case.name}: the detail names the pattern ({LaserCoordOverlap.detail(o)})`
			)
		end
	end
	local apart = LaserCoordOverlap.find(
		venue,
		planted(venue, { plan(LAYER.Lasers, a, nil, true), plan(LAYER.Lasers, b, nil, false) }, false),
		layout
	)
	check(#apart == 0, `{case.name}: figures that never play together (afterBuild true and false) pass`)
	local halves = LaserCoordOverlap.find(
		venue,
		planted(venue, { plan(LAYER.Lasers, a, { 1 }), plan(LAYER.Lasers, a, { 2 }) }, false),
		layout
	)
	check(#halves == 0, `{case.name}: two plans of one figure (its beams split) pass`)
	-- every beam under the first beam alone: different beams that share every laser holding the figure, whatever its beam count
	local low = plan(LAYER.Lasers, a, nil)
	low.levels = { base = OFFBEAT }
	local clash = LaserCoordOverlap.find(venue, planted(venue, { plan(LAYER.Lasers, a, { 1 }), low }, false), layout)
	check(
		#clash == 1 and clash[1].sameFigure and string.find(LaserCoordOverlap.detail(clash[1]), a, 1, true) ~= nil,
		`{case.name}: two plans of one figure lit at once at different levels are found ({#clash})`
	)
	local function fired(beams: { number }?, level: number, offset: number): LayerPlan
		local p = plan(LAYER.Lasers, a, beams)
		p.role = ROLE.Lead
		p.rule = { kind = CoordNames.Rule.Unison }
		p.grid = { stepBeats = EIGHTH, lapBeats = 1, offsetBeats = offset }
		p.levels = { base = 0, hot = level }
		return p
	end
	local turns = LaserCoordOverlap.find(
		venue,
		planted(venue, { fired({ 1 }, 1, 0), fired(nil, OFFBEAT, EIGHTH) }, false),
		layout
	)
	check(#turns == 0, `{case.name}: one figure's plans on grids that never fire together pass ({#turns})`)
	local onTop =
		LaserCoordOverlap.find(venue, planted(venue, { fired({ 1 }, 1, 0), fired(nil, OFFBEAT, 0) }, false), layout)
	check(#onTop == 1, `{case.name}: one figure's plans on grids that fire together are found ({#onTop})`)
	local other =
		LaserCoordOverlap.find(venue, planted(venue, { plan(LAYER.Lasers, a), plan(LAYER.Heads, b) }, false), layout)
	check(#other == 0, `{case.name}: a plan on another layer is not a laser figure`)
end

check(LaserCoordOverlap.Reason ~= "", "the warning has its text")

print(string.format("laser_coord_overlap: %d passed, %d failed", passed, failed))
if failed > 0 then
	error("laser_coord_overlap: " .. failed .. " test(s) failed")
end
