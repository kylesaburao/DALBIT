--!strict
-- Offline tests for a show rig's BASELINE head levels with no ClubRig (studio/club/client/VenueHeadLevels.luau, brief 42
-- answers 143 and 144), on the stadium's own manifest (SeoulManifest over SeoulShowPlan) and Kit's published rave values
-- (ClubRave.params of Kit.ClubLife.Client): a real venue session (VenueShow over Kit.ClubLife.Show) whose heads'
-- BASELINE light is RaveShow.baselineSource over the venue's bus, the levels written there before each step as
-- RigStadium does. It checks: in a BASELINE frame every head's intensity is the level on the bus, and the levels
-- are lit (not 0) and flash (above the cones' Glow at some frame, back to it at another); a hard track (the stadium's
-- Lists.Hard list) runs at Rave, a festival track at Club; under reduce motion every head holds the Glow on every frame
-- (nothing flashing); no track puts every head at 0; a track with no logged analysis holds the Glow, warned once;
-- clear empties the bus's heads; lasersTakeAccent follows the level's fixtures and is true with no level; the venue's
-- event takes the level to Event, level reading nil with no track and under reduce motion; flashBoost's onsets on every
-- hard track, Rave and Event, stay at or under Show.Flash.MaxRate; each head's flash passes its own limiter (a head
-- refused shows none while another flashes, none under reduce motion); the flash gate and the cones' grid run on MaxRate, not
-- on CalmRate. The special moments over them (StadiumMoments): a peak
-- drop's moment takes each lit head (the heads stated here by hand) to the shape's point, computed here by hand for the
-- circle, the fan and the eight on the plan's own floor, black in the lead, in the State's pulse after the drop, blends back
-- to the session's aim over the ease and ends; every other head holds the session's aim, dark through the moment and back
-- over the ease; the pool's look (ConeShape.PoolLook) follows the blend in its steps and takes its strength from the Beams
-- alone; none on a plain drop, under reduce motion or with no track; the writes allocate nothing. The aim comes from
-- the stadium's Beams, not ECLIPSE's values, which stay as they are: every lit beam lands on the floor plane inside the
-- floor's edge over a lap of each shape, within the head's limits and ConeReach. The pools' spacing is
-- studio/club/tests/stadium_render_moment.luau's. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/venue_head_levels.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...` (KitShim). It prints
-- one line per test and ends with the totals; it exits with an error when a test fails.
local Aim = require("../../client/Show/Aim")
local ClubRave = require("../../client/ClubRave")
local ClubWarn = require("../../client/ClubWarn")
local RaveBuses = require("../../client/RaveBuses")
local RaveShow = require("../../client/RaveShow")
local SeoulManifest = require("../../client/SeoulManifest")
local StadiumMoments = require("../../client/StadiumMoments")
local VenueBeams = require("../../client/VenueBeams")
local VenueHeadLevels = require("../../client/VenueHeadLevels")
local VenueLevel = require("../../client/VenueLevel")
local FlashGuard = require("../../client/Show/FlashGuard")
local RoomNames = require("../../client/Show/RoomNames")
local VenueShow = require("../../client/VenueShow")
local ShowNames = require("../../client/Show/ShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")
local TrackData = require("../../client/Show/TrackData")
local SeoulShowPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local MixConfig = require("../../../services/ReplicatedStorage/DalbitMix/MixConfig")
local kitSrc, stubsHostSrc = ...
local Kit = require("../KitShim")(kitSrc, stubsHostSrc)

type ComfortPolicy = ShowTypes.ComfortPolicy

local FRAME = 1 / 30
-- frames run per track: a few seconds, so the cones' flash grid passes several steps
local FRAMES = 300
-- where each run starts in its track: past its intro
local START = 60
-- frames a second of the whole-track flash counts
local RATE_FPS = 30
-- float room on a window's edge
local RATE_TOL = 1e-9
-- seconds a rate is counted over: a rate is flashes a second
local RATE_WINDOW = 1
-- the fastest a player's deck plays (MixConfig): the tempo fader's top, a held nudge's bend and the listener's own bend
local TOP_SPEED = (1 + MixConfig.Tempo.Range + MixConfig.Nudge.Bend) * (1 + MixConfig.Listener.BendMax)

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

local function truthy(v: unknown, what: string)
	if not v then
		error(what, 2)
	end
end

local VENUE = Kit.ShowVenues.hanmadang
local SHOW = Kit.ClubLife.Show
local P = assert(ClubRave.params(Kit.ClubLife.Client), "ClubRave.params on Kit.ClubLife.Client")
local GLOW: number = P.cones.Glow
local MANIFEST = SeoulManifest.build(SeoulShowPlan, nil)
local HEADS = #MANIFEST.fixtures
local KIT = { Detail = Kit.Detail, ClubLife = Kit.ClubLife, Sound = Kit.Sound }
local HARD_LIST: { string } = Kit.Sound.Party[VENUE.Lists.Hard]
local HARD: { [string]: boolean } = {}
for _, key in HARD_LIST do
	HARD[key] = true
end
-- a logged track on the stadium's hard list and one on its festival list (not hard)
local function loggedOf(list: { string }, hard: boolean): string
	for _, key in list do
		if TrackData[key] ~= nil and (HARD[key] == true) == hard then
			return key
		end
	end
	error("no logged track on the list")
end
local HARD_KEY = loggedOf(HARD_LIST, true)
local CLUB_KEY = loggedOf(Kit.Sound.Playlists[VENUE.Lists.Club], false)

-- a bus, the levels writing it and a real session whose heads' BASELINE reads it, warnings collected
local function rig(warnings: { string })
	local function warn(message: string)
		table.insert(warnings, message)
	end
	local bus = RaveBuses.new()
	local source = assert(RaveShow.baselineSource(MANIFEST, function(n: number): (number?, boolean)
		return bus.heads[n], bus.headWhite[n] == true
	end, warn))
	local session = VenueShow.new({
		venueId = VENUE.Id,
		show = SHOW,
		kit = KIT,
		manifest = MANIFEST,
		hardTracks = HARD_LIST,
		tracks = TrackData,
		baselineSource = source,
		warn = warn,
	})
	local levels = VenueHeadLevels.new({
		params = P,
		heads = HEADS,
		hard = HARD,
		tracks = TrackData,
		tempo = Kit.ClubLife.Tempo,
		cues = RaveShow.trackCues(SHOW.Cues, ClubWarn.new("venue_head_levels", warn)),
		flashMaxRate = SHOW.Flash.MaxRate,
		emitters = FlashGuard.emitters(),
		calmRate = SHOW.Flash.CalmRate,
		flashOn = Kit.ClubLife.Show.Flash.OnSeconds,
		warn = warn,
	})
	return bus, session, levels
end

local NORMAL: ComfortPolicy = { flashMaxRate = SHOW.Flash.MaxRate, reduceMotion = false }
local CALM: ComfortPolicy = { flashMaxRate = SHOW.Flash.CalmRate, reduceMotion = true }

-- one frame as RigStadium runs it: the levels on the bus, then the session's BASELINE step
local function frame(
	bus: RaveBuses.Bus,
	session: VenueShow.Session,
	levels: VenueHeadLevels.Levels,
	key: string?,
	t: number,
	comfort: ComfortPolicy,
	energy: number
): VenueShow.Frame
	VenueHeadLevels.write(levels, bus, key, t, energy, comfort.reduceMotion, false)
	return session.step({
		trackKey = key,
		songTime = t,
		duration = nil,
		comfort = comfort,
		jumped = false,
		scene = ShowNames.SceneId.Baseline,
	})
end

-- a run of FRAMES frames: whether every head's intensity was its bus level, the highest and lowest level seen
local function run(key: string, comfort: ComfortPolicy): (boolean, number, number, VenueHeadLevels.Levels, { string })
	local warnings = {}
	local bus, session, levels = rig(warnings)
	truthy(session.prepare(key, nil, comfort), "the session compiles " .. key)
	local same, high, low, energy = true, -math.huge, math.huge, 0
	for i = 0, FRAMES - 1 do
		local f = frame(bus, session, levels, key, START + i * FRAME, comfort, energy)
		energy = f.energy
		truthy(f.headCount == HEADS, "the frame has every head")
		for n = 1, HEADS do
			local level = bus.heads[n]
			same = same and level ~= nil and f.heads[n].intensity == level
			if level ~= nil then
				high, low = math.max(high, level), math.min(low, level)
			end
		end
	end
	return same, high, low, levels, warnings
end

test("in a BASELINE frame each stadium head's intensity is its level, lit and flashing", function()
	local same, high, low = run(CLUB_KEY, NORMAL)
	truthy(same, "every head's intensity is its bus level")
	truthy(high > GLOW, "a head flashes above the Glow (" .. high .. ")")
	truthy(low <= GLOW and high > 0, "the heads come back to the Glow or below (" .. low .. ")")
end)

test("a hard track runs at Rave, a festival track at Club", function()
	local _, _, _, hardLevels = run(HARD_KEY, NORMAL)
	truthy(hardLevels.headCues.frame.level == ClubRave.RAVE, "the hard track's level is Rave")
	local _, _, _, clubLevels = run(CLUB_KEY, NORMAL)
	truthy(clubLevels.headCues.frame.level == ClubRave.CLUB, "the festival track's level is Club")
end)

test("the venue's event takes the level to Event; level is nil with no track and under reduce motion", function()
	local bus, _, levels = rig({})
	VenueHeadLevels.write(levels, bus, HARD_KEY, START, 0, false, true)
	truthy(VenueHeadLevels.level(levels) == ClubRave.EVENT, "the event's level is Event")
	truthy(VenueHeadLevels.state(levels) == levels.headCues.state, "state is the heads' own with a level")
	VenueHeadLevels.write(levels, bus, HARD_KEY, START, 0, false, false)
	truthy(VenueHeadLevels.level(levels) == ClubRave.RAVE, "no event: a hard track's level is Rave")
	VenueHeadLevels.write(levels, bus, CLUB_KEY, START, 0, false, false)
	truthy(VenueHeadLevels.level(levels) == ClubRave.CLUB, "no event: a festival track's level is Club")
	VenueHeadLevels.write(levels, bus, HARD_KEY, START, 0, true, true)
	truthy(VenueHeadLevels.level(levels) == nil, "reduce motion has no level")
	truthy(VenueHeadLevels.state(levels) == nil, "reduce motion has no state")
	VenueHeadLevels.write(levels, bus, nil, START, 0, false, true)
	truthy(VenueHeadLevels.level(levels) == nil, "no track has no level")
	truthy(VenueHeadLevels.state(levels) == nil, "no track has no state")
end)

-- the heads' levels alone over a whole track at the level (one head: the flash grid is every head's): the most onsets of
-- one reader a window holds, as a rate, and the onsets in all
-- one LED strip, its limiter key (the strips' hit test)
local STRIP = "strip"
local STRIP_KEYS = { [STRIP] = FlashGuard.emitterKey(RoomNames.RoomFamily.Architecture, STRIP) }
-- the peak onsets a wall second over the whole track and their count, the song running speed song seconds a wall second
-- (nil: 1) and written the speed write is told (nil: none)
local function peakRate(
	key: string,
	event: boolean,
	onset: (levels: VenueHeadLevels.Levels) -> boolean,
	speed: number?,
	written: number?
): (number, number)
	local rate = if speed ~= nil then speed else 1
	local bus = RaveBuses.new()
	local levels = VenueHeadLevels.new({
		params = P,
		heads = 1,
		hard = HARD,
		tracks = TrackData,
		tempo = Kit.ClubLife.Tempo,
		cues = RaveShow.trackCues(SHOW.Cues, ClubWarn.new("venue_head_levels", function() end)),
		flashMaxRate = SHOW.Flash.MaxRate,
		emitters = FlashGuard.emitters(),
		calmRate = SHOW.Flash.CalmRate,
		flashOn = Kit.ClubLife.Show.Flash.OnSeconds,
		warn = function() end,
	})
	local window = RATE_WINDOW
	local times: { number } = {}
	local most, was = 0, false
	for i = 0, math.floor(TrackData[key].duration / rate * RATE_FPS) do
		local t = i / RATE_FPS
		VenueHeadLevels.write(levels, bus, key, t * rate, 1, false, event, written)
		local now = onset(levels)
		if now and not was then
			table.insert(times, t)
			local inWindow = 0
			for k = #times, 1, -1 do
				if t - times[k] >= window - RATE_TOL then
					break
				end
				inWindow += 1
			end
			most = math.max(most, inWindow)
		end
		was = now
	end
	return most / window, #times
end

test("a beat flash's boost is the level's and no faster than Show.Flash.MaxRate, at Rave and Event", function()
	local function flashOf(levels: VenueHeadLevels.Levels): boolean
		return VenueHeadLevels.flashBoost(levels, true, false) ~= nil
	end
	local top, count = 0, 0
	for _, key in HARD_LIST do
		if TrackData[key] ~= nil then
			for _, event in { false, true } do
				local rate, onsets = peakRate(key, event, flashOf)
				truthy(rate <= SHOW.Flash.MaxRate, key .. "'s boost onsets peak at " .. rate .. " a second")
				top, count = math.max(top, rate), count + onsets
			end
		end
	end
	truthy(count > 0, "the hard tracks have beat flashes")
	print("BOOST peak " .. top .. " a second over " .. count .. " onsets, cap " .. SHOW.Flash.MaxRate)
	local bus = RaveBuses.new()
	local _, _, levels = rig({})
	VenueHeadLevels.write(levels, bus, HARD_KEY, START, 0, false, true)
	truthy(
		VenueHeadLevels.flashBoost(levels, false, true) == P.levels[ClubRave.EVENT].FlashBoost,
		"a hit at Event: Event's"
	)
	truthy(VenueHeadLevels.flashBoost(levels, false, false) == nil, "a scene with no hit: none")
	VenueHeadLevels.write(levels, bus, CLUB_KEY, START, 0, false, false)
	truthy(VenueHeadLevels.flashBoost(levels, false, true) == nil, "Club: none, on a hit too")
end)

test("at the deck's top speed the heads' flashes stay at or under Show.Flash.MaxRate in wall time", function()
	local function flashOf(levels: VenueHeadLevels.Levels): boolean
		return VenueHeadLevels.flashBoost(levels, true, false) ~= nil
	end
	truthy(TOP_SPEED > 1, "the deck's top speed is above 1: " .. TOP_SPEED)
	local top, count = 0, 0
	for _, key in HARD_LIST do
		if TrackData[key] ~= nil then
			for _, event in { false, true } do
				local rate, onsets = peakRate(key, event, flashOf, TOP_SPEED, TOP_SPEED)
				truthy(rate <= SHOW.Flash.MaxRate, key .. "'s boost onsets peak at " .. rate .. " a wall second")
				top, count = math.max(top, rate), count + onsets
			end
		end
	end
	truthy(count > 0, "the hard tracks have beat flashes")
	print("TOP SPEED " .. TOP_SPEED .. ": BOOST peak " .. top .. " a wall second over " .. count .. " onsets")
end)

test("at speed 1 every output is the same as with no speed", function()
	local function levelsOf(): VenueHeadLevels.Levels
		return VenueHeadLevels.new({
			params = P,
			heads = HEADS,
			hard = HARD,
			tracks = TrackData,
			tempo = Kit.ClubLife.Tempo,
			cues = RaveShow.trackCues(SHOW.Cues, ClubWarn.new("venue_head_levels", function() end)),
			flashMaxRate = SHOW.Flash.MaxRate,
			emitters = FlashGuard.emitters(),
			calmRate = SHOW.Flash.CalmRate,
			flashOn = Kit.ClubLife.Show.Flash.OnSeconds,
			warn = function() end,
		})
	end
	local plain, one = levelsOf(), levelsOf()
	local plainBus, oneBus = RaveBuses.new(), RaveBuses.new()
	local frames = 0
	for _, event in { false, true } do
		for i = 0, math.floor(TrackData[HARD_KEY].duration * RATE_FPS) do
			local t = i / RATE_FPS
			VenueHeadLevels.write(plain, plainBus, HARD_KEY, t, 1, false, event)
			VenueHeadLevels.write(one, oneBus, HARD_KEY, t, 1, false, event, 1)
			local at = HARD_KEY .. " at " .. t
			truthy(VenueHeadLevels.level(plain) == VenueHeadLevels.level(one), "the level, " .. at)
			truthy(VenueHeadLevels.beat(plain) == VenueHeadLevels.beat(one), "the beat, " .. at)
			truthy(
				VenueHeadLevels.flashBoost(plain, true, false) == VenueHeadLevels.flashBoost(one, true, false),
				"the boost, " .. at
			)
			for n = 1, HEADS do
				truthy(
					plainBus.heads[n] == oneBus.heads[n]
						and plainBus.headWhite[n] == oneBus.headWhite[n]
						and VenueHeadLevels.headFlashing(plain, n) == VenueHeadLevels.headFlashing(one, n),
					"head " .. n .. ", " .. at
				)
			end
			frames += 1
		end
	end
	truthy(frames > 0, "frames compared")
end)

test("each head's beat flash passes its own limiter: a head refused shows none while the others flash", function()
	local function levelsOf(heads: number, state: FlashGuard.EmitterState): VenueHeadLevels.Levels
		return VenueHeadLevels.new({
			params = P,
			heads = heads,
			hard = HARD,
			tracks = TrackData,
			tempo = Kit.ClubLife.Tempo,
			cues = RaveShow.trackCues(SHOW.Cues, ClubWarn.new("venue_head_levels", function() end)),
			flashMaxRate = SHOW.Flash.MaxRate,
			emitters = state,
			calmRate = SHOW.Flash.CalmRate,
			flashOn = Kit.ClubLife.Show.Flash.OnSeconds,
			warn = function() end,
		})
	end
	-- the first beat flash of the hard track, with every head's limiter clear
	local bus = RaveBuses.new()
	local probe = levelsOf(1, FlashGuard.emitters())
	local first: number? = nil
	for i = 0, math.floor(TrackData[HARD_KEY].duration * RATE_FPS) do
		local t = i / RATE_FPS
		VenueHeadLevels.write(probe, bus, HARD_KEY, t, 1, false, false)
		if VenueHeadLevels.flashBoost(probe, true, false) ~= nil then
			first = t
			break
		end
	end
	local at = assert(first, "the hard track has a beat flash")
	-- head 2 flashed just before (another writer on its key): its limiter refuses this one, head 1's accepts it
	local state = FlashGuard.emitters()
	local gap = 1 / SHOW.Flash.MaxRate
	local headKey = FlashGuard.emitterKey(RoomNames.RoomFamily.Heads, tostring(2))
	truthy(FlashGuard.emitter(state, headKey, at - gap / 2, SHOW.Flash.MaxRate), "head 2's earlier flash")
	local two = levelsOf(2, state)
	VenueHeadLevels.write(two, bus, HARD_KEY, at, 1, false, false)
	truthy(VenueHeadLevels.headFlashing(two, 1), "head 1 flashes")
	truthy(not VenueHeadLevels.headFlashing(two, 2), "head 2, inside its gap, doesn't")
	truthy(VenueHeadLevels.flashBoost(two, true, false) ~= nil, "the boost shows while a head flashes")
	truthy(not VenueHeadLevels.headFlashing(two, 3), "a head out of range never flashes")
	-- under reduce motion no head flashes
	VenueHeadLevels.write(two, bus, HARD_KEY, at, 1, true, false)
	truthy(
		not VenueHeadLevels.headFlashing(two, 1) and VenueHeadLevels.flashBoost(two, true, false) == nil,
		"reduce motion: no head flashes"
	)
end)

test("the LED strips' hits on the grid stay at or under Show.Flash.MaxRate, at Rave and Event", function()
	local top, count = 0, 0
	for _, key in HARD_LIST do
		if TrackData[key] ~= nil then
			for _, event in { false, true } do
				local state = FlashGuard.emitters()
				local hit = VenueLevel.newHit(STRIP_KEYS, function(limiterKey: string, t: number): boolean
					return FlashGuard.emitter(state, limiterKey, t, SHOW.Flash.MaxRate)
				end)
				local clock = 0
				local rate, onsets = peakRate(key, event, function(levels: VenueHeadLevels.Levels): boolean
					local beat = VenueHeadLevels.beat(levels)
					clock += 1 / RATE_FPS
					VenueLevel.hit(hit, false, false, beat, 1 / RATE_FPS, Kit.Detail.LED_SMOOTH)
					local hits = VenueLevel.strips(hit, clock, nil, true)
					return hits ~= nil and hits[STRIP] == 1
				end)
				truthy(rate <= SHOW.Flash.MaxRate, key .. "'s lifts peak at " .. rate .. " a second")
				top, count = math.max(top, rate), count + onsets
			end
		end
	end
	truthy(count > 0, "the hard tracks have lifts")
	print("LIFT peak " .. top .. " a second over " .. count .. " onsets, cap " .. SHOW.Flash.MaxRate)
end)

-- levels on one head over a track with two drops, the second gap seconds after the first
local function twoDrops(gap: number): (any, VenueHeadLevels.Levels)
	local cues: { ClubRave.Cue } = {
		{ t = START, kind = ClubRave.CUE.DROP },
		{ t = START + gap, kind = ClubRave.CUE.DROP },
	}
	return RaveBuses.new(),
		VenueHeadLevels.new({
			params = P,
			heads = 1,
			hard = HARD,
			tracks = TrackData,
			tempo = Kit.ClubLife.Tempo,
			cues = function(): { ClubRave.Cue }?
				return cues
			end,
			flashMaxRate = SHOW.Flash.MaxRate,
			emitters = FlashGuard.emitters(),
			calmRate = SHOW.Flash.CalmRate,
			flashOn = Kit.ClubLife.Show.Flash.OnSeconds,
			warn = function() end,
		})
end

test("the flash gate is the cap's: a drop inside the floor's gap flashes, one inside the cap's doesn't", function()
	local capGap, floorGap = 1 / SHOW.Flash.MaxRate, 1 / SHOW.Flash.CalmRate
	local function flashing(levels: VenueHeadLevels.Levels, bus: any, t: number): boolean
		VenueHeadLevels.write(levels, bus, HARD_KEY, t, 1, false, false)
		return VenueHeadLevels.flashBoost(levels, true, false) ~= nil
	end
	local between = (capGap + floorGap) / 2
	local bus, levels = twoDrops(between)
	truthy(flashing(levels, bus, START), "the first drop flashes")
	truthy(
		not flashing(levels, bus, START + (Kit.ClubLife.Show.Flash.OnSeconds + between) / 2),
		"its flash ends before the second"
	)
	truthy(flashing(levels, bus, START + between), "a drop between the cap's gap and the floor's flashes")
	local inside = capGap / 2
	bus, levels = twoDrops(inside)
	truthy(flashing(levels, bus, START), "the first drop flashes")
	truthy(not flashing(levels, bus, START + inside), "a drop inside the cap's gap is left out")
end)

test("at the deck's top speed a drop inside the cap's wall gap is left out; told no speed it would flash", function()
	local capGap = 1 / SHOW.Flash.MaxRate
	-- a song gap over the cap's but under it at the top speed in wall time: capGap * TOP_SPEED song seconds
	local between = capGap * (1 + TOP_SPEED) / 2
	truthy(
		between / TOP_SPEED < capGap and Kit.ClubLife.Show.Flash.OnSeconds < between,
		"the gap sits inside the cap's wall gap"
	)
	local function flashing(levels: VenueHeadLevels.Levels, bus: any, t: number, speed: number?): boolean
		VenueHeadLevels.write(levels, bus, HARD_KEY, t, 1, false, false, speed)
		return VenueHeadLevels.flashBoost(levels, true, false) ~= nil
	end
	local bus, levels = twoDrops(between)
	truthy(flashing(levels, bus, START, TOP_SPEED), "the first drop flashes")
	truthy(not flashing(levels, bus, START + between, TOP_SPEED), "the second, inside the wall gap, is left out")
	bus, levels = twoDrops(between)
	truthy(flashing(levels, bus, START, nil), "told no speed: the first drop flashes")
	truthy(flashing(levels, bus, START + between, nil), "told no speed: the second flashes, over the wall cap")
end)

test("the cones' grid counts the cap's gap, not the floor's", function()
	local bus = RaveBuses.new()
	local _, _, levels = rig({})
	local seen = 0
	for i = 0, FRAMES - 1 do
		VenueHeadLevels.write(levels, bus, HARD_KEY, START + i * FRAME, 1, false, true)
		local s: any = assert(VenueHeadLevels.state(levels), "the heads' State")
		if s.coneLook ~= nil then
			local capStep = ClubRave.coneGrid(s.levelCones, P.cones, s.beatLen, 1 / SHOW.Flash.MaxRate)
			local floorStep = ClubRave.coneGrid(s.levelCones, P.cones, s.beatLen, 1 / SHOW.Flash.CalmRate)
			truthy(capStep ~= floorStep, "the two gaps give different steps on this track")
			truthy(s.coneStep == capStep, "the step is the cap's: " .. tostring(s.coneStep))
			seen += 1
		end
	end
	truthy(seen > 0, "the cones have a look")
	-- at the deck's top speed the grid counts the cap's gap in wall time: TOP_SPEED times it in song time
	seen = 0
	for i = 0, FRAMES - 1 do
		VenueHeadLevels.write(levels, bus, HARD_KEY, START + i * FRAME * TOP_SPEED, 1, false, true, TOP_SPEED)
		local s: any = assert(VenueHeadLevels.state(levels), "the heads' State")
		if s.coneLook ~= nil then
			local wallStep = ClubRave.coneGrid(s.levelCones, P.cones, s.beatLen, TOP_SPEED / SHOW.Flash.MaxRate)
			truthy(s.coneStep == wallStep, "the step at the top speed is the wall cap's: " .. tostring(s.coneStep))
			seen += 1
		end
	end
	truthy(seen > 0, "the cones have a look at the top speed")
end)

test("under reduce motion every head holds the Glow on every frame", function()
	local same, high, low = run(HARD_KEY, CALM)
	truthy(same, "every head's intensity is its bus level")
	truthy(high == GLOW and low == GLOW, "every level is the Glow (" .. low .. " .. " .. high .. ")")
end)

test("no track darkens every head; clear empties the bus", function()
	local bus, _, levels = rig({})
	VenueHeadLevels.write(levels, bus, nil, START, 0, false, false)
	for n = 1, HEADS do
		truthy(bus.heads[n] == 0, "head " .. n .. " dark")
	end
	VenueHeadLevels.clear(bus)
	truthy(next(bus.heads) == nil and next(bus.headWhite) == nil, "the bus's heads cleared")
end)

test("lasersTakeAccent is the level's fixtures, true with no level", function()
	local bus, _, levels = rig({})
	truthy(VenueHeadLevels.lasersTakeAccent(levels), "no write yet: no level")
	VenueHeadLevels.write(levels, bus, HARD_KEY, START, 0, false, false)
	truthy(VenueHeadLevels.lasersTakeAccent(levels), "Rave's fixtures take the accent")
	VenueHeadLevels.write(levels, bus, CLUB_KEY, START, 0, false, false)
	truthy(VenueHeadLevels.lasersTakeAccent(levels), "Club has no level")

	-- the same rave whose levels' fixtures leave the lasers out
	local params = table.clone(P)
	params.levels = table.clone(P.levels)
	for name, L in P.levels do
		local kept = table.clone(L)
		kept.fixtures = table.clone(L.fixtures)
		kept.fixtures.Lasers = false
		params.levels[name] = kept
	end
	local noLasers = VenueHeadLevels.new({
		params = params,
		heads = HEADS,
		hard = HARD,
		tracks = TrackData,
		tempo = Kit.ClubLife.Tempo,
		cues = RaveShow.trackCues(SHOW.Cues, ClubWarn.new("venue_head_levels", function() end)),
		flashMaxRate = SHOW.Flash.MaxRate,
		emitters = FlashGuard.emitters(),
		calmRate = SHOW.Flash.CalmRate,
		flashOn = Kit.ClubLife.Show.Flash.OnSeconds,
		warn = function() end,
	})
	VenueHeadLevels.write(noLasers, bus, HARD_KEY, START, 0, false, false)
	truthy(not VenueHeadLevels.lasersTakeAccent(noLasers), "a level whose fixtures leave them out")
	VenueHeadLevels.write(noLasers, bus, HARD_KEY, START, 0, true, false)
	truthy(VenueHeadLevels.lasersTakeAccent(noLasers), "calm runs no level")
	VenueHeadLevels.write(noLasers, bus, nil, START, 0, false, false)
	truthy(VenueHeadLevels.lasersTakeAccent(noLasers), "no track")
end)

test("a track with no logged analysis holds the Glow, warned once", function()
	local warnings = {}
	local bus, _, levels = rig(warnings)
	local key = "venue_head_levels_unlogged"
	VenueHeadLevels.write(levels, bus, key, START, 0, false, false)
	VenueHeadLevels.write(levels, bus, key, START + FRAME, 0, false, false)
	for n = 1, HEADS do
		truthy(bus.heads[n] == GLOW and bus.headWhite[n] == true, "head " .. n .. " at the Glow, white")
	end
	truthy(#warnings == 1, "one warning (" .. #warnings .. ")")
end)

-- ---------------------------------------------------------------- special moments (StadiumMoments)
local C = P.cones
local PRODUCTION = SeoulShowPlan.Production
-- the plan's floor in world studs, read from its row by hand (X = plan x, Y = Root.z + plan z, Z = -plan y)
local FLOOR_ROW = (function()
	for _, row in PRODUCTION.Zones do
		if row.Id == PRODUCTION.Names.Zone.Floor then
			return row
		end
	end
	error("no floor row")
end)()
local MID_X, MID_Z = FLOOR_ROW.Center.x, -FLOOR_ROW.Center.y
local FLOOR_Y = SeoulShowPlan.Root.z + FLOOR_ROW.Center.z
local HALF_X, HALF_Z = FLOOR_ROW.HalfExtents.x, FLOOR_ROW.HalfExtents.y
local AIM_EPS = 1e-6
local TURN = 2 * math.pi
local noWarn = function() end
local LAP_BEATS = 8
-- the stadium's two values and ECLIPSE's, stated here apart from Kit
local STADIUM_RING, STADIUM_AIR, STADIUM_CHAIN = 0.7, 0, 0.9
local ECLIPSE_RING, ECLIPSE_AIR = 1.25, 0.5
-- the floor's round edge, from the plan
local FLOOR_EDGE: number = PRODUCTION.Spots.Floor.OuterR
local BEAMS = VenueBeams.of(VENUE, ClubWarn.new("venue_head_levels", noWarn))
local MOMENTS = assert(StadiumMoments.new(MANIFEST, C, BEAMS, noWarn), "the manifest has a floor")
-- the phrase's beats and the ease's: a moment's whole length after its drop
local MOMENT_BEATS: number = C.MomentPhrases * P.PhraseBeats
-- the heads a moment keeps lit, by hand: the innermost ring's every second column round from bearing 0
local LIT: { [string]: boolean } = {
	Head037 = true,
	Head043 = true,
	Head049 = true,
	Head055 = true,
	Head061 = true,
	Head067 = true,
	Head025 = true,
	Head031 = true,
}
-- each lit head's share across the floor on the fan, by hand: even, from the head farthest east to the farthest west
local FAN_ACROSS: { [string]: number } = (function()
	local order: { ShowTypes.Fixture } = {}
	for _, f in MANIFEST.fixtures do
		if LIT[f.bindingKey] then
			table.insert(order, f)
		end
	end
	table.sort(order, function(a: ShowTypes.Fixture, b: ShowTypes.Fixture): boolean
		if a.position.x ~= b.position.x then
			return a.position.x > b.position.x
		end
		return a.id < b.id
	end)
	local across = {}
	for k, f in order do
		across[f.bindingKey] = 1 - 2 * (k - 1) / (#order - 1)
	end
	return across
end)()

-- the session's session: every head at one aim
local function sessionFrame(pan: number, tilt: number): StadiumMoments.Heads
	local heads = {}
	for i, f in MANIFEST.fixtures do
		heads[i] =
			{ fixtureId = f.id, pan = pan, tilt = tilt, intensity = 0.5, valid = true } :: ShowTypes.FixtureIntent
	end
	return { heads = heads, headCount = #heads }
end

-- a head's bearing round the floor's middle, by hand
local function bearing(f: ShowTypes.Fixture): number
	return (math.atan2(-(f.position.z - MID_Z), f.position.x - MID_X) / TURN) % 1
end

-- the shape's point for head f at age beats, by hand from the shapes' definitions
local function circleAt(f: ShowTypes.Fixture, age: number, lap: number): (number, number)
	local r, th = STADIUM_RING * math.min(HALF_X, HALF_Z), TURN * (bearing(f) + age / lap)
	return MID_X + r * math.cos(th), MID_Z - r * math.sin(th)
end
local function fanAt(f: ShowTypes.Fixture, age: number, lap: number): (number, number)
	local across = FAN_ACROSS[f.bindingKey]
	local rank, p = (1 + across) / 2, (age / lap) % 1
	local function sweep(x: number): number
		return (1 - math.cos(math.pi * math.clamp(x, 0, 1))) / 2
	end
	local there = sweep((p - rank / 4) / (1 / 4))
	local back = sweep((p - 1 / 2 - (1 - rank) / 4) / (1 / 4))
	return MID_X + STADIUM_RING * HALF_X * across, MID_Z + STADIUM_RING * HALF_Z * (2 * (there - back) - 1)
end
local function eightAt(f: ShowTypes.Fixture, age: number, lap: number): (number, number)
	local th = TURN * (age / lap + STADIUM_CHAIN * bearing(f))
	return MID_X + STADIUM_RING * HALF_X * math.sin(2 * th), MID_Z + STADIUM_RING * HALF_Z * math.sin(th)
end

-- whether each lit head's beam passes through its shape point on the floor
local function aimsAt(list: { ShowTypes.FixtureIntent }, at: (ShowTypes.Fixture) -> (number, number), what: string)
	for i, f in MANIFEST.fixtures do
		if not LIT[f.bindingKey] then
			continue
		end
		local x, z = at(f)
		local y = FLOOR_Y
		local dx, dy, dz = x - f.position.x, y - f.position.y, z - f.position.z
		local throw = math.sqrt(dx * dx + dy * dy + dz * dz)
		local pan: number = assert(list[i].pan, "a pan")
		local tilt: number = assert(list[i].tilt, "a tilt")
		local q = Aim.worldPoint(f, pan, tilt, throw)
		local off = math.max(math.abs(q.x - x), math.abs(q.y - y), math.abs(q.z - z))
		truthy(off < AIM_EPS, what .. ": " .. f.id .. " misses the shape's point by " .. tostring(off))
		local limits = assert(f.limits, "limits")
		truthy(pan >= limits.panMin and pan <= limits.panMax, what .. ": " .. f.id .. " pan past its limits")
		truthy(tilt >= limits.tiltMin and tilt <= limits.tiltMax, what .. ": " .. f.id .. " tilt past its limits")
		truthy(list[i].valid, what .. ": valid")
	end
end

-- a State holding a moment at age, for the hand checks
local function held(shape: string, age: number, blend: number): ClubRave.State
	local coneG = {}
	for n = 1, HEADS do
		coneG[n] = 0.25
	end
	return { momentBlend = blend, momentShape = shape, momentAge = age, momentLap = LAP_BEATS, coneG = coneG }
end

-- each cue list's drops on a hard track with a peak drop, and that track
local function peakTrack(): (string, { ClubRave.Cue })
	local make = RaveShow.trackCues(SHOW.Cues, ClubWarn.new("venue_head_levels", noWarn))
	for _, key in HARD_LIST do
		local analysis = TrackData[key]
		local cues = if analysis ~= nil then make(key, analysis) else nil
		if cues ~= nil then
			local hasPeak, hasPlain = false, false
			for _, c in cues do
				hasPeak = hasPeak or (c.kind == ClubRave.CUE.DROP and c.peak == true)
				hasPlain = hasPlain or (c.kind == ClubRave.CUE.DROP and c.peak ~= true)
			end
			if hasPeak and hasPlain then
				return key, cues
			end
		end
	end
	error("no hard track has a peak drop and a plain one")
end
local PEAK_KEY, PEAK_CUES = peakTrack()
local FACTOR = assert(StadiumMoments.factor(MANIFEST, C, BEAMS, noWarn), "a factor")

-- levels with the venue's factor
local function momentLevels(): (any, VenueHeadLevels.Levels)
	return RaveBuses.new(),
		VenueHeadLevels.new({
			params = P,
			heads = HEADS,
			hard = HARD,
			tracks = TrackData,
			tempo = Kit.ClubLife.Tempo,
			cues = RaveShow.trackCues(SHOW.Cues, ClubWarn.new("venue_head_levels", noWarn)),
			flashMaxRate = SHOW.Flash.MaxRate,
			emitters = FlashGuard.emitters(),
			calmRate = SHOW.Flash.CalmRate,
			flashOn = Kit.ClubLife.Show.Flash.OnSeconds,
			warn = noWarn,
			momentFactor = FACTOR,
		})
end

test("the circle, the fan and the eight take each lit head to the shape's point at a known age", function()
	local session = sessionFrame(0, -1)
	for _, age in { 0, 1.5, 3, 7 } do
		local list = assert(StadiumMoments.write(MOMENTS, held(ClubRave.CIRCLE, age, 1), session), "a moment")
		aimsAt(list, function(f: ShowTypes.Fixture): (number, number)
			return circleAt(f, age, LAP_BEATS)
		end, "circle at " .. tostring(age))
		list = assert(StadiumMoments.write(MOMENTS, held(ClubRave.FAN, age, 1), session), "a moment")
		aimsAt(list, function(f: ShowTypes.Fixture): (number, number)
			return fanAt(f, age, LAP_BEATS)
		end, "fan at " .. tostring(age))
		list = assert(StadiumMoments.write(MOMENTS, held(ClubRave.EIGHT, age, 1), session), "a moment")
		aimsAt(list, function(f: ShowTypes.Fixture): (number, number)
			return eightAt(f, age, LAP_BEATS)
		end, "eight at " .. tostring(age))
	end
	local list = assert(StadiumMoments.write(MOMENTS, held(ClubRave.CIRCLE, 1, 1), session), "a moment")
	local litCount = 0
	for i, f in MANIFEST.fixtures do
		if LIT[f.bindingKey] then
			litCount += 1
			truthy(list[i].intensity == 0.25, "the State's level, not the session's")
			truthy(list[i].speed == math.rad(C.MomentPanSpeed) / assert(f.limits, "limits").panVelocity, "the share")
		else
			truthy(list[i].intensity == 0, f.id .. " is dark through the moment")
			truthy(list[i].pan == 0 and list[i].tilt == -1, f.id .. " holds the session's aim")
		end
	end
	truthy(litCount == 8, "the lit heads are in the manifest (" .. litCount .. ")")
	truthy(session.heads[1].intensity == 0.5 and session.heads[1].pan == 0, "the session's intents stay as they are")
end)

test("the dark heads and the pools' look come back with the blend, in steps", function()
	local session = sessionFrame(0.4, -1)
	local steps: number = VENUE.Beams.MomentPoolSteps
	local momentT, patchT = VENUE.Beams.MomentPatchT, VENUE.Beams.PatchT
	local look = assert(MOMENTS.look, "a look")
	local blend = 1 / 3
	local list = assert(StadiumMoments.write(MOMENTS, held(ClubRave.CIRCLE, 2, blend), session), "a moment")
	local stepped = math.round(blend * steps) / steps
	truthy(look.blend == stepped, "the blend, in steps (" .. look.blend .. ")")
	truthy(math.abs(look.patchT - (patchT * (1 - stepped) + momentT * stepped)) < AIM_EPS, "the strength blends")
	truthy(look.width == VENUE.Beams.MomentPoolWidth, "the moment's width")
	for i, f in MANIFEST.fixtures do
		if not LIT[f.bindingKey] then
			truthy(math.abs(list[i].intensity - 0.5 * (1 - blend)) < AIM_EPS, f.id .. " fades back with the blend")
		end
	end
	StadiumMoments.write(MOMENTS, held(ClubRave.CIRCLE, 2, 1), session)
	truthy(look.blend == 1 and look.patchT == momentT, "at a whole blend the moment's own strength")
	StadiumMoments.write(MOMENTS, held(ClubRave.CIRCLE, 2, 1e-9), session)
	truthy(look.blend == 0 and look.patchT == patchT, "at the ease's end the ordinary pool's, exactly")
end)

test("a moment's strength is its own Beams value, whatever the ordinary PatchT", function()
	local other = table.clone(BEAMS)
	other.patchT = (BEAMS.patchT :: number) / 2
	local m = assert(StadiumMoments.new(MANIFEST, C, other, noWarn), "moments")
	StadiumMoments.write(m, held(ClubRave.CIRCLE, 2, 1), sessionFrame(0, -1))
	truthy(assert(m.look, "a look").patchT == VENUE.Beams.MomentPatchT, "the moment's strength stands")
end)

test("the lit heads are the count's columns; what can't be even warns", function()
	local warnings: { string } = {}
	local function warn(message: string)
		table.insert(warnings, message)
	end
	local other = table.clone(BEAMS)
	other.momentPools = 7
	local m = assert(StadiumMoments.new(MANIFEST, C, other, warn), "moments")
	local lit = 0
	for _, place in m.places do
		lit += if place.lit then 1 else 0
	end
	truthy(lit == 7 and #warnings == 1, "seven of the columns, warned (" .. lit .. ", " .. #warnings .. ")")
	table.clear(warnings)
	local bare = table.clone(MANIFEST)
	bare.fixtures = {}
	for _, f in MANIFEST.fixtures do
		if f.coordinate.ringPhase == nil then
			table.insert(bare.fixtures, f)
		end
	end
	m = assert(StadiumMoments.new(bare, C, BEAMS, warn), "moments")
	truthy(m.look == nil and #warnings == 1, "no ring heads: the ordinary pools, warned (" .. #warnings .. ")")
	for _, place in m.places do
		truthy(place.lit, "every head stays lit")
	end
end)

-- where an intent's beam from head f meets the floor plane, and how far along the beam that is
local function floorHit(f: ShowTypes.Fixture, to: ShowTypes.FixtureIntent): (number, number, number)
	local q = Aim.worldPoint(f, assert(to.pan, "a pan"), assert(to.tilt, "a tilt"), 1)
	local dy = q.y - f.position.y
	truthy(dy < 0, f.id .. "'s beam aims down")
	local along = (FLOOR_Y - f.position.y) / dy
	return f.position.x + (q.x - f.position.x) * along, f.position.z + (q.z - f.position.z) * along, along
end

test("the moment's values are the stadium's Beams; ECLIPSE's stay as they are", function()
	truthy(
		VENUE.Beams.MomentRing == STADIUM_RING and VENUE.Beams.MomentAir == STADIUM_AIR,
		"the hanmadang entry's values"
	)
	truthy(BEAMS.momentRing == STADIUM_RING and BEAMS.momentAir == STADIUM_AIR, "read through VenueBeams")
	truthy(MOMENTS.cones ~= C and table.isfrozen(MOMENTS.cones), "a frozen copy, not the rave's own")
	truthy(MOMENTS.cones.MomentRing == STADIUM_RING and MOMENTS.cones.Air == STADIUM_AIR, "the copy takes both")
	truthy(MOMENTS.cones.MomentPanSpeed == C.MomentPanSpeed, "and keeps the rest")
	local cones = Kit.ClubLife.Rave.Cones
	truthy(cones.MomentRing == ECLIPSE_RING and cones.Air == ECLIPSE_AIR, "Kit.ClubLife's numbers are ECLIPSE's")
	truthy(C.MomentRing == ECLIPSE_RING and C.Air == ECLIPSE_AIR, "the published cones values too")
end)

test("Beams with no ring, air or pools keep the rave's, warned", function()
	local warnings: { string } = {}
	local function warn(message: string)
		table.insert(warnings, message)
	end
	local m = assert(StadiumMoments.new(MANIFEST, C, VenueBeams.NONE, warn), "moments")
	truthy(m.cones == C and #warnings == 2, "the rave's cones and every head lit, two warnings (" .. #warnings .. ")")
	truthy(m.look == nil, "no pool values: the ordinary pools")
	for _, place in m.places do
		truthy(place.lit, "no pool values: every head lit")
	end
	truthy(StadiumMoments.factor(MANIFEST, C, VenueBeams.NONE, warn) ~= nil and #warnings == 3, "the factor warns too")
end)

test("the lap's factor is the stadium's ring, its heads' whole height over the floor", function()
	local ring, want = STADIUM_RING * math.min(HALF_X, HALF_Z), 0
	for _, f in MANIFEST.fixtures do
		local dx, dz = f.position.x - MID_X, f.position.z - MID_Z
		local r, drop = math.sqrt(dx * dx + dz * dz), f.position.y - FLOOR_Y
		want = math.max(want, ring / math.sqrt((r - ring) ^ 2 + drop * drop))
	end
	truthy(math.abs(FACTOR - want) < AIM_EPS, "factor " .. tostring(FACTOR) .. " over " .. tostring(want))
end)

test("a head's beam hits the floor plane at the expected point on the circle", function()
	-- a quarter of a lap in: each head's point is a quarter turn on from its own bearing, on the ring
	local radius = 154.9331 -- STADIUM_RING of the plan's floor half, worked by hand
	local age = LAP_BEATS / 4
	local list = assert(StadiumMoments.write(MOMENTS, held(ClubRave.CIRCLE, age, 1), sessionFrame(0, -1)), "a moment")
	for i, f in MANIFEST.fixtures do
		if LIT[f.bindingKey] then
			local th = TURN * (bearing(f) + 1 / 4)
			local x, z = floorHit(f, list[i])
			truthy(math.abs(x - (MID_X + radius * math.cos(th))) < AIM_EPS, f.id .. " x")
			truthy(math.abs(z - (MID_Z - radius * math.sin(th))) < AIM_EPS, f.id .. " z")
			truthy(math.sqrt((x - MID_X) ^ 2 + (z - MID_Z) ^ 2) < HALF_X, f.id .. " inside the floor's half")
		end
	end
end)

test(
	"over a lap every shape's every lit beam lands inside the floor's edge, within the head's limits and reach",
	function()
		local session = sessionFrame(0, -1)
		local reach: number = VENUE.Beams.ConeReach
		local steps = 48
		for _, shape in { ClubRave.CIRCLE, ClubRave.FAN, ClubRave.EIGHT } do
			local farthest = 0
			for step = 0, steps - 1 do
				local list =
					assert(StadiumMoments.write(MOMENTS, held(shape, LAP_BEATS * step / steps, 1), session), "a moment")
				for i, f in MANIFEST.fixtures do
					if LIT[f.bindingKey] then
						local x, z, along = floorHit(f, list[i])
						farthest = math.max(farthest, math.sqrt((x - MID_X) ^ 2 + (z - MID_Z) ^ 2))
						truthy(along <= reach, f.id .. " reaches the floor within ConeReach on the " .. shape)
						local limits = assert(f.limits, "limits")
						truthy(
							assert(list[i].tilt, "a tilt") >= limits.tiltMin,
							f.id .. " tilt in its limits on the " .. shape
						)
					end
				end
			end
			truthy(
				farthest < FLOOR_EDGE,
				"the " .. shape .. " reaches " .. tostring(farthest) .. " of the edge's " .. FLOOR_EDGE
			)
		end
	end
)

test("the ease blends from the shape's point back to the session's aim", function()
	local pan, tilt, age = 0.4, -1, 2
	local session = sessionFrame(pan, tilt)
	local list = assert(StadiumMoments.write(MOMENTS, held(ClubRave.CIRCLE, age, 0.5), session), "a moment")
	aimsAt(list, function(f: ShowTypes.Fixture): (number, number)
		local x, z = circleAt(f, age, LAP_BEATS)
		local y = FLOOR_Y
		local dx, dy, dz = x - f.position.x, y - f.position.y, z - f.position.z
		local q = Aim.worldPoint(f, pan, tilt, math.sqrt(dx * dx + dy * dy + dz * dz))
		-- the blended point's ray, cast back to the shape's height: x and z of the midpoint scaled to that height
		local mx, my, mz = (x + q.x) / 2, (y + q.y) / 2, (z + q.z) / 2
		local t = (y - f.position.y) / (my - f.position.y)
		return f.position.x + (mx - f.position.x) * t, f.position.z + (mz - f.position.z) * t
	end, "half way through the ease")
	list = assert(StadiumMoments.write(MOMENTS, held(ClubRave.CIRCLE, age, 1e-9), session), "a moment")
	for i, f in MANIFEST.fixtures do
		truthy(
			math.abs(assert(list[i].pan, "a pan") - pan) < AIM_EPS,
			f.id .. "'s pan lands on the session's, its whole turn too"
		)
		truthy(math.abs(assert(list[i].tilt, "a tilt") - tilt) < AIM_EPS, f.id .. "'s tilt lands on the session's")
	end
end)

test("a peak drop starts the moment through the levels: black lead, the shape, the ease, then none", function()
	local bus, levels = momentLevels()
	local session = sessionFrame(0, -1)
	local drop: number? = nil
	for _, c in PEAK_CUES do
		if c.kind == ClubRave.CUE.DROP and c.peak == true then
			drop = c.t
			break
		end
	end
	local t = assert(drop, "a peak drop")
	local write = function(pos: number): ClubRave.State?
		VenueHeadLevels.write(levels, bus, PEAK_KEY, pos, 1, false, false)
		return VenueHeadLevels.state(levels)
	end
	local first = assert(write(t), "a State")
	local beat: number = first.beatLen
	local lead = ClubRave.momentLead(C)

	local s = assert(write(t - lead * beat / 2), "a State")
	truthy(s.momentBlend == 1, "in the lead the moment is on")
	local list = assert(StadiumMoments.write(MOMENTS, s, session), "the lead's intents")
	for i = 1, HEADS do
		truthy(list[i].intensity == 0, "the heads move in black")
		truthy(bus.heads[i] == 0, "the bus's level is black")
	end
	local shape: string = s.momentShape
	local lap: number = s.momentLap
	truthy(lap == ClubRave.momentLap(C, s.coneL, beat, FACTOR), "the lap is the venue's own")

	s = assert(write(t + 3 * beat), "a State")
	truthy(s.momentOn == true and s.momentBlend == 1 and s.momentShape == shape, "after the drop the moment runs")
	list = assert(StadiumMoments.write(MOMENTS, s, session), "the moment's intents")
	for i, f in MANIFEST.fixtures do
		if LIT[f.bindingKey] then
			truthy(list[i].intensity == s.coneG[i] and list[i].intensity > 0, "lit, in the State's level")
		else
			truthy(list[i].intensity == 0, f.id .. " dark through the moment")
		end
	end
	local age: number = s.momentAge
	aimsAt(list, function(f: ShowTypes.Fixture): (number, number)
		if shape == ClubRave.CIRCLE then
			return circleAt(f, age, lap)
		elseif shape == ClubRave.FAN then
			return fanAt(f, age, lap)
		end
		return eightAt(f, age, lap)
	end, "the real moment's " .. shape)

	s = assert(write(t + (MOMENT_BEATS + C.MomentEaseBeats / 2) * beat), "a State")
	local mid: number = s.momentBlend
	truthy(mid > 0 and mid < 1, "half way through the ease the blend is partway (" .. tostring(mid) .. ")")
	truthy(StadiumMoments.write(MOMENTS, s, session) ~= nil, "the ease's intents")

	s = assert(write(t + (MOMENT_BEATS + C.MomentEaseBeats + 1) * beat), "a State")
	truthy(s.momentBlend == nil, "after the ease no moment")
	truthy(StadiumMoments.write(MOMENTS, s, session) == nil, "after the ease no intents")
end)

test("no moment on a plain drop, under reduce motion or with no track", function()
	local bus, levels = momentLevels()
	local session = sessionFrame(0, -1)
	VenueHeadLevels.write(levels, bus, PEAK_KEY, START, 1, false, false)
	local beat: number = assert(VenueHeadLevels.state(levels), "a State").beatLen
	local span = (MOMENT_BEATS + C.MomentEaseBeats) * beat
	local lead = ClubRave.momentLead(C) * beat
	local checked, peakAt = 0, nil
	for _, c in PEAK_CUES do
		if c.kind == ClubRave.CUE.DROP then
			if c.peak == true then
				peakAt = c.t
			end
			local inMoment = peakAt ~= nil and c.t <= peakAt + span
			if c.peak ~= true and not inMoment then
				local nextPeak = false
				for _, o in PEAK_CUES do
					nextPeak = nextPeak
						or (o.kind == ClubRave.CUE.DROP and o.peak == true and o.t > c.t and o.t - c.t <= lead)
				end
				if not nextPeak then
					VenueHeadLevels.write(levels, bus, PEAK_KEY, c.t + beat, 1, false, false)
					local s = VenueHeadLevels.state(levels)
					truthy(s ~= nil and s.section == ClubRave.DROP, "the plain drop runs")
					truthy(
						StadiumMoments.write(MOMENTS, s, session) == nil,
						"no moment on the plain drop at " .. tostring(c.t)
					)
					checked += 1
				end
			end
		end
	end
	truthy(checked > 0, "a plain drop was checked")
	local peak = assert(peakAt, "a peak")
	VenueHeadLevels.write(levels, bus, PEAK_KEY, peak + beat, 1, true, false)
	truthy(VenueHeadLevels.state(levels) == nil, "reduce motion gives no State")
	truthy(StadiumMoments.write(MOMENTS, VenueHeadLevels.state(levels), session) == nil, "reduce motion: no moment")
	VenueHeadLevels.write(levels, bus, nil, peak + beat, 1, false, false)
	truthy(StadiumMoments.write(MOMENTS, VenueHeadLevels.state(levels), session) == nil, "no track: no moment")
end)

test("a moment's aims allocate nothing", function()
	local session = sessionFrame(0.4, -1)
	local state = held(ClubRave.CIRCLE, 3, 0.5)
	StadiumMoments.write(MOMENTS, state, session)
	local before = gcinfo()
	for _ = 1, 200 do
		StadiumMoments.write(MOMENTS, state, session)
	end
	local grew = gcinfo() - before
	truthy(grew <= 0, "grew " .. tostring(grew) .. " KB")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("venue_head_levels: " .. table.concat(failed, ", "))
end
