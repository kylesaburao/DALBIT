--!strict
-- Offline tests for the venue show session (studio/club/client/VenueShow.luau and VenueTrack.luau) over ECLIPSE's
-- manifest and Kit and two logged tracks (Show/TrackData), with the tests' room values (fixtures/roomvenue.luau): a
-- track compiles its heads and its room once, a frame gives the heads' intents, the room's output and the semantic
-- state, events and puffs fire once each on forward play and never replay after a seek, reduce motion plays the calm
-- events and recompiles the room, a refused heads' onset holds the heads under the held comfort, the venue's hard list
-- sets the heads' set, a room that fails to compile leaves the heads running and warns once, two venues' sessions
-- stepped interleaved each give exactly their own solo run, a forced scene (ORBIT) gives the room that scene's row
-- over the whole track on its own flash plan, a forced BASELINE gives no room intent and fires nothing, clearing the
-- force returns the plan's room and rows, and after a scene's first forced frame no frame compiles a room. Run from
-- the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/venue_show.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...` (KitShim). It prints
-- one line per test and ends with the totals; it exits with an error when a test fails.
local VenueShow = require("../../client/VenueShow")
local VenueTrack = require("../../client/VenueTrack")
local EclipseManifest = require("../../client/EclipseManifest")
local ShowNames = require("../../client/Show/ShowNames")
local RoomShow = require("../../client/Show/RoomShow")
local ShowTypes = require("../../client/Show/ShowTypes")
local TrackData = require("../../client/Show/TrackData")
local TrackCues = require("../../client/Show/TrackCues")
local roomVenue = require("./fixtures/roomvenue")
local RoomTypes = require("../../client/Show/RoomTypes")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

type ComfortPolicy = ShowTypes.ComfortPolicy
type BaselineLight = ShowTypes.BaselineLight
type Session = VenueShow.Session
type Frame = VenueShow.Frame

local FRAME = 1 / 30
local SCENE = ShowNames.SceneId
local TOL = 1e-12
local NORMAL: ComfortPolicy = { flashMaxRate = Kit.Detail.FLASH_CAP_RATE, reduceMotion = false }
local CALM: ComfortPolicy = { flashMaxRate = Kit.Detail.FLASH_CALM_RATE, reduceMotion = true }

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): unknown
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(a: unknown, b: unknown, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local trackKeys: { string } = {}
for key in TrackData do
	table.insert(trackKeys, key)
end
table.sort(trackKeys)
assert(#trackKeys >= 2, "Show/TrackData holds fewer than two tracks")

local DARK: BaselineLight = table.freeze({ intensity = 0 })
local function dark(_id: string, _t: number, _b: number): BaselineLight
	return DARK
end

local MANIFEST = EclipseManifest.build(Plan, Kit)
local KIT = { Detail = Kit.Detail, ClubLife = Kit.ClubLife, Sound = Kit.Sound }
local CUE_KIT = Kit.ClubLife.Show.Cues
local CUE_PARAMS: TrackCues.CueParams = {
	peakMargin = CUE_KIT.PeakMargin,
	peakMax = CUE_KIT.PeakMax,
	burstRise = CUE_KIT.BurstRise,
	burstWindow = CUE_KIT.BurstWindow,
	burstGap = CUE_KIT.BurstGap,
}
-- the track's drops from its logged analysis, as RaveShow.trackCues gives them
local function cuesOf(_key: string, analysis: ShowTypes.TrackAnalysis): { TrackCues.Cue }?
	local cues = TrackCues.fromAnalysis(analysis, CUE_PARAMS)
	return cues
end
-- a flash cap low enough that the guard refuses some heads' onsets
local SPARSE_RATE = 0.25

-- a venue's deps: its id, its room values (wide: the second rig; nil room: none) and its hard list
local function depsOf(id: string, wide: boolean?, hard: { string }, warnings: { string }): VenueShow.Deps
	return {
		venueId = id,
		show = { Heads = true },
		kit = KIT,
		manifest = MANIFEST,
		hardTracks = hard,
		tracks = TrackData,
		baselineSource = dark,
		room = if wide ~= nil then roomVenue(wide) else nil,
		trackCues = cuesOf,
		warn = function(message: string)
			table.insert(warnings, message)
		end,
	}
end

-- the first logged track whose room fires events, so the event tests prove something
local function eventTrack(): string
	local session = VenueShow.new(depsOf("venue_probe", false, {}, {}))
	for _, key in trackKeys do
		session.prepare(key, nil, NORMAL)
		local t = session.trackOf(key)
		local room = if t ~= nil then t.room else nil
		if room ~= nil and #room.events > 0 and #room.puffs > 0 then
			return key
		end
	end
	error("no logged track's room fires events and puffs")
end
local EVENT_KEY = eventTrack()

local function input(key: string?, t: number, comfort: ComfortPolicy, jumped: boolean): VenueShow.Input
	return { trackKey = key, songTime = t, comfort = comfort, jumped = jumped }
end

-- one frame's digest: the heads' intensities and aims, the room's flags and first levels, the accent, energy and the
-- fired ids, as text so two runs compare exactly
local function digest(f: Frame): string
	local parts: { string } = { tostring(f.headCount), tostring(f.headsHeld) }
	for i = 1, f.headCount do
		local h = f.heads[i]
		table.insert(parts, string.format("%.9f/%s/%s", h.intensity, tostring(h.pan), tostring(h.tilt)))
	end
	local room = f.room
	if room ~= nil then
		table.insert(parts, tostring(room.hasLasers) .. tostring(room.hasArch) .. tostring(room.hasAtmosphere))
		table.insert(parts, string.format("%.9f", room.strobe))
		local laser = room.lasers[1]
		if laser ~= nil and laser.rays[1] ~= nil then
			table.insert(parts, string.format("%.9f", laser.rays[1].intensity))
		end
	end
	table.insert(parts, f.accent .. tostring(f.allAccent) .. string.format("%.6f", f.energy))
	for _, e in f.events do
		table.insert(parts, e.id)
	end
	for _, e in f.puffs do
		table.insert(parts, e.id)
	end
	return table.concat(parts, ";")
end

-- plays a track from 0 to its end at FRAME, collecting the fired events' and puffs' ids
local function playThrough(
	session: Session,
	key: string,
	comfort: ComfortPolicy
): ({ [string]: number }, { [string]: number })
	local events, puffs = {}, {}
	local duration = TrackData[key].duration
	local t = 0
	while t <= duration + FRAME do
		local f = session.step(input(key, t, comfort, false))
		for _, e in f.events do
			events[e.id] = (events[e.id] or 0) + 1
		end
		for _, e in f.puffs do
			puffs[e.id] = (puffs[e.id] or 0) + 1
		end
		t += FRAME
	end
	return events, puffs
end

local function count(set: { [string]: number }): number
	local n = 0
	for _, v in set do
		assert(v == 1, "an event fired more than once")
		n += 1
	end
	return n
end

test("a logged track compiles its heads and room once; a frame gives intents, room output and state", function()
	local warnings = {}
	local session = VenueShow.new(depsOf("venue_a", false, {}, warnings))
	local key = EVENT_KEY
	assert(session.prepare(key, nil, NORMAL), "prepare failed")
	local t = session.trackOf(key)
	assert(t ~= nil and t.heads ~= nil and t.room ~= nil, "the track's heads or room didn't compile")
	local roomShow = t.room
	assert(roomShow ~= nil, "no room")
	local f = session.step(input(key, TrackData[key].duration / 2, NORMAL, true))
	eq(f.headCount, #MANIFEST.fixtures, "intents")
	assert(f.room ~= nil and rawequal(f.roomShow, roomShow), "the frame carries no room")
	eq(session.trackOf(key), t, "the track recompiled")
	-- every cursor list is what RoomShow compiled
	assert(
		#roomShow.events > 0 and #roomShow.puffs > 0,
		"the track compiled no events or puffs: the test proves nothing"
	)
	assert(#t.onsetTimes > 0, "the heads listed no onsets")
	-- the warnings are only the has* flags' (a row a family refuses), never a compile's
	for _, w in warnings do
		assert(string.find(w, "a room row gives no intent", 1, true) ~= nil, "unexpected warning: " .. w)
	end
end)

test("events and puffs fire once each over forward play, and a seek never replays them", function()
	local session = VenueShow.new(depsOf("venue_a", false, {}, {}))
	local key = EVENT_KEY
	local events, puffs = playThrough(session, key, NORMAL)
	local room = (session.trackOf(key) :: VenueTrack.Track).room
	assert(room ~= nil, "no room")
	eq(count(events), #room.events, "fired events")
	eq(count(puffs), #room.puffs, "fired puffs")
	-- seek back to the start (jumped), then one frame forward: nothing old fires
	local f = session.step(input(key, 0, NORMAL, true))
	eq(#f.events + #f.puffs, 0, "the seek's own frame fired")
	local last = room.events[#room.events]
	if last ~= nil then
		local g = session.step(input(key, last.time + FRAME, NORMAL, true))
		eq(#g.events, 0, "a seek past an event fired it")
	end
end)

test("reduce motion plays the calm events and recompiles the room under it", function()
	local session = VenueShow.new(depsOf("venue_a", false, {}, {}))
	local key = EVENT_KEY
	session.step(input(key, 0, NORMAL, false))
	local t = session.trackOf(key) :: VenueTrack.Track
	local before = t.room
	local events = playThrough(session, key, CALM)
	assert(t.room ~= nil and not rawequal(t.room, before), "the room didn't recompile under reduce motion")
	eq(t.reduceMotion, true, "the track's comfort")
	local room = t.room :: RoomShow.RoomShow
	eq(count(events), #room.calmEvents, "fired calm events")
	-- under reduce motion the heads are never held
	local f = session.step(input(key, 1, CALM, false))
	eq(f.headsHeld, false, "held under reduce motion")
end)

test("a refused heads' onset holds the heads under the held comfort until the next onset", function()
	local deps = depsOf("venue_a", false, {}, {})
	local room = table.clone(deps.room :: VenueTrack.RoomVenue)
	room.flash = table.clone(room.flash)
	room.flash.maxRate = SPARSE_RATE
	deps.room = room
	local session = VenueShow.new(deps)
	local key = EVENT_KEY
	session.prepare(key, nil, NORMAL)
	local t = session.trackOf(key) :: VenueTrack.Track
	local heads = t.heads :: ShowTypes.Show
	local refusedAt: number? = nil
	for i, refused in t.refused do
		local nextTime = t.onsetTimes[i + 1]
		if refused and (nextTime == nil or nextTime > t.onsetTimes[i] + FRAME) then
			refusedAt = t.onsetTimes[i] + FRAME / 2
			break
		end
	end
	assert(refusedAt ~= nil, "the guard refused no heads' onset: the test proves nothing")
	local f = session.step(input(key, refusedAt, NORMAL, false))
	eq(f.headsHeld, true, "the heads at a refused onset")
	local out: { ShowTypes.FixtureIntent } = {}
	local n = heads.evaluate(refusedAt :: number, { flashMaxRate = NORMAL.flashMaxRate, reduceMotion = true }, out)
	eq(f.headCount, n, "held count")
	for i = 1, n do
		assert(math.abs(f.heads[i].intensity - out[i].intensity) <= TOL, "held head " .. i .. " differs")
	end
end)

test("the venue's hard list sets the heads' set; the rest play the club set", function()
	local key = trackKeys[1]
	local hard = VenueShow.new(depsOf("venue_h", nil, { key }, {}))
	local club = VenueShow.new(depsOf("venue_c", nil, {}, {}))
	hard.prepare(key, nil, NORMAL)
	club.prepare(key, nil, NORMAL)
	eq(((hard.trackOf(key) :: VenueTrack.Track).config :: ShowTypes.ShowConfig).set, ShowNames.SetKind.Hard, "hard set")
	eq(((club.trackOf(key) :: VenueTrack.Track).config :: ShowTypes.ShowConfig).set, ShowNames.SetKind.Club, "club set")
	eq((hard.trackOf(key) :: VenueTrack.Track).room, nil, "a venue with no room values compiled a room")
end)

test("a room that can't compile leaves the heads running, warned once; no track gives an empty frame", function()
	local warnings = {}
	local deps = depsOf("venue_bad", false, {}, warnings)
	local room = deps.room :: VenueTrack.RoomVenue
	local bad = table.clone(room)
	bad.flashTolerance = -1
	deps.room = bad
	local session = VenueShow.new(deps)
	local key = trackKeys[1]
	for i = 1, 3 do
		local f = session.step(input(key, i, NORMAL, false))
		eq(f.room, nil, "room output")
		eq(f.headCount, #MANIFEST.fixtures, "intents")
	end
	local said = 0
	for _, w in warnings do
		if string.find(w, "the room doesn't compile", 1, true) ~= nil then
			said += 1
		end
	end
	eq(said, 1, "room compile warnings")
	local empty = session.step(input(nil, 0, NORMAL, false))
	eq(empty.headCount, 0, "no track's intents")
	eq(empty.room, nil, "no track's room")
end)

test("two venues' sessions stepped interleaved each give exactly their own solo run", function()
	local a = { id = "venue_a", wide = false, hard = {}, key = trackKeys[1] }
	local b = { id = "venue_b", wide = true, hard = { trackKeys[2] }, key = trackKeys[2] }
	local RUN = 40
	local function solo(v): { string }
		local session = VenueShow.new(depsOf(v.id, v.wide, v.hard, {}))
		local frames = {}
		local t = 0
		while t <= RUN do
			table.insert(frames, digest(session.step(input(v.key, t, NORMAL, false))))
			t += FRAME
		end
		return frames
	end
	local soloA, soloB = solo(a), solo(b)
	local sa = VenueShow.new(depsOf(a.id, a.wide, a.hard, {}))
	local sb = VenueShow.new(depsOf(b.id, b.wide, b.hard, {}))
	local t, n, differ = 0, 0, false
	while t <= RUN do
		n += 1
		local da = digest(sa.step(input(a.key, t, NORMAL, false)))
		local db = digest(sb.step(input(b.key, t, NORMAL, false)))
		eq(da, soloA[n], a.id .. " frame " .. n)
		eq(db, soloB[n], b.id .. " frame " .. n)
		differ = differ or da ~= db
		t += FRAME
	end
	assert(differ, "the two venues gave the same frames: the comparison proves nothing")
end)

test("a step reuses one frame record and its event buffers", function()
	local session = VenueShow.new(depsOf("venue_a", false, {}, {}))
	local key = trackKeys[1]
	local f1 = session.step(input(key, 0, NORMAL, false))
	local events, puffs = f1.events, f1.puffs
	local f2 = session.step(input(key, FRAME, NORMAL, false))
	assert(rawequal(f1, f2) and rawequal(f2.events, events) and rawequal(f2.puffs, puffs), "a step made a new record")
	eq(VenueTrack.lastAtOrBefore({ 1, 2, 3 }, 2.5), 2, "lastAtOrBefore")
	eq(VenueTrack.lastAtOrBefore({ 1, 2, 3 }, 0), 0, "lastAtOrBefore before the first")
end)

-- a session over venue_a whose room values count their compiles (each RoomShow.compile reads its atmosphere once)
local function countingSession(warnings: { string }): (Session, { n: number })
	local deps = depsOf("venue_a", false, {}, warnings)
	local room = deps.room
	assert(room ~= nil, "no room values")
	local compiles = { n = 0 }
	local counted = table.clone(room)
	counted.atmosphere = function(trackKey: string, clock: RoomTypes.BeatClock): RoomShow.AtmosphereConfig
		compiles.n += 1
		return room.atmosphere(trackKey, clock)
	end
	deps.room = counted
	return VenueShow.new(deps), compiles
end

-- FORCED_SAMPLES song times spread over [first, last) of the track's beat map (its knots)
local FORCED_SAMPLES = 97
local function forcedTimes(t: VenueTrack.Track): { number }
	local beats = t.beats
	assert(beats ~= nil, "no beat map")
	local first, last = beats.times[1], beats.times[#beats.times]
	local times: { number } = {}
	for i = 0, FORCED_SAMPLES - 1 do
		table.insert(times, first + (last - first) * i / FORCED_SAMPLES)
	end
	return times
end

local function forcedInput(key: string, t: number, scene: ShowTypes.SceneId?): VenueShow.Input
	return { trackKey = key, songTime = t, comfort = NORMAL, jumped = false, scene = scene }
end

test("a forced scene's room plays its row over the whole track, on its own flash plan", function()
	local session = VenueShow.new(depsOf("venue_a", false, {}, {}))
	local key = EVENT_KEY
	assert(session.prepare(key, nil, NORMAL), "prepare failed")
	local t = session.trackOf(key)
	assert(t ~= nil and t.room ~= nil, "no room")
	local orbit = SCENE.Orbit
	assert(t.scenes[orbit] == true, "the track doesn't list ORBIT: the test proves nothing")
	local want = roomVenue(false).rows[orbit]
	assert(want ~= nil, "the fixture has no ORBIT row")
	local planned = 0
	for _, songTime in forcedTimes(t) do
		local f = session.step(forcedInput(key, songTime, orbit))
		local room = f.room
		assert(room ~= nil and rawequal(f.row, want), "not ORBIT's row at " .. songTime)
		eq(session.sceneAt(key, songTime, orbit), orbit, "the heads' scene at " .. songTime)
		assert(f.roomShow ~= nil and not rawequal(f.roomShow, t.room), "the plan's room at " .. songTime)
		if room.hasLasers then
			planned += 1
		end
	end
	assert(planned > 0, "the forced room never gave lasers")
	local forced = t.forced[orbit]
	assert(forced ~= nil and forced ~= false, "the forced room isn't cached")
	assert(not rawequal(forced.room.flash, t.room.flash), "the forced room shares the plan's flash plan")
	eq(#forced.room.cues.entries, 1, "the forced room's cues")
end)

test("a forced BASELINE gives no room intent and fires nothing", function()
	local session = VenueShow.new(depsOf("venue_a", false, {}, {}))
	local key = EVENT_KEY
	assert(session.prepare(key, nil, NORMAL), "prepare failed")
	local t = session.trackOf(key)
	assert(t ~= nil and t.room ~= nil, "no room")
	for _, songTime in forcedTimes(t) do
		local f = session.step(forcedInput(key, songTime, SCENE.Baseline))
		assert(f.room == nil and f.row == nil and f.roomShow == nil, "room intent at " .. songTime)
		eq(#f.events + #f.puffs, 0, "events fired at " .. songTime)
	end
	eq(t.forced[SCENE.Baseline], nil, "a forced BASELINE compiled a room")
end)

test("clearing the forced scene returns the room to the plan", function()
	local session = VenueShow.new(depsOf("venue_a", false, {}, {}))
	local plain = VenueShow.new(depsOf("venue_b", false, {}, {}))
	local key = EVENT_KEY
	assert(session.prepare(key, nil, NORMAL) and plain.prepare(key, nil, NORMAL), "prepare failed")
	local t = session.trackOf(key)
	assert(t ~= nil and t.room ~= nil, "no room")
	local times = forcedTimes(t)
	for i, songTime in times do
		session.step(forcedInput(key, songTime, if i % 2 == 0 then SCENE.Orbit else SCENE.Baseline))
	end
	for _, songTime in times do
		local f = session.step(forcedInput(key, songTime, nil))
		assert(rawequal(f.roomShow, t.room), "not the plan's room at " .. songTime)
		local row = f.row
		local p = plain.step(forcedInput(key, songTime, nil))
		assert(rawequal(row, p.row), "the plan's row differs at " .. songTime)
	end
end)

test("nothing compiles inside a frame after a scene's first forced frame", function()
	local session, compiles = countingSession({})
	local key = EVENT_KEY
	assert(session.prepare(key, nil, NORMAL), "prepare failed")
	local t = session.trackOf(key)
	assert(t ~= nil and t.room ~= nil, "no room")
	eq(compiles.n, 1, "the plan's room compiles")
	local times = forcedTimes(t)
	session.step(forcedInput(key, times[1], SCENE.Orbit))
	eq(compiles.n, 2, "the first forced frame's compile")
	for i, songTime in times do
		local scene = if i % 3 == 0 then nil elseif i % 3 == 1 then SCENE.Orbit else SCENE.Baseline
		session.step(forcedInput(key, songTime, scene))
	end
	eq(compiles.n, 2, "compiles after the first forced frame")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("venue_show: " .. table.concat(failed, ", "))
end
