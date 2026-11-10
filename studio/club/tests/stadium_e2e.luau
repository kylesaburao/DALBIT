--!strict
-- End-to-end offline test of a show venue's crowd and DJs (brief 42 answer 39 item 8) on the synthetic stadium of
-- StadiumFixture (beside this test): a scripted night on one fake clock, every Roblox call a fake adapter. Run from the
-- repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/stadium_e2e.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau in as `...`; KitShim (beside this test) loads Kit
-- behind those stubs, for the crowd level's values (Kit.ShowCrowd.Level) and the spots' grid (Kit.ClubLife.SpotSpacing
-- and SpotInset). It drives:
--   - the shared beat: a ClubBeat Source over the venue's two tracks and a follower stepped along each track; a drop
--     is a section event labelled drop (ClubBeat.isDrop: the fixture's cue maps are none, so no peak events);
--   - VenueCrowd at Low, Night, Full and Off: the count ramps to the fixture's 60, 90, 120 and 0 without overshooting
--     and a few dancers a tick, each arrival spawns at its keyed entrance, each leaver walks to the exit nearest its
--     spot and is retired there, and every dancer walks to a FloorSpots spot inside the ring and outside every
--     compound box (grown by the inset);
--   - VenueDjs across the track changes: the DJs on stage play at the set DjRotation.runAt gives each play, the one
--     playing passing stand by stand; at a change of set all of them walk to the same stands at the other set round
--     the lane in steps no longer than Djs.Step, and otherwise nobody walks; each DJ on its stand, not playing and not
--     walking, plays the drop move once on each drop the follower fires;
--   - an ECLIPSE-shaped second venue alongside (its own oval spots, lift-front entrance and exit, the handover kind,
--     its own ClubBeat Source): it holds its own count through the stadium's changes, and the two share no spot
--     claims, bodies or beat sources, and VenueDjs refuses its handover kind.
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The second venue,
-- the clock's tick, the drop move's name and the tracks' order are the test's own values.
local kitSrc, stubsHostSrc = ...
local Kit = require("./KitShim")(kitSrc, stubsHostSrc)
local Fixture = require("./StadiumFixture")
local ClubBeat = require("../client/ClubBeat")
local CrowdFlow = require("../CrowdFlow")
local DjRotation = require("../DjRotation")
local FloorSpots = require("../FloorSpots")
local KeyedRandom = require("../client/Show/KeyedRandom")
local RoomTypes = require("../client/Show/RoomTypes")
local TrackData = require("../client/Show/TrackData")
local VenueCrowd = require("../VenueCrowd")
local VenueDjs = require("../VenueDjs")
local VenueRun = require("../VenueRun")

type Point = Fixture.Point
type Track = ClubBeat.Track
type SemanticEvent = RoomTypes.SemanticEvent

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

local function eq(a: any, b: any, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

local EPS = 1e-6
local TICK = 0.1 -- the fake clock's seconds a tick
local SEEK_JUMP = 0.5 -- the follower's seek jump
local BAR_BEATS = 4
local DROP_MOVE = "DropMove" -- the test's drop move name
local SETTLE = 60 -- seconds the night runs past a level change for the count to settle (a ramp is under 30)
local PLAYS = 5 -- tracks the night plays: the fixture's two in turn, so four track changes
local KEYED: DjRotation.Keyed = { unit = KeyedRandom.unit, fromInt = KeyedRandom.fromInt }

assert(Kit.ShowCrowd ~= nil, "stadium_e2e: Kit.ShowCrowd (b3's 3ca18a4c) is not on this branch")
local LEVEL = Kit.ShowCrowd.Level
local SPACING, INSET = Kit.ClubLife.SpotSpacing, Kit.ClubLife.SpotInset
local VENUE, PLAN = Fixture.venue, Fixture.plan

-- ECLIPSE's shape (test values): a one-counter booth (the handover kind), an oval of pit spots, both the entrance and
-- the exit the lift front, 16 fixed dancers and 16 event dancers
local ECLIPSE_ID = "eclipse"
-- each venue's crowd seed from its id (VenueRun.crowdSeed, the one seed rule)
local STADIUM_SEED, ECLIPSE_SEED =
	VenueRun.crowdSeed(VENUE.Id, KeyedRandom), VenueRun.crowdSeed(ECLIPSE_ID, KeyedRandom)
local ECLIPSE_FIXED, ECLIPSE_EVENT = 16, 16
local ECLIPSE_LIFT: Point = { x = -300, y = 80, z = 40 }
local ECLIPSE_OVAL = { cx = -320, cy = 60, rx = 14, ry = 9, n = 40, z = 40 }
local ECLIPSE_FLOW = { ArriveRate = 2, LeaveRate = 3 }

local function key(p: Point): string
	return string.format("%.3f,%.3f,%.3f", p.x, p.y, p.z)
end

local function dist2(a: Point, b: Point): number
	return (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2
end

---------------------------------------------------------------------------------------------------------------------
-- the fake clock: every subscriber of every venue ticks on it
---------------------------------------------------------------------------------------------------------------------
local now = 0
local tickers: { [number]: (now: number) -> () } = {}
local nextTicker = 0
local pendingDone: { () -> () } = {} -- walks that arrive on the next tick

local function subscribeTick(callback: (now: number) -> ()): () -> ()
	nextTicker += 1
	local id = nextTicker
	tickers[id] = callback
	return function()
		tickers[id] = nil
	end
end

local function tick()
	now += TICK
	local done = pendingDone
	pendingDone = {}
	for _, fn in done do
		fn()
	end
	local ids = {}
	for id in tickers do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local fn = tickers[id]
		if fn ~= nil then
			fn(now)
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- a venue's fake crowd: its level signal and body adapter, recording every spawn, walk and retire
---------------------------------------------------------------------------------------------------------------------
type CrowdBody = { venue: string, n: number, at: Point, spot: Point?, retired: boolean }
type FakeCrowd = {
	id: string,
	level: string?,
	listeners: { () -> () },
	bodies: { CrowdBody },
	live: { [CrowdBody]: boolean },
	spawns: { Point },
	exits: { { from: Point, to: Point } },
	warnings: { string },
	maxStep: number,
	setLevel: (self: FakeCrowd, level: string) -> (),
}

local function fakeCrowd(id: string, level: string): FakeCrowd
	local f: FakeCrowd = {
		id = id,
		level = level,
		listeners = {},
		bodies = {},
		live = {},
		spawns = {},
		exits = {},
		warnings = {},
		maxStep = 0,
		setLevel = function(self: FakeCrowd, to: string)
			self.level = to
			for _, fn in self.listeners do
				fn()
			end
		end,
	}
	return f
end

local function crowdAdapter(f: FakeCrowd): VenueCrowd.Adapter
	return {
		spawn = function(_look: number, at: Point): VenueCrowd.Body?
			local body: CrowdBody = { venue = f.id, n = #f.bodies + 1, at = at, spot = nil, retired = false }
			table.insert(f.bodies, body)
			table.insert(f.spawns, at)
			f.live[body] = true
			return body
		end,
		walkTo = function(b: VenueCrowd.Body, point: Point, done: () -> ())
			local body = b :: CrowdBody
			if body.spot == nil then
				body.spot = point
			else
				table.insert(f.exits, { from = body.spot :: Point, to = point })
			end
			table.insert(pendingDone, function()
				body.at = point
				done()
			end)
		end,
		retire = function(b: VenueCrowd.Body)
			local body = b :: CrowdBody
			body.retired = true
			f.live[body] = nil
		end,
		look = function(arrival: number): number
			return arrival
		end,
	}
end

local function crowdRunner(
	f: FakeCrowd,
	counts: VenueCrowd.Counts,
	flow: CrowdFlow.Params,
	spots: { Point },
	entrances: { Point },
	exits: { Point },
	seed: number
): VenueCrowd.Runner
	return VenueCrowd.new({
		id = f.id,
		levels = LEVEL,
		counts = counts,
		flow = flow,
		spots = spots,
		entrances = entrances,
		exits = exits,
		seed = seed,
		keyed = KeyedRandom.unit,
		level = function(): string?
			return f.level
		end,
		changed = function(callback: () -> ()): () -> ()
			table.insert(f.listeners, callback)
			return function()
				local i = table.find(f.listeners, callback)
				if i ~= nil then
					table.remove(f.listeners, i)
				end
			end
		end,
		enabled = function(): boolean
			return true
		end,
		tick = subscribeTick,
		adapter = crowdAdapter(f),
		warn = function(reason: string, detail: string?)
			table.insert(f.warnings, reason .. " " .. tostring(detail))
		end,
	})
end

---------------------------------------------------------------------------------------------------------------------
-- a venue's fake DJs: bodies with their place, yaw, walks and moves; the track and drop signals
---------------------------------------------------------------------------------------------------------------------
type DjBody = {
	look: string,
	at: Point,
	yaw: number,
	moves: number,
	paths: { { Point } },
	removed: boolean,
	playing: boolean,
	walking: boolean,
	owed: number, -- the drops it should have danced: those fired while it stood, not playing
}
type FakeDjs = {
	bodies: { DjBody },
	trackListeners: { (track: VenueDjs.TrackId) -> () },
	dropListeners: { () -> () },
	warnings: { string },
}

local function listen<T>(list: { T }, callback: T): () -> ()
	table.insert(list, callback)
	return function()
		local i = table.find(list, callback)
		if i ~= nil then
			table.remove(list, i)
		end
	end
end

local function djAdapters(f: FakeDjs): VenueDjs.Adapters<string, DjBody>
	return {
		enabled = function(): boolean
			return true
		end,
		spawn = function(look: string, at: Point, yaw: number, playing: boolean): DjBody
			local body: DjBody = {
				look = look,
				at = at,
				yaw = yaw,
				moves = 0,
				paths = {},
				removed = false,
				playing = playing,
				walking = false,
				owed = 0,
			}
			table.insert(f.bodies, body)
			return body
		end,
		remove = function(body: DjBody)
			body.removed = true
		end,
		walkPath = function(body: DjBody, points: { Point }, done: () -> ())
			table.insert(body.paths, points)
			body.walking = true
			table.insert(pendingDone, function()
				body.at = points[#points]
				body.walking = false
				done()
			end)
		end,
		place = function(body: DjBody, at: Point, yaw: number)
			body.at, body.yaw = at, yaw
		end,
		face = function(body: DjBody, yaw: number)
			body.yaw = yaw
		end,
		play = function(body: DjBody, move: string)
			eq(move, DROP_MOVE, "the drop move")
			body.moves += 1
		end,
		role = function(body: DjBody, playing: boolean)
			body.playing = playing
		end,
		stage = function(_set: number, _stand: number) end,
		trackChanged = function(callback: (track: VenueDjs.TrackId) -> ()): () -> ()
			return listen(f.trackListeners, callback)
		end,
		onDrop = function(callback: () -> ()): () -> ()
			return listen(f.dropListeners, callback)
		end,
		warn = function(message: string)
			table.insert(f.warnings, message)
		end,
	}
end

local function djOpts(
	f: FakeDjs,
	id: string,
	djs: VenueDjs.Djs<string>,
	sets: { VenueDjs.DjSet },
	centre: Point
): VenueDjs.Opts<string, DjBody>
	return {
		id = id,
		sets = sets,
		centre = centre,
		djs = djs,
		lists = { Fixture.TRACKS },
		dropMove = DROP_MOVE,
		track = nil,
		keyed = KEYED,
		rotation = Fixture.ROTATION,
		adapters = djAdapters(f),
	}
end

---------------------------------------------------------------------------------------------------------------------
-- the beat: a venue's ClubBeat Source and follower, stepped on the fake clock
---------------------------------------------------------------------------------------------------------------------
local function beatSource(venue: string): ClubBeat.Source
	return ClubBeat.new({
		venue = venue,
		tracks = TrackData,
		tempo = {},
		beatsPerBar = BAR_BEATS,
		params = { energyStep = VENUE.Beat.EnergyStep, maxLate = VENUE.Beat.MaxLate, accent = nil },
		cuesOf = function(_key: string): { ClubBeat.Cue }?
			return nil
		end,
	})
end

local function trackOf(source: ClubBeat.Source, k: string): Track
	local track, reason = source:track(k)
	check(track ~= nil, k .. ": no track (" .. tostring(reason) .. ")")
	return track :: Track
end

---------------------------------------------------------------------------------------------------------------------
-- the two venues
---------------------------------------------------------------------------------------------------------------------
local function eclipseSpots(): { Point }
	local out: { Point } = {}
	local o = ECLIPSE_OVAL
	for k = 0, o.n - 1 do
		local a = k * 2 * math.pi / o.n
		table.insert(out, { x = o.cx + o.rx * math.cos(a), y = o.cy + o.ry * math.sin(a), z = o.z })
	end
	return out
end

local stadiumWarnings: { string } = {}
local STADIUM_SPOTS = VenueCrowd.spots({ floor = PLAN.Floor, spacing = SPACING, inset = INSET }, function(r, d)
	table.insert(stadiumWarnings, r .. " " .. tostring(d))
end)
local ECLIPSE_SPOTS = VenueCrowd.spots({ spots = eclipseSpots(), spacing = SPACING, inset = INSET }, function(r, d)
	table.insert(stadiumWarnings, r .. " " .. tostring(d))
end)
local ECLIPSE_COUNTS = VenueCrowd.castCounts(ECLIPSE_FIXED, ECLIPSE_EVENT, Kit.ClubLife.NightShare)

local stadiumCrowd = fakeCrowd(VENUE.Id, LEVEL.Low)
local eclipseCrowd = fakeCrowd(ECLIPSE_ID, LEVEL.Night)
local stadiumRunner =
	crowdRunner(stadiumCrowd, VENUE.Crowd.Counts, VENUE.Crowd, STADIUM_SPOTS, PLAN.Entrances, PLAN.Exits, STADIUM_SEED)
local eclipseRunner = crowdRunner(
	eclipseCrowd,
	ECLIPSE_COUNTS,
	ECLIPSE_FLOW,
	ECLIPSE_SPOTS,
	{ ECLIPSE_LIFT },
	{ ECLIPSE_LIFT },
	ECLIPSE_SEED
)

local stadiumDjs: FakeDjs = { bodies = {}, trackListeners = {}, dropListeners = {}, warnings = {} }
local eclipseDjs: FakeDjs = { bodies = {}, trackListeners = {}, dropListeners = {}, warnings = {} }
-- the stadium's Djs as VenueRun.djs gives them: WalkVia the plan's Walk.Via, in radians
local stadiumDjSet: VenueDjs.Djs<string> = {
	Cast = VENUE.Djs.Cast,
	OnStage = VENUE.Djs.OnStage,
	Rotation = VENUE.Djs.Rotation,
	Lane = VENUE.Djs.Lane,
	Step = VENUE.Djs.Step,
	Run = VENUE.Djs.Run,
	WalkVia = PLAN.Walk.Via,
}
local djRunner, djReason = VenueDjs.new(djOpts(stadiumDjs, VENUE.Id, stadiumDjSet, PLAN.Sets, PLAN.Floor.Centre))
local eclipseBooth: { VenueDjs.DjSet } = { { Id = "Booth", Set = 1, Facing = 0, Stands = { ECLIPSE_LIFT } } }
local eclipseDjSet: VenueDjs.Djs<string> = {
	Cast = { Headliner = "Hina", Hype = { "Yena", "Riku" } },
	Rotation = { Kind = Fixture.ROTATION.Handover, Every = 2 },
	Lane = VENUE.Djs.Lane,
	Step = VENUE.Djs.Step,
	Run = VENUE.Djs.Run,
	WalkVia = 0,
}
local eclipseDjRunner, eclipseDjReason =
	VenueDjs.new(djOpts(eclipseDjs, ECLIPSE_ID, eclipseDjSet, eclipseBooth, ECLIPSE_LIFT))

local stadiumSource, eclipseSource = beatSource(VENUE.Id), beatSource(ECLIPSE_ID)
local stadiumFollower, eclipseFollower = ClubBeat.follow(), ClubBeat.follow()

---------------------------------------------------------------------------------------------------------------------
-- the scripted night: the stadium plays the fixture's tracks in turn, ECLIPSE the same keys the other way round; the
-- stadium's level goes Low, Night, Full, Off at set times, ECLIPSE's Night then Full
---------------------------------------------------------------------------------------------------------------------
local SCHEDULE: { { at: number, crowd: FakeCrowd, level: string } } = {
	{ at = 200, crowd = stadiumCrowd, level = LEVEL.Night },
	{ at = 400, crowd = stadiumCrowd, level = LEVEL.Full },
	{ at = 700, crowd = stadiumCrowd, level = LEVEL.Off },
	{ at = 900, crowd = eclipseCrowd, level = LEVEL.Full },
}

type Sample = { at: number, stadium: number, stadiumBodies: number, eclipse: number }
type Change = {
	track: number,
	before: VenueDjs.State,
	after: VenueDjs.State,
	paths: { number }, -- each body's walks so far, after the change
}

local samples: { Sample } = {}
local levelAt: { [number]: number } = {} -- each stadium level change's time: the count just before it
local changes: { Change } = {}
local dropsFired, dropsExpected, eclipseDrops = 0, 0, 0
local stadiumTracks: { Track } = {}
local eclipseTracks: { Track } = {}

local function runSchedule()
	for _, s in SCHEDULE do
		if s.at > now - TICK and s.at <= now then
			if s.crowd == stadiumCrowd then
				levelAt[s.at] = stadiumRunner:count()
			end
			s.crowd:setLevel(s.level)
		end
	end
end

local function fireDrops(events: { SemanticEvent }, listeners: { () -> () }): number
	local n = 0
	for _, e in events do
		if ClubBeat.isDrop(e) then
			n += 1
			if listeners == stadiumDjs.dropListeners then
				for _, body in stadiumDjs.bodies do
					if not body.playing and not body.walking then
						body.owed += 1
					end
				end
			end
			for _, fn in listeners do
				fn()
			end
		end
	end
	return n
end

local function changeTrack(play: number)
	local runner = djRunner :: VenueDjs.Runner
	local before = runner.state()
	for _, fn in stadiumDjs.trackListeners do
		fn(play)
	end
	if play == 1 then
		return -- the first signal names the track playing
	end
	local paths = {}
	for i, body in stadiumDjs.bodies do
		paths[i] = #body.paths
	end
	table.insert(changes, { track = play, before = before, after = runner.state(), paths = paths })
end

local function playTrack(play: number)
	local tracks = Fixture.TRACKS
	local k = tracks[(play - 1) % #tracks + 1]
	local other = tracks[#tracks - (play - 1) % #tracks]
	local track, eclipseTrack = trackOf(stadiumSource, k), trackOf(eclipseSource, other)
	table.insert(stadiumTracks, track)
	table.insert(eclipseTracks, eclipseTrack)
	changeTrack(play)
	local start = now
	local duration = TrackData[k].duration
	local last = 0
	while now - start + TICK < duration do
		tick()
		runSchedule()
		last = now - start
		dropsFired += fireDrops(stadiumFollower:step(track, last, now, false, SEEK_JUMP), stadiumDjs.dropListeners)
		eclipseDrops += fireDrops(
			eclipseFollower:step(eclipseTrack, last, now, false, SEEK_JUMP),
			eclipseDjs.dropListeners
		)
		table.insert(samples, {
			at = now,
			stadium = stadiumRunner:count(),
			stadiumBodies = stadiumRunner:bodies(),
			eclipse = eclipseRunner:count(),
		})
	end
	for _, e in track.stream.events do
		if ClubBeat.isDrop(e) and e.time <= last then
			dropsExpected += 1
		end
	end
end

stadiumRunner:start()
eclipseRunner:start()
for play = 1, PLAYS do
	playTrack(play)
end

---------------------------------------------------------------------------------------------------------------------
-- the checks
---------------------------------------------------------------------------------------------------------------------
-- the stadium's wanted count at time t (the schedule's last change at or before it)
local function stadiumTarget(t: number): number
	local counts = VENUE.Crowd.Counts
	local want = counts.Low
	local byLevel = { [LEVEL.Night] = counts.Night, [LEVEL.Full] = counts.Full, [LEVEL.Off] = 0 }
	for _, s in SCHEDULE do
		if s.crowd == stadiumCrowd and s.at <= t + EPS then
			want = byLevel[s.level]
		end
	end
	return want
end

test("the night ran long enough for every level and track change", function()
	check(now > SCHEDULE[#SCHEDULE].at + SETTLE, "the night ended at " .. now)
	eq(#changes, PLAYS - 1, "track changes")
	eq(djReason, nil, "the stadium's DJs' reason")
	check(djRunner ~= nil, "no stadium DJ runner")
	eq(#stadiumWarnings, 0, "spot warnings")
end)

test("the stadium's count ramps to 60, 90, 120 and 0", function()
	local counts = VENUE.Crowd.Counts
	eq(levelAt[200], counts.Low, "the count before Night")
	eq(levelAt[400], counts.Night, "the count before Full")
	eq(levelAt[700], counts.Full, "the count before Off")
	local final = samples[#samples]
	eq(final.stadium, 0, "the count after Off")
	eq(final.stadiumBodies, 0, "the bodies left after Off")
	local live = 0
	for _ in stadiumCrowd.live do
		live += 1
	end
	eq(live, 0, "bodies never retired")
	eq(#stadiumCrowd.warnings, 0, "the stadium crowd's warnings: " .. table.concat(stadiumCrowd.warnings, "; "))
end)

test("the count ramps a few a tick, never past its target", function()
	local prev = 0
	local most = math.max(math.ceil(VENUE.Crowd.ArriveRate), math.ceil(VENUE.Crowd.LeaveRate))
	for _, s in samples do
		local target = stadiumTarget(s.at)
		check(math.abs(s.stadium - prev) <= most, string.format("a jump of %d at %.1f", s.stadium - prev, s.at))
		if prev <= target then
			check(s.stadium >= prev and s.stadium <= target, string.format("overshot up at %.1f", s.at))
		else
			check(s.stadium <= prev and s.stadium >= target, string.format("overshot down at %.1f", s.at))
		end
		prev = s.stadium
	end
end)

test("arrivals spawn at their keyed entrances", function()
	check(#stadiumCrowd.spawns >= VENUE.Crowd.Counts.Full, "only " .. #stadiumCrowd.spawns .. " arrivals")
	for i, at in stadiumCrowd.spawns do
		local want = CrowdFlow.pickEntrance(PLAN.Entrances, i, STADIUM_SEED, KeyedRandom.unit)
		check(want ~= nil and key(want) == key(at), "arrival " .. i .. " spawned off its entrance")
	end
end)

test("leavers walk to the exit nearest their spot", function()
	eq(#stadiumCrowd.exits, #stadiumCrowd.spawns, "leavers")
	for i, leave in stadiumCrowd.exits do
		local best = math.huge
		for _, e in PLAN.Exits do
			best = math.min(best, dist2(leave.from, e))
		end
		check(math.abs(dist2(leave.from, leave.to) - best) < EPS, "leaver " .. i .. " went to a farther exit")
		check(table.find(PLAN.Exits, leave.to) ~= nil, "leaver " .. i .. " went off the exits")
	end
end)

test("every dancer stands on a ring spot outside every compound", function()
	local ring: { [string]: boolean } = {}
	for _, p in FloorSpots.ring(PLAN.Floor, SPACING, INSET) do
		ring[key(p)] = true
	end
	local floor = PLAN.Floor
	for _, body in stadiumCrowd.bodies do
		local spot = body.spot :: Point
		check(ring[key(spot)] == true, "body " .. body.n .. " is off the ring's spots")
		local r = math.sqrt(dist2(spot, floor.Centre))
		check(r >= floor.InnerR + INSET - EPS and r <= floor.OuterR - INSET + EPS, "body " .. body.n .. " off the ring")
		for b, box in floor.Exclusions do
			local inside = spot.x >= box.min.x - INSET
				and spot.x <= box.max.x + INSET
				and spot.y >= box.min.y - INSET
				and spot.y <= box.max.y + INSET
			check(not inside, "body " .. body.n .. " in compound " .. b)
		end
	end
end)

test("the group plays at the run's set, the role passing, walking to the other set only at a change of set", function()
	local centre = PLAN.Floor.Centre
	local onStage = VENUE.Djs.OnStage
	eq(#stadiumDjs.bodies, onStage, "DJ bodies")
	eq(stadiumDjs.bodies[1].look, VENUE.Djs.Cast.Headliner, "the first body's look")
	local walked = 0
	for c, change in changes do
		local run = assert(DjRotation.runAt(change.track, #PLAN.Sets, VENUE.Id, KEYED, VENUE.Djs.Run))
		eq(change.after.play, change.track, "play " .. change.track)
		eq(change.after.set, run.set, "play " .. change.track .. ": the run's set")
		eq(change.after.playing, DjRotation.playing(change.track, onStage), "play " .. change.track .. ": the stand")
		local moved = change.after.set ~= change.before.set
		for i, body in stadiumDjs.bodies do
			local before = if c > 1 then changes[c - 1].paths[i] else 0
			eq(change.paths[i] - before, if moved then 1 else 0, "play " .. change.track .. ": DJ " .. i .. "'s walks")
			if moved then
				local path = body.paths[change.paths[i]]
				local from, to = PLAN.Sets[change.before.set], PLAN.Sets[change.after.set]
				check(
					dist2(path[1], from.Stands[i]) < EPS,
					"play " .. change.track .. ": the walk starts off its stand"
				)
				check(
					dist2(path[#path], to.Stands[i]) < EPS,
					"play " .. change.track .. ": the walk ends off its stand"
				)
				local lane = math.sqrt(dist2(from.Stands[i], centre)) + VENUE.Djs.Lane
				for p = 2, #path - 1 do
					check(math.abs(math.sqrt(dist2(path[p], centre)) - lane) < EPS, "off the lane")
					if p > 2 then
						check(math.sqrt(dist2(path[p], path[p - 1])) <= VENUE.Djs.Step + EPS, "a lane step past Step")
					end
				end
				walked += 1
			end
		end
	end
	check(walked > 0, "the night saw no change of set")
	local last = PLAN.Sets[changes[#changes].after.set]
	for i, body in stadiumDjs.bodies do
		check(
			dist2(body.at, last.Stands[i]) < EPS and math.abs(body.yaw - last.Facing) < EPS,
			"DJ " .. i .. " at the end"
		)
	end
end)

test("each DJ plays every drop it stands for, not playing and not walking", function()
	check(dropsFired > 0, "no drop fired")
	eq(dropsFired, dropsExpected, "drops fired")
	local danced = 0
	for i, body in stadiumDjs.bodies do
		eq(body.moves, body.owed, "DJ " .. i .. "'s drop moves")
		danced += body.moves
	end
	check(danced > 0, "nobody danced")
	eq(#stadiumDjs.warnings, 0, "the stadium DJs' warnings: " .. table.concat(stadiumDjs.warnings, "; "))
end)

test("ECLIPSE runs alongside and shares nothing", function()
	eq(eclipseDjRunner, nil, "a VenueDjs runner for the handover kind")
	eq(eclipseDjReason, VenueDjs.REASON.HANDOVER_KIND, "the handover kind's reason")
	eq(#eclipseDjs.bodies, 0, "ECLIPSE DJ bodies")
	check(eclipseDrops > 0, "ECLIPSE's follower fired no drop")
	for _, s in samples do
		check(s.eclipse <= ECLIPSE_COUNTS.Full, "ECLIPSE overshot at " .. s.at)
		if s.at > SCHEDULE[3].at + SETTLE and s.at < SCHEDULE[4].at then
			eq(s.eclipse, ECLIPSE_COUNTS.Night, "ECLIPSE's count through the stadium's Off")
		end
	end
	eq(samples[#samples].eclipse, ECLIPSE_COUNTS.Full, "ECLIPSE's count at the end")
	local stadiumSpots: { [string]: boolean } = {}
	for _, p in STADIUM_SPOTS do
		stadiumSpots[key(p)] = true
	end
	for _, body in eclipseCrowd.bodies do
		eq(body.venue, ECLIPSE_ID, "an ECLIPSE body's venue")
		check(stadiumCrowd.live[body] == nil, "an ECLIPSE body in the stadium's crowd")
		check(stadiumSpots[key(body.spot :: Point)] == nil, "an ECLIPSE body on a stadium spot")
		eq(key(body.at), key(body.spot :: Point), "an ECLIPSE dancer off its spot")
	end
	for _, body in stadiumCrowd.bodies do
		eq(body.venue, VENUE.Id, "a stadium body's venue")
		check(eclipseCrowd.live[body] == nil, "a stadium body in ECLIPSE's crowd")
	end
	for i, track in stadiumTracks do
		for _, other in eclipseTracks do
			check(track ~= other, "a Track shared between the venues' sources (play " .. i .. ")")
		end
	end
	eq(#eclipseCrowd.warnings, 0, "ECLIPSE's crowd warnings: " .. table.concat(eclipseCrowd.warnings, "; "))
end)

test("stop retires every body and disconnects", function()
	eclipseRunner:stop()
	stadiumRunner:stop();
	(djRunner :: VenueDjs.Runner).stop()
	eq(eclipseRunner:bodies(), 0, "ECLIPSE bodies after stop")
	eq(next(eclipseCrowd.live), nil, "an ECLIPSE body not retired at stop")
	for _, body in stadiumDjs.bodies do
		check(body.removed, body.look .. " not removed")
	end
	eq(next(tickers), nil, "a tick still connected")
	eq(#stadiumDjs.trackListeners + #stadiumDjs.dropListeners, 0, "a DJ signal still connected")
	eq(#stadiumCrowd.listeners + #eclipseCrowd.listeners, 0, "a level signal still connected")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("stadium_e2e: " .. #failed .. " failed: " .. table.concat(failed, ", "))
end
