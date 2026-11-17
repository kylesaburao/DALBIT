--!strict
-- LaserVenueInput: the laser engine's inputs for a venue, built in one place from its plan and Kit (brief 51 items 58,
-- 62, 64 and 83). The runtime (LaserHost), the room's flash plan and the offline suites take their inputs from here, so
-- the engine's venue record is built and each track compiled the same way everywhere.
--   LaserVenueInput.stadium(plan, kit, venueId, warn) -> RigInput
--     the stadium's venue (LaserEngine.rig's input; venueId its Kit.ShowVenues key, SeoulRoom.Venue): its emitters
--     RigRows.stadium over SeoulShowPlan's Production rows with the venue's Rig and Kit.LaserRigNames, its anchors RigRows.stadiumAnchors of Production.Anchors,
--     each emitter's span LaserAimWorld.spans (its class's Rig.Aims window about its facing, LaserField.facingOf about
--     the anchors' floor centre, its Low the window's or its LowRule's for the lens), and Kit.LaserEngine's Shapes, Engine and Sections.BarBeats;
--     its anchors' front stageFront's
--   LaserVenueInput.stageFront(plan, warn) -> number?
--     the stadium's centre stage's front (Anchors.front, brief 76 items 1 and 3: left and right as seen from the stage's
--     front): the plan yaw, radians, of Production.Spots.Sets' main set's Facing; nil, warned, with no main set
--   LaserVenueInput.eclipse(plan, kit, venueId, warn) -> RigInput?
--     ECLIPSE's venue, as stadium builds the stadium's: its emitters RigRows.eclipse over Plan (the booth, wall and stack
--     sets) with the venue's Rig and Kit.LaserRigNames, its anchors RigRows.eclipseAnchors, each emitter's span
--     LaserAimWorld.spans (the Booth, Sheet and Stack windows), and the same Shapes, Engine and BarBeats. nil, warned by
--     RigRows, while the plan lacks the anchors
--   LaserVenueInput.eclipseLive(rig, names) -> boolean
--     whether the engine takes over ECLIPSE's lasers (item 83): true only when ECLIPSE's Booth and Walls sets are both
--     live (rig.Sets[names.Set.Booth].Live and rig.Sets[names.Set.Walls].Live, item 70's Kit switch per new set, rig
--     Kit.ShowVenues.eclipse.Rig). While false, ECLIPSE keeps today's laser looks: its room builds no LaserHost
--   LaserVenueInput.track(rig, analysis, kit) -> CompileInput?
--     a track's compile input on a venue's record (LaserEngine.compile's): its tempo BeatMap.meanBpm, its peak beats
--     the beats of TrackCues.fromAnalysis's peak cues (CueMaps.params of Kit.ClubLife.Show.Cues) on its beat map,
--     Kit.LaserTracks, Kit.LaserEngine's Sections and Score, and the venue sweep's length ClubLightsConfig.SweepBars.
--     nil when the analysis has no beat map
-- warn is a ClubWarn (the module and each reason once). Pure: no Roblox API; Kit and the plan are passed in. Allocation:
-- each call builds its records. State: none. ModuleScript at ReplicatedStorage.DalbitClub.Show.Laser.LaserVenueInput.
-- Mirror of studio/club/client/Show/Laser/LaserVenueInput.luau. Test: studio/club/tests/show/laser_stadium.luau.
local BeatMap = require("../BeatMap")
local ClubLightsConfig = require("../../ClubLightsConfig")
local CueMaps = require("../../CueMaps")
local LaserAimWorld = require("./LaserAimWorld")
local LaserDraw = require("./LaserDraw")
local LaserEngine = require("./LaserEngine")
local LaserField = require("./LaserField")
local LaserScore = require("./LaserScore")
local RigRows = require("../../RigRows")
local RigTypes = require("../../RigTypes")
local SectionMap = require("./SectionMap")
local ShowTypes = require("../ShowTypes")
local TrackCues = require("../TrackCues")
local VenueBeams = require("../../VenueBeams")

-- the stadium's plan (ReplicatedStorage.DalbitShared.SeoulShowPlan's type, named through typeof so the module isn't
-- loaded here)
export type StadiumPlan = typeof(require("../../../DalbitShared/SeoulShowPlan"))
-- the Kit fields read here
export type Kit = {
	LaserRigNames: RigTypes.KitNames,
	LaserEngine: {
		Shapes: LaserField.Tuning,
		Engine: LaserDraw.Tuning,
		Score: LaserScore.Tuning,
		Sections: SectionMap.Params,
	},
	LaserTracks: LaserScore.Tracks,
	ClubLife: { Show: { Cues: CueMaps.CueKit } },
	ShowVenues: { [string]: VenueBeams.Entry & { Rig: RigTypes.KitRig } },
}
export type Warn = (reason: string, detail: string?) -> ()

local LaserVenueInput = {}

-- the stadium's main DJ set: Production.Spots.Sets' Set number the DJs gather at (VenueDjs' MAIN_SET)
local MAIN_SET = 1

function LaserVenueInput.stageFront(plan: StadiumPlan, warn: Warn): number?
	for _, set in plan.Production.Spots.Sets do
		if set.Set == MAIN_SET then
			return math.rad(set.Facing)
		end
	end
	warn("the stadium plan has no main DJ set; its centre stage has no front")
	return nil
end

function LaserVenueInput.stadium(plan: StadiumPlan, kit: Kit, venueId: string, warn: Warn): LaserEngine.RigInput
	local P = plan.Production
	local venue = kit.ShowVenues[venueId]
	local names, rig = kit.LaserRigNames, venue.Rig
	local production: RigTypes.StadiumProduction =
		{ Names = { Family = { Laser = P.Names.Family.Laser } }, Fixtures = P.Fixtures, Anchors = P.Anchors }
	local emitters = RigRows.stadium(production, rig, names, warn)
	local anchors = RigRows.stadiumAnchors(P.Anchors)
	anchors.front = LaserVenueInput.stageFront(plan, warn)
	local engine = kit.LaserEngine
	return {
		venue = venueId,
		emitters = emitters,
		anchors = anchors,
		rig = rig,
		names = names,
		spans = LaserAimWorld.spans(emitters, rig, names, anchors, warn),
		shapes = engine.Shapes,
		tuning = engine.Engine,
		barBeats = engine.Sections.BarBeats,
		warn = warn,
	}
end

function LaserVenueInput.eclipse(
	plan: RigTypes.EclipsePlan,
	kit: Kit,
	venueId: string,
	warn: Warn
): LaserEngine.RigInput?
	local names, rig = kit.LaserRigNames, kit.ShowVenues[venueId].Rig
	local anchors = RigRows.eclipseAnchors(plan, warn)
	if anchors == nil then
		return nil
	end
	local emitters = RigRows.eclipse(plan, rig, names, warn)
	local engine = kit.LaserEngine
	return {
		venue = venueId,
		emitters = emitters,
		anchors = anchors,
		rig = rig,
		names = names,
		spans = LaserAimWorld.spans(emitters, rig, names, anchors, warn),
		shapes = engine.Shapes,
		tuning = engine.Engine,
		barBeats = engine.Sections.BarBeats,
		warn = warn,
	}
end

function LaserVenueInput.eclipseLive(rig: RigTypes.KitRig, names: RigTypes.KitNames): boolean
	local booth, walls = rig.Sets[names.Set.Booth], rig.Sets[names.Set.Walls]
	return booth ~= nil and booth.Live and walls ~= nil and walls.Live
end

function LaserVenueInput.track(
	rig: LaserEngine.Rig,
	analysis: ShowTypes.TrackAnalysis,
	kit: Kit
): LaserEngine.CompileInput?
	local map = BeatMap.fromAnalysis(analysis)
	if not map.ok or map.value == nil then
		return nil
	end
	local peaks: { number } = {}
	local cues = TrackCues.fromAnalysis(analysis, CueMaps.params(kit.ClubLife.Show.Cues))
	for _, cue in cues do
		local beat = if cue.peak then BeatMap.beatAt(map.value, cue.t) else nil
		if beat ~= nil then
			table.insert(peaks, beat)
		end
	end
	local bpm = BeatMap.meanBpm(analysis)
	return {
		rig = rig,
		analysis = analysis,
		bpm = if bpm ~= nil then bpm else 0,
		peakBeats = peaks,
		tracks = kit.LaserTracks,
		sections = kit.LaserEngine.Sections,
		score = kit.LaserEngine.Score,
		sweepBars = ClubLightsConfig.SweepBars,
	}
end

return table.freeze(LaserVenueInput)
