--!strict
-- CoordHarnessEclipseCases: the ECLIPSE harness's windows, its spec oracle and its reports, for the coord_harness_eclipse
-- suites. Not a suite.
-- The track is ECLIPSE's committed recipe track (PlayKitRecipeCoordData.Venues.eclipse: EclipseIndustrialHeartbeat), the
-- one real ECLIPSE track whose sections play all six patterns (RUNWAY, CAROUSEL, KICK WAVE, CANOPY, RISER and BURST); its
-- windows are the recipe data's case times (computed from SongGrid on the track's analysis and rechecked by
-- coord_play_recipe.luau), never a fixed length.
--   CoordHarnessEclipseCases.TRACK, .Case (PlayKitRecipeCoordData.Case), .data(case) -> the case's times
--   CoordHarnessEclipseCases.run(h, from, to, opts) -> Run      a fresh world played over song seconds from..to
--     opts: calm (REDUCE MOTION), reversed (the scripts' handlers in reverse connection order)
--   CoordHarnessEclipseCases.window(h, case, reduce) -> ({ Sample }, RecipeCensus)
--     the recipe sampler's samples (CoordHarnessEclipseRead.samples) over the case's window: from its seek (seekS) to its
--     end (endS; RiserBurst: two beats past the drop's downbeat), for calibrating PlayKitRecipeCoordRules against the
--     harness's known traces
--   CoordHarnessEclipseCases.songRuns(Kit) -> { SongSpan }   the track's SongGrid runs in song seconds, each with the
--     pattern its slot picks (CoordPatterns over PatternValues.fromKit, PatternSlot.pick; nil: none) and held
--   CoordHarnessEclipseCases.segment(runs, k, Kit) -> Segment   the whole-track pass's segment k of SEGMENTS: from the run
--     line nearest (k - 1) / SEGMENTS of the track to the one nearest k / SEGMENTS (the track's end for the last), its seek
--     LEAD_BARS bars before its start (an unjudged lead-in)
--   CoordHarnessEclipseCases.tick(beats, startS, t) -> number   the 32nd note (CoordOracle's tick) of song second t from
--     a pattern started at startS, on the track's beat map
--   CoordHarnessEclipseCases.startBefore(dropS, pattern) -> number   the song second a pattern that ends on the drop
--     (RISER: its cycle the build's last bars) starts, so its ticks count to the drop's downbeat
--   CoordHarnessEclipseCases.expected(pattern, tick, reduced, variant?) -> CoordOracle.State   the spec's state (the
--     rig's pattern attribute and variant names mapped to CoordOracle's)
--   CoordHarnessEclipseCases.oracleIds(census) -> { [family]: { string? } }   each census fixture's oracle id (lasers:
--     their laser's emitter id; heads H<n>; strobes Strobe<deg>, pars Par<deg>; LED panels none)
--   CoordHarnessEclipseCases.report(check) -> boolean   prints a named check's PASS or FAIL line with its per-family
--     evidence (counts, the first and last frame times) and returns whether it passed
--   CoordHarnessEclipseCases.control(check) -> boolean   a control that must fail (the check sees the fault it names
--     where the spec itself has it): prints PASS when the check failed, with its evidence, and returns whether it failed
local BeatMap = require("../../client/Show/BeatMap")
local CoordPatterns = require("../../client/Show/Coord/CoordPatterns")
local CoordOracle = require("./CoordOracle")
local CoordOracleRig = require("./CoordOracleRig")
local Data = require("../../../services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordData")
local PatternSlot = require("../../client/Show/Coord/PatternSlot")
local PatternValues = require("../../client/Show/Coord/Patterns/PatternValues")
local Read = require("./CoordHarnessEclipseRead")
local SectionMap = require("../../client/Show/Laser/SectionMap")
local SongGrid = require("../../client/Show/Coord/SongGrid")
local TrackData = require("../../client/Show/TrackData")
local World = require("./CoordHarnessEclipseWorld")

local CoordHarnessEclipseCases = {}

local VENUE = "eclipse"
local DATA = Data.Venues[VENUE]
local TRACK: string = DATA.track
local FAM = Read.Fam
-- the rig's pattern names (CoordVenue's attribute) that CoordOracle spells otherwise, and the variants' modes
local ORACLE_PATTERN: { [string]: string } = table.freeze({ kick_wave = CoordOracle.Pattern.KickWave })
local VARIANT_MODE: { [string]: number } =
	table.freeze({ ROUND = 0, MIRROR = 1, OPPOSITES = 2, OUT = 0, BOUNCE = 1, SIDES = 2 })
-- the oracle's ids: a head's prefix before its build number, a strobe's and a par's before its plan angle
local HEAD_ID, STROBE_ID, PAR_ID = "H", "Strobe", "Par"
local ANGLE = "%g"
local DIGITS = "%d+"
-- RiserBurst's window runs this many beats past the drop's downbeat (the hit and BURST's next stage)
local PAST_DROP_BEATS = 2
-- the whole track's pass: its segments (one suite each, under the test budget) and each one's unjudged lead-in, in bars
local SEGMENTS = 5
local LEAD_BARS = 1
-- a frame's report line: at most this many frames listed
local LIST_MAX = 6

export type Run = {
	world: World.World,
	census: Read.Census,
	shots: { Read.Shot },
}
export type RunOpts = { calm: boolean, reversed: boolean? }
-- one SongGrid run in song seconds: the pattern its slot picks (nil: none), and whether it holds the look before it
export type SongSpan = { startS: number, endS: number, pattern: string?, held: boolean, section: string }
-- one of the track's segments: the seek (a lead-in before its first run line), and its judged span on run lines
export type Segment = { seekS: number, fromS: number, toS: number }
-- one family's evidence: how many frames failed, their count of fixtures at worst, the first and last failing times
export type Evidence = { family: string, frames: number, worst: number, first: number?, last: number?, note: string? }
export type Check = { name: string, ok: boolean, evidence: { Evidence }, detail: string? }

local beatMap = BeatMap.fromAnalysis(TrackData[TRACK])
if not beatMap.ok then
	error(TRACK .. ": its beat map")
end
local beats = beatMap.value

function CoordHarnessEclipseCases.data(case: string): Data.Case
	return assert(DATA.cases[case], case)
end

function CoordHarnessEclipseCases.run(h: World.Harness, from: number, to: number, opts: RunOpts): Run
	local world = World.world(h, { track = TRACK, calm = opts.calm })
	local census = Read.census(world, h.Kit)
	local dt = h.mock.DT
	local shots = Read.run(h, world, math.floor(from / dt), math.ceil(to / dt), census, opts.reversed)
	return { world = world, census = census, shots = shots }
end

-- the track's SongGrid runs in song seconds, each with its pattern (the rig's real patterns: CoordPatterns over
-- PatternValues.fromKit, PatternSlot.pick)
function CoordHarnessEclipseCases.songRuns(Kit: any): { SongSpan }
	local analysis = TrackData[TRACK]
	local map = SectionMap.compile(analysis, Kit.LaserEngine.Sections)
	assert(map.ok, TRACK .. ": its section map")
	local params = {
		BarBeats = Kit.ClubLife.BarBeats,
		PhraseBeats = Kit.ClubLife.PhraseBeats,
		StepBeats = Kit.ShowCoord.Grid.StepBeats,
	}
	local grid = SongGrid.build(map.value, params)
	assert(grid.ok, TRACK .. ": its song grid")
	local patterns = CoordPatterns.build(PatternValues.fromKit(Kit), function(message: string)
		error("a pattern was refused: " .. message)
	end)
	local out: { SongSpan } = {}
	for _, run in grid.value.runs do
		local pattern = PatternSlot.pick(patterns, run)
		table.insert(out, {
			startS = assert(BeatMap.timeAt(beats, run.startBeat), "a run's start"),
			endS = BeatMap.timeAt(beats, run.endBeat) or TrackData[TRACK].duration,
			pattern = if pattern ~= nil then pattern.name else nil,
			held = run.held,
			section = run.section :: string,
		})
	end
	return out
end

-- segment k of SEGMENTS: from the run line nearest k - 1 shares of the track to the one nearest k shares (the track's
-- end for the last), seeking LEAD_BARS bars before its start
function CoordHarnessEclipseCases.segment(runs: { SongSpan }, k: number, Kit: any): Segment
	local duration = TrackData[TRACK].duration
	local function lineNear(t: number): number
		local best = runs[1].startS
		for _, r in runs do
			if math.abs(r.startS - t) < math.abs(best - t) then
				best = r.startS
			end
		end
		return best
	end
	local fromS = if k == 1 then 0 else lineNear(duration * (k - 1) / SEGMENTS)
	local toS = if k == SEGMENTS then duration else lineNear(duration * k / SEGMENTS)
	local b = assert(BeatMap.beatAt(beats, fromS), "a beat at the segment's start") - LEAD_BARS * Kit.ClubLife.BarBeats
	local seekS = if b > 0 then BeatMap.timeAt(beats, b) or 0 else 0
	return { seekS = math.min(seekS, fromS), fromS = fromS, toS = toS }
end

function CoordHarnessEclipseCases.window(
	h: World.Harness,
	case: string,
	reduce: boolean
): ({ Read.Sample }, Read.RecipeCensus)
	local c = CoordHarnessEclipseCases.data(case)
	local to = if c.dropS ~= nil then c.dropS + PAST_DROP_BEATS * c.beatS else c.endS
	local run = CoordHarnessEclipseCases.run(h, c.seekS, to, { calm = reduce })
	return Read.samples(run.census, run.shots, reduce)
end

function CoordHarnessEclipseCases.tick(startS: number, t: number): number
	local b0 = assert(BeatMap.beatAt(beats, startS), "a beat at the pattern's start")
	local b = assert(BeatMap.beatAt(beats, t), "a beat at the frame")
	return math.floor((b - b0) * CoordOracle.TICKS_PER_BEAT + 1e-6)
end

function CoordHarnessEclipseCases.startBefore(dropS: number, pattern: string): number
	local ticks = CoordOracle.cycle(ORACLE_PATTERN[pattern] or pattern, CoordOracleRig[VENUE])
	local b = assert(BeatMap.beatAt(beats, dropS), "a beat at the drop") - ticks / CoordOracle.TICKS_PER_BEAT
	return assert(BeatMap.timeAt(beats, b), "a time at the pattern's start")
end

function CoordHarnessEclipseCases.expected(
	pattern: string,
	tick: number,
	reduced: boolean,
	variant: string?
): CoordOracle.State
	local name = ORACLE_PATTERN[pattern] or pattern
	local mode = if variant ~= nil then VARIANT_MODE[variant] else nil
	local v = if mode ~= nil then { mode = mode, reverse = false } else nil
	return CoordOracle.state(CoordOracleRig[VENUE], name, tick, reduced, v)
end

function CoordHarnessEclipseCases.oracleIds(c: Read.Census, Plan: any): { [string]: { string? } }
	local out: { [string]: { string? } } = {}
	local lasers: { string? } = {}
	for k, id in c.ids[FAM.Lasers] do
		lasers[k] = string.match(id, "^[^/]+")
	end
	local heads: { string? } = {}
	for k, id in c.ids[FAM.Heads] do
		local n = string.match(id, DIGITS)
		heads[k] = if n ~= nil then HEAD_ID .. n else nil
	end
	local strobes: { string? } = {}
	local angles = table.clone(Plan.HALO_OUTER_STROBES)
	table.move(Plan.HALO_INNER_STROBES, 1, #Plan.HALO_INNER_STROBES, #angles + 1, angles)
	for k, deg in angles do
		strobes[k] = STROBE_ID .. string.format(ANGLE, deg)
	end
	local pars: { string? } = {}
	for k, deg in Plan.WASH_PARS do
		pars[k] = PAR_ID .. string.format(ANGLE, deg)
	end
	out[FAM.Lasers], out[FAM.Heads], out[FAM.Strobes], out[FAM.Pars], out[FAM.Led] = lasers, heads, strobes, pars, {}
	return out
end

-- a family's evidence from its failing frames: (t, count) pairs in time order
function CoordHarnessEclipseCases.evidence(family: string, fails: { { number } }, note: string?): Evidence
	local worst = 0
	for _, f in fails do
		worst = math.max(worst, f[2])
	end
	return {
		family = family,
		frames = #fails,
		worst = worst,
		first = if #fails > 0 then fails[1][1] else nil,
		last = if #fails > 0 then fails[#fails][1] else nil,
		note = note,
	}
end

local function timeText(t: number?): string
	return if t ~= nil then string.format("%.3f", t) else "-"
end

function CoordHarnessEclipseCases.report(check: Check): boolean
	print(
		(if check.ok then "PASS " else "FAIL ")
			.. check.name
			.. (if check.detail ~= nil then ": " .. check.detail else "")
	)
	for _, e in check.evidence do
		if e.frames > 0 or e.note ~= nil then
			print(
				string.format(
					"  %s family=%s frames=%d worst=%d first=%ss last=%ss%s",
					if check.ok then "info" else "evidence",
					e.family,
					e.frames,
					e.worst,
					timeText(e.first),
					timeText(e.last),
					if e.note ~= nil then " " .. e.note else ""
				)
			)
		end
	end
	return check.ok
end

function CoordHarnessEclipseCases.control(check: Check): boolean
	print(
		(
			if check.ok
				then "FAIL control, the check passed where it must fail: "
				else "PASS control, the check fails as it must: "
		)
			.. check.name
			.. (if check.detail ~= nil then ": " .. check.detail else "")
	)
	for _, e in check.evidence do
		if e.frames > 0 or e.note ~= nil then
			print(
				string.format(
					"  info family=%s frames=%d worst=%d first=%ss last=%ss%s",
					e.family,
					e.frames,
					e.worst,
					timeText(e.first),
					timeText(e.last),
					if e.note ~= nil then " " .. e.note else ""
				)
			)
		end
	end
	return not check.ok
end

CoordHarnessEclipseCases.TRACK = TRACK
CoordHarnessEclipseCases.Case = Data.Case
CoordHarnessEclipseCases.LIST_MAX = LIST_MAX
CoordHarnessEclipseCases.SEGMENTS = SEGMENTS

return table.freeze(CoordHarnessEclipseCases)
