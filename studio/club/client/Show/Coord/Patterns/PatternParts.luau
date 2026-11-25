--!strict
-- PatternParts: the small builders every pattern's data is written with (brief 85 item 13), so a pattern states only what
-- differs. Each returns a fresh table the caller may still set a field on before it hands the pattern over.
-- API:
--   PatternParts.AT_START                      the start of a section
--   PatternParts.SweepBeats                    the heads' sweep between two looks, in beats (brief 85 item 17): Eclipse 1, Stadium 2
--   PatternParts.at(beats) -> At               a point `beats` into the section
--   PatternParts.stage(lead, plans) -> Stage   a stage from the section's start
--   PatternParts.stageAt(start, lead, plans) -> Stage
--   PatternParts.append(into, plans)
--   PatternParts.steady(layer, role, order, groups, level, colour) -> LayerPlan
--     a plan that holds one level and colour on its fixtures (groups nil: every group), the unison rule
--   PatternParts.fired(layer, role, order, groups, grid, hot, colour) -> LayerPlan
--     a plan that is dark between fires and fires `hot` on its grid
--   PatternParts.dark(layer) -> LayerPlan      every fixture of the layer off (no order or rule: it addresses them all)
--   PatternParts.hold(layer, level, look?) -> LayerPlan
--     a layer holding still at level in the hero colour (the heads keep their own aims: no look)
--   PatternParts.withLook(plan, look, beams) -> LayerPlan
--   PatternParts.rankSteps(plan, steps) -> LayerPlan
--   PatternParts.startsAt(plan, beats) -> LayerPlan
--   PatternParts.snap() -> HeadMove            no travel: the look holds
--   PatternParts.aim(order, level, colour, looks, holdBars, move) -> LayerPlan
--     a heads plan at a held level and colour carrying the look sequence and its move
--   PatternParts.heldHeads(level, look) -> LayerPlan
--     the heads holding level at one look, no change
--   PatternParts.reduced(values, layer, level, look?) -> LayerPlan
--     the REDUCE MOTION form of a held layer: level in the hero colour, faded in over values.reduceFadeBeats and
--     swapping hero and accent on every phrase line (values.phraseBeats) by that fade; fires on no grid
--   PatternParts.reducedHeads(values, level, look) -> LayerPlan
--     the heads' REDUCE MOTION form: one look, no sweep
-- Pure: no Roblox API, no Kit. Test: studio/club/tests/show/coord_pattern_kickwave.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.Patterns.PatternParts. Mirror of
-- studio/club/client/Show/Coord/Patterns/PatternParts.luau.
local CoordNames = require("../CoordNames")
local CoordTypes = require("../CoordTypes")
local LaserNames = require("../../Laser/LaserNames")
local PatternValues = require("./PatternValues")

type LayerPlan = CoordTypes.LayerPlan
type Stage = CoordTypes.Stage
type At = CoordTypes.At
type Grid = CoordTypes.Grid
type Colour = LaserNames.Colour
type Values = PatternValues.Values

local LAYER = CoordNames.Layer
local ROLE = CoordNames.Role
local RULE = CoordNames.Rule
local MOVE = CoordNames.Move
local HERO: Colour = LaserNames.Colour.Hero

local AT_START: At = table.freeze({ share = 0, beats = 0 })
-- a look held with no change: one bar
local HOLD_BARS = 1

local PatternParts = {}

PatternParts.AT_START = AT_START
PatternParts.SweepBeats = table.freeze({ Eclipse = 1, Stadium = 2 })

function PatternParts.at(beats: number): At
	return { share = 0, beats = beats }
end

function PatternParts.stage(lead: { CoordNames.Layer }, plans: { LayerPlan }): Stage
	return { start = AT_START, lead = lead, plans = plans }
end

function PatternParts.stageAt(start: At, lead: { CoordNames.Layer }, plans: { LayerPlan }): Stage
	return { start = start, lead = lead, plans = plans }
end

function PatternParts.append(into: { LayerPlan }, plans: { LayerPlan })
	for _, plan in plans do
		table.insert(into, plan)
	end
end

function PatternParts.steady(
	layer: CoordNames.Layer,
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

function PatternParts.fired(
	layer: CoordNames.Layer,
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

function PatternParts.dark(layer: CoordNames.Layer): LayerPlan
	return { layer = layer, role = ROLE.Dark, levels = { base = 0 }, colours = { base = HERO } }
end

function PatternParts.hold(layer: CoordNames.Layer, level: number, look: string?): LayerPlan
	return { layer = layer, role = ROLE.Hold, look = look, levels = { base = level }, colours = { base = HERO } }
end

function PatternParts.withLook(plan: LayerPlan, look: string, beams: { number }?): LayerPlan
	plan.look = look
	plan.beams = beams
	return plan
end

function PatternParts.rankSteps(plan: LayerPlan, steps: { number }): LayerPlan
	plan.rankSteps = steps
	return plan
end

function PatternParts.startsAt(plan: LayerPlan, beats: number): LayerPlan
	plan.start = PatternParts.at(beats)
	return plan
end

function PatternParts.snap(): CoordTypes.HeadMove
	return { kind = MOVE.Snap, window = AT_START }
end

function PatternParts.aim(
	order: string,
	level: number,
	colour: Colour,
	looks: { string },
	holdBars: number,
	move: CoordTypes.HeadMove
): LayerPlan
	local plan = PatternParts.steady(LAYER.Heads, ROLE.Support, order, nil, level, colour)
	plan.heads = { looks = looks, holdBars = holdBars, move = move }
	return plan
end

function PatternParts.heldHeads(level: number, look: CoordNames.HeadLookName): LayerPlan
	local plan = PatternParts.hold(LAYER.Heads, level)
	plan.heads = { looks = { look }, holdBars = HOLD_BARS, move = PatternParts.snap() }
	return plan
end

function PatternParts.reduced(values: Values, layer: CoordNames.Layer, level: number, look: string?): LayerPlan
	return {
		layer = layer,
		role = ROLE.Hold,
		look = look,
		levels = { base = level, fadeBeats = values.reduceFadeBeats },
		colours = { base = HERO, swapBeats = values.phraseBeats },
	}
end

function PatternParts.reducedHeads(values: Values, level: number, look: CoordNames.HeadLookName): LayerPlan
	local plan = PatternParts.reduced(values, LAYER.Heads, level)
	plan.heads = { looks = { look }, holdBars = HOLD_BARS, move = PatternParts.snap() }
	return plan
end

return table.freeze(PatternParts)
