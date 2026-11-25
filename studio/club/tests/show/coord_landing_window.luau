--!strict
-- Offline tests for the landing case's window (brief 85 row 12, PlayKitRecipesCoord's landing recipe): on each venue's
-- committed track and case (PlayKitRecipeCoordData's Canopy case, which the landing recipe samples), every finest step
-- from the case's start to its end resolves, with the real patterns (CoordPatterns over PatternValues.fromKit) and the
-- resolver built as CoordVenue builds it (CoordVenueSites' sites, CoordVenueOrders' orders and resolver), to a frame whose
-- Heads layer is active with every head's level above 0 and whose landing base (CoordVenue.landing's rule) is above 0.
-- It catches a recipe window where the heads are dark or the landing light has no brightness, which would read as "no
-- landing light was on" whatever the runtime does. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_landing_window.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit from them. It prints one line per test and ends with the totals; it exits with an error when a test fails.
local BeatMap = require("../../client/Show/BeatMap")
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordPatterns = require("../../client/Show/Coord/CoordPatterns")
local CoordResolve = require("../../client/Show/Coord/CoordResolve")
local CoordVenueOrders = require("../../client/CoordVenueOrders")
local CoordVenueSites = require("../../client/CoordVenueSites")
local Data = require("../../../services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordData")
local EclipseManifest = require("../../client/EclipseManifest")
local EclipseRoom = require("../../client/EclipseRoom")
local LaserHost = require("../../client/Show/Laser/LaserHost")
local PatternValues = require("../../client/Show/Coord/Patterns/PatternValues")
local RoomTypes = require("../../client/Show/RoomTypes")
local SeoulManifest = require("../../client/SeoulManifest")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local SeoulRoom = require("../../client/SeoulRoom")
local ShowTypes = require("../../client/Show/ShowTypes")
local SongGrid = require("../../client/Show/Coord/SongGrid")
local TrackData = require("../../client/Show/TrackData")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

local LAYER = CoordNames.Layer
local LANDING_COUNT = CoordVenueOrders.LandingCount
local PATTERNS = CoordPatterns.build(PatternValues.fromKit(Kit), function(message: string)
	error("coord_landing_window: " .. message)
end)
local GRID: SongGrid.Params = {
	BarBeats = Kit.ClubLife.BarBeats,
	PhraseBeats = Kit.ClubLife.PhraseBeats,
	StepBeats = Kit.ShowCoord.Grid.StepBeats,
}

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
local function quiet(_: string, _detail: string?) end

type VenueCase = { name: string, entry: any, manifest: ShowTypes.Manifest, plan: any, room: any }

local function runVenue(case: VenueCase)
	local id = case.entry.Id
	local venue = Data.Venues[id]
	local key = venue.track
	local window = venue.cases[Data.Case.Canopy]
	local engine, map = LaserHost.engine(case.room.laserHost, key, TrackData[key])
	assert(engine ~= nil and map ~= nil, case.name .. ": the committed track has an engine")
	local grid = SongGrid.fromEngine(engine, GRID)
	assert(grid.ok, case.name .. ": the track's song grid")
	local hook = CoordVenueSites.hook(
		id,
		Kit.ShowVenues.eclipse.Id,
		Kit.ShowVenues.hanmadang.Id,
		case.plan,
		case.manifest,
		quiet
	)
	assert(hook ~= nil, case.name .. ": the venue has a sites hook")
	local sites = hook(engine.rig.layout.emitters)
	assert(sites.ok, case.name .. ": the venue's fixture sites")
	local bound = CoordVenueOrders.sites({
		venue = id,
		sites = sites.value,
		manifest = case.manifest,
		rules = Kit.ShowCoord.Orders[id],
		heads = Kit.ShowCoord.Heads,
	})
	assert(bound.ok, case.name .. ": the venue's orders")
	local r = CoordVenueOrders.resolver({
		venue = id,
		patterns = PATTERNS,
		orders = bound.value.orders,
		counts = bound.value.counts,
		barBeats = Kit.ClubLife.BarBeats,
		stepBeats = Kit.ShowCoord.Grid.StepBeats,
		trackIndex = venue.index,
	})
	local sample: RoomTypes.BeatSample =
		{ beat = 0, beatIndex = 0, phase = 0, bar = 0, beatInBar = 0, barPhase = 0, period = 0, phrase = 0 }
	local pos = SongGrid.newPos()
	local beats: BeatMap.BeatMap = map
	local beat = beats.firstBeat
	local lastBeat = beats.firstBeat + #beats.times - 1
	local frames, headsLit, based = 0, 0, 0
	while beat < lastBeat do
		local t = BeatMap.timeAt(beats, beat)
		if t ~= nil and t >= window.startS and t < window.endS then
			frames += 1
			sample.beat = beat
			local frame = if SongGrid.at(grid.value, sample, pos) then CoordResolve.frame(r, pos, false) else nil
			if frame ~= nil then
				local heads = frame.layers[LAYER.Heads]
				local lit = heads ~= nil and heads.active and heads.count > 0
				if heads ~= nil and lit then
					for i = 1, heads.count do
						lit = lit and heads.level[i] > 0
					end
				end
				headsLit += if lit then 1 else 0
				local landing = frame.layers[LAYER.Landing]
				local base = if landing ~= nil and landing.active
					then landing.level[LANDING_COUNT] * Kit.ShowCoord.Landing.BrightnessMax
					else frame.landing.base
				based += if base > 0 then 1 else 0
			end
		end
		beat += Kit.ShowCoord.Grid.StepBeats
	end
	local span = string.format("%s %.3f to %.3f s", key, window.startS, window.endS)
	check(
		frames > 0 and headsLit == frames,
		string.format("%s: every head lit by the Heads layer in %s (%d of %d steps)", case.name, span, headsLit, frames)
	)
	check(
		frames > 0 and based == frames,
		string.format("%s: the landing base above 0 in %s (%d of %d steps)", case.name, span, based, frames)
	)
end

runVenue({
	name = "ECLIPSE",
	entry = Kit.ShowVenues.eclipse,
	manifest = EclipseManifest.build(Plan, Kit),
	plan = Plan,
	room = EclipseRoom.build(Plan, Kit, quiet),
})
runVenue({
	name = "the stadium",
	entry = Kit.ShowVenues.hanmadang,
	manifest = SeoulManifest.build(SeoulPlan, Kit),
	plan = SeoulPlan,
	room = SeoulRoom.build(SeoulPlan, Kit, quiet),
})

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("coord_landing_window: " .. failed .. " failed")
end
