--!strict
-- Offline tests for ECLIPSE's blasts on the show core's events (studio/club/client/RoomBlasts.luau, brief 41 item 20)
-- and one frame's peaks and paths (BlastsPeakStep.luau, shared by ClubBlastsWire and StadiumBlasts) with a fake event source, and Kit's rows (Kit.ClubLife.Show.Families and Rooms) against b3's catalogue fixture
-- (show/fixtures/roomspecs.luau). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/blasts_room.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...`, and KitShim loads
-- Kit behind those stubs. The events, scenes and venues are the tests' own. It prints one line per test and the
-- totals, and exits with an error when one fails.
local kitSrc, stubsHostSrc = ...
local Kit = require("./KitShim")(kitSrc, stubsHostSrc)
local Layout = require("../client/ClubBlastsLayout")
local Config = require("../client/ClubBlastsConfig")
local BlastsPeakStep = require("../client/BlastsPeakStep")
local RoomBlasts = require("../client/RoomBlasts")
local RoomNames = require("../client/Show/RoomNames")
local RoomTypes = require("../client/Show/RoomTypes")
local ShowNames = require("../client/Show/ShowNames")
local RoomSpecs = require("./show/fixtures/roomspecs")

type RoomEvent = RoomTypes.RoomEvent
type FlashRequest = RoomTypes.FlashRequest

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
	assert(a == b, what .. ": " .. tostring(a) .. " is not " .. tostring(b))
end

local FRAME, MAX_LATE = 0.25, 0.5
local SCENE = ShowNames.SceneId
local FAMILY = RoomNames.EventFamily
local OFF = RoomNames.EventPermission.Off

local function event(id: string, time: number, family: RoomTypes.EventFamily, emitterIds: { string }?): RoomEvent
	return {
		id = id,
		time = time,
		maxLate = MAX_LATE,
		recovery = ShowNames.Recovery.SkipOnSeek,
		family = family,
		emitterIds = if emitterIds ~= nil then emitterIds else {},
		duration = 1,
		intensity = 1,
		seed = 0,
	}
end

-- a jet at 10, confetti at 20 and a jet at 30 on every track
local EVENTS =
	{ event("jet10", 10, FAMILY.Jets), event("conf20", 20, FAMILY.Confetti), event("jet30", 30, FAMILY.Jets) }

type Rig = {
	blasts: RoomBlasts.RoomBlasts,
	fired: { string },
	nozzles: { string }, -- each jet's emitter ids, joined
	requests: { FlashRequest },
	warnings: { string },
	generated: { string },
	frame: RoomBlasts.Frame,
	scene: { value: ShowNames.SceneId? },
	guard: { accept: (FlashRequest) -> boolean },
}

-- an adapter over a fake source: the scene is rig.scene.value, the guard rig.guard.accept, and fired records each
-- fire as "<tag>:co2" or "<tag>:confetti", and nozzles each jet's emitter ids
local function rig(tag: string, events: { RoomEvent }?, show: unknown?, noSource: boolean?): Rig
	local r: Rig = {
		fired = {},
		nozzles = {},
		requests = {},
		warnings = {},
		generated = {},
		frame = { trackKey = "track", songTime = 0, discontinuity = true, reduceMotion = false, eventNight = true },
		scene = { value = SCENE.Orbit },
		guard = {
			accept = function(_: FlashRequest): boolean
				return true
			end,
		},
		blasts = nil :: never,
	}
	local source: RoomBlasts.Source = {
		events = function(trackKey: string, _: RoomBlasts.EventRows): { RoomEvent }?
			table.insert(r.generated, trackKey)
			return events
		end,
		sceneAt = function(_: string, _: number): ShowNames.SceneId?
			return r.scene.value
		end,
		accept = function(request: FlashRequest): boolean
			table.insert(r.requests, request)
			return r.guard.accept(request)
		end,
	}
	r.blasts = RoomBlasts.new({
		show = if show ~= nil then show else { Families = { Blasts = true }, Rooms = Kit.ClubLife.Show.Rooms },
		source = if noSource == true then nil else source,
		fire = {
			co2Nozzles = function(ids: { string })
				table.insert(r.fired, tag .. ":co2")
				table.insert(r.nozzles, table.concat(ids, " "))
			end,
			confetti = function()
				table.insert(r.fired, tag .. ":confetti")
			end,
		},
		warn = function(message: string)
			table.insert(r.warnings, message)
		end,
	})
	return r
end

-- one frame at pos; jump marks a seek
local function at(r: Rig, pos: number, jump: boolean?): RoomBlasts.Mode
	r.frame.songTime = pos
	r.frame.discontinuity = jump == true
	return r.blasts.step(r.frame)
end

-- plays from `from` to `to` in FRAME steps, the first frame a jump (a join or a seek)
local function play(r: Rig, from: number, to: number)
	at(r, from, true)
	local pos = from + FRAME
	while pos <= to do
		at(r, pos)
		pos += FRAME
	end
end

local function list(t: { string }): string
	return "[" .. table.concat(t, ", ") .. "]"
end

test("Kit: Blasts is on and every scene's events row is b3's room_specs fixture's", function()
	eq(RoomBlasts.enabledOf(Kit.ClubLife.Show), true, "Families.Blasts")
	eq(Kit.ClubLife.Show.Rooms.Baseline, nil, "BASELINE's row")
	local count, specs = 0, 0
	for id, spec in RoomSpecs do
		specs += 1
		-- the fixture keys by preset id (lower case), Kit by its SceneId field name (the id capitalised)
		local name = id:sub(1, 1):upper() .. id:sub(2)
		local row = Kit.ClubLife.Show.Rooms[name]
		assert(row ~= nil, name .. ": no Kit row")
		eq(row.events.jets, spec.events.jets, name .. ".jets")
		eq(row.events.confetti, spec.events.confetti, name .. ".confetti")
		eq(row.events.sparks, spec.events.sparks, name .. ".sparks")
	end
	for _ in Kit.ClubLife.Show.Rooms do
		count += 1
	end
	eq(count, specs, "Kit rows against the fixture's scenes")
end)

test("rowsOf: Kit's rows read with no warning, every SceneId but BASELINE", function()
	local warnings: { string } = {}
	local rows = RoomBlasts.rowsOf(Kit.ClubLife.Show.Rooms, function(m: string)
		table.insert(warnings, m)
	end)
	eq(#warnings, 0, "warnings " .. list(warnings))
	eq(rows[SCENE.Baseline], nil, "BASELINE")
	local byName: { [string]: ShowNames.SceneId } = table.clone(ShowNames.SceneId)
	for name, id: ShowNames.SceneId in byName do
		if id ~= SCENE.Baseline then
			assert(rows[id] ~= nil, name .. ": no row")
		end
	end
end)

test("rowsOf: a bad permission reads as off, warned once", function()
	local warnings: { string } = {}
	local rows = RoomBlasts.rowsOf(
		{ Orbit = { events = { jets = "always", confetti = OFF, sparks = OFF } } },
		function(m)
			table.insert(warnings, m)
		end
	)
	eq(rows[SCENE.Orbit].jets, OFF, "Orbit.jets")
	assert(#warnings >= 1, "no warning")
end)

test("each event fires once, in order", function()
	local r = rig("a", EVENTS)
	play(r, 0, 40)
	eq(list(r.fired), "[a:co2, a:confetti, a:co2]", "fired")
	eq(#r.generated, 1, "generator calls")
end)

test("a seek back fires nothing at the seek; the music playing through again is a new pass", function()
	local r = rig("a", EVENTS)
	play(r, 0, 25)
	eq(list(r.fired), "[a:co2, a:confetti]", "before the seek")
	play(r, 5, 9.75)
	eq(list(r.fired), "[a:co2, a:confetti]", "after the seek back to 5")
	at(r, 10)
	eq(list(r.fired), "[a:co2, a:confetti, a:co2]", "the jet at 10 played again")
end)

test("a seek forward fires nothing it passed", function()
	local r = rig("a", EVENTS)
	play(r, 0, 5)
	play(r, 25, 28)
	eq(#r.fired, 0, "after the seek forward")
	play(r, 28, 29.75)
	eq(#r.fired, 0, "a second seek, short of 30")
	at(r, 30)
	eq(list(r.fired), "[a:co2]", "the next event after the seek")
end)

test("a late join fires nothing for past times", function()
	local r = rig("a", EVENTS)
	play(r, 15, 22)
	eq(list(r.fired), "[a:confetti]", "after joining at 15")
end)

test("the switch off is today's path: Today every frame, no fire, no generator call", function()
	local r = rig("a", EVENTS, { Families = { Blasts = false }, Rooms = Kit.ClubLife.Show.Rooms })
	for pos = 0, 40, FRAME do
		eq(at(r, pos, pos == 0), RoomBlasts.Mode.Today, "mode at " .. pos)
	end
	eq(#r.fired, 0, "fired")
	eq(#r.generated, 0, "generator calls")
	eq(#r.warnings, 0, "warnings")
end)

test("on with no source wired: Today, warned once", function()
	local r = rig("a", EVENTS, nil, true)
	play(r, 0, 40)
	eq(at(r, 40), RoomBlasts.Mode.Today, "mode")
	eq(#r.fired, 0, "fired")
	eq(#r.warnings, 1, "warnings")
end)

test("on with a source wired from the start (ClubBlastsWire's session at start): no warning", function()
	local r = rig("a", EVENTS)
	eq(#r.warnings, 0, "warnings at new")
	play(r, 0, 40)
	eq(list(r.fired), "[a:co2, a:confetti, a:co2]", "fired")
	eq(#r.warnings, 0, "warnings after the events")
end)

test("BASELINE and no scene are today's path, and their events never fire late", function()
	local r = rig("a", EVENTS)
	r.scene.value = SCENE.Baseline
	at(r, 0, true)
	for pos = FRAME, 10, FRAME do
		eq(at(r, pos), RoomBlasts.Mode.Today, "mode at " .. pos)
	end
	r.scene.value = SCENE.Orbit
	eq(at(r, 10 + FRAME), RoomBlasts.Mode.Show, "mode after BASELINE")
	r.scene.value = nil
	eq(at(r, 10 + 2 * FRAME), RoomBlasts.Mode.Today, "mode with no scene")
	eq(#r.fired, 0, "fired")
end)

test("a track with no events is today's path", function()
	local r = rig("a", nil)
	play(r, 0, 12)
	eq(at(r, 12), RoomBlasts.Mode.Today, "mode")
	eq(#r.fired, 0, "fired")
end)

test("reduce motion: today's path, the jet not fired", function()
	local r = rig("a", EVENTS)
	r.frame.reduceMotion = true
	play(r, 0, 12)
	eq(at(r, 12), RoomBlasts.Mode.Today, "mode")
	eq(#r.fired, 0, "fired")
end)

test("jets go through the flash guard as the events family; confetti never does", function()
	local r = rig("a", EVENTS)
	r.guard.accept = function(request: FlashRequest): boolean
		return request.family ~= RoomNames.RoomFamily.Events
	end
	play(r, 0, 40)
	eq(list(r.fired), "[a:confetti]", "fired")
	eq(#r.requests, 2, "requests")
	for _, request in r.requests do
		eq(request.family, RoomNames.RoomFamily.Events, "family")
	end
	eq(r.requests[1].id, "jet10", "first request")
	eq(r.requests[1].time, 10, "first request's time")
end)

test("confetti only on an event night", function()
	local r = rig("a", EVENTS)
	r.frame.eventNight = false
	play(r, 0, 40)
	eq(list(r.fired), "[a:co2, a:co2]", "fired")
end)

test("a track change or the music returning starts afresh", function()
	local r = rig("a", EVENTS)
	play(r, 0, 9)
	r.frame.trackKey = nil
	at(r, 9.5)
	r.frame.trackKey = "track"
	at(r, 10)
	eq(#r.fired, 0, "the frame the music returns fires nothing")
	r.frame.trackKey = "other"
	play(r, 0, 12)
	eq(list(r.fired), "[a:co2]", "the new track's jet")
	eq(list(r.generated), "[track, other]", "one generator call per track")
end)

test("a raising generator: today's path, warned once", function()
	local r = rig("a", EVENTS)
	local broken = RoomBlasts.new({
		show = { Families = { Blasts = true }, Rooms = Kit.ClubLife.Show.Rooms },
		source = {
			events = function(_: string, _: RoomBlasts.EventRows): { RoomEvent }?
				error("broken")
			end,
			sceneAt = function(_: string, _: number): ShowNames.SceneId?
				return SCENE.Orbit
			end,
			accept = function(_: FlashRequest): boolean
				return true
			end,
		},
		fire = {
			co2Nozzles = function(_: { string })
				table.insert(r.fired, "co2")
			end,
			confetti = function() end,
		},
		warn = function(m: string)
			table.insert(r.warnings, m)
		end,
	})
	r.frame.songTime, r.frame.discontinuity = 0, true
	eq(broken.step(r.frame), RoomBlasts.Mode.Today, "mode")
	r.frame.songTime, r.frame.discontinuity = 10, false
	broken.step(r.frame)
	eq(#r.fired, 0, "fired")
	eq(#r.warnings, 1, "warnings")
end)

test("two venues side by side fire independently, with no cross-talk in their cursors", function()
	local early = { event("v1jet", 5, FAMILY.Jets) }
	local late = { event("v2jet", 8, FAMILY.Jets), event("v2conf", 9, FAMILY.Confetti) }
	local one = rig("one", early, { Families = { Blasts = true }, Rooms = { Orbit = { events = {} } } })
	local two = rig("two", late, { Families = { Blasts = true }, Rooms = Kit.ClubLife.Show.Rooms })
	two.scene.value = SCENE.Hammer
	at(one, 0, true)
	at(two, 8.5, true) -- two joins late, past its jet at 8
	local pos = FRAME
	while pos <= 4 do
		at(one, pos)
		at(two, 8.5 + pos)
		pos += FRAME
	end
	eq(#one.fired, 0, "venue one short of its jet at 5")
	eq(list(two.fired), "[two:confetti]", "venue two: its confetti at 9, not its jet at 8")
	play(two, 0, 9) -- venue two seeks back and plays its jet; one's cursor is untouched
	eq(list(two.fired), "[two:confetti, two:co2, two:confetti]", "venue two after its seek")
	at(one, 4 + FRAME)
	at(one, 5)
	eq(list(one.fired), "[one:co2]", "venue one's jet, on its own time")
	assert(one.blasts.rows[SCENE.Orbit].jets == OFF, "venue one's rows are its own")
end)

test("a left_right sequence's staggered steps blast their own nozzles, left to right, in order", function()
	local ids = Layout.nozzleIds("N", Config.Co2)
	local steps: { RoomEvent } = {}
	for k, id in ids do
		table.insert(steps, event("jet:10:" .. k, 10 + (k - 1) * FRAME, FAMILY.Jets, { id }))
	end
	local r = rig("a", steps)
	play(r, 0, 10 + #ids * FRAME)
	eq(#r.nozzles, #ids, "one blast a step")
	for k, id in ids do
		eq(r.nozzles[k], id, "step " .. k)
	end
	local both = rig("b", { event("jet:10:1", 10, FAMILY.Jets, { ids[1], ids[#ids] }) })
	play(both, 0, 11)
	eq(list(both.nozzles), "[" .. ids[1] .. " " .. ids[#ids] .. "]", "a mirrored step blasts its pair")
end)

test("jumped: ClubCues' seek rule", function()
	eq(RoomBlasts.jumped(1, nil, 0, 0.25), true, "first frame")
	eq(RoomBlasts.jumped(1.1, 1, 0.1, 0.25), false, "a played frame")
	eq(RoomBlasts.jumped(1, 1, 0, 0.25), false, "a pause")
	eq(RoomBlasts.jumped(5, 1, 0.1, 0.25), true, "a seek forward")
	eq(RoomBlasts.jumped(0.5, 1, 0.1, 0.25), true, "a seek back")
end)

-- BlastsPeakStep over a blasts stub answering `mode`, with today's fires counted
local PREFIX = "CueMap_"
local PEAK_MAP = "10 drop peak"
local SEEK = 0.25
local function peakRig(mode: RoomBlasts.Mode)
	local counts = { co2 = 0, confetti = 0, steps = 0 }
	local frames: { RoomBlasts.Frame } = {}
	local blasts: RoomBlasts.RoomBlasts = {
		step = function(frame: RoomBlasts.Frame): RoomBlasts.Mode
			counts.steps += 1
			table.insert(frames, table.clone(frame))
			return mode
		end,
		rows = {},
	}
	local today: BlastsPeakStep.Today = {
		co2 = function()
			counts.co2 += 1
		end,
		confetti = function()
			counts.confetti += 1
		end,
	}
	local step = BlastsPeakStep.new(PREFIX, function(_message: string) end)
	return step, blasts, today, counts, frames
end
local function peakInput(pos: number, eventNight: boolean): BlastsPeakStep.Input
	return {
		track = "T",
		map = PEAK_MAP,
		pos = pos,
		ran = FRAME,
		seekJump = SEEK,
		reduceMotion = false,
		eventNight = eventNight,
	}
end

test("BlastsPeakStep: a Today peak fires the jets, the confetti on an event night only", function()
	local step, blasts, today, counts = peakRig(RoomBlasts.Mode.Today)
	for t = 9.5, 10.5, FRAME do
		BlastsPeakStep.step(step, blasts, today, peakInput(t, false))
	end
	eq(counts.co2, 1, "jets")
	eq(counts.confetti, 0, "no confetti")
	local night, b2, t2, c2 = peakRig(RoomBlasts.Mode.Today)
	for t = 9.5, 10.5, FRAME do
		BlastsPeakStep.step(night, b2, t2, peakInput(t, true))
	end
	eq(c2.co2, 1, "jets on an event night")
	eq(c2.confetti, 1, "confetti on an event night")
end)

test("BlastsPeakStep: on Show the peak passes unfired and doesn't fire later on Today", function()
	local step, blasts, today, counts = peakRig(RoomBlasts.Mode.Show)
	for t = 9.5, 10.5, FRAME do
		BlastsPeakStep.step(step, blasts, today, peakInput(t, true))
	end
	eq(counts.co2, 0, "the show drove them")
	eq(counts.confetti, 0, "the show drove them")
end)

test("BlastsPeakStep: fills the frame, marks a jump, idles afresh, names the cue map once per track", function()
	local step, blasts, today, _, frames = peakRig(RoomBlasts.Mode.Show)
	BlastsPeakStep.step(step, blasts, today, peakInput(1, true))
	eq(frames[1].trackKey, "T", "track")
	eq(frames[1].discontinuity, true, "first frame")
	eq(frames[1].eventNight, true, "event night")
	BlastsPeakStep.step(step, blasts, today, peakInput(1 + FRAME, false))
	eq(frames[2].discontinuity, false, "on time")
	BlastsPeakStep.step(step, blasts, today, peakInput(50, false))
	eq(frames[3].discontinuity, true, "a seek")
	BlastsPeakStep.idle(step, blasts)
	eq(frames[4].trackKey, nil, "no music")
	BlastsPeakStep.step(step, blasts, today, peakInput(51, false))
	eq(frames[5].discontinuity, true, "afresh after no music")
	eq(BlastsPeakStep.mapName(step, "T"), PREFIX .. "T", "map name")
	eq(BlastsPeakStep.mapName(step, nil), nil, "no track")
end)

print(("%d passed, %d failed"):format(passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
