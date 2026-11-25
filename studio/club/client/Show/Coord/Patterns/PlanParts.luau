--!strict
-- PlanParts: the small builders every pattern's data is written with (brief 85 item 13): a steady or fired layer plan,
-- a dark one, a look, rank steps and a start on a plan, a heads plan carrying the look sequence, a stage. Each returns a
-- fresh table the caller may still set a field on before it hands the pattern over.
-- API:
--   PlanParts.at(beats) -> At            a point `beats` into the section
--   PlanParts.steady(layer, role, order, groups, level, colour) -> LayerPlan
--     a plan that holds one level and colour on its fixtures (groups nil: every group), the unison rule
--   PlanParts.fired(layer, role, order, groups, grid, hot, colour) -> LayerPlan
--     a plan that is dark between fires and fires `hot` on its grid
--   PlanParts.dark(layer) -> LayerPlan     every fixture of the layer off
--   PlanParts.withLook(plan, look, beams) -> LayerPlan
--   PlanParts.rankSteps(plan, steps) -> LayerPlan
--   PlanParts.startsAt(plan, beats) -> LayerPlan
--   PlanParts.aim(order, level, colour, looks, holdBars, move) -> LayerPlan
--     a heads plan at a held level and colour carrying the look sequence and its move
--   PlanParts.snap() -> HeadMove           no travel: the look holds
--   PlanParts.stage(start, lead, plans) -> Stage
--   PlanParts.append(into, plans)
-- Pure: no Roblox API, no Kit. Test: studio/club/tests/show/coord_pattern_burst.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.Patterns.PlanParts. Mirror of studio/club/client/Show/Coord/Patterns/PlanParts.luau.
local CoordNames = require("../CoordNames")
local CoordTypes = require("../CoordTypes")
local LaserNames = require("../../Laser/LaserNames")

type LayerPlan = CoordTypes.LayerPlan
type At = CoordTypes.At
type Grid = CoordTypes.Grid
type Colour = LaserNames.Colour

local LAYER = CoordNames.Layer
local ROLE = CoordNames.Role
local ORDER = CoordNames.Order
local RULE = CoordNames.Rule
local MOVE = CoordNames.Move

local PlanParts = {}

function PlanParts.at(beats: number): At
	return { share = 0, beats = beats }
end

function PlanParts.steady(
	layer: string,
	role: CoordNames.Role,
	order: string,
	groups: { number }?,
	level: number,
	colour: Colour
): LayerPlan
	return {
		layer = layer,
		role = role,
		order = order,
		groups = groups,
		rule = { kind = RULE.Unison },
		levels = { base = level },
		colours = { base = colour },
	}
end

function PlanParts.fired(
	layer: string,
	role: CoordNames.Role,
	order: string,
	groups: { number }?,
	grid: Grid,
	hot: number,
	colour: Colour
): LayerPlan
	return {
		layer = layer,
		role = role,
		order = order,
		groups = groups,
		rule = { kind = RULE.Unison },
		grid = grid,
		levels = { base = 0, hot = hot },
		colours = { base = colour },
	}
end

function PlanParts.dark(layer: string): LayerPlan
	return PlanParts.steady(layer, ROLE.Dark, ORDER.All, nil, 0, LaserNames.Colour.Hero)
end

function PlanParts.withLook(plan: LayerPlan, look: string, beams: { number }?): LayerPlan
	plan.look = look
	plan.beams = beams
	return plan
end

function PlanParts.rankSteps(plan: LayerPlan, steps: { number }): LayerPlan
	plan.rankSteps = steps
	return plan
end

function PlanParts.startsAt(plan: LayerPlan, beats: number): LayerPlan
	plan.start = PlanParts.at(beats)
	return plan
end

function PlanParts.snap(): CoordTypes.HeadMove
	return { kind = MOVE.Snap, window = PlanParts.at(0) }
end

function PlanParts.aim(
	order: string,
	level: number,
	colour: Colour,
	looks: { string },
	holdBars: number,
	move: CoordTypes.HeadMove
): LayerPlan
	local plan = PlanParts.steady(LAYER.Heads, ROLE.Support, order, nil, level, colour)
	plan.heads = { looks = looks, holdBars = holdBars, move = move }
	return plan
end

function PlanParts.stage(start: At, lead: { string }, plans: { LayerPlan }): CoordTypes.Stage
	return { start = start, lead = lead, plans = plans }
end

function PlanParts.append(into: { LayerPlan }, plans: { LayerPlan })
	for _, plan in plans do
		table.insert(into, plan)
	end
end

return table.freeze(PlanParts)
