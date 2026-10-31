-- Offline tests for the event nights' rules (brief 18 §5 items 12 and 15: the pure StaffRules.night, nightEvent,
-- staffEvent and refused in studio/sky/StaffRules.luau). Run from the repo root:
--     luau studio/sky/tests/nights.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The cycle, night,
-- cadence, event and lists below are the tests' own (Kit's shape, not its values), so the expectations don't move when
-- Kit is tuned; Kit's own values are checked in studio/sky/tests/staff.luau. A small server stands in for
-- ServerScriptService.DalbitSky.Sky: it puts each step's state in force and counts the banners.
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

-- the tests' clock: a cycle of PERIOD seconds, dark from DUSK to DAWN seconds into it, every CADENCE-th night an event
local PERIOD, DUSK, DAWN, CADENCE = 100, 30, 70, 3
local CYCLE = "Cycle"
local E = { sky = "Night", crowd = "Busy" }
local PARTY = { Club = { "PartyA", "PartyB" } }
local N = { Locks = { "Crowd", "Event" }, LockReason = "LOCKED" }
local NORMAL = { sky = CYCLE, crowd = "Normal", lists = { Club = { "HouseA" } }, club = false }

-- the night's dusk and dawn, seconds of the clock, for night `number`
local function duskOf(number)
	return (number - 1) * PERIOD + DUSK
end
local function dawnOf(number)
	return (number - 1) * PERIOD + DAWN
end

-- a stand-in server: what is in force, the event's mode, and the nights the banner showed on
local function server()
	local sv = {
		state = { sky = NORMAL.sky, crowd = NORMAL.crowd, lists = { Club = table.clone(NORMAL.lists.Club) }, club = false },
		mode = { kept = nil, source = nil, night = nil },
		banners = {},
		t = 0,
	}
	-- the clock's steps from sv.t up to t, every `dt` seconds (1 by default)
	function sv.to(t, dt)
		while sv.t <= t do
			local night = StaffRules.night(sv.t, PERIOD, DUSK, DAWN, CADENCE)
			local target, mode, dusked = StaffRules.nightEvent(night, sv.mode, sv.state, E, PARTY, CYCLE)
			if target then
				sv.state = target
			end
			sv.mode = mode
			if dusked then
				table.insert(sv.banners, night.number)
			end
			sv.t += dt or 1
		end
	end
	-- a staff event request, refused while locked; true when it went through
	function sv.event(want)
		if StaffRules.refused("Event", sv.mode, N) then
			return false
		end
		local target, mode = StaffRules.staffEvent(want, sv.mode, sv.state, E, PARTY)
		sv.mode = mode
		if target then
			sv.state = target
		end
		return target ~= nil
	end
	-- a staff crowd request: refused while locked; ends a staff event first (StaffRules.crowd)
	function sv.crowd(level)
		if StaffRules.refused("Crowd", sv.mode, N) then
			return false
		end
		local ok, restore, mode = StaffRules.staffCrowd(level, sv.mode)
		sv.mode = mode
		if restore then
			sv.state = restore
		elseif ok then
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

test("the night across the cycle: its number from 1, dark from dusk up to dawn", function()
	local function night(t)
		return StaffRules.night(t, PERIOD, DUSK, DAWN, CADENCE)
	end
	eq(night(0).number, 1, "the clock's start: night 1")
	eq(night(0).dark, false, "the start (the cycle's first key) is day")
	eq(night(DUSK - 0.01).dark, false, "just before dusk")
	eq(night(DUSK).dark, true, "dusk")
	eq(night(DAWN - 0.01).dark, true, "just before dawn")
	eq(night(DAWN).dark, false, "dawn")
	eq(night(PERIOD - 0.01).number, 1, "the cycle's end: still night 1")
	eq(night(PERIOD).number, 2, "the next cycle: night 2")
	eq(night(PERIOD + DUSK + 0.5).dark, true, "night 2's dark")
	eq(night(10 * PERIOD + 5).number, 11, "ten cycles on")
end)

test("the cadence: nights 3, 6, 9 are event nights, the others not", function()
	for number = 1, 12 do
		eq(StaffRules.night(duskOf(number), PERIOD, DUSK, DAWN, CADENCE).event, number % CADENCE == 0,
			"night " .. number)
	end
end)

test("an event night: on at dusk with the sky left as it is, locked; off at dawn, everything put back", function()
	local sv = server()
	sv.to(duskOf(3) - 1)
	eq(sv.on(), false, "nights 1 and 2 and night 3's day: no event")
	sv.to(duskOf(3))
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

test("a staff event already on at an event night's dusk is taken over, locked, and ends at that dawn", function()
	local sv = server()
	sv.to(duskOf(3) - 10)
	eq(sv.event(true), true, "staff turn the event on before night 3's dusk")
	eq(sv.state.sky, E.sky, "a staff event holds the event's sky")
	eq(sv.locked(), false, "not locked: staff own it")
	sv.to(duskOf(3))
	eq(sv.locked(), true, "taken over and locked at dusk")
	eq(sv.state.crowd, E.crowd, "the event's crowd back in force")
	eq(#sv.banners, 1, "the banner shows")
	eq(sv.event(false), false, "staff can't end it now")
	sv.to(dawnOf(3))
	eq(sv.on(), false, "off at that dawn")
	eq(sv.state.sky, CYCLE, "the event's held night goes back to the cycle, so the day comes")
	eq(sv.state.crowd, NORMAL.crowd, "the crowd from before the staff event")
	eq(table.concat(sv.state.lists.Club, ","), "HouseA", "the list from before the staff event")
end)

test("a staff event on a normal night runs past dawn until staff end it", function()
	local sv = server()
	sv.to(duskOf(1) + 5)
	eq(sv.event(true), true, "staff turn it on in night 1")
	sv.to(dawnOf(1) + 5)
	eq(sv.on(), true, "on past night 1's dawn")
	sv.to(duskOf(2) + 5)
	sv.to(dawnOf(2) + 5)
	eq(sv.on(), true, "on through night 2")
	eq(sv.locked(), false, "staff's own, unlocked")
	eq(sv.event(false), true, "staff end it")
	eq(sv.state.sky, CYCLE, "the sky they had put back")
	eq(sv.state.crowd, NORMAL.crowd, "the crowd put back")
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

test("a staff hold on another cue stays at dawn; a hold at the event's sky goes back to the cycle", function()
	local sv = server()
	sv.to(duskOf(3) + 5)
	sv.state.sky = "Golden" -- a sky cue goes ahead while locked
	sv.to(dawnOf(3))
	eq(sv.state.sky, "Golden", "the staff's hold kept")
	sv.to(duskOf(6) + 5)
	sv.state.sky = E.sky
	sv.to(dawnOf(6))
	eq(sv.state.sky, CYCLE, "a hold at night doesn't outlast the dawn")
end)

test("the count runs on whatever staff do", function()
	local sv = server()
	sv.to(duskOf(1) + 5)
	sv.event(true)
	sv.to(duskOf(2) + 5)
	sv.event(false)
	sv.to(duskOf(4) + 5)
	sv.event(true)
	sv.crowd("Low")
	sv.to(duskOf(5) + 5)
	sv.event(false)
	sv.to(duskOf(6) - 20)
	sv.event(true) -- on before night 6's dusk: taken over there
	sv.to(dawnOf(9) + 5)
	eq(table.concat(sv.banners, ","), "3,6,9", "event nights 3, 6 and 9, as without staff")
	eq(sv.on(), false, "night 9's event ended at its dawn")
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
