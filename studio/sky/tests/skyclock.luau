-- Offline tests for the sky's clock readers (studio/sky/client/SkyClock.luau, pure, and the glue
-- studio/sky/client/SkyEvent.luau on a stand-in for ReplicatedStorage.SkySync). Run from the repo root:
--     luau studio/sky/tests/skyclock.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The cycle, cue
-- and cadence below are the tests' own (Kit.Atmosphere's shape, not its values), so the expectations don't move when
-- Kit is tuned.
local SkyClock = require("../client/SkyClock")
local SkyEvent = require("../client/SkyEvent")
local SkyNames = require("../client/SkyNames")

local ATTR = SkyNames.Attr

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

-- a 1000 s cycle: day from 0, dusk at 500, dawn back at 0 (1000); the event's sky is the night key
local EVENT_SKY = "Night"
local ATMOSPHERE = {
	Segments = {
		{ from = "Dawn", seconds = 100 },
		{ from = "Day", seconds = 300 },
		{ from = "Dusk", seconds = 100 },
		{ from = EVENT_SKY, seconds = 500 },
	},
	Night = { from = EVENT_SKY, to = "Dawn" },
	Event = { sky = EVENT_SKY },
	EventNights = { Cadence = 3 },
}
local PERIOD, DUSK = 1000, 500

local function attrs(t)
	local a = { [ATTR.CycleStart] = 0 }
	for k, v in t do
		a[k] = v
	end
	return a
end

test("no clock while SkySync has no CycleStart", function()
	eq(SkyClock.read({}, ATMOSPHERE, 10), nil, "read")
	eq(SkyClock.skyAt({}, PERIOD, 10), nil, "skyAt")
end)

test("the cycle running by day: one place, not dark", function()
	local c = assert(SkyClock.read(attrs({}), ATMOSPHERE, 2250))
	eq(c.period, PERIOD, "period")
	eq(c.dusk, DUSK, "dusk")
	eq(c.dawn, 0, "dawn")
	eq(c.skyAt, 250, "skyAt")
	eq(c.clockAt, 250, "clockAt")
	eq(c.countAt, 250, "countAt")
	eq(c.held, false, "held")
	eq(c.dark, false, "dark")
	eq(c.untilDawn, nil, "untilDawn")
	eq(c.nightFraction, nil, "nightFraction")
end)

test("the night: seconds to dawn and how far in", function()
	local c = assert(SkyClock.read(attrs({}), ATMOSPHERE, 750))
	eq(c.dark, true, "dark")
	eq(c.untilDawn, 250, "untilDawn")
	eq(c.nightFraction, 0.5, "nightFraction")
end)

test("a jump holds the sky; the count holds with it", function()
	local c = assert(SkyClock.read(attrs({ [ATTR.HoldAt] = 600 }), ATMOSPHERE, 250))
	eq(c.held, true, "held")
	eq(c.skyAt, 600, "skyAt")
	eq(c.clockAt, 250, "clockAt")
	eq(c.onClock, false, "onClock")
	eq(c.countAt, 600, "countAt")
	eq(c.dark, true, "dark")
	eq(SkyClock.skyAt(attrs({ [ATTR.HoldAt] = 600 }), PERIOD, 250), 600, "skyAt helper")
end)

test("a staff event's own hold runs the count on the clock", function()
	local a = attrs({ [ATTR.HoldAt] = DUSK, [ATTR.Event] = true, [ATTR.Cue] = EVENT_SKY })
	local c = assert(SkyClock.read(a, ATMOSPHERE, 250))
	eq(c.eventOn, true, "eventOn")
	eq(c.locked, false, "locked")
	eq(c.onClock, true, "onClock")
	eq(c.skyAt, DUSK, "skyAt")
	eq(c.countAt, 250, "countAt")
end)

test("an event night's own event (locked) and a staff event under another cue stay on the sky", function()
	local locked = attrs({ [ATTR.HoldAt] = DUSK, [ATTR.Event] = true, [ATTR.EventLocked] = true, [ATTR.Cue] = EVENT_SKY })
	eq(assert(SkyClock.read(locked, ATMOSPHERE, 250)).onClock, false, "locked onClock")
	eq(assert(SkyClock.read(locked, ATMOSPHERE, 250)).locked, true, "locked")
	local other = attrs({ [ATTR.HoldAt] = DUSK, [ATTR.Event] = true, [ATTR.Cue] = "Dusk" })
	eq(assert(SkyClock.read(other, ATMOSPHERE, 250)).onClock, false, "other cue onClock")
end)

test("the count: an event night dark now, and the seconds to the next one by day", function()
	local dark = assert(SkyClock.read(attrs({ [ATTR.NightCount] = 3, [ATTR.NightDark] = true }), ATMOSPHERE, 750))
	eq(dark.count, 3, "count")
	eq(dark.countDark, true, "countDark")
	eq(dark.eventNight, true, "eventNight")
	eq(dark.untilEvent, 0, "untilEvent dark")
	local day = assert(SkyClock.read(attrs({ [ATTR.NightCount] = 1 }), ATMOSPHERE, 250))
	eq(day.eventNight, false, "eventNight day")
	-- to tonight's dusk (night 2), then one whole cycle to night 3
	eq(day.untilEvent, DUSK - 250 + PERIOD, "untilEvent day")
end)

test("no count published: no event night and no countdown", function()
	local c = assert(SkyClock.read(attrs({}), ATMOSPHERE, 750))
	eq(c.count, nil, "count")
	eq(c.eventNight, false, "eventNight")
	eq(c.untilEvent, nil, "untilEvent")
	eq(c.countDark, false, "countDark")
end)

test("an event is on only while Event is true", function()
	eq(SkyClock.eventOn({ [ATTR.Event] = true }), true, "true")
	eq(SkyClock.eventOn({ [ATTR.Event] = false }), false, "false")
	eq(SkyClock.eventOn({ [ATTR.Event] = "true" }), false, "a string")
	eq(SkyClock.eventOn({}), false, "unset")
end)

test("Cycle from a hold carries on from the held place: no jump, the cycle's count kept", function()
	local start, held = 12345.678, DUSK + 150 -- held in the night while the clock runs on
	for _, now in { start + 3 * PERIOD + 20, start + 7 * PERIOD + 930.25, start + 0.5 } do
		local before = assert(SkyClock.skyAt({ [ATTR.CycleStart] = start, [ATTR.HoldAt] = held }, PERIOD, now))
		local rebased = SkyClock.resume(start, held, now, PERIOD)
		local after = { [ATTR.CycleStart] = rebased }
		local shown = assert(SkyClock.skyAt(after, PERIOD, now))
		eq(math.abs(shown - before) < 1e-6, true, "the same place at the cue (" .. before .. ", " .. shown .. ")")
		local later = assert(SkyClock.skyAt(after, PERIOD, now + 40))
		eq(math.abs(later - (held + 40)) < 1e-6, true, "running on from it (" .. later .. ")")
		eq((now - rebased) // PERIOD, (now - start) // PERIOD, "the cycle's count")
		local c = assert(SkyClock.read(after, ATMOSPHERE, now))
		eq(math.abs(c.clockAt - held) < 1e-6 and c.held == false, true, "a late joiner reads the same clock")
	end
end)

-- a stand-in for SkySync: attributes, and a change signal per attribute
local function fakeSync()
	local values, handlers = {}, {}
	local sync = {}
	function sync:GetAttribute(name)
		return values[name]
	end
	function sync:GetAttributes()
		return table.clone(values)
	end
	function sync:GetAttributeChangedSignal(name)
		return {
			Connect = function(_, fn)
				local list = handlers[name] or {}
				handlers[name] = list
				table.insert(list, fn)
				return {
					Disconnect = function()
						table.remove(list, table.find(list, fn))
					end,
				}
			end,
		}
	end
	function sync:SetAttribute(name, value)
		values[name] = value
		for _, fn in table.clone(handlers[name] or {}) do
			fn()
		end
	end
	return sync
end

test("SkyEvent reads the event and fires on each start and end only", function()
	local sync = fakeSync()
	eq(SkyEvent.on(sync), false, "off at first")
	local seen = {}
	local conn = SkyEvent.changed(sync, function(on)
		table.insert(seen, on)
	end)
	sync:SetAttribute(ATTR.Event, true)
	sync:SetAttribute(ATTR.Event, true)
	sync:SetAttribute(ATTR.EventLocked, true)
	eq(SkyEvent.on(sync), true, "on")
	eq(SkyEvent.locked(sync), true, "locked")
	sync:SetAttribute(ATTR.Event, false)
	eq(#seen, 2, "changes seen")
	eq(seen[1], true, "first change")
	eq(seen[2], false, "second change")
	conn:Disconnect()
	sync:SetAttribute(ATTR.Event, true)
	eq(#seen, 2, "nothing after its lifetime ends")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skyclock tests failed: " .. table.concat(failed, ", "))
end
