-- Offline tests for the shift HUDs' rules (6c-design.md decisions 5, 8 to 12 and 14): the pure module
-- studio/player/client/WorkView.luau (a State read as it comes, the WORK panel's groups and taps, the passing lines, the
-- pill's place, the station prompts' words, holds and diff, the job card, the PASS card's picking, the mixer's taps and
-- recipe, the HOST panel, the DECKS view) over WorkConfig.build's Client, and that Client has every name the HUDs read
-- (WorkClientNames.Needs and the per-name words by WorkNames' prefixes). Plan.luau and Kit.luau are passed in as source
-- text and loaded in a shim environment (as studio/services/ReplicatedStorage/DalbitWork/tests/work.luau's). Run from
-- the repo root:
--     python3 studio/gates/luau_bundle.py studio/player/tests/work.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local WorkView = require("../client/WorkView")
local WorkClientNames = require("../client/WorkClientNames")
local WorkGoal = require("../client/WorkGoal")
local GoalsConfig = require("../../services/ReplicatedStorage/DalbitGoals/GoalsConfig")
local GoalsNames = require("../../services/ReplicatedStorage/DalbitGoals/GoalsNames")
local HudNames = require("../client/HudNames")
local WorkConfig = require("../../services/ReplicatedStorage/DalbitWork/WorkConfig")
local WorkNames = require("../../services/ReplicatedStorage/DalbitWork/WorkNames")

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
	local env = {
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
		-- the standard library Kit and Plan use, passed in by name
		math = math,
		string = string,
		table = table,
		os = os,
		utf8 = utf8,
		bit32 = bit32,
		pairs = pairs,
		ipairs = ipairs,
		next = next,
		select = select,
		type = type,
		typeof = typeof,
		tostring = tostring,
		tonumber = tonumber,
		setmetatable = setmetatable,
		getmetatable = getmetatable,
		rawget = rawget,
		rawset = rawset,
		rawequal = rawequal,
		error = error,
		assert = assert,
		pcall = pcall,
		unpack = table.unpack,
	}
	local f = assert(loadstring(src, name))
	setfenv(f, env)
	return f()
end
modules.Plan = load(planSrc, "Plan")
local Plan = modules.Plan
local Kit = load(kitSrc, "Kit")

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local C = WorkConfig.build(Kit, Plan)
local T = C.Client
local R = WorkView.new(WorkNames, T, C.Chips)
local S = HudNames.State
local P = WorkNames.Prefix
local items = { Soju = "SOJU", Japchae = "JAPCHAE" }

-- ---------------------------------------------------------------- the config the HUDs read
test("Client has every name the HUDs read", function()
	for _, name in WorkClientNames.Needs do
		assert(T[name] ~= nil, "Client has no " .. name)
	end
end)

test("Client has each word the HUDs look up by prefix", function()
	for _, name in WorkClientNames.Deck do
		assert(type(T[P.Deck .. name]) == "string", "no Deck word " .. name)
	end
	for _, pad in R.list(T.Pads) do
		assert(type(T[P.Pad .. pad]) == "string", "no Pad word " .. pad)
	end
	for _, name in WorkClientNames.Fx do
		assert(T[P.Fx .. name] ~= nil, "no Fx value " .. name)
	end
	for _, name in WorkClientNames.Pad do
		assert(table.find(R.list(T.Pads), name), "no pad " .. name)
	end
	assert(type(T[P.Verb .. WorkNames.Verb.Decks]) == "string", "no DECKS verb word")
	for _, key in R.list(T.BackBar) do
		assert(type(T[P.Bar .. key]) == "string", "no Bar word " .. key)
	end
	for _, key in R.list(T.Methods) do
		assert(type(T[P.Bar .. key]) == "string", "no Bar word " .. key)
	end
end)

test("every chip's group is one of Client.Groups, and a group word exists", function()
	local groups = R.list(T.Groups)
	for _, chip in C.Chips do
		assert(table.find(groups, chip.group), chip.id .. " is in no listed group")
	end
	for _, g in groups do
		assert(type(T[P.Group .. g]) == "string", "no word for group " .. g)
	end
end)

test("every pad that has a sound is a pad", function()
	local pads = R.list(T.Pads)
	for _, pad in WorkClientNames.Pad do
		assert(table.find(pads, pad) ~= nil, pad .. " is no pad")
	end
end)

-- ---------------------------------------------------------------- State
test("state: a State is read, a non-table is not", function()
	eq(R.state("x"), nil)
	eq(R.state(nil), nil)
	local v = R.state({
		open = true,
		chips = { { id = "Cook", state = "Open" }, { id = 3 }, { state = "Full" } },
		shift = { chip = "Cook", since = 4 },
		line = "BACK TO THE TEAM",
	})
	assert(v ~= nil, "v ~= nil")
	eq(v.open, true)
	eq(#v.chips, 1, "malformed chips are dropped")
	eq(v.shift.chip, "Cook")
	eq(v.shift.since, 4)
	eq(v.line, "BACK TO THE TEAM")
	eq(R.state({}).open, false)
	eq(R.state({ shift = { since = 1 } }).shift, nil, "a shift with no chip is none")
end)

test("state: a job keeps well-formed offers, a card with a verb, a pass and a mix", function()
	local v = R.state({
		job = {
			offers = {
				{ id = "Cook", verb = "Cook", at = { 1, 2, 3 } },
				{ id = "Bad", verb = "Cook", at = { 1, 2 } },
				{ verb = "Cook", at = { 1, 2, 3 } },
			},
			card = { verb = "Cook", steps = { "Slice" }, step = 1 },
			pass = { plates = {}, tickets = {} },
			mix = { drink = "Soju" },
			line = "SPOT ON",
		},
	})
	local job = v.job
	eq(#job.offers, 1)
	eq(job.card.verb, "Cook")
	assert(job.pass ~= nil, "job.pass ~= nil")
	eq(job.mix.drink, "Soju")
	eq(job.line, "SPOT ON")
	eq(R.state({ job = { card = { step = 1 } } }).job.card, nil, "a card without a verb is none")
end)

-- ---------------------------------------------------------------- the WORK panel
test("groups: Lit on shift, Rest OPEN, Unavailable FULL; taps by shift", function()
	local view = R.state({
		open = true,
		chips = {
			{ id = "Cook", state = WorkNames.State.Open },
			{ id = "Pass", state = WorkNames.State.Full },
			{ id = "Server", state = WorkNames.State.Open },
		},
		shift = { chip = "Server" },
	})
	local groups = R.groups(view)
	eq(#groups, 2, "Kitchen and Floor only")
	eq(groups[1].group, "Kitchen")
	eq(groups[1].word, T[P.Group .. "Kitchen"])
	local cook, pass = groups[1].chips[1], groups[1].chips[2]
	eq(cook.look, S.Rest)
	eq(cook.state, T.Open)
	eq(cook.tap, WorkClientNames.Tap.Switch, "an OPEN chip on another shift switches")
	eq(pass.look, S.Unavailable)
	eq(pass.state, T.Full)
	eq(pass.tap, nil, "a FULL chip takes no tap")
	local server = groups[2].chips[1]
	eq(server.look, S.Lit)
	eq(server.tap, nil, "the chip on shift takes no tap")
	local off = R.groups(R.state({ open = true, chips = { { id = "Cook", state = WorkNames.State.Open } } }))
	eq(off[1].chips[1].tap, WorkClientNames.Tap.ClockIn, "an OPEN chip off shift clocks in")
	eq(#R.groups(nil), 0)
end)

test("groups: a Line chip reads JOIN DJ LINE at rest and only clocks in, from any shift; LOCKED still wins", function()
	-- catches the claimed hall chip shown FULL (untappable), a tap that switches (clocking the player out of their shift
	-- to join), or a locked player offered the line past the UNLOCK row
	local function hall(view)
		for _, g in R.groups(view) do
			for _, c in g.chips do
				if c.id == "HallDj" then
					return c
				end
			end
		end
		return nil
	end
	local on = hall(R.state({
		open = true,
		chips = { { id = "HallDj", state = WorkNames.State.Line } },
		shift = { chip = "Server" },
	}))
	assert(on ~= nil, "the hall chip is shown")
	eq(on.state, T.JoinLine, "its word")
	eq(on.look, S.Rest, "at rest")
	eq(on.tap, WorkClientNames.Tap.ClockIn, "on another shift: ClockIn only")
	local off = hall(R.state({ open = true, chips = { { id = "HallDj", state = WorkNames.State.Line } } }))
	eq(off.tap, WorkClientNames.Tap.ClockIn, "off shift")
	local locked =
		hall(R.state({ open = true, chips = { { id = "HallDj", state = WorkNames.State.Line, lock = "Dj" } } }))
	eq(locked.state, T.Locked, "LOCKED")
	eq(locked.tap, nil, "no tap")
	local mine = hall(R.state({
		open = true,
		chips = { { id = "HallDj", state = WorkNames.State.Line } },
		shift = { chip = "HallDj" },
	}))
	eq(mine.look, S.Lit, "the DJ's own chip is lit")
	eq(mine.tap, nil, "and takes no tap")
end)

test("chipWord and the lines", function()
	eq(R.chipWord("Cook"), "COOK")
	eq(R.chipWord("Nobody"), nil)
	eq(R.line(R.state({ line = "A", job = { line = "B" } })), "B", "the job's line first")
	eq(R.line(R.state({ line = "A" })), "A")
	eq(R.lineNew("A", "A"), nil)
	eq(R.lineNew("A", "B"), "B")
	eq(R.lineNew(nil, nil), nil)
end)

test("panelWidth: the chips, the gaps and the padding", function()
	eq(R.panelWidth(100, 3), 300 + 2 * T.RowGap + 2 * T.PanelPadding)
end)

-- ---------------------------------------------------------------- the station prompts
test("offers: words, holds, points and signatures", function()
	local plain = { id = "Cook", verb = "Cook", at = { 1, 2, 3 } }
	eq(R.offerWord(plain), T[P.Verb .. "Cook"])
	local step = { id = "Step:T:1", verb = "Step", step = "Slice", at = { 1, 2, 3 } }
	eq(R.offerWord(step), T[P.Step .. "Slice"])
	eq(R.offerHold(step), 0, "a tap")
	eq(R.offerHold({ id = "a", verb = "Step", step = "Simmer", at = { 0, 0, 0 } }), T[P.Hold .. "Simmer"])
	eq(R.offerHold({ id = "a", verb = "Step", step = "Simmer", at = { 0, 0, 0 }, hold = 7 }), 7)
	eq(R.offerWord({ id = "x", verb = "Strange", at = { 0, 0, 0 } }), "STRANGE", "an unknown verb is its own words")
	local deliver = { id = "Deliver:T", verb = "Deliver", at = { 0, 0, 0 } }
	eq(R.offerWord(deliver), T.Deliver)
	eq(R.offerPoint(plain)[2], 2)
	assert(R.offerKey(plain) ~= R.offerKey(step), "R.offerKeyplain ~= R.offerKeystep")
end)

test("diff: add, change and remove by id", function()
	local a = { id = "A", verb = "Cook", at = { 1, 2, 3 } }
	local b = { id = "B", verb = "Run", at = { 4, 5, 6 } }
	local d = R.diff({}, { a, b, a })
	eq(#d.add, 2, "a repeated id is once")
	local shown = { A = R.offerKey(a), B = R.offerKey(b), C = "x" }
	eq(#R.diff(shown, { a, b }).add, 0)
	eq(R.diff(shown, { a, b }).remove[1], "C")
	local moved = { id = "A", verb = "Cook", at = { 9, 9, 9 } }
	eq(R.diff(shown, { moved, b }).change[1], moved)
	local two = R.diff({ Z = "x", Y = "x" }, {})
	eq(two.remove[1], "Y")
	eq(two.remove[2], "Z")
end)

test("tools: an offer keeps its tool and target; a targeted one loses its prompt and the card", function()
	local O = WorkNames.Offer
	local food = "Food:7"
	local v = R.state({
		shift = { chip = C.Chips[1].id },
		job = {
			offers = {
				{ id = "S", verb = O.Step, step = "Simmer", at = { 1, 2, 3 }, tool = "Ladle", target = food },
				{ id = "M", verb = O.Mix, at = { 1, 2, 3 }, tool = 5, target = "" },
			},
		},
	})
	local offers = v.job.offers
	eq(offers[1].tool, "Ladle")
	eq(offers[1].target, food)
	eq(offers[2].tool, nil, "a tool that is no word is none")
	eq(offers[2].target, nil, "an empty target is none")
	local kept = R.prompted(offers)
	eq(#kept, 1)
	eq(kept[1].id, "M")
	eq(R.stepTarget(v, "Simmer"), food)
	eq(R.stepTarget(v, "Steam"), nil, "another step has no target")
	eq(R.stepTarget(nil, "Simmer"), nil)
	eq(R.cardShown(v), true, "an untargeted offer keeps the card")
	local cook =
		R.state({ shift = { chip = C.Chips[1].id }, job = { offers = { offers[1] }, card = { verb = O.Cook } } })
	eq(R.cardShown(cook), false, "every offer targeted: the card hides")
	local pass =
		R.state({ shift = { chip = C.Chips[1].id }, job = { offers = {}, pass = { plates = {}, tickets = {} } } })
	eq(R.cardShown(pass), false, "a PASS card with no offer hides")
	local front = R.state({ shift = { chip = C.Chips[1].id }, job = { offers = {}, card = { verb = O.Cook } } })
	eq(R.cardShown(front), true, "no offer and no pass: the card stays")
	eq(R.cardShown(R.state({ job = { offers = {}, card = { verb = O.Cook } } })), false, "off shift: none")
end)

-- ---------------------------------------------------------------- the job card and the PASS card
test("dishWord and tableWord", function()
	eq(R.dishWord("Soju", items), "SOJU")
	eq(R.dishWord("MeatSet", items), T[P.Class .. "MeatSet"])
	eq(R.dishWord("Mystery", items), "MYSTERY")
	eq(R.dishWord(nil, items), nil)
	eq(R.tableWord(7), string.format(T.TableFormat, "7"))
	eq(R.tableWord("12"), string.format(T.TableFormat, "12"))
	eq(R.tableWord("Bar"), "Bar", "a key that is no number")
	eq(R.tableWord(nil), nil)
end)

test("card: the steps lit and dimmed by the step, the words, the look", function()
	local card = R.card({
		verb = "Cook",
		dish = "Soju",
		table = 4,
		steps = { "Slice", "Plate", "Brew" },
		step = 2,
		look = "Off",
	}, items)
	assert(card ~= nil, "card ~= nil")
	eq(card.title, T[P.Verb .. "Cook"])
	eq(card.dish, "SOJU")
	eq(card.table, string.format(T.TableFormat, "4"))
	eq(card.look, T[P.Look .. "Off"])
	eq(card.steps[1].look, S.Unavailable)
	eq(card.steps[2].look, S.Lit)
	eq(card.steps[3].look, S.Rest)
	eq(R.stepAt({ steps = { "Slice", "Plate" }, step = "Plate" }), 2, "a step by its name")
	eq(R.card(nil, items), nil)
	eq(R.card({ verb = "Cook", key = "Bar" }, items).table, "Bar", "the card's own key when no number")
end)

test("pass: plates lit by the pick, tickets called by the list or their own flag", function()
	local view = R.pass({
		plates = { { id = 1, dish = "Soju" }, { id = 2, dish = "Japchae" } },
		tickets = { { id = 5, dish = "Soju", table = 3 }, { id = 6, dish = "Japchae", key = "Bar", called = true } },
		called = { 5 },
	}, 2, items)
	assert(view ~= nil, "view ~= nil")
	eq(view.picked, 2)
	eq(view.plates[1].look, S.Rest)
	eq(view.plates[2].look, S.Lit)
	eq(view.tickets[1].called, true)
	eq(view.tickets[2].called, true)
	eq(view.tickets[2].table, "Bar")
	eq(
		R.pass({ plates = { { id = 1 } }, tickets = {} }, 9, items).picked,
		nil,
		"a picked plate that is gone is dropped"
	)
	eq(R.pass(nil, nil, items), nil)
end)

test("pick: a plate picks and unpicks, a ticket with a plate picked matches", function()
	local Pick = WorkClientNames.Pick
	local picked, match = R.pick(nil, Pick.Plate, 3)
	eq(picked, 3)
	eq(match, nil)
	picked, match = R.pick(3, Pick.Plate, 3)
	eq(picked, nil)
	picked, match = R.pick(3, Pick.Plate, 4)
	eq(picked, 4)
	picked, match = R.pick(3, Pick.Ticket, 9)
	eq(picked, nil)
	eq(match, 3)
	picked, match = R.pick(nil, Pick.Ticket, 9)
	eq(picked, nil)
	eq(match, nil, "a ticket with no plate picked matches nothing")
end)

-- ---------------------------------------------------------------- the mixer
test("taps: added up to MaxTaps, the last taken off", function()
	local taps = {}
	for _ = 1, T.MaxTaps + 2 do
		taps = R.tap(taps, "Soju")
		assert(#taps <= T.MaxTaps, "#taps <= T.MaxTaps")
	end
	eq(#taps, T.MaxTaps)
	eq(#R.untap(taps), T.MaxTaps - 1)
	eq(#R.untap({}), 0)
	eq(#R.tap({ "A" }, "B"), 2)
end)

test("recipe: a drink's taps and method as words", function()
	local words = R.recipe(C.Bar.Recipes, "Somaek")
	assert(words ~= nil, "words ~= nil")
	eq(words[1], T[P.Bar .. "Beer"])
	eq(words[2], T[P.Bar .. "Soju"])
	eq(words[3], T[P.Bar .. "Stir"])
	eq(R.recipe(C.Bar.Recipes, "NoSuchDrink"), nil)
	eq(R.recipe(C.Bar.Recipes, nil), nil)
end)

-- ---------------------------------------------------------------- the HOST panel and the DECKS panel
test("host: parties with their sizes and free tables", function()
	local host = R.host({
		open = true,
		pending = {
			{ id = "p1", party = "A PARTY", size = 4, tables = { { key = "T1", number = 12 }, "T2" } },
			{ id = 2, party = "B", tables = {} },
			{ party = "no id" },
		},
	})
	assert(host ~= nil, "host ~= nil")
	eq(host.open, true)
	eq(#host.parties, 2)
	eq(host.parties[1].size, string.format(T.SizeFormat, 4))
	eq(host.parties[1].tables[1].word, string.format(T.TableFormat, "12"))
	eq(host.parties[1].tables[2].word, "T2", "a bare key is its own words")
	eq(host.parties[2].size, nil)
	eq(R.host(nil), nil)
end)

test("deck: the view's fields kept, the rest left out", function()
	local deck = R.deck({
		zone = "Dj",
		track = "MusicDj",
		title = "A TITLE",
		start = 10,
		length = 200,
		list = { "MusicDj", 3, "Other" },
		titles = { MusicDj = "A TITLE", Other = 5 },
		next = "Other",
		pads = { Filter = 20, Echo = "x" },
		hypeAt = 30,
	})
	assert(deck ~= nil, "deck ~= nil")
	eq(deck.zone, "Dj")
	eq(#deck.list, 2)
	eq(deck.titles.MusicDj, "A TITLE")
	eq(deck.titles.Other, nil)
	eq(deck.pads.Filter, 20)
	eq(deck.pads.Echo, nil)
	eq(deck.hypeAt, 30)
	eq(deck.paused, nil)
	eq(R.deck(nil), nil)
end)

test("goal: the attribute's text is the pill's words, an empty or other value is none; no name is wired yet", function()
	eq(WorkGoal.words("CARRY 8 TRAYS"), "CARRY 8 TRAYS")
	eq(WorkGoal.words(""), nil)
	eq(WorkGoal.words(nil), nil)
	eq(WorkGoal.words(5), nil)
	eq(WorkGoal.attribute(GoalsNames), GoalsNames.Attr.Work)
end)

test("goal role: a goal for other roles than the shift's is not shown; no roles means any role", function()
	local tonight = GoalsConfig.Tonight
	local function rolesOf(id)
		local def = tonight[id]
		if def == nil then
			return nil
		end
		return def.roles or {}
	end
	local cookId, feedId = GoalsNames.Tonight.Cook, GoalsNames.Tonight.Feed
	local cookText = tonight[cookId].words .. "  1 / 6"
	eq(WorkGoal.shown(cookText, cookId, rolesOf, GoalsNames.Role.Cook), cookText)
	eq(WorkGoal.shown(cookText, cookId, rolesOf, GoalsNames.Role.Host), nil, "a Host shift hides the cook goal")
	eq(WorkGoal.shown(cookText, cookId, rolesOf, nil), nil, "no shift hides a role goal")
	local feedText = tonight[feedId].words .. "  0 / 1"
	eq(WorkGoal.shown(feedText, feedId, rolesOf, GoalsNames.Role.Cook), feedText, "no roles: any")
	eq(
		WorkGoal.shown("ANY WORDS  0 / 1", feedId, rolesOf, GoalsNames.Role.Cook),
		"ANY WORDS  0 / 1",
		"found by id, not words"
	)
	eq(WorkGoal.shown(cookText, "NoSuchId", rolesOf, GoalsNames.Role.Cook), nil, "an unknown id is not shown")
	eq(WorkGoal.shown(cookText, nil, rolesOf, GoalsNames.Role.Cook), nil, "no id")
	eq(WorkGoal.shown("", cookId, rolesOf, GoalsNames.Role.Cook), nil, "no goal")
	eq(WorkGoal.idAttribute(GoalsNames), GoalsNames.Attr.WorkId)
end)

test("goal role: a drink goal fits every bar chip, and every GoalsNames.Role is a WorkConfig chip id", function()
	local mix = GoalsConfig.Tonight[GoalsNames.Tonight.Mix]
	for _, r in { GoalsNames.Role.GlassBar, GoalsNames.Role.UmbraBar, GoalsNames.Role.Cart, GoalsNames.Role.EclipseBar } do
		assert(WorkGoal.forRole(mix.roles, r), r .. " mixes")
	end
	local ids = {}
	for _, chip in C.Chips do
		ids[chip.id] = true
	end
	for _, role in GoalsNames.Role do
		assert(ids[role], role .. " is not a chip id: the shift's chip no longer is the role id")
	end
end)

test("locks: a locked chip is LOCKED and tapless, the State's rows and rank are read", function()
	local raw = {
		open = true,
		chips = { { id = "Cook", state = WorkNames.State.Open, lock = "Chef" }, { id = 3 } },
		locks = {
			{ key = "Chef", moon = 1500, robux = 199, pass = true },
			{ key = "x" },
			{ key = "Dj", moon = 2500, robux = 299 },
		},
		shift = { chip = "Cook", since = 5, rank = "SENIOR" },
	}
	local v = R.state(raw)
	assert(v ~= nil)
	eq(#v.locks, 2, "the malformed row is left out")
	eq(v.locks[1].pass, true, "pass available")
	eq(v.locks[2].pass, false, "a pass field left out reads unavailable")
	eq(v.chips[1].lock, "Chef", "the chip's lock")
	eq(v.shift.rank, "SENIOR", "the rank")
	for _, g in R.groups(v) do
		for _, c in g.chips do
			eq(c.state, T.Locked, "reads LOCKED")
			eq(c.tap, nil, "no tap")
		end
	end
	eq(R.shiftWord(v), string.format(T.RankFormat, "SENIOR", R.chipWord("Cook")), "rank word before the role")
end)

-- the lock row's Kit words, as WorkHud passes them (the pass's name, MoonRules' price formats, Kit.MoonPanel's words)
local MoonRules = require("../client/MoonRules")
local function lockWords(key: string): WorkView.LockWords
	return {
		passName = Kit.Store.Passes[key].Name,
		price = function(n: number): string
			return MoonRules.price(n, Kit.MoonPanel)
		end,
		robux = function(n: number): string
			return MoonRules.robux(n, Kit.MoonPanel)
		end,
		number = function(n: number): string
			return MoonRules.number(n, Kit.MoonPanel.Thousands)
		end,
		confirm = Kit.MoonPanel.Confirm,
		cancel = Kit.MoonPanel.Cancel,
		guard = Kit.MoonPanel.ConfirmGuardSeconds,
	}
end
local DJ_LOCK = "Dj"
local function djView()
	local lock = Kit.Profile.RoleLocks[DJ_LOCK]
	return assert(R.state({
		open = true,
		chips = { { id = "HallDj", state = WorkNames.State.Line, lock = DJ_LOCK } },
		locks = { { key = DJ_LOCK, moon = lock.Moon, robux = Kit.Store.Passes[DJ_LOCK].Robux, pass = true } },
	}))
end

test("lockRow: every role lock has its role word, so the confirm can name the role", function()
	for key in Kit.Profile.RoleLocks do
		assert(type(T[P.Lock .. key]) == "string", "no Lock word " .. key)
	end
end)

test("lockRow: UNLOCK (Spend, its price) and the pass chip named by its pass, under JOIN DJ LINE (BC-DJ-21)", function()
	-- catches the pass chip reading PASS, the DJ lock headed by anything but the line chip's words, or UNLOCK untappable
	local v = djView()
	local m = R.lockRow(v, v.locks[1], { balance = 1e6, canBuy = true, confirming = false }, lockWords(DJ_LOCK))
	eq(m.heading, T.JoinLine, "the DJ lock's heading")
	eq(m.balance, nil, "no balance row with enough MOON")
	eq(m.unlock.word, T.Unlock, "UNLOCK")
	eq(m.unlock.state, MoonRules.price(Kit.Profile.RoleLocks[DJ_LOCK].Moon, Kit.MoonPanel), "its price")
	eq(m.unlock.tap, true, "UNLOCK takes a tap")
	local pass = assert(m.pass, "the pass chip shows")
	eq(pass.word, Kit.Store.Passes[DJ_LOCK].Name, "DJ PASS, the pass's own name")
	eq(pass.state, MoonRules.robux(Kit.Store.Passes[DJ_LOCK].Robux, Kit.MoonPanel), "its Robux price")
	eq(m.confirm, nil, "no confirm until asked")
end)

test("lockRow: UNLOCK asks first: the question names the role, PRICE, CONFIRM with the price and CANCEL", function()
	-- catches a MOON spend sent on the first tap (purchase integrity)
	local v = djView()
	local moon = Kit.Profile.RoleLocks[DJ_LOCK].Moon
	local m = R.lockRow(v, v.locks[1], { balance = moon, canBuy = true, confirming = true }, lockWords(DJ_LOCK))
	local c = assert(m.confirm, "the confirm shows while asked")
	eq(c.question, string.format(T.UnlockQuestion, T[P.Lock .. DJ_LOCK]), "UNLOCK THE DJ ROLE?")
	eq(c.priceLabel, T.Price, "PRICE")
	eq(c.price, MoonRules.price(moon, Kit.MoonPanel), "the price")
	eq(c.confirm, Kit.MoonPanel.Confirm, "CONFIRM")
	eq(c.cancel, Kit.MoonPanel.Cancel, "CANCEL")
	-- catches a double tap on UNLOCK landing its second tap on CONFIRM
	eq(c.ready, false, "CONFIRM takes no tap as it appears")
	local guard = Kit.MoonPanel.ConfirmGuardSeconds
	local later = R.lockRow(
		v,
		v.locks[1],
		{ balance = moon, canBuy = true, confirming = true, askedFor = guard },
		lockWords(DJ_LOCK)
	)
	eq(assert(later.confirm).ready, true, "CONFIRM takes a tap once the guard has passed")
end)

test("lockRow: short of the price, BALANCE shows and UNLOCK is NEED n MORE, unavailable, even while asked", function()
	-- catches a player short of MOON offered a spend the server refuses, or a confirm that outlives the balance
	local v = djView()
	local moon = Kit.Profile.RoleLocks[DJ_LOCK].Moon
	local short = math.floor(moon / 2)
	local have = moon - short
	local m = R.lockRow(v, v.locks[1], { balance = have, canBuy = true, confirming = true }, lockWords(DJ_LOCK))
	local b = assert(m.balance, "the balance row")
	eq(b.label, T.Balance, "BALANCE")
	eq(b.value, MoonRules.price(have, Kit.MoonPanel), "the balance")
	eq(m.unlock.word, string.format(T.NeedMore, MoonRules.number(short, Kit.MoonPanel.Thousands)), "NEED n MORE")
	eq(m.unlock.look, S.Unavailable, "unavailable")
	eq(m.unlock.tap, false, "no tap")
	eq(m.confirm, nil, "no confirm while short")
	local unknown = R.lockRow(v, v.locks[1], { balance = nil, canBuy = true, confirming = false }, lockWords(DJ_LOCK))
	eq(unknown.balance, nil, "no balance row before the profile says")
	eq(unknown.unlock.tap, true, "UNLOCK stays (the server checks)")
end)

test("lockRow: Robux purchases hidden by policy hide the pass chip; a pass with no Id is UNAVAILABLE", function()
	local v = djView()
	local hidden = R.lockRow(v, v.locks[1], { balance = 1e6, canBuy = false, confirming = false }, lockWords(DJ_LOCK))
	eq(hidden.pass, nil, "no pass chip by policy")
	eq(hidden.unlock.tap, true, "the MOON path stays")
	local row = table.clone(v.locks[1])
	row.pass = false
	local noId = R.lockRow(v, row, { balance = 1e6, canBuy = true, confirming = false }, lockWords(DJ_LOCK))
	eq(assert(noId.pass).state, T.PassUnavailable, "UNAVAILABLE")
	eq(assert(noId.pass).tap, false, "no tap")
end)

test(
	"groups: while barred from the line, the line chip reads BACK IN with the clock, unavailable, with no tap",
	function()
		-- catches a barred player offered JOIN DJ LINE (the server would refuse it)
		local clock = "14:20"
		local v = assert(R.state({ open = true, chips = { { id = "HallDj", state = WorkNames.State.Line } } }))
		local found = false
		for _, g in R.groups(v, clock) do
			for _, c in g.chips do
				if c.id == "HallDj" then
					found = true
					eq(c.state, string.format(T.BackIn, clock), "BACK IN 14:20")
					eq(c.look, S.Unavailable, "unavailable")
					eq(c.tap, nil, "no tap")
				end
			end
		end
		assert(found, "the hall chip is shown")
	end
)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("FAIL " .. table.concat(failed, ", "))
end
print("PASS work (" .. passed .. ")")
