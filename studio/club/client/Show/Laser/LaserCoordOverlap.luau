--!strict
-- LaserCoordOverlap: the bind-time check that no laser lies in two laser figures that play at once (brief 85 round 2,
-- docs/detail-notes/85-coordinated-firing/renderer-contract.md, the Lasers row's membership: two figures playing at
-- once on one laser is a data error). A laser draws one look a frame (LaserFrame: the look lookOf names when its figure
-- holds the laser, else the first that does), so a second figure holding it never draws there.
-- Plays at once: two Lasers-layer plans with looks in one stage of a venue's plan (its stages and its REDUCE MOTION
-- stages), whatever their own start and stop, unless their afterBuild flags differ (one plays after a build and the other
-- doesn't). Two plans of one figure (the same shape, BURST's halves by beams) are one figure: lit at once on a laser they
-- draw the union of their beams at one level and colour (CoordResolve's union look), so two such plans whose beams
-- differ are also found when they can be lit at once at different hot levels or colours (one would show at the other's).
-- Lit at once: a plan with no grid is lit throughout; two unison grids (no halves, skips, latch, step table, rankSteps
-- or own start) are sampled over a common span of their laps; any other pair counts as lit at once. Holds: the figure
-- lights a beam of the laser that the plan's beams list names (LaserDraw.inFigure).
-- API:
--   LaserCoordOverlap.Reason                       the warning's text; the caller warns it once per Overlap with the
--                                                  detail
--   LaserCoordOverlap.find(venue, patterns, layout) -> { Overlap }
--     every laser in two figures that play at once, on the venue (a Kit.ShowVenues entry's Id) with the venue's laser
--     layout (LaserField's, the engine's rig.layout): one Overlap per pattern, stage and pair of figures, naming the
--     first laser in the layout's order they share and how many they share
--   LaserCoordOverlap.detail(o) -> string          the Overlap as the warning's detail
-- Types: Overlap { pattern, reduced (a REDUCE MOTION stage), stage (1-based), shapes (the two figures, in plan order),
--   laser (the first shared laser's id), shared (the lasers both hold), sameFigure (one figure's plans at two levels or
--   colours) }.
-- Pure: no Roblox API, no Kit. Allocation: the result. State: none. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserCoordOverlap. Mirror of
-- studio/club/client/Show/Laser/LaserCoordOverlap.luau. Test: studio/club/tests/show/laser_coord_overlap.luau.
local CoordNames = require("../Coord/CoordNames")
local CoordTypes = require("../Coord/CoordTypes")
local PhaseRule = require("../Coord/PhaseRule")
local LaserDraw = require("./LaserDraw")
local LaserField = require("./LaserField")

type LayerPlan = CoordTypes.LayerPlan
type Layout = LaserField.Layout

export type Overlap = {
	pattern: string,
	reduced: boolean,
	stage: number,
	shapes: { string },
	laser: string,
	shared: number,
	sameFigure: boolean,
}

local LASERS = CoordNames.Layer.Lasers
local DETAIL = "%s, %s %d: %s and %s share %d lasers (first %s)"
local DETAIL_SAME = "%s, %s %d: two plans of %s lit at once at different levels or colours share %d lasers (first %s)"
local UNISON = CoordNames.Rule.Unison
-- the sampling: this many samples per step of the finer grid, each at its interval's middle, at most this many in all
local SAMPLES_PER_STEP = 4
local SAMPLES_MAX = 4096
local MIDDLE = 1 / 2
local FULL = "stage"
local REDUCED = "REDUCE MOTION stage"

local LaserCoordOverlap = {}

LaserCoordOverlap.Reason =
	"laser plans that play at once conflict on one laser: two figures (only one draws) or one figure at two levels or colours (one shows)"

-- whether two plans of one stage can play at once (the header)
local function together(a: LayerPlan, b: LayerPlan): boolean
	return a.afterBuild == nil or b.afterBuild == nil or a.afterBuild == b.afterBuild
end

-- whether a plan's fires are a plain unison grid the sampler can follow (the header)
local function plainGrid(plan: LayerPlan): CoordTypes.Grid?
	local grid, rule = plan.grid, plan.rule
	if grid == nil or plan.start ~= nil or plan.rankSteps ~= nil or plan.levels.steps ~= nil then
		return nil
	elseif rule ~= nil and (rule.kind ~= UNISON or rule.halves ~= nil or rule.bounce == true) then
		return nil
	elseif grid.skipEvery ~= nil or grid.latch == true then
		return nil
	end
	return grid
end

-- whether two plans can be lit at the same time (the header)
local function litTogether(a: LayerPlan, b: LayerPlan): boolean
	if a.grid == nil or b.grid == nil then
		return true
	end
	local ga, gb = plainGrid(a), plainGrid(b)
	if ga == nil or gb == nil then
		return true
	end
	local fine = math.min(ga.stepBeats, gb.stepBeats) / SAMPLES_PER_STEP
	-- the offsets, then two common multiples of the laps (each a whole number of samples)
	local span = (ga.offsetBeats or 0) + (gb.offsetBeats or 0) + 2 * ga.lapBeats * gb.lapBeats / fine
	local n = math.min(SAMPLES_MAX, math.ceil(span / fine))
	for j = 0, n - 1 do
		local t = (j + MIDDLE) * fine
		if PhaseRule.step(ga, 0, t) and PhaseRule.step(gb, 0, t) then
			return true
		end
	end
	return false
end

-- whether two lists of beams (nil: every beam) name the same beams
local function sameBeams(a: { number }?, b: { number }?): boolean
	if a == nil or b == nil then
		return a == b
	elseif #a ~= #b then
		return false
	end
	for _, k in a do
		if table.find(b, k) == nil then
			return false
		end
	end
	return true
end

-- whether two plans of one figure with different beams can show at once at different hot levels or colours (the header)
local function levelsClash(a: LayerPlan, b: LayerPlan): boolean
	local hotA = a.levels.hot or a.levels.base
	local hotB = b.levels.hot or b.levels.base
	if sameBeams(a.beams, b.beams) or hotA <= 0 or hotB <= 0 then
		return false
	end
	local differ = hotA ~= hotB or a.colours.base ~= b.colours.base or a.colours.hot ~= nil or b.colours.hot ~= nil
	return differ and litTogether(a, b)
end

-- the lasers both plans' figures hold: how many, and the first in the layout's order
local function sharedOf(layout: Layout, a: LayerPlan, b: LayerPlan): (number, string?)
	local n, first = 0, nil
	local sa, sb = a.look :: string, b.look :: string
	for _, i in layout.order do
		if LaserDraw.inFigure(sa, layout, i, a.beams) and LaserDraw.inFigure(sb, layout, i, b.beams) then
			n += 1
			first = first or layout.emitters[i].id
		end
	end
	return n, first
end

local function stageOverlaps(
	out: { Overlap },
	layout: Layout,
	pattern: string,
	reduced: boolean,
	k: number,
	stage: CoordTypes.Stage
)
	local plans: { LayerPlan } = {}
	for _, plan in stage.plans do
		if plan.layer == LASERS and plan.look ~= nil then
			table.insert(plans, plan)
		end
	end
	for x = 1, #plans do
		for y = x + 1, #plans do
			local a, b = plans[x], plans[y]
			local sameFigure = a.look == b.look
			if together(a, b) and (not sameFigure or levelsClash(a, b)) then
				local n, first = sharedOf(layout, a, b)
				if n > 0 and first ~= nil then
					local overlap: Overlap = {
						pattern = pattern,
						reduced = reduced,
						stage = k,
						shapes = { a.look :: string, b.look :: string },
						laser = first,
						shared = n,
						sameFigure = sameFigure,
					}
					table.insert(out, overlap)
				end
			end
		end
	end
end

function LaserCoordOverlap.find(venue: string, patterns: { CoordTypes.Pattern }, layout: Layout): { Overlap }
	local out: { Overlap } = {}
	for _, pattern in patterns do
		for _, entry in pattern.entries do
			local plan = entry.venues[venue]
			if plan ~= nil then
				for k, stage in plan.stages do
					stageOverlaps(out, layout, pattern.name, false, k, stage)
				end
				for k, stage in plan.reduced do
					stageOverlaps(out, layout, pattern.name, true, k, stage)
				end
			end
		end
	end
	return out
end

function LaserCoordOverlap.detail(o: Overlap): string
	local stage = if o.reduced then REDUCED else FULL
	if o.sameFigure then
		return string.format(DETAIL_SAME, o.pattern, stage, o.stage, o.shapes[1], o.shared, o.laser)
	end
	return string.format(DETAIL, o.pattern, stage, o.stage, o.shapes[1], o.shapes[2], o.shared, o.laser)
end

return table.freeze(LaserCoordOverlap)
