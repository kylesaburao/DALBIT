--!strict
-- Offline tests for the flashing-lights notice (brief 46 item 61): the pure rule studio/player/client/FlashNoticeRules.luau,
-- the hidden flags in studio/player/client/SettingsRules.luau on Kit's own values, the venues' entry signal
-- (DanceHudRules.venueAttributes, VenueHereRules.rows) and the words' one row on a phone. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/flash_notice.luau kit studio/npc/tests/kit.luau
-- (Kit's source and the stubs' host are its arguments, loaded by kit_arg.luau beside this file). It prints one line per
-- test and the totals; it exits with an error when a test fails.
local Kit = require("./kit_arg").load(...)
local DanceHudRules = require("../../club/client/DanceHudRules")
local EdgeSlot = require("../client/EdgeSlot")
local FlashNoticeRules = require("../client/FlashNoticeRules")
local MoonRules = require("../client/MoonRules")
local SettingsRules = require("../client/SettingsRules")
local TextWidth = require("./text_width")
local VenueHereRules = require("../../club/client/VenueHereRules")
local VenueNames = require("../../club/client/VenueNames")

local NOTICE = Kit.Settings.FlashNotice
local CLIENT = Kit.Settings.Client
local DISPLAY = Kit.Display
local VENUE = "eclipse" -- a venue's id in the rule's own tests: any id
local FORMS = { full = NOTICE.Words, short = NOTICE.ShortWords }
-- TextWidth estimates in capitals; these words' lower case runs wider than that in the HUD face, by about 2%, the font
-- file's advances say. The allowance keeps the tests' widths at or over what TextService measures on a client.
local CASE_ALLOWANCE = 1.03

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
test("the words: Kit values longer on screen than a toast, no middle dot, each naming the setting's label", function()
	truthy(NOTICE.Seconds > Kit.Profile.Client.ToastSeconds, "longer than a points toast")
	truthy(#NOTICE.ShortWords < #NOTICE.Words, "the short form shorter")
	for _, words: string in { FORMS.full, FORMS.short } do
		truthy(string.find(words, "\u{00B7}", 1, true) == nil, "no middle dot")
		truthy(string.find(words, SettingsRules.labelOf(RULES, "ReduceMotion"), 1, true) ~= nil, "the switch's label")
	end
end)

-- ---------------------------------------------------------------- the form for the row
test("pick: full unless it exceeds the room, then short, then held only while a panel is open", function()
	local f = { full = "F", short = "S" }
	truthy(FlashNoticeRules.pick(f, 100, 50, 100, false) == "F", "full fits exactly")
	truthy(FlashNoticeRules.pick(f, 101, 50, 100, true) == "S", "the panel's strip takes the short form")
	truthy(FlashNoticeRules.pick(f, 101, 101, 100, true) == nil, "neither beside a panel: held")
	truthy(FlashNoticeRules.pick(f, 101, 101, -5, true) == nil, "a panel covering the screen: held")
	truthy(FlashNoticeRules.pick(f, 101, 101, 100, false) == "S", "no panel to wait for: the short form")
end)

-- the pill's width and its room on a screen, the panel's left edge from the same sums MoonPanel.layout and .left do
local function row(words: string, screenW: number, screenH: number, open: boolean): (number, number, number)
	local s = SettingsRules.scale(screenH, DISPLAY)
	local shown = {}
	for _, name in string.split(DISPLAY.EdgeButtons, ",") do
		shown[name] = true
	end
	local slot = EdgeSlot.place(DISPLAY.EdgeButtons, Kit.MoonPanel.EdgeSelf, shown, screenH, s, DISPLAY)
	assert(slot ~= nil, "the MOON disc has its slot")
	local right = SettingsRules.panel(screenW - slot.inset, screenH / 2 - slot.rise, slot.size, 0, screenH, s, DISPLAY)
	local left: number? = if open then right - Kit.MoonPanel.PanelWidth * s else nil
	local textW = TextWidth.width(words, DISPLAY.ChipTextSize) * CASE_ALLOWANCE
	local pillW = MoonRules.toastWidth(textW, DISPLAY.PillLargePaddingX, DISPLAY.RingWidth, s)
	return pillW, MoonRules.toastRoom(screenW, left, s, DISPLAY), s
end

local function pickOn(screenW: number, screenH: number, open: boolean): string?
	local fullW, room = row(NOTICE.Words, screenW, screenH, open)
	local shortW = row(NOTICE.ShortWords, screenW, screenH, open)
	return FlashNoticeRules.pick(FORMS, fullW, shortW, room, open)
end

test("landscape phones, panel closed: the full words on one row", function()
	truthy(pickOn(667, 375, false) == NOTICE.Words, "667 wide")
	truthy(pickOn(844, 390, false) == NOTICE.Words, "844 wide")
end)

test("landscape phones, MOON panel open: the strip left of it picks", function()
	truthy(pickOn(667, 375, true) == NOTICE.ShortWords, "667 wide: the short words in its strip")
	truthy(pickOn(844, 390, true) == NOTICE.Words, "844 wide: the full words still fit")
	truthy(pickOn(568, 320, true) == nil, "568 wide: neither fits its strip, held")
	truthy(pickOn(568, 320, false) == NOTICE.Words, "568 wide, closed: the full words")
end)

test("portrait phones, panel closed: the short words, one row at 375 wide, past the margins at 390 by 844", function()
	truthy(pickOn(375, 667, false) == NOTICE.ShortWords, "375 wide")
	local shortW, room = row(NOTICE.ShortWords, 375, 667, false)
	truthy(shortW <= room, string.format("%.0f px on %.0f of room", shortW, room))
	-- a tall screen's HUD scale outgrows its width: the picked form with nothing to wait for, and the warning
	truthy(pickOn(390, 844, false) == NOTICE.ShortWords, "390 wide")
	local tallW, tallRoom = row(NOTICE.ShortWords, 390, 844, false)
	truthy(tallW > tallRoom, string.format("%.0f px on %.0f of room: drop this case once it fits", tallW, tallRoom))
end)

test("portrait phones, MOON panel open: it covers the screen, the notice held", function()
	truthy(pickOn(375, 667, true) == nil, "375 wide")
	truthy(pickOn(390, 844, true) == nil, "390 wide")
end)

test("a picked form's pill stands clear of the open panel, as toastX places it", function()
	for _, screen in { { 667, 375 }, { 844, 390 } } do
		local words = pickOn(screen[1], screen[2], true)
		assert(words ~= nil, "a form fits")
		local w, room, s = row(words, screen[1], screen[2], true)
		local left = room + (DISPLAY.ButtonGap + DISPLAY.ScreenMargin) * s
		local x = MoonRules.toastX(screen[1], w, left, s, DISPLAY)
		truthy(x + w / 2 <= left - DISPLAY.ButtonGap * s, "right of it the gap to the panel")
		truthy(x - w / 2 >= DISPLAY.ScreenMargin * s, "left of it the margin")
	end
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(table.concat(failed, "; "))
end
