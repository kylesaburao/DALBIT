--!strict
-- Offline tests for a show rig's BASELINE head levels with no ClubRig (studio/club/client/VenueHeadLevels.luau, brief 42
-- answers 143 and 144), on the stadium's own manifest (SeoulManifest over SeoulShowPlan) and Kit's published rave values
-- (ClubRave.params of Kit.ClubLife.Client): a real venue session (VenueShow over Kit.ClubLife.Show) whose heads'
-- BASELINE light is RaveShow.baselineSource over the venue's bus, the levels written there before each step as
-- VenueRigSession does. It checks: in a BASELINE frame every head's intensity is the level on the bus, and the levels
-- are lit (not 0) and flash (above the cones' Glow at some frame, back to it at another); a hard track (the stadium's
-- Lists.Hard list) runs at Rave, a festival track at Club; under reduce motion every head holds the Glow on every frame
-- (nothing flashing); no track puts every head at 0; a track with no logged analysis holds the Glow, warned once;
-- clear empties the bus's heads; lasersTakeAccent follows the level's fixtures and is true with no level; the venue's
-- event takes the level to Event, level reading nil with no track and under reduce motion; flashBoost's onsets on every
-- hard track, Rave and Event, stay at or under Show.Flash.MaxRate. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/venue_head_levels.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...` (KitShim). It prints
-- one line per test and ends with the totals; it exits with an error when a test fails.
local ClubRave = require("../../client/ClubRave")
local ClubWarn = require("../../client/ClubWarn")
local RaveBuses = require("../../client/RaveBuses")
local RaveShow = require("../../client/RaveShow")
local SeoulManifest = require("../../client/SeoulManifest")
local VenueHeadLevels = require("../../client/VenueHeadLevels")
local VenueLevel = require("../../client/VenueLevel")
local VenueShow = require("../../client/VenueShow")
local ShowNames = require("../../client/Show/ShowNames")
local ShowTypes = require("../../client/Show/ShowTypes")
local TrackData = require("../../client/Show/TrackData")
local SeoulShowPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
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
		calmRate = SHOW.Flash.CalmRate,
		flashOn = Kit.Detail.FLASH_ON,
		warn = warn,
	})
	return bus, session, levels
end

local NORMAL: ComfortPolicy = { flashMaxRate = SHOW.Flash.MaxRate, reduceMotion = false }
local CALM: ComfortPolicy = { flashMaxRate = SHOW.Flash.CalmRate, reduceMotion = true }

-- one frame as VenueRigSession runs it: the levels on the bus, then the session's BASELINE step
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
local function peakRate(
	key: string,
	event: boolean,
	onset: (levels: VenueHeadLevels.Levels) -> boolean
): (number, number)
	local bus = RaveBuses.new()
	local levels = VenueHeadLevels.new({
		params = P,
		heads = 1,
		hard = HARD,
		tracks = TrackData,
		tempo = Kit.ClubLife.Tempo,
		cues = RaveShow.trackCues(SHOW.Cues, ClubWarn.new("venue_head_levels", function() end)),
		flashMaxRate = SHOW.Flash.MaxRate,
		calmRate = SHOW.Flash.CalmRate,
		flashOn = Kit.Detail.FLASH_ON,
		warn = function() end,
	})
	local window = SHOW.Flash.Window
	local times: { number } = {}
	local most, was = 0, false
	for i = 0, math.floor(TrackData[key].duration * RATE_FPS) do
		local t = i / RATE_FPS
		VenueHeadLevels.write(levels, bus, key, t, 1, false, event)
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

test("the LED strips' hits on the grid stay at or under Show.Flash.MaxRate, at Rave and Event", function()
	local gap = 1 / SHOW.Flash.MaxRate
	local top, count = 0, 0
	for _, key in HARD_LIST do
		if TrackData[key] ~= nil then
			for _, event in { false, true } do
				local hit = VenueLevel.newHit()
				local rate, onsets = peakRate(key, event, function(levels: VenueHeadLevels.Levels): boolean
					local beat = VenueHeadLevels.beat(levels)
					return VenueLevel.hit(hit, false, false, beat, 1 / RATE_FPS, Kit.Detail.LED_SMOOTH, gap) == 1
				end)
				truthy(rate <= SHOW.Flash.MaxRate, key .. "'s lifts peak at " .. rate .. " a second")
				top, count = math.max(top, rate), count + onsets
			end
		end
	end
	truthy(count > 0, "the hard tracks have lifts")
	print("LIFT peak " .. top .. " a second over " .. count .. " onsets, cap " .. SHOW.Flash.MaxRate)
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
		calmRate = SHOW.Flash.CalmRate,
		flashOn = Kit.Detail.FLASH_ON,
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

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("venue_head_levels: " .. table.concat(failed, ", "))
end
