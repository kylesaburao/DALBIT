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
local CoordOracle = require("./CoordOracle")
local CoordOracleRig = require("./CoordOracleRig")
local Data = require("../../../services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordData")
local Read = require("./CoordHarnessEclipseRead")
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
-- a frame's report line: at most this many frames listed
local LIST_MAX = 6

export type Run = {
	world: World.World,
	census: Read.Census,
	shots: { Read.Shot },
}
export type RunOpts = { calm: boolean, reversed: boolean? }
-- one family's evidence: how many frames failed, their count of fixtures at worst, the first and last failing times
export type Evidence = { family: string, frames: number, worst: number, first: number?, last: number?, note: string? }
export type Check = { name: string, ok: boolean, evidence: { Evidence }, detail: string? }

local beats = assert(BeatMap.fromAnalysis(TrackData[TRACK]).value, TRACK .. ": its beat map")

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

function CoordHarnessEclipseCases.window(h: World.Harness, case: string, reduce: boolean): ({ Read.Sample }, Read.RecipeCensus)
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
	print((if check.ok then "PASS " else "FAIL ") .. check.name .. (if check.detail ~= nil then ": " .. check.detail else ""))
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
		(if check.ok then "FAIL control, the check passed where it must fail: " else "PASS control, the check fails as it must: ")
			.. check.name
			.. (if check.detail ~= nil then ": " .. check.detail else "")
	)
	for _, e in check.evidence do
		if e.frames > 0 or e.note ~= nil then
			print(string.format("  info family=%s frames=%d worst=%d first=%ss last=%ss%s", e.family, e.frames, e.worst, timeText(e.first), timeText(e.last), if e.note ~= nil then " " .. e.note else ""))
		end
	end
	return not check.ok
end

CoordHarnessEclipseCases.TRACK = TRACK
CoordHarnessEclipseCases.Case = Data.Case
CoordHarnessEclipseCases.LIST_MAX = LIST_MAX

return table.freeze(CoordHarnessEclipseCases)
