--!strict
-- Offline tests for the coordination layer on the shipped show path (brief 85, package prep), on one real track per
-- venue with the real patterns (CoordPatterns over PatternValues.fromKit) and the resolver built as CoordVenue builds it
-- (CoordVenueSites' sites, CoordVenueOrders' orders, counts and resolver):
--   - the shipped path: VenueTrack.compileNumerics over the track's shipped PreparedNumerics module, with deps.coord a
--     feed doing CoordVenue.feed's work, compiles the room at runtime (no prepared room), so its flash plan holds every
--     coordination onset and its laser gate accepts every fire the frames show (catches coord fires refused on a
--     prepared track, which leaves its lasers dark);
--   - the beam cap per look: every frame the patterns' looks draw lights no more beams, all its looks together, than the
--     venue's rig cap (Kit.LaserEngine.Engine.BeamCap, LaserPlanRig's rig.cap) (catches looks that add up past the cap,
--     which the no-look proofs miss);
--   - the epoch: a look frame's Out.epoch moves exactly when the looks drawn change (their set, or a laser's look), holds
--     while they stay, and never equals the engine's own epochs (catches a latch kept across a look change, or reset
--     every frame);
--   - LaserCoordEpoch on small cases: the first frame, a held set, the same set reordered, a changed set, a changed
--     beams list, the same looks moved onto other lasers.
-- Each check names the failure it catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_prep.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit from them. It prints one line per test and ends with the totals; it exits with an error when a test fails.
local BeatMap = require("../../client/Show/BeatMap")
local ClubWarn = require("../../client/ClubWarn")
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordPatterns = require("../../client/Show/Coord/CoordPatterns")
local CoordVenueOrders = require("../../client/CoordVenueOrders")
local CoordVenueSites = require("../../client/CoordVenueSites")
local CoordResolve = require("../../client/Show/Coord/CoordResolve")
local EclipseManifest = require("../../client/EclipseManifest")
local EclipseRoom = require("../../client/EclipseRoom")
local LaserCoordEpoch = require("../../client/Show/Laser/LaserCoordEpoch")
local LaserEngine = require("../../client/Show/Laser/LaserEngine")
local LaserHost = require("../../client/Show/Laser/LaserHost")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local PatternValues = require("../../client/Show/Coord/Patterns/PatternValues")
local PreparedSceneData = require("../../client/PreparedSceneData")
local RoomNames = require("../../client/Show/RoomNames")
local RoomTypes = require("../../client/Show/RoomTypes")
local SeoulManifest = require("../../client/SeoulManifest")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local SeoulRoom = require("../../client/SeoulRoom")
local ShowTypes = require("../../client/Show/ShowTypes")
local SongGrid = require("../../client/Show/Coord/SongGrid")
local TrackCues = require("../../client/Show/TrackCues")
local TrackData = require("../../client/Show/TrackData")
local VenueHeadLimits = require("../../client/VenueHeadLimits")
local VenueTrack = require("../../client/VenueTrack")
-- one shipped track per venue (a literal require each, so the bundle holds only these two)
local STADIUM_NUMERICS: PreparedSceneData.TrackNumerics =
	require("../../client/PreparedNumerics/HanmadangStadiumPlainHardstyle")
local ECLIPSE_NUMERICS: PreparedSceneData.TrackNumerics =
	require("../../client/PreparedNumerics/EclipseEclipseIndustrialHeartbeat")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

local LAYER = CoordNames.Layer
local LASERS: RoomNames.RoomFamily = RoomNames.RoomFamily.Lasers
local STADIUM = Kit.ShowVenues.hanmadang
local ECLIPSE = Kit.ShowVenues.eclipse
-- the patterns the slot plays (CoordVenue's)
local PATTERNS = CoordPatterns.build(PatternValues.fromKit(Kit), function(message: string)
	error("coord_prep: " .. message)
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
local warnings: { string } = {}
local function warnLine(message: string)
	table.insert(warnings, message)
end
-- the rooms' warnings (a frame's warn included), collected
local function warnTwo(reason: string, detail: string?)
	table.insert(warnings, if detail ~= nil then reason .. " " .. detail else reason)
end
local function fail(reason: string, detail: string?)
	error("coord_prep: " .. reason .. (if detail ~= nil then ": " .. detail else ""))
end

-- LaserCoordEpoch on small cases -----------------------------------------------------------------------------------------

do
	local FLOOR = 0
	local beamsA, beamsB = { 1 }, { 1 }
	local state = LaserCoordEpoch.new(FLOOR, 3)
	local a = { shape = "a", beams = nil }
	local b = { shape = "b", beams = beamsA }
	local first = LaserCoordEpoch.at(state, { a, b }, 2, { 1, 2, 0 })
	check(first < FLOOR, "the first look frame's epoch lies below the floor (catches a look epoch equal to a plan's)")
	check(
		LaserCoordEpoch.at(state, { a, b }, 2, { 1, 2, 0 }) == first,
		"the same looks on the same lasers hold the epoch (catches an epoch moved every frame, which clears the latch)"
	)
	check(
		LaserCoordEpoch.at(state, { b, a }, 2, { 2, 1, 0 }) == first,
		"the same looks listed in another order on the same lasers hold the epoch"
	)
	local changed = LaserCoordEpoch.at(state, { a, { shape = "c", beams = nil } }, 2, { 1, 2, 0 })
	check(changed ~= first and changed < FLOOR, "a changed set of looks moves the epoch")
	local beamsMoved = LaserCoordEpoch.at(state, { a, { shape = "c", beams = beamsB } }, 2, { 1, 2, 0 })
	check(beamsMoved ~= changed, "a look's other beams list moves the epoch")
	local moved = LaserCoordEpoch.at(state, { a, { shape = "c", beams = beamsB } }, 2, { 2, 1, 0 })
	check(moved ~= beamsMoved, "the same looks moved onto other lasers move the epoch")
	local dropped = LaserCoordEpoch.at(state, { a }, 1, { 1, 0, 0 })
	check(dropped ~= moved, "a look leaving the frame moves the epoch")
end

-- one venue's real track ---------------------------------------------------------------------------------------------------

type VenueCase = {
	name: string,
	entry: any,
	numerics: PreparedSceneData.TrackNumerics,
	manifest: ShowTypes.Manifest,
	-- the venue's plan its fixture sites read (CoordVenueSites.hook)
	plan: any,
	room: VenueTrack.RoomVenue,
	speedScale: number,
}

-- the venue's VenueTrack deps as the numerical generator builds them (prepare_shows.luau), with a feed
local function depsOf(case: VenueCase, feed: VenueTrack.CoordFeed?): VenueTrack.Deps
	local venue = case.entry
	local limits = VenueHeadLimits.of(venue, fail)
	local cues = venue.Show.Cues
	local cueParams: TrackCues.CueParams = {
		peakMargin = cues.PeakMargin,
		peakMax = cues.PeakMax,
		burstRise = cues.BurstRise,
		burstWindow = cues.BurstWindow,
		burstGap = cues.BurstGap,
	}
	return {
		venueId = venue.Id,
		show = venue.Show,
		kit = VenueHeadLimits.kit(Kit, limits),
		manifest = VenueHeadLimits.manifest(case.manifest, limits, fail),
		hardTracks = if venue.Lists.Hard ~= nil then Kit.Sound.Party[venue.Lists.Hard] else {},
		tracks = TrackData,
		baselineSource = function(_id: string, _time: number, _beat: number): ShowTypes.BaselineLight
			return { intensity = 0 }
		end,
		speedScale = case.speedScale,
		room = case.room,
		trackCues = function(_key: string, analysis: ShowTypes.TrackAnalysis): { TrackCues.Cue }?
			return TrackCues.fromAnalysis(analysis, cueParams)
		end,
		warn = warnLine,
		coord = feed,
	}
end

-- the track's 0-based place in its venue's Kit playlist (CoordVenue's)
local function playlistIndex(venue: any, key: string): number
	local lists: { { string }? } = { Kit.Sound.Playlists[venue.Lists.Club], Kit.Sound.Party[venue.Lists.Hard] }
	for _, list in lists do
		if list ~= nil then
			local at = table.find(list, key)
			if at ~= nil then
				return at - 1
			end
		end
	end
	return 0
end

local function resolverOf(case: VenueCase, engine: LaserEngine.Engine, key: string): CoordResolve.Resolver
	local venue = case.entry.Id
	local hook = CoordVenueSites.hook(venue, ECLIPSE.Id, STADIUM.Id, case.plan, case.manifest, warnLine)
	assert(hook ~= nil, case.name .. ": the venue has a sites hook")
	local sites = hook(engine.rig.layout.emitters)
	assert(sites.ok, case.name .. ": the venue's fixture sites")
	local bound = CoordVenueOrders.sites({
		venue = venue,
		sites = sites.value,
		manifest = case.manifest,
		rules = Kit.ShowCoord.Orders[venue],
		heads = Kit.ShowCoord.Heads,
	})
	assert(bound.ok, case.name .. ": the venue's orders")
	return CoordVenueOrders.resolver({
		venue = venue,
		patterns = PATTERNS,
		orders = bound.value.orders,
		counts = bound.value.counts,
		barBeats = Kit.ClubLife.BarBeats,
		stepBeats = Kit.ShowCoord.Grid.StepBeats,
		trackIndex = playlistIndex(case.entry, key),
	})
end

-- a feed doing CoordVenue.feed's work on a bound resolver and grid
local function feedOf(r: CoordResolve.Resolver, grid: SongGrid.Grid): VenueTrack.CoordFeed
	return function(key, host, analysis, reduceMotion, beatTime, priority): VenueTrack.CoordFires?
		local engine = LaserHost.engine(host, key, analysis)
		if engine == nil then
			return nil
		end
		local fires, spans = CoordResolve.laserFires(r, grid, reduceMotion)
		local onsets: { ShowTypes.Onset } = {}
		LaserEngine.coordOnsets(engine.rig, fires, beatTime, priority, onsets)
		return { onsets = onsets, spans = spans }
	end
end

-- a look frame's looks, compared as LaserCoordEpoch's contract says: each look's shape and beams list, and each
-- laser's; the beams lists by identity
type BeamsIds = { byList: { [{ number }]: number }, count: number }
local function signature(coord: LaserEngine.Coord, ids: BeamsIds): string
	local function beamsId(beams: { number }?): number
		if beams == nil then
			return 0
		end
		local id = ids.byList[beams]
		if id == nil then
			ids.count += 1
			id = ids.count
			ids.byList[beams] = id
		end
		return id
	end
	local set: { string } = {}
	for k = 1, coord.lookCount do
		local look = coord.looks[k]
		table.insert(set, look.shape .. "#" .. beamsId(look.beams))
	end
	table.sort(set)
	local lasers: { string } = {}
	for i, k in coord.lookOf do
		local look = if k >= 1 and k <= coord.lookCount then coord.looks[k] else nil
		lasers[i] = if look ~= nil then look.shape .. "#" .. beamsId(look.beams) else "-"
	end
	return table.concat(set, ",") .. "|" .. table.concat(lasers, ",")
end

local function runVenue(case: VenueCase)
	local name = case.name
	local key = case.numerics.trackKey
	local analysis: ShowTypes.TrackAnalysis = TrackData[key]
	assert(analysis ~= nil, name .. ": the shipped track has an analysis")
	local host = case.room.laserHost
	assert(host ~= nil, name .. ": the venue's room has a laser host")
	local engine, map = LaserHost.engine(host, key, analysis)
	assert(engine ~= nil and map ~= nil, name .. ": the track has an engine")
	local beats: BeatMap.BeatMap = map
	local grid = SongGrid.fromEngine(engine, GRID)
	assert(grid.ok, name .. ": the track's song grid")
	local r = resolverOf(case, engine, key)

	-- the shipped path: numerics compile, the room at runtime with the feed
	local normal: ShowTypes.ComfortPolicy = { flashMaxRate = case.entry.Show.Flash.MaxRate, reduceMotion = false }
	local deps = depsOf(case, feedOf(r, grid.value))
	local t = VenueTrack.compileNumerics(deps, case.numerics, normal, ClubWarn.new("coord_prep", warnLine))
	local room = t.room
	check(
		t.prepared == nil and room ~= nil,
		`{name}: a numerics-compiled track compiles its room at runtime (no prepared room to return early on)`
	)
	if room == nil then
		return
	end
	local fires, spans = CoordResolve.laserFires(r, grid.value, false)
	local planned: { [string]: boolean } = {}
	for _, onset in room.onsets[LASERS] do
		planned[onset.id] = true
	end
	local held = #fires > 0 and #spans > 0
	for _, fire in fires do
		held = held and planned[string.format("%s:%.4f", LaserEngine.CoordOnset, fire.beat)] == true
	end
	check(held, `{name}: the room's flash plan holds every coordination fire ({#fires} fires in {#spans} spans)`)

	-- every frame on the finest step: the gate, the cap and the epoch
	local n = #engine.rig.layout.emitters
	local coord: LaserEngine.Coord = {
		looks = {},
		lookCount = 0,
		lookOf = table.create(n, 0),
		level = table.create(n, 0),
		colour = table.create(n, LaserNames.Colour.Hero),
		fire = table.create(n, false),
		fireTime = table.create(n, math.huge),
		value = table.create(n, 0),
	}
	local ctx: LaserEngine.Context =
		{ beat = 0, songTime = 0, reduceMotion = false, force = nil, steady = false, coord = coord }
	local sample: RoomTypes.BeatSample =
		{ beat = 0, beatIndex = 0, phase = 0, bar = 0, beatInBar = 0, barPhase = 0, period = 0, phrase = 0 }
	local pos = SongGrid.newPos()
	local ids: BeamsIds = { byList = {}, count = 0 }
	local gate = room.laserGate
	local fired, refused, lookFrames, overCap, most = 0, 0, 0, 0, 0
	local changes, holds, wrongEpoch, ownEpoch = 0, 0, 0, 0
	local lastSig: string? = nil
	local lastEpoch: number? = nil
	local step = Kit.ShowCoord.Grid.StepBeats
	local beat = beats.firstBeat
	local lastBeat = beats.firstBeat + #beats.times - 1
	while beat < lastBeat do
		sample.beat = beat
		local frame = if SongGrid.at(grid.value, sample, pos) then CoordResolve.frame(r, pos, false) else nil
		local layer = if frame ~= nil then frame.layers[LAYER.Lasers] else nil
		local sig: string? = nil
		if layer ~= nil and layer.active then
			coord.looks, coord.lookCount = layer.looks, layer.lookCount
			for i = 1, layer.count do
				coord.level[i], coord.colour[i], coord.fire[i] = layer.level[i], layer.colour[i], layer.fire[i]
				coord.value[i], coord.lookOf[i] = layer.value[i], layer.lookOf[i]
				local at = if layer.fire[i] then BeatMap.timeAt(beats, layer.fireBeat[i]) else nil
				coord.fireTime[i] = if at ~= nil then at else math.huge
				if layer.fire[i] and layer.level[i] > 0 then
					fired += 1
					refused += if gate(coord.fireTime[i]) then 0 else 1
				end
			end
			ctx.beat = beat
			ctx.songTime = BeatMap.timeAt(beats, beat) or 0
			local out = LaserEngine.evaluate(engine, ctx, gate)
			if layer.lookCount > 0 then
				lookFrames += 1
				most = math.max(most, out.lit)
				overCap += if out.lit > engine.rig.cap then 1 else 0
				sig = signature(coord, ids)
				ownEpoch += if out.epoch >= engine.betweenEpoch then 1 else 0
				if lastSig ~= nil and lastEpoch ~= nil then
					if sig ~= lastSig then
						changes += 1
						wrongEpoch += if out.epoch == lastEpoch then 1 else 0
					else
						holds += 1
						wrongEpoch += if out.epoch ~= lastEpoch then 1 else 0
					end
				end
				lastEpoch = out.epoch
			end
		end
		lastSig = sig
		if sig == nil then
			lastEpoch = nil
		end
		beat += step
	end
	check(
		fired > 0 and refused == 0,
		`{name}: the room's laser gate accepts every fire the frames show ({refused} of {fired} refused)`
	)
	check(
		lookFrames > 0 and overCap == 0,
		`{name}: every look frame lights at most the rig's beam cap, all its looks together ({overCap} of {lookFrames} over; most {most}, cap {engine.rig.cap})`
	)
	check(
		changes > 0 and holds > 0 and wrongEpoch == 0,
		`{name}: a look frame's epoch moves exactly when its looks change ({changes} changes, {holds} holds, {wrongEpoch} wrong)`
	)
	check(ownEpoch == 0, `{name}: a look frame's epoch lies below every epoch of the engine's own ({ownEpoch} not)`)
end

runVenue({
	name = "the stadium",
	entry = STADIUM,
	numerics = STADIUM_NUMERICS,
	manifest = SeoulManifest.build(SeoulPlan, Kit),
	plan = SeoulPlan,
	room = SeoulRoom.build(SeoulPlan, Kit, warnTwo),
	speedScale = 1,
})
runVenue({
	name = "ECLIPSE",
	entry = ECLIPSE,
	numerics = ECLIPSE_NUMERICS,
	manifest = EclipseManifest.build(Plan, Kit),
	plan = Plan,
	room = EclipseRoom.build(Plan, Kit, warnTwo),
	speedScale = EclipseManifest.speedScale(Kit.ClubLife.Rave.Cones),
})

print(`INFO warnings: {#warnings}`)
for k = 1, math.min(#warnings, 5) do
	print("INFO " .. warnings[k])
end
print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("coord_prep: " .. failed .. " failed")
end
