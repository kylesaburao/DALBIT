--!strict
-- The laser engine suites' shared setup (studio/club/tests/show/laser_engine.luau, laser_engine_fire.luau and
-- laser_engine_named.luau): each venue's engine rig as the game builds it (the stadium's through LaserVenueInput.stadium
-- on the real SeoulShowPlan and Kit, ECLIPSE's from the shapes fixture's "ECLIPSE built" case) with its sampled tracks
-- (fixtures/sampletracks.luau), and compile, which compiles one of a venue's tracks to a fresh engine each call (a suite
-- never shares an engine between its sections). Not a suite.
--   require("./fixtures/laserengine")(kitSrc, stubsSrc) -> Setup
--     Kit, Plan                      what the suite's KitShim call gives
--     ENGINE, TUNING                 Kit.LaserEngine and its Engine tuning
--     BAR_BEATS, STEP_BEATS          a bar's beats, and the checks' sample step in beats (a fast chase step)
--     SNAP                           Kit.LaserEngine.Shapes.Room.Snap
--     warn, warned                   the warning sink the rigs are built with, and its counts by reason
--     VENUES                         the stadium's, then ECLIPSE's: id, name, rig and sampled track keys
--     ROOF, ONE_BEAM                 the venue level's roof shapes and one-beam shapes, by name
--     compile(venue, key)            a venue's track compiled to a fresh engine
--     isBarStart(engine, beat), stepAt(engine, beat)   an engine's bar lines and its step at a beat
--     named(list)                    a failing list's text for a check's line
--     planOf(engine, timeOf)         the flash guard's plan of an engine's laser onsets over its whole track
local BeatMap = require("../../../client/Show/BeatMap")
local CueMaps = require("../../../client/CueMaps")
local FlashGuard = require("../../../client/Show/FlashGuard")
local LaserDraw = require("../../../client/Show/Laser/LaserDraw")
local LaserEngine = require("../../../client/Show/Laser/LaserEngine")
local LaserSnapShapes = require("../../../client/Show/Laser/LaserSnapShapes")
local LaserVenueInput = require("../../../client/Show/Laser/LaserVenueInput")
local LaserVenueShapes = require("../../../client/Show/Laser/LaserVenueShapes")
local RigTypes = require("../../../client/RigTypes")
local RoomNames = require("../../../client/Show/RoomNames")
local RoomTypes = require("../../../client/Show/RoomTypes")
local SeoulShowPlan = require("../../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local Shapes = require("./lasershapes")
local ShowTypes = require("../../../client/Show/ShowTypes")
local TrackCues = require("../../../client/Show/TrackCues")
local SampleTracks = require("./sampletracks")
local TrackData = require("../../../client/Show/TrackData")

type Engine = LaserEngine.Engine
type Rig = LaserEngine.Rig

export type Venue = { id: string, name: string, rig: Rig, keys: { string } }
-- a Kit.ShowVenues entry's fields read here
type KitVenue = { Id: string, Lists: { Club: string, Hard: string } }
export type Setup = {
	Kit: any,
	Plan: any,
	ENGINE: any,
	TUNING: LaserDraw.Tuning,
	BAR_BEATS: number,
	STEP_BEATS: number,
	SNAP: LaserSnapShapes.Tuning,
	warn: (reason: string, detail: string?) -> (),
	warned: { [string]: number },
	VENUES: { Venue },
	ROOF: { [string]: boolean },
	ONE_BEAM: { [string]: boolean },
	compile: (venue: Venue, key: string) -> Engine,
	isBarStart: (engine: Engine, beat: number) -> boolean,
	stepAt: (engine: Engine, beat: number) -> LaserDraw.Step?,
	named: (list: { string }) -> string,
	planOf: (engine: Engine, timeOf: (beat: number) -> number) -> ShowTypes.Outcome<RoomTypes.FlashPlan>,
}

return function(kitSrc: string, stubsSrc: string): Setup
	local Kit, Plan = require("../../KitShim")(kitSrc, stubsSrc)
	local ENGINE = Kit.LaserEngine
	local TUNING: LaserDraw.Tuning = ENGINE.Engine
	local BAR_BEATS: number = ENGINE.Sections.BarBeats
	-- the checks' sample step in beats: item 27's fast chase step (a share of a bar), the finest step a shape moves on
	local STEP_BEATS: number = ENGINE.Score.ChaseStep.Fast * BAR_BEATS
	local SNAP: LaserSnapShapes.Tuning = ENGINE.Shapes.Room.Snap
	local warned: { [string]: number } = {}
	local function warn(reason: string, detail: string?)
		warned[reason] = (warned[reason] or 0) + 1
		local _ = detail
	end

	-- each venue's case from the shapes fixture: today's live sets, real emitters, the fixture's anchors
	local CASES: { [string]: Shapes.Case } = {}
	for _, case in Shapes.cases(Kit, Plan, warn) do
		CASES[case.name] = case
	end

	local function rigInput(venue: KitVenue, case: Shapes.Case, anchors: RigTypes.Anchors): LaserEngine.RigInput
		local layout = case.build()
		return {
			venue = venue.Id,
			emitters = layout.emitters,
			anchors = anchors,
			rig = layout.rig,
			names = Kit.LaserRigNames,
			spans = case.spans,
			shapes = ENGINE.Shapes,
			tuning = TUNING,
			barBeats = BAR_BEATS,
			warn = warn,
		}
	end

	local function rigOf(name: string, input: LaserEngine.RigInput): Rig
		local outcome = LaserEngine.rig(input)
		assert(outcome.ok, "the engine refused the venue " .. name)
		return outcome.value
	end

	-- the sample of the venue's tracks (SampleTracks), in list order
	local function tracksOf(venue: KitVenue): { string }
		local keys = {}
		for _, list in { Kit.Sound.Playlists[venue.Lists.Club], Kit.Sound.Party[venue.Lists.Hard] } do
			for _, key in list do
				if TrackData[key] ~= nil then
					table.insert(keys, key)
				end
			end
		end
		return SampleTracks.take(keys)
	end

	-- the stadium's name in the checks' lines
	local STADIUM_NAME = "stadium today"
	local VENUES: { Venue } = {}
	do
		local stadium, eclipse = Kit.ShowVenues.hanmadang, Kit.ShowVenues.eclipse
		local eCase = CASES["ECLIPSE built"]
		local eAnchors = eCase.build().anchors
		local sRig = rigOf(STADIUM_NAME, LaserVenueInput.stadium(SeoulShowPlan, Kit, stadium.Id, warn))
		local eRig = rigOf(eCase.name, rigInput(eclipse, eCase, eAnchors))
		table.insert(VENUES, { id = stadium.Id, name = STADIUM_NAME, rig = sRig, keys = tracksOf(stadium) })
		table.insert(VENUES, { id = eclipse.Id, name = eCase.name, rig = eRig, keys = tracksOf(eclipse) })
	end

	local function named(list: { string }): string
		return if #list == 0 then "" else " (" .. table.concat(list, "; ") .. ")"
	end

	local ROOF: { [string]: boolean }, ONE_BEAM: { [string]: boolean } = {}, {}
	for shape in LaserVenueShapes.Roof do
		ROOF[shape] = true
	end
	for shape in LaserVenueShapes.OneBeam do
		ONE_BEAM[shape] = true
	end

	local CUE_PARAMS = CueMaps.params(Kit.ClubLife.Show.Cues)

	local function compile(venue: Venue, key: string): Engine
		local analysis: ShowTypes.TrackAnalysis = TrackData[key]
		local map = BeatMap.fromAnalysis(analysis)
		assert(map.ok, "no beat map for " .. key)
		local peaks: { number } = {}
		for _, cue in TrackCues.fromAnalysis(analysis, CUE_PARAMS) do
			local beat = if cue.peak then BeatMap.beatAt(map.value, cue.t) else nil
			if beat ~= nil then
				table.insert(peaks, beat)
			end
		end
		local outcome = LaserEngine.compile({
			rig = venue.rig,
			analysis = analysis,
			bpm = BeatMap.meanBpm(analysis) or 0,
			peakBeats = peaks,
			tracks = Kit.LaserTracks,
			sections = ENGINE.Sections,
			score = ENGINE.Score,
			sweepBars = ENGINE.Score.ShapeBars.Default,
		})
		assert(outcome.ok, "compile refused " .. key)
		return outcome.value
	end

	local function isBarStart(engine: Engine, beat: number): boolean
		return table.find(engine.barStarts, beat) ~= nil
	end

	local function stepAt(engine: Engine, beat: number): LaserDraw.Step?
		for _, step in engine.steps do
			if beat >= step.startBeat and beat < step.endBeat then
				return step
			end
		end
		return nil
	end
	-- the flash guard's plan of an engine's laser onsets over its whole track, timeOf giving each beat's song time
	local function planOf(engine: Engine, timeOf: (beat: number) -> number): ShowTypes.Outcome<RoomTypes.FlashPlan>
		local onsets: { ShowTypes.Onset } = {}
		LaserEngine.onsets(engine, engine.barStarts[1], engine.endBeat, timeOf, 1, onsets)
		local requests: { RoomTypes.FlashRequest } = {}
		for _, o in onsets do
			table.insert(requests, {
				id = o.id,
				time = o.time,
				priority = o.priority,
				family = RoomNames.RoomFamily.Lasers,
				emitters = o.emitters,
			})
		end
		return FlashGuard.compile(requests, { maxRate = Kit.ClubLife.Show.Flash.MaxRate }, false)
	end

	return {
		Kit = Kit,
		Plan = Plan,
		ENGINE = ENGINE,
		TUNING = TUNING,
		BAR_BEATS = BAR_BEATS,
		STEP_BEATS = STEP_BEATS,
		SNAP = SNAP,
		warn = warn,
		warned = warned,
		VENUES = VENUES,
		ROOF = ROOF,
		ONE_BEAM = ONE_BEAM,
		compile = compile,
		isBarStart = isBarStart,
		stepAt = stepAt,
		named = named,
		planOf = planOf,
	}
end
