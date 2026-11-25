--!strict
-- One venue's track: offline compilation/export and runtime hydration share the same evaluators, so
-- its frames only evaluate. Pure Luau, no Roblox API, no Kit and no module-level state: the venue's values arrive in
-- deps (VenueShow's header) and everything compile builds is in the Track it returns.
--   VenueTrack.prepare(deps, trackKey, duration, policies) -> Outcome<PreparedTrack>
--     offline export of heads, transitions and all configured forced scenes/room policy variants.
--   VenueTrack.hydrate(deps, data, comfort, warnOnce) -> Track
--     binds saved values with fresh mutable state and a live baseline source; no planning.
--   VenueTrack.compile(deps, trackKey, duration, comfort, warnOnce) -> Track
--     offline oracle and explicit requested development-track fallback:
--     in this order, each failure warned once (warnOnce, detail the track key) and leaving that family nil, never an
--     error (each compile runs in pcall):
--       - the heads' config: EclipseShow.config over deps.manifest and deps.kit (the venue's Kit view), then the
--         venue's own values in a copy: set Hard for a key in deps.hardTracks, else Club; eventBeats
--         deps.show.EventBeats[trackKey] and transitionBeats deps.show.TransitionBeats where present (absent: the
--         core's own), and BASELINE's scan's speedScale deps.speedScale where present (absent: EclipseShow.config's,
--         ECLIPSE's). The heads' Show is ShowCore.new of it; it also gives the score the room plays, so it compiles
--         even with deps.show.Heads off. With it the track records the scenes its config lists (track.scenes) and
--         the heads' beat map (track.beats, BeatMap.fromAnalysis of the config's analysis; nil when it fails) with its
--         first and last beat, so the heads' scene at a song time needs no room;
--       - the room, compileRoom below.
--   VenueTrack.compileRoom(deps, track, comfort, warnOnce)
--     (re)compiles the track's room under comfort, dropping any room it held first; nothing without deps.room or the
--     heads' Show:
--       - the heads' flash onsets: show.onsets(comfort) (a failure or a raise warned, read as none);
--       - RoomShow.compile of the venue's room values over the config's analysis, its clock (Beat.build at
--         deps.room.beatsPerBar), the heads' score, deps.trackCues' cues (nil: no drops), the heads' onsets and
--         with deps.room.laserHost the laser engine's onsets for the track (LaserHost.onsets; none when the engine has
--         no frames for it, a raise warned once; the laser rows' own without a host), with deps.coord (brief 85) the
--         coordination layer's laser fires in place of the engine's onsets inside the spans it drives the lasers in
--         (LaserEngine.coordOnsets, the fires under the comfort's reduce motion: none);
--         show.cues.missing warned once in one line. Each onset's fate under the guard is read once here through
--         room.headsGate at its time (track.refused[i], track.onsetTimes[i]);
--       - the event cursors: one per list (room.events, room.calmEvents, room.puffs) over RoomEvents.cursorEvents,
--         with RoomEvents.byId, so a frame maps a fired ShowEvent back to its RoomEvent.
--     It records comfort's flashMaxRate and reduceMotion on the track, and drops the forced rooms (forcedRoom).
--   VenueTrack.forcedRoom(deps, track, scene, warnOnce) -> Forced?
--     the room a forced scene plays (Kit.ClubLife.Show.ForceScene, as the heads' evaluateForced): a RoomShow compiled
--     as compileRoom's over a one-cue score, the heads' score with its cues replaced by scene's whole-track forced cue
--     (Show/ScenePlan.forcedCue over the track's config and beat map, the cue the heads' evaluateForced plays), so the
--     scene's row spans the track, under the comfort the track's room was compiled under, with its own event cursors.
--     Its flash plan is the guard's for that score (lasers, architecture and events; no heads' onsets, as the heads
--     under a forced scene are never gated). Compiled on the first ask for the scene and cached on the track, a failure
--     too (warned once, nil ever after), until compileRoom drops them. nil for BASELINE (today's room: no row), with
--     no deps.room, heads' Show, beat map or compiled room, and for a scene the track's config doesn't list.
--   VenueTrack.NoCursor: the cursor of a list with no events (frozen; fires nothing)
--   VenueTrack.comfortChanged(track, comfort) -> boolean
--     whether comfort differs from the one the track's room was compiled under (VenueShow recompiles the room then)
--   VenueTrack.lastAtOrBefore(times, t) -> number
--     the index of the last time <= t in an ascending list, 0 when none; a binary search that allocates nothing
-- Compile time only: it allocates freely. Test: studio/club/tests/show/venue_show.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.VenueTrack. Mirror of studio/club/client/VenueTrack.luau.
local Beat = require("./Show/Beat")
local BeatMap = require("./Show/BeatMap")
local EventCursor = require("./Show/EventCursor")
local RoomEvents = require("./Show/RoomEvents")
local RoomNames = require("./Show/RoomNames")
local RoomShow = require("./Show/RoomShow")
local RoomTypes = require("./Show/RoomTypes")
local ScenePlan = require("./Show/ScenePlan")
local Semantic = require("./Show/Semantic")
local ShowCore = require("./Show/ShowCore")
local ShowNames = require("./Show/ShowNames")
local ShowTypes = require("./Show/ShowTypes")
local TrackCues = require("./Show/TrackCues")
local ClubWarn = require("./ClubWarn")
local EclipseShow = require("./EclipseShow")
local PreparedTrackTypes = require("./PreparedTrackTypes")
local PreparedShow = require("./Show/PreparedShow")
local PreparedSceneData = require("./PreparedSceneData")
local LaserHost = require("./Show/Laser/LaserHost")

type Show = ShowTypes.Show
type ShowConfig = ShowTypes.ShowConfig
type Onset = ShowTypes.Onset
type Outcome<T> = ShowTypes.Outcome<T>
type ComfortPolicy = ShowTypes.ComfortPolicy
type FixtureIntent = ShowTypes.FixtureIntent
type TrackAnalysis = ShowTypes.TrackAnalysis
type ManifestT = ShowTypes.Manifest
type BaselineSource = ShowTypes.BaselineSource
type RoomEvent = RoomTypes.RoomEvent
type RoomRow = RoomTypes.RoomRow
type SceneId = ShowTypes.SceneId

-- the venue's Show values the session reads (venues.md section 1: the shape of Kit.ClubLife.Show)
export type ShowValues = {
	Heads: boolean,
	EventBeats: { [string]: { number } }?,
	TransitionBeats: number?,
}

-- the venue's room values (its Room builder's RoomVenue): every RoomShow config field that isn't the track's, and the
-- atmosphere's input per track (RoomHaze.atmosphereConfig over the clock's phrase or bar starts)
export type RoomVenue = {
	rows: { [SceneId]: RoomRow },
	semantic: RoomTypes.SemanticParams,
	lasers: RoomShow.LaserConfig,
	arch: RoomShow.ArchConfig,
	events: RoomShow.EventConfig,
	flash: RoomTypes.FlashParams,
	flashTolerance: number,
	beatsPerBar: number,
	atmosphere: (trackKey: string, clock: RoomTypes.BeatClock) -> RoomShow.AtmosphereConfig,
	-- the venue's laser engine (the stadium's, brief 51 item 61): its onsets for the track (LaserHost.onsets at the laser
	-- params' onsetPriority) take the place of the laser rows' in the room's flash plan; nil: the rows' (ECLIPSE)
	laserHost: LaserHost.Host?,
}

-- a track's cues for the semantic stream's drops (RaveShow.trackCues' shape); nil: no drops
export type CuesOf = (trackKey: string, analysis: TrackAnalysis) -> { TrackCues.Cue }?

export type Deps = {
	-- the venue's id (Kit.ShowVenues key), for its warnings
	venueId: string,
	-- the venue's Show values (Kit.ShowVenues[id].Show)
	show: ShowValues,
	-- the venue's Kit view EclipseShow.config reads (its Show the venue's)
	kit: EclipseShow.KitInput,
	-- the heads' manifest (the venue's Manifest builder over its plan)
	manifest: ManifestT,
	-- the hard set's track keys (Kit.Sound.Party[Lists.Hard]; empty when the venue has no hard list)
	hardTracks: { string },
	-- the logged analyses by Kit.Sound.Assets key (Show/TrackData)
	tracks: { [string]: TrackAnalysis },
	baselineSource: BaselineSource,
	-- BASELINE's speed share scale over the venue's manifest (ShowTypes.BaselineScan.speedScale: 1 when its caps are
	-- its renderer's own); nil keeps EclipseShow.config's (ECLIPSE's EclipseManifest.speedScale)
	speedScale: number?,
	-- the venue's room values; nil: the venue has no room families
	room: RoomVenue?,
	trackCues: CuesOf?,
	warn: (message: string) -> (),
	-- Offline full-payload comparison seam; production supplies only numerics.
	prepared: ((trackKey: string) -> PreparedTrackTypes.PreparedTrack?)?,
	numerics: ((trackKey: string) -> PreparedSceneData.TrackNumerics?)?,
	-- Current shipped repertoire; an absent package for one of these keys is a publication error.
	requiredPrepared: { [string]: boolean }?,
	-- brief 85: the coordination layer's laser fires for a track on its compiled engine, under REDUCE MOTION or not
	-- (CoordVenue's feed; nil, Kit.ShowCoord.Pattern.Enabled off: the room's laser onsets are the engine's alone)
	coord: CoordFeed?,
}

-- the coordination layer's laser fires over a track as flash onsets (LaserEngine.coordOnsets') and the beat spans it
-- drives the lasers in, from the venue's laser host's engine for the track, under REDUCE MOTION or not, its onsets'
-- times by beatTime at priority; nil when no pattern plays the track
export type CoordFires = { onsets: { Onset }, spans: { { startBeat: number, endBeat: number } } }
export type CoordFeed = (
	trackKey: string,
	host: LaserHost.Host,
	analysis: TrackAnalysis,
	reduceMotion: boolean,
	beatTime: (beat: number) -> number,
	priority: number
) -> CoordFires?

-- one list's cursor (nil when its events make none) and its events by id
export type Cursor = { cursor: EventCursor.EventCursor?, byId: { [string]: RoomEvent } }

-- a forced scene's room (forcedRoom) and its event cursors
export type Forced = { room: RoomShow.RoomShow, events: Cursor, calmEvents: Cursor, puffs: Cursor }

export type Track = {
	prepared: PreparedTrackTypes.PreparedTrack?,
	key: string,
	duration: number,
	logged: boolean,
	config: ShowConfig?,
	heads: Show?,
	scenes: { [SceneId]: boolean },
	beats: BeatMap.BeatMap?,
	firstBeat: number,
	lastBeat: number,
	out: { FixtureIntent },
	held: { FixtureIntent },
	onsetTimes: { number },
	refused: { boolean },
	room: RoomShow.RoomShow?,
	clock: RoomTypes.BeatClock?,
	events: Cursor,
	calmEvents: Cursor,
	puffs: Cursor,
	-- the forced scenes' rooms by scene, false for one that failed (forcedRoom)
	forced: { [SceneId]: Forced | false },
	sample: RoomTypes.BeatSample,
	state: RoomTypes.SemanticState,
	inputs: RoomTypes.RoomInputs,
	flagged: { [string]: boolean },
	flashMaxRate: number,
	reduceMotion: boolean,
}

local NO_CURSOR: Cursor = table.freeze({ cursor = nil, byId = table.freeze({}) })

local VenueTrack = {}

VenueTrack.NoCursor = NO_CURSOR

function VenueTrack.lastAtOrBefore(times: { number }, t: number): number
	local lo, hi = 1, #times
	local found = 0
	while lo <= hi do
		local mid = (lo + hi) // 2
		if times[mid] <= t then
			found, lo = mid, mid + 1
		else
			hi = mid - 1
		end
	end
	return found
end

-- the heads' config with the venue's set, event beats and transition window
local function headsConfig(deps: Deps, trackKey: string, duration: number): Outcome<ShowConfig>
	local made =
		EclipseShow.config(deps.manifest, deps.kit, deps.tracks, trackKey, duration, deps.baselineSource, deps.warn)
	if not made.ok then
		return made
	end
	local config = table.clone(made.value)
	config.set = if table.find(deps.hardTracks, trackKey) ~= nil then ShowNames.SetKind.Hard else ShowNames.SetKind.Club
	local beats = deps.show.EventBeats
	local own = if beats ~= nil then beats[trackKey] else nil
	if own ~= nil then
		config.eventBeats = own
	end
	if deps.show.TransitionBeats ~= nil then
		config.transitionBeats = deps.show.TransitionBeats
	end
	if deps.speedScale ~= nil then
		local scan = table.clone(config.baselineScan)
		scan.speedScale = deps.speedScale
		config.baselineScan = scan
	end
	return { ok = true, value = config }
end

local function cursorOf(list: { RoomEvent }, what: string, track: string, warnOnce: ClubWarn.Warner): Cursor
	if #list == 0 then
		return NO_CURSOR
	end
	local made = EventCursor.new(RoomEvents.cursorEvents(list))
	if not made.ok then
		warnOnce(what .. " make no cursor; none fire", track .. ": " .. made.reason)
		return NO_CURSOR
	end
	return { cursor = made.value, byId = RoomEvents.byId(list) }
end

-- the heads' onsets under comfort for the room's flash plan (show.onsets, sorted by time then id; none when it
-- fails or raises, warned once)
local function onsetsOf(show: Show, comfort: ComfortPolicy, warnOnce: ClubWarn.Warner): { Onset }
	local ok, result = pcall(show.onsets, comfort)
	if not ok then
		warnOnce(
			"the heads' onsets raised; the room plans without them",
			show.score.trackKey .. ": " .. tostring(result)
		)
		return {}
	end
	local listed: Outcome<{ Onset }> = result
	if not listed.ok then
		warnOnce("the heads' onsets failed; the room plans without them", show.score.trackKey .. ": " .. listed.reason)
		return {}
	end
	return listed.value
end

-- drops the track's room (its show, gate fates and cursors), so a recompile starts clean
local function clearRoom(t: Track)
	t.room, t.clock = nil, nil
	table.clear(t.onsetTimes)
	table.clear(t.refused)
	t.events, t.calmEvents, t.puffs = NO_CURSOR, NO_CURSOR, NO_CURSOR
	table.clear(t.forced)
end

-- the coordination layer's fires in place of the engine's onsets inside the spans it drives the lasers in (brief 85):
-- the engine's onsets there dropped, so they take no laser's flash turn, and the layer's fires appended
-- (the feed's, LaserEngine.coordOnsets'); a raise of the feed is warned once and keeps the engine's onsets alone
local function withCoord(
	deps: Deps,
	host: LaserHost.Host,
	key: string,
	analysis: TrackAnalysis,
	reduceMotion: boolean,
	priority: number,
	listed: { Onset },
	what: string,
	warnOnce: ClubWarn.Warner
): { Onset }
	local feed = deps.coord
	if feed == nil then
		return listed
	end
	local _, map = LaserHost.engine(host, key, analysis)
	if map == nil then
		return listed
	end
	local beats: BeatMap.BeatMap = map
	local function beatTime(beat: number): number
		local t = BeatMap.timeAt(beats, beat)
		return if t ~= nil then t else math.huge
	end
	local ok, result = pcall(feed, key, host, analysis, reduceMotion, beatTime, priority)
	if not ok then
		warnOnce(
			"the coordination layer's laser fires raised; the room plans the engine's",
			what .. ": " .. tostring(result)
		)
		return listed
	end
	local fires: CoordFires? = result
	if fires == nil then
		return listed
	end
	local kept: { Onset } = {}
	for _, onset in listed do
		local inside = false
		for _, span in fires.spans do
			if onset.time >= beatTime(span.startBeat) and onset.time < beatTime(span.endBeat) then
				inside = true
				break
			end
		end
		if not inside then
			table.insert(kept, onset)
		end
	end
	for _, onset in fires.onsets do
		table.insert(kept, onset)
	end
	return kept
end

-- the laser engine's onsets for the track (nil with no engine: the laser rows' own), the coordination layer's in place
-- of them where it drives the lasers (withCoord); a raise is warned once, detail what, and plans no laser onset, so the
-- engine's hits flash nowhere
local function laserOnsetsOf(
	deps: Deps,
	room: RoomVenue,
	key: string,
	analysis: TrackAnalysis,
	reduceMotion: boolean,
	what: string,
	warnOnce: ClubWarn.Warner
): { Onset }?
	local host = room.laserHost
	if host == nil then
		return nil
	end
	local priority = room.lasers.params.onsetPriority
	local ok, result = pcall(LaserHost.onsets, host, key, analysis, priority)
	if not ok then
		warnOnce("the laser engine's onsets raised; the room plans no laser flash", what .. ": " .. tostring(result))
		return {}
	end
	local listed: { Onset }? = result
	if listed == nil then
		return {}
	end
	return withCoord(deps, host, key, analysis, reduceMotion, priority, listed, what, warnOnce)
end

-- the venue's RoomShow over score with the heads' onsets, or nil (warned once, detail what)
local function roomOf(
	deps: Deps,
	t: Track,
	score: ShowTypes.ShowScore,
	clock: RoomTypes.BeatClock,
	headOnsets: { Onset },
	what: string,
	warnOnce: ClubWarn.Warner
): RoomShow.RoomShow?
	local room, config = deps.room :: RoomVenue, t.config :: ShowConfig
	local key = t.key
	local cuesOf = deps.trackCues
	local laserOnsets = laserOnsetsOf(deps, room, key, config.analysis, t.reduceMotion, what, warnOnce)
	local ok, result = pcall(RoomShow.compile, {
		trackKey = key,
		analysis = config.analysis,
		clock = clock,
		score = score,
		trackCues = if cuesOf ~= nil then cuesOf(key, config.analysis) else nil,
		rows = room.rows,
		semantic = room.semantic,
		lasers = room.lasers,
		arch = room.arch,
		atmosphere = room.atmosphere(key, clock),
		events = room.events,
		flash = room.flash,
		flashTolerance = room.flashTolerance,
		headOnsets = headOnsets,
		laserOnsets = laserOnsets,
	})
	if not ok then
		warnOnce("the room's compile raised; the room keeps today's code", what .. ": " .. tostring(result))
		return nil
	end
	local made: Outcome<RoomShow.RoomShow> = result
	if not made.ok then
		warnOnce("the room doesn't compile; the room keeps today's code", what .. ": " .. made.reason)
		return nil
	end
	local r: RoomShow.RoomShow = made.value
	if #r.cues.missing > 0 then
		warnOnce("scenes with no room row keep today's room", what .. ": " .. table.concat(r.cues.missing, ", "))
	end
	return r
end

local function hasPreparedPolicy(data: PreparedTrackTypes.PreparedTrack, comfort: ComfortPolicy): boolean
	for _, variant in data.roomVariants do
		if
			variant.policy.flashMaxRate == comfort.flashMaxRate
			and variant.policy.reduceMotion == comfort.reduceMotion
		then
			return true
		end
	end
	return false
end

local function applyPreparedRoom(t: Track, comfort: ComfortPolicy, warnOnce: ClubWarn.Warner): boolean
	local data = t.prepared
	assert(data ~= nil, "VenueTrack: no prepared track")
	clearRoom(t)
	t.flashMaxRate, t.reduceMotion = comfort.flashMaxRate, comfort.reduceMotion
	t.clock = data.clock
	for _, variant in data.roomVariants do
		if
			variant.policy.flashMaxRate == comfort.flashMaxRate
			and variant.policy.reduceMotion == comfort.reduceMotion
		then
			if variant.room ~= nil then
				local r = RoomShow.hydrate(variant.room)
				t.room = r
				t.onsetTimes, t.refused = table.clone(variant.onsetTimes), table.clone(variant.refused)
				t.events = cursorOf(r.events, "the prepared room events", t.key, warnOnce)
				t.calmEvents = cursorOf(r.calmEvents, "the prepared calm events", t.key, warnOnce)
				t.puffs = cursorOf(r.puffs, "the prepared puffs", t.key, warnOnce)
			end
			return true
		end
	end
	warnOnce("the requested comfort policy has no prepared room; compiling this policy only", t.key)
	return false
end

function VenueTrack.compileRoom(deps: Deps, t: Track, comfort: ComfortPolicy, warnOnce: ClubWarn.Warner)
	if t.prepared ~= nil and applyPreparedRoom(t, comfort, warnOnce) then
		return
	end
	clearRoom(t)
	t.flashMaxRate, t.reduceMotion = comfort.flashMaxRate, comfort.reduceMotion
	local room, config, show = deps.room, t.config, t.heads
	if room == nil or config == nil or show == nil then
		return
	end
	local key = t.key
	local clock = Beat.build(config.analysis, room.beatsPerBar)
	if not clock.ok then
		warnOnce("the track has no beat clock; the room keeps today's code", key .. ": " .. clock.reason)
		return
	end
	local headOnsets = onsetsOf(show, comfort, warnOnce)
	local r = roomOf(deps, t, show.score, clock.value, headOnsets, key, warnOnce)
	if r == nil then
		return
	end
	t.room, t.clock = r, clock.value
	for i, onset in headOnsets do
		t.onsetTimes[i] = onset.time
		t.refused[i] = not r.headsGate(onset.time)
	end
	t.events = cursorOf(r.events, "the room's events", key, warnOnce)
	t.calmEvents = cursorOf(r.calmEvents, "the room's calm events", key, warnOnce)
	t.puffs = cursorOf(r.puffs, "the atmosphere's puffs", key, warnOnce)
end

-- the forced scene's room, compiled (no cache read; the track's room compiled, so its clock is set): nil, warned once,
-- when it fails
local function compileForced(deps: Deps, t: Track, scene: SceneId, warnOnce: ClubWarn.Warner): Forced?
	local config, show, beats = t.config :: ShowConfig, t.heads :: Show, t.beats :: BeatMap.BeatMap
	local clock = t.clock :: RoomTypes.BeatClock
	local what = t.key .. " " .. scene
	local score = table.clone(show.score)
	score.cues = { ScenePlan.forcedCue(config, scene, beats) }
	score.notes = nil
	score.fallback = nil
	local r = roomOf(deps, t, table.freeze(score), clock, {}, what, warnOnce)
	if r == nil then
		return nil
	end
	return {
		room = r,
		events = cursorOf(r.events, "the forced room's events", what, warnOnce),
		calmEvents = cursorOf(r.calmEvents, "the forced room's calm events", what, warnOnce),
		puffs = cursorOf(r.puffs, "the forced room's puffs", what, warnOnce),
	}
end

function VenueTrack.forcedRoom(deps: Deps, t: Track, scene: SceneId, warnOnce: ClubWarn.Warner): Forced?
	if scene == ShowNames.SceneId.Baseline or t.scenes[scene] ~= true then
		return nil
	end
	if deps.room == nil or t.config == nil or t.heads == nil or t.beats == nil or t.room == nil then
		return nil
	end
	local cached = t.forced[scene]
	if cached == nil then
		local made: Forced? = nil
		if
			t.prepared ~= nil
			and hasPreparedPolicy(t.prepared, { flashMaxRate = t.flashMaxRate, reduceMotion = t.reduceMotion })
		then
			local variants = t.prepared.forced[scene]
			if variants ~= nil then
				for _, variant in variants do
					if
						variant.policy.flashMaxRate == t.flashMaxRate
						and variant.policy.reduceMotion == t.reduceMotion
						and variant.room ~= nil
					then
						local r = RoomShow.hydrate(variant.room)
						made = {
							room = r,
							events = cursorOf(r.events, "the prepared forced events", t.key, warnOnce),
							calmEvents = cursorOf(r.calmEvents, "the prepared forced calm events", t.key, warnOnce),
							puffs = cursorOf(r.puffs, "the prepared forced puffs", t.key, warnOnce),
						}
						break
					end
				end
			end
		else
			made = compileForced(deps, t, scene, warnOnce)
		end
		t.forced[scene] = if made ~= nil then made else false
		return made
	end
	return if cached == false then nil else cached :: Forced
end

function VenueTrack.comfortChanged(t: Track, comfort: ComfortPolicy): boolean
	return t.flashMaxRate ~= comfort.flashMaxRate or t.reduceMotion ~= comfort.reduceMotion
end

local function newTrack(deps: Deps, trackKey: string, duration: number, comfort: ComfortPolicy): Track
	return {
		key = trackKey,
		duration = duration,
		logged = deps.tracks[trackKey] ~= nil,
		scenes = {},
		firstBeat = 0,
		lastBeat = 0,
		out = table.create(#deps.manifest.fixtures),
		held = table.create(#deps.manifest.fixtures),
		onsetTimes = {},
		refused = {},
		events = NO_CURSOR,
		calmEvents = NO_CURSOR,
		puffs = NO_CURSOR,
		forced = {},
		sample = Beat.newSample(),
		state = Semantic.newState(),
		inputs = {
			beat = 0,
			beatSeconds = 0,
			-- RoomShow's own starting accent (its output's), for a venue with no accent policy
			accent = RoomNames.Accent.AccentA,
			allAccent = false,
			energy = 0,
			reduceMotion = false,
			flashMaxRate = 0,
		},
		flagged = {},
		flashMaxRate = comfort.flashMaxRate,
		reduceMotion = comfort.reduceMotion,
	}
end

local function compileTrack(
	deps: Deps,
	trackKey: string,
	duration: number,
	comfort: ComfortPolicy,
	warnOnce: ClubWarn.Warner,
	sceneData: PreparedSceneData.SceneNumerics?
): Track
	local t = newTrack(deps, trackKey, duration, comfort)
	local config = headsConfig(deps, trackKey, duration)
	if not config.ok then
		warnOnce("the heads' config fails; the heads and room keep today's code", trackKey .. ": " .. config.reason)
		return t
	end
	local ok, result = pcall(ShowCore.new, config.value, sceneData)
	if not ok then
		warnOnce(
			"the heads' compile raised; the heads and room keep today's code",
			trackKey .. ": " .. tostring(result)
		)
		return t
	end
	local built: Outcome<Show> = result
	if not built.ok then
		warnOnce("the heads don't compile; the heads and room keep today's code", trackKey .. ": " .. built.reason)
		return t
	end
	local show: Show = built.value
	t.config, t.heads = config.value, show
	for _, id: SceneId in config.value.scenes do
		t.scenes[id] = true
	end
	local beats = BeatMap.fromAnalysis(config.value.analysis)
	if beats.ok then
		t.beats, t.firstBeat = beats.value, beats.value.firstBeat
		t.lastBeat = beats.value.firstBeat + #beats.value.times - 1
	end
	VenueTrack.compileRoom(deps, t, comfort, warnOnce)
	return t
end

function VenueTrack.compile(
	deps: Deps,
	trackKey: string,
	duration: number,
	comfort: ComfortPolicy,
	warnOnce: ClubWarn.Warner
): Track
	return compileTrack(deps, trackKey, duration, comfort, warnOnce, nil)
end

-- The compact path injects only numerical scene constants. Every other planner runs its authoritative code.
function VenueTrack.compileNumerics(
	deps: Deps,
	data: PreparedSceneData.TrackNumerics,
	comfort: ComfortPolicy,
	warnOnce: ClubWarn.Warner
): Track
	assert(data.kind == PreparedSceneData.Kind, "VenueTrack: expected compact scene-numerics contract")
	assert(
		data.schemaVersion == PreparedSceneData.SchemaVersion and data.inputVersion == PreparedSceneData.InputVersion,
		"VenueTrack: stale scene numerics"
	)
	assert(data.venueId == deps.venueId, "VenueTrack: numerical venue mismatch")
	local analysis = deps.tracks[data.trackKey]
	assert(
		analysis ~= nil and analysis.revision == data.analysisRevision and analysis.duration == data.duration,
		"VenueTrack: stale numerical analysis"
	)
	local config = headsConfig(deps, data.trackKey, data.duration)
	assert(config.ok, "VenueTrack: numerical config is invalid")
	local specs = config.value.specs
	if specs ~= nil then
		for _, id: SceneId in config.value.scenes do
			if id ~= ShowNames.SceneId.Baseline and specs[id] ~= nil then
				assert(data.scenes[id] ~= nil, "VenueTrack: numerical scene is missing for " .. id)
			end
		end
	end
	return compileTrack(deps, data.trackKey, data.duration, comfort, warnOnce, data.scenes)
end

-- First-song experiment projection from the complete immutable oracle; no numerical preparation is repeated.
function VenueTrack.extractNumerics(data: PreparedTrackTypes.PreparedTrack): PreparedSceneData.TrackNumerics
	local scenes: PreparedSceneData.SceneNumerics = {}
	for id, scene in data.heads.compiled.scenes do
		scenes[id] = scene.data
	end
	for _, forced in data.heads.forced do
		for id, scene in forced.scenes do
			scenes[id] = scene.data
		end
	end
	return {
		kind = PreparedSceneData.Kind,
		schemaVersion = PreparedSceneData.SchemaVersion,
		inputVersion = PreparedSceneData.InputVersion,
		venueId = data.venueId,
		trackKey = data.trackKey,
		duration = data.duration,
		analysisRevision = data.heads.config.analysis.revision,
		scenes = scenes,
	}
end

-- Export all planning choices offline, including every configured forced scene and comfort policy.
function VenueTrack.prepare(
	deps: Deps,
	trackKey: string,
	duration: number,
	policies: { ComfortPolicy }
): Outcome<PreparedTrackTypes.PreparedTrack>
	if #policies == 0 then
		return { ok = false, reason = ShowNames.Reason.InvalidInput }
	end
	local config = headsConfig(deps, trackKey, duration)
	if not config.ok then
		return { ok = false, reason = config.reason }
	end
	local heads = ShowCore.prepare(config.value)
	if not heads.ok then
		return { ok = false, reason = heads.reason }
	end
	local variants: { PreparedTrackTypes.RoomVariant } = {}
	local forced: { [SceneId]: { PreparedTrackTypes.RoomVariant } } = {}
	local forcedRooms: { [SceneId]: RoomShow.PreparedRoom | false } = {}
	local clock: RoomTypes.BeatClock? = nil
	local warnOnce = ClubWarn.new(deps.venueId, deps.warn)
	for _, policy in policies do
		local t = newTrack(deps, trackKey, duration, policy)
		t.config, t.heads = config.value, ShowCore.hydrate(heads.value, deps.baselineSource)
		t.beats = heads.value.compiled.map
		for _, scene: SceneId in config.value.scenes do
			t.scenes[scene] = true
		end
		VenueTrack.compileRoom(deps, t, policy, warnOnce)
		if deps.room ~= nil and t.room == nil then
			return { ok = false, reason = ShowNames.Reason.InvalidInput }
		end
		clock = t.clock
		local tolerance = if deps.room ~= nil then deps.room.flashTolerance else 0
		table.insert(variants, {
			policy = table.clone(policy),
			room = if t.room ~= nil then RoomShow.export(t.room, tolerance) else nil,
			onsetTimes = t.onsetTimes,
			refused = t.refused,
		})
		for _, scene: SceneId in config.value.scenes do
			local list = forced[scene]
			if list == nil then
				list = {}
				forced[scene] = list
			end
			local saved: (RoomShow.PreparedRoom | false)? = forcedRooms[scene]
			if saved == nil then
				-- Forced rooms have no head onsets and already contain normal/calm flash plans.
				local r = VenueTrack.forcedRoom(deps, t, scene, warnOnce)
				if deps.room ~= nil and scene ~= ShowNames.SceneId.Baseline and r == nil then
					return { ok = false, reason = ShowNames.Reason.InvalidInput }
				end
				if r ~= nil then
					saved = RoomShow.export(r.room, tolerance)
				else
					saved = false
				end
				assert(saved ~= nil, "VenueTrack: forced room preparation has no result")
				forcedRooms[scene] = saved
			end
			table.insert(list, {
				policy = table.clone(policy),
				room = if saved ~= false then saved else nil,
				onsetTimes = {},
				refused = {},
			})
		end
	end
	return {
		ok = true,
		value = {
			schemaVersion = PreparedTrackTypes.SchemaVersion,
			inputVersion = PreparedTrackTypes.InputVersion,
			venueId = deps.venueId,
			trackKey = trackKey,
			duration = duration,
			heads = heads.value,
			clock = clock,
			roomVariants = variants,
			forced = forced,
		},
	}
end

function VenueTrack.hydrate(
	deps: Deps,
	data: PreparedTrackTypes.PreparedTrack,
	comfort: ComfortPolicy,
	warnOnce: ClubWarn.Warner
): Track
	assert(
		data.schemaVersion == PreparedTrackTypes.SchemaVersion and data.inputVersion == PreparedTrackTypes.InputVersion,
		"VenueTrack: stale prepared data"
	)
	assert(data.venueId == deps.venueId, "VenueTrack: prepared venue mismatch")
	local analysis = deps.tracks[data.trackKey]
	if analysis ~= nil then
		assert(
			analysis.revision == data.heads.config.analysis.revision and analysis.duration == data.duration,
			"VenueTrack: stale prepared analysis"
		)
	end
	local t = newTrack(deps, data.trackKey, data.duration, comfort)
	t.prepared = data
	t.config = PreparedShow.bindConfig(data.heads.config, deps.baselineSource)
	t.heads = ShowCore.hydrate(data.heads, deps.baselineSource)
	for _, scene: SceneId in data.heads.config.scenes do
		t.scenes[scene] = true
	end
	local map = data.heads.compiled.map
	t.beats, t.firstBeat, t.lastBeat = map, map.firstBeat, map.firstBeat + #map.times - 1
	VenueTrack.compileRoom(deps, t, comfort, warnOnce)
	return t
end

return table.freeze(VenueTrack)
