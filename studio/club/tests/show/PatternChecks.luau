--!strict
-- PatternChecks: the checks the pattern-data tests of brief 85 item 13 share (coord_pattern_kickwave and
-- coord_pattern_carousel), so each test states only what is its pattern's own. A helper beside the tests, as
-- EclipseClearance is; it prints nothing and counts nothing: every function returns what it found.
--   PatternChecks.runOf(phraseBeats, phrase) -> SongRun   the run of a main section's 1-based phrase, phraseBeats long
--   PatternChecks.stageOf(pattern, venue, reduced) -> Stage     the entry's one stage, normal or REDUCE MOTION
--   PatternChecks.withLook(stage, look) -> { LayerPlan }        a stage's plans of one laser figure
--   PatternChecks.onLayer(stage, layer) -> { LayerPlan }        a stage's plans of one layer
--   PatternChecks.firesAt(plan, patch, run, rank, count, index, beatsIn) -> boolean
--     whether the plan's member at the order's rank (of count ranks, index its place in the plan's groups, for its
--     rankSteps) is firing at beatsIn from the run's start, under the variant's patch: PhaseRule's place, step, bounce
--     and mirror pointer, the patch's skipCycles and lapScale on the grid as the slot's resolver applies them
--   PatternChecks.peakBeams(stage, layout, orders, run, stepBeats) -> number
--     the most laser beams a stage lights at once over the run's first phrase, sampled every half step: each laser plan
--     with a figure lights the beams LaserCoordFigures gives each laser of its groups (the plan's own beams of them) on its
--     grid's fires, held while its level is above 0 (the base grid, no variant patch), a beam two plans light counted once
--   PatternChecks.capFlaws(pattern, venues, kit, values) -> ({ string }, number)
--     the stages (normal and REDUCE MOTION, every entry) of the pattern's two venues (CoordPatternSites.venues' built
--     layouts and orders) whose peakBeams exceed Kit.LaserEngine.Engine.BeamCap for the venue, each as a line; and the
--     most beams any of them lights, so a test sees the count it checked
--   PatternChecks.reducedFlaws(pattern, venue, minFade) -> { string }
--     what breaks REDUCE MOTION in the venue's reduced stage: a plan on a grid, a hot level or colour list, white, a
--     lit plan with no fade of minFade beats or longer
-- Pure: no Roblox API. Run by the pattern tests that require it.
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordPatternSites = require("./CoordPatternSites")
local CoordTypes = require("../../client/Show/Coord/CoordTypes")
local FixtureOrders = require("../../client/Show/Coord/FixtureOrders")
local LaserCoordFigures = require("../../client/Show/Laser/LaserCoordFigures")
local LaserField = require("../../client/Show/Laser/LaserField")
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

-- the plan's rule, the unison one when it has none
local UNISON: CoordTypes.PhaseRule = table.freeze({ kind = CoordNames.Rule.Unison })

-- whether a laser plan's member (its place k among the plan's groups) is lit at beatsIn
local function litAt(
	plan: LayerPlan,
	orders: CoordTypes.Orders,
	group: { CoordTypes.FixtureRef },
	k: number,
	run: SongRun,
	beatsIn: number
): boolean
	local levels = plan.levels
	local top = math.max(levels.base, levels.hot or levels.base)
	if plan.role == ROLE.Dark or top <= 0 then
		return false
	end
	local from = if plan.start ~= nil then plan.start.beats else 0
	local to = if plan.stop ~= nil then plan.stop.beats else math.huge
	if beatsIn < from or beatsIn >= to then
		return false
	end
	if levels.base > 0 or plan.grid == nil then
		return true
	end
	local order = orders[plan.order :: string]
	local rank = FixtureOrders.rankOf(order, group[1])
	local steady = table.clone(plan)
	steady.rule = plan.rule or UNISON
	return rank ~= nil and PatternChecks.firesAt(steady, {}, run, rank, #order.groups, k, beatsIn - from)
end

function PatternChecks.peakBeams(
	stage: Stage,
	layout: LaserField.Layout,
	orders: CoordTypes.Orders,
	run: SongRun,
	stepBeats: number
): number
	local peak = 0
	local beat = 0
	local everyLaser: { CoordTypes.FixtureRef } = {}
	for _, i in layout.order do
		table.insert(everyLaser, { layer = CoordNames.Layer.Lasers, index = i, id = "" })
	end
	while beat < run.endBeat - run.startBeat do
		local lit: { [string]: boolean } = {}
		local count = 0
		for _, plan in stage.plans do
			if plan.layer ~= CoordNames.Layer.Lasers or plan.look == nil then
				continue
			end
			-- a plan with no order addresses every laser as one group
			local groups: { { CoordTypes.FixtureRef } } = if plan.order ~= nil
				then FixtureOrders.groupsOf(orders, plan.order, plan.layer)
				else { everyLaser }
			for k = 1, if plan.groups ~= nil then #plan.groups else #groups do
				local group = groups[if plan.groups ~= nil then plan.groups[k] else k]
				if group == nil or #group == 0 or not litAt(plan, orders, group, k, run, beat) then
					continue
				end
				for _, ref in group do
					for b = 1, LaserCoordFigures.perLaser(plan.look :: LaserNames.Shape, layout, ref.index) do
						if plan.beams == nil or table.find(plan.beams, b) ~= nil then
							local key = ref.index .. "/" .. b
							if not lit[key] then
								lit[key] = true
								count += 1
							end
						end
					end
				end
			end
		end
		peak = math.max(peak, count)
		beat += stepBeats / 2
	end
	return peak
end

function PatternChecks.capFlaws(
	pattern: Pattern,
	venues: { eclipse: CoordPatternSites.Venue, stadium: CoordPatternSites.Venue },
	kit: any,
	values: Values
): ({ string }, number)
	local flaws: { string } = {}
	local most = 0
	local run = PatternChecks.runOf(values.phraseBeats, 1)
	for _, venue in { venues.eclipse, venues.stadium } do
		local cap: number = kit.LaserEngine.Engine.BeamCap[venue.id]
		for e, entry in pattern.entries do
			local plan = entry.venues[venue.id]
			for form, stages in { plan.stages, plan.reduced } do
				for si, stage in stages do
					local peak = PatternChecks.peakBeams(stage, venue.layout, venue.orders, run, values.stepBeats)
					most = math.max(most, peak)
					if peak > cap then
						table.insert(
							flaws,
							`{venue.id} entry {e} {if form == 1 then "normal" else "reduced"} stage {si}: {peak} beams over the cap {cap}`
						)
					end
				end
			end
		end
	end
	return flaws, most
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
