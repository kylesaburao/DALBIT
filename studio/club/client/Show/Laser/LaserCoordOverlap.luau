--!strict
-- LaserCoordOverlap: the bind-time check that no laser lies in two laser figures that play at once (brief 85 round 2,
-- docs/detail-notes/85-coordinated-firing/renderer-contract.md, the Lasers row's membership: two figures playing at
-- once on one laser is a data error). A laser draws one look a frame (LaserFrame: the look lookOf names when its figure
-- holds the laser, else the first that does), so a second figure holding it never draws there.
-- Plays at once: two Lasers-layer plans with looks in one stage of a venue's plan (its stages and its REDUCE MOTION
-- stages), whatever their own start and stop, unless their afterBuild flags differ (one plays after a build and the other
-- doesn't). Two plans of one figure (the same shape, BURST's halves by beams) are one figure. Holds: the figure lights a
-- beam of the laser that the plan's beams list names (LaserDraw.inFigure).
-- API:
--   LaserCoordOverlap.Reason                       the warning's text; the caller warns it once per Overlap with the
--                                                  detail
--   LaserCoordOverlap.find(venue, patterns, layout) -> { Overlap }
--     every laser in two figures that play at once, on the venue (a Kit.ShowVenues entry's Id) with the venue's laser
--     layout (LaserField's, the engine's rig.layout): one Overlap per pattern, stage and pair of figures, naming the
--     first laser in the layout's order they share and how many they share
--   LaserCoordOverlap.detail(o) -> string          the Overlap as the warning's detail
-- Types: Overlap { pattern, reduced (a REDUCE MOTION stage), stage (1-based), shapes (the two figures, in plan order),
--   laser (the first shared laser's id), shared (the lasers both hold) }.
-- Pure: no Roblox API, no Kit. Allocation: the result. State: none. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserCoordOverlap. Mirror of
-- studio/club/client/Show/Laser/LaserCoordOverlap.luau. Test: studio/club/tests/show/laser_coord_overlap.luau.
local CoordNames = require("../Coord/CoordNames")
local CoordTypes = require("../Coord/CoordTypes")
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
}

local LASERS = CoordNames.Layer.Lasers
local DETAIL = "%s, %s %d: %s and %s share %d lasers (first %s)"
local FULL = "stage"
local REDUCED = "REDUCE MOTION stage"

local LaserCoordOverlap = {}

LaserCoordOverlap.Reason = "two laser figures that play at once hold one laser; only one of them draws there"

-- whether two plans of one stage can play at once (the header)
local function together(a: LayerPlan, b: LayerPlan): boolean
	return a.afterBuild == nil or b.afterBuild == nil or a.afterBuild == b.afterBuild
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
			if a.look ~= b.look and together(a, b) then
				local n, first = sharedOf(layout, a, b)
				if n > 0 and first ~= nil then
					table.insert(out, {
						pattern = pattern,
						reduced = reduced,
						stage = k,
						shapes = { a.look :: string, b.look :: string },
						laser = first,
						shared = n,
					})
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
	return string.format(
		DETAIL,
		o.pattern,
		if o.reduced then REDUCED else FULL,
		o.stage,
		o.shapes[1],
		o.shapes[2],
		o.shared,
		o.laser
	)
end

return table.freeze(LaserCoordOverlap)
