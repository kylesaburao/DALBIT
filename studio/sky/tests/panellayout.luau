--!strict
-- Offline tests for the STAFF panel's layout and states (the pure module studio/sky/client/PanelLayout.luau): the
-- content width in the fixed panel, the scrolling list's geometry, the sections' order (LASERS held out until the laser engine reads it), the action rows two to a row,
-- the MUSIC zones' rows and headings, the MUSIC sections and the show venues' CROWD rows in order, a list box's current row kept in view, VISIT's rows, RANDOM and heading, DRONES' START or STOP and BANNER's time left.
-- The widths, keys and words are the tests' own.
-- Run from the repo root:
--     luau studio/sky/tests/panellayout.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local PanelLayout = require("../client/PanelLayout")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok: boolean, err: unknown = pcall(fn)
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

-- the tests' own words
local PAUSE, RESUME = "w-pause", "w-resume" -- the hold half's labels
local WORDS: PanelLayout.Words = {
	Paused = "w-paused",
	Playing = "w-playing",
	OnStage = "w-onstage",
	Waiting = "w-waiting",
	Live = "w-live",
	Start = "w-start",
	Stop = "w-stop",
}

test("the content width: the panel less its hairline and padding each side and the scroll padding", function()
	eq(PanelLayout.contentWidth(100, 10, 1, 4), 74, "100 - 2 x 11 - 4")
	eq(PanelLayout.contentWidth(460, 20, 2, 8), 408, "the spec's panel")
end)

test("the list: children exactly the content wide, the bar centred in the right space", function()
	local contentW, padding, scrollPad, barW, clip = 80, 10, 6, 4, 3
	local g = PanelLayout.scroll(contentW, padding, scrollPad, barW, clip)
	eq(g.listW - barW - g.left - g.right, contentW, "the children's width")
	eq(g.left, clip, "left padding")
	eq(g.barW, barW, "the bar's width")
	-- the bar's centre from the content's left: the content, then half the right space
	local barCentre = g.listW - clip - barW / 2
	eq(barCentre, contentW + (padding + scrollPad) / 2, "the bar's centre")
	eq(g.right >= clip, true, "room for a chip's hairline right")
end)

test("the sections' order: TIME first, TELEPORT last, every section once but LASERS, held out", function()
	local S, order = PanelLayout.Section, PanelLayout.ORDER
	-- LASERS is held out of the panel until the laser engine reads its force (brief 51 slice 5): every other section
	-- stands in the order exactly once, and LASERS not at all
	local HELD_OUT = { [S.Lasers] = true }
	eq(order[1], S.Time, "first")
	eq(order[#order], S.Teleport, "last")
	local seen, count = {}, 0
	for _, name in order do
		eq(seen[name], nil, name .. " once")
		eq(HELD_OUT[name], nil, name .. " is held out of the order")
		seen[name] = true
		count += 1
	end
	local sections: { [string]: string } = S
	local expected = 0
	for _, name in sections do
		if HELD_OUT[name] == nil then
			eq(seen[name], true, name .. " in the order")
			expected += 1
		end
	end
	eq(count, expected, "every section but the held-out ones")
	eq(count, 9, "nine sections in the panel")
end)

test("actions two to a row; an odd last one alone", function()
	local four = PanelLayout.pairs(4)
	eq(#four, 2, "four: two rows")
	eq(four[2][1], 3, "row 2 starts at 3")
	eq(#four[2], 2, "row 2 full")
	local five = PanelLayout.pairs(5)
	eq(#five, 3, "five: three rows")
	eq(#five[3], 1, "the last alone")
	eq(five[3][1], 5, "the fifth")
	eq(#PanelLayout.pairs(0), 0, "none")
end)

test("index: a string's place, nil for a missing or non-string value", function()
	local list = { "a", "b" }
	eq(PanelLayout.index(list, "b"), 2, "b")
	eq(PanelLayout.index(list, "c"), nil, "missing")
	eq(PanelLayout.index(list, 2), nil, "a number")
	eq(PanelLayout.index(list, nil), nil, "nil")
end)

test("music: titles by key, the playing row with PLAYING, its title the heading in its own case", function()
	local view = PanelLayout.music({ "k1", "k2", "k3" }, { k1 = "One", k2 = "Two" }, "k2", false, WORDS, PAUSE, RESUME)
	eq(#view.items, 3, "a row per key")
	eq(view.items[1].name, "One", "a title")
	eq(view.items[3].name, "k3", "the key where no title")
	eq(view.selected, 2, "the playing one")
	eq(view.rowState, WORDS.Playing, "PLAYING")
	eq(view.heading.text, "Two", "the heading: the title")
	eq(view.heading.track, true, "in its own case")
	eq(view.heading.alert, false, "not the alert")
	eq(view.hold, PAUSE, "PAUSE")
	eq(view.holdLit, false, "at rest")
end)

test("music paused: PAUSED on the row and as the heading's alert, RESUME lit", function()
	local view = PanelLayout.music({ "k1", "k2" }, {}, "k1", true, WORDS, PAUSE, RESUME)
	eq(view.rowState, WORDS.Paused, "row PAUSED")
	eq(view.heading.text, WORDS.Paused, "heading PAUSED")
	eq(view.heading.alert, true, "the alert")
	eq(view.heading.track, false, "in capitals")
	eq(view.hold, RESUME, "RESUME")
	eq(view.holdLit, true, "lit")
end)

test("music with no playing key or no list: nothing selected, an empty heading", function()
	local view = PanelLayout.music({ "k1" }, {}, nil, false, WORDS, PAUSE, RESUME)
	eq(view.selected, nil, "none selected")
	eq(view.rowState, nil, "no row state")
	eq(view.heading.text, "", "empty heading")
	eq(#PanelLayout.music({}, {}, "k1", false, WORDS, PAUSE, RESUME).items, 0, "no list: no rows")
end)

local KEYS = { "RND", "a", "b", "c" }
local LABELS = { "RANDOM", "ACT A", "ACT B", "ACT C" }

test("visit: the list leaves RANDOM out; at rest nothing is selected", function()
	local view = PanelLayout.visit(KEYS, LABELS, "RND", nil, nil, WORDS)
	eq(#view.keys, 3, "three acts")
	eq(view.keys[1], "a", "the first act")
	eq(view.items[1].name, "ACT A", "its label")
	eq(view.selected, nil, "none selected")
	eq(view.heading, "", "empty heading")
	eq(view.randomLit, false, "RANDOM at rest")
end)

test("visit: an act in is selected ON STAGE and named in the heading; a waiting one WAITING", function()
	local view = PanelLayout.visit(KEYS, LABELS, "RND", "b,c", "c", WORDS)
	eq(view.items[2].state, WORDS.OnStage, "b on stage")
	eq(view.items[3].state, WORDS.Waiting, "c waits (in Visiting too, Waiting shows)")
	eq(view.items[1].state, nil, "a at rest")
	eq(view.selected, 2, "the first act in")
	eq(view.rowState, WORDS.OnStage, "ON STAGE")
	eq(view.heading, "ACT B", "its label")
end)

test("visit: only waits: the first waiting selected, WAITING in the heading; RANDOM lit for a VIP's", function()
	local view = PanelLayout.visit(KEYS, LABELS, "RND", nil, "c", WORDS)
	eq(view.selected, 3, "c")
	eq(view.rowState, WORDS.Waiting, "WAITING")
	eq(view.heading, WORDS.Waiting, "heading WAITING")
	local vip = PanelLayout.visit(KEYS, LABELS, "RND", nil, "RND", WORDS)
	eq(vip.randomLit, true, "RANDOM lit")
	eq(vip.selected, nil, "no row selected")
	eq(vip.heading, WORDS.Waiting, "heading WAITING")
end)

test("states: one key per set of row states, changing with any of them", function()
	local a = PanelLayout.visit(KEYS, LABELS, "RND", "b", nil, WORDS)
	local b = PanelLayout.visit(KEYS, LABELS, "RND", "c", nil, WORDS)
	eq(PanelLayout.states(a.items) ~= PanelLayout.states(b.items), true, "differ")
	eq(PanelLayout.states(a.items), PanelLayout.states(a.items), "same")
end)

test("drones: START asking for on at rest; STOP asking for off while live, LIVE in the heading", function()
	local rest = PanelLayout.drones(false, WORDS, "v-on", "v-off")
	eq(rest.text, WORDS.Start, "START")
	eq(rest.value, "v-on", "asks for on")
	eq(rest.heading, "", "no heading state")
	local live = PanelLayout.drones(true, WORDS, "v-on", "v-off")
	eq(live.text, WORDS.Stop, "STOP")
	eq(live.value, "v-off", "asks for off")
	eq(live.heading, WORDS.Live, "LIVE")
end)

-- a list box of 3 rows in its window over 6, scrolled over a range of 30 (10 a row)
local ROWS, TOTAL, SPAN = 3, 6, 30

test("keep in view: a row in the window keeps the scroll, wherever it stands", function()
	eq(PanelLayout.keepInView(1, ROWS, TOTAL, 0, SPAN), nil, "the first row at the top")
	eq(PanelLayout.keepInView(3, ROWS, TOTAL, 0, SPAN), nil, "the last row in the window")
	eq(PanelLayout.keepInView(4, ROWS, TOTAL, 10, SPAN), nil, "a row in a scrolled window")
	eq(PanelLayout.keepInView(4, ROWS, TOTAL, 20, SPAN), nil, "the window's first row")
end)

test("keep in view: a row below comes in at the window's bottom", function()
	eq(PanelLayout.keepInView(4, ROWS, TOTAL, 0, SPAN), 10, "one below the top window")
	eq(PanelLayout.keepInView(6, ROWS, TOTAL, 0, SPAN), SPAN, "the last row: the canvas's end")
	eq(PanelLayout.keepInView(5, ROWS, TOTAL, 5, SPAN), 20, "below a half-scrolled window")
end)

test("keep in view: a row above comes in at the window's top", function()
	eq(PanelLayout.keepInView(1, ROWS, TOTAL, SPAN, SPAN), 0, "the first row from the end")
	eq(PanelLayout.keepInView(2, ROWS, TOTAL, 15, SPAN), 10, "above a half-scrolled window")
end)

test("banner: the field clears only when the server took the text it still holds", function()
	local TAKEN, REFUSED = "Taken", "Refused"
	eq(PanelLayout.bannerClears("Doors at nine", "Doors at nine", TAKEN, TAKEN), true, "taken: cleared")
	eq(PanelLayout.bannerClears("Doors at nine", "Doors at nine", REFUSED, TAKEN), false, "refused: kept")
	eq(PanelLayout.bannerClears("Doors at ten", "Doors at nine", TAKEN, TAKEN), false, "typed since: kept")
	eq(PanelLayout.bannerClears("Doors at nine", nil, TAKEN, TAKEN), false, "nothing sent (a chat banner): kept")
end)

test("scroll now: only when the selected row changes, never on another refresh", function()
	eq(PanelLayout.scrollNow(nil, 2), true, "first shown, or new items: scroll")
	eq(PanelLayout.scrollNow(2, 2), false, "the same row: the list stays where it is scrolled")
	eq(PanelLayout.scrollNow(2, 5), true, "a new track: scroll")
	eq(PanelLayout.scrollNow(2, nil), false, "no row selected: nothing")
end)

test("keep in view: clamped to the canvas", function()
	eq(PanelLayout.keepInView(6, ROWS, TOTAL, -10, SPAN), SPAN, "from above the canvas: never past its end")
	eq(PanelLayout.keepInView(1, ROWS, TOTAL, 50, SPAN), 0, "from past the end: never above its top")
end)

test("keep in view: nothing scrolls when every row fits, before layout or for no row", function()
	eq(PanelLayout.keepInView(3, ROWS, ROWS, 0, SPAN), nil, "every row fits")
	eq(PanelLayout.keepInView(5, ROWS, TOTAL, 0, 0), nil, "no scroll range yet")
	eq(PanelLayout.keepInView(7, ROWS, TOTAL, 0, SPAN), nil, "no such row")
	eq(PanelLayout.keepInView(0, ROWS, TOTAL, 0, SPAN), nil, "no row 0")
end)

test("banner: shown over fade, hold and fade from its send, nil before any or after", function()
	eq(PanelLayout.bannerLeft(nil, 10, 8, 1), nil, "none sent")
	eq(PanelLayout.bannerLeft(100, 101, 8, 1), 9, "a second in")
	eq(PanelLayout.bannerLeft(100, 110, 8, 1), nil, "gone")
	eq(PanelLayout.bannerLeft("x", 101, 8, 1), nil, "not a time")
end)

-- the slots as one key: a zone by its name, a venue's row as "#<index>", one placed after no zone of its own with "!"
local function slotKey(slots: { PanelLayout.MusicSlot }): string
	local parts: { string } = {}
	for _, slot in slots do
		if slot.zone ~= nil then
			table.insert(parts, slot.zone)
		else
			table.insert(parts, "#" .. tostring(slot.venue) .. (if slot.placed then "" else "!"))
		end
	end
	return table.concat(parts, ",")
end

test("music slots: each venue's CROWD row right after its zone's MUSIC section", function()
	local slots = PanelLayout.musicSlots({ "Hall", "Club", "Arena" }, { "Club", "Arena" })
	eq(slotKey(slots), "Hall,Club,#1,Arena,#2", "each row after its own zone")
	local first = PanelLayout.musicSlots({ "Arena", "Club" }, { "Club", "Arena" })
	eq(slotKey(first), "Arena,#2,Club,#1", "in the zones' order, whatever the venues' order")
end)

test("music slots: a venue whose zone has no MUSIC section stands after the last one, marked", function()
	local slots = PanelLayout.musicSlots({ "Hall", "Club" }, { "Club", "Arena" })
	eq(slotKey(slots), "Hall,Club,#1,#2!", "the zone absent: after the last section")
	eq(slotKey(PanelLayout.musicSlots({ "Hall" }, {})), "Hall", "no venues: the MUSIC sections alone")
end)

test("music slots: the panel's sections' order is unchanged, the restaurant's CROWD after MUSIC", function()
	local S, order = PanelLayout.Section, PanelLayout.ORDER
	eq(table.find(order, S.Crowd), table.find(order, S.Music) :: number + 1, "CROWD right after the MUSIC sections")
	eq(#order, 9, "nine sections, none added for the venues' rows (they stand inside MUSIC); LASERS held out")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
