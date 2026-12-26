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
local Metrics = require("../client/HudFontMetrics")
local Layout = require("../client/HudLayout")
local Rail = require("../client/HudRailLayout")
local Regions = require("../client/HudRegions")
local Status = require("../client/MoonStatus")
local Sheet = require("../client/MoonSheet")
local Scale = require("../../services/ReplicatedStorage/DalbitShared/HudLayout")
local VenueHereRules = require("../../club/client/VenueHereRules")
local VenueNames = require("../../club/client/VenueNames")

local NOTICE = Kit.Settings.FlashNotice
local CLIENT = Kit.Settings.Client
local DISPLAY = Kit.Display
local VENUE = "eclipse" -- a venue's id in the rule's own tests: any id
local FORMS = { full = NOTICE.Words, tight = NOTICE.TightWords }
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
	local rows = VenueHereRules.rows(Kit.ShowVenues, VenueNames.Default, "Config", "building", "site")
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

-- Production screen tiers, pill bounds and final region solve.
local style = {
	Title = DISPLAY.ScreenCompactTitle,
	Feature = DISPLAY.ScreenCompactFeature,
	Name = DISPLAY.ScreenCompactName,
	Figure = DISPLAY.ScreenCompactFigure,
	Action = DISPLAY.ScreenCompactAction,
	Support = DISPLAY.ScreenCompactSupport,
	Meta = DISPLAY.ScreenCompactMeta,
}
local function phone(w: number, h: number): Regions.Screen & Layout.PanelScreen
	return {
		w = w,
		h = h,
		touch = true,
		phone = EdgeSlot.phone(w, h, DISPLAY.PhoneShortSide),
		scale = Scale.scale(h, DISPLAY),
		safe = { left = 0, right = 0, top = 36, bottom = 0 },
		movement = {} :: { [string]: Regions.Rect },
	}
end
local function selectRow(
	screen: Regions.Screen & Layout.PanelScreen,
	claims: { [string]: Regions.Claim },
	measured: { [number]: Regions.Size }
)
	local function solve(claim: Regions.Claim): boolean
		claims.Toast = claim
		return Rail.solve(screen, claims, DISPLAY, {}, nil).Toast ~= nil
	end
	local index, words, small = FlashNoticeRules.pick(FORMS, style, DISPLAY, 50, measured, solve)
	local boxes = Rail.solve(screen, claims, DISPLAY, {}, nil)
	assert((index ~= nil) == (boxes.Toast ~= nil), "selection agrees with final box")
	if index then
		local spec = assert(Status.flash(words, small), "selected row has a spec")
		assert(spec.words[1].kind == (if small then "Meta" else "Heading"), "actual pill tier")
		assert(words == (if index == 1 then FORMS.full else FORMS.tight), "warning words unchanged")
		assert(Regions.inside(boxes.Toast, Regions.area(screen, DISPLAY)), "inside safe area")
	end
	return index, boxes
end

test("375 and 390 portrait reject the mixed-case false fit and place the uppercase tight row", function()
	for _, w in { 375, 390 } do
		local screen = phone(w, 812)
		screen.safe.top = 0
		local function fits(word: string)
			local claim = FlashNoticeRules.claim(
				{ w = Metrics.width(word, style.Name) + 2 * DISPLAY.SectionGap, h = DISPLAY.PillToastHeight },
				50
			)
			return Rail.solve(screen, { Toast = claim }, DISPLAY, {}, nil).Toast ~= nil
		end
		assert(fits(FORMS.full) and not fits(Metrics.upper(FORMS.full)), "mixed case would falsely admit full")
		assert(fits(Metrics.upper(FORMS.tight)), "tight control fits")
		assert(selectRow(screen, {}, {}) == 2, "portrait chooses tight")
	end
end)

test("568 landscape with MOON, closure, banner and rotation", function()
	local screen = phone(568, 320)
	local claims: { [string]: Regions.Claim } = {}
	assert(selectRow(screen, claims, {}) == 1, "landscape full")
	local m = {
		Gap = DISPLAY.ScreenGap,
		Target = DISPLAY.ScreenTarget,
		Inner = DISPLAY.ScreenCompactInner,
		Pad = DISPLAY.ScreenCompactPad,
	}
	local page = Sheet.page("MOON", nil, nil)
	page.lead = { wallet = { balance = 0 } }
	for _ = 1, 6 do
		table.insert(page.rows, { cells = { Sheet.label("MOON") } })
	end
	local plan = Sheet.plan(page, m)
	local at = Layout.panel(
		screen,
		screen.w - DISPLAY.ScreenCompactDisc - m.Gap,
		plan.width,
		plan.height,
		m.Gap,
		nil,
		nil,
		plan.minimum
	)
	assert(at.w > 0 and at.h > 0, "MOON has usable room")
	claims.Moon = {
		region = Regions.Region.Panel,
		priority = 90,
		visible = true,
		at = at,
		size = at,
		disc = Kit.MoonPanel.EdgeSelf,
	}
	local held, boxes = selectRow(screen, claims, {})
	assert(held == nil and boxes.Moon ~= nil, "hold while MOON fills available space")
	claims.Moon.visible = false
	claims.Banner = {
		region = Regions.Region.Band,
		priority = 60,
		visible = true,
		size = {
			w = screen.w / 2,
			h = DISPLAY.PillToastHeight,
		},
	}
	local index, shown = selectRow(screen, claims, {})
	assert(index == 1 and shown.Toast.y >= shown.Banner.y + shown.Banner.h, "move below banner")
	assert(selectRow(phone(390, 844), claims, {}) == 2, "rotation selects tight")
end)

test("a failed measured row advances, holds under obstruction and recovers when space returns", function()
	local screen = phone(568, 320)
	local panel = { x = 340, y = 0, w = 228, h = 320 }
	local claims: { [string]: Regions.Claim } =
		{ Panel = { region = Regions.Region.Panel, priority = 90, visible = true, size = panel, at = panel } }
	local measured: { [number]: Regions.Size } = {}
	local index, boxes = selectRow(screen, claims, measured)
	assert(index == 2 and boxes.Toast.x + boxes.Toast.w < panel.x, "tight stands clear of panel")
	measured[2] = { w = panel.x, h = DISPLAY.PillToastHeight }
	assert(selectRow(screen, claims, measured) == 3, "measured tight failed, use Meta")
	assert(selectRow(screen, claims, measured) == 3, "unchanged layout keeps Meta")
	measured[3] = measured[2]
	assert(selectRow(screen, claims, measured) == nil, "no row fits")
	claims.Panel.visible = false
	assert(selectRow(screen, claims, measured) == 1, "panel closed")
	measured[1] = { w = screen.w, h = DISPLAY.PillToastHeight }
	assert(selectRow(screen, claims, measured) == 2, "measured full is too wide despite estimate")
	screen.safe.left = screen.w - panel.x
	assert(selectRow(screen, claims, measured) == nil, "safe inset blocks measured rows")
	screen.safe.left = 0
	assert(selectRow(screen, claims, measured) == 2, "inset released")
end)

test("PHOTO, hidden, unplaced and fading intervals cannot complete a sighting", function()
	local results: { boolean } = {}
	local function done(seen: boolean)
		table.insert(results, seen)
	end
	local clock = Status.exposure(MINIMUM, done)
	local tick = MINIMUM / 4
	clock.note(true, true, true, 0)
	clock.note(true, false, true, tick)
	clock.note(true, true, false, 2 * MINIMUM)
	clock.note(false, true, true, 4 * MINIMUM)
	clock.note(true, true, true, 6 * MINIMUM)
	assert(#results == 0, "hidden time excluded")
	clock.note(true, true, true, 7 * MINIMUM)
	clock.finish()
	assert(#results == 1 and results[1], "exactly one acknowledgement")
	local short = Status.exposure(MINIMUM, done)
	short.note(true, true, true, 0)
	short.note(false, true, true, tick)
	short.finish()
	assert(#results == 2 and not results[2], "unsighted notice remains due")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(table.concat(failed, "; "))
end
