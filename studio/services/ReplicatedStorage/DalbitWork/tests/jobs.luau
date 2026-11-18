-- Offline tests for the roles' jobs (JobRules) and the time clocks (WorkRules.clocks) (6c-design.md decisions 1-15). Plan.luau and Kit.luau are loaded in a shim
-- environment (as the profile tests'); WorkConfig.build derives the config from them. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitWork/tests/jobs.luau studio/build/Plan.luau kit
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The expected numbers
-- are worked by hand from the config's values as the tests read them.
local WorkRules = require("../WorkRules")
local JobRules = require("../JobRules")
local WorkConfig = require("../WorkConfig")
local WorkNames = require("../WorkNames")
local MenuData = require("../../DalbitFood/MenuData")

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
local Plan = modules.Plan
local Kit = load(kitSrc, "Kit")
local W = WorkConfig.build(Kit, Plan)
local N, F = Kit.Npc, Kit.Food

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

local function near(a: number, b: number, what: string?)
	if math.abs(a - b) > 1e-6 then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(b), tostring(a)), 2)
	end
end

local menu = {}
for _, item in MenuData.items do
	menu[item.key] = item.class
end

local function byId(list, id)
	for _, o in list do
		if o.id == id then
			return o
		end
	end
	return nil
end

-- ---------------------------------------------------------------- the clocks
test(
	"clocks: south of the main service door on the core's west face, west of the lower door on its north face",
	function()
		local L, C = Kit.Lifts, W.Clock
		local clocks = WorkRules.clocks(Plan, W, L.Floors, L.MAIN, L.LOWER)
		eq(#clocks, 2)
		local main, lower = clocks[1], clocks[2]
		eq(main.floor, L.MAIN)
		near(main.at[1], Plan.CORE[1] - C.Depth / 2, "half its depth off the west face")
		assert(main.at[2] + C.Width / 2 <= Plan.SVC_DOOR_MAIN[1] - C.Jamb + 1e-6, "clear of the door by the jamb")
		assert(main.at[2] - C.Width / 2 >= Plan.CORE[2], "on the core's face")
		near(main.at[3], Plan.Z_MAIN + C.Mount)
		eq(main.face[1], -1, "the main clock faces west")
		eq(lower.floor, L.LOWER)
		near(lower.at[2], Plan.CORE[4] + C.Depth / 2, "half its depth off the north face")
		assert(lower.at[1] + C.Width / 2 <= Plan.SVC_DOOR_LOWER[1] - C.Jamb + 1e-6, "clear of the door by the jamb")
		assert(lower.at[1] - C.Width / 2 >= Plan.CORE[1], "on the core's face")
		near(lower.at[3], Plan.Z_LOWER + C.Mount)
		eq(lower.face[2], 1, "the lower clock faces north")
		assert(C.Depth < Plan.CLEAR_AISLE / 2, "shallower than any aisle's slack")
	end
)

-- ---------------------------------------------------------------- the press
test("skip: only an open job of the kind, not waiting, of the ticket asked for, at a place", function()
	local carry = { kind = "Carry", ticket = 4 }
	eq(JobRules.skip(WorkNames.Kind.Carry)(carry), false)
	eq(JobRules.skip(WorkNames.Kind.Cook)(carry), true, "another kind")
	eq(JobRules.skip(WorkNames.Kind.Carry)({ kind = "Carry", ticket = 4, waiting = true }), true, "still riding")
	eq(JobRules.skip("Carry", { ticket = 5 })(carry), true, "another ticket")
	eq(JobRules.skip("Carry", { ticket = 4 })(carry), false)
	eq(
		JobRules.skip("Carry", {
			can = function()
				return false
			end,
		})(carry),
		true,
		"no place for its table"
	)
end)

-- ---------------------------------------------------------------- the prompts
local AT = {
	rail = "rail",
	lift = "lift",
	pickup = "pickup",
	bar = "bar",
	desk = "desk",
	table = "table",
	station = function(key)
		return "station:" .. key
	end,
}

test("offers: free hands show the chip's verbs where a job is open; MIX and GREET always", function()
	local cook = JobRules.offers({ verbs = { Cook = true }, open = { Cook = true }, at = AT }, W)
	eq(#cook, 1)
	eq(cook[1].verb, "Cook")
	eq(cook[1].at, "rail")
	eq(#JobRules.offers({ verbs = { Cook = true }, open = {}, at = AT }, W), 0, "nothing on the rail")
	local pass = JobRules.offers({ verbs = { Plate = true, Run = true }, open = { Lift = true }, at = AT }, W)
	eq(#pass, 1)
	eq(pass[1].id, "Run")
	eq(pass[1].at, "lift")
	local runner =
		JobRules.offers({ verbs = { Run = true, Carry = true }, open = { Carry = true }, glow = true, at = AT }, W)
	eq(#runner, 1)
	eq(runner[1].verb, "Carry")
	eq(runner[1].glow, true, "a called tray")
	local bar = JobRules.offers({ verbs = { Mix = true, Carry = true }, open = {}, at = AT }, W)
	eq(#bar, 1, "free mixing with no lane")
	eq(bar[1].at, "bar")
	local host = JobRules.offers({ verbs = { Greet = true, Seat = true }, open = {}, at = AT }, W)
	eq(#host, 1)
	eq(host[1].verb, "Greet")
	local nowhere = JobRules.offers({ verbs = { Mix = true }, open = {}, at = { bar = nil } }, W)
	eq(#nowhere, 0, "no place, no prompt")
end)

test("offers: a job in hand shows its next step only", function()
	local job = { kind = "Cook", ticket = 7 }
	local progress = JobRules.newCook("Stew")
	local s = { verbs = { Cook = true }, open = { Cook = true }, job = job, cook = progress, at = AT }
	local o = JobRules.offers(s, W)
	eq(#o, 1)
	eq(o[1].verb, "Step")
	eq(o[1].step, "Add")
	eq(o[1].at, "station:Range")
	eq(o[1].hold, nil, "a tap")
	JobRules.step(progress, "Add", W)
	o = JobRules.offers(s, W)
	eq(o[1].step, "Simmer")
	eq(o[1].hold, W.Cook.Holds.Simmer, "SIMMER is a hold")
	assert(o[1].id ~= "Step:7:1", "a new step is a new prompt")
	local carry = JobRules.offers(
		{ verbs = { Carry = true }, open = { Carry = true }, job = { kind = "Carry", ticket = 3 }, at = AT },
		W
	)
	eq(#carry, 1)
	eq(carry[1].verb, "Deliver")
	eq(carry[1].at, "table")
	local mix = JobRules.offers({ verbs = { Mix = true }, job = { kind = "Plate", ticket = 2 }, at = AT }, W)
	eq(mix[1].verb, "Mix", "the mixer opens again at the bar")
end)

test("isNext: only the current step, and it advances nothing", function()
	local progress = JobRules.newCook("Stew")
	eq(JobRules.isNext(progress, "Add", W), true)
	eq(JobRules.isNext(progress, "Simmer", W), false, "a later step is not next")
	eq(progress.i, 1, "asking advances nothing")
	JobRules.step(progress, "Add", W)
	eq(JobRules.isNext(progress, "Add", W), false)
	eq(JobRules.isNext(progress, "Simmer", W), true)
end)

-- ---------------------------------------------------------------- the cards
test("card: the cook's dish and steps; the tray's table; the drink and its look", function()
	local ticket = { id = 7, key = "G12", items = { Stew = 1 }, payload = { basket = { KimchiJjigae = 1 } } }
	local progress = JobRules.newCook("Stew")
	local c = JobRules.card({ kind = "Cook", ticket = 7 }, ticket, progress, menu, W, 12)
	eq(c.verb, "Cook")
	eq(c.dish, "KimchiJjigae")
	eq(#c.steps, 3)
	eq(c.step, 1)
	eq(c.table, 12)
	eq(c.key, "G12")
	local carry = JobRules.card(
		{ kind = "Carry" },
		{ id = 1, key = {}, items = { MeatSet = 1 } },
		nil,
		menu,
		W,
		nil,
		{ called = true }
	)
	eq(carry.verb, "Carry")
	eq(carry.dish, "MeatSet", "an NPC party's: its class")
	eq(carry.key, nil, "a seat group's key is no table key")
	eq(carry.called, true)
	local drink = JobRules.card(
		{ kind = "Plate" },
		{ id = 2, items = { Drink = 1 }, payload = { basket = { Halo = 1, Japchae = 1 } } },
		nil,
		menu,
		W,
		3,
		{ look = W.Bar.Looks.Cloudy }
	)
	eq(drink.verb, "Mix")
	eq(drink.dish, "Halo", "the drink, not the first item")
	eq(drink.look, W.Bar.Looks.Cloudy)
	eq(JobRules.card(nil), nil)
end)

test("passCard: every Ready ticket as a plate, shuffled, and on the rail in order with its table", function()
	local ready = {
		{ id = 3, key = "A", items = { Drink = 1 } },
		{ id = 5, key = "B", items = { Plate = 1 }, payload = { basket = { Japchae = 1 } } },
		{ id = 8, key = {}, items = { Stew = 1 } },
	}
	local numbers = { A = 4, B = 9 }
	local card = JobRules.passCard(ready, menu, 1, function(key)
		return numbers[key]
	end, 5, { 3 })
	eq(#card.plates, 3)
	eq(#card.tickets, 3)
	eq(card.tickets[1].id, 3, "the rail keeps its order")
	eq(card.tickets[1].table, 4)
	eq(card.tickets[3].table, nil)
	eq(byId(card.plates, 5).dish, "Japchae")
	eq(card.tickets[2].dish, "Japchae", "a ticket names its dish, as its plate")
	eq(card.picked, 5)
	eq(card.called[1], 3)
	eq(card.tickets[1].player, false, "a party's ticket has no moon")
end)

test("passCard: a ticket for a player's table carries the moon flag (the PASS card draws a moon glyph)", function()
	local ready =
		{ { id = 3, key = "A", items = { Drink = 1 }, isPlayer = true }, { id = 4, key = "B", items = { Drink = 1 } } }
	local card = JobRules.passCard(ready, menu, 1, function()
		return 1
	end, nil, {})
	eq(card.tickets[1].player, true, "a player's ticket")
	eq(card.tickets[2].player, false, "a party's ticket")
end)

test("named: free mixing names the recipe the taps make", function()
	local key, look = JobRules.named({ "Beer", "Soju" }, "Stir", W)
	eq(key, "Somaek")
	eq(look, W.Bar.Looks.Right)
	key, look = JobRules.named({ "Soju" }, "Shake", W)
	eq(key, "Soju")
	eq(look, W.Bar.Looks.Cloudy)
	eq((JobRules.named({ "Cream", "Charcoal" }, "Pour", W)), nil, "no recipe")
end)

-- ---------------------------------------------------------------- GRILL FOR GUESTS
local OfferNames = WorkNames.Offer
local function grillOffers(verbs, job, grill)
	return JobRules.offers({ verbs = verbs, job = job, open = {}, at = {}, grill = grill }, W)
end
local function verbsOf(offers)
	local out = {}
	for _, o in offers do
		table.insert(out, o.verb)
	end
	return table.concat(out, ",")
end
local GRILL_TABLES = { { key = "T1", at = "a", start = true }, { key = "T2", at = "b", start = false } }

test("offers: GRILL at a table where a visit may start, only with the Grill verb and no job", function()
	-- catches GRILL offered to a chip without the verb, at a table that may not start, or while holding a job
	local out = grillOffers({ [WorkNames.Verb.Grill] = true }, nil, { tables = GRILL_TABLES })
	eq(#out, 1, "one table may start")
	eq(out[1].verb, OfferNames.Grill)
	eq(out[1].key, "T1")
	eq(out[1].id, string.format(WorkNames.OfferId.Grill, "T1"))
	eq(#grillOffers({}, nil, { tables = GRILL_TABLES }), 0, "no Grill verb")
	eq(
		#grillOffers({ [WorkNames.Verb.Grill] = true }, { kind = WorkNames.Kind.Cook }, { tables = GRILL_TABLES }),
		0,
		"a job in hand"
	)
end)

test("offers: a held visit shows TAKE as can says and DONE only after an act; there is no TURN", function()
	-- catches TAKE shown against can, DONE shown before the player has taken, any at another kind's job, or TURN coming
	-- back (brief 74 item 34: nothing is turned)
	local job = { kind = WorkNames.Kind.GrillFor }
	local held = { key = "T1", at = "a", take = false, acted = false }
	eq(verbsOf(grillOffers({ [WorkNames.Verb.Grill] = true }, job, { tables = {}, held = held })), "")
	held = { key = "T1", at = "a", take = true, acted = true }
	eq(
		verbsOf(grillOffers({ [WorkNames.Verb.Grill] = true }, job, { tables = {}, held = held })),
		OfferNames.Take .. "," .. OfferNames.GrillDone
	)
	eq(rawget(WorkNames.Offer, "Turn"), nil, "no Turn offer")
	eq(#grillOffers({ [WorkNames.Verb.Grill] = true }, { kind = WorkNames.Kind.Cook }, { tables = {}, held = held }), 0)
end)

test("card: a held GrillFor reads the Grill verb with its table number and DONE once acted", function()
	-- catches the card reading the raw kind, losing the table number or never flagging DONE
	local card = JobRules.card({ kind = WorkNames.Kind.GrillFor }, nil, nil, {}, W, 12, { done = true })
	eq(card.verb, WorkNames.Verb.Grill)
	eq(card.table, 12)
	eq(card.done, true)
	eq(W.Verbs[WorkNames.Verb.Grill].word, "GRILL FOR GUESTS")
end)

test("config: the Grill verb is on the cook and the three floor chips only", function()
	-- catches the verb missing from a chip the design names, or given to a bar or front chip
	local has = {}
	for _, chip in W.Chips do
		if table.find(chip.jobs, WorkNames.Verb.Grill) ~= nil then
			has[chip.id] = true
		end
	end
	eq(has.Cook and has.Server and has.LowerServer and has.Runner, true)
	local n = 0
	for _ in has do
		n += 1
	end
	eq(n, 4, "only those four")
	eq(W.Verbs[WorkNames.Verb.Grill].kind, WorkNames.Kind.GrillFor)
	eq(W.OfferWords[OfferNames.GrillDone], "DONE")
end)

-- ---------------------------------------------------------------- the tools (brief 61 item 88)
local Gear = require("../WorkGearNames")
local GearRules = require("../WorkGearRules")
local T, Target, key = Gear.Tool, Gear.Target, GearRules.targetKey

local function byOfferId(offers, id)
	for _, o in offers do
		if o.id == id then
			return o
		end
	end
	return nil
end

test("tools: COOK on any slip with any tool; a step on its dish with its method's tool", function()
	-- catches a COOK that names a tool (any kitchen tool takes a slip) or a step whose tool ignores its method
	local cook = JobRules.offers({ verbs = { Cook = true }, open = { Cook = true }, at = AT }, W)
	eq(cook[1].target, key(Target.Slip))
	eq(cook[1].tool, nil, "any work tool")
	local meat = JobRules.offers(
		{ verbs = { Cook = true }, job = { kind = "Cook", ticket = 7 }, cook = JobRules.newCook("Meat"), at = AT },
		W
	)
	eq(meat[1].target, key(Target.Food, "7"))
	eq(meat[1].tool, T.Knife, "SLICE is the knife's")
	local stew = JobRules.newCook("Stew")
	JobRules.step(stew, "Add", W)
	local simmer =
		JobRules.offers({ verbs = { Cook = true }, job = { kind = "Cook", ticket = 7 }, cook = stew, at = AT }, W)
	eq(simmer[1].tool, T.Ladle, "SIMMER, a hold, is the ladle's")
	eq(simmer[1].hold, W.Cook.Holds.Simmer)
end)

test("tools: RUN is TRAY on each matched tray at the pass, then TRAY on the lift's rack", function()
	-- catches one RUN for many trays (the press would not know which ticket) or a held Lift with no way to load it
	local first = JobRules.offers({ verbs = { Run = true }, open = { Lift = true }, runTickets = { 4, 9 }, at = AT }, W)
	eq(#first, 2)
	local nine = byOfferId(first, key(Target.PassTray, "9"))
	assert(nine ~= nil, "a RUN for ticket 9")
	eq(nine.verb, "Run")
	eq(nine.ticket, 9)
	eq(nine.tool, T.Tray)
	eq(nine.target, nine.id)
	eq(nine.at, "rail", "at the pass")
	local load = JobRules.offers({ verbs = { Run = true }, job = { kind = "Lift", ticket = 9 }, at = AT }, W)
	eq(#load, 1)
	eq(load[1].verb, "Run")
	eq(load[1].target, key(Target.LiftRack))
	eq(load[1].tool, T.Tray)
	eq(load[1].ticket, 9)
	eq(load[1].at, "lift")
	local old = JobRules.offers({ verbs = { Run = true }, open = { Lift = true }, at = AT }, W)
	eq(old[1].target, nil, "no tickets given: today's RUN, untargeted")
end)

test("tools: TAKE TRAY at the pass or the rack with the TRAY; a bar lane's keeps its prompt", function()
	-- catches a lower tray offered at the pass, or a bar's drink forced onto the TRAY before slice 2
	local both = JobRules.offers({
		verbs = { Carry = true },
		open = { Carry = true },
		carry = { pass = true, rack = true, prompt = true },
		glow = true,
		at = AT,
	}, W)
	eq(#both, 3)
	local pass, rack = byOfferId(both, key(Target.PassTray)), byOfferId(both, key(Target.LiftRack))
	assert(pass ~= nil and rack ~= nil, "a pass and a rack offer")
	eq(pass.tool, T.Tray)
	eq(rack.target, key(Target.LiftRack))
	eq(rack.glow, true)
	local prompt = byOfferId(both, "Carry")
	assert(prompt ~= nil, "the untargeted prompt")
	eq(prompt.target, nil)
	eq(prompt.tool, nil)
	eq(JobRules.carryFrom({ id = 1, lift = true, lane = F.Kitchen.Zone }, F.Kitchen.Zone), Target.LiftRack)
	eq(JobRules.carryFrom({ id = 1, lift = false, lane = F.Kitchen.Zone }, F.Kitchen.Zone), Target.PassTray)
	eq(JobRules.carryFrom({ id = 1, lift = false, lane = "SomeBar" }, F.Kitchen.Zone), nil, "a bar lane's")
end)

test("handTickets: the tray hand carries a kitchen or lift Carry and a Lift, never a bar lane's Carry", function()
	-- catches a bar-lane Carry filling a drink tray into a hand an earlier kitchen Carry registered (JOB-R1-2)
	local zone = F.Kitchen.Zone
	local pass, rack, bar = { id = 4, lane = zone }, { id = 5, lift = true, lane = zone }, { id = 6, lane = "SomeBar" }
	local function hand(kind: string, t: any): (number?, boolean)
		local ids, lift = JobRules.handTickets(kind, t, zone)
		eq(#ids <= 1, true, "at most one ticket")
		return ids[1], lift
	end
	local id, lift = hand(WorkNames.Kind.Carry, pass)
	eq(id, 4, "the pass's tray")
	eq(lift, false)
	id, lift = hand(WorkNames.Kind.Carry, rack)
	eq(id, 5, "the rack's tray")
	eq(lift, false, "a Carry is never the Lift's hand")
	id, lift = hand(WorkNames.Kind.Lift, rack)
	eq(id, 5, "the Lift's tray")
	eq(lift, true)
	id = hand(WorkNames.Kind.Carry, bar)
	eq(id, nil, "a bar lane's Carry has no tray in hand")
	id = hand(WorkNames.Kind.Carry, nil)
	eq(id, nil, "a ticket gone from the kitchen")
	id = hand(WorkNames.Kind.Cook, pass)
	eq(id, nil, "a Cook holds no tray")
end)

test("tools: DELIVER is TRAY on its table; an unconverted verb names no tool or target", function()
	-- catches a delivery any table takes when the ticket has a table, or MIX losing its prompt
	local d = JobRules.offers({
		verbs = { Carry = true },
		job = { kind = "Carry", ticket = 3 },
		tableKey = "G12",
		heldFrom = Target.PassTray,
		at = AT,
	}, W)
	eq(d[1].verb, "Deliver")
	eq(d[1].target, key(Target.Table, "G12"))
	eq(d[1].tool, T.Tray)
	eq(d[1].ticket, 3)
	local party = JobRules.offers(
		{ verbs = { Carry = true }, job = { kind = "Carry", ticket = 3 }, heldFrom = Target.LiftRack, at = AT },
		W
	)
	eq(party[1].target, key(Target.Table), "a party with no table key: any table")
	local bar = JobRules.offers({ verbs = { Carry = true }, job = { kind = "Carry", ticket = 3 }, at = AT }, W)
	eq(bar[1].verb, "Deliver")
	eq(bar[1].target, nil, "a bar lane's drink keeps its prompt")
	eq(bar[1].tool, nil)
	for _, o in JobRules.offers({ verbs = { Mix = true, Greet = true }, open = {}, at = AT }, W) do
		eq(o.tool, nil, o.verb)
		eq(o.target, nil, o.verb)
	end
end)

test("plates: one seed gives one order, whoever asks", function()
	-- catches a per-player shuffle (two PASS workers would see two passes)
	local ready = { { id = 3 }, { id = 5 }, { id = 8 }, { id = 11 } }
	local a, b = JobRules.plates(ready, 42), JobRules.plates(ready, 42)
	eq(table.concat(a, ","), table.concat(b, ","))
end)

-- ---------------------------------------------------------------- cover and the gap
test("stalled: the cover's job is one only held entries could take", function()
	local JR, K = N.JobRoles, F.Kitchen
	eq(WorkRules.stalled(N.Staff, {}, "Cook", K.Zone, JR, K), false, "the cooks are in")
	eq(WorkRules.stalled(N.Staff, { CookA = true }, "Cook", K.Zone, JR, K), false, "one cook still in")
	eq(WorkRules.stalled(N.Staff, { CookA = true, CookB = true }, "Cook", K.Zone, JR, K), true, "both cooks held")
	eq(
		WorkRules.stalled(N.Staff, { CookA = true, CookB = true }, "Cook", "Nowhere", JR, K),
		false,
		"a zone no entry works is never the cover's"
	)
end)

test("gap: a repeat inside the gap is dropped, per key", function()
	local last = {}
	local gap = W.Client.RequestGap
	eq(WorkRules.gap(last, "Do:Cook", 10, gap), true)
	eq(WorkRules.gap(last, "Do:Cook", 10 + gap / 2, gap), false, "a tap's repeat")
	eq(WorkRules.gap(last, "Do:Carry", 10 + gap / 2, gap), true, "another verb")
	eq(WorkRules.gap(last, "Do:Cook", 10 + gap, gap), true)
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("jobs tests failed: " .. table.concat(failed, ", "))
end
