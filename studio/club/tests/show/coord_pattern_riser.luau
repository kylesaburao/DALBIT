--!strict
-- Offline tests for the RISER pattern's data (brief 85 item 13, studio/club/client/Show/Coord/Patterns/Riser.luau; spec:
-- docs/detail-notes/85-coordinated-firing/riser/README.md): PatternSlot accepts it, it has no variants, its four stages
-- sit on quarters of the build with the black beat on its last beat, the strobe ladder (simulated through PhaseRule on
-- the plans' grids) fires the README's rule at each stage and never above the flash cap, the iris closes in twelve equal
-- steps over the first three stages and holds closed, the heads glide the same way in every stage and stay aimed through
-- the black beat, levels and colours step by stage, and the REDUCE MOTION form has no strobe, no flash, no white and
-- rises evenly from 0.4 to 0.8. Each check names the failure it catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_pattern_riser.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit from them. It prints one line per check and ends with the totals; it exits with an error when a check fails.
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordPatternSites = require("./CoordPatternSites")
local CoordTypes = require("../../client/Show/Coord/CoordTypes")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local PatternValues = require("../../client/Show/Coord/Patterns/PatternValues")
local PatternChecks = require("./PatternChecks")
local PatternSlot = require("../../client/Show/Coord/PatternSlot")
local PhaseRule = require("../../client/Show/Coord/PhaseRule")
local Riser = require("../../client/Show/Coord/Patterns/Riser")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

type LayerPlan = CoordTypes.LayerPlan
type Stage = CoordTypes.Stage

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

local LAYER = CoordNames.Layer
local ROLE = CoordNames.Role
local COLOUR = LaserNames.Colour
local LOOK = CoordNames.LaserLook
local ECLIPSE = Kit.ShowVenues.eclipse.Id
local STADIUM = Kit.ShowVenues.hanmadang.Id
local STEP = Kit.ShowCoord.Grid.StepBeats
local BAR = Kit.ClubLife.BarBeats
-- the README's levels by stage, and the pars, washes and LED's
local STAGE_LEVELS = { 0.4, 0.6, 0.8, 1 }
local LAMP_LEVELS = { 0.3, 0.5, 0.7, 1 }
local REDUCED_FROM, REDUCED_TO = 0.4, 0.8
-- the README: the build's four stages, the iris closing over the first three
local STAGES, CLOSING = 4, 3

local pattern = Riser.build(PatternValues.fromKit(Kit))
local entry = pattern.entries[1]
local eclipse = entry.venues[ECLIPSE]
local stadium = entry.venues[STADIUM]

local function plansOn(stage: Stage, layer: string): { LayerPlan }
	local out: { LayerPlan } = {}
	for _, plan in stage.plans do
		if plan.layer == layer then
			table.insert(out, plan)
		end
	end
	return out
end

-- when a plan's group fires in the one beat of the run from fromBeat, at sixteenth resolution, the group's place from its rank
-- step (what the resolver reads): the step it fires on within its lap
local function firesIn(plan: LayerPlan, groupIndex: number, fromBeat: number): { number }
	local grid = plan.grid :: CoordTypes.Grid
	local steps = math.floor(grid.lapBeats / grid.stepBeats + 0.5)
	local place = 0
	if plan.rankSteps ~= nil then
		place = (plan.rankSteps[groupIndex] or 0) / steps
	elseif plan.rule ~= nil and plan.rule.kind == CoordNames.Rule.OddEven then
		place = PhaseRule.place(plan.rule, groupIndex - 1, 2, 1)
	elseif plan.rule ~= nil and plan.rule.kind == CoordNames.Rule.Chase then
		place = PhaseRule.place(plan.rule, groupIndex - 1, 8, 1)
	end
	local out: { number } = {}
	local previously = false
	for k = 0, 1 / STEP - 1 do
		local beat = fromBeat + k * STEP
		local fires = PhaseRule.step(grid, place, beat)
		if fires and not previously then
			table.insert(out, beat - fromBeat)
		end
		previously = fires and (grid.fireBeats or grid.stepBeats) > STEP
	end
	return out
end

local function sixteenths(times: { number }): string
	local out: { string } = {}
	for _, t in times do
		table.insert(out, tostring(math.floor(t / STEP + 0.5)))
	end
	return table.concat(out, ",")
end

-- the pattern ------------------------------------------------------------------------------------------------------

check(
	PatternSlot.check(pattern, Kit.ShowCoord.Grid.ReduceFadeBeats).ok,
	"PatternSlot accepts RISER (catches a name, group, grid or level out of range)"
)
check(
	pattern.variants == nil
		and PatternSlot.variant(pattern, 0) == nil
		and PatternSlot.variant(pattern, 1) == nil
		and PatternSlot.variant(pattern, 2) == nil,
	"RISER has no variants: no track's pick returns one"
)
check(entry.section == CoordNames.Section.Build and entry.parity == nil, "RISER plays every build")
check(
	pattern.landing.base == Kit.ShowCoord.Landing.Brightness
		and pattern.landing.hot == Kit.ShowCoord.Landing.BrightnessMax,
	"landing light default: Kit's range, 6 rising to 10"
)

for _, pair in { { ECLIPSE, eclipse, LAYER.Strobes }, { STADIUM, stadium, LAYER.LedBars } } do
	local venue, plan, strobeLayer = pair[1] :: string, pair[2] :: CoordTypes.VenuePlan, pair[3] :: string
	local stages = plan.stages
	local ok = #stages == STAGES + 1
	for k = 1, STAGES do
		ok = ok and stages[k].start.share == (k - 1) / STAGES and stages[k].start.beats == 0
	end
	local black = stages[STAGES + 1]
	check(
		ok and black.start.share == 1 and black.start.beats == -1,
		`{venue}: four equal stages, then the black beat on the build's last beat (catches a build cut unevenly or a long black)`
	)
	local dark = true
	for _, p in black.plans do
		dark = dark and (p.role == ROLE.Dark)
	end
	check(dark, `{venue}: on the black beat every plan is dark, the heads' aim aside`)
	local aimKept = false
	for _, p in plansOn(black, LAYER.Heads) do
		aimKept = p.heads ~= nil and p.heads.looks[2] == CoordNames.HeadLook.Meet and p.levels.base == 0
	end
	check(aimKept, `{venue}: the heads stay aimed at the meeting point through the black beat, unlit`)

	-- the strobes' levels and colours, and the iris's colour, by stage
	local levels = true
	local colours = true
	for k = 1, STAGES do
		for _, p in plansOn(stages[k], strobeLayer) do
			levels = levels and p.levels.hot == STAGE_LEVELS[k] and p.colours.base == COLOUR.White
		end
		for _, p in plansOn(stages[k], LAYER.Lasers) do
			levels = levels and p.levels.base == STAGE_LEVELS[k]
			colours = colours and p.colours.base == (if k <= 2 then COLOUR.Hero else COLOUR.Accent)
		end
		for _, p in plansOn(stages[k], LAYER.Wash) do
			levels = levels and p.levels.base == LAMP_LEVELS[k] and p.colours.base == COLOUR.Accent
		end
	end
	check(levels, `{venue}: strobes 0.4, 0.6, 0.8, 1.0 and pars or washes 0.3, 0.5, 0.7, 1.0 by stage`)
	check(colours, `{venue}: the lasers are in the first colour for stages 1 and 2 and the second for 3 and 4`)

	-- the iris: twelve equal steps over the first three stages, closed after
	local irisOk = true
	for k = 1, STAGES do
		for _, p in plansOn(stages[k], LAYER.Lasers) do
			local steps = p.lookSteps :: { number }
			if k <= CLOSING then
				irisOk = irisOk
					and #steps == CLOSING * BAR
					and steps[1] == 1
					and math.abs(steps[2] - (1 - 1 / #steps)) < 1e-9
					and steps[#steps] > 0
					and p.lookSpan ~= nil
					and p.lookSpan.share == CLOSING / STAGES
					and p.start ~= nil
					and p.start.share == 0
					and p.start.beats == 0
			else
				irisOk = irisOk and #steps == 1 and steps[1] == 0
			end
		end
	end
	check(
		irisOk,
		`{venue}: the iris closes in twelve equal steps over stages 1 to 3 (counted from the build's start) and is closed in stage 4`
	)

	-- the heads glide: the same move in every closing stage and the hold
	local glide = true
	for k = 1, STAGES do
		for _, p in plansOn(stages[k], LAYER.Heads) do
			local move = (p.heads :: CoordTypes.HeadPlan).move
			glide = glide
				and move.kind == CoordNames.Move.Glide
				and move.window.share == CLOSING / STAGES
				and move.land ~= nil
				and move.land.share == CLOSING / STAGES
				and p.heads ~= nil
				and p.heads.looks[2] == CoordNames.HeadLook.Meet
				and p.levels.base == STAGE_LEVELS[k]
		end
	end
	check(
		glide,
		`{venue}: the heads glide to the meeting point over the first three stages and hold it, level by stage`
	)

	-- the landing light rises by stage, as a share of the brightest
	local landing: { number } = {}
	for k = 1, STAGES do
		for _, p in plansOn(stages[k], LAYER.Landing) do
			table.insert(landing, p.levels.base)
		end
	end
	check(
		#landing == STAGES
			and landing[1] == Kit.ShowCoord.Landing.Brightness / Kit.ShowCoord.Landing.BrightnessMax
			and landing[STAGES] == 1
			and landing[2] > landing[1]
			and landing[3] > landing[2]
			and landing[STAGES] > landing[3],
		`{venue}: the landing light rises from 6 to 10 by stage`
	)
end

-- the strobe ladder, beat by beat -------------------------------------------------------------------------------------
do
	local function ladder(stage: Stage, layer: string, groupCount: number): { string }
		local out: { string } = {}
		for _, p in plansOn(stage, layer) do
			for i = 1, #(p.groups or { 0 }) do
				table.insert(out, `{p.order}:{(p.groups or { 0 })[i]}@{sixteenths(firesIn(p, i, 0))}`)
			end
		end
		table.sort(out)
		return out
	end
	local function joined(stage: Stage, layer: string): string
		return table.concat(ladder(stage, layer, 0), " ")
	end
	local s = eclipse.stages
	check(
		joined(s[1], LAYER.Strobes)
			== "ring_sites:1@0 ring_sites:2@0 ring_sites:3@0 ring_sites:4@0 ring_sites:5@0 ring_sites:6@0",
		"ECLIPSE stage 1: all six strobes on every quarter note"
	)
	check(
		joined(s[2], LAYER.Strobes)
			== "ring_sites:1@0 ring_sites:2@0 ring_sites:3@0 ring_sites:4@0 ring_sites:5@2 ring_sites:6@2",
		"ECLIPSE stage 2: the four outer on the beat, the two inner on the off-beat"
	)
	check(
		joined(s[3], LAYER.Strobes)
			== "ring_sites:1@0 ring_sites:2@1 ring_sites:3@2 ring_sites:4@3 ring_sites:5@0 ring_sites:6@2",
		"ECLIPSE stage 3: the outer four chase a sixteenth apart, once a beat; the inner two alternate on the eighths"
	)
	check(
		joined(s[4], LAYER.Strobes)
			== "ring_sites:1@0,1,2,3 ring_sites:2@0,1,2,3 ring_sites:3@0,1,2,3 ring_sites:4@0,1,2,3 ring_sites:5@0,1,2,3 ring_sites:6@0,1,2,3",
		"ECLIPSE stage 4: all six on every sixteenth note"
	)
	local bars = stadium.stages
	local function barFires(stage: Stage, block: number): string
		local p = plansOn(stage, LAYER.LedBars)[1]
		return sixteenths(firesIn(p, block, 0))
	end
	check(
		barFires(bars[1], 1) == "0" and barFires(bars[1], 8) == "0",
		"stadium stage 1: all blocks on every quarter note"
	)
	check(
		barFires(bars[2], 1) == "0"
			and barFires(bars[2], 3) == "0"
			and barFires(bars[2], 2) == "2"
			and barFires(bars[2], 8) == "2",
		"stadium stage 2: odd blocks on the beat, even blocks on the off-beat"
	)
	local chase = true
	for block = 1, 8 do
		-- a lap of two beats: block k fires on sixteenth k - 1 of the lap, so in the first beat blocks 1 to 4 and in the next 5 to 8
		local first = barFires(bars[3], block)
		chase = chase and (if block <= 4 then first == tostring(block - 1) else first == "")
	end
	check(chase, "stadium stage 3: a chase round the eight blocks a sixteenth a block, each block twice a bar")
	check(
		barFires(bars[4], 1) == "0,1,2,3" and barFires(bars[4], 7) == "0,1,2,3",
		"stadium stage 4: all blocks on every sixteenth"
	)
	check(
		Kit.Detail.FLASH_CAP_RATE * 60 * STEP == 300,
		"the sixteenth-note stages reach the flash cap only at 300 bpm (the README's limit statement from Kit's cap and step)"
	)
end

-- LED, strips and the lamps ----------------------------------------------------------------------------------------------
do
	local strips = Riser.Groups.StripsByStage
	local ok = true
	for k = 1, STAGES do
		local lit = plansOn(stadium.stages[k], LAYER.Led)[1].groups
		ok = ok and lit == strips[k] and (k == 1 or #strips[k] > #strips[k - 1])
	end
	check(
		ok and strips[1][1] == 5 and #strips[4] == 5,
		"stadium LED strip rings fill from the outside in: r 146, r 122, r 98 and r 68, r 53"
	)
	local dj = false
	for _, p in plansOn(eclipse.stages[1], LAYER.Led) do
		dj = dj or (p.groups ~= nil and p.groups[1] == Riser.Groups.LedDepth.Dj and p.levels.base == 1)
	end
	local corona = true
	for k = 1, STAGES - 1 do
		for _, p in plansOn(eclipse.stages[k], LAYER.Led) do
			local groups: { number } = p.groups or {}
			for _, g in groups do
				corona = corona and g ~= Riser.Groups.LedDepth.Corona
			end
		end
	end
	check(dj and corona, "ECLIPSE LED: the DJ light is full from stage 1, the corona joins in stage 4 only")
end

-- REDUCE MOTION ------------------------------------------------------------------------------------------------------
for _, pair in { { ECLIPSE, eclipse, LAYER.Strobes }, { STADIUM, stadium, LAYER.LedBars } } do
	local venue, plan, strobeLayer = pair[1] :: string, pair[2] :: CoordTypes.VenuePlan, pair[3] :: string
	local clean = #plan.reduced == 1
	local rises = true
	for _, stage in plan.reduced do
		for _, p in stage.plans do
			clean = clean
				and p.grid == nil
				and p.colours.base ~= COLOUR.White
				and (p.heads == nil or p.heads.move.kind == CoordNames.Move.Snap)
			if p.layer == strobeLayer then
				clean = clean and p.role == ROLE.Dark
			else
				rises = rises
					and p.levels.base == REDUCED_FROM
					and p.levels.hot == REDUCED_TO
					and p.levels.rampOver ~= nil
					and p.levels.rampOver.share == 1
					and p.colours.base == COLOUR.Hero
			end
		end
	end
	check(clean, `{venue}: REDUCE MOTION has no strobe, no flash, no white, no glide and no black beat`)
	check(rises, `{venue}: REDUCE MOTION's levels rise evenly from 0.4 to 0.8 across the build, in the first colour`)
	local half = false
	for _, p in plansOn(plan.reduced[1], LAYER.Lasers) do
		half = p.lookSteps ~= nil and #p.lookSteps == 1 and p.lookSteps[1] == 1 / 2
	end
	check(half, `{venue}: REDUCE MOTION holds the iris half closed`)
end
check(
	eclipse.reduced[1].plans[1].look == LOOK.EclipseIris and stadium.reduced[1].plans[1].look == LOOK.StadiumIris,
	"each venue's iris draws its own figure"
)

-- every stage's lit beams stay within each venue's beam cap (LaserCoordFigures' counts on the built layouts)
do
	local flaws, most =
		PatternChecks.capFlaws(pattern, CoordPatternSites.venues(Kit, Plan), Kit, PatternValues.fromKit(Kit))
	check(
		#flaws == 0 and most > 0,
		"every stage's lit beams stay within the venue's beam cap (the most lit: "
			.. most
			.. ") "
			.. table.concat(flaws, "; ")
	)
end

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("coord_pattern_riser: " .. failed .. " failed")
end
