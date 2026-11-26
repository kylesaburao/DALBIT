--!strict
-- SongGrid: the one song read every fixture type of the coordination layer follows (brief 85 item 1; round 2 item 11:
-- the shared read only, today's head scenes, cone looks, strobes and halo keep their own cue paths until a pattern takes
-- their section over). It composes the owners and copies none of them: the bars and sections are the lasers' section map
-- (Show/Laser/SectionMap, the one LaserHost's engine holds), each bar's kind is LaserScore.phaseOf's, and a frame's beat
-- and period are Show/Beat's sample, so there is one drop downbeat for the whole rig.
--
-- A bar's kind is phaseOf's, except that a quiet main bar (phaseOf calm, the map's label main) stays main: the map's
-- quiet flag picks the lasers' calm set inside a main, it does not end the main, so a main's phrases count through it.
-- A section is a stretch of bars of one kind that the map keeps in one analysis section (a build or drop: of one kind,
-- a drop ending where the map starts the next drop downbeat).
--
-- A track's runs (CoordTypes.SongRun) tile its bars, cut on bar lines, by precedence, highest first:
--   1. the outro: the track's last phrase (Kit.ClubLife.PhraseBeats, counted in bars, never past the pickup) plays
--      CoordNames.Section.Outro, reversed, whatever the map names there; a section the outro line falls inside is cut on
--      it, and a build or drop that would start inside it does not play;
--   2. builds, drops and rests always play, one run each, whatever their length;
--   3. phrases count from a section's first bar; an intro, main or calm (breakdown) section shorter than a phrase (as
--      cut at the outro line) is one run with held true (the look before it holds, or the base look when there is
--      none), and a section's leftover bars past its last whole phrase carry on the run of the phrase before them to
--      the section line. A phrase run's number counts among the runs of its pattern slot: a main's odd phrases are one
--      slot and its even phrases the other, any other section's phrases one slot.
-- Between (the pickup before the first downbeat) is one run of CoordNames.Section.Between, held false: the pattern
-- layer holds the outro's last frame on it. afterBuild is true on a section's first run when a build ends on its line.
--
-- API:
--   SongGrid.build(map, params) -> Outcome<Grid>
--     the frozen runs of a track's SectionMap.Map; InvalidInput for a map with no bar, a BarBeats or PhraseBeats that
--     isn't a whole positive number of beats (PhraseBeats whole bars too) or a StepBeats that isn't positive and finite
--   SongGrid.fromEngine(engine, params) -> Outcome<Grid>
--     the same over the section map's parts the laser engine holds (LaserHost's engine: bars, barStarts, endBeat and
--     trackKey, the very bar tables of the map LaserPlan compiled), so the grid and the lasers read one map
--   SongGrid.newPos() -> SongPos
--     a zeroed frame record for at to fill
--   SongGrid.at(grid, sample, out) -> boolean
--     fills out at the beat of a Beat.sample (its beat, bar, beat in bar and period): the run holding it (and the run after
--     it, nextRun), the beats and finest steps since the run's start; false with out.run nil off the track's bars.
--     Allocates nothing
-- Params: Kit.ClubLife.BarBeats and PhraseBeats, Kit.ShowCoord.Grid.StepBeats.
-- Pure: no Roblox API, no Kit. Test (its package): studio/club/tests/show/coord_songgrid.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.SongGrid. Mirror of studio/club/client/Show/Coord/SongGrid.luau.
local BeatMap = require("../BeatMap")
local CoordNames = require("./CoordNames")
local CoordTypes = require("./CoordTypes")
local LaserScore = require("../Laser/LaserScore")
local RoomTypes = require("../RoomTypes")
local SectionMap = require("../Laser/SectionMap")
local ShowNames = require("../ShowNames")
local ShowTypes = require("../ShowTypes")

type Outcome<T> = ShowTypes.Outcome<T>
type Section = CoordNames.Section
type SongRun = CoordTypes.SongRun
type SongPos = CoordTypes.SongPos
type Bar = SectionMap.Bar

-- Kit.ClubLife.BarBeats and PhraseBeats, Kit.ShowCoord.Grid.StepBeats
export type Params = { BarBeats: number, PhraseBeats: number, StepBeats: number }

-- a track's runs in time order, with their start beats for a binary search, over the map they came from
export type Grid = { map: SectionMap.Map, runs: { SongRun }, starts: { number }, params: Params }

-- the parts of a section map a laser engine holds (LaserDraw.Engine's fields of these names)
export type MapParts = { trackKey: string, bars: { Bar }, barStarts: { number }, endBeat: number }

local SECTION = CoordNames.Section
local LABEL = ShowNames.SectionLabel

local SongGrid = {}

local function invalid(): Outcome<Grid>
	return { ok = false, reason = ShowNames.Reason.InvalidInput }
end

local function wholeBeats(x: number): boolean
	return BeatMap.isFinite(x) and x >= 1 and x == math.floor(x)
end

local function validParams(p: Params): boolean
	return wholeBeats(p.BarBeats)
		and wholeBeats(p.PhraseBeats)
		and p.PhraseBeats % p.BarBeats == 0
		and BeatMap.isFinite(p.StepBeats)
		and p.StepBeats > 0
end

-- a bar's kind (the header)
local function kindOf(bar: Bar): Section
	local phase: Section = LaserScore.phaseOf(bar)
	if phase == SECTION.Calm and bar.label == LABEL.Main then
		return SECTION.Main
	end
	return phase
end

-- whether a section starts at bar i (i > 1), given the kinds
local function startsSection(bars: { Bar }, kinds: { Section }, i: number): boolean
	local kind = kinds[i]
	if kind ~= kinds[i - 1] then
		return true
	elseif kind == SECTION.Drop then
		return bars[i].dropStart
	elseif kind == SECTION.Build then
		return false
	end
	return bars[i].section ~= bars[i - 1].section
end

local function newRun(
	bars: { Bar },
	a: number,
	b: number,
	section: Section,
	sectionFrom: number,
	sectionTo: number
): SongRun
	return {
		section = section,
		sectionIndex = bars[a].section,
		phrase = 1,
		run = 1,
		startBeat = bars[a].startBeat,
		endBeat = bars[b].endBeat,
		sectionStartBeat = bars[sectionFrom].startBeat,
		sectionEndBeat = bars[sectionTo].endBeat,
		reversed = false,
		held = false,
		afterBuild = false,
	}
end

-- whether a section of this kind is cut into phrases (and held when shorter than one)
local function isPhrased(kind: Section): boolean
	return kind == SECTION.Intro or kind == SECTION.Main or kind == SECTION.Calm
end

-- bars a .. b, one section of kind, as runs
local function sectionRuns(
	bars: { Bar },
	kinds: { Section },
	a: number,
	b: number,
	phraseBars: number,
	out: { SongRun }
)
	local kind: Section = kinds[a]
	local phrased = isPhrased(kind)
	local afterBuild = a > 1 and kinds[a - 1] == SECTION.Build
	local phrases = (b - a + 1) // phraseBars
	if not phrased or phrases == 0 then
		local run = newRun(bars, a, b, kind, a, b)
		run.held = phrased
		run.afterBuild = afterBuild
		table.insert(out, run)
		return
	end
	for p = 1, phrases do
		local from = a + (p - 1) * phraseBars
		local to = if p == phrases then b else from + phraseBars - 1
		local run = newRun(bars, from, to, kind, a, b)
		run.phrase = p
		run.run = if kind == SECTION.Main then (p + 1) // 2 else p
		run.afterBuild = p == 1 and afterBuild
		table.insert(out, run)
	end
end

-- the first bar of the outro: the last phrase's bars, never the pickup; #bars + 1 when no bar is past the pickup
local function outroBar(bars: { Bar }, phraseBars: number): number
	local first = #bars + 1
	for i, bar in bars do
		if bar.number > 0 then
			first = i
			break
		end
	end
	return math.max(#bars - phraseBars + 1, first)
end

function SongGrid.build(map: SectionMap.Map, params: Params): Outcome<Grid>
	local bars = map.bars
	if #bars == 0 or not validParams(params) then
		return invalid()
	end
	local phraseBars = params.PhraseBeats // params.BarBeats
	local outro = outroBar(bars, phraseBars)
	local kinds: { Section } = table.create(#bars)
	for i, bar in bars do
		kinds[i] = kindOf(bar)
	end
	local runs: { SongRun } = {}
	local from = 1
	for i = 2, outro do
		if i == outro or startsSection(bars, kinds, i) then
			sectionRuns(bars, kinds, from, i - 1, phraseBars, runs)
			from = i
		end
	end
	if outro <= #bars then
		local run = newRun(bars, outro, #bars, SECTION.Outro, outro, #bars)
		run.reversed = true
		table.insert(runs, run)
	end
	local starts: { number } = table.create(#runs)
	for i, run in runs do
		starts[i] = run.startBeat
		table.freeze(run)
	end
	local grid: Grid = {
		map = map,
		runs = table.freeze(runs),
		starts = table.freeze(starts),
		params = table.freeze(table.clone(params)),
	}
	return { ok = true, value = table.freeze(grid) }
end

function SongGrid.fromEngine(engine: MapParts, params: Params): Outcome<Grid>
	local dropBeats: { number } = {}
	for _, bar in engine.bars do
		if bar.dropStart then
			table.insert(dropBeats, bar.startBeat)
		end
	end
	local map: SectionMap.Map = table.freeze({
		trackKey = engine.trackKey,
		bars = engine.bars,
		starts = engine.barStarts,
		endBeat = engine.endBeat,
		dropBeats = table.freeze(dropBeats),
	})
	return SongGrid.build(map, params)
end

function SongGrid.newPos(): SongPos
	return { beat = 0, bar = 0, beatInBar = 0, step = 0, beatsIn = 0, period = 0, run = nil, nextRun = nil }
end

function SongGrid.at(grid: Grid, sample: RoomTypes.BeatSample, out: SongPos): boolean
	local beat = sample.beat
	out.beat = beat
	out.bar = sample.bar
	out.beatInBar = sample.beatInBar
	out.period = sample.period
	out.step = 0
	out.beatsIn = 0
	out.run, out.nextRun = nil, nil
	if not BeatMap.isFinite(beat) or beat >= grid.map.endBeat then
		return false
	end
	local k = BeatMap.bisectRight(grid.starts, beat)
	if k == 0 then
		return false
	end
	local run = grid.runs[k]
	out.run, out.nextRun = run, grid.runs[k + 1]
	out.beatsIn = beat - run.startBeat
	out.step = math.floor(out.beatsIn / grid.params.StepBeats)
	return true
end

return table.freeze(SongGrid)
