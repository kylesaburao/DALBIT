--!strict
-- Non-vacuous serialized ECLIPSE event/puff and cursor parity. Requires the complete
-- generated package. Run from repository root:
-- python3 studio/gates/luau_bundle.py studio/club/tests/show/prepared_parity_events.luau kit studio/npc/tests/kit.luau
local VenueShow = require("../../client/VenueShow")
local VenueTrack = require("../../client/VenueTrack")
local Index = require("../../client/PreparedNumerics/Index")
local EclipseManifest = require("../../client/EclipseManifest")
local EclipseRoom = require("../../client/EclipseRoom")
local VenueNames = require("../../client/VenueNames")
local VenueLists = require("../../client/VenueLists")
local RaveShow = require("../../client/RaveShow")
local ClubWarn = require("../../client/ClubWarn")
local TrackData = require("../../client/Show/TrackData")
local RoomTypes = require("../../client/Show/RoomTypes")
local ShowTypes = require("../../client/Show/ShowTypes")
local PreparedTypes = require("../../client/PreparedSceneData")
local Fixture = require("./prepared_parity_fixture")
local kitSource, stubSource = ...
local Kit, Plan = require("../KitShim")(kitSource, stubSource)

type Comfort = ShowTypes.ComfortPolicy
type PreparedTrack = PreparedTypes.TrackNumerics
local venue = Kit.ShowVenues[VenueNames.Default]
local warnings: { string } = {}
local function warnCollect(message: string)
	table.insert(warnings, message)
end
local keys = VenueLists.keys({ [venue.Id] = venue }, Kit.Sound.Playlists, Kit.Sound.Party, venue.Id)
local manifest = EclipseManifest.build(Plan, Kit)
local function deps(selectedKey: string, numerical: PreparedTrack?): VenueShow.Deps
	return {
		venueId = venue.Id,
		show = venue.Show,
		kit = { Detail = Kit.Detail, ClubLife = Kit.ClubLife, Sound = Kit.Sound },
		manifest = manifest,
		hardTracks = Kit.Sound.Party[venue.Lists.Hard],
		tracks = TrackData,
		baselineSource = function(_id: string, _time: number, _beat: number): ShowTypes.BaselineLight
			return { intensity = 0 }
		end,
		speedScale = EclipseManifest.speedScale(Kit.ClubLife.Rave.Cones),
		room = EclipseRoom.build(Plan, Kit, warnCollect),
		trackCues = RaveShow.showCues(venue.Show.Cues, ClubWarn.new("prepared_parity_events", warnCollect)),
		warn = warnCollect,
		numerics = if numerical ~= nil
			then function(requested: string): PreparedTrack?
				return if requested == selectedKey then numerical else nil
			end
			else nil,
	}
end
local payload: PreparedTrack? = nil
local key: string? = nil
-- Search only the cheap numerical candidate, never compile an expensive oracle
-- for unsuccessful candidates. Both real event families must be non-vacuous.
for _, candidate in keys do
	local data = Index.get(venue.Id, candidate)
	if data ~= nil then
		local session = VenueShow.new(deps(candidate, data))
		assert(
			session.prepare(candidate, nil, { flashMaxRate = venue.Show.Flash.MaxRate, reduceMotion = false }),
			"event fixture prepare failed"
		)
		local track = session.trackOf(candidate)
		local room = if track ~= nil then track.room else nil
		if room ~= nil and #room.events > 0 and #room.puffs > 0 then
			payload, key = data, candidate
			break
		end
	end
end
assert(payload ~= nil and key ~= nil, "no actual ECLIPSE numerical track has both real events and puffs")
local DATA, KEY = payload, key
local beforePayload = Fixture.copy(DATA)
Fixture.assertFrozen(DATA)
local passed = 0
for _, reduced in { false, true } do
	local policy: Comfort = {
		flashMaxRate = if reduced then venue.Show.Flash.CalmRate else venue.Show.Flash.MaxRate,
		reduceMotion = reduced,
	}
	local oracle, hydrated = VenueShow.new(deps(KEY, nil)), VenueShow.new(deps(KEY, DATA))
	local spectator = VenueShow.new(deps(KEY, DATA))
	assert(spectator.prepare(KEY, nil, policy), "spectator hydration failed")
	assert(oracle.prepare(KEY, nil, policy) and hydrated.prepare(KEY, nil, policy), "prepare failed")
	local track = oracle.trackOf(KEY)
	assert(track ~= nil and track.room ~= nil, "no oracle room")
	local room = track.room
	assert(#room.events > 0 and #room.puffs > 0, "selected ECLIPSE fixture has no real event/puff coverage")
	local list: { RoomTypes.RoomEvent } = if reduced then room.calmEvents else room.events
	local firedEvents: { [string]: boolean } = {}
	local firedPuffs: { [string]: boolean } = {}
	local function compare(time: number, jumped: boolean): VenueShow.Frame
		local input: VenueShow.Input = { trackKey = KEY, songTime = time, comfort = policy, jumped = jumped }
		local expected = Fixture.frame(oracle.step(input))
		local actual = hydrated.step(input)
		Fixture.same(Fixture.frame(actual), expected, "ECLIPSE frame @ " .. tostring(time))
		local a, b = hydrated.trackOf(KEY), oracle.trackOf(KEY)
		assert(a ~= nil and b ~= nil, "missing track")
		Fixture.same(Fixture.state(a), Fixture.state(b), "ECLIPSE cursor/state @ " .. tostring(time))
		return actual
	end
	local times = Fixture.times(track)
	for _, time in times do
		local frame = compare(time, false)
		local active = hydrated.trackOf(KEY)
		assert(active ~= nil, "no active track")
		local beforeCursor = Fixture.state(active)
		spectator.step({ trackKey = KEY, songTime = TrackData[KEY].duration - time, comfort = policy, jumped = true })
		Fixture.same(Fixture.state(active), beforeCursor, "interleaved ECLIPSE cursor mutation")
		for _, event in frame.events do
			assert(firedEvents[event.id] == nil, "event fired twice: " .. event.id)
			firedEvents[event.id] = true
		end
		for _, event in frame.puffs do
			assert(firedPuffs[event.id] == nil, "puff fired twice: " .. event.id)
			firedPuffs[event.id] = true
		end
	end
	for _, event in list do
		assert(firedEvents[event.id], "event never fired: " .. event.id)
	end
	for _, event in room.puffs do
		assert(firedPuffs[event.id], "puff never fired: " .. event.id)
	end
	assert(next(firedPuffs) ~= nil, "puff coverage is vacuous")
	if not reduced then
		assert(next(firedEvents) ~= nil, "normal event coverage is vacuous")
	end
	policy.reduceMotion = not reduced
	local changed = compare(room.puffs[1].time, false)
	assert(#changed.events + #changed.puffs == 0, "comfort change replayed one-shots")
	policy.reduceMotion = reduced
	local restored = compare(room.puffs[1].time, false)
	assert(#restored.events + #restored.puffs == 0, "returning comfort replayed one-shots")
	local cursor = (hydrated.trackOf(KEY) :: VenueTrack.Track).puffs.cursor
	assert(cursor ~= nil, "real puff list has no cursor")
	local puff: RoomTypes.RoomEvent = room.puffs[1]
	local seek = compare(puff.time, true)
	assert(#seek.events + #seek.puffs == 0, "seek replayed one-shots")
	local pause = compare(puff.time, false)
	assert(#pause.events + #pause.puffs == 0, "pause replayed one-shots")
	local backwards = compare(0, true)
	assert(#backwards.events + #backwards.puffs == 0, "backward seek replayed one-shots")
	local forwards = compare(TrackData[KEY].duration, true)
	assert(#forwards.events + #forwards.puffs == 0, "forward seek replayed one-shots")
	Fixture.same(DATA, beforePayload, "ECLIPSE payload mutated")
	passed += 1
	print(
		string.format(
			"PASS  ECLIPSE %s exact event/puff/cursor parity calm=%s events=%d puffs=%d cases=%d",
			KEY,
			tostring(reduced),
			#list,
			#room.puffs,
			#times
		)
	)
end
print(string.format("INFO  ECLIPSE diagnostics=%d", #warnings))
print(string.format("%d passed, 0 failed", passed))
