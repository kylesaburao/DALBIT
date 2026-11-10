--!strict
-- Offline tests for a show venue's runner data (studio/club/VenueRun.luau, brief 42 answer 39 item 8, answer 50):
--   - ECLIPSE's levels with fakes: the fixed cast in at every level but Off with its Crowd.Runner on (castOn), the
--     extras' runner on the cast's counts less the fixed cast (extraCounts), so the club holds 0, 16, 16 plus half the
--     event dancers and 16 plus all of them at Off, Low, Night and Full; an unset level is Low; with the runner off the
--     fixed cast stays at every level and no extras run (today's);
--   - the extras never take a pit spot the fixed cast holds (VenueCrowd's free over a fake Claims);
--   - the stadium glue from StadiumFixture: the geometry read from the plan module's table at the entry's path (list
--     points too, raised by a base height), its malformed fields refused, the venue from the entry (ClubLifeVenue.new
--     on the fixture's sound), the cast resolved by look name (a missing name reported), and both runners built from
--     the data and run: the crowd ramps to the fixture's Low and the DJs on stage stand at their stands;
--   - the one seed rule: the crowd's seed is KeyedRandom.hash of the venue id, the DJs' the id itself.
-- Run from the repo root:
--     luau studio/club/tests/venuerun.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The values are the
-- tests' own (the fixture's and the venue fields' shapes), so the expectations don't move when Kit is tuned.
local Fixture = require("./StadiumFixture")
local KeyedRandom = require("../client/Show/KeyedRandom")
local Venue = require("../ClubLifeVenue")
local VenueCrowd = require("../VenueCrowd")
local VenueDjs = require("../VenueDjs")
local VenueRun = require("../VenueRun")

type Point = VenueRun.Point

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

-- the tests' own values
local LEVELS = { Off = "Off", Low = "Low", Night = "Night", Full = "Full" }
local FIXED, EVENT, HALF = 16, 16, 0.5 -- ECLIPSE's shape: the fixed cast, the event dancers, the Night share
local SPACING, INSET = 4, 1.5
local TICK = 0.5
local SETTLE = 200 -- ticks: enough for any level change at the flows' rates
local VENUE, PLAN = Fixture.venue, Fixture.plan

---------------------------------------------------------------------------------------------------------------------
-- fakes: a level signal, a clock, a body adapter (walks finish on the next tick), Claims
---------------------------------------------------------------------------------------------------------------------
type Fake = {
	level: string?,
	listeners: { () -> () },
	ticks: { (number) -> () },
	now: number,
	pending: { () -> () },
	live: number,
	at: { Point },
	warnings: { string },
}

local function fake(level: string?): Fake
	return { level = level, listeners = {}, ticks = {}, now = 0, pending = {}, live = 0, at = {}, warnings = {} }
end

local function listen<T>(list: { T }, cb: T): () -> ()
	table.insert(list, cb)
	return function()
		local i = table.find(list, cb)
		if i ~= nil then
			table.remove(list, i)
		end
	end
end

local function setLevel(f: Fake, level: string?)
	f.level = level
	for _, fn in table.clone(f.listeners) do
		fn()
	end
end

local function run(f: Fake, n: number)
	for _ = 1, n do
		f.now += TICK
		local done = f.pending
		f.pending = {}
		for _, fn in done do
			fn()
		end
		for _, fn in table.clone(f.ticks) do
			fn(f.now)
		end
	end
end

local function adapter(f: Fake): VenueCrowd.Adapter
	return {
		spawn = function(_look: number, at: Point): VenueCrowd.Body?
			f.live += 1
			return { at = at }
		end,
		walkTo = function(body: VenueCrowd.Body, point: Point, done: () -> ())
			table.insert(f.at, point)
			table.insert(f.pending, function()
				(body :: { at: Point }).at = point
				done()
			end)
		end,
		retire = function(_body: VenueCrowd.Body)
			f.live -= 1
		end,
		look = function(arrival: number): number
			return arrival
		end,
	}
end

local function runner(f: Fake, data: VenueRun.CrowdData, free: ((number) -> boolean)?): VenueCrowd.Runner
	return VenueCrowd.new({
		id = data.id,
		levels = LEVELS,
		counts = data.counts,
		flow = data.flow,
		spots = data.spots,
		entrances = data.entrances,
		exits = data.exits,
		seed = data.seed,
		keyed = KeyedRandom.unit,
		level = function(): string?
			return f.level
		end,
		changed = function(cb: () -> ()): () -> ()
			return listen(f.listeners, cb)
		end,
		enabled = function(): boolean
			return true
		end,
		tick = function(cb: (number) -> ()): () -> ()
			return listen(f.ticks, cb)
		end,
		adapter = adapter(f),
		warn = function(reason: string, detail: string?)
			table.insert(f.warnings, reason .. " " .. tostring(detail))
		end,
		free = free,
	})
end

-- ECLIPSE's shape: an oval of pit spots, the lift front its one way in and out
local LIFT: Point = { x = -300, y = 80, z = 40 }
local function oval(n: number): { Point }
	local out: { Point } = {}
	for k = 0, n - 1 do
		local a = k * 2 * math.pi / n
		table.insert(out, { x = -320 + 14 * math.cos(a), y = 60 + 9 * math.sin(a), z = 40 })
	end
	return out
end
local PIT = oval(48)

local function eclipseData(): VenueRun.CrowdData
	local data, why = VenueRun.crowd({
		id = "eclipse",
		crowd = {
			Counts = VenueRun.extraCounts(VenueCrowd.castCounts(FIXED, EVENT, HALF), FIXED),
			ArriveRate = 2,
			LeaveRate = 3,
		},
		spots = PIT,
		entrances = { LIFT },
		exits = { LIFT },
		spacing = SPACING,
		inset = INSET,
		keyed = KeyedRandom,
		warn = function() end,
	})
	check(data ~= nil, "ECLIPSE's data: " .. tostring(why))
	return data :: VenueRun.CrowdData
end

---------------------------------------------------------------------------------------------------------------------
-- the tests
---------------------------------------------------------------------------------------------------------------------
test("ECLIPSE's levels: Off 0, Low the fixed 16, Night 16 + half the event dancers, Full 16 + all", function()
	local f = fake(LEVELS.Low)
	local extras = runner(f, eclipseData())
	extras:start()
	local function club(): number
		return (if VenueRun.castOn(true, f.level, LEVELS.Off) then FIXED else 0) + extras:count()
	end
	local want: { { level: string, count: number } } = {
		{ level = LEVELS.Low, count = FIXED },
		{ level = LEVELS.Night, count = FIXED + math.floor(EVENT * HALF) },
		{ level = LEVELS.Full, count = FIXED + EVENT },
		{ level = LEVELS.Off, count = 0 },
		{ level = LEVELS.Night, count = FIXED + math.floor(EVENT * HALF) },
		{ level = LEVELS.Low, count = FIXED },
	}
	for _, w in want do
		setLevel(f, w.level)
		run(f, SETTLE)
		eq(club(), w.count, w.level)
	end
	setLevel(f, nil)
	run(f, SETTLE)
	eq(club(), FIXED, "an unset level is Low")
	eq(extras:bodies(), 0, "at Low every extra has gone")
	extras:stop()
end)

test("with ECLIPSE's Crowd.Runner off the fixed cast stays at every level (today's)", function()
	for _, level in { LEVELS.Off, LEVELS.Low, LEVELS.Night, LEVELS.Full } do
		check(VenueRun.castOn(false, level, LEVELS.Off), "the cast stays at " .. level)
	end
	check(VenueRun.castOn(false, nil, LEVELS.Off), "the cast stays with no level")
	local counts = VenueRun.extraCounts(VenueCrowd.castCounts(FIXED, EVENT, HALF), FIXED)
	eq(counts.Low, 0, "no extras at Low")
	eq(counts.Night, math.floor(EVENT * HALF), "Night's extras")
	eq(counts.Full, EVENT, "Full's extras")
	local below = VenueRun.extraCounts({ Low = 3, Night = 5, Full = 9 }, FIXED)
	eq(below.Full, 0, "never below none")
end)

test("the extras never take a pit spot another crowd holds", function()
	local held: { [number]: boolean } = {}
	for i = 1, #PIT, 3 do
		held[i] = true
	end
	local f = fake(LEVELS.Full)
	local data = eclipseData()
	local extras = runner(f, data, function(i: number): boolean
		return held[i] == nil
	end)
	extras:start()
	run(f, SETTLE)
	eq(extras:count(), EVENT, "the full event crowd")
	for _, p in f.at do
		for i in held do
			check(p ~= data.spots[i], "an extra walked to a held spot")
		end
	end
	extras:stop()
	eq(f.live, 0, "stop retires every extra")
end)

test("the stadium's geometry from its plan module's table at the entry's path", function()
	local raw = VenueRun.find(Fixture.planRoot, VENUE.Geometry.Path)
	check(rawequal(raw, PLAN), "the path finds the plan's geometry")
	eq(VenueRun.find(Fixture.planRoot, { "Production", "Nowhere" }), nil, "a missing key")
	local g, why = VenueRun.geometry(raw, 0)
	check(g ~= nil, "geometry: " .. tostring(why))
	local geo = g :: VenueRun.Geometry
	eq(#geo.Sets, #PLAN.Sets, "the sets")
	eq(geo.Sets[2].Id, PLAN.Sets[2].Id, "in order")
	eq(#geo.Sets[1].Stands, #PLAN.Sets[1].Stands, "the stands")
	eq(geo.Walk.R1, PLAN.Walk.R1, "the walk band")
	eq(geo.Walk.Via, PLAN.Walk.Via, "its side")
	eq(#geo.Entrances, #PLAN.Entrances, "the entrances")
	eq(#geo.Exits, #PLAN.Exits, "the exits")
	eq(#geo.Floor.Exclusions, #PLAN.Floor.Exclusions, "the compounds")
	local raised = assert(VenueRun.geometry(raw, 100))
	eq(raised.Floor.Z, PLAN.Floor.Z + 100, "the floor raised by the base")
	eq(raised.Sets[1].Stands[1].z, PLAN.Sets[1].Stands[1].z + 100, "a stand raised by the base")
	eq(raised.Walk.R0, PLAN.Walk.R0, "a radius is not raised")
	local listed = assert(VenueRun.geometry({
		Sets = { { Id = "A", Set = 1, Facing = 0, Stands = { { 1, 2, 3 } } } },
		Walk = { R0 = 1, R1 = 2, Via = 0 },
		Floor = { Centre = { 0, 0, 0 }, InnerR = 1, OuterR = 9, Z = 0, Exclusions = {} },
		Entrances = { { 9, 0, 0 } },
		Exits = { { -9, 0, 0 } },
		Zone = { min = { -10, -10, -1 }, max = { 10, 10, 5 } },
	}, 0))
	eq(listed.Sets[1].Stands[1].y, 2, "a list point's y")
	local bad, reason = VenueRun.geometry({ Sets = {} }, 0)
	eq(bad, nil, "a plan lacking its fields is refused")
	check(reason ~= nil and string.find(reason, VenueRun.Reason.BadField, 1, true) ~= nil, "its reason names the field")
	local noVia = table.clone(PLAN) :: { [string]: any }
	noVia.Walk = { R0 = PLAN.Walk.R0, R1 = PLAN.Walk.R1 }
	local sideless, whySide = VenueRun.geometry(noVia, 0)
	eq(sideless, nil, "a walk band without its side is refused")
	check(whySide ~= nil and string.find(whySide, "Walk", 1, true) ~= nil, "its reason names the walk")
	eq((VenueRun.geometry(nil, 0)), nil, "no geometry")
end)

test("the stadium glue: the venue, the cast by name and both runners from StadiumFixture", function()
	-- the entry's parts ClubLifeVenue reads (the venue's Kit.ShowVenues entry, its runner fields aside)
	local entry: Venue.Entry = {
		Id = VENUE.Id,
		Zone = VENUE.Zone,
		Lists = VENUE.Lists,
		Beat = VENUE.Beat,
		Names = VENUE.Names,
	}
	local venue, why = Venue.new({
		entry = entry,
		sound = Fixture.sound,
		defaultVenue = "eclipse",
		defaultConfig = "ClubLife",
		seatZone = {},
		claimKey = function(v: string, kind: string, i: number): string
			return v .. ":" .. kind .. ":" .. i
		end,
		kinds = { Pit = "Pit", Vip = "Vip" },
	})
	check(venue ~= nil, "the venue: " .. tostring(why))
	local v = venue :: Venue.Venue
	eq(v.lists[1], Fixture.TRACKS, "its lists are its Lists' playlist")
	local geo = assert(VenueRun.geometry(VenueRun.find(Fixture.planRoot, VENUE.Geometry.Path), 0))
	-- the crowd
	local f = fake(LEVELS.Low)
	local data = assert(VenueRun.crowd({
		id = VENUE.Id,
		crowd = VENUE.Crowd,
		geometry = geo,
		spacing = SPACING,
		inset = INSET,
		keyed = KeyedRandom,
		warn = function() end,
	}))
	eq(data.seed, KeyedRandom.hash({ VENUE.Id }), "the crowd's seed from the venue id")
	local crowd = runner(f, data)
	crowd:start()
	run(f, SETTLE)
	eq(crowd:count(), VENUE.Crowd.Counts.Low, "the stadium holds its Low")
	crowd:stop()
	-- the cast by look name, one missing
	local looks = { { name = VENUE.Djs.Cast.Headliner } }
	for i = 1, #VENUE.Djs.Cast.Hype - 1 do
		table.insert(looks, { name = VENUE.Djs.Cast.Hype[i] })
	end
	local function nameOf(look: { name: string }): string
		return look.name
	end
	local cast, missing = VenueRun.cast(VENUE.Djs.Cast, looks, nameOf)
	check(cast ~= nil, "a cast")
	eq(#missing, 1, "one name not found")
	eq(missing[1], VENUE.Djs.Cast.Hype[#VENUE.Djs.Cast.Hype], "the last hype DJ's")
	local noHead = VenueRun.cast({ Headliner = "Nobody", Hype = {} }, looks, nameOf)
	eq(noHead, nil, "no cast without its headliner")
	local full = table.clone(looks)
	table.insert(full, { name = VENUE.Djs.Cast.Hype[#VENUE.Djs.Cast.Hype] })
	local whole = assert((VenueRun.cast(VENUE.Djs.Cast, full, nameOf)), "the whole cast")
	-- the DJs
	local dj = assert(VenueRun.djs({
		id = VENUE.Id,
		djs = VENUE.Djs,
		geometry = geo,
		cast = whole,
		lists = v.lists,
		rotation = Fixture.ROTATION,
	}))
	eq(dj.dropMove, VENUE.Djs.DropMove, "the drop move")
	local spawned = 0
	local djRunner, reason = VenueDjs.new({
		id = dj.id,
		sets = dj.sets,
		centre = dj.centre,
		djs = dj.djs,
		lists = dj.lists,
		dropMove = dj.dropMove,
		track = nil,
		keyed = KeyedRandom,
		rotation = dj.rotation,
		adapters = {
			enabled = function(): boolean
				return true
			end,
			spawn = function(_look: { name: string }, _at: Point, _yaw: number, _playing: boolean): number
				spawned += 1
				return spawned
			end,
			remove = function(_b: number) end,
			walkPath = function(_b: number, _p: { Point }, done: () -> ())
				done()
			end,
			place = function(_b: number, _p: Point, _y: number) end,
			face = function(_b: number, _y: number) end,
			play = function(_b: number, _m: string) end,
			role = function(_b: number, _playing: boolean) end,
			stage = function(_set: number, _stand: number) end,
			trackChanged = function(_cb: (VenueDjs.TrackId) -> ()): () -> ()
				return function() end
			end,
			onDrop = function(_cb: () -> ()): () -> ()
				return function() end
			end,
			warn = function(m: string)
				error(m)
			end,
		},
	})
	check(djRunner ~= nil, "the DJs' runner: " .. tostring(reason))
	eq(spawned, VENUE.Djs.OnStage, "the DJs on stage stand at their stands")
	eq(dj.djs.WalkVia, geo.Walk.Via, "the walk's side, the geometry's")
	local noValues = VenueRun.djs({
		id = VENUE.Id,
		djs = { Rotation = VENUE.Djs.Rotation },
		geometry = geo,
		cast = whole,
		lists = v.lists,
		rotation = Fixture.ROTATION,
	})
	eq(noValues, nil, "no Lane, Step, DropMove or Run: no DJs")
end)

test("a venue with no spots, entrances or exits builds no crowd", function()
	local _, why = VenueRun.crowd({
		id = "empty",
		crowd = VENUE.Crowd,
		spots = {},
		entrances = { LIFT },
		exits = { LIFT },
		spacing = SPACING,
		inset = INSET,
		keyed = KeyedRandom,
		warn = function() end,
	})
	eq(why, VenueRun.Reason.NoSpots, "no spots")
	_, why = VenueRun.crowd({
		id = "shut",
		crowd = VENUE.Crowd,
		spots = PIT,
		entrances = {},
		exits = { LIFT },
		spacing = SPACING,
		inset = INSET,
		keyed = KeyedRandom,
		warn = function() end,
	})
	eq(why, VenueRun.Reason.NoEntrance, "no entrances")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("venuerun: " .. #failed .. " failed")
end
