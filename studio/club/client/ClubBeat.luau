--!strict
-- ClubBeat: the club's shared beat for its consumers (brief 41 item 20; docs/detail-notes/show-control/
-- b4-consumers-contract.md): the camera shake, the DJs, the dancers and the club NPCs take their musical timing from
-- the show's canonical beat (Show/Beat over Show/TrackData) and its semantic events (Show/Semantic) through this one
-- module, on the server and on every client. Pure Luau: no Roblox API, no Kit, every value passed in through Deps.
--
--   ClubBeat.new(deps: Deps) -> Source
--       one venue's source over its tracks' analyses; nothing here assumes a venue, and two sources share nothing (all
--       state lives in the Source and Follower objects; the module holds only frozen constants). Deps: venue (its name,
--       source.venue, for the caller's warnings), tracks (Show/TrackData), tempo (ECLIPSE: Kit.ClubLife.Tempo), beatsPerBar
--       (Kit.ClubLife.BarBeats), params (Show/RoomTypes.SemanticParams, ECLIPSE's from Kit.ClubLife.ShowBeat; accent
--       nil: no accent events) and cuesOf (a track's cues, ECLIPSE's ClubBeat.parseCues of its published
--       CueMap_<key>; nil: no peaks)
--   source:track(key: string?) -> (Track?, string?)
--       the key's Track, built once and kept (a failure is kept too, so it is built once): nil plus a reason
--       (ClubBeat.Reason) when the key is nil, has no TrackData, has no tempo (none in Kit and BeatMap.meanBpm nil),
--       or its beat clock, semantic stream or event cursor fails to build. A Track's bpm is Kit.ClubLife.Tempo[key]
--       when set, else BeatMap.meanBpm of its analysis. The caller warns once and falls back to today's timing
--   ClubBeat.beats(track, seconds) -> number?   beats since the grid's zero (the first downbeat) at song seconds;
--                                               nil when seconds is non-finite. `% 1` is the beat's phase
--   ClubBeat.timeAt(track, beats) -> number?    the song seconds of a grid beat (the inverse of beats inside the map)
--   ClubBeat.sample(track, seconds, out) -> boolean   Beat.sample into a Beat.newSample buffer
--   ClubBeat.state(track, seconds, out) -> boolean    Semantic.at into a Semantic.newState buffer
--   ClubBeat.newSample() -> BeatSample, ClubBeat.newState() -> SemanticState   the buffers (Beat's and Semantic's)
--   ClubBeat.phrases(track) -> { number }       the song seconds of each phrase start, ascending (the clock's phrase
--                                               beats through the beat map); a new frozen list each call, so a caller
--                                               keeps it per track rather than calling it per frame
--   ClubBeat.follow() -> Follower               a seek-safe event follower over the current track
--   follower:step(track: Track?, seconds: number, now: number, paused: boolean, seekJump: number) -> { SemanticEvent }
--       the events crossed since the last step (Show/EventCursor, each at most once and only while no later than its
--       maxLate). A first step or a new track (another key, or the same key back by more than seekJump: a restart)
--       within seekJump of the track's start fires the events in [0, seconds], as CueClock fires a start's cues;
--       joined further in, a seek (seconds more than seekJump off where the last step and the server time since put
--       it; paused, off the last seconds) or a nil track resets the follower and returns nothing, so nothing replays.
--       Paused, nothing fires. A step with nothing returns one shared frozen empty list; treat every result as
--       read-only
--   ClubBeat.isPeak(e)   a peak event (a drop cue);   ClubBeat.isMajor(e)   a peak whose cue is flagged peak;
--   ClubBeat.isDrop(e)   a section event whose label is a drop
--   ClubBeat.parseCues(map: string?) -> ({ Cue }, { string })
--       a published cue map's cues as Semantic reads them (ClubCues.parse's, typed by Show/ShowNames.CueKind), and the
--       entries ClubCues.parse could not read
--   ClubBeat.Reason      the reasons track returns
-- The follower's seek and start rules are CueClock.step's (ServerScriptService.DalbitClub.CueClock, which a client
-- can't require).
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubBeat. Mirror of studio/club/client/ClubBeat.luau in the project
-- folder. Tested by studio/club/tests/clubbeat.luau.
local Beat = require("./Show/Beat")
local BeatMap = require("./Show/BeatMap")
local ClubCues = require("./ClubCues")
local EventCursor = require("./Show/EventCursor")
local RoomNames = require("./Show/RoomNames")
local RoomTypes = require("./Show/RoomTypes")
local Semantic = require("./Show/Semantic")
local ShowNames = require("./Show/ShowNames")
local ShowTypes = require("./Show/ShowTypes")
local TrackCues = require("./Show/TrackCues")

type BeatClock = RoomTypes.BeatClock
type BeatSample = RoomTypes.BeatSample
type SemanticEvent = RoomTypes.SemanticEvent
type SemanticState = RoomTypes.SemanticState
type SemanticStream = RoomTypes.SemanticStream
type EventCursor = EventCursor.EventCursor

export type Cue = TrackCues.Cue

export type Track = {
	key: string,
	-- the track's nominal tempo: Kit.ClubLife.Tempo[key] when set, else the analysis's own (BeatMap.meanBpm)
	bpm: number,
	clock: BeatClock,
	stream: SemanticStream,
	-- the musical beat number of the grid's zero: the first downbeat (bar 0's start)
	zero: number,
}

export type Deps = {
	venue: string,
	tracks: { [string]: ShowTypes.TrackAnalysis },
	tempo: { [string]: number },
	beatsPerBar: number,
	params: RoomTypes.SemanticParams,
	cuesOf: (key: string) -> { Cue }?,
}

export type Source = {
	venue: string,
	track: (self: Source, key: string?) -> (Track?, string?),
}

export type Follower = {
	step: (
		self: Follower,
		track: Track?,
		seconds: number,
		now: number,
		paused: boolean,
		seekJump: number
	) -> { SemanticEvent },
}

local REASON = table.freeze({
	NoKey = "no track key",
	NoData = "no TrackData for the key",
	BeatFailed = "the beat clock failed to build",
	SemanticFailed = "the semantic stream failed to build",
	CursorFailed = "the event cursor failed to build",
	NoTempo = "no Kit tempo and no tempo from the beat knots",
})

local NONE: { SemanticEvent } = table.freeze({})

-- ClubCues' kinds as Show/ShowNames.CueKind, by their shared spelling
local Kind = ShowNames.CueKind

local function cueKind(name: string): ShowTypes.CueKind?
	if name == Kind.Drop then
		return Kind.Drop
	elseif name == Kind.Burst then
		return Kind.Burst
	elseif name == Kind.Break then
		return Kind.Break
	elseif name == Kind.Build then
		return Kind.Build
	end
	return nil
end

local ClubBeat = {}
ClubBeat.Reason = REASON

-- the song seconds of each phrase start (beat numbers in the clock), frozen
local function phraseTimes(clock: BeatClock): { number }
	local out = table.create(#clock.phrases)
	for _, beat in clock.phrases do
		local t = BeatMap.timeAt(clock.map, beat)
		if t ~= nil then
			table.insert(out, t)
		end
	end
	return table.freeze(out)
end

local function build(deps: Deps, key: string): (Track?, string?)
	local analysis = deps.tracks[key]
	if analysis == nil then
		return nil, REASON.NoData
	end
	local clock = Beat.build(analysis, deps.beatsPerBar)
	if not clock.ok then
		return nil, REASON.BeatFailed
	end
	local stream = Semantic.build({
		analysis = analysis,
		clock = clock.value,
		score = nil,
		cues = deps.cuesOf(key),
		params = deps.params,
	})
	if not stream.ok then
		return nil, REASON.SemanticFailed
	end
	if not EventCursor.new(Semantic.cursorEvents(stream.value)).ok then
		return nil, REASON.CursorFailed
	end
	local downbeats = clock.value.downbeats
	local tempo = deps.tempo[key]
	local bpm = if tempo ~= nil then tempo else BeatMap.meanBpm(analysis)
	if bpm == nil then
		return nil, REASON.NoTempo
	end
	local track: Track = table.freeze({
		key = key,
		bpm = bpm,
		clock = clock.value,
		stream = stream.value,
		zero = if #downbeats > 0 then downbeats[1] else clock.value.map.firstBeat,
	})
	return track, nil
end

function ClubBeat.new(deps: Deps): Source
	local built: { [string]: Track } = {}
	local failed: { [string]: string } = {}
	local source = { venue = deps.venue }
	function source.track(_: Source, key: string?): (Track?, string?)
		if key == nil then
			return nil, REASON.NoKey
		end
		local track = built[key]
		if track ~= nil then
			return track, nil
		end
		local reason = failed[key]
		if reason ~= nil then
			return nil, reason
		end
		local made, why = build(deps, key)
		if made == nil then
			local said = if why ~= nil then why else REASON.NoData
			failed[key] = said
			return nil, said
		end
		built[key] = made
		return made, nil
	end
	return source :: Source
end

function ClubBeat.beats(track: Track, seconds: number): number?
	local beat = BeatMap.beatAt(track.clock.map, seconds)
	return if beat ~= nil then beat - track.zero else nil
end

function ClubBeat.timeAt(track: Track, beats: number): number?
	return BeatMap.timeAt(track.clock.map, beats + track.zero)
end

function ClubBeat.sample(track: Track, seconds: number, out: BeatSample): boolean
	return Beat.sample(track.clock, seconds, out)
end

function ClubBeat.state(track: Track, seconds: number, out: SemanticState): boolean
	return Semantic.at(track.stream, seconds, out)
end

ClubBeat.newSample = Beat.newSample
ClubBeat.newState = Semantic.newState

function ClubBeat.phrases(track: Track): { number }
	return phraseTimes(track.clock)
end

function ClubBeat.follow(): Follower
	local current: Track? = nil
	local cursor: EventCursor? = nil
	local epoch = 0
	local lastSeconds: number? = nil
	local lastNow: number? = nil
	local follower = {}

	-- starts a new epoch at seconds, on a new cursor when the track changed
	local function restart(track: Track, seconds: number, now: number)
		if track ~= current or cursor == nil then
			local made = EventCursor.new(Semantic.cursorEvents(track.stream))
			cursor = if made.ok then made.value else nil
			current = track
		end
		epoch += 1
		if cursor ~= nil then
			cursor.reset(epoch, seconds)
		end
		lastSeconds, lastNow = seconds, now
	end

	function follower.step(
		_: Follower,
		track: Track?,
		seconds: number,
		now: number,
		paused: boolean,
		seekJump: number
	): { SemanticEvent }
		if track == nil or not BeatMap.isFinite(seconds) or not BeatMap.isFinite(now) then
			current, cursor, lastSeconds, lastNow = nil, nil, nil, nil
			return NONE
		end
		local last, lastAt = lastSeconds, lastNow
		if track ~= current or cursor == nil or last == nil or lastAt == nil or seconds < last - seekJump then
			-- a start: within seekJump of the track's start (and playing), the window opens just before 0, so a cue in
			-- [0, seconds] fires; joined further in, or paused, nothing fires
			if paused or seconds > seekJump then
				restart(track, seconds, now)
				return NONE
			end
			restart(track, -seekJump, now)
		else
			local expected = if paused then last else last + (now - lastAt)
			if math.abs(seconds - expected) > seekJump then
				restart(track, seconds, now)
				return NONE
			end
		end
		lastNow = now
		if paused then
			return NONE
		end
		lastSeconds = seconds
		local fired = (cursor :: EventCursor).advance(epoch, seconds, false)
		if fired == nil or #fired == 0 then
			return NONE
		end
		local out: { SemanticEvent } = table.create(#fired)
		for _, event in fired do
			local semantic = Semantic.byId(track.stream, event.id)
			if semantic ~= nil then
				table.insert(out, semantic)
			end
		end
		return out
	end
	return follower :: Follower
end

function ClubBeat.isPeak(e: SemanticEvent): boolean
	return e.kind == RoomNames.SemanticKind.Peak
end

function ClubBeat.isMajor(e: SemanticEvent): boolean
	return e.kind == RoomNames.SemanticKind.Peak and e.major == true
end

function ClubBeat.isDrop(e: SemanticEvent): boolean
	return e.kind == RoomNames.SemanticKind.Section and e.section == ShowNames.SectionLabel.Drop
end

function ClubBeat.parseCues(map: string?): ({ Cue }, { string })
	local parsed, bad = ClubCues.parse(map)
	local cues: { Cue } = table.create(#parsed)
	for _, cue in parsed do
		local kind: ShowTypes.CueKind? = cueKind(cue.kind)
		if kind ~= nil then
			local known: ShowTypes.CueKind = kind
			table.insert(cues, { t = cue.t, kind = known, peak = cue.peak })
		else
			table.insert(bad, cue.kind)
		end
	end
	return cues, bad
end

return table.freeze(ClubBeat)
