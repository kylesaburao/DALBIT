--!strict
-- Offline tests for CoordVenueHeads (brief 85 item 5, studio/club/client/CoordVenueHeads.luau): the pattern slot's head
-- looks and moves on the real heads, ECLIPSE's manifest (EclipseManifest on the real Plan and Kit) and the stadium's
-- (SeoulManifest on SeoulShowPlan), each under its venue's source head limits (VenueHeadLimits), with
-- Kit.ShowCoord.Heads, on a steady beat map at the venue's fastest tempo (the pattern READMEs' head-move tables).
-- What each test catches:
--   - a held look's aim that misses its target: each head's intent (the stadium's) or its beam's floor point (ECLIPSE's
--     bus target, RaveShow.ontoFloor's projection as RaveShow.fill makes it) off the look's floor target, a head left on
--     the session's aim, or an aim outside the head's limits;
--   - the slot taking the heads lit (its first frame isn't dark: the session's pose is unknown), or staying dark after
--     the cut's landing; a handover between looks no planned move joins made lit, not timed by MovePlan's Dark decision
--     on the two poses, or not landing on the new look's aim lit; a planned lit move cut dark;
--   - a move that doesn't land on its bar line: the aim off the from look before the decision's start beat, or off the
--     to look at the landing beat, or a decision other than MovePlan's on the same ends, limits, window and tempo;
--   - a dark move dark outside its window (or lit inside it), in the intent's intensity and the bus level alike, and a
--     lit sweep shown dark;
--   - the stadium's RINGS <-> SPIRAL not on KICK WAVE's two-beat window (brief 85 item 17), and its move not landing on
--     the line at the source caps with the tilt through straight down (the min() coord_heads takes, item 16);
--   - a lit move downgraded to dark without one warning;
--   - a change planned again each frame (the cache lost on CoordVenue's first, empty step), and a move past the beat
--     map's end dropping to the session's aims instead of holding its current look;
--   - anything changed with no looks, no layer, no heads plan or no beat map.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_venue_heads.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit from them. It prints one line per test and ends with the totals; it exits with an error when a test fails.
local Aim = require("../../client/Show/Aim")
local BeatMap = require("../../client/Show/BeatMap")
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordResolve = require("../../client/Show/Coord/CoordResolve")
local CoordTypes = require("../../client/Show/Coord/CoordTypes")
local CoordVenueHeads = require("../../client/CoordVenueHeads")
local EclipseManifest = require("../../client/EclipseManifest")
local EclipseShowNames = require("../../client/EclipseShowNames")
local HeadLooks = require("../../client/Show/Coord/HeadLooks")
local KickWave = require("../../client/Show/Coord/Patterns/KickWave")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local MovePlan = require("../../client/Show/Coord/MovePlan")
local PatternValues = require("../../client/Show/Coord/Patterns/PatternValues")
local PatternSlot = require("../../client/Show/Coord/PatternSlot")
local RaveShow = require("../../client/RaveShow")
local SeoulManifest = require("../../client/SeoulManifest")
local SeoulShowPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local ShowTypes = require("../../client/Show/ShowTypes")
local VenueHeadLimits = require("../../client/VenueHeadLimits")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

type Vec3 = ShowTypes.Vec3
type Fixture = ShowTypes.Fixture
type FixtureIntent = ShowTypes.FixtureIntent
type Limits = ShowTypes.Limits
type RestPose = ShowTypes.RestPose
type Looks = { [CoordNames.HeadLookName]: CoordTypes.HeadLook }
type LayerOut = CoordResolve.LayerOut

local LOOK = CoordNames.HeadLook
local MOVE = CoordNames.Move
local HEADS: HeadLooks.Values = Kit.ShowCoord.Heads
local ECLIPSE: string = Kit.ShowVenues.eclipse.Id
local STADIUM: string = Kit.ShowVenues.hanmadang.Id
local PYLON_GROUP = SeoulShowPlan.Production.Names.Group.Pylon
-- each venue's fastest tempo, the pattern READMEs' head-move tables (docs/detail-notes/85-coordinated-firing)
local FASTEST_BPM = { [ECLIPSE] = 151, [STADIUM] = 194 }
local SECONDS_PER_MINUTE = 60
-- a client's frames a second, for a handover a frame apart
local FRAME_RATE = 60
-- the beat map's length in beats, and the landing beat of the moves tested (a bar line well inside it)
local MAP_BEATS = 128
local LAND_BEAT = 64
-- the samples a move is checked at: an eighth of a beat
local SAMPLE = 1 / 8
-- the agreement of two computed floor points or angles: float rounding, far under anything a player sees
local EPS = 1e-6
-- the session's own intent fields, which nothing may change with no pattern
local SESSION_SPEED, SESSION_LEVEL = 0.25, 0.75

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

local function ignore(_: string, _detail: string?) end

local function manifestOf(id: string, manifest: ShowTypes.Manifest): ShowTypes.Manifest
	local limits = VenueHeadLimits.of(Kit.ShowVenues[id], ignore)
	return VenueHeadLimits.manifest(manifest, limits, ignore)
end

local eclipse = manifestOf(ECLIPSE, EclipseManifest.build(Plan, Kit))
local stadium = manifestOf(STADIUM, SeoulManifest.build(SeoulShowPlan, Kit))

-- ECLIPSE's anchors as coord_heads takes them: the pit floor's middle and its edge nearest the DJ
local function eclipseAnchors(): CoordTypes.Anchors
	for _, z in eclipse.zones do
		if z.id == EclipseShowNames.Zone.Pit then
			local c = z.center
			return {
				centre = c,
				dj = { x = c.x + z.halfExtents.x, y = c.y, z = c.z },
				mirrorNormal = { x = 0, y = 0, z = 1 },
			}
		end
	end
	error("coord_venue_heads: ECLIPSE's manifest has no pit")
end

-- the stadium's: the stage centre on the floor
local function stadiumAnchors(): CoordTypes.Anchors
	local root = SeoulShowPlan.Root
	local c = { x = root.x, y = root.z, z = -root.y }
	return { centre = c, dj = c, mirrorNormal = { x = 0, y = 0, z = 1 } }
end

-- the heads as HeadSites, as coord_heads builds them: a stadium ring head's ring its whole-stud radius from the stage
local function sites(m: ShowTypes.Manifest, a: CoordTypes.Anchors, isStadium: boolean): { CoordTypes.HeadSite }
	local out: { CoordTypes.HeadSite } = {}
	for _, f in m.fixtures do
		local pylon = isStadium and table.find(f.tags, PYLON_GROUP) ~= nil
		local r = math.sqrt((f.position.x - a.centre.x) ^ 2 + (f.position.z - a.centre.z) ^ 2)
		table.insert(out, {
			id = f.id,
			pivot = f.position,
			ring = if isStadium and not pylon then math.round(r) else nil,
			pylon = pylon,
		})
	end
	return out
end

local function looksOf(venue: string, s: { CoordTypes.HeadSite }, a: CoordTypes.Anchors): Looks
	local built = HeadLooks.build(venue, s, a, HEADS)
	if not built.ok then
		error("coord_venue_heads: " .. venue .. "'s looks didn't build: " .. built.reason)
	end
	return built.value
end

local E_ANCHORS, S_ANCHORS = eclipseAnchors(), stadiumAnchors()
local E_SITES, S_SITES = sites(eclipse, E_ANCHORS, false), sites(stadium, S_ANCHORS, true)
local E_LOOKS, S_LOOKS = looksOf(ECLIPSE, E_SITES, E_ANCHORS), looksOf(STADIUM, S_SITES, S_ANCHORS)

-- a steady beat map at bpm from beat 0
local function mapAt(bpm: number): BeatMap.BeatMap
	local times: { number } = {}
	for b = 0, MAP_BEATS do
		times[b + 1] = b * SECONDS_PER_MINUTE / bpm
	end
	local made = BeatMap.new(times, 0)
	if not made.ok then
		error("coord_venue_heads: the beat map didn't build")
	end
	return made.value
end

-- a Heads layer as CoordResolve gives it with a heads plan: its look, the next (nil: held), landing and window
local function layerOf(
	count: number,
	look: CoordNames.HeadLookName,
	nextLook: CoordNames.HeadLookName?,
	kind: CoordNames.MoveKind,
	window: number
): LayerOut
	local heads: CoordTypes.HeadPlan = {
		looks = if nextLook ~= nil then { look, nextLook } else { look },
		holdBars = 1,
		move = { kind = kind, window = { share = 0, beats = window } },
	}
	return {
		active = true,
		count = count,
		level = table.create(count, SESSION_LEVEL),
		colour = table.create(count, LaserNames.Colour.Hero),
		accentShare = table.create(count, 0),
		fire = table.create(count, false),
		fireBeat = table.create(count, 0),
		value = table.create(count, 0),
		looks = {},
		lookCount = 0,
		lookOf = table.create(count, 0),
		heads = heads,
		headLook = look,
		headNext = nextLook,
		headLandBeat = LAND_BEAT,
		headWindow = window,
	}
end

local function sessionIntent(f: Fixture): FixtureIntent
	return { fixtureId = f.id, pan = 0, tilt = 0, speed = SESSION_SPEED, intensity = SESSION_LEVEL, valid = true }
end

-- where a head's beam at (pan, tilt) meets the floor plane at y (RaveShow.ontoFloor's projection, RaveShow.fill's);
-- the throw is twice the head's distance to the target so the floor lies inside it
local function hit(f: Fixture, pan: number, tilt: number, target: Vec3): Vec3?
	local d = math.sqrt((target.x - f.position.x) ^ 2 + (target.y - f.position.y) ^ 2 + (target.z - f.position.z) ^ 2)
	local p = Aim.worldPointInto(f, pan, tilt, 2 * d, { x = 0, y = 0, z = 0 })
	return if RaveShow.ontoFloor(f.position, p, target.y) == nil then p else nil
end

local function onTarget(f: Fixture, pan: number, tilt: number, target: Vec3): boolean
	local p = hit(f, pan, tilt, target)
	return p ~= nil and math.abs(p.x - target.x) <= EPS and math.abs(p.z - target.z) <= EPS
end

local function inLimits(f: Fixture, pan: number, tilt: number): boolean
	local l = f.limits :: Limits
	return pan >= l.panMin - EPS and pan <= l.panMax + EPS and tilt >= l.tiltMin - EPS and tilt <= l.tiltMax + EPS
end

-- every head's aim on look's targets through apply (intents) and through the floor projection (the bus)
local function aimsOn(s: CoordVenueHeads.State, fixtures: { Fixture }, look: CoordTypes.HeadLook): boolean
	for n, f in fixtures do
		local intent = sessionIntent(f)
		CoordVenueHeads.apply(s, n, intent)
		local pan, tilt = intent.pan :: number, intent.tilt :: number
		if
			not (
				s.shown[n]
				and intent.speed == 1
				and inLimits(f, pan, tilt)
				and onTarget(f, pan, tilt, look.targets[n])
			)
		then
			return false
		end
	end
	return true
end

local function stateOf(fixtures: { Fixture }, looks: Looks, warn: ((string) -> ())?): CoordVenueHeads.State
	local s = CoordVenueHeads.new(fixtures, if warn ~= nil then warn else function(_: string) end)
	CoordVenueHeads.setLooks(s, looks)
	return s
end

-- held looks: every look in each venue ------------------------------------------------------------------------------

for _, venue in { { id = ECLIPSE, m = eclipse, looks = E_LOOKS }, { id = STADIUM, m = stadium, looks = S_LOOKS } } do
	local map = mapAt(FASTEST_BPM[venue.id])
	local ok, count = true, 0
	for name, look in venue.looks do
		local s = stateOf(venue.m.fixtures, venue.looks)
		local layer = layerOf(#venue.m.fixtures, name, nil, MOVE.Snap, 0)
		-- the slot takes the heads dark, on the look's aim, then shows it lit from the cut's landing
		CoordVenueHeads.step(s, layer, map, LAND_BEAT)
		local cut = s.cut
		ok = ok and s.active and s.dark and cut ~= nil and aimsOn(s, venue.m.fixtures, look)
		if cut ~= nil then
			CoordVenueHeads.step(s, layer, map, cut.landBeat)
			ok = ok and s.active and not s.dark and aimsOn(s, venue.m.fixtures, look)
		end
		count += 1
	end
	check(
		ok and count > 0,
		venue.id .. ": every held look's aim lands each head's beam on its target (the intent and the bus target alike)"
	)
end

-- a move: timed by MovePlan, from look before its start, on the to look at its landing, dark only through a dark move --

-- the decision MovePlan gives on the heads' ends from the from look's held poses
local function expected(
	fixtures: { Fixture },
	looks: Looks,
	from: string,
	to: string,
	kind: CoordNames.MoveKind,
	window: number,
	bpm: number
): CoordTypes.MoveDecision
	local a, b, limits = {}, {}, {}
	for n, f in fixtures do
		local held = HeadLooks.pose(looks[from], n, f, nil)
		local p, q = HeadLooks.ends(looks[from], looks[to], n, f, held)
		table.insert(a, p :: RestPose)
		table.insert(b, q :: RestPose)
		table.insert(limits, f.limits :: Limits)
	end
	return MovePlan.decide(a, b, limits, kind, window, LAND_BEAT, SECONDS_PER_MINUTE / bpm)
end

-- one change run beat by beat from a held from look to the held to look; whether it holds every rule, and its decision
local function runChange(
	fixtures: { Fixture },
	looks: Looks,
	from: CoordNames.HeadLookName,
	to: CoordNames.HeadLookName,
	kind: CoordNames.MoveKind,
	window: number,
	bpm: number,
	warn: ((string) -> ())?
): (boolean, CoordTypes.MoveDecision?)
	local map = mapAt(bpm)
	local s = stateOf(fixtures, looks, warn)
	local count = #fixtures
	-- the from look held first (the previous change), so each move starts from the pose shown
	CoordVenueHeads.step(s, layerOf(count, from, nil, MOVE.Snap, 0), map, 0)
	local moving = layerOf(count, from, to, kind, window)
	local want = expected(fixtures, looks, from, to, kind, window, bpm)
	local ok = true
	local first = LAND_BEAT - math.max(window, want.seconds * bpm / SECONDS_PER_MINUTE) - 1
	local beat = first
	local planned: typeof(s.change) = nil
	while beat < LAND_BEAT do
		-- CoordVenue steps with no layer first each frame: the planned change must survive it
		CoordVenueHeads.step(s, nil, nil, beat)
		CoordVenueHeads.step(s, moving, map, beat)
		planned = if planned == nil then s.change else planned
		ok = ok and s.change == planned
		local inWindow = beat >= want.startBeat and beat < LAND_BEAT
		local darkNow = want.kind == MOVE.Dark and inWindow
		ok = ok
			and s.dark == darkNow
			and CoordVenueHeads.level(s, SESSION_LEVEL) == (if darkNow then 0 else SESSION_LEVEL)
		local intent = sessionIntent(fixtures[1])
		CoordVenueHeads.apply(s, 1, intent)
		ok = ok and intent.intensity == (if darkNow then 0 else SESSION_LEVEL)
		if beat <= want.startBeat then
			ok = ok and aimsOn(s, fixtures, looks[from])
		end
		beat += SAMPLE
	end
	local c = s.change
	ok = ok
		and c ~= nil
		and c.decision.kind == want.kind
		and math.abs(c.decision.startBeat - want.startBeat) <= EPS
		and math.abs(c.decision.seconds - want.seconds) <= EPS
	-- the landing beat: on the to look, lit
	CoordVenueHeads.step(s, moving, map, LAND_BEAT)
	ok = ok and not s.dark and aimsOn(s, fixtures, looks[to])
	CoordVenueHeads.step(s, layerOf(count, to, nil, MOVE.Snap, 0), map, LAND_BEAT)
	ok = ok and not s.dark and aimsOn(s, fixtures, looks[to])
	return ok, want
end

do
	local ok, d = runChange(eclipse.fixtures, E_LOOKS, LOOK.Columns, LOOK.Crown, MOVE.Sweep, 1, FASTEST_BPM[ECLIPSE])
	print(
		string.format("  ECLIPSE COLUMNS -> CROWN in 1 beat: %s, %.3f s", tostring(d and d.kind), d and d.seconds or 0)
	)
	check(ok, "ECLIPSE's COLUMNS -> CROWN sweep: MovePlan's timing, from the first look to the second on the bar line")
	check(
		d ~= nil and d.kind == MOVE.Sweep,
		"ECLIPSE's one-beat COLUMNS -> CROWN fits lit at the source caps (no dark)"
	)
	local darkOk, dd = runChange(eclipse.fixtures, E_LOOKS, LOOK.Meet, LOOK.Columns, MOVE.Dark, 0, FASTEST_BPM[ECLIPSE])
	check(
		darkOk and dd ~= nil and dd.kind == MOVE.Dark and dd.seconds > 0,
		"a dark move is dark only from its start to its landing, the time it needs, and lands on the bar line"
	)
	-- a lit sweep with no window can't fit: it is made dark for the time it needs, warned once
	local warnings = 0
	local function count(_: string)
		warnings += 1
	end
	local downOk, down =
		runChange(eclipse.fixtures, E_LOOKS, LOOK.Columns, LOOK.Crown, MOVE.Sweep, 0, FASTEST_BPM[ECLIPSE], count)
	check(
		downOk and down ~= nil and down.kind == MOVE.Dark and warnings == 1,
		"a lit sweep that can't fit its window is dark only for the time it needs, warned once (item 16)"
	)
end

-- the stadium's RINGS <-> SPIRAL: KICK WAVE's two-beat window, the tilt through straight down -------------------------

do
	local pattern = KickWave.build(PatternValues.fromKit(Kit))
	local window: number? = nil
	for _, entry in pattern.entries do
		local venue = entry.venues[STADIUM]
		local stages: { CoordTypes.Stage } = if venue ~= nil then venue.stages else {}
		for _, stage in stages do
			for _, plan in stage.plans do
				local heads = plan.heads
				if
					heads ~= nil
					and table.find(heads.looks, LOOK.Rings) ~= nil
					and table.find(heads.looks, LOOK.Spiral) ~= nil
				then
					window = PatternSlot.atBeats(heads.move.window, 0)
				end
			end
		end
	end
	check(window == 2, "KICK WAVE's stadium RINGS <-> SPIRAL takes its two-beat window (item 17)")
	-- the tilt past straight down the move needs, as coord_heads gives the source limits it (item 16)
	local deepest = HeadLooks.tiltPastDownNeeded(S_LOOKS[LOOK.Rings], S_LOOKS[LOOK.Spiral], S_SITES)
	local through: { Fixture } = {}
	for n, f in stadium.fixtures do
		local l = table.clone(f.limits :: Limits)
		l.tiltMin = math.min(l.tiltMin, -math.pi / 2 - deepest)
		local g = table.clone(f)
		g.limits = l
		through[n] = g
	end
	local warnings = 0
	local function count(_: string)
		warnings += 1
	end
	local ok, d =
		runChange(through, S_LOOKS, LOOK.Rings, LOOK.Spiral, MOVE.Sweep, window or 0, FASTEST_BPM[STADIUM], count)
	print(
		string.format(
			"  stadium RINGS -> SPIRAL in 2 beats at 1x: %s, %.3f s",
			tostring(d and d.kind),
			d and d.seconds or 0
		)
	)
	check(ok, "the stadium's RINGS -> SPIRAL: MovePlan's timing on its two-beat window, landing on the bar line")
	check(
		d ~= nil and (if d.kind == MOVE.Dark then warnings == 1 else warnings == 0),
		"a lit move downgraded to dark warns once (item 16), a lit one not at all"
	)
end

-- a handover: a held look changed to one no planned move joins goes dark for the move, then lit on the new look -------

do
	local f = eclipse.fixtures
	local bpm = FASTEST_BPM[ECLIPSE]
	local map = mapAt(bpm)
	local s = stateOf(f, E_LOOKS)
	local columns, crown = layerOf(#f, LOOK.Columns, nil, MOVE.Snap, 0), layerOf(#f, LOOK.Crown, nil, MOVE.Snap, 0)
	CoordVenueHeads.step(s, columns, map, 0)
	local taken = assert(s.cut, "the slot takes the heads dark").landBeat
	CoordVenueHeads.step(s, columns, map, taken)
	local held = not s.dark and s.cut == nil
	local beat = taken + 1
	CoordVenueHeads.step(s, columns, map, beat)
	-- the change comes one frame later (FRAME_RATE frames a second), far less time than the move needs at the caps
	beat += bpm / SECONDS_PER_MINUTE / FRAME_RATE
	CoordVenueHeads.step(s, crown, map, beat)
	local cut = s.cut
	local want = expected(f, E_LOOKS, LOOK.Columns, LOOK.Crown, MOVE.Dark, 0, bpm)
	local seconds = if cut ~= nil then (cut.landBeat - cut.startBeat) * SECONDS_PER_MINUTE / bpm else -1
	local ok = held and s.dark and cut ~= nil and cut.startBeat == beat and math.abs(seconds - want.seconds) < 1e-6
	if cut ~= nil then
		CoordVenueHeads.step(s, crown, map, (cut.startBeat + cut.landBeat) / 2)
		ok = ok and s.dark
		CoordVenueHeads.step(s, crown, map, cut.landBeat)
		ok = ok and not s.dark and aimsOn(s, f, E_LOOKS[LOOK.Crown])
	end
	check(ok, "a change between looks no planned move joins is dark for MovePlan's Dark time from its frame, then lit")
end

-- a move past the beat map's end holds the current look ---------------------------------------------------------------

do
	local f = eclipse.fixtures
	local s = stateOf(f, E_LOOKS)
	local beyond = layerOf(#f, LOOK.Columns, LOOK.Crown, MOVE.Sweep, 1)
	beyond.headLandBeat = MAP_BEATS + LAND_BEAT
	CoordVenueHeads.step(s, beyond, mapAt(FASTEST_BPM[ECLIPSE]), MAP_BEATS + LAND_BEAT - 1 / 2)
	check(
		s.active and not s.dark and aimsOn(s, f, E_LOOKS[LOOK.Columns]),
		"a move the beat map has no tempo for holds the current look"
	)
end

-- nothing changes with no looks, no layer, no heads plan or no beat map ----------------------------------------------

do
	local map = mapAt(FASTEST_BPM[ECLIPSE])
	local f = eclipse.fixtures
	local layer = layerOf(#f, LOOK.Columns, nil, MOVE.Snap, 0)
	local noPlan = layerOf(#f, LOOK.Columns, nil, MOVE.Snap, 0)
	noPlan.heads, noPlan.headLook = nil, nil
	local cases: { { s: CoordVenueHeads.State, layer: LayerOut?, map: BeatMap.BeatMap? } } = {
		{ s = CoordVenueHeads.new(f, ignore), layer = layer, map = map },
		{ s = stateOf(f, E_LOOKS), layer = nil, map = map },
		{ s = stateOf(f, E_LOOKS), layer = noPlan, map = map },
		{ s = stateOf(f, E_LOOKS), layer = layer, map = nil },
	}
	local ok = true
	for _, case in cases do
		CoordVenueHeads.step(case.s, case.layer, case.map, LAND_BEAT)
		local intent = sessionIntent(f[1])
		CoordVenueHeads.apply(case.s, 1, intent)
		ok = ok
			and not case.s.active
			and intent.pan == 0
			and intent.tilt == 0
			and intent.speed == SESSION_SPEED
			and intent.intensity == SESSION_LEVEL
			and CoordVenueHeads.level(case.s, SESSION_LEVEL) == SESSION_LEVEL
	end
	check(ok, "with no looks, no layer, no heads plan or no beat map the session's aims, speed and levels stand")
end

print(string.format("coord_venue_heads: %d passed, %d failed", passed, failed))
if failed > 0 then
	error(string.format("coord_venue_heads: %d failed", failed))
end
