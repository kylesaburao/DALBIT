--!strict
-- Offline tests for the flashing-lights notice (brief 46 item 61): the pure rule studio/player/client/FlashNoticeRules.luau,
-- the hidden flags in studio/player/client/SettingsRules.luau on Kit's own values, the venues' entry signal
-- (DanceHudRules.venueAttributes, VenueHereRules.rows) and the words' one row on a phone. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/flash_notice.luau kit studio/npc/tests/kit.luau
-- (Kit's source and the stubs' host are its arguments, loaded by kit_arg.luau beside this file). It prints one line per
-- test and the totals; it exits with an error when a test fails.
local Kit = require("./kit_arg").load(...)
local DanceHudRules = require("../../club/client/DanceHudRules")
local FlashNoticeRules = require("../client/FlashNoticeRules")
local SettingsRules = require("../client/SettingsRules")
local TextWidth = require("./text_width")
local VenueHereRules = require("../../club/client/VenueHereRules")
local VenueNames = require("../../club/client/VenueNames")

local NOTICE = Kit.Settings.FlashNotice
local CLIENT = Kit.Settings.Client
local DISPLAY = Kit.Display
local VENUE = "eclipse" -- a venue's id in the rule's own tests: any id
local PHONES = { 667, 844 } -- landscape phones' widths (studio/player/tests/edge.luau's)

local passed, failed = 0, {}

local function test(name: string, fn: () -> ...any)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function truthy(v: any, what: string)
	if not v then
		error(what, 2)
	end
end

-- ---------------------------------------------------------------- the rule
test("shouldShow: once per venue, after the load, not with reduce motion", function()
	truthy(FlashNoticeRules.shouldShow(VENUE, {}, false, true), "a first entry shows")
	truthy(not FlashNoticeRules.shouldShow(VENUE, { [VENUE] = true }, false, true), "a seen venue doesn't")
	truthy(not FlashNoticeRules.shouldShow(VENUE, {}, true, true), "reduce motion skips it")
	truthy(not FlashNoticeRules.shouldShow(VENUE, {}, false, false), "not before the load")
	truthy(not FlashNoticeRules.shouldShow(nil, {}, false, true), "outside the venues")
end)

test("read: loaded only with reduce motion and every flag, seen from the flags and the session", function()
	local names = { seen = { a = "SeenA", b = "SeenB" }, prefix = "P_", reduce = "Reduce" }
	local attrs: { [string]: any } = {}
	local function get(name: string): any
		return attrs[name]
	end
	truthy(not FlashNoticeRules.read(names, get, {}).loaded, "nothing yet")
	attrs.Reduce = false
	attrs.P_SeenA = false
	truthy(not FlashNoticeRules.read(names, get, {}).loaded, "a flag still to come: no false repeat")
	attrs.P_SeenB = true
	local r = FlashNoticeRules.read(names, get, {})
	truthy(r.loaded and r.seen.b == true and r.seen.a == false, "the stored flags")
	truthy(FlashNoticeRules.read(names, get, { a = true }).seen.a == true, "the session's venue")
	attrs.Reduce = true
	truthy(FlashNoticeRules.read(names, get, {}).reduceMotion, "reduce motion read")
end)

test("skipped with reduce motion on, the venue stays unseen: a later entry with it off shows", function()
	local seen = {}
	truthy(not FlashNoticeRules.shouldShow(VENUE, seen, true, true), "skipped")
	truthy(FlashNoticeRules.shouldShow(VENUE, seen, false, true), "shown once it is off")
end)

-- ---------------------------------------------------------------- the store, on Kit's values
local RULES = SettingsRules.fromConfig(function(name: string): any
	return CLIENT[name]
end)

test("Kit: one flag per show venue; a venue's entry signal can name each one", function()
	local rows = VenueHereRules.rows(Kit.ShowVenues, VenueNames.Default, "Config")
	local inRows: { [string]: boolean } = {}
	for _, row in rows do
		inRows[row.id] = true
	end
	for id in Kit.ShowVenues do
		local flag = NOTICE.Seen[id]
		truthy(flag ~= nil and RULES.flags[flag], id .. " has its flag")
		truthy(inRows[id], id .. " has a row, so VenueHere can read " .. id)
		truthy(DanceHudRules.venueAttributes(Kit.ShowVenues, id)[Kit.ShowVenues[id].Names.InVenue], id .. " InVenue")
	end
end)

test("flags: no panel row, and SettingsChange takes a known one, only true", function()
	for _, flag in NOTICE.Seen do
		truthy(RULES.kinds[flag] == nil, flag .. " is no setting's kind")
		truthy(table.find(RULES.order, flag) == nil, flag .. " draws no row")
		truthy(RULES.defaults[flag] == false, flag .. " starts false")
		local ok, v = SettingsRules.check(RULES, flag, true)
		truthy(ok and v == true, flag .. " may be set")
		truthy(not SettingsRules.check(RULES, flag, false), flag .. " can't be unset")
		truthy(not SettingsRules.check(RULES, flag, 1), flag .. " takes only a boolean")
	end
	truthy(not SettingsRules.check(RULES, NOTICE.SeenPrefix .. "nowhere", true), "an unknown venue's flag is refused")
end)

test("flags: stored with the settings, and a store from before them reads unseen", function()
	local version = Kit.Settings.Version
	local values = table.clone(RULES.defaults)
	local _, flag = next(NOTICE.Seen)
	assert(flag ~= nil, "a flag")
	values[flag] = true
	local back = SettingsRules.decode(RULES, SettingsRules.encode(RULES, values, version), version)
	truthy(back[flag] == true, "round trip")
	local old = SettingsRules.decode(RULES, { v = version, music = 0.5 }, version)
	truthy(old[flag] == false and old.Music == 0.5, "a store without the flag")
end)

-- ---------------------------------------------------------------- the words
test("the words: a Kit value longer on screen than a toast, no middle dot, naming the setting's label", function()
	truthy(NOTICE.Seconds > Kit.Profile.Client.ToastSeconds, "longer than a points toast")
	truthy(string.find(NOTICE.Words, "\u{00B7}", 1, true) == nil, "no middle dot")
	truthy(
		string.find(NOTICE.Words, SettingsRules.labelOf(RULES, "ReduceMotion"), 1, true) ~= nil,
		"the switch's label"
	)
end)

test("the pill: one row on a landscape phone, the width estimated in capitals as an upper bound", function()
	local w = TextWidth.width(NOTICE.Words, DISPLAY.ChipTextSize)
		+ 2 * DISPLAY.PillLargePaddingX
		+ 2 * DISPLAY.RingWidth
	local s = DISPLAY.MinScale -- a phone's height is under ReferenceHeight * MinScale
	for _, screen in PHONES do
		local room = screen - 2 * DISPLAY.ScreenMargin * s
		truthy(w * s <= room, string.format("%.0f px on a %d px phone, %.0f of room", w * s, screen, room))
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(table.concat(failed, "; "))
end
