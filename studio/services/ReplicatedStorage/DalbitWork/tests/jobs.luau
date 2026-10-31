-- Offline tests for the WORK server's pure helpers (phase 6c2): the time clocks' places, the pickups and counters a
-- station prompt stands at, the press's skip, the station prompts, the job and PASS cards (JobRules), the cover's
-- condition and the request gap (WorkRules), on the real Kit.Work, Kit.Npc, Kit.Food, Plan and the menu
-- (ReplicatedStorage.DalbitFood.MenuData), with HouseRules.post for the posts as the house uses it. Plan.luau and
-- Kit.luau are passed in as source text and loaded in a shim environment (as tests/work.luau). Run from the repo root:
--     luau studio/services/ReplicatedStorage/DalbitWork/tests/jobs.luau -a "$(cat studio/build/Plan.luau)" "$(cat studio/build/Kit.luau)"
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local WorkRules = require("../WorkRules")
local JobRules = require("../JobRules")
local MenuData = require("../../DalbitFood/MenuData")
local HouseRules = require("../../../../npc/HouseRules")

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
local W, N, F = Kit.Work, Kit.Npc, Kit.Food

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
test("clocks: south of the main service door on the core's west face, west of the lower door on its north face", function()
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
end)

-- ---------------------------------------------------------------- places
test("places: the pickups as the house's servers use them; the counters' edges", function()
	local gap = N.AisleGap
	local p = JobRules.places(Plan, HouseRules.post, gap)
	near(p.Pass[2], Plan.KITCHEN_PASS[4] + gap, "the pass's dining side")
	near(p.Pass[1], (Plan.KITCHEN_PASS[1] + Plan.KITCHEN_PASS[3]) / 2)
	near(p.ServiceLift[2], Plan.CORE[4] + gap, "in front of the lower service door")
	near(p.ServiceLift[1], (Plan.SVC_DOOR_LOWER[1] + Plan.SVC_DOOR_LOWER[2]) / 2)
	near(p.LiftLoad[1], Plan.CORE[1] - gap, "the kitchen side of the core")
	near(p.LiftLoad[2], (Plan.SVC_DOOR_MAIN[1] + Plan.SVC_DOOR_MAIN[2]) / 2)
	local desk = JobRules.counter(Plan, W.Posts.HostDesk, HouseRules.post, N.CounterGap)
	assert(desk, "the host desk")
	near(desk[2], Plan.HOST_DESK[2], "the desk's south edge")
	for name, spec in W.Posts do
		local at = JobRules.counter(Plan, spec, HouseRules.post, N.CounterGap)
		if spec.rect then
			assert(at, name .. ": a counter Plan has")
		end
	end
	for _, e in N.Staff do
		if e.role == F.Kitchen.Bar.Role or e.role == "Host" then
			assert(W.Posts[e.post], e.name .. ": no Kit.Work.Posts entry for its post " .. e.post)
		end
	end
end)

-- ---------------------------------------------------------------- the press
test("skip: only an open job of the kind, not waiting, of the ticket asked for, at a place", function()
	local carry = { kind = "Carry", ticket = 4 }
	eq(JobRules.skip("Carry")(carry), false)
	eq(JobRules.skip("Cook")(carry), true, "another kind")
	eq(JobRules.skip("Carry")({ kind = "Carry", ticket = 4, waiting = true }), true, "still riding")
	eq(JobRules.skip("Carry", { ticket = 5 })(carry), true, "another ticket")
	eq(JobRules.skip("Carry", { ticket = 4 })(carry), false)
	eq(JobRules.skip("Carry", { can = function()
		return false
	end })(carry), true, "no place for its table")
end)

-- ---------------------------------------------------------------- the prompts
local AT = { rail = "rail", lift = "lift", pickup = "pickup", bar = "bar", desk = "desk", table = "table",
	station = function(key)
		return "station:" .. key
	end }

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
	local runner = JobRules.offers({ verbs = { Run = true, Carry = true }, open = { Carry = true }, glow = true, at = AT }, W)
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
	local carry = JobRules.offers({ verbs = { Carry = true }, open = { Carry = true }, job = { kind = "Carry", ticket = 3 },
		at = AT }, W)
	eq(#carry, 1)
	eq(carry[1].verb, "Deliver")
	eq(carry[1].at, "table")
	local mix = JobRules.offers({ verbs = { Mix = true }, job = { kind = "Plate", ticket = 2 }, at = AT }, W)
	eq(mix[1].verb, "Mix", "the mixer opens again at the bar")
end)

-- ---------------------------------------------------------------- the cards
test("card: the cook's dish and steps; the tray's table; the drink and its look", function()
	local ticket = { id = 7, key = "G12", items = { Stew = 1 }, payload = { basket = { KimchiJjigae = 1 } } }
	local progress = JobRules.newCook("Stew")
	local c = JobRules.card({ kind = "Cook", ticket = 7 }, ticket, progress, menu, W, F, 12)
	eq(c.verb, "Cook")
	eq(c.dish, "KimchiJjigae")
	eq(#c.steps, 3)
	eq(c.step, 1)
	eq(c.table, 12)
	eq(c.key, "G12")
	local carry = JobRules.card({ kind = "Carry" }, { id = 1, key = {}, items = { MeatSet = 1 } }, nil, menu, W, F, nil,
		{ called = true })
	eq(carry.verb, "Carry")
	eq(carry.dish, "MeatSet", "an NPC party's: its class")
	eq(carry.key, nil, "a seat group's key is no table key")
	eq(carry.called, true)
	local drink = JobRules.card({ kind = "Plate" }, { id = 2, items = { Drink = 1 },
		payload = { basket = { Halo = 1, Japchae = 1 } } }, nil, menu, W, F, 3, { look = W.Bar.Looks.Cloudy })
	eq(drink.verb, "Mix")
	eq(drink.dish, "Halo", "the drink, not the first item")
	eq(drink.look, W.Bar.Looks.Cloudy)
	eq(JobRules.card(nil), nil)
end)

test("passCard: every Ready ticket as a plate, shuffled, and on the rail in order with its table", function()
	local ready = { { id = 3, key = "A", items = { Drink = 1 } }, { id = 5, key = "B", items = { Plate = 1 },
		payload = { basket = { Japchae = 1 } } }, { id = 8, key = {}, items = { Stew = 1 } } }
	local numbers = { A = 4, B = 9 }
	local card = JobRules.passCard(ready, menu, F, 1, function(key)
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

-- ---------------------------------------------------------------- cover and the gap
test("stalled: the cover's job is one only held entries could take", function()
	local JR, K = N.JobRoles, F.Kitchen
	eq(WorkRules.stalled(N.Staff, {}, "Cook", K.Zone, JR, K), false, "the cooks are in")
	eq(WorkRules.stalled(N.Staff, { CookA = true }, "Cook", K.Zone, JR, K), false, "one cook still in")
	eq(WorkRules.stalled(N.Staff, { CookA = true, CookB = true }, "Cook", K.Zone, JR, K), true, "both cooks held")
	eq(WorkRules.stalled(N.Staff, { CookA = true, CookB = true }, "Cook", "Nowhere", JR, K), false,
		"a zone no entry works is never the cover's")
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
