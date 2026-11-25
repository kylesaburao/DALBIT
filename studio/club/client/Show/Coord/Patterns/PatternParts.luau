--!strict
-- PatternParts: the plan pieces every pattern's data shares (brief 85 item 13), so a pattern states only what differs.
--   PatternParts.AT_START                      the start of a section
--   PatternParts.stage(lead, plans) -> Stage   a stage from the section's start
--   PatternParts.dark(layer) -> LayerPlan      a layer that is off for the stage
--   PatternParts.hold(layer, level, look?) -> LayerPlan
--     a layer holding still at level in the hero colour (the heads keep their own aims: no look)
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
type Values = PatternValues.Values

local ROLE = CoordNames.Role
local MOVE = CoordNames.Move
local HERO: LaserNames.Colour = LaserNames.Colour.Hero

local AT_START: CoordTypes.At = table.freeze({ share = 0, beats = 0 })
-- a look held with no change: one bar, and no travel
local HOLD_BARS = 1
local NO_MOVE: CoordTypes.HeadMove = table.freeze({ kind = MOVE.Snap, window = AT_START })

local PatternParts = {}

PatternParts.AT_START = AT_START

function PatternParts.stage(lead: { CoordNames.Layer }, plans: { LayerPlan }): Stage
	return { start = AT_START, lead = lead, plans = plans }
end

function PatternParts.dark(layer: CoordNames.Layer): LayerPlan
	return { layer = layer, role = ROLE.Dark, levels = { base = 0 }, colours = { base = HERO } }
end

function PatternParts.hold(layer: CoordNames.Layer, level: number, look: string?): LayerPlan
	return { layer = layer, role = ROLE.Hold, look = look, levels = { base = level }, colours = { base = HERO } }
end

function PatternParts.heldHeads(level: number, look: CoordNames.HeadLookName): LayerPlan
	local plan = PatternParts.hold(CoordNames.Layer.Heads, level)
	plan.heads = { looks = { look }, holdBars = HOLD_BARS, move = NO_MOVE }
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
	local plan = PatternParts.reduced(values, CoordNames.Layer.Heads, level)
	plan.heads = { looks = { look }, holdBars = HOLD_BARS, move = NO_MOVE }
	return plan
end

return table.freeze(PatternParts)
