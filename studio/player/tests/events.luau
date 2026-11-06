-- Offline tests for the MOON panel's EVENTS tab (phase 5q, brief 18 §5 item 19; brief 25 Answers 1): the pure module
-- studio/player/client/EventsRules.luau (the schedule from SkySync's night count, the EVENT section's words, the clock,
-- the weather and the crowd level) and Kit.Events as published. The disc's ring is MoonRules' (tests/moon.luau). Plan.luau and Kit.luau are passed in as
-- source text and loaded in a shim environment (as studio/player/tests/photo.luau's). Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/events.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The rules' tests use
-- their own words (W, Kit's shape), so the expectations don't move when Kit's words are tuned; Kit's own are checked
-- at the end.
local EventsRules = require("../client/EventsRules")

local planSrc, kitSrc = ...
assert(planSrc and kitSrc, "pass Plan.luau and Kit.luau source (see the header)")

-- ---------------------------------------------------------------- Kit, offline
local function enumProxy(path)
	return setmetatable({ Name = path }, {
		__index = function(t, k)
			local v = enumProxy(path .. "." .. tostring(k))
			rawset(t, k, v)
			return v
		end,
	})
end
local function vector(x, y, z)
	return { X = x or 0, Y = y or 0, Z = z or 0 }
end
local modules = {}
local function load(src, name)
	local env = setmetatable({
		script = { Parent = { Plan = "Plan" } },
		require = function(m)
			return assert(modules[m], "no module " .. tostring(m))
		end,
		Color3 = {
			fromRGB = function(r, g, b)
				return { R = r / 255, G = g / 255, B = b / 255 }
			end,
			new = function(r, g, b)
				return { R = r, G = g, B = b }
			end,
		},
		Enum = enumProxy("Enum"),
		Vector3 = { new = vector },
	}, { __index = _G })
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end
modules.Plan = load(planSrc, "Plan")
local Kit = load(kitSrc, "Kit")
local V = Kit.Events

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

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

-- the tests' own words: numbers alone where the rules format one, so a row reads back as numbers
local W = {
	Tonight = "TONIGHT", Tomorrow = "TOMORROW", InNights = "IN %d", NightNumber = "%d",
	On = "ON", Off = "OFF", Automatic = "AUTO", Staff = "STAFF", EndsAutomatic = "DAWN", EndsStaff = "STAFF END",
	ClockFormat = "%02d:%02d", Rain = "RAIN", Clear = "CLEAR", RainAbove = 0,
}
local CADENCE = 3

-- how many nights after tonight a row's `when` says
local function ahead(when: string): number
	if when == W.Tonight then
		return 0
	elseif when == W.Tomorrow then
		return 1
	end
	return assert(tonumber(string.match(when, "^IN (%d+)$")), "a when: " .. when)
end

-- ---------------------------------------------------------------- tonight
test("tonight: the night under way while dark, the next one by day", function()
	eq(EventsRules.tonight(0, false), 1, "before the first dusk: night 1 comes")
	eq(EventsRules.tonight(1, true), 1, "night 1 under way")
	eq(EventsRules.tonight(1, false), 2, "the day after night 1: night 2 comes")
	eq(EventsRules.tonight(5, true), 5, "night 5 under way")
	eq(EventsRules.tonight(5, false), 6, "the day after night 5")
end)

-- ---------------------------------------------------------------- the schedule
test("the schedule by day: tonight an event night, then every third", function()
	-- by day after night 2: tonight is night 3, an event night
	local rows = EventsRules.schedule(2, false, CADENCE, 3, W)
	eq(rows[1].night, "3", "first")
	eq(rows[1].when, W.Tonight, "first's when")
	eq(rows[2].night, "6", "second")
	eq(rows[2].when, "IN 3", "second's when")
	eq(rows[3].night, "9", "third")
	eq(rows[3].when, "IN 6", "third's when")
end)

test("the schedule at night: the event night under way is TONIGHT until its dawn", function()
	local rows = EventsRules.schedule(3, true, CADENCE, 1, W)
	eq(rows[1].night, "3", "night 3 under way")
	eq(rows[1].when, W.Tonight, "TONIGHT while dark")
	-- its dawn: the count stays 3, the sky is light, so tonight is night 4 and the next event is night 6
	rows = EventsRules.schedule(3, false, CADENCE, 1, W)
	eq(rows[1].night, "6", "after its dawn")
	eq(rows[1].when, "IN 2", "two nights after tonight's")
end)

test("the next event in one night: TOMORROW; in two: IN 2", function()
	-- by day after night 1: tonight is night 2, the event is night 3
	local rows = EventsRules.schedule(1, false, CADENCE, 1, W)
	eq(rows[1].night, "3", "night 3")
	eq(rows[1].when, W.Tomorrow, "one night after tonight's")
	-- night 2 under way: the same
	eq(EventsRules.schedule(2, true, CADENCE, 1, W)[1].when, W.Tomorrow, "night 2 under way")
	-- before the first dusk: tonight is night 1, the event is night 3
	rows = EventsRules.schedule(0, false, CADENCE, 1, W)
	eq(rows[1].night, "3", "from the start")
	eq(rows[1].when, "IN 2", "two nights after tonight's")
	eq(EventsRules.schedule(1, true, CADENCE, 1, W)[1].when, "IN 2", "night 1 under way")
end)

test("the count of rows is the count asked for", function()
	for _, n in { 1, 2, 3, 5 } do
		eq(#EventsRules.schedule(4, false, CADENCE, n, W), n, "rows for " .. n)
	end
	eq(#EventsRules.schedule(4, false, CADENCE, V.ScheduleCount, W), V.ScheduleCount, "Kit's ScheduleCount")
end)

-- The oracle: the server's rule, an event night is a count over 0 that Cadence divides. Over every count, dark and
-- not, and two cadences: the rows are the event nights from tonight's on, none skipped, each `when` its distance.
test("every count, dark and not: the rows are exactly the next event nights", function()
	for _, cadence in { CADENCE, 4 } do
		for count = 0, 40 do
			for _, dark in { false, true } do
				local tonight = if dark then count else count + 1
				local rows = EventsRules.schedule(count, dark, cadence, 4, W)
				local want = {}
				local n = tonight
				while #want < 4 do
					if n > 0 and n % cadence == 0 then
						table.insert(want, n)
					end
					n += 1
				end
				local where = string.format("count %d %s, cadence %d", count, if dark then "dark" else "light", cadence)
				for i, r in rows do
					eq(tonumber(r.night), want[i], "row " .. i .. " at " .. where)
					eq(ahead(r.when), want[i] - tonight, "row " .. i .. "'s when at " .. where)
					eq(r.ahead, want[i] - tonight, "row " .. i .. "'s ahead at " .. where)
				end
				-- TONIGHT exactly when tonight's night is an event night
				eq(rows[1].when == W.Tonight, tonight > 0 and tonight % cadence == 0, "TONIGHT at " .. where)
			end
		end
	end
end)

-- ---------------------------------------------------------------- the EVENT section
test("status: off, automatic (locked) and staff, with when each ends", function()
	local off = EventsRules.status(false, false, W)
	eq(off.state, W.Off, "off")
	eq(off.source, nil, "off has no source")
	eq(off.ends, nil, "off has no end")
	local auto = EventsRules.status(true, true, W)
	eq(auto.state, W.On, "auto on")
	eq(auto.source, W.Automatic, "auto's source")
	eq(auto.ends, W.EndsAutomatic, "auto ends at dawn")
	local staff = EventsRules.status(true, false, W)
	eq(staff.state, W.On, "staff on")
	eq(staff.source, W.Staff, "staff's source")
	eq(staff.ends, W.EndsStaff, "staff runs until staff end it")
	eq(EventsRules.status(false, true, W).state, W.Off, "a lock without the event reads off")
	local venue = EventsRules.status(false, false, W, true)
	eq(venue.state, W.On, "a venue's own event, the house's off: on")
	eq(venue.source, W.Staff, "started by staff")
	eq(venue.ends, W.EndsStaff, "until staff end it")
	eq(EventsRules.status(false, true, W, true).source, W.Staff, "the house's lock says nothing of a venue's event")
	eq(EventsRules.status(true, true, W, true).source, W.Automatic, "the event night's own, both on")
	eq(EventsRules.status(false, false, W, false).state, W.Off, "no event at all")
end)

-- ---------------------------------------------------------------- the clock, the weather, the crowd
test("the clock: ClockTime as hours and minutes", function()
	eq(EventsRules.clock(0, W), "00:00", "midnight")
	eq(EventsRules.clock(13.5, W), "13:30", "half past one")
	eq(EventsRules.clock(13.95, W), "13:57", "a float a hair under the minute")
	eq(EventsRules.clock(6 + 1 / 60, W), "06:01", "one past six")
	eq(EventsRules.clock(18.45, W), "18:27", "dusk")
	eq(EventsRules.clock(23.999, W), "23:59", "just before midnight")
	eq(EventsRules.clock(24, W), "00:00", "the day's end is midnight")
	for m = 0, 24 * 60 - 1 do
		local want = string.format("%02d:%02d", m // 60, m % 60)
		eq(EventsRules.clock(m / 60, W), want, "minute " .. m)
	end
end)

test("the weather: RAIN over RainAbove, else CLEAR", function()
	eq(EventsRules.weather(0, W), W.Clear, "dry")
	eq(EventsRules.weather(0.01, W), W.Rain, "fading in")
	eq(EventsRules.weather(1, W), W.Rain, "a full shower")
end)

test("the crowd: a known level, else the default", function()
	local levels = "Low,Normal,Busy"
	eq(EventsRules.crowd("Busy", levels, "Normal"), "Busy", "busy")
	eq(EventsRules.crowd("Low", levels, "Normal"), "Low", "low")
	eq(EventsRules.crowd(nil, levels, "Normal"), "Normal", "absent")
	eq(EventsRules.crowd("Rave", levels, "Normal"), "Normal", "unknown")
	eq(EventsRules.crowd(3, levels, "Normal"), "Normal", "not a string")
end)

-- ---------------------------------------------------------------- Kit.Events
test("Kit: EVENTS is a MOON panel tab, and its night count and event state are SkySync's", function()
	truthy(table.find(Kit.Profile.Client.Tabs, Kit.MoonPanel.EventsTab), "EVENTS among the MOON panel's tabs")
	eq(Kit.MoonPanel.PulsePeriod, V.PulsePeriod, "the MOON disc breathes at the event's period")
	eq(V.Cadence, Kit.Atmosphere.EventNights.Cadence, "the server's cadence")
	local A = Kit.Atmosphere.Attributes
	for _, key in { "CountAttribute", "DarkAttribute", "EventAttribute", "LockAttribute" } do
		truthy(type(V[key]) == "string", "Kit.Events." .. key .. " is a name")
		truthy(A[V[key]], "Kit.Events." .. key .. " (" .. tostring(V[key]) .. ") is one of SkySync's attributes")
	end
	eq(V.LockAttribute, Kit.Atmosphere.EventNights.LockAttribute, "the lock's attribute")
	eq(V.CountAttribute, Kit.Atmosphere.EventNights.CountAttribute, "the night count's attribute")
	eq(V.DarkAttribute, Kit.Atmosphere.EventNights.DarkAttribute, "the dark attribute")
	truthy(table.find(string.split(V.CrowdLevels, ","), V.CrowdDefault), "the crowd's default is a level")
end)

test("Kit: every entry publishes as an attribute", function()
	for name, value in V do
		local t = type(value)
		truthy(t == "string" or t == "number" or t == "boolean", "Kit.Events." .. name .. " is a " .. t)
	end
	truthy(V.PulseDepth > Kit.Display.RingLitTransparency and V.PulseDepth < Kit.Display.RingRestTransparency,
		"PulseDepth between the Lit and Rest ring roles")
	truthy(V.PulsePeriod > 0 and V.Refresh > 0 and V.ScheduleCount >= 1, "the timings and the count")
end)

test("Kit: the words are upper-case English, no middle dot, and read through the rules", function()
	for name, value in V do
		if type(value) == "string" and not string.match(name, "Attribute$") and not string.match(name, "^Crowd") then
			local words = string.gsub(value, "%%%d*d", "") -- a format's numbers (%d, %02d) stay lower case
			eq(string.upper(words), words, "Kit.Events." .. name .. " in capitals")
			for _, c in utf8.codes(value) do
				truthy(c < 128, "Kit.Events." .. name .. " has a non-ASCII character")
			end
		end
	end
	local rows = EventsRules.schedule(2, false, V.Cadence, V.ScheduleCount, V)
	eq(rows[1].when, V.Tonight, "Kit's TONIGHT")
	eq(rows[1].night, string.format(V.NightNumber, V.Cadence), "Kit's night number")
	eq(rows[2].when, string.format(V.InNights, V.Cadence), "Kit's IN n NIGHTS")
	eq(EventsRules.schedule(V.Cadence - 2, false, V.Cadence, 1, V)[1].when, V.Tomorrow, "Kit's TOMORROW")
	eq(EventsRules.status(true, true, V).ends, V.EndsAutomatic, "Kit's ends at dawn")
	for _, venue in Kit.ShowCrowd.Venues do
		eq(venue.label, string.upper(venue.label), venue.id .. "'s label in capitals, the tab's row")
		eq(string.find(venue.label, "·", 1, true), nil, venue.id .. "'s label: no middle dot")
	end
	truthy(type(V.EndsLabel) == "string" and V.EndsLabel ~= "", "Kit's ENDS label")
	truthy(string.find(V.EndsAutomatic, V.EndsLabel, 1, true) == nil, "the ENDS value doesn't repeat its label")
	eq(EventsRules.clock(21.25, V), "21:15", "Kit's clock")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
