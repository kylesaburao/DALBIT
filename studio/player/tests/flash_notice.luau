--!strict
-- Offline tests for the flashing-lights notice (brief 46 item 61): the pure rule studio/player/client/FlashNoticeRules.luau
-- (whether it shows, when a sent one counts as seen),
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
local FORMS = { full = NOTICE.Words, tight = NOTICE.TightWords }
-- TextWidth estimates in capitals; these words' lower case runs wider than that in the HUD face, by about 2%, the font
-- file's advances say. The allowance keeps the tests' widths at or over what TextService measures on a client.
local CASE_ALLOWANCE = 1.03
local ONE_PX = 1 -- a room just under a pill's measured width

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

-- ---------------------------------------------------------------- when it counts as seen
local NAMES = { seen = { [VENUE] = "Seen" }, prefix = "P_", reduce = "Reduce" }
local FLAG = NAMES.prefix .. NAMES.seen[VENUE]
local TOAST_VALUES = { ToastSeconds = Kit.Profile.Client.ToastSeconds, ToastFade = Kit.MoonPanel.ToastFade }
local MINIMUM = TOAST_VALUES.ToastSeconds -- the sighting MoonToast makes, on its V.ToastSeconds
local STEP = 0.25 -- the fake clock's tick, standing in for MoonToast's delay and placings
local TO_THE_END = math.huge -- a hidden spell's end that outlasts the show

export type Client = {
	marks: number,
	queue: MoonRules.Queue,
	due: () -> boolean,
	send: () -> MoonRules.Toast,
	settle: (counted: boolean) -> (),
	run: (t: MoonRules.Toast, hidden: { number }?) -> (),
	rejoin: () -> (),
}

-- a client's notice as FlashNotice and MoonToast wire the rule, on a fake clock: send puts it in the real toast queue, run
-- plays its show with the panel hiding it over hidden { from, to } (seconds into the show), rejoin is a new session on the
-- same store, and marks counts what the settings' remote would have been sent
local function client(): Client
	local attrs: { [string]: any } = { [NAMES.reduce] = false, [FLAG] = false }
	local session: { [string]: boolean } = {}
	local c = { marks = 0, queue = MoonRules.queue() } :: Client

	function c.due(): boolean
		local r = FlashNoticeRules.read(NAMES, function(name: string): any
			return attrs[name]
		end, session)
		return FlashNoticeRules.shouldShow(VENUE, r.seen, r.reduceMotion, r.loaded)
	end

	function c.send(): MoonRules.Toast
		FlashNoticeRules.sent(session, VENUE)
		return MoonRules.push(c.queue, NOTICE.Words, 0, 0, TOAST_VALUES, NOTICE.Seconds)
	end

	function c.settle(counted: boolean)
		if FlashNoticeRules.settle(session, VENUE, counted) then
			c.marks += 1
			attrs[FLAG] = true
		end
	end

	function c.run(t: MoonRules.Toast, hidden: { number }?)
		local sighting = FlashNoticeRules.sighting(MINIMUM)
		local now = t.start
		while now <= t.hide do
			local inShow = now - t.start
			local visible = hidden == nil or inShow < hidden[1] or inShow >= hidden[2]
			local left = sighting.note(visible, now)
			if left ~= nil and left <= 0 then
				c.settle(true)
				return
			end
			now += STEP
		end
		c.settle(false)
	end

	function c.rejoin()
		session = {}
	end

	return c
end

test("sighting: spells in view add up, hidden time doesn't, and counted stays counted", function()
	local s = FlashNoticeRules.sighting(3)
	truthy(s.note(true, 10) == 3, "in view: all of it left")
	truthy(s.note(false, 11) == nil, "hidden, short of it: nothing to wait for")
	truthy(s.note(false, 50) == nil, "still hidden: no time added")
	truthy(s.note(true, 60) == 2, "in view again: what the first spell left")
	truthy(s.note(true, 61.5) == 0.5, "the same spell going on")
	local left = s.note(true, 62)
	assert(left ~= nil and left <= 0, "counted")
	local after = s.note(false, 63)
	assert(after ~= nil and after <= 0, "hidden after: still counted")
end)

test("the minimum: a toast's own time, shorter than the notice's show", function()
	truthy(MINIMUM < NOTICE.Seconds, "a full show always reaches it")
end)

test("queued then shown: unseen and unmarked in the queue, marked as its show counts", function()
	local c = client()
	local before = MoonRules.push(c.queue, Kit.Profile.RefusedToast, 0, 0, TOAST_VALUES)
	truthy(c.due(), "due")
	local t = c.send()
	truthy(t.start >= before.gone, "behind the toast before it")
	truthy(c.marks == 0, "queued: nothing marked")
	truthy(not c.due(), "queued: no second one")
	c.run(t)
	truthy(c.marks == 1, "marked once")
end)

test("queued and never shown: nothing marked, and the next session shows it", function()
	local c = client()
	c.send()
	truthy(c.marks == 0, "never displayed: unmarked")
	c.rejoin()
	truthy(c.due(), "the store never heard")
end)

test("a queued notice dropped: due again, unmarked", function()
	local c = client()
	c.send()
	c.settle(false)
	truthy(c.marks == 0, "unmarked")
	truthy(c.due(), "due again")
end)

test("hidden by the panel before it counted: unseen, then shown again and marked", function()
	local c = client()
	c.run(c.send(), { MINIMUM / 2, TO_THE_END })
	truthy(c.marks == 0, "unmarked")
	truthy(c.due(), "due at the next ask")
	c.run(c.send())
	truthy(c.marks == 1, "the second show counts")
	truthy(not c.due(), "and that is the last")
end)

test("hidden while on screen: no second notice; back in view it counts on the same show", function()
	local c = client()
	local t = c.send()
	truthy(not c.due(), "the panel closing asks: this one's still out")
	c.run(t, { MINIMUM / 2, MINIMUM })
	truthy(c.marks == 1, "enough time in view over its two spells")
	truthy(not c.due(), "never again")
end)

test("hidden after it counted: seen", function()
	local c = client()
	c.run(c.send(), { MINIMUM + STEP, TO_THE_END })
	truthy(c.marks == 1, "marked")
	truthy(not c.due(), "never again")
end)

test("fully shown: seen and never again, this session or the next", function()
	local c = client()
	c.run(c.send())
	truthy(c.marks == 1, "marked once")
	truthy(not c.due(), "no repeat this session")
	c.rejoin()
	truthy(not c.due(), "no repeat next session")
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
	truthy(#NOTICE.TightWords < #NOTICE.Words, "the tight form shorter")
	for _, words: string in { FORMS.full, FORMS.tight } do
		truthy(string.find(words, "\u{00B7}", 1, true) == nil, "no middle dot")
		truthy(string.find(words, SettingsRules.labelOf(RULES, "ReduceMotion"), 1, true) ~= nil, "the switch's label")
	end
end)

-- ---------------------------------------------------------------- the form for the row
-- the pill's width at text size textSize and its room on a screen, the panel's left edge from the same sums
-- MoonPanel.layout and .left do
local function rowAt(
	textSize: number,
	words: string,
	screenW: number,
	screenH: number,
	open: boolean
): (number, number, number)
	local s = SettingsRules.scale(screenH, DISPLAY)
	local shown = {}
	for _, name in string.split(DISPLAY.EdgeButtons, ",") do
		shown[name] = true
	end
	-- eight discs at most: the DJ LINE disc is never up beside the DECKS disc (MixLineDisc.shown); this is the set with
	-- DECKS (with DJ LINE instead, 568 x 320 has no room for either form: an open point of brief 61 item 159)
	shown[Kit.DjLine.EdgeName] = false
	local slot = EdgeSlot.place(DISPLAY.EdgeButtons, Kit.MoonPanel.EdgeSelf, shown, screenH, s, DISPLAY)
	assert(slot ~= nil, "the MOON disc has its slot")
	local right = SettingsRules.panel(screenW - slot.inset, screenH / 2 - slot.rise, slot.size, 0, screenH, s, DISPLAY)
	local left: number? = if open then right - Kit.MoonPanel.PanelWidth * s else nil
	local textW = TextWidth.width(words, textSize) * CASE_ALLOWANCE
	local pillW = MoonRules.toastWidth(textW, DISPLAY.PillLargePaddingX, DISPLAY.RingWidth, s)
	return pillW, MoonRules.toastRoom(screenW, left, s, DISPLAY), s
end

local function row(words: string, screenW: number, screenH: number, open: boolean): (number, number, number)
	return rowAt(DISPLAY.ChipTextSize, words, screenW, screenH, open)
end

local function pickOn(screenW: number, screenH: number, open: boolean): (string?, boolean)
	local fullW, room = row(NOTICE.Words, screenW, screenH, open)
	local tightW = row(NOTICE.TightWords, screenW, screenH, open)
	local tightSmallW = rowAt(DISPLAY.LabelTextSize, NOTICE.TightWords, screenW, screenH, open)
	return FlashNoticeRules.pick(FORMS, fullW, tightW, tightSmallW, room, open)
end

test(
	"pick: full, then tight, held only while a panel is open and neither fits, on the words' measured widths",
	function()
		local fullW = row(NOTICE.Words, 844, 390, false)
		local tightW = row(NOTICE.TightWords, 844, 390, false)
		local smallW = rowAt(DISPLAY.LabelTextSize, NOTICE.TightWords, 844, 390, false)
		local _, covered = row(NOTICE.Words, 390, 844, true)
		truthy(tightW < fullW, "the tight pill narrower than the full one")
		truthy(covered < 0, "a portrait panel leaves no room")
		truthy(FlashNoticeRules.pick(FORMS, fullW, tightW, smallW, fullW, false) == FORMS.full, "full fits exactly")
		truthy(
			FlashNoticeRules.pick(FORMS, fullW, tightW, smallW, fullW - ONE_PX, true) == FORMS.tight,
			"the strip takes the tight form"
		)
		truthy(
			FlashNoticeRules.pick(FORMS, fullW, tightW, smallW, fullW - ONE_PX, false) == FORMS.tight,
			"a narrow screen too"
		)
		truthy(
			FlashNoticeRules.pick(FORMS, fullW, tightW, smallW, tightW, true) == FORMS.tight,
			"tight fits exactly: not held"
		)
		truthy(
			FlashNoticeRules.pick(FORMS, fullW, tightW, smallW, smallW - ONE_PX, true) == nil,
			"none beside a panel: held"
		)
		truthy(
			FlashNoticeRules.pick(FORMS, fullW, tightW, smallW, covered, true) == nil,
			"a panel covering the screen: held"
		)
		truthy(
			FlashNoticeRules.pick(FORMS, fullW, tightW, smallW, smallW - ONE_PX, false) == FORMS.tight,
			"no panel to wait for: tight"
		)
	end
)

-- catches the smaller size taken while the Chip size fits (needlessly small words), not taken when only it fits (the
-- notice spilling or held), not taken on a spill (wider past the margins than it need be), or kept on a hold
test("pick: the smaller size only where the tight words don't fit at the Chip size, and none on a hold", function()
	local fullW = row(NOTICE.Words, 844, 390, false)
	local tightW = row(NOTICE.TightWords, 844, 390, false)
	local smallW = rowAt(DISPLAY.LabelTextSize, NOTICE.TightWords, 844, 390, false)
	truthy(smallW < tightW, "the Label size narrower than the Chip size")
	local cases = {
		{ room = fullW, open = false, words = FORMS.full, small = false, what = "full fits" },
		{ room = tightW, open = false, words = FORMS.tight, small = false, what = "tight fits at Chip" },
		{ room = tightW, open = true, words = FORMS.tight, small = false, what = "tight fits at Chip, panel open" },
		{ room = tightW - ONE_PX, open = false, words = FORMS.tight, small = true, what = "only Label fits" },
		{ room = smallW, open = true, words = FORMS.tight, small = true, what = "only Label fits, panel open" },
		{
			room = smallW - ONE_PX,
			open = false,
			words = FORMS.tight,
			small = true,
			what = "none fits: spills at Label",
		},
		{ room = smallW - ONE_PX, open = true, words = nil :: string?, small = false, what = "none fits: held" },
	}
	for _, case in cases do
		local words, small = FlashNoticeRules.pick(FORMS, fullW, tightW, smallW, case.room, case.open)
		truthy(words == case.words, case.what .. ": words")
		truthy(small == case.small, case.what .. ": size")
	end
end)

test("landscape phones, panel closed: the full words on one row", function()
	truthy(pickOn(667, 375, false) == NOTICE.Words, "667 wide")
	truthy(pickOn(844, 390, false) == NOTICE.Words, "844 wide")
end)

test("landscape phones, MOON panel open: the strip left of it picks", function()
	truthy(pickOn(667, 375, true) == NOTICE.Words, "667 wide: the full words in its strip")
	truthy(pickOn(844, 390, true) == NOTICE.Words, "844 wide: the full words still fit")
	truthy(pickOn(568, 320, true) == NOTICE.TightWords, "568 wide: the tight words in its strip")
	truthy(pickOn(568, 320, false) == NOTICE.Words, "568 wide, closed: the full words")
end)

test(
	"portrait phones, panel closed: one row inside the margins, the full words at 375 wide, the tight at 390 by 844",
	function()
		truthy(pickOn(375, 667, false) == NOTICE.Words, "375 wide")
		local tightAt390, smallAt390 = pickOn(390, 844, false)
		truthy(tightAt390 == NOTICE.TightWords, "390 wide")
		truthy(not smallAt390, "390 wide: still the Chip size")
		for _, screen in { { 375, 667 }, { 390, 844 } } do
			local words = assert(pickOn(screen[1], screen[2], false), "a form")
			local w, room, s = row(words, screen[1], screen[2], false)
			print(
				string.format("      %dx%d s %.3f: %s %.1f px on %.1f of room", screen[1], screen[2], s, words, w, room)
			)
			truthy(w <= room, string.format("%.0f px on %.0f of room", w, room))
			local tightW = row(NOTICE.TightWords, screen[1], screen[2], false)
			print(string.format("      %dx%d: the tight words %.1f px", screen[1], screen[2], tightW))
		end
	end
)

-- the narrowest screen of height screenH the tight words fit at the Label size; the HUD scale follows the height alone,
-- so the pill's width holds at any width of this screen
local function narrowestAt(screenH: number): number
	local w, _, s = rowAt(DISPLAY.LabelTextSize, NOTICE.TightWords, screenH, screenH, false)
	return math.ceil(w + 2 * DISPLAY.ScreenMargin * s)
end

-- catches the notice spilling past the margins on a folding phone's cover screen, where the Chip size doesn't fit
test("344 by 882, panel closed: the tight words at the Label size, inside the margins", function()
	local words, small = pickOn(344, 882, false)
	truthy(words == NOTICE.TightWords, "the tight words")
	truthy(small, "at the Label size")
	local chipW = row(NOTICE.TightWords, 344, 882, false)
	local w, room, s = rowAt(DISPLAY.LabelTextSize, NOTICE.TightWords, 344, 882, false)
	print(
		string.format(
			"      344x882 s %.3f: the tight words %.1f px at Chip, %.1f px at Label on %.1f of room, text %.1f px on screen",
			s,
			chipW,
			w,
			room,
			DISPLAY.LabelTextSize * s
		)
	)
	truthy(chipW > room, "the Chip size doesn't fit here")
	truthy(w <= room, string.format("%.1f px on %.1f of room", w, room))
	print(string.format("      height 882: the Label size fits down to %d wide", narrowestAt(882)))
end)

-- catches a screen too narrow for every form drawing the Chip size, which spills further, or holding the notice with no
-- panel to release it; and the boundary drifting from the room's own sum, which would leave this case fitting
test(
	"narrower than the Label size's fit, panel closed: the tight words still at the Label size, past the room",
	function()
		local narrowest = narrowestAt(882)
		local fitW, fitRoom = rowAt(DISPLAY.LabelTextSize, NOTICE.TightWords, narrowest, 882, false)
		truthy(fitW <= fitRoom, "the narrowest width fits")
		local narrower = narrowest - ONE_PX
		local words, small = pickOn(narrower, 882, false)
		truthy(words == NOTICE.TightWords, "the tight words")
		truthy(small, "at the Label size")
		local w, room = rowAt(DISPLAY.LabelTextSize, NOTICE.TightWords, narrower, 882, false)
		truthy(w > room, string.format("spills: %.1f px on %.1f of room", w, room))
		print(string.format("      %dx882: the tight words %.1f px at Label on %.1f of room", narrower, w, room))
	end
)

test("portrait phones, MOON panel open: it covers the screen, the notice held", function()
	truthy(pickOn(375, 667, true) == nil, "375 wide")
	truthy(pickOn(390, 844, true) == nil, "390 wide")
end)

test("a picked form's pill stands clear of the open panel, as toastX places it", function()
	for _, screen in { { 568, 320 }, { 667, 375 }, { 844, 390 } } do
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
