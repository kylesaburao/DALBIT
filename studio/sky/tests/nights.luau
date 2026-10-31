-- Offline tests for the event nights' rules (brief 18 §5 items 12, 15 and 22, brief 19 item 11: the pure NightCount in
-- studio/sky/client/NightCount.luau, and StaffRules.nightEvent, staffEvent and refused in studio/sky/StaffRules.luau).
-- Run from the repo root:
--     luau studio/sky/tests/nights.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The cycle, night,
-- keys, cadence, event and lists below are the tests' own (Kit's shape, not its values), so the expectations don't
-- move when Kit is tuned; Kit's own values are checked in studio/sky/tests/staff.luau. A small server stands in for
-- ServerScriptService.DalbitSky.Sky: its sky runs on the clock or holds a key (the sky cue in force), it follows the
-- count at each cue, each change of the event mode and each step (NightCount.follow: on the sky, or on the clock while
-- a staff event holds its own sky, when it takes no night step), puts each step's state in force and counts the
-- banners.
local NightCount = require("../client/NightCount")
local StaffRules = require("../StaffRules")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

-- the tests' clock: a cycle of PERIOD seconds, dark from DUSK to DAWN seconds into it, every CADENCE-th night an
-- event; the sky cues' keys, seconds into the cycle (Night in the night, the others in the day)
local PERIOD, DUSK, DAWN, CADENCE = 100, 30, 70, 3
local CYCLE = "Cycle"
local KEYS = { Noon = 10, Golden = 20, Night = 50, Sunrise = 75 }
local E = { sky = "Night", crowd = "Busy" }
local PARTY = { Club = { "PartyA", "PartyB" } }
local N = { Locks = { "Crowd", "Event" }, LockReason = "LOCKED" }
local NORMAL = { sky = CYCLE, crowd = "Normal", lists = { Club = { "HouseA" } }, club = false }

-- night `number`'s dusk and dawn, seconds of the clock, while the sky runs on the cycle from the start
local function duskOf(number)
	return (number - 1) * PERIOD + DUSK
end
local function dawnOf(number)
	return (number - 1) * PERIOD + DAWN
end

-- a stand-in server: what is in force, the event's mode, the night count, and the nights the banner showed on
local function server()
	local sv = {
		state = { sky = NORMAL.sky, crowd = NORMAL.crowd, lists = { Club = table.clone(NORMAL.lists.Club) }, club = false },
		mode = { kept = nil, source = nil, night = nil },
		banners = {},
		t = 0,
		count = 0,
	}
	-- the clock's place in the cycle (CycleStart 0), and the sky's: the clock's on the cycle, else the held cue's key
	function sv.clock()
		return NightCount.at(nil, 0, sv.t, PERIOD)
	end
	function sv.at()
		return if sv.state.sky == CYCLE then sv.clock() else KEYS[sv.state.sky]
	end
	-- whether the count runs on the clock, from what the server publishes (Event, EventLocked, Cue)
	function sv.onClock()
		return NightCount.onClock(sv.mode.kept ~= nil, sv.mode.source == StaffRules.AUTO, sv.state.sky, E.sky)
	end
	sv.nights = NightCount.new(sv.at())
	-- follow the count to now, counting a dusk its place passed; sv.place is the count's place, sv.count the count
	function sv.follow()
		sv.place = NightCount.follow(sv.nights, sv.at(), sv.clock(), sv.onClock(), PERIOD, DUSK, DAWN)
		sv.count = sv.nights.count
	end
	sv.follow()
	-- the clock's steps from sv.t up to t, every `dt` seconds (1 by default); no night step while on the clock
	function sv.to(t, dt)
		while sv.t <= t do
			sv.follow()
			if not sv.onClock() then
				local night = NightCount.night(sv.count, sv.at(), PERIOD, DUSK, DAWN, CADENCE)
				local target, mode, dusked = StaffRules.nightEvent(night, sv.mode, sv.state, E, PARTY)
				sv.follow()
				if target then
					sv.state = target
				end
				sv.mode = mode
				sv.follow()
				if dusked then
					table.insert(sv.banners, night.number)
				end
			end
			sv.t += dt or 1
		end
		sv.t -= dt or 1 -- the last step taken is the clock's now
	end
	-- a sky cue (never locked): hold a key, or CYCLE to run on the clock; then one step
	function sv.cue(cue)
		sv.follow()
		sv.state.sky = cue
		sv.follow()
		sv.to(sv.t)
	end
	-- a staff event request, refused while locked; true when it went through
	function sv.event(want)
		if StaffRules.refused("Event", sv.mode, N) then
			return false
		end
		local target, mode = StaffRules.staffEvent(want, sv.mode, sv.state, E, PARTY)
		sv.follow()
		sv.mode = mode
		if target then
			sv.state = target
		end
		sv.follow()
		return target ~= nil
	end
	-- a staff crowd request: refused while locked; ends a staff event first (StaffRules.crowd)
	function sv.crowd(level)
		if StaffRules.refused("Crowd", sv.mode, N) then
			return false
		end
		local ok, restore, mode = StaffRules.staffCrowd(level, sv.mode)
		sv.follow()
		sv.mode = mode
		if restore then
			sv.state = restore
		end
		sv.follow()
		if not restore and ok then
			sv.state.crowd = level
		end
		return ok
	end
	function sv.on()
		return sv.mode.kept ~= nil
	end
	function sv.locked()
		return sv.mode.source == StaffRules.AUTO
	end
	return sv
end

test("dark from dusk up to dawn; a dusk passed only from day to night", function()
	local function dark(at)
		return NightCount.dark(at, PERIOD, DUSK, DAWN)
	end
	local function dusks(from, to)
		return NightCount.dusks(from, to, PERIOD, DUSK, DAWN)
	end
	eq(dark(0), false, "the start (the cycle's first key) is day")
	eq(dark(DUSK - 0.01), false, "just before dusk")
	eq(dark(DUSK), true, "dusk")
	eq(dark(DAWN - 0.01), true, "just before dawn")
	eq(dark(DAWN), false, "dawn")
	eq(dusks(DUSK - 1, DUSK), 1, "the cycle running into the night")
	eq(dusks(DUSK, DUSK + 1), 0, "running on in the night")
	eq(dusks(DAWN - 1, DAWN), 0, "running into the day")
	eq(dusks(PERIOD - 1, 0), 0, "round the cycle's end, in the day")
	eq(dusks(KEYS.Noon, KEYS.Night), 1, "a jump from day into the night")
	eq(dusks(KEYS.Night, KEYS.Sunrise), 0, "a jump from the night into the day")
	eq(dusks(KEYS.Night, DUSK), 0, "a jump back within the night")
	eq(dusks(KEYS.Sunrise, KEYS.Noon), 0, "a jump within the day")
	eq(dusks(KEYS.Night, KEYS.Night), 0, "a hold")
end)

test("the cadence: nights 3, 6, 9 are event nights, the others and the start not", function()
	eq(NightCount.night(0, 0, PERIOD, DUSK, DAWN, CADENCE).event, false, "before the first dusk")
	for number = 1, 12 do
		eq(NightCount.night(number, DUSK, PERIOD, DUSK, DAWN, CADENCE).event, number % CADENCE == 0, "night " .. number)
	end
end)

test("cycle and at: the tests' cycle read from a Kit.Atmosphere's shape, and the sky's place", function()
	local atmosphere = {
		Segments = {
			{ from = "Golden", seconds = DUSK },
			{ from = "Blue", seconds = DAWN - DUSK },
			{ from = "Dawn", seconds = PERIOD - DAWN },
		},
		Night = { from = "Blue", to = "Dawn" },
	}
	local period, dusk, dawn = NightCount.cycle(atmosphere)
	eq(period, PERIOD, "the segments' whole length")
	eq(dusk, DUSK, "Night's from key's start")
	eq(dawn, DAWN, "Night's to key's start")
	eq(NightCount.at(nil, 1000, 1000 + 2 * PERIOD + 5, PERIOD), 5, "running: the time since CycleStart round the cycle")
	eq(NightCount.at(KEYS.Night, 1000, 1000 + 5, PERIOD), KEYS.Night, "held: HoldAt")
end)

test("ahead and untilEvent: the nights and the running sky's seconds to the next event night", function()
	eq(NightCount.ahead(0, false, CADENCE), 2, "at the start: night 1 comes, the event in 2 nights")
	eq(NightCount.ahead(2, false, CADENCE), 0, "night 2's day: night 3 is tonight")
	eq(NightCount.ahead(3, true, CADENCE), 0, "in night 3: tonight")
	eq(NightCount.ahead(3, false, CADENCE), 2, "night 3's day: night 4 comes, the event in 2")
	eq(NightCount.ahead(4, true, CADENCE), 2, "in night 4: the event in 2")
	local function untilEvent(count, at)
		return NightCount.untilEvent(count, at, PERIOD, DUSK, DAWN, CADENCE)
	end
	eq(untilEvent(2, KEYS.Noon), DUSK - KEYS.Noon, "night 2's day: to tonight's dusk")
	eq(untilEvent(3, KEYS.Night), 0, "in night 3")
	eq(untilEvent(3, KEYS.Sunrise), PERIOD - KEYS.Sunrise + DUSK + 2 * PERIOD, "night 3's day: past nights 4 and 5")
	eq(untilEvent(1, KEYS.Night), PERIOD - KEYS.Night + DUSK + PERIOD, "in night 1: past night 2")
end)

test("an event night: on at dusk with the sky left as it is, locked; off at dawn, everything put back", function()
	local sv = server()
	sv.to(duskOf(3) - 1)
	eq(sv.on(), false, "nights 1 and 2 and night 3's day: no event")
	sv.to(duskOf(3))
	eq(sv.count, 3, "night 3")
	eq(sv.on(), true, "on at night 3's dusk")
	eq(sv.locked(), true, "locked")
	eq(sv.state.sky, CYCLE, "the sky cue left as it is (the cycle is at night)")
	eq(sv.state.crowd, E.crowd, "the event's crowd")
	eq(table.concat(sv.state.lists.Club, ","), "PartyA,PartyB", "the party list")
	eq(sv.state.club, true, "the club's event")
	sv.to(dawnOf(3) - 1)
	eq(sv.on(), true, "on through the night")
	sv.to(dawnOf(3))
	eq(sv.on(), false, "off at dawn")
	eq(sv.locked(), false, "unlocked")
	eq(sv.state.sky, CYCLE, "the sky still the cycle")
	eq(sv.state.crowd, NORMAL.crowd, "the crowd put back")
	eq(table.concat(sv.state.lists.Club, ","), "HouseA", "the list put back")
	eq(sv.state.club, false, "the club's event put back")
	sv.to(duskOf(6) - 1)
	eq(sv.on(), false, "nights 4 and 5: no event")
end)

test("the lock: staff can't end an event night's event or change the crowd; other requests go ahead", function()
	local sv = server()
	sv.to(duskOf(3) + 5)
	eq(StaffRules.refused("Event", sv.mode, N), N.LockReason, "the event toggle refused, with the reason")
	eq(StaffRules.refused("Crowd", sv.mode, N), N.LockReason, "the crowd level refused, with the reason")
	eq(StaffRules.refused("Cue", sv.mode, N), nil, "a sky cue goes ahead")
	eq(StaffRules.refused("Banner", sv.mode, N), nil, "a banner goes ahead")
	eq(sv.event(false), false, "staff end refused")
	eq(sv.on(), true, "still on")
	eq(sv.event(true), false, "staff on refused")
	eq(sv.crowd("Low"), false, "crowd change refused")
	eq(sv.state.crowd, E.crowd, "the crowd kept")
	local target = StaffRules.staffEvent(false, sv.mode, sv.state, E, PARTY)
	eq(target, nil, "staffEvent itself does nothing while locked")
	eq((StaffRules.staffCrowd("Low", sv.mode)), false, "staffCrowd itself refuses while locked (no event end)")
	sv.to(dawnOf(3))
	eq(StaffRules.refused("Crowd", sv.mode, N), nil, "after dawn: the crowd free")
	eq(sv.crowd("Low"), true, "and changed")
end)

test("holding at night on an event night keeps the event going; the count waits", function()
	local sv = server()
	sv.to(duskOf(3) + 5)
	sv.cue("Night")
	sv.to(dawnOf(3) + 4 * PERIOD)
	eq(sv.on(), true, "on long past the clock's dawn")
	eq(sv.locked(), true, "still locked")
	eq(sv.count, 3, "still night 3")
	eq(#sv.banners, 1, "one banner")
	sv.cue(CYCLE) -- back on the clock, which is in the day
	eq(sv.on(), false, "off when the sky leaves the night")
	eq(sv.state.sky, CYCLE, "the sky the staff set")
	eq(sv.state.crowd, NORMAL.crowd, "the crowd put back")
end)

test("skipping past dawn ends an event night's event, the sky as the staff set it", function()
	local sv = server()
	sv.to(duskOf(3) + 5)
	eq(sv.on(), true, "on in night 3")
	sv.cue("Sunrise")
	eq(sv.on(), false, "off at the jump into the day")
	eq(sv.locked(), false, "unlocked")
	eq(sv.state.sky, "Sunrise", "the staff's hold kept")
	eq(sv.state.crowd, NORMAL.crowd, "the crowd put back")
	eq(sv.count, 3, "no night counted")
end)

test("skipping ahead through nights counts them, and can land on an event night and start it", function()
	local sv = server()
	sv.to(duskOf(1) + 5)
	eq(sv.count, 1, "night 1 on the clock")
	sv.cue("Noon")
	sv.cue("Night")
	eq(sv.count, 2, "a skip into night 2")
	eq(sv.on(), false, "night 2: no event")
	sv.cue("Noon")
	sv.cue("Night")
	eq(sv.count, 3, "a skip into night 3")
	eq(sv.on(), true, "night 3's event starts at the skip")
	eq(sv.locked(), true, "locked")
	eq(table.concat(sv.banners, ","), "3", "its banner")
	sv.cue(CYCLE) -- back on the clock, still in its night
	eq(sv.count, 3, "the clock's night is the same night")
	eq(sv.on(), true, "on")
	sv.to(dawnOf(1))
	eq(sv.on(), false, "off at the clock's dawn")
	sv.to(duskOf(2))
	eq(sv.count, 4, "the clock's next dusk: night 4")
end)

test("stopping the clock freezes the count", function()
	local sv = server()
	sv.to(KEYS.Noon)
	sv.cue("Noon")
	sv.to(10 * PERIOD)
	eq(sv.count, 0, "held at noon: no night")
	eq(#sv.banners, 0, "no event")
	sv.cue(CYCLE)
	sv.to(10 * PERIOD + PERIOD - 1)
	eq(sv.count, 1, "the clock runs again: night 1")
end)

test("a jump back within an event night stays in it", function()
	local sv = server()
	sv.to(duskOf(3) + 25)
	sv.cue("Night")
	eq(sv.count, 3, "the same night")
	eq(sv.on(), true, "still on")
	eq(#sv.banners, 1, "no second banner")
end)

test("a staff event's hold counts the clock's nights; released, the count is the clock's", function()
	local sv = server()
	sv.to(duskOf(1) + 5)
	eq(sv.event(true), true, "staff turn it on in night 1")
	eq(sv.state.sky, E.sky, "it holds the event's sky")
	sv.to(dawnOf(2) + 5)
	eq(sv.on(), true, "on past the clock's dawns")
	eq(sv.count, 2, "on the clock: night 2")
	eq(sv.locked(), false, "staff's own, unlocked")
	eq(sv.event(false), true, "staff end it")
	eq(sv.count, 2, "after release: the two clock nights counted")
	eq(sv.state.sky, CYCLE, "the sky they had put back")
	eq(sv.state.crowd, NORMAL.crowd, "the crowd put back")
	sv.to(duskOf(3))
	eq(sv.count, 3, "the clock's next dusk: night 3")
	eq(sv.locked(), true, "night 3's own event, on the clock's night 3")
end)

test("a staff event's own jump into the night counts none; its place is the clock's", function()
	local sv = server()
	sv.to(KEYS.Noon)
	sv.event(true)
	eq(sv.count, 0, "no night: the clock is in the day")
	eq(NightCount.dark(sv.place, PERIOD, DUSK, DAWN), false, "the count's place is the clock's day (NightDark)")
	sv.to(duskOf(1))
	eq(sv.count, 1, "the clock's dusk: night 1")
	eq(NightCount.dark(sv.place, PERIOD, DUSK, DAWN), true, "dark on the clock")
end)

test("an event night wholly inside a staff event is folded into it; the next event night is on the clock's", function()
	local sv = server()
	sv.to(duskOf(1) + 5)
	sv.event(true)
	sv.to(dawnOf(3) + 5)
	eq(sv.count, 3, "night 3 counted on the clock")
	eq(sv.locked(), false, "no event of its own: folded into the staff event")
	eq(sv.mode.source, StaffRules.STAFF, "still the staff's event")
	eq(#sv.banners, 0, "no banner")
	eq(sv.event(false), true, "staff end it")
	eq(sv.count, 3, "after release: night 3")
	sv.to(duskOf(6) - 1)
	eq(sv.on(), false, "nights 4 and 5: no event")
	sv.to(duskOf(6))
	eq(sv.count, 6, "night 6 on the clock's night 6")
	eq(sv.locked(), true, "its own event, locked")
	eq(table.concat(sv.banners, ","), "6", "its banner")
end)

test("released inside an event night, that night's own event takes over and ends at its dawn", function()
	local sv = server()
	sv.to(duskOf(1) + 5)
	sv.event(true)
	sv.to(duskOf(3) + 5)
	eq(sv.count, 3, "night 3 on the clock")
	eq(sv.locked(), false, "folded while the staff event holds")
	eq(sv.event(false), true, "staff end it inside night 3")
	sv.to(sv.t + 1)
	eq(sv.on(), true, "night 3's own event takes over")
	eq(sv.locked(), true, "locked")
	eq(sv.state.sky, CYCLE, "the sky as the release left it")
	eq(sv.state.crowd, E.crowd, "the event's crowd")
	eq(table.concat(sv.banners, ","), "3", "its banner")
	sv.to(dawnOf(3))
	eq(sv.on(), false, "off at the clock's dawn")
	eq(sv.state.crowd, NORMAL.crowd, "the crowd from before the staff event")
	eq(table.concat(sv.state.lists.Club, ","), "HouseA", "the list from before the staff event")
end)

test("a plain staff hold freezes the count, inside a staff event too", function()
	local sv = server()
	sv.to(duskOf(1) + 5)
	sv.cue("Night")
	sv.to(dawnOf(4))
	eq(sv.count, 1, "a plain hold at Night: still night 1")
	sv.cue(CYCLE)
	eq(sv.count, 1, "released into the clock's day: no night counted")
	sv.event(true)
	sv.cue("Noon") -- staff move the sky off the event's own hold: a plain hold
	sv.to(dawnOf(7))
	eq(sv.on(), true, "the staff event still on")
	eq(sv.count, 1, "held at noon: still night 1")
	sv.cue(E.sky)
	eq(sv.count, 1, "back on the event's own sky: on the clock again, the jump counting none (the clock is in the day)")
	sv.to(duskOf(8))
	eq(sv.count, 2, "the clock's next dusk: night 2")
end)

test("untilEvent counts down on the clock during a staff event's hold, and waits in a plain hold", function()
	local function untilEvent(count, at)
		return NightCount.untilEvent(count, at, PERIOD, DUSK, DAWN, CADENCE)
	end
	-- the count's place as a client reads it from SkySync (Event, EventLocked, Cue, HoldAt, CycleStart)
	local function place(sv)
		local holdAt = if sv.state.sky == CYCLE then nil else KEYS[sv.state.sky]
		return NightCount.at(if sv.onClock() then nil else holdAt, 0, sv.t, PERIOD)
	end
	local sv = server()
	sv.to(duskOf(1) + 5)
	sv.event(true)
	sv.to(KEYS.Noon + PERIOD)
	eq(place(sv), sv.place, "the client's place is the server's")
	local before = untilEvent(sv.count, place(sv))
	eq(before, DUSK - KEYS.Noon + PERIOD, "night 1's day on the clock: past night 2 to night 3's dusk")
	sv.to(sv.t + 5)
	eq(untilEvent(sv.count, place(sv)), before - 5, "five seconds on the clock: five less")
	sv.event(false)
	sv.cue("Noon")
	local held = untilEvent(sv.count, place(sv))
	sv.to(sv.t + 5)
	eq(untilEvent(sv.count, place(sv)), held, "a plain hold: it waits")
end)

test("a staff event whose sky runs is taken over at an event night's dusk, and ends at its dawn", function()
	local sv = server()
	sv.to(duskOf(3) - 10)
	eq(sv.event(true), true, "staff turn the event on in night 3's day")
	eq(sv.count, 2, "its jump into the night counts none")
	sv.cue(CYCLE) -- staff put the sky back on the clock; the event stays on
	eq(sv.on(), true, "the staff event on")
	sv.to(duskOf(3))
	eq(sv.count, 3, "night 3")
	eq(sv.locked(), true, "taken over and locked")
	eq(sv.state.crowd, E.crowd, "the event's crowd back in force")
	eq(#sv.banners, 1, "the banner shows")
	eq(sv.event(false), false, "staff can't end it now")
	sv.to(dawnOf(3))
	eq(sv.on(), false, "off at the dawn")
	eq(sv.state.crowd, NORMAL.crowd, "the crowd from before the staff event")
	eq(table.concat(sv.state.lists.Club, ","), "HouseA", "the list from before the staff event")
end)

test("a crowd level in a staff event ends it (one choice); in an event night's, it is refused", function()
	local sv = server()
	sv.to(duskOf(1) + 5)
	sv.event(true)
	eq(sv.crowd("Low"), true, "the level goes ahead")
	eq(sv.on(), false, "and ends the staff event")
	eq(sv.state.sky, CYCLE, "what it kept put back")
	eq(sv.state.crowd, "Low", "with the crowd at the level")
	sv.to(duskOf(3) + 5)
	eq(sv.crowd("Low"), false, "refused in the event night's")
	eq(sv.on(), true, "which stays on")
end)

test("one banner per event dusk, however often the clock steps", function()
	local sv = server()
	sv.to(dawnOf(3) + 5, 0.25)
	eq(table.concat(sv.banners, ","), "3", "one banner at night 3's dusk")
	sv.to(duskOf(6) + 20, 0.1)
	eq(table.concat(sv.banners, ","), "3,6", "one more at night 6's")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
