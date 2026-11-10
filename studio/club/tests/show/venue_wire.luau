--!strict
-- Offline tests for the venue show session's wiring into a rig's parts (brief 41 items 16, 20 and 21): VenueShows (the
-- per-venue registry: set, read, cleared only by its own session, venues apart), VenueStep (one session step a frame
-- however many parts read it; first entry and song changes lazily prepare only the requested numerical track; the haze frame and the
-- room's laser and arch frames from a session frame; a seek as a jump), and each family reading the session path:
-- RaveRigRoom fed a fake session frame's lasers and loop with fromSession (and none without a room row), RoomHaze's
-- bus haze and puffs from a session frame (a fake one, and a real session over the tests' room values), RoomBlasts
-- over a session's blastsSource (a source with no events yet asked again until it has them; a real session's jets
-- fired; the stadium's room's jets firing the blasts plan's ids), and the session's heads' scene with no room (a listed forced scene, an unlisted one keeping the plan with one
-- warning). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/venue_wire.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...` (KitShim). It prints
-- one line per test and ends with the totals; it exits with an error when a test fails.
local VenueShow = require("../../client/VenueShow")
local VenueShows = require("../../client/VenueShows")
local VenueTrack = require("../../client/VenueTrack")
local VenueStep = require("../../client/VenueStep")
local RaveRigRoom = require("../../client/RaveRigRoom")
local RaveRigState = require("../../client/RaveRigState")
local RigCache = require("../../client/RigCache")
local RoomBlasts = require("../../client/RoomBlasts")
local RoomHaze = require("../../client/RoomHaze")
local RoomLights = require("../../client/RoomLights")
local RaveBuses = require("../../client/RaveBuses")
local EclipseManifest = require("../../client/EclipseManifest")
local HaloShow = require("../../client/HaloShow")
local RoomNames = require("../../client/Show/RoomNames")
local RoomShow = require("../../client/Show/RoomShow")
local RoomTypes = require("../../client/Show/RoomTypes")
local SeoulRoom = require("../../client/SeoulRoom")
local StadiumBlastsPlan = require("../../client/StadiumBlastsPlan")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local ShowNames = require("../../client/Show/ShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")
local TrackData = require("../../client/Show/TrackData")
local TrackCues = require("../../client/Show/TrackCues")
local roomVenue = require("./fixtures/roomvenue")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

type Frame = VenueShow.Frame
type Session = VenueShow.Session
type ComfortPolicy = ShowTypes.ComfortPolicy
type RoomEvent = RoomTypes.RoomEvent

local FRAME = 1 / 30
local NORMAL: ComfortPolicy = { flashMaxRate = Kit.Detail.FLASH_CAP_RATE, reduceMotion = false }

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
local KEY = trackKeys[1]

local DARK: ShowTypes.BaselineLight = table.freeze({ intensity = 0 })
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
-- the track's drops from its logged analysis (the room's peaks)
local function cuesOf(_key: string, analysis: ShowTypes.TrackAnalysis): { TrackCues.Cue }?
	local cues = TrackCues.fromAnalysis(analysis, CUE_PARAMS)
	return cues
end

-- a real session over ECLIPSE's manifest, with the tests' room values (and the drops) or none, its warnings collected
local function depsOf(room: boolean, warnings: { string }): VenueShow.Deps
	return {
		venueId = "venue_wire",
		show = { Heads = true },
		kit = KIT,
		manifest = MANIFEST,
		hardTracks = {},
		tracks = TrackData,
		baselineSource = function(_id: string, _t: number, _b: number): ShowTypes.BaselineLight
			return DARK
		end,
		room = if room then roomVenue(false) else nil,
		trackCues = if room then cuesOf else nil,
		warn = function(message: string)
			table.insert(warnings, message)
		end,
	}
end

local function sessionOf(room: boolean, warnings: { string }): Session
	return VenueShow.new(depsOf(room, warnings))
end

-- a fake session: step counted, its frame the given record, every track compiled unless listed in cold
local function fakeSession(frame: Frame, cold: { [string]: boolean }): (Session, { steps: number })
	local counter = { steps = 0 }
	local session: Session = {
		prepare = function(_key: string, _duration: number?, _comfort: ComfortPolicy): boolean
			return true
		end,
		step = function(input: VenueShow.Input): Frame
			counter.steps += 1
			frame.trackKey = input.trackKey
			return frame
		end,
		sceneAt = function(_key: string, _t: number, _scene: ShowTypes.SceneId?): ShowTypes.SceneId?
			return nil
		end,
		blastsSource = function(): RoomBlasts.Source
			error("no blasts source in the fake")
		end,
		trackOf = function(key: string): VenueTrack.Track?
			return if cold[key] == true then nil else ({} :: unknown) :: VenueTrack.Track
		end,
	}
	return session, counter
end

-- an empty frame record (a session's shape)
local function emptyFrame(): Frame
	return {
		heads = {},
		headCount = 0,
		headsHeld = false,
		accent = RoomNames.Accent.AccentA,
		allAccent = false,
		energy = 0,
		events = {},
		puffs = {},
	}
end

local function sample(density: number): RoomTypes.AtmosphereSample
	return { density = density, lift = 0.25, patchPhase = 0, mistShare = 0.5, role = RoomNames.ColourRole.Accent }
end

local function puff(id: string, time: number): RoomEvent
	return {
		id = id,
		time = time,
		maxLate = 1,
		recovery = ShowNames.Recovery.SkipOnSeek,
		family = RoomNames.EventFamily.Jets,
		emitterIds = { "n1" },
		duration = 1,
		intensity = 1,
		seed = 0,
	}
end

-- a fake frame with a room show: its puffs, an atmosphere sample per zone, and the laser and arch frames given
local function roomFrame(
	puffs: { RoomEvent },
	lasers: { RoomTypes.LaserFrame },
	arch: { RoomTypes.ArchFrame },
	row: boolean
): Frame
	local f = emptyFrame()
	local room = (
		{
			lasers = lasers,
			arch = arch,
			atmosphere = { sample(0.8), sample(0.6) },
			hasLasers = true,
			hasArch = true,
			hasWash = false,
			hasAtmosphere = true,
			strobe = 0,
		} :: unknown
	) :: RoomShow.RoomOutput
	f.room = room
	f.row = if row then (({}) :: unknown) :: RoomTypes.RoomRow else nil
	f.roomShow = (({ puffs = puffs }) :: unknown) :: RoomShow.RoomShow
	return f
end

test("VenueShows: set and read per venue; only the entry's own session clears it", function()
	local a = fakeSession(emptyFrame(), {})
	local b = fakeSession(emptyFrame(), {})
	VenueShows.set("venue_a", a)
	VenueShows.set("venue_b", b)
	eq(VenueShows.of("venue_a"), a, "venue a's session")
	eq(VenueShows.of("venue_b"), b, "venue b's session")
	eq(VenueShows.clear("venue_a", b), false, "another session's clear")
	eq(VenueShows.of("venue_a"), a, "venue a's session after another's clear")
	eq(VenueShows.clear("venue_a", a), true, "its own clear")
	eq(VenueShows.of("venue_a"), nil, "venue a's session after its clear")
	eq(VenueShows.of("venue_b"), b, "venue b's session after venue a's clear")
	eq(VenueShows.clear("venue_b", b), true, "venue b's clear")
end)

test("VenueStep: one session step a frame however many read it; a new frame steps again", function()
	local frame = emptyFrame()
	local session, counter = fakeSession(frame, {})
	local h = VenueStep.new(session, TrackData, NORMAL)
	for n = 1, 3 do
		VenueStep.begin(h, KEY, n * FRAME, nil, false, nil)
		eq(VenueStep.frame(h), frame, "the frame")
		eq(VenueStep.frame(h), frame, "the frame again")
		eq(counter.steps, n, "steps after frame " .. n)
	end
	eq(h.input.comfort, NORMAL, "the comfort record is the caller's")
end)

test("VenueStep: a cold logged key reaches the session immediately, as does an unlogged key", function()
	local frame = emptyFrame()
	local session = fakeSession(frame, { [KEY] = true, Unlogged = true })
	local h = VenueStep.new(session, TrackData, NORMAL)
	VenueStep.begin(h, KEY, 0, nil, false, nil)
	eq(VenueStep.frame(h).trackKey, KEY, "a cold logged track")
	VenueStep.begin(h, "Unlogged", 0, 60, false, nil)
	eq(VenueStep.frame(h).trackKey, "Unlogged", "an unlogged track")
	local warm = VenueStep.new(fakeSession(emptyFrame(), {}), TrackData, NORMAL)
	VenueStep.begin(warm, KEY, 0, nil, true, ShowNames.SceneId.Orbit)
	eq(VenueStep.frame(warm).trackKey, KEY, "a compiled logged track")
	eq(warm.input.jumped, true, "the jump")
	eq(warm.input.scene, ShowNames.SceneId.Orbit, "the forced scene")
end)

test("VenueStep: first entry and song change load only the requested numerical track", function()
	local warnings: { string } = {}
	local deps = depsOf(false, warnings)
	local nextKey = trackKeys[2]
	assert(nextKey ~= nil, "two logged fixture tracks required")
	local normal = table.clone(NORMAL)
	local full = VenueTrack.prepare(deps, KEY, TrackData[KEY].duration, { normal })
	local fullNext = VenueTrack.prepare(deps, nextKey, TrackData[nextKey].duration, { normal })
	assert(full.ok and fullNext.ok, "numerical fixture preparation failed")
	local firstData = VenueTrack.extractNumerics(full.value)
	local nextData = VenueTrack.extractNumerics(fullNext.value)
	local loaded: { string } = {}
	deps.requiredPrepared = { [KEY] = true, [nextKey] = true }
	deps.numerics = function(key: string)
		table.insert(loaded, key)
		return if key == KEY then firstData elseif key == nextKey then nextData else nil
	end
	local session = VenueShow.new(deps)
	local h = VenueStep.new(session, TrackData, normal)
	eq(#loaded, 0, "nothing eagerly loaded")
	VenueStep.begin(h, KEY, 3, nil, false, nil)
	local first = VenueStep.frame(h)
	eq(first.trackKey, KEY, "first entry key")
	eq(first.headCount, #MANIFEST.fixtures, "first entry heads")
	eq(#loaded, 1, "only current loaded")
	eq(loaded[1], KEY, "requested current key")
	assert(session.trackOf(KEY) ~= nil and session.trackOf(nextKey) == nil, "current only prepared")
	VenueStep.frame(h)
	VenueStep.begin(h, KEY, 4, nil, false, nil)
	VenueStep.frame(h)
	eq(#loaded, 1, "repeated readers and frames reuse current")
	VenueStep.begin(h, nextKey, 3, nil, true, nil)
	local changed = VenueStep.frame(h)
	eq(changed.trackKey, nextKey, "next song key")
	eq(changed.headCount, #MANIFEST.fixtures, "next song heads")
	eq(#loaded, 2, "only requested next loaded")
	eq(loaded[2], nextKey, "requested next key")
	normal.reduceMotion = true
	VenueStep.begin(h, nextKey, 4, nil, true, ShowNames.SceneId.Orbit)
	eq(VenueStep.frame(h).headCount, #MANIFEST.fixtures, "comfort and forced frame heads")
	eq(h.input.scene, ShowNames.SceneId.Orbit, "force preserved")
	eq(h.input.jumped, true, "seek preserved")
	eq(#loaded, 2, "comfort and force do not load another track")
	-- Deliberate NoData takes the original warned BASELINE path even though the loader still has the key.
	local withheld = table.clone(deps)
	withheld.tracks = table.clone(TrackData)
	withheld.tracks[KEY] = nil
	local noData = VenueShow.new(withheld)
	local noDataStep = VenueStep.new(noData, withheld.tracks, normal)
	VenueStep.begin(noDataStep, KEY, 3, TrackData[KEY].duration, false, nil)
	eq(VenueStep.frame(noDataStep).headCount, #MANIFEST.fixtures, "NoData heads")
	eq(#loaded, 2, "NoData bypasses saved analysis")
	assert(#warnings > 0, "NoData diagnostic missing")
end)

test("VenueStep.jumped: a seek is a jump; the first frame and the run aren't", function()
	local beat = 0.5
	eq(VenueStep.jumped(10, nil, 1 / 60, 1, beat), false, "the first frame")
	eq(VenueStep.jumped(10 + 1 / 60, 10, 1 / 60, 1, beat), false, "along the run")
	eq(VenueStep.jumped(10 + 2 / 60, 10, 1 / 60, 2, beat), false, "along the run at twice the speed")
	eq(VenueStep.jumped(10 + 1 / 60 + 0.4, 10, 1 / 60, 1, beat), false, "under a beat off the run")
	eq(VenueStep.jumped(30, 10, 1 / 60, 1, beat), true, "a seek forward")
	eq(VenueStep.jumped(2, 10, 1 / 60, 1, beat), true, "a seek back")
end)

test("VenueStep.haze and lasers: a room frame's puffs, atmosphere and families; none without a room or row", function()
	local puffs = { puff("p1", 1) }
	local lasers: { RoomTypes.LaserFrame } = {}
	local arch: { RoomTypes.ArchFrame } = {}
	local f = roomFrame(puffs, lasers, arch, true)
	local out: RoomHaze.Frame = {
		puffs = nil,
		hasAtmosphere = false,
		atmosphere = {},
		songTime = 0,
		jumped = false,
		calm = false,
		accent = false,
		swell = 0,
	}
	VenueStep.haze(f, out)
	eq(out.puffs, puffs, "the puffs")
	eq(out.hasAtmosphere, true, "the atmosphere flag")
	eq(out.atmosphere, (f.room :: RoomShow.RoomOutput).atmosphere, "the samples")
	local l, a = VenueStep.lasers(f)
	eq(l, lasers, "the laser frames")
	eq(a, arch, "the arch frames")
	local noRow = roomFrame(puffs, lasers, arch, false)
	VenueStep.haze(noRow, out)
	eq(out.hasAtmosphere, false, "no row: the atmosphere flag")
	l, a = VenueStep.lasers(noRow)
	eq(l, nil, "no row: lasers")
	eq(a, nil, "no row: arch")
	VenueStep.haze(emptyFrame(), out)
	eq(out.puffs, nil, "no room show: puffs")
	eq(out.hasAtmosphere, false, "no room: the atmosphere flag")
end)

-- a rig cache with two laser units of three beams and the halo's rings, enough for RaveRigRoom
local function fakeCache(): RigCache.Cache
	local lasers = {}
	for _ = 1, 2 do
		table.insert(lasers, { beams = { {}, {}, {} } })
	end
	local loop = {}
	for _, ring in HaloShow.RINGS do
		for i = 1, 4 do
			table.insert(loop, { ring = ring, i = i, u = (i - 1) / 4 })
		end
	end
	return (
		{ lasers = lasers, loop = loop, lights = {}, fastest = 1 / Kit.Detail.FLASH_CAP_RATE } :: unknown
	) :: RigCache.Cache
end

local function rigRoom(fromSession: boolean): RaveRigRoom.RoomRig
	return RaveRigRoom.new({
		show = Kit.ClubLife.Show,
		mounts = Plan.CLUB_LASERS,
		centre = Plan.HALO_OUTER,
		rays = Kit.Detail.LASER_BEAMS,
		ovals = { Plan.HALO_OUTER, Plan.HALO_INNER, Plan.CORONA },
		fromSession = fromSession,
	}, function(_reason: string, _detail: string?) end)
end

test("RaveRigRoom with fromSession: the session frame's lasers and loop drive the room; no row, none", function()
	local c = fakeCache()
	local lasers: { RoomTypes.LaserFrame } = {}
	for k, unit in c.lasers do
		local rays = {}
		for _ = 1, #unit.beams do
			table.insert(rays, { x = 0, y = 0.5, intensity = 1, role = RoomNames.ColourRole.Base, valid = true })
		end
		table.insert(lasers, { projectorId = RoomLights.Id.Projector .. k, rays = rays, width = 1, brightness = 0.5 })
	end
	local arch: { RoomTypes.ArchFrame } = {}
	for _, ring in HaloShow.RINGS do
		table.insert(arch, { domainId = ring, levels = table.create(4, 0.5), accentShares = table.create(4, 0) })
	end
	local ctx = ({ state = { L = nil } } :: unknown) :: RaveRigState.State
	local h = rigRoom(true)
	RaveRigRoom.step(h, ctx, c, ShowNames.SceneId.Orbit, 0, FRAME, KEY, false, roomFrame({}, lasers, arch, true))
	eq(h.lasersOn, true, "the lasers on the session's frame")
	eq(h.beams.frames[1], lasers[1], "unit 1's frame the session's")
	eq(h.beams.frames[2], lasers[2], "unit 2's frame the session's")
	eq(RaveRigRoom.loopOf(h) ~= nil, true, "the loop on the session's frame")
	eq(h.loop.byRing[HaloShow.RINGS[1]], arch[1], "the first ring's frame the session's")
	eq(h.beams.values.LaserBrightness, Kit.ClubLife.Show.RoomClub.LaserBrightness, "Club's beam values")
	RaveRigRoom.step(h, ctx, c, ShowNames.SceneId.Orbit, FRAME, FRAME, KEY, false, roomFrame({}, lasers, arch, false))
	eq(h.lasersOn, false, "no row: the lasers today's")
	eq(RaveRigRoom.loopOf(h), nil, "no row: the loop today's")
	RaveRigRoom.step(h, ctx, c, ShowNames.SceneId.Orbit, 2 * FRAME, FRAME, KEY, false, nil)
	eq(h.lasersOn, false, "no frame: the lasers today's")
	-- the scene the scope decides by: BASELINE (or none) is today's room whatever the frame holds (answer 19)
	RaveRigRoom.step(
		h,
		ctx,
		c,
		ShowNames.SceneId.Baseline,
		3 * FRAME,
		FRAME,
		KEY,
		false,
		roomFrame({}, lasers, arch, true)
	)
	eq(h.lasersOn, false, "BASELINE: the lasers today's")
	eq(RaveRigRoom.loopOf(h), nil, "BASELINE: the loop today's")
	RaveRigRoom.step(h, ctx, c, nil, 4 * FRAME, FRAME, KEY, false, roomFrame({}, lasers, arch, true))
	eq(h.lasersOn, false, "no scene: the lasers today's")
	eq(RaveRigRoom.loopOf(h), nil, "no scene: the loop today's")
end)

test("RaveRigRoom with fromSession: a family whose switch is off stays today's", function()
	local c = fakeCache()
	local arch: { RoomTypes.ArchFrame } = {}
	for _, ring in HaloShow.RINGS do
		table.insert(arch, { domainId = ring, levels = table.create(4, 0.5), accentShares = table.create(4, 0) })
	end
	local show = (
		setmetatable({ Families = { Lasers = false, Loop = false } }, { __index = Kit.ClubLife.Show }) :: unknown
	) :: RaveRigRoom.Show
	local h = RaveRigRoom.new({
		show = show,
		mounts = Plan.CLUB_LASERS,
		centre = Plan.HALO_OUTER,
		rays = Kit.Detail.LASER_BEAMS,
		ovals = { Plan.HALO_OUTER, Plan.HALO_INNER, Plan.CORONA },
		fromSession = true,
	}, function(_reason: string, _detail: string?) end)
	local ctx = ({ state = { L = nil } } :: unknown) :: RaveRigState.State
	RaveRigRoom.step(h, ctx, c, ShowNames.SceneId.Orbit, 0, FRAME, KEY, false, roomFrame({}, {}, arch, true))
	eq(h.lasersOn, false, "switch off: the lasers today's")
	eq(RaveRigRoom.loopOf(h), nil, "switch off: the loop today's")
end)

-- RoomHaze over a bus, with the haze family on
local function hazeOf(bus: RoomHaze.HazeBus): RoomHaze.Handle
	local S = Kit.ClubLife.Show
	local show: RoomHaze.ShowInput = { Families = { Haze = true }, Rooms = S.Rooms, Atmosphere = S.Atmosphere }
	return RoomHaze.new({ show = show, rave = Kit.ClubLife.Rave, plan = Plan, warn = function(_m: string) end }, bus)
end

test(
	"RoomHaze from a fake session frame: the bus haze its samples', its puffs fired once; none with no room",
	function()
		local bus = RaveBuses.new()
		local h = hazeOf(bus)
		local f = roomFrame({ puff("p1", 1) }, {}, {}, true)
		local out: RoomHaze.Frame = {
			puffs = nil,
			hasAtmosphere = false,
			atmosphere = {},
			songTime = 0.5,
			jumped = false,
			calm = false,
			accent = false,
			swell = 0,
		}
		VenueStep.haze(f, out)
		RoomHaze.write(h, out)
		local haze = bus.haze
		assert(haze ~= nil, "no bus haze from the session's frame")
		eq(haze.pit, 0.8, "the pit's density the frame's")
		out.songTime = 1.1
		eq(#RoomHaze.write(h, out), 1, "the puff fired")
		out.songTime = 1.2
		eq(#RoomHaze.write(h, out), 0, "the puff fired again")
		VenueStep.haze(emptyFrame(), out)
		RoomHaze.write(h, out)
		eq(bus.haze, nil, "no room: the bus haze today's")
	end
)

test("RoomHaze from a real session with a room: the bus haze follows the session's frames", function()
	local warnings: { string } = {}
	local session = sessionOf(true, warnings)
	assert(session.prepare(KEY, nil, NORMAL), "prepare failed")
	local h = VenueStep.new(session, TrackData, NORMAL)
	local bus = RaveBuses.new()
	local haze = hazeOf(bus)
	local out: RoomHaze.Frame = {
		puffs = nil,
		hasAtmosphere = false,
		atmosphere = {},
		songTime = 0,
		jumped = false,
		calm = false,
		accent = false,
		swell = 0,
	}
	local hazed = 0
	local t = 0
	while t < TrackData[KEY].duration do
		VenueStep.begin(h, KEY, t, nil, false, nil)
		VenueStep.haze(VenueStep.frame(h), out)
		out.songTime = t
		RoomHaze.write(haze, out)
		if bus.haze ~= nil then
			hazed += 1
		end
		t += 1
	end
	assert(hazed > 0, "the session's frames never gave the bus haze")
end)

-- RoomBlasts on a source, its fired jets' nozzles collected
local function blastsOn(source: RoomBlasts.Source, fired: { string }): RoomBlasts.RoomBlasts
	return RoomBlasts.new({
		show = { Families = { Blasts = true }, Rooms = Kit.ClubLife.Show.Rooms },
		source = source,
		fire = {
			co2Nozzles = function(ids: { string })
				table.insert(fired, table.concat(ids, " "))
			end,
			confetti = function() end,
		},
		warn = function(_m: string) end,
	})
end

test("RoomBlasts on a session source: no events yet is asked again; the jet fires once they come", function()
	local ready = false
	local asked = 0
	local source: RoomBlasts.Source = {
		events = function(_key: string, _rows: RoomBlasts.EventRows): { RoomEvent }?
			asked += 1
			return if ready then { puff("jet", 2) } else nil
		end,
		sceneAt = function(_key: string, _t: number): ShowTypes.SceneId?
			return ShowNames.SceneId.Orbit
		end,
		accept = function(_r: RoomTypes.FlashRequest): boolean
			return true
		end,
	}
	local fired: { string } = {}
	local blasts = blastsOn(source, fired)
	local frame: RoomBlasts.Frame =
		{ trackKey = KEY, songTime = 0, discontinuity = true, reduceMotion = false, eventNight = false }
	blasts.step(frame)
	frame.discontinuity = false
	frame.songTime = 0.5
	blasts.step(frame)
	eq(asked, 2, "asked each frame while none")
	ready = true
	for t = 1, 3, 0.5 do
		frame.songTime = t
		blasts.step(frame)
	end
	eq(asked, 3, "asked once more, then kept")
	eq(#fired, 1, "the jet fired once")
	eq(fired[1], "n1", "the jet's nozzles")
end)

test("RoomBlasts on a real session's blastsSource: jets fire from the session's compiled room", function()
	-- the first logged track whose room has events (a probe session's)
	local probe = sessionOf(true, {})
	local key: string? = nil
	for _, k in trackKeys do
		probe.prepare(k, nil, NORMAL)
		local pt = probe.trackOf(k)
		local pr = if pt ~= nil then pt.room else nil
		if key == nil and pr ~= nil and #pr.events > 0 then
			key = k
		end
	end
	assert(key ~= nil, "no logged track's room has events")
	local eventKey = key :: string
	local warnings: { string } = {}
	local session = sessionOf(true, warnings)
	local fired: { string } = {}
	local blasts = blastsOn(session.blastsSource(), fired)
	local frame: RoomBlasts.Frame =
		{ trackKey = eventKey, songTime = 0, discontinuity = true, reduceMotion = false, eventNight = true }
	-- before the session compiles the track: today's path, the source asked again
	eq(blasts.step(frame), RoomBlasts.Mode.Today, "before the compile")
	assert(session.prepare(eventKey, nil, NORMAL), "prepare failed")
	local t, shows = 0, 0
	frame.discontinuity = false
	-- the rig session steps the session each frame (its flash plan's verdicts are the playing track's)
	local input: VenueShow.Input = { trackKey = eventKey, songTime = 0, comfort = NORMAL, jumped = false }
	while t < TrackData[eventKey].duration do
		frame.songTime, input.songTime = t, t
		session.step(input)
		if blasts.step(frame) == RoomBlasts.Mode.Show then
			shows += 1
		end
		t += FRAME * 6
	end
	assert(shows > 0, "the session's source never drove the blasts")
	local track = session.trackOf(eventKey)
	local room = if track ~= nil then track.room else nil
	assert(room ~= nil, "no room compiled")
	local jets = 0
	for _, e in room.events do
		if e.family == RoomNames.EventFamily.Jets then
			jets += 1
		end
	end
	assert(jets > 0, "the room has no jets")
	assert(#fired > 0, "the room's jets never fired")
end)

test("RoomBlasts on a session over the stadium's room: a track's jets fire the blasts plan's ids", function()
	local warnings: { string } = {}
	local room = SeoulRoom.build(SeoulPlan, Kit)
	local known: { [string]: boolean } = {}
	for _, id in StadiumBlastsPlan.jetIds(SeoulPlan) do
		known[id] = true
	end
	local fired: { string } = {}
	for _, key in Kit.Sound.Party.Hanmadang do
		local deps = depsOf(true, warnings)
		deps.room = room
		local session = VenueShow.new(deps)
		assert(session.prepare(key, nil, NORMAL), key .. ": prepare failed")
		local track = session.trackOf(key)
		local compiled = if track ~= nil then track.room else nil
		assert(compiled ~= nil, key .. ": no room")
		local blasts = blastsOn(session.blastsSource(), fired)
		local frame: RoomBlasts.Frame =
			{ trackKey = key, songTime = 0, discontinuity = true, reduceMotion = false, eventNight = false }
		local input: VenueShow.Input = { trackKey = key, songTime = 0, comfort = NORMAL, jumped = false }
		local firstJet: number? = nil
		for _, e in compiled.events do
			if e.family == RoomNames.EventFamily.Jets and firstJet == nil then
				firstJet = e.time
			end
		end
		if firstJet ~= nil then
			local t = math.max(0, firstJet - FRAME)
			local last = firstJet + 2
			while t < last do
				frame.songTime, input.songTime = t, t
				session.step(input)
				blasts.step(frame)
				frame.discontinuity = false
				t += FRAME
			end
			if #fired > 0 then
				break
			end
		end
	end
	assert(#fired > 0, "no stadium track's jets fired")
	-- blastsOn joins one call's ids with a space
	for _, ids in fired do
		for _, id in string.split(ids, " ") do
			eq(known[id], true, "a fired id: " .. id)
		end
	end
end)

test(
	"the session's scene with no room: the plan's, a listed forced scene, an unlisted one the plan warned once",
	function()
		local warnings: { string } = {}
		local session = sessionOf(false, warnings)
		eq(session.sceneAt(KEY, 10, nil), nil, "before the compile")
		assert(session.prepare(KEY, nil, NORMAL), "prepare failed")
		local track = session.trackOf(KEY)
		assert(track ~= nil and track.heads ~= nil, "no heads compiled")
		local seen = 0
		local duration = TrackData[KEY].duration
		for t = 0, duration, 2 do
			local scene = session.sceneAt(KEY, t, nil)
			if scene ~= nil then
				seen += 1
			end
			eq(session.blastsSource().sceneAt(KEY, t), scene, "the blasts' scene at " .. t)
		end
		assert(seen > 0, "no scene on the heads' plan with no room")
		local listed: ShowTypes.SceneId? = nil
		for id: ShowTypes.SceneId in track.scenes do
			if id ~= ShowNames.SceneId.Baseline then
				listed = id
			end
		end
		assert(listed ~= nil, "the track lists no scene")
		eq(session.sceneAt(KEY, duration / 2, listed), listed, "a listed forced scene")
		local unlisted: ShowTypes.SceneId? = nil
		for _, id: ShowTypes.SceneId in (ShowNames.SceneId :: unknown) :: { [string]: ShowTypes.SceneId } do
			if track.scenes[id] == nil then
				unlisted = id
			end
		end
		if unlisted ~= nil then
			eq(session.sceneAt(KEY, duration / 2, unlisted), session.sceneAt(KEY, duration / 2, nil), "an unlisted one")
			local input: VenueShow.Input =
				{ trackKey = KEY, songTime = duration / 2, comfort = NORMAL, jumped = false, scene = unlisted }
			local before = #warnings
			session.step(input)
			session.step(input)
			eq(#warnings, before + 1, "an unlisted forced scene warned once")
			eq(session.step(input).headCount, #MANIFEST.fixtures, "the heads on the plan")
		end
	end
)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("venue_wire: " .. table.concat(failed, ", "))
end
