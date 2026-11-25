--!strict
-- RaveRig's venue runner and RigSession (brief 46 item 50), with one rig of each kind side by side: a rig carrying ClubRig
-- (the real RigClub over the real ClubRig) and a rig with none. The second rig's drive is a stand-in over the real RigSession
-- and its venue's real show session, real room writers and real bus: StadiumRig needs the real stadium rig, so RigStadium's
-- own hooks run in studio/club/tests/stadium_render_session.luau. It checks:
--   the runner picks each rig's drive by its ClubRig script;
--   RigSession's order: the comfort and the input before the heads, the heads before the frame, the room's fields before the
--     render; with no input, rest alone;
--   each rig writes only its venue's bus, and resting or releasing one leaves the other's writes going;
--   stopping either rig's session (its tag removed) clears its bus and its VenueShows entry and leaves the other running;
--   a tagged rig outside the Workspace (a stored copy) runs no session and warns once;
--   a family no writer covers warns once, naming it, through RigSession at its start, and only then;
--   out of sight (F7-04): RigSight's gate over the rig's box (in sight with no camera, out beyond Margin plus Hysteresis,
--     held between); RigSession hands a session back once as its sight turns false and runs no hook until it is true; a
--     rig with no ClubRig script runs on Kit.ClientGate.Stadium; ECLIPSE's RigClub and ClubRig sleep together (RaveRig
--     withdraws its ask and writes nothing, not even after Rave_HookWait) and wake together, and RigClub sleeps for
--     ClubRig's Dormant alone;
--   the mock's log: a line reads as its text however it is stored, and comparing logs by their parts finds every
--     difference comparing their texts does (frame, writer, target, value, length), so a sameLogs can't pass on a change;
--   the player DJ's deck on air (a stand-in for DalbitPlayer's MixOnAir, brief 61 item 146): RaveRig asks it for
--     ECLIPSE's zone; a source that gives the house writes exactly what no source does; with a deck on air RigClub reads
--     the deck's track and publishes the deck for ClubRig (ClubAir: the analyzer's wire and its mapped drops), and off air
--     hands both back; ClubAir.clear, and the session's stop, restore the wire; the beat clock's floor and the cones' flash gap scale with the
--     music's speed above 1 (RaveRigBeat.tick, RaveRigCones.fastest) and stay as they are at speed 1 or none.
-- Run from the repo root (a part of the set rave.luau's header names; rave.sh passes the sources):
--     sh studio/club/tests/rave_runner.sh
-- Prints PASS or FAIL per test, then its totals; exits with an error when a test fails.
local RaveSuite = require("./RaveSuite")
local RaveMock = require("./RaveMock")
local RaveRoblox = require("./RaveRoblox")
local RaveBuses = require("../client/RaveBuses")
local ClubRave = require("../client/ClubRave")
local RigFamilies = require("../client/RigFamilies")
local RoomBus = require("../client/RoomBus")
local VenueNames = require("../client/VenueNames")
local VenueShows = require("../client/VenueShows")
local ClubNames = require("../client/ClubNames")
local RaveRigNames = require("../client/RaveRigNames")
local BuildNames = require("../../build/BuildNames")

local suite = RaveSuite.new(...)
local mock = RaveMock.new(suite)
local Kit = suite.Kit
local CLIENT = suite.CLIENT
local test = suite.test
local truthy = suite.truthy
local data = RaveRoblox.data
local new = RaveRoblox.new
local put = RaveRoblox.put
local methods = RaveRoblox.methods

local VENUE_S = "runner_second"
-- RaveRig's warning for a tagged rig outside the Workspace (its text, as the script gives it)
local STORED_WARN = "outside the Workspace carries the show rig tag"
-- no such Kit.Sound list: no track is the second venue's shipped one, so its test track compiles (RaveRigVenue's hard list warns)
local NO_LIST = "runner_no_list"
local TRACK_E, TRACK_S = mock.TRACK_HARD, mock.TRACK_CLUB
-- where the songs have room scenes on both tracks, and how long to play them (rave_golden.luau's short runs)
local FROM = 16 * 60
local FRAMES = 8 * 60
-- where both tracks' room scenes carry a wash from the start to past the two-bus test's last frame
local WASH_FROM = 98 * 60
-- what the stand-in's heads hook puts on its bus, and its song's length and flash rate
local HEAD_LEVEL = 0.25
local LENGTH = 200
local FLASH_RATE = 3
local INPUT, HEADS, STEP, RENDER = "input", "heads", "step", "render"
local WHOLE_FRAME = table.concat({ INPUT, HEADS, STEP, RENDER }, " ")
-- the family check's warning starts with its module's name
local FAMILY_CHECK = "^RigFamilies"

-- the stand-in's record: the rigs it started, what the test turns and what it saw
type Log = {
	started: { any },
	playing: boolean,
	frames: number,
	rests: number,
	releases: number,
	order: { string },
	comfortAtHeads: any,
	frameAtStep: any,
	begunAtHeads: number,
	washAtRender: any,
}

-- the second rig's drive: the shape of RigStadium's, over the real RigSession
local function standIn(worldOf: () -> any, log: Log): any
	return {
		start = function(deps: any): any
			table.insert(log.started, deps.rig)
			local RigSession = mock.envFor(worldOf(), worldOf().scripts.RaveRig).require("./RigSession")
			return RigSession.start({
				venueId = deps.venueId,
				venue = deps.venue,
				bus = deps.bus,
				show = deps.show,
				coverage = RigFamilies.Stadium,
				sight = deps.sight,
				warn = deps.warn,
			}, function(parts: any): any
				local input: any = {
					track = TRACK_S,
					pos = 0,
					length = LENGTH,
					jumped = false,
					forced = nil,
					calm = false,
					flashMaxRate = FLASH_RATE,
					level = ClubRave.CLUB,
					lease = nil,
					writesBus = true,
				}
				local function clear()
					RoomBus.off(parts.roomBus)
					table.clear(deps.bus.heads)
				end
				return {
					comfort = deps.show.comfort,
					input = function(_dt: number): any
						table.clear(log.order)
						table.insert(log.order, INPUT)
						if not log.playing then
							return nil
						end
						input.pos = worldOf().music.TimePosition
						return input
					end,
					rest = function(_dt: number)
						log.rests += 1
						clear()
					end,
					heads = function(_input: any)
						table.insert(log.order, HEADS)
						log.comfortAtHeads = table.clone(deps.show.comfort)
						log.begunAtHeads = deps.show.stepper.begun
						deps.bus.heads[1] = HEAD_LEVEL
					end,
					step = function(frame: any, _input: any, _dt: number)
						table.insert(log.order, STEP)
						log.frameAtStep = frame
					end,
					render = function(_frame: any, _input: any, _dt: number)
						table.insert(log.order, RENDER)
						log.frames += 1
						if deps.bus.wash ~= nil then
							log.washAtRender = deps.bus.wash
						end
					end,
					release = function()
						log.releases += 1
						clear()
					end,
				}
			end)
		end,
	}
end

-- both rigs in one world, their scripts run: ECLIPSE's with its real ClubRig, the second tagged, with no script
local function sideBySide(): (any, any, Log)
	local eclipse = Kit.ShowVenues[VenueNames.Default]
	local second = setmetatable({ Id = VENUE_S, Lists = { Club = NO_LIST, Hard = NO_LIST } }, { __index = eclipse })
	local venues = setmetatable({ [VENUE_S] = second }, { __index = Kit.ShowVenues })
	local kit = setmetatable({ ShowVenues = venues }, { __index = Kit })
	local log: Log = {
		started = {},
		playing = true,
		frames = 0,
		rests = 0,
		releases = 0,
		order = {},
		comfortAtHeads = nil,
		frameAtStep = nil,
		begunAtHeads = 0,
		washAtRender = nil,
	}
	local w: any = nil
	w = mock.world({
		track = TRACK_E,
		kit = kit,
		heads = mock.FLASH_HEADS,
		room = true,
		angles = true,
		stadium = standIn(function()
			return w
		end, log),
	})
	local rig = new("Model", "Rig", new("Folder", "Second", w.rig.Parent.Parent))
	data[rig].attrs[VenueNames.Attr.Venue] = VENUE_S
	w.tagged[VenueNames.Tag.Rig] = { rig }
	mock.run(w, "ClubRig", suite.rigSrc)
	mock.run(w, "RaveRig", suite.raveSrc)
	return w, rig, log
end

local function untag(w: any, rig: any)
	for _, h in w.tagRemoved.handlers do
		if not h.off then
			h.fn(rig)
		end
	end
end

local busE: any = RaveBuses.of(VenueNames.Default)
local busS: any = RaveBuses.of(VENUE_S)

test("the runner picks each rig's drive by its ClubRig script", function()
	local w, rig, log = sideBySide()
	mock.play(w, FROM, 60)
	truthy(#log.started == 1 and log.started[1] == rig, "the stand-in started for the rig with no script, and only it")
	truthy(type(data[w.rig].attrs[CLIENT.Rave_Own]) == "string", "RigClub asked ClubRig for ECLIPSE's rig")
	truthy(data[rig].attrs[CLIENT.Rave_Own] == nil, "nothing asked a ClubRig for the rig with no script")
	local e, s = VenueShows.of(VenueNames.Default), VenueShows.of(VENUE_S)
	truthy(e ~= nil and s ~= nil and e ~= s, "each venue's own VenueShows entry")
end)

test("RigSession's order: comfort and begin, heads, frame, step, room writers, render", function()
	local w, _, log = sideBySide()
	mock.play(w, FROM, 1)
	truthy(table.concat(log.order, " ") == WHOLE_FRAME, table.concat(log.order, " "))
	truthy(log.comfortAtHeads.flashMaxRate == FLASH_RATE, "the comfort's rate is the input's by the heads")
	truthy(log.comfortAtHeads.reduceMotion == false, "the comfort's reduce motion is the input's by the heads")
	truthy(log.begunAtHeads == 1, "the frame begun before the heads")
	truthy(log.frameAtStep ~= nil, "the step reads the frame")
	-- the room's fields written by the render: a wash reached it from the real room writers
	mock.play(w, FROM + 1, FRAMES)
	truthy(log.washAtRender ~= nil, "the render saw the room's wash on its bus")
	log.playing = false
	local begun, rests = log.begunAtHeads, log.rests
	mock.play(w, FROM + 1 + FRAMES, 1)
	truthy(table.concat(log.order, " ") == INPUT, "no input: nothing after it but rest")
	truthy(log.rests == rests + 1, "no input: rest once")
	truthy(log.begunAtHeads == begun, "no input: no frame begun")
end)

test("each rig writes only its venue's bus; resting or releasing one leaves the other's", function()
	local w, _, log = sideBySide()
	local bothWash = 0
	mock.play(w, WASH_FROM, FRAMES, false, function()
		truthy(busE ~= busS and busE.heads ~= busS.heads, "two buses")
		truthy(next(busS.pars) == nil, "the second bus never carries ECLIPSE's pars")
	end)
	truthy(busE.active and next(busE.pars) ~= nil, "ECLIPSE's cones on its bus")
	truthy(busS.heads[1] == HEAD_LEVEL and busE.heads[1] ~= HEAD_LEVEL, "the second rig's heads on its bus alone")
	truthy(not busS.active, "the second bus's ClubRig flag never set")
	mock.play(w, WASH_FROM + FRAMES, 1, false, function()
		if busE.wash ~= nil and busS.wash ~= nil and busE.wash ~= busS.wash then
			bothWash += 1
		end
	end)
	truthy(bothWash == 1, "both buses carry their own wash table")
	-- the second rig rests: its bus empties, ECLIPSE's goes on
	log.playing = false
	mock.play(w, WASH_FROM + FRAMES + 1, 60)
	truthy(
		next(busS.heads) == nil and busS.wash == nil and busS.led == nil and busS.strobe == nil,
		"the second rests clear"
	)
	truthy(busE.active and busE.wash ~= nil and next(busE.pars) ~= nil, "ECLIPSE's bus while the second rests")
	-- it plays again and ECLIPSE loses its music: ECLIPSE's bus empties, the second's goes on
	log.playing = true
	put(w.scripts.ClubRig.Music, "Value", nil)
	local frames = log.frames
	mock.play(w, WASH_FROM + FRAMES + 61, 60)
	truthy(not busE.active and busE.wash == nil and next(busE.pars) == nil, "ECLIPSE's bus with its music gone")
	truthy(
		log.frames == frames + 60 and busS.heads[1] == HEAD_LEVEL and busS.wash ~= nil,
		"the second rig's frames go on"
	)
end)

test("stopping the second rig leaves ECLIPSE", function()
	local w, rig, log = sideBySide()
	mock.play(w, FROM, 60)
	untag(w, rig)
	truthy(log.releases == 1, "released once")
	truthy(VenueShows.of(VENUE_S) == nil, "the second venue's VenueShows entry cleared")
	truthy(next(busS.heads) == nil and busS.wash == nil, "the second bus cleared")
	local frames = log.frames
	mock.play(w, FROM + 60, 60)
	truthy(log.frames == frames and next(busS.heads) == nil, "no frame on the stopped rig")
	truthy(VenueShows.of(VenueNames.Default) ~= nil and busE.active, "ECLIPSE runs on")
end)

test("stopping ECLIPSE leaves the second rig", function()
	local w, _, log = sideBySide()
	mock.play(w, FROM, 60)
	untag(w, w.rig)
	truthy(VenueShows.of(VenueNames.Default) == nil, "ECLIPSE's VenueShows entry cleared")
	truthy(not busE.active and next(busE.pars) == nil and busE.wash == nil, "ECLIPSE's bus cleared")
	truthy(data[w.rig].attrs[CLIENT.Rave_Own] == false, "the ask withdrawn")
	local frames = log.frames
	mock.play(w, FROM + 60, 60)
	truthy(not busE.active, "nothing writes ECLIPSE's bus after its stop")
	truthy(log.frames == frames + 60 and VenueShows.of(VENUE_S) ~= nil, "the second rig runs on")
	truthy(log.releases == 0, "the second rig isn't released")
end)

test("a tagged rig outside the Workspace (a stored copy) runs no session, warned once", function()
	local w, rig, log = sideBySide()
	local stored = new("Model", "Rig", new("Folder", "Stored"))
	data[stored].attrs[VenueNames.Attr.Venue] = VENUE_S
	local warned = #w.warns
	for _, h in w.tagAdded.handlers do
		if not h.off then
			h.fn(stored)
			h.fn(stored)
		end
	end
	mock.play(w, FROM, 60)
	truthy(#log.started == 1 and log.started[1] == rig, "only the Workspace rig's session started")
	local said = 0
	for i = warned + 1, #w.warns do
		if string.find(w.warns[i], STORED_WARN, 1, true) ~= nil then
			said += 1
		end
	end
	truthy(said == 1, "the stored copy warned once: " .. said)
end)

-- the camera at x on the world's axis (the rigs' unit boxes stand at the origin), or none
local function camera(w: any, x: number?)
	put(w.ws, "CurrentCamera", if x ~= nil then { CFrame = RaveRoblox.cframe(RaveRoblox.v3(x, 0, 0)) } else nil)
end
-- clearly in and clearly out of each gate's sight
local ECLIPSE_GATE, STADIUM_GATE = Kit.ClientGate.ClubRig, Kit.ClientGate.Stadium
local NEAR = 1
local FAR_E = ECLIPSE_GATE.Margin + ECLIPSE_GATE.Hysteresis + 100
local FAR_S = STADIUM_GATE.Margin + STADIUM_GATE.Hysteresis + 100
-- frames over a gate's Interval, so its next measurement has come
local function overInterval(gate: any): number
	return math.ceil(gate.Interval / mock.DT) + 2
end
-- the number of lines in a log written by writer
local function writtenBy(lines: any, writer: string): number
	local n = 0
	for _, line in lines do
		if string.find(line, "^%d+ " .. writer .. " ") ~= nil then
			n += 1
		end
	end
	return n
end

test("RigSight: in sight with no camera, out beyond Margin and Hysteresis, held between, in within Margin", function()
	local w = mock.world({ track = TRACK_S, kit = Kit })
	local RigSight = mock.envFor(w, w.scripts.RaveRig).require("./RigSight")
	local gate = ECLIPSE_GATE
	local sight = RigSight.of(w.rig, gate)
	local function settle(x: number?): boolean
		camera(w, x)
		local seen = false
		for _ = 1, overInterval(gate) do
			seen = sight(mock.DT)
		end
		return seen
	end
	truthy(sight(mock.DT), "no camera is in sight, at the first step")
	truthy(settle(nil), "and stays so")
	truthy(not settle(FAR_E), "far: out of sight")
	truthy(not settle(gate.Margin + gate.Hysteresis / 2), "between Margin and Hysteresis, out stays out")
	truthy(settle(gate.Margin - 1), "within Margin: in sight")
	truthy(settle(gate.Margin + gate.Hysteresis / 2), "between, in stays in")
	-- between measurements the answer holds, whatever the camera does
	camera(w, FAR_E)
	truthy(sight(mock.DT), "the last answer holds until the next Interval")
	truthy(not settle(FAR_E), "then the camera's distance decides")
	truthy(settle(NEAR), "near again: in sight")
end)

test("a rig out of sight is handed back once and runs no hook; in sight it runs again", function()
	local w, _, log = sideBySide()
	camera(w, NEAR)
	mock.play(w, FROM, 60)
	local frames, releases = log.frames, log.releases
	truthy(frames == 60 and releases == 0, "in sight: every frame runs, none released")
	camera(w, FAR_S)
	mock.play(w, FROM + 60, overInterval(STADIUM_GATE) + 60)
	truthy(log.releases == releases + 1, "handed back once as the sight turned false: " .. log.releases)
	local at = log.frames
	truthy(at < frames + overInterval(STADIUM_GATE), "no frame after the measurement that turned it false: " .. at)
	truthy(next(busS.heads) == nil and busS.wash == nil, "its bus handed back")
	mock.play(w, FROM + 200, 60)
	truthy(log.frames == at and log.releases == releases + 1, "out of sight: no frame, no second release")
	camera(w, NEAR)
	mock.play(w, FROM + 260, overInterval(STADIUM_GATE) + 60)
	truthy(log.frames > at + 50, "in sight again: frames run: " .. log.frames)
	truthy(busS.heads[1] == HEAD_LEVEL, "and write their bus")
	truthy(log.releases == releases + 1, "no release on the way back")
end)

test("a rig with no ClubRig script gates on the stadium's Kit.ClientGate entry", function()
	local w, _, log = sideBySide()
	-- past ECLIPSE's margin and hysteresis, inside the stadium's: still in sight
	truthy(FAR_E < STADIUM_GATE.Margin, "the stadium's margin is wider than ECLIPSE's far")
	camera(w, FAR_E)
	mock.play(w, FROM, overInterval(STADIUM_GATE) + 60)
	truthy(
		log.releases == 0 and log.frames == overInterval(STADIUM_GATE) + 60,
		"the stadium's rig runs at ECLIPSE's far"
	)
end)

test("ECLIPSE out of sight: ClubRig and RaveRig both write nothing, past Rave_HookWait, and wake together", function()
	local w = sideBySide()
	camera(w, NEAR)
	mock.play(w, FROM, 120)
	local attrs = data[w.rig].attrs
	truthy(type(attrs[CLIENT.Rave_Own]) == "string" and busE.active, "in sight: RaveRig asks and writes")
	truthy(attrs[BuildNames.Rig.Dormant] ~= true, "ClubRig runs")
	camera(w, FAR_E)
	mock.play(w, FROM + 120, overInterval(ECLIPSE_GATE) + 2)
	truthy(attrs[BuildNames.Rig.Dormant] == true, "ClubRig sleeps")
	truthy(attrs[CLIENT.Rave_Own] == false and not busE.active and next(busE.pars) == nil, "RaveRig's ask withdrawn")
	local from = FROM + 120 + overInterval(ECLIPSE_GATE) + 2
	mock.openLog()
	mock.play(w, from, math.ceil((Kit.ClubLife.Rave.HookWait + 1) / mock.DT))
	local lines = mock.closeLog()
	truthy(
		writtenBy(lines, "RaveRig") == 0,
		"RaveRig writes nothing while out of sight: " .. writtenBy(lines, "RaveRig")
	)
	truthy(writtenBy(lines, "ClubRig") == 0, "ClubRig writes nothing while out of sight")
	truthy(attrs[CLIENT.Rave_Own] == false, "no ask after Rave_HookWait (no OVER takeover)")
	-- near again: both wake in the one measurement, the ask answered by ClubRig's own frame
	camera(w, NEAR)
	mock.play(w, from + 200, overInterval(ECLIPSE_GATE) + 30)
	truthy(attrs[BuildNames.Rig.Dormant] == false, "ClubRig runs again")
	truthy(
		type(attrs[CLIENT.Rave_Own]) == "string" and attrs[CLIENT.Rave_Yield] == attrs[CLIENT.Rave_Own],
		"asked and answered"
	)
	truthy(busE.active, "ECLIPSE's bus written again")
end)

test("RigClub sleeps while ClubRig is dormant even with the rig in sight, and wakes when it runs", function()
	local w = sideBySide()
	camera(w, NEAR)
	mock.play(w, FROM, 120)
	local attrs = data[w.rig].attrs
	truthy(type(attrs[CLIENT.Rave_Own]) == "string", "asked")
	attrs[BuildNames.Rig.Dormant] = true
	mock.play(w, FROM + 120, 2)
	truthy(attrs[CLIENT.Rave_Own] == false and not busE.active, "dormant ClubRig: the ask withdrawn")
	mock.openLog()
	mock.play(w, FROM + 122, math.ceil((Kit.ClubLife.Rave.HookWait + 1) / mock.DT))
	local lines = mock.closeLog()
	truthy(
		writtenBy(lines, "RaveRig") == 0,
		"no write, no takeover after Rave_HookWait: " .. writtenBy(lines, "RaveRig")
	)
	attrs[BuildNames.Rig.Dormant] = false
	mock.play(w, FROM + 300, 60)
	truthy(
		type(attrs[CLIENT.Rave_Own]) == "string" and attrs[CLIENT.Rave_Yield] == attrs[CLIENT.Rave_Own],
		"runs again"
	)
end)

-- a coverage without one family, as a Kit family nobody lights
local function without(coverage: RigFamilies.Coverage, family: string): RigFamilies.Coverage
	local lit = table.clone(coverage.lit)
	lit[family] = nil
	return { lit = lit, absent = coverage.absent }
end

-- RigSession's start over a drive that plays nothing, its warnings
local function startedWarnings(coverage: RigFamilies.Coverage): { string }
	local w = mock.world({ track = TRACK_S, kit = Kit })
	local RigSession = mock.envFor(w, w.scripts.RaveRig).require("./RigSession")
	local warnings: { string } = {}
	local session = RigSession.start({
		venueId = VENUE_S,
		venue = Kit.ShowVenues[VenueNames.Default],
		bus = RaveBuses.new(),
		show = nil,
		coverage = coverage,
		-- the room writers warn too, of a venue with no fixtures; only the family check's lines count here
		warn = function(message: string)
			if string.find(message, FAMILY_CHECK) ~= nil then
				table.insert(warnings, message)
			end
		end,
	}, function(_parts: any): any
		return {
			comfort = { flashMaxRate = 0, reduceMotion = false },
			input = function(): any
				return nil
			end,
			rest = function() end,
			heads = function() end,
			step = function() end,
			render = function() end,
			release = function() end,
		}
	end)
	mock.play(w, 0, 10)
	RigSession.stop(session)
	return warnings
end

test("a family no writer covers warns once through RigSession at its start", function()
	local warnings = startedWarnings(without(RigFamilies.Club, RigFamilies.Name.Strobes))
	truthy(#warnings == 1, "one warning, got " .. #warnings)
	truthy(string.find(warnings[1], RigFamilies.Name.Strobes, 1, true) ~= nil, "it names the family: " .. warnings[1])
	truthy(string.find(warnings[1], VENUE_S, 1, true) ~= nil, "it names the venue: " .. warnings[1])
	truthy(#startedWarnings(RigFamilies.Club) == 0, "full coverage warns nothing")
end)

test("with no show the drive's own comfort takes the input's before the heads, and no frame is stepped", function()
	local w = mock.world({ track = TRACK_S, kit = Kit })
	local RigSession = mock.envFor(w, w.scripts.RaveRig).require("./RigSession")
	local comfort = { flashMaxRate = 0, reduceMotion = false }
	local input: any = {
		track = TRACK_S,
		pos = 0,
		length = LENGTH,
		jumped = false,
		forced = nil,
		calm = true,
		flashMaxRate = FLASH_RATE,
		level = ClubRave.CLUB,
		lease = nil,
		writesBus = false,
	}
	local seen: any, frameSeen: any = nil, false
	local session = RigSession.start({
		venueId = VENUE_S,
		venue = Kit.ShowVenues[VenueNames.Default],
		bus = RaveBuses.new(),
		show = nil,
		coverage = RigFamilies.Club,
		warn = function() end,
	}, function(_parts: any): any
		return {
			comfort = comfort,
			input = function(): any
				return input
			end,
			rest = function() end,
			heads = function()
				seen = table.clone(comfort)
			end,
			step = function(frame: any)
				frameSeen = frame
			end,
			render = function() end,
			release = function() end,
		}
	end)
	mock.play(w, 0, 1)
	RigSession.stop(session)
	truthy(seen ~= nil and seen.reduceMotion == true and seen.flashMaxRate == FLASH_RATE, "the comfort by the heads")
	truthy(frameSeen == nil, "no show, no frame")
end)

test("the mock's log: lines read as their text, and a compare by parts finds what a compare of texts finds", function()
	local state = RaveRoblox.state
	local function logged(rows: { { any } }): { string }
		RaveRoblox.openLog()
		for _, row in rows do
			state.frame, state.writer = row[1], row[2]
			RaveRoblox.logWrite(state.log :: any, row[3], row[4])
		end
		state.writer = "-"
		return RaveRoblox.closeLog()
	end
	local ROWS: { { any } } =
		{ { 3, "ClubRig", "a.b", "1" }, { 3, "RaveRig", "a.c", "x=y" }, { 4, "RaveRig", "a.b", "2" } }
	local TEXTS = { "3 ClubRig a.b=1", "3 RaveRig a.c=x=y", "4 RaveRig a.b=2" }
	local lines = logged(ROWS)
	truthy(#lines == #TEXTS and lines[#TEXTS + 1] == nil, "a log's length")
	local seen = 0
	for i, line in lines do
		seen += 1
		truthy(line == TEXTS[i] and lines[i] == TEXTS[i], "line " .. i .. ": " .. line)
	end
	truthy(seen == #TEXTS, "a log's iteration")
	local first = RaveRoblox.firstDifference
	truthy(
		first(lines, logged(ROWS)) == nil and first(lines, TEXTS) == nil and first(TEXTS, lines) == nil,
		"same lines"
	)
	for part, changed in { 5, "Writer", "z", "9" } :: { any } do
		local rows = table.clone(ROWS)
		rows[2] = table.clone(ROWS[2])
		rows[2][part] = changed
		truthy(first(lines, logged(rows)) == 2, "a change to part " .. part)
	end
	truthy(first(lines, logged({ ROWS[1] })) == 2 and first(logged({ ROWS[1] }), lines) == 2, "a shorter log")
	-- a target holding "=" and a start the target pattern doesn't read: their text and the target that pattern reads
	local odd = logged({ { 1, "Club Rig", "a.b", "1" }, { 1, "ClubRig", "c=d", "2" } })
	truthy(odd[1] == "1 Club Rig a.b=1" and odd[2] == "1 ClubRig c=d=2", "whole lines")
	local oddTargets = RaveRoblox.targetsOf(odd)
	truthy(oddTargets[1] == "Rig a.b" and oddTargets[2] == "c", "whole lines' targets")
	truthy(first(odd, { "1 Club Rig a.b=1", "1 ClubRig c=d=2" }) == nil, "whole lines compare as text")
	truthy(
		first(odd, logged({ { 1, "Club Rig", "a.b", "1" }, { 1, "ClubRig", "c=e", "2" } })) == 2,
		"a whole line's change"
	)
	-- filters: of a log, of a view and of a plain list, the same lines and targets, in order
	local onB = RaveRoblox.onTarget("%.b$")
	local offC = RaveRoblox.targetFilter(function(target: string): boolean
		return target ~= "a.c"
	end)
	for _, view in { onB(lines), onB(offC(lines)), onB(TEXTS) } do
		truthy(#view == 2 and view[1] == TEXTS[1] and view[2] == TEXTS[3] and view[3] == nil, "a filter's lines")
		truthy(table.concat(RaveRoblox.targetsOf(view), " ") == "a.b a.b", "a filter's targets")
		truthy(first(view, { TEXTS[1], TEXTS[3] }) == nil, "a filter's lines as text")
	end
	truthy(first(onB(lines), onB(logged(ROWS))) == nil, "two views the same")
	truthy(first(onB(lines), offC(lines)) == nil, "two filters, the same lines")
	truthy(first(onB(lines), RaveRoblox.onTarget("%.c$")(lines)) == 1, "two views apart")
	local ok, err = pcall(mock.sameLogs, onB(lines), lines, "views")
	truthy(
		not ok and string.find(tostring(err), "write 2: '4 RaveRig a.b=2' vs '3 RaveRig a.c=x=y'", 1, true) ~= nil,
		tostring(err)
	)
end)

-- the on-air stand-in for DalbitPlayer's MixOnAir: what RaveRig asked for, and the deck it gives while air.deck is set
type Air = { zone: string?, prepare: any, deck: any, key: string?, asked: number }
local function airModule(air: Air): any
	return {
		new = function(zone: string, _scope: any): any
			air.zone = zone
			return function(house: any, prepare: any): any
				air.prepare = prepare
				return function(): (any, string?)
					air.asked += 1
					if air.deck ~= nil then
						return air.deck, air.key
					end
					return house()
				end
			end
		end,
	}
end
local function newAir(): Air
	return { zone = nil, prepare = nil, deck = nil, key = nil, asked = 0 }
end

-- ECLIPSE's rig alone, its ClubRig and RaveRig run, with the stand-in (nil: the place's, which gives no source)
local function onAirWorld(air: Air?, track: string, tempo: number?): any
	local w = mock.world({
		track = track,
		heads = mock.FLASH_HEADS,
		room = true,
		tempo = tempo,
		onAir = if air ~= nil then airModule(air) else nil,
	})
	mock.run(w, "ClubRig", suite.rigSrc)
	mock.run(w, "RaveRig", suite.raveSrc)
	return w
end

-- ClubAir as world w runs it (it makes its value in the mock's world), the analyzer's wire under ClubRig's script, and
-- ClubAir's published value there
local function clubAir(w: any): any
	return mock.envFor(w, w.scripts.RaveRig).require("./ClubAir")
end
local function wireOf(w: any): any
	return methods.FindFirstChildOfClass(w.scripts.ClubRig, "Wire")
end
local function airValue(w: any): any
	return methods.FindFirstChild(w.scripts.ClubRig, clubAir(w).Names.Value)
end

test("on air: a source that gives the house writes what no source does", function()
	local frames = 4 * 60
	local plain = onAirWorld(nil, TRACK_E)
	mock.openLog()
	mock.play(plain, FROM, frames)
	local none = mock.closeLog()
	local air = newAir()
	local through = onAirWorld(air, TRACK_E)
	mock.openLog()
	mock.play(through, FROM, frames)
	local house = mock.closeLog()
	truthy(air.zone == Kit.ClubLife.SoundZone, "RaveRig asked for ECLIPSE's zone: " .. tostring(air.zone))
	truthy(type(air.prepare) == "function" and air.asked >= frames, "RigClub reads the source every frame")
	truthy(#none > 0, "the runs write")
	mock.sameLogs(house, none, "the house through the source")
	truthy(airValue(through) == nil, "nothing published off air")
	truthy(data[wireOf(through)].props.SourceInstance == through.music, "the analyzer stays on the set's player")
end)

test("on air: RigClub follows the deck and publishes it for ClubRig, and hands both back off air", function()
	local air = newAir()
	-- the house on a club track (Club: the loop alone), the deck on a hard one (Rave: the loop and the lasers)
	local w = onAirWorld(air, TRACK_S, nil)
	mock.play(w, FROM, 60)
	truthy(data[w.rig].attrs[CLIENT.Rave_Own] == CLIENT.Rave_OwnLoop, "the house's club track asks the loop")
	local deck = new("AudioPlayer", "Deck", nil, { TimePosition = 0, PlaybackSpeed = 1 })
	air.deck, air.key = deck, TRACK_E
	mock.play(w, FROM + 60, 60, false, function(f: number)
		put(deck, "TimePosition", f * mock.DT)
	end)
	truthy(data[w.rig].attrs[CLIENT.Rave_Own] == CLIENT.Rave_OwnAll, "the deck's hard track asks the loop and lasers")
	local value = airValue(w)
	truthy(value ~= nil and data[value].props.Value == deck, "the deck published under ClubRig's script")
	local names = clubAir(w).Names
	truthy(data[value].attrs[names.Track] == TRACK_E, "with its key")
	truthy(data[wireOf(w)].props.SourceInstance == deck, "the analyzer hears the deck")
	air.deck, air.key = nil, nil
	mock.play(w, FROM + 120, 60)
	truthy(data[value].props.Value == nil and data[value].attrs[names.Track] == nil, "off air: cleared")
	truthy(data[wireOf(w)].props.SourceInstance == w.music, "off air: the analyzer hears the set's player again")
	truthy(data[w.rig].attrs[CLIENT.Rave_Own] == CLIENT.Rave_OwnLoop, "off air: the house's track again")
	air.deck, air.key = deck, TRACK_E
	mock.play(w, FROM + 180, 2)
	clubAir(w).clear(w.scripts.ClubRig, w.music)
	truthy(airValue(w) == nil, "clear destroys the published value")
	truthy(data[wireOf(w)].props.SourceInstance == w.music, "clear hands the analyzer back")
	mock.play(w, FROM + 182, 2)
	truthy(airValue(w) ~= nil and data[wireOf(w)].props.SourceInstance == deck, "on air again")
	untag(w, w.rig)
	truthy(VenueShows.of(VenueNames.Default) == nil, "ECLIPSE's session stopped")
	truthy(airValue(w) == nil, "the session's stop destroys the published value")
	truthy(data[wireOf(w)].props.SourceInstance == w.music, "and hands the analyzer back")
end)

test("on air: ClubRig's mapped drops follow the deck while the set's player stands stopped", function()
	-- from the first drop's lead to past the second (RaveMock.TEST_MAP), the house held at its start
	local from, frames = 3 * 60, 21 * 60
	local function drops(withDeck: boolean): number
		local air = newAir()
		local w = onAirWorld(air, TRACK_S, nil)
		local deck = new("AudioPlayer", "Deck", nil, { TimePosition = 0, PlaybackSpeed = 1 })
		if withDeck then
			air.deck, air.key = deck, TRACK_S
		end
		mock.play(w, from, frames, false, function(f: number)
			put(w.music, "TimePosition", 0)
			put(deck, "TimePosition", f * mock.DT)
		end)
		local count = data[w.rig].attrs[ClubNames.Signal.Drop]
		return if type(count) == "number" then count else 0
	end
	local onAir, stopped = drops(true), drops(false)
	truthy(onAir >= 2, "the deck's two mapped drops counted: " .. onAir)
	truthy(onAir > stopped, "more than the stopped house gives: " .. onAir .. " vs " .. stopped)
end)

test("on air: the beat clock's floor and the cones' flash gap scale with speed above 1", function()
	local w = onAirWorld(nil, TRACK_S, nil)
	local env = mock.envFor(w, w.scripts.RaveRig)
	local RaveRigBeat, RaveRigCones = env.require("./RaveRigBeat"), env.require("./RaveRigCones")
	-- a tempo whose beat sits just over the floor's gap: at +12% it would come faster than the floor in wall time
	local slowGap = 1 / Kit.Detail.FLASH_CALM_RATE
	local bpm = 60 / (slowGap * 1.06)
	data[w.life].attrs[RaveRigNames.Life.TempoPrefix .. TRACK_S] = bpm
	local params: any = { NominalBeat = 0.5, OnsetSlowest = 1 }
	local c: any = { slowGap = slowGap, fastest = 1 / Kit.Detail.FLASH_CAP_RATE }
	local function beatLen(speed: number?): number
		local ctx: any = { clock = 0 }
		local _, _, len = RaveRigBeat.tick(RaveRigBeat.new(), ctx, c, w.rig, w.life, params, TRACK_S, 10, speed)
		return len
	end
	local base = beatLen(nil)
	truthy(base == 60 / bpm, "a beat over the floor's gap counts whole: " .. base)
	truthy(beatLen(1) == base, "speed 1 as none")
	truthy(beatLen(1.12) == 2 * base, "at +12% it counts half time: " .. beatLen(1.12))
	truthy(beatLen(1.12) / 1.12 >= slowGap, "so the counted beat keeps the floor's gap in wall time")
	truthy(RaveRigCones.fastest(c, false, nil) == c.fastest, "the flash gap at no speed")
	truthy(RaveRigCones.fastest(c, false, 1) == c.fastest, "and at speed 1")
	truthy(RaveRigCones.fastest(c, false, 1.12) == c.fastest * 1.12, "in song seconds at +12%")
	truthy(RaveRigCones.fastest(c, true, 1.12) == c.slowGap * 1.12, "the floor's under reduce motion")
	truthy(RaveRigCones.fastest(c, false, 0.9) == c.fastest, "a slower song keeps the gap")
end)

suite.finish()
