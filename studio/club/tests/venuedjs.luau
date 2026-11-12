--!strict
-- Offline tests for a venue's DJ runner, the "set" rotation kind (studio/club/VenueDjs.luau) with fake adapters: the
-- start's spawn at the run's set, the role passing at each track, the group's walk to the other set round the side
-- WalkVia names, the stage given (the set's plan number and the stand playing, on a change), the drop move, a restart, a fast double set change, two runners side by side, the enabled switch, stop,
-- the rejected kinds and data, the swaps at the two sets, and the house hold (DjHold: the group at the main set, room made
-- at two stands, the counter, swaps and lines held, the player's stand staged, and the resume). Run from the repo root:
--     luau studio/club/tests/venuedjs.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The sets, cast, path
-- cfg and drop move are the tests' own: two sets of 4 stands half a turn apart on a circle, a headliner and 6 hype DJs.
local DjHold = require("../DjHold")
local DjRotation = require("../DjRotation")
local KeyedRandom = require("../client/Show/KeyedRandom")
local VenueDjs = require("../VenueDjs")

type Point = DjRotation.Point
type DjSet = VenueDjs.DjSet

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local success, err = pcall(function()
		fn()
	end)
	if success then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local EPS = 1e-6

local function eq(a: any, b: any, what: string)
	if a ~= b then
		error(string.format("%s: expected %s, got %s", what, tostring(b), tostring(a)), 2)
	end
end

local function ok(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

local function near(p: Point, q: Point, what: string)
	ok(math.abs(p.x - q.x) < EPS and math.abs(p.y - q.y) < EPS and math.abs(p.z - q.z) < EPS, what)
end

local HYPE = 6
local ON_STAGE = 4
local STANDS = 4
local RADIUS = 20
local HEIGHT = 8
local STAND_GAP = 3
local CENTRE: Point = { x = 40, y = -12, z = HEIGHT }
local DROP = "TestDrop"
local CFG: DjRotation.PathCfg = { Lane = -3, Step = 2 }
local RUN = { 1, 4 }
local VIA = math.pi / 2 -- the north side
-- the rotation's names (Kit.ShowVenueRotation's shape; the test's own values)
local ROTATION: VenueDjs.RotationNames = { Handover = "handover", Set = "set", Track = "track" }
local TRACKS = 24
local LISTS = { { "a1", "a2", "a3" }, { "b1", "b2" } }

-- two sets, the main one west (bearing pi), each with its stands left to right as its DJs face out
local sets: { DjSet } = {}
for n, bearing in { math.pi, 0 } do
	local stands: { Point } = {}
	for i = 1, STANDS do
		local a = bearing + ((STANDS + 1) / 2 - i) * STAND_GAP / RADIUS
		table.insert(stands, { x = CENTRE.x + RADIUS * math.cos(a), y = CENTRE.y + RADIUS * math.sin(a), z = HEIGHT })
	end
	table.insert(sets, { Id = "set" .. n, Set = n, Facing = bearing, Stands = stands })
end

local hypeLooks: { string } = {}
for j = 1, HYPE do
	table.insert(hypeLooks, "hype" .. j)
end

local function djs(kind: string, every: string): VenueDjs.Djs<string>
	return {
		Cast = { Headliner = "head", Hype = hypeLooks },
		OnStage = ON_STAGE,
		Rotation = { Kind = kind, Every = every },
		Lane = CFG.Lane,
		Step = CFG.Step,
		Run = RUN,
		WalkVia = VIA,
	}
end

type Body = {
	look: string,
	at: Point,
	yaw: number,
	removed: boolean,
	moves: { Point },
	played: { string },
	spoke: { boolean }, -- each drop move's speak
	playing: boolean,
	roles: number,
}
type Walk = { body: Body, points: { Point }, done: () -> () }
type Fake = {
	adapters: VenueDjs.Adapters<string, Body>,
	bodies: { Body },
	walks: { Walk },
	warnings: { string },
	track: ((VenueDjs.TrackId) -> ())?,
	drop: (() -> ())?,
	connected: number,
	on: boolean,
	onClock: ((number?, number) -> ())?,
	-- each stage given: the set's plan number and the stand playing
	stages: { { set: number, stand: number } },
}

-- fake adapters: bodies are tables, a walk is recorded and finishes only when the test calls its done
local function fake(): Fake
	local f: Fake
	f = {
		bodies = {},
		walks = {},
		warnings = {},
		track = nil,
		drop = nil,
		connected = 0,
		on = true,
		onClock = nil,
		stages = {},
		adapters = {
			enabled = function()
				return f.on
			end,
			spawn = function(look, at, yaw, playing)
				local b: Body = {
					look = look,
					at = at,
					yaw = yaw,
					removed = false,
					moves = {},
					played = {},
					spoke = {},
					playing = playing,
					roles = 0,
				}
				table.insert(f.bodies, b)
				return b
			end,
			remove = function(b)
				b.removed = true
			end,
			walkPath = function(b, points, done)
				table.insert(f.walks, { body = b, points = points, done = done })
				b.at = points[#points]
				table.insert(b.moves, b.at)
			end,
			place = function(b, at, yaw)
				b.at, b.yaw = at, yaw
				table.insert(b.moves, at)
			end,
			face = function(b, yaw)
				b.yaw = yaw
			end,
			play = function(b, move, speak)
				table.insert(b.played, move)
				table.insert(b.spoke, speak)
			end,
			role = function(b, playing)
				b.playing = playing
				b.roles += 1
			end,
			stage = function(set, stand)
				table.insert(f.stages, { set = set, stand = stand })
			end,
			trackChanged = function(cb)
				f.track = cb
				f.connected += 1
				return function()
					f.track = nil
					f.connected -= 1
				end
			end,
			onDrop = function(cb)
				f.drop = cb
				f.connected += 1
				return function()
					f.drop = nil
					f.connected -= 1
				end
			end,
			warn = function(m)
				table.insert(f.warnings, m)
			end,
		},
	}
	return f
end

local function opts(f: Fake, id: string, track: VenueDjs.TrackId?): VenueDjs.Opts<string, Body>
	return {
		id = id,
		sets = sets,
		centre = CENTRE,
		djs = djs(ROTATION.Set, ROTATION.Track),
		lists = LISTS,
		dropMove = DROP,
		track = track,
		keyed = KeyedRandom,
		rotation = ROTATION,
		adapters = f.adapters,
	}
end

-- opts with the run's least and most tracks
local function runOpts(f: Fake, id: string, run: { number }): VenueDjs.Opts<string, Body>
	local o = opts(f, id)
	local d = table.clone(o.djs)
	d.Run = run
	o.djs = d
	return o
end

local function fire(f: Fake, track: VenueDjs.TrackId)
	local cb = f.track
	assert(cb ~= nil, "trackChanged connected")
	cb(track)
end

local function finishAll(f: Fake)
	for _, w in f.walks do
		w.done()
	end
end

local function setAt(play: number, id: string): number
	local run = assert(DjRotation.runAt(play, #sets, id, KeyedRandom, RUN))
	return run.set
end

-- the bodies playing now
local function playingOf(f: Fake): { number }
	local out = {}
	for i, b in f.bodies do
		if b.playing then
			table.insert(out, i)
		end
	end
	return out
end

test("start: the DJs on stage at the first set's stands in order, facing its way, stand 1 playing", function()
	local f = fake()
	local r = assert(VenueDjs.new(opts(f, "stadium")), "a runner")
	local set = sets[setAt(1, "stadium")]
	eq(#f.bodies, ON_STAGE, "a body for each DJ on stage")
	eq(f.bodies[1].look, "head", "the headliner first")
	for i, b in f.bodies do
		near(b.at, set.Stands[i], "DJ " .. i .. " on stand " .. i)
		eq(b.yaw, set.Facing, "DJ " .. i .. " faces its set's way")
		eq(b.playing, i == 1, "DJ " .. i .. " playing")
		if i > 1 then
			eq(b.look, hypeLooks[i - 1], "the hype DJs in the cast's order")
		end
	end
	local s = r.state()
	eq(s.play, 1, "the first play")
	eq(s.set, 1, "the main set")
	eq(s.playing, 1, "stand 1 plays")
	eq(f.connected, 2, "two signals connected")
	eq(#f.warnings, 0, "no warnings")
end)

test("on stage: more than the stands warns and puts that many on; more than the cast warns too", function()
	local f = fake()
	local o = opts(f, "stadium")
	local d = table.clone(o.djs)
	d.OnStage = 6
	o.djs = d
	assert(VenueDjs.new(o), "a runner")
	eq(#f.bodies, STANDS, "a body for each stand")
	eq(#f.warnings, 1, "FEW_STANDS")
	ok(string.find(f.warnings[1], VenueDjs.REASON.FEW_STANDS, 1, true) ~= nil, "its reason")
	local g = fake()
	local p = opts(g, "stadium")
	local e = table.clone(p.djs)
	e.OnStage = 2 + HYPE
	p.djs = e
	assert(VenueDjs.new(p), "a runner")
	eq(#g.warnings, 2, "STAGE_OVER_CAST and FEW_STANDS")
end)

test("tracks: the role passes back to back; at a run's end all walk to the same stands at the other set", function()
	local f = fake()
	local r = assert(VenueDjs.new(opts(f, "stadium")), "a runner")
	fire(f, "track1") -- names the track playing
	local walks = 0
	for t = 2, TRACKS do
		local before = r.state().set
		fire(f, "track" .. t)
		local s = r.state()
		eq(s.play, t, "a play per change")
		eq(s.set, setAt(t, "stadium"), "the run's set")
		eq(s.playing, (t - 1) % ON_STAGE + 1, "the stand passes")
		local playing = playingOf(f)
		eq(#playing, 1, "one DJ playing")
		eq(playing[1], s.playing, "the DJ at the stand playing")
		if s.set ~= before then
			eq(#f.walks, walks + ON_STAGE, "every DJ walks")
			for k = walks + 1, walks + ON_STAGE do
				local w = f.walks[k]
				local stand = table.find(f.bodies, w.body)
				assert(stand ~= nil, "a body")
				near(w.points[1], sets[before].Stands[stand], "from its stand")
				near(w.points[#w.points], sets[s.set].Stands[stand], "to the same stand at the new set")
				local south = RADIUS * math.sin(STANDS * STAND_GAP / RADIUS) -- past every stand's own reach south
				for _, p in w.points do
					ok(p.y - CENTRE.y >= -south, "round the north side")
				end
				local mid = w.points[math.floor(#w.points / 2) + 1]
				ok(mid.y - CENTRE.y > RADIUS / 2, "through the north")
				w.done()
				eq(w.body.yaw, sets[s.set].Facing, "facing the new set's way")
			end
			walks += ON_STAGE
		else
			eq(#f.walks, walks, "no walk inside a run")
		end
	end
	ok(walks > 0, "the group walked")
end)

test("stage: given before the spawns, then at each change that moves it, the set as its plan number", function()
	local f = fake()
	local o = opts(f, "stadium")
	-- plan numbers that are not the sets' order, so the index can't stand in for them
	local numbered: { DjSet } = {}
	for n, set in sets do
		local c = table.clone(set)
		c.Set = 10 * n
		table.insert(numbered, c)
	end
	o.sets = numbered
	local r = assert(VenueDjs.new(o), "a runner")
	eq(#f.stages, 1, "one stage at the start")
	eq(f.stages[1].set, numbered[r.state().set].Set, "the start's set, its plan number")
	eq(f.stages[1].stand, r.state().playing, "the start's stand playing")
	fire(f, "track1") -- names the track playing
	eq(#f.stages, 1, "the first signal moves nothing")
	local walked = false
	for t = 2, TRACKS do
		local before, given = r.state(), #f.stages
		local walks = #f.walks
		fire(f, "track" .. t)
		local s = r.state()
		local moved = s.set ~= before.set or s.playing ~= before.playing
		eq(#f.stages, given + (if moved then 1 else 0), "a stage given exactly when it moved")
		local last = f.stages[#f.stages]
		eq(last.set, numbered[s.set].Set, "the set the stage stands at")
		eq(last.stand, s.playing, "the stand playing")
		if s.set ~= before.set then
			walked = true
			ok(#f.walks > walks, "a set's change is given as the walk starts")
			finishAll(f)
		end
	end
	ok(walked, "the group walked")
	eq(#f.warnings, 0, "no warnings")
end)

test("stage: one DJ on stage inside a run moves nothing, so no stage is given after the start's", function()
	local f = fake()
	local o = runOpts(f, "stadium", { 4, 4 })
	local d = table.clone(o.djs)
	d.OnStage = 1
	o.djs = d
	assert(VenueDjs.new(o), "a runner")
	fire(f, "track1")
	fire(f, "track2")
	fire(f, "track3")
	eq(#f.stages, 1, "one stand, one set for the run: only the start's stage")
end)

test("drops: every DJ on its stand but the one playing and those walking plays the drop move", function()
	local f = fake()
	assert(VenueDjs.new(runOpts(f, "stadium", { 2, 2 })), "a runner")
	local drop = assert(f.drop, "onDrop connected")
	drop()
	eq(#f.bodies[1].played, 0, "the DJ playing keeps mixing")
	for i = 2, ON_STAGE do
		eq(f.bodies[i].played[1], DROP, "DJ " .. i .. " plays the drop move")
	end
	fire(f, "a1")
	fire(f, "a2")
	drop()
	eq(#f.bodies[2].played, 1, "the DJ playing now keeps mixing")
	eq(#f.bodies[1].played, 1, "and the one before has handed over")
	fire(f, "a3") -- the run of two ends: the group walks
	drop()
	for i = 1, ON_STAGE do
		eq(#f.bodies[i].played, if i == 2 then 1 else (if i == 1 then 1 else 2), "no drop on a walk: DJ " .. i)
	end
	finishAll(f)
	drop()
	eq(#f.bodies[3].played, 2, "the DJ playing after the walk keeps mixing")
	eq(#f.bodies[4].played, 3, "a DJ arrived plays it again")
end)

test("restart at play k matches the chained result", function()
	for k = 2, TRACKS do
		local live = fake()
		local r = assert(VenueDjs.new(opts(live, "stadium")), "a runner")
		fire(live, 1)
		for t = 2, k do
			fire(live, t)
			finishAll(live)
		end
		local again = fake()
		local r2 = assert(VenueDjs.new(opts(again, "stadium", k)), "a restarted runner")
		eq(r2.state().set, r.state().set, "play " .. k .. "'s set")
		eq(r2.state().playing, r.state().playing, "play " .. k .. "'s stand playing")
		for i = 1, ON_STAGE do
			near(again.bodies[i].at, live.bodies[i].at, "play " .. k .. " DJ " .. i .. " spawned where it stands")
			eq(again.bodies[i].playing, live.bodies[i].playing, "play " .. k .. " DJ " .. i .. "'s role")
		end
	end
end)

test(
	"key track ids: a key's index is its place in the lists, the start play; changes count whatever the key",
	function()
		eq(VenueDjs.trackIndex(LISTS, "a1"), 1, "the first key")
		eq(VenueDjs.trackIndex(LISTS, "b2"), 5, "the hard set follows the club set")
		eq(VenueDjs.trackIndex(LISTS, "zz"), nil, "an unknown key")
		local f = fake()
		local r = assert(VenueDjs.new(opts(f, "stadium", "b1")), "a runner")
		eq(r.state().play, 4, "b1 is play 4")
		fire(f, "b1")
		eq(r.state().play, 4, "the same track again does nothing")
		fire(f, "zz")
		eq(r.state().play, 5, "a key the lists don't hold is a change")
		eq(#f.warnings, 0, "no warning")
		local g = fake()
		local r2 = assert(VenueDjs.new(opts(g, "stadium", 2.5)), "a runner")
		eq(r2.state().play, 1, "an index that is not whole starts on the first")
		eq(#g.warnings, 1, "warned")
	end
)

test("a fast double set change finishes the first walk and starts the second from its target", function()
	local f = fake()
	local r = assert(VenueDjs.new(runOpts(f, "stadium", { 1, 1 })), "a runner")
	local head = f.bodies[1]
	fire(f, 1)
	fire(f, 2)
	eq(r.state().set, 2, "a run of one: the second set")
	fire(f, 3)
	eq(r.state().set, 1, "and back")
	eq(#f.walks, 2 * ON_STAGE, "two walks each")
	near(head.moves[2], sets[2].Stands[1], "the first walk finished on its target")
	near(f.walks[ON_STAGE + 1].points[1], sets[2].Stands[1], "the second starts from the first's target")
	local yaw = head.yaw
	f.walks[1].done()
	eq(head.yaw, yaw, "the first walk's late done is ignored")
	f.walks[ON_STAGE + 1].done()
	eq(head.yaw, sets[1].Facing, "faces the second target's way")
end)

test("two runners share nothing", function()
	local fa, fb = fake(), fake()
	local ra = assert(VenueDjs.new(opts(fa, "stadium")), "a")
	local rb = assert(VenueDjs.new(opts(fb, "arena")), "b")
	local differ = false
	for t = 2, TRACKS do
		local walks = #fb.walks
		fire(fa, t)
		finishAll(fa)
		eq(#fb.walks, walks, "a's track change moves nothing of b's")
		fire(fb, t)
		finishAll(fb)
		differ = differ or ra.state().set ~= rb.state().set
	end
	ok(differ, "the seeds differ, so the runs do")
	assert(fa.drop, "a's drop")()
	eq(#fb.bodies[2].played, 0, "a's drop plays nothing of b's")
	ra.stop()
	eq(fb.connected, 2, "stopping a leaves b connected")
	eq(fb.bodies[1].removed, false, "and b's bodies")
end)

test("stop removes the bodies, disconnects, ignores a late done, and is idempotent", function()
	local f = fake()
	local r = assert(VenueDjs.new(runOpts(f, "stadium", { 1, 1 })), "a runner")
	fire(f, 1)
	fire(f, 2)
	local yaw = f.bodies[1].yaw
	r.stop()
	r.stop()
	eq(f.connected, 0, "both signals disconnected")
	for i, b in f.bodies do
		eq(b.removed, true, "body " .. i .. " removed")
	end
	f.walks[1].done()
	eq(f.bodies[1].yaw, yaw, "a done after stop does nothing")
end)

test("enabled off: nothing spawned or connected at new; events ignored while off", function()
	local off = fake()
	off.on = false
	local r = assert(VenueDjs.new(opts(off, "stadium")), "an idle runner")
	eq(#off.bodies, 0, "no bodies")
	eq(off.connected, 0, "no signals")
	r.stop()
	local f = fake()
	local live = assert(VenueDjs.new(runOpts(f, "stadium", { 1, 1 })), "a runner")
	fire(f, 1)
	f.on = false
	fire(f, 2)
	assert(f.drop, "onDrop connected")()
	eq(#f.walks, 0, "no walk while off")
	eq(live.state().play, 1, "no play while off")
	eq(#f.bodies[2].played, 0, "no drop move while off")
end)

test("rejects: the handover kind, an unknown kind, a cadence other than track, no stands, a bad run", function()
	local f = fake()
	local o = opts(f, "eclipse")
	o.djs = djs(ROTATION.Handover, ROTATION.Track)
	local r, why = VenueDjs.new(o)
	eq(r, nil, "handover: no runner")
	eq(why, VenueDjs.REASON.HANDOVER_KIND, "handover's reason")
	o.djs = djs("other", ROTATION.Track)
	_, why = VenueDjs.new(o)
	eq(why, VenueDjs.REASON.UNKNOWN_KIND, "unknown kind")
	o.djs = djs(ROTATION.Set, "phrase")
	_, why = VenueDjs.new(o)
	eq(why, VenueDjs.REASON.UNKNOWN_EVERY, "unknown cadence")
	o.djs = djs(ROTATION.Set, ROTATION.Track)
	o.sets = {}
	_, why = VenueDjs.new(o)
	eq(why, VenueDjs.REASON.NO_STANDS, "no sets")
	o.sets = { { Id = "bare", Set = 1, Facing = 0, Stands = {} } }
	_, why = VenueDjs.new(o)
	eq(why, VenueDjs.REASON.NO_STANDS, "a set with no stands")
	local bad = runOpts(f, "stadium", { 3, 2 })
	r, why = VenueDjs.new(bad)
	eq(r, nil, "a bad run: no runner")
	eq(why, DjRotation.REASON.BAD_RUN, "DjRotation's reason")
	eq(#f.bodies, 0, "nothing spawned on a reject")
end)

-- a straight way from a green room to the deck's centre, for the swaps
local function swapOpts(f: Fake, track: VenueDjs.TrackId?, run: { number }?): any
	local o: any = if run ~= nil then runOpts(f, "stadium", run) else opts(f, "stadium")
	o.track = track
	local spots = {}
	for i = 1, HYPE + 1 - ON_STAGE do
		table.insert(spots, { at = { x = -100 - i, y = 0, z = 0 }, yaw = 0 })
	end
	f.onClock = nil
	o.swap = {
		route = {
			spots = spots,
			inside = { x = -95, y = 0, z = 0 },
			gate = { hinge = { x = -90, y = 0, z = 0 }, width = 8, at = { x = -90, y = 0, z = 0 }, openYaw = 90 },
			body = { { x = -80, y = 0, z = 0 }, { x = CENTRE.x, y = CENTRE.y, z = HEIGHT } },
		},
		doorTime = 0,
		clock = function(callback: (number?, number) -> ()): () -> ()
			f.onClock = callback
			return function()
				f.onClock = nil
			end
		end,
		adapters = {
			speedOf = function(): number
				return 8
			end,
			walk = function(b: Body, points: { Point }, _: number, upto: number, _: number, done: () -> ())
				b.at = points[upto]
				done()
			end,
			delay = function(_: number, fn: () -> ())
				fn()
			end,
			settle = function() end,
			pickAct = function() end,
			holdDoor = function() end,
			releaseDoor = function() end,
			warn = function(message: string)
				table.insert(f.warnings, message)
			end,
		},
	}
	return o
end

test("swaps: the whole cast spawns, the DJs waiting off the stands, and a restart at a play finds the same", function()
	local f = fake()
	local r = assert(VenueDjs.new(swapOpts(f, nil)), "a runner")
	eq(#f.bodies, 1 + HYPE, "the whole cast")
	ok(f.bodies[6].at.x < -100, "a waiter in the green room")
	eq(f.bodies[6].playing, false, "a waiter is not playing")
	eq(r.onStand(2), true, "the first hype DJ at a stand")
	eq(r.onStand(5), false, "the fourth waits")
	r.stop()
	local g = fake()
	local again = assert(VenueDjs.new(swapOpts(g, 4)), "a runner")
	eq(again.onStand(2), false, "at play 4 the first hype DJ waits")
	eq(again.onStand(5), true, "and the fourth is on")
	again.stop()
	eq(#f.warnings + #g.warnings, 0, "no warnings")
end)

test("swaps: a change swaps the DJs, the first signal only names the track, and the role follows the stand", function()
	local f = fake()
	local r = assert(VenueDjs.new(swapOpts(f, nil, { 4, 4 })), "a runner")
	local track = assert(f.track, "track signal")
	track("a2")
	eq(r.onStand(2), true, "the first signal swaps no one")
	track("b1")
	eq(r.onStand(2), false, "the one on longest went")
	eq(r.onStand(5), true, "the one off longest came, to its slot's stand")
	eq(r.state().playing, 2, "stand 2 plays")
	eq(f.bodies[5].playing, true, "the DJ come to stand 2 plays")
	eq(f.bodies[1].playing, false, "the headliner handed over")
	assert(f.drop, "drop signal")()
	eq(#f.bodies[2].played, 0, "the DJ gone plays no drop")
	eq(#f.bodies[5].played, 0, "the DJ playing mixes")
	eq(#f.bodies[1].played, 1, "the headliner dances")
	r.stop()
	eq(f.onClock, nil, "the clock is disconnected")
end)

test(
	"swaps: at a set change the DJ coming goes to the new set, the group walks, the DJ going leaves the old",
	function()
		local f = fake()
		local r = assert(VenueDjs.new(swapOpts(f, nil, { 1, 1 })), "a runner")
		local track = assert(f.track, "track signal")
		track("a1")
		track("a2")
		eq(r.state().set, 2, "the second set")
		near(f.bodies[5].at, sets[2].Stands[2], "the DJ coming stands at the new set's stand 2")
		ok(f.bodies[2].at.x < -100, "the DJ going is in the green room")
		eq(#f.walks, ON_STAGE - 1, "the others walk")
		for _, w in f.walks do
			local cast = table.find(f.bodies, w.body)
			assert(cast ~= nil and cast ~= 2 and cast ~= 5, "a DJ staying walks")
			local stand = if cast == 1 then 1 else (assert(table.find({ 3, 4 }, cast)) + 2)
			near(w.points[#w.points], sets[2].Stands[stand], "DJ " .. cast .. " to its stand at the new set")
		end
		finishAll(f)
		track("a3")
		eq(r.state().set, 1, "back to the first")
		ok(f.bodies[3].at.x < -100, "the next DJ going left from the second set")
		eq(#f.warnings, 0, "no warnings")
		r.stop()
	end
)

test("swaps: a route that can't make its paths warns and the DJs stay", function()
	local f = fake()
	local o = swapOpts(f, nil)
	local d = table.clone(o.djs)
	d.Lane = -2 * RADIUS -- the lane's radius below zero
	o.djs = d
	assert(VenueDjs.new(o), "a runner")
	eq(#f.bodies, ON_STAGE, "only those on stage")
	ok(#f.warnings >= 1, "warned")
	ok(string.find(f.warnings[1], VenueDjs.REASON.NO_SWAPS, 1, true) ~= nil, "named: " .. f.warnings[1])
end)

-- the hold's spot: the player's stand, room made at stands 2 and 3, the tests' own step back
local BACK = 1.5
local Phase = DjHold.Phase
local SPOT: VenueDjs.HoldSpot = { stand = 2, room = { 2, 3 }, back = BACK }

-- stand at set stepped back BACK against its Facing
local function backOf(set: DjSet, stand: number): Point
	local p = set.Stands[stand]
	return { x = p.x - BACK * math.cos(set.Facing), y = p.y - BACK * math.sin(set.Facing), z = p.z }
end

-- every drop move's speak so far, over every body
local function spoken(f: Fake): { boolean }
	local out = {}
	for _, b in f.bodies do
		for _, said in b.spoke do
			table.insert(out, said)
		end
	end
	return out
end

test(
	"hold: from the other set the group walks to the main set, stands 2 and 3 stepped back; Held on arrival",
	function()
		local f = fake()
		local r = assert(VenueDjs.new(runOpts(f, "stadium", { 4, 4 })), "a runner")
		for t = 1, 5 do
			fire(f, "t" .. t)
		end
		finishAll(f)
		eq(r.state().set, 2, "play 5 is at the other set")
		local walks = #f.walks
		r.hold(true, SPOT)
		eq(r.holding(), Phase.Holding, "on its way")
		eq(#f.walks, walks + ON_STAGE, "every DJ walks")
		eq(r.state().set, 1, "the stage stands at the main set")
		for k = walks + 1, walks + ON_STAGE do
			local w = f.walks[k]
			local stand = assert(table.find(f.bodies, w.body), "a body")
			local target = if stand == 2 or stand == 3 then backOf(sets[1], stand) else sets[1].Stands[stand]
			near(w.points[#w.points], target, "DJ " .. stand .. " to its place at the main set")
			w.done()
			eq(w.body.yaw, sets[1].Facing, "facing the main set's way")
		end
		eq(r.holding(), Phase.Held, "Held once no walk is under way")
		local last = f.stages[#f.stages]
		eq(last.set, sets[1].Set, "DjSet: the main set")
		eq(last.stand, SPOT.stand, "DjStand: the player's")
		eq(#f.warnings, 0, "no warnings")
	end
)

test("hold at the main set: stands 2 and 3 step back, the others stay; hold(false) steps them back on", function()
	local f = fake()
	local r = assert(VenueDjs.new(runOpts(f, "stadium", { 4, 4 })), "a runner")
	fire(f, "t1")
	r.hold(true, SPOT)
	eq(#f.walks, 2, "two DJs step back")
	near(f.bodies[2].at, backOf(sets[1], 2), "stand 2's DJ stepped back")
	near(f.bodies[3].at, backOf(sets[1], 3), "stand 3's DJ stepped back")
	near(f.bodies[1].at, sets[1].Stands[1], "stand 1's stays")
	near(f.bodies[4].at, sets[1].Stands[4], "stand 4's stays")
	local dx, dy = f.bodies[2].at.x - sets[1].Stands[2].x, f.bodies[2].at.y - sets[1].Stands[2].y
	ok(math.abs(math.sqrt(dx * dx + dy * dy) - BACK) < EPS, "by the distance passed")
	finishAll(f)
	eq(r.holding(), Phase.Held, "held")
	r.hold(false)
	eq(r.holding(), Phase.Resuming, "resuming")
	eq(#f.walks, 4, "the two step back on")
	near(f.bodies[2].at, sets[1].Stands[2], "stand 2's DJ on its stand")
	near(f.bodies[3].at, sets[1].Stands[3], "stand 3's DJ on its stand")
	local last = f.stages[#f.stages]
	eq(last.stand, r.state().playing, "the stage's stand playing again")
end)

test("hold: the counter holds across track changes, no line while held, lines after, the resume walks", function()
	local f = fake()
	local r = assert(VenueDjs.new(runOpts(f, "stadium", { 4, 4 })), "a runner")
	for t = 1, 5 do
		fire(f, "t" .. t)
	end
	finishAll(f)
	local held = r.state()
	r.hold(true, SPOT)
	finishAll(f)
	local stages = #f.stages
	for t = 1, 6 do
		fire(f, "deck" .. t)
	end
	eq(r.state().play, held.play, "the play counter held")
	eq(r.state().playing, held.playing, "the stand playing held")
	eq(r.state().set, 1, "the group stays at the main set")
	eq(#f.stages, stages, "no stage given while held")
	local drop = assert(f.drop, "onDrop connected")
	drop()
	local said = spoken(f)
	ok(#said > 0, "the DJs still dance the drop")
	for _, s in said do
		eq(s, false, "no line while held")
	end
	r.hold(false)
	finishAll(f)
	drop()
	said = spoken(f)
	eq(said[#said], true, "lines after")
	local walks = #f.walks
	fire(f, "house")
	eq(r.state().play, held.play + 1, "the next play from the held counter")
	eq(r.state().set, setAt(held.play + 1, "stadium"), "at its run's set")
	eq(r.holding(), Phase.Free, "free again")
	eq(#f.walks, walks + ON_STAGE, "the group walks there")
	eq(#f.warnings, 0, "no warnings")
end)

test("hold with swaps: no swap while held, the clock held too", function()
	local f = fake()
	local r = assert(VenueDjs.new(swapOpts(f, nil, { 4, 4 })), "a runner")
	local track = assert(f.track, "track signal")
	track("a1")
	r.hold(true, SPOT)
	finishAll(f)
	track("deck1")
	track("deck2")
	eq(r.onStand(2), true, "the first hype DJ still on")
	eq(r.onStand(5), false, "the one waiting still waits")
	assert(f.onClock, "the clock")(0, 0)
	eq(r.onStand(5), false, "the clock sends no one while held")
	r.hold(false)
	finishAll(f)
	track("b1")
	eq(r.onStand(2), false, "the swap on the next play")
	eq(r.onStand(5), true, "the one off longest came")
	r.stop()
end)

test(
	"hold with no spot warns, makes no room and stages the stand playing; an idle runner's hold does nothing",
	function()
		local f = fake()
		local r = assert(VenueDjs.new(runOpts(f, "stadium", { 4, 4 })), "a runner")
		fire(f, "t1")
		r.hold(true, nil)
		eq(#f.walks, 0, "no room made")
		eq(#f.warnings, 1, "warned")
		ok(string.find(f.warnings[1], VenueDjs.REASON.NO_HOLD_SPOT, 1, true) ~= nil, "its reason")
		eq(f.stages[#f.stages].stand, r.state().playing, "the stand playing staged")
		local off = fake()
		off.on = false
		local idle = assert(VenueDjs.new(opts(off, "stadium")), "an idle runner")
		idle.hold(true, SPOT)
		eq(idle.holding(), Phase.Free, "idle stays free")
	end
)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " VenueDjs test(s) failed: " .. table.concat(failed, "; "))
end
