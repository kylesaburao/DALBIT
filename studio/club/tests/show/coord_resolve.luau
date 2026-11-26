--!strict
-- Offline tests for CoordResolve (brief 85 items 4 and 7, studio/club/client/Show/Coord/CoordResolve.luau) and the
-- lasers' coordination path (ctx.coord through LaserEngine, LaserFrame and LaserEngine.coordOnsets). On small runs: the
-- test pattern's lead lasers fire together on each beat and the other layers hold their base; REDUCE MOTION fires
-- nothing; a held run and between hold the last frame with its fires off; a Support plan with no order or grid fires in
-- the lead's order; two plans on one fixture show the higher level, and two lit plans of one laser figure draw the
-- union of their beams; the variant follows the playlist index. On a real
-- stadium track, the test pattern's output against item 4's limits, each read from Kit: the flash gate (every fire is
-- an onset the room's flash plan accepts, no emitter flashes faster than Kit.Detail.FLASH_CAP_RATE, and a gate that
-- refuses everything shows no fire), the beam cap (Out.lit never past the rig's cap), clearance and aim spans (every
-- beam the coordination frame lights is one the engine's own frame draws at that beat), and REDUCE MOTION (no onset,
-- no flash). Each check names the failure it catches.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_resolve.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit from them. It prints one line per test and ends with the totals; it exits with an error when a test fails.
local BeatMap = require("../../client/Show/BeatMap")
local Burst = require("../../client/Show/Coord/Patterns/Burst")
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordResolve = require("../../client/Show/Coord/CoordResolve")
local CoordTestPattern = require("../../client/Show/Coord/CoordTestPattern")
local CoordTypes = require("../../client/Show/Coord/CoordTypes")
local FlashGuard = require("../../client/Show/FlashGuard")
local LaserEngine = require("../../client/Show/Laser/LaserEngine")
local LaserHost = require("../../client/Show/Laser/LaserHost")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local LaserVenueInput = require("../../client/Show/Laser/LaserVenueInput")
local PatternSlot = require("../../client/Show/Coord/PatternSlot")
local PatternValues = require("../../client/Show/Coord/Patterns/PatternValues")
local Riser = require("../../client/Show/Coord/Patterns/Riser")
local RoomNames = require("../../client/Show/RoomNames")
local RoomTypes = require("../../client/Show/RoomTypes")
local SeoulShowPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local ShowTypes = require("../../client/Show/ShowTypes")
local SongGrid = require("../../client/Show/Coord/SongGrid")
local TrackData = require("../../client/Show/TrackData")
local kitSrc, stubsHostSrc = ...
local Kit = require("../KitShim")(kitSrc, stubsHostSrc)

type Pattern = CoordTypes.Pattern
type SongRun = CoordTypes.SongRun
type SongPos = CoordTypes.SongPos

local SECTION = CoordNames.Section
local LAYER = CoordNames.Layer
local ROLE = CoordNames.Role
local ORDER = CoordNames.Order
local STADIUM = Kit.ShowVenues.hanmadang
local ECLIPSE = Kit.ShowVenues.eclipse
local BAR = Kit.ClubLife.BarBeats
local PHRASE = Kit.ClubLife.PhraseBeats
local STEP = Kit.ShowCoord.Grid.StepBeats
local HELD = { LAYER.Heads, LAYER.Strobes, LAYER.Wash, LAYER.Led }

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
local function warn(reason: string, detail: string?)
	table.insert(warnings, if detail ~= nil then reason .. " " .. detail else reason)
end

local function runOf(section: CoordNames.Section, phrase: number): SongRun
	return {
		section = section,
		sectionIndex = 1,
		phrase = phrase,
		run = phrase,
		startBeat = 0,
		endBeat = PHRASE,
		sectionStartBeat = 0,
		sectionEndBeat = PHRASE,
		reversed = false,
		held = false,
		afterBuild = false,
	}
end

local function posAt(run: SongRun?, beat: number): SongPos
	local pos = SongGrid.newPos()
	pos.beat, pos.run = beat, run
	if run ~= nil then
		pos.beatsIn = beat - run.startBeat
	end
	return pos
end

-- the run of a grid holding a beat
local function runAt(grid: SongGrid.Grid, beat: number): SongRun?
	for _, run in grid.runs do
		if beat >= run.startBeat and beat < run.endBeat then
			return run
		end
	end
	return nil
end

-- the plans of a pattern's first stage at a venue, normal or REDUCE MOTION
local function planOf(pattern: Pattern, venue: string, layer: CoordNames.Layer, reduced: boolean): CoordTypes.LayerPlan
	local plan = pattern.entries[1].venues[venue]
	for _, p in (if reduced then plan.reduced else plan.stages)[1].plans do
		if p.layer == layer then
			return p
		end
	end
	error("no plan for " .. layer)
end

-- an order whose group k holds fixture k of every layer (an order mixing layers, as Rows does), and the All order
local function orders(counts: { [string]: number }, perFixture: string): CoordTypes.Orders
	local all: { CoordTypes.FixtureRef } = {}
	local each: { { CoordTypes.FixtureRef } } = {}
	for layer, count in counts do
		for i = 1, count do
			local ref: CoordTypes.FixtureRef = { layer = layer, index = i, id = layer .. i }
			table.insert(all, ref)
			each[i] = each[i] or {}
			table.insert(each[i], ref)
		end
	end
	return { [ORDER.All] = { name = ORDER.All, groups = { all } }, [perFixture] = { name = perFixture, groups = each } }
end

local function resolverFor(
	venue: string,
	patterns: { Pattern },
	counts: { [string]: number },
	built: CoordTypes.Orders
): CoordResolve.Resolver
	local groups = {}
	for layer, count in counts do
		groups[layer] = CoordResolve.groupsFrom(built, layer, count)
	end
	return CoordResolve.new({
		venue = venue,
		patterns = patterns,
		counts = counts,
		groups = groups,
		barBeats = BAR,
		stepBeats = STEP,
	})
end

-- the test pattern on small runs ---------------------------------------------------------------------------------------

local SMALL: { [string]: number } = { [LAYER.Lasers] = 4, [LAYER.Heads] = 3, [LAYER.Strobes] = 2 }
local testPattern = CoordTestPattern.build({ ECLIPSE.Id, STADIUM.Id }, Kit.ShowCoord.Landing.Brightness)

do
	local r = resolverFor(ECLIPSE.Id, { testPattern }, SMALL, orders(SMALL, ORDER.Rows))
	local lead = planOf(testPattern, ECLIPSE.Id, LAYER.Lasers, false)
	local held = planOf(testPattern, ECLIPSE.Id, LAYER.Heads, false)
	local main = runOf(SECTION.Main, 1)
	local onBeat, offBeat, heldOk, fireBeats = true, true, true, true
	for beat = 0, 2 * BAR - 1 do
		local f = CoordResolve.frame(r, posAt(main, beat), false) :: CoordResolve.Frame
		local lasers = f.layers[LAYER.Lasers]
		for i = 1, lasers.count do
			onBeat = onBeat and lasers.fire[i] and lasers.level[i] == lead.levels.hot
			fireBeats = fireBeats and lasers.fireBeat[i] == beat
		end
		local heads = f.layers[LAYER.Heads]
		for i = 1, heads.count do
			heldOk = heldOk and heads.active and heads.level[i] == held.levels.base and not heads.fire[i]
		end
		local half =
			CoordResolve.frame(r, posAt(main, beat + (lead.grid :: CoordTypes.Grid).fireBeats :: number), false)
		local after = (half :: CoordResolve.Frame).layers[LAYER.Lasers]
		for i = 1, after.count do
			offBeat = offBeat and not after.fire[i] and after.level[i] == lead.levels.base
		end
	end
	check(onBeat, "the test pattern's lead lasers fire together on each beat at its hot level")
	check(fireBeats, "a fire's beat is the beat it began on (catches a fire time the flash plan can't match)")
	check(offBeat, "the lasers fall to their base after the fire's length (catches a fire that never ends)")
	check(heldOk, "every held layer holds its base level, still (catches a Hold plan that fires)")
	local frame = CoordResolve.frame(r, posAt(main, 0), false) :: CoordResolve.Frame
	check(
		frame.pattern == testPattern.name and frame.stage == 1 and frame.lead[1] == LAYER.Lasers,
		"the frame names its pattern, stage and lead layer (the rig's Play attributes read them)"
	)

	local reduced = CoordResolve.frame(r, posAt(main, 0), true) :: CoordResolve.Frame
	local still = planOf(testPattern, ECLIPSE.Id, LAYER.Lasers, true)
	local none = true
	for _, layer in reduced.layers do
		for i = 1, layer.count do
			none = none and not layer.fire[i]
		end
	end
	check(none, "REDUCE MOTION fires nothing on any layer")
	check(reduced.layers[LAYER.Lasers].level[1] == still.levels.base, "REDUCE MOTION plays the still form's level")

	CoordResolve.frame(r, posAt(main, 0), false)
	-- the short run follows main directly (runs tile a track), so the look before it is main's
	local shortRun = runOf(SECTION.Intro, 1)
	shortRun.held = true
	shortRun.startBeat, shortRun.endBeat = main.endBeat, main.endBeat + PHRASE
	local kept = CoordResolve.frame(r, posAt(shortRun, shortRun.startBeat + 1), false)
	local between = CoordResolve.frame(r, posAt(runOf(SECTION.Between, 1), 1), false)
	check(
		kept ~= nil and kept.held and kept.pattern == testPattern.name and not kept.layers[LAYER.Lasers].fire[1],
		"a held run holds the last frame with its fires off (catches a short section restarting a pattern)"
	)
	check(between ~= nil and between.held, "between holds the last frame (the outro's)")
	CoordResolve.frame(r, posAt(main, 0), false)
	local farRun = runOf(SECTION.Intro, 1)
	farRun.held = true
	farRun.startBeat, farRun.endBeat = shortRun.endBeat, shortRun.endBeat + PHRASE
	check(
		CoordResolve.frame(r, posAt(farRun, farRun.startBeat + 1), false) == nil,
		"a held run not after the frame before plays nothing (catches a seek holding a pattern from elsewhere)"
	)
	local fresh = resolverFor(ECLIPSE.Id, { testPattern }, SMALL, orders(SMALL, ORDER.Rows))
	check(
		CoordResolve.frame(fresh, posAt(shortRun, shortRun.startBeat + 1), false) == nil,
		"a held run with no frame before plays nothing"
	)
	check(
		CoordResolve.frame(r, posAt(main, PHRASE + 1), false) == nil,
		"a beat off its run plays nothing (every path today's)"
	)
end

-- support, overlap and variants -------------------------------------------------------------------------------------

do
	local counts: { [string]: number } = { [LAYER.Lasers] = 4, [LAYER.Wash] = 4 }
	local chase: CoordTypes.LayerPlan = {
		layer = LAYER.Lasers,
		role = ROLE.Lead,
		order = ORDER.Rows,
		rule = { kind = CoordNames.Rule.Chase },
		grid = { stepBeats = 1, lapBeats = BAR },
		levels = { base = 0, hot = 1 },
		colours = { base = LaserNames.Colour.Hero },
		varies = true,
	}
	local support: CoordTypes.LayerPlan = {
		layer = LAYER.Wash,
		role = ROLE.Support,
		levels = { base = 0.2, hot = 0.9 },
		colours = { base = LaserNames.Colour.Accent },
	}
	local under: CoordTypes.LayerPlan = {
		layer = LAYER.Lasers,
		role = ROLE.Hold,
		levels = { base = 0.5 },
		colours = { base = LaserNames.Colour.Accent },
	}
	local stage: CoordTypes.Stage =
		{ start = { share = 0, beats = 0 }, lead = { LAYER.Lasers }, plans = { chase, support, under } }
	local pattern: Pattern = {
		name = "support",
		entries = {
			{ section = SECTION.Main, venues = { [ECLIPSE.Id] = { stages = { stage }, reduced = { stage } } } },
		},
		variants = {
			offset = 0,
			list = { { name = "one", patch = {} }, { name = "two", patch = { pointers = 2 } } },
		},
		landing = { base = 0, hot = 0 },
	}
	local r = resolverFor(ECLIPSE.Id, { pattern }, counts, orders(counts, ORDER.Rows))
	local main = runOf(SECTION.Main, 1)
	local inStep, overlap = true, true
	for beat = 0, BAR - 1 do
		local f = CoordResolve.frame(r, posAt(main, beat), false) :: CoordResolve.Frame
		local lasers, wash = f.layers[LAYER.Lasers], f.layers[LAYER.Wash]
		for i = 1, 4 do
			inStep = inStep and wash.fire[i] == lasers.fire[i] and wash.fire[i] == (i - 1 == beat)
			local want = if lasers.fire[i] then chase.levels.hot else under.levels.base
			overlap = overlap and lasers.level[i] == want
		end
	end
	check(inStep, "a Support plan with no order, rule or grid fires in its lead's order and grid (item 4)")
	check(overlap, "two plans on one fixture: the higher level shows (the chase over the held base)")
	CoordResolve.track(r, 1)
	local f = CoordResolve.frame(r, posAt(main, 0), false) :: CoordResolve.Frame
	local lasers = f.layers[LAYER.Lasers]
	check(
		f.variant == "two" and lasers.fire[1] and lasers.fire[3] and not lasers.fire[2],
		"the track's variant patches the plan marked varies (two pointers: ranks 1 and 3 together)"
	)
end

-- two lit plans of one figure on a laser: the union of their beams --------------------------------------------------

do
	local counts: { [string]: number } = { [LAYER.Lasers] = 2 }
	local fan = CoordNames.LaserLook.BurstFan
	local rungs = CoordNames.LaserLook.BurstRungs
	-- a hold plan on the lasers with a look, its beams and its level
	local function hold(look: string, beams: { number }?, level: number): CoordTypes.LayerPlan
		return {
			layer = LAYER.Lasers,
			role = ROLE.Hold,
			order = ORDER.All,
			look = look,
			beams = beams,
			levels = { base = level },
			colours = { base = LaserNames.Colour.Hero },
		}
	end
	local function frameOf(plans: { CoordTypes.LayerPlan }): CoordResolve.LayerOut
		local stage: CoordTypes.Stage = { start = { share = 0, beats = 0 }, lead = { LAYER.Lasers }, plans = plans }
		local pattern: Pattern = {
			name = "union",
			entries = {
				{ section = SECTION.Main, venues = { [ECLIPSE.Id] = { stages = { stage }, reduced = { stage } } } },
			},
			landing = { base = 0, hot = 0 },
		}
		local r = resolverFor(ECLIPSE.Id, { pattern }, counts, orders(counts, ORDER.Rows))
		return (CoordResolve.frame(r, posAt(runOf(SECTION.Main, 1), 0), false) :: CoordResolve.Frame).layers[LAYER.Lasers]
	end
	local function beamsOf(layer: CoordResolve.LayerOut, i: number): string
		local look = layer.looks[layer.lookOf[i]]
		if look == nil then
			return "none"
		end
		return look.shape .. "/" .. (if look.beams ~= nil then table.concat(look.beams, "") else "all")
	end
	local both = frameOf({ hold(fan, { 1, 3 }, 1), hold(fan, { 2, 4 }, 0.6) })
	check(
		beamsOf(both, 1) == fan .. "/1234" and both.level[1] == 1,
		`two lit plans of one figure on a laser draw the union of their beams at the higher level ({beamsOf(both, 1)})`
	)
	local dark = frameOf({ hold(fan, { 1, 3 }, 1), hold(fan, { 2, 4 }, 0) })
	check(beamsOf(dark, 1) == fan .. "/13", `a plan of the figure at level 0 adds no beams ({beamsOf(dark, 1)})`)
	local apart = frameOf({ hold(fan, { 1, 3 }, 1), hold(rungs, nil, 1) })
	check(
		beamsOf(apart, 1) == rungs .. "/all",
		`two figures are never joined (the later at a tie: {beamsOf(apart, 1)})`
	)
end

-- a plan's own start, and a dark heads plan's look ---------------------------------------------------------------------

do
	local counts: { [string]: number } = { [LAYER.Lasers] = 1, [LAYER.Heads] = 1 }
	local lap = 3
	local second: CoordTypes.At = { share = 0, beats = 2 * BAR }
	local fromSection: CoordTypes.LayerPlan = {
		layer = LAYER.Lasers,
		role = ROLE.Lead,
		order = ORDER.All,
		rule = { kind = CoordNames.Rule.Unison },
		grid = { stepBeats = 1, lapBeats = lap },
		levels = { base = 0, hot = 1 },
		colours = { base = LaserNames.Colour.Hero },
		start = { share = 0, beats = 0 },
	}
	local darkHeads: CoordTypes.LayerPlan = {
		layer = LAYER.Heads,
		role = ROLE.Dark,
		levels = { base = 0 },
		colours = { base = LaserNames.Colour.Hero },
		heads = {
			looks = { CoordNames.HeadLook.Meet },
			holdBars = 1,
			move = { kind = CoordNames.Move.Snap, window = { share = 0, beats = 0 } },
		},
	}
	local idle: CoordTypes.LayerPlan = {
		layer = LAYER.Heads,
		role = ROLE.Hold,
		levels = { base = 0.5 },
		colours = { base = LaserNames.Colour.Hero },
	}
	local stages: { CoordTypes.Stage } = {
		{ start = { share = 0, beats = 0 }, lead = { LAYER.Heads }, plans = { idle } },
		{ start = second, lead = { LAYER.Lasers }, plans = { fromSection, darkHeads } },
	}
	local pattern: Pattern = {
		name = "own_start",
		entries = { { section = SECTION.Build, venues = { [ECLIPSE.Id] = { stages = stages, reduced = stages } } } },
		landing = { base = 0, hot = 0 },
	}
	local r = resolverFor(ECLIPSE.Id, { pattern }, counts, orders(counts, ORDER.Rows))
	local build = runOf(SECTION.Build, 1)
	local before = CoordResolve.frame(r, posAt(build, 1), false) :: CoordResolve.Frame
	check(
		not before.layers[LAYER.Lasers].active,
		"a plan whose start lies before its stage's plays only from its stage's start"
	)
	-- the frame's tables are reused: read each frame's fire before the next
	local function firesAt(beat: number): boolean
		return (CoordResolve.frame(r, posAt(build, beat), false) :: CoordResolve.Frame).layers[LAYER.Lasers].fire[1]
	end
	local onSection, onStage = firesAt(3 * lap), firesAt(2 * BAR)
	check(
		onSection and (2 * BAR % lap == 0 or not onStage),
		"a plan with its own start counts its grid from it, not from its stage's start (RISER's iris)"
	)
	local heads = (CoordResolve.frame(r, posAt(build, 2 * BAR), false) :: CoordResolve.Frame).layers[LAYER.Heads]
	check(
		heads.level[1] == 0 and heads.headLook == CoordNames.HeadLook.Meet,
		"a dark heads plan with a look keeps aiming at it, unlit (RISER's black beat at Meet)"
	)
end

-- halves by the order's ranks, and a step table under REDUCE MOTION ------------------------------------------------

do
	local counts: { [string]: number } = { [LAYER.Lasers] = 3, [LAYER.Wash] = 1 }
	local function ref(layer: string, i: number): CoordTypes.FixtureRef
		return { layer = layer, index = i, id = layer .. i }
	end
	-- the first side holds lasers 1 and 3, the second lasers 2 and 3 (3 on the line) and the one wash
	local halvesOrder: CoordTypes.Order = {
		name = ORDER.Halves,
		groups = {
			{ ref(LAYER.Lasers, 1), ref(LAYER.Lasers, 3) },
			{ ref(LAYER.Lasers, 2), ref(LAYER.Lasers, 3), ref(LAYER.Wash, 1) },
		},
	}
	local built = orders(counts, ORDER.Rows)
	built[ORDER.Halves] = halvesOrder
	local sides: CoordTypes.LayerPlan = {
		layer = LAYER.Lasers,
		role = ROLE.Lead,
		order = ORDER.All,
		rule = { kind = CoordNames.Rule.Unison, halves = ORDER.Halves },
		grid = { stepBeats = 1, lapBeats = 1 },
		levels = { base = 0, hot = 1 },
		colours = { base = LaserNames.Colour.Hero },
	}
	local washSupport: CoordTypes.LayerPlan = {
		layer = LAYER.Wash,
		role = ROLE.Support,
		levels = { base = 0, hot = 1 },
		colours = { base = LaserNames.Colour.Hero },
	}
	local wave: { number } = { 0, 0.5, 1, 0.5 }
	local stepped: CoordTypes.LayerPlan = {
		layer = LAYER.Lasers,
		role = ROLE.Lead,
		order = ORDER.All,
		rule = { kind = CoordNames.Rule.Unison },
		grid = { stepBeats = 1, lapBeats = #wave },
		levels = { base = 0.4, hot = 0.6, steps = wave },
		colours = { base = LaserNames.Colour.Hero },
	}
	local stage: CoordTypes.Stage =
		{ start = { share = 0, beats = 0 }, lead = { LAYER.Lasers }, plans = { sides, washSupport } }
	local still: CoordTypes.Stage = { start = { share = 0, beats = 0 }, lead = { LAYER.Lasers }, plans = { stepped } }
	local pattern: Pattern = {
		name = "halves",
		entries = {
			{ section = SECTION.Main, venues = { [ECLIPSE.Id] = { stages = { stage }, reduced = { still } } } },
		},
		landing = { base = 0, hot = 0 },
	}
	local r = resolverFor(ECLIPSE.Id, { pattern }, counts, built)
	local main = runOf(SECTION.Main, 1)
	local sideOk = true
	for beat = 0, 3 do
		local f = CoordResolve.frame(r, posAt(main, beat), false) :: CoordResolve.Frame
		local lasers, wash = f.layers[LAYER.Lasers], f.layers[LAYER.Wash]
		local first = beat % 2 == 0
		sideOk = sideOk
			and lasers.fire[1] == first
			and lasers.fire[2] == not first
			and lasers.fire[3]
			and wash.fire[1] == not first
	end
	check(
		sideOk,
		"halves fire by the halves order's ranks: a layer on one side alone keeps its side, a site on the line fires in both"
	)
	local levels: { number } = {}
	for beat = 0, #wave - 1 do
		local f = CoordResolve.frame(r, posAt(main, beat), true) :: CoordResolve.Frame
		local lasers = f.layers[LAYER.Lasers]
		levels[beat + 1] = if lasers.fire[1] then -1 else lasers.level[1]
	end
	check(
		levels[1] ~= levels[3] and levels[1] >= stepped.levels.base and levels[3] <= (stepped.levels.hot :: number),
		"under REDUCE MOTION a step table still steps (CANOPY's slow wave), and nothing fires"
	)
end

-- the heads' look schedule: a one-off move (RISER's glide, BURST's fly-out) and looks in turn ------------------------

do
	local counts: { [string]: number } = { [LAYER.Heads] = 1 }
	local values = PatternValues.fromKit(Kit)
	-- a pattern's first heads plan at ECLIPSE whose move lands at its own beat (move.land)
	local function oneOff(pattern: Pattern): CoordTypes.HeadPlan
		for _, entry in pattern.entries do
			for _, stage in entry.venues[ECLIPSE.Id].stages do
				for _, plan in stage.plans do
					local heads = plan.heads
					if heads ~= nil and heads.move.land ~= nil then
						return heads
					end
				end
			end
		end
		error("coord_resolve: " .. pattern.name .. " has no one-off head move")
	end
	-- a resolver playing heads alone on a build from the section's start
	local function resolverOf(heads: CoordTypes.HeadPlan): CoordResolve.Resolver
		local plan: CoordTypes.LayerPlan = {
			layer = LAYER.Heads,
			role = ROLE.Hold,
			levels = { base = 1 },
			colours = { base = LaserNames.Colour.Hero },
			heads = heads,
			start = { share = 0, beats = 0 },
		}
		local stages: { CoordTypes.Stage } =
			{ { start = { share = 0, beats = 0 }, lead = { LAYER.Heads }, plans = { plan } } }
		local pattern: Pattern = {
			name = "heads_schedule",
			entries = { { section = SECTION.Build, venues = { [ECLIPSE.Id] = { stages = stages, reduced = stages } } } },
			landing = { base = 0, hot = 0 },
		}
		return resolverFor(ECLIPSE.Id, { pattern }, counts, orders(counts, ORDER.Rows))
	end
	local build = runOf(SECTION.Build, 1)
	local sectionBeats = build.sectionEndBeat - build.sectionStartBeat
	for _, case in
		{
			{ name = "RISER's glide", heads = oneOff(Riser.build(values)) },
			{ name = "BURST's fly-out", heads = oneOff(Burst.build(values)) },
		}
	do
		local heads = case.heads
		local looks = heads.looks
		local landAt = PatternSlot.atBeats(heads.move.land :: CoordTypes.At, sectionBeats)
		local r = resolverOf(heads)
		local ok = landAt > 0 and landAt < sectionBeats
		for beat = 0, sectionBeats - STEP, STEP do
			local layer = (CoordResolve.frame(r, posAt(build, beat), false) :: CoordResolve.Frame).layers[LAYER.Heads]
			if beat < landAt then
				ok = ok
					and layer.headLook == looks[1]
					and layer.headNext == looks[#looks]
					and math.abs(layer.headLandBeat - (build.sectionStartBeat + landAt)) < STEP / 2
					and layer.headWindow == PatternSlot.atBeats(heads.move.window, sectionBeats)
			else
				ok = ok and layer.headLook == looks[#looks] and layer.headNext == nil
			end
		end
		check(
			ok,
			case.name
				.. ": the first look until the one-off move lands on its beat, then the last look held, never a change each bar"
		)
	end
	-- BURST's fly-out in a later stage with no start of its own, on a section that starts later in the track: the move
	-- lands land after its stage's start, as a track beat
	do
		local heads = oneOff(Burst.build(values))
		local looks = heads.looks
		local stageAt = 2 * BAR
		local plan: CoordTypes.LayerPlan = {
			layer = LAYER.Heads,
			role = ROLE.Hold,
			levels = { base = 1 },
			colours = { base = LaserNames.Colour.Hero },
			heads = heads,
		}
		local idle: CoordTypes.LayerPlan = {
			layer = LAYER.Heads,
			role = ROLE.Hold,
			levels = { base = 0 },
			colours = { base = LaserNames.Colour.Hero },
		}
		local stages: { CoordTypes.Stage } = {
			{ start = { share = 0, beats = 0 }, lead = { LAYER.Heads }, plans = { idle } },
			{ start = { share = 0, beats = stageAt }, lead = { LAYER.Heads }, plans = { plan } },
		}
		local pattern: Pattern = {
			name = "heads_later_stage",
			entries = { { section = SECTION.Build, venues = { [ECLIPSE.Id] = { stages = stages, reduced = stages } } } },
			landing = { base = 0, hot = 0 },
		}
		local r = resolverFor(ECLIPSE.Id, { pattern }, counts, orders(counts, ORDER.Rows))
		local offset = PHRASE
		local later = runOf(SECTION.Build, 1)
		later.startBeat, later.endBeat = offset, offset + PHRASE
		later.sectionStartBeat, later.sectionEndBeat = offset, offset + PHRASE
		local landAt = PatternSlot.atBeats(heads.move.land :: CoordTypes.At, PHRASE)
		local ok = stageAt + landAt < PHRASE
		for beat = stageAt, PHRASE - STEP, STEP do
			local layer = (CoordResolve.frame(r, posAt(later, offset + beat), false) :: CoordResolve.Frame).layers[LAYER.Heads]
			if beat < stageAt + landAt then
				ok = ok
					and layer.headLook == looks[1]
					and layer.headNext == looks[#looks]
					and math.abs(layer.headLandBeat - (offset + stageAt + landAt)) < STEP / 2
			else
				ok = ok and layer.headLook == looks[#looks] and layer.headNext == nil
			end
		end
		check(ok, "a one-off move in a later stage lands land after its stage's start, at its track beat")
	end
	-- looks in turn, each held holdBars bars, each move landing on the next look's bar line
	local turn: CoordTypes.HeadPlan = {
		looks = { CoordNames.HeadLook.Columns, CoordNames.HeadLook.Crown },
		holdBars = 1,
		move = { kind = CoordNames.Move.Sweep, window = { share = 0, beats = 1 } },
	}
	local r = resolverOf(turn)
	local ok = true
	for beat = 0, sectionBeats - STEP, STEP do
		local layer = (CoordResolve.frame(r, posAt(build, beat), false) :: CoordResolve.Frame).layers[LAYER.Heads]
		local k = math.floor(beat / BAR)
		ok = ok
			and layer.headLook == turn.looks[k % 2 + 1]
			and layer.headNext == turn.looks[(k + 1) % 2 + 1]
			and layer.headLandBeat == build.sectionStartBeat + (k + 1) * BAR
			and layer.headWindow == 1
	end
	check(ok, "looks in turn: each held its bars, the next move landing on the next look's bar line with its window")
end

-- a real stadium track: item 4's limits --------------------------------------------------------------------------------

do
	local input = LaserVenueInput.stadium(SeoulShowPlan, Kit, STADIUM.Id, warn)
	local host = LaserHost.new(input, Kit, warn)
	local rig = LaserHost.rig(host) :: LaserEngine.Rig
	local key = Kit.Sound.Playlists[STADIUM.Lists.Club][1]
	local analysis: ShowTypes.TrackAnalysis = TrackData[key]
	local engine, map = LaserHost.engine(host, key, analysis)
	assert(engine ~= nil and map ~= nil, "the stadium's first track has an engine")
	local beats: BeatMap.BeatMap = map
	local function timeOf(beat: number): number
		return BeatMap.timeAt(beats, beat) :: number
	end
	local made = SongGrid.fromEngine(engine, {
		BarBeats = BAR,
		PhraseBeats = PHRASE,
		StepBeats = STEP,
	})
	assert(made.ok, "the track's grid")
	local grid = made.value
	local n = #rig.layout.emitters
	local counts: { [string]: number } = { [LAYER.Lasers] = n }
	for _, layer in HELD do
		counts[layer] = 1
	end
	local r = resolverFor(STADIUM.Id, { testPattern }, counts, orders(counts, ORDER.Rows))
	local fires, spans = CoordResolve.laserFires(r, grid, false)
	local quiet = CoordResolve.laserFires(r, grid, true)
	check(#fires > 0 and #spans > 0, `the test pattern fires the lasers over the track ({#fires} onsets)`)
	check(#quiet == 0, "REDUCE MOTION registers no laser onset (item 4: no flashes)")

	local last: { [number]: number } = {}
	local gap = math.huge
	for _, fire in fires do
		local t = timeOf(fire.beat)
		for _, i in fire.emitters do
			if last[i] ~= nil then
				gap = math.min(gap, t - last[i])
			end
			last[i] = t
		end
	end
	check(
		gap >= 1 / Kit.Detail.FLASH_CAP_RATE,
		`no laser fires faster than Kit.Detail.FLASH_CAP_RATE a second (closest {gap} s)`
	)

	local onsets: { ShowTypes.Onset } = {}
	LaserEngine.coordOnsets(rig, fires, timeOf, 1, onsets)
	local requests: { RoomTypes.FlashRequest } = {}
	for _, onset in onsets do
		table.insert(requests, {
			time = onset.time,
			family = RoomNames.RoomFamily.Lasers,
			priority = onset.priority,
			id = onset.id,
			emitters = onset.emitters,
		})
	end
	local plan = FlashGuard.compile(requests, { maxRate = STADIUM.Show.Flash.MaxRate }, false)
	assert(plan.ok, "the flash plan compiles")
	local gate = FlashGuard.gate(plan.value, RoomNames.RoomFamily.Lasers, STADIUM.Show.Flash.Tolerance)
	local refuse = function(_: number): boolean
		return false
	end

	local coord: LaserEngine.Coord = {
		looks = {},
		lookCount = 0,
		lookOf = table.create(n, 0),
		level = table.create(n, 0),
		colour = table.create(n, LaserNames.Colour.Hero),
		fire = table.create(n, false),
		fireTime = table.create(n, 0),
		value = table.create(n, 0),
	}
	local function fill(frame: CoordResolve.Frame)
		local lasers = frame.layers[LAYER.Lasers]
		for i = 1, n do
			coord.level[i], coord.colour[i], coord.fire[i] = lasers.level[i], lasers.colour[i], lasers.fire[i]
			coord.fireTime[i] = if lasers.fire[i] then timeOf(lasers.fireBeat[i]) else 0
		end
	end
	local ctx: LaserEngine.Context =
		{ beat = 0, songTime = 0, reduceMotion = false, force = nil, steady = true, coord = nil }
	local drawn: { [string]: boolean } = {}
	local capped, subset, accepted, refused, sampled, firing = true, true, true, true, 0, 0
	local reducedFlash = false
	for _, fire in fires do
		local beat = fire.beat
		local pos = posAt(runAt(grid, beat), beat)
		local frame = CoordResolve.frame(r, pos, false)
		if frame ~= nil then
			sampled += 1
			ctx.beat, ctx.songTime, ctx.coord, ctx.steady = beat, timeOf(beat), nil, true
			table.clear(drawn)
			local own = LaserEngine.evaluate(engine, ctx, nil)
			for i, list in own.beams do
				for k, b in list do
					if b.lit then
						drawn[i .. ":" .. k] = true
					end
				end
			end
			fill(frame)
			ctx.coord, ctx.steady = coord, false
			local out = LaserEngine.evaluate(engine, ctx, gate)
			capped = capped and out.lit <= rig.cap
			local shown = 0
			for i, list in out.beams do
				for k, b in list do
					if b.lit then
						subset = subset and drawn[i .. ":" .. k] == true
						shown += if b.flash then 1 else 0
					end
				end
			end
			firing += shown
			accepted = accepted and (out.lit == 0 or shown > 0)
			refused = refused and LaserEngine.evaluate(engine, ctx, refuse).lit == 0
			local still = CoordResolve.frame(r, pos, true)
			if still ~= nil then
				fill(still)
				ctx.reduceMotion = true
				for _, list in LaserEngine.evaluate(engine, ctx, gate).beams do
					for _, b in list do
						reducedFlash = reducedFlash or (b.lit and b.flash)
					end
				end
				ctx.reduceMotion = false
			end
		end
		if sampled >= 64 then
			break
		end
	end
	check(sampled > 0 and firing > 0, `the coordination frames light fired beams ({firing} over {sampled} fires)`)
	check(accepted, "every fire the frames show is an onset the flash plan accepts (LaserEngine.coordOnsets)")
	check(refused, "a gate that accepts no onset shows no fired laser (catches a fire past the flash gate)")
	check(capped, `the coordination frames never light past the rig's beam cap ({rig.cap})`)
	check(
		subset,
		"every beam the coordination layer lights is one the engine's own frame draws (clearance and aim spans held)"
	)
	check(not reducedFlash, "REDUCE MOTION shows no flash on any laser")

	-- two looks on disjoint lasers compose: each drawn on its own lasers, the second never wiping the first
	local keysOf: { string } = {}
	for memberKey in rig.members do
		table.insert(keysOf, memberKey)
	end
	table.sort(keysOf)
	local function litSet(out: LaserEngine.Out): { [number]: boolean }
		local set: { [number]: boolean } = {}
		for i, list in out.beams do
			for _, b in list do
				if b.lit then
					set[i] = true
				end
			end
		end
		return set
	end
	local composed, tried = true, 0
	for _, a in keysOf do
		for _, b in keysOf do
			local ma, mb = rig.members[a], rig.members[b]
			if a < b and tried < 4 and #ma.members >= 2 and #mb.members >= 2 then
				tried += 1
				for i = 1, n do
					coord.level[i], coord.fire[i], coord.lookOf[i] = 1, false, 0
				end
				for k, i in ma.members do
					coord.lookOf[i] = if k % 2 == 1 then 1 else 0
				end
				for _, i in mb.members do
					coord.lookOf[i] = if coord.lookOf[i] == 0 then 2 else coord.lookOf[i]
				end
				coord.looks = { { shape = ma.shape, beams = nil }, { shape = mb.shape, beams = nil } }
				ctx.beat, ctx.songTime, ctx.coord, ctx.steady = fires[1].beat, timeOf(fires[1].beat), coord, false
				coord.lookCount = 1
				local alone = litSet(LaserEngine.evaluate(engine, ctx, gate))
				coord.lookCount = 2
				local both = litSet(LaserEngine.evaluate(engine, ctx, gate))
				for i in alone do
					composed = composed and both[i] == true and coord.lookOf[i] == 1
				end
				for i in both do
					composed = composed and coord.lookOf[i] ~= 0
				end
			end
		end
	end
	check(
		tried > 0 and composed,
		"two looks on disjoint lasers compose: each lights only its own lasers, the second never wipes the first"
	)
end

print(`INFO warnings: {#warnings}`)
print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("coord_resolve: " .. failed .. " failed")
end
