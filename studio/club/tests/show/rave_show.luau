--!strict
-- Offline tests for ECLIPSE's heads through the show core (studio/club/client/RaveShow.luau) on the real Plan, Kit and
-- Show/TrackData, its frames the venue show session's (VenueShow, stepped through VenueStep as RaveRig does), filling a
-- plain table shaped as RaveBus: on a sample of the logged tracks (fixtures/sampletracks.luau), at sampled song times and inside every cue of its plan, every
-- head gets a finite world aim on its target floor (the pit's, or a VIP head's blend to its ledge's under BASELINE)
-- within Kit.Light.ClubHead.Range of its fixture's position, its level the core's intensity and its white the core's
-- colour or the reader's, blend 1, speed the largest share any intent asks for times Kit.ClubLife.Rave.Cones.MomentSpeed
-- (the manifest's caps over ClubRig's own), accel MomentAccel in radians in every phrase but BASELINE and nil there,
-- and no aim point kept at Throw; under reduce motion accel nil and speed at most CalmShare; a pit beyond Throw keeps
-- every point at Throw, counted each frame and warned once a head with the Beyond case's warning; ontoFloor gives nil
-- on a hit (the point on the plane, along the beam) and Rising, Above or Beyond for a miss, p untouched; the session
-- forced to BASELINE over the sampled tracks (a SWEEP_STEP grid to SWEEP_PAST past each end) keeps a point at Throw
-- only inside the song and only in the Beyond case; a forcing value runs that scene (every scene) on the track's show,
-- and an unknown one keeps the plan with one warning; a head the reader doesn't know is left alone; a cold logged
-- track prepares lazily and fills; no track, a refused track (no data, its length not finite: warned once for its missing data and once
-- refused) and an interim track whose length isn't known each return a reason and leave the
-- bus untouched; two fixtures sharing an id fail new and baselineSource with one warning each, and a manifest with no
-- floor zone (no root surface) fails new with one; ECLIPSE's BASELINE source reads head N for fixture N, the head its
-- bindingKey names; EclipseShow.floorZone is ECLIPSE's pit and the stadium's floor, and BASELINE's scan runs over it;
-- the stadium (SeoulManifest over the real SeoulShowPlan) runs RaveRigVenue.start's pure steps: its BASELINE source and
-- its venue session on ECLIPSE's Show compile every logged track, and forced BASELINE gives every head a finite aim
-- within its limits and an intensity in [0, 1], its head's level read, with no warning; the heads compile
-- once per track however many frames fill (Kit's Planner read once per compile); a logged track's heads' cue list is
-- its builder's, made once (a nil answer too), and none without it; through RaveShow.trackCues with
-- Kit.ClubLife.Show.Cues (RaveRig's wiring) every ECLIPSE track (its Kit.ShowVenues entry's club and hard sets,
-- VenueLists.keys over VenueNames.Default's venue alone) gets a list with drops and at least one peak (one line per
-- track gives its drop, peak, break, build and burst counts), and a report with a reason gives nil (the Kit cue
-- map) with one warning naming RaveShow. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/rave_show.luau kit studio/npc/tests/kit.luau studio/club/client/VenueShow.luau studio/club/client/VenueTrack.luau studio/club/client/Show/ShowCore.luau studio/club/client/Show/ShowCompile.luau studio/club/client/EclipseShow.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit behind those stubs and gives back studio/build/Plan.luau. The other sources load the real compile path through
-- prepared_parity_probe, whose scene memo (its contract) shares each distinct scene context's first family.prepareData
-- across every test's sessions and adapters. It prints one line per test and ends with the totals; it exits with an
-- error when a test fails.
local RaveShow = require("../../client/RaveShow")
local EclipseShow = require("../../client/EclipseShow")
local EclipseManifest = require("../../client/EclipseManifest")
local SeoulManifest = require("../../client/SeoulManifest")
local SeoulShowPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local Names = require("../../client/EclipseShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")
local ShowNames = require("../../client/Show/ShowNames")
local SampleTracks = require("./fixtures/sampletracks")
local TrackData = require("../../client/Show/TrackData")
local ClubRave = require("../../client/ClubRave")
local ClubCues = require("../../client/ClubCues")
local ClubWarn = require("../../client/ClubWarn")
local BaselineScan = require("../../client/Show/BaselineScan")
local BeatMap = require("../../client/Show/BeatMap")
local VenueShow = require("../../client/VenueShow")
local VenueStep = require("../../client/VenueStep")
local VenueLists = require("../../client/VenueLists")
local VenueNames = require("../../client/VenueNames")
local Probe = require("./prepared_parity_probe")
local kitSrc, stubsHostSrc, venueSrc, trackSrc, coreSrc, compileSrc, eclipseSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)
local compilePath = Probe.new(
	{ venue = venueSrc, track = trackSrc, core = coreSrc, compile = compileSrc, eclipse = eclipseSrc },
	{} :: Probe.SceneMemo
)
local Sessions = compilePath.module
local Adapters = assert(compilePath.eclipse, "rave_show: no EclipseShow source")

type Vec3 = ShowTypes.Vec3
type Bus = RaveShow.Target<Vec3>
type TrackAnalysis = ShowTypes.TrackAnalysis

-- song times sampled on each track: its start, inside and near its end
local SAMPLES = { 0, 0.5, 7.25, 16.05, 33.3, 61, 119.9 }
-- how far past Throw a world aim may sit (rounding)
local TOL = 1e-6
-- a key on neither list, with no tempo and no cue map
local NO_TEMPO_KEY = "RaveShowTestNoTempo"
-- the bus's values before a fill, to see a failed fill leaves them
local BEFORE_LEVEL = 0.37
local BEFORE_SPEED = 0.5
local BEFORE_BLEND = 0.25
-- the share of each score cue's length at which the fill test samples it
local CUE_SHARE = 0.4
-- studs the beam-misses-the-floor test drops the pit by: past Throw below every head
local FAR_BELOW = 1000
-- the forced BASELINE sweep's step and how far past each track's end it runs, in seconds
local SWEEP_STEP = 0.1
local SWEEP_PAST = 5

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

local function finite(x: number): boolean
	return x == x and x ~= math.huge and x ~= -math.huge
end

local manifest = EclipseManifest.build(Plan, Kit)
-- the stadium's heads over its real client data (its Kit.ShowVenues entry's Manifest and Plan)
local STADIUM = SeoulManifest.build(SeoulShowPlan, Kit)
local SHOW = Kit.ClubLife.Show
local comfort: ShowTypes.ComfortPolicy = { flashMaxRate = Kit.Detail.FLASH_CAP_RATE, reduceMotion = false }

-- each fixture's head number, from its bindingKey
local headOf: { number } = {}
for i, f in manifest.fixtures do
	local n = tonumber(string.sub(f.bindingKey, #Names.HeadPrefix + 1))
	assert(n ~= nil, f.bindingKey .. ": no head number")
	headOf[i] = n
end

-- the sample of the logged tracks (SampleTracks), sorted
local keys: { string } = {}
for key in TrackData do
	table.insert(keys, key)
end
table.sort(keys)
assert(#keys > 0, "Show/TrackData holds no track")
keys = SampleTracks.take(keys)

-- ECLIPSE's own tracks, in list order: its Kit.ShowVenues entry's club and hard sets (the venue the heads' rig wires)
local eclipseVenue = Kit.ShowVenues[VenueNames.Default]
assert(eclipseVenue ~= nil, "no Kit.ShowVenues entry " .. VenueNames.Default .. " (VenueNames.Default)")
local eclipseKeys =
	VenueLists.keys({ [VenueNames.Default] = eclipseVenue }, Kit.Sound.Playlists, Kit.Sound.Party, VenueNames.Default)
assert(#eclipseKeys > 0, "ECLIPSE lists no track")

local function newBus(): Bus
	return { heads = {}, aim = {}, headWhite = {} }
end

-- the bus as RaveRig leaves it before a fill: every head's level and white (white on even heads), a speed and a blend
local function prefilled(): Bus
	local bus = newBus()
	for i, n in headOf do
		bus.heads[n] = BEFORE_LEVEL * i / #headOf
		bus.headWhite[n] = n % 2 == 0
	end
	bus.speed, bus.blend = BEFORE_SPEED, BEFORE_BLEND
	return bus
end

local function point(x: number, y: number, z: number): Vec3
	return { x = x, y = y, z = z }
end

-- a scene source with no compiled track, for the tests that never fill
local NO_SCENES: RaveShow.SceneSource = {
	sceneAt = function(_key: string, _t: number, _scene: ShowTypes.SceneId?): ShowTypes.SceneId?
		return nil
	end,
}

-- a RaveShow over a venue session (as RaveRig wires them), both reading the bus's levels, its warnings collected
type Rig = {
	show: RaveShow.RaveShow<Vec3>,
	session: VenueShow.Session,
	stepper: VenueStep.Stepper,
	warnings: { string },
}
type RigOpts = {
	manifest: ShowTypes.Manifest?,
	analyses: { [string]: TrackAnalysis }?,
	forced: (() -> unknown)?,
	cues: RaveShow.CueMaker?,
	kit: typeof(Kit)?,
}
local function rigOf(bus: Bus, opts: RigOpts?): Rig
	local o: RigOpts = if opts ~= nil then opts else {}
	local warnings: { string } = {}
	local function emit(message: string)
		table.insert(warnings, message)
	end
	local m = if o.manifest ~= nil then o.manifest else manifest
	local tracks = if o.analyses ~= nil then o.analyses else TrackData
	local kit = if o.kit ~= nil then o.kit else Kit
	local function levels(n: number): (number?, boolean)
		return bus.heads[n], bus.headWhite[n] == true
	end
	local source = RaveShow.baselineSource(m, levels, emit)
	assert(source ~= nil, "RaveShow.baselineSource failed")
	local session = Sessions.new({
		venueId = Names.Venue,
		show = kit.ClubLife.Show,
		kit = kit,
		manifest = m,
		hardTracks = Kit.Sound.Party.Eclipse,
		tracks = tracks,
		baselineSource = source,
		warn = emit,
	})
	local made = RaveShow.new({
		manifest = m,
		kit = kit,
		tracks = tracks,
		levels = levels,
		point = point,
		capShare = Kit.ClubLife.Rave.Cones.MomentSpeed,
		cues = o.cues,
		forced = o.forced,
		warn = emit,
		scenes = session,
	})
	assert(made.ok, "RaveShow.new failed")
	local stepper = VenueStep.new(session, tracks, { flashMaxRate = comfort.flashMaxRate, reduceMotion = false })
	return { show = made.value, session = session, stepper = stepper, warnings = warnings }
end

-- Explicit preparation for comparisons; the production first frame can also prepare lazily.
local function warm(r: Rig, key: string): boolean
	return r.session.prepare(key, nil, comfort)
end

-- one frame as RaveRig runs it: the session's input, its frame stepped, the heads filled from it
local function fillAt(
	r: Rig,
	bus: Bus,
	key: string?,
	t: number,
	c: ShowTypes.ComfortPolicy,
	duration: number?
): ShowTypes.Reason?
	r.stepper.input.comfort = c
	VenueStep.begin(r.stepper, key, t, duration, false, r.show.forcedScene())
	return r.show.fill(bus, VenueStep.frame(r.stepper), t, c)
end

-- a RaveShow over a venue session, its warnings collected
local function showOf(bus: Bus, analyses: { [string]: TrackAnalysis }?): (Rig, { string })
	local r = rigOf(bus, { analyses = analyses })
	return r, r.warnings
end

-- a copy of the bus's fields, to compare
local function snapshot(bus: Bus): string
	local parts: { string } = {}
	for _, n in headOf do
		local a = bus.aim[n]
		table.insert(
			parts,
			string.format(
				"%d %s %s %s",
				n,
				tostring(bus.heads[n]),
				tostring(bus.headWhite[n]),
				if a ~= nil then string.format("%g,%g,%g", a.x, a.y, a.z) else "-"
			)
		)
	end
	table.insert(parts, string.format("%s %s %s", tostring(bus.speed), tostring(bus.accel), tostring(bus.blend)))
	return table.concat(parts, ";")
end

-- the floor plane head i's aim point sits on at song time t: the pit's, or for a VIP head under BASELINE the pit's
-- blended to its ledge's by the scan's alternate weight
local SCAN = (function(): ShowTypes.BaselineScan
	local scan = EclipseShow.baselineScan(Kit, manifest)
	assert(scan ~= nil, "ECLIPSE: no BASELINE scan")
	return scan
end)()
local ZONES: { [string]: ShowTypes.Zone } = {}
for _, z in manifest.zones do
	ZONES[z.id] = z
end
local function floorY(z: ShowTypes.Zone): number
	return z.center.y - z.halfExtents.y
end
local PIT_FLOOR = floorY(ZONES[Names.Zone.Pit])
local function planeOf(i: number, scene: ShowTypes.SceneId?, t: number): number
	local ledge = SCAN.alternates[manifest.fixtures[i].id]
	if ledge == nil or (scene ~= nil and scene ~= ShowNames.SceneId.Baseline) then
		return PIT_FLOOR
	end
	return PIT_FLOOR + (floorY(ZONES[ledge]) - PIT_FLOOR) * BaselineScan.alternateWeight(SCAN, t)
end

-- song times on a track: SAMPLES, and inside each cue of its planned score
local function timesOf(adapter: EclipseShow.Adapter, key: string): { number }
	local times = table.clone(SAMPLES)
	local prepared = adapter:prepare(key)
	assert(prepared.ok, key .. ": prepare failed")
	local beats = BeatMap.fromAnalysis(TrackData[key])
	assert(beats.ok, key .. ": no beat map")
	for _, cue in prepared.value.score.cues do
		local t0, t1 = BeatMap.timeAt(beats.value, cue.startBeat), BeatMap.timeAt(beats.value, cue.endBeat)
		if t0 ~= nil and t1 ~= nil then
			table.insert(times, t0 + (t1 - t0) * CUE_SHARE)
		end
	end
	return times
end

local function isWhite(c: Vec3): boolean
	return c.x == 1 and c.y == 1 and c.z == 1
end

test(
	"fill: every head aimed on its floor within Range, levels the core's, blend 1, speed the max, accel by scene",
	function()
		for _, key in keys do
			local bus = prefilled()
			local show = showOf(bus)
			assert(warm(show, key), key .. ": warm failed")
			-- the same intents from an adapter with the reader's light, to read what the fill folds into the bus
			local light: ShowTypes.BaselineLight = { intensity = 0 }
			local made = Adapters.new({
				manifest = manifest,
				kit = Kit,
				tracks = TrackData,
				baselineSource = function(id: string, _t: number, _b: number): ShowTypes.BaselineLight
					for i, f in manifest.fixtures do
						if f.id == id then
							light.intensity = bus.heads[headOf[i]]
						end
					end
					return light
				end,
				warn = function(_message: string) end,
			})
			assert(made.ok, "EclipseShow.new failed")
			for _, t in timesOf(made.value, key) do
				local whites: { [number]: boolean } = table.clone(bus.headWhite)
				local out, count = made.value:step(key, t, nil, comfort)
				local scene: ShowTypes.SceneId? = made.value:sceneAt(key, t)
				local reason = fillAt(show, bus, key, t, comfort)
				eq(reason, nil, key .. " at " .. t .. ": reason")
				eq(count, #manifest.fixtures, key .. ": intents")
				eq(show.show.sceneAt(key, t), scene, key .. " at " .. t .. ": scene")
				local fastest: number? = nil
				for i, f in manifest.fixtures do
					local n = headOf[i]
					local what = key .. " at " .. t .. ", " .. f.bindingKey
					local a = bus.aim[n]
					assert(a ~= nil, what .. ": no aim")
					assert(finite(a.x) and finite(a.y) and finite(a.z), what .. ": aim not finite")
					local d = math.sqrt((a.x - f.position.x) ^ 2 + (a.y - f.position.y) ^ 2 + (a.z - f.position.z) ^ 2)
					assert(d <= Kit.Light.ClubHead.Range + TOL, what .. ": aim " .. d .. " from the head, past Range")
					local plane = planeOf(i, scene, t)
					local onFloor = math.abs(a.y - plane) <= TOL
					-- a ledge head in a window between BASELINE and another scene lands on the other of its two floors
					local ledge = SCAN.alternates[f.id]
					if not onFloor and ledge ~= nil then
						onFloor = math.abs(a.y - PIT_FLOOR) <= TOL or math.abs(a.y - floorY(ZONES[ledge])) <= TOL
					end
					assert(onFloor, what .. ": aim at y " .. a.y .. ", its floor " .. plane)
					eq(bus.heads[n], out[i].intensity, what .. ": level")
					local color = out[i].color
					eq(bus.headWhite[n], if color ~= nil then isWhite(color) else whites[n], what .. ": white")
					local share = out[i].speed
					if share ~= nil and (fastest == nil or share > fastest) then
						fastest = share
					end
				end
				local share = if fastest ~= nil then fastest * Kit.ClubLife.Rave.Cones.MomentSpeed else nil
				eq(bus.speed, share, key .. " at " .. t .. ": speed")
				eq(bus.blend, 1, key .. ": blend")
				local moving = scene ~= nil and scene ~= ShowNames.SceneId.Baseline and share ~= nil
				eq(bus.accel, if moving then math.rad(Kit.ClubLife.Rave.Cones.MomentAccel) else nil, key .. ": accel")
			end
			eq(show.show.fallbacks(), 0, key .. ": aim points kept at Throw")
		end
	end
)

test("fill: under reduce motion no accel, and every speed at most CalmShare of the manifest's caps", function()
	local calm: ShowTypes.ComfortPolicy = { flashMaxRate = Kit.Detail.FLASH_CALM_RATE, reduceMotion = true }
	for _, key in keys do
		local bus = prefilled()
		local show = showOf(bus)
		assert(warm(show, key), key .. ": warm failed")
		local adapter = Adapters.new({
			manifest = manifest,
			kit = Kit,
			tracks = TrackData,
			baselineSource = function(_id: string, _t: number, _b: number): ShowTypes.BaselineLight
				return { intensity = 0 }
			end,
			warn = function(_message: string) end,
		})
		assert(adapter.ok, "EclipseShow.new failed")
		for _, t in timesOf(adapter.value, key) do
			eq(fillAt(show, bus, key, t, calm), nil, key .. " at " .. t .. ": reason")
			eq(bus.accel, nil, key .. " at " .. t .. ": accel")
			local speed = bus.speed
			local most = SHOW.CalmShare * Kit.ClubLife.Rave.Cones.MomentSpeed
			assert(speed == nil or speed <= most + TOL, key .. " at " .. t .. ": speed over the calm share")
		end
	end
end)

test("fill: a beam that meets no floor within Throw keeps the Throw point, counted and warned once a head", function()
	-- every floor a head can land on, far below: the pit and the ledge heads' ledges
	local floors: { [string]: boolean } = { [Names.Zone.Pit] = true }
	for _, ledge in SCAN.alternates do
		floors[ledge] = true
	end
	local zones = table.clone(manifest.zones)
	for k, z in zones do
		if floors[z.id] then
			local deep = table.clone(z)
			deep.center = { x = z.center.x, y = z.center.y - FAR_BELOW, z = z.center.z }
			zones[k] = deep
		end
	end
	local deepManifest = table.clone(manifest)
	deepManifest.zones = zones
	local bus = prefilled()
	local show = rigOf(bus, { manifest = deepManifest })
	local warnings = show.warnings
	assert(warm(show, keys[1]), "warm failed")
	for _ = 1, 2 do
		eq(fillAt(show, bus, keys[1], SAMPLES[4], comfort), nil, "reason")
	end
	local aimed = 0
	for i, f in manifest.fixtures do
		local a = bus.aim[headOf[i]]
		if a ~= nil then
			aimed += 1
			local d = math.sqrt((a.x - f.position.x) ^ 2 + (a.y - f.position.y) ^ 2 + (a.z - f.position.z) ^ 2)
			assert(math.abs(d - SHOW.Throw) <= TOL, f.bindingKey .. ": not at Throw")
		end
	end
	assert(aimed > 0, "no head aimed")
	eq(show.show.fallbacks(), 2 * aimed, "fallbacks counted every frame")
	local beyond = "RaveShow: " .. RaveShow.MissWarning[RaveShow.Miss.Beyond]
	local floorWarnings = 0
	for _, w in warnings do
		if string.sub(w, 1, #beyond) == beyond then
			floorWarnings += 1
		end
	end
	eq(floorWarnings, aimed, "one Beyond warning a head")
end)

test("ontoFloor: a hit lands on the plane along the beam; a miss names its case and leaves the point", function()
	local origin = point(0, 10, 0)
	local hit = point(30, -20, 0)
	eq(RaveShow.ontoFloor(origin, hit, 0), nil, "hit")
	assert(math.abs(hit.x - 10) <= TOL and hit.y == 0 and hit.z == 0, "hit point on the plane along the beam")
	local edge = point(30, -20, 0)
	eq(RaveShow.ontoFloor(origin, edge, -20), nil, "the plane at the Throw point")
	local cases: { { p: Vec3, floor: number, miss: RaveShow.Miss } } = {
		{ p = point(30, 10, 0), floor = 0, miss = RaveShow.Miss.Rising },
		{ p = point(30, 40, 0), floor = 0, miss = RaveShow.Miss.Rising },
		{ p = point(30, -20, 0), floor = 10, miss = RaveShow.Miss.Above },
		{ p = point(30, -20, 0), floor = 15, miss = RaveShow.Miss.Above },
		{ p = point(30, -20, 0), floor = -20.5, miss = RaveShow.Miss.Beyond },
	}
	for k, c in cases do
		local x, y, z = c.p.x, c.p.y, c.p.z
		eq(RaveShow.ontoFloor(origin, c.p, c.floor), c.miss, "case " .. k)
		assert(c.p.x == x and c.p.y == y and c.p.z == z, "case " .. k .. ": the point moved")
		assert(RaveShow.MissWarning[c.miss] ~= nil, "case " .. k .. ": no warning")
	end
end)

test("forced BASELINE on every track: a point kept at Throw is the Beyond case and inside the song", function()
	local beyond = "RaveShow: " .. RaveShow.MissWarning[RaveShow.Miss.Beyond]
	for _, key in keys do
		local bus = prefilled()
		local r = rigOf(bus, {
			forced = function(): unknown
				return ShowNames.SceneId.Baseline
			end,
		})
		assert(warm(r, key), key .. ": warm failed")
		local show = r.show
		local duration = TrackData[key].duration
		local steps = math.floor((duration + SWEEP_PAST) / SWEEP_STEP)
		for k = 0, steps do
			local t = k * SWEEP_STEP
			local before = show.fallbacks()
			eq(fillAt(r, bus, key, t, comfort), nil, key .. " at " .. t .. ": reason")
			assert(t <= duration or show.fallbacks() == before, key .. " at " .. t .. ": kept at Throw past the end")
		end
		for _, w in r.warnings do
			assert(string.sub(w, 1, #beyond) == beyond, key .. ": a warning not the Beyond case: " .. w)
		end
		print(string.format("  %s: %d kept at Throw (Beyond), %d warnings", key, show.fallbacks(), #r.warnings))
	end
end)

test(
	"forced: the forcing value runs that scene (every scene) on the track's show; none or an unknown value keeps the plan, warned once",
	function()
		local key = keys[1]
		local value: unknown = nil
		local bus = prefilled()
		local r = rigOf(bus, {
			forced = function(): unknown
				return value
			end,
		})
		local warnings = r.warnings
		local show = r.show
		assert(warm(r, key), "warm failed")
		eq(show.forcedScene(), nil, "unset")
		-- every scene, BASELINE last
		local forcedScenes: { ShowTypes.SceneId } = {}
		for _, name in Kit.ClubLife.Show.Scenes do
			local id: ShowTypes.SceneId = (ShowNames.SceneId :: { [string]: ShowTypes.SceneId })[name]
			if id ~= ShowNames.SceneId.Baseline then
				table.insert(forcedScenes, id)
			end
		end
		table.insert(forcedScenes, ShowNames.SceneId.Baseline)
		for _, scene in forcedScenes do
			value = scene
			eq(show.forcedScene(), scene, scene .. ": forcedScene")
			for _, t in SAMPLES do
				eq(fillAt(r, bus, key, t, comfort), nil, scene .. " at " .. t .. ": reason")
				if t >= SAMPLES[4] then
					eq(show.sceneAt(key, t), scene, scene .. " at " .. t .. ": scene")
					local moving = scene ~= ShowNames.SceneId.Baseline and bus.speed ~= nil
					eq(
						bus.accel,
						if moving then math.rad(Kit.ClubLife.Rave.Cones.MomentAccel) else nil,
						scene .. ": accel"
					)
				end
			end
		end
		eq(#warnings, 0, "warnings while forced")
		value = "NotAScene"
		eq(show.forcedScene(), nil, "an unknown value")
		eq(fillAt(r, bus, key, SAMPLES[4], comfort), nil, "unknown: reason")
		eq(show.forcedScene(), nil, "an unknown value again")
		eq(#warnings, 1, "one warning for an unknown value")
	end
)

test("fill: a head the reader doesn't know is left alone", function()
	local bus = prefilled()
	local gone = headOf[1]
	bus.heads[gone], bus.headWhite[gone] = nil, nil
	local show = showOf(bus)
	assert(warm(show, keys[1]), "warm failed")
	eq(fillAt(show, bus, keys[1], SAMPLES[3], comfort), nil, "reason")
	eq(bus.aim[gone], nil, "an unknown head aimed")
	eq(bus.heads[gone], nil, "an unknown head lit")
	assert(bus.aim[headOf[2]] ~= nil, "a known head not aimed")
end)

test("fill: a cold logged track prepares lazily and fills the bus", function()
	local bus = prefilled()
	local rig = showOf(bus)
	local before = snapshot(bus)
	eq(rig.session.trackOf(keys[1]), nil, "cold track")
	eq(fillAt(rig, bus, keys[1], SAMPLES[3], comfort), nil, "lazy first fill reason")
	local track = rig.session.trackOf(keys[1])
	assert(track ~= nil and track.heads ~= nil, "lazy first fill did not prepare heads")
	assert(snapshot(bus) ~= before, "lazy first fill left the bus unchanged")
	eq(fillAt(rig, bus, keys[1], SAMPLES[4], comfort), nil, "cached fill reason")
	eq(rig.session.trackOf(keys[1]), track, "cached track reused")
end)

test("fill: a failing step leaves the bus untouched and returns a reason", function()
	-- No music gives a real empty session frame and must preserve every bus field.
	local bus = prefilled()
	local show, warnings = showOf(bus)
	local before = snapshot(bus)
	eq(fillAt(show, bus, nil, SAMPLES[3], comfort), ShowNames.Reason.Unknown, "no track: reason")
	eq(snapshot(bus), before, "no track: the bus")
	-- a track with no data whose length isn't finite: refused, warned once for its missing data and once refused
	local refused = fillAt(show, bus, NO_TEMPO_KEY, SAMPLES[3], comfort, math.huge)
	assert(refused ~= nil, "an infinite length: no reason")
	eq(snapshot(bus), before, "an infinite length: the bus")
	eq(#warnings, 2, "an infinite length: warnings: " .. table.concat(warnings, " | "))
	fillAt(show, bus, NO_TEMPO_KEY, SAMPLES[4], comfort, math.huge)
	eq(#warnings, 2, "an infinite length: warned again")
	-- an interim track (a logged one's analysis left out) before its length is known
	local analyses = table.clone(TrackData)
	analyses[keys[1]] = nil
	local interim = showOf(bus, analyses)
	eq(fillAt(interim, bus, keys[1], SAMPLES[3], comfort), ShowNames.Reason.Unknown, "no length: reason")
	eq(snapshot(bus), before, "no length: the bus")
end)

-- a copy of the ECLIPSE manifest with its own fixtures and zones
local function manifestWith(fixtures: { ShowTypes.Fixture }, zones: { ShowTypes.Zone }): ShowTypes.Manifest
	return {
		schemaVersion = manifest.schemaVersion,
		venueId = manifest.venueId,
		revision = manifest.revision,
		units = manifest.units,
		fixtures = fixtures,
		zones = zones,
	}
end

-- RaveShow.new over m, its warnings collected
local function newOver(m: ShowTypes.Manifest, warnings: { string }): ShowTypes.Outcome<RaveShow.RaveShow<Vec3>>
	return RaveShow.new({
		manifest = m,
		kit = Kit,
		tracks = TrackData,
		levels = function(_n: number): (number?, boolean)
			return nil, false
		end,
		point = point,
		capShare = Kit.ClubLife.Rave.Cones.MomentSpeed,
		warn = function(message: string)
			table.insert(warnings, message)
		end,
		scenes = NO_SCENES,
	})
end

test("new and baselineSource: two fixtures sharing an id fail with one warning each", function()
	local fixtures = table.clone(manifest.fixtures)
	local twin = table.clone(fixtures[2])
	twin.id = fixtures[1].id
	fixtures[2] = twin
	local shared = manifestWith(fixtures, manifest.zones)
	local warnings: { string } = {}
	local made = newOver(shared, warnings)
	assert(not made.ok, "new took two fixtures with one id")
	eq(made.reason, ShowNames.Reason.InvalidInput, "reason")
	eq(#warnings, 1, "warnings")
	local source = RaveShow.baselineSource(shared, function(_n: number): (number?, boolean)
		return nil, false
	end, function(message: string)
		table.insert(warnings, message)
	end)
	eq(source, nil, "a BASELINE source for two fixtures with one id")
	eq(#warnings, 2, "warnings with the source")
end)

test("new: a manifest with no floor zone (no root surface) fails with one warning", function()
	local zones: { ShowTypes.Zone } = {}
	for _, z in manifest.zones do
		if z.topology ~= ShowNames.Topology.Surface then
			table.insert(zones, z)
		end
	end
	local warnings: { string } = {}
	local made = newOver(manifestWith(manifest.fixtures, zones), warnings)
	assert(not made.ok, "new took a manifest with no floor zone")
	eq(made.reason, ShowNames.Reason.InvalidInput, "reason")
	eq(#warnings, 1, "warnings")
end)

test("baselineSource: ECLIPSE's head N is its fixture N, the head its bindingKey names (Head_N)", function()
	-- a reader whose level names the head it was asked for, white on even heads
	local function levels(n: number): (number?, boolean)
		return n / (#manifest.fixtures + 1), n % 2 == 0
	end
	local source = RaveShow.baselineSource(manifest, levels, function(message: string)
		error("warned: " .. message)
	end)
	assert(source ~= nil, "no BASELINE source")
	for i, f in manifest.fixtures do
		eq(headOf[i], i, f.bindingKey .. ": its head number is not its place")
		local n = headOf[i]
		local level, white = levels(n)
		local light = source(f.id, 0, 0)
		eq(light.intensity, level, f.bindingKey .. ": intensity")
		eq(light.color ~= nil, white, f.bindingKey .. ": white")
	end
end)

test("floorZone: ECLIPSE's is its pit, the stadium's its floor; the BASELINE scan runs over it", function()
	local pit = EclipseShow.floorZone(manifest)
	assert(pit ~= nil, "ECLIPSE: no floor zone")
	eq(pit.id, Names.Zone.Pit, "ECLIPSE's floor zone")
	eq(SCAN.zoneId, Names.Zone.Pit, "ECLIPSE's scan zone")
	local floor = EclipseShow.floorZone(STADIUM)
	assert(floor ~= nil, "the stadium: no floor zone")
	eq(floor.id, SeoulShowPlan.Production.Names.Zone.Floor, "the stadium's floor zone")
	local scan = EclipseShow.baselineScan(Kit, STADIUM)
	assert(scan ~= nil, "the stadium: no BASELINE scan")
	eq(scan.zoneId, floor.id, "the stadium's scan zone")
	eq(EclipseShow.floorZone(manifestWith(manifest.fixtures, {})), nil, "a manifest with no zones")
end)

-- RaveRigVenue's BASELINE speed share scale for a Manifest module with no speedScale (SeoulManifest): its caps are its
-- renderer's own
local OWN_CAPS = 1
-- a frame's input at song time t on track key, forced to BASELINE
local function baselineAt(key: string, t: number): VenueShow.Input
	return { trackKey = key, songTime = t, comfort = comfort, jumped = false, scene = ShowNames.SceneId.Baseline }
end

-- the stadium's venue session as RaveRigVenue.start makes it, on ECLIPSE's Show (answer 143), its warnings collected
local function stadiumSession(
	source: ShowTypes.BaselineSource,
	speedScale: number?,
	warnings: { string }
): VenueShow.Session
	return Sessions.new({
		venueId = STADIUM.venueId,
		show = SHOW,
		kit = Kit,
		manifest = STADIUM,
		hardTracks = Kit.Sound.Party[Kit.ShowVenues.hanmadang.Lists.Hard],
		tracks = TrackData,
		baselineSource = source,
		speedScale = speedScale,
		warn = function(message: string)
			table.insert(warnings, message)
		end,
	})
end

-- a BASELINE source that lights nothing
local function dark(_id: string, _t: number, _b: number): ShowTypes.BaselineLight
	return { intensity = 0 }
end

test("the stadium: its venue session starts over SeoulShowPlan; every head's BASELINE intent valid", function()
	-- RaveRigVenue.start's pure steps in its order (its Instances, workspace and task.defer stay out): the
	-- venue's manifest, the BASELINE source over the bus's head levels, the session on ECLIPSE's Show (answer 143)
	local fixtures = STADIUM.fixtures
	local bus = newBus()
	for i in fixtures do
		bus.heads[i] = i / (#fixtures + 1)
		bus.headWhite[i] = i % 2 == 0
	end
	local read: { [number]: boolean } = {}
	local warnings: { string } = {}
	local source = RaveShow.baselineSource(STADIUM, function(n: number): (number?, boolean)
		read[n] = true
		return bus.heads[n], bus.headWhite[n] == true
	end, function(message: string)
		table.insert(warnings, message)
	end)
	assert(source ~= nil, "no BASELINE source: " .. table.concat(warnings, " | "))
	local session = stadiumSession(source, OWN_CAPS, warnings)
	for _, key in keys do
		assert(session.prepare(key, nil, comfort), key .. ": prepare failed: " .. table.concat(warnings, " | "))
		local track = session.trackOf(key)
		assert(track ~= nil and track.heads ~= nil, key .. ": no heads' show: " .. table.concat(warnings, " | "))
		for _, t in SAMPLES do
			table.clear(read)
			local frame = session.step(baselineAt(key, t))
			eq(frame.headCount, #fixtures, key .. " at " .. t .. ": heads")
			for i, f in fixtures do
				local what = key .. " at " .. t .. ", " .. f.id
				local intent, lim = frame.heads[i], f.limits
				assert(lim ~= nil, what .. ": no limits")
				local pan, tilt = intent.pan, intent.tilt
				assert(pan ~= nil and tilt ~= nil and finite(pan) and finite(tilt), what .. ": no finite aim")
				assert(pan >= lim.panMin - TOL and pan <= lim.panMax + TOL, what .. ": pan past its limits")
				assert(tilt >= lim.tiltMin - TOL and tilt <= lim.tiltMax + TOL, what .. ": tilt past its limits")
				local level = intent.intensity
				assert(finite(level) and level >= 0 and level <= 1, what .. ": intensity " .. level)
				assert(read[i] == true, what .. ": its head's level was never read")
			end
		end
	end
	eq(#warnings, 0, "warnings: " .. table.concat(warnings, " | "))
end)

test("speedScale: the stadium's BASELINE runs at its own caps; ECLIPSE's venue scale is its adapter's own", function()
	local key = keys[1]
	local scale = EclipseManifest.speedScale(Kit.ClubLife.Rave.Cones)
	eq(scale, 1 / Kit.ClubLife.Rave.Cones.MomentSpeed, "ECLIPSE's scale")
	-- the stadium at its own caps against the same session on the adapter's (ECLIPSE's) scale
	local warnings: { string } = {}
	local own, eclipse = stadiumSession(dark, OWN_CAPS, warnings), stadiumSession(dark, nil, warnings)
	assert(own.prepare(key, nil, comfort) and eclipse.prepare(key, nil, comfort), key .. ": prepare failed")
	local ownTrack, eclipseTrack = own.trackOf(key), eclipse.trackOf(key)
	local ownConfig = if ownTrack ~= nil then ownTrack.config else nil
	local eclipseConfig = if eclipseTrack ~= nil then eclipseTrack.config else nil
	assert(ownConfig ~= nil and eclipseConfig ~= nil, key .. ": no config")
	eq(ownConfig.baselineScan.speedScale, OWN_CAPS, "the stadium's scan scale")
	eq(eclipseConfig.baselineScan.speedScale, scale, "the adapter's scan scale")
	local moving = 0
	for _, t in SAMPLES do
		local a = own.step(baselineAt(key, t))
		local ownSpeeds: { number? } = {}
		for i = 1, a.headCount do
			ownSpeeds[i] = a.heads[i].speed
		end
		local b = eclipse.step(baselineAt(key, t))
		for i = 1, b.headCount do
			local mine, theirs = ownSpeeds[i], b.heads[i].speed
			if mine ~= nil and theirs ~= nil then
				moving += 1
				assert(math.abs(mine * scale - theirs) <= TOL, key .. " at " .. t .. ": head " .. i .. "'s speed share")
			end
		end
	end
	assert(moving > 0, "no BASELINE head asked for a speed")
	-- ECLIPSE's session given its venue scale (RaveRigVenue's) steps exactly as one with none
	local function eclipseSession(speedScale: number?): VenueShow.Session
		return Sessions.new({
			venueId = Names.Venue,
			show = SHOW,
			kit = Kit,
			manifest = manifest,
			hardTracks = Kit.Sound.Party.Eclipse,
			tracks = TrackData,
			baselineSource = dark,
			speedScale = speedScale,
			warn = function(message: string)
				table.insert(warnings, message)
			end,
		})
	end
	local function line(h: ShowTypes.FixtureIntent): string
		return string.format("%s %s %s %s", tostring(h.pan), tostring(h.tilt), tostring(h.intensity), tostring(h.speed))
	end
	local plainSession, scaledSession = eclipseSession(nil), eclipseSession(scale)
	for _, t in SAMPLES do
		local a = plainSession.step(baselineAt(key, t))
		local snap: { string } = {}
		for i = 1, a.headCount do
			snap[i] = line(a.heads[i])
		end
		local b = scaledSession.step(baselineAt(key, t))
		eq(b.headCount, a.headCount, "ECLIPSE at " .. t .. ": heads")
		assert(b.headCount > 0, "ECLIPSE at " .. t .. ": no heads")
		for i = 1, b.headCount do
			eq(line(b.heads[i]), snap[i], "ECLIPSE at " .. t .. ": head " .. i)
		end
	end
	eq(#warnings, 0, "warnings: " .. table.concat(warnings, " | "))
end)

test("compile once: the heads compile once per track (the session's), however many frames fill", function()
	-- Kit's Planner.RareBudget is read once per heads' compile (EclipseShow.config), counted through a Kit view
	local compiles = 0
	local planner = setmetatable({}, {
		__index = function(_: unknown, k: string): unknown
			if k == "RareBudget" then
				compiles += 1
			end
			return (SHOW.Planner :: { [string]: unknown })[k]
		end,
	})
	local show = setmetatable({ Planner = planner }, { __index = SHOW })
	local life = setmetatable({ Show = show }, { __index = Kit.ClubLife })
	local kit = (setmetatable({ ClubLife = life }, { __index = Kit }) :: unknown) :: typeof(Kit)
	local bus = prefilled()
	local r = rigOf(bus, { kit = kit })
	for _, key in keys do
		assert(warm(r, key), key .. ": warm failed")
	end
	eq(compiles, #keys, "compiles at the warm-up")
	local frames = 0
	for _, key in keys do
		for _, t in SAMPLES do
			eq(fillAt(r, bus, key, t, comfort), nil, key .. " at " .. t .. ": reason")
			-- a second reader in the same frame takes the same frame, no second step
			eq(VenueStep.frame(r.stepper), VenueStep.frame(r.stepper), "the frame's record")
			frames += 1
		end
	end
	assert(frames > #keys, "too few frames")
	eq(compiles, #keys, "compiles after every frame filled")
end)

test(
	"cuesOf: a logged track's cue list made once from its analysis; none without the builder or the analysis",
	function()
		local bus = prefilled()
		local plain = showOf(bus)
		eq(plain.show.cuesOf(keys[1]), nil, "a list with no builder")
		local calls, emptyCalls = 0, 0
		local list: { ClubRave.Cue } = { { t = 0, kind = ClubCues.KIND.drop } }
		local made = RaveShow.new({
			manifest = manifest,
			kit = Kit,
			tracks = TrackData,
			levels = function(_n: number): (number?, boolean)
				return nil, false
			end,
			point = point,
			capShare = Kit.ClubLife.Rave.Cones.MomentSpeed,
			cues = function(trackKey: string, analysis: TrackAnalysis): { ClubRave.Cue }?
				eq(analysis, TrackData[trackKey], "the analysis passed")
				if trackKey ~= keys[1] then
					emptyCalls += 1
					return nil
				end
				calls += 1
				return list
			end,
			warn = function(_message: string) end,
			scenes = NO_SCENES,
		})
		assert(made.ok, "RaveShow.new failed")
		eq(made.value.cuesOf(keys[1]), list, "the logged track's list")
		eq(made.value.cuesOf(keys[1]), list, "the list again")
		eq(calls, 1, "the builder's calls")
		eq(made.value.cuesOf(NO_TEMPO_KEY), nil, "a list for a track with no analysis")
		if #keys > 1 then
			eq(made.value.cuesOf(keys[2]), nil, "a nil answer's list")
			eq(made.value.cuesOf(keys[2]), nil, "a nil answer's list again")
			eq(emptyCalls, 1, "the builder's calls for a nil answer")
		end
	end
)

-- a RaveShow with RaveRig's cue wiring (RaveShow.trackCues over cueKit), its warnings collected
local function wiredOf(cueKit: RaveShow.CueKit): (RaveShow.RaveShow<Vec3>, { string })
	local warnings: { string } = {}
	local function emit(message: string)
		table.insert(warnings, message)
	end
	local made = RaveShow.new({
		manifest = manifest,
		kit = Kit,
		tracks = TrackData,
		levels = function(_n: number): (number?, boolean)
			return nil, false
		end,
		point = point,
		capShare = Kit.ClubLife.Rave.Cones.MomentSpeed,
		cues = RaveShow.trackCues(cueKit, ClubWarn.new("RaveShow", emit)),
		warn = emit,
		scenes = NO_SCENES,
	})
	assert(made.ok, "RaveShow.new failed")
	return made.value, warnings
end

test("trackCues: every ECLIPSE track's heads' list through RaveRig's wiring has drops and a peak", function()
	local show = wiredOf(SHOW.Cues)
	for _, key in eclipseKeys do
		local list = show.cuesOf(key)
		assert(list ~= nil, key .. ": no list")
		local count: { [string]: number } = {}
		for kind in ClubCues.KINDS do
			count[kind] = 0
		end
		local peaks, last = 0, -math.huge
		for _, cue in list do
			assert(ClubCues.KINDS[cue.kind] ~= nil, key .. ": a cue of kind " .. tostring(cue.kind))
			assert(cue.t >= last, key .. ": cues out of order")
			last = cue.t
			count[cue.kind] += 1
			if cue.peak == true then
				eq(cue.kind, ClubCues.KIND.drop, key .. ": a peak's kind")
				peaks += 1
			end
		end
		local K = ClubCues.KIND
		assert(count[K.drop] > 0, key .. ": no drop")
		assert(peaks >= 1 and peaks <= Kit.ClubLife.CuePeaks, key .. ": peaks " .. peaks)
		eq(show.cuesOf(key), list, key .. ": the list again")
		print(
			string.format(
				"      %s: %d drops, %d peaks, %d breaks, %d builds, %d bursts",
				key,
				count[K.drop],
				peaks,
				count[K["break"]],
				count[K.build],
				count[K.burst]
			)
		)
	end
end)

test("trackCues: a report with a reason gives nil (the Kit cue map), warned once naming RaveShow", function()
	local spoiled = table.clone(SHOW.Cues)
	spoiled.BurstWindow = 0
	local show, warnings = wiredOf(spoiled)
	eq(show.cuesOf(keys[1]), nil, "a list from a failing report")
	eq(show.cuesOf(keys[1]), nil, "a list again")
	eq(#warnings, 1, "warnings")
	eq(string.sub(warnings[1], 1, #"RaveShow: "), "RaveShow: ", "the warning's module")
	assert(string.find(warnings[1], keys[1], 1, true) ~= nil, "the warning names no track")
	assert(string.find(warnings[1], ShowNames.Reason.InvalidInput, 1, true) ~= nil, "the warning names no reason")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("rave_show: " .. table.concat(failed, ", "))
end
