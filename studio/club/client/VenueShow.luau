--!strict
-- One venue's show session (brief 41 items 16, 20 and 21, docs/detail-notes/show-control/venues.md section 4): it runs
-- the venue's whole show for the playing track, the heads (ShowCore through EclipseShow's config) and the room
-- (Show/RoomShow), so the rig's parts (RaveShow, RaveRigRoom, RoomHaze, RoomBlasts) only render. Pure Luau, no Roblox
-- API and no Kit: the venue's values arrive in deps (VenueTrack.Deps) and everything mutable is the session's own, so
-- two venues' sessions step side by side.
--   VenueShow.new(deps: VenueTrack.Deps) -> Session
--     a session over one venue
--   session.prepare(trackKey, duration?, comfort) -> boolean
--     uses compact scene numerics through deps.numerics; deps.prepared is an offline full-payload comparison seam.
--     With no loader it uses VenueTrack.compile as the offline oracle.
--     Unsupported development tracks compile only when requested. true once prepared
--     (a family that failed is cached as failed, warned once). A logged track (deps.tracks) compiles once per key, its
--     duration unused; any other track once per (key, duration), and not at all (false, no warning) while its duration
--     is nil or not positive (an AudioPlayer before its asset loads). A track deps.tracks doesn't hold plays BASELINE
--     alone on EclipseShow's steady analysis (brief 41 item 18), warned once per key when it first compiles, naming it
--   session.step(input: Input) -> Frame
--     this frame's show, into the session's one frame record (the same table every step; read-only to callers):
--       - the track: input.trackKey's compiled track, compiled here on its first frame when prepare didn't run; no
--         track (or one not compilable yet) gives an empty frame: headCount 0, room nil, no events. A comfort other
--         than the one its room was compiled under (the player's flash rate or reduce motion) recompiles the room
--         (VenueTrack.compileRoom selects its saved variant for a prepared track), resetting the cursors;
--       - the forced scene: input.scene when the track's config lists it (an unlisted one keeps the plan for the heads
--         and the room, warned once per track and scene), else nil, the plan;
--       - the heads, with deps.show.Heads on and a compiled Show: show.evaluate (or evaluateForced with the forced scene)
--         into the track's intents, frame.heads and frame.headCount. Through the room's headsGate: the last heads' onset
--         at or before songTime whose flash the guard refused (read once at compile) holds the pulse at its floor until
--         the next onset, the frame evaluated under the held comfort (reduceMotion true, comfort's flashMaxRate) into a
--         second intents table, frame.headsHeld true. Not under reduced motion (nothing pulses) or a forced scene;
--       - the room, with a compiled RoomShow: the track's (the plan's), or under a forced scene its forced room
--         (VenueTrack.forcedRoom: the saved scene row over the whole track, bound on the scene's first frame, a frame
--         that allocates, then cached; none for a forced BASELINE or a forced room that failed, so the room has no
--         intent and today's code runs). Beat.sample and Semantic.at at songTime give the inputs (the beat, its
--         period, the semantic accent, allAccent and energy; the accent RoomShow's starting one where the policy has
--         none) and RoomShow.evaluate fills frame.room (show.output) and frame.row; frame.accent, allAccent and energy
--         are the semantic state's. A row with a has* flag false is warned once per track and flag (hasAtmosphere only
--         for a venue with zones). frame.roomShow is the compiled RoomShow (RoomHaze's frame.puffs is its puffs);
--       - the events: the frame's room's events (calmEvents under input.comfort.reduceMotion) and puffs, each through
--         its own EventCursor (skip_on_seek): a track change, a forced scene's change (the plan's room and a forced
--         one, or two forced ones), a switch between the two lists and input.jumped reset them,
--         so a seek or a join never replays a burst (I06). frame.events and frame.puffs are the RoomEvents fired this
--         frame (RoomBlasts' and RoomHaze's), in (time, id) order, buffers reused every frame.
--   session.sceneAt(trackKey, songTime, scene?) -> SceneId?
--     the heads' scene at songTime, on the heads' beat map (no room needed): with scene, a scene the track's config
--     lists, that scene within the track's beats (the forced cue spans them); else the score cue's at songTime's beat.
--     nil before the track is compiled, outside its beats or where no cue covers the beat (BASELINE). Allocates nothing
--   session.blastsSource() -> RoomBlasts.Source
--     the compiled tracks as RoomBlasts' event source, always the plan's (RoomBlasts keeps one list per track, so a
--     forced scene doesn't reach the blasts): events a prepared track's room.events (nil: not compiled or
--     no room), sceneAt the session's sceneAt with no forced scene (nil: none, BASELINE), accept the room's flash plan's
--     verdict (FlashGuard.accepted of RoomShow.requestId(request.family, request.id))
--   session.trackOf(trackKey) -> VenueTrack.Track?   the compiled track, for tests and diagnostics
-- Allocation per step: none after a track's first frame, beyond what ShowCore's evaluate documents and deps'
-- baselineSource returns. Names from VenueShowNames and Show/ShowNames. Test: studio/club/tests/show/venue_show.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.VenueShow. Mirror of studio/club/client/VenueShow.luau.
local Beat = require("./Show/Beat")
local BeatMap = require("./Show/BeatMap")
local FlashGuard = require("./Show/FlashGuard")
local RoomNames = require("./Show/RoomNames")
local RoomShow = require("./Show/RoomShow")
local RoomTypes = require("./Show/RoomTypes")
local Semantic = require("./Show/Semantic")
local ShowTypes = require("./Show/ShowTypes")
local ClubWarn = require("./ClubWarn")
local RoomBlasts = require("./RoomBlasts")
local VenueTrack = require("./VenueTrack")
local Names = require("./VenueShowNames")

type ComfortPolicy = ShowTypes.ComfortPolicy
type FixtureIntent = ShowTypes.FixtureIntent
type SceneId = ShowTypes.SceneId
type RoomEvent = RoomTypes.RoomEvent
type RoomRow = RoomTypes.RoomRow
type RoomAccent = RoomTypes.RoomAccent
type Track = VenueTrack.Track
type Cursor = VenueTrack.Cursor

export type Deps = VenueTrack.Deps

-- one frame's input: the playing track (nil: no music), its song time and length (nil: unknown), the player's comfort,
-- whether the music jumped (a seek or a late join), and a forced scene for the heads (nil: the plan)
export type Input = {
	trackKey: string?,
	songTime: number,
	duration: number?,
	comfort: ComfortPolicy,
	jumped: boolean,
	scene: SceneId?,
}

-- one frame's show (the header's step)
export type Frame = {
	trackKey: string?,
	heads: { FixtureIntent },
	headCount: number,
	headsHeld: boolean,
	room: RoomShow.RoomOutput?,
	row: RoomRow?,
	roomShow: RoomShow.RoomShow?,
	accent: RoomAccent,
	allAccent: boolean,
	energy: number,
	events: { RoomEvent },
	puffs: { RoomEvent },
}

export type Session = {
	prepare: (trackKey: string, duration: number?, comfort: ComfortPolicy) -> boolean,
	step: (input: Input) -> Frame,
	sceneAt: (trackKey: string, songTime: number, scene: SceneId?) -> SceneId?,
	blastsSource: () -> RoomBlasts.Source,
	trackOf: (trackKey: string) -> Track?,
}

local MODULE = Names.Module.Session
local FLAG = Names.Flag
local START_ACCENT: RoomAccent = RoomNames.Accent.AccentA
local NO_INTENTS: { FixtureIntent } = table.freeze({})

local VenueShow = {}

-- the session's mutable per-frame state, its own
type State = {
	frame: Frame,
	held: ComfortPolicy,
	epoch: number,
	trackKey: string?,
	calm: boolean?,
	-- the last frame's forced scene (nil: the plan), so a change resets the cursors
	scene: SceneId?,
}

-- the events a cursor fires this frame, as RoomEvents into out (cleared first)
local function fire(c: Cursor, epoch: number, songTime: number, jumped: boolean, out: { RoomEvent })
	table.clear(out)
	local cursor = c.cursor
	if cursor == nil then
		return
	end
	local fired = cursor.advance(epoch, songTime, jumped)
	if fired == nil then
		return
	end
	for _, shown in fired do
		local e = c.byId[shown.id]
		if e ~= nil then
			table.insert(out, e)
		end
	end
end

local function clearFrame(frame: Frame, trackKey: string?)
	frame.trackKey = trackKey
	frame.heads, frame.headCount, frame.headsHeld = NO_INTENTS, 0, false
	frame.room, frame.row, frame.roomShow = nil, nil, nil
	frame.accent, frame.allAccent, frame.energy = START_ACCENT, false, 0
	table.clear(frame.events)
	table.clear(frame.puffs)
end

-- whether the heads' last onset at or before songTime was refused by the room's guard
local function refusedAt(t: Track, songTime: number): boolean
	local i = VenueTrack.lastAtOrBefore(t.onsetTimes, songTime)
	return i > 0 and t.refused[i] == true
end

-- the forced scene the heads play: scene when the track lists it, else nil (the plan), warned once per track and scene
local function forcedOn(t: Track, scene: SceneId?, warnOnce: ClubWarn.Warner): SceneId?
	if scene == nil or t.scenes[scene] == true then
		return scene
	end
	warnOnce("the track's show doesn't list the forced scene; the heads keep the plan", t.key .. ": " .. scene)
	return nil
end

local function stepHeads(deps: Deps, s: State, t: Track, input: Input, scene: SceneId?)
	local frame, show = s.frame, t.heads
	if not deps.show.Heads or show == nil then
		return
	end
	local comfort = input.comfort
	if scene ~= nil then
		frame.heads, frame.headCount = t.out, show.evaluateForced(scene, input.songTime, comfort, t.out)
	elseif not comfort.reduceMotion and refusedAt(t, input.songTime) then
		s.held.flashMaxRate = comfort.flashMaxRate
		frame.heads, frame.headCount = t.held, show.evaluate(input.songTime, s.held, t.held)
		frame.headsHeld = true
	else
		frame.heads, frame.headCount = t.out, show.evaluate(input.songTime, comfort, t.out)
	end
end

-- a has* flag false on a row, warned once per track and flag
local function checkFlag(t: Track, on: boolean, flag: string, warnOnce: ClubWarn.Warner)
	if not on and t.flagged[flag] == nil then
		t.flagged[flag] = true
		warnOnce(
			"a room row gives no intent for a family (an invalid row or params); it keeps today's code",
			t.key .. ": " .. flag
		)
	end
end

local function stepRoom(t: Track, room: RoomShow.RoomShow?, frame: Frame, input: Input, warnOnce: ClubWarn.Warner)
	local clock = t.clock
	if room == nil or clock == nil then
		return
	end
	local songTime, sample, state, inputs = input.songTime, t.sample, t.state, t.inputs
	if not Beat.sample(clock, songTime, sample) or not Semantic.at(room.semantic, songTime, state) then
		return
	end
	inputs.beat, inputs.beatSeconds = sample.beat, sample.period
	inputs.accent = if state.accent ~= nil then state.accent else START_ACCENT
	inputs.allAccent, inputs.energy = state.allAccent, state.energy
	inputs.reduceMotion, inputs.flashMaxRate = input.comfort.reduceMotion, input.comfort.flashMaxRate
	local row = RoomShow.evaluate(room, songTime, inputs)
	local out = room.output
	frame.room, frame.row, frame.roomShow = out, row, room
	frame.accent, frame.allAccent, frame.energy = inputs.accent, inputs.allAccent, inputs.energy
	if row ~= nil then
		checkFlag(t, out.hasLasers, FLAG.Lasers, warnOnce)
		checkFlag(t, out.hasArch, FLAG.Arch, warnOnce)
		checkFlag(t, out.hasWash, FLAG.Wash, warnOnce)
		checkFlag(t, out.hasAtmosphere or #out.atmosphere == 0, FLAG.Atmosphere, warnOnce)
	end
end

-- the frame's event lists: the plan's, a forced room's, or none (a forced scene with no room)
type Lists = { events: Cursor, calmEvents: Cursor, puffs: Cursor }
local NO_CURSOR = VenueTrack.NoCursor
local NO_LISTS: Lists = table.freeze({ events = NO_CURSOR, calmEvents = NO_CURSOR, puffs = NO_CURSOR })

local function stepEvents(s: State, lists: Lists, scene: SceneId?, input: Input)
	local frame = s.frame
	local calm = input.comfort.reduceMotion
	local jumped = input.jumped
	if calm ~= s.calm or scene ~= s.scene then
		s.calm, s.scene, s.epoch, jumped = calm, scene, s.epoch + 1, true
	end
	fire(if calm then lists.calmEvents else lists.events, s.epoch, input.songTime, jumped, frame.events)
	fire(lists.puffs, s.epoch, input.songTime, jumped, frame.puffs)
end

-- the heads' scene at songTime: a listed forced scene within the track's beats, else the score cue's at its beat
local function sceneOf(t: Track, songTime: number, scene: SceneId?): SceneId?
	local show, beats = t.heads, t.beats
	local beat = if beats ~= nil then BeatMap.beatAt(beats, songTime) else nil
	if show == nil or beat == nil then
		return nil
	end
	if scene ~= nil and t.scenes[scene] == true then
		return if beat >= t.firstBeat and beat < t.lastBeat then scene else nil
	end
	for _, cue in show.score.cues do
		if beat >= cue.startBeat and beat < cue.endBeat then
			return cue.sceneId
		end
	end
	return nil
end

function VenueShow.new(deps: Deps): Session
	local warnOnce = ClubWarn.new(MODULE, deps.warn)
	local tracks: { [string]: Track } = {}
	local s: State = {
		frame = {
			heads = NO_INTENTS,
			headCount = 0,
			headsHeld = false,
			accent = START_ACCENT,
			allAccent = false,
			energy = 0,
			events = {},
			puffs = {},
		},
		held = { flashMaxRate = 0, reduceMotion = true },
		epoch = 0,
	}

	-- the track's compiled entry, compiled when missing or (not logged) its duration changed; nil while unknown
	local function trackFor(trackKey: string, duration: number?, comfort: ComfortPolicy): Track?
		local logged = deps.tracks[trackKey]
		local length = if logged ~= nil then logged.duration else duration
		local t = tracks[trackKey]
		if t ~= nil and (t.logged or t.duration == length) then
			return t
		end
		if length == nil or not (length > 0) then
			return nil
		end
		if logged == nil then
			warnOnce(
				"the track has no Show/TrackData analysis; its heads play BASELINE alone at the default energy",
				trackKey
			)
		end
		local numericLoad = deps.numerics
		if numericLoad ~= nil and logged ~= nil then
			local data = numericLoad(trackKey)
			if data ~= nil then
				local made = VenueTrack.compileNumerics(deps, data, comfort, warnOnce)
				tracks[trackKey] = made
				return made
			end
			local required = deps.requiredPrepared
			if required ~= nil and required[trackKey] == true then
				warnOnce("the shipped track has no prepared scene numerics; preparation rejected", trackKey)
				return nil
			end
			warnOnce(
				"the requested development track has no prepared scene numerics; compiling this track only",
				trackKey
			)
		end
		local load = deps.prepared
		if load ~= nil and numericLoad == nil and logged ~= nil then
			local data = load(trackKey)
			if data ~= nil then
				local made = VenueTrack.hydrate(deps, data, comfort, warnOnce)
				tracks[trackKey] = made
				return made
			end
			local required = deps.requiredPrepared
			if required ~= nil and required[trackKey] == true then
				warnOnce("the shipped track has no prepared show; preparation rejected", trackKey)
				return nil
			end
			warnOnce("the requested development track has no prepared show; compiling this track only", trackKey)
		end
		local made = VenueTrack.compile(deps, trackKey, length, comfort, warnOnce)
		tracks[trackKey] = made
		return made
	end

	local function step(input: Input): Frame
		local frame, key = s.frame, input.trackKey
		clearFrame(frame, key)
		if key ~= s.trackKey then
			s.trackKey, s.epoch = key, s.epoch + 1
		end
		local t = if key ~= nil then trackFor(key, input.duration, input.comfort) else nil
		if t == nil then
			return frame
		end
		if VenueTrack.comfortChanged(t, input.comfort) then
			VenueTrack.compileRoom(deps, t, input.comfort, warnOnce)
			s.epoch += 1
		end
		local scene: SceneId? = forcedOn(t, input.scene, warnOnce)
		local forced = if scene ~= nil then VenueTrack.forcedRoom(deps, t, scene, warnOnce) else nil
		stepHeads(deps, s, t, input, scene)
		if scene == nil then
			stepRoom(t, t.room, frame, input, warnOnce)
			stepEvents(s, t, nil, input)
		elseif forced ~= nil then
			stepRoom(t, forced.room, frame, input, warnOnce)
			stepEvents(s, forced, scene, input)
		else
			stepEvents(s, NO_LISTS, scene, input)
		end
		return frame
	end

	local function sceneAt(trackKey: string, songTime: number, scene: SceneId?): SceneId?
		local t = tracks[trackKey]
		return if t ~= nil then sceneOf(t, songTime, scene) else nil
	end

	local source: RoomBlasts.Source = {
		events = function(trackKey: string, _rows: RoomBlasts.EventRows): { RoomEvent }?
			local t = tracks[trackKey]
			local room = if t ~= nil then t.room else nil
			return if room ~= nil then room.events else nil
		end,
		sceneAt = function(trackKey: string, songTime: number): SceneId?
			return sceneAt(trackKey, songTime, nil)
		end,
		accept = function(request: RoomTypes.FlashRequest): boolean
			local t = if s.trackKey ~= nil then tracks[s.trackKey :: string] else nil
			local room = if t ~= nil then t.room else nil
			return room ~= nil and FlashGuard.accepted(room.flash, RoomShow.requestId(request.family, request.id))
		end,
	}

	return table.freeze({
		prepare = function(trackKey: string, duration: number?, comfort: ComfortPolicy): boolean
			return trackFor(trackKey, duration, comfort) ~= nil
		end,
		step = step,
		sceneAt = sceneAt,
		blastsSource = function(): RoomBlasts.Source
			return source
		end,
		trackOf = function(trackKey: string): Track?
			return tracks[trackKey]
		end,
	})
end

return table.freeze(VenueShow)
