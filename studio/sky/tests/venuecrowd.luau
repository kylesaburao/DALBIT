--!strict
-- Offline tests for the show venues' crowd rows (brief 42 answers 37, 49 and 50): the pure rules
-- (studio/sky/client/VenueCrowdRules.luau: which event a venue follows, the level each setting resolves to, the
-- attributes' names, a request's value, the house's party lists), the STAFF panel's row
-- (studio/sky/client/VenueCrowdRow.luau: the tab lit and the heading's state, the EVENT action) and the server's
-- reading of a venue request (studio/sky/StaffRules.luau's venue, and each venue's own pace through StaffRules.press).
-- The names, venues and lists are the tests' own, in Kit.ShowCrowd's shape; Kit's own values are checked in
-- studio/sky/tests/staff.luau. Run from the repo root:
--     luau studio/sky/tests/venuecrowd.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local VenueCrowdRules = require("../client/VenueCrowdRules")
local VenueCrowdRow = require("../client/VenueCrowdRow")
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

local function eq(actual: unknown, expected: unknown, what: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

-- the tests' own names, in Kit.ShowCrowd's shape
local Setting = { Auto = "Auto", Off = "Off", Low = "Low", Night = "Night", Full = "Full" }
local Level = { Off = "Off", Low = "Low", Night = "Night", Full = "Full" }
local HOUSE: VenueCrowdRules.Venue = { id = "club", zone = "Club", label = "CLUB", ownEvent = false }
local OWN: VenueCrowdRules.Venue = { id = "arena", zone = "Arena", label = "ARENA", ownEvent = true }
local C: VenueCrowdRules.Rules = {
	folder = "Show",
	name = "Crowds",
	order = { Setting.Auto, Setting.Off, Setting.Low, Setting.Night, Setting.Full },
	default = Setting.Auto,
	autoFormat = "%s (%s)",
	Venues = { HOUSE, OWN },
	settingPrefix = "S_",
	levelPrefix = "L_",
	eventPrefix = "E_",
	Setting = Setting,
	Holds = {
		[Setting.Off] = Level.Off,
		[Setting.Low] = Level.Low,
		[Setting.Night] = Level.Night,
		[Setting.Full] = Level.Full,
	},
	Clock = { day = Level.Low, night = Level.Night, event = Level.Full },
}

local function sky(nightDark: boolean, houseEvent: boolean, ownEvent: boolean?): VenueCrowdRules.Sky
	return { nightDark = nightDark, houseEvent = houseEvent, ownEvent = ownEvent }
end

test("eventOn: a venue with its own event follows only it; any other the house's", function()
	eq(VenueCrowdRules.eventOn(HOUSE, nil, true), true, "the house's event on")
	eq(VenueCrowdRules.eventOn(HOUSE, nil, false), false, "the house's event off")
	eq(VenueCrowdRules.eventOn(HOUSE, true, false), false, "a house venue ignores an own flag")
	eq(VenueCrowdRules.eventOn(OWN, true, false), true, "its own event on")
	eq(VenueCrowdRules.eventOn(OWN, false, true), false, "the house's event never reaches it")
	eq(VenueCrowdRules.eventOn(OWN, nil, true), false, "no own event known: off")
end)

test("resolve: AUTO follows the clock (day, night, event); the others hold", function()
	for _, case in
		{
			{ sky(false, false, nil), Level.Low, "day" },
			{ sky(true, false, nil), Level.Night, "night" },
			{ sky(false, true, nil), Level.Full, "the house's event by day" },
			{ sky(true, true, nil), Level.Full, "the house's event at night" },
		}
	do
		eq(VenueCrowdRules.resolve(C, HOUSE, Setting.Auto, case[1]), case[2], "AUTO, house venue, " .. case[3])
	end
	for _, case in
		{
			{ sky(false, false, false), Level.Low, "day" },
			{ sky(true, false, false), Level.Night, "night" },
			{ sky(true, true, false), Level.Night, "the house's event at night: its own clock" },
			{ sky(false, true, false), Level.Low, "the house's event by day: its own clock" },
			{ sky(false, false, true), Level.Full, "its own event by day" },
			{ sky(true, false, true), Level.Full, "its own event at night" },
		}
	do
		eq(VenueCrowdRules.resolve(C, OWN, Setting.Auto, case[1]), case[2], "AUTO, own-event venue, " .. case[3])
	end
	for _, venue in { HOUSE, OWN } do
		for _, s in { sky(false, false, false), sky(true, true, true) } do
			eq(VenueCrowdRules.resolve(C, venue, Setting.Off, s), Level.Off, "OFF holds")
			eq(VenueCrowdRules.resolve(C, venue, Setting.Low, s), Level.Low, "LOW holds")
			eq(VenueCrowdRules.resolve(C, venue, Setting.Night, s), Level.Night, "NIGHT holds")
			eq(VenueCrowdRules.resolve(C, venue, Setting.Full, s), Level.Full, "FULL holds")
		end
	end
	eq(VenueCrowdRules.resolve(C, HOUSE, "Busy", sky(false, false)), nil, "an unknown setting resolves to nothing")
end)

test("the setting check, the attributes' names and a request's value", function()
	eq(VenueCrowdRules.setting(C, Setting.Night), Setting.Night, "a setting")
	eq(VenueCrowdRules.setting(C, "night"), nil, "the wrong case")
	eq(VenueCrowdRules.setting(C, 3), nil, "not a string")
	eq(VenueCrowdRules.settingAttribute(C, OWN.id), "S_arena", "Setting_<id>")
	eq(VenueCrowdRules.levelAttribute(C, OWN.id), "L_arena", "Level_<id>")
	eq(VenueCrowdRules.eventAttribute(C, OWN.id), "E_arena", "Event_<id>")
	eq(VenueCrowdRules.value(OWN.id, Setting.Full), "arena" .. VenueCrowdRules.SEPARATOR .. "Full", "the value")
end)

test("houseParty: the house's party lists without an own-event venue's zone", function()
	local party = { Club = { "a" }, Arena = { "b" }, Hall = { "c" } }
	local house = VenueCrowdRules.houseParty(party, C.Venues)
	eq(house.Club, party.Club, "a house venue's zone stays")
	eq(house.Hall, party.Hall, "a zone of no venue stays")
	eq(house.Arena, nil, "the own-event venue's zone is left out")
	eq(party.Arena ~= nil, true, "the source is left as it is")
end)

test("the row: the setting's tab lit, AUTO with its level, nothing before the state is known", function()
	local F = C.autoFormat
	local auto = VenueCrowdRow.state(C.order, Setting.Auto, Level.Night, Setting.Auto, F)
	eq(auto.lit, Setting.Auto, "AUTO lit")
	eq(auto.text, "Auto (Night)", "AUTO (NIGHT) in the heading (the panel shows it in capitals)")
	local held = VenueCrowdRow.state(C.order, Setting.Full, Level.Full, Setting.Auto, F)
	eq(held.lit, Setting.Full, "FULL lit")
	eq(held.text, Setting.Full, "FULL in the heading, alone")
	local early = VenueCrowdRow.state(C.order, Setting.Auto, nil, Setting.Auto, F)
	eq(early.text, Setting.Auto, "AUTO before its level is known")
	local none = VenueCrowdRow.state(C.order, nil, nil, Setting.Auto, F)
	eq(none.lit, nil, "nothing lit before the setting is known")
	eq(none.text, "", "no state")
	eq(VenueCrowdRow.state(C.order, "Busy", Level.Low, Setting.Auto, F).lit, nil, "an unknown setting lights none")
	for _, text in { auto.text, held.text } do
		eq(string.find(text, "\u{B7}", 1, true), nil, "no middle dot")
	end
end)

test("the EVENT action: lit while the venue's own event is on, asking for the other word", function()
	local on = VenueCrowdRow.event(true, "On", "Off")
	eq(on.lit, true, "lit while on")
	eq(on.word, "Off", "a press ends it")
	local off = VenueCrowdRow.event(false, "On", "Off")
	eq(off.lit, false, "at rest while off")
	eq(off.word, "On", "a press starts it")
end)

test("a venue request: a known id and a known word, two words exactly; else nothing", function()
	local ids, sep = { HOUSE.id, OWN.id }, VenueCrowdRules.SEPARATOR
	local id, word = StaffRules.venue(VenueCrowdRules.value(OWN.id, Setting.Night), ids, C.order, sep)
	eq(id, OWN.id, "the id")
	eq(word, Setting.Night, "the setting")
	for what, value in
		{
			["a bad id"] = "nowhere Night",
			["a bad setting"] = "arena Busy",
			["the wrong case"] = "arena night",
			["a third word"] = "arena Night Night",
			["the id alone"] = "arena",
			["empty"] = "",
		} :: { [string]: unknown }
	do
		eq(StaffRules.venue(value, ids, C.order, sep), nil, what)
	end
	eq(StaffRules.venue(7, ids, C.order, sep), nil, "not a string")
	-- the own event's request takes only the venues with their own event
	eq(StaffRules.venue("club On", { OWN.id }, { "On", "Off" }, sep), nil, "a house venue has no own event")
	eq(StaffRules.venue("arena On", { OWN.id }, { "On", "Off" }, sep), OWN.id, "the own-event venue")
end)

test("each venue paces on its own: a press on one never waits for the other's gap", function()
	local GAP = 1
	local controls: { [string]: StaffRules.Control } = {}
	local function press(value: string, now: number): (string?, number?)
		local id = StaffRules.venue(value, { HOUSE.id, OWN.id }, C.order, VenueCrowdRules.SEPARATOR)
		local key = id :: string -- the target's control: the venue's id
		local applyNow, wait, control = StaffRules.press(controls[key], now, GAP, value)
		controls[key] = control
		return applyNow, wait
	end
	eq(press("club Low", 0), "club Low", "the first press on one venue applies")
	eq(press("arena Full", 0), "arena Full", "the other venue's at once applies too")
	local now, wait = press("club Off", 0.5)
	eq(now, nil, "a repeat on the first venue within its gap waits")
	eq(wait, 0.5, "until its gap ends")
	eq(press("arena Off", 1), "arena Off", "the other venue's gap ended on its own")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
