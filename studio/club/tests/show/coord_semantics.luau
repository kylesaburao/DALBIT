--!strict
-- Offline tests for the pattern slot's resolver semantics that no other coord suite drives (brief 85), each on a small
-- synthetic pattern, each expected value worked out from the spec in CoordResolve's header, never by calling the code
-- under test: rankSteps' place, the variant's lapScale and skipCycles patches, a plan carried past its stage, risePerBar's
-- first bar, rampOver, lookSpan, lookSteps' per-group lag, latch, the time from the run's start, a reversed entry's
-- fires, and bothHalves against a variant's halves. Each check names the failure it catches.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_semantics.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit from them. It prints one line per test and ends with the totals; it exits with an error when a test fails.
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordResolve = require("../../client/Show/Coord/CoordResolve")
local CoordTypes = require("../../client/Show/Coord/CoordTypes")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local SongGrid = require("../../client/Show/Coord/SongGrid")
local kitSrc, stubsHostSrc = ...
local Kit = require("../KitShim")(kitSrc, stubsHostSrc)

type Pattern = CoordTypes.Pattern
type Plan = CoordTypes.LayerPlan
type SongRun = CoordTypes.SongRun
type Frame = CoordResolve.Frame

local SECTION = CoordNames.Section
local LAYER = CoordNames.Layer
local ROLE = CoordNames.Role
local ORDER = CoordNames.Order
local RULE = CoordNames.Rule
local VENUE = Kit.ShowVenues.eclipse.Id
local BAR = Kit.ClubLife.BarBeats
local PHRASE = Kit.ClubLife.PhraseBeats
local STEP = Kit.ShowCoord.Grid.StepBeats
local HERO = LaserNames.Colour.Hero
local TOL = 1e-9
local START: CoordTypes.At = { share = 0, beats = 0 }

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

local function near(a: number, b: number): boolean
	return math.abs(a - b) < TOL
end

local function runOf(section: CoordNames.Section, startBeat: number, reversed: boolean?): SongRun
	return {
		section = section,
		sectionIndex = 1,
		phrase = 1,
		run = 1,
		startBeat = startBeat,
		endBeat = PHRASE,
		sectionStartBeat = 0,
		sectionEndBeat = PHRASE,
		reversed = reversed == true,
		held = false,
		afterBuild = false,
	}
end

local function posAt(run: SongRun, beat: number): CoordTypes.SongPos
	local pos = SongGrid.newPos()
	pos.beat, pos.run, pos.beatsIn = beat, run, beat - run.startBeat
	return pos
end

-- a plan on the lasers with the given fields over defaults: hot 1 over base 0, hero
local function plan(fields: { [string]: any }): Plan
	local p: any = {
		layer = LAYER.Lasers,
		role = ROLE.Lead,
		order = ORDER.Rows,
		rule = { kind = RULE.Chase },
		grid = { stepBeats = 1, lapBeats = BAR },
		levels = { base = 0, hot = 1 },
		colours = { base = HERO },
	}
	for k, v in fields do
		p[k] = v
	end
	return p
end

-- a plan with no grid: it holds its shaped base level
local function ungridded(fields: { [string]: any }): Plan
	local p = plan(fields)
	p.grid = nil
	return p
end

local function stageOf(start: CoordTypes.At, lead: { CoordNames.Layer }, plans: { Plan }): CoordTypes.Stage
	return { start = start, lead = lead, plans = plans }
end

local function patternOf(
	section: CoordNames.Section,
	stages: { CoordTypes.Stage },
	variants: CoordTypes.Variants?,
	reversed: boolean?
): Pattern
	return {
		name = "semantics",
		entries = {
			{ section = section, reversed = reversed, venues = { [VENUE] = { stages = stages, reduced = stages } } },
		},
		variants = variants,
		landing = { base = 0, hot = 0 },
	}
end

-- an order whose group k holds fixture k of every layer, plus extra named orders
local function ordersOf(counts: { [string]: number }, extra: CoordTypes.Orders?): CoordTypes.Orders
	local each: { { CoordTypes.FixtureRef } } = {}
	for layer, count in counts do
		for i = 1, count do
			each[i] = each[i] or {}
			table.insert(each[i], { layer = layer, index = i, id = layer .. i })
		end
	end
	local built: CoordTypes.Orders = { [ORDER.Rows] = { name = ORDER.Rows, groups = each } }
	if extra ~= nil then
		for name, order in extra do
			built[name] = order
		end
	end
	return built
end

local function resolverFor(
	pattern: Pattern,
	counts: { [string]: number },
	built: CoordTypes.Orders
): CoordResolve.Resolver
	local groups = {}
	for layer, count in counts do
		groups[layer] = CoordResolve.groupsFrom(built, layer, count)
	end
	return CoordResolve.new({
		venue = VENUE,
		patterns = { pattern },
		counts = counts,
		groups = groups,
		barBeats = BAR,
		stepBeats = STEP,
	})
end

local function frameAt(r: CoordResolve.Resolver, run: SongRun, beat: number): Frame
	return CoordResolve.frame(r, posAt(run, beat), false) :: Frame
end

-- which of a layer's fixtures fire at a beat, as a string of 1s and 0s
local function firing(r: CoordResolve.Resolver, run: SongRun, beat: number, layer: CoordNames.Layer): string
	local out = frameAt(r, run, beat).layers[layer]
	local s = ""
	for i = 1, out.count do
		s ..= if out.fire[i] then "1" else "0"
	end
	return s
end

local MAIN: CoordNames.Section = SECTION.Main
local LASERS4: { [string]: number } = { [LAYER.Lasers] = 4 }

-- rankSteps ---------------------------------------------------------------------------------------------------------
do
	-- groups fire on steps 2, 0 and 1 of a 4-step lap; a chase over three ranks would place them 0, 1/3, 2/3
	local counts: { [string]: number } = { [LAYER.Lasers] = 3 }
	local p = plan({ rankSteps = { 2, 0, 1 }, grid = { stepBeats = 1, lapBeats = 4 } })
	local r = resolverFor(patternOf(MAIN, { stageOf(START, { LAYER.Lasers }, { p }) }), counts, ordersOf(counts))
	local main = runOf(MAIN, 0)
	check(
		firing(r, main, 0, LAYER.Lasers) == "010"
			and firing(r, main, 1, LAYER.Lasers) == "001"
			and firing(r, main, 2, LAYER.Lasers) == "100"
			and firing(r, main, 3, LAYER.Lasers) == "000",
		"rankSteps puts each group on its own step of the lap, in place of the rule's place (catches the rule's chase place winning)"
	)
end

-- the variant's lapScale and skipCycles ---------------------------------------------------------------------------------
do
	local counts = LASERS4
	local variants: CoordTypes.Variants = {
		offset = 0,
		list = {
			{ name = "plain", patch = {} },
			{ name = "patched", patch = { lapScale = 1 / 2, skipCycles = { 1 } } },
		},
	}
	local p = plan({
		rule = { kind = RULE.Unison },
		grid = { stepBeats = 1, lapBeats = 4, skipEvery = 2, skipCycles = { 0 } },
		varies = true,
	})
	local r =
		resolverFor(patternOf(MAIN, { stageOf(START, { LAYER.Lasers }, { p }) }, variants), counts, ordersOf(counts))
	local main = runOf(MAIN, 0)
	-- unpatched: a 4-beat lap, cycle 0 of each 2 left out, so the first fire is cycle 1's, on beat 4
	local plainOk = firing(r, main, 0, LAYER.Lasers) == "0000" and firing(r, main, 4, LAYER.Lasers) == "1111"
	CoordResolve.track(r, 1)
	-- patched: a 2-beat lap, cycle 1 of each 2 left out: fires on beats 0 and 4, not 2
	local patched = firing(r, main, 0, LAYER.Lasers) == "1111"
		and firing(r, main, 2, LAYER.Lasers) == "0000"
		and firing(r, main, 4, LAYER.Lasers) == "1111"
	check(plainOk, "the unpatched variant keeps the plan's grid (skipped cycle 0, lap of 4)")
	check(
		patched,
		"a variant's lapScale scales the grid's lap and its skipCycles replace the grid's (catches a patch that touches the rule alone)"
	)
end

-- a plan carried past its stage -----------------------------------------------------------------------------------------
do
	local counts: { [string]: number } = { [LAYER.Lasers] = 1, [LAYER.Wash] = 1 }
	local carried = plan({
		role = ROLE.Hold,
		levels = { base = 0.7 },
		stop = { share = 0, beats = 3 * BAR },
	})
	local own = plan({ role = ROLE.Hold, levels = { base = 0.2 } })
	local wash = plan({ layer = LAYER.Wash, role = ROLE.Hold, levels = { base = 0.5 } })
	local second: CoordTypes.At = { share = 0, beats = 2 * BAR }
	local r = resolverFor(
		patternOf(MAIN, {
			stageOf(START, { LAYER.Lasers }, { carried }),
			stageOf(second, { LAYER.Wash }, { wash }),
		}),
		counts,
		ordersOf(counts)
	)
	local main = runOf(MAIN, 0)
	local into = frameAt(r, main, 2 * BAR + 1)
	local carriedOn = into.layers[LAYER.Lasers].active
		and near(into.layers[LAYER.Lasers].level[1], 0.7)
		and into.stage == 2
	local past = frameAt(r, main, 3 * BAR)
	check(
		carriedOn and not past.layers[LAYER.Lasers].active,
		"a plan whose stop is past its stage keeps playing in a later stage with no plan for its layer, until its stop"
	)
	local replaced = resolverFor(
		patternOf(MAIN, {
			stageOf(START, { LAYER.Lasers }, { carried }),
			stageOf(second, { LAYER.Lasers }, { own }),
		}),
		counts,
		ordersOf(counts)
	)
	check(
		near(frameAt(replaced, main, 2 * BAR + 1).layers[LAYER.Lasers].level[1], 0.2),
		"a later stage's own plan for the layer replaces the carried one (catches a carried plan playing over it)"
	)
end

-- level shaping -----------------------------------------------------------------------------------------------------------
do
	local counts: { [string]: number } = { [LAYER.Lasers] = 1 }
	local function levelOf(p: Plan, beat: number, section: SongRun): number
		local r = resolverFor(patternOf(MAIN, { stageOf(START, { LAYER.Lasers }, { p }) }), counts, ordersOf(counts))
		return frameAt(r, section, beat).layers[LAYER.Lasers].level[1]
	end
	local main = runOf(MAIN, 0)
	local rise = ungridded({ levels = { base = 0.1, hot = 0.9, risePerBar = 0.2 } })
	check(
		near(levelOf(rise, 0, main), 0.3)
			and near(levelOf(rise, BAR, main), 0.5)
			and near(levelOf(rise, 5 * BAR, main), 0.9),
		"risePerBar: the first bar already takes one rise, each bar one more, capped at hot"
	)
	local ramp = ungridded({ levels = { base = 0.2, hot = 1, rampOver = { share = 0, beats = 8 } } })
	check(
		near(levelOf(ramp, 0, main), 0.2) and near(levelOf(ramp, 4, main), 0.6) and near(levelOf(ramp, 12, main), 1),
		"rampOver moves base to hot evenly over its span from the plan's start, then holds hot"
	)
	local shareRamp = ungridded({ levels = { base = 0, hot = 1, rampOver = { share = 1 / 2, beats = 0 } } })
	check(
		near(levelOf(shareRamp, PHRASE / 4, main), 0.5),
		"rampOver's span counts its share of the section (catches a span read as beats alone)"
	)
end

-- the look's moving value ------------------------------------------------------------------------------------------------
do
	local counts: { [string]: number } = { [LAYER.Lasers] = 3 }
	local span = plan({ lookSteps = { 0.1, 0.5, 0.9 }, lookSpan = { share = 0, beats = 10 }, look = "iris" })
	local r = resolverFor(patternOf(MAIN, { stageOf(START, { LAYER.Lasers }, { span }) }), counts, ordersOf(counts))
	local main = runOf(MAIN, 0)
	local function value(beat: number): number
		return frameAt(r, main, beat).layers[LAYER.Lasers].value[1]
	end
	check(
		near(value(0), 0.1) and near(value(4), 0.5) and near(value(7), 0.9),
		"lookSpan stretches lookSteps evenly over its span from the plan's start"
	)
	check(near(value(12), 0.9) and near(value(20), 0.9), "lookSpan holds the last value past its span, with no wrap")

	local lagged = plan({
		rule = { kind = RULE.Chase },
		grid = { stepBeats = 1, lapBeats = 3 },
		lookSteps = { 0, 0.5, 1 },
	})
	local r2 = resolverFor(patternOf(MAIN, { stageOf(START, { LAYER.Lasers }, { lagged }) }), counts, ordersOf(counts))
	local function values(beat: number): { number }
		local out = frameAt(r2, main, beat).layers[LAYER.Lasers].value
		return { out[1], out[2], out[3] }
	end
	-- group k lags k steps behind group 0 (place k / 3 of a 3-step table)
	local at0, at1 = values(0), values(1)
	check(
		near(at0[1], 0)
			and near(at0[2], 1)
			and near(at0[3], 0.5)
			and near(at1[1], 0.5)
			and near(at1[2], 0)
			and near(at1[3], 1),
		"lookSteps are read per group at its own lag (each group the table one step later than the one before)"
	)
end

-- latch ------------------------------------------------------------------------------------------------------------------------
do
	local latched = plan({ grid = { stepBeats = 1, lapBeats = 4, latch = true } })
	local r =
		resolverFor(patternOf(MAIN, { stageOf(START, { LAYER.Lasers }, { latched }) }), LASERS4, ordersOf(LASERS4))
	local main = runOf(MAIN, 0)
	local out = frameAt(r, main, 2).layers[LAYER.Lasers]
	local beatOfThird = out.fireBeat[3]
	check(
		firing(r, main, 0, LAYER.Lasers) == "1000"
			and firing(r, main, 2, LAYER.Lasers) == "1110"
			and firing(r, main, 5, LAYER.Lasers) == "1111",
		"a latched member stays lit from its step to the plan's end, across laps (catches a latch that fires once)"
	)
	check(
		near(beatOfThird, 2),
		"a latched member's fire began on its own step (catches the current step as the fire's beat)"
	)
end

-- time from the run's start ----------------------------------------------------------------------------------------------
do
	-- a run starting 8 beats into its section: a 3-beat lap fires on 8, 11, 14 (the run's), not on the section's 9, 12
	local counts: { [string]: number } = { [LAYER.Lasers] = 1 }
	local unison = plan({ rule = { kind = RULE.Unison }, grid = { stepBeats = 1, lapBeats = 3 } })
	local r = resolverFor(patternOf(MAIN, { stageOf(START, { LAYER.Lasers }, { unison }) }), counts, ordersOf(counts))
	local late = runOf(MAIN, 2 * BAR)
	check(
		firing(r, late, 2 * BAR, LAYER.Lasers) == "1"
			and firing(r, late, 2 * BAR + 1, LAYER.Lasers) == "0"
			and firing(r, late, 2 * BAR + 3, LAYER.Lasers) == "1",
		"a grid counts from the run's start, not the section's (catches the section's beat 0 as the origin)"
	)
end

-- a reversed entry's fires ----------------------------------------------------------------------------------------------
do
	local chase = plan({ grid = { stepBeats = 1, lapBeats = 4 } })
	local r = resolverFor(
		patternOf(SECTION.Outro, { stageOf(START, { LAYER.Lasers }, { chase }) }, nil, true),
		LASERS4,
		ordersOf(LASERS4)
	)
	local outro = runOf(SECTION.Outro, 0, true)
	local bar = 2
	local held = true
	for k = 0, BAR - 1 do
		local beat = bar * BAR + k
		held = held
			and firing(r, outro, beat, LAYER.Lasers) == "1000"
			and near(frameAt(r, outro, beat).layers[LAYER.Lasers].fireBeat[1], bar * BAR)
	end
	check(
		held,
		"a reversed entry holds each bar still: its first station fires all bar, its fire begun on the bar's line"
	)
end

-- bothHalves against a variant's halves ---------------------------------------------------------------------------------
do
	local counts: { [string]: number } = { [LAYER.Lasers] = 2, [LAYER.Wash] = 2 }
	local function ref(layer: string, i: number): CoordTypes.FixtureRef
		return { layer = layer, index = i, id = layer .. i }
	end
	local halves: CoordTypes.Order = {
		name = ORDER.Halves,
		groups = { { ref(LAYER.Lasers, 1), ref(LAYER.Wash, 1) }, { ref(LAYER.Lasers, 2), ref(LAYER.Wash, 2) } },
	}
	local variants: CoordTypes.Variants =
		{ offset = 0, list = { { name = "sides", patch = { halves = ORDER.Halves } } } }
	local grid: CoordTypes.Grid = { stepBeats = 1, lapBeats = 1 }
	local sided = plan({ rule = { kind = RULE.Unison }, grid = grid, varies = true })
	local both =
		plan({ layer = LAYER.Wash, rule = { kind = RULE.Unison }, grid = grid, varies = true, bothHalves = true })
	local r = resolverFor(
		patternOf(MAIN, { stageOf(START, { LAYER.Lasers }, { sided, both }) }, variants),
		counts,
		ordersOf(counts, { [ORDER.Halves] = halves })
	)
	local main = runOf(MAIN, 0)
	check(
		firing(r, main, 0, LAYER.Lasers) == "10" and firing(r, main, 1, LAYER.Lasers) == "01",
		"a variant's halves patch splits a plan's fires by side, one side a cycle"
	)
	check(
		firing(r, main, 0, LAYER.Wash) == "11" and firing(r, main, 1, LAYER.Wash) == "11",
		"a bothHalves plan fires both sides whatever the variant's halves patch says"
	)
end

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error("coord_semantics: " .. failed .. " failed")
end
