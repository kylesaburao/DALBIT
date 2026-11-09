--!strict
-- Offline tests for the Seoul 2100 stadium's room builder (studio/club/client/SeoulRoom.luau) on the real generated
-- data, studio/services/ReplicatedStorage/DalbitShared/SeoulShowPlan.luau, and the house Kit: one projector per laser
-- row with the row's binding key, the data's beam count, its azimuth's share of a turn and its half of the bowl;
-- the ArchDomains rows then the Towers.ArchDomains rows as domains, then the bars' ring and the reveals' last, the rows'
-- and the bars' ranks and senses unchanged by them; the fixtures (one RoomLed fixture per domain, each bar's BindingKey its
-- azimuth-order sample); the keys (each reveal's BindingKey its azimuth-order sample, the washes' and the cabinets'); every
-- scene's arch row moving RoomLed's levels for the rig's, the bars' and the reveals' domains on a real session's frames; a
-- forced scene reaching the frame's room row and clearing back to the plan; the strips' level passing the knee at a real
-- track's biggest energy, which itself never does; the blasts' emitters (StadiumBlastsPlan) and no haze zones; every
-- Kit-sourced value (the rows but their lasers, semantic, flash, beats a bar, the families' params but the lasers' looks'
-- tuning) ECLIPSE's own, as EclipseRoom builds them over the house Plan; the stadium's own laser rows and tuning (each
-- scene's onsets ECLIPSE's, every ray inside the renderer's domain, the roof looks well up in every class's window but Down's, which hangs under its ring and stops at level,
-- the quiet scenes more lit than ECLIPSE's); and the venue's RoomShow
-- compiling on a logged stadium track through the venue session (VenueTrack) with no warning, its lasers evaluating
-- every projector's rays in a cue with a row and its atmosphere off. The session's heads are ECLIPSE's (EclipseManifest
-- over the house Plan): the room reads only their score's cues and their flash onsets, and the stadium heads' config
-- over its own manifest is the runner's. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/seoul_room.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host, KitShim) in as `...`. It prints
-- one line per test and ends with the totals; it exits with an error when a test fails. The counts are the data's
-- (brief 46's lasers), so a regenerated plan that changes them fails on purpose.
local SeoulRoom = require("../../client/SeoulRoom")
local EclipseRoom = require("../../client/EclipseRoom")
local SeoulManifest = require("../../client/SeoulManifest")
local EclipseManifest = require("../../client/EclipseManifest")
local BeatMap = require("../../client/Show/BeatMap")
local RoomNames = require("../../client/Show/RoomNames")
local RoomShow = require("../../client/Show/RoomShow")
local ShowTypes = require("../../client/Show/ShowTypes")
local StadiumBlastsPlan = require("../../client/StadiumBlastsPlan")
local TrackCues = require("../../client/Show/TrackCues")
local TrackData = require("../../client/Show/TrackData")
local VenueShow = require("../../client/VenueShow")
local VenueLevel = require("../../client/VenueLevel")
local VenueStep = require("../../client/VenueStep")
local VenueTrack = require("../../client/VenueTrack")
local ArchFields = require("../../client/Show/ArchFields")
local LaserScan = require("../../client/LaserScan")
local Lasers = require("../../client/Show/Lasers")
local RoomTypes = require("../../client/Show/RoomTypes")
local ShowNames = require("../../client/Show/ShowNames")
local VenueBeams = require("../../client/VenueBeams")
local RaveBuses = require("../../client/RaveBuses")
local RoomLed = require("../../client/RoomLed")
local ClubWarn = require("../../client/ClubWarn")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

local TOL = 1e-9
local LASERS = 72
local BARS = 24
-- one reveal per DJ set (brief 53)
local REVEALS = #SeoulPlan.Production.Spots.Sets
local WASHES = 24
local CABINETS = 8
-- seconds past a frame's song time the levels are compared at: not whole beats, so a beat look isn't sampled in phase
local LEVEL_TIMES = { 0, 1.3, 2.9, 4.7, 7.1, 11.3 }
local DEGREES_A_TURN = 360 -- the data's Azimuth is degrees; its share of a turn is the projector's coordinate
-- degrees of elevation a roof look stays over: at 15 and up a beam lands on the roof's underside from any lens (the
-- item 39 survey's grid over the roof part rows)
local ROOF_MIN_DEGREES = 15
-- the laser tuning the stadium keeps from ECLIPSE: its pulse timings and levels, so the flash plan's laser onsets and
-- what a pulse does stay ECLIPSE's
local KEPT_LASER_PARAMS = {
	"fadeBeats",
	"floor",
	"peak",
	"gateStepBeats",
	"gateWidthBeats",
	"stabAttackBeats",
	"stabDecayBeats",
	"heartbeatSpacingBeats",
	"chaseGroupSize",
	"calmShare",
	"onsetPriority",
}
-- the rig's beats sampled per cue: past the cue's edge fade, on and off the beat
local SAMPLE_BEATS, SAMPLE_STEP, CUE_BEATS = 320, 0.1, 64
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

local function near(a: number, b: number, what: string)
	if math.abs(a - b) > TOL then
		error(string.format("%s: expected %.12g, got %.12g", what, b, a), 2)
	end
end

-- a and b hold the same values, key by key, at any depth
local function same(a: unknown, b: unknown, what: string)
	if type(a) ~= "table" or type(b) ~= "table" then
		eq(a, b, what)
		return
	end
	local ta, tb = a :: { [unknown]: unknown }, b :: { [unknown]: unknown }
	for k, v in ta do
		same(v, tb[k], what .. "." .. tostring(k))
	end
	for k in tb do
		assert(ta[k] ~= nil, what .. "." .. tostring(k) .. ": missing")
	end
end

local said: { string } = {}
local function collect(message: string)
	table.insert(said, message)
end
local ROOM = SeoulRoom.build(SeoulPlan, Kit, collect)
local ECLIPSE = EclipseRoom.build(Plan, Kit)
-- each venue's rows by scene id as plain strings, so a loop's key indexes the other venue's
local ROWS = (ROOM.rows :: any) :: { [string]: RoomTypes.RoomRow }
local ECLIPSE_ROWS = (ECLIPSE.rows :: any) :: { [string]: RoomTypes.RoomRow }
local P = SeoulPlan.Production

-- the laser rows, in the rows' order
local function laserRows(): { SeoulManifest.FixtureRow }
	local out: { SeoulManifest.FixtureRow } = {}
	for _, row in P.Fixtures do
		if row.Family == P.Names.Family.Laser then
			table.insert(out, row)
		end
	end
	return out
end

test("the build warns nothing", function()
	eq(#said, 0, "warnings (" .. table.concat(said, "; ") .. ")")
end)

test("one projector per laser row: its binding key, the data's beams, its azimuth's turn share and half", function()
	local rows = laserRows()
	eq(#rows, LASERS, "laser rows")
	local projectors = ROOM.lasers.projectors
	eq(#projectors, LASERS, "projectors")
	local sides = { [-1] = 0, [1] = 0 }
	for k, row in rows do
		local p = projectors[k]
		eq(p.id, row.BindingKey, "projector " .. k .. " id")
		eq(p.rayCount, P.LaserBeams, row.BindingKey .. " rays")
		near(p.coordinate, row.Azimuth / DEGREES_A_TURN, row.BindingKey .. " coordinate")
		eq(p.side, if p.coordinate < 1 / 2 then -1 else 1, row.BindingKey .. " side")
		sides[p.side] += 1
	end
	eq(sides[-1], LASERS / 2, "projectors in the first half")
	eq(sides[1], LASERS / 2, "projectors in the second half")
end)

local TOWER_ROWS = SeoulPlan.Towers.ArchDomains
local RIG = #P.ArchDomains
local PATHS = RIG + #TOWER_ROWS -- the rig's and the towers' domains, ahead of the two rings

-- each pylon's towers given and the laser rows' Wall and Speaker places, checked against perTower
local function checkTowers(projectors: { RoomTypes.Projector }, perTower: number)
	local byId: { [string]: RoomTypes.Projector } = {}
	for _, p in projectors do
		byId[p.id] = p
	end
	local aims = P.Names.LaserAim
	local places: { [number]: number } = {}
	local drawn = 0
	for _, row in laserRows() do
		local p = byId[row.BindingKey]
		local place = 0
		if row.Aim == aims.Wall or row.Aim == aims.Speaker then
			place = (places[row.Pylon] or 0) + 1
			places[row.Pylon] = place
		end
		local draws = place >= 1 and place <= perTower
		eq(p.tower, if draws then row.Pylon else nil, row.BindingKey .. "'s tower")
		eq(p.rayCount, P.LaserBeams, row.BindingKey .. "'s beams")
		drawn += if draws then 1 else 0
	end
	eq(drawn, perTower * #P.Pylons, "the lasers that draw a shape")
end

test("the quiet scenes are calm rows, off the hard scenes' rapid, and rapid_fire mirrors", function()
	local calm = { "Void", "Nocturne", "Afterglow", "Rest", "Orbit" }
	local isCalm: { [string]: boolean } = {}
	for _, scene in calm do
		isCalm[scene] = true
	end
	local show = Kit.ShowVenues.hanmadang.Show
	for scene, row in show.Rooms do
		eq(row.laser.calm == true, isCalm[scene] == true, scene .. "'s calm")
		if isCalm[scene] == true then
			eq(row.laser.rapid, nil, scene .. "'s rapid")
		end
	end
	eq(show.Lasers.patterns.fireRelationship, RoomNames.Relationship.Mirrored, "rapid_fire's relationship")
end)

test("tower shapes: Kit's perTower of each tower's Wall and Speaker lasers draw, one value moves it", function()
	local show = Kit.ShowVenues.hanmadang.Show
	checkTowers(ROOM.lasers.projectors, show.TowerShapes.perTower)
	-- the same Kit with every one of a tower's four
	local shapes = table.clone(show.TowerShapes)
	shapes.perTower = 4
	local nextShow = table.clone(show)
	nextShow.TowerShapes = shapes
	local nextVenue = table.clone(Kit.ShowVenues.hanmadang)
	nextVenue.Show = nextShow
	local venues = table.clone(Kit.ShowVenues)
	venues.hanmadang = nextVenue
	local nextKit: any = table.clone(Kit)
	nextKit.ShowVenues = venues
	checkTowers(SeoulRoom.build(SeoulPlan, nextKit, collect).lasers.projectors, shapes.perTower)
end)

test("the domains are the ArchDomains rows, the tower rows, then the bars' ring, then the reveals'", function()
	local domains = ROOM.arch.domains
	eq(#domains, PATHS + 2, "domains")
	local rows = table.move(TOWER_ROWS, 1, #TOWER_ROWS, RIG + 1, table.move(P.ArchDomains, 1, RIG, 1, {}))
	for k, row in rows do
		local d = domains[k]
		eq(d.id, row.id, "domain " .. k .. " id")
		eq(d.topology, row.topology, row.id .. " topology")
		eq(d.sampleCount, row.sampleCount, row.id .. " samples")
		eq(d.origin, row.origin, row.id .. " origin")
		eq(d.direction, row.direction, row.id .. " direction")
		eq(d.radius, row.radius, row.id .. " radius")
	end
	local bars = domains[PATHS + 1]
	eq(bars.id, SeoulRoom.BarDomain, "the bars' id")
	eq(bars.topology, RoomNames.DomainTopology.Ring, "the bars' topology")
	eq(bars.sampleCount, BARS, "the bars' samples")
	eq(bars.origin, 0, "the bars' origin")
	eq(bars.direction, 1, "the bars' direction")
	eq(bars.radius, 1, "the bars' radius")
	local reveals = domains[PATHS + 2]
	eq(reveals.id, SeoulRoom.RevealDomain, "the reveals' id")
	eq(reveals.topology, RoomNames.DomainTopology.Ring, "the reveals' topology")
	eq(reveals.sampleCount, REVEALS, "the reveals' samples")
	eq(reveals.origin, 0, "the reveals' origin")
	eq(reveals.direction, 1, "the reveals' direction")
	eq(reveals.radius, 1, "the reveals' radius")
end)

-- every slot of the first count domains keeps its rank and sense with the whole list
local function ranksHold(count: number)
	local whole, part =
		ArchFields.new(ROOM.arch.domains), ArchFields.new(table.move(ROOM.arch.domains, 1, count, 1, {}))
	assert(whole.ok and part.ok, "the rigs build")
	if whole.ok and part.ok then
		for k, slot in part.value.slots do
			local other = whole.value.slots[k]
			eq(other.id, slot.id, "slot " .. k)
			eq(other.rank, slot.rank, slot.id .. " rank")
			eq(other.sense, slot.sense, slot.id .. " sense")
		end
	end
end

test("the tower paths rank after every rig path (radius 1 ties by declaration)", function()
	local whole, rig = ArchFields.new(ROOM.arch.domains), ArchFields.new(table.move(ROOM.arch.domains, 1, RIG, 1, {}))
	assert(whole.ok and rig.ok, "the rigs build")
	if whole.ok and rig.ok then
		local top = 0
		for k = 1, RIG do
			top = math.max(top, rig.value.slots[k].rank)
		end
		for k = RIG + 1, PATHS do
			local slot = whole.value.slots[k]
			eq(slot.id, TOWER_ROWS[k - RIG].id, "tower slot " .. k)
			assert(slot.rank > top, slot.id .. " ranks after the rig's")
			top = slot.rank
		end
	end
end)

test("the rig's domains keep their ranks and senses beside the bars' and the reveals' rings", function()
	ranksHold(RIG)
end)

test("the rig's and the towers' domains keep their ranks and senses beside the two rings", function()
	ranksHold(PATHS)
end)

test("the bars keep their rank and sense beside the reveals' ring", function()
	ranksHold(PATHS + 1)
end)

test("the keys: each reveal's sample in azimuth order, the washes' and the cabinets' rows", function()
	local keys = SeoulRoom.keys(SeoulPlan)
	local reveals = keys.reveals
	assert(reveals ~= nil, "the reveals")
	eq(reveals.key, SeoulRoom.RevealDomain, "the reveals' key")
	local byAzimuth: { [number]: number } = {}
	local washes, cabinets, found = 0, 0, 0
	for _, row in P.Fixtures do
		if row.Family == P.Names.Family.Reveal then
			local sample = reveals.samples[row.BindingKey]
			assert(sample ~= nil, row.BindingKey .. " has a sample")
			byAzimuth[sample] = row.Azimuth
			found += 1
		elseif row.Family == P.Names.Family.Wash then
			washes += 1
			eq(keys.washes[washes], row.BindingKey, "wash " .. washes)
		elseif row.Family == P.Names.Family.Haze then
			cabinets += 1
			eq(keys.cabinets[cabinets], row.BindingKey, "cabinet " .. cabinets)
		end
	end
	eq(found, REVEALS, "reveal rows")
	eq(washes, WASHES, "wash rows")
	eq(cabinets, CABINETS, "cabinet rows")
	eq(#keys.washes, WASHES, "wash keys")
	eq(#keys.cabinets, CABINETS, "cabinet keys")
	for i = 2, REVEALS do
		assert(byAzimuth[i - 1] <= byAzimuth[i], "sample " .. i .. " follows the azimuth")
	end
end)

test("the fixtures: one per domain, no glass, leak or inlay, each bar's key its sample in azimuth order", function()
	local fx = SeoulRoom.fixtures(SeoulPlan, Kit, RaveBuses.new().LED)
	local domains = ROOM.arch.domains
	eq(#fx.led.LedWalls, #domains, "LED fixtures")
	eq(#fx.led.LedWalls, PATHS + 2, "rig, tower, bars and reveals fixtures")
	for k, d in domains do
		local f = fx.led.LedWalls[k]
		eq(f.domainId, d.id, "fixture " .. k .. " domain")
		eq(f.key, d.id, "fixture " .. k .. " key")
		eq(f.cols, d.sampleCount, d.id .. " cols")
		eq(f.rows, 1, d.id .. " rows")
	end
	eq(#fx.led.Glass, 0, "glass")
	eq(#fx.led.Leak, 0, "leak")
	eq(fx.vip, nil, "inlay")
	local bars = fx.bars
	assert(bars ~= nil, "the bars")
	eq(bars.key, SeoulRoom.BarDomain, "the bars' key")
	local rows: { SeoulManifest.FixtureRow } = {}
	for _, row in P.Fixtures do
		if row.Family == P.Names.Family.LedBar then
			table.insert(rows, row)
		end
	end
	eq(#rows, BARS, "bar rows")
	local byAzimuth: { [number]: number } = {}
	for _, row in rows do
		local sample = bars.samples[row.BindingKey]
		assert(sample ~= nil, row.BindingKey .. " has a sample")
		eq(byAzimuth[sample], nil, "sample " .. sample .. " taken once")
		byAzimuth[sample] = row.Azimuth
	end
	for i = 2, BARS do
		assert(byAzimuth[i - 1] <= byAzimuth[i], "sample " .. i .. " follows the azimuth")
	end
end)

test("the emitters are the blasts plan's: the jets round the bowl and one confetti id, no sparks", function()
	local F = RoomNames.EventFamily
	same(ROOM.events.emitters, StadiumBlastsPlan.emitters(SeoulPlan), "emitters")
	eq(ROOM.events.emitters[F.Sparks], nil, "sparks")
end)

test("every Kit-sourced value but the laser rows and looks' tuning is ECLIPSE's", function()
	for scene, row in ECLIPSE_ROWS do
		local own = ROWS[scene]
		assert(own ~= nil, tostring(scene) .. ": no row")
		same(own.arch, row.arch, tostring(scene) .. " arch")
		same(own.atmosphere, row.atmosphere, tostring(scene) .. " atmosphere")
		same(own.events, row.events, tostring(scene) .. " events")
	end
	for scene in ROWS do
		assert(ECLIPSE_ROWS[scene] ~= nil, tostring(scene) .. ": no row in ECLIPSE")
	end
	local own: { [string]: unknown } = ROOM.lasers.params :: any
	local theirs: { [string]: unknown } = ECLIPSE.lasers.params :: any
	for _, field in KEPT_LASER_PARAMS do
		eq(own[field], theirs[field], "laser params " .. field)
	end
	same(ROOM.semantic, ECLIPSE.semantic, "semantic")
	same(ROOM.arch.params, ECLIPSE.arch.params, "arch params")
	same(ROOM.events.params, ECLIPSE.events.params, "event params")
	same(ROOM.flash, ECLIPSE.flash, "flash")
	eq(ROOM.flashTolerance, ECLIPSE.flashTolerance, "flash tolerance")
	eq(ROOM.beatsPerBar, ECLIPSE.beatsPerBar, "beats a bar")
end)

-- a beat's own number as its time, for comparing onsets by beat
local function beatOf(beat: number): number
	return beat
end

test("each scene's laser onsets fall on ECLIPSE's beats, so the flash plan's laser requests hold", function()
	for scene, row in ROWS do
		local theirs = ECLIPSE_ROWS[scene]
		local a: { RoomTypes.Onset }, b: { RoomTypes.Onset } = {}, {}
		Lasers.onsets(row.laser, ROOM.lasers.params, 0, CUE_BEATS, beatOf, a)
		Lasers.onsets(theirs.laser, ECLIPSE.lasers.params, 0, CUE_BEATS, beatOf, b)
		eq(#a, #b, tostring(scene) .. " onsets")
		for i, onset in a do
			near(onset.time, b[i].time, tostring(scene) .. " onset " .. i)
		end
	end
end)

-- calls visit(scene, frame, ray) for every ray of every stadium scene over a cue's sampled beats
local function everyRay(visit: (scene: string, projector: RoomTypes.Projector, ray: RoomTypes.LaserRay) -> ())
	local made = Lasers.new(ROOM.lasers.projectors)
	assert(made.ok, "the rig")
	local rig = made.value
	local byId: { [string]: RoomTypes.Projector } = {}
	for _, p in ROOM.lasers.projectors do
		byId[p.id] = p
	end
	for scene, row in ROWS do
		for k = 0, SAMPLE_BEATS do
			local beat = k * SAMPLE_STEP
			local ok = Lasers.evaluate(rig, row.laser, {
				songTime = beat,
				beat = beat,
				beatSeconds = 1,
				cueStartBeat = 0,
				cueEndBeat = CUE_BEATS,
				variation = 1,
				accent = RoomNames.Accent.AccentA,
				allAccent = false,
				energy = 1,
				reduceMotion = false,
				flashMaxRate = 2,
			}, ROOM.lasers.params)
			assert(ok, tostring(scene) .. " didn't evaluate")
			for _, frame in Lasers.frames(rig) do
				for _, ray in frame.rays do
					visit(scene, byId[frame.projectorId], ray)
				end
			end
		end
	end
end

test("every stadium row keeps every ray inside the renderer's domain", function()
	everyRay(function(scene: string, projector: RoomTypes.Projector, ray: RoomTypes.LaserRay)
		assert(ray.valid, tostring(scene) .. " " .. projector.id .. ": a ray left the domain, so it went dark")
	end)
end)

test("the roof looks stay well up in the windows that rise, and a scene plays one", function()
	local beams = VenueBeams.of(Kit.ShowVenues.hanmadang, ClubWarn.new("seoul_room", collect))
	local classes = VenueBeams.laserScan(beams)
	assert(classes ~= nil, "no scan windows")
	local least = math.rad(ROOF_MIN_DEGREES)
	local lowestLow = math.rad(-15) -- at or under any lens's lowest aim at the wall
	local roofScenes = 0
	for _, row in ROWS do
		if row.laser.look == RoomNames.LaserLook.RoofSweep then
			roofScenes += 1
		end
	end
	assert(roofScenes > 0, "no scene plays the roof look")
	everyRay(function(scene: string, _projector: RoomTypes.Projector, ray: RoomTypes.LaserRay)
		if ROWS[scene].laser.look == RoomNames.LaserLook.RoofSweep then
			for _, window in { classes.out, classes.inward } do
				assert(LaserScan.pitch(window, lowestLow, ray.y) >= least - TOL, tostring(scene) .. " under the roof")
			end
		end
	end)
end)

test("the stadium's rays are coloured but on a hit; ECLIPSE's params leave it to each look", function()
	eq(ROOM.lasers.params.accentRest, true, "the stadium's accentRest")
	eq(ECLIPSE.lasers.params.accentRest, nil, "ECLIPSE's accentRest")
	everyRay(function(scene: string, _projector: RoomTypes.Projector, ray: RoomTypes.LaserRay)
		assert(
			ray.role == RoomNames.ColourRole.Accent or ray.role == RoomNames.ColourRole.ImpactWhite,
			scene .. ": a ray's role is " .. ray.role
		)
	end)
end)

test("the quiet scenes light more than ECLIPSE's, and every scene moves in mirrored pairs", function()
	for scene, row in ROWS do
		local mirrored = row.laser.relationship == RoomNames.Relationship.Mirrored
		assert(mirrored or row.laser.activeShare == 0, `{scene} lights lasers and isn't mirrored`)
	end
	for _, name in { "Void", "Nocturne" } do
		local scene = (ShowNames.SceneId :: any)[name]
		assert(
			ROWS[scene].laser.activeShare > ECLIPSE_ROWS[scene].laser.activeShare,
			name .. " isn't more lit than ECLIPSE's"
		)
	end
end)

-- the venue session's deps over the stadium's room and ECLIPSE's heads, its warnings into said
local function deps(): VenueTrack.Deps
	local cueKit = Kit.ClubLife.Show.Cues
	local cueParams: TrackCues.CueParams = {
		peakMargin = cueKit.PeakMargin,
		peakMax = cueKit.PeakMax,
		burstRise = cueKit.BurstRise,
		burstWindow = cueKit.BurstWindow,
		burstGap = cueKit.BurstGap,
	}
	return {
		venueId = Kit.ShowVenues.hanmadang.Id,
		show = { Heads = true },
		kit = { Detail = Kit.Detail, ClubLife = Kit.ClubLife, Sound = Kit.Sound },
		manifest = EclipseManifest.build(Plan, Kit),
		hardTracks = {},
		tracks = TrackData,
		baselineSource = function(_id: string, _t: number, _b: number): ShowTypes.BaselineLight
			return { intensity = 0 }
		end,
		room = ROOM,
		trackCues = function(_key: string, analysis: ShowTypes.TrackAnalysis): { TrackCues.Cue }?
			return TrackCues.fromAnalysis(analysis, cueParams)
		end,
		warn = collect,
	}
end

-- the first cue with a room row, the middle of its span
local function rowTime(show: RoomShow.RoomShow): number?
	for _, entry in show.cues.entries do
		if entry.row ~= nil and entry.endTime > entry.startTime then
			return (entry.startTime + entry.endTime) / 2
		end
	end
	return nil
end

test("the room compiles on a stadium track and its lasers play every projector's rays", function()
	table.clear(said)
	local key = Kit.Sound.Party.Hanmadang[1]
	local analysis = TrackData[key]
	assert(analysis ~= nil, key .. ": no logged analysis")
	local d = deps()
	local warnOnce = ClubWarn.new("seoul_room", d.warn)
	local comfort: ShowTypes.ComfortPolicy = { flashMaxRate = Kit.Detail.FLASH_CAP_RATE, reduceMotion = false }
	local t = VenueTrack.compile(d, key, analysis.duration, comfort, warnOnce)
	local show, beats = t.room, t.beats
	assert(show ~= nil, key .. ": no room (" .. table.concat(said, "; ") .. ")")
	assert(beats ~= nil, key .. ": no beat map")
	eq(#said, 0, "warnings (" .. table.concat(said, "; ") .. ")")
	local at = rowTime(show)
	assert(at ~= nil, key .. ": no cue with a room row")
	local beat = BeatMap.beatAt(beats, at)
	assert(beat ~= nil, key .. ": no beat at the cue's middle")
	local now, next_ = BeatMap.timeAt(beats, math.floor(beat)), BeatMap.timeAt(beats, math.floor(beat) + 1)
	assert(now ~= nil and next_ ~= nil, key .. ": no beat period at the cue's middle")
	local row = RoomShow.evaluate(show, at, {
		beat = beat,
		beatSeconds = next_ - now,
		accent = RoomNames.Accent.AccentA,
		allAccent = false,
		energy = 1,
		reduceMotion = false,
		flashMaxRate = comfort.flashMaxRate,
	})
	assert(row ~= nil, key .. ": no row at the cue's middle")
	local out = show.output
	eq(out.hasLasers, true, "lasers")
	eq(out.hasAtmosphere, false, "atmosphere")
	eq(#out.atmosphere, 0, "haze zones")
	eq(#out.lasers, LASERS, "laser frames")
	for _, frame in out.lasers do
		eq(#frame.rays, P.LaserBeams, frame.projectorId .. " rays")
	end
end)

test("a forced scene reaches the frame's room row, and clearing it returns to the plan", function()
	table.clear(said)
	local key = Kit.Sound.Party.Hanmadang[1]
	local analysis = TrackData[key]
	assert(analysis ~= nil, key .. ": no logged analysis")
	local comfort: ShowTypes.ComfortPolicy = { flashMaxRate = Kit.Detail.FLASH_CAP_RATE, reduceMotion = false }
	local session = VenueShow.new(deps())
	local stepper = VenueStep.new(session, TrackData, comfort)
	local at = analysis.duration / 2
	local planned = session.sceneAt(key, at)
	local function frameAt(time: number, scene: ShowTypes.SceneId?): VenueShow.Frame
		VenueStep.begin(stepper, key, time, analysis.duration, false, scene)
		return VenueStep.frame(stepper)
	end
	local plan = frameAt(at, nil)
	-- a scene with a room row the plan isn't playing here
	local names: { string } = {}
	for scene in ROOM.rows do
		table.insert(names, scene)
	end
	table.sort(names)
	local listed: string? = nil
	for _, name in names do
		if name ~= planned and session.sceneAt(key, at, name :: ShowTypes.SceneId) == name then
			listed = name
			break
		end
	end
	assert(listed ~= nil, "a listed scene other than the plan's")
	local forced: ShowTypes.SceneId = listed :: ShowTypes.SceneId
	local frame = frameAt(at + 0.1, forced)
	assert(frame.room ~= nil, "the forced scene's room")
	same(frame.row, ROOM.rows[forced], "the forced frame's room row")
	local back = frameAt(at + 0.2, nil)
	same(back.row, plan.row, "the cleared frame's room row")
	eq(#said, 0, "warnings (" .. table.concat(said, "; ") .. ")")
end)

test("the strips' level passes the knee at a real track's biggest energy, which itself never does", function()
	table.clear(said)
	local key = Kit.Sound.Party.Hanmadang[1]
	local analysis = TrackData[key]
	assert(analysis ~= nil, key .. ": no logged analysis")
	local comfort: ShowTypes.ComfortPolicy = { flashMaxRate = Kit.Detail.FLASH_CAP_RATE, reduceMotion = false }
	local stepper = VenueStep.new(VenueShow.new(deps()), TrackData, comfort)
	local D = Kit.Detail
	local STEP = 0.1 -- seconds of song a frame here: fine against LED_SMOOTH
	local energies: { number } = {}
	local levels: { number } = {}
	local level = VenueLevel.new()
	local biggest = 0
	for i = 1, math.floor(analysis.duration / STEP) do
		VenueStep.begin(stepper, key, i * STEP, analysis.duration, false, nil)
		local energy = VenueStep.frame(stepper).energy
		energies[i] = energy
		levels[i] = VenueLevel.step(level, key, energy, STEP, D.LED_SMOOTH)
		biggest = math.max(biggest, energy)
	end
	assert(biggest > 0, "the track has energy")
	assert(biggest <= D.LED_KNEE + TOL, "the raw energy stays at or under the knee (" .. biggest .. ")")
	-- the level at the end of the biggest energy's longest run
	local best, runEnd, run = 0, 0, 0
	for i, energy in energies do
		run = if energy == biggest then run + 1 else 0
		if run > best then
			best, runEnd = run, i
		end
	end
	print(string.format("  biggest energy %.3f held %.1f s: level %.3f", biggest, best * STEP, levels[runEnd]))
	assert(levels[runEnd] > D.LED_KNEE, "the level at the biggest energy passes the knee (" .. levels[runEnd] .. ")")
	local quiet = false
	for i = runEnd, #levels do
		quiet = quiet or levels[i] < D.LED_KNEE
	end
	local before = false
	for i = 1, runEnd do
		before = before or levels[i] < D.LED_KNEE
	end
	assert(quiet or before, "the level isn't over the knee all track")
end)

-- every scene's row, forced on a real session's frames: which of the fixtures' levels move over LEVEL_TIMES. RoomLed's
-- table on its own bus is what the stadium's strips read. A row whose intensity is at or under Show.Arch's floor is flat
-- by ArchFields' rule (a level is floor + (intensity - floor) * shape, the floor min(floor, intensity)) on every domain,
-- ECLIPSE's too: such a scene holds its intensity, and every other scene moves every domain
test(
	"each scene's arch row reaches RoomLed for the rig's, the bars' and the reveals' domains: moving, or flat under the floor",
	function()
		table.clear(said)
		local key = Kit.Sound.Party.Hanmadang[1]
		local analysis = TrackData[key]
		assert(analysis ~= nil, key .. ": no logged analysis")
		local comfort: ShowTypes.ComfortPolicy = { flashMaxRate = Kit.Detail.FLASH_CAP_RATE, reduceMotion = false }
		local session = VenueShow.new(deps())
		local stepper = VenueStep.new(session, TrackData, comfort)
		local fx = SeoulRoom.fixtures(SeoulPlan, Kit, RaveBuses.new().LED)
		local bus: RoomLed.LedBus = { led = nil }
		local led = RoomLed.new({ show = { Families = { LedWalls = true } }, groups = fx.led, warn = collect }, bus)
		local scenes: { string } = {}
		for scene in ROWS do
			table.insert(scenes, scene)
		end
		table.sort(scenes)
		local base = analysis.duration / 2
		local floor = Kit.ClubLife.Show.Arch.floor
		local wrong: { string } = {}
		for _, scene in scenes do
			local seen: { [string]: { number } } = {}
			local moved: { [string]: boolean } = {}
			local written = 0
			local lastShares: { number }? = nil
			local sharesMoved = false
			for _, dt in LEVEL_TIMES do
				VenueStep.begin(stepper, key, base + dt, analysis.duration, true, scene :: ShowTypes.SceneId)
				local frame = VenueStep.frame(stepper)
				RoomLed.write(led, frame, false)
				local room = frame.room
				local shares = if room ~= nil then RoomLed.sharesOf(room.arch, SeoulRoom.BarDomain) else nil
				if shares ~= nil then
					if lastShares ~= nil then
						for i, v in shares do
							sharesMoved = sharesMoved or math.abs(v - lastShares[i]) > TOL
						end
					end
					lastShares = table.clone(shares)
				end
				local out = bus.led
				if out ~= nil then
					written += 1
					for k, levels in out do
						local last = seen[k]
						if last ~= nil then
							for i, v in levels do
								moved[k] = moved[k] == true or math.abs(v - last[i]) > TOL
							end
						end
						seen[k] = table.clone(levels)
					end
				end
			end
			local strips = 0
			for _, f in fx.led.LedWalls do
				if f.key ~= SeoulRoom.BarDomain and f.key ~= SeoulRoom.RevealDomain and moved[f.key] == true then
					strips += 1
				end
			end
			local barsMoved = moved[SeoulRoom.BarDomain] == true
			local revealsMoved = moved[SeoulRoom.RevealDomain] == true
			local intensity = ROWS[scene :: ShowTypes.SceneId].arch.intensity
			local flat = intensity <= floor
			print(
				string.format(
					"  %-12s intensity %.2f, strips moved %d of %d, bars moved %s, bars' accent shares moved %s",
					scene,
					intensity,
					strips,
					RIG + #TOWER_ROWS,
					tostring(barsMoved),
					tostring(sharesMoved)
				)
			)
			local right = written == #LEVEL_TIMES
				and strips == (if flat then 0 else PATHS)
				and barsMoved == not flat
				and revealsMoved == not flat
			if not right then
				table.insert(wrong, scene)
			end
		end
		eq(#wrong, 0, "scenes that don't reach their domains (" .. table.concat(wrong, ", ") .. ")")
		eq(#said, 0, "warnings (" .. table.concat(said, "; ") .. ")")
	end
)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("seoul_room: " .. #failed .. " failed: " .. table.concat(failed, ", "))
end
