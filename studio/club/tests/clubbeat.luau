--!strict
-- Offline tests for the club's shared beat (the pure module studio/club/client/ClubBeat.luau) on the real
-- Show/TrackData, Show/Beat and Show/Semantic: every key builds a Track with its tempo, the grid's zero is the first
-- downbeat, beats rises and timeAt inverts it, the phrases ascend, the follower fires each peak once going forward and
-- nothing on a first step, a seek, a track change or a pause, and a key with no TrackData gives nil and a reason. Run
-- from the repo root:
--     luau studio/club/tests/clubbeat.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The tempos, cue
-- maps, semantic params and seek jump are the tests' own, so the expectations don't move when Kit is tuned.
local ClubBeat = require("../client/ClubBeat")
local BeatMap = require("../client/Show/BeatMap")
local TrackData = require("../client/Show/TrackData")
local RoomTypes = require("../client/Show/RoomTypes")

type Track = ClubBeat.Track
type Cue = ClubBeat.Cue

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

local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

local TOLERANCE = 1e-9
local JUMP = 0.5 -- the tests' seek jump
local STEP = 0.1 -- the tests' seconds per follower step
local BAR = 4
local PARAMS = { energyStep = 0.2, maxLate = 0.4, accent = nil }
local MISSING = "NoSuchTrack"

-- the keys in a fixed order
local KEYS: { string } = {}
for key in TrackData do
	table.insert(KEYS, key)
end
table.sort(KEYS)
check(#KEYS >= 2, "TrackData has fewer than two tracks")
local FIRST, SECOND = KEYS[1], KEYS[2]
local FIRST_TEMPO = 123.45 -- a hand tempo for FIRST only

-- the tests' cue map: drops a third and two thirds into each track, the second a peak
local function cueMap(key: string): string
	local beats = TrackData[key].beats
	local span = beats[#beats] - beats[1]
	return string.format(
		"%.2f build, %.2f drop, %.2f drop peak",
		beats[1] + span / 4,
		beats[1] + span / 3,
		beats[1] + 2 * span / 3
	)
end

local cuesAsked: { [string]: number } = {}
local VENUE, OTHER_VENUE = "VenueA", "VenueB" -- the tests' venue names
local source = ClubBeat.new({
	venue = VENUE,
	tracks = TrackData,
	tempo = { [FIRST] = FIRST_TEMPO },
	beatsPerBar = BAR,
	params = PARAMS,
	cuesOf = function(key: string): { Cue }?
		cuesAsked[key] = (cuesAsked[key] or 0) + 1
		return (ClubBeat.parseCues(cueMap(key)))
	end,
})

local function trackOf(key: string): Track
	local track, reason = source:track(key)
	check(track ~= nil, key .. ": no track (" .. tostring(reason) .. ")")
	return track :: Track
end

test("every key builds a Track, once, with its tempo", function()
	for _, key in KEYS do
		local track = trackOf(key)
		check(track.key == key, key .. ": wrong key")
		check(trackOf(key) == track, key .. ": built twice")
		check(cuesAsked[key] == 1, key .. ": cues read " .. tostring(cuesAsked[key]) .. " times")
		local want = if key == FIRST then FIRST_TEMPO else BeatMap.meanBpm(TrackData[key])
		check(want ~= nil and math.abs(track.bpm - want) < TOLERANCE, key .. ": bpm " .. track.bpm)
	end
end)

test("the grid's zero is the first downbeat", function()
	for _, key in KEYS do
		local track = trackOf(key)
		check(track.zero == track.clock.downbeats[1], key .. ": zero is not the first downbeat")
		local t = ClubBeat.timeAt(track, 0) :: number
		check(math.abs(ClubBeat.beats(track, t) :: number) < 1e-6, key .. ": beats at the zero's time is not 0")
		local sample = ClubBeat.newSample()
		check(ClubBeat.sample(track, t + 1e-6, sample), key .. ": no sample")
		check(sample.beatInBar == 0 and sample.bar == 1, key .. ": the zero is not bar 1's first beat")
	end
end)

test("beats rises with time and timeAt inverts it inside the map", function()
	for _, key in KEYS do
		local track = trackOf(key)
		local times = track.clock.map.times
		local last = -math.huge
		local t = times[1]
		while t <= times[#times] do
			local b = ClubBeat.beats(track, t) :: number
			check(b >= last, key .. ": beats fell at " .. t)
			local back = ClubBeat.timeAt(track, b) :: number
			check(math.abs(back - t) < 1e-6, key .. ": timeAt(beats(" .. t .. ")) = " .. back)
			last = b
			t += 0.37
		end
		check(ClubBeat.beats(track, 0 / 0) == nil, key .. ": a NaN time gave beats")
	end
end)

test("the phrases ascend, one per phrase start", function()
	for _, key in KEYS do
		local track = trackOf(key)
		local phrases = ClubBeat.phrases(track)
		check(#phrases == #track.clock.phrases, key .. ": " .. #phrases .. " phrase times")
		for i = 2, #phrases do
			check(phrases[i] > phrases[i - 1], key .. ": phrase " .. i .. " is not after the one before")
		end
	end
end)

-- the peak events' ids of a track
local function peakIds(track: Track): { [string]: boolean }
	local ids: { [string]: boolean } = {}
	for _, e in track.stream.events do
		if ClubBeat.isPeak(e) then
			ids[e.id] = true
		end
	end
	return ids
end

-- the time of a track's n-th peak event
local function peakTime(track: Track, n: number): number
	local i = 0
	for _, e in track.stream.events do
		if ClubBeat.isPeak(e) then
			i += 1
			if i == n then
				return e.time
			end
		end
	end
	error("no peak " .. n)
end

-- steps a follower from `from` to `to` seconds, the server time keeping pace; counts each event id fired
local function run(
	follower: ClubBeat.Follower,
	track: Track,
	from: number,
	to: number,
	now: number,
	seen: { [string]: number }
): number
	local t = from
	while t <= to do
		for _, e in follower:step(track, t, now, false, JUMP) do
			seen[e.id] = (seen[e.id] or 0) + 1
		end
		t += STEP
		now += STEP
	end
	return now
end

test("forward steps fire each peak once; a first step joined in fires nothing", function()
	local track = trackOf(FIRST)
	local ids = peakIds(track)
	local count = 0
	for _ in ids do
		count += 1
	end
	check(count == 2, "expected 2 peak events, got " .. count)
	local follower = ClubBeat.follow()
	local seen: { [string]: number } = {}
	local times = track.clock.map.times
	run(follower, track, times[1], times[#times], 1000, seen)
	for id in ids do
		check(seen[id] == 1, id .. " fired " .. tostring(seen[id]) .. " times")
	end
	local fresh = ClubBeat.follow()
	local drop = peakTime(track, 1)
	local events = fresh:step(track, drop + 2 * STEP, 0, false, JUMP)
	check(#events == 0, "a first step joined after a drop fired " .. #events)
end)

test("a seek over a peak fires nothing and replays nothing", function()
	local track = trackOf(FIRST)
	local drop = peakTime(track, 1)
	local follower = ClubBeat.follow()
	local seen: { [string]: number } = {}
	local now = run(follower, track, drop - 3, drop - 1, 0, seen)
	-- jump past the drop: the server time moved one step, the song 2 seconds
	check(#follower:step(track, drop + 1, now, false, JUMP) == 0, "the seek fired")
	run(follower, track, drop + 1 + STEP, drop + 3, now + STEP, seen)
	for id in peakIds(track) do
		check(seen[id] == nil, id .. " fired across a seek")
	end
	-- seek back before the drop: nothing replays at the seek, the drop fires again when crossed
	local back = ClubBeat.follow()
	local again: { [string]: number } = {}
	now = run(back, track, drop - 1, drop + 1, 0, again)
	check(#back:step(track, drop - 2, now, false, JUMP) == 0, "the backward seek fired")
	run(back, track, drop - 2 + STEP, drop + 1, now + STEP, again)
	local fired = 0
	for _, n in again do
		fired += n
	end
	check(fired >= 2, "the drop did not fire again after seeking back before it")
end)

test("a track change fires nothing", function()
	local a, b = trackOf(FIRST), trackOf(SECOND)
	local follower = ClubBeat.follow()
	local seen: { [string]: number } = {}
	local now = run(follower, a, 1, 2, 0, seen)
	check(#follower:step(b, peakTime(b, 1) + 0.05, now, false, JUMP) == 0, "the change fired")
	check(#follower:step(b, peakTime(b, 1) + 0.05 + STEP, now + STEP, false, JUMP) == 0, "a passed peak replayed")
end)

test("a pause fires nothing", function()
	local track = trackOf(FIRST)
	local drop = peakTime(track, 1)
	local follower = ClubBeat.follow()
	local seen: { [string]: number } = {}
	local now = run(follower, track, drop - 1, drop - 0.05, 0, seen)
	local held = drop - 0.05
	for i = 1, 20 do
		check(#follower:step(track, held, now + i, true, JUMP) == 0, "a held pause fired")
	end
	-- a paused position a little past the drop still fires nothing
	check(#follower:step(track, drop + 0.01, now + 21, true, JUMP) == 0, "a paused step past the drop fired")
end)

test("a start within the seek jump fires the events in [0, seconds]; paused or further in, nothing", function()
	local early = STEP / 2 -- a drop just after the start, inside the first step
	local function startSource(): ClubBeat.Source
		return ClubBeat.new({
			venue = VENUE,
			tracks = TrackData,
			tempo = {},
			beatsPerBar = BAR,
			params = PARAMS,
			cuesOf = function(): { Cue }?
				return (ClubBeat.parseCues(string.format("%.2f drop", early)))
			end,
		})
	end
	local track = (startSource():track(FIRST)) :: Track
	local function firesDrop(events: { RoomTypes.SemanticEvent }): boolean
		for _, e in events do
			if ClubBeat.isPeak(e) then
				return true
			end
		end
		return false
	end
	check(firesDrop(ClubBeat.follow():step(track, STEP, 0, false, JUMP)), "a start did not fire its drop")
	check(not firesDrop(ClubBeat.follow():step(track, STEP, 0, true, JUMP)), "a paused start fired")
	check(not firesDrop(ClubBeat.follow():step(track, JUMP + STEP, 0, false, JUMP)), "a join past the jump fired")
	-- a track change onto the start fires too; a seek back near the start is a restart and fires again
	local follower = ClubBeat.follow()
	follower:step(trackOf(SECOND), 30, 0, false, JUMP)
	check(firesDrop(follower:step(track, STEP, STEP, false, JUMP)), "a change onto the start did not fire")
	follower:step(track, 30, 30, false, JUMP)
	check(firesDrop(follower:step(track, STEP, 30 + STEP, false, JUMP)), "a restart did not fire")
end)

test("a key with no TrackData, or none, gives nil and a reason", function()
	local track, reason = source:track(MISSING)
	check(track == nil and reason == ClubBeat.Reason.NoData, "missing key: " .. tostring(reason))
	local none, why = source:track(nil)
	check(none == nil and why == ClubBeat.Reason.NoKey, "nil key: " .. tostring(why))
	check(cuesAsked[MISSING] == nil, "cues read for a missing key")
end)

-- the count of a track's peak events
local function peakCount(track: Track): number
	local n = 0
	for _ in peakIds(track) do
		n += 1
	end
	return n
end

test("two venues' sources share nothing", function()
	local mine = trackOf(FIRST)
	local before = peakCount(mine)
	local other = ClubBeat.new({
		venue = OTHER_VENUE,
		tracks = { [SECOND] = TrackData[SECOND], [FIRST] = TrackData[FIRST] },
		tempo = {},
		beatsPerBar = BAR,
		params = PARAMS,
		cuesOf = function(): { Cue }?
			return nil
		end,
	})
	local only = ClubBeat.new({
		venue = OTHER_VENUE,
		tracks = { [SECOND] = TrackData[SECOND] },
		tempo = {},
		beatsPerBar = BAR,
		params = PARAMS,
		cuesOf = function(): { Cue }?
			return nil
		end,
	})
	check(source.venue == VENUE and other.venue == OTHER_VENUE, "the venues")
	local theirs = (other:track(FIRST)) :: Track
	check(theirs ~= nil and theirs ~= mine, "the other venue's track is not its own")
	check(peakCount(theirs) == 0 and peakCount(mine) == before, "one venue's cues reached the other")
	check(
		theirs.bpm == BeatMap.meanBpm(TrackData[FIRST]) and mine.bpm == FIRST_TEMPO,
		"one venue's tempo reached the other"
	)
	local missing, reason = only:track(FIRST)
	check(missing == nil and reason == ClubBeat.Reason.NoData, "a venue without the track built it")
	check(trackOf(FIRST) == mine, "building another venue's track changed this one's")
	-- stepping one venue's follower leaves another's results as they were
	local a, b = ClubBeat.follow(), ClubBeat.follow()
	local seenA: { [string]: number } = {}
	local seenB: { [string]: number } = {}
	local times = mine.clock.map.times
	run(a, mine, times[1], times[#times], 0, seenA)
	run(b, theirs, times[1], times[#times], 0, seenB)
	for id in peakIds(mine) do
		check(seenA[id] == 1 and seenB[id] == nil, id .. ": the followers crossed")
	end
end)

test("the event kinds and the cue parse", function()
	local track = trackOf(FIRST)
	local majors, drops = 0, 0
	for _, e in track.stream.events do
		if ClubBeat.isMajor(e) then
			majors += 1
			check(ClubBeat.isPeak(e), "a major event is not a peak")
		end
		if ClubBeat.isDrop(e) then
			drops += 1
		end
	end
	check(majors == 1, "expected one major peak, got " .. majors)
	check(drops >= 1, "no drop section events")
	local cues, bad = ClubBeat.parseCues("1 drop, 2 burst, 3 break, 4 build, 5 drop peak, nonsense")
	check(#cues == 5 and #bad == 1, #cues .. " cues and " .. #bad .. " bad")
	check(cues[5].peak and not cues[1].peak, "the peak flag")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("clubbeat: " .. table.concat(failed, ", "))
end
