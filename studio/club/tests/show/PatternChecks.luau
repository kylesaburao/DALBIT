--!strict
-- PatternChecks: the checks the pattern-data tests of brief 85 item 13 share (coord_pattern_kickwave and
-- coord_pattern_carousel), so each test states only what is its pattern's own. A helper beside the tests, as
-- EclipseClearance is; it prints nothing and counts nothing: every function returns what it found.
--   PatternChecks.valuesOf(kit) -> Values            the pattern builders' values from Kit
--   PatternChecks.runOf(phraseBeats, phrase) -> SongRun   the run of a main section's 1-based phrase, phraseBeats long
--   PatternChecks.stageOf(pattern, venue, reduced) -> Stage     the entry's one stage, normal or REDUCE MOTION
--   PatternChecks.withLook(stage, look) -> { LayerPlan }        a stage's plans of one laser figure
--   PatternChecks.onLayer(stage, layer) -> { LayerPlan }        a stage's plans of one layer
--   PatternChecks.firesAt(plan, patch, run, rank, count, index, beatsIn) -> boolean
--     whether the plan's member at the order's rank (of count ranks, index its place in the plan's groups, for its
--     rankSteps) is firing at beatsIn from the run's start, under the variant's patch: PhaseRule's place, step, bounce
--     and mirror pointer, the patch's skipCycles and lapScale on the grid as the slot's resolver applies them
--   PatternChecks.reducedFlaws(pattern, venue, minFade) -> { string }
--     what breaks REDUCE MOTION in the venue's reduced stage: a plan on a grid, a hot level or colour list, white, a
--     lit plan with no fade of minFade beats or longer
-- Pure: no Roblox API. Run by the pattern tests that require it.
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordTypes = require("../../client/Show/Coord/CoordTypes")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local PatternValues = require("../../client/Show/Coord/Patterns/PatternValues")
local PhaseRule = require("../../client/Show/Coord/PhaseRule")

type Pattern = CoordTypes.Pattern
type Stage = CoordTypes.Stage
type LayerPlan = CoordTypes.LayerPlan
type RulePatch = CoordTypes.RulePatch
type Values = PatternValues.Values
type SongRun = CoordTypes.SongRun

local ROLE = CoordNames.Role
local POINTER_MODE = CoordNames.PointerMode
local WHITE = LaserNames.Colour.White
-- floating-point rounding only
local ROUNDING = 1e-9

local PatternChecks = {}

function PatternChecks.valuesOf(kit: any): Values
	return {
		eclipse = kit.ShowVenues.eclipse.Id,
		hanmadang = kit.ShowVenues.hanmadang.Id,
		barBeats = kit.ClubLife.BarBeats,
		phraseBeats = kit.ClubLife.PhraseBeats,
		reduceFadeBeats = kit.ShowCoord.Grid.ReduceFadeBeats,
		landing = { Brightness = kit.ShowCoord.Landing.Brightness, BrightnessMax = kit.ShowCoord.Landing.BrightnessMax },
	}
end

function PatternChecks.runOf(phraseBeats: number, phrase: number): SongRun
	local start = (phrase - 1) * phraseBeats
	return {
		section = CoordNames.Section.Main,
		sectionIndex = 1,
		phrase = phrase,
		run = 1,
		startBeat = start,
		endBeat = start + phraseBeats,
		sectionStartBeat = 0,
		sectionEndBeat = phrase * phraseBeats,
		reversed = false,
		held = false,
		afterBuild = false,
	}
end

function PatternChecks.stageOf(pattern: Pattern, venue: string, reduced: boolean): Stage
	local plan = pattern.entries[1].venues[venue]
	return if reduced then plan.reduced[1] else plan.stages[1]
end

function PatternChecks.withLook(stage: Stage, look: string): { LayerPlan }
	local out: { LayerPlan } = {}
	for _, plan in stage.plans do
		if plan.look == look then
			table.insert(out, plan)
		end
	end
	return out
end

function PatternChecks.onLayer(stage: Stage, layer: string): { LayerPlan }
	local out: { LayerPlan } = {}
	for _, plan in stage.plans do
		if plan.layer == layer then
			table.insert(out, plan)
		end
	end
	return out
end

function PatternChecks.firesAt(
	plan: LayerPlan,
	patch: RulePatch,
	run: SongRun,
	rank: number,
	count: number,
	index: number,
	beatsIn: number
): boolean
	local rule = PhaseRule.patch(plan.rule :: CoordTypes.PhaseRule, patch)
	local grid = table.clone(plan.grid :: CoordTypes.Grid)
	if patch.skipCycles ~= nil then
		grid.skipCycles = patch.skipCycles
	end
	if patch.lapScale ~= nil then
		grid.lapBeats = grid.lapBeats * patch.lapScale
	end
	local place
	if plan.rankSteps ~= nil then
		place = plan.rankSteps[index] * grid.stepBeats / grid.lapBeats
	else
		place = PhaseRule.place(rule, rank, count, run.run)
	end
	local fired = PhaseRule.step(grid, place, beatsIn, rule.bounce, rule.pointerMode == POINTER_MODE.Mirror)
	return fired
end

function PatternChecks.reducedFlaws(pattern: Pattern, venue: string, minFade: number): { string }
	local flaws: { string } = {}
	local stage = PatternChecks.stageOf(pattern, venue, true)
	for i, plan in stage.plans do
		local where = string.format("plan %d (%s)", i, plan.layer)
		if plan.grid ~= nil or plan.rule ~= nil or plan.order ~= nil then
			table.insert(flaws, where .. " fires on a grid")
		end
		if plan.levels.hot ~= nil or plan.levels.tail ~= nil or plan.colours.hot ~= nil then
			table.insert(flaws, where .. " has a hot level or colour")
		end
		if plan.colours.base == WHITE then
			table.insert(flaws, where .. " is white")
		end
		if plan.role ~= ROLE.Dark and (plan.levels.fadeBeats or 0) < minFade - ROUNDING then
			table.insert(flaws, where .. " fades in faster than " .. minFade .. " beats")
		end
		if plan.heads ~= nil and #plan.heads.looks ~= 1 then
			table.insert(flaws, where .. " changes look")
		end
	end
	return flaws
end

return table.freeze(PatternChecks)
