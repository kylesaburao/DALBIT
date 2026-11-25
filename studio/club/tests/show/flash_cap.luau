--!strict
-- Offline tests for the two flash rates (brief 55 items 6 and 7), read from Kit: on a sample of each venue's tracks (fixtures/sampletracks.luau), normal
-- policy's accepted flashes on each emitter stand at least 1 / Show.Flash.MaxRate apart; under reduce motion
-- (Show.Flash.CalmRate) none are accepted, RoomShow's strobe is 0 at every sample, and the stadium's laser engine (its
-- drop looks must play) shows no white and no flash. Each track compiles once under normal policy (VenueTrack.compile),
-- shared by those two tests and released after its last read, and its room recompiles for the policy a test reads
-- (VenueTrack.compileRoom, the live toggle); each venue's first track also compiles fresh under reduce motion, with the
-- same assertions; a venue on the laser engine names each laser onset's lasers. ClubRigLook gives no lamp a flash
-- under reduce motion with the Strobe cue, and without it starts each lamp on the first frame its strict gap allows at
-- 60, 30 and 24 frames a second, a head's flash taking no strobe's turn, the rises staying on rampGap; STROBE BURST
-- flashes at the cap by its own clock at those frame rates (its line in the run gives each count, and what a frame
-- longer than FLASH_ON gives), its rises reach each bar's strobe light as edges on uneven frames, each as soon as a
-- strict gap allows, and it holds lit steady under reduce motion, the stadium's strobes off; the stadium's lamps each
-- keep their own gap (brief 55 items 6, 7 and 23): each bar's strobe light and each LED strip flashes at most once a gap
-- on its own, a held source asking again each frame, and none under reduce motion; VenueLevel gives no strip hit; the
-- comfort pair is recompiled on a live toggle; the fades' floors don't move with the cap; a real RigCache and
-- StadiumLightsCues take the cap's gap; DjScreens' pulse stays on the floor's rate; every flash onset names its
-- emitters with no family-wide key (each venue's line gives its head onsets kept); the cones' grid keeps each cone at
-- the venue's gap at every tempo from the slowest track's to twice the fastest's. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/flash_cap.luau kit studio/npc/tests/kit.luau studio/club/client/ClubRigLook.luau studio/club/client/ClubRigConfig.luau studio/club/client/StadiumStrobes.luau studio/club/client/StadiumLightsCues.luau studio/club/client/DjScreens.client.luau
-- The runner passes Kit's source, studio/npc/tests/kit.luau (the Roblox stubs' host) and the five sources in as `...`: four
-- loaded here behind their DalbitShared requires, and DjScreens.client read as text, as it can't load offline. It prints one line per test and ends with the totals; it exits with an
-- error when a test fails.
local kitSrc, stubsSrc, lookSrc, configSrc, strobesSrc, cuesSrc, djScreensSrc = ...
local Beat = require("../../client/Show/Beat")
local BuildNames = require("../../../build/BuildNames")
local BuildingFrame = require("../../../build/BuildingFrame")
local ClubLightsConfig = require("../../client/ClubLightsConfig")
local ClubLightsNames = require("../../client/ClubLightsNames")
local ClubNames = require("../../client/ClubNames")
local ClubRave = require("../../client/ClubRave")
local ClubRigNames = require("../../client/ClubRigNames")
local ClubWarn = require("../../client/ClubWarn")
local Comfort = require("../../client/Show/Comfort")
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordVenueLamps = require("../../client/CoordVenueLamps")
local EclipseManifest = require("../../client/EclipseManifest")
local EclipseRoom = require("../../client/EclipseRoom")
local FlashGuard = require("../../client/Show/FlashGuard")
local BeatMap = require("../../client/Show/BeatMap")
local LaserEngine = require("../../client/Show/Laser/LaserEngine")
local LaserForce = require("../../client/Show/Laser/LaserForce")
local LaserHost = require("../../client/Show/Laser/LaserHost")
local LaserNames = require("../../client/Show/Laser/LaserNames")
local RaveRigNames = require("../../client/RaveRigNames")
local RaveShow = require("../../client/RaveShow")
local RoomTypes = require("../../client/Show/RoomTypes")
local RigCache = require("../../client/RigCache")
local SampleTracks = require("./fixtures/sampletracks")
local Scope = require("../../../services/ReplicatedStorage/DalbitShared/Scope")
local RoomNames = require("../../client/Show/RoomNames")
local RoomShow = require("../../client/Show/RoomShow")
local Semantic = require("../../client/Show/Semantic")
local SeoulManifest = require("../../client/SeoulManifest")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local SeoulRoom = require("../../client/SeoulRoom")
local StadiumLightsRules = require("../../client/StadiumLightsRules")
local TrackData = require("../../client/Show/TrackData")
local VenueBeams = require("../../client/VenueBeams")
local VenueLevel = require("../../client/VenueLevel")
local VenueTrack = require("../../client/VenueTrack")
local Kit, Plan = require("../KitShim")(kitSrc, stubsSrc)

local D = Kit.Detail
local FLASH_ON = Kit.ClubLife.Show.Flash.OnSeconds -- a lamp's lit time at runtime
local SAMPLE_RATE = 4 -- samples a second of song time
local FRAME = 1 / 60
local FRAMES = { 1 / 60, 1 / 30, 1 / 24 } -- the frame times the flash gates are held to
local LONG_FRAME = 1 / 15 -- a frame longer than FLASH_ON, shorter than the cap's gap
local HITCH = 0.25 -- a frame longer than the cap's gap
local SECONDS = 4 -- how long the look's gate runs
local SLACK = 1e-9

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok: boolean, err: unknown = pcall(fn)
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
		error(what .. ": " .. tostring(a) .. " ~= " .. tostring(b), 2)
	end
end

-- the code's warnings, shown in the run
local function warnLine(m: string)
	print("warned: " .. m)
end

-- the Luau built-ins the loaded sources read
local GLOBALS = table.freeze({
	assert = assert,
	error = error,
	math = math,
	next = next,
	string = string,
	table = table,
	tostring = tostring,
	type = type,
})

-- the source behind the requires its map gives (a type-only require gets an empty table), with any Roblox stubs it reads
local function loaded(src: string, name: string, modules: { [string]: any }, stubs: { [string]: any }?): any
	local own: { [string]: any } = if stubs ~= nil then table.clone(stubs) else {}
	own.require = function(path: string): any
		return assert(modules[path], name .. " requires " .. path)
	end
	local env: any = setmetatable(own, { __index = GLOBALS })
	local chunk = assert(loadstring(src, name))
	setfenv(chunk, env)
	return chunk()
end

local ClubRigConfig = loaded(configSrc, "ClubRigConfig", {
	["./ClubRigNames"] = ClubRigNames,
	["../DalbitShared/Kit"] = Kit,
})
local ClubRigLook = loaded(lookSrc, "ClubRigLook", {
	["./ClubNames"] = ClubNames,
	["./ClubRigHook"] = {},
	["./ClubRigState"] = {},
	["./Show/Coord/CoordNames"] = CoordNames,
	["./CoordVenueLamps"] = CoordVenueLamps,
	["./Show/FlashGuard"] = FlashGuard,
	["../DalbitShared/BuildNames"] = BuildNames,
})
local StadiumStrobes = loaded(strobesSrc, "StadiumStrobes", {
	["./ClubWarn"] = ClubWarn,
	["./CoordVenueLamps"] = CoordVenueLamps,
	["./Show/FlashGuard"] = FlashGuard,
	["./Show/RoomNames"] = RoomNames,
	["./RigWatch"] = { add = function() end },
	["./RoomBus"] = {},
	["../DalbitShared/BuildNames"] = BuildNames,
})

local function venueDeps(venue: any): any
	local room, manifest, kit
	if venue == Kit.ShowVenues.eclipse then
		room, manifest = EclipseRoom.build(Plan, Kit, warnLine), EclipseManifest.build(Plan, Kit)
		kit = { Detail = D, ClubLife = Kit.ClubLife, Sound = Kit.Sound }
	else
		local beams = VenueBeams.of(venue, ClubWarn.new("flash_cap", warnLine))
		room = SeoulRoom.build(SeoulPlan, Kit, warnLine)
		manifest = VenueBeams.manifest(SeoulManifest.build(SeoulPlan, Kit), beams, warnLine)
		kit = VenueBeams.kit({ Detail = D, ClubLife = Kit.ClubLife, Sound = Kit.Sound }, beams)
	end
	return {
		venueId = venue.Id,
		show = venue.Show,
		kit = kit,
		manifest = manifest,
		hardTracks = Kit.Sound.Party[venue.Lists.Hard],
		tracks = TrackData,
		baselineSource = function(_i: string, _t: number, _b: number): any
			return { intensity = 0 }
		end,
		speedScale = 1,
		room = room,
		trackCues = RaveShow.showCues(venue.Show.Cues, ClubWarn.new("flash_cap", warnLine)),
		warn = warnLine,
	}
end

-- the sample of the venue's tracks with data (SampleTracks), each once in order
local function tracksOf(venue: any): { string }
	local seen, list = {}, {}
	for _, source in { Kit.Sound.Party[venue.Lists.Hard], Kit.Sound.Playlists[venue.Lists.Club] } do
		for _, key in source do
			if seen[key] == nil and TrackData[key] ~= nil then
				seen[key] = true
				table.insert(list, key)
			end
		end
	end
	table.sort(list)
	return SampleTracks.take(list)
end

local function compiled(deps: any, key: string, comfort: any): any
	return VenueTrack.compile(deps, key, TrackData[key].duration, comfort, ClubWarn.new("compile", warnLine))
end

-- the samples in a drop look of the laser engine (LaserNames.Phase.Drop)
type PatternsSeen = { drops: number }

-- this sample's laser engine frame under reduce motion (the stadium's): no beam in a flash or white, and the drops counted
local function calmLasers(deps: any, room: any, song: number, key: string, seen: PatternsSeen)
	local host = deps.room.laserHost
	if host == nil then
		return
	end
	local engine, map = LaserHost.engine(host, key, TrackData[key])
	if engine == nil or map == nil then
		return
	end
	local beat = BeatMap.beatAt(map, song)
	if beat == nil then
		return
	end
	local out =
		LaserEngine.evaluate(engine, { beat = beat, songTime = song, reduceMotion = true, force = nil }, room.laserGate)
	local where = key .. " at " .. song
	for _, beams in out.beams do
		for _, b in beams do
			if b.lit then
				eq(b.flash, false, where .. " a beam's flash")
				eq(b.colour == LaserNames.Colour.White, false, where .. " a white beam")
			end
		end
	end
	for _, step in engine.steps do
		if step.phase == LaserNames.Phase.Drop and beat >= step.startBeat and beat < step.endBeat then
			seen.drops += 1
		end
	end
end

for _, venueId in { "eclipse", "hanmadang" } do
	local venue = Kit.ShowVenues[venueId]
	local flash = venue.Show.Flash
	local deps = venueDeps(venue)
	local keys = tracksOf(venue)
	local normalPolicy = { flashMaxRate = flash.MaxRate, reduceMotion = false }
	local calmPolicy = { flashMaxRate = flash.CalmRate, reduceMotion = true }
	local shared: { [string]: any } = {}

	-- the key's track, compiled on the first ask under normal policy and kept only once that succeeds, with its room
	-- under comfort: so a test's result doesn't depend on which test ran first, or on whether the other failed
	local function sharedTrack(key: string, comfort: any): any
		local t = shared[key]
		if t == nil then
			t = compiled(deps, key, normalPolicy)
			shared[key] = t
		end
		if VenueTrack.comfortChanged(t, comfort) then
			VenueTrack.compileRoom(deps, t, comfort, ClubWarn.new("compile", warnLine))
		end
		return t
	end

	-- a track compiled for reduce motion accepts no flash and its strobe is 0 at every sample
	local function assertCalm(key: string, t: any, seen: PatternsSeen)
		local room = assert(t.room, key)
		eq(next(FlashGuard.acceptedIds(room.calmFlash)), nil, key .. " accepted")
		eq(#t.onsetTimes, 0, key .. " head onsets")
		local sample, state, inputs = t.sample, t.state, t.inputs
		for i = 0, math.floor(TrackData[key].duration * SAMPLE_RATE) do
			local song = i / SAMPLE_RATE
			if Beat.sample(t.clock, song, sample) and Semantic.at(room.semantic, song, state) then
				inputs.beat, inputs.beatSeconds = sample.beat, sample.period
				inputs.accent = state.accent or RoomNames.Accent.AccentA
				inputs.allAccent, inputs.energy = state.allAccent, state.energy
				inputs.reduceMotion, inputs.flashMaxRate = true, flash.CalmRate
				RoomShow.evaluate(room, song, inputs)
				eq(room.output.strobe, 0, key .. " strobe at " .. song)
				calmLasers(deps, room, song, key, seen)
			end
		end
	end

	test(venueId .. ": normal play's accepted flashes stand at least 1 / MaxRate apart on each emitter", function()
		assert(#keys > 0, "no tracks")
		local gap = 1 / flash.MaxRate
		local total = 0
		for _, key in keys do
			local room = assert(sharedTrack(key, normalPolicy).room, key)
			for emitter, times in FlashGuard.emitterTimes(room.flash) do
				for k = 2, #times do
					local apart = times[k] - times[k - 1]
					assert(apart >= gap, key .. ": " .. emitter .. " flashed " .. apart .. " s apart at " .. times[k])
				end
				total += #times
			end
			if deps.room.laserHost ~= nil then
				-- the venue's laser engine (the stadium's, ECLIPSE's while it takes the lasers over) names each onset's
				-- lasers, so each laser is limited on its own
				for _, onset in room.onsets[RoomNames.RoomFamily.Lasers] do
					local named = onset.emitters
					assert(named ~= nil and #named > 0, key .. ": laser onset " .. onset.id .. " names no laser")
				end
			end
		end
		assert(total > 0, "no flash was accepted on any track")
	end)

	-- b2-lamp-compile block (brief 55 items 6 and 7): every flashing family names its emitters, so no key is a family's
	-- shared schedule; the heads' alternations (alternating, paired, HAMMER's A and B) are limited per head
	test(venueId .. ": every flash onset names its emitters, and no family shares one key", function()
		assert(#keys > 0, "no tracks")
		local headsSeen, headsKept = 0, 0
		for _, key in keys do
			local room = assert(sharedTrack(key, normalPolicy).room, key)
			local times = FlashGuard.emitterTimes(room.flash)
			local F = RoomNames.RoomFamily
			for _, family: RoomNames.RoomFamily in { F.Heads, F.Lasers, F.Architecture, F.Events } do
				eq(times[FlashGuard.emitterKey(family, nil)], nil, key .. ": the family key " .. family)
				for _, onset in room.onsets[family] or {} do
					local named = onset.emitters
					assert(named ~= nil and #named > 0, key .. ": " .. family .. " onset " .. onset.id .. " names none")
				end
			end
			for _, onset in room.onsets[RoomNames.RoomFamily.Heads] do
				headsSeen += 1
				if FlashGuard.accepted(room.flash, RoomShow.requestId(RoomNames.RoomFamily.Heads, onset.id)) then
					headsKept += 1
				end
			end
		end
		print(string.format("      %s: %d of %d head onsets kept", venueId, headsKept, headsSeen))
		assert(headsSeen > 0, "no head onsets")
	end)
	-- end of the b2-lamp-compile block

	test(venueId .. ": under reduce motion no flash is accepted and the strobe is 0 at every sample", function()
		assert(#keys > 0, "no tracks")
		-- how many samples fell in the laser engine's drop looks
		local seen: PatternsSeen = { drops = 0 }
		for _, key in keys do
			assertCalm(key, sharedTrack(key, calmPolicy), seen)
			shared[key] = nil -- the last read in file order; a later ask would compile it again, to the same result
		end
		assertCalm(keys[1], compiled(deps, keys[1], calmPolicy), seen)
		if deps.room.laserHost ~= nil then
			assert(seen.drops > 0, "no track played a drop look of the laser engine under reduce motion")
		end
	end)

	test(venueId .. ": the comfort pair recompiles on a live toggle, each way", function()
		local normal = { flashMaxRate = Comfort.flashRate(flash, false), reduceMotion = false }
		local calm = { flashMaxRate = Comfort.flashRate(flash, true), reduceMotion = true }
		eq(normal.flashMaxRate, flash.MaxRate, "normal rate")
		eq(calm.flashMaxRate, flash.CalmRate, "calm rate")
		local key = keys[1]
		local t = compiled(deps, key, normal)
		eq(VenueTrack.comfortChanged(t, normal), false, "unchanged")
		eq(VenueTrack.comfortChanged(t, calm), true, "to calm")
		VenueTrack.compileRoom(deps, t, calm, ClubWarn.new("compile", warnLine))
		eq(t.reduceMotion, true, "the track's reduce motion")
		eq(t.flashMaxRate, flash.CalmRate, "the track's rate")
		eq(VenueTrack.comfortChanged(t, normal), true, "back")
	end)
end

-- ---- ClubRigLook: each lamp's own flash limit (brief 55 items 6, 7 and 23) ----

local LOOK_STROBES, LOOK_HEADS = 2, 2 -- the lamps a look state carries

-- a frame's state for ClubRigLook.flashes under the Strobe cue, with LOOK_STROBES strobes and LOOK_HEADS heads, each
-- keyed as ClubRigState keys them
local function lookState(calm: boolean): any
	local cfg = table.clone(ClubRigConfig.read(function(_name: string): any
		return 1
	end))
	cfg.flashOn = FLASH_ON
	local strobeKeys, headKeys = {}, {}
	for i = 1, LOOK_STROBES do
		strobeKeys[i] = FlashGuard.emitterKey(RoomNames.RoomFamily.Architecture, BuildNames.Rig.Strobes .. i)
	end
	for i = 1, LOOK_HEADS do
		headKeys[i] = FlashGuard.emitterKey(RoomNames.RoomFamily.Heads, tostring(i))
	end
	return {
		cfg = cfg,
		cue = ClubNames.Cue.Strobe,
		clock = 0,
		dt = FRAME,
		dropUntil = -math.huge,
		raveFlash = false,
		calm = calm,
		emitters = FlashGuard.emitters(),
		strobeKeys = strobeKeys,
		headKeys = headKeys,
		strobeLit = table.create(LOOK_STROBES, false),
		headOn = table.create(LOOK_HEADS, false),
		headLit = table.create(LOOK_HEADS, false),
	}
end

-- every lamp's key in a look state, the strobes' then the heads'
local function lookKeys(s: any): { string }
	local keys = table.clone(s.strobeKeys)
	table.move(s.headKeys, 1, #s.headKeys, #keys + 1, keys)
	return keys
end

-- whether the lamp at place i of the keys lookKeys gives is lit this frame
local function lampLit(s: any, i: number): boolean
	local strobes = #s.strobeKeys
	return if i <= strobes then s.strobeLit[i] else s.headLit[i - strobes]
end

test("ClubRigConfig: the lamps' rate is the cap's, the ramp the floor's, whatever the built attribute says", function()
	local cfg = lookState(false).cfg
	eq(cfg.flashRate, D.FLASH_CAP_RATE, "flashRate")
	eq(cfg.calmRate, D.FLASH_CALM_RATE, "calmRate")
	eq(cfg.flashGap, 1 / D.FLASH_CAP_RATE, "flashGap")
	eq(cfg.rampGap, 1 / D.FLASH_CALM_RATE, "rampGap")
end)

test("ClubRigLook: no lamp flashes under reduce motion with the Strobe cue", function()
	local s = lookState(true)
	for i = 1, SECONDS / FRAME do
		s.clock = i * FRAME
		ClubRigLook.flashes(s)
		for k in lookKeys(s) do
			eq(lampLit(s, k), false, "lamp " .. k)
		end
		eq(s.flashing or s.headFlashing, false, "any lamp")
		eq(next(s.emitters), nil, "no flash started")
	end
end)

-- one frame of the look at frame time dt
local function lookFrame(s: any, dt: number)
	s.dt = dt
	s.clock += dt
	ClubRigLook.flashes(s)
end

-- each lamp's start times over a run of frames (by place in lookKeys), each start lit on its own frame
local function lookStarts(s: any, dt: number, frames: number): { { number } }
	local keys = lookKeys(s)
	local starts = {}
	for k in keys do
		starts[k] = {}
	end
	for _ = 1, frames do
		lookFrame(s, dt)
		for k, key in keys do
			if s.emitters[key] == s.clock then
				assert(lampLit(s, k), "lamp " .. k .. "'s start unlit at " .. s.clock)
				table.insert(starts[k], s.clock)
			end
		end
	end
	return starts
end

for _, dt in FRAMES do
	local fps = math.round(1 / dt)
	test(
		"ClubRigLook at " .. fps .. " frames a second: each lamp starts on the first frame a strict gap allows",
		function()
			local s = lookState(false)
			local gap = 1 / s.cfg.flashRate
			local all = lookStarts(s, dt, math.round(SECONDS / dt))
			for k, starts in all do
				print(string.format("      ClubRigLook at %d, lamp %d: %d starts in %d s", fps, k, #starts, SECONDS))
				assert(#starts >= math.floor(SECONDS / (gap + dt)), "lamp " .. k .. ": " .. #starts .. " starts")
				assert(#starts <= D.FLASH_CAP_RATE * SECONDS, "lamp " .. k .. ": " .. #starts .. " starts")
				for i = 2, #starts do
					local apart = starts[i] - starts[i - 1]
					assert(apart >= gap, "lamp " .. k .. ": starts " .. apart .. " apart")
					assert(apart < gap + dt + SLACK, "lamp " .. k .. ": a start late, " .. apart .. " apart")
				end
				-- under the Strobe cue every lamp asks on every frame, so all start together
				eq(#starts, #all[1], "lamp " .. k .. "'s starts beside lamp 1's")
			end
		end
	)

	test("ClubRigLook at " .. fps .. " frames a second: each start its own flash, dark between them", function()
		local s = lookState(false)
		local keys = lookKeys(s)
		local flashes, started, wasOn = {}, {}, {}
		for k in keys do
			flashes[k], started[k], wasOn[k] = 0, 0, false
		end
		for _ = 1, math.round(SECONDS / dt) do
			lookFrame(s, dt)
			for k, key in keys do
				if s.emitters[key] == s.clock then
					started[k] += 1
				end
				local on = lampLit(s, k)
				if on and not wasOn[k] then
					flashes[k] += 1
				end
				wasOn[k] = on
			end
		end
		for k in keys do
			eq(flashes[k], started[k], "lamp " .. k .. "'s flashes seen for its starts")
		end
	end)

	test("ClubRigLook at " .. fps .. " frames a second: no start under reduce motion", function()
		local s = lookState(true)
		for k, starts in lookStarts(s, dt, math.round(SECONDS / dt)) do
			eq(#starts, 0, "lamp " .. k .. "'s starts")
		end
		eq(s.flashing or s.headFlashing, false, "lit")
	end)
end

test("ClubRigLook: a start after the lamps were idle sets each lamp's limit, the next a whole gap after it", function()
	local s = lookState(false)
	local gap = 1 / s.cfg.flashRate
	lookFrame(s, FRAME)
	local first = s.clock
	s.cue = ClubNames.Cue.Hold
	while s.clock - first < gap * 1.5 do
		lookFrame(s, FRAME)
	end
	s.cue = ClubNames.Cue.Strobe
	lookFrame(s, FRAME)
	local late = s.clock
	for _, key in lookKeys(s) do
		eq(s.emitters[key], late, key .. ": the late start sets its limit")
	end
	for k, starts in lookStarts(s, FRAME, math.round(gap / FRAME) + 1) do
		assert(#starts > 0, "lamp " .. k .. ": a start after it")
		assert(starts[1] - late >= gap, "lamp " .. k .. ": the next start " .. starts[1] - late .. " after it")
	end
end)

test("ClubRigLook: a head's flash takes no strobe's turn, and a head and a strobe start on the same frame", function()
	-- the heads flash on the bus's headDown alone; a frame later a drop flashes the strobes too
	local s = lookState(false)
	s.cue = BuildNames.Rig.CueDefault
	s.cones = { headDown = true, headBoost = nil }
	lookFrame(s, FRAME)
	eq(s.headLit[1], true, "the heads start")
	eq(s.strobeLit[1], false, "the strobes are not down")
	s.dropUntil = math.huge
	lookFrame(s, FRAME)
	for i, key in s.strobeKeys do
		eq(s.emitters[key], s.clock, "strobe " .. i .. " starts a frame after the heads")
		eq(s.strobeLit[i], true, "strobe " .. i .. " lit")
	end
	-- from rest, the Strobe cue starts every head and every strobe on its first frame
	local t = lookState(false)
	lookFrame(t, FRAME)
	for _, key in lookKeys(t) do
		eq(t.emitters[key], t.clock, key .. " starts on the first frame")
	end
end)

for _, dt in { LONG_FRAME, HITCH } do
	test(
		string.format("ClubRigLook at %.3f s a frame: one start a frame at most, each lit, a strict gap apart", dt),
		function()
			local s = lookState(false)
			local frames = math.round(SECONDS / dt)
			local gap = 1 / s.cfg.flashRate
			for k, starts in lookStarts(s, dt, frames) do
				print(
					string.format(
						"      ClubRigLook at %.3f s a frame, lamp %d: %d starts in %d s",
						dt,
						k,
						#starts,
						SECONDS
					)
				)
				assert(#starts <= frames, #starts .. " starts in " .. frames .. " frames")
				assert(#starts <= D.FLASH_CAP_RATE * SECONDS, #starts .. " starts in " .. SECONDS .. " seconds")
				for i = 2, #starts do
					assert(
						starts[i] - starts[i - 1] >= gap,
						"lamp " .. k .. ": starts " .. starts[i] - starts[i - 1] .. " apart"
					)
				end
			end
		end
	)
end

-- ---- end of ClubRigLook's per-lamp block ----

test("the fan and the beams rise over the floor's gap, not the cap's", function()
	local s = lookState(false)
	local cfg = s.cfg
	cfg.laserFade, cfg.beamEase, cfg.beamSwell, cfg.beamSoft, cfg.glowMin, cfg.spreadMin = 1, 1, 1, 0, 0, 0
	s.dt, s.lvl, s.burst, s.fan, s.beamLvl, s.swellLift, s.move = FRAME, 1, false, 0, 0, 0, 1
	ClubRigLook.levels(s)
	local want = FRAME * D.FLASH_CALM_RATE
	assert(math.abs(s.fan - want) < SLACK, "fan " .. s.fan)
	assert(math.abs(s.beamLvl - want) < SLACK, "beam " .. s.beamLvl)
end)

test("STROBE BURST under reduce motion: the stadium holds lit steady and its strobes stay off", function()
	local K = ClubLightsNames.Kind
	local A = ClubLightsNames.Attr
	local AT, TRACK = 1000, "TestTrack"
	local venue = Kit.ShowVenues.hanmadang
	local s = StadiumLightsRules.new({
		flashGap = 1 / venue.Show.Flash.MaxRate,
		flashOn = FLASH_ON,
		warn = function(_reason: string, _what: string?) end,
	})
	local attrs: { [string]: any } = {
		[A.Kind] = K.Strobe,
		[A.At] = AT,
		[A.Until] = AT + ClubLightsConfig.Span[K.Strobe],
	}
	local function read(name: string): unknown
		return attrs[name]
	end
	StadiumLightsRules.read(s, read)
	for i = 0, ClubLightsConfig.Span[K.Strobe] / FRAME - 1 do
		local over = StadiumLightsRules.step(s, TRACK, 0, true, AT + i * FRAME, read)
		assert(over ~= nil and over.hold and over.lit == true, "held lit")
		eq(StadiumStrobes.lit(nil, over, true), false, "the strobes under the cue")
	end
	-- no cue: the bus's strobe is nil under reduce motion (RoomStrobe's)
	eq(StadiumStrobes.lit(nil, nil, true), false, "the strobes with no cue")
end)

-- the flashes STROBE BURST shows at frame time dt, its first frame phase seconds after the cue's At: how many rises of lit
-- in the cue's span, and how many of the flash gate's lit windows no frame landed in
local function burstFlashes(dt: number, phase: number): (number, number)
	local K = ClubLightsNames.Kind
	local A = ClubLightsNames.Attr
	local AT, TRACK = 1000, "TestTrack"
	local venue = Kit.ShowVenues.hanmadang
	local gap, on = 1 / venue.Show.Flash.MaxRate, FLASH_ON
	local s = StadiumLightsRules.new({
		flashGap = gap,
		flashOn = on,
		warn = function(_reason: string, _what: string?) end,
	})
	local span = ClubLightsConfig.Span[K.Strobe]
	local attrs: { [string]: any } = { [A.Kind] = K.Strobe, [A.At] = AT, [A.Until] = AT + span }
	local function read(name: string): unknown
		return attrs[name]
	end
	StadiumLightsRules.read(s, read)
	local rises, wasLit, hit = 0, false, {}
	local t = phase
	while t < span - SLACK do
		local over = StadiumLightsRules.step(s, TRACK, 0, false, AT + t, read)
		assert(over ~= nil and over.hold, "the cue runs at " .. t)
		local lit = over.lit == true
		if lit and not wasLit then
			rises += 1
		end
		if lit then
			hit[math.floor(t / gap)] = true
		end
		wasLit = lit
		t += dt
	end
	local missed = 0
	for w = 0, math.floor((span - SLACK) / gap) do
		if hit[w] == nil and w * gap + on >= phase then
			missed += 1
		end
	end
	return rises, missed
end

test(
	"STROBE BURST: at 60, 30 and 24 frames a second the cap holds, and no lit window is missed where a frame is shorter than a flash",
	function()
		local span = ClubLightsConfig.Span[ClubLightsNames.Kind.Strobe]
		local shorter = 0
		for _, dt in FRAMES do
			for _, phase in { 0, dt / 2 } do
				local rises, missed = burstFlashes(dt, phase)
				print(
					string.format(
						"      burst at %d (phase %.3f): %d flashes, %d windows missed in %.1f s",
						math.round(1 / dt),
						phase,
						rises,
						missed,
						span
					)
				)
				if dt < FLASH_ON then
					shorter += 1
					eq(missed, 0, "windows missed")
				end
				assert(rises <= D.FLASH_CAP_RATE * span + 1, rises .. " flashes in " .. span .. " seconds")
			end
		end
		assert(shorter > 0, "no frame rate shorter than a flash")
	end
)

test("STROBE BURST: a frame longer than FLASH_ON can miss a window, and stays under the cap", function()
	local span = ClubLightsConfig.Span[ClubLightsNames.Kind.Strobe]
	assert(LONG_FRAME > FLASH_ON, "the long frame")
	local rises, missed = burstFlashes(LONG_FRAME, 0)
	print(
		string.format(
			"      burst at %d: %d flashes, %d windows missed in %.1f s",
			math.round(1 / LONG_FRAME),
			rises,
			missed,
			span
		)
	)
	assert(missed > 0, "this rate misses windows")
	assert(rises <= D.FLASH_CAP_RATE * span, rises .. " flashes in " .. span .. " seconds")
end)

-- ---------------------------------------------------------------- per-lamp limits (brief 55 items 6, 7 and 23)
-- the stadium's bars' strobes over two bars, each its own emitter, on one flash limiter state at the venue's MaxRate
local BARS = { key = "bars", samples = { BarA = 1, BarB = 2 } }
local function barStrobes(venue: any): any
	return StadiumStrobes.new({
		venueId = venue.Id,
		bars = BARS,
		watch = {},
		warn = warnLine,
		emitters = FlashGuard.emitters(),
		maxRate = venue.Show.Flash.MaxRate,
		flashOn = FLASH_ON,
	} :: any)
end
-- a light on the bar named bar, counting its on-edges' handle-clock times into times
local function edgeLight(strobes: any, bar: string, times: { number }): any
	local light: any = setmetatable({}, {
		__newindex = function(_: any, key: string, on: boolean)
			eq(key, "Enabled", "the property written")
			if on then
				table.insert(times, strobes.clock)
			end
		end,
	})
	strobes.lights[light] = strobes.bars[bar]
	return light
end
-- whether every pair of times stands at least gap apart
local function spaced(times: { number }, gap: number): boolean
	for i = 2, #times do
		if times[i] - times[i - 1] < gap - SLACK then
			return false
		end
	end
	return true
end

test("STROBE BURST: an uneven run's flashes reach each bar's strobe light as edges, each bar within its gap", function()
	local K = ClubLightsNames.Kind
	local A = ClubLightsNames.Attr
	local AT, TRACK = 1000, "TestTrack"
	local venue = Kit.ShowVenues.hanmadang
	local span = ClubLightsConfig.Span[K.Strobe]
	local gap = 1 / venue.Show.Flash.MaxRate
	local s = StadiumLightsRules.new({
		flashGap = gap,
		flashOn = FLASH_ON,
		warn = function(_reason: string, _what: string?) end,
	})
	local attrs: { [string]: any } = { [A.Kind] = K.Strobe, [A.At] = AT, [A.Until] = AT + span }
	local function read(name: string): unknown
		return attrs[name]
	end
	StadiumLightsRules.read(s, read)
	local strobes = barStrobes(venue)
	local timesA, timesB = {}, {}
	edgeLight(strobes, "BarA", timesA)
	edgeLight(strobes, "BarB", timesB)
	-- two gaps a cycle, each gap with a frame in its dark part (from FLASH_ON to the next gap), so every period's flash
	-- shows as an edge; the frames run 0.3 to 0.8 of a gap, over FLASH_ON in places
	local frames = { 0.8 * gap, 0.3 * gap, 0.6 * gap, 0.3 * gap }
	local t, k = 0, 1
	-- the burst's own rises, and the edges a strict gap gives while lit stands (the limiter's rule, worked here by hand:
	-- a dark bar asks each lit frame)
	local rises, kept, wasLit, lastKept, barOn = 0, 0, false, -math.huge, false
	while t < span - SLACK do
		local over = StadiumLightsRules.step(s, TRACK, 0, false, AT + t, read)
		StadiumStrobes.own(strobes, false, frames[k])
		local lit = StadiumStrobes.lit(nil, over, false, nil)
		if lit and not wasLit then
			rises += 1
		end
		if not lit then
			barOn = false
		elseif not barOn and strobes.clock - lastKept >= gap then
			barOn, kept, lastKept = true, kept + 1, strobes.clock
		end
		wasLit = lit
		StadiumStrobes.write(strobes, lit, StadiumStrobes.held(nil, over))
		t += frames[k]
		k = k % #frames + 1
	end
	print(
		string.format(
			"      burst on two bars, uneven frames: %d rises, %d and %d edges in %.1f s",
			rises,
			#timesA,
			#timesB,
			span
		)
	)
	eq(#timesA, #timesB, "the bars, flashing together, flash alike")
	assert(spaced(timesA, gap) and spaced(timesB, gap), "each bar's edges at least its gap apart")
	assert(math.abs(rises - D.FLASH_CAP_RATE * span) <= 1, rises .. " rises")
	eq(#timesA, kept, "every edge a strict gap gives reaches each bar")
end)

test("the bars' strobes: each bar flashes at most once a gap on its own, and none under reduce motion", function()
	local venue = Kit.ShowVenues.hanmadang
	local gap = 1 / venue.Show.Flash.MaxRate
	local strobes = barStrobes(venue)
	local timesA, timesB = {}, {}
	edgeLight(strobes, "BarA", timesA)
	edgeLight(strobes, "BarB", timesB)
	-- BarB flashed just before (its key taken by an earlier flash): the next room flash lights BarA alone
	local keyB = strobes.bars.BarB.key
	assert(FlashGuard.emitter(strobes.deps.emitters, keyB, 0, venue.Show.Flash.MaxRate), "BarB's earlier flash")
	-- the room's strobe on every frame and off every other: each bar's on-edges stay a gap apart
	for i = 1, SECONDS / FRAME do
		StadiumStrobes.own(strobes, true, FRAME)
		local strobe = i % 2 == 0
		StadiumStrobes.write(strobes, StadiumStrobes.lit(strobe, nil, false, true), StadiumStrobes.held(strobe, nil))
		if i == 1 then
			eq(#timesA, 1, "BarA lights")
			eq(#timesB, 0, "BarB, inside its gap, stays dark")
		end
	end
	assert(spaced(timesA, gap) and spaced(timesB, gap), "each bar's edges at least its gap apart")
	assert(#timesA <= SECONDS / gap + 1 and #timesB <= SECONDS / gap + 1, #timesA .. " and " .. #timesB .. " edges")
	assert(#timesB > 0, "BarB flashes once its gap is past")
	-- reduce motion: the bus's strobe is nil (RoomStrobe's), and no own flash or cue shows
	local calm = barStrobes(venue)
	local calmTimes = {}
	edgeLight(calm, "BarA", calmTimes)
	local burst = { dark = false, hold = true, lit = true }
	for _ = 1, SECONDS / FRAME do
		StadiumStrobes.own(calm, true, FRAME)
		StadiumStrobes.write(calm, StadiumStrobes.lit(nil, nil, true, true), StadiumStrobes.held(nil, nil))
		StadiumStrobes.write(calm, StadiumStrobes.lit(nil, burst, true, true), StadiumStrobes.held(nil, burst))
	end
	eq(#calmTimes, 0, "no bar flashes under reduce motion")
end)

test("the LED strips: each strip's hit at most once a gap on its own, and none under reduce motion", function()
	local venue = Kit.ShowVenues.hanmadang
	local rate = venue.Show.Flash.MaxRate
	local state = FlashGuard.emitters()
	local keys = {
		wallA = FlashGuard.emitterKey(RoomNames.RoomFamily.Architecture, "wallA"),
		wallB = FlashGuard.emitterKey(RoomNames.RoomFamily.Architecture, "wallB"),
	}
	local l = VenueLevel.newHit(keys, function(key: string, t: number): boolean
		return FlashGuard.emitter(state, key, t, rate)
	end)
	local last: { [string]: number } = {}
	local clock = 0
	-- a grid beat on every frame: far over the rate
	for i = 1, SECONDS / FRAME do
		clock += FRAME
		VenueLevel.hit(l, false, false, i, FRAME, D.LED_SMOOTH)
		local hits = assert(VenueLevel.strips(l, clock, nil, true), "the strips' hits")
		for wall, v in hits do
			if v == 1 then
				local before = last[wall]
				assert(before == nil or clock - before >= 1 / rate - SLACK, wall .. " within its gap at " .. clock)
				last[wall] = clock
			end
		end
	end
	assert(last.wallA ~= nil and last.wallB ~= nil, "both strips hit")
end)

test("VenueLevel.hit: no strip hit under reduce motion", function()
	local rate = Kit.ShowVenues.hanmadang.Show.Flash.MaxRate
	local state = FlashGuard.emitters()
	local keys = { wall = FlashGuard.emitterKey(RoomNames.RoomFamily.Architecture, "wall") }
	local l = VenueLevel.newHit(keys, function(key: string, t: number): boolean
		return FlashGuard.emitter(state, key, t, rate)
	end)
	local clock = 0
	for _ = 1, SECONDS / FRAME do
		clock += FRAME
		-- BASELINE: no grid under reduce motion, no hit source
		eq(VenueLevel.hit(l, false, false, nil, FRAME, D.LED_SMOOTH), nil, "BASELINE")
		eq(VenueLevel.strips(l, clock, nil, true), nil, "BASELINE's strips")
	end
	for _ = 1, SECONDS / FRAME do
		clock += FRAME
		-- a scene's row: no flash accepted, no strip hit
		eq(VenueLevel.hit(l, true, false, nil, FRAME, D.LED_SMOOTH), 0, "a row")
		eq(assert(VenueLevel.strips(l, clock, nil, true), "a row's strips").wall, 0, "a row's strip")
	end
end)

test("RigCache: the gate by reduce motion, and the comfort rate", function()
	-- a rig with no parts: its pit's box takes the arithmetic the cache's read does, every other attribute a number
	local PIT: any = setmetatable({ Y = 0 }, {
		__add = function(a: any): any
			return a
		end,
		__sub = function(a: any): any
			return a
		end,
		__div = function(a: any): any
			return a
		end,
	})
	local R = RaveRigNames.RigAttr
	local rigScript: any = {
		GetAttribute = function(_: any, name: string): any
			return if name == R.PitBox then { Position = PIT } elseif name == R.PitSize then PIT else 1
		end,
	}
	local rigModel: any = {
		FindFirstChild = function(): any
			return nil
		end,
	}
	local function plateDir(wx: number, wz: number): (number, number)
		local x, y = BuildingFrame.worldVectorToPlate(Kit.Building, wx, 0, wz)
		return x, y
	end
	local c = RigCache.build(rigModel, rigScript, {} :: any, function() end, Kit.ClubLife.Show.Flash, plateDir)
	eq(RigCache.gap(c, false), 1 / D.FLASH_CAP_RATE, "normal gap")
	eq(RigCache.gap(c, true), 1 / D.FLASH_CALM_RATE, "calm gap")
	eq(RigCache.flashRate(c, false), D.FLASH_CAP_RATE, "normal rate")
	eq(RigCache.flashRate(c, true), D.FLASH_CALM_RATE, "calm rate")
end)

test("StadiumLightsCues: every venue with a Config takes the cap's gap for its STROBE BURST", function()
	local function service(): any
		return {
			ChildAdded = {
				Connect = function(): any
					return { Disconnect = function() end }
				end,
			},
			FindFirstChild = function(): any
				return nil
			end,
		}
	end
	local game: any = {
		GetService = function(): any
			return service()
		end,
	}
	local Cues = loaded(cuesSrc, "StadiumLightsCues", {
		["./ClubLightsNames"] = ClubLightsNames,
		["./ClubRave"] = ClubRave,
		["./ClubWarn"] = ClubWarn,
		["./Show/Laser/LaserForce"] = LaserForce,
		["./Show/Laser/LaserNames"] = LaserNames,
		["./Show/RoomTypes"] = RoomTypes,
		["./StadiumLightsRules"] = StadiumLightsRules,
		["../DalbitMix/ListenerClock"] = {
			-- start never reads the clock, so a fixed one stands in
			now = function(): number
				return 0
			end,
		},
		["../DalbitShared/Kit"] = Kit,
		["../DalbitShared/Scope"] = Scope,
	}, { game = game })
	local venues = 0
	for id, venue in Kit.ShowVenues do
		if venue.Names.Config ~= nil then
			local h = assert(Cues.start({ venueId = id, entry = venue, projectors = nil, warn = warnLine }), id)
			eq(h.rules.values.flashGap, 1 / D.FLASH_CAP_RATE, id .. "'s gap")
			venues += 1
		end
	end
	assert(venues > 0, "a venue with a Config")
end)

test("DjScreens.client: the screens' pulse keeps the floor's rate", function()
	local line = "local MAX_RATE: number = Kit.Detail.FLASH_CALM_RATE"
	assert(string.find(djScreensSrc, line, 1, true) ~= nil, "DjScreens.client reads " .. line)
end)

test("the rates: both venues read Kit's, the cap over the floor", function()
	assert(D.FLASH_CAP_RATE > D.FLASH_CALM_RATE, "the cap over the floor")
	for id, venue in Kit.ShowVenues do
		local flash = venue.Show.Flash
		eq(flash.MaxRate, D.FLASH_CAP_RATE, id .. " MaxRate")
		eq(flash.CalmRate, D.FLASH_CALM_RATE, id .. " CalmRate")
	end
end)

test("a lamp's lit time and the gate's tolerance both sit inside one emitter's gap", function()
	local gap = 1 / D.FLASH_CAP_RATE
	assert(FLASH_ON > 0, "a flash with no lit time")
	-- a lamp lit for the whole gap at the full rate never goes dark: its flashes run together into one steady light
	assert(FLASH_ON < gap, "a lamp at the full rate never goes dark: lit " .. FLASH_ON .. " of a gap " .. gap)
	for id, venue in Kit.ShowVenues do
		-- a gate reaching half a gap would take a neighbouring flash for the accepted one
		local tolerance = venue.Show.Flash.Tolerance
		assert(tolerance < gap / 2, id .. " Tolerance " .. tolerance .. " reaches half a gap " .. gap / 2)
	end
end)

test("the floors derive from the calm rate, whatever the cap", function()
	local gap = 1 / D.FLASH_CALM_RATE
	assert(D.LASER_FADE >= gap, "LASER_FADE under the floor's gap")
	assert(D.HEAD_BEAM_EASE >= gap, "HEAD_BEAM_EASE under the floor's gap")
	assert(D.WASH_FADE_BARS * D.WASH_BAR >= gap, "the wash's crossfade under the floor's gap")
	local CL = Kit.ClubLife
	eq(CL.Client.CueLead, math.acos(1 - 2 * CL.CueOpen) / math.pi / D.FLASH_CALM_RATE, "CueLead")
end)

-- b2-lamp-compile block (brief 55 items 6 and 7): ECLIPSE's cones flash on ClubRave.coneGrid's grid at RigCache.gap,
-- the venue's per-emitter gap; under either CapMode each cone's group flashes at most once in step * every beats, which
-- is never under that gap at any tempo the tracks play
test("the cones: each cone's flashes stand at least the venue's gap apart under either CapMode", function()
	local fastest = 1 / Kit.ShowVenues.eclipse.Show.Flash.MaxRate
	local C = Kit.ClubLife.Rave.Cones
	local slowest, quickest = math.huge, 0
	for _, key in tracksOf(Kit.ShowVenues.eclipse) do
		local bpm = BeatMap.meanBpm(TrackData[key])
		if bpm ~= nil then
			slowest, quickest = math.min(slowest, bpm), math.max(quickest, bpm)
		end
	end
	assert(quickest > 0, "no track tempo")
	local checked = 0
	for name, CL in C.Levels do
		for _, mode in { ClubRave.CAP_RIG, ClubRave.CAP_CONE } do
			for bpm = math.floor(slowest), math.ceil(2 * quickest) do
				local beatLen = 60 / bpm
				local step, every = ClubRave.coneGrid(CL, { CapMode = mode }, beatLen, fastest)
				local apart = step * every * beatLen
				assert(apart >= fastest - SLACK, string.format("%s %s at %d BPM: %.4f s apart", name, mode, bpm, apart))
				checked += 1
			end
		end
	end
	assert(checked > 0, "no cone level")
end)
-- end of the b2-lamp-compile block

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
