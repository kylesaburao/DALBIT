-- Offline tests for the WORK HUDs (phase 6c2; docs/detail-notes/6c/6c2-plan.md "Slice 2 contract"; 6c-design.md
-- decisions 5, 8-11 and 14): the pure module studio/player/client/WorkView.luau (State and Config read as they come,
-- the WORK panel's groups and chips, the passing lines, the pill's place, the station prompts' words, holds and diff,
-- the job card, the PASS card's picking, the mixer's taps and recipe, the HOST panel) and Kit.Work.Client as
-- published. Plan.luau and Kit.luau are passed in as source text and loaded in a shim environment (as
-- studio/player/tests/moon.luau's). Run from the repo root:
--     luau studio/player/tests/work.luau -a "$(cat studio/build/Plan.luau)" "$(cat studio/build/Kit.luau)"
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The rules' tests use
-- their own words and sizes (T, Kit.Work.Client's shape) where a value is worked by hand, so the expectations don't
-- move when Kit's are tuned; Kit's own are checked at the end.
local WorkView = require("../client/WorkView")
local MenuData = require("../../services/ReplicatedStorage/DalbitFood/MenuData")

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
local C = Kit.Work.Client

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

-- the tests' own words and sizes, in Kit.Work.Client's shape
local T = {
	Groups = "Kitchen,Floor,Front",
	Group_Kitchen = "KITCHEN", Group_Floor = "FLOOR", Group_Front = "FRONT",
	Open = "OPEN", Full = "FULL",
	Verb_Cook = "COOK", Verb_Carry = "TAKE TRAY", Deliver = "DELIVER",
	Step_Simmer = "SIMMER", Step_Add = "ADD", Step_Ladle = "LADLE", Hold_Simmer = 3,
	Bar_Soju = "SOJU", Bar_Grapefruit = "GRAPEFRUIT", Bar_Pour = "POUR",
	Class_Stew = "STEW", Look_Off = "LOOKS OFF",
	TableFormat = "TABLE %s", SizeFormat = "TABLE FOR %d",
	ScreenMargin = 16, ChipHeight = 36, RingWidth = 2, MessageTextSize = 18, LineHeight = 1.2, BannerPaddingY = 12,
	RowGap = 8, Unit = 4, PanelPadding = 20,
}
local CHIPS = WorkView.chips({
	{ id = "Cook", group = "Kitchen", word = "COOK" },
	{ id = "Pass", group = "Kitchen", word = "PASS" },
	{ id = "Server", group = "Floor", word = "SERVER" },
	{ id = "Host", group = "Front", word = "HOST" },
	{ id = "Broken" }, -- no group or word: left out
})

-- ---------------------------------------------------------------- Config and State
test("chips: the well-formed only, in order", function()
	eq(#CHIPS, 4, "four chips")
	eq(CHIPS[1].id, "Cook", "first")
	eq(WorkView.chipWord(CHIPS, "Server"), "SERVER", "a chip's word")
	eq(WorkView.chipWord(CHIPS, "Nope"), nil, "no such chip")
	eq(#WorkView.chips("not json"), 0, "a non-table reads as none")
end)

test("state: read as it comes; a missing part is absent, a bad one dropped", function()
	eq(WorkView.state(nil), nil, "no State")
	eq(WorkView.state("x"), nil, "a string is no State")
	local v = WorkView.state({ chips = { { id = "Cook", state = "Open" }, { id = 3 } } })
	eq(v.open, false, "open defaults to false")
	eq(#v.chips, 1, "the bad chip dropped")
	eq(v.shift, nil, "off shift")
	eq(v.job, nil, "no job")
	v = WorkView.state({
		open = true,
		shift = { chip = "Cook", since = 12 },
		job = {
			offers = { { id = 1, verb = "Cook", at = { 1, 2, 3 } }, { id = 2, verb = "Step", step = "Add", at = { x = 4,
				y = 5, z = 6 } }, { id = 3, verb = "Cook" } },
			mix = {},
			line = "BACK TO THE TEAM",
		},
		line = "CLOCKED OUT",
	})
	eq(v.open, true, "open")
	eq(v.shift.chip, "Cook", "shift chip")
	eq(v.shift.since, 12, "since")
	eq(#v.job.offers, 2, "the offer with no point dropped")
	eq(v.job.offers[2].at[3], 6, "x, y, z keys read as a point")
	truthy(v.job.mix and v.job.mix.drink == nil, "an empty mix is free mixing")
	eq(WorkView.line(v), "BACK TO THE TEAM", "the job's line first")
	v.job.line = nil
	eq(WorkView.line(v), "CLOCKED OUT", "else the State's own")
end)

-- ---------------------------------------------------------------- the WORK panel
test("groups: in Groups' order, empty ones left out, OPEN tappable, FULL dimmed", function()
	local v = WorkView.state({ chips = {
		{ id = "Host", state = "Open" }, { id = "Cook", state = "Full" }, { id = "Pass", state = "Open" },
		{ id = "Ghost", state = "Open" }, -- not in Config: left out
	} })
	local g = WorkView.groups(v, CHIPS, T)
	eq(#g, 2, "KITCHEN and FRONT (FLOOR has no chip in State)")
	eq(g[1].word, "KITCHEN", "KITCHEN first")
	eq(g[2].word, "FRONT", "FRONT after")
	eq(g[1].chips[1].id, "Cook", "State's order within a group")
	eq(g[1].chips[1].look, "Disabled", "FULL dimmed")
	eq(g[1].chips[1].tap, nil, "FULL not tappable")
	eq(g[1].chips[1].state, "FULL", "FULL's word")
	eq(g[1].chips[2].look, "Rest", "OPEN at rest")
	eq(g[1].chips[2].tap, "ClockIn", "OPEN clocks in")
	eq(g[1].chips[2].state, "OPEN", "OPEN's word")
end)

test("groups: on shift the current chip lit, another OPEN one switches", function()
	local v = WorkView.state({ shift = { chip = "Cook" }, chips = {
		{ id = "Cook", state = "Full" }, { id = "Pass", state = "Open" }, { id = "Server", state = "Full" },
	} })
	local g = WorkView.groups(v, CHIPS, T)
	eq(g[1].chips[1].look, "Lit", "the current chip lit, FULL or not")
	eq(g[1].chips[1].tap, nil, "a tap on it does nothing")
	eq(g[1].chips[2].tap, "Switch", "another OPEN chip: clock out, then in")
	eq(g[2].chips[1].look, "Disabled", "another FULL chip dimmed")
end)

-- ---------------------------------------------------------------- lines and the pill
test("lines: shown when new words arrive, not again while they stay", function()
	eq(WorkView.lineNew(nil, "A"), "A", "a first line")
	eq(WorkView.lineNew("A", "A"), nil, "the same line kept")
	eq(WorkView.lineNew("A", "B"), "B", "a new one")
	eq(WorkView.lineNew("A", nil), nil, "none")
end)

test("pill: under the taller of the toast and one banner line, a RowGap below, up to Unit", function()
	-- toast 36 + 4 = 40; banner 18 x 1.2 + 24 + 4 = 49.6; 16 + 49.6 + 8 = 73.6, up to 76
	eq(WorkView.pillTop(T), 76, "by hand")
	local tall = table.clone(T)
	tall.ChipHeight = 60 -- toast 64: 16 + 64 + 8 = 88
	eq(WorkView.pillTop(tall), 88, "the toast taller")
end)

-- ---------------------------------------------------------------- the station prompts
test("offers: a step's word and hold, a verb's word, DELIVER, an unknown verb", function()
	eq(WorkView.offerWord({ verb = "Step", step = "Simmer" }, T), "SIMMER", "a step")
	eq(WorkView.offerHold({ verb = "Step", step = "Simmer" }, T), 3, "SIMMER's hold from Config")
	eq(WorkView.offerHold({ verb = "Step", step = "Simmer", hold = 5 }, T), 5, "the offer's own hold first")
	eq(WorkView.offerHold({ verb = "Step", step = "Add" }, T), 0, "a tap")
	eq(WorkView.offerWord({ verb = "Cook" }, T), "COOK", "a verb")
	eq(WorkView.offerWord({ verb = "Deliver" }, T), "DELIVER", "DELIVER, by its own name")
	eq(WorkView.offerWord({ verb = "Wave" }, T), "WAVE", "unknown: the verb in capitals")
	eq(WorkView.offerWord({ verb = "Cook", step = "Nope" }, T), "COOK", "an unknown step falls to the verb")
end)

test("offers: the diff adds, changes and removes by id", function()
	local a = { id = 1, verb = "Cook", at = { 0, 0, 0 } }
	local b = { id = 2, verb = "Step", step = "Add", at = { 1, 0, 0 } }
	local shown = {}
	local d = WorkView.diff(shown, { a, b }, T)
	eq(#d.add, 2, "both new")
	shown[1], shown[2] = WorkView.offerKey(a, T), WorkView.offerKey(b, T)
	d = WorkView.diff(shown, { a, b }, T)
	eq(#d.add + #d.change + #d.remove, 0, "nothing changed")
	local b2 = { id = 2, verb = "Step", step = "Simmer", at = { 1, 0, 0 } }
	d = WorkView.diff(shown, { b2 }, T)
	eq(#d.change, 1, "the step moved on")
	eq(d.change[1].id, 2, "on offer 2")
	eq(#d.remove, 1, "offer 1 gone")
	eq(d.remove[1], 1, "its id")
	local moved = { id = 1, verb = "Cook", at = { 0, 5, 0 } }
	eq(#WorkView.diff(shown, { moved, b }, T).change, 1, "a moved point rebuilds")
	eq(#WorkView.diff({}, { a, a }, T).add, 1, "a repeated id counts once")
end)

-- ---------------------------------------------------------------- the job card
local ITEMS = MenuData.items
test("dish words: a menu item's name, a kitchen class's word, else the key", function()
	local item = ITEMS[1]
	eq(WorkView.dishWord(item.key, ITEMS, T), item.name, "a menu item")
	eq(WorkView.dishWord("Stew", ITEMS, T), "STEW", "a kitchen class")
	eq(WorkView.dishWord("Mystery", ITEMS, T), "MYSTERY", "the key in capitals")
	eq(WorkView.dishWord(nil, ITEMS, T), nil, "none")
end)

test("table words: TABLE and its number, else its key", function()
	eq(WorkView.tableWord(12, T), "TABLE 12", "a number")
	eq(WorkView.tableWord("7", T), "TABLE 7", "a number as text")
	eq(WorkView.tableWord("TerraceA", T), "TerraceA", "a key")
	eq(WorkView.tableWord(nil, T), nil, "none")
end)

test("card: the verb, the dish, the steps with the current one lit, done ones dimmed", function()
	local c = WorkView.card({ verb = "Cook", dish = "Stew", steps = { "Add", "Simmer", "Ladle" }, step = 2, table = 4,
		look = "Off" }, ITEMS, T)
	eq(c.title, "COOK", "the verb")
	eq(c.dish, "STEW", "the dish")
	eq(c.table, "TABLE 4", "the table")
	eq(c.look, "LOOKS OFF", "the look")
	eq(#c.steps, 3, "three steps")
	eq(c.steps[1].look, "Disabled", "done")
	eq(c.steps[2].look, "Lit", "current")
	eq(c.steps[2].word, "SIMMER", "its word")
	eq(c.steps[3].look, "Rest", "to come")
	eq(WorkView.stepAt({ steps = { "Add", "Simmer" }, step = "Simmer" }), 2, "a step by name")
	eq(WorkView.card({ verb = "Carry", key = "Grill7" }, ITEMS, T).table, "Grill7", "no number: the key")
	c = WorkView.card({ verb = "Carry" }, ITEMS, T)
	eq(c.title, "TAKE TRAY", "a tray")
	eq(#c.steps, 0, "no steps")
	eq(WorkView.card(nil, ITEMS, T), nil, "no card")
end)

-- ---------------------------------------------------------------- the PASS card
test("pass: plates and tickets read, the pick kept while its plate is there", function()
	local p = WorkView.pass({ plates = { { id = 5, dish = "Stew" }, { id = 9 } },
		tickets = { { id = 9, table = 3, dish = "Stew", called = true }, { id = 5, table = "Bar1" } } }, 5, ITEMS, T)
	eq(#p.plates, 2, "two plates")
	eq(p.plates[1].look, "Lit", "the picked plate lit")
	eq(p.plates[2].look, "Rest", "the other at rest")
	eq(p.picked, 5, "the pick kept")
	eq(p.tickets[1].table, "TABLE 3", "a ticket's table")
	eq(p.tickets[1].called, true, "called")
	eq(p.tickets[2].table, "Bar1", "a ticket's key")
	eq(p.tickets[2].called, false, "not called")
	eq(WorkView.pass({ plates = { { id = 9 } } }, 5, ITEMS, T).picked, nil, "a gone plate unpicked")
	-- the server's shape (JobRules.passCard): tickets { id, table?, key? }, called a list of ids
	p = WorkView.pass({ plates = {}, tickets = { { id = 4, key = "Grill7" }, { id = 6, table = 2 } }, called = { 6 } },
		nil, ITEMS, T)
	eq(p.tickets[1].table, "Grill7", "no number: the key")
	eq(p.tickets[1].called, false, "4 not called")
	eq(p.tickets[2].called, true, "6 in the called list")
end)

test("pick: a plate, then a ticket, is a match; a plate again unpicks", function()
	local picked, match = WorkView.pick(nil, "Ticket", 1)
	eq(picked, nil, "a ticket with no plate picks nothing")
	eq(match, nil, "and matches nothing")
	picked, match = WorkView.pick(nil, "Plate", 4)
	eq(picked, 4, "a plate picked")
	picked, match = WorkView.pick(picked, "Plate", 6)
	eq(picked, 6, "another plate picked instead")
	eq(WorkView.pick(6, "Plate", 6), nil, "the same plate unpicked")
	picked, match = WorkView.pick(6, "Ticket", 2)
	eq(picked, nil, "the pick spent")
	eq(match, 6, "plate 6 to send with ticket 2")
end)

-- ---------------------------------------------------------------- the mixer
test("taps: added up to the max, the last taken off", function()
	local taps = WorkView.tap({}, "Soju", 2)
	taps = WorkView.tap(taps, "Soda", 2)
	local full = WorkView.tap(taps, "Ice", 2)
	eq(#full, 2, "held at max")
	eq(full[2], "Soda", "the last kept")
	local less = WorkView.untap(full)
	eq(#less, 1, "one off")
	eq(less[1], "Soju", "the first stays")
	eq(#full, 2, "a copy each time")
	eq(#WorkView.untap({}), 0, "nothing to take off")
end)

test("recipe: by item or as a list, its taps' words then its method's", function()
	local byItem = { GrapefruitSoju = { taps = { "Soju", "Grapefruit" }, method = "Pour" } }
	local r = WorkView.recipe(byItem, "GrapefruitSoju", T)
	eq(table.concat(r, " "), "SOJU GRAPEFRUIT POUR", "by item")
	local asList = { { item = "GrapefruitSoju", taps = { "Soju", "Grapefruit" }, method = "Pour" } }
	eq(table.concat(WorkView.recipe(asList, "GrapefruitSoju", T), " "), "SOJU GRAPEFRUIT POUR", "as a list")
	eq(WorkView.recipe(byItem, nil, T), nil, "free mixing")
	eq(WorkView.recipe(byItem, "Beer", T), nil, "no recipe")
	eq(WorkView.recipe(nil, "GrapefruitSoju", T), nil, "no Recipes")
end)

-- ---------------------------------------------------------------- the HOST panel
test("host: parties with their size and their free tables, a key or a number", function()
	local h = WorkView.host({ open = true, pending = {
		{ id = 7, party = "Mina", size = 4, tables = { "MainS3", { key = "MainS4", number = 12 }, { key = "Vip1" } } },
		{ party = "no id" },
	} }, T)
	eq(h.open, true, "open")
	eq(#h.parties, 1, "the party with no id dropped")
	local p = h.parties[1]
	eq(p.party, "Mina", "its name")
	eq(p.size, "TABLE FOR 4", "its size")
	eq(#p.tables, 3, "three tables")
	eq(p.tables[1].word, "MainS3", "a bare key reads as itself")
	eq(p.tables[2].word, "TABLE 12", "a number reads as TABLE n")
	eq(p.tables[2].key, "MainS4", "the key to send")
	eq(p.tables[3].word, "Vip1", "no number: the key")
	eq(WorkView.host(nil, T), nil, "no HOST panel")
end)

test("layout: a panel's width from its chips", function()
	eq(WorkView.panelWidth(100, 3, T), 3 * 100 + 2 * 8 + 2 * 20, "three across")
end)

-- ---------------------------------------------------------------- Kit.Work.Client
test("Kit: every entry publishes as an attribute, the names WorkView knows are Kit's", function()
	for name, value in C do
		local t = type(value)
		truthy(t == "string" or t == "number" or t == "boolean", "Kit.Work.Client." .. name .. " is a " .. t)
	end
	for _, name in Kit.DisplaySpacing do
		eq(C[name], Kit.Display[name], "Kit.Work.Client." .. name)
	end
	eq(WorkView.FOLDER, C.Folder, "the folder")
	eq(WorkView.CONFIG, C.Config, "the Configuration")
	eq(C.RingWidth, Kit.Display.RingWidth, "RingWidth")
	eq(C.LineSeconds, Kit.Profile.Client.ToastSeconds, "a line shows as the toast")
	truthy(C.PromptPart > 0, "a prompt part has a size")
	for _, name in { "WorkColumns", "BarColumns", "TableColumns" } do
		truthy(C[name] >= 1 and C[name] % 1 == 0, name .. " a whole count")
	end
	eq(WorkView.pillTop(C) % Kit.Display.Unit, 0, "the pill on the grid")
end)

test("Kit: every group, chip, verb, step, back-bar tap, method, class and look has its words", function()
	local W = Kit.Work
	for _, g in WorkView.list(C.Groups) do
		truthy(C["Group_" .. g], "a word for the group " .. g)
	end
	for verb in W.Verbs do
		truthy(C["Verb_" .. verb], "a word for the verb " .. verb)
	end
	for step in W.Cook.Words do
		truthy(C["Step_" .. step], "a word for the step " .. step)
	end
	for _, tap in WorkView.list(C.BackBar) do
		truthy(C["Bar_" .. tap], "a word for the tap " .. tap)
	end
	for _, m in WorkView.list(C.Methods) do
		truthy(C["Bar_" .. m], "a word for the method " .. m)
	end
	for _, class in Kit.Food.Table.KitchenClass do
		truthy(C["Class_" .. class], "a word for the kitchen class " .. class)
	end
	for look in W.Bar.Looks do
		truthy(C["Look_" .. look], "a word for the look " .. look)
	end
	-- a recipe's hint reads in Config's words
	for item in W.Bar.Recipes do
		local r = WorkView.recipe(W.Bar.Recipes, item, C)
		truthy(r and #r == #W.Bar.Recipes[item].taps + 1, "a hint for " .. item)
	end
	-- a dish word for every cooked item
	for key in W.Cook.Items do
		truthy(MenuData.find(ITEMS, key), "a menu item for the cooked " .. key)
	end
end)

test("Kit: the words are upper-case English, no middle dot", function()
	-- the words the WORK HUDs show: their own, and the families they read by prefix
	local shown = { "OnShift", "ClockOut", "Title", "Released", "Idle", "Open", "Full", "Deliver", "Close", "Call",
		"Plates", "Tickets", "PassEmpty", "FreeMix", "NoTaps", "TableFormat", "SizeFormat", "NoParties", "NoTables",
		"TableSample" }
	local families = { "Group_", "Verb_", "Step_", "Bar_", "Class_", "Look_" }
	for name, value in C do
		if type(value) == "string" then
			for _, c in utf8.codes(value) do
				truthy(c < 128, "Kit.Work.Client." .. name .. " has a non-ASCII character")
			end
			local isWord = table.find(shown, name) ~= nil
			for _, prefix in families do
				isWord = isWord or string.sub(name, 1, #prefix) == prefix
			end
			if isWord then
				local w = string.gsub(value, "%%%d*[ds]", "") -- a format's slots stay lower case
				eq(string.upper(w), w, "Kit.Work.Client." .. name .. " in capitals")
			end
		end
	end
	for _, name in shown do
		truthy(type(C[name]) == "string", "Kit.Work.Client." .. name .. " is words")
	end
	eq(string.format(C.TableFormat, tostring(12)), "TABLE 12", "Kit's table words")
	eq(string.format(C.SizeFormat, 4), "TABLE FOR 4", "Kit's size words")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAILED: " .. table.concat(failed, ", "))
end
print("ALL PASS")
