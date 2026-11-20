--!strict
-- Offline tests for an NPC diner's bites and sips (studio/npc/LifeBites.luau). Run from the repo root:
--     luau studio/npc/tests/lifebites.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The names below
-- are the tests' own (not Kit's).
local FoodBus = require("../FoodBus")
local LifeBites = require("../LifeBites")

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

local function eq(a: any, b: any, what: string)
	if a ~= b then
		error(what .. ": got " .. tostring(a) .. ", want " .. tostring(b), 2)
	end
end

local CHARACTER: any, SEAT: any = { name = "character" }, { name = "seat" }
local rng = {
	NextInteger = function(_self: any, lo: number, _hi: number): number
		return lo
	end,
}
local function cfg(fed: boolean): LifeBites.Cfg
	return {
		Eat = "eat",
		Drink = "drink",
		NoFood = "none",
		FirstBite = "first",
		FedEat = { "fed1", "fed2" },
		fed = fed,
		rng = rng,
	}
end
local function member(): any
	return { npc = { model = CHARACTER } }
end
local function bus(answer: boolean): (LifeBites.Bus, { { kind: FoodBus.BiteKind } })
	local calls: { { kind: FoodBus.BiteKind } } = {}
	return {
		npcBite = function(character: any, seat: any, kind: FoodBus.BiteKind): boolean
			eq(character, CHARACTER, "character")
			eq(seat, SEAT, "seat")
			table.insert(calls, { kind = kind })
			return answer
		end,
	},
		calls
end

test("a first bite calls npcBite once with bite and plays the first bite", function()
	local b, calls = bus(true)
	local m = member()
	eq(LifeBites.pick(b, "eat", m, SEAT, cfg(true)), "first", "anim")
	eq(#calls, 1, "calls")
	eq(calls[1].kind, "bite", "kind")
	eq(m.firstBite, true, "firstBite")
end)

test("a later bite plays a fed eat and calls once", function()
	local b, calls = bus(true)
	local m = member()
	m.firstBite = true
	eq(LifeBites.pick(b, "eat", m, SEAT, cfg(true)), "fed1", "anim")
	eq(#calls, 1, "calls")
end)

test("a nil npcBite is safe and leaves the pick as it was", function()
	local m = member()
	eq(LifeBites.pick({}, "eat", m, SEAT, cfg(true)), "first", "anim")
	eq(LifeBites.pick({}, "drink", m, SEAT, cfg(true)), "drink", "drink")
end)

test("a false answer ends the eat as no food does", function()
	local b, calls = bus(false)
	local m = member()
	eq(LifeBites.pick(b, "eat", m, SEAT, cfg(true)), "none", "anim")
	eq(#calls, 1, "calls")
	eq(m.firstBite, nil, "firstBite untouched")
end)

test("no food at the table calls nothing", function()
	local b, calls = bus(true)
	eq(LifeBites.pick(b, "eat", member(), SEAT, cfg(false)), "none", "anim")
	eq(#calls, 0, "calls")
end)

test("a drink calls npcBite once with sip and plays on whatever the answer", function()
	local b, calls = bus(false)
	eq(LifeBites.pick(b, "drink", member(), SEAT, cfg(true)), "drink", "anim")
	eq(#calls, 1, "calls")
	eq(calls[1].kind, "sip", "kind")
end)

test("another activity calls nothing", function()
	local b, calls = bus(true)
	eq(LifeBites.pick(b, "chat", member(), SEAT, cfg(true)), "chat", "anim")
	eq(#calls, 0, "calls")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
