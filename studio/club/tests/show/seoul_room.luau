--!strict
-- Offline tests for the Seoul 2100 stadium's room builder (studio/club/client/SeoulRoom.luau) on the real generated
-- data, studio/services/ReplicatedStorage/DalbitShared/SeoulShowPlan.luau, and the house Kit: no laser projectors, as the
-- laser engine draws the stadium's lasers, and the room's laser engine (laserHost) over the stadium's venue
-- (LaserVenueInput); the ArchDomains rows of a sector's group (the rig's) then the Towers.ArchDomains rows then the other
-- ArchDomains rows (the stadium wall's) as domains, then the bars' ring and the reveals' last, the rows' and the bars'
-- ranks and senses unchanged by them; on the plan with two wall rows added, the rig's and the towers' domains keep their
-- places and the wall's follow them, ahead of the two rings; the fixtures (one RoomLed fixture per domain, each bar's BindingKey its
-- azimuth-order sample); the keys (each reveal's BindingKey its azimuth-order sample, the washes' and the cabinets'); every
-- scene's arch row moving RoomLed's levels for the rig's, the bars' and the reveals' domains on a real session's frames
-- (but a scene's ACCEPTED_DARK domains, an exact list); a forced scene reaching the frame's room row and clearing back to the plan; the strips' level passing the knee at a real
-- track's biggest energy, which itself never does; the blasts' emitters (StadiumBlastsPlan) and no haze zones; every
-- Kit-sourced value (the rows, semantic, flash, beats a bar, every family's params) ECLIPSE's own, as EclipseRoom builds
-- them over the house Plan; and the venue's RoomShow compiling on a logged stadium track through the venue session
-- (VenueTrack) with no warning, its laser flash onsets the laser engine's for the track (LaserHost.onsets) and its
-- atmosphere off. The session's heads are ECLIPSE's (EclipseManifest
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
local ShowNames = require("../../client/Show/ShowNames")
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
local LaserHost = require("../../client/Show/Laser/LaserHost")
local RoomTypes = require("../../client/Show/RoomTypes")
local RaveBuses = require("../../client/RaveBuses")
local RoomLed = require("../../client/RoomLed")
local ClubWarn = require("../../client/ClubWarn")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local kitSrc, stubsHostSrc = ...
local Kit, Plan = require("../KitShim")(kitSrc, stubsHostSrc)

local TOL = 1e-9
local BARS = 24
-- one reveal per DJ set (brief 53)
local REVEALS = #SeoulPlan.Production.Spots.Sets
local WASHES = 24
local CABINETS = 8
-- seconds past a frame's song time the levels are compared at: not whole beats, so a beat look isn't sampled in phase
local LEVEL_TIMES = { 0, 1.3, 2.9, 4.7, 7.1, 11.3 }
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

test("no laser projectors: the room's lasers are the laser engine's, its host over the stadium's venue", function()
	eq(#ROOM.lasers.projectors, 0, "projectors")
	local host = ROOM.laserHost
	assert(host ~= nil, "the room has a laser engine")
	eq(host.input.venue, SeoulRoom.Venue, "the host's venue")
	eq(#host.input.emitters, #laserRows(), "an emitter per laser row")
	eq(host.built, false, "the build builds no engine record yet")
end)

local TOWER_ROWS = SeoulPlan.Towers.ArchDomains
-- the ArchDomains rows of a sector's group (the rig's runs) and the others (the stadium wall's), each in their order
local function splitRows(rows: typeof(P.ArchDomains)): (typeof(P.ArchDomains), typeof(P.ArchDomains))
	local prefix = P.Names.Zone.SectorPrefix
	local rig, wall = {}, {}
	for _, row in rows do
		table.insert(if string.sub(row.group, 1, #prefix) == prefix then rig else wall, row)
	end
	return rig, wall
end
local RIG_ROWS, WALL_ROWS = splitRows(P.ArchDomains)
local RIG = #RIG_ROWS
local TOWERS = RIG + #TOWER_ROWS -- the rig's and the towers' domains
local PATHS = TOWERS + #WALL_ROWS -- with the wall's, every path domain, ahead of the two rings

-- the rows in the room's domain order: the rig's, the towers', the wall's
local function inOrder(rig: { any }, wall: { any }): { any }
	local out = table.clone(rig)
	table.move(TOWER_ROWS, 1, #TOWER_ROWS, #out + 1, out)
	table.move(wall, 1, #wall, #out + 1, out)
	return out
end

test("the domains are the rig's, the towers', the wall's, the bars' ring, then the reveals'", function()
	local domains = ROOM.arch.domains
	eq(#domains, PATHS + 2, "domains")
	local rows = inOrder(RIG_ROWS, WALL_ROWS)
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
		for k = RIG + 1, TOWERS do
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

test("the rig's and the towers' domains keep their ranks and senses beside the wall's and the two rings", function()
	ranksHold(TOWERS)
end)

test("with two wall rows added the rig's and the towers' domains keep their places, the wall's after them", function()
	local wallRow = table.clone(P.ArchDomains[1])
	wallRow.group = "stadium"
	local added = table.clone(P.ArchDomains)
	for n = 1, 2 do
		local row = table.clone(wallRow)
		row.id = `probe.wall.{n}`
		table.insert(added, row)
	end
	local production = table.clone(P)
	production.ArchDomains = added
	local plan = table.clone(SeoulPlan)
	plan.Production = production
	local walls = SeoulRoom.fixtures(plan, Kit, RaveBuses.new().LED).led.LedWalls
	local rig, wall = splitRows(added)
	local rows = inOrder(rig, wall)
	eq(#walls, #rows + 2, "fixtures with the wall's two")
	for k, row in rows do
		eq(walls[k].key, row.id, "fixture " .. k)
	end
	eq(walls[#rows + 1].key, SeoulRoom.BarDomain, "the bars after the wall's")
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

test("every Kit-sourced value is ECLIPSE's", function()
	for scene, row in ECLIPSE_ROWS do
		local own = ROWS[scene]
		assert(own ~= nil, tostring(scene) .. ": no row")
		same(own.arch, row.arch, tostring(scene) .. " arch")
		same(own.atmosphere, row.atmosphere, tostring(scene) .. " atmosphere")
		same(own.events, row.events, tostring(scene) .. " events")
		same(own.laser, row.laser, tostring(scene) .. " laser")
	end
	for scene in ROWS do
		assert(ECLIPSE_ROWS[scene] ~= nil, tostring(scene) .. ": no row in ECLIPSE")
	end
	same(ROOM.lasers.params, ECLIPSE.lasers.params, "laser params")
	same(ROOM.semantic, ECLIPSE.semantic, "semantic")
	same(ROOM.arch.params, ECLIPSE.arch.params, "arch params")
	same(ROOM.events.params, ECLIPSE.events.params, "event params")
	same(ROOM.flash, ECLIPSE.flash, "flash")
	eq(ROOM.flashTolerance, ECLIPSE.flashTolerance, "flash tolerance")
	eq(ROOM.beatsPerBar, ECLIPSE.beatsPerBar, "beats a bar")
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

test("the room compiles on a stadium track and its laser onsets are the laser engine's", function()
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
	eq(out.hasAtmosphere, false, "atmosphere")
	eq(#out.atmosphere, 0, "haze zones")
	eq(#out.lasers, 0, "laser frames")
	local host = ROOM.laserHost
	assert(host ~= nil, "the room has a laser engine")
	local engine = LaserHost.onsets(host, key, analysis, ROOM.lasers.params.onsetPriority)
	assert(engine ~= nil, key .. ": the laser engine gives no onsets")
	local planned = show.onsets[RoomNames.RoomFamily.Lasers]
	eq(#planned, #engine, "the room's laser onsets")
	for i, onset in engine do
		eq(planned[i].id, onset.id, "onset " .. i .. " id")
		eq(planned[i].time, onset.time, "onset " .. i .. " time")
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

-- the song times a scene's levels are compared at: base plus LEVEL_TIMES and, for an alternate row, the middle of each
-- bank pulse after base over the row's periodBeats (a pulse alternateWidth beats from its subdivision's start, one
-- every alternateEvery beats, from the forced cue's start on the track's beat clock): every bank lit at least once, so
-- a domain whose samples sit in one bank (a single light) is seen lit as well as dark; for a barfill row, probes across
-- the whole cue instead, so every sample's ramp is seen
local function probeTimes(
	stepper: VenueStep.Stepper,
	key: string,
	duration: number,
	base: number,
	scene: ShowTypes.SceneId,
	beats: BeatMap.BeatMap
): { number }
	local times: { number } = {}
	for _, dt in LEVEL_TIMES do
		table.insert(times, base + dt)
	end
	local arch = ROWS[scene].arch
	if arch.field == RoomNames.ArchField.Barfill then
		-- a barfill sample ramps over barfillEdge / (1 + barfillEdge) of the cue's progress: probes at half that
		-- across the whole cue put one inside every sample's ramp, however few samples a domain has
		VenueStep.begin(stepper, key, base, duration, true, scene)
		local room = VenueStep.frame(stepper).room
		assert(room ~= nil, scene .. ": no room frame at the probes' base")
		local ctx = room.context
		local edge = ROOM.arch.params.barfillEdge
		local step = edge / (1 + edge) / 2
		for k = 1, math.ceil(1 / step) - 1 do
			local t = BeatMap.timeAt(beats, ctx.cueStartBeat + k * step * (ctx.cueEndBeat - ctx.cueStartBeat))
			if t ~= nil and t >= 0 and t < duration then
				table.insert(times, t)
			end
		end
		return times
	end
	if arch.field ~= RoomNames.ArchField.Alternate then
		return times
	end
	VenueStep.begin(stepper, key, base, duration, true, scene)
	local room = VenueStep.frame(stepper).room
	assert(room ~= nil, scene .. ": no room frame at the probes' base")
	local ctx = room.context
	local every, width = ROOM.arch.params.alternateEvery, ROOM.arch.params.alternateWidth
	local first = math.floor((ctx.beat - ctx.cueStartBeat) / every) + 1
	for i = first, first + math.ceil(arch.periodBeats / every) - 1 do
		local beat = ctx.cueStartBeat + i * every + width / 2
		local t = BeatMap.timeAt(beats, beat)
		assert(t ~= nil, scene .. ": no song time at beat " .. beat)
		table.insert(times, t)
	end
	return times
end

-- the path domains a scene's row is accepted to leave dark, by scene: an exact list, so any other dark domain, or
-- these in another scene, still fail, and an accepted domain moving fails too until its entry goes.
-- fracture's broken_orbit: ArchLooks.keyed appends the gap index last, so its FNV-1a hash barely moves between gaps and
-- the gaps hardly redraw, leaving these short NEEDLE lines dark at every probe. Brief 64 item 29 accepts them (the
-- user: "Accept until next pass"); the entry ends when the next pass decides the ArchLooks hash-order fix.
local ACCEPTED_DARK: { [ShowTypes.SceneId]: { string } } = {
	[ShowNames.SceneId.Fracture] = {
		"house.Needle.chamfer_line.021",
		"house.Needle.chamfer_line.061",
		"house.Needle.chamfer_line.100",
		"house.Needle.chamfer_line.101",
		"house.Needle.chamfer_line.140",
	},
}
for scene, ids in ACCEPTED_DARK do
	assert(ROWS[scene] ~= nil, "an accepted dark domain's scene has a room row: " .. scene)
	for _, id in ids do
		local found = false
		for _, row in TOWER_ROWS do
			found = found or row.id == id
		end
		assert(found, "an accepted dark domain is a tower row: " .. id)
	end
end

-- every scene's row, forced on a real session's frames: which of the fixtures' levels move over its probe times. RoomLed's
-- table on its own bus is what the stadium's strips read. A row whose intensity is at or under Show.Arch's floor is flat
-- by ArchFields' rule (a level is floor + (intensity - floor) * shape, the floor min(floor, intensity)) on every domain,
-- ECLIPSE's too: such a scene holds its intensity, and every other scene moves every domain but its ACCEPTED_DARK ones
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
		local clock = BeatMap.fromAnalysis(analysis)
		local beats = if clock.ok then clock.value else error(key .. ": no beat map: " .. tostring(clock.reason))
		local floor = Kit.ClubLife.Show.Arch.floor
		local wrong: { string } = {}
		local stale: { string } = {}
		for _, scene in scenes do
			local seen: { [string]: { number } } = {}
			local moved: { [string]: boolean } = {}
			local written = 0
			local lastShares: { number }? = nil
			local sharesMoved = false
			local times = probeTimes(stepper, key, analysis.duration, base, scene :: ShowTypes.SceneId, beats)
			for _, at in times do
				VenueStep.begin(stepper, key, at, analysis.duration, true, scene :: ShowTypes.SceneId)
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
			local dark: { string } = {}
			for _, f in fx.led.LedWalls do
				if f.key ~= SeoulRoom.BarDomain and f.key ~= SeoulRoom.RevealDomain then
					if moved[f.key] == true then
						strips += 1
					else
						table.insert(dark, f.key)
					end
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
			local accepted: { string } = ACCEPTED_DARK[scene :: ShowTypes.SceneId] or {}
			local acceptedSet: { [string]: boolean } = {}
			for _, id in accepted do
				acceptedSet[id] = true
				if not flat and moved[id] == true then
					table.insert(stale, scene .. " " .. id)
				end
			end
			-- a flat row leaves every path domain dark; any other leaves none, or exactly its accepted ones
			local darkAccepted = #dark == #accepted
			for _, id in dark do
				darkAccepted = darkAccepted and acceptedSet[id] == true
			end
			local darkRight = if flat then strips == 0 else darkAccepted
			local right = written == #times and darkRight and barsMoved == not flat and revealsMoved == not flat
			if not right then
				table.insert(wrong, scene .. " (dark: " .. table.concat(dark, " ") .. ")")
			end
		end
		-- an accepted dark domain that now moves fails, so its ACCEPTED_DARK entry can't go stale silently
		eq(
			#stale,
			0,
			"accepted dark domains that move, whose ACCEPTED_DARK entry goes (" .. table.concat(stale, ", ") .. ")"
		)
		eq(#wrong, 0, "scenes that don't reach their domains (" .. table.concat(wrong, ", ") .. ")")
		eq(#said, 0, "warnings (" .. table.concat(said, "; ") .. ")")
	end
)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("seoul_room: " .. #failed .. " failed: " .. table.concat(failed, ", "))
end
