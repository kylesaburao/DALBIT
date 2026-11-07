--!strict
-- Offline tests for the STAFF panel's categories and states (the pure module studio/sky/client/PanelLayout.luau): the
-- rail's groups (every category once, LASERS among the venues), a press opening, switching and closing the pane, the
-- venue chip a pane opens on, the MUSIC zones' rows and headings and MUSIC's rail state, VISIT's rows (ON STAGE the only
-- tag), RANDOM and heading, DRONES' START or STOP, BANNER's time left and LASERS' forced level while it lasts.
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

test("visit: an act in is selected ON STAGE and named in the heading; a waiting one shows no tag", function()
	local view = PanelLayout.visit(KEYS, LABELS, "RND", "b,c", "c", WORDS)
	eq(view.items[2].state, WORDS.OnStage, "b on stage")
	eq(view.items[3].state, nil, "c waits: no WAITING tag on its row")
	eq(view.items[1].state, nil, "a at rest")
	eq(view.selected, 2, "the first act in")
	eq(view.rowState, WORDS.OnStage, "ON STAGE")
	eq(view.heading, "ACT B", "its label")
end)

test("visit: only waits: the first waiting selected, WAITING in the heading; RANDOM lit for a VIP's", function()
	local view = PanelLayout.visit(KEYS, LABELS, "RND", nil, "c", WORDS)
	eq(view.selected, 3, "c")
	eq(view.rowState, nil, "no tag on the waiting row")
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

test("banner: the field clears only when the server took the text it still holds", function()
	local TAKEN, REFUSED = "Taken", "Refused"
	eq(PanelLayout.bannerClears("Doors at nine", "Doors at nine", TAKEN, TAKEN), true, "taken: cleared")
	eq(PanelLayout.bannerClears("Doors at nine", "Doors at nine", REFUSED, TAKEN), false, "refused: kept")
	eq(PanelLayout.bannerClears("Doors at ten", "Doors at nine", TAKEN, TAKEN), false, "typed since: kept")
	eq(PanelLayout.bannerClears("Doors at nine", nil, TAKEN, TAKEN), false, "nothing sent (a chat banner): kept")
end)

test("banner: shown over fade, hold and fade from its send, nil before any or after", function()
	eq(PanelLayout.bannerLeft(nil, 10, 8, 1), nil, "none sent")
	eq(PanelLayout.bannerLeft(100, 101, 8, 1), 9, "a second in")
	eq(PanelLayout.bannerLeft(100, 110, 8, 1), nil, "gone")
	eq(PanelLayout.bannerLeft("x", 101, 8, 1), nil, "not a time")
end)

test("the rail: three groups, every category once, LASERS among the venues", function()
	local S, G, groups = PanelLayout.Section, PanelLayout.Group, PanelLayout.GROUPS
	eq(#groups, 3, "three groups")
	eq(groups[1].name, G.Everywhere, "EVERYWHERE first")
	eq(groups[2].name, G.Venues, "VENUES second")
	eq(groups[3].name, G.People, "PEOPLE last")
	local seen, count = {}, 0
	for _, group in groups do
		for _, name in group.sections do
			eq(seen[name], nil, name .. " once")
			seen[name] = group.name
			count += 1
		end
	end
	local sections: { [string]: string } = S
	local expected = 0
	for _, name in sections do
		eq(seen[name] ~= nil, true, name .. " on the rail")
		expected += 1
	end
	eq(count, expected, "every category")
	eq(seen[S.Lasers], G.Venues, "LASERS among the venues")
	eq(groups[2].sections[4], S.Lasers, "right after LIGHTS")
	eq(groups[1].sections[1], S.Time, "TIME first")
	eq(groups[3].sections[2], S.Teleport, "TELEPORT last")
end)

test("toggle: a press opens its pane, another switches, the same one again closes it", function()
	local S = PanelLayout.Section
	eq(PanelLayout.toggle(nil, S.Music), S.Music, "closed: opens")
	eq(PanelLayout.toggle(S.Music, S.Lights), S.Lights, "another: switches")
	eq(PanelLayout.toggle(S.Lights, S.Lights), nil, "the same: closes")
end)

test("venue start: the venue stood in, else the first chip", function()
	local ids = { "a", "b", "c" }
	eq(PanelLayout.venueStart(ids, "b"), 2, "standing in b")
	eq(PanelLayout.venueStart(ids, nil), 1, "outside every venue")
	eq(PanelLayout.venueStart(ids, "z"), 1, "a venue with no chip")
end)

test("music rail: the count playing, PAUSED when only pauses stand, else nothing", function()
	local on = { playing = true, paused = false }
	local held = { playing = true, paused = true }
	local idle = { playing = false, paused = false }
	eq(PanelLayout.musicRail({ on, on, held, idle }, WORDS), "2 " .. WORDS.Playing, "two playing")
	eq(PanelLayout.musicRail({ held, idle }, WORDS), WORDS.Paused, "only paused")
	eq(PanelLayout.musicRail({ idle }, WORDS), "", "nothing")
	eq(PanelLayout.musicRail({}, WORDS), "", "no zones")
end)

test("laser state: the forced level while it lasts, else AUTO", function()
	local labels = { Fan = "FAN", Group = "GROUP" }
	eq(PanelLayout.laserState("Fan", 100, 103, 5, labels, "AUTO"), "FAN", "a press 3 s ago")
	eq(PanelLayout.laserState("Fan", 100, 105, 5, labels, "AUTO"), "AUTO", "over at its end")
	eq(PanelLayout.laserState(nil, nil, 105, 5, labels, "AUTO"), "AUTO", "no press")
	eq(PanelLayout.laserState("Spin", 100, 101, 5, labels, "AUTO"), "AUTO", "not a level")
	eq(PanelLayout.laserState("Group", "x", 101, 5, labels, "AUTO"), "AUTO", "not a time")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
