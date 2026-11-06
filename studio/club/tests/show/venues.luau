--!strict
-- Offline tests for the venue contract's foundations (docs/detail-notes/show-control/venues.md): Kit.ShowVenues'
-- ECLIPSE entry (its id VenueNames.Default's, its Show and Rave the very tables Kit.ClubLife.Show and
-- Kit.ClubLife.Rave), every venue's zone and lists Kit.Sound keys and the manifest builder it names (ECLIPSE's
-- EclipseManifest over the house Plan, the stadium's SeoulManifest over the SeoulShowPlan its entry's Plan names) a
-- module whose manifest validates, dormant or not; RaveBuses (the default venue's bus the very table RaveBus and
-- ClubRave.bus are, any other venue's a bus of its own at the same defaults);
-- VenueRigs (a rig with no venue attribute is ECLIPSE's, an unknown or non-string one runs nothing and warns once, a
-- rig's session starts once and stops on removal, a venue with no Rave values runs no session: VenueRigs.idle; a
-- venue's plan, VenueRigs.plan: an entry naming a synthetic plan module builds its manifest over that module, ECLIPSE's
-- over the house Plan, and a name no module answers gives no plan and a reason naming the venue and the module);
-- BuildNames.Rig's venue attribute and rig tag spelled as VenueNames'; the stadium live (its Show ECLIPSE's own but its
-- laser rows and tuning, its Rave ECLIPSE's own table, its Room SeoulRoom, its crowd and DJ runners on, its manifest over SeoulShowPlan), its session as RaveRigVenue
-- starts it (SeoulManifest and SeoulRoom over SeoulShowPlan, its Show) compiling a hard-list track with no warning and,
-- in a forced Orbit, aiming and lighting heads and playing the room's lasers; and the two-venue proof: two synthetic venues
-- (their own manifests through Show/Manifest.validate, every scene Kit lists, one on a club-set Show/TrackData track
-- and one on a hard-set one) as two EclipseShow adapters stepped interleaved, each one's intents, bus writes, scenes
-- over its track and warnings exactly its own solo run's, and the two venues' scene sequences different. Run from the
-- repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/venues.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit behind those stubs and gives back studio/build/Plan.luau. It prints one line per test and ends with the totals;
-- it exits with an error when a test fails.
local VenueNames = require("../../client/VenueNames")
local VenueRigs = require("../../client/VenueRigs")
local RaveBuses = require("../../client/RaveBuses")
local RaveBus = require("../../client/RaveBus")
local ClubRave = require("../../client/ClubRave")
local EclipseShow = require("../../client/EclipseShow")
local EclipseManifest = require("../../client/EclipseManifest")
local SeoulManifest = require("../../client/SeoulManifest")
local SeoulShowPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local EclipseShowNames = require("../../client/EclipseShowNames")
local Manifest = require("../../client/Show/Manifest")
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local TrackData = require("../../client/Show/TrackData")
local BuildNames = require("../../../build/BuildNames")
local ClubWarn = require("../../client/ClubWarn")
local RaveShow = require("../../client/RaveShow")
local SeoulRoom = require("../../client/SeoulRoom")
local VenueShow = require("../../client/VenueShow")
local VenueStep = require("../../client/VenueStep")
local RoomShow = require("../../client/Show/RoomShow")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

type Mat3 = ShowTypes.Mat3
type Fixture = ShowTypes.Fixture
type ManifestT = ShowTypes.Manifest
type FixtureIntent = ShowTypes.FixtureIntent
type BaselineLight = ShowTypes.BaselineLight
type ComfortPolicy = ShowTypes.ComfortPolicy
type TrackAnalysis = ShowTypes.TrackAnalysis
type Adapter = EclipseShow.Adapter
type Snapshot = { { [string]: any } }

-- each venue's manifest builder module by the name Kit.ShowVenues gives it
local MANIFESTS: { [string]: { build: (plan: any, kit: any) -> ManifestT } } = {
	EclipseManifest = EclipseManifest,
	SeoulManifest = SeoulManifest,
}
-- each venue's plan data module by the name its entry's Plan gives it (absent: the house Plan)
local PLANS: { [string]: unknown } = {
	SeoulShowPlan = SeoulShowPlan,
}
-- a venue's plan module found by name in PLANS, as the runner finds one in the shared folder
local function findPlan(name: string): (unknown?, string?)
	local found = PLANS[name]
	if found == nil then
		return nil, "not in the test's plan modules"
	end
	return found, nil
end
-- the synthetic venues' ids, and a venue id no venue has
local VENUE_A = "venue_a"
local VENUE_B = "venue_b"
local UNKNOWN = "venue_none"
-- a synthetic venue's plan module name, and a plan module name no module has
local SYNTHETIC_PLAN = "VenueAPlan"
local MISSING_PLAN = "NoSuchPlan"
-- seconds between the runs' frames, and how far they run
local FRAME = 1 / 30
local RUN = 24
local TOL = 1e-12
local SHOW = Kit.ClubLife.Show
local comfort: ComfortPolicy = { flashMaxRate = Kit.Detail.FLASH_MAX_RATE, reduceMotion = false }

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

-- venues.md's dormant venue: its heads off, every show family off (an empty or absent Families) and no Rave
type ShowSwitches = { Show: { Heads: boolean?, Families: { [string]: boolean }? }, Rave: unknown? }
local function isDormant(venue: ShowSwitches): boolean
	if venue.Show.Heads == true or venue.Rave ~= nil then
		return false
	end
	local families = venue.Show.Families
	if families ~= nil then
		for _, on in families do
			if on == true then
				return false
			end
		end
	end
	return true
end

test("Kit.ShowVenues' ECLIPSE entry is VenueNames.Default's, its Show and Rave Kit.ClubLife's own tables", function()
	local venue = Kit.ShowVenues[VenueNames.Default]
	assert(venue ~= nil, "no Kit.ShowVenues entry for VenueNames.Default")
	eq(VenueNames.Default, EclipseShowNames.Venue, "VenueNames.Default")
	assert(rawequal(venue.Show, Kit.ClubLife.Show), "Show is not Kit.ClubLife.Show")
	assert(rawequal(venue.Rave, Kit.ClubLife.Rave), "Rave is not Kit.ClubLife.Rave")
end)

test(
	"every venue names itself, plays in a Kit.Sound zone and lists, and any manifest builder it names validates",
	function()
		local n = 0
		for id, venue in Kit.ShowVenues do
			n += 1
			eq(venue.Id, id, id .. ".Id")
			eq(string.lower(id), id, id .. ": not lower case")
			assert(
				Kit.Sound.Zones[venue.Zone] ~= nil or Kit.Sound.Placed[venue.Zone] ~= nil,
				id .. ".Zone: not a Kit.Sound.Zones or Kit.Sound.Placed key"
			)
			assert(Kit.Sound.Playlists[venue.Zone] ~= nil, id .. ".Zone: not a Kit.Sound.Playlists zone")
			assert(Kit.Sound.Playlists[venue.Lists.Club] ~= nil, id .. ".Lists.Club: not a Kit.Sound.Playlists key")
			if venue.Lists.Hard ~= nil then
				assert(Kit.Sound.Party[venue.Lists.Hard] ~= nil, id .. ".Lists.Hard: not a Kit.Sound.Party key")
			end
			-- a dormant venue (venues.md's "A dormant venue") may name no manifest builder; the default venue always
			-- names one, and every builder a venue names, dormant or not, builds over the plan its entry's Plan names
			-- (absent: the house Plan) into a manifest that validates
			assert(venue.Manifest ~= nil or id ~= VenueNames.Default, id .. ".Manifest: the default venue names none")
			assert(venue.Manifest ~= nil or isDormant(venue), id .. ".Manifest: a live venue names none")
			if venue.Manifest ~= nil then
				local builder = MANIFESTS[venue.Manifest]
				assert(builder ~= nil, id .. ".Manifest: no such builder module " .. tostring(venue.Manifest))
				local plan, missing = VenueRigs.plan(venue, Plan :: unknown, findPlan)
				assert(plan ~= nil, id .. ".Plan: " .. tostring(missing))
				assert(venue.Plan ~= nil or rawequal(plan, Plan), id .. ": names no Plan but builds over another")
				local built = builder.build(plan, Kit)
				assert(Manifest.validate(built).ok, id .. ": its manifest fails Manifest.validate")
				eq(built.venueId, id, id .. ": its manifest's venueId")
			end
		end
		assert(n > 0, "Kit.ShowVenues is empty")
	end
)

test(
	"the default venue's bus is RaveBus's and ClubRave.bus; another venue's is its own at the same defaults",
	function()
		local default = RaveBuses.of(VenueNames.Default)
		assert(rawequal(default, RaveBus), "RaveBuses.of(Default) is not RaveBus's table")
		assert(rawequal(default, ClubRave.bus), "RaveBuses.of(Default) is not ClubRave.bus")
		assert(rawequal(RaveBuses.of(VenueNames.Default), default), "a second ask gives another table")
		local a, b = RaveBuses.of(VenueNames.Default .. "_test_a"), RaveBuses.of(VenueNames.Default .. "_test_b")
		assert(not rawequal(a, default) and not rawequal(b, default) and not rawequal(a, b), "venues share a bus")
		assert(rawequal(RaveBuses.of(VenueNames.Default .. "_test_a"), a), "a venue's second ask gives another table")
		local fresh = RaveBuses.new()
		for _, bus in { a, b } do
			eq(bus.active, fresh.active, "active")
			eq(bus.shaft, fresh.shaft, "shaft")
			eq(bus.speed, fresh.speed, "speed")
			eq(bus.open, fresh.open, "open")
			eq(bus.openRange, fresh.openRange, "openRange")
			eq(next(bus.heads), nil, "heads")
			eq(next(bus.aim), nil, "aim")
		end
		assert(not rawequal(a.heads, b.heads), "two venues share a heads table")
		a.active = true
		a.heads[1] = 0.5
		eq(b.active, false, "b.active after a's write")
		eq(b.heads[1], nil, "b.heads[1] after a's write")
		a.active = false
		a.heads[1] = nil
	end
)

test(
	"VenueRigs.resolve: no attribute is the default venue, an unknown or non-string id is none with a reason",
	function()
		local venue, reason = VenueRigs.resolve(nil, Kit.ShowVenues, VenueNames)
		assert(rawequal(venue, Kit.ShowVenues[VenueNames.Default]), "nil did not resolve to the default venue")
		eq(reason, nil, "nil's reason")
		venue, reason = VenueRigs.resolve(VenueNames.Default, Kit.ShowVenues, VenueNames)
		assert(rawequal(venue, Kit.ShowVenues[VenueNames.Default]), "the default id did not resolve")
		venue, reason = VenueRigs.resolve(UNKNOWN, Kit.ShowVenues, VenueNames)
		eq(venue, nil, "unknown id's venue")
		assert(reason ~= nil and string.find(reason, UNKNOWN, 1, true) ~= nil, "unknown id's reason doesn't name it")
		venue, reason = VenueRigs.resolve(7, Kit.ShowVenues, VenueNames)
		eq(venue, nil, "a number's venue")
		assert(reason ~= nil, "a number has no reason")
	end
)

test("VenueRigs.registry: a rig starts once, an unknown venue warns once and runs nothing, removal stops it", function()
	local started, stopped, warnings = 0, 0, {}
	local registry = VenueRigs.registry({
		venues = Kit.ShowVenues,
		names = VenueNames,
		start = function(rig: string, venue: any): { rig: string, venue: any }
			started += 1
			return { rig = rig, venue = venue }
		end,
		stop = function(_session: { rig: string, venue: any })
			stopped += 1
		end,
		warn = function(message: string)
			table.insert(warnings, message)
		end,
	})
	local first = registry:add("rig1", nil)
	assert(first ~= nil and rawequal(first.venue, Kit.ShowVenues[VenueNames.Default]), "rig1's session")
	assert(rawequal(registry:add("rig1", nil), first), "rig1 added again made a second session")
	eq(started, 1, "starts after rig1 twice")
	eq(registry:add("rig2", UNKNOWN), nil, "an unknown venue's session")
	eq(registry:add("rig3", UNKNOWN), nil, "a second unknown venue's session")
	eq(#warnings, 1, "warnings for one unknown venue on two rigs")
	eq(registry:count(), 1, "count")
	eq(registry:remove("rig2"), false, "removing a rig with no session")
	eq(registry:remove("rig1"), true, "removing rig1")
	eq(stopped, 1, "stops")
	eq(registry:session("rig1"), nil, "rig1's session after removal")
	eq(registry:count(), 0, "count after removal")
	assert(registry:add("rig1", VenueNames.Default) ~= nil, "rig1 back after removal")
	eq(started, 2, "starts after rig1 came back")
end)

test("VenueRigs.idle: a venue with Rave values runs a session; one without runs none, dormant or not", function()
	local eclipse = Kit.ShowVenues[VenueNames.Default]
	eq(VenueRigs.idle(eclipse, ClubRave.SHOW_SWITCHES), nil, "ECLIPSE's reason")
	-- the dormant venue's smallest entry (venues.md section 1): Heads off, no family on, no Rave
	local dormant = { Id = VENUE_A, Show = { Heads = false, Families = {} } }
	local why = VenueRigs.idle(dormant, ClubRave.SHOW_SWITCHES)
	assert(why ~= nil and string.find(why, "dormant", 1, true) ~= nil, "the dormant venue's reason")
	assert(string.find(why, VENUE_A, 1, true) ~= nil, "the dormant reason names its venue")
	local absent = VenueRigs.idle({ Id = VENUE_A, Show = { Heads = false } }, ClubRave.SHOW_SWITCHES)
	assert(
		absent ~= nil and string.find(absent, "dormant", 1, true) ~= nil,
		"an absent Families reads as every family off"
	)
	-- a family on, or the heads on, with no Rave: no session, and not called dormant
	for _, show in { { Heads = false, Families = { Lasers = true } }, { Heads = true, Families = {} } } do
		local reason = VenueRigs.idle({ Id = VENUE_B, Show = show }, ClubRave.SHOW_SWITCHES)
		assert(reason ~= nil and string.find(reason, "dormant", 1, true) == nil, "a venue with a switch on, no Rave")
	end
	-- a venue with every switch off but Rave values runs one
	eq(
		VenueRigs.idle({ Id = VENUE_B, Show = { Heads = false }, Rave = eclipse.Rave }, ClubRave.SHOW_SWITCHES),
		nil,
		"Rave on"
	)
end)

test("VenueRigs.plan: a venue's builders read the module its Plan names, ECLIPSE's the house Plan", function()
	-- a synthetic venue whose entry names a synthetic plan module, and a manifest builder that records its plan
	local synthetic = table.freeze({ Root = table.freeze({ version = VENUE_A }) })
	local plans: { [string]: unknown } = { [SYNTHETIC_PLAN] = synthetic }
	local function find(name: string): (unknown?, string?)
		return plans[name], nil
	end
	local seen: { unknown } = {}
	local function build(plan: unknown): unknown
		table.insert(seen, plan)
		return plan
	end
	local venue = { Id = VENUE_A, Plan = SYNTHETIC_PLAN }
	local plan, reason = VenueRigs.plan(venue, Plan :: unknown, find)
	eq(reason, nil, "the synthetic venue's reason")
	assert(plan ~= nil, "the synthetic venue has no plan")
	build(plan)
	assert(rawequal(seen[1], synthetic), "the synthetic venue's manifest is not built over its Plan module")
	-- ECLIPSE's entry names no Plan: the house Plan, its own manifest builder over it validating
	local eclipse = Kit.ShowVenues[VenueNames.Default]
	eq(eclipse.Plan, nil, "ECLIPSE's Plan")
	local house = VenueRigs.plan(eclipse, Plan :: unknown, find)
	assert(rawequal(house, Plan), "ECLIPSE's plan is not the house Plan")
	local built = EclipseManifest.build(Plan, Kit)
	assert(Manifest.validate(built).ok, "ECLIPSE's manifest over the house Plan fails Manifest.validate")
	-- a name no module answers: no plan, a reason naming the venue and the module, and nothing built
	local none, why = VenueRigs.plan({ Id = VENUE_B, Plan = MISSING_PLAN }, Plan :: unknown, find)
	eq(none, nil, "a missing plan module's plan")
	assert(why ~= nil and string.find(why, VENUE_B, 1, true) ~= nil, "the missing plan's reason doesn't name its venue")
	assert(string.find(why, MISSING_PLAN, 1, true) ~= nil, "the missing plan's reason doesn't name its module")
	eq(#seen, 1, "builds")
end)

test("the Build writes VenueNames' venue attribute and rig tag: BuildNames.Rig spells them the same", function()
	eq(BuildNames.Rig.Venue, VenueNames.Attr.Venue, "BuildNames.Rig.Venue")
	eq(BuildNames.Rig.Tag, VenueNames.Tag.Rig, "BuildNames.Rig.Tag")
end)

-- The two-venue proof: two small synthetic venues, each its own manifest, track and scene list

-- a yaw about +Y, as a downward-hung head's plan yaw
local function yaw(a: number): Mat3
	local c, s = math.cos(a), math.sin(a)
	return { r00 = c, r01 = 0, r02 = s, r10 = 0, r11 = 1, r12 = 0, r20 = -s, r21 = 0, r22 = c }
end

local function head(id: string, x: number, z: number, phase: number): Fixture
	return {
		id = id,
		family = ShowNames.Family.MovingHead,
		zoneId = EclipseShowNames.Zone.Pit,
		bindingKey = id,
		position = { x = x, y = 9, z = z },
		rotation = yaw(x / 10),
		capabilities = { ShowNames.Capability.Intensity, ShowNames.Capability.Aim },
		tags = {},
		coordinate = { ringPhase = phase },
		phase = phase,
		limits = {
			panMin = -3 * math.pi,
			panMax = 3 * math.pi,
			tiltMin = -math.pi / 2,
			tiltMax = -5 * math.pi / 180,
			panVelocity = 2,
			tiltVelocity = 1.5,
			panAcceleration = 8,
			tiltAcceleration = 6,
			jerk = 40,
		},
		rest = { pan = 0, tilt = -math.pi / 2 },
	}
end

-- a venue's manifest: its heads in mirrored pairs across the pit's long axis, over a pit of the given half size
local function venueManifest(id: string, pairCount: number, half: number): ManifestT
	local fixtures: { Fixture } = {}
	for i = 1, pairCount do
		local x = (i - (pairCount + 1) / 2) * 4
		table.insert(fixtures, head(id .. "_" .. (2 * i - 1), x, 3, (2 * i - 2) / (2 * pairCount)))
		table.insert(fixtures, head(id .. "_" .. (2 * i), x, -3, (2 * i - 1) / (2 * pairCount)))
	end
	return {
		schemaVersion = ShowNames.SchemaVersion,
		venueId = id,
		revision = 1,
		units = { name = EclipseShowNames.Unit, metersPerUnit = SHOW.MetersPerStud },
		fixtures = fixtures,
		zones = {
			{
				id = EclipseShowNames.Zone.Pit,
				center = { x = 0, y = 0, z = 0 },
				halfExtents = { x = half, y = 0, z = half / 2 },
				topology = ShowNames.Topology.Surface,
				focusHeight = 0,
			},
		},
	}
end

-- a venue's Kit view: Kit's own values, every scene Kit.ClubLife.Show.Scenes lists, so the scene rule never
-- downgrades a cue
local function venueKit(): any
	local life = Kit.ClubLife
	return {
		Detail = Kit.Detail,
		Sound = Kit.Sound,
		ClubLife = { Tempo = life.Tempo, Cues = life.Cues, Rave = life.Rave, Show = SHOW },
	}
end

-- the logged tracks in key order
local trackKeys: { string } = {}
for key in TrackData do
	table.insert(trackKeys, key)
end
table.sort(trackKeys)

-- the first logged track on the given set (ShowNames.SetKind: Kit.Sound.Party's hard tracks, else the club set)
local function trackOn(set: ShowTypes.SetKind): string?
	local kit = venueKit()
	for _, key in trackKeys do
		if EclipseShow.setOf(kit, key) == set then
			return key
		end
	end
	return nil
end

type Venue = { id: string, manifest: ManifestT, kit: any, track: string, tracks: { [string]: TrackAnalysis } }

local function venueOf(id: string, pairCount: number, half: number, track: string): Venue
	return {
		id = id,
		manifest = venueManifest(id, pairCount, half),
		kit = venueKit(),
		track = track,
		tracks = { [track] = TrackData[track] },
	}
end

local DARK: BaselineLight = table.freeze({ intensity = 0 })
local function dark(_id: string, _t: number, _b: number): BaselineLight
	return DARK
end

local function adapterOf(venue: Venue, warnings: { string }): Adapter
	local made = EclipseShow.new({
		manifest = venue.manifest,
		kit = venue.kit,
		tracks = venue.tracks,
		baselineSource = dark,
		warn = function(message: string)
			table.insert(warnings, message)
		end,
	})
	assert(made.ok, venue.id .. ": EclipseShow.new failed")
	return made.value
end

-- a copy of the intents' fields
local function snapshot(out: { FixtureIntent }, count: number): Snapshot
	local copy = {}
	for i = 1, count do
		local o = out[i]
		copy[i] = {
			fixtureId = o.fixtureId,
			pan = o.pan,
			tilt = o.tilt,
			speed = o.speed,
			intensity = o.intensity,
			beamWidth = o.beamWidth,
			valid = o.valid,
			reason = o.reason,
		}
	end
	return copy
end

local function sameIntents(a: Snapshot, b: Snapshot, what: string)
	eq(#b, #a, what .. " count")
	for i, x in a do
		for field, value in x do
			local other = b[i][field]
			if type(value) == "number" and type(other) == "number" then
				assert(math.abs(value - other) <= TOL, string.format("%s: head %d %s differs", what, i, field))
			else
				eq(other, value, string.format("%s: head %d %s", what, i, field))
			end
		end
		for field in b[i] do
			eq(x[field] ~= nil, true, string.format("%s: head %d %s only in one run", what, i, field))
		end
	end
end

-- one step of a venue: its intents snapshot, and its heads' levels written to its own bus as a RaveRig session would
local function stepOf(adapter: Adapter, venue: Venue, t: number): Snapshot
	local out, count, reason = adapter:step(venue.track, t, nil, comfort)
	assert(reason == nil, venue.id .. ": step refused (" .. tostring(reason) .. ")")
	eq(count, #venue.manifest.fixtures, venue.id .. ": intents")
	local bus = RaveBuses.of(venue.id)
	bus.active = true
	for i = 1, count do
		bus.heads[i] = out[i].intensity
	end
	return snapshot(out, count)
end

-- a venue's run: per frame its intents and its bus's head levels after the step, and its scene each second over the
-- whole track
type Run = { frames: { Snapshot }, buses: { { number } }, scenes: { string } }

local function busCopy(venue: Venue): { number }
	return table.clone(RaveBuses.of(venue.id).heads)
end

local function scenesOf(adapter: Adapter, venue: Venue): { string }
	local out: { string } = {}
	for u = 0, venue.tracks[venue.track].duration do
		local scene = adapter:sceneAt(venue.track, u)
		table.insert(out, if scene ~= nil then scene else "")
	end
	return out
end

-- a venue's run alone, its warnings added to warnings
local function soloRun(venue: Venue, warnings: { string }): Run
	local adapter = adapterOf(venue, warnings)
	local run: Run = { frames = {}, buses = {}, scenes = {} }
	local t = 0
	while t <= RUN do
		table.insert(run.frames, stepOf(adapter, venue, t))
		table.insert(run.buses, busCopy(venue))
		t += FRAME
	end
	run.scenes = scenesOf(adapter, venue)
	return run
end

local function sameList(a: { any }, b: { any }, what: string)
	eq(#b, #a, what .. " count")
	for i, v in a do
		eq(b[i], v, what .. " " .. i)
	end
end

test("two venues stepped side by side each give exactly their own solo run, each bus only its own heads", function()
	local clubTrack, hardTrack = trackOn(ShowNames.SetKind.Club), trackOn(ShowNames.SetKind.Hard)
	assert(clubTrack ~= nil and hardTrack ~= nil, "Show/TrackData holds no club-set or no hard-set track")
	local a = venueOf(VENUE_A, 2, 10, clubTrack)
	local b = venueOf(VENUE_B, 3, 14, hardTrack)
	for _, v in { a, b } do
		assert(Manifest.validate(v.manifest).ok, v.id .. ": its manifest fails Manifest.validate")
	end
	local soloWarnings: { string } = {}
	local soloA, soloB = soloRun(a, soloWarnings), soloRun(b, soloWarnings)
	local warnings: { string } = {}
	local adapterA, adapterB = adapterOf(a, warnings), adapterOf(b, warnings)
	local t, frame = 0, 0
	while t <= RUN do
		frame += 1
		local what = string.format(" frame %d", frame)
		sameIntents(soloA.frames[frame], stepOf(adapterA, a, t), a.id .. what)
		sameIntents(soloB.frames[frame], stepOf(adapterB, b, t), b.id .. what)
		-- each bus after both steps: its own venue's levels only
		sameList(soloA.buses[frame], busCopy(a), a.id .. "'s bus" .. what)
		sameList(soloB.buses[frame], busCopy(b), b.id .. "'s bus" .. what)
		t += FRAME
	end
	eq(frame, #soloA.frames, "frames")
	-- the runs prove something: each venue's heads move over its run
	local function moved(run: { Snapshot }): boolean
		local first, last = run[1][1], run[#run][1]
		return first.pan ~= last.pan or first.tilt ~= last.tilt
	end
	assert(moved(soloA.frames) and moved(soloB.frames), "a venue's head 1 never moved: the comparison proves nothing")
	local apart = false
	for i = 1, frame do
		local x, y = soloA.frames[i][1], soloB.frames[i][1]
		apart = apart or x.pan ~= y.pan or x.tilt ~= y.tilt
	end
	assert(apart, "the two venues' head 1 aim alike every frame")
	-- the warnings side by side are the two solo runs' together
	table.sort(soloWarnings)
	table.sort(warnings)
	sameList(soloWarnings, warnings, "the warnings side by side against alone")
	eq(#RaveBuses.of(a.id).heads, #a.manifest.fixtures, a.id .. "'s bus heads")
	eq(#RaveBuses.of(b.id).heads, #b.manifest.fixtures, b.id .. "'s bus heads")
	eq(RaveBus.active, false, "ECLIPSE's bus written by a synthetic venue")
	-- each venue's scenes over its whole track side by side are its solo run's, and the two venues' differ
	local scenesA, scenesB = scenesOf(adapterA, a), scenesOf(adapterB, b)
	sameList(soloA.scenes, scenesA, a.id .. "'s scenes")
	sameList(soloB.scenes, scenesB, b.id .. "'s scenes")
	assert(a.track ~= b.track, "the venues play one track")
	assert(table.concat(scenesA, ",") ~= table.concat(scenesB, ","), "the two venues' scene sequences are alike")
end)

-- the stadium's entry, live on ECLIPSE's settings (brief 42 answers 143 and 144)
local STADIUM = Kit.ShowVenues.hanmadang

test(
	"the stadium is live: ECLIPSE's Show but its lasers' and its off switches, ECLIPSE's Rave, its Room SeoulRoom, its runners on",
	function()
		eq(Kit.ShowVenues[SeoulRoom.Venue], STADIUM, "SeoulRoom.Venue's entry")
		for field, value in Kit.ClubLife.Show do
			if field ~= "Rooms" and field ~= "Lasers" and field ~= "Families" then
				assert(rawequal(STADIUM.Show[field], value), "Show." .. field .. " is not Kit.ClubLife.Show's")
			end
		end
		assert(STADIUM.Show.Lasers ~= Kit.ClubLife.Show.Lasers, "the stadium has no laser tuning of its own")
		local own, eclipse = STADIUM.Show.Families, Kit.ClubLife.Show.Families
		assert(own ~= eclipse, "the stadium has no off switches of its own")
		for family, on in eclipse do
			eq(own[family], on, "the stadium's Families." .. family)
		end
		for family in own do
			assert(eclipse[family] ~= nil, "the stadium's Families." .. family .. " is no family of ECLIPSE's")
		end
		for scene, row in Kit.ClubLife.Show.Rooms do
			local own = STADIUM.Show.Rooms[scene]
			assert(own ~= nil, scene .. ": no stadium row")
			assert(rawequal(own.arch, row.arch), scene .. ".arch is not ECLIPSE's")
			assert(rawequal(own.atmosphere, row.atmosphere), scene .. ".atmosphere is not ECLIPSE's")
			assert(rawequal(own.events, row.events), scene .. ".events is not ECLIPSE's")
		end
		assert(rawequal(STADIUM.Rave, Kit.ClubLife.Rave), "Rave is not Kit.ClubLife.Rave")
		assert(not isDormant(STADIUM), "the stadium is dormant")
		eq(VenueRigs.idle(STADIUM, ClubRave.SHOW_SWITCHES), nil, "VenueRigs.idle's reason")
		eq(STADIUM.Room, "SeoulRoom", "Room")
		eq(STADIUM.Crowd.Runner, true, "Crowd.Runner")
		eq(STADIUM.Djs.Runner, true, "Djs.Runner")
		local plan = VenueRigs.plan(STADIUM, Plan :: unknown, findPlan)
		assert(rawequal(plan, SeoulShowPlan), "the stadium's plan is not SeoulShowPlan")
		local built = SeoulManifest.build(SeoulShowPlan, Kit)
		assert(Manifest.validate(built).ok, "the stadium's manifest fails Manifest.validate")
		eq(built.venueId, STADIUM.Id, "the stadium's manifest's venueId")
	end
)

-- the first cue of a room show with a room row, the middle of its span
local function rowTime(show: RoomShow.RoomShow): number?
	for _, entry in show.cues.entries do
		if entry.row ~= nil and entry.endTime > entry.startTime then
			return (entry.startTime + entry.endTime) / 2
		end
	end
	return nil
end

test("the stadium's session compiles a stadium track with no warning and plays heads and lasers in a scene", function()
	-- the session RaveRigVenue starts for the stadium: its manifest and room over SeoulShowPlan, its Show, its hard
	-- list, the heads' BASELINE over a bus's levels, the room's drops from the Show's cues; its warnings collected
	local said: { string } = {}
	local function collect(message: string)
		table.insert(said, message)
	end
	local manifest = SeoulManifest.build(SeoulShowPlan, Kit)
	local bus = RaveBuses.new()
	local source = RaveShow.baselineSource(manifest, function(n: number): (number?, boolean)
		return bus.heads[n], bus.headWhite[n] == true
	end, collect)
	assert(source ~= nil, "no BASELINE source")
	local session = VenueShow.new({
		venueId = STADIUM.Id,
		show = STADIUM.Show,
		kit = { Detail = Kit.Detail, ClubLife = Kit.ClubLife, Sound = Kit.Sound },
		manifest = manifest,
		hardTracks = Kit.Sound.Party[STADIUM.Lists.Hard],
		tracks = TrackData,
		baselineSource = source,
		room = SeoulRoom.build(SeoulShowPlan, Kit, collect),
		trackCues = RaveShow.showCues(STADIUM.Show.Cues, ClubWarn.new("venues", collect)),
		warn = collect,
	})
	local key = Kit.Sound.Party[STADIUM.Lists.Hard][1]
	assert(TrackData[key] ~= nil, key .. ": no logged analysis")
	assert(session.prepare(key, nil, comfort), key .. ": the session doesn't compile it")
	local track = session.trackOf(key)
	local room = if track ~= nil then track.room else nil
	assert(room ~= nil, key .. ": no room show")
	local at = rowTime(room)
	assert(at ~= nil, key .. ": no cue with a room row")
	local scene: ShowTypes.SceneId = ShowNames.SceneId.Orbit
	local frame = session.step({
		trackKey = key,
		songTime = at,
		duration = nil,
		comfort = comfort,
		jumped = false,
		scene = scene,
	})
	eq(session.sceneAt(key, at, scene), scene, "the forced scene")
	eq(frame.headCount, #manifest.fixtures, "the frame's heads")
	local aimed, lit = 0, 0
	for i = 1, frame.headCount do
		local intent = frame.heads[i]
		if intent.pan ~= nil and intent.tilt ~= nil then
			aimed += 1
		end
		if intent.intensity > 0 then
			lit += 1
		end
	end
	assert(aimed > 0 and lit > 0, "the scene's heads aim and light (" .. aimed .. " aimed, " .. lit .. " lit)")
	local lasers = VenueStep.lasers(frame)
	assert(lasers ~= nil and #lasers > 0, "the room plays its lasers")
	eq(#said, 0, "warnings (" .. table.concat(said, "; ") .. ")")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("venues: " .. table.concat(failed, ", "))
end
