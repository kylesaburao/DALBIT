--!strict
-- Offline tests for THE LINE's seam on a player's Cook job (LineHooks) and its pure helpers (LinePress). Run from the repo root:
--     luau studio/services/ServerScriptService/DalbitWork/tests/linehooks.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. JobPress and Jobs need
-- the Roblox runtime (instance requires), so the wiring that calls these is checked in Studio; what they decide is here.
local LineHooks = require("../LineHooks")
local LinePress = require("../LinePress")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

local player = {} :: any
local INFO = { ticket = 7, method = "Fry", dish = "Dish" }
local STEP_VERB, OTHER_VERB = "S", "C" -- stand-in offer verbs

test("unbound: forwards do nothing, step allows, finished gives no mark", function()
	-- catches a forward that errors or refuses a step with no Line bound (the Cook must behave as before)
	LineHooks.began(player, INFO, 1)
	LineHooks.holdBegan(player, "Flip", 1)
	LineHooks.holdEnded(player, 1)
	LineHooks.stopped(player)
	eq(LineHooks.step(player, "Flip", 1), true)
	eq(LineHooks.finished(player, 7), nil)
end)

test("bound handlers hear each forward with its arguments", function()
	-- catches a forward that drops or reorders an argument
	local log: { string } = {}
	local unbind = LineHooks.bind({
		began = function(p, info, at)
			table.insert(log, `began {info.ticket} {info.method} {info.dish} {at}`)
			eq(p, player)
		end,
		holdBegan = function(_, step, at)
			table.insert(log, `hold {step} {at}`)
		end,
		holdEnded = function(_, at)
			table.insert(log, `ended {at}`)
		end,
		step = function(_, step, at)
			table.insert(log, `step {step} {at}`)
			return step ~= "Flip"
		end,
		finished = function(_, ticket)
			return `mark{ticket}`
		end,
		stopped = function()
			table.insert(log, "stopped")
		end,
	})
	LineHooks.began(player, INFO, 5)
	LineHooks.holdBegan(player, "Flip", 6)
	LineHooks.holdEnded(player, 6.5)
	eq(LineHooks.step(player, "Flip", 7), false, "refused")
	eq(LineHooks.step(player, "Plate", 8), true, "allowed")
	eq(LineHooks.finished(player, 7), "mark7")
	LineHooks.stopped(player)
	unbind()
	eq(table.concat(log, "|"), "began 7 Fry Dish 5|hold Flip 6|ended 6.5|step Flip 7|step Plate 8|stopped")
end)

test("a partial binding leaves the other forwards unbound", function()
	-- catches a nil handler being called
	local unbind = LineHooks.bind({ stopped = function() end })
	LineHooks.began(player, INFO, 1)
	LineHooks.holdEnded(player, 1)
	eq(LineHooks.step(player, "Flip", 1), true)
	eq(LineHooks.finished(player, 7), nil)
	unbind()
end)

test("unbind clears only its own binding", function()
	-- catches a stale unbind removing a newer binding, and unbind not clearing
	local first = LineHooks.bind({
		step = function()
			return false
		end,
	})
	eq(LineHooks.step(player, "Flip", 1), false)
	local second = LineHooks.bind({
		step = function()
			return false
		end,
	})
	first()
	eq(LineHooks.step(player, "Flip", 1), false, "second still bound after first's unbind")
	second()
	eq(LineHooks.step(player, "Flip", 1), true, "unbound")
end)

test("LinePress.stamp writes the mark; a ticket with no payload (an NPC party's) gets one", function()
	-- catches the mark missing from the payload, an NPC party's dish left unmarked, a non-table payload replaced, or a
	-- payload made when no mark is given
	local payload: { [string]: unknown } = {}
	local ticket = { id = 7, payload = payload :: unknown }
	local party = { id = 8, payload = nil :: unknown }
	LinePress.stamp(player, ticket, "k")
	LinePress.stamp(player, party, "k")
	eq(payload.k, nil, "no handler")
	eq(party.payload, nil, "no handler, no payload made")
	local unbind = LineHooks.bind({
		finished = function()
			return "Perfect"
		end,
	})
	LinePress.stamp(player, ticket, "k")
	eq(payload.k, "Perfect")
	LinePress.stamp(player, party, "k")
	eq(type(party.payload), "table", "a party's ticket gets a payload")
	eq((party.payload :: { [string]: unknown }).k, "Perfect", "holding the mark")
	local odd = { id = 9, payload = "not a table" :: unknown }
	LinePress.stamp(player, odd, "k")
	eq(odd.payload, "not a table", "a non-table payload is left alone")
	unbind()
end)

local offers: { LinePress.StepOffer } = {
	{ id = "Step:1:Fry", verb = STEP_VERB, step = "Fry", at = nil },
	{ id = "Cook:1", verb = OTHER_VERB, step = nil, at = nil },
	{ id = "Step:2:Flip", verb = STEP_VERB, step = nil, at = nil },
}
local function reach(ok: boolean)
	return function()
		return ok
	end
end

test("LinePress.holdStep names the current Step offer's step, in reach", function()
	-- catches a hold accepted for a wrong offer, a non-Step verb, an offer with no step or out of reach
	eq(LinePress.holdStep(offers, STEP_VERB, "Step:1:Fry", STEP_VERB, reach(true)), "Fry")
	eq(LinePress.holdStep(offers, STEP_VERB, "Step:9:Fry", STEP_VERB, reach(true)), nil, "wrong offer id")
	eq(LinePress.holdStep(offers, OTHER_VERB, "Cook:1", STEP_VERB, reach(true)), nil, "not a Step press")
	eq(LinePress.holdStep(offers, STEP_VERB, "Step:2:Flip", STEP_VERB, reach(true)), nil, "no step named")
	eq(LinePress.holdStep(offers, STEP_VERB, "Step:1:Fry", STEP_VERB, reach(false)), nil, "out of reach")
	eq(LinePress.holdStep(offers, STEP_VERB, 4, STEP_VERB, reach(true)), nil, "non-text id")
end)

print(string.format("\n%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("linehooks tests failed: " .. table.concat(failed, "; "))
end
